using System.Data;
using System.Data.Odbc;
using System.IO.Compression;
using System.Text;
using System.Text.Json;
using Origo.Bifrost.Odbc.Agent;
using Xunit;

public sealed class BlobDecodingTests
{
    // Fixed wire fixtures, independent of the implementation under test.
    private static readonly byte[] Note = Convert.FromHexString("0648656C6C6F21");
    private static readonly byte[] CompressedNote = Convert.FromHexString("02457D5B63F348CDC9C9570400");
    private static readonly byte[] CompressedText = Convert.FromHexString("02457D5BF348CDC9C9570400");
    private static readonly byte[] Png = Convert.FromHexString("89504E470D0A1A0A0000000D");

    [Theory]
    [InlineData("en-US")]
    [InlineData("is-IS")]
    public void FixedNavAndBinaryWriterFixturesDecodeExactly(string culture)
    {
        using var scope = new CultureScope(culture);
        foreach (string? format in new string?[] { null, "binarywriter-text" })
        {
            Assert.Equal("Hello!", BlobDecoder.Decode(Note, format).Text);
            var compressed = BlobDecoder.Decode(CompressedNote, format);
            Assert.Equal("Hello!", compressed.Text);
            Assert.Equal("nav-compressed+binarywriter-utf8", compressed.Encoding);
            Assert.Equal(Note.Length, compressed.Bytes);
        }
        foreach (string? format in new string?[] { null, "text" })
        {
            Assert.Equal("Hello!", BlobDecoder.Decode(CompressedText, format).Text);
            Assert.Equal("Halló Ísland\r\n", BlobDecoder.Decode(Encoding.UTF8.GetBytes("Halló Ísland\r\n"), format).Text);
        }
    }

    [Fact]
    public void BinaryWriterMultibyteLengthIsBytesAndRequiresExactRemainder()
    {
        string note = new('ð', 150);
        using var stream = new MemoryStream();
        using (var writer = new BinaryWriter(stream, Encoding.UTF8, true)) writer.Write(note);
        Assert.Equal(note, BlobDecoder.Decode(stream.ToArray(), "binarywriter-text").Text);
        foreach (string hex in new[] { "044142", "014142", "808080808001", "FFFFFFFF0F", "01FF" })
        {
            byte[] bad = Convert.FromHexString(hex);
            var cell = BlobDecoder.Decode(bad, "binarywriter-text");
            Assert.Equal("binary", cell.Kind);
            Assert.Equal(Convert.ToBase64String(bad), cell.Base64);
            Assert.Contains("invalid", cell.Encoding);
        }
    }

    [Theory]
    [InlineData("89504E470D0A1A0A", "image/png")]
    [InlineData("FFD8FF00", "image/jpeg")]
    [InlineData("47494638396100", "image/gif")]
    [InlineData("424D0E0000000000000000000000", "image/bmp")]
    [InlineData("255044462D00", "application/pdf")]
    [InlineData("504B030400", "application/zip")]
    public void ExplicitBinaryDetectsOnlySupportedMagic(string hex, string contentType)
    {
        byte[] data = Convert.FromHexString(hex);
        var result = BlobDecoder.Decode(data, "binary");
        Assert.Equal("binary", result.Kind);
        Assert.Equal(contentType, result.ContentType);
        Assert.Equal(data.Length, result.Bytes);
        Assert.Equal(Convert.ToBase64String(data), result.Base64);
    }

    [Fact]
    public void CorruptUnknownEmptyAndInvalidUtf8AreSafe()
    {
        Assert.Equal("empty", BlobDecoder.Decode([], null).Kind);
        Assert.Equal("", BlobDecoder.Decode([0], "binarywriter-text").Text);
        Assert.Equal("image/png", BlobDecoder.Decode(Png, null).ContentType);
        Assert.Equal("raw", BlobDecoder.Decode([0xff, 0xfe, 0x00], null).Encoding);
        Assert.Equal("utf16le-invalid", BlobDecoder.Decode([0xff, 0xfe, 0x00], "text").Encoding);
        foreach (string hex in new[] { "02457D5B", "02457D5BFF", "02457D5BF348CD", "02457D5B63F348CDC9C95704" })
            Assert.Equal("nav-compression-invalid", BlobDecoder.Decode(Convert.FromHexString(hex), null).Encoding);
        Assert.Equal("binary", BlobDecoder.Decode([0, 1, 2, 3], null).Kind);
        Assert.Equal("Hello!", BlobDecoder.Decode(Convert.FromHexString("EFBBBF48656C6C6F21"), "text").Text);
    }

    [Fact]
    public void InflationIsBoundedAndFallsBackToOriginalBytes()
    {
        using var compressed = new MemoryStream();
        compressed.Write(Convert.FromHexString("02457D5B"));
        using (var deflater = new DeflateStream(compressed, CompressionLevel.Optimal, true))
            deflater.Write(new byte[10000]);
        byte[] wire = compressed.ToArray();
        Assert.Equal("empty", BlobDecoder.Decode(Convert.FromHexString("02457D5B0300"), null).Kind);
        var result = BlobDecoder.Decode(wire, null, 100);
        Assert.Equal("nav-compression-limit-exceeded", result.Encoding);
        Assert.Equal(Convert.ToBase64String(wire), result.Base64);
        Assert.Equal(wire.Length, result.Bytes);
        Assert.Equal("text", BlobDecoder.Decode(CompressedText, "text", 6).Kind);
        Assert.Equal("nav-compression-limit-exceeded", BlobDecoder.Decode(CompressedText, "text", 5).Encoding);
    }

    [Theory]
    [InlineData("none", false, false)]
    [InlineData("auto", true, true)]
    [InlineData("listed", true, false)]
    public void PolicyModesRespectAliasesAndNeverGuessListedFormats(string mode, bool selected, bool other)
    {
        var policy = new BlobDecoding { Mode = mode, Columns = new() { ["Alias"] = "binary" } };
        policy.Validate();
        Assert.Equal(selected, policy.Includes("Alias"));
        Assert.Equal(other, policy.Includes("Other"));
        Assert.Equal(other, policy.Includes("alias"));
        Assert.Equal("binary", BlobDecoder.Decode(Note, "binary").Kind);
        Assert.Equal("binary", BlobDecoder.Decode(Encoding.UTF8.GetBytes("plain"), "binarywriter-text").Kind);
    }

    [Fact]
    public void ReadRowsChangesOnlyOdbcBinaryAndLeavesDefaultWireIdentical()
    {
        var table = new DataTable();
        table.Columns.Add("Alias", typeof(byte[]));
        table.Columns.Add("Other", typeof(byte[]));
        table.Columns.Add("Text", typeof(string));
        table.Columns.Add("Id", typeof(int));
        table.Rows.Add(Note, Png, "Hello!", 7);
        table.Rows.Add(DBNull.Value, Array.Empty<byte>(), "", 0);
        // DataTableReader has no ODBC provider metadata: no bytes may be guessed as a binary column.
        using var plain = table.CreateDataReader();
        string baseline = JsonSerializer.Serialize(Database.ReadRows(plain, 10), Protocol.Json);
        using var none = table.CreateDataReader();
        Assert.Equal(baseline, JsonSerializer.Serialize(Database.ReadRows(none, 10, new() { Mode = "none", CodePage = 850 }), Protocol.Json));
        using var auto = table.CreateDataReader();
        using var result = JsonDocument.Parse(JsonSerializer.Serialize(Database.ReadRows(auto, 10, new() { Mode = "auto" }), Protocol.Json));
        Assert.Equal(Convert.ToBase64String(Note), result.RootElement.GetProperty("rows")[0].GetProperty("Alias").GetString());
        Assert.Equal("supported", result.RootElement.GetProperty("blobDecoding").GetString());
    }

    [Theory]
    [InlineData("auto")]
    [InlineData("listed")]
    public void ProviderReportedBinaryCellsDecodeAndNonBinaryColumnsStayTyped(string mode)
    {
        var table = new DataTable();
        table.Columns.Add("Alias", typeof(byte[]));
        table.Columns.Add("Other", typeof(byte[]));
        table.Columns.Add("Text", typeof(string));
        table.Columns.Add("Id", typeof(int));
        table.Rows.Add(CompressedNote, Png, "literal text", 7);
        table.Rows.Add(DBNull.Value, Array.Empty<byte>(), "", 0);
        using var reader = new ProviderReader(table);
        var policy = new BlobDecoding { Mode = mode, Columns = new() { ["Alias"] = "binarywriter-text" } };
        using var result = JsonDocument.Parse(JsonSerializer.Serialize(Database.ReadRows(reader, 10, policy), Protocol.Json));
        var rows = result.RootElement.GetProperty("rows");
        Assert.Equal("Hello!", rows[0].GetProperty("Alias").GetProperty("text").GetString());
        Assert.Equal("literal text", rows[0].GetProperty("Text").GetString());
        Assert.Equal(7, rows[0].GetProperty("Id").GetInt32());
        Assert.Equal(JsonValueKind.Null, rows[1].GetProperty("Alias").ValueKind);
        if (mode == "auto")
        {
            Assert.Equal("image/png", rows[0].GetProperty("Other").GetProperty("contentType").GetString());
            Assert.Equal("empty", rows[1].GetProperty("Other").GetProperty("kind").GetString());
        }
        else
        {
            Assert.Equal(Convert.ToBase64String(Png), rows[0].GetProperty("Other").GetString());
            Assert.Equal("", rows[1].GetProperty("Other").GetString());
        }
    }

    [Fact]
    public void QuerySourceCodePageReachesBinaryColumnDecoder()
    {
        var table = new DataTable();
        table.Columns.Add("Legacy", typeof(byte[]));
        table.Rows.Add(Convert.FromHexString("02457D5B7B7E61E21400"));
        using var reader = new ProviderReader(table);
        using var result = JsonDocument.Parse(JsonSerializer.Serialize(Database.ReadRows(reader, 1,
            new() { Mode = "listed", CodePage = 850, Columns = new() { ["Legacy"] = "text" } }), Protocol.Json));
        var cell = result.RootElement.GetProperty("rows")[0].GetProperty("Legacy");
        Assert.Equal("þðæö", cell.GetProperty("text").GetString());
        Assert.Equal("nav-compressed+codepage-850", cell.GetProperty("encoding").GetString());
    }

    [Theory]
    [InlineData(false, null)]
    [InlineData(true, null)]
    [InlineData(false, 861)]
    [InlineData(true, 861)]
    public void AC5_MixedColumnsUseTheirOwnCodePage(bool compressed, int? queryCodePage)
    {
        var table = new DataTable();
        foreach (string name in new[] { "Windows", "Oem", "Other", "Raw" }) table.Columns.Add(name, typeof(byte[]));
        byte[] windows = compressed ? BlobEncoding34Tests.Compress(BlobEncoding34Tests.Windows) : BlobEncoding34Tests.Windows;
        byte[] oem = compressed ? BlobEncoding34Tests.Compress(BlobEncoding34Tests.Oem) : BlobEncoding34Tests.Oem;
        table.Rows.Add(windows, oem, Convert.FromHexString("958C9194"), oem);
        using var reader = new ProviderReader(table);
        var policy = new BlobDecoding { Mode = "listed", CodePage = queryCodePage,
            Columns = new() { ["Windows"] = new("text", 1252), ["Oem"] = new("text", 850), ["Other"] = "text" } };
        policy.Validate();
        using var result = JsonDocument.Parse(JsonSerializer.Serialize(Database.ReadRows(reader, 1, policy), Protocol.Json));
        var row = result.RootElement.GetProperty("rows")[0];
        Assert.Equal(BlobEncoding34Tests.Icelandic, row.GetProperty("Windows").GetProperty("text").GetString());
        Assert.Equal(BlobEncoding34Tests.Icelandic, row.GetProperty("Oem").GetProperty("text").GetString());
        string prefix = compressed ? "nav-compressed+" : "";
        Assert.Equal(prefix + "codepage-1252", row.GetProperty("Windows").GetProperty("encoding").GetString());
        Assert.Equal(prefix + "codepage-850", row.GetProperty("Oem").GetProperty("encoding").GetString());
        Assert.Equal("codepage-" + (queryCodePage ?? 850), row.GetProperty("Other").GetProperty("encoding").GetString());
        if (queryCodePage == 861) Assert.Equal("þðæö", row.GetProperty("Other").GetProperty("text").GetString());
        Assert.Equal(Convert.ToBase64String(oem), row.GetProperty("Raw").GetString());
    }

    [Theory]
    [InlineData("NAV")]
    [InlineData("BC")]
    public void Scenario_AC07_AgentModelessPolicyIsAuto(string databaseKind)
    {
        var request = JsonSerializer.Deserialize<Request>("""{"blobDecoding":{"codePage":1252}}""", Protocol.Json)!;
        Assert.Null(request.BlobDecoding!.Mode);
        request.BlobDecoding.Validate();
        var policy = new DatabaseInfo { DatabaseKind = databaseKind }.DecodingPolicy(request.BlobDecoding)!;
        Assert.Equal("auto", policy.Mode);
        Assert.Equal(1252, policy.CodePage);
        Assert.Null(request.BlobDecoding.Mode);
    }

    [Theory]
    [InlineData("NAV")]
    [InlineData("BC")]
    public void Scenario_AC08_AgentModelessPolicyDecodes1252(string databaseKind)
    {
        var request = JsonSerializer.Deserialize<Request>("""{"blobDecoding":{"codePage":1252}}""", Protocol.Json)!;
        var policy = new DatabaseInfo { DatabaseKind = databaseKind }.DecodingPolicy(request.BlobDecoding)!;
        var table = new DataTable();
        table.Columns.Add("Note", typeof(byte[]));
        table.Rows.Add(BlobEncoding34Tests.Windows);
        using var reader = new ProviderReader(table);
        using var result = JsonDocument.Parse(JsonSerializer.Serialize(Database.ReadRows(reader, 1, policy), Protocol.Json));
        var cell = result.RootElement.GetProperty("rows")[0].GetProperty("Note");
        Assert.Equal("text", cell.GetProperty("kind").GetString());
        Assert.Equal(BlobEncoding34Tests.Icelandic, cell.GetProperty("text").GetString());
        Assert.Equal("codepage-1252", cell.GetProperty("encoding").GetString());
        Assert.Equal("supported", result.RootElement.GetProperty("blobDecoding").GetString());
    }

    [Fact]
    public void ModelessPolicyWithoutDatabaseInfoKeepsRawCellsAndNoSupportedStatus()
    {
        var policy = JsonSerializer.Deserialize<BlobDecoding>("""{"codePage":1252,"columns":{"Note":"text"}}""", Protocol.Json)!;
        policy.Validate();
        Assert.False(policy.Includes("Note"));
        var table = new DataTable();
        table.Columns.Add("Note", typeof(byte[]));
        table.Rows.Add(BlobEncoding34Tests.Windows);
        using var reader = new ProviderReader(table);
        using var result = JsonDocument.Parse(JsonSerializer.Serialize(Database.ReadRows(reader, 1, policy), Protocol.Json));
        Assert.Equal(Convert.ToBase64String(BlobEncoding34Tests.Windows), result.RootElement.GetProperty("rows")[0].GetProperty("Note").GetString());
        Assert.False(result.RootElement.TryGetProperty("blobDecoding", out _));
    }

    // IDataReader fixture with explicit ODBC metadata. No binary guesses from runtime values.
    private sealed class ProviderReader(DataTable table) : IDataReader
    {
        private readonly DataTableReader inner = table.CreateDataReader();
        public DataTable GetSchemaTable()
        {
            var schema = inner.GetSchemaTable();
            if (!schema.Columns.Contains("ProviderType")) schema.Columns.Add("ProviderType", typeof(int));
            foreach (DataRow row in schema.Rows)
                row["ProviderType"] = (int)((Type)row["DataType"] == typeof(byte[]) ? OdbcType.VarBinary : OdbcType.VarChar);
            return schema;
        }
        public object this[int i] => inner[i];
        public object this[string name] => inner[name];
        public int Depth => inner.Depth;
        public bool IsClosed => inner.IsClosed;
        public int RecordsAffected => inner.RecordsAffected;
        public int FieldCount => inner.FieldCount;
        public void Close() => inner.Close();
        public void Dispose() => inner.Dispose();
        public bool NextResult() => inner.NextResult();
        public bool Read() => inner.Read();
        public bool GetBoolean(int i) => inner.GetBoolean(i);
        public byte GetByte(int i) => inner.GetByte(i);
        public long GetBytes(int i, long offset, byte[]? buffer, int bufferOffset, int length) => inner.GetBytes(i, offset, buffer, bufferOffset, length);
        public char GetChar(int i) => inner.GetChar(i);
        public long GetChars(int i, long offset, char[]? buffer, int bufferOffset, int length) => inner.GetChars(i, offset, buffer, bufferOffset, length);
        public IDataReader GetData(int i) => inner.GetData(i);
        public string GetDataTypeName(int i) => inner.GetDataTypeName(i);
        public DateTime GetDateTime(int i) => inner.GetDateTime(i);
        public decimal GetDecimal(int i) => inner.GetDecimal(i);
        public double GetDouble(int i) => inner.GetDouble(i);
        public Type GetFieldType(int i) => inner.GetFieldType(i);
        public float GetFloat(int i) => inner.GetFloat(i);
        public Guid GetGuid(int i) => inner.GetGuid(i);
        public short GetInt16(int i) => inner.GetInt16(i);
        public int GetInt32(int i) => inner.GetInt32(i);
        public long GetInt64(int i) => inner.GetInt64(i);
        public string GetName(int i) => inner.GetName(i);
        public int GetOrdinal(string name) => inner.GetOrdinal(name);
        public string GetString(int i) => inner.GetString(i);
        public object GetValue(int i) => inner.GetValue(i);
        public int GetValues(object[] values) => inner.GetValues(values);
        public bool IsDBNull(int i) => inner.IsDBNull(i);
    }

    [Theory]
    [InlineData("{\"mode\":\"bad\"}")]
    [InlineData("{\"mode\":\"auto\",\"columns\":{\"Note\":\"guess\"}}")]
    [InlineData("{\"columns\":null}")]
    public void InvalidPolicyIsRefused(string json) =>
        Assert.Throws<InvalidOperationException>(() => JsonSerializer.Deserialize<BlobDecoding>(json, Protocol.Json)!.Validate());

    private sealed class CultureScope : IDisposable
    {
        private readonly System.Globalization.CultureInfo previous = System.Globalization.CultureInfo.CurrentCulture;
        public CultureScope(string culture) => System.Globalization.CultureInfo.CurrentCulture = new(culture);
        public void Dispose() => System.Globalization.CultureInfo.CurrentCulture = previous;
    }
}
