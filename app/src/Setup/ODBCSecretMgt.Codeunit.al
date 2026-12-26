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

    /// <summary>Stores a secret that the caller holds only as SecretText.</summary>
    /// <remarks>Issue 92: a value stored as SecretText cannot be read back as text in the cloud, so response redaction can only find it with the earlier HMAC scan. The app's own pages use the Text overload. ValueLength is kept for compatibility and is no longer stored.</remarks>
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
        if SecretKind = SecretKind::ConnectionString then begin
            AssertNotWriteSource(OwnerId);
            DeleteConnectionChunks(OwnerId);
        end;
        IsolatedStorage.Set(StorageKey(OwnerId, SecretKind), Value, DataScope::Company);
        ClearSearchKeys(OwnerId, SecretKind);
        InvalidateDatabaseInfo(OwnerId, SecretKind);
    end;

    /// <summary>Stores a secret from text the caller already holds, as text, so response redaction can search for it directly (issue 92).</summary>
    /// <remarks>The value is stored like the agent encryption key and read only inside [NonDebuggable] procedures of this codeunit. A marker key records that the value is readable as text; it is not a secret.</remarks>
    /// <param name="OwnerId">SystemId of the setup record that owns the secret.</param>
    /// <param name="SecretKind">Which secret of the record.</param>
    /// <param name="Value">The secret value.</param>
    [NonDebuggable]
    procedure SetSecret(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"; Value: Text)
    begin
        if Value = '' then begin
            DeleteSecret(OwnerId, SecretKind);
            exit;
        end;
        if SecretKind = SecretKind::ConnectionString then begin
            AssertNotWriteSource(OwnerId);
            DeleteConnectionChunks(OwnerId);
        end;
        IsolatedStorage.Set(StorageKey(OwnerId, SecretKind), Value, DataScope::Company);
        ClearSearchKeys(OwnerId, SecretKind);
        IsolatedStorage.Set(TextMarkerKey(OwnerId, SecretKind), TextMarkerTok, DataScope::Company);
        InvalidateDatabaseInfo(OwnerId, SecretKind);
    end;

    /// <summary>Deletes the length and scan hash an earlier version stored next to a secret (issue 92 no longer writes them) and the text marker.</summary>
    local procedure ClearSearchKeys(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori")
    begin
        if IsolatedStorage.Contains(LengthKey(OwnerId, SecretKind), DataScope::Company) then
            IsolatedStorage.Delete(LengthKey(OwnerId, SecretKind), DataScope::Company);
        if IsolatedStorage.Contains(FingerprintKey(OwnerId, SecretKind), DataScope::Company) then
            IsolatedStorage.Delete(FingerprintKey(OwnerId, SecretKind), DataScope::Company);
        if IsolatedStorage.Contains(TextMarkerKey(OwnerId, SecretKind), DataScope::Company) then
            IsolatedStorage.Delete(TextMarkerKey(OwnerId, SecretKind), DataScope::Company);
    end;

    /// <summary>Whether a length or scan hash of an earlier version is still stored next to the secret. Test seam for issue 92; returns no value.</summary>
    /// <param name="OwnerId">SystemId of the setup record that owns the secret.</param>
    /// <param name="SecretKind">Which secret of the record.</param>
    /// <returns>True when a length or scan hash key exists.</returns>
    internal procedure HasLegacySearchKeys(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"): Boolean
    begin
        exit(IsolatedStorage.Contains(LengthKey(OwnerId, SecretKind), DataScope::Company) or IsolatedStorage.Contains(FingerprintKey(OwnerId, SecretKind), DataScope::Company));
    end;

    local procedure TextMarkerKey(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"): Text
    begin
        exit(StorageKey(OwnerId, SecretKind) + '-T');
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
        ClearSearchKeys(OwnerId, SecretKind);
        InvalidateDatabaseInfo(OwnerId, SecretKind);
    end;

    // The write login stays on the customer's server: a write source uses a database alias on the agent.
    local procedure AssertNotWriteSource(OwnerId: Guid)
    var
        Source: Record "ODBC Source ori";
    begin
        if Source.GetBySystemId(OwnerId) then
            if Source.Purpose = Source.Purpose::Write then
                Error(WriteSourceConnectionErr, Source.Code);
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
            ClearSearchKeys(OwnerId, SecretKind);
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
    /// <returns>The stored agent encryption key text, or empty when missing.</returns>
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
        if Value <> '' then
            AssertNotWriteSource(OwnerId);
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
        ClearSearchKeys(OwnerId, Enum::"ODBC Secret Kind ori"::EnvelopeKey);
        IsolatedStorage.Set(TextMarkerKey(OwnerId, Enum::"ODBC Secret Kind ori"::EnvelopeKey), TextMarkerTok, DataScope::Company);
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
    /// Issue 92: every secret that is stored as text is searched directly with Contains and replaced with Replace, longest secret first.
    /// A secret an earlier version stored as SecretText (relay key or blob secret set before issue 92) cannot be read as text in the cloud;
    /// only such a secret keeps the earlier HMAC scan, so it is still found. Re-enter it on its card to use the direct search.
    /// </remarks>
    [NonDebuggable]
    local procedure RemoveSecrets(Source: Record "ODBC Source ori"; Message: Text): Text
    var
        SecretTexts: List of [Text];
        Fingerprints: List of [Text];
        SecretLengths: List of [Integer];
        SecretScans: List of [Integer];
        UnknownLength: Boolean;
    begin
        if Message = '' then
            exit(Message);
        CollectSecrets(Source, SecretTexts, Fingerprints, SecretLengths, SecretScans, UnknownLength);
        Message := RemoveSecretTexts(Message, SecretTexts);
        Clear(SecretTexts);
        exit(RemoveWithFingerprints(Message, Fingerprints, SecretLengths, SecretScans, UnknownLength));
    end;

    [NonDebuggable]
    local procedure CollectSecrets(Source: Record "ODBC Source ori"; var SecretTexts: List of [Text]; var Fingerprints: List of [Text]; var SecretLengths: List of [Integer]; var SecretScans: List of [Integer]; var UnknownLength: Boolean)
    var
        Relay: Record "ODBC Relay Connection ori";
        Blob: Record "ODBC Blob Container ori";
        Kind: Enum "ODBC Secret Kind ori";
        Ordinal: Integer;
    begin
        Clear(SecretTexts);
        Clear(Fingerprints);
        Clear(SecretLengths);
        Clear(SecretScans);
        UnknownLength := false;
        foreach Ordinal in Kind.Ordinals() do begin
            Kind := Enum::"ODBC Secret Kind ori".FromInteger(Ordinal);
            AddSecret(Source.SystemId, Kind, SecretTexts, Fingerprints, SecretLengths, SecretScans, UnknownLength);
            if Relay.Get(Source."Relay Connection Code") then
                AddSecret(Relay.SystemId, Kind, SecretTexts, Fingerprints, SecretLengths, SecretScans, UnknownLength);
            if Blob.Get(Source."Blob Container Code") then
                AddSecret(Blob.SystemId, Kind, SecretTexts, Fingerprints, SecretLengths, SecretScans, UnknownLength);
        end;
        OnAfterCollectFingerprints(Source.SystemId);
    end;

    /// <summary>Adds one stored secret: as text when it is stored as text, otherwise (earlier SecretText storage) as HMAC fingerprint with its stored length and scan hash.</summary>
    [NonDebuggable]
    local procedure AddSecret(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"; var SecretTexts: List of [Text]; var Fingerprints: List of [Text]; var SecretLengths: List of [Integer]; var SecretScans: List of [Integer]; var UnknownLength: Boolean)
    var
        Value: Text;
    begin
        if not HasSecret(OwnerId, SecretKind) then
            exit;
        if ReadSecretText(OwnerId, SecretKind, Value) then begin
            if Value <> '' then
                InsertLongestFirst(SecretTexts, Value);
            Clear(Value);
            exit;
        end;
        AddFingerprint(OwnerId, SecretKind, Fingerprints, SecretLengths, SecretScans, UnknownLength);
    end;

    /// <summary>Reads a secret as text when it is stored as text: the agent encryption key, a chunked connection string, or a value with the text marker.</summary>
    [NonDebuggable]
    local procedure ReadSecretText(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"; var Value: Text): Boolean
    begin
        Clear(Value);
        if (SecretKind = SecretKind::ConnectionString) and IsolatedStorage.Contains(ConnectionChunkKey(OwnerId, 1), DataScope::Company) then
            exit(TryGetConnectionText(OwnerId, Value));
        // SetEnvelopeKey has always stored text; GetEnvelopeKey reads it as text for sealing.
        if (SecretKind = SecretKind::EnvelopeKey) or IsolatedStorage.Contains(TextMarkerKey(OwnerId, SecretKind), DataScope::Company) then
            exit(IsolatedStorage.Get(StorageKey(OwnerId, SecretKind), DataScope::Company, Value));
        exit(false);
    end;

    [NonDebuggable]
    local procedure InsertLongestFirst(var SecretTexts: List of [Text]; Value: Text)
    var
        Position: Integer;
    begin
        if SecretTexts.Contains(Value) then
            exit;
        Position := 1;
        while Position <= SecretTexts.Count() do begin
            if StrLen(SecretTexts.Get(Position)) < StrLen(Value) then
                break;
            Position += 1;
        end;
        if Position > SecretTexts.Count() then
            SecretTexts.Add(Value)
        else
            SecretTexts.Insert(Position, Value);
    end;

    /// <summary>Direct search: each secret, longest first, is replaced wherever it occurs (issue 92).</summary>
    [NonDebuggable]
    local procedure RemoveSecretTexts(Message: Text; SecretTexts: List of [Text]): Text
    var
        Secret: Text;
    begin
        if Message = '' then
            exit(Message);
        foreach Secret in SecretTexts do
            if Message.Contains(Secret) then
                Message := Message.Replace(Secret, RedactedTok);
        exit(Message);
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

    /// <summary>Loads the secrets of the source, its relay connection and its blob container once into this instance (issues 70 and 92).</summary>
    /// <remarks>Secrets stored as text are kept in a private variable of this instance (the codeunit is not single instance) until ClearLoaded or the end of the message; they are never logged, returned or placed in an error. Secrets stored as SecretText by an earlier version are kept as HMAC fingerprints. Load again for another source or a new response.</remarks>
    /// <param name="Source">Source whose secrets must be removed from the response.</param>
    [NonDebuggable]
    internal procedure LoadFingerprints(Source: Record "ODBC Source ori")
    begin
        CollectSecrets(Source, LoadedTexts, LoadedFingerprints, LoadedLengths, LoadedScans, LoadedUnknownLength);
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

    /// <summary>Clears the loaded secrets of this instance.</summary>
    [NonDebuggable]
    internal procedure ClearLoaded()
    begin
        Clear(LoadedTexts);
        Clear(LoadedFingerprints);
        Clear(LoadedLengths);
        Clear(LoadedScans);
        LoadedUnknownLength := false;
        Clear(LoadedSourceId);
        FingerprintsLoaded := false;
    end;

    /// <summary>Same result as RedactValue, using the secrets loaded by LoadFingerprints.</summary>
    /// <param name="Value">Data value returned by the agent.</param>
    /// <returns>The value with each exact stored secret replaced by [redacted].</returns>
    [NonDebuggable]
    internal procedure RedactLoaded(Value: Text): Text
    begin
        exit(RemoveWithFingerprints(RemoveSecretTexts(Value, LoadedTexts), LoadedFingerprints, LoadedLengths, LoadedScans, LoadedUnknownLength));
    end;

    /// <summary>Whole-value check only, using the loaded fingerprints: one HMAC, no embedded-window scan. Used for the base64 value of an agent-decoded binary cell (issue 70, option A).</summary>
    /// <param name="Value">base64 value of a decoded binary cell.</param>
    /// <returns>[redacted] when the whole value equals a stored secret, otherwise the value unchanged.</returns>
    [NonDebuggable]
    internal procedure RedactWholeLoaded(Value: Text): Text
    begin
        if Value = '' then
            exit(Value);
        if LoadedTexts.Contains(Value) then
            exit(RedactedTok);
        if LoadedFingerprints.Count() = 0 then
            exit(Value);
        if MatchesFingerprint(Value, LoadedFingerprints) then
            exit(RedactedTok);
        exit(Value);
    end;

    /// <summary>Earlier HMAC scan work that RedactLoaded spends on a value, in characters x distinct secret lengths. Only secrets stored as SecretText by an earlier version count; the direct text search of issue 92 is bounded by the result size instead.</summary>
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

    /// <summary>Tells which cards of a source still hold a secret that an earlier version stored as SecretText (issue 102 change 5). Returns no value.</summary>
    /// <param name="Source">Source whose connection string, relay connection and blob container are checked.</param>
    /// <param name="RelayLegacy">True when the relay key is stored as SecretText only.</param>
    /// <param name="BlobLegacy">True when the Blob credential is stored as SecretText only.</param>
    /// <param name="SourceLegacy">True when the connection string is stored as SecretText only.</param>
    [NonDebuggable]
    internal procedure LegacyCards(Source: Record "ODBC Source ori"; var RelayLegacy: Boolean; var BlobLegacy: Boolean; var SourceLegacy: Boolean)
    var
        Relay: Record "ODBC Relay Connection ori";
        Blob: Record "ODBC Blob Container ori";
        Value: Text;
    begin
        RelayLegacy := false;
        BlobLegacy := false;
        SourceLegacy := HasSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString) and not ReadSecretText(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, Value);
        if Relay.Get(Source."Relay Connection Code") then
            RelayLegacy := HasSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey) and not ReadSecretText(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Value);
        if Blob.Get(Source."Blob Container Code") then
            BlobLegacy := HasSecret(Blob.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret) and not ReadSecretText(Blob.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret, Value);
        Clear(Value);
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
        // Length and scan hash are only read: an earlier version stored them next to a SecretText value.
        Fingerprints.Add(Cryptography.GenerateHashAsBase64String(ComparisonTok, Value, 2));
        ValueLength := GetLength(OwnerId, SecretKind);
        SecretLengths.Add(ValueLength);
        SecretScans.Add(GetFingerprint(OwnerId, SecretKind));
        if ValueLength = 0 then
            UnknownLength := true;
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

    local procedure StorageKey(OwnerId: Guid; SecretKind: Enum "ODBC Secret Kind ori"): Text
    begin
        exit(StrSubstNo(KeyTok, DelChr(Format(OwnerId), '=', '{}'), SecretKind.AsInteger()));
    end;

    var
        LoadedTexts: List of [Text];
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
        WriteSourceConnectionErr: Label 'A connection string cannot be stored for the write source %1. Configure a database alias on the agent instead.', Comment = '%1 = source code; is-IS=Ekki er hægt að vista tengistreng fyrir skrifuppsprettuna %1. Stilltu frekar gagnagrunnsalias á miðlaranum.';
        ConnectionLimitErr: Label 'The connection string must not exceed 1000 characters.', Comment = 'is-IS=Tengistrengurinn má ekki vera lengri en 1000 stafir.';
        RedactedTok: Label '[redacted]', Locked = true;
        TextMarkerTok: Label 'text-v1', Locked = true;
        ComparisonTok: Label 'ODBC diagnostic comparison v1', Locked = true;
}
