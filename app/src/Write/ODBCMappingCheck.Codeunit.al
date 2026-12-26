namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;
using System.Reflection;
using System.Utilities;

/// <summary>
/// Check mapping: compares a write mapping with Business Central and with the SQL Server catalogue of the write source,
/// and lists every finding at once. It changes nothing in the external database.
/// </summary>
codeunit 73741268 "ODBC Mapping Check ori"
{
    Access = Internal;
    InherentPermissions = X;

    /// <summary>Lists what must be corrected before the mapping can be released.</summary>
    /// <param name="Mapping">The mapping to check.</param>
    /// <param name="Findings">What stops a release. Empty when the check passed.</param>
    /// <param name="Notes">What the administrator should know; a note does not stop a release.</param>
    /// <param name="DataTypes">The external data type of each mapped column, by field number.</param>
    /// <param name="NullFields">The numbers of the fields whose external column allows NULL.</param>
    internal procedure Check(Mapping: Record "ODBC Write Mapping ori"; var Findings: List of [Text]; var Notes: List of [Text]; var DataTypes: Dictionary of [Integer, Text]; var NullFields: List of [Integer])
    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
        SourceTableOk: Boolean;
        TargetOk: Boolean;
    begin
        Clear(Findings);
        Clear(Notes);
        Clear(DataTypes);
        Clear(NullFields);
        // In setup mode Foundation answers "not restricted" for setup tables, so the read rules below would prove nothing.
        if SetupMode.IsActive() then
            Error(SetupModeErr);
        CheckLimits(Mapping, Findings);
        SourceTableOk := CheckSourceTable(Mapping, Findings);
        CheckFields(Mapping, SourceTableOk, Findings);
        TargetOk := CheckTarget(Mapping, Findings);
        CheckBatchColumnNames(Mapping, Findings);
        if TargetOk then
            CheckExternalTable(Mapping, SourceTableOk, Findings, Notes, DataTypes, NullFields);
    end;

    /// <summary>Saves the data types that a check read, and whether the columns allow NULL, on the field lines.</summary>
    /// <param name="MappingCode">The checked mapping.</param>
    /// <param name="DataTypes">Data type by field number.</param>
    /// <param name="NullFields">The numbers of the fields whose external column allows NULL.</param>
    internal procedure StoreDataTypes(MappingCode: Code[20]; DataTypes: Dictionary of [Integer, Text]; NullFields: List of [Integer])
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        FieldNo: Integer;
    begin
        foreach FieldNo in DataTypes.Keys() do
            if MappingField.Get(MappingCode, FieldNo) then
                if (MappingField."External Data Type" <> DataTypes.Get(FieldNo)) or (MappingField."Allows NULL" <> NullFields.Contains(FieldNo)) then begin
                    MappingField."External Data Type" := CopyStr(DataTypes.Get(FieldNo), 1, MaxStrLen(MappingField."External Data Type"));
                    MappingField."Allows NULL" := NullFields.Contains(FieldNo);
                    MappingField.Modify();
                end;
    end;

    /// <summary>Formats findings or notes as one line each, each starting with a line break.</summary>
    /// <param name="Items">The texts.</param>
    /// <returns>The lines, or an empty text.</returns>
    internal procedure ToLines(Items: List of [Text]): Text
    var
        Builder: TextBuilder;
        Item: Text;
    begin
        foreach Item in Items do
            Builder.Append('\- ' + Item);
        exit(Builder.ToText());
    end;

    local procedure CheckLimits(Mapping: Record "ODBC Write Mapping ori"; var Findings: List of [Text])
    begin
        // MinValue and MaxValue do not stop a save from code.
        if (Mapping."Row Cap" < 1) or (Mapping."Row Cap" > MaxRowCap()) then
            Findings.Add(StrSubstNo(RowCapErr, MaxRowCap()));
        if Mapping."Rows per Batch" < 1 then
            Findings.Add(RowsPerBatchErr);
    end;

    local procedure MaxRowCap(): Integer
    begin
        exit(1000);
    end;

    local procedure CheckSourceTable(Mapping: Record "ODBC Write Mapping ori"; var Findings: List of [Text]): Boolean
    var
        AllObj: Record AllObjWithCaption;
        TempArgument: Record "Message Argument ori" temporary;
        SourceRef: RecordRef;
    begin
        if Mapping."Source Table ID" = 0 then begin
            Findings.Add(NoSourceTableErr);
            exit(false);
        end;
        AllObj.SetRange("Object Type", AllObj."Object Type"::Table);
        AllObj.SetRange("Object ID", Mapping."Source Table ID");
        if not AllObj.FindFirst() then begin
            Findings.Add(StrSubstNo(SourceTableMissingErr, Mapping."Source Table ID"));
            exit(false);
        end;
        if IsOwnOrFoundation(AllObj."App ID") then begin
            Findings.Add(StrSubstNo(SourceTableOwnerErr, AllObj."Object Caption"));
            exit(false);
        end;
        if TempArgument.IsTableReadRestrictedForDataRecords(Mapping."Source Table ID") then begin
            Findings.Add(StrSubstNo(SourceTableRestrictedErr, AllObj."Object Caption"));
            exit(false);
        end;
        SourceRef.Open(Mapping."Source Table ID");
        if not SourceRef.ReadPermission() then begin
            Findings.Add(StrSubstNo(SourceTablePermissionErr, AllObj."Object Caption"));
            exit(false);
        end;
        if Mapping."Table Filter" <> '' then
            if not IsUsableFilter(SourceRef, Mapping."Table Filter") then
                Findings.Add(TableFilterErr);
        exit(true);
    end;

    /// <summary>Tells whether a stored table filter still fits the source table.</summary>
    /// <param name="SourceRef">The open source table. Receives the filter when it fits.</param>
    /// <param name="TableView">The filter in the language-neutral form.</param>
    /// <returns>True when every field of the filter exists and is filtered.</returns>
    /// <remarks>SetView ignores a filter on a field that does not exist, and the mapping would then select every record. The fields are therefore checked before the view is applied.</remarks>
    internal procedure IsUsableFilter(var SourceRef: RecordRef; TableView: Text): Boolean
    var
        FieldNos: List of [Integer];
        FieldNo: Integer;
    begin
        if not CollectFilteredFields(SourceRef, TableView, FieldNos) then
            exit(false);
        if not TrySetView(SourceRef, TableView) then
            exit(false);
        foreach FieldNo in FieldNos do
            if SourceRef.Field(FieldNo).GetFilter() = '' then
                exit(false);
        exit(true);
    end;

    local procedure CollectFilteredFields(var SourceRef: RecordRef; TableView: Text; var FieldNos: List of [Integer]): Boolean
    var
        TempMatches: Record Matches temporary;
        TempGroups: Record Groups temporary;
        Regex: Codeunit Regex;
        FieldNo: Integer;
    begin
        Regex.Match(TableView, FilteredFieldTok, TempMatches);
        if not TempMatches.FindSet() then
            exit(false);
        repeat
            Regex.Groups(TempMatches, TempGroups);
            TempGroups.Get(1);
            if not Evaluate(FieldNo, TempGroups.ReadValue()) then
                exit(false);
            if not SourceRef.FieldExist(FieldNo) then
                exit(false);
            FieldNos.Add(FieldNo);
        until TempMatches.Next() = 0;
        exit(true);
    end;

    [TryFunction]
    local procedure TrySetView(var SourceRef: RecordRef; TableView: Text)
    begin
        // tableView validated by the caller: IsUsableFilter checks every field number first.
        SourceRef.SetView(TableView);
    end;

    // The owner is found by app ID: this app, and Foundation as the dependency in app.json.
    local procedure IsOwnOrFoundation(AppId: Guid): Boolean
    var
        CurrentApp: ModuleInfo;
        Dependency: ModuleDependencyInfo;
    begin
        NavApp.GetCurrentModuleInfo(CurrentApp);
        if AppId = CurrentApp.Id() then
            exit(true);
        foreach Dependency in CurrentApp.Dependencies() do
            if AppId = Dependency.Id() then
                exit(true);
        exit(false);
    end;

    local procedure CheckFields(Mapping: Record "ODBC Write Mapping ori"; SourceTableOk: Boolean; var Findings: List of [Text])
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        Used: List of [Text];
        HasKey: Boolean;
    begin
        MappingField.SetRange("Mapping Code", Mapping.Code);
        if not MappingField.FindSet() then begin
            Findings.Add(NoFieldsErr);
            exit;
        end;
        repeat
            HasKey := HasKey or MappingField."Key";
            if SourceTableOk then
                CheckField(Mapping."Source Table ID", MappingField."Field No.", Findings);
            if MappingField."External Column" = '' then
                Findings.Add(StrSubstNo(NoColumnErr, MappingField."Field No."))
            else
                if Used.Contains(MappingField."External Column") then
                    Findings.Add(StrSubstNo(ColumnTwiceErr, MappingField."External Column"))
                else
                    Used.Add(MappingField."External Column");
        until MappingField.Next() = 0;
        if not HasKey then
            Findings.Add(NoKeyErr);
    end;

    local procedure CheckField(TableNo: Integer; FieldNo: Integer; var Findings: List of [Text])
    var
        SourceField: Record Field;
        TempArgument: Record "Message Argument ori" temporary;
    begin
        if not FindSourceField(TableNo, FieldNo, SourceField) then begin
            Findings.Add(StrSubstNo(FieldMissingErr, FieldNo));
            exit;
        end;
        if SourceField.Class <> SourceField.Class::Normal then begin
            Findings.Add(StrSubstNo(FieldCalculatedErr, SourceField."Field Caption"));
            exit;
        end;
        if SourceField.Type in [SourceField.Type::BLOB, SourceField.Type::Media, SourceField.Type::MediaSet] then begin
            Findings.Add(StrSubstNo(FieldBinaryErr, SourceField."Field Caption"));
            exit;
        end;
        if TempArgument.IsFieldReadRestricted(TableNo, FieldNo) then
            Findings.Add(StrSubstNo(FieldRestrictedErr, SourceField."Field Caption"));
    end;

    local procedure FindSourceField(TableNo: Integer; FieldNo: Integer; var SourceField: Record Field): Boolean
    begin
        if not SourceField.Get(TableNo, FieldNo) then
            exit(false);
        exit(SourceField.Enabled and (SourceField.ObsoleteState <> SourceField.ObsoleteState::Removed));
    end;

    local procedure CheckTarget(Mapping: Record "ODBC Write Mapping ori"; var Findings: List of [Text]): Boolean
    var
        Source: Record "ODBC Source ori";
        Before: Integer;
    begin
        Before := Findings.Count();
        if Mapping."ODBC Source Code" = '' then
            Findings.Add(NoSourceErr)
        else
            if not Source.Get(Mapping."ODBC Source Code") then
                Findings.Add(StrSubstNo(SourceMissingErr, Mapping."ODBC Source Code"))
            else begin
                if Source.Purpose <> Source.Purpose::Write then
                    Findings.Add(StrSubstNo(NotWriteSourceErr, Source.Code));
                if Source."Database Alias" = '' then
                    Findings.Add(StrSubstNo(AliasRequiredErr, Source.Code));
            end;
        if (Mapping."External Schema" = '') or (Mapping."External Table" = '') then
            Findings.Add(NoExternalTableErr);
        exit(Findings.Count() = Before);
    end;

    // The two names on the card, before the catalogue is read.
    local procedure CheckBatchColumnNames(Mapping: Record "ODBC Write Mapping ori"; var Findings: List of [Text])
    var
        MappingField: Record "ODBC Write Mapping Field ori";
    begin
        if Mapping."Run ID Column" = '' then
            Findings.Add(NoRunIdColumnErr);
        if Mapping."Batch No. Column" = '' then
            Findings.Add(NoBatchColumnErr);
        if (Mapping."Run ID Column" <> '') and (Mapping."Run ID Column" = Mapping."Batch No. Column") then
            Findings.Add(SameColumnErr);
        MappingField.SetRange("Mapping Code", Mapping.Code);
        if MappingField.FindSet() then
            repeat
                if (MappingField."External Column" <> '') and (MappingField."External Column" in [Mapping."Run ID Column", Mapping."Batch No. Column"]) then
                    Findings.Add(StrSubstNo(BatchColumnMappedErr, MappingField."External Column"));
            until MappingField.Next() = 0;
    end;

    local procedure CheckExternalTable(Mapping: Record "ODBC Write Mapping ori"; SourceTableOk: Boolean; var Findings: List of [Text]; var Notes: List of [Text]; var DataTypes: Dictionary of [Integer, Text]; var NullFields: List of [Integer])
    var
        Catalogue: Codeunit "ODBC Write Catalogue ori";
        Reason: Text;
    begin
        // A catalogue that cannot be read says nothing about the columns, so no column is reported as missing then.
        if not Catalogue.Load(Mapping, Reason) then begin
            Findings.Add(StrSubstNo(CheckNotMadeErr, Reason));
            exit;
        end;
        if Catalogue.IsEmpty() then begin
            Findings.Add(StrSubstNo(ExternalTableMissingErr, Mapping."External Schema", Mapping."External Table"));
            exit;
        end;
        CheckBatchColumn(Catalogue, Mapping."Run ID Column", 'uniqueidentifier', RunIdMissingErr, RunIdTypeErr, Findings);
        CheckBatchColumn(Catalogue, Mapping."Batch No. Column", 'int', BatchMissingErr, BatchTypeErr, Findings);
        CheckMappedColumns(Mapping, SourceTableOk, Catalogue, Findings, Notes, DataTypes, NullFields);
        CheckRequiredColumns(Mapping, Catalogue, Findings);
        CheckKey(Mapping, Catalogue, Findings);
    end;

    local procedure CheckBatchColumn(Catalogue: Codeunit "ODBC Write Catalogue ori"; ColumnName: Text; ExpectedType: Text; MissingText: Text; TypeText: Text; var Findings: List of [Text])
    begin
        if ColumnName = '' then
            exit;
        if not Catalogue.HasColumn(ColumnName) then begin
            Findings.Add(StrSubstNo(MissingText, ColumnName));
            exit;
        end;
        if Catalogue.TypeName(ColumnName) <> ExpectedType then
            Findings.Add(StrSubstNo(TypeText, ColumnName, Catalogue.TypeText(ColumnName)));
        if Catalogue.IsFilledByServer(ColumnName) then
            Findings.Add(StrSubstNo(ColumnGeneratedErr, ColumnName));
    end;

    local procedure CheckMappedColumns(Mapping: Record "ODBC Write Mapping ori"; SourceTableOk: Boolean; Catalogue: Codeunit "ODBC Write Catalogue ori"; var Findings: List of [Text]; var Notes: List of [Text]; var DataTypes: Dictionary of [Integer, Text]; var NullFields: List of [Integer])
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        SourceField: Record Field;
        ColumnName: Text;
    begin
        MappingField.SetRange("Mapping Code", Mapping.Code);
        MappingField.SetFilter("External Column", '<>%1', '');
        if MappingField.FindSet() then
            repeat
                ColumnName := MappingField."External Column";
                if not Catalogue.HasColumn(ColumnName) then
                    Findings.Add(StrSubstNo(ColumnMissingErr, ColumnName))
                else begin
                    DataTypes.Add(MappingField."Field No.", Catalogue.TypeText(ColumnName));
                    if Catalogue.AllowsNull(ColumnName) then
                        NullFields.Add(MappingField."Field No.");
                    if Catalogue.IsFilledByServer(ColumnName) then
                        Findings.Add(StrSubstNo(ColumnGeneratedErr, ColumnName))
                    else
                        if SourceTableOk then
                            if FindSourceField(Mapping."Source Table ID", MappingField."Field No.", SourceField) then
                                CheckType(SourceField, Catalogue, ColumnName, Findings, Notes);
                end;
            until MappingField.Next() = 0;
    end;

    local procedure CheckType(SourceField: Record Field; Catalogue: Codeunit "ODBC Write Catalogue ori"; ColumnName: Text; var Findings: List of [Text]; var Notes: List of [Text])
    var
        TypeName: Text;
        Fits: Boolean;
    begin
        TypeName := Catalogue.TypeName(ColumnName);
        case SourceField.Type of
            SourceField.Type::Code, SourceField.Type::Text:
                begin
                    CheckText(SourceField, Catalogue, ColumnName, Findings, Notes);
                    exit;
                end;
            SourceField.Type::Integer:
                Fits := TypeName in ['int', 'bigint'];
            SourceField.Type::BigInteger:
                Fits := TypeName = 'bigint';
            SourceField.Type::Decimal:
                Fits := TypeName in ['decimal', 'numeric'];
            SourceField.Type::Boolean:
                Fits := TypeName = 'bit';
            SourceField.Type::Date:
                Fits := TypeName in ['date', 'datetime2'];
            SourceField.Type::Time:
                Fits := TypeName = 'time';
            SourceField.Type::DateTime:
                Fits := TypeName in ['datetime2', 'datetimeoffset'];
            SourceField.Type::GUID:
                Fits := TypeName = 'uniqueidentifier';
            SourceField.Type::Option:
                Fits := TypeName = 'int';
        end;
        if not Fits then
            Findings.Add(StrSubstNo(TypeErr, SourceField."Field Caption", SourceField.Type, ColumnName, Catalogue.TypeText(ColumnName)));
    end;

    local procedure CheckText(SourceField: Record Field; Catalogue: Codeunit "ODBC Write Catalogue ori"; ColumnName: Text; var Findings: List of [Text]; var Notes: List of [Text])
    var
        Needed: Integer;
    begin
        // max_length is in bytes, and -1 means max.
        case Catalogue.TypeName(ColumnName) of
            'nchar', 'nvarchar':
                Needed := SourceField.Len * 2;
            'char', 'varchar':
                if Catalogue.IsUtf8(ColumnName) then
                    Needed := SourceField.Len * 3
                else begin
                    Needed := SourceField.Len;
                    Notes.Add(StrSubstNo(CodePageMsg, ColumnName));
                end;
            else begin
                Findings.Add(StrSubstNo(TypeErr, SourceField."Field Caption", SourceField.Type, ColumnName, Catalogue.TypeText(ColumnName)));
                exit;
            end;
        end;
        if (Catalogue.MaxLength(ColumnName) <> -1) and (Catalogue.MaxLength(ColumnName) < Needed) then
            Findings.Add(StrSubstNo(TooShortErr, SourceField."Field Caption", SourceField.Len, ColumnName, Catalogue.TypeText(ColumnName)));
    end;

    local procedure CheckRequiredColumns(Mapping: Record "ODBC Write Mapping ori"; Catalogue: Codeunit "ODBC Write Catalogue ori"; var Findings: List of [Text])
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        Mapped: List of [Text];
        ColumnName: Text;
    begin
        // The app fills these two itself.
        Mapped.Add(Mapping."Run ID Column");
        Mapped.Add(Mapping."Batch No. Column");
        MappingField.SetRange("Mapping Code", Mapping.Code);
        if MappingField.FindSet() then
            repeat
                Mapped.Add(MappingField."External Column");
            until MappingField.Next() = 0;
        foreach ColumnName in Catalogue.Columns() do
            if not Mapped.Contains(ColumnName) then
                if Catalogue.IsRequired(ColumnName) then
                    Findings.Add(StrSubstNo(RequiredColumnErr, ColumnName));
    end;

    local procedure CheckKey(Mapping: Record "ODBC Write Mapping ori"; Catalogue: Codeunit "ODBC Write Catalogue ori"; var Findings: List of [Text])
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        KeyColumns: List of [Text];
    begin
        MappingField.SetRange("Mapping Code", Mapping.Code);
        MappingField.SetRange("Key", true);
        MappingField.SetFilter("External Column", '<>%1', '');
        if not MappingField.FindSet() then
            exit;
        repeat
            // A missing column is already reported.
            if not Catalogue.HasColumn(MappingField."External Column") then
                exit;
            if Catalogue.AllowsNull(MappingField."External Column") then
                Findings.Add(StrSubstNo(KeyNullErr, MappingField."External Column"));
            KeyColumns.Add(MappingField."External Column");
        until MappingField.Next() = 0;
        if not Catalogue.HasUniqueIndex(KeyColumns) then
            Findings.Add(NoUniqueIndexErr);
    end;

    var
        FilteredFieldTok: Label '[(,]Field([0-9]+)=[0-9]\(', Locked = true;
        SetupModeErr: Label 'A write mapping cannot be checked or released while Bifrost setup mode is active. End setup mode first.', Comment = 'is-IS=Ekki er hægt að athuga eða gefa út skrifvörpun á meðan uppsetningarhamur Bifröst er virkur. Ljúktu uppsetningarham fyrst.';
        RowCapErr: Label 'The row cap must be from 1 to %1.', Comment = '%1 = largest row cap; is-IS=Hámark lína verður að vera frá 1 til %1.';
        RowsPerBatchErr: Label 'Rows per batch must be at least 1.', Comment = 'is-IS=Línur í bunka verða að vera að minnsta kosti 1.';
        NoSourceTableErr: Label 'Choose a source table.', Comment = 'is-IS=Veldu upprunatöflu.';
        SourceTableMissingErr: Label 'The source table %1 does not exist.', Comment = '%1 = table number; is-IS=Upprunataflan %1 er ekki til.';
        SourceTableOwnerErr: Label 'The table %1 belongs to Bifrost and cannot be sent.', Comment = '%1 = table caption; is-IS=Taflan %1 tilheyrir Bifröst og ekki má senda hana.';
        SourceTableRestrictedErr: Label 'Bifrost Foundation does not allow messages to read the table %1.', Comment = '%1 = table caption; is-IS=Bifröst Foundation leyfir skeytum ekki að lesa töfluna %1.';
        SourceTablePermissionErr: Label 'You do not have permission to read the table %1.', Comment = '%1 = table caption; is-IS=Þú hefur ekki heimild til að lesa töfluna %1.';
        TableFilterErr: Label 'The table filter does not fit the source table. Set it again.', Comment = 'is-IS=Töfluafmörkunin passar ekki við upprunatöfluna. Stilltu hana aftur.';
        NoFieldsErr: Label 'Map at least one field.', Comment = 'is-IS=Varpaðu að minnsta kosti einum reit.';
        NoKeyErr: Label 'Mark at least one field as key.', Comment = 'is-IS=Merktu að minnsta kosti einn reit sem lykil.';
        NoColumnErr: Label 'Field %1 has no external column.', Comment = '%1 = field number; is-IS=Reitur %1 er ekki með ytri dálk.';
        ColumnTwiceErr: Label 'The column %1 is mapped more than once.', Comment = '%1 = column name; is-IS=Dálknum %1 er varpað oftar en einu sinni.';
        FieldMissingErr: Label 'Field %1 does not exist in the source table.', Comment = '%1 = field number; is-IS=Reitur %1 er ekki til í upprunatöflunni.';
        FieldCalculatedErr: Label 'The field %1 is calculated and cannot be sent.', Comment = '%1 = field caption; is-IS=Reiturinn %1 er reiknaður og ekki er hægt að senda hann.';
        FieldBinaryErr: Label 'The field %1 holds a BLOB or media and cannot be sent.', Comment = '%1 = field caption; is-IS=Reiturinn %1 geymir BLOB eða miðil og ekki er hægt að senda hann.';
        FieldRestrictedErr: Label 'Bifrost Foundation does not allow messages to read the field %1.', Comment = '%1 = field caption; is-IS=Bifröst Foundation leyfir skeytum ekki að lesa reitinn %1.';
        NoSourceErr: Label 'Choose a write source.', Comment = 'is-IS=Veldu skrifuppsprettu.';
        SourceMissingErr: Label 'The ODBC source %1 does not exist.', Comment = '%1 = source code; is-IS=ODBC-uppsprettan %1 er ekki til.';
        NotWriteSourceErr: Label 'The ODBC source %1 is not a write source.', Comment = '%1 = source code; is-IS=ODBC-uppsprettan %1 er ekki skrifuppspretta.';
        AliasRequiredErr: Label 'The write source %1 needs a database alias.', Comment = '%1 = source code; is-IS=Skrifuppsprettan %1 þarf gagnagrunnsalias.';
        NoExternalTableErr: Label 'Choose an external schema and table.', Comment = 'is-IS=Veldu ytra skema og ytri töflu.';
        NoRunIdColumnErr: Label 'Choose the run ID column.', Comment = 'is-IS=Veldu dálk keyrslukennis.';
        NoBatchColumnErr: Label 'Choose the batch number column.', Comment = 'is-IS=Veldu dálk bunkanúmers.';
        SameColumnErr: Label 'The run ID and the batch number need two different columns.', Comment = 'is-IS=Keyrslukenni og bunkanúmer þurfa hvort sinn dálkinn.';
        BatchColumnMappedErr: Label 'The column %1 is used for the run ID or the batch number and cannot be mapped to a field.', Comment = '%1 = column name; is-IS=Dálkurinn %1 er notaður fyrir keyrslukenni eða bunkanúmer og ekki er hægt að varpa reit í hann.';
        CheckNotMadeErr: Label 'The external table could not be checked: %1', Comment = '%1 = reason; is-IS=Ekki var hægt að athuga ytri töfluna: %1';
        ExternalTableMissingErr: Label 'The external table %1.%2 was not found, or the login may not see it.', Comment = '%1 = schema, %2 = table; is-IS=Ytri taflan %1.%2 fannst ekki, eða innskráningin má ekki sjá hana.';
        RunIdMissingErr: Label 'The external table has no run ID column named %1.', Comment = '%1 = column name; is-IS=Ytri taflan er ekki með dálk fyrir keyrslukenni sem heitir %1.';
        RunIdTypeErr: Label 'The run ID column %1 must have the type uniqueidentifier, not %2.', Comment = '%1 = column name, %2 = data type; is-IS=Dálkur keyrslukennis, %1, verður að vera af gerðinni uniqueidentifier, ekki %2.';
        BatchMissingErr: Label 'The external table has no batch number column named %1.', Comment = '%1 = column name; is-IS=Ytri taflan er ekki með dálk fyrir bunkanúmer sem heitir %1.';
        BatchTypeErr: Label 'The batch number column %1 must have the type int, not %2.', Comment = '%1 = column name, %2 = data type; is-IS=Dálkur bunkanúmers, %1, verður að vera af gerðinni int, ekki %2.';
        ColumnMissingErr: Label 'The external table has no column named %1. Upper and lower case must match.', Comment = '%1 = column name; is-IS=Ytri taflan er ekki með dálk sem heitir %1. Há- og lágstafir verða að stemma.';
        ColumnGeneratedErr: Label 'SQL Server fills the column %1 itself (identity, computed, rowversion or generated always). Choose another column.', Comment = '%1 = column name; is-IS=SQL Server fyllir sjálfur út dálkinn %1 (identity, computed, rowversion eða generated always). Veldu annan dálk.';
        RequiredColumnErr: Label 'The external column %1 needs a value but is not mapped and has no default.', Comment = '%1 = column name; is-IS=Ytri dálkurinn %1 þarf gildi en er ekki varpað og hefur ekkert sjálfgildi.';
        KeyNullErr: Label 'The key column %1 allows NULL.', Comment = '%1 = column name; is-IS=Lykildálkurinn %1 leyfir NULL.';
        NoUniqueIndexErr: Label 'No unique index on the external table has exactly the key columns.', Comment = 'is-IS=Enginn einkvæmur vísir á ytri töflunni er með nákvæmlega lykildálkana.';
        TypeErr: Label 'The field %1 (%2) cannot be written to the column %3 (%4).', Comment = '%1 = field caption, %2 = field type, %3 = column name, %4 = data type; is-IS=Ekki er hægt að skrifa reitinn %1 (%2) í dálkinn %3 (%4).';
        TooShortErr: Label 'The field %1 holds %2 characters and does not fit in the column %3 (%4).', Comment = '%1 = field caption, %2 = field length, %3 = column name, %4 = data type; is-IS=Reiturinn %1 rúmar %2 stafi og kemst ekki fyrir í dálknum %3 (%4).';
        CodePageMsg: Label 'Characters outside the code page of the column %1 can be lost.', Comment = '%1 = column name; is-IS=Stafir utan stafasetts dálksins %1 geta glatast.';
}
