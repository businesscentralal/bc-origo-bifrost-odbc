namespace Origo.Bifrost.ODBC;

using System.Reflection;

/// <summary>One Business Central field and the external column it is written to.</summary>
table 73741262 "ODBC Write Mapping Field ori"
{
    Access = Internal;
    Caption = 'ODBC Write Mapping Field', Comment = 'is-IS=Reitur í ODBC-skrifvörpun';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Mapping Code"; Code[20])
        {
            Caption = 'Mapping code', Comment = 'is-IS=Kóði vörpunar';
            TableRelation = "ODBC Write Mapping ori";
            NotBlank = true;
        }
        field(2; "Field No."; Integer)
        {
            Caption = 'Field no.', Comment = 'is-IS=Reitur nr.';
            ToolTip = 'Specifies the number of the Business Central field that is sent.', Comment = 'is-IS=Tilgreinir númer Business Central-reitsins sem er sendur.';
            NotBlank = true;

            trigger OnValidate()
            begin
                CalcFields("Field Caption");
            end;
        }
        field(3; "Source Table ID"; Integer)
        {
            Caption = 'Source table ID', Comment = 'is-IS=Kenni upprunatöflu';
            FieldClass = FlowField;
            CalcFormula = lookup("ODBC Write Mapping ori"."Source Table ID" where(Code = field("Mapping Code")));
            Editable = false;
        }
        field(4; "Field Caption"; Text[80])
        {
            Caption = 'Field', Comment = 'is-IS=Reitur';
            ToolTip = 'Specifies the caption of the Business Central field.', Comment = 'is-IS=Tilgreinir heiti Business Central-reitsins.';
            FieldClass = FlowField;
            CalcFormula = lookup(Field."Field Caption" where(TableNo = field("Source Table ID"), "No." = field("Field No.")));
            Editable = false;
        }
        field(5; "External Column"; Text[128])
        {
            Caption = 'External column', Comment = 'is-IS=Ytri dálkur';
            ToolTip = 'Specifies the external column that receives the value.', Comment = 'is-IS=Tilgreinir ytri dálkinn sem fær gildið.';

            trigger OnValidate()
            begin
                Clear("External Data Type");
                Clear("Allows NULL");
            end;
        }
        field(6; "Key"; Boolean)
        {
            Caption = 'Key', Comment = 'is-IS=Lykill';
            ToolTip = 'Specifies that the column is part of the key that finds the external row. The key columns must be exactly those of one unique index.', Comment = 'is-IS=Tilgreinir að dálkurinn sé hluti af lyklinum sem finnur ytri línuna. Lykildálkarnir verða að vera nákvæmlega dálkar eins einkvæms vísis.';
        }
        field(7; Filterable; Boolean)
        {
            Caption = 'Filterable', Comment = 'is-IS=Má afmarka';
            ToolTip = 'Specifies that a caller may narrow the selection with a filter on this field.', Comment = 'is-IS=Tilgreinir að kallandi megi þrengja valið með afmörkun á þessum reit.';
        }
        field(8; "External Data Type"; Text[150])
        {
            Caption = 'External data type', Comment = 'is-IS=Ytri gagnagerð';
            ToolTip = 'Specifies the data type of the external column, as Check mapping last read it.', Comment = 'is-IS=Tilgreinir gagnagerð ytri dálksins eins og Athuga vörpun las hana síðast.';
            Editable = false;
        }
        field(9; "Allows NULL"; Boolean)
        {
            Caption = 'Allows NULL', Comment = 'is-IS=Leyfir NULL';
            ToolTip = 'Specifies whether the external column allows NULL, as Check mapping last read it.', Comment = 'is-IS=Tilgreinir hvort ytri dálkurinn leyfir NULL eins og Athuga vörpun las það síðast.';
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Mapping Code", "Field No.")
        {
            Clustered = true;
        }
    }
}
