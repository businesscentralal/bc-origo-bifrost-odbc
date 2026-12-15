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
    begin
        if not TryGetResponseBlobName(FileId, BlobName) then
            Error(BlobErr);
        OnDownloadBlob(BlobName, Body, Handled, Success);
        if Handled then begin
            if not Success then
                Error(BlobErr);
            exit;
        end;
        OperationResponse := BlobClient.GetBlobAsText(BlobName, Body);
        if not OperationResponse.IsSuccessful() then
            Error(BlobErr);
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
    begin
        if FileId = '' then
            exit;
        if not TryGetResponseBlobName(FileId, BlobName) then
            exit;
        OnDeleteBlob(BlobName, Handled, Success);
        if Handled then begin
            if not Success then
                Error(BlobErr);
            exit;
        end;
        OperationResponse := BlobClient.DeleteBlob(BlobName);
        if not OperationResponse.IsSuccessful() then
            Error(BlobErr);
    end;

    /// <summary>Test seam: lets a test answer the blob read without storage traffic.</summary>
    [InternalEvent(false)]
    local procedure OnDownloadBlob(BlobName: Text; var Body: Text; var Handled: Boolean; var Success: Boolean)
    begin
    end;

    /// <summary>Test seam: lets a test answer the blob delete without storage traffic.</summary>
    [InternalEvent(false)]
    local procedure OnDeleteBlob(BlobName: Text; var Handled: Boolean; var Success: Boolean)
    begin
    end;

    var
        BlobClient: Codeunit "ABS Blob Client";
        BlobAuthorization: Interface "Storage Service Authorization";
        StorageAccount: Text;
        ContainerName: Text;
        ResponsePrefixTok: Label 'response-', Locked = true;
        BlobErr: Label 'The ODBC blob transfer failed. Check the container configuration.', Comment = 'is-IS=ODBC blob-flutningur mistókst. Athugaðu uppsetningu gámsins.';
}
