# ODBC Blob Container

Administrators connect BC to an existing Azure container for temporary transport data here. Open the **Bifrost** page and choose **ODBC Blob Containers**. Then choose **New** or open a record.

| Field | What to enter |
| --- | --- |
| Code | Internal identifier, for example `DEMO-BLOB`. |
| Description | A description with no secrets. |
| Storage account | `<storage-account>`, not a URL. |
| Container | `<temporary-container>`, which must already exist in Azure. |
| Authentication type | SAS token or Account key, matching the credential stored. |
| Has key | Whether a secret is stored; it does not verify permissions or expiry. |

Fill in **Storage account**, **Container** and **Authentication type** first, then choose **Set secret** to open the [secret dialog](odbc-secret-entry.md). Paste one of these:

| Authentication type | What you can paste |
| --- | --- |
| SAS token | The token alone (`sv=...&sig=...`), the token with a leading `?`, the address `https://<storage-account>.blob.core.windows.net/<temporary-container>?<token>` (with or without the container and a file path), or a connection string with `SharedAccessSignature=<token>`. |
| Account key | The key alone, or a connection string with `AccountKey=<key>`. |

Only the token or key is stored. The secret is refused, and the stored key stays as it was, when the address is not `https://<storage-account>.blob.core.windows.net` (paste the token alone), when it names another storage account or container than the card (the message names the field), when no token with exactly one `sig` is found, when a connection string repeats a setting or has both `AccountKey` and `SharedAccessSignature`, or when a SAS token is pasted for Account key or an account key for SAS token. The pasted value is never shown in a message.

After a SAS token is saved, one message lists every warning that applies: the token has expired (`se`), its expiry could not be checked, or it lacks read (`r`) or delete (`d`) rights in `sp`. A token with a stored access policy (`si`) keeps its rights in Azure, so it gets no rights warning; an expiry warning still applies. Confirming an empty field removes the stored key.

A key stored before this check (for example a whole connection string) is not changed automatically. If blob reads fail with refused access, choose **Set secret** and paste it again.

Next: select the container on the [source card](odbc-source.md) and configure the same container in the local service. See the [Azure guide](../../docs/en-us/azure-setup.md) for permissions and cleanup. This Azure container is separate from Foundation Blob Staging.

[Setup guide](../../docs/en-us/setup.md).
