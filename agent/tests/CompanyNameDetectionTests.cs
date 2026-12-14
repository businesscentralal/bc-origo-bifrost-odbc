using Origo.Bifrost.Odbc.Agent;
using Xunit;

/// <summary>#66: NAV/BC company names come from the Company table, not from table-name prefixes.</summary>
public sealed class CompanyNameDetectionTests
{
    const string Dbms = "Microsoft SQL Server";

    sealed class Fixture
    {
        public List<(string Schema, string Name)> Tables = [("dbo", "$ndo$dbproperty"), ("dbo", "CRONUS International Ltd_$Item"), ("dbo", "Company")];
        public string[] CompanyRows = ["CRONUS International Ltd."];
        public Exception? CompanyFailure;
        public readonly List<(string Sql, object?[] Args)> Calls = [];

        public IReadOnlyList<object?[]> Query(string sql, object?[] args)
        {
            Calls.Add((sql, args));
            if (sql.StartsWith("SELECT s.name, t.name FROM sys.tables", StringComparison.Ordinal))
                return Tables.Select(t => new object?[] { t.Schema, t.Name }).ToList();
            if (sql.Contains("DATABASEPROPERTYEX", StringComparison.Ordinal)) return [["Latin1_General_100_CS_AS", 1252]];
            if (sql.StartsWith("SELECT c.name FROM sys.columns", StringComparison.Ordinal)) return [];
            if (sql.StartsWith("SELECT [Name] FROM ", StringComparison.Ordinal))
            {
                if (CompanyFailure != null) throw CompanyFailure;
                return CompanyRows.Select(n => new object?[] { n }).ToList();
            }
            throw new InvalidOperationException("Unexpected SQL in fixture.");
        }

        public DatabaseInfo Probe() => DatabaseInfo.Probe(Query, Dbms);
        public List<(string Sql, object?[] Args)> CompanyCalls() =>
            Calls.Where(c => c.Sql.StartsWith("SELECT [Name] FROM ", StringComparison.Ordinal)).ToList();
    }

    static Fixture OtherCatalog() => new() { Tables = [("dbo", "Company"), ("dbo", "Orders")], CompanyRows = ["X"] };

    [Fact] public void Scenario_AC01_CompanyPeriodPreserved() => Assert.Equal(["CRONUS International Ltd."], new Fixture().Probe().Companies);

    [Fact]
    public void Scenario_AC02_SpecialCharactersPreserved()
    {
        var f = new Fixture { CompanyRows = ["X./\"_"] };
        Assert.Equal(["X./\"_"], f.Probe().Companies);
    }

    [Fact]
    public void Scenario_AC03_DistinctOrdinalCompanies()
    {
        var f = new Fixture { CompanyRows = ["Zulu", "Alpha", "Zulu", "alpha", "Beta"] };
        Assert.Equal(["Alpha", "Beta", "Zulu", "alpha"], f.Probe().Companies);
    }

    [Fact]
    public void Scenario_AC04_MissingCompanyUsesPrefixes()
    {
        var f = new Fixture();
        f.Tables.Remove(("dbo", "Company"));
        Assert.Equal(["CRONUS International Ltd_"], f.Probe().Companies);
        Assert.Empty(f.CompanyCalls());
    }

    [Fact]
    public void Scenario_AC05_DeniedCompanyReadFailsProbe()
    {
        var f = new Fixture { CompanyFailure = new InvalidOperationException("denied") };
        Assert.Throws<InvalidOperationException>(() => f.Probe());
    }

    [Fact]
    public void Scenario_AC06_OtherSkipsCompanyRead()
    {
        var f = OtherCatalog();
        f.Probe();
        Assert.Empty(f.CompanyCalls());
    }

    [Fact]
    public void Scenario_AC07_ExactQuotedCompanyCall()
    {
        var f = new Fixture { Tables = [("dbo", "$ndo$dbproperty"), ("a]b", "cOmPaNy")] };
        f.Probe();
        var call = Assert.Single(f.CompanyCalls());
        Assert.Equal("SELECT [Name] FROM [a]]b].[cOmPaNy]", call.Sql);
        Assert.Empty(call.Args);
    }

    [Fact] public void Scenario_AC08_OtherHasNoCompanies() => Assert.Empty(OtherCatalog().Probe().Companies);

    [Fact]
    public void Scenario_AC09_EmptyCompanyIsAuthoritative()
    {
        var f = new Fixture { CompanyRows = [] };
        Assert.Empty(f.Probe().Companies);
    }

    [Fact]
    public void Scenario_AC10_CompanyTimeoutFailsProbe()
    {
        var f = new Fixture { CompanyFailure = new TimeoutException("timeout") };
        Assert.Throws<TimeoutException>(() => f.Probe());
    }

    [Fact]
    public void Scenario_AC11_CompanyFailureIsSanitized()
    {
        var f = new Fixture { CompanyFailure = new InvalidOperationException("Server=secret;Password=hunter2") };
        Assert.Equal(Protocol.Failure, Protocol.Respond(() => f.Probe()));
    }

    [Fact]
    public void DboSchemaIsPreferredCaseInsensitively()
    {
        var f = new Fixture { Tables = [("dbo", "$ndo$dbproperty"), ("Zed", "Company"), ("DBO", "company"), ("Alpha", "Company")] };
        f.Probe();
        Assert.Equal("SELECT [Name] FROM [DBO].[company]", Assert.Single(f.CompanyCalls()).Sql);
    }

    [Fact]
    public void NonDboSchemasAreChosenOrdinallyRegardlessOfCatalogOrder()
    {
        var f = new Fixture { Tables = [("dbo", "$ndo$dbproperty"), ("beta", "Company"), ("Zed", "Company"), ("alpha", "Company")] };
        f.Probe();
        Assert.Equal("SELECT [Name] FROM [Zed].[Company]", Assert.Single(f.CompanyCalls()).Sql);
    }
}
