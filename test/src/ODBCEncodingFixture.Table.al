namespace Origo.Bifrost.ODBC.Test;

/// <summary>#34 scratch BLOBs written by BC with explicit Windows and MS-DOS encodings.</summary>
table 98152 "ODBC Encoding Fixture ori"
{
    DataClassification = SystemMetadata;
    Caption = 'ODBC encoding fixture', Locked = true;

    fields
    {
        field(1; Code; Code[20])
        {
            Caption = 'Code', Locked = true;
        }
        field(2; "Windows Text"; Blob)
        {
            Caption = 'Windows text', Locked = true;
        }
        field(3; "MSDos Text"; Blob)
        {
            Caption = 'MS-DOS text', Locked = true;
        }
    }
    keys
    {
        key(PK; Code)
        {
            Clustered = true;
        }
    }
}
