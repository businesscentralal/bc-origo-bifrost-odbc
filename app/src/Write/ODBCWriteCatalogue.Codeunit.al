namespace Origo.Bifrost.ODBC;

/// <summary>
/// Reads the SQL Server catalogue of a write source with fixed SELECT statements; names travel only as parameters.
/// An instance holds the columns and unique indexes of one external table.
/// </summary>
codeunit 73741270 "ODBC Write Catalogue ori"
{
    Access = Internal;
    InherentPermissions = X;

    var
        ColumnNames: List of [Text];
        ColumnDetails: Dictionary of [Text, JsonObject];
        UniqueIndexes: Dictionary of [Integer, List of [Text]];
        ColumnsSqlTok: Label 'SELECT c.name AS column_name, COALESCE(st.name, ut.name) AS type_name, CAST(c.max_length AS int) AS max_length, CAST(c.precision AS int) AS num_precision, CAST(c.scale AS int) AS num_scale, CAST(c.is_nullable AS int) AS is_nullable, CAST(c.is_identity AS int) AS is_identity, CAST(c.is_computed AS int) AS is_computed, CAST(c.generated_always_type AS int) AS generated_always, CASE WHEN c.default_object_id = 0 THEN 0 ELSE 1 END AS has_default, COALESCE(c.collation_name, '''') AS collation_name FROM sys.columns AS c INNER JOIN sys.tables AS t ON t.object_id = c.object_id INNER JOIN sys.schemas AS s ON s.schema_id = t.schema_id INNER JOIN sys.types AS ut ON ut.user_type_id = c.user_type_id LEFT JOIN sys.types AS st ON st.user_type_id = c.system_type_id WHERE s.name = ? AND t.name = ? ORDER BY c.column_id', Locked = true;
        IndexesSqlTok: Label 'SELECT i.index_id AS index_id, c.name AS column_name FROM sys.indexes AS i INNER JOIN sys.index_columns AS ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id INNER JOIN sys.columns AS c ON c.object_id = ic.object_id AND c.column_id = ic.column_id INNER JOIN sys.tables AS t ON t.object_id = i.object_id INNER JOIN sys.schemas AS s ON s.schema_id = t.schema_id WHERE s.name = ? AND t.name = ? AND i.is_unique = 1 AND i.is_disabled = 0 AND i.is_hypothetical = 0 AND i.has_filter = 0 AND ic.key_ordinal > 0 ORDER BY i.index_id, ic.key_ordinal', Locked = true;
        TablesSqlTok: Label 'SELECT s.name AS schema_name, t.name AS table_name FROM sys.tables AS t INNER JOIN sys.schemas AS s ON s.schema_id = t.schema_id WHERE t.is_ms_shipped = 0 ORDER BY s.name, t.name', Locked = true;
        NotSqlServerErr: Label 'The database is %1. Write mappings support SQL Server only.', Comment = '%1 = database system name; is-IS=Gagnagrunnurinn er %1. Skrifvarpanir styðja aðeins SQL Server.';
        CutOffErr: Label 'The answer from the catalogue was cut off. Raise the row cap of the ODBC source.', Comment = 'is-IS=Svar kerfisskrárinnar var stytt. Hækkaðu hámark lína á ODBC-uppsprettunni.';

    /// <summary>Loads the columns and unique indexes of the external table of a mapping.</summary>
    /// <param name="Mapping">The mapping that names the source, schema and table.</param>
    /// <param name="Reason">Why the catalogue could not be read.</param>
    /// <returns>False when nothing can be said about the table.</returns>
    internal procedure Load(Mapping: Record "ODBC Write Mapping ori"; var Reason: Text): Boolean
    begin
        Clear(ColumnNames);
        Clear(ColumnDetails);
        Clear(UniqueIndexes);
        if TryLoad(Mapping) then
            exit(true);
        Reason := GetLastErrorText();
        exit(false);
    end;

    [TryFunction]
    local procedure TryLoad(Mapping: Record "ODBC Write Mapping ori")
    var
        Reader: Codeunit "ODBC Reader ori";
        Parameters: JsonArray;
        Details: JsonObject;
        Members: List of [Text];
        IndexId: Integer;
    begin
        AssertSqlServer(Mapping."ODBC Source Code");
        Parameters.Add(Mapping."External Schema");
        Parameters.Add(Mapping."External Table");
        Query(Mapping."ODBC Source Code", ColumnsSqlTok, Parameters, Reader);
        while Reader.Read() do begin
            Clear(Details);
            Details.Add('type', Reader.GetText('type_name').ToLower());
            Details.Add('length', Reader.GetInteger('max_length'));
            Details.Add('precision', Reader.GetInteger('num_precision'));
            Details.Add('scale', Reader.GetInteger('num_scale'));
            Details.Add('nullable', Reader.GetInteger('is_nullable') <> 0);
            Details.Add('filled', (Reader.GetInteger('is_identity') <> 0) or (Reader.GetInteger('is_computed') <> 0) or (Reader.GetInteger('generated_always') <> 0) or (Reader.GetText('type_name').ToLower() in ['timestamp', 'rowversion']));
            Details.Add('default', Reader.GetInteger('has_default') <> 0);
            Details.Add('utf8', Reader.GetText('collation_name').ToUpper().EndsWith('_UTF8'));
            ColumnNames.Add(Reader.GetText('column_name'));
            ColumnDetails.Add(Reader.GetText('column_name'), Details);
        end;
        if ColumnNames.Count() = 0 then
            exit;
        Query(Mapping."ODBC Source Code", IndexesSqlTok, Parameters, Reader);
        while Reader.Read() do begin
            IndexId := Reader.GetInteger('index_id');
            Clear(Members);
            if UniqueIndexes.ContainsKey(IndexId) then
                Members := UniqueIndexes.Get(IndexId);
            Members.Add(Reader.GetText('column_name'));
            UniqueIndexes.Set(IndexId, Members);
        end;
    end;

    /// <summary>Lists the tables that the login of the write source can see.</summary>
    /// <param name="SourceCode">The write source.</param>
    /// <returns>Schema and table name per row.</returns>
    internal procedure GetTables(SourceCode: Code[20]) Tables: List of [List of [Text]]
    var
        Reader: Codeunit "ODBC Reader ori";
        Parameters: JsonArray;
        Names: List of [Text];
    begin
        AssertSqlServer(SourceCode);
        Query(SourceCode, TablesSqlTok, Parameters, Reader);
        while Reader.Read() do begin
            Clear(Names);
            Names.Add(Reader.GetText('schema_name'));
            Names.Add(Reader.GetText('table_name'));
            Tables.Add(Names);
        end;
    end;

    // The DBMS name comes from the agent on every check: the kind on the source only tells NAV and BC from other databases.
    local procedure AssertSqlServer(SourceCode: Code[20])
    var
        Client: Codeunit "ODBC Client ori";
        DriverName: Text;
        DbmsName: Text;
        DbmsVersion: Text;
    begin
        Client.TestConnection(SourceCode, DriverName, DbmsName, DbmsVersion);
        if not DbmsName.ToLower().Contains('sql server') then
            Error(NotSqlServerErr, DbmsName);
    end;

    local procedure Query(SourceCode: Code[20]; SqlText: Text; Parameters: JsonArray; var Reader: Codeunit "ODBC Reader ori")
    var
        Client: Codeunit "ODBC Client ori";
    begin
        Client.Query(SourceCode, SqlText, Parameters, Reader);
        if Reader.IsTruncated() then
            Error(CutOffErr);
    end;

    /// <summary>True when the catalogue has no such table for this login.</summary>
    /// <returns>True when no column was found.</returns>
    internal procedure IsEmpty(): Boolean
    begin
        exit(ColumnNames.Count() = 0);
    end;

    /// <summary>The column names in table order.</summary>
    /// <returns>The names as the catalogue spells them.</returns>
    internal procedure Columns(): List of [Text]
    begin
        exit(ColumnNames);
    end;

    /// <summary>Whether the table has a column with exactly this name.</summary>
    /// <param name="ColumnName">The name.</param>
    /// <returns>True when it exists.</returns>
    internal procedure HasColumn(ColumnName: Text): Boolean
    begin
        exit(ColumnDetails.ContainsKey(ColumnName));
    end;

    /// <summary>The system type; an alias type is already resolved.</summary>
    /// <param name="ColumnName">An existing column.</param>
    /// <returns>The type name in lower case.</returns>
    internal procedure TypeName(ColumnName: Text): Text
    begin
        exit(ColumnDetails.Get(ColumnName).GetText('type'));
    end;

    /// <summary>The length in bytes; -1 means max.</summary>
    /// <param name="ColumnName">An existing column.</param>
    /// <returns>The length.</returns>
    internal procedure MaxLength(ColumnName: Text): Integer
    begin
        exit(ColumnDetails.Get(ColumnName).GetInteger('length'));
    end;

    /// <summary>Whether the column has a UTF-8 collation.</summary>
    /// <param name="ColumnName">An existing column.</param>
    /// <returns>True for UTF-8.</returns>
    internal procedure IsUtf8(ColumnName: Text): Boolean
    begin
        exit(ColumnDetails.Get(ColumnName).GetBoolean('utf8'));
    end;

    /// <summary>Whether the column allows NULL.</summary>
    /// <param name="ColumnName">An existing column.</param>
    /// <returns>True when NULL is allowed.</returns>
    internal procedure AllowsNull(ColumnName: Text): Boolean
    begin
        exit(ColumnDetails.Get(ColumnName).GetBoolean('nullable'));
    end;

    /// <summary>Whether SQL Server fills the column: identity, computed, rowversion or generated always.</summary>
    /// <param name="ColumnName">An existing column.</param>
    /// <returns>True when a value cannot be written.</returns>
    internal procedure IsFilledByServer(ColumnName: Text): Boolean
    begin
        exit(ColumnDetails.Get(ColumnName).GetBoolean('filled'));
    end;

    /// <summary>Whether an insert without a value for the column fails.</summary>
    /// <param name="ColumnName">An existing column.</param>
    /// <returns>True when the column needs a value.</returns>
    internal procedure IsRequired(ColumnName: Text): Boolean
    begin
        exit(not AllowsNull(ColumnName) and not IsFilledByServer(ColumnName) and not ColumnDetails.Get(ColumnName).GetBoolean('default'));
    end;

    /// <summary>Whether an enabled, unfiltered unique index has exactly these columns, in any order.</summary>
    /// <param name="KeyColumns">The key columns of the mapping.</param>
    /// <returns>True when such an index exists.</returns>
    internal procedure HasUniqueIndex(KeyColumns: List of [Text]): Boolean
    var
        Members: List of [Text];
        Member: Text;
        IndexId: Integer;
        Matches: Boolean;
    begin
        foreach IndexId in UniqueIndexes.Keys() do begin
            Members := UniqueIndexes.Get(IndexId);
            Matches := Members.Count() = KeyColumns.Count();
            foreach Member in Members do
                Matches := Matches and KeyColumns.Contains(Member);
            if Matches then
                exit(true);
        end;
        exit(false);
    end;

    /// <summary>The type as SQL Server writes it, for example nvarchar(50) or decimal(38,20).</summary>
    /// <param name="ColumnName">An existing column.</param>
    /// <returns>The type with its length, or precision and scale.</returns>
    internal procedure TypeText(ColumnName: Text): Text
    var
        Details: JsonObject;
        Name: Text;
        Length: Integer;
    begin
        Details := ColumnDetails.Get(ColumnName);
        Name := Details.GetText('type');
        Length := Details.GetInteger('length');
        case Name of
            'nchar', 'nvarchar', 'char', 'varchar', 'binary', 'varbinary':
                begin
                    if Length = -1 then
                        exit(Name + '(max)');
                    if Name in ['nchar', 'nvarchar'] then
                        Length := Length div 2;
                    exit(Name + '(' + Format(Length, 0, 9) + ')');
                end;
            'decimal', 'numeric':
                exit(Name + '(' + Format(Details.GetInteger('precision'), 0, 9) + ',' + Format(Details.GetInteger('scale'), 0, 9) + ')');
            'datetime2', 'datetimeoffset', 'time':
                exit(Name + '(' + Format(Details.GetInteger('scale'), 0, 9) + ')');
        end;
        exit(Name);
    end;
}
