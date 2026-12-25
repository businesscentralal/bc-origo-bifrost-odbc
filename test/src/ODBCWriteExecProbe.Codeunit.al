namespace Origo.Bifrost.ODBC.Test;

using Origo.Bifrost;
using Origo.Bifrost.ODBC;

/// <summary>Issue 129: builds a message argument and calls the write handler the way the message types do.</summary>
codeunit 98185 "ODBC Write Exec Probe ori"
{
    Access = Internal;

    procedure Prepare(var TempArgument: Record "Message Argument ori" temporary; Data: Text)
    var
        Request: JsonObject;
    begin
        Request.ReadFrom(Data);
        TempArgument.Reset();
        TempArgument.DeleteAll();
        TempArgument.Init();
        // As a dispatched message has an ID, so a second response write is kept.
        TempArgument.ID := CreateGuid();
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
    end;

    /// <summary>0 = Run, 1 = Get, 2 = Resume.</summary>
    procedure Execute(Kind: Integer; var TempArgument: Record "Message Argument ori" temporary)
    var
        Exec: Codeunit "ODBC Write Exec ori";
    begin
        case Kind of
            0:
                Exec.Run(TempArgument);
            1:
                Exec.Get(TempArgument);
            2:
                Exec.Resume(TempArgument);
        end;
    end;
}
