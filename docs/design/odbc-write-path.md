# ODBC write path: design proposal (#63)

**Status: proposal, not approved.** Nothing here is built. The rule in `AGENTS.md` (no message type writes to an ODBC
source) stays in force until Gunnar approves this document.

The facts below were read in source code on 22.12.2026. No write was run against any database, so statements about
timing and driver behaviour come from the code, not from tests.

| Source | Commit |
|---|---|
| Bifrost ODBC | `80de046` |
| Local SQL Agent (Azure DevOps, `BC-PTE-DataMigration`) | `15c9feb` (the issue quotes `9d78930`) |
| Bifrost Foundation | `b4005d5` |
| Bifrost Orchestrator | `3065d86` |
| Documentation site (`businesscentralal/bifrost`) | `97c60e9` |

## The proposal in short

An administrator defines a **write mapping**: one Business Central table, one external table, the columns and the key.
An assistant can preview a released mapping and run it, and can narrow which records are sent. It never sends SQL and
never names a table or column.

Rows go out in batches. Each batch is one `MERGE` on a business key, so sending a batch twice gives the same result as
sending it once. Every batch is recorded in Business Central before it is sent. After a timeout, the app asks the external table
whether the batch arrived before it sends anything again.

The smallest useful version is **Upsert to SQL Server, up to 1,000 rows per run**, and it needs no change to the Local
SQL Agent. One change in Foundation is needed first (see 1.4).

## Decisions for Gunnar

| # | Question | Recommendation |
|---|---|---|
| D1 | May ODBC get message types that write, under the limits in this document? | Yes, replacing the rule in `AGENTS.md:17` with the text in section 7. |
| D2 | Must the external table have two extra columns for the run ID and batch number? | Yes. Without them the app cannot tell whether a batch arrived after a timeout. A table that cannot be changed is written through a staging table in the customer's database. |
| D3 | Is `expectedCount` always required, even where Bifrost Setup makes confirmation optional? | Yes. The other database has no Business Central undo. |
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
| `ODBC.WriteRun.Resume` | write | Settles batches with an unknown outcome, then sends the ones that are missing. |

Foundation reserves the effect `irreversible` for posting, so these types declare `write`
(`MsgContractMgt.Codeunit.al:111,509`). Foundation's confirmation gate only covers `irreversible` types, so ODBC has to
enforce the confirmation itself (section 4).

### 1.2 Parameters

| Message type | Parameter | Required | Meaning |
|---|---|---|---|
| Preview | `mapping` | yes | Code of a released mapping. |
| Preview | `filter` | no | Extra filter on fields the administrator marked as filterable. It can only narrow the mapping's own filter. |
| Run | `previewId` | yes | The preview to carry out. Usable once, by the same user, for 30 minutes. |
| Run | `expectedCount` | yes | Must equal the number of rows counted again when the run starts. |
| Get, Resume | `runId` | yes | The run. |
| Resume | `expectedCount` | yes | Number of rows still to be sent. |

Unknown parameters are refused. A parameter named `sql`, `table` or `columns` therefore gives an error and is not ignored.

### 1.3 Tables and pages

| Table | Content |
|---|---|
| ODBC Write Mapping | Code, description, write source, source table, table filter, external schema and table, run ID column, batch column, rows per batch, row cap, status (Draft or Released), released by and at. |
| ODBC Write Mapping Field | Business Central field, external column, key yes/no, filterable yes/no, external data type read from the catalogue. |
| ODBC Write Run | Run ID, mapping, mapping version, user, filter, preview time, expected count, status, totals. |
| ODBC Write Batch | Run ID, batch number, status, row count, attempts, sent at, settled at, affected rows, failure stage, content hash. |
| ODBC Write Batch Record | Run ID, batch number, line number, `SystemId` of the source record. No field values. |

Pages: a list and a card for mappings, and a read-only list and card for runs. The run card has **Check outcome** and
**Resume**. The existing ODBC source card gets the fields in section 3. Object IDs are assigned at build time from
73741260..73741299. IDs count per object type, so there is room for these tables and pages.

### 1.4 Permissions

| Permission set | Grants |
|---|---|
| `BIFROST ODBCWrt ori` (new) | Run the five message types. Reads mappings, inserts and changes the ledger. |
| `BIFROST ODBCAdm ori` (new) | Create, change and release mappings, and switch a write source on. |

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
3. Map fields to columns, mark the key, and choose the run ID and batch columns.
4. Choose **Check mapping**, then **Release**. Any later change sets the mapping back to Draft.

**Check mapping** refuses:

- a key that no unique index on the external table covers, or a key column that allows NULL
- a required external column that is not mapped and has no default
- data types that cannot be converted, or a text field longer than its column
- calculated (FlowField), BLOB and Media fields, and fields Foundation keeps from Data.Records messages
- a source table that belongs to the ODBC app or holds Bifröst setup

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
`Write Policy ori.IsRecordsSetTableWriteRestricted`. Release also refuses to run outside a Web Client session.

### The statement

The app builds one statement per batch from the released mapping. Names come only from the catalogue and are quoted.
Values are always parameters.

```sql
MERGE INTO [dbo].[Customer] WITH (HOLDLOCK) AS t
USING (SELECT v.*, CAST(? AS uniqueidentifier) AS [r], CAST(? AS int) AS [b]
       FROM (VALUES (CAST(? AS nvarchar(20)), CAST(? AS nvarchar(100))), (...)) AS v ([No], [Name])) AS s
ON t.[No] = s.[No]
WHEN MATCHED THEN UPDATE SET [Name] = s.[Name], [BifrostRunId] = s.[r], [BifrostBatchNo] = s.[b]
WHEN NOT MATCHED THEN INSERT ([No], [Name], [BifrostRunId], [BifrostBatchNo]) VALUES (s.[No], s.[Name], s.[r], s.[b]);
```

The casts are needed because dates, GUIDs and NULL travel as JSON text or NULL. The form follows the rules in both agent
policies as read: one statement, no comments, and a single `;` at the end. The build must prove it against the real
agent for both providers.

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

1. **Preview** applies the mapping filter and the caller's filter, and counts rows and batches. It lists rows that cannot
   be sent, such as a blank or duplicate key. It stores the count, the mapping version and the filter under `previewId`.
2. **Run** checks the preview, counts again and compares the result with `expectedCount`. If the count or the mapping
   version has changed, nothing is sent and the answer asks for a new preview.
3. `expectedCount` is always required. Foundation's `Confirm` accepts a missing count when the company has switched the
   requirement off (`ConfirmGate.Codeunit.al`), so ODBC checks that it is present before calling it.
4. **Row cap:** 1,000 rows per run by default and 10,000 at most, set on the mapping. More rows than the cap refuses the
   whole run. The app never sends a part of the selection silently.
5. **One run at a time** for each external table.

The count alone does not prove that the same records are selected. Run therefore stores the `SystemId` of every record
before the first batch, and later attempts use that list.

**Batch size.** The agent allows 1,024 parameters per statement and by default a 1 MiB request
(`OperationRequest.cs`, `ConfigModels.cs`). Two parameters carry the run ID and batch number, so ten columns give at most 102 rows
per batch. The app also splits a batch that would pass the size limit after encryption.

**Audit.** The run table shows who ran what, when, with which filter, and what happened to each batch. It holds no field
values and no SQL. Telemetry gets the same metadata. The agent already logs each request with a hash of the SQL. A
retention policy covers finished runs. Runs with an open outcome are never deleted by it.

**Playbooks.** A playbook can chain Preview, a gate and Run. A run commits its ledger before each batch, so it cannot be
part of a playbook group that rolls back. Orchestrator only knows its own committing types from a fixed list
(`PlaybookEffectGuardori.Codeunit.al:59-64`) and would accept this one. `ODBC.Write.Run` and `ODBC.WriteRun.Resume` must
therefore refuse the call themselves when Omit Commit is set.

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

| State | Meaning | Next |
|---|---|---|
| Pending | Not sent. | Send. |
| Sent | Committed to the ledger before the call leaves Business Central. | Settle from the answer. |
| Confirmed | The rows are in the external table. | Finished. |
| Unknown | No answer, or an answer that proves nothing. | Look in the external table. |
| Not written | It is certain that nothing was written. | Send again, at most three attempts. |
| Failed | Three attempts without success. | A person decides. |
| Conflict | Only some of the rows carry this batch's mark. | A person decides. |

If the session dies after Sent was committed, the batch is still Sent when the run is opened again. It is then treated
as Unknown.

### Which answers prove something

| Answer | State |
|---|---|
| Success, and `affectedRows` equals the batch row count | Confirmed |
| Success with any other count | Unknown |
| 400 (statement or request refused), 413 or 503 (no free slot) from the agent | Not written |
| 504, 500, any other status, no answer, or an unreadable answer | Unknown |

The status code alone cannot always show whether the agent or Azure Relay answered. The build must verify that for 400,
413 and 503. A code that cannot be told apart is treated as Unknown.

### Finding out

The app counts the rows in the external table that carry the run ID and batch number:

- **All rows are there:** Confirmed.
- **No rows are there, and the waiting time has passed:** Not written.
- **Some rows are there:** Conflict. One batch is one transaction, so another program has changed the rows since.

**Waiting time.** "No rows" proves nothing while the agent may still be working. The agent checks the age of a request
after it gets a slot, and the default limit is 5 minutes. A request therefore cannot start later than that, and it is
stopped after its SQL timeout plus 5 seconds. With a 60-second timeout this gives just over 6 minutes, or just over
11 minutes if the agent's clock is 5 minutes behind, which the agent still accepts. The proposed default is
**15 minutes**, set on the write source. It must be raised if the agent's `MaxRequestAgeMinutes` is raised.

**Read from the primary database.** Reads on a SQL Server alias use `ApplicationIntent=ReadOnly`. In an availability
group they can reach a replica that is behind, and "no rows" would then be wrong. The write alias must point directly at
the primary server and not at a listener with read-only routing.

### Why a resend is safe

- The batch keeps its number and its list of records.
- `MERGE` on a unique key updates a row that already arrived and does not add a second one.
- The values are read again, so a resend carries the current values from Business Central. If a record has been deleted
  since, the batch stops and the run shows which record is missing.
- A resend can overwrite a change that another program made to the same row in the meantime. The mapped columns must
  therefore be owned by Business Central, and the setup guide must say so.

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
| Tell why a statement failed | 500 with a correlation ID only | **A4.** A safe error class, such as constraint or permission |
| Several statements in one transaction | Missing | **A5.** New operation. Not proposed now. |
| PostgreSQL `ON CONFLICT`, MySQL `ON DUPLICATE KEY` | Refused: the policy sees a second UPDATE | **A6.** Only if other databases are wanted |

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
| W1 | Public read-policy check for a table, field and user | Foundation | approval |
| W2 | Purpose and Writes enabled on the source, upgrade test, read types refuse a Write source | ODBC | approval |
| W3 | Mapping tables, pages, **Check mapping**, Release, new permission sets, protection from Data.Records.Set | ODBC | W2 |
| W4 | Statement builder and batch splitting, tested with the mock transport | ODBC | W3 |
| W5 | Ledger, batch states, outcome check and resume in AL, no message types | ODBC | W4 |
| W6 | `ODBC.WriteMapping.List` and `ODBC.Write.Preview` | ODBC | W1, W3 |
| W7 | `ODBC.Write.Run`, `ODBC.WriteRun.Get`, `ODBC.WriteRun.Resume`, and the text changes in this repository | ODBC | W5, W6 |
| W8 | Live test on a worker's own database, with a cut connection and a stopped agent | ODBC | W7 |
| W9 | Guide "Write data" and changed read-only texts, in English and Icelandic | Documentation site | W7 |
| A1-A4 | Agent changes from section 6 | Local SQL Agent | approval |
| Later | Insert and Update modes, playbook template, other databases, larger runs | several | W8 |

### Smallest useful first version

W1 to W9: Upsert, SQL Server, one Business Central table to one external table, 1,000 rows by default. It covers the
common case of keeping a customer, item or price table in another system up to date.

W2 to W6 can be merged one by one, because no message type can write until W7. The Release action can be hidden until then.

**W8 decides whether the design holds.** It must show these cases with row counts from both databases:

1. The answer is lost after the commit: the batch becomes Confirmed and is not sent again.
2. The agent stops before the commit: the batch becomes Not written, and the resend adds the rows once.
3. The same batch is sent twice on purpose: the row count does not change.
4. The write login is refused on a table outside its permissions.
5. An existing source from version 28.0.0 cannot be used for writing after the upgrade.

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
| Issue point 1: no ODBC target in Copy Table Mapping | The write mapping is a separate engine. Copy Table is not changed. |
| Issue point 2: separate engine, run by a playbook with preview and gate | 1, 2, 4 |
| Issue point 3: guarantees and ledger | 5 |
| Issue point 4: all or nothing across batches | 5 (staging table), 6 (A5) |
| Issue point 5: security | 2, 3, 4 |
