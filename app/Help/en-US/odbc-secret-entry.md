# Enter Secret

The masked input accepts up to **1000 characters**, including non-ASCII text. Connection strings are stored in encrypted chunks when encryption is enabled.

Administrators use this dialog to store one secret without revealing the previous value. It opens from **Set SAS key**, **Set secret**, **Set connection string** or **Set agent encryption key** on an ODBC card.

Enter the value in the masked **Secret** field and choose **OK**. The action that opened the dialog stores it in company-scoped isolated storage; the previous value is not loaded into the field. **Cancel** leaves the stored value unchanged. **Confirming an empty field removes the stored secret**; it does not mean “keep the previous value.”

Help examples use placeholders only, such as `<relay-send-key>`, `<blob-sas-token>`, `<odbc-connection>` and `<agent-encryption-key>`. Never put real values in descriptions, support requests or screenshots.

Next: return to the card and check its secret-present indicator. This confirms storage only, not connection validity. Then validate setup on the [source card](odbc-source.md).

[Setup guide](../../docs/en-us/setup.md).
