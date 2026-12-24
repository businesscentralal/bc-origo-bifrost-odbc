namespace Origo.Bifrost.ODBC;

/// <summary>One write run with its batches. The fields are read-only; the actions find out what happened and send what is missing.</summary>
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
            action(CheckOutcome)
            {
                Caption = 'Check outcome', Comment = 'is-IS=Athuga útkomu';
                ToolTip = 'Counts the rows of every batch without a known outcome in the external table. Nothing is sent.', Comment = 'is-IS=Telur línur allra bunka án þekktrar útkomu í ytri töflunni. Ekkert er sent.';
                Image = Refresh;
                Enabled = IsStarted;

                trigger OnAction()
                var
                    RunMgt: Codeunit "ODBC Write Run Mgt ori";
                begin
                    RunMgt.CheckOutcome(Rec."Run ID");
                    ShowResult();
                end;
            }
            action(Resume)
            {
                Caption = 'Resume', Comment = 'is-IS=Halda áfram';
                ToolTip = 'Checks the outcome and then sends the batches that are pending or proven not written. A batch without a known outcome is never sent again.', Comment = 'is-IS=Athugar útkomuna og sendir síðan þá bunka sem eru í bið, eða sem sannað er að hafi ekki verið skrifaðir. Bunki án þekktrar útkomu er aldrei sendur aftur.';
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
            actionref(CheckOutcome_Promoted; CheckOutcome)
            {
            }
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
        // Checked first, so that the question names the rows that will be sent.
        RunMgt.CheckOutcome(Rec."Run ID");
        RowCount := RunMgt.RowsToSend(Rec."Run ID");
        if (RowCount > 0) and not RunMgt.MayStillArrive(Rec."Run ID") then begin
            if not Confirm(StrSubstNo(SendQst, RowCount, Rec."External Table"), false) then begin
                CurrPage.Update(false);
                exit;
            end;
            RunMgt.Resume(Rec."Run ID");
        end;
        ShowResult();
    end;

    local procedure ShowResult()
    var
        RunMgt: Codeunit "ODBC Write Run Mgt ori";
        Result: Text;
    begin
        Rec.Get(Rec."Run ID");
        Result := StrSubstNo(ResultMsg, Rec."Confirmed Rows", Rec."Expected Count", Rec.Status);
        if RunMgt.MayStillArrive(Rec."Run ID") then
            Result += '\\' + WaitMsg;
        CurrPage.Update(false);
        Message(Result);
    end;

    var
        IsStarted: Boolean;
        SendQst: Label 'Send %1 rows to %2?', Comment = '%1 = number of rows, %2 = external table; is-IS=Senda %1 línur í %2?';
        ResultMsg: Label '%1 of %2 rows are confirmed. The status of the run is %3.', Comment = '%1 = number of confirmed rows, %2 = number of rows, %3 = status; is-IS=%1 af %2 línum eru staðfestar. Staða keyrslunnar er %3.';
        WaitMsg: Label 'A batch without a known outcome may still arrive, so nothing is sent until the outcome wait of the ODBC source has passed.', Comment = 'is-IS=Bunki án þekktrar útkomu getur enn borist og því er ekkert sent fyrr en biðin eftir útkomu á ODBC-uppsprettunni er liðin.';
}
