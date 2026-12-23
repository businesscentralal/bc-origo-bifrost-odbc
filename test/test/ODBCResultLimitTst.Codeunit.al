namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.Globalization;
using System.TestLibraries.Utilities;

/// <summary>Issue #102: HTTP 413 from the Local SQL Agent refuses ODBC.Query.Run and ODBC.Schema.Get with LimitExceeded, through Dispatcher and the mock relay seam, without HTTP.</summary>
codeunit 98169 "ODBC Result Limit Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Mock: Codeunit "ODBC Mock Transport ori";
        OriginalLanguage: Integer;
        OriginalDefaultLanguage: Text;
        EnglishLimitLbl: Label 'The result is larger than the Local SQL Agent accepts in one reply.', Locked = true;
        EnglishQueryNextLbl: Label 'Lower maxRows, select fewer or shorter columns, or split the read into pages, then retry.', Locked = true;
        EnglishSchemaNextLbl: Label 'Narrow objectFilter so that fewer tables and views are returned, then retry.', Locked = true;
        IcelandicLimitLbl: Label 'Niðurstaðan er stærri en Local SQL Agent tekur við í einu svari.', Locked = true;
        IcelandicQueryNextLbl: Label 'Lækkaðu maxRows, veldu færri eða styttri dálka eða skiptu lestrinum í síður og reyndu aftur.', Locked = true;
        IcelandicSchemaNextLbl: Label 'Þrengdu objectFilter svo að færri töflur og yfirlit séu sótt og reyndu aftur.', Locked = true;
        EnglishLegacyLbl: Label 'The query result has too much text to check for a secret that an earlier version stored as SecretText within the time limit.', Locked = true;
        EnglishNextLbl: Label 'Save the secret again on each of these cards, then retry: %1.', Locked = true;
        EnglishRelayCardLbl: Label 'ODBC Relay Connection (relay key)', Locked = true;
        EnglishBlobCardLbl: Label 'ODBC Blob Container (Blob credential)', Locked = true;
        EnglishSourceCardLbl: Label 'ODBC Source (connection string)', Locked = true;
        IcelandicLegacyLbl: Label 'Niðurstaða fyrirspurnarinnar inniheldur of mikinn texta til að hægt sé að leita að leyndarmáli sem eldri útgáfa vistaði sem SecretText innan tímamarka.', Locked = true;
        IcelandicNextLbl: Label 'Vistaðu leyndarmálið aftur á hverju þessara spjalda og reyndu aftur: %1.', Locked = true;
        IcelandicRelayCardLbl: Label 'ODBC Relay Connection (gengislykill)', Locked = true;
        IcelandicBlobCardLbl: Label 'ODBC Blob Container (Blob-auðkenni)', Locked = true;
        IcelandicSourceCardLbl: Label 'ODBC Source (tengistrengur)', Locked = true;
        EnglishFailedLbl: Label 'The ODBC read could not be completed.', Locked = true;
        EnglishCheckLbl: Label 'Check the source setup and agent availability, then retry.', Locked = true;
        IcelandicFailedLbl: Label 'Ekki tókst að ljúka ODBC-lestri.', Locked = true;
        IcelandicCheckLbl: Label 'Athugaðu uppsetningu uppsprettu og aðgengi miðlara og reyndu aftur.', Locked = true;
        QueryRequestLbl: Label '{"source":"XODBC102","sql":"SELECT LIMITCOL102 FROM XLIMITTABLE102 WHERE v = ?","parameters":["LIMITPARAM102"],"maxRows":2}', Locked = true;
        SchemaRequestLbl: Label '{"source":"XODBC102","objectFilter":"XLIMITFILTER102"}', Locked = true;

    /// <summary>413 on Query.Run gives LimitExceeded naming maxRows with the size text and next step, in LCID 1033.</summary>
    [Test]
    procedure QueryRun413_1033()
    begin
        Initialize(1033);
        VerifyLimit(Enum::"Message Type ori"::"ODBC.Query.Run");
        Cleanup();
    end;

    /// <summary>413 on Query.Run gives LimitExceeded naming maxRows with the size text and next step, in LCID 1039.</summary>
    [Test]
    procedure QueryRun413_1039()
    begin
        Initialize(1039);
        VerifyLimit(Enum::"Message Type ori"::"ODBC.Query.Run");
        Cleanup();
    end;

    /// <summary>413 on Schema.Get gives LimitExceeded naming objectFilter with the size text and next step, in LCID 1033.</summary>
    [Test]
    procedure SchemaGet413_1033()
    begin
        Initialize(1033);
        VerifyLimit(Enum::"Message Type ori"::"ODBC.Schema.Get");
        Cleanup();
    end;

    /// <summary>413 on Schema.Get gives LimitExceeded naming objectFilter with the size text and next step, in LCID 1039.</summary>
    [Test]
    procedure SchemaGet413_1039()
    begin
        Initialize(1039);
        VerifyLimit(Enum::"Message Type ori"::"ODBC.Schema.Get");
        Cleanup();
    end;

    /// <summary>Relay statuses 400, 404 and 503 keep PreconditionFailed and the existing text for both reads, in LCID 1033.</summary>
    [Test]
    procedure OtherStatusesUnchanged_1033()
    begin
        Initialize(1033);
        VerifyOtherStatuses();
        Cleanup();
    end;

    /// <summary>Relay statuses 400, 404 and 503 keep PreconditionFailed and the existing text for both reads, in LCID 1039.</summary>
    [Test]
    procedure OtherStatusesUnchanged_1039()
    begin
        Initialize(1039);
        VerifyOtherStatuses();
        Cleanup();
    end;

    /// <summary>Edge: a 413 before the request was sent (relaySend) is not a size refusal; it keeps PreconditionFailed.</summary>
    [Test]
    procedure NotSent413Unchanged()
    begin
        Initialize(1033);
        Mock.Reset();
        Mock.FailRelay(false, 413);
        AssertUnchanged(Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", QueryRequestLbl), 'relaySend', 0);
        Cleanup();
    end;

    /// <summary>The Errors chapter of Query.Run and Schema.Get lists the agent reply limit with its parameter, in LCID 1033 and 1039.</summary>
    [Test]
    procedure ContractNamesLimit()
    begin
        Initialize(1033);
        VerifyContract();
        Cleanup();
        Initialize(1039);
        VerifyContract();
        Cleanup();
    end;

    /// <summary>The old work budget for a SecretText secret (the relay key) names that cause and the cards to save it on again, in LCID 1033.</summary>
    [Test]
    procedure LegacyBudgetRelay_1033()
    begin
        Initialize(1033);
        VerifyLegacyBudget(true, false, false);
        Cleanup();
    end;

    /// <summary>The old work budget for a SecretText secret (the relay key) names that cause and the cards to save it on again, in LCID 1039.</summary>
    [Test]
    procedure LegacyBudgetRelay_1039()
    begin
        Initialize(1039);
        VerifyLegacyBudget(true, false, false);
        Cleanup();
    end;

    /// <summary>The old work budget for a SecretText secret (the Blob credential) names that cause and the cards to save it on again, in LCID 1033.</summary>
    [Test]
    procedure LegacyBudgetBlob_1033()
    begin
        Initialize(1033);
        VerifyLegacyBudget(false, true, false);
        Cleanup();
    end;

    /// <summary>The old work budget for a SecretText secret (the Blob credential) names that cause and the cards to save it on again, in LCID 1039.</summary>
    [Test]
    procedure LegacyBudgetBlob_1039()
    begin
        Initialize(1039);
        VerifyLegacyBudget(false, true, false);
        Cleanup();
    end;

    /// <summary>The old work budget for a SecretText secret (the connection string) names that cause and the cards to save it on again, in LCID 1033.</summary>
    [Test]
    procedure LegacyBudgetSource_1033()
    begin
        Initialize(1033);
        VerifyLegacyBudget(false, false, true);
        Cleanup();
    end;

    /// <summary>The old work budget for a SecretText secret (the connection string) names that cause and the cards to save it on again, in LCID 1039.</summary>
    [Test]
    procedure LegacyBudgetSource_1039()
    begin
        Initialize(1039);
        VerifyLegacyBudget(false, false, true);
        Cleanup();
    end;

    /// <summary>The old work budget for a SecretText secret (the relay key and the connection string) names that cause and the cards to save it on again, in LCID 1033.</summary>
    [Test]
    procedure LegacyBudgetRelaySource_1033()
    begin
        Initialize(1033);
        VerifyLegacyBudget(true, false, true);
        Cleanup();
    end;

    /// <summary>The old work budget for a SecretText secret (the relay key and the connection string) names that cause and the cards to save it on again, in LCID 1039.</summary>
    [Test]
    procedure LegacyBudgetRelaySource_1039()
    begin
        Initialize(1039);
        VerifyLegacyBudget(true, false, true);
        Cleanup();
    end;

    /// <summary>The old work budget for a SecretText secret (the relay key, the Blob credential and the connection string) names that cause and the cards to save it on again, in LCID 1033.</summary>
    [Test]
    procedure LegacyBudgetAll_1033()
    begin
        Initialize(1033);
        VerifyLegacyBudget(true, true, true);
        Cleanup();
    end;

    /// <summary>The old work budget for a SecretText secret (the relay key, the Blob credential and the connection string) names that cause and the cards to save it on again, in LCID 1039.</summary>
    [Test]
    procedure LegacyBudgetAll_1039()
    begin
        Initialize(1039);
        VerifyLegacyBudget(true, true, true);
        Cleanup();
    end;

    /// <summary>The same secrets saved as text (the Text overload) give no work-budget refusal for the same large result, in LCID 1033.</summary>
    [Test]
    procedure LegacyBudgetSavedAsText_1033()
    begin
        Initialize(1033);
        VerifySavedAsText();
        Cleanup();
    end;

    /// <summary>The same secrets saved as text (the Text overload) give no work-budget refusal for the same large result, in LCID 1039.</summary>
    [Test]
    procedure LegacyBudgetSavedAsText_1039()
    begin
        Initialize(1039);
        VerifySavedAsText();
        Cleanup();
    end;

    local procedure VerifyLegacyBudget(RelayLegacy: Boolean; BlobLegacy: Boolean; SourceLegacy: Boolean)
    var
        Relay: Record "ODBC Relay Connection ori";
        Source: Record "ODBC Source ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Reply: JsonObject;
        Serialized: Text;
        PlainSecret: Text;
        LegacySecret: SecretText;
    begin
        // [GIVEN] The chosen secrets are stored as SecretText, as before issue 92; the others are stored as text.
        PlainSecret := 'fake-secret-102';
        LegacySecret := PlainSecret;
        Relay.Get('XODBC102');
        Source.Get('XODBC102');
        if RelayLegacy then
            SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, LegacySecret);
        if SourceLegacy then
            SecretMgt.SetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, LegacySecret);
        AddBlobContainer(Source, BlobLegacy);
        // [WHEN] A result is larger than the old scan-work budget allows.
        Reply := InvokeLargeResult();
        // [THEN] LimitExceeded names the legacy cause and every card where a secret must be saved again.
        Assert.AreEqual('Error', Reply.GetText('status'), 'Refused');
        Assert.AreEqual('LimitExceeded', Reply.GetText('code'), 'Budget refusal code');
        Assert.AreEqual(ExpectedLegacyMessage(), Reply.GetText('error'), 'Legacy cause named');
        Assert.AreEqual(ExpectedLegacyNextStep(RelayLegacy, BlobLegacy, SourceLegacy), Reply.GetText('nextStep'), 'Cards named');
        Reply.WriteTo(Serialized);
        AssertSafe(Serialized);
        Assert.IsFalse(Serialized.Contains('tttttttttt'), 'No result data');
    end;

    local procedure VerifySavedAsText()
    var
        Source: Record "ODBC Source ori";
        Reply: JsonObject;
        Serialized: Text;
    begin
        // [GIVEN] The relay key, the Blob credential and the connection string are all saved as text again.
        Source.Get('XODBC102');
        AddBlobContainer(Source, false);
        // [WHEN] The same large result is returned.
        Reply := InvokeLargeResult();
        // [THEN] It is accepted: no work-budget refusal and no legacy text.
        Reply.WriteTo(Serialized);
        Assert.AreNotEqual('Error', Reply.GetText('status'), 'Saving again on the cards clears the cause');
        Assert.IsFalse(Serialized.Contains('SecretText'), 'No legacy text');
        Assert.IsFalse(Serialized.Contains('fake-secret-102'), 'No stored secret');
    end;

    local procedure AddBlobContainer(var Source: Record "ODBC Source ori"; BlobLegacy: Boolean)
    var
        Blob: Record "ODBC Blob Container ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        PlainSecret: Text;
        LegacySecret: SecretText;
    begin
        PlainSecret := 'fake-secret-102';
        LegacySecret := PlainSecret;
        Blob.Code := 'XODBC102';
        Blob.Insert(true);
        if BlobLegacy then
            SecretMgt.SetSecret(Blob.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret, LegacySecret)
        else
            SecretMgt.SetSecret(Blob.SystemId, Enum::"ODBC Secret Kind ori"::BlobSecret, PlainSecret);
        Source."Blob Container Code" := Blob.Code;
        Source.Modify();
    end;

    local procedure InvokeLargeResult() Reply: JsonObject
    begin
        // The SQL, a parameter value, the column name and the cell carry sentinels that must never appear in a refusal.
        Mock.SetResponse('{"columns":["LIMITCOL102"],"rows":[{"LIMITCOL102":"' + PadStr('', 30000, 't') + '"}]}');
        Reply := Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", '{"source":"XODBC102","sql":"SELECT LIMITCOL102 FROM XLIMITTABLE102 WHERE v = ?","parameters":["LIMITPARAM102"]}');
    end;

    local procedure ExpectedLegacyMessage(): Text
    begin
        if GlobalLanguage() = 1039 then
            exit(IcelandicLegacyLbl);
        exit(EnglishLegacyLbl);
    end;

    local procedure ExpectedLegacyNextStep(RelayLegacy: Boolean; BlobLegacy: Boolean; SourceLegacy: Boolean): Text
    var
        Cards: Text;
        Icelandic: Boolean;
    begin
        Icelandic := GlobalLanguage() = 1039;
        if RelayLegacy then
            Cards := Pick(Icelandic, IcelandicRelayCardLbl, EnglishRelayCardLbl);
        if BlobLegacy then
            Cards := Join(Cards, Pick(Icelandic, IcelandicBlobCardLbl, EnglishBlobCardLbl));
        if SourceLegacy then
            Cards := Join(Cards, Pick(Icelandic, IcelandicSourceCardLbl, EnglishSourceCardLbl));
        exit(StrSubstNo(Pick(Icelandic, IcelandicNextLbl, EnglishNextLbl), Cards));
    end;

    local procedure Pick(Icelandic: Boolean; IcelandicText: Text; EnglishText: Text): Text
    begin
        if Icelandic then
            exit(IcelandicText);
        exit(EnglishText);
    end;

    local procedure Join(Cards: Text; Card: Text): Text
    begin
        if Cards = '' then
            exit(Card);
        exit(Cards + ', ' + Card);
    end;

    local procedure VerifyLimit(MessageType: Enum "Message Type ori")
    var
        Dimensions: Dictionary of [Text, Text];
        Reply: JsonObject;
        Serialized: Text;
        Value: Text;
    begin
        Mock.Reset();
        Mock.FailRelay(true, 413);
        Reply := Invoke(MessageType, RequestFor(MessageType));
        Assert.AreEqual('Error', Reply.GetText('status'), 'Failed read');
        Assert.AreEqual('LimitExceeded', Reply.GetText('code'), 'Size refusal code');
        Assert.AreEqual(ExpectedMessage(), Reply.GetText('error'), 'Size refusal text');
        Assert.AreEqual(ExpectedNextStep(MessageType), Reply.GetText('nextStep'), 'Size refusal next step');
        Assert.AreEqual(ExpectedParameter(MessageType), Reply.GetText('parameter'), 'Refused parameter');
        Assert.AreEqual('relayStatus', Reply.GetText('failureStage'), 'Failure stage kept');
        Assert.AreEqual(413, Reply.GetInteger('failureHttpStatus'), 'HTTP status kept');
        Assert.AreEqual(1, Mock.GetTelemetry(Dimensions), 'One completion event');
        Assert.AreEqual('relayStatus', Dimensions.Get('failureStage'), 'Telemetry stage');
        Assert.AreEqual('413', Dimensions.Get('failureHttpStatus'), 'Telemetry status');
        Reply.WriteTo(Serialized);
        AssertSafe(Serialized);
        foreach Value in Dimensions.Values() do
            AssertSafe(Value);
    end;

    local procedure VerifyOtherStatuses()
    var
        Statuses: List of [Integer];
        Status: Integer;
    begin
        Statuses.AddRange(400, 404, 503);
        foreach Status in Statuses do begin
            Mock.Reset();
            Mock.FailRelay(true, Status);
            AssertUnchanged(Invoke(Enum::"Message Type ori"::"ODBC.Query.Run", QueryRequestLbl), 'relayStatus', Status);
            Mock.Reset();
            Mock.FailRelay(true, Status);
            AssertUnchanged(Invoke(Enum::"Message Type ori"::"ODBC.Schema.Get", SchemaRequestLbl), 'relayStatus', Status);
        end;
    end;

    local procedure AssertUnchanged(Reply: JsonObject; Stage: Text; HttpStatus: Integer)
    var
        Serialized: Text;
    begin
        Assert.AreEqual('PreconditionFailed', Reply.GetText('code'), 'Existing error code');
        if GlobalLanguage() = 1039 then begin
            Assert.AreEqual(IcelandicFailedLbl, Reply.GetText('error'), 'Icelandic error unchanged');
            Assert.AreEqual(IcelandicCheckLbl, Reply.GetText('nextStep'), 'Icelandic next step unchanged');
        end else begin
            Assert.AreEqual(EnglishFailedLbl, Reply.GetText('error'), 'English error unchanged');
            Assert.AreEqual(EnglishCheckLbl, Reply.GetText('nextStep'), 'English next step unchanged');
        end;
        Assert.AreEqual(Stage, Reply.GetText('failureStage'), 'Failure stage');
        if HttpStatus = 0 then
            Assert.IsFalse(Reply.Contains('failureHttpStatus'), 'No status without a sent request')
        else
            Assert.AreEqual(HttpStatus, Reply.GetInteger('failureHttpStatus'), 'Numeric HTTP status');
        Reply.WriteTo(Serialized);
        AssertSafe(Serialized);
    end;

    local procedure VerifyContract()
    var
        Contracts: Codeunit "ODBC Contract Parts ori";
        ErrorText: Text;
    begin
        Contracts.Errors(Enum::"Message Type ori"::"ODBC.Query.Run").WriteTo(ErrorText);
        Assert.IsTrue(ErrorText.Contains('413'), 'Query.Run errors name 413');
        Assert.IsTrue(ErrorText.Contains('8 MiB'), 'Query.Run errors name the reply limit');
        Assert.IsTrue(ErrorText.Contains('maxRows'), 'Query.Run errors name maxRows');
        Contracts.Errors(Enum::"Message Type ori"::"ODBC.Schema.Get").WriteTo(ErrorText);
        Assert.IsTrue(ErrorText.Contains('413'), 'Schema.Get errors name 413');
        Assert.IsTrue(ErrorText.Contains('8 MiB'), 'Schema.Get errors name the reply limit');
        Assert.IsTrue(ErrorText.Contains('objectFilter'), 'Schema.Get errors name objectFilter');
        Assert.IsFalse(ErrorText.Contains('MaxResultBytes'), 'No internal agent setting name');
        Contracts.Errors(Enum::"Message Type ori"::"ODBC.Source.Test").WriteTo(ErrorText);
        Assert.IsFalse(ErrorText.Contains('413'), 'Source.Test errors unchanged');
        if GlobalLanguage() = 1039 then begin
            Contracts.Errors(Enum::"Message Type ori"::"ODBC.Query.Run").WriteTo(ErrorText);
            Assert.IsTrue(ErrorText.Contains('svarhámark'), 'Icelandic contract text loaded');
        end;
    end;

    local procedure AssertSafe(Value: Text)
    begin
        Assert.IsFalse(Value.Contains('SELECT'), 'No SQL');
        Assert.IsFalse(Value.Contains('LIMITCOL102'), 'No column from SQL');
        Assert.IsFalse(Value.Contains('XLIMITTABLE102'), 'No table from SQL');
        Assert.IsFalse(Value.Contains('LIMITPARAM102'), 'No parameter value');
        Assert.IsFalse(Value.Contains('XLIMITFILTER102'), 'No objectFilter value');
        Assert.IsFalse(Value.Contains('unit.invalid'), 'No relay address');
        Assert.IsFalse(Value.Contains('https://'), 'No URL');
        Assert.IsFalse(Value.Contains('Simulated'), 'No relay body');
        Assert.IsFalse(Value.Contains('fake-secret-102'), 'No stored secret');
    end;

    local procedure RequestFor(MessageType: Enum "Message Type ori"): Text
    begin
        if MessageType = MessageType::"ODBC.Schema.Get" then
            exit(SchemaRequestLbl);
        exit(QueryRequestLbl);
    end;

    local procedure ExpectedParameter(MessageType: Enum "Message Type ori"): Text
    begin
        if MessageType = MessageType::"ODBC.Schema.Get" then
            exit('objectFilter');
        exit('maxRows');
    end;

    local procedure ExpectedMessage(): Text
    begin
        if GlobalLanguage() = 1039 then
            exit(IcelandicLimitLbl);
        exit(EnglishLimitLbl);
    end;

    local procedure ExpectedNextStep(MessageType: Enum "Message Type ori"): Text
    begin
        if MessageType = MessageType::"ODBC.Schema.Get" then begin
            if GlobalLanguage() = 1039 then
                exit(IcelandicSchemaNextLbl);
            exit(EnglishSchemaNextLbl);
        end;
        if GlobalLanguage() = 1039 then
            exit(IcelandicQueryNextLbl);
        exit(EnglishQueryNextLbl);
    end;

    local procedure Invoke(MessageType: Enum "Message Type ori"; Body: Text) Reply: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Request: BigText;
        Response: BigText;
        ResponseType: Text[100];
        TextResponse: Text;
    begin
        Request.AddText(Body);
        Dispatcher.Execute(MessageType, Enum::"Message Version ori"::"1.0", '', 'XODBC102', 'application/json', Request, Response, ResponseType, true);
        Response.GetSubText(TextResponse, 1);
        Assert.IsTrue(Reply.ReadFrom(TextResponse), 'Structured Dispatcher response');
    end;

    local procedure Initialize(LanguageId: Integer)
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Setup: Record "Setup ori";
        Language: Record Language;
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        Stage: Codeunit "ODBC Failure Stage ori";
        SetupRef: RecordRef;
        LanguageField: FieldRef;
        FakeText: Text;
    begin
        Stage.EndDeferredTelemetry();
        Stage.Reset();
        OriginalLanguage := GlobalLanguage();
        Setup.GetRecordOnce();
        SetupRef.GetTable(Setup);
        LanguageField := SetupRef.Field(14);
        OriginalDefaultLanguage := Format(LanguageField.Value);
        Language.SetRange("Windows Language ID", LanguageId);
        Language.FindFirst();
        LanguageField.Value := Language.Code;
        SetupRef.Modify();
        GlobalLanguage(LanguageId);
        Mock.Reset();
        Relay.Code := 'XODBC102';
        Relay."Relay Namespace" := 'unit.invalid';
        Relay."Hybrid Connection Name" := 'mock';
        Relay."SAS Key Name" := 'mock';
        Relay.Insert(true);
        FakeText := 'fake-secret-102';
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, FakeText);
        Source.Code := 'XODBC102';
        Source."Relay Connection Code" := Relay.Code;
        Source.Transport := Source.Transport::Mock;
        Source."Read Only" := true;
        Source."Row Cap" := 2;
        Source."Timeout (s)" := 10;
        Source.Insert(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, 'MDEyMzQ1Njc4OWFiY2RlZg==');
        SecretMgt.SetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, FakeText);
    end;

    local procedure Cleanup()
    var
        Setup: Record "Setup ori";
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        Blob: Record "ODBC Blob Container ori";
        Stage: Codeunit "ODBC Failure Stage ori";
        SetupRef: RecordRef;
        LanguageField: FieldRef;
    begin
        Stage.EndDeferredTelemetry();
        Stage.Reset();
        if Source.Get('XODBC102') then
            Source.Delete(true);
        if Blob.Get('XODBC102') then
            Blob.Delete(true);
        if Relay.Get('XODBC102') then
            Relay.Delete(true);
        Mock.Reset();
        Setup.GetRecordOnce();
        SetupRef.GetTable(Setup);
        LanguageField := SetupRef.Field(14);
        LanguageField.Value := OriginalDefaultLanguage;
        SetupRef.Modify();
        GlobalLanguage(OriginalLanguage);
    end;
}
