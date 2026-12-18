namespace Origo.Bifrost.ODBC;

/// <summary>Request-scoped failure stage for a read that did not return a result. Only a fixed token, and for relayStatus a numeric HTTP status, is kept.</summary>
/// <remarks>The message handler resets this at the start of each execution. No agent text, relay body, SQL, URL, file id or secret is retained.</remarks>
codeunit 73741265 "ODBC Failure Stage ori"
{
    Access = Internal;
    SingleInstance = true;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>Clears the previous call's stage and any telemetry held for a deferred emit. A deferral that is already open stays open.</summary>
    procedure Reset()
    begin
        Clear(StoredStage);
        StoredStatus := 0;
        HasHeld := false;
        Clear(Held);
    end;

    /// <summary>Holds the completion event until the message handler knows whether Business Central processing failed.</summary>
    procedure BeginDeferredTelemetry()
    begin
        Reset();
        Deferred := true;
    end;

    /// <summary>Drops a deferral and any held event. The stage itself stays so the reply can still read it.</summary>
    procedure EndDeferredTelemetry()
    begin
        Deferred := false;
        HasHeld := false;
        Clear(Held);
    end;

    /// <summary>True when the message handler asked the client not to emit ODBC-0001 yet.</summary>
    /// <returns>True while a Query.Run or Schema.Get execution is in progress.</returns>
    procedure IsDeferred(): Boolean
    begin
        exit(Deferred);
    end;

    /// <summary>Records one allowlisted stage. Anything else is ignored and the current stage stays unchanged.</summary>
    /// <param name="NewStage">relaySend, replyUnreadable, agentError, agentVersion, invalidResponse or bcProcessing.</param>
    /// <returns>True when the token was accepted.</returns>
    procedure SetStage(NewStage: Text): Boolean
    begin
        if not (NewStage in ['relaySend', 'replyUnreadable', 'agentError', 'agentVersion', 'invalidResponse', 'bcProcessing']) then
            exit(false);
        StoredStage := NewStage;
        StoredStatus := 0;
        exit(true);
    end;

    /// <summary>Records relayStatus and keeps a numeric HTTP status only when it is between 100 and 599.</summary>
    /// <param name="StatusCode">The relay HTTP status. Other numbers are stored as 0 and are not returned.</param>
    procedure SetRelayStatus(StatusCode: Integer)
    begin
        StoredStage := 'relayStatus';
        if (StatusCode >= 100) and (StatusCode <= 599) then
            StoredStatus := StatusCode
        else
            StoredStatus := 0;
    end;

    /// <summary>True when this call recorded an allowlisted stage.</summary>
    /// <returns>True when a stage is present.</returns>
    procedure HasStage(): Boolean
    begin
        exit(StoredStage <> '');
    end;

    /// <summary>The allowlisted token, or empty when this call has none.</summary>
    /// <returns>The failure stage.</returns>
    procedure Stage(): Text
    begin
        exit(StoredStage);
    end;

    /// <summary>The numeric HTTP status for relayStatus, otherwise 0.</summary>
    /// <returns>100 to 599, or 0 when there is nothing safe to return.</returns>
    procedure HttpStatus(): Integer
    begin
        exit(StoredStatus);
    end;

    /// <summary>Keeps a copy of the completion dimensions until the handler emits them.</summary>
    /// <param name="Dimensions">The metadata-only dictionary LogCall built.</param>
    procedure Hold(Dimensions: Dictionary of [Text, Text])
    var
        Name: Text;
    begin
        Clear(Held);
        foreach Name in Dimensions.Keys() do
            Held.Add(Name, Dimensions.Get(Name));
        HasHeld := true;
    end;

    /// <summary>True when the held client event completed successfully, so a later failure is Business Central processing.</summary>
    /// <returns>True when a held outcome is the invariant text true.</returns>
    procedure HeldClientSucceeded(): Boolean
    var
        Outcome: Text;
    begin
        if not HasHeld then
            exit(false);
        if not Held.Get('outcome', Outcome) then
            exit(false);
        exit(Outcome = 'true');
    end;

    /// <summary>Moves the held dimensions to the caller and forgets the hold. The deferral stays until EndDeferredTelemetry.</summary>
    /// <param name="Dimensions">The held dictionary, empty when nothing was held.</param>
    /// <returns>True when an event was waiting.</returns>
    procedure TakeHeld(var Dimensions: Dictionary of [Text, Text]): Boolean
    var
        Name: Text;
    begin
        Clear(Dimensions);
        if not HasHeld then
            exit(false);
        foreach Name in Held.Keys() do
            Dimensions.Add(Name, Held.Get(Name));
        HasHeld := false;
        Clear(Held);
        exit(true);
    end;

    /// <summary>Writes the current stage onto a dimension dictionary. A missing stage changes nothing. A status outside 100 to 599 is omitted.</summary>
    /// <param name="Dimensions">ODBC-0001 dimensions.</param>
    procedure CopyOnto(var Dimensions: Dictionary of [Text, Text])
    var
        StatusText: Text;
    begin
        if StoredStage = '' then
            exit;
        if Dimensions.ContainsKey('failureStage') then
            Dimensions.Set('failureStage', StoredStage)
        else
            Dimensions.Add('failureStage', StoredStage);
        if (StoredStage = 'relayStatus') and (StoredStatus <> 0) then begin
            StatusText := Format(StoredStatus, 0, 9);
            if Dimensions.ContainsKey('failureHttpStatus') then
                Dimensions.Set('failureHttpStatus', StatusText)
            else
                Dimensions.Add('failureHttpStatus', StatusText);
        end else
            if Dimensions.ContainsKey('failureHttpStatus') then
                Dimensions.Remove('failureHttpStatus');
    end;

    var
        Held: Dictionary of [Text, Text];
        StoredStage: Text;
        StoredStatus: Integer;
        HasHeld: Boolean;
        Deferred: Boolean;
}
