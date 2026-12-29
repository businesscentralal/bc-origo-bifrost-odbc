---
title: ODBC read operations
audience: admin, developer
keywords: ODBC, Azure Relay, setup, local agent
locale: en-us
---

# ODBC read operations

Integrators use these operations to discover configured sources and read their data. This reference stays in the app repository; it is not public-site copy. Read the current contract in **Bifrost Message Types**, through the MCP discovery tools, or with `Help.MessageTypes.Get` and `Help.Implementation.Get`. The installed app owns parameter definitions, examples and errors; this page explains when to use each operation.

| Message type | What it does and when to use it |
| --- | --- |
| `ODBC.Source.List` | Lists configured source codes, descriptions, read-only/blocked flags and cached public driver/database identity. Use it to choose a source. Blocked sources are visible but cannot be called. It does not expose connection strings, DSNs, relay/blob details or keys. |
| `ODBC.Source.Test` | Connects through the local agent, returns driver/DBMS identity and elapsed time, and refreshes cached database detection. Use it after setup or a connection change. It is a real connectivity check, unlike the source card’s local Validate setup action. |
| `ODBC.Schema.Get` | Reads tables/views and their columns, including names, types and nullability, with the database dialect. Use it before composing SQL; the optional object filter limits the catalog request. |
| `ODBC.Query.Run` | Runs a single SELECT with positional parameters and a bounded row count. Returns typed rows/columns or a Foundation Blob Staging reference. Use it for data reads after discovery and schema inspection. It can report NAV/BC identity and decode supported BLOB fields. |

The four read types need the permission set `BIFROST ODBCRead ori`. Without it they answer `PermissionDenied`, and nothing is read or sent.

## Transport metadata

`ODBC.Query.Run` and `ODBC.Schema.Get` return `responseTransport` (`inline` or `blob`) and `blobCleanup` (`none`, `deleted` or `failed`). These fixed values describe the agent reply path and cleanup of temporary transport blobs, without file IDs, blob names, URLs or accounts. They use the same call metadata as telemetry and `OnCallCompleted`. A failed delete still returns a typed error, with `blobCleanup=failed`. Query replies include both fields even when the result is staged: `responseTransport` describes the incoming reply, while `staged` describes how BC delivers the result. When the read fails before a result is returned, the same replies add `failureStage`: `relaySend`, `relayStatus`, `replyUnreadable`, `agentError`, `agentVersion`, `invalidResponse` or `bcProcessing`. `relayStatus` also returns `failureHttpStatus`, the HTTP status number only. `error` and `nextStep` stay as they are. No agent text, relay body, SQL, URL, file id or secret is added.

## Read safely

Use positional `?` parameters for values; do not concatenate input into SQL. `ODBC.Query.Run` never writes, also on a source that permits AL writes, and database permissions must enforce read-only access for read sources. Writes use a released write mapping, see [Writing](#writing).

The query operation rejects multiple statements, comments and write/DDL/EXEC constructs outside quoted values. An empty query result still returns column metadata. Inspect `truncated` when results reach a limit; requesting more rows than the configured cap fails rather than raising the cap. Driver, request-size and timeout limits also apply.

## Handle large results and NAV/BC BLOBs

The Local SQL Agent accepts about 8 MiB per reply, inline or Blob alike. This is the agent's reply limit, not a guaranteed row count. A larger result is refused with `LimitExceeded` (HTTP 413, `failureStage` `relayStatus`, `failureHttpStatus` 413). To stay under it, lower `maxRows`, select fewer or shorter columns, or split the read into pages; for `ODBC.Schema.Get`, narrow `objectFilter`. A result too large to check for a secret that an earlier version stored as SecretText (relay key, Blob credential or connection string saved before Bifrost ODBC 28.0.0) is refused with `LimitExceeded` on `sql`; the message names that cause and the next step lists each card to save the secret on again: ODBC Relay Connection, ODBC Blob Container, ODBC Source.

Inline output is the default. Explicit staged output, or an inline result exceeding the source’s inline limit, stores the JSON result in Foundation Blob Staging and returns `stagingId`; it does not return inline rows as well. Use the installed downstream staging operations described by live help to consume that reference. Staging does not bypass the local agent’s response-size limit or the Foundation staging cap.

With staged output you can choose `format`. `json` (default) stores the result as `{columns, rows}`. `raw` with `contentType` `json`, `xml` or `csv` stores the single text column of a `FOR JSON`, `FOR XML` or `STRING_AGG` query byte for byte: all rows are joined in result order as UTF-8, with nothing added, and the staging row gets the matching content type. `csv` writes the rows as RFC 4180 CSV with a header row. Send `failOnTruncate: true` when a partial result must never be staged: if rows were left out, the call fails with `LimitExceeded` and stores nothing. Limits per call stay as before: about 4 MiB of rows from the agent, 25 MB staged and the source Row Cap.

### Read a large result in pages

One call can read a result that is larger than one page. Send `pageKey` together with `output: staged` and `format: csv`:

```json
{"type":"ODBC.Query.Run","data":{"source":"XDEMO","sql":"SELECT Id, Name FROM Items WHERE Id > ? ORDER BY Id","parameters":[0],"pageKey":{"column":"Id","parameter":1},"maxRows":2500,"output":"staged","format":"csv"}}
```

- `column` is the key column, named exactly as in the result. `parameter` is the position, counted from 1, of the key value in `parameters`. Send a start value below the first key.
- `maxRows` is the size of each page. Row Cap limits each page, not the total. The file may be at most 25 MB.
- The key must be one column that is unique, never empty and never changed. Whole numbers are the safe choice. Text also works, GUID included, for example `[$systemId]`. Decimal, date, boolean and binary keys are not supported.
- The SQL must sort by the key in ascending order, and must not use `TOP`, `LIMIT` or `FETCH`.
- The read is complete or refused. If a page fails, or a key is empty, repeated or, for whole numbers, out of order, nothing is staged and the error names the page.

The answer has `pages`, `lastKey` and `keyOrderVerified` as well. `keyOrderVerified` is `true` for a whole-number key when at least one row was read. It is `false` when no row was read, and for a text or GUID key, because Business Central does not know how the source sorts text: a wrong sort can then leave rows out without an error. Compare `rowCount` with a count in the source.

**The pages are not a picture of one moment.** Rows that change during the read can make totals and lines disagree. For figures that must agree, filter on closed data, such as a posted period.

**Time.** The source timeout applies to each page, so the whole read can take longer than the caller waits. If no answer arrives, treat the read as not done and send it again; it changes nothing in the source. Split a long read with an upper limit on the key, or run it in a background playbook.

To import the file, send its `stagingId` to `DataExchange.Import.Run`. Use Origo Data Migration instead for whole tables, for history or for more than 25 MB.

On detected NAV/BC sources, omitted BLOB-decoding options select automatic decoding. Other databases keep raw values. Explicitly disable decoding to retain raw Base64, or select known columns and the appropriate text/binary format. Legacy NAV text may need an explicit OEM/ANSI code page; do not guess from how a few characters look. Older agents can report that decoding is unsupported, so inspect that status before assuming a value was decoded.

For NAV/BC text BLOBs, a UTF-8 or UTF-16LE/BE BOM wins and is stripped. Otherwise a column `codePage` overrides the query-level `codePage`. With neither override, each value uses strict UTF-8 when valid, otherwise MS-DOS 850, the default for NAV/BC text streams. The source collation code page is metadata only. BinaryWriter notes remain UTF-8.

Windows-encoded text needs an explicit 1252 override. The bytes alone cannot reliably distinguish 1252 from 850: without that override, non-UTF-8 Windows bytes decode as 850. This listed policy reads a Windows column alongside a column using the UTF-8/850 default:

```json
{"mode":"listed","columns":{"Description":{"format":"text","codePage":1252},"LegacyText":"text","Note":"binarywriter-text"}}
```

The original string column format remains valid. Object entries accept only `format` and optional `codePage` (integer 1–65535, supported by the agent). `encoding` reports the encoding actually used per cell, such as `nav-compressed+codepage-850`, `utf8` or `utf16le`. Unlisted columns in listed mode stay raw.

Next: discover the live contract in **Bifrost Message Types** and start with a small read against approved demo data. Use [Troubleshooting](troubleshooting.md) for setup and limit failures.

## Writing

| Message type | What it does |
|---|---|
| `ODBC.WriteMapping.List` | Lists released write mappings. |
| `ODBC.Write.Preview` | Counts what a run would send and returns `previewId` and `rowCount`. |
| `ODBC.Write.Run` | Sends the previewed rows. `previewId` and `expectedCount` are required. |
| `ODBC.WriteRun.Get` | Returns the run and its batches. |
| `ODBC.WriteRun.Resume` | Sends the batches that have not been sent. It never sends an Unknown batch again. `runId` and `expectedCount` (`remainingCount`) are required. |

No type accepts SQL, a table or a column, and none deletes. `status` is Success or Error; `runStatus` is Previewed, Running, Completed or Unknown. Only one run at a time writes to an external table. A run takes at most 1,000 rows. These types need the permission set `BIFROST ODBCWrt ori`.

`remainingCount` is the number of rows that have not been sent. `needsAttentionCount` is the number of rows in Unknown batches: no usable answer came, so they may or may not have been written. To send those records, make a new preview and run it. Rows are updated by key, so no row is added twice.

While an earlier batch may still be writing to the external table, Run and Resume send nothing and return `waiting` and `retryAfter`, the UTC time after which the table can be written to again.
