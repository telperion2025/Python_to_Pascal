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
    procedure Poll(Timeout: Double; HasTimeout: Boolean);
  end;
  TRec = class
    Loop: TAsyncLoop;
    procedure Cb(const Args: TStringArray);
    procedure CbRaise(const Args: TStringArray);
    procedure CbStop(const Args: TStringArray);
    procedure CbSet(const Args: TStringArray);
    procedure CbNested(const Args: TStringArray);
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
procedure TPoller.Poll(Timeout: Double; HasTimeout: Boolean);
var S: string;
begin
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
end;
function ExcNameOf(E: Exception): string;
begin
  if E is ETestValueError then Result := 'ValueError'
  else if E is EAsyncInvalidStateError then Result := 'InvalidStateError'
  else if E is EAsyncCancelledError then Result := 'CancelledError'
  else if E is EAsyncRuntimeError then Result := 'RuntimeError'
  else Result := E.ClassName;
end;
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
function BoolStr(B: Boolean): string;
begin
  if B then Result := 'True' else Result := 'False';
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
  Cli.PollFunc := @Poller.Poll;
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
  Cli.PollFunc := @Poller.Poll;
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
  Cli.PollFunc := @Poller.Poll;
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
  Cli.PollFunc := @Poller.Poll;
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
  Cli.PollFunc := @Poller.Poll;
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
  Cli.PollFunc := @Poller.Poll;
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
  Cli.PollFunc := @Poller.Poll;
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
  Cli.PollFunc := @Poller.Poll;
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
  Cli.PollFunc := @Poller.Poll;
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
  Cli.PollFunc := @Poller.Poll;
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
  Cli.PollFunc := @Poller.Poll;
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
  Cli.PollFunc := @Poller.Poll;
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

  { Manual: default exception handler records count/info. }
  Acc := '';
  Poller := TPoller.Create;
  Poller.Logical := 1000.0;
  Poller.Timeouts := nil;
  Cli := TAsyncLoop.Create;
  Cli.TimeFunc := @Poller.GetTime;
  Cli.PollFunc := @Poller.Poll;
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
  Cli.PollFunc := @Poller.Poll;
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
