namespace Origo.Bifrost.ODBC.Test;

using Microsoft.Foundation.AuditCodes;
using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.Environment;
using System.Reflection;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Tests issue 145: Foundation raises the data guard events with the rights of the caller. A user without any permission set
/// of this app writes unrelated tables, and the tables of the write path stay closed for that user.
/// Run this codeunit alone in a fresh session to see a missing right: Business Central does not check execute again on a
/// codeunit that the session has already loaded.
/// </summary>
codeunit 98196 "ODBC Guard Rights Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        NoOdbcRoleTok: Label 'ODBC No Role Tst ori', Locked = true;
        MissingPropertyTok: Label '%1 %2: InherentPermissions "%3", InherentEntitlements "%4"', Comment = '%1 = codeunit ID, %2 = codeunit name, %3 = inherent permissions, %4 = inherent entitlements', Locked = true;

    [Test]
    procedure DataRecordsSet_UnrelatedTable_IsWritten_English()
    begin
        AssertReasonCodeIsWritten(1033);
    end;

    [Test]
    procedure DataRecordsSet_UnrelatedTable_IsWritten_Icelandic()
    begin
        AssertReasonCodeIsWritten(1039);
    end;

    [Test]
    procedure DataRecordsSet_GuardedTables_AreRefused_English()
    begin
        AssertGuardedTablesAreRefused(1033);
    end;

    [Test]
    procedure DataRecordsSet_GuardedTables_AreRefused_Icelandic()
    begin
        AssertGuardedTablesAreRefused(1039);
    end;

    /// <summary>
    /// Fails when a codeunit of this app with an automatic subscriber on Message Argument ori lacks one of the two properties.
    /// A new subscriber codeunit is covered without a change here.
    /// </summary>
    [Test]
    procedure MessageArgumentSubscribers_HaveInherentExecute()
    var
        CodeUnitMetadata: Record "CodeUnit Metadata";
        EventSubscription: Record "Event Subscription";
        OdbcApp: ModuleInfo;
        Checked: List of [Integer];
        Missing: TextBuilder;
    begin
        LowerPermissions.SetOutsideO365Scope();
        NavApp.GetModuleInfo('a83ef9e7-287e-4a1d-922c-c30686c4fd5d', OdbcApp);
        EventSubscription.SetRange("Publisher Object Type", EventSubscription."Publisher Object Type"::Table);
        EventSubscription.SetRange("Publisher Object ID", Database::"Message Argument ori");
        EventSubscription.SetFilter("Subscriber Instance", '<>%1', 'Manual');
        if EventSubscription.FindSet() then
            repeat
                if not Checked.Contains(EventSubscription."Subscriber Codeunit ID") then
                    if CodeUnitMetadata.Get(EventSubscription."Subscriber Codeunit ID") then
                        if CodeUnitMetadata."App ID" = OdbcApp.Id() then begin
                            Checked.Add(EventSubscription."Subscriber Codeunit ID");
                            if (CodeUnitMetadata.InherentPermissions <> 'X') or (CodeUnitMetadata.InherentEntitlements <> 'X') then
                                Missing.AppendLine(StrSubstNo(MissingPropertyTok, CodeUnitMetadata.ID, CodeUnitMetadata.Name, CodeUnitMetadata.InherentPermissions, CodeUnitMetadata.InherentEntitlements));
                        end;
            until EventSubscription.Next() = 0;
        Assert.IsTrue(Checked.Contains(Codeunit::"ODBC Mapping Guard ori"), 'The scan must find ODBC Mapping Guard ori.');
        Assert.AreEqual('', Missing.ToText(), 'Codeunits with automatic subscribers on Message Argument ori need both properties set to X.');
    end;

    local procedure AssertReasonCodeIsWritten(LanguageId: Integer)
    var
        ReasonCode: Record "Reason Code";
        Response: JsonObject;
        PreviousGuard: Integer;
        StoredDescription: Text;
        ReasonCodeRequestLbl: Label '{"data":[{"primaryKey":{"Code":"%1"},"fields":{"Description":"X145 after"}}]}', Locked = true;
    begin
        // [GIVEN] A reason code of this test, an open change log write guard and a user without any permission set of this app
        LowerPermissions.SetOutsideO365Scope();
        PreviousGuard := SetWriteGuard(0);
        ReasonCode.Init();
        ReasonCode.Code := CopyStr('X145' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(ReasonCode.Code));
        ReasonCode.Description := 'X145 before';
        ReasonCode.Insert();
        Commit();
        LowerToUserWithoutOdbcRole();
        // [WHEN] The user changes it
        Response := Send(Database::"Reason Code", StrSubstNo(ReasonCodeRequestLbl, ReasonCode.Code), LanguageId);
        LowerPermissions.SetOutsideO365Scope();
        ReasonCode.Get(ReasonCode.Code);
        StoredDescription := ReasonCode.Description;
        ReasonCode.Delete();
        SetWriteGuard(PreviousGuard);
        Commit();
        // [THEN] The change is stored
        Assert.AreEqual('Success', Response.GetText('status'), Format(Response));
        Assert.AreEqual('X145 after', StoredDescription, Format(Response));
    end;

    local procedure AssertGuardedTablesAreRefused(LanguageId: Integer)
    var
        WritePolicy: Codeunit "Write Policy ori";
        Probe: Codeunit "ODBC Setup Mode Probe ori";
        Response: JsonObject;
        GuardedTables: List of [Integer];
        TableNo: Integer;
        Force: Integer;
        GuardedTableRequestLbl: Label '{"force":%1,"data":[{"primaryKey":{"Code":"X145"},"fields":{"Description":"x"}}]}', Locked = true;
    begin
        // [GIVEN] A user without any permission set of this app
        LowerPermissions.SetOutsideO365Scope();
        GuardedTables := Probe.ProtectedTables();
        LowerToUserWithoutOdbcRole();
        foreach TableNo in GuardedTables do begin
            // [THEN] The guard itself closes the table, not only the missing table permission
            Assert.IsTrue(WritePolicy.IsRecordsSetTableWriteRestricted(TableNo), Format(TableNo));
            for Force := 0 to 1 do begin
                // [WHEN] The user writes to it, without and with force
                Response := Send(TableNo, StrSubstNo(GuardedTableRequestLbl, Format(Force = 1, 0, 9)), LanguageId);
                // [THEN] The table is the reason for the refusal
                Assert.AreEqual('Error', Response.GetText('status'), Format(Response));
                Assert.AreEqual('PermissionDenied', Response.GetText('code'), Format(Response));
                Assert.AreEqual(Format(TableNo, 0, 9), Response.GetText('received'), Format(Response));
            end;
        end;
        // [THEN] An unrelated table stays open
        Assert.IsFalse(WritePolicy.IsRecordsSetTableWriteRestricted(Database::"Reason Code"), 'Reason Code stays open.');
        LowerPermissions.SetOutsideO365Scope();
    end;

    local procedure LowerToUserWithoutOdbcRole()
    var
        OdbcSource: Record "ODBC Source ori";
        ReasonCode: Record "Reason Code";
    begin
        LowerPermissions.SetExactPermissionSet(NoOdbcRoleTok);
        Assert.IsFalse(OdbcSource.ReadPermission(), 'The user must have no right of this app.');
        Assert.IsTrue(ReasonCode.WritePermission(), 'The user must be allowed to write Reason Code.');
    end;

    // The type of the field is internal in Foundation, so its number is used: 0 is Open.
    local procedure SetWriteGuard(NewGuard: Integer) PreviousGuard: Integer
    var
        Setup: Record "Setup ori";
        SetupRef: RecordRef;
    begin
        Setup.InsertIfNotExists();
        SetupRef.Open(Database::"Setup ori");
        SetupRef.FindFirst();
        PreviousGuard := SetupRef.Field(17).Value;
        SetupRef.Field(17).Value := NewGuard;
        SetupRef.Modify();
    end;

    local procedure Send(TableNo: Integer; RequestText: Text; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseTime: Duration;
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseText: Text;
        ResponseContentType: Text[100];
    begin
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Data.Records.Set", "Message Version ori"::"1.0", Format(TableNo, 0, 9), '', 'application/json', RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseContent, ResponseContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), 'Foundation must return a JSON response: ' + CopyStr(ResponseText, 1, 1000));
    end;
}
