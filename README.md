# Bifröst ODBC

**App name:** Bifrost ODBC
**Publisher:** Origo — **Version:** 28.0.0.0 — **Target:** Cloud (BC 28.0, runtime 17.0)
**App ID:** `a83ef9e7-287e-4a1d-922c-c30686c4fd5d` — **Test app ID:** `9ba2022b-f908-46b7-a42d-312f204d0e15`
**Object ID range:** 73741260–73741299 (tests 98100–98199) — **Namespace:** `Origo.Bifrost.ODBC`

Bifrost ODBC lets an agent read data from any ODBC data source next to the customer's Business Central — SQL Server,
Oracle, MySQL, PostgreSQL, DB2, Access, Excel and others — through the Bifröst local agent and Azure Relay. Business
Central never opens a database connection itself, and agents read by default. They write only through write mappings that an administrator has released. A write adds rows and updates rows by key. It never changes the external table itself, needs no extra columns there and reads nothing back.

**Status:** setup, public AL API, the four read message types, the five write path message types and the local ODBC agent source are implemented. The integrated message-type path and on-premises agent are tracked under businesscentralal/bifrost-support#36; agent signing and Windows SQL Server verification remain pending there.
The transport uses the JSON wire contract below; the matching agent must implement it.

The local Windows service lives in `agent/`. Installation: [English](agent/docs/install.en-US.md) /
[Íslenska](agent/docs/install.is-IS.md). The read connection must use read-only database credentials; a statement filter alone is insufficient. Writes through released mappings use a separate write connection.

Foundation discovers this app on **Bifrost Setup** through its application registry. Assign `BIFROST ODBC ori`,
`BIFROST ODBCFull ori` or `BIFROST ODBCRead ori` alongside the appropriate Foundation role. The object allocation is
recorded in [.claude/CLAUDE.md](.claude/CLAUDE.md).

## Setup and help

Repository help: [English](app/docs/en-us/setup.md) / [Íslenska](app/docs/is-is/setup.md).
These guides cover Azure prerequisites, BC setup, local-agent installation, troubleshooting and read operations.
Each ODBC page opens its own help file in the client language. The app is unreleased: these links require access
to this repository and resolve on `main` after merge. No ODBC content is published to the public site.
Message-type overviews stay in the app repository; the installed runtime contracts remain authoritative.

Validate links with `tools/Test-HelpLinks.ps1` (no public-site checkout needed in repository-help mode).
Run `tools/Test-RepositoryHelpLinks.ps1` for the guard regression cases.

## Read ODBC data through the queue

```json
{"specversion":"1.0","type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT TABLE_NAME FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_TYPE = ?","parameters":["BASE TABLE"],"maxRows":10}}
```

`XDEMO` is a placeholder in every example: replace `source` with a code from `ODBC.Source.List` `sources[].code`.
The examples read only objects every SQL Server database has (`INFORMATION_SCHEMA` views); the BLOB-decoding
examples read the NAV/BC system table `Record Link` and work on NAV/BC databases only.

Submit to `POST /queues`. Foundation meters each call. Use `ODBC.Source.List` to discover source codes,
`ODBC.Source.Test` to test a source and cache its public driver/DBMS identity, and `ODBC.Schema.Get` with
`source` and optional `objectFilter` to read tables, views and columns with the DBMS dialect.
`ODBC.Query.Run` requires `source` and one `sql` SELECT. `parameters` is an optional array of scalar values or null
in positional `?` order; its length must match the placeholders. `maxRows` is a positive integer no greater than
Row Cap; omitted uses Row Cap. Both source modes send `readOnly=true`. Results contain `columns`, `rows`,
`rowCount` and `truncated`; JSON nulls and scalar types are preserved.

### Paged reads

`pageKey` (`{"column":"Id","parameter":1}`) with `output` staged and `format` csv reads a large result page by page in one
call and stages one CSV file. The SQL needs `WHERE <column> > ?` and `ORDER BY <column>`; the key is one unique column of
whole numbers or text (GUID included). `maxRows` and Row Cap limit each page; the file may be at most 25 MB. The read is
complete or refused. The answer adds `pages`, `lastKey` and `keyOrderVerified` (`false` for text keys, whose order cannot be checked, and when no row was read).
See [message types](app/docs/en-us/message-types.md#read-a-large-result-in-pages).

### Staged input (Blob Staging)

A caller can send content from Foundation Blob Staging instead of inline text. Upload it with
`Storage.Upload.Begin`, `Storage.Upload.Append` and `Storage.Upload.CommitToStaging`, then pass the `stagingId`.
The portable example below produces the staged rows with `ODBC.Query.Run` itself (`output` staged, `format` raw),
so it runs on any SQL Server source: steps 10 and 20 stage the SQL text and a value, step 30 passes both ids
(`@10.stagingId`, `@20.stagingId`, Result Log Paths `stagingId>stagingId`):

```json
{"steps":[{"step":10,"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT 'SELECT DATALENGTH(?) AS bytes, TABLE_NAME FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_TYPE = ?' AS sqlText","output":"staged","format":"raw","contentType":"csv"}},{"step":20,"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT 'Bifrost' AS value","output":"staged","format":"raw","contentType":"csv"}},{"step":30,"type":"ODBC.Query.Run","data":{"source":"XDEMO","sqlStagingId":"@10.stagingId","parameters":[{"stagingId":"@20.stagingId","as":"binary"},"BASE TABLE"],"maxRows":10}}]}
```

- `sqlStagingId` replaces `sql` (send one of them). The UTF-8 content is the SQL text, and the same read-only SELECT rules apply.
- A parameter `{"stagingId":"<id>","as":"binary|text"}` takes the place of one positional value. `binary` (the default)
  binds the bytes as a binary value; `text` binds the UTF-8 content as text. Each id may be used once per call.
- Staged rows belong to the user and company that created them. Unknown, used and foreign ids are all refused with the
  same `RecordNotFound`, before anything is sent to the agent and before any row is used up.
- The rows are used up (Blob Staging `Take`) in the call's transaction, after every check that does not need the content.
  The two checks that do need the content (the 4 MB / 4194304-byte limit on the call's total staged input, and the
  read-only check of staged SQL) refuse after the rows are used up.
- BC sends a staged binary value to the agent as `{"binary":"<base64>"}`; large requests use the existing blob transport
  offload. Callers never see that form, and cannot send it themselves.
- Staged input never writes: staged input is only SQL text or a parameter value for one SELECT.

Write/DDL/EXEC keywords, SELECT INTO, comments, statement delimiters, ambiguous dollar/backslash quoting and a second top-level SELECT are refused
before transport with `InvalidParameter`. The conservative guard may refuse SQL that a driver could read safely;
the agent/driver must also enforce read-only access. Unknown sources return `RecordNotFound`; blocked sources
return `PreconditionFailed`. Every typed error includes `nextStep`. Queued request bodies are redacted after parsing;
responses redact stored connection strings, DSN secrets and keys. Help and discovery are available in English and Icelandic.

## Public AL API

```al
Parameters.Add(42);
Client.Query('MY-SOURCE', 'select id, name from demo where id = ?', Parameters, Reader);
while Reader.Read() do
    Name := Reader.GetText('name');
```

Use `ODBC Client ori` with a configured source. Parameters keep their array order and never enter the SQL string.
`Query` replaces `ODBC Reader ori`, including on failure. Call `Read()` before a typed getter; check `IsNull()` for SQL NULL.
The reader exposes `GetText`, `GetInteger`, `GetDecimal`, `GetBoolean`, `GetDate`, `GetDateTime`, `GetColumns`,
`RowCount` and `IsTruncated`. Column names are case-sensitive. Dates and date/times use ISO JSON strings.

`Execute(SourceCode, SQL, Parameters)` returns affected rows and refuses a Read Only source before transport.
It is an AL API for PTEs and migration code. `TestConnection(SourceCode, DriverName, DbmsName, DbmsVersion)` returns
three Text outputs. `GetSchema(SourceCode, ObjectFilter, Result)` returns catalog tables/views with nested columns.
All four operations validate source setup, send row cap/timeout and emit one metadata-only `ODBC-0001` telemetry event.
The dimensions are source code, operation, retained query / affected Execute row count, elapsed milliseconds and outcome. SQL,
parameters, connection strings, keys and agent diagnostics never enter this event.

## Agent wire contract

```json
{
  "query": "select id from demo where id = ?",
  "parameters": [42],
  "readOnly": true,
  "rowCap": 10000,
  "timeoutSeconds": 60,
  "operation": "Query"
}
```

The relay receives a JSON body over HTTPS: GET for Query, TestConnection and GetSchema; PUT for Execute.
`ServiceBusAuthorization` carries a short-lived SAS token. Relay namespaces must end in `.servicebus.windows.net`.
Every request, with a database alias or with a caller connection string, is sent as the Local SQL Agent v2 sealed envelope:
the JSON body above is the plaintext, encrypted with AES-CBC/PKCS7 (random IV) and authenticated with HMAC-SHA256 using the agent
`Encryption:Key` (16, 24 or 32 characters, action **Set agent encryption key**). The relay carries `requestId`, `timestamp`, `iv`,
`sealed` and `mac`. A source with a database alias names the alias in the sealed payload; a source without one seals the stored
`connectionString`. The connection string stays in company-scoped IsolatedStorage. The minimum supported agent is Local SQL Agent
1.0.53; older agents are not supported. The transport enum defaults to Relay; the test app adds Mock. Other apps can
extend the enum and implement `ODBC Transport ori.Send` without changing the client.

| Operation | Response |
| --- | --- |
| Query | `{"rows":[{"id":42}],"columns":["id"],"truncated":false}` |
| Execute | `{"affectedRows":1}` |
| TestConnection | `{"driverName":"ODBC driver","dbmsName":"DBMS","dbmsVersion":"1.0"}` |
| GetSchema | `{"objects":[{"name":"demo","type":"TABLE","columns":[{"name":"id","type":"INTEGER"}]}]}` |
| Agent error | `{"error":"Agent diagnostic"}` |

GetSchema sends `objectFilter` separately and leaves `query` empty. Query/connection/schema always send `readOnly=true`,
even when the source permits Execute. Both the agent and BC enforce the cap: BC drops excess rows and marks the reader
truncated. Empty query results can retain their column metadata. Agent errors retain the agent diagnostic after stored
credentials and SQL are redacted. Credentials remain `SecretText` through encryption and HTTP content.
Diagnostics up to 256 characters are matched against stored secrets using keyed hash comparisons, without unwrapping
credentials. Oversized diagnostics and residual connection-string fields/URLs return a localized safe fallback. Relay, HTTP, crypto and blob failures return localized diagnostics without raw bodies.

With a blob container configured, the relay receives `responseViaBlob=true`. Bodies above 65,536 characters are staged
under a generated GUID and replaced by `queryFileId` plus operation, readOnly, rowCap and timeoutSeconds. The agent reads
that JSON from the configured container. A response may instead contain `{"queryFileId":"<GUID>"}`; the Local SQL Agent writes the JSON to the blob `response-<lowercase GUID>`
in the same container. BC accepts a hyphenated GUID in any case with at most one matching pair of braces, refuses everything else
before any storage call, and reads and deletes the blob `response-` plus the lowercase GUID without braces. BC accepts no response URL
or arbitrary blob path, and removes the temporary request and response blobs on success or failure. When response handling fails the
transport error is reported; a cleanup failure is reported only when the response was handled. An invalid pointer makes no storage call.
No blob or relay call runs in unit tests.

NAV/BC text BLOBs use a BOM when present, then a column or query code page override, otherwise strict UTF-8 with MS-DOS 850 fallback. Use a per-column 1252 override for Windows text; see the [BLOB policy example](app/docs/en-us/message-types.md).
