namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.TestLibraries.Utilities;

/// <summary>
/// Tests that Bifrost ODBC reports its setup status to Help.Apps.Get (issue #30) in English and Icelandic.
/// Fake secret values only; no network.
/// </summary>
codeunit 98160 "ODBC App Status Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        RelayCodeTok: Label 'STATRELAY', Locked = true;
        SourceCodeTok: Label 'STATSRC', Locked = true;
        FakeSecretTok: Label 'fake-test-secret-value-1', Locked = true;
        AppNameTok: Label 'Bifrost ODBC', Locked = true;

    /// <summary>Nothing set up: not ready, relay is the next step (1033).</summary>
    [Test]
    procedure Scenario_AC06_NotSetUp_1033()
    begin
        RunWithLanguage(1033, 0);
    end;

    /// <summary>Nothing set up: not ready, relay is the next step (1039).</summary>
    [Test]
    procedure Scenario_AC06_NotSetUp_1039()
    begin
        RunWithLanguage(1039, 0);
    end;

    /// <summary>A complete relay but no source: not ready, the source is the next step (1033).</summary>
    [Test]
    procedure Scenario_AC06_RelayOnly_1033()
    begin
        RunWithLanguage(1033, 1);
    end;

    /// <summary>A complete relay but no source (1039).</summary>
    [Test]
    procedure Scenario_AC06_RelayOnly_1039()
    begin
        RunWithLanguage(1039, 1);
    end;

    /// <summary>Fully set up: ready, next step is ODBC.Source.List (1033).</summary>
    [Test]
    procedure Scenario_AC06_FullySetUp_1033()
    begin
        RunWithLanguage(1033, 2);
    end;

    /// <summary>Fully set up (1039).</summary>
    [Test]
    procedure Scenario_AC06_FullySetUp_1039()
    begin
        RunWithLanguage(1039, 2);
    end;

    /// <summary>A complete relay and an incomplete source: not ready, a failed validation is not a failed answer.</summary>
    [Test]
    procedure Scenario_AC06_IncompleteSource_1033()
    begin
        RunWithLanguage(1033, 3);
    end;

    /// <summary>Issue 124: a company with only a complete write source is not ready to read.</summary>
    [Test]
    procedure Scenario_124_OnlyWriteSource_1033()
    var
        Relay: Record "ODBC Relay Connection ori";
        Source: Record "ODBC Source ori";
        Reply: JsonObject;
        Entry: JsonObject;
        RelayKey: Text;
    begin
        Cleanup();
        Relay.Code := RelayCodeTok;
        Relay."Relay Namespace" := 'ns.servicebus.windows.net';
        Relay."Hybrid Connection Name" := 'hc1';
        Relay."SAS Key Name" := 'RootKey';
        Relay.Insert(true);
        RelayKey := FakeSecretTok;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, RelayKey);
        Source.Code := SourceCodeTok;
        Source.Purpose := Source.Purpose::Write;
        Source."Relay Connection Code" := RelayCodeTok;
        Source."Database Alias" := 'write-alias';
        Source.Insert(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, '0123456789abcdef');

        Reply := Invoke(AppNameTok);
        Entry := Reply.GetObject('result');
        Assert.IsFalse(Entry.GetBoolean('ready'), 'A write source is not ready to read: ' + Format(Entry));
        Cleanup();
    end;

    /// <summary>Another app's id is ignored: a Foundation entry keeps its own status source.</summary>
    [Test]
    procedure Scenario_AC06_OtherAppIgnored()
    var
        Reply: JsonObject;
        Entry: JsonObject;
    begin
        Cleanup();
        Reply := Invoke('Bifrost Foundation');
        Assert.AreEqual('Success', Reply.GetText('status'), Format(Reply));
        Entry := Reply.GetObject('result');
        if Entry.Contains('statusSource') then
            Assert.AreNotEqual('app', Entry.GetText('statusSource'), 'Only the own app answers for itself');
        Assert.IsFalse(Format(Entry).Contains('ODBC.Source.List'), 'Other apps get no ODBC answer');
    end;

    local procedure RunWithLanguage(LanguageId: Integer; Stage: Integer)
    var
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Cleanup();
        Verify(Stage);
        Cleanup();
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure Verify(Stage: Integer)
    var
        Relay: Record "ODBC Relay Connection ori";
        Source: Record "ODBC Source ori";
        Reply: JsonObject;
        Entry: JsonObject;
        Steps: JsonArray;
        Notes: JsonArray;
        Token: JsonToken;
        FakeSecret: SecretText;
        FakeSecretText: Text;
    begin
        FakeSecretText := FakeSecretTok;
        FakeSecret := FakeSecretText;
        if Stage >= 1 then begin
            Relay.Init();
            Relay.Code := RelayCodeTok;
            Relay."Relay Namespace" := 'ns.servicebus.windows.net';
            Relay."Hybrid Connection Name" := 'hc1';
            Relay."SAS Key Name" := 'RootKey';
            Relay.Insert(true);
            SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, FakeSecret);
        end;
        if Stage >= 2 then begin
            Source.Init();
            Source.Code := SourceCodeTok;
            Source."Relay Connection Code" := RelayCodeTok;
            Source.Insert(true);
            if Stage = 2 then begin
                SecretMgt.SetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, FakeSecret);
                SecretMgt.SetEnvelopeKey(Source.SystemId, '0123456789abcdef');
            end;
        end;

        Reply := Invoke(AppNameTok);
        Assert.AreEqual('Success', Reply.GetText('status'), Format(Reply));
        Entry := Reply.GetObject('result');
        Assert.AreEqual('app', Entry.GetText('statusSource'), 'The app answered: ' + Format(Entry));
        Assert.AreEqual(Stage = 2, Entry.GetBoolean('ready'), 'Ready: ' + Format(Entry));
        Assert.IsTrue(Entry.GetText('nextStep') <> '', 'Next step is given');
        case Stage of
            0:
                Assert.IsTrue(Entry.GetText('nextStep').Contains('ODBC'), 'Relay step: ' + Entry.GetText('nextStep'));
            2:
                Assert.AreEqual('ODBC.Source.List', Entry.GetText('nextMessageType'), 'Ready next message type');
        end;

        Steps := Entry.GetArray('setupSteps');
        Assert.AreEqual(2, Steps.Count(), 'Two steps');
        Steps.Get(0, Token);
        Assert.AreEqual('RELAY', Token.AsObject().GetText('code'), 'Relay first');
        Assert.AreEqual(Stage >= 1, Token.AsObject().GetBoolean('completed'), 'Relay completed');
        Steps.Get(1, Token);
        Assert.AreEqual('SOURCE', Token.AsObject().GetText('code'), 'Source second');
        Assert.AreEqual(Stage = 2, Token.AsObject().GetBoolean('completed'), 'Source completed');
        Notes := Entry.GetArray('notes');
        Assert.IsTrue(Notes.Count() >= 1, 'Notes in detail');
        Assert.IsFalse(Format(Entry).ToLower().Contains('force'), 'Never suggests Force');
        if GlobalLanguage() = 1039 then
            Assert.IsTrue(Entry.GetText('nextStep').Contains('ODBC-') or Entry.GetText('nextStep').Contains('Kallaðu'), 'Icelandic text: ' + Entry.GetText('nextStep'));
    end;

    local procedure Invoke(Subject: Text[250]) Reply: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Request: BigText;
        Response: BigText;
        ResponseType: Text[100];
        TextResponse: Text;
        MessageId: Guid;
        ResponseTime: Duration;
        EmptyTaskId: Guid;
    begin
        Request.AddText('{}');
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Help.Apps.Get", Enum::"Message Version ori"::"1.0", Subject, '', 'application/json', Request, EmptyTaskId, GlobalLanguage(), MessageId, Response, ResponseType, ResponseTime);
        Response.GetSubText(TextResponse, 1);
        Assert.IsTrue(Reply.ReadFrom(TextResponse), 'Structured response');
    end;

    local procedure Cleanup()
    var
        Relay: Record "ODBC Relay Connection ori";
        Source: Record "ODBC Source ori";
    begin
        Source.DeleteAll(true);
        Relay.DeleteAll(true);
    end;
}
