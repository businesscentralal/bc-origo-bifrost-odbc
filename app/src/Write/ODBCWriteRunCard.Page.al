namespace Origo.Bifrost.ODBC;

/// <summary>One write run with its batches. The fields are read-only; the action sends the batches that have not been sent.</summary>
page 73741265 "ODBC Write Run Card ori"
{
    Caption = 'ODBC Write Run', Comment = 'is-IS=ODBC-skrifkeyrsla';
    ContextSensitiveHelpPage = 'odbc-write-run';
    PageType = Card;
    ApplicationArea = All;
    SourceTable = "ODBC Write Run ori";
    DataCaptionExpression = Rec."Mapping Code" + ' ' + Format(Rec."Previewed At");
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;
    Extensible = false;
    UsageCategory = None;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General', Comment = 'is-IS=Almennt';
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
                field("Previewed At"; Rec."Previewed At")
                {
                }
                field("User ID"; Rec."User ID")
                {
                }
                field("Run ID"; Rec."Run ID")
                {
                }
            }
            group(Target)
            {
                Caption = 'Mapping and target', Comment = 'is-IS=Vörpun og áfangastaður';
                field("Mapping Code"; Rec."Mapping Code")
                {
                }
                field("Mapping Version"; Rec."Mapping Version")
                {
                }
                field("Caller Filter"; Rec."Caller Filter")
                {
                }
                field("ODBC Source Code"; Rec."ODBC Source Code")
                {
                }
                field("External Schema"; Rec."External Schema")
                {
                }
                field("External Table"; Rec."External Table")
                {
                }
            }
            part(Batches; "ODBC Write Run Batches ori")
            {
                SubPageLink = "Run ID" = field("Run ID");
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Resume)
            {
                Caption = 'Resume', Comment = 'is-IS=Halda áfram';
                ToolTip = 'Sends the batches that are pending. A batch without a known outcome is never sent again.', Comment = 'is-IS=Sendir þá bunka sem eru í bið. Bunki án þekktrar útkomu er aldrei sendur aftur.';
                Image = SendTo;
                Enabled = IsStarted;

                trigger OnAction()
                begin
                    ResumeRun();
                end;
            }
        }
        area(Promoted)
        {
            actionref(Resume_Promoted; Resume)
            {
            }
        }
    }

    trigger OnAfterGetCurrRecord()
    begin
        IsStarted := Rec.Status <> Rec.Status::Previewed;
    end;

    local procedure ResumeRun()
    var
        RunMgt: Codeunit "ODBC Write Run Mgt ori";
        RowCount: Integer;
    begin
        RowCount := RunMgt.RowsPending(Rec."Run ID");
        if (RowCount > 0) and (RunMgt.WaitUntil(Rec) = 0DT) then
            if not Confirm(StrSubstNo(SendQst, RowCount, Rec."External Table"), false) then
                exit;
        // Without rows to send, or inside the wait, this only stores a batch that never got an answer as Unknown.
        RunMgt.Resume(Rec."Run ID");
        ShowResult();
    end;

    local procedure ShowResult()
    var
        RunMgt: Codeunit "ODBC Write Run Mgt ori";
        Result: Text;
        WaitUntil: DateTime;
    begin
        // A retention policy can have deleted the run while it waited for an answer.
        if not Rec.Get(Rec."Run ID") then begin
            CurrPage.Close();
            exit;
        end;
        Result := StrSubstNo(ResultMsg, Rec."Confirmed Rows", Rec."Expected Count", Rec.Status);
        if RunMgt.RowsUnknown(Rec) > 0 then
            Result += '\\' + UnknownMsg;
        WaitUntil := RunMgt.WaitUntil(Rec);
        if WaitUntil <> 0DT then
            Result += '\\' + StrSubstNo(WaitMsg, WaitUntil);
        CurrPage.Update(false);
        Message(Result);
    end;

    var
        IsStarted: Boolean;
        SendQst: Label 'Send %1 rows to %2?', Comment = '%1 = number of rows, %2 = external table; is-IS=Senda %1 línur í %2?';
        ResultMsg: Label '%1 of %2 rows are confirmed. The status of the run is %3.', Comment = '%1 = number of confirmed rows, %2 = number of rows, %3 = status; is-IS=%1 af %2 línum eru staðfestar. Staða keyrslunnar er %3.';
        UnknownMsg: Label 'At least one batch has no known outcome, and this run never sends it again. To send its records, make a new preview and run it. Rows are updated by key, so no row is added twice.', Comment = 'is-IS=Útkoma að minnsta kosti eins bunka er ekki þekkt og þessi keyrsla sendir hann aldrei aftur. Gerðu nýja forskoðun og keyrðu hana til að senda færslur hans. Línur eru uppfærðar eftir lykli og því bætist engin lína við tvisvar.';
        WaitMsg: Label 'The batch may still be writing. Nothing can be sent to this external table until %1.', Comment = '%1 = date and time; is-IS=Bunkinn gæti enn verið að skrifa. Ekkert er hægt að senda í þessa ytri töflu fyrr en %1.';
}
