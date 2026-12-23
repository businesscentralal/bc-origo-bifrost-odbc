namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;

/// <summary>Stands in for the client type, so the Web Client rule can be tested from a test session.</summary>
codeunit 98175 "ODBC Client Type Stub ori"
{
    EventSubscriberInstance = Manual;
    Access = Internal;

    var
        Simulated: ClientType;

    /// <summary>Sets the client type the write guard sees while this instance is bound.</summary>
    /// <param name="NewClientType">The client type to simulate.</param>
    procedure SetClientType(NewClientType: ClientType)
    begin
        Simulated := NewClientType;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"ODBC Write Guard ori", OnGetClientType, '', false, false)]
    local procedure Simulate(var CurrentType: ClientType)
    begin
        CurrentType := Simulated;
    end;
}
