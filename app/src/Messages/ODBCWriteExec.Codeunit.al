namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;

/// <summary>
/// ODBC.Write.Run, ODBC.WriteRun.Get and ODBC.WriteRun.Resume. As a codeunit it runs the sending part, so that an error
/// after a commit is still answered with the state of the run.
/// </summary>
codeunit 73741259 "ODBC Write Exec ori"
{
    Access = Internal;
    InherentPermissions = X;
    TableNo = "ODBC Write Run ori";

    var
        RunMgt: Codeunit "ODBC Write Run Mgt ori";
        Preview: Codeunit "ODBC Write Preview ori";
        SendableIds: List of [Guid];
        IsResume: Boolean;
        OmitCommitErr: Label 'A write commits after every batch, so it cannot run with Omit Commit.', Comment = 'is-IS=Skrif staðfesta eftir hvern bunka og því er ekki hægt að keyra þau með Omit Commit.';
        OmitCommitNextTxt: Label 'Send the call without Omit Commit. In a playbook, switch Commit After Step on.', Comment = 'is-IS=Sendu kallið án Omit Commit. Í leikbók skaltu kveikja á Staðfesta eftir skref.';
        PreviewIdErr: Label 'Specify previewId as the ID from ODBC.Write.Preview.', Comment = 'is-IS=Tilgreindu previewId sem kennið úr ODBC.Write.Preview.';
        RunIdErr: Label 'Specify runId as the ID of a write run.', Comment = 'is-IS=Tilgreindu runId sem kenni skrifkeyrslu.';
        CountMissingErr: Label 'expectedCount is required for a write, also when Bifrost Setup does not require confirmation.', Comment = 'is-IS=expectedCount er nauðsynlegt fyrir skrif, líka þegar Bifröst-uppsetningin krefst ekki staðfestingar.';
        CountNextTxt: Label 'Send expectedCount: rowCount from the preview, or remainingCount of the run.', Comment = 'is-IS=Sendu expectedCount: rowCount úr forskoðuninni eða remainingCount keyrslunnar.';
        SetupModeErr: Label 'A write cannot run while Bifrost setup mode is active.', Comment = 'is-IS=Ekki er hægt að keyra skrif meðan uppsetningarhamur Bifröst er virkur.';
        SetupModeNextTxt: Label 'End setup mode and try again.', Comment = 'is-IS=Ljúktu uppsetningarham og reyndu aftur.';
        PreviewMissingErr: Label 'The preview does not exist.', Comment = 'is-IS=Forskoðunin er ekki til.';
        RunMissingErr: Label 'The write run does not exist.', Comment = 'is-IS=Skrifkeyrslan er ekki til.';
        NewPreviewNextTxt: Label 'Use ODBC.Write.Preview to make a new preview.', Comment = 'is-IS=Notaðu ODBC.Write.Preview til að gera nýja forskoðun.';
        RunIdNextTxt: Label 'Send as runId the previewId that was run with ODBC.Write.Run.', Comment = 'is-IS=Sendu sem runId það previewId sem var keyrt með ODBC.Write.Run.';
        FailureNextTxt: Label 'Do not repeat the call. Ask a person to check the error, or make a new preview.', Comment = 'is-IS=Ekki endurtaka kallið. Biddu einhvern um að yfirfara villuna eða gerðu nýja forskoðun.';
        OtherUserErr: Label 'The preview was made by another user.', Comment = 'is-IS=Annar notandi gerði forskoðunina.';
        StartedErr: Label 'The preview has already been used.', Comment = 'is-IS=Forskoðunin hefur þegar verið notuð.';
        StartedNextTxt: Label 'Use ODBC.WriteRun.Get with the same ID, or make a new preview.', Comment = 'is-IS=Notaðu ODBC.WriteRun.Get með sama kenni eða gerðu nýja forskoðun.';
        ExpiredErr: Label 'The preview is older than 30 minutes.', Comment = 'is-IS=Forskoðunin er eldri en 30 mínútna.';
        ChangedErr: Label 'The mapping is no longer released in the version of the preview.', Comment = 'is-IS=Vörpunin er ekki lengur útgefin í útgáfu forskoðunarinnar.';
        SourceErr: Label 'The write source of the preview is missing, blocked or not a write source.', Comment = 'is-IS=Skrifuppsprettu forskoðunarinnar vantar, hún er lokuð eða er ekki skrifuppspretta.';
        SourceNextTxt: Label 'Ask an ODBC administrator to check the write source.', Comment = 'is-IS=Biddu ODBC-kerfisstjóra um að yfirfara skrifuppsprettuna.';
        ReadOnlyErr: Label 'The write source %1 is set to Read only.', Comment = '%1 = source code; is-IS=Skrifuppsprettan %1 er stillt á Eingöngu lestur.';
        ReadNextTxt: Label 'Ask an administrator for read access, or let a user with that access do this.', Comment = 'is-IS=Biddu kerfisstjóra um lesaðgang eða láttu notanda með þann aðgang gera þetta.';
        BlockedNextTxt: Label 'Call ODBC.Write.Run again after retryAfter. Make a new preview if this one is then older than 30 minutes.', Comment = 'is-IS=Kallaðu aftur á ODBC.Write.Run eftir retryAfter. Gerðu nýja forskoðun ef þessi er þá orðin eldri en 30 mínútna.';
        NotStartedErr: Label 'The run has not been started, so there is nothing to resume.', Comment = 'is-IS=Keyrslan hefur ekki verið ræst og því er ekkert til að halda áfram með.';
        NotStartedNextTxt: Label 'Use ODBC.Write.Run with previewId and expectedCount.', Comment = 'is-IS=Notaðu ODBC.Write.Run með previewId og expectedCount.';
        CountChangedErr: Label 'expectedCount is %1, but %2 rows would be sent. Nothing was sent.', Comment = '%1 = sent count, %2 = actual count; is-IS=expectedCount er %1 en %2 línur yrðu sendar. Ekkert var sent.';
        RemainingChangedErr: Label 'expectedCount is %1, but %2 rows remain. Nothing was sent.', Comment = '%1 = sent count, %2 = remaining rows; is-IS=expectedCount er %1 en %2 línur eru eftir. Ekkert var sent.';
        RemainingNextTxt: Label 'Use ODBC.WriteRun.Get and send expectedCount as remainingCount.', Comment = 'is-IS=Notaðu ODBC.WriteRun.Get og sendu remainingCount sem expectedCount.';
        CapErr: Label 'The preview has %1 records and the row cap of the mapping is %2.', Comment = '%1 = number of records, %2 = row cap; is-IS=Forskoðunin er með %1 færslur og línuhámark vörpunarinnar er %2.';
        CapNextTxt: Label 'Make a new preview with a narrower selection.', Comment = 'is-IS=Gerðu nýja forskoðun með þrengra vali.';
        UnknownErr: Label 'The outcome of at least one batch is not known.', Comment = 'is-IS=Útkoma að minnsta kosti eins bunka er ekki þekkt.';
        WaitingNextTxt: Label 'Call ODBC.WriteRun.Resume after retryAfter, with expectedCount set to remainingCount.', Comment = 'is-IS=Kallaðu á ODBC.WriteRun.Resume eftir retryAfter með expectedCount stillt á remainingCount.';
        ResumeNextTxt: Label 'Call ODBC.WriteRun.Resume with expectedCount set to remainingCount.', Comment = 'is-IS=Kallaðu á ODBC.WriteRun.Resume með expectedCount stillt á remainingCount.';
        NewRunNextTxt: Label 'Make a new preview with ODBC.Write.Preview and run it. The same records can be sent again safely: rows are updated by key, so no row is added twice.', Comment = 'is-IS=Gerðu nýja forskoðun með ODBC.Write.Preview og keyrðu hana. Óhætt er að senda sömu færslurnar aftur: línur eru uppfærðar eftir lykli og því bætist engin lína við tvisvar.';
        NewRunWaitingNextTxt: Label 'After retryAfter, make a new preview with ODBC.Write.Preview and run it. The same records can be sent again safely: rows are updated by key, so no row is added twice.', Comment = 'is-IS=Gerðu nýja forskoðun með ODBC.Write.Preview eftir retryAfter og keyrðu hana. Óhætt er að senda sömu færslurnar aftur: línur eru uppfærðar eftir lykli og því bætist engin lína við tvisvar.';
        StoppedErr: Label 'The run stopped before all batches were confirmed.', Comment = 'is-IS=Keyrslan stöðvaðist áður en allir bunkar voru staðfestir.';

    trigger OnRun()
    begin
        if IsResume then
            RunMgt.Resume(Rec."Run ID")
        else
            RunMgt.StartPreview(Rec."Run ID", SendableIds);
    end;

    /// <summary>Answers ODBC.Write.Run.</summary>
    /// <param name="Argument">Request and response envelope.</param>
    internal procedure Run(var Argument: Record "Message Argument ori")
    var
        WriteRun: Record "ODBC Write Run ori";
        Mapping: Record "ODBC Write Mapping ori";
        SetupMode: Codeunit "Bifrost Setup Mode ori";
        SourceRef: RecordRef;
        Request: JsonObject;
        Selection: JsonObject;
        Response: JsonObject;
        AppliedFilter: Text;
        Failure: Text;
        PreviewId: Guid;
        ExpectedCount: Integer;
    begin
        if not ReadRequest(Argument, 'previewId', PreviewIdErr, Request, PreviewId, ExpectedCount) then
            exit;
        if SetupMode.IsActive() then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, '', SetupModeErr, SetupModeNextTxt);
            exit;
        end;
        if not WriteRun.Get(PreviewId) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::RecordNotFound, 'previewId', PreviewMissingErr, NewPreviewNextTxt);
            exit;
        end;
        if WriteRun."User ID" <> CopyStr(UserId(), 1, MaxStrLen(WriteRun."User ID")) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PermissionDenied, 'previewId', OtherUserErr, NewPreviewNextTxt);
            exit;
        end;
        if WriteRun.Status <> WriteRun.Status::Previewed then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, 'previewId', StartedErr, StartedNextTxt);
            exit;
        end;
        if CurrentDateTime() - WriteRun."Previewed At" > 30 * 60000 then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, 'previewId', ExpiredErr, NewPreviewNextTxt);
            exit;
        end;
        if not Mapping.Get(WriteRun."Mapping Code") then
            Clear(Mapping);
        if (Mapping.Status <> Mapping.Status::Released) or (Mapping.Version <> WriteRun."Mapping Version") then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, 'previewId', ChangedErr, NewPreviewNextTxt);
            exit;
        end;
        if not CheckSource(Argument, WriteRun) then
            exit;
        if WriteRun."Caller Filter" <> '' then
            Selection.Add('filter', WriteRun."Caller Filter");
        // Refuses a field of the mapping or of a filter that the user may not read.
        if not Preview.OpenSelection(Argument, Selection, Mapping, SourceRef, AppliedFilter) then
            exit;
        if RefuseBlocked(Argument, WriteRun, 'previewId', BlockedNextTxt) then
            exit;
        if not CountRecords(Argument, Mapping, PreviewId, SourceRef, ExpectedCount) then
            exit;
        // Ends the check: StartPreview takes the lock again and repeats the checks that two calls could both pass.
        Commit();
        IsResume := false;
        if Send(WriteRun) then
            Answer(Argument, PreviewId, '', Response)
        else begin
            Failure := GetLastErrorText();
            if WriteRun.Get(PreviewId) and (WriteRun.Status = WriteRun.Status::Previewed) then begin
                if not RefuseBlocked(Argument, WriteRun, 'previewId', BlockedNextTxt) then
                    Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, 'previewId', Failure, NewPreviewNextTxt);
            end else
                Answer(Argument, PreviewId, Failure, Response);
        end;
    end;

    /// <summary>Answers ODBC.WriteRun.Get.</summary>
    /// <param name="Argument">Request and response envelope.</param>
    internal procedure Get(var Argument: Record "Message Argument ori")
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        Request: JsonObject;
        Response: JsonObject;
        Batches: JsonArray;
        Entry: JsonObject;
        Allowed: List of [Text];
        RunId: Guid;
    begin
        Allowed.Add('runId');
        Request := Argument.GetRequestJson();
        if not Preview.CheckRequest(Argument, Allowed, Request) then
            exit;
        if not ReadId(Request, 'runId', Argument, RunIdErr, RunId) then
            exit;
        if not WriteRun.Get(RunId) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::RecordNotFound, 'runId', RunMissingErr, RunIdNextTxt);
            exit;
        end;
        Response.Add('status', 'Success');
        AddRun(WriteRun, Response);
        // The filter of the caller is left out: it can hold business values.
        Response.Add('mapping', WriteRun."Mapping Code");
        Response.Add('mappingVersion', WriteRun."Mapping Version");
        Response.Add('expectedCount', WriteRun."Expected Count");
        Response.Add('confirmedRows', WriteRun."Confirmed Rows");
        Response.Add('batchCount', WriteRun."Batch Count");
        AddTime(Response, 'previewedAt', WriteRun."Previewed At");
        AddTime(Response, 'startedAt', WriteRun."Started At");
        Batch.SetRange("Run ID", RunId);
        if Batch.FindSet() then
            repeat
                Clear(Entry);
                Entry.Add('batchNo', Batch."Batch No.");
                Entry.Add('status', Batch.Status.Names().Get(Batch.Status.Ordinals().IndexOf(Batch.Status.AsInteger())));
                Entry.Add('rowCount', Batch."Row Count");
                Entry.Add('attempts', Batch.Attempts);
                AddTime(Entry, 'sentAt', Batch."Sent At");
                AddTime(Entry, 'settledAt', Batch."Settled At");
                Entry.Add('affectedRows', Batch."Affected Rows");
                Entry.Add('failureStage', Batch."Failure Stage");
                Entry.Add('stopReason', Batch."Stop Reason");
                Batches.Add(Entry);
            until Batch.Next() = 0;
        Response.Add('batches', Batches);
        Respond(Argument, Response);
    end;

    /// <summary>Answers ODBC.WriteRun.Resume.</summary>
    /// <param name="Argument">Request and response envelope.</param>
    internal procedure Resume(var Argument: Record "Message Argument ori")
    var
        WriteRun: Record "ODBC Write Run ori";
        Request: JsonObject;
        Response: JsonObject;
        RunId: Guid;
        ExpectedCount: Integer;
        Remaining: Integer;
        ClaimedAt: DateTime;
        Failure: Text;
        CodeName: Text;
        RefusalNextStep: Text;
        Refusal: Text;
    begin
        if not ReadRequest(Argument, 'runId', RunIdErr, Request, RunId, ExpectedCount) then
            exit;
        if not WriteRun.Get(RunId) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::RecordNotFound, 'runId', RunMissingErr, RunIdNextTxt);
            exit;
        end;
        Refusal := RunMgt.GetResumeRefusal(WriteRun, CodeName, RefusalNextStep);
        if Refusal <> '' then begin
            case CodeName of
                '':
                    Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, '', Refusal, SetupModeNextTxt);
                'PermissionDenied':
                    Refuse(Argument, Enum::"Bifrost Error Code ori"::PermissionDenied, '', Refusal, ReadNextTxt);
                else
                    Refuse(Argument, ToErrorCode(CodeName), '', Refusal, RefusalNextStep);
            end;
            exit;
        end;
        if WriteRun.Status = WriteRun.Status::Previewed then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, 'runId', NotStartedErr, NotStartedNextTxt);
            exit;
        end;
        // Only Pending batches are counted and sent, so no row is sent that expectedCount does not include.
        Remaining := RunMgt.RowsPending(RunId);
        if ExpectedCount <> Remaining then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::ConfirmationMismatch, 'expectedCount', StrSubstNo(RemainingChangedErr, ExpectedCount, Remaining), RemainingNextTxt);
            exit;
        end;
        Commit();
        IsResume := true;
        ClaimedAt := WriteRun."Started At";
        if Send(WriteRun) then
            Answer(Argument, RunId, '', Response)
        else begin
            Failure := GetLastErrorText();
            // An unchanged Started At means that the run was stopped before it sent anything, as another run on its table does.
            if WriteRun.Get(RunId) and (WriteRun."Started At" = ClaimedAt) then
                if RefuseBlocked(Argument, WriteRun, 'runId', WaitingNextTxt) then
                    exit;
            Answer(Argument, RunId, Failure, Response);
        end;
    end;

    local procedure ToErrorCode(CodeName: Text): Enum "Bifrost Error Code ori"
    var
        Names: List of [Text];
    begin
        Names := Enum::"Bifrost Error Code ori".Names();
        if not Names.Contains(CodeName) then
            exit(Enum::"Bifrost Error Code ori"::PreconditionFailed);
        exit(Enum::"Bifrost Error Code ori".FromInteger(Enum::"Bifrost Error Code ori".Ordinals().Get(Names.IndexOf(CodeName))));
    end;

    local procedure Send(var WriteRun: Record "ODBC Write Run ori"): Boolean
    var
        Runner: Codeunit "ODBC Write Exec ori";
    begin
        ClearLastError();
        Runner.Prepare(IsResume, SendableIds);
        exit(Runner.Run(WriteRun));
    end;

    /// <summary>Sets what the sending part does.</summary>
    /// <param name="Resuming">True to resume a started run.</param>
    /// <param name="Ids">The records of a new run.</param>
    internal procedure Prepare(Resuming: Boolean; Ids: List of [Guid])
    begin
        IsResume := Resuming;
        SendableIds := Ids;
    end;

    // Omit Commit, unknown parameter, then the ID and expectedCount, in this order.
    local procedure ReadRequest(var Argument: Record "Message Argument ori"; IdName: Text; IdError: Text; var Request: JsonObject; var Id: Guid; var ExpectedCount: Integer): Boolean
    var
        ConfirmGate: Codeunit "Confirm Gate ori";
        Allowed: List of [Text];
    begin
        if Argument."Omit Commit" then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, '', OmitCommitErr, OmitCommitNextTxt);
            exit(false);
        end;
        Allowed.Add(IdName);
        Allowed.Add('expectedCount');
        Request := Argument.GetRequestJson();
        if not Preview.CheckRequest(Argument, Allowed, Request) then
            exit(false);
        if not ReadId(Request, IdName, Argument, IdError, Id) then
            exit(false);
        // MissingParameter and never ConfirmationRequired: a playbook must not repeat this call with a count of its own.
        if not Request.Contains('expectedCount') then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::MissingParameter, 'expectedCount', CountMissingErr, CountNextTxt);
            exit(false);
        end;
        exit(ConfirmGate.ReadExpectedCount(Argument, ExpectedCount));
    end;

    local procedure ReadId(Request: JsonObject; IdName: Text; var Argument: Record "Message Argument ori"; IdError: Text; var Id: Guid): Boolean
    var
        Token: JsonToken;
    begin
        if not Request.Get(IdName, Token) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::MissingParameter, IdName, IdError, IdNextStep(IdName));
            exit(false);
        end;
        if Token.IsValue() then
            if Evaluate(Id, Token.AsValue().AsText()) then
                if not IsNullGuid(Id) then
                    exit(true);
        Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameterFormat, IdName, IdError, IdNextStep(IdName));
        exit(false);
    end;

    local procedure IdNextStep(IdName: Text): Text
    begin
        if IdName = 'runId' then
            exit(RunIdNextTxt);
        exit(NewPreviewNextTxt);
    end;

    local procedure CheckSource(var Argument: Record "Message Argument ori"; WriteRun: Record "ODBC Write Run ori"): Boolean
    var
        Source: Record "ODBC Source ori";
    begin
        if not Source.Get(WriteRun."ODBC Source Code") then
            Clear(Source);
        if (Source.Code = '') or Source.Blocked or (Source.Purpose <> Source.Purpose::Write) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, 'previewId', SourceErr, SourceNextTxt);
            exit(false);
        end;
        if not TryAssertCanWrite(Source) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, 'previewId', GetLastErrorText(), SourceNextTxt);
            exit(false);
        end;
        if Source."Read Only" then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, 'previewId', StrSubstNo(ReadOnlyErr, Source.Code), SourceNextTxt);
            exit(false);
        end;
        exit(true);
    end;

    [TryFunction]
    local procedure TryAssertCanWrite(Source: Record "ODBC Source ori")
    var
        WriteGuard: Codeunit "ODBC Write Guard ori";
        Validation: Codeunit "ODBC Setup Validation ori";
    begin
        WriteGuard.AssertCanWrite(Source);
        Validation.ValidateSetup(Source.Code);
    end;

    // The stored records that still exist, are inside both filters and pass the row check.
    local procedure CountRecords(var Argument: Record "Message Argument ori"; Mapping: Record "ODBC Write Mapping ori"; PreviewId: Guid; var SourceRef: RecordRef; ExpectedCount: Integer): Boolean
    var
        BatchRecord: Record "ODBC Write Batch Record ori";
        Batches: Codeunit "ODBC Write Batches ori";
        Refused: Dictionary of [Guid, List of [Text]];
        Found: List of [Guid];
        SystemId: Guid;
    begin
        BatchRecord.SetRange("Run ID", PreviewId);
        BatchRecord.SetRange("Batch No.", 0);
        if BatchRecord.Count() > Preview.RowCap(Mapping) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::LimitExceeded, 'previewId', StrSubstNo(CapErr, BatchRecord.Count(), Preview.RowCap(Mapping)), CapNextTxt);
            exit(false);
        end;
        if BatchRecord.FindSet() then
            repeat
                SourceRef.FilterGroup(12);
                SourceRef.Field(SourceRef.SystemIdNo()).SetRange(BatchRecord."Record SystemId");
                SourceRef.FilterGroup(0);
                if not SourceRef.IsEmpty() then
                    Found.Add(BatchRecord."Record SystemId");
            until BatchRecord.Next() = 0;
        Batches.Check(Mapping, Found, Refused);
        Clear(SendableIds);
        foreach SystemId in Found do
            if not Refused.ContainsKey(SystemId) then
                SendableIds.Add(SystemId);
        if SendableIds.Count() = ExpectedCount then
            exit(true);
        Refuse(Argument, Enum::"Bifrost Error Code ori"::ConfirmationMismatch, 'expectedCount', StrSubstNo(CountChangedErr, ExpectedCount, SendableIds.Count()), NewPreviewNextTxt);
        exit(false);
    end;

    // Another run on the same external table blocks this one. The answer says until when.
    local procedure RefuseBlocked(var Argument: Record "Message Argument ori"; WriteRun: Record "ODBC Write Run ori"; Parameter: Text; NextStep: Text): Boolean
    var
        Response: JsonObject;
        BlockingRunId: Guid;
        BlockedUntil: DateTime;
    begin
        if not RunMgt.IsBlocked(WriteRun."Run ID", BlockingRunId, BlockedUntil) then
            exit(false);
        Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, Parameter, RunMgt.BlockedText(BlockingRunId, BlockedUntil), NextStep);
        Response := Argument.GetResponseJson();
        if WriteRun.Status <> WriteRun.Status::Previewed then
            AddRun(WriteRun, Response);
        AddWaiting(BlockedUntil, Response);
        Argument.SetResponseJson(Response);
        exit(true);
    end;

    // Success only when every batch is confirmed. Every other state is an error with the same run fields.
    local procedure Answer(var Argument: Record "Message Argument ori"; RunId: Guid; Failure: Text; Response: JsonObject)
    var
        WriteRun: Record "ODBC Write Run ori";
        ErrorCode: Enum "Bifrost Error Code ori";
        ErrorText: Text;
        NextStep: Text;
        RetryAfter: DateTime;
    begin
        // A retention policy can delete a run while its last answer is still on the way.
        if not WriteRun.Get(RunId) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::RecordNotFound, '', RunMissingErr, NewRunNextTxt);
            exit;
        end;
        if (WriteRun.Status = WriteRun.Status::Completed) and (Failure = '') then begin
            Response.Add('status', 'Success');
            AddRun(WriteRun, Response);
            Respond(Argument, Response);
            exit;
        end;
        RetryAfter := RunMgt.WaitUntil(WriteRun);
        ErrorCode := ErrorCode::Retryable;
        ErrorText := StoppedErr;
        if RunMgt.HasUnanswered(RunId) then
            ErrorText := UnknownErr;
        NextStep := StateNextStep(RunMgt.RowsPending(RunId) > 0, RetryAfter <> 0DT);
        if Failure <> '' then begin
            ErrorCode := ErrorCode::PreconditionFailed;
            ErrorText := Failure;
            NextStep := FailureNextTxt;
        end;
        Argument.RespondWithError(ErrorCode, ErrorText, '', '', '', NextStep);
        Response := Argument.GetResponseJson();
        AddRun(WriteRun, Response);
        if RetryAfter <> 0DT then
            AddWaiting(RetryAfter, Response);
        Argument.SetResponseJson(Response);
    end;

    // Rows that were never sent are resumed. Rows without an answer belong to a new run, because this one never repeats them.
    local procedure StateNextStep(HasPending: Boolean; IsWaiting: Boolean): Text
    begin
        case true of
            HasPending and IsWaiting:
                exit(WaitingNextTxt);
            HasPending:
                exit(ResumeNextTxt);
            IsWaiting:
                exit(NewRunWaitingNextTxt);
            else
                exit(NewRunNextTxt);
        end;
    end;

    local procedure AddWaiting(RetryAfter: DateTime; var Response: JsonObject)
    begin
        Response.Add('waiting', true);
        AddTime(Response, 'retryAfter', RetryAfter);
    end;

    local procedure AddRun(WriteRun: Record "ODBC Write Run ori"; var Response: JsonObject)
    begin
        Response.Add('runId', LowerCase(DelChr(Format(WriteRun."Run ID", 0, 4), '=', '{}')));
        Response.Add('runStatus', WriteRun.Status.Names().Get(WriteRun.Status.Ordinals().IndexOf(WriteRun.Status.AsInteger())));
        Response.Add('remainingCount', RunMgt.RowsPending(WriteRun."Run ID"));
        Response.Add('needsAttentionCount', RunMgt.RowsUnknown(WriteRun));
    end;

    local procedure AddTime(var Result: JsonObject; Name: Text; Value: DateTime)
    begin
        if Value <> 0DT then
            Result.Add(Name, Format(Value, 0, 9));
    end;

    local procedure Respond(var Argument: Record "Message Argument ori"; Response: JsonObject)
    begin
        Argument.SetResponseJson(Response);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    local procedure Refuse(var Argument: Record "Message Argument ori"; ErrorCode: Enum "Bifrost Error Code ori"; Parameter: Text; Message: Text; NextStep: Text)
    begin
        Argument.RespondWithError(ErrorCode, Message, Parameter, '', '', NextStep);
    end;
}
