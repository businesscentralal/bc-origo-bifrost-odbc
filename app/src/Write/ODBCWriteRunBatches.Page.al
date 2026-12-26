namespace Origo.Bifrost.ODBC;

/// <summary>The batches of one write run. It is read-only.</summary>
page 73741266 "ODBC Write Run Batches ori"
{
    Caption = 'Batches', Comment = 'is-IS=Bunkar';
    ContextSensitiveHelpPage = 'odbc-write-run';
    PageType = ListPart;
    ApplicationArea = All;
    SourceTable = "ODBC Write Batch ori";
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
                field("Batch No."; Rec."Batch No.")
                {
                }
                field(Status; Rec.Status)
                {
                }
                field("Row Count"; Rec."Row Count")
                {
                }
                field(Attempts; Rec.Attempts)
                {
                }
                field("Sent At"; Rec."Sent At")
                {
                }
                field("Settled At"; Rec."Settled At")
                {
                }
                field("Affected Rows"; Rec."Affected Rows")
                {
                }
                field("Failure Stage"; Rec."Failure Stage")
                {
                }
                field("Failure HTTP Status"; Rec."Failure HTTP Status")
                {
                }
                field("Stop Reason"; Rec."Stop Reason")
                {
                }
            }
        }
    }
}
