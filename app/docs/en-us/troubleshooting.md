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
| Setup pages are missing or cannot be edited | The ODBC pages do not come up in search (Alt+Q). Open them from the **Bifrost** page: **Bifrost ODBC Setup**, **ODBC Relay Connections** or **ODBC Blob Containers**. An action is shown only to a user who may open its page. If it is missing, check installation and ODBC/ Foundation permission assignments. Lists are read-only; open the card to edit. |
| Validate setup reports a missing value | Fill in the named relay field or store the named secret through its action. A selected blob container also needs its secret. Confirm that the source is not blocked. |
| Has key is true but the connection fails | Stored does not mean valid. Check policy names, expiry and Send/Listen permissions without revealing keys. Verify the service is running and outbound traffic is allowed. |
| Driver or connection is unavailable | Check the 64-bit driver and System DSN under the service identity, not an interactive administrator. Confirm the protected connection matches BC exactly and the read identity has only the intended access. |
| Connection changed and detection is blank | Run a connection test to refresh cached identity. Unknown NAV/BC detection can still accompany a working generic ODBC source. |
| No rows or fewer rows than expected | Read the schema; check filters, source database, permissions and positional parameter order. Inspect truncation and row caps. An empty result is valid and still has column metadata. |
| Request is rejected or times out | Use one SELECT with matching scalar parameters, without comments or extra statements. Reduce scope and response size. The bundled agent caps requests at 60 seconds and 10,000 rows. |
| Response has a staging reference instead of rows | The result was explicitly staged or exceeded the inline threshold. Read its reference with the installed staging operations; increasing the threshold cannot bypass agent or staging limits. |
| Blob access was refused (HTTP 401/403) | Check that the stored account key or SAS matches the authentication type, has read and delete permissions, and has not expired. Use the container card's **Set secret** action to correct it. |
| Blob container or response file was not found (HTTP 404) | Check that Business Central and the agent use the same storage account and container and that the temporary response has not already been removed. |
| No connection to the Blob service | Check outbound access, DNS and TLS. Retry only after connectivity is restored. |
| The call to the Blob service could not be made from Business Central | Turn on Allow HttpClient Requests for the ODBC app (Extension Management > the ODBC app > Configure), then for System Application, which reads the blob. Then check the outbound rules of the environment. The app never changes the setting. |
| The cause of the Blob failure could not be determined | Open Extension Management, choose System Application, then Configure, and turn on Allow HttpClient Requests; then turn it on for the ODBC app. After that check outbound access, DNS and TLS for the Blob service, then retry. The app never changes the setting. |
| Another Blob transfer failure | Check the container configuration and service availability. The error includes HTTP status and a known storage error code when available. It never includes storage addresses, identifiers, credentials or response bodies. |
| Blob cleanup failed | The read is refused rather than reported as successful. After access is restored, remove leftover responses through the app. When both read and cleanup fail, the original read reason is shown. |
| Secret disappeared after using the dialog | Confirming an empty field removes it. Re-enter the protected value through its action; Cancel would have preserved the previous value. |
| Help requires repository access | The unreleased app’s help is in this repository. Use an authorized repository account; there are no public-site ODBC pages yet. A new help file appears on main after merge. |

Next: review the [glossary](glossary.md) or return to [setup](setup.md).

### Telemetry

`ODBC-0001` and `OnCallCompleted` include `responseTransport` (`inline`/`blob`) and `blobCleanup` (`none`/`deleted`/`failed`). A failed `ODBC.Query.Run` or `ODBC.Schema.Get` also records `failureStage` (`relaySend`, `relayStatus`, `replyUnreadable`, `agentError`, `agentVersion`, `invalidResponse` or `bcProcessing`) and, for `relayStatus` only, `failureHttpStatus` (the HTTP status number). These are metadata only, without agent text, relay bodies, file IDs, blob names, URLs, SQL or data.
