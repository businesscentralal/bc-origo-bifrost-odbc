namespace Origo.Bifrost.ODBC;

using System.Utilities;

/// <summary>
/// Turns the records of one run into batches: the statement and the parameters of each. It checks every record before the
/// first batch exists, sends nothing and stores nothing.
/// </summary>
codeunit 73741274 "ODBC Write Batches ori"
{
    Access = Internal;
    InherentPermissions = X;

    var
        TempMappingField: Record "ODBC Write Mapping Field ori" temporary;
        Statement: Codeunit "ODBC Write Statement ori";
        WriteValue: Codeunit "ODBC Write Value ori";
        RowValues: JsonArray;
        RowSizes: List of [Integer];
        RowIds: List of [Guid];
        FirstRows: List of [Integer];
        KeyOwners: Dictionary of [Text, Guid];
        CurrentRunId: Guid;
        FixedSize: Integer;
        RowSqlSize: Integer;
        LoweredLimit: Integer;
        NotReleasedErr: Label 'The mapping %1 is not released.', Comment = '%1 = mapping code; is-IS=Vörpunin %1 hefur ekki verið gefin út.';
        NoRunIdErr: Label 'A run needs a run ID.', Comment = 'is-IS=Keyrsla þarf keyrslukenni.';
        NotCompleteErr: Label 'The mapping %1 is not complete or no longer fits its source table. Run Check mapping again.', Comment = '%1 = mapping code; is-IS=Vörpunin %1 er ófullgerð eða passar ekki lengur við upprunatöfluna. Keyrðu Athuga vörpun aftur.';
        TooManyColumnsErr: Label 'The mapping %1 has %2 fields. One row can have at most %3.', Comment = '%1 = mapping code, %2 = number of fields, %3 = largest number of fields; is-IS=Vörpunin %1 er með %2 reiti. Ein lína getur í mesta lagi haft %3.';
        RefusedErr: Label '%1 of %2 records cannot be sent, so nothing is sent:%3', Comment = '%1 = number of refused records, %2 = number of records, %3 = list of records and reasons; is-IS=Ekki er hægt að senda %1 af %2 færslum og því er ekkert sent:%3';
        MoreRefusedTxt: Label 'and %1 more', Comment = '%1 = number of records; is-IS=og %1 til viðbótar';
        RecordMissingErr: Label 'The record no longer exists.', Comment = 'is-IS=Færslan er ekki lengur til.';
        ListedTwiceErr: Label 'The record is listed more than once.', Comment = 'is-IS=Færslan er talin upp oftar en einu sinni.';
        SameKeyErr: Label 'Another record in the run has the same key.', Comment = 'is-IS=Önnur færsla í keyrslunni er með sama lykil.';
        BatchTooLargeErr: Label 'Batch %1 no longer fits in one request to the Local SQL Agent.', Comment = '%1 = batch number; is-IS=Bunki %1 kemst ekki lengur fyrir í einni beiðni til Local SQL Agent.';
        TooLargeErr: Label 'The record is too large for one request to the Local SQL Agent.', Comment = 'is-IS=Færslan er of stór fyrir eina beiðni til Local SQL Agent.';

    /// <summary>Finds the records that cannot be sent. A fault in a record is returned and never raised.</summary>
    /// <param name="Mapping">A mapping that Check mapping has read the data types for.</param>
    /// <param name="SystemIds">All records of the run, in the order they are sent.</param>
    /// <param name="Refused">The reasons per record. Empty when every record can be sent.</param>
    internal procedure Check(Mapping: Record "ODBC Write Mapping ori"; SystemIds: List of [Guid]; var Refused: Dictionary of [Guid, List of [Text]])
    var
        SourceRef: RecordRef;
        SystemId: Guid;
    begin
        Clear(Refused);
        Clear(RowValues);
        Clear(RowSizes);
        Clear(RowIds);
        Clear(FirstRows);
        Clear(KeyOwners);
        LoadMapping(Mapping, SourceRef);
        foreach SystemId in SystemIds do
            if RowIds.Contains(SystemId) then
                AddReason(Refused, SystemId, ListedTwiceErr)
            else begin
                RowIds.Add(SystemId);
                if SourceRef.GetBySystemId(SystemId) then
                    ReadRow(SourceRef, SystemId, Refused)
                else
                    AddReason(Refused, SystemId, RecordMissingErr);
            end;
    end;

    /// <summary>Builds the batches of a run. Refuses the whole run when one record cannot be sent.</summary>
    /// <param name="MappingCode">A released mapping.</param>
    /// <param name="RunId">The run ID that every row carries.</param>
    /// <param name="SystemIds">All records of the run. The batches keep this order.</param>
    internal procedure Build(MappingCode: Code[20]; RunId: Guid; SystemIds: List of [Guid])
    var
        Mapping: Record "ODBC Write Mapping ori";
        Refused: Dictionary of [Guid, List of [Text]];
    begin
        Clear(FirstRows);
        if IsNullGuid(RunId) then
            Error(NoRunIdErr);
        Mapping.Get(MappingCode);
        if Mapping.Status <> Mapping.Status::Released then
            Error(NotReleasedErr, Mapping.Code);
        Check(Mapping, SystemIds, Refused);
        if Refused.Count() > 0 then
            Error(RefusedErr, Refused.Count(), SystemIds.Count(), ToLines(Refused));
        CurrentRunId := RunId;
        Split(Statement.GetMaxRows(Mapping."Rows per Batch"));
    end;

    /// <summary>Builds one stored batch again, with the current values of the same records and with its own number.</summary>
    /// <param name="Batch">The batch. Its run and number go into every row.</param>
    /// <param name="MappingCode">A released mapping.</param>
    /// <param name="SystemIds">The records of the batch.</param>
    /// <param name="SqlText">The statement.</param>
    /// <param name="Parameters">The run ID, the batch number and the values, in placeholder order.</param>
    internal procedure Rebuild(Batch: Record "ODBC Write Batch ori"; MappingCode: Code[20]; SystemIds: List of [Guid]; var SqlText: Text; var Parameters: JsonArray)
    var
        BuiltIds: List of [Guid];
    begin
        Build(MappingCode, Batch."Run ID", SystemIds);
        // The values can have grown since the batch was made. A batch is never split later: its rows carry one number.
        if Count() <> 1 then
            Error(BatchTooLargeErr, Batch."Batch No.");
        GetBatch(1, BuiltIds, SqlText, Parameters);
        Parameters.Set(1, Batch."Batch No.");
    end;

    /// <summary>The number of batches.</summary>
    /// <returns>0 before Build, and for a run without records.</returns>
    internal procedure Count(): Integer
    begin
        exit(FirstRows.Count());
    end;

    /// <summary>Returns one batch.</summary>
    /// <param name="BatchNo">The batch number, from 1.</param>
    /// <param name="SystemIds">The records of the batch.</param>
    /// <param name="SqlText">The statement.</param>
    /// <param name="Parameters">The run ID, the batch number and the values, in placeholder order.</param>
    internal procedure GetBatch(BatchNo: Integer; var SystemIds: List of [Guid]; var SqlText: Text; var Parameters: JsonArray)
    var
        RowToken: JsonToken;
        ValueToken: JsonToken;
        LastRow: Integer;
        RowNo: Integer;
    begin
        Clear(SystemIds);
        Clear(Parameters);
        LastRow := RowIds.Count();
        if BatchNo < FirstRows.Count() then
            LastRow := FirstRows.Get(BatchNo + 1) - 1;
        Parameters.Add(Format(CurrentRunId, 0, 9));
        Parameters.Add(BatchNo);
        for RowNo := FirstRows.Get(BatchNo) to LastRow do begin
            SystemIds.Add(RowIds.Get(RowNo));
            RowValues.Get(RowNo - 1, RowToken);
            foreach ValueToken in RowToken.AsArray() do
                Parameters.Add(ValueToken.Clone());
        end;
        SqlText := Statement.GetSql(SystemIds.Count());
    end;

    /// <summary>The values of one row of the last Check, one per mapped field in field number order.</summary>
    /// <param name="RowNo">The position of the record in the list that was checked. Every record must have passed.</param>
    /// <param name="Values">The values.</param>
    internal procedure GetRowValues(RowNo: Integer; var Values: JsonArray)
    var
        Token: JsonToken;
    begin
        RowValues.Get(RowNo - 1, Token);
        Values := Token.AsArray();
    end;

    /// <summary>Lowers the size limit of a request, so that a test can reach it with few records. The limit can never be raised.</summary>
    /// <param name="NewLimit">The limit in bytes.</param>
    internal procedure LowerRequestLimit(NewLimit: Integer)
    begin
        LoweredLimit := NewLimit;
    end;

    local procedure LoadMapping(Mapping: Record "ODBC Write Mapping ori"; var SourceRef: RecordRef)
    var
        MappingField: Record "ODBC Write Mapping Field ori";
        Fixed: JsonArray;
        FieldNos: List of [Integer];
        FieldNo: Integer;
    begin
        if (Mapping."Source Table ID" = 0) or (Mapping."Rows per Batch" < 1) or not Statement.Load(Mapping) then
            Error(NotCompleteErr, Mapping.Code);
        SourceRef.Open(Mapping."Source Table ID");
        TempMappingField.Reset();
        TempMappingField.DeleteAll();
        MappingField.SetRange("Mapping Code", Mapping.Code);
        if MappingField.FindSet() then
            repeat
                TempMappingField := MappingField;
                TempMappingField.Insert();
                FieldNos.Add(MappingField."Field No.");
            until MappingField.Next() = 0;
        if FieldNos.Count() > Statement.MaxColumns() then
            Error(TooManyColumnsErr, Mapping.Code, FieldNos.Count(), Statement.MaxColumns());
        foreach FieldNo in FieldNos do begin
            if not SourceRef.FieldExist(FieldNo) then
                Error(NotCompleteErr, Mapping.Code);
            SourceRef.AddLoadFields(FieldNo);
        end;
        // Only the placeholders of a row are repeated in the statement, and they are plain ASCII.
        RowSqlSize := StrLen(Statement.GetRowSql()) + 2;
        Fixed.Add(Statement.GetSql(1));
        FixedSize := Size(Fixed) - RowSqlSize + ReservedSize();
    end;

    local procedure ReadRow(SourceRef: RecordRef; SystemId: Guid; var Refused: Dictionary of [Guid, List of [Text]])
    var
        Values: JsonArray;
        KeyParts: JsonArray;
        KeyPart: Text;
        KeyText: Text;
        ReasonText: Text;
        KeyRefused: Boolean;
    begin
        TempMappingField.FindSet();
        repeat
            ReasonText := WriteValue.Append(SourceRef.Field(TempMappingField."Field No."), TempMappingField, Values, KeyPart);
            if ReasonText <> '' then
                AddReason(Refused, SystemId, ReasonText);
            if TempMappingField."Key" then begin
                KeyParts.Add(KeyPart);
                KeyRefused := KeyRefused or (ReasonText <> '');
            end;
        until TempMappingField.Next() = 0;
        if not KeyRefused then begin
            KeyParts.WriteTo(KeyText);
            if KeyOwners.ContainsKey(KeyText) then begin
                AddReason(Refused, KeyOwners.Get(KeyText), SameKeyErr);
                AddReason(Refused, SystemId, SameKeyErr);
            end else
                KeyOwners.Add(KeyText, SystemId);
        end;
        RowValues.Add(Values);
        RowSizes.Add(Size(Values) + RowSqlSize);
        if SealedSize(FixedSize + RowSizes.Get(RowSizes.Count())) > RequestLimit() then
            AddReason(Refused, SystemId, TooLargeErr);
    end;

    // Runs only when no record is refused, so row numbers, values and sizes belong together.
    local procedure Split(MaxRows: Integer)
    var
        RowsInBatch: Integer;
        PlainSize: Integer;
        RowNo: Integer;
    begin
        // As if a full batch came before the first row.
        RowsInBatch := MaxRows;
        PlainSize := FixedSize;
        for RowNo := 1 to RowIds.Count() do begin
            if (RowsInBatch = MaxRows) or (SealedSize(PlainSize + RowSizes.Get(RowNo)) > RequestLimit()) then begin
                FirstRows.Add(RowNo);
                RowsInBatch := 0;
                PlainSize := FixedSize;
            end;
            RowsInBatch += 1;
            PlainSize += RowSizes.Get(RowNo);
        end;
    end;

    // The Local SQL Agent accepts 1 MiB in one request, unless its administrator changes that.
    local procedure RequestLimit(): Integer
    var
        AgentLimit: Integer;
    begin
        AgentLimit := 1024 * 1024;
        if (LoweredLimit > 0) and (LoweredLimit < AgentLimit) then
            exit(LoweredLimit);
        exit(AgentLimit);
    end;

    // Covers the rest of the payload (alias, operation, limits, run ID and batch number) and of the envelope.
    local procedure ReservedSize(): Integer
    begin
        exit(4096);
    end;

    // Encryption fills the text up to a whole block of 16 bytes, and base64 writes 4 characters for 3 bytes.
    local procedure SealedSize(PlainSize: Integer): Integer
    begin
        exit((((PlainSize div 16 + 1) * 16 + 2) div 3) * 4);
    end;

    local procedure Size(Values: JsonArray): Integer
    var
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        JsonText: Text;
    begin
        Values.WriteTo(JsonText);
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(JsonText);
        exit(TempBlob.Length());
    end;

    local procedure AddReason(var Refused: Dictionary of [Guid, List of [Text]]; SystemId: Guid; ReasonText: Text)
    var
        Reasons: List of [Text];
    begin
        if Refused.ContainsKey(SystemId) then
            Reasons := Refused.Get(SystemId);
        if not Reasons.Contains(ReasonText) then
            Reasons.Add(ReasonText);
        Refused.Set(SystemId, Reasons);
    end;

    local procedure ToLines(Refused: Dictionary of [Guid, List of [Text]]): Text
    var
        MappingCheck: Codeunit "ODBC Mapping Check ori";
        Lines: List of [Text];
        SystemId: Guid;
        ReasonText: Text;
        LineText: TextBuilder;
    begin
        foreach SystemId in Refused.Keys() do begin
            if Lines.Count() = MaxLines() then begin
                Lines.Add(StrSubstNo(MoreRefusedTxt, Refused.Count() - MaxLines()));
                exit(MappingCheck.ToLines(Lines));
            end;
            LineText.Clear();
            LineText.Append(Format(SystemId, 0, 4) + ':');
            foreach ReasonText in Refused.Get(SystemId) do
                LineText.Append(' ' + ReasonText);
            Lines.Add(LineText.ToText());
        end;
        exit(MappingCheck.ToLines(Lines));
    end;

    local procedure MaxLines(): Integer
    begin
        exit(20);
    end;
}
