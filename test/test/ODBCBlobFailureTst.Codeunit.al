namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.Globalization;
using System.TestLibraries.Utilities;

/// <summary>Issue #85: bilingual public Blob refusals, sanitized service details, cleanup precedence and request isolation. All calls use the in-memory seam.</summary>
codeunit 98164 "ODBC Blob Failure Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Mock: Codeunit "ODBC Mock Transport ori";
        OriginalLanguage: Integer;
        OriginalDefaultLanguage: Text;
        CurrentLanguage: Integer;
        PointerReplyTok: Label '{"queryFileId":"0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d"}', Locked = true;
        IdentityTok: Label '{"driverName":"Mock","dbmsName":"MockDB","dbmsVersion":"1.0"}', Locked = true;
        QueryTok: Label '{"columns":["id"],"rows":[{"id":1}]}', Locked = true;
        FakeKeyTok: Label 'MDEyMzQ1Njc4OWFiY2RlZg==', Locked = true;

    /// <summary>Both public read refusals preserve Access401 for download and deletion in LCID 1033.</summary>
    [Test]
    procedure Scenario_Access401_1033()
    begin
        Initialize(1033);
        VerifyRefusals(401, 'AuthenticationFailed');
        Cleanup();
    end;

    /// <summary>Both public read refusals preserve Access403 for download and deletion in LCID 1033.</summary>
    [Test]
    procedure Scenario_Access403_1033()
    begin
        Initialize(1033);
        VerifyRefusals(403, 'AuthorizationPermissionMismatch');
        Cleanup();
    end;

    /// <summary>Both public read refusals preserve Missing404 for download and deletion in LCID 1033.</summary>
    [Test]
    procedure Scenario_Missing404_1033()
    begin
        Initialize(1033);
        VerifyRefusals(404, 'BlobNotFound');
        Cleanup();
    end;

    /// <summary>Both public read refusals preserve NoConnection for download and deletion in LCID 1033.</summary>
    [Test]
    procedure Scenario_NoConnection_1033()
    begin
        Initialize(1033);
        VerifyRefusals(-1, '');
        Cleanup();
    end;

    /// <summary>Both public read refusals preserve Other500 for download and deletion in LCID 1033.</summary>
    [Test]
    procedure Scenario_Other500_1033()
    begin
        Initialize(1033);
        VerifyRefusals(500, 'InternalError');
        Cleanup();
    end;

    /// <summary>Both public read refusals preserve Unknown for download and deletion in LCID 1033.</summary>
    [Test]
    procedure Scenario_Unknown_1033()
    begin
        Initialize(1033);
        VerifyRefusals(0, '');
        Cleanup();
    end;

    /// <summary>Both public read refusals report a call Business Central did not make (#87) for download and deletion in LCID 1033.</summary>
    [Test]
    procedure Scenario_NotSentFromBC_1033()
    begin
        Initialize(1033);
        VerifyRefusals(-2, '');
        Cleanup();
    end;

    /// <summary>Both public read refusals report a failure whose cause could not be determined (#87) for download and deletion in LCID 1033.</summary>
    [Test]
    procedure Scenario_CauseUnknown_1033()
    begin
        Initialize(1033);
        VerifyRefusals(-3, '');
        Cleanup();
    end;

    /// <summary>Both public read refusals report a call Business Central did not make (#87) for download and deletion in LCID 1039.</summary>
    [Test]
    procedure Scenario_NotSentFromBC_1039()
    begin
        Initialize(1039);
        VerifyRefusals(-2, '');
        Cleanup();
    end;

    /// <summary>Both public read refusals report a failure whose cause could not be determined (#87) for download and deletion in LCID 1039.</summary>
    [Test]
    procedure Scenario_CauseUnknown_1039()
    begin
        Initialize(1039);
        VerifyRefusals(-3, '');
        Cleanup();
    end;

    /// <summary>Both public read refusals preserve Access401 for download and deletion in LCID 1039.</summary>
    [Test]
    procedure Scenario_Access401_1039()
    begin
        Initialize(1039);
        VerifyRefusals(401, 'AuthenticationFailed');
        Cleanup();
    end;

    /// <summary>Both public read refusals preserve Access403 for download and deletion in LCID 1039.</summary>
    [Test]
    procedure Scenario_Access403_1039()
    begin
        Initialize(1039);
        VerifyRefusals(403, 'AuthorizationPermissionMismatch');
        Cleanup();
    end;

    /// <summary>Both public read refusals preserve Missing404 for download and deletion in LCID 1039.</summary>
    [Test]
    procedure Scenario_Missing404_1039()
    begin
        Initialize(1039);
        VerifyRefusals(404, 'BlobNotFound');
        Cleanup();
    end;

    /// <summary>Both public read refusals preserve NoConnection for download and deletion in LCID 1039.</summary>
    [Test]
    procedure Scenario_NoConnection_1039()
    begin
        Initialize(1039);
        VerifyRefusals(-1, '');
        Cleanup();
    end;

    /// <summary>Both public read refusals preserve Other500 for download and deletion in LCID 1039.</summary>
    [Test]
    procedure Scenario_Other500_1039()
    begin
        Initialize(1039);
        VerifyRefusals(500, 'InternalError');
        Cleanup();
    end;

    /// <summary>Both public read refusals preserve Unknown for download and deletion in LCID 1039.</summary>
    [Test]
    procedure Scenario_Unknown_1039()
    begin
        Initialize(1039);
        VerifyRefusals(0, '');
        Cleanup();
    end;

    /// <summary>The storage header cannot inject a URL, signature, body or arbitrary account/container identifier.</summary>
    [Test]
    procedure Scenario_UntrustedHeaderDiscarded()
    begin
        Initialize(1033);
        VerifyRefusals(403, 'https://private.invalid/account/container/response-file?sig=DO-NOT-ECHO');
        Cleanup();
    end;

    /// <summary>A download 403 wins over a cleanup 404; cleanup is still attempted.</summary>
    [Test]
    procedure Scenario_PrimaryFailureWins()
    var
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Reply: JsonObject;
    begin
        Initialize(1033);
        Stub.Setup('', false, false);
        Stub.SetStatuses(403, 'AuthorizationPermissionMismatch', 404, 'BlobNotFound');
        BindSubscription(Stub);
        Mock.SetRelayReply(PointerReplyTok);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test");
        UnbindSubscription(Stub);
        AssertFailure(Reply, 403, 'AuthorizationPermissionMismatch');
        Assert.IsFalse(Reply.GetText('error').Contains('404'), 'Primary read reason wins');
        Assert.AreEqual(1, Stub.DeleteCount(), 'Cleanup attempted');
        Cleanup();
    end;

    /// <summary>#89: an AL error raised inside the storage call reaches ODBC.Source.Test as the fixed class only, in LCID 1033; the read failure wins over cleanup.</summary>
    [Test]
    procedure Scenario_StorageErrorClass_1033()
    begin
        Initialize(1033);
        VerifyStorageErrorClass('Failure class: error raised by application code.');
        Cleanup();
    end;

    /// <summary>#89: an AL error raised inside the storage call reaches ODBC.Source.Test as the fixed class only, in LCID 1039.</summary>
    [Test]
    procedure Scenario_StorageErrorClass_1039()
    begin
        Initialize(1039);
        VerifyStorageErrorClass('Flokkur villu: villa frá forritskóða.');
        Cleanup();
    end;

    /// <summary>#89: a storage answer with an HTTP status carries no failure class.</summary>
    [Test]
    procedure Scenario_StatusHasNoClass()
    var
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Reply: JsonObject;
    begin
        Initialize(1033);
        Stub.Setup('', false, false);
        Stub.SetStatuses(403, 'AuthenticationFailed', 403, 'AuthenticationFailed');
        BindSubscription(Stub);
        Mock.SetRelayReply(PointerReplyTok);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test");
        UnbindSubscription(Stub);
        AssertFailure(Reply, 403, 'AuthenticationFailed');
        Assert.IsFalse(Reply.GetText('error').Contains('Failure class'), 'No class for a storage answer');
        Cleanup();
    end;

    /// <summary>A cleanup 403 cannot replace an earlier malformed reply error.</summary>
    [Test]
    procedure Scenario_MalformedReplyWinsOverCleanup()
    var
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Reply: JsonObject;
    begin
        Initialize(1033);
        Stub.Setup('not json', true, false);
        Stub.SetStatuses(200, '', 403, 'AuthenticationFailed');
        BindSubscription(Stub);
        Mock.SetRelayReply(PointerReplyTok);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test");
        UnbindSubscription(Stub);
        Assert.AreEqual('The ODBC read could not be completed.', Reply.GetText('error'), 'Original non-storage error');
        Assert.AreEqual(1, Stub.DeleteCount(), 'Cleanup attempted');
        Cleanup();
    end;

    /// <summary>A failed call cannot attach a stale storage reason to a later unrelated transport refusal.</summary>
    [Test]
    procedure Scenario_FailureDoesNotLeakBetweenCalls()
    var
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Reply: JsonObject;
    begin
        Initialize(1033);
        Stub.Setup('', false, true);
        Stub.SetStatuses(403, 'AuthenticationFailed', 200, '');
        BindSubscription(Stub);
        Mock.SetRelayReply(PointerReplyTok);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test");
        UnbindSubscription(Stub);
        AssertFailure(Reply, 403, 'AuthenticationFailed');
        Mock.Reset();
        Mock.Fail();
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test");
        Assert.AreEqual('The ODBC read could not be completed.', Reply.GetText('error'), 'Unrelated refusal stays generic');
        Cleanup();
    end;

    /// <summary>Parse only the public ABS response-code section, independently of the session language; malformed input stays unknown.</summary>
    [Test]
    procedure Scenario_PublicStatusExtraction()
    var
        Blob: Codeunit "ODBC Blob Transport ori";
    begin
        Assert.AreEqual(403, Blob.ReadHttpStatus('Operation failed.\\Response Code: 403 Forbidden'), 'English ABS');
        Assert.AreEqual(404, Blob.ReadHttpStatus('Aðgerð mistókst.\\Svarkóði: 404 Not Found'), 'Translated ABS');
        Assert.AreEqual(500, Blob.ReadHttpStatus('Operation failed.\\Response Code: 500 Internal Server Error'), 'Other status');
        Assert.AreEqual(0, Blob.ReadHttpStatus('403 https://private.invalid/?sig=403'), 'No ABS section');
        Assert.AreEqual(0, Blob.ReadHttpStatus('Operation failed.\\Response Code: 999 invalid'), 'Invalid status');
        Assert.AreEqual(0, Blob.ReadHttpStatus('Operation failed.\\Response Code: 40 malformed'), 'Truncated status');
    end;

    /// <summary>The changed Validate setup action displays the same safe refusal as the public message type.</summary>
    [Test]
    procedure Scenario_ValidateSetup_1033()
    begin
        VerifyCard(1033);
    end;

    /// <summary>The changed Validate setup action displays its Icelandic refusal.</summary>
    [Test]
    procedure Scenario_ValidateSetup_1039()
    begin
        VerifyCard(1039);
    end;

    local procedure VerifyCard(LanguageId: Integer)
    var
        Source: Record "ODBC Source ori";
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Card: TestPage "ODBC Source Card ori";
    begin
        Initialize(LanguageId);
        Source.Get('XODBC85');
        Stub.Setup('', false, true);
        Stub.SetStatuses(403, 'AuthorizationPermissionMismatch', 200, '');
        BindSubscription(Stub);
        Mock.SetRelayReply(PointerReplyTok);
        Commit();
        Card.OpenEdit();
        Card.GoToRecord(Source);
        asserterror Card.ValidateSetup.Invoke();
        Assert.ExpectedError('403');
        Assert.ExpectedError('AuthorizationPermissionMismatch');
        Assert.ExpectedError(ExpectedReason(403));
        Card.Close();
        UnbindSubscription(Stub);
        Cleanup();
    end;

    local procedure VerifyRefusals(Status: Integer; StorageCode: Text)
    var
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Reply: JsonObject;
        MessageType: Enum "Message Type ori";
        Mode: Integer;
        Operation: Integer;
        ResponseBody: Text;
    begin
        for Operation := 1 to 2 do begin
            if Operation = 1 then begin
                MessageType := MessageType::"ODBC.Source.Test";
                ResponseBody := IdentityTok;
            end else begin
                MessageType := MessageType::"ODBC.Query.Run";
                ResponseBody := QueryTok;
            end;
            for Mode := 1 to 2 do begin
                Mock.Reset();
                Stub.Setup(ResponseBody, Mode = 2, Mode = 1);
                Stub.SetStatuses(Status, StorageCode, Status, StorageCode);
                BindSubscription(Stub);
                Mock.SetRelayReply(PointerReplyTok);
                Reply := Invoke(MessageType);
                UnbindSubscription(Stub);
                AssertFailure(Reply, Status, StorageCode);
                Assert.AreEqual(1, Stub.DownloadCount(), 'One download');
                Assert.AreEqual(1, Stub.DeleteCount(), 'Delete attempted after download');
            end;
        end;
    end;

    local procedure VerifyStorageErrorClass(ExpectedClass: Text)
    var
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Reply: JsonObject;
    begin
        Stub.Setup('', false, false);
        Stub.RaiseFromStorage();
        BindSubscription(Stub);
        Mock.SetRelayReply(PointerReplyTok);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test");
        UnbindSubscription(Stub);
        AssertFailure(Reply, -3, '');
        Assert.IsTrue(Reply.GetText('error').EndsWith(ExpectedClass), 'Translated failure class: ' + Reply.GetText('error'));
        Assert.IsFalse(Reply.GetText('error').Contains('Dialog'), 'No platform error code');
        Assert.AreEqual(1, Stub.DownloadCount(), 'One download');
        Assert.AreEqual(1, Stub.DeleteCount(), 'Delete attempted after download');
    end;

    local procedure AssertFailure(Reply: JsonObject; Status: Integer; StorageCode: Text)
    var
        Serialized: Text;
    begin
        Assert.AreEqual('Error', Reply.GetText('status'), 'Refusal');
        Assert.AreEqual('PreconditionFailed', Reply.GetText('code'), 'Existing error contract');
        Assert.IsTrue(Reply.GetText('error').StartsWith(ExpectedReason(Status)), 'Specific translated reason: ' + Reply.GetText('error'));
        Assert.IsTrue(Reply.GetText('nextStep').Contains(ExpectedNext(Status)), 'Specific translated next step');
        if Status > 0 then
            Assert.IsTrue(Reply.GetText('error').Contains(Format(Status)), 'HTTP status exposed');
        if StorageCode in ['AuthenticationFailed', 'AuthorizationPermissionMismatch', 'BlobNotFound', 'InternalError'] then
            Assert.IsTrue(Reply.GetText('error').Contains(StorageCode), 'Safe service code exposed');
        Reply.WriteTo(Serialized);
        Assert.IsFalse(Serialized.Contains('private.invalid'), 'No URL');
        Assert.IsFalse(Serialized.Contains('DO-NOT-ECHO'), 'No signature');
        Assert.IsFalse(Serialized.Contains('0a1b2c3d'), 'No file identifier');
        Assert.IsFalse(Serialized.Contains('response-'), 'No blob name');
        Assert.IsFalse(Serialized.Contains('fake-secret-85'), 'No secret');
        Assert.IsFalse(Reply.Contains('rows'), 'No partial data');
    end;

    local procedure ExpectedReason(Status: Integer): Text
    begin
        if CurrentLanguage = 1039 then
            case Status of
                401, 403: exit('Aðgangi að ODBC blob-þjónustunni var hafnað.');
                404: exit('ODBC blob-gámurinn eða svarskráin fannst ekki.');
                -1: exit('Ekki tókst að koma á tengingu við ODBC blob-þjónustuna.');
                -2: exit('Ekki var hægt að kalla á ODBC blob-þjónustuna úr Business Central.');
                -3: exit('Ekki tókst að greina orsök villunnar í ODBC blob-flutningi.');
                else exit('ODBC blob-flutningur mistókst.');
            end;
        case Status of
            401, 403: exit('Access to the ODBC blob service was refused.');
            404: exit('The ODBC blob container or response file was not found.');
            -1: exit('No connection to the ODBC blob service could be established.');
            -2: exit('The call to the ODBC blob service could not be made from Business Central.');
            -3: exit('The cause of the ODBC blob failure could not be determined.');
            else exit('The ODBC blob transfer failed.');
        end;
    end;

    local procedure ExpectedNext(Status: Integer): Text
    begin
        if CurrentLanguage = 1039 then
            case Status of
                401, 403: exit('les- og eyðingarheimildir');
                404: exit('sama geymslureikning og gám');
                -1: exit('DNS og TLS');
                -2: exit('Leyfa HttpClient-beiðnir fyrir ODBC-forritið (Viðbótastjórnun > ODBC-forritið > Setja upp), síðan fyrir System Application');
                -3: exit('veldu System Application, síðan Setja upp og kveiktu á Leyfa HttpClient-beiðnir');
                else exit('uppsetningu blob-gámsins');
            end;
        case Status of
            401, 403: exit('read and delete permissions');
            404: exit('same storage account and container');
            -1: exit('DNS and TLS');
            -2: exit('Turn on Allow HttpClient Requests for the ODBC app (Extension Management > the ODBC app > Configure), then for System Application');
            -3: exit('choose System Application, then Configure, and turn on Allow HttpClient Requests');
            else exit('blob container configuration');
        end;
    end;

    local procedure Invoke(MessageType: Enum "Message Type ori") Reply: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Request: BigText;
        Response: BigText;
        ResponseType: Text[100];
        ResponseText: Text;
    begin
        if MessageType = MessageType::"ODBC.Query.Run" then
            Request.AddText('{"source":"XODBC85","sql":"SELECT id FROM demo","maxRows":1}')
        else
            Request.AddText('{"source":"XODBC85"}');
        Dispatcher.Execute(MessageType, Enum::"Message Version ori"::"1.0", '', 'XODBC85', 'application/json', Request, Response, ResponseType, true);
        Response.GetSubText(ResponseText, 1);
        Assert.IsTrue(Reply.ReadFrom(ResponseText), 'Structured reply');
    end;

    local procedure Initialize(LanguageId: Integer)
    var
        Setup: Record "Setup ori";
        Language: Record Language;
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        SetupRef: RecordRef;
        LanguageField: FieldRef;
        FakeText: Text;
    begin
        OriginalLanguage := GlobalLanguage();
        CurrentLanguage := LanguageId;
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
        Relay.Code := 'XODBC85';
        Relay."Relay Namespace" := 'unit.invalid';
        Relay."Hybrid Connection Name" := 'mock';
        Relay."SAS Key Name" := 'mock';
        Relay.Insert(true);
        FakeText := 'fake-secret-85';
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, FakeText);
        Source.Code := 'XODBC85';
        Source."Relay Connection Code" := Relay.Code;
        Source.Transport := Source.Transport::Mock;
        Source."Read Only" := true;
        Source."Row Cap" := 2;
        Source."Timeout (s)" := 10;
        Source.Insert(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, FakeKeyTok);
        SecretMgt.SetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, FakeText);
    end;

    local procedure Cleanup()
    var
        Setup: Record "Setup ori";
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        SetupRef: RecordRef;
        LanguageField: FieldRef;
    begin
        Source.Get('XODBC85');
        Source.Delete(true);
        Relay.Get('XODBC85');
        Relay.Delete(true);
        Setup.GetRecordOnce();
        SetupRef.GetTable(Setup);
        LanguageField := SetupRef.Field(14);
        LanguageField.Value := OriginalDefaultLanguage;
        SetupRef.Modify();
        GlobalLanguage(OriginalLanguage);
        Mock.Reset();
    end;
}
