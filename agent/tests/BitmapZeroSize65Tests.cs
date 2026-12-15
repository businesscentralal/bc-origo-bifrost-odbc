using System.Buffers.Binary;
using System.Text;
using Origo.Bifrost.Odbc.Agent;
using Xunit;

public sealed class BitmapZeroSize65Tests
{
    // Synthetic 1x1 BMP: zero file size, complete DIB and one padded 24-bit row.
    private static byte[] Bitmap(int dibSize = 40, int width = 1, int height = 1, ushort bpp = 24)
    {
        int stride = (int)(((long)width * bpp + 31) / 32 * 4);
        byte[] data = new byte[14 + dibSize + stride * height];
        data[0] = (byte)'B';
        data[1] = (byte)'M';
        U32(data, 10, (uint)(14 + dibSize));
        U32(data, 14, (uint)dibSize);
        if (dibSize == 12)
        {
            U16(data, 18, (ushort)width);
            U16(data, 20, (ushort)height);
            U16(data, 22, 1);
            U16(data, 24, bpp);
        }
        else
        {
            I32(data, 18, width);
            I32(data, 22, height);
            U16(data, 26, 1);
            U16(data, 28, bpp);
        }
        return data;
    }

    private static void U16(byte[] data, int offset, ushort value) =>
        BinaryPrimitives.WriteUInt16LittleEndian(data.AsSpan(offset, 2), value);
    private static void U32(byte[] data, int offset, uint value) =>
        BinaryPrimitives.WriteUInt32LittleEndian(data.AsSpan(offset, 4), value);
    private static void I32(byte[] data, int offset, int value) =>
        BinaryPrimitives.WriteInt32LittleEndian(data.AsSpan(offset, 4), value);

    private static void Rejected(byte[] data)
    {
        var cell = BlobDecoder.Decode(data, "binary");
        Assert.Null(cell.ContentType);
        Assert.Equal(data.Length, cell.Bytes);
        Assert.Equal(Convert.ToBase64String(data), cell.Base64);
        Assert.Equal("raw", cell.Encoding);
    }

    [Theory]
    [InlineData(12)]
    [InlineData(40)]
    [InlineData(52)]
    [InlineData(56)]
    [InlineData(64)]
    [InlineData(108)]
    [InlineData(124)]
    public void Scenario_AC02_ZeroSizeValidBmpBinaryMode(int dibSize)
    {
        byte[] data = Bitmap(dibSize);
        var cell = BlobDecoder.Decode(data, "binary");
        Assert.Equal("image/bmp", cell.ContentType);
        Assert.Equal("binary", cell.Kind);
        Assert.Equal("raw", cell.Encoding);
        Assert.Equal(data.Length, cell.Bytes);
        Assert.Equal(Convert.ToBase64String(data), cell.Base64);
    }

    [Fact]
    public void Scenario_AC03_ZeroSizeValidBmpNavCompressedAuto()
    {
        byte[] data = Bitmap();
        var cell = BlobDecoder.Decode(BlobEncoding34Tests.Compress(data), null);
        Assert.Equal("image/bmp", cell.ContentType);
        Assert.Equal("binary", cell.Kind);
        Assert.Equal("nav-compressed+raw", cell.Encoding);
        Assert.Equal(data.Length, cell.Bytes);
        Assert.Equal(Convert.ToBase64String(data), cell.Base64);
    }

    [Theory]
    [InlineData(6)]
    [InlineData(8)]
    public void Scenario_AC04_ZeroSizeReservedNonZero(int offset)
    {
        byte[] data = Bitmap();
        U16(data, offset, 1);
        Rejected(data);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(13)]
    [InlineData(41)]
    [InlineData(uint.MaxValue)]
    public void Scenario_AC05_ZeroSizeUnknownDibSize(uint dibSize)
    {
        byte[] data = Bitmap();
        U32(data, 14, dibSize);
        Rejected(data);
    }

    [Fact]
    public void Scenario_AC06_ZeroSizeDibPastData()
    {
        byte[] data = Bitmap();
        U32(data, 14, 124);
        Rejected(data);
    }

    [Theory]
    [InlineData(12, 22)]
    [InlineData(40, 26)]
    public void Scenario_AC07_ZeroSizePlanesNotOne(int dibSize, int offset)
    {
        byte[] data = Bitmap(dibSize);
        U16(data, offset, 2);
        Rejected(data);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(2)]
    [InlineData(15)]
    [InlineData(64)]
    [InlineData(ushort.MaxValue)]
    public void Scenario_AC08_ZeroSizeBadBpp(ushort bpp)
    {
        foreach (int dib in new[] { 12, 40 })
        {
            byte[] data = Bitmap(dib);
            U16(data, dib == 12 ? 24 : 28, bpp);
            Rejected(data);
        }
    }

    [Theory]
    [InlineData(12)]
    [InlineData(40)]
    public void Scenario_AC09_ZeroSizeWidthZero(int dibSize)
    {
        byte[] data = Bitmap(dibSize);
        if (dibSize == 12) U16(data, 18, 0); else I32(data, 18, 0);
        Rejected(data);
    }

    [Theory]
    [InlineData(12)]
    [InlineData(40)]
    public void Scenario_AC10_ZeroSizeHeightZero(int dibSize)
    {
        byte[] data = Bitmap(dibSize);
        if (dibSize == 12) U16(data, 20, 0); else I32(data, 22, 0);
        Rejected(data);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(53)]
    public void Scenario_AC11_ZeroSizeOffsetInsideHeaders(uint pixelOffset)
    {
        byte[] data = Bitmap();
        U32(data, 10, pixelOffset);
        Rejected(data);
    }

    [Theory]
    [InlineData(58)]
    [InlineData(59)]
    [InlineData(uint.MaxValue)]
    public void Scenario_AC12_ZeroSizeOffsetOutsideData(uint pixelOffset)
    {
        byte[] data = Bitmap();
        U32(data, 10, pixelOffset);
        Rejected(data);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(3)]
    public void Scenario_AC13_ZeroSizePixelsPastData(uint compression)
    {
        byte[] data = Bitmap();
        U32(data, 30, compression);
        Rejected(data[..^1]);
    }

    [Fact]
    public void Scenario_AC14_ZeroSizeTruncated()
    {
        byte[] data = Bitmap();
        // Every boundary inside the file header, the DIB-size field and the declared DIB.
        for (int length = 1; length < 54; length++)
            Rejected(data[..length]);
        var empty = BlobDecoder.Decode([], "binary");
        Assert.Equal("empty", empty.Kind);
        Assert.Null(empty.ContentType);
    }

    [Theory]
    [InlineData("BM")]
    [InlineData("BMW 320i þjónusta")]
    [InlineData("BM ordinary text long enough to contain apparent header fields")]
    public void Scenario_AC15_BmTextStaysText(string text)
    {
        var cell = BlobDecoder.Decode(Encoding.UTF8.GetBytes(text), null);
        Assert.Equal("text", cell.Kind);
        Assert.Equal(text, cell.Text);
        Assert.Null(cell.ContentType);
    }

    [Theory]
    [InlineData(1)]
    [InlineData(57)]
    [InlineData(59)]
    [InlineData(uint.MaxValue)]
    public void Scenario_AC16_WrongNonZeroSizeRejected(uint fileSize)
    {
        byte[] data = Bitmap();
        U32(data, 2, fileSize);
        Rejected(data);
    }

    [Fact]
    public void Scenario_AC17_RejectedZeroSizeBytesUnchanged()
    {
        byte[] data = Bitmap();
        U16(data, 8, 1);
        Rejected(data);
        var cell = BlobDecoder.Decode(BlobEncoding34Tests.Compress(data), "binary");
        Assert.Null(cell.ContentType);
        Assert.Equal(Convert.ToBase64String(data), cell.Base64);
        Assert.Equal(data.Length, cell.Bytes);
        Assert.Equal("nav-compressed+raw", cell.Encoding);
    }

    [Theory]
    [InlineData(int.MinValue, 1)]
    [InlineData(1, int.MinValue)]
    [InlineData(int.MinValue, int.MinValue)]
    [InlineData(int.MaxValue, int.MaxValue)]
    public void Scenario_AC13_ExtremeDimensionsDoNotOverflow(int width, int height)
    {
        byte[] data = Bitmap(bpp: 32);
        I32(data, 18, width);
        I32(data, 22, height);
        Rejected(data);
    }

    [Theory]
    [InlineData(1, -1)]
    [InlineData(-1, 1)]
    [InlineData(-1, -1)]
    public void Scenario_AC02_SignedDimensionsUseAbsoluteRowSize(int width, int height)
    {
        byte[] data = Bitmap();
        I32(data, 18, width);
        I32(data, 22, height);
        Assert.Equal("image/bmp", BlobDecoder.Decode(data, "binary").ContentType);
    }

    [Theory]
    [InlineData(32768, 1)]
    [InlineData(1, 32768)]
    public void Scenario_AC02_CoreDimensionsAreUnsigned(int width, int height) =>
        Assert.Equal("image/bmp", BlobDecoder.Decode(Bitmap(12, width, height), "binary").ContentType);

    [Theory]
    [InlineData(1)]
    [InlineData(4)]
    [InlineData(8)]
    [InlineData(16)]
    [InlineData(24)]
    [InlineData(32)]
    public void Scenario_AC02_SupportedBitDepths(ushort bpp) =>
        Assert.Equal("image/bmp", BlobDecoder.Decode(Bitmap(bpp: bpp), null).ContentType);

    [Theory]
    [InlineData(54, true)]
    [InlineData(53, false)]
    [InlineData(58, false)]
    [InlineData(59, false)]
    public void Scenario_AC11_AC12_CompressionExemptsOnlyRowFit(uint pixelOffset, bool accepted)
    {
        byte[] data = Bitmap();
        I32(data, 22, 100);
        U32(data, 30, 1);
        U32(data, 10, pixelOffset);
        Assert.Equal(accepted ? "image/bmp" : null, BlobDecoder.Decode(data, "binary").ContentType);
    }
}
