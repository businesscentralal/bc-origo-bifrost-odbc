namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Tests that the ODBC setup is reachable from the Bifröst page (promoted under Setup, #75).
/// </summary>
codeunit 98143 "ODBC Bifrost Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        SourcesOpened: Boolean;

    /// <summary>The action exists, is visible and enabled on the Bifröst page, in English.</summary>
    [Test]
    procedure Scenario_AC03_ActionExists_English()
    begin
        VerifyActionExists(1033);
    end;

    /// <summary>The action exists, is visible and enabled on the Bifröst page, in Icelandic.</summary>
    [Test]
    procedure Scenario_AC03_ActionExists_Icelandic()
    begin
        VerifyActionExists(1039);
    end;

    /// <summary>Invoking the action opens the ODBC sources page, in English.</summary>
    [Test]
    [HandlerFunctions('SourcesHandler')]
    procedure Scenario_AC03_ActionOpensSetup_English()
    begin
        VerifyActionOpensSetup(1033);
    end;

    /// <summary>Invoking the action opens the ODBC sources page, in Icelandic.</summary>
    [Test]
    [HandlerFunctions('SourcesHandler')]
    procedure Scenario_AC03_ActionOpensSetup_Icelandic()
    begin
        VerifyActionOpensSetup(1039);
    end;

    /// <summary>#75 AC2: a user without the ODBC permission sets still cannot open the ODBC sources from the promoted action, in English.</summary>
    [Test]
    procedure Scenario_75_AC02_NoOdbcPermission_English()
    begin
        VerifyNoOdbcPermissionCannotOpen(1033);
    end;

    /// <summary>#75 AC2: a user without the ODBC permission sets still cannot open the ODBC sources from the promoted action, in Icelandic.</summary>
    [Test]
    procedure Scenario_75_AC02_NoOdbcPermission_Icelandic()
    begin
        VerifyNoOdbcPermissionCannotOpen(1039);
    end;

    local procedure VerifyNoOdbcPermissionCannotOpen(LanguageId: Integer)
    var
        PreviousLanguage: Integer;
    begin
        // [GIVEN] A user with only the Foundation read permission set, in the session language
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        SourcesOpened := false;
        LowerPermissions.SetExactPermissionSet('BIFROST Read ori');

        // [WHEN] The Bifröst page is opened and the ODBC setup action is invoked
        asserterror OpenBifrostAndInvokeOdbcSetup();

        // [THEN] A permission error stopped it and the ODBC sources page did not open
        Assert.ExpectedErrorCode('FormAbort:Permission');
        Assert.IsFalse(SourcesOpened, 'A user without ODBC permissions should not open the ODBC sources page.');
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure OpenBifrostAndInvokeOdbcSetup()
    var
        BifrostPage: TestPage "Bifrost ori";
    begin
        BifrostPage.OpenView();
        BifrostPage.ODBCSetup.Invoke();
        BifrostPage.Close();
    end;

    local procedure VerifyActionExists(LanguageId: Integer)
    var
        BifrostPage: TestPage "Bifrost ori";
        PreviousLanguage: Integer;
    begin
        // [GIVEN] The session language
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        LowerPermissions.AddPermissionSet('BIFROST ODBCRead ori');

        // [WHEN] The Bifröst page is opened
        BifrostPage.OpenView();

        // [THEN] The ODBC setup action is there
        Assert.IsTrue(BifrostPage.ODBCSetup.Visible(), 'ODBC setup action should be visible.');
        Assert.IsTrue(BifrostPage.ODBCSetup.Enabled(), 'ODBC setup action should be enabled.');
        BifrostPage.Close();
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure VerifyActionOpensSetup(LanguageId: Integer)
    var
        BifrostPage: TestPage "Bifrost ori";
        PreviousLanguage: Integer;
    begin
        // [GIVEN] The Bifröst page in the session language
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        LowerPermissions.AddPermissionSet('BIFROST ODBCRead ori');
        SourcesOpened := false;
        BifrostPage.OpenView();

        // [WHEN] The ODBC setup action is invoked
        BifrostPage.ODBCSetup.Invoke();

        // [THEN] The ODBC sources page opened
        Assert.IsTrue(SourcesOpened, 'The action should open the ODBC sources page.');
        BifrostPage.Close();
        GlobalLanguage(PreviousLanguage);
    end;

    [PageHandler]
    procedure SourcesHandler(var ODBCSources: TestPage "ODBC Sources ori")
    begin
        SourcesOpened := true;
        ODBCSources.Close();
    end;
}
