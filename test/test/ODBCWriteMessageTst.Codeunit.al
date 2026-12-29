namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Issue 129: ODBC.Write.Run, ODBC.WriteRun.Get and ODBC.WriteRun.Resume. Own fixture rows and the mock transport only.
/// Tests commit, because the product does, and remove their own runs.
/// </summary>
codeunit 98184 "ODBC Write Message Tst ori"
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

    /// <summary>AC2: preview, run and get answer JSON with the run ID, both states and the remaining count.</summary>
    [Test]
    procedure AC2_RunAndGet()
    begin
        VerifyRunAndGet(1033);
    end;

    /// <summary>AC2 in is-IS. runStatus stays English.</summary>
    [Test]
    procedure AC2_RunAndGet_1039()
    begin
        VerifyRunAndGet(1039);
    end;

    /// <summary>AC1: expectedCount is required also when Bifrost Setup makes confirmation optional.</summary>
    [Test]
    procedure AC1_ExpectedCountAlwaysRequired()
    var
        PreviewId: Text;
        Response: JsonObject;
    begin
        Initialize(3, 100);
        RequireConfirm(false);
        PreviewId := NewPreview();
        Response := Send(0, '{"previewId":"' + PreviewId + '"}');
        AssertRefusal(Response, 'MissingParameter');
        AssertNothingSent();
        Response := Send(0, '{"previewId":"' + PreviewId + '","expectedCount":2}');
        AssertRefusal(Response, 'ConfirmationMismatch');
        Response := Send(0, '{"previewId":"' + PreviewId + '","expectedCount":"x"}');
        AssertRefusal(Response, 'InvalidParameterFormat');
        AssertNothingSent();
        // A refusal does not use up the preview.
        SetReplies(3);
        Response := Run(PreviewId, 3);
        Assert.AreEqual('Success', Response.GetText('status'), Text(Response));
        RequireConfirm(true);
        Finish();
    end;

    /// <summary>No type accepts SQL, a table or a column, and Run refuses Omit Commit.</summary>
    [Test]
    procedure Refuses_UnknownParametersAndOmitCommit()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Exec: Codeunit "ODBC Write Exec Probe ori";
        Name: Text;
        PreviewId: Text;
        Response: JsonObject;
        Names: List of [Text];
    begin
        Initialize(2, 100);
        PreviewId := NewPreview();
        Names.Add('sql');
        Names.Add('table');
        Names.Add('columns');
        foreach Name in Names do begin
            AssertRefusal(Send(0, '{"previewId":"' + PreviewId + '","expectedCount":2,"' + Name + '":"x"}'), 'InvalidParameter');
            AssertRefusal(Send(1, '{"runId":"' + PreviewId + '","' + Name + '":"x"}'), 'InvalidParameter');
            AssertRefusal(Send(2, '{"runId":"' + PreviewId + '","expectedCount":2,"' + Name + '":"x"}'), 'InvalidParameter');
        end;
        Exec.Prepare(TempArgument, '{"previewId":"' + PreviewId + '","expectedCount":2}');
        TempArgument."Omit Commit" := true;
        Exec.Execute(0, TempArgument);
        Response := TempArgument.GetResponseJson();
        AssertRefusal(Response, 'PreconditionFailed');
        AssertNothingSent();
        AssertRefusal(Send(1, '{"runId":"' + PreviewId + 'x"}'), 'InvalidParameterFormat');
        AssertRefusal(Send(1, '{"runId":"11111111-1111-4111-8111-111111111111"}'), 'RecordNotFound');
        AssertRefusal(Send(2, '{"runId":"' + PreviewId + '","expectedCount":0}'), 'PreconditionFailed');
        Finish();
    end;

    /// <summary>A preview of another user, an old, a used or an outdated preview sends nothing.</summary>
    [Test]
    procedure Refuses_PreviewThatMayNotRun()
    var
        WriteRun: Record "ODBC Write Run ori";
        PreviewId: Text;
        Age: Duration;
    begin
        Initialize(2, 100);
        PreviewId := NewPreview();
        GetRun(PreviewId, WriteRun);
        WriteRun."User ID" := 'SOMEONE-ELSE';
        WriteRun.Modify();
        AssertRefusal(Run(PreviewId, 2), 'PermissionDenied');
        PreviewId := NewPreview();
        GetRun(PreviewId, WriteRun);
        Age := 31 * 60000;
        WriteRun."Previewed At" := CurrentDateTime() - Age;
        WriteRun.Modify();
        AssertRefusal(Run(PreviewId, 2), 'PreconditionFailed');
        PreviewId := NewPreview();
        GetRun(PreviewId, WriteRun);
        WriteRun."Mapping Version" -= 1;
        WriteRun.Modify();
        AssertRefusal(Run(PreviewId, 2), 'PreconditionFailed');
        AssertNothingSent();
        WriteRun."Mapping Version" += 1;
        WriteRun.Modify();
        SetReplies(2);
        Assert.AreEqual('Success', Run(PreviewId, 2).GetText('status'), 'Run');
        AssertRefusal(Run(PreviewId, 2), 'PreconditionFailed');
        Finish();
    end;

    /// <summary>A record that changed out of the selection changes the count, so nothing is sent. No rows is a completed run.</summary>
    [Test]
    procedure CountsAgainAndAllowsAnEmptyRun()
    var
        PreviewId: Text;
        Response: JsonObject;
    begin
        Initialize(3, 100);
        PreviewId := NewPreview();
        Fixture.Get(3);
        Fixture.Delete();
        AssertRefusal(Run(PreviewId, 3), 'ConfirmationMismatch');
        AssertNothingSent();
        Fixture.DeleteAll();
        PreviewId := NewPreview();
        Response := Run(PreviewId, 0);
        Assert.AreEqual('Success', Response.GetText('status'), Text(Response));
        Assert.AreEqual('Completed', Response.GetText('runStatus'), Text(Response));
        AssertNothingSent();
        Finish();
    end;

    /// <summary>AC3: 1,000 rows pass; a preview that holds more records than the row cap is refused.</summary>
    [Test]
    procedure AC3_RowCap()
    var
        BatchRecord: Record "ODBC Write Batch Record ori";
        WriteRun: Record "ODBC Write Run ori";
        PreviewId: Text;
        Response: JsonObject;
    begin
        Initialize(1000, 100);
        PreviewId := NewPreview();
        GetRun(PreviewId, WriteRun);
        BatchRecord."Run ID" := WriteRun."Run ID";
        BatchRecord."Line No." := 1001;
        BatchRecord."Record SystemId" := CreateGuid();
        BatchRecord.Insert();
        AssertRefusal(Run(PreviewId, 1000), 'LimitExceeded');
        AssertNothingSent();
        BatchRecord.Delete();
        SetReplies(100);
        Response := Run(PreviewId, 1000);
        Assert.AreEqual('Success', Response.GetText('status'), Text(Response));
        Fixture.Init();
        Fixture."Entry No." := 1001;
        Fixture."Text Value" := 'T1001';
        Fixture.Insert();
        Commit();
        AssertRefusal(Preview('{"mapping":"XM125"}'), 'LimitExceeded');
        Finish();
    end;

    /// <summary>AC2: an unknown outcome answers JSON, Resume waits, then sends what is Pending. The next step is then a new run.</summary>
    [Test]
    procedure AC2_UnknownOutcomeThenResume()
    begin
        VerifyUnknownThenResume(1033);
    end;

    /// <summary>AC2 in is-IS.</summary>
    [Test]
    procedure AC2_UnknownOutcomeThenResume_1039()
    begin
        VerifyUnknownThenResume(1039);
    end;

    /// <summary>One run at a time on an external table: the refusal names the other run.</summary>
    [Test]
    procedure OneRunPerTarget()
    var
        First: Text;
        Second: Text;
        Response: JsonObject;
    begin
        Initialize(2, 100);
        First := NewPreview();
        Mock.Reset();
        Mock.Fail();
        Response := Run(First, 2);
        Assert.AreEqual('Unknown', Response.GetText('runStatus'), Text(Response));
        Second := NewPreview();
        Mock.Reset();
        Response := Run(Second, 2);
        AssertRefusal(Response, 'PreconditionFailed');
        Assert.IsTrue(Response.GetText('error').Contains(First), Text(Response));
        Assert.IsTrue(Response.GetBoolean('waiting'), Text(Response));
        AssertRetryAfter(Response, First);
        AssertNothingSent();
        // The preview is still unused, so the same call works after the wait.
        Backdate(First, 1);
        SetReplies(2);
        Response := Run(Second, 2);
        Assert.AreEqual('Success', Response.GetText('status'), Text(Response));
        Assert.IsFalse(Response.Contains('waiting'), Text(Response));
        Finish();
    end;

    /// <summary>AC5 of issue 150: Resume is refused with retryAfter while another run on the table may still be writing.</summary>
    [Test]
    procedure ResumeWaitsForAnotherRun()
    var
        First: Text;
        Second: Text;
        Response: JsonObject;
    begin
        Initialize(4, 2);
        First := NewPreview();
        Mock.Fail();
        Run(First, 4);
        Backdate(First, 1);
        Second := NewPreview();
        Mock.Fail();
        Run(Second, 4);
        SetReplies(2);
        Response := Send(2, '{"runId":"' + First + '","expectedCount":2}');
        AssertRefusal(Response, 'PreconditionFailed');
        Assert.IsTrue(Response.GetText('error').Contains(Second), Text(Response));
        Assert.IsTrue(Response.GetBoolean('waiting'), Text(Response));
        AssertRetryAfter(Response, Second);
        Assert.AreEqual(First, Response.GetText('runId'), Text(Response));
        Assert.AreEqual(2, Response.GetInteger('remainingCount'), Text(Response));
        AssertNothingSent();
        Finish();
    end;

    /// <summary>Clarification 1 of issue 150: when the run is deleted before its answer comes, the message still answers JSON.</summary>
    [Test]
    procedure RunDeletedBeforeItsAnswer()
    var
        WriteRun: Record "ODBC Write Run ori";
        PreviewId: Text;
    begin
        Initialize(2, 2);
        PreviewId := NewPreview();
        SetReplies(2);
        GetRun(PreviewId, WriteRun);
        Mock.SetDuringCall('deleted', WriteRun."Run ID");
        AssertRefusal(Run(PreviewId, 2), 'RecordNotFound');
        Finish();
    end;

    /// <summary>A user who may not read a mapped field cannot resume the run of another user: nothing is sent.</summary>
    [Test]
    procedure Resume_ReadRestrictedUserSendsNothing()
    var
        WriteRun: Record "ODBC Write Run ori";
        PreviewId: Text;
    begin
        Initialize(4, 2);
        PreviewId := NewPreview();
        Mock.Reset();
        Mock.Fail();
        Run(PreviewId, 4);
        GetRun(PreviewId, WriteRun);
        WriteRun."User ID" := 'STARTER';
        WriteRun.Modify();
        Backdate(PreviewId, 1);
        CloseField(Fixture.FieldNo("Text Value"));
        Commit();
        Mock.Reset();
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCWrt ori');
        LowerPermissions.AddPermissionSet('ODBC Write Test ori');
        AssertRefusal(Send(2, '{"runId":"' + PreviewId + '","expectedCount":2}'), 'PermissionDenied');
        LowerPermissions.SetOutsideO365Scope();
        AssertNothingSent();
        OpenFields();
        Finish();
    end;

    /// <summary>BIFROST ODBCWrt ori is enough to preview, run and read a run through the message types.</summary>
    [Test]
    procedure WriteUserRunsThroughMessages()
    var
        PreviewId: Text;
        Response: JsonObject;
        Read: JsonObject;
    begin
        Initialize(2, 100);
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCWrt ori');
        LowerPermissions.AddPermissionSet('ODBC Write Test ori');
        PreviewId := NewPreview();
        SetReplies(2);
        Response := Run(PreviewId, 2);
        Read := Send(1, '{"runId":"' + PreviewId + '"}');
        LowerPermissions.SetOutsideO365Scope();
        Assert.AreEqual('Success', Response.GetText('status'), Text(Response));
        Assert.AreEqual('Success', Read.GetText('status'), Text(Read));
        Finish();
    end;

    local procedure VerifyRunAndGet(Language: Integer)
    var
        PreviewId: Text;
        Response: JsonObject;
        Original: Integer;
    begin
        Initialize(5, 2);
        Original := GlobalLanguage();
        GlobalLanguage(Language);
        PreviewId := NewPreview();
        SetReplies(2);
        Response := Run(PreviewId, 5);
        GlobalLanguage(Original);
        Assert.AreEqual('Success', Response.GetText('status'), Text(Response));
        Assert.AreEqual(PreviewId, Response.GetText('runId'), 'runId');
        Assert.AreEqual('Completed', Response.GetText('runStatus'), Text(Response));
        Assert.AreEqual(0, Response.GetInteger('remainingCount'), Text(Response));
        Response := Send(1, '{"runId":"' + PreviewId + '"}');
        Assert.AreEqual('Success', Response.GetText('status'), Text(Response));
        Assert.AreEqual(3, Response.GetArray('batches').Count(), Text(Response));
        Assert.AreEqual(5, Response.GetInteger('confirmedRows'), Text(Response));
        Assert.IsFalse(Response.Contains('filter'), 'No filter');
        Finish();
    end;

    local procedure VerifyUnknownThenResume(Language: Integer)
    var
        PreviewId: Text;
        WaitThenResume: Text;
        WaitThenNewRun: Text;
        Response: JsonObject;
        Original: Integer;
    begin
        Initialize(4, 2);
        Original := GlobalLanguage();
        GlobalLanguage(Language);
        PreviewId := NewPreview();
        Mock.Reset();
        Mock.Fail();
        Response := Run(PreviewId, 4);
        AssertRunAnswer(Response, PreviewId, 'Running', 2, 2, true);
        WaitThenResume := Response.GetText('nextStep');
        Assert.IsTrue(WaitThenResume.Contains('ODBC.WriteRun.Resume') and WaitThenResume.Contains('retryAfter'), WaitThenResume);

        // Inside the wait Resume sends nothing and gives the same answer.
        SetReplies(2);
        Response := Send(2, '{"runId":"' + PreviewId + '","expectedCount":2}');
        AssertRunAnswer(Response, PreviewId, 'Running', 2, 2, true);
        Assert.AreEqual(WaitThenResume, Response.GetText('nextStep'), 'Next step inside the wait');
        AssertNothingSent();
        AssertRefusal(Send(2, '{"runId":"' + PreviewId + '","expectedCount":4}'), 'ConfirmationMismatch');

        // After the wait a new Unknown batch is the last one, so only a new run is left.
        Backdate(PreviewId, 1);
        Mock.Reset();
        Mock.Fail();
        Response := Send(2, '{"runId":"' + PreviewId + '","expectedCount":2}');
        AssertRunAnswer(Response, PreviewId, 'Unknown', 0, 4, true);
        WaitThenNewRun := Response.GetText('nextStep');
        Assert.IsTrue(WaitThenNewRun.Contains('ODBC.Write.Preview') and WaitThenNewRun.Contains('retryAfter'), WaitThenNewRun);
        Assert.IsFalse(WaitThenNewRun.Contains('ODBC.WriteRun.Resume'), WaitThenNewRun);

        Backdate(PreviewId, 2);
        SetReplies(2);
        Response := Send(2, '{"runId":"' + PreviewId + '","expectedCount":0}');
        AssertRunAnswer(Response, PreviewId, 'Unknown', 0, 4, false);
        Assert.IsTrue(Response.GetText('nextStep').Contains('ODBC.Write.Preview'), Text(Response));
        Assert.IsFalse(Response.GetText('nextStep').Contains('retryAfter'), Text(Response));
        AssertNothingSent();
        AssertRefusal(Send(2, '{"runId":"' + PreviewId + '","expectedCount":4}'), 'ConfirmationMismatch');

        // The same records in a new run.
        PreviewId := NewPreview();
        SetReplies(2);
        Response := Run(PreviewId, 4);
        GlobalLanguage(Original);
        Assert.AreEqual('Success', Response.GetText('status'), Text(Response));
        Assert.AreEqual('Completed', Response.GetText('runStatus'), Text(Response));
        Assert.AreEqual(0, Response.GetInteger('needsAttentionCount'), Text(Response));
        Finish();
    end;

    // An answer of a run that is not completed.
    local procedure AssertRunAnswer(Response: JsonObject; RunId: Text; RunStatus: Text; Remaining: Integer; NeedsAttention: Integer; Waits: Boolean)
    begin
        AssertRefusal(Response, 'Retryable');
        Assert.AreEqual(RunId, Response.GetText('runId'), Text(Response));
        Assert.AreEqual(RunStatus, Response.GetText('runStatus'), Text(Response));
        Assert.AreEqual(Remaining, Response.GetInteger('remainingCount'), Text(Response));
        Assert.AreEqual(NeedsAttention, Response.GetInteger('needsAttentionCount'), Text(Response));
        Assert.AreEqual(Waits, Response.Contains('waiting'), Text(Response));
        if Waits then
            AssertRetryAfter(Response, RunId)
        else
            Assert.IsFalse(Response.Contains('retryAfter'), Text(Response));
    end;

    // The deadline of the last batch that was sent by the run that holds back the table.
    local procedure AssertRetryAfter(Response: JsonObject; RunId: Text)
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        Ledger: Codeunit "ODBC Write Ledger ori";
        Expected: DateTime;
    begin
        Expected := 0DT;
        GetRun(RunId, WriteRun);
        Batch.SetRange("Run ID", WriteRun."Run ID");
        Batch.FindSet();
        repeat
            if Batch."Sent At" > Expected then
                Expected := Batch."Sent At";
        until Batch.Next() = 0;
        Assert.AreEqual(Format(Ledger.Deadline(WriteRun, Expected), 0, 9), Response.GetText('retryAfter'), Text(Response));
    end;

    local procedure NewPreview(): Text
    var
        Response: JsonObject;
    begin
        Response := Preview('{"mapping":"XM125"}');
        Assert.AreEqual('Success', Response.GetText('status'), Text(Response));
        Commit();
        Mock.Reset();
        exit(Response.GetText('previewId'));
    end;

    local procedure Preview(Data: Text): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Handler: Codeunit "ODBC Write Preview ori";
        Exec: Codeunit "ODBC Write Exec Probe ori";
    begin
        Exec.Prepare(TempArgument, Data);
        Handler.Preview(TempArgument);
        exit(TempArgument.GetResponseJson());
    end;

    local procedure Run(PreviewId: Text; ExpectedCount: Integer): JsonObject
    begin
        exit(Send(0, '{"previewId":"' + PreviewId + '","expectedCount":' + Format(ExpectedCount, 0, 9) + '}'));
    end;

    local procedure Send(Kind: Integer; Data: Text): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Exec: Codeunit "ODBC Write Exec Probe ori";
    begin
        Commit();
        Exec.Prepare(TempArgument, Data);
        Exec.Execute(Kind, TempArgument);
        exit(TempArgument.GetResponseJson());
    end;

    local procedure AssertRefusal(Response: JsonObject; Code: Text)
    begin
        Assert.AreEqual('Error', Response.GetText('status'), Text(Response));
        Assert.AreEqual(Code, Response.GetText('code'), Text(Response));
    end;

    local procedure AssertNothingSent()
    var
        Request: JsonObject;
    begin
        Assert.AreEqual(0, Mock.GetRequest(Request), 'Calls to the external database');
    end;

    local procedure Text(Value: JsonObject) Result: Text
    begin
        Value.WriteTo(Result);
    end;

    local procedure GetRun(RunId: Text; var WriteRun: Record "ODBC Write Run ori")
    var
        Id: Guid;
    begin
        Evaluate(Id, RunId);
        WriteRun.Get(Id);
    end;

    local procedure Backdate(RunId: Text; BatchNo: Integer)
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        Age: Duration;
    begin
        Age := 16 * 60000;
        GetRun(RunId, WriteRun);
        Batch.Get(WriteRun."Run ID", BatchNo);
        Batch."Sent At" := CurrentDateTime() - Age;
        Batch.Modify();
        WriteRun."Started At" := Batch."Sent At";
        WriteRun.Modify();
        Commit();
    end;

    local procedure SetReplies(AffectedRows: Integer)
    begin
        Mock.Reset();
        Mock.SetReplyFor('MERGE INTO', '{"affectedRows":' + Format(AffectedRows, 0, 9) + '}');
    end;

    local procedure RequireConfirm(Value: Boolean)
    var
        Setup: RecordRef;
        Field: FieldRef;
        Index: Integer;
    begin
        Setup.Open(Database::"Setup ori");
        if not Setup.FindFirst() then begin
            Setup.Init();
            Setup.Insert();
        end;
        for Index := 1 to Setup.FieldCount() do begin
            Field := Setup.FieldIndex(Index);
            if Field.Name() = 'Require Irreversible Confirm' then
                Field.Value := Value;
        end;
        Setup.Modify();
        Commit();
    end;

    local procedure CloseField(FieldNo: Integer)
    var
        FieldAccess: RecordRef;
    begin
        FieldAccess.Open(10077889);
        FieldAccess.Init();
        FieldAccess.Field(1).Value := UserSecurityId();
        FieldAccess.Field(2).Value := Database::"ODBC Write Fixture ori";
        FieldAccess.Field(3).Value := FieldNo;
        // 1 = Read
        FieldAccess.Field(10).Value := 1;
        FieldAccess.Insert();
    end;

    local procedure OpenFields()
    var
        FieldAccess: RecordRef;
    begin
        FieldAccess.Open(10077889);
        FieldAccess.Field(1).SetRange(UserSecurityId());
        FieldAccess.Field(2).SetRange(Database::"ODBC Write Fixture ori");
        FieldAccess.DeleteAll();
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
}
