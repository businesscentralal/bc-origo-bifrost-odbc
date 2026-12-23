namespace Origo.Bifrost.ODBC;

using Microsoft.Utilities;

/// <summary>Lookups on the write mapping card: external tables and columns from the catalogue, and the table filter.</summary>
codeunit 73741271 "ODBC Mapping Lookup ori"
{
    Access = Internal;
    InherentPermissions = X;

    /// <summary>Lets the administrator choose an external table from the catalogue of the write source.</summary>
    /// <param name="Mapping">Receives the schema and table name.</param>
    /// <returns>True when a table was chosen.</returns>
    internal procedure LookupTable(var Mapping: Record "ODBC Write Mapping ori"): Boolean
    var
        Selected: Record "Name/Value Buffer";
        Catalogue: Codeunit "ODBC Write Catalogue ori";
        TableList: Page "Name/Value Lookup";
        Names: List of [Text];
    begin
        Mapping.TestField("ODBC Source Code");
        foreach Names in Catalogue.GetTables(Mapping."ODBC Source Code") do
            TableList.AddItem(CopyStr(Names.Get(2), 1, 250), CopyStr(Names.Get(1), 1, 250));
        TableList.Caption(TablesLbl);
        TableList.LookupMode(true);
        if TableList.RunModal() <> Action::LookupOK then
            exit(false);
        TableList.GetRecord(Selected);
        Mapping.Validate("External Table", CopyStr(Selected.Name, 1, MaxStrLen(Mapping."External Table")));
        Mapping.Validate("External Schema", CopyStr(Selected.Value, 1, MaxStrLen(Mapping."External Schema")));
        exit(true);
    end;

    /// <summary>Lets the administrator choose a column of the external table.</summary>
    /// <param name="MappingCode">The mapping that names the external table.</param>
    /// <param name="ColumnName">Receives the column name.</param>
    /// <returns>True when a column was chosen.</returns>
    internal procedure LookupColumn(MappingCode: Code[20]; var ColumnName: Text): Boolean
    var
        Mapping: Record "ODBC Write Mapping ori";
    begin
        Mapping.Get(MappingCode);
        exit(LookupColumn(Mapping, ColumnName));
    end;

    /// <summary>Lets the administrator choose a column of the external table named on the card.</summary>
    /// <param name="Mapping">The mapping as shown.</param>
    /// <param name="ColumnName">Receives the column name.</param>
    /// <returns>True when a column was chosen.</returns>
    internal procedure LookupColumn(Mapping: Record "ODBC Write Mapping ori"; var ColumnName: Text): Boolean
    var
        Selected: Record "Name/Value Buffer";
        Catalogue: Codeunit "ODBC Write Catalogue ori";
        ColumnList: Page "Name/Value Lookup";
        Name: Text;
        Reason: Text;
    begin
        Mapping.TestField("ODBC Source Code");
        Mapping.TestField("External Schema");
        Mapping.TestField("External Table");
        if not Catalogue.Load(Mapping, Reason) then
            Error(Reason);
        foreach Name in Catalogue.Columns() do
            ColumnList.AddItem(CopyStr(Name, 1, 250), CopyStr(Catalogue.TypeText(Name), 1, 250));
        ColumnList.Caption(ColumnsLbl);
        ColumnList.LookupMode(true);
        if ColumnList.RunModal() <> Action::LookupOK then
            exit(false);
        ColumnList.GetRecord(Selected);
        ColumnName := Selected.Name;
        exit(true);
    end;

    /// <summary>Opens the standard filter page for the source table.</summary>
    /// <param name="Mapping">Receives the filter in the language-neutral form.</param>
    /// <returns>True when the filter was saved.</returns>
    internal procedure EditTableFilter(var Mapping: Record "ODBC Write Mapping ori"): Boolean
    var
        MappingCheck: Codeunit "ODBC Mapping Check ori";
        SourceRef: RecordRef;
        FilterPage: FilterPageBuilder;
        NewView: Text;
    begin
        Mapping.TestField("Source Table ID");
        Mapping.CalcFields("Source Table Caption");
        FilterPage.AddTable(Mapping."Source Table Caption", Mapping."Source Table ID");
        SourceRef.Open(Mapping."Source Table ID");
        // A stored filter that no longer fits is not loaded: the page would show only the part that still works.
        if MappingCheck.IsUsableFilter(SourceRef, Mapping."Table Filter") then
            // tableView validated by the caller: IsUsableFilter on the line above.
            FilterPage.SetView(Mapping."Source Table Caption", Mapping."Table Filter");
        if not FilterPage.RunModal() then
            exit(false);
        // tableView validated by the caller: the filter page builds the view from the fields of this table.
        SourceRef.SetView(FilterPage.GetView(Mapping."Source Table Caption", false));
        if SourceRef.HasFilter() then
            NewView := SourceRef.GetView(false);
        if StrLen(NewView) > MaxStrLen(Mapping."Table Filter") then
            Error(FilterTooLongErr, MaxStrLen(Mapping."Table Filter"));
        Mapping."Table Filter" := CopyStr(NewView, 1, MaxStrLen(Mapping."Table Filter"));
        exit(true);
    end;

    var
        TablesLbl: Label 'External tables', Comment = 'is-IS=Ytri töflur';
        ColumnsLbl: Label 'External columns', Comment = 'is-IS=Ytri dálkar';
        FilterTooLongErr: Label 'The filter can have at most %1 characters.', Comment = '%1 = number of characters; is-IS=Afmörkunin má vera mest %1 stafir.';
}
