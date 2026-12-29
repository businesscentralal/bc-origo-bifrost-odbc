namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.Globalization;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Issue 147: a caller without the ODBC permission set is refused by six message types, gets no ODBC data and sends nothing.
/// Every call goes through the public Dispatcher. The control repeats the same request with only the ODBC permission set added,
/// so a fault in the fixture cannot pass as a refusal. Mock transport and own rows only.
/// </summary>
codeunit 98103 "ODBC Role Refusal Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Lib: Codeunit "ODBC Mapping Lib ori";
        Mock: Codeunit "ODBC Mock Transport ori";
        ClientTypeStub: Codeunit "ODBC Client Type Stub ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        OriginalLanguage: Integer;
        OriginalDefaultLanguage: Text;
        LanguageChanged: Boolean;
        ApiRoleTok: Label 'BIFROST API ori', Locked = true;
        ReadRoleTok: Label 'BIFROST ODBCRead ori', Locked = true;
        WriteRoleTok: Label 'BIFROST ODBCWrt ori', Locked = true;
        FixtureRoleTok: Label 'ODBC Write Test ori', Locked = true;
        SourceCodeTok: Label 'X147READ', Locked = true;
        DescriptionTok: Label 'X147 protected description', Locked = true;
        RowValueTok: Label 'X147 protected value', Locked = true;
        TableTok: Label 'X147ProtectedTable', Locked = true;
        SqlTok: Label 'SELECT Name FROM X147ProtectedTable', Locked = true;
        FakeKeyTok: Label '0123456789abcdef', Locked = true;
        ReadEnglishTok: Label 'You do not have permission to use ODBC sources.', Locked = true;
        ReadIcelandicTok: Label 'Þú hefur ekki heimild til að nota ODBC-uppsprettur.', Locked = true;
        WriteEnglishTok: Label 'You do not have permission to use ODBC write mappings.', Locked = true;
        WriteIcelandicTok: Label 'Þú hefur ekki heimild til að nota ODBC-skrifvarpanir.', Locked = true;
        NextEnglishTok: Label 'Ask an administrator to assign the permission set %1.', Locked = true;
        NextIcelandicTok: Label 'Biddu kerfisstjóra um að úthluta heimildasafninu %1.', Locked = true;

    /// <summary>ODBC.Source.List without the read role, LCID 1033.</summary>
    [Test]
    procedure SourceList_WithoutReadRole_IsRefused_1033()
    begin
        VerifyReadRefused(Enum::"Message Type ori"::"ODBC.Source.List", 1033);
    end;

    /// <summary>ODBC.Source.List without the read role, LCID 1039.</summary>
    [Test]
    procedure SourceList_WithoutReadRole_IsRefused_1039()
    begin
        VerifyReadRefused(Enum::"Message Type ori"::"ODBC.Source.List", 1039);
    end;

    /// <summary>ODBC.Source.Test without the read role, LCID 1033.</summary>
    [Test]
    procedure SourceTest_WithoutReadRole_IsRefused_1033()
    begin
        VerifyReadRefused(Enum::"Message Type ori"::"ODBC.Source.Test", 1033);
    end;

    /// <summary>ODBC.Source.Test without the read role, LCID 1039.</summary>
    [Test]
    procedure SourceTest_WithoutReadRole_IsRefused_1039()
    begin
        VerifyReadRefused(Enum::"Message Type ori"::"ODBC.Source.Test", 1039);
    end;

    /// <summary>ODBC.Schema.Get without the read role, LCID 1033.</summary>
    [Test]
    procedure SchemaGet_WithoutReadRole_IsRefused_1033()
    begin
        VerifyReadRefused(Enum::"Message Type ori"::"ODBC.Schema.Get", 1033);
    end;

    /// <summary>ODBC.Schema.Get without the read role, LCID 1039.</summary>
    [Test]
    procedure SchemaGet_WithoutReadRole_IsRefused_1039()
    begin
        VerifyReadRefused(Enum::"Message Type ori"::"ODBC.Schema.Get", 1039);
    end;

    /// <summary>ODBC.Query.Run without the read role, LCID 1033.</summary>
    [Test]
    procedure QueryRun_WithoutReadRole_IsRefused_1033()
    begin
        VerifyReadRefused(Enum::"Message Type ori"::"ODBC.Query.Run", 1033);
    end;

    /// <summary>ODBC.Query.Run without the read role, LCID 1039.</summary>
    [Test]
    procedure QueryRun_WithoutReadRole_IsRefused_1039()
    begin
        VerifyReadRefused(Enum::"Message Type ori"::"ODBC.Query.Run", 1039);
    end;

    /// <summary>ODBC.Write.Run with the read role but without the write role, LCID 1033.</summary>
    [Test]
    procedure WriteRun_WithoutWriteRole_IsRefused_1033()
    begin
        VerifyWriteRunRefused(1033);
    end;

    /// <summary>ODBC.Write.Run with the read role but without the write role, LCID 1039.</summary>
    [Test]
    procedure WriteRun_WithoutWriteRole_IsRefused_1039()
    begin
        VerifyWriteRunRefused(1039);
    end;

    /// <summary>ODBC.WriteRun.Get with the read role but without the write role, LCID 1033.</summary>
    [Test]
    procedure WriteRunGet_WithoutWriteRole_IsRefused_1033()
    begin
        VerifyWriteRunGetRefused(1033);
    end;

    /// <summary>ODBC.WriteRun.Get with the read role but without the write role, LCID 1039.</summary>
    [Test]
    procedure WriteRunGet_WithoutWriteRole_IsRefused_1039()
    begin
        VerifyWriteRunGetRefused(1039);
    end;

    /// <summary>The errors chapter of the four read types lists PermissionDenied and names the read role once.</summary>
    [Test]
    procedure ReadTypes_ErrorsChapterListsPermissionDenied()
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        MessageTypes: List of [Enum "Message Type ori"];
        Contract: JsonObject;
        Entry: JsonToken;
        EntryText: Text;
        Found: Integer;
    begin
        MessageTypes.Add(MessageType::"ODBC.Source.List");
        MessageTypes.Add(MessageType::"ODBC.Source.Test");
        MessageTypes.Add(MessageType::"ODBC.Schema.Get");
        MessageTypes.Add(MessageType::"ODBC.Query.Run");
        foreach MessageType in MessageTypes do begin
            Clear(Contract);
            Contracts.GetContract(MessageType, Contract);
            Found := 0;
            foreach Entry in Contract.GetArray('errors') do begin
                Entry.WriteTo(EntryText);
                if EntryText.Contains('"PermissionDenied"') then begin
                    Found += 1;
                    Assert.IsTrue(EntryText.Contains(ReadRoleTok), EntryText);
                end;
            end;
            Assert.AreEqual(1, Found, Format(MessageType) + ': PermissionDenied entries');
        end;
    end;

    local procedure VerifyReadRefused(MessageType: Enum "Message Type ori"; LanguageId: Integer)
    var
        Source: Record "ODBC Source ori";
        Denied: JsonObject;
        Allowed: JsonObject;
        AllowedText: Text;
        CanReadDenied: Boolean;
        CanReadAllowed: Boolean;
        DeniedCalls: Integer;
        AllowedCalls: Integer;
    begin
        // [GIVEN] A read source with a prepared answer, and a caller with BIFROST API ori only.
        Initialize(LanguageId);
        CreateReadSource();
        SetReadReplies();
        LowerPermissions.SetExactPermissionSet(ApiRoleTok);
        CanReadDenied := Source.ReadPermission();
        // [WHEN] The caller sends a valid request.
        Denied := Invoke(MessageType, ReadRequest(MessageType));
        DeniedCalls := MockCalls();
        // [WHEN] The same request is sent after the read role is added.
        LowerPermissions.SetOutsideO365Scope();
        SetReadReplies();
        LowerPermissions.SetExactPermissionSet(ApiRoleTok);
        LowerPermissions.AddPermissionSet(ReadRoleTok);
        CanReadAllowed := Source.ReadPermission();
        Allowed := Invoke(MessageType, ReadRequest(MessageType));
        AllowedCalls := MockCalls();
        Finish();
        // [THEN] The first call is refused by the ODBC app and sends nothing.
        Assert.IsFalse(CanReadDenied, 'The caller must not be able to read ODBC sources');
        AssertDenied(Denied, LanguageId, ReadEnglishTok, ReadIcelandicTok, ReadRoleTok);
        Assert.AreEqual(0, DeniedCalls, 'Calls to the agent from the refused request');
        // [THEN] The control succeeds and returns the data that the refusal left out.
        Assert.IsTrue(CanReadAllowed, 'The read role reads ODBC sources');
        AllowedText := AsText(Allowed);
        Assert.AreEqual('Success', Allowed.GetText('status'), AllowedText);
        case MessageType of
            MessageType::"ODBC.Source.List":
                Assert.IsTrue(AllowedText.Contains(DescriptionTok), AllowedText);
            MessageType::"ODBC.Source.Test":
                Assert.IsTrue(AllowedText.Contains('Mock ODBC'), AllowedText);
            MessageType::"ODBC.Schema.Get":
                Assert.IsTrue(AllowedText.Contains(TableTok), AllowedText);
            MessageType::"ODBC.Query.Run":
                Assert.IsTrue(AllowedText.Contains(RowValueTok), AllowedText);
        end;
        if MessageType <> MessageType::"ODBC.Source.List" then
            Assert.IsTrue(AllowedCalls > 0, 'The control reaches the agent');
    end;

    local procedure VerifyWriteRunRefused(LanguageId: Integer)
    var
        WriteRun: Record "ODBC Write Run ori";
        Denied: JsonObject;
        Allowed: JsonObject;
        PreviewId: Text;
        Request: Text;
        CanRead: Boolean;
        StatusAfter: Enum "ODBC Write Run Status ori";
        SentBatches: Integer;
        DeniedCalls: Integer;
        AllowedCalls: Integer;
    begin
        // [GIVEN] A preview of three rows, made by the same user, and a caller with the read role only.
        Initialize(LanguageId);
        CreateWriteFixture();
        PreviewId := NewPreview();
        Request := '{"previewId":"' + PreviewId + '","expectedCount":3}';
        SetWriteReplies();
        CanRead := LowerToReadRole();
        // [WHEN] The caller runs the preview.
        Denied := Invoke(Enum::"Message Type ori"::"ODBC.Write.Run", Request);
        DeniedCalls := MockCalls();
        LowerPermissions.SetOutsideO365Scope();
        GetRun(PreviewId, WriteRun);
        StatusAfter := WriteRun.Status;
        SentBatches := CountSentBatches(PreviewId);
        // [WHEN] The same request is sent after the write role is added.
        SetWriteReplies();
        LowerToReadRole();
        LowerPermissions.AddPermissionSet(WriteRoleTok);
        Allowed := Invoke(Enum::"Message Type ori"::"ODBC.Write.Run", Request);
        AllowedCalls := MockCalls();
        Finish();
        // [THEN] The first call is refused, sends nothing and leaves the preview as it was.
        Assert.IsFalse(CanRead, 'The caller must not be able to read write mappings or write runs');
        AssertDenied(Denied, LanguageId, WriteEnglishTok, WriteIcelandicTok, WriteRoleTok);
        Assert.AreEqual(0, DeniedCalls, 'Calls to the agent from the refused request');
        Assert.AreEqual(WriteRun.Status::Previewed, StatusAfter, 'The run is still Previewed');
        Assert.AreEqual(0, SentBatches, 'Batches marked as sent');
        // [THEN] The control writes.
        Assert.AreEqual('Success', Allowed.GetText('status'), AsText(Allowed));
        Assert.AreEqual('Completed', Allowed.GetText('runStatus'), AsText(Allowed));
        Assert.IsTrue(AllowedCalls > 0, 'The control reaches the agent');
    end;

    local procedure VerifyWriteRunGetRefused(LanguageId: Integer)
    var
        Denied: JsonObject;
        Allowed: JsonObject;
        Completed: JsonObject;
        RunId: Text;
        Request: Text;
        CanRead: Boolean;
        DeniedCalls: Integer;
    begin
        // [GIVEN] A completed run and a caller with the read role only.
        Initialize(LanguageId);
        CreateWriteFixture();
        RunId := NewPreview();
        SetWriteReplies();
        Completed := Invoke(Enum::"Message Type ori"::"ODBC.Write.Run", '{"previewId":"' + RunId + '","expectedCount":3}');
        Assert.AreEqual('Success', Completed.GetText('status'), AsText(Completed));
        Request := '{"runId":"' + RunId + '"}';
        Mock.Reset();
        CanRead := LowerToReadRole();
        // [WHEN] The caller reads the run.
        Denied := Invoke(Enum::"Message Type ori"::"ODBC.WriteRun.Get", Request);
        DeniedCalls := MockCalls();
        Mock.Reset();
        // [WHEN] The same request is sent after the write role is added.
        LowerPermissions.AddPermissionSet(WriteRoleTok);
        Allowed := Invoke(Enum::"Message Type ori"::"ODBC.WriteRun.Get", Request);
        Finish();
        // [THEN] The first call is refused and sends nothing.
        Assert.IsFalse(CanRead, 'The caller must not be able to read write mappings or write runs');
        AssertDenied(Denied, LanguageId, WriteEnglishTok, WriteIcelandicTok, WriteRoleTok);
        Assert.AreEqual(0, DeniedCalls, 'Calls to the agent from the refused request');
        // [THEN] The control returns the run.
        Assert.AreEqual('Success', Allowed.GetText('status'), AsText(Allowed));
        Assert.AreEqual('Completed', Allowed.GetText('runStatus'), AsText(Allowed));
    end;

    // The code alone proves nothing: Foundation answers PermissionDenied itself when a group has the message type disabled.
    local procedure AssertDenied(Reply: JsonObject; LanguageId: Integer; EnglishText: Text; IcelandicText: Text; RoleName: Text)
    var
        AllowedKeys: List of [Text];
        KeyName: Text;
        ReplyText: Text;
        ExpectedText: Text;
        ExpectedNextStep: Text;
    begin
        ReplyText := AsText(Reply);
        ExpectedText := EnglishText;
        ExpectedNextStep := StrSubstNo(NextEnglishTok, RoleName);
        if LanguageId = 1039 then begin
            ExpectedText := IcelandicText;
            ExpectedNextStep := StrSubstNo(NextIcelandicTok, RoleName);
        end;
        Assert.AreEqual('Error', Reply.GetText('status'), ReplyText);
        Assert.AreEqual('PermissionDenied', Reply.GetText('code'), ReplyText);
        Assert.AreEqual(ExpectedText, Reply.GetText('error'), ReplyText);
        Assert.AreEqual(ExpectedNextStep, Reply.GetText('nextStep'), ReplyText);
        // hint is Foundation's own pointer to the help of the message type. The checks below cover its text too.
        AllowedKeys.AddRange('status', 'code', 'error', 'parameter', 'expected', 'nextStep', 'warnings', 'hint');
        foreach KeyName in Reply.Keys() do
            Assert.IsTrue(AllowedKeys.Contains(KeyName), 'Unexpected key ' + KeyName + ' in ' + ReplyText);
        AssertAbsent(ReplyText, SourceCodeTok);
        AssertAbsent(ReplyText, DescriptionTok);
        AssertAbsent(ReplyText, RowValueTok);
        AssertAbsent(ReplyText, TableTok);
        AssertAbsent(ReplyText, 'SELECT');
        AssertAbsent(ReplyText, 'Mock ODBC');
        AssertAbsent(ReplyText, Lib.SourceCode());
        AssertAbsent(ReplyText, Lib.MappingCode());
        AssertAbsent(ReplyText, 'write-alias');
        AssertAbsent(ReplyText, 'MERGE');
        AssertAbsent(ReplyText, 'runStatus');
        AssertAbsent(ReplyText, 'Count');
    end;

    local procedure AssertAbsent(ReplyText: Text; Value: Text)
    begin
        Assert.IsFalse(ReplyText.Contains(Value), 'The refusal must not hold ' + Value + ': ' + ReplyText);
    end;

    // Returns whether the lowered caller can read any table of the write path.
    local procedure LowerToReadRole(): Boolean
    var
        Mapping: Record "ODBC Write Mapping ori";
        WriteRun: Record "ODBC Write Run ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
    begin
        LowerPermissions.SetExactPermissionSet(ApiRoleTok);
        LowerPermissions.AddPermissionSet(ReadRoleTok);
        LowerPermissions.AddPermissionSet(FixtureRoleTok);
        exit(Mapping.ReadPermission() or WriteRun.ReadPermission() or BatchRecord.ReadPermission());
    end;

    local procedure ReadRequest(MessageType: Enum "Message Type ori"): Text
    begin
        case MessageType of
            MessageType::"ODBC.Source.List":
                exit('{}');
            MessageType::"ODBC.Query.Run":
                exit('{"source":"' + SourceCodeTok + '","sql":"' + SqlTok + '"}');
            else
                exit('{"source":"' + SourceCodeTok + '"}');
        end;
    end;

    local procedure SetReadReplies()
    begin
        Mock.Reset();
        Mock.SetReplyFor('TestConnection', '{"driverName":"Mock ODBC","dbmsName":"MockDB","dbmsVersion":"1.0"}');
        Mock.SetReplyFor('GetSchema', '{"dbmsName":"MockDB","objects":[{"name":"' + TableTok + '","type":"TABLE","columns":[]}]}');
        Mock.SetReplyFor(TableTok, '{"columns":["Name"],"rows":[{"Name":"' + RowValueTok + '"}]}');
    end;

    local procedure SetWriteReplies()
    begin
        Mock.Reset();
        Mock.SetReplyFor('MERGE INTO', '{"affectedRows":3}');
        Mock.SetReplyFor('COUNT(*)', '{"rows":[{"row_count":3}]}');
    end;

    local procedure MockCalls(): Integer
    var
        Request: JsonObject;
    begin
        exit(Mock.GetRequest(Request));
    end;

    // Omit Commit is off: ODBC.Write.Run refuses it before it checks the permission.
    local procedure Invoke(MessageType: Enum "Message Type ori"; Body: Text) Reply: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Request: BigText;
        Response: BigText;
        ResponseType: Text[100];
        ReplyText: Text;
        SessionLanguage: Integer;
    begin
        Commit();
        Request.AddText(Body);
        SessionLanguage := GlobalLanguage();
        Dispatcher.Execute(MessageType, Enum::"Message Version ori"::"1.0", '', SourceCodeTok, 'application/json', Request, Response, ResponseType, false);
        GlobalLanguage(SessionLanguage);
        Response.GetSubText(ReplyText, 1);
        Assert.IsTrue(Reply.ReadFrom(ReplyText), 'Structured Dispatcher response');
    end;

    local procedure NewPreview(): Text
    var
        Reply: JsonObject;
    begin
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Write.Preview", '{"mapping":"' + Lib.MappingCode() + '"}');
        Assert.AreEqual('Success', Reply.GetText('status'), AsText(Reply));
        Assert.AreEqual(3, Reply.GetInteger('rowCount'), AsText(Reply));
        exit(Reply.GetText('previewId'));
    end;

    local procedure GetRun(RunId: Text; var WriteRun: Record "ODBC Write Run ori")
    var
        Id: Guid;
    begin
        Evaluate(Id, RunId);
        WriteRun.Get(Id);
    end;

    local procedure CountSentBatches(RunId: Text): Integer
    var
        Batch: Record "ODBC Write Batch ori";
    begin
        Batch.SetFilter("Run ID", RunId);
        Batch.SetFilter("Sent At", '<>%1', 0DT);
        exit(Batch.Count());
    end;

    local procedure AsText(Value: JsonObject) Result: Text
    begin
        Value.WriteTo(Result);
    end;

    // Cleans first, so a failed test leaves nothing for the next one.
    local procedure Initialize(LanguageId: Integer)
    begin
        Finish();
        OriginalLanguage := GlobalLanguage();
        SetDefaultLanguage(LanguageId);
    end;

    local procedure CreateReadSource()
    var
        Relay: Record "ODBC Relay Connection ori";
        Source: Record "ODBC Source ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Value: Text;
    begin
        Relay.Init();
        Relay.Code := SourceCodeTok;
        Relay."Relay Namespace" := 'unit.invalid';
        Relay."Hybrid Connection Name" := 'mock';
        Relay."SAS Key Name" := 'mock';
        Relay.Insert(true);
        Value := 'fake-relay-key';
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Value);
        Source.Init();
        Source.Code := SourceCodeTok;
        Source.Description := DescriptionTok;
        Source."Relay Connection Code" := Relay.Code;
        Source.Transport := Source.Transport::Mock;
        Source."Database Alias" := 'read-alias';
        Source."Read Only" := true;
        Source."Row Cap" := 10;
        Source."Timeout (s)" := 10;
        Source.Insert(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, FakeKeyTok);
        Commit();
    end;

    local procedure CreateWriteFixture()
    var
        Fixture: Record "ODBC Write Fixture ori";
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        Source: Record "ODBC Source ori";
        MappingRelease: Codeunit "ODBC Mapping Release ori";
        Index: Integer;
    begin
        Lib.CreateFixture();
        Source.Get(Lib.SourceCode());
        Source."Read Only" := false;
        ClientTypeStub.SetClientType(ClientType::Web);
        BindSubscription(ClientTypeStub);
        Source.Validate("Writes Enabled", true);
        Source.Modify(true);
        MappingField.SetRange("Mapping Code", Lib.MappingCode());
        MappingField.DeleteAll();
        Lib.AddField(Lib.MappingCode(), Fixture.FieldNo("Entry No."), 'Entry', true);
        Lib.AddField(Lib.MappingCode(), Fixture.FieldNo("Text Value"), 'Name', false);
        Mapping.Get(Lib.MappingCode());
        Mapping."Source Table ID" := Database::"ODBC Write Fixture ori";
        Mapping."Rows per Batch" := 100;
        Mapping.Modify();
        Lib.ClearCatalogue();
        Lib.AddColumn('Entry', 'int', 4, '');
        Lib.AddColumn('Name', 'nvarchar', 4096, 'nullable');
        Lib.AddColumn('BifrostRunId', 'uniqueidentifier', 16, 'nullable');
        Lib.AddColumn('BifrostBatchNo', 'int', 4, 'nullable');
        Lib.AddIndexColumn(1, 'Entry');
        MappingRelease.Release(Mapping.Code);
        UnbindSubscription(ClientTypeStub);
        for Index := 1 to 3 do begin
            Fixture.Init();
            Fixture."Entry No." := Index;
            Clear(Fixture.SystemId);
            Fixture."Text Value" := RowValueTok;
            Fixture.Insert();
        end;
        Commit();
    end;

    local procedure SetDefaultLanguage(LanguageId: Integer)
    var
        Setup: Record "Setup ori";
        Language: Record Language;
        SetupRef: RecordRef;
        LanguageField: FieldRef;
    begin
        Setup.GetRecordOnce();
        SetupRef.GetTable(Setup);
        // 14 = Default Language, which decides the language of a Dispatcher reply.
        LanguageField := SetupRef.Field(14);
        OriginalDefaultLanguage := Format(LanguageField.Value());
        Language.SetRange("Windows Language ID", LanguageId);
        Language.FindFirst();
        LanguageField.Value := Language.Code;
        SetupRef.Modify();
        LanguageChanged := true;
        GlobalLanguage(LanguageId);
        Commit();
    end;

    local procedure Finish()
    begin
        LowerPermissions.SetOutsideO365Scope();
        if UnbindSubscription(ClientTypeStub) then;
        RemoveReadSource();
        RemoveWriteFixture();
        RestoreLanguage();
        Commit();
    end;

    local procedure RemoveReadSource()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
    begin
        if Source.Get(SourceCodeTok) then
            Source.Delete(true);
        if Relay.Get(SourceCodeTok) then
            Relay.Delete(true);
        Mock.Reset();
    end;

    local procedure RemoveWriteFixture()
    var
        Fixture: Record "ODBC Write Fixture ori";
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
    begin
        WriteRun.SetRange("Mapping Code", Lib.MappingCode());
        if WriteRun.FindSet() then
            repeat
                Batch.SetRange("Run ID", WriteRun."Run ID");
                Batch.DeleteAll();
                BatchRecord.SetRange("Run ID", WriteRun."Run ID");
                BatchRecord.DeleteAll();
            until WriteRun.Next() = 0;
        WriteRun.DeleteAll();
        Fixture.DeleteAll();
        Lib.Cleanup();
    end;

    local procedure RestoreLanguage()
    var
        Setup: Record "Setup ori";
        SetupRef: RecordRef;
        LanguageField: FieldRef;
    begin
        if not LanguageChanged then
            exit;
        Setup.GetRecordOnce();
        SetupRef.GetTable(Setup);
        LanguageField := SetupRef.Field(14);
        LanguageField.Value := OriginalDefaultLanguage;
        SetupRef.Modify();
        GlobalLanguage(OriginalLanguage);
        LanguageChanged := false;
    end;
}
