namespace Origo.Bifrost.ODBC.Test;

using System.Reflection;
using System.TestLibraries.Utilities;

/// <summary>
/// Guards the Bifrost ODBC object ID range (issue #26, AC1): every object that the installed
/// Bifrost ODBC app declares must lie inside 73741260–73741299, the block allocated on the object
/// ID ranges artifact (Gunnar 03.12.2026, moved to the top of Public 6 on 04.12.2026). The check reads
/// the runtime object catalogue for every numbered object type (the same types as tools/check-object-ids.sh), and it runs in the
/// normal CI test suite without a separate workflow step.
/// </summary>
codeunit 98105 "ODBC Object Range Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        AppNameTok: Label 'Bifrost ODBC', Locked = true;
        AppIdNotFoundErr: Label 'The test app must depend on %1 for this test to resolve its app id.', Comment = '%1 = the app name', Locked = true;
        NumberedObjectTypesTok: Label 'Table|Report|Codeunit|XMLport|Page|Query|PageExtension|TableExtension|Enum|EnumExtension|PermissionSet|PermissionSetExtension|ReportExtension', Locked = true;
        OutsideRangeErr: Label '%1 %2 "%3" is outside the Bifrost ODBC range %4–%5.', Comment = '%1 = object type, %2 = object id, %3 = object name, %4 = range start, %5 = range end', Locked = true;

    /// <summary>Every object of the installed app lies inside the allocated range.</summary>
    [Test]
    procedure Scenario_AC1_AllAppObjectsInsideRange()
    var
        AppObject: Record AllObjWithCaption;
        FirstId: Integer;
        LastId: Integer;
    begin
        // [GIVEN] The installed Bifrost ODBC app and its allocated range
        FirstId := 73741260;
        LastId := 73741299;
        AppObject.SetRange("App ID", GetAppUnderTestId());
        // Interfaces and profiles carry no declared ID; the runtime gives interfaces a name hash.
        AppObject.SetFilter("Object Type", NumberedObjectTypesTok);

        // [WHEN] The runtime object catalogue is read for the app's numbered objects
        // [THEN] The app declares objects, and none lies outside the range
        Assert.IsFalse(AppObject.IsEmpty(), 'The object catalogue must list the objects of Bifrost ODBC.');
        AppObject.FindSet();
        repeat
            if (AppObject."Object ID" < FirstId) or (AppObject."Object ID" > LastId) then
                Assert.Fail(StrSubstNo(OutsideRangeErr, AppObject."Object Type", AppObject."Object ID", AppObject."Object Name", FirstId, LastId));
        until AppObject.Next() = 0;
    end;

    /// <summary>The range guard sees the newest renumbered object, so the filter is not vacuous.</summary>
    [Test]
    procedure Scenario_AC1_GuardSeesTopObject()
    var
        AppObject: Record AllObjWithCaption;
    begin
        // [GIVEN] The installed Bifrost ODBC app
        AppObject.SetRange("App ID", GetAppUnderTestId());

        // [WHEN] The catalogue is filtered to the last renumbered codeunit
        AppObject.SetRange("Object Type", AppObject."Object Type"::Codeunit);
        AppObject.SetRange("Object ID", 73741296);

        // [THEN] It is found under the app, which proves the app filter matches real objects
        Assert.IsFalse(AppObject.IsEmpty(), 'Codeunit 73741296 must belong to Bifrost ODBC.');
    end;

    local procedure GetAppUnderTestId() AppId: Guid
    var
        TestAppInfo: ModuleInfo;
        Dependency: ModuleDependencyInfo;
    begin
        NavApp.GetCurrentModuleInfo(TestAppInfo);
        foreach Dependency in TestAppInfo.Dependencies() do
            if Dependency.Name() = AppNameTok then
                AppId := Dependency.Id();
        if IsNullGuid(AppId) then
            Error(AppIdNotFoundErr, AppNameTok);
    end;
}
