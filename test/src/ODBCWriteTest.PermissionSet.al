namespace Origo.Bifrost.ODBC.Test;

/// <summary>Issue 126: read permission on the source table of the write tests, and execute on their codeunit.</summary>
permissionset 98180 "ODBC Write Test ori"
{
    Assignable = true;
    Caption = 'Write test source', Locked = true;
    Permissions =
        tabledata "ODBC Write Fixture ori" = RIMD,
        table "ODBC Write Fixture ori" = X,
        codeunit "ODBC Write Batches Tst ori" = X;
}
