# ODBC Sources

Administrators find configured ODBC sources here. Open the **Bifrost** page and choose **Bifrost ODBC Setup**. A source joins a relay connection, optional blob container, protected database connection and limits.

The list shows **Code**, **Description**, **Relay connection**, **Read only** and **Blocked**. A blocked source stays visible but cannot be used. The list itself is read-only.

Choose **New** or open a record to complete the [source card](odbc-source.md). Keep read-only access enabled for assistants; on a read source their operations always read only. They write only through a released mapping on a write source. Next: validate setup on the card before testing connectivity.

**Write mappings** opens the [write mappings](odbc-write-mappings.md). Only a user with `BIFROST ODBCAdm ori` sees it.

[Setup guide](../../docs/en-us/setup.md).
