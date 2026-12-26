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
        Batches.Build(MappingCode, WriteRun."Run ID", SystemIds);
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
        Batches.Build(WriteRun."Mapping Code", RunId, SystemIds);
        WriteRun."Batch Count" := Batches.Count();
        WriteRun."Expected Count" := SystemIds.Count();
        WriteRun.Modify(true);
        for BatchNo := 1 to Batches.Count() do
            InsertBatch(RunId, BatchNo, Batches);
    end;

    /// <summary>Stores that the run is being started or resumed now, so that another run on the same target waits.</summary>
    /// <param name="RunId">The run.</param>
    internal procedure Claim(RunId: Guid)
    var
        WriteRun: Record "ODBC Write Run ori";
    begin
        WriteRun.ReadIsolation := IsolationLevel::UpdLock;
        WriteRun.Get(RunId);
        if WriteRun."Batch Count" = 0 then
            WriteRun.Status := WriteRun.Status::Completed
        else
            WriteRun.Status := WriteRun.Status::Running;
        WriteRun."Started At" := CurrentDateTime();
        WriteRun.Modify(true);
    end;

    /// <summary>Sets the status of the run from its batches again.</summary>
    /// <param name="RunId">The run.</param>
    internal procedure Refresh(RunId: Guid)
    var
        WriteRun: Record "ODBC Write Run ori";
    begin
        WriteRun.ReadIsolation := IsolationLevel::UpdLock;
        WriteRun.Get(RunId);
        if WriteRun."Batch Count" > 0 then
            UpdateRun(RunId);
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
        WriteRun."Run ID Column" := Mapping."Run ID Column";
        WriteRun."Batch No. Column" := Mapping."Batch No. Column";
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

    /// <summary>Claims a batch for one attempt. The caller commits before the call leaves Business Central.</summary>
    /// <param name="Batch">The batch, returned as stored.</param>
    /// <param name="ContentHash">The hash of what is sent.</param>
    internal procedure MarkSent(var Batch: Record "ODBC Write Batch ori"; ContentHash: Text)
    begin
        GetLocked(Batch);
        if not (Batch.Status in [Batch.Status::Pending, Batch.Status::"Not Written"]) then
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
    end;

    /// <summary>Stores what is known about a sent batch. An attempt that another session has settled or sent again is left alone.</summary>
    /// <param name="Batch">The batch as the caller read it, with the affected rows and the failure it wants to keep. Returned as stored.</param>
    /// <param name="NewStatus">The state. Not written becomes Failed after the last attempt.</param>
    internal procedure Settle(var Batch: Record "ODBC Write Batch ori"; NewStatus: Enum "ODBC Write Batch Status ori")
    var
        Known: Record "ODBC Write Batch ori";
    begin
        Known := Batch;
        GetLocked(Batch);
        if (Batch.Attempts <> Known.Attempts) or not (Batch.Status in [Batch.Status::Sent, Batch.Status::Unknown]) then
            exit;
        if (NewStatus = NewStatus::"Not Written") and (Batch.Attempts >= MaxAttempts()) then
            NewStatus := NewStatus::Failed;
        Batch.Status := NewStatus;
        Batch."Affected Rows" := Known."Affected Rows";
        Batch."Failure Stage" := Known."Failure Stage";
        Batch."Failure HTTP Status" := Known."Failure HTTP Status";
        if NewStatus <> NewStatus::Unknown then
            Batch."Settled At" := CurrentDateTime();
        Batch.Modify(true);
        UpdateRun(Batch."Run ID");
    end;

    /// <summary>Stores why a batch could not be made ready. Nothing was sent, so its state stays as it is.</summary>
    /// <param name="Batch">The batch.</param>
    /// <param name="Reason">The reason, without field values.</param>
    internal procedure NoteNotSent(var Batch: Record "ODBC Write Batch ori"; Reason: Text)
    begin
        GetLocked(Batch);
        if not (Batch.Status in [Batch.Status::Pending, Batch.Status::"Not Written"]) then
            exit;
        Batch."Stop Reason" := CopyStr(Reason, 1, MaxStrLen(Batch."Stop Reason"));
        Batch.Modify(true);
    end;

    /// <summary>Attempts per batch.</summary>
    /// <returns>The number.</returns>
    internal procedure MaxAttempts(): Integer
    begin
        exit(3);
    end;

    local procedure GetLocked(var Batch: Record "ODBC Write Batch ori")
    var
        WriteRun: Record "ODBC Write Run ori";
    begin
        WriteRun.ReadIsolation := IsolationLevel::UpdLock;
        WriteRun.Get(Batch."Run ID");
        Batch.ReadIsolation := IsolationLevel::UpdLock;
        Batch.Get(Batch."Run ID", Batch."Batch No.");
    end;

    // The run is already locked by the caller.
    local procedure UpdateRun(RunId: Guid)
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        IsUnknown: Boolean;
        IsFailed: Boolean;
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
                    Batch.Status::Failed, Batch.Status::Conflict:
                        IsFailed := true;
                    else
                        IsOpen := true;
                end;
            until Batch.Next() = 0;
        case true of
            IsUnknown:
                WriteRun.Status := WriteRun.Status::Unknown;
            IsFailed:
                WriteRun.Status := WriteRun.Status::Failed;
            IsOpen:
                WriteRun.Status := WriteRun.Status::Running;
            else
                WriteRun.Status := WriteRun.Status::Completed;
        end;
        WriteRun.Modify(true);
    end;
}
