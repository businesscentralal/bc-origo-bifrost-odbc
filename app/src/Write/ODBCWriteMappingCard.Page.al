namespace Origo.Bifrost.ODBC;

/// <summary>Card for one write mapping. Any change sets a released mapping back to Draft.</summary>
page 73741262 "ODBC Write Mapping Card ori"
{
    Caption = 'ODBC Write Mapping', Comment = 'is-IS=ODBC-skrifvörpun';
    ContextSensitiveHelpPage = 'odbc-write-mapping';
    PageType = Card;
    ApplicationArea = All;
    SourceTable = "ODBC Write Mapping ori";
    Extensible = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General', Comment = 'is-IS=Almennt';
                field("Code"; Rec."Code")
                {
                }
                field(Description; Rec.Description)
                {
                }
                field(Status; Rec.Status)
                {
                }
                field(Version; Rec.Version)
                {
                }
                field("Released By"; Rec."Released By")
                {
                }
                field("Released At"; Rec."Released At")
                {
                }
            }
            group(From)
            {
                Caption = 'Business Central table', Comment = 'is-IS=Business Central-tafla';
                field("Source Table ID"; Rec."Source Table ID")
                {
                }
                field("Source Table Caption"; Rec."Source Table Caption")
                {
                }
                field("Table Filter"; Rec."Table Filter")
                {
                    trigger OnAssistEdit()
                    begin
                        EditTableFilter();
                    end;
                }
            }
            group(Target)
            {
                Caption = 'External table', Comment = 'is-IS=Ytri tafla';
                field("ODBC Source Code"; Rec."ODBC Source Code")
                {
                }
                field("External Schema"; Rec."External Schema")
                {
                }
                field("External Table"; Rec."External Table")
                {
                    trigger OnLookup(var Text: Text): Boolean
                    var
                        MappingLookup: Codeunit "ODBC Mapping Lookup ori";
                    begin
                        if not MappingLookup.LookupTable(Rec) then
                            exit(false);
                        Text := Rec."External Table";
                        exit(true);
                    end;
                }
                field("Run ID Column"; Rec."Run ID Column")
                {
                    trigger OnLookup(var Text: Text): Boolean
                    var
                        MappingLookup: Codeunit "ODBC Mapping Lookup ori";
                    begin
                        exit(MappingLookup.LookupColumn(Rec, Text));
                    end;
                }
                field("Batch No. Column"; Rec."Batch No. Column")
                {
                    trigger OnLookup(var Text: Text): Boolean
                    var
                        MappingLookup: Codeunit "ODBC Mapping Lookup ori";
                    begin
                        exit(MappingLookup.LookupColumn(Rec, Text));
                    end;
                }
            }
            group(Limits)
            {
                Caption = 'Limits', Comment = 'is-IS=Takmarkanir';
                field("Row Cap"; Rec."Row Cap")
                {
                }
                field("Rows per Batch"; Rec."Rows per Batch")
                {
                }
            }
            part(MappingFields; "ODBC Write Mapping Fields ori")
            {
                Caption = 'Fields', Comment = 'is-IS=Reitir';
                SubPageLink = "Mapping Code" = field("Code");
                UpdatePropagation = Both;
            }
            group(Preview)
            {
                Caption = 'SQL preview', Comment = 'is-IS=SQL-forskoðun';
                Visible = SqlPreview <> '';

                field(SqlPreviewText; SqlPreview)
                {
                    Caption = 'SQL preview', Comment = 'is-IS=SQL-forskoðun';
                    ToolTip = 'Specifies the statement that the mapping gives for one row. Each ? stands for one value that is sent as a parameter. It is shown when Check mapping has read the data types of all fields.', Comment = 'is-IS=Tilgreinir setninguna sem vörpunin gefur fyrir eina línu. Hvert ? stendur fyrir eitt gildi sem er sent sem færibreyta. Hún birtist þegar Athuga vörpun hefur lesið gagnagerðir allra reita.';
                    ShowCaption = false;
                    MultiLine = true;
                    Editable = false;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(SetTableFilter)
            {
                Caption = 'Set table filter', Comment = 'is-IS=Stilla töfluafmörkun';
                ToolTip = 'Chooses which records of the source table can be sent.', Comment = 'is-IS=Velur hvaða færslur upprunatöflunnar má senda.';
                Image = "Filter";

                trigger OnAction()
                begin
                    EditTableFilter();
                end;
            }
            action(CheckMapping)
            {
                Caption = 'Check mapping', Comment = 'is-IS=Athuga vörpun';
                ToolTip = 'Compares the mapping with the external table and lists everything that must be corrected. Nothing is written to the external database.', Comment = 'is-IS=Ber vörpunina saman við ytri töfluna og telur upp allt sem þarf að laga. Ekkert er skrifað í ytri gagnagrunninn.';
                Image = CheckList;

                trigger OnAction()
                begin
                    RunCheck();
                end;
            }
            // Hidden until ODBC.Write.Run exists (issue 129): a released mapping has no use before that.
            action(ReleaseMapping)
            {
                Caption = 'Release', Comment = 'is-IS=Gefa út';
                ToolTip = 'Runs Check mapping and releases the mapping when nothing must be corrected. Only a user with BIFROST ODBCAdm ori can do this, in the Web Client.', Comment = 'is-IS=Keyrir Athuga vörpun og gefur vörpunina út ef ekkert þarf að laga. Aðeins notandi með BIFROST ODBCAdm ori getur gert þetta, í vefbiðlaranum.';
                Image = ReleaseDoc;
                Visible = false;

                trigger OnAction()
                var
                    MappingRelease: Codeunit "ODBC Mapping Release ori";
                begin
                    CurrPage.SaveRecord();
                    MappingRelease.Release(Rec.Code);
                    CurrPage.Update(false);
                end;
            }
        }
        area(Promoted)
        {
            actionref(SetTableFilter_Promoted; SetTableFilter)
            {
            }
            actionref(CheckMapping_Promoted; CheckMapping)
            {
            }
            actionref(ReleaseMapping_Promoted; ReleaseMapping)
            {
            }
        }
    }

    trigger OnAfterGetCurrRecord()
    var
        Statement: Codeunit "ODBC Write Statement ori";
    begin
        Clear(SqlPreview);
        if Statement.Load(Rec) then
            SqlPreview := Statement.GetSql(1);
    end;

    local procedure EditTableFilter()
    var
        MappingLookup: Codeunit "ODBC Mapping Lookup ori";
    begin
        if MappingLookup.EditTableFilter(Rec) then
            CurrPage.Update(true);
    end;

    local procedure RunCheck()
    var
        MappingCheck: Codeunit "ODBC Mapping Check ori";
        Findings: List of [Text];
        Notes: List of [Text];
        DataTypes: Dictionary of [Integer, Text];
        NullFields: List of [Integer];
        Result: Text;
    begin
        CurrPage.SaveRecord();
        MappingCheck.Check(Rec, Findings, Notes, DataTypes, NullFields);
        // A check never changes a released mapping, not even the data types it shows.
        if Rec.Status = Rec.Status::Draft then
            MappingCheck.StoreDataTypes(Rec.Code, DataTypes, NullFields);
        if Findings.Count() = 0 then
            Result := PassedMsg
        else
            Result := StrSubstNo(FindingsMsg, MappingCheck.ToLines(Findings));
        if Notes.Count() > 0 then
            Result += '\\' + StrSubstNo(NotesMsg, MappingCheck.ToLines(Notes));
        CurrPage.Update(false);
        Message(Result);
    end;

    var
        SqlPreview: Text;
        PassedMsg: Label 'Check mapping found nothing to correct.', Comment = 'is-IS=Athuga vörpun fann ekkert sem þarf að laga.';
        FindingsMsg: Label 'Correct this before the mapping can be released:%1', Comment = '%1 = list of findings; is-IS=Lagaðu þetta áður en hægt er að gefa vörpunina út:%1';
        NotesMsg: Label 'Note:%1', Comment = '%1 = list of notes; is-IS=Athugið:%1';
}
