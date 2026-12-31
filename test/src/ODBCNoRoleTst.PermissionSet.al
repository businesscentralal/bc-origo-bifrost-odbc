namespace Origo.Bifrost.ODBC.Test;

using Microsoft.Foundation.AuditCodes;
using Origo.Bifrost;
using Origo.Bifrost.ODBC;

/// <summary>
/// Issue 145: a user who may write Reason Code through Bifrost and has no permission set of Bifrost ODBC.
/// BIFROST API ori grants execute on every codeunit, which would hide a missing right, so the sets of this app are excluded.
/// </summary>
permissionset 98194 "ODBC No Role Tst ori"
{
    Assignable = true;
    Access = Internal;
    Caption = 'Write without ODBC roles', Locked = true;
    IncludedPermissionSets = "BIFROST API ori";
    ExcludedPermissionSets =
        "BIFROST ODBCFull ori",
        "BIFROST ODBCWrt ori",
        "BIFROST ODBCAdm ori";
    Permissions = tabledata "Reason Code" = RIMD;
}
