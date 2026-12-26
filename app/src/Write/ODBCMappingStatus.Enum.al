namespace Origo.Bifrost.ODBC;

/// <summary>Whether a write mapping may be used. Only Release stores Released; every other change stores Draft.</summary>
enum 73741261 "ODBC Mapping Status ori"
{
    Access = Internal;
    Extensible = false;

    /// <summary>The mapping can be changed and cannot be used for writing.</summary>
    value(0; Draft)
    {
        Caption = 'Draft', Comment = 'is-IS=Drög';
    }
    /// <summary>The mapping passed Check mapping and was released by an administrator.</summary>
    value(1; Released)
    {
        Caption = 'Released', Comment = 'is-IS=Útgefin';
    }
}
