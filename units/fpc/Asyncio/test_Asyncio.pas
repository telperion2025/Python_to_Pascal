program test_Asyncio;

{ Tests for Asyncio. The programs in asyncio_goldens.inc ran in CPython 3.12
  with a virtual clock (src/asyncio_goldens.py); here they run again and have
  to log the same. Those in asyncnet_goldens.inc (src/asyncnet_goldens.py)
  have connections, pipes and processes, and a real clock. On Windows those
  in asyncwin_goldens.inc (src/asyncwin_goldens.py) run over the proactor
  loop. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

uses
  {$IFDEF UNIX}cthreads, BaseUnix,{$ENDIF}
  SysUtils, StrUtils, Classes, crc, PyTypes, PyErrors, PyIO, Json, StringX,
  ContextVars, Futures,
  ContextLib, Selectors, Signal, Logging, Warnings, Threading, TestKit, ServerKit, SocketX, Ssl,
  Asyncio, AsyncNet;

{$I asyncio_goldens.inc}
{$I asyncio_program.inc}
{$I asyncnet_goldens.inc}
{$I asyncnet_program.inc}
{$IFDEF WINDOWS}
{$I asyncwin_goldens.inc}
{$ENDIF}
{$I asyncreal_goldens.inc}
{$I asyncreal_program.inc}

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

{ Windows takes a write of any length at once when it can, so whether a
  protocol is asked to pause depends on the system. So do the addresses of
  localhost, which debug mode writes down. }
function Portable(const Log: string): string;
const
  LOCAL = 'Getting address info localhost:';
  TOOK = ' took T ms: ';
var
  P, E: Integer;
begin
  Result := Log;
  P := Pos(LOCAL, Result);
  while P > 0 do
  begin
    P := Pos(TOOK, Result, P);
    if P = 0 then
      Break;
    P := P + Length(TOOK);
    E := Pos(#10, Result, P);
    if E = 0 then
      E := Length(Result) + 1;
    Delete(Result, P, E - P);
    P := Pos(LOCAL, Result, P);
  end;
  {$IFNDEF UNIX}
  Result := StringReplace(Result, #10'pause'#10'resume'#10, #10,
    [rfReplaceAll]);
  { a connect can be over at once or a round later, and with it the end of
    the stream is seen before or after the program closes }
  Result := StringReplace(Result, 'Transport closing fd=N> received EOF',
    'Transport fd=N> received EOF', [rfReplaceAll]);
  { an unknown command gives 1 or 9009, as the cmd.exe wants it }
  Result := StringReplace(Result, 'return code 9009', 'return code 1',
    [rfReplaceAll]);
  {$ENDIF}
end;

{ test_Asyncio net N runs one program and shows its log }
procedure TestNetPrograms;
var
  I: Integer;
  P: TNetProgram;
  Logger: TLogLogger;
  Handler: TNetLogHandler;
  Got, Source: string;
begin
  Logger := LogGetLogger('asyncio');
  Logger.Propagate := False;
  Handler := TNetLogHandler.Create;
  Logger.AddHandler(Handler);
  for I := 0 to High(NET_STEPS) do
  begin
    if (ParamCount > 1) and (IntToStr(I) <> ParamStr(2)) then
      Continue;
    Source := NET_STEPS[I].C;
    {$IFNDEF UNIX}
    if Pos('"posix":1', Source) > 0 then
      Continue;
    {$ENDIF}
    P := TNetProgram.Create(Source);
    try
      Got := P.Run;
    finally
      P.Free;
    end;
    if ParamCount > 1 then
      WriteLn(Source, #10, Got);
    CheckStr(Portable(NET_STEPS[I].R), Portable(Got), 'net ' + IntToStr(I) + ' ' +
      Copy(Source, 1, 60));
  end;
  Logger.RemoveHandler(Handler);
  Handler.Free;
end;

{$IFDEF WINDOWS}
{$I asyncwin_program.inc}
{$ENDIF}

begin
  {$IFDEF WINDOWS}
  if ParamStr(1) = 'child' then
    RunChild;
  { the win programs run over the proactor loop, as in Python }
  AsyncLoopClass := TAsyncProactorLoop;
  if (ParamCount = 0) or (ParamStr(1) = 'win') then
    TestWinPrograms;
  { the other parts were recorded with the selector loop }
  AsyncLoopClass := TAsyncNetLoop;
  NetLoopFactory := @SelectorLoop;
  {$ENDIF}
  if (ParamCount = 0) or not AnsiMatchStr(ParamStr(1), ['net', 'scene',
    'win']) then
    TestPrograms;
  if (ParamCount = 0) or (ParamStr(1) = 'net') then
    TestNetPrograms;
  if (ParamCount = 0) or (ParamStr(1) = 'scene') then
    TestScenes;
  Halt(TestFinish);
end.
