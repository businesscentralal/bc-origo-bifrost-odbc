using System.IO.Compression;
using System.Text;
using System.Text.Json.Serialization;

namespace Origo.Bifrost.Odbc.Agent;

/// <summary>Opt-in query policy. Column keys are exact SQL result names, including aliases.</summary>
public sealed class BlobDecoding
{
    static BlobDecoding() => Encoding.RegisterProvider(CodePagesEncodingProvider.Instance);
    public string Mode { get; set; } = "none";
    public int? CodePage { get; set; }
    public Dictionary<string, string> Columns { get; set; } = new(StringComparer.Ordinal);

    public void Validate()
    {
        if (Mode is not ("none" or "auto" or "listed") || Columns == null ||
            Columns.Any(column => column.Value is not ("text" or "binarywriter-text" or "binary")))
            throw new InvalidOperationException("Invalid blobDecoding policy.");
        if (CodePage is int codePage)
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
        string textEncoding = codePage is null or 65001 ? "utf8" : "codepage-" + codePage.Value.ToString(System.Globalization.CultureInfo.InvariantCulture);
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
            return TryText(data, out string text, stripBom: true, codePage: codePage)
                ? new BlobCell("text", prefix + textEncoding, data.Length, text)
                : Binary(data, prefix + textEncoding + "-invalid");
        if (TryBinaryWriter(data, out string autoNote))
            return new BlobCell("text", prefix + "binarywriter-utf8", data.Length, autoNote);
        if (TryText(data, out string autoText, stripBom: true, codePage: codePage) && MostlyPrintable(autoText))
            return new BlobCell("text", prefix + textEncoding, data.Length, autoText);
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

    private static bool TryText(ReadOnlySpan<byte> data, out string text, bool stripBom = false, int? codePage = null)
    {
        try
        {
            if (stripBom && (codePage is null or 65001) && data.StartsWith(new byte[] { 0xef, 0xbb, 0xbf })) data = data[3..];
            text = (codePage is int selected ? BlobDecoding.TextEncoding(selected) : Utf8).GetString(data);
            return true;
        }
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
                return length == data.Length - index - 1 && TryText(data.AsSpan(index + 1), out text);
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
        if (data.StartsWith("BM"u8)) return "image/bmp";
        if (data.StartsWith("%PDF-"u8)) return "application/pdf";
        if (data.StartsWith("PK\u0003\u0004"u8) || data.StartsWith("PK\u0005\u0006"u8) || data.StartsWith("PK\u0007\u0008"u8)) return "application/zip";
        return null;
    }
}
