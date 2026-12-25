namespace Origo.Bifrost.ODBC;

/// <summary>One write run: who ran which mapping, when, with which filter. It holds no field values and no SQL.</summary>
table 73741263 "ODBC Write Run ori"
{
    Access = Internal;
    Caption = 'ODBC Write Run', Comment = 'is-IS=ODBC-skrifkeyrsla';
    DataClassification = CustomerContent;
    LookupPageId = "ODBC Write Runs ori";
    DrillDownPageId = "ODBC Write Runs ori";

    fields
    {
        field(1; "Run ID"; Guid)
        {
            Caption = 'Run ID', Comment = 'is-IS=Kenni keyrslu';
            ToolTip = 'Specifies the ID that every row of the run carries in the external table.', Comment = 'is-IS=Tilgreinir kennið sem allar línur keyrslunnar bera í ytri töflunni.';
        }
        // No table relation: the run is an audit trail and must not follow a renamed or deleted mapping.
        field(2; "Mapping Code"; Code[20])
        {
            Caption = 'Mapping code', Comment = 'is-IS=Kóði vörpunar';
            ToolTip = 'Specifies the write mapping that the run used.', Comment = 'is-IS=Tilgreinir skrifvörpunina sem keyrslan notaði.';
        }
        field(3; "Mapping Version"; Integer)
        {
            Caption = 'Mapping version', Comment = 'is-IS=Útgáfa vörpunar';
            ToolTip = 'Specifies the version of the mapping when the run was made.', Comment = 'is-IS=Tilgreinir útgáfu vörpunarinnar þegar keyrslan var gerð.';
        }
        field(4; "User ID"; Code[50])
        {
            Caption = 'User ID', Comment = 'is-IS=Kenni notanda';
            ToolTip = 'Specifies who made the run.', Comment = 'is-IS=Tilgreinir hver gerði keyrsluna.';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(5; "Caller Filter"; Text[2048])
        {
            Caption = 'Filter', Comment = 'is-IS=Afmörkun';
            ToolTip = 'Specifies the filter that the records were chosen with.', Comment = 'is-IS=Tilgreinir afmörkunina sem færslurnar voru valdar með.';
        }
        field(6; "Previewed At"; DateTime)
        {
            Caption = 'Previewed at', Comment = 'is-IS=Forskoðuð þann';
            ToolTip = 'Specifies when the run was made.', Comment = 'is-IS=Tilgreinir hvenær keyrslan var gerð.';
        }
        field(7; "Expected Count"; Integer)
        {
            Caption = 'Expected count', Comment = 'is-IS=Væntur fjöldi';
            ToolTip = 'Specifies the number of records in the run.', Comment = 'is-IS=Tilgreinir fjölda færslna í keyrslunni.';
        }
        field(8; Status; Enum "ODBC Write Run Status ori")
        {
            Caption = 'Status', Comment = 'is-IS=Staða';
            ToolTip = 'Specifies what is known about the run as a whole. Unknown means that at least one batch has no known outcome.', Comment = 'is-IS=Tilgreinir hvað er vitað um keyrsluna í heild. Óþekkt þýðir að útkoma að minnsta kosti eins bunka er ekki þekkt.';
        }
        field(9; "Batch Count"; Integer)
        {
            Caption = 'Batches', Comment = 'is-IS=Bunkar';
            ToolTip = 'Specifies the number of batches in the run.', Comment = 'is-IS=Tilgreinir fjölda bunka í keyrslunni.';
        }
        field(10; "Confirmed Rows"; Integer)
        {
            Caption = 'Confirmed rows', Comment = 'is-IS=Staðfestar línur';
            ToolTip = 'Specifies the number of rows in batches that are confirmed in the external table.', Comment = 'is-IS=Tilgreinir fjölda lína í bunkum sem eru staðfestir í ytri töflunni.';
        }
        // Where the run was sent. The outcome is only ever looked for there, also when the mapping has changed since.
        field(11; "ODBC Source Code"; Code[20])
        {
            Caption = 'ODBC source', Comment = 'is-IS=ODBC-uppspretta';
            ToolTip = 'Specifies the write source that the run was sent to.', Comment = 'is-IS=Tilgreinir skrifuppsprettuna sem keyrslan var send í.';
        }
        field(12; "Database Alias"; Text[100])
        {
            Caption = 'Database alias', Comment = 'is-IS=Gagnagrunnsalias';
        }
        field(13; "Relay Connection Code"; Code[20])
        {
            Caption = 'Relay connection', Comment = 'is-IS=Relay-tenging';
        }
        field(14; Transport; Enum "ODBC Transport ori")
        {
            Caption = 'Transport', Comment = 'is-IS=Flutningsleið';
        }
        field(15; "External Schema"; Text[128])
        {
            Caption = 'External schema', Comment = 'is-IS=Ytra skema';
            ToolTip = 'Specifies the schema of the external table.', Comment = 'is-IS=Tilgreinir skema ytri töflunnar.';
        }
        field(16; "External Table"; Text[128])
        {
            Caption = 'External table', Comment = 'is-IS=Ytri tafla';
            ToolTip = 'Specifies the external table that the run was sent to.', Comment = 'is-IS=Tilgreinir ytri töfluna sem keyrslan var send í.';
        }
        field(17; "Run ID Column"; Text[128])
        {
            Caption = 'Run ID column', Comment = 'is-IS=Dálkur fyrir keyrslukenni';
        }
        field(18; "Batch No. Column"; Text[128])
        {
            Caption = 'Batch no. column', Comment = 'is-IS=Dálkur fyrir bunkanúmer';
        }
        field(19; "Started At"; DateTime)
        {
            Caption = 'Started at', Comment = 'is-IS=Ræst þann';
            ToolTip = 'Specifies when the run was last started or resumed.', Comment = 'is-IS=Tilgreinir hvenær keyrslan var síðast ræst eða henni haldið áfram.';
        }
    }

    keys
    {
        key(PK; "Run ID")
        {
            Clustered = true;
        }
        key(Mapping; "Mapping Code", "Previewed At")
        {
        }
    }
}
