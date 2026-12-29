namespace Origo.Bifrost.ODBC;

/// <summary>
/// The records of write runs: creates them, claims a batch before it is sent, and stores what is known afterwards.
/// Every change locks the run first, so two sessions never send the same batch at the same time.
/// </summary>
codeunit 73741278 "ODBC Write Ledger ori"
{
    Access = Internal;
    InherentPermissions = X;

    var
        NotOpenErr: Label 'Batch %1 is not waiting to be sent.', Comment = '%1 = batch number; is-IS=Bunki %1 bíður ekki sendingar.';

    /// <summary>Stores a new run with its batches and the SystemId of every record. Refuses the whole run when one record cannot be sent.</summary>
    /// <param name="MappingCode">A released mapping.</param>
    /// <param name="CallerFilter">The filter that the caller chose the records with.</param>
    /// <param name="SystemIds">All records of the run, in the order they are sent.</param>
    /// <returns>The run ID.</returns>
    internal procedure CreateRun(MappingCode: Code[20]; CallerFilter: Text[2048]; SystemIds: List of [Guid]): Guid
    var
        Mapping: Record "ODBC Write Mapping ori";
        Source: Record "ODBC Source ori";
        WriteRun: Record "ODBC Write Run ori";
        Batches: Codeunit "ODBC Write Batches ori";
        BatchNo: Integer;
    begin
        WriteRun."Run ID" := CreateGuid();
        Batches.Build(MappingCode, SystemIds);
        Mapping.Get(MappingCode);
        Source.Get(Mapping."ODBC Source Code");
        SetRunFields(WriteRun, Mapping, Source, CallerFilter, SystemIds.Count());
        WriteRun."Batch Count" := Batches.Count();
        WriteRun.Insert(true);
        for BatchNo := 1 to Batches.Count() do
            InsertBatch(WriteRun."Run ID", BatchNo, Batches);
        exit(WriteRun."Run ID");
    end;

    /// <summary>Makes the batches of a stored preview. The batch 0 rows stay as the frozen set.</summary>
    /// <param name="RunId">The preview.</param>
    /// <param name="SystemIds">The records of the run, in the order they are sent.</param>
    internal procedure AddBatches(RunId: Guid; SystemIds: List of [Guid])
    var
        WriteRun: Record "ODBC Write Run ori";
        Batches: Codeunit "ODBC Write Batches ori";
        BatchNo: Integer;
    begin
        WriteRun.ReadIsolation := IsolationLevel::UpdLock;
        WriteRun.Get(RunId);
        Batches.Build(WriteRun."Mapping Code", SystemIds);
        WriteRun."Batch Count" := Batches.Count();
        WriteRun."Expected Count" := SystemIds.Count();
        WriteRun.Modify(true);
        for BatchNo := 1 to Batches.Count() do
            InsertBatch(RunId, BatchNo, Batches);
    end;

    /// <summary>Stores that the run is being started or resumed now, so that another run on the same target waits.</summary>
    /// <param name="RunId">The run.</param>
    /// <returns>Started At as stored. It differs for every claim of a run, so it shows whether another session has continued the run.</returns>
    internal procedure Claim(RunId: Guid): DateTime
    var
        WriteRun: Record "ODBC Write Run ori";
        ClaimedAt: DateTime;
    begin
        WriteRun.ReadIsolation := IsolationLevel::UpdLock;
        WriteRun.Get(RunId);
        if WriteRun."Batch Count" = 0 then
            WriteRun.Status := WriteRun.Status::Completed
        else
            WriteRun.Status := WriteRun.Status::Running;
        // Whole seconds are stored exactly. A time with milliseconds can be rounded when it is stored.
        ClaimedAt := RoundDateTime(CurrentDateTime(), 1000, '<');
        if ClaimedAt <= WriteRun."Started At" then
            ClaimedAt := WriteRun."Started At" + 1000;
        WriteRun."Started At" := ClaimedAt;
        WriteRun.Modify(true);
        exit(ClaimedAt);
    end;

    /// <summary>
    /// Stores a preview: one run row with status Previewed and the IDs of the records, in batch 0, which means selected
    /// and not yet in a batch. No batch row exists until a run makes them.
    /// </summary>
    /// <param name="PreviewId">The ID of the preview, which is also the run ID.</param>
    /// <param name="Mapping">The released mapping.</param>
    /// <param name="Source">Its write source.</param>
    /// <param name="CallerFilter">The filter that the caller chose the records with.</param>
    /// <param name="SystemIds">The records a run would send.</param>
    internal procedure CreatePreview(PreviewId: Guid; Mapping: Record "ODBC Write Mapping ori"; Source: Record "ODBC Source ori"; CallerFilter: Text[2048]; SystemIds: List of [Guid])
    var
        WriteRun: Record "ODBC Write Run ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
        Index: Integer;
    begin
        WriteRun."Run ID" := PreviewId;
        SetRunFields(WriteRun, Mapping, Source, CallerFilter, SystemIds.Count());
        WriteRun.Insert(true);
        for Index := 1 to SystemIds.Count() do begin
            BatchRecord."Run ID" := PreviewId;
            // Assigned directly: the table relation points to a batch row that a run makes later.
            BatchRecord."Batch No." := 0;
            BatchRecord."Line No." := Index;
            BatchRecord."Record SystemId" := SystemIds.Get(Index);
            BatchRecord.Insert(true);
        end;
    end;

    local procedure SetRunFields(var WriteRun: Record "ODBC Write Run ori"; Mapping: Record "ODBC Write Mapping ori"; Source: Record "ODBC Source ori"; CallerFilter: Text[2048]; ExpectedCount: Integer)
    begin
        WriteRun."Mapping Code" := Mapping.Code;
        WriteRun."Mapping Version" := Mapping.Version;
        WriteRun."User ID" := CopyStr(UserId(), 1, MaxStrLen(WriteRun."User ID"));
        WriteRun."Caller Filter" := CallerFilter;
        WriteRun."Previewed At" := CurrentDateTime();
        WriteRun."Expected Count" := ExpectedCount;
        WriteRun."ODBC Source Code" := Source.Code;
        WriteRun."Database Alias" := Source."Database Alias";
        WriteRun."Relay Connection Code" := Source."Relay Connection Code";
        WriteRun.Transport := Source.Transport;
        WriteRun."External Schema" := Mapping."External Schema";
        WriteRun."External Table" := Mapping."External Table";
    end;

    local procedure InsertBatch(RunId: Guid; BatchNo: Integer; var Batches: Codeunit "ODBC Write Batches ori")
    var
        Batch: Record "ODBC Write Batch ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
        SystemIds: List of [Guid];
        Parameters: JsonArray;
        SqlText: Text;
        Index: Integer;
    begin
        Batches.GetBatch(BatchNo, SystemIds, SqlText, Parameters);
        Batch."Run ID" := RunId;
        Batch."Batch No." := BatchNo;
        Batch."Row Count" := SystemIds.Count();
        Batch.Insert(true);
        for Index := 1 to SystemIds.Count() do begin
            BatchRecord."Run ID" := RunId;
            BatchRecord."Batch No." := BatchNo;
            BatchRecord."Line No." := Index;
            BatchRecord."Record SystemId" := SystemIds.Get(Index);
            BatchRecord.Insert(true);
        end;
    end;

    /// <summary>The records of a batch, in the order they were stored.</summary>
    /// <param name="Batch">The batch.</param>
    /// <returns>One SystemId per row.</returns>
    internal procedure GetSystemIds(Batch: Record "ODBC Write Batch ori") SystemIds: List of [Guid]
    var
        BatchRecord: Record "ODBC Write Batch Record ori";
    begin
        BatchRecord.SetRange("Run ID", Batch."Run ID");
        BatchRecord.SetRange("Batch No.", Batch."Batch No.");
        if BatchRecord.FindSet() then
            repeat
                SystemIds.Add(BatchRecord."Record SystemId");
            until BatchRecord.Next() = 0;
    end;

    /// <summary>
    /// Claims a batch for its one attempt. The caller commits before the call leaves Business Central. The run is read
    /// under its lock, so a session that got a late answer never sends beside the session that took over.
    /// </summary>
    /// <param name="Batch">The batch, returned as stored.</param>
    /// <param name="ContentHash">The hash of what is sent.</param>
    /// <param name="ClaimedAt">What Claim returned for this session.</param>
    /// <param name="SendBefore">The time after which another run may use the same external table.</param>
    /// <returns>False when this session may not send: another session has continued the run, or SendBefore has passed.</returns>
    internal procedure MarkSent(var Batch: Record "ODBC Write Batch ori"; ContentHash: Text; ClaimedAt: DateTime; SendBefore: DateTime): Boolean
    var
        WriteRun: Record "ODBC Write Run ori";
    begin
        if not GetLocked(WriteRun, Batch) then
            exit(false);
        if (WriteRun."Started At" <> ClaimedAt) or (CurrentDateTime() >= SendBefore) then
            exit(false);
        if Batch.Status <> Batch.Status::Pending then
            Error(NotOpenErr, Batch."Batch No.");
        Batch.Status := Batch.Status::Sent;
        Batch.Attempts += 1;
        Batch."Sent At" := CurrentDateTime();
        Batch."Settled At" := 0DT;
        Batch."Affected Rows" := 0;
        Batch."Failure Stage" := '';
        Batch."Failure HTTP Status" := 0;
        Batch."Stop Reason" := '';
        Batch."Content Hash" := CopyStr(ContentHash, 1, MaxStrLen(Batch."Content Hash"));
        Batch.Modify(true);
        UpdateRun(Batch."Run ID");
        exit(true);
    end;

    /// <summary>
    /// Stores the answer to a sent batch. A late answer still settles its own attempt, so Unknown can become Confirmed.
    /// Nothing happens when the batch is already confirmed or the run has been deleted.
    /// </summary>
    /// <param name="Batch">The batch as the caller read it, with the affected rows and the failure it wants to keep. Returned as stored.</param>
    /// <param name="NewStatus">Confirmed or Unknown.</param>
    internal procedure Settle(var Batch: Record "ODBC Write Batch ori"; NewStatus: Enum "ODBC Write Batch Status ori")
    var
        WriteRun: Record "ODBC Write Run ori";
        Known: Record "ODBC Write Batch ori";
    begin
        Known := Batch;
        if not GetLocked(WriteRun, Batch) then
            exit;
        if not (Batch.Status in [Batch.Status::Sent, Batch.Status::Unknown]) then
            exit;
        Batch.Status := NewStatus;
        Batch."Affected Rows" := Known."Affected Rows";
        Batch."Failure Stage" := Known."Failure Stage";
        Batch."Failure HTTP Status" := Known."Failure HTTP Status";
        if NewStatus = NewStatus::Confirmed then
            Batch."Settled At" := CurrentDateTime();
        Batch.Modify(true);
        UpdateRun(Batch."Run ID");
    end;

    /// <summary>Stores why a batch could not be made ready. Nothing was sent, so it stays Pending.</summary>
    /// <param name="Batch">The batch.</param>
    /// <param name="Reason">The reason, without field values.</param>
    internal procedure NoteNotSent(var Batch: Record "ODBC Write Batch ori"; Reason: Text)
    var
        WriteRun: Record "ODBC Write Run ori";
    begin
        if not GetLocked(WriteRun, Batch) then
            exit;
        if Batch.Status <> Batch.Status::Pending then
            exit;
        Batch."Stop Reason" := CopyStr(Reason, 1, MaxStrLen(Batch."Stop Reason"));
        Batch.Modify(true);
    end;

    /// <summary>Stores every batch that is still Sent after its wait as Unknown.</summary>
    /// <param name="RunId">The run.</param>
    internal procedure StoreAbandoned(RunId: Guid)
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        Abandoned: Record "ODBC Write Batch ori";
        IsChanged: Boolean;
    begin
        WriteRun.ReadIsolation := IsolationLevel::UpdLock;
        WriteRun.Get(RunId);
        Batch.SetRange("Run ID", RunId);
        Batch.SetRange(Status, Batch.Status::Sent);
        if Batch.FindSet() then
            repeat
                if IsWaitOver(WriteRun, Batch) then begin
                    Abandoned := Batch;
                    Abandoned.Status := Abandoned.Status::Unknown;
                    Abandoned.Modify(true);
                    IsChanged := true;
                end;
            until Batch.Next() = 0;
        if IsChanged then
            UpdateRun(RunId);
    end;

    /// <summary>
    /// The one deadline of a batch: from then on it is taken that the attempt has ended, which is an assumption and not a
    /// proof. The wait is never shorter than the timeout of the source plus one minute, so a call that Business Central
    /// itself still waits for is not taken as ended. Every rule about waiting uses this procedure.
    /// </summary>
    /// <param name="WriteRun">The run, which names the source.</param>
    /// <param name="SentAt">When the batch was sent, or when the run was started.</param>
    /// <returns>The time. 0DT when SentAt is empty.</returns>
    [InherentPermissions(PermissionObjectType::TableData, Database::"ODBC Source ori", 'R', InherentPermissionsScope::Both)]
    internal procedure Deadline(WriteRun: Record "ODBC Write Run ori"; SentAt: DateTime): DateTime
    var
        Source: Record "ODBC Source ori";
        Wait: Duration;
        CallTime: Duration;
    begin
        if SentAt = 0DT then
            exit(0DT);
        // A source that is gone leaves the default values.
        if not Source.Get(WriteRun."ODBC Source Code") then
            Source.Init();
        Wait := Source.GetOutcomeWait();
        Wait := Wait * 60000;
        CallTime := Source."Timeout (s)";
        CallTime := CallTime * 1000 + 60000;
        if CallTime > Wait then
            Wait := CallTime;
        exit(SentAt + Wait);
    end;

    /// <summary>Whether the deadline of a batch has passed.</summary>
    /// <param name="WriteRun">The run.</param>
    /// <param name="Batch">A batch that is Sent or Unknown.</param>
    /// <returns>True when the batch no longer blocks anything.</returns>
    internal procedure IsWaitOver(WriteRun: Record "ODBC Write Run ori"; Batch: Record "ODBC Write Batch ori"): Boolean
    begin
        exit(CurrentDateTime() >= Deadline(WriteRun, Batch."Sent At"));
    end;

    /// <summary>Until when a run must wait for its own batches that are Sent or Unknown.</summary>
    /// <param name="WriteRun">The run.</param>
    /// <returns>The latest deadline. 0DT when none is ahead.</returns>
    internal procedure WaitUntil(WriteRun: Record "ODBC Write Run ori") Result: DateTime
    var
        Batch: Record "ODBC Write Batch ori";
    begin
        Result := 0DT;
        Batch.SetRange("Run ID", WriteRun."Run ID");
        Batch.SetFilter(Status, '%1|%2', Batch.Status::Sent, Batch.Status::Unknown);
        if Batch.FindSet() then
            repeat
                if not IsWaitOver(WriteRun, Batch) then
                    if Deadline(WriteRun, Batch."Sent At") > Result then
                        Result := Deadline(WriteRun, Batch."Sent At");
            until Batch.Next() = 0;
    end;

    // The run first, then the batch. False when the run has been deleted.
    local procedure GetLocked(var WriteRun: Record "ODBC Write Run ori"; var Batch: Record "ODBC Write Batch ori"): Boolean
    begin
        WriteRun.ReadIsolation := IsolationLevel::UpdLock;
        if not WriteRun.Get(Batch."Run ID") then
            exit(false);
        Batch.ReadIsolation := IsolationLevel::UpdLock;
        exit(Batch.Get(Batch."Run ID", Batch."Batch No."));
    end;

    // The run is already locked by the caller.
    local procedure UpdateRun(RunId: Guid)
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        IsUnknown: Boolean;
        IsOpen: Boolean;
    begin
        WriteRun.Get(RunId);
        WriteRun."Confirmed Rows" := 0;
        Batch.SetRange("Run ID", RunId);
        if Batch.FindSet() then
            repeat
                case Batch.Status of
                    Batch.Status::Confirmed:
                        WriteRun."Confirmed Rows" += Batch."Row Count";
                    Batch.Status::Unknown:
                        IsUnknown := true;
                    else
                        IsOpen := true;
                end;
            until Batch.Next() = 0;
        case true of
            IsOpen:
                WriteRun.Status := WriteRun.Status::Running;
            IsUnknown:
                WriteRun.Status := WriteRun.Status::Unknown;
            else
                WriteRun.Status := WriteRun.Status::Completed;
        end;
        WriteRun.Modify(true);
    end;
}
