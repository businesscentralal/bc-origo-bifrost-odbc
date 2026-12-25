namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;

/// <summary>
/// Issue 141, design case 1: sends an Execute through the real transport, waits for the answer, throws it away and raises
/// the normal relay error. Query, TestConnection and GetSchema go through unchanged. It serves only harness sources.
/// </summary>
codeunit 98186 "ODBC Lost Answer ori" implements "ODBC Transport ori"
{
    Access = Internal;
    SingleInstance = true;

    var
        Dropped: Boolean;
        NotHarnessSourceErr: Label 'The lost-answer transport serves only sources of the live test harness, not %1.', Comment = '%1 = source code', Locked = true;
        HarnessPrefixTok: Label 'XW8', Locked = true;

    /// <summary>Sends one request and drops the answer of an Execute.</summary>
    /// <param name="Source">Validated source of the harness.</param>
    /// <param name="Operation">Requested operation.</param>
    /// <param name="Request">Request payload.</param>
    /// <param name="Response">Agent response; never set for Execute.</param>
    procedure Send(Source: Record "ODBC Source ori"; Operation: Text; Request: JsonObject; var Response: JsonObject)
    var
        Relay: Codeunit "ODBC Relay Transport ori";
        Mock: Codeunit "ODBC Mock Transport ori";
        Answer: JsonObject;
    begin
        if CopyStr(Source.Code, 1, StrLen(HarnessPrefixTok)) <> HarnessPrefixTok then
            Error(NotHarnessSourceErr, Source.Code);
        if Operation = 'Execute' then
            Dropped := false;
        // There is no fallback from the mock to the relay.
        case Source.Transport of
            Source.Transport::"Harness Lost Relay":
                Relay.Send(Source, Operation, Request, Answer);
            Source.Transport::"Harness Lost Mock":
                Mock.Send(Source, Operation, Request, Answer);
            else
                Error(NotHarnessSourceErr, Source.Code);
        end;
        if Operation <> 'Execute' then begin
            Response := Answer;
            exit;
        end;
        // Reached only after a real answer. An error of the inner transport is passed on as it is.
        Dropped := true;
        Relay.ProcessErrorReply(Source, 504, '');
    end;

    /// <summary>Whether the last Execute got an answer that was thrown away.</summary>
    /// <returns>False when the inner transport failed by itself.</returns>
    procedure WasDropped(): Boolean
    begin
        exit(Dropped);
    end;
}
