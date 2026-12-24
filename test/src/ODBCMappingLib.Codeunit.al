namespace Origo.Bifrost.ODBC.Test;

using Microsoft.Sales.Customer;
using Origo.Bifrost.ODBC;

/// <summary>Builds the write source, the mapping and the catalogue answers of issue 125. Fake values and the mock transport only.</summary>
codeunit 98178 "ODBC Mapping Lib ori"
{
    Access = Internal;

    var
        Mock: Codeunit "ODBC Mock Transport ori";
        SecretMgt: Codeunit "ODBC Secret Mgt ori";
        ColumnRows: JsonArray;
        IndexRows: JsonArray;
        RelayCodeTok: Label 'XM125', Locked = true;
        SourceCodeTok: Label 'XM125W', Locked = true;
        MappingCodeTok: Label 'XM125', Locked = true;
        OtherMappingCodeTok: Label 'XM125B', Locked = true;
        FakeKeyTok: Label '0123456789abcdef', Locked = true;

    /// <summary>The mapping code of the fixture.</summary>
    /// <returns>The code.</returns>
    procedure MappingCode(): Code[20]
    begin
        exit(MappingCodeTok);
    end;

    /// <summary>A second mapping code, for rename and insert tests.</summary>
    /// <returns>The code.</returns>
    procedure OtherMappingCode(): Code[20]
    begin
        exit(OtherMappingCodeTok);
    end;

    /// <summary>The write source of the fixture.</summary>
    /// <returns>The code.</returns>
    procedure SourceCode(): Code[20]
    begin
        exit(SourceCodeTok);
    end;

    /// <summary>Creates a write source and a mapping of Customer that passes the check, and commits them.</summary>
    procedure CreateFixture()
    var
        Relay: Record "ODBC Relay Connection ori";
        Source: Record "ODBC Source ori";
        Mapping: Record "ODBC Write Mapping ori";
        Value: Text;
    begin
        Cleanup();
        Relay.Code := RelayCodeTok;
        Relay."Relay Namespace" := 'unit.invalid';
        Relay."Hybrid Connection Name" := 'mock';
        Relay."SAS Key Name" := 'mock';
        Relay.Insert(true);
        Value := 'fake-relay-key';
        SecretMgt.SetSecret(Relay.SystemId, Enum::"ODBC Secret Kind ori"::RelaySasKey, Value);
        Source.Init();
        Source.Code := SourceCodeTok;
        Source.Purpose := Source.Purpose::Write;
        Source."Relay Connection Code" := RelayCodeTok;
        Source.Transport := Source.Transport::Mock;
        Source."Database Alias" := 'write-alias';
        Source.Insert(true);
        SecretMgt.SetEnvelopeKey(Source.SystemId, FakeKeyTok);
        CreateMapping(MappingCodeTok, Mapping);
        ResetCatalogue();
        Commit();
    end;

    /// <summary>Creates a mapping of Customer No. and Name.</summary>
    /// <param name="NewCode">The mapping code.</param>
    /// <param name="Mapping">The stored mapping.</param>
    procedure CreateMapping(NewCode: Code[20]; var Mapping: Record "ODBC Write Mapping ori")
    var
        Customer: Record Customer;
    begin
        Mapping.Init();
        Mapping.Code := NewCode;
        Mapping."ODBC Source Code" := SourceCodeTok;
        Mapping."Source Table ID" := Database::Customer;
        Mapping."External Schema" := 'dbo';
        Mapping."External Table" := 'Customer';
        Mapping."Run ID Column" := 'BifrostRunId';
        Mapping."Batch No. Column" := 'BifrostBatchNo';
        Mapping.Insert(true);
        AddField(NewCode, Customer.FieldNo("No."), 'No', true);
        AddField(NewCode, Customer.FieldNo(Name), 'Name', false);
    end;

    /// <summary>Adds one field line.</summary>
    /// <param name="ToCode">The mapping.</param>
    /// <param name="FieldNo">The Customer field.</param>
    /// <param name="ColumnName">The external column.</param>
    /// <param name="IsKey">Whether it is part of the key.</param>
    procedure AddField(ToCode: Code[20]; FieldNo: Integer; ColumnName: Text; IsKey: Boolean)
    var
        MappingField: Record "ODBC Write Mapping Field ori";
    begin
        MappingField.Init();
        MappingField."Mapping Code" := ToCode;
        MappingField."Field No." := FieldNo;
        MappingField."External Column" := CopyStr(ColumnName, 1, MaxStrLen(MappingField."External Column"));
        MappingField."Key" := IsKey;
        MappingField.Insert(true);
    end;

    /// <summary>Restores the catalogue of the table that fits the fixture mapping.</summary>
    procedure ResetCatalogue()
    begin
        Mock.Reset();
        ClearCatalogue();
        AddColumn('No', 'nvarchar', 40, '');
        AddColumn('Name', 'nvarchar', 200, 'nullable');
        AddColumn('BifrostRunId', 'uniqueidentifier', 16, 'nullable');
        AddColumn('BifrostBatchNo', 'int', 4, 'nullable');
        AddIndexColumn(1, 'No');
        SetDatabase('Microsoft SQL Server');
        Publish();
    end;

    /// <summary>Removes every column and index from the catalogue.</summary>
    procedure ClearCatalogue()
    begin
        Clear(ColumnRows);
        Clear(IndexRows);
    end;

    /// <summary>Sets the database system name that the agent returns.</summary>
    /// <param name="DbmsName">The name.</param>
    procedure SetDatabase(DbmsName: Text)
    begin
        Mock.SetReplyFor('TestConnection', '{"driverName":"Mock ODBC","dbmsName":"' + DbmsName + '","dbmsVersion":"1.0"}');
    end;

    /// <summary>Adds or replaces a catalogue column.</summary>
    /// <param name="Name">Column name.</param>
    /// <param name="TypeName">System type name.</param>
    /// <param name="MaxLength">Length in bytes.</param>
    /// <param name="Traits">Any of nullable, identity, computed, generated, default and utf8.</param>
    procedure AddColumn(Name: Text; TypeName: Text; MaxLength: Integer; Traits: Text)
    var
        Row: JsonObject;
    begin
        RemoveColumn(Name);
        Row.Add('column_name', Name);
        Row.Add('type_name', TypeName);
        Row.Add('max_length', MaxLength);
        Row.Add('num_precision', 38);
        Row.Add('num_scale', 7);
        Row.Add('is_nullable', Flag(Traits, 'nullable'));
        Row.Add('is_identity', Flag(Traits, 'identity'));
        Row.Add('is_computed', Flag(Traits, 'computed'));
        Row.Add('generated_always', Flag(Traits, 'generated'));
        Row.Add('has_default', Flag(Traits, 'default'));
        if Traits.Contains('utf8') then
            Row.Add('collation_name', 'Latin1_General_100_CI_AS_SC_UTF8')
        else
            Row.Add('collation_name', 'Icelandic_100_CS_AS');
        ColumnRows.Add(Row);
        Publish();
    end;

    /// <summary>Changes the precision and scale of a catalogue column; the scale of a time type is its fraction digits.</summary>
    /// <param name="Name">An existing column.</param>
    /// <param name="Precision">Precision.</param>
    /// <param name="Scale">Scale.</param>
    procedure SetPrecision(Name: Text; Precision: Integer; Scale: Integer)
    begin
        ChangeColumn(Name, 'num_precision', Precision);
        ChangeColumn(Name, 'num_scale', Scale);
    end;

    /// <summary>Changes whether a catalogue column allows NULL.</summary>
    /// <param name="Name">An existing column.</param>
    /// <param name="Nullable">Whether NULL is allowed. A column that does not allow it gets no default.</param>
    procedure SetNullable(Name: Text; Nullable: Boolean)
    begin
        if Nullable then
            ChangeColumn(Name, 'is_nullable', 1)
        else
            ChangeColumn(Name, 'is_nullable', 0);
    end;

    local procedure ChangeColumn(Name: Text; Property: Text; NewValue: Integer)
    var
        Token: JsonToken;
        Row: JsonObject;
    begin
        foreach Token in ColumnRows do begin
            Row := Token.AsObject();
            if Row.GetText('column_name') = Name then
                Row.Replace(Property, NewValue);
        end;
        Publish();
    end;

    /// <summary>Removes a catalogue column.</summary>
    /// <param name="Name">Column name.</param>
    procedure RemoveColumn(Name: Text)
    var
        Token: JsonToken;
        Index: Integer;
    begin
        for Index := ColumnRows.Count() - 1 downto 0 do begin
            ColumnRows.Get(Index, Token);
            if Token.AsObject().GetText('column_name') = Name then
                ColumnRows.RemoveAt(Index);
        end;
        Publish();
    end;

    /// <summary>Removes all unique indexes.</summary>
    procedure ClearIndexes()
    begin
        Clear(IndexRows);
        Publish();
    end;

    /// <summary>Adds a column to a unique index.</summary>
    /// <param name="IndexId">Index number.</param>
    /// <param name="Name">Column name.</param>
    procedure AddIndexColumn(IndexId: Integer; Name: Text)
    var
        Row: JsonObject;
    begin
        Row.Add('index_id', IndexId);
        Row.Add('column_name', Name);
        IndexRows.Add(Row);
        Publish();
    end;

    /// <summary>Makes the answer about the columns look cut off.</summary>
    procedure TruncateColumns()
    begin
        Mock.SetReplyFor('FROM sys.columns', Result(ColumnRows, true));
    end;

    local procedure Publish()
    begin
        Mock.SetReplyFor('FROM sys.columns', Result(ColumnRows, false));
        Mock.SetReplyFor('FROM sys.indexes', Result(IndexRows, false));
        Mock.SetReplyFor('SELECT s.name AS schema_name', '{"columns":["schema_name","table_name"],"rows":[{"schema_name":"dbo","table_name":"Customer"}]}');
    end;

    local procedure Result(Rows: JsonArray; Truncated: Boolean) Body: Text
    var
        Answer: JsonObject;
        Columns: JsonArray;
        Token: JsonToken;
        Name: Text;
    begin
        if Rows.Get(0, Token) then
            foreach Name in Token.AsObject().Keys() do
                Columns.Add(Name)
        else
            Columns.Add('column_name');
        Answer.Add('columns', Columns);
        Answer.Add('rows', Rows.Clone());
        if Truncated then
            Answer.Add('truncated', true);
        Answer.WriteTo(Body);
    end;

    local procedure Flag(Traits: Text; Trait: Text): Integer
    begin
        if Traits.Contains(Trait) then
            exit(1);
        exit(0);
    end;

    /// <summary>Removes everything the fixture creates.</summary>
    procedure Cleanup()
    var
        Relay: Record "ODBC Relay Connection ori";
        Source: Record "ODBC Source ori";
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
    begin
        Mapping.SetFilter(Code, '%1|%2', MappingCodeTok, OtherMappingCodeTok);
        Mapping.DeleteAll(true);
        MappingField.SetFilter("Mapping Code", '%1|%2', MappingCodeTok, OtherMappingCodeTok);
        MappingField.DeleteAll();
        Source.SetFilter(Code, '%1|%2', SourceCodeTok, 'XM125X');
        Source.DeleteAll(true);
        if Relay.Get(RelayCodeTok) then
            Relay.Delete(true);
        Mock.Reset();
    end;
}
