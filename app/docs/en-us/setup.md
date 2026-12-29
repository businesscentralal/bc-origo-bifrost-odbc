---
title: Set up Bifröst ODBC
audience: admin, developer
keywords: ODBC, Azure Relay, setup, local agent
locale: en-us
---

# Set up Bifröst ODBC

Administrators use this guide to connect Business Central to an ODBC data source through the local Windows agent. Business Central sends requests over Azure Relay; the agent opens the database connection. An ODBC driver is the software that translates requests for the chosen database, and a DSN is a saved driver configuration.

This app is unreleased. Help stays in this repository and requires repository access; no ODBC pages are published on the public documentation site. The help links become available on the default branch when this change is merged.

## Prepare access

Install Bifrost Foundation and Bifrost ODBC. Complete Foundation setup and its Terms of Use. Assign the appropriate Foundation role and ODBC permissions: **BIFROST ODBCFull ori** maintains setup, while **BIFROST ODBCRead ori** reads setup and runs read operations. Have an Azure administrator provision the resources and a Windows/database administrator install the agent. The database identity must enforce read-only access independently of SQL validation.

## Connect the components

1. Follow [Prepare Azure Relay and Blob storage](azure-setup.md). Keep the relay hostname, hybrid connection name, policy name, storage account and container names; exchange secrets only through the approved secret channel.
2. Open the **Bifrost** page and choose **ODBC Relay Connections**. Choose **New**, enter a code such as `DEMO-RELAY`, and fill in the [relay card](../../Help/en-US/odbc-relay-connection.md). Use **Set SAS key** for the key; never put it in Description.
3. If using Azure Blob for large transport payloads, choose **ODBC Blob Containers** on the **Bifrost** page, choose **New**, and fill in the [container card](../../Help/en-US/odbc-blob-container.md). The container must already exist in Azure.
4. Choose **Bifrost ODBC Setup** on the **Bifrost** page to open **ODBC Sources**, choose **New**, and fill in the [source card](../../Help/en-US/odbc-source.md). Select the relay and optional container. Keep **Read only** enabled. Use the dedicated actions to store the connection string and the agent encryption key. **Validate setup** checks the setup and then runs the connection test, which fills in the Database detection fields.
5. [Install and configure the local agent](local-agent.md) with the same relay, source connection, agent encryption key (`Encryption:Key`) and optional container. The minimum supported agent is Local SQL Agent 1.0.53; older agents are no longer supported. Give each source/security boundary its own listener and key.
6. On the source card choose **Validate setup**. This checks required local setup, then contacts the agent through Azure Relay to test the database connection and refresh the Database detection fields. Resolve any reported setup or connection error, then repeat.
7. In an authorized test environment, use the installed connection-test operation to verify the route to the agent, then inspect the driver and database detection fields on the source card. Read the schema before running a small parameterized query against approved demo data. See [Read operations](message-types.md).

## Set access and limits

| Setting | Effect |
| --- | --- |
| Read only | Enabled by default. The AL API refuses statements that change data. On a write source it also stops writes through released mappings. On a source with purpose Read, assistants can only read even if an administrator clears this field. |
| Purpose | Read (default) or Write, fixed once the source is created. Read message types refuse a write source and `ODBC.Source.List` leaves it out. |
| Writes enabled | Off by default. A user with `BIFROST ODBCAdm ori` can switch it on for a write source in the Web Client. A change of database alias, relay connection or transport switches it off. Assistants then write to the source only through a released write mapping. |
| Outcome wait (min) | Positive value, default 15. Only for a write source. After a batch that got no answer, no other rows are sent to the same external table for this many minutes, and never for less than the timeout plus one minute. It is a precaution, not proof that the first attempt has ended: a shorter wait, or a higher `MaxRequestAgeMinutes` on the agent, can let an old value overwrite a newer one. Raise it if `MaxRequestAgeMinutes` is raised. |
| Blocked | Prevents use of the source. The source may still appear in the source list. |
| Row cap | Defaults to 10,000; must be positive. A query may ask for fewer rows but cannot raise the source cap. The bundled agent also caps results at 10,000. Inspect truncation before treating a result as complete. |
| Timeout (s) | Defaults to 60; must be positive. The bundled agent limits each request to 60 seconds, so a larger source setting cannot extend that limit. |
| Inline result limit (KB) | Defaults to 1,024; range 1–15,360. Larger results go to Foundation Blob Staging and return a reference. This is different from the optional Azure container used during transport. Agent size limits still apply. |

An administrator with `BIFROST ODBCAdm ori` can prepare and check [write mappings](../../Help/en-US/odbc-write-mappings.md) for a write source. An ODBC administrator releases a mapping on its card in the Web Client. Users with `BIFROST ODBCWrt ori` can then preview and run it with the [write message types](message-types.md#writing). Nothing is written until a run.

Agree on these points with the owner of the external table before you release a mapping:

- **Business Central owns every column it sends.** A run adds rows and updates rows with the same key. It overwrites what another program has written in the mapped columns. It never changes the table definition and never deletes a row, and the table needs no extra columns.
- **A lost answer stays unknown.** Bifrost ODBC does not read the external table after a write. Make a new preview and run the same records again; no row is added twice.
- **A run that did not complete holds the table.** No other run writes to the same table until **Outcome wait (min)** has passed since its last send, and never sooner than the timeout plus one minute. The app assumes that the first attempt has ended by then, but cannot prove it.
- **One path to each table.** The app recognises the same table by relay connection, database alias, schema and table name, inside one company. It does not see that another company, relay connection or alias writes to the same table. Use only one of them for each table.

Previews and finished runs are kept until an administrator sets up a [retention policy for write runs](../../Help/en-US/odbc-write-runs.md#delete-old-runs).

## Check the result

A working connection test reports the driver and DBMS identity. Database detection can also identify NAV/BC, collation, code page, platform version, database role and companies. Changing the stored connection invalidates this cache; repeat the connection test to refresh it. Unknown detection alone does not prove that the connection failed.

A masked field or **Has key** indicator proves only that a value is stored. It does not prove that a key is correct or unexpired. If validation succeeds but a real read fails, follow [Troubleshooting](troubleshooting.md). Delete demo records and temporary results created during your checks. Keep credentials out of support requests and screenshots.

Bifröst ODBC reports its setup status (relay connection and ready source) to `Help.Apps.Get`, so an agent can ask what is still missing.

Next: use the [local-agent installation guide](local-agent.md) for service installation, rotation and cleanup.
