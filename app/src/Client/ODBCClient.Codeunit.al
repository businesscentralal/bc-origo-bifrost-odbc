namespace Origo.Bifrost.ODBC;

/// <summary>Public, parameterized ODBC API. All operations use the source transport and emit one metadata-only event.</summary>
codeunit 73741280 "ODBC Client ori"
{
    Access = Public;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>Runs SQL with positional parameters and replaces the reader with the capped result.</summary>
    /// <param name="SourceCode">Configured source.</param>
    /// <param name="SQL">SQL with positional ? placeholders; never concatenated with parameter values.</param>
    /// <param name="Parameters">Parameter values in placeholder order.</param>
    /// <param name="Reader">Forward-only result reader, cleared on failure.</param>
    procedure Query(SourceCode: Code[20]; SQL: Text; Parameters: JsonArray; var Reader: Codeunit "ODBC Reader ori")
    var
        Response: JsonObject;
    begin
        Clear(Reader);
        Call(SourceCode, 'Query', SQL, Parameters, Response, Reader, 0);
    end;

    /// <summary>Runs a read-only query with a per-call cap no greater than the source cap.</summary>
    /// <param name="SourceCode">Configured source.</param>
    /// <param name="SQL">Read statement.</param>
    /// <param name="Parameters">Ordered parameter values.</param>
    /// <param name="MaxRows">Positive cap, no greater than the source row cap.</param>
    /// <param name="Reader">Result cursor.</param>
    procedure Query(SourceCode: Code[20]; SQL: Text; Parameters: JsonArray; MaxRows: Integer; var Reader: Codeunit "ODBC Reader ori")
    var
        Source: Record "ODBC Source ori";
        Response: JsonObject;
    begin
        Clear(Reader);
        Source.Get(SourceCode);
        if (MaxRows < 1) or (MaxRows > Source."Row Cap") then
            Error(InvalidLimitsErr);
        Call(SourceCode, 'Query', SQL, Parameters, Response, Reader, MaxRows);
    end;

    /// <summary>Runs a capped query with an agent BLOB policy; a nonempty policy without mode uses auto.</summary>
    /// <param name="SourceCode">Configured source.</param>
    /// <param name="SQL">Read statement.</param>
    /// <param name="Parameters">Ordered parameter values.</param>
    /// <param name="MaxRows">Positive cap no greater than the source cap.</param>
    /// <param name="BlobDecoding">Agent decoding policy; empty means omitted.</param>
    /// <param name="Reader">Result cursor containing the agent cells.</param>
    /// <param name="DecodingStatus">Agent support metadata when decoding is requested.</param>
    procedure Query(SourceCode: Code[20]; SQL: Text; Parameters: JsonArray; MaxRows: Integer; BlobDecoding: JsonObject; var Reader: Codeunit "ODBC Reader ori"; var DecodingStatus: Text)
    var
        Source: Record "ODBC Source ori";
        Response: JsonObject;
        NormalizedPolicy: JsonObject;
        Token: JsonToken;
    begin
        Clear(Reader);
        Clear(DecodingStatus);
        Source.Get(SourceCode);
        if (MaxRows < 1) or (MaxRows > Source."Row Cap") then
            Error(InvalidLimitsErr);
        if not IsValidBlobDecoding(BlobDecoding) then
            Error(InvalidBlobDecodingErr);
        NormalizedPolicy := BlobDecoding.Clone().AsObject();
        if (NormalizedPolicy.Keys().Count() > 0) and not NormalizedPolicy.Contains('mode') then
            NormalizedPolicy.Add('mode', 'auto');
        CallWithBlobDecoding(SourceCode, 'Query', SQL, Parameters, Response, Reader, MaxRows, NormalizedPolicy);
        if Response.Contains('blobDecoding') then
            DecodingStatus := Response.GetText('blobDecoding');
        if (NormalizedPolicy.Keys().Count() = 0) and (Source."Database Kind" in [Source."Database Kind"::NAV, Source."Database Kind"::BC]) and (DecodingStatus = '') then
            DecodingStatus := 'unsupported by agent';
        if NormalizedPolicy.Contains('mode') then
            if NormalizedPolicy.GetText('mode') <> 'none' then begin
                if DecodingStatus = '' then
                    DecodingStatus := 'unsupported by agent';
                if Response.Get('blobDecoding', Token) then
                    if Token.IsValue() then
                        if Token.AsValue().AsText() = 'supported' then
                            DecodingStatus := 'supported';
            end;
    end;

    /// <summary>Checks policy shape before a request reaches the transport; never decodes data in AL.</summary>
    /// <param name="Policy">Unchanged caller policy.</param>
    /// <returns>True for the supported modes and per-column formats.</returns>
    procedure IsValidBlobDecoding(Policy: JsonObject): Boolean
    var
        Token: JsonToken;
        Columns: JsonObject;
        PropertyName: Text;
        Value: Text;
    begin
        foreach PropertyName in Policy.Keys() do
            if not (PropertyName in ['mode', 'columns', 'codePage']) then
                exit(false);
        if Policy.Get('mode', Token) then begin
            if not ReadPolicyText(Token, Value) then
                exit(false);
            if not (Value in ['none', 'auto', 'listed']) then
                exit(false);
        end;
        if Policy.Get('codePage', Token) then
            if not IsValidCodePage(Token) then
                exit(false);
        if Policy.Get('columns', Token) then begin
            if not Token.IsObject() then
                exit(false);
            Columns := Token.AsObject();
            foreach PropertyName in Columns.Keys() do begin
                Columns.Get(PropertyName, Token);
                if not IsValidBlobColumn(Token) then
                    exit(false);
            end;
        end;
        exit(true);
    end;

    local procedure IsValidBlobColumn(Token: JsonToken): Boolean
    var
        ColumnPolicy: JsonObject;
        PropertyName: Text;
        Value: Text;
    begin
        if Token.IsObject() then begin
            ColumnPolicy := Token.AsObject();
            foreach PropertyName in ColumnPolicy.Keys() do
                if not (PropertyName in ['format', 'codePage']) then
                    exit(false);
            if ColumnPolicy.Get('codePage', Token) then
                if not IsValidCodePage(Token) then
                    exit(false);
            if not ColumnPolicy.Get('format', Token) then
                exit(false);
        end;
        if not ReadPolicyText(Token, Value) then
            exit(false);
        exit(Value in ['text', 'binarywriter-text', 'binary']);
    end;

    local procedure IsValidCodePage(Token: JsonToken): Boolean
    var
        Serialized: Text;
        CodePage: Integer;
    begin
        if not Token.IsValue() then
            exit(false);
        Token.WriteTo(Serialized);
        if not Evaluate(CodePage, Serialized, 9) then
            exit(false);
        if Serialized <> Format(CodePage, 0, 9) then
            exit(false);
        exit((CodePage >= 1) and (CodePage <= 65535));
    end;

    /// <summary>Returns the latest agent identity for persistence after the guarded call succeeds.</summary>
    /// <returns>Empty for older agents.</returns>
    internal procedure GetDatabaseInfo(): JsonObject
    begin
        exit(LastDatabaseInfo.Clone().AsObject());
    end;

    local procedure ReadPolicyText(Token: JsonToken; var Value: Text): Boolean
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

    /// <summary>Executes SQL only when Read Only is disabled. This API is for AL callers, never an agent message type.</summary>
    /// <param name="SourceCode">Configured writable source.</param>
    /// <param name="SQL">SQL with positional ? placeholders.</param>
    /// <param name="Parameters">Ordered parameter values.</param>
    /// <returns>Number of affected rows.</returns>
    procedure Execute(SourceCode: Code[20]; SQL: Text; Parameters: JsonArray): Integer
    var
        Reader: Codeunit "ODBC Reader ori";
        Response: JsonObject;
        Token: JsonToken;
    begin
        Call(SourceCode, 'Execute', SQL, Parameters, Response, Reader, 0);
        Response.Get('affectedRows', Token);
        exit(Token.AsValue().AsInteger());
    end;

    /// <summary>Tests the connection and returns the driver and DBMS identity.</summary>
    /// <param name="SourceCode">Configured source.</param>
    /// <param name="DriverName">Driver reported by the agent.</param>
    /// <param name="DbmsName">DBMS name reported by the agent.</param>
    /// <param name="DbmsVersion">DBMS version reported by the agent.</param>
    procedure TestConnection(SourceCode: Code[20]; var DriverName: Text; var DbmsName: Text; var DbmsVersion: Text)
    var
        Reader: Codeunit "ODBC Reader ori";
        Parameters: JsonArray;
        Response: JsonObject;
    begin
        Clear(DriverName);
        Clear(DbmsName);
        Clear(DbmsVersion);
        Call(SourceCode, 'TestConnection', '', Parameters, Response, Reader, 0);
        DriverName := Response.GetText('driverName');
        DbmsName := Response.GetText('dbmsName');
        DbmsVersion := Response.GetText('dbmsVersion');
    end;

    /// <summary>Returns catalog tables/views and their columns.</summary>
    /// <param name="SourceCode">Configured source.</param>
    /// <param name="ObjectFilter">Catalog object filter passed separately from SQL.</param>
    /// <param name="Result">Array of objects with name, type and columns properties.</param>
    procedure GetSchema(SourceCode: Code[20]; ObjectFilter: Text; var Result: JsonArray)
    var
        Reader: Codeunit "ODBC Reader ori";
        Parameters: JsonArray;
        Response: JsonObject;
    begin
        Clear(Result);
        Call(SourceCode, 'GetSchema', ObjectFilter, Parameters, Response, Reader, 0);
        Result := Response.GetArray('objects');
    end;

    /// <summary>Returns schema together with the database dialect identity.</summary>
    /// <param name="SourceCode">Configured source.</param>
    /// <param name="ObjectFilter">Catalog object filter.</param>
    /// <param name="Result">Catalog objects.</param>
    /// <param name="DbmsName">DBMS reported by the agent, or the last tested identity.</param>
    procedure GetSchema(SourceCode: Code[20]; ObjectFilter: Text; var Result: JsonArray; var DbmsName: Text)
    var
        Source: Record "ODBC Source ori";
        Reader: Codeunit "ODBC Reader ori";
        Parameters: JsonArray;
        Response: JsonObject;
        Token: JsonToken;
    begin
        Clear(Result);
        Clear(DbmsName);
        Call(SourceCode, 'GetSchema', ObjectFilter, Parameters, Response, Reader, 0);
        Result := Response.GetArray('objects');
        if Response.Get('dbmsName', Token) then
            DbmsName := Token.AsValue().AsText()
        else begin
            Source.Get(SourceCode);
            DbmsName := Source."DBMS Name";
        end;
    end;

    local procedure Call(SourceCode: Code[20]; Operation: Text; SQL: Text; Parameters: JsonArray; var Response: JsonObject; var Reader: Codeunit "ODBC Reader ori"; MaxRows: Integer)
    var
        BlobDecoding: JsonObject;
    begin
        CallWithBlobDecoding(SourceCode, Operation, SQL, Parameters, Response, Reader, MaxRows, BlobDecoding);
    end;

    local procedure CallWithBlobDecoding(SourceCode: Code[20]; Operation: Text; SQL: Text; Parameters: JsonArray; var Response: JsonObject; var Reader: Codeunit "ODBC Reader ori"; MaxRows: Integer; BlobDecoding: JsonObject)
    var
        Source: Record "ODBC Source ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        BlobFailure: Codeunit "ODBC Blob Failure ori";
        NextStep: Text;
        StartedAt: DateTime;
        Diagnostic: Text;
        Success: Boolean;
        RowCount: Integer;
    begin
        CallMetadata.Reset();
        BlobFailure.Reset();
        FailureStage.Reset();
        Clear(LastDatabaseInfo);
        StartedAt := CurrentDateTime();
        ClearLastError();
        Success := TryCall(SourceCode, Operation, SQL, Parameters, Response, Reader, MaxRows, BlobDecoding);
        if not Success then begin
            if not Source.Get(SourceCode) then
                Source.Init();
            if BlobFailure.GetFailure(Diagnostic, NextStep) then
                Diagnostic += ' ' + NextStep
            else begin
                Diagnostic := SecretMgt.Redact(Source, GetLastErrorText());
                if SQL.Trim() <> '' then
                    Diagnostic := Diagnostic.Replace(SQL, '[redacted]');
            end;
            Clear(Reader);
            Clear(Response);
        end;
        if Success then
            if Response.Contains('databaseInfo') then
                LastDatabaseInfo := Response.GetObject('databaseInfo');
        RowCount := Reader.RowCount();
        if Success and (Operation = 'Execute') then
            RowCount := Response.GetInteger('affectedRows');
        LogCall(SourceCode, Operation, RowCount, CurrentDateTime() - StartedAt, Success);
        if not Success then
            Error(Diagnostic);
    end;

    [TryFunction]
    local procedure TryCall(SourceCode: Code[20]; Operation: Text; SQL: Text; Parameters: JsonArray; var Response: JsonObject; var Reader: Codeunit "ODBC Reader ori"; MaxRows: Integer; BlobDecoding: JsonObject)
    var
        Source: Record "ODBC Source ori";
        DatabaseInfo: Codeunit "ODBC Database Info ori";
        Validation: Codeunit "ODBC Setup Validation ori";
        Transport: Interface "ODBC Transport ori";
        Request: JsonObject;
        Token: JsonToken;
        Count: Integer;
        Identity: Text;
    begin
        Validation.ValidateSetup(SourceCode);
        Source.Get(SourceCode);
        if (Operation = 'Execute') and Source."Read Only" then
            Error(ReadOnlyErr, SourceCode);
        if ((Operation = 'Query') or (Operation = 'Execute')) and (SQL.Trim() = '') then
            Error(EmptySqlErr);
        if (Source."Row Cap" < 1) or (Source."Timeout (s)" < 1) then
            Error(InvalidLimitsErr);
        Request.Add('query', '');
        if Operation = 'GetSchema' then
            Request.Add('objectFilter', SQL)
        else
            Request.Replace('query', SQL);
        Request.Add('parameters', Parameters);
        if (Operation <> 'TestConnection') and (Source."Database Kind" <> Source."Database Kind"::Unknown) then
            Request.Add('databaseInfo', DatabaseInfo.Export(Source));
        if BlobDecoding.Keys().Count() > 0 then
            Request.Add('blobDecoding', BlobDecoding);
        Request.Add('readOnly', Operation <> 'Execute');
        if MaxRows > 0 then
            Source."Row Cap" := MaxRows;
        Request.Add('rowCap', Source."Row Cap");
        Request.Add('timeoutSeconds', Source."Timeout (s)");
        Transport := Source.Transport;
        if not TrySend(Transport, Source, Operation, Request, Response) then
            Error(TransportErr, GetLastErrorText());
        if Response.Get('error', Token) then
            if not Token.AsValue().IsNull() then
                if Token.AsValue().AsText() <> '' then begin
                    FailureStage.SetStage('agentError');
                    Error(AgentErr, Token.AsValue().AsText());
                end;
        CheckAgentResponse(Operation, Response);
        case Operation of
            'Query':
                InitializeReader(Reader, Response, Source."Row Cap");
            'Execute':
                begin
                    Count := Response.GetInteger('affectedRows');
                    if Count < 0 then begin
                        FailureStage.SetStage('invalidResponse');
                        Error(InvalidResponseErr);
                    end;
                end;
            'TestConnection':
                begin
                    Identity := Response.GetText('driverName');
                    Identity := Response.GetText('dbmsName');
                    Identity := Response.GetText('dbmsVersion');
                    if Identity = '' then begin
                        FailureStage.SetStage('invalidResponse');
                        Error(InvalidResponseErr);
                    end;
                end;
            'GetSchema':
                begin
                    if not Response.Get('objects', Token) then begin
                        FailureStage.SetStage('invalidResponse');
                        Error(InvalidResponseErr);
                    end;
                    if not Token.IsArray() then begin
                        FailureStage.SetStage('invalidResponse');
                        Error(InvalidResponseErr);
                    end;
                end;
        end;
    end;

    local procedure CheckAgentResponse(Operation: Text; Response: JsonObject)
    begin
        // Local SQL Agent 1.0.53 answers sealed payloads in the per-operation contract. An older agent ignores the sealed
        // policies and answers {"queryResult":...}: refuse it, keep no rows and never retry without the policies.
        case Operation of
            'Query':
                if not Response.Contains('rows') then begin
                    FailureStage.SetStage('agentVersion');
                    Error(AgentVersionErr);
                end;
            'Execute':
                if not Response.Contains('affectedRows') then begin
                    FailureStage.SetStage('agentVersion');
                    Error(AgentVersionErr);
                end;
            'GetSchema':
                if not Response.Contains('objects') then begin
                    FailureStage.SetStage('agentVersion');
                    Error(AgentVersionErr);
                end;
            'TestConnection':
                if not (Response.Contains('driverName') and Response.Contains('dbmsName') and Response.Contains('dbmsVersion')) then begin
                    FailureStage.SetStage('agentVersion');
                    Error(AgentVersionErr);
                end;
        end;
    end;

    [TryFunction]
    local procedure TrySend(Transport: Interface "ODBC Transport ori"; Source: Record "ODBC Source ori"; Operation: Text; Request: JsonObject; var Response: JsonObject)
    begin
        Transport.Send(Source, Operation, Request, Response);
    end;

    local procedure LogCall(SourceCode: Code[20]; Operation: Text; RowCount: Integer; Elapsed: Duration; Success: Boolean)
    var
        Dimensions: Dictionary of [Text, Text];
    begin
        Dimensions.Add('sourceCode', SourceCode);
        Dimensions.Add('operation', Operation);
        Dimensions.Add('rowCount', Format(RowCount, 0, 9));
        Dimensions.Add('durationMs', Format(Elapsed, 0, 9));
        Dimensions.Add('outcome', Format(Success, 0, 9));
        Dimensions.Add('responseTransport', CallMetadata.ResponseTransport());
        Dimensions.Add('blobCleanup', CallMetadata.BlobCleanup());
        FailureStage.CopyOnto(Dimensions);
        // Query.Run and Schema.Get hold this event so a failure during later Business Central processing is on the same ODBC-0001.
        if FailureStage.IsDeferred() then
            FailureStage.Hold(Dimensions)
        else
            Emit(Dimensions);
    end;

    /// <summary>Emits the held ODBC-0001 event, including a stage recorded after the client call returned.</summary>
    internal procedure EmitDeferredCall()
    var
        Dimensions: Dictionary of [Text, Text];
    begin
        if not FailureStage.IsDeferred() then
            exit;
        if FailureStage.TakeHeld(Dimensions) then begin
            FailureStage.CopyOnto(Dimensions);
            Emit(Dimensions);
        end;
        FailureStage.EndDeferredTelemetry();
    end;

    local procedure Emit(Dimensions: Dictionary of [Text, Text])
    begin
        Session.LogMessage('ODBC-0001', 'ODBC call completed', Verbosity::Normal, DataClassification::SystemMetadata, TelemetryScope::ExtensionPublisher, Dimensions);
        OnCallCompleted(Dimensions);
    end;

    local procedure InitializeReader(var Reader: Codeunit "ODBC Reader ori"; Response: JsonObject; RowCap: Integer)
    begin
        if TryInitializeReader(Reader, Response, RowCap) then
            exit;
        FailureStage.SetStage('invalidResponse');
        Error(GetLastErrorText());
    end;

    [TryFunction]
    local procedure TryInitializeReader(var Reader: Codeunit "ODBC Reader ori"; Response: JsonObject; RowCap: Integer)
    begin
        Reader.Initialize(Response, RowCap);
    end;

    /// <summary>Exposes the same metadata-only dimensions as the single telemetry event for an ODBC call.</summary>
    /// <param name="Dimensions">Source code, operation, row count, duration, outcome, response transport, blob cleanup and, when a read failed, the failure stage; never SQL, pointers, URLs or credentials.</param>
    [IntegrationEvent(false, false)]
    local procedure OnCallCompleted(Dimensions: Dictionary of [Text, Text])
    begin
    end;

    var
        CallMetadata: Codeunit "ODBC Call Metadata ori";
        FailureStage: Codeunit "ODBC Failure Stage ori";
        LastDatabaseInfo: JsonObject;
        ReadOnlyErr: Label 'The ODBC source %1 is read only. Execute is not allowed.', Comment = '%1 = source code; is-IS=ODBC-uppsprettan %1 er eingöngu til lestrar. Execute er ekki leyft.';
        InvalidBlobDecodingErr: Label 'Enter a valid blobDecoding mode and column format.', Comment = 'is-IS=Sláðu inn gildan blobDecoding-ham og dálkasnið.';
        EmptySqlErr: Label 'Enter a non-empty ODBC SQL statement.', Comment = 'is-IS=Sláðu inn ODBC SQL-setningu sem er ekki tóm.';
        InvalidLimitsErr: Label 'The ODBC row cap and timeout must be positive.', Comment = 'is-IS=Hámark ODBC-lína og tímamörk verða að vera jákvæð.';
        TransportErr: Label 'The ODBC transport failed: %1', Comment = '%1 = redacted transport diagnostic; is-IS=ODBC-flutningur mistókst: %1';
        AgentErr: Label 'The ODBC agent reported: %1', Comment = '%1 = redacted agent message; is-IS=ODBC-miðlarinn tilkynnti: %1';
        AgentVersionErr: Label 'The ODBC agent answered in an older format. ODBC sources, with a database alias or a connection string, need Local SQL Agent 1.0.53 or later.', Comment = 'is-IS=ODBC-miðlarinn svaraði á eldra sniði. ODBC-uppsprettur, með gagnagrunnsalias eða tengistreng, þurfa Local SQL Agent 1.0.53 eða nýrri.';
        InvalidResponseErr: Label 'The ODBC agent returned an invalid response.', Comment = 'is-IS=ODBC-miðlarinn skilaði ógildu svari.';
}
