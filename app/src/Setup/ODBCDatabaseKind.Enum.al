namespace Origo.Bifrost.ODBC;

/// <summary>Database kind reported by the source probe.</summary>
enum 73741294 "ODBC Database Kind ori"
{
    Extensible = true;
    value(0; Unknown)
    {
        Caption = 'Unknown', Comment = 'is-IS=Óþekkt';
    }
    value(1; Other)
    {
        Caption = 'Other', Comment = 'is-IS=Annað';
    }
    value(2; NAV)
    {
        Caption = 'NAV', Comment = 'is-IS=NAV';
    }
    value(3; BC)
    {
        Caption = 'BC', Comment = 'is-IS=BC';
    }
}
