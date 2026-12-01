namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;

/// <summary>Stories #18 and #15: lower the staged result cap and the staged input limit to 1024 bytes for the size-cap tests.</summary>
codeunit 98142 "ODBC Staging Cap Stub ori"
{
    EventSubscriberInstance = Manual;
    Access = Internal;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"ODBC Message Handler ori", 'OnGetMaxStagedBytes', '', false, false)]
    local procedure LowerCap(var MaxBytes: BigInteger)
    begin
        MaxBytes := 1024;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"ODBC Message Handler ori", 'OnGetMaxStagedInputBytes', '', false, false)]
    local procedure LowerInputCap(var MaxBytes: BigInteger)
    begin
        MaxBytes := 1024;
    end;
}
