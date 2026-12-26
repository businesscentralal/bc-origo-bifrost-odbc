namespace Origo.Bifrost.ODBC.Test;

using Microsoft.Sales.Customer;
using Origo.Bifrost.ODBC;

/// <summary>
/// Issue 128, for checks on a worker's own test tenant: creates, releases and removes a synthetic write mapping on the mock
/// transport. Release works only in a Web Client session, so this is a normal page.
/// </summary>
page 98180 "ODBC Write Fixture Setup ori"
{
    ApplicationArea = All;
    Caption = 'ODBC Write Fixture Setup', Locked = true;
    PageType = Card;
    UsageCategory = Administration;

    layout
    {
        area(Content)
        {
            field(Result; ResultText)
            {
                Caption = 'Result', Locked = true;
                Editable = false;
                ToolTip = 'Specifies what the last action did.', Locked = true;
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(CreateMapping)
            {
                Caption = 'Create released mapping', Locked = true;
                Image = New;
                ToolTip = 'Creates three test customers and releases mapping XM125 for them.', Locked = true;

                trigger OnAction()
                begin
                    Create('mcp-write');
                    ResultText := 'Released XM125';
                end;
            }
            action(CreateLostMapping)
            {
                Caption = 'Create mapping with lost answers', Locked = true;
                Image = New;
                ToolTip = 'Creates the same mapping on a source whose writes get no answer back.', Locked = true;

                trigger OnAction()
                begin
                    Create('mcp-lost');
                    ResultText := 'Released XM125 with lost answers';
                end;
            }
            action(RemoveMapping)
            {
                Caption = 'Remove mapping', Locked = true;
                Image = Delete;
                ToolTip = 'Removes the mapping, its source, its previews and the test customers.', Locked = true;

                trigger OnAction()
                begin
                    Remove();
                    ResultText := 'Removed';
                end;
            }
        }
        area(Promoted)
        {
            actionref(CreateMapping_Promoted; CreateMapping) { }
            actionref(CreateLostMapping_Promoted; CreateLostMapping) { }
            actionref(RemoveMapping_Promoted; RemoveMapping) { }
        }
    }

    var
        Lib: Codeunit "ODBC Mapping Lib ori";
        ResultText: Text;
        PrefixTok: Label 'XB128', Locked = true;

    local procedure Create(Alias: Text[100])
    var
        Source: Record "ODBC Source ori";
        Customer: Record Customer;
        Filtered: Record Customer;
        Mapping: Record "ODBC Write Mapping ori";
        MappingField: Record "ODBC Write Mapping Field ori";
        MappingRelease: Codeunit "ODBC Mapping Release ori";
        Index: Integer;
    begin
        Remove();
        Lib.CreateFixture();
        Source.Get(Lib.SourceCode());
        Source."Database Alias" := Alias;
        Source."Read Only" := false;
        Source.Modify(true);
        Source.Validate("Writes Enabled", true);
        Source.Modify(true);
        for Index := 1 to 3 do begin
            Customer.Init();
            Customer."No." := PrefixTok + '-' + Format(Index);
            Customer.Name := 'Test customer ' + Format(Index);
            Customer.Insert(false);
        end;
        MappingField.Get(Lib.MappingCode(), Customer.FieldNo("No."));
        MappingField.Filterable := true;
        MappingField.Modify(true);
        Filtered.SetFilter("No.", PrefixTok + '*');
        Mapping.Get(Lib.MappingCode());
        Mapping."Table Filter" := CopyStr(Filtered.GetView(false), 1, MaxStrLen(Mapping."Table Filter"));
        Mapping.Modify(true);
        Lib.ResetCatalogue();
        MappingRelease.Release(Lib.MappingCode());
    end;

    local procedure Remove()
    var
        Customer: Record Customer;
        WriteRun: Record "ODBC Write Run ori";
        BatchRecord: Record "ODBC Write Batch Record ori";
        Batch: Record "ODBC Write Batch ori";
    begin
        WriteRun.SetRange("Mapping Code", Lib.MappingCode());
        if WriteRun.FindSet() then
            repeat
                BatchRecord.SetRange("Run ID", WriteRun."Run ID");
                BatchRecord.DeleteAll();
                Batch.SetRange("Run ID", WriteRun."Run ID");
                Batch.DeleteAll();
            until WriteRun.Next() = 0;
        WriteRun.DeleteAll();
        Customer.SetFilter("No.", PrefixTok + '*');
        Customer.DeleteAll(false);
        Lib.Cleanup();
    end;
}
