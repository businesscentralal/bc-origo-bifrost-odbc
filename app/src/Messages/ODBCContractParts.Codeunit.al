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
                    Children.Add(Contracts.ResponseField('readOnly', 'boolean', 'Configured source policy. Agent queries send readOnly=true; for alias sources readOnly=true is sealed inside the v2 payload (Local SQL Agent 1.0.53 or later).'));
                    Children.Add(Contracts.ResponseField('blocked', 'boolean', 'Blocked sources are listed but cannot be called.'));
                    Children.Add(Contracts.ResponseField('databaseInfo', 'object', DatabaseInfoLbl));
                    ResponseField := Contracts.ResponseField('sources', 'array', 'Configured sources only; never connection strings, DSNs, relay/blob details or keys.');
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
                    Fields.Add(Contracts.ResponseField('columns', 'array', 'Column names in reader order, also present for an empty result.'));
                    Fields.Add(Contracts.ResponseField('rows', 'array', RowsFieldLbl));
                    Fields.Add(Contracts.ResponseField('rowCount', 'integer', 'Retained rows, no greater than maxRows or source Row Cap.'));
                    Fields.Add(Contracts.ResponseField('truncated', 'boolean', 'True when the agent or BC omitted rows.'));
                end;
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
        if MessageType <> MessageType::"ODBC.Source.List" then begin
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::MissingParameter, 'source is missing.', 'Send data.source from ODBC.Source.List.'));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::InvalidParameterFormat, 'source is not text.', 'Send a source code as a JSON string.'));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::RecordNotFound, 'The source does not exist.', 'Use ODBC.Source.List and choose an existing code.'));
        end;
        Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::InvalidParameter, 'A parameter, SQL statement, placeholder count or row limit is invalid.', 'Follow the parameters chapter; use one SELECT and a positive maxRows no greater than Row Cap.'));
        if MessageType = MessageType::"ODBC.Query.Run" then begin
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::LimitExceeded, LimitErrorWhenLbl, LimitErrorFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::InvalidParameter, StagedInvalidWhenLbl, StagedInvalidFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::RecordNotFound, StagedMissingWhenLbl, StagedMissingFixLbl));
            Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::LimitExceeded, StagedLimitWhenLbl, StagedLimitFixLbl));
        end;
        Result.Add(Contracts.ErrorEntry(Enum::"Bifrost Error Code ori"::PreconditionFailed, 'Source blocked, invalid setup, agent unavailable or malformed agent result.', 'Ask an administrator to check source setup and agent availability, then retry.'));
    end;

    /// <summary>Declares read-only source behavior and the identity cache.</summary>
    procedure Effect(MessageType: Enum "Message Type ori") Result: JsonObject
    begin
        Result.Add('effect', 'read');
        case MessageType of
            MessageType::"ODBC.Source.Test":
                Result.Add('changes', 'Caches redacted driver and DBMS identity in BC. Never changes the ODBC database.');
            MessageType::"ODBC.Query.Run":
                Result.Add('changes', 'No database writes. Every query sends readOnly=true; for alias sources readOnly=true is sealed inside the v2 payload with the row cap, timeout, parameters and blobDecoding (Local SQL Agent 1.0.53 or later). Staged input (sqlStagingId or a stagingId parameter) is used up by the call.');
            MessageType::"ODBC.Schema.Get":
                Result.Add('changes', 'No database writes. Schema discovery sends readOnly=true; for alias sources readOnly=true is sealed inside the v2 payload with the object filter (Local SQL Agent 1.0.53 or later).');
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
                Result.Add(Contracts.Example('List sources', '{"type":"ODBC.Source.List","data":{}}', '{"status":"Success","sources":[]}'));
            MessageType::"ODBC.Source.Test":
                Result.Add(Contracts.Example('Test a demo source', '{"type":"ODBC.Source.Test","data":{"source":"XDEMO"}}', '{"status":"Success","driverName":"Demo ODBC","dbmsName":"DemoDB","dbmsVersion":"1","roundTripMs":5}'));
            MessageType::"ODBC.Schema.Get":
                Result.Add(Contracts.Example('Inspect a catalog', '{"type":"ODBC.Schema.Get","data":{"source":"XDEMO","objectFilter":"Products"}}', '{"status":"Success","dbmsName":"DemoDB","objects":[]}'));
            MessageType::"ODBC.Query.Run":
                begin
                    Result.Add(Contracts.Example('Read products', '{"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT id FROM Products WHERE id = ?","parameters":[7],"maxRows":10}}', '{"status":"Success","columns":["id"],"rows":[{"id":7}],"rowCount":1,"truncated":false,"staged":false}'));
                    Result.Add(Contracts.Example(LegacyExampleLbl, '{"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT Description FROM LegacyNotes","blobDecoding":{"mode":"listed","columns":{"Description":"text"},"codePage":861}}}', '{"status":"Success","blobDecoding":"supported","columns":["Description"],"rows":[{"Description":{"kind":"text","encoding":"codepage-861","text":"þðæö","bytes":4}}],"rowCount":1,"truncated":false,"staged":false}'));
                    Result.Add(Contracts.Example(BlobExampleLbl, '{"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT Note FROM Notes","blobDecoding":{"mode":"listed","columns":{"Note":"binarywriter-text"}}}}', '{"status":"Success","blobDecoding":"supported","rows":[{"Note":{"kind":"text","encoding":"nav-compressed+binarywriter-utf8","text":"Hello!","bytes":7}}]}'));
                    Result.Add(Contracts.Example(StagedInputExampleLbl, '{"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT id FROM Documents WHERE checksum = sha256(?)","parameters":[{"stagingId":"9b2e4c1a-5d6f-4a7b-8c9d-0e1f2a3b4c5d","as":"binary"}]}}', '{"status":"Success","staged":false,"columns":["id"],"rows":[{"id":12}],"rowCount":1,"truncated":false}'));
                    Result.Add(Contracts.Example(StagedSqlExampleLbl, '{"type":"ODBC.Query.Run","data":{"source":"XDEMO","sqlStagingId":"3c4d5e6f-7a8b-4c9d-8e0f-1a2b3c4d5e6f","parameters":[2026]}}', '{"status":"Success","staged":false,"columns":["year","total"],"rows":[{"year":2026,"total":1250.5}],"rowCount":1,"truncated":false}'));
                    Result.Add(Contracts.Example(StagedExampleLbl, '{"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT id, name FROM Products","maxRows":5000,"output":"staged"}}', '{"status":"Success","staged":true,"stagingId":"6f1c2a7e-0b4d-4e8a-9c3f-1d2e3f4a5b6c","rowCount":5000,"columns":["id","name"],"contentType":"application/json","byteSize":181234,"truncated":false}'));
                end;
        end;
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
        exit(NotesLbl);
    end;

    var
        DatabaseInfoLbl: Label 'databaseKind (Unknown, Other, NAV or BC), navDatabase, collation, codePage, platformVersion, databaseRole (Single, Tenant or Application), companies and detectedAt. Source.Test refreshes the read-only source fields. Query.Run uses the stored identity; if unknown, the agent probes once and BC stores the returned metadata. Source.List exposes the stored values. Changing the connection invalidates detection. No connection details are returned.', Comment = 'is-IS=databaseKind (Unknown, Other, NAV eða BC), navDatabase, collation, codePage, platformVersion, databaseRole (Single, Tenant eða Application), companies og detectedAt. Source.Test endurnýjar skrifvarða reiti uppsprettunnar. Query.Run notar vistað auðkenni; ef óþekkt greinir miðlarinn einu sinni og BC vistar lýsigögnin. Source.List sýnir vistuð gildi. Breytt tenging ógildir greiningu. Engum tengiupplýsingum er skilað.';
        BlobDecodingParamLbl: Label 'Optional {"mode":"none|auto|listed","columns":{"Note":"binarywriter-text","Work Description":"text","Picture":"binary"},"codePage":850}. Omitted uses auto on a detected NAV/BC database and none on other databases. Explicit none preserves base64. Decoding is never applied to other databases, even with auto. Only ODBC binary/image/varbinary columns are decoded by the local agent, using exact result names (aliases). auto classifies each unlisted value; listed leaves unlisted columns raw. NAV compression is detected before the format step. Text uses the stored source code page derived from its collation, or strict UTF-8 when no code page is available. For NAV 2009 R2 and later, optional codePage sets one explicit Windows/OEM code page for the query source (for example 850, 861 or 1252); it is used uniformly, never guessed per value. BinaryWriter text remains UTF-8. The encoding field names the selected code page, for example nav-compressed+codepage-861. Each decoded cell has kind (text, binary or empty), encoding and bytes (after inflation, including a BinaryWriter prefix), plus text or base64 and a detected contentType when known. Decode failures return binary/base64 with the reason in encoding; bytes then counts the fallback bytes. Null stays null. Decoded JSON uses the same size and staging limits.', Comment = 'is-IS=Valfrjálst {"mode":"none|auto|listed","columns":{"Note":"binarywriter-text","Work Description":"text","Picture":"binary"},"codePage":850}. Ef sleppt er auto notað fyrir greindan NAV/BC-gagnagrunn en none fyrir aðra gagnagrunna. Tiltekið none heldur base64. Aðrir gagnagrunnar eru aldrei afkóðaðir, jafnvel með auto. Aðeins ODBC-tvíundardálkar (binary/image/varbinary) eru afkóðaðir af staðbundna miðlaranum með nákvæmum niðurstöðuheitum (samheitum). auto flokkar hvert óskráð gildi; listed heldur óskráðum dálkum óbreyttum. NAV-þjöppun greinist á undan sniðskrefinu. Texti notar vistað stafasett uppsprettunnar úr röðun hennar, eða strangt UTF-8 ef ekkert stafasett er tiltækt. Fyrir NAV 2009 R2 og nýrra velur valfrjáls codePage eitt tiltekið Windows/OEM-stafasett fyrir uppsprettu fyrirspurnarinnar (t.d. 850, 861 eða 1252); það er alltaf notað eins og aldrei giskað út frá einstöku gildi. BinaryWriter-texti helst UTF-8. encoding nefnir valið stafasett, t.d. nav-compressed+codepage-861. Hver afkóðaður reitur hefur kind (text, binary eða empty), encoding og bytes (eftir afþjöppun, með BinaryWriter-forskeyti), ásamt text eða base64 og greindu contentType ef þekkt. Afkóðunarvilla skilar binary/base64 með ástæðunni í encoding; bytes telur þá varabætin. Null helst null. Afkóðað JSON notar sömu stærðar- og vistunarmörk.';
        BlobDecodingStatusLbl: Label 'supported when decoding is active, including the NAV/BC default; disabled for non-NAV/BC database when explicitly requested on another database; unsupported by agent for an older agent. Explicit none omits this status.', Comment = 'is-IS=supported þegar afkóðun er virk, einnig sjálfgefið fyrir NAV/BC; disabled for non-NAV/BC database ef beðið er um afkóðun annars gagnagrunns; unsupported by agent fyrir eldri miðlara. Tiltekið none sleppir þessari stöðu.';
        LegacyExampleLbl: Label 'Read a NAV 2009 R2 text BLOB with an explicit code page', Comment = 'is-IS=Lesa texta-BLOB úr NAV 2009 R2 með tilteknu stafasetti';
        BlobExampleLbl: Label 'Decode a Record Link note', Comment = 'is-IS=Afkóða Record Link-athugasemd';
        StagingConsumerTok: Label 'Memory.User.Set', Locked = true;
        WorkflowExampleTok: Label '{"steps":[{"step":10,"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT id, name FROM Products","output":"staged"}},{"step":20,"type":"Memory.User.Set","data":{"data":[{"description":"Query result","stagingId":"@10.stagingId"}]}}]}', Locked = true;
        OutputParamLbl: Label 'inline (default) returns rows in the response; a result larger than the source Inline Result Limit (KB) is staged automatically. staged always stores the full result as one Blob Staging row and returns its stagingId. Nothing is truncated beyond maxRows.', Comment = 'is-IS=inline (sjálfgefið) skilar línum í svarinu; niðurstaða sem er stærri en Hámark beinnar niðurstöðu (KB) uppsprettunnar er sjálfkrafa vistuð í Blob Staging. staged vistar alltaf alla niðurstöðuna sem eina Blob Staging-línu og skilar stagingId hennar. Ekkert er stytt umfram maxRows.';
        StagedFieldLbl: Label 'True when the result was stored in Blob Staging (output staged, or inline above the source limit); then rows is absent. False for an inline result.', Comment = 'is-IS=Satt þegar niðurstaðan var vistuð í Blob Staging (output staged, eða inline yfir hámarki uppsprettu); þá vantar rows. Ósatt fyrir beina niðurstöðu.';
        StagingIdFieldLbl: Label 'Staged only. SystemId of the Blob Staging row in the current company, readable only by the user who ran the query. Pass it to a later step as stagingId, for example @10.stagingId in an Orchestrator playbook.', Comment = 'is-IS=Aðeins við vistun. SystemId Blob Staging-línunnar í núverandi fyrirtæki, aðeins læsileg þeim notanda sem keyrði fyrirspurnina. Sendu hana í síðara skref sem stagingId, t.d. @10.stagingId í Orchestrator-leikbók.';
        ContentTypeFieldLbl: Label 'Staged only. Always application/json. The staged content is {"columns":[...],"rows":[...]}, the same shape as inline output, with binary columns as base64 unless blobDecoding is enabled.', Comment = 'is-IS=Aðeins við vistun. Alltaf application/json. Vistað efni er {"columns":[...],"rows":[...]}, sama lögun og bein niðurstaða, með tvíundardálka sem base64 nema blobDecoding sé virkt.';
        ByteSizeFieldLbl: Label 'Staged only. Size of the staged UTF-8 JSON in bytes.', Comment = 'is-IS=Aðeins við vistun. Stærð vistaðs UTF-8 JSON í bætum.';
        RowsFieldLbl: Label 'Inline only. Objects keyed by column name; scalar JSON types and null are preserved; binary columns are base64 unless blobDecoding is enabled.', Comment = 'is-IS=Aðeins bein niðurstaða. Hlutir með dálkaheiti sem lykil; JSON-tegundir og null haldast; tvíundardálkar eru base64 nema blobDecoding sé virkt.';
        LimitErrorWhenLbl: Label 'The result is larger than the Blob Staging limit of 25 MB (26214400 bytes). The message names the size and the limit.', Comment = 'is-IS=Niðurstaðan er stærri en 25 MB (26214400 bæta) hámark Blob Staging. Skilaboðin nefna stærðina og hámarkið.';
        LimitErrorFixLbl: Label 'Lower maxRows or filter the SELECT with a WHERE clause or fewer columns, then retry.', Comment = 'is-IS=Lækkaðu maxRows eða síaðu SELECT-setninguna með WHERE-skilyrði eða færri dálkum og reyndu aftur.';
        SqlStagingIdParamLbl: Label 'Blob Staging id whose UTF-8 content is the SQL text, instead of sql (send one of them, not both). Upload with Storage.Upload.Begin, Storage.Upload.Append and Storage.Upload.CommitToStaging. The same read-only SELECT rules apply. The row is used up by the call, also when the staged SQL is then refused.', Comment = 'is-IS=Blob Staging-auðkenni þar sem UTF-8 innihaldið er SQL-textinn, í stað sql (sendu annað, ekki bæði). Hladdu upp með Storage.Upload.Begin, Storage.Upload.Append og Storage.Upload.CommitToStaging. Sömu reglur um SELECT-lestur gilda. Línan nýtist upp í kallinu, einnig þegar vistaða SQL-setningunni er síðan hafnað.';
        ParametersParamLbl: Label 'Values in positional ? order: scalars, null, or a staged value {"stagingId":"<id>","as":"binary|text"}. binary (default) binds the staged bytes as a binary value; text binds the UTF-8 content as text. Each stagingId once per call; at most 4 MB (4194304 bytes) of staged input per call. Placeholder count must match. Omitted means an empty array.', Comment = 'is-IS=Gildi í röð ? stika: einföld gildi, null eða vistað gildi {"stagingId":"<id>","as":"binary|text"}. binary (sjálfgefið) bindur vistuðu bætin sem tvíundargildi; text bindur UTF-8 innihaldið sem texta. Hvert stagingId einu sinni í kalli; að hámarki 4 MB (4194304 bæti) af vistuðu inntaki í kalli. Fjöldi stika verður að passa. Sleppt þýðir tómt fylki.';
        StagedInvalidWhenLbl: Label 'Staged input has the wrong form: both sql and sqlStagingId, an id that is not a GUID, an unknown key or "as" value, or the same stagingId twice.', Comment = 'is-IS=Vistað inntak er á röngu formi: bæði sql og sqlStagingId, auðkenni sem er ekki GUID, óþekktur lykill eða "as"-gildi, eða sama stagingId tvisvar.';
        StagedInvalidFixLbl: Label 'Send sqlStagingId instead of sql, or a parameter {"stagingId":"<id>"} with an optional "as" of binary or text.', Comment = 'is-IS=Sendu sqlStagingId í stað sql, eða stika {"stagingId":"<id>"} með valfrjálsu "as" sem er binary eða text.';
        StagedMissingWhenLbl: Label 'A staged id does not exist, is already used or belongs to another user. All three cases read the same. Nothing is sent to the agent and no staged row is used up.', Comment = 'is-IS=Vistað auðkenni er ekki til, hefur þegar verið notað eða tilheyrir öðrum notanda. Öll þrjú tilvikin líta eins út. Ekkert er sent til miðlarans og engin vistuð lína nýtist upp.';
        StagedMissingFixLbl: Label 'Upload the content again with Storage.Upload.Begin, Storage.Upload.Append and Storage.Upload.CommitToStaging, then retry with the new stagingId.', Comment = 'is-IS=Hladdu efninu upp aftur með Storage.Upload.Begin, Storage.Upload.Append og Storage.Upload.CommitToStaging og reyndu aftur með nýja stagingId.';
        StagedLimitWhenLbl: Label 'The staged input of the call is larger than 4 MB (4194304 bytes). The message names the size and the limit. The staged rows were used up by the call.', Comment = 'is-IS=Vistað inntak kallsins er stærra en 4 MB (4194304 bæti). Skilaboðin nefna stærðina og hámarkið. Vistuðu línurnar nýttust upp í kallinu.';
        StagedLimitFixLbl: Label 'Send smaller staged content, for example a shorter value or SQL text, then retry.', Comment = 'is-IS=Sendu minna vistað efni, til dæmis styttra gildi eða SQL-texta, og reyndu aftur.';
        StagedInputExampleLbl: Label 'Bind a staged file as a binary parameter', Comment = 'is-IS=Binda vistaða skrá sem tvíundarstika';
        StagedSqlExampleLbl: Label 'Run long SQL text from Blob Staging', Comment = 'is-IS=Keyra langan SQL-texta úr Blob Staging';
        StagedExampleLbl: Label 'Stage a large result', Comment = 'is-IS=Vista stóra niðurstöðu';
        WorkflowQueryStepLbl: Label 'Step 10: run the query with output staged. Set Result Log Paths to stagingId>stagingId so step 20 can read @10.stagingId.', Comment = 'is-IS=Skref 10: keyrðu fyrirspurnina með output staged. Stilltu Niðurstöðuskráningarslóðir á stagingId>stagingId svo skref 20 geti lesið @10.stagingId.';
        WorkflowConsumerStepLbl: Label 'Step 20: pass "stagingId": "@10.stagingId" to any type that takes a stagingId, for example to store the result as a memory.', Comment = 'is-IS=Skref 20: sendu "stagingId": "@10.stagingId" í hvaða tegund sem tekur stagingId, t.d. til að vista niðurstöðuna sem minni.';
        WorkflowTextLbl: Label 'Add the Success condition status Equals Success to both steps. Orchestrator playbooks run every step as the same user and company, so a later step can read the staged row without extra code. The row is used up when a consumer takes it; unused rows are removed by the Foundation Blob Staging retention policy.', Comment = 'is-IS=Bættu árangursskilyrðinu status Equals Success við bæði skrefin. Orchestrator-leikbækur keyra hvert skref sem sami notandi og fyrirtæki, svo síðara skref getur lesið vistuðu línuna án aukakóða. Línan er notuð upp þegar viðtakandi tekur hana; ónotaðar línur eru fjarlægðar af varðveislustefnu Blob Staging í Foundation.';
        NotesLbl: Label 'Submit to POST /queues. Foundation meters every call. ODBC sources are read-only for agents, including sources that allow AL writes. Use positional ? parameters; never concatenate values into SQL. Responses redact stored connection secrets. Source.Test caches public identity. Licence-path checks are performed before release.', Comment = 'is-IS=Sendu á POST /queues. Foundation mælir hvert kall. ODBC-uppsprettur eru eingöngu til lestrar fyrir miðlara, einnig þær sem leyfa AL-skrif. Notaðu stika í röð með ?; aldrei skeyta gildum inn í SQL. Svör fela geymd tengileyndarmál. Source.Test vistar opinbert auðkenni. Leyfisleiðir eru prófaðar fyrir útgáfu.';
}
