namespace Origo.Bifrost.ODBC;

/// <summary>Issue 62: reads pageKey of ODBC.Query.Run, checks the key of every row of a paged read and binds the last key for the next page.</summary>
/// <remarks>Whole-number keys must rise. Text keys (GUID included) are only checked for empty and repeated values, because Business Central does not know how the source sorts.</remarks>
codeunit 73741263 "ODBC Page Key ori"
{
    Access = Internal;

    /// <summary>Reads the optional pageKey and forgets the previous read.</summary>
    /// <param name="Request">The query request.</param>
    /// <param name="Parameters">The positional parameter values.</param>
    /// <param name="StageRequested">True when output is staged.</param>
    /// <returns>False when pageKey is present but cannot be used.</returns>
    procedure Read(Request: JsonObject; Parameters: JsonArray; StageRequested: Boolean): Boolean
    var
        Token: JsonToken;
        PageKey: JsonObject;
        PropertyName: Text;
        Format: Text;
        Number: BigInteger;
    begin
        ClearAll();
        if not Request.Get('pageKey', Token) then
            exit(true);
        if not (StageRequested and Token.IsObject()) then
            exit(false);
        PageKey := Token.AsObject();
        foreach PropertyName in PageKey.Keys() do
            if not (PropertyName in ['column', 'parameter']) then
                exit(false);
        if not Request.Get('format', Token) then
            exit(false);
        if not ReadText(Token, Format) then
            exit(false);
        if Format <> 'csv' then
            exit(false);
        if not PageKey.Get('column', Token) then
            exit(false);
        if not ReadText(Token, KeyColumn) then
            exit(false);
        if KeyColumn = '' then
            exit(false);
        if not PageKey.Get('parameter', Token) then
            exit(false);
        if not ReadWholeNumber(Token, Number) then
            exit(false);
        if (Number < 1) or (Number > Parameters.Count()) then
            exit(false);
        KeyParameter := Number;
        Parameters.Get(KeyParameter - 1, Token);
        if not (ReadText(Token, Format) or ReadWholeNumber(Token, Number)) then
            exit(false);
        Paged := true;
        exit(true);
    end;

    /// <summary>True when the last request asked for a paged read.</summary>
    /// <returns>Whether pageKey was sent.</returns>
    procedure IsPaged(): Boolean
    begin
        exit(Paged);
    end;

    /// <summary>The position of the key value in parameters, counted from 1.</summary>
    /// <returns>The position, or 0 without pageKey.</returns>
    procedure ParameterPosition(): Integer
    begin
        exit(KeyParameter);
    end;

    /// <summary>Checks the keys of one page against every page before it.</summary>
    /// <param name="ColumnNames">Column names of the page.</param>
    /// <param name="Rows">Rows as the agent sent them, before redaction.</param>
    /// <param name="More">True when the source has rows after this page.</param>
    /// <param name="Reason">Why the page is refused; no value or name is included.</param>
    /// <param name="NextStep">What the caller can do.</param>
    /// <returns>False when the read must be refused.</returns>
    procedure CheckPage(ColumnNames: List of [Text]; Rows: JsonArray; More: Boolean; var Reason: Text; var NextStep: Text): Boolean
    var
        Row: JsonToken;
    begin
        NextStep := KeyNextLbl;
        if not SameColumns(ColumnNames, Rows.Count()) then begin
            Reason := ColumnsChangedErr;
            NextStep := ColumnsChangedNextLbl;
            exit(false);
        end;
        if (ColumnNames.Count() > 0) and not ColumnNames.Contains(KeyColumn) then begin
            Reason := KeyMissingErr;
            exit(false);
        end;
        foreach Row in Rows do
            if not CheckKey(Row.AsObject(), Reason) then
                exit(false);
        if More and (Rows.Count() = 0) then begin
            Reason := NoProgressErr;
            exit(false);
        end;
        exit(true);
    end;

    /// <summary>Puts the last key into its parameter, with the value and JSON type the source sent.</summary>
    /// <param name="Parameters">The parameter values of the next page.</param>
    procedure BindNext(var Parameters: JsonArray)
    begin
        Parameters.Set(KeyParameter - 1, LastKey.Clone());
    end;

    /// <summary>Returns the last key that was read, not redacted.</summary>
    /// <param name="KeyToken">The key.</param>
    /// <returns>False when no row was read.</returns>
    procedure GetLastKey(var KeyToken: JsonToken): Boolean
    begin
        if not HasKey then
            exit(false);
        KeyToken := LastKey;
        exit(true);
    end;

    /// <summary>True only when keys were read and all of them were whole numbers in rising order.</summary>
    /// <returns>Whether the sort order was checked.</returns>
    procedure IsOrderVerified(): Boolean
    begin
        exit(HasKey and WholeNumberKey);
    end;

    // A page with other columns than the header would lose cells or shift the file, so the read is refused.
    local procedure SameColumns(ColumnNames: List of [Text]; RowCount: Integer): Boolean
    var
        ColumnName: Text;
    begin
        if not HasHeader then begin
            HeaderNames := ColumnNames;
            HasHeader := true;
            exit(true);
        end;
        if (RowCount = 0) and (ColumnNames.Count() = 0) then
            exit(true);
        if ColumnNames.Count() <> HeaderNames.Count() then
            exit(false);
        foreach ColumnName in ColumnNames do
            if not HeaderNames.Contains(ColumnName) then
                exit(false);
        exit(true);
    end;

    local procedure CheckKey(Row: JsonObject; var Reason: Text): Boolean
    var
        KeyToken: JsonToken;
        TextKey: Text;
        Number: BigInteger;
        IsWholeNumber: Boolean;
    begin
        if IsEmptyKey(Row, KeyToken, TextKey) then begin
            Reason := KeyEmptyErr;
            exit(false);
        end;
        IsWholeNumber := ReadWholeNumber(KeyToken, Number);
        if not IsWholeNumber then
            if (not ReadText(KeyToken, TextKey)) or IsDateText(TextKey) then begin
                Reason := KeyTypeErr;
                exit(false);
            end;
        if HasKey and (IsWholeNumber <> WholeNumberKey) then begin
            Reason := KeyTypeErr;
            exit(false);
        end;
        if IsWholeNumber then begin
            if HasKey and (Number <= LastNumber) then begin
                Reason := KeyOrderErr;
                exit(false);
            end;
            LastNumber := Number;
        end else begin
            if SeenKeys.ContainsKey(TextKey) then begin
                Reason := KeyRepeatedErr;
                exit(false);
            end;
            SeenKeys.Add(TextKey, true);
        end;
        WholeNumberKey := IsWholeNumber;
        LastKey := KeyToken;
        HasKey := true;
        exit(true);
    end;

    local procedure IsEmptyKey(Row: JsonObject; var KeyToken: JsonToken; var TextKey: Text): Boolean
    begin
        if not Row.Get(KeyColumn, KeyToken) then
            exit(true);
        if not KeyToken.IsValue() then
            exit(false);
        if KeyToken.AsValue().IsNull() then
            exit(true);
        if not ReadText(KeyToken, TextKey) then
            exit(false);
        // Many databases compare blank text as empty text.
        exit(DelChr(TextKey, '=', ' ') = '');
    end;

    // The agent sends dates as text: yyyy-MM-dd, or yyyy-MM-ddTHH:mm:ss with fractions. Date keys are not supported.
    local procedure IsDateText(Value: Text): Boolean
    begin
        if StrLen(Value) < 10 then
            exit(false);
        if (StrLen(Value) > 10) and (CopyStr(Value, 11, 1) <> 'T') then
            exit(false);
        if (CopyStr(Value, 5, 1) <> '-') or (CopyStr(Value, 8, 1) <> '-') then
            exit(false);
        exit(DelChr(CopyStr(Value, 1, 4) + CopyStr(Value, 6, 2) + CopyStr(Value, 9, 2), '=', '0123456789') = '');
    end;

    local procedure ReadText(Token: JsonToken; var Value: Text): Boolean
    var
        Serialized: Text;
    begin
        if not Token.IsValue() then
            exit(false);
        Token.WriteTo(Serialized);
        if CopyStr(Serialized, 1, 1) <> '"' then
            exit(false);
        Value := Token.AsValue().AsText();
        exit(true);
    end;

    local procedure ReadWholeNumber(Token: JsonToken; var Value: BigInteger): Boolean
    var
        Serialized: Text;
    begin
        if not Token.IsValue() then
            exit(false);
        Token.WriteTo(Serialized);
        if (Serialized = '') or (DelChr(Serialized, '=', '-0123456789') <> '') then
            exit(false);
        exit(Evaluate(Value, Serialized, 9));
    end;

    var
        HeaderNames: List of [Text];
        SeenKeys: Dictionary of [Text, Boolean];
        LastKey: JsonToken;
        KeyColumn: Text;
        KeyParameter: Integer;
        LastNumber: BigInteger;
        Paged: Boolean;
        HasHeader: Boolean;
        HasKey: Boolean;
        WholeNumberKey: Boolean;
        KeyMissingErr: Label 'The pageKey column is not in the result. Column names are compared exactly, including upper and lower case.', Comment = 'is-IS=Dálkurinn í pageKey er ekki í niðurstöðunni. Dálkaheiti eru borin nákvæmlega saman, einnig há- og lágstafir.';
        KeyEmptyErr: Label 'A row has an empty value in the pageKey column.', Comment = 'is-IS=Lína er með tómt gildi í pageKey-dálkinum.';
        KeyTypeErr: Label 'The pageKey column must hold only whole numbers or only text. Decimal, date, boolean and binary keys are not supported.', Comment = 'is-IS=Dálkurinn í pageKey verður að innihalda eingöngu heiltölur eða eingöngu texta. Tugabrots-, dagsetningar-, sanngildis- og tvíundarlyklar eru ekki studdir.';
        KeyOrderErr: Label 'A value in the pageKey column is not greater than the value before it.', Comment = 'is-IS=Gildi í pageKey-dálkinum er ekki hærra en gildið á undan.';
        KeyRepeatedErr: Label 'A value in the pageKey column was already read.', Comment = 'is-IS=Gildi í pageKey-dálkinum hefur þegar verið lesið.';
        NoProgressErr: Label 'The agent reported more rows but returned none, so the read cannot continue.', Comment = 'is-IS=Miðlarinn tilkynnti fleiri línur en skilaði engri og því er ekki hægt að halda lestrinum áfram.';
        KeyNextLbl: Label 'Use one column that is unique and never empty, put it in the SELECT, start with WHERE <column> > ? and sort ascending with ORDER BY <column>, then retry.', Comment = 'is-IS=Notaðu einn dálk sem er einkvæmur og aldrei tómur, hafðu hann í SELECT-setningunni, byrjaðu á WHERE <dálkur> > ? og raðaðu í hækkandi röð með ORDER BY <dálkur>, og reyndu aftur.';
        ColumnsChangedErr: Label 'The page has other columns than the first page.', Comment = 'is-IS=Síðan er með aðra dálka en fyrsta síðan.';
        ColumnsChangedNextLbl: Label 'Name each column in the SELECT instead of using *, then retry.', Comment = 'is-IS=Nefndu hvern dálk í SELECT-setningunni í stað þess að nota *, og reyndu aftur.';
}
