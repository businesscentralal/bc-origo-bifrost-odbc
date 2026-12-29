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
            ToolTip = 'Specifies the number of the batch in the run.', Comment = 'is-IS=Tilgreinir númer bunkans í keyrslunni.';
        }
        field(3; Status; Enum "ODBC Write Batch Status ori")
        {
            Caption = 'Status', Comment = 'is-IS=Staða';
            ToolTip = 'Specifies what is known about the batch. Confirmed means that the agent answered success. Unknown means that no usable answer came, so the rows may or may not have been written.', Comment = 'is-IS=Tilgreinir hvað er vitað um bunkann. Staðfest þýðir að miðlarinn svaraði að skrifin hefðu tekist. Óþekkt þýðir að ekkert nothæft svar barst og því er óvíst hvort línurnar voru skrifaðar.';
        }
        field(4; "Row Count"; Integer)
        {
            Caption = 'Rows', Comment = 'is-IS=Línur';
            ToolTip = 'Specifies the number of records in the batch.', Comment = 'is-IS=Tilgreinir fjölda færslna í bunkanum.';
        }
        field(5; Attempts; Integer)
        {
            Caption = 'Attempts', Comment = 'is-IS=Tilraunir';
            ToolTip = 'Specifies how many times the batch has been sent. A run sends a batch at most once.', Comment = 'is-IS=Tilgreinir hve oft bunkinn hefur verið sendur. Keyrsla sendir hvern bunka í mesta lagi einu sinni.';
        }
        field(6; "Sent At"; DateTime)
        {
            Caption = 'Sent at', Comment = 'is-IS=Sent þann';
            ToolTip = 'Specifies when the batch was sent.', Comment = 'is-IS=Tilgreinir hvenær bunkinn var sendur.';
        }
        field(7; "Settled At"; DateTime)
        {
            Caption = 'Settled at', Comment = 'is-IS=Útkljáð þann';
            ToolTip = 'Specifies when the batch was confirmed.', Comment = 'is-IS=Tilgreinir hvenær bunkinn var staðfestur.';
        }
        field(8; "Affected Rows"; Integer)
        {
            Caption = 'Affected rows', Comment = 'is-IS=Breyttar línur';
            ToolTip = 'Specifies the number of changed rows that the agent reported. It is information only and does not decide the status.', Comment = 'is-IS=Tilgreinir fjölda breyttra lína sem miðlarinn tilkynnti. Þetta er aðeins til upplýsingar og ræður ekki stöðunni.';
        }
        field(9; "Failure Stage"; Text[50])
        {
            Caption = 'Failure stage', Comment = 'is-IS=Stig bilunar';
            ToolTip = 'Specifies where the call failed.', Comment = 'is-IS=Tilgreinir hvar kallið mistókst.';
        }
        field(10; "Content Hash"; Text[64])
        {
            Caption = 'Content hash', Comment = 'is-IS=Tætigildi innihalds';
        }
        field(11; "Failure HTTP Status"; Integer)
        {
            Caption = 'HTTP status', Comment = 'is-IS=HTTP-staða';
            ToolTip = 'Specifies the HTTP status of the call when it failed with one.', Comment = 'is-IS=Tilgreinir HTTP-stöðu kallsins þegar það mistókst með slíkri stöðu.';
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
