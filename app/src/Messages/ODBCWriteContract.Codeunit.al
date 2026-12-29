namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;

/// <summary>Contract chapters of the five ODBC write types. Help chapters are English-only.</summary>
codeunit 73741294 "ODBC Write Contract ori"
{
    Access = Internal;

    var
        PreviewExampleTok: Label '{"type":"ODBC.Write.Preview","data":{"mapping":"XDEMO","filter":"WHERE(No.=FILTER(10000..20000))"}}', Locked = true;
        PreviewAnswerTok: Label '{"status":"Success","previewId":"6f1c2a7e-0b4d-4e8a-9c3f-1d2e3f4a5b6c","mapping":"XDEMO","mappingVersion":1,"rowCount":2,"batchCount":1,"leftOutCount":0,"leftOutReasons":[],"leftOut":[],"sample":[{"systemId":"11111111-1111-4111-8111-111111111111","values":{"No":"10000","Name":"Adatum"}}],"writesEnabled":true}', Locked = true;
        ListAnswerTok: Label '{"status":"Success","mappings":[{"code":"XDEMO","description":"Customers","sourceTableId":18,"sourceTableName":"Customer","hasFilter":false,"externalSchema":"dbo","externalTable":"Customer","columns":[{"fieldNo":1,"fieldName":"No.","column":"No","key":true,"filterable":true}],"rowCap":1000,"rowsPerBatch":100,"version":1,"writesEnabled":true}]}', Locked = true;
        ListTitleTxt: Label 'List released write mappings', Comment = 'is-IS=Sýna útgefnar skrifvarpanir';
        PreviewTitleTxt: Label 'Preview a write. XDEMO is a placeholder: use a code from ODBC.WriteMapping.List', Comment = 'is-IS=Forskoða skrif. XDEMO er staðgengill: notaðu kóða úr ODBC.WriteMapping.List';
        RunTitleTxt: Label 'Send the previewed rows. Use previewId and rowCount of your own preview', Comment = 'is-IS=Senda forskoðuðu línurnar. Notaðu previewId og rowCount úr eigin forskoðun';
        GetTitleTxt: Label 'Read the status of a write run', Comment = 'is-IS=Lesa stöðu skrifkeyrslu';
        ResumeTitleTxt: Label 'Resume a run. expectedCount is remainingCount of the run', Comment = 'is-IS=Halda áfram með keyrslu. expectedCount er remainingCount keyrslunnar';
        RunExampleTok: Label '{"type":"ODBC.Write.Run","data":{"previewId":"6f1c2a7e-0b4d-4e8a-9c3f-1d2e3f4a5b6c","expectedCount":2}}', Locked = true;
        GetExampleTok: Label '{"type":"ODBC.WriteRun.Get","data":{"runId":"6f1c2a7e-0b4d-4e8a-9c3f-1d2e3f4a5b6c"}}', Locked = true;
        ResumeExampleTok: Label '{"type":"ODBC.WriteRun.Resume","data":{"runId":"6f1c2a7e-0b4d-4e8a-9c3f-1d2e3f4a5b6c","expectedCount":2}}', Locked = true;
        RunAnswerTok: Label '{"status":"Success","runId":"6f1c2a7e-0b4d-4e8a-9c3f-1d2e3f4a5b6c","runStatus":"Completed","remainingCount":0,"needsAttentionCount":0}', Locked = true;
        GetAnswerTok: Label '{"status":"Success","runId":"6f1c2a7e-0b4d-4e8a-9c3f-1d2e3f4a5b6c","runStatus":"Completed","remainingCount":0,"needsAttentionCount":0,"mapping":"XDEMO","mappingVersion":1,"expectedCount":2,"confirmedRows":2,"batchCount":1,"batches":[{"batchNo":1,"status":"Confirmed","rowCount":2,"attempts":1,"affectedRows":2,"failureStage":"","stopReason":""}]}', Locked = true;
        WriteNotesTxt: Label 'Needs the permission set BIFROST ODBCWrt ori. Writes only through a released mapping; no parameter holds SQL, a table or a column, and nothing is deleted. A playbook step needs Commit After Step and the Success condition status Equals Success.', Locked = true;
        SendNoteTxt: Label ' Without expectedCount nothing is sent. The external table is never read during or after a run. The run stops at the first batch that the agent does not answer with success; that batch becomes Unknown and is never sent again by the run. Until retryAfter nothing is sent to the same external table. A new preview and run of the same records adds no row twice, because rows are updated by key.', Locked = true;
        GetNoteTxt: Label 'Needs the permission set BIFROST ODBCWrt ori. Reads the run and its batches; nothing is sent.', Locked = true;
        NotesTxt: Label 'Needs the permission set BIFROST ODBCWrt ori. Nothing is sent to the external database. Unknown parameters are refused, so sql, table and columns are never accepted.', Locked = true;

    /// <summary>Declares the queue envelope.</summary>
    procedure Envelope(MessageType: Enum "Message Type ori") Result: JsonObject
    var
        Subject: JsonObject;
        Forms: JsonArray;
    begin
        Subject.Add('use', 'notUsed');
        Subject.Add('forms', Forms);
        Result.Add('subject', Subject);
        Result.Add('dataRequired', MessageType <> MessageType::"ODBC.WriteMapping.List");
        Result.Add('version', '1.0');
        Result.Add('contentType', 'text/json');
        Result.Add('endpoint', 'POST /queues');
    end;

    /// <summary>Declares input values under data.</summary>
    procedure PreviewParameters() Result: JsonArray
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
    begin
        Result.Add(Contracts.Parameter('mapping', 'string', true, 'Code of a released write mapping, at most 20 characters. Use ODBC.WriteMapping.List.'));
        Result.Add(Contracts.Parameter('filter', 'string', false, 'Table view such as WHERE(No.=FILTER(10000..20000)), on fields the mapping marks as filterable, at most 2,048 characters and without SORTING or ORDER. It can only narrow the filter of the mapping.'));
        Result.Add(Contracts.Parameter('systemIds', 'array', false, 'Record SystemId strings. They can only narrow; at most the row cap of the mapping. An empty array selects nothing. Objects, invalid IDs, duplicates and IDs outside the filters refuse the call.'));
    end;

    /// <summary>Declares the input values of Write.Run.</summary>
    procedure RunParameters() Result: JsonArray
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
    begin
        Result.Add(Contracts.Parameter('previewId', 'string', true, 'previewId of your own ODBC.Write.Preview, at most 30 minutes old and not used before.'));
        Result.Add(Contracts.Parameter('expectedCount', 'integer', true, 'rowCount of the preview. Always required. Nothing is sent when the count taken now differs.'));
    end;

    /// <summary>Declares the input values of WriteRun.Get.</summary>
    procedure GetRunParameters() Result: JsonArray
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
    begin
        Result.Add(Contracts.Parameter('runId', 'string', true, 'ID of the run. It is the previewId of the preview that was run.'));
    end;

    /// <summary>Declares the input values of WriteRun.Resume.</summary>
    procedure ResumeParameters() Result: JsonArray
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
    begin
        Result := GetRunParameters();
        Result.Add(Contracts.Parameter('expectedCount', 'integer', true, 'remainingCount of the run, also 0. Resume never sends more rows than this.'));
    end;

    local procedure RunResponse(MessageType: Enum "Message Type ori") Result: JsonObject
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        if MessageType = MessageType::"ODBC.WriteRun.Get" then
            Fields.Add(Contracts.ResponseField('status', 'string', 'Success whenever the run is found, else Error.'))
        else
            Fields.Add(Contracts.ResponseField('status', 'string', 'Success only when every batch is confirmed. Otherwise Error with code, error and nextStep.'));
        Fields.Add(Contracts.ResponseField('runId', 'string', 'ID of the run, the same as previewId.'));
        Fields.Add(Contracts.ResponseField('runStatus', 'string', 'Previewed, Running, Completed or Unknown. Running: at least one batch is Pending or Sent. Unknown: nothing is left to send and at least one batch is Unknown.'));
        Fields.Add(Contracts.ResponseField('remainingCount', 'integer', 'Rows in Pending batches. ODBC.WriteRun.Resume sends these.'));
        Fields.Add(Contracts.ResponseField('needsAttentionCount', 'integer', 'Rows in Unknown batches, also in a batch that is still Sent after its wait. This run never sends them again; a new preview and run does.'));
        if MessageType = MessageType::"ODBC.WriteRun.Get" then
            Fields.Add(Contracts.ResponseField('batches', 'array', 'batchNo, status (Pending, Sent, Confirmed or Unknown), rowCount, attempts, sentAt, settledAt, affectedRows (information only), failureStage and stopReason. The answer also has mapping, mappingVersion, expectedCount, confirmedRows, batchCount, previewedAt and startedAt. The filter is not returned.'))
        else begin
            Fields.Add(Contracts.ResponseField('waiting', 'boolean', 'Present and true when an earlier batch to the same external table may still be writing, so nothing can be sent yet.'));
            Fields.Add(Contracts.ResponseField('retryAfter', 'string', 'UTC time after which this table can be written to again.'));
        end;
        Result.Add('contentType', 'text/json');
        Result.Add('fields', Fields);
        Result.Add('whenEmpty', 'A run without rows is Completed with remainingCount 0.');
    end;

    /// <summary>Declares the response.</summary>
    procedure Response(MessageType: Enum "Message Type ori") Result: JsonObject
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        if not (MessageType in [MessageType::"ODBC.Write.Preview", MessageType::"ODBC.WriteMapping.List"]) then
            exit(RunResponse(MessageType));
        Fields.Add(Contracts.ResponseField('status', 'string', 'Success or Error.'));
        if MessageType = MessageType::"ODBC.Write.Preview" then begin
            Fields.Add(Contracts.ResponseField('previewId', 'string', 'Identifies the stored preview.'));
            Fields.Add(Contracts.ResponseField('mapping', 'string', 'Code of the mapping.'));
            Fields.Add(Contracts.ResponseField('mappingVersion', 'integer', 'Released version of the mapping.'));
            Fields.Add(Contracts.ResponseField('rowCount', 'integer', 'Records that can be sent. Only these are stored for a run.'));
            Fields.Add(Contracts.ResponseField('batchCount', 'integer', 'Batches for these records as they are now.'));
            Fields.Add(Contracts.ResponseField('leftOutCount', 'integer', 'Selected records that cannot be sent.'));
            Fields.Add(Contracts.ResponseField('leftOutReasons', 'array', 'reason and count, one per reason.'));
            Fields.Add(Contracts.ResponseField('leftOut', 'array', 'The first 50 left out records: systemId and reasons, without field values.'));
            Fields.Add(Contracts.ResponseField('sample', 'array', 'The first 5 sendable records in primary key order: systemId and values under the external column names, in the form they are sent. The values are not stored.'));
            Fields.Add(Contracts.ResponseField('writesEnabled', 'boolean', 'False when writes are switched off on the source. A run refuses then.'));
        end else
            Fields.Add(Contracts.ResponseField('mappings', 'array', 'Released mappings: code, description, sourceTableId, sourceTableName, hasFilter, externalSchema, externalTable, columns (fieldNo, fieldName, column, key, filterable), rowCap, rowsPerBatch, version and writesEnabled.'));
        Result.Add('contentType', 'text/json');
        Result.Add('fields', Fields);
        if MessageType = MessageType::"ODBC.Write.Preview" then
            Result.Add('whenEmpty', 'Success with rowCount 0, a previewId and empty arrays.')
        else
            Result.Add('whenEmpty', 'Success with an empty array.');
    end;

    /// <summary>Declares typed errors and actionable recovery.</summary>
    procedure Errors(MessageType: Enum "Message Type ori") Result: JsonArray
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
    begin
        Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::PermissionDenied, 'The user may not use write mappings, or may not read the table or a field that the mapping or filter uses.', 'Assign BIFROST ODBCWrt ori and read access.'));
        Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::InvalidParameter, 'A parameter is not accepted or its value is invalid.', 'Follow the parameters chapter.'));
        if MessageType in [MessageType::"ODBC.Write.Run", MessageType::"ODBC.WriteRun.Get", MessageType::"ODBC.WriteRun.Resume"] then begin
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::MissingParameter, 'A required parameter is missing, also expectedCount.', 'Follow the parameters chapter.'));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::InvalidParameterFormat, 'An ID or expectedCount has the wrong form.', 'Follow the parameters chapter.'));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::RecordNotFound, 'The preview or run does not exist.', 'Make a new preview.'));
            if MessageType = MessageType::"ODBC.WriteRun.Get" then
                exit;
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::PreconditionFailed, 'Omit Commit, setup mode, a used or old preview, a changed mapping, a source that may not write, another run that may still be writing to the same table, or a batch that cannot be made ready.', 'Follow nextStep. With waiting true, call again after retryAfter.'));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::ConfirmationMismatch, 'expectedCount does not match. Nothing was sent.', 'Run: make a new preview. Resume: send remainingCount.'));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::Retryable, 'The run stopped with unsent rows or an unknown outcome. The answer has the run fields.', 'Follow nextStep: ODBC.WriteRun.Resume for unsent rows, or a new preview and run for rows with an unknown outcome.'));
            if MessageType = MessageType::"ODBC.Write.Run" then
                Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::LimitExceeded, 'The preview holds more records than the row cap.', 'Make a narrower preview.'));
            exit;
        end;
        if MessageType <> MessageType::"ODBC.Write.Preview" then
            exit;
        Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::MissingParameter, 'mapping is missing.', 'Send data.mapping from ODBC.WriteMapping.List.'));
        Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::InvalidParameterFormat, 'mapping or filter is not text, or systemIds is not an array of ID strings.', 'Follow the parameters chapter.'));
        Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::RecordNotFound, 'The mapping does not exist.', 'Use ODBC.WriteMapping.List.'));
        Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::PreconditionFailed, 'The mapping is not released or no longer fits its table, its source is blocked or not a write source, or setup mode is active.', 'Correct the setup or end setup mode, then preview again.'));
        Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::LimitExceeded, 'More records are selected than the row cap of the mapping. No preview is stored.', 'Narrow the selection with filter or systemIds.'));
    end;

    /// <summary>Declares what the call changes.</summary>
    procedure Effect(MessageType: Enum "Message Type ori") Result: JsonObject
    begin
        if MessageType in [MessageType::"ODBC.Write.Run", MessageType::"ODBC.WriteRun.Resume"] then begin
            Result.Add('effect', 'write');
            Result.Add('changes', 'Adds or updates rows in the external table of the released mapping and records the run in Business Central. It commits after every batch and deletes nothing.');
            Result.Add('idempotent', false);
            Result.Add('permissionSet', 'BIFROST ODBCWrt ori');
            exit;
        end;
        Result.Add('effect', 'read');
        if MessageType = MessageType::"ODBC.Write.Preview" then begin
            Result.Add('changes', 'Stores the preview in Business Central: one write run with status Previewed and the IDs of its records. No business data, mapping or setup changes and nothing is sent to the external database. A refused call stores nothing.');
            Result.Add('idempotent', false);
        end else begin
            Result.Add('changes', 'No changes.');
            Result.Add('idempotent', true);
        end;
        Result.Add('permissionSet', 'BIFROST ODBCWrt ori');
    end;

    /// <summary>Provides fictitious, executable queue examples.</summary>
    procedure Examples(MessageType: Enum "Message Type ori") Result: JsonArray
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
    begin
        case MessageType of
            MessageType::"ODBC.Write.Preview":
                Result.Add(Contracts.Example(PreviewTitleTxt, PreviewExampleTok, PreviewAnswerTok));
            MessageType::"ODBC.Write.Run":
                Result.Add(Contracts.Example(RunTitleTxt, RunExampleTok, RunAnswerTok));
            MessageType::"ODBC.WriteRun.Get":
                Result.Add(Contracts.Example(GetTitleTxt, GetExampleTok, GetAnswerTok));
            MessageType::"ODBC.WriteRun.Resume":
                Result.Add(Contracts.Example(ResumeTitleTxt, ResumeExampleTok, RunAnswerTok));
            else
                Result.Add(Contracts.Example(ListTitleTxt, '{"type":"ODBC.WriteMapping.List","data":{}}', ListAnswerTok));
        end;
    end;

    /// <summary>Returns the notes of the run types.</summary>
    procedure WriteNotes(): Text
    begin
        exit(WriteNotesTxt + SendNoteTxt);
    end;

    /// <summary>The notes of WriteRun.Get, which sends nothing.</summary>
    procedure GetNotes(): Text
    begin
        exit(GetNoteTxt);
    end;

    /// <summary>Returns the notes.</summary>
    procedure Notes(): Text
    begin
        exit(NotesTxt);
    end;
}
