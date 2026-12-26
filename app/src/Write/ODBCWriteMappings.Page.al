namespace Origo.Bifrost.ODBC;

/// <summary>Lists the write mappings.</summary>
page 73741261 "ODBC Write Mappings ori"
{
    Caption = 'ODBC Write Mappings', Comment = 'is-IS=ODBC-skrifvarpanir';
    ContextSensitiveHelpPage = 'odbc-write-mappings';
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Administration;
    SourceTable = "ODBC Write Mapping ori";
    CardPageId = "ODBC Write Mapping Card ori";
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
                }
                field(Description; Rec.Description)
                {
                }
                field("ODBC Source Code"; Rec."ODBC Source Code")
                {
                }
                field("Source Table ID"; Rec."Source Table ID")
                {
                }
                field("Source Table Caption"; Rec."Source Table Caption")
                {
                }
                field("External Schema"; Rec."External Schema")
                {
                }
                field("External Table"; Rec."External Table")
                {
                }
                field(Status; Rec.Status)
                {
                }
                field(Version; Rec.Version)
                {
                }
                field("Released At"; Rec."Released At")
                {
                }
            }
        }
    }
}
