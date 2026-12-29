namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;

/// <summary>
/// Carries out a write run, as described in docs/design/odbc-write-path.md, section 5. It records the answers of the
/// agent and never reads the external table.
/// It commits after every batch, so it cannot take part in a transaction of the caller.
/// </summary>
codeunit 73741279 "ODBC Write Run Mgt ori"
{
    Access = Internal;
    InherentPermissions = X;

    var
        Ledger: Codeunit "ODBC Write Ledger ori";
        StartedErr: Label 'The run has already been started. Use Resume.', Comment = 'is-IS=Keyrslan hefur þegar verið ræst. Notaðu Halda áfram.';
        BlockedErr: Label 'The run %1 may still be writing to the same external table. Nothing can be sent to the table until %2.', Comment = '%1 = run ID, %2 = date and time; is-IS=Keyrslan %1 gæti enn verið að skrifa í sömu ytri töflu. Ekkert er hægt að senda í töfluna fyrr en %2.';
        SetupModeErr: Label 'Nothing can be sent while Bifrost setup mode is active.', Comment = 'is-IS=Ekkert er hægt að senda meðan uppsetningarhamur Bifröst er virkur.';
        NotStartedErr: Label 'The run has not been started, so there is nothing to resume.', Comment = 'is-IS=Keyrslan hefur ekki verið ræst og því er ekkert til að halda áfram með.';

    /// <summary>Sends the batches of a run that has not been started. Stops at the first batch that is not confirmed.</summary>
    /// <param name="RunId">A run from ODBC Write Ledger ori.</param>
    internal procedure Start(RunId: Guid)
    var
        WriteRun: Record "ODBC Write Run ori";
    begin
        WriteRun.ReadIsolation := IsolationLevel::UpdLock;
        WriteRun.Get(RunId);
        if WriteRun.Status <> WriteRun.Status::Previewed then
            Error(StartedErr);
        AssertNotBlocked(RunId);
        SendPendingBatches(RunId, Ledger.Claim(RunId));
    end;

    /// <summary>Makes the batches of a stored preview and sends them. Stops at the first batch that is not confirmed.</summary>
    /// <param name="RunId">The preview.</param>
    /// <param name="SystemIds">The records of the preview that are sent.</param>
    internal procedure StartPreview(RunId: Guid; SystemIds: List of [Guid])
    var
        WriteRun: Record "ODBC Write Run ori";
    begin
        WriteRun.ReadIsolation := IsolationLevel::UpdLock;
        WriteRun.Get(RunId);
        if WriteRun.Status <> WriteRun.Status::Previewed then
            Error(StartedErr);
        AssertNotBlocked(RunId);
        Ledger.AddBatches(RunId, SystemIds);
        SendPendingBatches(RunId, Ledger.Claim(RunId));
    end;

    /// <summary>
    /// Finds other runs that may still write to the same external table: one with a batch that is Sent or Unknown, or a
    /// Running one that was started or sent a batch a short time ago. Each blocks until its deadline and not after it.
    /// The lock on the relay connection lasts until the next commit, so two calls at the same moment cannot both start.
    /// </summary>
    /// <param name="RunId">The run that is about to send.</param>
    /// <param name="BlockingRunId">The run that blocks for the longest time.</param>
    /// <param name="BlockedUntil">The time after which the table can be written to again.</param>
    /// <returns>True when nothing may be sent.</returns>
    internal procedure IsBlocked(RunId: Guid; var BlockingRunId: Guid; var BlockedUntil: DateTime): Boolean
    var
        WriteRun: Record "ODBC Write Run ori";
        Other: Record "ODBC Write Run ori";
        Relay: Record "ODBC Relay Connection ori";
        OtherUntil: DateTime;
    begin
        BlockedUntil := 0DT;
        WriteRun.Get(RunId);
        Relay.ReadIsolation := IsolationLevel::UpdLock;
        if Relay.Get(WriteRun."Relay Connection Code") then;
        Other.ReadIsolation := IsolationLevel::UpdLock;
        Other.SetRange("Relay Connection Code", WriteRun."Relay Connection Code");
        Other.SetFilter(Status, '%1|%2', Other.Status::Running, Other.Status::Unknown);
        if Other.FindSet() then
            repeat
                if (Other."Run ID" <> RunId) and SameTarget(WriteRun, Other) then begin
                    OtherUntil := ActiveUntil(Other);
                    if OtherUntil > BlockedUntil then begin
                        BlockingRunId := Other."Run ID";
                        BlockedUntil := OtherUntil;
                    end;
                end;
            until Other.Next() = 0;
        exit(CurrentDateTime() < BlockedUntil);
    end;

    /// <summary>The refusal text of IsBlocked.</summary>
    /// <param name="BlockingRunId">The other run.</param>
    /// <param name="BlockedUntil">The time from IsBlocked.</param>
    /// <returns>The text.</returns>
    internal procedure BlockedText(BlockingRunId: Guid; BlockedUntil: DateTime): Text
    begin
        exit(StrSubstNo(BlockedErr, LowerCase(DelChr(Format(BlockingRunId, 0, 4), '=', '{}')), BlockedUntil));
    end;

    local procedure AssertNotBlocked(RunId: Guid)
    var
        BlockingRunId: Guid;
        BlockedUntil: DateTime;
    begin
        if IsBlocked(RunId, BlockingRunId, BlockedUntil) then
            Error(BlockedText(BlockingRunId, BlockedUntil));
    end;

    // A Running run can send its next batch at any moment, so its last activity counts as well.
    local procedure ActiveUntil(Other: Record "ODBC Write Run ori"): DateTime
    var
        Batch: Record "ODBC Write Batch ori";
        LastActivity: DateTime;
    begin
        if Other.Status <> Other.Status::Running then
            exit(Ledger.WaitUntil(Other));
        LastActivity := Other."Started At";
        Batch.SetRange("Run ID", Other."Run ID");
        if Batch.FindSet() then
            repeat
                if Batch."Sent At" > LastActivity then
                    LastActivity := Batch."Sent At";
            until Batch.Next() = 0;
        exit(Ledger.Deadline(Other, LastActivity));
    end;

    local procedure SameTarget(WriteRun: Record "ODBC Write Run ori"; Other: Record "ODBC Write Run ori"): Boolean
    begin
        exit((UpperCase(Other."Database Alias") = UpperCase(WriteRun."Database Alias")) and
            (UpperCase(Other."External Schema") = UpperCase(WriteRun."External Schema")) and
            (UpperCase(Other."External Table") = UpperCase(WriteRun."External Table")));
    end;

    /// <summary>
    /// Sends the Pending batches of a started run and stops at the first one that is not confirmed. It never sends a batch
    /// that is Sent or Unknown, and it sends nothing while such a batch is inside its wait.
    /// </summary>
    /// <param name="RunId">A run that has been started.</param>
    internal procedure Resume(RunId: Guid)
    var
        WriteRun: Record "ODBC Write Run ori";
    begin
        WriteRun.Get(RunId);
        if WriteRun.Status = WriteRun.Status::Previewed then
            Error(NotStartedErr);
        AssertMayResume(WriteRun);
        Ledger.StoreAbandoned(RunId);
        Commit();
        if not HasWork(WriteRun) then
            exit;
        AssertNotBlocked(RunId);
        // Another session can have resumed the run while this one waited for the lock.
        WriteRun.ReadIsolation := IsolationLevel::UpdLock;
        WriteRun.Get(RunId);
        if HasWork(WriteRun) then
            SendPendingBatches(RunId, Ledger.Claim(RunId))
        else
            Commit();
    end;

    local procedure HasWork(WriteRun: Record "ODBC Write Run ori"): Boolean
    begin
        exit((RowsPending(WriteRun."Run ID") > 0) and (Ledger.WaitUntil(WriteRun) = 0DT));
    end;

    /// <summary>
    /// Why the current user may not resume this run: setup mode, or a mapped or filtered field that the user may not read.
    /// </summary>
    /// <param name="WriteRun">The run.</param>
    /// <param name="CodeName">The error code of a refused selection. Empty for setup mode.</param>
    /// <param name="NextStep">The next step of a refused selection.</param>
    /// <returns>Empty when the user may resume.</returns>
    internal procedure GetResumeRefusal(WriteRun: Record "ODBC Write Run ori"; var CodeName: Text; var NextStep: Text): Text
    var
        Mapping: Record "ODBC Write Mapping ori";
        SetupMode: Codeunit "Bifrost Setup Mode ori";
        Preview: Codeunit "ODBC Write Preview ori";
    begin
        CodeName := '';
        NextStep := '';
        // In setup mode Foundation opens some data for reading, so its read check would prove nothing.
        if SetupMode.IsActive() then
            exit(SetupModeErr);
        // A mapping that is gone sends nothing: the batch cannot be made ready.
        if not Mapping.Get(WriteRun."Mapping Code") then
            exit('');
        exit(Preview.GetReadRefusal(Mapping, WriteRun."Caller Filter", CodeName, NextStep));
    end;

    local procedure AssertMayResume(WriteRun: Record "ODBC Write Run ori")
    var
        CodeName: Text;
        NextStep: Text;
        Refusal: Text;
    begin
        Refusal := GetResumeRefusal(WriteRun, CodeName, NextStep);
        if Refusal <> '' then
            Error(Refusal);
    end;

    /// <summary>The number of rows in Pending batches, which are the ones that Resume sends.</summary>
    /// <param name="RunId">The run.</param>
    /// <returns>0 when nothing is left to send.</returns>
    internal procedure RowsPending(RunId: Guid): Integer
    var
        Batch: Record "ODBC Write Batch ori";
    begin
        Batch.SetRange("Run ID", RunId);
        Batch.SetRange(Status, Batch.Status::Pending);
        Batch.CalcSums("Row Count");
        exit(Batch."Row Count");
    end;

    /// <summary>The number of rows in Unknown batches. A batch that is still Sent after its wait counts as Unknown.</summary>
    /// <param name="WriteRun">The run.</param>
    /// <returns>The number of rows.</returns>
    internal procedure RowsUnknown(WriteRun: Record "ODBC Write Run ori") RowCount: Integer
    var
        Batch: Record "ODBC Write Batch ori";
    begin
        Batch.SetRange("Run ID", WriteRun."Run ID");
        Batch.SetFilter(Status, '%1|%2', Batch.Status::Sent, Batch.Status::Unknown);
        if Batch.FindSet() then
            repeat
                if (Batch.Status = Batch.Status::Unknown) or Ledger.IsWaitOver(WriteRun, Batch) then
                    RowCount += Batch."Row Count";
            until Batch.Next() = 0;
    end;

    /// <summary>Whether a batch has no answer: it is Unknown, or Sent and not settled.</summary>
    /// <param name="RunId">The run.</param>
    /// <returns>True when at least one batch has no known outcome.</returns>
    internal procedure HasUnanswered(RunId: Guid): Boolean
    var
        Batch: Record "ODBC Write Batch ori";
    begin
        Batch.SetRange("Run ID", RunId);
        Batch.SetFilter(Status, '%1|%2', Batch.Status::Sent, Batch.Status::Unknown);
        exit(not Batch.IsEmpty());
    end;

    /// <summary>Until when the run sends nothing because of its own batches without an answer.</summary>
    /// <param name="WriteRun">The run.</param>
    /// <returns>0DT when it does not have to wait.</returns>
    internal procedure WaitUntil(WriteRun: Record "ODBC Write Run ori"): DateTime
    begin
        exit(Ledger.WaitUntil(WriteRun));
    end;

    local procedure SendPendingBatches(RunId: Guid; ClaimedAt: DateTime)
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        BatchNumbers: List of [Integer];
        BatchNo: Integer;
        SendBefore: DateTime;
    begin
        WriteRun.Get(RunId);
        // The states change while the batches are sent, so the numbers are read first.
        Batch.SetRange("Run ID", RunId);
        Batch.SetRange(Status, Batch.Status::Pending);
        if Batch.FindSet() then
            repeat
                BatchNumbers.Add(Batch."Batch No.");
            until Batch.Next() = 0;
        Batch.Reset();
        // Other runs on the table wait this long after a start and after every batch, and not longer.
        SendBefore := Ledger.Deadline(WriteRun, ClaimedAt);
        foreach BatchNo in BatchNumbers do begin
            Batch.Get(RunId, BatchNo);
            if not SendBatch(Batch, ClaimedAt, SendBefore) then
                exit;
            SendBefore := Ledger.Deadline(WriteRun, Batch."Sent At");
        end;
    end;

    // True only when the batch is confirmed.
    local procedure SendBatch(var Batch: Record "ODBC Write Batch ori"; ClaimedAt: DateTime; SendBefore: DateTime): Boolean
    var
        WriteSend: Codeunit "ODBC Write Send ori";
        FailureStage: Codeunit "ODBC Failure Stage ori";
        Reason: Text;
        IsAnswered: Boolean;
    begin
        // Codeunit.Run needs a closed transaction, and what it stores as Sent must not depend on this session.
        Commit();
        WriteSend.SetClaim(ClaimedAt, SendBefore);
        IsAnswered := WriteSend.Run(Batch);
        Reason := GetLastErrorText();
        if not IsAnswered and not WriteSend.IsCommitted() then begin
            Ledger.NoteNotSent(Batch, Reason);
            Commit();
            Error(Reason);
        end;
        // The run can have been deleted while this session waited for its answer.
        if not Batch.Get(Batch."Run ID", Batch."Batch No.") then
            exit(false);
        if not IsAnswered then begin
            Batch."Failure Stage" := CopyStr(FailureStage.Stage(), 1, MaxStrLen(Batch."Failure Stage"));
            Batch."Failure HTTP Status" := FailureStage.HttpStatus();
            // No failure proves that the request was not sent, not even relaySend.
            Ledger.Settle(Batch, Batch.Status::Unknown);
        end;
        Commit();
        exit(Batch.Status = Batch.Status::Confirmed);
    end;
}
