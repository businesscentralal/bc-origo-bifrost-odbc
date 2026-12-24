namespace Origo.Bifrost.ODBC;

/// <summary>
/// Turns the value of one Business Central field into a statement parameter, or says why it cannot be sent. Nothing is
/// rounded, cut or replaced, and no format depends on the regional settings of the user.
/// </summary>
codeunit 73741273 "ODBC Write Value ori"
{
    Access = Internal;
    InherentPermissions = X;

    var
        Statement: Codeunit "ODBC Write Statement ori";
        NotNullErr: Label 'The field %1 is empty and the column %2 does not allow NULL.', Comment = '%1 = field caption, %2 = column name; is-IS=Reiturinn %1 er tómur og dálkurinn %2 leyfir ekki NULL.';
        BlankKeyErr: Label 'The key field %1 is empty.', Comment = '%1 = field caption; is-IS=Lykilreiturinn %1 er tómur.';
        ClosingDateErr: Label 'The field %1 holds a closing date, which the column %2 cannot hold.', Comment = '%1 = field caption, %2 = column name; is-IS=Reiturinn %1 geymir lokunardagsetningu sem dálkurinn %2 getur ekki geymt.';
        TooLongErr: Label 'The text in the field %1 is longer than the column %2 (%3).', Comment = '%1 = field caption, %2 = column name, %3 = data type; is-IS=Textinn í reitnum %1 er lengri en dálkurinn %2 (%3).';
        DecimalErr: Label 'The number in the field %1 has more digits or decimals than the column %2 (%3).', Comment = '%1 = field caption, %2 = column name, %3 = data type; is-IS=Talan í reitnum %1 er með fleiri tölustafi eða aukastafi en dálkurinn %2 (%3).';
        FractionErr: Label 'The time in the field %1 has more fractions of a second than the column %2 (%3).', Comment = '%1 = field caption, %2 = column name, %3 = data type; is-IS=Tíminn í reitnum %1 er með fleiri sekúndubrot en dálkurinn %2 (%3).';
        TypeErr: Label 'The field %1 cannot be written to the column %2 (%3). Run Check mapping again.', Comment = '%1 = field caption, %2 = column name, %3 = data type; is-IS=Ekki er hægt að skrifa reitinn %1 í dálkinn %2 (%3). Keyrðu Athuga vörpun aftur.';

    /// <summary>Adds the value of a field to the parameters of its row.</summary>
    /// <param name="SourceField">The field of the record that is sent.</param>
    /// <param name="MappingField">The mapping line of the field.</param>
    /// <param name="Values">Receives the value when it can be sent.</param>
    /// <param name="KeyPart">The value in the form in which two keys are compared: text without regard to case or trailing spaces.</param>
    /// <returns>Why the value cannot be sent, or an empty text.</returns>
    internal procedure Append(SourceField: FieldRef; MappingField: Record "ODBC Write Mapping Field ori"; var Values: JsonArray; var KeyPart: Text): Text
    var
        TypeName: Text;
        Size: Integer;
        Scale: Integer;
    begin
        Clear(KeyPart);
        if not Statement.ParseType(MappingField."External Data Type", TypeName, Size, Scale) then
            exit(Reason(TypeErr, SourceField, MappingField));
        case SourceField.Type of
            FieldType::Code, FieldType::Text:
                exit(AppendText(SourceField, MappingField, Size, Values, KeyPart));
            FieldType::Integer, FieldType::Option:
                AppendInteger(SourceField, Values, KeyPart);
            FieldType::BigInteger:
                AppendBigInteger(SourceField, Values, KeyPart);
            FieldType::Boolean:
                AppendBoolean(SourceField, Values, KeyPart);
            FieldType::Decimal:
                exit(AppendDecimal(SourceField, MappingField, Size, Scale, Values, KeyPart));
            FieldType::Date:
                exit(AppendDate(SourceField, MappingField, Values, KeyPart));
            FieldType::Time:
                exit(AppendTime(SourceField, MappingField, Size, Values, KeyPart));
            FieldType::DateTime:
                exit(AppendDateTime(SourceField, MappingField, Size, Values, KeyPart));
            FieldType::Guid:
                exit(AppendGuid(SourceField, MappingField, Values, KeyPart));
            else
                exit(Reason(TypeErr, SourceField, MappingField));
        end;
    end;

    local procedure AppendText(SourceField: FieldRef; MappingField: Record "ODBC Write Mapping Field ori"; Size: Integer; var Values: JsonArray; var KeyPart: Text): Text
    var
        TextValue: Text;
    begin
        TextValue := SourceField.Value();
        KeyPart := UpperCase(DelChr(TextValue, '>', ' '));
        if MappingField."Key" and (KeyPart = '') then
            exit(StrSubstNo(BlankKeyErr, SourceField.Caption()));
        if (Size <> -1) and (StrLen(TextValue) > Size) then
            exit(Reason(TooLongErr, SourceField, MappingField));
        Values.Add(TextValue);
    end;

    local procedure AppendInteger(SourceField: FieldRef; var Values: JsonArray; var KeyPart: Text)
    var
        IntegerValue: Integer;
    begin
        // An option travels as its ordinal.
        IntegerValue := SourceField.Value();
        KeyPart := Format(IntegerValue, 0, 9);
        Values.Add(IntegerValue);
    end;

    local procedure AppendBigInteger(SourceField: FieldRef; var Values: JsonArray; var KeyPart: Text)
    var
        BigIntegerValue: BigInteger;
    begin
        BigIntegerValue := SourceField.Value();
        KeyPart := Format(BigIntegerValue, 0, 9);
        Values.Add(BigIntegerValue);
    end;

    local procedure AppendBoolean(SourceField: FieldRef; var Values: JsonArray; var KeyPart: Text)
    var
        BooleanValue: Boolean;
    begin
        BooleanValue := SourceField.Value();
        KeyPart := Format(BooleanValue, 0, 9);
        Values.Add(BooleanValue);
    end;

    local procedure AppendDecimal(SourceField: FieldRef; MappingField: Record "ODBC Write Mapping Field ori"; Precision: Integer; Scale: Integer; var Values: JsonArray; var KeyPart: Text): Text
    var
        DecimalValue: Decimal;
        SentValue: JsonValue;
        SentText: Text;
        Whole: Text;
        Decimals: Text;
    begin
        DecimalValue := SourceField.Value();
        SentValue.SetValue(DecimalValue);
        // The text that is sent. Format would hide the 19th and 20th decimal of a very small number.
        SentValue.WriteTo(SentText);
        SplitFraction(SentText, Whole, Decimals);
        KeyPart := Whole + '.' + Decimals;
        if (StrLen(DelChr(Whole, '<', '-0')) > Precision - Scale) or (StrLen(Decimals) > Scale) then
            exit(Reason(DecimalErr, SourceField, MappingField));
        Values.Add(SentValue);
    end;

    local procedure AppendDate(SourceField: FieldRef; MappingField: Record "ODBC Write Mapping Field ori"; var Values: JsonArray; var KeyPart: Text): Text
    var
        DateValue: Date;
    begin
        DateValue := SourceField.Value();
        if DateValue = 0D then
            exit(AppendNull(SourceField, MappingField, Values));
        if DateValue <> NormalDate(DateValue) then
            exit(Reason(ClosingDateErr, SourceField, MappingField));
        KeyPart := Format(DateValue, 0, 9);
        Values.Add(KeyPart);
    end;

    local procedure AppendTime(SourceField: FieldRef; MappingField: Record "ODBC Write Mapping Field ori"; FractionDigits: Integer; var Values: JsonArray; var KeyPart: Text): Text
    var
        TimeValue: Time;
    begin
        TimeValue := SourceField.Value();
        if TimeValue = 0T then
            exit(AppendNull(SourceField, MappingField, Values));
        KeyPart := Format(TimeValue, 0, 9);
        if not FitsFraction(KeyPart, FractionDigits) then
            exit(Reason(FractionErr, SourceField, MappingField));
        Values.Add(KeyPart);
    end;

    local procedure AppendDateTime(SourceField: FieldRef; MappingField: Record "ODBC Write Mapping Field ori"; FractionDigits: Integer; var Values: JsonArray; var KeyPart: Text): Text
    var
        DateTimeValue: DateTime;
    begin
        DateTimeValue := SourceField.Value();
        if DateTimeValue = 0DT then
            exit(AppendNull(SourceField, MappingField, Values));
        // Format 9 writes UTC, whatever the time zone of the user is.
        KeyPart := Format(DateTimeValue, 0, 9);
        if not FitsFraction(DelChr(KeyPart, '>', 'Z'), FractionDigits) then
            exit(Reason(FractionErr, SourceField, MappingField));
        Values.Add(KeyPart);
    end;

    local procedure AppendGuid(SourceField: FieldRef; MappingField: Record "ODBC Write Mapping Field ori"; var Values: JsonArray; var KeyPart: Text): Text
    var
        GuidValue: Guid;
    begin
        GuidValue := SourceField.Value();
        if MappingField."Key" and IsNullGuid(GuidValue) then
            exit(StrSubstNo(BlankKeyErr, SourceField.Caption()));
        KeyPart := Format(GuidValue, 0, 9);
        Values.Add(KeyPart);
    end;

    local procedure AppendNull(SourceField: FieldRef; MappingField: Record "ODBC Write Mapping Field ori"; var Values: JsonArray): Text
    var
        NullValue: JsonValue;
    begin
        if MappingField."Key" then
            exit(StrSubstNo(BlankKeyErr, SourceField.Caption()));
        if not MappingField."Allows NULL" then
            exit(Reason(NotNullErr, SourceField, MappingField));
        NullValue.SetValueToNull();
        Values.Add(NullValue);
    end;

    local procedure FitsFraction(TimeText: Text; FractionDigits: Integer): Boolean
    var
        Whole: Text;
        Fraction: Text;
    begin
        SplitFraction(TimeText, Whole, Fraction);
        exit(StrLen(Fraction) <= FractionDigits);
    end;

    // Zeros at the end of the fraction do not count as digits.
    local procedure SplitFraction(ValueText: Text; var Whole: Text; var Fraction: Text)
    var
        PointAt: Integer;
    begin
        Clear(Fraction);
        PointAt := StrPos(ValueText, '.');
        if PointAt = 0 then begin
            Whole := ValueText;
            exit;
        end;
        Whole := CopyStr(ValueText, 1, PointAt - 1);
        Fraction := DelChr(CopyStr(ValueText, PointAt + 1), '>', '0');
    end;

    local procedure Reason(ReasonText: Text; SourceField: FieldRef; MappingField: Record "ODBC Write Mapping Field ori"): Text
    begin
        exit(StrSubstNo(ReasonText, SourceField.Caption(), MappingField."External Column", MappingField."External Data Type"));
    end;
}
