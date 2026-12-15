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
        SetSecret(OwnerId, SecretKind, Value, 0);
    end;

    /// <summary>Stores a secret together with its character count, so response redaction does bounded work.</summary>
    /// <remarks>The count is not a secret. A SecretText cannot report its own length, so callers that know it pass it here; without it (0) redaction falls back to the complete scan. This overload does not store a scan hash, so each window of this length is still hashed. Callers that still hold the text use the Text overload, which stores the scan hash.</remarks>
    /// <param name="OwnerId">SystemId of the setup record that owns the secret.</param>
    /// <param name="SecretKind">Which secret of the record.</param>
    /// <param name="Value">The secret value.</param>
    /// <param name="ValueLength">Number of characters of the value, or 0 when unknown.</param>
    procedure SetSecret(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"; Value: SecretText; ValueLength: Integer)
    begin
        if Value.IsEmpty() then begin
            DeleteSecret(OwnerId, SecretKind);
            exit;
        end;
        if SecretKind = SecretKind::ConnectionString then
            DeleteConnectionChunks(OwnerId);
        IsolatedStorage.Set(StorageKey(OwnerId, SecretKind), Value, DataScope::Company);
        // A previous scan hash belongs to the previous value. Drop it before the Text overload stores a new one.
        ClearFingerprint(OwnerId, SecretKind);
        StoreLength(OwnerId, SecretKind, ValueLength);
        InvalidateDatabaseInfo(OwnerId, SecretKind);
    end;

    /// <summary>Stores a secret from text the caller already holds, with its character count and a non-secret scan hash.</summary>
    /// <remarks>The scan hash is a polynomial fingerprint of the characters. It is not reversible and it is not the secret. Redaction uses it only to skip HMAC work; every hit is still confirmed by HMAC. Re-enter a secret on its card to record the hash.</remarks>
    /// <param name="OwnerId">SystemId of the setup record that owns the secret.</param>
    /// <param name="SecretKind">Which secret of the record.</param>
    /// <param name="Value">The secret value.</param>
    [NonDebuggable]
    procedure SetSecret(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"; Value: Text)
    var
        Secret: SecretText;
    begin
        if Value = '' then begin
            DeleteSecret(OwnerId, SecretKind);
            exit;
        end;
        Secret := Value;
        SetSecret(OwnerId, SecretKind, Secret, StrLen(Value));
        StoreFingerprint(OwnerId, SecretKind, ScanHash(Value));
    end;

    local procedure StoreLength(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"; ValueLength: Integer)
    begin
        if ValueLength > 0 then
            IsolatedStorage.Set(LengthKey(OwnerId, SecretKind), Format(ValueLength, 0, 9), DataScope::Company)
        else begin
            if IsolatedStorage.Contains(LengthKey(OwnerId, SecretKind), DataScope::Company) then
                IsolatedStorage.Delete(LengthKey(OwnerId, SecretKind), DataScope::Company);
            ClearFingerprint(OwnerId, SecretKind);
        end;
    end;

    local procedure LengthKey(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"): Text
    begin
        exit(StorageKey(OwnerId, SecretKind) + '-L');
    end;

    [NonDebuggable]
    local procedure GetLength(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"): Integer
    var
        Stored: Text;
        ValueLength: Integer;
    begin
        if not IsolatedStorage.Get(LengthKey(OwnerId, SecretKind), DataScope::Company, Stored) then
            exit(0);
        if not Evaluate(ValueLength, Stored, 9) then
            exit(0);
        exit(ValueLength);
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
        StoreLength(OwnerId, SecretKind, 0);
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
            StoreLength(OwnerId, SecretKind, 0);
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
        StoreLength(OwnerId, Enum::"ODBC Secret Kind ori"::ConnectionString, StrLen(Value));
        StoreFingerprint(OwnerId, Enum::"ODBC Secret Kind ori"::ConnectionString, ScanHash(Value));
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
        StoreLength(OwnerId, Enum::"ODBC Secret Kind ori"::EnvelopeKey, StrLen(Value));
        StoreFingerprint(OwnerId, Enum::"ODBC Secret Kind ori"::EnvelopeKey, ScanHash(Value));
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

    /// <summary>Removes every exact stored secret from a value.</summary>
    /// <remarks>
    /// When every configured secret has a length, work is one rolling scan hash per secret plus an HMAC only where that hash hits, and one whole-value HMAC.
    /// A length stored without a scan hash (SecretText overload, or a secret saved before this change) still costs one HMAC per window of that length.
    /// A secret stored without a length (three-argument SetSecret, or set before #50) keeps the complete earlier scan: at most StrLen*(StrLen+1)/2 HMACs, so no length is missed.
    /// Re-enter such a secret on its card to record the length and the scan hash. Matching is still HMAC equality; no secret is unwrapped. The scan hash is not a secret.
    /// </remarks>
    [NonDebuggable]
    local procedure RemoveSecrets(Source: Record "ODBC Source ori"; Message: Text): Text
    var
        Fingerprints: List of [Text];
        SecretLengths: List of [Integer];
        SecretScans: List of [Integer];
        UnknownLength: Boolean;
    begin
        if Message = '' then
            exit(Message);
        CollectFingerprints(Source, Fingerprints, SecretLengths, SecretScans, UnknownLength);
        exit(RemoveWithFingerprints(Message, Fingerprints, SecretLengths, SecretScans, UnknownLength));
    end;

    [NonDebuggable]
    local procedure CollectFingerprints(Source: Record "ODBC Source ori"; var Fingerprints: List of [Text]; var SecretLengths: List of [Integer]; var SecretScans: List of [Integer]; var UnknownLength: Boolean)
    var
        Relay: Record "ODBC Relay Connection ori";
        Blob: Record "ODBC Blob Container ori";
        Kind: Enum "ODBC Secret Kind ori";
        Ordinal: Integer;
    begin
        Clear(Fingerprints);
        Clear(SecretLengths);
        Clear(SecretScans);
        UnknownLength := false;
        foreach Ordinal in Kind.Ordinals() do begin
            Kind := Enum::"ODBC Secret Kind ori".FromInteger(Ordinal);
            AddFingerprint(Source.SystemId, Kind, Fingerprints, SecretLengths, SecretScans, UnknownLength);
            if Relay.Get(Source."Relay Connection Code") then
                AddFingerprint(Relay.SystemId, Kind, Fingerprints, SecretLengths, SecretScans, UnknownLength);
            if Blob.Get(Source."Blob Container Code") then
                AddFingerprint(Blob.SystemId, Kind, Fingerprints, SecretLengths, SecretScans, UnknownLength);
        end;
        OnAfterCollectFingerprints(Source.SystemId);
    end;

    [NonDebuggable]
    local procedure RemoveWithFingerprints(Message: Text; Fingerprints: List of [Text]; SecretLengths: List of [Integer]; SecretScans: List of [Integer]; UnknownLength: Boolean): Text
    begin
        if Message = '' then
            exit(Message);
        if Fingerprints.Count() = 0 then
            exit(Message);
        // A value that is exactly a stored secret of any length is always removed.
        if MatchesFingerprint(Message, Fingerprints) then
            exit(RedactedTok);
        if UnknownLength then
            exit(RemoveUnknownLengthSecrets(Message, Fingerprints));
        exit(RemoveKnownLengthSecrets(Message, Fingerprints, SecretLengths, SecretScans));
    end;

    [NonDebuggable]
    local procedure MatchesFingerprint(Value: Text; Fingerprints: List of [Text]): Boolean
    var
        Cryptography: Codeunit System.Security.Encryption."Cryptography Management";
        CandidateSecret: SecretText;
    begin
        CandidateSecret := Value;
        exit(Fingerprints.Contains(Cryptography.GenerateHashAsBase64String(ComparisonTok, CandidateSecret, 2)));
    end;

    /// <summary>Loads the fingerprints, lengths and scan hashes of the source, its relay connection and its blob container once into this instance (issue 70).</summary>
    /// <remarks>The instance keeps HMAC fingerprints, lengths and non-secret scan hashes only, never a secret value. Load again for another source or a new response.</remarks>
    /// <param name="Source">Source whose secrets must be removed from the response.</param>
    [NonDebuggable]
    internal procedure LoadFingerprints(Source: Record "ODBC Source ori")
    begin
        CollectFingerprints(Source, LoadedFingerprints, LoadedLengths, LoadedScans, LoadedUnknownLength);
        LoadedSourceId := Source.SystemId;
        FingerprintsLoaded := true;
    end;

    /// <summary>Loads the fingerprints of the source unless this instance already holds them for that source.</summary>
    /// <param name="Source">Source whose secrets must be removed from the response.</param>
    [NonDebuggable]
    internal procedure EnsureFingerprints(Source: Record "ODBC Source ori")
    begin
        if FingerprintsLoaded and (LoadedSourceId = Source.SystemId) then
            exit;
        LoadFingerprints(Source);
    end;

    /// <summary>Same result as RedactValue, using the fingerprints loaded by LoadFingerprints.</summary>
    /// <param name="Value">Data value returned by the agent.</param>
    /// <returns>The value with each exact stored secret replaced by [redacted].</returns>
    [NonDebuggable]
    internal procedure RedactLoaded(Value: Text): Text
    begin
        exit(RemoveWithFingerprints(Value, LoadedFingerprints, LoadedLengths, LoadedScans, LoadedUnknownLength));
    end;

    /// <summary>Whole-value check only, using the loaded fingerprints: one HMAC, no embedded-window scan. Used for the base64 value of an agent-decoded binary cell (issue 70, option A).</summary>
    /// <param name="Value">base64 value of a decoded binary cell.</param>
    /// <returns>[redacted] when the whole value equals a stored secret, otherwise the value unchanged.</returns>
    [NonDebuggable]
    internal procedure RedactWholeLoaded(Value: Text): Text
    begin
        if (Value = '') or (LoadedFingerprints.Count() = 0) then
            exit(Value);
        if MatchesFingerprint(Value, LoadedFingerprints) then
            exit(RedactedTok);
        exit(Value);
    end;

    /// <summary>Scan work that RedactLoaded spends on a value with the loaded fingerprints, in characters x distinct secret lengths.</summary>
    /// <remarks>StrLen x distinct stored lengths; StrLen x (StrLen + 1) / 2 while a secret has no stored length (complete scan); 0 without secrets. Saturates at the BigInteger range.</remarks>
    /// <param name="Value">Value that would get the embedded scan.</param>
    /// <returns>The scan work of the value.</returns>
    internal procedure ScanWork(Value: Text): BigInteger
    var
        Distinct: List of [Integer];
        SecretLength: Integer;
        ValueLength: BigInteger;
    begin
        if LoadedFingerprints.Count() = 0 then
            exit(0);
        ValueLength := StrLen(Value);
        if LoadedUnknownLength then
            exit(ValueLength * (ValueLength + 1) div 2);
        foreach SecretLength in LoadedLengths do
            if not Distinct.Contains(SecretLength) then
                Distinct.Add(SecretLength);
        exit(ValueLength * Distinct.Count());
    end;

    /// <summary>Raised each time the secrets of a source are read to build fingerprints. Test seam for issue 70 AC07; carries no secret.</summary>
    /// <param name="SourceId">SystemId of the source.</param>
    [InternalEvent(false)]
    local procedure OnAfterCollectFingerprints(SourceId: Guid)
    begin
    end;

    /// <summary>Complete scan used only while a secret has no stored length. Longest match at each index, then that match is consumed.</summary>
    [NonDebuggable]
    local procedure RemoveUnknownLengthSecrets(Message: Text; Fingerprints: List of [Text]): Text
    var
        Cryptography: Codeunit System.Security.Encryption."Cryptography Management";
        Builder: TextBuilder;
        StartIndex: Integer;
        CopiedUpTo: Integer;
        WindowLength: Integer;
        MatchLength: Integer;
        MessageLength: Integer;
        CandidateSecret: SecretText;
    begin
        MessageLength := StrLen(Message);
        StartIndex := 1;
        CopiedUpTo := 0;
        while StartIndex <= MessageLength do begin
            MatchLength := 0;
            WindowLength := MessageLength - StartIndex + 1;
            while (MatchLength = 0) and (WindowLength > 0) do begin
                CandidateSecret := CopyStr(Message, StartIndex, WindowLength);
                if Fingerprints.Contains(Cryptography.GenerateHashAsBase64String(ComparisonTok, CandidateSecret, 2)) then
                    MatchLength := WindowLength;
                WindowLength -= 1;
            end;
            if MatchLength > 0 then begin
                Builder.Append(CopyStr(Message, CopiedUpTo + 1, StartIndex - CopiedUpTo - 1));
                Builder.Append(RedactedTok);
                StartIndex += MatchLength;
                CopiedUpTo := StartIndex - 1;
            end else
                StartIndex += 1;
        end;
        if CopiedUpTo = 0 then
            exit(Message);
        Builder.Append(CopyStr(Message, CopiedUpTo + 1));
        exit(Builder.ToText());
    end;

    /// <summary>Length-bounded scan. A stored scan hash skips the HMAC unless the rolling hash hits; a length without a scan hash still hashes every fitting window.</summary>
    [NonDebuggable]
    local procedure RemoveKnownLengthSecrets(Message: Text; Fingerprints: List of [Text]; SecretLengths: List of [Integer]; SecretScans: List of [Integer]): Text
    var
        Cryptography: Codeunit System.Security.Encryption."Cryptography Management";
        Builder: TextBuilder;
        Order: List of [Integer];
        RollHash: List of [Integer];
        RollPower: List of [Integer];
        StartIndex: Integer;
        CopiedUpTo: Integer;
        MatchLength: Integer;
        MessageLength: Integer;
        Position: Integer;
        SecretIndex: Integer;
        SecretLength: Integer;
        WindowHashValue: Integer;
        CandidateSecret: SecretText;
    begin
        MessageLength := StrLen(Message);
        Order := LongestFirst(SecretLengths);
        StartIndex := 1;
        CopiedUpTo := 0;
        LoadRolls(Message, StartIndex, SecretLengths, RollHash, RollPower);
        while StartIndex <= MessageLength do begin
            MatchLength := 0;
            for Position := 1 to Order.Count() do begin
                SecretIndex := Order.Get(Position);
                SecretLength := SecretLengths.Get(SecretIndex);
                if (MatchLength > 0) and (SecretLength <= MatchLength) then
                    break;
                WindowHashValue := RollHash.Get(SecretIndex);
                if WindowHashValue < 0 then
                    continue;
                if (SecretScans.Get(SecretIndex) >= 0) and (WindowHashValue <> SecretScans.Get(SecretIndex)) then
                    continue;
                CandidateSecret := CopyStr(Message, StartIndex, SecretLength);
                if Fingerprints.Contains(Cryptography.GenerateHashAsBase64String(ComparisonTok, CandidateSecret, 2)) then
                    MatchLength := SecretLength;
            end;
            if MatchLength > 0 then begin
                Builder.Append(CopyStr(Message, CopiedUpTo + 1, StartIndex - CopiedUpTo - 1));
                Builder.Append(RedactedTok);
                StartIndex += MatchLength;
                CopiedUpTo := StartIndex - 1;
                LoadRolls(Message, StartIndex, SecretLengths, RollHash, RollPower);
            end else begin
                AdvanceRolls(Message, StartIndex, SecretLengths, RollPower, RollHash);
                StartIndex += 1;
            end;
        end;
        if CopiedUpTo = 0 then
            exit(Message);
        Builder.Append(CopyStr(Message, CopiedUpTo + 1));
        exit(Builder.ToText());
    end;

    local procedure LongestFirst(SecretLengths: List of [Integer]) Order: List of [Integer]
    var
        Index: Integer;
        Position: Integer;
        SecretLength: Integer;
    begin
        for Index := 1 to SecretLengths.Count() do begin
            SecretLength := SecretLengths.Get(Index);
            Position := Order.Count() + 1;
            while Position > 1 do
                if SecretLengths.Get(Order.Get(Position - 1)) < SecretLength then
                    Position -= 1
                else
                    break;
            if Position > Order.Count() then
                Order.Add(Index)
            else
                Order.Insert(Position, Index);
        end;
    end;

    [NonDebuggable]
    local procedure LoadRolls(Message: Text; StartIndex: Integer; SecretLengths: List of [Integer]; var RollHash: List of [Integer]; var RollPower: List of [Integer])
    var
        Index: Integer;
        SecretLength: Integer;
        MessageLength: Integer;
    begin
        Clear(RollHash);
        Clear(RollPower);
        MessageLength := StrLen(Message);
        for Index := 1 to SecretLengths.Count() do begin
            SecretLength := SecretLengths.Get(Index);
            RollPower.Add(WindowPower(SecretLength));
            if (SecretLength > 0) and (StartIndex > 0) and (StartIndex + SecretLength - 1 <= MessageLength) then
                RollHash.Add(WindowHash(Message, StartIndex, SecretLength))
            else
                RollHash.Add(-1);
        end;
    end;

    [NonDebuggable]
    local procedure AdvanceRolls(Message: Text; StartIndex: Integer; SecretLengths: List of [Integer]; RollPower: List of [Integer]; var RollHash: List of [Integer])
    var
        Index: Integer;
        SecretLength: Integer;
        MessageLength: Integer;
        Hash: Integer;
    begin
        MessageLength := StrLen(Message);
        for Index := 1 to SecretLengths.Count() do begin
            Hash := RollHash.Get(Index);
            if Hash < 0 then
                continue;
            SecretLength := SecretLengths.Get(Index);
            if StartIndex + SecretLength > MessageLength then
                RollHash.Set(Index, -1)
            else
                RollHash.Set(Index, RollHashForward(Hash, CharacterCode(Message, StartIndex), CharacterCode(Message, StartIndex + SecretLength), RollPower.Get(Index)));
        end;
    end;

    local procedure MaxScanLength(): Integer
    begin
        exit(256);
    end;

    [NonDebuggable]
    local procedure AddFingerprint(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"; var Fingerprints: List of [Text]; var SecretLengths: List of [Integer]; var SecretScans: List of [Integer]; var UnknownLength: Boolean)
    var
        Cryptography: Codeunit System.Security.Encryption."Cryptography Management";
        Value: SecretText;
        ValueLength: Integer;
    begin
        Value := GetSecret(OwnerId, SecretKind);
        if Value.IsEmpty() then
            exit;
        Fingerprints.Add(Cryptography.GenerateHashAsBase64String(ComparisonTok, Value, 2));
        ValueLength := GetLength(OwnerId, SecretKind);
        SecretLengths.Add(ValueLength);
        SecretScans.Add(GetFingerprint(OwnerId, SecretKind));
        if ValueLength = 0 then
            UnknownLength := true;
    end;

    local procedure StoreFingerprint(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"; ScanHashValue: Integer)
    begin
        IsolatedStorage.Set(FingerprintKey(OwnerId, SecretKind), Format(ScanHashValue, 0, 9), DataScope::Company);
    end;

    local procedure ClearFingerprint(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori")
    begin
        if IsolatedStorage.Contains(FingerprintKey(OwnerId, SecretKind), DataScope::Company) then
            IsolatedStorage.Delete(FingerprintKey(OwnerId, SecretKind), DataScope::Company);
    end;

    local procedure FingerprintKey(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"): Text
    begin
        exit(StorageKey(OwnerId, SecretKind) + '-F');
    end;

    [NonDebuggable]
    local procedure GetFingerprint(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"): Integer
    var
        Stored: Text;
        ScanHashValue: Integer;
    begin
        if not IsolatedStorage.Get(FingerprintKey(OwnerId, SecretKind), DataScope::Company, Stored) then
            exit(-1);
        if not Evaluate(ScanHashValue, Stored, 9) then
            exit(-1);
        exit(ScanHashValue);
    end;

    [NonDebuggable]
    local procedure ScanHash(Value: Text): Integer
    begin
        if Value = '' then
            exit(0);
        exit(WindowHash(Value, 1, StrLen(Value)));
    end;

    [NonDebuggable]
    local procedure WindowHash(Value: Text; StartIndex: Integer; WindowLength: Integer) Hash: Integer
    var
        Offset: Integer;
    begin
        for Offset := 0 to WindowLength - 1 do
            Hash := MixHash(Hash, CharacterCode(Value, StartIndex + Offset));
    end;

    [NonDebuggable]
    local procedure CharacterCode(Value: Text; Index: Integer) Code: Integer
    var
        Character: Char;
    begin
        Character := Value[Index];
        Code := Character;
    end;

    local procedure MixHash(Hash: Integer; Code: Integer): Integer
    var
        Wide: BigInteger;
    begin
        Wide := Hash;
        Wide := (Wide * ScanBase()) + Code;
        exit(ModScan(Wide));
    end;

    local procedure RollHashForward(Hash: Integer; OutCode: Integer; InCode: Integer; Power: Integer): Integer
    var
        Wide: BigInteger;
    begin
        Wide := OutCode;
        Wide := Wide * Power;
        Wide := Hash - Wide;
        Wide := ModScan(Wide);
        Wide := (Wide * ScanBase()) + InCode;
        exit(ModScan(Wide));
    end;

    local procedure WindowPower(WindowLength: Integer) Power: Integer
    var
        Step: Integer;
        Wide: BigInteger;
    begin
        Power := 1;
        for Step := 2 to WindowLength do begin
            Wide := Power;
            Wide := Wide * ScanBase();
            Power := ModScan(Wide);
        end;
    end;

    local procedure ModScan(Value: BigInteger) Result: Integer
    var
        Modulus: BigInteger;
    begin
        Modulus := ScanModulus();
        Value := Value mod Modulus;
        if Value < 0 then
            Value += Modulus;
        Result := Value;
    end;

    local procedure ScanBase(): Integer
    begin
        exit(257);
    end;

    local procedure ScanModulus(): BigInteger
    begin
        exit(1000000007);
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
        LoadedFingerprints: List of [Text];
        LoadedLengths: List of [Integer];
        LoadedScans: List of [Integer];
        LoadedUnknownLength: Boolean;
        LoadedSourceId: Guid;
        FingerprintsLoaded: Boolean;
        SafeDiagnosticErr: Label 'The ODBC request failed. The agent diagnostic contained sensitive or oversized content.', Comment = 'is-IS=ODBC-beiðni mistókst. Greining miðlarans innihélt viðkvæmt eða of stórt efni.';
        KeyTok: Label 'ODBC-%1-%2', Locked = true;
        ReenterConnectionErr: Label 'Set the connection string of this ODBC source again (action Set connection string). Local SQL Agent 1.0.53 or later needs it sealed in the v2 envelope.', Comment = 'is-IS=Settu tengistreng þessarar ODBC-uppsprettu aftur (aðgerðin Setja tengistreng). Local SQL Agent 1.0.53 eða nýrri þarf hann innsiglaðan í v2-umgjörðinni.';
        ChunkedConnectionTok: Label 'ODBC-CHUNKS-V1', Locked = true;
        ConnectionLimitErr: Label 'The connection string must not exceed 1000 characters.', Comment = 'is-IS=Tengistrengurinn má ekki vera lengri en 1000 stafir.';
        RedactedTok: Label '[redacted]', Locked = true;
        ComparisonTok: Label 'ODBC diagnostic comparison v1', Locked = true;
}
