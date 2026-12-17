namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Tests the ODBC setup: defaults, secret handling in IsolatedStorage, ValidateSetup and the permission sets.
/// No test calls a network or needs credentials; the secret values below are fake test strings.
/// </summary>
codeunit 98102 "ODBC Setup Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        FakeSecret: SecretText;
        RelayCodeTok: Label 'TSTRELAY', Locked = true;
        BlobCodeTok: Label 'TSTBLOB', Locked = true;
        SourceCodeTok: Label 'TSTSRC', Locked = true;
        FakeSecretTok: Label 'fake-test-secret-value-1', Locked = true;
        FakeSecretText: Text;

    /// <summary>Defaults of a new source in English.</summary>
    [Test]
    procedure Scenario_AC01_SourceDefaults_English()
    begin
        VerifySourceDefaults(1033);
    end;

    /// <summary>Defaults of a new source in Icelandic.</summary>
    [Test]
    procedure Scenario_AC01_SourceDefaults_Icelandic()
    begin
        VerifySourceDefaults(1039);
    end;

    /// <summary>All fields of the three setup tables can be created and read back.</summary>
    [Test]
    procedure Scenario_AC01_AllFieldsCanBeSet()
    var
        RelayConnection: Record "ODBC Relay Connection ori";
        BlobContainer: Record "ODBC Blob Container ori";
        ODBCSource: Record "ODBC Source ori";
    begin
        // [GIVEN] Clean setup
        Initialize();

        // [WHEN] An admin creates a relay connection, a blob container and a source with all fields
        CreateRelay(RelayConnection);
        CreateBlob(BlobContainer);
        CreateSource(ODBCSource);

        // [THEN] The values are stored
        RelayConnection.Get(RelayCodeTok);
        Assert.AreEqual('ns.servicebus.windows.net', RelayConnection."Relay Namespace", 'Relay namespace');
        Assert.AreEqual('hc1', RelayConnection."Hybrid Connection Name", 'Hybrid connection name');
        Assert.AreEqual('RootKey', RelayConnection."SAS Key Name", 'SAS key name');
        BlobContainer.Get(BlobCodeTok);
        Assert.AreEqual('acct1', BlobContainer."Storage Account", 'Storage account');
        Assert.AreEqual('cont1', BlobContainer."Container Name", 'Container');
        Assert.AreEqual(Enum::"ODBC Blob Auth Type ori"::AccountKey, BlobContainer."Auth Type", 'Auth type');
        ODBCSource.Get(SourceCodeTok);
        Assert.AreEqual(RelayCodeTok, ODBCSource."Relay Connection Code", 'Relay code');
        Assert.AreEqual(BlobCodeTok, ODBCSource."Blob Container Code", 'Blob code');
        Assert.IsFalse(ODBCSource.Blocked, 'Blocked defaults to false');

        Cleanup();
    end;

    /// <summary>Secrets live in IsolatedStorage, never in a field, and are removed with the record.</summary>
    [Test]
    procedure Scenario_AC02_SecretsOnlyInIsolatedStorage_English()
    begin
        VerifySecrets(1033);
    end;

    /// <summary>Secrets live in IsolatedStorage, never in a field, and are removed with the record (Icelandic).</summary>
    [Test]
    procedure Scenario_AC02_SecretsOnlyInIsolatedStorage_Icelandic()
    begin
        VerifySecrets(1039);
    end;

    /// <summary>An empty value removes a stored secret.</summary>
    [Test]
    procedure Scenario_AC02_EmptyValueRemovesSecret()
    var
        ODBCSource: Record "ODBC Source ori";
        Empty: SecretText;
    begin
        // [GIVEN] A source with a connection string
        Initialize();
        CreateSource(ODBCSource);
        SecretMgt.SetSecret(ODBCSource.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, FakeSecret);
        Assert.IsTrue(SecretMgt.HasSecret(ODBCSource.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString), 'Secret should be stored.');

        // [WHEN] An empty value is stored
        SecretMgt.SetSecret(ODBCSource.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, Empty);

        // [THEN] The secret is gone
        Assert.IsFalse(SecretMgt.HasSecret(ODBCSource.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString), 'Empty value should remove the secret.');
        Cleanup();
    end;

    /// <summary>A blocked source is reported in English.</summary>
    [Test]
    procedure Scenario_AC03_BlockedSource_English()
    begin
        VerifyBlocked(1033, 'is blocked');
    end;

    /// <summary>A blocked source is reported in Icelandic.</summary>
    [Test]
    procedure Scenario_AC03_BlockedSource_Icelandic()
    begin
        VerifyBlocked(1039, 'læst');
    end;

    /// <summary>The missing part "NoRelay" is named (English).</summary>
    [Test]
    procedure Scenario_AC03_MissingNoRelay_English()
    begin
        VerifyMissingPart(1033, 1);
    end;

    /// <summary>The missing part "NoRelay" is named (Icelandic).</summary>
    [Test]
    procedure Scenario_AC03_MissingNoRelay_Icelandic()
    begin
        VerifyMissingPart(1039, 1);
    end;

    /// <summary>The missing part "RelaySasKey" is named (English).</summary>
    [Test]
    procedure Scenario_AC03_MissingRelaySasKey_English()
    begin
        VerifyMissingPart(1033, 2);
    end;

    /// <summary>The missing part "RelaySasKey" is named (Icelandic).</summary>
    [Test]
    procedure Scenario_AC03_MissingRelaySasKey_Icelandic()
    begin
        VerifyMissingPart(1039, 2);
    end;

    /// <summary>The missing part "ConnectionString" is named (English).</summary>
    [Test]
    procedure Scenario_AC03_MissingConnectionString_English()
    begin
        VerifyMissingPart(1033, 3);
    end;

    /// <summary>The missing part "ConnectionString" is named (Icelandic).</summary>
    [Test]
    procedure Scenario_AC03_MissingConnectionString_Icelandic()
    begin
        VerifyMissingPart(1039, 3);
    end;

    /// <summary>The missing part "EnvelopeKey" is named for a connection-string source (English, #37).</summary>
    [Test]
    procedure Scenario_AC03_MissingEnvelopeKey_English()
    begin
        VerifyMissingPart(1033, 4);
    end;

    /// <summary>The missing part "EnvelopeKey" is named for a connection-string source (Icelandic, #37).</summary>
    [Test]
    procedure Scenario_AC03_MissingEnvelopeKey_Icelandic()
    begin
        VerifyMissingPart(1039, 4);
    end;

    /// <summary>The missing part "BlobSecret" is named (English).</summary>
    [Test]
    procedure Scenario_AC03_MissingBlobSecret_English()
    begin
        VerifyMissingPart(1033, 5);
    end;

    /// <summary>The missing part "BlobSecret" is named (Icelandic).</summary>
    [Test]
    procedure Scenario_AC03_MissingBlobSecret_Icelandic()
    begin
        VerifyMissingPart(1039, 5);
    end;

    /// <summary>A complete source validates without error.</summary>
    [Test]
    procedure Scenario_AC03_CompleteSourcePasses()
    var
        ODBCSource: Record "ODBC Source ori";
        Validation: Codeunit "ODBC Setup Validation ori";
    begin
        Initialize();
        CreateCompleteSource(ODBCSource);
        Validation.ValidateSetup(SourceCodeTok);
        Cleanup();
    end;

    /// <summary>An unknown source code is reported.</summary>
    [Test]
    procedure Scenario_AC03_UnknownSource()
    var
        Validation: Codeunit "ODBC Setup Validation ori";
    begin
        Initialize();
        asserterror Validation.ValidateSetup('NOSUCH');
        Assert.ExpectedError('NOSUCH');
    end;

    /// <summary>The Read role reads but cannot edit the setup (English).</summary>
    [Test]
    procedure Scenario_AC04_ReadRole_English()
    begin
        VerifyReadRole(1033);
    end;

    /// <summary>The Read role reads but cannot edit the setup (Icelandic).</summary>
    [Test]
    procedure Scenario_AC04_ReadRole_Icelandic()
    begin
        VerifyReadRole(1039);
    end;

    /// <summary>The Full role edits the setup (English).</summary>
    [Test]
    procedure Scenario_AC04_FullRole_English()
    begin
        VerifyFullRole(1033);
    end;

    /// <summary>The Full role edits the setup (Icelandic).</summary>
    [Test]
    procedure Scenario_AC04_FullRole_Icelandic()
    begin
        VerifyFullRole(1039);
    end;

    local procedure VerifySourceDefaults(LanguageId: Integer)
    var
        ODBCSource: Record "ODBC Source ori";
        PreviousLanguage: Integer;
    begin
        Initialize();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        ODBCSource.Init();
        ODBCSource.Code := SourceCodeTok;
        ODBCSource.Insert(true);
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(ODBCSource."Read Only", 'Read Only must default to true.');
        Assert.AreEqual(10000, ODBCSource."Row Cap", 'Row Cap must default to 10 000.');
        Assert.AreEqual(60, ODBCSource."Timeout (s)", 'Timeout must default to 60.');
        Assert.IsFalse(ODBCSource.Blocked, 'A new source is not blocked.');
        Cleanup();
    end;

    local procedure VerifySecrets(LanguageId: Integer)
    var
        RelayConnection: Record "ODBC Relay Connection ori";
        BlobContainer: Record "ODBC Blob Container ori";
        ODBCSource: Record "ODBC Source ori";
        RecRef: RecordRef;
        PreviousLanguage: Integer;
        RelaySystemId: Guid;
        BlobSystemId: Guid;
        SourceSystemId: Guid;
        Kind: Enum "ODBC Secret Kind ori";
    begin
        // [GIVEN] A relay, blob container and source, each with secrets
        Initialize();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        CreateRelay(RelayConnection);
        CreateBlob(BlobContainer);
        CreateSource(ODBCSource);
        SecretMgt.SetSecret(RelayConnection.SystemId, Kind::RelaySasKey, FakeSecret);
        SecretMgt.SetSecret(BlobContainer.SystemId, Kind::BlobSecret, FakeSecret);
        SecretMgt.SetSecret(ODBCSource.SystemId, Kind::ConnectionString, FakeSecret);
        SecretMgt.SetEnvelopeKey(ODBCSource.SystemId, '0123456789abcdef');
        RelaySystemId := RelayConnection.SystemId;
        BlobSystemId := BlobContainer.SystemId;
        SourceSystemId := ODBCSource.SystemId;

        // [THEN] The secrets are stored, and no field of any setup record contains them
        Assert.IsTrue(SecretMgt.HasSecret(RelaySystemId, Kind::RelaySasKey), 'SAS key stored');
        Assert.IsTrue(SecretMgt.HasSecret(BlobSystemId, Kind::BlobSecret), 'Blob secret stored');
        Assert.IsTrue(SecretMgt.HasSecret(SourceSystemId, Kind::ConnectionString), 'Connection string stored');
        RecRef.GetTable(RelayConnection);
        AssertNoSecretInFields(RecRef);
        RecRef.GetTable(BlobContainer);
        AssertNoSecretInFields(RecRef);
        RecRef.GetTable(ODBCSource);
        AssertNoSecretInFields(RecRef);

        // [WHEN] The records are deleted
        ODBCSource.Delete(true);
        BlobContainer.Delete(true);
        RelayConnection.Delete(true);
        GlobalLanguage(PreviousLanguage);

        // [THEN] The secrets are gone from IsolatedStorage
        Assert.IsFalse(SecretMgt.HasSecret(RelaySystemId, Kind::RelaySasKey), 'SAS key removed');
        Assert.IsFalse(SecretMgt.HasSecret(BlobSystemId, Kind::BlobSecret), 'Blob secret removed');
        Assert.IsFalse(SecretMgt.HasSecret(SourceSystemId, Kind::ConnectionString), 'Connection string removed');
    end;

    local procedure AssertNoSecretInFields(var RecRef: RecordRef)
    var
        FldRef: FieldRef;
        FieldIndex: Integer;
    begin
        for FieldIndex := 1 to RecRef.FieldCount() do begin
            FldRef := RecRef.FieldIndex(FieldIndex);
            if FldRef.Class() = FieldClass::Normal then
                Assert.IsFalse(Format(FldRef.Value()).Contains(FakeSecretTok), 'A secret must never be stored in a table field.');
        end;
    end;

    local procedure VerifyBlocked(LanguageId: Integer; ExpectedText: Text)
    var
        ODBCSource: Record "ODBC Source ori";
        Validation: Codeunit "ODBC Setup Validation ori";
        PreviousLanguage: Integer;
    begin
        Initialize();
        CreateCompleteSource(ODBCSource);
        ODBCSource.Blocked := true;
        ODBCSource.Modify();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        asserterror Validation.ValidateSetup(SourceCodeTok);
        GlobalLanguage(PreviousLanguage);
        Assert.ExpectedError(SourceCodeTok);
        Assert.ExpectedError(ExpectedText);
        Cleanup();
    end;

    local procedure VerifyMissingPart(LanguageId: Integer; Stage: Integer)
    var
        ODBCSource: Record "ODBC Source ori";
        RelayConnection: Record "ODBC Relay Connection ori";
        BlobContainer: Record "ODBC Blob Container ori";
        Validation: Codeunit "ODBC Setup Validation ori";
        PreviousLanguage: Integer;
        MissingText: Text;
        ExpectedCode: Text;
        Kind: Enum "ODBC Secret Kind ori";
    begin
        // [GIVEN] A source that lacks exactly the part under test (stage 1 = relay, 2 = SAS key, 3 = connection string, 4 = agent encryption key, 5 = blob secret)
        Initialize();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        MissingText := 'is missing';
        if LanguageId = 1039 then
            MissingText := 'vantar';
        ExpectedCode := SourceCodeTok;
        CreateSource(ODBCSource);
        if Stage = 1 then begin
            MissingText := 'no relay connection';
            if LanguageId = 1039 then
                MissingText := 'enga relay-tengingu';
        end else begin
            CreateRelay(RelayConnection);
            ODBCSource."Relay Connection Code" := RelayCodeTok;
            ODBCSource.Modify();
            if Stage = 2 then
                ExpectedCode := RelayCodeTok;
            if Stage > 2 then
                SecretMgt.SetSecret(RelayConnection.SystemId, Kind::RelaySasKey, FakeSecret);
            if Stage > 3 then
                SecretMgt.SetSecret(ODBCSource.SystemId, Kind::ConnectionString, FakeSecret);
            if Stage > 4 then begin
                SecretMgt.SetEnvelopeKey(ODBCSource.SystemId, FakeSecretTok);
                CreateBlob(BlobContainer);
                ODBCSource."Blob Container Code" := BlobCodeTok;
                ODBCSource.Modify();
                ExpectedCode := BlobCodeTok;
            end;
        end;

        // [WHEN] The setup is validated
        asserterror Validation.ValidateSetup(SourceCodeTok);
        GlobalLanguage(PreviousLanguage);

        // [THEN] The error names the missing part
        Assert.ExpectedError(MissingText);
        Assert.ExpectedError(ExpectedCode);
    end;

    local procedure VerifyReadRole(LanguageId: Integer)
    var
        RelayConnection: Record "ODBC Relay Connection ori";
        ODBCSource: Record "ODBC Source ori";
        TestSource: Record "ODBC Source ori";
        TempArgument: Record "Message Argument ori" temporary;
        Handler: Codeunit "ODBC Message Handler ori";
        Mock: Codeunit "ODBC Mock Transport ori";
        Request: JsonObject;
        Reply: JsonObject;
        TestKey: SecretText;
        TestKeyText: Text;
        PreviousLanguage: Integer;
        CanEdit: Boolean;
        CanRead: Boolean;
    begin
        Initialize();
        CreateCompleteSource(ODBCSource);
        ODBCSource.Transport := ODBCSource.Transport::Mock;
        ODBCSource.Modify();
        TestKeyText := 'MDEyMzQ1Njc4OWFiY2RlZg==';
        TestKey := TestKeyText;
        SecretMgt.SetEnvelopeKey(ODBCSource.SystemId, '0123456789abcdef');
        Mock.Reset();
        Mock.SetResponse('{"driverName":"Mock ODBC","dbmsName":"MockDB","dbmsVersion":"1.0"}');
        Request.Add('source', SourceCodeTok);
        TempArgument.Init();
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCRead ori');
        CanRead := TestSource.ReadPermission() and RelayConnection.ReadPermission();
        CanEdit := TestSource.WritePermission() or RelayConnection.WritePermission();
        Assert.IsTrue(TestSource.Get(SourceCodeTok), 'The Read role must read the source.');
        // [WHEN] The read role invokes the identity cache through the message handler.
        // Direct handler call isolates table permission checks from Foundation dispatch permissions.
        Handler.Execute(Enum::"Message Type ori"::"ODBC.Source.Test", TempArgument);
        Reply := TempArgument.GetResponseJson();
        Assert.AreEqual('Success', Reply.GetText('status'), 'Read-role source test succeeds');
        TestSource.Get(SourceCodeTok);
        Assert.AreEqual('Mock ODBC', TestSource."Driver Name", 'Read-role test caches driver');
        Assert.AreEqual('MockDB', TestSource."DBMS Name", 'Read-role test caches DBMS');
        Assert.IsTrue(TestSource."Read Only", 'Cache preserves read-only control');
        Assert.IsFalse(TestSource.Blocked, 'Cache preserves blocked control');
        Assert.IsFalse(TestSource.WritePermission(), 'Cache grants no write permission to its caller');
        TestSource.Blocked := true;
        asserterror TestSource.Modify();
        LowerPermissions.SetOutsideO365Scope();
        Mock.Reset();
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(CanRead, 'The Read role must have read permission.');
        Assert.IsFalse(CanEdit, 'The Read role must not have write permission.');
        Cleanup();
    end;

    local procedure VerifyFullRole(LanguageId: Integer)
    var
        TestSource: Record "ODBC Source ori";
        PreviousLanguage: Integer;
        CanEdit: Boolean;
    begin
        Initialize();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCFull ori');
        CanEdit := TestSource.WritePermission();
        TestSource.Init();
        TestSource.Code := SourceCodeTok;
        TestSource.Insert(true);
        TestSource.Description := 'edited';
        TestSource.Modify(true);
        LowerPermissions.SetOutsideO365Scope();
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(CanEdit, 'The Full role must have write permission.');
        Cleanup();
    end;

    local procedure CreateRelay(var RelayConnection: Record "ODBC Relay Connection ori")
    begin
        RelayConnection.Init();
        RelayConnection.Code := RelayCodeTok;
        RelayConnection."Relay Namespace" := 'ns.servicebus.windows.net';
        RelayConnection."Hybrid Connection Name" := 'hc1';
        RelayConnection."SAS Key Name" := 'RootKey';
        RelayConnection.Insert(true);
    end;

    local procedure CreateBlob(var BlobContainer: Record "ODBC Blob Container ori")
    begin
        BlobContainer.Init();
        BlobContainer.Code := BlobCodeTok;
        BlobContainer."Storage Account" := 'acct1';
        BlobContainer."Container Name" := 'cont1';
        BlobContainer."Auth Type" := Enum::"ODBC Blob Auth Type ori"::AccountKey;
        BlobContainer.Insert(true);
    end;

    local procedure CreateSource(var ODBCSource: Record "ODBC Source ori")
    begin
        ODBCSource.Init();
        ODBCSource.Code := SourceCodeTok;
        ODBCSource.Insert(true);
        if RelayExists() then
            ODBCSource."Relay Connection Code" := RelayCodeTok;
        if BlobExists() then
            ODBCSource."Blob Container Code" := BlobCodeTok;
        ODBCSource.Modify(true);
    end;

    local procedure RelayExists(): Boolean
    var
        RelayConnection: Record "ODBC Relay Connection ori";
    begin
        exit(RelayConnection.Get(RelayCodeTok));
    end;

    local procedure BlobExists(): Boolean
    var
        BlobContainer: Record "ODBC Blob Container ori";
    begin
        exit(BlobContainer.Get(BlobCodeTok));
    end;

    local procedure CreateCompleteSource(var ODBCSource: Record "ODBC Source ori")
    var
        RelayConnection: Record "ODBC Relay Connection ori";
        BlobContainer: Record "ODBC Blob Container ori";
        Kind: Enum "ODBC Secret Kind ori";
    begin
        CreateRelay(RelayConnection);
        CreateBlob(BlobContainer);
        CreateSource(ODBCSource);
        SecretMgt.SetSecret(RelayConnection.SystemId, Kind::RelaySasKey, FakeSecret);
        SecretMgt.SetSecret(BlobContainer.SystemId, Kind::BlobSecret, FakeSecret);
        SecretMgt.SetSecret(ODBCSource.SystemId, Kind::ConnectionString, FakeSecret);
        SecretMgt.SetEnvelopeKey(ODBCSource.SystemId, FakeSecretTok);
    end;

    /// <summary>Round trip, shorter update and deletion at 214 characters (ASCII).</summary>
    [Test]
    procedure Scenario_37_Connection214_Ascii()
    begin
        VerifyConnectionStorage(214, false);
    end;

    /// <summary>Round trip, shorter update and deletion at 214 characters (Unicode).</summary>
    [Test]
    procedure Scenario_37_Connection214_Unicode()
    begin
        VerifyConnectionStorage(214, true);
    end;

    /// <summary>Round trip, shorter update and deletion at 215 characters (ASCII).</summary>
    [Test]
    procedure Scenario_37_Connection215_Ascii()
    begin
        VerifyConnectionStorage(215, false);
    end;

    /// <summary>Round trip, shorter update and deletion at 215 characters (Unicode).</summary>
    [Test]
    procedure Scenario_37_Connection215_Unicode()
    begin
        VerifyConnectionStorage(215, true);
    end;

    /// <summary>Round trip, shorter update and deletion at 216 characters (ASCII).</summary>
    [Test]
    procedure Scenario_37_Connection216_Ascii()
    begin
        VerifyConnectionStorage(216, false);
    end;

    /// <summary>Round trip, shorter update and deletion at 216 characters (Unicode).</summary>
    [Test]
    procedure Scenario_37_Connection216_Unicode()
    begin
        VerifyConnectionStorage(216, true);
    end;

    /// <summary>Round trip, shorter update and deletion at 1000 characters (ASCII).</summary>
    [Test]
    procedure Scenario_37_Connection1000_Ascii()
    begin
        VerifyConnectionStorage(1000, false);
    end;

    /// <summary>Round trip, shorter update and deletion at 1000 characters (Unicode).</summary>
    [Test]
    procedure Scenario_37_Connection1000_Unicode()
    begin
        VerifyConnectionStorage(1000, true);
    end;

    /// <summary>Rejects overlimit input without replacing the previously stored connection.</summary>
    [Test]
    procedure Scenario_37_ConnectionOverLimit()
    var
        Source: Record "ODBC Source ori";
    begin
        Initialize();
        CreateSource(Source);
        SecretMgt.SetConnectionText(Source.SystemId, 'short');
        // ASSERTERROR rolls back the active transaction; preserve the prior fixture first.
        Commit();
        asserterror SecretMgt.SetConnectionText(Source.SystemId, PadStr('', 1001, 'x'));
        Assert.IsTrue(SecretMgt.GetConnectionText(Source.SystemId) = 'short', 'Overlimit input keeps the previous value.');
        Cleanup();
    end;

    local procedure VerifyConnectionStorage(ValueLength: Integer; UnicodeValue: Boolean)
    var
        Source: Record "ODBC Source ori";
        Value: Text;
        StoredValue: Text;
        CharacterText: Text;
    begin
        Initialize();
        CreateSource(Source);
        CharacterText := 'x';
        if UnicodeValue then
            CharacterText := '漢';
        Value := PadStr('', ValueLength, CharacterText);
        SecretMgt.SetConnectionText(Source.SystemId, Value);
        StoredValue := SecretMgt.GetConnectionText(Source.SystemId);
        Assert.IsTrue(StoredValue = Value, 'Connection round trip must preserve the complete synthetic value.');
        Assert.IsTrue(SecretMgt.HasSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString), 'Chunked connection is present.');
        Assert.IsTrue(SecretMgt.RedactValue(Source, Value) = '[redacted]', 'Redaction must compare the complete reconstructed secret.');
        SecretMgt.SetConnectionText(Source.SystemId, 'short');
        Assert.IsTrue(SecretMgt.GetConnectionText(Source.SystemId) = 'short', 'Shorter update replaces the complete value.');
        SecretMgt.SetConnectionText(Source.SystemId, Value);
        SecretMgt.SetConnectionText(Source.SystemId, '');
        Assert.IsFalse(SecretMgt.HasSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString), 'Empty update removes connection.');
        AssertConnectionRemoved(Source.SystemId);
        SecretMgt.SetConnectionText(Source.SystemId, Value);
        SecretMgt.DeleteSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString);
        AssertConnectionRemoved(Source.SystemId);
        SecretMgt.SetConnectionText(Source.SystemId, Value);
        Source.Delete(true);
        AssertConnectionRemoved(Source.SystemId);
        Cleanup();
    end;

    /// <summary>#50 AC2: a 65,536-character legitimate cell is returned unchanged with bounded work (no all-substring scan).</summary>
    [Test]
    procedure Scenario_50_LongLegitimateCellBounded()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Cell: Text;
        Started: DateTime;
        Elapsed: Duration;
    begin
        Initialize();
        CreateRelay(Relay);
        CreateSource(Source);
        SetKnownSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, 'Kq9-relay-sas-key-0123456789abcdefABCDEF==');
        Cell := PadStr('', 65536, 'x');
        Started := CurrentDateTime();
        Assert.IsTrue(SecretMgt.RedactValue(Source, Cell) = Cell, 'A long legitimate cell must stay unchanged.');
        Elapsed := CurrentDateTime() - Started;
        // Work bound: one rolling scan hash across the cell, not 65,536*65,537/2 substrings.
        Assert.IsTrue(Elapsed < 120000, 'Redaction of a 65,536-character cell must be bounded.');
        Cleanup();
    end;

    /// <summary>#50 AC3: whole, embedded, repeated, overlapping and Unicode secrets from source, relay and blob settings are removed.</summary>
    [Test]
    procedure Scenario_50_SecretsStillRemoved()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Blob: Record "ODBC Blob Container ori";
        Chunked: Text;
        LongSecret: Text;
    begin
        Initialize();
        CreateRelay(Relay);
        CreateBlob(Blob);
        CreateSource(Source);
        SetKnownSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, 'relay-漢字-ékey');
        SetKnownSecret(Blob.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret, 'aaaa');
        SecretMgt.SetEnvelopeKey(Source.SystemId, '0123456789abcdef');
        Chunked := PadStr('', 900, 'c') + 'tail漢';
        SecretMgt.SetConnectionText(Source.SystemId, Chunked);
        Assert.AreEqual('[redacted]', SecretMgt.RedactValue(Source, 'relay-漢字-ékey'), 'Whole relay value');
        Assert.AreEqual('x [redacted] y [redacted][redacted] z', SecretMgt.RedactValue(Source, 'x relay-漢字-ékey y relay-漢字-ékeyrelay-漢字-ékey z'), 'Embedded and repeated relay secret');
        Assert.AreEqual('[redacted][redacted]b', SecretMgt.RedactValue(Source, 'aaaaaaaab'), 'Repeated blob secret');
        Assert.AreEqual('[redacted]aaab', SecretMgt.RedactValue(Source, 'aaaaaaab'), 'Overlapping occurrence is consumed left to right');
        Assert.AreEqual('k=[redacted];', SecretMgt.RedactValue(Source, 'k=0123456789abcdef;'), 'Envelope key embedded');
        Assert.AreEqual('q [redacted] q', SecretMgt.RedactValue(Source, 'q ' + Chunked + ' q'), 'Chunked connection string embedded');
        LongSecret := 'plain 漢 text and https://public.invalid/a?b=c stay';
        Assert.AreEqual(LongSecret, SecretMgt.RedactValue(Source, LongSecret), 'Nonsecret text, URLs and Unicode are unchanged');
        Cleanup();
    end;

    /// <summary>#50: a secret stored without a length (3-argument SetSecret) is still removed when embedded.</summary>
    [Test]
    procedure Scenario_50_UnknownLengthSecretRemoved()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Secret: SecretText;
        SecretValue: Text;
    begin
        Initialize();
        CreateRelay(Relay);
        CreateSource(Source);
        SecretValue := 'legacy-secret-9';
        Secret := SecretValue;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Secret);
        Assert.AreEqual('a[redacted]b', SecretMgt.RedactValue(Source, 'alegacy-secret-9b'), 'Unknown-length secret embedded');
        SecretMgt.DeleteSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey);
        Assert.AreEqual('alegacy-secret-9b', SecretMgt.RedactValue(Source, 'alegacy-secret-9b'), 'Deleted secret no longer matches');
        Cleanup();
    end;

    /// <summary>#50 AC3/AC4: an embedded secret over 256 characters stored without a length is still removed; nonmatching text stays exact.</summary>
    [Test]
    procedure Scenario_50_UnknownLengthLongEmbeddedSecretRemoved()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Secret: SecretText;
        SecretValue: Text;
        Plain: Text;
    begin
        Initialize();
        CreateRelay(Relay);
        CreateSource(Source);
        SecretValue := PadStr('synthetic-legacy-', 300, 'k') + '漢';
        Secret := SecretValue;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Secret);
        Assert.AreEqual('<a>[redacted]</a>', SecretMgt.RedactValue(Source, '<a>' + SecretValue + '</a>'), 'Embedded unknown-length secret over 256 characters');
        Assert.AreEqual('x[redacted]y[redacted]', SecretMgt.RedactValue(Source, 'x' + SecretValue + 'y' + SecretValue), 'Repeated unknown-length secret over 256 characters');
        Plain := PadStr('synthetic-legacy-', 300, 'k') + '字 stays';
        Assert.AreEqual(Plain, SecretMgt.RedactValue(Source, Plain), 'Nonmatching text stays exact');
        Cleanup();
    end;

    /// <summary>#50 follow-up: a secret stored with a length but without a scan hash is still removed, including beside a scan-hash secret.</summary>
    [Test]
    procedure Scenario_50_LengthWithoutScanHashRemoved()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Blob: Record "ODBC Blob Container ori";
        Secret: SecretText;
        SecretValue: Text;
    begin
        Initialize();
        CreateRelay(Relay);
        CreateBlob(Blob);
        CreateSource(Source);
        SecretValue := 'length-only-secret';
        Secret := SecretValue;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Secret, StrLen(SecretValue));
        SetKnownSecret(Blob.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret, 'bbbb');
        Assert.AreEqual('a[redacted]b-[redacted]-c', SecretMgt.RedactValue(Source, 'alength-only-secretb-bbbb-c'), 'Length-only and scan-hash secrets are both removed');
        Cleanup();
    end;

    /// <summary>Issue 70: the loaded-fingerprint redaction matches RedactValue, the whole-value check skips the window scan, and ScanWork counts characters x distinct lengths.</summary>
    [Test]
    procedure Scenario_70_LoadedFingerprintsRedactAndScanWork()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Blob: Record "ODBC Blob Container ori";
        Loaded: Codeunit "ODBC Secret Mgt ori";
    begin
        Initialize();
        CreateRelay(Relay);
        CreateBlob(Blob);
        CreateSource(Source);
        // [GIVEN] No secrets: no scan work.
        Loaded.LoadFingerprints(Source);
        Assert.IsTrue(Loaded.ScanWork('abcdef') = 0, 'No secrets, no scan work');
        // [GIVEN] Secrets of two distinct lengths (4, 4 and 9).
        SetKnownSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, 'rrrr');
        SetKnownSecret(Blob.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret, 'bbbb');
        SetKnownSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::EnvelopeKey, 'aaaaaaaaa');
        Loaded.LoadFingerprints(Source);
        // [THEN] Same result as RedactValue; whole-value check only redacts an exact match.
        Assert.AreEqual(SecretMgt.RedactValue(Source, 'x-rrrr-bbbb-aaaaaaaaa-y'), Loaded.RedactLoaded('x-rrrr-bbbb-aaaaaaaaa-y'), 'Loaded redaction equals RedactValue');
        Assert.AreEqual('x-[redacted]-[redacted]-[redacted]-y', Loaded.RedactLoaded('x-rrrr-bbbb-aaaaaaaaa-y'), 'Embedded secrets removed');
        Assert.AreEqual('[redacted]', Loaded.RedactWholeLoaded('aaaaaaaaa'), 'Whole value redacted');
        Assert.AreEqual('x-rrrr-y', Loaded.RedactWholeLoaded('x-rrrr-y'), 'Whole-value check does not scan windows');
        // Issue 92: secrets stored as text are searched directly; only an earlier SecretText value adds HMAC scan work.
        Assert.IsTrue(Loaded.ScanWork('abcdefghij') = 0, 'Text secrets add no HMAC scan work');
        Cleanup();
    end;

    /// <summary>Issue 70 AC08 (unit): a secret without a stored length makes ScanWork count the complete scan, n x (n + 1) / 2.</summary>
    [Test]
    procedure Scenario_AC08_UnknownLengthScanWorkIsCompleteScan()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Loaded: Codeunit "ODBC Secret Mgt ori";
        Secret: SecretText;
        SecretValue: Text;
    begin
        Initialize();
        CreateRelay(Relay);
        CreateSource(Source);
        SecretValue := 'legacy-secret-9';
        Secret := SecretValue;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Secret);
        Loaded.LoadFingerprints(Source);
        Assert.IsTrue(Loaded.ScanWork(PadStr('', 500, 'u')) = 125250, '500 x 501 / 2');
        Assert.AreEqual('a[redacted]b', Loaded.RedactLoaded('alegacy-secret-9b'), 'Unknown-length secret still removed');
        Cleanup();
    end;

    /// <summary>Issue 92 AC3: the direct search replaces a secret as the whole value, at the start, in the middle, at the end and twice; the longest secret is replaced first.</summary>
    [Test]
    procedure Scenario_92_DirectSearchPositions()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Blob: Record "ODBC Blob Container ori";
        Loaded: Codeunit "ODBC Secret Mgt ori";
    begin
        Initialize();
        CreateRelay(Relay);
        CreateBlob(Blob);
        CreateSource(Source);
        // [GIVEN] A relay key that contains the blob secret.
        SetKnownSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, 'xx-key-92-yy');
        SetKnownSecret(Blob.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret, 'key-92');
        Loaded.LoadFingerprints(Source);
        // [THEN] Each position is replaced, the longest secret first.
        Assert.AreEqual('[redacted]', Loaded.RedactLoaded('xx-key-92-yy'), 'Whole value');
        Assert.AreEqual('[redacted] tail', Loaded.RedactLoaded('xx-key-92-yy tail'), 'At the start');
        Assert.AreEqual('head [redacted] tail', Loaded.RedactLoaded('head xx-key-92-yy tail'), 'In the middle');
        Assert.AreEqual('head [redacted]', Loaded.RedactLoaded('head xx-key-92-yy'), 'At the end');
        Assert.AreEqual('[redacted]|[redacted]', Loaded.RedactLoaded('xx-key-92-yy|xx-key-92-yy'), 'Twice in one text');
        Assert.AreEqual('a [redacted] b [redacted]', Loaded.RedactLoaded('a xx-key-92-yy b key-92'), 'Longest first, then the contained secret');
        Assert.AreEqual(Loaded.RedactLoaded('a xx-key-92-yy b key-92'), SecretMgt.RedactValue(Source, 'a xx-key-92-yy b key-92'), 'Loaded and per-call redaction agree');
        Assert.AreEqual('[redacted]', Loaded.RedactWholeLoaded('key-92'), 'Whole-value check on text secrets');
        Assert.AreEqual('KEY-92', Loaded.RedactLoaded('KEY-92'), 'Search is exact (case-sensitive)');
        Loaded.ClearLoaded();
        Assert.AreEqual('key-92', Loaded.RedactLoaded('key-92'), 'Cleared instance holds no secret');
        Cleanup();
    end;

    /// <summary>Issue 92 AC3: each of the four secret kinds is found by the direct search, and an empty secret is skipped.</summary>
    [Test]
    procedure Scenario_92_FourKinds()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Blob: Record "ODBC Blob Container ori";
    begin
        Initialize();
        CreateRelay(Relay);
        CreateBlob(Blob);
        CreateSource(Source);
        SetKnownSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, 'relay-92-secret');
        SetKnownSecret(Blob.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret, 'blob-92-secret');
        SecretMgt.SetEnvelopeKey(Source.SystemId, 'envelope-92-secret');
        SecretMgt.SetConnectionText(Source.SystemId, 'Driver={X};Pwd=conn-92-secret;');
        SetKnownSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret, '');
        Assert.AreEqual('r=[redacted]', SecretMgt.RedactValue(Source, 'r=relay-92-secret'), 'Relay key');
        Assert.AreEqual('b=[redacted]', SecretMgt.RedactValue(Source, 'b=blob-92-secret'), 'Blob secret');
        Assert.AreEqual('e=[redacted]', SecretMgt.RedactValue(Source, 'e=envelope-92-secret'), 'Envelope key');
        Assert.AreEqual('c=[redacted]', SecretMgt.RedactValue(Source, 'c=Driver={X};Pwd=conn-92-secret;'), 'Connection string');
        Assert.AreEqual('plain text', SecretMgt.RedactValue(Source, 'plain text'), 'Other text unchanged');
        Cleanup();
    end;

    /// <summary>Issue 92 change 4: setting a secret again stores it as text and removes the length and scan hash an earlier version stored; a legacy SecretText value is still found.</summary>
    [Test]
    procedure Scenario_92_LegacyKeysRemovedAndLegacyFound()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Secret: SecretText;
        SecretValue: Text;
    begin
        Initialize();
        CreateRelay(Relay);
        CreateSource(Source);
        // [GIVEN] A relay key saved the earlier way: SecretText, with a length key.
        SecretValue := 'legacy-92-key';
        Secret := SecretValue;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Secret, 13);
        Assert.IsFalse(SecretMgt.HasLegacySearchKeys(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey), 'Nothing new is written next to a SecretText value');
        // [THEN] It is still found (HMAC scan), embedded too.
        Assert.AreEqual('a[redacted]b', SecretMgt.RedactValue(Source, 'alegacy-92-keyb'), 'Legacy SecretText secret found');
        // [WHEN] It is set again from text.
        SetKnownSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, 'new-92-key');
        // [THEN] No length or scan hash key remains; the new value is found and the old one is not.
        Assert.IsFalse(SecretMgt.HasLegacySearchKeys(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey), 'No stored length or scan hash');
        Assert.AreEqual('a[redacted]b', SecretMgt.RedactValue(Source, 'anew-92-keyb'), 'New text secret found');
        Assert.AreEqual('alegacy-92-keyb', SecretMgt.RedactValue(Source, 'alegacy-92-keyb'), 'Old value no longer matches');
        Cleanup();
    end;

    local procedure SetKnownSecret(OwnerId: Guid; Kind: Enum "ODBC Secret Kind ori"; Value: Text)
    begin
        SecretMgt.SetSecret(OwnerId, Kind, Value);
    end;

    local procedure AssertConnectionRemoved(OwnerId: Guid)
    var
        StoredSecret: SecretText;
    begin
        Assert.IsFalse(SecretMgt.HasSecret(OwnerId, Enum::"ODBC Secret Kind ori"::ConnectionString), 'Deletion removes the connection and all chunks.');
        Assert.IsTrue(SecretMgt.GetConnectionText(OwnerId) = '', 'Deleted text is empty.');
        StoredSecret := SecretMgt.GetSecret(OwnerId, Enum::"ODBC Secret Kind ori"::ConnectionString);
        Assert.IsTrue(StoredSecret.IsEmpty(), 'Deleted secret is empty.');
    end;

    local procedure Initialize()
    begin
        FakeSecretText := FakeSecretTok;
        FakeSecret := FakeSecretText;
        LowerPermissions.SetExactPermissionSet('ODBC Setup Test ori');
        Cleanup();
    end;

    local procedure Cleanup()
    var
        RelayConnection: Record "ODBC Relay Connection ori";
        BlobContainer: Record "ODBC Blob Container ori";
        ODBCSource: Record "ODBC Source ori";
    begin
        LowerPermissions.SetExactPermissionSet('ODBC Setup Test ori');
        ODBCSource.DeleteAll(true);
        BlobContainer.DeleteAll(true);
        RelayConnection.DeleteAll(true);
    end;
}
