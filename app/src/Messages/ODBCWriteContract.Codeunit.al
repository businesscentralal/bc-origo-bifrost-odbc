namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;

/// <summary>Contract chapters of ODBC.WriteMapping.List and ODBC.Write.Preview. Help chapters are English-only.</summary>
codeunit 73741294 "ODBC Write Contract ori"
{
    Access = Internal;

    var
        PreviewExampleTok: Label '{"type":"ODBC.Write.Preview","data":{"mapping":"XDEMO","filter":"WHERE(No.=FILTER(10000..20000))"}}', Locked = true;
        PreviewAnswerTok: Label '{"status":"Success","previewId":"6f1c2a7e-0b4d-4e8a-9c3f-1d2e3f4a5b6c","mapping":"XDEMO","mappingVersion":1,"rowCount":2,"batchCount":1,"leftOutCount":0,"leftOutReasons":[],"leftOut":[],"sample":[{"systemId":"11111111-1111-4111-8111-111111111111","values":{"No":"10000","Name":"Adatum"}}],"writesEnabled":true}', Locked = true;
        ListAnswerTok: Label '{"status":"Success","mappings":[{"code":"XDEMO","description":"Customers","sourceTableId":18,"sourceTableName":"Customer","hasFilter":false,"externalSchema":"dbo","externalTable":"Customer","columns":[{"fieldNo":1,"fieldName":"No.","column":"No","key":true,"filterable":true}],"rowCap":1000,"rowsPerBatch":100,"version":1,"writesEnabled":true}]}', Locked = true;
        ListTitleTxt: Label 'List released write mappings', Comment = 'is-IS=Sýna útgefnar skrifvarpanir';
        PreviewTitleTxt: Label 'Preview a write. XDEMO is a placeholder: use a code from ODBC.WriteMapping.List', Comment = 'is-IS=Forskoða skrif. XDEMO er staðgengill: notaðu kóða úr ODBC.WriteMapping.List';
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
        Result.Add('dataRequired', MessageType = MessageType::"ODBC.Write.Preview");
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

    /// <summary>Declares the response.</summary>
    procedure Response(MessageType: Enum "Message Type ori") Result: JsonObject
    var
        Contracts: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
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
        if MessageType = MessageType::"ODBC.Write.Preview" then
            Result.Add(Contracts.Example(PreviewTitleTxt, PreviewExampleTok, PreviewAnswerTok))
        else
            Result.Add(Contracts.Example(ListTitleTxt, '{"type":"ODBC.WriteMapping.List","data":{}}', ListAnswerTok));
    end;

    /// <summary>Returns the notes.</summary>
    procedure Notes(): Text
    begin
        exit(NotesTxt);
    end;
}
