namespace Origo.Bifrost.ODBC;

using System.Reflection;

/// <summary>
/// Maps one Business Central table to one table in an external database. A mapping can only be used while it is released,
/// and only Release (ODBC Mapping Release ori) can store that status. ODBC Mapping Guard ori sets it back on any change.
/// </summary>
table 73741261 "ODBC Write Mapping ori"
{
    Access = Internal;
    Caption = 'ODBC Write Mapping', Comment = 'is-IS=ODBC-skrifvörpun';
    DataClassification = CustomerContent;
    LookupPageId = "ODBC Write Mappings ori";
    DrillDownPageId = "ODBC Write Mappings ori";

    fields
    {
        field(1; "Code"; Code[20])
        {
            Caption = 'Code', Comment = 'is-IS=Kóði';
            ToolTip = 'Specifies the code of the write mapping.', Comment = 'is-IS=Tilgreinir kóða skrifvörpunarinnar.';
            NotBlank = true;
        }
        field(2; Description; Text[100])
        {
            Caption = 'Description', Comment = 'is-IS=Lýsing';
            ToolTip = 'Specifies a description of the write mapping.', Comment = 'is-IS=Tilgreinir lýsingu skrifvörpunarinnar.';
        }
        field(3; "ODBC Source Code"; Code[20])
        {
            Caption = 'Write source', Comment = 'is-IS=Skrifuppspretta';
            ToolTip = 'Specifies the ODBC source that rows are written to. Its purpose must be Write.', Comment = 'is-IS=Tilgreinir ODBC-uppsprettuna sem línur eru skrifaðar í. Tilgangur hennar verður að vera Skrif.';
            TableRelation = "ODBC Source ori" where(Purpose = const(Write));
        }
        field(4; "Source Table ID"; Integer)
        {
            Caption = 'Source table ID', Comment = 'is-IS=Kenni upprunatöflu';
            ToolTip = 'Specifies the Business Central table that records are read from. It cannot be changed while the mapping has field lines.', Comment = 'is-IS=Tilgreinir Business Central-töfluna sem færslur eru lesnar úr. Ekki er hægt að breyta henni á meðan vörpunin er með reitalínur.';
            TableRelation = AllObjWithCaption."Object ID" where("Object Type" = const(Table));

            trigger OnValidate()
            var
                MappingField: Record "ODBC Write Mapping Field ori";
            begin
                MappingField.SetRange("Mapping Code", Code);
                if not MappingField.IsEmpty() then
                    Error(HasFieldLinesErr, Code);
                Clear("Table Filter");
                CalcFields("Source Table Caption");
            end;
        }
        field(5; "Source Table Caption"; Text[249])
        {
            Caption = 'Source table', Comment = 'is-IS=Upprunatafla';
            ToolTip = 'Specifies the caption of the Business Central table.', Comment = 'is-IS=Tilgreinir heiti Business Central-töflunnar.';
            FieldClass = FlowField;
            CalcFormula = lookup(AllObjWithCaption."Object Caption" where("Object Type" = const(Table), "Object ID" = field("Source Table ID")));
            Editable = false;
        }
        field(6; "Table Filter"; Text[2048])
        {
            Caption = 'Table filter', Comment = 'is-IS=Töfluafmörkun';
            ToolTip = 'Specifies which records of the source table can be sent. Blank means all records.', Comment = 'is-IS=Tilgreinir hvaða færslur upprunatöflunnar má senda. Autt þýðir allar færslur.';
            Editable = false;
        }
        field(7; "External Schema"; Text[128])
        {
            Caption = 'External schema', Comment = 'is-IS=Ytra skema';
            ToolTip = 'Specifies the schema of the external table, for example dbo.', Comment = 'is-IS=Tilgreinir skema ytri töflunnar, til dæmis dbo.';
        }
        field(8; "External Table"; Text[128])
        {
            Caption = 'External table', Comment = 'is-IS=Ytri tafla';
            ToolTip = 'Specifies the table in the external database that rows are written to.', Comment = 'is-IS=Tilgreinir töfluna í ytri gagnagrunninum sem línur eru skrifaðar í.';
        }
        field(9; "Run ID Column"; Text[128])
        {
            Caption = 'Run ID column', Comment = 'is-IS=Dálkur keyrslukennis';
            ToolTip = 'Specifies the external column that receives the ID of the run. Its type must be uniqueidentifier.', Comment = 'is-IS=Tilgreinir ytri dálkinn sem fær kenni keyrslunnar. Gerð hans verður að vera uniqueidentifier.';
        }
        field(10; "Batch No. Column"; Text[128])
        {
            Caption = 'Batch number column', Comment = 'is-IS=Dálkur bunkanúmers';
            ToolTip = 'Specifies the external column that receives the number of the batch. Its type must be int.', Comment = 'is-IS=Tilgreinir ytri dálkinn sem fær númer bunkans. Gerð hans verður að vera int.';
        }
        field(11; "Rows per Batch"; Integer)
        {
            Caption = 'Rows per batch', Comment = 'is-IS=Línur í bunka';
            ToolTip = 'Specifies how many rows are sent in one batch.', Comment = 'is-IS=Tilgreinir hve margar línur eru sendar í einum bunka.';
            InitValue = 100;
            MinValue = 1;
        }
        field(12; "Row Cap"; Integer)
        {
            Caption = 'Row cap', Comment = 'is-IS=Hámark lína';
            ToolTip = 'Specifies the largest number of rows in one run. A run with more rows is refused. The maximum is 1,000.', Comment = 'is-IS=Tilgreinir mesta fjölda lína í einni keyrslu. Keyrslu með fleiri línum er hafnað. Hámarkið er 1.000.';
            InitValue = 1000;
            MinValue = 1;
            MaxValue = 1000;
        }
        field(13; Status; Enum "ODBC Mapping Status ori")
        {
            Caption = 'Status', Comment = 'is-IS=Staða';
            ToolTip = 'Specifies whether the mapping is a draft or released. Any change sets it back to Draft.', Comment = 'is-IS=Tilgreinir hvort vörpunin er drög eða útgefin. Allar breytingar setja hana aftur í drög.';
            Editable = false;
        }
        field(14; Version; Integer)
        {
            Caption = 'Version', Comment = 'is-IS=Útgáfa';
            ToolTip = 'Specifies how many times the mapping has been released.', Comment = 'is-IS=Tilgreinir hve oft vörpunin hefur verið gefin út.';
            Editable = false;
        }
        field(15; "Released By"; Code[50])
        {
            Caption = 'Released by', Comment = 'is-IS=Gefin út af';
            ToolTip = 'Specifies who released the mapping.', Comment = 'is-IS=Tilgreinir hver gaf vörpunina út.';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
        }
        field(16; "Released At"; DateTime)
        {
            Caption = 'Released at', Comment = 'is-IS=Gefin út þann';
            ToolTip = 'Specifies when the mapping was released.', Comment = 'is-IS=Tilgreinir hvenær vörpunin var gefin út.';
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Code")
        {
            Clustered = true;
        }
        key(Source; "ODBC Source Code", Status)
        {
        }
    }

    fieldgroups
    {
        fieldgroup(DropDown; "Code", Description, Status)
        {
        }
    }

    trigger OnDelete()
    var
        MappingField: Record "ODBC Write Mapping Field ori";
    begin
        MappingField.SetRange("Mapping Code", Code);
        MappingField.DeleteAll(true);
    end;

    var
        HasFieldLinesErr: Label 'Delete the field lines of the mapping %1 before you choose another source table.', Comment = '%1 = mapping code; is-IS=Eyddu reitalínum vörpunarinnar %1 áður en þú velur aðra upprunatöflu.';
}
