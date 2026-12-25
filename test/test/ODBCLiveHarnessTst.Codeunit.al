namespace Origo.Bifrost.ODBC.Test;

using Microsoft.Sales.Customer;
using Origo.Bifrost.ODBC;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Issue 141: the live test harness on the mock transport. No test makes a live call.</summary>
codeunit 98193 "ODBC Live Harness Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Harness: Codeunit "ODBC Live Harness ori";
        Mock: Codeunit "ODBC Mock Transport ori";
        ClientTypeStub: Codeunit "ODBC Client Type Stub ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Assert: Codeunit "Library Assert";
        AgentStopped: Boolean;

    [Test]
    procedure AC3_AC5_SevenCasesPassAndCleanupLeavesZero()
    var
        Result: Record "ODBC Live Result ori";
        CaseNo: Integer;
    begin
        Initialize();
        Harness.Prepare();
        ClientTypeStub.SetClientType(ClientType::Web);
        BindSubscription(ClientTypeStub);
        Harness.RunAll();
        Harness.RunCase(2);
        Assert.AreEqual(2, CountOutcome(Result.Outcome::Waiting), 'Cases 2 and 4 wait');
        Harness.ContinueWaiting();
        UnbindSubscription(ClientTypeStub);
        for CaseNo := 1 to 7 do begin
            Result.Get(CaseNo);
            Assert.AreEqual(Format(Result.Outcome::Pass), Format(Result.Outcome), Result.Description + ': ' + Result.Note + ' ' + Result."Batch States" + ' ' + Result.Comparison);
            Assert.AreEqual('mock', Result.Mode, 'Mode');
            Assert.AreEqual('not applicable (mock)', Result."Agent Version", 'Agent version');
        end;
        AssertClean();
        Assert.IsTrue(Harness.ExportText().Contains('| b: 1,000 rows to table A2 | Pass |'), 'Export');
    end;

    [Test]
    procedure AC1_LostAnswerStatesAndOneSend()
    var
        Result: Record "ODBC Live Result ori";
    begin
        Initialize();
        StartHarness();
        Harness.RunCase(1);
        Result.Get(1);
        Assert.AreEqual('Unknown -> Confirmed, sends 1', Result."Batch States", Result.Note);
        Assert.AreEqual(Format(Result.Outcome::Pass), Format(Result.Outcome), Result.Note);
        AssertCleanAfterCleanup();
    end;

    [Test]
    procedure AC2_SameBatchTwiceIsResetByTheHarness()
    var
        Result: Record "ODBC Live Result ori";
    begin
        Initialize();
        StartHarness();
        Harness.RunCase(3);
        Result.Get(3);
        Assert.AreEqual('Confirmed -> Not Written (reset by the harness) -> Confirmed, sends 2', Result."Batch States", Result.Note);
        Assert.AreEqual(Format(Result.Outcome::Pass), Format(Result.Outcome), Result.Note);
        AssertCleanAfterCleanup();
    end;

    [Test]
    procedure AC4_Case2NotWrittenThenConfirmed()
    var
        Result: Record "ODBC Live Result ori";
    begin
        Initialize();
        StartHarness();
        Harness.RunCase(2);
        Result.Get(2);
        Assert.AreEqual(Format(Result.Outcome::Waiting), Format(Result.Outcome), Result.Note);
        Harness.ContinueWaiting();
        Result.Get(2);
        Assert.AreEqual('Unknown -> Not Written -> Confirmed, sends 2', Result."Batch States", Result.Note);
        Assert.AreEqual(Format(Result.Outcome::Pass), Format(Result.Outcome), Result.Note);
        AssertCleanAfterCleanup();
    end;

    [Test]
    procedure AC4_Case4NeverConfirmed()
    var
        Result: Record "ODBC Live Result ori";
    begin
        Initialize();
        StartHarness();
        Harness.RunCase(4);
        Harness.ContinueWaiting();
        Result.Get(4);
        Assert.AreEqual('Unknown -> Not Written', Result."Batch States", Result.Note);
        Assert.AreEqual(Format(Result.Outcome::Pass), Format(Result.Outcome), Result.Note);
        AssertCleanAfterCleanup();
    end;

    [Test]
    procedure AC4_Case5OldSourcesRefused()
    var
        Result: Record "ODBC Live Result ori";
    begin
        Initialize();
        StartHarness();
        Harness.RunCase(5);
        Result.Get(5);
        Assert.AreEqual(Format(Result.Outcome::Pass), Format(Result.Outcome), Result.Note);
        Assert.IsTrue(Result.Note.Contains('XW8P: refused. XW8Q: refused.'), Result.Note);
        AssertCleanAfterCleanup();
    end;

    [Test]
    procedure AC3_FailedCaseKeepsDataUntilCleanup()
    var
        Result: Record "ODBC Live Result ori";
        Customer: Record Customer;
    begin
        Initialize();
        StartHarness();
        // The records of case 1 are gone, so the case fails with an error.
        Customer.Get('XW810001');
        Customer.Delete(false);
        Harness.RunCase(1);
        Result.Get(1);
        Assert.AreEqual(Format(Result.Outcome::Fail), Format(Result.Outcome), Result.Note);
        asserterror Harness.Prepare();
        Assert.ExpectedError('exist from an earlier run');
        AssertCleanAfterCleanup();
    end;

    [Test]
    procedure AC3_TestedResultsAreKeptUntilCleared()
    var
        Result: Record "ODBC Live Result ori";
    begin
        Initialize();
        StartHarness();
        Harness.RunCase(1);
        AssertCleanAfterCleanup();

        asserterror Harness.Prepare();
        Assert.ExpectedError('choose Clear results first');
        Result.Get(1);
        Assert.AreEqual(Format(Result.Outcome::Pass), Format(Result.Outcome), Result.Note);
        Harness.ClearResults();
        Harness.Prepare();
        AssertCleanAfterCleanup();
    end;

    [Test]
    [HandlerFunctions('AgentStopHandler')]
    procedure AC4_Case2LiveCountsBeforeTheAgentStops()
    var
        Setup: Record "ODBC Live Setup ori";
        Result: Record "ODBC Live Result ori";
        Batch: Record "ODBC Write Batch ori";
    begin
        Initialize();
        StartHarness();
        // The order of a live run, with the mock answering for the agent.
        Setup.Get('');
        Setup."Live Run" := true;
        Setup.Modify();
        Commit();
        Mock.SetReplyFor('w8_total', '{"columns":["w8_total"],"rows":[{"w8_total":0}]}');
        Mock.SetReplyFor('w8_run', '{"columns":["w8_run"],"rows":[{"w8_run":0}]}');

        AgentStopped := false;
        Harness.RunCase(2);
        Result.Get(2);
        Assert.AreEqual(Format(Result.Outcome::"Not run"), Format(Result.Outcome), Result.Note);
        Assert.AreEqual('0', Result."External Total Before", 'The counts are taken before the question.');
        Batch.Get(Result."Run ID", 1);
        Assert.AreEqual(0, Batch.Attempts, 'Nothing is sent before the agent is stopped.');

        AgentStopped := true;
        Harness.RunCase(2);
        Result.Get(2);
        Assert.AreEqual(Format(Result.Outcome::Waiting), Format(Result.Outcome), Result.Note);
        Assert.AreEqual('Unknown', Result."Batch States", Result.Note);
        AssertCleanAfterCleanup();
    end;

    [ConfirmHandler]
    procedure AgentStopHandler(Question: Text[1024]; var Reply: Boolean)
    begin
        Assert.ExpectedMessage('Stop the agent now', Question);
        // Only from here on the agent does not answer.
        if AgentStopped then
            Mock.FailRelay(false, 0);
        Reply := AgentStopped;
    end;

    [Test]
    procedure AC5_InputsAndKeysAreRequired()
    var
        Setup: Record "ODBC Live Setup ori";
        Source: Record "ODBC Source ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
    begin
        Initialize();
        Harness.GetSetup();
        Commit();
        Setup.Get('');
        Setup."Live Run" := true;
        Setup.Modify();
        asserterror Harness.Prepare();
        Assert.ExpectedError('Fill in the field Relay connection code.');
        Setup.Get('');
        Setup."Live Run" := false;
        Setup."Read Alias" := 'W8-WRITE';
        Setup."Write Alias" := 'w8-write';
        Setup.Modify();
        asserterror Harness.Prepare();
        Assert.ExpectedError('The read alias must differ');
        asserterror Harness.RunCase(1);
        Assert.ExpectedError('Choose Start first.');
        Initialize();
        Harness.Prepare();
        Source.Get('XW8O');
        SecretMgt.DeleteSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::EnvelopeKey);
        Commit();
        asserterror Harness.Start();
        Assert.ExpectedError('XW8O has no agent encryption key');
        AssertCleanAfterCleanup();
    end;

    [Test]
    procedure AC5_LiveRunNeedsBothOldSourcesBeforeAnyData()
    var
        Setup: Record "ODBC Live Setup ori";
        Mapping: Record "ODBC Write Mapping ori";
        Request: JsonObject;
    begin
        Initialize();
        // Prepare refuses each missing or unusable old source.
        AssertLivePrepareRefused('', '', 'Fill in the field Old source with Read only set.');
        AssertLivePrepareRefused('W8OLD1', '', 'The old source W8OLD1 does not exist.');
        AssertLivePrepareRefused('XW8W', '', 'must not start with XW8');
        InsertOldSource('W8OLD1');
        AssertLivePrepareRefused('W8OLD1', '', 'Fill in the field Old source with Read only cleared.');
        InsertOldSource('W8OLD1');
        AssertLivePrepareRefused('W8OLD1', 'W8OLD2', 'The old source W8OLD2 does not exist.');
        InsertOldSource('W8OLD1');
        AssertLivePrepareRefused('W8OLD1', 'W8OLD1', 'must be different sources');
        // With both sources in place the check goes on to the next input.
        InsertOldSource('W8OLD1');
        InsertOldSource('W8OLD2');
        AssertLivePrepareRefused('W8OLD1', 'W8OLD2', 'Fill in the field Write alias.');

        // Start checks again, before it calls the source or releases a mapping.
        Harness.Prepare();
        Mock.Reset();
        SetLiveInputs('W8OLD1', 'W8OLD2');
        Commit();
        asserterror Harness.Start();
        Assert.ExpectedError('The old source W8OLD1 does not exist.');
        Assert.AreEqual(0, Mock.GetRequest(Request), 'Nothing sent');
        Mapping.SetFilter(Code, 'XW8*');
        Assert.RecordIsEmpty(Mapping);
        Setup.Get('');
        Assert.IsFalse(Setup.Released, 'Released');
        AssertCleanAfterCleanup();
    end;

    [Test]
    procedure AC5_StartCanBeRepeatedAfterAPartialRelease()
    var
        Setup: Record "ODBC Live Setup ori";
        Mapping: Record "ODBC Write Mapping ori";
        Result: Record "ODBC Live Result ori";
    begin
        Initialize();
        StartHarness();
        // The state after a Start that stopped on a later mapping: some mappings are stored, Released is not set.
        Mapping.SetRange(Code, 'XW8B');
        Mapping.DeleteAll(true);
        Setup.Get('');
        Setup.Released := false;
        Setup.Modify();
        Commit();

        ClientTypeStub.SetClientType(ClientType::Web);
        BindSubscription(ClientTypeStub);
        Harness.Start();
        UnbindSubscription(ClientTypeStub);
        Mapping.Reset();
        Mapping.SetFilter(Code, 'XW8*');
        Mapping.SetRange(Status, Mapping.Status::Released);
        Assert.AreEqual(5, Mapping.Count(), 'Released mappings');
        Harness.RunCase(1);
        Result.Get(1);
        Assert.AreEqual(Format(Result.Outcome::Pass), Format(Result.Outcome), Result.Note);
        AssertCleanAfterCleanup();
    end;

    [Test]
    procedure AC4_WaitingCaseSurvivesAFailedContinue()
    var
        Setup: Record "ODBC Live Setup ori";
        Result: Record "ODBC Live Result ori";
        Batch: Record "ODBC Write Batch ori";
    begin
        Initialize();
        StartHarness();
        Harness.RunCase(2);
        Result.Get(2);
        // The outcome wait is over, but the agent still does not answer. Live run keeps the scripted relay failure.
        Batch.Get(Result."Run ID", 1);
        Batch."Sent At" := CurrentDateTime() - 24 * 60 * 60 * 1000;
        Batch.Modify();
        Setup.Get('');
        Setup."Live Run" := true;
        Setup.Modify();
        Commit();
        Harness.ContinueWaiting();
        Result.Get(2);
        Assert.AreEqual(Format(Result.Outcome::Waiting), Format(Result.Outcome), Result.Note);
        Assert.IsFalse(Result.Note.Contains('Wait until the outcome wait'), Result.Note);

        Setup.Get('');
        Setup."Live Run" := false;
        Setup.Modify();
        Commit();
        Harness.ContinueWaiting();
        Result.Get(2);
        Assert.AreEqual(Format(Result.Outcome::Pass), Format(Result.Outcome), Result.Note);
        AssertCleanAfterCleanup();
    end;

    [Test]
    procedure AC1_TransportRefusesOtherSourcesAndRunsRestricted()
    var
        Source: Record "ODBC Source ori";
        Client: Codeunit "ODBC Client ori";
        LostAnswer: Codeunit "ODBC Lost Answer ori";
        Parameters: JsonArray;
        Request: JsonObject;
        Response: JsonObject;
    begin
        Initialize();
        Mock.Reset();
        Source.Code := 'OTHER';
        Source.Transport := Source.Transport::"Harness Lost Mock";
        asserterror LostAnswer.Send(Source, 'Execute', Request, Response);
        Assert.ExpectedError('serves only sources of the live test harness');
        Assert.AreEqual(0, Mock.GetRequest(Request), 'Nothing sent');
        StartHarness();
        Mock.Reset();
        Mock.SetReplyFor('MERGE INTO', '{"affectedRows":1}');
        Commit();
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCWrt ori');
        LowerPermissions.AddPermissionSet('ODBC Write Test ori');
        asserterror Client.Execute('XW8L', 'MERGE INTO [dbo].[w8_a] AS t', Parameters);
        LowerPermissions.SetOutsideO365Scope();
        Assert.IsTrue(LostAnswer.WasDropped(), 'The answer arrived and was thrown away: ' + GetLastErrorText());
        AssertCleanAfterCleanup();
    end;

    local procedure Initialize()
    var
        Setup: Record "ODBC Live Setup ori";
    begin
        LowerPermissions.SetOutsideO365Scope();
        // A failed test leaves the stub bound.
        if UnbindSubscription(ClientTypeStub) then;
        Mock.Reset();
        Harness.Cleanup();
        Harness.ClearResults();
        Setup.DeleteAll();
        Commit();
    end;

    // The error rolls back the inputs and the old sources of the call.
    local procedure AssertLivePrepareRefused(OldSource1: Code[20]; OldSource2: Code[20]; ExpectedError: Text)
    begin
        SetLiveInputs(OldSource1, OldSource2);
        asserterror Harness.Prepare();
        Assert.ExpectedError(ExpectedError);
        AssertClean();
    end;

    local procedure SetLiveInputs(OldSource1: Code[20]; OldSource2: Code[20])
    var
        Setup: Record "ODBC Live Setup ori";
    begin
        Harness.GetSetup();
        Setup.Get('');
        Setup."Live Run" := true;
        Setup."Relay Connection Code" := 'W8RELAY';
        Setup."ODBC Commit" := 'test';
        Setup."Agent Version" := 'test';
        Setup."Old Source 1" := OldSource1;
        Setup."Old Source 2" := OldSource2;
        Setup.Modify();
    end;

    local procedure InsertOldSource(SourceCode: Code[20])
    var
        Source: Record "ODBC Source ori";
    begin
        Source.Init();
        Source.Code := SourceCode;
        Source.Insert();
    end;

    local procedure StartHarness()
    begin
        Harness.Prepare();
        ClientTypeStub.SetClientType(ClientType::Web);
        BindSubscription(ClientTypeStub);
        Harness.Start();
        UnbindSubscription(ClientTypeStub);
    end;

    local procedure CountOutcome(Outcome: Option): Integer
    var
        Result: Record "ODBC Live Result ori";
    begin
        Result.SetRange(Outcome, Outcome);
        exit(Result.Count());
    end;

    local procedure AssertCleanAfterCleanup()
    begin
        Harness.Cleanup();
        AssertClean();
    end;

    local procedure AssertClean()
    begin
        Assert.AreEqual('customers 0, sources 0, mappings 0, mapping fields 0, runs 0, batches 0, batch records 0, relay connections 0', Harness.CountText(), 'Test records');
    end;
}
