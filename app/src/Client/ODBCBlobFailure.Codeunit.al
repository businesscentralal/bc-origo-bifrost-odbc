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
        Clear(ServiceCode);
    end;

    /// <summary>Records only safe metadata; -1 denotes no answer from storage, -2 a call Business Central did not make, -3 a failure whose cause could not be determined, 0 an unknown failure.</summary>
    /// <param name="HttpStatus">HTTP status, -3 to 0. Other values become 0.</param>
    /// <param name="StorageCode">Untrusted service header; only known Azure error codes are retained.</param>
    [NonDebuggable]
    procedure SetFailure(HttpStatus: Integer; StorageCode: Text)
    begin
        HasFailure := true;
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
    begin
        HttpStatus := Status;
        StorageCode := ServiceCode;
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
        exit(true);
    end;

    var
        HasFailure: Boolean;
        Status: Integer;
        ServiceCode: Text;
        AccessErr: Label 'Access to the ODBC blob service was refused.', Comment = 'is-IS=Aðgangi að ODBC blob-þjónustunni var hafnað.';
        AccessNextLbl: Label 'Check that the blob credential has read and delete permissions and has not expired.', Comment = 'is-IS=Athugaðu að auðkenni blob-þjónustunnar hafi les- og eyðingarheimildir og sé ekki útrunnið.';
        MissingErr: Label 'The ODBC blob container or response file was not found.', Comment = 'is-IS=ODBC blob-gámurinn eða svarskráin fannst ekki.';
        MissingNextLbl: Label 'Check that Business Central and the agent use the same storage account and container and that the response file still exists.', Comment = 'is-IS=Athugaðu að Business Central og miðlarinn noti sama geymslureikning og gám og að svarskráin sé enn til.';
        ConnectionErr: Label 'No connection to the ODBC blob service could be established.', Comment = 'is-IS=Ekki tókst að koma á tengingu við ODBC blob-þjónustuna.';
        ConnectionNextLbl: Label 'Check outbound access, DNS and TLS for the blob service, then retry.', Comment = 'is-IS=Athugaðu útleiðandi aðgang, DNS og TLS fyrir blob-þjónustuna og reyndu aftur.';
        NotSentErr: Label 'The call to the ODBC blob service could not be made from Business Central.', Comment = 'is-IS=Ekki var hægt að kalla á ODBC blob-þjónustuna úr Business Central.';
        NotSentNextLbl: Label 'Check that the ODBC app may make outbound HTTP requests (the extension setting Allow HttpClient Requests) and the outbound rules of the environment.', Comment = 'is-IS=Athugaðu að ODBC-forritið megi senda HTTP-beiðnir út (viðbótarstillingin Allow HttpClient Requests) og reglur umhverfisins um útleiðandi umferð.';
        CauseUnknownErr: Label 'The cause of the ODBC blob failure could not be determined.', Comment = 'is-IS=Ekki tókst að greina orsök villunnar í ODBC blob-flutningi.';
        CauseUnknownNextLbl: Label 'Check both that the ODBC app may make outbound HTTP requests (Allow HttpClient Requests) and that outbound access, DNS and TLS for the blob service work, then retry.', Comment = 'is-IS=Athugaðu bæði að ODBC-forritið megi senda HTTP-beiðnir út (Allow HttpClient Requests) og að útleiðandi aðgangur, DNS og TLS fyrir blob-þjónustuna virki og reyndu svo aftur.';
        OtherErr: Label 'The ODBC blob transfer failed.', Comment = 'is-IS=ODBC blob-flutningur mistókst.';
        OtherNextLbl: Label 'Check the blob container configuration and service availability. If cleanup failed, remove the temporary response through the app after access is restored.', Comment = 'is-IS=Athugaðu uppsetningu blob-gámsins og aðgengi þjónustunnar. Ef hreinsun mistókst skal fjarlægja tímabundna svarið í gegnum forritið þegar aðgangur er kominn aftur.';
        StatusLbl: Label 'HTTP status: %1.', Comment = '%1 = numeric HTTP status; is-IS=HTTP-staða: %1.';
        CodeLbl: Label 'Storage error code: %1.', Comment = '%1 = allowlisted Azure error code; is-IS=Villukóði geymslu: %1.';
}
