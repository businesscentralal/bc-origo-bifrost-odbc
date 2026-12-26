# ODBC Write Mapping

The card maps one Business Central table to one SQL Server table.

1. Choose a source table, and set a table filter if only some records may be sent.
2. Choose a write source: an [ODBC source](odbc-source.md) with the purpose Write and a database alias. Then choose the external table.
3. Choose the run ID column (uniqueidentifier) and the batch number column (int). The external table must have both. The app fills them and uses them later to see whether a batch arrived.
4. Add a line for each field, choose its external column and mark the key.
5. Choose **Check mapping**.

| Field | Use |
| --- | --- |
| Status | Draft or Released. Any change sets the mapping back to Draft. So does a new database alias, relay connection or transport on the source. |
| Table filter | Which records can be sent. Blank means all. Choose **Set table filter** to change it. |
| Row cap | Largest number of rows in one run: 1 to 1,000. |
| Rows per batch | How many rows go in one batch. The default is 100. |
| Key | The key columns must be exactly the columns of one unique index, and none may allow NULL. |
| Filterable | A caller may narrow the selection with a filter on this field. |
| External data type | The type that **Check mapping** last read. |

## Check mapping

The check reads the catalogue of the external database and lists everything to correct at once. It writes nothing there. It reports, for example:

- a missing run ID or batch number column, or one of the wrong type
- a required column that is not mapped and has no default
- a field that does not fit its column, or a column that SQL Server fills itself
- calculated, BLOB and media fields, and tables and fields that Bifröst does not let messages read

A note about a code page does not have to be corrected: some characters can be lost in a char or varchar column.

If the text says that the external table could not be checked, the catalogue was not read. Check the [source](odbc-source.md) with **Validate setup** first. End Bifröst setup mode before you run the check.

## SQL preview

When **Check mapping** has read the data types of all fields, the card shows the statement for one row. Each `?` stands for one value; the values themselves are never shown.

## How values are written

- A date and time is always written in UTC, also to a datetime2 column.
- An empty date or time becomes NULL. Empty text stays empty text.
- A value that its column would round or cut is refused, and so is a closing date. Nothing is changed on the way.

Choose **Release** when Check mapping finds nothing to correct. Only an ODBC administrator can release, in the Web Client. Users with `BIFROST ODBCWrt ori` then run the mapping with `ODBC.Write.Preview` and `ODBC.Write.Run`.
