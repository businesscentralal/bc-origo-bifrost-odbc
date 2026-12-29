namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;

/// <summary>Public contract chapters for the four queued, licence-metered ODBC read types.</summary>
codeunit 73741292 "ODBC Contract Parts ori"
{
    Access = Internal;

    /// <summary>Declares the queue envelope.</summary>
    procedure Envelope(MessageType: Enum "Message Type ori") Result: JsonObject
    var
        Subject: JsonObject;
        Forms: JsonArray;
    begin
        Subject.Add('use', 'notUsed');
        Subject.Add('forms', Forms);
        Result.Add('subject', Subject);
        Result.Add('dataRequired', MessageType <> MessageType::"ODBC.Source.List");
        Result.Add('version', '1.0');
        Result.Add('contentType', 'text/json');
        Result.Add('endpoint', 'POST /queues');
    end;

    /// <summary>Declares input values under data.</summary>
    procedure Parameters(MessageType: Enum "Message Type ori") Result: JsonArray
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
        Parameter: JsonObject;
    begin
        if MessageType <> MessageType::"ODBC.Source.List" then
            Result.Add(Contracts.Parameter('source', 'string', true, 'Configured source code, at most 20 characters. Use ODBC.Source.List to discover codes.'));
        if MessageType = MessageType::"ODBC.Schema.Get" then
            Result.Add(Contracts.Parameter('objectFilter', 'string', false, 'Optional catalog table/view filter, passed separately from SQL.'));
        if MessageType = MessageType::"ODBC.Query.Run" then begin
            Result.Add(Contracts.Parameter('sql', 'string', false, 'Required unless sqlStagingId is sent. One SELECT only. No comments, statement delimiters, SELECT INTO, write, DDL or EXEC keywords. Quoted values and identifiers are supported. The driver must enforce a read-only connection.'));
            Result.Add(Contracts.Parameter('sqlStagingId', 'string', false, SqlStagingIdParamLbl));
            Parameter := Contracts.Parameter('parameters', 'array', false, ParametersParamLbl);
            Result.Add(Parameter);
            Parameter := Contracts.Parameter('maxRows', 'integer', false, 'Positive row limit no greater than the configured source Row Cap. Omitted uses Row Cap. Applied at transport and reader.');
            Parameter.Add('minimum', 1);
            Result.Add(Parameter);
            Result.Add(Contracts.Parameter('blobDecoding', 'object', false, BlobDecodingParamLbl));
            Parameter := Contracts.Parameter('output', 'string', false, OutputParamLbl);
            Parameter.Add('enum', OutputValues());
            Parameter.Add('default', 'inline');
            Result.Add(Parameter);
            Parameter := Contracts.Parameter('format', 'string', false, FormatParamLbl);
            Parameter.Add('enum', FormatValues());
            Parameter.Add('default', 'json');
            Result.Add(Parameter);
            Parameter := Contracts.Parameter('contentType', 'string', false, ContentTypeParamLbl);
            Parameter.Add('enum', RawContentTypeValues());
            Result.Add(Parameter);
            Parameter := Contracts.Parameter('failOnTruncate', 'boolean', false, FailOnTruncateParamLbl);
            Parameter.Add('default', false);
            Result.Add(Parameter);
            Result.Add(Contracts.Parameter('pageKey', 'object', false, PageKeyParamLbl));
        end;
    end;

    /// <summary>Declares response fields without exposing connection setup.</summary>
    procedure Response(MessageType: Enum "Message Type ori") Result: JsonObject
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
        Children: JsonArray;
        ResponseField: JsonObject;
    begin
        Fields.Add(Contracts.ResponseField('status', 'string', 'Success.'));
        if MessageType in [MessageType::"ODBC.Source.Test", MessageType::"ODBC.Query.Run"] then
            Fields.Add(Contracts.ResponseField('databaseInfo', 'object', DatabaseInfoLbl));
        if MessageType = MessageType::"ODBC.Query.Run" then
            Fields.Add(Contracts.ResponseField('blobDecoding', 'string', BlobDecodingStatusLbl));
        case MessageType of
            MessageType::"ODBC.Source.List":
                begin
                    Children.Add(Contracts.ResponseField('code', 'string', 'Source code.'));
                    Children.Add(Contracts.ResponseField('description', 'string', 'Source description.'));
                    Children.Add(Contracts.ResponseField('driverName', 'string', 'Driver from the last successful source test, or empty.'));
                    Children.Add(Contracts.ResponseField('dbmsName', 'string', 'DBMS from the last successful source test, or empty.'));
                    Children.Add(Contracts.ResponseField('readOnly', 'boolean', 'Configured source policy. Agent queries send readOnly=true; readOnly=true is sealed inside the v2 payload for every source, with a database alias or a connection string (Local SQL Agent 1.0.53 or later).'));
                    Children.Add(Contracts.ResponseField('blocked', 'boolean', 'Blocked sources are listed but cannot be called.'));
                    Children.Add(Contracts.ResponseField('databaseInfo', 'object', DatabaseInfoLbl));
                    ResponseField := Contracts.ResponseField('sources', 'array', 'Configured read sources only; write sources (Purpose = Write) are left out. Never connection strings, DSNs, relay/blob details or keys.');
                    ResponseField.Add('children', Children);
                    Fields.Add(ResponseField);
                end;
            MessageType::"ODBC.Source.Test":
                begin
                    Fields.Add(Contracts.ResponseField('driverName', 'string', 'ODBC driver reported by the agent.'));
                    Fields.Add(Contracts.ResponseField('dbmsName', 'string', 'DBMS reported by the agent.'));
                    Fields.Add(Contracts.ResponseField('dbmsVersion', 'string', 'DBMS version reported by the agent.'));
                    Fields.Add(Contracts.ResponseField('roundTripMs', 'integer', 'Elapsed connection-test time in milliseconds.'));
                end;
            MessageType::"ODBC.Schema.Get":
                begin
                    Fields.Add(Contracts.ResponseField('dbmsName', 'string', 'DBMS dialect from the agent, falling back to the last successful source test. Test the source first if empty.'));
                    Children.Add(Contracts.ResponseField('name', 'string', 'Table or view name.'));
                    Children.Add(Contracts.ResponseField('type', 'string', 'Table or view.'));
                    ResponseField := Contracts.ResponseField('columns', 'array', 'Column objects with name (string), type (string) and nullable (boolean).');
                    Children.Add(ResponseField);
                    ResponseField := Contracts.ResponseField('objects', 'array', 'Catalog tables/views and their columns.');
                    ResponseField.Add('children', Children);
                    Fields.Add(ResponseField);
                end;
            MessageType::"ODBC.Query.Run":
                begin
                    Fields.Add(Contracts.ResponseField('staged', 'boolean', StagedFieldLbl));
                    Fields.Add(Contracts.ResponseField('stagingId', 'string', StagingIdFieldLbl));
                    Fields.Add(Contracts.ResponseField('contentType', 'string', ContentTypeFieldLbl));
                    Fields.Add(Contracts.ResponseField('byteSize', 'integer', ByteSizeFieldLbl));
                    Fields.Add(Contracts.ResponseField('format', 'string', FormatFieldLbl));
                    Fields.Add(Contracts.ResponseField('columns', 'array', 'Column names in reader order, also present for an empty result.'));
                    Fields.Add(Contracts.ResponseField('rows', 'array', RowsFieldLbl));
                    Fields.Add(Contracts.ResponseField('rowCount', 'integer', 'Retained rows, no greater than maxRows or source Row Cap. For format raw: the number of pieces joined. With pageKey: the rows of all pages together.'));
                    Fields.Add(Contracts.ResponseField('truncated', 'boolean', 'True when the agent or BC omitted rows. Always false with pageKey: a paged read is complete or refused.'));
                    Fields.Add(Contracts.ResponseField('pages', 'integer', PagesFieldLbl));
                    Fields.Add(Contracts.ResponseField('lastKey', 'any', LastKeyFieldLbl));
                    Fields.Add(Contracts.ResponseField('keyOrderVerified', 'boolean', KeyOrderFieldLbl));
                end;
        end;
        if MessageType in [MessageType::"ODBC.Query.Run", MessageType::"ODBC.Schema.Get"] then begin
            Fields.Add(Contracts.ResponseField('responseTransport', 'string', 'Actual agent reply path: inline or blob. Independent of output staging. Also returned on transport errors.'));
            Fields.Add(Contracts.ResponseField('blobCleanup', 'string', 'Temporary transport blob cleanup: none, deleted or failed. A failed delete remains an error response. No file ID, blob name, URL or account is returned.'));
            Fields.Add(Contracts.ResponseField('failureStage', 'string', 'Present only when the read fails before a result is returned. One of relaySend, relayStatus, replyUnreadable, agentError, agentVersion, invalidResponse or bcProcessing. No agent text, relay body, SQL, URL, file id or secret.'));
            Fields.Add(Contracts.ResponseField('failureHttpStatus', 'integer', 'Present only with failureStage relayStatus, and only when the HTTP status is 100 to 599. The number only, with no reason phrase or body.'));
        end;
        Result.Add('contentType', 'text/json');
        Result.Add('fields', Fields);
        Result.Add('whenEmpty', 'Success with an empty array and, for a query, rowCount 0.');
    end;

    /// <summary>Declares typed errors and actionable recovery.</summary>
    procedure Errors(MessageType: Enum "Message Type ori") Result: JsonArray
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
    begin
        Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::PermissionDenied, 'The user may not read ODBC sources. Nothing is read or sent.', 'Assign BIFROST ODBCRead ori.'));
        if MessageType <> MessageType::"ODBC.Source.List" then begin
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::MissingParameter, 'source is missing.', 'Send data.source from ODBC.Source.List.'));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::InvalidParameterFormat, 'source is not text.', 'Send a source code as a JSON string.'));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::RecordNotFound, 'The source does not exist.', 'Use ODBC.Source.List and choose an existing code.'));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::PreconditionFailed, 'The source is a write source (Purpose = Write). Write sources cannot be read and nothing is sent to the agent.', 'Use ODBC.Source.List and select a read source.'));
        end;
        Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::InvalidParameter, 'A parameter, SQL statement, placeholder count or row limit is invalid.', 'Follow the parameters chapter; use one SELECT and a positive maxRows no greater than Row Cap.'));
        if MessageType = MessageType::"ODBC.Query.Run" then begin
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::LimitExceeded, LimitErrorWhenLbl, LimitErrorFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::InvalidParameter, StagedInvalidWhenLbl, StagedInvalidFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::RecordNotFound, StagedMissingWhenLbl, StagedMissingFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::LimitExceeded, StagedLimitWhenLbl, StagedLimitFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::LimitExceeded, ScanBudgetWhenLbl, ScanBudgetFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::LimitExceeded, LegacyBudgetWhenLbl, LegacyBudgetFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::InvalidParameter, FormatInvalidWhenLbl, FormatInvalidFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::LimitExceeded, TruncatedWhenLbl, TruncatedFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::PreconditionFailed, DocumentCellWhenLbl, DocumentCellFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::InvalidParameter, PageKeyInvalidWhenLbl, PageKeyInvalidFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::PreconditionFailed, PageKeyRefusedWhenLbl, PageKeyRefusedFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::LimitExceeded, PagedLimitWhenLbl, PagedLimitFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::LimitExceeded, AgentLimitWhenLbl, AgentLimitQueryFixLbl));
        end;
        if MessageType = MessageType::"ODBC.Schema.Get" then
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::LimitExceeded, AgentLimitWhenLbl, AgentLimitSchemaFixLbl));
        Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::PreconditionFailed, 'Source blocked, invalid setup, agent unavailable or malformed agent result. Blob failures distinguish access refused (401/403), missing container or response (404), no connection and other failures; available HTTP status and known storage error codes are included without storage identifiers. When the call could not be made or its cause could not be determined, the Allow HttpClient Requests setting is the first suspect. Query.Run and Schema.Get add failureStage (relaySend, relayStatus, replyUnreadable, agentError, agentVersion, invalidResponse or bcProcessing) when the read fails before a result is returned. relayStatus also returns failureHttpStatus, the numeric HTTP status only.', 'Follow the returned nextStep: check blob read/delete rights and expiry, matching storage configuration or connectivity. When a Blob read fails and the call could not be made or its cause could not be determined, turn on Allow HttpClient Requests for System Application (Extension Management > System Application > Configure), then for the ODBC app, then check outbound access, DNS and TLS. The app never changes the setting. Other failures require checking source setup and agent availability.'));
    end;

    /// <summary>Declares read-only source behavior and the identity cache.</summary>
    procedure Effect(MessageType: Enum "Message Type ori") Result: JsonObject
    begin
        Result.Add('effect', 'read');
        case MessageType of
            MessageType::"ODBC.Source.Test":
                Result.Add('changes', 'Caches redacted driver and DBMS identity in BC. Never changes the ODBC database. The test is sealed in the v2 payload; alias and connection-string sources need Local SQL Agent 1.0.53 or later.');
            MessageType::"ODBC.Query.Run":
                Result.Add('changes', 'No database writes. Every query sends readOnly=true; readOnly=true is sealed inside the v2 payload with the row cap, timeout, parameters and blobDecoding, for alias and connection-string sources alike (Local SQL Agent 1.0.53 or later). Staged input (sqlStagingId or a stagingId parameter) is used up by the call.');
            MessageType::"ODBC.Schema.Get":
                Result.Add('changes', 'No database writes. Schema discovery sends readOnly=true; readOnly=true is sealed inside the v2 payload with the object filter, for alias and connection-string sources alike (Local SQL Agent 1.0.53 or later).');
            else
                Result.Add('changes', 'No database writes.');
        end;
        Result.Add('idempotent', true);
        Result.Add('permissionSet', 'BIFROST ODBCRead ori');
    end;

    /// <summary>Provides fictitious, executable queue examples.</summary>
    procedure Examples(MessageType: Enum "Message Type ori") Result: JsonArray
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
    begin
        case MessageType of
            MessageType::"ODBC.Source.List":
                Result.Add(Contracts.Example(StrSubstNo(AgentPrerequisiteLbl, 'List sources'), '{"type":"ODBC.Source.List","data":{}}', '{"status":"Success","sources":[]}'));
            MessageType::"ODBC.Source.Test":
                Result.Add(Contracts.Example(SourceTitle('Test a source'), '{"type":"ODBC.Source.Test","data":{"source":"XDEMO"}}', '{"status":"Success","driverName":"ODBC Driver 18 for SQL Server","dbmsName":"Microsoft SQL Server","dbmsVersion":"16.00.1000","roundTripMs":5}'));
            MessageType::"ODBC.Schema.Get":
                Result.Add(Contracts.Example(SourceTitle('Inspect the INFORMATION_SCHEMA.TABLES view'), '{"type":"ODBC.Schema.Get","data":{"source":"XDEMO","objectFilter":"TABLES"}}', '{"status":"Success","dbmsName":"Microsoft SQL Server","objects":[]}'));
            MessageType::"ODBC.Query.Run":
                begin
                    Result.Add(Contracts.Example(SourceTitle('Read table names'), '{"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT TABLE_NAME FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_TYPE = ?","parameters":["BASE TABLE"],"maxRows":10}}', '{"status":"Success","columns":["TABLE_NAME"],"rows":[{"TABLE_NAME":"Record Link"}],"rowCount":1,"truncated":false,"staged":false}'));
                    Result.Add(Contracts.Example(SourceTitle(LegacyExampleLbl), '{"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT TOP 5 [Note] AS NoteWindows, [Note] AS NoteDefault FROM [Record Link]","blobDecoding":{"mode":"listed","columns":{"NoteWindows":{"format":"text","codePage":1252},"NoteDefault":"text"}}}}', '{"status":"Success","blobDecoding":"supported","columns":["NoteWindows","NoteDefault"],"rows":[{"NoteWindows":{"kind":"text","encoding":"windows-1252","text":"Hello!"},"NoteDefault":{"kind":"text","encoding":"ibm850","text":"Hello!"}}],"rowCount":1,"truncated":false,"staged":false}'));
                    Result.Add(Contracts.Example(SourceTitle(BlobExampleLbl), '{"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT TOP 5 [Link ID], [Note] FROM [Record Link]","blobDecoding":{"mode":"listed","columns":{"Note":"binarywriter-text"}}}}', '{"status":"Success","blobDecoding":"supported","columns":["Link ID","Note"],"rows":[{"Link ID":1,"Note":{"kind":"text","encoding":"nav-compressed+binarywriter-utf8","text":"Hello!"}}],"rowCount":1,"truncated":false,"staged":false}'));
                    Result.Add(Contracts.Example(SourceTitle(StagedInputExampleLbl), StagedInputWorkflowTok, '{"status":"Success","staged":false,"columns":["bytes"],"rows":[{"bytes":7}],"rowCount":1,"truncated":false}'));
                    Result.Add(Contracts.Example(SourceTitle(StagedSqlExampleLbl), StagedSqlWorkflowTok, '{"status":"Success","staged":false,"columns":["TABLE_NAME"],"rows":[{"TABLE_NAME":"Record Link"}],"rowCount":1,"truncated":false}'));
                    Result.Add(Contracts.Example(SourceTitle(RawExampleLbl), '{"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT TABLE_SCHEMA, TABLE_NAME FROM INFORMATION_SCHEMA.TABLES FOR JSON PATH","output":"staged","format":"raw","contentType":"json","failOnTruncate":true}}', RawResponseTok));
                    Result.Add(Contracts.Example(SourceTitle(StagedExampleLbl), '{"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT TABLE_SCHEMA, TABLE_NAME FROM INFORMATION_SCHEMA.TABLES","maxRows":5000,"output":"staged"}}', StagedResponseTok));
                    Result.Add(Contracts.Example(SourceTitle(PagedExampleLbl), PagedRequestTok, PagedResponseTok));
                end;
        end;
    end;

    local procedure SourceTitle(Title: Text): Text
    begin
        exit(StrSubstNo(AgentPrerequisiteLbl, StrSubstNo(SourcePlaceholderLbl, Title)));
    end;

    local procedure FormatValues() Values: JsonArray
    begin
        Values.Add('json');
        Values.Add('raw');
        Values.Add('csv');
    end;

    local procedure RawContentTypeValues() Values: JsonArray
    begin
        Values.Add('json');
        Values.Add('xml');
        Values.Add('csv');
    end;

    /// <summary>Declares how a later Orchestrator playbook step uses a staged result.</summary>
    procedure Workflow() Result: JsonObject
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
        Steps: JsonArray;
    begin
        Steps.Add(Contracts.WorkflowStep('ODBC.Query.Run', WorkflowQueryStepLbl));
        Steps.Add(Contracts.WorkflowStep(StagingConsumerTok, WorkflowConsumerStepLbl));
        Result.Add('steps', Steps);
        Result.Add('text', WorkflowTextLbl);
        Result.Add('example', WorkflowExampleTok);
    end;

    local procedure OutputValues() Values: JsonArray
    begin
        Values.Add('inline');
        Values.Add('staged');
    end;

    /// <summary>Returns localized queue, metering and safety guidance.</summary>
    procedure Notes(): Text
    begin
        exit(NotesLbl + ' ' + TelemetryLbl + ' ' + PagedNotesLbl);
    end;

    var
        SourcePlaceholderLbl: Label '%1. XDEMO is a placeholder: replace source with a code from ODBC.Source.List sources[].code (step 1 of every example)', Comment = '%1 = example title; is-IS=%1. XDEMO er staðgengill: settu kóða úr ODBC.Source.List sources[].code í source (skref 1 í hverju dæmi)';
        RawResponseTok: Label '{"status":"Success","staged":true,"stagingId":"5d6e7f80-91a2-4b3c-8d4e-5f6a7b8c9d0e","format":"raw","rowCount":3,"contentType":"application/json","byteSize":5873,"truncated":false}', Locked = true;
        StagedResponseTok: Label '{"status":"Success","staged":true,"stagingId":"6f1c2a7e-0b4d-4e8a-9c3f-1d2e3f4a5b6c","rowCount":5000,"columns":["TABLE_SCHEMA","TABLE_NAME"],"contentType":"application/json","byteSize":181234,"truncated":false}', Locked = true;
        StagedInputWorkflowTok: Label '{"steps":[{"step":10,"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT ''Bifrost'' AS value","output":"staged","format":"raw","contentType":"csv"}},{"step":20,"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT DATALENGTH(?) AS bytes","parameters":[{"stagingId":"@10.stagingId","as":"binary"}]}}]}', Locked = true;
        StagedSqlWorkflowTok: Label '{"steps":[{"step":10,"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT ''SELECT TABLE_NAME FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_TYPE = ?'' AS sqlText","output":"staged","format":"raw","contentType":"csv"}},{"step":20,"type":"ODBC.Query.Run","data":{"source":"XDEMO","sqlStagingId":"@10.stagingId","parameters":["BASE TABLE"],"maxRows":10}}]}', Locked = true;
        AgentPrerequisiteLbl: Label '%1. Prerequisite: alias and caller connection-string sources need Local SQL Agent 1.0.53 or later; caller connection strings are sealed in the v2 envelope.', Comment = 'is-IS=%1. Forsenda: uppsprettur með gagnagrunnsheiti eða tengistreng frá kallanda þurfa Local SQL Agent 1.0.53 eða nýrri; tengistrengir frá kallanda eru innsiglaðir í v2-umgjörðinni.';
        DatabaseInfoLbl: Label 'databaseKind (Unknown, Other, NAV or BC), navDatabase, collation, codePage, platformVersion, databaseRole (Single, Tenant or Application), companies and detectedAt. Source.Test refreshes the read-only source fields. Query.Run uses the stored identity; if unknown, the agent probes once and BC stores the returned metadata. Source.List exposes the stored values. Changing the connection invalidates detection. No connection details are returned.', Comment = 'is-IS=databaseKind (Unknown, Other, NAV eða BC), navDatabase, collation, codePage, platformVersion, databaseRole (Single, Tenant eða Application), companies og detectedAt. Source.Test endurnýjar skrifvarða reiti uppsprettunnar. Query.Run notar vistað auðkenni; ef óþekkt greinir miðlarinn einu sinni og BC vistar lýsigögnin. Source.List sýnir vistuð gildi. Breytt tenging ógildir greiningu. Engum tengiupplýsingum er skilað.';
        BlobDecodingParamLbl: Label 'Optional {"mode":"none|auto|listed","columns":{"Description":{"format":"text","codePage":1252},"LegacyText":"text","Note":"binarywriter-text"}}. Omitted uses auto on detected NAV/BC databases and none on other databases. A policy without mode uses auto. Explicit none preserves base64. Other databases are never decoded. Only ODBC binary/image/varbinary columns are decoded, using exact result names (aliases). listed leaves unlisted columns raw; auto classifies each unlisted value. NAV compression is removed first. For text, a UTF-8 or UTF-16LE/BE BOM wins and is stripped; otherwise a column codePage overrides the query-level codePage. With neither override, each value uses strict UTF-8 when valid, otherwise MS-DOS 850 (the NAV/BC stream default). The collation code page remains source metadata, not a BLOB default. Windows-encoded text needs codePage 1252; without it those non-UTF-8 bytes are decoded as 850, not reliably detected as Windows. Column entries accept the original format string or {"format":"text|binarywriter-text|binary","codePage":1252}; codePage is optional, an integer 1-65535 supported by the agent. Unknown keys are rejected. BinaryWriter text always uses strict UTF-8. encoding identifies the encoding actually used per cell, for example nav-compressed+codepage-850, utf8 or utf16le. Each cell has kind (text, binary or empty), encoding and bytes after inflation, plus text or base64 and contentType when known. Decode failures return binary/base64 with the reason in encoding; bytes then counts the fallback bytes. Null stays null. Size and staging limits are unchanged.', Comment = 'is-IS=Valfrjálst {"mode":"none|auto|listed","columns":{"Description":{"format":"text","codePage":1252},"LegacyText":"text","Note":"binarywriter-text"}}. Ef sleppt er auto notað fyrir greinda NAV/BC-gagnagrunna en none fyrir aðra. Stilling án mode notar auto. Tiltekið none heldur base64. Aðrir gagnagrunnar eru aldrei afkóðaðir. Aðeins ODBC-tvíundardálkar (binary/image/varbinary) eru afkóðaðir með nákvæmum niðurstöðuheitum (samheitum). listed heldur óskráðum dálkum óbreyttum; auto flokkar hvert óskráð gildi. NAV-þjöppun er fjarlægð fyrst. Fyrir texta ræður UTF-8 eða UTF-16LE/BE-bætaraðarmerki (BOM) og er fjarlægt; annars gengur codePage dálks framar codePage fyrirspurnar. Án beggja stillinga notar hvert gildi strangt UTF-8 ef gilt, annars MS-DOS 850 (sjálfgefið fyrir NAV/BC-strauma). Stafasett röðunar helst lýsigagn uppsprettu en er ekki sjálfgefið fyrir BLOB. Windows-texti þarf codePage 1252; án þess eru bæti sem eru ekki gilt UTF-8 afkóðuð sem 850, ekki greind áreiðanlega sem Windows. Dálkur má nota fyrri sniðstreng eða {"format":"text|binarywriter-text|binary","codePage":1252}; codePage er valfrjáls heiltala 1-65535 sem miðlarinn styður. Óþekktum lyklum er hafnað. BinaryWriter-texti notar alltaf strangt UTF-8. encoding nefnir stafasettið sem var notað fyrir hvern reit, t.d. nav-compressed+codepage-850, utf8 eða utf16le. Hver reitur hefur kind (text, binary eða empty), encoding og bytes eftir afþjöppun, ásamt text eða base64 og contentType ef þekkt. Afkóðunarvilla skilar binary/base64 með ástæðunni í encoding; bytes telur þá varabætin. Null helst null. Stærðar- og vistunarmörk eru óbreytt.';
        BlobDecodingStatusLbl: Label 'supported when decoding is active, including the NAV/BC default; disabled for non-NAV/BC database when explicitly requested on another database; unsupported by agent for an older agent. Explicit none omits this status.', Comment = 'is-IS=supported þegar afkóðun er virk, einnig sjálfgefið fyrir NAV/BC; disabled for non-NAV/BC database ef beðið er um afkóðun annars gagnagrunns; unsupported by agent fyrir eldri miðlara. Tiltekið none sleppir þessari stöðu.';
        LegacyExampleLbl: Label 'Read a Windows text column next to the MS-DOS 850 default (NAV/BC database only: Record Link Note)', Comment = 'is-IS=Lesa Windows-textadálk við hlið sjálfgefins MS-DOS 850 dálks (aðeins NAV/BC-gagnagrunnur: Record Link Note)';
        BlobExampleLbl: Label 'Decode a Record Link note (NAV/BC database only)', Comment = 'is-IS=Afkóða Record Link-athugasemd (aðeins NAV/BC-gagnagrunnur)';
        StagingConsumerTok: Label 'Memory.User.Set', Locked = true;
        WorkflowExampleTok: Label '{"steps":[{"step":10,"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT TABLE_SCHEMA, TABLE_NAME FROM INFORMATION_SCHEMA.TABLES","output":"staged"}},{"step":20,"type":"Memory.User.Set","data":{"data":[{"description":"Query result","stagingId":"@10.stagingId"}]}}]}', Locked = true;
        OutputParamLbl: Label 'inline (default) returns rows in the response; a result larger than the source Inline Result Limit (KB) is staged automatically. staged always stores the full result as one Blob Staging row and returns its stagingId. Nothing is truncated beyond maxRows.', Comment = 'is-IS=inline (sjálfgefið) skilar línum í svarinu; niðurstaða sem er stærri en Hámark beinnar niðurstöðu (KB) uppsprettunnar er sjálfkrafa vistuð í Blob Staging. staged vistar alltaf alla niðurstöðuna sem eina Blob Staging-línu og skilar stagingId hennar. Ekkert er stytt umfram maxRows.';
        StagedFieldLbl: Label 'True when the result was stored in Blob Staging (output staged, or inline above the source limit); then rows is absent. False for an inline result.', Comment = 'is-IS=Satt þegar niðurstaðan var vistuð í Blob Staging (output staged, eða inline yfir hámarki uppsprettu); þá vantar rows. Ósatt fyrir beina niðurstöðu.';
        StagingIdFieldLbl: Label 'Staged only. SystemId of the Blob Staging row in the current company, readable only by the user who ran the query. Pass it to a later step as stagingId, for example @10.stagingId in an Orchestrator playbook.', Comment = 'is-IS=Aðeins við vistun. SystemId Blob Staging-línunnar í núverandi fyrirtæki, aðeins læsileg þeim notanda sem keyrði fyrirspurnina. Sendu hana í síðara skref sem stagingId, t.d. @10.stagingId í Orchestrator-leikbók.';
        ContentTypeFieldLbl: Label 'Staged only. format json: application/json, content {"columns":[...],"rows":[...]}, the same shape as inline output, with binary columns as base64 unless blobDecoding is enabled. format raw: the type of contentType (application/json, application/xml or text/csv). format csv: text/csv.', Comment = 'is-IS=Aðeins við vistun. format json: application/json, efni {"columns":[...],"rows":[...]}, sama lögun og bein niðurstaða, með tvíundardálka sem base64 nema blobDecoding sé virkt. format raw: tegund contentType (application/json, application/xml eða text/csv). format csv: text/csv.';
        ByteSizeFieldLbl: Label 'Staged only. Size of the staged UTF-8 bytes; for raw exactly the joined text, no byte order mark or line break added.', Comment = 'is-IS=Aðeins við vistun. Stærð vistaðra UTF-8 bæta; fyrir raw nákvæmlega samskeytti textinn, án bætaraðarmerkis eða línuskila.';
        RowsFieldLbl: Label 'Inline only. Objects keyed by column name; scalar JSON types and null are preserved; binary columns are base64 unless blobDecoding is enabled.', Comment = 'is-IS=Aðeins bein niðurstaða. Hlutir með dálkaheiti sem lykil; JSON-tegundir og null haldast; tvíundardálkar eru base64 nema blobDecoding sé virkt.';
        LimitErrorWhenLbl: Label 'The result is larger than the Blob Staging limit of 25 MB (26214400 bytes). The message names the size and the limit.', Comment = 'is-IS=Niðurstaðan er stærri en 25 MB (26214400 bæta) hámark Blob Staging. Skilaboðin nefna stærðina og hámarkið.';
        AgentLimitWhenLbl: Label 'The Local SQL Agent answered HTTP 413: the result is larger than it accepts in one reply, about 8 MiB, inline or Blob alike. This is the agent''s reply limit, not a guaranteed row count. The response keeps failureStage relayStatus and failureHttpStatus 413.', Comment = 'is-IS=Local SQL Agent svaraði HTTP 413: niðurstaðan er stærri en hann tekur við í einu svari, um 8 MiB, hvort sem svarið er beint eða um Blob. Þetta er svarhámark miðlarans, ekki tryggður línufjöldi. Svarið heldur failureStage relayStatus og failureHttpStatus 413.';
        AgentLimitQueryFixLbl: Label 'Parameter maxRows. Lower maxRows, select fewer or shorter columns, or split the read into pages, then retry.', Comment = 'is-IS=Stikinn maxRows. Lækkaðu maxRows, veldu færri eða styttri dálka eða skiptu lestrinum í síður og reyndu aftur.';
        AgentLimitSchemaFixLbl: Label 'Parameter objectFilter. Narrow objectFilter so that fewer tables and views are returned, then retry.', Comment = 'is-IS=Stikinn objectFilter. Þrengdu objectFilter svo að færri töflur og yfirlit séu sótt og reyndu aftur.';
        LimitErrorFixLbl: Label 'Lower maxRows or filter the SELECT with a WHERE clause or fewer columns, then retry.', Comment = 'is-IS=Lækkaðu maxRows eða síaðu SELECT-setninguna með WHERE-skilyrði eða færri dálkum og reyndu aftur.';
        SqlStagingIdParamLbl: Label 'Blob Staging id whose UTF-8 content is the SQL text, instead of sql (send one of them, not both). Upload with Storage.Upload.Begin, Storage.Upload.Append and Storage.Upload.CommitToStaging. The same read-only SELECT rules apply. The row is used up by the call, also when the staged SQL is then refused.', Comment = 'is-IS=Blob Staging-auðkenni þar sem UTF-8 innihaldið er SQL-textinn, í stað sql (sendu annað, ekki bæði). Hladdu upp með Storage.Upload.Begin, Storage.Upload.Append og Storage.Upload.CommitToStaging. Sömu reglur um SELECT-lestur gilda. Línan nýtist upp í kallinu, einnig þegar vistaða SQL-setningunni er síðan hafnað.';
        ParametersParamLbl: Label 'Values in positional ? order: scalars, null, or a staged value {"stagingId":"<id>","as":"binary|text"}. binary (default) binds the staged bytes as a binary value; text binds the UTF-8 content as text. Each stagingId once per call; at most 4 MB (4194304 bytes) of staged input per call. Placeholder count must match. Omitted means an empty array.', Comment = 'is-IS=Gildi í röð ? stika: einföld gildi, null eða vistað gildi {"stagingId":"<id>","as":"binary|text"}. binary (sjálfgefið) bindur vistuðu bætin sem tvíundargildi; text bindur UTF-8 innihaldið sem texta. Hvert stagingId einu sinni í kalli; að hámarki 4 MB (4194304 bæti) af vistuðu inntaki í kalli. Fjöldi stika verður að passa. Sleppt þýðir tómt fylki.';
        StagedInvalidWhenLbl: Label 'Staged input has the wrong form: both sql and sqlStagingId, an id that is not a GUID, an unknown key or "as" value, or the same stagingId twice.', Comment = 'is-IS=Vistað inntak er á röngu formi: bæði sql og sqlStagingId, auðkenni sem er ekki GUID, óþekktur lykill eða "as"-gildi, eða sama stagingId tvisvar.';
        StagedInvalidFixLbl: Label 'Send sqlStagingId instead of sql, or a parameter {"stagingId":"<id>"} with an optional "as" of binary or text.', Comment = 'is-IS=Sendu sqlStagingId í stað sql, eða stika {"stagingId":"<id>"} með valfrjálsu "as" sem er binary eða text.';
        StagedMissingWhenLbl: Label 'A staged id does not exist, is already used or belongs to another user. All three cases read the same. Nothing is sent to the agent and no staged row is used up.', Comment = 'is-IS=Vistað auðkenni er ekki til, hefur þegar verið notað eða tilheyrir öðrum notanda. Öll þrjú tilvikin líta eins út. Ekkert er sent til miðlarans og engin vistuð lína nýtist upp.';
        StagedMissingFixLbl: Label 'Upload the content again with Storage.Upload.Begin, Storage.Upload.Append and Storage.Upload.CommitToStaging, then retry with the new stagingId.', Comment = 'is-IS=Hladdu efninu upp aftur með Storage.Upload.Begin, Storage.Upload.Append og Storage.Upload.CommitToStaging og reyndu aftur með nýja stagingId.';
        StagedLimitWhenLbl: Label 'The staged input of the call is larger than 4 MB (4194304 bytes). The message names the size and the limit. The staged rows were used up by the call.', Comment = 'is-IS=Vistað inntak kallsins er stærra en 4 MB (4194304 bæti). Skilaboðin nefna stærðina og hámarkið. Vistuðu línurnar nýttust upp í kallinu.';
        StagedLimitFixLbl: Label 'Send smaller staged content, for example a shorter value or SQL text, then retry.', Comment = 'is-IS=Sendu minna vistað efni, til dæmis styttra gildi eða SQL-texta, og reyndu aftur.';
        ScanBudgetWhenLbl: Label 'Parameter sql: the text in the result (column names, cell text, decoded text and database information) is more than 20,000,000 characters, too large to check for stored connection secrets within the time limit. A relay key or blob secret saved before Bifrost ODBC 28.0.0 is checked more slowly and lowers this limit; set it again on its card. Decoded binary cells (kind binary) do not count. Nothing is staged.', Locked = true;
        LegacyBudgetWhenLbl: Label 'Parameter sql: the result is too large to check within the time limit for a secret that an earlier version stored as SecretText (a relay key, Blob credential or connection string saved before Bifrost ODBC 28.0.0). The message says so. Nothing is staged and no secret, length or value is named.', Locked = true;
        LegacyBudgetFixLbl: Label 'Save the secret again on each card the next step names, in this order: ODBC Relay Connection (relay key), ODBC Blob Container (Blob credential), ODBC Source (connection string); then retry.', Locked = true;
        ScanBudgetFixLbl: Label 'Narrow the columns or lower maxRows, or use blobDecoding for binary columns, then retry.', Locked = true;
        StagedInputExampleLbl: Label 'Bind a staged value as a binary parameter (workflow: step 10 stages the value, step 20 passes @10.stagingId)', Comment = 'is-IS=Binda vistað gildi sem tvíundarstika (verkflæði: skref 10 vistar gildið, skref 20 sendir @10.stagingId)';
        StagedSqlExampleLbl: Label 'Run SQL text from Blob Staging (workflow: step 10 stages the SQL text, step 20 passes @10.stagingId)', Comment = 'is-IS=Keyra SQL-texta úr Blob Staging (verkflæði: skref 10 vistar SQL-textann, skref 20 sendir @10.stagingId)';
        RawExampleLbl: Label 'Stage a FOR JSON document byte for byte', Comment = 'is-IS=Vista FOR JSON-skjal bæti fyrir bæti';
        FormatParamLbl: Label 'Staged output only. json (default) stores {"columns":[...],"rows":[...]} as today. raw stores the single text column of the result, all rows joined in result order (the pieces SQL Server splits FOR JSON, FOR XML or STRING_AGG into), as UTF-8 bytes with nothing added; it needs exactly one column and text cells only (no NULL, number, boolean or decoded binary object), and refuses a result that contains a stored connection secret instead of altering it. csv stores RFC 4180 UTF-8 CSV with a header row of column names, CRLF after every record, strings as sent (ISO dates pass through unchanged), invariant numbers, true/false, NULL and empty text as an empty field; an object or array cell is refused. raw and csv need output staged.', Comment = 'is-IS=Aðeins vistað úttak. json (sjálfgefið) vistar {"columns":[...],"rows":[...]} eins og áður. raw vistar einn textadálk niðurstöðunnar, allar línur samskeyttar í röð niðurstöðunnar (hlutana sem SQL Server skiptir FOR JSON, FOR XML eða STRING_AGG í), sem UTF-8 bæti án viðbóta; það krefst nákvæmlega eins dálks og eingöngu textahólfa (engin NULL, tala, sanngildi eða afkóðaður tvíundarhlutur), og hafnar niðurstöðu sem inniheldur vistað tengileyndarmál í stað þess að breyta henni. csv vistar RFC 4180 UTF-8 CSV með hauslínu dálkaheita, CRLF eftir hverja færslu, strengi eins og þeir berast (ISO-dagsetningar óbreyttar), tölur á óháðu sniði, true/false, NULL og tóman texta sem tómt svæði; hólfi með hlut eða fylki er hafnað. raw og csv þurfa output staged.';
        ContentTypeParamLbl: Label 'Required with format raw and refused otherwise: json, xml or csv. Sets the staged content type (application/json, application/xml, text/csv) and the file name <source>-<yyyyMMddHHmmss>.<json|xml|csv>.', Comment = 'is-IS=Skylda með format raw og hafnað annars: json, xml eða csv. Ákveður efnistegund vistunar (application/json, application/xml, text/csv) og skráarheitið <source>-<yyyyMMddHHmmss>.<json|xml|csv>.';
        FailOnTruncateParamLbl: Label 'Default false. true refuses a truncated result with LimitExceeded and stages nothing, so a partial import is never mistaken for a complete one. A result is truncated only when rows were left out: a row beyond maxRows or the source Row Cap existed, or the agent reported truncated. Exactly the cap without the agent flag is complete. Limits per call: about 4 MiB of rows from the agent, 25 MB staged, Row Cap rows.', Comment = 'is-IS=Sjálfgefið false. true hafnar styttri niðurstöðu með LimitExceeded og vistar ekkert, svo að hlutainnlestur sé aldrei tekinn fyrir heilan. Niðurstaða er stytt aðeins þegar línum var sleppt: lína umfram maxRows eða línuhámark uppsprettu var til, eða miðlarinn tilkynnti truncated. Nákvæmlega hámarkið án merkis miðlarans er heil niðurstaða. Hámörk í hverju kalli: um 4 MiB af línum frá miðlaranum, 25 MB vistað, línuhámark uppsprettu.';
        FormatFieldLbl: Label 'Staged raw or csv only. The format that was staged.', Comment = 'is-IS=Aðeins vistað raw eða csv. Sniðið sem var vistað.';
        FormatInvalidWhenLbl: Label 'format is not json, raw or csv; raw or csv without output staged; contentType missing or unknown with raw, or sent with another format; failOnTruncate not a boolean; or format raw with a result that does not have exactly one column.', Comment = 'is-IS=format er ekki json, raw eða csv; raw eða csv án output staged; contentType vantar eða er óþekkt með raw, eða sent með öðru sniði; failOnTruncate er ekki sanngildi; eða format raw með niðurstöðu sem hefur ekki nákvæmlega einn dálk.';
        FormatInvalidFixLbl: Label 'Send "output":"staged" with format raw or csv, contentType json, xml or csv only with raw, and select exactly one text column for raw.', Comment = 'is-IS=Sendu "output":"staged" með format raw eða csv, contentType json, xml eða csv aðeins með raw, og veldu nákvæmlega einn textadálk fyrir raw.';
        TruncatedWhenLbl: Label 'failOnTruncate is true and rows were left out. Parameter maxRows when sent, otherwise Row Cap. The message names the cause and the effective cap. Nothing is staged.', Comment = 'is-IS=failOnTruncate er true og línum var sleppt. Stikinn maxRows ef hann var sendur, annars Row Cap. Skilaboðin nefna orsökina og virka hámarkið. Ekkert er vistað.';
        TruncatedFixLbl: Label 'Filter the SELECT, lower the volume or raise the source Row Cap, then retry.', Comment = 'is-IS=Síaðu SELECT-setninguna, minnkaðu magnið eða hækkaðu línuhámark uppsprettunnar og reyndu aftur.';
        DocumentCellWhenLbl: Label 'format raw: a NULL or non-text piece, or a stored connection secret in the result. format csv: an object or array cell; the message names the column. Nothing is staged.', Comment = 'is-IS=format raw: NULL eða hluti sem er ekki texti, eða vistað tengileyndarmál í niðurstöðunni. format csv: hólf með hlut eða fylki; skilaboðin nefna dálkinn. Ekkert er vistað.';
        DocumentCellFixLbl: Label 'CAST or CONVERT the column to text in the SELECT, or send blobDecoding {"mode":"none"} to receive base64 text, then retry.', Comment = 'is-IS=Breyttu dálkinum í texta með CAST eða CONVERT í SELECT-setningunni, eða sendu blobDecoding {"mode":"none"} til að fá base64-texta, og reyndu aftur.';
        PageKeyParamLbl: Label 'Reads a large result page by page in one call and stages it as one CSV file with one header row. An object with exactly two fields: {"column":"Id","parameter":1}. column is the key column, named exactly as in the result. parameter is the position, counted from 1, of the key value in parameters; send a start value below the first key, as text or a whole number, not as staged input. The SQL must have one key column in the SELECT, WHERE <column> > ? and ORDER BY <column> ascending. The key must be unique, never empty and never changed; a whole-number key is the safe choice. Text keys work too, GUID included, for example [$systemId] in a Business Central table. Decimal, date (also text written as a date), boolean and binary keys are refused; a raw binary column arrives as Base64 text and must not be used. Needs output staged and format csv. maxRows is then the size of each page, and Row Cap limits each page, not the total; the file may be at most 25 MB. Do not use TOP, LIMIT or FETCH in the SQL: they end the read early. failOnTruncate has no effect, because a paged read is either complete or refused.', Locked = true;
        PagesFieldLbl: Label 'Only with pageKey. Number of pages read, one agent call each. 1 when the result has no rows.', Locked = true;
        LastKeyFieldLbl: Label 'Only with pageKey, and only when rows were read. The key of the last row, a number or text. Stored connection secrets are redacted as in cells.', Locked = true;
        KeyOrderFieldLbl: Label 'Only with pageKey. true for a whole-number key: every key was checked to be greater than the key before it. false for a text or GUID key, and when no rows were read: Business Central does not know how the source sorts text, so the order was not checked. A wrong sort can then leave rows out without an error. Check ORDER BY and compare rowCount with a COUNT in the source.', Locked = true;
        PageKeyInvalidWhenLbl: Label 'Parameter pageKey: output is not staged, format is not csv, the SQL has no ORDER BY at its top level, the object has other fields than column and parameter, or parameter does not point to a text or whole-number value in parameters. Staged input cannot be the key value. Nothing is sent to the agent.', Locked = true;
        PageKeyInvalidFixLbl: Label 'Send "output":"staged","format":"csv", a SELECT with WHERE <column> > ? ORDER BY <column>, and "pageKey":{"column":"<column>","parameter":1}.', Locked = true;
        PageKeyRefusedWhenLbl: Label 'Parameter pageKey: the key column is not in the result, a key is empty, was already read or has an unsupported type, a whole-number key is not greater than the key before it, a page has other columns than the first page, or the agent reported more rows but returned none. The message names the page. When a page fails for any other reason, the error is the same as without pageKey and also names the page. Nothing is staged.', Locked = true;
        PageKeyRefusedFixLbl: Label 'Use one unique column that is never empty, name the columns in the SELECT, start with WHERE <column> > ? and sort ascending with ORDER BY <column>, then retry.', Locked = true;
        PagedLimitWhenLbl: Label 'With pageKey: the file passed 25 MB (26214400 bytes). The read stops at that page and nothing is staged.', Locked = true;
        PagedLimitFixLbl: Label 'Select fewer columns, or split the read into several calls with an upper limit on the key. Use Origo Data Migration for whole tables.', Locked = true;
        PagedNotesLbl: Label 'Paged reads (pageKey): the pages are not a picture of one moment. Each page is its own connection and transaction, so rows that change, arrive or disappear during the read can make totals and lines disagree. For figures that must agree, filter on closed data, such as a posted period, or put an upper limit on the key. The caller must sort by the key; Business Central can check that only for whole numbers. The source Timeout applies to each page, so the whole read has no time limit of its own and can take longer than the caller waits. If no answer arrives, treat the read as not done: no stagingId was received. It changes nothing in the source, so it can be sent again; a file may have been staged without the caller knowing its id, and it is then not used. Split a long read with an upper limit on the key, or run it in a background playbook. The secret check applies to each page. To import the file, send its stagingId to DataExchange.Import.Run (Bifrost Attachments). Use Origo Data Migration instead for whole tables, for history or for more than 25 MB.', Locked = true;
        PagedExampleLbl: Label 'Read a large result in pages (Items and its columns are placeholders)', Locked = true;
        PagedRequestTok: Label '{"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT Id, Name FROM Items WHERE Id > ? ORDER BY Id","parameters":[0],"pageKey":{"column":"Id","parameter":1},"maxRows":2500,"output":"staged","format":"csv"}}', Locked = true;
        PagedResponseTok: Label '{"status":"Success","staged":true,"stagingId":"7a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d","format":"csv","rowCount":6200,"columns":["Id","Name"],"contentType":"text/csv","byteSize":214310,"truncated":false,"pages":3,"lastKey":6200,"keyOrderVerified":true}', Locked = true;
        StagedExampleLbl: Label 'Stage a large result', Comment = 'is-IS=Vista stóra niðurstöðu';
        WorkflowQueryStepLbl: Label 'Step 10: run the query with output staged. Set Result Log Paths to stagingId>stagingId so step 20 can read @10.stagingId.', Comment = 'is-IS=Skref 10: keyrðu fyrirspurnina með output staged. Stilltu Niðurstöðuskráningarslóðir á stagingId>stagingId svo skref 20 geti lesið @10.stagingId.';
        WorkflowConsumerStepLbl: Label 'Step 20: pass "stagingId": "@10.stagingId" to any type that takes a stagingId, for example to store the result as a memory.', Comment = 'is-IS=Skref 20: sendu "stagingId": "@10.stagingId" í hvaða tegund sem tekur stagingId, t.d. til að vista niðurstöðuna sem minni.';
        WorkflowTextLbl: Label 'Add the Success condition status Equals Success to both steps. Orchestrator playbooks run every step as the same user and company, so a later step can read the staged row without extra code. The row is used up when a consumer takes it; unused rows are removed by the Foundation Blob Staging retention policy.', Comment = 'is-IS=Bættu árangursskilyrðinu status Equals Success við bæði skrefin. Orchestrator-leikbækur keyra hvert skref sem sami notandi og fyrirtæki, svo síðara skref getur lesið vistuðu línuna án aukakóða. Línan er notuð upp þegar viðtakandi tekur hana; ónotaðar línur eru fjarlægðar af varðveislustefnu Blob Staging í Foundation.';
        TelemetryLbl: Label 'Query.Run and Schema.Get return responseTransport (inline/blob) and blobCleanup (none/deleted/failed), including staged query results. These describe the agent reply path and temporary transport blob cleanup, independently of output staging. A failed delete remains an error response with blobCleanup=failed. A failed read adds failureStage: relaySend, relayStatus, replyUnreadable, agentError, agentVersion, invalidResponse or bcProcessing. relayStatus also returns failureHttpStatus, the HTTP status number only. Telemetry ODBC-0001 and OnCallCompleted record the same states. No agent text, relay body, SQL, URL, file id or secret is returned.', Comment = 'is-IS=Query.Run og Schema.Get skila responseTransport (inline/blob) og blobCleanup (none/deleted/failed), einnig þegar fyrirspurnarniðurstaða er vistuð. Reitirnir lýsa svarsleið miðlarans og hreinsun tímabundinna blob-gagna í flutningi, óháð vistun niðurstöðu. Misheppnuð eyðing skilar áfram villusvari með blobCleanup=failed. Misheppnaður lestur bætir við failureStage: relaySend, relayStatus, replyUnreadable, agentError, agentVersion, invalidResponse eða bcProcessing. relayStatus skilar einnig failureHttpStatus, aðeins HTTP-stöðutölunni. Fjarmælingar ODBC-0001 og OnCallCompleted skrá sömu stöður. Engum texta frá miðlara, relay-svari, SQL, vefslóð, skráarauðkenni eða leyndarmáli er skilað.';
        NotesLbl: Label 'Submit to POST /queues. Foundation meters every call. ODBC.Query.Run never writes. Writes use a released mapping. Use positional ? parameters; never concatenate values into SQL. Responses redact stored connection secrets. Source.Test caches public identity. Licence-path checks are performed before release.', Comment = 'is-IS=Sendu á POST /queues. Foundation mælir hvert kall. ODBC.Query.Run skrifar aldrei. Skrif fara um útgefna skrifvörpun. Notaðu stika í röð með ?; aldrei skeyta gildum inn í SQL. Svör fela geymd tengileyndarmál. Source.Test vistar opinbert auðkenni. Leyfisleiðir eru prófaðar fyrir útgáfu.';
}
