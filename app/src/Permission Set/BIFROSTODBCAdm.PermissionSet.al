namespace Origo.Bifrost.ODBC;

permissionset 73741260 "BIFROST ODBCAdm ori"
{
    Assignable = true;
    Access = Public;
    Caption = 'Bifrost ODBC Admin', MaxLength = 30, Comment = 'is-IS=Bifröst - ODBC (stjórnandi)';
    IncludedPermissionSets = "BIFROST ODBCRead ori";
    Permissions =
        tabledata "ODBC Source ori" = RM,
        tabledata "ODBC Admin Gate ori" = RIMD,
        table "ODBC Admin Gate ori" = X,
        tabledata "ODBC Write Mapping ori" = RIMD,
        tabledata "ODBC Write Mapping Field ori" = RIMD,
        tabledata "ODBC Write Run ori" = R,
        tabledata "ODBC Write Batch ori" = R,
        tabledata "ODBC Write Batch Record ori" = R,
        table "ODBC Write Mapping ori" = X,
        table "ODBC Write Mapping Field ori" = X,
        table "ODBC Write Run ori" = X,
        table "ODBC Write Batch ori" = X,
        table "ODBC Write Batch Record ori" = X,
        page "ODBC Write Mappings ori" = X,
        page "ODBC Write Mapping Card ori" = X,
        page "ODBC Write Mapping Fields ori" = X,
        page "ODBC Write Runs ori" = X,
        page "ODBC Write Run Card ori" = X,
        page "ODBC Write Run Batches ori" = X,
        codeunit "ODBC Mapping Check ori" = X,
        codeunit "ODBC Mapping Release ori" = X,
        codeunit "ODBC Mapping Delete ori" = X,
        codeunit "ODBC Mapping Lookup ori" = X,
        codeunit "ODBC Write Catalogue ori" = X,
        codeunit "ODBC Write Statement ori" = X;
}
