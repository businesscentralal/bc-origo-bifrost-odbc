using System.IO.Compression;
using System.Text;
using System.Text.Json;
using Origo.Bifrost.Odbc.Agent;
using Xunit;

public sealed class BlobEncoding34Tests
{
    internal const string Icelandic = "þ ð æ ö á é í ó ú ý Þ Ð Æ Ö Á É Í Ó Ú Ý";
    // Fixed bytes, independently obtained from the OEM 850 mapping, not the decoder under test.
    internal static readonly byte[] Oem = Convert.FromHexString("E720D02091209420A0208220A120A220A320EC20E820D12092209920B5209020D620E020E920ED");
    internal static readonly byte[] Windows = Convert.FromHexString("FE20F020E620F620E120E920ED20F320FA20FD20DE20D020C620D620C120C920CD20D320DA20DD");

    public static IEnumerable<object?[]> TextCases()
    {
        foreach (bool compressed in new[] { false, true })
        foreach (string? format in new string?[] { null, "text" })
        {
            yield return [Oem, Icelandic, "codepage-850", null, compressed, format];
            yield return [Encoding.UTF8.GetBytes(Icelandic + " 😀"), Icelandic + " 😀", "utf8", null, compressed, format];
            yield return [Encoding.ASCII.GetBytes("Plain ASCII"), "Plain ASCII", "utf8", null, compressed, format];
            foreach (var encoding in new Encoding[] { new UTF8Encoding(true), Encoding.Unicode, Encoding.BigEndianUnicode })
            foreach (int? codePage in new int?[] { null, 850, 1252 })
                yield return [encoding.GetPreamble().Concat(encoding.GetBytes(Icelandic)).ToArray(), Icelandic,
                    encoding.CodePage == 65001 ? "utf8" : encoding.CodePage == 1200 ? "utf16le" : "utf16be", codePage, compressed, format];
            yield return [Windows, Icelandic, "codepage-1252", 1252, compressed, format];
            yield return [Oem, Icelandic, "codepage-850", 850, compressed, format];
        }
    }

    [Theory]
    [MemberData(nameof(TextCases))]
    public void AC1_TextUsesBomThenOverrideThenUtf8Or850(byte[] raw, string expected, string encoding, int? codePage, bool compressed, string? format)
    {
        var cell = BlobDecoder.Decode(compressed ? Compress(raw) : raw, format, codePage: codePage);
        Assert.Equal("text", cell.Kind);
        Assert.Equal(expected, cell.Text);
        Assert.Equal((compressed ? "nav-compressed+" : "") + encoding, cell.Encoding);
        Assert.Equal(raw.Length, cell.Bytes);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void AC1_BinaryWriterStaysStrictUtf8WithOverrides(bool compressed)
    {
        using var stream = new MemoryStream();
        using (var writer = new BinaryWriter(stream, Encoding.UTF8, true)) writer.Write(Icelandic + " 😀");
        foreach (string? format in new string?[] { null, "binarywriter-text" })
        {
            var cell = BlobDecoder.Decode(compressed ? Compress(stream.ToArray()) : stream.ToArray(), format, codePage: 1252);
            Assert.Equal(Icelandic + " 😀", cell.Text);
            Assert.Equal((compressed ? "nav-compressed+" : "") + "binarywriter-utf8", cell.Encoding);
        }
        Assert.Equal("binarywriter-invalid", BlobDecoder.Decode([1, 0xff], "binarywriter-text").Encoding);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void AC5_WindowsBytesWithoutOverrideUse850(bool compressed)
    {
        new BlobDecoding().Validate();
        var cell = BlobDecoder.Decode(compressed ? Compress(Windows) : Windows, "text");
        Assert.Equal(Encoding.GetEncoding(850).GetString(Windows), cell.Text);
        Assert.NotEqual(Icelandic, cell.Text);
        Assert.Equal((compressed ? "nav-compressed+" : "") + "codepage-850", cell.Encoding);
    }

    [Theory]
    [InlineData("{}")]
    [InlineData("{\"format\":null}")]
    [InlineData("{\"format\":1}")]
    [InlineData("{\"format\":\"text\",\"codePage\":null}")]
    [InlineData("{\"format\":\"text\",\"codePage\":\"850\"}")]
    [InlineData("{\"format\":\"text\",\"codePage\":850.5}")]
    [InlineData("{\"format\":\"text\",\"unexpected\":true}")]
    [InlineData("[]")]
    public void AC6_MalformedColumnIsRejected(string column) =>
        Assert.Throws<JsonException>(() => Protocol.Parse("{\"blobDecoding\":{\"mode\":\"listed\",\"columns\":{\"Note\":" + column + "}}}"));

    [Theory]
    [InlineData(0)]
    [InlineData(-1)]
    [InlineData(65536)]
    [InlineData(9999)]
    public void AC6_UnsupportedColumnCodePageIsRejected(int codePage) =>
        Assert.Throws<InvalidOperationException>(() => new BlobDecoding { Mode = "listed", Columns = new() { ["Note"] = new("text", codePage) } }.Validate());

    [Fact]
    public void AC6_StringAndObjectPoliciesRoundTrip()
    {
        var policy = Protocol.Parse("{\"blobDecoding\":{\"mode\":\"listed\",\"columns\":{\"Note\":\"binarywriter-text\",\"Description\":{\"format\":\"text\",\"codePage\":1252}}}}").BlobDecoding!;
        policy.Validate();
        var roundTrip = JsonSerializer.Deserialize<BlobDecoding>(JsonSerializer.Serialize(policy, Protocol.Json), Protocol.Json)!;
        Assert.Equal("binarywriter-text", roundTrip.Columns["Note"].Format);
        Assert.Null(roundTrip.Columns["Note"].CodePage);
        Assert.Equal(1252, roundTrip.Columns["Description"].CodePage);
    }

    internal static byte[] Compress(byte[] bytes)
    {
        using var output = new MemoryStream();
        output.Write([0x02, 0x45, 0x7d, 0x5b]);
        using (var deflate = new DeflateStream(output, CompressionLevel.Optimal, true)) deflate.Write(bytes);
        return output.ToArray();
    }
}
