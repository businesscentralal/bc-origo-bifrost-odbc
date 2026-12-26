namespace Origo.Bifrost.ODBC;

/// <summary>
/// Keeps write sources apart from read sources. The rules run on every insert and modify of a source, also when the
/// table triggers are skipped: the purpose is fixed, and writes are switched on only by an ODBC administrator in the Web Client.
/// </summary>
codeunit 73741266 "ODBC Write Guard ori"
{
    Access = Internal;
    InherentPermissions = X;

    /// <summary>
    /// The guard for every write to an ODBC source. It passes only for a write source with writes enabled that is not
    /// blocked, names a database alias and has no stored connection string.
    /// </summary>
    /// <param name="Source">The source as stored.</param>
    internal procedure AssertCanWrite(Source: Record "ODBC Source ori")
    var
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
    begin
        if Source.Purpose <> Source.Purpose::Write then
            Error(NotWriteSourceErr, Source.Code);
        if not Source."Writes Enabled" then
            Error(WritesNotEnabledErr, Source.Code);
        if Source.Blocked then
            Error(BlockedErr, Source.Code);
        if Source."Database Alias" = '' then
            Error(AliasRequiredErr, Source.Code);
        if SecretMgt.HasSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString) then
            Error(ConnectionStoredErr, Source.Code);
    end;

    /// <summary>The checks of who may switch writes on: purpose, administrator and Web Client.</summary>
    /// <param name="Source">The source being changed.</param>
    internal procedure AssertMaySwitchOn(Source: Record "ODBC Source ori")
    begin
        if Source.Purpose <> Source.Purpose::Write then
            Error(NotWriteSourceErr, Source.Code);
        if not IsAdministrator() then
            Error(NotAdministratorErr);
        if not IsWebClient() then
            Error(WebClientOnlyErr);
    end;

    /// <summary>The checks of who may release a write mapping: administrator and Web Client.</summary>
    internal procedure AssertMayRelease()
    begin
        if not IsAdministrator() then
            Error(ReleaseNotAdministratorErr);
        if not IsWebClient() then
            Error(ReleaseWebClientOnlyErr);
    end;

    local procedure IsAdministrator(): Boolean
    var
        AdminGate: Record "ODBC Admin Gate ori";
    begin
        exit(AdminGate.WritePermission());
    end;

    local procedure IsWebClient(): Boolean
    var
        ClientType: ClientType;
    begin
        ClientType := CurrentClientType();
        OnGetClientType(ClientType);
        exit(ClientType = ClientType::Web);
    end;

    /// <summary>Refuses a change of purpose on a stored source.</summary>
    /// <param name="Source">The source being changed.</param>
    internal procedure AssertPurposeUnchanged(Source: Record "ODBC Source ori")
    var
        Stored: Record "ODBC Source ori";
    begin
        if not GetStored(Source, Stored) then
            exit;
        if Source.Purpose <> Stored.Purpose then
            Error(PurposeFixedErr, Source.Code);
    end;

    /// <summary>True when the stored source already has writes enabled.</summary>
    /// <param name="Source">The source being changed.</param>
    /// <returns>False for a source that is not stored yet.</returns>
    internal procedure IsStoredEnabled(Source: Record "ODBC Source ori"): Boolean
    var
        Stored: Record "ODBC Source ori";
    begin
        if not GetStored(Source, Stored) then
            exit(false);
        exit(Stored."Writes Enabled");
    end;

    local procedure GetStored(Source: Record "ODBC Source ori"; var Stored: Record "ODBC Source ori"): Boolean
    begin
        // xRec equals Rec on a write from code, so the stored row is read on its own.
        Stored.ChangeCompany(Source.CurrentCompany());
        exit(Stored.Get(Source.Code));
    end;

    local procedure AssertCanSwitchOn(Source: Record "ODBC Source ori"; SourceId: Guid)
    var
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
    begin
        // The permission and the stored secret are those of the calling company.
        if Source.CurrentCompany() <> CompanyName() then
            Error(OtherCompanyErr);
        AssertMaySwitchOn(Source);
        if Source."Database Alias" = '' then
            Error(AliasRequiredErr, Source.Code);
        if SecretMgt.HasSecret(SourceId, Enum::"ODBC Secret Kind ori"::ConnectionString) then
            Error(ConnectionStoredErr, Source.Code);
    end;

    // The rules for saving over a stored source, shared by modify and rename.
    local procedure CheckChange(var Source: Record "ODBC Source ori"; Stored: Record "ODBC Source ori")
    begin
        // A new target needs a new decision by an administrator, also when the same save asks for writes.
        if (Source."Database Alias" <> Stored."Database Alias") or (Source."Relay Connection Code" <> Stored."Relay Connection Code") or (Source.Transport <> Stored.Transport) then
            Source."Writes Enabled" := false;
        if Source.Purpose <> Stored.Purpose then
            Error(PurposeFixedErr, Source.Code);
        if Source."Writes Enabled" and not Stored."Writes Enabled" then
            AssertCanSwitchOn(Source, Stored.SystemId);
    end;

    [EventSubscriber(ObjectType::Table, Database::"ODBC Source ori", OnBeforeInsertEvent, '', false, false)]
    local procedure CheckInsert(var Rec: Record "ODBC Source ori"; RunTrigger: Boolean)
    begin
        if Rec.IsTemporary() then
            exit;
        if Rec."Writes Enabled" then
            AssertCanSwitchOn(Rec, Rec.SystemId);
    end;

    [EventSubscriber(ObjectType::Table, Database::"ODBC Source ori", OnBeforeModifyEvent, '', false, false)]
    local procedure CheckModify(var Rec: Record "ODBC Source ori"; var xRec: Record "ODBC Source ori"; RunTrigger: Boolean)
    var
        Stored: Record "ODBC Source ori";
    begin
        if Rec.IsTemporary() then
            exit;
        if GetStored(Rec, Stored) then
            CheckChange(Rec, Stored);
    end;

    // A rename also saves the other fields of the record, so the same rules apply to it.
    [EventSubscriber(ObjectType::Table, Database::"ODBC Source ori", OnBeforeRenameEvent, '', false, false)]
    local procedure CheckRename(var Rec: Record "ODBC Source ori"; var xRec: Record "ODBC Source ori"; RunTrigger: Boolean)
    var
        Stored: Record "ODBC Source ori";
    begin
        if Rec.IsTemporary() then
            exit;
        Stored.ChangeCompany(Rec.CurrentCompany());
        if Stored.Get(xRec.Code) then
            CheckChange(Rec, Stored);
    end;

    [InternalEvent(false)]
    local procedure OnGetClientType(var CurrentType: ClientType)
    begin
    end;

    var
        NotWriteSourceErr: Label 'The ODBC source %1 is not a write source.', Comment = '%1 = source code; is-IS=ODBC-uppsprettan %1 er ekki skrifuppspretta.';
        WritesNotEnabledErr: Label 'Writes are not enabled for the ODBC source %1.', Comment = '%1 = source code; is-IS=Skrif eru ekki virk fyrir ODBC-uppsprettuna %1.';
        BlockedErr: Label 'The ODBC source %1 is blocked.', Comment = '%1 = source code; is-IS=ODBC-uppsprettan %1 er læst.';
        AliasRequiredErr: Label 'The write source %1 needs a database alias.', Comment = '%1 = source code; is-IS=Skrifuppsprettan %1 þarf gagnagrunnsalias.';
        ConnectionStoredErr: Label 'The write source %1 cannot use a connection string that is stored in Business Central.', Comment = '%1 = source code; is-IS=Skrifuppsprettan %1 má ekki nota tengistreng sem er geymdur í Business Central.';
        NotAdministratorErr: Label 'Only a user with the permission set BIFROST ODBCAdm ori can enable writes.', Comment = 'is-IS=Aðeins notandi með heimildasamstæðuna BIFROST ODBCAdm ori getur virkjað skrif.';
        WebClientOnlyErr: Label 'Writes can only be enabled in the Web Client.', Comment = 'is-IS=Aðeins er hægt að virkja skrif í vefbiðlaranum.';
        ReleaseNotAdministratorErr: Label 'Only a user with the permission set BIFROST ODBCAdm ori can release a write mapping.', Comment = 'is-IS=Aðeins notandi með heimildasamstæðuna BIFROST ODBCAdm ori getur gefið út skrifvörpun.';
        ReleaseWebClientOnlyErr: Label 'A write mapping can only be released in the Web Client.', Comment = 'is-IS=Aðeins er hægt að gefa út skrifvörpun í vefbiðlaranum.';
        PurposeFixedErr: Label 'The purpose of the ODBC source %1 cannot be changed. Create a new source instead.', Comment = '%1 = source code; is-IS=Ekki er hægt að breyta tilgangi ODBC-uppsprettunnar %1. Búðu frekar til nýja uppsprettu.';
        OtherCompanyErr: Label 'Writes can only be enabled in the company that is open.', Comment = 'is-IS=Aðeins er hægt að virkja skrif í fyrirtækinu sem er opið.';
}
