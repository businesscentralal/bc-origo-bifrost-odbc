namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;

/// <summary>Registers the ODBC message contracts. Only Write.Run and WriteRun.Resume write to the external database, through a released mapping.</summary>
enumextension 73741286 "ODBC Message Type ori" extends "Message Type ori"
{
    /// <summary>Lists configured ODBC sources without connection details.</summary>
    value(73741287; "ODBC.Source.List")
    {
        Caption = 'ODBC.Source.List', Locked = true;
        Implementation = "Msg Interface ori" = "ODBC Src List Impl ori", "Msg Discovery ori" = "ODBC Src List Impl ori", "Msg Contract ori" = "ODBC Src List Impl ori";
    }
    /// <summary>Tests an ODBC source and returns its driver and database identity.</summary>
    value(73741288; "ODBC.Source.Test")
    {
        Caption = 'ODBC.Source.Test', Locked = true;
        Implementation = "Msg Interface ori" = "ODBC Src Test Impl ori", "Msg Discovery ori" = "ODBC Src Test Impl ori", "Msg Contract ori" = "ODBC Src Test Impl ori";
    }
    /// <summary>Reads tables, views and columns from an ODBC source.</summary>
    value(73741289; "ODBC.Schema.Get")
    {
        Caption = 'ODBC.Schema.Get', Locked = true;
        Implementation = "Msg Interface ori" = "ODBC Schema Get Impl ori", "Msg Discovery ori" = "ODBC Schema Get Impl ori", "Msg Contract ori" = "ODBC Schema Get Impl ori";
    }
    /// <summary>Runs one read-only SELECT with positional parameters and a row limit.</summary>
    value(73741290; "ODBC.Query.Run")
    {
        Caption = 'ODBC.Query.Run', Locked = true;
        Implementation = "Msg Interface ori" = "ODBC Query Run Impl ori", "Msg Discovery ori" = "ODBC Query Run Impl ori", "Msg Contract ori" = "ODBC Query Run Impl ori";
    }
    /// <summary>Lists released write mappings without SQL or connection details.</summary>
    value(73741291; "ODBC.WriteMapping.List")
    {
        Caption = 'ODBC.WriteMapping.List', Locked = true;
        Implementation = "Msg Interface ori" = "ODBC Map List Impl ori", "Msg Discovery ori" = "ODBC Map List Impl ori", "Msg Contract ori" = "ODBC Map List Impl ori";
    }
    /// <summary>Counts what a released write mapping would send. It sends nothing.</summary>
    value(73741292; "ODBC.Write.Preview")
    {
        Caption = 'ODBC.Write.Preview', Locked = true;
        Implementation = "Msg Interface ori" = "ODBC Write Prev Impl ori", "Msg Discovery ori" = "ODBC Write Prev Impl ori", "Msg Contract ori" = "ODBC Write Prev Impl ori";
    }
    /// <summary>Sends the rows of a preview.</summary>
    value(73741293; "ODBC.Write.Run")
    {
        Caption = 'ODBC.Write.Run', Locked = true;
        Implementation = "Msg Interface ori" = "ODBC Write Run Impl ori", "Msg Discovery ori" = "ODBC Write Run Impl ori", "Msg Contract ori" = "ODBC Write Run Impl ori";
    }
    /// <summary>Returns the status of a write run.</summary>
    value(73741294; "ODBC.WriteRun.Get")
    {
        Caption = 'ODBC.WriteRun.Get', Locked = true;
        Implementation = "Msg Interface ori" = "ODBC Write Get Impl ori", "Msg Discovery ori" = "ODBC Write Get Impl ori", "Msg Contract ori" = "ODBC Write Get Impl ori";
    }
    /// <summary>Settles a write run and sends the missing rows.</summary>
    value(73741295; "ODBC.WriteRun.Resume")
    {
        Caption = 'ODBC.WriteRun.Resume', Locked = true;
        Implementation = "Msg Interface ori" = "ODBC Write Resume Impl ori", "Msg Discovery ori" = "ODBC Write Resume Impl ori", "Msg Contract ori" = "ODBC Write Resume Impl ori";
    }
}
