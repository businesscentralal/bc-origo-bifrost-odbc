# Worker guide: end-to-end SQL test through the Local SQL Agent

This guide is for Bifröst development workers (Codex and Claude Docker workers on the worker host ORI1058). It shows how to run an end-to-end SQL test from Business Central through Azure Relay and the **Local SQL Agent** to the SQL Server database of your own BC tenant. It is internal and does not go on the public documentation site. Customer setup is in the public `odbc/usage/setup` page and in the in-app help under `app/docs/`.

> **Never paste secrets.** Do not paste the relay Send key, the agent encryption key, the AES key or IV, the blob SAS or connection string, or any live connection string into an issue, a PR, a comment, a log, a screenshot, a test or this repository. Refer to a value by its location (a file path and key name), never by its content.

## Path

Business Central never opens the database connection itself. The path is:

1. Business Central: the ODBC setup pages, the public AL API (`ODBC Client ori`) and the `ODBC.*` message types.
2. An Azure Relay hybrid connection. BC calls it with the **Send** rule; the agent listens with the **Listen** rule.
3. **Local SQL Agent 1.0.53 or later**, the Windows service `LocalSQLAgent` on ORI1058. It supports ODBC and the Bifröst operations `Query`, `Execute`, `GetSchema` and `TestConnection`. Agents older than 1.0.53 are not supported.
4. The database: the SQL Server instance on ORI1058 (`localhost` from the agent's point of view), or another ODBC engine the agent reaches through a 64-bit Windows ODBC driver.

Every request is a Local SQL Agent v2 sealed envelope: the JSON body is encrypted with AES-CBC and authenticated with HMAC-SHA256 under the agent encryption key. A source names the database in one of two ways (see [section 3](#3-choose-the-source-mode)):

- **Database alias**: the source sends an alias. The agent resolves it to a connection string in its own configuration (`SqlAgent:Databases`).
- **Caller connection string**: the source has no alias. BC seals the connection string it stores in IsolatedStorage. The agent accepts it only when `SqlAgent:AllowCallerConnectionString` is enabled.

The standalone **BifrostODBC** Windows service (story #4, the `agent/` folder) is retired (decision d-20261203-odbc-listener-which). Do **not** install, build or register a `BifrostODBC` service on ORI1058. Only `LocalSQLAgent` runs on that host.

## Prerequisites

- Your own local BC 29 tenant (for example `w129-NN` on BC290 or `is29-NN` on BC290IS), with Bifröst Foundation, Bifröst ODBC and, for test runs, the ODBC test app published at tenant scope. Never use another worker's tenant, Origo Demo UAT or a production tenant.
- Permission set `BIFROST ODBCFull ori` (or one that includes it) for the user who maintains the setup.
- Read access to the worker settings file `/run/agent-secrets/local-sql-agent/local-sql-agent.ori1058.json` (section 1).
- A way to run commands on the Windows host ORI1058 (`sqlcmd` with Windows authentication) for the sanity check and for creating and dropping the test table.

## 1. Read the ORI1058 settings

The agent setup on ORI1058 writes its settings to `local-sql-agent.ori1058.json`. In a worker container the file is mounted read-only at:

```text
/run/agent-secrets/local-sql-agent/local-sql-agent.ori1058.json
```

The same folder holds the setup `README.md` and the setup and update scripts. The file is **secret**. Read single keys only when you enter them in BC; never print, copy, commit or log the whole file. To see its structure without the values, list only the key names:

```bash
node -e 'const j=require("/run/agent-secrets/local-sql-agent/local-sql-agent.ori1058.json");const w=(o,p)=>{for(const k of Object.keys(o)){const v=o[k];if(v&&typeof v==="object"&&!Array.isArray(v))w(v,p+k+".");else console.log(p+k)}};w(j,"")'
```

The keys you need:

| Key | Use in BC |
| --- | --- |
| `relay.namespace` | **ODBC Relay Connection**: Azure Relay namespace. |
| `relay.connectionName` | **ODBC Relay Connection**: hybrid connection name. |
| `relay.sendKeyName` | **ODBC Relay Connection**: SAS key name (the Send rule). |
| `relay.sendKey` | **ODBC Relay Connection** > **Set SAS key** (secret). |
| `encryption.key` | **ODBC Source** > **Set agent encryption key** (secret). |
| `blobStorage.container` | **ODBC Blob Container**: container name (optional, for large requests and responses). |
| `blobStorage.connectionString` | **ODBC Blob Container** > **Set secret** (secret, optional). With **Authentication type** SAS token, paste the SAS token alone (`sv=...&sig=...`), with or without a leading `?`, the `https://<account>.blob.core.windows.net/...?<token>` address, or this connection string as it is; only the token is stored. With Account key, paste the key alone or a connection string with `AccountKey=`. **Storage account** and **Container** on the card must match the account and container the value names, or the value is refused. |
| `tests[].name` / `tests[].dbAlias` | The aliases configured on the agent, for example `localhost-master` and a `tenant-…` alias. |
| `serviceAccount` | The Windows identity the agent runs as. That identity, not your own account, needs the SQL login (section 6). |

`encryption.iv` and `encryption.algorithm` belong to the old AES envelope. Bifröst ODBC no longer uses them; do not enter them anywhere.

Enter each secret in the masked dialog of its BC action, in the Web Client of your own tenant. Do not send a secret through MCP or a message type: the Foundation stores message requests.

## 2. Find your tenant database

The SQL database of a BC tenant is named after its **tenant id**. For your local BC 29 tenant this is the tenant name in the Web Client URL (`?tenant=w129-NN`), and the database is `w129-NN`. The blob verification runner in `agent/verification/` uses the same rule for `w129-17`. Use only your own tenant id; never a leftover or another worker's tenant. Confirm the database exists with the sanity check in section 4 before you go on.

## 3. Choose the source mode

**Database alias (preferred).** The alias names a connection string in the agent's `appsettings.json` (`SqlAgent:Databases`). BC sends only the alias. Use an alias that already exists (see `tests[].name` / `tests[].dbAlias`). If your tenant database has no alias yet, ask for one on the issue: an administrator adds it on the host with `Add-SqlAlias.ps1` from the settings folder. Workers do not edit the agent configuration.

**Caller connection string.** Leave **Database alias** empty and use **Set connection string**. The agent refuses a caller connection string unless `SqlAgent:AllowCallerConnectionString` is enabled in its `appsettings.json`; the 1.0.53 update script logs the value as `AllowCallerConnectionString=`. BC tells the agent which provider to use: a string with `Driver=`, `DSN=` or `FileDSN=` goes through ODBC, any other string through SqlClient (#53). For the local SQL Server use the SqlClient form:

```text
Server=localhost;Database=<tenantId>;Integrated Security=True;TrustServerCertificate=True;
```

To test SQL Server through ODBC, use the driver `{SQL Server}`: `Driver={SQL Server};Server=localhost;Database=<tenantId>;Trusted_Connection=Yes;`. On 22.12.2026 `{ODBC Driver 18 for SQL Server}` was answered with HTTP 500 on ORI1058.

Replace `<tenantId>` only. Do not add `UID` or `PWD`: the connection uses Windows integrated authentication as the agent's service identity. `Server=localhost` is from the agent's point of view on ORI1058, not from inside a Linux worker container.

The shared test sources use these modes. Read the values in place; never copy them into evidence.

| Source name | Mode | Value location (file and key only) |
| --- | --- | --- |
| `nav2016-demo` | Caller connection string; not an alias on the agent | `/run/agent-secrets/testdata/odbc-sources.json`: `sources[0].connectionString` (name in `sources[0].name`). |
| `localhost-master` | Database alias | `/run/agent-secrets/local-sql-agent/local-sql-agent.ori1058.json`: `tests[0].name`. This entry has no `dbAlias` key. |
| `bifrost-odbc-postgres` | Caller connection string | No structured key; follow `/run/agent-secrets/testdata/odbc-postgres/README.txt`. The password is the content of `reader.txt` in the same folder. |

`bifrost-odbc-postgres` names the fixture, not an agent alias or a required source code in BC.

**PostgreSQL.** A shared PostgreSQL 17 fixture (`bifrost-odbc-postgres`, database `bifrost_test`, table `items` with 2,000 synthetic rows) runs on ORI1058. The login and details are in `/run/agent-secrets/testdata/odbc-postgres/README.txt`; use the read-only login that the README describes, never the admin login. Reach it by caller connection string, with the driver name `PostgreSQL Unicode(x64)`. Do not add an alias, change agent settings, or stop or recreate the container. Expected results:

- `ODBC.Source.Test`: `dbmsName` `PostgreSQL`, `databaseKind` `Other`. `driverName` is the driver file the ODBC driver reports (`PSQLODBC35W.DLL`), not its registered name.
- `ODBC.Schema.Get` with `objectFilter` `items`: one table in schema `public` with its columns and PostgreSQL type names (`int4`, `varchar`, `numeric`, `date`, `bool`).
- `ODBC.Query.Run`: a `bool` column comes back as the text `"0"` or `"1"`, the psqlODBC default.
- A write through `ODBC.Query.Run` is refused by the app before transport (`InvalidParameter`, `sql`). A write through the AL procedure `ODBC Client ori`.`Query` reaches the agent, which refuses it because the request is read-only: "The Local SQL Agent refused the statement: a read-only request accepts queries only."

**Other engines.** ORI1058 runs Linux Docker containers only. For MySQL or another engine, start the test container on demand with its port bound to `127.0.0.1`, reach it by caller connection string through the matching 64-bit Windows ODBC driver, and stop the container right after the run. SQLite needs no container: a local `.db` file and the SQLite3 ODBC driver.

## 4. Sanity check on the host

On ORI1058, as your own Windows account:

```text
sqlcmd -S localhost -E -d <tenantId> -Q "SELECT DB_NAME(), SUSER_SNAME()"
```

Expect `DB_NAME()` to be your tenant id and `SUSER_SNAME()` to be the account that ran `sqlcmd`. This proves that the database exists and that SQL Server answers on `localhost`. It does **not** prove that the agent's service identity can read the database; section 6 covers that, and `ODBC.Source.Test` in section 5 is the real check.

Also confirm that the `LocalSQLAgent` service is running and is version 1.0.53 or later (the update script reports the version it installed).

## 5. Configure the source in BC

In the Web Client of your own tenant:

1. **ODBC Relay Connection**: code, `relay.namespace`, `relay.connectionName`, `relay.sendKeyName`, then **Set SAS key** with `relay.sendKey`. **Has key** becomes Yes; the key is never shown again.
2. Optional **ODBC Blob Container** for requests or responses above 64 KB: code, storage account, `blobStorage.container`, authentication type, then **Set secret**.
3. **ODBC Source**: a dedicated code and description for this test, the relay connection, the optional blob container, and either **Database alias** or **Set connection string** (section 3). Then **Set agent encryption key** with `encryption.key`. Keep **Read only** = Yes and **Blocked** = No; keep the default row cap and timeout unless the test needs other values.
4. **Validate setup**. It runs the local checks and then `ODBC.Source.Test` through the Foundation Dispatcher. On success the Database detection fields on the card are filled (kind, collation, code page, platform version, database role, company names). On failure it shows only the safe diagnostic.

Then use the message types: `ODBC.Source.List`, `ODBC.Source.Test`, `ODBC.Schema.Get` and `ODBC.Query.Run`. `ODBC.Query.Run` is read-only: it accepts one `SELECT` (or read-only `WITH`) with positional `?` parameters and sends `readOnly=true`. Writes through message types need a released write mapping (`ODBC.Write.Preview`, `ODBC.Write.Run`); test them only against a disposable test table with a unique key. `Execute` is AL only, on a source that is not read only.

**Troubleshooting.** If an existing BC source sends an alias that the agent does not know, `ODBC.Source.Test` returns the general `PreconditionFailed` answer "The ODBC read could not be completed." First check the source mode against the table in [section 3](#3-choose-the-source-mode): a caller connection string source must leave **Database alias** empty and use **Set connection string**. This general error can have other causes; it does not prove that the alias is unknown. A source code that does not exist in BC gives `RecordNotFound` instead.

## 6. SQL login for the agent's service identity

`sqlcmd -E` uses **your** account. The agent connects as its service identity (`serviceAccount` in the settings file). For a trusted connection that identity needs a login and a read-only user in your tenant database. Ask an administrator on the host to run, with the identity from `serviceAccount`:

```sql
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'<serviceAccount>')
    CREATE LOGIN [<serviceAccount>] FROM WINDOWS;
GO
USE [<tenantId>];
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'<serviceAccount>')
    CREATE USER [<serviceAccount>] FOR LOGIN [<serviceAccount>];
ALTER ROLE [db_datareader] ADD MEMBER [<serviceAccount>];
GO
```

Bifröst ODBC needs read access only. Do not grant `db_datawriter`, `db_owner` or DDL rights for an ODBC test.

## 7. End-to-end test with your own data

Tests build all their data from raw data up. Do not depend on CRONUS demo rows or on leftovers.

Because `ODBC.Query.Run` is read-only and the source is read only, create and drop the test table with `sqlcmd` on the host, not through a message type.

1. Prepare a uniquely named throwaway table (never a BC company table):

   ```sql
   CREATE TABLE dbo.BifrostOdbcE2E_<runId> (Id int NOT NULL PRIMARY KEY, Marker nvarchar(50) NOT NULL);
   INSERT INTO dbo.BifrostOdbcE2E_<runId> (Id, Marker)
       VALUES (1, N'e2e-<runId>'), (2, N'e2e-<runId>-second');
   ```

2. Through BC, in English (1033) and Icelandic (1039):
   - `ODBC.Source.Test` succeeds and returns the database identity.
   - `ODBC.Schema.Get` with `objectFilter` `BifrostOdbcE2E_<runId>` returns the table and its columns.
   - `ODBC.Query.Run` with `SELECT Id, Marker FROM dbo.BifrostOdbcE2E_<runId> WHERE Id = ?` and `parameters` `[1]` returns one row with marker `e2e-<runId>`.
   - Separately, `ODBC.Query.Run` with `SELECT Id, Marker FROM dbo.BifrostOdbcE2E_<runId> ORDER BY Id` and `maxRows: 1` returns only the row with `Id = 1` and `truncated: true`, because the query matches both seeded rows.
   - A write statement through `ODBC.Query.Run` is refused before transport.

3. Clean up, also after a failure:

   ```sql
   DROP TABLE IF EXISTS dbo.BifrostOdbcE2E_<runId>;
   ```

   Delete the test ODBC source, relay connection and blob container records from your tenant when the test is done, so no secret stays stored. If a blob container was used, check that no `request-` or `response-` blobs of your run remain.

## 8. Evidence

The PR **Current state** comment records:

- the full commit SHA, your tenant (not its database contents), the agent version and the source mode (alias or caller connection string);
- the message types run in 1033 and 1039, with passed, failed and skipped counts;
- that the test created its own table `dbo.BifrostOdbcE2E_<runId>` and dropped it;
- Web Client screenshots of the setup in English and Icelandic if the UI changed, with no secret, connection string or key visible.

Never include a secret, a connection string, a SAS token or the contents of the settings file in the evidence.

## 9. Live test of the write path (#130)

The harness follows the rules of #150: the external tables have no marking columns, and rows are found by their keys. The live
run is businesscentralal/bifrost-support#310.

The test app holds the harness: page **ODBC Live Harness**. It does not come up in search (Alt+Q), and no other page
opens it. Open it by its page number: add `page=98192` to the query string of your Web Client address, keeping `tenant`
and `company`, for example `https://<server>/<instance>/?tenant=<tenant>&company=<company>&page=98192`. The second test
page, **ODBC Write Fixture Setup**, opens the same way with `page=98180`. The harness needs the test app of
the same version as the product app. A **mock** run (**Live run** off) answers every external call itself. It proves the
harness, not the design. No test codeunit makes a live call.

### Before the start (database administrator)

Create three tables. Table B is the one that the write login may not write to.

```sql
CREATE TABLE dbo.w8_a  (KeyNo nvarchar(20) NOT NULL PRIMARY KEY, Name nvarchar(100) NULL, IntValue int NULL,
    DecValue decimal(38,20) NULL, DateValue date NULL, GuidValue uniqueidentifier NULL, EmptyValue datetime2(7) NULL);
SELECT * INTO dbo.w8_a2 FROM dbo.w8_a WHERE 1 = 0;
ALTER TABLE dbo.w8_a2 ADD PRIMARY KEY (KeyNo);
SELECT * INTO dbo.w8_b FROM dbo.w8_a WHERE 1 = 0;
ALTER TABLE dbo.w8_b ADD PRIMARY KEY (KeyNo);
```

| Alias (planned name) | Login rights |
|---|---|
| `w8-write` and `w8-write-odbc` | `SELECT`, `INSERT`, `UPDATE` on `w8_a` and `w8_a2`; `SELECT` on `w8_b`; no write on `w8_b` |
| `w8-read` | `SELECT` only, on all three tables. The harness cannot prove this; the administrator confirms it |

For case 5, make two sources by hand on version 28.0.0, one with **Read only** set and one with it cleared, and then
upgrade. Their codes are inputs.

### Run

1. Fill in the inputs: **Live run**, the standing relay connection (its code must not start with `XW8`; the harness never
   changes it), the three aliases, the schema, the three tables, the two old sources, the ODBC commit and the agent
   version. None has a default in a live run. **Prepare** and **Start** refuse a live run when one is empty, or when an
   old source does not exist. After **Prepare** only the schema, the tables and the old sources can be changed, and after
   **Start** nothing, until **Clean up**.
2. **Prepare** creates 1,000 synthetic customers, the sources and the results. All test records start with `XW8`. It
   refuses to run while such records exist.
3. Set the agent encryption key on each of the sources `XW8W`, `XW8O`, `XW8L` and `XW8R` with **Set agent encryption
   key** on the source card. The harness never reads or copies a key.
4. **Start** checks the inputs, the keys, the connections and the mappings before it sends test data. It then runs
   cases 1, 3, 4, 5 and checks a and b. Cases 1 and 4 leave a batch Unknown on purpose. If it stops before that, for example on a wrong table name, correct the input and
   choose **Start** again. The keys stay.
5. After the outcome wait of case 1 (15 minutes by default), and with the agent running, choose **Send case 2**. Before that
   the harness sends nothing and shows the time. The harness creates the run, counts the external rows and then asks you
   to stop the agent. Stop it, answer **Yes**, and start the agent again after the send. **No** sends nothing; choose
   **Send case 2** again later.
6. After the outcome wait of case 2, choose **Continue**. Resume must leave the batches of cases 2 and 4 Unknown. Case 2 then
   sends the same records in a new run. You can close the page and do this in a later session.
7. **Export results** downloads the table for #130 and section 8 of `docs/design/odbc-write-path.md`.

| Case | What must hold |
|---|---|
| 1 | The answer is lost after the commit. The batch stays Unknown, and the harness finds the rows by key. |
| 2 | The agent is stopped. The batch stays Unknown. After the wait a new run of the same records adds the rows once. |
| 3 | The same records are sent in a second run. The number of rows does not change. |
| 4 | The write login is refused on table B. The batch is Unknown and no row is there. |
| 5 | A source from version 28.0.0 cannot write. |

The harness counts and compares the rows through its own read source. The write path reads nothing back.

### Clean up

When all seven results are Pass, the harness removes its test records by itself. After a failure choose
**Clean up**. It shows one count for each type, and each must be 0. Removing a source also removes its key. Results stay
until **Clear results**, and
**Prepare** refuses while tested results exist. The harness deletes nothing in the external database: drop the three tables after the results
have been read.
