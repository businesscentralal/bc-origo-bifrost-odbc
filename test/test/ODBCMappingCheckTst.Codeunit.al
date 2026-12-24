namespace Origo.Bifrost.ODBC.Test;

using Microsoft.Sales.Customer;
using Microsoft.Sales.Receivables;
using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.TestLibraries.Utilities;

/// <summary>Tests issue 125, AC1 and AC2: what Check mapping reports. The catalogue rows come from the mock transport.</summary>
codeunit 98176 "ODBC Mapping Check Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Lib: Codeunit "ODBC Mapping Lib ori";
        Mock: Codeunit "ODBC Mock Transport ori";
        ShownFilter: Text;

    /// <summary>A complete mapping has no findings, and the check returns the data types.</summary>
    [Test]
    procedure CompleteMapping_NoFindings()
    var
        Customer: Record Customer;
        Notes: List of [Text];
        DataTypes: Dictionary of [Integer, Text];
    begin
        Lib.CreateFixture();
        Assert.AreEqual('', CheckNow(Notes, DataTypes), 'No findings');
        Assert.AreEqual(0, Notes.Count(), 'No notes');
        Assert.AreEqual('nvarchar(20)', DataTypes.Get(Customer.FieldNo("No.")), 'Type of the key');
        Assert.AreEqual('nvarchar(100)', DataTypes.Get(Customer.FieldNo(Name)), 'Type of the name');
        Lib.Cleanup();
    end;

    /// <summary>AC2: each missing column is named, and both when both are missing.</summary>
    [Test]
    procedure RunAndBatchColumns_MissingAreNamed()
    var
        Findings: Text;
    begin
        Lib.CreateFixture();
        Lib.RemoveColumn('BifrostRunId');
        Findings := CheckNow();
        AssertOnly(Findings, 1);
        AssertHas(Findings, 'BifrostRunId');
        Lib.ResetCatalogue();
        Lib.RemoveColumn('BifrostBatchNo');
        Findings := CheckNow();
        AssertOnly(Findings, 1);
        AssertHas(Findings, 'BifrostBatchNo');
        Lib.RemoveColumn('BifrostRunId');
        Findings := CheckNow();
        AssertOnly(Findings, 2);
        AssertHas(Findings, 'BifrostRunId');
        AssertHas(Findings, 'BifrostBatchNo');
        Lib.Cleanup();
    end;

    /// <summary>AC2: the two columns must have the right types, and may not be filled by SQL Server.</summary>
    [Test]
    procedure RunAndBatchColumns_WrongTypeOrGenerated()
    var
        Findings: Text;
    begin
        Lib.CreateFixture();
        Lib.AddColumn('BifrostRunId', 'nvarchar', 72, 'nullable');
        Lib.AddColumn('BifrostBatchNo', 'bigint', 8, 'nullable');
        Findings := CheckNow();
        AssertOnly(Findings, 2);
        AssertHas(Findings, 'nvarchar(36)');
        AssertHas(Findings, 'bigint');
        Lib.AddColumn('BifrostRunId', 'uniqueidentifier', 16, 'computed');
        Lib.AddColumn('BifrostBatchNo', 'int', 4, 'identity');
        Findings := CheckNow();
        AssertOnly(Findings, 2);
        AssertHas(Findings, 'BifrostRunId');
        AssertHas(Findings, 'BifrostBatchNo');
        Lib.Cleanup();
    end;

    /// <summary>AC2: the two columns must be chosen, be different, and not be mapped to a field.</summary>
    [Test]
    procedure RunAndBatchColumns_NotChosenSameOrMapped()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Customer: Record Customer;
        Findings: Text;
    begin
        Lib.CreateFixture();
        Mapping.Get(Lib.MappingCode());
        Mapping."Run ID Column" := '';
        Mapping."Batch No. Column" := '';
        Mapping.Modify();
        AssertOnly(CheckNow(), 2);
        Mapping."Run ID Column" := 'BifrostBatchNo';
        Mapping."Batch No. Column" := 'BifrostBatchNo';
        Mapping.Modify();
        // Same column, and it is not a uniqueidentifier.
        AssertOnly(CheckNow(), 2);
        Mapping."Run ID Column" := 'BifrostRunId';
        Mapping.Modify();
        Lib.AddField(Lib.MappingCode(), Customer.FieldNo("Statistics Group"), 'BifrostBatchNo', false);
        Findings := CheckNow();
        AssertOnly(Findings, 1);
        AssertHas(Findings, 'BifrostBatchNo');
        Lib.Cleanup();
    end;

    /// <summary>The key must be exactly one unique index, and no key column may allow NULL.</summary>
    [Test]
    procedure Key_NeedsExactUniqueIndexWithoutNull()
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        Customer: Record Customer;
        Findings: Text;
    begin
        Lib.CreateFixture();
        Lib.ClearIndexes();
        AssertOnly(CheckNow(), 1);
        // An index with one more column does not make the key unique.
        Lib.AddIndexColumn(2, 'No');
        Lib.AddIndexColumn(2, 'Name');
        AssertOnly(CheckNow(), 1);
        // The second index fits.
        Lib.AddIndexColumn(3, 'No');
        AssertOnly(CheckNow(), 0);
        // Both columns as key fit the first index, but Name allows NULL.
        MappingField.Get(Lib.MappingCode(), Customer.FieldNo(Name));
        MappingField."Key" := true;
        MappingField.Modify();
        Findings := CheckNow();
        AssertOnly(Findings, 1);
        AssertHas(Findings, 'NULL');
        MappingField.ModifyAll("Key", false);
        AssertOnly(CheckNow(), 1);
        Lib.Cleanup();
    end;

    /// <summary>A required column must be mapped, unless SQL Server or the app fills it.</summary>
    [Test]
    procedure RequiredColumn_ReportedUnlessFilled()
    var
        Findings: Text;
    begin
        Lib.CreateFixture();
        Lib.AddColumn('BifrostRunId', 'uniqueidentifier', 16, '');
        Lib.AddColumn('Filled1', 'int', 4, 'identity');
        Lib.AddColumn('Filled2', 'int', 4, 'computed');
        Lib.AddColumn('Filled3', 'timestamp', 8, '');
        Lib.AddColumn('Filled4', 'datetime2', 8, 'generated');
        Lib.AddColumn('Filled5', 'int', 4, 'default');
        AssertOnly(CheckNow(), 0);
        Lib.AddColumn('Country', 'nvarchar', 20, '');
        Findings := CheckNow();
        AssertOnly(Findings, 1);
        AssertHas(Findings, 'Country');
        Lib.Cleanup();
    end;

    /// <summary>A mapped column must exist, be mapped once and not be filled by SQL Server.</summary>
    [Test]
    procedure MappedColumn_MissingTwiceOrGenerated()
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        Customer: Record Customer;
        Trait: Text;
        Findings: Text;
    begin
        Lib.CreateFixture();
        Lib.AddField(Lib.MappingCode(), Customer.FieldNo("Name 2"), 'Name', false);
        Findings := CheckNow();
        AssertOnly(Findings, 1);
        AssertHas(Findings, 'Name');
        MappingField.Get(Lib.MappingCode(), Customer.FieldNo("Name 2"));
        // The spelling must match: the database can be case-sensitive.
        MappingField."External Column" := 'NAME';
        MappingField.Modify();
        Findings := CheckNow();
        AssertOnly(Findings, 1);
        AssertHas(Findings, 'NAME');
        MappingField."External Column" := '';
        MappingField.Modify();
        AssertOnly(CheckNow(), 1);
        MappingField.Delete();
        foreach Trait in 'identity,computed,generated'.Split(',') do begin
            Lib.AddColumn('Name', 'nvarchar', 200, Trait);
            AssertOnly(CheckNow(), 1);
        end;
        Lib.AddColumn('Name', 'timestamp', 8, '');
        AssertOnly(CheckNow(), 1);
        Lib.Cleanup();
    end;

    /// <summary>Text lengths are compared in characters, for each kind of text column.</summary>
    [Test]
    procedure TextLength_PerColumnType()
    var
        Notes: List of [Text];
        DataTypes: Dictionary of [Integer, Text];
    begin
        // Customer Name holds 100 characters.
        Lib.CreateFixture();
        Lib.AddColumn('Name', 'nvarchar', 198, 'nullable');
        AssertHas(CheckNow(), 'nvarchar(99)');
        Lib.AddColumn('Name', 'nvarchar', -1, 'nullable');
        AssertOnly(CheckNow(), 0);
        Lib.AddColumn('Name', 'nchar', 200, 'nullable');
        AssertOnly(CheckNow(), 0);
        Lib.AddColumn('Name', 'varchar', 299, 'nullable utf8');
        AssertOnly(CheckNow(), 1);
        Lib.AddColumn('Name', 'varchar', 300, 'nullable utf8');
        AssertOnly(CheckNow(Notes, DataTypes), 0);
        Assert.AreEqual(0, Notes.Count(), 'UTF-8 loses nothing');
        Lib.AddColumn('Name', 'varchar', 99, 'nullable');
        AssertOnly(CheckNow(), 1);
        // A code page can lose characters: a note, not a finding.
        Lib.AddColumn('Name', 'varchar', 100, 'nullable');
        AssertOnly(CheckNow(Notes, DataTypes), 0);
        Assert.AreEqual(1, Notes.Count(), 'Note about the code page');
        Assert.IsTrue(Notes.Get(1).Contains('Name'), Notes.Get(1));
        Lib.AddColumn('Name', 'ntext', 16, 'nullable');
        AssertOnly(CheckNow(), 1);
        Lib.Cleanup();
    end;

    /// <summary>Each Business Central type fits its listed column types and no other.</summary>
    [Test]
    procedure DataTypes_FitOrAreRefused()
    var
        Customer: Record Customer;
        Entry: Record "Cust. Ledger Entry";
    begin
        Lib.CreateFixture();
        VerifyType(Database::Customer, Customer.FieldNo("Statistics Group"), 'int,bigint', 'smallint,decimal,nvarchar');
        VerifyType(Database::Customer, Customer.FieldNo("Budgeted Amount"), 'decimal,numeric', 'float,money,int');
        VerifyType(Database::Customer, Customer.FieldNo("Prices Including VAT"), 'bit', 'int,tinyint');
        VerifyType(Database::Customer, Customer.FieldNo("Last Date Modified"), 'date,datetime2', 'datetime,nvarchar');
        VerifyType(Database::Customer, Customer.FieldNo("Last Modified Date Time"), 'datetime2,datetimeoffset', 'datetime,date');
        VerifyType(Database::Customer, Customer.FieldNo("Currency Id"), 'uniqueidentifier', 'nvarchar');
        VerifyType(Database::Customer, Customer.FieldNo(Blocked), 'int', 'bigint,nvarchar');
        VerifyType(Database::"Cust. Ledger Entry", Entry.FieldNo("Closed at Date"), 'date', 'time');
        Lib.Cleanup();
    end;

    /// <summary>FlowFields, BLOB and media fields, missing fields and a bad filter are refused.</summary>
    [Test]
    procedure SourceFields_NotAllowed()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Customer: Record Customer;
    begin
        Lib.CreateFixture();
        Lib.AddColumn('Extra', 'decimal', 17, 'nullable');
        AssertExtraField(Customer.FieldNo(Balance));
        AssertExtraField(Customer.FieldNo("Date Filter"));
        AssertExtraField(Customer.FieldNo(Image));
        AssertExtraField(99999);
        Mapping.Get(Lib.MappingCode());
        // The platform ignores such a filter, and every customer would be selected.
        Mapping."Table Filter" := 'WHERE(Field99999=1(X))';
        Mapping.Modify();
        AssertOnly(CheckNow(), 1);
        Mapping."Table Filter" := 'WHERE(Field1=1(10000..20000),Field99999=1(X))';
        Mapping.Modify();
        AssertOnly(CheckNow(), 1);
        Mapping."Table Filter" := 'not a view';
        Mapping.Modify();
        AssertOnly(CheckNow(), 1);
        Customer.SetRange("No.", '10000', '20000');
        Customer.SetRange("Last Date Modified", 20260101D, 20261231D);
        Customer.SetRange(Name, 'A (B), C=D');
        Mapping."Table Filter" := CopyStr(Customer.GetView(false), 1, MaxStrLen(Mapping."Table Filter"));
        Mapping.Modify();
        AssertOnly(CheckNow(), 0);
        Lib.Cleanup();
    end;

    /// <summary>The filter page shows the stored filter, and saves the changed one.</summary>
    [Test]
    [HandlerFunctions('TableFilterPageHandler')]
    procedure TableFilter_StoredFilterIsShownAndSaved()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Customer: Record Customer;
        MappingLookup: Codeunit "ODBC Mapping Lookup ori";
    begin
        Lib.CreateFixture();
        Mapping.Get(Lib.MappingCode());
        Customer.SetRange("No.", '10000', '20000');
        Mapping."Table Filter" := CopyStr(Customer.GetView(false), 1, MaxStrLen(Mapping."Table Filter"));
        Assert.IsTrue(MappingLookup.EditTableFilter(Mapping), 'Saved');
        Assert.AreEqual('10000..20000', ShownFilter, 'The page shows the stored filter');
        Customer.Reset();
        Customer.SetView(Mapping."Table Filter");
        Assert.AreEqual('30000', Customer.GetFilter("No."), 'The changed filter is saved');
        Lib.Cleanup();
    end;

    /// <summary>A stored filter that no longer fits is not shown in part.</summary>
    [Test]
    [HandlerFunctions('TableFilterPageHandler')]
    procedure TableFilter_UnusableFilterIsNotShownInPart()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingLookup: Codeunit "ODBC Mapping Lookup ori";
    begin
        Lib.CreateFixture();
        Mapping.Get(Lib.MappingCode());
        Mapping."Table Filter" := 'WHERE(Field1=1(10000..20000),Field99999=1(X))';
        Assert.IsTrue(MappingLookup.EditTableFilter(Mapping), 'Saved');
        Assert.AreEqual('', ShownFilter, 'The page opens without a filter');
        Assert.AreEqual(0, StrPos(Mapping."Table Filter", 'Field99999'), 'The old filter is replaced');
        Lib.Cleanup();
    end;

    [FilterPageHandler]
    procedure TableFilterPageHandler(var SourceRef: RecordRef): Boolean
    var
        Customer: Record Customer;
        KeyField: FieldRef;
    begin
        KeyField := SourceRef.Field(Customer.FieldNo("No."));
        ShownFilter := KeyField.GetFilter();
        KeyField.SetRange('30000');
        exit(true);
    end;

    /// <summary>Tables of this app and of Foundation are refused by owner, and restricted tables by the read rules.</summary>
    [Test]
    procedure SourceTable_NotAllowed()
    var
        Findings: Text;
    begin
        Lib.CreateFixture();
        SetSourceTable(Database::"ODBC Relay Connection ori");
        AssertHas(CheckNow(), 'Bifr');
        SetSourceTable(Database::"Setup ori");
        AssertHas(CheckNow(), 'Bifr');
        SetSourceTable(Database::"ODBC Encoding Fixture ori");
        // The test app is another owner, so only the missing fields are reported.
        Findings := CheckNow();
        Assert.IsFalse(Findings.Contains('Foundation'), Findings);
        // User: closed by the read rules of Foundation.
        SetSourceTable(2000000120);
        AssertHas(CheckNow(), 'Foundation');
        SetSourceTable(0);
        AssertOnly(CheckNow(), 1);
        SetSourceTable(99999999);
        AssertHas(CheckNow(), '99999999');
        Lib.Cleanup();
    end;

    /// <summary>The row cap is 1 to 1,000 and a batch has at least one row, also when saved from code.</summary>
    [Test]
    procedure Limits_OutsideRange()
    var
        Mapping: Record "ODBC Write Mapping ori";
    begin
        Lib.CreateFixture();
        Mapping.Get(Lib.MappingCode());
        Assert.AreEqual(1000, Mapping."Row Cap", 'Default row cap');
        Assert.AreEqual(100, Mapping."Rows per Batch", 'Default rows per batch');
        SetLimits(1001, 100);
        AssertOnly(CheckNow(), 1);
        SetLimits(0, 100);
        AssertOnly(CheckNow(), 1);
        SetLimits(1, 0);
        AssertOnly(CheckNow(), 1);
        SetLimits(1, 1);
        AssertOnly(CheckNow(), 0);
        Lib.Cleanup();
    end;

    /// <summary>The source must exist, be a write source and have a database alias. No call is made otherwise.</summary>
    [Test]
    procedure WriteSource_NotUsable()
    var
        Source: Record "ODBC Source ori";
        Mapping: Record "ODBC Write Mapping ori";
        Request: JsonObject;
    begin
        Lib.CreateFixture();
        Source.Get(Lib.SourceCode());
        Source."Database Alias" := '';
        Source.Modify();
        AssertOnly(CheckNow(), 1);
        Mapping.Get(Lib.MappingCode());
        Mapping."ODBC Source Code" := 'XM125-NONE';
        Mapping.Modify();
        AssertHas(CheckNow(), 'XM125-NONE');
        Mapping."ODBC Source Code" := '';
        Mapping.Modify();
        AssertOnly(CheckNow(), 1);
        Mapping."External Table" := '';
        Mapping.Modify();
        AssertOnly(CheckNow(), 2);
        Assert.AreEqual(0, Mock.GetRequest(Request), 'No call');
        Lib.Cleanup();
    end;

    /// <summary>When the catalogue cannot be read, the check says so and names no missing column.</summary>
    [Test]
    procedure Catalogue_NotRead()
    var
        Findings: Text;
    begin
        Lib.CreateFixture();
        Lib.SetDatabase('PostgreSQL');
        Findings := CheckNow();
        AssertOnly(Findings, 1);
        AssertHas(Findings, 'PostgreSQL');
        Lib.ResetCatalogue();
        Lib.TruncateColumns();
        Findings := CheckNow();
        AssertOnly(Findings, 1);
        Assert.IsFalse(Findings.Contains('BifrostRunId'), Findings);
        Lib.ResetCatalogue();
        Mock.SetReplyFor('FROM sys.columns', '{"columns":["x"],"rows":[{"x":1}]}');
        Findings := CheckNow();
        AssertOnly(Findings, 1);
        Assert.IsFalse(Findings.Contains('BifrostRunId'), Findings);
        Mock.Fail();
        AssertOnly(CheckNow(), 1);
        // An empty answer: the table is missing or the login may not see it.
        Lib.ResetCatalogue();
        Lib.ClearCatalogue();
        Lib.ClearIndexes();
        Findings := CheckNow();
        AssertOnly(Findings, 1);
        AssertHas(Findings, 'dbo.Customer');
        Lib.Cleanup();
    end;

    /// <summary>Schema and table travel as parameters, never inside the SQL, and only reads are sent.</summary>
    [Test]
    procedure Catalogue_NamesAreParameters()
    var
        Request: JsonObject;
        Parameters: JsonArray;
        Token: JsonToken;
    begin
        Lib.CreateFixture();
        AssertOnly(CheckNow(), 0);
        Assert.AreEqual(3, Mock.GetRequest(Request), 'Connection test, columns and indexes');
        Assert.IsTrue(Request.GetBoolean('readOnly'), 'Read only');
        Assert.IsFalse(Request.GetText('query').Contains('dbo'), 'No name in the SQL');
        Parameters := Request.GetArray('parameters');
        Assert.AreEqual(2, Parameters.Count(), 'Two parameters');
        Parameters.Get(0, Token);
        Assert.AreEqual('dbo', Token.AsValue().AsText(), 'Schema');
        Parameters.Get(1, Token);
        Assert.AreEqual('Customer', Token.AsValue().AsText(), 'Table');
        Lib.Cleanup();
    end;

    /// <summary>The findings are translated.</summary>
    [Test]
    procedure Findings_InBothLanguages()
    var
        Previous: Integer;
        English: Text;
        Icelandic: Text;
    begin
        Lib.CreateFixture();
        Lib.RemoveColumn('BifrostRunId');
        Previous := GlobalLanguage();
        GlobalLanguage(1033);
        English := CheckNow();
        GlobalLanguage(1039);
        Icelandic := CheckNow();
        GlobalLanguage(Previous);
        AssertHas(English, 'has no run ID column named BifrostRunId');
        AssertHas(Icelandic, 'keyrslukenni sem heitir BifrostRunId');
        Lib.Cleanup();
    end;

    local procedure VerifyType(TableNo: Integer; FieldNo: Integer; Accepted: Text; Refused: Text)
    var
        TypeName: Text;
    begin
        foreach TypeName in Accepted.Split(',') do
            Assert.AreEqual(0, CountTypeFindings(TableNo, FieldNo, TypeName), StrSubstNo('Table %1 field %2 to %3', TableNo, FieldNo, TypeName));
        foreach TypeName in Refused.Split(',') do
            Assert.AreEqual(1, CountTypeFindings(TableNo, FieldNo, TypeName), StrSubstNo('Table %1 field %2 to %3', TableNo, FieldNo, TypeName));
    end;

    local procedure CountTypeFindings(TableNo: Integer; FieldNo: Integer; TypeName: Text) Result: Integer
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        Findings: Text;
    begin
        MappingField.SetRange("Mapping Code", Lib.MappingCode());
        MappingField.DeleteAll();
        SetSourceTable(TableNo);
        Lib.AddField(Lib.MappingCode(), FieldNo, 'Extra', false);
        Lib.AddColumn('Extra', TypeName, 40, 'nullable');
        Findings := CheckNow();
        // The other findings of this short mapping do not name the column.
        if Findings.Contains('Extra') then
            Result := 1;
    end;

    local procedure AssertExtraField(FieldNo: Integer)
    var
        MappingField: Record "ODBC Write Mapping Field ori";
    begin
        Lib.AddField(Lib.MappingCode(), FieldNo, 'Extra', false);
        Assert.AreNotEqual('', CheckNow(), StrSubstNo('Field %1 must be refused', FieldNo));
        MappingField.Get(Lib.MappingCode(), FieldNo);
        MappingField.Delete();
        AssertOnly(CheckNow(), 0);
    end;

    local procedure SetSourceTable(TableNo: Integer)
    var
        Mapping: Record "ODBC Write Mapping ori";
    begin
        Mapping.Get(Lib.MappingCode());
        Mapping."Source Table ID" := TableNo;
        Mapping.Modify();
    end;

    local procedure SetLimits(RowCap: Integer; RowsPerBatch: Integer)
    var
        Mapping: Record "ODBC Write Mapping ori";
    begin
        Mapping.Get(Lib.MappingCode());
        Mapping."Row Cap" := RowCap;
        Mapping."Rows per Batch" := RowsPerBatch;
        Mapping.Modify();
    end;

    local procedure CheckNow(): Text
    var
        Notes: List of [Text];
        DataTypes: Dictionary of [Integer, Text];
    begin
        exit(CheckNow(Notes, DataTypes));
    end;

    // One finding per line.
    local procedure CheckNow(var Notes: List of [Text]; var DataTypes: Dictionary of [Integer, Text]): Text
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingCheck: Codeunit "ODBC Mapping Check ori";
        NullFields: List of [Integer];
        Findings: List of [Text];
    begin
        Mapping.Get(Lib.MappingCode());
        MappingCheck.Check(Mapping, Findings, Notes, DataTypes, NullFields);
        exit(MappingCheck.ToLines(Findings));
    end;

    local procedure AssertOnly(Findings: Text; Expected: Integer)
    begin
        Assert.AreEqual(Expected, Findings.Split('\- ').Count() - 1, 'Number of findings: ' + Findings);
    end;

    local procedure AssertHas(Findings: Text; Expected: Text)
    begin
        Assert.IsTrue(Findings.Contains(Expected), 'Expected ' + Expected + ' in: ' + Findings);
    end;
}
