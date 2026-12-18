namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;
using System.TestLibraries.Utilities;

/// <summary>Issue #96: fixed metadata for actual relay reply handling, cleanup errors, privacy and consecutive calls in both languages. No HTTP runs.</summary>
codeunit 98166 "ODBC Telemetry 96 Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Client: Codeunit "ODBC Client ori";
        Mock: Codeunit "ODBC Mock Transport ori";
        OriginalLanguage: Integer;
        PointerTok: Label '{"queryFileId":"0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d"}', Locked = true;
        ReplyTok: Label '{"driverName":"XDATA-MARKER","dbmsName":"XDB","dbmsVersion":"1.0","columns":["id"],"rows":[{"id":1}],"objects":[]}', Locked = true;

    /// <summary>Blob metadata and privacy in LCID 1033.</summary>
    [Test]
    procedure Blob_1033()
    begin
        Initialize(1033);
        VerifyReply(true, true, true);
        Cleanup();
    end;

    /// <summary>Blob metadata and privacy in LCID 1039.</summary>
    [Test]
    procedure Blob_1039()
    begin
        Initialize(1039);
        VerifyReply(true, true, true);
        Cleanup();
    end;

    /// <summary>Inline metadata and privacy in LCID 1033.</summary>
    [Test]
    procedure Inline_1033()
    begin
        Initialize(1033);
        VerifyReply(false, true, true);
        Cleanup();
    end;

    /// <summary>Inline metadata and privacy in LCID 1039.</summary>
    [Test]
    procedure Inline_1039()
    begin
        Initialize(1039);
        VerifyReply(false, true, true);
        Cleanup();
    end;

    /// <summary>DeleteFailure metadata and privacy in LCID 1033.</summary>
    [Test]
    procedure DeleteFailure_1033()
    begin
        Initialize(1033);
        VerifyReply(true, true, false);
        Cleanup();
    end;

    /// <summary>DeleteFailure metadata and privacy in LCID 1039.</summary>
    [Test]
    procedure DeleteFailure_1039()
    begin
        Initialize(1039);
        VerifyReply(true, true, false);
        Cleanup();
    end;

    /// <summary>ReadFailure metadata and privacy in LCID 1033.</summary>
    [Test]
    procedure ReadFailure_1033()
    begin
        Initialize(1033);
        VerifyReply(true, false, true);
        Cleanup();
    end;

    /// <summary>ReadFailure metadata and privacy in LCID 1039.</summary>
    [Test]
    procedure ReadFailure_1039()
    begin
        Initialize(1039);
        VerifyReply(true, false, true);
        Cleanup();
    end;

    /// <summary>Reset metadata and privacy in LCID 1033.</summary>
    [Test]
    procedure Reset_1033()
    begin
        Initialize(1033);
        VerifyReset();
        Cleanup();
    end;

    /// <summary>Reset metadata and privacy in LCID 1039.</summary>
    [Test]
    procedure Reset_1039()
    begin
        Initialize(1039);
        VerifyReset();
        Cleanup();
    end;

    /// <summary>A refused pointer makes no storage call and never becomes a dimension in LCID 1033.</summary>
    [Test]
    procedure InvalidPointer_1033()
    begin
        Initialize(1033);
        VerifyInvalidPointer();
        Cleanup();
    end;

    /// <summary>Cleanup failure remains visible when the download also fails in LCID 1033.</summary>
    [Test]
    procedure BothFailures_1033()
    begin
        Initialize(1033);
        VerifyReply(true, false, false);
        Cleanup();
    end;

    /// <summary>A refused pointer makes no storage call and never becomes a dimension in LCID 1039.</summary>
    [Test]
    procedure InvalidPointer_1039()
    begin
        Initialize(1039);
        VerifyInvalidPointer();
        Cleanup();
    end;

    /// <summary>Cleanup failure remains visible when the download also fails in LCID 1039.</summary>
    [Test]
    procedure BothFailures_1039()
    begin
        Initialize(1039);
        VerifyReply(true, false, false);
        Cleanup();
    end;

    local procedure VerifyInvalidPointer()
    var
        Stub: Codeunit "ODBC Blob Seam Stub ori";
    begin
        Stub.Setup(ReplyTok, true, true);
        BindSubscription(Stub);
        Mock.SetRelayReply('{"queryFileId":"https://private.invalid/response-0a1b2c3d"}');
        Assert.IsFalse(TryRunOperation(1), 'The invalid request refuses the call');
        UnbindSubscription(Stub);
        AssertDimensions('blob', 'none');
        Assert.AreEqual(0, Stub.DownloadCount(), 'Invalid pointer never reaches storage');
        Assert.AreEqual(0, Stub.DeleteCount(), 'No deletion claimed for an invalid pointer');
    end;

    local procedure VerifyReply(Blob: Boolean; DownloadSucceeds: Boolean; DeleteSucceeds: Boolean)
    var
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Operation: Integer;
        Transport: Text;
        CleanupResult: Text;
    begin
        Transport := 'inline';
        CleanupResult := 'none';
        if Blob then begin
            Transport := 'blob';
            CleanupResult := 'deleted';
            if not DeleteSucceeds then
                CleanupResult := 'failed';
        end;
        for Operation := 1 to 3 do begin
            Mock.Reset();
            Stub.Setup(ReplyTok, DownloadSucceeds, DeleteSucceeds);
            BindSubscription(Stub);
            if Blob then
                Mock.SetRelayReply(PointerTok)
            else
                Mock.SetRelayReply(ReplyTok);
            if Blob and (not DownloadSucceeds or not DeleteSucceeds) then
                Assert.IsFalse(TryRunOperation(Operation), 'The failed Blob operation refuses the call')
            else
                RunOperation(Operation);
            UnbindSubscription(Stub);
            AssertDimensions(Transport, CleanupResult);
            if Blob then
                Assert.AreEqual(1, Stub.DeleteCount(), 'Cleanup also runs after a failed download')
            else
                Assert.AreEqual(0, Stub.DeleteCount(), 'A linked Blob container does not imply Blob transport or deletion');
        end;
    end;

    local procedure VerifyReset()
    var
        Source: Record "ODBC Source ori";
    begin
        VerifyReply(true, true, false);
        VerifyReply(false, true, true);
        VerifyReply(true, true, true);
        Mock.Reset();
        Source.Get('XODBC96');
        Source.Blocked := true;
        Source.Modify();
        Assert.IsFalse(TryRunOperation(1), 'The invalid request refuses the call');
        AssertDimensions('inline', 'none');
    end;

    [TryFunction]
    local procedure TryRunOperation(Operation: Integer)
    begin
        RunOperation(Operation);
    end;

    local procedure RunOperation(Operation: Integer)
    var
        Reader: Codeunit "ODBC Reader ori";
        Parameters: JsonArray;
        Objects: JsonArray;
        DriverName: Text;
        DbmsName: Text;
        DbmsVersion: Text;
    begin
        case Operation of
            1:
                begin
                    Client.TestConnection('XODBC96', DriverName, DbmsName, DbmsVersion);
                    Assert.AreEqual('XDATA-MARKER', DriverName, 'Public identity unchanged');
                end;
            2:
                begin
                    Client.Query('XODBC96', 'SELECT id FROM XDATA', Parameters, Reader);
                    Assert.AreEqual(1, Reader.RowCount(), 'Public row count unchanged');
                end;
            3:
                begin
                    Client.GetSchema('XODBC96', '', Objects);
                    Assert.AreEqual(0, Objects.Count(), 'Public schema unchanged');
                end;
        end;
    end;

    local procedure AssertDimensions(Transport: Text; CleanupResult: Text)
    var
        Dimensions: Dictionary of [Text, Text];
        Name: Text;
        Value: Text;
    begin
        Assert.AreEqual(1, Mock.GetTelemetry(Dimensions), 'Exactly one OnCallCompleted dictionary, also passed to ODBC-0001');
        Assert.AreEqual(7, Dimensions.Count(), 'Exactly the seven approved metadata dimensions');
        Assert.AreEqual(Transport, Dimensions.Get('responseTransport'), 'Actual reply transport');
        Assert.AreEqual(CleanupResult, Dimensions.Get('blobCleanup'), 'Cleanup outcome');
        foreach Name in Dimensions.Keys() do begin
            Assert.IsTrue(Name in ['sourceCode', 'operation', 'rowCount', 'durationMs', 'outcome', 'responseTransport', 'blobCleanup', 'failureStage', 'failureHttpStatus'], 'Only approved dimension names');
            Value := Dimensions.Get(Name);
            Assert.IsFalse(Value.Contains('0a1b2c3d'), 'No file ID');
            Assert.IsFalse(Value.Contains('response-'), 'No blob name');
            Assert.IsFalse(Value.Contains('https:'), 'No URL');
            Assert.IsFalse(Value.Contains('SELECT'), 'No SQL');
            Assert.IsFalse(Value.Contains('XDATA-MARKER'), 'No result data');
            Assert.IsFalse(Value.Contains('fake-secret-96'), 'No credentials');
        end;
    end;

    local procedure Initialize(LanguageId: Integer)
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        FakeSecret: SecretText;
        FakeText: Text;
    begin
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Mock.Reset();
        Relay.Code := 'XODBC96';
        Relay."Relay Namespace" := 'unit.invalid';
        Relay."Hybrid Connection Name" := 'mock';
        Relay."SAS Key Name" := 'mock';
        Relay.Insert(true);
        FakeText := 'fake-secret-96';
        FakeSecret := FakeText;
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, FakeSecret);
        Source.Code := 'XODBC96';
        Source."Relay Connection Code" := Relay.Code;
        Source.Transport := Source.Transport::Mock;
        Source."Row Cap" := 2;
        Source."Timeout (s)" := 10;
        Source.Insert(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, 'MDEyMzQ1Njc4OWFiY2RlZg==');
        SecretMgt.SetSecret(Source.SystemId, Enum::"ODBC Secret Kind ori"::ConnectionString, FakeSecret);
    end;

    local procedure Cleanup()
    var
        Source: Record "ODBC Source ori";
        Relay: Record "ODBC Relay Connection ori";
    begin
        Source.Get('XODBC96');
        Source.Delete(true);
        Relay.Get('XODBC96');
        Relay.Delete(true);
        Mock.Reset();
        GlobalLanguage(OriginalLanguage);
    end;
}
