namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Story #76: Validate setup runs ODBC.Source.Test through the Foundation Dispatcher, and the removed AES key secrets are cleaned up.
/// The mock transport never connects anywhere; all secret values are synthetic.
/// </summary>
codeunit 98161 "ODBC Validate Test Tst ori"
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
        Detail: Text;
    begin
        PreviousLanguage := Initialize(LanguageId, '');
        Mock.SetResponse(PassResponseTok);
        LowerPermissions.SetExactPermissionSet('D365 BASIC');
        asserterror Detail := Format(TestRun.Run(SourceCodeTok, Detail));
        LowerPermissions.SetOutsideO365Scope();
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
        Transport: Codeunit "ODBC Relay Transport ori";
        Envelope: Codeunit "ODBC Envelope ori";
        Request: JsonObject;
        BodyBefore: Text;
        BodyAfter: Text;
        MethodBefore: Text;
        MethodAfter: Text;
        CipherBefore: Text;
        CipherAfter: Text;
        MacBefore: Text;
        MacAfter: Text;
        SecretBodyBefore: SecretText;
        SecretBodyAfter: SecretText;
        PreviousLanguage: Integer;
        Pass: Integer;
    begin
        PreviousLanguage := Initialize(LanguageId, '');
        Source.Get(SourceCodeTok);
        Other.Code := 'XODBC76B';
        Other."Database Alias" := 'localhost-master';
        Other.Insert(true);
        SecretMgt.SetEnvelopeKey(Other.SystemId, FakeKeyTok);
        Orphan.Code := 'XODBC76C';
        Orphan.Insert(true);
        SeedAes(Source.SystemId, true);
        SeedAes(Other.SystemId, true);
        SeedAes(Orphan.SystemId, false);
        Request.Add('query', 'SELECT 1');
        Request.Add('parameters', 'x');
        Transport.BuildRequest(Source, 'Query', Request, BodyBefore, SecretBodyBefore, MethodBefore);
        Envelope.SealWith(SecretMgt.GetEnvelopeKey(Source.SystemId), 'req-1', '2026-12-15T10:00:00Z', 'MDEyMzQ1Njc4OWFiY2RlZg==', 'plain-payload', CipherBefore, MacBefore);
        for Pass := 1 to 2 do begin
            UpgradeCleanup.RemoveAesSecrets();
            Assert.IsFalse(AesPresent(Source.SystemId), 'AES main, length and fingerprint of source 1 removed, pass ' + Format(Pass));
            Assert.IsFalse(AesPresent(Other.SystemId), 'AES entries of source 2 removed, pass ' + Format(Pass));
            Assert.IsFalse(AesPresent(Orphan.SystemId), 'Orphaned length and fingerprint removed, pass ' + Format(Pass));
            Assert.IsTrue(SecretMgt.HasSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString), 'Connection string kept, pass ' + Format(Pass));
            Assert.IsTrue(SecretMgt.HasSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::EnvelopeKey), 'Agent key kept, pass ' + Format(Pass));
            Assert.IsTrue(SecretMgt.HasSecret(Other.SystemId, Enum::"ODBC Secret Kind ori"::EnvelopeKey), 'Agent key of source 2 kept, pass ' + Format(Pass));
        end;
        Transport.BuildRequest(Source, 'Query', Request, BodyAfter, SecretBodyAfter, MethodAfter);
        Envelope.SealWith(SecretMgt.GetEnvelopeKey(Source.SystemId), 'req-1', '2026-12-15T10:00:00Z', 'MDEyMzQ1Njc4OWFiY2RlZg==', 'plain-payload', CipherAfter, MacAfter);
        Assert.AreEqual(MethodBefore, MethodAfter, 'Same method');
        Assert.AreEqual(CipherBefore, CipherAfter, 'Same ciphertext with fixed inputs');
        Assert.AreEqual(MacBefore, MacAfter, 'Same MAC with fixed inputs');
        Assert.AreEqual(StrLen(BodyBefore) > 0, StrLen(BodyAfter) > 0, 'A sealed body is built before and after');
        Orphan.Delete(true);
        Other.Delete(true);
        Cleanup(PreviousLanguage);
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
