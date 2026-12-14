program test_Asyncio;

{ Console test runner for Asyncio. Expected values from
  real CPython 3.12 asyncio probed 2026-12-14 with a
  fake selector and logical clock (1000.0 start).
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, Classes, PyTypes, StringX, Json, Asyncio;
var Acc: string;
var PassCount, FailCount: Integer;
var Cli: TAsyncLoop;
var Fut1, Fut2, Fut3: TFuture;
var H1: TAsyncHandle;
var TH1: TAsyncTimerHandle;
var EX1: Exception;
type
  ETestValueError = class(Exception);
  TPoller = class
    Logical: Double;
    Timeouts: TStringArray;
    function GetTime: Double;
    procedure PollIo(Timeout: Double; HasTimeout: Boolean;
      const ReadFds, WriteFds: TAsyncFdArray;
      out ReadyRead, ReadyWrite: TAsyncFdArray);
  end;
  TRec = class
    Loop: TAsyncLoop;
    ReadFd: Longint;
    WriteFd: Longint;
    procedure Cb(const Args: TStringArray);
    procedure CbRaise(const Args: TStringArray);
    procedure CbStop(const Args: TStringArray);
    procedure CbSet(const Args: TStringArray);
    procedure CbNested(const Args: TStringArray);
    procedure CbRead(const Args: TStringArray);
    procedure CbWriteReady(const Args: TStringArray);
    procedure CbWriteData(const Args: TStringArray);
    procedure DoneCb(Fut: TFuture);
    procedure SleepDone(Fut: TFuture);
    procedure ExcHandler(const Message: string; E: Exception);
  end;
var Poller: TPoller;
var Rec: TRec;
procedure AddLog(const S: string); forward;
function TPoller.GetTime: Double;
begin
  Result := Logical;
end;
type
  TPollFdD = record
    Fd: Longint;
    Events: Smallint;
    Revents: Smallint;
  end;
function c_pollD(fds: Pointer; nfds: Longint;
  timeout: Longint): Longint; cdecl; external 'c' name 'poll';
function c_readD(fd: Longint; buf: Pointer; count: Longint): Longint; cdecl; external 'c' name 'read';
function c_writeD(fd: Longint; buf: Pointer; count: Longint): Longint; cdecl; external 'c' name 'write';
function c_pipeD(fds: Pointer): Longint; cdecl; external 'c' name 'pipe';
procedure TPoller.PollIo(Timeout: Double; HasTimeout: Boolean;
  const ReadFds, WriteFds: TAsyncFdArray;
  out ReadyRead, ReadyWrite: TAsyncFdArray);
var S: string;
  Pfds: array of TPollFdD;
  Merged: TAsyncFdArray;
  I, J, NF, R: Integer;
  Found: Boolean;
begin
  ReadyRead := nil;
  ReadyWrite := nil;
  if not HasTimeout then
    S := 'None'
  else if Timeout = 0 then
    S := '0'
  else
    S := PythonFloatRepr(Timeout);
  SetLength(Timeouts, System.Length(Timeouts) + 1);
  Timeouts[High(Timeouts)] := S;
  if HasTimeout then
    Logical := Logical + Timeout;
  Pfds := nil;
  Merged := nil;
  for I := 0 to High(ReadFds) do
  begin
    NF := System.Length(Pfds);
    SetLength(Pfds, NF + 1);
    SetLength(Merged, NF + 1);
    Pfds[NF].Fd := ReadFds[I];
    Pfds[NF].Events := 1;
    Pfds[NF].Revents := 0;
    Merged[NF] := ReadFds[I];
  end;
  for I := 0 to High(WriteFds) do
  begin
    Found := False;
    for J := 0 to High(Merged) do
      if Merged[J] = WriteFds[I] then
      begin
        Pfds[J].Events := Pfds[J].Events or 4;
        Found := True;
        Break;
      end;
    if not Found then
    begin
      NF := System.Length(Pfds);
      SetLength(Pfds, NF + 1);
      SetLength(Merged, NF + 1);
      Pfds[NF].Fd := WriteFds[I];
      Pfds[NF].Events := 4;
      Pfds[NF].Revents := 0;
      Merged[NF] := WriteFds[I];
    end;
  end;
  if System.Length(Pfds) = 0 then
    Exit;
  R := Integer(c_pollD(@Pfds[0], System.Length(Pfds), 0));
  if R <= 0 then
    Exit;
  for I := 0 to High(Pfds) do
  begin
    if (Pfds[I].Revents and 1) <> 0 then
    begin
      SetLength(ReadyRead, System.Length(ReadyRead) + 1);
      ReadyRead[High(ReadyRead)] := Pfds[I].Fd;
    end;
    if (Pfds[I].Revents and 4) <> 0 then
    begin
      SetLength(ReadyWrite, System.Length(ReadyWrite) + 1);
      ReadyWrite[High(ReadyWrite)] := Pfds[I].Fd;
    end;
  end;
end;
function ExcNameOf(E: Exception): string;
begin
  if E is ETestValueError then Result := 'ValueError'
  else if E is EAsyncInvalidStateError then Result := 'InvalidStateError'
  else if E is EAsyncCancelledError then Result := 'CancelledError'
  else if E is EAsyncRuntimeError then Result := 'RuntimeError'
  else Result := E.ClassName;
end;
function BytesReprOfStr(const B: string): string; forward;
function BoolStr(B: Boolean): string; forward;
procedure TRec.Cb(const Args: TStringArray);
begin
  if System.Length(Args) > 0 then
    AddLog('cb ' + Args[0])
  else
    AddLog('cb ');
end;
procedure TRec.CbRaise(const Args: TStringArray);
begin
  if System.Length(Args) > 0 then
    raise ETestValueError.Create(Args[0])
  else
    raise ETestValueError.Create('');
end;
procedure TRec.CbStop(const Args: TStringArray);
begin
  Cb(Args);
  Loop.Stop;
end;
procedure TRec.CbSet(const Args: TStringArray);
var S, Nm, Res: string; P: Integer;
begin
  S := '';
  if System.Length(Args) > 0 then S := Args[0];
  AddLog('cb ' + S);
  P := Pos('=', S);
  Nm := Copy(S, 1, P - 1);
  Res := Copy(S, P + 1, System.Length(S) - P);
  if Nm = 'F1' then Fut1.SetResult(Res)
  else if Nm = 'F2' then Fut2.SetResult(Res)
  else Fut3.SetResult(Res);
end;
procedure TRec.CbNested(const Args: TStringArray);
begin
  try
    Loop.RunForever;
  except
    on E: Exception do AddLog('nested ' + E.Message);
  end;
end;
procedure TRec.CbRead(const Args: TStringArray);
var Buf: array[0..63] of Byte; N: Integer; S: string;
begin
  N := Integer(c_readD(ReadFd, @Buf[0], 64));
  if N < 0 then N := 0;
  SetLength(S, N);
  if N > 0 then Move(Buf[0], S[1], N);
  AddLog('read ' + BytesReprOfStr(S));
  Fut1.SetResult('got');
end;
procedure TRec.CbWriteReady(const Args: TStringArray);
var R: Boolean;
begin
  AddLog('writable');
  R := Loop.RemoveWriter(WriteFd);
  AddLog('remove ' + BoolStr(R));
  Fut1.SetResult('wrote');
end;
procedure TRec.CbWriteData(const Args: TStringArray);
var B: array[0..4] of Byte;
begin
  B[0] := Byte('h'); B[1] := Byte('e'); B[2] := Byte('l');
  B[3] := Byte('l'); B[4] := Byte('o');
  c_writeD(WriteFd, @B[0], 5);
  AddLog('wrote-data');
end;
procedure TRec.DoneCb(Fut: TFuture);
var E: Exception;
begin
  if Fut.Cancelled then
    AddLog('done_cb cancelled')
  else
  begin
    E := Fut.ExceptionValue;
    if E <> nil then
      AddLog('done_cb exc ' + E.Message)
    else
      AddLog('done_cb ' + PythonReprStr(Fut.GetResult));
  end;
end;
procedure TRec.SleepDone(Fut: TFuture);
begin
  AddLog('slept');
end;
procedure TRec.ExcHandler(const Message: string; E: Exception);
begin
  AddLog('handler ' + ExcNameOf(E) + ' ' + E.Message);
end;
function ErrCat(E: Exception): string;
begin
  Result := ExcNameOf(E) + ' ' + E.Message;
end;
procedure AddLog(const S: string);
begin
  if Acc <> '' then Acc := Acc + #10;
  Acc := Acc + S;
end;
procedure Chk(const Got, Exp: string);
begin
  if Got <> Exp then
  begin
    Inc(FailCount);
    WriteLn('FAIL');
    WriteLn(' exp=[', Exp, ']');
    WriteLn(' got=[', Got, ']');
  end
  else
    Inc(PassCount);
end;
function Hex2D(V: Integer): string;
const HD: string = '0123456789abcdef';
begin
  Result := HD[(V shr 4) + 1] + HD[(V and 15) + 1];
end;
function BytesReprOfStr(const B: string): string;
var J, V: Integer; Q: Char; HasSq, HasDq: Boolean;
begin
  HasSq := False; HasDq := False;
  for J := 1 to System.Length(B) do
  begin
    if B[J] = Chr(39) then HasSq := True;
    if B[J] = '"' then HasDq := True;
  end;
  if HasSq and (not HasDq) then Q := '"' else Q := Chr(39);
  Result := 'b' + Q;
  for J := 1 to System.Length(B) do
  begin
    V := Byte(B[J]);
    if V = Byte(Q) then Result := Result + '\' + Q
    else if V = 92 then Result := Result + '\\'
    else if V = 10 then Result := Result + '\n'
    else if V = 13 then Result := Result + '\r'
    else if V = 9 then Result := Result + '\t'
    else if (V >= 32) and (V < 127) then Result := Result + Chr(V)
    else Result := Result + '\x' + Hex2D(V);
  end;
  Result := Result + Q;
end;
function BoolStr(B: Boolean): string;
begin
  if B then Result := 'True' else Result := 'False';
end;
procedure MakePipe;
var Fds: array[0..1] of Longint;
begin
  c_pipeD(@Fds[0]);
  Rec.ReadFd := Fds[0];
  Rec.WriteFd := Fds[1];
end;
function FutOf(const Name: string): TFuture;
begin
  if Name = 'F1' then Result := Fut1
  else if Name = 'F2' then Result := Fut2
  else Result := Fut3;
end;
function CbOf(const Name: string): TAsyncCallbackMethod;
begin
  if Name = 'cb_raise' then Result := @Rec.CbRaise
  else if Name = 'cb_stop' then Result := @Rec.CbStop
  else if Name = 'cb_set' then Result := @Rec.CbSet
  else if Name = 'cb_nested' then Result := @Rec.CbNested
  else if Name = 'cb_read' then Result := @Rec.CbRead
  else if Name = 'cb_write_ready' then Result := @Rec.CbWriteReady
  else if Name = 'cb_writedata' then Result := @Rec.CbWriteData
  else Result := @Rec.Cb;
end;
function DoneCbOf(const Name: string): TDoneCallbackMethod;
begin
  if Name = 'sleep_done' then Result := @Rec.SleepDone
  else Result := @Rec.DoneCb;
end;
function TimeoutsRepr: string;
var J: Integer;
begin
  Result := '[';
  for J := 0 to High(Poller.Timeouts) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + Poller.Timeouts[J];
  end;
  Result := Result + ']';
end;

begin
  PassCount := 0;
  FailCount := 0;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb'), ['a']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb'), ['b']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb_set'), ['F1=done-result']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'cb a' + Chr(10) + 'cb b' + Chr(10) + 'cb F1=done-result' + Chr(10) + 'run ''done-result''' + Chr(10) + 'timeouts [0, 0]' + Chr(10) + 'logical 1000.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallLater(0.5, CbOf('cb'), ['late']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallLater(0.25, CbOf('cb'), ['early']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallLater(1.5, CbOf('cb_set'), ['F1=r2']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'cb early' + Chr(10) + 'cb late' + Chr(10) + 'cb F1=r2' + Chr(10) + 'run ''r2''' + Chr(10) + 'timeouts [0.25, 0.25, 1.0, 0]' + Chr(10) + 'logical 1001.5');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    TH1 := Cli.CallLater(5.0, CbOf('cb'), ['never']);
    TH1.Cancel;
    AddLog('cancelled ' + BoolStr(TH1.Cancelled));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb_set'), ['F1=x']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'cancelled True' + Chr(10) + 'cb F1=x' + Chr(10) + 'run ''x''' + Chr(10) + 'timeouts [0, 0]' + Chr(10) + 'logical 1000.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    H1 := Cli.CallSoon(CbOf('cb'), ['x']);
    H1.Cancel;
    AddLog('cancelled ' + BoolStr(H1.Cancelled));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb_set'), ['F1=x']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'cancelled True' + Chr(10) + 'cb F1=x' + Chr(10) + 'run ''x''' + Chr(10) + 'timeouts [0, 0]' + Chr(10) + 'logical 1000.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('result ' + PythonReprStr(FutOf('F1').GetResult));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    EX1 := FutOf('F1').ExceptionValue;
    if EX1 = nil then AddLog('exc None')
    else AddLog('exc ' + ExcNameOf(EX1) + ' ' + EX1.Message);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    FutOf('F1').SetResult('v');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    FutOf('F1').SetResult('w');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('result ' + PythonReprStr(FutOf('F1').GetResult));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('state done=' + BoolStr(FutOf('F1').Done) + ' cancelled=' + BoolStr(FutOf('F1').Cancelled));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    EX1 := FutOf('F1').ExceptionValue;
    if EX1 = nil then AddLog('exc None')
    else AddLog('exc ' + ExcNameOf(EX1) + ' ' + EX1.Message);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Fut2 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    FutOf('F2').SetException(ETestValueError.Create('bad'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    EX1 := FutOf('F2').ExceptionValue;
    if EX1 = nil then AddLog('exc None')
    else AddLog('exc ' + ExcNameOf(EX1) + ' ' + EX1.Message);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('result ' + PythonReprStr(FutOf('F2').GetResult));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Fut3 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('cancel ' + BoolStr(FutOf('F3').Cancel));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('state done=' + BoolStr(FutOf('F3').Done) + ' cancelled=' + BoolStr(FutOf('F3').Cancelled));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('result ' + PythonReprStr(FutOf('F3').GetResult));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    EX1 := FutOf('F3').ExceptionValue;
    if EX1 = nil then AddLog('exc None')
    else AddLog('exc ' + ExcNameOf(EX1) + ' ' + EX1.Message);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    FutOf('F3').SetResult('z');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'ERR InvalidStateError Result is not set.' + Chr(10) + 'ERR InvalidStateError Exception is not set.' + Chr(10) + 'ERR InvalidStateError invalid state' + Chr(10) + 'result ''v''' + Chr(10) + 'state done=True cancelled=False' + Chr(10) + 'exc None' + Chr(10) + 'exc ValueError bad' + Chr(10) + 'ERR ValueError bad' + Chr(10) + 'cancel True' + Chr(10) + 'state done=True cancelled=True' + Chr(10) + 'ERR CancelledError ' + Chr(10) + 'ERR CancelledError ' + Chr(10) + 'ERR InvalidStateError invalid state' + Chr(10) + 'timeouts []' + Chr(10) + 'logical 1000.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    FutOf('F1').AddDoneCallback(DoneCbOf('done_cb'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    FutOf('F1').SetResult('x');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Fut2 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb'), ['a']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb_set'), ['F2=g']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F2'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Fut3 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    FutOf('F3').AddDoneCallback(DoneCbOf('done_cb'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog(Format('removed %d', [FutOf('F3').RemoveDoneCallback(DoneCbOf('done_cb'))]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    FutOf('F3').SetResult('y');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('result ' + PythonReprStr(FutOf('F3').GetResult));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'done_cb ''x''' + Chr(10) + 'cb a' + Chr(10) + 'cb F2=g' + Chr(10) + 'run ''g''' + Chr(10) + 'removed 1' + Chr(10) + 'result ''y''' + Chr(10) + 'timeouts [0, 0]' + Chr(10) + 'logical 1000.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  Cli.ExceptionHandler := @Rec.ExcHandler;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb_raise'), ['cb boom']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb'), ['after']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb_set'), ['F1=ok']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'handler ValueError cb boom' + Chr(10) + 'cb after' + Chr(10) + 'cb F1=ok' + Chr(10) + 'run ''ok''' + Chr(10) + 'timeouts [0, 0]' + Chr(10) + 'logical 1000.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb_stop'), ['stopnow']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'cb stopnow' + Chr(10) + 'ERR RuntimeError Event loop stopped before Future completed.' + Chr(10) + 'timeouts [0]' + Chr(10) + 'logical 1000.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Fut2 := Cli.Sleep(0.5);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    FutOf('F2').AddDoneCallback(DoneCbOf('sleep_done'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallLater(0.75, CbOf('cb_set'), ['F1=slept-result']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'slept' + Chr(10) + 'cb F1=slept-result' + Chr(10) + 'run ''slept-result''' + Chr(10) + 'timeouts [0.5, 0, 0.25, 0]' + Chr(10) + 'logical 1000.75');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.Close;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb'), ['a']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'ERR RuntimeError Event loop is closed' + Chr(10) + 'ERR RuntimeError Event loop is closed' + Chr(10) + 'timeouts []' + Chr(10) + 'logical 1000.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb_nested'), ['']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb_set'), ['F1=n']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'nested This event loop is already running' + Chr(10) + 'cb F1=n' + Chr(10) + 'run ''n''' + Chr(10) + 'timeouts [0, 0]' + Chr(10) + 'logical 1000.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallAt(Cli.Time + 2.0, CbOf('cb'), ['at2']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallLater(3.0, CbOf('cb_set'), ['F1=t']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('time ' + PythonFloatRepr(Cli.Time));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'cb at2' + Chr(10) + 'cb F1=t' + Chr(10) + 'run ''t''' + Chr(10) + 'time 1003.0' + Chr(10) + 'timeouts [2.0, 1.0, 0]' + Chr(10) + 'logical 1003.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    MakePipe;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.AddReader(Rec.ReadFd, CbOf('cb_read'), ['']);
    AddLog('add_reader ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb_writedata'), ['']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'add_reader ok' + Chr(10) + 'wrote-data' + Chr(10) + 'read b''hello''' + Chr(10) + 'run ''got''' + Chr(10) + 'timeouts [0, None, 0]' + Chr(10) + 'logical 1000.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    MakePipe;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.AddWriter(Rec.WriteFd, CbOf('cb_write_ready'), ['']);
    AddLog('add_writer ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'add_writer ok' + Chr(10) + 'writable' + Chr(10) + 'remove True' + Chr(10) + 'run ''wrote''' + Chr(10) + 'timeouts [None, 0]' + Chr(10) + 'logical 1000.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    MakePipe;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.AddReader(Rec.ReadFd, CbOf('cb_read'), ['']);
    AddLog('add_reader ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('remove_reader ' + BoolStr(Cli.RemoveReader(Rec.ReadFd)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('remove_reader ' + BoolStr(Cli.RemoveReader(Rec.ReadFd)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb_writedata'), ['']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb_set'), ['F1=done']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'add_reader ok' + Chr(10) + 'remove_reader True' + Chr(10) + 'remove_reader False' + Chr(10) + 'wrote-data' + Chr(10) + 'cb F1=done' + Chr(10) + 'run ''done''' + Chr(10) + 'timeouts [0, 0]' + Chr(10) + 'logical 1000.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := nil; Fut2 := nil; Fut3 := nil;
  try
    Fut1 := Cli.CreateFuture;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    MakePipe;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.AddReader(Rec.ReadFd, CbOf('cb'), ['first']);
    AddLog('add_reader ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.AddReader(Rec.ReadFd, CbOf('cb_read'), ['']);
    AddLog('add_reader ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.CallSoon(CbOf('cb_writedata'), ['']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('run ' + PythonReprStr(Cli.RunUntilComplete(FutOf('F1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('timeouts ' + TimeoutsRepr);
  AddLog('logical ' + PythonFloatRepr(Cli.Time));
  Chk(Acc, 'add_reader ok' + Chr(10) + 'add_reader ok' + Chr(10) + 'wrote-data' + Chr(10) + 'read b''hello''' + Chr(10) + 'run ''got''' + Chr(10) + 'timeouts [0, None, 0]' + Chr(10) + 'logical 1000.0');
  Fut1.Free; Fut2.Free; Fut3.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;

  { Manual: default exception handler records count/info. }
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := Cli.CreateFuture;
  Cli.CallSoon(@Rec.CbRaise, ['cb boom']);
  Cli.CallSoon(@Rec.CbSet, ['F1=ok']);
  Cli.RunUntilComplete(Fut1);
  Chk(IntToStr(Cli.ExceptionCount) + ' ' + Cli.LastExceptionInfo,
    '1 ETestValueError: cb boom');
  Acc := 'x ' + IntToStr(Cli.ExceptionCount);
  Chk(Cli.LastExceptionMessage, 'Exception in callback <handle>');
  Fut1.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  { Manual: Sleep future completes with empty-string result
    after one timer poll step. }
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollIoFunc := @Poller.PollIo;
  Rec := TRec.Create;
  Rec.Loop := Cli;
  Fut1 := Cli.Sleep(0.25);
  Chk(Cli.RunUntilComplete(Fut1), '');
  Chk(TimeoutsRepr, '[0.25, 0]');
  Fut1.Free;
  Cli.Free;
  Rec.Free;
  Poller.Free;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
