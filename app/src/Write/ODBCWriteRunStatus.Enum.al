namespace Origo.Bifrost.ODBC;

/// <summary>The status of a write run.</summary>
enum 73741262 "ODBC Write Run Status ori"
{
    Access = Internal;
    Extensible = false;

    /// <summary>Previewed; nothing has been sent.</summary>
    value(0; Previewed)
    {
        Caption = 'Previewed', Comment = 'is-IS=Forskoðuð';
    }
    /// <summary>At least one batch has not been sent, or its answer is not stored yet.</summary>
    value(1; Running)
    {
        Caption = 'Running', Comment = 'is-IS=Í keyrslu';
    }
    /// <summary>Every batch is confirmed.</summary>
    value(2; Completed)
    {
        Caption = 'Completed', Comment = 'is-IS=Lokið';
    }
    /// <summary>Nothing is left to send, and the outcome of at least one batch is not known.</summary>
    value(3; Unknown)
    {
        Caption = 'Unknown', Comment = 'is-IS=Óþekkt';
    }
}
