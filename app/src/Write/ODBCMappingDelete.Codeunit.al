namespace Origo.Bifrost.ODBC;

/// <summary>
/// Deletes the field lines together with their mapping. The lines that go with the mapping do not store it as Draft: a
/// write to the mapping during its own deletion makes the record stale and the deletion fails. An instance is bound only
/// around that cascade, and only inside this codeunit.
/// </summary>
codeunit 73741223 "ODBC Mapping Delete ori"
{
    Access = Internal;
    EventSubscriberInstance = Manual;
    InherentPermissions = X;

    var
        DeletingCode: Code[20];
        DeletingCompany: Text;

    /// <summary>Deletes the field lines of a mapping that is being deleted. Call only from OnDelete of the mapping.</summary>
    /// <param name="Mapping">The mapping being deleted.</param>
    internal procedure DeleteFieldLines(var Mapping: Record "ODBC Write Mapping ori")
    var
        Stored: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        Cascade: Codeunit "ODBC Mapping Delete ori";
    begin
        MappingField.SetRange("Mapping Code", Mapping.Code);
        // A temporary mapping leaves the stored one in place, so its lines draft it as usual.
        if Mapping.IsTemporary() then begin
            MappingField.DeleteAll(true);
            exit;
        end;
        // The same lock as every other change of a field line: it waits for a release in progress.
        Stored.ChangeCompany(Mapping.CurrentCompany());
        Stored.ReadIsolation := IsolationLevel::UpdLock;
        if Stored.Get(Mapping.Code) then;

        Cascade.SetDeleting(Mapping.Code, Mapping.CurrentCompany());
        BindSubscription(Cascade);
        MappingField.DeleteAll(true);
        UnbindSubscription(Cascade);
    end;

    internal procedure SetDeleting(MappingCode: Code[20]; InCompany: Text)
    begin
        DeletingCode := MappingCode;
        DeletingCompany := InCompany;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"ODBC Mapping Guard ori", OnGetIsDeletedWithMapping, '', false, false)]
    local procedure AnswerIsDeletedWithMapping(MappingField: Record "ODBC Write Mapping Field ori"; var IsDeletedWithMapping: Boolean)
    begin
        if (MappingField."Mapping Code" = DeletingCode) and (MappingField.CurrentCompany() = DeletingCompany) then
            IsDeletedWithMapping := true;
    end;
}
