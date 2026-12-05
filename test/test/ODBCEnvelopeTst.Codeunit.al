namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;
using System.Security.Encryption;
using System.TestLibraries.Utilities;
using System.Text;

/// <summary>Issue #24: Local SQL Agent 1.0.49 v2 sealed envelope against fixed vectors from the agent's RequestEnvelopeVerifier.Seal, and dbAlias validation.</summary>
codeunit 98144 "ODBC Envelope Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        KeyLbl: Label '0123456789abcdef0123456789abcdef', Locked = true;
        RequestIdLbl: Label '11111111-2222-3333-4444-555555555555', Locked = true;
        TimestampLbl: Label '2026-12-02T10:00:00Z', Locked = true;
        IvLbl: Label 'AAECAwQFBgcICQoLDA0ODw==', Locked = true;
        PlainLbl: Label '{"dbAlias":"localhost-master","query":"SELECT 1 AS Þing","queryFileId":"00000000-0000-0000-0000-000000000000"}', Locked = true;
        CipherLbl: Label 'IGJ8JeTtI/aVXUukjGaYqoh0KzZAx1sugZacNS5zdEcGpIP6/j5myzf/1/PuwqX0HoIIReAvIZ/cyd8zfYpGkD03rs0UgG466JwBtUPIDVZOWlMii+wlXA1NWNEay13+u71wl4mdvLSC9fMx0aZYoA==', Locked = true;
        SavedLanguage: Integer;
        MacLbl: Label 'We8NSNm/h+JIB0kMJYO8uZsFdlhOY9MlOjAQnzHP1m0=', Locked = true;

    /// <summary>Ciphertext and MAC match the agent's reference vector in English.</summary>
    [Test]
    procedure KnownVectorEnglish()
    begin
        VerifyVector(1033);
    end;

    /// <summary>Ciphertext and MAC match the agent's reference vector in Icelandic.</summary>
    [Test]
    procedure KnownVectorIcelandic()
    begin
        VerifyVector(1039);
    end;

    /// <summary>The envelope timestamp is the current UTC time whatever the user time zone is.</summary>
    [Test]
    procedure TimestampIsUtcNow()
    var
        Envelope: Codeunit "ODBC Envelope ori";
        Result: JsonObject;
        Stamp: DateTime;
    begin
        Envelope.Seal(KeyLbl, 'localhost-master', 'SELECT 1', Result);
        Assert.IsTrue(Result.GetText('timestamp').EndsWith('Z'), 'Z suffix');
        Evaluate(Stamp, Result.GetText('timestamp'), 9);
        Assert.IsTrue(Abs(CurrentDateTime() - Stamp) < 5000, 'Timestamp is UTC now within 5 s');
    end;

    /// <summary>A sealed envelope carries only the v2 fields and no plain alias, query or connection string.</summary>
    [Test]
    procedure SealedEnvelopeShape()
    var
        Envelope: Codeunit "ODBC Envelope ori";
        Result: JsonObject;
        Keys: List of [Text];
    begin
        Envelope.Seal(KeyLbl, 'localhost-master', 'SELECT 1', Result);
        Keys := Result.Keys();
        Assert.AreEqual(6, Keys.Count(), 'Only six top-level fields');
        Assert.AreEqual('v2', Result.GetText('v'), 'Version');
        Assert.IsFalse(Result.Contains('dbAlias') or Result.Contains('query') or Result.Contains('queryFileId') or Result.Contains('dbConnectionString'), 'No unsealed fields');
        Assert.AreEqual(20, StrLen(Result.GetText('timestamp')), 'UTC ISO-8601 timestamp');
        Assert.AreEqual(24, StrLen(Result.GetText('iv')), 'Base64 of 16 bytes');
    end;

    /// <summary>Every envelope has a fresh request ID and IV.</summary>
    [Test]
    procedure EnvelopesAreUnique()
    var
        Envelope: Codeunit "ODBC Envelope ori";
        First: JsonObject;
        Second: JsonObject;
    begin
        Envelope.Seal(KeyLbl, 'a', 'SELECT 1', First);
        Envelope.Seal(KeyLbl, 'a', 'SELECT 1', Second);
        Assert.AreNotEqual(First.GetText('requestId'), Second.GetText('requestId'), 'Request ID');
        Assert.AreNotEqual(First.GetText('iv'), Second.GetText('iv'), 'IV');
        Assert.AreNotEqual(First.GetText('mac'), Second.GetText('mac'), 'MAC');
    end;

    /// <summary>Key length validation accepts 16, 24 and 32 bytes only.</summary>
    [Test]
    procedure KeyValidation()
    var
        Envelope: Codeunit "ODBC Envelope ori";
    begin
        Assert.IsTrue(Envelope.IsValidKey('0123456789abcdef'), '16');
        Assert.IsTrue(Envelope.IsValidKey('0123456789abcdef01234567'), '24');
        Assert.IsTrue(Envelope.IsValidKey(KeyLbl), '32');
        Assert.IsFalse(Envelope.IsValidKey('short'), 'short');
        Assert.IsFalse(Envelope.IsValidKey(''), 'empty');
    end;

    /// <summary>A Database Alias source validates without connection string or AES vector (English).</summary>
    [Test]
    procedure AliasValidationEnglish()
    begin
        VerifyAlias(1033);
    end;

    /// <summary>A Database Alias source validates without connection string or AES vector (Icelandic).</summary>
    [Test]
    procedure AliasValidationIcelandic()
    begin
        VerifyAlias(1039);
    end;

    /// <summary>A Database Alias source without an AES key is refused.</summary>
    [Test]
    procedure AliasWithoutKeyRefused()
    var
        Relay: Record "ODBC Relay Connection ori";
        Source: Record "ODBC Source ori";
        Validation: Codeunit "ODBC Setup Validation ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Secret: SecretText;
        SecretValue: Text;
    begin
        Relay.Code := 'XODBCENV';
        Relay."Relay Namespace" := 'unit.invalid';
        Relay."Hybrid Connection Name" := 'mock';
        Relay."SAS Key Name" := 'mock';
        Relay.Insert(true);
        SecretValue := KeyLbl;
        Secret := SecretValue;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Secret);
        Source.Code := 'XODBCENV';
        Source."Relay Connection Code" := Relay.Code;
        Source."Database Alias" := 'localhost-master';
        Source.Insert(true);
        asserterror Validation.ValidateSetup(Source.Code);
        Assert.ExpectedError('XODBCENV');
    end;

    /// <summary>The MAC framing encodes the full four-byte ciphertext length across 64 KiB.</summary>
    [Test]
    procedure MacLengthBoundary()
    begin
        // [SCENARIO] Independent AES/HMAC vectors cover below, at and above a 65536-byte field.
        VerifyLongVector(65519, 'iGoWELl+VAuExZhsz8S2/SEU2nZEcWk61Xj2GRVGFPY=');
        VerifyLongVector(65520, 'nGm+v7Ih4Qb0IZ3vY6pqZmseQjg6IIv+mIR/nRJgPqE=');
        VerifyLongVector(65536, 'DpGKnVaVEbcAQqT0ITyHS3xe2tQVBIeiK5jJctb68+I=');
    end;

    /// <summary>Issue #28 AC01: Alias Query with two parameters: the decrypted payload holds operation, query, rowCap, timeoutSeconds and the parameters in order. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC01_SealedQueryPayload()
    begin
        Verify_AC01_SealedQueryPayload(1033);
        Verify_AC01_SealedQueryPayload(1039);
    end;

    local procedure Verify_AC01_SealedQueryPayload(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        Parameters.Add(7);
        Parameters.Add('Þing');
        Payload := SealedPayload(LanguageId, 'Query', 'SELECT Name FROM demo WHERE Id = ? AND Note = ?', Parameters, NoBlob, Body, Method);
        Assert.AreEqual('localhost-master', Payload.GetText('dbAlias'), 'dbAlias');
        Assert.AreEqual('Query', Payload.GetText('operation'), 'operation');
        Assert.AreEqual('SELECT Name FROM demo WHERE Id = ? AND Note = ?', Payload.GetText('query'), 'query');
        Assert.AreEqual(5, Payload.GetInteger('rowCap'), 'rowCap');
        Assert.AreEqual(23, Payload.GetInteger('timeoutSeconds'), 'timeoutSeconds');
        Assert.AreEqual(2, Payload.GetArray('parameters').Count(), 'Two parameters');
        Payload.GetArray('parameters').Get(0, Token);
        Assert.AreEqual(7, Token.AsValue().AsInteger(), 'First parameter');
        Payload.GetArray('parameters').Get(1, Token);
        Assert.AreEqual('Þing', Token.AsValue().AsText(), 'Second parameter');
        RestoreLanguage();
    end;

    /// <summary>Issue #28 AC02: Alias GetSchema with a filter: the decrypted payload holds objectFilter. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC02_SealedObjectFilter()
    begin
        Verify_AC02_SealedObjectFilter(1033);
        Verify_AC02_SealedObjectFilter(1039);
    end;

    local procedure Verify_AC02_SealedObjectFilter(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        Payload := SealedPayload(LanguageId, 'GetSchema', 'dem%', Parameters, NoBlob, Body, Method);
        Assert.AreEqual('dem%', Payload.GetText('objectFilter'), 'objectFilter');
        Assert.AreEqual('GetSchema', Payload.GetText('operation'), 'operation');
        RestoreLanguage();
    end;

    /// <summary>Issue #28 AC03: Alias Query with blobDecoding: the decrypted payload holds blobDecoding. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC03_SealedBlobDecoding()
    begin
        Verify_AC03_SealedBlobDecoding(1033);
        Verify_AC03_SealedBlobDecoding(1039);
    end;

    local procedure Verify_AC03_SealedBlobDecoding(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        BlobDecoding.Add('mode', 'listed');
        BlobDecoding.Add('codePage', 850);
        Payload := SealedPayload(LanguageId, 'Query', 'SELECT Note FROM demo', Parameters, BlobDecoding, Body, Method);
        Assert.AreEqual('listed', Payload.GetObject('blobDecoding').GetText('mode'), 'blobDecoding mode');
        Assert.AreEqual(850, Payload.GetObject('blobDecoding').GetInteger('codePage'), 'blobDecoding codePage');
        RestoreLanguage();
    end;

    /// <summary>Issue #28 AC04: Alias Body top-level keys are exactly v, requestId, timestamp, iv, sealed and mac. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC04_EnvelopeOnly()
    begin
        Verify_AC04_EnvelopeOnly(1033);
        Verify_AC04_EnvelopeOnly(1039);
    end;

    local procedure Verify_AC04_EnvelopeOnly(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        SealedPayload(LanguageId, 'Query', 'SELECT 1 AS Ok', Parameters, NoBlob, Body, Method);
        Envelope.ReadFrom(Body);
        Assert.AreEqual('v|requestId|timestamp|iv|sealed|mac|', KeyList(Envelope), 'Envelope keys');
        RestoreLanguage();
    end;

    /// <summary>Issue #28 AC05: Alias Query: sealed readOnly is true. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC05_QueryReadOnlyTrue()
    begin
        Verify_AC05_QueryReadOnlyTrue(1033);
        Verify_AC05_QueryReadOnlyTrue(1039);
    end;

    local procedure Verify_AC05_QueryReadOnlyTrue(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        Payload := SealedPayload(LanguageId, 'Query', 'SELECT 1 AS Ok', Parameters, NoBlob, Body, Method);
        Assert.IsTrue(Payload.GetBoolean('readOnly'), 'Query readOnly');
        RestoreLanguage();
    end;

    /// <summary>Issue #28 AC06: Alias GetSchema: sealed readOnly is true. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC06_SchemaReadOnlyTrue()
    begin
        Verify_AC06_SchemaReadOnlyTrue(1033);
        Verify_AC06_SchemaReadOnlyTrue(1039);
    end;

    local procedure Verify_AC06_SchemaReadOnlyTrue(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        Payload := SealedPayload(LanguageId, 'GetSchema', '', Parameters, NoBlob, Body, Method);
        Assert.IsTrue(Payload.GetBoolean('readOnly'), 'GetSchema readOnly');
        RestoreLanguage();
    end;

    /// <summary>Issue #28 AC07: Alias TestConnection: sealed readOnly is true. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC07_TestConnReadOnlyTrue()
    begin
        Verify_AC07_TestConnReadOnlyTrue(1033);
        Verify_AC07_TestConnReadOnlyTrue(1039);
    end;

    local procedure Verify_AC07_TestConnReadOnlyTrue(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        Payload := SealedPayload(LanguageId, 'TestConnection', '', Parameters, NoBlob, Body, Method);
        Assert.IsTrue(Payload.GetBoolean('readOnly'), 'TestConnection readOnly');
        RestoreLanguage();
    end;

    /// <summary>Issue #28 AC08: Alias Execute on a source that is not Read Only: sealed readOnly is false. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC08_ExecuteReadOnlyFalse()
    begin
        Verify_AC08_ExecuteReadOnlyFalse(1033);
        Verify_AC08_ExecuteReadOnlyFalse(1039);
    end;

    local procedure Verify_AC08_ExecuteReadOnlyFalse(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        Payload := SealedPayload(LanguageId, 'Execute', 'UPDATE demo SET Id = 1', Parameters, NoBlob, Body, Method);
        Assert.IsFalse(Payload.GetBoolean('readOnly'), 'Execute readOnly');
        Assert.AreEqual('Execute', Payload.GetText('operation'), 'operation');
        RestoreLanguage();
    end;

    /// <summary>Issue #28 AC09: BuildRequest for Execute returns PUT. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC09_ExecutePut()
    begin
        Verify_AC09_ExecutePut(1033);
        Verify_AC09_ExecutePut(1039);
    end;

    local procedure Verify_AC09_ExecutePut(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        SealedPayload(LanguageId, 'Execute', 'UPDATE demo SET Id = 1', Parameters, NoBlob, Body, Method);
        Assert.AreEqual('PUT', Method, 'Execute method');
        RestoreLanguage();
    end;

    /// <summary>Issue #28 AC10: BuildRequest for Query returns GET. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC10_QueryGet()
    begin
        Verify_AC10_QueryGet(1033);
        Verify_AC10_QueryGet(1039);
    end;

    local procedure Verify_AC10_QueryGet(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        SealedPayload(LanguageId, 'Query', 'SELECT 1 AS Ok', Parameters, NoBlob, Body, Method);
        Assert.AreEqual('GET', Method, 'Query method');
        RestoreLanguage();
    end;

    /// <summary>Issue #28 AC11: BuildRequest for GetSchema returns GET. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC11_SchemaGet()
    begin
        Verify_AC11_SchemaGet(1033);
        Verify_AC11_SchemaGet(1039);
    end;

    local procedure Verify_AC11_SchemaGet(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        SealedPayload(LanguageId, 'GetSchema', '', Parameters, NoBlob, Body, Method);
        Assert.AreEqual('GET', Method, 'GetSchema method');
        RestoreLanguage();
    end;

    /// <summary>Issue #28 AC12: BuildRequest for TestConnection returns GET. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC12_TestConnGet()
    begin
        Verify_AC12_TestConnGet(1033);
        Verify_AC12_TestConnGet(1039);
    end;

    local procedure Verify_AC12_TestConnGet(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        SealedPayload(LanguageId, 'TestConnection', '', Parameters, NoBlob, Body, Method);
        Assert.AreEqual('GET', Method, 'TestConnection method');
        RestoreLanguage();
    end;

    /// <summary>Issue #28 AC13: A source without an alias: Body has top-level operation and readOnly and no sealed envelope. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC13_LegacyBody()
    begin
        Verify_AC13_LegacyBody(1033);
        Verify_AC13_LegacyBody(1039);
    end;

    local procedure Verify_AC13_LegacyBody(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        LegacyBody(LanguageId, Body, Method);
        Envelope.ReadFrom(Body);
        Assert.AreEqual('Query', Envelope.GetText('operation'), 'Top-level operation');
        Assert.IsTrue(Envelope.GetBoolean('readOnly'), 'Top-level readOnly');
        Assert.IsFalse(Envelope.Contains('sealed') or Envelope.Contains('mac') or Envelope.Contains('v'), 'No sealed envelope');
        Assert.IsFalse(Envelope.Contains('dbConnectionString'), 'Plain body has no connection string');
        Assert.AreEqual('GET', Method, 'Legacy query method');
        RestoreLanguage();
    end;

    /// <summary>Issue #28 AC18: Alias TestConnection: the decrypted payload query is empty. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC18_NoIdentitySql()
    begin
        Verify_AC18_NoIdentitySql(1033);
        Verify_AC18_NoIdentitySql(1039);
    end;

    local procedure Verify_AC18_NoIdentitySql(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Token: JsonToken;
        Body: Text;
        Method: Text;
    begin
        Payload := SealedPayload(LanguageId, 'TestConnection', '', Parameters, NoBlob, Body, Method);
        Assert.AreEqual('', Payload.GetText('query'), 'No identity SQL');
        Assert.AreEqual('TestConnection', Payload.GetText('operation'), 'operation');
        RestoreLanguage();
    end;

    local procedure SealedPayload(LanguageId: Integer; Operation: Text; Statement: Text; Parameters: JsonArray; BlobDecoding: JsonObject; var Body: Text; var Method: Text) Payload: JsonObject
    var
        Source: Record "ODBC Source ori";
        Transport: Codeunit "ODBC Relay Transport ori";
        Envelope: Codeunit "ODBC Envelope ori";
        Cipher: Codeunit "Rijndael Cryptography";
        Base64: Codeunit "Base64 Convert";
        Request: JsonObject;
        Sealed: JsonObject;
        NoConnection: SecretText;
        SecretBody: SecretText;
        KeyBase64: SecretText;
        Plain: Text;
        CipherText: Text;
        Mac: Text;
    begin
        // The body is built by the same BuildRequest that TrySend sends; the test decrypts it with the agent key.
        PrepareSource(LanguageId, 'localhost-master', Source);
        Request := ClientRequest(Operation, Statement, Parameters, BlobDecoding);
        Transport.BuildRequest(Source, Operation, Request, NoConnection, Body, SecretBody, Method);
        Sealed.ReadFrom(Body);
        KeyBase64 := Base64.ToBase64(KeyLbl);
        Cipher.InitRijndaelProvider();
        Cipher.SetBlockSize(128);
        Cipher.SetCipherMode('CBC');
        Cipher.SetPaddingMode('PKCS7');
        Cipher.SetEncryptionData(KeyBase64, Sealed.GetText('iv'));
        Plain := Cipher.Decrypt(Sealed.GetText('sealed'));
        Envelope.SealWith(KeyLbl, Sealed.GetText('requestId'), Sealed.GetText('timestamp'), Sealed.GetText('iv'), Plain, CipherText, Mac);
        Assert.AreEqual(Sealed.GetText('sealed'), CipherText, 'Ciphertext re-seals identically');
        Assert.AreEqual(Sealed.GetText('mac'), Mac, 'MAC matches the decrypted payload');
        Assert.IsTrue(Payload.ReadFrom(Plain), 'Sealed payload is JSON');
    end;

    local procedure LegacyBody(LanguageId: Integer; var Body: Text; var Method: Text)
    var
        Source: Record "ODBC Source ori";
        Transport: Codeunit "ODBC Relay Transport ori";
        Parameters: JsonArray;
        NoBlob: JsonObject;
        Connection: SecretText;
        SecretBody: SecretText;
        ConnectionText: Text;
    begin
        PrepareSource(LanguageId, '', Source);
        ConnectionText := 'unit-only-ciphertext';
        Connection := ConnectionText;
        Transport.BuildRequest(Source, 'Query', ClientRequest('Query', 'SELECT 1 AS Ok', Parameters, NoBlob), Connection, Body, SecretBody, Method);
    end;

    local procedure ClientRequest(Operation: Text; Statement: Text; Parameters: JsonArray; BlobDecoding: JsonObject) Request: JsonObject
    begin
        // Same shape as ODBC Client TryCall builds.
        Request.Add('query', '');
        if Operation = 'GetSchema' then
            Request.Add('objectFilter', Statement)
        else
            Request.Replace('query', Statement);
        Request.Add('parameters', Parameters);
        if BlobDecoding.Keys().Count() > 0 then
            Request.Add('blobDecoding', BlobDecoding);
        Request.Add('readOnly', Operation <> 'Execute');
        Request.Add('rowCap', 5);
        Request.Add('timeoutSeconds', 23);
    end;

    local procedure PrepareSource(LanguageId: Integer; Alias: Text; var Source: Record "ODBC Source ori")
    var
        Relay: Record "ODBC Relay Connection ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
    begin
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        if Source.Get('XODBC28') then
            Source.Delete(true);
        if Relay.Get('XODBC28') then
            Relay.Delete(true);
        Relay.Code := 'XODBC28';
        Relay."Relay Namespace" := 'unit.servicebus.windows.net';
        Relay."Hybrid Connection Name" := 'mock';
        Relay."SAS Key Name" := 'mock';
        Relay.Insert(true);
        Source.Init();
        Source.Code := 'XODBC28';
        Source."Relay Connection Code" := Relay.Code;
        Source."Database Alias" := CopyStr(Alias, 1, MaxStrLen(Source."Database Alias"));
        Source."Read Only" := false;
        Source."Row Cap" := 5;
        Source."Timeout (s)" := 23;
        Source.Insert(true);
        if Alias <> '' then
            SecretMgt.SetEnvelopeKey(Source.SystemId, KeyLbl);
    end;

    local procedure RestoreLanguage()
    begin
        if SavedLanguage <> 0 then
            GlobalLanguage(SavedLanguage);
    end;

    local procedure KeyList(Value: JsonObject) Result: Text
    var
        Name: Text;
    begin
        foreach Name in Value.Keys() do
            Result += Name + '|';
    end;

    local procedure VerifyLongVector(PlainLength: Integer; ExpectedMac: Text)
    var
        Envelope: Codeunit "ODBC Envelope ori";
        CipherText: Text;
        Mac: Text;
    begin
        // [GIVEN] A fixed test key, IV, timestamp and an ASCII payload at the boundary.
        // [WHEN] The payload is sealed with the v2 wire format.
        Envelope.SealWith(KeyLbl, RequestIdLbl, TimestampLbl, IvLbl, PadStr('', PlainLength, 'x'), CipherText, Mac);
        // [THEN] The MAC agrees with an independent four-byte big-endian reference.
        Assert.AreEqual(ExpectedMac, Mac, 'MAC at plain length ' + Format(PlainLength, 0, 9));
    end;

    local procedure VerifyAlias(LanguageId: Integer)
    var
        Relay: Record "ODBC Relay Connection ori";
        Source: Record "ODBC Source ori";
        Validation: Codeunit "ODBC Setup Validation ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Secret: SecretText;
        SecretValue: Text;
        OriginalLanguage: Integer;
    begin
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Relay.Code := 'XODBCENV';
        Relay."Relay Namespace" := 'unit.invalid';
        Relay."Hybrid Connection Name" := 'mock';
        Relay."SAS Key Name" := 'mock';
        Relay.Insert(true);
        SecretValue := KeyLbl;
        Secret := SecretValue;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Secret);
        Source.Code := 'XODBCENV';
        Source."Relay Connection Code" := Relay.Code;
        Source."Database Alias" := 'localhost-master';
        Source.Insert(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, KeyLbl);
        Validation.ValidateSetup(Source.Code);
        SecretMgt.SetEnvelopeKey(Source.SystemId, 'short');
        asserterror Validation.ValidateSetup(Source.Code);
        Assert.ExpectedError('16, 24');
        GlobalLanguage(OriginalLanguage);
    end;

    local procedure VerifyVector(LanguageId: Integer)
    var
        Envelope: Codeunit "ODBC Envelope ori";
        CipherText: Text;
        Mac: Text;
        OriginalLanguage: Integer;
    begin
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Envelope.SealWith(KeyLbl, RequestIdLbl, TimestampLbl, IvLbl, PlainLbl, CipherText, Mac);
        GlobalLanguage(OriginalLanguage);
        Assert.AreEqual(CipherLbl, CipherText, 'Ciphertext');
        Assert.AreEqual(MacLbl, Mac, 'MAC');
    end;
}
