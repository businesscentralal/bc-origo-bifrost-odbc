namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;

/// <summary>
/// Keeps write mappings honest. The rules run on every write, also when the table triggers are skipped: only Release
/// stores Released, any change stores Draft, and a write source with a new target needs its mappings released again.
/// It also closes the mapping and run tables for Data.Records.Set.
/// </summary>
codeunit 73741267 "ODBC Mapping Guard ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    [EventSubscriber(ObjectType::Table, Database::"ODBC Write Mapping ori", OnBeforeInsertEvent, '', false, false)]
    local procedure DraftOnInsert(var Rec: Record "ODBC Write Mapping ori"; RunTrigger: Boolean)
    begin
        if Rec.IsTemporary() then
            exit;
        SetDraft(Rec);
        Rec.Version := 0;
    end;

    [EventSubscriber(ObjectType::Table, Database::"ODBC Write Mapping ori", OnBeforeModifyEvent, '', false, false)]
    local procedure DraftOnModify(var Rec: Record "ODBC Write Mapping ori"; var xRec: Record "ODBC Write Mapping ori"; RunTrigger: Boolean)
    begin
        if Rec.IsTemporary() then
            exit;
        CheckChange(Rec, Rec.Code);
    end;

    // A rename also saves the other fields of the record.
    [EventSubscriber(ObjectType::Table, Database::"ODBC Write Mapping ori", OnBeforeRenameEvent, '', false, false)]
    local procedure DraftOnRename(var Rec: Record "ODBC Write Mapping ori"; var xRec: Record "ODBC Write Mapping ori"; RunTrigger: Boolean)
    begin
        if Rec.IsTemporary() then
            exit;
        CheckChange(Rec, xRec.Code);
        SetDraft(Rec);
    end;

    local procedure CheckChange(var Mapping: Record "ODBC Write Mapping ori"; StoredCode: Code[20])
    var
        Stored: Record "ODBC Write Mapping ori";
        IsReleasing: Boolean;
    begin
        OnGetIsReleasing(Mapping, IsReleasing);
        if IsReleasing then
            exit;
        // A user who changes a source has no permission on the mappings. That path only ever stores Draft.
        if not Stored.ReadPermission() then begin
            SetDraft(Mapping);
            exit;
        end;
        // xRec equals Rec on a write from code, so the stored row is read on its own.
        Stored.ChangeCompany(Mapping.CurrentCompany());
        if not Stored.Get(StoredCode) then
            exit;
        Mapping.Version := Stored.Version;
        if (Mapping.Status = Mapping.Status::Released) and (Stored.Status = Stored.Status::Released) and not IsChanged(Mapping, Stored) then begin
            Mapping."Released By" := Stored."Released By";
            Mapping."Released At" := Stored."Released At";
        end else
            SetDraft(Mapping);
    end;

    local procedure SetDraft(var Mapping: Record "ODBC Write Mapping ori")
    begin
        Mapping.Status := Mapping.Status::Draft;
        Clear(Mapping."Released By");
        Clear(Mapping."Released At");
    end;

    local procedure IsChanged(Mapping: Record "ODBC Write Mapping ori"; Stored: Record "ODBC Write Mapping ori"): Boolean
    begin
        exit(
            (Mapping.Description <> Stored.Description) or
            (Mapping."ODBC Source Code" <> Stored."ODBC Source Code") or
            (Mapping."Source Table ID" <> Stored."Source Table ID") or
            (Mapping."Table Filter" <> Stored."Table Filter") or
            (Mapping."External Schema" <> Stored."External Schema") or
            (Mapping."External Table" <> Stored."External Table") or
            (Mapping."Run ID Column" <> Stored."Run ID Column") or
            (Mapping."Batch No. Column" <> Stored."Batch No. Column") or
            (Mapping."Rows per Batch" <> Stored."Rows per Batch") or
            (Mapping."Row Cap" <> Stored."Row Cap"));
    end;

    [EventSubscriber(ObjectType::Table, Database::"ODBC Write Mapping Field ori", OnBeforeInsertEvent, '', false, false)]
    local procedure DraftOnFieldInsert(var Rec: Record "ODBC Write Mapping Field ori"; RunTrigger: Boolean)
    begin
        if not Rec.IsTemporary() then
            DraftMappingOfField(Rec, Rec."Mapping Code");
    end;

    [EventSubscriber(ObjectType::Table, Database::"ODBC Write Mapping Field ori", OnBeforeModifyEvent, '', false, false)]
    local procedure DraftOnFieldModify(var Rec: Record "ODBC Write Mapping Field ori"; var xRec: Record "ODBC Write Mapping Field ori"; RunTrigger: Boolean)
    var
        Stored: Record "ODBC Write Mapping Field ori";
    begin
        if Rec.IsTemporary() then
            exit;
        Stored.ChangeCompany(Rec.CurrentCompany());
        if Stored.Get(Rec."Mapping Code", Rec."Field No.") then
            if (Rec."External Column" = Stored."External Column") and (Rec."Key" = Stored."Key") and (Rec.Filterable = Stored.Filterable) and (Rec."External Data Type" = Stored."External Data Type") and (Rec."Allows NULL" = Stored."Allows NULL") then
                exit;
        DraftMappingOfField(Rec, Rec."Mapping Code");
    end;

    [EventSubscriber(ObjectType::Table, Database::"ODBC Write Mapping Field ori", OnBeforeRenameEvent, '', false, false)]
    local procedure DraftOnFieldRename(var Rec: Record "ODBC Write Mapping Field ori"; var xRec: Record "ODBC Write Mapping Field ori"; RunTrigger: Boolean)
    begin
        if Rec.IsTemporary() then
            exit;
        DraftMappingOfField(Rec, xRec."Mapping Code");
        DraftMappingOfField(Rec, Rec."Mapping Code");
    end;

    [EventSubscriber(ObjectType::Table, Database::"ODBC Write Mapping Field ori", OnBeforeDeleteEvent, '', false, false)]
    local procedure DraftOnFieldDelete(var Rec: Record "ODBC Write Mapping Field ori"; RunTrigger: Boolean)
    var
        IsDeletedWithMapping: Boolean;
    begin
        if Rec.IsTemporary() then
            exit;
        OnGetIsDeletedWithMapping(Rec, IsDeletedWithMapping);
        if not IsDeletedWithMapping then
            DraftMappingOfField(Rec, Rec."Mapping Code");
    end;

    local procedure DraftMappingOfField(MappingField: Record "ODBC Write Mapping Field ori"; MappingCode: Code[20])
    var
        Mapping: Record "ODBC Write Mapping ori";
    begin
        Mapping.ChangeCompany(MappingField.CurrentCompany());
        // Waits for a release in progress, and makes a later release see this change.
        Mapping.ReadIsolation := IsolationLevel::UpdLock;
        if not Mapping.Get(MappingCode) then
            exit;
        if Mapping.Status = Mapping.Status::Draft then
            exit;
        Mapping.Status := Mapping.Status::Draft;
        Mapping.Modify();
    end;

    [EventSubscriber(ObjectType::Table, Database::"ODBC Source ori", OnBeforeModifyEvent, '', false, false)]
    local procedure DraftOnSourceModify(var Rec: Record "ODBC Source ori"; var xRec: Record "ODBC Source ori"; RunTrigger: Boolean)
    var
        Stored: Record "ODBC Source ori";
    begin
        if Rec.IsTemporary() then
            exit;
        Stored.ChangeCompany(Rec.CurrentCompany());
        if not Stored.Get(Rec.Code) then
            exit;
        if (Rec."Database Alias" <> Stored."Database Alias") or (Rec."Relay Connection Code" <> Stored."Relay Connection Code") or (Rec.Transport <> Stored.Transport) then
            DraftMappingsOfSource(Rec.CurrentCompany(), Rec.Code);
    end;

    [EventSubscriber(ObjectType::Table, Database::"ODBC Source ori", OnBeforeRenameEvent, '', false, false)]
    local procedure DraftOnSourceRename(var Rec: Record "ODBC Source ori"; var xRec: Record "ODBC Source ori"; RunTrigger: Boolean)
    begin
        if not Rec.IsTemporary() then
            DraftMappingsOfSource(Rec.CurrentCompany(), xRec.Code);
    end;

    [EventSubscriber(ObjectType::Table, Database::"ODBC Source ori", OnBeforeDeleteEvent, '', false, false)]
    local procedure DraftOnSourceDelete(var Rec: Record "ODBC Source ori"; RunTrigger: Boolean)
    begin
        if not Rec.IsTemporary() then
            DraftMappingsOfSource(Rec.CurrentCompany(), Rec.Code);
    end;

    // A user who may change a source has no permission on the mappings, so this step carries its own, for this table only.
    [InherentPermissions(PermissionObjectType::TableData, Database::"ODBC Write Mapping ori", 'RM', InherentPermissionsScope::Both)]
    local procedure DraftMappingsOfSource(InCompany: Text; SourceCode: Code[20])
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingOfSource: Record "ODBC Write Mapping ori";
    begin
        MappingOfSource.ChangeCompany(InCompany);
        Mapping.ChangeCompany(InCompany);
        // Drafts are locked too: a release in progress must see the new target.
        MappingOfSource.ReadIsolation := IsolationLevel::UpdLock;
        MappingOfSource.SetRange("ODBC Source Code", SourceCode);
        if MappingOfSource.FindSet() then
            repeat
                if MappingOfSource.Status = MappingOfSource.Status::Released then begin
                    Mapping.Get(MappingOfSource.Code);
                    Mapping.Status := Mapping.Status::Draft;
                    Mapping.Modify();
                end;
            until MappingOfSource.Next() = 0;
    end;

    // Only ever closes: a mapping decides what leaves Business Central and the run tables are its audit trail.
    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnAfterIsTableWriteRestrictedForDataRecords, '', false, false)]
    local procedure CloseForDataRecords(TableNo: Integer; Force: Boolean; var IsRestricted: Boolean)
    begin
        if TableNo in [
            Database::"ODBC Write Mapping ori",
            Database::"ODBC Write Mapping Field ori",
            Database::"ODBC Write Run ori",
            Database::"ODBC Write Batch ori",
            Database::"ODBC Write Batch Record ori"]
        then
            IsRestricted := true;
    end;

    /// <summary>Answered only by ODBC Mapping Release ori while it stores a release.</summary>
    /// <param name="Mapping">The mapping being saved.</param>
    /// <param name="IsReleasing">Set to true when this save is the release itself.</param>
    [InternalEvent(false)]
    local procedure OnGetIsReleasing(Mapping: Record "ODBC Write Mapping ori"; var IsReleasing: Boolean)
    begin
    end;

    /// <summary>Answered only by ODBC Mapping Delete ori while the mapping of the line is being deleted.</summary>
    /// <param name="MappingField">The field line being deleted.</param>
    /// <param name="IsDeletedWithMapping">Set to true when the line goes together with its mapping.</param>
    [InternalEvent(false)]
    local procedure OnGetIsDeletedWithMapping(MappingField: Record "ODBC Write Mapping Field ori"; var IsDeletedWithMapping: Boolean)
    begin
    end;
}
