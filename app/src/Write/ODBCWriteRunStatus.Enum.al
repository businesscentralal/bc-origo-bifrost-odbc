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
    /// <summary>Batches are being sent.</summary>
    value(1; Running)
    {
        Caption = 'Running', Comment = 'is-IS=Í keyrslu';
    }
    /// <summary>Every batch is confirmed.</summary>
    value(2; Completed)
    {
        Caption = 'Completed', Comment = 'is-IS=Lokið';
    }
    /// <summary>The outcome of at least one batch is not known.</summary>
    value(3; Unknown)
    {
        Caption = 'Unknown', Comment = 'is-IS=Óþekkt';
    }
    /// <summary>At least one batch failed or is in conflict.</summary>
    value(4; Failed)
    {
        Caption = 'Failed', Comment = 'is-IS=Mistókst';
    }
}
