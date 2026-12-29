namespace Origo.Bifrost.ODBC;

/// <summary>The state of one batch of a write run, as described in docs/design/odbc-write-path.md, section 5.</summary>
enum 73741263 "ODBC Write Batch Status ori"
{
    Access = Internal;
    Extensible = false;

    /// <summary>Not sent.</summary>
    value(0; Pending)
    {
        Caption = 'Pending', Comment = 'is-IS=Í bið';
    }
    /// <summary>Recorded before the call leaves Business Central.</summary>
    value(1; Sent)
    {
        Caption = 'Sent', Comment = 'is-IS=Sent';
    }
    /// <summary>The agent answered success.</summary>
    value(2; Confirmed)
    {
        Caption = 'Confirmed', Comment = 'is-IS=Staðfest';
    }
    /// <summary>No answer, an error or an unreadable answer. The run never sends it again.</summary>
    value(3; Unknown)
    {
        Caption = 'Unknown', Comment = 'is-IS=Óþekkt';
    }
}
