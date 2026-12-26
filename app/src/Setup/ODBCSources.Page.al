namespace Origo.Bifrost.ODBC;

/// <summary>
/// Lists the ODBC Sources records.
/// </summary>
page 73741274 "ODBC Sources ori"
{
    Caption = 'ODBC Sources', Comment = 'is-IS=ODBC-uppsprettur';
    ContextSensitiveHelpPage = 'odbc-sources';
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Administration;
    SourceTable = "ODBC Source ori";
    CardPageId = "ODBC Source Card ori";
    Editable = false;
    Extensible = false;

    layout
    {
        area(Content)
        {
            repeater(Records)
            {
                field("Code"; Rec."Code")
                {
                    ToolTip = 'Specifies the code of the ODBC source.', Comment = 'is-IS=Tilgreinir kóða ODBC-uppsprettunnar.';
                }
                field("Description"; Rec."Description")
                {
                    ToolTip = 'Specifies a description of the ODBC source.', Comment = 'is-IS=Tilgreinir lýsingu ODBC-uppsprettunnar.';
                }
                field("Relay Connection Code"; Rec."Relay Connection Code")
                {
                    ToolTip = 'Specifies the relay connection used to reach the source.', Comment = 'is-IS=Tilgreinir relay-tenginguna sem notuð er til að ná í uppsprettuna.';
                }
                field("Read Only"; Rec."Read Only")
                {
                    ToolTip = 'Specifies that the source can only be read.', Comment = 'is-IS=Tilgreinir að aðeins sé hægt að lesa uppsprettuna.';
                }
                field("Blocked"; Rec."Blocked")
                {
                    ToolTip = 'Specifies that the source is blocked.', Comment = 'is-IS=Tilgreinir að uppsprettan sé læst.';
                }
            }
        }
    }

    actions
    {
        area(Navigation)
        {
            action(WriteMappings)
            {
                Caption = 'Write mappings', Comment = 'is-IS=Skrifvarpanir';
                ToolTip = 'Opens the write mappings: which Business Central tables may be written to which external tables.', Comment = 'is-IS=Opnar skrifvarpanir: hvaða Business Central-töflur má skrifa í hvaða ytri töflur.';
                Image = MapAccounts;
                RunObject = page "ODBC Write Mappings ori";
                Visible = CanReadMappings;
            }
            action(WriteRuns)
            {
                Caption = 'Write runs', Comment = 'is-IS=Skrifkeyrslur';
                ToolTip = 'Opens the write runs: who sent which records to an external table, and what is known about the outcome.', Comment = 'is-IS=Opnar skrifkeyrslur: hver sendi hvaða færslur í ytri töflu og hvað er vitað um útkomuna.';
                Image = History;
                RunObject = page "ODBC Write Runs ori";
                Visible = CanReadRuns;
            }
        }
        area(Promoted)
        {
            actionref(WriteMappings_Promoted; WriteMappings)
            {
            }
            actionref(WriteRuns_Promoted; WriteRuns)
            {
            }
        }
    }

    trigger OnOpenPage()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Run: Record "ODBC Write Run ori";
    begin
        CanReadRuns := Run.ReadPermission();
        CanReadMappings := Mapping.ReadPermission();
    end;

    var
        CanReadMappings: Boolean;
        CanReadRuns: Boolean;
}
