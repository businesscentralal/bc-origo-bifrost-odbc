namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;

/// <summary>
/// Adds the ODBC setup, the relay connections and the blob containers to the Bifröst page, right after Bifrost Setup, and promotes them under Setup in the menu bar.
/// The pages are not searchable (#155), so these actions are the way to open them. A user without the right to a page does not see its action.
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
                AccessByPermission = page "ODBC Sources ori" = X;
            }
            action(ODBCRelayConnections)
            {
                ApplicationArea = All;
                Caption = 'ODBC Relay Connections', Comment = 'is-IS=ODBC relay-tengingar';
                ToolTip = 'Open the relay connections that Business Central uses to reach the local agent.', Comment = 'is-IS=Opna relay-tengingar sem Business Central notar til að ná sambandi við staðbundna miðlarann.';
                Image = LinkWeb;
                RunObject = page "ODBC Relay Connections ori";
                AccessByPermission = page "ODBC Relay Connections ori" = X;
            }
            action(ODBCBlobContainers)
            {
                ApplicationArea = All;
                Caption = 'ODBC Blob Containers', Comment = 'is-IS=ODBC blob-gámar';
                ToolTip = 'Open the Azure Blob containers that carry large requests and results.', Comment = 'is-IS=Opna Azure Blob-gáma sem flytja stórar beiðnir og niðurstöður.';
                Image = Archive;
                RunObject = page "ODBC Blob Containers ori";
                AccessByPermission = page "ODBC Blob Containers ori" = X;
            }
        }
        addlast(Category_Setup)
        {
            actionref(ODBCSetup_Promoted; ODBCSetup)
            {
            }
            actionref(ODBCRelayConnections_Promoted; ODBCRelayConnections)
            {
            }
            actionref(ODBCBlobContainers_Promoted; ODBCBlobContainers)
            {
            }
        }
    }
}
