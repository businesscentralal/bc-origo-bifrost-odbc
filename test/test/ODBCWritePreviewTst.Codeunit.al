namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Issue 128: ODBC.WriteMapping.List and ODBC.Write.Preview. Own fixture rows and the mock transport only.</summary>
codeunit 98183 "ODBC Write Preview Tst ori"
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

    /// <summary>AC1: count, sample, batches and the stored preview, with no call to the other database and no business change.</summary>
    [Test]
    procedure Preview_CountsSamplesAndStoresTheRun()
    var
        WriteRun: Record "ODBC Write Run ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
        Batch: Record "ODBC Write Batch ori";
        Request: JsonObject;
        Response: JsonObject;
        Sample: JsonArray;
        Token: JsonToken;
        PreviewId: Guid;
    begin
        Initialize(7, 3);
        Response := Preview('{"mapping":"XM125"}');

        Assert.AreEqual('Success', Response.GetText('status'), Text(Response));
        Assert.AreEqual(7, Response.GetInteger('rowCount'), 'rowCount');
        Assert.AreEqual(3, Response.GetInteger('batchCount'), 'batchCount');
        Assert.AreEqual(0, Response.GetInteger('leftOutCount'), 'leftOutCount');
        Assert.IsFalse(Response.GetBoolean('writesEnabled'), 'Writes are off and the preview still works');
        Sample := Response.GetArray('sample');
        Assert.AreEqual(5, Sample.Count(), 'Sample size');
        Sample.Get(0, Token);
        Assert.AreEqual('{"Entry":1,"Name":"T1"}', Text(Token.AsObject().GetObject('values')), 'Values as they are sent');
        Assert.AreEqual(0, Mock.GetRequest(Request), 'Nothing is sent to the other database');

        Evaluate(PreviewId, Response.GetText('previewId'));
        WriteRun.Get(PreviewId);
        Assert.AreEqual(WriteRun.Status::Previewed, WriteRun.Status, 'Status');
        Assert.AreEqual(7, WriteRun."Expected Count", 'Expected count');
        Assert.AreEqual(0, WriteRun."Batch Count", 'Batches are made by the run');
        Assert.AreEqual(CopyStr(UserId(), 1, 50), WriteRun."User ID", 'User');
        BatchRecord.SetRange("Run ID", PreviewId);
        Assert.AreEqual(7, BatchRecord.Count(), 'Stored records');
        BatchRecord.SetRange("Batch No.", 0);
        Assert.AreEqual(7, BatchRecord.Count(), 'All in batch 0');
        Batch.SetRange("Run ID", PreviewId);
        Assert.IsTrue(Batch.IsEmpty(), 'No batch rows');
        Assert.AreEqual(7, Fixture.Count(), 'Source table unchanged');
        Finish();
    end;

    /// <summary>AC1: rows that cannot be sent are left out with their reasons, and the builder accepts every counted row.</summary>
    [Test]
    procedure Preview_LeavesOutWhatCannotBeSent()
    begin
        VerifyLeftOut(1033);
    end;

    /// <summary>AC1 in is-IS.</summary>
    [Test]
    procedure Preview_LeavesOutWhatCannotBeSent_1039()
    begin
        VerifyLeftOut(1039);
    end;

    local procedure VerifyLeftOut(Language: Integer)
    var
        BatchRecord: Record "ODBC Write Batch Record ori";
        Batches: Codeunit "ODBC Write Batches ori";
        Response: JsonObject;
        Reason: JsonToken;
        Ids: List of [Guid];
        PreviewId: Guid;
        Original: Integer;
    begin
        Initialize(3, 100);
        // Two rows share a key that differs in case only, and one key is blank.
        AddRow(4, 'T1 ');
        AddRow(5, '');
        Original := GlobalLanguage();
        GlobalLanguage(Language);
        Response := Preview('{"mapping":"XM125"}');
        GlobalLanguage(Original);

        Assert.AreEqual(2, Response.GetInteger('rowCount'), Text(Response));
        Assert.AreEqual(3, Response.GetInteger('leftOutCount'), Text(Response));
        Assert.AreEqual(3, Response.GetArray('leftOut').Count(), 'leftOut');
        Assert.AreEqual(2, Response.GetArray('leftOutReasons').Count(), 'One count per reason');
        Response.GetArray('leftOutReasons').Get(0, Reason);
        Assert.IsFalse(Text(Response.GetArray('leftOut')).Contains('T1'), 'No field values in the reasons');
        Evaluate(PreviewId, Response.GetText('previewId'));
        BatchRecord.SetRange("Run ID", PreviewId);
        BatchRecord.FindSet();
        repeat
            Ids.Add(BatchRecord."Record SystemId");
        until BatchRecord.Next() = 0;
        Batches.Build(Lib.MappingCode(), PreviewId, Ids);
        Assert.AreEqual(1, Batches.Count(), 'The builder accepts every counted row');
        Finish();
    end;

    /// <summary>AC1: filter and systemIds can only narrow, and the record order is the primary key.</summary>
    [Test]
    procedure Preview_FilterAndSystemIdsOnlyNarrow()
    var
        Response: JsonObject;
        Sample: JsonArray;
        Token: JsonToken;
    begin
        Initialize(9, 100);
        SetMappingFilter(2, 6);
        Response := Preview('{"mapping":"XM125","filter":"WHERE(Entry No.=FILTER(1..3))"}');
        Assert.AreEqual(2, Response.GetInteger('rowCount'), 'Both filters on the same field: ' + Text(Response));
        Response := Preview('{"mapping":"XM125","filter":"WHERE(Entry No.=FILTER(1..999))"}');
        Assert.AreEqual(5, Response.GetInteger('rowCount'), 'A wider filter does not widen: ' + Text(Response));

        Response := Preview('{"mapping":"XM125","systemIds":["' + IdOf(5) + '","' + IdOf(3) + '"]}');
        Assert.AreEqual(2, Response.GetInteger('rowCount'), Text(Response));
        Sample := Response.GetArray('sample');
        Sample.Get(0, Token);
        Assert.AreEqual(3, Token.AsObject().GetObject('values').GetInteger('Entry'), 'Primary key order');

        Response := Preview('{"mapping":"XM125","systemIds":[]}');
        Assert.AreEqual(0, Response.GetInteger('rowCount'), 'An empty list selects nothing: ' + Text(Response));
        Assert.AreEqual(0, Response.GetInteger('batchCount'), 'No batch');
        Response := Preview('{"mapping":"XM125","filter":""}');
        Assert.AreEqual(5, Response.GetInteger('rowCount'), 'An empty filter is no filter');
        Finish();
    end;

    /// <summary>Scope: sql, table and columns are refused, and so is every other unknown name. Nothing is stored.</summary>
    [Test]
    procedure Preview_RefusesSqlTableAndColumns()
    var
        WriteRun: Record "ODBC Write Run ori";
        Response: JsonObject;
        Name: Text;
        Names: List of [Text];
    begin
        Initialize(1, 100);
        Names.Add('sql');
        Names.Add('table');
        Names.Add('columns');
        Names.Add('expectedCount');
        foreach Name in Names do begin
            Response := Preview('{"mapping":"XM125","' + Name + '":"x"}');
            AssertRefused(Response, 'InvalidParameter', Name);
            Response := List('{"' + Name + '":"x"}');
            AssertRefused(Response, 'InvalidParameter', Name);
        end;
        WriteRun.SetRange("Mapping Code", Lib.MappingCode());
        Assert.IsTrue(WriteRun.IsEmpty(), 'No run row');
        Finish();
    end;

    /// <summary>Refusals of the parameters in en-US.</summary>
    [Test]
    procedure Preview_RefusesBadInput()
    begin
        VerifyBadInput(1033);
    end;

    /// <summary>Refusals of the parameters in is-IS.</summary>
    [Test]
    procedure Preview_RefusesBadInput_1039()
    begin
        VerifyBadInput(1039);
    end;

    local procedure VerifyBadInput(Language: Integer)
    var
        WriteRun: Record "ODBC Write Run ori";
        Original: Integer;
    begin
        Initialize(3, 100);
        SetMappingFilter(1, 2);
        Original := GlobalLanguage();
        GlobalLanguage(Language);
        AssertRefused(Preview('{}'), 'MissingParameter', 'mapping');
        AssertRefused(Preview('{"mapping":1}'), 'InvalidParameterFormat', 'mapping');
        AssertRefused(Preview('{"mapping":""}'), 'InvalidParameter', 'mapping');
        AssertRefused(Preview('{"mapping":"AAAAAAAAAAAAAAAAAAAAA"}'), 'InvalidParameter', 'mapping');
        AssertRefused(Preview('{"mapping":"XNONE"}'), 'RecordNotFound', 'mapping');
        AssertRefused(Preview('{"mapping":"XM125","filter":{}}'), 'InvalidParameterFormat', 'filter');
        AssertRefused(Preview('{"mapping":"XM125","filter":"WHERE(Text Value=FILTER(T1))"}'), 'InvalidParameter', 'filter');
        AssertRefused(Preview('{"mapping":"XM125","filter":"SORTING(Entry No.) WHERE(Entry No.=FILTER(1))"}'), 'InvalidParameter', 'filter');
        AssertRefused(Preview('{"mapping":"XM125","filter":"WHERE(Entry No.=FILTER(1)) ORDER(Descending)"}'), 'InvalidParameter', 'filter');
        AssertRefused(Preview('{"mapping":"XM125","filter":"Entry No.=1"}'), '', 'filter');
        AssertRefused(Preview('{"mapping":"XM125","filter":"WHERE(No Such Field=FILTER(1))"}'), '', 'filter');
        AssertRefused(Preview('{"mapping":"XM125","systemIds":"' + IdOf(1) + '"}'), 'InvalidParameterFormat', 'systemIds');
        AssertRefused(Preview('{"mapping":"XM125","systemIds":[{"systemId":"' + IdOf(1) + '"}]}'), 'InvalidParameterFormat', 'systemIds');
        AssertRefused(Preview('{"mapping":"XM125","systemIds":["nonsense"]}'), 'InvalidParameterFormat', 'systemIds');
        AssertRefused(Preview('{"mapping":"XM125","systemIds":["' + IdOf(1) + '","' + IdOf(1) + '"]}'), 'InvalidParameter', 'systemIds');
        // Outside the mapping filter, and a record that does not exist: the same answer.
        AssertRefused(Preview('{"mapping":"XM125","systemIds":["' + IdOf(3) + '"]}'), 'InvalidParameter', 'systemIds');
        AssertRefused(Preview('{"mapping":"XM125","systemIds":["11111111-1111-4111-8111-111111111111"]}'), 'InvalidParameter', 'systemIds');
        GlobalLanguage(Original);
        WriteRun.SetRange("Mapping Code", Lib.MappingCode());
        Assert.IsTrue(WriteRun.IsEmpty(), 'A refused preview stores nothing');
        Finish();
    end;

    /// <summary>A mapping that is not released, a source that cannot write and the row cap.</summary>
    [Test]
    procedure Preview_RefusesMappingSourceAndRowCap()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Source: Record "ODBC Source ori";
        WriteRun: Record "ODBC Write Run ori";
        Response: JsonObject;
    begin
        Initialize(3, 100);
        Source.Get(Lib.SourceCode());
        Source.Blocked := true;
        Source.Modify();
        AssertRefused(Preview('{"mapping":"XM125"}'), 'PreconditionFailed', 'mapping');
        Source.Blocked := false;
        Source.Modify();

        Lib.CreateMapping(Lib.OtherMappingCode(), Mapping);
        AssertRefused(Preview('{"mapping":"XM125B"}'), 'PreconditionFailed', 'mapping');

        Mapping.Get(Lib.MappingCode());
        Mapping."Row Cap" := 2;
        Mapping.Modify();
        Release(100);
        AssertRefused(Preview('{"mapping":"XM125"}'), 'LimitExceeded', 'filter');
        AssertRefused(Preview('{"mapping":"XM125","systemIds":["' + IdOf(1) + '","' + IdOf(2) + '","' + IdOf(3) + '"]}'), 'LimitExceeded', 'systemIds');
        Response := Preview('{"mapping":"XM125","filter":"WHERE(Entry No.=FILTER(1..2))"}');
        Assert.AreEqual(2, Response.GetInteger('rowCount'), 'At the cap: ' + Text(Response));
        WriteRun.SetRange("Mapping Code", Lib.MappingCode());
        Assert.AreEqual(1, WriteRun.Count(), 'Only the accepted preview is stored');
        Finish();
    end;

    /// <summary>List shows released mappings only, with no SQL, filter text or connection detail.</summary>
    [Test]
    procedure List_ShowsReleasedMappingsOnly()
    var
        Mapping: Record "ODBC Write Mapping ori";
        Response: JsonObject;
        Entry: JsonToken;
        Found: Integer;
        Answer: Text;
    begin
        Initialize(1, 100);
        SetMappingFilter(1, 77777);
        Lib.CreateMapping(Lib.OtherMappingCode(), Mapping);
        Response := List('{}');
        foreach Entry in Response.GetArray('mappings') do
            if Entry.AsObject().GetText('code') in [Lib.MappingCode(), Lib.OtherMappingCode()] then begin
                Found += 1;
                Assert.AreEqual(Lib.MappingCode(), Entry.AsObject().GetText('code'), 'Draft mappings are not listed');
                Assert.IsTrue(Entry.AsObject().GetBoolean('hasFilter'), 'hasFilter');
                Assert.AreEqual(2, Entry.AsObject().GetArray('columns').Count(), 'columns');
                Answer := Text(Entry.AsObject());
            end;
        Assert.AreEqual(1, Found, Text(Response));
        Assert.IsFalse(Answer.Contains('77777'), 'No filter text');
        Assert.IsFalse(Answer.Contains('write-alias'), 'No connection detail');
        Assert.IsFalse(Answer.Contains(Lib.SourceCode()), 'No source code');
        Assert.AreEqual(0, Mock.GetRequest(Response), 'No call');
        Finish();
    end;

    /// <summary>AC2: a closed field that is mapped, in the mapping filter or in the caller's filter refuses the preview.</summary>
    [Test]
    procedure Preview_RefusesClosedFields()
    begin
        VerifyClosedFields(1033);
    end;

    /// <summary>AC2 in is-IS.</summary>
    [Test]
    procedure Preview_RefusesClosedFields_1039()
    begin
        VerifyClosedFields(1039);
    end;

    local procedure VerifyClosedFields(Language: Integer)
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        WriteRun: Record "ODBC Write Run ori";
        Response: JsonObject;
        Original: Integer;
    begin
        Initialize(3, 100);
        Original := GlobalLanguage();
        GlobalLanguage(Language);

        CloseField(Fixture.FieldNo("Text Value"));
        Response := Preview('{"mapping":"XM125"}');
        AssertRefused(Response, 'PermissionDenied', '');
        Assert.IsFalse(Text(Response).Contains('T1'), 'No value');
        OpenFields();

        // Text Value 2 is not mapped; the mapping filter uses it.
        SetTextFilter();
        CloseField(Fixture.FieldNo("Text Value 2"));
        AssertRefused(Preview('{"mapping":"XM125"}'), 'PermissionDenied', '');
        OpenFields();

        // Entry No. is in the primary key, so the caller filters on Text Value, which is then closed.
        MappingField.Get(Lib.MappingCode(), Fixture.FieldNo("Text Value"));
        MappingField.Filterable := true;
        MappingField.Modify();
        Release(100);
        CloseField(Fixture.FieldNo("Text Value"));
        AssertRefused(Preview('{"mapping":"XM125","filter":"WHERE(Text Value=FILTER(T1))"}'), 'PermissionDenied', 'filter');
        OpenFields();

        GlobalLanguage(Original);
        WriteRun.SetRange("Mapping Code", Lib.MappingCode());
        Assert.IsTrue(WriteRun.IsEmpty(), 'Nothing stored');
        Finish();
    end;

    /// <summary>Both types work with BIFROST ODBCWrt ori, and are refused without it.</summary>
    [Test]
    procedure Preview_NeedsTheWritePermissionSet()
    var
        Response: JsonObject;
        ListResponse: JsonObject;
    begin
        Initialize(3, 100);
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCWrt ori');
        LowerPermissions.AddPermissionSet('ODBC Write Test ori');
        Response := Preview('{"mapping":"XM125"}');
        ListResponse := List('{}');
        LowerPermissions.SetOutsideO365Scope();
        Assert.AreEqual('Success', Response.GetText('status'), Text(Response));
        Assert.AreEqual(3, Response.GetInteger('rowCount'), Text(Response));
        Assert.AreEqual('Success', ListResponse.GetText('status'), Text(ListResponse));

        LowerPermissions.SetExactPermissionSet('BIFROST ODBCRead ori');
        Response := Preview('{"mapping":"XM125"}');
        ListResponse := List('{}');
        LowerPermissions.SetOutsideO365Scope();
        AssertRefused(Response, 'PermissionDenied', '');
        AssertRefused(ListResponse, 'PermissionDenied', '');

        // The administrator set reads the mappings but stores no run.
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCAdm ori');
        LowerPermissions.AddPermissionSet('ODBC Write Test ori');
        asserterror Preview('{"mapping":"XM125"}');
        LowerPermissions.SetOutsideO365Scope();
        Assert.ExpectedError('ODBC Write Run');
        Finish();
    end;

    local procedure Preview(Data: Text): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Handler: Codeunit "ODBC Write Preview ori";
    begin
        Prepare(TempArgument, Data);
        Handler.Preview(TempArgument);
        exit(TempArgument.GetResponseJson());
    end;

    local procedure List(Data: Text): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Handler: Codeunit "ODBC Write Preview ori";
    begin
        Prepare(TempArgument, Data);
        Handler.List(TempArgument);
        exit(TempArgument.GetResponseJson());
    end;

    local procedure Prepare(var TempArgument: Record "Message Argument ori" temporary; Data: Text)
    var
        Request: JsonObject;
    begin
        Request.ReadFrom(Data);
        TempArgument.Init();
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
    end;

    local procedure AssertRefused(Response: JsonObject; Code: Text; Parameter: Text)
    var
        Token: JsonToken;
    begin
        Assert.AreEqual('Error', Response.GetText('status'), Text(Response));
        if Code <> '' then
            Assert.AreEqual(Code, Response.GetText('code'), Text(Response));
        if Parameter <> '' then
            Assert.AreEqual(Parameter, Response.GetText('parameter'), Text(Response));
        Assert.IsTrue(Response.Get('nextStep', Token), 'nextStep: ' + Text(Response));
    end;

    local procedure Text(Value: JsonObject) Result: Text
    begin
        Value.WriteTo(Result);
    end;

    local procedure Text(Value: JsonArray) Result: Text
    begin
        Value.WriteTo(Result);
    end;

    local procedure IdOf(EntryNo: Integer): Text
    var
        Row: Record "ODBC Write Fixture ori";
    begin
        Row.Get(EntryNo);
        exit(DelChr(LowerCase(Format(Row.SystemId, 0, 4)), '=', '{}'));
    end;

    // Foundation's Field Access table is internal, so the rows are written by table number: 10077889.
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

    local procedure SetMappingFilter(FromEntry: Integer; ToEntry: Integer)
    var
        Filtered: Record "ODBC Write Fixture ori";
    begin
        Filtered.SetRange("Entry No.", FromEntry, ToEntry);
        StoreFilter(Filtered.GetView(false));
    end;

    local procedure SetTextFilter()
    var
        Filtered: Record "ODBC Write Fixture ori";
    begin
        Filtered.SetRange("Text Value 2", '');
        StoreFilter(Filtered.GetView(false));
    end;

    // A changed mapping is a draft, so it is released again.
    local procedure StoreFilter(View: Text)
    var
        Mapping: Record "ODBC Write Mapping ori";
    begin
        Mapping.Get(Lib.MappingCode());
        Mapping."Table Filter" := CopyStr(View, 1, MaxStrLen(Mapping."Table Filter"));
        Mapping.Modify();
        Release(100);
    end;

    local procedure AddRow(EntryNo: Integer; TextValue: Text)
    var
        Row: Record "ODBC Write Fixture ori";
    begin
        Row.Init();
        Row."Entry No." := EntryNo;
        Row."Text Value" := CopyStr(TextValue, 1, MaxStrLen(Row."Text Value"));
        Row.Insert();
    end;

    // A mapping of the fixture table, keyed on Text Value so that two records can share a key, with Entry No. filterable.
    local procedure Initialize(RowCount: Integer; RowsPerBatch: Integer)
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        Index: Integer;
    begin
        LowerPermissions.SetOutsideO365Scope();
        OpenFields();
        Finish();
        Lib.CreateFixture();
        MappingField.SetRange("Mapping Code", Lib.MappingCode());
        MappingField.DeleteAll();
        Lib.AddField(Lib.MappingCode(), Fixture.FieldNo("Entry No."), 'Entry', false);
        Lib.AddField(Lib.MappingCode(), Fixture.FieldNo("Text Value"), 'Name', true);
        MappingField.Get(Lib.MappingCode(), Fixture.FieldNo("Entry No."));
        MappingField.Filterable := true;
        MappingField.Modify();
        Mapping.Get(Lib.MappingCode());
        Mapping."Source Table ID" := Database::"ODBC Write Fixture ori";
        Mapping.Modify();
        Release(RowsPerBatch);
        for Index := 1 to RowCount do
            AddRow(Index, 'T' + Format(Index, 0, 9));
        Mock.Reset();
        Commit();
    end;

    // Mock.Reset removes the catalogue answers, so every release publishes them again.
    local procedure PublishCatalogue()
    begin
        Lib.ResetCatalogue();
        Lib.ClearCatalogue();
        Lib.AddColumn('Entry', 'int', 4, 'nullable');
        Lib.AddColumn('Name', 'nvarchar', 4096, '');
        Lib.AddColumn('BifrostRunId', 'uniqueidentifier', 16, 'nullable');
        Lib.AddColumn('BifrostBatchNo', 'int', 4, 'nullable');
        Lib.AddIndexColumn(1, 'Name');
    end;

    local procedure Release(RowsPerBatch: Integer)
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingRelease: Codeunit "ODBC Mapping Release ori";
    begin
        Mapping.Get(Lib.MappingCode());
        Mapping."Rows per Batch" := RowsPerBatch;
        Mapping.Modify();
        PublishCatalogue();
        ClientTypeStub.SetClientType(ClientType::Web);
        BindSubscription(ClientTypeStub);
        MappingRelease.Release(Mapping.Code);
        UnbindSubscription(ClientTypeStub);
        Mock.Reset();
        Commit();
    end;

    local procedure Finish()
    var
        WriteRun: Record "ODBC Write Run ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
    begin
        WriteRun.SetRange("Mapping Code", Lib.MappingCode());
        if WriteRun.FindSet() then
            repeat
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
