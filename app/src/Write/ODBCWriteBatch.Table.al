namespace Origo.Bifrost.ODBC;

/// <summary>One batch of a write run and what is known about its outcome.</summary>
table 73741264 "ODBC Write Batch ori"
{
    Access = Internal;
    Caption = 'ODBC Write Batch', Comment = 'is-IS=ODBC-skrifbunki';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Run ID"; Guid)
        {
            Caption = 'Run ID', Comment = 'is-IS=Kenni keyrslu';
            TableRelation = "ODBC Write Run ori";
        }
        field(2; "Batch No."; Integer)
        {
            Caption = 'Batch no.', Comment = 'is-IS=Bunki nr.';
            ToolTip = 'Specifies the number of the batch. It stays the same when the batch is sent again.', Comment = 'is-IS=Tilgreinir númer bunkans. Það breytist ekki þegar bunkinn er sendur aftur.';
        }
        field(3; Status; Enum "ODBC Write Batch Status ori")
        {
            Caption = 'Status', Comment = 'is-IS=Staða';
            ToolTip = 'Specifies what is known about the batch. Unknown means that the answer was lost and the external table has not settled it yet.', Comment = 'is-IS=Tilgreinir hvað er vitað um bunkann. Óþekkt þýðir að svarið tapaðist og ytri taflan hefur ekki enn skorið úr um það.';
        }
        field(4; "Row Count"; Integer)
        {
            Caption = 'Rows', Comment = 'is-IS=Línur';
            ToolTip = 'Specifies the number of records in the batch.', Comment = 'is-IS=Tilgreinir fjölda færslna í bunkanum.';
        }
        field(5; Attempts; Integer)
        {
            Caption = 'Attempts', Comment = 'is-IS=Tilraunir';
            ToolTip = 'Specifies how many times the batch has been sent. It is sent at most three times.', Comment = 'is-IS=Tilgreinir hve oft bunkinn hefur verið sendur. Hann er sendur í mesta lagi þrisvar.';
        }
        field(6; "Sent At"; DateTime)
        {
            Caption = 'Sent at', Comment = 'is-IS=Sent þann';
            ToolTip = 'Specifies when the batch was last sent.', Comment = 'is-IS=Tilgreinir hvenær bunkinn var síðast sendur.';
        }
        field(7; "Settled At"; DateTime)
        {
            Caption = 'Settled at', Comment = 'is-IS=Útkljáð þann';
            ToolTip = 'Specifies when the outcome became known.', Comment = 'is-IS=Tilgreinir hvenær útkoman varð þekkt.';
        }
        field(8; "Affected Rows"; Integer)
        {
            Caption = 'Affected rows', Comment = 'is-IS=Breyttar línur';
            ToolTip = 'Specifies the number of changed rows that the agent reported.', Comment = 'is-IS=Tilgreinir fjölda breyttra lína sem miðlarinn tilkynnti.';
        }
        field(9; "Failure Stage"; Text[50])
        {
            Caption = 'Failure stage', Comment = 'is-IS=Stig bilunar';
            ToolTip = 'Specifies where the last attempt failed.', Comment = 'is-IS=Tilgreinir hvar síðasta tilraun mistókst.';
        }
        field(10; "Content Hash"; Text[64])
        {
            Caption = 'Content hash', Comment = 'is-IS=Tætigildi innihalds';
        }
        field(11; "Failure HTTP Status"; Integer)
        {
            Caption = 'HTTP status', Comment = 'is-IS=HTTP-staða';
            ToolTip = 'Specifies the HTTP status of the last attempt when it failed with one.', Comment = 'is-IS=Tilgreinir HTTP-stöðu síðustu tilraunar þegar hún mistókst með slíkri stöðu.';
            BlankZero = true;
        }
        // Names records and fields and never holds a field value.
        field(12; "Stop Reason"; Text[2048])
        {
            Caption = 'Not sent because', Comment = 'is-IS=Ekki sent vegna';
            ToolTip = 'Specifies why the batch could not be made ready to be sent, for example a record that no longer exists.', Comment = 'is-IS=Tilgreinir af hverju ekki var hægt að gera bunkann tilbúinn til sendingar, til dæmis færsla sem er ekki lengur til.';
        }
    }

    keys
    {
        key(PK; "Run ID", "Batch No.")
        {
            Clustered = true;
        }
    }
}
