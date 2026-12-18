namespace Origo.Bifrost.ODBC;

/// <summary>Session-local metadata for the current ODBC call. Holds only fixed states, never pointers, request data or credentials.</summary>
/// <remarks>The client resets this before validation; the relay records the reply path and cleanup even when it raises an error.</remarks>
codeunit 73741262 "ODBC Call Metadata ori"
{
    Access = Internal;
    SingleInstance = true;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>Starts a call with inline transport and no temporary blobs to delete.</summary>
    procedure Reset()
    begin
        BlobResponse := false;
        CleanupAttempted := false;
        CleanupSucceeded := false;
    end;

    /// <summary>Records that the relay reply selected the queryFileId path, including a failed download.</summary>
    procedure MarkBlobResponse()
    begin
        BlobResponse := true;
    end;

    /// <summary>Records the combined request and response cleanup result before any transport error is raised.</summary>
    /// <param name="Attempted">At least one temporary blob pointer was present.</param>
    /// <param name="Succeeded">Both temporary blobs were deleted successfully.</param>
    procedure RecordCleanup(Attempted: Boolean; Succeeded: Boolean)
    begin
        CleanupAttempted := Attempted;
        CleanupSucceeded := Succeeded;
    end;

    /// <summary>Returns only the fixed inline or blob dimension value.</summary>
    /// <returns>Response transport, independent of the source's Blob link.</returns>
    procedure ResponseTransport(): Text
    begin
        if BlobResponse then
            exit('blob');
        exit('inline');
    end;

    /// <summary>Returns only the fixed none, deleted or failed dimension value.</summary>
    /// <returns>Combined cleanup outcome, including after a failed call.</returns>
    procedure BlobCleanup(): Text
    begin
        if not CleanupAttempted then
            exit('none');
        if CleanupSucceeded then
            exit('deleted');
        exit('failed');
    end;

    var
        BlobResponse: Boolean;
        CleanupAttempted: Boolean;
        CleanupSucceeded: Boolean;
}
