---
title: ODBC setup terms
audience: admin, developer
keywords: ODBC, Azure Relay, setup, local agent
locale: en-us
---

# ODBC setup terms

Use these terms when following setup and troubleshooting instructions.

| Term | Meaning | Icelandic |
| --- | --- | --- |
| ODBC driver | Software that translates database calls for a particular data source. | ODBC-rekill |
| DSN | Saved ODBC driver configuration; a Windows service needs a System DSN of the matching architecture. | DSN |
| Relay hybrid connection | Named Azure route from BC to the listening local service. | Relay-/hybrid-tenging |
| SAS | Shared access signature; permissions and validity are limited by its policy/token. Relay policy keys and Blob SAS tokens are different inputs. | SAS |
| Blob container | Azure storage container used here for temporary transport files. | Blob-gámur |
| Blob Staging | Foundation’s separate staging facility for a query result returned by reference. | Blob Staging |
| AES key / vector | Matching encryption key and initialization vector configured in BC and the service. The key is secret; the vector is not. | AES-lykill / upphafsvigur |
| Source | BC setup record joining the protected ODBC connection, relay and limits. | Uppspretta |
| DBMS / collation / code page | Database system, sorting rules and character encoding used to interpret source metadata/text. | Gagnagrunnskerfi / röðun / stafasett |
| Operation / message type | A task Bifröst can perform / its developer-facing identifier. | Aðgerð / skilaboðategund |

Next: return to [setup](setup.md).
