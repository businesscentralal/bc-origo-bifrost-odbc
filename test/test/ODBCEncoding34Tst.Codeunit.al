namespace Origo.Bifrost.ODBC.Test;

using Microsoft.Sales.Document;
using System.TestLibraries.Utilities;

/// <summary>#34 scratch writer regression; live ODBC read-back remains a separate acceptance check.</summary>
codeunit 98153 "ODBC Encoding 34 Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    /// <summary>AC7 prerequisite: BC writes both encodings and cleanup removes the scratch data.</summary>
    [Test]
    procedure Scenario_AC07_WritersAndCleanup_1033()
    begin
        VerifyWriters(1033);
    end;

    /// <summary>AC7 prerequisite: the Icelandic session preserves the same text and cleanup.</summary>
    [Test]
    procedure Scenario_AC07_WritersAndCleanup_1039()
    begin
        VerifyWriters(1039);
    end;

    local procedure VerifyWriters(LanguageId: Integer)
    var
        Fixture: Record "ODBC Encoding Fixture ori";
        SalesHeader: Record "Sales Header";
        BlobFixture: Codeunit "ODBC Blob Fixture ori";
        Assert: Codeunit "Library Assert";
        Input: InStream;
        Actual: Text;
        Expected: Text;
        OriginalLanguage: Integer;
    begin
        // Assumption: these test-only identifiers are reserved for disposable CRONUS fixtures.
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        BlobFixture.Create();
        Expected := 'þ ð æ ö á é í ó ú ý Þ Ð Æ Ö Á É Í Ó Ú Ý';
        Fixture.Get('ZZT-ODBC34');
        Fixture.CalcFields("Windows Text", "MSDos Text");
        Fixture."Windows Text".CreateInStream(Input, TextEncoding::Windows);
        Input.ReadText(Actual);
        Assert.AreEqual(Expected, Actual, 'Windows text');
        Fixture."MSDos Text".CreateInStream(Input, TextEncoding::MSDos);
        Input.ReadText(Actual);
        Assert.AreEqual(Expected, Actual, 'MS-DOS text');
        SalesHeader.Get(SalesHeader."Document Type"::Order, 'ZZT-ODBC34');
        Assert.AreEqual(Expected + ' 😀', SalesHeader.GetWorkDescription(), 'UTF-8 Work Description');
        BlobFixture.Cleanup();
        Assert.IsFalse(Fixture.Get('ZZT-ODBC34'), 'Scratch BLOBs removed');
        Assert.IsFalse(SalesHeader.Get(SalesHeader."Document Type"::Order, 'ZZT-ODBC34'), 'Scratch order removed');
        GlobalLanguage(OriginalLanguage);
    end;
}
