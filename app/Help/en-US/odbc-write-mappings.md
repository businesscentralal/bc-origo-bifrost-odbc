# ODBC Write Mappings

A write mapping says which Business Central table may be written to which table in a SQL Server database, and how. Open the **Bifrost** page, choose **Bifrost ODBC Setup** and then **Write mappings** on [ODBC Sources](odbc-sources.md). You need the permission set `BIFROST ODBCAdm ori`.

The list shows the source table, the external table, the status and the version. Choose **New** or open a line to work on the [mapping card](odbc-write-mapping.md).

An ODBC administrator releases a checked mapping on its card in the Web Client. A released mapping is written to the external database only when it is run with `ODBC.Write.Preview` and `ODBC.Write.Run`.

[Setup guide](../../docs/en-us/setup.md).
