namespace Origo.Bifrost.ODBC;

/// <summary>Makes write runs available for a retention policy when the app is installed.</summary>
codeunit 73741222 "ODBC Install ori"
{
    Subtype = Install;
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    trigger OnInstallAppPerCompany()
    var
        Retention: Codeunit "ODBC Retention ori";
    begin
        Retention.Register();
    end;
}
