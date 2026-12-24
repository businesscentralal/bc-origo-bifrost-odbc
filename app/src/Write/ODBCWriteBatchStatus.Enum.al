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
    /// <summary>The rows are in the external table.</summary>
    value(2; Confirmed)
    {
        Caption = 'Confirmed', Comment = 'is-IS=Staðfest';
    }
    /// <summary>No answer, or an answer that proves nothing.</summary>
    value(3; Unknown)
    {
        Caption = 'Unknown', Comment = 'is-IS=Óþekkt';
    }
    /// <summary>It is certain that nothing was written.</summary>
    value(4; "Not Written")
    {
        Caption = 'Not written', Comment = 'is-IS=Ekki skrifað';
    }
    /// <summary>Three attempts without success.</summary>
    value(5; Failed)
    {
        Caption = 'Failed', Comment = 'is-IS=Mistókst';
    }
    /// <summary>Only some of the rows carry the mark of this batch.</summary>
    value(6; Conflict)
    {
        Caption = 'Conflict', Comment = 'is-IS=Árekstur';
    }
}
