using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Origo.Bifrost.Odbc.Agent;

/// <summary>Opt-in query policy. Column keys are exact SQL result names, including aliases.</summary>
public sealed class BlobDecoding
{
    static BlobDecoding() => Encoding.RegisterProvider(CodePagesEncodingProvider.Instance);
    public string? Mode { get; set; }
    public int? CodePage { get; set; }
    public Dictionary<string, BlobColumn> Columns { get; set; } = new(StringComparer.Ordinal);

    public void Validate()
    {
        if (Mode is not (null or "none" or "auto" or "listed") || Columns == null ||
            Columns.Any(column => column.Value == null || column.Value.Format is not ("text" or "binarywriter-text" or "binary")))
            throw new InvalidOperationException("Invalid blobDecoding policy.");
        ValidateCodePage(CodePage);
        foreach (var column in Columns.Values) ValidateCodePage(column.CodePage);
    }

    private static void ValidateCodePage(int? value)
    {
        if (value is int codePage)
            try { _ = TextEncoding(codePage); }
            catch (ArgumentException) { throw new InvalidOperationException("Unsupported blobDecoding codePage."); }
            catch (NotSupportedException) { throw new InvalidOperationException("Unsupported blobDecoding codePage."); }
    }

    internal static Encoding TextEncoding(int codePage)
    {
        if (codePage is < 1 or > 65535) throw new ArgumentOutOfRangeException(nameof(codePage));
        return Encoding.GetEncoding(codePage, EncoderFallback.ExceptionFallback, DecoderFallback.ExceptionFallback);
    }

    public bool Includes(string column) => Mode == "auto" || Mode == "listed" && Columns.ContainsKey(column);
}

/// <summary>A column format, optionally overriding the query code page.</summary>
[JsonConverter(typeof(BlobColumnConverter))]
public sealed record BlobColumn(string Format, int? CodePage = null)
{
    public static implicit operator BlobColumn(string format) => new(format);
}

/// <summary>Accepts the original string format and the strict object format.</summary>
public sealed class BlobColumnConverter : JsonConverter<BlobColumn>
{
    public override BlobColumn Read(ref Utf8JsonReader reader, Type type, JsonSerializerOptions options)
    {
        if (reader.TokenType == JsonTokenType.String) return new(reader.GetString()!);
        using var document = JsonDocument.ParseValue(ref reader);
        var value = document.RootElement;
        if (value.ValueKind != JsonValueKind.Object ||
            value.EnumerateObject().Any(p => p.Name is not ("format" or "codePage")) ||
            !value.TryGetProperty("format", out var format) || format.ValueKind != JsonValueKind.String)
            throw new JsonException("Invalid blobDecoding column.");
        int? codePage = null;
        if (value.TryGetProperty("codePage", out var number))
        {
            if (number.ValueKind != JsonValueKind.Number || !number.TryGetInt32(out int parsed))
                throw new JsonException("Invalid blobDecoding column codePage.");
            codePage = parsed;
        }
        return new(format.GetString()!, codePage);
    }

    public override void Write(Utf8JsonWriter writer, BlobColumn value, JsonSerializerOptions options)
    {
        if (value.CodePage == null) { writer.WriteStringValue(value.Format); return; }
        writer.WriteStartObject();
        writer.WriteString("format", value.Format);
        writer.WriteNumber("codePage", value.CodePage.Value);
        writer.WriteEndObject();
    }
}

/// <summary>A decoded cell. Null database values remain JSON null; zero-length bytes are empty.</summary>
public sealed record BlobCell(string Kind, string Encoding, int Bytes,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] string? Text = null,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] string? Base64 = null,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] string? ContentType = null);

public static class BlobDecoder
{
    private static readonly UTF8Encoding Utf8 = new(false, true);
    private static readonly byte[] NavHeader = [0x02, 0x45, 0x7d, 0x5b];

    // Bound inflation before allocating a large output; the ordinary transport bound is also
    // applied to serialized decoded cells by Database.ReadRows.
    public static BlobCell Decode(byte[] original, string? format, int maxBytes = Settings.MaxBytes / 2, int? codePage = null)
    {
        byte[] data = original;
        string prefix = "";
        if (data.AsSpan().StartsWith(NavHeader))
        {
            try
            {
                if (data.Length == NavHeader.Length)
                    return Binary(original, "nav-compression-invalid");
                using var input = new DeflateInput(data);
                using var inflater = new DeflateStream(input, CompressionMode.Decompress);
                using var output = new MemoryStream();
                byte[] buffer = new byte[8192];
                int count;
                while ((count = inflater.Read(buffer)) > 0)
                {
                    if (output.Length + count > maxBytes)
                        return Binary(original, "nav-compression-limit-exceeded");
                    output.Write(buffer, 0, count);
                }
                data = output.ToArray();
                prefix = "nav-compressed+";
            }
            catch (InvalidDataException) { return Binary(original, "nav-compression-invalid"); }
            catch (IOException) { return Binary(original, "nav-compression-invalid"); }
        }
        if (data.Length == 0)
            return new BlobCell("empty", prefix + "raw", 0);
        if (format == "binary")
            return Binary(data, prefix + "raw");
        if (format == "binarywriter-text")
            return TryBinaryWriter(data, out string note)
                ? new BlobCell("text", prefix + "binarywriter-utf8", data.Length, note)
                : Binary(data, prefix + "binarywriter-invalid");
        if (format == "text")
            return TryText(data, out string text, out string textEncoding, codePage)
                ? new BlobCell("text", prefix + textEncoding, data.Length, text)
                : Binary(data, prefix + textEncoding + "-invalid");
        // Recognized binary formats must not become OEM text after the UTF-8 fallback.
        if (ContentType(data) != null) return Binary(data, prefix + "raw");
        if (!HasBom(data) && TryBinaryWriter(data, out string autoNote))
            return new BlobCell("text", prefix + "binarywriter-utf8", data.Length, autoNote);
        if (TryText(data, out string autoText, out string autoEncoding, codePage) && MostlyPrintable(autoText))
            return new BlobCell("text", prefix + autoEncoding, data.Length, autoText);
        return Binary(data, prefix + "raw");
    }

    // DeflateStream accepts EOF before its final block by returning partial output.
    // Throw if the inflater asks for more input after the physical end instead, so a
    // truncated NAV value falls back to its original bytes rather than partial text.
    private sealed class DeflateInput(byte[] data) : MemoryStream(data, NavHeader.Length, data.Length - NavHeader.Length, false)
    {
        public override int Read(byte[] buffer, int offset, int count)
        {
            if (count > 0 && Position == Length) throw new InvalidDataException("Incomplete Deflate stream.");
            return base.Read(buffer, offset, count);
        }
        public override int Read(Span<byte> buffer)
        {
            if (buffer.Length > 0 && Position == Length) throw new InvalidDataException("Incomplete Deflate stream.");
            return base.Read(buffer);
        }
    }

    private static bool HasBom(ReadOnlySpan<byte> data) =>
        data.StartsWith(new byte[] { 0xef, 0xbb, 0xbf }) ||
        data.StartsWith(new byte[] { 0xff, 0xfe }) || data.StartsWith(new byte[] { 0xfe, 0xff });

    private static bool TryText(ReadOnlySpan<byte> data, out string text, out string encoding, int? codePage)
    {
        Encoding selected;
        if (data.StartsWith(new byte[] { 0xef, 0xbb, 0xbf }))
        {
            selected = Utf8; encoding = "utf8"; data = data[3..];
        }
        else if (data.StartsWith(new byte[] { 0xff, 0xfe }))
        {
            selected = new UnicodeEncoding(false, false, true); encoding = "utf16le"; data = data[2..];
        }
        else if (data.StartsWith(new byte[] { 0xfe, 0xff }))
        {
            selected = new UnicodeEncoding(true, false, true); encoding = "utf16be"; data = data[2..];
        }
        else if (codePage is int explicitCodePage)
        {
            selected = BlobDecoding.TextEncoding(explicitCodePage);
            encoding = explicitCodePage == 65001 ? "utf8" : "codepage-" + explicitCodePage.ToString(System.Globalization.CultureInfo.InvariantCulture);
        }
        else
        {
            try { text = Utf8.GetString(data); encoding = "utf8"; return true; }
            catch (DecoderFallbackException) { }
            selected = BlobDecoding.TextEncoding(850); encoding = "codepage-850";
        }
        try { text = selected.GetString(data); return true; }
        catch (DecoderFallbackException) { text = ""; return false; }
    }

    private static bool TryBinaryWriter(byte[] data, out string text)
    {
        text = "";
        uint length = 0;
        for (int index = 0; index < Math.Min(5, data.Length); index++)
        {
            byte value = data[index];
            // BinaryWriter uses a signed Int32 length, with at most 3 bits in byte five.
            if (index == 4 && value > 7)
                return false;
            length |= (uint)(value & 0x7f) << (index * 7);
            if ((value & 0x80) == 0)
            {
                if (length != data.Length - index - 1) return false;
                try { text = Utf8.GetString(data.AsSpan(index + 1)); return true; }
                catch (DecoderFallbackException) { return false; }
            }
        }
        return false;
    }

    private static bool MostlyPrintable(string text)
    {
        int count = 0, printable = 0;
        foreach (var rune in text.EnumerateRunes())
        {
            count++;
            if (!Rune.IsControl(rune) || rune.Value is 9 or 10 or 13)
                printable++;
        }
        return count == 0 || printable * 100L >= count * 95L;
    }

    private static BlobCell Binary(byte[] data, string encoding) =>
        new("binary", encoding, data.Length, Base64: Convert.ToBase64String(data), ContentType: ContentType(data));

    private static string? ContentType(ReadOnlySpan<byte> data)
    {
        if (data.StartsWith(new byte[] { 137, 80, 78, 71, 13, 10, 26, 10 })) return "image/png";
        if (data.StartsWith(new byte[] { 255, 216, 255 })) return "image/jpeg";
        if (data.StartsWith("GIF87a"u8) || data.StartsWith("GIF89a"u8)) return "image/gif";
        // The two-letter signature also starts ordinary text (for example "BMW").
        // Preserve exact-size recognition; NAV also writes structurally valid BMPs with size zero.
        if (data.Length >= 14 && data.StartsWith("BM"u8))
        {
            uint fileSize = BinaryPrimitives.ReadUInt32LittleEndian(data[2..6]);
            if (fileSize == data.Length) return "image/bmp";
            if (fileSize == 0 && data.Length >= 18 &&
                BinaryPrimitives.ReadUInt16LittleEndian(data[6..8]) == 0 &&
                BinaryPrimitives.ReadUInt16LittleEndian(data[8..10]) == 0)
            {
                uint dibSize = BinaryPrimitives.ReadUInt32LittleEndian(data[14..18]);
                if (dibSize is 12 or 40 or 52 or 56 or 64 or 108 or 124 && 14L + dibSize <= data.Length)
                {
                    bool core = dibSize == 12;
                    long width = core ? BinaryPrimitives.ReadUInt16LittleEndian(data[18..20])
                        : BinaryPrimitives.ReadInt32LittleEndian(data[18..22]);
                    long height = core ? BinaryPrimitives.ReadUInt16LittleEndian(data[20..22])
                        : BinaryPrimitives.ReadInt32LittleEndian(data[22..26]);
                    ushort planes = BinaryPrimitives.ReadUInt16LittleEndian(core ? data[22..24] : data[26..28]);
                    ushort bpp = BinaryPrimitives.ReadUInt16LittleEndian(core ? data[24..26] : data[28..30]);
                    uint pixelOffset = BinaryPrimitives.ReadUInt32LittleEndian(data[10..14]);
                    if (width != 0 && height != 0 && planes == 1 && bpp is 1 or 4 or 8 or 16 or 24 or 32 &&
                        pixelOffset >= 14L + dibSize && pixelOffset < data.Length)
                    {
                        uint compression = core ? 0 : BinaryPrimitives.ReadUInt32LittleEndian(data[30..34]);
                        // Widen before Abs; divide the available bytes to avoid stride * height overflow.
                        long stride = ((Math.Abs(width) * bpp + 31) / 32) * 4;
                        if (compression is not (0 or 3) || stride <= (data.Length - pixelOffset) / Math.Abs(height))
                            return "image/bmp";
                    }
                }
            }
        }
        if (data.StartsWith("%PDF-"u8)) return "application/pdf";
        if (data.StartsWith("PK\u0003\u0004"u8) || data.StartsWith("PK\u0005\u0006"u8) || data.StartsWith("PK\u0007\u0008"u8)) return "application/zip";
        return null;
    }
}
