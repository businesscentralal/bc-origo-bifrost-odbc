namespace Origo.Bifrost.ODBC;

/// <summary>Request-scoped, safe Blob failure details. Only a status and an allowlisted service code survive transport cleanup.</summary>
/// <remarks>Each client call and message execution resets this session-local state. No provider text, address or credential is retained.</remarks>
codeunit 73741261 "ODBC Blob Failure ori"
{
    Access = Internal;
    SingleInstance = true;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>Clears the previous call's failure before any validation or transport work.</summary>
    procedure Reset()
    begin
        HasFailure := false;
        Status := 0;
        FailureClass := 0;
        Clear(ServiceCode);
    end;

    /// <summary>Records only safe metadata; -1 denotes no answer from storage, -2 a call Business Central did not make, -3 a failure whose cause could not be determined, 0 an unknown failure.</summary>
    /// <param name="HttpStatus">HTTP status, -3 to 0. Other values become 0.</param>
    /// <param name="StorageCode">Untrusted service header; only known Azure error codes are retained.</param>
    [NonDebuggable]
    procedure SetFailure(HttpStatus: Integer; StorageCode: Text)
    begin
        SetFailure(HttpStatus, StorageCode, 0);
    end;

    /// <summary>Records safe metadata plus the fixed failure class of a blob call that raised an AL error (#89).</summary>
    /// <param name="HttpStatus">HTTP status, -3 to 0. Other values become 0.</param>
    /// <param name="StorageCode">Untrusted service header; only known Azure error codes are retained.</param>
    /// <param name="NewFailureClass">0 none, 1 blocked by the environment, 2 request or address error, 3 timeout, 4 authorization, 5 error raised by application code, 6 unknown. Other values become 0.</param>
    [NonDebuggable]
    procedure SetFailure(HttpStatus: Integer; StorageCode: Text; NewFailureClass: Integer)
    begin
        HasFailure := true;
        FailureClass := NewFailureClass;
        if (FailureClass < 0) or (FailureClass > 6) then
            FailureClass := 0;
        Status := HttpStatus;
        if (Status < -3) or ((Status > 0) and (Status < 100)) or (Status > 599) then
            Status := 0;
        Clear(ServiceCode);
        case StorageCode of
            'AuthenticationFailed', 'AuthorizationFailure', 'AuthorizationPermissionMismatch',
            'AuthorizationResourceTypeMismatch', 'AuthorizationServiceMismatch', 'AuthorizationProtocolMismatch',
            'AuthorizationSourceIPMismatch', 'AccountIsDisabled', 'InvalidAuthenticationInfo',
            'BlobNotFound', 'ContainerNotFound', 'ResourceNotFound', 'InvalidUri',
            'InvalidQueryParameterValue', 'ServerBusy', 'OperationTimedOut', 'InternalError':
                ServiceCode := StorageCode;
        end;
    end;

    /// <summary>Snapshots sanitized metadata before best-effort deletion can change the current failure.</summary>
    /// <param name="HttpStatus">Safe status.</param>
    /// <param name="StorageCode">Allowlisted code or empty.</param>
    /// <returns>True when the current call has a storage failure.</returns>
    procedure GetDetails(var HttpStatus: Integer; var StorageCode: Text): Boolean
    var
        CurrentClass: Integer;
    begin
        exit(GetDetails(HttpStatus, StorageCode, CurrentClass));
    end;

    /// <summary>Snapshots sanitized metadata, including the failure class, before best-effort deletion can change the current failure.</summary>
    /// <param name="HttpStatus">Safe status.</param>
    /// <param name="StorageCode">Allowlisted code or empty.</param>
    /// <param name="CurrentClass">Fixed failure class, 0 when none was captured.</param>
    /// <returns>True when the current call has a storage failure.</returns>
    procedure GetDetails(var HttpStatus: Integer; var StorageCode: Text; var CurrentClass: Integer): Boolean
    begin
        HttpStatus := Status;
        StorageCode := ServiceCode;
        CurrentClass := FailureClass;
        exit(HasFailure);
    end;

    /// <summary>Builds a localized reason and next step entirely from trusted labels and safe metadata.</summary>
    /// <param name="Reason">User-facing reason, optionally including HTTP status and service code.</param>
    /// <param name="NextStep">Action for the administrator.</param>
    /// <returns>True when the current call has a storage failure.</returns>
    procedure GetFailure(var Reason: Text; var NextStep: Text): Boolean
    begin
        Clear(Reason);
        Clear(NextStep);
        if not HasFailure then
            exit(false);
        case Status of
            401, 403:
                begin
                    Reason := AccessErr;
                    NextStep := AccessNextLbl;
                end;
            404:
                begin
                    Reason := MissingErr;
                    NextStep := MissingNextLbl;
                end;
            -1:
                begin
                    Reason := ConnectionErr;
                    NextStep := ConnectionNextLbl;
                end;
            -2:
                begin
                    Reason := NotSentErr;
                    NextStep := NotSentNextLbl;
                end;
            -3:
                begin
                    Reason := CauseUnknownErr;
                    NextStep := CauseUnknownNextLbl;
                end;
            else begin
                Reason := OtherErr;
                NextStep := OtherNextLbl;
            end;
        end;
        if Status > 0 then
            Reason += ' ' + StrSubstNo(StatusLbl, Status);
        if ServiceCode <> '' then
            Reason += ' ' + StrSubstNo(CodeLbl, ServiceCode);
        if FailureClass <> 0 then
            Reason += ' ' + StrSubstNo(ClassLbl, ClassName());
        exit(true);
    end;

    local procedure ClassName(): Text
    begin
        case FailureClass of
            1:
                exit(ClassBlockedLbl);
            2:
                exit(ClassRequestLbl);
            3:
                exit(ClassTimeoutLbl);
            4:
                exit(ClassAuthorizationLbl);
            5:
                exit(ClassAppErrorLbl);
        end;
        exit(ClassUnknownLbl);
    end;

    var
        HasFailure: Boolean;
        Status: Integer;
        FailureClass: Integer;
        ServiceCode: Text;
        AccessErr: Label 'Access to the ODBC blob service was refused.', Comment = 'is-IS=Aðgangi að ODBC blob-þjónustunni var hafnað.';
        AccessNextLbl: Label 'Check that the blob credential has read and delete permissions and has not expired.', Comment = 'is-IS=Athugaðu að auðkenni blob-þjónustunnar hafi les- og eyðingarheimildir og sé ekki útrunnið.';
        MissingErr: Label 'The ODBC blob container or response file was not found.', Comment = 'is-IS=ODBC blob-gámurinn eða svarskráin fannst ekki.';
        MissingNextLbl: Label 'Check that Business Central and the agent use the same storage account and container and that the response file still exists.', Comment = 'is-IS=Athugaðu að Business Central og miðlarinn noti sama geymslureikning og gám og að svarskráin sé enn til.';
        ConnectionErr: Label 'No connection to the ODBC blob service could be established.', Comment = 'is-IS=Ekki tókst að koma á tengingu við ODBC blob-þjónustuna.';
        ConnectionNextLbl: Label 'Check outbound access, DNS and TLS for the blob service, then retry.', Comment = 'is-IS=Athugaðu útleiðandi aðgang, DNS og TLS fyrir blob-þjónustuna og reyndu aftur.';
        NotSentErr: Label 'The call to the ODBC blob service could not be made from Business Central.', Comment = 'is-IS=Ekki var hægt að kalla á ODBC blob-þjónustuna úr Business Central.';
        NotSentNextLbl: Label 'Turn on Allow HttpClient Requests for the ODBC app (Extension Management > the ODBC app > Configure), then for System Application, which reads the blob, then check the outbound rules of the environment.', Comment = 'is-IS=Kveiktu á Leyfa HttpClient-beiðnir fyrir ODBC-forritið (Viðbótastjórnun > ODBC-forritið > Setja upp), síðan fyrir System Application sem les blob-ið, og athugaðu svo reglur umhverfisins um útleiðandi umferð.';
        CauseUnknownErr: Label 'The cause of the ODBC blob failure could not be determined.', Comment = 'is-IS=Ekki tókst að greina orsök villunnar í ODBC blob-flutningi.';
        CauseUnknownNextLbl: Label 'Open Extension Management, choose System Application, then Configure, and turn on Allow HttpClient Requests; then turn it on for the ODBC app. After that check outbound access, DNS and TLS for the blob service, then retry.', Comment = 'is-IS=Opnaðu Viðbótastjórnun, veldu System Application, síðan Setja upp og kveiktu á Leyfa HttpClient-beiðnir; kveiktu svo á því fyrir ODBC-forritið. Athugaðu síðan útleiðandi aðgang, DNS og TLS fyrir blob-þjónustuna og reyndu aftur.';
        OtherErr: Label 'The ODBC blob transfer failed.', Comment = 'is-IS=ODBC blob-flutningur mistókst.';
        OtherNextLbl: Label 'Check the blob container configuration and service availability. If cleanup failed, remove the temporary response through the app after access is restored.', Comment = 'is-IS=Athugaðu uppsetningu blob-gámsins og aðgengi þjónustunnar. Ef hreinsun mistókst skal fjarlægja tímabundna svarið í gegnum forritið þegar aðgangur er kominn aftur.';
        StatusLbl: Label 'HTTP status: %1.', Comment = '%1 = numeric HTTP status; is-IS=HTTP-staða: %1.';
        CodeLbl: Label 'Storage error code: %1.', Comment = '%1 = allowlisted Azure error code; is-IS=Villukóði geymslu: %1.';
        ClassLbl: Label 'Failure class: %1.', Comment = '%1 = fixed failure class name; is-IS=Flokkur villu: %1.';
        ClassBlockedLbl: Label 'blocked by the environment', Comment = 'is-IS=lokað af umhverfinu';
        ClassRequestLbl: Label 'request or address error', Comment = 'is-IS=villa í beiðni eða slóð';
        ClassTimeoutLbl: Label 'timeout', Comment = 'is-IS=tímamörk runnu út';
        ClassAuthorizationLbl: Label 'authorization', Comment = 'is-IS=heimild';
        ClassAppErrorLbl: Label 'error raised by application code', Comment = 'is-IS=villa frá forritskóða';
        ClassUnknownLbl: Label 'unknown', Comment = 'is-IS=óþekkt';
}
