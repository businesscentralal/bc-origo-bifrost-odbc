namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Tests issue 126: the statement, the parameters and the batches of a write mapping. Built batches go through
/// ODBC Client.Execute to the mock transport, and the tests read the request there.
/// </summary>
codeunit 98181 "ODBC Write Batches Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Record "ODBC Write Fixture ori";
        Assert: Codeunit "Library Assert";
        Lib: Codeunit "ODBC Mapping Lib ori";
        Mock: Codeunit "ODBC Mock Transport ori";
        ClientTypeStub: Codeunit "ODBC Client Type Stub ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        RunIdTok: Label '{0D60C215-6C5D-4A5B-9F0E-7B1C2D3E4F50}', Locked = true;

    /// <summary>AC1: the exact statement, with one placeholder per value and no value in the text.</summary>
    [Test]
    procedure Statement_NamesFromMappingValuesAsParameters()
    var
        Request: JsonObject;
        Parameters: JsonArray;
        SqlText: Text;
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Code Value"), 'No', 'nvarchar', 40, true);
        AddMapped(Fixture.FieldNo("Text Value"), 'Name', 'nvarchar', 4096, false);
        AddRow(1, 'A1', 'Robert''); DROP TABLE Customer;--');
        AddRow(2, 'A2', '?');
        Release(100);
        Execute(BuildAll(), 1, Request);
        SqlText := Request.GetText('query');
        Assert.AreEqual(
            'MERGE INTO [dbo].[Customer] WITH (HOLDLOCK) AS t USING (SELECT v.*, CAST(? AS uniqueidentifier) AS [c3], CAST(? AS int) AS [c4] ' +
            'FROM (VALUES (CAST(? AS nvarchar(20)), CAST(? AS nvarchar(2048))), (CAST(? AS nvarchar(20)), CAST(? AS nvarchar(2048)))) AS v ([c1], [c2])) AS s ' +
            'ON t.[No] = s.[c1] WHEN MATCHED THEN UPDATE SET [Name] = s.[c2], [BifrostRunId] = s.[c3], [BifrostBatchNo] = s.[c4] ' +
            'WHEN NOT MATCHED THEN INSERT ([No], [Name], [BifrostRunId], [BifrostBatchNo]) VALUES (s.[c1], s.[c2], s.[c3], s.[c4]);',
            SqlText, 'Statement');
        Parameters := Request.GetArray('parameters');
        Assert.AreEqual('["{0D60C215-6C5D-4A5B-9F0E-7B1C2D3E4F50}",1,"A1","Robert''); DROP TABLE Customer;--","A2","?"]', AsText(Parameters), 'Parameters');
        Assert.AreEqual(Parameters.Count(), CountPlaceholders(SqlText), 'One parameter per placeholder');
        Finish();
    end;

    /// <summary>AC1: a bracket in a name is doubled, and a column named like an alias does not clash.</summary>
    [Test]
    procedure Statement_NamesAreQuoted()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Statement: Codeunit "ODBC Write Statement ori";
        SqlText: Text;
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Code Value"), 'c1', 'varchar', 60, true);
        AddMapped(Fixture.FieldNo("Text Value"), 'a]; DROP TABLE x;--', 'varchar', -1, false);
        AddMapped(Fixture.FieldNo("Text Value 2"), 'Long', 'char', 8000, false);
        Mapping.Get(Lib.MappingCode());
        Mapping."External Schema" := 'd]o';
        Mapping."External Table" := 'Order Details';
        Mapping.Modify();
        StoreTypes();
        Assert.IsTrue(Statement.Load(Mapping), 'Loaded');
        SqlText := Statement.GetSql(1);
        Assert.IsTrue(SqlText.StartsWith('MERGE INTO [d]]o].[Order Details] WITH (HOLDLOCK) AS t '), SqlText);
        Assert.IsTrue(SqlText.Contains('UPDATE SET [a]]; DROP TABLE x;--] = s.[c2], '), SqlText);
        Assert.IsTrue(SqlText.Contains('ON t.[c1] = s.[c1] WHEN'), SqlText);
        // varchar and char travel as nvarchar, and more than 4,000 characters as nvarchar(max).
        Assert.IsTrue(SqlText.Contains('(VALUES (CAST(? AS nvarchar(60)), CAST(? AS nvarchar(max)), CAST(? AS nvarchar(max))))'), SqlText);
        Finish();
    end;

    /// <summary>AC1: a mapping of key columns only still updates the run ID and the batch number.</summary>
    [Test]
    procedure Statement_CompositeKeyOnly()
    var
        Request: JsonObject;
        SqlText: Text;
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'int', 4, true);
        AddMapped(Fixture.FieldNo("Code Value"), 'No', 'nvarchar', 40, true);
        AddRow(1, 'A1', '');
        Release(100);
        Execute(BuildAll(), 1, Request);
        SqlText := Request.GetText('query');
        Assert.IsTrue(SqlText.Contains(' ON t.[Entry] = s.[c1] AND t.[No] = s.[c2] WHEN MATCHED THEN UPDATE SET [BifrostRunId] = s.[c3], [BifrostBatchNo] = s.[c4] WHEN'), SqlText);
        Finish();
    end;

    /// <summary>AC1: a stored data type that is not a known type never reaches the statement.</summary>
    [Test]
    procedure Statement_UnknownDataTypeIsNotUsed()
    var
        Statement: Codeunit "ODBC Write Statement ori";
        TypeName: Text;
        TypeText: Text;
        Size: Integer;
        Scale: Integer;
    begin
        foreach TypeText in 'int); DROP TABLE x|nvarchar(20|nvarchar(2)0)|nvarchar(a)|nvarchar(1,2)|decimal(5)|decimal(5,2,1)|xml||text'.Split('|') do
            Assert.IsFalse(Statement.ParseType(TypeText, TypeName, Size, Scale), TypeText);
        Assert.IsTrue(Statement.ParseType('decimal(38,20)', TypeName, Size, Scale), 'decimal');
        Assert.AreEqual('decimal 38 20', StrSubstNo('%1 %2 %3', TypeName, Size, Scale), 'Parts');
        Assert.IsTrue(Statement.ParseType('nvarchar(max)', TypeName, Size, Scale), 'max');
        Assert.AreEqual(-1, Size, 'max');
    end;

    /// <summary>AC2: 1,023 and 1,024 values are one batch, 1,025 values are two, and no row is lost or repeated.</summary>
    [Test]
    procedure ParameterLimit_OneColumn()
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'int', 4, true);
        Release(5000);
        AddRows(1021);
        AssertBatches('1023');
        AddRow(1022, '', '');
        AssertBatches('1024');
        AddRow(1023, '', '');
        AssertBatches('1024,3');
        Finish();
    end;

    /// <summary>AC2: with two and three columns the nearest row counts on each side of the limit.</summary>
    [Test]
    procedure ParameterLimit_MoreColumns()
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'int', 4, true);
        AddMapped(Fixture.FieldNo("Boolean Value"), 'Active', 'bit', 1, false);
        Release(5000);
        AddRows(510);
        AssertBatches('1022');
        AddRow(511, '', '');
        AssertBatches('1024');
        AddRow(512, '', '');
        AssertBatches('1024,4');
        AddMapped(Fixture.FieldNo("BigInteger Value"), 'Big', 'bigint', 8, false);
        Release(5000);
        // 340 rows of three values and the two for the batch are 1,022 values; one more row would give 1,025.
        AssertBatches('1022,518');
        Finish();
    end;

    /// <summary>AC2: the rows per batch of the mapping are a lower limit.</summary>
    [Test]
    procedure RowsPerBatch_AreKept()
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'int', 4, true);
        AddRows(5);
        Release(2);
        AssertBatches('4,4,3');
        Release(5);
        AssertBatches('7');
        Release(1);
        AssertBatches('3,3,3,3,3');
        Finish();
    end;

    /// <summary>AC2: one row can have 1,022 columns and not 1,023.</summary>
    [Test]
    procedure TooManyColumns_IsRefused()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        Statement: Codeunit "ODBC Write Statement ori";
        Batches: Codeunit "ODBC Write Batches ori";
        Refused: Dictionary of [Guid, List of [Text]];
        SystemIds: List of [Guid];
        Index: Integer;
    begin
        Initialize();
        for Index := 1 to 1022 do begin
            MappingField."Mapping Code" := Lib.MappingCode();
            MappingField."Field No." := Index;
            MappingField."External Column" := 'C' + Format(Index, 0, 9);
            MappingField."External Data Type" := 'int';
            MappingField."Key" := Index = 1;
            MappingField.Insert();
        end;
        Mapping.Get(Lib.MappingCode());
        Assert.IsTrue(Statement.Load(Mapping), 'Loaded with 1,022');
        Assert.AreEqual(1, Statement.GetMaxRows(100), '1,022 columns');
        Assert.AreEqual(1024, CountPlaceholders(Statement.GetSql(1)), 'Placeholders');
        MappingField."Field No." := 1023;
        MappingField."External Column" := 'C1023';
        MappingField.Insert();
        Assert.IsTrue(Statement.Load(Mapping), 'Loaded with 1,023');
        Assert.AreEqual(0, Statement.GetMaxRows(100), '1,023 columns');
        asserterror Batches.Check(Mapping, SystemIds, Refused);
        Assert.IsTrue(GetLastErrorText().Contains('1023') or GetLastErrorText().Contains('1,023') or GetLastErrorText().Contains('1.023'), GetLastErrorText());
        Finish();
    end;

    /// <summary>AC2: a batch is split before the sealed request passes 1 MiB. The real sealed body is measured.</summary>
    [Test]
    procedure RequestSize_StaysUnderOneMebibyte()
    var
        Batches: Codeunit "ODBC Write Batches ori";
        Request: JsonObject;
        LongText: Text;
        BatchNo: Integer;
        BodySize: Integer;
        RowCount: Integer;
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'int', 4, true);
        AddMapped(Fixture.FieldNo("Text Value"), 'Text1', 'nvarchar', 4096, false);
        AddMapped(Fixture.FieldNo("Text Value 2"), 'Text2', 'nvarchar', -1, false);
        // The euro sign takes three bytes in UTF-8, so a row is about 12 KB.
        LongText := PadStr('', 2048, '€');
        for RowCount := 1 to 70 do begin
            AddRow(RowCount, '', LongText);
            Fixture."Text Value 2" := CopyStr(LongText, 1, MaxStrLen(Fixture."Text Value 2"));
            Fixture.Modify();
        end;
        Release(1000);
        Batches := BuildAll();
        Assert.AreEqual(2, Batches.Count(), 'Batches');
        AssertComplete(Batches);
        for BatchNo := 1 to 2 do begin
            Execute(Batches, BatchNo, Request);
            BodySize := SealedBodySize(Request);
            Assert.IsTrue(BodySize <= 1048576, StrSubstNo('Batch %1 has %2 bytes', BatchNo, BodySize));
            // The first batch is full: one more row of 16 KB sealed would not fit.
            if BatchNo = 1 then
                Assert.IsTrue(BodySize > 1048576 - 24576, StrSubstNo('Batch 1 has only %1 bytes', BodySize));
        end;
        Finish();
    end;

    /// <summary>AC2: one record that is too large alone is refused with its SystemId, and nothing is cut.</summary>
    [Test]
    procedure RequestSize_OneRecordTooLarge()
    var
        Batches: Codeunit "ODBC Write Batches ori";
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'int', 4, true);
        AddMapped(Fixture.FieldNo("Text Value"), 'Text1', 'nvarchar', 4096, false);
        AddRow(1, '', 'short');
        AddRow(2, '', PadStr('', 2048, 'þ'));
        Release(100);
        Batches.LowerRequestLimit(8192);
        asserterror Batches.Build(Lib.MappingCode(), RunIdTok, AllIds());
        AssertRefusedIds(2, 1);
        Fixture."Text Value" := 'short';
        Fixture.Modify();
        Batches.Build(Lib.MappingCode(), RunIdTok, AllIds());
        Assert.AreEqual(1, Batches.Count(), 'Both short records fit');
        // A limit above that of the agent has no effect.
        Batches.LowerRequestLimit(2000000000);
        Batches.Build(Lib.MappingCode(), RunIdTok, AllIds());
        Assert.AreEqual(1, Batches.Count(), 'Limit of the agent');
        Finish();
    end;

    /// <summary>AC3: the exact JSON of every type, with Icelandic letters. Runs in en-US and is-IS.</summary>
    [Test]
    procedure Values_ExactJsonOfEveryType()
    var
        Request: JsonObject;
        LongText: Text;
        LocalMoment: DateTime;
        UtcText: Text;
    begin
        Initialize();
        MapAllTypes();
        LongText := PadStr('', 2000, 'Þ') + ' æðisleg Ýsa "í" \ Öxarfirði €';
        LocalMoment := CreateDateTime(DMY2Date(24, 12, 2026), 134530.123T);
        AddRow(1, 'ÞÆÖ-1', LongText);
        Fixture."Text Value 2" := '1.234,56';
        Fixture."Decimal Value" := -1234567.8901234;
        Fixture."Date Value" := DMY2Date(1, 2, 2026);
        Fixture."Time Value" := 134530.123T;
        Fixture."DateTime Value" := LocalMoment;
        Fixture."Guid Value" := RunIdTok;
        Fixture."Boolean Value" := true;
        Fixture."BigInteger Value" := 9007199254740993L;
        Fixture."Option Value" := Fixture."Option Value"::Two;
        Fixture.Modify();
        Release(100);
        Execute(BuildAll(), 1, Request);
        UtcText := Format(LocalMoment, 0, 9);
        Assert.IsTrue(UtcText.EndsWith('.123Z'), UtcText);
        AssertValue(Request, 0, '1');
        AssertValue(Request, 1, '"ÞÆÖ-1"');
        AssertValue(Request, 2, '"' + PadStr('', 2000, 'Þ') + ' æðisleg Ýsa \"í\" \\ Öxarfirði €"');
        AssertValue(Request, 3, '"1.234,56"');
        AssertValue(Request, 4, '-1234567.8901234');
        AssertValue(Request, 5, '"2026-02-01"');
        AssertValue(Request, 6, '"13:45:30.123"');
        AssertValue(Request, 7, '"' + UtcText + '"');
        AssertValue(Request, 8, '"{0D60C215-6C5D-4A5B-9F0E-7B1C2D3E4F50}"');
        AssertValue(Request, 9, 'true');
        AssertValue(Request, 10, '9007199254740993');
        AssertValue(Request, 11, '2');
        Finish();
    end;

    /// <summary>AC3: undefined dates and times are NULL; empty text, 0, false and an empty Guid are values.</summary>
    [Test]
    procedure Values_Empty()
    var
        Request: JsonObject;
        Parameters: JsonArray;
        Token: JsonToken;
        Index: Integer;
    begin
        Initialize();
        MapAllTypes();
        AddRow(0, '', '');
        Release(100);
        Execute(BuildAll(), 1, Request);
        AssertValue(Request, 0, '0');
        AssertValue(Request, 1, '""');
        AssertValue(Request, 2, '""');
        AssertValue(Request, 5, 'null');
        AssertValue(Request, 6, 'null');
        AssertValue(Request, 7, 'null');
        AssertValue(Request, 8, '"{00000000-0000-0000-0000-000000000000}"');
        AssertValue(Request, 9, 'false');
        AssertValue(Request, 10, '0');
        AssertValue(Request, 11, '0');
        Parameters := Request.GetArray('parameters');
        Parameters.Get(2 + 4, Token);
        Assert.AreEqual(0, Token.AsValue().AsDecimal(), 'Decimal');
        // Columns that do not allow NULL refuse the three undefined values and accept the others.
        for Index := 5 to 7 do begin
            SetNullable(Index, false);
            Release(100);
            asserterror BuildAll();
            AssertRefusedIds(0, 1);
            Assert.IsTrue(GetLastErrorText().Contains('NULL'), GetLastErrorText());
            SetNullable(Index, true);
        end;
        for Index := 1 to 4 do
            SetNullable(Index, false);
        for Index := 8 to 11 do
            SetNullable(Index, false);
        Release(100);
        Assert.AreEqual(1, BuildAll().Count(), 'Empty text, 0, false and an empty Guid');
        Finish();
    end;

    /// <summary>AC3: midnight is a value, and zeros at the end are not extra digits.</summary>
    [Test]
    procedure Values_Boundaries()
    var
        Request: JsonObject;
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'bigint', 8, true);
        AddMapped(Fixture.FieldNo("Decimal Value"), 'Amount', 'decimal', 5, false);
        Lib.SetPrecision('Amount', 5, 2);
        AddMapped(Fixture.FieldNo("Time Value"), 'At', 'time', 5, false);
        Lib.SetPrecision('At', 16, 0);
        AddMapped(Fixture.FieldNo("Code Value"), 'No', 'nvarchar', 40, false);
        AddRow(1, '12345678901234567890', '');
        Fixture."Decimal Value" := -999.99;
        Fixture."Time Value" := 000000T;
        Fixture.Modify();
        Release(100);
        Execute(BuildAll(), 1, Request);
        AssertValue(Request, 0, '1');
        AssertValue(Request, 1, '"12345678901234567890"');
        AssertValue(Request, 2, '-999.99');
        AssertValue(Request, 3, '"00:00:00"');
        Fixture."Decimal Value" := 0.10;
        Fixture.Modify();
        Assert.AreEqual(1, BuildAll().Count(), 'A zero before the point is not a digit');
        Lib.SetPrecision('Amount', 38, 20);
        Fixture."Decimal Value" := 0.000000000000000001;
        Fixture.Modify();
        Release(100);
        Execute(BuildAll(), 1, Request);
        AssertValue(Request, 2, '0.00000000000000000100');
        // Business Central rounds more than 18 decimals itself, so the text never hides a value.
        Fixture."Decimal Value" := 0.00000000000000000001;
        Assert.AreEqual(0, Fixture."Decimal Value", 'Rounded by Business Central');
        Finish();
    end;

    /// <summary>AC3: a value that the column would round or cut is refused by name.</summary>
    [Test]
    procedure Values_ThatWouldBeRoundedAreRefused()
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'int', 4, true);
        AddMapped(Fixture.FieldNo("Decimal Value"), 'Amount', 'decimal', 5, false);
        Lib.SetPrecision('Amount', 5, 2);
        AddMapped(Fixture.FieldNo("Date Value"), 'Day', 'date', 3, false);
        AddMapped(Fixture.FieldNo("Time Value"), 'At', 'time', 5, false);
        Lib.SetPrecision('At', 16, 2);
        AddMapped(Fixture.FieldNo("DateTime Value"), 'Moment', 'datetimeoffset', 10, false);
        Lib.SetPrecision('Moment', 30, 0);
        AddRow(1, '', '');
        Release(100);
        AssertRefusedDecimal(0.001);
        AssertRefusedDecimal(1000);
        AssertRefusedDecimal(-1000.5);
        // The smallest decimal that Business Central holds.
        AssertRefusedDecimal(0.000000000000000001);
        Fixture."Decimal Value" := 0;
        Fixture."Date Value" := ClosingDate(DMY2Date(31, 12, 2026));
        AssertRefused('Date Value');
        Fixture."Date Value" := DMY2Date(31, 12, 2026);
        Fixture."Time Value" := 101010.123T;
        AssertRefused('Time Value');
        Fixture."Time Value" := 101010.120T;
        Fixture."DateTime Value" := CreateDateTime(DMY2Date(31, 12, 2026), 101010.5T);
        AssertRefused('DateTime Value');
        Fixture."DateTime Value" := CreateDateTime(DMY2Date(31, 12, 2026), 101010T);
        Fixture.Modify();
        Assert.AreEqual(1, BuildAll().Count(), 'All values fit');
        Finish();
    end;

    /// <summary>AC3: text is refused and never cut when the field has become longer than its column.</summary>
    [Test]
    procedure Values_TextLongerThanColumn()
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        Mapping: Record "ODBC Write Mapping ori";
        Batches: Codeunit "ODBC Write Batches ori";
        Refused: Dictionary of [Guid, List of [Text]];
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'int', 4, true);
        AddMapped(Fixture.FieldNo("Text Value"), 'Name', 'nvarchar', 4096, false);
        AddRow(1, '', 'Þórður');
        StoreTypes();
        MappingField.Get(Lib.MappingCode(), Fixture.FieldNo("Text Value"));
        MappingField."External Data Type" := 'nvarchar(6)';
        MappingField.Modify();
        Mapping.Get(Lib.MappingCode());
        Batches.Check(Mapping, AllIds(), Refused);
        Assert.AreEqual(0, Refused.Count(), 'Exactly as long as the column');
        Fixture."Text Value" := 'Þórður ';
        Fixture.Modify();
        Batches.Check(Mapping, AllIds(), Refused);
        Assert.AreEqual(1, Refused.Count(), 'One character more, a space');
        Assert.IsTrue(Refused.Get(Fixture.SystemId).Get(1).Contains('nvarchar(6)'), Refused.Get(Fixture.SystemId).Get(1));
        Finish();
    end;

    /// <summary>A blank key is refused for each type, while 0 and false are keys.</summary>
    [Test]
    procedure Key_Blank()
    var
        FieldNo: Integer;
    begin
        foreach FieldNo in KeyFieldNos() do begin
            Initialize();
            MapAllTypes();
            SetKey(FieldNo);
            AddRow(0, '', '');
            Release(100);
            if FieldNo in [1, 5, 10, 11, 12] then
                Assert.AreEqual(1, BuildAll().Count(), StrSubstNo('Field %1 is a valid key', FieldNo))
            else begin
                asserterror BuildAll();
                AssertRefusedIds(0, 1);
                Assert.IsTrue(GetLastErrorText().Contains(FieldName(FieldNo)), GetLastErrorText());
            end;
        end;
        Finish();
    end;

    /// <summary>Duplicate keys are found across batches, without regard to case or trailing spaces, and both records are named.</summary>
    [Test]
    procedure Key_DuplicateAcrossBatches()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Batches: Codeunit "ODBC Write Batches ori";
        Refused: Dictionary of [Guid, List of [Text]];
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Text Value"), 'Name', 'nvarchar', 4096, true);
        AddMapped(Fixture.FieldNo("Boolean Value"), 'Active', 'bit', 1, true);
        AddRow(1, '', 'Þór');
        AddRow(2, '', 'Other');
        AddRow(3, '', 'ÞÓR  ');
        AddRow(4, '', ' Þór');
        Release(1);
        asserterror BuildAll();
        AssertRefusedIds(1, 2);
        AssertRefusedIds(3, 2);
        Mapping.Get(Lib.MappingCode());
        Batches.Check(Mapping, AllIds(), Refused);
        Assert.AreEqual(2, Refused.Count(), 'Check returns the same two records');
        // Another value in the second key field makes the key different.
        Fixture.Get(3);
        Fixture."Boolean Value" := true;
        Fixture.Modify();
        Assert.AreEqual(4, BuildAll().Count(), 'One row per batch');
        Finish();
    end;

    /// <summary>A record that no longer exists and one that is listed twice are refused, together with every other fault.</summary>
    [Test]
    procedure Records_MissingOrTwice()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Batches: Codeunit "ODBC Write Batches ori";
        Refused: Dictionary of [Guid, List of [Text]];
        SystemIds: List of [Guid];
        MissingId: Guid;
        EmptyId: Guid;
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Code Value"), 'No', 'nvarchar', 40, true);
        AddMapped(Fixture.FieldNo("Date Value"), 'Day', 'date', 3, false);
        Release(100);
        Assert.AreEqual(0, BuildAll().Count(), 'No records give no batch');
        AddRow(1, 'A', '');
        MissingId := CreateGuid();
        SystemIds.Add(Fixture.SystemId);
        SystemIds.Add(MissingId);
        SystemIds.Add(Fixture.SystemId);
        SystemIds.Add(EmptyId);
        AddRow(2, '', '');
        Fixture."Date Value" := ClosingDate(DMY2Date(31, 12, 2026));
        Fixture.Modify();
        SystemIds.Add(Fixture.SystemId);
        Mapping.Get(Lib.MappingCode());
        Batches.Check(Mapping, SystemIds, Refused);
        Assert.AreEqual(4, Refused.Count(), 'Refused records');
        Assert.AreEqual(1, Refused.Get(MissingId).Count(), 'Missing');
        Assert.AreEqual(2, Refused.Get(Fixture.SystemId).Count(), 'Blank key and closing date');
        asserterror Batches.Build(Lib.MappingCode(), RunIdTok, SystemIds);
        Assert.IsTrue(GetLastErrorText().Contains(Format(MissingId, 0, 4)), GetLastErrorText());
        Assert.AreEqual(0, Batches.Count(), 'No batch after a refusal');
        Finish();
    end;

    /// <summary>A long list of refused records ends with the number that is not shown.</summary>
    [Test]
    procedure Refusal_ListIsShortened()
    var
        SystemIds: List of [Guid];
        Index: Integer;
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'int', 4, true);
        Release(100);
        for Index := 1 to 23 do
            SystemIds.Add(CreateGuid());
        asserterror BuildFor(SystemIds);
        Assert.AreEqual(21, GetLastErrorText().Split('\- ').Count() - 1, GetLastErrorText());
        Assert.IsTrue(GetLastErrorText().Contains(Format(SystemIds.Get(20), 0, 4)), 'Record 20');
        Assert.IsFalse(GetLastErrorText().Contains(Format(SystemIds.Get(21), 0, 4)), 'Record 21');
        Finish();
    end;

    /// <summary>Only a released and complete mapping is built, and only with a run ID.</summary>
    [Test]
    procedure Mapping_MustBeReleasedAndComplete()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Batches: Codeunit "ODBC Write Batches ori";
        Statement: Codeunit "ODBC Write Statement ori";
        Refused: Dictionary of [Guid, List of [Text]];
        EmptyId: Guid;
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'int', 4, true);
        AddRow(1, '', '');
        Mapping.Get(Lib.MappingCode());
        Assert.IsFalse(Statement.Load(Mapping), 'No data types yet');
        Commit();
        asserterror Batches.Check(Mapping, AllIds(), Refused);
        StoreTypes();
        Assert.IsTrue(Statement.Load(Mapping), 'With data types');
        asserterror BuildAll();
        Assert.IsTrue(GetLastErrorText().Contains(Lib.MappingCode()), GetLastErrorText());
        Release(100);
        asserterror Batches.Build(Lib.MappingCode(), EmptyId, AllIds());
        Batches.Build(Lib.MappingCode(), RunIdTok, AllIds());
        Assert.AreEqual(1, Batches.Count(), 'Released');
        Finish();
    end;

    /// <summary>Check mapping stores whether a column allows NULL, and a change of it sets a released mapping to Draft.</summary>
    [Test]
    procedure AllowsNull_StoredAndGuarded()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'int', 4, true);
        AddMapped(Fixture.FieldNo("Date Value"), 'Day', 'date', 3, false);
        Release(100);
        MappingField.Get(Lib.MappingCode(), Fixture.FieldNo("Entry No."));
        Assert.IsFalse(MappingField."Allows NULL", 'Key column');
        MappingField.Get(Lib.MappingCode(), Fixture.FieldNo("Date Value"));
        Assert.IsTrue(MappingField."Allows NULL", 'Date column');
        MappingField."Allows NULL" := false;
        MappingField.Modify();
        Mapping.Get(Lib.MappingCode());
        Assert.AreEqual(Mapping.Status::Draft, Mapping.Status, 'Draft after the change');
        StoreTypes();
        MappingField.Get(Lib.MappingCode(), Fixture.FieldNo("Date Value"));
        Assert.IsTrue(MappingField."Allows NULL", 'Read again');
        MappingField.Validate("External Column", 'Other');
        Assert.IsFalse(MappingField."Allows NULL", 'Unknown for another column');
        Finish();
    end;

    /// <summary>The card shows the statement for one row once the data types are stored, without values.</summary>
    [Test]
    procedure Card_SqlPreview()
    var
        Card: TestPage "ODBC Write Mapping Card ori";
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'int', 4, true);
        AddRow(4711, '', '');
        Card.OpenView();
        Card.GoToKey(Lib.MappingCode());
        Assert.AreEqual('', Card.SqlPreviewText.Value(), 'Before Check mapping');
        Card.Close();
        StoreTypes();
        Card.OpenView();
        Card.GoToKey(Lib.MappingCode());
        Assert.IsTrue(Card.SqlPreviewText.Value().StartsWith('MERGE INTO [dbo].[Customer] '), Card.SqlPreviewText.Value());
        Assert.AreEqual(3, CountPlaceholders(Card.SqlPreviewText.Value()), 'Placeholders');
        Assert.IsFalse(Card.SqlPreviewText.Editable(), 'Read-only');
        Card.Close();
        Finish();
    end;

    /// <summary>A user with BIFROST ODBCWrt ori builds batches, and one without read permission on the source table cannot.</summary>
    [Test]
    procedure Permissions_WriteUser()
    var
        Batches: Codeunit "ODBC Write Batches ori";
        SystemIds: List of [Guid];
    begin
        Initialize();
        AddMapped(Fixture.FieldNo("Entry No."), 'Entry', 'int', 4, true);
        AddRow(1, '', '');
        Release(100);
        SystemIds := AllIds();
        Commit();
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCWrt ori');
        asserterror Batches.Build(Lib.MappingCode(), RunIdTok, SystemIds);
        Assert.AreEqual('DB:ClientReadDenied', GetLastErrorCode(), GetLastErrorText());
        LowerPermissions.AddPermissionSet('ODBC Write Test ori');
        Batches.Build(Lib.MappingCode(), RunIdTok, SystemIds);
        Assert.AreEqual(1, Batches.Count(), 'Batches');
        LowerPermissions.SetOutsideO365Scope();
        Finish();
    end;

    local procedure Initialize()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        Source: Record "ODBC Source ori";
    begin
        LowerPermissions.SetOutsideO365Scope();
        Fixture.Reset();
        Fixture.DeleteAll();
        Lib.CreateFixture();
        // ODBC Client.Execute, which W5 uses, refuses a source that is read only.
        Source.Get(Lib.SourceCode());
        Source."Read Only" := false;
        Source.Modify();
        Lib.ClearCatalogue();
        Lib.AddColumn('BifrostRunId', 'uniqueidentifier', 16, 'nullable');
        Lib.AddColumn('BifrostBatchNo', 'int', 4, 'nullable');
        MappingField.SetRange("Mapping Code", Lib.MappingCode());
        MappingField.DeleteAll();
        Mapping.Get(Lib.MappingCode());
        Mapping."Source Table ID" := Database::"ODBC Write Fixture ori";
        Mapping.Modify();
    end;

    local procedure Finish()
    begin
        Fixture.Reset();
        Fixture.DeleteAll();
        Lib.Cleanup();
        Commit();
    end;

    // A key column is NOT NULL and part of the unique index; every other column allows NULL.
    local procedure AddMapped(FieldNo: Integer; ColumnName: Text; TypeName: Text; MaxLength: Integer; IsKey: Boolean)
    begin
        Lib.AddField(Lib.MappingCode(), FieldNo, ColumnName, IsKey);
        if IsKey then begin
            Lib.AddColumn(ColumnName, TypeName, MaxLength, '');
            Lib.AddIndexColumn(1, ColumnName);
        end else
            Lib.AddColumn(ColumnName, TypeName, MaxLength, 'nullable');
    end;

    local procedure MapAllTypes()
    begin
        AddMapped(1, 'F1', 'int', 4, true);
        AddMapped(2, 'F2', 'nvarchar', 40, false);
        AddMapped(3, 'F3', 'nvarchar', 4096, false);
        AddMapped(4, 'F4', 'varchar', -1, false);
        AddMapped(5, 'F5', 'decimal', 17, false);
        AddMapped(6, 'F6', 'date', 3, false);
        AddMapped(7, 'F7', 'time', 5, false);
        AddMapped(8, 'F8', 'datetime2', 8, false);
        AddMapped(9, 'F9', 'uniqueidentifier', 16, false);
        AddMapped(10, 'F10', 'bit', 1, false);
        AddMapped(11, 'F11', 'bigint', 8, false);
        AddMapped(12, 'F12', 'int', 4, false);
    end;

    local procedure KeyFieldNos() FieldNos: List of [Integer]
    var
        FieldNo: Integer;
    begin
        for FieldNo := 1 to 12 do
            FieldNos.Add(FieldNo);
    end;

    local procedure FieldName(FieldNo: Integer): Text
    var
        SourceRef: RecordRef;
    begin
        SourceRef.Open(Database::"ODBC Write Fixture ori");
        exit(SourceRef.Field(FieldNo).Name());
    end;

    local procedure SetKey(FieldNo: Integer)
    var
        MappingField: Record "ODBC Write Mapping Field ori";
    begin
        MappingField.SetRange("Mapping Code", Lib.MappingCode());
        MappingField.ModifyAll("Key", false);
        MappingField.Get(Lib.MappingCode(), FieldNo);
        MappingField."Key" := true;
        MappingField.Modify();
        Lib.ClearIndexes();
        Lib.AddIndexColumn(1, MappingField."External Column");
        Lib.SetNullable(MappingField."External Column", false);
    end;

    // Position 1 is the second mapped field.
    local procedure SetNullable(Position: Integer; Nullable: Boolean)
    begin
        Lib.SetNullable('F' + Format(Position + 1, 0, 9), Nullable);
    end;

    local procedure AddRow(EntryNo: Integer; CodeValue: Text; TextValue: Text)
    begin
        Fixture.Init();
        Fixture."Entry No." := EntryNo;
        Clear(Fixture.SystemId);
        Fixture."Code Value" := CopyStr(CodeValue, 1, MaxStrLen(Fixture."Code Value"));
        Fixture."Text Value" := CopyStr(TextValue, 1, MaxStrLen(Fixture."Text Value"));
        Fixture.Insert();
    end;

    local procedure AddRows(RowCount: Integer)
    var
        Index: Integer;
    begin
        for Index := 1 to RowCount do
            AddRow(Index, '', '');
    end;

    local procedure StoreTypes()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingCheck: Codeunit "ODBC Mapping Check ori";
        Findings: List of [Text];
        Notes: List of [Text];
        DataTypes: Dictionary of [Integer, Text];
        NullFields: List of [Integer];
    begin
        Mapping.Get(Lib.MappingCode());
        MappingCheck.Check(Mapping, Findings, Notes, DataTypes, NullFields);
        Assert.AreEqual('', MappingCheck.ToLines(Findings), 'Findings');
        MappingCheck.StoreDataTypes(Mapping.Code, DataTypes, NullFields);
    end;

    local procedure Release(RowsPerBatch: Integer)
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingRelease: Codeunit "ODBC Mapping Release ori";
    begin
        Mapping.Get(Lib.MappingCode());
        Mapping."Rows per Batch" := RowsPerBatch;
        Mapping.Modify();
        ClientTypeStub.SetClientType(ClientType::Web);
        BindSubscription(ClientTypeStub);
        MappingRelease.Release(Mapping.Code);
        UnbindSubscription(ClientTypeStub);
        // An asserterror in a test must not undo the setup.
        Commit();
    end;

    local procedure AllIds() SystemIds: List of [Guid]
    var
        AllRows: Record "ODBC Write Fixture ori";
    begin
        if AllRows.FindSet() then
            repeat
                SystemIds.Add(AllRows.SystemId);
            until AllRows.Next() = 0;
    end;

    local procedure BuildAll(): Codeunit "ODBC Write Batches ori"
    begin
        Commit();
        exit(BuildFor(AllIds()));
    end;

    local procedure BuildFor(SystemIds: List of [Guid]) Batches: Codeunit "ODBC Write Batches ori"
    begin
        Batches.Build(Lib.MappingCode(), RunIdTok, SystemIds);
    end;

    local procedure Execute(Batches: Codeunit "ODBC Write Batches ori"; BatchNo: Integer; var Request: JsonObject)
    var
        Client: Codeunit "ODBC Client ori";
        SystemIds: List of [Guid];
        Parameters: JsonArray;
        SqlText: Text;
    begin
        Batches.GetBatch(BatchNo, SystemIds, SqlText, Parameters);
        Mock.SetReplyFor('MERGE INTO', '{"affectedRows":' + Format(SystemIds.Count(), 0, 9) + '}');
        Assert.AreEqual(SystemIds.Count(), Client.Execute(Lib.SourceCode(), SqlText, Parameters), 'Affected rows');
        Mock.GetRequest(Request);
        Assert.IsFalse(Request.GetBoolean('readOnly'), 'Sent as Execute');
    end;

    // Expected holds the number of parameters of each batch.
    local procedure AssertBatches(Expected: Text)
    var
        Batches: Codeunit "ODBC Write Batches ori";
        SystemIds: List of [Guid];
        Parameters: JsonArray;
        Actual: TextBuilder;
        SqlText: Text;
        BatchNo: Integer;
    begin
        Batches := BuildAll();
        for BatchNo := 1 to Batches.Count() do begin
            Batches.GetBatch(BatchNo, SystemIds, SqlText, Parameters);
            if BatchNo > 1 then
                Actual.Append(',');
            Actual.Append(Format(Parameters.Count(), 0, 9));
            Assert.AreEqual(Parameters.Count(), CountPlaceholders(SqlText), 'Placeholders');
        end;
        Assert.AreEqual(Expected, Actual.ToText(), 'Values per batch');
        AssertComplete(Batches);
    end;

    // Every record once, in the order of the input, and with the number of its batch.
    local procedure AssertComplete(Batches: Codeunit "ODBC Write Batches ori")
    var
        SystemIds: List of [Guid];
        Expected: List of [Guid];
        Parameters: JsonArray;
        Token: JsonToken;
        SqlText: Text;
        BatchNo: Integer;
        Index: Integer;
        RowNo: Integer;
        ColumnCount: Integer;
    begin
        Expected := AllIds();
        for BatchNo := 1 to Batches.Count() do begin
            Batches.GetBatch(BatchNo, SystemIds, SqlText, Parameters);
            Parameters.Get(1, Token);
            Assert.AreEqual(BatchNo, Token.AsValue().AsInteger(), 'Batch number');
            ColumnCount := (Parameters.Count() - 2) div SystemIds.Count();
            for Index := 1 to SystemIds.Count() do begin
                RowNo += 1;
                Assert.AreEqual(Expected.Get(RowNo), SystemIds.Get(Index), 'SystemId');
                Parameters.Get(2 + (Index - 1) * ColumnCount, Token);
                Assert.AreEqual(RowNo, Token.AsValue().AsInteger(), 'Entry number');
            end;
        end;
        Assert.AreEqual(Expected.Count(), RowNo, 'Rows');
    end;

    local procedure AssertRefusedDecimal(NewValue: Decimal)
    begin
        Fixture."Decimal Value" := NewValue;
        AssertRefused('Decimal Value');
    end;

    local procedure AssertRefused(Name: Text)
    var
        Mapping: Record "ODBC Write Mapping ori";
        Batches: Codeunit "ODBC Write Batches ori";
        Refused: Dictionary of [Guid, List of [Text]];
    begin
        Fixture.Modify();
        Mapping.Get(Lib.MappingCode());
        Batches.Check(Mapping, AllIds(), Refused);
        Assert.AreEqual(1, Refused.Count(), StrSubstNo('%1: %2 must be refused', Name, Format(Fixture."Decimal Value", 0, 9)));
        Assert.AreEqual(1, Refused.Get(Fixture.SystemId).Count(), Name);
        Assert.IsTrue(Refused.Get(Fixture.SystemId).Get(1).Contains(Name), Refused.Get(Fixture.SystemId).Get(1));
    end;

    local procedure AssertRefusedIds(EntryNo: Integer; Expected: Integer)
    begin
        Fixture.Get(EntryNo);
        Assert.AreEqual(Expected, GetLastErrorText().Split('\- ').Count() - 1, GetLastErrorText());
        Assert.IsTrue(GetLastErrorText().Contains(Format(Fixture.SystemId, 0, 4)), GetLastErrorText());
    end;

    // Position 0 is the first mapped field of the first record.
    local procedure AssertValue(Request: JsonObject; Position: Integer; Expected: Text)
    var
        Token: JsonToken;
        Actual: Text;
    begin
        Request.GetArray('parameters').Get(2 + Position, Token);
        Token.WriteTo(Actual);
        Assert.AreEqual(Expected, Actual, StrSubstNo('Value %1', Position));
    end;

    local procedure AsText(Values: JsonArray) Result: Text
    begin
        Values.WriteTo(Result);
    end;

    local procedure CountPlaceholders(SqlText: Text): Integer
    begin
        exit(SqlText.Split('CAST(? AS ').Count() - 1);
    end;

    local procedure SealedBodySize(Request: JsonObject): Integer
    var
        Source: Record "ODBC Source ori";
        RelayTransport: Codeunit "ODBC Relay Transport ori";
        SecretBody: SecretText;
        Body: Text;
        Method: Text;
    begin
        Source.Get(Lib.SourceCode());
        RelayTransport.BuildRequest(Source, 'Execute', Request, Body, SecretBody, Method);
        // The envelope is base64 and ASCII, so characters are bytes.
        exit(StrLen(Body));
    end;
}
