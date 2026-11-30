# Verify BLOB decoding against worker-7's BC SQL database

Run this runner on the Windows worker host with .NET 8, SQL Server ODBC Driver 18 and Windows integrated SQL access. It is fixed to worker-7's `w129-17` database and CRONUS demo company and refuses another database. It runs the actual agent `Database.Execute` query path with `auto` and `listed` under en-US and is-IS. SQL is read-only. No mounted credentials are needed or printed.

1. Publish the product and test apps from this branch to worker-7's own tenant.
2. Create the test-app fixture `fixtures` (`origo/odbcTests/v1.0`) with `code: XODBCMCP`, then PATCH its `blobEvidence` field to `true`. Codeunit 98151 writes the Record Link note with BC's `Record Link Management.WriteNote`, the sales order's Work Description with `Sales Header.SetWorkDescription`, and an item picture with `MediaSet.ImportStream`. All fixture identifiers begin `XODBC`.
3. From the repository root on the host: `dotnet run --project agent/verification/BcBlobVerification.csproj`. Preserve stdout as evidence at the full Git SHA. It compares all decoded cells with the exact BC fixture values and prints only fixed demo content. Any failure is a failed check. In particular, an uncompressed real note is not proof of AC1.
4. PATCH `blobEvidence` to `false` or DELETE that fixture through BC after verification. This removes the note, sales order and item. Check that no `XODBCBLOB20` records or picture media remain. Never write SQL to seed or clean up.

The public contract's `bytes` counts the bytes passed to the format decoder after decompression, including a BinaryWriter prefix. On an inflation failure it counts the original fallback bytes. ZIP/Office containers are reported as `application/zip`; the container signature alone does not identify a specific Office document type.

NAV 2009 R2 text encodings are covered by fixed OEM 850/861 and Windows 1252 fixtures in `agent/tests/LegacyCodePageTests.cs`, including þ, ð, æ and ö. Set `blobDecoding.codePage` to the known code page for the query source, with `auto` or a listed `text` column. The option is applied uniformly to plain text, including NAV-compressed text; BinaryWriter strings always use UTF-8. The agent never chooses an encoding by inspecting each value.
