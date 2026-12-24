namespace Origo.Bifrost.ODBC;

/// <summary>
/// Releases a write mapping: the only code that stores the status Released. The full check runs in the same call, so an
/// earlier result is never trusted. An instance is bound only around the one save, and only inside this codeunit.
/// </summary>
codeunit 73741269 "ODBC Mapping Release ori"
{
    Access = Internal;
    EventSubscriberInstance = Manual;
    InherentPermissions = X;

    var
        ReleasingCode: Code[20];
        ReleaseRefusedErr: Label 'The mapping %1 cannot be released:%2', Comment = '%1 = mapping code, %2 = list of findings; is-IS=Ekki er hægt að gefa út vörpunina %1:%2';
        ChangedErr: Label 'The mapping %1 or its source was changed during the check. Try again.', Comment = '%1 = mapping code; is-IS=Vörpuninni %1 eða uppsprettu hennar var breytt meðan á athugun stóð. Reyndu aftur.';

    /// <summary>
    /// Checks and releases one mapping. Refuses a user who is not an ODBC administrator, a session outside the Web Client,
    /// active setup mode and any finding of Check mapping.
    /// </summary>
    /// <param name="MappingCode">The mapping to release.</param>
    internal procedure Release(MappingCode: Code[20])
    var
        Mapping: Record "ODBC Write Mapping ori";
        WriteGuard: Codeunit "ODBC Write Guard ori";
        MappingCheck: Codeunit "ODBC Mapping Check ori";
        Saver: Codeunit "ODBC Mapping Release ori";
        Findings: List of [Text];
        Notes: List of [Text];
        DataTypes: Dictionary of [Integer, Text];
        NullFields: List of [Integer];
        Before: Text;
    begin
        WriteGuard.AssertMayRelease();
        Mapping.Get(MappingCode);
        Before := Snapshot(Mapping);
        MappingCheck.Check(Mapping, Findings, Notes, DataTypes, NullFields);
        if Findings.Count() > 0 then
            Error(ReleaseRefusedErr, MappingCode, MappingCheck.ToLines(Findings));

        // The check called the other database. What it approved must be exactly what is stored now. Every change of a
        // field line or of the source target takes the same lock on the mapping first (ODBC Mapping Guard ori).
        Mapping.ReadIsolation := IsolationLevel::UpdLock;
        Mapping.Get(MappingCode);
        if Snapshot(Mapping) <> Before then
            Error(ChangedErr, MappingCode);

        MappingCheck.StoreDataTypes(MappingCode, DataTypes, NullFields);
        Mapping.Get(MappingCode);
        Mapping.Status := Mapping.Status::Released;
        Mapping.Version += 1;
        Mapping."Released By" := CopyStr(UserId(), 1, MaxStrLen(Mapping."Released By"));
        Mapping."Released At" := CurrentDateTime();
        Saver.SetReleasing(MappingCode);
        BindSubscription(Saver);
        Mapping.Modify();
        UnbindSubscription(Saver);
    end;

    internal procedure SetReleasing(MappingCode: Code[20])
    begin
        ReleasingCode := MappingCode;
    end;

    // Everything the check depends on: the mapping, its field lines and the target of the source.
    local procedure Snapshot(Mapping: Record "ODBC Write Mapping ori"): Text
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        Source: Record "ODBC Source ori";
        Parts: JsonArray;
        Result: Text;
    begin
        Parts.Add(Format(Mapping.SystemId));
        Parts.Add(Mapping."ODBC Source Code");
        Parts.Add(Mapping."Source Table ID");
        Parts.Add(Mapping."Table Filter");
        Parts.Add(Mapping."External Schema");
        Parts.Add(Mapping."External Table");
        Parts.Add(Mapping."Run ID Column");
        Parts.Add(Mapping."Batch No. Column");
        Parts.Add(Mapping."Rows per Batch");
        Parts.Add(Mapping."Row Cap");
        MappingField.SetRange("Mapping Code", Mapping.Code);
        if MappingField.FindSet() then
            repeat
                Parts.Add(MappingField."Field No.");
                Parts.Add(MappingField."External Column");
                Parts.Add(MappingField."Key");
                Parts.Add(MappingField.Filterable);
            until MappingField.Next() = 0;
        if Source.Get(Mapping."ODBC Source Code") then begin
            Parts.Add(Format(Source.SystemId));
            Parts.Add(Source.Purpose.AsInteger());
            Parts.Add(Source."Database Alias");
            Parts.Add(Source."Relay Connection Code");
            Parts.Add(Source.Transport.AsInteger());
        end;
        Parts.WriteTo(Result);
        exit(Result);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"ODBC Mapping Guard ori", OnGetIsReleasing, '', false, false)]
    local procedure AnswerIsReleasing(Mapping: Record "ODBC Write Mapping ori"; var IsReleasing: Boolean)
    begin
        IsReleasing := (ReleasingCode <> '') and (Mapping.Code = ReleasingCode) and (Mapping.CurrentCompany() = CompanyName());
    end;
}
