namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;
using System.TestLibraries.Utilities;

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
