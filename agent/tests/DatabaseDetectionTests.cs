using System.Text.Json;
using Origo.Bifrost.Odbc.Agent;
using Xunit;

public sealed class DatabaseDetectionTests
{
    [Theory]
    [InlineData("$ndo$dbproperty", "NAV", "Single")]
    [InlineData("$ndo$tenantproperty", "NAV", "Tenant")]
    [InlineData("$NDO$TENANTPROPERTY", "NAV", "Tenant")]
    public void ExactSystemMarkersIdentifyNavAndBc(string marker, string kind, string role)
    {
        var info = DatabaseInfo.FromCatalog([marker, "XDemo$Item", "XDemo$Customer", "XOther$Item", "$ndo$other"]);
        Assert.True(info.NavDatabase);
        Assert.Equal(kind, info.DatabaseKind);
        Assert.Equal(role, info.DatabaseRole);
        Assert.Equal(new[] { "XDemo", "XOther" }, info.Companies);
    }

    [Fact]
    public void GlobalExtensionTableSuffixesDoNotBecomeCompanyNames()
    {
        var info = DatabaseInfo.FromCatalog(["$ndo$tenantproperty",
            "Global Table$00000000-0000-0000-0000-000000000001",
            "XCompany$Customer$00000000-0000-0000-0000-000000000001",
            "XCompany$Item", "GlobalWithoutSuffix"], "29.0");
        Assert.Equal(new[] { "XCompany" }, info.Companies);
    }

    [Fact]
    public void ApplicationDatabaseAndNearMissesAreDistinct()
    {
        var application = DatabaseInfo.FromCatalog(["$ndo$dbproperty", "$ndo$tenant"], "29.0");
        Assert.Equal("BC", application.DatabaseKind);
        Assert.Equal("Application", application.DatabaseRole);
        var singleBc = DatabaseInfo.FromCatalog(["$ndo$dbproperty", "$ndo$tenantproperty"], "29.0");
        Assert.Equal("BC", singleBc.DatabaseKind);
        Assert.Equal("Single", singleBc.DatabaseRole);
        foreach (var names in new[] { Array.Empty<string>(), new[] { "XDemo$Item", "fake$ndo$dbproperty", "$ndo$dbpropertyBackup" } })
        {
            var ordinary = DatabaseInfo.FromCatalog(names);
            Assert.False(ordinary.NavDatabase);
            Assert.Empty(ordinary.Companies);
            Assert.Null(ordinary.DecodingPolicy(new() { Mode = "auto" }));
            Assert.Null(ordinary.DecodingPolicy(new() { Mode = "listed" }));
            Assert.Null(ordinary.DecodingPolicy(null));
        }
    }

    [Theory]
    [InlineData("$ndo$dbproperty", "6.0", "NAV", "Single")]
    [InlineData("$ndo$tenantproperty", "7.1", "NAV", "Tenant")]
    [InlineData("$ndo$tenantdatabaseversion", "29.0.0.0", "BC", "Tenant")]
    [InlineData("$ndo$dbproperty", "13.0", "BC", "Single")]
    public void PlatformVersionDistinguishesNavFromBcIndependentlyOfRole(string marker, string version, string kind, string role)
    {
        var info = DatabaseInfo.FromCatalog([marker], version);
        Assert.Equal(kind, info.DatabaseKind);
        Assert.Equal(role, info.DatabaseRole);
        Assert.Equal(version, info.PlatformVersion);
    }

    [Theory]
    [InlineData("NAV", 850)]
    [InlineData("NAV", 861)]
    [InlineData("BC", 1252)]
    public void CollationMetadataDoesNotSelectBlobTextEncoding(string kind, int codePage)
    {
        var info = new DatabaseInfo { DatabaseKind = kind, CodePage = codePage };
        var omitted = info.DecodingPolicy(null)!;
        Assert.Equal("auto", omitted.Mode);
        Assert.Null(omitted.CodePage);
        Assert.Equal(codePage, info.CodePage);
        Assert.Equal("þðæö", BlobDecoder.Decode(FixedLegacyBytes(850), "text", codePage: omitted.CodePage).Text);
        var none = info.DecodingPolicy(new() { Mode = "none" })!;
        Assert.False(none.Includes("Note"));
        var listed = info.DecodingPolicy(new() { Mode = "listed", CodePage = 65001, Columns = new() { ["Alias"] = "text" } })!;
        Assert.Equal("listed", listed.Mode);
        Assert.Equal(65001, listed.CodePage);
        Assert.True(listed.Includes("Alias"));
        Assert.False(listed.Includes("Note"));
        Assert.Equal("auto", info.DecodingPolicy(new() { Mode = "auto" })!.Mode);
    }

    private static byte[] FixedLegacyBytes(int codePage) => Convert.FromHexString(codePage switch
    {
        850 => "E7D09194",
        861 => "958C9194",
        1252 => "FEF0E6F6",
        _ => throw new InvalidOperationException()
    });

    [Fact]
    public void CachedMetadataRoundTripsThroughStrictRequestParser()
    {
        var info = DatabaseInfo.FromCatalog(["$ndo$tenantproperty", "XDemo$Item"], "29.0");
        info.Collation = "Icelandic_100_CS_AS";
        info.CodePage = 1252;
        info.PlatformVersion = "29.0";
        info.DetectedAt = "2026-11-30T20:00:00Z";
        var request = Protocol.Parse(JsonSerializer.Serialize(new Request { DatabaseInfo = info }, Protocol.Json));
        Assert.True(request.DatabaseInfo!.NavDatabase);
        Assert.Equal(info.Companies, request.DatabaseInfo.Companies);
        Assert.Equal(info.PlatformVersion, request.DatabaseInfo.PlatformVersion);
        Assert.Equal(1252, request.DatabaseInfo.CodePage);
        Assert.Null(request.DatabaseInfo.DecodingPolicy(null)!.CodePage);
    }

    [Fact]
    public void BcGlobalAppTablesAndCompanionTablesDoNotBecomeCompanyNames()
    {
        const string appId = "437dbf0e-84ff-417a-965d-ed2bb9650972";
        var info = DatabaseInfo.FromCatalog(["$ndo$tenantproperty", "Tenant Media$" + appId,
            "Global Setup$" + appId + "$ext", "XDemo$Item$" + appId,
            "XDemo$Item$" + appId + "$ext", "XGroup$Intl$Customer$" + appId], "29.0");
        Assert.Equal(new[] { "XDemo", "XGroup$Intl" }, info.Companies);
    }

    [Fact]
    public void LegacyAndBcVersionColumnFixturesNeverSelectSqlEngineOrUnrelatedColumns()
    {
        Assert.Equal("databaseversionno", DatabaseInfo.VersionColumn(["databaseversionno", "license", "chartable"]));
        Assert.Equal("applicationversion", DatabaseInfo.VersionColumn(["applicationversion", "databaseversionno"]));
        Assert.Equal("PlatformVersion", DatabaseInfo.VersionColumn(["PlatformVersion", "applicationversion"]));
        Assert.Null(DatabaseInfo.VersionColumn(["DataSourceProductVersion", "version", "applicationversionBackup"]));
    }

    [Fact]
    public void InvalidPolicyIsRejectedBeforeDatabaseClassification()
    {
        Assert.Throws<InvalidOperationException>(() => new DatabaseInfo().DecodingPolicy(new() { Mode = "guess" }));
        Assert.Throws<InvalidOperationException>(() => new DatabaseInfo { DatabaseKind = "NAV" }.DecodingPolicy(new() { Mode = "auto", CodePage = -1 }));
    }
}

/// <summary>#39: BC 29 tenants keep their version in [NAV App Installed App], not in the $ndo$ tables.</summary>
public sealed class Bc29VersionDetectionTests
{
    const string Dbms = "Microsoft SQL Server";
    static readonly Guid Base = new("437dbf0e-84ff-417a-965d-ed2bb9650972");
    static readonly Guid SystemApp = new("63ca2fa4-4f03-4f2b-a480-172fef340d3f");
    static readonly Guid Other = new("00000000-0000-0000-0000-000000000039");
    const string ExpectedFallbackSql = "SELECT [App ID],[Version Major],[Version Minor],[Version Build],[Version Revision] FROM [dbo].[NAV App Installed App] WHERE [App ID] IN (?, ?)";

    sealed class FakeCatalog
    {
        public readonly List<(string Name, string[] Columns, object? Value)> Tables = [];
        public readonly List<object?[]> InstalledApps = [];
        public bool HasInstalledAppTable;
        public Exception? InstalledAppFailure;
        public readonly List<(string Sql, object?[] Args)> Calls = [];

        public IReadOnlyList<object?[]> Query(string sql, object?[] args)
        {
            Calls.Add((sql, args));
            if (sql.StartsWith("SELECT s.name, t.name FROM sys.tables", StringComparison.Ordinal))
            {
                var rows = Tables.Select(t => new object?[] { "dbo", t.Name }).ToList();
                if (HasInstalledAppTable) rows.Add(["dbo", "NAV App Installed App"]);
                rows.Add(["dbo", "CRONUS International Ltd_$Item$437dbf0e-84ff-417a-965d-ed2bb9650972"]);
                return rows;
            }
            if (sql.Contains("DATABASEPROPERTYEX", StringComparison.Ordinal))
                return [["Latin1_General_100_CS_AS", 1252]];
            if (sql.StartsWith("SELECT c.name FROM sys.columns", StringComparison.Ordinal))
                return Tables.Single(t => t.Name == (string)args[0]!).Columns.Select(c => new object?[] { c }).ToList();
            if (sql.Contains("NAV App Installed App", StringComparison.Ordinal))
            {
                if (InstalledAppFailure != null) throw InstalledAppFailure;
                return InstalledApps.Where(row => args.Contains(row[0])).ToList();
            }
            if (sql.StartsWith("SELECT TOP (1) ", StringComparison.Ordinal))
                return [[Tables.Single(t => sql.Contains("[" + t.Name + "]", StringComparison.Ordinal)).Value]];
            throw new InvalidOperationException("Unexpected SQL in fixture.");
        }

        public DatabaseInfo Probe() => DatabaseInfo.Probe(Query, Dbms);
        public List<(string Sql, object?[] Args)> InstalledAppCalls() =>
            Calls.Where(c => c.Sql.Contains("NAV App Installed App", StringComparison.Ordinal)).ToList();
    }

    // Architect ruling 7582188837 capture: no $ndo$tenantdatabaseversion, no version column in $ndo$tenantproperty,
    // versionno 29018 and applicationfamily in $ndo$tenantdatabaseproperty.
    static FakeCatalog Bc29(bool withBase = true, bool withSystem = true)
    {
        var catalog = new FakeCatalog { HasInstalledAppTable = true };
        catalog.Tables.Add(("$ndo$tenantproperty", ["tenantid", "datacompatibilitylevel"], null));
        catalog.Tables.Add(("$ndo$tenantdatabaseproperty", ["versionno", "applicationfamily"], 29018));
        if (withBase) catalog.InstalledApps.Add([Base, 29, 0, 54011, 55407]);
        if (withSystem) catalog.InstalledApps.Add([SystemApp, 29, 0, 54000, 1]);
        catalog.InstalledApps.Add([Other, 99, 1, 2, 3]);
        return catalog;
    }

    static FakeCatalog Bc13()
    {
        var catalog = Bc29();
        catalog.Tables.Clear();
        catalog.Tables.Add(("$ndo$tenantproperty", ["tenantid", "applicationversion"], "13.7.31809.0"));
        return catalog;
    }

    static FakeCatalog Nav2013R2()
    {
        var catalog = new FakeCatalog();
        catalog.Tables.Add(("$ndo$tenantproperty", ["tenantid", "applicationversion"], "7.1"));
        return catalog;
    }

    [Fact] public void Scenario_AC01_Bc29TenantReportsKindBc() => Assert.Equal("BC", Bc29().Probe().DatabaseKind);

    [Fact] public void Scenario_AC02_Bc29TenantReportsRoleTenant() => Assert.Equal("Tenant", Bc29().Probe().DatabaseRole);

    [Fact] public void Scenario_AC03_BasePresentReportsBaseVersion() => Assert.Equal("29.0.54011.55407", Bc29().Probe().PlatformVersion);

    [Fact] public void Scenario_AC04_BaseAbsentReportsSystemVersion() => Assert.Equal("29.0.54000.1", Bc29(withBase: false).Probe().PlatformVersion);

    [Fact] public void Scenario_AC05_BaseAbsentSystemPresentKindBc() => Assert.Equal("BC", Bc29(withBase: false).Probe().DatabaseKind);

    [Theory]
    [InlineData(true, "29.0.54011.55407", "en-US")]
    [InlineData(false, "29.0.54000.1", "en-US")]
    [InlineData(true, "29.0.54011.55407", "is-IS")]
    [InlineData(false, "29.0.54000.1", "is-IS")]
    public void Scenario_AC67_SingleFormatNumberUsesInstalledProductVersion(bool withBase, string expectedVersion, string culture)
    {
        var catalog = Bc29(withBase);
        catalog.Tables.Clear();
        catalog.Tables.Add(("$ndo$dbproperty", ["databaseversionno"], 131685));
        var previous = System.Globalization.CultureInfo.CurrentCulture;
        var previousUi = System.Globalization.CultureInfo.CurrentUICulture;
        try
        {
            System.Globalization.CultureInfo.CurrentCulture = new(culture);
            System.Globalization.CultureInfo.CurrentUICulture = new(culture);
            var info = catalog.Probe();

            Assert.Equal("BC", info.DatabaseKind);
            Assert.True(info.NavDatabase);
            Assert.Equal("Single", info.DatabaseRole);
            Assert.Equal(expectedVersion, info.PlatformVersion);
            Assert.Single(catalog.InstalledAppCalls());
        }
        finally
        {
            System.Globalization.CultureInfo.CurrentCulture = previous;
            System.Globalization.CultureInfo.CurrentUICulture = previousUi;
        }
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void Scenario_AC67_NoInstalledProductVersionKeepsRawIntegerAsNav(bool hasInstalledAppTable)
    {
        var catalog = new FakeCatalog { HasInstalledAppTable = hasInstalledAppTable };
        catalog.Tables.Add(("$ndo$dbproperty", ["databaseversionno"], "131685"));

        var info = catalog.Probe();

        Assert.Equal("NAV", info.DatabaseKind);
        Assert.True(info.NavDatabase);
        Assert.Equal("Single", info.DatabaseRole);
        Assert.Equal("131685", info.PlatformVersion);
        Assert.Equal(hasInstalledAppTable ? 1 : 0, catalog.InstalledAppCalls().Count);
    }

    [Fact]
    public void Scenario_AC67_FormatNumberDoesNotHideLaterDottedVersion()
    {
        var catalog = Bc29();
        catalog.Tables.Clear();
        catalog.Tables.Add(("$ndo$tenantdatabaseversion", ["databaseversionno"], 131685));
        catalog.Tables.Add(("$ndo$dbproperty", ["applicationversion"], "7.1"));

        var info = catalog.Probe();

        Assert.Equal("NAV", info.DatabaseKind);
        Assert.Equal("7.1", info.PlatformVersion);
        Assert.Empty(catalog.InstalledAppCalls());
    }

    [Fact]
    public void Scenario_AC67_DeniedInstalledAppReadDoesNotReturnRawIntegerSuccess()
    {
        var catalog = Bc29();
        catalog.Tables.Clear();
        catalog.Tables.Add(("$ndo$dbproperty", ["databaseversionno"], 131685));
        catalog.InstalledAppFailure = new InvalidOperationException("SELECT permission denied");

        Assert.Throws<InvalidOperationException>(() => catalog.Probe());
    }

    [Fact]
    public void Scenario_AC06_NdoVersionSkipsInstalledAppQuery()
    {
        var catalog = Bc13();
        catalog.Probe();
        Assert.Empty(catalog.InstalledAppCalls());
    }

    [Fact]
    public void Scenario_AC07_NdoVersionIsReported()
    {
        var info = Bc13().Probe();
        Assert.Equal("13.7.31809.0", info.PlatformVersion);
        Assert.Equal("BC", info.DatabaseKind);
    }

    [Fact] public void Scenario_AC08_Nav2013R2StaysNav() => Assert.Equal("NAV", Nav2013R2().Probe().DatabaseKind);

    [Fact] public void Scenario_AC09_Nav2013R2KeepsVersion() => Assert.Equal("7.1", Nav2013R2().Probe().PlatformVersion);

    [Fact]
    public void Scenario_AC10_NoInstalledAppTableNoQuery()
    {
        var catalog = Nav2013R2();
        catalog.Probe();
        Assert.Empty(catalog.InstalledAppCalls());
    }

    [Fact] public void Scenario_AC11_NoBaseOrSystemRowStaysNav() => Assert.Equal("NAV", Bc29(false, false).Probe().DatabaseKind);

    [Fact] public void Scenario_AC12_NoBaseOrSystemRowEmptyVersion() => Assert.Equal("", Bc29(false, false).Probe().PlatformVersion);

    [Fact]
    public void Scenario_AC13_VersionNoIsNeverReported()
    {
        foreach (var catalog in new[] { Bc29(), Bc29(false, false) })
        {
            var info = catalog.Probe();
            Assert.DoesNotContain("29018", info.PlatformVersion);
            Assert.DoesNotContain(catalog.Calls, c => c.Sql.Contains("versionno", StringComparison.OrdinalIgnoreCase) && c.Sql.StartsWith("SELECT TOP", StringComparison.Ordinal));
        }
    }

    [Fact]
    public void Scenario_AC14_DeniedInstalledAppReadFailsProbe()
    {
        var catalog = Bc29();
        catalog.InstalledAppFailure = new InvalidOperationException("The SELECT permission was denied on the object 'NAV App Installed App'.");
        DatabaseInfo? info = null;
        Assert.Throws<InvalidOperationException>(() => info = catalog.Probe());
        Assert.Null(info);
    }

    [Fact]
    public void Scenario_AC15_InstalledAppTimeoutFailsProbe()
    {
        var catalog = Bc29();
        catalog.InstalledAppFailure = new TimeoutException("Query timeout expired");
        DatabaseInfo? info = null;
        Assert.Throws<TimeoutException>(() => info = catalog.Probe());
        Assert.Null(info);
    }

    static string FailedProbeResponse()
    {
        var catalog = Bc29();
        catalog.InstalledAppFailure = new InvalidOperationException("XPrivateDiag Server=x;Password=XSecret");
        return Protocol.Respond(() => catalog.Probe().AddMetadata(new { driverName = "x" }));
    }

    [Fact] public void Scenario_AC16_ProbeFailureReturnsSanitizedFailure() => Assert.Equal(Protocol.Failure, FailedProbeResponse());

    [Fact]
    public void Scenario_AC17_ProbeFailureLeaksNoDiagnostics()
    {
        string response = FailedProbeResponse();
        Assert.DoesNotContain("XPrivateDiag", response);
        Assert.DoesNotContain("XSecret", response);
    }

    [Fact]
    public void Scenario_AC18_InstalledAppQueryRunsOnce()
    {
        var catalog = Bc29();
        catalog.Probe();
        Assert.Single(catalog.InstalledAppCalls());
    }

    [Fact]
    public void Scenario_AC19_InstalledAppQueryBindsAppIds()
    {
        var catalog = Bc29();
        catalog.Probe();
        var call = Assert.Single(catalog.InstalledAppCalls());
        Assert.Equal(new object?[] { Base, SystemApp }, call.Args);
        Assert.All(call.Args, arg => Assert.IsType<Guid>(arg));
        Assert.Contains("IN (?, ?)", call.Sql);
        Assert.DoesNotContain(Base.ToString(), call.Sql, StringComparison.OrdinalIgnoreCase);
        Assert.DoesNotContain(SystemApp.ToString(), call.Sql, StringComparison.OrdinalIgnoreCase);
    }

    [Fact]
    public void Scenario_AC20_FallbackSqlIsExactReadOnlySelect()
    {
        var catalog = Bc29();
        catalog.Probe();
        Assert.Equal(ExpectedFallbackSql, Assert.Single(catalog.InstalledAppCalls()).Sql);
    }

    [Fact]
    public void Scenario_AC21_ProbeEmitsNoWrite()
    {
        var catalog = Bc29();
        catalog.Probe();
        Assert.NotEmpty(catalog.Calls);
        foreach (var (sql, _) in catalog.Calls)
        {
            Assert.StartsWith("SELECT ", sql);
            foreach (var verb in new[] { "INSERT", "UPDATE", "DELETE", "MERGE", "EXEC", "CREATE", "ALTER", "DROP", "GRANT" })
                Assert.DoesNotContain(verb, sql, StringComparison.OrdinalIgnoreCase);
        }
    }

    [Fact]
    public void InstalledAppVersionPrefersBaseThenSystem()
    {
        Assert.Equal("29.0.54011.55407", DatabaseInfo.InstalledAppVersion([(SystemApp, 29, 0, 54000, 1), (Base, 29, 0, 54011, 55407)]));
        Assert.Equal("29.0.54000.1", DatabaseInfo.InstalledAppVersion([(Other, 1, 2, 3, 4), (SystemApp, 29, 0, 54000, 1)]));
        Assert.Equal("", DatabaseInfo.InstalledAppVersion([(Other, 1, 2, 3, 4)]));
    }
}
