namespace Origo.Bifrost.ODBC;

/// <summary>Database role reported by the source probe.</summary>
enum 73741185 "ODBC Database Role ori"
{
    Extensible = true;
    value(0; Single)
    {
        Caption = 'Single', Comment = 'is-IS=Stakur';
    }
    value(1; Tenant)
    {
        Caption = 'Tenant', Comment = 'is-IS=Leigjandi';
    }
    value(2; Application)
    {
        Caption = 'Application', Comment = 'is-IS=Forrit';
    }
}
