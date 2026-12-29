namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;
using System.Security.Encryption;

/// <summary>In-memory agent and telemetry observer. It has no HTTP client and uses only fake fixtures.</summary>
codeunit 98122 "ODBC Mock Transport ori" implements "ODBC Transport ori"
{
    SingleInstance = true;

    /// <summary>Resets all state between tests.</summary>
    procedure Reset()
    begin
        Clear(LastRequest);
        Clear(Reply);
        Clear(RepliesByRequest);
        Clear(KeptRows);
        KeepRows := false;
        Clear(LastOperation);
        Clear(LastDimensions);
        Calls := 0;
        Events := 0;
        FingerprintLoads := 0;
        RaiseFailure := false;
        SimulateRelay := false;
        SimulatedRelaySent := false;
        SimulatedRelayStatus := 0;
        UseRelayReply := false;
        Clear(RelayReplyBody);
        Clear(Replies);
        Clear(Requests);
        FailFromCall := 0;
        Clear(Operations);
        DuringCall := '';
    end;

    /// <summary>Issue 62: adds the answer of the next page. Call 1 gets the first answer, call 2 the second. A body with queryFileId passes the production relay handler.</summary>
    /// <param name="Body">Response JSON.</param>
    procedure AddReply(Body: Text)
    begin
        Replies.Add(Body);
    end;

    /// <summary>Issue 62: a relay outcome that starts at a later call, so earlier pages succeed.</summary>
    /// <param name="CallNo">First call that fails.</param>
    /// <param name="Sent">False selects relaySend. True selects relayStatus.</param>
    /// <param name="StatusCode">Numeric HTTP status.</param>
    procedure FailRelayFrom(CallNo: Integer; Sent: Boolean; StatusCode: Integer)
    begin
        FailRelay(Sent, StatusCode);
        FailFromCall := CallNo;
    end;

    /// <summary>Issue 62: the parameters sent in one call, as JSON.</summary>
    /// <param name="CallNo">Call number, counted from 1.</param>
    /// <returns>The serialized parameters array.</returns>
    procedure GetParametersOfCall(CallNo: Integer): Text
    begin
        exit(Requests.Get(CallNo));
    end;

    /// <summary>Number of times ODBC Secret Mgt ori read the secrets of a source to build fingerprints since Reset (issue 70 AC07).</summary>
    /// <returns>The load count.</returns>
    procedure GetFingerprintLoads(): Integer
    begin
        exit(FingerprintLoads);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"ODBC Secret Mgt ori", OnAfterCollectFingerprints, '', false, false)]
    local procedure CountFingerprintLoads(SourceId: Guid)
    begin
        FingerprintLoads += 1;
    end;

    /// <summary>Sets the agent JSON response.</summary>
    /// <param name="Body">Response JSON.</param>
    procedure SetResponse(Body: Text)
    begin
        Reply.ReadFrom(Body);
    end;

    /// <summary>Issue 125: sets the answer for every request whose operation is this text or whose SQL contains it.</summary>
    /// <param name="Match">Operation name, or a part of the SQL.</param>
    /// <param name="Body">Response JSON.</param>
    procedure SetReplyFor(Match: Text; Body: Text)
    begin
        RepliesByRequest.Set(Match, Body);
    end;

    /// <summary>
    /// Issue 136: plays an external table with two mapped columns, the key first. A MERGE adds the rows whose key is new
    /// and changes the others. It shows what the app sends, not how SQL Server behaves.
    /// </summary>
    procedure StartKeepingRows()
    begin
        KeepRows := true;
    end;

    /// <summary>The rows of the external table that StartKeepingRows plays.</summary>
    /// <returns>The value of the second column by key.</returns>
    procedure GetKeptRows(): Dictionary of [Integer, Text]
    begin
        exit(KeptRows);
    end;

    // The two values of each row.
    local procedure MergeRows(Parameters: JsonArray; var Response: JsonObject)
    var
        Index: Integer;
        AffectedRows: Integer;
    begin
        Index := 0;
        while Index < Parameters.Count() do begin
            KeptRows.Set(Parameters.GetInteger(Index), Parameters.GetText(Index + 1));
            AffectedRows += 1;
            Index += 2;
        end;
        Response.Add('affectedRows', AffectedRows);
    end;

    local procedure FindReplyFor(Operation: Text; SqlText: Text; var Response: JsonObject): Boolean
    var
        Match: Text;
    begin
        foreach Match in RepliesByRequest.Keys() do
            if (Match = Operation) or SqlText.Contains(Match) then
                exit(Response.ReadFrom(RepliesByRequest.Get(Match)));
        exit(false);
    end;

    /// <summary>Makes the next sends pass this relay reply body through the production relay response handler (blob pointer, cleanup, error order) instead of returning the canned response. Pair it with ODBC Blob Seam Stub ori so no storage call runs.</summary>
    /// <param name="Body">The relay reply body, a JSON object with a queryFileId pointer.</param>
    procedure SetRelayReply(Body: Text)
    begin
        RelayReplyBody := Body;
        UseRelayReply := true;
    end;

    /// <summary>Enables a transport failure that deliberately includes fake credentials.</summary>
    procedure Fail()
    begin
        RaiseFailure := true;
    end;

    /// <summary>The next send records a relay outcome through the production classifier and then fails, without HTTP.</summary>
    /// <param name="Sent">False selects relaySend. True selects relayStatus.</param>
    /// <param name="StatusCode">Numeric HTTP status. Only 100 to 599 is kept, and only when Sent is true.</param>
    procedure FailRelay(Sent: Boolean; StatusCode: Integer)
    begin
        SimulateRelay := true;
        SimulatedRelaySent := Sent;
        SimulatedRelayStatus := StatusCode;
    end;

    /// <summary>Captures a request and returns the configured response without any external calls.</summary>
    /// <param name="Source">Validated source.</param>
    /// <param name="Operation">Requested operation.</param>
    /// <param name="Request">Captured request.</param>
    /// <param name="Response">Configured response.</param>
    procedure Send(Source: Record "ODBC Source ori"; Operation: Text; Request: JsonObject; var Response: JsonObject)
    begin
        Calls += 1;
        LastRequest := Request.Clone().AsObject();
        LastOperation := Operation;
        Operations.Add(Operation);
        Requests.Add(Format(Request.GetArray('parameters')));
        if RaiseFailure then
            Error('Mock failure: Driver={Mock};Server=example.invalid;Password=x-unit-only; MDEyMzQ1Njc4OWFiY2RlZg== fake-relay-key');
        if SimulateRelay and (Calls >= FailFromCall) then begin
            RelayTransport.NoteRelayHttp(SimulatedRelaySent, SimulatedRelayStatus);
            Error('Simulated relay outcome');
        end;
        if Source.Code = 'XODBCMCP' then begin
            if TryBlobFailureFixture(Source, Operation, Response) then
                exit;
            if IsResultLimitFixture(Operation, Request) then begin
                // Issue 102: MCP evidence of the agent's HTTP 413 answer, recorded through the production classifier.
                RelayTransport.NoteRelayHttp(true, 413);
                Error('Simulated relay outcome');
            end;
            if not Request.GetBoolean('readOnly') then
                Error('The MCP fixture requires readOnly=true.');
            if (Operation = 'Query') and not Request.Contains('databaseInfo') then begin
                Request := Request.Clone().AsObject();
                Request.Add('databaseInfo', FixtureDatabaseInfo(Source, Request));
            end;
            case Operation of
                'TestConnection':
                    Response.ReadFrom('{"driverName":"Mock ODBC=value","dbmsName":"MockDB","dbmsVersion":"1.0"}');
                'GetSchema':
                    Response.ReadFrom('{"dbmsName":"MockDB","objects":[{"name":"https://public.invalid/demo","type":"TABLE","columns":[{"name":"id","type":"INTEGER","nullable":false}]}]}');
                'Query':
                    case Request.GetText('query') of
                        'SELECT LegacyText FROM XBlobEvidence':
                            Response := LegacyBlobEvidenceResult(Request);
                        'SELECT Note, Picture FROM XBlobEvidence':
                            Response := BlobEvidenceResult(Request);
                        'SELECT Id, Name FROM XPageEvidence WHERE Id > ? ORDER BY Id':
                            Response := PageEvidenceResult(Request, 'Id');
                        'SELECT [$systemId], Name FROM XPageEvidence WHERE [$systemId] > ? ORDER BY [$systemId]':
                            Response := PageEvidenceResult(Request, '$systemId');
                        'SELECT Id FROM XPageRepeat WHERE Id >= ? ORDER BY Id':
                            Response.ReadFrom('{"columns":["Id"],"rows":[{"Id":1},{"Id":2}],"truncated":true}');
                        'SELECT short FROM XStagedEvidence':
                            Response := StagedEvidenceResult();
                        'SELECT payload FROM XLargeBinaryEvidence':
                            Response := LargeBinaryEvidenceResult();
                        'SELECT note FROM XScanBudgetEvidence':
                            Response.ReadFrom('{"columns":["note"],"rows":[{"note":"' + PadStr('', 30000, 't') + '"}]}');
                        else
                            Response.ReadFrom('{"columns":["id","url","pair","secret"],"rows":[{"id":7,"url":"https://public.invalid/docs","pair":"key=value","secret":"prefix fake-relay-key suffix","note":"key=value https://example.org/a"},{"id":8},{"id":9}]}');
                    end;
                else
                    Error('The MCP fixture supports reads only.');
            end;
            if (Operation = 'TestConnection') or (Operation = 'Query') then
                if Request.GetText('query') <> 'SELECT id FROM XLegacyEvidence' then
                    Response.Add('databaseInfo', FixtureDatabaseInfo(Source, Request));
            if (Operation = 'Query') and not FixtureIsNav(FixtureDatabaseInfo(Source, Request)) then
                if Request.Contains('blobDecoding') then
                    if Request.GetObject('blobDecoding').GetText('mode') <> 'none' then
                        Response.Add('blobDecoding', 'disabled for non-NAV/BC database');
            exit;
        end;
        // Issue 129, MCP and playbook checks: each call is a session of its own, so the replies of a write cannot be set.
        // The alias of the fixture source chooses them: every batch holds three rows, and mcp-lost gets no answer back.
        if (Operation = 'Execute') and (Source."Database Alias" in ['mcp-write', 'mcp-lost']) then begin
            if Source."Database Alias" = 'mcp-lost' then
                Error('Simulated lost answer');
            Response.ReadFrom('{"affectedRows":3}');
            exit;
        end;
        if KeepRows and Request.GetText('query').StartsWith('MERGE INTO ') then begin
            MergeRows(Request.GetArray('parameters'), Response);
            exit;
        end;
        if RepliesByRequest.Count() > 0 then
            if FindReplyFor(Operation, Request.GetText('query'), Response) then
                exit;
        if UseRelayReply then begin
            Source."Blob Container Code" := 'XBLOB';
            RelayTransport.ProcessReply(Source, RelayReplyBody, Response);
            exit;
        end;
        if Replies.Count() > 0 then begin
            if Replies.Get(Calls).Contains('queryFileId') then begin
                Source."Blob Container Code" := 'XBLOB';
                RelayTransport.ProcessReply(Source, Replies.Get(Calls), Response);
            end else
                Response.ReadFrom(Replies.Get(Calls));
            exit;
        end;
        Response := Reply.Clone().AsObject();
    end;

    // Issue 62 MCP fixture: five rows, read in pages of rowCap rows after the key in the first parameter.
    local procedure PageEvidenceResult(Request: JsonObject; KeyColumn: Text) Result: JsonObject
    var
        Columns: JsonArray;
        Rows: JsonArray;
        Row: JsonObject;
        Token: JsonToken;
        Index: Integer;
        Start: Text;
        GuidKey: Text;
        Included: Boolean;
        Truncated: Boolean;
    begin
        Request.GetArray('parameters').Get(0, Token);
        Start := Token.AsValue().AsText();
        Columns.Add(KeyColumn);
        Columns.Add('Name');
        for Index := 1 to 5 do begin
            GuidKey := '0000000' + Format(Index) + '-0000-4000-8000-000000000062';
            if KeyColumn = 'Id' then
                Included := Format(Index) > Start
            else
                Included := GuidKey > Start;
            if Included then
                if Rows.Count() = Request.GetInteger('rowCap') then
                    Truncated := true
                else begin
                    Clear(Row);
                    if KeyColumn = 'Id' then
                        Row.Add(KeyColumn, Index)
                    else
                        Row.Add(KeyColumn, GuidKey);
                    Row.Add('Name', 'Vara ' + Format(Index) + ', þæö');
                    Rows.Add(Row);
                end;
        end;
        Result.Add('columns', Columns);
        Result.Add('rows', Rows);
        Result.Add('truncated', Truncated);
    end;

    local procedure IsResultLimitFixture(Operation: Text; Request: JsonObject): Boolean
    var
        Token: JsonToken;
    begin
        case Operation of
            'Query':
                exit(Request.GetText('query') = 'SELECT id FROM XLimitEvidence');
            'GetSchema':
                if Request.Get('objectFilter', Token) then
                    if Token.IsValue() then
                        exit(Token.AsValue().AsText() = 'XLimitEvidence');
        end;
        exit(false);
    end;

    local procedure TryBlobFailureFixture(Source: Record "ODBC Source ori"; Operation: Text; var Response: JsonObject): Boolean
    var
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Status: Integer;
        ServiceCode: Text;
        Diagnostic: Text;
        Success: Boolean;
    begin
        case Source.Description of
            'X85-401': begin
                    Status := 401;
                    ServiceCode := 'AuthenticationFailed';
                end;
            'X85-403': begin
                    Status := 403;
                    ServiceCode := 'AuthorizationPermissionMismatch';
                end;
            'X85-404': begin
                    Status := 404;
                    ServiceCode := 'BlobNotFound';
                end;
            'X85-CONNECTION': Status := -1;
            'X85-OTHER': begin
                    Status := 500;
                    ServiceCode := 'InternalError';
                end;
            else exit(false);
        end;
        if not (Operation in ['TestConnection', 'Query']) then
            exit(false);
        Stub.Setup('', false, true);
        Stub.SetStatuses(Status, ServiceCode, 200, '');
        BindSubscription(Stub);
        Source."Blob Container Code" := 'XBLOB';
        Success := TryProcessBlobFixture(Source, Response);
        Diagnostic := GetLastErrorText();
        UnbindSubscription(Stub);
        if not Success then
            Error(Diagnostic);
        exit(true);
    end;

    [TryFunction]
    local procedure TryProcessBlobFixture(Source: Record "ODBC Source ori"; var Response: JsonObject)
    begin
        RelayTransport.ProcessReply(Source, '{"queryFileId":"0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d"}', Response);
    end;

    local procedure FixtureDatabaseInfo(Source: Record "ODBC Source ori"; Request: JsonObject) Info: JsonObject
    begin
        if (Request.GetText('query') <> '') and Request.Contains('databaseInfo') then
            exit(Request.GetObject('databaseInfo'));
        case Source.Description of
            'XOTHER':
                Info.ReadFrom('{"databaseKind":"Other","navDatabase":false,"collation":"","codePage":0,"platformVersion":"","databaseRole":"Single","companies":[]}');
            'XNOFLAG':
                // Local SQL Agent 1.0.53 shape: databaseInfo without navDatabase.
                Info.ReadFrom('{"databaseKind":"BC","collation":"Icelandic_100_CS_AS","codePage":1252,"platformVersion":"29.0","databaseRole":"Tenant","companies":["CRONUS International Ltd."]}');
            'XNULLFLAG':
                Info.ReadFrom('{"databaseKind":"NAV","navDatabase":null,"collation":"Latin1_General_100_CS_AS","codePage":1252,"platformVersion":"80190","databaseRole":"Single","companies":["CRONUS International Ltd."]}');
            'XBADFLAG':
                Info.ReadFrom('{"databaseKind":"NAV","navDatabase":false,"collation":"Latin1_General_100_CS_AS","codePage":1252,"platformVersion":"80190","databaseRole":"Single","companies":["CRONUS International Ltd."]}');
            else
                Info.ReadFrom('{"databaseKind":"BC","navDatabase":true,"collation":"Icelandic_100_CS_AS","codePage":1252,"platformVersion":"29.0","databaseRole":"Tenant","companies":["CRONUS International Ltd."]}');
        end;
    end;

    local procedure FixtureIsNav(Info: JsonObject): Boolean
    var
        Kind: Text;
    begin
        Kind := Info.GetText('databaseKind');
        exit((Kind = 'NAV') or (Kind = 'BC'));
    end;

    local procedure DecodeFixture(Request: JsonObject): Boolean
    begin
        if Request.Contains('databaseInfo') then
            if not Request.GetObject('databaseInfo').GetBoolean('navDatabase') then
                exit(false);
        if Request.Contains('blobDecoding') then begin
            if not Request.GetObject('blobDecoding').Contains('mode') then
                exit(false);
            exit(Request.GetObject('blobDecoding').GetText('mode') <> 'none');
        end;
        exit(true);
    end;

    local procedure LegacyBlobEvidenceResult(Request: JsonObject) Result: JsonObject
    var
        Policy: JsonObject;
    begin
        Result.ReadFrom('{"columns":["LegacyText"],"rows":[{"LegacyText":"AkV9W3t+YeIUAA=="}]}');
        if not Request.Contains('blobDecoding') then
            exit;
        Policy := Request.GetObject('blobDecoding');
        if Policy.GetText('mode') = 'none' then
            exit;
        if Policy.GetInteger('codePage') <> 850 then
            Error('The legacy MCP fixture requires explicit code page 850.');
        Result.ReadFrom('{"columns":["LegacyText"],"rows":[{"LegacyText":{"kind":"text","encoding":"nav-compressed+codepage-850","text":"þðæö","bytes":4}}],"blobDecoding":"supported"}');
    end;

    // Agent decoding is mocked here; real byte decoding is covered by the C# suite and BC SQL verification.
    local procedure BlobEvidenceResult(Request: JsonObject) Result: JsonObject
    begin
        Result.ReadFrom('{"columns":["Note","Picture"],"rows":[{"Note":"G1hPREJDIG5vdGU6IEhhbGzDsyDDjXNsYW5kIQ==","Picture":"iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgaPj/HwAEggJ/59habAAAAABJRU5ErkJggg=="}]}');
        if DecodeFixture(Request) then
            Result.ReadFrom('{"columns":["Note","Picture"],"rows":[{"Note":{"kind":"text","encoding":"nav-compressed+binarywriter-utf8","text":"XODBC note: Halló Ísland!","bytes":28},"Picture":{"kind":"binary","encoding":"raw","base64":"iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgaPj/HwAEggJ/59habAAAAABJRU5ErkJggg==","contentType":"image/png","bytes":70}}],"blobDecoding":"supported"}');
    end;

    // Short cells keep the secret-redaction scan bounded while the whole result exceeds 1 KB.
    /// <summary>Issue 70 MCP fixture: one agent-decoded binary cell of 150003 bytes as 200004 base64 characters.</summary>
    local procedure LargeBinaryEvidenceResult() Result: JsonObject
    var
        Builder: TextBuilder;
        Index: Integer;
    begin
        for Index := 1 to 50001 do
            Builder.Append('AQID');
        Result.ReadFrom('{"columns":["payload"],"rows":[{"payload":{"kind":"binary","encoding":"nav-compressed","base64":"' + Builder.ToText() + '","contentType":"image/bmp","bytes":150003}}]}');
    end;

    local procedure StagedEvidenceResult() Result: JsonObject
    var
        Columns: JsonArray;
        Rows: JsonArray;
        Row: JsonObject;
        Index: Integer;
    begin
        Columns.Add('short');
        Row.Add('short', 'yyyyyyyyyy');
        for Index := 1 to 100 do
            Rows.Add(Row.Clone());
        Result.Add('columns', Columns);
        Result.Add('rows', Rows);
    end;

    /// <summary>Returns captured request and invocation count.</summary>
    /// <param name="Request">Last request.</param>
    /// <returns>Transport calls since Reset.</returns>
    procedure GetRequest(var Request: JsonObject): Integer
    begin
        Request := LastRequest;
        exit(Calls);
    end;

    /// <summary>Issue 150: every operation since Reset, so that a test can prove that nothing was read.</summary>
    /// <returns>The operations in the order of the calls.</returns>
    procedure GetOperations(): List of [Text]
    begin
        exit(Operations);
    end;

    /// <summary>
    /// Issue 150: what happens in another session while the next call waits for its answer. The time is played by moving
    /// Sent At back one day.
    /// </summary>
    /// <param name="NewDuringCall">late: the deadline passes. unknown: it passes and the batch is stored as Unknown. continued: another session resumes the run. deleted: it passes and a retention policy deletes the run.</param>
    /// <param name="RunId">The run that is sent.</param>
    procedure SetDuringCall(NewDuringCall: Text; RunId: Guid)
    begin
        DuringCall := NewDuringCall;
        DuringCallRunId := RunId;
    end;

    local procedure ActDuringCall()
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        Ledger: Codeunit "ODBC Write Ledger ori";
        RetentionDelete: Codeunit "ODBC Retention Delete ori";
        ActName: Text;
        OneDay: Duration;
    begin
        if DuringCall = '' then
            exit;
        ActName := DuringCall;
        DuringCall := '';
        OneDay := 24 * 60 * 60000;
        if ActName = 'continued' then
            Ledger.Claim(DuringCallRunId)
        else begin
            Batch.SetRange("Run ID", DuringCallRunId);
            Batch.SetRange(Status, Batch.Status::Sent);
            Batch.FindFirst();
            Batch."Sent At" := Batch."Sent At" - OneDay;
            Batch.Modify();
        end;
        case ActName of
            'unknown':
                Ledger.StoreAbandoned(DuringCallRunId);
            'deleted':
                begin
                    WriteRun.Get(DuringCallRunId);
                    if not RetentionDelete.DeleteRun(DuringCallRunId, WriteRun.SystemModifiedAt) then
                        Error('The run was not deleted.');
                end;
        end;
        Commit();
    end;

    /// <summary>Returns telemetry dimensions and invocation count.</summary>
    /// <param name="Result">Metadata-only dimensions.</param>
    /// <returns>Events since Reset.</returns>
    procedure GetTelemetry(var Result: Dictionary of [Text, Text]): Integer
    begin
        Result := LastDimensions;
        exit(Events);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"ODBC Client ori", 'OnCallCompleted', '', false, false)]
    local procedure ObserveCall(Dimensions: Dictionary of [Text, Text])
    begin
        LastDimensions := Dimensions;
        Events += 1;
        // Outside Send: the client calls the transport in a TryFunction, where the server refuses writes.
        ActDuringCall();
    end;

    var
        RelayTransport: Codeunit "ODBC Relay Transport ori";
        LastRequest: JsonObject;
        Reply: JsonObject;
        Replies: List of [Text];
        Requests: List of [Text];
        Operations: List of [Text];
        DuringCall: Text;
        DuringCallRunId: Guid;
        FailFromCall: Integer;
        KeptRows: Dictionary of [Integer, Text];
        KeepRows: Boolean;
        RepliesByRequest: Dictionary of [Text, Text];
        UseRelayReply: Boolean;
        RelayReplyBody: Text;
        LastOperation: Text;
        LastDimensions: Dictionary of [Text, Text];
        Calls: Integer;
        Events: Integer;
        FingerprintLoads: Integer;
        RaiseFailure: Boolean;
        SimulateRelay: Boolean;
        SimulatedRelaySent: Boolean;
        SimulatedRelayStatus: Integer;
}
