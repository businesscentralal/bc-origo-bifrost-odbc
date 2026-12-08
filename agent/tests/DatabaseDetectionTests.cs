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
