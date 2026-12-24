# ODBC Write Runs

A write run is one use of a [write mapping](odbc-write-mapping.md): the records that were chosen, the batches they were sent in, and what is known about each batch. Open **ODBC Write Runs** with Alt+Q, or choose **Write runs** on [ODBC Sources](odbc-sources.md). You need the permission set `BIFROST ODBCWrt ori` or `BIFROST ODBCAdm ori`.

The list is read-only. It shows who made the run and when, the external table, the status and how many rows are confirmed. It holds no field values and no SQL. Open a line to see the [run and its batches](odbc-write-run.md).

No message type starts a run in this version, so the list is empty until a later version adds one.

[Setup guide](../../docs/en-us/setup.md).
