program test_Signal;

{ Console test runner for Signal. Expected values from
  real CPython 3.12 signal probed 2026-12-13.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, Classes, BaseUnix, PyTypes, Signal;
var Acc: string;
var Expected: string;
var PassCount, FailCount: Integer;
var Seen: TIntArray;
var D: TSignalDisposition;
var Name: string;
var Num, I, Rc, NN: Integer;
var Ok: Boolean;
var Fds: array[0..1] of Integer;
var B: Byte;
type
  TRec = class
  public
    procedure Handle(Signum: Integer);
  end;
procedure TRec.Handle(Signum: Integer);
begin
  SetLength(Seen, System.Length(Seen) + 1);
  Seen[High(Seen)] := Signum;
end;
var Rec: TRec;
function KindName(K: TSignalHandlerKind): string;
begin
  case K of
    shDefault: Result := 'SIG_DFL';
    shIgnore: Result := 'SIG_IGN';
    shHandler: Result := 'callable';
    shDefaultIntHandler: Result := 'default_int_handler';
  else
    Result := '?';
  end;
end;
procedure AddLog(const S: string);
begin
  if Acc <> '' then Acc := Acc + #10;
  Acc := Acc + S;
end;
function SeenRepr: string;
var J: Integer;
begin
  Result := '[';
  for J := 0 to High(Seen) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + IntToStr(Seen[J]);
  end;
  Result := Result + ']';
end;
function BoolStr(B: Boolean): string;
begin
  if B then Result := 'True' else Result := 'False';
end;
function ErrText(E: Exception): string;
begin
  if E is ESignalValueError then
    Result := 'ERR ValueError ' + E.Message
  else if E is ESignalOSError then
    Result := 'ERR OSError ' + E.Message
  else if E is ESignalKeyboardInterrupt then
    Result := 'ERR KeyboardInterrupt ' + E.Message
  else
    Result := 'ERR Other ' + E.ClassName + ' ' + E.Message;
end;
procedure ErrLog(E: Exception);
begin
  if E is ESignalValueError then
    AddLog('ERR ValueError ' + E.Message)
  else if E is ESignalOSError then
    AddLog('ERR OSError ' + E.Message)
  else if E is ESignalKeyboardInterrupt then
    AddLog('ERR KeyboardInterrupt ' + E.Message)
  else
    AddLog('ERR Other ' + E.ClassName + ' ' + E.Message);
end;
begin
  Acc := '';
  PassCount := 0;
  FailCount := 0;
  Rec := TRec.Create;
  Seen := nil;
  for I := 0 to NSIG - 1 do
  begin
    Ok := SignalNameOf(I, Name);
    if Ok then
    begin
      if SignalNumberOf(Name, Num) then
        AddLog(Format('num %d %s %d', [I, Name, Num]))
      else
        AddLog(Format('num %d %s ERR', [I, Name]));
    end
    else
      AddLog('num ' + IntToStr(I) + ' ERR ValueError ' + IntToStr(I) + ' is not a valid Signals');
  end;
  AddLog('intkind ' + KindName(SignalGetSignal(SIG_INT).Kind));
  AddLog('usr1kind ' + KindName(SignalGetSignal(SIG_USR1).Kind));
  Seen := nil;
  D := SignalSetHandler(SIG_USR1, @Rec.Handle);
  AddLog('prev ' + KindName(D.Kind));
  AddLog('now ' + KindName(SignalGetSignal(SIG_USR1).Kind));
  RaiseSignal(SIG_USR1);
  RaiseSignal(SIG_USR1);
  NN := PollSignals;
  AddLog('seen ' + SeenRepr);
  D := SignalSetIgnore(SIG_USR1);
  AddLog('prev2 callable=' + BoolStr(D.Kind = shHandler));
  RaiseSignal(SIG_USR1);
  NN := PollSignals;
  AddLog('seen2 ' + SeenRepr);
  SignalSetDefault(SIG_USR1);
  AddLog('restored ' + KindName(SignalGetSignal(SIG_USR1).Kind));
  try
    RaiseSignal(SIG_INT);
    NN := PollSignals;
    AddLog('int no-raise');
  except
    on E: ESignalKeyboardInterrupt do
      AddLog('int KeyboardInterrupt');
  end;
  Seen := nil;
  SignalSetHandler(SIG_INT, @Rec.Handle);
  RaiseSignal(SIG_INT);
  NN := PollSignals;
  AddLog('intseen ' + SeenRepr);
  SignalSignal(SIG_INT, SignalDisposeDefault);
  try
    SignalSignal(999, SignalDisposeDefault);
    AddLog('signal999 ok');
  except on E: Exception do AddLog('signal999 ' + ErrText(E));
  end;
  try
    SignalSignal(-1, SignalDisposeDefault);
    AddLog('signalneg ok');
  except on E: Exception do AddLog('signalneg ' + ErrText(E));
  end;
  try
    D := SignalGetSignal(999);
    AddLog('getsignal999 ok');
  except on E: Exception do AddLog('getsignal999 ' + ErrText(E));
  end;
  try
    SignalSignal(SIG_KILL, SignalDisposeDefault);
    AddLog('sigkill ok');
  except on E: Exception do AddLog('sigkill ' + ErrText(E));
  end;
  try
    SignalSignal(SIG_STOP, SignalDisposeDefault);
    AddLog('sigstop ok');
  except on E: Exception do AddLog('sigstop ' + ErrText(E));
  end;
  try
    RaiseSignal(999);
    AddLog('raise999 ok');
  except on E: Exception do AddLog('raise999 ' + ErrText(E));
  end;
  AddLog('alarm0 ' + IntToStr(SignalAlarm(0)));
  SignalResetForTest;
  FpPipe(Fds);
  Rc := SignalSetWakeupFd(Fds[1]);
  Seen := nil;
  SignalSetHandler(SIG_USR1, @Rec.Handle);
  RaiseSignal(SIG_USR1);
  NN := PollSignals;
  B := 0;
  if FpRead(Fds[0], @B, 1) = 1 then
    ;
  AddLog(Format('wake prev=%d byte=%d seen=%s', [Rc, B, SeenRepr]));
  SignalSetWakeupFd(-1);
  SignalSetDefault(SIG_USR1);
  FpClose(Fds[0]);
  FpClose(Fds[1]);
  SignalResetForTest;
  Rec.Free;
{$IFDEF LINUX}
  Expected := 'num 0 ERR ValueError 0 is not a valid Signals' + Chr(10) + 'num 1 SIGHUP 1' + Chr(10) + 'num 2 SIGINT 2' + Chr(10) + 'num 3 SIGQUIT 3' + Chr(10) + 'num 4 SIGILL 4' + Chr(10) + 'num 5 SIGTRAP 5' + Chr(10) + 'num 6 SIGABRT 6' + Chr(10) + 'num 7 SIGBUS 7' + Chr(10) + 'num 8 SIGFPE 8' + Chr(10) + 'num 9 SIGKILL 9' + Chr(10) + 'num 10 SIGUSR1 10' + Chr(10) + 'num 11 SIGSEGV 11' + Chr(10) + 'num 12 SIGUSR2 12' + Chr(10) + 'num 13 SIGPIPE 13' + Chr(10) + 'num 14 SIGALRM 14' + Chr(10) + 'num 15 SIGTERM 15' + Chr(10) + 'num 16 SIGSTKFLT 16' + Chr(10) + 'num 17 SIGCHLD 17' + Chr(10) + 'num 18 SIGCONT 18' + Chr(10) + 'num 19 SIGSTOP 19' + Chr(10) + 'num 20 SIGTSTP 20' + Chr(10) + 'num 21 SIGTTIN 21' + Chr(10) + 'num 22 SIGTTOU 22' + Chr(10) + 'num 23 SIGURG 23' + Chr(10) + 'num 24 SIGXCPU 24' + Chr(10) + 'num 25 SIGXFSZ 25' + Chr(10) + 'num 26 SIGVTALRM 26' + Chr(10) + 'num 27 SIGPROF 27' + Chr(10) + 'num 28 SIGWINCH 28' + Chr(10) + 'num 29 SIGIO 29' + Chr(10) + 'num 30 SIGPWR 30' + Chr(10) + 'num 31 SIGSYS 31';
  for I := 32 to 33 do
    Expected := Expected + Chr(10) + 'num ' + IntToStr(I) +
      ' ERR ValueError ' + IntToStr(I) + ' is not a valid Signals';
  Expected := Expected + Chr(10) + 'num 34 SIGRTMIN 34';
  for I := 35 to 63 do
    Expected := Expected + Chr(10) + 'num ' + IntToStr(I) +
      ' ERR ValueError ' + IntToStr(I) + ' is not a valid Signals';
  Expected := Expected + Chr(10) + 'num 64 SIGRTMAX 64';
  Expected := Expected + Chr(10) + 'intkind default_int_handler' + Chr(10) + 'usr1kind SIG_DFL' + Chr(10) + 'prev SIG_DFL' + Chr(10) + 'now callable' + Chr(10) + 'seen [10, 10]' + Chr(10) + 'prev2 callable=True' + Chr(10) + 'seen2 [10, 10]' + Chr(10) + 'restored SIG_DFL' + Chr(10) + 'int KeyboardInterrupt' + Chr(10) + 'intseen [2]' + Chr(10) + 'signal999 ERR ValueError signal number out of range' + Chr(10) + 'signalneg ERR ValueError signal number out of range' + Chr(10) + 'getsignal999 ERR ValueError signal number out of range' + Chr(10) + 'sigkill ERR OSError [Errno 22] Invalid argument' + Chr(10) + 'sigstop ERR OSError [Errno 22] Invalid argument' + Chr(10) + 'raise999 ERR OSError [Errno 22] Invalid argument' + Chr(10) + 'alarm0 0' + Chr(10) + 'wake prev=-1 byte=10 seen=[10]';
{$ELSE}
  Expected := 'num 0 ERR ValueError 0 is not a valid Signals' + Chr(10) + 'num 1 SIGHUP 1' + Chr(10) + 'num 2 SIGINT 2' + Chr(10) + 'num 3 SIGQUIT 3' + Chr(10) + 'num 4 SIGILL 4' + Chr(10) + 'num 5 SIGTRAP 5' + Chr(10) + 'num 6 SIGABRT 6' + Chr(10) + 'num 7 SIGEMT 7' + Chr(10) + 'num 8 SIGFPE 8' + Chr(10) + 'num 9 SIGKILL 9' + Chr(10) + 'num 10 SIGBUS 10' + Chr(10) + 'num 11 SIGSEGV 11' + Chr(10) + 'num 12 SIGSYS 12' + Chr(10) + 'num 13 SIGPIPE 13' + Chr(10) + 'num 14 SIGALRM 14' + Chr(10) + 'num 15 SIGTERM 15' + Chr(10) + 'num 16 SIGURG 16' + Chr(10) + 'num 17 SIGSTOP 17' + Chr(10) + 'num 18 SIGTSTP 18' + Chr(10) + 'num 19 SIGCONT 19' + Chr(10) + 'num 20 SIGCHLD 20' + Chr(10) + 'num 21 SIGTTIN 21' + Chr(10) + 'num 22 SIGTTOU 22' + Chr(10) + 'num 23 SIGIO 23' + Chr(10) + 'num 24 SIGXCPU 24' + Chr(10) + 'num 25 SIGXFSZ 25' + Chr(10) + 'num 26 SIGVTALRM 26' + Chr(10) + 'num 27 SIGPROF 27' + Chr(10) + 'num 28 SIGWINCH 28' + Chr(10) + 'num 29 SIGINFO 29' + Chr(10) + 'num 30 SIGUSR1 30' + Chr(10) + 'num 31 SIGUSR2 31' + Chr(10) + 'intkind default_int_handler' + Chr(10) + 'usr1kind SIG_DFL' + Chr(10) + 'prev SIG_DFL' + Chr(10) + 'now callable' + Chr(10) + 'seen [30, 30]' + Chr(10) + 'prev2 callable=True' + Chr(10) + 'seen2 [30, 30]' + Chr(10) + 'restored SIG_DFL' + Chr(10) + 'int KeyboardInterrupt' + Chr(10) + 'intseen [2]' + Chr(10) + 'signal999 ERR ValueError signal number out of range' + Chr(10) + 'signalneg ERR ValueError signal number out of range' + Chr(10) + 'getsignal999 ERR ValueError signal number out of range' + Chr(10) + 'sigkill ERR OSError [Errno 22] Invalid argument' + Chr(10) + 'sigstop ERR OSError [Errno 22] Invalid argument' + Chr(10) + 'raise999 ERR OSError [Errno 22] Invalid argument' + Chr(10) + 'alarm0 0' + Chr(10) + 'wake prev=-1 byte=30 seen=[30]';
{$ENDIF}
  if Acc <> Expected then
  begin
    WriteLn('MISMATCH');
    WriteLn(' exp=[', Expected, ']');
    WriteLn(' got=[', Acc, ']');
    Inc(FailCount);
  end
  else
    Inc(PassCount);
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
