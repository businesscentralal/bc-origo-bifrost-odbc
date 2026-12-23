namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;

/// <summary>
/// Adds the ODBC setup to the Bifröst page, right after Bifrost Setup, and promotes it under Setup in the menu bar.
/// </summary>
pageextension 73741294 "ODBC Bifrost ori" extends "Bifrost ori"
{
    actions
    {
        addafter(BifrostSetup)
        {
            action(ODBCSetup)
            {
                ApplicationArea = All;
                Caption = 'Bifrost ODBC Setup', Comment = 'is-IS=Uppsetning Bifröst ODBC';
                ToolTip = 'Open the ODBC sources, where Bifrost ODBC is set up.', Comment = 'is-IS=Opna ODBC-uppsprettur þar sem Bifröst ODBC er sett upp.';
                Image = Setup;
                RunObject = page "ODBC Sources ori";
            }
        }
        addlast(Category_Setup)
        {
            actionref(ODBCSetup_Promoted; ODBCSetup)
            {
            }
        }
    }
}
