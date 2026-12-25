namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;

/// <summary>Issue 141: the lost-answer transport around the relay (live run) and around the mock (tests).</summary>
enumextension 98187 "ODBC Lost Answer ori" extends "ODBC Transport ori"
{
    value(98186; "Harness Lost Relay")
    {
        Caption = 'Harness lost answer (relay)', Locked = true;
        Implementation = "ODBC Transport ori" = "ODBC Lost Answer ori";
    }
    value(98187; "Harness Lost Mock")
    {
        Caption = 'Harness lost answer (mock)', Locked = true;
        Implementation = "ODBC Transport ori" = "ODBC Lost Answer ori";
    }
}
