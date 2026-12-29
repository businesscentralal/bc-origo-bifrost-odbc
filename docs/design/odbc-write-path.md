# ODBC write path: design proposal (#63)

**Status: approved.** Gunnar approved D1-D5 of this revision on 23.12.2026 ([decision of 23.12.2026](https://github.com/businesscentralal/bc-origo-bifrost-odbc/issues/63#issuecomment-7987887087)).
The stories in section 8 build it. The rule in `AGENTS.md` (no message type writes to an ODBC source) changes with
#129 and stays in force until then. The copy merged in PR #116 is the first draft, not the approved design.

**Changed on 28.12.2026 (#150): write by key without marking columns.** Gunnar decided that a write changes only rows of
the external table and never its definition. The run ID and batch number columns are gone, and nothing is read back after
a write. D2, sections 1 to 5 and section 9 describe the new rules. The live results in section 8 are from the
earlier design and are kept as history. The live test of the new design is businesscentralal/bifrost-support#310.

| | Before #150 | Now |
|---|---|---|
| External table | two extra columns for run ID and batch number | only its own columns and one unique key |
| Lost answer | the app counted the marked rows | the batch stays Unknown and the run never sends it again |
| Another attempt | Resume sent the same batch, up to three times | a new preview and run of the same records, after the wait |
| Batch states | Pending, Sent, Confirmed, Unknown, Not written, Failed, Conflict | Pending, Sent, Confirmed, Unknown |

## Summary for Gunnar

The write stays in the ODBC app. Copy Table Mapping does not gain an external target.

Copy Table copies one Business Central table onto another, and it can do that inside the caller's transaction.
An ODBC write commits on the other database, one statement at a time, and Business Central can time out after that
commit. One mapping cannot honestly promise both.

A playbook does not own the mapping. A step calls the ODBC messages. An earlier step can hand over an existing
list of record IDs or a narrower filter. Transform cannot turn collected record objects into an ID list today.
The playbook cannot send SQL, a table or a column, or invent the values that are written.

Confirmation is two steps: preview, then run with that same count. The playbook shortcut `@preview` is for
irreversible messages and must not be used on this write. If a run fails, batches that arrived stay. The failure
path, or a person, calls resume, and those batches are not sent again.

ODBC does not depend on Orchestrator and keeps working without it. Orchestrator does not depend on ODBC. Each
story below belongs to one app. D1-D5 of this revision are approved ([decision of 23.12.2026](https://github.com/businesscentralal/bc-origo-bifrost-odbc/issues/63#issuecomment-7987887087)).

The facts below were read in source code on 22.12.2026. No write was run against any database, so statements about
timing and driver behaviour come from the code, not from tests. Sections 1 to 8 stand, with the changes named in
section 9. Section 9 was read from Orchestrator and from both app manifests; sections 1 to 8 were not re-tested.

| Source | Commit |
|---|---|
| Bifrost ODBC | `f78fddc` (this document). Sections 1 to 8 were read at `80de046`. |
| Local SQL Agent (Azure DevOps, `BC-PTE-DataMigration`) | `15c9feb` (the issue quotes `9d78930`) |
| Bifrost Foundation | `b4005d5` |
| Bifrost Orchestrator | `5d7ea8e` (section 9) |
| Documentation site (`businesscentralal/bifrost`) | `97c60e9` |

## The proposal in short

An administrator defines a **write mapping**: one Business Central table, one external table, the columns and the key.
An assistant can preview a released mapping and run it, and can narrow which records are sent. It never sends SQL and
never names a table or column.

Rows go out in batches. Each batch is one `MERGE` on a business key, so sending a batch twice gives the same result as
sending it once. Every batch is recorded in Business Central before it is sent. After a timeout the outcome is unknown, and the
records can be sent again in a new run once a waiting time has passed.

The smallest useful version is **Upsert to SQL Server, up to 1,000 rows per run**, and it needs no change to the Local
SQL Agent. One change in Foundation is needed first (see 1.4).

Copy Table Mapping is not this path. Section 9 recommends that ODBC keep its own mapping, and that a playbook only
call it.

## Decisions for Gunnar

| # | Question | Recommendation |
|---|---|---|
| D1 | May ODBC get message types that write, under the limits in this document? | Yes, replacing the rule in `AGENTS.md:17` with the text in section 7. |
| D2 | Must the external table have two extra columns for the run ID and batch number? | **No (changed 28.12.2026, #150).** A write changes only rows, never the table definition. The app cannot tell whether a batch arrived after a timeout, so the batch stays Unknown and the records are sent again by key in a new run. Until then the answer was yes. |
| D3 | Is `expectedCount` always required, even where Bifrost Setup makes confirmation optional? | Yes. The other database has no Business Central undo. A playbook meets it with a preview step and then this count. It does not use `@preview` on the write call (section 9). |
| D4 | Should the first version wait for an agent change that switches writes on per alias? | No. The database login protects the first version. File the agent change now and require it before the row cap is raised. |
| D5 | Upsert only in the first version? | Yes. Insert and Update follow. Delete is never offered. |

## 1. Message types, tables, pages and permissions

### 1.1 Message types

| Message type | Effect | What it does |
|---|---|---|
| `ODBC.WriteMapping.List` | read | Lists released mappings: code, description, source table, external table, columns, key and row cap. No SQL and no connection details. |
| `ODBC.Write.Preview` | read | Counts the rows and batches a run would send, lists refusals, and returns `previewId` and `rowCount`. Sends nothing to the external database. |
| `ODBC.Write.Run` | write | Sends the previewed rows. |
| `ODBC.WriteRun.Get` | read | Returns the status of a run and its batches. |
| `ODBC.WriteRun.Resume` | write | Sends the batches that are Pending. Never sends an Unknown batch. |

Foundation reserves the effect `irreversible` for posting, so these types declare `write`
(`MsgContractMgt.Codeunit.al:111,509`). Foundation's confirmation gate only covers `irreversible` types, so ODBC has to
enforce the confirmation itself (section 4).

### 1.2 Parameters

| Message type | Parameter | Required | Meaning |
|---|---|---|---|
| Preview | `mapping` | yes | Code of a released mapping. |
| Preview | `filter` | no | Extra filter on fields the administrator marked as filterable. It can only narrow the mapping's own filter. |
| Preview | `systemIds` | no | JSON array of source `SystemId` strings from an earlier step. They can only narrow the mapping's own filter. Omitted means the mapping filter. An empty list selects nothing. An object instead of an ID string, an invalid ID, a duplicate, or an id outside the filter refuses the call. Run does not take this parameter: the preview has already frozen the set. See section 9.2 for the supported input shape and collection limit. |
| Run | `previewId` | yes | The preview to carry out. Usable once, by the same user, for 30 minutes. |
| Run | `expectedCount` | yes | Must equal the number of rows counted again when the run starts. |
| Get, Resume | `runId` | yes | The run. |
| Resume | `expectedCount` | yes | `remainingCount` of the run: rows in batches that are Pending. |

Unknown parameters are refused. A parameter named `sql`, `table` or `columns` therefore gives an error and is not ignored.

### 1.3 Tables and pages

| Table | Content |
|---|---|
| ODBC Write Mapping | Code, description, write source, source table, table filter, external schema and table, rows per batch, row cap, status (Draft or Released), released by and at. |
| ODBC Write Mapping Field | Business Central field, external column, key yes/no, filterable yes/no, external data type read from the catalogue. |
| ODBC Write Run | Run ID, mapping, mapping version, user, filter, preview time, expected count, status, totals. |
| ODBC Write Batch | Run ID, batch number, status, row count, attempts, sent at, settled at, affected rows, failure stage, content hash. |
| ODBC Write Batch Record | Run ID, batch number, line number, `SystemId` of the source record. No field values. |

W3 (#125) creates all five tables with their protection, and the mapping list and card. W5 (#127) fills the run tables,
may add fields to them, and builds the run list and card. The SQL preview on the mapping card comes with W4 (#126), which also adds "allows
NULL" to Write Mapping Field.
Table IDs: 73741261 Write Mapping, 73741262 Write Mapping Field, 73741263 Write Run, 73741264 Write Batch and
73741265 Write Batch Record.

Pages: a list and a card for mappings, and a read-only list and card for runs. The run card has
**Resume**. The existing ODBC source card gets the fields in section 3. Object IDs are assigned at build time from
73741220..73741299. IDs count per object type, so there is room for these tables and pages.

### 1.4 Permissions

| Permission set | Grants |
|---|---|
| `BIFROST ODBCWrt ori` (new) | Run the five message types. Reads mappings, inserts and changes the ledger. |
| `BIFROST ODBCAdm ori` (new) | Create, change and release mappings, and switch a write source on. |

W3 creates `BIFROST ODBCWrt ori` with the mapping and run tables; W6 and W7 add the message types. It can insert and
change run records and never delete them. `BIFROST ODBCAdm ori` only reads them. Old runs are deleted only by a retention
policy (section 4).

Neither set goes into `BIFROST ODBCFull ori` or the Foundation roles. `ODBC Full Role ori` puts ODBCFull into Foundation's
Full role, so including them would give existing users write access by an upgrade.

A run also needs the caller's own read permission on the source table. The app adds no indirect permission.

**Needed first in Foundation.** Foundation can hide a field from a user or by data sensitivity, but both checks are
`Access = Internal` (`FieldAccess.Codeunit.al:13,61`, `DataSensitivityMgt.Codeunit.al:23,59`). ODBC cannot call them, so
a mapping could send a field the caller may not read. Foundation needs a public read-policy check like the existing
`Write Policy ori`. Preview and Run then refuse a mapping with a field that is hidden from the caller.

## 2. The write mapping

The administrator works on the mapping card:

1. Choose a write source and a Business Central table, and set the table filter.
2. Choose the external table from the list the agent returns. Column names and data types come from the catalogue.
3. Map fields to columns and mark the key.
4. Choose **Check mapping**, then **Release**. Any later change sets the mapping back to Draft.

**Check mapping** refuses:

- a key that no unique index on the external table covers, or a key column that allows NULL
- a required external column that is not mapped and has no default
- data types that cannot be converted, or a text field longer than its column
- calculated (FlowField), BLOB and Media fields, and fields Foundation keeps from Data.Records messages
- a source table that belongs to the ODBC app or holds Bifröst setup
- a table filter that does not fit the source table
- a row cap outside 1 to 1,000, or fewer than 1 row per batch

Built in W3 (#125, ruling of 23.12.2026):

- **A passed check is not stored.** Release runs the whole check again in the same call and takes a lock before it saves.
  Only that procedure can store Released. Any other insert, change or rename stores Draft, also without table triggers.
- **A new target needs a new release.** A change of database alias, relay connection or transport on the source, a rename
  or a delete of the source sets its released mappings to Draft.
- **The catalogue** is read with fixed SELECT statements on the SQL Server catalogue views, with schema and table as
  parameters. The database must be SQL Server, by the DBMS name the agent returns. If the catalogue cannot be read, the
  check says so and does not call a column missing.
- **The key** must be exactly the columns of one enabled, unfiltered unique index.
- **Column names** must match the catalogue exactly, also in upper and lower case.
- **Data types:** Code and Text to (n)char or (n)varchar that is long enough; Integer to int or bigint; BigInteger to
  bigint; Decimal to decimal or numeric; Boolean to bit; Date to date or datetime2; Time to time; DateTime to datetime2 or
  datetimeoffset; Guid to uniqueidentifier; Option and Enum, as the ordinal, to int. Everything else is refused.
- **Decimals.** The check cannot see whether a value has more decimals than its column. W4 must refuse such a value and
  never round it silently. The same holds for a value outside the precision of the column.
- **Bifröst setup mode.** Check mapping and Release refuse while it is active, because Foundation then opens setup tables
  for reading.

| | Administrator | Assistant |
|---|---|---|
| External database, table, columns and key | chooses | sees |
| Fields that are sent | chooses | sees |
| Which records | sets the outer filter | can narrow it on filterable fields |
| Row cap and rows per batch | sets | sees |
| Release a mapping | yes, in the Web Client only | no |
| SQL text | generated by the app, shown read-only | never sends or receives it |

An assistant that runs as an administrator must not be able to create a mapping with `Data.Records.Set`. The mapping
tables therefore have to be write-restricted in Foundation, and a test must prove it through
`Write Policy ori.IsRecordsSetTableWriteRestricted`. The same holds for the three run tables. ODBC closes all five for
Data.Records.Set in every mode. Copy Table can still write a restricted table in setup mode, so Orchestrator also has to
name them in its deny list; #129 waits for that story. Release also refuses to run outside a Web Client session.

### The statement

The app builds one statement per batch from the released mapping. Names come only from the catalogue and are quoted.
Values are always parameters.

```sql
MERGE INTO [dbo].[Customer] WITH (HOLDLOCK) AS t
USING (VALUES (CAST(? AS nvarchar(20)), CAST(? AS nvarchar(100))), (...)) AS s ([c1], [c2])
ON t.[No] = s.[c1]
WHEN MATCHED THEN UPDATE SET [Name] = s.[c2]
WHEN NOT MATCHED THEN INSERT ([No], [Name]) VALUES (s.[c1], s.[c2]);
```

The statement holds mapped columns only. When all of them are key columns there is nothing to update, and `WHEN MATCHED` is
left out. The app writes it on one line. Source columns have generated aliases (`c1`, `c2`, ...), so an external column can have any
name.

The casts are needed because dates, GUIDs and NULL travel as JSON text or NULL. The form follows the rules in both agent
policies as read: one statement, no comments, and a single `;` at the end. The build must prove it against the real
agent for both providers.

Built in W4 (#126, clarifications of 23.12.2026):

- **Quoting.** Names are written in `[ ]`, and a `]` in a name is doubled. A data type is written from its parsed parts.
- **char and varchar.** Values are cast to nvarchar of the same length, or nvarchar(max) above 4,000. A cast to varchar uses
  the code page of the database, not of the column. The cost: SQL Server may scan for a key on a varchar column.
  [W8 (#130)](https://github.com/businesscentralal/bc-origo-bifrost-odbc/issues/130#issuecomment-8088870121)
  wrote 1,000 rows against 100,000 existing rows with a varchar(20) key in 10 batches: 3.627 seconds total,
  with a slowest batch of 336 ms and all keys and values matching. These are harness write and BC send-to-settle
  timings, not isolated SQL execution time or proof of a particular query plan.
- **Values.** Integer, BigInteger, Option (its number) and Decimal travel as JSON numbers, Boolean as true or false. Date,
  Time, DateTime and Guid travel as text in the XML format, which does not depend on regional settings. A DateTime is
  always UTC, also in a datetime2 column.
- **Empty values.** An undefined Date, Time or DateTime is NULL. If the column does not allow NULL, the row is refused.
  Empty text, 0, false and the all-zero Guid are sent as they are.
- **Refused, never changed:** a number with more digits or decimals than its column, more fractions of a second than the
  column holds, text longer than its column, and a closing date.
- **Keys.** An empty Code, Text or Guid and an undefined Date, Time or DateTime are blank keys. Text of spaces only counts
  as empty. Duplicates are looked for in the whole run, without regard to case or trailing spaces.
- **All or nothing before the first batch.** Every record is checked first. One refused record refuses the run, and the
  answer names the record and the reason.

## 3. A separate write source

`ODBC Source ori` gets two fields:

| Field | Default | Rule |
|---|---|---|
| Purpose (Read, Write) | Read | Chosen when the source is created and cannot be changed later. |
| Writes enabled | No | Can only be switched on for a Write source, in the Web Client, by a user with `BIFROST ODBCAdm ori`. |

- **Upgrade:** every existing source becomes Purpose = Read with writes off. That includes sources where **Read only** has
  been cleared for the AL API. No upgrade code sets Purpose to Write.
- **Read message types** refuse a Write source, so an assistant cannot use the write login for its own SELECT.
- **Write message types** refuse a Read source.
- **A Write source needs a database alias.** A connection string stored in Business Central is refused, so the write
  login stays on the customer's server.
- **AL API:** `ODBC Client.Execute` works as today, for AppSource compatibility.

**The login is the real barrier.** The agent accepts a sealed `Execute` for every configured alias. It has no setting
that makes an alias read-only (`ConfigModels.cs`, `SqlDatabaseAliasConfig`; `OperationRequest.cs`). For SQL Server
aliases, `ApplicationIntent=ReadOnly` routes a connection and grants or denies nothing. Setup must therefore use:

- a login for the write alias with SELECT, INSERT and UPDATE on the named tables only
- a login for the read alias that cannot write at all

## 4. Preview, confirmation, row cap and audit

1. **Preview** applies the mapping filter and the caller's filter in separate filter groups, so the caller can only narrow, and
   counts rows and batches. It sends nothing to the external database and changes no business data, mapping or setup. It stores
   its own run row (status Previewed) under `previewId`, with the count, the mapping version, the caller's filter and one
   Write Batch Record per sendable record with batch number 0, which means selected and not yet in a batch. A refused preview
   stores nothing. `rowCount` is the number of sendable rows. Rows that cannot be sent are left out and reported:
   `leftOutCount`, a count per reason the builder gives, and the first 50 as SystemId and reasons, without values. The row cap
   counts all selected rows. The answer also has a `sample` of the first 5 sendable rows in primary key order, in the form they
   are sent; the values are not stored. The effect is `read`, but not idempotent: each call stores a new preview.
2. **Run** checks the preview, counts again and compares the result with `expectedCount`. If the count or the mapping
   version has changed, nothing is sent and the answer asks for a new preview.
3. `expectedCount` is always required. Foundation's `Confirm` accepts a missing count when the company has switched the
   requirement off (`ConfirmGate.Codeunit.al`), so ODBC checks that it is present before calling it.
4. **Row cap:** 1,000 rows per run by default and at most 1,000 in this version, set on the mapping. A lower cap is allowed. D4 requires
   the agent change (A1) before the cap is raised. Rows per batch: 100 by default and at least 1. More rows than the cap refuses the
   whole run. The app never sends a part of the selection silently.
5. **One run at a time** for each external table, and none while a run that is not Completed is inside its wait (section 5).

The count alone does not prove that the same records are selected. Preview therefore stores the `SystemId` of every record.
Run counts the stored list again: rows that still exist, are still inside both filters and still pass the row check. A record
that starts to match after the preview is not added. If the count differs from `expectedCount`, nothing is sent. Run adds its
own batches with real numbers; the batch 0 rows stay as the frozen set.

**Batch size.** The agent allows 1,024 parameters per statement and by default a 1 MiB request
(`OperationRequest.cs`, `ConfigModels.cs`). All of them are values of mapped columns, so ten columns give at most 102 rows
per batch. The app also splits a batch before the sealed request passes 1 MiB. Both limits are fixed in this version. A mapping with
more than 1,024 fields, or one record that is too large alone, is refused.

**Audit.** The run table shows who ran what, when, with which filter, and what happened to each batch. It holds no field
values and no SQL. Telemetry gets the same metadata. The agent already logs each request with a hash of the SQL.

**Retention (built in #136).** The write run table is registered with the standard retention policies, on install and once on
upgrade. The app creates and enables no policy: an administrator does that on the page Retention Policies.

- **Default lines**, both 1 month, enabled and open for changes: status Previewed by `Previewed At`, and status Completed or
  Unknown by `SystemModifiedAt`. The change to its last status starts the clock of a run, so a long run is not old when it ends.
- **What may go (changed in #150):** a started run without Pending batches whose wait is over, also with an Unknown batch, and
  a preview without batches or with only Pending batches and no attempt.
- **What never goes:** a started run with Pending batches, also when its mapping has changed and it can no longer be resumed,
  and a run whose wait is not over yet.
- **A run stored as Running** with only Confirmed and abandoned Sent batches is not selected by the default lines until Resume
  has stored its state.
- The protection is in the deletion (`ODBC Retention Delete ori`), not in the filters, because an administrator can change the
  filters or choose "Apply to all records". It locks the run first, as the ledger does, and skips it when it has changed since
  it was selected. A skipped run does not stop the policy. Each run is one transaction with its batches and record IDs.
- Only that codeunit has the right to delete. Who applies the policy needs `Retention Pol. Admin` and read access to the runs.
- The deletion does not touch the external table. A later, intended send of the same records updates their rows by key
  (section 5, "Why a resend is safe").

**Playbooks.** A playbook runs this path as message steps. It does not own the mapping. How a list, a calculation,
confirmation and a resend fit, and why Run and Resume refuse Omit Commit, is section 9.

## 5. After a timeout

### Why the outcome can be unknown

Business Central waits **Timeout (s)** for the answer and sends the same number to the agent as its SQL timeout
(`ODBCRelayTransport.Codeunit.al`, `TrySend` and `BuildRequest`). Before the SQL starts, the agent may also wait for a
free slot, 30 seconds by default. Business Central can therefore give up while the agent goes on and commits.

Two more facts from the agent code:

- **`affectedRows` is not proof.** The agent turns a negative count, which means "not known", into 0
  (`OperationEngine.cs`, `Math.Max(0, affectedRows)`). Triggers can also change the number.
- **The replay check does not prevent double writes.** It refuses the same envelope twice, but a resend is a new envelope.

### Batch states

Changed in #150. The answer to the send decides the state, and nothing is looked up in the external table.

| State | Meaning | Next |
|---|---|---|
| Pending | Not sent. | Run or Resume sends it. |
| Sent | Committed to the ledger before the call leaves Business Central. | Settle from the answer. After the deadline it counts as Unknown. |
| Confirmed | The agent answered success. | Finished. |
| Unknown | No answer, or an answer that is not a success. | Never sent again by this run. A new preview and run sends the records again. |

| Answer | State |
|---|---|
| Success, with any `affectedRows` | Confirmed |
| 400, 413, 500, 503, 504, any other status, no answer, or an unreadable answer | Unknown |

The agent and Azure Relay cannot be told apart in the transport, so no status proves that nothing was written. `relaySend`
does not prove it either: `HttpClient.Send` also returns false when the time runs out, and the agent may have the request by
then.

- A run stops at the first batch that is not Confirmed. It is Running while any batch is Pending, Completed when all are
  Confirmed, and Unknown when none is Pending and at least one is Unknown.
- **Resume** sends only Pending batches, needs the same version of the mapping and sends each batch once.
- **A batch that cannot be made ready** (a deleted record, a refused value, a source that may not write) stays Pending. The
  reason is stored on the batch.

### The wait

One deadline is used for the block, `retryAfter`, the counts, Resume and retention:

> **Sent at** + the longer of **Outcome wait (min)** and **Timeout (s)** + 1 minute

- While a run is Running or Unknown, no other run writes to the same external table until the deadline of its last send. A run
  that has just started and has not sent yet holds the table in the same way. A Completed run holds nothing back. The refusal is `PreconditionFailed` with `waiting` and `retryAfter`.
- A run without an Unknown batch can itself be resumed at once.
- A Sent batch counts as Unknown when the deadline has passed.
- **The same table** means the same relay connection, alias, schema and table, without regard to case, inside one company.
  Another company, relay connection or alias is not detected.

**Why 15 minutes.** The agent checks the age of a request after it gets a slot, and the default limit is 5 minutes. It stops a
request after its SQL timeout plus 5 seconds. With a 60-second timeout this gives just over 6 minutes, or just over 11 minutes
if the agent's clock is 5 minutes behind, which the agent still accepts. The default is therefore 15 minutes and the minimum 1.

**The wait is a precaution.** It is an assumption and not proof that the first attempt has ended. A shorter wait, or a higher
`MaxRequestAgeMinutes` on the agent, can let an old value overwrite a newer one. It cannot add a row twice.

**A late answer** settles only its own batch: an Unknown batch can become Confirmed. It sends nothing, and it is ignored when
the run has been deleted. A session sends no more batches after the deadline of its own last batch, or when another session has
continued the run. It reads the run again under a lock before each batch is marked Sent.

### Why a new run is safe

- `MERGE` on a unique key updates a row that already arrived and does not add a second one.
- The values are read again, so a new run carries the current values from Business Central.
- It can overwrite a change that another program made to the same row in the meantime. Business Central must therefore own
  every column it sends, and the setup guide says so.

**What is not promised:** a run is not all or nothing. Batches that are confirmed stay when a later batch fails. Customers
that need all or nothing write to a staging table and move the rows with their own job.

## 6. Local SQL Agent: what works today and what would change

| Need | Today (`15c9feb`) | Change |
|---|---|---|
| One INSERT, UPDATE or MERGE with parameters, committed as one transaction | Works | None |
| `?` parameters on SQL Server and ODBC aliases | Works, up to 1,024 | None |
| MERGE with one `;` at the end | Works in both policies | None |
| Look up the result of a batch | Works as an ordinary Query | None |
| Separate write login | Works, as a separate alias | None |
| Writes on or off per alias | Missing: every alias accepts `Execute` | **A1.** `AllowWrites` per alias |
| List of tables an alias may write | Missing: the policy finds table names on SQL Server aliases but only logs them | **A2.** `WriteTables` per alias |
| "Not known" for affected rows | Reported as 0 | **A3.** Return `null`, or a separate flag |
| Tell why a statement failed | Database or driver error: 500 with a correlation ID only. Policy refusal: its reason and status. Timeout: 504. | **A4.** A safe error class, such as constraint or permission |
| Several statements in one transaction | Missing | **A5.** New operation. Not proposed now. |
| PostgreSQL `ON CONFLICT … DO UPDATE`, MySQL `ON DUPLICATE KEY UPDATE` | Refused: the policy sees a second UPDATE. PostgreSQL `ON CONFLICT … DO NOTHING` passes the policy (read in the source, not run). | **A6.** Only if other databases are wanted |

A1 needs care. If it is off by default, existing uses of `Execute` and old write requests stop working after an agent
update. It should log a warning in one version and refuse in the next.

The agent changes belong in Azure DevOps (`BC-PTE-DataMigration`, Local SQL Agent). No work item has been created.

The older agent in `agent/` in this repository is not part of the proposal.

## 7. Texts that promise "read-only"

They change in the same release as the first write message type, not before. A text about one read type stays as it is.

| Place | Today | Change to |
|---|---|---|
| `AGENTS.md:17` | "Agents get read-only access only: never add a message type that writes to an ODBC source." | "Agents read freely within the source limits. They write only through a released write mapping. Never add a message type that accepts SQL, a table or a column for a write, or one that deletes." |
| `.claude/CLAUDE.md:97-99` | "Read-only for agents", "no write message type" | Same rule, with the new types |
| `app/app.json` `brief` and `description` | "read any ODBC data source", "Read-only for agents." | "Reads by default. Writes only through mappings an administrator has released." |
| `README.md:10,12,73` | "agents get read-only access", "four read-only agent message types", "Agents stay read-only" | Describe both paths |
| `ODBCAppStatus.Codeunit.al:23` | "agents can read data but never change it" | Text that depends on whether a write source is enabled |
| `ODBCContractParts.Codeunit.al:300` | "ODBC sources are read-only for agents, including sources that allow AL writes." | "`ODBC.Query.Run` never writes. Writes use a released mapping." |
| `ODBCSourceCard.Page.al:79-82` | Tooltip of **Read only** | Say that it covers the AL API, and point to Purpose |
| `app/docs/*/message-types.md:25`, `app/docs/*/setup.md:32`, `app/docs/*/local-agent.md` | "There is no ODBC write message type" and similar | New text plus a section on writing |
| `app/Help/*/odbc-source.md:15`, `app/Help/*/odbc-sources.md:7` | "clearing it does not allow assistant writes", "their operations always read only" | Still true for a Read source. Say so. |
| `docs/WORKER-E2E-TESTING.md:101` | "There is no write message type" | New text and a safe test table |
| Documentation site `docs/odbc/index.md:16,24`, `docs/odbc/usage/read-data.md:52` and the Icelandic pages | "Assistants have read-only access." | New text and a new guide, "Write data" |
| AppSource listing | Not in this repository. The documentation site has no `listing.md` for ODBC. | Check the live text in Partner Center |

Icelandic translations follow each change. The AppSource description has to change **before** the version is published,
because customers accept the app on that promise.

## 8. Stories

| # | Story | Repository | Depends on |
|---|---|---|---|
| W1 | Public read-policy check for a table, field and user | Foundation | none (approved 23.12.2026) |
| W2 | Purpose and Writes enabled on the source, upgrade test, read types refuse a Write source | ODBC | none (approved 23.12.2026) |
| W3 | Mapping tables, pages, **Check mapping**, Release, new permission sets, protection from Data.Records.Set | ODBC | W2 |
| W4 | Statement builder and batch splitting, tested with the mock transport | ODBC | W3 |
| W5 | Ledger, batch states, outcome check (removed in #150) and resume in AL, no message types | ODBC | W4 |
| W6 | `ODBC.WriteMapping.List` and `ODBC.Write.Preview` | ODBC | W1, W3 |
| W7 | `ODBC.Write.Run`, `ODBC.WriteRun.Get`, `ODBC.WriteRun.Resume`, and the text changes in this repository | ODBC | W5, W6 |
| W8 | Live test on a worker's own database, with a cut connection and a stopped agent | ODBC | W7 |
| W9 | Guide "Write data" and changed read-only texts, in English and Icelandic | Documentation site | W7 |
| A1-A4 | Agent changes from section 6 | Local SQL Agent | not needed for this version (separate agent work item) |
| Later | Insert and Update modes, a sample playbook asset, other databases, larger runs | several | W8 |

### Smallest useful first version

W1 to W9: Upsert, SQL Server, one Business Central table to one external table, 1,000 rows by default. It covers the
common case of keeping a customer, item or price table in another system up to date.

W2 to W6 can be merged one by one, because no message type can write until W7. The Release action can be hidden until then.

**W8 decided whether the first design held.** It had to show these cases with row counts from both databases:

1. The answer is lost after the commit: the batch becomes Confirmed and is not sent again.
2. The agent stops before the commit: the batch becomes Not written, and the resend adds the rows once.
3. The same batch is sent twice on purpose: the row count does not change.
4. The write login is refused on a table outside its permissions.
5. An existing source from version 28.0.0 cannot be used for writing after the upgrade.

The playbook behaviour in section 9 is part of W6 and W7, limited to existing ID arrays or filters. It is not a new
story and it is not an Orchestrator change. Projecting collected objects into an ID array is outside this first version.
A sample playbook asset waits until W8 has shown that the ledger holds.

### Live test results (W8, #130)

History: these results belong to the design before #150, with a run ID and a batch number on every external row. They do not
prove the design without them. That live test is businesscentralal/bifrost-support#310.

Filled in from **Export results** of the harness (#141, `docs/WORKER-E2E-TESTING.md` section 9).

The six other results are from 26.12.2026, and case 2 was run on 27.12.2026 after the test app had been installed again.

| Case | Outcome | Date | Mock or live | ODBC commit | App version | Agent version | Alias | Run ID | Batch states | Rows selected | Total before | Total after | Run rows before | Run rows after | Keys and values | Duration | Note |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1: answer lost after the commit | Pass | 2026-12-26T07:08:21.56Z | live | 3ba4c7090880e6426de312f52a5b0e1eaa33f9e7 | 28.0.1.0 | 1.0.61+15c9feb | w8-write | 7C072B48-D7CB-4DFC-9A8F-ABDC20D60D6B | Unknown -> Confirmed, sends 1 | 3 | 1 | 4 | 0 | 3 | 3 of 3 keys equal in all values, 0 different or unexpected, 0 missing | — | — |
| 2: agent stopped before the commit | Pass | 2026-12-27T16:42:51.773Z | live | 3ba4c7090880e6426de312f52a5b0e1eaa33f9e7 | 28.0.1.0 | 1.0.61+15c9feb | w8-write | A504EB52-E2DB-42F2-9AF8-CBE958E47A58 | Unknown -> Not Written -> Confirmed, sends 2 | 3 | 17 | 20 | 0 | 3 | 3 of 3 keys equal in all values, 0 different or unexpected, 0 missing | — | — |
| 3: same batch sent twice | Pass | 2026-12-26T07:08:23.497Z | live | 3ba4c7090880e6426de312f52a5b0e1eaa33f9e7 | 28.0.1.0 | 1.0.61+15c9feb | w8-write | 16820BF5-366D-4CBE-A0C0-56D9F79C5AB9 | Confirmed -> Not Written (reset by the harness) -> Confirmed, sends 2 | 3 | 4 | 7 | 0 | 3 | 3 of 3 keys equal in all values, 0 different or unexpected, 0 missing | — | The state was reset by the harness. Same run ID, batch number, records, mapping version and content hash. |
| 4: write login refused on table B | Pass | 2026-12-26T07:24:00.123Z | live | 3ba4c7090880e6426de312f52a5b0e1eaa33f9e7 | 28.0.1.0 | 1.0.61+15c9feb | w8-write | 1792A7B8-9106-4691-9665-7C9C17F14D0D | Unknown -> Not Written | 3 | 0 | 0 | 0 | 0 | no rows to compare | — | The write login is refused: never Confirmed. |
| 5: source from 28.0.0 cannot write | Pass | 2026-12-26T06:53:43.95Z | live | 3ba4c7090880e6426de312f52a5b0e1eaa33f9e7 | 28.0.1.0 | 1.0.61+15c9feb | — | 00000000-0000-0000-0000-000000000000 | no run | 0 | — | — | — | — | nothing sent | — | IS29-12 upgrade evidence. Sources made on 28.0.0. W2W8OLD-RO: refused. W2W8OLD-RW: refused. Run was called with an unknown preview ID, because Preview is refused. |
| a: all value types through the second alias | Pass | 2026-12-26T07:08:24.797Z | live | 3ba4c7090880e6426de312f52a5b0e1eaa33f9e7 | 28.0.1.0 | 1.0.61+15c9feb | w8-write-odbc | 57C142E1-495F-4C7D-88A5-03AEC160C9EF | Completed, batches 1 | 10 | 7 | 17 | 0 | 10 | 10 of 10 keys equal in all values, 0 different or unexpected, 0 missing | 296 milliseconds | — |
| b: 1,000 rows to table A2 | Pass | 2026-12-26T08:37:06.233Z | live | 3ba4c7090880e6426de312f52a5b0e1eaa33f9e7 | 28.0.1.0 | 1.0.61+15c9feb | w8-write | 594C2E62-D7D7-46CD-9700-7267DBF8602F | Completed, batches 10 | 1000 | 100000 | 101000 | 0 | 1000 | 1000 of 1000 keys equal in all values, 0 different or unexpected, 0 missing | 3 seconds 627 milliseconds | — |

## 9. Orchestrator, playbooks and Copy Table

Read on 22.12.2026 from Orchestrator `5d7ea8e` and from the two app manifests (`app/app.json` in each repository).
Neither app depends on the other. Both depend only on Foundation.

### 9.1 Can an external table be a Copy Table target?

Not as Copy Table works today, and this proposal does not add that target.

What works as it is:

- The destination is a Business Central table. `Destination Table ID` on `Copy Table Mapping ori` is a table relation to `AllObjWithCaption` (`CopyTableMapping.Table.al`, field 3). The engine opens it with `RecordRef.Open` (`InternalCopyTable.Codeunit.al`, `CopyEntry`).
- Field rules, value maps, the BC transformation rule, validate and insert or modify triggers all write that record (`Copy Field Rule ori`).
- Preview, `expectedCount`, version, ownership, blocked and run history are the Copy Table messages `Orchestrator.CopyMapping.Preview`, `Run`, `Enqueue` and `Orchestrator.CopyRun.Get`.
- `Source Kind` (`Copy Source Kind ori`) is the source side only: Table or Data Exchange Line. It is extensible so a new source can be copied **into** Business Central. It is not a destination kind.
- A run can be atomic. `ExecuteInGroup` writes inside the caller's transaction and never commits on its own. The run row rolls back with that transaction.
- Resume continues from a checkpoint, which is the last source `SystemId` stored after a Business Central batch commit (`SaveCheckpoint`). It does not ask another database whether a statement arrived.

What is missing for an external table: there is no destination that is not a Business Central object, no statement builder, no agent call, and no state for an unknown outcome.

What would have to be different:

- **Keys.** Copy Table matches a Business Central key or a key map of `SystemId` values. An external table needs a unique index that the mapping names, and a key that allows NULL has to be refused. RecordRef cannot open that table.
- **Duplicates after a timeout.** Copy Table's checkpoint means "these source rows are already in the destination", because the destination commit and the checkpoint are one Business Central transaction. An ODBC batch can commit on the other database while Business Central has already given up. The ledger has to keep that batch as Unknown and hold back other runs until the wait is over. Copy Table has no such state.
- **No shared transaction.** An external `MERGE` commits on its own. If a playbook group then rolls back, the Copy Table run row would disappear and the external rows would stay, or the opposite if the ledger committed first. `Atomic` would no longer mean all or nothing with the caller's other writes. Triggers and Validate would not run on the external table.

### 9.2 How a playbook step writes

A playbook step calls one message type. The request is a template. Values from earlier steps are filled in from the workspace (`Playbook JSON Helper ori`). A single step stores fields at `<step no>.<field>` when the step's result log paths name them. A repeated step stores `<step no>.<iteration>.<field>`. The template refers to them as `@10.rowCount`. `@collect:` gathers the iterations of one step into a list.

A local Transform step does not call a message. It maps JSON with Copy, Constant, Negate, Replace Text or Parse JSON (`Transform Operation ori`, `Playbook Transform Exec ori`). It can copy an existing ID array, parse JSON text that already contains that array, or transform a scalar used in a filter. It cannot project an arbitrary array of record objects into an array of ID strings. `ApplyOperation` has no projection operation, `SetOutputPath` builds object properties, and `Playbook JSON Helper ori.ResolveJsonPath` supports named properties and numeric array indexes, not a wildcard projection. Transform does not calculate the column values of the external row. Those values are read again from the mapped Business Central fields at send time, so a playbook cannot push its own values into the `MERGE`.

The first version therefore works like this:

1. An earlier step supplies an array of `SystemId` strings already in the required shape, or supplies a narrower filter. Preview's request sets `systemIds` to that array, or `filter` to a workspace value. Both can only narrow the mapping. `@collect:` returns iteration objects and cannot be passed as `systemIds`. Run does not accept `systemIds`: the preview has frozen the set.
2. `ODBC.Write.Preview` is a read. Its result log paths keep `previewId` and `rowCount`.
3. The run step has a Start condition on the workspace, path `10.rowCount`, operator Less or Equal, and the cap the author typed. If the condition does not hold, the step is cancelled and nothing is sent (`PlaybookRunner.Codeunit.al`, `StartConditionsHold`). The mapping's own row cap still applies.
4. `ODBC.Write.Run` sends `previewId` from `@10.previewId` and `expectedCount` from `@10.rowCount`. Commit After Step stays on.

**Request-shaping example (proposed messages, not an executable playbook).** If step 5 already returns a `systemIds`
array and its result log paths store that array at `5.systemIds`, step 10's preview request can be:

```json
{"mapping":"CUSTOMER-EXPORT","systemIds":"@5.systemIds"}
```

The standalone workspace reference preserves the JSON token type (`ResolveWorkspaceRefs` and
`ResolveStandaloneRefs`). For an illustrative one-ID array, the resolved request is:

```json
{"mapping":"CUSTOMER-EXPORT","systemIds":["11111111-1111-4111-8111-111111111111"]}
```

An empty array remains `[]` and selects nothing. The example assumes a producer of the scalar-ID array; it does not
claim that a particular existing read message returns one. If the producer returns objects such as
`[{"systemId":"11111111-1111-4111-8111-111111111111"}]`, including objects gathered by `@collect:`, the first
version cannot project them into this input. Preview must refuse that shape, not drop `systemIds` and accidentally
select the whole mapping. Use a filter only if it expresses the intended selection within the mapping's allowed
fields; otherwise this playbook path is unsupported. General array projection needs a separately approved future
design and is not hidden work in W6 or W7. With this limit, no Orchestrator object change is needed.

**Do not put `"expectedCount": "@preview"` on the write call.** `Playbook Preview Count ori` removes that marker and calls the same message type once without `expectedCount`. It repeats the call only when the answer is `ConfirmationRequired`, which Foundation raises for an irreversible effect. This write declares `write`, not `irreversible`, so that first call would be the run. Run without `expectedCount` must answer with an error and write nothing. The mistaken shortcut then fails closed.

**Confirmation for a person** is unchanged: preview, then run with `expectedCount`. The mapping card has no Preview or Run action in this version.

**Resend after a failed step.** Run always answers with JSON, including when the run is failed or still unknown. `status` is Success only when every batch is confirmed, otherwise Error with `code`, `error` and `nextStep`; the playbook step therefore needs the Success condition `status` Equals Success. `runStatus` holds the state of the run (Previewed, Running, Completed or Unknown). The answer carries `runId`, `runStatus`, `remainingCount` and `needsAttentionCount`. The runner stores the result log paths from that JSON even when the step fails (`ExecuteSingleStep`), then follows Next Step No. (Failure). That step is `ODBC.WriteRun.Resume` with `runId` from `@20.runId` and `expectedCount` from `@20.remainingCount`. Resume compares the count and sends the Pending batches. Confirmed and Unknown batches are not sent again. If the wait is not over, Resume answers Error with `waiting` true and `retryAfter`, and sends nothing; the playbook stops, and a person or a later run calls Resume again. When nothing is left to send and a batch is Unknown, the way on is a new preview and run of the same records. There is no loop in the first version. If Business Central dies before any JSON is returned, the run card is the way back: Resume, and then a new run if a batch is Unknown.

Run and Resume commit the ledger before each batch, and the other database commits on its own. They cannot sit in a Commit After Step group. `Playbook Effect Guard ori.CommitsOnExecute` is a fixed list of Orchestrator types and does not know these two, so the guard would allow Omit Commit. The two message types refuse the call themselves when Omit Commit is set, and they write nothing in that case. No Orchestrator change is required for that refusal.

### 9.3 Who owns what

| What | Owner | Depends on |
|---|---|---|
| Write mapping, write source, ledger and the `MERGE` | ODBC | Foundation, and the Local SQL Agent at run time |
| Copy Table mapping, its field rules and its run | Orchestrator | Foundation |
| Playbook, workspace, conditions, local transform | Orchestrator | Foundation |
| The decision to call a write from a playbook | The playbook author, as a message step | ODBC, only when that message type is installed |

ODBC keeps working with Orchestrator absent: the pages, the read message types, the AL API, and these write message types. A company without Orchestrator uses the Web Client or an assistant.

Orchestrator keeps working with ODBC absent: Copy Table and playbooks as today. A playbook that names an ODBC message type fails closed when ODBC is not installed, because the type is unknown. That failure is the same as any other missing type. It is not a new dependency.

### 9.4 The two options

| | (a) ODBC owns the mapping, as in sections 1 to 8 | (b) Copy Table Mapping gains an external target |
|---|---|---|
| What is reused | Playbook steps, workspace, conditions, transforms, the confirm gate the playbook already has | Field rules, value maps, BC transforms, preview and run history |
| What is new | The ODBC mapping card, the ledger and the statement builder | A destination that is not a Business Central table, a second write engine, and a ledger for unknown outcomes |
| Transaction | Stated as it is: one batch on the other database, no rollback with Business Central | The atomic promise would have to be withdrawn for that target, or it would be false |
| Timeout | The ledger keeps the batch as Unknown, and a new run sends by key | Copy Table's `SystemId` checkpoint cannot answer this |
| App dependency | None either way | Orchestrator would have to call ODBC, so one app would depend on the other, or both would grow a shared contract |
| ODBC without Orchestrator | Works | The write would live behind Copy Table, so it would not |

**Recommendation: (a).** The cost is a second mapping card, and the first version does not offer Copy Table's transformation rules, value maps or Validate on the way out. Customers who need those rules need a later story; the values in the first version are the stored field values. The cost of (b) is a second engine inside Copy Table, a broken or rewritten atomic promise, and a new dependency, in exchange for a card that still could not settle a timeout. Issue point 1 stands: do not add an ODBC target kind to Copy Table. The source enum stays the place for new sources into Business Central.

### 9.5 What changes in D1 to D5 and W1 to W9

| Item | After this reading |
|---|---|
| D1 | No change. Write message types, under these limits, approved 23.12.2026. |
| D2 | No change at the time. Withdrawn on 28.12.2026 (#150): the external table needs no extra columns. |
| D3 | The answer stays yes. The way a playbook meets it changes: preview step, Start condition, then Run. Not `@preview`. |
| D4 | No change. The database login still protects the first version. |
| D5 | No change. Upsert only. Delete is never offered. |
| W1 to W5 | No change of scope or app. Foundation, then ODBC. |
| W6 | Same app (ODBC). Preview accepts an already-shaped `systemIds` string array, rejects object arrays, and preserves empty-selection semantics. It returns `previewId` and `rowCount` so a playbook can store them. Collection-to-ID projection is out of scope. |
| W7 | Same app (ODBC). Run and Resume always return JSON, refuse Omit Commit, and a failed run carries `runId` and `remainingCount` for the failure step. |
| W8 | No change. The live cases in section 8 still decide whether the ledger holds. |
| W9 | No change. Documentation site, after W7. |
| Orchestrator | No story or object change for the limited input shapes in section 9.2. General array projection is not supplied by this proposal. |

## Coverage of the ruling and the issue

| Asked for | Section |
|---|---|
| Ruling 1: types, parameters, tables, pages, effect, permissions | 1 |
| Ruling 2: mapping, and what an assistant can choose | 2 |
| Ruling 3: separate write source, off by default, safe upgrade | 3 |
| Ruling 4: preview, confirmation, row cap, audit | 4 |
| Ruling 5: timeout, ledger, resend | 5 |
| Ruling 6: Local SQL Agent | 6 |
| Ruling 7: read-only texts | 7 |
| Ruling 8: stories and first version | 8 |
| Issue point 1: no ODBC target in Copy Table Mapping | 9.1 and 9.4. The recommendation is still no. The comparison is the new part. |
| Issue point 2: separate engine, run by a playbook with preview and gate | 1, 2, 4, 9.2 |
| Issue point 3: guarantees and ledger | 5 |
| Issue point 4: all or nothing across batches | 5 (staging table), 6 (A5). A playbook group cannot add it (9.2). |
| Issue point 5: security | 2, 3, 4 |
| Revision: external table as a Copy Table target | 9.1 |
| Revision: playbook list, calculation, confirmation, resend | 9.2 |
| Revision: who owns the mapping, the run and the write | 9.3 |
| Revision: compare (a) and (b) and recommend one | 9.4 |
| Revision: which of D1 to D5 and W1 to W9 change | 9.5 |
