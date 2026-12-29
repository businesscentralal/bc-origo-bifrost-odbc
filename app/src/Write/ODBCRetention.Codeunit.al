namespace Origo.Bifrost.ODBC;

using System.DataAdministration;

/// <summary>
/// Makes write runs available on the page Retention Policies. An administrator decides whether a policy is created and
/// switched on; nothing here creates, enables or changes one.
/// </summary>
codeunit 73741220 "ODBC Retention ori"
{
    Access = Internal;
    InherentPermissions = X;

    /// <summary>
    /// Registers the write run table with its own deletion and two default filter lines of one month, which the
    /// administrator can change: unused previews by preview time, and finished runs by the time they were last changed.
    /// </summary>
    internal procedure Register()
    var
        WriteRun: Record "ODBC Write Run ori";
        AllowedTables: Codeunit "Reten. Pol. Allowed Tables";
        TableFilters: JsonArray;
    begin
        WriteRun.SetRange(Status, WriteRun.Status::Previewed);
        AddDefaultLine(TableFilters, WriteRun, WriteRun.FieldNo("Previewed At"));
        // The change to Completed or Unknown is the last change of a run, so a long run is not old when it ends.
        // A run whose session was lost stays Running until Resume stores its state, so these lines do not select it before.
        WriteRun.SetFilter(Status, '%1|%2', WriteRun.Status::Completed, WriteRun.Status::Unknown);
        AddDefaultLine(TableFilters, WriteRun, WriteRun.FieldNo(SystemModifiedAt));
        AllowedTables.AddAllowedTable(Database::"ODBC Write Run ori", WriteRun.FieldNo(SystemModifiedAt), 0, Enum::"Reten. Pol. Filtering"::Default, Enum::"Reten. Pol. Deleting"::"ODBC Write Run ori", TableFilters);
    end;

    local procedure AddDefaultLine(var TableFilters: JsonArray; var WriteRun: Record "ODBC Write Run ori"; DateFieldNo: Integer)
    var
        AllowedTables: Codeunit "Reten. Pol. Allowed Tables";
        WriteRunRef: RecordRef;
    begin
        WriteRunRef.GetTable(WriteRun);
        AllowedTables.AddTableFilterToJsonArray(TableFilters, Enum::"Retention Period Enum"::"1 Month", DateFieldNo, true, false, WriteRunRef);
    end;
}
