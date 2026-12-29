namespace Origo.Bifrost.ODBC.Test;

/// <summary>Issue 141: starts, continues and cleans up the live test of #130. A normal page, because release works only in the Web Client.</summary>
page 98192 "ODBC Live Harness ori"
{
    ApplicationArea = All;
    Caption = 'ODBC Live Harness', Locked = true;
    PageType = Card;
    SourceTable = "ODBC Live Setup ori";
    UsageCategory = Administration;
    DeleteAllowed = false;
    InsertAllowed = false;

    layout
    {
        area(Content)
        {
            group(Inputs)
            {
                Caption = 'Inputs', Locked = true;
                field("Live Run"; Rec."Live Run")
                {
                    Editable = not Rec.Prepared;
                }
                field("Relay Connection Code"; Rec."Relay Connection Code")
                {
                    Editable = not Rec.Prepared;
                }
                field("Write Alias"; Rec."Write Alias")
                {
                    Editable = not Rec.Prepared;
                }
                field("ODBC Alias"; Rec."ODBC Alias")
                {
                    Editable = not Rec.Prepared;
                }
                field("Read Alias"; Rec."Read Alias")
                {
                    Editable = not Rec.Prepared;
                }
                field("Schema Name"; Rec."Schema Name")
                {
                    Editable = not Rec.Released;
                }
                field("Table A"; Rec."Table A")
                {
                    Editable = not Rec.Released;
                }
                field("Table A2"; Rec."Table A2")
                {
                    Editable = not Rec.Released;
                }
                field("Table B"; Rec."Table B")
                {
                    Editable = not Rec.Released;
                }
                field("Old Source 1"; Rec."Old Source 1")
                {
                    Editable = not Rec.Released;
                }
                field("Old Source 2"; Rec."Old Source 2")
                {
                    Editable = not Rec.Released;
                }
                field("ODBC Commit"; Rec."ODBC Commit")
                {
                    Editable = not Rec.Prepared;
                }
                field("Agent Version"; Rec."Agent Version")
                {
                    Editable = not Rec.Prepared;
                }
            }
            group(State)
            {
                Caption = 'State', Locked = true;
                field(Prepared; Rec.Prepared) { }
                field(Released; Rec.Released) { }
                field(Counts; CountsText)
                {
                    Caption = 'Test records', Locked = true;
                    Editable = false;
                    MultiLine = true;
                    ToolTip = 'Specifies the number of test records of each type.', Locked = true;
                }
            }
            part(Results; "ODBC Live Results ori") { }
        }
    }

    actions
    {
        area(Processing)
        {
            action(PrepareData)
            {
                Caption = 'Prepare', Locked = true;
                Image = New;
                ToolTip = 'Creates the test records. In a live run, then set the agent encryption key on each new source card.', Locked = true;

                trigger OnAction()
                begin
                    Harness.Prepare();
                    Refresh();
                end;
            }
            action(StartRun)
            {
                Caption = 'Start', Locked = true;
                Image = Start;
                ToolTip = 'Checks the inputs, releases the mappings and runs cases 1, 3, 4, 5 and checks a and b.', Locked = true;

                trigger OnAction()
                begin
                    Harness.RunAll();
                    Refresh();
                end;
            }
            action(SendCase2)
            {
                Caption = 'Send case 2', Locked = true;
                Image = SendTo;
                ToolTip = 'In a live run, waits until the outcome wait of case 1 has passed, and asks you to stop the agent before the batch is sent. Start it again before you choose Continue.', Locked = true;

                trigger OnAction()
                begin
                    Harness.RunCase(2);
                    Refresh();
                end;
            }
            action(ContinueRun)
            {
                Caption = 'Continue', Locked = true;
                Image = Continue;
                ToolTip = 'Goes on with cases 2 and 4 after the outcome wait: case 2 sends the same records in a new run. Cleans up when all cases are done.', Locked = true;

                trigger OnAction()
                begin
                    Harness.ContinueWaiting();
                    Refresh();
                end;
            }
            action(CleanUp)
            {
                Caption = 'Clean up', Locked = true;
                Image = Delete;
                ToolTip = 'Removes the test records, also after a failed case. Results stay.', Locked = true;

                trigger OnAction()
                var
                    CleanUpQst: Label 'Remove all test records of the harness? A waiting case cannot be continued afterwards.', Locked = true;
                begin
                    if Confirm(CleanUpQst, false) then
                        Message(Harness.Cleanup());
                    Refresh();
                end;
            }
            action(ExportResults)
            {
                Caption = 'Export results', Locked = true;
                Image = Export;
                ToolTip = 'Downloads the results as a text table without secrets.', Locked = true;

                trigger OnAction()
                var
                    Blob: Codeunit System.Utilities."Temp Blob";
                    OutStream: OutStream;
                    InStream: InStream;
                    FileName: Text;
                begin
                    Blob.CreateOutStream(OutStream, TextEncoding::UTF8);
                    OutStream.WriteText(Harness.ExportText());
                    Blob.CreateInStream(InStream, TextEncoding::UTF8);
                    FileName := 'odbc-live-results.md';
                    DownloadFromStream(InStream, '', '', '', FileName);
                end;
            }
            action(ClearResultRows)
            {
                Caption = 'Clear results', Locked = true;
                Image = ClearLog;
                ToolTip = 'Removes the results after you have copied them.', Locked = true;

                trigger OnAction()
                var
                    ClearQst: Label 'Remove the results?', Locked = true;
                begin
                    if Confirm(ClearQst, false) then
                        Harness.ClearResults();
                    Refresh();
                end;
            }
        }
        area(Promoted)
        {
            actionref(PrepareData_Promoted; PrepareData) { }
            actionref(StartRun_Promoted; StartRun) { }
            actionref(SendCase2_Promoted; SendCase2) { }
            actionref(ContinueRun_Promoted; ContinueRun) { }
            actionref(CleanUp_Promoted; CleanUp) { }
            actionref(ExportResults_Promoted; ExportResults) { }
        }
    }

    var
        Harness: Codeunit "ODBC Live Harness ori";
        CountsText: Text;

    trigger OnOpenPage()
    begin
        Harness.GetSetup();
        Rec.Get('');
        CountsText := Harness.CountText();
    end;

    local procedure Refresh()
    begin
        Rec.Get('');
        CountsText := Harness.CountText();
        CurrPage.Update(false);
    end;
}
