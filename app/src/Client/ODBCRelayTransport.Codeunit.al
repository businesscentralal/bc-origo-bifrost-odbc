namespace Origo.Bifrost.ODBC;

using System.Security.Encryption;
using System.Utilities;

/// <summary>Azure Relay transport. SQL travels in a JSON body so dependency URLs never contain SQL or connection data.</summary>
codeunit 73741283 "ODBC Relay Transport ori" implements "ODBC Transport ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>Sends one GET (read) or PUT (Execute) to the relay, optionally staging large bodies in Blob.</summary>
    /// <param name="Source">Validated source.</param>
    /// <param name="Operation">API operation.</param>
    /// <param name="Request">Request payload built by ODBC Client.</param>
    /// <param name="Response">Agent response JSON.</param>
    procedure Send(Source: Record "ODBC Source ori"; Operation: Text; Request: JsonObject; var Response: JsonObject)
    var
        Success: Boolean;
    begin
        CallMetadata.Reset();
        BlobFailure.Reset();
        FailureStage.Reset();
        Clear(RequestFileId);
        Clear(ResponseFileId);
        Clear(ReadOnlyRefused);
        Success := TrySend(Source, Operation, Request, Response);
        Finish(Source, Success);
    end;

    /// <summary>Handles one relay reply body exactly as Send does after the HTTP call: a queryFileId pointer is read from Blob, then the response and request blobs are cleaned up.</summary>
    /// <remarks>Error order: when handling fails, the transport error wins; the cleanup error applies only when the reply was handled. Tests drive this without HTTP.</remarks>
    /// <param name="Source">Validated source.</param>
    /// <param name="ReplyBody">The relay reply body.</param>
    /// <param name="Response">Agent response JSON, with any blob pointer resolved.</param>
    internal procedure ProcessReply(Source: Record "ODBC Source ori"; ReplyBody: Text; var Response: JsonObject)
    var
        Success: Boolean;
    begin
        CallMetadata.Reset();
        BlobFailure.Reset();
        FailureStage.Reset();
        Clear(RequestFileId);
        Clear(ResponseFileId);
        Clear(ReadOnlyRefused);
        Success := TryHandleReply(Source, ReplyBody, Response);
        Finish(Source, Success);
    end;

    /// <summary>Handles one HTTP reply with an error status exactly as Send does. The Local SQL Agent's read-only refusal gets its own fixed error; every other body is dropped.</summary>
    /// <param name="Source">Validated source.</param>
    /// <param name="StatusCode">The numeric HTTP status of the reply.</param>
    /// <param name="ReplyBody">The untrusted reply body. It is only compared and never kept or returned.</param>
    internal procedure ProcessErrorReply(Source: Record "ODBC Source ori"; StatusCode: Integer; ReplyBody: Text)
    begin
        CallMetadata.Reset();
        BlobFailure.Reset();
        FailureStage.Reset();
        Clear(RequestFileId);
        Clear(ResponseFileId);
        NoteErrorReply(StatusCode, ReplyBody);
        Finish(Source, false);
    end;

    local procedure NoteErrorReply(StatusCode: Integer; ReplyBody: Text)
    begin
        NoteRelayHttp(true, StatusCode);
        ReadOnlyRefused := (StatusCode = 400) and (ReplyBody.Trim() = AgentReadOnlyRefusalTok);
    end;

    local procedure Finish(Source: Record "ODBC Source ori"; Success: Boolean)
    var
        CleanupSucceeded: Boolean;
        CleanupAttempted: Boolean;
        PrimaryFailure: Boolean;
        PrimaryStatus: Integer;
        PrimaryClass: Integer;
        BlobName: Text;
        PrimaryCode: Text;
        Reason: Text;
        NextStep: Text;
    begin
        CleanupAttempted := BlobTransport.TryGetResponseBlobName(RequestFileId, BlobName) or
            BlobTransport.TryGetResponseBlobName(ResponseFileId, BlobName);
        PrimaryFailure := BlobFailure.GetDetails(PrimaryStatus, PrimaryCode, PrimaryClass);
        BlobFailure.Reset();
        if Source."Blob Container Code" <> '' then begin
            CleanupSucceeded := BlobTransport.TryDelete(RequestFileId);
            CleanupSucceeded := BlobTransport.TryDelete(ResponseFileId) and CleanupSucceeded;
        end else
            CleanupSucceeded := true;
        CallMetadata.RecordCleanup(CleanupAttempted, CleanupSucceeded);
        if not Success then begin
            // A cleanup failure must never replace the original read/relay failure.
            BlobFailure.Reset();
            if PrimaryFailure then begin
                BlobFailure.SetFailure(PrimaryStatus, PrimaryCode, PrimaryClass);
                BlobFailure.GetFailure(Reason, NextStep);
                Error('%1 %2', Reason, NextStep);
            end;
            if ReadOnlyRefused then
                Error(ReadOnlyRefusedErr);
            Error(TransportErr);
        end;
        if not CleanupSucceeded then begin
            if BlobFailure.GetFailure(Reason, NextStep) then
                Error('%1 %2', Reason, NextStep);
            Error(CleanupErr);
        end;
    end;

    [TryFunction]
    local procedure TryHandleReply(Source: Record "ODBC Source ori"; ReplyBody: Text; var Response: JsonObject)
    begin
        HandleReply(Source, ReplyBody, Response);
    end;

    local procedure HandleReply(Source: Record "ODBC Source ori"; ReplyBody: Text; var Response: JsonObject)
    var
        Body: Text;
    begin
        if not Response.ReadFrom(ReplyBody) then begin
            FailureStage.SetStage('replyUnreadable');
            Error(TransportErr);
        end;
        if Response.Contains('queryFileId') then begin
            CallMetadata.MarkBlobResponse();
            if Source."Blob Container Code" = '' then begin
                FailureStage.SetStage('invalidResponse');
                Error(TransportErr);
            end;
            ResponseFileId := Response.GetText('queryFileId');
            BlobTransport.Download(ResponseFileId, Body);
            Clear(Response);
            if not Response.ReadFrom(Body) then begin
                FailureStage.SetStage('replyUnreadable');
                Error(TransportErr);
            end;
        end;
    end;

    [TryFunction]
    local procedure TrySend(Source: Record "ODBC Source ori"; Operation: Text; Request: JsonObject; var Response: JsonObject)
    var
        Relay: Record "ODBC Relay Connection ori";
        Client: HttpClient;
        Message: HttpRequestMessage;
        Reply: HttpResponseMessage;
        Headers: HttpHeaders;
        Content: HttpContent;
        Body: Text;
        SecretBody: SecretText;
        Endpoint: Text;
        Method: Text;
    begin
        Relay.Get(Source."Relay Connection Code");
        ValidateEndpoint(Relay);
        Endpoint := 'https://' + Relay."Relay Namespace" + '/' + Relay."Hybrid Connection Name";
        if Source."Blob Container Code" <> '' then
            BlobTransport.Initialize(Source);
        BuildRequest(Source, Operation, Request, Body, SecretBody, Method);
        Content.WriteFrom(SecretBody);
        Content.GetHeaders(Headers);
        Headers.Remove('Content-Type');
        Headers.Add('Content-Type', 'application/json');
        Message.Content := Content;
        Message.SetRequestUri(Endpoint);
        Message.Method := Method;
        Message.GetHeaders(Headers);
        Headers.Add('ServiceBusAuthorization', CreateAuthorization(Relay, Endpoint));
        Client.Timeout(Source."Timeout (s)" * 1000);
        if not Client.Send(Message, Reply) then begin
            NoteRelayHttp(false, 0);
            Error(TransportErr);
        end;
        if not Reply.IsSuccessStatusCode() then begin
            if not Reply.Content.ReadAs(Body) then
                Clear(Body);
            NoteErrorReply(Reply.HttpStatusCode(), Body);
            Error(TransportErr);
        end;
        if not Reply.Content.ReadAs(Body) then begin
            FailureStage.SetStage('replyUnreadable');
            Error(TransportErr);
        end;
        HandleReply(Source, Body, Response);
    end;

    /// <summary>Builds the relay body and HTTP method without sending anything. TrySend sends exactly this body.</summary>
    /// <remarks>Local SQL Agent 1.0.53 SealedSqlPayload: every source sends only the v2 envelope. An alias source seals dbAlias;
    /// a caller-connection-string source seals connectionString in its place. No connection data travels outside the seal.</remarks>
    /// <param name="Source">Validated source.</param>
    /// <param name="Operation">API operation.</param>
    /// <param name="Request">Request payload built by ODBC Client.</param>
    /// <param name="Body">The v2 envelope as plain JSON (v, requestId, timestamp, iv, sealed, mac).</param>
    /// <param name="SecretBody">The body that is sent.</param>
    /// <param name="Method">PUT for Execute, GET otherwise.</param>
    [NonDebuggable]
    internal procedure BuildRequest(Source: Record "ODBC Source ori"; Operation: Text; Request: JsonObject; var Body: Text; var SecretBody: SecretText; var Method: Text)
    var
        Payload: JsonObject;
        Sealed: JsonObject;
        Token: JsonToken;
        ConnectionText: Text;
    begin
        Clear(Body);
        Clear(SecretBody);
        if Operation = 'Execute' then
            Method := 'PUT'
        else
            Method := 'GET';
        if Source."Database Alias" <> '' then
            Payload.Add('dbAlias', Source."Database Alias")
        else begin
            ConnectionText := SecretMgt.GetConnectionText(Source.SystemId);
            Payload.Add('connectionString', ConnectionText);
            // Without a provider the agent reads a caller connection string as SqlClient and refuses the ODBC keywords.
            if IsOdbcConnection(ConnectionText) then
                Payload.Add('provider', OdbcProviderTok);
        end;
        if Request.Get('query', Token) then
            Payload.Add('query', Token.AsValue().AsText())
        else
            Payload.Add('query', '');
        Payload.Add('queryFileId', EmptyGuidTok);
        Payload.Add('operation', Operation);
        Payload.Add('readOnly', Operation <> 'Execute');
        Payload.Add('rowCap', Source."Row Cap");
        if Request.Get('rowCap', Token) then
            Payload.Replace('rowCap', Token.AsValue().AsInteger());
        Payload.Add('timeoutSeconds', Source."Timeout (s)");
        if Request.Get('parameters', Token) then
            Payload.Add('parameters', Token.Clone())
        else
            Payload.Add('parameters', EmptyParameters);
        if Request.Get('blobDecoding', Token) then
            Payload.Add('blobDecoding', Token.Clone());
        if Request.Get('objectFilter', Token) then
            Payload.Add('objectFilter', Token.AsValue().AsText());
        if (Source."Database Alias" = '') and (Source."Blob Container Code" <> '') then
            Payload.Add('responseViaBlob', true);
        Envelope.Seal(SecretMgt.GetEnvelopeKey(Source.SystemId), Payload, Sealed);
        Clear(Payload);
        Sealed.WriteTo(Body);
        SecretBody := Body;
    end;

    /// <summary>True when a connection string names an ODBC driver or data source: a Driver, DSN or FileDSN keyword outside quoted or braced values. SqlClient has none of these keywords.</summary>
    [NonDebuggable]
    local procedure IsOdbcConnection(ConnectionText: Text): Boolean
    var
        Keyword: Text;
        ClosingQuote: Char;
        Index: Integer;
    begin
        Index := 1;
        while Index <= StrLen(ConnectionText) do begin
            Clear(Keyword);
            while (Index <= StrLen(ConnectionText)) and not (ConnectionText[Index] in ['=', ';']) do begin
                Keyword += ConnectionText[Index];
                Index += 1;
            end;
            if Index > StrLen(ConnectionText) then
                exit(false);
            if ConnectionText[Index] = '=' then begin
                if UpperCase(Keyword.Trim()) in ['DRIVER', 'DSN', 'FILEDSN'] then
                    exit(true);
                Index += 1;
                while (Index <= StrLen(ConnectionText)) and (ConnectionText[Index] = ' ') do
                    Index += 1;
                if Index <= StrLen(ConnectionText) then
                    if ConnectionText[Index] in ['{', '"', ''''] then begin
                        ClosingQuote := ConnectionText[Index];
                        if ClosingQuote = '{' then
                            ClosingQuote := '}';
                        // A doubled closing character opens the value again at once, so it never ends the value early.
                        repeat
                            Index += 1;
                            while (Index <= StrLen(ConnectionText)) and (ConnectionText[Index] <> ClosingQuote) do
                                Index += 1;
                            Index += 1;
                            if Index > StrLen(ConnectionText) then
                                exit(false);
                        until ConnectionText[Index] <> ClosingQuote;
                    end;
                while (Index <= StrLen(ConnectionText)) and (ConnectionText[Index] <> ';') do
                    Index += 1;
            end;
            Index += 1;
        end;
        exit(false);
    end;

    local procedure ValidateEndpoint(Relay: Record "ODBC Relay Connection ori")
    var
        Uri: Codeunit Uri;
    begin
        Uri.Init('https://' + Relay."Relay Namespace" + '/' + Relay."Hybrid Connection Name");
        if (Uri.GetHost() <> Relay."Relay Namespace") or
           not Relay."Relay Namespace".EndsWith('.servicebus.windows.net') or
           (Uri.GetQuery() <> '') or (Uri.GetFragment() <> '')
        then begin
            FailureStage.SetStage('relaySend');
            Error(TransportErr);
        end;
    end;

    [NonDebuggable]
    local procedure CreateAuthorization(Relay: Record "ODBC Relay Connection ori"; Endpoint: Text): SecretText
    var
        Cryptography: Codeunit "Cryptography Management";
        Uri: Codeunit Uri;
        SigningKey: SecretText;
        Signature: Text;
        Expiry: Text;
        SignatureInput: Text;
        NewLine: Char;
    begin
        SigningKey := SecretMgt.GetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey);
        Expiry := Format(Round((CurrentDateTime() - CreateDateTime(19700101D, 000000T)) / 1000, 1, '<') + 600, 0, 9);
        NewLine := 10;
        SignatureInput := Uri.EscapeDataString(Endpoint) + Format(NewLine) + Expiry;
        Signature := Cryptography.GenerateHashAsBase64String(SignatureInput, SigningKey, 2);
        exit(SecretStrSubstNo('SharedAccessSignature sr=%1&sig=%2&se=%3&skn=%4', Uri.EscapeDataString(Endpoint), Uri.EscapeDataString(Signature), Expiry, Uri.EscapeDataString(Relay."SAS Key Name")));
    end;

    /// <summary>Records the relay HTTP outcome without keeping a body, reason phrase or URL. Tests and the HTTP send share this procedure.</summary>
    /// <param name="Sent">False when HttpClient.Send did not send the request.</param>
    /// <param name="StatusCode">The numeric HTTP status. Used only when Sent is true, and only when it is 100 to 599.</param>
    internal procedure NoteRelayHttp(Sent: Boolean; StatusCode: Integer)
    begin
        if not Sent then
            FailureStage.SetStage('relaySend')
        else
            FailureStage.SetRelayStatus(StatusCode);
    end;

    var
        CallMetadata: Codeunit "ODBC Call Metadata ori";
        BlobFailure: Codeunit "ODBC Blob Failure ori";
        FailureStage: Codeunit "ODBC Failure Stage ori";
        BlobTransport: Codeunit "ODBC Blob Transport ori";
        Envelope: Codeunit "ODBC Envelope ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        RequestFileId: Text;
        ResponseFileId: Text;
        ReadOnlyRefused: Boolean;
        EmptyParameters: JsonArray;
        EmptyGuidTok: Label '00000000-0000-0000-0000-000000000000', Locked = true;
        OdbcProviderTok: Label 'Odbc', Locked = true;
        AgentReadOnlyRefusalTok: Label 'Statement refused: Only read-only queries are supported.', Locked = true;
        ReadOnlyRefusedErr: Label 'The Local SQL Agent refused the statement: a read-only request accepts queries only.', Comment = 'is-IS=Local SQL Agent hafnaði setningunni: beiðni sem er eingöngu til lestrar tekur aðeins við fyrirspurnum.';
        TransportErr: Label 'The ODBC relay request failed. Check the relay, agent and timeout settings.', Comment = 'is-IS=ODBC relay-beiðni mistókst. Athugaðu relay, miðlara og tímamörk.';
        CleanupErr: Label 'The ODBC request completed but temporary blob cleanup failed.', Comment = 'is-IS=ODBC-beiðninni lauk en hreinsun tímabundinna blob-gagna mistókst.';
}
