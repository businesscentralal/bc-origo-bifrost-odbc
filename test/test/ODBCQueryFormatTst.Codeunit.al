namespace Origo.Bifrost.ODBC.Test;

using Microsoft.Foundation.Company;
using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.Globalization;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Issue 61: ODBC.Query.Run format json, raw and csv and failOnTruncate, with the mock transport, in LCID 1033 and 1039.</summary>
codeunit 98172 "ODBC Query Format Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    /// <summary>Issue 61 AC1: no format and format json stage the same bytes as application/json. LCID 1033.</summary>
    [Test]
    procedure JsonFormatUnchanged_1033()
    begin
        Initialize(1033);
        VerifyJsonFormatUnchanged();
        Cleanup();
    end;

    /// <summary>Issue 61 AC2: FOR JSON split into ~2033-character pieces stages the joined document byte for byte. LCID 1033.</summary>
    [Test]
    procedure RawJsonSplitPieces_1033()
    begin
        Initialize(1033);
        VerifyRawJsonSplitPieces();
        Cleanup();
    end;

    /// <summary>Issue 61 AC3: FOR XML (contentType xml) and STRING_AGG CSV (contentType csv) stage byte for byte with their content types. LCID 1033.</summary>
    [Test]
    procedure RawXmlAndCsv_1033()
    begin
        Initialize(1033);
        VerifyRawXmlAndCsv();
        Cleanup();
    end;

    /// <summary>Issue 61 Ruling 3: raw bytes are UTF-8 of the joined text, no BOM, multibyte, CR/LF and quotes kept. LCID 1033.</summary>
    [Test]
    procedure RawBytesExact_1033()
    begin
        Initialize(1033);
        VerifyRawBytesExact();
        Cleanup();
    end;

    /// <summary>Issue 61 AC4: two columns, zero columns, a number cell, a NULL piece or a decoded blob object are refused; nothing staged. LCID 1033.</summary>
    [Test]
    procedure RawShapeRefused_1033()
    begin
        Initialize(1033);
        VerifyRawShapeRefused();
        Cleanup();
    end;

    /// <summary>Issue 61 AC5: raw without or with unknown contentType, raw or csv not staged, contentType with csv, unknown format, non-boolean failOnTruncate. LCID 1033.</summary>
    [Test]
    procedure FormatParametersRefused_1033()
    begin
        Initialize(1033);
        VerifyFormatParametersRefused();
        Cleanup();
    end;

    /// <summary>Issue 61 AC6 and ruling 2: header, RFC 4180 quoting, invariant numbers, ISO dates unchanged, true/false, NULL and empty as empty, CRLF. LCID 1033.</summary>
    [Test]
    procedure CsvRows_1033()
    begin
        Initialize(1033);
        VerifyCsvRows();
        Cleanup();
    end;

    /// <summary>Issue 61 Ruling 2: a decoded blob object in csv is refused naming the column; nothing staged. LCID 1033.</summary>
    [Test]
    procedure CsvObjectRefused_1033()
    begin
        Initialize(1033);
        VerifyCsvObjectRefused();
        Cleanup();
    end;

    /// <summary>Issue 61 AC7 and ruling 1: exactly N rows stage; N+1 rows and agent-only truncation fail with LimitExceeded when failOnTruncate is true. LCID 1033.</summary>
    [Test]
    procedure FailOnTruncateRowCap_1033()
    begin
        Initialize(1033);
        VerifyFailOnTruncateRowCap();
        Cleanup();
    end;

    /// <summary>Issue 61 AC7: failOnTruncate false stages the truncated result with truncated true, in all three formats. LCID 1033.</summary>
    [Test]
    procedure TruncatedStagedWhenNotFailing_1033()
    begin
        Initialize(1033);
        VerifyTruncatedStagedWhenNotFailing();
        Cleanup();
    end;

    /// <summary>Issue 61 AC8 and ruling 3: raw exactly at the staging cap stages; one byte over is LimitExceeded with nothing staged. LCID 1033.</summary>
    [Test]
    procedure RawStagingCapBoundary_1033()
    begin
        Initialize(1033);
        VerifyRawStagingCapBoundary();
        Cleanup();
    end;

    /// <summary>Issue 61 Scope 7: a stored connection secret in a raw result refuses the call instead of altering the bytes. LCID 1033.</summary>
    [Test]
    procedure RawSecretRefused_1033()
    begin
        Initialize(1033);
        VerifyRawSecretRefused();
        Cleanup();
    end;

    /// <summary>Issue 61 AC1: no format and format json stage the same bytes as application/json. LCID 1039.</summary>
    [Test]
    procedure JsonFormatUnchanged_1039()
    begin
        Initialize(1039);
        VerifyJsonFormatUnchanged();
        Cleanup();
    end;

    /// <summary>Issue 61 AC2: FOR JSON split into ~2033-character pieces stages the joined document byte for byte. LCID 1039.</summary>
    [Test]
    procedure RawJsonSplitPieces_1039()
    begin
        Initialize(1039);
        VerifyRawJsonSplitPieces();
        Cleanup();
    end;

    /// <summary>Issue 61 AC3: FOR XML (contentType xml) and STRING_AGG CSV (contentType csv) stage byte for byte with their content types. LCID 1039.</summary>
    [Test]
    procedure RawXmlAndCsv_1039()
    begin
        Initialize(1039);
        VerifyRawXmlAndCsv();
        Cleanup();
    end;

    /// <summary>Issue 61 Ruling 3: raw bytes are UTF-8 of the joined text, no BOM, multibyte, CR/LF and quotes kept. LCID 1039.</summary>
    [Test]
    procedure RawBytesExact_1039()
    begin
        Initialize(1039);
        VerifyRawBytesExact();
        Cleanup();
    end;

    /// <summary>Issue 61 AC4: two columns, zero columns, a number cell, a NULL piece or a decoded blob object are refused; nothing staged. LCID 1039.</summary>
    [Test]
    procedure RawShapeRefused_1039()
    begin
        Initialize(1039);
        VerifyRawShapeRefused();
        Cleanup();
    end;

    /// <summary>Issue 61 AC5: raw without or with unknown contentType, raw or csv not staged, contentType with csv, unknown format, non-boolean failOnTruncate. LCID 1039.</summary>
    [Test]
    procedure FormatParametersRefused_1039()
    begin
        Initialize(1039);
        VerifyFormatParametersRefused();
        Cleanup();
    end;

    /// <summary>Issue 61 AC6 and ruling 2: header, RFC 4180 quoting, invariant numbers, ISO dates unchanged, true/false, NULL and empty as empty, CRLF. LCID 1039.</summary>
    [Test]
    procedure CsvRows_1039()
    begin
        Initialize(1039);
        VerifyCsvRows();
        Cleanup();
    end;

    /// <summary>Issue 61 Ruling 2: a decoded blob object in csv is refused naming the column; nothing staged. LCID 1039.</summary>
    [Test]
    procedure CsvObjectRefused_1039()
    begin
        Initialize(1039);
        VerifyCsvObjectRefused();
        Cleanup();
    end;

    /// <summary>Issue 61 AC7 and ruling 1: exactly N rows stage; N+1 rows and agent-only truncation fail with LimitExceeded when failOnTruncate is true. LCID 1039.</summary>
    [Test]
    procedure FailOnTruncateRowCap_1039()
    begin
        Initialize(1039);
        VerifyFailOnTruncateRowCap();
        Cleanup();
    end;

    /// <summary>Issue 61 AC7: failOnTruncate false stages the truncated result with truncated true, in all three formats. LCID 1039.</summary>
    [Test]
    procedure TruncatedStagedWhenNotFailing_1039()
    begin
        Initialize(1039);
        VerifyTruncatedStagedWhenNotFailing();
        Cleanup();
    end;

    /// <summary>Issue 61 AC8 and ruling 3: raw exactly at the staging cap stages; one byte over is LimitExceeded with nothing staged. LCID 1039.</summary>
    [Test]
    procedure RawStagingCapBoundary_1039()
    begin
        Initialize(1039);
        VerifyRawStagingCapBoundary();
        Cleanup();
    end;

    /// <summary>Issue 61 Scope 7: a stored connection secret in a raw result refuses the call instead of altering the bytes. LCID 1039.</summary>
    [Test]
    procedure RawSecretRefused_1039()
    begin
        Initialize(1039);
        VerifyRawSecretRefused();
        Cleanup();
    end;

    /// <summary>Issue 61: the read-only check accepts FOR only as FOR JSON or FOR XML. LCID 1033.</summary>
    [Test]
    procedure ForClauseOnlyJsonOrXml_1033()
    begin
        Initialize(1033);
        VerifyForClauseOnlyJsonOrXml();
        Cleanup();
    end;

    /// <summary>Issue 61: the read-only check accepts FOR only as FOR JSON or FOR XML. LCID 1039.</summary>
    [Test]
    procedure ForClauseOnlyJsonOrXml_1039()
    begin
        Initialize(1039);
        VerifyForClauseOnlyJsonOrXml();
        Cleanup();
    end;

    local procedure VerifyForClauseOnlyJsonOrXml()
    var
        Statement: Codeunit "ODBC Read Statement ori";
    begin
        Assert.IsTrue(Statement.IsReadOnly('SELECT id, name FROM demo FOR JSON PATH', 0), 'FOR JSON PATH');
        Assert.IsTrue(Statement.IsReadOnly('SELECT id FROM demo FOR JSON AUTO, INCLUDE_NULL_VALUES', 0), 'FOR JSON AUTO');
        Assert.IsTrue(Statement.IsReadOnly('SELECT id FROM demo FOR XML PATH(''row''), ROOT(''rows'')', 0), 'FOR XML PATH');
        Assert.IsTrue(Statement.IsReadOnly('SELECT (SELECT id FROM demo WHERE id = ? FOR JSON PATH) AS doc', 1), 'FOR JSON in a subquery');
        Assert.IsFalse(Statement.IsReadOnly('SELECT id FROM demo FOR UPDATE', 0), 'FOR UPDATE refused');
        Assert.IsFalse(Statement.IsReadOnly('SELECT id FROM demo FOR BROWSE', 0), 'FOR BROWSE refused');
        Assert.IsFalse(Statement.IsReadOnly('SELECT id FROM demo FOR', 0), 'Trailing FOR refused');
        Assert.IsFalse(Statement.IsReadOnly('SELECT id FROM demo FOR [JSON]', 0), 'Quoted word after FOR refused');
        Assert.IsFalse(Statement.IsReadOnly('SELECT id FROM demo FOR JSON PATH; DELETE FROM demo', 0), 'Delimiter still refused');
        Assert.IsFalse(Statement.IsReadOnly('SELECT id INTO copy FROM demo FOR XML PATH', 0), 'SELECT INTO still refused');
    end;

    local procedure VerifyJsonFormatUnchanged()
    var
        Reply: JsonObject;
        Content: Text;
        Expected: Text;
        ContentType: Text;
        FileName: Text;
    begin
        // [GIVEN] A two-column result.
        Mock.SetResponse(TwoColumnBody());
        // [WHEN] It is staged without format.
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT a, b FROM demo","output":"staged"}');
        AssertSuccess(Reply);
        TakeStaged(Reply, Expected, ContentType, FileName);
        Assert.AreEqual('application/json', ContentType, 'Default staged type');
        Assert.IsFalse(Reply.Contains('format'), 'Default response keeps today''s shape');
        // [WHEN] The same result is staged with format json.
        Mock.SetResponse(TwoColumnBody());
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT a, b FROM demo","output":"staged","format":"json"}');
        AssertSuccess(Reply);
        TakeStaged(Reply, Content, ContentType, FileName);
        // [THEN] The bytes are identical and the type is application/json.
        Assert.AreEqual(Expected, Content, 'format json stages the same bytes as no format');
        Assert.AreEqual('application/json', ContentType, 'format json content type');
        Assert.IsTrue(FileName.EndsWith('.json'), 'json file name');
    end;

    local procedure VerifyRawJsonSplitPieces()
    var
        Pieces: List of [Text];
        Reply: JsonObject;
        Document: Text;
        Content: Text;
        ContentType: Text;
        FileName: Text;
        ByteSize: BigInteger;
    begin
        // [GIVEN] A FOR JSON document of about 5000 characters that SQL Server split into 2033-character rows.
        Document := JsonDocument(120);
        SplitInto(Document, 2033, Pieces);
        Assert.IsTrue(Pieces.Count() >= 3, 'Fixture splits into several pieces');
        Mock.SetResponse(SingleColumnBody('JSON_F52E2B61-18A1-11d1-B105-00805F49916B', Pieces, false));
        // [WHEN] format raw with contentType json is staged.
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT id, name FROM demo FOR JSON PATH","output":"staged","format":"raw","contentType":"json"}');
        // [THEN] The blob is the joined document byte for byte, application/json, and the response has no rows.
        AssertSuccess(Reply);
        Assert.IsFalse(Reply.Contains('rows'), 'No rows');
        Assert.AreEqual('raw', Reply.GetText('format'), 'format echoed');
        Assert.AreEqual(Pieces.Count(), Reply.GetInteger('rowCount'), 'rowCount is the number of pieces');
        Assert.IsFalse(Reply.GetBoolean('truncated'), 'Not truncated');
        Assert.AreEqual('application/json', Reply.GetText('contentType'), 'Response content type');
        ByteSize := TakeStaged(Reply, Content, ContentType, FileName);
        Assert.AreEqual(Document, Content, 'Joined document byte for byte');
        Assert.AreEqual(Format(StrLen(Document) + TwoByteLetters(Document)), Format(ByteSize), 'UTF-8 bytes: one per ASCII character, two per Icelandic letter');
        Assert.AreEqual(Format(ByteSize), Format(Reply.GetBigInteger('byteSize')), 'byteSize is the stored length');
        Assert.AreEqual('application/json', ContentType, 'Staged content type');
        Assert.IsTrue(FileName.StartsWith('XODBCMSG-') and FileName.EndsWith('.json'), 'File name ' + FileName);
        Assert.AreEqual(StrLen('XODBCMSG-yyyyMMddHHmmss.json'), StrLen(FileName), 'Timestamp in the file name');
    end;

    local procedure VerifyRawXmlAndCsv()
    var
        Pieces: List of [Text];
        Reply: JsonObject;
        Document: Text;
        Content: Text;
        ContentType: Text;
        FileName: Text;
    begin
        // [GIVEN] A FOR XML PATH document split into pieces.
        Document := '<rows>' + PadStr('', 3000, 'x').Replace('x', '<r id="1">Þ</r>') + '</rows>';
        Document := CopyStr(Document, 1, 4500) + '</rows>';
        SplitInto(Document, 2033, Pieces);
        Mock.SetResponse(SingleColumnBody('XML_F52E2B61-18A1-11d1-B105-00805F49916B', Pieces, false));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT id FROM demo FOR XML PATH","output":"staged","format":"raw","contentType":"xml"}');
        AssertSuccess(Reply);
        TakeStaged(Reply, Content, ContentType, FileName);
        Assert.AreEqual(Document, Content, 'XML joined byte for byte');
        Assert.AreEqual('application/xml', ContentType, 'XML content type');
        Assert.IsTrue(FileName.EndsWith('.xml'), 'xml file name');
        // [GIVEN] A STRING_AGG CSV in one cell with CR/LF records.
        Clear(Pieces);
        Document := 'id;name' + CrLf() + '1;"Þór, ""Jr"""' + CrLf() + '2;Æsa' + CrLf();
        Pieces.Add(Document);
        Mock.SetResponse(SingleColumnBody('csv', Pieces, false));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT STRING_AGG(line, CHAR(13)) FROM demo","output":"staged","format":"raw","contentType":"csv"}');
        AssertSuccess(Reply);
        TakeStaged(Reply, Content, ContentType, FileName);
        Assert.AreEqual(Document, Content, 'CSV cell staged unchanged');
        Assert.AreEqual('text/csv', ContentType, 'CSV content type');
        Assert.IsTrue(FileName.EndsWith('.csv'), 'csv file name');
    end;

    local procedure VerifyRawBytesExact()
    var
        Pieces: List of [Text];
        Reply: JsonObject;
        Content: Text;
        ContentType: Text;
        FileName: Text;
        Bom: Text[1];
        ByteSize: BigInteger;
    begin
        // [GIVEN] Pieces with Icelandic letters (2 UTF-8 bytes each), CR/LF and quotes.
        Pieces.Add('þð');
        Pieces.Add('æö' + CrLf() + '"q"');
        Mock.SetResponse(SingleColumnBody('doc', Pieces, false));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT doc FROM demo","output":"staged","format":"raw","contentType":"csv"}');
        AssertSuccess(Reply);
        // [THEN] 4 letters x 2 bytes + CR LF + 3 = 13 bytes, no BOM.
        ByteSize := TakeStaged(Reply, Content, ContentType, FileName);
        Assert.AreEqual(Format(13), Format(ByteSize), 'UTF-8 byte length');
        Assert.AreEqual(Format(13), Format(Reply.GetBigInteger('byteSize')), 'byteSize');
        Assert.AreEqual('þðæö' + CrLf() + '"q"', Content, 'Content kept');
        Assert.AreNotEqual(239, LastFirstByte, 'No byte order mark added');
        // [GIVEN] A document that itself starts with U+FEFF keeps it.
        Clear(Pieces);
        Bom[1] := 65279;
        Pieces.Add(Bom + '{}');
        Mock.SetResponse(SingleColumnBody('doc', Pieces, false));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT doc FROM demo","output":"staged","format":"raw","contentType":"json"}');
        AssertSuccess(Reply);
        Assert.AreEqual(Format(5), Format(Reply.GetBigInteger('byteSize')), 'Source BOM (3 bytes) + 2 bytes');
        TakeStaged(Reply, Content, ContentType, FileName);
        Assert.AreEqual(239, LastFirstByte, 'Source BOM kept');
    end;

    local procedure VerifyRawShapeRefused()
    var
        Pieces: List of [Text];
        Before: Integer;
    begin
        Before := StagingCount();
        // [WHEN] Two columns.
        Mock.SetResponse(TwoColumnBody());
        AssertProblem(Invoke(RawRequest()), 'InvalidParameter');
        // [WHEN] Zero columns.
        Mock.SetResponse('{"columns":[],"rows":[]}');
        AssertProblem(Invoke(RawRequest()), 'InvalidParameter');
        // [WHEN] A number cell, a NULL piece, a boolean or a decoded blob object.
        Mock.SetResponse('{"columns":["doc"],"rows":[{"doc":"["},{"doc":7}]}');
        AssertProblem(Invoke(RawRequest()), 'PreconditionFailed');
        Mock.SetResponse('{"columns":["doc"],"rows":[{"doc":"["},{"doc":null},{"doc":"]"}]}');
        AssertProblem(Invoke(RawRequest()), 'PreconditionFailed');
        Mock.SetResponse('{"columns":["doc"],"rows":[{"doc":true}]}');
        AssertProblem(Invoke(RawRequest()), 'PreconditionFailed');
        Mock.SetResponse('{"columns":["doc"],"rows":[{"doc":{"kind":"text","encoding":"utf-8","text":"x"}}]}');
        AssertProblem(Invoke(RawRequest()), 'PreconditionFailed');
        // [THEN] Nothing was staged.
        Assert.AreEqual(Before, StagingCount(), 'No Blob Staging row');
        // [THEN] An empty single-column result is a valid empty document.
        Mock.SetResponse(SingleColumnBody('doc', Pieces, false));
        AssertSuccess(Invoke(RawRequest()));
    end;

    local procedure VerifyFormatParametersRefused()
    begin
        AssertFormatRefused('{"source":"XODBCMSG","sql":"SELECT 1","output":"staged","format":"raw"}', 'contentType');
        AssertFormatRefused('{"source":"XODBCMSG","sql":"SELECT 1","output":"staged","format":"raw","contentType":"html"}', 'contentType');
        AssertFormatRefused('{"source":"XODBCMSG","sql":"SELECT 1","output":"staged","format":"raw","contentType":7}', 'contentType');
        AssertFormatRefused('{"source":"XODBCMSG","sql":"SELECT 1","format":"raw","contentType":"json"}', 'format');
        AssertFormatRefused('{"source":"XODBCMSG","sql":"SELECT 1","output":"inline","format":"raw","contentType":"json"}', 'format');
        AssertFormatRefused('{"source":"XODBCMSG","sql":"SELECT 1","format":"csv"}', 'format');
        AssertFormatRefused('{"source":"XODBCMSG","sql":"SELECT 1","output":"staged","format":"csv","contentType":"csv"}', 'contentType');
        AssertFormatRefused('{"source":"XODBCMSG","sql":"SELECT 1","output":"staged","contentType":"json"}', 'contentType');
        AssertFormatRefused('{"source":"XODBCMSG","sql":"SELECT 1","output":"staged","format":"xml"}', 'format');
        AssertFormatRefused('{"source":"XODBCMSG","sql":"SELECT 1","output":"staged","format":true}', 'format');
        AssertFormatRefused('{"source":"XODBCMSG","sql":"SELECT 1","failOnTruncate":"yes"}', 'failOnTruncate');
        // [THEN] Nothing reached the agent.
        AssertCalls(0);
    end;

    local procedure VerifyCsvRows()
    var
        Reply: JsonObject;
        Content: Text;
        ContentType: Text;
        FileName: Text;
        Expected: Text;
    begin
        // [GIVEN] One row with every scalar kind and the columns in a fixed order.
        Mock.SetResponse('{"columns":["d","dt","looks","num","flag","nul","empty","quoted","name"],"rows":[' +
            '{"d":"2026-12-17","dt":"2026-12-17T18:33:43.569Z","looks":"17.12.2026","num":1234567.5,"flag":true,"nul":null,"empty":"","quoted":"a,b \"c\"\r\nd","name":"Þórður"},' +
            '{"d":"2026-01-01","dt":"","looks":"01/02/03","num":-0.25,"flag":false,"nul":null,"empty":"","quoted":"plain","name":"Æsa"}]}');
        // [WHEN] format csv is staged.
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT * FROM demo","output":"staged","format":"csv","maxRows":2}');
        AssertSuccess(Reply);
        TakeStaged(Reply, Content, ContentType, FileName);
        // [THEN] RFC 4180 CSV with CRLF after every record.
        Expected := 'd,dt,looks,num,flag,nul,empty,quoted,name' + CrLf() +
            '2026-12-17,2026-12-17T18:33:43.569Z,17.12.2026,1234567.5,true,,,"a,b ""c""' + CrLf() + 'd",Þórður' + CrLf() +
            '2026-01-01,,01/02/03,-0.25,false,,,plain,Æsa' + CrLf();
        Assert.AreEqual(Expected, Content, 'CSV content');
        Assert.AreEqual('text/csv', ContentType, 'CSV content type');
        Assert.AreEqual('text/csv', Reply.GetText('contentType'), 'Response content type');
        Assert.IsTrue(FileName.EndsWith('.csv'), 'csv file name');
        Assert.AreEqual(2, Reply.GetInteger('rowCount'), 'rowCount');
        Assert.AreEqual(9, Reply.GetArray('columns').Count(), 'columns returned for csv');
    end;

    local procedure VerifyCsvObjectRefused()
    var
        Reply: JsonObject;
        Before: Integer;
    begin
        Before := StagingCount();
        Mock.SetResponse('{"columns":["id","note"],"rows":[{"id":1,"note":{"kind":"text","encoding":"utf-8","text":"x"}}]}');
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT id, note FROM demo","output":"staged","format":"csv"}');
        AssertProblem(Reply, 'PreconditionFailed');
        Assert.AreEqual('note', Reply.GetText('parameter'), 'Column named in parameter');
        Assert.IsTrue(Reply.GetText('error').Contains('note'), 'Column named in message');
        Assert.AreEqual(Before, StagingCount(), 'No Blob Staging row');
    end;

    local procedure VerifyFailOnTruncateRowCap()
    var
        Reply: JsonObject;
        Before: Integer;
    begin
        Before := StagingCount();
        // [GIVEN] maxRows 3. Exactly 3 rows, agent truncated false: complete, staged.
        Mock.SetResponse(RowsBody(3, false));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT doc FROM demo","output":"staged","format":"raw","contentType":"json","maxRows":3,"failOnTruncate":true}');
        AssertSuccess(Reply);
        Assert.IsFalse(Reply.GetBoolean('truncated'), 'Exactly N rows is complete');
        Before += 1;
        // [WHEN] 4 rows with maxRows 3: a row beyond the cap existed.
        Mock.SetResponse(RowsBody(4, false));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT doc FROM demo","output":"staged","format":"raw","contentType":"json","maxRows":3,"failOnTruncate":true}');
        AssertProblem(Reply, 'LimitExceeded');
        Assert.AreEqual('maxRows', Reply.GetText('parameter'), 'maxRows named');
        Assert.AreEqual(StrSubstNo(RowsOmittedTxt(), 3), Reply.GetText('error'), 'Local omission message');
        // [WHEN] The agent alone reports truncation, no maxRows: Row Cap named.
        Mock.SetResponse(RowsBody(2, true));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT a, b FROM demo","output":"staged","failOnTruncate":true}');
        AssertProblem(Reply, 'LimitExceeded');
        Assert.AreEqual('Row Cap', Reply.GetText('parameter'), 'Row Cap named');
        Assert.AreEqual(StrSubstNo(AgentTruncatedTxt(), 500), Reply.GetText('error'), 'Agent message with requested cap');
        // [WHEN] Both apply.
        Mock.SetResponse(RowsBody(4, true));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT doc FROM demo","output":"staged","format":"csv","maxRows":3,"failOnTruncate":true}');
        AssertProblem(Reply, 'LimitExceeded');
        Assert.AreEqual(StrSubstNo(RowsOmittedTxt(), 3) + ' ' + StrSubstNo(AgentTruncatedTxt(), 3), Reply.GetText('error'), 'Both causes');
        // [THEN] No staging row for the refusals.
        Assert.AreEqual(Before, StagingCount(), 'Refusals stage nothing');
    end;

    local procedure VerifyTruncatedStagedWhenNotFailing()
    var
        Reply: JsonObject;
        Content: Text;
        ContentType: Text;
        FileName: Text;
    begin
        // [WHEN] N+1 rows and agent truncation with failOnTruncate false or omitted, in json, raw and csv.
        Mock.SetResponse(RowsBody(4, false));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT doc FROM demo","output":"staged","maxRows":3,"failOnTruncate":false}');
        AssertSuccess(Reply);
        Assert.IsTrue(Reply.GetBoolean('truncated'), 'json: truncated true');
        Assert.AreEqual(3, Reply.GetInteger('rowCount'), 'json: capped rows');
        Mock.SetResponse(RowsBody(4, false));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT doc FROM demo","output":"staged","format":"raw","contentType":"json","maxRows":3}');
        AssertSuccess(Reply);
        Assert.IsTrue(Reply.GetBoolean('truncated'), 'raw: truncated true');
        TakeStaged(Reply, Content, ContentType, FileName);
        Assert.AreEqual('p1p2p3', Content, 'raw: retained pieces');
        Mock.SetResponse(RowsBody(2, true));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT doc FROM demo","output":"staged","format":"csv","failOnTruncate":false}');
        AssertSuccess(Reply);
        Assert.IsTrue(Reply.GetBoolean('truncated'), 'csv: agent truncated true');
    end;

    local procedure VerifyRawStagingCapBoundary()
    var
        CapStub: Codeunit "ODBC Staging Cap Stub ori";
        Pieces: List of [Text];
        Reply: JsonObject;
        Before: Integer;
    begin
        // [GIVEN] The staging cap lowered to 1024 bytes (production 26214400) and a document of exactly 1024 bytes: 1022 ASCII + one 2-byte letter.
        BindSubscription(CapStub);
        Pieces.Add(PadStr('', 1022, 'a'));
        Pieces.Add('þ');
        Mock.SetResponse(SingleColumnBody('doc', Pieces, false));
        Reply := Invoke(RawRequest());
        AssertSuccess(Reply);
        Assert.AreEqual(Format(1024), Format(Reply.GetBigInteger('byteSize')), 'Exactly at the cap is staged');
        // [WHEN] One byte more.
        Before := StagingCount();
        Pieces.Add('a');
        Mock.SetResponse(SingleColumnBody('doc', Pieces, false));
        Reply := Invoke(RawRequest());
        UnbindSubscription(CapStub);
        // [THEN] The existing size error names size and limit; nothing staged.
        AssertProblem(Reply, 'LimitExceeded');
        Assert.IsTrue(Reply.GetText('error').Contains('1025'), 'Size named: ' + Reply.GetText('error'));
        Assert.IsTrue(Reply.GetText('error').Contains('1024'), 'Limit named');
        Assert.AreEqual(Before, StagingCount(), 'No Blob Staging row');
    end;

    local procedure VerifyRawSecretRefused()
    var
        Pieces: List of [Text];
        Reply: JsonObject;
        Before: Integer;
    begin
        // [GIVEN] The stored connection string split over two pieces.
        Before := StagingCount();
        Pieces.Add('{"c":"' + CopyStr(FakeConnectionLbl, 1, 20));
        Pieces.Add(CopyStr(FakeConnectionLbl, 21) + '"}');
        Mock.SetResponse(SingleColumnBody('doc', Pieces, false));
        Reply := Invoke(RawRequest());
        // [THEN] PreconditionFailed, nothing staged, no secret in the reply (Invoke asserts).
        AssertProblem(Reply, 'PreconditionFailed');
        Assert.AreEqual(Before, StagingCount(), 'No Blob Staging row');
    end;

    local procedure AssertFormatRefused(Body: Text; Parameter: Text)
    var
        Reply: JsonObject;
    begin
        Reply := Invoke(Body);
        AssertProblem(Reply, 'InvalidParameter');
        Assert.AreEqual(Parameter, Reply.GetText('parameter'), 'Refused parameter for ' + Body);
    end;

    local procedure RawRequest(): Text
    begin
        exit('{"source":"XODBCMSG","sql":"SELECT doc FROM demo","output":"staged","format":"raw","contentType":"json"}');
    end;

    local procedure RowsBody(RowCount: Integer; Truncated: Boolean): Text
    var
        Pieces: List of [Text];
        Index: Integer;
    begin
        for Index := 1 to RowCount do
            Pieces.Add('p' + Format(Index));
        exit(SingleColumnBody('doc', Pieces, Truncated));
    end;

    local procedure SingleColumnBody(Column: Text; Pieces: List of [Text]; Truncated: Boolean) Body: Text
    var
        Payload: JsonObject;
        Columns: JsonArray;
        Rows: JsonArray;
        Row: JsonObject;
        Piece: Text;
    begin
        Columns.Add(Column);
        foreach Piece in Pieces do begin
            Clear(Row);
            Row.Add(Column, Piece);
            Rows.Add(Row);
        end;
        Payload.Add('columns', Columns);
        Payload.Add('rows', Rows);
        Payload.Add('truncated', Truncated);
        Payload.WriteTo(Body);
    end;

    local procedure TwoColumnBody(): Text
    begin
        exit('{"columns":["a","b"],"rows":[{"a":1,"b":"Þór"},{"a":2.5,"b":null}],"truncated":false}');
    end;

    local procedure JsonDocument(Items: Integer) Document: Text
    var
        Builder: TextBuilder;
        Index: Integer;
    begin
        Builder.Append('[');
        for Index := 1 to Items do begin
            if Index > 1 then
                Builder.Append(',');
            Builder.Append('{"id":' + Format(Index) + ',"name":"Vara ' + Format(Index) + ' með langt heiti til að fylla skjalið upp"}');
        end;
        Builder.Append(']');
        Document := Builder.ToText();
    end;

    local procedure TwoByteLetters(Value: Text): Integer
    begin
        exit(StrLen(Value) - StrLen(DelChr(Value, '=', 'áéíóúýþæöðÁÉÍÓÚÝÞÆÖÐ')));
    end;

    local procedure SplitInto(Document: Text; Size: Integer; var Pieces: List of [Text])
    var
        Position: Integer;
    begin
        Position := 1;
        while Position <= StrLen(Document) do begin
            Pieces.Add(CopyStr(Document, Position, Size));
            Position += Size;
        end;
    end;

    local procedure CrLf() Value: Text[2]
    begin
        Value[1] := 13;
        Value[2] := 10;
    end;

    local procedure RowsOmittedTxt(): Text
    var
        Lbl: Label 'Rows beyond the cap of %1 were omitted.', Comment = '%1 = cap';
        IsLbl: Label 'Línum umfram hámarkið %1 var sleppt.', Locked = true;
    begin
        if LanguageId = 1039 then
            exit(IsLbl);
        exit(Lbl);
    end;

    local procedure AgentTruncatedTxt(): Text
    var
        Lbl: Label 'The agent reported a truncated result (requested cap %1).', Comment = '%1 = cap';
        IsLbl: Label 'Miðlarinn tilkynnti styttta niðurstöðu (umbeðið hámark %1).', Locked = true;
    begin
        if LanguageId = 1039 then
            exit(IsLbl);
        exit(Lbl);
    end;

    local procedure TakeStaged(Reply: JsonObject; var Content: Text; var ContentType: Text; var FileName: Text): BigInteger
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        ByteStr: InStream;
        Value: Byte;
        StagingId: Guid;
    begin
        Assert.IsTrue(Evaluate(StagingId, Reply.GetText('stagingId')), 'stagingId is a GUID');
        Assert.IsTrue(BlobStaging.Take(StagingId, TempBlob, ContentType, FileName), 'Staging row readable by its creator');
        LastFirstByte := -1;
        TempBlob.CreateInStream(ByteStr);
        if not ByteStr.EOS() then begin
            ByteStr.Read(Value);
            LastFirstByte := Value;
        end;
        Content := '';
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        InStr.Read(Content);
        exit(TempBlob.Length());
    end;

    local procedure StagingCount(): Integer
    var
        Staging: RecordRef;
    begin
        // Foundation's Blob Staging table is internal, so it is read by number (as in ODBC Messages Tst ori).
        Staging.Open(10078382);
        exit(Staging.Count());
    end;

    local procedure Invoke(Body: Text) Reply: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Request: BigText;
        Response: BigText;
        ResponseType: Text[100];
        TextResponse: Text;
        Serialized: Text;
    begin
        Request.AddText(Body);
        Dispatcher.Execute(Enum::"Message Type ori"::"ODBC.Query.Run", Enum::"Message Version ori"::"1.0", '', 'XODBCMSG', 'application/json', Request, Response, ResponseType, true);
        Response.GetSubText(TextResponse, 1);
        Assert.IsTrue(Reply.ReadFrom(TextResponse), 'Structured dispatch response');
        Reply.WriteTo(Serialized);
        Assert.IsFalse(Serialized.Contains('x-unit-only'), 'No password');
        Assert.IsFalse(Serialized.Contains('example.invalid'), 'No connection string');
    end;

    local procedure AssertSuccess(Reply: JsonObject)
    begin
        Assert.AreEqual('Success', Reply.GetText('status'), 'Read succeeded: ' + Format(Reply));
        Assert.IsFalse(Reply.Contains('warnings'), 'No parameter warnings');
    end;

    local procedure AssertProblem(Reply: JsonObject; ExpectedCode: Text)
    begin
        Assert.AreEqual('Error', Reply.GetText('status'), 'Refusal: ' + Format(Reply));
        Assert.AreEqual(ExpectedCode, Reply.GetText('code'), 'Typed code: ' + Format(Reply));
        Assert.IsTrue(Reply.GetText('nextStep') <> '', 'Actionable next step');
    end;

    local procedure AssertCalls(Expected: Integer)
    var
        Request: JsonObject;
    begin
        Assert.AreEqual(Expected, Mock.GetRequest(Request), 'Transport invocation count');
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
        Source."Row Cap" := 500;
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
    begin
        if Source.Get('XODBCMSG') then
            Source.Delete(true);
        if Relay.Get('XODBCMSG') then
            Relay.Delete(true);
    end;

    var
        Assert: Codeunit "Library Assert";
        Mock: Codeunit "ODBC Mock Transport ori";
        OriginalLanguage: Integer;
        OriginalDefaultLanguage: Text;
        LanguageId: Integer;
        LastFirstByte: Integer;
        FakeConnectionLbl: Label 'Driver={Mock};Server=example.invalid;Password=x-unit-only;', Locked = true;
        FakeKeyLbl: Label 'MDEyMzQ1Njc4OWFiY2RlZg==', Locked = true;
}
