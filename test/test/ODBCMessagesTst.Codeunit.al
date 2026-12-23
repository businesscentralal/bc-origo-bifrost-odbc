namespace Origo.Bifrost.ODBC.Test;

using Microsoft.Foundation.Company;
using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.Globalization;
using System.Text;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Story #3: public dispatch, contracts, pre-transport refusals and secret protection in both locales.</summary>
codeunit 98140 "ODBC Messages Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Mock: Codeunit "ODBC Mock Transport ori";
        OriginalLanguage: Integer;
        OriginalDefaultLanguage: Text;
        LanguageId: Integer;
        FakeConnectionLbl: Label 'Driver={Mock};Server=example.invalid;Password=x-unit-only;', Locked = true;
        BlobIdentityLbl: Label '{"driverName":"Blob Driver","dbmsName":"BlobDB","dbmsVersion":"1.0","databaseInfo":{"databaseKind":"BC","navDatabase":true,"collation":"Icelandic_100_CS_AS","codePage":1252,"platformVersion":"29.0","databaseRole":"Tenant","companies":["XDemo"]}}', Locked = true;
        BlobPointerReplyLbl: Label '{"queryFileId":"0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d"}', Locked = true;
        BlobBadPointerReplyLbl: Label '{"queryFileId":"response-0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d"}', Locked = true;
        BlobNameLbl: Label 'response-0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d', Locked = true;
        FakeKeyLbl: Label 'MDEyMzQ1Njc4OWFiY2RlZg==', Locked = true;
        BinaryResultLbl: Label '{"columns":["id","name","picture"],"rows":[{"id":1,"name":"Bicycle","picture":"AAECAwT/"},{"id":2,"name":"Tent","picture":null}]}', Locked = true;

    /// <summary>Story #15 StagedBinaryParameter in LCID 1033.</summary>
    [Test]
    procedure StagedBinaryParameter_1033()
    begin
        Initialize(1033);
        VerifyStagedBinaryParameter();
        Cleanup();
    end;

    /// <summary>Story #15 StagedSqlAndText in LCID 1033.</summary>
    [Test]
    procedure StagedSqlAndText_1033()
    begin
        Initialize(1033);
        VerifyStagedSqlAndText();
        Cleanup();
    end;

    /// <summary>Story #15 StagedIdNotFound in LCID 1033.</summary>
    [Test]
    procedure StagedIdNotFound_1033()
    begin
        Initialize(1033);
        VerifyStagedIdNotFound();
        Cleanup();
    end;

    /// <summary>Story #15 StagedInputInvalid in LCID 1033.</summary>
    [Test]
    procedure StagedInputInvalid_1033()
    begin
        Initialize(1033);
        VerifyStagedInputInvalid();
        Cleanup();
    end;

    /// <summary>Story #15 StagedInputLimit in LCID 1033.</summary>
    [Test]
    procedure StagedInputLimit_1033()
    begin
        Initialize(1033);
        VerifyStagedInputLimit();
        Cleanup();
    end;

    /// <summary>Story #15 StagedSqlWriteRefused in LCID 1033.</summary>
    [Test]
    procedure StagedSqlWriteRefused_1033()
    begin
        Initialize(1033);
        VerifyStagedSqlWriteRefused();
        Cleanup();
    end;

    /// <summary>Story #15 StagedBinaryParameter in LCID 1039.</summary>
    [Test]
    procedure StagedBinaryParameter_1039()
    begin
        Initialize(1039);
        VerifyStagedBinaryParameter();
        Cleanup();
    end;

    /// <summary>Story #15 StagedSqlAndText in LCID 1039.</summary>
    [Test]
    procedure StagedSqlAndText_1039()
    begin
        Initialize(1039);
        VerifyStagedSqlAndText();
        Cleanup();
    end;

    /// <summary>Story #15 StagedIdNotFound in LCID 1039.</summary>
    [Test]
    procedure StagedIdNotFound_1039()
    begin
        Initialize(1039);
        VerifyStagedIdNotFound();
        Cleanup();
    end;

    /// <summary>Story #15 StagedInputInvalid in LCID 1039.</summary>
    [Test]
    procedure StagedInputInvalid_1039()
    begin
        Initialize(1039);
        VerifyStagedInputInvalid();
        Cleanup();
    end;

    /// <summary>Story #15 StagedInputLimit in LCID 1039.</summary>
    [Test]
    procedure StagedInputLimit_1039()
    begin
        Initialize(1039);
        VerifyStagedInputLimit();
        Cleanup();
    end;

    /// <summary>Story #15 StagedSqlWriteRefused in LCID 1039.</summary>
    [Test]
    procedure StagedSqlWriteRefused_1039()
    begin
        Initialize(1039);
        VerifyStagedSqlWriteRefused();
        Cleanup();
    end;

    /// <summary>Story #18 StagedOutput in LCID 1033.</summary>
    [Test]
    procedure StagedOutput_1033()
    begin
        Initialize(1033);
        VerifyStagedOutput();
        Cleanup();
    end;

    /// <summary>Story #18 InlineOutput in LCID 1033.</summary>
    [Test]
    procedure InlineOutput_1033()
    begin
        Initialize(1033);
        VerifyInlineOutput();
        Cleanup();
    end;

    /// <summary>Story #18 AutoStage in LCID 1033.</summary>
    [Test]
    procedure AutoStage_1033()
    begin
        Initialize(1033);
        VerifyAutoStage();
        Cleanup();
    end;

    /// <summary>Story #18 StagedSizeCap in LCID 1033.</summary>
    [Test]
    procedure StagedSizeCap_1033()
    begin
        Initialize(1033);
        VerifyStagedSizeCap();
        Cleanup();
    end;

    /// <summary>Story #18 InvalidOutput in LCID 1033.</summary>
    [Test]
    procedure InvalidOutput_1033()
    begin
        Initialize(1033);
        VerifyInvalidOutput();
        Cleanup();
    end;

    /// <summary>Story #18 StagingIdIsolation in LCID 1033.</summary>
    [Test]
    procedure StagingIdIsolation_1033()
    begin
        Initialize(1033);
        VerifyStagingIdIsolation();
        Cleanup();
    end;

    /// <summary>Story #18 StagedOutput in LCID 1039.</summary>
    [Test]
    procedure StagedOutput_1039()
    begin
        Initialize(1039);
        VerifyStagedOutput();
        Cleanup();
    end;

    /// <summary>Story #18 InlineOutput in LCID 1039.</summary>
    [Test]
    procedure InlineOutput_1039()
    begin
        Initialize(1039);
        VerifyInlineOutput();
        Cleanup();
    end;

    /// <summary>Story #18 AutoStage in LCID 1039.</summary>
    [Test]
    procedure AutoStage_1039()
    begin
        Initialize(1039);
        VerifyAutoStage();
        Cleanup();
    end;

    /// <summary>Story #18 StagedSizeCap in LCID 1039.</summary>
    [Test]
    procedure StagedSizeCap_1039()
    begin
        Initialize(1039);
        VerifyStagedSizeCap();
        Cleanup();
    end;

    /// <summary>Story #18 InvalidOutput in LCID 1039.</summary>
    [Test]
    procedure InvalidOutput_1039()
    begin
        Initialize(1039);
        VerifyInvalidOutput();
        Cleanup();
    end;

    /// <summary>Story #18 StagingIdIsolation in LCID 1039.</summary>
    [Test]
    procedure StagingIdIsolation_1039()
    begin
        Initialize(1039);
        VerifyStagingIdIsolation();
        Cleanup();
    end;

    /// <summary>Contracts in LCID 1033.</summary>
    [Test]
    procedure Contracts_1033()
    begin
        Initialize(1033);
        VerifyContracts();
        Cleanup();
    end;

    /// <summary>SourceList in LCID 1033.</summary>
    [Test]
    procedure SourceList_1033()
    begin
        Initialize(1033);
        VerifySourceList();
        Cleanup();
    end;

    /// <summary>SourceTest in LCID 1033.</summary>
    [Test]
    procedure SourceTest_1033()
    begin
        Initialize(1033);
        VerifySourceTest();
        Cleanup();
    end;

    /// <summary>A missing or null navDatabase is derived from databaseKind in LCID 1033.</summary>
    [Test]
    procedure MissingNavFlag_1033()
    begin
        Initialize(1033);
        VerifyMissingNavFlag();
        Cleanup();
    end;

    /// <summary>Schema in LCID 1033.</summary>
    [Test]
    procedure Schema_1033()
    begin
        Initialize(1033);
        VerifySchema();
        Cleanup();
    end;

    /// <summary>Query in LCID 1033.</summary>
    [Test]
    procedure Query_1033()
    begin
        Initialize(1033);
        VerifyQuery();
        Cleanup();
    end;

    /// <summary>EmptyRows in LCID 1033.</summary>
    [Test]
    procedure EmptyRows_1033()
    begin
        Initialize(1033);
        VerifyEmptyRows();
        Cleanup();
    end;

    /// <summary>RowCap in LCID 1033.</summary>
    [Test]
    procedure RowCap_1033()
    begin
        Initialize(1033);
        VerifyRowCap();
        Cleanup();
    end;

    /// <summary>UnknownBlocked in LCID 1033.</summary>
    [Test]
    procedure UnknownBlocked_1033()
    begin
        Initialize(1033);
        VerifyUnknownBlocked();
        Cleanup();
    end;

    /// <summary>InvalidInput in LCID 1033.</summary>
    [Test]
    procedure InvalidInput_1033()
    begin
        Initialize(1033);
        VerifyInvalidInput();
        Cleanup();
    end;

    /// <summary>SecretResponses in LCID 1033.</summary>
    [Test]
    procedure SecretResponses_1033()
    begin
        Initialize(1033);
        VerifySecretResponses();
        Cleanup();
    end;

    /// <summary>SecretErrors in LCID 1033.</summary>
    [Test]
    procedure SecretErrors_1033()
    begin
        Initialize(1033);
        VerifySecretErrors();
        Cleanup();
    end;

    /// <summary>QuotedSql in LCID 1033.</summary>
    [Test]
    procedure QuotedSql_1033()
    begin
        Initialize(1033);
        VerifyQuotedSql();
        Cleanup();
    end;

    /// <summary>Issue #28 AC20: ODBC.Query.Run UPDATE on an alias source that is not Read Only returns InvalidParameter/sql before transport (English).</summary>
    [Test]
    procedure Scenario_AC20_UpdateRefused_English()
    begin
        VerifyAliasUpdateRefused(1033);
    end;

    /// <summary>Issue #28 AC26: the ODBC.Query.Run contract says readOnly=true is sealed for alias sources (English).</summary>
    [Test]
    procedure Scenario_AC26_QueryRunContract_English()
    begin
        VerifySealedContract(1033, Enum::"Message Type ori"::"ODBC.Query.Run");
    end;

    /// <summary>Issue #28 AC27: the ODBC.Schema.Get contract says readOnly=true is sealed for alias sources (English).</summary>
    [Test]
    procedure Scenario_AC27_SchemaGetContract_English()
    begin
        VerifySealedContract(1033, Enum::"Message Type ori"::"ODBC.Schema.Get");
    end;

    /// <summary>Issue #28 AC20: ODBC.Query.Run UPDATE on an alias source that is not Read Only returns InvalidParameter/sql before transport (Icelandic).</summary>
    [Test]
    procedure Scenario_AC20_UpdateRefused_Icelandic()
    begin
        VerifyAliasUpdateRefused(1039);
    end;

    /// <summary>Issue #28 AC26: the ODBC.Query.Run contract says readOnly=true is sealed for alias sources (Icelandic).</summary>
    [Test]
    procedure Scenario_AC26_QueryRunContract_Icelandic()
    begin
        VerifySealedContract(1039, Enum::"Message Type ori"::"ODBC.Query.Run");
    end;

    /// <summary>Issue #28 AC27: the ODBC.Schema.Get contract says readOnly=true is sealed for alias sources (Icelandic).</summary>
    [Test]
    procedure Scenario_AC27_SchemaGetContract_Icelandic()
    begin
        VerifySealedContract(1039, Enum::"Message Type ori"::"ODBC.Schema.Get");
    end;

    local procedure VerifyAliasUpdateRefused(NewLanguageId: Integer)
    var
        Source: Record "ODBC Source ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Reply: JsonObject;
    begin
        // [SCENARIO] Agents stay read-only on alias sources even when the source is not Read Only.
        Initialize(NewLanguageId);
        Source.Get('XODBCMSG');
        Source."Database Alias" := 'localhost-master';
        Source."Read Only" := false;
        Source.Modify(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, '0123456789abcdef');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"UPDATE demo SET id=1"}');
        AssertProblem(Reply, 'InvalidParameter');
        if Reply.Contains('parameter') then
            Assert.AreEqual('sql', Reply.GetText('parameter'), 'Refused parameter')
        else
            Assert.AreEqual('sql', Reply.GetText('field'), 'Refused parameter');
        AssertCalls(0);
        Cleanup();
    end;

    /// <summary>Every published example names the sealed caller-string prerequisite in English.</summary>
    [Test]
    procedure Scenario_37_Examples_English()
    begin
        VerifyAgentExamples(1033);
    end;

    /// <summary>The examples provider has an Icelandic translation of the prerequisite.</summary>
    [Test]
    procedure Scenario_37_Examples_Icelandic()
    begin
        VerifyAgentExamples(1039);
    end;

    local procedure VerifyAgentExamples(NewLanguageId: Integer)
    var
        Parts: Codeunit "ODBC Contract Parts ori";
        Types: List of [Enum "Message Type ori"];
        MessageType: Enum "Message Type ori";
        Example: JsonToken;
        Examples: JsonArray;
        Title: Text;
    begin
        Initialize(NewLanguageId);
        Types.Add(Enum::"Message Type ori"::"ODBC.Source.List");
        Types.Add(Enum::"Message Type ori"::"ODBC.Source.Test");
        Types.Add(Enum::"Message Type ori"::"ODBC.Schema.Get");
        Types.Add(Enum::"Message Type ori"::"ODBC.Query.Run");
        foreach MessageType in Types do begin
            Examples := Parts.Examples(MessageType);
            Assert.IsTrue(Examples.Count() > 0, 'The message type has examples.');
            foreach Example in Examples do begin
                Title := Example.AsObject().GetText('title');
                Assert.IsTrue(Title.Contains('1.0.53'), 'Every example names the minimum agent version.');
                if NewLanguageId = 1039 then
                    Assert.IsTrue(Title.Contains('innsiglaðir'), 'Icelandic example text explains sealed caller connection strings.')
                else
                    Assert.IsTrue(Title.Contains('connection strings are sealed'), 'English example text explains sealed caller connection strings.');
                VerifyPortableExample(Example.AsObject(), Title);
            end;
        end;
        Cleanup();
    end;

    /// <summary>#109: an example runs on any source from ODBC.Source.List with only source substituted.</summary>
    local procedure VerifyPortableExample(Example: JsonObject; Title: Text)
    var
        RequestToken: JsonToken;
        RequestText: Text;
    begin
        Assert.IsTrue(Example.Get('request', RequestToken), 'The example has a request.');
        RequestToken.WriteTo(RequestText);
        Assert.IsFalse(RequestText.Contains('Products'), 'No example reads a Products object (#109).');
        Assert.IsFalse(RequestText.Contains('LegacyNotes'), 'No example reads a LegacyNotes object (#109).');
        Assert.IsFalse(RequestText.Contains('FROM Notes'), 'No example reads a Notes object (#109).');
        Assert.IsFalse(RequestText.Contains('Documents'), 'No example reads a Documents object (#109).');
        Assert.IsFalse(RequestText.Replace('"stagingId":"@', '').Contains('"stagingId":"'), 'No example sends a literal stagingId; a workflow step passes @N.stagingId (#109).');
        Assert.IsFalse(RequestText.Replace('"sqlStagingId":"@', '').Contains('"sqlStagingId":"'), 'No example sends a literal sqlStagingId; a workflow step passes @N.stagingId (#109).');
        if RequestText.Contains('"source":') then begin
            Assert.IsTrue(RequestText.Contains('"source":"XDEMO"'), 'Every source-taking example uses the one placeholder XDEMO (#109).');
            Assert.IsTrue(Title.Contains('ODBC.Source.List sources[].code'), 'Every source-taking example says how to replace the source placeholder (#109).');
        end;
        if RequestText.Contains('@10.stagingId') then
            Assert.IsTrue(RequestText.Contains('"step":10'), 'A staged id comes from an earlier step of the same workflow example (#109).');
    end;

    local procedure VerifySealedContract(NewLanguageId: Integer; MessageType: Enum "Message Type ori")
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
    begin
        Initialize(NewLanguageId);
        Contracts.GetContract(MessageType, Contract);
        Assert.IsTrue(Contract.GetObject('effect').GetText('changes').Contains('readOnly=true is sealed'), 'Effect says readOnly=true is sealed for alias sources');
        Assert.IsTrue(Contract.GetObject('effect').GetText('changes').Contains('1.0.53'), 'Effect names the minimum agent version');
        Assert.IsTrue(Format(Contract.GetArray('examples')).Contains('1.0.53'), 'Examples name the minimum agent version.');
        Assert.IsTrue(Contract.GetObject('effect').GetText('changes').Contains('connection-string sources'), 'Effect names connection-string sources (#37 AC5)');
        Cleanup();
    end;

    /// <summary>Refuses Insert before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseInsert_1033()
    begin
        Initialize(1033);
        AssertRefused('INSERT INTO demo VALUES (1)');
        Cleanup();
    end;

    /// <summary>Refuses Update before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseUpdate_1033()
    begin
        Initialize(1033);
        AssertRefused('UPDATE demo SET id=1');
        Cleanup();
    end;

    /// <summary>Refuses Delete before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseDelete_1033()
    begin
        Initialize(1033);
        AssertRefused('DELETE FROM demo');
        Cleanup();
    end;

    /// <summary>Refuses Merge before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseMerge_1033()
    begin
        Initialize(1033);
        AssertRefused('MERGE INTO demo USING demo2 ON 1=1 WHEN MATCHED THEN DELETE');
        Cleanup();
    end;

    /// <summary>Refuses DDL before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseDDL_1033()
    begin
        Initialize(1033);
        AssertRefused('CREATE TABLE demo (id int)');
        Cleanup();
    end;

    /// <summary>Refuses Alter before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseAlter_1033()
    begin
        Initialize(1033);
        AssertRefused('ALTER TABLE demo ADD id int');
        Cleanup();
    end;

    /// <summary>Refuses Drop before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseDrop_1033()
    begin
        Initialize(1033);
        AssertRefused('DROP TABLE demo');
        Cleanup();
    end;

    /// <summary>Refuses Exec before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseExec_1033()
    begin
        Initialize(1033);
        AssertRefused('EXEC demo');
        Cleanup();
    end;

    /// <summary>Refuses Multiple before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseMultiple_1033()
    begin
        Initialize(1033);
        AssertRefused('SELECT 1; SELECT 2');
        Cleanup();
    end;

    /// <summary>Refuses SelectInto before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseSelectInto_1033()
    begin
        Initialize(1033);
        AssertRefused('SELECT id INTO demo2 FROM demo');
        Cleanup();
    end;

    /// <summary>Refuses EmbeddedWrite before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseEmbeddedWrite_1033()
    begin
        Initialize(1033);
        AssertRefused('SELECT 1 UNION DELETE FROM demo');
        Cleanup();
    end;

    /// <summary>Refuses Comments before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseComments_1033()
    begin
        Initialize(1033);
        AssertRefused('SELECT 1 /* comment */');
        Cleanup();
    end;

    /// <summary>Refuses CommentPrefix before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseCommentPrefix_1033()
    begin
        Initialize(1033);
        AssertRefused('-- comment SELECT 1');
        Cleanup();
    end;

    /// <summary>Refuses UnclosedQuote before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseUnclosedQuote_1033()
    begin
        Initialize(1033);
        AssertRefused('SELECT ''open');
        Cleanup();
    end;

    /// <summary>Refuses OutputFile before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseOutputFile_1033()
    begin
        Initialize(1033);
        AssertRefused('SELECT 1 INTO OUTFILE ''demo''');
        Cleanup();
    end;

    /// <summary>Refuses ParameterMismatch before transport in LCID 1033.</summary>
    [Test]
    procedure RefuseParameterMismatch_1033()
    begin
        Initialize(1033);
        AssertRefused('SELECT ?');
        Cleanup();
    end;

    /// <summary>Contracts in LCID 1039.</summary>
    [Test]
    procedure Contracts_1039()
    begin
        Initialize(1039);
        VerifyContracts();
        Cleanup();
    end;

    /// <summary>SourceList in LCID 1039.</summary>
    [Test]
    procedure SourceList_1039()
    begin
        Initialize(1039);
        VerifySourceList();
        Cleanup();
    end;

    /// <summary>SourceTest in LCID 1039.</summary>
    [Test]
    procedure SourceTest_1039()
    begin
        Initialize(1039);
        VerifySourceTest();
        Cleanup();
    end;

    /// <summary>A missing or null navDatabase is derived from databaseKind in LCID 1039.</summary>
    [Test]
    procedure MissingNavFlag_1039()
    begin
        Initialize(1039);
        VerifyMissingNavFlag();
        Cleanup();
    end;

    /// <summary>Schema in LCID 1039.</summary>
    [Test]
    procedure Schema_1039()
    begin
        Initialize(1039);
        VerifySchema();
        Cleanup();
    end;

    /// <summary>Query in LCID 1039.</summary>
    [Test]
    procedure Query_1039()
    begin
        Initialize(1039);
        VerifyQuery();
        Cleanup();
    end;

    /// <summary>EmptyRows in LCID 1039.</summary>
    [Test]
    procedure EmptyRows_1039()
    begin
        Initialize(1039);
        VerifyEmptyRows();
        Cleanup();
    end;

    /// <summary>RowCap in LCID 1039.</summary>
    [Test]
    procedure RowCap_1039()
    begin
        Initialize(1039);
        VerifyRowCap();
        Cleanup();
    end;

    /// <summary>UnknownBlocked in LCID 1039.</summary>
    [Test]
    procedure UnknownBlocked_1039()
    begin
        Initialize(1039);
        VerifyUnknownBlocked();
        Cleanup();
    end;

    /// <summary>InvalidInput in LCID 1039.</summary>
    [Test]
    procedure InvalidInput_1039()
    begin
        Initialize(1039);
        VerifyInvalidInput();
        Cleanup();
    end;

    /// <summary>SecretResponses in LCID 1039.</summary>
    [Test]
    procedure SecretResponses_1039()
    begin
        Initialize(1039);
        VerifySecretResponses();
        Cleanup();
    end;

    /// <summary>SecretErrors in LCID 1039.</summary>
    [Test]
    procedure SecretErrors_1039()
    begin
        Initialize(1039);
        VerifySecretErrors();
        Cleanup();
    end;

    /// <summary>QuotedSql in LCID 1039.</summary>
    [Test]
    procedure QuotedSql_1039()
    begin
        Initialize(1039);
        VerifyQuotedSql();
        Cleanup();
    end;

    /// <summary>Refuses Insert before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseInsert_1039()
    begin
        Initialize(1039);
        AssertRefused('INSERT INTO demo VALUES (1)');
        Cleanup();
    end;

    /// <summary>Refuses Update before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseUpdate_1039()
    begin
        Initialize(1039);
        AssertRefused('UPDATE demo SET id=1');
        Cleanup();
    end;

    /// <summary>Refuses Delete before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseDelete_1039()
    begin
        Initialize(1039);
        AssertRefused('DELETE FROM demo');
        Cleanup();
    end;

    /// <summary>Refuses Merge before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseMerge_1039()
    begin
        Initialize(1039);
        AssertRefused('MERGE INTO demo USING demo2 ON 1=1 WHEN MATCHED THEN DELETE');
        Cleanup();
    end;

    /// <summary>Refuses DDL before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseDDL_1039()
    begin
        Initialize(1039);
        AssertRefused('CREATE TABLE demo (id int)');
        Cleanup();
    end;

    /// <summary>Refuses Alter before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseAlter_1039()
    begin
        Initialize(1039);
        AssertRefused('ALTER TABLE demo ADD id int');
        Cleanup();
    end;

    /// <summary>Refuses Drop before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseDrop_1039()
    begin
        Initialize(1039);
        AssertRefused('DROP TABLE demo');
        Cleanup();
    end;

    /// <summary>Refuses Exec before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseExec_1039()
    begin
        Initialize(1039);
        AssertRefused('EXEC demo');
        Cleanup();
    end;

    /// <summary>Refuses Multiple before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseMultiple_1039()
    begin
        Initialize(1039);
        AssertRefused('SELECT 1; SELECT 2');
        Cleanup();
    end;

    /// <summary>Refuses SelectInto before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseSelectInto_1039()
    begin
        Initialize(1039);
        AssertRefused('SELECT id INTO demo2 FROM demo');
        Cleanup();
    end;

    /// <summary>Refuses EmbeddedWrite before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseEmbeddedWrite_1039()
    begin
        Initialize(1039);
        AssertRefused('SELECT 1 UNION DELETE FROM demo');
        Cleanup();
    end;

    /// <summary>Refuses Comments before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseComments_1039()
    begin
        Initialize(1039);
        AssertRefused('SELECT 1 /* comment */');
        Cleanup();
    end;

    /// <summary>Refuses CommentPrefix before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseCommentPrefix_1039()
    begin
        Initialize(1039);
        AssertRefused('-- comment SELECT 1');
        Cleanup();
    end;

    /// <summary>Refuses UnclosedQuote before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseUnclosedQuote_1039()
    begin
        Initialize(1039);
        AssertRefused('SELECT ''open');
        Cleanup();
    end;

    /// <summary>Refuses OutputFile before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseOutputFile_1039()
    begin
        Initialize(1039);
        AssertRefused('SELECT 1 INTO OUTFILE ''demo''');
        Cleanup();
    end;

    /// <summary>Refuses ParameterMismatch before transport in LCID 1039.</summary>
    [Test]
    procedure RefuseParameterMismatch_1039()
    begin
        Initialize(1039);
        AssertRefused('SELECT ?');
        Cleanup();
    end;

    /// <summary>Refuses a second top-level SELECT even without a statement delimiter, LCID 1033.</summary>
    [Test]
    procedure RefuseSecondSelect_1033()
    begin
        Initialize(1033);
        AssertRefused('SELECT 1 SELECT 2');
        Cleanup();
    end;

    /// <summary>Refuses a second top-level SELECT even without a statement delimiter, LCID 1039.</summary>
    [Test]
    procedure RefuseSecondSelect_1039()
    begin
        Initialize(1039);
        AssertRefused('SELECT 1 SELECT 2');
        Cleanup();
    end;

    /// <summary>Refuses ambiguous DollarQuotes dialect quoting before transport, LCID 1033.</summary>
    [Test]
    procedure RefuseDollarQuotes_1033()
    begin
        Initialize(1033);
        AssertRefused('SELECT $$''$$;DELETE FROM demo;--''');
        Cleanup();
    end;

    /// <summary>Refuses ambiguous BackslashQuotes dialect quoting before transport, LCID 1033.</summary>
    [Test]
    procedure RefuseBackslashQuotes_1033()
    begin
        Initialize(1033);
        AssertRefused('SELECT ''\'' '';DELETE FROM demo;--''');
        Cleanup();
    end;

    /// <summary>Refuses ambiguous DollarQuotes dialect quoting before transport, LCID 1039.</summary>
    [Test]
    procedure RefuseDollarQuotes_1039()
    begin
        Initialize(1039);
        AssertRefused('SELECT $$''$$;DELETE FROM demo;--''');
        Cleanup();
    end;

    /// <summary>Refuses ambiguous BackslashQuotes dialect quoting before transport, LCID 1039.</summary>
    [Test]
    procedure RefuseBackslashQuotes_1039()
    begin
        Initialize(1039);
        AssertRefused('SELECT ''\'' '';DELETE FROM demo;--''');
        Cleanup();
    end;

    /// <summary>Ordinary scalar text survives secret filtering in LCID 1033.</summary>
    [Test]
    procedure ResultValues_1033()
    begin
        Initialize(1033);
        VerifyResultValues();
        Cleanup();
    end;

    /// <summary>Ordinary scalar text survives secret filtering in LCID 1039.</summary>
    [Test]
    procedure ResultValues_1039()
    begin
        Initialize(1039);
        VerifyResultValues();
        Cleanup();
    end;

    local procedure VerifyResultValues()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Secrets: Codeunit "ODBC Secret Mgt ori";
        Reply: JsonObject;
        Payload: JsonObject;
        Row: JsonObject;
        Rows: JsonArray;
        Item: JsonToken;
        Body: Text;
        LongText: Text;
    begin
        // [GIVEN] Configured fake secrets and ordinary URL, key=value and >256-character data.
        // Messages use public dispatch; there is no corresponding UI action.
        LongText := PadStr('description=', 257, 'x');
        Row.Add('url', 'https://public.invalid/docs');
        Row.Add('key=value', 'key=value');
        Row.Add('long', LongText);
        Row.Add('embedded', LongText + 'fake-relay-key' + ' tail');
        Row.Add('adjacent', 'fake-relay-key' + 'fake-relay-key');
        Row.Add('number', 7);
        Row.Add('boolean', true);
        Row.Add('empty', '');
        Rows.Add(Row);
        Payload.Add('rows', Rows);
        Payload.WriteTo(Body);
        Mock.SetResponse(Body);

        // [WHEN] Query and schema results pass through the message handler.
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo"}');
        AssertSuccess(Reply);
        Reply.GetArray('rows').Get(0, Item);
        AssertResultValues(Item.AsObject(), LongText);
        Clear(Payload);
        Payload.Add('objects', Rows);
        Payload.Add('dbmsName', 'dbms=value');
        Payload.WriteTo(Body);
        Mock.SetResponse(Body);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Schema.Get", '{"source":"XODBCMSG"}');
        AssertSuccess(Reply);
        Reply.GetArray('objects').Get(0, Item);
        AssertResultValues(Item.AsObject(), LongText);
        Assert.AreEqual('dbms=value', Reply.GetText('dbmsName'), 'Schema identity preserved');

        // [THEN] Source identity and descriptions also preserve ordinary URL/key=value data.
        Mock.SetResponse('{"driverName":"driver=value","dbmsName":"https://public.invalid/db","dbmsVersion":"version=1"}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        AssertSuccess(Reply);
        Assert.AreEqual('driver=value', Reply.GetText('driverName'), 'Driver identity preserved');
        Assert.AreEqual('https://public.invalid/db', Reply.GetText('dbmsName'), 'DBMS URL preserved');
        Assert.AreEqual('version=1', Reply.GetText('dbmsVersion'), 'Version preserved');
        Source.Get('XODBCMSG');
        Source.Description := 'https://public.invalid/docs?key=value';
        Source.Modify();
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.List", '{}');
        AssertSuccess(Reply);
        foreach Item in Reply.GetArray('sources') do
            if Item.AsObject().GetText('code') = Source.Code then begin
                Assert.AreEqual(Source.Description, Item.AsObject().GetText('description'), 'Source description preserved');
                Assert.AreEqual('driver=value', Item.AsObject().GetText('driverName'), 'Cached driver preserved');
                Assert.AreEqual('https://public.invalid/db', Item.AsObject().GetText('dbmsName'), 'Cached DBMS preserved');
            end;
        // [GIVEN] An embedded stored secret that is itself longer than the diagnostic bound.
        Relay.Get(Source."Relay Connection Code");
        Secrets.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, LongText);
        Clear(Payload);
        Clear(Row);
        Clear(Rows);
        Row.Add('longSecret', 'prefix ' + LongText + ' suffix');
        Rows.Add(Row);
        Payload.Add('rows', Rows);
        Payload.WriteTo(Body);
        Mock.SetResponse(Body);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo"}');
        AssertSuccess(Reply);
        Reply.GetArray('rows').Get(0, Item);
        Assert.AreEqual('prefix [redacted] suffix', Item.AsObject().GetText('longSecret'), 'Embedded secrets longer than 256 characters are removed');
    end;

    local procedure AssertResultValues(Row: JsonObject; LongText: Text)
    begin
        Assert.AreEqual('https://public.invalid/docs', Row.GetText('url'), 'URL preserved');
        Assert.AreEqual('key=value', Row.GetText('key=value'), 'Property name and value preserved');
        Assert.AreEqual(LongText, Row.GetText('long'), '257-character scalar preserved');
        Assert.AreEqual(LongText + '[redacted] tail', Row.GetText('embedded'), 'Secret after diagnostic boundary removed without losing ordinary text');
        Assert.AreEqual('[redacted][redacted]', Row.GetText('adjacent'), 'Repeated adjacent secrets removed');
        Assert.AreEqual(7, Row.GetInteger('number'), 'Numeric type preserved');
        Assert.IsTrue(Row.GetBoolean('boolean'), 'Boolean type preserved');
        Assert.AreEqual('', Row.GetText('empty'), 'Empty text preserved');
    end;

    /// <summary>Data values with URLs, key=value text and long text are returned unchanged in LCID 1033.</summary>
    [Test]
    procedure DataPreserved_1033()
    begin
        Initialize(1033);
        VerifyDataPreserved();
        Cleanup();
    end;

    /// <summary>The Read role caches the Source.Test identity through the handler but cannot edit the source in LCID 1033.</summary>
    [Test]
    procedure ReadRoleSourceTest_1033()
    begin
        Initialize(1033);
        VerifyReadRoleSourceTest();
        Cleanup();
    end;

    /// <summary>Data values with URLs, key=value text and long text are returned unchanged in LCID 1039.</summary>
    [Test]
    procedure DataPreserved_1039()
    begin
        Initialize(1039);
        VerifyDataPreserved();
        Cleanup();
    end;

    /// <summary>The Read role caches the Source.Test identity through the handler but cannot edit the source in LCID 1039.</summary>
    [Test]
    procedure ReadRoleSourceTest_1039()
    begin
        Initialize(1039);
        VerifyReadRoleSourceTest();
        Cleanup();
    end;

    /// <summary>Issue 50 AC1: a complete Query.Run with an unchanged 1,806-character XML cell returns it exact, well below the 180-second client cap, in LCID 1033.</summary>
    [Test]
    procedure Scenario_50_QueryRunLongXmlCell_1033()
    begin
        Initialize(1033);
        VerifyQueryRunLongXmlCell();
        Cleanup();
    end;

    /// <summary>Issue 50 AC1 in LCID 1039.</summary>
    [Test]
    procedure Scenario_50_QueryRunLongXmlCell_1039()
    begin
        Initialize(1039);
        VerifyQueryRunLongXmlCell();
        Cleanup();
    end;

    /// <summary>Issue 50 AC1: the row sanitizer alone returns the unchanged 1,806-character XML cell within 5 seconds in LCID 1033 (test duration = sanitizer time).</summary>
    [Test]
    procedure Scenario_50_SanitizeLongXmlCell_1033()
    begin
        Initialize(1033);
        VerifySanitizeLongXmlCell();
        Cleanup();
    end;

    /// <summary>Issue 50 AC1 sanitizer timing in LCID 1039.</summary>
    [Test]
    procedure Scenario_50_SanitizeLongXmlCell_1039()
    begin
        Initialize(1039);
        VerifySanitizeLongXmlCell();
        Cleanup();
    end;

    local procedure VerifySanitizeLongXmlCell()
    var
        Source: Record "ODBC Source ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Xml: Text;
        Started: DateTime;
        ElapsedMs: Duration;
    begin
        Xml := LongXmlCell();
        Source.Get('XODBCMSG');
        Started := CurrentDateTime();
        Assert.AreEqual(Xml, SecretMgt.RedactValue(Source, Xml), 'Nonmatching XML cell is unchanged by the sanitizer');
        ElapsedMs := CurrentDateTime() - Started;
        Assert.IsTrue(ElapsedMs < 5000, 'Sanitizing one 1,806-character cell finishes within 5 seconds');
    end;

    local procedure LongXmlCell() Xml: Text
    begin
        while StrLen(Xml) < 1806 do
            Xml += '<item id="' + Format(StrLen(Xml)) + '">value</item>';
        Xml := CopyStr(Xml, 1, 1806);
    end;

    local procedure VerifyQueryRunLongXmlCell()
    var
        Reply: JsonObject;
        Xml: Text;
        Started: DateTime;
        ElapsedMs: Duration;
    begin
        Xml := LongXmlCell();
        Mock.SetResponse('{"columns":["doc"],"rows":[{"doc":"' + Xml.Replace('"', '\"') + '"}]}');
        Started := CurrentDateTime();
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT doc FROM demo","maxRows":1}');
        ElapsedMs := CurrentDateTime() - Started;
        AssertSuccess(Reply);
        Assert.AreEqual(Xml, Reply.GetArray('rows').GetObject(0).GetText('doc'), 'Nonmatching XML cell returned unchanged');
        Assert.IsTrue(ElapsedMs < 180000, 'Complete Query.Run finishes below the 180-second client cap');
        Assert.IsTrue(ElapsedMs < 30000, 'Complete Query.Run with one 1,806-character cell stays bounded');
    end;

    local procedure VerifyDataPreserved()
    var
        Reply: JsonObject;
        Row: JsonObject;
        LongText: Text;
        Index: Integer;
    begin
        for Index := 1 to 30 do
            LongText += 'Long text ' + Format(Index mod 10);
        Mock.SetResponse('{"driverName":"Driver=Mock","dbmsName":"MockDB=1","dbmsVersion":"https://example.org/v1"}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        AssertSuccess(Reply);
        Assert.AreEqual('Driver=Mock', Reply.GetText('driverName'), 'Driver identity with = preserved');
        Assert.AreEqual('https://example.org/v1', Reply.GetText('dbmsVersion'), 'Version URL preserved');
        Mock.SetResponse('{"dbmsName":"MockDB","objects":[{"name":"demo","type":"TABLE","remarks":"key=value https://example.org/doc"}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Schema.Get", '{"source":"XODBCMSG"}');
        AssertSuccess(Reply);
        Assert.AreEqual('key=value https://example.org/doc', Reply.GetArray('objects').GetObject(0).GetText('remarks'), 'Catalogue text preserved');
        Mock.SetResponse('{"columns":["url","pair","long","mixed"],"rows":[{"url":"https://example.org/a?b=c","pair":"key=value","long":"' + LongText + '","mixed":"before fake-relay-key after=1"}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT url, pair, long, mixed FROM demo","maxRows":1}');
        AssertSuccess(Reply);
        Row := Reply.GetArray('rows').GetObject(0);
        Assert.AreEqual('https://example.org/a?b=c', Row.GetText('url'), 'URL cell preserved');
        Assert.AreEqual('key=value', Row.GetText('pair'), 'key=value cell preserved');
        Assert.IsTrue(StrLen(LongText) > 256, 'Long fixture exceeds the diagnostic bound');
        Assert.AreEqual(LongText, Row.GetText('long'), 'Long cell preserved');
        Assert.AreEqual('before [redacted] after=1', Row.GetText('mixed'), 'Only the embedded secret is redacted');
    end;

    local procedure VerifyReadRoleSourceTest()
    var
        Source: Record "ODBC Source ori";
        TempArgument: Record "Message Argument ori" temporary;
        Handler: Codeunit "ODBC Message Handler ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
        CanEdit: Boolean;
    begin
        Mock.SetResponse('{"driverName":"Read Role Driver","dbmsName":"ReadRoleDB","dbmsVersion":"1.0","databaseInfo":{"databaseKind":"BC","navDatabase":true,"collation":"Icelandic_100_CS_AS","codePage":1252,"platformVersion":"29.0","databaseRole":"Tenant","companies":["XDemo"]}}');
        Request.Add('source', 'XODBCMSG');
        TempArgument.Init();
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCRead ori');
        CanEdit := Source.WritePermission();
        Handler.Execute(Enum::"Message Type ori"::"ODBC.Source.Test", TempArgument);
        LowerPermissions.SetOutsideO365Scope();
        Assert.IsFalse(CanEdit, 'The Read role must not have write permission on sources.');
        Source.Get('XODBCMSG');
        Assert.AreEqual('ReadRoleDB', Source."DBMS Name", 'Handler caches the identity under the Read role');
        Assert.AreEqual('Read Role Driver', Source."Driver Name", 'Handler caches the driver under the Read role');
        Assert.AreEqual(Source."Database Kind"::BC, Source."Database Kind", 'Read role stores detection through the handler');
        Assert.AreEqual(1252, Source."Code Page", 'Read role stores the code page');
        // Last step: asserterror rolls back the uncommitted fixture together with the refused edit.
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCRead ori');
        Source."Read Only" := false;
        asserterror Source.Modify();
        LowerPermissions.SetOutsideO365Scope();
    end;

    local procedure VerifyStagedOutput()
    var
        Inline: JsonObject;
        Staged: JsonObject;
        Expected: JsonObject;
        ExpectedText: Text;
        StagedText: Text;
        ContentType: Text;
        FileName: Text;
        ByteSize: BigInteger;
    begin
        // [GIVEN] A result with a binary column (base64 from the agent) on the mock transport.
        Mock.SetResponse(BinaryResultLbl);
        // [WHEN] The same query runs inline and staged.
        Inline := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id, name, picture FROM demo"}');
        AssertSuccess(Inline);
        Mock.SetResponse(BinaryResultLbl);
        Staged := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id, name, picture FROM demo","output":"staged"}');
        AssertSuccess(Staged);
        // [THEN] The staged response carries the reference and metadata but no rows.
        Assert.IsTrue(Staged.GetBoolean('staged'), 'Staged flag');
        Assert.IsFalse(Staged.Contains('rows'), 'No rows in a staged response');
        Assert.AreEqual(2, Staged.GetInteger('rowCount'), 'Staged row count');
        Assert.AreEqual(3, Staged.GetArray('columns').Count(), 'Staged columns');
        Assert.AreEqual('application/json', Staged.GetText('contentType'), 'Staged content type');
        // [THEN] The staging row holds exactly the inline JSON shape, binary column as base64.
        ByteSize := TakeStaged(Staged, StagedText, ContentType, FileName);
        Assert.AreEqual(Staged.GetBigInteger('byteSize'), ByteSize, 'byteSize matches the staged bytes');
        Assert.AreEqual('application/json', ContentType, 'Stored content type');
        Assert.IsTrue(FileName.StartsWith('XODBCMSG-') and FileName.EndsWith('.json') and (StrLen(FileName) = StrLen('XODBCMSG-yyyyMMddHHmmss.json')), 'File name pattern: ' + FileName);
        Expected.Add('columns', Inline.GetArray('columns'));
        Expected.Add('rows', Inline.GetArray('rows'));
        Expected.WriteTo(ExpectedText);
        Assert.AreEqual(ExpectedText, StagedText, 'Staged content equals inline output');
        Assert.AreEqual('AAECAwT/', Inline.GetArray('rows').GetObject(0).GetText('picture'), 'Binary stays base64 inline');
        Assert.IsTrue(StagedText.Contains('"picture":"AAECAwT/"'), 'Binary stays base64 staged');
    end;

    local procedure VerifyInlineOutput()
    var
        Reply: JsonObject;
    begin
        // [GIVEN] A small result under the default 1 MB inline limit.
        Mock.SetResponse(BinaryResultLbl);
        // [WHEN] output is inline explicitly and by default.
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo","output":"inline"}');
        // [THEN] The response is unchanged: rows present, no staging reference.
        AssertSuccess(Reply);
        Assert.IsFalse(Reply.GetBoolean('staged'), 'Not staged');
        Assert.IsFalse(Reply.Contains('stagingId'), 'No stagingId inline');
        Assert.AreEqual(2, Reply.GetArray('rows').Count(), 'Rows present');
        Mock.SetResponse(BinaryResultLbl);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo"}');
        AssertSuccess(Reply);
        Assert.IsFalse(Reply.GetBoolean('staged'), 'Default output is inline');
        Assert.AreEqual(2, Reply.GetInteger('rowCount'), 'Inline row count');
    end;

    local procedure VerifyAutoStage()
    var
        Source: Record "ODBC Source ori";
        Reply: JsonObject;
        Body: Text;
        StagedText: Text;
        ContentType: Text;
        FileName: Text;
    begin
        // [GIVEN] A source with a 1 KB inline limit and a result of 100 short rows, about 2 KB.
        // Short cell values keep the per-value secret scan (RedactValue, quadratic in the value length) fast.
        Source.Get('XODBCMSG');
        Assert.AreEqual(1024, Source."Inline Result Limit (KB)", 'Default inline limit is 1 MB');
        Source."Inline Result Limit (KB)" := 1;
        Source."Row Cap" := 500;
        Source.Modify();
        Body := ShortRowsResult(100);
        Mock.SetResponse(Body);
        // [WHEN] The query runs with the default inline output.
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT short FROM demo"}');
        // [THEN] It is staged automatically and nothing is truncated.
        AssertSuccess(Reply);
        Assert.IsTrue(Reply.GetBoolean('staged'), 'Auto-staged above the inline limit');
        Assert.IsFalse(Reply.Contains('rows'), 'No rows when auto-staged');
        Assert.IsFalse(Reply.GetBoolean('truncated'), 'Nothing truncated');
        Assert.AreEqual(100, Reply.GetInteger('rowCount'), 'All rows staged');
        TakeStaged(Reply, StagedText, ContentType, FileName);
        Assert.AreEqual(100, (StrLen(StagedText) - StrLen(StagedText.Replace('"short":"yyyyyyyyyy"', ''))) div StrLen('"short":"yyyyyyyyyy"'), 'All 100 full values staged');
    end;

    local procedure VerifyStagedSizeCap()
    var
        Source: Record "ODBC Source ori";
        CapStub: Codeunit "ODBC Staging Cap Stub ori";
        Reply: JsonObject;
        Inline: JsonObject;
        Expected: JsonObject;
        Body: Text;
        ExpectedText: Text;
    begin
        // [GIVEN] The staging cap lowered to 1024 bytes through the internal test seam (production cap: 25 MB, 26214400 bytes)
        // and a result of 100 short rows, about 2 KB.
        Source.Get('XODBCMSG');
        Source."Row Cap" := 500;
        Source.Modify();
        Body := ShortRowsResult(100);
        // The expected size is the staged JSON shape of the same result, read inline first.
        Mock.SetResponse(Body);
        Inline := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT short FROM demo"}');
        AssertSuccess(Inline);
        Expected.Add('columns', Inline.GetArray('columns'));
        Expected.Add('rows', Inline.GetArray('rows'));
        Expected.WriteTo(ExpectedText);
        BindSubscription(CapStub);
        Mock.SetResponse(Body);
        // [WHEN] The query asks for staged output.
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT short FROM demo","output":"staged"}');
        UnbindSubscription(CapStub);
        // [THEN] It fails with LimitExceeded naming the size and the limit, with a nextStep.
        AssertProblem(Reply, 'LimitExceeded');
        Assert.IsTrue(Reply.GetText('error').Contains(Format(1024)), 'Message names the limit: ' + Reply.GetText('error'));
        Assert.IsTrue(Reply.GetText('error').Contains(Format(StrLen(ExpectedText))), 'Message names the size: ' + Reply.GetText('error'));
        Assert.IsTrue(Reply.GetText('nextStep') <> '', 'nextStep present');
    end;

    /// <summary>Builds an agent result of RowCount rows with one 10-character column, serialized exactly as the handler stages it.</summary>
    local procedure ShortRowsResult(RowCount: Integer) Body: Text
    var
        Row: JsonObject;
        Rows: JsonArray;
        Payload: JsonObject;
        Index: Integer;
    begin
        Row.Add('short', PadStr('', 10, 'y'));
        for Index := 1 to RowCount do
            Rows.Add(Row.Clone());
        Payload.Add('columns', CreateColumns('short'));
        Payload.Add('rows', Rows);
        Payload.WriteTo(Body);
    end;

    local procedure VerifyInvalidOutput()
    var
        Reply: JsonObject;
    begin
        // [WHEN] output is an unknown value or not a string.
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT 1","output":"file"}');
        // [THEN] The request is refused before transport.
        AssertProblem(Reply, 'InvalidParameter');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT 1","output":true}');
        AssertProblem(Reply, 'InvalidParameter');
        AssertCalls(0);
    end;

    local procedure VerifyStagingIdIsolation()
    var
        BlobStaging: Codeunit "Blob Staging ori";
        Reply: JsonObject;
        StagingId: Guid;
        StagedText: Text;
        ContentType: Text;
        FileName: Text;
    begin
        // [GIVEN] A staged result owned by the current user.
        Mock.SetResponse(BinaryResultLbl);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo","output":"staged"}');
        AssertSuccess(Reply);
        Evaluate(StagingId, Reply.GetText('stagingId'));
        // [THEN] The owner resolves it; an id the user does not own does not resolve.
        Assert.IsTrue(BlobStaging.Exists(StagingId), 'Owner can read the staging row');
        Assert.IsFalse(BlobStaging.Exists(CreateGuid()), 'An id not owned by the user is not readable');
        // [THEN] Taking it consumes it, so a second reader cannot use it.
        TakeStaged(Reply, StagedText, ContentType, FileName);
        Assert.IsFalse(BlobStaging.Exists(StagingId), 'Consumed row is gone');
    end;

    local procedure TakeStaged(Reply: JsonObject; var Content: Text; var ContentType: Text; var FileName: Text): BigInteger
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        StagingId: Guid;
    begin
        Assert.IsTrue(Evaluate(StagingId, Reply.GetText('stagingId')), 'stagingId is a GUID');
        Assert.IsTrue(BlobStaging.Take(StagingId, TempBlob, ContentType, FileName), 'Staging row readable by its creator');
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        InStr.Read(Content);
        exit(TempBlob.Length());
    end;

    local procedure CreateColumns(Name: Text) Columns: JsonArray
    begin
        Columns.Add(Name);
    end;

    local procedure VerifyContracts()
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Implementation: Interface "Msg Interface ori";
        Contract: JsonObject;
        Token: JsonToken;
        Ordinal: Integer;
        ContractText: Text;
    begin
        for Ordinal := 73741287 to 73741290 do begin
            MessageType := Enum::"Message Type ori".FromInteger(Ordinal);
            Implementation := MessageType;
            Assert.AreEqual(Enum::"Msg Direction ori"::Outbound, Implementation.GetMessageDirection(), 'Read direction');
            Assert.IsTrue(Implementation.GetDescription() <> '', 'Localized description');
            Contracts.GetContract(MessageType, Contract);
            Assert.IsTrue(Contract.Get('parameters', Token), 'Parameters chapter');
            Assert.IsTrue(Contract.Get('response', Token), 'Response chapter');
            Assert.IsTrue(Contract.Get('errors', Token), 'Errors chapter');
            Assert.AreEqual('read', Contract.GetObject('effect').GetText('effect'), 'Read effect');
            Assert.AreEqual('POST /queues', Contract.GetObject('envelope').GetText('endpoint'), 'Queued contract');
            Assert.IsTrue(Contract.Contains('metering'), 'Foundation metering');
            AssertNoSecrets(Contract.AsToken());
            Clear(Contract);
        end;
        // Story #24: Source.List must distinguish configured policy from alias wire enforcement.
        Contracts.GetContract(Enum::"Message Type ori"::"ODBC.Source.List", Contract);
        Contract.GetObject('response').WriteTo(ContractText);
        Assert.IsTrue(ContractText.Contains('Agent queries send readOnly=true'), 'Source list explains read-only enforcement');
        Assert.IsTrue(ContractText.Contains('readOnly=true is sealed inside the v2 payload'), 'Source list explains sealed alias read-only enforcement (#28)');
        Assert.IsFalse(ContractText.Contains('Agent queries always use readOnly=true'), 'Source list removes the universal readOnly claim');
        Clear(Contract);
        // Story #18: the query contract declares output, the staged response fields and the playbook workflow.
        Contracts.GetContract(Enum::"Message Type ori"::"ODBC.Query.Run", Contract);
        Contract.WriteTo(ContractText);
        Assert.IsFalse(Contract.GetObject('effect').GetText('changes').Contains('are refused'), 'Query effect lists no alias refusals (#28)');
        Assert.IsTrue(ContractText.Contains('"output"'), 'output parameter');
        Assert.IsTrue(ContractText.Contains('"stagingId"'), 'stagingId response field');
        Assert.IsTrue(ContractText.Contains('"byteSize"'), 'byteSize response field');
        Assert.IsTrue(ContractText.Contains('LimitExceeded'), 'Size cap error');
        Assert.IsTrue(ContractText.Contains('@10.stagingId'), 'Playbook reference in workflow');
        Assert.IsTrue(ContractText.Contains('stagingId>stagingId'), 'Workflow stores the staging id before a later step reads it');
        Assert.IsTrue(ContractText.Contains('status Equals Success'), 'Workflow checks message success on both steps');
    end;

    local procedure VerifySourceList()
    var
        Source: Record "ODBC Source ori";
        Reply: JsonObject;
        Item: JsonToken;
        Found: Boolean;
    begin
        Source.Get('XODBCMSG');
        Source.Blocked := true;
        Source.Description := FakeConnectionLbl;
        Source.Modify();
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.List", '{}');
        AssertSuccess(Reply);
        foreach Item in Reply.GetArray('sources') do
            if Item.AsObject().GetText('code') = 'XODBCMSG' then begin
                Found := true;
                Assert.IsTrue(Item.AsObject().GetBoolean('blocked'), 'Blocked sources remain discoverable');
                Assert.IsTrue(Item.AsObject().GetBoolean('readOnly'), 'Read-only policy');
                Assert.IsFalse(Item.AsObject().Contains('connectionString'), 'Never expose connection');
            end;
        Assert.IsTrue(Found, 'Fixture source listed');
        AssertCalls(0);
    end;

    local procedure VerifySourceTest()
    var
        Source: Record "ODBC Source ori";
        Reply: JsonObject;
        Request: JsonObject;
    begin
        Mock.SetResponse('{"driverName":"Mock ODBC","dbmsName":"MockDB","dbmsVersion":"1.0"}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        AssertSuccess(Reply);
        Assert.AreEqual('MockDB', Reply.GetText('dbmsName'), 'DBMS');
        Assert.AreEqual('Mock ODBC', Reply.GetText('driverName'), 'Driver');
        Assert.IsTrue(Reply.GetInteger('roundTripMs') >= 0, 'Round trip');
        Source.Get('XODBCMSG');
        Assert.AreEqual('MockDB', Source."DBMS Name", 'Cached identity');
        Mock.GetRequest(Request);
        Assert.IsTrue(Request.GetBoolean('readOnly'), 'Test uses read only');
    end;

    local procedure VerifyMissingNavFlag()
    var
        Source: Record "ODBC Source ori";
        Reply: JsonObject;
    begin
        Mock.SetResponse(AgentIdentityBody('BC', true, false));
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        AssertProblem(Reply, 'PreconditionFailed');
        AssertCalls(1);
        Source.Get('XODBCMSG');
        Assert.AreEqual(Source."Database Kind"::Unknown, Source."Database Kind", 'Inconsistent flag is not stored');

        Mock.Reset();
        Mock.SetResponse(AgentIdentityBodyNullNav('NAV'));
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        AssertSuccess(Reply);
        Assert.AreEqual('NAV', Reply.GetObject('databaseInfo').GetText('databaseKind'), 'NAV kind');
        Assert.IsTrue(Reply.GetObject('databaseInfo').GetBoolean('navDatabase'), 'Null flag derived for NAV');
        Source.Get('XODBCMSG');
        Assert.AreEqual(Source."Database Kind"::NAV, Source."Database Kind", 'NAV stored');

        Mock.Reset();
        Mock.SetResponse(AgentIdentityBody('BC', false, false));
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        AssertSuccess(Reply);
        Assert.AreEqual('BC', Reply.GetObject('databaseInfo').GetText('databaseKind'), 'BC kind');
        Assert.IsTrue(Reply.GetObject('databaseInfo').GetBoolean('navDatabase'), 'Missing flag derived for BC');
        Source.Get('XODBCMSG');
        Assert.AreEqual(Source."Database Kind"::BC, Source."Database Kind", 'BC stored');
        Assert.AreEqual(1252, Source."Code Page", 'Code page stored');

        Mock.Reset();
        Mock.SetResponse(AgentIdentityBody('Other', false, false));
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        AssertSuccess(Reply);
        Assert.AreEqual('Other', Reply.GetObject('databaseInfo').GetText('databaseKind'), 'Other kind');
        Assert.IsFalse(Reply.GetObject('databaseInfo').GetBoolean('navDatabase'), 'Missing flag derived for Other');
        Source.Get('XODBCMSG');
        Assert.AreEqual(Source."Database Kind"::Other, Source."Database Kind", 'Other stored');
    end;

    local procedure AgentIdentityBody(Kind: Text; SendNavFlag: Boolean; NavFlag: Boolean) Body: Text
    var
        Response: JsonObject;
        Info: JsonObject;
        Companies: JsonArray;
    begin
        Companies.Add('XDemo');
        Info.Add('databaseKind', Kind);
        if SendNavFlag then
            Info.Add('navDatabase', NavFlag);
        Info.Add('collation', 'Icelandic_100_CS_AS');
        Info.Add('codePage', 1252);
        Info.Add('platformVersion', '29.0');
        Info.Add('databaseRole', 'Tenant');
        Info.Add('companies', Companies);
        Response.Add('driverName', 'Mock ODBC');
        Response.Add('dbmsName', 'MockDB');
        Response.Add('dbmsVersion', '1.0');
        Response.Add('databaseInfo', Info);
        Response.WriteTo(Body);
    end;

    local procedure AgentIdentityBodyNullNav(Kind: Text) Body: Text
    var
        Response: JsonObject;
        Info: JsonObject;
        Companies: JsonArray;
    begin
        Companies.Add('XDemo');
        Info.ReadFrom('{"navDatabase":null}');
        Info.Add('databaseKind', Kind);
        Info.Add('collation', 'Icelandic_100_CS_AS');
        Info.Add('codePage', 1252);
        Info.Add('platformVersion', '29.0');
        Info.Add('databaseRole', 'Tenant');
        Info.Add('companies', Companies);
        Response.Add('driverName', 'Mock ODBC');
        Response.Add('dbmsName', 'MockDB');
        Response.Add('dbmsVersion', '1.0');
        Response.Add('databaseInfo', Info);
        Response.WriteTo(Body);
    end;

    local procedure VerifySchema()
    var
        Reply: JsonObject;
        Request: JsonObject;
    begin
        Mock.SetResponse('{"dbmsName":"MockDB","objects":[{"name":"demo","type":"TABLE","columns":[{"name":"id","type":"INTEGER","nullable":false}]}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Schema.Get", '{"source":"XODBCMSG","objectFilter":"demo"}');
        AssertSuccess(Reply);
        Assert.AreEqual('MockDB', Reply.GetText('dbmsName'), 'Dialect');
        Assert.AreEqual(1, Reply.GetArray('objects').Count(), 'Catalog');
        Mock.GetRequest(Request);
        Assert.AreEqual('demo', Request.GetText('objectFilter'), 'Separate catalog filter');
        Assert.IsTrue(Request.GetBoolean('readOnly'), 'Schema read only');
    end;

    local procedure VerifyQuery()
    var
        Source: Record "ODBC Source ori";
        Reply: JsonObject;
        Request: JsonObject;
        Mode: Integer;
        NullToken: JsonToken;
    begin
        for Mode := 0 to 1 do begin
            Source.Get('XODBCMSG');
            Source."Read Only" := Mode = 0;
            Source.Modify();
            Mock.Reset();
            Mock.SetResponse('{"columns":["id","empty"],"rows":[{"id":7,"empty":null}]}');
            Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id, empty FROM demo WHERE id = ? AND title = ?","parameters":[7,"sample"],"maxRows":2}');
            AssertSuccess(Reply);
            Assert.AreEqual(1, Reply.GetInteger('rowCount'), 'Count');
            Assert.IsTrue(Reply.GetArray('rows').GetObject(0).Get('empty', NullToken), 'Null column exists');
            Assert.IsTrue(NullToken.AsValue().IsNull(), 'Null preserved');
            Mock.GetRequest(Request);
            Assert.IsTrue(Request.GetBoolean('readOnly'), 'Always readOnly even on writable source');
            Assert.AreEqual(7, Request.GetArray('parameters').GetInteger(0), 'First positional parameter');
            Assert.AreEqual('sample', Request.GetArray('parameters').GetText(1), 'Second positional parameter');
            Assert.AreEqual(2, Request.GetInteger('rowCap'), 'Cap propagated');
            AssertCalls(1);
        end;
    end;

    local procedure VerifyEmptyRows()
    var
        Reply: JsonObject;
    begin
        Mock.SetResponse('{"columns":["id"],"rows":[]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo"}');
        AssertSuccess(Reply);
        Assert.AreEqual(0, Reply.GetInteger('rowCount'), 'Empty query');
        Assert.AreEqual('id', Reply.GetArray('columns').GetText(0), 'Empty metadata retained');
        Assert.IsFalse(Reply.GetBoolean('truncated'), 'No omitted rows');
    end;

    local procedure VerifyRowCap()
    var
        Reply: JsonObject;
        Request: JsonObject;
    begin
        Mock.SetResponse('{"rows":[{"id":1},{"id":2},{"id":3}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo","maxRows":1}');
        AssertSuccess(Reply);
        Assert.AreEqual(1, Reply.GetInteger('rowCount'), 'Lower cap enforced locally');
        Assert.IsTrue(Reply.GetBoolean('truncated'), 'Truncated');
        Mock.GetRequest(Request);
        Assert.AreEqual(1, Request.GetInteger('rowCap'), 'Lower cap sent to transport');
        Mock.Reset();
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT 1","maxRows":3}');
        AssertProblem(Reply, 'InvalidParameter');
        AssertCalls(0);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT 1","maxRows":0}');
        AssertProblem(Reply, 'InvalidParameter');
        AssertCalls(0);
    end;

    local procedure VerifyUnknownBlocked()
    var
        Source: Record "ODBC Source ori";
        MessageType: Enum "Message Type ori";
        Reply: JsonObject;
        Ordinal: Integer;
    begin
        for Ordinal := 73741288 to 73741290 do begin
            MessageType := Enum::"Message Type ori".FromInteger(Ordinal);
            Reply := Invoke(MessageType, '{"source":"XUNKNOWN"}');
            AssertProblem(Reply, 'RecordNotFound');
            Source.Get('XODBCMSG');
            Source.Blocked := true;
            Source.Modify();
            Reply := Invoke(MessageType, '{"source":"XODBCMSG"}');
            AssertProblem(Reply, 'PreconditionFailed');
            if LanguageId = 1039 then
                Assert.IsTrue(Reply.GetText('error').Contains('læst'), 'Icelandic refusal')
            else
                Assert.IsTrue(Reply.GetText('error').Contains('blocked'), 'English refusal');
            Source.Blocked := false;
            Source.Modify();
        end;
        AssertCalls(0);
    end;

    local procedure VerifyInvalidInput()
    var
        Reply: JsonObject;
    begin
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{}');
        AssertProblem(Reply, 'MissingParameter');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":{}}');
        AssertProblem(Reply, 'InvalidParameterFormat');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":42}');
        AssertProblem(Reply, 'InvalidParameter');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT ?","parameters":{}}');
        AssertProblem(Reply, 'InvalidParameter');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT ?","parameters":[{}]}');
        AssertProblem(Reply, 'InvalidParameter');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Schema.Get", '{"source":"XODBCMSG","objectFilter":[]}');
        AssertProblem(Reply, 'InvalidParameter');
        AssertCalls(0);
    end;

    local procedure VerifySecretResponses()
    var
        Reply: JsonObject;
    begin
        Mock.SetResponse('{"driverName":"Driver={Mock};Server=example.invalid;Password=x-unit-only;","dbmsName":"MDEyMzQ1Njc4OWFiY2RlZg==","dbmsVersion":"fake-relay-key"}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        AssertSuccess(Reply);
        Mock.SetResponse('{"dbmsName":"MockDB","objects":[{"name":"fake-relay-key","type":"TABLE","columns":[{"name":"id","type":"MDEyMzQ1Njc4OWFiY2RlZg==","nullable":false}]}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Schema.Get", '{"source":"XODBCMSG"}');
        AssertSuccess(Reply);
        Mock.SetResponse('{"rows":[{"id":"Driver={Mock};Server=example.invalid;Password=x-unit-only;","aes":"MDEyMzQ1Njc4OWFiY2RlZg==","sas":"fake-relay-key"}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo"}');
        AssertSuccess(Reply);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.List", '{}');
        AssertSuccess(Reply);
    end;

    local procedure VerifySecretErrors()
    var
        MessageType: Enum "Message Type ori";
        Reply: JsonObject;
        Dimensions: Dictionary of [Text, Text];
        Value: Text;
        Ordinal: Integer;
    begin
        Mock.Fail();
        for Ordinal := 73741288 to 73741290 do begin
            MessageType := Enum::"Message Type ori".FromInteger(Ordinal);
            Reply := Invoke(MessageType, '{"source":"XODBCMSG","sql":"SELECT id FROM demo"}');
            AssertProblem(Reply, 'PreconditionFailed');
            Mock.GetTelemetry(Dimensions);
            foreach Value in Dimensions.Values() do
                AssertSafeText(Value);
        end;
    end;

    local procedure VerifyQuotedSql()
    var
        Reply: JsonObject;
    begin
        Mock.SetResponse('{"rows":[{"id":7}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT ''DELETE; UPDATE ?'' AS title, [drop], \"update\" FROM demo WHERE id = ?","parameters":[7]}');
        AssertSuccess(Reply);
        AssertCalls(1);
    end;

    local procedure AssertRefused(SQL: Text)
    var
        Request: JsonObject;
        Reply: JsonObject;
        Body: Text;
    begin
        Request.Add('source', 'XODBCMSG');
        Request.Add('sql', SQL);
        Request.WriteTo(Body);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", Body);
        AssertProblem(Reply, 'InvalidParameter');
        AssertCalls(0);
    end;

    local procedure VerifyStagedBinaryParameter()
    var
        BlobStaging: Codeunit "Blob Staging ori";
        Request: JsonObject;
        Reply: JsonObject;
        StagingId: Guid;
    begin
        // [GIVEN] Four staged bytes that are not valid UTF-8 (00 01 02 FF).
        StagingId := StageBase64('AAEC/w==');
        Mock.SetResponse(BinaryResultLbl);
        // [WHEN] The staged blob is sent as a positional parameter with the default binding.
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo WHERE picture = ?","parameters":[{"stagingId":"' + GuidText(StagingId) + '"}]}');
        // [THEN] The agent receives the exact bytes as {"binary":"base64"}, never the stagingId, and the row is used up.
        AssertSuccess(Reply);
        Assert.AreEqual(1, Mock.GetRequest(Request), 'One transport call');
        Assert.AreEqual('AAEC/w==', Request.GetArray('parameters').GetObject(0).GetText('binary'), 'Binary-safe parameter');
        Assert.IsFalse(Format(Request).Contains(GuidText(StagingId)), 'The agent never sees the stagingId');
        Assert.IsFalse(BlobStaging.Exists(StagingId), 'Staged parameter is used up');
    end;

    local procedure VerifyStagedSqlAndText()
    var
        BlobStaging: Codeunit "Blob Staging ori";
        Request: JsonObject;
        Reply: JsonObject;
        SqlId: Guid;
        TextId: Guid;
    begin
        // [GIVEN] Staged SQL text and a staged Icelandic text value.
        SqlId := StageText('SELECT id, name FROM demo WHERE name = ? AND id > ?');
        TextId := StageText('Þjóðvegur 1');
        Mock.SetResponse(BinaryResultLbl);
        // [WHEN] sqlStagingId replaces sql and the text value is bound as text next to a scalar.
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sqlStagingId":"' + GuidText(SqlId) + '","parameters":[{"stagingId":"' + GuidText(TextId) + '","as":"text"},0]}');
        // [THEN] The agent receives the SQL and the UTF-8 text in order, and both rows are used up.
        AssertSuccess(Reply);
        Mock.GetRequest(Request);
        Assert.AreEqual('SELECT id, name FROM demo WHERE name = ? AND id > ?', Request.GetText('query'), 'Staged SQL text');
        Assert.AreEqual('Þjóðvegur 1', Request.GetArray('parameters').GetText(0), 'Staged text parameter');
        Assert.AreEqual(0, Request.GetArray('parameters').GetInteger(1), 'Scalar keeps its position');
        Assert.IsFalse(BlobStaging.Exists(SqlId), 'Staged SQL is used up');
        Assert.IsFalse(BlobStaging.Exists(TextId), 'Staged text is used up');
    end;

    local procedure VerifyStagedIdNotFound()
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        Unknown: JsonObject;
        Used: JsonObject;
        Mixed: JsonObject;
        UsedId: Guid;
        ValidId: Guid;
    begin
        // [GIVEN] An unknown id (as a foreign id reads to this user), a used id and a valid id.
        UsedId := StageBase64('AAE=');
        Assert.IsTrue(BlobStaging.Take(UsedId, TempBlob), 'Fixture row taken');
        ValidId := StageBase64('AAE=');
        // [WHEN] Each is sent; the valid one together with the unknown one.
        Unknown := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo WHERE picture = ?","parameters":[{"stagingId":"' + GuidText(CreateGuid()) + '"}]}');
        Used := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo WHERE picture = ?","parameters":[{"stagingId":"' + GuidText(UsedId) + '"}]}');
        Mixed := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo WHERE picture = ? AND id = ?","parameters":[{"stagingId":"' + GuidText(ValidId) + '"},{"stagingId":"' + GuidText(CreateGuid()) + '"}]}');
        // [THEN] All are refused identically, nothing reaches the agent and the valid row is not used up.
        AssertProblem(Unknown, 'RecordNotFound');
        AssertProblem(Used, 'RecordNotFound');
        AssertProblem(Mixed, 'RecordNotFound');
        Assert.AreEqual(Unknown.GetText('error'), Used.GetText('error'), 'Unknown and used ids read the same');
        Assert.AreEqual(Unknown.GetText('nextStep'), Used.GetText('nextStep'), 'Same next step');
        AssertCalls(0);
        Assert.IsTrue(BlobStaging.Exists(ValidId), 'A refused call uses up no row');
        DeleteStaged(ValidId);
    end;

    local procedure VerifyStagedInputInvalid()
    var
        BlobStaging: Codeunit "Blob Staging ori";
        StagingId: Guid;
        Id: Text;
    begin
        // [GIVEN] One valid staged row.
        StagingId := StageText('X');
        Id := GuidText(StagingId);
        // [WHEN/THEN] Every malformed staged input is refused before transport.
        AssertInvalidInput('{"source":"XODBCMSG","sql":"SELECT 1 AS x","sqlStagingId":"' + Id + '"}', 'InvalidParameter');
        AssertInvalidInput('{"source":"XODBCMSG","sqlStagingId":"not-a-guid"}', 'InvalidParameterFormat');
        AssertInvalidInput('{"source":"XODBCMSG","sqlStagingId":7}', 'InvalidParameterFormat');
        AssertInvalidInput('{"source":"XODBCMSG","sql":"SELECT id FROM demo WHERE name = ?","parameters":[{"stagingId":"' + Id + '","as":"hex"}]}', 'InvalidParameter');
        AssertInvalidInput('{"source":"XODBCMSG","sql":"SELECT id FROM demo WHERE name = ?","parameters":[{"stagingId":"' + Id + '","extra":1}]}', 'InvalidParameter');
        AssertInvalidInput('{"source":"XODBCMSG","sql":"SELECT id FROM demo WHERE name = ? OR name = ?","parameters":[{"stagingId":"' + Id + '"},{"stagingId":"' + Id + '"}]}', 'InvalidParameter');
        // [THEN] The internal binary form cannot be sent directly.
        AssertInvalidInput('{"source":"XODBCMSG","sql":"SELECT id FROM demo WHERE name = ?","parameters":[{"binary":"AAE="}]}', 'InvalidParameter');
        // [THEN] A placeholder mismatch is refused without using up the row.
        AssertInvalidInput('{"source":"XODBCMSG","sql":"SELECT id FROM demo","parameters":[{"stagingId":"' + Id + '"}]}', 'InvalidParameter');
        AssertCalls(0);
        Assert.IsTrue(BlobStaging.Exists(StagingId), 'Refusals use up no row');
        DeleteStaged(StagingId);
    end;

    local procedure VerifyStagedInputLimit()
    var
        BlobStaging: Codeunit "Blob Staging ori";
        CapStub: Codeunit "ODBC Staging Cap Stub ori";
        Reply: JsonObject;
        StagingId: Guid;
    begin
        // [GIVEN] The staged input limit lowered to 1024 bytes through the internal test seam (production: 4 MB, 4194304 bytes)
        // and a staged value of 2000 bytes.
        StagingId := StageText(PadStr('', 2000, 'x'));
        BindSubscription(CapStub);
        // [WHEN] The value is sent as a parameter.
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo WHERE name = ?","parameters":[{"stagingId":"' + GuidText(StagingId) + '","as":"text"}]}');
        UnbindSubscription(CapStub);
        // [THEN] LimitExceeded names the size and the limit; nothing is sent. The row was taken to measure it.
        AssertProblem(Reply, 'LimitExceeded');
        Assert.IsTrue(Reply.GetText('error').Contains(Format(1024)), 'Message names the limit: ' + Reply.GetText('error'));
        Assert.IsTrue(Reply.GetText('error').Contains(Format(2000)), 'Message names the size: ' + Reply.GetText('error'));
        AssertCalls(0);
        Assert.IsFalse(BlobStaging.Exists(StagingId), 'Over-limit staged input is used up');
    end;

    local procedure VerifyStagedSqlWriteRefused()
    var
        BlobStaging: Codeunit "Blob Staging ori";
        Reply: JsonObject;
        StagingId: Guid;
    begin
        // [GIVEN] Staged SQL that writes.
        StagingId := StageText('DELETE FROM demo');
        // [WHEN] It is sent as sqlStagingId.
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sqlStagingId":"' + GuidText(StagingId) + '"}');
        // [THEN] The read-only rule refuses it before transport. The row was taken to read the SQL.
        AssertProblem(Reply, 'InvalidParameter');
        AssertCalls(0);
        Assert.IsFalse(BlobStaging.Exists(StagingId), 'Refused staged SQL is used up');
    end;

    local procedure AssertInvalidInput(Body: Text; ExpectedCode: Text)
    var
        Reply: JsonObject;
    begin
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", Body);
        AssertProblem(Reply, ExpectedCode);
    end;

    local procedure StageText(Content: Text): Guid
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
    begin
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(Content);
        TempBlob.CreateInStream(InStr);
        exit(BlobStaging.Create(InStr, 'XODBCMSG.txt', 'text/plain', 'ODBC Test'));
    end;

    local procedure StageBase64(Content: Text): Guid
    var
        BlobStaging: Codeunit "Blob Staging ori";
        Base64: Codeunit "Base64 Convert";
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
    begin
        TempBlob.CreateOutStream(OutStr);
        Base64.FromBase64(Content, OutStr);
        TempBlob.CreateInStream(InStr);
        exit(BlobStaging.Create(InStr, 'XODBCMSG.bin', 'application/octet-stream', 'ODBC Test'));
    end;

    local procedure DeleteStaged(StagingId: Guid)
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
    begin
        if BlobStaging.Take(StagingId, TempBlob) then;
    end;

    local procedure GuidText(Value: Guid): Text
    begin
        exit(Format(Value, 0, 4).ToLower());
    end;

    /// <summary>Issue 70 AC01: a Query.Run row with a decoded binary cell of at least 200000 base64 characters returns the base64 byte-exact in LCID 1033.</summary>
    [Test]
    procedure Scenario_AC01_LargeBinaryCellByteExact_1033()
    begin
        Initialize(1033);
        VerifyLargeBinaryCellByteExact();
        Cleanup();
    end;

    /// <summary>Issue 70 AC01 in LCID 1039.</summary>
    [Test]
    procedure Scenario_AC01_LargeBinaryCellByteExact_1039()
    begin
        Initialize(1039);
        VerifyLargeBinaryCellByteExact();
        Cleanup();
    end;

    /// <summary>Issue 70 AC02: a decoded binary cell whose whole base64 value equals a stored secret is returned as [redacted] in LCID 1033.</summary>
    [Test]
    procedure Scenario_AC02_BinaryCellWholeSecretRedacted_1033()
    begin
        Initialize(1033);
        VerifyBinaryCellWholeSecretRedacted();
        Cleanup();
    end;

    /// <summary>Issue 70 AC02 in LCID 1039.</summary>
    [Test]
    procedure Scenario_AC02_BinaryCellWholeSecretRedacted_1039()
    begin
        Initialize(1039);
        VerifyBinaryCellWholeSecretRedacted();
        Cleanup();
    end;

    /// <summary>Issue 70 AC03: a secret embedded in a text cell under the budget becomes [redacted] and the rest is unchanged in LCID 1033.</summary>
    [Test]
    procedure Scenario_AC03_TextCellEmbeddedSecretRedacted_1033()
    begin
        Initialize(1033);
        VerifyTextCellEmbeddedSecretRedacted();
        Cleanup();
    end;

    /// <summary>Issue 70 AC03 in LCID 1039.</summary>
    [Test]
    procedure Scenario_AC03_TextCellEmbeddedSecretRedacted_1039()
    begin
        Initialize(1039);
        VerifyTextCellEmbeddedSecretRedacted();
        Cleanup();
    end;

    /// <summary>Issue 70 AC04: text cells over the scan-work budget refuse with LimitExceeded, parameter sql, with the English refusal in LCID 1033.</summary>
    [Test]
    procedure Scenario_AC04_TextOverBudgetRefuses_1033()
    begin
        Initialize(1033);
        VerifyTextOverBudgetRefuses('The query result has too much text to check for a secret that an earlier version stored as SecretText within the time limit.', 'Save the secret again on each of these cards, then retry: ODBC Relay Connection (relay key).');
        Cleanup();
    end;

    /// <summary>Issue 70 AC04 in LCID 1039: the runtime refusal and next step are the is-IS translations (ruling 7725524442 point 3).</summary>
    [Test]
    procedure Scenario_AC04_TextOverBudgetRefuses_1039()
    begin
        Initialize(1039);
        VerifyTextOverBudgetRefuses('Niðurstaða fyrirspurnarinnar inniheldur of mikinn texta til að hægt sé að leita að leyndarmáli sem eldri útgáfa vistaði sem SecretText innan tímamarka.', 'Vistaðu leyndarmálið aftur á hverju þessara spjalda og reyndu aftur: ODBC Relay Connection (gengislykill).');
        Cleanup();
    end;

    /// <summary>Issue 70 AC05: the budget refusal, next step and response carry no cell value, no secret and no length in LCID 1033.</summary>
    [Test]
    procedure Scenario_AC05_BudgetRefusalNoEcho_1033()
    begin
        Initialize(1033);
        VerifyBudgetRefusalNoEcho();
        Cleanup();
    end;

    /// <summary>Issue 70 AC05 in LCID 1039.</summary>
    [Test]
    procedure Scenario_AC05_BudgetRefusalNoEcho_1039()
    begin
        Initialize(1039);
        VerifyBudgetRefusalNoEcho();
        Cleanup();
    end;

    /// <summary>Issue 70 AC06: with output staged, the budget refusal leaves no Blob Staging entry.</summary>
    [Test]
    procedure Scenario_AC06_BudgetRefusalBeforeStaging()
    var
        Staging: RecordRef;
        Reply: JsonObject;
        Before: Integer;
    begin
        Initialize(1033);
        UseLegacyRelayKey();
        // [GIVEN] An over-budget text result and the current number of rows in Foundation's Blob Staging table (internal, so read by number).
        Staging.Open(BlobStagingTableId());
        Before := Staging.Count();
        Mock.SetResponse('{"columns":["note"],"rows":[{"note":"' + PadStr('', 30000, 'n') + '"}]}');
        // [WHEN] The query asks for staged output.
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT note FROM demo","maxRows":1,"output":"staged"}');
        // [THEN] It is refused and nothing is staged.
        AssertProblem(Reply, 'LimitExceeded');
        Assert.IsFalse(Reply.Contains('stagingId'), 'No stagingId on a refusal');
        Assert.AreEqual(Before, Staging.Count(), 'No Blob Staging entry is written');
        Staging.Close();
        Cleanup();
    end;

    local procedure BlobStagingTableId(): Integer
    begin
        exit(10078382);
    end;

    /// <summary>Issue 70 AC07: a response with many string cells reads the source's secrets once, not once per string.</summary>
    [Test]
    procedure Scenario_AC07_FingerprintsLoadedOncePerResponse()
    var
        Reply: JsonObject;
    begin
        Initialize(1033);
        // [GIVEN] Two rows of three string columns (12 strings with names, 3 column names).
        Mock.Reset();
        Mock.SetResponse('{"columns":["a","b","c"],"rows":[{"a":"one","b":"two","c":"three"},{"a":"four","b":"five","c":"six"}]}');
        // [WHEN] The query runs.
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT a, b, c FROM demo","maxRows":2}');
        // [THEN] Success, and the secrets were read once for the whole response.
        AssertSuccess(Reply);
        Assert.AreEqual(2, Reply.GetInteger('rowCount'), 'Both rows returned');
        Assert.AreEqual(1, Mock.GetFingerprintLoads(), 'Fingerprints loaded once per response');
        Cleanup();
    end;

    /// <summary>Issue 70 AC08: with a secret stored without a length, an over-budget text cell refuses with LimitExceeded instead of running the complete scan.</summary>
    [Test]
    procedure Scenario_AC08_UnknownLengthOverBudgetRefuses()
    var
        Relay: Record "ODBC Relay Connection ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Reply: JsonObject;
        Secret: SecretText;
        SecretValue: Text;
        Started: DateTime;
    begin
        Initialize(1033);
        // [GIVEN] A relay secret stored without a length (complete-scan path) and a 500-character text cell (125250 windows).
        Relay.Get('XODBCMSG');
        SecretValue := 'fake-relay-key';
        Secret := SecretValue;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Secret);
        Mock.SetResponse('{"columns":["note"],"rows":[{"note":"' + PadStr('', 500, 'u') + '"}]}');
        // [WHEN] The query runs.
        Started := CurrentDateTime();
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT note FROM demo","maxRows":1}');
        // [THEN] LimitExceeded on sql, quickly, without the complete scan.
        AssertProblem(Reply, 'LimitExceeded');
        AssertRefusedParameter(Reply, 'sql');
        Assert.IsTrue(CurrentDateTime() - Started < 30000, 'Refused without running the complete scan');
        // [THEN] A short text cell still passes and the embedded unknown-length secret is removed.
        Mock.SetResponse('{"columns":["note"],"rows":[{"note":"a fake-relay-key b"}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT note FROM demo","maxRows":1}');
        AssertSuccess(Reply);
        Assert.AreEqual('a [redacted] b', Reply.GetArray('rows').GetObject(0).GetText('note'), 'Unknown-length secret still removed under the budget');
        Cleanup();
    end;

    /// <summary>Issue 70 AC10: a mock-transport Query.Run with a large decoded binary cell returns Success (handler path used by the MCP fixture).</summary>
    [Test]
    procedure Scenario_AC10_LargeBinaryCellSuccess()
    var
        Reply: JsonObject;
    begin
        Initialize(1033);
        Mock.SetResponse('{"columns":["payload"],"rows":[{"payload":' + BinaryCell(LargeBase64(), ',"contentType":"image/bmp"') + '}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT payload FROM demo","maxRows":1}');
        AssertSuccess(Reply);
        Assert.AreEqual(1, Reply.GetInteger('rowCount'), 'One row');
        Cleanup();
    end;

    /// <summary>Issue 70 ruling 7725524442 point 1 (negative): cells that are not the exact decoded-binary shape get the full scan, so an embedded secret inside their base64 is removed.</summary>
    [Test]
    procedure Scenario_70_MalformedBinaryShapesFullScan()
    begin
        Initialize(1033);
        // Extra field.
        VerifyFullScanShape('{"kind":"binary","encoding":"raw","base64":"%1","bytes":4,"extra":"x"}');
        // kind not exactly binary.
        VerifyFullScanShape('{"kind":"Binary","encoding":"raw","base64":"%1","bytes":4}');
        VerifyFullScanShape('{"kind":"text","encoding":"raw","base64":"%1","bytes":4}');
        // Missing, empty or mistyped encoding.
        VerifyFullScanShape('{"kind":"binary","base64":"%1","bytes":4}');
        VerifyFullScanShape('{"kind":"binary","encoding":"","base64":"%1","bytes":4}');
        VerifyFullScanShape('{"kind":"binary","encoding":7,"base64":"%1","bytes":4}');
        // Missing, null, negative, fractional or text bytes.
        VerifyFullScanShape('{"kind":"binary","encoding":"raw","base64":"%1"}');
        VerifyFullScanShape('{"kind":"binary","encoding":"raw","base64":"%1","bytes":null}');
        VerifyFullScanShape('{"kind":"binary","encoding":"raw","base64":"%1","bytes":-1}');
        VerifyFullScanShape('{"kind":"binary","encoding":"raw","base64":"%1","bytes":1.5}');
        VerifyFullScanShape('{"kind":"binary","encoding":"raw","base64":"%1","bytes":"4"}');
        // Null or mistyped contentType.
        VerifyFullScanShape('{"kind":"binary","encoding":"raw","base64":"%1","bytes":4,"contentType":null}');
        VerifyFullScanShape('{"kind":"binary","encoding":"raw","base64":"%1","bytes":4,"contentType":1}');
        // Nested lookalike.
        VerifyFullScanShape('{"wrap":{"kind":"binary","encoding":"raw","base64":"%1","bytes":4}}');
        VerifyFullScanShape('[{"kind":"binary","encoding":"raw","base64":"%1","bytes":4}]');
        Cleanup();
    end;

    /// <summary>Issue 70 ruling 7725524442 point 1 (negative): a large lookalike with an extra field counts toward the budget and refuses.</summary>
    [Test]
    procedure Scenario_70_LargeLookalikeRefuses()
    var
        Reply: JsonObject;
    begin
        Initialize(1033);
        UseLegacyRelayKey();
        Mock.SetResponse('{"columns":["payload"],"rows":[{"payload":' + BinaryCell(LargeBase64(), ',"note":"x"') + '}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT payload FROM demo","maxRows":1}');
        AssertProblem(Reply, 'LimitExceeded');
        AssertRefusedParameter(Reply, 'sql');
        Cleanup();
    end;

    /// <summary>Issue 70 (receipt 7726963683, ruling 7727022471 point 1): the agent's database information counts toward the scan-work budget before anything is redacted, so small rows with oversized metadata refuse.</summary>
    [Test]
    procedure Scenario_70_DatabaseInfoCountsTowardBudget()
    var
        Reply: JsonObject;
        ReplyText: Text;
    begin
        Initialize(1033);
        UseLegacyRelayKey();
        // [GIVEN] One tiny row and a valid-shaped databaseInfo whose collation alone is 30000 characters.
        Mock.SetResponse('{"columns":["id"],"rows":[{"id":1}],"databaseInfo":{"databaseKind":"BC","navDatabase":true,"collation":"' + PadStr('', 30000, 'm') + '","codePage":1252,"platformVersion":"29.0","databaseRole":"Tenant","companies":["CRONUS International Ltd."]}}');
        // [WHEN] The query runs.
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo","maxRows":1}');
        // [THEN] LimitExceeded on sql, with no rows and no database information echoed.
        AssertProblem(Reply, 'LimitExceeded');
        AssertRefusedParameter(Reply, 'sql');
        Assert.IsFalse(Reply.Contains('databaseInfo'), 'No databaseInfo on a refusal');
        Assert.IsFalse(Reply.Contains('rows'), 'No rows on a refusal');
        Reply.WriteTo(ReplyText);
        Assert.IsFalse(ReplyText.Contains(PadStr('', 50, 'm')), 'The metadata value is not echoed');
        // [THEN] The same row with normal metadata still succeeds and returns the metadata.
        Mock.SetResponse('{"columns":["id"],"rows":[{"id":1}],"databaseInfo":{"databaseKind":"BC","navDatabase":true,"collation":"Icelandic_100_CS_AS","codePage":1252,"platformVersion":"29.0","databaseRole":"Tenant","companies":["CRONUS International Ltd."]}}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT id FROM demo","maxRows":1}');
        AssertSuccess(Reply);
        Assert.AreEqual('Icelandic_100_CS_AS', Reply.GetObject('databaseInfo').GetText('collation'), 'Normal metadata is returned');
        Cleanup();
    end;

    /// <summary>Issue 70: the exact decoded-binary shape gets the whole-value check only, so base64 with an embedded secret stays byte-exact, while its other strings keep the full scan.</summary>
    [Test]
    procedure Scenario_70_BinaryEmbeddedNotWindowScanned()
    var
        Reply: JsonObject;
        Cell: JsonObject;
        Base64: Text;
    begin
        Initialize(1033);
        UseSixteenCharacterKey();
        // The envelope key (16 characters) is a stored secret that AssertNoSecrets does not reject, so the unscanned base64 can come back.
        Base64 := 'AAAA0123456789abcdefAAAA';
        Mock.SetResponse('{"columns":["payload"],"rows":[{"payload":{"kind":"binary","encoding":"raw","base64":"' + Base64 + '","bytes":18,"contentType":"x 0123456789abcdef y"}}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT payload FROM demo","maxRows":1}');
        AssertSuccess(Reply);
        Cell := Reply.GetArray('rows').GetObject(0).GetObject('payload');
        Assert.AreEqual(Base64, Cell.GetText('base64'), 'base64 is byte-exact (no window scan)');
        Assert.AreEqual('x [redacted] y', Cell.GetText('contentType'), 'Other strings of the cell keep the full scan');
        Cleanup();
    end;

    local procedure VerifyFullScanShape(CellTemplate: Text)
    var
        Reply: JsonObject;
        Serialized: Text;
    begin
        Mock.SetResponse('{"columns":["payload"],"rows":[{"payload":' + StrSubstNo(CellTemplate, 'AAAA' + FakeKeyLbl + 'AAAA') + '}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT payload FROM demo","maxRows":1}');
        AssertSuccess(Reply);
        Reply.GetArray('rows').GetObject(0).WriteTo(Serialized);
        Assert.IsTrue(Serialized.Contains('AAAA[redacted]AAAA'), 'Full scan for ' + CellTemplate);
    end;

    local procedure VerifyLargeBinaryCellByteExact()
    var
        Relay: Record "ODBC Relay Connection ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Reply: JsonObject;
        Cell: JsonObject;
        Secret: SecretText;
        SecretValue: Text;
        Base64: Text;
        Started: DateTime;
    begin
        // [GIVEN] The fixture secrets (lengths 14, 16, 24, 56, with scan hashes) plus one stored with a length but no scan hash (worst case).
        Relay.Get('XODBCMSG');
        SecretValue := 'length-only-secret-70';
        Secret := SecretValue;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, Secret, StrLen(SecretValue));
        Base64 := LargeBase64();
        Assert.IsTrue(StrLen(Base64) >= 200000, 'Fixture has at least 200000 base64 characters');
        Mock.SetResponse('{"columns":["payload"],"rows":[{"payload":' + BinaryCell(Base64, ',"contentType":"image/bmp"') + '}]}');
        // [WHEN] The query runs.
        Started := CurrentDateTime();
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT payload FROM demo","maxRows":1}');
        // [THEN] The cell comes back byte-exact, well inside the 180-second client deadline.
        AssertSuccess(Reply);
        Cell := Reply.GetArray('rows').GetObject(0).GetObject('payload');
        Assert.AreEqual(Base64, Cell.GetText('base64'), 'base64 byte-exact');
        Assert.AreEqual(150003, Cell.GetInteger('bytes'), 'bytes unchanged');
        Assert.AreEqual('image/bmp', Cell.GetText('contentType'), 'contentType unchanged');
        Assert.IsTrue(CurrentDateTime() - Started < 60000, 'Large binary cell returns well inside the deadline');
    end;

    local procedure VerifyBinaryCellWholeSecretRedacted()
    var
        Reply: JsonObject;
    begin
        // [GIVEN] A decoded binary cell whose base64 is exactly the stored agent encryption key.
        Mock.SetResponse('{"columns":["payload"],"rows":[{"payload":' + BinaryCell(FakeKeyLbl, '') + '}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT payload FROM demo","maxRows":1}');
        AssertSuccess(Reply);
        Assert.AreEqual('[redacted]', Reply.GetArray('rows').GetObject(0).GetObject('payload').GetText('base64'), 'Whole-value secret redacted');
    end;

    local procedure VerifyTextCellEmbeddedSecretRedacted()
    var
        Reply: JsonObject;
    begin
        Mock.SetResponse('{"columns":["note"],"rows":[{"note":"Þjóð before ' + FakeKeyLbl + ' after"}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT note FROM demo","maxRows":1}');
        AssertSuccess(Reply);
        Assert.AreEqual('Þjóð before [redacted] after', Reply.GetArray('rows').GetObject(0).GetText('note'), 'Embedded secret redacted, rest unchanged');
    end;

    local procedure VerifyTextOverBudgetRefuses(ExpectedError: Text; ExpectedNextStep: Text)
    var
        Reply: JsonObject;
    begin
        UseLegacyRelayKey();
        // [GIVEN] 30000 text characters x 4 distinct secret lengths = 120000, above the budget.
        Mock.SetResponse('{"columns":["note"],"rows":[{"note":"' + PadStr('', 30000, 't') + '"}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT note FROM demo","maxRows":1}');
        AssertProblem(Reply, 'LimitExceeded');
        AssertRefusedParameter(Reply, 'sql');
        Assert.AreEqual(ExpectedError, Reply.GetText('error'), 'Localized refusal');
        Assert.AreEqual(ExpectedNextStep, Reply.GetText('nextStep'), 'Localized next step');
    end;

    local procedure VerifyBudgetRefusalNoEcho()
    var
        Reply: JsonObject;
        Serialized: Text;
    begin
        UseLegacyRelayKey();
        Mock.SetResponse('{"columns":["note"],"rows":[{"note":"CELLSENTINEL ' + FakeKeyLbl + ' ' + PadStr('', 30000, 'q') + '"}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT note FROM demo","maxRows":1}');
        AssertProblem(Reply, 'LimitExceeded');
        Reply.WriteTo(Serialized);
        Assert.IsFalse(Serialized.Contains('CELLSENTINEL'), 'No cell value in the response');
        Assert.IsFalse(Serialized.Contains('qqqqqqqqqq'), 'No cell text in the response');
        Assert.IsFalse(Serialized.Contains(FakeKeyLbl), 'No secret in the response');
        Assert.IsFalse(Serialized.Contains('fake-relay-key'), 'No relay secret in the response');
        Assert.IsFalse(Reply.GetText('error').Contains('30'), 'No length in the message');
        Assert.IsFalse(Reply.GetText('nextStep').Contains('30'), 'No length in the next step');
        Assert.IsFalse(Reply.Contains('rows'), 'No rows on a refusal');
    end;

    local procedure AssertRefusedParameter(Reply: JsonObject; Expected: Text)
    begin
        if Reply.Contains('parameter') then
            Assert.AreEqual(Expected, Reply.GetText('parameter'), 'Refused parameter')
        else
            Assert.AreEqual(Expected, Reply.GetText('field'), 'Refused parameter');
    end;

    local procedure BinaryCell(Base64: Text; Extra: Text): Text
    begin
        exit('{"kind":"binary","encoding":"nav-compressed","base64":"' + Base64 + '","bytes":150003' + Extra + '}');
    end;

    /// <summary>150003 bytes (01 02 03 repeated) as 200004 base64 characters.</summary>
    local procedure LargeBase64(): Text
    var
        Builder: TextBuilder;
        Index: Integer;
    begin
        for Index := 1 to 50001 do
            Builder.Append('AQID');
        exit(Builder.ToText());
    end;

    /// <summary>Issue #77: a blob-backed Source.Test answer is read from response-GUID and the response blob is deleted, in LCID 1033.</summary>
    [Test]
    procedure BlobPointerResponse_1033()
    begin
        Initialize(1033);
        VerifyBlobPointerResponse();
        Cleanup();
    end;

    /// <summary>Issue #77: a blob-backed Source.Test answer is read from response-GUID and the response blob is deleted, in LCID 1039.</summary>
    [Test]
    procedure BlobPointerResponse_1039()
    begin
        Initialize(1039);
        VerifyBlobPointerResponse();
        Cleanup();
    end;

    local procedure VerifyBlobPointerResponse()
    var
        Source: Record "ODBC Source ori";
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Reply: JsonObject;
    begin
        // Success: the agent's lowercase pointer resolves to the blob body, detection fields come from it, the blob is deleted.
        Stub.Setup(BlobIdentityLbl, true, true);
        BindSubscription(Stub);
        Mock.SetRelayReply(BlobPointerReplyLbl);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        UnbindSubscription(Stub);
        AssertSuccess(Reply);
        Assert.AreEqual('Blob Driver', Reply.GetText('driverName'), 'driver from the blob body');
        Assert.AreEqual('BlobDB', Reply.GetText('dbmsName'), 'dbms from the blob body');
        Assert.AreEqual('1.0', Reply.GetText('dbmsVersion'), 'version from the blob body');
        Assert.AreEqual('BC', Reply.GetObject('databaseInfo').GetText('databaseKind'), 'database kind returned from the blob body');
        Assert.AreEqual('Icelandic_100_CS_AS', Reply.GetObject('databaseInfo').GetText('collation'), 'collation returned from the blob body');
        Assert.AreEqual(1252, Reply.GetObject('databaseInfo').GetInteger('codePage'), 'code page returned from the blob body');
        Source.Get('XODBCMSG');
        Assert.AreEqual('BlobDB', Source."DBMS Name", 'DBMS name persisted from the blob body');
        Assert.AreEqual(Source."Database Kind"::BC, Source."Database Kind", 'database kind persisted from the blob body');
        Assert.AreEqual(1252, Source."Code Page", 'code page persisted from the blob body');
        Assert.AreEqual(1, Stub.DownloadCount(), 'one blob read');
        Assert.AreEqual(BlobNameLbl, Stub.DownloadedName(), 'blob read name');
        Assert.AreEqual(1, Stub.DeleteCount(), 'one blob delete');
        Assert.AreEqual(BlobNameLbl, Stub.DeletedName(), 'blob delete name');

        // Blob read fails: public PreconditionFailed, cleanup still attempted, no blob name or pointer in the answer.
        Mock.Reset();
        Stub.Setup('', false, true);
        BindSubscription(Stub);
        Mock.SetRelayReply(BlobPointerReplyLbl);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        UnbindSubscription(Stub);
        AssertProblem(Reply, 'PreconditionFailed');
        Assert.AreEqual(1, Stub.DownloadCount(), 'read attempted');
        Assert.AreEqual(1, Stub.DeleteCount(), 'delete attempted after the failed read');
        AssertBlobNotLeaked(Reply);

        // Handled response but failed delete: public PreconditionFailed.
        Mock.Reset();
        Stub.Setup(BlobIdentityLbl, true, false);
        BindSubscription(Stub);
        Mock.SetRelayReply(BlobPointerReplyLbl);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        UnbindSubscription(Stub);
        AssertProblem(Reply, 'PreconditionFailed');
        Assert.AreEqual(1, Stub.DeleteCount(), 'delete attempted');
        AssertBlobNotLeaked(Reply);

        // Refused pointer: public PreconditionFailed and no storage request at all.
        Mock.Reset();
        Stub.Setup(BlobIdentityLbl, true, true);
        BindSubscription(Stub);
        Mock.SetRelayReply(BlobBadPointerReplyLbl);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        UnbindSubscription(Stub);
        AssertProblem(Reply, 'PreconditionFailed');
        Assert.AreEqual(0, Stub.DownloadCount(), 'no blob read for a refused pointer');
        Assert.AreEqual(0, Stub.DeleteCount(), 'no blob delete for a refused pointer');
    end;

    local procedure AssertBlobNotLeaked(Reply: JsonObject)
    var
        Serialized: Text;
    begin
        Reply.WriteTo(Serialized);
        Assert.IsFalse(Serialized.Contains('0a1b2c3d'), 'No pointer or blob name in the public answer');
        Assert.IsFalse(Serialized.Contains('response-'), 'No blob name in the public answer');
    end;

    local procedure Invoke(MessageType: Enum "Message Type ori"; Body: Text) Reply: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Request: BigText;
        Response: BigText;
        ResponseType: Text[100];
        TextResponse: Text;
    begin
        Request.AddText(Body);
        Dispatcher.Execute(MessageType, Enum::"Message Version ori"::"1.0", '', 'XODBCMSG', 'application/json', Request, Response, ResponseType, true);
        Response.GetSubText(TextResponse, 1);
        Assert.IsTrue(Reply.ReadFrom(TextResponse), 'Structured dispatch response');
        AssertNoSecrets(Reply.AsToken());
    end;

    local procedure AssertSuccess(Reply: JsonObject)
    begin
        Assert.AreEqual('Success', Reply.GetText('status'), 'Read succeeded: ' + Format(Reply));
        Assert.IsFalse(Reply.Contains('warnings'), 'Valid request has no spurious parameter warnings');
    end;

    local procedure AssertProblem(Reply: JsonObject; ExpectedCode: Text)
    begin
        Assert.AreEqual('Error', Reply.GetText('status'), 'Refusal');
        Assert.AreEqual(ExpectedCode, Reply.GetText('code'), 'Typed code');
        Assert.IsTrue(Reply.GetText('nextStep') <> '', 'Actionable next step');
    end;

    local procedure AssertCalls(Expected: Integer)
    var
        Request: JsonObject;
    begin
        Assert.AreEqual(Expected, Mock.GetRequest(Request), 'Transport invocation count');
    end;

    local procedure AssertNoSecrets(Value: JsonToken)
    var
        Serialized: Text;
    begin
        Value.WriteTo(Serialized);
        AssertSafeText(Serialized);
    end;

    local procedure AssertSafeText(Value: Text)
    begin
        Assert.IsFalse(Value.Contains('x-unit-only'), 'No password');
        Assert.IsFalse(Value.Contains('example.invalid'), 'No connection string');
        Assert.IsFalse(Value.Contains('MDEyMzQ1Njc4OWFiY2RlZg=='), 'No stored key text');
        Assert.IsFalse(Value.Contains('fake-relay-key'), 'No SAS key');
    end;

    local procedure UseSixteenCharacterKey()
    var
        Source: Record "ODBC Source ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
    begin
        Source.Get('XODBCMSG');
        SecretMgt.SetEnvelopeKey(Source.SystemId, '0123456789abcdef');
    end;

    /// <summary>Issue 92: the HMAC scan budget now applies only to a relay key or blob secret that an earlier version stored as SecretText. Re-stores the fixture relay key that way, without a length.</summary>
    local procedure UseLegacyRelayKey()
    var
        Relay: Record "ODBC Relay Connection ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Secret: SecretText;
        SecretValue: Text;
    begin
        Relay.Get('XODBCMSG');
        SecretValue := 'fake-relay-key';
        Secret := SecretValue;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Secret);
    end;

    /// <summary>Issue 92 AC3/AC5: secrets in a column name and in database information are replaced; no secret is in the response.</summary>
    [Test]
    procedure Scenario_92_ColumnAndDatabaseInfoRedacted_1033()
    begin
        VerifyColumnAndDatabaseInfoRedacted(1033);
    end;

    /// <summary>Issue 92 AC3/AC5/AC6: the same in Icelandic (1039).</summary>
    [Test]
    procedure Scenario_92_ColumnAndDatabaseInfoRedacted_1039()
    begin
        VerifyColumnAndDatabaseInfoRedacted(1039);
    end;

    local procedure VerifyColumnAndDatabaseInfoRedacted(NewLanguageId: Integer)
    var
        Reply: JsonObject;
        Serialized: Text;
    begin
        Initialize(NewLanguageId);
        Mock.SetResponse('{"columns":["c fake-relay-key"],"rows":[{"c fake-relay-key":"x ' + FakeKeyLbl + ' y"}],"databaseInfo":{"databaseKind":"BC","navDatabase":true,"collation":"fake-relay-key","codePage":1252,"platformVersion":"29.0","databaseRole":"Tenant","companies":["CRONUS International Ltd."]}}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT c FROM demo","maxRows":1}');
        AssertSuccess(Reply);
        Reply.WriteTo(Serialized);
        Assert.IsFalse(Serialized.Contains('fake-relay-key'), 'No relay key in the response');
        Assert.IsFalse(Serialized.Contains(FakeKeyLbl), 'No envelope key in the response');
        Assert.IsTrue(Serialized.Contains('c [redacted]'), 'Column name redacted');
        Assert.IsTrue(Serialized.Contains('x [redacted] y'), 'Cell redacted');
        Cleanup();
    end;

    /// <summary>Issue 92 AC2: one text of 1,000,000 characters is checked and returned (inline or staged by the source limit).</summary>
    [Test]
    procedure Scenario_92_MillionCharacterText()
    var
        Reply: JsonObject;
        Builder: TextBuilder;
        Index: Integer;
    begin
        Initialize(1033);
        Builder.Append('{"columns":["note"],"rows":[{"note":"');
        for Index := 1 to 1000 do
            Builder.Append(PadStr('', 1000, 'n'));
        Builder.Append('"}]}');
        Mock.SetResponse(Builder.ToText());
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT note FROM demo","maxRows":1}');
        AssertSuccess(Reply);
        Assert.AreEqual(1, Reply.GetInteger('rowCount'), 'One row returned');
        Cleanup();
    end;

    /// <summary>Issue 92 AC1: 100 rows x 10 columns (the duration of this test is the measurement).</summary>
    [Test]
    procedure Scenario_92_Timing_100Rows()
    begin
        VerifyTimedQuery(100);
    end;

    /// <summary>Issue 92 AC1: 1,000 rows x 10 columns.</summary>
    [Test]
    procedure Scenario_92_Timing_1000Rows()
    begin
        VerifyTimedQuery(1000);
    end;

    /// <summary>Issue 92 AC1: 10,000 rows x 10 columns, about 5 million characters, four stored secrets: checked and staged within 60 seconds.</summary>
    [Test]
    procedure Scenario_92_Timing_10000Rows()
    begin
        VerifyTimedQuery(10000);
    end;

    local procedure VerifyTimedQuery(RowCount: Integer)
    var
        Source: Record "ODBC Source ori";
        Blob: Record "ODBC Blob Container ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Reply: JsonObject;
        Builder: TextBuilder;
        Cell: Text;
        StartedAt: DateTime;
        Row: Integer;
        Column: Integer;
    begin
        Initialize(1033);
        // [GIVEN] Four stored secrets: relay key, connection string, envelope key and a blob secret.
        Blob.Code := 'XODBCMSG';
        if not Blob.Insert(true) then;
        SecretMgt.SetSecret(Blob.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret, 'blob-92-timing-secret');
        Source.Get('XODBCMSG');
        Source."Row Cap" := 10000;
        Source."Blob Container Code" := Blob.Code;
        Source.Modify();
        // [GIVEN] RowCount rows of ten 50-character cells (about 500 characters of cell text a row).
        Cell := PadStr('', 50, 'd');
        Builder.Append('{"columns":["c01","c02","c03","c04","c05","c06","c07","c08","c09","c10"],"rows":[');
        for Row := 1 to RowCount do begin
            if Row > 1 then
                Builder.Append(',');
            Builder.Append('{');
            for Column := 1 to 10 do begin
                if Column > 1 then
                    Builder.Append(',');
                Builder.Append('"c' + PadStr('', 2 - StrLen(Format(Column)), '0') + Format(Column) + '":"' + Cell + '"');
            end;
            Builder.Append('}');
        end;
        Builder.Append(']}');
        Mock.SetResponse(Builder.ToText());
        // [WHEN] The query runs with staged output.
        StartedAt := CurrentDateTime();
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT * FROM demo","maxRows":' + Format(RowCount) + ',"output":"staged"}');
        // [THEN] Checked and staged within 60 seconds.
        AssertSuccess(Reply);
        Assert.AreEqual(RowCount, Reply.GetInteger('rowCount'), 'All rows staged');
        Assert.IsTrue(CurrentDateTime() - StartedAt <= 60000, 'Checked and staged within 60 seconds');
        Cleanup();
    end;

    local procedure Initialize(NewLanguageId: Integer)
    var
        Setup: Record "Setup ori";
        Language: Record Language;
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        SetupRef: RecordRef;
        LanguageField: FieldRef;
        FakeText: Text;
    begin
        OriginalLanguage := GlobalLanguage();
        LanguageId := NewLanguageId;
        Setup.GetRecordOnce();
        SetupRef.GetTable(Setup);
        LanguageField := SetupRef.Field(14);
        OriginalDefaultLanguage := Format(LanguageField.Value);
        Language.SetRange("Windows Language ID", LanguageId);
        Language.FindFirst();
        LanguageField.Value := Language.Code;
        SetupRef.Modify();
        GlobalLanguage(LanguageId);
        DeleteFixture();
        Mock.Reset();
        Relay.Code := 'XODBCMSG';
        Relay."Relay Namespace" := 'unit.invalid';
        Relay."Hybrid Connection Name" := 'mock';
        Relay."SAS Key Name" := 'mock';
        Relay.Insert(true);
        FakeText := 'fake-relay-key';
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, FakeText);
        Source.Code := 'XODBCMSG';
        Source."Relay Connection Code" := Relay.Code;
        Source.Transport := Source.Transport::Mock;
        Source."Read Only" := true;
        Source."Row Cap" := 2;
        Source."Timeout (s)" := 17;
        Source.Insert(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, FakeKeyLbl);
        FakeText := FakeConnectionLbl;
        SecretMgt.SetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, FakeText);
    end;

    local procedure Cleanup()
    var
        Setup: Record "Setup ori";
        SetupRef: RecordRef;
        LanguageField: FieldRef;
    begin
        DeleteFixture();
        Mock.Reset();
        Setup.GetRecordOnce();
        SetupRef.GetTable(Setup);
        LanguageField := SetupRef.Field(14);
        LanguageField.Value := OriginalDefaultLanguage;
        SetupRef.Modify();
        GlobalLanguage(OriginalLanguage);
    end;

    local procedure DeleteFixture()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Blob: Record "ODBC Blob Container ori";
    begin
        if Source.Get('XODBCMSG') then
            Source.Delete(true);
        if Relay.Get('XODBCMSG') then
            Relay.Delete(true);
        if Blob.Get('XODBCMSG') then
            Blob.Delete(true);
    end;
}
