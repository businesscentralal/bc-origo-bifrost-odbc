namespace Origo.Bifrost.ODBC;

/// <summary>The source records of one batch, by SystemId. It holds no field values.</summary>
table 73741265 "ODBC Write Batch Record ori"
{
    Access = Internal;
    Caption = 'ODBC Write Batch Record', Comment = 'is-IS=Færsla í ODBC-skrifbunka';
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
            TableRelation = "ODBC Write Batch ori"."Batch No." where("Run ID" = field("Run ID"));
        }
        field(3; "Line No."; Integer)
        {
            Caption = 'Line no.', Comment = 'is-IS=Lína nr.';
        }
        field(4; "Record SystemId"; Guid)
        {
            Caption = 'Record ID', Comment = 'is-IS=Kenni færslu';
        }
    }

    keys
    {
        key(PK; "Run ID", "Batch No.", "Line No.")
        {
            Clustered = true;
        }
    }
}
