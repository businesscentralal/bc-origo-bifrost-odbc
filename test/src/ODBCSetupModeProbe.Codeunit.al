namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;

/// <summary>
/// Looks at the write policy and at Check mapping from inside a running message, where setup mode can be active.
/// It hooks on the telemetry event of ODBC.Source.Test and stores what it saw.
/// </summary>
codeunit 98179 "ODBC Setup Mode Probe ori"
{
    Access = Internal;
    EventSubscriberInstance = Manual;

    var
        MappingToCheck: Code[20];
        SeenActive: Boolean;
        Seen: Boolean;
        OpenTables: List of [Integer];
        CheckError: Text;
        PreviewAnswer: JsonObject;

    /// <summary>Sets the mapping that Check mapping is tried on.</summary>
    /// <param name="MappingCode">The mapping.</param>
    procedure SetMapping(MappingCode: Code[20])
    begin
        MappingToCheck := MappingCode;
    end;

    /// <summary>Returns what was seen.</summary>
    /// <param name="IsActive">Whether setup mode was active.</param>
    /// <param name="NotRestricted">Tables of this app that the write policy left open.</param>
    /// <param name="ErrorText">The refusal of Check mapping.</param>
    /// <returns>True when the event was raised.</returns>
    procedure GetResult(var IsActive: Boolean; var NotRestricted: List of [Integer]; var ErrorText: Text): Boolean
    begin
        IsActive := SeenActive;
        NotRestricted := OpenTables;
        ErrorText := CheckError;
        exit(Seen);
    end;

    /// <summary>The answer of ODBC.Write.Preview for the same mapping from inside the same message.</summary>
    /// <returns>The response.</returns>
    procedure GetPreviewAnswer(): JsonObject
    begin
        exit(PreviewAnswer);
    end;

    /// <summary>The tables that must stay closed for Data.Records.Set.</summary>
    /// <returns>The table numbers.</returns>
    procedure ProtectedTables() Tables: List of [Integer]
    begin
        Tables.Add(Database::"ODBC Write Mapping ori");
        Tables.Add(Database::"ODBC Write Mapping Field ori");
        Tables.Add(Database::"ODBC Write Run ori");
        Tables.Add(Database::"ODBC Write Batch ori");
        Tables.Add(Database::"ODBC Write Batch Record ori");
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"ODBC Client ori", 'OnCallCompleted', '', false, false)]
    local procedure Look(Dimensions: Dictionary of [Text, Text])
    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
        WritePolicy: Codeunit "Write Policy ori";
        TableNo: Integer;
    begin
        if Seen then
            exit;
        Seen := true;
        SeenActive := SetupMode.IsActive();
        foreach TableNo in ProtectedTables() do
            if not WritePolicy.IsRecordsSetTableWriteRestricted(TableNo) then
                OpenTables.Add(TableNo);
        if not TryCheck() then
            CheckError := GetLastErrorText();
        Preview();
    end;

    local procedure Preview()
    var
        TempArgument: Record "Message Argument ori" temporary;
        WritePreview: Codeunit "ODBC Write Preview ori";
        Request: JsonObject;
    begin
        Request.Add('mapping', MappingToCheck);
        TempArgument.Init();
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        WritePreview.Preview(TempArgument);
        PreviewAnswer := TempArgument.GetResponseJson();
    end;

    [TryFunction]
    local procedure TryCheck()
    var
        Mapping: Record "ODBC Write Mapping ori";
        MappingCheck: Codeunit "ODBC Mapping Check ori";
        Findings: List of [Text];
        Notes: List of [Text];
        DataTypes: Dictionary of [Integer, Text];
        NullFields: List of [Integer];
    begin
        Mapping.Get(MappingToCheck);
        MappingCheck.Check(Mapping, Findings, Notes, DataTypes, NullFields);
    end;
}
