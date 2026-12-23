namespace Origo.Bifrost.ODBC;

/// <summary>One write run: who ran which mapping, when, with which filter. It holds no field values and no SQL.</summary>
table 73741263 "ODBC Write Run ori"
{
    Access = Internal;
    Caption = 'ODBC Write Run', Comment = 'is-IS=ODBC-skrifkeyrsla';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Run ID"; Guid)
        {
            Caption = 'Run ID', Comment = 'is-IS=Kenni keyrslu';
        }
        // No table relation: the run is an audit trail and must not follow a renamed or deleted mapping.
        field(2; "Mapping Code"; Code[20])
        {
            Caption = 'Mapping code', Comment = 'is-IS=Kóði vörpunar';
        }
        field(3; "Mapping Version"; Integer)
        {
            Caption = 'Mapping version', Comment = 'is-IS=Útgáfa vörpunar';
        }
        field(4; "User ID"; Code[50])
        {
            Caption = 'User ID', Comment = 'is-IS=Kenni notanda';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(5; "Caller Filter"; Text[2048])
        {
            Caption = 'Filter', Comment = 'is-IS=Afmörkun';
        }
        field(6; "Previewed At"; DateTime)
        {
            Caption = 'Previewed at', Comment = 'is-IS=Forskoðuð þann';
        }
        field(7; "Expected Count"; Integer)
        {
            Caption = 'Expected count', Comment = 'is-IS=Væntur fjöldi';
        }
        field(8; Status; Enum "ODBC Write Run Status ori")
        {
            Caption = 'Status', Comment = 'is-IS=Staða';
        }
        field(9; "Batch Count"; Integer)
        {
            Caption = 'Batches', Comment = 'is-IS=Bunkar';
        }
        field(10; "Confirmed Rows"; Integer)
        {
            Caption = 'Confirmed rows', Comment = 'is-IS=Staðfestar línur';
        }
    }

    keys
    {
        key(PK; "Run ID")
        {
            Clustered = true;
        }
        key(Mapping; "Mapping Code", "Previewed At")
        {
        }
    }
}
