---
title: Troubleshoot ODBC setup and reads
audience: admin, developer
keywords: ODBC, Azure Relay, setup, local agent
locale: en-us
---

# Troubleshoot ODBC setup and reads

Administrators use these checks when setup validation or a read fails. Record the source code, operation and sanitized error; never attach keys, connection strings or raw driver diagnostics.

| Symptom | Check and next action |
| --- | --- |
| Setup pages are missing or cannot be edited | Use Alt+Q with the exact page name. Check installation and ODBC/ Foundation permission assignments. Lists are read-only; open the card to edit. |
| Validate setup reports a missing value | Fill in the named relay field or store the named secret through its action. A selected blob container also needs its secret. Confirm that the source is not blocked. |
| Has key is true but the connection fails | Stored does not mean valid. Check policy names, expiry and Send/Listen permissions without revealing keys. Verify the service is running and outbound traffic is allowed. |
| Driver or connection is unavailable | Check the 64-bit driver and System DSN under the service identity, not an interactive administrator. Confirm the protected connection matches BC exactly and the read identity has only the intended access. |
| Connection changed and detection is blank | Run a connection test to refresh cached identity. Unknown NAV/BC detection can still accompany a working generic ODBC source. |
| No rows or fewer rows than expected | Read the schema; check filters, source database, permissions and positional parameter order. Inspect truncation and row caps. An empty result is valid and still has column metadata. |
| Request is rejected or times out | Use one SELECT with matching scalar parameters, without comments or extra statements. Reduce scope and response size. The bundled agent caps requests at 60 seconds and 10,000 rows. |
| Response has a staging reference instead of rows | The result was explicitly staged or exceeded the inline threshold. Read its reference with the installed staging operations; increasing the threshold cannot bypass agent or staging limits. |
| Blob upload, download or cleanup fails | Verify the same account/container on both sides and credential read/create/write/delete permissions. Check expiry and the storage lifecycle fallback. Do not treat failed cleanup as success. |
| Secret disappeared after using the dialog | Confirming an empty field removes it. Re-enter the protected value through its action; Cancel would have preserved the previous value. |
| Help requires repository access | The unreleased app’s help is in this repository. Use an authorized repository account; there are no public-site ODBC pages yet. A new help file appears on main after merge. |

Next: review the [glossary](glossary.md) or return to [setup](setup.md).
