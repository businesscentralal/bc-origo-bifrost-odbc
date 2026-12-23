namespace Origo.Bifrost.ODBC;

/// <summary>One batch of a write run and what is known about its outcome.</summary>
table 73741264 "ODBC Write Batch ori"
{
    Access = Internal;
    Caption = 'ODBC Write Batch', Comment = 'is-IS=ODBC-skrifbunki';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Run ID"; Guid)
        {
            Caption = 'Run ID', Comment = 'is-IS=Kenni keyrslu';
            TableRelation = "ODBC Write Run ori";
        }
        field(2; "Batch No."; Integer)
        {
            Caption = 'Batch no.', Comment = 'is-IS=Bunki nr.';
        }
        field(3; Status; Enum "ODBC Write Batch Status ori")
        {
            Caption = 'Status', Comment = 'is-IS=Staða';
        }
        field(4; "Row Count"; Integer)
        {
            Caption = 'Rows', Comment = 'is-IS=Línur';
        }
        field(5; Attempts; Integer)
        {
            Caption = 'Attempts', Comment = 'is-IS=Tilraunir';
        }
        field(6; "Sent At"; DateTime)
        {
            Caption = 'Sent at', Comment = 'is-IS=Sent þann';
        }
        field(7; "Settled At"; DateTime)
        {
            Caption = 'Settled at', Comment = 'is-IS=Útkljáð þann';
        }
        field(8; "Affected Rows"; Integer)
        {
            Caption = 'Affected rows', Comment = 'is-IS=Breyttar línur';
        }
        field(9; "Failure Stage"; Text[50])
        {
            Caption = 'Failure stage', Comment = 'is-IS=Stig bilunar';
        }
        field(10; "Content Hash"; Text[64])
        {
            Caption = 'Content hash', Comment = 'is-IS=Tætigildi innihalds';
        }
    }

    keys
    {
        key(PK; "Run ID", "Batch No.")
        {
            Clustered = true;
        }
    }
}
