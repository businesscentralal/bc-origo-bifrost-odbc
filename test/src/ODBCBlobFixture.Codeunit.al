namespace Origo.Bifrost.ODBC.Test;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Document;
using System.Environment;
using System.Environment.Configuration;
using System.Text;
using System.Utilities;

/// <summary>Story #20: creates and removes only XODBCBLOB20 demo evidence through standard BC writers.</summary>
codeunit 98151 "ODBC Blob Fixture ori"
{
    Access = Internal;

    /// <summary>Creates a Record Link note, sales work description and PNG item picture in the current demo company.</summary>
    procedure Create()
    var
        SalesHeader: Record "Sales Header";
        Item: Record Item;
        Link: Record "Record Link";
        LinkMgt: Codeunit "Record Link Management";
        Base64: Codeunit "Base64 Convert";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        OutStr: OutStream;
    begin
        Cleanup();
        CreateEncodingFixture();
        SalesHeader.Init();
        SalesHeader."Document Type" := SalesHeader."Document Type"::Order;
        SalesHeader."No." := 'XODBCBLOB20';
        SalesHeader.Insert(false);
        SalesHeader.SetWorkDescription('XODBC work description: Halló Ísland!');
        Link.Init();
        Link."Record ID" := SalesHeader.RecordId();
        Link.Company := CopyStr(CompanyName(), 1, MaxStrLen(Link.Company));
        Link.Type := Link.Type::Note;
        Link.Description := 'XODBCBLOB20';
        Link.Created := CurrentDateTime();
        Link.Insert(true);
        LinkMgt.WriteNote(Link, 'XODBC note: Halló Ísland!');
        Link.Modify(true);
        Item.Init();
        Item."No." := 'XODBCBLOB20';
        Item.Description := 'XODBC BLOB demo evidence';
        Item.Insert(false);
        TempBlob.CreateOutStream(OutStr);
        Base64.FromBase64(PngTok, OutStr);
        TempBlob.CreateInStream(InStr);
        Item.Picture.ImportStream(InStr, 'XODBC BLOB PNG', 'image/png');
        Item.Modify(false);
    end;

    local procedure CreateEncodingFixture()
    var
        Fixture: Record "ODBC Encoding Fixture ori";
        SalesHeader: Record "Sales Header";
        OutStr: OutStream;
        Sample: Text;
    begin
        Sample := 'þ ð æ ö á é í ó ú ý Þ Ð Æ Ö Á É Í Ó Ú Ý';
        Fixture.Code := 'ZZT-ODBC34';
        Fixture."Windows Text".CreateOutStream(OutStr, TextEncoding::Windows);
        OutStr.WriteText(Sample);
        Fixture."MSDos Text".CreateOutStream(OutStr, TextEncoding::MSDos);
        OutStr.WriteText(Sample);
        Fixture.Insert();
        SalesHeader."Document Type" := SalesHeader."Document Type"::Order;
        SalesHeader."No." := 'ZZT-ODBC34';
        SalesHeader.Insert(false);
        SalesHeader.SetWorkDescription(Sample + ' 😀');
    end;

    /// <summary>Removes the named demo records and their media; never touches any other fixture.</summary>
    procedure Cleanup()
    var
        SalesHeader: Record "Sales Header";
        Item: Record Item;
        Link: Record "Record Link";
        Media: Record "Tenant Media";
        MediaId: Guid;
        Fixture: Record "ODBC Encoding Fixture ori";
    begin
        if Fixture.Get('ZZT-ODBC34') then
            Fixture.Delete();
        if SalesHeader.Get(SalesHeader."Document Type"::Order, 'ZZT-ODBC34') then
            SalesHeader.Delete(true);
        Link.SetRange(Description, 'XODBCBLOB20');
        Link.SetRange(Company, CompanyName());
        Link.DeleteAll(true);
        if Item.Get('XODBCBLOB20') then begin
            if Item.Picture.Count() > 0 then begin
                MediaId := Item.Picture.Item(1);
                Item.Picture.Remove(MediaId);
                Item.Modify(false);
            end;
            Item.Delete(true);
            if Media.Get(MediaId) then
                Media.Delete(true);
        end;
        if SalesHeader.Get(SalesHeader."Document Type"::Order, 'XODBCBLOB20') then
            SalesHeader.Delete(true);
    end;

    var
        PngTok: Label 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgaPj/HwAEggJ/59habAAAAABJRU5ErkJggg==', Locked = true;
}
