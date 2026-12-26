namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.Globalization;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Issue 62: ODBC.Query.Run with pageKey, through the Dispatcher with the mock transport, in LCID 1033 and 1039.</summary>
codeunit 98173 "ODBC Paged Read Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    /// <summary>Issue 62 AC1, AC5: three pages stage the same bytes as one large page, with one header; each page is bound to the last key; the answer shows pages, rows, bytes, last key and the checked order. LCID 1033.</summary>
    [Test]
    procedure SameFileAsOnePage_1033()
    begin
        Initialize(1033);
        VerifySameFileAsOnePage();
        Cleanup();
    end;

    /// <summary>Issue 62 AC2: a full last page, a short last page, an empty last page and no rows at all. LCID 1033.</summary>
    [Test]
    procedure PageEnds_1033()
    begin
        Initialize(1033);
        VerifyPageEnds();
        Cleanup();
    end;

    /// <summary>Issue 62 AC3: empty, repeated, unsorted and unsupported keys are refused; the page is named and nothing is staged. LCID 1033.</summary>
    [Test]
    procedure KeysRefused_1033()
    begin
        Initialize(1033);
        VerifyKeysRefused();
        Cleanup();
    end;

    /// <summary>Issue 62 AC3: a page with other columns, a missing key column and a page without progress are refused. LCID 1033.</summary>
    [Test]
    procedure PagesRefused_1033()
    begin
        Initialize(1033);
        VerifyPagesRefused();
        Cleanup();
    end;

    /// <summary>Issue 62 AC4: a failure on a later page keeps its present error, names the page and stages nothing. LCID 1033.</summary>
    [Test]
    procedure LaterPageFails_1033()
    begin
        Initialize(1033);
        VerifyLaterPageFails();
        Cleanup();
    end;

    /// <summary>Issue 62 AC4: a file at exactly the limit is staged; one byte more is refused and the next page is not read. LCID 1033.</summary>
    [Test]
    procedure FileLimit_1033()
    begin
        Initialize(1033);
        VerifyFileLimit();
        Cleanup();
    end;

    /// <summary>Issue 62 AC6: without pageKey a cut CSV result is one call and has no paging fields. LCID 1033.</summary>
    [Test]
    procedure WithoutPageKey_1033()
    begin
        Initialize(1033);
        VerifyWithoutPageKey();
        Cleanup();
    end;

    /// <summary>Issue 62 AC7: a GUID key named [$systemId] works, and the answer says that the order was not checked. LCID 1033.</summary>
    [Test]
    procedure GuidKey_1033()
    begin
        Initialize(1033);
        VerifyGuidKey();
        Cleanup();
    end;

    /// <summary>Issue 62 AC3, AC7: a text key may arrive in any sort order, is compared exactly, and a repeated page is refused. LCID 1033.</summary>
    [Test]
    procedure TextKey_1033()
    begin
        Initialize(1033);
        VerifyTextKey();
        Cleanup();
    end;

    /// <summary>Issue 62 Ruling answers 1 and 3: every wrong pageKey is refused before the agent is called. LCID 1033.</summary>
    [Test]
    procedure InvalidPageKey_1033()
    begin
        Initialize(1033);
        VerifyInvalidPageKey();
        Cleanup();
    end;

    /// <summary>Issue 62 Ruling answer 3: the key value may not be staged input, and the staged row is not used up. LCID 1033.</summary>
    [Test]
    procedure StagedKeyRefused_1033()
    begin
        Initialize(1033);
        VerifyStagedKeyRefused();
        Cleanup();
    end;

    /// <summary>Issue 62 Ruling answer 5: one event per page; responseTransport and blobCleanup cover all pages. LCID 1033.</summary>
    [Test]
    procedure PageMetadata_1033()
    begin
        Initialize(1033);
        VerifyPageMetadata();
        Cleanup();
    end;

    /// <summary>Issue 62 Ruling answers 3 and 4: the next page is bound to the real key; the file and lastKey are redacted. LCID 1033.</summary>
    [Test]
    procedure KeyRedaction_1033()
    begin
        Initialize(1033);
        VerifyKeyRedaction();
        Cleanup();
    end;

    /// <summary>Issue 62 AC8: help explains time, no single moment, sorting and Origo Data Migration; every field is documented. LCID 1033.</summary>
    [Test]
    procedure HelpCoversPaging_1033()
    begin
        Initialize(1033);
        VerifyHelpCoversPaging();
        Cleanup();
    end;

    /// <summary>Issue 62 The read works with only the read permission set. LCID 1033.</summary>
    [Test]
    procedure RestrictedUser_1033()
    begin
        Initialize(1033);
        VerifyRestrictedUser();
        Cleanup();
    end;

    /// <summary>Issue 62 AC1, AC5: three pages stage the same bytes as one large page, with one header; each page is bound to the last key; the answer shows pages, rows, bytes, last key and the checked order. LCID 1039.</summary>
    [Test]
    procedure SameFileAsOnePage_1039()
    begin
        Initialize(1039);
        VerifySameFileAsOnePage();
        Cleanup();
    end;

    /// <summary>Issue 62 AC2: a full last page, a short last page, an empty last page and no rows at all. LCID 1039.</summary>
    [Test]
    procedure PageEnds_1039()
    begin
        Initialize(1039);
        VerifyPageEnds();
        Cleanup();
    end;

    /// <summary>Issue 62 AC3: empty, repeated, unsorted and unsupported keys are refused; the page is named and nothing is staged. LCID 1039.</summary>
    [Test]
    procedure KeysRefused_1039()
    begin
        Initialize(1039);
        VerifyKeysRefused();
        Cleanup();
    end;

    /// <summary>Issue 62 AC3: a page with other columns, a missing key column and a page without progress are refused. LCID 1039.</summary>
    [Test]
    procedure PagesRefused_1039()
    begin
        Initialize(1039);
        VerifyPagesRefused();
        Cleanup();
    end;

    /// <summary>Issue 62 AC4: a failure on a later page keeps its present error, names the page and stages nothing. LCID 1039.</summary>
    [Test]
    procedure LaterPageFails_1039()
    begin
        Initialize(1039);
        VerifyLaterPageFails();
        Cleanup();
    end;

    /// <summary>Issue 62 AC4: a file at exactly the limit is staged; one byte more is refused and the next page is not read. LCID 1039.</summary>
    [Test]
    procedure FileLimit_1039()
    begin
        Initialize(1039);
        VerifyFileLimit();
        Cleanup();
    end;

    /// <summary>Issue 62 AC6: without pageKey a cut CSV result is one call and has no paging fields. LCID 1039.</summary>
    [Test]
    procedure WithoutPageKey_1039()
    begin
        Initialize(1039);
        VerifyWithoutPageKey();
        Cleanup();
    end;

    /// <summary>Issue 62 AC7: a GUID key named [$systemId] works, and the answer says that the order was not checked. LCID 1039.</summary>
    [Test]
    procedure GuidKey_1039()
    begin
        Initialize(1039);
        VerifyGuidKey();
        Cleanup();
    end;

    /// <summary>Issue 62 AC3, AC7: a text key may arrive in any sort order, is compared exactly, and a repeated page is refused. LCID 1039.</summary>
    [Test]
    procedure TextKey_1039()
    begin
        Initialize(1039);
        VerifyTextKey();
        Cleanup();
    end;

    /// <summary>Issue 62 Ruling answers 1 and 3: every wrong pageKey is refused before the agent is called. LCID 1039.</summary>
    [Test]
    procedure InvalidPageKey_1039()
    begin
        Initialize(1039);
        VerifyInvalidPageKey();
        Cleanup();
    end;

    /// <summary>Issue 62 Ruling answer 3: the key value may not be staged input, and the staged row is not used up. LCID 1039.</summary>
    [Test]
    procedure StagedKeyRefused_1039()
    begin
        Initialize(1039);
        VerifyStagedKeyRefused();
        Cleanup();
    end;

    /// <summary>Issue 62 Ruling answer 5: one event per page; responseTransport and blobCleanup cover all pages. LCID 1039.</summary>
    [Test]
    procedure PageMetadata_1039()
    begin
        Initialize(1039);
        VerifyPageMetadata();
        Cleanup();
    end;

    /// <summary>Issue 62 Ruling answers 3 and 4: the next page is bound to the real key; the file and lastKey are redacted. LCID 1039.</summary>
    [Test]
    procedure KeyRedaction_1039()
    begin
        Initialize(1039);
        VerifyKeyRedaction();
        Cleanup();
    end;

    /// <summary>Issue 62 AC8: help explains time, no single moment, sorting and Origo Data Migration; every field is documented. LCID 1039.</summary>
    [Test]
    procedure HelpCoversPaging_1039()
    begin
        Initialize(1039);
        VerifyHelpCoversPaging();
        Cleanup();
    end;

    /// <summary>Issue 62 The read works with only the read permission set. LCID 1039.</summary>
    [Test]
    procedure RestrictedUser_1039()
    begin
        Initialize(1039);
        VerifyRestrictedUser();
        Cleanup();
    end;

    local procedure VerifySameFileAsOnePage()
    var
        Telemetry: Dictionary of [Text, Text];
        Reply: JsonObject;
        OnePage: Text;
        Paged: Text;
        ContentType: Text;
        FileName: Text;
        OneSize: BigInteger;
        PagedSize: BigInteger;
    begin
        // [GIVEN] Five rows with quotes, a comma, a line break, Icelandic letters and NULL, read as one large page.
        Mock.SetResponse(Page(Row1Tok + ',' + Row2Tok + ',' + Row3Tok + ',' + Row4Tok + ',' + Row5Tok, false));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT Id, Name FROM Items ORDER BY Id","output":"staged","format":"csv"}');
        AssertSuccess(Reply);
        OneSize := TakeStaged(Reply, OnePage, ContentType, FileName);
        // [WHEN] The same rows come in three pages.
        Mock.Reset();
        Mock.AddReply(Page(Row1Tok + ',' + Row2Tok, true));
        Mock.AddReply(Page(Row3Tok + ',' + Row4Tok, true));
        Mock.AddReply(Page(Row5Tok, false));
        Reply := Invoke(PagedRequest());
        // [THEN] The files are the same, byte for byte.
        AssertSuccess(Reply);
        PagedSize := TakeStaged(Reply, Paged, ContentType, FileName);
        Assert.AreEqual(OnePage, Paged, 'Same content as one page');
        Assert.AreEqual(OneSize, PagedSize, 'Same number of bytes');
        Assert.AreEqual('text/csv', ContentType, 'CSV content type');
        // [THEN] Each page starts after the last key of the page before, as a number.
        AssertCalls(3);
        Assert.AreEqual('[0]', Mock.GetParametersOfCall(1), 'Start value');
        Assert.AreEqual('[2]', Mock.GetParametersOfCall(2), 'Second page');
        Assert.AreEqual('[4]', Mock.GetParametersOfCall(3), 'Third page');
        Assert.AreEqual(3, Mock.GetTelemetry(Telemetry), 'One ODBC-0001 per page');
        // [THEN] The answer shows that the read is complete.
        Assert.AreEqual(3, Reply.GetInteger('pages'), 'pages');
        Assert.AreEqual(5, Reply.GetInteger('rowCount'), 'rowCount is the total');
        Assert.AreEqual(PagedSize, Reply.GetBigInteger('byteSize'), 'byteSize is the total');
        Assert.AreEqual(9, Reply.GetInteger('lastKey'), 'lastKey');
        Assert.IsTrue(Reply.GetBoolean('keyOrderVerified'), 'Whole-number order was checked');
        Assert.IsFalse(Reply.GetBoolean('truncated'), 'Never cut');
        Assert.AreEqual('["Id","Name"]', Format(Reply.GetArray('columns')), 'columns');
        Assert.IsFalse(Reply.Contains('rows'), 'No rows in a staged answer');
    end;

    local procedure VerifyPageEnds()
    var
        Reply: JsonObject;
        Content: Text;
        ContentType: Text;
        FileName: Text;
    begin
        // [GIVEN] maxRows 2. [THEN] A last page that is exactly full ends the read.
        Mock.AddReply(Page(Row1Tok + ',' + Row2Tok, true));
        Mock.AddReply(Page(Row3Tok + ',' + Row4Tok, false));
        AssertEnd(Invoke(PagedRequest()), 2, 4);
        // [THEN] A short last page ends the read.
        Mock.Reset();
        Mock.AddReply(Page(Row1Tok + ',' + Row2Tok, true));
        Mock.AddReply(Page(Row3Tok, false));
        AssertEnd(Invoke(PagedRequest()), 2, 3);
        // [THEN] Rows deleted during the read can leave the last page empty.
        Mock.Reset();
        Mock.AddReply(Page(Row1Tok + ',' + Row2Tok, true));
        Mock.AddReply(Page('', false));
        AssertEnd(Invoke(PagedRequest()), 2, 2);
        // [THEN] BC keeps maxRows rows when the agent sends more, and reads on from the last one kept.
        Mock.Reset();
        Mock.AddReply(Page(Row1Tok + ',' + Row2Tok + ',' + Row3Tok, false));
        Mock.AddReply(Page(Row3Tok, false));
        AssertEnd(Invoke(PagedRequest()), 2, 3);
        Assert.AreEqual('[2]', Mock.GetParametersOfCall(2), 'Continues after the last row kept');
        // [THEN] No rows: one page, a file with only the header, no last key and no claim about the order.
        Mock.Reset();
        Mock.AddReply(Page('', false));
        Reply := Invoke(PagedRequest());
        AssertSuccess(Reply);
        Assert.AreEqual(1, Reply.GetInteger('pages'), 'One page');
        Assert.AreEqual(0, Reply.GetInteger('rowCount'), 'No rows');
        Assert.IsFalse(Reply.Contains('lastKey'), 'No last key');
        Assert.IsFalse(Reply.GetBoolean('keyOrderVerified'), 'Nothing was checked');
        TakeStaged(Reply, Content, ContentType, FileName);
        Assert.AreEqual('Id,Name' + CrLf(), Content, 'Header only');
    end;

    local procedure AssertEnd(Reply: JsonObject; Pages: Integer; RowCount: Integer)
    begin
        AssertSuccess(Reply);
        AssertCalls(Pages);
        Assert.AreEqual(Pages, Reply.GetInteger('pages'), 'pages');
        Assert.AreEqual(RowCount, Reply.GetInteger('rowCount'), 'rowCount');
        Assert.IsFalse(Reply.GetBoolean('truncated'), 'Complete');
    end;

    local procedure VerifyKeysRefused()
    begin
        // [THEN] Empty keys on the first page.
        AssertPagesRefused('{"Id":null,"Name":"a"}', '', 1);
        AssertPagesRefused('{"Id":"","Name":"a"}', '', 1);
        AssertPagesRefused('{"Id":"  ","Name":"a"}', '', 1);
        AssertPagesRefused('{"Id":1,"Name":"a"},{"Name":"b"}', '', 1);
        // [THEN] Whole numbers that do not rise, within a page and across pages.
        AssertPagesRefused('{"Id":1,"Name":"a"},{"Id":1,"Name":"b"}', '', 1);
        AssertPagesRefused('{"Id":2,"Name":"a"},{"Id":1,"Name":"b"}', '', 1);
        AssertPagesRefused(Row1Tok + ',' + Row2Tok, Row1Tok + ',' + Row2Tok, 2);
        AssertPagesRefused(Row1Tok + ',' + Row2Tok, Row2Tok, 2);
        // [THEN] Text keys that repeat across pages.
        AssertPagesRefused('{"Id":"b","Name":"a"},{"Id":"a","Name":"b"}', '{"Id":"b","Name":"a"}', 2);
        // [THEN] Key types that are not supported, and a type that changes.
        AssertPagesRefused('{"Id":1.5,"Name":"a"}', '', 1);
        AssertPagesRefused('{"Id":true,"Name":"a"}', '', 1);
        AssertPagesRefused('{"Id":"2026-12-22","Name":"a"}', '', 1);
        AssertPagesRefused('{"Id":"2026-12-22T10:11:12.5","Name":"a"}', '', 1);
        AssertPagesRefused('{"Id":{"kind":"binary","encoding":"raw","base64":"AQID","bytes":3},"Name":"a"}', '', 1);
        AssertPagesRefused(Row1Tok, '{"Id":"2","Name":"a"}', 2);
    end;

    local procedure VerifyPagesRefused()
    begin
        // [THEN] Other columns on a later page would lose cells.
        AssertBodiesRefused(Page(Row1Tok, true), '{"columns":["Id","Name","Extra"],"rows":[{"Id":2,"Name":"a","Extra":1}],"truncated":false}', 2);
        AssertBodiesRefused(Page(Row1Tok, true), '{"columns":["Id","Title"],"rows":[{"Id":2,"Title":"a"}],"truncated":false}', 2);
        // [THEN] The key column must be in the result, with the same letters, also when there are no rows.
        AssertBodiesRefused('{"columns":["ID","Name"],"rows":[{"ID":1,"Name":"a"}],"truncated":false}', '', 1);
        AssertBodiesRefused('{"columns":["ID","Name"],"rows":[],"truncated":false}', '', 1);
        // [THEN] More rows are reported but none are returned: the read stops instead of repeating the page.
        AssertBodiesRefused(Page('', true), '', 1);
        AssertBodiesRefused(Page(Row1Tok, true), Page('', true), 2);
    end;

    local procedure AssertPagesRefused(FirstRows: Text; SecondRows: Text; PageNo: Integer)
    begin
        AssertBodiesRefused(Page(FirstRows, true), Page(SecondRows, false), PageNo);
    end;

    local procedure AssertBodiesRefused(FirstBody: Text; SecondBody: Text; PageNo: Integer)
    var
        Telemetry: Dictionary of [Text, Text];
        Reply: JsonObject;
        Before: Integer;
    begin
        Before := StagingCount();
        Mock.Reset();
        Mock.AddReply(FirstBody);
        Mock.AddReply(SecondBody);
        Reply := Invoke(PagedRequest());
        AssertProblem(Reply, 'PreconditionFailed');
        Assert.AreEqual('pageKey', Reply.GetText('parameter'), 'Parameter for ' + FirstBody + SecondBody);
        AssertPageNamed(Reply, PageNo);
        AssertCalls(PageNo);
        Assert.AreEqual(PageNo, Mock.GetTelemetry(Telemetry), 'One event per page, also for the refused page');
        Assert.AreEqual(Before, StagingCount(), 'Nothing staged for ' + FirstBody + SecondBody);
    end;

    local procedure VerifyLaterPageFails()
    var
        Reply: JsonObject;
        Before: Integer;
    begin
        Before := StagingCount();
        // [GIVEN] The relay answers 503 on page 2. [THEN] The present error, with the page.
        Mock.AddReply(Page(Row1Tok, true));
        Mock.FailRelayFrom(2, true, 503);
        Reply := Invoke(PagedRequest());
        AssertProblem(Reply, 'PreconditionFailed');
        AssertPageNamed(Reply, 2);
        Assert.AreEqual('relayStatus', Reply.GetText('failureStage'), 'failureStage');
        Assert.AreEqual(503, Reply.GetInteger('failureHttpStatus'), 'failureHttpStatus');
        // [GIVEN] The agent refuses page 2 as too large. [THEN] LimitExceeded on maxRows, with the page.
        Mock.Reset();
        Mock.AddReply(Page(Row1Tok, true));
        Mock.FailRelayFrom(2, true, 413);
        Reply := Invoke(PagedRequest());
        AssertProblem(Reply, 'LimitExceeded');
        Assert.AreEqual('maxRows', Reply.GetText('parameter'), 'parameter');
        AssertPageNamed(Reply, 2);
        // [GIVEN] The agent reports an error on page 2.
        Mock.Reset();
        Mock.AddReply(Page(Row1Tok, true));
        Mock.AddReply('{"error":"Password=x-unit-only"}');
        Reply := Invoke(PagedRequest());
        AssertProblem(Reply, 'PreconditionFailed');
        AssertPageNamed(Reply, 2);
        Assert.AreEqual('agentError', Reply.GetText('failureStage'), 'failureStage');
        // [GIVEN] A cell on page 2 that CSV cannot hold.
        Mock.Reset();
        Mock.AddReply(Page(Row1Tok, true));
        Mock.AddReply(Page('{"Id":2,"Name":{"a":1}}', false));
        Reply := Invoke(PagedRequest());
        AssertProblem(Reply, 'PreconditionFailed');
        Assert.AreEqual('Name', Reply.GetText('parameter'), 'The column is named');
        AssertPageNamed(Reply, 2);
        // [THEN] Nothing was staged by any of them.
        Assert.AreEqual(Before, StagingCount(), 'No Blob Staging row');
    end;

    local procedure VerifyFileLimit()
    var
        CapStub: Codeunit "ODBC Staging Cap Stub ori";
        Reply: JsonObject;
        FirstName: Text;
        Before: Integer;
    begin
        // [GIVEN] The limit lowered to 1024 bytes. Header 9 bytes, page 1 row 504 bytes, page 2 row 511 bytes with a two-byte letter.
        BindSubscription(CapStub);
        FirstName := PadStr('', 500, 'a');
        Mock.AddReply(Page('{"Id":1,"Name":"' + FirstName + '"}', true));
        Mock.AddReply(Page('{"Id":2,"Name":"' + PadStr('', 505, 'b') + 'þ"}', false));
        Reply := Invoke(PagedRequest());
        // [THEN] Exactly at the limit is staged.
        AssertSuccess(Reply);
        Assert.AreEqual(1024, Reply.GetInteger('byteSize'), 'Exactly at the limit');
        // [WHEN] Page 2 is one byte longer and a third page exists.
        Before := StagingCount();
        Mock.Reset();
        Mock.AddReply(Page('{"Id":1,"Name":"' + FirstName + '"}', true));
        Mock.AddReply(Page('{"Id":2,"Name":"' + PadStr('', 506, 'b') + 'þ"}', true));
        Mock.AddReply(Page('{"Id":3,"Name":"c"}', false));
        Reply := Invoke(PagedRequest());
        UnbindSubscription(CapStub);
        // [THEN] Refused on page 2, page 3 is not read and nothing is staged.
        AssertProblem(Reply, 'LimitExceeded');
        AssertPageNamed(Reply, 2);
        Assert.IsTrue(Reply.GetText('error').Contains('1024') or Reply.GetText('error').Contains('1.024') or Reply.GetText('error').Contains('1,024'), 'Limit named: ' + Reply.GetText('error'));
        AssertCalls(2);
        Assert.AreEqual(Before, StagingCount(), 'No Blob Staging row');
    end;

    local procedure VerifyWithoutPageKey()
    var
        Reply: JsonObject;
        FieldName: Text;
    begin
        Mock.SetResponse(Page(Row1Tok + ',' + Row2Tok, true));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT Id, Name FROM Items WHERE Id > ? ORDER BY Id","parameters":[0],"maxRows":2,"output":"staged","format":"csv"}');
        AssertSuccess(Reply);
        AssertCalls(1);
        Assert.IsTrue(Reply.GetBoolean('truncated'), 'The cut result says so');
        foreach FieldName in Reply.Keys() do
            Assert.IsFalse(FieldName in ['pages', 'lastKey', 'keyOrderVerified'], 'No paging field: ' + FieldName);
    end;

    local procedure VerifyGuidKey()
    var
        Reply: JsonObject;
        Content: Text;
        ContentType: Text;
        FileName: Text;
    begin
        // [GIVEN] GUIDs in the order SQL Server uses, which is not text order.
        Mock.AddReply('{"columns":["$systemId","Name"],"rows":[{"$systemId":"ffffffff-0000-4000-8000-000000000001","Name":"a"},{"$systemId":"00000000-0000-4000-8000-000000000002","Name":"b"}],"truncated":true}');
        Mock.AddReply('{"columns":["$systemId","Name"],"rows":[{"$systemId":"11111111-0000-4000-8000-000000000003","Name":"c"}],"truncated":false}');
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT [$systemId], Name FROM Items WHERE [$systemId] > ? ORDER BY [$systemId]","parameters":["00000000-0000-0000-0000-000000000000"],"pageKey":{"column":"$systemId","parameter":1},"maxRows":2,"output":"staged","format":"csv"}');
        // [THEN] Both pages are read, and the answer does not claim that the order was checked.
        AssertEnd(Reply, 2, 3);
        Assert.AreEqual('["00000000-0000-4000-8000-000000000002"]', Mock.GetParametersOfCall(2), 'Bound as text');
        Assert.AreEqual('11111111-0000-4000-8000-000000000003', Reply.GetText('lastKey'), 'lastKey');
        Assert.IsFalse(Reply.GetBoolean('keyOrderVerified'), 'Order not checked');
        TakeStaged(Reply, Content, ContentType, FileName);
        Assert.AreEqual('$systemId,Name' + CrLf() + 'ffffffff-0000-4000-8000-000000000001,a' + CrLf() + '00000000-0000-4000-8000-000000000002,b' + CrLf() + '11111111-0000-4000-8000-000000000003,c' + CrLf(), Content, 'File');
    end;

    local procedure VerifyTextKey()
    var
        Reply: JsonObject;
    begin
        // [GIVEN] Text keys that differ only in letter case, in no order BC can check.
        Mock.AddReply(Page('{"Id":"b","Name":"1"},{"Id":"B","Name":"2"}', true));
        Mock.AddReply(Page('{"Id":"a","Name":"3"}', false));
        Reply := Invoke(PagedRequest());
        AssertEnd(Reply, 2, 3);
        Assert.IsFalse(Reply.GetBoolean('keyOrderVerified'), 'Order not checked');
        // [WHEN] The query ignores the parameter and returns page 1 again; its first key is not the last key before it.
        AssertPagesRefused('{"Id":"a","Name":"1"},{"Id":"b","Name":"2"}', '{"Id":"a","Name":"1"},{"Id":"b","Name":"2"}', 2);
    end;

    local procedure VerifyInvalidPageKey()
    begin
        AssertInvalid(SqlTok, '[0]', '"x"', 'staged', 'csv');
        AssertInvalid(SqlTok, '[0]', 'null', 'staged', 'csv');
        AssertInvalid(SqlTok, '[0]', '{}', 'staged', 'csv');
        AssertInvalid(SqlTok, '[0]', '{"column":"Id"}', 'staged', 'csv');
        AssertInvalid(SqlTok, '[0]', '{"parameter":1}', 'staged', 'csv');
        AssertInvalid(SqlTok, '[0]', '{"column":"","parameter":1}', 'staged', 'csv');
        AssertInvalid(SqlTok, '[0]', '{"column":1,"parameter":1}', 'staged', 'csv');
        AssertInvalid(SqlTok, '[0]', '{"column":"Id","parameter":0}', 'staged', 'csv');
        AssertInvalid(SqlTok, '[0]', '{"column":"Id","parameter":2}', 'staged', 'csv');
        AssertInvalid(SqlTok, '[0]', '{"column":"Id","parameter":"1"}', 'staged', 'csv');
        AssertInvalid(SqlTok, '[0]', '{"column":"Id","parameter":1.5}', 'staged', 'csv');
        AssertInvalid(SqlTok, '[0]', '{"column":"Id","parameter":1,"order":"desc"}', 'staged', 'csv');
        // The start value must be text or a whole number.
        AssertInvalid(SqlTok, '[null]', KeyTok, 'staged', 'csv');
        AssertInvalid(SqlTok, '[true]', KeyTok, 'staged', 'csv');
        AssertInvalid(SqlTok, '[0.5]', KeyTok, 'staged', 'csv');
        // Only a staged CSV file can be joined.
        AssertInvalid(SqlTok, '[0]', KeyTok, 'inline', 'csv');
        AssertInvalid(SqlTok, '[0]', KeyTok, 'staged', 'json');
        AssertInvalid(SqlTok, '[0]', KeyTok, 'staged', 'raw');
        // ORDER BY must sort the result itself.
        AssertInvalid('SELECT Id FROM Items WHERE Id > ?', '[0]', KeyTok, 'staged', 'csv');
        AssertInvalid('SELECT Id AS [ORDER BY Id] FROM Items WHERE Id > ?', '[0]', KeyTok, 'staged', 'csv');
        AssertInvalid('SELECT Id, '' ORDER BY Id'' AS a FROM Items WHERE Id > ?', '[0]', KeyTok, 'staged', 'csv');
        AssertInvalid('SELECT Id FROM (SELECT ROW_NUMBER() OVER (ORDER BY Name) AS Id FROM Items) n WHERE Id > ?', '[0]', KeyTok, 'staged', 'csv');
    end;

    local procedure AssertInvalid(Sql: Text; Parameters: Text; PageKey: Text; Output: Text; FormatName: Text)
    var
        Reply: JsonObject;
        Body: Text;
    begin
        Mock.Reset();
        Body := '{"source":"XODBCMSG","sql":"' + Sql + '","parameters":' + Parameters + ',"pageKey":' + PageKey + ',"output":"' + Output + '","format":"' + FormatName + '"}';
        Reply := Invoke(Body);
        AssertProblem(Reply, 'InvalidParameter');
        Assert.AreEqual('pageKey', Reply.GetText('parameter'), 'Refused parameter for ' + Body);
        Assert.IsTrue(Reply.GetText('error').Contains(InvalidTxt()), 'Translated reason: ' + Reply.GetText('error'));
        AssertCalls(0);
    end;

    local procedure VerifyStagedKeyRefused()
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        Reply: JsonObject;
        OutStr: OutStream;
        InStr: InStream;
        StagingId: Guid;
        StagedText: Text;
    begin
        // [GIVEN] The start value as staged text.
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText('A');
        TempBlob.CreateInStream(InStr);
        StagingId := BlobStaging.Create(InStr, 'XODBCMSG.txt', 'text/plain', 'ODBC Test');
        StagedText := '{"stagingId":"' + Format(StagingId, 0, 4) + '","as":"text"}';
        // [THEN] Refused as the key; the staged row is still there.
        AssertInvalid(SqlTok, '[' + StagedText + ']', KeyTok, 'staged', 'csv');
        Assert.IsTrue(BlobStaging.Exists(StagingId), 'The staged row is not used up');
        // [THEN] Another parameter may be staged, and keeps its value on every page.
        Mock.Reset();
        Mock.AddReply(Page(Row1Tok, true));
        Mock.AddReply(Page(Row2Tok, false));
        Reply := Invoke('{"source":"XODBCMSG","sql":"SELECT Id, Name FROM Items WHERE Class = ? AND Id > ? ORDER BY Id","parameters":[' + StagedText + ',0],"pageKey":{"column":"Id","parameter":2},"output":"staged","format":"csv"}');
        AssertEnd(Reply, 2, 2);
        Assert.AreEqual('["A",0]', Mock.GetParametersOfCall(1), 'Page 1');
        Assert.AreEqual('["A",1]', Mock.GetParametersOfCall(2), 'Page 2');
    end;

    local procedure VerifyPageMetadata()
    var
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Telemetry: Dictionary of [Text, Text];
        Reply: JsonObject;
        Before: Integer;
    begin
        // [GIVEN] Page 1 comes through Blob and is cleaned; page 2 comes inline.
        Stub.Setup(Page(Row1Tok, true), true, true);
        BindSubscription(Stub);
        Mock.AddReply(PointerTok);
        Mock.AddReply(Page(Row2Tok, false));
        Reply := Invoke(PagedRequest());
        // [THEN] The answer covers both pages; the last event covers only page 2.
        AssertEnd(Reply, 2, 2);
        Assert.AreEqual('blob', Reply.GetText('responseTransport'), 'A page used Blob');
        Assert.AreEqual('deleted', Reply.GetText('blobCleanup'), 'A page was cleaned');
        Assert.AreEqual(2, Mock.GetTelemetry(Telemetry), 'Events');
        Assert.AreEqual('inline', Telemetry.Get('responseTransport'), 'Page 2 event');
        Assert.AreEqual('none', Telemetry.Get('blobCleanup'), 'Page 2 event');
        // [GIVEN] Page 2 comes through Blob and cannot be cleaned.
        UnbindSubscription(Stub);
        Stub.Setup(Page(Row2Tok, false), true, false);
        BindSubscription(Stub);
        Before := StagingCount();
        Mock.Reset();
        Mock.AddReply(Page(Row1Tok, true));
        Mock.AddReply(PointerTok);
        Reply := Invoke(PagedRequest());
        UnbindSubscription(Stub);
        // [THEN] The read is refused and says that the clean-up failed.
        AssertProblem(Reply, 'PreconditionFailed');
        AssertPageNamed(Reply, 2);
        Assert.AreEqual('blob', Reply.GetText('responseTransport'), 'Blob');
        Assert.AreEqual('failed', Reply.GetText('blobCleanup'), 'Clean-up failed');
        Assert.AreEqual(Before, StagingCount(), 'Nothing staged');
        VerifyRefusedPageMetadata();
    end;

    local procedure VerifyRefusedPageMetadata()
    var
        CapStub: Codeunit "ODBC Staging Cap Stub ori";
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Reply: JsonObject;
        Before: Integer;
    begin
        // [GIVEN] Both pages come inline and page 2 repeats the key.
        Before := StagingCount();
        Mock.Reset();
        Mock.AddReply(Page(Row1Tok, true));
        Mock.AddReply(Page(Row1Tok, false));
        Reply := Invoke(PagedRequest());
        // [THEN] The key refusal names the reply path and the clean-up.
        AssertProblem(Reply, 'PreconditionFailed');
        AssertPageNamed(Reply, 2);
        Assert.AreEqual('inline', Reply.GetText('responseTransport'), 'Inline key refusal');
        Assert.AreEqual('none', Reply.GetText('blobCleanup'), 'Inline key refusal');
        // [GIVEN] Page 1 comes through Blob and is cleaned; page 2 repeats the key.
        Stub.Setup(Page(Row1Tok, true), true, true);
        BindSubscription(Stub);
        Mock.Reset();
        Mock.AddReply(PointerTok);
        Mock.AddReply(Page(Row1Tok, false));
        Reply := Invoke(PagedRequest());
        // [THEN] The key refusal keeps what page 1 did.
        AssertProblem(Reply, 'PreconditionFailed');
        AssertPageNamed(Reply, 2);
        Assert.AreEqual('blob', Reply.GetText('responseTransport'), 'Key refusal after Blob');
        Assert.AreEqual('deleted', Reply.GetText('blobCleanup'), 'Key refusal after Blob');
        // [GIVEN] The same Blob page 1, and page 2 takes the file over the limit.
        BindSubscription(CapStub);
        Mock.Reset();
        Mock.AddReply(PointerTok);
        Mock.AddReply(Page('{"Id":2,"Name":"' + PadStr('', 1100, 'b') + '"}', false));
        Reply := Invoke(PagedRequest());
        UnbindSubscription(CapStub);
        UnbindSubscription(Stub);
        // [THEN] The size refusal keeps what page 1 did.
        AssertProblem(Reply, 'LimitExceeded');
        AssertPageNamed(Reply, 2);
        Assert.AreEqual('blob', Reply.GetText('responseTransport'), 'Size refusal after Blob');
        Assert.AreEqual('deleted', Reply.GetText('blobCleanup'), 'Size refusal after Blob');
        Assert.AreEqual(Before, StagingCount(), 'Nothing staged');
    end;

    local procedure VerifyKeyRedaction()
    var
        Reply: JsonObject;
        Content: Text;
        ContentType: Text;
        FileName: Text;
    begin
        // [GIVEN] A key that contains the stored relay key.
        Mock.AddReply(Page('{"Id":"k fake-relay-key 1","Name":"a"}', true));
        Mock.AddReply(Page('{"Id":"k fake-relay-key 2","Name":"b"}', false));
        Reply := Invoke(PagedRequest());
        AssertEnd(Reply, 2, 2);
        // [THEN] Page 2 starts after the real key.
        Assert.AreEqual('["k fake-relay-key 1"]', Mock.GetParametersOfCall(2), 'Real key bound');
        // [THEN] The secret is in neither the answer nor the file.
        Assert.IsTrue(Reply.GetText('lastKey').Contains('[redacted]'), 'lastKey redacted');
        Assert.IsFalse(Format(Reply).Contains('fake-relay-key'), 'No secret in the answer');
        TakeStaged(Reply, Content, ContentType, FileName);
        Assert.IsFalse(Content.Contains('fake-relay-key'), 'No secret in the file');
        Assert.IsTrue(Content.Contains('[redacted]'), 'Redacted in the file');
    end;

    local procedure VerifyHelpCoversPaging()
    var
        Contracts: Codeunit "ODBC Contract Parts ori";
        Help: Text;
        Fields: Text;
        FieldName: Text;
    begin
        Help := Format(Contracts.Parameters(Enum::"Message Type ori"::"ODBC.Query.Run")) + Contracts.Notes();
        Assert.IsTrue(Help.Contains('pageKey'), 'Parameter documented');
        Assert.IsTrue(Help.Contains('not a picture of one moment'), 'No single moment');
        Assert.IsTrue(Help.Contains('must sort by the key'), 'Sorting');
        Assert.IsTrue(Help.Contains('longer than the caller waits'), 'Time');
        Assert.IsTrue(Help.Contains('Origo Data Migration'), 'When to use Origo Data Migration');
        Fields := Format(Contracts.Response(Enum::"Message Type ori"::"ODBC.Query.Run"));
        foreach FieldName in 'pages,lastKey,keyOrderVerified'.Split(',') do
            Assert.IsTrue(Fields.Contains('"' + FieldName + '"'), 'Field documented: ' + FieldName);
        Assert.IsTrue(Fields.Contains('leave rows out'), 'A wrong sort is explained');
    end;

    local procedure VerifyRestrictedUser()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Handler: Codeunit "ODBC Message Handler ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
        Reply: JsonObject;
    begin
        Request.ReadFrom(PagedRequest());
        TempArgument.Init();
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        Mock.AddReply(Page(Row1Tok, true));
        Mock.AddReply(Page(Row2Tok, false));
        LowerPermissions.SetExactPermissionSet('BIFROST ODBCRead ori');
        Handler.Execute(Enum::"Message Type ori"::"ODBC.Query.Run", TempArgument);
        LowerPermissions.SetOutsideO365Scope();
        Reply := TempArgument.GetResponseJson();
        AssertEnd(Reply, 2, 2);
    end;

    local procedure PagedRequest(): Text
    begin
        exit('{"source":"XODBCMSG","sql":"' + SqlTok + '","parameters":[0],"pageKey":' + KeyTok + ',"maxRows":2,"output":"staged","format":"csv"}');
    end;

    local procedure Page(Rows: Text; Truncated: Boolean): Text
    begin
        exit('{"columns":["Id","Name"],"rows":[' + Rows + '],"truncated":' + Format(Truncated, 0, 9) + '}');
    end;

    local procedure CrLf() Value: Text[2]
    begin
        Value[1] := 13;
        Value[2] := 10;
    end;

    local procedure AssertPageNamed(Reply: JsonObject; PageNo: Integer)
    var
        PageLbl: Label 'The read stopped at page %1 and nothing was staged.', Locked = true;
        IsPageLbl: Label 'Lesturinn stöðvaðist á síðu %1 og ekkert var vistað.', Locked = true;
        Expected: Text;
    begin
        Expected := StrSubstNo(PageLbl, PageNo);
        if LanguageId = 1039 then
            Expected := StrSubstNo(IsPageLbl, PageNo);
        Assert.IsTrue(Reply.GetText('error').EndsWith(Expected), 'Page named in the language of the caller: ' + Reply.GetText('error'));
    end;

    local procedure InvalidTxt(): Text
    begin
        if LanguageId = 1039 then
            exit('pageKey er ógilt.');
        exit('pageKey is invalid.');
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
        SqlTok: Label 'SELECT Id, Name FROM Items WHERE Id > ? ORDER BY Id', Locked = true;
        KeyTok: Label '{"column":"Id","parameter":1}', Locked = true;
        Row1Tok: Label '{"Id":1,"Name":"Þór, \"stór\""}', Locked = true;
        Row2Tok: Label '{"Id":2,"Name":"a\r\nb"}', Locked = true;
        Row3Tok: Label '{"Id":3,"Name":null}', Locked = true;
        Row4Tok: Label '{"Id":4,"Name":2.5}', Locked = true;
        Row5Tok: Label '{"Id":9,"Name":"2026-12-22"}', Locked = true;
        PointerTok: Label '{"queryFileId":"0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d"}', Locked = true;
        FakeConnectionLbl: Label 'Driver={Mock};Server=example.invalid;Password=x-unit-only;', Locked = true;
        FakeKeyLbl: Label 'MDEyMzQ1Njc4OWFiY2RlZg==', Locked = true;
}
