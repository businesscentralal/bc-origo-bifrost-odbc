namespace Origo.Bifrost.ODBC;

using System.DataAdministration;

/// <summary>Adds the deletion of write runs, which keeps every run with unsent rows or a batch inside its outcome wait.</summary>
enumextension 73741220 "ODBC Reten. Pol. Deleting ori" extends "Reten. Pol. Deleting"
{
    /// <summary>Deletes finished write runs and unused previews with their batches and stored record IDs.</summary>
    value(73741220; "ODBC Write Run ori")
    {
        Caption = 'Finished ODBC write runs and unused previews only', Comment = 'is-IS=Aðeins loknar ODBC-skrifkeyrslur og ónotaðar forskoðanir';
        Implementation = "Reten. Pol. Deleting" = "ODBC Retention Delete ori";
    }
}
