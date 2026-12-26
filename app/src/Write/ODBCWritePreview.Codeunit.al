namespace Origo.Bifrost.ODBC;

using Origo.Bifrost;
using System.Reflection;

/// <summary>
/// ODBC.WriteMapping.List and ODBC.Write.Preview. Neither calls the other database. Preview changes no business data,
/// mapping or setup; it stores only its own run row and the IDs of the records that a later run would send.
/// </summary>
codeunit 73741295 "ODBC Write Preview ori"
{
    Access = Internal;
    InherentPermissions = X;

    var
        NoPermissionErr: Label 'You do not have permission to use ODBC write mappings.', Comment = 'is-IS=Þú hefur ekki heimild til að nota ODBC-skrifvarpanir.';
        NoPermissionNextTxt: Label 'Ask an administrator to assign the permission set BIFROST ODBCWrt ori.', Comment = 'is-IS=Biddu kerfisstjóra um að úthluta heimildasafninu BIFROST ODBCWrt ori.';
        UnknownParameterErr: Label 'The parameter %1 is not accepted. A write takes a released mapping only, never SQL, a table name or a column name.', Comment = '%1 = parameter name; is-IS=Færibreytan %1 er ekki leyfð. Skrif taka aðeins útgefna vörpun, aldrei SQL, töfluheiti eða dálkheiti.';
        UnknownParameterNextTxt: Label 'Remove the parameter. See the help of this message type for the parameters.', Comment = 'is-IS=Fjarlægðu færibreytuna. Sjá færibreyturnar í hjálp þessarar skeytategundar.';
        MappingRequiredErr: Label 'Specify mapping as the code of a released write mapping, at most 20 characters.', Comment = 'is-IS=Tilgreindu mapping sem kóða útgefinnar skrifvörpunar, mest 20 stafi.';
        MappingMissingErr: Label 'The write mapping does not exist.', Comment = 'is-IS=Skrifvörpunin er ekki til.';
        MappingNextTxt: Label 'Use ODBC.WriteMapping.List and choose a released mapping.', Comment = 'is-IS=Notaðu ODBC.WriteMapping.List og veldu útgefna vörpun.';
        NotReleasedErr: Label 'The write mapping is not released.', Comment = 'is-IS=Skrifvörpunin hefur ekki verið gefin út.';
        NotReleasedNextTxt: Label 'Ask an ODBC administrator to run Check mapping and Release.', Comment = 'is-IS=Biddu ODBC-kerfisstjóra um að keyra Athuga vörpun og Gefa út.';
        SourceNotUsableErr: Label 'The source of the mapping is missing, blocked or not a write source.', Comment = 'is-IS=Uppsprettu vörpunarinnar vantar, hún er lokuð eða er ekki skrifuppspretta.';
        SourceNextTxt: Label 'Ask an ODBC administrator to correct the source and release the mapping again.', Comment = 'is-IS=Biddu ODBC-kerfisstjóra um að lagfæra uppsprettuna og gefa vörpunina út aftur.';
        SetupModeErr: Label 'A write cannot be previewed while Bifrost setup mode is active.', Comment = 'is-IS=Ekki er hægt að forskoða skrif meðan uppsetningarhamur Bifröst er virkur.';
        SetupModeNextTxt: Label 'End setup mode and preview again.', Comment = 'is-IS=Ljúktu uppsetningarham og forskoðaðu aftur.';
        NotCompleteErr: Label 'The mapping no longer fits its source table.', Comment = 'is-IS=Vörpunin passar ekki lengur við upprunatöfluna.';
        FilterTypeErr: Label 'Specify filter as a text in the form WHERE(Field=FILTER(value)), at most 2,048 characters.', Comment = 'is-IS=Tilgreindu filter sem texta á forminu WHERE(Reitur=FILTER(gildi)), mest 2.048 stafi.';
        FilterSortErr: Label 'filter cannot hold a sort clause (SORTING or ORDER).', Comment = 'is-IS=filter má ekki innihalda röðun (SORTING eða ORDER).';
        FilterNotAllowedErr: Label 'filter can only use fields that the mapping marks as filterable. The field %1 is not one of them.', Comment = '%1 = field caption; is-IS=filter má aðeins nota reiti sem vörpunin merkir afmarkanlega. Reiturinn %1 er ekki einn þeirra.';
        FilterNextTxt: Label 'Use WHERE with filterable fields only. ODBC.WriteMapping.List shows which fields are filterable.', Comment = 'is-IS=Notaðu WHERE með afmarkanlegum reitum eingöngu. ODBC.WriteMapping.List sýnir hvaða reitir eru afmarkanlegir.';
        ReadRefusedErr: Label 'You may not read all of what the mapping or the filter uses: %1', Comment = '%1 = reasons; is-IS=Þú mátt ekki lesa allt sem vörpunin eða afmörkunin notar: %1';
        ReadRefusedNextTxt: Label 'Ask an administrator for read access, or use a mapping without those fields.', Comment = 'is-IS=Biddu kerfisstjóra um lesaðgang, eða notaðu vörpun án þessara reita.';
        SystemIdsTypeErr: Label 'Specify systemIds as a JSON array of record ID strings.', Comment = 'is-IS=Tilgreindu systemIds sem JSON-fylki af færslukennum sem strengjum.';
        SystemIdTwiceErr: Label 'systemIds holds the same record ID more than once.', Comment = 'is-IS=systemIds inniheldur sama færslukenni oftar en einu sinni.';
        SystemIdOutsideErr: Label 'At least one ID in systemIds is not a record that the mapping and the filter select.', Comment = 'is-IS=Að minnsta kosti eitt kenni í systemIds er ekki færsla sem vörpunin og afmörkunin velja.';
        SystemIdsNextTxt: Label 'Send each record ID once, as a string, and only for records inside the mapping filter and filter.', Comment = 'is-IS=Sendu hvert færslukenni einu sinni, sem streng, og aðeins fyrir færslur innan afmörkunar vörpunarinnar og filter.';
        RowCapErr: Label 'The selection has %1 records and the row cap of the mapping is %2.', Comment = '%1 = number of records, %2 = row cap; is-IS=Valið er %1 færslur og línuhámark vörpunarinnar er %2.';
        RowCapNextTxt: Label 'Narrow the selection with filter or systemIds.', Comment = 'is-IS=Þrengdu valið með filter eða systemIds.';
        MappingKeyTok: Label 'mapping', Locked = true;
        FilterKeyTok: Label 'filter', Locked = true;
        SystemIdsKeyTok: Label 'systemIds', Locked = true;

    /// <summary>Answers ODBC.WriteMapping.List.</summary>
    /// <param name="Argument">Request and response envelope.</param>
    internal procedure List(var Argument: Record "Message Argument ori")
    var
        Mapping: Record "ODBC Write Mapping ori";
        Request: JsonObject;
        Response: JsonObject;
        Mappings: JsonArray;
        NoParameters: List of [Text];
    begin
        Request := Argument.GetRequestJson();
        if not CheckRequest(Argument, NoParameters, Request) then
            exit;
        Mapping.SetRange(Status, Mapping.Status::Released);
        if Mapping.FindSet() then
            repeat
                Mappings.Add(Describe(Mapping));
            until Mapping.Next() = 0;
        Response.Add('status', 'Success');
        Response.Add('mappings', Mappings);
        Respond(Argument, Response);
    end;

    /// <summary>Answers ODBC.Write.Preview.</summary>
    /// <param name="Argument">Request and response envelope.</param>
    internal procedure Preview(var Argument: Record "Message Argument ori")
    var
        Mapping: Record "ODBC Write Mapping ori";
        Source: Record "ODBC Source ori";
        SetupMode: Codeunit "Bifrost Setup Mode ori";
        SourceRef: RecordRef;
        Request: JsonObject;
        Allowed: List of [Text];
        SelectedIds: List of [Guid];
        CallerFilter: Text;
    begin
        Allowed.Add(MappingKeyTok);
        Allowed.Add(FilterKeyTok);
        Allowed.Add(SystemIdsKeyTok);
        Request := Argument.GetRequestJson();
        if not CheckRequest(Argument, Allowed, Request) then
            exit;
        // In setup mode Foundation opens some data for reading, so its read check would prove nothing.
        if SetupMode.IsActive() then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, '', SetupModeErr, SetupModeNextTxt);
            exit;
        end;
        if not FindMapping(Argument, Request, Mapping, Source) then
            exit;
        if not OpenSelection(Argument, Request, Mapping, SourceRef, CallerFilter) then
            exit;
        if not SelectRecords(Argument, Request, Mapping, SourceRef, SelectedIds) then
            exit;
        Store(Argument, Mapping, Source, CallerFilter, SelectedIds);
    end;

    /// <summary>
    /// Opens the source table of a mapping with the mapping filter and the caller's filter, after checking that the current
    /// user may read all they use. It answers the refusal itself.
    /// </summary>
    /// <param name="Argument">Request and response envelope.</param>
    /// <param name="Request">May hold filter.</param>
    /// <param name="Mapping">The released mapping.</param>
    /// <param name="SourceRef">The filtered source table.</param>
    /// <param name="CallerFilter">The filter as the caller wrote it.</param>
    /// <returns>False when the call is refused.</returns>
    internal procedure OpenSelection(var Argument: Record "Message Argument ori"; Request: JsonObject; Mapping: Record "ODBC Write Mapping ori"; var SourceRef: RecordRef; var CallerFilter: Text): Boolean
    var
        MappingCheck: Codeunit "ODBC Mapping Check ori";
    begin
        SourceRef.Open(Mapping."Source Table ID");
        // The mapping filter and the caller's filter sit in separate filter groups, so the caller can only narrow.
        SourceRef.FilterGroup(10);
        if Mapping."Table Filter" <> '' then
            if not MappingCheck.IsUsableFilter(SourceRef, Mapping."Table Filter") then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, MappingKeyTok, NotCompleteErr, NotReleasedNextTxt);
                exit(false);
            end;
        SourceRef.FilterGroup(0);
        if not ApplyCallerFilter(Argument, Request, Mapping, SourceRef, CallerFilter) then
            exit(false);
        // Before any record is counted or read.
        if not CheckReadAccess(Argument, Mapping, SourceRef) then
            exit(false);
        SourceRef.FilterGroup(11);
        SourceRef.SetPermissionFilter();
        SourceRef.FilterGroup(0);
        exit(true);
    end;

    /// <summary>Why the current user may not read all that a mapping and a stored filter use.</summary>
    /// <param name="Mapping">The mapping.</param>
    /// <param name="CallerFilter">The stored filter of a run.</param>
    /// <param name="CodeName">The error code of the refusal.</param>
    /// <param name="NextStep">The next step of the refusal.</param>
    /// <returns>Empty when the user may read all of it.</returns>
    internal procedure GetReadRefusal(Mapping: Record "ODBC Write Mapping ori"; CallerFilter: Text; var CodeName: Text; var NextStep: Text): Text
    var
        TempArgument: Record "Message Argument ori" temporary;
        SourceRef: RecordRef;
        Request: JsonObject;
        Response: JsonObject;
        AppliedFilter: Text;
        Token: JsonToken;
    begin
        TempArgument.Init();
        TempArgument.Insert();
        if CallerFilter <> '' then
            Request.Add(FilterKeyTok, CallerFilter);
        if OpenSelection(TempArgument, Request, Mapping, SourceRef, AppliedFilter) then
            exit('');
        Response := TempArgument.GetResponseJson();
        if Response.Get('code', Token) then
            CodeName := Token.AsValue().AsText();
        if Response.Get('nextStep', Token) then
            NextStep := Token.AsValue().AsText();
        if Response.Get('error', Token) then
            exit(Token.AsValue().AsText());
        exit(NotCompleteErr);
    end;

    /// <summary>Refuses a user without the write set and every parameter that is not accepted.</summary>
    /// <param name="Argument">Request and response envelope.</param>
    /// <param name="Allowed">The accepted parameter names.</param>
    /// <param name="Request">The request.</param>
    /// <returns>False when the call is refused.</returns>
    internal procedure CheckRequest(var Argument: Record "Message Argument ori"; Allowed: List of [Text]; Request: JsonObject): Boolean
    var
        WriteMapping: Record "ODBC Write Mapping ori";
        WriteRun: Record "ODBC Write Run ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
        ParameterName: Text;
    begin
        // The filter can hold business values, so the stored request is redacted. Foundation still needs the parameter names.
        Argument.RedactRequestData();
        Argument.SetRequestJson(Request);
        // The write set has no delete permission on the run tables, so WritePermission is false for it. A user who can read
        // but not insert (BIFROST ODBCAdm ori alone) is stopped by Business Central when the preview is stored.
        if not (WriteMapping.ReadPermission() and WriteRun.ReadPermission() and BatchRecord.ReadPermission()) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PermissionDenied, '', NoPermissionErr, NoPermissionNextTxt);
            exit(false);
        end;
        // Refused before any work: Foundation checks parameter names only after execution.
        foreach ParameterName in Request.Keys() do
            if not Allowed.Contains(ParameterName) then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, ParameterName, StrSubstNo(UnknownParameterErr, ParameterName), UnknownParameterNextTxt);
                exit(false);
            end;
        exit(true);
    end;

    local procedure Describe(Mapping: Record "ODBC Write Mapping ori") Result: JsonObject
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        AllObj: Record AllObjWithCaption;
        Source: Record "ODBC Source ori";
        SourceRef: RecordRef;
        Columns: JsonArray;
        Column: JsonObject;
        TableName: Text;
    begin
        AllObj.SetRange("Object Type", AllObj."Object Type"::Table);
        AllObj.SetRange("Object ID", Mapping."Source Table ID");
        if AllObj.FindFirst() then begin
            TableName := AllObj."Object Name";
            SourceRef.Open(Mapping."Source Table ID");
        end;
        MappingField.SetRange("Mapping Code", Mapping.Code);
        if MappingField.FindSet() then
            repeat
                Clear(Column);
                Column.Add('fieldNo', MappingField."Field No.");
                if TableName <> '' then
                    if SourceRef.FieldExist(MappingField."Field No.") then
                        Column.Add('fieldName', SourceRef.Field(MappingField."Field No.").Name());
                Column.Add('column', MappingField."External Column");
                Column.Add('key', MappingField."Key");
                Column.Add('filterable', MappingField.Filterable);
                Columns.Add(Column);
            until MappingField.Next() = 0;
        Result.Add('code', Mapping.Code);
        Result.Add('description', Mapping.Description);
        Result.Add('sourceTableId', Mapping."Source Table ID");
        Result.Add('sourceTableName', TableName);
        // The text of the filter is not shown: it can hold values of a field that the caller may not read.
        Result.Add('hasFilter', Mapping."Table Filter" <> '');
        Result.Add('externalSchema', Mapping."External Schema");
        Result.Add('externalTable', Mapping."External Table");
        Result.Add('columns', Columns);
        Result.Add('rowCap', RowCap(Mapping));
        Result.Add('rowsPerBatch', Mapping."Rows per Batch");
        Result.Add('version', Mapping.Version);
        Result.Add('writesEnabled', Source.Get(Mapping."ODBC Source Code") and Source."Writes Enabled");
    end;

    local procedure FindMapping(var Argument: Record "Message Argument ori"; Request: JsonObject; var Mapping: Record "ODBC Write Mapping ori"; var Source: Record "ODBC Source ori"): Boolean
    var
        Token: JsonToken;
        MappingCode: Text;
    begin
        if not Request.Get('mapping', Token) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::MissingParameter, MappingKeyTok, MappingRequiredErr, MappingNextTxt);
            exit(false);
        end;
        if not ReadString(Token, MappingCode) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameterFormat, MappingKeyTok, MappingRequiredErr, MappingNextTxt);
            exit(false);
        end;
        if (MappingCode = '') or (StrLen(MappingCode) > MaxStrLen(Mapping.Code)) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, MappingKeyTok, MappingRequiredErr, MappingNextTxt);
            exit(false);
        end;
        if not Mapping.Get(MappingCode) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::RecordNotFound, MappingKeyTok, MappingMissingErr, MappingNextTxt);
            exit(false);
        end;
        if Mapping.Status <> Mapping.Status::Released then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, MappingKeyTok, NotReleasedErr, NotReleasedNextTxt);
            exit(false);
        end;
        // Writes may be switched off: the answer says so, and a run refuses then.
        if not Source.Get(Mapping."ODBC Source Code") then
            Clear(Source);
        if (Source.Code = '') or Source.Blocked or (Source.Purpose <> Source.Purpose::Write) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::PreconditionFailed, MappingKeyTok, SourceNotUsableErr, SourceNextTxt);
            exit(false);
        end;
        exit(true);
    end;

    // Foundation checks the view under the name tableView, so it gets an argument of its own and the answer names filter.
    local procedure ApplyCallerFilter(var Argument: Record "Message Argument ori"; Request: JsonObject; Mapping: Record "ODBC Write Mapping ori"; var SourceRef: RecordRef; var CallerFilter: Text): Boolean
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        TempViewArgument: Record "Message Argument ori" temporary;
        ViewRequest: JsonObject;
        Token: JsonToken;
        FieldIndex: Integer;
        Filtered: Boolean;
        Applied: Boolean;
    begin
        CallerFilter := '';
        if not Request.Get('filter', Token) then
            exit(true);
        if not ReadString(Token, CallerFilter) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameterFormat, FilterKeyTok, FilterTypeErr, FilterNextTxt);
            exit(false);
        end;
        if CallerFilter = '' then
            exit(true);
        if StrLen(CallerFilter) > 2048 then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, FilterKeyTok, FilterTypeErr, FilterNextTxt);
            exit(false);
        end;
        if HasSortClause(CallerFilter) then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, FilterKeyTok, FilterSortErr, FilterNextTxt);
            exit(false);
        end;
        ViewRequest.Add('tableView', CallerFilter);
        TempViewArgument.Init();
        TempViewArgument.Insert();
        if not TryApplyView(TempViewArgument, ViewRequest, SourceRef, Applied) then begin
            ClearLastError();
            Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, FilterKeyTok, FilterTypeErr, FilterNextTxt);
            exit(false);
        end;
        if not Applied then begin
            RelayViewRefusal(Argument, TempViewArgument.GetResponseJson());
            exit(false);
        end;
        // A text that SetView reads as no filter at all would select more than the caller asked for.
        for FieldIndex := 1 to SourceRef.FieldCount() do
            if SourceRef.FieldIndex(FieldIndex).GetFilter() <> '' then begin
                Filtered := true;
                if not (MappingField.Get(Mapping.Code, SourceRef.FieldIndex(FieldIndex).Number()) and MappingField.Filterable) then begin
                    Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, FilterKeyTok, StrSubstNo(FilterNotAllowedErr, SourceRef.FieldIndex(FieldIndex).Caption()), FilterNextTxt);
                    exit(false);
                end;
            end;
        if not Filtered then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, FilterKeyTok, FilterTypeErr, FilterNextTxt);
            exit(false);
        end;
        exit(true);
    end;

    [TryFunction]
    local procedure TryApplyView(var TempViewArgument: Record "Message Argument ori" temporary; ViewRequest: JsonObject; var SourceRef: RecordRef; var Applied: Boolean)
    begin
        Applied := TempViewArgument.ApplyTableView(ViewRequest, SourceRef);
    end;

    local procedure RelayViewRefusal(var Argument: Record "Message Argument ori"; Problem: JsonObject)
    var
        ErrorCode: Enum "Bifrost Error Code ori";
        Message: Text;
        NextStep: Text;
        Token: JsonToken;
    begin
        ErrorCode := ErrorCode::InvalidParameter;
        if Problem.Get('code', Token) then
            if Enum::"Bifrost Error Code ori".Names().Contains(Token.AsValue().AsText()) then
                ErrorCode := Enum::"Bifrost Error Code ori".FromInteger(
                    Enum::"Bifrost Error Code ori".Ordinals().Get(Enum::"Bifrost Error Code ori".Names().IndexOf(Token.AsValue().AsText())));
        if Problem.Get('error', Token) then
            Message := Token.AsValue().AsText().Replace('tableView', FilterKeyTok);
        NextStep := FilterNextTxt;
        if Problem.Get('nextStep', Token) then
            NextStep := Token.AsValue().AsText().Replace('tableView', FilterKeyTok);
        Refuse(Argument, ErrorCode, FilterKeyTok, Message, NextStep);
    end;

    // Quoted names and values are removed first, so that a value such as 'ORDER(1)' is not read as a sort clause.
    local procedure HasSortClause(View: Text): Boolean
    var
        Bare: TextBuilder;
        Quote: Char;
        Index: Integer;
        Stripped: Text;
    begin
        Quote := 0;
        for Index := 1 to StrLen(View) do
            if Quote <> 0 then begin
                if View[Index] = Quote then
                    Quote := 0;
            end else
                if View[Index] in ['''', '"'] then
                    Quote := View[Index]
                else
                    if View[Index] <> ' ' then
                        Bare.Append(Format(View[Index]));
        Stripped := UpperCase(Bare.ToText());
        exit(Stripped.StartsWith('SORTING(') or Stripped.StartsWith('ORDER(') or Stripped.Contains(')SORTING(') or Stripped.Contains(')ORDER('));
    end;

    local procedure CheckReadAccess(var Argument: Record "Message Argument ori"; Mapping: Record "ODBC Write Mapping ori"; var SourceRef: RecordRef): Boolean
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        ReadPolicy: Codeunit "Read Policy ori";
        FieldReasons: Dictionary of [Integer, Text];
        FieldNos: List of [Integer];
        Reasons: List of [Text];
        TableReason: Text;
        Reason: Text;
        Group: Integer;
        FieldIndex: Integer;
        FieldNo: Integer;
    begin
        MappingField.SetRange("Mapping Code", Mapping.Code);
        if MappingField.FindSet() then
            repeat
                FieldNos.Add(MappingField."Field No.");
            until MappingField.Next() = 0;
        foreach Group in GroupsInUse() do begin
            SourceRef.FilterGroup(Group);
            for FieldIndex := 1 to SourceRef.FieldCount() do
                if SourceRef.FieldIndex(FieldIndex).GetFilter() <> '' then
                    if not FieldNos.Contains(SourceRef.FieldIndex(FieldIndex).Number()) then
                        FieldNos.Add(SourceRef.FieldIndex(FieldIndex).Number());
        end;
        SourceRef.FilterGroup(0);
        if ReadPolicy.CheckRead(Mapping."Source Table ID", FieldNos, TableReason, FieldReasons) then
            exit(true);
        if TableReason <> '' then
            Reasons.Add(TableReason);
        foreach FieldNo in FieldReasons.Keys() do
            Reasons.Add(FieldReasons.Get(FieldNo));
        foreach Reason in Reasons do
            if TableReason = '' then
                TableReason := Reason
            else
                if TableReason <> Reason then
                    TableReason += ' ' + Reason;
        Refuse(Argument, Enum::"Bifrost Error Code ori"::PermissionDenied, '', StrSubstNo(ReadRefusedErr, TableReason), ReadRefusedNextTxt);
        exit(false);
    end;

    local procedure GroupsInUse() Groups: List of [Integer]
    begin
        Groups.Add(0);
        Groups.Add(10);
    end;

    // The records come back in the order of the primary key of the source table.
    local procedure SelectRecords(var Argument: Record "Message Argument ori"; Request: JsonObject; Mapping: Record "ODBC Write Mapping ori"; var SourceRef: RecordRef; var SelectedIds: List of [Guid]): Boolean
    var
        Token: JsonToken;
        Selected: Integer;
    begin
        if Request.Get('systemIds', Token) then begin
            if not MarkRequested(Argument, Token, Mapping, SourceRef, Selected) then
                exit(false);
            if Selected = 0 then
                exit(true);
            SourceRef.MarkedOnly(true);
        end else begin
            Selected := SourceRef.Count();
            if not WithinCap(Argument, Selected, Mapping, FilterKeyTok) then
                exit(false);
        end;
        SourceRef.AddLoadFields(SourceRef.SystemIdNo());
        if SourceRef.FindSet() then
            repeat
                SelectedIds.Add(SourceRef.Field(SourceRef.SystemIdNo()).Value());
            until SourceRef.Next() = 0;
        exit(true);
    end;

    local procedure MarkRequested(var Argument: Record "Message Argument ori"; Token: JsonToken; Mapping: Record "ODBC Write Mapping ori"; var SourceRef: RecordRef; var Selected: Integer): Boolean
    var
        Requested: List of [Guid];
        Item: JsonToken;
        ItemText: Text;
        SystemId: Guid;
    begin
        if not Token.IsArray() then begin
            Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameterFormat, SystemIdsKeyTok, SystemIdsTypeErr, SystemIdsNextTxt);
            exit(false);
        end;
        // Every ID is a lookup of its own, so the length is checked first.
        Selected := Token.AsArray().Count();
        if not WithinCap(Argument, Selected, Mapping, SystemIdsKeyTok) then
            exit(false);
        foreach Item in Token.AsArray() do begin
            Clear(SystemId);
            if ReadString(Item, ItemText) then
                if not Evaluate(SystemId, ItemText) then
                    Clear(SystemId);
            if IsNullGuid(SystemId) then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameterFormat, SystemIdsKeyTok, SystemIdsTypeErr, SystemIdsNextTxt);
                exit(false);
            end;
            if Requested.Contains(SystemId) then begin
                Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, SystemIdsKeyTok, SystemIdTwiceErr, SystemIdsNextTxt);
                exit(false);
            end;
            Requested.Add(SystemId);
        end;
        foreach SystemId in Requested do begin
            SourceRef.FilterGroup(12);
            SourceRef.Field(SourceRef.SystemIdNo()).SetRange(SystemId);
            SourceRef.FilterGroup(0);
            if not SourceRef.FindFirst() then begin
                // One text for a missing record and for a record outside the filters.
                Refuse(Argument, Enum::"Bifrost Error Code ori"::InvalidParameter, SystemIdsKeyTok, SystemIdOutsideErr, SystemIdsNextTxt);
                exit(false);
            end;
            SourceRef.Mark(true);
        end;
        SourceRef.FilterGroup(12);
        SourceRef.Field(SourceRef.SystemIdNo()).SetRange();
        SourceRef.FilterGroup(0);
        exit(true);
    end;

    local procedure WithinCap(var Argument: Record "Message Argument ori"; Selected: Integer; Mapping: Record "ODBC Write Mapping ori"; Parameter: Text): Boolean
    begin
        if Selected <= RowCap(Mapping) then
            exit(true);
        Refuse(Argument, Enum::"Bifrost Error Code ori"::LimitExceeded, Parameter, StrSubstNo(RowCapErr, Selected, RowCap(Mapping)), RowCapNextTxt);
        exit(false);
    end;

    /// <summary>The row cap of a mapping.</summary>
    /// <param name="Mapping">The mapping.</param>
    /// <returns>1 to 1,000.</returns>
    internal procedure RowCap(Mapping: Record "ODBC Write Mapping ori"): Integer
    begin
        if (Mapping."Row Cap" < 1) or (Mapping."Row Cap" > 1000) then
            exit(1000);
        exit(Mapping."Row Cap");
    end;

    // Leaves out what the builder of a run would refuse, stores the rest and answers.
    local procedure Store(var Argument: Record "Message Argument ori"; Mapping: Record "ODBC Write Mapping ori"; Source: Record "ODBC Source ori"; CallerFilter: Text; SelectedIds: List of [Guid])
    var
        Batches: Codeunit "ODBC Write Batches ori";
        Ledger: Codeunit "ODBC Write Ledger ori";
        Refused: Dictionary of [Guid, List of [Text]];
        ReasonCounts: Dictionary of [Text, Integer];
        SendableIds: List of [Guid];
        SystemId: Guid;
        PreviewId: Guid;
        ReasonText: Text;
        LeftOut: JsonArray;
        LeftOutReasons: JsonArray;
        Entry: JsonObject;
        Reasons: JsonArray;
        Response: JsonObject;
    begin
        Batches.Check(Mapping, SelectedIds, Refused);
        foreach SystemId in SelectedIds do
            if not Refused.ContainsKey(SystemId) then
                SendableIds.Add(SystemId)
            else begin
                Clear(Reasons);
                foreach ReasonText in Refused.Get(SystemId) do begin
                    Reasons.Add(ReasonText);
                    if ReasonCounts.ContainsKey(ReasonText) then
                        ReasonCounts.Set(ReasonText, ReasonCounts.Get(ReasonText) + 1)
                    else
                        ReasonCounts.Add(ReasonText, 1);
                end;
                if LeftOut.Count() < 50 then begin
                    Clear(Entry);
                    Entry.Add('systemId', GuidText(SystemId));
                    Entry.Add('reasons', Reasons.Clone());
                    LeftOut.Add(Entry);
                end;
            end;
        foreach ReasonText in ReasonCounts.Keys() do begin
            Clear(Entry);
            Entry.Add('reason', ReasonText);
            Entry.Add('count', ReasonCounts.Get(ReasonText));
            LeftOutReasons.Add(Entry);
        end;
        PreviewId := CreateGuid();
        // The builder of a run accepts what is counted here, and gives the number of batches.
        Batches.Build(Mapping.Code, PreviewId, SendableIds);
        Response.Add('status', 'Success');
        Response.Add('previewId', GuidText(PreviewId));
        Response.Add('mapping', Mapping.Code);
        Response.Add('mappingVersion', Mapping.Version);
        Response.Add('rowCount', SendableIds.Count());
        Response.Add('batchCount', Batches.Count());
        Response.Add('leftOutCount', Refused.Count());
        Response.Add('leftOutReasons', LeftOutReasons);
        Response.Add('leftOut', LeftOut);
        Response.Add('sample', Sample(Mapping, SendableIds));
        Response.Add('writesEnabled', Source."Writes Enabled");
        Ledger.CreatePreview(PreviewId, Mapping, Source, CopyStr(CallerFilter, 1, 2048), SendableIds);
        Respond(Argument, Response);
    end;

    // The first five records, with the values in the form a run sends them. They are answered and never stored.
    local procedure Sample(Mapping: Record "ODBC Write Mapping ori"; SendableIds: List of [Guid]) Rows: JsonArray
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        Batches: Codeunit "ODBC Write Batches ori";
        Refused: Dictionary of [Guid, List of [Text]];
        SampleIds: List of [Guid];
        Values: JsonArray;
        Columns: JsonObject;
        Row: JsonObject;
        Value: JsonToken;
        Index: Integer;
        ColumnIndex: Integer;
    begin
        for Index := 1 to SendableIds.Count() do
            if Index <= 5 then
                SampleIds.Add(SendableIds.Get(Index));
        Batches.Check(Mapping, SampleIds, Refused);
        MappingField.SetRange("Mapping Code", Mapping.Code);
        for Index := 1 to SampleIds.Count() do begin
            Batches.GetRowValues(Index, Values);
            Clear(Columns);
            Clear(Row);
            ColumnIndex := 0;
            if MappingField.FindSet() then
                repeat
                    Values.Get(ColumnIndex, Value);
                    Columns.Add(MappingField."External Column", Value.Clone());
                    ColumnIndex += 1;
                until MappingField.Next() = 0;
            Row.Add('systemId', GuidText(SampleIds.Get(Index)));
            Row.Add('values', Columns);
            Rows.Add(Row);
        end;
    end;

    local procedure GuidText(Value: Guid): Text
    begin
        exit(LowerCase(DelChr(Format(Value, 0, 4), '=', '{}')));
    end;

    local procedure ReadString(Token: JsonToken; var Value: Text): Boolean
    var
        Serialized: Text;
    begin
        if not Token.IsValue() then
            exit(false);
        Token.WriteTo(Serialized);
        if CopyStr(Serialized, 1, 1) <> '"' then
            exit(false);
        Value := Token.AsValue().AsText();
        exit(true);
    end;

    local procedure Respond(var Argument: Record "Message Argument ori"; Response: JsonObject)
    begin
        Argument.SetResponseJson(Response);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    local procedure Refuse(var Argument: Record "Message Argument ori"; ErrorCode: Enum "Bifrost Error Code ori"; Parameter: Text; Message: Text; NextStep: Text)
    begin
        Argument.RespondWithError(ErrorCode, Message, Parameter, '', '', NextStep);
    end;
}
