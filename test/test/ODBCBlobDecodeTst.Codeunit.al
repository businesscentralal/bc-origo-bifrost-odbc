namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.Globalization;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Story #20: opt-in BLOB policy, agent support metadata and decoded result preservation.</summary>
codeunit 98150 "ODBC Blob Decode Tst ori"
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
        FakeKeyLbl: Label 'MDEyMzQ1Njc4OWFiY2RlZg==', Locked = true;

    /// <summary>#20 AC2_PolicyAndDecodedResult in LCID 1033.</summary>
    [Test]
    procedure AC2_PolicyAndDecodedResult_1033()
    begin
        Initialize(1033);
        VerifyAC2_PolicyAndDecodedResult();
        Cleanup();
    end;

    /// <summary>#20 AC2_PolicyAndDecodedResult in LCID 1039.</summary>
    [Test]
    procedure AC2_PolicyAndDecodedResult_1039()
    begin
        Initialize(1039);
        VerifyAC2_PolicyAndDecodedResult();
        Cleanup();
    end;

    /// <summary>#20 AC4_InvalidPolicy in LCID 1033.</summary>
    [Test]
    procedure AC4_InvalidPolicy_1033()
    begin
        Initialize(1033);
        VerifyAC4_InvalidPolicy();
        Cleanup();
    end;

    /// <summary>#20 AC4_InvalidPolicy in LCID 1039.</summary>
    [Test]
    procedure AC4_InvalidPolicy_1039()
    begin
        Initialize(1039);
        VerifyAC4_InvalidPolicy();
        Cleanup();
    end;

    /// <summary>#20 AC5_DefaultAndNone in LCID 1033.</summary>
    [Test]
    procedure AC5_DefaultAndNone_1033()
    begin
        Initialize(1033);
        VerifyAC5_DefaultAndNone();
        Cleanup();
    end;

    /// <summary>#20 AC5_DefaultAndNone in LCID 1039.</summary>
    [Test]
    procedure AC5_DefaultAndNone_1039()
    begin
        Initialize(1039);
        VerifyAC5_DefaultAndNone();
        Cleanup();
    end;

    /// <summary>#20 AC5_OlderAgent in LCID 1033.</summary>
    [Test]
    procedure AC5_OlderAgent_1033()
    begin
        Initialize(1033);
        VerifyAC5_OlderAgent();
        Cleanup();
    end;

    /// <summary>#20 AC5_OlderAgent in LCID 1039.</summary>
    [Test]
    procedure AC5_OlderAgent_1039()
    begin
        Initialize(1039);
        VerifyAC5_OlderAgent();
        Cleanup();
    end;

    /// <summary>#20 AC2_StagedDecodedResult in LCID 1033.</summary>
    [Test]
    procedure AC2_StagedDecodedResult_1033()
    begin
        Initialize(1033);
        VerifyAC2_StagedDecodedResult();
        Cleanup();
    end;

    /// <summary>#20 AC2_StagedDecodedResult in LCID 1039.</summary>
    [Test]
    procedure AC2_StagedDecodedResult_1039()
    begin
        Initialize(1039);
        VerifyAC2_StagedDecodedResult();
        Cleanup();
    end;

    /// <summary>AC6c passes an explicit legacy code page unchanged in LCID 1033.</summary>
    [Test]
    procedure AC6c_CodePage_1033()
    begin
        Initialize(1033);
        VerifyCodePage();
        Cleanup();
    end;

    /// <summary>AC6c passes an explicit legacy code page unchanged in LCID 1039.</summary>
    [Test]
    procedure AC6c_CodePage_1039()
    begin
        Initialize(1039);
        VerifyCodePage();
        Cleanup();
    end;

    /// <summary>#20 source detection: StoredDetection, LCID 1033.</summary>
    [Test]
    procedure StoredDetection_1033()
    begin
        Initialize(1033);
        VerifyStoredDetection();
        Cleanup();
    end;

    /// <summary>#20 source detection: StoredDetection, LCID 1039.</summary>
    [Test]
    procedure StoredDetection_1039()
    begin
        Initialize(1039);
        VerifyStoredDetection();
        Cleanup();
    end;

    /// <summary>#20 source detection: FallbackDetection, LCID 1033.</summary>
    [Test]
    procedure FallbackDetection_1033()
    begin
        Initialize(1033);
        VerifyFallbackDetection();
        Cleanup();
    end;

    /// <summary>#20 source detection: FallbackDetection, LCID 1039.</summary>
    [Test]
    procedure FallbackDetection_1039()
    begin
        Initialize(1039);
        VerifyFallbackDetection();
        Cleanup();
    end;

    /// <summary>#20 source detection: OtherDatabase, LCID 1033.</summary>
    [Test]
    procedure OtherDatabase_1033()
    begin
        Initialize(1033);
        VerifyOtherDatabase();
        Cleanup();
    end;

    /// <summary>#20 source detection: OtherDatabase, LCID 1039.</summary>
    [Test]
    procedure OtherDatabase_1039()
    begin
        Initialize(1039);
        VerifyOtherDatabase();
        Cleanup();
    end;

    /// <summary>#20 source detection: DetectionInvalidation, LCID 1033.</summary>
    [Test]
    procedure DetectionInvalidation_1033()
    begin
        Initialize(1033);
        VerifyDetectionInvalidation();
        Cleanup();
    end;

    /// <summary>#20 source detection: DetectionInvalidation, LCID 1039.</summary>
    [Test]
    procedure DetectionInvalidation_1039()
    begin
        Initialize(1039);
        VerifyDetectionInvalidation();
        Cleanup();
    end;

    /// <summary>Invalid detection is refused without persisting a partial identity, LCID 1033.</summary>
    [Test]
    procedure InvalidDetection_1033()
    begin
        Initialize(1033);
        VerifyInvalidDetection();
        Cleanup();
    end;

    /// <summary>Invalid detection is refused without persisting a partial identity, LCID 1039.</summary>
    [Test]
    procedure InvalidDetection_1039()
    begin
        Initialize(1039);
        VerifyInvalidDetection();
        Cleanup();
    end;

    local procedure VerifyInvalidDetection()
    var
        Source: Record "ODBC Source ori";
        Response: JsonObject;
        Info: JsonObject;
        Reply: JsonObject;
        Body: Text;
    begin
        Info := DetectionInfo('BC');
        Info.Replace('navDatabase', false);
        Response.ReadFrom('{"driverName":"Mock","dbmsName":"SQL Server","dbmsVersion":"17"}');
        Response.Add('databaseInfo', Info);
        Response.WriteTo(Body);
        Mock.SetResponse(Body);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        AssertProblem(Reply, 'PreconditionFailed');
        Source.Get('XODBCMSG');
        Assert.AreEqual(Source."Database Kind"::Unknown, Source."Database Kind", 'Invalid probe not cached');
        Assert.AreEqual('', Source."Driver Name", 'Partial identity not cached');
    end;

    /// <summary>Catalogue help describes automatic decoding and stored detection, LCID 1033.</summary>
    [Test]
    procedure DetectionHelp_1033()
    begin
        Initialize(1033);
        VerifyDetectionHelp();
        Cleanup();
    end;

    /// <summary>Catalogue help describes automatic decoding and stored detection, LCID 1039.</summary>
    [Test]
    procedure DetectionHelp_1039()
    begin
        Initialize(1039);
        VerifyDetectionHelp();
        Cleanup();
    end;

    local procedure VerifyDetectionHelp()
    var
        Discovery: Interface "Msg Discovery ori";
        MessageType: Enum "Message Type ori";
        Description: Text;
    begin
        MessageType := MessageType::"ODBC.Query.Run";
        Discovery := MessageType;
        Description := Discovery.GetSelectionDescription();
        Assert.IsTrue(Description.Contains('none'), 'Opt-out appears in localized catalogue');
        if LanguageId = 1039 then
            Assert.IsTrue(Description.Contains('sjálfkrafa'), 'Icelandic automatic default')
        else
            Assert.IsTrue(Description.Contains('automatically'), 'English automatic default');
        MessageType := MessageType::"ODBC.Source.Test";
        Discovery := MessageType;
        Description := Discovery.GetSelectionDescription();
        if LanguageId = 1039 then
            Assert.IsTrue(Description.Contains('stafasett'), 'Icelandic stored detection')
        else
            Assert.IsTrue(Description.Contains('code page'), 'English stored detection');
        MessageType := MessageType::"ODBC.Source.List";
        Discovery := MessageType;
        Description := Discovery.GetSelectionDescription();
        if LanguageId = 1039 then
            Assert.IsTrue(Description.Contains('vistaða greiningu'), 'Icelandic cached metadata')
        else
            Assert.IsTrue(Description.Contains('stored database detection'), 'English cached metadata');
    end;

    local procedure DetectionInfo(Kind: Text) Info: JsonObject
    begin
        Info.Add('databaseKind', Kind);
        Info.Add('navDatabase', Kind in ['NAV', 'BC']);
        Info.Add('collation', 'Icelandic_100_CS_AS');
        Info.Add('codePage', 1252);
        Info.Add('platformVersion', '29.0');
        Info.Add('databaseRole', 'Tenant');
        Info.Add('companies', JsonArrayOfCompanies());
    end;

    local procedure JsonArrayOfCompanies() Companies: JsonArray
    begin
        Companies.Add('XDemo company');
    end;

    local procedure VerifyStoredDetection()
    var
        Source: Record "ODBC Source ori";
        Reply: JsonObject;
        Response: JsonObject;
        Request: JsonObject;
        Entry: JsonToken;
        Body: Text;
        Card: TestPage "ODBC Source Card ori";
    begin
        Response.ReadFrom('{"driverName":"Mock","dbmsName":"SQL Server","dbmsVersion":"17"}');
        Response.Add('databaseInfo', DetectionInfo('BC'));
        Response.WriteTo(Body);
        Mock.SetResponse(Body);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.Test", '{"source":"XODBCMSG"}');
        AssertSuccess(Reply);
        Source.Get('XODBCMSG');
        Assert.AreEqual(Source."Database Kind"::BC, Source."Database Kind", 'Stored kind');
        Assert.AreEqual('Icelandic_100_CS_AS', Source.Collation, 'Stored collation');
        Assert.AreEqual(1252, Source."Code Page", 'Stored code page');
        Assert.AreEqual('29.0', Source."Platform Version", 'Stored platform');
        Assert.AreEqual(Source."Database Role"::Tenant, Source."Database Role", 'Stored role');
        Assert.IsTrue(Source."Detected At" <> 0DT, 'Probe time stored');
        Assert.AreEqual('XDemo company', Reply.GetObject('databaseInfo').GetArray('companies').GetText(0), 'Company names');
        Mock.GetRequest(Request);
        Assert.IsFalse(Request.Contains('databaseInfo'), 'Source.Test always refreshes the probe');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Source.List", '{}');
        foreach Entry in Reply.GetArray('sources') do
            if Entry.AsObject().GetText('code') = Source.Code then
                Assert.AreEqual('BC', Entry.AsObject().GetObject('databaseInfo').GetText('databaseKind'), 'List includes stored metadata');
        Card.OpenEdit();
        Card.GoToRecord(Source);
        Assert.IsTrue(Card.Description.Editable(), 'Description remains editable');
        Assert.IsFalse(Card."Database Kind".Editable(), 'Kind is read only');
        Assert.IsFalse(Card.Collation.Editable(), 'Collation is read only');
        Assert.IsFalse(Card."Code Page".Editable(), 'Code page is read only');
        Assert.IsFalse(Card."Platform Version".Editable(), 'Version is read only');
        Assert.IsFalse(Card."Database Role".Editable(), 'Role is read only');
        Assert.IsFalse(Card."Detected At".Editable(), 'Time is read only');
        Assert.IsFalse(Card.Companies.Editable(), 'Company names are read only');
        Assert.IsTrue(Card.Companies.Value().Contains('XDemo company'), 'Company name is displayed');
        Assert.IsFalse(Card.Companies.Value().Contains('['), 'Company names are not JSON on the card');
        Card.Close();
    end;

    local procedure VerifyFallbackDetection()
    var
        Source: Record "ODBC Source ori";
        Response: JsonObject;
        Reply: JsonObject;
        Request: JsonObject;
        CachedInfo: JsonObject;
        Body: Text;
        DetectedAt: DateTime;
    begin
        Response.ReadFrom('{"columns":["Note"],"rows":[{"Note":{"kind":"text","encoding":"utf8","text":"XNote","bytes":5}}],"blobDecoding":"supported"}');
        Response.Add('databaseInfo', DetectionInfo('NAV'));
        Response.WriteTo(Body);
        Mock.SetResponse(Body);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT Note FROM demo"}');
        AssertSuccess(Reply);
        Assert.AreEqual('supported', Reply.GetText('blobDecoding'), 'Omitted policy can decode a NAV source');
        Mock.GetRequest(Request);
        Assert.IsFalse(Request.Contains('databaseInfo'), 'Unknown source asks agent to probe');
        Source.Get('XODBCMSG');
        Assert.AreEqual(Source."Database Kind"::NAV, Source."Database Kind", 'Fallback detection persisted');
        DetectedAt := Source."Detected At";
        // On subsequent requests the agent echoes the stored identity, without a new probe.
        CachedInfo := Reply.GetObject('databaseInfo');
        CachedInfo.Replace('detectedAt', CreateDateTime(DMY2Date(1, 1, 2020), 0T));
        Response.Replace('databaseInfo', CachedInfo);
        Response.WriteTo(Body);
        Mock.SetResponse(Body);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT Note FROM demo","output":"staged"}');
        AssertSuccess(Reply);
        Mock.GetRequest(Request);
        Assert.AreEqual('NAV', Request.GetObject('databaseInfo').GetText('databaseKind'), 'Cached kind reaches agent');
        Assert.AreEqual(1252, Request.GetObject('databaseInfo').GetInteger('codePage'), 'Cached code page reaches agent');
        Assert.IsTrue(Reply.GetBoolean('staged'), 'Staged path');
        Assert.AreEqual('NAV', Reply.GetObject('databaseInfo').GetText('databaseKind'), 'Staged metadata retained');
        Source.Get('XODBCMSG');
        Assert.AreEqual(Format(DetectedAt, 0, 9), Format(Source."Detected At", 0, 9), 'Cached metadata never advances probe time, even for a stale echoed timestamp');
        RemoveStaging(Reply);
    end;

    local procedure RemoveStaging(Reply: JsonObject)
    var
        Staging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        ContentType: Text;
        FileName: Text;
        StagingId: Guid;
    begin
        Evaluate(StagingId, Reply.GetText('stagingId'));
        Staging.Take(StagingId, TempBlob, ContentType, FileName);
    end;

    local procedure VerifyOtherDatabase()
    var
        Response: JsonObject;
        Reply: JsonObject;
        Body: Text;
    begin
        Response.ReadFrom('{"columns":["Note"],"rows":[{"Note":"AAEC"}],"blobDecoding":"disabled for non-NAV/BC database"}');
        Response.Add('databaseInfo', DetectionInfo('Other'));
        Response.WriteTo(Body);
        Mock.SetResponse(Body);
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT Note FROM demo","blobDecoding":{"mode":"auto"}}');
        AssertSuccess(Reply);
        Assert.AreEqual('AAEC', Reply.GetArray('rows').GetObject(0).GetText('Note'), 'Other database stays raw');
        Assert.AreEqual('disabled for non-NAV/BC database', Reply.GetText('blobDecoding'), 'Not misreported as an old agent');
        Assert.IsFalse(Reply.GetObject('databaseInfo').GetBoolean('navDatabase'), 'Database reason visible');
    end;

    local procedure VerifyDetectionInvalidation()
    var
        Source: Record "ODBC Source ori";
        DatabaseInfo: Codeunit "ODBC Database Info ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        FakeConnection: SecretText;
        FakeText: Text;
    begin
        Source.Get('XODBCMSG');
        DatabaseInfo.Store(Source, DetectionInfo('BC'));
        Source.Transport := Source.Transport::Relay;
        Source.Modify(true);
        Source.Get(Source.Code);
        Assert.AreEqual(Source."Database Kind"::Unknown, Source."Database Kind", 'Transport change invalidates cache');
        DatabaseInfo.Store(Source, DetectionInfo('BC'));
        FakeText := FakeConnectionLbl;
        FakeConnection := FakeText;
        SecretMgt.SetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, FakeConnection);
        Source.Get(Source.Code);
        Assert.AreEqual(Source."Database Kind"::Unknown, Source."Database Kind", 'Connection change invalidates cache');
        Assert.AreEqual(0DT, Source."Detected At", 'Stale probe time cleared');
    end;

    // Stories #20 and #34: the existing message pipeline must preserve the extended policy.
    /// <summary>#34 AC6: ColumnPolicy through the query message, LCID 1033.</summary>
    [Test]
    procedure Scenario_AC06_ColumnPolicy_1033()
    begin
        Initialize(1033);
        VerifyColumnPolicy();
        Cleanup();
    end;

    /// <summary>#34 AC6: ColumnPolicy through the query message, LCID 1039.</summary>
    [Test]
    procedure Scenario_AC06_ColumnPolicy_1039()
    begin
        Initialize(1039);
        VerifyColumnPolicy();
        Cleanup();
    end;

    /// <summary>#34 AC6: ColumnBounds through the query message, LCID 1033.</summary>
    [Test]
    procedure Scenario_AC06_ColumnBounds_1033()
    begin
        Initialize(1033);
        VerifyColumnBounds();
        Cleanup();
    end;

    /// <summary>#34 AC6: ColumnBounds through the query message, LCID 1039.</summary>
    [Test]
    procedure Scenario_AC06_ColumnBounds_1039()
    begin
        Initialize(1039);
        VerifyColumnBounds();
        Cleanup();
    end;

    local procedure VerifyColumnPolicy()
    var
        Reply: JsonObject;
        Request: JsonObject;
        Columns: JsonObject;
    begin
        Mock.SetResponse('{"columns":["Windows","Oem"],"rows":[{"Windows":{"kind":"text","encoding":"codepage-1252","text":"þðæö","bytes":4},"Oem":{"kind":"text","encoding":"codepage-850","text":"þðæö","bytes":4}}],"blobDecoding":"supported"}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT Windows, Oem FROM demo","blobDecoding":{"mode":"listed","codePage":861,"columns":{"Windows":{"format":"text","codePage":1252},"Oem":{"format":"text","codePage":850},"Note":"binarywriter-text"}}}');
        AssertSuccess(Reply);
        Mock.GetRequest(Request);
        Columns := Request.GetObject('blobDecoding').GetObject('columns');
        Assert.AreEqual(1252, Columns.GetObject('Windows').GetInteger('codePage'), 'Windows override preserved');
        Assert.AreEqual('text', Columns.GetObject('Windows').GetText('format'), 'Format preserved');
        Assert.AreEqual(850, Columns.GetObject('Oem').GetInteger('codePage'), 'OEM override preserved');
        Assert.AreEqual('binarywriter-text', Columns.GetText('Note'), 'Original string form preserved');
        Assert.AreEqual(861, Request.GetObject('blobDecoding').GetInteger('codePage'), 'Query default preserved');
        Assert.AreEqual('þðæö', Reply.GetArray('rows').GetObject(0).GetObject('Windows').GetText('text'), 'Windows text preserved');
        Assert.AreEqual('codepage-850', Reply.GetArray('rows').GetObject(0).GetObject('Oem').GetText('encoding'), 'Per-cell encoding preserved');
    end;

    local procedure VerifyColumnBounds()
    var
        Reply: JsonObject;
        Policy: Text;
        Policies: List of [Text];
    begin
        Policies.Add('{"format":"text"}');
        Policies.Add('{"format":"text","codePage":1}');
        Policies.Add('{"format":"text","codePage":65535}');
        foreach Policy in Policies do begin
            Mock.SetResponse('{"columns":[],"rows":[],"blobDecoding":"supported"}');
            Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT Note FROM demo","blobDecoding":{"mode":"listed","columns":{"Note":' + Policy + '}}}');
            AssertSuccess(Reply);
        end;
    end;

    local procedure VerifyCodePage()
    var
        Reply: JsonObject;
        Request: JsonObject;
    begin
        Mock.SetResponse('{"columns":["LegacyText"],"rows":[{"LegacyText":{"kind":"text","encoding":"nav-compressed+codepage-850","text":"þðæö","bytes":4}}],"blobDecoding":"supported"}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT LegacyText FROM demo","blobDecoding":{"mode":"listed","codePage":850,"columns":{"LegacyText":"text"}}}');
        AssertSuccess(Reply);
        Assert.AreEqual('þðæö', Reply.GetArray('rows').GetObject(0).GetObject('LegacyText').GetText('text'), 'Legacy text preserved');
        Assert.AreEqual('nav-compressed+codepage-850', Reply.GetArray('rows').GetObject(0).GetObject('LegacyText').GetText('encoding'), 'Code page identified');
        Mock.GetRequest(Request);
        Assert.AreEqual(850, Request.GetObject('blobDecoding').GetInteger('codePage'), 'Code page passed unchanged');
    end;

    local procedure VerifyAC2_PolicyAndDecodedResult()
    var
        Reply: JsonObject;
        Request: JsonObject;
        NullToken: JsonToken;
    begin
        Mock.SetResponse('{"columns":["Alias","empty"],"rows":[{"Alias":{"kind":"text","encoding":"nav-compressed+binarywriter-utf8","text":"Halló Ísland","bytes":15},"empty":null}],"blobDecoding":"supported"}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT Note AS Alias, empty FROM demo","blobDecoding":{"mode":"listed","columns":{"Alias":"binarywriter-text"}}}');
        AssertSuccess(Reply);
        Assert.AreEqual('supported', Reply.GetText('blobDecoding'), 'Agent support');
        Assert.AreEqual('Halló Ísland', Reply.GetArray('rows').GetObject(0).GetObject('Alias').GetText('text'), 'Decoded cell preserved');
        Reply.GetArray('rows').GetObject(0).Get('empty', NullToken);
        Assert.IsTrue(NullToken.AsValue().IsNull(), 'Null remains null');
        Mock.GetRequest(Request);
        Assert.AreEqual('listed', Request.GetObject('blobDecoding').GetText('mode'), 'Mode unchanged');
        Assert.AreEqual('binarywriter-text', Request.GetObject('blobDecoding').GetObject('columns').GetText('Alias'), 'Alias unchanged');
    end;

    local procedure VerifyAC4_InvalidPolicy()
    var
        Reply: JsonObject;
        Policy: Text;
        Policies: List of [Text];
    begin
        Policies.Add('null');
        Policies.Add('"auto"');
        Policies.Add('{"mode":"bad"}');
        Policies.Add('{"mode":1}');
        Policies.Add('{"columns":[]}');
        Policies.Add('{"columns":{"Note":"guess"}}');
        Policies.Add('{"columns":{"Note":null}}');
        Policies.Add('{"unexpected":true}');
        Policies.Add('{"codePage":0}');
        Policies.Add('{"codePage":-1}');
        Policies.Add('{"codePage":65536}');
        Policies.Add('{"codePage":"850"}');
        Policies.Add('{"codePage":850.5}');
        Policies.Add('{"codePage":null}');
        Policies.Add('{"mode":"listed","columns":{"Note":{}}}');
        Policies.Add('{"mode":"listed","columns":{"Note":{"codePage":1252}}}');
        Policies.Add('{"mode":"listed","columns":{"Note":{"format":null}}}');
        Policies.Add('{"mode":"listed","columns":{"Note":{"format":1}}}');
        Policies.Add('{"mode":"listed","columns":{"Note":{"format":"guess"}}}');
        Policies.Add('{"mode":"listed","columns":{"Note":{"format":"text","unexpected":true}}}');
        Policies.Add('{"mode":"listed","columns":{"Note":{"format":"text","codePage":0}}}');
        Policies.Add('{"mode":"listed","columns":{"Note":{"format":"text","codePage":65536}}}');
        Policies.Add('{"mode":"listed","columns":{"Note":{"format":"text","codePage":-1}}}');
        Policies.Add('{"mode":"listed","columns":{"Note":{"format":"text","codePage":null}}}');
        Policies.Add('{"mode":"listed","columns":{"Note":{"format":"text","codePage":"850"}}}');
        Policies.Add('{"mode":"listed","columns":{"Note":{"format":"text","codePage":850.5}}}');
        Policies.Add('{"mode":"listed","columns":{"Note":{"format":"text","codePage":true}}}');
        Policies.Add('{"mode":"listed","columns":{"Note":[]}}');
        foreach Policy in Policies do begin
            Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT Note FROM demo","blobDecoding":' + Policy + '}');
            AssertProblem(Reply, 'InvalidParameter');
            AssertCalls(0);
        end;
    end;

    local procedure VerifyAC5_DefaultAndNone()
    var
        Baseline: JsonObject;
        Reply: JsonObject;
        Request: JsonObject;
    begin
        Mock.SetResponse('{"columns":["Note"],"rows":[{"Note":"AAEC"}]}');
        Baseline := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT Note FROM demo"}');
        Mock.GetRequest(Request);
        Assert.IsFalse(Request.Contains('blobDecoding'), 'Omitted option stays absent');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT Note FROM demo","blobDecoding":{"mode":"none"}}');
        Assert.AreEqual(Format(Baseline), Format(Reply), 'Default and none retain identical output');
    end;

    local procedure VerifyAC5_OlderAgent()
    var
        Reply: JsonObject;
    begin
        Mock.SetResponse('{"columns":["Note"],"rows":[{"Note":"AAEC"}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT Note FROM demo","blobDecoding":{"mode":"auto"}}');
        AssertSuccess(Reply);
        Assert.AreEqual('unsupported by agent', Reply.GetText('blobDecoding'), 'Older agent reported honestly');
        Assert.AreEqual('AAEC', Reply.GetArray('rows').GetObject(0).GetText('Note'), 'Raw bytes preserved');
    end;

    local procedure VerifyAC2_StagedDecodedResult()
    var
        Staging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        ContentType: Text;
        FileName: Text;
        Reply: JsonObject;
        Content: JsonObject;
        InStr: InStream;
        StagingId: Guid;
    begin
        Mock.SetResponse('{"columns":["Note"],"rows":[{"Note":{"kind":"binary","encoding":"utf8-invalid","base64":"//4=","bytes":2}}],"blobDecoding":"supported"}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT Note FROM demo","output":"staged","blobDecoding":{"mode":"auto"}}');
        AssertSuccess(Reply);
        Assert.IsTrue(Reply.GetBoolean('staged'), 'Staged path');
        Assert.AreEqual('supported', Reply.GetText('blobDecoding'), 'Metadata survives staging');
        Evaluate(StagingId, Reply.GetText('stagingId'));
        Assert.IsTrue(Staging.Take(StagingId, TempBlob, ContentType, FileName), 'Staging readable by owner');
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        Content.ReadFrom(InStr);
        Assert.AreEqual('utf8-invalid', Content.GetArray('rows').GetObject(0).GetObject('Note').GetText('encoding'), 'Decode fallback preserved in staging');

    end;

    /// <summary>#68 AC01_ModelessPolicySendsAuto, LCID 1033.</summary>
    [Test]
    procedure Scenario_AC01_ModelessPolicySendsAuto_1033()
    begin
        Initialize(1033);
        VerifyModelessPolicySendsAuto();
        Cleanup();
    end;

    /// <summary>#68 AC01_ModelessPolicySendsAuto, LCID 1039.</summary>
    [Test]
    procedure Scenario_AC01_ModelessPolicySendsAuto_1039()
    begin
        Initialize(1039);
        VerifyModelessPolicySendsAuto();
        Cleanup();
    end;

    /// <summary>#68 AC02_ModelessPolicyKeepsCodePage, LCID 1033.</summary>
    [Test]
    procedure Scenario_AC02_ModelessPolicyKeepsCodePage_1033()
    begin
        Initialize(1033);
        VerifyModelessPolicyKeepsCodePage();
        Cleanup();
    end;

    /// <summary>#68 AC02_ModelessPolicyKeepsCodePage, LCID 1039.</summary>
    [Test]
    procedure Scenario_AC02_ModelessPolicyKeepsCodePage_1039()
    begin
        Initialize(1039);
        VerifyModelessPolicyKeepsCodePage();
        Cleanup();
    end;

    /// <summary>#68 AC03_ModelessPolicyOlderAgentStatus, LCID 1033.</summary>
    [Test]
    procedure Scenario_AC03_ModelessPolicyOlderAgentStatus_1033()
    begin
        Initialize(1033);
        VerifyModelessPolicyOlderAgentStatus();
        Cleanup();
    end;

    /// <summary>#68 AC03_ModelessPolicyOlderAgentStatus, LCID 1039.</summary>
    [Test]
    procedure Scenario_AC03_ModelessPolicyOlderAgentStatus_1039()
    begin
        Initialize(1039);
        VerifyModelessPolicyOlderAgentStatus();
        Cleanup();
    end;

    /// <summary>#68 AC04_ModelessPolicyDecodedCell, LCID 1033.</summary>
    [Test]
    procedure Scenario_AC04_ModelessPolicyDecodedCell_1033()
    begin
        Initialize(1033);
        VerifyModelessPolicyDecodedCell();
        Cleanup();
    end;

    /// <summary>#68 AC04_ModelessPolicyDecodedCell, LCID 1039.</summary>
    [Test]
    procedure Scenario_AC04_ModelessPolicyDecodedCell_1039()
    begin
        Initialize(1039);
        VerifyModelessPolicyDecodedCell();
        Cleanup();
    end;

    /// <summary>#68 AC05_ExplicitNoneUnchanged, LCID 1033.</summary>
    [Test]
    procedure Scenario_AC05_ExplicitNoneUnchanged_1033()
    begin
        Initialize(1033);
        VerifyExplicitNoneUnchanged();
        Cleanup();
    end;

    /// <summary>#68 AC05_ExplicitNoneUnchanged, LCID 1039.</summary>
    [Test]
    procedure Scenario_AC05_ExplicitNoneUnchanged_1039()
    begin
        Initialize(1039);
        VerifyExplicitNoneUnchanged();
        Cleanup();
    end;

    /// <summary>#68 AC06_EmptyPolicyOmitted, LCID 1033.</summary>
    [Test]
    procedure Scenario_AC06_EmptyPolicyOmitted_1033()
    begin
        Initialize(1033);
        VerifyEmptyPolicyOmitted();
        Cleanup();
    end;

    /// <summary>#68 AC06_EmptyPolicyOmitted, LCID 1039.</summary>
    [Test]
    procedure Scenario_AC06_EmptyPolicyOmitted_1039()
    begin
        Initialize(1039);
        VerifyEmptyPolicyOmitted();
        Cleanup();
    end;

    /// <summary>#68 68_ColumnsAndCallerUnchanged, LCID 1033.</summary>
    [Test]
    procedure Scenario_68_ColumnsAndCallerUnchanged_1033()
    begin
        Initialize(1033);
        VerifyColumnsAndCallerUnchanged();
        Cleanup();
    end;

    /// <summary>#68 68_ColumnsAndCallerUnchanged, LCID 1039.</summary>
    [Test]
    procedure Scenario_68_ColumnsAndCallerUnchanged_1039()
    begin
        Initialize(1039);
        VerifyColumnsAndCallerUnchanged();
        Cleanup();
    end;

    local procedure QueryWithPolicy(Policy: JsonObject) Request: JsonObject
    var
        Client: Codeunit "ODBC Client ori";
        Reader: Codeunit "ODBC Reader ori";
        Parameters: JsonArray;
        DecodingStatus: Text;
    begin
        Mock.SetResponse('{"columns":["Note"],"rows":[{"Note":"AAEC"}]}');
        Client.Query('XODBCMSG', 'SELECT Note FROM demo', Parameters, 1, Policy, Reader, DecodingStatus);
        Assert.AreEqual(1, Mock.GetRequest(Request), 'One transport call');
    end;

    local procedure VerifyModelessPolicySendsAuto()
    var
        Policy: JsonObject;
        Request: JsonObject;
    begin
        Policy.ReadFrom('{"codePage":1252}');
        Request := QueryWithPolicy(Policy);
        Assert.AreEqual('auto', Request.GetObject('blobDecoding').GetText('mode'), 'Mode-less policy sent explicitly as auto');
    end;

    local procedure VerifyModelessPolicyKeepsCodePage()
    var
        Policy: JsonObject;
        Request: JsonObject;
    begin
        Policy.ReadFrom('{"codePage":1252}');
        Request := QueryWithPolicy(Policy);
        Assert.AreEqual(1252, Request.GetObject('blobDecoding').GetInteger('codePage'), 'Caller code page preserved');
        Assert.IsFalse(Policy.Contains('mode'), 'Caller policy is not mutated');
    end;

    local procedure VerifyModelessPolicyOlderAgentStatus()
    var
        Reply: JsonObject;
    begin
        Mock.SetResponse('{"columns":["Note"],"rows":[{"Note":"AAEC"}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMSG","sql":"SELECT Note FROM demo","blobDecoding":{"codePage":1252}}');
        AssertSuccess(Reply);
        Assert.AreEqual('unsupported by agent', Reply.GetText('blobDecoding'), 'Normalized mode participates in status detection');
    end;

    local procedure VerifyModelessPolicyDecodedCell()
    var
        Source: Record "ODBC Source ori";
        Reply: JsonObject;
    begin
        // The request-sensitive fixture, without SetResponse, must see normalized mode=auto.
        Source.Get('XODBCMSG');
        Source.Rename('XODBCMCP');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBCMCP","sql":"SELECT Note, Picture FROM XBlobEvidence","blobDecoding":{"codePage":1252}}');
        Source.Get('XODBCMCP');
        Source.Rename('XODBCMSG');
        AssertSuccess(Reply);
        Assert.AreEqual('text', Reply.GetArray('rows').GetObject(0).GetObject('Note').GetText('kind'), 'Decoded cell object');
        Assert.AreEqual('XODBC note: Halló Ísland!', Reply.GetArray('rows').GetObject(0).GetObject('Note').GetText('text'), 'Decoded Icelandic text');
        Assert.AreEqual('supported', Reply.GetText('blobDecoding'), 'Agent decoding support preserved');
    end;

    local procedure VerifyExplicitNoneUnchanged()
    var
        Policy: JsonObject;
        Request: JsonObject;
    begin
        Policy.ReadFrom('{"mode":"none","codePage":1252}');
        Request := QueryWithPolicy(Policy);
        Assert.AreEqual('none', Request.GetObject('blobDecoding').GetText('mode'), 'Explicit none is unchanged');
        Assert.AreEqual(1252, Request.GetObject('blobDecoding').GetInteger('codePage'), 'Explicit policy code page preserved');
    end;

    local procedure VerifyEmptyPolicyOmitted()
    var
        Policy: JsonObject;
        Request: JsonObject;
    begin
        Request := QueryWithPolicy(Policy);
        Assert.IsFalse(Request.Contains('blobDecoding'), 'Empty policy stays omitted');
    end;

    local procedure VerifyColumnsAndCallerUnchanged()
    var
        Policy: JsonObject;
        Request: JsonObject;
    begin
        Policy.ReadFrom('{"columns":{"Note":"text"}}');
        Request := QueryWithPolicy(Policy);
        Assert.AreEqual('auto', Request.GetObject('blobDecoding').GetText('mode'), 'Columns-only policy uses auto');
        Assert.AreEqual('text', Request.GetObject('blobDecoding').GetObject('columns').GetText('Note'), 'Sent columns preserved');
        Assert.IsFalse(Policy.Contains('mode'), 'Caller JSON is unchanged');
        Assert.AreEqual('text', Policy.GetObject('columns').GetText('Note'), 'Caller columns preserved');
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
        Assert.IsFalse(Value.Contains('MDEyMzQ1Njc4OWFiY2RlZg=='), 'No AES key');
        Assert.IsFalse(Value.Contains('fake-relay-key'), 'No SAS key');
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
        Fixture: SecretText;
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
        Fixture := FakeText;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Fixture);
        Source.Code := 'XODBCMSG';
        Source."Relay Connection Code" := Relay.Code;
        Source."AES Vector" := FakeKeyLbl;
        Source.Transport := Source.Transport::Mock;
        Source."Read Only" := true;
        Source."Row Cap" := 2;
        Source."Timeout (s)" := 17;
        Source.Insert(true);
        FakeText := FakeKeyLbl;
        Fixture := FakeText;
        SecretMgt.SetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::AesKey, Fixture);
        SecretMgt.SetEnvelopeKey(Source.SystemId, '0123456789abcdef');
        FakeText := FakeConnectionLbl;
        Fixture := FakeText;
        SecretMgt.SetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, Fixture);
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
    begin
        if Source.Get('XODBCMSG') then
            Source.Delete(true);
        if Relay.Get('XODBCMSG') then
            Relay.Delete(true);
    end;
}
