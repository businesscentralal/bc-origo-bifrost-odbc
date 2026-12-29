namespace Origo.Bifrost.ODBC.Test;

using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Tests issue 125, AC1, AC3 and AC4: Release, back to Draft, protection from Data.Records.Set and the pages.</summary>
codeunit 98177 "ODBC Mapping Guard Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Lib: Codeunit "ODBC Mapping Lib ori";
        Mock: Codeunit "ODBC Mock Transport ori";
        ClientTypeStub: Codeunit "ODBC Client Type Stub ori";
        LastMessage: Text;
        OriginalLanguage: Integer;
        AdminSetTok: Label 'BIFROST ODBCAdm ori', Locked = true;
        FullSetTok: Label 'BIFROST ODBCFull ori', Locked = true;
        ReadSetTok: Label 'BIFROST ODBCRead ori', Locked = true;
        WriteSetTok: Label 'BIFROST ODBCWrt ori', Locked = true;
        BasicSetTok: Label 'D365 BASIC', Locked = true;
        CustomerSetTok: Label 'D365 READ', Locked = true;
        SessionSourceTok: Label 'XM125-SETUP', Locked = true;

    /// <summary>AC1: an administrator releases a mapping that passes the check, and each release raises the version.</summary>
    [Test]
    procedure Release_ByAdministrator()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        Customer: Record Customer;
        MappingRelease: Codeunit "ODBC Mapping Release ori";
    begin
        Initialize();
        BindAs(ClientType::Web);
        LowerAs(AdminSetTok);
        MappingRelease.Release(Lib.MappingCode());
        Mapping.Get(Lib.MappingCode());
        Assert.AreEqual(Mapping.Status::Released, Mapping.Status, 'Released');
        Assert.AreEqual(1, Mapping.Version, 'First version');
        Assert.AreEqual(UserId(), Mapping."Released By", 'Released by');
        Assert.AreNotEqual(0DT, Mapping."Released At", 'Released at');
        MappingField.Get(Lib.MappingCode(), Customer.FieldNo(Name));
        Assert.AreEqual('nvarchar(100)', MappingField."External Data Type", 'Data type stored');
        Mapping.Description := 'changed';
        Mapping.Modify(true);
        AssertDraft('Changed description');
        MappingRelease.Release(Lib.MappingCode());
        Mapping.Get(Lib.MappingCode());
        Assert.AreEqual(2, Mapping.Version, 'Second version');
        LowerPermissions.SetOutsideO365Scope();
        Cleanup();
    end;

    /// <summary>AC1: any finding stops the release, and all findings are in the text.</summary>
    [Test]
    procedure Release_RefusedWithFindings()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingRelease: Codeunit "ODBC Mapping Release ori";
    begin
        Initialize();
        BindAs(ClientType::Web);
        Lib.AddColumn('MustHave', 'int', 4, '');
        Lib.ClearIndexes();
        asserterror MappingRelease.Release(Lib.MappingCode());
        Assert.IsTrue(GetLastErrorText().Contains('MustHave'), GetLastErrorText());
        Assert.AreEqual(2, GetLastErrorText().Split('- ').Count() - 1, GetLastErrorText());
        AssertDraft('Not released');
        // A refused release leaves nothing behind that lets another save store Released.
        Mapping.Get(Lib.MappingCode());
        Mapping.Status := Mapping.Status::Released;
        Mapping.Modify();
        AssertDraft('Saved after a refused release');
        Cleanup();
    end;

    /// <summary>Only the administrator set can release; the refusal is in the procedure, not only on the page.</summary>
    [Test]
    procedure Release_OtherRolesRefused()
    var
        MappingRelease: Codeunit "ODBC Mapping Release ori";
        SetName: Text;
        Request: JsonObject;
    begin
        Initialize();
        BindAs(ClientType::Web);
        foreach SetName in (ReadSetTok + ',' + FullSetTok + ',' + WriteSetTok).Split(',') do begin
            LowerAs(SetName);
            asserterror MappingRelease.Release(Lib.MappingCode());
            LowerPermissions.SetOutsideO365Scope();
            Assert.ExpectedError(AdminSetTok);
            AssertDraft(SetName);
        end;
        Assert.AreEqual(0, Mock.GetRequest(Request), 'No call');
        Cleanup();
    end;

    /// <summary>The administrator can release in the Web Client only.</summary>
    [Test]
    procedure Release_WebClientOnly()
    var
        MappingRelease: Codeunit "ODBC Mapping Release ori";
        Refused: List of [ClientType];
        Simulated: ClientType;
    begin
        Initialize();
        Refused.Add(ClientType::Api);
        Refused.Add(ClientType::ODataV4);
        Refused.Add(ClientType::SOAP);
        Refused.Add(ClientType::Background);
        foreach Simulated in Refused do begin
            BindAs(Simulated);
            LowerAs(AdminSetTok);
            asserterror MappingRelease.Release(Lib.MappingCode());
            LowerPermissions.SetOutsideO365Scope();
            Unbind();
            Assert.ExpectedError('Web Client');
            AssertDraft(Format(Simulated));
        end;
        Cleanup();
    end;

    /// <summary>The administrator needs read permission on the source table.</summary>
    [Test]
    procedure Release_NeedsReadPermissionOnSourceTable()
    var
        MappingRelease: Codeunit "ODBC Mapping Release ori";
    begin
        Initialize();
        BindAs(ClientType::Web);
        LowerPermissions.SetExactPermissionSet(AdminSetTok);
        asserterror MappingRelease.Release(Lib.MappingCode());
        LowerPermissions.SetOutsideO365Scope();
        Assert.ExpectedError('permission to read the table');
        AssertDraft('Not released');
        Cleanup();
    end;

    /// <summary>AC1 and AC3: no other code can store Released, by record or RecordRef, on insert, modify or rename.</summary>
    [Test]
    procedure Released_CannotBeStoredByOtherCode()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Stored: Record "ODBC Write Mapping ori";
        MappingRef: RecordRef;
        WithTrigger: Boolean;
    begin
        Initialize();
        foreach WithTrigger in BothValues() do begin
            MappingRef.Open(Database::"ODBC Write Mapping ori");
            MappingRef.Init();
            MappingRef.Field(Mapping.FieldNo(Code)).Value := Lib.OtherMappingCode();
            MappingRef.Field(Mapping.FieldNo(Status)).Value := Mapping.Status::Released;
            MappingRef.Field(Mapping.FieldNo(Version)).Value := 7;
            MappingRef.Field(Mapping.FieldNo("Released By")).Value := 'SOMEONE';
            MappingRef.Insert(WithTrigger);
            Stored.Get(Lib.OtherMappingCode());
            Assert.AreEqual(Stored.Status::Draft, Stored.Status, 'Inserted as Draft');
            Assert.AreEqual(0, Stored.Version, 'Version of a new mapping');
            Assert.AreEqual('', Stored."Released By", 'Released by of a new mapping');
            MappingRef.Field(Mapping.FieldNo(Status)).Value := Mapping.Status::Released;
            MappingRef.Modify(WithTrigger);
            Stored.Get(Lib.OtherMappingCode());
            Assert.AreEqual(Stored.Status::Draft, Stored.Status, 'RecordRef modify');
            MappingRef.Close();
            Stored.Delete(true);

            Mapping.Get(Lib.MappingCode());
            Mapping.Status := Mapping.Status::Released;
            Mapping.Modify(WithTrigger);
            AssertDraft('Modify');
        end;
        Mapping.SetRange(Code, Lib.MappingCode());
        Mapping.ModifyAll(Status, Mapping.Status::Released);
        AssertDraft('ModifyAll');
        Mapping.Get(Lib.MappingCode());
        Mapping.Status := Mapping.Status::Released;
        Mapping.Rename(Lib.OtherMappingCode());
        Stored.Get(Lib.OtherMappingCode());
        Assert.AreEqual(Stored.Status::Draft, Stored.Status, 'Rename');
        Cleanup();
    end;

    /// <summary>AC1: a change of any mapping field sets it back; a save without a change does not.</summary>
    [Test]
    procedure MappingChange_SetsDraft()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Existing: RecordRef;
        MappingRef: RecordRef;
        Changed: FieldRef;
        FieldNo: Integer;
        WithTrigger: Boolean;
    begin
        Initialize();
        ReleaseNow();
        Mapping.Get(Lib.MappingCode());
        Mapping.Modify();
        Mapping.Modify(true);
        Mapping.Version := 9;
        Mapping."Released By" := 'SOMEONE';
        Mapping.Modify();
        Mapping.Get(Lib.MappingCode());
        Assert.AreEqual(Mapping.Status::Released, Mapping.Status, 'Nothing changed');
        Assert.AreEqual(1, Mapping.Version, 'Version is kept');
        Assert.AreEqual(UserId(), Mapping."Released By", 'Released by is kept');

        // Field numbers 9 and 10 are no longer used.
        Existing.Open(Database::"ODBC Write Mapping ori");
        foreach WithTrigger in BothValues() do
            for FieldNo := Mapping.FieldNo(Description) to Mapping.FieldNo("Row Cap") do
                if Existing.FieldExist(FieldNo) and (FieldNo <> Mapping.FieldNo("Source Table Caption")) then begin
                    ReleaseNow();
                    MappingRef.Open(Database::"ODBC Write Mapping ori");
                    Mapping.Get(Lib.MappingCode());
                    MappingRef.GetTable(Mapping);
                    Changed := MappingRef.Field(FieldNo);
                    if Changed.Type = FieldType::Integer then
                        Changed.Value := 27
                    else
                        Changed.Value := 'X';
                    MappingRef.Modify(WithTrigger);
                    MappingRef.Close();
                    AssertDraft('Field ' + Format(FieldNo));
                    Lib.CreateFixture();
                end;
        ReleaseNow();
        Mapping.Get(Lib.MappingCode());
        Mapping.Status := Mapping.Status::Draft;
        Mapping.Modify();
        AssertDraft('Set to Draft');
        ReleaseNow();
        Mapping.Get(Lib.MappingCode());
        Mapping.Rename(Lib.OtherMappingCode());
        Mapping.Get(Lib.OtherMappingCode());
        Assert.AreEqual(Mapping.Status::Draft, Mapping.Status, 'Renamed');
        Cleanup();
    end;

    /// <summary>AC1: a new, changed, renamed or deleted field line sets the mapping back; a save without a change does not.</summary>
    [Test]
    procedure FieldLineChange_SetsDraft()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        Customer: Record Customer;
        Change: Integer;
        WithTrigger: Boolean;
    begin
        Initialize();
        ReleaseNow();
        MappingField.Get(Lib.MappingCode(), Customer.FieldNo(Name));
        MappingField.Modify();
        Mapping.Get(Lib.MappingCode());
        Assert.AreEqual(Mapping.Status::Released, Mapping.Status, 'Nothing changed');
        foreach WithTrigger in BothValues() do
            for Change := 1 to 7 do begin
                ReleaseNow();
                MappingField.Get(Lib.MappingCode(), Customer.FieldNo(Name));
                case Change of
                    1:
                        MappingField."External Column" := 'Other';
                    2:
                        MappingField."Key" := true;
                    3:
                        MappingField.Filterable := true;
                    4:
                        MappingField."External Data Type" := 'int';
                end;
                case Change of
                    5:
                        MappingField.Rename(Lib.MappingCode(), Customer.FieldNo("Name 2"));
                    6:
                        MappingField.Delete(WithTrigger);
                    7:
                        begin
                            MappingField."Field No." := Customer.FieldNo("Name 2");
                            MappingField.Insert(WithTrigger);
                        end;
                    else
                        MappingField.Modify(WithTrigger);
                end;
                AssertDraft('Field line change ' + Format(Change));
                Lib.CreateFixture();
            end;
        Cleanup();
    end;

    /// <summary>A new target, a rename or a delete of the source sets its mappings back, for a user without mapping permission.</summary>
    [Test]
    procedure SourceChange_ByFullUser_SetsDraft()
    var
        Source: Record "ODBC Source ori";
        Mapping: Record "ODBC Write Mapping ori";
        Change: Integer;
    begin
        Initialize();
        ReleaseNow();
        LowerAsFull();
        Assert.IsFalse(Mapping.ReadPermission(), 'The Full set gives nothing on the mappings');
        Source.Get(Lib.SourceCode());
        Source.Description := 'same target';
        Source.Modify(true);
        LowerPermissions.SetOutsideO365Scope();
        Mapping.Get(Lib.MappingCode());
        Assert.AreEqual(Mapping.Status::Released, Mapping.Status, 'Same target');
        for Change := 1 to 5 do begin
            ReleaseNow();
            LowerAsFull();
            Source.Get(Lib.SourceCode());
            case Change of
                1:
                    Source."Database Alias" := 'another-alias';
                2:
                    Source."Relay Connection Code" := '';
                3:
                    Source.Transport := Source.Transport::Relay;
            end;
            case Change of
                4:
                    Source.Rename('XM125X');
                5:
                    Source.Delete(true);
                else
                    Source.Modify();
            end;
            LowerPermissions.SetOutsideO365Scope();
            AssertDraft('Source change ' + Format(Change));
            Mapping.Get(Lib.MappingCode());
            Assert.AreEqual(1, Mapping.Version, 'The version is kept');
            Lib.CreateFixture();
        end;
        Cleanup();
    end;

    /// <summary>AC3: the five tables are closed for Data.Records.Set outside setup mode, and Foundation says so to the caller.</summary>
    [Test]
    procedure DataRecordsSet_IsRefused()
    var
        Mapping: Record "ODBC Write Mapping ori";
        WritePolicy: Codeunit "Write Policy ori";
        Probe: Codeunit "ODBC Setup Mode Probe ori";
        TableNo: Integer;
        Force: Boolean;
        Body: Text;
        Reply: JsonObject;
    begin
        Initialize();
        foreach TableNo in Probe.ProtectedTables() do begin
            Assert.IsTrue(WritePolicy.IsRecordsSetTableWriteRestricted(TableNo), Format(TableNo));
            foreach Force in BothValues() do begin
                Body := '{"tableName":"' + Format(TableNo, 0, 9) + '","force":' + Format(Force, 0, 9) + ',"data":[{"primaryKey":{"Code":"XM125B"},"fields":{"Description":"x"}}]}';
                Reply := Invoke(Enum::"Message Type ori"::"Data.Records.Set", Body, 'XM125');
                // The table itself must be the reason, not another rule that happens to stop this request.
                Assert.AreEqual('PermissionDenied', Reply.GetText('code'), Format(Reply));
                Assert.AreEqual('tableName', Reply.GetText('parameter'), Format(Reply));
                Assert.AreEqual(Format(TableNo, 0, 9), Reply.GetText('received'), Format(Reply));
            end;
        end;
        Assert.IsFalse(Mapping.Get(Lib.OtherMappingCode()), 'Nothing inserted');
        Assert.IsFalse(WritePolicy.IsRecordsSetTableWriteRestricted(Database::Customer), 'Other tables are not affected');
        Cleanup();
    end;

    /// <summary>AC3: real setup mode does not open the tables either, and a mapping cannot be checked in it.</summary>
    [Test]
    procedure SetupMode_TablesStayClosedAndCheckRefuses()
    var
        Source: Record "ODBC Source ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Probe: Codeunit "ODBC Setup Mode Probe ori";
        NotRestricted: List of [Integer];
        CheckError: Text;
        IsActive: Boolean;
    begin
        Initialize();
        // Source.Test refuses a write source, so the message runs on a read source.
        Source.Get(Lib.SourceCode());
        Source.Code := 'XM125X';
        Source.Purpose := Source.Purpose::Read;
        Clear(Source.SystemId);
        Source.Insert(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, '0123456789abcdef');
        StartSetupMode();
        Probe.SetMapping(Lib.MappingCode());
        BindSubscription(Probe);
        Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XM125X"}', SessionSourceTok);
        UnbindSubscription(Probe);
        StopSetupMode();
        Assert.IsTrue(Probe.GetResult(IsActive, NotRestricted, CheckError), 'The message ran');
        Assert.IsTrue(IsActive, 'Setup mode was active');
        Assert.AreEqual(0, NotRestricted.Count(), 'All five tables stay closed');
        Assert.AreNotEqual('', CheckError, 'Check mapping refused');
        Assert.IsFalse(CheckError.Contains('XM125'), CheckError);
        // Issue 128: Preview refuses in setup mode too.
        Assert.AreEqual('PreconditionFailed', Probe.GetPreviewAnswer().GetText('code'), 'Preview refused');
        Cleanup();
    end;

    /// <summary>The write set reads mappings and never deletes a run; the administrator only reads runs.</summary>
    [Test]
    procedure PermissionSets_OnMappingAndRunTables()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        WriteRun: Record "ODBC Write Run ori";
        WriteBatch: Record "ODBC Write Batch ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
    begin
        Initialize();
        WriteRun."Run ID" := CreateGuid();
        LowerPermissions.SetExactPermissionSet(WriteSetTok);
        Mapping.Get(Lib.MappingCode());
        Mapping.Description := 'not allowed';
        asserterror Mapping.Modify();
        Assert.IsFalse(MappingField.WritePermission(), 'Field lines are read only');
        WriteRun.Insert();
        WriteRun.Modify();
        WriteBatch."Run ID" := WriteRun."Run ID";
        WriteBatch."Batch No." := 1;
        WriteBatch.Insert();
        BatchRecord."Run ID" := WriteRun."Run ID";
        BatchRecord."Batch No." := 1;
        BatchRecord."Line No." := 1;
        BatchRecord.Insert();
        Commit();
        asserterror WriteRun.Delete();
        asserterror WriteBatch.Delete();
        asserterror BatchRecord.Delete();
        LowerPermissions.SetExactPermissionSet(AdminSetTok);
        WriteRun.Get(WriteRun."Run ID");
        asserterror WriteRun.Modify();
        LowerPermissions.SetExactPermissionSet(FullSetTok);
        Assert.IsFalse(Mapping.ReadPermission() or WriteRun.ReadPermission(), 'The Full set gives nothing');
        LowerPermissions.SetOutsideO365Scope();
        BatchRecord.Delete();
        WriteBatch.Delete();
        WriteRun.Delete();
        Cleanup();
    end;

    /// <summary>AC4: Release is hidden on the card. Check mapping shows the findings, and an edit on the card sets Draft.</summary>
    [Test]
    [HandlerFunctions('KeepMessage')]
    procedure Card_ReleaseHiddenCheckAndEdit()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Card: TestPage "ODBC Write Mapping Card ori";
    begin
        Initialize();
        BindAs(ClientType::Web);
        LowerAs(AdminSetTok);
        Mapping.Get(Lib.MappingCode());
        Card.OpenEdit();
        Card.GoToRecord(Mapping);
        Assert.IsTrue(Card.ReleaseMapping.Visible(), 'Release is shown');
        Assert.IsTrue(Card.CheckMapping.Visible(), 'Check mapping is shown');
        Card.CheckMapping.Invoke();
        Assert.IsFalse(LastMessage.Contains('MustHave'), LastMessage);
        Card.MappingFields.First();
        Assert.AreEqual('nvarchar(20)', Card.MappingFields."External Data Type".Value(), 'Data type shown');
        Lib.AddColumn('MustHave', 'int', 4, '');
        Card.CheckMapping.Invoke();
        Assert.IsTrue(LastMessage.Contains('MustHave'), LastMessage);
        Card.Close();
        Lib.ResetCatalogue();
        ReleaseNow();
        LowerAs(AdminSetTok);
        Card.OpenEdit();
        Card.GoToRecord(Mapping);
        Card.MappingFields.First();
        Card.MappingFields.Filterable.SetValue(true);
        Card.MappingFields.Next();
        Card.Description.SetValue('edited');
        Card.Close();
        LowerPermissions.SetOutsideO365Scope();
        AssertDraft('Edited on the card');
        Cleanup();
    end;

    /// <summary>The table cannot be changed while there are field lines, and the sources page opens the list for those who may read it.</summary>
    [Test]
    procedure Pages_SourceTableAndSourcesAction()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Sources: TestPage "ODBC Sources ori";
        Mappings: TestPage "ODBC Write Mappings ori";
    begin
        Initialize();
        Mapping.Get(Lib.MappingCode());
        asserterror Mapping.Validate("Source Table ID", 27);
        Assert.ExpectedError(Lib.MappingCode());
        AssertSourcesActions(FullSetTok, false, false);
        LowerPermissions.SetExactPermissionSet(AdminSetTok);
        Mappings.Trap();
        Sources.OpenView();
        Assert.IsTrue(Sources.WriteMappings.Visible(), 'Shown to the administrator');
        Sources.WriteMappings.Invoke();
        Mappings.GoToRecord(Mapping);
        Assert.AreEqual('dbo', Mappings."External Schema".Value(), 'List opened');
        Mappings.Close();
        Sources.Close();
        LowerPermissions.SetOutsideO365Scope();
        Cleanup();
    end;

    /// <summary>Issue 155 AC2: each child action on the sources page is there only for a user who may open its page, in English.</summary>
    [Test]
    procedure SourcesActions_FollowPagePermission_English()
    begin
        VerifySourcesActions(1033);
    end;

    /// <summary>Issue 155 AC2: the same in Icelandic.</summary>
    [Test]
    procedure SourcesActions_FollowPagePermission_Icelandic()
    begin
        VerifySourcesActions(1039);
    end;

    /// <summary>Issue 155 AC2: a user with the write role opens the write runs from the sources page.</summary>
    [Test]
    procedure SourcesActions_WriteRoleOpensRuns()
    var
        Sources: TestPage "ODBC Sources ori";
        Runs: TestPage "ODBC Write Runs ori";
    begin
        LowerPermissions.SetExactPermissionSet(WriteSetTok);
        Runs.Trap();
        Sources.OpenView();
        Sources.WriteRuns.Invoke();
        Runs.Close();
        Sources.Close();
        LowerPermissions.SetOutsideO365Scope();
    end;

    /// <summary>Keeps the text of the last message.</summary>
    /// <param name="Text">The message.</param>
    /// <summary>Issue 149 AC1: a released mapping and its field lines are deleted in one step.</summary>
    [Test]
    procedure ReleasedMapping_IsDeletedWithItsLines()
    var
        Mapping: Record "ODBC Write Mapping ori";
    begin
        Initialize();
        ReleaseNow();
        Assert.AreEqual(2, LineCount(Lib.MappingCode()), 'Fixture lines');
        LowerAs(AdminSetTok);
        Mapping.Get(Lib.MappingCode());
        Mapping.Delete(true);
        AssertGone('Record.Delete');
        LowerPermissions.SetOutsideO365Scope();
        Cleanup();
    end;

    /// <summary>Issue 149 AC1: the same through a record reference.</summary>
    [Test]
    procedure ReleasedMapping_IsDeletedByRecordRef()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Reference: RecordRef;
    begin
        Initialize();
        ReleaseNow();
        LowerAs(AdminSetTok);
        Mapping.Get(Lib.MappingCode());
        Reference.GetTable(Mapping);
        Reference.Delete(true);
        AssertGone('RecordRef.Delete');
        LowerPermissions.SetOutsideO365Scope();
        Cleanup();
    end;

    /// <summary>Issue 149 AC2: a draft mapping is deleted and another released mapping is left as it was.</summary>
    [Test]
    procedure DraftMappingDelete_LeavesOtherReleased()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        Customer: Record Customer;
    begin
        Initialize();
        CreateOtherReleased();
        AssertDraft('Fixture draft');
        Mapping.Get(Lib.MappingCode());
        Mapping.Delete(true);
        AssertGone('Draft delete');
        Mapping.Get(Lib.OtherMappingCode());
        Assert.AreEqual(Mapping.Status::Released, Mapping.Status, 'Other mapping');
        Assert.AreEqual(2, LineCount(Lib.OtherMappingCode()), 'Other lines');
        MappingField.Get(Lib.OtherMappingCode(), Customer.FieldNo(Name));
        MappingField.Delete();
        Mapping.Get(Lib.OtherMappingCode());
        Assert.AreEqual(Mapping.Status::Draft, Mapping.Status, 'A later line delete still drafts');
        Cleanup();
    end;

    /// <summary>Issue 149 AC3: a failure after the deletion brings back the released mapping and its lines.</summary>
    [Test]
    procedure ReleasedMappingDelete_RollsBack()
    var
        Mapping: Record "ODBC Write Mapping ori";
    begin
        Initialize();
        ReleaseNow();
        asserterror DeleteThenFail();
        Assert.AreEqual('stop', GetLastErrorText(), 'Only the planned failure');
        Mapping.Get(Lib.MappingCode());
        Assert.AreEqual(Mapping.Status::Released, Mapping.Status, 'Still released');
        Assert.AreEqual(2, LineCount(Lib.MappingCode()), 'Lines are back');
        Cleanup();
    end;

    /// <summary>Issue 149: a temporary copy deletes the stored lines as before, so the stored mapping becomes Draft.</summary>
    [Test]
    procedure TemporaryMappingDelete_DraftsStoredMapping()
    var
        Mapping: Record "ODBC Write Mapping ori";
        TempMapping: Record "ODBC Write Mapping ori" temporary;
    begin
        Initialize();
        ReleaseNow();
        Mapping.Get(Lib.MappingCode());
        TempMapping := Mapping;
        TempMapping.Insert();
        TempMapping.Delete(true);
        AssertDraft('Temporary delete');
        Cleanup();
    end;

    [MessageHandler]
    procedure KeepMessage(Text: Text[1024])
    begin
        LastMessage := Text;
    end;

    local procedure CreateOtherReleased()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingRelease: Codeunit "ODBC Mapping Release ori";
        Stub: Codeunit "ODBC Client Type Stub ori";
    begin
        LowerPermissions.SetOutsideO365Scope();
        Lib.CreateMapping(Lib.OtherMappingCode(), Mapping);
        Stub.SetClientType(ClientType::Web);
        BindSubscription(Stub);
        MappingRelease.Release(Lib.OtherMappingCode());
        UnbindSubscription(Stub);
        Commit();
    end;

    local procedure LineCount(MappingCode: Code[20]): Integer
    var
        MappingField: Record "ODBC Write Mapping Field ori";
    begin
        MappingField.SetRange("Mapping Code", MappingCode);
        exit(MappingField.Count());
    end;

    local procedure AssertGone(Context: Text)
    var
        Mapping: Record "ODBC Write Mapping ori";
    begin
        Mapping.SetRange(Code, Lib.MappingCode());
        Assert.IsTrue(Mapping.IsEmpty(), Context + ': mapping');
        Assert.AreEqual(0, LineCount(Lib.MappingCode()), Context + ': field lines');
    end;

    local procedure DeleteThenFail()
    var
        Mapping: Record "ODBC Write Mapping ori";
    begin
        Mapping.Get(Lib.MappingCode());
        Mapping.Delete(true);
        AssertGone('Before the failure');
        Error('stop');
    end;

    local procedure ReleaseNow()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingRelease: Codeunit "ODBC Mapping Release ori";
        Stub: Codeunit "ODBC Client Type Stub ori";
    begin
        LowerPermissions.SetOutsideO365Scope();
        Stub.SetClientType(ClientType::Web);
        BindSubscription(Stub);
        Mapping.Get(Lib.MappingCode());
        if Mapping.Status = Mapping.Status::Draft then
            MappingRelease.Release(Lib.MappingCode());
        UnbindSubscription(Stub);
        Mapping.Get(Lib.MappingCode());
        Assert.AreEqual(Mapping.Status::Released, Mapping.Status, 'Fixture is released');
        Commit();
    end;

    local procedure AssertDraft(Context: Text)
    var
        Mapping: Record "ODBC Write Mapping ori";
    begin
        Mapping.Get(Lib.MappingCode());
        Assert.AreEqual(Mapping.Status::Draft, Mapping.Status, Context);
        Assert.AreEqual('', Mapping."Released By", Context + ': released by');
        Assert.AreEqual(0DT, Mapping."Released At", Context + ': released at');
    end;

    // Rename and delete touch record links, which every user can reach through a base set.
    local procedure LowerAsFull()
    begin
        LowerPermissions.SetExactPermissionSet(FullSetTok);
        LowerPermissions.AddPermissionSet(BasicSetTok);
    end;

    local procedure VerifySourcesActions(LanguageId: Integer)
    var
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        AssertSourcesActions(ReadSetTok, false, false);
        AssertSourcesActions(WriteSetTok, false, true);
        AssertSourcesActions(AdminSetTok, true, true);
        LowerPermissions.SetOutsideO365Scope();
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertSourcesActions(SetName: Text; MappingsExpected: Boolean; RunsExpected: Boolean)
    var
        Sources: TestPage "ODBC Sources ori";
        IsMappingsShown: Boolean;
        IsRunsShown: Boolean;
    begin
        LowerPermissions.SetExactPermissionSet(CopyStr(SetName, 1, 20));
        Sources.OpenView();
        if not TryMappingsShown(Sources, IsMappingsShown) then
            IsMappingsShown := false;
        if not TryRunsShown(Sources, IsRunsShown) then
            IsRunsShown := false;
        Sources.Close();
        Assert.AreEqual(MappingsExpected, IsMappingsShown, 'Write mappings with ' + SetName);
        Assert.AreEqual(RunsExpected, IsRunsShown, 'Write runs with ' + SetName);
    end;

    // The platform leaves out an action that AccessByPermission removes, and a test page then raises an error for it.
    [TryFunction]
    local procedure TryMappingsShown(var Sources: TestPage "ODBC Sources ori"; var IsShown: Boolean)
    begin
        IsShown := Sources.WriteMappings.Visible();
    end;

    [TryFunction]
    local procedure TryRunsShown(var Sources: TestPage "ODBC Sources ori"; var IsShown: Boolean)
    begin
        IsShown := Sources.WriteRuns.Visible();
    end;

    local procedure LowerAs(SetName: Text)
    begin
        LowerPermissions.SetExactPermissionSet(CopyStr(SetName, 1, 20));
        LowerPermissions.AddPermissionSet(CustomerSetTok);
    end;

    local procedure BindAs(Simulated: ClientType)
    begin
        ClientTypeStub.SetClientType(Simulated);
        BindSubscription(ClientTypeStub);
    end;

    local procedure Unbind()
    begin
        if UnbindSubscription(ClientTypeStub) then;
    end;

    local procedure BothValues() Values: List of [Boolean]
    begin
        Values.Add(false);
        Values.Add(true);
    end;

    // The state Foundation stores when an administrator starts setup mode and approves the session source in that window.
    local procedure StartSetupMode()
    var
        Setup: Record "Setup ori";
        SetupRef: RecordRef;
        ApprovedRef: RecordRef;
        EndTime: DateTime;
    begin
        EndTime := RoundDateTime(CurrentDateTime() + 600000, 1000);
        Setup.GetRecordOnce();
        SetupRef.GetTable(Setup);
        SetupRef.Field(39).Value := true;
        SetupRef.Field(40).Value := CurrentDateTime();
        SetupRef.Field(41).Value := EndTime;
        SetupRef.Field(42).Value := UserSecurityId();
        SetupRef.Modify();
        ApprovedRef.Open(10078327);
        ApprovedRef.Init();
        ApprovedRef.Field(1).Value := UserSecurityId();
        ApprovedRef.Field(2).Value := SessionSourceTok;
        ApprovedRef.Field(3).Value := CurrentDateTime();
        ApprovedRef.Field(4).Value := UserSecurityId();
        ApprovedRef.Field(8).Value := true;
        ApprovedRef.Field(9).Value := EndTime;
        ApprovedRef.Insert();
        Commit();
    end;

    local procedure StopSetupMode()
    var
        SetupRef: RecordRef;
        ApprovedRef: RecordRef;
        NoUser: Guid;
    begin
        ApprovedRef.Open(10078327);
        ApprovedRef.Field(1).SetRange(UserSecurityId());
        ApprovedRef.Field(2).SetRange(SessionSourceTok);
        if ApprovedRef.IsEmpty() then
            exit;
        ApprovedRef.DeleteAll();
        SetupRef.Open(Database::"Setup ori");
        SetupRef.FindFirst();
        SetupRef.Field(39).Value := false;
        SetupRef.Field(40).Value := 0DT;
        SetupRef.Field(41).Value := 0DT;
        SetupRef.Field(42).Value := NoUser;
        SetupRef.Modify();
        Commit();
    end;

    local procedure Invoke(MessageType: Enum "Message Type ori"; Body: Text; SessionSource: Text[250]) Reply: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Request: BigText;
        Response: BigText;
        ResponseType: Text[100];
        TextResponse: Text;
        UserLanguage: Integer;
    begin
        Request.AddText(Body);
        UserLanguage := GlobalLanguage();
        Dispatcher.Execute(MessageType, Enum::"Message Version ori"::"1.0", '', SessionSource, 'application/json', Request, Response, ResponseType, true);
        GlobalLanguage(UserLanguage);
        Response.GetSubText(TextResponse, 1);
        Assert.IsTrue(Reply.ReadFrom(TextResponse), 'Structured dispatch response');
    end;

    local procedure Initialize()
    begin
        LowerPermissions.SetOutsideO365Scope();
        Unbind();
        StopSetupMode();
        Clear(LastMessage);
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Lib.CreateFixture();
    end;

    local procedure Cleanup()
    begin
        LowerPermissions.SetOutsideO365Scope();
        Unbind();
        Lib.Cleanup();
        if OriginalLanguage <> 0 then
            GlobalLanguage(OriginalLanguage);
        OriginalLanguage := 0;
    end;
}
