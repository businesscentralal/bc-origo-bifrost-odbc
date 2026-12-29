# ODBC Source

Connection strings support up to **1000 characters**, including non-ASCII text. Shorter updates and deletion remove all previously stored encrypted chunks.

Administrators configure a source’s connection and read limits here. Open the **Bifrost** page and choose **Bifrost ODBC Setup**. Then choose **New** or open a record.

| Field or group | Use |
| --- | --- |
| Code and Description | Internal identifier and a description without secrets, for example `DEMO-ODBC`. |
| Purpose | Read (default) or Write. Chosen when the source is created and cannot be changed later. A write source is left out of `ODBC.Source.List` and refused by every read message type. |
| Transport | Select Relay for the local agent. |
| Relay connection | Select an existing [relay connection](odbc-relay-connection.md). |
| Blob container | Optional [Azure container](odbc-blob-container.md) for large transport payloads; configure the same container in the service. |
| Driver / DBMS name | Read-only identity from the last connection test. |
| Database detection | Read-only database kind, collation, code page, platform version, role, companies and detection time. A connection change invalidates cached values; refresh them with a connection test. |
| Read only | Enabled by default. Refuses AL writes. For a source with purpose Read, clearing it does not allow assistant writes; assistants write only through a released mapping on a write source. |
| Writes enabled | Off by default. Only for a write source: only a user with `BIFROST ODBCAdm ori` can switch it on, in the Web Client. The write source needs a database alias and cannot use a connection string stored in Business Central. A change of database alias, relay connection or transport switches it off. Assistants then write to the source only through a released write mapping. |
| Outcome wait (min) | Positive value, default 15. Only for a write source. After a batch that got no answer, no other rows are sent to the same external table for this many minutes, and never for less than the timeout plus one minute. It is a precaution, not proof that the first attempt has ended: a shorter wait, or a higher `MaxRequestAgeMinutes` on the agent, can let an old value overwrite a newer one. Raise it if `MaxRequestAgeMinutes` is raised. |
| Blocked | Prevents use of the source. |
| Row cap | Positive value, default 10,000. The bundled agent also returns at most 10,000 rows. |
| Timeout (s) | Positive value, default 60. The bundled agent does not exceed 60 seconds. |
| Inline result limit (KB) | 1–15,360, default 1,024. Larger results are stored in Foundation Blob Staging and return a reference. |
| Has connection string | Whether a connection string is stored, not its value or validity. |
| Database alias | Alias configured on Local SQL Agent 1.0.53 or later. When set, the sealed v2 payload names the alias, and the connection string is not used. When empty, the stored connection string travels as `connectionString` inside the same sealed payload. Both kinds need the agent encryption key (action **Set agent encryption key**): the agent's `Encryption:Key` (16, 24 or 32 characters, used as UTF-8 bytes). Validation reports a clear error when the key is missing or its length is wrong. |

## Actions

- **Set connection string**: store `<odbc-connection>` in the [secret dialog](odbc-secret-entry.md). It must match an approved service connection exactly.
  A string with `Driver=`, `DSN=` or `FileDSN=` is opened through that ODBC driver on the agent machine (PostgreSQL, SQL Server and others). A string without them is read as a SQL Server (SqlClient) connection string.
- **Set agent encryption key**: store the agent's `Encryption:Key` through the same dialog. Every source needs it.
- **Validate setup**: checks that the source is not blocked and required connection fields and secrets exist, including the selected blob container’s secret. When these local checks pass, it runs the connection test (the `ODBC.Source.Test` message type) through the local agent and Foundation Dispatcher, and fills in the Database detection fields on the open card. A failed local check sends nothing. A failed connection test shows only the safe diagnostic. The minimum supported agent is Local SQL Agent 1.0.53; older agents are not supported.

Next: follow the [setup guide](../../docs/en-us/setup.md) for a safe connection check. See [Troubleshooting](../../docs/en-us/troubleshooting.md) if validation or a read fails.

[Setup guide](../../docs/en-us/setup.md).

Every source, with a database alias or a connection string, needs Local SQL Agent 1.0.53 or later. A connection-string source sends its connection string only as `connectionString` inside the sealed v2 payload; nothing about the connection travels outside the seal, and the older `dbConnectionString` field is never sent. Every request seals the operation, readOnly (true for every read), the row cap, the timeout, query parameters, blobDecoding and the schema object filter inside the v2 envelope, so the agent enforces the same policies as for other sources. An older agent ignores the sealed policies: Business Central then refuses its answer and keeps no rows. Execute stays available only to AL code on a source that is not Read Only.

## Text BLOB encoding

For NAV/BC text BLOBs, a UTF-8 or UTF-16LE/BE BOM wins and is stripped. Otherwise a column `codePage` overrides the query-level `codePage`. With neither override, each value uses strict UTF-8 when valid, otherwise MS-DOS 850, the default for NAV/BC text streams. The source collation code page is metadata only. BinaryWriter notes remain UTF-8.

Windows-encoded text needs an explicit 1252 override. The bytes alone cannot reliably distinguish 1252 from 850: without that override, non-UTF-8 Windows bytes decode as 850. This listed policy reads a Windows column alongside a column using the UTF-8/850 default:

```json
{"mode":"listed","columns":{"Description":{"format":"text","codePage":1252},"LegacyText":"text","Note":"binarywriter-text"}}
```

The original string column format remains valid. Object entries accept only `format` and optional `codePage` (integer 1–65535, supported by the agent). `encoding` reports the encoding actually used per cell, such as `nav-compressed+codepage-850`, `utf8` or `utf16le`. Unlisted columns in listed mode stay raw.

Blob failures show a safe reason for refused access (401/403), a missing container or response (404), no connection or another transfer failure, with an action to take. Available HTTP status and known storage error codes are shown; storage identifiers and provider response bodies are hidden. See [Troubleshooting](../../docs/en-us/troubleshooting.md).
