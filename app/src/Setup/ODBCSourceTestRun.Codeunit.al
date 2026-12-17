namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;

/// <summary>
/// Validates the setup of one ODBC source and then runs the real connection test, the ODBC.Source.Test message type, through the Foundation Dispatcher.
/// </summary>
codeunit 73741298 "ODBC Source Test Run ori"
{
    Access = Internal;

    /// <summary>
    /// Runs the local setup validation, then dispatches ODBC.Source.Test for the source. Nothing is dispatched when validation fails.
    /// </summary>
    /// <param name="SourceCode">Code of the ODBC source.</param>
    /// <param name="Detail">Result text: driver and DBMS on success, the safe redacted diagnostic from the message type on failure.</param>
    /// <returns>True when the connection test succeeded.</returns>
    procedure Run(SourceCode: Code[20]; var Detail: Text): Boolean
    var
        SetupValidation: Codeunit "ODBC Setup Validation ori";
        Dispatcher: Codeunit "Dispatcher ori";
        Request: BigText;
        Response: BigText;
        Body: JsonObject;
        Reply: JsonObject;
        ResponseType: Text[100];
        BodyText: Text;
        ReplyText: Text;
        UserLanguage: Integer;
    begin
        SetupValidation.ValidateSetup(SourceCode);
        Body.Add('source', SourceCode);
        Body.WriteTo(BodyText);
        Request.AddText(BodyText);
        // The Dispatcher switches to the Foundation language; the card text stays in the language of the user.
        UserLanguage := GlobalLanguage();
        Dispatcher.Execute(Enum::"Message Type ori"::"ODBC.Source.Test", Enum::"Message Version ori"::"1.0", '', SourceTok, 'application/json', Request, Response, ResponseType, true);
        GlobalLanguage(UserLanguage);
        if Response.Length() > 0 then
            Response.GetSubText(ReplyText, 1);
        if not Reply.ReadFrom(ReplyText) then begin
            Detail := FailedLbl;
            exit(false);
        end;
        if Reply.GetText('status') = 'Success' then begin
            Detail := StrSubstNo(PassedLbl, Reply.GetText('driverName'), Reply.GetText('dbmsName'));
            exit(true);
        end;
        Detail := Reply.GetText('error');
        if Reply.GetText('nextStep') <> '' then
            Detail += ' ' + Reply.GetText('nextStep');
        if Detail = '' then
            Detail := FailedLbl;
        exit(false);
    end;

    var
        SourceTok: Label 'ODBC Source Card', Locked = true;
        PassedLbl: Label 'The connection test passed. Driver: %1. Database system: %2.', Comment = '%1 = driver name, %2 = database system name. is-IS=Tengiprófun tókst. Rekill: %1. Gagnagrunnskerfi: %2.';
        FailedLbl: Label 'The connection test failed. Check the relay, the agent and the source setup.', Comment = 'is-IS=Tengiprófun mistókst. Athugaðu relay-tenginguna, miðlarann og uppsetningu uppsprettunnar.';
}
