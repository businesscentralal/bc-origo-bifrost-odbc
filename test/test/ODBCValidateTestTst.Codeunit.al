namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.Security.Encryption;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;
using System.Text;

/// <summary>
/// Story #76: Validate setup runs ODBC.Source.Test through the Foundation Dispatcher, and the removed AES key secrets are cleaned up.
/// The mock transport never connects anywhere; all secret values are synthetic.
/// </summary>
codeunit 98163 "ODBC Validate Test Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Mock: Codeunit "ODBC Mock Transport ori";
        SourceCodeTok: Label 'XODBC76', Locked = true;
        FakeKeyTok: Label '0123456789abcdef', Locked = true;
        FakeConnectionTok: Label 'Driver={Mock};Server=example.invalid;Password=x-unit-only;', Locked = true;
        FakeFailureTok: Label 'Password=x-unit-only', Locked = true;
        PassResponseTok: Label '{"driverName":"Mock ODBC","dbmsName":"MockDB","dbmsVersion":"1.0","databaseInfo":{"databaseKind":"BC","navDatabase":true,"collation":"Icelandic_100_CS_AS","codePage":1252,"platformVersion":"29.0","databaseRole":"Tenant","companies":["CRONUS International Ltd."]}}', Locked = true;
        DeniedObjectTypeTok: Label 'TableData', Locked = true;
        DeniedObjectIdTok: Label '73741268', Locked = true;
        DeniedObjectNameTok: Label 'ODBC Source ori', Locked = true;
        DeniedPermissionTok: Label 'Read', Locked = true;
        DeniedAppTok: Label 'Bifrost ODBC', Locked = true;
        NextStepTok: Label 'nextStep', Locked = true;
        PermissionOfAppTok: Label '%1: %2)', Locked = true, Comment = '%1 = denied permission, %2 = app name';
        LastMessage: Text;

    /// <summary>AC7, AC8: a passing test fills the detection fields on the open card (1033).</summary>
    [Test]
    [HandlerFunctions('CaptureMessage')]
    procedure Scenario_AC07_AC08_ValidatePasses_1033()
    begin
        VerifyValidatePasses(1033);
    end;

    /// <summary>AC7, AC8: a passing test fills the detection fields on the open card (1039).</summary>
    [Test]
    [HandlerFunctions('CaptureMessage')]
    procedure Scenario_AC07_AC08_ValidatePasses_1039()
    begin
        VerifyValidatePasses(1039);
    end;

    /// <summary>AC7: an alias source is tested too (1033).</summary>
    [Test]
    [HandlerFunctions('CaptureMessage')]
    procedure Scenario_AC07_AliasSourceIsTested_1033()
    begin
        VerifyAliasTested(1033);
    end;

    /// <summary>AC7: an alias source is tested too (1039).</summary>
    [Test]
    [HandlerFunctions('CaptureMessage')]
    procedure Scenario_AC07_AliasSourceIsTested_1039()
    begin
        VerifyAliasTested(1039);
    end;

    /// <summary>AC9: a failing test shows only a safe diagnostic and no success message (1033).</summary>
    [Test]
    procedure Scenario_AC09_ValidateFails_1033()
    begin
        VerifyValidateFails(1033);
    end;

    /// <summary>AC9: a failing test shows only a safe diagnostic and no success message (1039).</summary>
    [Test]
    procedure Scenario_AC09_ValidateFails_1039()
    begin
        VerifyValidateFails(1039);
    end;

    /// <summary>AC10: an invalid setup sends nothing (1033).</summary>
    [Test]
    procedure Scenario_AC10_InvalidSetupSendsNothing_1033()
    begin
        VerifyInvalidSendsNothing(1033);
    end;

    /// <summary>AC10: an invalid setup sends nothing (1039).</summary>
    [Test]
    procedure Scenario_AC10_InvalidSetupSendsNothing_1039()
    begin
        VerifyInvalidSendsNothing(1039);
    end;

    /// <summary>AC11: a user with the Read role runs the dispatch through Foundation (1033).</summary>
    [Test]
    procedure Scenario_AC11_ReadRoleDispatch_1033()
    begin
        VerifyReadRoleDispatch(1033);
    end;

    /// <summary>AC11: a user with the Read role runs the dispatch through Foundation (1039).</summary>
    [Test]
    procedure Scenario_AC11_ReadRoleDispatch_1039()
    begin
        VerifyReadRoleDispatch(1039);
    end;

    /// <summary>AC11: a user without any ODBC permission is refused and nothing is updated (1033).</summary>
    [Test]
    procedure Scenario_AC11_NoPermissionRefused_1033()
    begin
        VerifyNoPermission(1033);
    end;

    /// <summary>AC11: a user without any ODBC permission is refused and nothing is updated (1039).</summary>
    [Test]
    procedure Scenario_AC11_NoPermissionRefused_1039()
    begin
        VerifyNoPermission(1039);
    end;

    /// <summary>AC3: the cleanup removes only the AES entries, idempotently (1033).</summary>
    [Test]
    procedure Scenario_AC03_AesCleanup_1033()
    begin
        VerifyAesCleanup(1033);
    end;

    /// <summary>AC3: the cleanup removes only the AES entries, idempotently (1039).</summary>
    [Test]
    procedure Scenario_AC03_AesCleanup_1039()
    begin
        VerifyAesCleanup(1039);
    end;

    local procedure VerifyValidatePasses(LanguageId: Integer)
    var
        Source: Record "ODBC Source ori";
        Card: TestPage "ODBC Source Card ori";
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := Initialize(LanguageId, '');
        Mock.SetResponse(PassResponseTok);
        Card.OpenEdit();
        Card.GoToKey(SourceCodeTok);
        Assert.AreEqual('', Format(Card."Collation".Value), 'Detection is empty before the test');
        Card.ValidateSetup.Invoke();
        Assert.AreEqual(LanguageId, GlobalLanguage(), 'The dispatch leaves the language of the user unchanged');
        Assert.AreEqual(1, MockCalls(), 'Exactly one request went to the transport');
        Assert.IsTrue(LastMessage.Contains('Mock ODBC'), 'The result names the driver');
        Assert.AreEqual('Icelandic_100_CS_AS', Format(Card."Collation".Value), 'The open card shows the detected collation');
        Assert.AreEqual('1252', Format(Card."Code Page".Value), 'The open card shows the code page');
        Assert.AreEqual('29.0', Format(Card."Platform Version".Value), 'The open card shows the platform version');
        Assert.IsTrue(Format(Card.Companies.Value).Contains('CRONUS International Ltd.'), 'The open card shows the companies');
        Card.Close();
        Source.Get(SourceCodeTok);
        Assert.AreEqual(Source."Database Kind"::BC, Source."Database Kind", 'Database kind stored');
        Assert.AreEqual(Source."Database Role"::Tenant, Source."Database Role", 'Database role stored');
        Assert.AreNotEqual(0DT, Source."Detected At", 'Detected at stored');
        Cleanup(PreviousLanguage);
    end;

    local procedure VerifyAliasTested(LanguageId: Integer)
    var
        Card: TestPage "ODBC Source Card ori";
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := Initialize(LanguageId, 'localhost-master');
        Mock.SetResponse(PassResponseTok);
        Card.OpenEdit();
        Card.GoToKey(SourceCodeTok);
        Card.ValidateSetup.Invoke();
        Assert.AreEqual(1, MockCalls(), 'The alias source is tested');
        Assert.AreEqual('Icelandic_100_CS_AS', Format(Card."Collation".Value), 'Detection filled for the alias source');
        Card.Close();
        Cleanup(PreviousLanguage);
    end;

    local procedure VerifyValidateFails(LanguageId: Integer)
    var
        Source: Record "ODBC Source ori";
        Card: TestPage "ODBC Source Card ori";
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := Initialize(LanguageId, '');
        Mock.Fail();
        Card.OpenEdit();
        Card.GoToKey(SourceCodeTok);
        asserterror Card.ValidateSetup.Invoke();
        Assert.IsFalse(GetLastErrorText().Contains(FakeFailureTok), 'No secret in the error');
        Assert.IsFalse(GetLastErrorText().Contains(FakeConnectionTok), 'No connection string in the error');
        Assert.IsFalse(GetLastErrorText().Contains(FakeKeyTok), 'No key in the error');
        Assert.AreEqual('', LastMessage, 'No success message when the test fails');
        Card.Close();
        Source.Get(SourceCodeTok);
        Assert.AreEqual(Source."Database Kind"::Unknown, Source."Database Kind", 'Nothing detected after a failure');
        Cleanup(PreviousLanguage);
    end;

    local procedure VerifyInvalidSendsNothing(LanguageId: Integer)
    var
        Source: Record "ODBC Source ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Card: TestPage "ODBC Source Card ori";
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := Initialize(LanguageId, '');
        Source.Get(SourceCodeTok);
        SecretMgt.DeleteSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::EnvelopeKey);
        Card.OpenEdit();
        Card.GoToKey(SourceCodeTok);
        asserterror Card.ValidateSetup.Invoke();
        Assert.AreEqual(0, MockCalls(), 'Invalid setup: zero sends');
        Assert.AreEqual('', LastMessage, 'No message when validation fails');
        Card.Close();
        Cleanup(PreviousLanguage);
    end;

    local procedure VerifyReadRoleDispatch(LanguageId: Integer)
    var
        Source: Record "ODBC Source ori";
        TestRun: Codeunit "ODBC Source Test Run ori";
        PreviousLanguage: Integer;
        Detail: Text;
    begin
        PreviousLanguage := Initialize(LanguageId, '');
        Mock.SetResponse(PassResponseTok);
        // The shipped Foundation Read role includes ODBC through ODBC Read Role ori.
        // Its platform grants are required by the Dispatcher deployment-scope check.
        LowerPermissions.SetExactPermissionSet('BIFROST Read ori');
        Assert.IsTrue(TestRun.Run(SourceCodeTok, Detail), 'The Read role can run the test: ' + Detail);
        Assert.AreEqual(1, MockCalls(), 'One send');
        Assert.IsFalse(Source.WritePermission(), 'The Read role has no write permission');
        LowerPermissions.SetOutsideO365Scope();
        Source.Get(SourceCodeTok);
        Assert.AreEqual(Source."Database Kind"::BC, Source."Database Kind", 'Detection stored for the Read role');
        Cleanup(PreviousLanguage);
    end;

    local procedure VerifyNoPermission(LanguageId: Integer)
    var
        Source: Record "ODBC Source ori";
        TestRun: Codeunit "ODBC Source Test Run ori";
        PreviousLanguage: Integer;
        CapturedLanguage: Integer;
        Detail: Text;
        ErrorText: Text;
    begin
        PreviousLanguage := Initialize(LanguageId, '');
        Mock.SetResponse(PassResponseTok);
        LowerPermissions.SetExactPermissionSet('D365 BASIC');
        asserterror Detail := Format(TestRun.Run(SourceCodeTok, Detail));
        // #105: capture before anything else can reset the last error.
        ErrorText := GetLastErrorText();
        CapturedLanguage := GlobalLanguage();
        LowerPermissions.SetOutsideO365Scope();
        // AC01/AC02/AC03: the platform permission error names the denied ODBC object, its permission and the app.
        // Observed on BC 29 (w129-46) in 1033 and 1039: (TableData 73741268 ODBC Source ori <caption> Read: Bifrost ODBC);
        // the Read on ODBC Source ori in ValidateSetup is refused before codeunit 73741298 needs Execute.
        // The localized prefix comes from the server language module and is not asserted.
        Assert.AreEqual(LanguageId, CapturedLanguage, 'Language at capture: ' + ErrorText);
        Assert.IsTrue(ErrorText.Contains(DeniedObjectTypeTok), 'Denied object type in the error: ' + ErrorText);
        Assert.IsTrue(ErrorText.Contains(DeniedObjectIdTok), 'Denied object ID in the error: ' + ErrorText);
        Assert.IsTrue(ErrorText.Contains(DeniedObjectNameTok), 'Denied object name in the error: ' + ErrorText);
        Assert.IsTrue(ErrorText.Contains(DeniedPermissionTok), 'Denied permission in the error: ' + ErrorText);
        Assert.IsTrue(ErrorText.Contains(DeniedAppTok), 'App in the error: ' + ErrorText);
        Assert.IsTrue(ErrorText.Contains(StrSubstNo(PermissionOfAppTok, DeniedPermissionTok, DeniedAppTok)), 'Permission-denied form in the error: ' + ErrorText);
        // AC04: no structured reply.
        Assert.AreEqual('', Detail, 'No structured reply: ' + ErrorText);
        Assert.IsFalse(ErrorText.Contains(NextStepTok), 'No nextStep in the error: ' + ErrorText);
        Assert.AreEqual(0, MockCalls(), 'No send without permission');
        Source.Get(SourceCodeTok);
        Assert.AreEqual(Source."Database Kind"::Unknown, Source."Database Kind", 'No partial update');
        Cleanup(PreviousLanguage);
    end;

    local procedure VerifyAesCleanup(LanguageId: Integer)
    var
        Source: Record "ODBC Source ori";
        Other: Record "ODBC Source ori";
        Orphan: Record "ODBC Source ori";
        UpgradeCleanup: Codeunit "ODBC Upgrade ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        CallerBefore: JsonObject;
        AliasBefore: JsonObject;
        CallerAfter: JsonObject;
        AliasAfter: JsonObject;
        PreviousLanguage: Integer;
        Pass: Integer;
    begin
        PreviousLanguage := Initialize(LanguageId, '');
        Source.Get(SourceCodeTok);
        Other.Code := 'XODBC76B';
        Other."Database Alias" := 'localhost-master';
        Other."Relay Connection Code" := Source."Relay Connection Code";
        Other."Read Only" := true;
        Other.Insert(true);
        SecretMgt.SetEnvelopeKey(Other.SystemId, FakeKeyTok);
        Orphan.Code := 'XODBC76C';
        Orphan.Insert(true);
        SeedAes(Source.SystemId, true);
        SeedAes(Other.SystemId, true);
        SeedAes(Orphan.SystemId, false);
        CallerBefore := CleanupRequestSnapshot(Source);
        AliasBefore := CleanupRequestSnapshot(Other);
        for Pass := 1 to 2 do begin
            UpgradeCleanup.RemoveAesSecrets();
            Assert.IsFalse(AesPresent(Source.SystemId), 'AES main, length and fingerprint of source 1 removed, pass ' + Format(Pass));
            Assert.IsFalse(AesPresent(Other.SystemId), 'AES entries of source 2 removed, pass ' + Format(Pass));
            Assert.IsFalse(AesPresent(Orphan.SystemId), 'Orphaned length and fingerprint removed, pass ' + Format(Pass));
            Assert.IsTrue(SecretMgt.HasSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString), 'Connection string kept, pass ' + Format(Pass));
            Assert.IsTrue(SecretMgt.HasSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::EnvelopeKey), 'Agent key kept, pass ' + Format(Pass));
            Assert.IsTrue(SecretMgt.HasSecret(Other.SystemId, Enum::"ODBC Secret Kind ori"::EnvelopeKey), 'Agent key of source 2 kept, pass ' + Format(Pass));
            CallerAfter := CleanupRequestSnapshot(Source);
            AliasAfter := CleanupRequestSnapshot(Other);
            Assert.AreEqual(Format(CallerBefore), Format(CallerAfter), 'Caller payload, routing, schema and fixed seal preserved, pass ' + Format(Pass));
            Assert.AreEqual(Format(AliasBefore), Format(AliasAfter), 'Alias payload, routing, schema and fixed seal preserved, pass ' + Format(Pass));
        end;
        Orphan.Delete(true);
        Other.Delete(true);
        Cleanup(PreviousLanguage);
    end;

    local procedure CleanupRequestSnapshot(Source: Record "ODBC Source ori") Snapshot: JsonObject
    var
        Relay: Record "ODBC Relay Connection ori";
        Validation: Codeunit "ODBC Setup Validation ori";
        Transport: Codeunit "ODBC Relay Transport ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Envelope: Codeunit "ODBC Envelope ori";
        Cipher: Codeunit "Rijndael Cryptography";
        Base64: Codeunit "Base64 Convert";
        Request: JsonObject;
        Sealed: JsonObject;
        Payload: JsonObject;
        WireFields: JsonArray;
        SecretBody: SecretText;
        KeyBase64: SecretText;
        Body: Text;
        Method: Text;
        Plain: Text;
        CipherText: Text;
        Mac: Text;
        FieldName: Text;
    begin
        Validation.ValidateSetup(Source.Code);
        Request.Add('query', 'SELECT 1');
        Request.Add('parameters', 'x');
        Transport.BuildRequest(Source, 'Query', Request, Body, SecretBody, Method);
        Assert.IsTrue(Sealed.ReadFrom(Body), 'Actual wire body is JSON');
        Assert.AreEqual('v2', Sealed.GetText('v'), 'Actual wire version is v2');
        Assert.AreEqual('GET', Method, 'Query HTTP method');
        foreach FieldName in Sealed.Keys() do
            WireFields.Add(FieldName);
        // Decrypt the actual request with the known synthetic agent key, not an unrelated literal payload.
        KeyBase64 := Base64.ToBase64(FakeKeyTok);
        Cipher.InitRijndaelProvider();
        Cipher.SetBlockSize(128);
        Cipher.SetCipherMode('CBC');
        Cipher.SetPaddingMode('PKCS7');
        Cipher.SetEncryptionData(KeyBase64, Sealed.GetText('iv'));
        Plain := Cipher.Decrypt(Sealed.GetText('sealed'));
        Assert.IsTrue(Payload.ReadFrom(Plain), 'Actual sealed plaintext is JSON');
        if Source."Database Alias" = '' then begin
            Assert.AreEqual(Format(FakeConnectionTok), Payload.GetText('connectionString'), 'Caller connection string preserved');
            Assert.IsFalse(Payload.Contains('dbAlias'), 'Caller request has no alias');
        end else begin
            Assert.AreEqual(Source."Database Alias", Payload.GetText('dbAlias'), 'Alias routing preserved');
            Assert.IsFalse(Payload.Contains('connectionString'), 'Alias request has no caller connection string');
        end;
        Envelope.SealWith(SecretMgt.GetEnvelopeKey(Source.SystemId), Sealed.GetText('requestId'), Sealed.GetText('timestamp'), Sealed.GetText('iv'), Plain, CipherText, Mac);
        Assert.AreEqual(Sealed.GetText('sealed'), CipherText, 'Actual ciphertext re-seals identically');
        Assert.AreEqual(Sealed.GetText('mac'), Mac, 'Actual MAC authenticates the plaintext');
        // Fix only random/time inputs when comparing ciphertext and MAC across cleanup passes.
        Envelope.SealWith(SecretMgt.GetEnvelopeKey(Source.SystemId), 'req-1', '2026-12-15T10:00:00Z', 'MDEyMzQ1Njc4OWFiY2RlZg==', Plain, CipherText, Mac);
        Relay.Get(Source."Relay Connection Code");
        Snapshot.Add('relayCode', Relay.Code);
        Snapshot.Add('relayNamespace', Relay."Relay Namespace");
        Snapshot.Add('hybridConnection', Relay."Hybrid Connection Name");
        Snapshot.Add('method', Method);
        Snapshot.Add('wireFields', WireFields);
        Snapshot.Add('payload', Payload);
        Snapshot.Add('fixedCiphertext', CipherText);
        Snapshot.Add('fixedMac', Mac);
    end;

    local procedure SeedAes(OwnerId: Guid; WithMain: Boolean)
    var
        Upgrade: Codeunit "ODBC Upgrade ori";
    begin
        if WithMain then
            Upgrade.SetLegacyEntry(OwnerId, '', 'synthetic-aes-value');
        Upgrade.SetLegacyEntry(OwnerId, '-L', '19');
        Upgrade.SetLegacyEntry(OwnerId, '-F', '12345');
    end;

    local procedure AesPresent(OwnerId: Guid): Boolean
    var
        Upgrade: Codeunit "ODBC Upgrade ori";
    begin
        exit(Upgrade.HasLegacyEntry(OwnerId, '') or Upgrade.HasLegacyEntry(OwnerId, '-L') or Upgrade.HasLegacyEntry(OwnerId, '-F'));
    end;

    local procedure MockCalls(): Integer
    var
        Request: JsonObject;
    begin
        exit(Mock.GetRequest(Request));
    end;

    local procedure Initialize(LanguageId: Integer; Alias: Text) PreviousLanguage: Integer
    var
        Relay: Record "ODBC Relay Connection ori";
        Source: Record "ODBC Source ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        FakeText: Text;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        DeleteFixture();
        Mock.Reset();
        Clear(LastMessage);
        Relay.Code := SourceCodeTok;
        Relay."Relay Namespace" := 'unit.invalid';
        Relay."Hybrid Connection Name" := 'mock';
        Relay."SAS Key Name" := 'mock';
        Relay.Insert(true);
        FakeText := 'fake-relay-key';
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, FakeText);
        Source.Code := SourceCodeTok;
        Source."Relay Connection Code" := Relay.Code;
        Source.Transport := Source.Transport::Mock;
        Source."Read Only" := true;
        Source."Database Alias" := CopyStr(Alias, 1, MaxStrLen(Source."Database Alias"));
        Source.Insert(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, FakeKeyTok);
        FakeText := FakeConnectionTok;
        SecretMgt.SetConnectionText(Source.SystemId, FakeText);
        Commit();
    end;

    local procedure Cleanup(PreviousLanguage: Integer)
    begin
        DeleteFixture();
        Mock.Reset();
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure DeleteFixture()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
    begin
        if Source.Get(SourceCodeTok) then
            Source.Delete(true);
        if Relay.Get(SourceCodeTok) then
            Relay.Delete(true);
    end;

    [MessageHandler]
    procedure CaptureMessage(Message: Text[1024])
    begin
        LastMessage := Message;
    end;
}
