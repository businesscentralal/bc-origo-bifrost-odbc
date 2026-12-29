# ODBC Write Run

The card shows one [write run](odbc-write-runs.md) and its batches. All fields are read-only.

Each batch is stored as Sent before it leaves Business Central. The answer of the agent decides what happens next. The external table is never read during or after a run.

| Status of a batch | Meaning |
| --- | --- |
| Pending | Not sent yet. |
| Sent | On its way. When the session ended before an answer came, the batch counts as Unknown once the wait is over. |
| Confirmed | The agent answered success. |
| Unknown | No usable answer came. The rows may or may not have been written. |

| Status of the run | Meaning |
| --- | --- |
| Previewed | Nothing has been sent. |
| Running | Rows are left to send, or an answer is not stored yet. |
| Completed | All batches are Confirmed. |
| Unknown | Nothing is left to send, and at least one batch is Unknown. |

A run stops at the first batch that is not Confirmed. It is not all or nothing: confirmed batches stay.

## Resume

**Resume** asks first and then sends the Pending batches in order, with the current values. It never sends a batch a second time. You need `BIFROST ODBCWrt ori`.

Resume sends nothing:

- while a batch of this run or another run may still be writing to the same external table. The message says when you can try again.
- when the mapping has a new version
- while Bifröst setup mode is active
- when you may not read a mapped or filtered field.

If a batch cannot be made ready, for example because a record has been deleted, it stays Pending and **Not sent because** gives the reason.

## When a batch is Unknown

1. Wait until the outcome wait has passed. Until then **Resume** sends nothing, and the message says when you can try again.
2. Resume the run if it still has Pending batches.
3. Make a new preview with the same selection as in this run, and run it. Rows are updated by key, so no row is added twice.

The Unknown batch stays Unknown in the old run.

The wait is **Outcome wait (min)** on the [ODBC source](odbc-source.md), and never shorter than the timeout plus one minute. It is a precaution and does not prove that the first attempt has ended.

[Setup guide](../../docs/en-us/setup.md).
