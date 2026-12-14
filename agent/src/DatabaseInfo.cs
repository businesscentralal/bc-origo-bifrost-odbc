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
            CodePage = requested?.CodePage,
            Columns = requested?.Columns ?? new(StringComparer.Ordinal)
        };
    }

    public JsonObject AddMetadata(object result)
    {
        var response = JsonSerializer.SerializeToNode(result, Protocol.Json)!.AsObject();
        response["databaseInfo"] = JsonSerializer.SerializeToNode(this, Protocol.Json);
        return response;
    }

    /// <summary>Base Application, read first from [NAV App Installed App] when no $ndo$ version exists.</summary>
    public static readonly Guid BaseApplicationId = new("437dbf0e-84ff-417a-965d-ed2bb9650972");
    /// <summary>System Application, the fallback when Base Application is not installed.</summary>
    public static readonly Guid SystemApplicationId = new("63ca2fa4-4f03-4f2b-a480-172fef340d3f");
    public const string InstalledAppTable = "NAV App Installed App";

    /// <summary>SQL Server-only catalog reads; generic ODBC sources are never probed with T-SQL.</summary>
    public static DatabaseInfo Probe(OdbcConnection connection, string dbms, int timeout) =>
        Probe((sql, args) =>
        {
            // Every probe command runs on the connection before any transaction, with the request timeout.
            using var command = connection.CreateCommand();
            command.CommandTimeout = timeout;
            command.CommandText = sql;
            for (int i = 0; i < args.Length; i++)
                command.Parameters.AddWithValue("p" + i.ToString(CultureInfo.InvariantCulture), args[i] ?? DBNull.Value);
            var rows = new List<object?[]>();
            using var reader = command.ExecuteReader();
            while (reader.Read())
            {
                var row = new object?[reader.FieldCount];
                for (int i = 0; i < row.Length; i++)
                    row[i] = reader.IsDBNull(i) ? null : reader.GetValue(i);
                rows.Add(row);
            }
            return rows;
        }, dbms);

    /// <summary>
    /// Read-only probe core. <paramref name="query"/> runs one SELECT with positional ODBC parameters and returns its rows.
    /// Query failures propagate: a failed read is never an empty-version success.
    /// </summary>
    public static DatabaseInfo Probe(Func<string, object?[], IReadOnlyList<object?[]>> query, string dbms)
    {
        if (!dbms.Contains("SQL Server", StringComparison.OrdinalIgnoreCase)) return new();
        var tables = query("SELECT s.name, t.name FROM sys.tables t INNER JOIN sys.schemas s ON s.schema_id = t.schema_id", [])
            .Select(row => (Schema: Text(row[0]), Name: Text(row[1]))).ToList();
        var info = FromCatalog(tables.Select(t => t.Name));
        var collation = query("SELECT CONVERT(nvarchar(128), DATABASEPROPERTYEX(DB_NAME(), 'Collation')), CONVERT(int, COLLATIONPROPERTY(CONVERT(nvarchar(128), DATABASEPROPERTYEX(DB_NAME(), 'Collation')), 'CodePage'))", []);
        if (collation.Count > 0)
        {
            info.Collation = Text(collation[0][0]);
            info.CodePage = collation[0][1] == null ? 0 : Convert.ToInt32(collation[0][1], CultureInfo.InvariantCulture);
        }
        if (!info.NavDatabase) return info;
        // The Company table holds the real company names; the table-name prefix has periods and other characters
        // replaced by underscores. Only an absent Company table keeps the prefix-derived names; a failed read propagates.
        var company = tables.Where(t => t.Name.Equals("Company", StringComparison.OrdinalIgnoreCase))
            .OrderBy(t => t.Schema.Equals("dbo", StringComparison.OrdinalIgnoreCase) ? 0 : 1)
            .ThenBy(t => t.Schema, StringComparer.Ordinal).ThenBy(t => t.Name, StringComparer.Ordinal)
            .Select(t => ((string Schema, string Name)?)t).FirstOrDefault();
        if (company != null)
            info.Companies = query($"SELECT [Name] FROM {Quote(company.Value.Schema)}.{Quote(company.Value.Name)}", [])
                .Select(row => Text(row[0])).Distinct(StringComparer.Ordinal).Order(StringComparer.Ordinal).ToArray();
        // Discover actual system-table columns before selecting a version. Never substitute
        // the SQL Server engine version for the NAV/BC platform version.
        string[] versionTables = ["$ndo$tenantdatabaseversion", "$ndo$tenantproperty", "$ndo$tenantdatabaseproperty", "$ndo$dbproperty"];
        string rawVersion = "";
        foreach (var table in tables.Where(t => versionTables.Contains(t.Name, StringComparer.OrdinalIgnoreCase))
                     .OrderBy(t => Array.FindIndex(versionTables, name => name.Equals(t.Name, StringComparison.OrdinalIgnoreCase))))
        {
            var columns = query("SELECT c.name FROM sys.columns c INNER JOIN sys.tables t ON t.object_id = c.object_id INNER JOIN sys.schemas s ON s.schema_id = t.schema_id WHERE t.name = ? AND s.name = ?",
                [table.Name, table.Schema]).Select(row => Text(row[0])).ToList();
            string? column = VersionColumn(columns);
            if (column == null) continue;
            var version = query($"SELECT TOP (1) {Quote(column)} FROM {Quote(table.Schema)}.{Quote(table.Name)}", []);
            string value = version.Count > 0 ? Text(version[0][0]) : "";
            // Bare integers are database format numbers. Keep the first as a fallback,
            // but continue looking for a product version in later tables or installed apps.
            if (value.Length > 0 && value.All(char.IsAsciiDigit))
            {
                if (rawVersion.Length == 0) rawVersion = value;
                continue;
            }
            info.PlatformVersion = value;
            info.ClassifyVersion();
            if (info.PlatformVersion.Length > 0) break;
        }
        if (info.PlatformVersion.Length > 0) return info;
        // BC 29 tenants and single databases may have no product version in $ndo$ tables.
        // Never report $ndo$tenantdatabaseproperty.versionno (a format number).
        foreach (var table in tables.Where(t => t.Name.Equals(InstalledAppTable, StringComparison.OrdinalIgnoreCase)).Take(1))
        {
            var rows = query(InstalledAppSql(table.Schema), [BaseApplicationId, SystemApplicationId]);
            info.PlatformVersion = InstalledAppVersion(rows.Select(row => (AppId(row[0]),
                Convert.ToInt32(row[1], CultureInfo.InvariantCulture), Convert.ToInt32(row[2], CultureInfo.InvariantCulture),
                Convert.ToInt32(row[3], CultureInfo.InvariantCulture), Convert.ToInt32(row[4], CultureInfo.InvariantCulture))));
            info.ClassifyVersion();
        }
        if (info.PlatformVersion.Length == 0) info.PlatformVersion = rawVersion;
        return info;
    }

    /// <summary>One parameterized, read-only SELECT of the Base and System Application versions.</summary>
    public static string InstalledAppSql(string schema) =>
        $"SELECT [App ID],[Version Major],[Version Minor],[Version Build],[Version Revision] FROM {Quote(schema)}.{Quote(InstalledAppTable)} WHERE [App ID] IN (?, ?)";

    /// <summary>Major.Minor.Build.Revision of Base Application, else System Application, else "".</summary>
    public static string InstalledAppVersion(IEnumerable<(Guid AppId, int Major, int Minor, int Build, int Revision)> apps)
    {
        var list = apps.ToList();
        foreach (var id in new[] { BaseApplicationId, SystemApplicationId })
            foreach (var app in list.Where(app => app.AppId == id).Take(1))
                return string.Create(CultureInfo.InvariantCulture, $"{app.Major}.{app.Minor}.{app.Build}.{app.Revision}");
        return "";
    }

    private static Guid AppId(object? value) => value is Guid id ? id : Guid.Parse(Text(value));

    private static string Text(object? value) => Convert.ToString(value, CultureInfo.InvariantCulture) ?? "";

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
