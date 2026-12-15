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
        BlobErr: Label 'The ODBC blob transfer failed. Check the container configuration.', Locked = true;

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
