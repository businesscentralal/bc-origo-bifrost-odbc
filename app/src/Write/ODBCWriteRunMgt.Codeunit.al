namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;

/// <summary>
/// Carries out a write run and finds out what happened to it, as described in docs/design/odbc-write-path.md, section 5.
/// It commits after every batch, so it cannot take part in a transaction of the caller.
/// </summary>
codeunit 73741279 "ODBC Write Run Mgt ori"
{
    Access = Internal;
    InherentPermissions = X;

    var
        Ledger: Codeunit "ODBC Write Ledger ori";
        StartedErr: Label 'The run has already been started. Use Resume.', Comment = 'is-IS=Keyrslan hefur þegar verið ræst. Notaðu Halda áfram.';
        BlockedErr: Label 'The run %1 on the same external table is still being sent or has a batch without a known outcome. Check its outcome or resume it first.', Comment = '%1 = run ID; is-IS=Keyrslan %1 á sömu ytri töflu er enn í sendingu eða á bunka án þekktrar útkomu. Athugaðu útkomu hennar eða haltu henni áfram fyrst.';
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
        Ledger.Claim(RunId);
        SendOpenBatches(RunId);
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
        Ledger.Claim(RunId);
        SendOpenBatches(RunId);
    end;

    /// <summary>
    /// Finds another run that may still write to the same external table: one with a batch without a known outcome, or one
    /// that was started or sent a batch within its outcome wait. The lock on the relay connection lasts until the next
    /// commit, so two calls at the same moment cannot both start.
    /// </summary>
    /// <param name="RunId">The run that is about to send.</param>
    /// <param name="BlockingRunId">The other run.</param>
    /// <returns>True when nothing may be sent.</returns>
    internal procedure IsBlocked(RunId: Guid; var BlockingRunId: Guid): Boolean
    var
        WriteRun: Record "ODBC Write Run ori";
        Other: Record "ODBC Write Run ori";
        Relay: Record "ODBC Relay Connection ori";
    begin
        WriteRun.Get(RunId);
        Relay.ReadIsolation := IsolationLevel::UpdLock;
        if Relay.Get(WriteRun."Relay Connection Code") then;
        Other.ReadIsolation := IsolationLevel::UpdLock;
        Other.SetRange("Relay Connection Code", WriteRun."Relay Connection Code");
        Other.SetFilter(Status, '%1|%2|%3', Other.Status::Running, Other.Status::Unknown, Other.Status::Failed);
        if Other.FindSet() then
            repeat
                if (Other."Run ID" <> RunId) and SameTarget(WriteRun, Other) then
                    if IsActiveRun(Other) then begin
                        BlockingRunId := Other."Run ID";
                        exit(true);
                    end;
            until Other.Next() = 0;
        exit(false);
    end;

    /// <summary>The refusal text of IsBlocked.</summary>
    /// <param name="BlockingRunId">The other run.</param>
    /// <returns>The text.</returns>
    internal procedure BlockedText(BlockingRunId: Guid): Text
    begin
        exit(StrSubstNo(BlockedErr, LowerCase(DelChr(Format(BlockingRunId, 0, 4), '=', '{}'))));
    end;

    local procedure AssertNotBlocked(RunId: Guid)
    var
        BlockingRunId: Guid;
    begin
        if IsBlocked(RunId, BlockingRunId) then
            Error(BlockedText(BlockingRunId));
    end;

    local procedure SameTarget(WriteRun: Record "ODBC Write Run ori"; Other: Record "ODBC Write Run ori"): Boolean
    begin
        exit((UpperCase(Other."Database Alias") = UpperCase(WriteRun."Database Alias")) and
            (UpperCase(Other."External Schema") = UpperCase(WriteRun."External Schema")) and
            (UpperCase(Other."External Table") = UpperCase(WriteRun."External Table")));
    end;

    local procedure IsActiveRun(Other: Record "ODBC Write Run ori"): Boolean
    var
        Batch: Record "ODBC Write Batch ori";
        LastActivity: DateTime;
    begin
        Batch.SetRange("Run ID", Other."Run ID");
        Batch.SetFilter(Status, '%1|%2', Batch.Status::Sent, Batch.Status::Unknown);
        if not Batch.IsEmpty() then
            exit(true);
        if Other.Status <> Other.Status::Running then
            exit(false);
        LastActivity := Other."Started At";
        Batch.SetRange(Status);
        if Batch.FindSet() then
            repeat
                if Batch."Sent At" > LastActivity then
                    LastActivity := Batch."Sent At";
            until Batch.Next() = 0;
        if LastActivity = 0DT then
            exit(false);
        exit(CurrentDateTime() - LastActivity < OutcomeWait(Other));
    end;

    /// <summary>Counts the rows of every batch without a known outcome in the external table. It never sends a batch.</summary>
    /// <param name="RunId">The run.</param>
    internal procedure CheckOutcome(RunId: Guid)
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        BatchNo: Integer;
    begin
        WriteRun.Get(RunId);
        Batch.SetRange("Run ID", RunId);
        Batch.SetFilter(Status, '%1|%2', Batch.Status::Sent, Batch.Status::Unknown);
        foreach BatchNo in BatchNumbers(Batch) do begin
            Batch.Get(RunId, BatchNo);
            CheckBatch(WriteRun, Batch);
        end;
    end;

    /// <summary>
    /// Checks the outcome first and then sends the batches that are pending or proven not written. It sends nothing while a
    /// batch without a known outcome may still arrive, and stops at the first batch that is not confirmed.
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
        CheckOutcome(RunId);
        if MayStillArrive(RunId) or (RowsToSend(RunId) = 0) then
            exit;
        AssertNotBlocked(RunId);
        Ledger.Claim(RunId);
        SendOpenBatches(RunId);
        Ledger.Refresh(RunId);
        Commit();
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

    /// <summary>The number of rows in batches that Resume may send as they stand now.</summary>
    /// <param name="RunId">The run.</param>
    /// <returns>0 when nothing is left to send.</returns>
    internal procedure RowsToSend(RunId: Guid): Integer
    var
        Batch: Record "ODBC Write Batch ori";
    begin
        FilterOpen(Batch, RunId);
        Batch.CalcSums("Row Count");
        exit(Batch."Row Count");
    end;

    /// <summary>Whether a batch without a known outcome is still inside the outcome wait.</summary>
    /// <param name="RunId">The run.</param>
    /// <returns>True when Resume sends nothing.</returns>
    internal procedure MayStillArrive(RunId: Guid): Boolean
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
    begin
        WriteRun.Get(RunId);
        Batch.SetRange("Run ID", RunId);
        Batch.SetFilter(Status, '%1|%2', Batch.Status::Sent, Batch.Status::Unknown);
        if Batch.FindSet() then
            repeat
                if not IsWaitOver(WriteRun, Batch) then
                    exit(true);
            until Batch.Next() = 0;
        exit(false);
    end;

    local procedure SendOpenBatches(RunId: Guid)
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        BatchNo: Integer;
    begin
        WriteRun.Get(RunId);
        FilterOpen(Batch, RunId);
        foreach BatchNo in BatchNumbers(Batch) do begin
            Batch.Get(RunId, BatchNo);
            SendBatch(WriteRun, Batch);
            if Batch.Status <> Batch.Status::Confirmed then
                exit;
        end;
    end;

    local procedure SendBatch(WriteRun: Record "ODBC Write Run ori"; var Batch: Record "ODBC Write Batch ori")
    var
        WriteSend: Codeunit "ODBC Write Send ori";
        FailureStage: Codeunit "ODBC Failure Stage ori";
        Reason: Text;
        IsSent: Boolean;
    begin
        // Codeunit.Run needs a closed transaction, and what it stores as Sent must not depend on this session.
        Commit();
        IsSent := WriteSend.Run(Batch);
        Reason := GetLastErrorText();
        if not IsSent and not WriteSend.IsCommitted() then begin
            Ledger.NoteNotSent(Batch, Reason);
            Ledger.Refresh(Batch."Run ID");
            Commit();
            Error(Reason);
        end;
        Batch.Get(Batch."Run ID", Batch."Batch No.");
        if IsSent then begin
            // An answer with another count proves nothing, but the table can be read at once.
            if Batch.Status = Batch.Status::Unknown then
                CheckBatch(WriteRun, Batch);
            exit;
        end;
        Batch."Failure Stage" := CopyStr(FailureStage.Stage(), 1, MaxStrLen(Batch."Failure Stage"));
        Batch."Failure HTTP Status" := FailureStage.HttpStatus();
        // No failure proves that the request was not sent, not even relaySend. Only the external table can show that.
        Ledger.Settle(Batch, Batch.Status::Unknown);
        Commit();
    end;

    local procedure CheckBatch(WriteRun: Record "ODBC Write Run ori"; var Batch: Record "ODBC Write Batch ori")
    var
        RowCount: Integer;
        WaitOver: Boolean;
    begin
        // Decided before the count: rows that arrive after it must not be taken for rows that never came.
        WaitOver := IsWaitOver(WriteRun, Batch);
        Commit();
        case true of
            not CountRows(WriteRun, Batch, RowCount):
                Ledger.Settle(Batch, Batch.Status::Unknown);
            RowCount = Batch."Row Count":
                Ledger.Settle(Batch, Batch.Status::Confirmed);
            RowCount <> 0:
                Ledger.Settle(Batch, Batch.Status::Conflict);
            WaitOver:
                Ledger.Settle(Batch, Batch.Status::"Not Written");
            else
                Ledger.Settle(Batch, Batch.Status::Unknown);
        end;
        Commit();
    end;

    local procedure CountRows(WriteRun: Record "ODBC Write Run ori"; Batch: Record "ODBC Write Batch ori"; var RowCount: Integer): Boolean
    var
        Source: Record "ODBC Source ori";
    begin
        // A count in another database would prove nothing about this one.
        if not Source.Get(WriteRun."ODBC Source Code") then
            exit(false);
        if (Source."Database Alias" <> WriteRun."Database Alias") or (Source."Relay Connection Code" <> WriteRun."Relay Connection Code") or (Source.Transport <> WriteRun.Transport) then
            exit(false);
        if not TryCountRows(WriteRun, Batch, RowCount) then
            exit(false);
        exit(RowCount >= 0);
    end;

    [TryFunction]
    local procedure TryCountRows(WriteRun: Record "ODBC Write Run ori"; Batch: Record "ODBC Write Batch ori"; var RowCount: Integer)
    var
        Statement: Codeunit "ODBC Write Statement ori";
        Client: Codeunit "ODBC Client ori";
        Reader: Codeunit "ODBC Reader ori";
        Parameters: JsonArray;
    begin
        Parameters.Add(Format(WriteRun."Run ID", 0, 9));
        Parameters.Add(Batch."Batch No.");
        Client.Query(WriteRun."ODBC Source Code", Statement.GetCountSql(WriteRun), Parameters, Reader);
        // Without a row the read below raises an error, so an empty answer is never a count of 0.
        Reader.Read();
        RowCount := Reader.GetInteger('row_count');
    end;

    local procedure IsWaitOver(WriteRun: Record "ODBC Write Run ori"; Batch: Record "ODBC Write Batch ori"): Boolean
    begin
        exit(CurrentDateTime() - Batch."Sent At" >= OutcomeWait(WriteRun));
    end;

    /// <summary>The outcome wait of the source that the run was sent to.</summary>
    /// <param name="WriteRun">The run.</param>
    /// <returns>The wait.</returns>
    internal procedure OutcomeWait(WriteRun: Record "ODBC Write Run ori"): Duration
    var
        Source: Record "ODBC Source ori";
        Wait: Duration;
    begin
        if not Source.Get(WriteRun."ODBC Source Code") then
            Source.Init();
        Wait := Source.GetOutcomeWait();
        exit(Wait * 60000);
    end;

    local procedure FilterOpen(var Batch: Record "ODBC Write Batch ori"; RunId: Guid)
    begin
        Batch.SetRange("Run ID", RunId);
        Batch.SetFilter(Status, '%1|%2', Batch.Status::Pending, Batch.Status::"Not Written");
    end;

    // The states change while the batches are worked on, so the numbers are read first.
    local procedure BatchNumbers(var Batch: Record "ODBC Write Batch ori") Numbers: List of [Integer]
    begin
        if Batch.FindSet() then
            repeat
                Numbers.Add(Batch."Batch No.");
            until Batch.Next() = 0;
        Batch.Reset();
    end;
}
