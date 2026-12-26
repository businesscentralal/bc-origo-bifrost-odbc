namespace Origo.Bifrost.ODBC;

/// <summary>
/// Builds the upsert of a write mapping: one MERGE for a number of rows, with a ? for every value. Names come only from
/// the mapping and are quoted; a data type is written from its parsed parts and never as the stored text.
/// </summary>
codeunit 73741272 "ODBC Write Statement ori"
{
    Access = Internal;
    InherentPermissions = X;

    var
        ColumnNames: List of [Text];
        ColumnCasts: List of [Text];
        KeyColumns: List of [Boolean];
        TargetName: Text;
        RunIdColumn: Text;
        BatchColumn: Text;
        CastTok: Label 'CAST(? AS %1)', Locked = true;
        MergeTok: Label 'MERGE INTO %1 WITH (HOLDLOCK) AS t USING (SELECT v.*, CAST(? AS uniqueidentifier) AS %2, CAST(? AS int) AS %3 FROM (VALUES %4) AS v (%5)) AS s ON %6', Locked = true;
        CountTok: Label 'SELECT COUNT(*) AS row_count FROM %1 WHERE %2 = CAST(? AS uniqueidentifier) AND %3 = CAST(? AS int)', Locked = true;
        MatchedTok: Label ' WHEN MATCHED THEN UPDATE SET %1 WHEN NOT MATCHED THEN INSERT (%2) VALUES (%3);', Locked = true;

    /// <summary>Loads the names and data types of a mapping.</summary>
    /// <param name="Mapping">The mapping.</param>
    /// <returns>False when a name, the key or a data type is missing. Check mapping stores the data types.</returns>
    internal procedure Load(Mapping: Record "ODBC Write Mapping ori"): Boolean
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        CastType: Text;
    begin
        Clear(ColumnNames);
        Clear(ColumnCasts);
        Clear(KeyColumns);
        if (Mapping."External Schema" = '') or (Mapping."External Table" = '') or (Mapping."Run ID Column" = '') or (Mapping."Batch No. Column" = '') then
            exit(false);
        TargetName := QuoteName(Mapping."External Schema") + '.' + QuoteName(Mapping."External Table");
        RunIdColumn := QuoteName(Mapping."Run ID Column");
        BatchColumn := QuoteName(Mapping."Batch No. Column");
        MappingField.SetRange("Mapping Code", Mapping.Code);
        if not MappingField.FindSet() then
            exit(false);
        repeat
            CastType := GetCastType(MappingField."External Data Type");
            if (MappingField."External Column" = '') or (CastType = '') then
                exit(false);
            ColumnNames.Add(QuoteName(MappingField."External Column"));
            ColumnCasts.Add(StrSubstNo(CastTok, CastType));
            KeyColumns.Add(MappingField."Key");
        until MappingField.Next() = 0;
        exit(KeyColumns.Contains(true));
    end;

    /// <summary>The statement for a number of rows. The first two placeholders are the run ID and the batch number; the values follow row by row, in field number order.</summary>
    /// <param name="RowCount">Number of rows, at least 1.</param>
    /// <returns>One statement with a single semicolon at the end.</returns>
    internal procedure GetSql(RowCount: Integer): Text
    var
        Rows: TextBuilder;
        Aliases: TextBuilder;
        Match: TextBuilder;
        Assignments: TextBuilder;
        Names: TextBuilder;
        Values: TextBuilder;
        RowText: Text;
        RunIdAlias: Text;
        BatchAlias: Text;
        Index: Integer;
    begin
        RowText := GetRowSql();
        for Index := 1 to RowCount do
            AppendItem(Rows, ', ', RowText);
        for Index := 1 to ColumnNames.Count() do begin
            AppendItem(Aliases, ', ', SourceAlias(Index));
            AppendItem(Names, ', ', ColumnNames.Get(Index));
            AppendItem(Values, ', ', 's.' + SourceAlias(Index));
            if KeyColumns.Get(Index) then
                AppendItem(Match, ' AND ', 't.' + ColumnNames.Get(Index) + ' = s.' + SourceAlias(Index))
            else
                AppendItem(Assignments, ', ', ColumnNames.Get(Index) + ' = s.' + SourceAlias(Index));
        end;
        RunIdAlias := SourceAlias(ColumnNames.Count() + 1);
        BatchAlias := SourceAlias(ColumnNames.Count() + 2);
        AppendItem(Assignments, ', ', RunIdColumn + ' = s.' + RunIdAlias);
        AppendItem(Assignments, ', ', BatchColumn + ' = s.' + BatchAlias);
        AppendItem(Names, ', ', RunIdColumn);
        AppendItem(Names, ', ', BatchColumn);
        AppendItem(Values, ', ', 's.' + RunIdAlias);
        AppendItem(Values, ', ', 's.' + BatchAlias);
        exit(
            StrSubstNo(MergeTok, TargetName, RunIdAlias, BatchAlias, Rows.ToText(), Aliases.ToText(), Match.ToText()) +
            StrSubstNo(MatchedTok, Assignments.ToText(), Names.ToText(), Values.ToText()));
    end;

    /// <summary>The query that counts the rows with the mark of one batch. Its parameters are the run ID and the batch number, and its column is row_count.</summary>
    /// <param name="WriteRun">The run, which holds the names of the table and of both columns.</param>
    /// <returns>One SELECT.</returns>
    internal procedure GetCountSql(WriteRun: Record "ODBC Write Run ori"): Text
    begin
        exit(StrSubstNo(CountTok, QuoteName(WriteRun."External Schema") + '.' + QuoteName(WriteRun."External Table"), QuoteName(WriteRun."Run ID Column"), QuoteName(WriteRun."Batch No. Column")));
    end;

    /// <summary>The placeholders of one row.</summary>
    /// <returns>One CAST per column, in brackets.</returns>
    internal procedure GetRowSql(): Text
    var
        Row: TextBuilder;
        ColumnCast: Text;
    begin
        foreach ColumnCast in ColumnCasts do
            AppendItem(Row, ', ', ColumnCast);
        exit('(' + Row.ToText() + ')');
    end;

    /// <summary>How many rows fit in one statement: every value is one parameter, and the run ID and the batch number take two.</summary>
    /// <param name="RowsPerBatch">The number of rows per batch on the mapping.</param>
    /// <returns>The number of rows. 0 when one row has too many columns.</returns>
    internal procedure GetMaxRows(RowsPerBatch: Integer): Integer
    var
        MaxRows: Integer;
    begin
        MaxRows := MaxColumns() div ColumnNames.Count();
        if RowsPerBatch < MaxRows then
            exit(RowsPerBatch);
        exit(MaxRows);
    end;

    /// <summary>The most columns that one row can have.</summary>
    /// <returns>The parameter limit of the Local SQL Agent, 1,024 per statement, less the run ID and the batch number.</returns>
    internal procedure MaxColumns(): Integer
    begin
        exit(1024 - 2);
    end;

    /// <summary>Splits a data type as the catalogue writes it, for example nvarchar(50) or decimal(38,20).</summary>
    /// <param name="TypeText">The stored data type.</param>
    /// <param name="TypeName">The name in lower case.</param>
    /// <param name="Size">Length, precision or fraction digits. -1 for max and 0 when there is none.</param>
    /// <param name="Scale">Decimals of a decimal type.</param>
    /// <returns>False when the text is not a data type that a mapping can use.</returns>
    internal procedure ParseType(TypeText: Text; var TypeName: Text; var Size: Integer; var Scale: Integer): Boolean
    var
        Sizes: List of [Text];
        OpenAt: Integer;
    begin
        Clear(TypeName);
        Clear(Size);
        Clear(Scale);
        OpenAt := StrPos(TypeText, '(');
        if OpenAt = 0 then begin
            TypeName := TypeText;
            exit(TypeName in ['int', 'bigint', 'bit', 'date', 'uniqueidentifier']);
        end;
        if not TypeText.EndsWith(')') then
            exit(false);
        TypeName := CopyStr(TypeText, 1, OpenAt - 1);
        Sizes := CopyStr(TypeText, OpenAt + 1, StrLen(TypeText) - OpenAt - 1).Split(',');
        case TypeName of
            'nchar', 'nvarchar', 'char', 'varchar', 'datetime2', 'datetimeoffset', 'time':
                begin
                    if Sizes.Get(1) = 'max' then
                        Size := -1
                    else
                        if not Evaluate(Size, Sizes.Get(1), 9) then
                            exit(false);
                    exit(Sizes.Count() = 1);
                end;
            'decimal', 'numeric':
                begin
                    if Sizes.Count() <> 2 then
                        exit(false);
                    exit(Evaluate(Size, Sizes.Get(1), 9) and Evaluate(Scale, Sizes.Get(2), 9));
                end;
        end;
        exit(false);
    end;

    local procedure GetCastType(TypeText: Text): Text
    var
        TypeName: Text;
        Size: Integer;
        Scale: Integer;
    begin
        if not ParseType(TypeText, TypeName, Size, Scale) then
            exit('');
        case TypeName of
            // CAST to varchar uses the code page of the database and not of the column, so text always travels as nvarchar.
            'nchar', 'nvarchar', 'char', 'varchar':
                begin
                    if (Size = -1) or (Size > 4000) then
                        exit('nvarchar(max)');
                    exit('nvarchar(' + Format(Size, 0, 9) + ')');
                end;
            'decimal', 'numeric':
                exit(TypeName + '(' + Format(Size, 0, 9) + ',' + Format(Scale, 0, 9) + ')');
            'datetime2', 'datetimeoffset', 'time':
                exit(TypeName + '(' + Format(Size, 0, 9) + ')');
        end;
        exit(TypeName);
    end;

    local procedure QuoteName(Name: Text): Text
    begin
        exit('[' + Name.Replace(']', ']]') + ']');
    end;

    // Generated, so that no external column name can clash with them.
    local procedure SourceAlias(Index: Integer): Text
    begin
        exit('[c' + Format(Index, 0, 9) + ']');
    end;

    local procedure AppendItem(var Builder: TextBuilder; Separator: Text; Item: Text)
    begin
        if Builder.Length() > 0 then
            Builder.Append(Separator);
        Builder.Append(Item);
    end;
}
