namespace Origo.Bifrost.ODBC.Test;

/// <summary>Issue 126: a source table with every field type that a write mapping can send. Tests create and remove their own rows.</summary>
table 98180 "ODBC Write Fixture ori"
{
    Access = Internal;
    Caption = 'ODBC Write Fixture', Locked = true;
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.', Locked = true;
        }
        field(2; "Code Value"; Code[20])
        {
            Caption = 'Code Value', Locked = true;
        }
        field(3; "Text Value"; Text[2048])
        {
            Caption = 'Text Value', Locked = true;
        }
        field(4; "Text Value 2"; Text[2048])
        {
            Caption = 'Text Value 2', Locked = true;
        }
        field(5; "Decimal Value"; Decimal)
        {
            Caption = 'Decimal Value', Locked = true;
            AutoFormatType = 0;
            DecimalPlaces = 0 : 20;
        }
        field(6; "Date Value"; Date)
        {
            Caption = 'Date Value', Locked = true;
        }
        field(7; "Time Value"; Time)
        {
            Caption = 'Time Value', Locked = true;
        }
        field(8; "DateTime Value"; DateTime)
        {
            Caption = 'DateTime Value', Locked = true;
        }
        field(9; "Guid Value"; Guid)
        {
            Caption = 'Guid Value', Locked = true;
        }
        field(10; "Boolean Value"; Boolean)
        {
            Caption = 'Boolean Value', Locked = true;
        }
        field(11; "BigInteger Value"; BigInteger)
        {
            Caption = 'BigInteger Value', Locked = true;
        }
        field(12; "Option Value"; Option)
        {
            Caption = 'Option Value', Locked = true;
            OptionCaption = 'Zero,One,Two', Locked = true;
            OptionMembers = Zero,One,Two;
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
    }
}
