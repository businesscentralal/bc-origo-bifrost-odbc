namespace Origo.Bifrost.ODBC;

using System.Upgrade;

/// <summary>
/// Removes the stored AES key secrets (secret kind 3, removed with story #76) of every ODBC source, and makes write runs
/// available for a retention policy (#136).
/// </summary>
codeunit 73741299 "ODBC Upgrade ori"
{
    Subtype = Upgrade;
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    trigger OnUpgradePerCompany()
    begin
        UpgradeAesSecrets();
        UpgradeRetention();
    end;

    local procedure UpgradeAesSecrets()
    var
        UpgradeTag: Codeunit "Upgrade Tag";
    begin
        if UpgradeTag.HasUpgradeTag(RemoveAesKeyTagTok) then
            exit;
        RemoveAesSecrets();
        UpgradeTag.SetUpgradeTag(RemoveAesKeyTagTok);
    end;

    local procedure UpgradeRetention()
    var
        UpgradeTag: Codeunit "Upgrade Tag";
        Retention: Codeunit "ODBC Retention ori";
    begin
        if UpgradeTag.HasUpgradeTag(RetentionTagTok) then
            exit;
        Retention.Register();
        UpgradeTag.SetUpgradeTag(RetentionTagTok);
    end;

    /// <summary>The upgrade tag set after the AES secrets were removed.</summary>
    /// <returns>The tag text.</returns>
    procedure GetRemoveAesKeyTag(): Code[250]
    begin
        exit(RemoveAesKeyTagTok);
    end;

    /// <summary>
    /// Deletes the kind-3 secret, its length entry and its fingerprint entry for every ODBC source. Values are never read. Idempotent.
    /// </summary>
    procedure RemoveAesSecrets()
    var
        Source: Record "ODBC Source ori";
    begin
        if Source.FindSet() then
            repeat
                DeleteEntry(Source.SystemId, '');
                DeleteEntry(Source.SystemId, '-L');
                DeleteEntry(Source.SystemId, '-F');
            until Source.Next() = 0;
    end;

    /// <summary>Writes one synthetic legacy entry. IsolatedStorage is per app, so the test app cannot seed the legacy keys itself.</summary>
    /// <param name="OwnerId">SystemId of the ODBC source.</param>
    /// <param name="Suffix">Empty for the secret, -L for the length entry or -F for the fingerprint entry.</param>
    /// <param name="Value">Synthetic value.</param>
    internal procedure SetLegacyEntry(OwnerId: Guid; Suffix: Text; Value: Text)
    begin
        IsolatedStorage.Set(EntryKey(OwnerId, Suffix), Value, DataScope::Company);
    end;

    /// <summary>Tells whether a legacy entry exists. The value is never read.</summary>
    /// <param name="OwnerId">SystemId of the ODBC source.</param>
    /// <param name="Suffix">Empty for the secret, -L for the length entry or -F for the fingerprint entry.</param>
    /// <returns>True when the entry exists.</returns>
    internal procedure HasLegacyEntry(OwnerId: Guid; Suffix: Text): Boolean
    begin
        exit(IsolatedStorage.Contains(EntryKey(OwnerId, Suffix), DataScope::Company));
    end;

    local procedure EntryKey(OwnerId: Guid; Suffix: Text): Text
    begin
        exit(StrSubstNo(KeyTok, DelChr(Format(OwnerId), '=', '{}'), RemovedKindOrdinal()) + Suffix);
    end;

    local procedure DeleteEntry(OwnerId: Guid; Suffix: Text)
    var
        StorageKey: Text;
    begin
        StorageKey := EntryKey(OwnerId, Suffix);
        if IsolatedStorage.Contains(StorageKey, DataScope::Company) then
            IsolatedStorage.Delete(StorageKey, DataScope::Company);
    end;

    local procedure RemovedKindOrdinal(): Integer
    begin
        exit(3);
    end;

    var
        RetentionTagTok: Label 'ORI-ODBC-136-WRITE-RUN-RETENTION-20261225', Locked = true;
        RemoveAesKeyTagTok: Label 'ORI-ODBC-76-REMOVE-AES-KEY-20261215', Locked = true;
        KeyTok: Label 'ODBC-%1-%2', Locked = true;
}
