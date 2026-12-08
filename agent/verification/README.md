# Verify BLOB decoding against worker-7's BC SQL database

Run this runner on the Windows worker host with .NET 8, SQL Server ODBC Driver 18 and Windows integrated SQL access. It is fixed to worker-7's `w129-17` database and CRONUS demo company and refuses another database. It runs the actual agent `Database.Execute` query path with `auto` and `listed` under en-US and is-IS, plus the omitted-policy default for notes and pictures. Every response must identify the real database as BC/Tenant and report a version. SQL is read-only. No mounted credentials are needed or printed.

1. Publish the product and test apps from this branch to worker-7's own tenant.
2. Create the test-app fixture `fixtures` (`origo/odbcTests/v1.0`) with `code: XODBCMCP`, then PATCH its `blobEvidence` field to `true`. Codeunit 98151 writes the Record Link note with BC's `Record Link Management.WriteNote`, the sales order's Work Description with `Sales Header.SetWorkDescription`, and an item picture with `MediaSet.ImportStream`. All fixture identifiers begin `XODBC`.
3. From the repository root on the host: `dotnet run --project agent/verification/BcBlobVerification.csproj`. Preserve stdout as evidence at the full Git SHA. It compares all decoded cells with the exact BC fixture values and prints only fixed demo content. Any failure is a failed check. In particular, an uncompressed real note is not proof of AC1.
4. PATCH `blobEvidence` to `false` or DELETE that fixture through BC after verification. This removes the note, sales order and item. Check that no `XODBCBLOB20` records or picture media remain. Never write SQL to seed or clean up.

The public contract's `bytes` counts the bytes passed to the format decoder after decompression, including a BinaryWriter prefix. On an inflation failure it counts the original fallback bytes. ZIP/Office containers are reported as `application/zip`; the container signature alone does not identify a specific Office document type.

For NAV/BC text BLOBs, a UTF-8 or UTF-16LE/BE BOM wins and is stripped. Otherwise a column `codePage` overrides the query-level `codePage`. With neither override, each value uses strict UTF-8 when valid, otherwise MS-DOS 850, the default for NAV/BC text streams. The source collation code page is metadata only. BinaryWriter notes remain UTF-8.

Windows-encoded text needs an explicit 1252 override. The bytes alone cannot reliably distinguish 1252 from 850: without that override, non-UTF-8 Windows bytes decode as 850. This listed policy reads a Windows column alongside a column using the UTF-8/850 default:

```json
{"mode":"listed","columns":{"Description":{"format":"text","codePage":1252},"LegacyText":"text","Note":"binarywriter-text"}}
```

The original string column format remains valid. Object entries accept only `format` and optional `codePage` (integer 1–65535, supported by the agent). `encoding` reports the encoding actually used per cell, such as `nav-compressed+codepage-850`, `utf8` or `utf16le`. Unlisted columns in listed mode stay raw.

For issue #34, the fixture API also creates `ZZT-ODBC34` in test table 98152 (Windows Text and MSDos Text) and a scratch sales order with a UTF-8 Work Description. Read the two BLOB columns in one ODBC query with their 1252/850 overrides. Expected text: `þ ð æ ö á é í ó ú ý Þ Ð Æ Ö Á É Í Ó Ú Ý`; the Work Description appends ` 😀`. Toggle `blobEvidence` off to remove all fixture records. Use only the assigned worker tenant; the existing Windows host runner below is fixed to worker-7 and must not be run by another worker. The #5 round owns the live database checks after Gunnar deploys the corrected agent. Mock or encoder tests do not prove those live checks.


Detection uses exact `$ndo$dbproperty`, `$ndo$tenantproperty`, `$ndo$tenantdatabaseproperty` and `$ndo$tenantdatabaseversion` markers. System-table columns are discovered before reading a version. The application-version locations are documented by [Microsoft](https://learn.microsoft.com/en-us/powershell/module/microsoft.businesscentral.management/start-navdataupgrade). A legacy numeric database format is reported as-is; it is not assumed to be a BC product version. A recognized NAV-family database without a parseable modern product version is reported as NAV. Host verification must confirm the actual BC 29 marker, version, collation, code page, role and company values; catalog-unit fixtures are not that evidence.
