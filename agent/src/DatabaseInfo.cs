using System.Data.Odbc;
using System.Globalization;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.Json.Serialization;

namespace Origo.Bifrost.Odbc.Agent;

/// <summary>Source-scoped NAV/BC identity, persisted by BC after a successful probe.</summary>
public sealed class DatabaseInfo
{
    public string DatabaseKind { get; set; } = "Other";
    public bool NavDatabase => DatabaseKind is "NAV" or "BC";
    public string Collation { get; set; } = "";
    public int CodePage { get; set; }
    public string PlatformVersion { get; set; } = "";
    public string DatabaseRole { get; set; } = "Single";
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public string? DetectedAt { get; set; }
    public string[] Companies { get; set; } = [];

    public BlobDecoding? DecodingPolicy(BlobDecoding? requested)
    {
        requested?.Validate();
        if (DatabaseKind is not ("NAV" or "BC")) return null;
        return new BlobDecoding
        {
            Mode = requested?.Mode ?? "auto",
            CodePage = requested?.CodePage ?? (CodePage > 0 ? CodePage : null),
            Columns = requested?.Columns ?? new(StringComparer.Ordinal)
        };
    }

    public JsonObject AddMetadata(object result)
    {
        var response = JsonSerializer.SerializeToNode(result, Protocol.Json)!.AsObject();
        response["databaseInfo"] = JsonSerializer.SerializeToNode(this, Protocol.Json);
        return response;
    }

    /// <summary>SQL Server-only catalog reads; generic ODBC sources are never probed with T-SQL.</summary>
    public static DatabaseInfo Probe(OdbcConnection connection, string dbms, int timeout)
    {
        if (!dbms.Contains("SQL Server", StringComparison.OrdinalIgnoreCase)) return new();
        var tables = new List<(string Schema, string Name)>();
        using (var command = connection.CreateCommand())
        {
            command.CommandTimeout = timeout;
            command.CommandText = "SELECT s.name, t.name FROM sys.tables t INNER JOIN sys.schemas s ON s.schema_id = t.schema_id";
            using var reader = command.ExecuteReader();
            while (reader.Read()) tables.Add((reader.GetString(0), reader.GetString(1)));
        }
        var info = FromCatalog(tables.Select(t => t.Name));
        using (var command = connection.CreateCommand())
        {
            command.CommandTimeout = timeout;
            command.CommandText = "SELECT CONVERT(nvarchar(128), DATABASEPROPERTYEX(DB_NAME(), 'Collation')), CONVERT(int, COLLATIONPROPERTY(CONVERT(nvarchar(128), DATABASEPROPERTYEX(DB_NAME(), 'Collation')), 'CodePage'))";
            using var reader = command.ExecuteReader();
            if (reader.Read())
            {
                info.Collation = reader.IsDBNull(0) ? "" : reader.GetString(0);
                info.CodePage = reader.IsDBNull(1) ? 0 : reader.GetInt32(1);
            }
        }
        if (!info.NavDatabase) return info;
        // Discover actual system-table columns before selecting a version. Never substitute
        // the SQL Server engine version for the NAV/BC platform version.
        string[] versionTables = ["$ndo$tenantdatabaseversion", "$ndo$tenantproperty", "$ndo$tenantdatabaseproperty", "$ndo$dbproperty"];
        foreach (var table in tables.Where(t => versionTables.Contains(t.Name, StringComparer.OrdinalIgnoreCase))
                     .OrderBy(t => Array.FindIndex(versionTables, name => name.Equals(t.Name, StringComparison.OrdinalIgnoreCase))))
        {
            var columns = new List<string>();
            using (var command = connection.CreateCommand())
            {
                command.CommandTimeout = timeout;
                command.CommandText = "SELECT c.name FROM sys.columns c INNER JOIN sys.tables t ON t.object_id = c.object_id INNER JOIN sys.schemas s ON s.schema_id = t.schema_id WHERE t.name = ? AND s.name = ?";
                command.Parameters.AddWithValue("name", table.Name);
                command.Parameters.AddWithValue("schema", table.Schema);
                using var reader = command.ExecuteReader();
                while (reader.Read()) columns.Add(reader.GetString(0));
            }
            string? column = VersionColumn(columns);
            if (column == null) continue;
            using var versionCommand = connection.CreateCommand();
            versionCommand.CommandTimeout = timeout;
            versionCommand.CommandText = $"SELECT TOP (1) {Quote(column)} FROM {Quote(table.Schema)}.{Quote(table.Name)}";
            info.PlatformVersion = Convert.ToString(versionCommand.ExecuteScalar(), CultureInfo.InvariantCulture) ?? "";
            info.ClassifyVersion();
            if (info.PlatformVersion.Length > 0) break;
        }
        return info;
    }

    /// <summary>Matches only NAV/BC version fields, including the NAV 2009 R2 format number.</summary>
    public static string? VersionColumn(IEnumerable<string> columns) =>
        new[] { "platformversion", "applicationversion", "databaseversionno", "databaseversion" }
            .Select(candidate => columns.FirstOrDefault(column => column.Equals(candidate, StringComparison.OrdinalIgnoreCase)))
            .FirstOrDefault(column => column != null);

    /// <summary>Exact system-table markers; company prefixes alone never identify NAV/BC.</summary>
    public static DatabaseInfo FromCatalog(IEnumerable<string> names, string platformVersion = "")
    {
        var tables = names.ToHashSet(StringComparer.OrdinalIgnoreCase);
        bool tenant = tables.Contains("$ndo$tenantproperty") || tables.Contains("$ndo$tenantdatabaseproperty") || tables.Contains("$ndo$tenantdatabaseversion");
        bool application = tables.Contains("$ndo$dbproperty");
        bool multiTenantApplication = application && (tables.Contains("$ndo$tenant") || tables.Contains("$ndo$tenants"));
        var info = new DatabaseInfo
        {
            DatabaseKind = tenant || application ? "NAV" : "Other",
            PlatformVersion = platformVersion,
            DatabaseRole = tenant && !application ? "Tenant" : multiTenantApplication && !tenant ? "Application" : "Single",
            Companies = tenant || application ? tables.Select(CompanyPrefix).OfType<string>()
                .Distinct(StringComparer.Ordinal).Order(StringComparer.Ordinal).ToArray() : []
        };
        info.ClassifyVersion();
        return info;
    }

    private static string? CompanyPrefix(string name)
    {
        if (name.StartsWith('$')) return null;
        string[] parts = name.Split('$');
        int end = parts.Length;
        if (end >= 3 && parts[^1].Equals("ext", StringComparison.OrdinalIgnoreCase) && Guid.TryParse(parts[^2], out _))
            end--;
        if (end >= 2 && Guid.TryParse(parts[end - 1], out _))
            // BC global app tables are Table$AppId; company tables have Company$Table$AppId.
            return end >= 3 ? string.Join('$', parts[..(end - 2)]) : null;
        return parts.Length >= 2 ? parts[0] : null;
    }

    private void ClassifyVersion()
    {
        // NAV 2013 R2 also has tenants: role alone does not mean Business Central.
        // Old database format numbers are reported as-is, not treated as product versions.
        if (NavDatabase && Version.TryParse(PlatformVersion, out var platform) && platform.Major is >= 13 and < 100)
            DatabaseKind = "BC";
    }

    private static string Quote(string identifier) => "[" + identifier.Replace("]", "]]") + "]";
}
