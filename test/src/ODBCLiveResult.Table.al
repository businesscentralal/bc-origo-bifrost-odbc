namespace Origo.Bifrost.ODBC.Test;

/// <summary>Issue 141: one result per case of the live test. Cleanup keeps the results.</summary>
table 98189 "ODBC Live Result ori"
{
    Caption = 'ODBC Live Result', Locked = true;
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Case No."; Integer)
        {
            Caption = 'Case', Locked = true;
            ToolTip = 'Specifies the case: 1 to 5, 6 is check a and 7 is check b.', Locked = true;
        }
        field(2; Description; Text[100])
        {
            Caption = 'Description', Locked = true;
            ToolTip = 'Specifies what the case shows.', Locked = true;
        }
        field(3; Outcome; Option)
        {
            Caption = 'Outcome', Locked = true;
            OptionMembers = "Not run",Waiting,Pass,Fail;
            ToolTip = 'Specifies pass or fail.', Locked = true;
        }
        field(4; "Tested At"; DateTime)
        {
            Caption = 'Date', Locked = true;
            ToolTip = 'Specifies when the case was tested.', Locked = true;
        }
        field(5; Mode; Text[10])
        {
            Caption = 'Mock or live', Locked = true;
            ToolTip = 'Specifies whether the mock or the relay answered.', Locked = true;
        }
        field(6; "ODBC Commit"; Text[50])
        {
            Caption = 'ODBC commit', Locked = true;
            ToolTip = 'Specifies the commit that was typed in.', Locked = true;
        }
        field(7; "Agent Version"; Text[50])
        {
            Caption = 'Agent version', Locked = true;
            ToolTip = 'Specifies the agent version that was typed in.', Locked = true;
        }
        field(8; "App Version"; Text[50])
        {
            Caption = 'ODBC app version', Locked = true;
            ToolTip = 'Specifies the installed version of Bifrost ODBC.', Locked = true;
        }
        field(9; "Alias Name"; Text[100])
        {
            Caption = 'Alias', Locked = true;
            ToolTip = 'Specifies the alias that was written through.', Locked = true;
        }
        field(10; "Run ID"; Guid)
        {
            Caption = 'Run ID', Locked = true;
            ToolTip = 'Specifies the write run.', Locked = true;
        }
        field(11; "Batch States"; Text[250])
        {
            Caption = 'Batch states', Locked = true;
            ToolTip = 'Specifies the states that the batches went through.', Locked = true;
        }
        field(12; "Rows Selected"; Integer)
        {
            Caption = 'Rows selected', Locked = true;
            ToolTip = 'Specifies the number of records selected in Business Central.', Locked = true;
        }
        field(13; "External Total Before"; Text[30])
        {
            Caption = 'External total before', Locked = true;
            ToolTip = 'Specifies the rows in the external table before the case.', Locked = true;
        }
        field(14; "External Total After"; Text[30])
        {
            Caption = 'External total after', Locked = true;
            ToolTip = 'Specifies the rows in the external table after the case.', Locked = true;
        }
        field(15; "External Run Before"; Text[30])
        {
            Caption = 'Run and batch rows before', Locked = true;
            ToolTip = 'Specifies the rows with the run ID and batch number before the send.', Locked = true;
        }
        field(16; "External Run After"; Text[30])
        {
            Caption = 'Run and batch rows after', Locked = true;
            ToolTip = 'Specifies the rows with the run ID and batch number after the case.', Locked = true;
        }
        field(17; Comparison; Text[250])
        {
            Caption = 'Keys and values', Locked = true;
            ToolTip = 'Specifies the comparison of keys and values.', Locked = true;
        }
        field(18; Note; Text[1024])
        {
            Caption = 'Note', Locked = true;
            ToolTip = 'Specifies what happened.', Locked = true;
        }
        field(19; Duration; Text[30])
        {
            Caption = 'Duration', Locked = true;
            ToolTip = 'Specifies how long the run took.', Locked = true;
        }
    }

    keys
    {
        key(PK; "Case No.")
        {
            Clustered = true;
        }
    }
}
