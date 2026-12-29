# ODBC Write Runs

A write run is one use of a [write mapping](odbc-write-mapping.md): the records that were chosen, the batches they were sent in, and what is known about each batch. Open the **Bifrost** page, choose **Bifrost ODBC Setup** and then **Write runs** on [ODBC Sources](odbc-sources.md). You need the permission set `BIFROST ODBCWrt ori` or `BIFROST ODBCAdm ori`.

The list is read-only. It shows who made the run and when, the external table, the status and how many rows are confirmed. It holds no field values and no SQL. Open a line to see the [run and its batches](odbc-write-run.md).

`ODBC.Write.Preview` adds a line with the status Previewed. `ODBC.Write.Run` sends its rows.

## Delete old runs

Runs are kept until an administrator sets up a retention policy. Open **Retention Policies** with Alt+Q, create a policy for the table **ODBC Write Run** and switch it on. The policy gets two lines, which you can change:

| Runs | Period | Counted from |
| --- | --- | --- |
| Previews that were never run | 1 month | **Previewed at** |
| Completed and unknown runs | 1 month | The last change of the run |

The batches and the stored record IDs of a run are deleted with it. Write mappings and the external table are not touched. If the same records are sent again later, the rows with the same key are updated and not added again.

These runs are never deleted, whatever their age and whatever the policy says:

- A run that was started and still has Pending batches. It stays even if its mapping has changed since, so that it can never be resumed.
- A run whose batch may still be writing: the wait after the last send is not over. The policy can delete it later.

A run whose session ended can be stored as Running although nothing is left to send. The default lines do not select it. Choose **Resume** on its [card](odbc-write-run.md) to store its state; nothing is sent.

The person who applies the policy, or the user of its job queue entry, needs the permission set `Retention Pol. Admin` and must be able to read the runs, for example with `BIFROST ODBCAdm ori`. No ODBC permission set gives the right to delete a run by hand.

[Setup guide](../../docs/en-us/setup.md).
