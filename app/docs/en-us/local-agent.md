---
title: Install and configure the local ODBC agent
audience: admin, developer
keywords: ODBC, Azure Relay, setup, local agent
locale: en-us
---

# Install and configure the local ODBC agent

Windows and database administrators install the agent beside the ODBC data source. Use the maintained [agent installation instructions](../../../agent/docs/install.en-US.md) for the service commands, protected environment settings, database restrictions, operation and cleanup; that guide owns the installation procedure.

## Before installation

1. Prepare [Azure Relay and optional Blob storage](azure-setup.md) and the [BC source](setup.md).
2. Obtain an approved signed Windows x64 bundle and verify its publisher and checksum. This repository contains source and build scripts; it does not by itself prove that a signed release artifact is available. If none is supplied, stop deployment and obtain the approved artifact from the release owner.
3. Install the matching 64-bit ODBC driver. If using a DSN, make it a 64-bit **System DSN** available to the service identity. Use a database identity restricted to reading the intended tables and catalog.
4. Provision protected service-specific settings, then register and start the Windows service as described in the installation guide. Do not put secret values into commands, global environment variables, diagnostics or screenshots.

## Match BC and the service

The minimum supported agent is Local SQL Agent 1.0.53. Older agents are no longer supported.

| BC setting | Service setting |
| --- | --- |
| Relay hostname and hybrid connection | `BIFROST_ODBC_RELAY_CONNECTION`: protected Listen connection configuration for the same route. BC uses a separate Send policy/key. |
| Set connection string | Must exactly match the approved connection configuration. For a read-only deployment use `BIFROST_ODBC_READ_CONNECTION`. |
| Set agent encryption key | The agent's `Encryption:Key`: 16, 24 or 32 characters. Every request is sealed with it. |
| Blob container | Optional `BIFROST_ODBC_BLOB_CONNECTION` and `BIFROST_ODBC_BLOB_CONTAINER` for the same storage destination. |

Leave `BIFROST_ODBC_WRITE_CONNECTION` unset for a read-only deployment. It is needed for the AL Execute API and for writes through released write mappings; `ODBC.Query.Run` never uses it. A different database connection cannot be substituted merely because a payload decrypts successfully.

## Verify and maintain

Validate BC setup, then test the connection and a small parameterized read in an authorized test environment. Verify row caps and database read-only permissions. Stop the service before rotating configuration; update both sides together and restart. Remove test records and temporary files. See the installation guide’s **Install and operate** and **Blob protocol and cleanup** sections for the complete sequence.

Next: inspect the installed [read operations](message-types.md), or use [Troubleshooting](troubleshooting.md) if the connection fails.
