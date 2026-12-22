program test_Asyncio;

{ Tests for Asyncio. The programs in asyncio_goldens.inc ran in CPython 3.12
  with a virtual clock (src/asyncio_goldens.py); here they run again and have
  to log the same. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyErrors, Json, StringX, ContextVars, Futures,
  Selectors, Signal, Logging, Warnings, TestKit, ServerKit, Asyncio;

{$I asyncio_goldens.inc}
{$I asyncio_program.inc}

procedure TestPrograms;
var
  I: Integer;
  P: TProgram;
  Logger: TLogLogger;
  Handler: TTraceHandler;
  Got, Title: string;
begin
  Logger := LogGetLogger('asyncio');
  Logger.Propagate := False;
  Handler := TTraceHandler.Create;
  Logger.AddHandler(Handler);
  for I := 0 to High(STEPS) do
  begin
    if STEPS[I].C = '' then
      Continue;
    if (ParamCount > 0) and (IntToStr(I) <> ParamStr(1)) then
      Continue;
    P := TProgram.Create(STEPS[I].C);
    try
      Got := P.Run;
    finally
      P.Free;
    end;
    Title := IntToStr(I) + ' ' + Copy(STEPS[I].C, 1, 60);
    if ParamCount > 0 then
      WriteLn(STEPS[I].C, #10, Got);
    CheckStr(STEPS[I].R, Got, Title);
  end;
  Logger.RemoveHandler(Handler);
  Handler.Free;
end;

begin
  TestPrograms;
  Halt(TestFinish);
end.
