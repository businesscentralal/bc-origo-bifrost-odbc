using System.Data.Odbc;
using System.Text.Json;
using Origo.Bifrost.Odbc.Agent;
using Xunit;

namespace Bifrost.Odbc.Agent.Tests;

// Runs in the worker's own Linux container with the SQLite ODBC driver installed.
public sealed class SqliteTests : IDisposable
{
    private readonly string path = Path.Combine(Path.GetTempPath(), "XBifrostOdbc-" + Guid.NewGuid().ToString("N") + ".db");
    private readonly Settings settings;

    public SqliteTests()
    {
        string driver = Environment.GetEnvironmentVariable("BIFROST_TEST_SQLITE_DRIVER") ?? "SQLite3";
        string connection = $"Driver={{{driver}}};Database={path}";
        settings = PolicyTests.Settings(connection, connection);
        using var database = new OdbcConnection(connection);
        database.Open();
        using var command = database.CreateCommand();
        command.CommandText = "CREATE TABLE XRows (Id INTEGER PRIMARY KEY, Marker TEXT)";
        command.ExecuteNonQuery();
        command.CommandText = "INSERT INTO XRows VALUES (1, 'XFirst'), (2, 'XSecond'), (3, NULL), (4, 'XFourth')";
        command.ExecuteNonQuery();
        command.CommandText = "CREATE TABLE XDates (Day DATE, Stamp TIMESTAMP)";
        command.ExecuteNonQuery();
        command.CommandText = "INSERT INTO XDates VALUES ('2026-11-25', '2026-11-25 10:11:12')";
        command.ExecuteNonQuery();
    }

    [Theory]
    [InlineData("en-US")]
    [InlineData("is-IS")]
    public void NativeDateAndTimestampMatchBcTypedReaderFormats(string culture)
    {
        var previous = System.Globalization.CultureInfo.CurrentCulture;
        var previousUi = System.Globalization.CultureInfo.CurrentUICulture;
        try
        {
            System.Globalization.CultureInfo.CurrentCulture = new(culture);
            System.Globalization.CultureInfo.CurrentUICulture = new(culture);
            using var result = Run(PolicyTests.Request(settings, sql: "SELECT Day, Stamp FROM XDates", parameters: "[]"));
            var row = result.RootElement.GetProperty("rows")[0];
            Assert.Equal("2026-11-25", row.GetProperty("Day").GetString());
            Assert.Equal("2026-11-25T10:11:12", row.GetProperty("Stamp").GetString());
        }
        finally
        {
            System.Globalization.CultureInfo.CurrentCulture = previous;
            System.Globalization.CultureInfo.CurrentUICulture = previousUi;
        }
    }

    [Theory]
    [InlineData("en-US")]
    [InlineData("is-IS")]
    public void RealOdbcQueryUsesPositionalParametersAndReturnsTypedRows(string culture)
    {
        var previous = System.Globalization.CultureInfo.CurrentCulture;
        var previousUi = System.Globalization.CultureInfo.CurrentUICulture;
        try
        {
            System.Globalization.CultureInfo.CurrentCulture = new(culture);
            System.Globalization.CultureInfo.CurrentUICulture = new(culture);
            var request = PolicyTests.Request(settings, sql: "SELECT Id, Marker FROM XRows WHERE Id = ?", parameters: "[2]");
            using var result = Run(request);
            var rows = result.RootElement.GetProperty("rows");
            Assert.Equal(1, rows.GetArrayLength());
            Assert.Equal(2, rows[0].GetProperty("Id").GetInt32());
            Assert.Equal("XSecond", rows[0].GetProperty("Marker").GetString());
        }
        finally
        {
            System.Globalization.CultureInfo.CurrentCulture = previous;
            System.Globalization.CultureInfo.CurrentUICulture = previousUi;
        }
    }

    [Theory]
    [InlineData("en-US", "auto")]
    [InlineData("is-IS", "auto")]
    [InlineData("en-US", "listed")]
    [InlineData("is-IS", "listed")]
    public void BlobPolicyUsesReportedOdbcTypesAndExactAliases(string culture, string mode)
    {
        var previous = System.Globalization.CultureInfo.CurrentCulture;
        try
        {
            System.Globalization.CultureInfo.CurrentCulture = new(culture);
            using (var connection = new OdbcConnection(settings.ReadOnlyConnection))
            {
                connection.Open();
                using var command = connection.CreateCommand();
                command.CommandText = "CREATE TABLE XBlobs (Note LONGVARBINARY, Picture LONGVARBINARY, Empty LONGVARBINARY, Missing LONGVARBINARY, Marker TEXT)";
                command.ExecuteNonQuery();
                command.CommandText = "INSERT INTO XBlobs VALUES (X'02457D5B63F348CDC9C9570400', X'89504E470D0A1A0A', X'', NULL, 'plain')";
                command.ExecuteNonQuery();
            }
            var request = PolicyTests.Request(settings, sql: "SELECT Note AS Alias, Picture, Empty, Missing, Marker FROM XBlobs", parameters: "[]");
            using var baseline = Run(request);
            Assert.False(baseline.RootElement.TryGetProperty("blobDecoding", out _));
            request.BlobDecoding = JsonSerializer.Deserialize<BlobDecoding>("""{"codePage":1252}""", Protocol.Json);
            using var modeless = Run(request);
            Assert.Equal("disabled for non-NAV/BC database", modeless.RootElement.GetProperty("blobDecoding").GetString());
            Assert.Equal(baseline.RootElement.GetProperty("rows").GetRawText(), modeless.RootElement.GetProperty("rows").GetRawText());
            request.BlobDecoding = new() { Mode = "none" };
            using var none = Run(request);
            Assert.Equal(baseline.RootElement.GetRawText(), none.RootElement.GetRawText());
            request.BlobDecoding = new() { Mode = mode, Columns = new() { ["Alias"] = "binarywriter-text" } };
            using var result = Run(request);
            // SQLite is not NAV/BC: an explicit decoding request must preserve every cell.
            Assert.Equal(baseline.RootElement.GetProperty("rows").GetRawText(), result.RootElement.GetProperty("rows").GetRawText());
            Assert.False(result.RootElement.GetProperty("databaseInfo").GetProperty("navDatabase").GetBoolean());
            Assert.Equal("Other", result.RootElement.GetProperty("databaseInfo").GetProperty("databaseKind").GetString());
            Assert.Equal("disabled for non-NAV/BC database", result.RootElement.GetProperty("blobDecoding").GetString());
            // A stale or forged cache must not override the actual non-SQL-Server driver identity.
            request.DatabaseInfo = new() { DatabaseKind = "NAV", CodePage = 850 };
            using var cached = Run(request);
            Assert.Equal(baseline.RootElement.GetProperty("rows").GetRawText(), cached.RootElement.GetProperty("rows").GetRawText());
            Assert.False(cached.RootElement.GetProperty("databaseInfo").GetProperty("navDatabase").GetBoolean());
            Assert.Equal("disabled for non-NAV/BC database", cached.RootElement.GetProperty("blobDecoding").GetString());
        }
        finally { System.Globalization.CultureInfo.CurrentCulture = previous; }
    }

    [Fact]
    public void InjectionParameterIsDataAndCannotChangeRows()
    {
        var request = PolicyTests.Request(settings, sql: "SELECT Id FROM XRows WHERE Marker = ?", parameters: "[\"X' OR 1=1 --\"]");
        using var result = Run(request);
        Assert.Equal(0, result.RootElement.GetProperty("rows").GetArrayLength());
    }

    [Fact]
    public void RealOdbcRowCapIsEnforcedAndFlagged()
    {
        using var result = Run(PolicyTests.Request(settings, sql: "SELECT Id FROM XRows ORDER BY Id", parameters: "[]"));
        Assert.Equal(3, result.RootElement.GetProperty("rows").GetArrayLength());
        Assert.True(result.RootElement.GetProperty("truncated").GetBoolean());
    }

    [Fact]
    public void RealOdbcCatalogAndIdentityMatchStoryB()
    {
        var request = PolicyTests.Request(settings, "TestConnection", "", "[]");
        using var identity = Run(request);
        Assert.Contains("SQLite", identity.RootElement.GetProperty("dbmsName").GetString()!, StringComparison.OrdinalIgnoreCase);
        Assert.NotEmpty(identity.RootElement.GetProperty("dbmsVersion").GetString()!);
        request.Operation = "GetSchema";
        request.ObjectFilter = "XRows";
        using var schema = Run(request);
        var objects = schema.RootElement.GetProperty("objects");
        Assert.Single(objects.EnumerateArray());
        Assert.Equal("XRows", objects[0].GetProperty("name").GetString());
        Assert.Equal(2, objects[0].GetProperty("columns").GetArrayLength());
    }

    [Fact]
    public void DatabaseRejectsWritesWhenStatementCheckerIsBypassed()
    {
        // Deliberately send a write directly to the engine after enabling the same guard as Database.
        using var connection = new OdbcConnection(settings.ReadOnlyConnection);
        connection.Open();
        Database.ApplyReadOnlyConnectionGuard(connection, "SQLite", 2);
        using var command = connection.CreateCommand();
        command.CommandText = "UPDATE XRows SET Marker = 'XUnauthorized' WHERE Id = 1";
        Assert.Throws<OdbcException>(() => command.ExecuteNonQuery());
        command.CommandText = "SELECT Marker FROM XRows WHERE Id = 1";
        Assert.Equal("XFirst", command.ExecuteScalar());
    }

    [Fact]
    public void ExecuteOnlyWritesTheSelfSeededScratchTable()
    {
        var request = PolicyTests.Request(settings, "Execute", "UPDATE XRows SET Marker = ? WHERE Id = ?", "[\"XChanged\",1]");
        request.ReadOnly = false;
        using var result = Run(request, "PUT");
        Assert.Equal(1, result.RootElement.GetProperty("affectedRows").GetInt32());
        using var query = Run(PolicyTests.Request(settings, sql: "SELECT Marker FROM XRows WHERE Id = ?"));
        Assert.Equal("XChanged", query.RootElement.GetProperty("rows")[0].GetProperty("Marker").GetString());
    }

    [Theory]
    [InlineData("en-US")]
    [InlineData("is-IS")]
    public void StagedBinaryParameterIsBoundAsBytesAndReturnedInRows(string culture)
    {
        var previous = System.Globalization.CultureInfo.CurrentCulture;
        try
        {
            System.Globalization.CultureInfo.CurrentCulture = new(culture);
            var request = PolicyTests.Request(settings, sql: "SELECT hex(?) AS XHex, length(?) AS XLength",
                parameters: "[{\"binary\":\"AAEC/w==\"},{\"binary\":\"AAEC/w==\"}]");
            request.Validate("GET", settings);
            using var result = Run(request);
            var row = result.RootElement.GetProperty("rows")[0];
            Assert.Equal("000102FF", row.GetProperty("XHex").GetString());
            Assert.Equal(4, row.GetProperty("XLength").GetInt32());
        }
        finally
        {
            System.Globalization.CultureInfo.CurrentCulture = previous;
        }
    }

    private JsonDocument Run(Request request, string method = "GET") =>
        JsonDocument.Parse(JsonSerializer.Serialize(new Database(settings).Execute(request, method), Protocol.Json));

    public void Dispose()
    {
        OdbcConnection.ReleaseObjectPool();
        File.Delete(path);
        File.Delete(path + "-journal");
        File.Delete(path + "-wal");
        File.Delete(path + "-shm");
    }
}
