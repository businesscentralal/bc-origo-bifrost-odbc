namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;
using System.TestLibraries.Utilities;

/// <summary>Issue #87: the Blob key forms, refusals, warnings and failure classification. Synthetic keys only; no storage or network call.</summary>
codeunit 98165 "ODBC Blob Key Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    EventSubscriberInstance = Manual;

    var
        Assert: Codeunit "Library Assert";
        StubRan: Boolean;
        StubSent: Boolean;
        StubBlocked: Boolean;
        ProbeCalls: Integer;
        TokenTok: Label 'sv=2024-11-04&sr=c&sp=rd&se=2099-01-01T00%3A00%3A00Z&sig=SYNTHsig87%2Bxyz%3D', Locked = true;
        AccountKeyTok: Label 'U1lOVEhFVElDLWtleS04Ny1ub3QtcmVhbC0wMTIzNDU2Nzg5YWJjZGVm==', Locked = true;
        AccountTok: Label 'unitacct87', Locked = true;
        ContainerTok: Label 'unitcont87', Locked = true;
        HostTok: Label 'https://unitacct87.blob.core.windows.net', Locked = true;

    /// <summary>AC1: the token alone, with ?, in a full address (root, container, container and blob) and in a connection string give the same token.</summary>
    [Test]
    procedure AllFormsGiveSameToken()
    var
        Container: Record "ODBC Blob Container ori";
        Input: Text;
    begin
        CreateContainer(Container, Enum::"ODBC Blob Auth Type ori"::SasToken);
        foreach Input in AcceptedSasForms() do
            AssertToken(Container, Input, TokenTok);
        Container.Delete(true);
    end;

    /// <summary>AC1: the accepted form is stored, Has key is set, and confirming an empty value still removes the key.</summary>
    [Test]
    procedure ApplyStoresAndEmptyRemoves()
    var
        Container: Record "ODBC Blob Container ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        KeyParser: Codeunit "ODBC Blob Key Parser ori";
    begin
        CreateContainer(Container, Enum::"ODBC Blob Auth Type ori"::SasToken);
        Assert.AreEqual('', KeyParser.ApplySecret(Container, 'BlobEndpoint=' + HostTok + '/;SharedAccessSignature=' + TokenTok), 'No warning for a valid token');
        Assert.IsTrue(SecretMgt.HasSecret(Container.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret), 'Stored');
        KeyParser.ApplySecret(Container, '');
        Assert.IsFalse(SecretMgt.HasSecret(Container.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret), 'Empty OK removes the key');
        Container.Delete(true);
    end;

    /// <summary>AC1: for Account key, the key alone and an account connection string give the key.</summary>
    [Test]
    procedure AccountKeyForms()
    var
        Container: Record "ODBC Blob Container ori";
    begin
        CreateContainer(Container, Enum::"ODBC Blob Auth Type ori"::AccountKey);
        AssertToken(Container, AccountKeyTok, AccountKeyTok);
        AssertToken(Container, 'DefaultEndpointsProtocol=https;AccountName=' + AccountTok + ';AccountKey=' + AccountKeyTok + ';EndpointSuffix=core.windows.net', AccountKeyTok);
        Container.Delete(true);
    end;

    /// <summary>AC2/AC4: every refusal in 1033, without the pasted value.</summary>
    [Test]
    procedure Refusals_1033()
    begin
        VerifyRefusals(1033);
    end;

    /// <summary>AC2/AC4: every refusal in 1039, without the pasted value.</summary>
    [Test]
    procedure Refusals_1039()
    begin
        VerifyRefusals(1039);
    end;

    /// <summary>AC2/AC4: a refusal from the card path raises an error, leaves the stored key unchanged and does not echo the value.</summary>
    [Test]
    procedure RefusalLeavesStoredKey()
    var
        Container: Record "ODBC Blob Container ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        KeyParser: Codeunit "ODBC Blob Key Parser ori";
        Credential: Text;
        Refusal: Text;
    begin
        CreateContainer(Container, Enum::"ODBC Blob Auth Type ori"::SasToken);
        KeyParser.ApplySecret(Container, TokenTok);
        ClearLastError();
        Assert.IsFalse(TryApply(Container, 'https://otheracct87.blob.core.windows.net/unitcont87?' + TokenTok), 'Refused');
        Assert.IsFalse(GetLastErrorText().Contains('otheracct87'), 'No pasted account');
        Assert.IsFalse(GetLastErrorText().Contains('SYNTHsig87'), 'No pasted signature');
        Assert.IsTrue(SecretMgt.HasSecret(Container.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret), 'Stored key kept');
        Assert.IsTrue(KeyParser.TryNormalize(Container, TokenTok, Credential, Refusal), 'Valid token still accepted');
        Container.Delete(true);
    end;

    /// <summary>AC2: expired, unparseable and missing-rights warnings, the si case, and all warnings in one text, 1033.</summary>
    [Test]
    procedure Warnings_1033()
    begin
        VerifyWarnings(1033);
    end;

    /// <summary>AC2: the same warnings in 1039.</summary>
    [Test]
    procedure Warnings_1039()
    begin
        VerifyWarnings(1039);
    end;

    /// <summary>AC3: the probe maps blocked to -2, not sent to -1, and an answer or a probe error to -3.</summary>
    [Test]
    procedure ProbeClassification()
    var
        Transport: Codeunit "ODBC Blob Transport ori";
    begin
        Assert.AreEqual(-2, Transport.ClassifyProbe(true, false, true), 'Blocked by environment');
        Assert.AreEqual(-1, Transport.ClassifyProbe(true, false, false), 'No answer');
        Assert.AreEqual(-3, Transport.ClassifyProbe(true, true, false), 'Storage answered the probe');
        Assert.AreEqual(-3, Transport.ClassifyProbe(false, false, false), 'Probe raised an error');
    end;

    /// <summary>AC3: ClassifyNoResponse asks the probe seam exactly once and uses its result; no network traffic.</summary>
    [Test]
    procedure ClassifyNoResponseUsesOneProbe()
    var
        Transport: Codeunit "ODBC Blob Transport ori";
    begin
        BindSubscription(this);
        SetProbe(true, false, true);
        Assert.AreEqual(-2, Transport.ClassifyNoResponse(), 'Blocked');
        SetProbe(true, false, false);
        Assert.AreEqual(-1, Transport.ClassifyNoResponse(), 'No answer');
        SetProbe(true, true, false);
        Assert.AreEqual(-3, Transport.ClassifyNoResponse(), 'Unknown');
        SetProbe(false, false, false);
        Assert.AreEqual(-3, Transport.ClassifyNoResponse(), 'Probe error');
        UnbindSubscription(this);
        Assert.AreEqual(4, ProbeCalls, 'One probe per classification');
    end;

    /// <summary>#89: platform error codes map to the fixed classes; empty and unrelated codes are unknown.</summary>
    [Test]
    procedure ErrorCodeClassification()
    var
        Transport: Codeunit "ODBC Blob Transport ori";
    begin
        Assert.AreEqual(1, Transport.ClassifyErrorCode('NavHttpRequestBlockedByEnvironment'), 'Blocked');
        Assert.AreEqual(2, Transport.ClassifyErrorCode('InvalidUri'), 'URI');
        Assert.AreEqual(2, Transport.ClassifyErrorCode('HttpRequestFailed'), 'Request');
        Assert.AreEqual(3, Transport.ClassifyErrorCode('HttpClientTimeout'), 'Timeout wins over HTTP');
        Assert.AreEqual(3, Transport.ClassifyErrorCode('TaskCanceled'), 'Canceled');
        Assert.AreEqual(4, Transport.ClassifyErrorCode('AuthorizationFailure'), 'Authorization');
        Assert.AreEqual(4, Transport.ClassifyErrorCode('NavSecretTextAccess'), 'Secret');
        Assert.AreEqual(5, Transport.ClassifyErrorCode('Dialog'), 'AL Error()');
        Assert.AreEqual(5, Transport.ClassifyErrorCode(' dialog '), 'Case and spaces');
        Assert.AreEqual(6, Transport.ClassifyErrorCode(''), 'Empty');
        Assert.AreEqual(6, Transport.ClassifyErrorCode('DB:RecordNotFound'), 'Unrelated');
    end;

    /// <summary>#89: the captured class is reported with the probe status in LCID 1033 and the code itself never appears.</summary>
    [Test]
    procedure CaptureNoResponse_1033()
    begin
        VerifyCapture(1033, 'Failure class: timeout.', 'Failure class: unknown.');
    end;

    /// <summary>#89: the captured class is reported with the probe status in LCID 1039 and the code itself never appears.</summary>
    [Test]
    procedure CaptureNoResponse_1039()
    begin
        VerifyCapture(1039, 'Flokkur villu: tímamörk runnu út.', 'Flokkur villu: óþekkt.');
    end;

    /// <summary>Without the seam and without a validated Storage Account no probe is sent: the cause is unknown.</summary>
    [Test]
    procedure ClassifyWithoutAccountIsUnknown()
    var
        Transport: Codeunit "ODBC Blob Transport ori";
    begin
        Assert.AreEqual(-3, Transport.ClassifyNoResponse(), 'No account, no probe');
    end;

    local procedure VerifyRefusals(LanguageId: Integer)
    var
        Container: Record "ODBC Blob Container ori";
        OriginalLanguage: Integer;
    begin
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        CreateContainer(Container, Enum::"ODBC Blob Auth Type ori"::SasToken);
        AssertRefusal(Container, 'https://otheracct87.blob.core.windows.net/' + ContainerTok + '?' + TokenTok, Pick(LanguageId, 'The pasted value names a different Storage account than this card.', 'Gildið sem var límt inn vísar á annan reit Geymslureikningur en þetta spjald.'));
        AssertRefusal(Container, HostTok + '/othercont87/response-x?' + TokenTok, Pick(LanguageId, 'The pasted value names a different Container than this card.', 'Gildið sem var límt inn vísar á annan reit Gámur en þetta spjald.'));
        AssertRefusal(Container, 'https://otheracct87.blob.core.windows.net/othercont87?' + TokenTok, Pick(LanguageId, 'The pasted value names a different Storage account and Container than this card.', 'Gildið sem var límt inn vísar á aðra reiti Geymslureikningur og Gámur en þetta spjald.'));
        AssertRefusal(Container, 'https://files.example.invalid/' + ContainerTok + '?' + TokenTok, Pick(LanguageId, 'Only addresses of the form https://<account>.blob.core.windows.net are accepted.', 'Aðeins slóðir á forminu https://<account>.blob.core.windows.net eru samþykktar.'));
        AssertRefusal(Container, 'http://unitacct87.blob.core.windows.net/?' + TokenTok, Pick(LanguageId, 'Only addresses of the form', 'Aðeins slóðir á forminu'));
        AssertRefusal(Container, 'AccountName=' + AccountTok + ';SharedAccessSignature=' + TokenTok + ';EndpointSuffix=core.usgovcloudapi.net', Pick(LanguageId, 'Only addresses of the form', 'Aðeins slóðir á forminu'));
        AssertRefusal(Container, 'not a key', Pick(LanguageId, 'No SAS token was found.', 'Enginn SAS-tóki fannst.'));
        AssertRefusal(Container, HostTok + '/' + ContainerTok, Pick(LanguageId, 'No SAS token was found.', 'Enginn SAS-tóki fannst.'));
        AssertRefusal(Container, 'sv=2024-11-04&sp=rd&se=2099-01-01', Pick(LanguageId, 'The SAS token is incomplete', 'SAS-tókinn er ófullgerður'));
        AssertRefusal(Container, TokenTok + '&sig=SYNTHsecond87', Pick(LanguageId, 'The SAS token is incomplete', 'SAS-tókinn er ófullgerður'));
        AssertRefusal(Container, 'sv=2024-11-04&sig=', Pick(LanguageId, 'The SAS token is incomplete', 'SAS-tókinn er ófullgerður'));
        AssertRefusal(Container, 'AccountName=' + AccountTok + ';AccountKey=' + AccountKeyTok + ';SharedAccessSignature=' + TokenTok, Pick(LanguageId, 'The connection string could not be read', 'Ekki tókst að lesa tengistrenginn'));
        AssertRefusal(Container, 'SharedAccessSignature=' + TokenTok + ';SharedAccessSignature=' + TokenTok, Pick(LanguageId, 'The connection string could not be read', 'Ekki tókst að lesa tengistrenginn'));
        AssertRefusal(Container, 'AccountName=otheracct87;BlobEndpoint=' + HostTok + '/;SharedAccessSignature=' + TokenTok, Pick(LanguageId, 'The connection string could not be read', 'Ekki tókst að lesa tengistrenginn'));
        AssertRefusal(Container, AccountKeyTok, Pick(LanguageId, 'This is an account key, but the authentication type is SAS token.', 'Þetta er reikningslykill en auðkenningartegundin er SAS-tóki.'));
        AssertRefusal(Container, 'AccountName=' + AccountTok + ';AccountKey=' + AccountKeyTok, Pick(LanguageId, 'This is an account key', 'Þetta er reikningslykill'));
        Container.Delete(true);
        CreateContainer(Container, Enum::"ODBC Blob Auth Type ori"::AccountKey);
        AssertRefusal(Container, TokenTok, Pick(LanguageId, 'This is a SAS token, but the authentication type is Account key.', 'Þetta er SAS-tóki en auðkenningartegundin er Reikningslykill.'));
        AssertRefusal(Container, '?' + TokenTok, Pick(LanguageId, 'This is a SAS token', 'Þetta er SAS-tóki'));
        AssertRefusal(Container, 'BlobEndpoint=' + HostTok + ';SharedAccessSignature=' + TokenTok, Pick(LanguageId, 'This is a SAS token', 'Þetta er SAS-tóki'));
        AssertRefusal(Container, 'short', Pick(LanguageId, 'No account key was found.', 'Enginn reikningslykill fannst.'));
        Container.Delete(true);
        GlobalLanguage(OriginalLanguage);
    end;

    local procedure VerifyWarnings(LanguageId: Integer)
    var
        KeyParser: Codeunit "ODBC Blob Key Parser ori";
        Warnings: Text;
        OriginalLanguage: Integer;
    begin
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Assert.AreEqual('', KeyParser.GetWarnings(TokenTok, CurrentDateTime()), 'Valid token, no warning');
        Assert.AreEqual('', KeyParser.GetWarnings('sv=2024-11-04&sig=SYNTHsig87&sp=racwdl', CurrentDateTime()), 'No se, no expiry warning');
        Warnings := KeyParser.GetWarnings('sv=2024-11-04&se=2000-01-01&sp=r&sig=SYNTHsig87', CurrentDateTime());
        Assert.IsTrue(Warnings.StartsWith(Pick(LanguageId, 'The key was saved, but check it:', 'Lykillinn var vistaður en athugaðu hann:')), 'One message: ' + Warnings);
        Assert.IsTrue(Warnings.Contains(Pick(LanguageId, 'The SAS token has expired (se).', 'SAS-tókinn er útrunninn (se).')), 'Expired');
        Assert.IsTrue(Warnings.Contains(Pick(LanguageId, 'does not give both read (r) and delete (d) rights', 'veitir ekki bæði les- (r) og eyðingarheimild (d)')), 'Rights in the same message');
        Assert.IsFalse(Warnings.Contains('SYNTHsig87'), 'No pasted value');
        Warnings := KeyParser.GetWarnings('sv=2024-11-04&se=soon&sp=rd&sig=SYNTHsig87', CurrentDateTime());
        Assert.IsTrue(Warnings.Contains(Pick(LanguageId, 'could not be checked', 'Ekki tókst að athuga gildistíma')), 'Unparseable expiry');
        Warnings := KeyParser.GetWarnings('sv=2024-11-04&se=&sp=rd&sig=SYNTHsig87', CurrentDateTime());
        Assert.IsTrue(Warnings.Contains(Pick(LanguageId, 'could not be checked', 'Ekki tókst að athuga gildistíma')), 'Empty expiry');
        Assert.IsTrue(KeyParser.GetWarnings('sv=2024-11-04&sig=SYNTHsig87', CurrentDateTime()).Contains(Pick(LanguageId, 'read (r)', 'les- (r)')), 'Missing sp');
        Assert.AreEqual('', KeyParser.GetWarnings('sv=2024-11-04&si=policy87&se=2099-01-01&sig=SYNTHsig87', CurrentDateTime()), 'si: rights live in Azure');
        Warnings := KeyParser.GetWarnings('sv=2024-11-04&si=policy87&se=2000-01-01T00%3A00%3A00Z&sig=SYNTHsig87', CurrentDateTime());
        Assert.IsTrue(Warnings.Contains(Pick(LanguageId, 'has expired', 'útrunninn')), 'si never hides expiry');
        Assert.IsFalse(Warnings.Contains(Pick(LanguageId, 'read (r)', 'les- (r)')), 'si suppresses rights');
        GlobalLanguage(OriginalLanguage);
    end;

    local procedure AcceptedSasForms() Forms: List of [Text]
    begin
        Forms.Add(TokenTok);
        Forms.Add('?' + TokenTok);
        Forms.Add('  ' + TokenTok + '  ');
        Forms.Add(HostTok + '?' + TokenTok);
        Forms.Add(HostTok + '/?' + TokenTok);
        Forms.Add(HostTok + '/' + ContainerTok + '?' + TokenTok);
        Forms.Add(HostTok + '/' + ContainerTok + '/folder/response-x?' + TokenTok);
        Forms.Add('BlobEndpoint=' + HostTok + '/;SharedAccessSignature=' + TokenTok);
        Forms.Add('BlobEndpoint=' + HostTok + '/' + ContainerTok + ';SharedAccessSignature=?' + TokenTok + ';');
        Forms.Add('DefaultEndpointsProtocol=https;AccountName=' + AccountTok + ';SharedAccessSignature=' + TokenTok + ';EndpointSuffix=core.windows.net');
    end;

    local procedure AssertToken(Container: Record "ODBC Blob Container ori"; Input: Text; Expected: Text)
    var
        KeyParser: Codeunit "ODBC Blob Key Parser ori";
        Credential: Text;
        Refusal: Text;
    begin
        Assert.IsTrue(KeyParser.TryNormalize(Container, Input, Credential, Refusal), 'Accepted form, refusal: ' + Refusal);
        Assert.AreEqual(Expected, Credential, 'Same stored credential');
    end;

    local procedure AssertRefusal(Container: Record "ODBC Blob Container ori"; Input: Text; Expected: Text)
    var
        KeyParser: Codeunit "ODBC Blob Key Parser ori";
        Credential: Text;
        Refusal: Text;
    begin
        Assert.IsFalse(KeyParser.TryNormalize(Container, Input, Credential, Refusal), 'Refused');
        Assert.AreEqual('', Credential, 'Nothing extracted');
        Assert.IsTrue(Refusal.StartsWith(Expected), 'Expected refusal: ' + Refusal);
        Assert.IsFalse(Refusal.Contains('SYNTH'), 'No pasted key');
        Assert.IsFalse(Refusal.Contains('otheracct87'), 'No pasted account');
        Assert.IsFalse(Refusal.Contains('othercont87'), 'No pasted container');
        Assert.IsFalse(Refusal.Contains('example.invalid'), 'No pasted host');
    end;

    local procedure VerifyCapture(LanguageId: Integer; TimeoutClass: Text; UnknownClass: Text)
    var
        Transport: Codeunit "ODBC Blob Transport ori";
        Failure: Codeunit "ODBC Blob Failure ori";
        OriginalLanguage: Integer;
        Status: Integer;
        StorageCode: Text;
        FailureClass: Integer;
    begin
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        BindSubscription(this);
        Failure.Reset();
        SetProbe(true, true, false);
        asserterror Transport.CaptureNoResponse('HttpClientTimeout-DO-NOT-ECHO');
        Assert.IsTrue(GetLastErrorText().Contains(TimeoutClass), 'Timeout class: ' + GetLastErrorText());
        Assert.IsTrue(GetLastErrorText().StartsWith(Pick(LanguageId, 'The cause of the ODBC blob failure could not be determined.', 'Ekki tókst að greina orsök villunnar í ODBC blob-flutningi.')), 'Probe status kept');
        Assert.IsFalse(GetLastErrorText().Contains('DO-NOT-ECHO'), 'No error code text');
        Assert.IsTrue(Failure.GetDetails(Status, StorageCode, FailureClass), 'Failure recorded');
        Assert.AreEqual(-3, Status, 'Status from the probe');
        Assert.AreEqual(3, FailureClass, 'Timeout class');
        Failure.Reset();
        SetProbe(true, false, true);
        asserterror Transport.CaptureNoResponse('');
        Assert.IsTrue(GetLastErrorText().Contains(UnknownClass), 'Unknown class: ' + GetLastErrorText());
        Assert.IsTrue(GetLastErrorText().Contains(Pick(LanguageId, 'Allow HttpClient Requests', 'Leyfa HttpClient-beiðnir')), 'Blocked probe status kept');
        Assert.IsTrue(Failure.GetDetails(Status, StorageCode, FailureClass), 'Failure recorded');
        Assert.AreEqual(-2, Status, 'Blocked status');
        Assert.AreEqual(6, FailureClass, 'Unknown class');
        Failure.Reset();
        UnbindSubscription(this);
        GlobalLanguage(OriginalLanguage);
    end;

    local procedure Pick(LanguageId: Integer; English: Text; Icelandic: Text): Text
    begin
        if LanguageId = 1039 then
            exit(Icelandic);
        exit(English);
    end;

    local procedure CreateContainer(var Container: Record "ODBC Blob Container ori"; AuthType: Enum "ODBC Blob Auth Type ori")
    begin
        if Container.Get('XODBC87') then
            Container.Delete(true);
        Container.Init();
        Container.Code := 'XODBC87';
        Container."Storage Account" := AccountTok;
        Container."Container Name" := ContainerTok;
        Container."Auth Type" := AuthType;
        Container.Insert(true);
    end;

    [TryFunction]
    local procedure TryApply(Container: Record "ODBC Blob Container ori"; Input: Text)
    var
        KeyParser: Codeunit "ODBC Blob Key Parser ori";
    begin
        KeyParser.ApplySecret(Container, Input);
    end;

    local procedure SetProbe(NewRan: Boolean; NewSent: Boolean; NewBlocked: Boolean)
    begin
        StubRan := NewRan;
        StubSent := NewSent;
        StubBlocked := NewBlocked;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"ODBC Blob Transport ori", 'OnProbeStorage', '', false, false)]
    local procedure OnProbeStorage(var Handled: Boolean; var ProbeRan: Boolean; var Sent: Boolean; var Blocked: Boolean)
    begin
        ProbeCalls += 1;
        ProbeRan := StubRan;
        Sent := StubSent;
        Blocked := StubBlocked;
        Handled := true;
    end;
}
