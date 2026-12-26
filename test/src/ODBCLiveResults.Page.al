namespace Origo.Bifrost.ODBC.Test;

/// <summary>Issue 141: the result of each case on the harness page.</summary>
page 98195 "ODBC Live Results ori"
{
    ApplicationArea = All;
    Caption = 'Results', Locked = true;
    PageType = ListPart;
    SourceTable = "ODBC Live Result ori";
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(Description; Rec.Description) { }
                field(Outcome; Rec.Outcome) { }
                field("Tested At"; Rec."Tested At") { }
                field(Mode; Rec.Mode) { }
                field("Alias Name"; Rec."Alias Name") { }
                field("Batch States"; Rec."Batch States") { }
                field("Rows Selected"; Rec."Rows Selected") { }
                field("External Total Before"; Rec."External Total Before") { }
                field("External Total After"; Rec."External Total After") { }
                field("External Run Before"; Rec."External Run Before") { }
                field("External Run After"; Rec."External Run After") { }
                field(Comparison; Rec.Comparison) { }
                field(Duration; Rec.Duration) { }
                field(Note; Rec.Note) { }
                field("Run ID"; Rec."Run ID") { }
                field("ODBC Commit"; Rec."ODBC Commit") { }
                field("App Version"; Rec."App Version") { }
                field("Agent Version"; Rec."Agent Version") { }
            }
        }
    }
}
