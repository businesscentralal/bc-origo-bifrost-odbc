namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Tests issue 127: the records of a write run, the states of a batch, finding out whether a batch arrived, and resume.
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
        Assert.AreEqual('write-alias|dbo|Customer|BifrostRunId|BifrostBatchNo', StrSubstNo('%1|%2|%3|%4|%5', WriteRun."Database Alias", WriteRun."External Schema", WriteRun."External Table", WriteRun."Run ID Column", WriteRun."Batch No. Column"), 'Target');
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

    /// <summary>AC1: the batch is committed as Sent before the call, so an error in the call cannot undo it.</summary>
    [Test]
    procedure AC1_SentIsCommittedBeforeTheCall()
    var
        Batch: Record "ODBC Write Batch ori";
        WriteSend: Codeunit "ODBC Write Send ori";
        RunId: Guid;
    begin
        Initialize(2, 2);
        RunId := CreateRun();
        Mock.Reset();
        Mock.Fail();
        Batch.Get(RunId, 1);
        asserterror WriteSend.Run(Batch);
        AssertCalls(1);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Sent, 1);
        Batch.Get(RunId, 1);
        Assert.AreNotEqual(0DT, Batch."Sent At", 'Sent at');
        Assert.AreEqual(64, StrLen(Batch."Content Hash"), 'Hash');
        Finish();
    end;

    /// <summary>AC1: a batch that a lost session left as Sent is treated as Unknown and is not sent again.</summary>
    [Test]
    procedure AC1_LeftSentIsTreatedAsUnknown()
    var
        Batch: Record "ODBC Write Batch ori";
        WriteSend: Codeunit "ODBC Write Send ori";
        RunId: Guid;
    begin
        Initialize(2, 2);
        RunId := CreateRun();
        Batch.Get(RunId, 1);
        Mock.Reset();
        Mock.Fail();
        asserterror WriteSend.Run(Batch);
        SetReplies(2, 0);
        // A batch that is already claimed cannot be claimed again.
        asserterror WriteSend.Run(Batch);
        AssertCalls(0);
        RunMgt.Resume(RunId);
        AssertCalls(1);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        SetReplies(2, 2);
        RunMgt.CheckOutcome(RunId);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Completed, 2);
        Finish();
    end;

    /// <summary>A success answer with the row count of the batch confirms it without reading the external table.</summary>
    [Test]
    procedure Start_AllConfirmed()
    var
        RunId: Guid;
    begin
        Initialize(4, 2);
        RunId := CreateRun();
        SetReplies(2, 0);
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

    /// <summary>AC2: no HTTP status proves anything. The batch is Unknown and the run stops.</summary>
    [Test]
    procedure AC2_HttpStatusIsUnknown()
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
            AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Unknown, 0);
            Batch.Get(RunId, 1);
            Assert.AreEqual('relayStatus', Batch."Failure Stage", 'Stage');
            Assert.AreEqual(HttpStatus, Batch."Failure HTTP Status", 'HTTP status');
            Assert.AreEqual(0DT, Batch."Settled At", 'Not settled');
            SetReplies(2, 0);
            RunMgt.Resume(RunId);
            AssertCalls(1);
            AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        end;
        Finish();
    end;

    /// <summary>AC2: the count of the marked rows decides, and only for the run and batch it was asked about.</summary>
    [Test]
    procedure AC2_CountDecides()
    begin
        AssertCountGives(2, false, Enum::"ODBC Write Batch Status ori"::Confirmed);
        AssertCountGives(1, true, Enum::"ODBC Write Batch Status ori"::Conflict);
        AssertCountGives(3, false, Enum::"ODBC Write Batch Status ori"::Conflict);
        AssertCountGives(0, false, Enum::"ODBC Write Batch Status ori"::Unknown);
        AssertCountGives(0, true, Enum::"ODBC Write Batch Status ori"::"Not Written");
        Finish();
    end;

    /// <summary>AC2: a count that fails or cannot be read leaves the batch Unknown, also after the wait.</summary>
    [Test]
    procedure AC2_UnreadableCountStaysUnknown()
    var
        RunId: Guid;
        Answer: Text;
    begin
        foreach Answer in '{"rows":[]}|{"rows":[{"row_count":null}]}|{"rows":[{"row_count":"none"}]}|{"rows":[{"row_count":-1}]}|{"rows":[{"other":0}]}|{"error":"no permission"}|{"affectedRows":0}'.Split('|') do begin
            RunId := LoseAnswer(2, 2);
            Backdate(RunId, 1, 60);
            Mock.Reset();
            Mock.SetReplyFor('COUNT(*)', Answer);
            RunMgt.CheckOutcome(RunId);
            AssertCalls(1);
            AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        end;
        Mock.Reset();
        Mock.Fail();
        RunMgt.CheckOutcome(RunId);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        Finish();
    end;

    /// <summary>AC2: the wait of the write source decides how long no rows prove nothing.</summary>
    [Test]
    procedure AC2_WaitOfTheSource()
    var
        Source: Record "ODBC Source ori";
        RunId: Guid;
    begin
        RunId := LoseAnswer(2, 2);
        SetWait(30);
        SetReplies(2, 0);
        Backdate(RunId, 1, 29);
        RunMgt.CheckOutcome(RunId);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        Assert.IsTrue(RunMgt.MayStillArrive(RunId), 'Inside the wait');
        Backdate(RunId, 1, 31);
        RunMgt.CheckOutcome(RunId);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::"Not Written", 1);
        Assert.IsFalse(RunMgt.MayStillArrive(RunId), 'After the wait');

        // A source from before the field existed can hold 0, which stands for 15.
        SetWait(0);
        Source.Get(Lib.SourceCode());
        Assert.AreEqual(15, Source.GetOutcomeWait(), 'Stored 0');
        Clear(Source);
        Source.Init();
        Assert.AreEqual(15, Source."Outcome Wait (min)", 'New source');
        Assert.AreEqual(Source.Purpose::Read, Source.Purpose, 'Purpose');
        Assert.IsFalse(Source."Writes Enabled", 'Writes enabled');
        Finish();
    end;

    /// <summary>AC2: a success answer with another count proves nothing, so the external table is read at once.</summary>
    [Test]
    procedure AC2_SuccessWithAnotherCount()
    var
        Batch: Record "ODBC Write Batch ori";
        RunId: Guid;
    begin
        Initialize(2, 2);
        RunId := CreateRun();
        SetReplies(0, 2);
        RunMgt.Start(RunId);
        AssertCalls(2);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);

        Initialize(2, 2);
        RunId := CreateRun();
        SetReplies(5, 0);
        RunMgt.Start(RunId);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        Batch.Get(RunId, 1);
        Assert.AreEqual(5, Batch."Affected Rows", 'Affected rows');
        Finish();
    end;

    /// <summary>A batch that never reached the agent is Not written once the count proves it, and Failed after three attempts.</summary>
    [Test]
    procedure NotSent_ThreeAttemptsThenFailed()
    var
        RunId: Guid;
    begin
        Initialize(4, 2);
        RunId := CreateRun();
        Mock.Reset();
        Mock.FailRelay(false, 0);
        RunMgt.Start(RunId);
        AssertCalls(1);
        AssertProvenNotSent(RunId, 1, Enum::"ODBC Write Batch Status ori"::"Not Written");
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Running, 0);

        Mock.Reset();
        Mock.FailRelay(false, 0);
        RunMgt.Resume(RunId);
        AssertCalls(1);
        AssertProvenNotSent(RunId, 2, Enum::"ODBC Write Batch Status ori"::"Not Written");

        Mock.Reset();
        Mock.FailRelay(false, 0);
        RunMgt.Resume(RunId);
        AssertCalls(1);
        AssertProvenNotSent(RunId, 3, Enum::"ODBC Write Batch Status ori"::Failed);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Failed, 0);

        // A failed batch is never sent again. The batches after it are.
        SetReplies(2, 0);
        RunMgt.Resume(RunId);
        AssertCalls(1);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Failed, 3);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Failed, 2);
        Finish();
    end;

    /// <summary>AC2: the transport reports a timeout as relaySend too, so relaySend is always Unknown and Resume waits.</summary>
    [Test]
    procedure AC2_TimeoutIsNotProofOfNotSent()
    var
        Batch: Record "ODBC Write Batch ori";
        RunId: Guid;
    begin
        Initialize(4, 2);
        RunId := CreateRun();
        Mock.Reset();
        Mock.FailRelay(false, 0);
        RunMgt.Start(RunId);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        Batch.Get(RunId, 1);
        Assert.AreEqual('relaySend', Batch."Failure Stage", 'Stage');

        // Inside the wait only the count goes out, and no batch.
        SetReplies(2, 0);
        RunMgt.Resume(RunId);
        AssertCalls(1);
        AssertCountRequest(RunId, 1);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);
        Finish();
    end;

    /// <summary>AC3: nothing is sent while a batch may still arrive. After that the batch goes out with its own number and current values.</summary>
    [Test]
    procedure AC3_ResumeSendsOnlyProvenNotWritten()
    var
        Request: JsonObject;
        RunId: Guid;
    begin
        RunId := LoseAnswer(4, 2);
        SetReplies(2, 0);
        RunMgt.Resume(RunId);
        // Only the count was sent, and batch 2 waits although it is pending.
        AssertCalls(1);
        AssertCountRequest(RunId, 1);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);
        Assert.AreEqual(2, RunMgt.RowsToSend(RunId), 'Rows of batch 2');

        Fixture.Get(1);
        Fixture."Text Value" := 'changed';
        Fixture.Modify();
        Backdate(RunId, 1, 16);
        Mock.Reset();
        Mock.SetReplyFor('COUNT(*)', '{"rows":[{"row_count":0}]}');
        Mock.SetReplyFor('MERGE INTO', '{"error":"stop after the first"}');
        RunMgt.Resume(RunId);
        Assert.AreEqual(2, Mock.GetRequest(Request), 'One count and one batch');
        AssertParameters(Request, RunId, '1,1,"changed",2,"T2"');
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 2);

        Backdate(RunId, 1, 16);
        SetReplies(2, 0);
        RunMgt.Resume(RunId);
        Assert.AreEqual(3, Mock.GetRequest(Request), 'One count and both batches');
        AssertParameters(Request, RunId, '2,3,"T3",4,"T4"');
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Confirmed, 3);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Completed, 4);
        Finish();
    end;

    /// <summary>AC3: Resume never sends a batch that is Confirmed, Unknown, in Conflict or Failed.</summary>
    [Test]
    procedure AC3_ResumeSkipsEveryOtherState()
    var
        Request: JsonObject;
        RunId: Guid;
    begin
        Initialize(10, 2);
        RunId := CreateRun();
        SetState(RunId, 1, Enum::"ODBC Write Batch Status ori"::Confirmed);
        SetState(RunId, 2, Enum::"ODBC Write Batch Status ori"::Unknown);
        SetState(RunId, 3, Enum::"ODBC Write Batch Status ori"::Conflict);
        SetState(RunId, 4, Enum::"ODBC Write Batch Status ori"::Failed);
        Mock.Reset();
        Mock.SetReplyFor('COUNT(*)', '{"error":"no permission"}');
        Mock.SetReplyFor('MERGE INTO', '{"affectedRows":2}');
        RunMgt.Resume(RunId);
        Assert.AreEqual(2, Mock.GetRequest(Request), 'One count and one batch');
        AssertParameters(Request, RunId, '5,9,"T9",10,"T10"');
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
        AssertBatch(RunId, 3, Enum::"ODBC Write Batch Status ori"::Conflict, 1);
        AssertBatch(RunId, 4, Enum::"ODBC Write Batch Status ori"::Failed, 1);
        AssertBatch(RunId, 5, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Unknown, 4);
        Finish();
    end;

    /// <summary>AC3: the same batch sent twice carries the same marks and keys, gives the same count and has one row in the ledger.</summary>
    [Test]
    procedure AC3_SameBatchTwice()
    var
        Batch: Record "ODBC Write Batch ori";
        WriteSend: Codeunit "ODBC Write Send ori";
        First: JsonObject;
        Second: JsonObject;
        RunId: Guid;
        FirstText: Text;
        SecondText: Text;
        FirstHash: Text;
    begin
        Initialize(2, 2);
        RunId := CreateRun();
        SetReplies(2, 2);
        Batch.Get(RunId, 1);
        WriteSend.Run(Batch);
        Commit();
        Mock.GetRequest(First);
        FirstHash := Batch."Content Hash";
        // As if the outcome had been judged wrongly: the statement itself must not add rows.
        SetState(RunId, 1, Enum::"ODBC Write Batch Status ori"::"Not Written");
        Batch.Get(RunId, 1);
        WriteSend.Run(Batch);
        Commit();
        Assert.AreEqual(2, Mock.GetRequest(Second), 'Sent twice');
        First.WriteTo(FirstText);
        Second.WriteTo(SecondText);
        Assert.AreEqual(FirstText, SecondText, 'Same request');
        Assert.IsTrue(Second.GetText('query').StartsWith('MERGE INTO '), 'Upsert on the key');
        Assert.AreEqual(FirstHash, Batch."Content Hash", 'Same hash');
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Confirmed, 2);
        Assert.AreEqual(2, Batch."Affected Rows", 'Affected rows');
        Batch.SetRange("Run ID", RunId);
        Assert.AreEqual(1, Batch.Count(), 'Ledger rows');
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Completed, 2);
        Finish();
    end;

    /// <summary>A record that is gone stops the batch, and the run shows which one it was.</summary>
    [Test]
    procedure Resume_RecordIsGone()
    var
        Batch: Record "ODBC Write Batch ori";
        RunId: Guid;
        MissingId: Text;
    begin
        RunId := LoseAnswer(2, 2);
        Backdate(RunId, 1, 16);
        SetReplies(2, 0);
        Fixture.Get(2);
        MissingId := Format(Fixture.SystemId, 0, 4);
        Fixture.Delete();
        Commit();
        asserterror RunMgt.Resume(RunId);
        Assert.IsTrue(GetLastErrorText().Contains(MissingId), GetLastErrorText());
        AssertCalls(1);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::"Not Written", 1);
        Batch.Get(RunId, 1);
        Assert.IsTrue(Batch."Stop Reason".Contains(MissingId), Batch."Stop Reason");
        Finish();
    end;

    /// <summary>A new version of the mapping cannot send the rest of an old run, but the outcome is still found in the old table.</summary>
    [Test]
    procedure Resume_MappingHasChanged()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Request: JsonObject;
        RunId: Guid;
    begin
        RunId := LoseAnswer(4, 2);
        Lib.ResetCatalogue();
        PublishColumns();
        Mapping.Get(Lib.MappingCode());
        Mapping.Description := 'Another version';
        Mapping.Modify();
        Release(2);
        SetReplies(2, 2);
        asserterror RunMgt.Resume(RunId);
        Assert.AreEqual(1, Mock.GetRequest(Request), 'Only the count');
        Assert.IsTrue(Request.GetText('query').Contains('FROM [dbo].[Customer] '), 'Table of the run');
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Confirmed, 1);
        AssertBatch(RunId, 2, Enum::"ODBC Write Batch Status ori"::Pending, 0);
        Finish();
    end;

    /// <summary>AC2: a source that points at another database cannot prove anything about this run.</summary>
    [Test]
    procedure AC2_SourcePointsElsewhere()
    var
        Source: Record "ODBC Source ori";
        RunId: Guid;
    begin
        RunId := LoseAnswer(2, 2);
        Backdate(RunId, 1, 60);
        Source.Get(Lib.SourceCode());
        Source."Database Alias" := 'another-alias';
        Source.Modify();
        SetReplies(2, 0);
        RunMgt.CheckOutcome(RunId);
        AssertCalls(0);
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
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

    /// <summary>The card checks the outcome, asks before it sends, and answers in English and Icelandic.</summary>
    [Test]
    [HandlerFunctions('KeepMessage,AnswerQuestion')]
    procedure Card_CheckOutcomeAndResume()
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
            SetReplies(2, 0);
            GlobalLanguage(Language);
            Card.OpenView();
            Card.GoToKey(RunId);
            Assert.IsFalse(Card.Status.Editable(), 'Read-only');
            Assert.IsTrue(Card.CheckOutcome.Enabled(), 'Check outcome');
            Card.CheckOutcome.Invoke();
            AssertCalls(1);
            Texts.Add(LastMessage);
            // Inside the wait the card does not even ask.
            LastQuestion := '';
            Card.Resume.Invoke();
            Assert.AreEqual('', LastQuestion, 'No question');
            AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, 1);
            Backdate(RunId, 1, 16);
            ConfirmReply := false;
            Card.Resume.Invoke();
            Assert.IsTrue(LastQuestion.Contains('4') and LastQuestion.Contains('Customer'), LastQuestion);
            AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::"Not Written", 1);
            ConfirmReply := true;
            Card.Resume.Invoke();
            Texts.Add(LastQuestion);
            Texts.Add(LastMessage);
            Card.Batches.First();
            Assert.AreEqual('1', Card.Batches."Batch No.".Value(), 'Batch');
            Texts.Add(Card.Batches.Status.Value());
            Texts.Add(Card.Status.Caption());
            Card.Close();
            AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Completed, 4);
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
        Assert.IsFalse(Card.CheckOutcome.Enabled(), 'Check outcome');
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
        SetReplies(2, 2);
        RunMgt.Resume(RunId);
        AssertRun(RunId, Enum::"ODBC Write Run Status ori"::Completed, 4);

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
        Lib.AddColumn('BifrostRunId', 'uniqueidentifier', 16, 'nullable');
        Lib.AddColumn('BifrostBatchNo', 'int', 4, 'nullable');
        Lib.AddIndexColumn(1, 'Entry');
    end;

    local procedure Release(RowsPerBatch: Integer)
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingRelease: Codeunit "ODBC Mapping Release ori";
    begin
        Mapping.Get(Lib.MappingCode());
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
        WriteRun.SetRange("Mapping Code", Lib.MappingCode());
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

    local procedure SetReplies(AffectedRows: Integer; CountedRows: Integer)
    begin
        Mock.Reset();
        Mock.SetReplyFor('MERGE INTO', '{"affectedRows":' + Format(AffectedRows, 0, 9) + '}');
        Mock.SetReplyFor('COUNT(*)', '{"rows":[{"row_count":' + Format(CountedRows, 0, 9) + '}]}');
    end;

    local procedure SetWait(Minutes: Integer)
    var
        Source: Record "ODBC Source ori";
    begin
        Source.Get(Lib.SourceCode());
        Source."Outcome Wait (min)" := Minutes;
        Source.Modify();
        Commit();
    end;

    local procedure Backdate(RunId: Guid; BatchNo: Integer; Minutes: Integer)
    var
        Batch: Record "ODBC Write Batch ori";
        Age: Duration;
    begin
        Age := Minutes * 60000;
        Batch.Get(RunId, BatchNo);
        Batch."Sent At" := CurrentDateTime() - Age;
        Batch.Modify();
        Commit();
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

    local procedure AssertCountGives(CountedRows: Integer; AfterWait: Boolean; Expected: Enum "ODBC Write Batch Status ori")
    var
        RunId: Guid;
    begin
        RunId := LoseAnswer(2, 2);
        if AfterWait then
            Backdate(RunId, 1, 16);
        SetReplies(2, CountedRows);
        RunMgt.CheckOutcome(RunId);
        AssertCalls(1);
        AssertCountRequest(RunId, 1);
        AssertBatch(RunId, 1, Expected, 1);
    end;

    // Batch 1 is Unknown after the failed send. After the wait, a count of 0 settles it.
    local procedure AssertProvenNotSent(RunId: Guid; Attempts: Integer; Expected: Enum "ODBC Write Batch Status ori")
    begin
        AssertBatch(RunId, 1, Enum::"ODBC Write Batch Status ori"::Unknown, Attempts);
        Backdate(RunId, 1, 16);
        SetReplies(2, 0);
        RunMgt.CheckOutcome(RunId);
        AssertCalls(1);
        AssertCountRequest(RunId, 1);
        AssertBatch(RunId, 1, Expected, Attempts);
    end;

    local procedure AssertCountRequest(RunId: Guid; BatchNo: Integer)
    var
        Request: JsonObject;
    begin
        Mock.GetRequest(Request);
        Assert.AreEqual('SELECT COUNT(*) AS row_count FROM [dbo].[Customer] WHERE [BifrostRunId] = CAST(? AS uniqueidentifier) AND [BifrostBatchNo] = CAST(? AS int)', Request.GetText('query'), 'Count');
        Assert.IsTrue(Request.GetBoolean('readOnly'), 'Sent as a read');
        AssertParameters(Request, RunId, Format(BatchNo, 0, 9));
    end;

    // Expected is everything after the run ID.
    local procedure AssertParameters(Request: JsonObject; RunId: Guid; Expected: Text)
    var
        Actual: Text;
    begin
        Request.GetArray('parameters').WriteTo(Actual);
        Assert.AreEqual('["' + Format(RunId, 0, 9) + '",' + Expected + ']', Actual, 'Parameters');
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
    begin
        Batch.Get(RunId, BatchNo);
        Assert.AreEqual(Expected, Batch.Status, StrSubstNo('Status of batch %1', BatchNo));
        Assert.AreEqual(Attempts, Batch.Attempts, StrSubstNo('Attempts of batch %1', BatchNo));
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

    local procedure LanguageIds() Ids: List of [Integer]
    begin
        Ids.AddRange(1033, 1039);
    end;
}
