namespace Origo.Bifrost.ODBC;

/// <summary>Lists the write runs. It is read-only.</summary>
page 73741264 "ODBC Write Runs ori"
{
    Caption = 'ODBC Write Runs', Comment = 'is-IS=ODBC-skrifkeyrslur';
    ContextSensitiveHelpPage = 'odbc-write-runs';
    PageType = List;
    ApplicationArea = All;
    UsageCategory = History;
    SourceTable = "ODBC Write Run ori";
    SourceTableView = sorting("Mapping Code", "Previewed At") order(descending);
    CardPageId = "ODBC Write Run Card ori";
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;
    Extensible = false;

    layout
    {
        area(Content)
        {
            repeater(Records)
            {
                field("Previewed At"; Rec."Previewed At")
                {
                }
                field("Mapping Code"; Rec."Mapping Code")
                {
                }
                field("External Table"; Rec."External Table")
                {
                }
                field(Status; Rec.Status)
                {
                }
                field("Expected Count"; Rec."Expected Count")
                {
                }
                field("Confirmed Rows"; Rec."Confirmed Rows")
                {
                }
                field("Batch Count"; Rec."Batch Count")
                {
                }
                field("User ID"; Rec."User ID")
                {
                }
                field("Run ID"; Rec."Run ID")
                {
                }
            }
        }
    }
}
