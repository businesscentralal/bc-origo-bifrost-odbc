namespace Origo.Bifrost.ODBC;

/// <summary>Issue #87: turns the Blob key forms Azure gives into the one credential the transport uses, and refuses the rest.</summary>
/// <remarks>Accepted for a SAS token: the token alone, the token with a leading ?, an https://&lt;account&gt;.blob.core.windows.net address
/// with the token after ?, and a connection string with SharedAccessSignature. For an account key: the key alone or a connection string
/// with AccountKey. Only the token or key is stored. Every refusal and warning is built from labels and field captions only; the pasted
/// value is never shown, logged or sent to telemetry.</remarks>
codeunit 73741264 "ODBC Blob Key Parser ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>Normalizes and stores the pasted key for the container, then returns the advisory warnings for a SAS token.</summary>
    /// <remarks>Empty input removes the stored key. A refusal raises an error before anything is stored, so the stored value is unchanged.</remarks>
    /// <param name="Container">The saved blob container whose fields the pasted value must match.</param>
    /// <param name="Input">The pasted value (at most 1000 characters from the entry dialog).</param>
    /// <returns>One localized text with every warning that applies, or empty.</returns>
    [NonDebuggable]
    procedure ApplySecret(Container: Record "ODBC Blob Container ori"; Input: Text) Warnings: Text
    var
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Credential: Text;
        Refusal: Text;
    begin
        if Input = '' then begin
            SecretMgt.SetSecret(Container.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret, Input);
            exit('');
        end;
        if not TryNormalize(Container, Input, Credential, Refusal) then
            Error('%1', Refusal);
        SecretMgt.SetSecret(Container.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret, Credential);
        if Container."Auth Type" = Container."Auth Type"::SasToken then
            Warnings := GetWarnings(Credential, CurrentDateTime());
    end;

    /// <summary>Extracts the credential from any accepted form without decoding or reordering it.</summary>
    /// <param name="Container">The blob container whose Storage Account, Container Name and Auth Type apply.</param>
    /// <param name="Input">The pasted value.</param>
    /// <param name="Credential">The token (without ?) or account key; empty when refused.</param>
    /// <param name="Refusal">A localized refusal built from labels only; empty when accepted.</param>
    /// <returns>True when a credential was found.</returns>
    [NonDebuggable]
    internal procedure TryNormalize(Container: Record "ODBC Blob Container ori"; Input: Text; var Credential: Text; var Refusal: Text): Boolean
    var
        Value: Text;
        IsAccountKey: Boolean;
    begin
        Clear(Credential);
        Clear(Refusal);
        IsAccountKey := Container."Auth Type" = Container."Auth Type"::AccountKey;
        Value := DelChr(Input, '<>', Whitespace());
        if Value = '' then
            exit(RefuseMissing(IsAccountKey, Refusal));
        if IsConnectionString(Value) then
            exit(ParseConnectionString(Container, Value, IsAccountKey, Credential, Refusal));
        if Value.Contains('://') then
            exit(ParseAddressForm(Container, Value, IsAccountKey, Credential, Refusal));
        if Value.StartsWith('?') then
            exit(CheckToken(CopyStr(Value, 2), IsAccountKey, Credential, Refusal));
        if IsAccountKey then
            exit(CheckAccountKey(Value, Credential, Refusal));
        exit(CheckToken(Value, false, Credential, Refusal));
    end;

    /// <summary>Lists the advisory warnings for a stored SAS token: expired, expiry not checkable, and missing read or delete rights.</summary>
    /// <remarks>A non-empty si (stored access policy) keeps the rights in Azure, so it suppresses only the rights warning.</remarks>
    /// <param name="Token">The normalized SAS token.</param>
    /// <param name="Now">The current moment; se is compared in UTC.</param>
    /// <returns>One localized text with all warnings, or empty.</returns>
    [NonDebuggable]
    internal procedure GetWarnings(Token: Text; Now: DateTime) Warnings: Text
    var
        Expiry: DateTime;
        Expires: Text;
        Rights: Text;
        Policy: Text;
        HasExpiry: Boolean;
        HasRights: Boolean;
        Found: List of [Text];
        Warning: Text;
    begin
        HasExpiry := TryGetParameter(Token, 'se', Expires);
        HasRights := TryGetParameter(Token, 'sp', Rights);
        TryGetParameter(Token, 'si', Policy);
        if HasExpiry then
            if not TryParseExpiry(Expires, Expiry) then
                Found.Add(ExpiryUnknownWarnLbl)
            else
                if Expiry <= Now then
                    Found.Add(ExpiredWarnLbl);
        if Policy = '' then
            if (not HasRights) or (not Rights.Contains('r')) or (not Rights.Contains('d')) then
                Found.Add(RightsWarnLbl);
        if Found.Count() = 0 then
            exit('');
        Warnings := SavedWithWarningsLbl;
        foreach Warning in Found do
            Warnings += ' ' + Warning;
    end;

    [NonDebuggable]
    local procedure ParseConnectionString(Container: Record "ODBC Blob Container ori"; Value: Text; IsAccountKey: Boolean; var Credential: Text; var Refusal: Text): Boolean
    var
        Names: List of [Text];
        Part: Text;
        Name: Text;
        Item: Text;
        AccountName: Text;
        AccountKey: Text;
        Signature: Text;
        Endpoint: Text;
        EndpointAccount: Text;
        EndpointContainer: Text;
        EndpointToken: Text;
        Position: Integer;
    begin
        foreach Part in Value.Split(';') do
            if DelChr(Part, '<>', Whitespace()) <> '' then begin
                Position := Part.IndexOf('=');
                if Position <= 1 then
                    exit(Refuse(MalformedConnectionErr, Refusal));
                Name := LowerCase(DelChr(CopyStr(Part, 1, Position - 1), '<>', Whitespace()));
                Item := CopyStr(Part, Position + 1);
                if Names.Contains(Name) then
                    exit(Refuse(MalformedConnectionErr, Refusal));
                Names.Add(Name);
                case Name of
                    'accountname':
                        AccountName := LowerCase(Item);
                    'accountkey':
                        AccountKey := Item;
                    'sharedaccesssignature':
                        Signature := Item;
                    'blobendpoint':
                        Endpoint := Item;
                    'endpointsuffix':
                        if LowerCase(Item) <> 'core.windows.net' then
                            exit(Refuse(UnsupportedAddressErr, Refusal));
                    'defaultendpointsprotocol':
                        if LowerCase(Item) <> 'https' then
                            exit(Refuse(UnsupportedAddressErr, Refusal));
                end;
            end;
        if Names.Contains('accountkey') and Names.Contains('sharedaccesssignature') then
            exit(Refuse(MalformedConnectionErr, Refusal));
        if Names.Contains('blobendpoint') then begin
            if not TryParseAddress(Endpoint, EndpointAccount, EndpointContainer, EndpointToken) then
                exit(Refuse(UnsupportedAddressErr, Refusal));
            if EndpointToken <> '' then
                exit(Refuse(MalformedConnectionErr, Refusal));
            if (AccountName <> '') and (AccountName <> EndpointAccount) then
                exit(Refuse(MalformedConnectionErr, Refusal));
            AccountName := EndpointAccount;
        end;
        if not CheckIdentity(Container, AccountName, EndpointContainer, Refusal) then
            exit(false);
        if IsAccountKey then begin
            if Names.Contains('accountkey') then
                exit(CheckAccountKey(AccountKey, Credential, Refusal));
            if Names.Contains('sharedaccesssignature') then
                exit(Refuse(SasForAccountKeyErr, Refusal));
            exit(RefuseMissing(true, Refusal));
        end;
        if Names.Contains('sharedaccesssignature') then begin
            if Signature.StartsWith('?') then
                Signature := CopyStr(Signature, 2);
            exit(CheckToken(Signature, false, Credential, Refusal));
        end;
        if Names.Contains('accountkey') then
            exit(Refuse(AccountKeyForSasErr, Refusal));
        exit(RefuseMissing(false, Refusal));
    end;

    [NonDebuggable]
    local procedure ParseAddressForm(Container: Record "ODBC Blob Container ori"; Value: Text; IsAccountKey: Boolean; var Credential: Text; var Refusal: Text): Boolean
    var
        Account: Text;
        ContainerPart: Text;
        Token: Text;
    begin
        if not TryParseAddress(Value, Account, ContainerPart, Token) then
            exit(Refuse(UnsupportedAddressErr, Refusal));
        if not CheckIdentity(Container, Account, ContainerPart, Refusal) then
            exit(false);
        if Token = '' then
            exit(RefuseMissing(IsAccountKey, Refusal));
        exit(CheckToken(Token, IsAccountKey, Credential, Refusal));
    end;

    /// <summary>Reads an https://&lt;account&gt;.blob.core.windows.net address: the account is the first host label, the container the first path segment only.</summary>
    [NonDebuggable]
    local procedure TryParseAddress(Address: Text; var Account: Text; var ContainerPart: Text; var Token: Text): Boolean
    var
        Rest: Text;
        Host: Text;
        Path: Text;
        Position: Integer;
    begin
        Clear(Account);
        Clear(ContainerPart);
        Clear(Token);
        if not LowerCase(Address).StartsWith(HttpsTok) then
            exit(false);
        Rest := CopyStr(Address, StrLen(HttpsTok) + 1);
        Position := Rest.IndexOf('?');
        if Position > 0 then begin
            Token := CopyStr(Rest, Position + 1);
            Rest := CopyStr(Rest, 1, Position - 1);
        end;
        Position := Rest.IndexOf('/');
        if Position > 0 then begin
            Host := LowerCase(CopyStr(Rest, 1, Position - 1));
            Path := CopyStr(Rest, Position + 1);
        end else
            Host := LowerCase(Rest);
        if not Host.EndsWith(BlobHostSuffixTok) then
            exit(false);
        Account := CopyStr(Host, 1, StrLen(Host) - StrLen(BlobHostSuffixTok));
        if (Account = '') or (DelChr(Account, '=', 'abcdefghijklmnopqrstuvwxyz0123456789') <> '') then
            exit(false);
        Position := Path.IndexOf('/');
        if Position > 0 then
            ContainerPart := LowerCase(CopyStr(Path, 1, Position - 1))
        else
            ContainerPart := LowerCase(Path);
        exit(true);
    end;

    local procedure CheckIdentity(Container: Record "ODBC Blob Container ori"; Account: Text; ContainerPart: Text; var Refusal: Text): Boolean
    var
        AccountDiffers: Boolean;
        ContainerDiffers: Boolean;
    begin
        AccountDiffers := (Account <> '') and (Account <> LowerCase(Container."Storage Account"));
        ContainerDiffers := (ContainerPart <> '') and (ContainerPart <> LowerCase(Container."Container Name"));
        if AccountDiffers and ContainerDiffers then
            exit(Refuse(StrSubstNo(TwoFieldsDifferErr, Container.FieldCaption("Storage Account"), Container.FieldCaption("Container Name")), Refusal));
        if AccountDiffers then
            exit(Refuse(StrSubstNo(FieldDiffersErr, Container.FieldCaption("Storage Account")), Refusal));
        if ContainerDiffers then
            exit(Refuse(StrSubstNo(FieldDiffersErr, Container.FieldCaption("Container Name")), Refusal));
        exit(true);
    end;

    /// <summary>Accepts a SAS token with exactly one non-empty sig. Keeps the original order and encoding.</summary>
    [NonDebuggable]
    local procedure CheckToken(Token: Text; IsAccountKey: Boolean; var Credential: Text; var Refusal: Text): Boolean
    var
        Part: Text;
        Signatures: Integer;
        EmptySignature: Boolean;
        SasLike: Boolean;
    begin
        foreach Part in Token.Split('&') do begin
            if IsSasParameter(ParameterName(Part)) then
                SasLike := true;
            if ParameterName(Part) = 'sig' then begin
                Signatures += 1;
                if StrLen(Part) <= 4 then
                    EmptySignature := true;
            end;
        end;
        if IsAccountKey then begin
            if SasLike then
                exit(Refuse(SasForAccountKeyErr, Refusal));
            exit(RefuseMissing(true, Refusal));
        end;
        if (Signatures > 1) or EmptySignature or ((Signatures = 0) and SasLike) then
            exit(Refuse(MalformedSasErr, Refusal));
        if Signatures = 0 then begin
            if LooksLikeAccountKey(Token) then
                exit(Refuse(AccountKeyForSasErr, Refusal));
            exit(RefuseMissing(false, Refusal));
        end;
        Credential := Token;
        exit(true);
    end;

    [NonDebuggable]
    local procedure CheckAccountKey(Value: Text; var Credential: Text; var Refusal: Text): Boolean
    var
        Part: Text;
    begin
        foreach Part in Value.Split('&') do
            if IsSasParameter(ParameterName(Part)) then
                exit(Refuse(SasForAccountKeyErr, Refusal));
        if not LooksLikeAccountKey(Value) then
            exit(RefuseMissing(true, Refusal));
        Credential := Value;
        exit(true);
    end;

    [NonDebuggable]
    local procedure LooksLikeAccountKey(Value: Text): Boolean
    begin
        exit((StrLen(Value) >= 16) and (DelChr(Value, '=', 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=') = ''));
    end;

    [NonDebuggable]
    local procedure TryGetParameter(Token: Text; Name: Text; var Value: Text): Boolean
    var
        Part: Text;
    begin
        Clear(Value);
        foreach Part in Token.Split('&') do
            if ParameterName(Part) = Name then begin
                Value := CopyStr(Part, StrLen(Name) + 2);
                exit(true);
            end;
        exit(false);
    end;

    [NonDebuggable]
    local procedure ParameterName(Part: Text): Text
    var
        Position: Integer;
    begin
        Position := Part.IndexOf('=');
        if Position <= 1 then
            exit('');
        exit(LowerCase(CopyStr(Part, 1, Position - 1)));
    end;

    local procedure IsSasParameter(Name: Text): Boolean
    begin
        exit(Name in ['sv', 'ss', 'srt', 'sp', 'se', 'st', 'spr', 'sig', 'si', 'sr', 'sip', 'ses', 'sdd', 'skoid', 'sktid', 'skt', 'ske', 'sks', 'skv', 'saoid', 'suoid', 'scid', 'rscc', 'rscd', 'rsce', 'rscl', 'rsct']);
    end;

    /// <summary>Parses se on a private decoded copy: an ISO 8601 UTC moment or a date (midnight UTC).</summary>
    [NonDebuggable]
    local procedure TryParseExpiry(Expires: Text; var Expiry: DateTime): Boolean
    var
        Value: Text;
    begin
        Value := Expires.Replace('%3A', ':').Replace('%3a', ':');
        if StrLen(Value) = 10 then
            Value += 'T00:00:00Z';
        if Value = '' then
            exit(false);
        exit(Evaluate(Expiry, Value, 9));
    end;

    local procedure IsConnectionString(Value: Text): Boolean
    var
        Position: Integer;
    begin
        Position := Value.IndexOf('=');
        if Position <= 1 then
            exit(false);
        exit(LowerCase(DelChr(CopyStr(Value, 1, Position - 1), '<>', Whitespace())) in
            ['defaultendpointsprotocol', 'accountname', 'accountkey', 'blobendpoint', 'sharedaccesssignature', 'endpointsuffix',
             'queueendpoint', 'tableendpoint', 'fileendpoint']);
    end;

    local procedure RefuseMissing(IsAccountKey: Boolean; var Refusal: Text): Boolean
    begin
        if IsAccountKey then
            exit(Refuse(NoAccountKeyErr, Refusal));
        exit(Refuse(NoSasErr, Refusal));
    end;

    local procedure Refuse(Text: Text; var Refusal: Text): Boolean
    begin
        Refusal := Text;
        exit(false);
    end;

    local procedure Whitespace() Result: Text
    var
        Character: Char;
    begin
        Result := ' ';
        Character := 9;
        Result += Character;
        Character := 10;
        Result += Character;
        Character := 13;
        Result += Character;
    end;

    var
        HttpsTok: Label 'https://', Locked = true;
        BlobHostSuffixTok: Label '.blob.core.windows.net', Locked = true;
        NoSasErr: Label 'No SAS token was found. Paste the SAS token (it contains sig=), with or without a leading ?, the blob address with the token after ?, or a connection string with SharedAccessSignature.', Comment = 'is-IS=Enginn SAS-tóki fannst. Límdu inn SAS-tókann (hann inniheldur sig=), með eða án ? fremst, slóð blob-þjónustunnar með tókanum á eftir ? eða tengistreng með SharedAccessSignature.';
        NoAccountKeyErr: Label 'No account key was found. Paste the storage account key alone or a connection string with AccountKey.', Comment = 'is-IS=Enginn reikningslykill fannst. Límdu inn lykil geymslureikningsins einan og sér eða tengistreng með AccountKey.';
        MalformedSasErr: Label 'The SAS token is incomplete: it must have exactly one non-empty sig value. Copy the whole SAS token again from Azure and paste it.', Comment = 'is-IS=SAS-tókinn er ófullgerður: hann verður að hafa nákvæmlega eitt sig-gildi sem er ekki autt. Afritaðu allan SAS-tókann aftur úr Azure og límdu hann inn.';
        MalformedConnectionErr: Label 'The connection string could not be read: a setting is repeated, it has both AccountKey and SharedAccessSignature, or its account names do not agree. Paste the SAS token or account key alone.', Comment = 'is-IS=Ekki tókst að lesa tengistrenginn: stilling kemur oftar en einu sinni fyrir, hann hefur bæði AccountKey og SharedAccessSignature eða heiti reikninga stemma ekki. Límdu SAS-tókann eða reikningslykilinn inn einan og sér.';
        UnsupportedAddressErr: Label 'Only addresses of the form https://<account>.blob.core.windows.net are accepted. Paste the token alone.', Comment = 'is-IS=Aðeins slóðir á forminu https://<account>.blob.core.windows.net eru samþykktar. Límdu tókann inn einan og sér.';
        SasForAccountKeyErr: Label 'This is a SAS token, but the authentication type is Account key. Change the authentication type to SAS token, or paste the account key.', Comment = 'is-IS=Þetta er SAS-tóki en auðkenningartegundin er Reikningslykill. Breyttu auðkenningartegundinni í SAS-tóka eða límdu inn reikningslykilinn.';
        AccountKeyForSasErr: Label 'This is an account key, but the authentication type is SAS token. Change the authentication type to Account key, or paste the SAS token.', Comment = 'is-IS=Þetta er reikningslykill en auðkenningartegundin er SAS-tóki. Breyttu auðkenningartegundinni í Reikningslykil eða límdu inn SAS-tókann.';
        FieldDiffersErr: Label 'The pasted value names a different %1 than this card. Correct the card or paste the key for this container.', Comment = '%1 = field caption; is-IS=Gildið sem var límt inn vísar á annan reit %1 en þetta spjald. Leiðréttu spjaldið eða límdu inn lykilinn fyrir þennan gám.';
        TwoFieldsDifferErr: Label 'The pasted value names a different %1 and %2 than this card. Correct the card or paste the key for this container.', Comment = '%1 = field caption, %2 = field caption; is-IS=Gildið sem var límt inn vísar á aðra reiti %1 og %2 en þetta spjald. Leiðréttu spjaldið eða límdu inn lykilinn fyrir þennan gám.';
        SavedWithWarningsLbl: Label 'The key was saved, but check it:', Comment = 'is-IS=Lykillinn var vistaður en athugaðu hann:';
        ExpiredWarnLbl: Label 'The SAS token has expired (se).', Comment = 'is-IS=SAS-tókinn er útrunninn (se).';
        ExpiryUnknownWarnLbl: Label 'The expiry of the SAS token (se) could not be checked.', Comment = 'is-IS=Ekki tókst að athuga gildistíma SAS-tókans (se).';
        RightsWarnLbl: Label 'The SAS token does not give both read (r) and delete (d) rights in sp.', Comment = 'is-IS=SAS-tókinn veitir ekki bæði les- (r) og eyðingarheimild (d) í sp.';
}
