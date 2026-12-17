namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;

/// <summary>Issue #77: answers the blob read and delete in memory and records every blob name, so no storage call runs.</summary>
codeunit 98161 "ODBC Blob Seam Stub ori"
{
    EventSubscriberInstance = Manual;
    Access = Internal;

    var
        DownloadStatus: Integer;
        DeleteStatus: Integer;
        DownloadCode: Text;
        DeleteCode: Text;
        DownloadBody: Text;
        DownloadSucceeds: Boolean;
        DeleteSucceeds: Boolean;
        RaiseStorageError: Boolean;
        StorageErr: Label 'DO-NOT-ECHO https://private.invalid/account/container/%1?sig=fake-secret-85', Locked = true;
        DownloadedNames: List of [Text];
        DeletedNames: List of [Text];

    /// <summary>Sets what the stubbed storage answers.</summary>
    procedure Setup(NewDownloadBody: Text; NewDownloadSucceeds: Boolean; NewDeleteSucceeds: Boolean)
    begin
        Clear(DownloadStatus);
        Clear(DeleteStatus);
        Clear(DownloadCode);
        Clear(DeleteCode);
        DownloadBody := NewDownloadBody;
        DownloadSucceeds := NewDownloadSucceeds;
        DeleteSucceeds := NewDeleteSucceeds;
        Clear(DownloadedNames);
        Clear(DeletedNames);
        RaiseStorageError := false;
    end;

    /// <summary>Issue #89: leaves both calls unhandled and raises an AL error inside the storage try-function instead, as System Application would. The error text carries markers that must never reach a reply.</summary>
    procedure RaiseFromStorage()
    begin
        RaiseStorageError := true;
    end;

    /// <summary>Sets storage status and untrusted service codes for the two operations without network traffic.</summary>
    /// <param name="ReadStatus">Download status, -1 for no response, 0 when unknown.</param>
    /// <param name="ReadCode">Download header.</param>
    /// <param name="RemoveStatus">Delete status.</param>
    /// <param name="RemoveCode">Delete header.</param>
    procedure SetStatuses(ReadStatus: Integer; ReadCode: Text; RemoveStatus: Integer; RemoveCode: Text)
    begin
        DownloadStatus := ReadStatus;
        DownloadCode := ReadCode;
        DeleteStatus := RemoveStatus;
        DeleteCode := RemoveCode;
    end;

    procedure DownloadCount(): Integer
    begin
        exit(DownloadedNames.Count());
    end;

    procedure DeleteCount(): Integer
    begin
        exit(DeletedNames.Count());
    end;

    procedure DownloadedName(): Text
    begin
        exit(DownloadedNames.Get(1));
    end;

    procedure DeletedName(): Text
    begin
        exit(DeletedNames.Get(1));
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"ODBC Blob Transport ori", 'OnDownloadBlob', '', false, false)]
    local procedure OnDownload(BlobName: Text; var Body: Text; var Handled: Boolean; var Success: Boolean; var HttpStatus: Integer; var StorageCode: Text)
    begin
        DownloadedNames.Add(BlobName);
        if RaiseStorageError then
            exit;
        Body := DownloadBody;
        HttpStatus := DownloadStatus;
        StorageCode := DownloadCode;
        Success := DownloadSucceeds;
        Handled := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"ODBC Blob Transport ori", 'OnDeleteBlob', '', false, false)]
    local procedure OnDelete(BlobName: Text; var Handled: Boolean; var Success: Boolean; var HttpStatus: Integer; var StorageCode: Text)
    begin
        DeletedNames.Add(BlobName);
        if RaiseStorageError then
            exit;
        HttpStatus := DeleteStatus;
        StorageCode := DeleteCode;
        Success := DeleteSucceeds;
        Handled := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"ODBC Blob Transport ori", 'OnBeforeStorageCall', '', false, false)]
    local procedure OnBeforeStorageCall(BlobName: Text)
    begin
        if RaiseStorageError then
            Error(StorageErr, BlobName);
    end;
}
