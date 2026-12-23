namespace Origo.Bifrost.ODBC;

/// <summary>
/// What an ODBC source may be used for. Chosen when the source is created and never changed afterwards.
/// </summary>
enum 73741260 "ODBC Source Purpose ori"
{
    Caption = 'ODBC Source Purpose', Comment = 'is-IS=Tilgangur ODBC-uppsprettu';
    Extensible = false;

    value(0; Read)
    {
        Caption = 'Read', Comment = 'is-IS=Lestur';
    }
    value(1; Write)
    {
        Caption = 'Write', Comment = 'is-IS=Skrif';
    }
}
