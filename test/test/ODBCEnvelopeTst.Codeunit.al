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
        CallerConnectionLbl: Label 'Driver={Mock};Server=example.invalid;Password=x-unit-only;', Locked = true;
        SpecialConnectionLbl: Label 'Server=example.invalid\SQL2016;Database="Þing ehf";Password=x-unit-only\"q;', Locked = true;
        RequestIdLbl: Label '11111111-2222-3333-4444-555555555555', Locked = true;
        TimestampLbl: Label '2026-12-02T10:00:00Z', Locked = true;
        IvLbl: Label 'AAECAwQFBgcICQoLDA0ODw==', Locked = true;
        PlainLbl: Label '{"dbAlias":"localhost-master","query":"SELECT 1 AS Þing","queryFileId":"00000000-0000-0000-0000-000000000000"}', Locked = true;
        CipherLbl: Label 'IGJ8JeTtI/aVXUukjGaYqoh0KzZAx1sugZacNS5zdEcGpIP6/j5myzf/1/PuwqX0HoIIReAvIZ/cyd8zfYpGkD03rs0UgG466JwBtUPIDVZOWlMii+wlXA1NWNEay13+u71wl4mdvLSC9fMx0aZYoA==', Locked = true;
        SavedLanguage: Integer;
        SpecialConnection: Boolean;
        ConnectionOverride: Text;
        LegacySecretConnection: Boolean;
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

    /// <summary>A Database Alias source validates without connection string (English).</summary>
    [Test]
    procedure AliasValidationEnglish()
    begin
        VerifyAlias(1033);
    end;

    /// <summary>A Database Alias source validates without connection string (Icelandic).</summary>
    [Test]
    procedure AliasValidationIcelandic()
    begin
        VerifyAlias(1039);
    end;

    /// <summary>A Database Alias source without an agent encryption key is refused.</summary>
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
        Payload: JsonObject;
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
        Payload: JsonObject;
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
        BlobDecoding: JsonObject;
        Payload: JsonObject;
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
        Envelope: JsonObject;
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
        Payload: JsonObject;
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
        Payload: JsonObject;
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
        Payload: JsonObject;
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
        Payload: JsonObject;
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
        Body: Text;
        Method: Text;
    begin
        SealedPayload(LanguageId, 'TestConnection', '', Parameters, NoBlob, Body, Method);
        Assert.AreEqual('GET', Method, 'TestConnection method');
        RestoreLanguage();
    end;

    /// <summary>Issue #37 AC1/AC3: A source without an alias seals its connection string as connectionString inside the v2 payload. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_37_AC01_CallerStringSealed()
    begin
        Verify_37_CallerStringSealed(1033);
        Verify_37_CallerStringSealed(1039);
    end;

    local procedure Verify_37_CallerStringSealed(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        Payload: JsonObject;
        Envelope: JsonObject;
        Body: Text;
        Method: Text;
    begin
        // [GIVEN] A source with a caller connection string and no alias
        // [WHEN] The relay body is built for a query
        Parameters.Add(7);
        Payload := CallerPayload(LanguageId, 'Query', 'SELECT 1 AS Ok', Parameters, NoBlob, false, Body, Method);
        // [THEN] Only the v2 envelope is on the wire, and the sealed payload carries the connection string and every operation field
        Envelope.ReadFrom(Body);
        Assert.AreEqual('v|requestId|timestamp|iv|sealed|mac|', KeyList(Envelope), 'Envelope keys');
        Assert.IsFalse(Body.Contains('dbConnectionString') or Body.Contains('connectionString') or Body.Contains('responseViaBlob'), 'Nothing outside the seal');
        Assert.IsFalse(Body.Contains('example.invalid') or Body.Contains('x-unit-only'), 'Connection string never in the plain body');
        Assert.IsTrue(Payload.GetText('connectionString') = CallerConnectionLbl, 'Sealed connectionString is the stored connection string');
        Assert.IsFalse(Payload.Contains('dbAlias'), 'No dbAlias for a connection-string source');
        Assert.IsFalse(Payload.Contains('dbConnectionString'), 'No legacy field inside the seal');
        Assert.AreEqual('Query', Payload.GetText('operation'), 'operation');
        Assert.AreEqual('SELECT 1 AS Ok', Payload.GetText('query'), 'query');
        Assert.IsTrue(Payload.GetBoolean('readOnly'), 'readOnly');
        Assert.AreEqual(5, Payload.GetInteger('rowCap'), 'rowCap');
        Assert.AreEqual(23, Payload.GetInteger('timeoutSeconds'), 'timeoutSeconds');
        Assert.AreEqual(1, Payload.GetArray('parameters').Count(), 'parameters');
        Assert.IsFalse(Payload.Contains('responseViaBlob'), 'No responseViaBlob without a blob container');
        Assert.AreEqual('GET', Method, 'Query method');
        RestoreLanguage();
    end;

    /// <summary>Issue #37 AC1: An Execute on a connection-string source is a sealed PUT with readOnly=false. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_37_AC01_CallerStringExecutePut()
    begin
        Verify_37_CallerStringExecutePut(1033);
        Verify_37_CallerStringExecutePut(1039);
    end;

    local procedure Verify_37_CallerStringExecutePut(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        Payload: JsonObject;
        Body: Text;
        Method: Text;
    begin
        Payload := CallerPayload(LanguageId, 'Execute', 'UPDATE demo SET id = 1', Parameters, NoBlob, false, Body, Method);
        Assert.AreEqual('PUT', Method, 'Execute method');
        Assert.IsFalse(Payload.GetBoolean('readOnly'), 'readOnly false for Execute');
        Assert.AreEqual('Execute', Payload.GetText('operation'), 'operation');
        RestoreLanguage();
    end;

    /// <summary>Issue #37 AC1: With a blob container, responseViaBlob travels inside the seal, never at the top level. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_37_AC01_ResponseViaBlobSealed()
    begin
        Verify_37_ResponseViaBlobSealed(1033);
        Verify_37_ResponseViaBlobSealed(1039);
    end;

    local procedure Verify_37_ResponseViaBlobSealed(LanguageId: Integer)
    var
        Parameters: JsonArray;
        BlobDecoding: JsonObject;
        Payload: JsonObject;
        Body: Text;
        Method: Text;
    begin
        BlobDecoding.Add('mode', 'auto');
        Payload := CallerPayload(LanguageId, 'GetSchema', 'dem%', Parameters, BlobDecoding, true, Body, Method);
        Assert.IsTrue(Payload.GetBoolean('responseViaBlob'), 'responseViaBlob sealed');
        Assert.AreEqual('dem%', Payload.GetText('objectFilter'), 'objectFilter sealed');
        Assert.AreEqual('auto', Payload.GetObject('blobDecoding').GetText('mode'), 'blobDecoding sealed');
        Assert.IsFalse(Body.Contains('responseViaBlob') or Body.Contains('objectFilter'), 'Nothing outside the seal');
        RestoreLanguage();
    end;

    /// <summary>Issue #37 AC2: An alias source still seals only dbAlias, even when a connection string is also stored. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_37_AC02_AliasUnchanged()
    begin
        Verify_37_AliasUnchanged(1033);
        Verify_37_AliasUnchanged(1039);
    end;

    local procedure Verify_37_AliasUnchanged(LanguageId: Integer)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        Payload: JsonObject;
        Body: Text;
        Method: Text;
    begin
        Payload := SealedPayload(LanguageId, 'Query', 'SELECT 1 AS Ok', Parameters, NoBlob, Body, Method);
        Assert.AreEqual('localhost-master', Payload.GetText('dbAlias'), 'dbAlias');
        Assert.IsFalse(Payload.Contains('connectionString') or Payload.Contains('responseViaBlob'), 'Alias payload has no connection string');
        Assert.IsFalse(Body.Contains('example.invalid'), 'No connection string on the wire');
        RestoreLanguage();
    end;

    /// <summary>Issue #37 edge: quotes, backslashes and non-ASCII in a connection string are JSON-escaped inside the seal and decrypt unchanged.</summary>
    [Test]
    procedure Scenario_37_EscapedConnectionString()
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        Payload: JsonObject;
        Body: Text;
        Method: Text;
    begin
        SpecialConnection := true;
        Payload := CallerPayload(1033, 'TestConnection', '', Parameters, NoBlob, false, Body, Method);
        SpecialConnection := false;
        Assert.IsTrue(Payload.GetText('connectionString') = SpecialConnectionLbl, 'Escaped connection string round-trips');
        Assert.AreEqual('', Payload.GetText('query'), 'No identity SQL');
        RestoreLanguage();
    end;

    /// <summary>Issue #37 invalid input: a connection string stored as SecretText before #37 cannot be sealed; the error asks to set it again and shows no secret. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_37_LegacyStoredConnectionRefused()
    begin
        Verify_37_LegacyStoredConnectionRefused(1033, 'Set the connection string');
        Verify_37_LegacyStoredConnectionRefused(1039, 'Settu tengistreng');
    end;

    local procedure Verify_37_LegacyStoredConnectionRefused(LanguageId: Integer; Expected: Text)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        Body: Text;
        Method: Text;
    begin
        LegacySecretConnection := true;
        asserterror CallerPayload(LanguageId, 'Query', 'SELECT 1 AS Ok', Parameters, NoBlob, false, Body, Method);
        LegacySecretConnection := false;
        RestoreLanguage();
        Assert.ExpectedError(Expected);
        Assert.IsFalse(GetLastErrorText().Contains('example.invalid') or GetLastErrorText().Contains('x-unit-only'), 'No connection string in the error');
        Assert.AreEqual('', Body, 'Nothing built');
    end;

    /// <summary>Issue #53: an ODBC connection string (Driver, DSN or FileDSN keyword) seals provider Odbc for every operation, so the agent does not read it as SqlClient. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_53_OdbcStringSealsProvider()
    begin
        VerifyProvider(1033, 'Driver={PostgreSQL Unicode(x64)};Server=example.invalid;Database=unit;Uid=unit;Pwd=x-unit-only;', 'Odbc');
        VerifyProvider(1039, 'Driver={PostgreSQL Unicode(x64)};Server=example.invalid;Database=unit;Uid=unit;Pwd=x-unit-only;', 'Odbc');
        VerifyProvider(1033, 'DSN=Unit', 'Odbc');
        VerifyProvider(1033, 'Pwd={x;y}}z};fileDsn = C:\unit.dsn', 'Odbc');
        VerifyProvider(1033, ' ;Server=example.invalid; dRiVeR ={Mock}', 'Odbc');
    end;

    /// <summary>Issue #53: a SqlClient connection string seals no provider, also when a quoted or braced value or a longer keyword contains an ODBC keyword. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_53_SqlClientStringUnchanged()
    begin
        VerifyProvider(1033, 'Server=localhost;Database=unit;Integrated Security=True;TrustServerCertificate=True;', '');
        VerifyProvider(1039, 'Server=localhost;Database=unit;Integrated Security=True;TrustServerCertificate=True;', '');
        VerifyProvider(1033, 'Server=localhost;Password="x;Driver=y"";DSN=z";User ID=unit', '');
        VerifyProvider(1033, 'Server=localhost;Password=''x;DSN=y'';User ID=unit', '');
        VerifyProvider(1033, 'Server=localhost;Application Name=Driver;My Driver=x;', '');
        VerifyProvider(1033, 'Server=localhost;Password="x;Driver=y', '');
        VerifyProvider(1033, 'Driver', '');
    end;

    local procedure VerifyProvider(LanguageId: Integer; ConnectionText: Text; Expected: Text)
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        Payload: JsonObject;
        Operation: Text;
        Body: Text;
        Method: Text;
    begin
        foreach Operation in 'Query,Execute,GetSchema,TestConnection'.Split(',') do begin
            ConnectionOverride := ConnectionText;
            Payload := CallerPayload(LanguageId, Operation, 'SELECT 1 AS Ok', Parameters, NoBlob, false, Body, Method);
            Clear(ConnectionOverride);
            RestoreLanguage();
            Assert.IsTrue(Payload.GetText('connectionString') = ConnectionText, 'The connection string is sealed unchanged');
            Assert.AreEqual(Expected <> '', Payload.Contains('provider'), Operation + ' provider presence');
            if Expected <> '' then
                Assert.AreEqual(Expected, Payload.GetText('provider'), Operation + ' provider');
            Assert.IsFalse(Body.Contains('provider'), 'No provider outside the seal');
        end;
    end;

    /// <summary>Issue #53: an alias source never seals a provider; the agent's alias configuration decides it.</summary>
    [Test]
    procedure Scenario_53_AliasSealsNoProvider()
    var
        Parameters: JsonArray;
        NoBlob: JsonObject;
        Payload: JsonObject;
        Body: Text;
        Method: Text;
    begin
        Payload := SealedPayload(1033, 'Query', 'SELECT 1 AS Ok', Parameters, NoBlob, Body, Method);
        RestoreLanguage();
        Assert.IsFalse(Payload.Contains('provider'), 'No provider for an alias');
    end;

    /// <summary>Issue #53: the agent's read-only refusal (HTTP 400) has its own error in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_53_AgentReadOnlyRefusal()
    begin
        VerifyErrorReply(1033, 400, 'Statement refused: Only read-only queries are supported.', 'The Local SQL Agent refused the statement: a read-only request accepts queries only.');
        VerifyErrorReply(1039, 400, 'Statement refused: Only read-only queries are supported.', 'Local SQL Agent hafnaði setningunni: beiðni sem er eingöngu til lestrar tekur aðeins við fyrirspurnum.');
    end;

    /// <summary>Issue #53: every other error reply keeps the generic relay error and never shows the body. Runs in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_53_OtherErrorReplyGeneric()
    begin
        VerifyErrorReply(1033, 400, 'The connectionString is invalid. x-unit-only', 'The ODBC relay request failed. Check the relay, agent and timeout settings.');
        VerifyErrorReply(1039, 400, 'permission denied for table x-unit-only', 'ODBC relay-beiðni mistókst. Athugaðu relay, miðlara og tímamörk.');
        VerifyErrorReply(1033, 500, 'Statement refused: Only read-only queries are supported.', 'The ODBC relay request failed. Check the relay, agent and timeout settings.');
        VerifyErrorReply(1033, 400, '', 'The ODBC relay request failed. Check the relay, agent and timeout settings.');
    end;

    local procedure VerifyErrorReply(LanguageId: Integer; StatusCode: Integer; ReplyBody: Text; Expected: Text)
    var
        Source: Record "ODBC Source ori";
        FailureStage: Codeunit "ODBC Failure Stage ori";
        Transport: Codeunit "ODBC Relay Transport ori";
    begin
        PrepareSource(LanguageId, '', Source);
        asserterror Transport.ProcessErrorReply(Source, StatusCode, ReplyBody);
        RestoreLanguage();
        Assert.AreEqual(Expected, GetLastErrorText(), 'Error text');
        Assert.AreEqual('relayStatus', FailureStage.Stage(), 'Failure stage is unchanged');
        Assert.AreEqual(StatusCode, FailureStage.HttpStatus(), 'HTTP status is unchanged');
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
        Payload: JsonObject;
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
        Request: JsonObject;
        SecretBody: SecretText;
    begin
        // The body is built by the same BuildRequest that TrySend sends; the test decrypts it with the agent key.
        PrepareSource(LanguageId, 'localhost-master', Source);
        Request := ClientRequest(Operation, Statement, Parameters, BlobDecoding);
        Transport.BuildRequest(Source, Operation, Request, Body, SecretBody, Method);
        Payload := OpenSealed(Body);
    end;

    local procedure CallerPayload(LanguageId: Integer; Operation: Text; Statement: Text; Parameters: JsonArray; BlobDecoding: JsonObject; WithBlob: Boolean; var Body: Text; var Method: Text) Payload: JsonObject
    var
        Source: Record "ODBC Source ori";
        Transport: Codeunit "ODBC Relay Transport ori";
        Request: JsonObject;
        SecretBody: SecretText;
    begin
        // A connection-string source (#37): no alias. BuildRequest seals the stored connection string.
        PrepareSource(LanguageId, '', Source);
        if WithBlob then begin
            Source."Blob Container Code" := 'XODBC28';
            Source.Modify();
        end;
        Request := ClientRequest(Operation, Statement, Parameters, BlobDecoding);
        Transport.BuildRequest(Source, Operation, Request, Body, SecretBody, Method);
        Payload := OpenSealed(Body);
    end;

    local procedure OpenSealed(Body: Text) Payload: JsonObject
    var
        Envelope: Codeunit "ODBC Envelope ori";
        Cipher: Codeunit "Rijndael Cryptography";
        Base64: Codeunit "Base64 Convert";
        Sealed: JsonObject;
        KeyBase64: SecretText;
        Plain: Text;
        CipherText: Text;
        Mac: Text;
    begin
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
        Connection: SecretText;
        ConnectionText: Text;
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
        SecretMgt.SetEnvelopeKey(Source.SystemId, KeyLbl);
        if SpecialConnection then
            ConnectionText := SpecialConnectionLbl
        else
            ConnectionText := CallerConnectionLbl;
        if ConnectionOverride <> '' then
            ConnectionText := ConnectionOverride;
        if LegacySecretConnection then begin
            Connection := ConnectionText;
            SecretMgt.SetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, Connection);
        end else
            SecretMgt.SetConnectionText(Source.SystemId, ConnectionText);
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
