namespace Origo.Bifrost.ODBC;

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
        RelaySendTok: Label 'relaySend', Locked = true;
        StartedErr: Label 'The run has already been started. Use Resume.', Comment = 'is-IS=Keyrslan hefur þegar verið ræst. Notaðu Halda áfram.';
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
        if WriteRun."Batch Count" = 0 then
            WriteRun.Status := WriteRun.Status::Completed
        else
            WriteRun.Status := WriteRun.Status::Running;
        WriteRun.Modify(true);
        SendOpenBatches(RunId);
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
        CheckOutcome(RunId);
        if not MayStillArrive(RunId) then
            SendOpenBatches(RunId);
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
        if IsNeverSent(WriteRun, Batch) then
            Ledger.Settle(Batch, Batch.Status::"Not Written")
        else
            Ledger.Settle(Batch, Batch.Status::Unknown);
        Commit();
    end;

    // HttpClient.Send also returns false when the time runs out, and the transport then reports relaySend as well. The
    // agent may have the request by then, so relaySend only counts as not sent when the call failed before that.
    local procedure IsNeverSent(WriteRun: Record "ODBC Write Run ori"; Batch: Record "ODBC Write Batch ori"): Boolean
    var
        Source: Record "ODBC Source ori";
        Elapsed: Duration;
        SafeTime: Duration;
    begin
        if Batch."Failure Stage" <> RelaySendTok then
            exit(false);
        if not Source.Get(WriteRun."ODBC Source Code") then
            exit(false);
        Elapsed := CurrentDateTime() - Batch."Sent At";
        SafeTime := (Source."Timeout (s)" - 1) * 1000;
        exit(Elapsed < SafeTime);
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
    var
        Source: Record "ODBC Source ori";
        Elapsed: Duration;
        Wait: Duration;
    begin
        if not Source.Get(WriteRun."ODBC Source Code") then
            Source.Init();
        Elapsed := CurrentDateTime() - Batch."Sent At";
        Wait := Source.GetOutcomeWait();
        Wait := Wait * 60000;
        exit(Elapsed >= Wait);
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
