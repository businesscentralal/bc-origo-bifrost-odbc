namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.Globalization;
using System.TestLibraries.Utilities;

/// <summary>Issue #100: safe failure-stage tokens through Dispatcher and the mock relay seam, without HTTP.</summary>
codeunit 98168 "ODBC Failure Stage Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Mock: Codeunit "ODBC Mock Transport ori";
        OriginalLanguage: Integer;
        OriginalDefaultLanguage: Text;
        EnglishErrorLbl: Label 'The ODBC read could not be completed.', Locked = true;
        EnglishNextLbl: Label 'Check the source setup and agent availability, then retry.', Locked = true;
        IcelandicErrorLbl: Label 'Ekki tókst að ljúka ODBC-lestri.', Locked = true;
        IcelandicNextLbl: Label 'Athugaðu uppsetningu uppsprettu og aðgengi miðlara og reyndu aftur.', Locked = true;
        SecretTok: Label 'password=secret https://evil.example/a SELECT id 0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d Simulated', Locked = true;
        ProbeErrTok: Label 'invalid database detection', Locked = true;
        ProbeErrIsTok: Label 'ógildum lýsigögnum', Locked = true;
        CollisionTok: Label 'STAGECOLLIDE', Locked = true;

    /// <summary>A successful read omits the stage, including the call after a failed one, in LCID 1033.</summary>
    [Test]
    procedure Success_1033()
    begin
        Initialize(1033);
        VerifySuccess();
        Cleanup();
    end;

    /// <summary>A successful read omits the stage, including the call after a failed one, in LCID 1039.</summary>
    [Test]
    procedure Success_1039()
    begin
        Initialize(1039);
        VerifySuccess();
        Cleanup();
    end;

    /// <summary>A relay send that does not leave Business Central is relaySend in LCID 1033.</summary>
    [Test]
    procedure RelaySend_1033()
    begin
        Initialize(1033);
        VerifyRelay(false, 0, 'relaySend', 0);
        Cleanup();
    end;

    /// <summary>A relay send that does not leave Business Central is relaySend in LCID 1039.</summary>
    [Test]
    procedure RelaySend_1039()
    begin
        Initialize(1039);
        VerifyRelay(false, 0, 'relaySend', 0);
        Cleanup();
    end;

    /// <summary>A non-success HTTP status is relayStatus, and only 100 to 599 is returned, in LCID 1033.</summary>
    [Test]
    procedure RelayStatus_1033()
    begin
        Initialize(1033);
        VerifyRelay(true, 503, 'relayStatus', 503);
        VerifyRelay(true, 99, 'relayStatus', 0);
        VerifyRelay(true, 600, 'relayStatus', 0);
        Cleanup();
    end;

    /// <summary>A non-success HTTP status is relayStatus, and only 100 to 599 is returned, in LCID 1039.</summary>
    [Test]
    procedure RelayStatus_1039()
    begin
        Initialize(1039);
        VerifyRelay(true, 503, 'relayStatus', 503);
        VerifyRelay(true, 99, 'relayStatus', 0);
        VerifyRelay(true, 600, 'relayStatus', 0);
        Cleanup();
    end;

    /// <summary>An unreadable relay body is replyUnreadable in LCID 1033.</summary>
    [Test]
    procedure ReplyUnreadable_1033()
    begin
        Initialize(1033);
        VerifyReplyUnreadable();
        Cleanup();
    end;

    /// <summary>An unreadable relay body is replyUnreadable in LCID 1039.</summary>
    [Test]
    procedure ReplyUnreadable_1039()
    begin
        Initialize(1039);
        VerifyReplyUnreadable();
        Cleanup();
    end;

    /// <summary>An agent error keeps the token and drops the agent text in LCID 1033.</summary>
    [Test]
    procedure AgentError_1033()
    begin
        Initialize(1033);
        VerifyAgentError();
        Cleanup();
    end;

    /// <summary>An agent error keeps the token and drops the agent text in LCID 1039.</summary>
    [Test]
    procedure AgentError_1039()
    begin
        Initialize(1039);
        VerifyAgentError();
        Cleanup();
    end;

    /// <summary>An older agent shape is agentVersion in LCID 1033.</summary>
    [Test]
    procedure AgentVersion_1033()
    begin
        Initialize(1033);
        VerifyAgentVersion();
        Cleanup();
    end;

    /// <summary>An older agent shape is agentVersion in LCID 1039.</summary>
    [Test]
    procedure AgentVersion_1039()
    begin
        Initialize(1039);
        VerifyAgentVersion();
        Cleanup();
    end;

    /// <summary>A response of the wrong shape is invalidResponse in LCID 1033.</summary>
    [Test]
    procedure InvalidResponse_1033()
    begin
        Initialize(1033);
        VerifyInvalidResponse();
        Cleanup();
    end;

    /// <summary>A response of the wrong shape is invalidResponse in LCID 1039.</summary>
    [Test]
    procedure InvalidResponse_1039()
    begin
        Initialize(1039);
        VerifyInvalidResponse();
        Cleanup();
    end;

    /// <summary>A failure after the client call returned is bcProcessing in LCID 1033.</summary>
    [Test]
    procedure BcProcessing_1033()
    begin
        Initialize(1033);
        VerifyBcProcessing();
        Cleanup();
    end;

    /// <summary>A failure after the client call returned is bcProcessing in LCID 1039.</summary>
    [Test]
    procedure BcProcessing_1039()
    begin
        Initialize(1039);
        VerifyBcProcessing();
        Cleanup();
    end;

    /// <summary>Tokens outside the allowlist are ignored in LCID 1033.</summary>
    [Test]
    procedure Allowlist_1033()
    begin
        Initialize(1033);
        VerifyAllowlist();
        Cleanup();
    end;

    /// <summary>Tokens outside the allowlist are ignored in LCID 1039.</summary>
    [Test]
    procedure Allowlist_1039()
    begin
        Initialize(1039);
        VerifyAllowlist();
        Cleanup();
    end;

    /// <summary>The contract and catalogue name the new fields in LCID 1033.</summary>
    [Test]
    procedure Contract_1033()
    begin
        Initialize(1033);
        VerifyContract();
        Cleanup();
    end;

    /// <summary>The contract and catalogue name the new fields in LCID 1039.</summary>
    [Test]
    procedure Contract_1039()
    begin
        Initialize(1039);
        VerifyContract();
        Cleanup();
    end;

    local procedure VerifySuccess()
    var
        Reply: JsonObject;
        Dimensions: Dictionary of [Text, Text];
        Operation: Integer;
    begin
        for Operation := 1 to 2 do begin
            Mock.Reset();
            Mock.SetResponse(SuccessBody(Operation));
            Reply := Invoke(MessageFor(Operation), RequestFor(Operation));
            Assert.AreEqual('Success', Reply.GetText('status'), 'Successful read');
            Assert.IsFalse(Reply.Contains('failureStage'), 'Success omits failureStage');
            Assert.IsFalse(Reply.Contains('failureHttpStatus'), 'Success omits failureHttpStatus');
            Assert.AreEqual('inline', Reply.GetText('responseTransport'), 'Inline reply');
            Assert.AreEqual('none', Reply.GetText('blobCleanup'), 'No blob cleanup');
            Assert.AreEqual(1, Mock.GetTelemetry(Dimensions), 'One completion event');
            Assert.AreEqual('true', Dimensions.Get('outcome'), 'Client succeeded');
            Assert.IsFalse(Dimensions.ContainsKey('failureStage'), 'Success telemetry has no stage');
        end;
        Mock.Reset();
        Mock.SetResponse('{"error":"agent failed"}');
        Reply := Invoke(MessageFor(2), RequestFor(2));
        Assert.AreEqual('agentError', Reply.GetText('failureStage'), 'Prior failure recorded');
        Mock.Reset();
        Mock.SetResponse(SuccessBody(2));
        Reply := Invoke(MessageFor(2), RequestFor(2));
        Assert.AreEqual('Success', Reply.GetText('status'), 'Later read succeeds');
        Assert.IsFalse(Reply.Contains('failureStage'), 'A prior stage does not leak');
        Assert.AreEqual(1, Mock.GetTelemetry(Dimensions), 'The later call has its own event');
        Assert.IsFalse(Dimensions.ContainsKey('failureStage'), 'The later event has no stage');
    end;

    local procedure VerifyRelay(Sent: Boolean; StatusCode: Integer; Stage: Text; HttpStatus: Integer)
    var
        Operation: Integer;
    begin
        for Operation := 1 to 2 do begin
            Mock.Reset();
            Mock.FailRelay(Sent, StatusCode);
            AssertFailure(Invoke(MessageFor(Operation), RequestFor(Operation)), Stage, HttpStatus, 'false');
        end;
    end;

    local procedure VerifyReplyUnreadable()
    var
        Operation: Integer;
    begin
        for Operation := 1 to 2 do begin
            Mock.Reset();
            Mock.SetRelayReply('{');
            AssertFailure(Invoke(MessageFor(Operation), RequestFor(Operation)), 'replyUnreadable', 0, 'false');
        end;
    end;

    local procedure VerifyAgentError()
    var
        Operation: Integer;
        Body: Text;
    begin
        Body := '{"error":"' + SecretTok + '"}';
        for Operation := 1 to 2 do begin
            Mock.Reset();
            Mock.SetResponse(Body);
            AssertFailure(Invoke(MessageFor(Operation), RequestFor(Operation)), 'agentError', 0, 'false');
        end;
    end;

    local procedure VerifyAgentVersion()
    begin
        Mock.Reset();
        Mock.SetResponse('{"queryResult":[1]}');
        AssertFailure(Invoke(MessageFor(2), RequestFor(2)), 'agentVersion', 0, 'false');
        Mock.Reset();
        Mock.SetResponse('{"dbmsName":"X"}');
        AssertFailure(Invoke(MessageFor(1), RequestFor(1)), 'agentVersion', 0, 'false');
    end;

    local procedure VerifyInvalidResponse()
    var
        Source: Record "ODBC Source ori";
        Relay: Codeunit "ODBC Relay Transport ori";
        Stage: Codeunit "ODBC Failure Stage ori";
        Response: JsonObject;
    begin
        Mock.Reset();
        Mock.SetResponse('{"rows":[42]}');
        AssertFailure(Invoke(MessageFor(2), RequestFor(2)), 'invalidResponse', 0, 'false');
        Mock.Reset();
        Mock.SetResponse('{"objects":"demo"}');
        AssertFailure(Invoke(MessageFor(1), RequestFor(1)), 'invalidResponse', 0, 'false');
        Source.Get('XODBC100');
        asserterror Relay.ProcessReply(Source, '{"queryFileId":"0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d"}', Response);
        Assert.AreEqual('invalidResponse', Stage.Stage(), 'A pointer without a blob container is invalidResponse');
        Stage.EndDeferredTelemetry();
        Stage.Reset();
    end;

    local procedure VerifyBcProcessing()
    var
        Source: Record "ODBC Source ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Reply: JsonObject;
        Serialized: Text;
        FakeSecret: SecretText;
        FakeText: Text;
    begin
        Mock.Reset();
        Mock.SetResponse('{"columns":["id"],"rows":[{"id":1}],"databaseInfo":{"databaseKind":"BOGUS","collation":"Latin1_General_100_CS_AS","codePage":1252,"platformVersion":"29.0","databaseRole":"Single","companies":[]}}');
        Reply := Invoke(MessageFor(2), RequestFor(2));
        AssertFailure(Reply, 'bcProcessing', 0, 'true');
        Reply.WriteTo(Serialized);
        Assert.IsFalse(Serialized.Contains(ProbeErrTok), 'Probe text stays out of the reply');
        Assert.IsFalse(Serialized.Contains(ProbeErrIsTok), 'Icelandic probe text stays out of the reply');
        Source.Get('XODBC100');
        FakeText := CollisionTok;
        FakeSecret := FakeText;
        SecretMgt.SetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, FakeSecret);
        Mock.Reset();
        Mock.SetResponse('{"dbmsName":"XDB","objects":[{"leftSTAGECOLLIDE":1,"left[redacted]":2}]}');
        Reply := Invoke(MessageFor(1), RequestFor(1));
        AssertFailure(Reply, 'bcProcessing', 0, 'true');
        Reply.WriteTo(Serialized);
        Assert.IsFalse(Serialized.Contains(CollisionTok), 'The collision secret stays out of the reply');
    end;

    local procedure VerifyAllowlist()
    var
        Stage: Codeunit "ODBC Failure Stage ori";
        Relay: Codeunit "ODBC Relay Transport ori";
    begin
        Stage.EndDeferredTelemetry();
        Stage.Reset();
        Assert.IsFalse(Stage.SetStage('SELECT id FROM secret'), 'SQL is not a stage');
        Assert.IsFalse(Stage.SetStage('https://evil.example/file'), 'A URL is not a stage');
        Assert.IsFalse(Stage.SetStage('0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d'), 'A file id is not a stage');
        Assert.IsFalse(Stage.HasStage(), 'Rejected tokens leave no stage');
        Relay.NoteRelayHttp(true, 99);
        Assert.AreEqual('relayStatus', Stage.Stage(), 'Sent HTTP is relayStatus');
        Assert.AreEqual(0, Stage.HttpStatus(), '99 is outside 100 to 599');
        Relay.NoteRelayHttp(true, 600);
        Assert.AreEqual(0, Stage.HttpStatus(), '600 is outside 100 to 599');
        Relay.NoteRelayHttp(true, 503);
        Assert.AreEqual(503, Stage.HttpStatus(), '503 is kept');
        Assert.IsFalse(Stage.SetStage('password=secret'), 'A rejected token does not replace the stage');
        Assert.AreEqual('relayStatus', Stage.Stage(), 'The accepted stage remains');
        Assert.AreEqual(503, Stage.HttpStatus(), 'Rejecting a token does not clear the status');
        Stage.Reset();
    end;

    local procedure VerifyContract()
    var
        Contracts: Codeunit "ODBC Contract Parts ori";
        MessageType: Enum "Message Type ori";
        Field: JsonToken;
        Fields: JsonArray;
        Errors: JsonArray;
        Keys: List of [Text];
        Notes: Text;
        ErrorText: Text;
        Operation: Integer;
    begin
        for Operation := 1 to 2 do begin
            MessageType := MessageFor(Operation);
            Fields := Contracts.Response(MessageType).GetArray('fields');
            Clear(Keys);
            foreach Field in Fields do
                Keys.Add(Field.AsObject().GetText('name'));
            Assert.IsTrue(Keys.Contains('failureStage'), 'Contract names failureStage');
            Assert.IsTrue(Keys.Contains('failureHttpStatus'), 'Contract names failureHttpStatus');
            Errors := Contracts.Errors(MessageType);
            Errors.WriteTo(ErrorText);
            Assert.IsTrue(ErrorText.Contains('failureStage'), 'PreconditionFailed names failureStage');
            Assert.IsTrue(ErrorText.Contains('failureHttpStatus'), 'PreconditionFailed names failureHttpStatus');
        end;
        Notes := Contracts.Notes();
        Assert.IsTrue(Notes.Contains('failureStage'), 'Catalogue names failureStage');
        Assert.IsTrue(Notes.Contains('failureHttpStatus'), 'Catalogue names failureHttpStatus');
        if GlobalLanguage() = 1039 then
            Assert.IsTrue(Notes.Contains('Misheppnaður lestur'), 'Icelandic catalogue text loaded');
    end;

    local procedure AssertFailure(Reply: JsonObject; Stage: Text; HttpStatus: Integer; Outcome: Text)
    var
        Dimensions: Dictionary of [Text, Text];
        Serialized: Text;
        Value: Text;
    begin
        Assert.AreEqual('Error', Reply.GetText('status'), 'Failed read');
        Assert.AreEqual('PreconditionFailed', Reply.GetText('code'), 'Existing error code');
        if GlobalLanguage() = 1039 then begin
            Assert.AreEqual(IcelandicErrorLbl, Reply.GetText('error'), 'Icelandic error unchanged');
            Assert.AreEqual(IcelandicNextLbl, Reply.GetText('nextStep'), 'Icelandic next step unchanged');
        end else begin
            Assert.AreEqual(EnglishErrorLbl, Reply.GetText('error'), 'English error unchanged');
            Assert.AreEqual(EnglishNextLbl, Reply.GetText('nextStep'), 'English next step unchanged');
        end;
        Assert.AreEqual(Stage, Reply.GetText('failureStage'), 'Failure stage');
        Assert.AreEqual('inline', Reply.GetText('responseTransport'), 'Transport stays metadata');
        Assert.AreEqual('none', Reply.GetText('blobCleanup'), 'Cleanup stays metadata');
        if HttpStatus = 0 then
            Assert.IsFalse(Reply.Contains('failureHttpStatus'), 'Status outside 100 to 599 is omitted')
        else
            Assert.AreEqual(HttpStatus, Reply.GetInteger('failureHttpStatus'), 'Numeric HTTP status');
        Assert.AreEqual(1, Mock.GetTelemetry(Dimensions), 'One completion event');
        Assert.AreEqual(Stage, Dimensions.Get('failureStage'), 'Telemetry uses the same stage');
        Assert.AreEqual(Outcome, Dimensions.Get('outcome'), 'Outcome');
        if HttpStatus = 0 then
            Assert.IsFalse(Dimensions.ContainsKey('failureHttpStatus'), 'No status dimension')
        else
            Assert.AreEqual(Format(HttpStatus, 0, 9), Dimensions.Get('failureHttpStatus'), 'Status dimension');
        Reply.WriteTo(Serialized);
        AssertSafe(Serialized);
        foreach Value in Dimensions.Values() do
            AssertSafe(Value);
    end;

    local procedure AssertSafe(Value: Text)
    begin
        Assert.IsFalse(Value.Contains('password'), 'No secret text');
        Assert.IsFalse(Value.Contains('https://'), 'No URL');
        Assert.IsFalse(Value.Contains('SELECT'), 'No SQL');
        Assert.IsFalse(Value.Contains('0a1b2c3d'), 'No file id');
        Assert.IsFalse(Value.Contains('Simulated'), 'No relay body');
        Assert.IsFalse(Value.Contains('fake-secret-100'), 'No stored secret');
    end;

    local procedure MessageFor(Operation: Integer): Enum "Message Type ori"
    begin
        if Operation = 2 then
            exit(Enum::"Message Type ori"::"ODBC.Query.Run");
        exit(Enum::"Message Type ori"::"ODBC.Schema.Get");
    end;

    local procedure RequestFor(Operation: Integer): Text
    begin
        if Operation = 2 then
            exit('{"source":"XODBC100","sql":"SELECT id FROM XDATA"}');
        exit('{"source":"XODBC100"}');
    end;

    local procedure SuccessBody(Operation: Integer): Text
    begin
        if Operation = 2 then
            exit('{"columns":["id"],"rows":[{"id":1}]}');
        exit('{"dbmsName":"XDB","objects":[]}');
    end;

    local procedure Invoke(MessageType: Enum "Message Type ori"; Body: Text) Reply: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Request: BigText;
        Response: BigText;
        ResponseType: Text[100];
        TextResponse: Text;
    begin
        Request.AddText(Body);
        Dispatcher.Execute(MessageType, Enum::"Message Version ori"::"1.0", '', 'XODBC100', 'application/json', Request, Response, ResponseType, true);
        Response.GetSubText(TextResponse, 1);
        Assert.IsTrue(Reply.ReadFrom(TextResponse), 'Structured Dispatcher response');
    end;

    local procedure Initialize(LanguageId: Integer)
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Setup: Record "Setup ori";
        Language: Record Language;
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Stage: Codeunit "ODBC Failure Stage ori";
        SetupRef: RecordRef;
        LanguageField: FieldRef;
        FakeSecret: SecretText;
        FakeText: Text;
    begin
        Stage.EndDeferredTelemetry();
        Stage.Reset();
        OriginalLanguage := GlobalLanguage();
        Setup.GetRecordOnce();
        SetupRef.GetTable(Setup);
        LanguageField := SetupRef.Field(14);
        OriginalDefaultLanguage := Format(LanguageField.Value);
        Language.SetRange("Windows Language ID", LanguageId);
        Language.FindFirst();
        LanguageField.Value := Language.Code;
        SetupRef.Modify();
        GlobalLanguage(LanguageId);
        Mock.Reset();
        Relay.Code := 'XODBC100';
        Relay."Relay Namespace" := 'unit.invalid';
        Relay."Hybrid Connection Name" := 'mock';
        Relay."SAS Key Name" := 'mock';
        Relay.Insert(true);
        FakeText := 'fake-secret-100';
        FakeSecret := FakeText;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, FakeSecret);
        Source.Code := 'XODBC100';
        Source."Relay Connection Code" := Relay.Code;
        Source.Transport := Source.Transport::Mock;
        Source."Read Only" := true;
        Source."Row Cap" := 2;
        Source."Timeout (s)" := 10;
        Source.Insert(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, 'MDEyMzQ1Njc4OWFiY2RlZg==');
        SecretMgt.SetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, FakeSecret);
    end;

    local procedure Cleanup()
    var
        Setup: Record "Setup ori";
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Stage: Codeunit "ODBC Failure Stage ori";
        SetupRef: RecordRef;
        LanguageField: FieldRef;
    begin
        Stage.EndDeferredTelemetry();
        Stage.Reset();
        if Source.Get('XODBC100') then
            Source.Delete(true);
        if Relay.Get('XODBC100') then
            Relay.Delete(true);
        Mock.Reset();
        Setup.GetRecordOnce();
        SetupRef.GetTable(Setup);
        LanguageField := SetupRef.Field(14);
        LanguageField.Value := OriginalDefaultLanguage;
        SetupRef.Modify();
        GlobalLanguage(OriginalLanguage);
    end;
}
