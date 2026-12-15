namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost.ODBC;

/// <summary>Issue #77: answers the blob read and delete in memory and records every blob name, so no storage call runs.</summary>
codeunit 98161 "ODBC Blob Seam Stub ori"
{
    EventSubscriberInstance = Manual;
    Access = Internal;

    var
        DownloadBody: Text;
        DownloadSucceeds: Boolean;
        DeleteSucceeds: Boolean;
        DownloadedNames: List of [Text];
        DeletedNames: List of [Text];

    /// <summary>Sets what the stubbed storage answers.</summary>
    procedure Setup(NewDownloadBody: Text; NewDownloadSucceeds: Boolean; NewDeleteSucceeds: Boolean)
    begin
        DownloadBody := NewDownloadBody;
        DownloadSucceeds := NewDownloadSucceeds;
        DeleteSucceeds := NewDeleteSucceeds;
        Clear(DownloadedNames);
        Clear(DeletedNames);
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
    local procedure OnDownload(BlobName: Text; var Body: Text; var Handled: Boolean; var Success: Boolean)
    begin
        DownloadedNames.Add(BlobName);
        Body := DownloadBody;
        Success := DownloadSucceeds;
        Handled := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"ODBC Blob Transport ori", 'OnDeleteBlob', '', false, false)]
    local procedure OnDelete(BlobName: Text; var Handled: Boolean; var Success: Boolean)
    begin
        DeletedNames.Add(BlobName);
        Success := DeleteSucceeds;
        Handled := true;
    end;
}
