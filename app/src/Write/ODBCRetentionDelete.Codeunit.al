namespace Origo.Bifrost.ODBC;

using System.DataAdministration;

/// <summary>
/// Deletes the write runs that a retention policy has selected, with their batches and stored record IDs. The filters of
/// a policy can be changed, so the protection is here: a run that still has rows to send, or a batch
/// without an answer that may still be written, is skipped without an error, whatever its age.
/// It is the only code that may delete run records. No permission set grants that right.
/// </summary>
codeunit 73741221 "ODBC Retention Delete ori" implements "Reten. Pol. Deleting"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>Deletes the selected runs that are not protected, at most as many as the retention run allows.</summary>
    /// <param name="RecordRef">The runs that the retention policy selected.</param>
    /// <param name="RetenPolDeletingParam">The parameters of this retention run.</param>
    procedure DeleteRecords(var RecordRef: RecordRef; var RetenPolDeletingParam: Record "Reten. Pol. Deleting Param" temporary)
    var
        WriteRun: Record "ODBC Write Run ori";
        SelectedRuns: Dictionary of [Guid, DateTime];
        RunId: Guid;
        DeletedCount: Integer;
    begin
        if RecordRef.Number() <> Database::"ODBC Write Run ori" then
            exit;
        // The deletion below has its own rights, so no subscriber has to delete for a user without them.
        RetenPolDeletingParam."Skip Event Indirect Perm. Req." := true;
        if RecordRef.FindSet() then
            repeat
                RecordRef.SetTable(WriteRun);
                SelectedRuns.Add(WriteRun."Run ID", WriteRun.SystemModifiedAt);
            until RecordRef.Next() = 0;
        DeletedCount := 0;
        foreach RunId in SelectedRuns.Keys() do begin
            if DeletedCount >= RetenPolDeletingParam."Max. Number of Rec. to Delete" then begin
                RetenPolDeletingParam."Skip Event Rec. Limit Exceeded" := false;
                exit;
            end;
            if DeleteRun(RunId, SelectedRuns.Get(RunId)) then
                DeletedCount += 1;
            // One transaction per run: a send that checks for other runs on its table never waits for the whole cleanup.
            Commit();
        end;
    end;

    /// <summary>
    /// Deletes one run with its children. Locks the run first, as ODBC Write Ledger ori does before every change, and
    /// then decides, so a run that is started or resumed after it was selected is kept.
    /// </summary>
    /// <param name="RunId">The run.</param>
    /// <param name="SelectedModifiedAt">When the run was last changed, as read when it was selected.</param>
    /// <returns>True when the run was deleted.</returns>
    [InherentPermissions(PermissionObjectType::TableData, Database::"ODBC Write Run ori", 'RD', InherentPermissionsScope::Both)]
    [InherentPermissions(PermissionObjectType::TableData, Database::"ODBC Write Batch ori", 'RD', InherentPermissionsScope::Both)]
    [InherentPermissions(PermissionObjectType::TableData, Database::"ODBC Write Batch Record ori", 'RD', InherentPermissionsScope::Both)]
    internal procedure DeleteRun(RunId: Guid; SelectedModifiedAt: DateTime): Boolean
    var
        WriteRun: Record "ODBC Write Run ori";
        Batch: Record "ODBC Write Batch ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
    begin
        WriteRun.ReadIsolation := IsolationLevel::UpdLock;
        if not WriteRun.Get(RunId) then
            exit(false);
        if WriteRun.SystemModifiedAt <> SelectedModifiedAt then
            exit(false);
        if not MayDelete(WriteRun) then
            exit(false);
        // Batch 0, the records of the preview, has no batch row. The record IDs are therefore deleted by run.
        BatchRecord.SetRange("Run ID", RunId);
        BatchRecord.DeleteAll(true);
        Batch.SetRange("Run ID", RunId);
        Batch.DeleteAll(true);
        WriteRun.Delete(true);
        exit(true);
    end;

    // Names what may go, so a status that is added later is kept until somebody decides otherwise.
    local procedure MayDelete(WriteRun: Record "ODBC Write Run ori"): Boolean
    var
        Batch: Record "ODBC Write Batch ori";
        Ledger: Codeunit "ODBC Write Ledger ori";
    begin
        Batch.SetRange("Run ID", WriteRun."Run ID");
        case WriteRun.Status of
            WriteRun.Status::Previewed:
                begin
                    Batch.SetFilter(Status, '<>%1', Batch.Status::Pending);
                    if not Batch.IsEmpty() then
                        exit(false);
                    Batch.SetRange(Status);
                    Batch.SetFilter(Attempts, '<>0');
                    exit(Batch.IsEmpty());
                end;
            WriteRun.Status::Running, WriteRun.Status::Completed, WriteRun.Status::Unknown:
                begin
                    Batch.SetFilter(Status, '<>%1&<>%2&<>%3', Batch.Status::Confirmed, Batch.Status::Sent, Batch.Status::Unknown);
                    if not Batch.IsEmpty() then
                        exit(false);
                    exit(Ledger.WaitUntil(WriteRun) = 0DT);
                end;
            else
                exit(false);
        end;
    end;
}
