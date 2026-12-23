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
        table "ODBC Admin Gate ori" = X;
}
