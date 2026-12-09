namespace Origo.Bifrost.ODBC;

/// <summary>
/// Keeps ODBC setup secrets in company-scoped IsolatedStorage, keyed by the record SystemId and the secret kind.
/// No procedure of this codeunit is public: secrets can be set, tested for presence and deleted,
/// but only the app's own transport (later stories) may read them.
/// </summary>
codeunit 73741276 "ODBC Secret Mgt ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>Stores a secret; an empty value removes it.</summary>
    /// <param name="OwnerId">SystemId of the setup record that owns the secret.</param>
    /// <param name="SecretKind">Which secret of the record.</param>
    /// <param name="Value">The secret value.</param>
    procedure SetSecret(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"; Value: SecretText)
    begin
        if Value.IsEmpty() then begin
            DeleteSecret(OwnerId, SecretKind);
            exit;
        end;
        if SecretKind = SecretKind::ConnectionString then
            DeleteConnectionChunks(OwnerId);
        IsolatedStorage.Set(StorageKey(OwnerId, SecretKind), Value, DataScope::Company);
        InvalidateDatabaseInfo(OwnerId, SecretKind);
    end;

    /// <summary>Returns whether the secret is stored. The value itself is never returned.</summary>
    /// <param name="OwnerId">SystemId of the setup record that owns the secret.</param>
    /// <param name="SecretKind">Which secret of the record.</param>
    /// <returns>True when a secret is stored.</returns>
    procedure HasSecret(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"): Boolean
    begin
        if IsNullGuid(OwnerId) then
            exit(false);
        if SecretKind = SecretKind::ConnectionString then
            if IsolatedStorage.Contains(ConnectionChunkKey(OwnerId, 1), DataScope::Company) then
                exit(true);
        exit(IsolatedStorage.Contains(StorageKey(OwnerId, SecretKind), DataScope::Company));
    end;

    /// <summary>Removes one secret.</summary>
    /// <param name="OwnerId">SystemId of the setup record that owns the secret.</param>
    /// <param name="SecretKind">Which secret of the record.</param>
    procedure DeleteSecret(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori")
    begin
        if SecretKind = SecretKind::ConnectionString then
            DeleteConnectionChunks(OwnerId);
        if HasSecret(OwnerId, SecretKind) then
            IsolatedStorage.Delete(StorageKey(OwnerId, SecretKind), DataScope::Company);
        InvalidateDatabaseInfo(OwnerId, SecretKind);
    end;

    local procedure InvalidateDatabaseInfo(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori")
    var
        Source: Record "ODBC Source ori";
    begin
        if SecretKind <> SecretKind::ConnectionString then
            exit;
        if Source.GetBySystemId(OwnerId) then
            if Source."Database Kind" <> Source."Database Kind"::Unknown then begin
                Source.ResetDatabaseInfo();
                Source.Modify();
            end;
    end;

    /// <summary>Removes every secret of a record, called when the record is deleted.</summary>
    /// <param name="OwnerId">SystemId of the setup record that owns the secrets.</param>
    procedure DeleteAllSecrets(OwnerId: Guid)
    var
        SecretKind: Enum "ODBC Secret Kind ori";
        KindOrdinal: Integer;
    begin
        DeleteConnectionChunks(OwnerId);
        foreach KindOrdinal in SecretKind.Ordinals() do begin
            SecretKind := Enum::"ODBC Secret Kind ori".FromInteger(KindOrdinal);
            if HasSecret(OwnerId, SecretKind) then
                IsolatedStorage.Delete(StorageKey(OwnerId, SecretKind), DataScope::Company);
        end;
    end;

    /// <summary>Reads a secret for the internal transport only.</summary>
    /// <param name="OwnerId">Owner of the secret.</param>
    /// <param name="SecretKind">Kind of secret.</param>
    /// <returns>The secret without exposing plain text.</returns>
    [NonDebuggable]
    procedure GetSecret(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori") Value: SecretText
    begin
        if (SecretKind = SecretKind::ConnectionString) and IsolatedStorage.Contains(ConnectionChunkKey(OwnerId, 1), DataScope::Company) then begin
            Value := GetConnectionText(OwnerId);
            exit;
        end;
        if not IsolatedStorage.Get(StorageKey(OwnerId, SecretKind), DataScope::Company, Value) then
            Clear(Value);
    end;

    /// <summary>Returns the agent encryption key as text for v2 envelope sealing only (never logged or returned to callers).</summary>
    /// <param name="OwnerId">Owner of the secret.</param>
    /// <returns>The stored AES key text, or empty when missing.</returns>
    [NonDebuggable]
    procedure GetEnvelopeKey(OwnerId: Guid) Value: Text
    begin
        if not IsolatedStorage.Get(StorageKey(OwnerId, Enum::"ODBC Secret Kind ori"::EnvelopeKey), DataScope::Company, Value) then
            Clear(Value);
    end;

    /// <summary>Stores the caller connection string as encrypted text, like the agent encryption key: the sealed v2 payload (Local SQL Agent 1.0.53) needs it as JSON text, and SecretText cannot be unwrapped in the cloud. An empty value removes it.</summary>
    /// <param name="OwnerId">SystemId of the source.</param>
    /// <param name="Value">The connection string or DSN.</param>
    [NonDebuggable]
    internal procedure SetConnectionText(OwnerId: Guid; Value: Text)
    var
        Base64Convert: Codeunit System.Text."Base64 Convert";
        EncodedValue: Text;
        ChunkIndex: Integer;
        Offset: Integer;
    begin
        if StrLen(Value) > 1000 then
            Error(ConnectionLimitErr);
        DeleteSecret(OwnerId, Enum::"ODBC Secret Kind ori"::ConnectionString);
        if Value = '' then
            exit;
        // ASCII chunks keep every encrypted value below the platform's 215-character
        // limit, regardless of the UTF-8 byte count of the original connection text.
        EncodedValue := Base64Convert.ToBase64(Value, TextEncoding::UTF8);
        Offset := 1;
        while Offset <= StrLen(EncodedValue) do begin
            ChunkIndex += 1;
            if EncryptionEnabled() then
                IsolatedStorage.SetEncrypted(ConnectionChunkKey(OwnerId, ChunkIndex), CopyStr(EncodedValue, Offset, 200), DataScope::Company)
            else
                IsolatedStorage.Set(ConnectionChunkKey(OwnerId, ChunkIndex), CopyStr(EncodedValue, Offset, 200), DataScope::Company);
            Offset += 200;
        end;
        IsolatedStorage.Set(StorageKey(OwnerId, Enum::"ODBC Secret Kind ori"::ConnectionString), ChunkedConnectionTok, DataScope::Company);
    end;

    local procedure ConnectionChunkKey(OwnerId: Guid; ChunkIndex: Integer): Text
    begin
        exit(StorageKey(OwnerId, Enum::"ODBC Secret Kind ori"::ConnectionString) + '-C' + Format(ChunkIndex, 0, 9));
    end;

    local procedure DeleteConnectionChunks(OwnerId: Guid)
    var
        ChunkIndex: Integer;
    begin
        // 1000 UTF-16 characters need at most 27 chunks of UTF-8/base64 text.
        for ChunkIndex := 1 to 27 do
            if IsolatedStorage.Contains(ConnectionChunkKey(OwnerId, ChunkIndex), DataScope::Company) then
                IsolatedStorage.Delete(ConnectionChunkKey(OwnerId, ChunkIndex), DataScope::Company);
    end;

    /// <summary>Returns the caller connection string as text so it can be JSON-escaped inside the sealed v2 payload. It never leaves the seal.</summary>
    /// <remarks>A connection string stored as SecretText before #37 cannot be read as text: the caller gets a clear error asking to set it again.</remarks>
    /// <param name="OwnerId">SystemId of the source.</param>
    /// <returns>The stored connection string, or empty when missing.</returns>
    [NonDebuggable]
    internal procedure GetConnectionText(OwnerId: Guid) Value: Text
    begin
        if not TryGetConnectionText(OwnerId, Value) then
            Error(ReenterConnectionErr);
    end;

    [TryFunction]
    [NonDebuggable]
    local procedure TryGetConnectionText(OwnerId: Guid; var Value: Text)
    var
        Base64Convert: Codeunit System.Text."Base64 Convert";
        EncodedValue: Text;
        Chunk: Text;
        ChunkIndex: Integer;
    begin
        Clear(Value);
        if not IsolatedStorage.Get(StorageKey(OwnerId, Enum::"ODBC Secret Kind ori"::ConnectionString), DataScope::Company, Value) then
            exit;
        if Value <> ChunkedConnectionTok then
            exit;
        ChunkIndex := 1;
        while IsolatedStorage.Get(ConnectionChunkKey(OwnerId, ChunkIndex), DataScope::Company, Chunk) do begin
            EncodedValue += Chunk;
            ChunkIndex += 1;
        end;
        Value := Base64Convert.FromBase64(EncodedValue, TextEncoding::UTF8);
    end;

    /// <summary>Stores the Local SQL Agent Encryption:Key. It is kept as encrypted text because the v2 envelope needs its UTF-8 bytes; the platform offers no unwrap for SecretText in the cloud. An empty value removes it.</summary>
    /// <param name="OwnerId">SystemId of the source.</param>
    /// <param name="Value">The agent Encryption:Key.</param>
    [NonDebuggable]
    procedure SetEnvelopeKey(OwnerId: Guid; Value: Text)
    begin
        if Value = '' then begin
            DeleteSecret(OwnerId, Enum::"ODBC Secret Kind ori"::EnvelopeKey);
            exit;
        end;
        if EncryptionEnabled() then
            IsolatedStorage.SetEncrypted(StorageKey(OwnerId, Enum::"ODBC Secret Kind ori"::EnvelopeKey), Value, DataScope::Company)
        else
            IsolatedStorage.Set(StorageKey(OwnerId, Enum::"ODBC Secret Kind ori"::EnvelopeKey), Value, DataScope::Company);
    end;

    /// <summary>Removes every exact stored secret from a bounded, untrusted diagnostic without unwrapping credentials.</summary>
    /// <param name="Source">Source whose secrets must be removed.</param>
    /// <param name="Message">Untrusted diagnostic.</param>
    /// <returns>A redacted diagnostic, or a localized safe fallback for oversized diagnostics.</returns>
    [NonDebuggable]
    procedure Redact(Source: Record "ODBC Source ori"; Message: Text): Text
    var
        Result: Text;
    begin
        // Never truncate an untrusted diagnostic: truncation might expose part of a longer secret.
        if StrLen(Message) > MaxScanLength() then
            exit(SafeDiagnosticErr);
        Result := RemoveSecrets(Source, Message);
        // Partial connection-string fields and URLs are not safe diagnostics either.
        if Result.Contains('=') or Result.Contains('://') then
            exit(SafeDiagnosticErr);
        exit(Result);
    end;

    /// <summary>Removes every exact stored secret from a data value and returns all other content unchanged.</summary>
    /// <remarks>Unlike Redact, data values keep URLs, key=value text and long text; only stored secrets become [redacted].</remarks>
    /// <param name="Source">Source whose secrets must be removed.</param>
    /// <param name="Value">Data value returned by the agent (cell, column, catalogue or identity text).</param>
    /// <returns>The value with each exact stored secret replaced by [redacted].</returns>
    [NonDebuggable]
    procedure RedactValue(Source: Record "ODBC Source ori"; Value: Text): Text
    begin
        exit(RemoveSecrets(Source, Value));
    end;

    [NonDebuggable]
    local procedure RemoveSecrets(Source: Record "ODBC Source ori"; Message: Text): Text
    var
        Relay: Record "ODBC Relay Connection ori";
        Blob: Record "ODBC Blob Container ori";
        Cryptography: Codeunit System.Security.Encryption."Cryptography Management";
        Kind: Enum "ODBC Secret Kind ori";
        Fingerprints: List of [Text];
        Ordinal: Integer;
        StartIndex: Integer;
        EndIndex: Integer;
        MatchLength: Integer;
        Candidate: Text;
        Result: Text;
        CandidateSecret: SecretText;
    begin
        if Message = '' then
            exit(Message);
        foreach Ordinal in Kind.Ordinals() do begin
            Kind := Enum::"ODBC Secret Kind ori".FromInteger(Ordinal);
            AddFingerprint(GetSecret(Source.SystemId, Kind), Fingerprints);
            if Relay.Get(Source."Relay Connection Code") then
                AddFingerprint(GetSecret(Relay.SystemId, Kind), Fingerprints);
            if Blob.Get(Source."Blob Container Code") then
                AddFingerprint(GetSecret(Blob.SystemId, Kind), Fingerprints);
        end;
        if Fingerprints.Count() = 0 then
            exit(Message);
        // A value that is exactly a stored secret of any length is always removed.
        CandidateSecret := Message;
        if Fingerprints.Contains(Cryptography.GenerateHashAsBase64String('ODBC diagnostic comparison v1', CandidateSecret, 2)) then
            exit(RedactedTok);
        StartIndex := 1;
        while StartIndex <= StrLen(Message) do begin
            MatchLength := 0;
            // Scan the complete value: stored secrets may themselves exceed the diagnostic limit.
            // HMAC equality compares secret keys without obtaining their plaintext or length.
            for EndIndex := StrLen(Message) downto StartIndex do
                if MatchLength = 0 then begin
                    Candidate := CopyStr(Message, StartIndex, EndIndex - StartIndex + 1);
                    CandidateSecret := Candidate;
                    if Fingerprints.Contains(Cryptography.GenerateHashAsBase64String('ODBC diagnostic comparison v1', CandidateSecret, 2)) then
                        MatchLength := EndIndex - StartIndex + 1;
                end;
            if MatchLength > 0 then begin
                Result += RedactedTok;
                StartIndex += MatchLength;
            end else begin
                Result += CopyStr(Message, StartIndex, 1);
                StartIndex += 1;
            end;
        end;
        exit(Result);
    end;

    local procedure MaxScanLength(): Integer
    begin
        exit(256);
    end;

    [NonDebuggable]
    local procedure AddFingerprint(Value: SecretText; var Fingerprints: List of [Text])
    var
        Cryptography: Codeunit System.Security.Encryption."Cryptography Management";
    begin
        if not Value.IsEmpty() then
            Fingerprints.Add(Cryptography.GenerateHashAsBase64String('ODBC diagnostic comparison v1', Value, 2));
    end;

    /// <summary>Encrypts the connection string while retaining SecretText protection through the wire boundary.</summary>
    /// <param name="Source">Source with base64 AES key and vector.</param>
    /// <returns>AES-CBC/PKCS7 ciphertext as SecretText.</returns>
    [NonDebuggable]
    procedure EncryptConnection(Source: Record "ODBC Source ori"): SecretText
    var
        Cipher: Codeunit System.Security.Encryption."Rijndael Cryptography";
    begin
        Cipher.InitRijndaelProvider();
        Cipher.SetBlockSize(128);
        Cipher.SetCipherMode('CBC');
        Cipher.SetPaddingMode('PKCS7');
        Cipher.SetEncryptionData(GetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::AesKey), Source."AES Vector");
        exit(Cipher.Encrypt(GetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString)));
    end;

    local procedure StorageKey(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"): Text
    begin
        exit(StrSubstNo(KeyTok, DelChr(Format(OwnerId), '=', '{}'), SecretKind.AsInteger()));
    end;

    var
        SafeDiagnosticErr: Label 'The ODBC request failed. The agent diagnostic contained sensitive or oversized content.', Comment = 'is-IS=ODBC-beiðni mistókst. Greining miðlarans innihélt viðkvæmt eða of stórt efni.';
        KeyTok: Label 'ODBC-%1-%2', Locked = true;
        ReenterConnectionErr: Label 'Set the connection string of this ODBC source again (action Set connection string). Local SQL Agent 1.0.53 or later needs it sealed in the v2 envelope.', Comment = 'is-IS=Settu tengistreng þessarar ODBC-uppsprettu aftur (aðgerðin Setja tengistreng). Local SQL Agent 1.0.53 eða nýrri þarf hann innsiglaðan í v2-umgjörðinni.';
        ChunkedConnectionTok: Label 'ODBC-CHUNKS-V1', Locked = true;
        ConnectionLimitErr: Label 'The connection string must not exceed 1000 characters.', Comment = 'is-IS=Tengistrengurinn má ekki vera lengri en 1000 stafir.';
        RedactedTok: Label '[redacted]', Locked = true;
}
