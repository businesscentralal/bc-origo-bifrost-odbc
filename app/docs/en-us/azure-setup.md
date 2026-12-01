---
title: Prepare Azure Relay and Blob storage
audience: admin, developer
keywords: ODBC, Azure Relay, setup, local agent
locale: en-us
---

# Prepare Azure Relay and Blob storage

Azure administrators use this guide to provision the resources that carry requests between Business Central and the local ODBC agent. The resource sequence is rewritten from Gunnar’s [Azure Setup attachment in issue #7](https://github.com/businesscentralal/bc-origo-bifrost-odbc/issues/7), especially its Azure Relay and storage sections. That document describes a print agent; the ODBC service configuration comes from this repository’s agent implementation. No screenshots or credentials from the attachment are reproduced.

## Create the relay connection

1. In the Azure portal, open **Relays** and create a namespace in the intended subscription, resource group and region. Record its hostname as `<relay-namespace>.servicebus.windows.net`.
2. Open that namespace, choose **Hybrid connections**, and create `<hybrid-connection>`. Keep client authorization required. A hybrid connection is the named route between the sender in BC and the listening service.
3. On that connection, create separate shared access policies: `<bc-send-policy>` with **Send**, and `<agent-listen-policy>` with **Listen**. Avoid distributing the namespace-wide management key. Relay policy names and keys are separate values. See [Azure Relay authorization](https://learn.microsoft.com/en-us/azure/azure-relay/relay-authentication-and-authorization).
4. Give BC the Send policy name and its key through approved secret handling. Give the Windows service its protected Listen connection configuration, including the connection’s EntityPath. Do not paste either credential into a guide or a command line.

| Azure item | Business Central destination |
| --- | --- |
| Namespace hostname | **Azure Relay namespace**: `<relay-namespace>.servicebus.windows.net`, without `https://` or a trailing path. The current client requires the `.servicebus.windows.net` suffix. |
| Hybrid connection name | **Hybrid connection name**: `<hybrid-connection>`. |
| Send policy name | **SAS key name**: `<bc-send-policy>`. This is the policy name, not a generated access token. |
| Send policy key | **Set SAS key**: `<relay-send-key>`. Enter only through the masked dialog. |

The local agent opens an outbound TLS/WebSocket connection on port 443. Allow the required outbound traffic from its machine; do not add an inbound listener port. BC must be allowed to send HTTP requests for the app. A successful local setup check does not prove firewall or Azure authorization access.

## Create a private temporary Blob container

1. Create or select the intended Azure Storage account. Under **Containers**, create `<temporary-container>` with anonymous access disabled. Reserve it for transient ODBC requests/results, separate from business documents.
2. Choose how BC authenticates. **SAS token** uses a scoped, expiring token; **Account key** uses a storage-account access key with broader access. Provision the credential through approved secret handling. Do not put a full URL or connection string in the BC storage account or container fields.
3. A container SAS must permit the actual upload, download and cleanup work: read, create/write and delete blobs in the dedicated container. Use HTTPS and a bounded validity period, and plan renewal before expiry. See [Azure Storage SAS guidance](https://learn.microsoft.com/en-us/azure/storage/common/storage-sas-overview).
4. Enter `<storage-account>` and `<temporary-container>` on the BC blob-container card, select the matching **Authentication type**, and use **Set secret** for `<blob-sas-token>` or `<storage-account-key>`.
5. Provision the service’s protected `BIFROST_ODBC_BLOB_CONNECTION` and `BIFROST_ODBC_BLOB_CONTAINER` for the same account/container. The service uses a storage connection configuration; the BC dialog uses the raw credential appropriate to the selected authentication type. Do not interchange these formats.
6. Set a short storage lifecycle expiry as a fallback for abandoned temporary blobs after a crash. BC removes its temporary files; the agent also removes abandoned response files after ten minutes or clean shutdown. Authentication must allow deletion as well as reading.

Azure Blob is optional for the transport. If you select a container on a source, configure it on the service too. Foundation Blob Staging, used for query-result references, is a separate BC facility and does not make the Azure container a permanent archive.

## Hand over without exposing credentials

Give the BC and Windows administrators the non-secret resource names and where to retrieve each protected credential. Use only placeholders in tickets. Rotate each credential on both sides in a planned service stop/start window; changing a policy name alone does not rotate its key. Keep the source blocked during planned maintenance if callers must be prevented from using it.

Next: complete [Business Central setup](setup.md), then [install the local agent](local-agent.md).
