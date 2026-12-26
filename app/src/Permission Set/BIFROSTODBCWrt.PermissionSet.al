namespace Origo.Bifrost.ODBC;

/// <summary>
/// For users who will run released write mappings. Reads mappings and keeps the run records, which it can never delete.
/// It is not part of BIFROST ODBCFull ori or the Foundation roles, and it cannot change or release a mapping.
/// </summary>
permissionset 73741266 "BIFROST ODBCWrt ori"
{
    Assignable = true;
    Access = Public;
    Caption = 'Bifrost ODBC Write', MaxLength = 30, Comment = 'is-IS=Bifröst - ODBC (skrif)';
    IncludedPermissionSets = "BIFROST ODBCRead ori";
    Permissions =
        tabledata "ODBC Write Mapping ori" = R,
        tabledata "ODBC Write Mapping Field ori" = R,
        tabledata "ODBC Write Run ori" = RIM,
        tabledata "ODBC Write Batch ori" = RIM,
        tabledata "ODBC Write Batch Record ori" = RIM,
        table "ODBC Write Mapping ori" = X,
        table "ODBC Write Mapping Field ori" = X,
        table "ODBC Write Run ori" = X,
        table "ODBC Write Batch ori" = X,
        table "ODBC Write Batch Record ori" = X,
        page "ODBC Write Runs ori" = X,
        page "ODBC Write Run Card ori" = X,
        page "ODBC Write Run Batches ori" = X,
        codeunit "ODBC Write Ledger ori" = X,
        codeunit "ODBC Write Send ori" = X,
        codeunit "ODBC Write Run Mgt ori" = X,
        codeunit "ODBC Write Statement ori" = X,
        codeunit "ODBC Write Value ori" = X,
        codeunit "ODBC Write Batches ori" = X,
        codeunit "ODBC Write Preview ori" = X,
        codeunit "ODBC Write Contract ori" = X,
        codeunit "ODBC Mapping Check ori" = X,
        codeunit "ODBC Map List Impl ori" = X,
        codeunit "ODBC Write Prev Impl ori" = X,
        codeunit "ODBC Write Exec ori" = X,
        codeunit "ODBC Write Run Impl ori" = X,
        codeunit "ODBC Write Get Impl ori" = X,
        codeunit "ODBC Write Resume Impl ori" = X;
}
