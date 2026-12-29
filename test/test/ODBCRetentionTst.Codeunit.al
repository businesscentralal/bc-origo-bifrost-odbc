namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;
using System.DataAdministration;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Tests issue 136: the retention policy of write runs. Which runs a policy may delete, which it never deletes, and that
/// the same records can be sent again afterwards. The product commits, so every test removes its own runs and policy.
/// </summary>
codeunit 98190 "ODBC Retention Tst ori"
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
        RetentionDelete: Codeunit "ODBC Retention Delete ori";
        PeriodTok: Label 'XODBC136', Locked = true;

    /// <summary>AC1: the table is registered with its own deletion, and registration creates no policy.</summary>
    [Test]
    procedure AC1_TableIsRegisteredWithoutPolicy()
    var
        PolicySetup: Record "Retention Policy Setup";
        AllowedTables: Codeunit "Reten. Pol. Allowed Tables";
        Retention: Codeunit "ODBC Retention ori";
    begin
        // Before Initialize, which registers the table too: the app did it when it was installed or upgraded.
        Assert.IsTrue(AllowedTables.IsAllowedTable(Database::"ODBC Write Run ori"), 'Registered by the app');
        Initialize();
        Retention.Register();
        Assert.AreEqual(Enum::"Reten. Pol. Deleting"::"ODBC Write Run ori", AllowedTables.GetRetenPolDeleting(Database::"ODBC Write Run ori"), 'Deletion');
        Assert.AreEqual(0, AllowedTables.GetMandatoryMinimumRetentionDays(Database::"ODBC Write Run ori"), 'The administrator chooses the period');
        Assert.IsFalse(AllowedTables.IsAllowedTable(Database::"ODBC Write Batch ori"), 'Batches have no policy of their own');
        Assert.IsFalse(AllowedTables.IsAllowedTable(Database::"ODBC Write Batch Record ori"), 'Record IDs have no policy of their own');
        Assert.IsFalse(PolicySetup.Get(Database::"ODBC Write Run ori"), 'No policy is created');
        Finish();
    end;

    /// <summary>AC1, AC2: a new policy gets one line per date field, one month, enabled and open for changes.</summary>
    [Test]
    procedure AC1_AC2_DefaultLines()
    var
        PolicyLine: Record "Retention Policy Setup Line";
        Period: Record "Retention Period";
        WriteRun: Record "ODBC Write Run ori";
        LineRef: RecordRef;
    begin
        Initialize();
        CreatePolicy();
        PolicyLine.SetRange("Table ID", Database::"ODBC Write Run ori");
        Assert.AreEqual(2, PolicyLine.Count(), 'Lines');
        PolicyLine.FindSet();
        repeat
            Assert.IsTrue(PolicyLine.Enabled, 'Enabled');
            LineRef.GetTable(PolicyLine);
            // The field Locked is internal to the System Application.
            Assert.AreEqual(false, LineRef.Field(12).Value(), 'Not locked');
            Period.Get(PolicyLine."Retention Period");
            Assert.AreEqual(Period."Retention Period"::"1 Month", Period."Retention Period", 'Period');
            WriteRun.Reset();
            WriteRun.SetView(PolicyLine.GetTableFilterView());
            case PolicyLine."Date Field No." of
                WriteRun.FieldNo("Previewed At"):
                    AssertStatuses(WriteRun, '0');
                WriteRun.FieldNo(SystemModifiedAt):
                    AssertStatuses(WriteRun, '2,3');
                else
                    Assert.Fail('Unexpected date field');
            end;
        until PolicyLine.Next() = 0;

        // The administrator can change a line, and a new registration leaves the policy alone.
        PolicyLine.FindFirst();
        PolicyLine.Validate("Retention Period", CreatePeriod('<-2M>'));
        PolicyLine.Modify(true);
        RegisterAgain();
        PolicyLine.Find();
        Assert.AreEqual(PeriodTok, PolicyLine."Retention Period", 'The change is kept');
        Assert.AreEqual(2, PolicyLine.Count(), 'No line is added');
        Finish();
    end;

    /// <summary>AC2: with the default lines an unused preview goes the day after its month, and a run that ended today stays.</summary>
    [Test]
    procedure AC2_DefaultPolicyDateBoundary()
    var
        PolicySetup: Record "Retention Policy Setup";
        Expired: Guid;
        OnBoundary: Guid;
        EndedToday: Guid;
        UnknownToday: Guid;
    begin
        Initialize();
        Expired := MakeRun(Enum::"ODBC Write Run Status ori"::Previewed, '', 0, CalcDate('<-1M-1D>', Today()));
        OnBoundary := MakeRun(Enum::"ODBC Write Run Status ori"::Previewed, '', 0, CalcDate('<-1M>', Today()));
        EndedToday := MakeRun(Enum::"ODBC Write Run Status ori"::Completed, '2', 1, CalcDate('<-1Y>', Today()));
        UnknownToday := MakeRun(Enum::"ODBC Write Run Status ori"::Unknown, '3', 1, CalcDate('<-1Y>', Today()));
        PolicySetup.Get(CreatePolicy());
        ApplyPolicy(PolicySetup);
        AssertGone(Expired, 'Preview older than a month');
        AssertKept(OnBoundary, 'Preview of a month ago');
        AssertKept(EndedToday, 'Previewed a year ago and completed today');
        AssertKept(UnknownToday, 'Previewed a year ago and ended as Unknown today');
        Finish();
    end;

    /// <summary>AC2, AC4: Apply to all records removes finished runs and unused previews with all their batches and record IDs.</summary>
    [Test]
    procedure AC2_AC4_FinishedRunsAndUnusedPreviewsGo()
    var
        Runs: Dictionary of [Text, Guid];
        Name: Text;
    begin
        Initialize();
        Runs.Add('Completed', MakeOldRun(Enum::"ODBC Write Run Status ori"::Completed, '2,2', 1));
        Runs.Add('Completed without batches', MakeOldRun(Enum::"ODBC Write Run Status ori"::Completed, '', 0));
        Runs.Add('Unknown', MakeOldRun(Enum::"ODBC Write Run Status ori"::Unknown, '2,3', 1));
        Runs.Add('Unknown, Sent', MakeOldRun(Enum::"ODBC Write Run Status ori"::Unknown, '3,1', 1));
        Runs.Add('Running, only Sent and Confirmed', MakeOldRun(Enum::"ODBC Write Run Status ori"::Running, '2,1', 1));
        Runs.Add('Preview with batch 0 only', MakeOldRun(Enum::"ODBC Write Run Status ori"::Previewed, '', 0));
        Runs.Add('Preview with batches', MakeOldRun(Enum::"ODBC Write Run Status ori"::Previewed, '0,0', 0));
        ApplyToAllRecords();
        foreach Name in Runs.Keys() do
            AssertGone(Runs.Get(Name), Name);
        Finish();
    end;

    /// <summary>
    /// AC3: Apply to all records keeps every run with unsent rows, whatever its age, and every run with a
    /// batch inside its wait. One protected run
    /// does not stop the policy. The mapping of these runs does not exist, so none of them could be resumed now.
    /// </summary>
    [Test]
    procedure AC3_ProtectedRunsStay()
    var
        Runs: Dictionary of [Text, Guid];
        Name: Text;
        Finished: Guid;
        AfterWait: Guid;
    begin
        Initialize();
        Runs.Add('Completed, Pending', MakeOldRun(Enum::"ODBC Write Run Status ori"::Completed, '2,0', 1));
        Runs.Add('Unknown, Pending', MakeOldRun(Enum::"ODBC Write Run Status ori"::Unknown, '2,3,0', 1));
        Runs.Add('Running, nothing sent', MakeOldRun(Enum::"ODBC Write Run Status ori"::Running, '0', 0));
        Runs.Add('Running, Unknown and Pending', MakeOldRun(Enum::"ODBC Write Run Status ori"::Running, '3,0', 1));
        Runs.Add('Unknown inside the wait', MakeOldRun(Enum::"ODBC Write Run Status ori"::Unknown, '3', 1));
        SetSentAt(Runs.Get('Unknown inside the wait'), 14);
        Runs.Add('Sent inside the wait', MakeOldRun(Enum::"ODBC Write Run Status ori"::Running, '1', 1));
        SetSentAt(Runs.Get('Sent inside the wait'), 14);
        AfterWait := MakeOldRun(Enum::"ODBC Write Run Status ori"::Unknown, '3', 1);
        SetSentAt(AfterWait, 16);
        Runs.Add('Previewed, one attempt', MakeOldRun(Enum::"ODBC Write Run Status ori"::Previewed, '0', 1));
        Runs.Add('Previewed, Sent', MakeOldRun(Enum::"ODBC Write Run Status ori"::Previewed, '0,1', 0));
        Finished := MakeOldRun(Enum::"ODBC Write Run Status ori"::Completed, '2', 1);
        ApplyToAllRecords();
        foreach Name in Runs.Keys() do
            AssertKept(Runs.Get(Name), Name);
        AssertGone(Finished, 'A finished run beside them');
        AssertGone(AfterWait, 'A run just after its wait');
        Finish();
    end;

    /// <summary>AC3: a run that changed after the policy selected it is kept, and so is one that no longer exists.</summary>
    [Test]
    procedure AC3_RunChangedAfterSelection()
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        RunId: Guid;
        SelectedAt: DateTime;
    begin
        Initialize();
        RunId := MakeOldRun(Enum::"ODBC Write Run Status ori"::Unknown, '3', 1);
        SelectedAt := ModifiedAt(RunId);

        // Another session changes only the batch: the status is read again.
        Batch.Get(RunId, 1);
        Batch.Status := Batch.Status::Sent;
        Batch."Sent At" := CurrentDateTime();
        Batch.Modify();
        Assert.IsFalse(RetentionDelete.DeleteRun(RunId, SelectedAt), 'A batch was sent');
        AssertKept(RunId, 'A batch was sent');

        // Another session changes the run, and it has ended again: its month starts over.
        Batch.Status := Batch.Status::Confirmed;
        Batch.Modify();
        Commit();
        Sleep(20);
        WriteRun.Get(RunId);
        WriteRun."Confirmed Rows" += 1;
        WriteRun.Modify();
        Assert.IsFalse(RetentionDelete.DeleteRun(RunId, SelectedAt), 'The run was changed');
        AssertKept(RunId, 'The run was changed');

        Assert.IsTrue(RetentionDelete.DeleteRun(RunId, ModifiedAt(RunId)), 'Unchanged since it was selected');
        AssertGone(RunId, 'Unchanged since it was selected');
        Assert.IsFalse(RetentionDelete.DeleteRun(RunId, SelectedAt), 'Already deleted');
        Finish();
    end;

    /// <summary>The limit of a retention run counts deleted runs. Protected runs do not use it up.</summary>
    [Test]
    procedure Limit_CountsDeletedRuns()
    var
        WriteRun: Record "ODBC Write Run ori";
        TempParam: Record "Reten. Pol. Deleting Param" temporary;
        RunRef: RecordRef;
        Index: Integer;
    begin
        Initialize();
        for Index := 1 to 3 do begin
            MakeOldRun(Enum::"ODBC Write Run Status ori"::Running, '0', 1);
            MakeOldRun(Enum::"ODBC Write Run Status ori"::Completed, '2', 1);
        end;
        WriteRun.SetRange("Mapping Code", PeriodTok);
        RunRef.GetTable(WriteRun);
        TempParam."Max. Number of Rec. to Delete" := 2;
        TempParam."Skip Event Rec. Limit Exceeded" := true;
        RetentionDelete.DeleteRecords(RunRef, TempParam);
        Assert.AreEqual(4, WriteRun.Count(), 'Two were deleted');
        Assert.IsFalse(TempParam."Skip Event Rec. Limit Exceeded", 'The framework hears that there is more');
        Assert.IsTrue(TempParam."Skip Event Indirect Perm. Req.", 'No subscriber is needed');
        TempParam."Max. Number of Rec. to Delete" := -1;
        RetentionDelete.DeleteRecords(RunRef, TempParam);
        Assert.AreEqual(4, WriteRun.Count(), 'No room left');
        TempParam."Max. Number of Rec. to Delete" := 100;
        TempParam."Skip Event Rec. Limit Exceeded" := true;
        RetentionDelete.DeleteRecords(RunRef, TempParam);
        Assert.AreEqual(3, WriteRun.Count(), 'Only the protected runs are left');
        Assert.IsTrue(TempParam."Skip Event Rec. Limit Exceeded", 'Nothing more to do');
        Finish();
    end;

    /// <summary>
    /// AC4: after the run is gone the same records can be sent again on purpose. Their keys update the rows that are
    /// there and add none. The deleted run cannot be resumed, and nothing is sent for it.
    /// </summary>
    [Test]
    procedure AC4_SameRecordsAfterDeletion()
    var
        WriteRun: Record "ODBC Write Run ori";
        Ledger: Codeunit "ODBC Write Ledger ori";
        RunMgt: Codeunit "ODBC Write Run Mgt ori";
        Request: JsonObject;
        FirstRun: Guid;
        SecondRun: Guid;
        CallsBefore: Integer;
    begin
        Initialize();
        PrepareMapping();
        Mock.StartKeepingRows();
        FirstRun := MakePreview();
        RunMgt.StartPreview(FirstRun, FixtureIds());
        AssertStatus(FirstRun, Enum::"ODBC Write Run Status ori"::Completed);
        AssertExternalRows('T1');
        Assert.AreEqual(3, RecordCount(FirstRun, 0), 'Record IDs of the preview');
        WriteRun.Get(FirstRun);
        WriteRun."Previewed At" := CreateDateTime(CalcDate('<-1Y>', Today()), 120000T);
        WriteRun.Modify();
        Commit();
        ApplyToAllRecords();
        AssertGone(FirstRun, 'The first run');

        CallsBefore := Mock.GetRequest(Request);
        asserterror RunMgt.Resume(FirstRun);
        Assert.AreEqual('DB:RecordNotFound', GetLastErrorCode(), GetLastErrorText());
        Assert.AreEqual(CallsBefore, Mock.GetRequest(Request), 'Nothing is sent for a deleted run');

        Fixture.Get(1);
        Fixture."Text Value" := 'changed';
        Fixture.Modify();
        Commit();
        SecondRun := Ledger.CreateRun(Lib.MappingCode(), '', FixtureIds());
        Commit();
        RunMgt.Start(SecondRun);
        AssertStatus(SecondRun, Enum::"ODBC Write Run Status ori"::Completed);
        AssertExternalRows('changed');
        Finish();
    end;

    /// <summary>AC5: a retention administrator who is not SUPER and has no delete right on runs can apply the policy.</summary>
    [Test]
    procedure AC5_RetentionAdministratorAppliesPolicy()
    var
        PolicySetup: Record "Retention Policy Setup";
        WriteRun: Record "ODBC Write Run ori";
        Finished: Guid;
        Unanswered: Guid;
        Open: Guid;
    begin
        Initialize();
        Finished := MakeOldRun(Enum::"ODBC Write Run Status ori"::Completed, '2,2', 1);
        Unanswered := MakeOldRun(Enum::"ODBC Write Run Status ori"::Unknown, '3', 1);
        Open := MakeOldRun(Enum::"ODBC Write Run Status ori"::Running, '3,0', 1);
        PolicySetup.Get(CreateAllRecordsPolicy());
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCAdm ori');
        LowerPermissions.AddPermissionSet('Retention Pol. Admin');
        WriteRun.Get(Finished);
        asserterror WriteRun.Delete();
        Assert.AreEqual('DB:ClientDeleteDenied', GetLastErrorCode(), GetLastErrorText());
        ApplyPolicy(PolicySetup);
        LowerPermissions.SetOutsideO365Scope();
        AssertGone(Finished, 'Finished run');
        AssertGone(Unanswered, 'Run with an unknown outcome after its wait');
        AssertKept(Open, 'Run with unsent rows');
        Finish();
    end;

    /// <summary>AC5: BIFROST ODBCWrt ori and BIFROST ODBCAdm ori cannot delete a run, a batch or a record ID.</summary>
    [Test]
    procedure AC5_NoPermissionSetDeletesDirectly()
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
        RunId: Guid;
        SetName: Text;
    begin
        Initialize();
        RunId := MakeOldRun(Enum::"ODBC Write Run Status ori"::Completed, '2', 1);
        foreach SetName in 'BIFROST ODBCWrt ori|BIFROST ODBCAdm ori'.Split('|') do begin
            LowerPermissions.SetExactPermissionSet(CopyStr(SetName, 1, 20));
            WriteRun.Get(RunId);
            asserterror WriteRun.Delete();
            Assert.AreEqual('DB:ClientDeleteDenied', GetLastErrorCode(), SetName);
            Batch.Get(RunId, 1);
            asserterror Batch.Delete();
            Assert.AreEqual('DB:ClientDeleteDenied', GetLastErrorCode(), SetName);
            BatchRecord.Get(RunId, 0, 1);
            asserterror BatchRecord.Delete();
            Assert.AreEqual('DB:ClientDeleteDenied', GetLastErrorCode(), SetName);
        end;
        LowerPermissions.SetOutsideO365Scope();
        AssertKept(RunId, 'Nobody deleted it');
        Finish();
    end;

    local procedure Initialize()
    begin
        LowerPermissions.SetOutsideO365Scope();
        Finish();
        Mock.Reset();
        RegisterAgain();
        Commit();
    end;

    local procedure RegisterAgain()
    var
        Retention: Codeunit "ODBC Retention ori";
    begin
        Retention.Register();
    end;

    // The product commits, so the runs, the policy and the period of the tests are removed here.
    local procedure Finish()
    var
        WriteRun: Record "ODBC Write Run ori";
        PolicySetup: Record "Retention Policy Setup";
        Period: Record "Retention Period";
    begin
        WriteRun.SetFilter("Mapping Code", '%1|%2', PeriodTok, Lib.MappingCode());
        if WriteRun.FindSet() then
            repeat
                DeleteChildren(WriteRun."Run ID");
            until WriteRun.Next() = 0;
        WriteRun.DeleteAll();
        if PolicySetup.Get(Database::"ODBC Write Run ori") then
            PolicySetup.Delete(true);
        if Period.Get(PeriodTok) then
            Period.Delete(true);
        Fixture.Reset();
        Fixture.DeleteAll();
        Lib.Cleanup();
        Commit();
    end;

    local procedure DeleteChildren(RunId: Guid)
    var
        Batch: Record "ODBC Write Batch ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
    begin
        Batch.SetRange("Run ID", RunId);
        Batch.DeleteAll();
        BatchRecord.SetRange("Run ID", RunId);
        BatchRecord.DeleteAll();
    end;

    local procedure MakeOldRun(RunStatus: Enum "ODBC Write Run Status ori"; BatchStatuses: Text; Attempts: Integer): Guid
    begin
        exit(MakeRun(RunStatus, BatchStatuses, Attempts, CalcDate('<-5Y>', Today())));
    end;

    // One batch per status (the ordinals of ODBC Write Batch Status ori), each with one record, and one record in batch 0.
    local procedure MakeRun(RunStatus: Enum "ODBC Write Run Status ori"; BatchStatuses: Text; Attempts: Integer; PreviewedOn: Date): Guid
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        BatchStatus: Text;
        Ordinal: Integer;
    begin
        WriteRun."Run ID" := CreateGuid();
        WriteRun."Mapping Code" := PeriodTok;
        WriteRun."Previewed At" := CreateDateTime(PreviewedOn, 120000T);
        WriteRun.Status := RunStatus;
        InsertRecordId(WriteRun."Run ID", 0);
        if BatchStatuses <> '' then
            foreach BatchStatus in BatchStatuses.Split(',') do begin
                Evaluate(Ordinal, BatchStatus);
                Batch."Run ID" := WriteRun."Run ID";
                Batch."Batch No." += 1;
                Batch.Status := Enum::"ODBC Write Batch Status ori".FromInteger(Ordinal);
                Batch."Row Count" := 1;
                Batch.Attempts := Attempts;
                Batch."Sent At" := 0DT;
                if Attempts > 0 then
                    Batch."Sent At" := WriteRun."Previewed At";
                Batch.Insert();
                InsertRecordId(WriteRun."Run ID", Batch."Batch No.");
            end;
        WriteRun."Batch Count" := Batch."Batch No.";
        WriteRun.Insert();
        Commit();
        exit(WriteRun."Run ID");
    end;

    // The source of these runs does not exist, so the default wait of 15 minutes counts.
    local procedure SetSentAt(RunId: Guid; Minutes: Integer)
    var
        Batch: Record "ODBC Write Batch ori";
        Age: Duration;
    begin
        Age := Minutes * 60000;
        Batch.SetRange("Run ID", RunId);
        Batch.FindFirst();
        Batch."Sent At" := CurrentDateTime() - Age;
        Batch.Modify();
        Commit();
    end;

    local procedure InsertRecordId(RunId: Guid; BatchNo: Integer)
    var
        BatchRecord: Record "ODBC Write Batch Record ori";
    begin
        BatchRecord."Run ID" := RunId;
        BatchRecord."Batch No." := BatchNo;
        BatchRecord."Line No." := 1;
        BatchRecord."Record SystemId" := CreateGuid();
        BatchRecord.Insert();
    end;

    // What an administrator does on the page Retention Policies.
    local procedure CreatePolicy(): Integer
    var
        PolicySetup: Record "Retention Policy Setup";
    begin
        PolicySetup.Init();
        PolicySetup.Validate("Table Id", Database::"ODBC Write Run ori");
        PolicySetup.Insert(true);
        // The default lines come with the insert, and a policy needs them before it can be switched on.
        PolicySetup.Get(PolicySetup."Table Id");
        PolicySetup.Validate(Enabled, true);
        PolicySetup.Modify(true);
        Commit();
        exit(PolicySetup."Table Id");
    end;

    local procedure CreateAllRecordsPolicy(): Integer
    var
        PolicySetup: Record "Retention Policy Setup";
        WriteRun: Record "ODBC Write Run ori";
    begin
        PolicySetup.Get(CreatePolicy());
        PolicySetup.Validate("Apply to all records", true);
        PolicySetup.Validate("Date Field No.", WriteRun.FieldNo("Previewed At"));
        PolicySetup.Validate("Retention Period", CreatePeriod('<-2M>'));
        PolicySetup.Validate(Enabled, true);
        PolicySetup.Modify(true);
        Commit();
        exit(PolicySetup."Table Id");
    end;

    local procedure CreatePeriod(Formula: Text): Code[20]
    var
        Period: Record "Retention Period";
    begin
        Period.Code := PeriodTok;
        Period.Validate("Retention Period", Period."Retention Period"::Custom);
        Evaluate(Period."Ret. Period Calculation", Formula);
        Period.Validate("Ret. Period Calculation");
        Period.Insert(true);
        exit(Period.Code);
    end;

    local procedure ApplyPolicy(PolicySetup: Record "Retention Policy Setup")
    var
        ApplyRetentionPolicy: Codeunit "Apply Retention Policy";
    begin
        ApplyRetentionPolicy.ApplyRetentionPolicy(PolicySetup, false);
    end;

    local procedure ApplyToAllRecords()
    var
        PolicySetup: Record "Retention Policy Setup";
    begin
        PolicySetup.Get(CreateAllRecordsPolicy());
        ApplyPolicy(PolicySetup);
    end;

    local procedure PrepareMapping()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        Source: Record "ODBC Source ori";
        MappingRelease: Codeunit "ODBC Mapping Release ori";
        Index: Integer;
    begin
        Lib.CreateFixture();
        ClientTypeStub.SetClientType(ClientType::Web);
        BindSubscription(ClientTypeStub);
        Source.Get(Lib.SourceCode());
        Source."Read Only" := false;
        Source.Validate("Writes Enabled", true);
        Source.Modify(true);
        MappingField.SetRange("Mapping Code", Lib.MappingCode());
        MappingField.DeleteAll();
        Lib.AddField(Lib.MappingCode(), Fixture.FieldNo("Entry No."), 'Entry', true);
        Lib.AddField(Lib.MappingCode(), Fixture.FieldNo("Text Value"), 'Name', false);
        Mapping.Get(Lib.MappingCode());
        Mapping."Source Table ID" := Database::"ODBC Write Fixture ori";
        Mapping."Rows per Batch" := 2;
        Mapping.Modify();
        Lib.ClearCatalogue();
        Lib.AddColumn('Entry', 'int', 4, '');
        Lib.AddColumn('Name', 'nvarchar', 4096, 'nullable');
        Lib.AddIndexColumn(1, 'Entry');
        MappingRelease.Release(Lib.MappingCode());
        UnbindSubscription(ClientTypeStub);
        for Index := 1 to 3 do begin
            Fixture.Init();
            Fixture."Entry No." := Index;
            Clear(Fixture.SystemId);
            Fixture."Text Value" := 'T' + Format(Index, 0, 9);
            Fixture.Insert();
        end;
        Mock.Reset();
        Commit();
    end;

    local procedure MakePreview() PreviewId: Guid
    var
        Mapping: Record "ODBC Write Mapping ori";
        Source: Record "ODBC Source ori";
        Ledger: Codeunit "ODBC Write Ledger ori";
    begin
        Mapping.Get(Lib.MappingCode());
        Source.Get(Lib.SourceCode());
        PreviewId := CreateGuid();
        Ledger.CreatePreview(PreviewId, Mapping, Source, '', FixtureIds());
        Commit();
    end;

    local procedure FixtureIds() SystemIds: List of [Guid]
    var
        AllRows: Record "ODBC Write Fixture ori";
    begin
        AllRows.FindSet();
        repeat
            SystemIds.Add(AllRows.SystemId);
        until AllRows.Next() = 0;
    end;

    local procedure ModifiedAt(RunId: Guid): DateTime
    var
        WriteRun: Record "ODBC Write Run ori";
    begin
        WriteRun.Get(RunId);
        exit(WriteRun.SystemModifiedAt);
    end;

    local procedure RecordCount(RunId: Guid; BatchNo: Integer): Integer
    var
        BatchRecord: Record "ODBC Write Batch Record ori";
    begin
        BatchRecord.SetRange("Run ID", RunId);
        BatchRecord.SetRange("Batch No.", BatchNo);
        exit(BatchRecord.Count());
    end;

    local procedure AssertExternalRows(FirstValue: Text)
    var
        KeptRows: Dictionary of [Integer, Text];
    begin
        KeptRows := Mock.GetKeptRows();
        Assert.AreEqual(3, KeptRows.Count(), 'Rows in the external table');
        Assert.AreEqual(FirstValue, KeptRows.Get(1), 'Value of the first row');
        Assert.AreEqual('T3', KeptRows.Get(3), 'Value of the last row');
    end;

    local procedure AssertStatus(RunId: Guid; Expected: Enum "ODBC Write Run Status ori")
    var
        WriteRun: Record "ODBC Write Run ori";
    begin
        WriteRun.Get(RunId);
        Assert.AreEqual(Expected, WriteRun.Status, 'Status of the run');
    end;

    // Expected holds the ordinals of the statuses that the filter lets through.
    local procedure AssertStatuses(var WriteRun: Record "ODBC Write Run ori"; Expected: Text)
    var
        TempRun: Record "ODBC Write Run ori" temporary;
        Actual: List of [Text];
        Ordinal: Integer;
    begin
        foreach Ordinal in Enum::"ODBC Write Run Status ori".Ordinals() do begin
            TempRun."Run ID" := CreateGuid();
            TempRun.Status := Enum::"ODBC Write Run Status ori".FromInteger(Ordinal);
            TempRun.Insert();
        end;
        TempRun.CopyFilters(WriteRun);
        TempRun.FindSet();
        repeat
            Actual.Add(Format(TempRun.Status.AsInteger(), 0, 9));
        until TempRun.Next() = 0;
        Assert.AreEqual(Expected.Split(',').Count(), Actual.Count(), 'Number of statuses');
        foreach Ordinal in Ordinals(Expected) do
            Assert.IsTrue(Actual.Contains(Format(Ordinal, 0, 9)), 'Status ' + Format(Ordinal, 0, 9));
    end;

    local procedure Ordinals(Values: Text) Result: List of [Integer]
    var
        Value: Text;
        Ordinal: Integer;
    begin
        foreach Value in Values.Split(',') do begin
            Evaluate(Ordinal, Value);
            Result.Add(Ordinal);
        end;
    end;

    local procedure AssertGone(RunId: Guid; Name: Text)
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
    begin
        Assert.IsFalse(WriteRun.Get(RunId), 'Run: ' + Name);
        Batch.SetRange("Run ID", RunId);
        Assert.IsTrue(Batch.IsEmpty(), 'Batches: ' + Name);
        BatchRecord.SetRange("Run ID", RunId);
        Assert.IsTrue(BatchRecord.IsEmpty(), 'Record IDs: ' + Name);
    end;

    local procedure AssertKept(RunId: Guid; Name: Text)
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
    begin
        Assert.IsTrue(WriteRun.Get(RunId), 'Run: ' + Name);
        Batch.SetRange("Run ID", RunId);
        Assert.AreEqual(WriteRun."Batch Count", Batch.Count(), 'Batches: ' + Name);
        BatchRecord.SetRange("Run ID", RunId);
        Assert.AreEqual(WriteRun."Batch Count" + 1, BatchRecord.Count(), 'Record IDs: ' + Name);
    end;
}
