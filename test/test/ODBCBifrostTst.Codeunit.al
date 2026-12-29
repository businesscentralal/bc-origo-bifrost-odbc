namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Tests that the ODBC setup (#75), the relay connections and the blob containers (#155) open from the Bifröst page, and only for users with an ODBC role.
/// </summary>
codeunit 98143 "ODBC Bifrost Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        BlobContainersOpened: Boolean;
        RelayConnectionsOpened: Boolean;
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

    /// <summary>#155 AC2: a user without an ODBC role does not see the three ODBC actions, in English.</summary>
    [Test]
    procedure Scenario_155_AC02_NoOdbcRole_English()
    begin
        VerifyNoOdbcRoleSeesNoAction(1033);
    end;

    /// <summary>#155 AC2: a user without an ODBC role does not see the three ODBC actions, in Icelandic.</summary>
    [Test]
    procedure Scenario_155_AC02_NoOdbcRole_Icelandic()
    begin
        VerifyNoOdbcRoleSeesNoAction(1039);
    end;

    /// <summary>#155 AC2: with BIFROST ODBCRead the relay connections and the blob containers open from the Bifröst page, in English.</summary>
    [Test]
    [HandlerFunctions('RelayConnectionsHandler,BlobContainersHandler')]
    procedure Scenario_155_AC02_NewActionsOpenPages_English()
    begin
        VerifyNewActionsOpenPages(1033);
    end;

    /// <summary>#155 AC2: with BIFROST ODBCRead the relay connections and the blob containers open from the Bifröst page, in Icelandic.</summary>
    [Test]
    [HandlerFunctions('RelayConnectionsHandler,BlobContainersHandler')]
    procedure Scenario_155_AC02_NewActionsOpenPages_Icelandic()
    begin
        VerifyNewActionsOpenPages(1039);
    end;

    local procedure VerifyNoOdbcRoleSeesNoAction(LanguageId: Integer)
    var
        BifrostPage: TestPage "Bifrost ori";
        PreviousLanguage: Integer;
    begin
        // [GIVEN] A user with a Business Central role and no ODBC role, in the session language
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        LowerPermissions.SetExactPermissionSet('D365 BASIC');

        // [WHEN] The Bifröst page is opened
        BifrostPage.OpenView();

        // [THEN] None of the three ODBC actions is there
        Assert.IsFalse(IsSetupShown(BifrostPage), 'ODBC setup should not be shown without an ODBC role.');
        Assert.IsFalse(IsRelayConnectionsShown(BifrostPage), 'ODBC relay connections should not be shown without an ODBC role.');
        Assert.IsFalse(IsBlobContainersShown(BifrostPage), 'ODBC blob containers should not be shown without an ODBC role.');
        BifrostPage.Close();

        // [WHEN] The user gets the ODBC read role and opens the page again
        LowerPermissions.AddPermissionSet('BIFROST ODBCRead ori');
        BifrostPage.OpenView();

        // [THEN] All three are there
        Assert.IsTrue(IsSetupShown(BifrostPage), 'ODBC setup should be shown with the ODBC read role.');
        Assert.IsTrue(IsRelayConnectionsShown(BifrostPage), 'ODBC relay connections should be shown with the ODBC read role.');
        Assert.IsTrue(IsBlobContainersShown(BifrostPage), 'ODBC blob containers should be shown with the ODBC read role.');
        BifrostPage.Close();
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure VerifyNewActionsOpenPages(LanguageId: Integer)
    var
        BifrostPage: TestPage "Bifrost ori";
        PreviousLanguage: Integer;
    begin
        // [GIVEN] A user with a Business Central role and the ODBC read role, on the Bifröst page in the session language
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        LowerPermissions.SetExactPermissionSet('D365 BASIC');
        LowerPermissions.AddPermissionSet('BIFROST ODBCRead ori');
        RelayConnectionsOpened := false;
        BlobContainersOpened := false;
        BifrostPage.OpenView();

        // [WHEN] The two actions are invoked
        BifrostPage.ODBCRelayConnections.Invoke();
        BifrostPage.ODBCBlobContainers.Invoke();

        // [THEN] Each opened its page
        Assert.IsTrue(RelayConnectionsOpened, 'The action should open the ODBC relay connections page.');
        Assert.IsTrue(BlobContainersOpened, 'The action should open the ODBC blob containers page.');
        BifrostPage.Close();
        GlobalLanguage(PreviousLanguage);
    end;

    // The platform leaves out an action that AccessByPermission removes, and a test page then raises an error for it.
    local procedure IsSetupShown(var BifrostPage: TestPage "Bifrost ori"): Boolean
    var
        IsShown: Boolean;
    begin
        exit(TrySetupVisible(BifrostPage, IsShown) and IsShown);
    end;

    local procedure IsRelayConnectionsShown(var BifrostPage: TestPage "Bifrost ori"): Boolean
    var
        IsShown: Boolean;
    begin
        exit(TryRelayConnectionsVisible(BifrostPage, IsShown) and IsShown);
    end;

    local procedure IsBlobContainersShown(var BifrostPage: TestPage "Bifrost ori"): Boolean
    var
        IsShown: Boolean;
    begin
        exit(TryBlobContainersVisible(BifrostPage, IsShown) and IsShown);
    end;

    [TryFunction]
    local procedure TrySetupVisible(var BifrostPage: TestPage "Bifrost ori"; var IsShown: Boolean)
    begin
        IsShown := BifrostPage.ODBCSetup.Visible();
    end;

    [TryFunction]
    local procedure TryRelayConnectionsVisible(var BifrostPage: TestPage "Bifrost ori"; var IsShown: Boolean)
    begin
        IsShown := BifrostPage.ODBCRelayConnections.Visible();
    end;

    [TryFunction]
    local procedure TryBlobContainersVisible(var BifrostPage: TestPage "Bifrost ori"; var IsShown: Boolean)
    begin
        IsShown := BifrostPage.ODBCBlobContainers.Visible();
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

    [PageHandler]
    procedure RelayConnectionsHandler(var ODBCRelayConnections: TestPage "ODBC Relay Connections ori")
    begin
        RelayConnectionsOpened := true;
        ODBCRelayConnections.Close();
    end;

    [PageHandler]
    procedure BlobContainersHandler(var ODBCBlobContainers: TestPage "ODBC Blob Containers ori")
    begin
        BlobContainersOpened := true;
        ODBCBlobContainers.Close();
    end;
}
