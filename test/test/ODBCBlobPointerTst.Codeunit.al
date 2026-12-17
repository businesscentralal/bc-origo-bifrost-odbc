namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;
using System.TestLibraries.Utilities;

/// <summary>Issue #77: the agent's lowercase queryFileId is read and deleted as response-GUID; other pointer forms are refused before any storage call.</summary>
codeunit 98162 "ODBC Blob Pointer Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        LowerIdLbl: Label '0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d', Locked = true;
        UpperIdLbl: Label '0A1B2C3D-4E5F-4A6B-8C7D-9E0F1A2B3C4D', Locked = true;
        ExpectedNameLbl: Label 'response-0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d', Locked = true;
        BodyLbl: Label '{"columns":[]}', Locked = true;
        BlobErr: Label 'The ODBC blob transfer failed.', Locked = true;
        TransportEnLbl: Label 'The ODBC relay request failed.', Locked = true;
        TransportIsLbl: Label 'ODBC relay-beiðni mistókst', Locked = true;
        CleanupEnLbl: Label 'temporary blob cleanup failed', Locked = true;
        CleanupIsLbl: Label 'hreinsun tímabundinna blob-gagna mistókst', Locked = true;
        IdentityLbl: Label '{"driverName":"Mock Driver","dbmsName":"MockDB","dbmsVersion":"1.0"}', Locked = true;

    /// <summary>AC1: lowercase, uppercase, and one matching brace pair all normalize to response- plus the lowercase GUID.</summary>
    [Test]
    procedure Scenario_AC1_AcceptedFormsNormalize()
    var
        Blob: Codeunit "ODBC Blob Transport ori";
        Name: Text;
    begin
        Assert.IsTrue(Blob.TryGetResponseBlobName(LowerIdLbl, Name), 'lowercase');
        Assert.AreEqual(ExpectedNameLbl, Name, 'lowercase name');
        Assert.IsTrue(Blob.TryGetResponseBlobName(UpperIdLbl, Name), 'uppercase');
        Assert.AreEqual(ExpectedNameLbl, Name, 'uppercase name');
        Assert.IsTrue(Blob.TryGetResponseBlobName('{' + UpperIdLbl + '}', Name), 'braced');
        Assert.AreEqual(ExpectedNameLbl, Name, 'braced name');
    end;

    /// <summary>AC2: everything else is refused with an empty name.</summary>
    [Test]
    procedure Scenario_AC2_InvalidFormsRefused()
    var
        Blob: Codeunit "ODBC Blob Transport ori";
        Name: Text;
        Bad: Text;
    begin
        foreach Bad in InvalidPointers() do begin
            Assert.IsFalse(Blob.TryGetResponseBlobName(Bad, Name), 'refused: ' + Bad);
            Assert.AreEqual('', Name, 'empty name: ' + Bad);
        end;
    end;

    /// <summary>AC1: Download reads response-GUID once with the lowercase pointer the agent returns.</summary>
    [Test]
    procedure Scenario_AC1_DownloadReadsResponseBlob()
    var
        Blob: Codeunit "ODBC Blob Transport ori";
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Body: Text;
    begin
        Stub.Setup(BodyLbl, true, true);
        BindSubscription(Stub);
        Blob.Download(LowerIdLbl, Body);
        UnbindSubscription(Stub);
        Assert.AreEqual(BodyLbl, Body, 'body');
        Assert.AreEqual(1, Stub.DownloadCount(), 'one read');
        Assert.AreEqual(ExpectedNameLbl, Stub.DownloadedName(), 'blob name');
    end;

    /// <summary>AC2: an invalid pointer fails Download and makes no storage request.</summary>
    [Test]
    procedure Scenario_AC2_InvalidPointerNoBlobCall()
    var
        Blob: Codeunit "ODBC Blob Transport ori";
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Body: Text;
        Bad: Text;
    begin
        Stub.Setup(BodyLbl, true, true);
        BindSubscription(Stub);
        foreach Bad in InvalidPointers() do begin
            asserterror Blob.Download(Bad, Body);
            Assert.ExpectedError(BlobErr);
            Assert.IsTrue(Blob.TryDelete(Bad), 'delete of an invalid pointer is a silent no-op');
        end;
        UnbindSubscription(Stub);
        Assert.AreEqual(0, Stub.DownloadCount(), 'no read');
        Assert.AreEqual(0, Stub.DeleteCount(), 'no delete');
    end;

    /// <summary>AC3: TryDelete removes response-GUID, and a storage failure is reported.</summary>
    [Test]
    procedure Scenario_AC3_DeleteUsesResponseName()
    var
        Blob: Codeunit "ODBC Blob Transport ori";
        Stub: Codeunit "ODBC Blob Seam Stub ori";
    begin
        Stub.Setup(BodyLbl, true, true);
        BindSubscription(Stub);
        Assert.IsTrue(Blob.TryDelete(UpperIdLbl), 'delete ok');
        UnbindSubscription(Stub);
        Assert.AreEqual(1, Stub.DeleteCount(), 'one delete');
        Assert.AreEqual(ExpectedNameLbl, Stub.DeletedName(), 'blob name');

        Stub.Setup(BodyLbl, true, false);
        BindSubscription(Stub);
        Assert.IsFalse(Blob.TryDelete(LowerIdLbl), 'delete failure reported');
        UnbindSubscription(Stub);
        Assert.AreEqual(1, Stub.DeleteCount(), 'attempted once');
    end;

    /// <summary>AC3: a failed download does not stop the cleanup of the valid pointer; both calls are made.</summary>
    [Test]
    procedure Scenario_AC3_DownloadFailureStillDeletes()
    var
        Blob: Codeunit "ODBC Blob Transport ori";
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Body: Text;
    begin
        Stub.Setup('', false, true);
        BindSubscription(Stub);
        asserterror Blob.Download(LowerIdLbl, Body);
        Assert.ExpectedError(BlobErr);
        Assert.IsTrue(Blob.TryDelete(LowerIdLbl), 'cleanup ok');
        UnbindSubscription(Stub);
        Assert.AreEqual(1, Stub.DownloadCount(), 'read attempted');
        Assert.AreEqual(1, Stub.DeleteCount(), 'delete attempted');
        Assert.AreEqual(ExpectedNameLbl, Stub.DeletedName(), 'blob name');
    end;

    /// <summary>AC1: the production response handler resolves a lowercase queryFileId through Blob, returns the blob body and deletes the response blob (1033 and 1039).</summary>
    [Test]
    procedure Scenario_AC1_ReplyPointerResolvedAndDeleted()
    var
        Relay: Codeunit "ODBC Relay Transport ori";
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Response: JsonObject;
        LanguageId: Integer;
        OriginalLanguage: Integer;
    begin
        OriginalLanguage := GlobalLanguage();
        foreach LanguageId in Languages() do begin
            GlobalLanguage(LanguageId);
            Clear(Response);
            Stub.Setup(IdentityLbl, true, true);
            BindSubscription(Stub);
            Relay.ProcessReply(BlobSource(), PointerReply(LowerIdLbl), Response);
            UnbindSubscription(Stub);
            Assert.AreEqual('Mock Driver', Response.GetText('driverName'), 'driver from blob body');
            Assert.IsFalse(Response.Contains('queryFileId'), 'pointer replaced by the blob body');
            Assert.AreEqual(1, Stub.DownloadCount(), 'one read');
            Assert.AreEqual(ExpectedNameLbl, Stub.DownloadedName(), 'read name');
            Assert.AreEqual(1, Stub.DeleteCount(), 'one delete');
            Assert.AreEqual(ExpectedNameLbl, Stub.DeletedName(), 'delete name');
        end;
        GlobalLanguage(OriginalLanguage);
    end;

    /// <summary>AC3: a failed or unparsable blob read still deletes the response blob and the transport error is raised (1033 and 1039).</summary>
    [Test]
    procedure Scenario_AC3_ResponseFailureDeletesAndRaisesTransportError()
    var
        Relay: Codeunit "ODBC Relay Transport ori";
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Response: JsonObject;
        LanguageId: Integer;
        OriginalLanguage: Integer;
        Variant: Integer;
    begin
        OriginalLanguage := GlobalLanguage();
        foreach LanguageId in Languages() do begin
            GlobalLanguage(LanguageId);
            for Variant := 1 to 2 do begin
                if Variant = 1 then
                    Stub.Setup('', false, true)
                else
                    Stub.Setup('not json', true, true);
                BindSubscription(Stub);
                asserterror Relay.ProcessReply(BlobSource(), PointerReply(UpperIdLbl), Response);
                UnbindSubscription(Stub);
                if Variant = 1 then
                    AssertStorageError(LanguageId)
                else
                    AssertTransportError(LanguageId);
                Assert.AreEqual(1, Stub.DownloadCount(), 'read attempted');
                Assert.AreEqual(1, Stub.DeleteCount(), 'delete attempted after failed handling');
                Assert.AreEqual(ExpectedNameLbl, Stub.DeletedName(), 'delete name');
            end;
        end;
        GlobalLanguage(OriginalLanguage);
    end;

    /// <summary>AC3: when handling and deletion both fail the transport error wins over the cleanup error (1033 and 1039).</summary>
    [Test]
    procedure Scenario_AC3_TransportErrorWinsOverCleanupError()
    var
        Relay: Codeunit "ODBC Relay Transport ori";
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Response: JsonObject;
        LanguageId: Integer;
        OriginalLanguage: Integer;
    begin
        OriginalLanguage := GlobalLanguage();
        foreach LanguageId in Languages() do begin
            GlobalLanguage(LanguageId);
            Stub.Setup('', false, false);
            BindSubscription(Stub);
            asserterror Relay.ProcessReply(BlobSource(), PointerReply(LowerIdLbl), Response);
            UnbindSubscription(Stub);
            AssertStorageError(LanguageId);
            Assert.IsFalse(GetLastErrorText().Contains(CleanupEnLbl) or GetLastErrorText().Contains(CleanupIsLbl), 'cleanup error does not replace the transport error');
            Assert.AreEqual(1, Stub.DeleteCount(), 'delete attempted');
        end;
        GlobalLanguage(OriginalLanguage);
    end;

    /// <summary>AC3: a handled response followed by a failed deletion raises the cleanup error (1033 and 1039).</summary>
    [Test]
    procedure Scenario_AC3_HandledResponseDeleteFailureRaisesCleanupError()
    var
        Relay: Codeunit "ODBC Relay Transport ori";
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Response: JsonObject;
        LanguageId: Integer;
        OriginalLanguage: Integer;
    begin
        OriginalLanguage := GlobalLanguage();
        foreach LanguageId in Languages() do begin
            GlobalLanguage(LanguageId);
            Stub.Setup(IdentityLbl, true, false);
            BindSubscription(Stub);
            asserterror Relay.ProcessReply(BlobSource(), PointerReply(LowerIdLbl), Response);
            UnbindSubscription(Stub);
            AssertStorageError(LanguageId);
            Assert.AreEqual(1, Stub.DownloadCount(), 'read once');
            Assert.AreEqual(1, Stub.DeleteCount(), 'delete attempted');
        end;
        GlobalLanguage(OriginalLanguage);
    end;

    /// <summary>AC2: an invalid pointer or a pointer without a blob container fails with the transport error and makes no storage call (1033 and 1039).</summary>
    [Test]
    procedure Scenario_AC2_ReplyInvalidPointerNoBlobCall()
    var
        NoBlobSource: Record "ODBC Source ori";
        Relay: Codeunit "ODBC Relay Transport ori";
        Stub: Codeunit "ODBC Blob Seam Stub ori";
        Response: JsonObject;
        LanguageId: Integer;
        OriginalLanguage: Integer;
        Bad: Text;
    begin
        OriginalLanguage := GlobalLanguage();
        foreach LanguageId in Languages() do begin
            GlobalLanguage(LanguageId);
            Stub.Setup(IdentityLbl, true, true);
            BindSubscription(Stub);
            foreach Bad in InvalidPointers() do begin
                asserterror Relay.ProcessReply(BlobSource(), PointerReply(Bad), Response);
                AssertTransportError(LanguageId);
            end;
            asserterror Relay.ProcessReply(NoBlobSource, PointerReply(LowerIdLbl), Response);
            AssertTransportError(LanguageId);
            UnbindSubscription(Stub);
            Assert.AreEqual(0, Stub.DownloadCount(), 'no read');
            Assert.AreEqual(0, Stub.DeleteCount(), 'no delete');
        end;
        GlobalLanguage(OriginalLanguage);
    end;

    local procedure Languages() Result: List of [Integer]
    begin
        Result.Add(1033);
        Result.Add(1039);
    end;

    local procedure BlobSource() Source: Record "ODBC Source ori"
    begin
        Source."Blob Container Code" := 'XBLOB';
    end;

    local procedure PointerReply(Pointer: Text): Text
    var
        Reply: JsonObject;
        Json: Text;
    begin
        Reply.Add('queryFileId', Pointer);
        Reply.WriteTo(Json);
        exit(Json);
    end;

    local procedure AssertStorageError(LanguageId: Integer)
    begin
        if LanguageId = 1039 then
            Assert.ExpectedError('ODBC blob-flutningur mistókst.')
        else
            Assert.ExpectedError(BlobErr);
    end;

    local procedure AssertTransportError(LanguageId: Integer)
    begin
        if LanguageId = 1039 then
            Assert.ExpectedError(TransportIsLbl)
        else
            Assert.ExpectedError(TransportEnLbl);
    end;

    local procedure InvalidPointers() Bad: List of [Text]
    begin
        Bad.Add('0a1b2c3d4e5f4a6b8c7d9e0f1a2b3c4d');
        Bad.Add('{' + LowerIdLbl);
        Bad.Add(LowerIdLbl + '}');
        Bad.Add('{{' + LowerIdLbl + '}}');
        Bad.Add('(' + LowerIdLbl + ')');
        Bad.Add(' ' + LowerIdLbl);
        Bad.Add(LowerIdLbl + ' ');
        Bad.Add('response-' + LowerIdLbl);
        Bad.Add('https://x.blob.core.windows.net/c/' + LowerIdLbl);
        Bad.Add('../' + LowerIdLbl);
        Bad.Add('0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4g');
        Bad.Add('0a1b2c3d-4e5f-4a6b-8c7d9-e0f1a2b3c4d');
        Bad.Add('0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4');
        Bad.Add('-a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d');
        Bad.Add('');
    end;
}
