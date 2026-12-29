# ODBC Relay Connection

Administrators define the route from Business Central to the local agent here. Open the **Bifrost** page and choose **ODBC Relay Connections**. Then choose **New** or open a record.

| Field | What to enter |
| --- | --- |
| Code | Internal identifier, for example `DEMO-RELAY`. |
| Description | A description with no secrets. |
| Azure Relay namespace | `<relay-namespace>.servicebus.windows.net`, without a scheme or path. |
| Hybrid connection name | The connection name configured in Azure. |
| SAS key name | The name of BC’s Send access policy. |
| Has key | Whether a secret is stored; it does not verify validity. |

Choose **Set SAS key** to open the [secret dialog](odbc-secret-entry.md) and store `<relay-send-key>`. The key is held in company-scoped isolated storage and is never displayed again. The local service uses a separate Listen policy for the same hybrid connection.

Next: select this connection on the [source card](odbc-source.md). If Azure resources are missing, follow the [Azure guide](../../docs/en-us/azure-setup.md).

[Setup guide](../../docs/en-us/setup.md).
