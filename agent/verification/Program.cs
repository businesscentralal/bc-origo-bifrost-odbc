using System.Data.Odbc;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Origo.Bifrost.Odbc.Agent;

// Read-only host verification for worker-7's dedicated demo tenant. No credentials are
// accepted or printed. Seed/delete XODBCBLOB20 through the test-app fixture API in BC.
const string tenant = "w129-17";
const string company = "CRONUS International Ltd.";
const string expectedNote = "XODBC note: Halló Ísland!";
const string expectedWork = "XODBC work description: Halló Ísland!";
const string png = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgaPj/HwAEggJ/59habAAAAABJRU5ErkJggg==";
if (!OperatingSystem.IsWindows())
{
    Console.Error.WriteLine("NOT_RUN: run on the worker host with Windows integrated SQL authentication.");
    Environment.ExitCode = 1;
    return;
}
string connectionString = $"Driver={{ODBC Driver 18 for SQL Server}};Server=localhost;Database={tenant};Trusted_Connection=yes;Encrypt=yes;TrustServerCertificate=yes;ApplicationIntent=ReadOnly";
try
{
    using var connection = new OdbcConnection(connectionString);
    connection.Open();
    using (var command = connection.CreateCommand())
    {
        command.CommandText = "SELECT DB_NAME()";
        if (!tenant.Equals(command.ExecuteScalar() as string, StringComparison.Ordinal))
            throw new InvalidOperationException("Wrong database; verification refused.");
    }
    var tableNames = new List<string>();
    using (var command = connection.CreateCommand())
    {
        command.CommandText = "SELECT name FROM sys.tables";
        using var reader = command.ExecuteReader();
        while (reader.Read()) tableNames.Add(reader.GetString(0));
    }
    Console.WriteLine(JsonSerializer.Serialize(new { markerTables = tableNames.Where(name => name.StartsWith("$ndo$", StringComparison.OrdinalIgnoreCase) && name.Contains("propert", StringComparison.OrdinalIgnoreCase) || name.Equals("$ndo$tenantdatabaseversion", StringComparison.OrdinalIgnoreCase)).ToArray() }, Protocol.Json));
    string FindTable(string name, bool companyTable = false) => tableNames.Single(t =>
        companyTable ? t.StartsWith(company + "$" + name + "$", StringComparison.Ordinal) && !t.EndsWith("$ext", StringComparison.Ordinal)
                     : t.Equals(name, StringComparison.Ordinal));
    string Quote(string name) => "[dbo].[" + name.Replace("]", "]]") + "]";
    string link = Quote(FindTable("Record Link"));
    string sales = Quote(FindTable("Sales Header", true));
    string item = Quote(FindTable("Item", true));
    string media = Quote(FindTable("Tenant Media"));
    string mediaSet = Quote(FindTable("Tenant Media Set"));
    var settings = new Settings
    {
        // Fixture-only encryption key, unrelated to any mounted service credential.
        AesKey = SHA256.HashData(Encoding.UTF8.GetBytes("XODBCBLOB20 verification only")),
        AesVector = Encoding.UTF8.GetBytes("XODBCBLOB20-IV!!"),
        ReadOnlyConnection = connectionString,
        MaxRows = 2
    };
    using var aes = Aes.Create();
    aes.Key = settings.AesKey;
    string cipher = Convert.ToBase64String(aes.EncryptCbc(Encoding.UTF8.GetBytes(connectionString), settings.AesVector, PaddingMode.PKCS7));
    foreach (string culture in new[] { "en-US", "is-IS" })
    foreach (string mode in new[] { "omitted", "auto", "listed" })
    {
        CultureInfo.CurrentCulture = new(culture);
        Verify("Note", $"SELECT [Note] AS [Note] FROM {link} WHERE [Description] = ? AND [Company] = ?", ["XODBCBLOB20", company], expectedNote);
        if (mode != "omitted") Verify("Work Description", $"SELECT [Work Description] AS [Work Description] FROM {sales} WHERE [No_] = ? AND [Document Type] = 1", ["XODBCBLOB20"], expectedWork);
        Verify("Picture", $"SELECT m.[Content] AS [Picture] FROM {media} m INNER JOIN {mediaSet} s ON m.[id] = s.[Media ID] INNER JOIN {item} i ON s.[id] = i.[Picture] WHERE i.[No_] = ?", ["XODBCBLOB20"], null);

        void Verify(string column, string sql, string[] parameters, string? expected)
        {
            var request = new Request
            {
                Operation = "Query", Query = sql, DbConnectionString = cipher,
                Parameters = parameters.Select(p => JsonSerializer.SerializeToElement(p)).ToArray(),
                RowCap = 2, BlobDecoding = mode == "omitted" ? null : new() { Mode = mode, CodePage = 65001, Columns = new() { [column] = column == "Note" ? "binarywriter-text" : expected == null ? "binary" : "text" } }
            };
            using var result = JsonDocument.Parse(JsonSerializer.Serialize(new Database(settings).Execute(request, "GET"), Protocol.Json));
            var identity = result.RootElement.GetProperty("databaseInfo");
            if (!identity.GetProperty("navDatabase").GetBoolean() || identity.GetProperty("databaseKind").GetString() != "BC" || identity.GetProperty("databaseRole").GetString() != "Tenant" || string.IsNullOrEmpty(identity.GetProperty("platformVersion").GetString()))
                throw new InvalidOperationException("BC detection/version/role not confirmed.");
            var rows = result.RootElement.GetProperty("rows");
            if (rows.GetArrayLength() != 1) throw new InvalidOperationException("Expected exactly one fixture row.");
            var cell = rows[0].GetProperty(column);
            if (expected != null)
            {
                if (cell.GetProperty("text").GetString() != expected) throw new InvalidOperationException("Decoded text differs from BC fixture value.");
                if (column == "Note" && !cell.GetProperty("encoding").GetString()!.StartsWith("nav-compressed+", StringComparison.Ordinal))
                    throw new InvalidOperationException("The real note was not NAV-compressed; AC1 remains unverified.");
            }
            else if (cell.GetProperty("base64").GetString() != png || cell.GetProperty("contentType").GetString() != "image/png" || cell.GetProperty("bytes").GetInt32() != Convert.FromBase64String(png).Length)
                throw new InvalidOperationException("Picture bytes or content type differs from BC fixture.");
            // Only fixed demo values and decoder output; no connection strings, users or tenant URLs.
            Console.WriteLine(JsonSerializer.Serialize(new { culture, mode, column, matchingBcValue = expected ?? "1x1 PNG", databaseInfo = identity, decoded = cell }, Protocol.Json));
        }
    }
}
catch
{
    // Native SQL diagnostics can include connection details; never forward them.
    Console.Error.WriteLine("BC SQL BLOB verification failed. Check host access, fixture state and table schema locally; no credentials or SQL diagnostics emitted.");
    Environment.ExitCode = 1;
}
