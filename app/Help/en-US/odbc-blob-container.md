# ODBC Blob Container

Administrators connect BC to an existing Azure container for temporary transport data here. Open **ODBC Blob Containers** with Alt+Q and choose **New** or open a record.

| Field | What to enter |
| --- | --- |
| Code | Internal identifier, for example `DEMO-BLOB`. |
| Description | A description with no secrets. |
| Storage account | `<storage-account>`, not a URL. |
| Container | `<temporary-container>`, which must already exist in Azure. |
| Authentication type | SAS token or Account key, matching the credential stored. |
| Has key | Whether a secret is stored; it does not verify permissions or expiry. |

Choose **Set secret** to open the [secret dialog](odbc-secret-entry.md). Enter `<blob-sas-token>` or `<storage-account-key>` for the selected type. Do not put the service’s full storage connection configuration in this field.

Next: select the container on the [source card](odbc-source.md) and configure the same container in the local service. See the [Azure guide](../../docs/en-us/azure-setup.md) for permissions and cleanup. This Azure container is separate from Foundation Blob Staging.

[Setup guide](../../docs/en-us/setup.md).
