using System.Globalization;
using System.Text.Json;
using Origo.Bifrost.Odbc.Agent;
using Xunit;

public sealed class LegacyCodePageTests
{
    // Fixed NAV 2009 R2 OEM/ANSI bytes, cross-checked independently of the .NET encoder.
    [Theory]
    [InlineData(850, "E7D09194", "02457D5B7B7E61E21400")]
    [InlineData(861, "958C9194", "02457D5B9BDA33710A00")]
    [InlineData(1252, "FEF0E6F6", "02457D5BFBF7E1D93700")]
    public void IcelandicFixturesDecodeWithTheExplicitCodePage(int codePage, string raw, string compressed)
    {
        var previous = CultureInfo.CurrentCulture;
        try
        {
            new BlobDecoding { Mode = "auto", CodePage = codePage }.Validate();
            foreach (string culture in new[] { "en-US", "is-IS" })
            foreach (string? format in new string?[] { null, "text" })
            foreach (string hex in new[] { raw, compressed })
            {
                CultureInfo.CurrentCulture = new(culture);
                var cell = BlobDecoder.Decode(Convert.FromHexString(hex), format, codePage: codePage);
                Assert.Equal("þðæö", cell.Text);
                Assert.Equal(4, cell.Bytes);
                Assert.Equal((hex == compressed ? "nav-compressed+" : "") + "codepage-" + codePage, cell.Encoding);
                Assert.Equal("text", cell.Kind);
            }
        }
        finally { CultureInfo.CurrentCulture = previous; }
    }

    [Fact]
    public void ExplicitCodePageNeverFallsBackToPerValueUtf8Guessing()
    {
        byte[] validUtf8 = Convert.FromHexString("C3B6");
        Assert.Equal("ö", BlobDecoder.Decode(validUtf8, "text").Text);
        var selected = BlobDecoder.Decode(validUtf8, "text", codePage: 1252);
        Assert.Equal("Ã¶", selected.Text);
        Assert.Equal("codepage-1252", selected.Encoding);
        Assert.Equal("ö", BlobDecoder.Decode(Convert.FromHexString("02C3B6"), "binarywriter-text", codePage: 1252).Text);
        Assert.Equal("binary", BlobDecoder.Decode(Convert.FromHexString("E7D09194"), null).Kind);
        Assert.Equal("utf8-invalid", BlobDecoder.Decode(Convert.FromHexString("E7D09194"), "text").Encoding);
    }

    [Fact]
    public void ExplicitCodePageDoesNotChangeBinaryOrUtf8BinaryWriterFormats()
    {
        byte[] png = Convert.FromHexString("89504E470D0A1A0A");
        var binary = BlobDecoder.Decode(png, "binary", codePage: 850);
        Assert.Equal(Convert.ToBase64String(png), binary.Base64);
        Assert.Equal("image/png", binary.ContentType);
        var note = BlobDecoder.Decode(Convert.FromHexString("02C3B6"), null, codePage: 850);
        Assert.Equal("ö", note.Text);
        Assert.Equal("binarywriter-utf8", note.Encoding);
        var failed = BlobDecoder.Decode([0x81], "text", codePage: 932);
        Assert.Equal("binary", failed.Kind);
        Assert.Equal("codepage-932-invalid", failed.Encoding);
        Assert.Equal("gQ==", failed.Base64);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-1)]
    [InlineData(65536)]
    [InlineData(9999)]
    public void UnsupportedOrImplicitSystemCodePageIsRefused(int codePage) =>
        Assert.Throws<InvalidOperationException>(() => new BlobDecoding { Mode = "auto", CodePage = codePage }.Validate());

    [Fact]
    public void RequestCarriesCodePageAsAnIntegerPolicyOption()
    {
        var request = Protocol.Parse("{\"blobDecoding\":{\"mode\":\"listed\",\"codePage\":861,\"columns\":{\"Description\":\"text\"}}}");
        Assert.Equal(861, request.BlobDecoding!.CodePage);
        request.BlobDecoding.Validate();
        Assert.Throws<JsonException>(() => Protocol.Parse("{\"blobDecoding\":{\"mode\":\"auto\",\"codePage\":\"850\"}}"));
    }
}
