namespace Origo.Bifrost.ODBC;

/// <summary>Stores and exports source detection without credentials or connection details.</summary>
codeunit 73741296 "ODBC Database Info ori"
{
    Access = Internal;

    /// <summary>Returns the persisted source identity with invariant enum names.</summary>
    /// <param name="Source">Configured source.</param>
    /// <returns>Detected identity, or Unknown before the first probe.</returns>
    procedure Export(Source: Record "ODBC Source ori") Result: JsonObject
    var
        Companies: JsonArray;
        Input: InStream;
        CompanyJson: Text;
    begin
        Source.CalcFields(Companies);
        if Source.Companies.HasValue() then begin
            Source.Companies.CreateInStream(Input, TextEncoding::UTF8);
            Input.ReadText(CompanyJson);
            Companies.ReadFrom(CompanyJson);
        end;
        Result.Add('databaseKind', Source."Database Kind".Names().Get(Source."Database Kind".Ordinals().IndexOf(Source."Database Kind".AsInteger())));
        Result.Add('navDatabase', Source."Database Kind" in [Source."Database Kind"::NAV, Source."Database Kind"::BC]);
        Result.Add('collation', Source.Collation);
        Result.Add('codePage', Source."Code Page");
        Result.Add('platformVersion', Source."Platform Version");
        Result.Add('databaseRole', Source."Database Role".Names().Get(Source."Database Role".Ordinals().IndexOf(Source."Database Role".AsInteger())));
        Result.Add('companies', Companies);
        if Source."Detected At" <> 0DT then
            Result.Add('detectedAt', Source."Detected At");
    end;

    /// <summary>Validates probe metadata before it can be persisted outside the guarded call.</summary>
    /// <param name="Info">Redacted agent identity.</param>
    procedure Validate(Info: JsonObject)
    var
        Company: JsonToken;
        Value: Text;
        Token: JsonToken;
    begin
        Value := Info.GetText('databaseKind');
        if not (Value in ['Other', 'NAV', 'BC']) then
            Error(InvalidProbeErr);
        // Local SQL Agent 1.0.53 omits navDatabase. Derive it from databaseKind.
        // A present boolean that disagrees with the kind is still invalid.
        if not NavFlagIsAbsentOrMatching(Info, Value in ['NAV', 'BC']) then
            Error(InvalidProbeErr);
        Value := Info.GetText('collation');
        Value := Info.GetText('platformVersion');
        if (Info.GetInteger('codePage') < 0) or (Info.GetInteger('codePage') > 65535) then
            Error(InvalidProbeErr);
        if not (Info.GetText('databaseRole') in ['Single', 'Tenant', 'Application']) then
            Error(InvalidProbeErr);
        if Info.Get('detectedAt', Token) then
            if not Token.AsValue().IsNull() then
                if Token.AsValue().AsDateTime() = 0DT then
                    Error(InvalidProbeErr);
        foreach Company in Info.GetArray('companies') do
            Value := Company.AsValue().AsText();
    end;

    /// <summary>Stores a successful, redacted probe; older-agent responses leave the cache unchanged.</summary>
    /// <param name="Source">Source to refresh.</param>
    /// <param name="Info">Agent metadata.</param>
    [InherentPermissions(PermissionObjectType::TableData, Database::"ODBC Source ori", 'M', InherentPermissionsScope::Both)]
    procedure Store(var Source: Record "ODBC Source ori"; Info: JsonObject)
    var
        Companies: JsonArray;
        Output: OutStream;
        CompanyJson: Text;
        DetectedToken: JsonToken;
    begin
        Validate(Info);
        // Fresh probes omit detectedAt. Cached echoes carry the AL timestamp and
        // must never overwrite a newer cache or undo connection invalidation.
        if Info.Get('detectedAt', DetectedToken) then
            if not DetectedToken.AsValue().IsNull() then
                exit;
        if not Info.Contains('databaseKind') then
            exit;
        case Info.GetText('databaseKind') of
            'Other': Source."Database Kind" := Source."Database Kind"::Other;
            'NAV': Source."Database Kind" := Source."Database Kind"::NAV;
            'BC': Source."Database Kind" := Source."Database Kind"::BC;
            else exit;
        end;
        Source.Collation := CopyStr(Info.GetText('collation'), 1, MaxStrLen(Source.Collation));
        Source."Code Page" := Info.GetInteger('codePage');
        Source."Platform Version" := CopyStr(Info.GetText('platformVersion'), 1, MaxStrLen(Source."Platform Version"));
        case Info.GetText('databaseRole') of
            'Tenant': Source."Database Role" := Source."Database Role"::Tenant;
            'Application': Source."Database Role" := Source."Database Role"::Application;
            else Source."Database Role" := Source."Database Role"::Single;
        end;
        Companies := Info.GetArray('companies');
        Companies.WriteTo(CompanyJson);
        Clear(Source.Companies);
        Source.Companies.CreateOutStream(Output, TextEncoding::UTF8);
        Output.WriteText(CompanyJson);
        Source."Detected At" := CurrentDateTime();
        Source.Modify();
    end;

    local procedure NavFlagIsAbsentOrMatching(Info: JsonObject; ExpectedNav: Boolean): Boolean
    var
        Flag: JsonToken;
        IsNav: Boolean;
    begin
        if not Info.Get('navDatabase', Flag) then
            exit(true);
        if not Flag.IsValue() then
            exit(false);
        if Flag.AsValue().IsNull() then
            exit(true);
        if not TryReadBoolean(Flag, IsNav) then
            exit(false);
        exit(IsNav = ExpectedNav);
    end;

    [TryFunction]
    local procedure TryReadBoolean(Flag: JsonToken; var IsNav: Boolean)
    begin
        IsNav := Flag.AsValue().AsBoolean();
    end;

    var
        InvalidProbeErr: Label 'The ODBC agent returned invalid database detection metadata.', Comment = 'is-IS=ODBC-miðlarinn skilaði ógildum lýsigögnum um greiningu gagnagrunns.';
}
