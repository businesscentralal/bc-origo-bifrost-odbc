# ODBC Write Run

The card shows one [write run](odbc-write-runs.md) and its batches. All fields are read-only.

Each batch is stored as Sent before it leaves Business Central. If the answer is lost, nobody can tell from Business Central alone whether the rows arrived. The external table is then the only proof.

| Status of a batch | Meaning |
| --- | --- |
| Pending | Not sent yet. |
| Sent | On its way, or the session ended before an answer came. Treated as Unknown. |
| Confirmed | The rows are in the external table. |
| Unknown | No answer, or an answer that proves nothing. |
| Not written | Nothing was written. Resume sends the batch again. |
| Failed | Three attempts without success. Find the cause and make a new run. |
| Conflict | The number of rows with the mark of this batch is not the number that was sent. Another program has probably changed them. Compare the rows by hand. |

## Actions

You need `BIFROST ODBCWrt ori` for both actions.

- **Check outcome** counts the rows of every batch without a known outcome in the external table. It sends nothing. When no rows are found, the batch stays Unknown until **Outcome wait (min)** on the [ODBC source](odbc-source.md) has passed since it was sent, because the agent may still be working on it.
- **Resume** checks the outcome first. If a batch may still arrive, nothing is sent. Resume also waits when the relay could not be reached. Otherwise it asks, and then sends the batches that are Pending or Not written, in order, and stops at the first one that is not confirmed. A batch keeps its number and its records and carries the current values. Rows that already arrived are updated and not added again.

Resume refuses when the mapping has a new version. If a record has been deleted since the run was made, the batch is not sent and **Not sent because** names the record.

A run is not all or nothing: confirmed batches stay when a later batch fails.

[Setup guide](../../docs/en-us/setup.md).

**Resume** sends nothing while Bifrost setup mode is active, to a person who may not read a mapped or filtered field, or while another run on the same external table is being sent or has a batch without a known outcome.
