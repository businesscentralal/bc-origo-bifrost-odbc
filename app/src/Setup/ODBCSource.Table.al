namespace Origo.Bifrost.ODBC;

/// <summary>
/// A named ODBC data source next to the customer's Business Central, reached through a relay connection.
/// The connection string or DSN and the agent encryption key are kept in IsolatedStorage only.
/// </summary>
table 73741268 "ODBC Source ori"
{
    Caption = 'ODBC Source', Comment = 'is-IS=ODBC-uppspretta';
    DataClassification = CustomerContent;
    LookupPageId = "ODBC Sources ori";
    DrillDownPageId = "ODBC Sources ori";

    fields
    {
        field(14; "Database Kind"; Enum "ODBC Database Kind ori")
        {
            Caption = 'Database kind', Comment = 'is-IS=Tegund gagnagrunns';
            ToolTip = 'Specifies whether the last probe identified a NAV/BC database.', Comment = 'is-IS=Tilgreinir hvort síðasta greining fann NAV/BC-gagnagrunn.';
            Editable = false;
        }
        field(15; "Collation"; Text[128])
        {
            Caption = 'Collation', Comment = 'is-IS=Röðun';
            ToolTip = 'Specifies the database collation reported by the source.', Comment = 'is-IS=Tilgreinir röðun gagnagrunnsins sem uppsprettan tilkynnti.';
            Editable = false;
        }
        field(16; "Code Page"; Integer)
        {
            Caption = 'Code page', Comment = 'is-IS=Stafasett';
            ToolTip = 'Specifies the code page derived from the database collation.', Comment = 'is-IS=Tilgreinir stafasettið sem er leitt af röðun gagnagrunnsins.';
            Editable = false;
        }
        field(17; "Platform Version"; Text[100])
        {
            Caption = 'Platform version', Comment = 'is-IS=Útgáfa kerfis';
            ToolTip = 'Specifies the NAV/BC version read from its system tables, not the SQL Server version.', Comment = 'is-IS=Tilgreinir NAV/BC-útgáfuna úr kerfistöflum, ekki útgáfu SQL Server.';
            Editable = false;
        }
        field(18; "Database Role"; Enum "ODBC Database Role ori")
        {
            Caption = 'Database role', Comment = 'is-IS=Hlutverk gagnagrunns';
            ToolTip = 'Specifies whether the database is single, tenant or application.', Comment = 'is-IS=Tilgreinir hvort gagnagrunnurinn er stakur, leigjandi eða forrit.';
            Editable = false;
        }
        field(19; "Companies"; Blob)
        {
            Caption = 'Companies', Comment = 'is-IS=Fyrirtæki';
            ToolTip = 'Specifies company names discovered from NAV/BC table prefixes.', Comment = 'is-IS=Tilgreinir fyrirtækjaheiti sem fundust í forskeytum NAV/BC-taflna.';
            SubType = Memo;
        }
        field(20; "Detected At"; DateTime)
        {
            Caption = 'Detected at', Comment = 'is-IS=Greint þann';
            ToolTip = 'Specifies when the source detection was last stored. Test the source to refresh it.', Comment = 'is-IS=Tilgreinir hvenær greining uppsprettunnar var síðast vistuð. Prófaðu uppsprettuna til að endurnýja hana.';
            Editable = false;
        }
        field(1; "Code"; Code[20])
        {
            Caption = 'Code', Comment = 'is-IS=Kóði';
            NotBlank = true;
        }
        field(2; Description; Text[100])
        {
            Caption = 'Description', Comment = 'is-IS=Lýsing';
        }
        field(3; "Relay Connection Code"; Code[20])
        {
            Caption = 'Relay connection', Comment = 'is-IS=Relay-tenging';
            TableRelation = "ODBC Relay Connection ori";

            trigger OnValidate()
            begin
                if "Relay Connection Code" <> xRec."Relay Connection Code" then
                    ResetDatabaseInfo();
            end;
        }
        field(4; "Blob Container Code"; Code[20])
        {
            Caption = 'Blob container', Comment = 'is-IS=Blob-gámur';
            TableRelation = "ODBC Blob Container ori";
        }
        field(21; "Database Alias"; Text[100])
        {
            Caption = 'Database alias', Comment = 'is-IS=Gagnagrunnsalias';
            ToolTip = 'Specifies the database alias configured on Local SQL Agent 1.0.53 or later. When empty, the connection string is sealed in the same v2 envelope.', Comment = 'is-IS=Tilgreinir gagnagrunnsalias sem er stilltur á Local SQL Agent 1.0.53 eða nýrri. Þegar það er autt er tengistrengurinn innsiglaður í sömu v2-umgjörð.';
        }
        field(6; "Read Only"; Boolean)
        {
            Caption = 'Read only', Comment = 'is-IS=Eingöngu lestur';
            InitValue = true;
        }
        field(7; Blocked; Boolean)
        {
            Caption = 'Blocked', Comment = 'is-IS=Læst';
        }
        field(8; "Row Cap"; Integer)
        {
            Caption = 'Row cap', Comment = 'is-IS=Hámark lína';
            InitValue = 10000;
            MinValue = 1;
        }
        field(9; "Timeout (s)"; Integer)
        {
            Caption = 'Timeout (s)', Comment = 'is-IS=Tímamörk (sek.)';
            InitValue = 60;
            MinValue = 1;
        }
        field(13; "Inline Result Limit (KB)"; Integer)
        {
            Caption = 'Inline result limit (KB)', Comment = 'is-IS=Hámark beinnar niðurstöðu (KB)';
            InitValue = 1024;
            MinValue = 1;
            MaxValue = 15360;
        }
        field(11; Transport; Enum "ODBC Transport ori")
        {
            Caption = 'Transport', Comment = 'is-IS=Flutningsleið';

            trigger OnValidate()
            begin
                if Transport <> xRec.Transport then
                    ResetDatabaseInfo();
            end;
        }
        field(12; "DBMS Name"; Text[100])
        {
            Caption = 'DBMS name', Comment = 'is-IS=Heiti gagnagrunnskerfis';
            Editable = false;
        }
        field(22; Purpose; Enum "ODBC Source Purpose ori")
        {
            AllowInCustomizations = AsReadOnly;
            Caption = 'Purpose', Comment = 'is-IS=Tilgangur';
            ToolTip = 'Specifies whether the source is used to read or to write. It is chosen when the source is created and cannot be changed later.', Comment = 'is-IS=Tilgreinir hvort uppsprettan er notuð til lestrar eða skrifa. Það er valið þegar uppsprettan er stofnuð og ekki er hægt að breyta því síðar.';

            trigger OnValidate()
            var
                WriteGuard: Codeunit "ODBC Write Guard ori";
            begin
                WriteGuard.AssertPurposeUnchanged(Rec);
            end;
        }
        field(23; "Writes Enabled"; Boolean)
        {
            AllowInCustomizations = AsReadOnly;
            Caption = 'Writes enabled', Comment = 'is-IS=Skrif virk';
            ToolTip = 'Specifies whether writes to this write source are allowed. Only a user with BIFROST ODBCAdm ori can switch it on, in the Web Client. A change of database alias, relay connection or transport switches it off.', Comment = 'is-IS=Tilgreinir hvort skrif í þessa skrifuppsprettu eru leyfð. Aðeins notandi með BIFROST ODBCAdm ori getur virkjað það, í vefbiðlaranum. Breyting á gagnagrunnsalias, relay-tengingu eða flutningsleið slekkur á því.';

            trigger OnValidate()
            var
                WriteGuard: Codeunit "ODBC Write Guard ori";
            begin
                if "Writes Enabled" and not WriteGuard.IsStoredEnabled(Rec) then
                    WriteGuard.AssertMaySwitchOn(Rec);
            end;
        }
        field(24; "Outcome Wait (min)"; Integer)
        {
            AllowInCustomizations = AsReadOnly;
            Caption = 'Outcome wait (min)', Comment = 'is-IS=Bið eftir útkomu (mín.)';
            ToolTip = 'Specifies how many minutes no other rows are sent to the same external table after a batch that got no answer. It is a precaution: a shorter wait, or a higher MaxRequestAgeMinutes on the Local SQL Agent, can let an old value overwrite a newer one. The wait is never shorter than the timeout plus one minute.', Comment = 'is-IS=Tilgreinir í hve margar mínútur engar aðrar línur eru sendar í sömu ytri töflu eftir bunka sem fékk ekkert svar. Þetta er varúðarráðstöfun: styttri bið, eða hærra gildi á MaxRequestAgeMinutes á Local SQL Agent, getur orðið til þess að eldra gildi skrifist yfir nýrra. Biðin er aldrei styttri en tímamörkin að viðbættri einni mínútu.';
            InitValue = 15;
            MinValue = 1;
        }
        field(10; "Driver Name"; Text[100])
        {
            Caption = 'Driver / DBMS name', Comment = 'is-IS=Heiti rekils / gagnagrunnskerfis';
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Code")
        {
            Clustered = true;
        }
    }

    trigger OnInsert()
    begin
        if "Row Cap" = 0 then
            "Row Cap" := 10000;
        if "Timeout (s)" = 0 then
            "Timeout (s)" := 60;
        if "Inline Result Limit (KB)" = 0 then
            "Inline Result Limit (KB)" := 1024;
        if "Outcome Wait (min)" = 0 then
            "Outcome Wait (min)" := DefaultOutcomeWait();
    end;

    trigger OnModify()
    var
        StoredSource: Record "ODBC Source ori";
    begin
        if StoredSource.Get(Code) then
            if (Transport <> StoredSource.Transport) or ("Relay Connection Code" <> StoredSource."Relay Connection Code") then
                ResetDatabaseInfo();
    end;

    /// <summary>Invalidates the cached probe when the source connection changes.</summary>
    internal procedure ResetDatabaseInfo()
    begin
        "Database Kind" := "Database Kind"::Unknown;
        Clear(Collation);
        Clear("Code Page");
        Clear("Platform Version");
        Clear("Database Role");
        Clear(Companies);
        Clear("Detected At");
    end;

    /// <summary>The outcome wait. A source from before the field existed can hold 0, which stands for the default.</summary>
    /// <returns>Minutes.</returns>
    internal procedure GetOutcomeWait(): Integer
    begin
        if "Outcome Wait (min)" < 1 then
            exit(DefaultOutcomeWait());
        exit("Outcome Wait (min)");
    end;

    local procedure DefaultOutcomeWait(): Integer
    begin
        exit(15);
    end;

    trigger OnDelete()
    var
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
    begin
        SecretMgt.DeleteAllSecrets(SystemId);
    end;
}
