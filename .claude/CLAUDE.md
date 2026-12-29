# Extension: Bifrost ODBC

## Customer
Origo / AppSource

## Prefix
(none - objects use raw names with the mandatory `ori` suffix inside the `Origo.Bifrost.ODBC` namespace; same as Bifrost Subscription Billing)

## Namespace
Origo.Bifrost.ODBC (tests: Origo.Bifrost.ODBC.Test)

## Object ID Range
App:   73741220-73741299 (one range of 80 IDs, Architect 24.12.2026, #129; before that 73741260-73741299, top of Public 6, ranges artifact, Gunnar 03.12.2026, moved to the top of the block 04.12.2026; moved from 10035485-10035534, which now belongs to Orchestrator)
Tests: 98100-98199 (workbook sheet Test App Ranges, row 99014)

| Type | ID | Name |
| --- | --- | --- |
| Codeunit | 73741262 | ODBC Call Metadata ori |
| Codeunit | 73741263 | ODBC Page Key ori |
| Test codeunit | 98196 | ODBC Guard Rights Tst ori (#145) |
| Test permission set | 98194 | ODBC No Role Tst ori (#145) |
| Test codeunit | 98173 | ODBC Paged Read Tst ori (#62 pageKey) |
| Codeunit | 73741265 | ODBC Failure Stage ori |
| Test codeunit | 98168 | ODBC Failure Stage Tst ori |
| Test codeunit | 98169 | ODBC Result Limit Tst ori (#102 HTTP 413 -> LimitExceeded) |
| Test codeunit | 98167 | ODBC Response 98 Tst ori |
| Test codeunit | 98166 | ODBC Telemetry 96 Tst ori |
| Codeunit | 73741260 | ODBC Registration ori |
| Codeunit | 73741261 | ODBC Blob Failure ori |
| Test codeunit | 98164 | ODBC Blob Failure Tst ori |
| Codeunit | 73741264 | ODBC Blob Key Parser ori |
| Test codeunit | 98165 | ODBC Blob Key Tst ori |
| Test codeunit | 98172 | ODBC Query Format Tst ori (#61 format raw/csv, failOnTruncate) |
| Permission set | 73741261 | BIFROST ODBC ori |
| Permission set | 73741262 | BIFROST ODBCFull ori |
| Permission set | 73741263 | BIFROST ODBCRead ori |
| Permission set extension | 73741264 | ODBC Full Role ori |
| Permission set extension | 73741265 | ODBC Read Role ori |
| Enum | 73741275 | ODBC Blob Auth Type ori |
| Table | 73741266 | ODBC Relay Connection ori |
| Table | 73741267 | ODBC Blob Container ori |
| Table | 73741268 | ODBC Source ori |
| Page | 73741269 | ODBC Relay Connection Card ori |
| Page | 73741270 | ODBC Relay Connections ori |
| Page | 73741271 | ODBC Blob Container Card ori |
| Page | 73741272 | ODBC Blob Containers ori |
| Page | 73741273 | ODBC Source Card ori |
| Page | 73741274 | ODBC Sources ori |
| Codeunit | 73741276 | ODBC Secret Mgt ori |
| Codeunit | 73741277 | ODBC Setup Validation ori |
| Page | 73741278 | ODBC Secret Entry ori |
| Enum | 73741279 | ODBC Secret Kind ori |
| Codeunit | 73741280 | ODBC Client ori |
| Codeunit | 73741281 | ODBC Reader ori |
| Interface | (no ID) | ODBC Transport ori |
| Enum | 73741282 | ODBC Transport ori |
| Codeunit | 73741283 | ODBC Relay Transport ori |
| Codeunit | 73741285 | ODBC Envelope ori |
| Codeunit | 73741284 | ODBC Blob Transport ori |
| Enum extension | 73741286 | ODBC Message Type ori |
| Codeunit | 73741287 | ODBC Src List Impl ori |
| Codeunit | 73741288 | ODBC Src Test Impl ori |
| Codeunit | 73741289 | ODBC Schema Get Impl ori |
| Codeunit | 73741290 | ODBC Query Run Impl ori |
| Codeunit | 73741291 | ODBC Message Handler ori |
| Codeunit | 73741292 | ODBC Contract Parts ori |
| Codeunit | 73741293 | ODBC Read Statement ori |
| Page extension | 73741294 | ODBC Bifrost ori (Bifrost ori, Setup → Bifrost ODBC Setup, promoted in Category_Setup) |
| Enum | 73741294 | ODBC Database Kind ori |
| Enum | 73741295 | ODBC Database Role ori |
| Codeunit | 73741296 | ODBC Database Info ori |
| Codeunit | 73741297 | ODBC App Status ori (OnGetAppStatus subscriber for Help.Apps.Get) |
| Codeunit | 73741298 | ODBC Source Test Run ori |
| Codeunit | 73741299 | ODBC Upgrade ori |
| Enum | 73741260 | ODBC Source Purpose ori |
| Table | 73741260 | ODBC Admin Gate ori (no records; write permission marks the ODBC administrator) |
| Permission set | 73741260 | BIFROST ODBCAdm ori |
| Codeunit | 73741266 | ODBC Write Guard ori |
| Enum | 73741261 | ODBC Mapping Status ori |
| Enum | 73741262 | ODBC Write Run Status ori |
| Enum | 73741263 | ODBC Write Batch Status ori |
| Table | 73741261 | ODBC Write Mapping ori |
| Table | 73741262 | ODBC Write Mapping Field ori |
| Table | 73741263 | ODBC Write Run ori (filled by ODBC Write Ledger ori, #127) |
| Table | 73741264 | ODBC Write Batch ori (filled by ODBC Write Ledger ori, #127) |
| Table | 73741265 | ODBC Write Batch Record ori (filled by ODBC Write Ledger ori, #127) |
| Page | 73741261 | ODBC Write Mappings ori |
| Page | 73741262 | ODBC Write Mapping Card ori |
| Page | 73741263 | ODBC Write Mapping Fields ori |
| Permission set | 73741266 | BIFROST ODBCWrt ori |
| Codeunit | 73741267 | ODBC Mapping Guard ori (back to Draft; closes the tables for Data.Records.Set) |
| Codeunit | 73741268 | ODBC Mapping Check ori |
| Codeunit | 73741269 | ODBC Mapping Release ori (the only code that stores Released) |
| Codeunit | 73741270 | ODBC Write Catalogue ori |
| Codeunit | 73741271 | ODBC Mapping Lookup ori |
| Codeunit | 73741272 | ODBC Write Statement ori (#126, the MERGE of a mapping) |
| Codeunit | 73741273 | ODBC Write Value ori (#126, one field to one parameter) |
| Codeunit | 73741274 | ODBC Write Batches ori (#126, checks all records and splits them) |
| Codeunit | 73741275 | ODBC Write Send ori (#127, commits Sent and then sends one batch) |
| Codeunit | 73741278 | ODBC Write Ledger ori (#127, the only code that changes run records) |
| Codeunit | 73741279 | ODBC Write Run Mgt ori (#127, start and resume; #150, the wait between runs) |
| Page | 73741264 | ODBC Write Runs ori (#127) |
| Page | 73741265 | ODBC Write Run Card ori (#127) |
| Page | 73741266 | ODBC Write Run Batches ori (#127) |
| Test codeunit | 98182 | ODBC Write Run Tst ori (#127) |
| Codeunit | 73741286 | ODBC Map List Impl ori (#128) |
| Codeunit | 73741282 | ODBC Write Prev Impl ori (#128) |
| Codeunit | 73741294 | ODBC Write Contract ori (#128) |
| Codeunit | 73741295 | ODBC Write Preview ori (#128) |
| Test codeunit | 98183 | ODBC Write Preview Tst ori (#128) |
| Codeunit | 73741256 | ODBC Write Run Impl ori (#129) |
| Codeunit | 73741257 | ODBC Write Get Impl ori (#129) |
| Codeunit | 73741258 | ODBC Write Resume Impl ori (#129) |
| Codeunit | 73741259 | ODBC Write Exec ori (#129) |
| Test codeunit | 98184 | ODBC Write Message Tst ori (#129) |
| Codeunit | 73741220 | ODBC Retention ori (#136, registers write runs for Retention Policies) |
| Codeunit | 73741221 | ODBC Retention Delete ori (#136, the only code that deletes run records) |
| Codeunit | 73741222 | ODBC Install ori (#136) |
| Codeunit | 73741223 | ODBC Mapping Delete ori (#149, field lines go with their mapping without drafting it) |
| Enum extension | 73741220 | ODBC Reten. Pol. Deleting ori (#136) |
| Test codeunit | 98190 | ODBC Retention Tst ori (#136) |
| Test codeunit | 98185 | ODBC Write Exec Probe ori (#129) |
| Test codeunit | 98186 | ODBC Lost Answer ori (#141) |
| Test enum extension | 98187 | ODBC Lost Answer ori (#141, values 98186 and 98187) |
| Test table | 98188 | ODBC Live Setup ori (#141) |
| Test table | 98189 | ODBC Live Result ori (#141) |
| Test codeunit | 98191 | ODBC Live Harness ori (#141) |
| Test page | 98192 | ODBC Live Harness ori (#141) |
| Test codeunit | 98193 | ODBC Live Harness Tst ori (#141) |
| Test page | 98195 | ODBC Live Results ori (#141) |
| Test page | 98180 | ODBC Write Fixture Setup ori (#128) |
| Test codeunit | 98181 | ODBC Write Batches Tst ori (#126) |
| Test table | 98180 | ODBC Write Fixture ori (#126) |
| Test permission set | 98180 | ODBC Write Test ori (#126) |
| Test codeunit | 98176 | ODBC Mapping Check Tst ori (#125) |
| Test codeunit | 98177 | ODBC Mapping Guard Tst ori (#125) |
| Test codeunit | 98178 | ODBC Mapping Lib ori |
| Test codeunit | 98179 | ODBC Setup Mode Probe ori |
| Test codeunit | 98174 | ODBC Write Source Tst ori (#124) |
| Test codeunit | 98175 | ODBC Client Type Stub ori |
| Test codeunit | 98163 | ODBC Validate Test Tst ori |
| Test codeunit | 98160 | ODBC App Status Tst ori |
| Test codeunit | 98153 | ODBC Encoding 34 Tst ori (#34 scratch writers and cleanup) |
| Test fixture table | 98152 | ODBC Encoding Fixture ori (Windows/MSDos BLOBs, #34) |
| Test fixture codeunit | 98151 | ODBC Blob Fixture ori |
| Test codeunit | 98150 | ODBC Blob Decode Tst ori |
| Test codeunit | 98140 | ODBC Messages Tst ori |
| Test API page | 98141 | ODBC MCP Fixture ori |
| Test codeunit | 98142 | ODBC Staging Cap Stub ori |
| Test codeunit | 98143 | ODBC Bifrost Tst ori |
| Test codeunit | 98144 | ODBC Envelope Tst ori |
| Test codeunit | 98120 | ODBC Client Tst ori |
| Test enum extension | 98121 | ODBC Mock Transport ori |
| Test codeunit | 98122 | ODBC Mock Transport ori |
| Test codeunit | 98105 | ODBC Object Range Tst ori |
| Test codeunit | 98103 | ODBC Role Refusal Tst ori (#147) |
| Test codeunit | 98102 | ODBC Setup Tst ori |
| Test codeunit | 98100 | ODBC Scaffold Tst ori |
| Test permission set | 98101 | ODBC Setup Test ori |

Every new object is added to this table in the same PR.

## Product scope (epic businesscentralal/bifrost-support#36, Gunnar's decisions 25.11.2026)
- Read any ODBC data source next to the customer's Business Central through the **Bifröst local agent** (an on-premises
  Windows service using the ODBC driver manager) over **Azure Relay** hybrid connections; large results through Azure Blob.
- BC never opens a database connection itself. Connection strings / DSNs are stored in IsolatedStorage and sent
  AES-encrypted end to end; they never appear in a response, log or help text.
- Agents read freely within the source limits. They write only through a released write mapping. Never add a message type that accepts SQL, a table or a column for a write, or one that deletes.
  Read types: `ODBC.Source.List`, `ODBC.Source.Test`, `ODBC.Schema.Get`, `ODBC.Query.Run`. Write path types:
  `ODBC.WriteMapping.List`, `ODBC.Write.Preview`, `ODBC.Write.Run`, `ODBC.WriteRun.Get`, `ODBC.WriteRun.Resume`.
  `Execute` exists only as an AL API for PTEs and migration code, refused on sources
  marked Read Only (the default).
- Reference implementation of the relay/AES/blob transport: Origo Data Migration (ADO BC-PTE-DataMigration,
  `app/src/General/SQL Sync`). Rewrite to Bifröst standards; never copy-paste.

## Setup Notifications
Setup notifications live **only** on Bifröst Foundation's `Setup ori` page. This app never raises a `Notification` of its own.
It registers with Foundation through `App Registry ori.OnRegisterApps` (`app/src/Common/ODBCRegistration.Codeunit.al`).

## Target BC Version
28.0 (application 28.0.0.0, platform 28.0.0.0, runtime 17.0)

## Source Control
Platform: GitHub
Organization: businesscentralal
Repository: bc-origo-bifrost-odbc
Default branch: main

## Dependencies
- Bifrost Foundation (`7505e808-6e52-4b96-a328-82573391297a`, 28.0.26.0)

App ID `a83ef9e7-287e-4a1d-922c-c30686c4fd5d`, test app ID `9ba2022b-f908-46b7-a42d-312f204d0e15`.

## Naming Rules
- Every object carries the `ori` suffix (AppSource mandatory affix), max 30 characters; permission set names max 20.
- Message type names have three parts: `Domain.Entity.Action`, domain `ODBC`.
- Icelandic captions use "Bifröst".

## Development Standards
This project follows the **Origo BC Development Standards** (https://github.com/OrigoSoftwareSolutions/bc-dev-standards).
Before writing any AL code, load `origo-bc-al-coding-standards`, `origo-bc-test-writer`, `origo-bc-documentation-writer`.
- Namespace at the top of every file; XML documentation on every object and non-local procedure
- Bilingual captions (en-US + is-IS) via `Comment = 'is-IS=...'`; regenerate `app/Translations/Bifrost ODBC.is-IS.xlf` with `tools/Update-IcelandicXlf.ps1`
- Implementation = code + tests + documentation (contract chapters of `Msg Contract ori`)

## Message Type Conventions
- One enum extension of Foundation's `Message Type ori`; keys are the published API contract and are never renamed.
- Each type has an Impl codeunit implementing `Msg Interface ori`, `Msg Discovery ori` and `Msg Contract ori`.
- Help text is public: no customer names, tenant ids, internal hosts, connection strings or credentials.

## Test App Rules
- A codeunit that subscribes to events on `Message Argument ori` needs `InherentPermissions = X` and `InherentEntitlements = X`; test 98196 checks it (#145).
- Unit tests never need credentials and never call a relay: use the mock relay client (interface + enum in setup).
- Every message type is tested in languages 1033 and 1039.
