namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Tests issues 127 and 150: the records of a write run, the states of a batch, the wait after a batch without an answer,
/// and resume. The number in a test name is the acceptance criterion of issue 150.
/// Every call goes to the mock transport. Tests commit, because the product does, and remove their own runs.
/// </summary>
codeunit 98182 "ODBC Write Run Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Record "ODBC Write Fixture ori";
        Assert: Codeunit "Library Assert";
        Lib: Codeunit "ODBC Mapping Lib ori";
        Mock: Codeunit "ODBC Mock Transport ori";
        ClientTypeStub: Codeunit "ODBC Client Type Stub ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Ledger: Codeunit "ODBC Write Ledger ori";
        RunMgt: Codeunit "ODBC Write Run Mgt ori";
        LastMessage: Text;
        LastQuestion: Text;
        ConfirmReply: Boolean;

    /// <summary>A new run holds its target, its batches and the SystemId of every record, and sends nothing.</summary>
    [Test]
    procedure Create_StoresRunBatchesAndRecords()
    var
        Mapping: Record "ODBC Write Mapping ori";
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        Request: JsonObject;
        AllRecords: List of [Guid];
        SystemId: Guid;
        BatchNo: Integer;
    begin
        Initialize(5, 2);
        WriteRun.Get(Ledger.CreateRun(Lib.MappingCode(), 'Entry 1..5', AllIds()));
        Mapping.Get(Lib.MappingCode());
        Assert.AreEqual(WriteRun.Status::Previewed, WriteRun.Status, 'Status');
        Assert.AreEqual(Mapping.Version, WriteRun."Mapping Version", 'Version');
        Assert.AreEqual('Entry 1..5', WriteRun."Caller Filter", 'Filter');
        Assert.AreEqual(UserId(), WriteRun."User ID", 'User');
        Assert.AreEqual(5, WriteRun."Expected Count", 'Rows');
        Assert.AreEqual(3, WriteRun."Batch Count", 'Batches');
        Assert.AreEqual('write-alias|dbo|Customer', StrSubstNo('%1|%2|%3', WriteRun."Database Alias", WriteRun."External Schema", WriteRun."External Table"), 'Target');
        for BatchNo := 1 to 3 do begin
            Batch.Get(WriteRun."Run ID", BatchNo);
            Assert.AreEqual(Batch.Status::Pending, Batch.Status, 'Batch status');
            Assert.AreEqual(Batch."Row Count", Ledger.GetSystemIds(Batch).Count(), 'Records of the batch');
            foreach SystemId in Ledger.GetSystemIds(Batch) do
                AllRecords.Add(SystemId);
        end;
        Assert.AreEqual(1, Batch."Row Count", 'Rows in the last batch');
        for BatchNo := 1 to 5 do
            Assert.AreEqual(AllIds().Get(BatchNo), AllRecords.Get(BatchNo), 'Order');
        Assert.AreEqual(0, Mock.GetRequest(Request), 'Calls');
        Finish();
    end;

    /// <summary>One record that cannot be sent refuses the whole run, and no run is stored.</summary>
    [Test]
    procedure Create_RefusedRecordStoresNothing()
    var
        WriteRun: Record "ODBC Write Run ori";
        SystemIds: List of [Guid];
        RunCount: Integer;
    begin
        Initialize(2, 2);
        SystemIds := AllIds();
        SystemIds.Add(CreateGuid());
        RunCount := WriteRun.Count();
        asserterror Ledger.CreateRun(Lib.MappingCode(), '', SystemIds);
        Assert.IsTrue(GetLastErrorText().Contains(Format(SystemIds.Get(3), 0, 4)), GetLastErrorText());
        Assert.AreEqual(RunCount, WriteRun.Count(), 'Runs');
        Finish();
    end;

    /// <summary>A run without records is completed at once and sends nothing.</summary>
    [Test]
    procedure Start_EmptyRun()
    var
        SystemIds: List of [Guid];
        RunId: Guid;
    begin
        Initialize(1, 2);
        RunId := Ledger.CreateRun(Lib.MappingCode(), '', SystemIds);
        RunMgt.Start(RunId);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Completed, 0);
        AssertCalls(0);
        Finish();
    end;

    /// <summary>The batch is committed as Sent before the call, so an error in the call cannot undo it.</summary>
    [Test]
    procedure SentIsCommittedBeforeTheCall()
    var
        Batch: Record "ODBC Write Batch ori";
        WriteSend: Codeunit "ODBC Write Send ori";
        RunId: Guid;
    begin
        Initialize(2, 2);
        RunId := CreateRun();
        Mock.Reset();
        Mock.Fail();
        WriteSend.SetClaim(Ledger.Claim(RunId), CurrentDateTime() + Minutes(1));
        Commit();
        Batch.Get(RunId, 1);
        asserterror WriteSend.Run(Batch);
        AssertCalls(1);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Sent, 1);
        Batch.Get(RunId, 1);
        Assert.AreNotEqual(0DT, Batch."Sent At", 'Sent at');
        Assert.AreEqual(64, StrLen(Batch."Content Hash"), 'Hash');
        Finish();
    end;

    /// <summary>AC4: a batch that a lost session left as Sent is not sent again. Inside the wait nothing changes; after it Resume stores Unknown.</summary>
    [Test]
    procedure AC4_LeftSentCountsAsUnknownAfterTheDeadline()
    var
        Batch: Record "ODBC Write Batch ori";
        WriteRun: Record "ODBC Write Run ori";
        RunId: Guid;
    begin
        Initialize(4, 2);
        RunId := CreateRun();
        SetState(RunId, 1, Enum::"ODBC Write Batch Status ori"::Sent);
        SetReplies(2);

        // Five seconds before the deadline of 15 minutes.
        BackdateSeconds(RunId, 1, 15 * 60 - 5);
        RunMgt.Resume(RunId);
        AssertCalls(0);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Sent, 1);
        WriteRun.Get(RunId);
        Batch.Get(RunId, 1);
        Assert.AreEqual(Ledger.Deadline(WriteRun, Batch."Sent At"), RunMgt.WaitUntil(WriteRun), 'Wait of a Sent batch');
        Assert.AreEqual(0, RunMgt.RowsUnknown(WriteRun), 'Rows inside the wait');

        BackdateSeconds(RunId, 1, 15 * 60 + 1);
        Assert.AreEqual(0DT, RunMgt.WaitUntil(WriteRun), 'No wait after the deadline');
        Assert.AreEqual(2, RunMgt.RowsUnknown(WriteRun), 'Counts as Unknown before it is stored');
        RunMgt.Resume(RunId);
        AssertCalls(1);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Unknown, 2);
        Finish();
    end;

    /// <summary>AC4: when the last batch was left as Sent, Resume has nothing to send and only stores the state.</summary>
    [Test]
    procedure AC4_LeftSentWithoutPendingIsStored()
    var
        RunId: Guid;
    begin
        Initialize(2, 2);
        RunId := CreateRun();
        SetState(RunId, 1, Enum::"ODBC Write Batch Status ori"::Sent);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Running, 0);
        RunMgt.Resume(RunId);
        AssertCalls(0);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Unknown, 0);
        Finish();
    end;

    /// <summary>A success answer confirms every batch without reading the external table.</summary>
    [Test]
    procedure Start_AllConfirmed()
    var
        RunId: Guid;
    begin
        Initialize(4, 2);
        RunId := CreateRun();
        SetReplies(2);
        RunMgt.Start(RunId);
        AssertCalls(2);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Completed, 4);
        RunMgt.Resume(RunId);
        AssertCalls(2);
        asserterror RunMgt.Start(RunId);
        AssertCalls(2);
        Finish();
    end;

    /// <summary>A run that was never started cannot be resumed.</summary>
    [Test]
    procedure Resume_NotStarted()
    var
        RunId: Guid;
    begin
        Initialize(2, 2);
        RunId := CreateRun();
        asserterror RunMgt.Resume(RunId);
        AssertCalls(0);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Pending, 0);
        Finish();
    end;

    /// <summary>
    /// AC2: a run that succeeds, one that gets no answer, and every kind of Resume send nothing but the batches. The mock
    /// records each operation, and a read would be Query, TestConnection or GetSchema.
    /// </summary>
    [Test]
    procedure AC2_NothingIsReadDuringOrAfterARun()
    var
        Operations: List of [Text];
        Operation: Text;
        RunId: Guid;
    begin
        Initialize(6, 2);
        RunId := CreateRun();
        Mock.FailRelayFrom(2, true, 504);
        Mock.SetReplyFor('MERGE INTO', '{"affectedRows":2}');
        RunMgt.Start(RunId);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        // Inside the wait, after it, and when nothing is left.
        RunMgt.Resume(RunId);
        AssertCalls(2);
        Backdate(RunId, 2, 16);
        RunMgt.Resume(RunId);
        AssertBatch(RunId, 3, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        Backdate(RunId, 3, 16);
        RunMgt.Resume(RunId);
        Operations := Mock.GetOperations();
        Assert.AreEqual(3, Operations.Count(), 'One call per batch');
        foreach Operation in Operations do
            Assert.AreEqual('Execute', Operation, 'Only writes');
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Unknown, 2);
        Finish();
    end;

    /// <summary>AC3: no HTTP status proves anything. The batch is Unknown and the run stops there with the rest Pending.</summary>
    [Test]
    procedure AC3_HttpStatusIsUnknown()
    var
        Batch: Record "ODBC Write Batch ori";
        RunId: Guid;
        HttpStatus: Integer;
    begin
        foreach HttpStatus in StatusCodes() do begin
            Initialize(4, 2);
            RunId := CreateRun();
            Mock.Reset();
            Mock.FailRelay(true, HttpStatus);
            RunMgt.Start(RunId);
            AssertCalls(1);
            AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
            AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);
            AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Running, 0);
            Batch.Get(RunId, 1);
            Assert.AreEqual('relayStatus', Batch."Failure Stage", 'Stage');
            Assert.AreEqual(HttpStatus, Batch."Failure HTTP Status", 'HTTP status');
            Assert.AreEqual(0DT, Batch."Settled At", 'Not settled');
        end;
        Finish();
    end;

    /// <summary>AC3: a success answer confirms the batch whatever count it carries. The count is kept as information.</summary>
    [Test]
    procedure AC3_AnyAffectedRowsConfirms()
    var
        Batch: Record "ODBC Write Batch ori";
        RunId: Guid;
        AffectedRows: Integer;
        Counts: List of [Integer];
    begin
        Counts.AddRange(0, 1, 2, 5);
        foreach AffectedRows in Counts do begin
            Initialize(4, 2);
            RunId := CreateRun();
            SetReplies(AffectedRows);
            RunMgt.Start(RunId);
            AssertCalls(2);
            AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
            AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Completed, 4);
            Batch.Get(RunId, 1);
            Assert.AreEqual(AffectedRows, Batch."Affected Rows", 'Affected rows');
            Assert.AreNotEqual(0DT, Batch."Settled At", 'Settled');
        end;
        Finish();
    end;

    /// <summary>AC3: an answer that cannot be read is Unknown, and the run stops.</summary>
    [Test]
    procedure AC3_UnreadableAnswerIsUnknown()
    var
        RunId: Guid;
        Answer: Text;
    begin
        foreach Answer in '{}|{"affectedRows":null}|{"affectedRows":"none"}|{"affectedRows":-1}|{"affectedRows":[2]}|{"rows":[]}|{"error":"no permission"}'.Split('|') do begin
            Initialize(4, 2);
            RunId := CreateRun();
            Mock.SetReplyFor('MERGE INTO', Answer);
            RunMgt.Start(RunId);
            AssertCalls(1);
            AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
            AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);
            AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Running, 0);
        end;
        Finish();
    end;

    /// <summary>AC3: the transport reports a timeout as relaySend too, so a call that seems not sent is Unknown as well.</summary>
    [Test]
    procedure AC3_NoAnswerIsUnknown()
    var
        Batch: Record "ODBC Write Batch ori";
        RunId: Guid;
    begin
        Initialize(2, 2);
        RunId := CreateRun();
        Mock.FailRelay(false, 0);
        RunMgt.Start(RunId);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        Batch.Get(RunId, 1);
        Assert.AreEqual('relaySend', Batch."Failure Stage", 'Stage');
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Unknown, 0);
        Finish();
    end;

    /// <summary>One deadline: the outcome wait of the source, and never less than its timeout plus one minute.</summary>
    [Test]
    procedure Deadline_WaitOrTimeout()
    var
        Source: Record "ODBC Source ori";
        WriteRun: Record "ODBC Write Run ori";
        SentAt: DateTime;
    begin
        Initialize(2, 2);
        WriteRun.Get(CreateRun());
        SentAt := CreateDateTime(DMY2Date(1, 6, 2026), 120000T);
        SetWait(30, 60);
        Assert.AreEqual(Minutes(30), Ledger.Deadline(WriteRun, SentAt) - SentAt, 'Wait of the source');
        SetWait(1, 60);
        Assert.AreEqual(Minutes(2), Ledger.Deadline(WriteRun, SentAt) - SentAt, 'Timeout of one minute plus one');
        SetWait(15, 1200);
        Assert.AreEqual(Minutes(21), Ledger.Deadline(WriteRun, SentAt) - SentAt, 'Timeout of 20 minutes plus one');
        // Equal: a timeout of 14 minutes plus one is the wait.
        SetWait(15, 840);
        Assert.AreEqual(Minutes(15), Ledger.Deadline(WriteRun, SentAt) - SentAt, 'Both are the same');
        // A source from before the field existed can hold 0, which stands for 15.
        SetWait(0, 60);
        Assert.AreEqual(Minutes(15), Ledger.Deadline(WriteRun, SentAt) - SentAt, 'Stored 0');
        Assert.AreEqual(0DT, Ledger.Deadline(WriteRun, 0DT), 'Never sent');
        WriteRun."ODBC Source Code" := 'XGONE';
        Assert.AreEqual(Minutes(15), Ledger.Deadline(WriteRun, SentAt) - SentAt, 'Source is gone');
        Source.Init();
        Assert.AreEqual(15, Source."Outcome Wait (min)", 'New source');
        Assert.AreEqual(Source.Purpose::Read, Source.Purpose, 'Purpose');
        Assert.IsFalse(Source."Writes Enabled", 'Writes enabled');
        Finish();
    end;

    /// <summary>AC4, AC5: a timeout that is longer than the wait holds back Resume and another run.</summary>
    [Test]
    procedure AC4_AC5_TimeoutLongerThanTheWait()
    var
        RunId: Guid;
        OtherRunId: Guid;
    begin
        RunId := LoseAnswer(4, 2);
        SetWait(1, 1200);
        SetReplies(2);
        Backdate(RunId, 1, 20);
        RunMgt.Resume(RunId);
        OtherRunId := CreateRun();
        asserterror RunMgt.Start(OtherRunId);
        AssertCalls(0);
        Backdate(RunId, 1, 22);
        RunMgt.Start(OtherRunId);
        AssertCalls(2);
        Finish();
    end;

    /// <summary>AC4: Resume waits, and then sends the Pending batches with the current values and never the Unknown one.</summary>
    [Test]
    procedure AC4_ResumeSendsOnlyPending()
    var
        Request: JsonObject;
        RunId: Guid;
    begin
        RunId := LoseAnswer(6, 2);
        SetReplies(2);
        RunMgt.Resume(RunId);
        AssertCalls(0);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);
        Assert.AreEqual(4, RunMgt.RowsPending(RunId), 'Rows of batches 2 and 3');

        Fixture.Get(3);
        Fixture."Text Value" := 'changed';
        Fixture.Modify();
        Backdate(RunId, 1, 16);
        Mock.Reset();
        Mock.SetReplyFor('MERGE INTO', '{"error":"stop after the first"}');
        RunMgt.Resume(RunId);
        Assert.AreEqual(1, Mock.GetRequest(Request), 'Batch 2 only');
        AssertParameters(Request, '3,"changed",4,"T4"');
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Running, 0);

        // The new Unknown batch starts a new wait.
        SetReplies(2);
        RunMgt.Resume(RunId);
        AssertCalls(0);
        Backdate(RunId, 2, 16);
        RunMgt.Resume(RunId);
        Assert.AreEqual(1, Mock.GetRequest(Request), 'Batch 3 only');
        AssertParameters(Request, '5,"T5",6,"T6"');
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Unknown, 2);

        // Nothing is left, however often it is resumed.
        Backdate(RunId, 3, 16);
        RunMgt.Resume(RunId);
        AssertCalls(1);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        Finish();
    end;

    /// <summary>AC5: another run to the same table waits for the deadline, also from another mapping. Another table is not blocked.</summary>
    [Test]
    procedure AC5_SameTableWaitsAnotherTableDoesNot()
    var
        WriteRun: Record "ODBC Write Run ori";
        BlockingRunId: Guid;
        BlockedUntil: DateTime;
        RunId: Guid;
        OtherMappingRunId: Guid;
        OtherTableRunId: Guid;
    begin
        RunId := LoseAnswer(2, 2);
        // The run keeps its own target, so these two stand for runs of other mappings. Upper and lower case are the same.
        OtherMappingRunId := CreateRun();
        WriteRun.Get(OtherMappingRunId);
        WriteRun."External Schema" := 'DBO';
        WriteRun."External Table" := 'CUSTOMER';
        WriteRun.Modify();
        OtherTableRunId := CreateRun();
        WriteRun.Get(OtherTableRunId);
        WriteRun."External Table" := 'Vendor';
        WriteRun.Modify();
        Commit();

        Assert.IsFalse(RunMgt.IsBlocked(OtherTableRunId, BlockingRunId, BlockedUntil), 'Another table');
        Assert.IsTrue(RunMgt.IsBlocked(OtherMappingRunId, BlockingRunId, BlockedUntil), 'Same table');
        Assert.AreEqual(RunId, BlockingRunId, 'Blocking run');
        WriteRun.Get(RunId);
        Assert.AreEqual(RunMgt.WaitUntil(WriteRun), BlockedUntil, 'Until its deadline');
        SetReplies(2);
        Commit();
        asserterror RunMgt.Start(OtherMappingRunId);
        AssertCalls(0);
        AssertBatch(OtherMappingRunId, 1, Enum::"ODBC Write Batch Status ori"::Pending, 0);

        // After the wait the Unknown batch blocks nothing.
        Backdate(RunId, 1, 16);
        RunMgt.Start(OtherMappingRunId);
        AssertCalls(1);
        AssertRun(OtherMappingRunId, Enum::"ODBC Write Run Status ori"::Completed, 2);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        Finish();
    end;

    /// <summary>AC5: two real mappings to one external table share the wait.</summary>
    [Test]
    procedure AC5_TwoMappingsToOneTable()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        SecondRunId: Guid;
        RunId: Guid;
    begin
        RunId := LoseAnswer(2, 2);
        Lib.CreateMapping(Lib.OtherMappingCode(), Mapping);
        MappingField.SetRange("Mapping Code", Lib.OtherMappingCode());
        MappingField.DeleteAll();
        Lib.AddField(Lib.OtherMappingCode(), Fixture.FieldNo("Entry No."), 'Entry', true);
        Mapping.Get(Lib.OtherMappingCode());
        Mapping."Source Table ID" := Database::"ODBC Write Fixture ori";
        Mapping.Modify();
        Lib.ResetCatalogue();
        PublishColumns();
        ReleaseCode(Lib.OtherMappingCode(), 2);
        SecondRunId := Ledger.CreateRun(Lib.OtherMappingCode(), '', AllIds());
        Commit();
        SetReplies(2);
        asserterror RunMgt.Start(SecondRunId);
        AssertCalls(0);
        Backdate(RunId, 1, 16);
        RunMgt.Start(SecondRunId);
        AssertCalls(1);
        AssertRun(SecondRunId, Enum::"ODBC Write Run Status ori"::Completed, 2);
        Finish();
    end;

    /// <summary>Clarification 4: a run that sent a moment ago and has Pending batches holds back others, but can be resumed at once.</summary>
    [Test]
    procedure AC5_RecentRunWithoutUnknown()
    var
        Batch: Record "ODBC Write Batch ori";
        RunId: Guid;
        OtherRunId: Guid;
        BlockingRunId: Guid;
        BlockedUntil: DateTime;
    begin
        Initialize(4, 2);
        RunId := CreateRun();
        SetState(RunId, 1, Enum::"ODBC Write Batch Status ori"::Confirmed);
        Backdate(RunId, 1, 14);
        OtherRunId := CreateRun();
        Assert.IsTrue(RunMgt.IsBlocked(OtherRunId, BlockingRunId, BlockedUntil), 'Sent 14 minutes ago');
        Batch.Get(RunId, 1);
        Assert.AreEqual(Batch."Sent At" + Minutes(15), BlockedUntil, 'Last send plus the wait');
        Backdate(RunId, 1, 16);
        Assert.IsFalse(RunMgt.IsBlocked(OtherRunId, BlockingRunId, BlockedUntil), 'Sent 16 minutes ago');
        Commit();
        Backdate(RunId, 1, 1);
        SetReplies(2);
        RunMgt.Resume(RunId);
        AssertCalls(1);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Completed, 4);
        Finish();
    end;

    /// <summary>AC5: Resume is held back by another run on the table in the same way.</summary>
    [Test]
    procedure AC5_ResumeWaitsForAnotherRun()
    var
        RunId: Guid;
        OtherRunId: Guid;
    begin
        RunId := LoseAnswer(4, 2);
        Backdate(RunId, 1, 16);
        OtherRunId := CreateRun();
        Mock.Reset();
        Mock.Fail();
        RunMgt.Start(OtherRunId);
        SetReplies(2);
        asserterror RunMgt.Resume(RunId);
        AssertCalls(0);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);
        Backdate(OtherRunId, 1, 16);
        RunMgt.Resume(RunId);
        AssertCalls(1);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
        Finish();
    end;

    /// <summary>AC6: a new run of the same records sends the same statement with the same keys. An INSERT happens only for a key that is not there.</summary>
    [Test]
    procedure AC6_SameRecordsInANewRun()
    var
        FirstBatch: Record "ODBC Write Batch ori";
        SecondBatch: Record "ODBC Write Batch ori";
        First: JsonObject;
        Second: JsonObject;
        FirstRunId: Guid;
        SecondRunId: Guid;
        SqlText: Text;
    begin
        FirstRunId := LoseAnswer(2, 2);
        Mock.GetRequest(First);
        Backdate(FirstRunId, 1, 16);
        SecondRunId := CreateRun();
        SetReplies(2);
        RunMgt.Start(SecondRunId);
        Assert.AreEqual(1, Mock.GetRequest(Second), 'Sent once');
        SqlText := Second.GetText('query');
        Assert.AreEqual(First.GetText('query'), SqlText, 'Same statement');
        AssertParameters(First, '1,"T1",2,"T2"');
        AssertParameters(Second, '1,"T1",2,"T2"');
        Assert.IsTrue(SqlText.StartsWith('MERGE INTO [dbo].[Customer] '), SqlText);
        Assert.IsTrue(SqlText.Contains(' ON t.[Entry] = s.[c1] WHEN MATCHED THEN UPDATE SET '), SqlText);
        Assert.AreEqual(2, SqlText.Split('INSERT').Count(), 'One INSERT');
        Assert.IsTrue(SqlText.Contains(' WHEN NOT MATCHED THEN INSERT '), SqlText);
        FirstBatch.Get(FirstRunId, 1);
        SecondBatch.Get(SecondRunId, 1);
        Assert.AreEqual(FirstBatch."Content Hash", SecondBatch."Content Hash", 'Same content');
        AssertRun(SecondRunId, Enum::"ODBC Write Run Status ori"::Completed, 2);
        AssertRun(FirstRunId, Enum::"ODBC Write Run Status ori"::Unknown, 0);
        Finish();
    end;

    /// <summary>Clarification 1: a late answer settles its own attempt, also when it is stored as Unknown, and the session sends no more.</summary>
    [Test]
    procedure Late_AnswerConfirmsAndSendsNoMore()
    var
        RunId: Guid;
        DuringCall: Text;
    begin
        foreach DuringCall in 'late|unknown'.Split('|') do begin
            Initialize(4, 2);
            RunId := CreateRun();
            SetReplies(2);
            Mock.SetDuringCall(DuringCall, RunId);
            RunMgt.Start(RunId);
            AssertCalls(1);
            AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
            AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);
            AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Running, 2);
            // Resume takes over.
            RunMgt.Resume(RunId);
            AssertCalls(2);
            AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Completed, 4);
        end;
        Finish();
    end;

    /// <summary>Clarification 1: a late error leaves the batch Unknown, and the session sends no more.</summary>
    [Test]
    procedure Late_ErrorStaysUnknown()
    var
        RunId: Guid;
    begin
        Initialize(4, 2);
        RunId := CreateRun();
        Mock.FailRelay(true, 504);
        Mock.SetDuringCall('unknown', RunId);
        RunMgt.Start(RunId);
        AssertCalls(1);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);
        Finish();
    end;

    /// <summary>Clarification 1: when another session has continued the run, this one settles its batch and stops.</summary>
    [Test]
    procedure Late_AnotherSessionHasContinued()
    var
        RunId: Guid;
    begin
        Initialize(4, 2);
        RunId := CreateRun();
        SetReplies(2);
        Mock.SetDuringCall('continued', RunId);
        RunMgt.Start(RunId);
        AssertCalls(1);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);
        Finish();
    end;

    /// <summary>Clarification 1: an answer or an error after the run was deleted is ignored without an error.</summary>
    [Test]
    procedure Late_RunIsDeleted()
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        RunId: Guid;
        Fails: Boolean;
    begin
        foreach Fails in BothValues() do begin
            Initialize(2, 2);
            RunId := CreateRun();
            SetReplies(2);
            if Fails then
                Mock.FailRelay(true, 504);
            Mock.SetDuringCall('deleted', RunId);
            RunMgt.Start(RunId);
            AssertCalls(1);
            Assert.IsFalse(WriteRun.Get(RunId), 'Run');
            Batch.SetRange("Run ID", RunId);
            Assert.IsTrue(Batch.IsEmpty(), 'Batches');
        end;
        Finish();
    end;

    /// <summary>A claim and a deadline that no longer hold stop a batch before it is marked, and each claim has its own time.</summary>
    [Test]
    procedure Claim_StopsAnOldSession()
    var
        Batch: Record "ODBC Write Batch ori";
        FirstClaim: DateTime;
        SecondClaim: DateTime;
        RunId: Guid;
    begin
        Initialize(2, 2);
        RunId := CreateRun();
        FirstClaim := Ledger.Claim(RunId);
        SecondClaim := Ledger.Claim(RunId);
        Assert.IsTrue(SecondClaim > FirstClaim, 'A new time for every claim');
        Batch.Get(RunId, 1);
        Assert.IsFalse(Ledger.MarkSent(Batch, 'x', FirstClaim, CurrentDateTime() + Minutes(1)), 'Old claim');
        Assert.IsFalse(Ledger.MarkSent(Batch, 'x', SecondClaim, CurrentDateTime() - 1), 'After the deadline');
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Pending, 0);
        Assert.IsTrue(Ledger.MarkSent(Batch, 'x', SecondClaim, CurrentDateTime() + Minutes(1)), 'Own claim');
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Sent, 1);
        Commit();
        asserterror Ledger.MarkSent(Batch, 'x', SecondClaim, CurrentDateTime() + Minutes(1));
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Sent, 1);
        Finish();
    end;

    /// <summary>A record that is gone stops the batch before it is sent, and the run shows which one it was.</summary>
    [Test]
    procedure Resume_RecordIsGone()
    var
        Batch: Record "ODBC Write Batch ori";
        RunId: Guid;
        MissingId: Text;
    begin
        RunId := LoseAnswer(4, 2);
        Backdate(RunId, 1, 16);
        SetReplies(2);
        Fixture.Get(3);
        MissingId := Format(Fixture.SystemId, 0, 4);
        Fixture.Delete();
        Commit();
        asserterror RunMgt.Resume(RunId);
        Assert.IsTrue(GetLastErrorText().Contains(MissingId), GetLastErrorText());
        AssertCalls(0);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);
        Batch.Get(RunId, 2);
        Assert.IsTrue(Batch."Stop Reason".Contains(MissingId), Batch."Stop Reason");
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Running, 0);
        Finish();
    end;

    /// <summary>A new version of the mapping, or a source that points elsewhere, cannot send the rest of an old run.</summary>
    [Test]
    procedure Resume_MappingOrSourceHasChanged()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Source: Record "ODBC Source ori";
        RunId: Guid;
    begin
        RunId := LoseAnswer(4, 2);
        Backdate(RunId, 1, 16);
        Lib.ResetCatalogue();
        PublishColumns();
        Mapping.Get(Lib.MappingCode());
        Mapping.Description := 'Another version';
        Mapping.Modify();
        Release(2);
        SetReplies(2);
        asserterror RunMgt.Resume(RunId);
        AssertCalls(0);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);

        RunId := LoseAnswer(4, 2);
        Backdate(RunId, 1, 60);
        Source.Get(Lib.SourceCode());
        Source."Database Alias" := 'another-alias';
        Source.Modify();
        Commit();
        SetReplies(2);
        asserterror RunMgt.Resume(RunId);
        AssertCalls(0);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);
        Finish();
    end;

    /// <summary>A source that may not write refuses before the batch counts as sent.</summary>
    [Test]
    procedure Start_SourceMayNotWrite()
    var
        Source: Record "ODBC Source ori";
        RunId: Guid;
    begin
        Initialize(2, 2);
        RunId := CreateRun();
        Source.Get(Lib.SourceCode());
        Source."Writes Enabled" := false;
        Source.Modify();
        Commit();
        asserterror RunMgt.Start(RunId);
        AssertCalls(0);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Pending, 0);

        Initialize(2, 2);
        RunId := CreateRun();
        Source.Get(Lib.SourceCode());
        Source."Read Only" := true;
        Source.Modify();
        Commit();
        asserterror RunMgt.Start(RunId);
        Assert.IsTrue(GetLastErrorText().Contains(Lib.SourceCode()), GetLastErrorText());
        AssertCalls(0);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Pending, 0);
        Finish();
    end;

    /// <summary>The card waits, asks before it sends, sends only what is Pending, and answers in English and Icelandic.</summary>
    [Test]
    [HandlerFunctions('KeepMessage,AnswerQuestion')]
    procedure Card_Resume()
    var
        Card: TestPage "ODBC Write Run Card ori";
        English: List of [Text];
        Icelandic: List of [Text];
        Texts: List of [Text];
        RunId: Guid;
        Language: Integer;
        Original: Integer;
        Index: Integer;
    begin
        Original := GlobalLanguage();
        foreach Language in LanguageIds() do begin
            Clear(Texts);
            RunId := LoseAnswer(4, 2);
            SetReplies(2);
            GlobalLanguage(Language);
            Card.OpenView();
            Card.GoToKey(RunId);
            Assert.IsFalse(Card.Status.Editable(), 'Read-only');
            // Inside the wait the card does not even ask, and the message says until when.
            LastQuestion := '';
            Card.Resume.Invoke();
            Assert.AreEqual('', LastQuestion, 'No question');
            AssertCalls(0);
            Texts.Add(LastMessage);
            Backdate(RunId, 1, 16);
            ConfirmReply := false;
            Card.Resume.Invoke();
            Assert.IsTrue(LastQuestion.Contains('2') and LastQuestion.Contains('Customer'), LastQuestion);
            AssertCalls(0);
            ConfirmReply := true;
            Card.Resume.Invoke();
            AssertCalls(1);
            Texts.Add(LastQuestion);
            Texts.Add(LastMessage);
            Card.Batches.First();
            Assert.AreEqual('1', Card.Batches."Batch No.".Value(), 'Batch');
            Texts.Add(Card.Batches.Status.Value());
            Texts.Add(Card.Status.Caption());
            // Nothing is left to send, so there is no question.
            LastQuestion := '';
            Card.Resume.Invoke();
            Assert.AreEqual('', LastQuestion, 'No question without rows');
            Card.Close();
            AssertCalls(1);
            AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Unknown, 2);
            Commit();
            asserterror RunMgt.Start(RunId);
            Texts.Add(GetLastErrorText());
            GlobalLanguage(Original);
            if Language = 1033 then
                English := Texts
            else
                Icelandic := Texts;
        end;
        for Index := 1 to English.Count() do
            Assert.AreNotEqual(English.Get(Index), Icelandic.Get(Index), 'Translated');
        Finish();
    end;

    /// <summary>The list shows the run, and the card of a run that is not started has nothing to do.</summary>
    [Test]
    procedure List_ShowsRun()
    var
        Runs: TestPage "ODBC Write Runs ori";
        Card: TestPage "ODBC Write Run Card ori";
        RunId: Guid;
    begin
        Initialize(2, 2);
        RunId := CreateRun();
        Runs.OpenView();
        Runs.GoToKey(RunId);
        Assert.AreEqual(Lib.MappingCode(), Runs."Mapping Code".Value(), 'Mapping');
        Runs.Close();
        Card.OpenView();
        Card.GoToKey(RunId);
        Assert.IsFalse(Card.Resume.Enabled(), 'Resume');
        Card.Close();
        Finish();
    end;

    /// <summary>BIFROST ODBCWrt ori is enough for a whole run. BIFROST ODBCAdm ori reads runs and cannot change them.</summary>
    [Test]
    procedure Permissions_WriteUserAndAdministrator()
    var
        WriteRun: Record "ODBC Write Run ori";
        RunId: Guid;
    begin
        Initialize(4, 2);
        Commit();
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCWrt ori');
        LowerPermissions.AddPermissionSet('ODBC Write Test ori');
        RunId := CreateRun();
        Mock.Reset();
        Mock.FailRelay(true, 504);
        RunMgt.Start(RunId);
        SetReplies(2);
        RunMgt.Resume(RunId);
        AssertCalls(0);
        Backdate(RunId, 1, 16);
        RunMgt.Resume(RunId);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Unknown, 2);

        LowerPermissions.SetExactPermissionSet('BIFROST ODBCAdm ori');
        WriteRun.Get(RunId);
        WriteRun."Confirmed Rows" := 0;
        asserterror WriteRun.Modify();
        Assert.AreEqual('DB:ClientModifyDenied', GetLastErrorCode(), GetLastErrorText());
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCFull ori');
        Assert.IsFalse(WriteRun.ReadPermission(), 'Full does not read');
        LowerPermissions.SetOutsideO365Scope();
        Finish();
    end;

    /// <summary>Keeps the text of a message.</summary>
    /// <param name="Text">The message.</param>
    [MessageHandler]
    procedure KeepMessage(Text: Text[1024])
    begin
        LastMessage := Text;
    end;

    /// <summary>Keeps the question and answers it.</summary>
    /// <param name="Question">The question.</param>
    /// <param name="Reply">The answer that the test chose.</param>
    [ConfirmHandler]
    procedure AnswerQuestion(Question: Text[1024]; var Reply: Boolean)
    begin
        LastQuestion := Question;
        Reply := ConfirmReply;
    end;

    local procedure Initialize(RowCount: Integer; RowsPerBatch: Integer)
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        Source: Record "ODBC Source ori";
        Index: Integer;
    begin
        LowerPermissions.SetOutsideO365Scope();
        Finish();
        Lib.CreateFixture();
        ClientTypeStub.SetClientType(ClientType::Web);
        Source.Get(Lib.SourceCode());
        Source."Read Only" := false;
        BindSubscription(ClientTypeStub);
        Source.Validate("Writes Enabled", true);
        Source.Modify(true);
        UnbindSubscription(ClientTypeStub);
        MappingField.SetRange("Mapping Code", Lib.MappingCode());
        MappingField.DeleteAll();
        Lib.AddField(Lib.MappingCode(), Fixture.FieldNo("Entry No."), 'Entry', true);
        Lib.AddField(Lib.MappingCode(), Fixture.FieldNo("Text Value"), 'Name', false);
        Mapping.Get(Lib.MappingCode());
        Mapping."Source Table ID" := Database::"ODBC Write Fixture ori";
        Mapping.Modify();
        PublishColumns();
        Release(RowsPerBatch);
        for Index := 1 to RowCount do begin
            Fixture.Init();
            Fixture."Entry No." := Index;
            Clear(Fixture.SystemId);
            Fixture."Text Value" := 'T' + Format(Index, 0, 9);
            Fixture.Insert();
        end;
        Mock.Reset();
        Commit();
    end;

    local procedure PublishColumns()
    begin
        Lib.ClearCatalogue();
        Lib.AddColumn('Entry', 'int', 4, '');
        Lib.AddColumn('Name', 'nvarchar', 4096, 'nullable');
        Lib.AddIndexColumn(1, 'Entry');
    end;

    local procedure Release(RowsPerBatch: Integer)
    begin
        ReleaseCode(Lib.MappingCode(), RowsPerBatch);
    end;

    local procedure ReleaseCode(MappingCode: Code[20]; RowsPerBatch: Integer)
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingRelease: Codeunit "ODBC Mapping Release ori";
    begin
        Mapping.Get(MappingCode);
        Mapping."Rows per Batch" := RowsPerBatch;
        Mapping.Modify();
        ClientTypeStub.SetClientType(ClientType::Web);
        BindSubscription(ClientTypeStub);
        MappingRelease.Release(Mapping.Code);
        UnbindSubscription(ClientTypeStub);
        Commit();
    end;

    // The product commits, so the runs of the fixture mapping are removed here.
    local procedure Finish()
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
    begin
        WriteRun.SetFilter("Mapping Code", '%1|%2', Lib.MappingCode(), Lib.OtherMappingCode());
        if WriteRun.FindSet() then
            repeat
                Batch.SetRange("Run ID", WriteRun."Run ID");
                Batch.DeleteAll();
                BatchRecord.SetRange("Run ID", WriteRun."Run ID");
                BatchRecord.DeleteAll();
            until WriteRun.Next() = 0;
        WriteRun.DeleteAll();
        Fixture.Reset();
        Fixture.DeleteAll();
        Lib.Cleanup();
        Commit();
    end;

    local procedure CreateRun() RunId: Guid
    begin
        RunId := Ledger.CreateRun(Lib.MappingCode(), '', AllIds());
        Commit();
    end;

    // A started run whose first batch got no answer.
    local procedure LoseAnswer(RowCount: Integer; RowsPerBatch: Integer) RunId: Guid
    begin
        Initialize(RowCount, RowsPerBatch);
        RunId := CreateRun();
        Mock.Reset();
        Mock.Fail();
        RunMgt.Start(RunId);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
    end;

    local procedure AllIds() SystemIds: List of [Guid]
    var
        AllRows: Record "ODBC Write Fixture ori";
    begin
        if AllRows.FindSet() then
            repeat
                SystemIds.Add(AllRows.SystemId);
            until AllRows.Next() = 0;
    end;

    local procedure SetReplies(AffectedRows: Integer)
    begin
        Mock.Reset();
        Mock.SetReplyFor('MERGE INTO', '{"affectedRows":' + Format(AffectedRows, 0, 9) + '}');
    end;

    local procedure SetWait(WaitMinutes: Integer; TimeoutSeconds: Integer)
    var
        Source: Record "ODBC Source ori";
    begin
        Source.Get(Lib.SourceCode());
        Source."Outcome Wait (min)" := WaitMinutes;
        Source."Timeout (s)" := TimeoutSeconds;
        Source.Modify();
        Commit();
    end;

    local procedure Minutes(Number: Integer) Result: Duration
    begin
        Result := Number * 60000;
    end;

    local procedure Backdate(RunId: Guid; BatchNo: Integer; AgeInMinutes: Integer)
    begin
        BackdateSeconds(RunId, BatchNo, AgeInMinutes * 60);
    end;

    // The run was started and the batch was sent this long ago.
    local procedure BackdateSeconds(RunId: Guid; BatchNo: Integer; Seconds: Integer)
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        Age: Duration;
    begin
        Age := Seconds * 1000;
        Batch.Get(RunId, BatchNo);
        Batch."Sent At" := CurrentDateTime() - Age;
        Batch.Modify();
        WriteRun.Get(RunId);
        WriteRun."Started At" := Batch."Sent At";
        WriteRun.Modify();
        Commit();
        // The times as they are stored, which can differ by some milliseconds.
        SelectLatestVersion();
    end;

    // One attempt long ago that ended in this state.
    local procedure SetState(RunId: Guid; BatchNo: Integer; NewStatus: Enum "ODBC Write Batch Status ori")
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
    begin
        Batch.Get(RunId, BatchNo);
        Batch.Status := NewStatus;
        Batch.Attempts := 1;
        Batch.Modify();
        WriteRun.Get(RunId);
        WriteRun.Status := WriteRun.Status::Running;
        WriteRun.Modify();
        Backdate(RunId, BatchNo, 60);
    end;

    local procedure AssertParameters(Request: JsonObject; Expected: Text)
    var
        Actual: Text;
    begin
        Request.GetArray('parameters').WriteTo(Actual);
        Assert.AreEqual('[' + Expected + ']', Actual, 'Parameters');
    end;

    local procedure AssertCalls(Expected: Integer)
    var
        Request: JsonObject;
    begin
        Assert.AreEqual(Expected, Mock.GetRequest(Request), 'Calls');
    end;

    local procedure AssertBatch(RunId: Guid; BatchNo: Integer; Expected: Enum "ODBC Write Batch Status ori"; Attempts: Integer)
    var
        Batch: Record "ODBC Write Batch ori";
        BatchStatusLbl: Label 'Status of batch %1', Locked = true;
        BatchAttemptsLbl: Label 'Attempts of batch %1', Locked = true;
    begin
        Batch.Get(RunId, BatchNo);
        Assert.AreEqual(Expected, Batch.Status, StrSubstNo(BatchStatusLbl, BatchNo));
        Assert.AreEqual(Attempts, Batch.Attempts, StrSubstNo(BatchAttemptsLbl, BatchNo));
    end;

    local procedure AssertRun(RunId: Guid; Expected: Enum "ODBC Write Run Status ori"; ConfirmedRows: Integer)
    var
        WriteRun: Record "ODBC Write Run ori";
    begin
        WriteRun.Get(RunId);
        Assert.AreEqual(Expected, WriteRun.Status, 'Status of the run');
        Assert.AreEqual(ConfirmedRows, WriteRun."Confirmed Rows", 'Confirmed rows');
    end;

    local procedure StatusCodes() Codes: List of [Integer]
    begin
        Codes.AddRange(400, 413, 500, 503, 504);
    end;

    local procedure BothValues() Values: List of [Boolean]
    begin
        Values.AddRange(false, true);
    end;

    local procedure LanguageIds() Ids: List of [Integer]
    begin
        Ids.AddRange(1033, 1039);
    end;
}
