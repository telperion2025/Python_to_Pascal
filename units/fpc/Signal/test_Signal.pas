program test_Signal;

{ Golden tests for Signal: 700 scripted sessions recorded from CPython
  3.12.13 by src/signal_goldens.py (see that script for the op
  language), run on Linux. On Windows a host check covers the C-runtime
  backend with CPython's Windows rules. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  SysUtils, PyTypes, TestKit, {$IFDEF LINUX}BaseUnix,{$ENDIF} Os, Sys,
  Signal;

{$IFDEF LINUX}
{$I signal_goldens.inc}
{$ENDIF}

type
  EBoom = class(Exception);

  THandlers = class
    procedure Unset(Signum: Integer);
    procedure H1(Signum: Integer);
    procedure H2(Signum: Integer);
    procedure H3(Signum: Integer);
  end;

var
  Log: string;
  Hs: THandlers;

procedure AddLog(const S: string);
begin
  if Log <> '' then
    Log := Log + ' ';
  Log := Log + S;
end;

{ takes the handler of SIGTERM away while that signal waits }
procedure THandlers.Unset(Signum: Integer);
begin
  AddLog('unset:' + IntToStr(Signum));
  Signal.SignalSetDefault(SIG_TERM);
end;

procedure THandlers.H1(Signum: Integer);
begin
  AddLog('h1:' + IntToStr(Signum));
end;

procedure THandlers.H2(Signum: Integer);
begin
  AddLog('h2:' + IntToStr(Signum));
end;

procedure THandlers.H3(Signum: Integer);
begin
  AddLog('h3:' + IntToStr(Signum));
  raise EBoom.Create('boom');
end;

function HName(const D: TSignalDisposition): string;
var
  M: TMethod;
begin
  case D.Kind of
    shDefault: Result := 'DFL';
    shIgnore: Result := 'IGN';
    shDefaultIntHandler: Result := 'dih';
    shNone: Result := 'None';
  else
    begin
      M := TMethod(D.Handler);
      if M.Code = Pointer(@THandlers.H1) then
        Result := 'h1'
      else if M.Code = Pointer(@THandlers.H2) then
        Result := 'h2'
      else if M.Code = Pointer(@THandlers.H3) then
        Result := 'h3'
      else
        Result := '?';
    end;
  end;
end;

function Disp(const Tok: string): TSignalDisposition;
begin
  if Tok = 'DFL' then
    Result := SignalDisposeDefault
  else if Tok = 'IGN' then
    Result := SignalDisposeIgnore
  else if Tok = 'dih' then
    Result := SignalDisposeIntHandler
  else if Tok = 'h1' then
    Result := SignalDisposeHandler(@Hs.H1)
  else if Tok = 'h2' then
    Result := SignalDisposeHandler(@Hs.H2)
  else if Tok = 'h3' then
    Result := SignalDisposeHandler(@Hs.H3)
  else
    { 'bad': a non-callable object }
    Result := SignalDisposeNone;
end;

function TSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start);
      Inc(N);
      Start := I + 1;
    end;
end;

function Lst(const A: TIntArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + IntToStr(A[I]);
  end;
end;

{$IFDEF LINUX}
var
  NbR, NbW, BlkR, BlkW: Integer;
  MyPid: Integer;
  MyUid: LongWord;

function Ints(const S: string): TIntArray;
var
  T: TStringArray;
  I, N: Integer;
begin
  Result := nil;
  T := TSplit(S, ',');
  N := 0;
  for I := 0 to High(T) do
    if T[I] <> '' then
    begin
      SetLength(Result, N + 1);
      Result[N] := StrToInt(T[I]);
      Inc(N);
    end;
end;

function PyFloat(const S: string): Double;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Result := StrToFloat(S, FS);
end;

function F1(D: Double): string;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Result := FormatFloat('0.0', D, FS);
end;

function FdName(Fd: Integer): string;
begin
  if Fd = NbW then
    Result := 'nb'
  else if Fd = BlkW then
    Result := 'blk'
  else
    Result := IntToStr(Fd);
end;

function FdOf(const Tok: string): Integer;
begin
  if Tok = 'nb' then
    Result := NbW
  else if Tok = 'blk' then
    Result := BlkW
  else
    Result := StrToInt(Tok);
end;

function InfoOut(const I: TSigInfo): string;
var
  P, U, B: string;
begin
  if I.Pid = MyPid then
    P := 'me'
  else
    P := IntToStr(I.Pid);
  if I.Uid = MyUid then
    U := 'me'
  else
    U := IntToStr(I.Uid);
  if I.Band = Int64(QWord(LongWord(MyPid)) or (QWord(MyUid) shl 32)) then
    B := 'me'
  else
    B := IntToStr(I.Band);
  Result := Format('%d %d %d %s %s %d %s', [I.Signo, I.Code, I.Errno, P,
    U, I.Status, B]);
end;

function Run1(const A: TStringArray): string;
var
  K, T: string;
  V: TItimerValue;
  Info: TSigInfo;
  Buf: array[0..99] of Byte;
  N, I: Integer;
begin
  K := A[0];
  Result := 'ok';
  if K = 'reset' then
    Exit;
  if K = 'sig' then
    Exit(HName(SignalSignal(StrToInt(A[1]), Disp(A[2]))));
  if K = 'get' then
    Exit(HName(SignalGetSignal(StrToInt(A[1]))));
  if K = 'raise' then
  begin
    RaiseSignal(StrToInt(A[1]));
    Exit;
  end;
  if K = 'pkill' then
  begin
    SignalPthreadKill(SignalThreadSelf, StrToInt(A[1]));
    Exit;
  end;
  if K = 'mask' then
    Exit(Lst(SignalPthreadSigmask(StrToInt(A[1]), Ints(A[2]))));
  if K = 'pending' then
    Exit(Lst(SignalSigpending));
  if K = 'wait' then
    Exit(IntToStr(SignalSigwait(Ints(A[1]))));
  if K = 'winfo' then
    Exit(InfoOut(SignalSigwaitinfo(Ints(A[1]))));
  if K = 'twait' then
  begin
    if SignalSigtimedwait(Ints(A[1]), PyFloat(A[2]), Info) then
      Exit(InfoOut(Info))
    else
      Exit('None');
  end;
  if K = 'strsig' then
  begin
    if SignalStrSignal(StrToInt(A[1]), T) then
      Exit('''' + T + '''')
    else
      Exit('None');
  end;
  if K = 'valid' then
    Exit(Lst(SignalValidSignals));
  if K = 'enum' then
    Exit(SignalRepr(StrToInt(A[1])));
  if K = 'alarm' then
    Exit(IntToStr(SignalAlarm(StrToInt(A[1]))));
  if K = 'setit' then
  begin
    V := SignalSetItimer(StrToInt(A[1]), PyFloat(A[2]), PyFloat(A[3]));
    Exit(F1(V.Delay) + ' ' + F1(V.Interval));
  end;
  if K = 'getit' then
  begin
    V := SignalGetItimer(StrToInt(A[1]));
    Exit(F1(V.Delay) + ' ' + F1(V.Interval));
  end;
  if K = 'sigint' then
  begin
    SignalSiginterrupt(StrToInt(A[1]), A[2] = '1');
    Exit;
  end;
  if K = 'wake' then
    Exit(FdName(SignalSetWakeupFd(FdOf(A[1]))));
  if K = 'readwake' then
  begin
    N := FpRead(NbR, Buf[0], 100);
    if N < 0 then
      Exit('empty');
    Result := '';
    for I := 0 to N - 1 do
    begin
      if I > 0 then
        Result := Result + ' ';
      Result := Result + IntToStr(Buf[I]);
    end;
    Exit;
  end;
  raise Exception.Create('unknown op ' + K);
end;

function FixFdMsg(const Msg: string): string;
var
  T: TStringArray;
begin
  Result := Msg;
  if Copy(Msg, 1, 7) = 'the fd ' then
  begin
    T := TSplit(Msg, ' ');
    Result := StringReplace(Msg, ' ' + T[2] + ' ',
      ' ' + FdName(StrToInt(T[2])) + ' ', []);
  end;
end;

function Run(const A: TStringArray): string;
begin
  Log := '';
  try
    Result := Run1(A);
  except
    on E: ESignalError do
      Result := 'ERR ' + E.PyName + ' ' + FixFdMsg(E.Message);
    on E: EBoom do
      Result := 'ERR RuntimeError ' + E.Message;
    on E: Exception do
    begin
      WriteLn('UNEXPECTED ', E.ClassName, ': ', E.Message);
      raise;
    end;
  end;
  if Log <> '' then
    Result := Result + ' |' + Log;
end;

const
  SIGS: array[0..12] of Integer = (1, 2, 10, 12, 14, 15, 17, 23, 28, 34,
    35, 40, 64);

procedure Cleanup;
var
  P: TIntArray;
  Info: TSigInfo;
  I: Integer;
begin
  SignalSetItimer(ITIMER_REAL, 0);
  SignalSetItimer(ITIMER_VIRTUAL, 0);
  SignalSetItimer(ITIMER_PROF, 0);
  SignalAlarm(0);
  SignalSetWakeupFd(-1);
  repeat
    P := SignalSigpending;
    if Length(P) = 0 then
      Break;
    SignalSigtimedwait(P, 0, Info);
  until False;
  for I := 0 to High(SIGS) do
    if SIGS[I] = 2 then
      SignalSignal(2, SignalDisposeIntHandler)
    else
      SignalSetDefault(SIGS[I]);
  SignalPthreadSigmask(SIG_SETMASK, []);
  FpClose(NbR);
  FpClose(NbW);
  FpClose(BlkR);
  FpClose(BlkW);
end;

procedure NewPipes;
var
  P: TFilDes;
begin
  FpPipe(P);
  NbR := P[0];
  NbW := P[1];
  FpFcntl(NbR, F_SETFL, FpFcntl(NbR, F_GETFL) or O_NONBLOCK);
  FpFcntl(NbW, F_SETFL, FpFcntl(NbW, F_GETFL) or O_NONBLOCK);
  FpPipe(P);
  BlkR := P[0];
  BlkW := P[1];
end;

procedure TestGoldens;
var
  C, J: Integer;
  Ops, Exp, Got: TStringArray;
begin
  MyPid := FpGetpid;
  MyUid := FpGetuid;
  for C := 0 to SgGoldenCount - 1 do
  begin
    if (GetEnvironmentVariable('SGCASE') <> '') and
      (IntToStr(C) <> GetEnvironmentVariable('SGCASE')) then
      Continue;
    Ops := TSplit(SgGoldenOps[C], #2);
    Exp := TSplit(SgGoldenExpected[C], #2);
    Got := nil;
    SetLength(Got, Length(Ops));
    NewPipes;
    for J := 0 to High(Ops) do
      Got[J] := Run(TSplit(Ops[J], #1));
    Cleanup;
    for J := 0 to High(Ops) do
      if (J > High(Exp)) or (Got[J] <> Exp[J]) then
      begin
        if J <= High(Exp) then
          CheckStr(Exp[J], Got[J], Format('golden %d op %d [%s]',
            [C, J, StringReplace(Ops[J], #1, ' ', [rfReplaceAll])]))
        else
          Check(False, Format('golden %d op %d: no expected value', [C, J]));
        Break;
      end
      else
        Check(True, '');
  end;
  WriteLn('golden cases run: ', SgGoldenCount);
end;
{$ENDIF}

{ sys.unraisablehook }
procedure LogUnraisable(const Args: TUnraisableHookArgs);
begin
  AddLog('[' + Args.Exc.TypeName + ': ' +
    Exception(Args.Exc.Value).Message + ' (' + Args.ErrMsg + ')]');
end;

{ what a thread other than the main thread gets }
function OtherThread(Parameter: Pointer): PtrInt;

  procedure Refused(const What, Want: string; Wakeup: Boolean;
    Signum: Integer);
  var
    Got: string;
  begin
    Got := 'nothing';
    try
      if Wakeup then
        Signal.SignalSetWakeupFd(Signum)
      else
        Signal.SignalSetDefault(Signum);
    except
      on E: ESignalValueError do
        Got := E.Message;
    end;
    AddLog(What + BoolToStr(Got = Want, '+', '-'));
  end;

const
  MAIN_ONLY = ' only works in main thread of the main interpreter';
begin
  Refused('signal', 'signal' + MAIN_ONLY, False, SIG_TERM);
  Refused('wakeup', 'set_wakeup_fd' + MAIN_ONLY, True, -1);
  { the signal comes, but its handler does not run here }
  Signal.RaiseSignal(SIG_TERM);
  AddLog('raised');
  Result := 0;
end;

{ the rules about the main thread; the reports are those of CPython }
procedure TestThreads;
var
  Id: TThreadID;
begin
  Log := '';
  Signal.SignalSetHandler(SIG_TERM, @Hs.H1);
  Id := BeginThread(@OtherThread, nil);
  WaitForThreadTerminate(Id, 0);
  CloseThread(Id);
  AddLog('joined');
  SignalCheckSignals;
  TestKit.CheckStr('signal+ wakeup+ raised joined h1:15', Log, 'threads');
  Signal.SignalSetDefault(SIG_TERM);
end;

{ what sys.unraisablehook gets }
procedure TestUnraisable;
const
  WRITING = 'Exception ignored when trying to write to the signal wakeup fd';
var
  Fds: array[0..1] of Integer;
  Old: TUnraisableHook;
  {$IFDEF LINUX}
  Block: TByteArray;
  Mask: TIntArray;
  Warn: Boolean;
  Want: string;
  {$ENDIF}
begin
  Old := SysUnraisableHook;
  SysUnraisableHook := @LogUnraisable;
  Os.OsPipe(Fds[0], Fds[1]);
  Signal.SignalSetHandler(SIG_TERM, @Hs.H1);
  {$IFDEF LINUX}
  Os.OsSetBlocking(Fds[1], False);
  Block := nil;
  SetLength(Block, 4096);
  try
    while True do
      Os.OsWrite(Fds[1], Block);
  except
    on Exception do ;
  end;
  for Warn := False to True do
  begin
    Log := '';
    Signal.SignalSetWakeupFd(Fds[1], Warn);
    Signal.RaiseSignal(SIG_TERM);
    Want := 'h1:15';
    if Warn then
      Want := '[BlockingIOError: [Errno 11] Resource temporarily ' +
        'unavailable (' + WRITING + ')] ' + Want;
    TestKit.CheckStr(Want, Log, 'a full pipe');
  end;
  {$ENDIF}
  { a closed descriptor is always told }
  Signal.SignalSetWakeupFd(Fds[1], False);
  Os.OsClose(Fds[1]);
  Log := '';
  Signal.RaiseSignal(SIG_TERM);
  TestKit.CheckStr('[OSError: [Errno 9] Bad file descriptor (' + WRITING +
    ')] h1:15', Log, 'a closed pipe');
  Signal.SignalSetWakeupFd(-1);
  Os.OsClose(Fds[0]);
  {$IFDEF LINUX}
  { SIGUSR1 comes first and takes the handler of SIGTERM away }
  Log := '';
  Signal.SignalSetHandler(SIG_USR1, @Hs.Unset);
  Mask := Signal.SignalPthreadSigmask(SIG_BLOCK, [SIG_USR1, SIG_TERM]);
  FpKill(FpGetPid, SIG_USR1);
  FpKill(FpGetPid, SIG_TERM);
  Signal.SignalPthreadSigmask(SIG_SETMASK, Mask);
  TestKit.CheckStr('unset:10 [OSError: Signal 15 ignored due to race ' +
    'condition ()]',
    Log, 'a handler that has gone');
  Signal.SignalSetDefault(SIG_USR1);
  {$ENDIF}
  Signal.SignalSetDefault(SIG_TERM);
  SysUnraisableHook := Old;
end;

procedure TestHost;
var
  T: string;
  N: Integer;
  Caught: Boolean;
begin
  { start-up state }
  CheckStr('dih', HName(SignalGetSignal(SIG_INT)), 'SIGINT handler');
  CheckStr('DFL', HName(SignalGetSignal(SIG_TERM)), 'SIGTERM default');
  { a Python handler runs from raise_signal }
  Log := '';
  CheckStr('DFL', HName(SignalSetHandler(SIG_TERM, @Hs.H1)), 'set');
  RaiseSignal(SIG_TERM);
  CheckStr('h1:' + IntToStr(SIG_TERM), Log, 'handler ran');
  CheckStr('h1', HName(SignalSetDefault(SIG_TERM)), 'restore');
  Caught := False;
  try
    RaiseSignal(SIG_INT);
  except
    on ESignalKeyboardInterrupt do
      Caught := True;
  end;
  Check(Caught, 'default_int_handler raises KeyboardInterrupt');
  Check(SignalStrSignal(SIG_INT, T) and (T = 'Interrupt'), 'strsignal');
  Check(SignalNumberOf('SIGTERM', N) and (N = SIG_TERM), 'number of');
  CheckStr('<Signals.SIGINT: 2>', SignalRepr(SIG_INT), 'repr');
  Caught := False;
  try
    SignalGetSignal(0);
  except
    on E: ESignalValueError do
      Caught := E.Message = 'signal number out of range';
  end;
  Check(Caught, 'getsignal(0)');
  {$IFDEF WINDOWS}
  Caught := False;
  try
    SignalSetIgnore(1);
  except
    on E: ESignalValueError do
      Caught := E.Message = 'invalid signal value';
  end;
  Check(Caught, 'Windows rejects signal 1');
  CheckStr('None', HName(SignalGetSignal(1)), 'no handler for 1');
  CheckStr('2 4 8 11 15 21 22', Lst(SignalValidSignals), 'valid signals');
  {$ENDIF}
end;

begin
  Hs := THandlers.Create;
  {$IFDEF LINUX}
  { the interpreter's start-up: SIGPIPE and SIGXFSZ ignored }
  FpSignal(SIGPIPE, SignalHandler(SIG_IGN));
  FpSignal(SIGXFSZ, SignalHandler(SIG_IGN));
  TestGoldens;
  {$ENDIF}
  TestHost;
  TestUnraisable;
  TestThreads;
  Hs.Free;
  Halt(TestFinish);
end.
