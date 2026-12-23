namespace Origo.Bifrost.ODBC;

using System.Reflection;

/// <summary>The field lines on the write mapping card.</summary>
page 73741263 "ODBC Write Mapping Fields ori"
{
    Caption = 'Fields', Comment = 'is-IS=Reitir';
    ContextSensitiveHelpPage = 'odbc-write-mapping';
    PageType = ListPart;
    ApplicationArea = All;
    SourceTable = "ODBC Write Mapping Field ori";
    DelayedInsert = true;
    Extensible = false;

    layout
    {
        area(Content)
        {
            repeater(Records)
            {
                field("Field No."; Rec."Field No.")
                {
                    trigger OnLookup(var Text: Text): Boolean
                    begin
                        exit(LookupField(Text));
                    end;
                }
                field("Field Caption"; Rec."Field Caption")
                {
                }
                field("External Column"; Rec."External Column")
                {
                    trigger OnLookup(var Text: Text): Boolean
                    var
                        MappingLookup: Codeunit "ODBC Mapping Lookup ori";
                    begin
                        exit(MappingLookup.LookupColumn(Rec."Mapping Code", Text));
                    end;
                }
                field("External Data Type"; Rec."External Data Type")
                {
                }
                field("Key"; Rec."Key")
                {
                }
                field(Filterable; Rec.Filterable)
                {
                }
            }
        }
    }

    local procedure LookupField(var Text: Text): Boolean
    var
        SelectedField: Record Field;
        FieldSelection: Codeunit "Field Selection";
    begin
        Rec.CalcFields("Source Table ID");
        SelectedField.SetRange(TableNo, Rec."Source Table ID");
        SelectedField.SetRange(Class, SelectedField.Class::Normal);
        SelectedField.SetRange(ObsoleteState, SelectedField.ObsoleteState::No);
        if not FieldSelection.Open(SelectedField) then
            exit(false);
        Text := Format(SelectedField."No.", 0, 9);
        exit(true);
    end;
}
