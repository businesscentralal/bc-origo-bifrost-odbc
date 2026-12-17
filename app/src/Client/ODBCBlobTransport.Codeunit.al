namespace Origo.Bifrost.ODBC;

using System.Azure.Storage;

/// <summary>Internal blob access for agent responses. Blob names are response- plus a validated GUID, never caller-controlled URLs.</summary>
codeunit 73741284 "ODBC Blob Transport ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>Initializes the blob client using the source's company-scoped credential.</summary>
    /// <param name="Source">Source with a configured blob container.</param>
    procedure Initialize(Source: Record "ODBC Source ori")
    var
        Container: Record "ODBC Blob Container ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Authorization: Codeunit "Storage Service Authorization";
        Secret: SecretText;
    begin
        Container.Get(Source."Blob Container Code");
        Secret := SecretMgt.GetSecret(Container.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret);
        StorageAccount := Container."Storage Account";
        ContainerName := Container."Container Name";
        if (StorageAccount = '') or (ContainerName = '') or
           (DelChr(StorageAccount, '=', 'abcdefghijklmnopqrstuvwxyz0123456789') <> '') or
           (DelChr(ContainerName, '=', 'abcdefghijklmnopqrstuvwxyz0123456789-') <> '')
        then
            Error(BlobErr);
        if Container."Auth Type" = Container."Auth Type"::AccountKey then
            BlobAuthorization := Authorization.CreateSharedKey(Secret)
        else
            BlobAuthorization := Authorization.UseReadySAS(Secret);
        BlobClient.Initialize(StorageAccount, ContainerName, BlobAuthorization);
    end;

    /// <summary>Normalizes the agent's response pointer to the blob name the Local SQL Agent writes.</summary>
    /// <remarks>Accepts a hyphenated GUID in any case with at most one matching pair of braces; everything else is refused.
    /// The blob name is the fixed prefix plus the lowercase GUID without braces. Download and TryDelete share this check.</remarks>
    /// <param name="Pointer">The queryFileId value from the agent response.</param>
    /// <param name="BlobName">response- plus the lowercase GUID, empty when refused.</param>
    /// <returns>True when the pointer is an accepted GUID form.</returns>
    internal procedure TryGetResponseBlobName(Pointer: Text; var BlobName: Text): Boolean
    var
        Id: Text;
        Position: Integer;
    begin
        Clear(BlobName);
        Id := Pointer;
        if Id.StartsWith('{') or Id.EndsWith('}') then begin
            if not (Id.StartsWith('{') and Id.EndsWith('}')) then
                exit(false);
            Id := CopyStr(Id, 2, StrLen(Id) - 2);
        end;
        if StrLen(Id) <> 36 then
            exit(false);
        foreach Position in HyphenPositions() do
            if CopyStr(Id, Position, 1) <> '-' then
                exit(false);
        Id := LowerCase(Id);
        if DelChr(Id, '=', '0123456789abcdef-') <> '' then
            exit(false);
        if StrLen(DelChr(Id, '=', '0123456789abcdef')) <> 4 then
            exit(false);
        BlobName := ResponsePrefixTok + Id;
        exit(true);
    end;

    local procedure HyphenPositions() Positions: List of [Integer]
    begin
        Positions.Add(9);
        Positions.Add(14);
        Positions.Add(19);
        Positions.Add(24);
    end;

    /// <summary>Downloads a response from this configured container only.</summary>
    /// <param name="FileId">Agent's queryFileId pointer (a GUID); the blob read is response-GUID.</param>
    /// <param name="Body">JSON response.</param>
    procedure Download(FileId: Text; var Body: Text)
    var
        OperationResponse: Codeunit "ABS Operation Response";
        BlobName: Text;
        Handled: Boolean;
        Success: Boolean;
        HttpStatus: Integer;
        StorageCode: Text;
    begin
        if not TryGetResponseBlobName(FileId, BlobName) then
            Error(BlobErr);
        OnDownloadBlob(BlobName, Body, Handled, Success, HttpStatus, StorageCode);
        if Handled then begin
            if not Success then
                RaiseFailure(HttpStatus, StorageCode);
            exit;
        end;
        if not TryDownload(BlobName, Body, OperationResponse) then
            CaptureNoResponse(GetLastErrorCode());
        CheckResponse(OperationResponse);
    end;

    /// <summary>Best-effort removal of the ephemeral response blob, including after a relay failure.</summary>
    /// <remarks>An empty or invalid pointer makes no storage call.</remarks>
    /// <param name="FileId">Agent's queryFileId pointer (a GUID).</param>
    [TryFunction]
    procedure TryDelete(FileId: Text)
    var
        OperationResponse: Codeunit "ABS Operation Response";
        BlobName: Text;
        Handled: Boolean;
        Success: Boolean;
        HttpStatus: Integer;
        StorageCode: Text;
    begin
        if FileId = '' then
            exit;
        if not TryGetResponseBlobName(FileId, BlobName) then
            exit;
        OnDeleteBlob(BlobName, Handled, Success, HttpStatus, StorageCode);
        if Handled then begin
            if not Success then
                RaiseFailure(HttpStatus, StorageCode);
            exit;
        end;
        if not TryRemove(BlobName, OperationResponse) then
            CaptureNoResponse(GetLastErrorCode());
        CheckResponse(OperationResponse);
    end;

    [TryFunction]
    local procedure TryDownload(BlobName: Text; var Body: Text; var OperationResponse: Codeunit "ABS Operation Response")
    begin
        OnBeforeStorageCall(BlobName);
        OperationResponse := BlobClient.GetBlobAsText(BlobName, Body);
    end;

    [TryFunction]
    local procedure TryRemove(BlobName: Text; var OperationResponse: Codeunit "ABS Operation Response")
    begin
        OnBeforeStorageCall(BlobName);
        OperationResponse := BlobClient.DeleteBlob(BlobName);
    end;

    /// <summary>Raises the safe failure for a blob call that raised an AL error instead of returning a storage answer (#89).</summary>
    /// <remarks>The caller passes GetLastErrorCode() right after the failed System Application call, before the probe can
    /// replace the last error. Only the fixed failure class derived from the code is kept: never the error text, an address,
    /// a token or a body. When System Application raised an error, no Operation Response exists, so no HTTP status is known.</remarks>
    /// <param name="ErrorCode">The platform error code of the failed call; untrusted, never retained or emitted.</param>
    internal procedure CaptureNoResponse(ErrorCode: Text)
    var
        FailureClass: Integer;
    begin
        FailureClass := ClassifyErrorCode(ErrorCode);
        ClearLastError();
        RaiseFailure(ClassifyNoResponse(), '', FailureClass);
    end;

    /// <summary>Maps a platform error code to a fixed failure class; the code itself is never returned (#89).</summary>
    /// <remarks>Matches only on the code identifier, case-insensitively and in this order: blocked, timeout, authorization,
    /// request or address, then the plain AL Error() code Dialog. Anything else, including an empty code, is unknown.</remarks>
    /// <param name="ErrorCode">The value of GetLastErrorCode().</param>
    /// <returns>1 blocked by the environment, 2 request or address error, 3 timeout, 4 authorization, 5 error raised by application code, 6 unknown.</returns>
    internal procedure ClassifyErrorCode(ErrorCode: Text): Integer
    var
        Code: Text;
    begin
        Code := UpperCase(ErrorCode.Trim());
        if Code = '' then
            exit(6);
        if Code.Contains('BLOCKED') then
            exit(1);
        if Code.Contains('TIMEOUT') or Code.Contains('TIMEDOUT') or Code.Contains('CANCELED') or Code.Contains('CANCELLED') then
            exit(3);
        if Code.Contains('AUTH') or Code.Contains('PERMISSION') or Code.Contains('FORBIDDEN') or Code.Contains('CREDENTIAL') or Code.Contains('SECRET') then
            exit(4);
        if Code.Contains('URI') or Code.Contains('URL') or Code.Contains('REQUEST') or Code.Contains('HTTP') then
            exit(2);
        if Code = 'DIALOG' then
            exit(5);
        exit(6);
    end;

    /// <summary>Classifies a blob call that raised an AL error instead of returning a storage answer (#87).</summary>
    /// <remarks>System Application does not tell a blocked call from a lost one, so this sends ONE unauthenticated HEAD to the
    /// storage account root, built only from the validated Storage Account field: no credential, path, container or blob name.
    /// Never retried; the response body and reason phrase are never read. Error text is never used to classify.</remarks>
    /// <returns>-2 when the environment blocked the call, -1 when storage did not answer, -3 when the cause could not be determined.</returns>
    internal procedure ClassifyNoResponse(): Integer
    var
        Handled: Boolean;
        ProbeRan: Boolean;
        Sent: Boolean;
        Blocked: Boolean;
    begin
        OnProbeStorage(Handled, ProbeRan, Sent, Blocked);
        if not Handled then begin
            if (StorageAccount = '') or (DelChr(StorageAccount, '=', 'abcdefghijklmnopqrstuvwxyz0123456789') <> '') then
                exit(-3);
            ProbeRan := TryProbe(Sent, Blocked);
            ClearLastError();
        end;
        exit(ClassifyProbe(ProbeRan, Sent, Blocked));
    end;

    /// <summary>Maps the probe result to a failure code: blocked by the environment -2, not sent -1, anything else -3.</summary>
    /// <param name="ProbeRan">False when the probe itself raised an AL error.</param>
    /// <param name="Sent">The result of HttpClient.Send.</param>
    /// <param name="Blocked">HttpResponseMessage.IsBlockedByEnvironment.</param>
    /// <returns>-1, -2 or -3.</returns>
    internal procedure ClassifyProbe(ProbeRan: Boolean; Sent: Boolean; Blocked: Boolean): Integer
    begin
        if not ProbeRan then
            exit(-3);
        if Blocked then
            exit(-2);
        if not Sent then
            exit(-1);
        exit(-3);
    end;

    [TryFunction]
    local procedure TryProbe(var Sent: Boolean; var Blocked: Boolean)
    var
        Client: HttpClient;
        Request: HttpRequestMessage;
        Response: HttpResponseMessage;
    begin
        Sent := false;
        Blocked := false;
        Request.Method('HEAD');
        Request.SetRequestUri(StrSubstNo(ProbeUriTok, StorageAccount));
        Client.Timeout(15000);
        Sent := Client.Send(Request, Response);
        Blocked := Response.IsBlockedByEnvironment();
    end;

    local procedure CheckResponse(OperationResponse: Codeunit "ABS Operation Response")
    begin
        if not OperationResponse.IsSuccessful() then
            RaiseFailure(ReadHttpStatus(OperationResponse.GetError()), OperationResponse.GetHeaderValueFromResponseHeaders('x-ms-error-code'));
    end;

    /// <summary>Extracts only the status from System Application's localized GetError response-code section; no provider text is returned.</summary>
    /// <param name="Diagnostic">Private ABS error text, never retained or emitted.</param>
    /// <returns>The numeric HTTP status, or 0 when the public API does not expose one.</returns>
    [NonDebuggable]
    internal procedure ReadHttpStatus(Diagnostic: Text): Integer
    var
        Section: Text;
        Parts: List of [Text];
        Position: Integer;
        Status: Integer;
    begin
        // ABS formats GetError as operation + two backslashes + localized response-code label + status + reason.
        Parts := Diagnostic.Split('\\');
        if Parts.Count() <> 2 then
            exit(0);
        Section := Parts.Get(2);
        for Position := 1 to StrLen(Section) - 3 do
            if (CopyStr(Section, Position, 1) = ' ') and
               (CopyStr(Section, Position + 4, 1) = ' ')
            then
                if Evaluate(Status, CopyStr(Section, Position + 1, 3), 9) then
                    if Status in [100 .. 599] then
                        exit(Status);
        exit(0);
    end;

    local procedure RaiseFailure(HttpStatus: Integer; StorageCode: Text)
    begin
        RaiseFailure(HttpStatus, StorageCode, 0);
    end;

    local procedure RaiseFailure(HttpStatus: Integer; StorageCode: Text; FailureClass: Integer)
    var
        Failure: Codeunit "ODBC Blob Failure ori";
        Reason: Text;
        NextStep: Text;
    begin
        Failure.SetFailure(HttpStatus, StorageCode, FailureClass);
        Failure.GetFailure(Reason, NextStep);
        ClearLastError();
        Error('%1 %2', Reason, NextStep);
    end;

    /// <summary>Test seam: lets a test answer the blob read without storage traffic.</summary>
    [InternalEvent(false)]
    local procedure OnDownloadBlob(BlobName: Text; var Body: Text; var Handled: Boolean; var Success: Boolean; var HttpStatus: Integer; var StorageCode: Text)
    begin
    end;

    /// <summary>Test seam: lets a test answer the blob delete without storage traffic.</summary>
    [InternalEvent(false)]
    local procedure OnDeleteBlob(BlobName: Text; var Handled: Boolean; var Success: Boolean; var HttpStatus: Integer; var StorageCode: Text)
    begin
    end;

    /// <summary>Test seam (#89): runs inside the storage try-functions, so a test can raise an AL error exactly where System Application would.</summary>
    [InternalEvent(false)]
    local procedure OnBeforeStorageCall(BlobName: Text)
    begin
    end;

    /// <summary>Test seam: lets a test answer the classification probe without network traffic.</summary>
    [InternalEvent(false)]
    local procedure OnProbeStorage(var Handled: Boolean; var ProbeRan: Boolean; var Sent: Boolean; var Blocked: Boolean)
    begin
    end;

    var
        BlobClient: Codeunit "ABS Blob Client";
        BlobAuthorization: Interface "Storage Service Authorization";
        StorageAccount: Text;
        ContainerName: Text;
        ResponsePrefixTok: Label 'response-', Locked = true;
        ProbeUriTok: Label 'https://%1.blob.core.windows.net/', Locked = true;
        BlobErr: Label 'The ODBC blob transfer failed. Check the container configuration.', Comment = 'is-IS=ODBC blob-flutningur mistókst. Athugaðu uppsetningu gámsins.';
}
