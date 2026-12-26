namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;

/// <summary>
/// Reports the setup state of Bifrost ODBC to Foundation's Help.Apps.Get message type.
/// Reads this app's own setup tables only; it writes nothing and calls nothing external.
/// </summary>
codeunit 73741297 "ODBC App Status ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        RelayStepTok: Label 'RELAY', Locked = true;
        SourceStepTok: Label 'SOURCE', Locked = true;
        RelayStepLbl: Label 'Create a relay connection', Comment = 'is-IS=Stofna relay-tengingu';
        SourceStepLbl: Label 'Create an ODBC source', Comment = 'is-IS=Stofna ODBC-uppsprettu';
        NextRelayLbl: Label 'Open ODBC Relay Connections and create a relay connection with its namespace, hybrid connection name, SAS key name and SAS key.', Comment = 'is-IS=Opnaðu ODBC-relay-tengingar og stofnaðu relay-tengingu með nafnrými, nafni hybrid-tengingar, SAS-lyklaheiti og SAS-lykli.';
        NextSourceLbl: Label 'Open ODBC Sources and create a source that uses the relay connection, with its connection details and secrets.', Comment = 'is-IS=Opnaðu ODBC-uppsprettur og stofnaðu uppsprettu sem notar relay-tenginguna, með tengiupplýsingum og leyndarmálum.';
        NextReadyLbl: Label 'Call ODBC.Source.List to see the ODBC sources you can read.', Comment = 'is-IS=Kallaðu á ODBC.Source.List til að sjá ODBC-uppsprettur sem þú getur lesið.';
        ReadOnlyNoteLbl: Label 'ODBC access is read only: agents can read data but never change it.', Comment = 'is-IS=ODBC-aðgangur er skrifvarinn: umboðsmenn geta lesið gögn en aldrei breytt þeim.';
        WriteNoteLbl: Label 'Agents read ODBC data, and write only through a released write mapping.', Comment = 'is-IS=Umboðsmenn lesa ODBC-gögn og skrifa aðeins í gegnum útgefna skrifvörpun.';
        SourceCountNoteLbl: Label '%1 ODBC source(s) are ready to read.', Comment = '%1 = number of ready sources; is-IS=%1 ODBC-uppspretta/-uppsprettur eru tilbúnar til lestrar.';

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Help Apps Events ori", OnGetAppStatus, '', false, false)]
    local procedure OnGetAppStatus(AppId: Guid; Detail: Boolean; var AppStatus: Codeunit "Help App Status ori")
    var
        AppInfo: ModuleInfo;
        RelayDone: Boolean;
        ReadySources: Integer;
    begin
        NavApp.GetCurrentModuleInfo(AppInfo);
        if AppId <> AppInfo.Id() then
            exit;

        RelayDone := HasCompleteRelay();
        ReadySources := CountReadySources();

        AppStatus.AddStep(RelayStepTok, RelayStepLbl, RelayDone);
        AppStatus.SetStepAction(RelayStepTok, '', Page::"ODBC Relay Connections ori", '');
        AppStatus.AddStep(SourceStepTok, SourceStepLbl, ReadySources > 0);
        AppStatus.SetStepAction(SourceStepTok, '', Page::"ODBC Sources ori", '');

        AppStatus.SetReady(ReadySources > 0);
        if ReadySources > 0 then
            AppStatus.SetNextStep(NextReadyLbl, Format(Enum::"Message Type ori"::"ODBC.Source.List"), 0)
        else
            if not RelayDone then
                AppStatus.SetNextStep(NextRelayLbl, '', Page::"ODBC Relay Connections ori")
            else
                AppStatus.SetNextStep(NextSourceLbl, '', Page::"ODBC Sources ori");

        if HasWriteEnabledSource() then
            AppStatus.AddNote(WriteNoteLbl)
        else
            AppStatus.AddNote(ReadOnlyNoteLbl);
        if Detail and (ReadySources > 0) then
            AppStatus.AddNote(StrSubstNo(SourceCountNoteLbl, ReadySources));
    end;

    local procedure HasWriteEnabledSource(): Boolean
    var
        Source: Record "ODBC Source ori";
    begin
        if not Source.ReadPermission() then
            exit(false);
        Source.SetRange(Purpose, Source.Purpose::Write);
        Source.SetRange("Writes Enabled", true);
        exit(not Source.IsEmpty());
    end;

    local procedure HasCompleteRelay(): Boolean
    var
        RelayConnection: Record "ODBC Relay Connection ori";
    begin
        RelayConnection.SetLoadFields(Code, "Relay Namespace", "Hybrid Connection Name", "SAS Key Name");
        if RelayConnection.FindSet() then
            repeat
                if IsRelayComplete(RelayConnection) then
                    exit(true);
            until RelayConnection.Next() = 0;
        exit(false);
    end;

    local procedure CountReadySources() Ready: Integer
    var
        ODBCSource: Record "ODBC Source ori";
    begin
        ODBCSource.SetRange(Blocked, false);
        ODBCSource.SetRange(Purpose, ODBCSource.Purpose::Read);
        ODBCSource.SetLoadFields(Code, "Relay Connection Code");
        if ODBCSource.FindSet() then
            repeat
                if IsSourceReady(ODBCSource.Code) then
                    Ready += 1;
            until ODBCSource.Next() = 0;
    end;

    local procedure IsRelayComplete(RelayConnection: Record "ODBC Relay Connection ori"): Boolean
    var
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
    begin
        exit((RelayConnection."Relay Namespace" <> '') and (RelayConnection."Hybrid Connection Name" <> '') and (RelayConnection."SAS Key Name" <> '') and
            SecretMgt.HasSecret(RelayConnection.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey));
    end;

    [TryFunction]
    local procedure TryValidate(SourceCode: Code[20])
    var
        SetupValidation: Codeunit "ODBC Setup Validation ori";
    begin
        SetupValidation.ValidateSetup(SourceCode);
    end;

    local procedure IsSourceReady(SourceCode: Code[20]): Boolean
    begin
        if TryValidate(SourceCode) then
            exit(true);
        // An incomplete source is an expected answer, not a failed one (Foundation counts a left-over last error as a failure).
        ClearLastError();
        exit(false);
    end;
}
