namespace Origo.Bifrost.ODBC;

using System.Security.Encryption;

/// <summary>
/// Sends one batch. The batch is stored as Sent and committed before the call leaves Business Central, so an error or a
/// lost session after that leaves a Sent batch behind. An error before that leaves the batch as it was, and so does a
/// session that may no longer send for the run.
/// </summary>
codeunit 73741275 "ODBC Write Send ori"
{
    Access = Internal;
    InherentPermissions = X;
    TableNo = "ODBC Write Batch ori";

    var
        ClaimedAt: DateTime;
        SendBefore: DateTime;
        Committed: Boolean;
        MappingChangedErr: Label 'The mapping %1 is not the version that the run was made with. Make a new run for the rows that are missing.', Comment = '%1 = mapping code; is-IS=Vörpunin %1 er ekki í þeirri útgáfu sem keyrslan var gerð með. Gerðu nýja keyrslu fyrir línurnar sem vantar.';
        ReadOnlyErr: Label 'The write source %1 is set to Read only.', Comment = '%1 = source code; is-IS=Skrifuppsprettan %1 er stillt á Eingöngu lestur.';

    trigger OnRun()
    var
        WriteRun: Record "ODBC Write Run ori";
        Ledger: Codeunit "ODBC Write Ledger ori";
        Client: Codeunit "ODBC Client ori";
        Parameters: JsonArray;
        SqlText: Text;
    begin
        Committed := false;
        WriteRun.Get(Rec."Run ID");
        Prepare(WriteRun, Rec, SqlText, Parameters);
        if not Ledger.MarkSent(Rec, Hash(SqlText, Parameters), ClaimedAt, SendBefore) then
            exit;
        Commit();
        Committed := true;
        Rec."Affected Rows" := Client.Execute(WriteRun."ODBC Source Code", SqlText, Parameters);
        // A trigger can change the count and the agent reports an unknown count as 0, so it decides nothing.
        Ledger.Settle(Rec, Rec.Status::Confirmed);
    end;

    /// <summary>Sets what must still hold when the batch is marked as sent.</summary>
    /// <param name="NewClaimedAt">What Claim returned for this session.</param>
    /// <param name="NewSendBefore">The time after which another run may use the same external table.</param>
    internal procedure SetClaim(NewClaimedAt: DateTime; NewSendBefore: DateTime)
    begin
        ClaimedAt := NewClaimedAt;
        SendBefore := NewSendBefore;
    end;

    /// <summary>Whether the last run got as far as storing Sent, so the request may have left Business Central.</summary>
    /// <returns>False when nothing was sent.</returns>
    internal procedure IsCommitted(): Boolean
    begin
        exit(Committed);
    end;

    // Everything that can refuse the batch without a call is checked here, so it does not end as Unknown.
    local procedure Prepare(WriteRun: Record "ODBC Write Run ori"; Batch: Record "ODBC Write Batch ori"; var SqlText: Text; var Parameters: JsonArray)
    var
        Mapping: Record "ODBC Write Mapping ori";
        Source: Record "ODBC Source ori";
        WriteGuard: Codeunit "ODBC Write Guard ori";
        Validation: Codeunit "ODBC Setup Validation ori";
        Ledger: Codeunit "ODBC Write Ledger ori";
        Batches: Codeunit "ODBC Write Batches ori";
    begin
        Mapping.Get(WriteRun."Mapping Code");
        // A change of the target of the source also sets the mapping to Draft, and a new release has a new version.
        if (Mapping.Status <> Mapping.Status::Released) or (Mapping.Version <> WriteRun."Mapping Version") then
            Error(MappingChangedErr, Mapping.Code);
        Source.Get(WriteRun."ODBC Source Code");
        WriteGuard.AssertCanWrite(Source);
        if Source."Read Only" then
            Error(ReadOnlyErr, Source.Code);
        Validation.ValidateSetup(Source.Code);
        Batches.Rebuild(Batch, Mapping.Code, Ledger.GetSystemIds(Batch), SqlText, Parameters);
    end;

    local procedure Hash(SqlText: Text; Parameters: JsonArray): Text
    var
        CryptographyManagement: Codeunit "Cryptography Management";
        HashAlgorithmType: Option MD5,SHA1,SHA256,SHA384,SHA512;
        ParameterText: Text;
    begin
        Parameters.WriteTo(ParameterText);
        exit(CryptographyManagement.GenerateHash(SqlText + ParameterText, HashAlgorithmType::SHA256));
    end;
}
