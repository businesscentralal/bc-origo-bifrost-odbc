namespace Origo.Bifrost.ODBC.Test;

/// <summary>Issues 126 and 127: read permission on the source table of the write tests, and execute on their codeunits.</summary>
permissionset 98180 "ODBC Write Test ori"
{
    Assignable = true;
    Caption = 'Write test source', Locked = true;
    Permissions =
        tabledata "ODBC Write Fixture ori" = RIMD,
        table "ODBC Write Fixture ori" = X,
        codeunit "ODBC Write Batches Tst ori" = X,
        codeunit "ODBC Write Run Tst ori" = X,
        codeunit "ODBC Write Preview Tst ori" = X,
        codeunit "ODBC Write Message Tst ori" = X,
        codeunit "ODBC Write Exec Probe ori" = X,
        codeunit "ODBC Mock Transport ori" = X,
        codeunit "ODBC Mapping Lib ori" = X,
        codeunit "ODBC Lost Answer ori" = X,
        codeunit "ODBC Live Harness ori" = X,
        codeunit "ODBC Live Harness Tst ori" = X,
        tabledata "ODBC Live Setup ori" = RIMD,
        tabledata "ODBC Live Result ori" = RIMD,
        table "ODBC Live Setup ori" = X,
        table "ODBC Live Result ori" = X,
        page "ODBC Live Harness ori" = X,
        page "ODBC Live Results ori" = X;
}
