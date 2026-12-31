namespace Origo.Bifrost.ODBC;

/// <summary>
/// Card for one ODBC Blob Container record. The secret is entered through a dialog and is never shown again.
/// </summary>
page 73741271 "ODBC Blob Container Card ori"
{
    Caption = 'ODBC Blob Container', Comment = 'is-IS=ODBC blob-gámur';
    ContextSensitiveHelpPage = 'odbc-blob-container';
    PageType = Card;
    ApplicationArea = All;
    SourceTable = "ODBC Blob Container ori";
    Extensible = false;
    UsageCategory = None;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General', Comment = 'is-IS=Almennt';
                field("Code"; Rec."Code")
                {
                    ToolTip = 'Specifies the code of the blob container. If a blob read fails, turn on Allow HttpClient Requests for System Application (Extension Management > System Application > Configure) and then for this app.', Comment = 'is-IS=Tilgreinir kóða blob-gámsins. Ef blob-lestur mistekst skaltu kveikja á Leyfa HttpClient-beiðnir fyrir System Application (Viðbótastjórnun > System Application > Setja upp) og síðan fyrir þetta forrit.';
                }
                field("Description"; Rec."Description")
                {
                    ToolTip = 'Specifies a description of the blob container.', Comment = 'is-IS=Tilgreinir lýsingu blob-gámsins.';
                }
                field("Storage Account"; Rec."Storage Account")
                {
                    ToolTip = 'Specifies the storage account.', Comment = 'is-IS=Tilgreinir geymslureikninginn.';
                }
                field("Container Name"; Rec."Container Name")
                {
                    ToolTip = 'Specifies the name of the container.', Comment = 'is-IS=Tilgreinir heiti gámsins.';
                }
                field("Auth Type"; Rec."Auth Type")
                {
                    ToolTip = 'Specifies how Business Central authenticates against the container.', Comment = 'is-IS=Tilgreinir hvernig Business Central auðkennir sig gagnvart gámnum.';
                }
                field(HasSecretField; HasSecret)
                {
                    Caption = 'Has key', Comment = 'is-IS=Lykill til';
                    ToolTip = 'Specifies whether the secret is stored. The secret itself is never shown.', Comment = 'is-IS=Tilgreinir hvort leyndarmálið er geymt. Leyndarmálið sjálft er aldrei sýnt.';
                    Editable = false;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(SetSecret)
            {
                Caption = 'Set secret', Comment = 'is-IS=Setja leyndarmál';
                ToolTip = 'Enters the key. For SAS token, paste the token (sv=...&sig=...), with or without a leading ?, the https://<account>.blob.core.windows.net address with the token after ?, or a connection string with SharedAccessSignature. For Account key, paste the key or a connection string with AccountKey. Only the token or key is stored, in isolated storage, and it is never shown again.', Comment = 'is-IS=Setur inn lykilinn. Fyrir SAS-tóka skaltu líma inn tókann (sv=...&sig=...), með eða án ? fremst, slóðina https://<account>.blob.core.windows.net með tókanum á eftir ? eða tengistreng með SharedAccessSignature. Fyrir reikningslykil skaltu líma inn lykilinn eða tengistreng með AccountKey. Aðeins tókinn eða lykillinn er geymdur, í einangraðri geymslu, og hann er aldrei sýndur aftur.';
                Image = EncryptionKeys;
                Promoted = true;
                PromotedCategory = Process;
                PromotedOnly = true;

                trigger OnAction()
                begin
                    EnterSecret();
                end;
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        UpdateIndicator();
    end;

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        HasSecret := false;
    end;

    local procedure UpdateIndicator()
    var
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
    begin
        HasSecret := SecretMgt.HasSecret(Rec.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret);
    end;

    local procedure EnterSecret()
    var
        KeyParser: Codeunit "ODBC Blob Key Parser ori";
        SecretEntry: Page "ODBC Secret Entry ori";
        Warnings: Text;
    begin
        CurrPage.SaveRecord();
        if Rec.Code = '' then
            Error(SaveFirstErr);
        if SecretEntry.RunModal() = Action::OK then begin
            // #87: any accepted form is reduced to the token or key; a refusal errors before anything is stored.
            Warnings := KeyParser.ApplySecret(Rec, SecretEntry.GetSecretText());
            UpdateIndicator();
            if Warnings <> '' then
                Message('%1', Warnings);
        end;
        UpdateIndicator();
    end;

    var
        HasSecret: Boolean;
        SaveFirstErr: Label 'Enter a code before you set a secret.', Comment = 'is-IS=Sláðu inn kóða áður en þú setur leyndarmál.';
}
