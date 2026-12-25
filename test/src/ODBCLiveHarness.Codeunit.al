namespace Origo.Bifrost.ODBC.Test;

using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.ODBC;

/// <summary>
/// Issue 141: prepares and runs the cases of the live test of #130 and writes one result per case. With the mock transport
/// every external answer is scripted, which proves the harness and not the design. Started from the page ODBC Live Harness.
/// Running the codeunit with a result record runs that case.
/// </summary>
codeunit 98191 "ODBC Live Harness ori"
{
    Access = Internal;
    TableNo = "ODBC Live Result ori";

    var
        Setup: Record "ODBC Live Setup ori";
        Mock: Codeunit "ODBC Mock Transport ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Ledger: Codeunit "ODBC Write Ledger ori";
        RunMgt: Codeunit "ODBC Write Run Mgt ori";
        PrefixTok: Label 'XW8', Locked = true;
        PrefixFilterTok: Label 'XW8*', Locked = true;
        WriteSourceTok: Label 'XW8W', Locked = true;
        OdbcSourceTok: Label 'XW8O', Locked = true;
        LostSourceTok: Label 'XW8L', Locked = true;
        ReadSourceTok: Label 'XW8R', Locked = true;
        OldSource1Tok: Label 'XW8P', Locked = true;
        OldSource2Tok: Label 'XW8Q', Locked = true;
        MappingATok: Label 'XW8A', Locked = true;
        MappingA2Tok: Label 'XW8A2', Locked = true;
        MappingBTok: Label 'XW8B', Locked = true;
        MappingOdbcTok: Label 'XW8O', Locked = true;
        MappingLostTok: Label 'XW8L', Locked = true;
        FakeKeyTok: Label '0123456789abcdef', Locked = true;
        NotApplicableTok: Label 'not applicable (mock)', Locked = true;
        RunColumnTok: Label 'BifrostRunId', Locked = true;
        BatchColumnTok: Label 'BifrostBatchNo', Locked = true;
        NotPreparedErr: Label 'Choose Prepare first.', Locked = true;
        NotStartedErr: Label 'Choose Start first.', Locked = true;
        LeftoverErr: Label 'Records with the prefix XW8 exist from an earlier run. Choose Clean up first. %1', Comment = '%1 = counts', Locked = true;
        InputErr: Label 'Fill in the field %1.', Comment = '%1 = field caption', Locked = true;
        PrefixInputErr: Label 'The relay connection code %1 must not start with XW8, which the harness removes.', Comment = '%1 = code', Locked = true;
        OldPrefixErr: Label 'The old source %1 must not start with XW8, which the harness removes.', Comment = '%1 = source code', Locked = true;
        OldMissingErr: Label 'The old source %1 does not exist.', Comment = '%1 = source code', Locked = true;
        OldSameErr: Label 'Old source 1 and old source 2 must be different sources.', Locked = true;
        AliasErr: Label 'The read alias must differ from both write aliases.', Locked = true;
        KeyErr: Label 'The source %1 has no agent encryption key. Set it on the source card.', Comment = '%1 = source code', Locked = true;
        WaitingTok: Label 'Wait until the outcome wait of the source has passed, then choose Continue.', Locked = true;
        StopAgentQst: Label 'The run and the counts before it are stored. Stop the agent now, then choose Yes to send. Has the agent stopped?', Locked = true;
        NotSentTok: Label 'Not sent. Choose Send case 2 again.', Locked = true;
        NoOutcomeTok: Label 'The outcome check gave no answer. Choose Continue again.', Locked = true;
        ResultsExistErr: Label 'Results of an earlier run exist. Export them and choose Clear results first.', Locked = true;

    trigger OnRun()
    begin
        GetSetup();
        if Rec.Outcome = Rec.Outcome::Waiting then
            ContinueCase(Rec)
        else
            case Rec."Case No." of
                1:
                    LostAnswerCase(Rec);
                2:
                    UnknownCase(Rec, MappingATok, 4, false);
                3:
                    SameBatchCase(Rec);
                4:
                    UnknownCase(Rec, MappingBTok, 10, true);
                5:
                    OldSourceCase(Rec);
                6:
                    ValuesCase(Rec, MappingOdbcTok, 13, 10);
                7:
                    ValuesCase(Rec, MappingA2Tok, 1, CustomerCount());
            end;
        Rec."Tested At" := CurrentDateTime();
        Rec.Modify();
    end;

    /// <summary>Creates the synthetic customers and sources, and for a mock run the relay connection and keys.</summary>
    procedure Prepare()
    var
        Relay: Record "ODBC Relay Connection ori";
        Value: Text;
    begin
        GetSetup();
        if HasTestRecords() then
            Error(LeftoverErr, CountText());
        AssertNoTestedResults();
        if not Setup."Live Run" then
            SetMockInputs();
        CheckInputs();
        if not Setup."Live Run" then begin
            Relay.Code := PrefixTok;
            Relay."Relay Namespace" := 'unit.invalid';
            Relay."Hybrid Connection Name" := 'mock';
            Relay."SAS Key Name" := 'mock';
            Relay.Insert(true);
            Value := 'fake-relay-key';
            SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Value);
        end;
        CreateCustomers();
        CreateSource(WriteSourceTok, Setup."Write Alias", true, false);
        CreateSource(OdbcSourceTok, Setup."ODBC Alias", true, false);
        CreateSource(LostSourceTok, Setup."Write Alias", true, true);
        CreateSource(ReadSourceTok, Setup."Read Alias", false, false);
        if not Setup."Live Run" then begin
            CreateSource(OldSource1Tok, Setup."Read Alias", false, false);
            CreateSource(OldSource2Tok, Setup."Read Alias", false, false);
            SetReadOnly(OldSource2Tok, false);
        end;
        ResetResults();
        Setup.Prepared := true;
        Setup.Released := false;
        Setup.Modify();
        Commit();
    end;

    /// <summary>
    /// Checks inputs, keys, aliases and connections, then enables writes and releases every mapping. No test data is sent.
    /// Both actions work only in the Web Client.
    /// </summary>
    procedure Start()
    begin
        GetSetup();
        if not Setup.Prepared then
            Error(NotPreparedErr);
        if Setup.Released then
            exit;
        CheckInputs();
        if not Setup."Live Run" then
            Mock.Reset();
        CheckKey(WriteSourceTok);
        CheckKey(OdbcSourceTok);
        CheckKey(LostSourceTok);
        CheckKey(ReadSourceTok);
        TestSource(WriteSourceTok);
        TestSource(OdbcSourceTok);
        TestSource(ReadSourceTok);
        // A Start that failed on a later mapping has already stored the earlier ones. No run exists before Released.
        DeleteMappings();
        EnableWrites(WriteSourceTok);
        EnableWrites(OdbcSourceTok);
        EnableWrites(LostSourceTok);
        ReleaseMapping(MappingATok, WriteSourceTok, Setup."Table A");
        ReleaseMapping(MappingA2Tok, WriteSourceTok, Setup."Table A2");
        ReleaseMapping(MappingBTok, WriteSourceTok, Setup."Table B");
        ReleaseMapping(MappingOdbcTok, OdbcSourceTok, Setup."Table A");
        ReleaseMapping(MappingLostTok, LostSourceTok, Setup."Table A");
        Setup.Released := true;
        Setup.Modify();
        Commit();
    end;

    /// <summary>Runs every case that needs no action outside Business Central. Case 2 has its own step.</summary>
    procedure RunAll()
    begin
        Start();
        RunCase(1);
        RunCase(3);
        RunCase(6);
        RunCase(7);
        RunCase(5);
        // Case 4 and then case 2 last: a batch without a known outcome blocks other runs on its table.
        RunCase(4);
    end;

    /// <summary>Runs one case and stores its result. An error fails the case and keeps the data for Clean up.</summary>
    /// <param name="CaseNo">1 to 7.</param>
    procedure RunCase(CaseNo: Integer)
    var
        Result: Record "ODBC Live Result ori";
    begin
        GetSetup();
        if not Setup.Released then
            Error(NotStartedErr);
        Result.Get(CaseNo);
        if Result.Outcome <> Result.Outcome::"Not run" then
            exit;
        Execute(Result);
        CleanupWhenDone();
    end;

    /// <summary>Settles the cases that wait for their outcome wait. In a mock run the send time is moved back.</summary>
    procedure ContinueWaiting()
    var
        Result: Record "ODBC Live Result ori";
        CaseNo: Integer;
    begin
        GetSetup();
        // Case 4 first, so that its batch does not stay open while case 2 sends.
        for CaseNo := 4 downto 2 do
            if Result.Get(CaseNo) then
                if Result.Outcome = Result.Outcome::Waiting then
                    Execute(Result);
        CleanupWhenDone();
    end;

    local procedure Execute(var Result: Record "ODBC Live Result ori")
    var
        CaseNo: Integer;
    begin
        CaseNo := Result."Case No.";
        Commit();
        if not Codeunit.Run(Codeunit::"ODBC Live Harness ori", Result) then begin
            Result.Get(CaseNo);
            // A waiting case whose batch is still without an outcome can be continued again.
            if not StillUnknown(Result) then
                Result.Outcome := Result.Outcome::Fail;
            Result.Note := CopyStr(GetLastErrorText(), 1, MaxStrLen(Result.Note));
            Result."Tested At" := CurrentDateTime();
            Result.Modify();
        end;
        Commit();
    end;

    local procedure StillUnknown(Result: Record "ODBC Live Result ori"): Boolean
    var
        Batch: Record "ODBC Write Batch ori";
    begin
        if Result.Outcome <> Result.Outcome::Waiting then
            exit(false);
        if not Batch.Get(Result."Run ID", 1) then
            exit(false);
        exit(Batch.Status = Batch.Status::Unknown);
    end;

    // A failed case keeps the test records, so that it can be looked at before Clean up.
    local procedure CleanupWhenDone()
    var
        Result: Record "ODBC Live Result ori";
    begin
        Result.SetFilter(Outcome, '%1|%2|%3', Result.Outcome::"Not run", Result.Outcome::Waiting, Result.Outcome::Fail);
        if Result.IsEmpty() then
            Cleanup();
    end;

    // Case 1: the answer is lost after the commit. The batch becomes Confirmed and is not sent again.
    local procedure LostAnswerCase(var Result: Record "ODBC Live Result ori")
    var
        Batch: Record "ODBC Write Batch ori";
        LostAnswer: Codeunit "ODBC Lost Answer ori";
        SystemIds: List of [Guid];
        RunId: Guid;
        First: Text;
        Rows: Integer;
        Equal: Boolean;
        Dropped: Boolean;
    begin
        RunId := SendRun(Result, MappingLostTok, 1, 3, SystemIds);
        Dropped := LostAnswer.WasDropped();
        Batch.Get(RunId, 1);
        First := StateName(Batch.Status);
        ScriptCount(SystemIds.Count());
        RunMgt.CheckOutcome(RunId);
        Batch.Get(RunId, 1);
        Result."Batch States" := CopyStr(First + ' -> ' + StateName(Batch.Status) + ', sends ' + Format(Batch.Attempts), 1, MaxStrLen(Result."Batch States"));
        Rows := CountAfter(Result, Setup."Table A", RunId, 3, 3);
        Equal := Compare(Result, Setup."Table A", RunId, SystemIds);
        SetOutcome(Result, Dropped and (First = StateName(Batch.Status::Unknown)) and (Batch.Status = Batch.Status::Confirmed) and (Batch.Attempts = 1) and (Rows = 3) and Equal);
        if not Dropped then
            Result.Note := 'Case 1 was not produced: the transport failed by itself, so no answer was thrown away.';
    end;

    // Cases 2 and 4: the send gets no usable answer. ContinueCase settles the batch after the outcome wait.
    local procedure UnknownCase(var Result: Record "ODBC Live Result ori"; MappingCode: Code[20]; FirstCustomer: Integer; Denied: Boolean)
    var
        Batch: Record "ODBC Write Batch ori";
        SystemIds: List of [Guid];
        RunId: Guid;
    begin
        // The run and the counts before it need the agent. A run that was not sent is used again.
        RunId := Result."Run ID";
        if IsNullGuid(RunId) then
            RunId := PrepareRun(Result, MappingCode, FirstCustomer, 3, SystemIds);
        // Case 2 only: the operator stops the agent now, after the counts and before the send.
        if Setup."Live Run" and not Denied then
            if not Confirm(StopAgentQst, false) then begin
                Result.Note := NotSentTok;
                exit;
            end;
        if not Setup."Live Run" then
            if Denied then
                Mock.FailRelay(true, 500)
            else
                Mock.FailRelay(false, 0);
        RunMgt.Start(RunId);
        Commit();
        Batch.Get(RunId, 1);
        Result."Batch States" := CopyStr(StateName(Batch.Status), 1, MaxStrLen(Result."Batch States"));
        if Batch.Status = Batch.Status::Unknown then begin
            Result.Outcome := Result.Outcome::Waiting;
            Result.Note := WaitingTok;
        end else begin
            Result.Outcome := Result.Outcome::Fail;
            Result.Note := 'The batch must be Unknown after the send.';
        end;
    end;

    local procedure ContinueCase(var Result: Record "ODBC Live Result ori")
    var
        Batch: Record "ODBC Write Batch ori";
        SystemIds: List of [Guid];
        Checked: Enum "ODBC Write Batch Status ori";
        TableName: Text;
        Rows: Integer;
        Equal: Boolean;
    begin
        if Result."Case No." = 4 then
            TableName := Setup."Table B"
        else
            TableName := Setup."Table A";
        Batch.Get(Result."Run ID", 1);
        SystemIds := Ledger.GetSystemIds(Batch);
        if not Setup."Live Run" then begin
            // The scripted failure of the send is over: the agent answers again.
            Mock.Reset();
            Backdate(Result."Run ID");
            ScriptCount(0);
            Mock.SetReplyFor('MERGE INTO', '{"affectedRows":3}');
        end;
        if RunMgt.MayStillArrive(Result."Run ID") then begin
            Result.Note := WaitingTok;
            exit;
        end;
        RunMgt.CheckOutcome(Result."Run ID");
        Batch.Get(Result."Run ID", 1);
        Checked := Batch.Status;
        if Checked = Checked::Unknown then begin
            Result.Note := NoOutcomeTok;
            exit;
        end;
        Result."Batch States" := CopyStr(Result."Batch States" + ' -> ' + StateName(Checked), 1, MaxStrLen(Result."Batch States"));
        if Result."Case No." = 4 then begin
            Rows := CountAfter(Result, TableName, Result."Run ID", 0, 0);
            Result.Comparison := 'no rows to compare';
            SetOutcome(Result, (Checked = Checked::"Not Written") and (Rows = 0));
            if Result.Outcome = Result.Outcome::Pass then
                Result.Note := 'The write login is refused: never Confirmed.'
            else
                Result.Note := '';
            exit;
        end;
        // Case 2: the agent is running again, and Resume sends the batch once.
        RunMgt.Resume(Result."Run ID");
        Batch.Get(Result."Run ID", 1);
        Result."Batch States" := CopyStr(Result."Batch States" + ' -> ' + StateName(Batch.Status) + ', sends ' + Format(Batch.Attempts), 1, MaxStrLen(Result."Batch States"));
        if not Setup."Live Run" then
            ScriptCount(3);
        Rows := CountAfter(Result, TableName, Result."Run ID", 3, 6);
        Equal := Compare(Result, TableName, Result."Run ID", SystemIds);
        SetOutcome(Result, (Checked = Checked::"Not Written") and (Batch.Status = Batch.Status::Confirmed) and (Rows = 3) and Equal);
        Result.Note := '';
    end;

    // Case 3: the same Confirmed batch is sent twice on purpose.
    local procedure SameBatchCase(var Result: Record "ODBC Live Result ori")
    var
        Batch: Record "ODBC Write Batch ori";
        WriteSend: Codeunit "ODBC Write Send ori";
        SystemIds: List of [Guid];
        RunId: Guid;
        Hash: Text;
        FirstTotal: Text;
        Rows: Integer;
        FirstRows: Integer;
        Equal: Boolean;
    begin
        RunId := SendRun(Result, MappingATok, 7, 3, SystemIds);
        FirstRows := CountAfter(Result, Setup."Table A", RunId, 3, 3);
        FirstTotal := Result."External Total After";
        Batch.Get(RunId, 1);
        Hash := Batch."Content Hash";
        // The send codeunit refuses a Confirmed batch, so the harness resets the state of its own batch.
        Batch.Status := Batch.Status::"Not Written";
        Batch.Modify(true);
        Commit();
        WriteSend.Run(Batch);
        Commit();
        Batch.Get(RunId, 1);
        Rows := CountAfter(Result, Setup."Table A", RunId, 3, 3);
        Equal := Compare(Result, Setup."Table A", RunId, SystemIds);
        Result."Batch States" := CopyStr('Confirmed -> Not Written (reset by the harness) -> ' + StateName(Batch.Status) + ', sends ' + Format(Batch.Attempts), 1, MaxStrLen(Result."Batch States"));
        SetOutcome(Result, (Batch.Status = Batch.Status::Confirmed) and (Batch.Attempts = 2) and (Batch."Content Hash" = Hash) and (FirstRows = Rows) and (FirstTotal = Result."External Total After") and Equal);
        Result.Note := 'The state was reset by the harness. Same run ID, batch number, records, mapping version and content hash.';
    end;

    // Checks a and b: every value type through the second alias, and 1,000 rows.
    local procedure ValuesCase(var Result: Record "ODBC Live Result ori"; MappingCode: Code[20]; FirstCustomer: Integer; RowCount: Integer)
    var
        Batch: Record "ODBC Write Batch ori";
        WriteRun: Record "ODBC Write Run ori";
        SystemIds: List of [Guid];
        TableName: Text;
        RunId: Guid;
        StartedAt: DateTime;
        Rows: Integer;
        Equal: Boolean;
    begin
        if MappingCode = MappingA2Tok then
            TableName := Setup."Table A2"
        else
            TableName := Setup."Table A";
        RunId := PrepareRun(Result, MappingCode, FirstCustomer, RowCount, SystemIds);
        ScriptWrite(BatchRows(RunId));
        StartedAt := CurrentDateTime();
        RunMgt.Start(RunId);
        Commit();
        if Setup."Live Run" then
            Result.Duration := CopyStr(Format(CurrentDateTime() - StartedAt), 1, MaxStrLen(Result.Duration))
        else
            Result.Duration := NotApplicableTok;
        WriteRun.Get(RunId);
        Batch.SetRange("Run ID", RunId);
        Result."Batch States" := CopyStr(WriteRun.Status.Names().Get(WriteRun.Status.Ordinals().IndexOf(WriteRun.Status.AsInteger())) + ', batches ' + Format(Batch.Count()), 1, MaxStrLen(Result."Batch States"));
        Rows := CountAfter(Result, TableName, RunId, RowCount, RowCount);
        Equal := Compare(Result, TableName, RunId, SystemIds);
        SetOutcome(Result, (WriteRun.Status = WriteRun.Status::Completed) and (Rows = RowCount) and Equal);
    end;

    // Case 5: a source from 28.0.0 cannot be used for writing. A mock run proves the refusals, not the upgrade.
    local procedure OldSourceCase(var Result: Record "ODBC Live Result ori")
    var
        Request: JsonObject;
        Text: Text;
        Passed: Boolean;
    begin
        Mock.Reset();
        Passed := true;
        if Setup."Live Run" then begin
            Setup.TestField("Old Source 1");
            Setup.TestField("Old Source 2");
            RefuseOldSource(Setup."Old Source 1", CopyStr(PrefixTok + 'P', 1, 20), Passed, Text);
            RefuseOldSource(Setup."Old Source 2", CopyStr(PrefixTok + 'Q', 1, 20), Passed, Text);
            Result.Note := CopyStr('Sources made on 28.0.0. ' + Text, 1, MaxStrLen(Result.Note));
        end else begin
            RefuseOldSource(OldSource1Tok, OldSource1Tok, Passed, Text);
            RefuseOldSource(OldSource2Tok, OldSource2Tok, Passed, Text);
            Passed := Passed and (Mock.GetRequest(Request) = 0);
            Result.Note := CopyStr('New Read sources: proves the refusals, not the upgrade. ' + Text, 1, MaxStrLen(Result.Note));
        end;
        // Run needs the ID of a preview, and the refused Preview gives none.
        Result.Note := CopyStr(Result.Note + 'Run was called with an unknown preview ID, because Preview is refused.', 1, MaxStrLen(Result.Note));
        Result."Alias Name" := '';
        Result."Batch States" := 'no run';
        Result.Comparison := 'nothing sent';
        SetOutcome(Result, Passed);
    end;

    local procedure RefuseOldSource(SourceCode: Code[20]; MappingCode: Code[20]; var Passed: Boolean; var Summary: Text)
    var
        Source: Record "ODBC Source ori";
        Mapping: Record "ODBC Write Mapping ori";
        WriteRun: Record "ODBC Write Run ori";
        TempArgument: Record "Message Argument ori" temporary;
        Exec: Codeunit "ODBC Write Exec Probe ori";
        Preview: Codeunit "ODBC Write Preview ori";
        Refused: Boolean;
    begin
        Source.Get(SourceCode);
        Refused := (Source.Purpose = Source.Purpose::Read) and not Source."Writes Enabled";
        Refused := Refused and not TryEnableWrites(Source);
        Source.Get(SourceCode);
        Refused := Refused and not TryChangePurpose(Source);
        CreateMapping(MappingCode, SourceCode, Setup."Table A");
        Commit();
        Refused := Refused and not TryRelease(MappingCode);
        Mapping.Get(MappingCode);
        Refused := Refused and (Mapping.Status <> Mapping.Status::Released);
        Exec.Prepare(TempArgument, '{"mapping":"' + MappingCode + '"}');
        Preview.Preview(TempArgument);
        Refused := Refused and (TempArgument.GetResponseJson().GetText('status') = 'Error');
        Commit();
        Exec.Prepare(TempArgument, '{"previewId":"' + DelChr(Format(CreateGuid()), '=', '{}') + '","expectedCount":1}');
        Exec.Execute(0, TempArgument);
        Refused := Refused and (TempArgument.GetResponseJson().GetText('status') = 'Error');
        WriteRun.SetRange("Mapping Code", MappingCode);
        Refused := Refused and WriteRun.IsEmpty();
        Passed := Passed and Refused;
        if Refused then
            Summary += SourceCode + ': refused. '
        else
            Summary += SourceCode + ': NOT refused. ';
    end;

    [TryFunction]
    local procedure TryEnableWrites(var Source: Record "ODBC Source ori")
    begin
        Source.Validate("Writes Enabled", true);
    end;

    [TryFunction]
    local procedure TryChangePurpose(var Source: Record "ODBC Source ori")
    begin
        Source.Validate(Purpose, Source.Purpose::Write);
    end;

    [TryFunction]
    local procedure TryRelease(MappingCode: Code[20])
    var
        MappingRelease: Codeunit "ODBC Mapping Release ori";
    begin
        MappingRelease.Release(MappingCode);
    end;

    local procedure PrepareRun(var Result: Record "ODBC Live Result ori"; MappingCode: Code[20]; FirstCustomer: Integer; RowCount: Integer; var SystemIds: List of [Guid]) RunId: Guid
    var
        Mapping: Record "ODBC Write Mapping ori";
        Source: Record "ODBC Source ori";
        Customer: Record Customer;
        TableName: Text;
        Index: Integer;
    begin
        Clear(SystemIds);
        for Index := FirstCustomer to FirstCustomer + RowCount - 1 do begin
            Customer.Get(CustomerNo(Index));
            SystemIds.Add(Customer.SystemId);
        end;
        Mapping.Get(MappingCode);
        Source.Get(Mapping."ODBC Source Code");
        TableName := Mapping."External Table";
        if not Setup."Live Run" then
            Mock.Reset();
        RunId := Ledger.CreateRun(MappingCode, '', SystemIds);
        Result."Run ID" := RunId;
        Result."Rows Selected" := RowCount;
        Result."Alias Name" := Source."Database Alias";
        Result."External Total Before" := Shown(CountTotal(TableName, 0));
        Result."External Run Before" := Shown(CountRun(TableName, RunId, 0));
        Result.Modify();
        Commit();
    end;

    // Sends a run of one batch whose answer arrives (case 1 loses it in the transport).
    local procedure SendRun(var Result: Record "ODBC Live Result ori"; MappingCode: Code[20]; FirstCustomer: Integer; RowCount: Integer; var SystemIds: List of [Guid]) RunId: Guid
    begin
        RunId := PrepareRun(Result, MappingCode, FirstCustomer, RowCount, SystemIds);
        ScriptWrite(RowCount);
        RunMgt.Start(RunId);
        Commit();
    end;

    local procedure BatchRows(RunId: Guid): Integer
    var
        Batch: Record "ODBC Write Batch ori";
    begin
        Batch.Get(RunId, 1);
        exit(Batch."Row Count");
    end;

    local procedure Backdate(RunId: Guid)
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
    begin
        WriteRun.Get(RunId);
        Batch.Get(RunId, 1);
        Batch."Sent At" := CurrentDateTime() - RunMgt.OutcomeWait(WriteRun) - 60000;
        Batch.Modify();
        Commit();
    end;

    local procedure ScriptWrite(AffectedRows: Integer)
    begin
        if not Setup."Live Run" then
            Mock.SetReplyFor('MERGE INTO', '{"affectedRows":' + Format(AffectedRows, 0, 9) + '}');
    end;

    // The answer of the outcome check of the write path itself.
    local procedure ScriptCount(RowCount: Integer)
    begin
        if not Setup."Live Run" then
            Mock.SetReplyFor('row_count', '{"columns":["row_count"],"rows":[{"row_count":' + Format(RowCount, 0, 9) + '}]}');
    end;

    // The external rows are counted through the read source, not with the check of the write path.
    local procedure CountTotal(TableName: Text; ScriptedCount: Integer): Integer
    var
        Parameters: JsonArray;
    begin
        exit(Count('w8_total', 'SELECT COUNT(*) AS w8_total FROM ' + QuotedTable(TableName), Parameters, ScriptedCount));
    end;

    local procedure CountRun(TableName: Text; RunId: Guid; ScriptedCount: Integer) Total: Integer
    var
        Batch: Record "ODBC Write Batch ori";
        Parameters: JsonArray;
    begin
        Batch.SetRange("Run ID", RunId);
        Batch.SetFilter("Batch No.", '>0');
        if Batch.FindSet() then
            repeat
                Clear(Parameters);
                Parameters.Add(Format(RunId, 0, 9));
                Parameters.Add(Batch."Batch No.");
                if ScriptedCount = 0 then
                    Total += Count('w8_run', RunSql(TableName), Parameters, 0)
                else
                    Total += Count('w8_run', RunSql(TableName), Parameters, Batch."Row Count");
            until Batch.Next() = 0;
    end;

    local procedure RunSql(TableName: Text): Text
    begin
        exit('SELECT COUNT(*) AS w8_run FROM ' + QuotedTable(TableName) + ' WHERE ' + Quoted(RunColumnTok) + ' = CAST(? AS uniqueidentifier) AND ' + Quoted(BatchColumnTok) + ' = CAST(? AS int)');
    end;

    local procedure Count(ColumnName: Text; SqlText: Text; Parameters: JsonArray; ScriptedCount: Integer): Integer
    var
        Client: Codeunit "ODBC Client ori";
        Reader: Codeunit "ODBC Reader ori";
    begin
        if not Setup."Live Run" then
            Mock.SetReplyFor(ColumnName, '{"columns":["' + ColumnName + '"],"rows":[{"' + ColumnName + '":' + Format(ScriptedCount, 0, 9) + '}]}');
        Client.Query(ReadSourceTok, SqlText, Parameters, Reader);
        // Without a row the read raises an error, so an empty answer is never a count of 0.
        Reader.Read();
        exit(Reader.GetInteger(ColumnName));
    end;

    local procedure CountAfter(var Result: Record "ODBC Live Result ori"; TableName: Text; RunId: Guid; MockRun: Integer; MockTotal: Integer) Rows: Integer
    var
        Total: Integer;
    begin
        Rows := CountRun(TableName, RunId, MockRun);
        Total := CountTotal(TableName, MockTotal);
        Result."External Run After" := Shown(Rows);
        Result."External Total After" := Shown(Total);
    end;

    local procedure Shown(Rows: Integer): Text[30]
    begin
        if not Setup."Live Run" then
            exit(NotApplicableTok);
        exit(CopyStr(Format(Rows, 0, 9), 1, 30));
    end;

    local procedure Compare(var Result: Record "ODBC Live Result ori"; TableName: Text; RunId: Guid; SystemIds: List of [Guid]): Boolean
    var
        Customer: Record Customer;
        Client: Codeunit "ODBC Client ori";
        Reader: Codeunit "ODBC Reader ori";
        Expected: Dictionary of [Text, Guid];
        Parameters: JsonArray;
        SystemId: Guid;
        DecimalValue: Decimal;
        Matched: Integer;
        Different: Integer;
    begin
        foreach SystemId in SystemIds do begin
            Customer.GetBySystemId(SystemId);
            Expected.Add(Customer."No.", SystemId);
        end;
        if not Setup."Live Run" then
            Mock.SetReplyFor('w8_rows', ScriptedRows(SystemIds));
        Parameters.Add(Format(RunId, 0, 9));
        Client.Query(ReadSourceTok, 'SELECT [KeyNo], [Name], [IntValue], CONVERT(varchar(50), [DecValue]) AS [DecValue], CONVERT(varchar(10), [DateValue], 23) AS [DateValue], CONVERT(varchar(36), [GuidValue]) AS [GuidValue], [EmptyValue] FROM ' + QuotedTable(TableName) + ' AS w8_rows WHERE ' + Quoted(RunColumnTok) + ' = CAST(? AS uniqueidentifier)', Parameters, Reader);
        while Reader.Read() do
            if Expected.Get(Reader.GetText('KeyNo'), SystemId) then begin
                Customer.GetBySystemId(SystemId);
                Expected.Remove(Customer."No.");
                if Evaluate(DecimalValue, Reader.GetText('DecValue'), 9) and (DecimalValue = Customer."Credit Limit (LCY)") and
                    (Reader.GetText('Name') = Customer.Name) and (Reader.GetInteger('IntValue') = Customer."Statistics Group") and
                    (Reader.GetText('DateValue') = Format(Customer."Last Date Modified", 0, 9)) and
                    (UpperCase(Reader.GetText('GuidValue')) = UpperCase(DelChr(Format(Customer."Tax Area ID"), '=', '{}'))) and
                    Reader.IsNull('EmptyValue')
                then
                    Matched += 1
                else
                    Different += 1;
            end else
                Different += 1;
        Result.Comparison := CopyStr(StrSubstNo('%1 of %2 keys equal in all values, %3 different or unexpected, %4 missing', Matched, SystemIds.Count(), Different, Expected.Count()), 1, MaxStrLen(Result.Comparison));
        if not Setup."Live Run" then
            Result.Comparison := CopyStr(Result.Comparison + ' (scripted answers)', 1, MaxStrLen(Result.Comparison));
        exit((Matched = SystemIds.Count()) and (Different = 0));
    end;

    local procedure ScriptedRows(SystemIds: List of [Guid]) Body: Text
    var
        Customer: Record Customer;
        Answer: JsonObject;
        Columns: JsonArray;
        Rows: JsonArray;
        Row: JsonObject;
        Empty: JsonValue;
        SystemId: Guid;
    begin
        Columns.Add('KeyNo');
        Columns.Add('Name');
        Columns.Add('IntValue');
        Columns.Add('DecValue');
        Columns.Add('DateValue');
        Columns.Add('GuidValue');
        Columns.Add('EmptyValue');
        Empty.SetValueToNull();
        foreach SystemId in SystemIds do begin
            Customer.GetBySystemId(SystemId);
            Clear(Row);
            Row.Add('KeyNo', Customer."No.");
            Row.Add('Name', Customer.Name);
            Row.Add('IntValue', Customer."Statistics Group");
            Row.Add('DecValue', Format(Customer."Credit Limit (LCY)", 0, 9));
            Row.Add('DateValue', Format(Customer."Last Date Modified", 0, 9));
            Row.Add('GuidValue', DelChr(Format(Customer."Tax Area ID"), '=', '{}'));
            Row.Add('EmptyValue', Empty.AsToken());
            Rows.Add(Row);
        end;
        Answer.Add('columns', Columns);
        Answer.Add('rows', Rows);
        Answer.WriteTo(Body);
    end;

    // The results are copied into #130 and the design, so the states read the same in every language.
    local procedure StateName(Status: Enum "ODBC Write Batch Status ori"): Text
    begin
        exit(Status.Names().Get(Status.Ordinals().IndexOf(Status.AsInteger())));
    end;

    local procedure SetOutcome(var Result: Record "ODBC Live Result ori"; Passed: Boolean)
    begin
        if Passed then
            Result.Outcome := Result.Outcome::Pass
        else
            Result.Outcome := Result.Outcome::Fail;
    end;

    local procedure CustomerCount(): Integer
    begin
        exit(1000);
    end;

    local procedure CustomerNo(Index: Integer): Code[20]
    begin
        exit(CopyStr(PrefixTok + Format(10000 + Index, 0, 9), 1, 20));
    end;

    local procedure CreateCustomers()
    var
        Customer: Record Customer;
        Index: Integer;
    begin
        for Index := 1 to CustomerCount() do begin
            Customer.Init();
            Customer."No." := CustomerNo(Index);
            Customer.Name := CopyStr('Harness customer ' + Format(Index, 0, 9) + ' Þórður æö', 1, MaxStrLen(Customer.Name));
            Customer."Statistics Group" := Index;
            Customer."Credit Limit (LCY)" := Index * 1.25;
            Customer."Last Date Modified" := DMY2Date(1, 1, 2026) + (Index mod 300);
            Customer."Tax Area ID" := CreateGuid();
            Clear(Customer.SystemId);
            Customer.Insert(false);
        end;
    end;

    local procedure CreateSource(SourceCode: Code[20]; Alias: Text[100]; ForWrite: Boolean; LosesAnswer: Boolean)
    var
        Source: Record "ODBC Source ori";
    begin
        Source.Init();
        Source.Code := SourceCode;
        Source.Description := 'Live test harness';
        if ForWrite then begin
            Source.Purpose := Source.Purpose::Write;
            Source."Read Only" := false;
        end;
        if Setup."Live Run" then begin
            Source."Relay Connection Code" := Setup."Relay Connection Code";
            if LosesAnswer then
                Source.Transport := Source.Transport::"Harness Lost Relay"
            else
                Source.Transport := Source.Transport::Relay;
        end else begin
            Source."Relay Connection Code" := PrefixTok;
            if LosesAnswer then
                Source.Transport := Source.Transport::"Harness Lost Mock"
            else
                Source.Transport := Source.Transport::Mock;
        end;
        Source."Database Alias" := Alias;
        Source.Insert(true);
        if not Setup."Live Run" then
            SecretMgt.SetEnvelopeKey(Source.SystemId, FakeKeyTok);
    end;

    local procedure SetReadOnly(SourceCode: Code[20]; NewValue: Boolean)
    var
        Source: Record "ODBC Source ori";
    begin
        Source.Get(SourceCode);
        Source."Read Only" := NewValue;
        Source.Modify(true);
    end;

    local procedure CheckKey(SourceCode: Code[20])
    var
        Source: Record "ODBC Source ori";
    begin
        Source.Get(SourceCode);
        if not SecretMgt.HasSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::EnvelopeKey) then
            Error(KeyErr, SourceCode);
    end;

    local procedure TestSource(SourceCode: Code[20])
    var
        Client: Codeunit "ODBC Client ori";
        DriverName: Text;
        DbmsName: Text;
        DbmsVersion: Text;
    begin
        if not Setup."Live Run" then
            Mock.SetReplyFor('TestConnection', '{"driverName":"Mock ODBC","dbmsName":"Microsoft SQL Server","dbmsVersion":"1.0"}');
        Client.TestConnection(SourceCode, DriverName, DbmsName, DbmsVersion);
    end;

    local procedure EnableWrites(SourceCode: Code[20])
    var
        Source: Record "ODBC Source ori";
    begin
        Source.Get(SourceCode);
        Source.Validate("Writes Enabled", true);
        Source.Modify(true);
    end;

    local procedure ReleaseMapping(MappingCode: Code[20]; SourceCode: Code[20]; TableName: Text[128])
    var
        MappingRelease: Codeunit "ODBC Mapping Release ori";
    begin
        CreateMapping(MappingCode, SourceCode, TableName);
        Commit();
        if not Setup."Live Run" then
            PublishCatalogue(TableName);
        MappingRelease.Release(MappingCode);
        Commit();
    end;

    local procedure DeleteMappings()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
    begin
        Mapping.SetFilter(Code, PrefixFilterTok);
        Mapping.DeleteAll(true);
        MappingField.SetFilter("Mapping Code", PrefixFilterTok);
        MappingField.DeleteAll();
    end;

    local procedure CreateMapping(MappingCode: Code[20]; SourceCode: Code[20]; TableName: Text[128])
    var
        Mapping: Record "ODBC Write Mapping ori";
        Customer: Record Customer;
    begin
        Mapping.Init();
        Mapping.Code := MappingCode;
        Mapping."ODBC Source Code" := SourceCode;
        Mapping."Source Table ID" := Database::Customer;
        Mapping."External Schema" := Setup."Schema Name";
        Mapping."External Table" := TableName;
        Mapping."Run ID Column" := RunColumnTok;
        Mapping."Batch No. Column" := BatchColumnTok;
        // 1,000 rows divide into equal batches, below the parameter limit of one statement.
        Mapping."Rows per Batch" := 100;
        Mapping.Insert(true);
        AddField(MappingCode, Customer.FieldNo("No."), 'KeyNo', true);
        AddField(MappingCode, Customer.FieldNo(Name), 'Name', false);
        AddField(MappingCode, Customer.FieldNo("Statistics Group"), 'IntValue', false);
        AddField(MappingCode, Customer.FieldNo("Credit Limit (LCY)"), 'DecValue', false);
        AddField(MappingCode, Customer.FieldNo("Last Date Modified"), 'DateValue', false);
        AddField(MappingCode, Customer.FieldNo("Tax Area ID"), 'GuidValue', false);
        AddField(MappingCode, Customer.FieldNo("Last Modified Date Time"), 'EmptyValue', false);
    end;

    local procedure AddField(MappingCode: Code[20]; FieldNo: Integer; ColumnName: Text[128]; IsKey: Boolean)
    var
        MappingField: Record "ODBC Write Mapping Field ori";
    begin
        MappingField.Init();
        MappingField."Mapping Code" := MappingCode;
        MappingField."Field No." := FieldNo;
        MappingField."External Column" := ColumnName;
        MappingField."Key" := IsKey;
        MappingField.Insert(true);
    end;

    // The scripted catalogue of a mock run: the columns of the guide and a unique key.
    local procedure PublishCatalogue(TableName: Text)
    var
        Lib: Codeunit "ODBC Mapping Lib ori";
    begin
        Lib.ResetCatalogue();
        Lib.ClearCatalogue();
        Lib.ClearIndexes();
        Lib.AddColumn('KeyNo', 'nvarchar', 40, '');
        Lib.AddColumn('Name', 'nvarchar', 200, 'nullable');
        Lib.AddColumn('IntValue', 'int', 4, 'nullable');
        Lib.AddColumn('DecValue', 'decimal', 17, 'nullable');
        Lib.AddColumn('DateValue', 'date', 3, 'nullable');
        Lib.AddColumn('GuidValue', 'uniqueidentifier', 16, 'nullable');
        Lib.AddColumn('EmptyValue', 'datetime2', 8, 'nullable');
        Lib.AddColumn(RunColumnTok, 'uniqueidentifier', 16, 'nullable');
        Lib.AddColumn(BatchColumnTok, 'int', 4, 'nullable');
        Lib.AddIndexColumn(1, 'KeyNo');
        Mock.SetReplyFor('SELECT s.name AS schema_name', '{"columns":["schema_name","table_name"],"rows":[{"schema_name":"' + Setup."Schema Name" + '","table_name":"' + TableName + '"}]}');
    end;

    local procedure Quoted(Name: Text): Text
    begin
        exit('[' + Name.Replace(']', ']]') + ']');
    end;

    local procedure QuotedTable(TableName: Text): Text
    begin
        exit(Quoted(Setup."Schema Name") + '.' + Quoted(TableName));
    end;

    /// <summary>Reads or creates the single setup record.</summary>
    procedure GetSetup()
    begin
        if Setup.Get('') then
            exit;
        Setup.Init();
        Setup."Primary Key" := '';
        Setup.Insert();
    end;

    local procedure SetMockInputs()
    begin
        Setup."Relay Connection Code" := '';
        if Setup."Write Alias" = '' then
            Setup."Write Alias" := 'w8-write';
        if Setup."ODBC Alias" = '' then
            Setup."ODBC Alias" := 'w8-write-odbc';
        if Setup."Read Alias" = '' then
            Setup."Read Alias" := 'w8-read';
        if Setup."Schema Name" = '' then
            Setup."Schema Name" := 'dbo';
        if Setup."Table A" = '' then
            Setup."Table A" := 'w8_a';
        if Setup."Table A2" = '' then
            Setup."Table A2" := 'w8_a2';
        if Setup."Table B" = '' then
            Setup."Table B" := 'w8_b';
        Setup.Modify();
    end;

    local procedure CheckInputs()
    begin
        if Setup."Live Run" then begin
            Require(Setup."Relay Connection Code", Setup.FieldCaption("Relay Connection Code"));
            if CopyStr(Setup."Relay Connection Code", 1, StrLen(PrefixTok)) = PrefixTok then
                Error(PrefixInputErr, Setup."Relay Connection Code");
            Require(Setup."ODBC Commit", Setup.FieldCaption("ODBC Commit"));
            Require(Setup."Agent Version", Setup.FieldCaption("Agent Version"));
            CheckOldSource(Setup."Old Source 1", Setup.FieldCaption("Old Source 1"));
            CheckOldSource(Setup."Old Source 2", Setup.FieldCaption("Old Source 2"));
            if Setup."Old Source 1" = Setup."Old Source 2" then
                Error(OldSameErr);
        end;
        Require(Setup."Write Alias", Setup.FieldCaption("Write Alias"));
        Require(Setup."ODBC Alias", Setup.FieldCaption("ODBC Alias"));
        Require(Setup."Read Alias", Setup.FieldCaption("Read Alias"));
        Require(Setup."Schema Name", Setup.FieldCaption("Schema Name"));
        Require(Setup."Table A", Setup.FieldCaption("Table A"));
        Require(Setup."Table A2", Setup.FieldCaption("Table A2"));
        Require(Setup."Table B", Setup.FieldCaption("Table B"));
        if (LowerCase(Setup."Read Alias") = LowerCase(Setup."Write Alias")) or (LowerCase(Setup."Read Alias") = LowerCase(Setup."ODBC Alias")) then
            Error(AliasErr);
    end;

    // Case 5 runs after the first external writes, so a missing old source must stop the run before them.
    local procedure CheckOldSource(SourceCode: Code[20]; Caption: Text)
    var
        Source: Record "ODBC Source ori";
    begin
        Require(SourceCode, Caption);
        if CopyStr(SourceCode, 1, StrLen(PrefixTok)) = PrefixTok then
            Error(OldPrefixErr, SourceCode);
        if not Source.Get(SourceCode) then
            Error(OldMissingErr, SourceCode);
    end;

    local procedure Require(Value: Text; Caption: Text)
    begin
        if Value = '' then
            Error(InputErr, Caption);
    end;

    // Results are kept until Clear results.
    local procedure AssertNoTestedResults()
    var
        Result: Record "ODBC Live Result ori";
    begin
        Result.SetFilter(Outcome, '%1|%2', Result.Outcome::Pass, Result.Outcome::Fail);
        if not Result.IsEmpty() then
            Error(ResultsExistErr);
    end;

    local procedure ResetResults()
    var
        Result: Record "ODBC Live Result ori";
        ModuleInfo: ModuleInfo;
        CaseNo: Integer;
    begin
        NavApp.GetModuleInfo('a83ef9e7-287e-4a1d-922c-c30686c4fd5d', ModuleInfo);
        Result.DeleteAll();
        for CaseNo := 1 to 7 do begin
            Result.Init();
            Result."Case No." := CaseNo;
            Result.Description := CopyStr(CaseDescription(CaseNo), 1, MaxStrLen(Result.Description));
            if Setup."Live Run" then begin
                Result.Mode := 'live';
                Result."Agent Version" := Setup."Agent Version";
            end else begin
                Result.Mode := 'mock';
                Result."Agent Version" := NotApplicableTok;
            end;
            Result."ODBC Commit" := Setup."ODBC Commit";
            Result."App Version" := CopyStr(Format(ModuleInfo.AppVersion), 1, MaxStrLen(Result."App Version"));
            Result.Insert();
        end;
    end;

    local procedure CaseDescription(CaseNo: Integer): Text
    begin
        case CaseNo of
            1:
                exit('1: answer lost after the commit');
            2:
                exit('2: agent stopped before the commit');
            3:
                exit('3: same batch sent twice');
            4:
                exit('4: write login refused on table B');
            5:
                exit('5: source from 28.0.0 cannot write');
            6:
                exit('a: all value types through the second alias');
            7:
                exit('b: 1,000 rows to table A2');
        end;
    end;

    /// <summary>Removes every test record of the harness. Results and the standing relay connection stay.</summary>
    /// <returns>The counts that remain.</returns>
    procedure Cleanup(): Text
    var
        Customer: Record Customer;
        Relay: Record "ODBC Relay Connection ori";
        Source: Record "ODBC Source ori";
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
        RunIds: List of [Guid];
        RunId: Guid;
    begin
        GetSetup();
        WriteRun.SetFilter("Mapping Code", PrefixFilterTok);
        if WriteRun.FindSet() then
            repeat
                RunIds.Add(WriteRun."Run ID");
            until WriteRun.Next() = 0;
        foreach RunId in RunIds do begin
            BatchRecord.SetRange("Run ID", RunId);
            BatchRecord.DeleteAll();
            Batch.SetRange("Run ID", RunId);
            Batch.DeleteAll();
        end;
        WriteRun.DeleteAll();
        DeleteMappings();
        Source.SetFilter(Code, PrefixFilterTok);
        Source.DeleteAll(true);
        Relay.SetFilter(Code, PrefixFilterTok);
        Relay.DeleteAll(true);
        Customer.SetFilter("No.", PrefixFilterTok);
        Customer.DeleteAll(false);
        Setup.Prepared := false;
        Setup.Released := false;
        Setup.Modify();
        Commit();
        exit(CountText(RunIds));
    end;

    /// <summary>One count per type of test record.</summary>
    /// <returns>The counts.</returns>
    procedure CountText(): Text
    var
        WriteRun: Record "ODBC Write Run ori";
        RunIds: List of [Guid];
    begin
        WriteRun.SetFilter("Mapping Code", PrefixFilterTok);
        if WriteRun.FindSet() then
            repeat
                RunIds.Add(WriteRun."Run ID");
            until WriteRun.Next() = 0;
        exit(CountText(RunIds));
    end;

    local procedure CountText(RunIds: List of [Guid]): Text
    var
        Customer: Record Customer;
        Relay: Record "ODBC Relay Connection ori";
        Source: Record "ODBC Source ori";
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
        RunId: Guid;
        Batches: Integer;
        Records: Integer;
        CountsTok: Label 'customers %1, sources %2, mappings %3, mapping fields %4, runs %5, batches %6, batch records %7, relay connections %8', Comment = 'Counts', Locked = true;
    begin
        Customer.SetFilter("No.", PrefixFilterTok);
        Source.SetFilter(Code, PrefixFilterTok);
        Mapping.SetFilter(Code, PrefixFilterTok);
        MappingField.SetFilter("Mapping Code", PrefixFilterTok);
        WriteRun.SetFilter("Mapping Code", PrefixFilterTok);
        Relay.SetFilter(Code, PrefixFilterTok);
        foreach RunId in RunIds do begin
            Batch.SetRange("Run ID", RunId);
            Batches += Batch.Count();
            BatchRecord.SetRange("Run ID", RunId);
            Records += BatchRecord.Count();
        end;
        exit(StrSubstNo(CountsTok, Customer.Count(), Source.Count(), Mapping.Count(), MappingField.Count(), WriteRun.Count(), Batches, Records, Relay.Count()));
    end;

    local procedure HasTestRecords(): Boolean
    var
        Customer: Record Customer;
        Source: Record "ODBC Source ori";
        Mapping: Record "ODBC Write Mapping ori";
        WriteRun: Record "ODBC Write Run ori";
        Relay: Record "ODBC Relay Connection ori";
    begin
        Customer.SetFilter("No.", PrefixFilterTok);
        Source.SetFilter(Code, PrefixFilterTok);
        Mapping.SetFilter(Code, PrefixFilterTok);
        WriteRun.SetFilter("Mapping Code", PrefixFilterTok);
        Relay.SetFilter(Code, PrefixFilterTok);
        exit(not (Customer.IsEmpty() and Source.IsEmpty() and Mapping.IsEmpty() and WriteRun.IsEmpty() and Relay.IsEmpty()));
    end;

    /// <summary>Removes the results after they have been copied.</summary>
    procedure ClearResults()
    var
        Result: Record "ODBC Live Result ori";
    begin
        Result.DeleteAll();
    end;

    /// <summary>The results as a Markdown table, without secrets, for #130 and section 8 of the design.</summary>
    /// <returns>The table.</returns>
    procedure ExportText(): Text
    var
        Result: Record "ODBC Live Result ori";
        Builder: TextBuilder;
    begin
        Builder.AppendLine('| Case | Outcome | Date | Mock or live | ODBC commit | App version | Agent version | Alias | Run ID | Batch states | Rows selected | Total before | Total after | Run rows before | Run rows after | Keys and values | Duration | Note |');
        Builder.AppendLine('|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|');
        if Result.FindSet() then
            repeat
                Builder.AppendLine('| ' + Result.Description + ' | ' + Format(Result.Outcome) + ' | ' + Format(Result."Tested At", 0, 9) + ' | ' + Result.Mode + ' | ' +
                    Cell(Result."ODBC Commit") + ' | ' + Result."App Version" + ' | ' + Cell(Result."Agent Version") + ' | ' + Cell(Result."Alias Name") + ' | ' +
                    DelChr(Format(Result."Run ID"), '=', '{}') + ' | ' + Result."Batch States" + ' | ' + Format(Result."Rows Selected") + ' | ' +
                    Result."External Total Before" + ' | ' + Result."External Total After" + ' | ' + Result."External Run Before" + ' | ' +
                    Result."External Run After" + ' | ' + Cell(Result.Comparison) + ' | ' + Result.Duration + ' | ' + Cell(Result.Note) + ' |');
            until Result.Next() = 0;
        exit(Builder.ToText());
    end;

    local procedure Cell(Value: Text): Text
    begin
        exit(Value.Replace('|', '/').Replace('\', ' '));
    end;
}
