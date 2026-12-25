namespace Origo.Bifrost.ODBC.Test;

/// <summary>Issue 141: the inputs and the state of the live test harness, so a run can continue in a later session.</summary>
table 98188 "ODBC Live Setup ori"
{
    Caption = 'ODBC Live Setup', Locked = true;
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary key', Locked = true;
        }
        field(2; "Live Run"; Boolean)
        {
            Caption = 'Live run', Locked = true;
            ToolTip = 'Specifies whether the sources use the relay. When off, the mock transport answers.', Locked = true;
        }
        field(3; "Relay Connection Code"; Code[20])
        {
            Caption = 'Relay connection code', Locked = true;
            ToolTip = 'Specifies the standing relay connection of a live run. The harness does not change it.', Locked = true;
        }
        field(4; "Write Alias"; Text[100])
        {
            Caption = 'Write alias', Locked = true;
            ToolTip = 'Specifies the first write alias (w8-write).', Locked = true;
        }
        field(5; "ODBC Alias"; Text[100])
        {
            Caption = 'Second write alias', Locked = true;
            ToolTip = 'Specifies the second write alias (w8-write-odbc).', Locked = true;
        }
        field(6; "Read Alias"; Text[100])
        {
            Caption = 'Read alias', Locked = true;
            ToolTip = 'Specifies the alias of the read-only login (w8-read) that counts the external rows.', Locked = true;
        }
        field(7; "Schema Name"; Text[128])
        {
            Caption = 'Schema', Locked = true;
            ToolTip = 'Specifies the external schema.', Locked = true;
        }
        field(8; "Table A"; Text[128])
        {
            Caption = 'Table A', Locked = true;
            ToolTip = 'Specifies the external table of cases 1 to 3 and check a.', Locked = true;
        }
        field(9; "Table A2"; Text[128])
        {
            Caption = 'Table A2', Locked = true;
            ToolTip = 'Specifies the external table of check b.', Locked = true;
        }
        field(10; "Table B"; Text[128])
        {
            Caption = 'Table B', Locked = true;
            ToolTip = 'Specifies the external table that the write login may not write to (case 4).', Locked = true;
        }
        field(11; "Old Source 1"; Code[20])
        {
            Caption = 'Old source with Read only set', Locked = true;
            ToolTip = 'Specifies the source that was made on version 28.0.0 with Read only set (case 5).', Locked = true;
        }
        field(12; "Old Source 2"; Code[20])
        {
            Caption = 'Old source with Read only cleared', Locked = true;
            ToolTip = 'Specifies the source that was made on version 28.0.0 with Read only cleared (case 5).', Locked = true;
        }
        field(13; "ODBC Commit"; Text[50])
        {
            Caption = 'ODBC commit', Locked = true;
            ToolTip = 'Specifies the commit of the installed Bifrost ODBC app.', Locked = true;
        }
        field(14; "Agent Version"; Text[50])
        {
            Caption = 'Agent version', Locked = true;
            ToolTip = 'Specifies the version of Local SQL Agent.', Locked = true;
        }
        field(15; Prepared; Boolean)
        {
            Caption = 'Prepared', Locked = true;
            Editable = false;
            ToolTip = 'Specifies that test data exists.', Locked = true;
        }
        field(16; Released; Boolean)
        {
            Caption = 'Started', Locked = true;
            Editable = false;
            ToolTip = 'Specifies that the checks passed and the mappings are released.', Locked = true;
        }
    }

    keys
    {
        key(PK; "Primary Key")
        {
            Clustered = true;
        }
    }
}
