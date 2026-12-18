namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.Globalization;
using System.TestLibraries.Utilities;

/// <summary>Issue #98: response metadata through Dispatcher and production relay/Blob seams, without HTTP or storage calls.</summary>
codeunit 98167 "ODBC Response 98 Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Mock: Codeunit "ODBC Mock Transport ori";
        OriginalLanguage: Integer;
        OriginalDefaultLanguage: Text;
        PointerTok: Label '{"queryFileId":"0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d"}', Locked = true;
        ReplyTok: Label '{"dbmsName":"XDB","columns":["id"],"rows":[{"id":1}],"objects":[],"responseTransport":"https://private.invalid/account","blobCleanup":"response-0a1b2c3d"}', Locked = true;

    /// <summary>Inline through the public message path in LCID 1033.</summary>
    [Test]
    procedure Inline_1033()
    begin
        // Story #98, AC1/AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1033);
        VerifyReplies(false, true, false);
        Cleanup();
    end;

    /// <summary>Inline through the public message path in LCID 1039.</summary>
    [Test]
    procedure Inline_1039()
    begin
        // Story #98, AC1/AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1039);
        VerifyReplies(false, true, false);
        Cleanup();
    end;

    /// <summary>BlobDeleted through the public message path in LCID 1033.</summary>
    [Test]
    procedure BlobDeleted_1033()
    begin
        // Story #98, AC1/AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1033);
        VerifyReplies(true, true, false);
        Cleanup();
    end;

    /// <summary>BlobDeleted through the public message path in LCID 1039.</summary>
    [Test]
    procedure BlobDeleted_1039()
    begin
        // Story #98, AC1/AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1039);
        VerifyReplies(true, true, false);
        Cleanup();
    end;

    /// <summary>DeleteFailure through the public message path in LCID 1033.</summary>
    [Test]
    procedure DeleteFailure_1033()
    begin
        // Story #98, AC1/AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1033);
        VerifyReplies(true, false, false);
        Cleanup();
    end;

    /// <summary>DeleteFailure through the public message path in LCID 1039.</summary>
    [Test]
    procedure DeleteFailure_1039()
    begin
        // Story #98, AC1/AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1039);
        VerifyReplies(true, false, false);
        Cleanup();
    end;

    /// <summary>StagedInline through the public message path in LCID 1033.</summary>
    [Test]
    procedure StagedInline_1033()
    begin
        // Story #98, AC1/AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1033);
        VerifyReplies(false, true, true);
        Cleanup();
    end;

    /// <summary>StagedInline through the public message path in LCID 1039.</summary>
    [Test]
    procedure StagedInline_1039()
    begin
        // Story #98, AC1/AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1039);
        VerifyReplies(false, true, true);
        Cleanup();
    end;

    /// <summary>StagedBlob through the public message path in LCID 1033.</summary>
    [Test]
    procedure StagedBlob_1033()
    begin
        // Story #98, AC1/AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1033);
        VerifyReplies(true, true, true);
        Cleanup();
    end;

    /// <summary>StagedBlob through the public message path in LCID 1039.</summary>
    [Test]
    procedure StagedBlob_1039()
    begin
        // Story #98, AC1/AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1039);
        VerifyReplies(true, true, true);
        Cleanup();
    end;

    /// <summary>InvalidPointer through the public message path in LCID 1033.</summary>
    [Test]
    procedure InvalidPointer_1033()
    begin
        // Story #98, AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1033);
        VerifyInvalidPointer();
        Cleanup();
    end;

    /// <summary>InvalidPointer through the public message path in LCID 1039.</summary>
    [Test]
    procedure InvalidPointer_1039()
    begin
        // Story #98, AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1039);
        VerifyInvalidPointer();
        Cleanup();
    end;

    /// <summary>Reset through the public message path in LCID 1033.</summary>
    [Test]
    procedure Reset_1033()
    begin
        // Story #98, AC1/AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1033);
        VerifyReset();
        Cleanup();
    end;

    /// <summary>Reset through the public message path in LCID 1039.</summary>
    [Test]
    procedure Reset_1039()
    begin
        // Story #98, AC1/AC2 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1039);
        VerifyReset();
        Cleanup();
    end;

    /// <summary>Contract through the public message path in LCID 1033.</summary>
    [Test]
    procedure Contract_1033()
    begin
        // Story #98, AC3 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1033);
        VerifyContract();
        Cleanup();
    end;

    /// <summary>Contract through the public message path in LCID 1039.</summary>
    [Test]
    procedure Contract_1039()
    begin
        // Story #98, AC3 | Time: no clock dependency | Risk: transport metadata must survive response shaping.
        Initialize(1039);
        VerifyContract();
        Cleanup();
    end;

    local procedure VerifyReplies(Blob: Boolean; DeleteSucceeds: Boolean; Staged: Boolean)
    var
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Reply: JsonObject;
        MessageType: Enum "Message Type ori";
        Operation: Integer;
        ExpectedTransport: Text;
        ExpectedCleanup: Text;
        Request: Text;
    begin
        ExpectedTransport := 'inline';
        ExpectedCleanup := 'none';
        if Blob then begin
            ExpectedTransport := 'blob';
            ExpectedCleanup := 'deleted';
            if not DeleteSucceeds then
                ExpectedCleanup := 'failed';
        end;
        for Operation := 1 to 2 do begin
            Mock.Reset();
            Stub.Setup(ReplyTok, true, DeleteSucceeds);
            BindSubscription(Stub);
            if Blob then
                Mock.SetRelayReply(PointerTok)
            else
                Mock.SetRelayReply(ReplyTok);
            MessageType := Enum::"Message Type ori"::"ODBC.Schema.Get";
            Request := '{"source":"XODBC98"}';
            if Operation = 2 then begin
                MessageType := Enum::"Message Type ori"::"ODBC.Query.Run";
                Request := '{"source":"XODBC98","sql":"SELECT id FROM XDATA"}';
                if Staged then
                    Request := '{"source":"XODBC98","sql":"SELECT id FROM XDATA","output":"staged"}';
            end;
            // The seam handles download/delete in memory. A linked container alone is not Blob transport.
            Reply := Invoke(MessageType, Request);
            UnbindSubscription(Stub);
            if not DeleteSucceeds then begin
                Assert.AreEqual('Error', Reply.GetText('status'), 'Cleanup refusal remains an error');
                Assert.AreEqual('PreconditionFailed', Reply.GetText('code'), 'Existing error contract preserved');
            end else begin
                Assert.AreEqual('Success', Reply.GetText('status'), 'Successful read');
                if Operation = 2 then begin
                    Assert.AreEqual(Staged, Reply.GetBoolean('staged'), 'Output staging is independent of transport');
                    Assert.AreEqual(1, Reply.GetInteger('rowCount'), 'Rows retained');
                end else
                    Assert.AreEqual(0, Reply.GetArray('objects').Count(), 'Empty schema retains metadata');
            end;
            AssertMetadata(Reply, ExpectedTransport, ExpectedCleanup);
            Assert.AreEqual(0, StrPos(Format(Reply), 'private.invalid'), 'Agent cannot spoof metadata with an account URL');
            if Blob then begin
                Assert.AreEqual(1, Stub.DownloadCount(), 'Production relay downloads the pointer');
                Assert.AreEqual(1, Stub.DeleteCount(), 'Cleanup attempted once');
            end else begin
                Assert.AreEqual(0, Stub.DownloadCount(), 'No download for inline');
                Assert.AreEqual(0, Stub.DeleteCount(), 'No cleanup for inline');
            end;
        end;
    end;

    local procedure AssertMetadata(Reply: JsonObject; ExpectedTransport: Text; ExpectedCleanup: Text)
    var
        Dimensions: Dictionary of [Text, Text];
        Serialized: Text;
    begin
        Assert.AreEqual(ExpectedTransport, Reply.GetText('responseTransport'), 'Actual incoming reply path');
        Assert.AreEqual(ExpectedCleanup, Reply.GetText('blobCleanup'), 'Actual cleanup outcome');
        Assert.AreEqual(1, Mock.GetTelemetry(Dimensions), 'Existing completion event still fires once');
        Assert.AreEqual(Dimensions.Get('responseTransport'), Reply.GetText('responseTransport'), 'Same metadata as telemetry');
        Assert.AreEqual(Dimensions.Get('blobCleanup'), Reply.GetText('blobCleanup'), 'Same cleanup as telemetry');
        Reply.WriteTo(Serialized);
        Assert.IsFalse(Serialized.Contains('0a1b2c3d'), 'No file ID');
        Assert.IsFalse(Serialized.Contains('response-'), 'No blob name');
        Assert.IsFalse(Serialized.Contains('http:'), 'No HTTP URL');
        Assert.IsFalse(Serialized.Contains('https:'), 'No HTTPS URL');
        Assert.IsFalse(Serialized.Contains('fake-secret-98'), 'No connection or credential');
    end;

    local procedure VerifyInvalidPointer()
    var
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Reply: JsonObject;
        MessageType: Enum "Message Type ori";
        Operation: Integer;
    begin
        for Operation := 1 to 2 do begin
            Mock.Reset();
            Stub.Setup(ReplyTok, true, true);
            BindSubscription(Stub);
            Mock.SetRelayReply('{"queryFileId":"https://private.invalid/response-0a1b2c3d"}');
            MessageType := Enum::"Message Type ori"::"ODBC.Schema.Get";
            if Operation = 2 then
                MessageType := Enum::"Message Type ori"::"ODBC.Query.Run";
            Reply := Invoke(MessageType, '{"source":"XODBC98","sql":"SELECT id FROM XDATA"}');
            UnbindSubscription(Stub);
            Assert.AreEqual('Error', Reply.GetText('status'), 'Invalid pointer refused');
            AssertMetadata(Reply, 'blob', 'none');
            Assert.AreEqual(0, Stub.DownloadCount(), 'Invalid pointer never reaches storage');
            Assert.AreEqual(0, Stub.DeleteCount(), 'No cleanup claimed');
        end;
    end;

    local procedure VerifyReset()
    var
        Reply: JsonObject;
    begin
        VerifyReplies(true, false, false);
        VerifyReplies(false, true, false);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBC98","sql":"DELETE FROM XDATA"}');
        Assert.AreEqual('Error', Reply.GetText('status'), 'Invalid SQL is still refused');
        Assert.IsFalse(Reply.Contains('responseTransport'), 'Validation refusal does not report stale transport');
        Assert.IsFalse(Reply.Contains('blobCleanup'), 'Validation refusal does not report stale cleanup');
    end;

    local procedure VerifyContract()
    var
        Contracts: Codeunit "ODBC Contract Parts ori";
        MessageType: Enum "Message Type ori";
        Field: JsonToken;
        Fields: JsonArray;
        Keys: List of [Text];
        Operation: Integer;
    begin
        for Operation := 1 to 2 do begin
            MessageType := Enum::"Message Type ori"::"ODBC.Schema.Get";
            if Operation = 2 then
                MessageType := Enum::"Message Type ori"::"ODBC.Query.Run";
            Fields := Contracts.Response(MessageType).GetArray('fields');
            Clear(Keys);
            foreach Field in Fields do
                Keys.Add(Field.AsObject().GetText('name'));
            Assert.IsTrue(Keys.Contains('responseTransport'), 'Contract names responseTransport in English');
            Assert.IsTrue(Keys.Contains('blobCleanup'), 'Contract names blobCleanup in English');
            Assert.IsTrue(Contracts.Notes().Contains('responseTransport'), 'Catalogue names responseTransport');
            Assert.IsTrue(Contracts.Notes().Contains('blobCleanup'), 'Catalogue names blobCleanup');
            if GlobalLanguage() = 1039 then
                Assert.IsTrue(Contracts.Notes().Contains('skila'), 'Icelandic catalogue text loaded');
        end;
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
        Dispatcher.Execute(MessageType, Enum::"Message Version ori"::"1.0", '', 'XODBC98', 'application/json', Request, Response, ResponseType, true);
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
        SetupRef: RecordRef;
        LanguageField: FieldRef;
        FakeSecret: SecretText;
        FakeText: Text;
    begin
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
        Relay.Code := 'XODBC98';
        Relay."Relay Namespace" := 'unit.invalid';
        Relay."Hybrid Connection Name" := 'mock';
        Relay."SAS Key Name" := 'mock';
        Relay.Insert(true);
        FakeText := 'fake-secret-98';
        FakeSecret := FakeText;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, FakeSecret);
        Source.Code := 'XODBC98';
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
        SetupRef: RecordRef;
        LanguageField: FieldRef;
    begin
        Source.Get('XODBC98');
        Source.Delete(true);
        Relay.Get('XODBC98');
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
