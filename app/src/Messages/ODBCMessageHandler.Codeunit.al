namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;
using System.Text;
using System.Utilities;

/// <summary>Validates agent requests before transport and returns only redacted, typed read results.</summary>
codeunit 73741291 "ODBC Message Handler ori"
{
    Access = Internal;

    /// <summary>Executes an ODBC read contract after Foundation licence validation.</summary>
    /// <param name="MessageType">One of the four registered read types.</param>
    /// <param name="Argument">Request and response envelope.</param>
    procedure Execute(MessageType: Enum "Message Type ori"; var Argument: Record "Message Argument ori")
    var
        Source: Record "ODBC Source ori";
        DatabaseInfo: Codeunit "ODBC Database Info ori";
        BlobFailure: Codeunit "ODBC Blob Failure ori";
        FailureStage: Codeunit "ODBC Failure Stage ori";
        EmitClient: Codeunit "ODBC Client ori";
        Request: JsonObject;
        Response: JsonObject;
        SourceText: Text;
        Token: JsonToken;
        StageRequested: Boolean;
        FailureReason: Text;
        FailureNextStep: Text;
    begin
        BlobFailure.Reset();
        FailureStage.EndDeferredTelemetry();
        FailureStage.Reset();
        Request := Argument.GetRequestJson();
        Argument.RedactRequestData();
        // Foundation checks parameter names after execution. Keep its temporary argument accurate;
        // SetRequestJson does not restore the persisted Message request that was just redacted.
        Argument.SetRequestJson(Request);
        // Issue 147: without this check Source.List hides the missing right behind a general read failure.
        if not Source.ReadPermission() then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PermissionDenied, '', NoPermissionErr, NoPermissionNextLbl);
            exit;
        end;
        if MessageType <> MessageType::"ODBC.Source.List" then begin
            if not Request.Get('source', Token) then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::MissingParameter, 'source', SourceRequiredLbl, SelectSourceLbl);
                exit;
            end;
            if not ReadString(Token, SourceText) then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameterFormat, 'source', SourceRequiredLbl, SelectSourceLbl);
                exit;
            end;
            if (SourceText = '') or (StrLen(SourceText) > MaxStrLen(Source.Code)) then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, 'source', SourceRequiredLbl, SelectSourceLbl);
                exit;
            end;
            if not Source.Get(SourceText) then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::RecordNotFound, 'source', SourceMissingLbl, SelectSourceLbl);
                exit;
            end;
            if Source.Blocked then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, 'source', SourceBlockedLbl, UnblockLbl);
                exit;
            end;
            // A write source holds the write login: no read type may use it.
            if Source.Purpose = Source.Purpose::Write then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, 'source', WriteSourceLbl, SelectReadSourceLbl);
                exit;
            end;
        end;
        if MessageType = MessageType::"ODBC.Query.Run" then begin
            // Resolve staged input on a copy; the redacted request kept for Foundation stays unchanged.
            Request := Request.Clone().AsObject();
            if not ResolveStagedInput(Source, Request, Argument) then
                exit;
        end;
        if not TryExecute(MessageType, Source, Request, Response, StageRequested) then begin
            // Untrusted transport diagnostics and request values never enter the message error or log.
            Secrets.ClearLoaded();
            ClearLastError();
            if (not FailureStage.HasStage()) and FailureStage.HeldClientSucceeded() then
                FailureStage.SetStage('bcProcessing');
            EmitClient.EmitDeferredCall();
            if IsResultLimitStatus(MessageType, FailureStage) then
                RefuseResultLimit(Argument, MessageType)
            else
                if BlobFailure.GetFailure(FailureReason, FailureNextStep) then
                    Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, '', FailureReason, FailureNextStep)
                else
                    Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, '', FailedLbl, CheckSetupLbl);
            Response := Argument.GetResponseJson();
            AddCallMetadata(MessageType, Response);
            Argument.SetResponseJson(Response);
            FailureStage.Reset();
            exit;
        end;
        // Issue 92: the secret texts loaded for the check are cleared as soon as the response is sanitized.
        Secrets.ClearLoaded();
        if Response.Contains('invalidParameter') then begin
            if Response.GetText('invalidParameter') in ['format', 'contentType', 'failOnTruncate'] then
                Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, Response.GetText('invalidParameter'), FormatInvalidLbl, FormatNextLbl)
            else
                RefuseInvalid(Argument, Response.GetText('invalidParameter'));
            exit;
        end;
        if Response.Contains(RefusalTok) then begin
            // Issue 61: format and failOnTruncate refusals are decided before ApplyOutput, so nothing is staged.
            Token := Response.GetObject(RefusalTok).AsToken();
            Refuse(Argument, Enum::"Bifrost Error Code ori".FromInteger(Token.AsObject().GetInteger('code')), Token.AsObject().GetText('parameter'), Token.AsObject().GetText('message'), Token.AsObject().GetText('nextStep'));
            AddPagedRefusalMetadata(MessageType, Argument);
            exit;
        end;
        if Response.Contains(ScanBudgetMarkerTok) then begin
            // Refused before ApplyOutput: nothing is staged, logged as data or written. No value, secret or length is named.
            RefuseScanBudget(Argument, Source, Response.GetBoolean(ScanBudgetMarkerTok));
            AddPagedRefusalMetadata(MessageType, Argument);
            exit;
        end;
        if MessageType = MessageType::"ODBC.Source.Test" then
            CacheIdentity(Source, Response);
        if Response.Contains('databaseInfo') then begin
            Source.Get(Source.Code);
            DatabaseInfo.Store(Source, Response.GetObject('databaseInfo'));
            Response.Replace('databaseInfo', DatabaseInfo.Export(Source));
        end;
        if MessageType = MessageType::"ODBC.Query.Run" then
            if not ApplyOutput(Source, StageRequested, Response, Argument) then begin
                AddPagedRefusalMetadata(MessageType, Argument);
                exit;
            end;
        AddCallMetadata(MessageType, Response);
        Argument.SetResponseJson(Response);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    // Issue 62 ruling answer 5: a paged refusal after a page was read still says which reply path and clean-up the pages had.
    local procedure AddPagedRefusalMetadata(MessageType: Enum "Message Type ori"; var Argument: Record "Message Argument ori")
    var
        Response: JsonObject;
    begin
        if not PageKey.IsPaged() then
            exit;
        Response := Argument.GetResponseJson();
        AddCallMetadata(MessageType, Response);
        Argument.SetResponseJson(Response);
    end;

    // Issue 102: the Local SQL Agent answers 413 when the result is larger than it accepts in one reply. It refuses before it
    // chooses inline or Blob, so no Blob failure is recorded and the size limit applies to both transports.
    local procedure IsResultLimitStatus(MessageType: Enum "Message Type ori"; FailureStage: Codeunit "ODBC Failure Stage ori"): Boolean
    begin
        if not (MessageType in [MessageType::"ODBC.Query.Run", MessageType::"ODBC.Schema.Get"]) then
            exit(false);
        exit((FailureStage.Stage() = 'relayStatus') and (FailureStage.HttpStatus() = 413));
    end;

    // Issue 102 change 5: when the old work budget for a secret stored as SecretText before issue 92 refuses the result, the text names
    // that cause and the card where the secret must be saved again. Fixed texts only; no secret, length or value is named.
    local procedure RefuseScanBudget(var Argument: Record "Message Argument ori"; Source: Record "ODBC Source ori"; ByLegacyWork: Boolean)
    var
        LegacyRelay: Boolean;
        LegacyBlob: Boolean;
        LegacySource: Boolean;
        Cards: Text;
    begin
        if ByLegacyWork then
            Secrets.LegacyCards(Source, LegacyRelay, LegacyBlob, LegacySource);
        // Fixed order: relay key, Blob credential, connection string. Fixed fragments only.
        if LegacyRelay then
            Cards := LegacyRelayCardLbl;
        if LegacyBlob then
            Cards := AppendCard(Cards, LegacyBlobCardLbl);
        if LegacySource then
            Cards := AppendCard(Cards, LegacySourceCardLbl);
        if Cards = '' then
            Refuse(Argument, Enum::"Bifrost Error Code ori"::LimitExceeded, 'sql', ScanBudgetErr, ScanBudgetNextLbl)
        else
            Refuse(Argument, Enum::"Bifrost Error Code ori"::LimitExceeded, 'sql', LegacyBudgetErr, StrSubstNo(LegacyNextLbl, Cards));
    end;

    local procedure AppendCard(Cards: Text; Card: Text): Text
    begin
        if Cards = '' then
            exit(Card);
        exit(Cards + ', ' + Card);
    end;

    // Fixed texts only: no SQL, filter, data, file id or address is echoed.
    local procedure RefuseResultLimit(var Argument: Record "Message Argument ori"; MessageType: Enum "Message Type ori")
    begin
        if MessageType = MessageType::"ODBC.Schema.Get" then
            Refuse(Argument, Enum::"Bifrost Error Code ori"::LimitExceeded, 'objectFilter', ResultLimitErr, SchemaLimitNextLbl)
        else
            Refuse(Argument, Enum::"Bifrost Error Code ori"::LimitExceeded, 'maxRows', ResultLimitErr, QueryLimitNextLbl);
    end;

    // Add after ApplyOutput, which replaces the response for staged query results.
    // Read the same fixed states as telemetry; never copy transport payload fields.
    local procedure AddCallMetadata(MessageType: Enum "Message Type ori"; var Response: JsonObject)
    var
        CallMetadata: Codeunit "ODBC Call Metadata ori";
        FailureStage: Codeunit "ODBC Failure Stage ori";
        ResponseTransport: Text;
        BlobCleanup: Text;
    begin
        if not (MessageType in [MessageType::"ODBC.Query.Run", MessageType::"ODBC.Schema.Get"]) then
            exit;
        ResponseTransport := CallMetadata.ResponseTransport();
        BlobCleanup := CallMetadata.BlobCleanup();
        // Issue 62: a paged read makes one agent call per page. A failed clean-up ends the read, so it is always the current state.
        if PagesUsedBlob then
            ResponseTransport := 'blob';
        if PagesCleanedBlob and (BlobCleanup = 'none') then
            BlobCleanup := 'deleted';
        Response.Add('responseTransport', ResponseTransport);
        Response.Add('blobCleanup', BlobCleanup);
        if not FailureStage.HasStage() then
            exit;
        Response.Add('failureStage', FailureStage.Stage());
        if (FailureStage.Stage() = 'relayStatus') and (FailureStage.HttpStatus() <> 0) then
            Response.Add('failureHttpStatus', FailureStage.HttpStatus());
    end;

    [InherentPermissions(PermissionObjectType::TableData, Database::"ODBC Source ori", 'M', InherentPermissionsScope::Both)]
    local procedure CacheIdentity(var Source: Record "ODBC Source ori"; Response: JsonObject)
    begin
        Source."Driver Name" := CopyStr(Response.GetText('driverName'), 1, MaxStrLen(Source."Driver Name"));
        Source."DBMS Name" := CopyStr(Response.GetText('dbmsName'), 1, MaxStrLen(Source."DBMS Name"));
        Source.Modify();
    end;

    /// <summary>Returns the result inline, or stores it as one Blob Staging row when staging was requested or the inline limit is exceeded.</summary>
    /// <returns>False when the result exceeds the staging cap and an error was returned.</returns>
    local procedure ApplyOutput(Source: Record "ODBC Source ori"; StageRequested: Boolean; var Response: JsonObject; var Argument: Record "Message Argument ori"): Boolean
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        Content: JsonObject;
        Staged: JsonObject;
        OutStr: OutStream;
        InStr: InStream;
        ContentText: Text;
        FileName: Text;
        ByteSize: BigInteger;
        LimitBytes: BigInteger;
        MaxBytes: BigInteger;
        StagingId: Guid;
    begin
        if QueryFormat in [RawFormatTok, CsvFormatTok] then
            exit(ApplyDocumentOutput(Source, Response, Argument));
        Content.Add('columns', Response.GetArray('columns'));
        Content.Add('rows', Response.GetArray('rows'));
        Content.WriteTo(ContentText);
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(ContentText);
        ByteSize := TempBlob.Length();
        LimitBytes := InlineLimitBytes(Source);
        if (not StageRequested) and (ByteSize <= LimitBytes) then begin
            Response.Add('staged', false);
            exit(true);
        end;
        MaxBytes := MaxStagedBytes();
        if ByteSize > MaxBytes then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::LimitExceeded, 'maxRows', StrSubstNo(TooLargeErr, ByteSize, MaxBytes), TooLargeNextStepLbl);
            exit(false);
        end;
        FileName := Source.Code + '-' + Format(CurrentDateTime(), 0, '<Year4><Month,2><Day,2><Hours24,2><Minutes,2><Seconds,2>') + '.json';
        TempBlob.CreateInStream(InStr);
        StagingId := BlobStaging.Create(InStr, FileName, StagedContentTypeTok, StagingSourceTok);
        Staged.Add('status', 'Success');
        Staged.Add('staged', true);
        Staged.Add('stagingId', Format(StagingId, 0, 4).ToLower());
        Staged.Add('rowCount', Response.GetInteger('rowCount'));
        Staged.Add('columns', Response.GetArray('columns'));
        Staged.Add('contentType', StagedContentTypeTok);
        Staged.Add('byteSize', ByteSize);
        Staged.Add('truncated', Response.GetBoolean('truncated'));
        if Response.Contains('databaseInfo') then
            Staged.Add('databaseInfo', Response.GetObject('databaseInfo'));
        if Response.Contains('blobDecoding') then
            Staged.Add('blobDecoding', Response.GetText('blobDecoding'));
        Response := Staged;
        exit(true);
    end;

    /// <summary>Issue 61: stores the raw or CSV document built by TryExecute as UTF-8 bytes, nothing added, in one Blob Staging row.</summary>
    /// <returns>False when the document exceeds the staging cap and an error was returned.</returns>
    local procedure ApplyDocumentOutput(Source: Record "ODBC Source ori"; var Response: JsonObject; var Argument: Record "Message Argument ori"): Boolean
    var
        BlobStaging: Codeunit "Blob Staging ori";
        Staged: JsonObject;
        OutStr: OutStream;
        InStr: InStream;
        FileName: Text;
        MimeType: Text;
        Extension: Text;
        ByteSize: BigInteger;
        MaxBytes: BigInteger;
        StagingId: Guid;
    begin
        // A paged read has already written its file page by page.
        if not PageKey.IsPaged() then begin
            Clear(DocumentBlob);
            DocumentBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
            OutStr.WriteText(DocumentText);
        end;
        ByteSize := DocumentBlob.Length();
        MaxBytes := MaxStagedBytes();
        if ByteSize > MaxBytes then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::LimitExceeded, 'format', StrSubstNo(TooLargeErr, ByteSize, MaxBytes), TooLargeNextStepLbl);
            exit(false);
        end;
        if QueryFormat = CsvFormatTok then
            Extension := CsvFormatTok
        else
            Extension := RawContentType;
        case Extension of
            'xml':
                MimeType := XmlMimeTok;
            CsvFormatTok:
                MimeType := CsvMimeTok;
            else
                MimeType := StagedContentTypeTok;
        end;
        FileName := Source.Code + '-' + Format(CurrentDateTime(), 0, '<Year4><Month,2><Day,2><Hours24,2><Minutes,2><Seconds,2>') + '.' + Extension;
        DocumentBlob.CreateInStream(InStr);
        StagingId := BlobStaging.Create(InStr, FileName, CopyStr(MimeType, 1, 100), StagingSourceTok);
        Staged.Add('status', 'Success');
        Staged.Add('staged', true);
        Staged.Add('stagingId', Format(StagingId, 0, 4).ToLower());
        Staged.Add('format', QueryFormat);
        Staged.Add('rowCount', Response.GetInteger('rowCount'));
        if QueryFormat = CsvFormatTok then
            Staged.Add('columns', Response.GetArray('columns'));
        Staged.Add('contentType', MimeType);
        Staged.Add('byteSize', ByteSize);
        Staged.Add('truncated', Response.GetBoolean('truncated'));
        if PageKey.IsPaged() then
            AddPagedFields(Response, Staged);
        if Response.Contains('databaseInfo') then
            Staged.Add('databaseInfo', Response.GetObject('databaseInfo'));
        if Response.Contains('blobDecoding') then
            Staged.Add('blobDecoding', Response.GetText('blobDecoding'));
        Response := Staged;
        exit(true);
    end;

    local procedure AddPagedFields(Response: JsonObject; var Staged: JsonObject)
    var
        Token: JsonToken;
    begin
        Staged.Add('pages', Response.GetInteger('pages'));
        if Response.Get('lastKey', Token) then
            Staged.Add('lastKey', Token);
        Staged.Add('keyOrderVerified', Response.GetBoolean('keyOrderVerified'));
    end;

    /// <summary>Inline limit in bytes from the source; unset or out-of-range values fall back to the 1 MB default or the 15 MB maximum.</summary>
    local procedure InlineLimitBytes(Source: Record "ODBC Source ori"): BigInteger
    var
        LimitKB: Integer;
    begin
        LimitKB := Source."Inline Result Limit (KB)";
        if LimitKB < 1 then
            LimitKB := 1024;
        if LimitKB > 15360 then
            LimitKB := 15360;
        exit(LimitKB * 1024);
    end;

    /// <summary>Largest staged result: the Foundation Blob Staging cap for MCP blobs, 25 MB.</summary>
    local procedure MaxStagedBytes() MaxBytes: BigInteger
    begin
        MaxBytes := 26214400;
        OnGetMaxStagedBytes(MaxBytes);
    end;

    /// <summary>Test seam: lets the test app lower the staging cap without building a 25 MB result.</summary>
    /// <param name="MaxBytes">The staging cap in bytes.</param>
    [InternalEvent(false)]
    local procedure OnGetMaxStagedBytes(var MaxBytes: BigInteger)
    begin
    end;

    /// <summary>
    /// Replaces staged input with its content before transport. sqlStagingId becomes sql; a parameter
    /// {"stagingId":...,"as":"binary|text"} becomes {"binary":"base64"} or a text value. Every row is
    /// checked with Exists, and every check that does not need the content runs, before the rows are taken
    /// (used up). Only the size limit and the read-only check of staged SQL refuse after that. Nothing reaches the agent on refusal.
    /// </summary>
    /// <returns>False when an error response was returned.</returns>
    local procedure ResolveStagedInput(Source: Record "ODBC Source ori"; var Request: JsonObject; var Argument: Record "Message Argument ori"): Boolean
    var
        BlobStaging: Codeunit "Blob Staging ori";
        Base64: Codeunit "Base64 Convert";
        TempBlob: Codeunit "Temp Blob";
        StagedIds: List of [Guid];
        Positions: List of [Integer];
        Modes: List of [Text];
        Parameters: JsonArray;
        Resolved: JsonArray;
        BlobDecoding: JsonObject;
        Binary: JsonObject;
        Probe: JsonObject;
        Token: JsonToken;
        InStr: InStream;
        StagingId: Guid;
        Content: Text;
        Mode: Text;
        ParameterName: Text;
        InvalidParameter: Text;
        SQL: Text;
        TotalBytes: BigInteger;
        Index: Integer;
        MaxRows: Integer;
        StageRequested: Boolean;
    begin
        if Request.Get('sqlStagingId', Token) then begin
            if Request.Contains('sql') then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, 'sqlStagingId', StagedInputInvalidLbl, StagedInputNextLbl);
                exit(false);
            end;
            if not ReadGuid(Token, StagingId) then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameterFormat, 'sqlStagingId', StagedInputInvalidLbl, StagedInputNextLbl);
                exit(false);
            end;
            StagedIds.Add(StagingId);
            Positions.Add(-1);
            Modes.Add('text');
        end;
        if Request.Get('parameters', Token) then
            if Token.IsArray() then begin
                Parameters := Token.AsArray();
                for Index := 0 to Parameters.Count() - 1 do begin
                    Parameters.Get(Index, Token);
                    if Token.IsObject() then begin
                        if not ReadStagedParameter(Token.AsObject(), StagingId, Mode) or StagedIds.Contains(StagingId) then begin
                            Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, 'parameters', StagedInputInvalidLbl, StagedInputNextLbl);
                            exit(false);
                        end;
                        StagedIds.Add(StagingId);
                        Positions.Add(Index);
                        Modes.Add(Mode);
                    end;
                end;
            end;
        if StagedIds.Count() = 0 then
            exit(true);
        // Foreign, unknown and used ids read the same: not found. Nothing is used up yet.
        for Index := 1 to StagedIds.Count() do
            if not BlobStaging.Exists(StagedIds.Get(Index)) then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::RecordNotFound, StagedParameterName(Positions.Get(Index)), StagingNotFoundLbl, StagingNotFoundNextLbl);
                exit(false);
            end;
        // Every check that does not need the staged content runs before any row is used up.
        Resolved := Parameters.Clone().AsArray();
        for Index := 1 to StagedIds.Count() do
            if Positions.Get(Index) >= 0 then
                Resolved.Set(Positions.Get(Index), '');
        Probe := Request.Clone().AsObject();
        if Probe.Contains('parameters') then
            Probe.Replace('parameters', Resolved);
        if Probe.Contains('sqlStagingId') then
            Probe.Add('sql', '');
        InvalidParameter := ParseQueryRequest(Source, Probe, not Request.Contains('sqlStagingId'), SQL, Resolved, MaxRows, BlobDecoding, StageRequested);
        if InvalidParameter <> '' then begin
            RefuseInvalid(Argument, InvalidParameter);
            exit(false);
        end;
        // Issue 62: the key value changes from page to page, so it may not come from Blob Staging.
        if PageKey.IsPaged() and Positions.Contains(PageKey.ParameterPosition() - 1) then begin
            RefuseInvalid(Argument, PageKeyTok);
            exit(false);
        end;
        // Use up every row in the caller's transaction. A row taken by a concurrent call refuses the request.
        Resolved := Parameters.Clone().AsArray();
        for Index := 1 to StagedIds.Count() do begin
            ParameterName := StagedParameterName(Positions.Get(Index));
            Clear(TempBlob);
            if not BlobStaging.Take(StagedIds.Get(Index), TempBlob) then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::RecordNotFound, ParameterName, StagingNotFoundLbl, StagingNotFoundNextLbl);
                exit(false);
            end;
            TotalBytes += TempBlob.Length();
            if TotalBytes > MaxStagedInputBytes() then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::LimitExceeded, ParameterName, StrSubstNo(StagedInputTooLargeErr, TotalBytes, MaxStagedInputBytes()), StagedInputTooLargeNextLbl);
                exit(false);
            end;
            if Modes.Get(Index) = 'binary' then begin
                TempBlob.CreateInStream(InStr);
                Clear(Binary);
                Binary.Add('binary', Base64.ToBase64(InStr));
                Resolved.Set(Positions.Get(Index), Binary);
            end else begin
                TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
                Content := '';
                InStr.Read(Content);
                if Positions.Get(Index) < 0 then
                    Request.Add('sql', Content)
                else
                    Resolved.Set(Positions.Get(Index), Content);
            end;
        end;
        Request.Remove('sqlStagingId');
        if Request.Contains('parameters') then
            Request.Replace('parameters', Resolved);
        // Only staged SQL can still fail here; its read-only check needs the content.
        InvalidParameter := ParseQueryRequest(Source, Request, true, SQL, Resolved, MaxRows, BlobDecoding, StageRequested);
        if InvalidParameter <> '' then begin
            if InvalidParameter = 'sql' then
                InvalidParameter := 'sqlStagingId';
            RefuseInvalid(Argument, InvalidParameter);
            exit(false);
        end;
        exit(true);
    end;

    local procedure StagedParameterName(Position: Integer): Text
    begin
        if Position < 0 then
            exit('sqlStagingId');
        exit('parameters');
    end;

    /// <summary>Reads {"stagingId":"guid"} with an optional "as" of binary (default) or text, and nothing else.</summary>
    local procedure ReadStagedParameter(Item: JsonObject; var StagingId: Guid; var Mode: Text): Boolean
    var
        Token: JsonToken;
        PropertyName: Text;
    begin
        foreach PropertyName in Item.Keys() do
            if not (PropertyName in ['stagingId', 'as']) then
                exit(false);
        if not Item.Get('stagingId', Token) then
            exit(false);
        if not ReadGuid(Token, StagingId) then
            exit(false);
        Mode := 'binary';
        if Item.Get('as', Token) then
            if not ReadString(Token, Mode) then
                exit(false);
        exit(Mode in ['binary', 'text']);
    end;

    /// <summary>True for the resolved binary form {"binary":"base64"}; callers never send it directly.</summary>
    local procedure IsBinaryParameter(Token: JsonToken): Boolean
    var
        Value: JsonToken;
        Text: Text;
    begin
        if not Token.IsObject() then
            exit(false);
        if Token.AsObject().Keys().Count() <> 1 then
            exit(false);
        if not Token.AsObject().Get('binary', Value) then
            exit(false);
        exit(ReadString(Value, Text));
    end;

    local procedure ReadGuid(Token: JsonToken; var Value: Guid): Boolean
    var
        GuidText: Text;
    begin
        if not ReadString(Token, GuidText) then
            exit(false);
        if StrLen(GuidText) <> 36 then
            exit(false);
        if not Evaluate(Value, GuidText) then
            exit(false);
        exit(not IsNullGuid(Value));
    end;

    /// <summary>Largest total staged input per call, 4 MB (4194304 bytes): base64 still fits the 8 MiB agent request bound.</summary>
    local procedure MaxStagedInputBytes() MaxBytes: BigInteger
    begin
        MaxBytes := 4194304;
        OnGetMaxStagedInputBytes(MaxBytes);
    end;

    /// <summary>Test seam: lets the test app lower the staged input limit.</summary>
    /// <param name="MaxBytes">The staged input limit in bytes.</param>
    [InternalEvent(false)]
    local procedure OnGetMaxStagedInputBytes(var MaxBytes: BigInteger)
    begin
    end;

    /// <summary>Validates the ODBC.Query.Run request without calling the agent.</summary>
    /// <returns>The name of the first invalid parameter, or empty when the request is valid.</returns>
    local procedure ParseQueryRequest(Source: Record "ODBC Source ori"; Request: JsonObject; CheckSql: Boolean; var SQL: Text; var Parameters: JsonArray; var MaxRows: Integer; var BlobDecoding: JsonObject; var StageRequested: Boolean): Text
    var
        Client: Codeunit "ODBC Client ori";
        Statement: Codeunit "ODBC Read Statement ori";
        Token: JsonToken;
        MaxRowsText: Text;
        OutputMode: Text;
    begin
        if not Request.Get('sql', Token) then
            exit('sql');
        if not ReadString(Token, SQL) then
            exit('sql');
        if Request.Get('parameters', Token) then begin
            if not Token.IsArray() then
                exit('parameters');
            Parameters := Token.AsArray();
        end;
        foreach Token in Parameters do
            if not (Token.IsValue() or IsBinaryParameter(Token)) then
                exit('parameters');
        if Request.Get('output', Token) then begin
            if not ReadString(Token, OutputMode) then
                exit('output');
            case OutputMode of
                'inline':
                    StageRequested := false;
                'staged':
                    StageRequested := true;
                else
                    exit('output');
            end;
        end;
        if CheckSql and not Statement.IsReadOnly(SQL, Parameters.Count()) then
            exit('sql');
        MaxRows := Source."Row Cap";
        if Request.Get('maxRows', Token) then begin
            if not Token.IsValue() then
                exit('maxRows');
            Token.WriteTo(MaxRowsText);
            if not Evaluate(MaxRows, MaxRowsText, 9) then
                MaxRows := 0;
            if (MaxRows < 1) or (MaxRows > Source."Row Cap") then
                exit('maxRows');
        end;
        if Request.Get('blobDecoding', Token) then begin
            if not Token.IsObject() then
                exit('blobDecoding');
            BlobDecoding := Token.AsObject();
            if not Client.IsValidBlobDecoding(BlobDecoding) then
                exit('blobDecoding');
        end;
        if not PageKey.Read(Request, Parameters, StageRequested) then
            exit(PageKeyTok);
        if PageKey.IsPaged() and CheckSql and not Statement.HasTopLevelOrderBy() then
            exit(PageKeyTok);
        exit(ParseFormat(Request, StageRequested));
    end;

    /// <summary>Issue 61: reads format (json, raw, csv), contentType (raw only: json, xml, csv) and failOnTruncate. raw and csv need output staged.</summary>
    /// <returns>The invalid parameter name, or empty.</returns>
    local procedure ParseFormat(Request: JsonObject; StageRequested: Boolean): Text
    var
        Token: JsonToken;
        Serialized: Text;
    begin
        QueryFormat := JsonFormatTok;
        RawContentType := '';
        FailOnTruncate := false;
        if Request.Get('format', Token) then begin
            if not ReadString(Token, QueryFormat) then
                exit('format');
            if not (QueryFormat in [JsonFormatTok, RawFormatTok, CsvFormatTok]) then
                exit('format');
        end;
        if Request.Get('contentType', Token) then begin
            if QueryFormat <> RawFormatTok then
                exit('contentType');
            if not ReadString(Token, RawContentType) then
                exit('contentType');
            if not (RawContentType in ['json', 'xml', 'csv']) then
                exit('contentType');
        end else
            if QueryFormat = RawFormatTok then
                exit('contentType');
        if (QueryFormat <> JsonFormatTok) and not StageRequested then
            exit('format');
        if Request.Get('failOnTruncate', Token) then begin
            if not Token.IsValue() then
                exit('failOnTruncate');
            Token.WriteTo(Serialized);
            if not (Serialized in ['true', 'false']) then
                exit('failOnTruncate');
            FailOnTruncate := Serialized = 'true';
        end;
        exit('');
    end;

    /// <summary>Issue 61 ruling 1: LimitExceeded when failOnTruncate is true and rows were omitted locally or by the agent. Names maxRows or Row Cap and the effective cap.</summary>
    /// <returns>True when the call is refused.</returns>
    local procedure RefuseTruncated(Request: JsonObject; Reader: Codeunit "ODBC Reader ori"; MaxRows: Integer; var Response: JsonObject): Boolean
    var
        Message: Text;
        Parameter: Text;
    begin
        if not (FailOnTruncate and Reader.IsTruncated()) then
            exit(false);
        if Reader.IsLocallyTruncated() then
            Message := StrSubstNo(RowsOmittedErr, MaxRows);
        if Reader.IsAgentTruncated() then begin
            if Message <> '' then
                Message += ' ';
            Message += StrSubstNo(AgentTruncatedErr, MaxRows);
        end;
        if Request.Contains('maxRows') then
            Parameter := 'maxRows'
        else
            Parameter := 'Row Cap';
        AddRefusal(Response, Enum::"Bifrost Error Code ori"::LimitExceeded, Parameter, Message, TruncatedNextLbl);
        exit(true);
    end;

    local procedure AddRefusal(var Response: JsonObject; ErrorCode: Enum "Bifrost Error Code ori"; Parameter: Text; Message: Text; NextStep: Text)
    var
        Refusal: JsonObject;
    begin
        Refusal.Add('code', ErrorCode.AsInteger());
        Refusal.Add('parameter', Parameter);
        Refusal.Add('message', Message);
        Refusal.Add('nextStep', NextStep);
        Response.Add(RefusalTok, Refusal);
    end;

    /// <summary>Issue 61 scope 2 and ruling 3: joins the text cells of the single column in result order. The concatenation must survive secret redaction unchanged.</summary>
    /// <returns>False when a refusal was added to the response.</returns>
    local procedure BuildRawDocument(Source: Record "ODBC Source ori"; Columns: List of [Text]; RawRows: JsonArray; var Response: JsonObject): Boolean
    var
        Builder: TextBuilder;
        RowToken: JsonToken;
        Cell: JsonToken;
        Column: Text;
        Piece: Text;
        IsNull: Boolean;
    begin
        if Columns.Count() <> 1 then begin
            AddRefusal(Response, Enum::"Bifrost Error Code ori"::InvalidParameter, 'format', RawColumnsErr, RawColumnsNextLbl);
            exit(false);
        end;
        Columns.Get(1, Column);
        foreach RowToken in RawRows do begin
            IsNull := not RowToken.AsObject().Get(Column, Cell);
            if not IsNull then
                if Cell.IsValue() then
                    IsNull := Cell.AsValue().IsNull();
            if IsNull then begin
                AddRefusal(Response, Enum::"Bifrost Error Code ori"::PreconditionFailed, 'sql', RawNullErr, RawCellNextLbl);
                exit(false);
            end;
            if not ReadString(Cell, Piece) then begin
                AddRefusal(Response, Enum::"Bifrost Error Code ori"::PreconditionFailed, 'sql', RawNotTextErr, RawCellNextLbl);
                exit(false);
            end;
            Builder.Append(Piece);
        end;
        DocumentText := Builder.ToText();
        if SafeText(Source, DocumentText) <> DocumentText then begin
            DocumentText := '';
            AddRefusal(Response, Enum::"Bifrost Error Code ori"::PreconditionFailed, 'sql', RawRedactedErr, RawRedactedNextLbl);
            exit(false);
        end;
        exit(true);
    end;

    /// <summary>Issue 61 scope 4 and ruling 2: RFC 4180 CSV of the redacted rows, header from columns, CRLF after every record. JSON scalars as sent; objects and arrays refused.</summary>
    /// <returns>False when a refusal was added to the response.</returns>
    local procedure BuildCsvDocument(Columns: JsonArray; Rows: JsonArray; IncludeHeader: Boolean; var Response: JsonObject): Boolean
    var
        Builder: TextBuilder;
        RowToken: JsonToken;
        ColumnToken: JsonToken;
        Cell: JsonToken;
        Field: Text;
        CrLf: Text[2];
        First: Boolean;
    begin
        CrLf[1] := 13;
        CrLf[2] := 10;
        First := true;
        if IncludeHeader then begin
            foreach ColumnToken in Columns do begin
                if not First then
                    Builder.Append(',');
                Builder.Append(CsvQuote(ColumnToken.AsValue().AsText()));
                First := false;
            end;
            Builder.Append(CrLf);
        end;
        foreach RowToken in Rows do begin
            First := true;
            foreach ColumnToken in Columns do begin
                if not First then
                    Builder.Append(',');
                First := false;
                if RowToken.AsObject().Get(ColumnToken.AsValue().AsText(), Cell) then begin
                    if not CsvField(Cell, Field) then begin
                        AddRefusal(Response, Enum::"Bifrost Error Code ori"::PreconditionFailed, ColumnToken.AsValue().AsText(), StrSubstNo(CsvCellErr, ColumnToken.AsValue().AsText()), CsvCellNextLbl);
                        exit(false);
                    end;
                    Builder.Append(Field);
                end;
            end;
            Builder.Append(CrLf);
        end;
        DocumentText := Builder.ToText();
        exit(true);
    end;

    local procedure CsvField(Cell: JsonToken; var Field: Text): Boolean
    var
        Serialized: Text;
    begin
        Field := '';
        if not Cell.IsValue() then
            exit(false);
        if Cell.AsValue().IsNull() then
            exit(true);
        if ReadString(Cell, Field) then begin
            Field := CsvQuote(Field);
            exit(true);
        end;
        Cell.WriteTo(Serialized);
        case Serialized of
            'true', 'false':
                Field := Serialized;
            else
                Field := Format(Cell.AsValue().AsDecimal(), 0, 9);
        end;
        exit(true);
    end;

    local procedure CsvQuote(Value: Text): Text
    var
        Quote: Text[1];
        Special: Text[4];
    begin
        Quote := '"';
        Special := ',"  ';
        Special[3] := 13;
        Special[4] := 10;
        if DelChr(Value, '=', Special) = Value then
            exit(Value);
        exit(Quote + Value.Replace(Quote, Quote + Quote) + Quote);
    end;

    // Issue 137: one exit for every answer and refusal, so a held ODBC-0001 is always sent once and the hold never outlives the call.
    // An error leaves before this line; the failure branch in Execute closes the hold for it.
    [TryFunction]
    local procedure TryExecute(MessageType: Enum "Message Type ori"; Source: Record "ODBC Source ori"; Request: JsonObject; var Response: JsonObject; var StageRequested: Boolean)
    var
        Client: Codeunit "ODBC Client ori";
    begin
        BuildResponse(MessageType, Source, Request, Response, StageRequested);
        Client.EmitDeferredCall();
    end;

    local procedure BuildResponse(MessageType: Enum "Message Type ori"; Source: Record "ODBC Source ori"; Request: JsonObject; var Response: JsonObject; var StageRequested: Boolean)
    var
        Client: Codeunit "ODBC Client ori";
        DatabaseInfo: Codeunit "ODBC Database Info ori";
        FailureStage: Codeunit "ODBC Failure Stage ori";
        Reader: Codeunit "ODBC Reader ori";
        Items: JsonArray;
        Parameters: JsonArray;
        Columns: JsonArray;
        Item: JsonObject;
        Token: JsonToken;
        CleanToken: JsonToken;
        SQL: Text;
        ObjectFilter: Text;
        Driver: Text;
        Dbms: Text;
        Version: Text;
        Column: Text;
        InvalidParameter: Text;
        BlobDecoding: JsonObject;
        DecodingStatus: Text;
        MaxRows: Integer;
        StartedAt: DateTime;
        RawRows: JsonArray;
        RowToken: JsonToken;
    begin
        // Fingerprints are loaded once per response (per source for Source.List), never once per string.
        Clear(Secrets);
        Response.Add('status', 'Success');
        case MessageType of
            MessageType::"ODBC.Source.List":
                begin
                    Source.SetLoadFields(Code, Description, "Driver Name", "DBMS Name", "Read Only", Blocked, SystemId, "Relay Connection Code", "Blob Container Code", "Database Kind", Collation, "Code Page", "Platform Version", "Database Role", "Detected At");
                    Source.ReadIsolation := IsolationLevel::ReadCommitted;
                    Source.SetRange(Purpose, Source.Purpose::Read);
                    if Source.FindSet() then
                        repeat
                            Clear(Item);
                            Item.Add('code', SafeText(Source, Source.Code));
                            Item.Add('description', SafeText(Source, Source.Description));
                            Item.Add('driverName', SafeText(Source, Source."Driver Name"));
                            Item.Add('dbmsName', SafeText(Source, Source."DBMS Name"));
                            Item.Add('readOnly', Source."Read Only");
                            Item.Add('blocked', Source.Blocked);
                            Sanitize(Source, DatabaseInfo.Export(Source).AsToken(), CleanToken);
                            Item.Add('databaseInfo', CleanToken);
                            Items.Add(Item);
                        until Source.Next() = 0;
                    Response.Add('sources', Items);
                end;
            MessageType::"ODBC.Source.Test":
                begin
                    StartedAt := CurrentDateTime();
                    Client.TestConnection(Source.Code, Driver, Dbms, Version);
                    Response.Add('driverName', SafeText(Source, Driver));
                    Response.Add('dbmsName', SafeText(Source, Dbms));
                    Response.Add('dbmsVersion', SafeText(Source, Version));
                    Response.Add('roundTripMs', CurrentDateTime() - StartedAt);
                    if Client.GetDatabaseInfo().Keys().Count() > 0 then begin
                        Sanitize(Source, Client.GetDatabaseInfo().AsToken(), CleanToken);
                        Response.Add('databaseInfo', CleanToken);
                    end;
                end;
            MessageType::"ODBC.Schema.Get":
                begin
                    if Request.Get('objectFilter', Token) then
                        if not ReadString(Token, ObjectFilter) then begin
                            Response.Add('invalidParameter', 'objectFilter');
                            exit;
                        end;
                    FailureStage.BeginDeferredTelemetry();
                    Client.GetSchema(Source.Code, ObjectFilter, Items, Dbms);
                    Sanitize(Source, Items.AsToken(), CleanToken);
                    Response.Add('objects', CleanToken);
                    Response.Add('dbmsName', SafeText(Source, Dbms));
                end;
            MessageType::"ODBC.Query.Run":
                begin
                    InvalidParameter := ParseQueryRequest(Source, Request, true, SQL, Parameters, MaxRows, BlobDecoding, StageRequested);
                    if InvalidParameter <> '' then begin
                        Response.Add('invalidParameter', InvalidParameter);
                        exit;
                    end;
                    if PageKey.IsPaged() then begin
                        RunPagedQuery(Source, SQL, Parameters, MaxRows, BlobDecoding, Response);
                        exit;
                    end;
                    FailureStage.BeginDeferredTelemetry();
                    Client.Query(Source.Code, SQL, Parameters, MaxRows, BlobDecoding, Reader, DecodingStatus);
                    if RefuseTruncated(Request, Reader, MaxRows, Response) then
                        exit;
                    while Reader.Read() do
                        RawRows.Add(Reader.GetRowJson());
                    // Issue 70: check the scan-work budget before any redaction work.
                    Secrets.EnsureFingerprints(Source);
                    if QueryOverLimit(Reader.GetColumns(), RawRows, Client.GetDatabaseInfo()) then begin
                        Response.Add(ScanBudgetMarkerTok, ScanWorkExceeded);
                        exit;
                    end;
                    if Client.GetDatabaseInfo().Keys().Count() > 0 then begin
                        Sanitize(Source, Client.GetDatabaseInfo().AsToken(), CleanToken);
                        Response.Add('databaseInfo', CleanToken);
                    end;
                    if DecodingStatus <> '' then
                        Response.Add('blobDecoding', DecodingStatus);
                    foreach Column in Reader.GetColumns() do
                        Columns.Add(SafeText(Source, Column));
                    if QueryFormat = RawFormatTok then begin
                        // Raw rows are never returned; the redaction check runs once on the concatenation.
                        if not BuildRawDocument(Source, Reader.GetColumns(), RawRows, Response) then
                            exit;
                    end else
                        foreach RowToken in RawRows do begin
                            SanitizeRow(Source, RowToken, CleanToken);
                            Items.Add(CleanToken);
                        end;
                    if QueryFormat = CsvFormatTok then
                        if not BuildCsvDocument(Columns, Items, true, Response) then
                            exit;
                    if QueryFormat = RawFormatTok then
                        Response.Add('rowCount', RawRows.Count())
                    else
                        Response.Add('rowCount', Items.Count());
                    Response.Add('columns', Columns);
                    Response.Add('rows', Items);
                    Response.Add('truncated', Reader.IsTruncated());
                end;
        end;
        if Response.Contains('databaseInfo') then
            DatabaseInfo.Validate(Response.GetObject('databaseInfo'));
    end;

    /// <summary>Issue 62: reads every page by key and writes one CSV file, header once. A refusal on any page leaves nothing to stage.</summary>
    /// <remarks>Each page is one agent call with its own ODBC-0001 event, secret check and size check.</remarks>
    local procedure RunPagedQuery(Source: Record "ODBC Source ori"; SQL: Text; RequestParameters: JsonArray; MaxRows: Integer; BlobDecoding: JsonObject; var Response: JsonObject)
    var
        Client: Codeunit "ODBC Client ori";
        Columns: JsonArray;
        Parameters: JsonArray;
        KeyToken: JsonToken;
        CleanToken: JsonToken;
        OutStr: OutStream;
        RowCount: Integer;
        PageCount: Integer;
        More: Boolean;
        Accepted: Boolean;
    begin
        Clear(DocumentBlob);
        DocumentBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        Parameters := RequestParameters.Clone().AsArray();
        repeat
            PageCount += 1;
            CurrentPage := PageCount;
            Accepted := ReadPage(Source, SQL, Parameters, MaxRows, BlobDecoding, OutStr, Columns, RowCount, More, Response);
            Client.EmitDeferredCall();
            if not Accepted then
                exit;
            if More then
                PageKey.BindNext(Parameters);
        until not More;
        CurrentPage := 0;
        Response.Add('rowCount', RowCount);
        Response.Add('columns', Columns);
        Response.Add('truncated', false);
        Response.Add('pages', PageCount);
        if PageKey.GetLastKey(KeyToken) then begin
            Sanitize(Source, KeyToken, CleanToken);
            Response.Add('lastKey', CleanToken);
        end;
        Response.Add('keyOrderVerified', PageKey.IsOrderVerified());
    end;

    /// <summary>Reads and checks one page, then adds its redacted rows to the file.</summary>
    /// <returns>False when a refusal was added to the response.</returns>
    local procedure ReadPage(Source: Record "ODBC Source ori"; SQL: Text; Parameters: JsonArray; MaxRows: Integer; BlobDecoding: JsonObject; var OutStr: OutStream; var Columns: JsonArray; var RowCount: Integer; var More: Boolean; var Response: JsonObject): Boolean
    var
        Client: Codeunit "ODBC Client ori";
        CallMetadata: Codeunit "ODBC Call Metadata ori";
        DatabaseInfo: Codeunit "ODBC Database Info ori";
        FailureStage: Codeunit "ODBC Failure Stage ori";
        Reader: Codeunit "ODBC Reader ori";
        RawRows: JsonArray;
        Items: JsonArray;
        RowToken: JsonToken;
        CleanToken: JsonToken;
        Column: Text;
        DecodingStatus: Text;
        Reason: Text;
        NextStep: Text;
    begin
        FailureStage.BeginDeferredTelemetry();
        Client.Query(Source.Code, SQL, Parameters, MaxRows, BlobDecoding, Reader, DecodingStatus);
        PagesUsedBlob := PagesUsedBlob or (CallMetadata.ResponseTransport() = 'blob');
        PagesCleanedBlob := PagesCleanedBlob or (CallMetadata.BlobCleanup() = 'deleted');
        More := Reader.IsTruncated();
        while Reader.Read() do
            RawRows.Add(Reader.GetRowJson());
        Secrets.EnsureFingerprints(Source);
        if QueryOverLimit(Reader.GetColumns(), RawRows, Client.GetDatabaseInfo()) then begin
            Response.Add(ScanBudgetMarkerTok, ScanWorkExceeded);
            exit(false);
        end;
        // The next page is bound from the key as the source sent it, so the keys are checked before redaction.
        if not PageKey.CheckPage(Reader.GetColumns(), RawRows, More, Reason, NextStep) then begin
            AddRefusal(Response, Enum::"Bifrost Error Code ori"::PreconditionFailed, PageKeyTok, Reason, NextStep);
            exit(false);
        end;
        if Client.GetDatabaseInfo().Keys().Count() > 0 then begin
            Sanitize(Source, Client.GetDatabaseInfo().AsToken(), CleanToken);
            DatabaseInfo.Validate(CleanToken.AsObject());
            SetValue(Response, 'databaseInfo', CleanToken);
        end;
        if DecodingStatus <> '' then begin
            Response.Remove('blobDecoding');
            Response.Add('blobDecoding', DecodingStatus);
        end;
        if CurrentPage = 1 then
            foreach Column in Reader.GetColumns() do
                Columns.Add(SafeText(Source, Column));
        foreach RowToken in RawRows do begin
            SanitizeRow(Source, RowToken, CleanToken);
            Items.Add(CleanToken);
        end;
        if not BuildCsvDocument(Columns, Items, CurrentPage = 1, Response) then
            exit(false);
        OutStr.WriteText(DocumentText);
        DocumentText := '';
        RowCount += Items.Count();
        if DocumentBlob.Length() > MaxStagedBytes() then begin
            AddRefusal(Response, Enum::"Bifrost Error Code ori"::LimitExceeded, 'format', StrSubstNo(PagedTooLargeErr, MaxStagedBytes()), PagedTooLargeNextLbl);
            exit(false);
        end;
        exit(true);
    end;

    local procedure SetValue(var Target: JsonObject; Name: Text; Value: JsonToken)
    begin
        Target.Remove(Name);
        Target.Add(Name, Value);
    end;

    local procedure RefuseInvalid(var Argument: Record "Message Argument ori"; Parameter: Text)
    begin
        if Parameter = PageKeyTok then
            Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, Parameter, PageKeyInvalidLbl, PageKeyNextLbl)
        else
            Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, Parameter, InvalidRequestLbl, ReadContractLbl);
    end;

    local procedure Refuse(var Argument: Record "Message Argument ori"; ErrorCode: Enum "Bifrost Error Code ori"; Parameter: Text; Message: Text; NextStep: Text)
    begin
        // Issue 62: CurrentPage is set only while a paged read is running.
        if CurrentPage > 0 then
            Message += ' ' + StrSubstNo(PageLbl, CurrentPage);
        Argument.RespondWithError(ErrorCode, Message, Parameter, '', '', NextStep);
    end;

    local procedure ReadString(Token: JsonToken; var Value: Text): Boolean
    var
        Serialized: Text;
    begin
        if not Token.IsValue() then
            exit(false);
        Token.WriteTo(Serialized);
        if CopyStr(Serialized, 1, 1) <> '"' then
            exit(false);
        Value := Token.AsValue().AsText();
        exit(true);
    end;

    local procedure SafeText(Source: Record "ODBC Source ori"; Value: Text): Text
    begin
        Secrets.EnsureFingerprints(Source);
        exit(Secrets.RedactLoaded(Value));
    end;

    /// <summary>Scan-work budget of one ODBC.Query.Run response, in characters x distinct secret lengths (issue 70, Architect ruling 7705820187 option A).</summary>
    /// <remarks>
    /// Unit: characters x distinct secret lengths, the work ODBC Secret Mgt ori.ScanWork counts for every string that gets the embedded scan.
    /// Measured candidate M = 7f82f35bde8e8d0a3d0172da06483317eb26b585, tenant IS29-12 (Brokkr, worker-2, 15.12.2026, PR 74 comment 7728146943):
    /// worst-case rate 3263 windows/s, ceiling floor(3263 x 30) = 97897. Budget kept at 62760, below the ceiling (Architect ruling 7728192207 points 1 and 2;
    /// first set from worker-36's own-tenant rate 2092 windows/s on w129-46, floor(2092 x 30) = 62760).
    /// Bounded timing (AC12, PR 74 comment 7728533994): a synthetic staged ODBC.Query.Run response at scan work 62756 (budget minus one four-unit step with
    /// four distinct secret lengths, ruling 7728192207 point 3) finished staging in 18.225 s from handler entry on IS29-12, within the 60-second limit.
    /// Raising the budget needs a new measurement.
    /// </remarks>
    /// <returns>The budget.</returns>
    local procedure MaxRedactionScanWork(): BigInteger
    begin
        exit(62760);
    end;

    /// <summary>Most characters one ODBC.Query.Run response may hold for the secret check (issue 92): column names, property names, cells, decoded text and database information, counted once each.</summary>
    /// <remarks>The direct text search of issue 92 is linear in the result size. The limit is at least 20 million characters (issue 92 change 5); the measurement is in the PR. Secrets an earlier version stored as SecretText still count against MaxRedactionScanWork.</remarks>
    /// <returns>The limit in characters.</returns>
    local procedure MaxRedactionCharacters(): BigInteger
    begin
        exit(20000000);
    end;

    local procedure QueryOverLimit(ColumnNames: List of [Text]; RawRows: JsonArray; DatabaseInfo: JsonObject): Boolean
    begin
        ScannedCharacters := 0;
        ScanWorkExceeded := false;
        if QueryScanWork(ColumnNames, RawRows, DatabaseInfo) > MaxRedactionScanWork() then begin
            ScanWorkExceeded := true;
            exit(true);
        end;
        exit(ScannedCharacters > MaxRedactionCharacters());
    end;

    local procedure CountWork(Value: Text): BigInteger
    begin
        ScannedCharacters += StrLen(Value);
        exit(Secrets.ScanWork(Value));
    end;

    local procedure QueryScanWork(ColumnNames: List of [Text]; RawRows: JsonArray; DatabaseInfo: JsonObject) Work: BigInteger
    var
        ColumnName: Text;
        RowToken: JsonToken;
        Cell: JsonToken;
        PropertyName: Text;
    begin
        // The agent's database information (keys and values) is sanitized into the same response, so it counts before any redaction.
        Work := TokenWork(DatabaseInfo.AsToken());
        foreach ColumnName in ColumnNames do
            Work += CountWork(ColumnName);
        foreach RowToken in RawRows do begin
            if (Work > MaxRedactionScanWork()) or (ScannedCharacters > MaxRedactionCharacters()) then
                exit;
            if RowToken.IsObject() then
                foreach PropertyName in RowToken.AsObject().Keys() do begin
                    RowToken.AsObject().Get(PropertyName, Cell);
                    Work += CountWork(PropertyName);
                    if IsDecodedBinaryCell(Cell) then
                        Work += BinaryCellWork(Cell)
                    else
                        Work += TokenWork(Cell);
                end
            else
                Work += TokenWork(RowToken);
        end;
    end;

    local procedure TokenWork(Token: JsonToken) Work: BigInteger
    var
        Child: JsonToken;
        PropertyName: Text;
        TextValue: Text;
    begin
        if Token.IsObject() then begin
            foreach PropertyName in Token.AsObject().Keys() do begin
                Token.AsObject().Get(PropertyName, Child);
                Work += CountWork(PropertyName) + TokenWork(Child);
            end;
            exit;
        end;
        if Token.IsArray() then begin
            foreach Child in Token.AsArray() do
                Work += TokenWork(Child);
            exit;
        end;
        if ReadString(Token, TextValue) then
            Work := CountWork(TextValue);
    end;

    local procedure BinaryCellWork(Cell: JsonToken) Work: BigInteger
    var
        Child: JsonToken;
        PropertyName: Text;
    begin
        // Only the base64 value skips the embedded scan; property names and the other strings keep it.
        foreach PropertyName in Cell.AsObject().Keys() do begin
            Work += CountWork(PropertyName);
            if PropertyName <> 'base64' then begin
                Cell.AsObject().Get(PropertyName, Child);
                Work += TokenWork(Child);
            end;
        end;
    end;

    /// <summary>True only for the exact agent-decoded binary cell shape of Architect ruling 7725524442 point 1.</summary>
    /// <remarks>kind exactly binary, non-empty string encoding, string base64, non-negative integer bytes and an optional string contentType; any other key, or a missing, null or mistyped field, is not a match.</remarks>
    local procedure IsDecodedBinaryCell(Cell: JsonToken): Boolean
    var
        CellObject: JsonObject;
        Child: JsonToken;
        PropertyName: Text;
        TextValue: Text;
        Serialized: Text;
    begin
        if not Cell.IsObject() then
            exit(false);
        CellObject := Cell.AsObject();
        foreach PropertyName in CellObject.Keys() do
            if not (PropertyName in ['kind', 'encoding', 'base64', 'bytes', 'contentType']) then
                exit(false);
        if not CellObject.Get('kind', Child) then
            exit(false);
        if not ReadString(Child, TextValue) then
            exit(false);
        if TextValue <> 'binary' then
            exit(false);
        if not CellObject.Get('encoding', Child) then
            exit(false);
        if not ReadString(Child, TextValue) then
            exit(false);
        if TextValue = '' then
            exit(false);
        if not CellObject.Get('base64', Child) then
            exit(false);
        if not ReadString(Child, TextValue) then
            exit(false);
        if not CellObject.Get('bytes', Child) then
            exit(false);
        if not Child.IsValue() then
            exit(false);
        Child.WriteTo(Serialized);
        if (Serialized = '') or (DelChr(Serialized, '=', '0123456789') <> '') then
            exit(false);
        if CellObject.Get('contentType', Child) then
            if not ReadString(Child, TextValue) then
                exit(false);
        exit(true);
    end;

    local procedure SanitizeRow(Source: Record "ODBC Source ori"; Row: JsonToken; var Output: JsonToken)
    var
        ResultObject: JsonObject;
        Cell: JsonToken;
        CleanCell: JsonToken;
        PropertyName: Text;
    begin
        if not Row.IsObject() then begin
            Sanitize(Source, Row, Output);
            exit;
        end;
        foreach PropertyName in Row.AsObject().Keys() do begin
            Row.AsObject().Get(PropertyName, Cell);
            if IsDecodedBinaryCell(Cell) then
                SanitizeBinaryCell(Source, Cell, CleanCell)
            else
                Sanitize(Source, Cell, CleanCell);
            ResultObject.Add(SafeText(Source, PropertyName), CleanCell);
        end;
        Output := ResultObject.AsToken();
    end;

    local procedure SanitizeBinaryCell(Source: Record "ODBC Source ori"; Cell: JsonToken; var Output: JsonToken)
    var
        ResultObject: JsonObject;
        Value: JsonValue;
        Child: JsonToken;
        CleanChild: JsonToken;
        PropertyName: Text;
    begin
        foreach PropertyName in Cell.AsObject().Keys() do begin
            Cell.AsObject().Get(PropertyName, Child);
            if PropertyName = 'base64' then begin
                // Whole-value check only: a [redacted] inside base64 would break byte-exact decoding.
                Value.SetValue(Secrets.RedactWholeLoaded(Child.AsValue().AsText()));
                CleanChild := Value.AsToken();
            end else
                Sanitize(Source, Child, CleanChild);
            ResultObject.Add(SafeText(Source, PropertyName), CleanChild);
        end;
        Output := ResultObject.AsToken();
    end;

    local procedure Sanitize(Source: Record "ODBC Source ori"; Input: JsonToken; var Output: JsonToken)
    var
        ResultObject: JsonObject;
        ResultArray: JsonArray;
        Value: JsonValue;
        Child: JsonToken;
        CleanChild: JsonToken;
        PropertyName: Text;
        TextValue: Text;
    begin
        if Input.IsObject() then begin
            foreach PropertyName in Input.AsObject().Keys() do begin
                Input.AsObject().Get(PropertyName, Child);
                Sanitize(Source, Child, CleanChild);
                ResultObject.Add(SafeText(Source, PropertyName), CleanChild);
            end;
            Output := ResultObject.AsToken();
        end else
            if Input.IsArray() then begin
                foreach Child in Input.AsArray() do begin
                    Sanitize(Source, Child, CleanChild);
                    ResultArray.Add(CleanChild);
                end;
                Output := ResultArray.AsToken();
            end else begin
                Output := Input;
                if ReadString(Input, TextValue) then begin
                    Value.SetValue(SafeText(Source, TextValue));
                    Output := Value.AsToken();
                end;
            end;
    end;

    var
        Secrets: Codeunit "ODBC Secret Mgt ori";
        PageKey: Codeunit "ODBC Page Key ori";
        DocumentBlob: Codeunit "Temp Blob";
        CurrentPage: Integer;
        PagesUsedBlob: Boolean;
        PagesCleanedBlob: Boolean;
        DocumentText: Text;
        QueryFormat: Text;
        RawContentType: Text;
        FailOnTruncate: Boolean;
        ScanBudgetMarkerTok: Label 'scanBudgetExceeded', Locked = true;
        RefusalTok: Label 'formatRefusal', Locked = true;
        PageKeyTok: Label 'pageKey', Locked = true;
        PageLbl: Label 'The read stopped at page %1 and nothing was staged.', Comment = '%1 = page number; is-IS=Lesturinn stöðvaðist á síðu %1 og ekkert var vistað.';
        PageKeyInvalidLbl: Label 'pageKey is invalid. It needs output staged, format csv, a SELECT that ends with ORDER BY, and only the fields column (a result column) and parameter (the position, counted from 1, of a text or whole-number value in parameters that is not staged).', Comment = 'is-IS=pageKey er ógilt. Það þarf output staged, format csv, SELECT-setningu sem endar á ORDER BY og aðeins reitina column (dálkur í niðurstöðu) og parameter (staða, talin frá 1, texta- eða heiltölugildis í parameters sem er ekki vistað inntak).';
        PageKeyNextLbl: Label 'Send for example "sql":"SELECT Id, Name FROM Items WHERE Id > ? ORDER BY Id","parameters":[0],"pageKey":{"column":"Id","parameter":1},"output":"staged","format":"csv", then retry.', Comment = 'is-IS=Sendu til dæmis "sql":"SELECT Id, Name FROM Items WHERE Id > ? ORDER BY Id","parameters":[0],"pageKey":{"column":"Id","parameter":1},"output":"staged","format":"csv", og reyndu aftur.';
        PagedTooLargeErr: Label 'The file passed the Blob Staging limit of %1 bytes before every page was read.', Comment = '%1 = limit in bytes; is-IS=Skráin fór yfir %1 bæta hámark Blob Staging áður en allar síður voru lesnar.';
        PagedTooLargeNextLbl: Label 'Select fewer columns, or split the read into several calls with an upper limit on the key, then retry. Use Origo Data Migration for whole tables.', Comment = 'is-IS=Veldu færri dálka eða skiptu lestrinum í nokkur köll með efri mörkum á lykilinn og reyndu aftur. Notaðu Origo Data Migration fyrir heilar töflur.';
        JsonFormatTok: Label 'json', Locked = true;
        RawFormatTok: Label 'raw', Locked = true;
        CsvFormatTok: Label 'csv', Locked = true;
        XmlMimeTok: Label 'application/xml', Locked = true;
        CsvMimeTok: Label 'text/csv', Locked = true;
        FormatInvalidLbl: Label 'The output format is invalid. format is json (default), raw or csv, and raw and csv need output staged. contentType (json, xml or csv) is required with raw and refused otherwise. failOnTruncate is true or false.', Comment = 'is-IS=Úttakssniðið er ógilt. format er json (sjálfgefið), raw eða csv, og raw og csv þurfa output staged. contentType (json, xml eða csv) er skylda með raw og hafnað annars. failOnTruncate er true eða false.';
        FormatNextLbl: Label 'Send "output":"staged" with format raw or csv, and contentType json, xml or csv only with raw, then retry.', Comment = 'is-IS=Sendu "output":"staged" með format raw eða csv, og contentType json, xml eða csv aðeins með raw, og reyndu aftur.';
        RowsOmittedErr: Label 'Rows beyond the cap of %1 were omitted.', Comment = '%1 = effective row cap; is-IS=Línum umfram hámarkið %1 var sleppt.';
        AgentTruncatedErr: Label 'The agent reported a truncated result (requested cap %1).', Comment = '%1 = effective row cap; is-IS=Miðlarinn tilkynnti stytta niðurstöðu (umbeðið hámark %1).';
        TruncatedNextLbl: Label 'Filter the SELECT, lower the volume or raise the source Row Cap, then retry.', Comment = 'is-IS=Síaðu SELECT-setninguna, minnkaðu magnið eða hækkaðu línuhámark uppsprettunnar og reyndu aftur.';
        RawColumnsErr: Label 'format raw needs a result with exactly one column.', Comment = 'is-IS=format raw þarf niðurstöðu með nákvæmlega einum dálki.';
        RawColumnsNextLbl: Label 'Select exactly one text column, for example SELECT ... FOR JSON PATH, FOR XML PATH or STRING_AGG, or use format csv, then retry.', Comment = 'is-IS=Veldu nákvæmlega einn textadálk, til dæmis SELECT ... FOR JSON PATH, FOR XML PATH eða STRING_AGG, eða notaðu format csv, og reyndu aftur.';
        RawNullErr: Label 'format raw: a piece of the result is NULL.', Comment = 'is-IS=format raw: hluti niðurstöðunnar er NULL.';
        RawNotTextErr: Label 'format raw: a piece of the result is not text.', Comment = 'is-IS=format raw: hluti niðurstöðunnar er ekki texti.';
        RawCellNextLbl: Label 'Return the document as text only, for example with ISNULL or CAST to text in the SELECT, or send blobDecoding {"mode":"none"}, then retry.', Comment = 'is-IS=Skilaðu skjalinu eingöngu sem texta, til dæmis með ISNULL eða CAST í texta í SELECT-setningunni, eða sendu blobDecoding {"mode":"none"}, og reyndu aftur.';
        RawRedactedErr: Label 'format raw: the result contains a stored connection secret, so it cannot be staged byte for byte.', Comment = 'is-IS=format raw: niðurstaðan inniheldur vistað tengileyndarmál og er því ekki hægt að vista hana bæti fyrir bæti.';
        RawRedactedNextLbl: Label 'Leave the secret out of the SELECT, or use format json or csv, which redact it, then retry.', Comment = 'is-IS=Slepptu leyndarmálinu í SELECT-setningunni, eða notaðu format json eða csv sem fjarlægja það, og reyndu aftur.';
        CsvCellErr: Label 'format csv: column %1 holds an object or array, not a single value.', Comment = '%1 = column name; is-IS=format csv: dálkur %1 inniheldur hlut eða fylki, ekki stakt gildi.';
        CsvCellNextLbl: Label 'CAST or CONVERT the column to text in the SELECT, or send blobDecoding {"mode":"none"} to receive base64 text, then retry.', Comment = 'is-IS=Breyttu dálkinum í texta með CAST eða CONVERT í SELECT-setningunni, eða sendu blobDecoding {"mode":"none"} til að fá base64-texta, og reyndu aftur.';
        ScannedCharacters: BigInteger;
        ScanWorkExceeded: Boolean;
        LegacyBudgetErr: Label 'The query result has too much text to check for a secret that an earlier version stored as SecretText within the time limit.', Comment = 'is-IS=Niðurstaða fyrirspurnarinnar inniheldur of mikinn texta til að hægt sé að leita að leyndarmáli sem eldri útgáfa vistaði sem SecretText innan tímamarka.';
        LegacyNextLbl: Label 'Save the secret again on each of these cards, then retry: %1.', Comment = 'is-IS=Vistaðu leyndarmálið aftur á hverju þessara spjalda og reyndu aftur: %1.';
        LegacyRelayCardLbl: Label 'ODBC Relay Connection (relay key)', Comment = 'is-IS=ODBC Relay Connection (gengislykill)';
        LegacyBlobCardLbl: Label 'ODBC Blob Container (Blob credential)', Comment = 'is-IS=ODBC Blob Container (Blob-auðkenni)';
        LegacySourceCardLbl: Label 'ODBC Source (connection string)', Comment = 'is-IS=ODBC Source (tengistrengur)';
        ScanBudgetErr: Label 'The query result has too much text to check for stored secrets within the time limit.', Comment = 'is-IS=Niðurstaða fyrirspurnarinnar inniheldur of mikinn texta til að hægt sé að leita að vistuðum leyndarmálum innan tímamarka.';
        ScanBudgetNextLbl: Label 'Narrow the columns or lower maxRows, or use blobDecoding for binary columns, then retry.', Comment = 'is-IS=Fækkaðu dálkum eða lækkaðu maxRows, eða notaðu blobDecoding fyrir tvíundardálka, og reyndu aftur.';
        SourceRequiredLbl: Label 'Send a configured ODBC source code of at most 20 characters.', Comment = 'is-IS=Sendu kóða skilgreindrar ODBC-uppsprettu, að hámarki 20 stafi.';
        NoPermissionErr: Label 'You do not have permission to use ODBC sources.', Comment = 'is-IS=Þú hefur ekki heimild til að nota ODBC-uppsprettur.';
        NoPermissionNextLbl: Label 'Ask an administrator to assign the permission set BIFROST ODBCRead ori.', Comment = 'is-IS=Biddu kerfisstjóra um að úthluta heimildasafninu BIFROST ODBCRead ori.';
        SelectSourceLbl: Label 'Use ODBC.Source.List and select an existing source code.', Comment = 'is-IS=Notaðu ODBC.Source.List og veldu kóða fyrirliggjandi uppsprettu.';
        SourceMissingLbl: Label 'The ODBC source does not exist.', Comment = 'is-IS=ODBC-uppsprettan er ekki til.';
        SourceBlockedLbl: Label 'The ODBC source is blocked.', Comment = 'is-IS=ODBC-uppsprettan er læst.';
        WriteSourceLbl: Label 'The ODBC source is a write source and cannot be read.', Comment = 'is-IS=ODBC-uppsprettan er skrifuppspretta og ekki er hægt að lesa úr henni.';
        SelectReadSourceLbl: Label 'Use ODBC.Source.List and select a read source.', Comment = 'is-IS=Notaðu ODBC.Source.List og veldu lesuppsprettu.';
        UnblockLbl: Label 'Ask an administrator to unblock the source before retrying.', Comment = 'is-IS=Biddu stjórnanda um að aflæsa uppsprettunni áður en reynt er aftur.';
        FailedLbl: Label 'The ODBC read could not be completed.', Comment = 'is-IS=Ekki tókst að ljúka ODBC-lestri.';
        ResultLimitErr: Label 'The result is larger than the Local SQL Agent accepts in one reply.', Comment = 'is-IS=Niðurstaðan er stærri en Local SQL Agent tekur við í einu svari.';
        QueryLimitNextLbl: Label 'Lower maxRows, select fewer or shorter columns, or split the read into pages, then retry.', Comment = 'is-IS=Lækkaðu maxRows, veldu færri eða styttri dálka eða skiptu lestrinum í síður og reyndu aftur.';
        SchemaLimitNextLbl: Label 'Narrow objectFilter so that fewer tables and views are returned, then retry.', Comment = 'is-IS=Þrengdu objectFilter svo að færri töflur og yfirlit séu sótt og reyndu aftur.';
        CheckSetupLbl: Label 'Check the source setup and agent availability, then retry.', Comment = 'is-IS=Athugaðu uppsetningu uppsprettu og aðgengi miðlara og reyndu aftur.';
        InvalidRequestLbl: Label 'The ODBC read request is invalid.', Comment = 'is-IS=ODBC-lesbeiðnin er ógild.';
        StagedInputInvalidLbl: Label 'Staged input is invalid. Send sqlStagingId instead of sql, or a parameter {"stagingId":"<id>"} with an optional "as" of binary or text. Each stagingId may be used once per call.', Comment = 'is-IS=Vistað inntak er ógilt. Sendu sqlStagingId í stað sql, eða stika {"stagingId":"<id>"} með valfrjálsu "as" sem er binary eða text. Hvert stagingId má aðeins nota einu sinni í hverju kalli.';
        StagedInputNextLbl: Label 'Read the parameters chapter of ODBC.Query.Run and send the staged input in the documented form.', Comment = 'is-IS=Lestu stikakafla ODBC.Query.Run og sendu vistaða inntakið á skjalfestu formi.';
        StagingNotFoundLbl: Label 'The staged content does not exist, is already used or belongs to another user.', Comment = 'is-IS=Vistaða efnið er ekki til, hefur þegar verið notað eða tilheyrir öðrum notanda.';
        StagingNotFoundNextLbl: Label 'Upload the content again with Storage.Upload.Begin, Storage.Upload.Append and Storage.Upload.CommitToStaging, then retry with the new stagingId.', Comment = 'is-IS=Hladdu efninu upp aftur með Storage.Upload.Begin, Storage.Upload.Append og Storage.Upload.CommitToStaging og reyndu aftur með nýja stagingId.';
        StagedInputTooLargeErr: Label 'The staged input is %1 bytes, which exceeds the ODBC staged input limit of %2 bytes.', Comment = '%1 = staged input size in bytes, %2 = limit in bytes, is-IS=Vistaða inntakið er %1 bæti, sem er yfir %2 bæta hámarki fyrir vistað ODBC-inntak.';
        StagedInputTooLargeNextLbl: Label 'Send smaller staged content, for example a shorter value or SQL text, then retry.', Comment = 'is-IS=Sendu minna vistað efni, til dæmis styttra gildi eða SQL-texta, og reyndu aftur.';
        StagedContentTypeTok: Label 'application/json', Locked = true;
        StagingSourceTok: Label 'ODBC', Locked = true;
        TooLargeErr: Label 'The query result is %1 bytes, which exceeds the Blob Staging limit of %2 bytes.', Comment = '%1 = result size in bytes, %2 = limit in bytes, is-IS=Niðurstaða fyrirspurnarinnar er %1 bæti, sem er yfir %2 bæta hámarki Blob Staging.';
        TooLargeNextStepLbl: Label 'Lower maxRows or filter the SELECT with a WHERE clause or fewer columns, then retry.', Comment = 'is-IS=Lækkaðu maxRows eða síaðu SELECT-setninguna með WHERE-skilyrði eða færri dálkum og reyndu aftur.';
        ReadContractLbl: Label 'Read the message contract. Send one SELECT, matching positional parameters and a positive maxRows no greater than the source Row Cap. Comments and statement delimiters are refused.', Comment = 'is-IS=Lestu samning skilaboðanna. Sendu eina SELECT-setningu, samsvarandi stika í röð og jákvætt maxRows sem er ekki hærra en línuhámark uppsprettu. Athugasemdum og setningaskilum er hafnað.';
}
