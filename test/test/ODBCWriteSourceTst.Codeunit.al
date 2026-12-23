namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.Globalization;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Tests issue 124: Purpose and Writes enabled on the ODBC source. Fake values and the mock transport only.
/// </summary>
codeunit 98174 "ODBC Write Source Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Mock: Codeunit "ODBC Mock Transport ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        ClientTypeStub: Codeunit "ODBC Client Type Stub ori";
        OriginalLanguage: Integer;
        RelayCodeTok: Label 'XW124', Locked = true;
        ReadCodeTok: Label 'XW124R', Locked = true;
        WriteCodeTok: Label 'XW124W', Locked = true;
        OtherCodeTok: Label 'XW124X', Locked = true;
        AliasTok: Label 'write-alias', Locked = true;
        FakeKeyTok: Label '0123456789abcdef', Locked = true;
        FakeConnectionTok: Label 'fake-connection-124', Locked = true;
        AdminSetTok: Label 'BIFROST ODBCAdm ori', Locked = true;
        FullSetTok: Label 'BIFROST ODBCFull ori', Locked = true;
        ReadSetTok: Label 'BIFROST ODBCRead ori', Locked = true;

    /// <summary>A source saved without the new fields is a read source and behaves as before, also with Read only cleared.</summary>
    [Test]
    procedure ExistingSource_IsReadSource()
    var
        Source: Record "ODBC Source ori";
        Client: Codeunit "ODBC Client ori";
        Reply: JsonObject;
        Item: JsonToken;
        Parameters: JsonArray;
        Request: JsonObject;
    begin
        Initialize();
        // Only fields that existed before issue 124: Purpose and Writes Enabled stay unassigned, so the platform defaults decide.
        Source.Init();
        Source.Code := ReadCodeTok;
        Source.Description := 'Legacy source';
        Source."Relay Connection Code" := RelayCodeTok;
        Source.Transport := Source.Transport::Mock;
        Source."Database Alias" := AliasTok;
        Source."Read Only" := false;
        Source."Row Cap" := 500;
        Source."Timeout (s)" := 30;
        Source."Inline Result Limit (KB)" := 512;
        Source.Insert(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, FakeKeyTok);
        Commit();

        Source.Get(ReadCodeTok);
        Assert.AreEqual(Source.Purpose::Read, Source.Purpose, 'Purpose');
        Assert.IsFalse(Source."Writes Enabled", 'Writes enabled');
        Assert.AreEqual('Legacy source', Source.Description, 'Description unchanged');
        Assert.AreEqual(RelayCodeTok, Source."Relay Connection Code", 'Relay connection unchanged');
        Assert.AreEqual(Source.Transport::Mock, Source.Transport, 'Transport unchanged');
        Assert.AreEqual(AliasTok, Source."Database Alias", 'Alias unchanged');
        Assert.IsFalse(Source."Read Only", 'Read only stays cleared');
        Assert.IsFalse(Source.Blocked, 'Blocked unchanged');
        Assert.AreEqual(500, Source."Row Cap", 'Row cap unchanged');
        Assert.AreEqual(30, Source."Timeout (s)", 'Timeout unchanged');
        Assert.AreEqual(512, Source."Inline Result Limit (KB)", 'Inline limit unchanged');

        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.List", '{}');
        Assert.IsTrue(FindSource(Reply, ReadCodeTok, Item), 'Listed');
        Assert.IsFalse(Item.AsObject().GetBoolean('readOnly'), 'Read only flag as stored');
        Mock.SetResponse('{"driverName":"Mock ODBC","dbmsName":"MockDB","dbmsVersion":"1.0"}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", SourceBody(ReadCodeTok));
        Assert.AreEqual('MockDB', Reply.GetText('dbmsName'), Format(Reply));
        Mock.SetResponse('{"dbmsName":"MockDB","objects":[{"name":"demo","type":"TABLE","columns":[{"name":"id","type":"INTEGER","nullable":false}]}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Schema.Get", SourceBody(ReadCodeTok));
        Assert.AreEqual(1, Reply.GetArray('objects').Count(), Format(Reply));
        Mock.SetResponse('{"columns":["id"],"rows":[{"id":7}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"' + ReadCodeTok + '","sql":"SELECT id FROM demo"}');
        Assert.AreEqual(1, Reply.GetInteger('rowCount'), Format(Reply));

        Mock.Reset();
        Mock.SetResponse('{"affectedRows":2}');
        Assert.AreEqual(2, Client.Execute(ReadCodeTok, 'UPDATE demo SET id = 1', Parameters), 'Execute follows Read only');
        Assert.AreEqual(1, Mock.GetRequest(Request), 'One call');
        Cleanup();
    end;

    /// <summary>Every read type refuses a write source before the transport and before staged input, in English.</summary>
    [Test]
    procedure ReadTypesRefuseWriteSource_1033()
    begin
        VerifyReadTypesRefuse(1033, 'write source');
    end;

    /// <summary>The same refusals in Icelandic.</summary>
    [Test]
    procedure ReadTypesRefuseWriteSource_1039()
    begin
        VerifyReadTypesRefuse(1039, 'skrifuppspretta');
    end;

    /// <summary>A blocked write source gets the blocked refusal.</summary>
    [Test]
    procedure BlockedWriteSource_RefusedAsBlocked()
    var
        Source: Record "ODBC Source ori";
        Reply: JsonObject;
        PreviousFoundationLanguage: Text;
    begin
        Initialize();
        PreviousFoundationLanguage := SetFoundationLanguage(1033);
        CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
        Source.Blocked := true;
        Source.Modify();
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", SourceBody(WriteCodeTok));
        Assert.AreEqual('PreconditionFailed', Reply.GetText('code'), Format(Reply));
        RestoreFoundationLanguage(PreviousFoundationLanguage);
        Assert.IsTrue(Reply.GetText('error').Contains('blocked'), Reply.GetText('error'));
        Cleanup();
    end;

    /// <summary>Source.List leaves write sources out.</summary>
    [Test]
    procedure SourceListLeavesWriteSourcesOut()
    var
        Source: Record "ODBC Source ori";
        Reply: JsonObject;
        Item: JsonToken;
    begin
        Initialize();
        CreateSource(Source, ReadCodeTok, Source.Purpose::Read);
        CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.List", '{}');
        Assert.AreEqual('Success', Reply.GetText('status'), Format(Reply));
        Assert.IsTrue(FindSource(Reply, ReadCodeTok, Item), 'Read source listed');
        Assert.IsFalse(FindSource(Reply, WriteCodeTok, Item), 'Write source left out');
        Cleanup();
    end;

    /// <summary>The guard for later write stories passes only for a complete, enabled write source.</summary>
    [Test]
    procedure Guard_PassesOnlyForEnabledWriteSource()
    var
        Source: Record "ODBC Source ori";
        ReadSource: Record "ODBC Source ori";
        Check: Record "ODBC Source ori";
        Guard: Codeunit "ODBC Write Guard ori";
    begin
        Initialize();
        CreateSource(ReadSource, ReadCodeTok, ReadSource.Purpose::Read);
        ReadSource."Read Only" := false;
        ReadSource.Modify();
        asserterror Guard.AssertCanWrite(ReadSource);
        Assert.ExpectedError('not a write source');

        CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
        asserterror Guard.AssertCanWrite(Source);
        Assert.ExpectedError('Writes are not enabled');

        EnableAsAdmin(Source);
        Guard.AssertCanWrite(Source);

        Check := Source;
        Check.Blocked := true;
        asserterror Guard.AssertCanWrite(Check);
        Assert.ExpectedError('is blocked');

        Check := Source;
        Check."Database Alias" := '';
        asserterror Guard.AssertCanWrite(Check);
        Assert.ExpectedError('needs a database alias');

        // A connection string kept under the id of a removed read source must not pass.
        Check := Source;
        SecretMgt.SetConnectionText(ReadSource.SystemId, FakeConnectionTok);
        Check.SystemId := ReadSource.SystemId;
        asserterror Guard.AssertCanWrite(Check);
        Assert.ExpectedError('connection string');
        Cleanup();
    end;

    /// <summary>The Full set cannot switch writes on by any way of saving, with or without table triggers.</summary>
    [Test]
    procedure FullUser_CannotSwitchOn()
    var
        Source: Record "ODBC Source ori";
        NewSource: Record "ODBC Source ori";
    begin
        Initialize();
        CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
        BindAs(ClientType::Web);
        LowerPermissions.SetExactPermissionSet(FullSetTok);

        Source."Writes Enabled" := true;
        asserterror Source.Modify();
        Assert.ExpectedError(AdminSetTok);
        asserterror Source.Modify(true);
        Assert.ExpectedError(AdminSetTok);
        asserterror Source.Validate("Writes Enabled", true);
        Assert.ExpectedError(AdminSetTok);

        NewSource.Code := OtherCodeTok;
        NewSource.Purpose := NewSource.Purpose::Write;
        NewSource."Database Alias" := AliasTok;
        NewSource."Writes Enabled" := true;
        asserterror NewSource.Insert();
        Assert.ExpectedError(AdminSetTok);
        asserterror NewSource.Insert(true);
        Assert.ExpectedError(AdminSetTok);

        Source.SetRange(Code, WriteCodeTok);
        asserterror Source.ModifyAll("Writes Enabled", true);
        Assert.ExpectedError(AdminSetTok);

        LowerPermissions.SetOutsideO365Scope();
        Assert.IsFalse(StoredEnabled(WriteCodeTok), 'Still off');
        Cleanup();
    end;

    /// <summary>The Read set cannot switch writes on.</summary>
    [Test]
    procedure ReadUser_CannotSwitchOn()
    var
        Source: Record "ODBC Source ori";
    begin
        Initialize();
        CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
        BindAs(ClientType::Web);
        LowerPermissions.SetExactPermissionSet(ReadSetTok);
        Source."Writes Enabled" := true;
        asserterror Source.Modify();
        LowerPermissions.SetOutsideO365Scope();
        Assert.IsFalse(StoredEnabled(WriteCodeTok), 'Still off');
        Cleanup();
    end;

    /// <summary>A rename saves the other fields too, so it cannot carry writes or a new purpose past the rules.</summary>
    [Test]
    procedure Rename_CannotSaveWritesOrPurpose()
    var
        Source: Record "ODBC Source ori";
    begin
        Initialize();
        CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
        // The local test client is itself a web client, so the session stands in for a queued message here.
        BindAs(ClientType::Background);
        Source."Writes Enabled" := true;
        asserterror Source.Rename(OtherCodeTok);
        Assert.ExpectedError('Web Client');
        Source.Get(WriteCodeTok);
        Source.Purpose := Source.Purpose::Read;
        asserterror Source.Rename(OtherCodeTok);
        Assert.ExpectedError('cannot be changed');
        // A plain rename still works and keeps the stored values.
        Source.Get(WriteCodeTok);
        Source.Rename(OtherCodeTok);
        Source.Get(OtherCodeTok);
        Assert.IsFalse(Source."Writes Enabled", 'Writes stay off');
        Assert.AreEqual(Source.Purpose::Write, Source.Purpose, 'Purpose unchanged');
        Cleanup();
    end;

    /// <summary>The administrator switches writes on in the Web Client, and only there.</summary>
    [Test]
    procedure Admin_SwitchesOnInWebClientOnly()
    var
        Source: Record "ODBC Source ori";
        Refused: List of [ClientType];
        Simulated: ClientType;
    begin
        Initialize();
        CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
        Refused.Add(ClientType::Api);
        Refused.Add(ClientType::ODataV4);
        Refused.Add(ClientType::SOAP);
        Refused.Add(ClientType::Background);
        foreach Simulated in Refused do begin
            BindAs(Simulated);
            LowerPermissions.SetExactPermissionSet(AdminSetTok);
            Source.Get(WriteCodeTok);
            Source."Writes Enabled" := true;
            asserterror Source.Modify();
            Assert.ExpectedError('Web Client');
            LowerPermissions.SetOutsideO365Scope();
            Unbind();
        end;

        BindAs(ClientType::Web);
        LowerPermissions.SetExactPermissionSet(AdminSetTok);
        Source.Get(WriteCodeTok);
        Source.Validate("Writes Enabled", true);
        Source.Modify(true);
        LowerPermissions.SetOutsideO365Scope();
        Assert.IsTrue(StoredEnabled(WriteCodeTok), 'On');
        Cleanup();
    end;

    /// <summary>A source with writes on can still be saved and switched off by a user who is not an administrator.</summary>
    [Test]
    procedure FullUser_SavesAndSwitchesOff()
    var
        Source: Record "ODBC Source ori";
    begin
        Initialize();
        CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
        EnableAsAdmin(Source);
        LowerPermissions.SetExactPermissionSet(FullSetTok);
        Source.Description := 'edited';
        Source.Modify();
        Source.Modify(true);
        Assert.IsTrue(StoredEnabled(WriteCodeTok), 'Unchanged fields, no error');
        Source.Validate("Writes Enabled", false);
        Source.Modify(true);
        LowerPermissions.SetOutsideO365Scope();
        Assert.IsFalse(StoredEnabled(WriteCodeTok), 'Off');
        Cleanup();
    end;

    /// <summary>The purpose is fixed once the source is stored.</summary>
    [Test]
    procedure PurposeIsFixed()
    var
        Source: Record "ODBC Source ori";
    begin
        Initialize();
        CreateSource(Source, ReadCodeTok, Source.Purpose::Read);
        asserterror Source.Validate(Purpose, Source.Purpose::Write);
        Assert.ExpectedError('cannot be changed');
        Source.Purpose := Source.Purpose::Write;
        asserterror Source.Modify();
        Assert.ExpectedError('cannot be changed');
        asserterror Source.Modify(true);
        Assert.ExpectedError('cannot be changed');
        Cleanup();
    end;

    /// <summary>A read source never gets writes enabled, not even from an administrator.</summary>
    [Test]
    procedure ReadSource_CannotBeEnabled()
    var
        Source: Record "ODBC Source ori";
    begin
        Initialize();
        CreateSource(Source, ReadCodeTok, Source.Purpose::Read);
        BindAs(ClientType::Web);
        LowerPermissions.SetExactPermissionSet(AdminSetTok);
        Source."Writes Enabled" := true;
        asserterror Source.Modify();
        Assert.ExpectedError('not a write source');
        LowerPermissions.SetOutsideO365Scope();
        Cleanup();
    end;

    /// <summary>Writes need a database alias and no stored connection string.</summary>
    [Test]
    procedure SwitchOn_NeedsAliasAndNoConnectionString()
    var
        Source: Record "ODBC Source ori";
        Donor: Record "ODBC Source ori";
        DonorId: Guid;
    begin
        Initialize();
        CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
        Source."Database Alias" := '';
        Source.Modify();
        Commit();
        BindAs(ClientType::Web);
        Source."Writes Enabled" := true;
        asserterror Source.Modify();
        Assert.ExpectedError('needs a database alias');

        CreateSource(Donor, ReadCodeTok, Donor.Purpose::Read);
        DonorId := Donor.SystemId;
        SecretMgt.SetConnectionText(DonorId, FakeConnectionTok);
        Donor.Delete(false);
        Source.Init();
        Source.Code := OtherCodeTok;
        Source.Purpose := Source.Purpose::Write;
        Source."Database Alias" := AliasTok;
        Source."Writes Enabled" := true;
        Source.SystemId := DonorId;
        asserterror Source.Insert(false, true);
        Assert.ExpectedError('connection string');
        SecretMgt.DeleteAllSecrets(DonorId);
        Cleanup();
    end;

    /// <summary>A new alias, relay connection or transport switches writes off, also in the same save that asks for them.</summary>
    [Test]
    procedure TargetChange_SwitchesWritesOff()
    var
        Source: Record "ODBC Source ori";
        Field: Integer;
        WithTrigger: Boolean;
        TargetFirst: Boolean;
    begin
        Initialize();
        BindAs(ClientType::Web);
        for Field := 1 to 3 do
            foreach WithTrigger in BothValues() do begin
                // Already on, then a new target.
                RemoveSources();
                CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
                EnableAsAdmin(Source);
                ChangeTarget(Source, Field);
                Source.Modify(WithTrigger);
                Assert.IsFalse(StoredEnabled(WriteCodeTok), 'Switched off');

                // Off, and one save that changes the target and asks for writes, in both field orders.
                foreach TargetFirst in BothValues() do begin
                    RemoveSources();
                    CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
                    if TargetFirst then
                        ChangeTarget(Source, Field);
                    Source.Validate("Writes Enabled", true);
                    if not TargetFirst then
                        ChangeTarget(Source, Field);
                    Source.Modify(WithTrigger);
                    Assert.IsFalse(StoredEnabled(WriteCodeTok), 'Saved value is false');
                end;
            end;
        Cleanup();
    end;

    /// <summary>A connection string cannot be stored for a write source; removing one is allowed.</summary>
    [Test]
    procedure WriteSource_RefusesConnectionString()
    var
        Source: Record "ODBC Source ori";
        Kind: Enum "ODBC Secret Kind ori";
        Secret: SecretText;
        Value: Text;
    begin
        Initialize();
        CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
        Value := FakeConnectionTok;
        Secret := Value;
        asserterror SecretMgt.SetSecret(Source.SystemId, Kind::ConnectionString, Secret);
        Assert.ExpectedError('database alias');
        asserterror SecretMgt.SetSecret(Source.SystemId, Kind::ConnectionString, Value);
        Assert.ExpectedError('database alias');
        asserterror SecretMgt.SetConnectionText(Source.SystemId, Value);
        Assert.ExpectedError('database alias');
        SecretMgt.SetConnectionText(Source.SystemId, '');
        SecretMgt.SetSecret(Source.SystemId, Kind::ConnectionString, '');
        Assert.IsFalse(SecretMgt.HasSecret(Source.SystemId, Kind::ConnectionString), 'Nothing stored');
        Cleanup();
    end;

    /// <summary>Setup validation asks a write source for its database alias, not for a connection string.</summary>
    [Test]
    procedure ValidateSetup_WriteSourceNeedsAlias()
    var
        Source: Record "ODBC Source ori";
        Validation: Codeunit "ODBC Setup Validation ori";
    begin
        Initialize();
        CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
        Validation.ValidateSetup(WriteCodeTok);
        Source."Database Alias" := '';
        Source.Modify();
        asserterror Validation.ValidateSetup(WriteCodeTok);
        Assert.ExpectedError('needs a database alias');
        Cleanup();
    end;

    /// <summary>A write source can be created on the card, and its purpose is locked afterwards.</summary>
    [Test]
    procedure Card_CreatesWriteSourceAndLocksPurpose()
    var
        Source: Record "ODBC Source ori";
        Card: TestPage "ODBC Source Card ori";
    begin
        Initialize();
        Card.OpenNew();
        Card.Code.SetValue(OtherCodeTok);
        Assert.IsFalse(Source.Get(OtherCodeTok), 'Not saved when the user leaves Code');
        Assert.IsTrue(Card.Purpose.Editable(), 'Purpose selectable');
        Card.Purpose.SetValue(Source.Purpose::Write);
        Card.Close();
        Source.Get(OtherCodeTok);
        Assert.AreEqual(Source.Purpose::Write, Source.Purpose, 'Write source created');

        Card.OpenEdit();
        Card.GoToRecord(Source);
        Assert.IsFalse(Card.Purpose.Editable(), 'Purpose locked');
        Assert.IsTrue(Card."Writes Enabled".Editable(), 'Writes enabled editable on a write source');
        Card.Close();
        Cleanup();
    end;

    local procedure VerifyReadTypesRefuse(LanguageId: Integer; Expected: Text)
    var
        Source: Record "ODBC Source ori";
        Types: List of [Enum "Message Type ori"];
        MessageType: Enum "Message Type ori";
        Reply: JsonObject;
        Request: JsonObject;
        Body: Text;
        PreviousFoundationLanguage: Text;
    begin
        Initialize();
        PreviousFoundationLanguage := SetFoundationLanguage(LanguageId);
        GlobalLanguage(LanguageId);
        CreateSource(Source, WriteCodeTok, Source.Purpose::Write);
        Types.Add(Enum::"Message Type ori"::"ODBC.Source.Test");
        Types.Add(Enum::"Message Type ori"::"ODBC.Schema.Get");
        Types.Add(Enum::"Message Type ori"::"ODBC.Query.Run");
        foreach MessageType in Types do begin
            // The unknown staged id would answer RecordNotFound if staged input were read first.
            Body := SourceBody(WriteCodeTok);
            if MessageType = MessageType::"ODBC.Query.Run" then
                Body := '{"source":"' + WriteCodeTok + '","sqlStagingId":"11111111-2222-3333-4444-555555555555"}';
            Reply := Invoke(MessageType, Body);
            Assert.AreEqual('PreconditionFailed', Reply.GetText('code'), Format(Reply));
            Assert.IsTrue(Reply.GetText('error').Contains(Expected), Reply.GetText('error'));
            Assert.IsTrue(Reply.GetText('nextStep').Contains('ODBC.Source.List'), Reply.GetText('nextStep'));
        end;
        Assert.AreEqual(0, Mock.GetRequest(Request), 'No transport call');
        RestoreFoundationLanguage(PreviousFoundationLanguage);
        Cleanup();
    end;

    // The Dispatcher answers in the Foundation language, not in the session language.
    local procedure SetFoundationLanguage(LanguageId: Integer) Previous: Text
    var
        Language: Record Language;
    begin
        Language.SetRange("Windows Language ID", LanguageId);
        Language.FindFirst();
        Previous := SwapFoundationLanguage(Language.Code);
        Commit();
    end;

    local procedure RestoreFoundationLanguage(Previous: Text)
    begin
        SwapFoundationLanguage(Previous);
        Commit();
    end;

    local procedure SwapFoundationLanguage(NewCode: Text) Previous: Text
    var
        Setup: Record "Setup ori";
        SetupRef: RecordRef;
        LanguageField: FieldRef;
    begin
        Setup.GetRecordOnce();
        SetupRef.GetTable(Setup);
        LanguageField := SetupRef.Field(14);
        Previous := Format(LanguageField.Value);
        LanguageField.Value := NewCode;
        SetupRef.Modify();
    end;

    local procedure Initialize()
    var
        Relay: Record "ODBC Relay Connection ori";
        Value: Text;
    begin
        LowerPermissions.SetOutsideO365Scope();
        Unbind();
        Cleanup();
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Relay.Code := RelayCodeTok;
        Relay."Relay Namespace" := 'unit.invalid';
        Relay."Hybrid Connection Name" := 'mock';
        Relay."SAS Key Name" := 'mock';
        Relay.Insert(true);
        Value := 'fake-relay-key';
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Value);
    end;

    local procedure CreateSource(var Source: Record "ODBC Source ori"; SourceCode: Code[20]; Purpose: Enum "ODBC Source Purpose ori")
    begin
        Source.Init();
        Source.Code := SourceCode;
        Source.Purpose := Purpose;
        Source."Relay Connection Code" := RelayCodeTok;
        Source.Transport := Source.Transport::Mock;
        Source."Database Alias" := AliasTok;
        Source.Insert(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, FakeKeyTok);
        Source.Get(SourceCode);
        // An expected error rolls back to the last commit; the fixture must survive it.
        Commit();
    end;

    local procedure ChangeTarget(var Source: Record "ODBC Source ori"; Field: Integer)
    begin
        case Field of
            1:
                Source.Validate("Database Alias", 'another-alias');
            2:
                Source.Validate("Relay Connection Code", '');
            3:
                Source.Validate(Transport, Source.Transport::Relay);
        end;
    end;

    local procedure EnableAsAdmin(var Source: Record "ODBC Source ori")
    var
        Stub: Codeunit "ODBC Client Type Stub ori";
    begin
        Stub.SetClientType(ClientType::Web);
        if BindSubscription(Stub) then;
        Source.Get(Source.Code);
        Source.Validate("Writes Enabled", true);
        Source.Modify(true);
        if UnbindSubscription(Stub) then;
        Commit();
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

    local procedure StoredEnabled(SourceCode: Code[20]): Boolean
    var
        Source: Record "ODBC Source ori";
    begin
        Source.Get(SourceCode);
        exit(Source."Writes Enabled");
    end;

    local procedure SourceBody(SourceCode: Code[20]): Text
    begin
        exit('{"source":"' + SourceCode + '"}');
    end;

    local procedure FindSource(Reply: JsonObject; SourceCode: Code[20]; var Item: JsonToken): Boolean
    begin
        foreach Item in Reply.GetArray('sources') do
            if Item.AsObject().GetText('code') = SourceCode then
                exit(true);
        exit(false);
    end;

    local procedure Invoke(MessageType: Enum "Message Type ori"; Body: Text) Reply: JsonObject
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
        Dispatcher.Execute(MessageType, Enum::"Message Version ori"::"1.0", '', 'XW124', 'application/json', Request, Response, ResponseType, true);
        GlobalLanguage(UserLanguage);
        Response.GetSubText(TextResponse, 1);
        Assert.IsTrue(Reply.ReadFrom(TextResponse), 'Structured dispatch response');
    end;

    local procedure RemoveSources()
    var
        Source: Record "ODBC Source ori";
    begin
        Source.SetFilter(Code, '%1|%2|%3', ReadCodeTok, WriteCodeTok, OtherCodeTok);
        Source.DeleteAll(true);
    end;

    local procedure Cleanup()
    var
        Relay: Record "ODBC Relay Connection ori";
    begin
        LowerPermissions.SetOutsideO365Scope();
        Unbind();
        RemoveSources();
        if Relay.Get(RelayCodeTok) then
            Relay.Delete(true);
        Mock.Reset();
        if OriginalLanguage <> 0 then
            GlobalLanguage(OriginalLanguage);
        OriginalLanguage := 0;
    end;
}
