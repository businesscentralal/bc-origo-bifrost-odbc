namespace Origo.Bifrost.ODBC;

using System.Security.Encryption;
using System.Text;
using System.Utilities;

/// <summary>
/// Builds the Local SQL Agent v2 sealed request envelope: AES-CBC/PKCS7 ciphertext with a random IV, encrypt-then-MAC with HMAC-SHA256.
/// MAC input is "v2", requestId, timestamp, IV and ciphertext, each prefixed with its 4-byte big-endian length.
/// MAC key is HMAC-SHA256(key bytes, "origo-sqlagent-v2-mac"). The key is the agent's Encryption:Key, used as its UTF-8 bytes.
/// </summary>
codeunit 73741285 "ODBC Envelope ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>Seals a statement for a database alias into a complete v2 envelope with a fresh request ID, timestamp and IV.</summary>
    /// <param name="EnvelopeKey">The agent's Encryption:Key (16, 24 or 32 UTF-8 bytes).</param>
    /// <param name="DbAlias">Database alias configured on the agent.</param>
    /// <param name="Query">SQL statement.</param>
    /// <param name="Envelope">Receives v, requestId, timestamp, iv, sealed and mac only.</param>
    procedure Seal(EnvelopeKey: Text; DbAlias: Text; Query: Text; var Envelope: JsonObject)
    var
        Payload: JsonObject;
    begin
        Payload.Add('dbAlias', DbAlias);
        Payload.Add('query', Query);
        Payload.Add('queryFileId', EmptyGuidTok);
        Seal(EnvelopeKey, Payload, Envelope);
    end;

    /// <summary>Seals a complete payload (Local SQL Agent 1.0.53 SealedSqlPayload) into a v2 envelope with a fresh request ID, timestamp and IV.</summary>
    /// <param name="EnvelopeKey">The agent's Encryption:Key (16, 24 or 32 UTF-8 bytes).</param>
    /// <param name="Payload">Payload to seal: dbAlias or connectionString, query, queryFileId and the operation fields.</param>
    /// <param name="Envelope">Receives v, requestId, timestamp, iv, sealed and mac only.</param>
    [NonDebuggable]
    procedure Seal(EnvelopeKey: Text; Payload: JsonObject; var Envelope: JsonObject)
    var
        Plain: Text;
        RequestId: Text;
        CipherText: Text;
        Mac: Text;
        IvBase64: Text;
        Timestamp: Text;
    begin
        RequestId := DelChr(Format(CreateGuid()), '=', '{}');
        Timestamp := UtcTimestamp();
        IvBase64 := RandomIvBase64();
        Payload.WriteTo(Plain);
        SealWith(EnvelopeKey, RequestId, Timestamp, IvBase64, Plain, CipherText, Mac);
        Clear(Envelope);
        Envelope.Add('v', 'v2');
        Envelope.Add('requestId', RequestId);
        Envelope.Add('timestamp', Timestamp);
        Envelope.Add('iv', IvBase64);
        Envelope.Add('sealed', CipherText);
        Envelope.Add('mac', Mac);
    end;

    /// <summary>Encrypts and authenticates a plain text with explicit envelope fields (deterministic; used for known vectors).</summary>
    /// <param name="EnvelopeKey">The agent's Encryption:Key.</param>
    /// <param name="RequestId">Request ID.</param>
    /// <param name="Timestamp">UTC timestamp, yyyy-MM-ddTHH:mm:ssZ.</param>
    /// <param name="IvBase64">Base64 of the 16-byte IV.</param>
    /// <param name="Plain">Plain text to seal.</param>
    /// <param name="CipherText">Base64 ciphertext.</param>
    /// <param name="Mac">Base64 MAC.</param>
    [NonDebuggable]
    procedure SealWith(EnvelopeKey: Text; RequestId: Text; Timestamp: Text; IvBase64: Text; Plain: Text; var CipherText: Text; var Mac: Text)
    var
        Cipher: Codeunit "Rijndael Cryptography";
        KeyBytes: List of [Integer];
        MacKey: List of [Integer];
        Message: List of [Integer];
        KeyBase64: SecretText;
        Encrypted: Text;
    begin
        KeyBytes := KeyToBytes(EnvelopeKey);
        KeyBase64 := BytesToBase64(KeyBytes);
        Cipher.InitRijndaelProvider();
        Cipher.SetBlockSize(128);
        Cipher.SetCipherMode('CBC');
        Cipher.SetPaddingMode('PKCS7');
        Cipher.SetEncryptionData(KeyBase64, IvBase64);
        Encrypted := Cipher.Encrypt(Plain);
        CipherText := Encrypted;

        MacKey := Hmac(KeyBytes, TextToBytes('origo-sqlagent-v2-mac'));
        AddField(Message, TextToBytes('v2'));
        AddField(Message, TextToBytes(RequestId));
        AddField(Message, TextToBytes(Timestamp));
        AddField(Message, Base64ToBytes(IvBase64));
        AddField(Message, Base64ToBytes(CipherText));
        Mac := BytesToBase64(Hmac(MacKey, Message));
    end;

    /// <summary>Checks the key format without exposing it.</summary>
    /// <param name="EnvelopeKey">The agent's Encryption:Key.</param>
    /// <returns>True when the key is 16, 24 or 32 UTF-8 bytes long.</returns>
    [NonDebuggable]
    procedure IsValidKey(EnvelopeKey: Text): Boolean
    var
        Length: Integer;
    begin
        if EnvelopeKey = '' then
            exit(false);
        Length := KeyToBytes(EnvelopeKey).Count();
        exit(Length in [16, 24, 32]);
    end;

    [NonDebuggable]
    local procedure KeyToBytes(EnvelopeKey: Text): List of [Integer]
    begin
        exit(TextToBytes(EnvelopeKey));
    end;

    local procedure UtcTimestamp(): Text
    begin
        // Format 9 (XML) never applies the user's time zone; the value is already UTC.
        exit(CopyStr(Format(CurrentDateTime(), 0, 9), 1, 19) + 'Z');
    end;

    local procedure RandomIvBase64(): Text
    var
        Bytes: List of [Integer];
        Hex: Text;
        Index: Integer;
    begin
        // A GUID keeps 122 random bits (version and variant are fixed); enough for a CBC IV with encrypt-then-MAC.
        Hex := DelChr(Format(CreateGuid()), '=', '{}-');
        for Index := 0 to 15 do
            Bytes.Add(HexValue(Hex[2 * Index + 1]) * 16 + HexValue(Hex[2 * Index + 2]));
        exit(BytesToBase64(Bytes));
    end;

    local procedure HexValue(Digit: Char): Integer
    begin
        if (Digit >= '0') and (Digit <= '9') then
            exit(Digit - '0');
        if (Digit >= 'a') and (Digit <= 'f') then
            exit(Digit - 'a' + 10);
        exit(Digit - 'A' + 10);
    end;

    local procedure AddField(var Message: List of [Integer]; Field: List of [Integer])
    var
        Length: Integer;
        Value: Integer;
    begin
        Length := Field.Count();
        Message.Add(Length div 16777216);
        Message.Add((Length div 65536) mod 256);
        Message.Add((Length div 256) mod 256);
        Message.Add(Length mod 256);
        foreach Value in Field do
            Message.Add(Value);
    end;

    local procedure Hmac(KeyBytes: List of [Integer]; Message: List of [Integer]): List of [Integer]
    var
        Inner: List of [Integer];
        Outer: List of [Integer];
        Padded: List of [Integer];
        Digest: List of [Integer];
        Index: Integer;
        Value: Integer;
    begin
        Padded := KeyBytes;
        if Padded.Count() > 64 then
            Padded := Sha256(Padded);
        while Padded.Count() < 64 do
            Padded.Add(0);
        foreach Value in Padded do
            Inner.Add(BitXor(Value, 54));
        foreach Value in Message do
            Inner.Add(Value);
        Digest := Sha256(Inner);
        foreach Value in Padded do
            Outer.Add(BitXor(Value, 92));
        for Index := 1 to Digest.Count() do
            Outer.Add(Digest.Get(Index));
        exit(Sha256(Outer));
    end;

    local procedure BitXor(A: Integer; B: Integer): Integer
    var
        Bit: Integer;
        Weight: Integer;
        Result: Integer;
    begin
        Weight := 1;
        for Bit := 0 to 7 do begin
            if ((A div Weight) mod 2) <> ((B div Weight) mod 2) then
                Result += Weight;
            Weight *= 2;
        end;
        exit(Result);
    end;

    local procedure Sha256(Bytes: List of [Integer]): List of [Integer]
    var
        Cryptography: Codeunit "Cryptography Management";
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
        Value: Integer;
        ByteValue: Byte;
    begin
        TempBlob.CreateOutStream(OutStr);
        foreach Value in Bytes do begin
            ByteValue := Value;
            OutStr.Write(ByteValue);
        end;
        TempBlob.CreateInStream(InStr);
        exit(HexToBytes(Cryptography.GenerateHash(InStr, 2)));
    end;

    local procedure HexToBytes(Hex: Text): List of [Integer]
    var
        Bytes: List of [Integer];
        Index: Integer;
    begin
        for Index := 0 to (StrLen(Hex) div 2) - 1 do
            Bytes.Add(HexValue(Hex[2 * Index + 1]) * 16 + HexValue(Hex[2 * Index + 2]));
        exit(Bytes);
    end;

    local procedure TextToBytes(Value: Text): List of [Integer]
    var
        Base64: Codeunit "Base64 Convert";
    begin
        if Value = '' then
            exit;
        exit(Base64ToBytes(Base64.ToBase64(Value)));
    end;

    local procedure Base64ToBytes(Value: Text): List of [Integer]
    var
        Base64: Codeunit "Base64 Convert";
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
        Bytes: List of [Integer];
        ByteValue: Byte;
    begin
        TempBlob.CreateOutStream(OutStr);
        Base64.FromBase64(Value, OutStr);
        TempBlob.CreateInStream(InStr);
        while not InStr.EOS() do begin
            InStr.Read(ByteValue);
            Bytes.Add(ByteValue);
        end;
        exit(Bytes);
    end;

    local procedure BytesToBase64(Bytes: List of [Integer]): Text
    var
        Base64: Codeunit "Base64 Convert";
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
        Value: Integer;
        ByteValue: Byte;
    begin
        TempBlob.CreateOutStream(OutStr);
        foreach Value in Bytes do begin
            ByteValue := Value;
            OutStr.Write(ByteValue);
        end;
        TempBlob.CreateInStream(InStr);
        exit(Base64.ToBase64(InStr));
    end;

    var
        EmptyGuidTok: Label '00000000-0000-0000-0000-000000000000', Locked = true;
}
