unit Signal;

{ Signal - Free Pascal port of Python's signal module.

  Translated from CPython 3.12.13 Modules/signalmodule.c (with the
  Signals/Handlers/Sigmasks enums of Lib/signal.py): the handler table
  initialised from the process's dispositions (signal_get_set_handlers,
  SIGINT -> default_int_handler), signal() and getsignal() with their
  range/type/OS checks, the C-level handler (trip_signal: tripped flags
  and the wakeup-fd byte), PyErr_CheckSignals (handlers run in signum
  order; a raising handler leaves the rest tripped for the next check),
  default_int_handler, raise_signal, strsignal, valid_signals, alarm,
  pause, setitimer/getitimer with ItimerError, siginterrupt (SA_RESTART
  via sigaction), set_wakeup_fd (fstat and non-blocking checks),
  pthread_kill, pthread_sigmask (sigset conversion with its
  out-of-range ValueError), sigpending, sigwait, sigwaitinfo and
  sigtimedwait (EINTR retry with the remaining timeout, EAGAIN -> None)
  and struct_siginfo.

  Adaptations:
  - Python handlers are method pointers (TSignalHandler); a disposition
    record stands for the handler object: shDefault (SIG_DFL),
    shIgnore (SIG_IGN), shHandler, shDefaultIntHandler and shNone
    (getsignal's None; passed to SignalSignal it is the non-callable
    case and raises TypeError).
  - CPython runs PyErr_CheckSignals between bytecodes as well; here it
    runs where the C code calls it (raise_signal, pthread_kill,
    pthread_sigmask, pause, signal, the sigwait retry loops) and when the
    program calls SignalCheckSignals. Handlers take only the signal
    number (no frame).
  - The handler table is set up on first use rather than at import;
    a program that wants CPython's start-up state ignores SIGPIPE and
    SIGXFSZ itself first (the interpreter does that, not the module).
  - As in Python only the main thread can set handlers and only it runs
    them; the main thread is the one in Classes.MainThreadID, which
    Threading sets anew after a fork. A failed write to the wakeup fd is
    reported with sys.unraisablehook (Sys.SysUnraisableHook) by the next
    SignalCheckSignals of the main thread.
  - Results that Python returns as sets are ascending arrays; enum
    members are integers with SignalName/SignalRepr for their names.
  - System calls go through libc on Linux. On Windows the C runtime's
    signal()/raise() are used with CPython's Windows rules (only SIGABRT,
    SIGBREAK, SIGFPE, SIGILL, SIGINT, SIGSEGV and SIGTERM; 'invalid
    signal value'; the handler re-installs itself), set_wakeup_fd takes a
    socket or a descriptor of msvcrt.dll, and
    alarm/pause/itimers/sigmask/sigwait are absent, as in CPython. Other
    hosts are not supported. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

{$IF not (defined(LINUX) or defined(WINDOWS))}
  {$FATAL Signal supports Linux and Windows hosts}
{$ENDIF}

interface

uses
  SysUtils, PyTypes;

{$IFDEF LINUX}
const
  NSIG = 65;
  SIG_HUP = 1;
  SIG_INT = 2;
  SIG_QUIT = 3;
  SIG_ILL = 4;
  SIG_TRAP = 5;
  SIG_ABRT = 6;
  SIG_IOT = 6;
  SIG_BUS = 7;
  SIG_FPE = 8;
  SIG_KILL = 9;
  SIG_USR1 = 10;
  SIG_SEGV = 11;
  SIG_USR2 = 12;
  SIG_PIPE = 13;
  SIG_ALRM = 14;
  SIG_TERM = 15;
  SIG_STKFLT = 16;
  SIG_CHLD = 17;
  SIG_CONT = 18;
  SIG_STOP = 19;
  SIG_TSTP = 20;
  SIG_TTIN = 21;
  SIG_TTOU = 22;
  SIG_URG = 23;
  SIG_XCPU = 24;
  SIG_XFSZ = 25;
  SIG_VTALRM = 26;
  SIG_PROF = 27;
  SIG_WINCH = 28;
  SIG_IO = 29;
  SIG_POLL = 29;
  SIG_PWR = 30;
  SIG_SYS = 31;
  SIG_RTMIN = 34;
  SIG_RTMAX = 64;

  SIG_BLOCK = 0;
  SIG_UNBLOCK = 1;
  SIG_SETMASK = 2;

  ITIMER_REAL = 0;
  ITIMER_VIRTUAL = 1;
  ITIMER_PROF = 2;
{$ENDIF}
{$IFDEF WINDOWS}
const
  NSIG = 23;
  SIG_INT = 2;
  SIG_ILL = 4;
  SIG_FPE = 8;
  SIG_SEGV = 11;
  SIG_TERM = 15;
  SIG_BREAK = 21;
  SIG_ABRT = 22;
  CTRL_C_EVENT = 0;
  CTRL_BREAK_EVENT = 1;
{$ENDIF}

  SIG_DFL_NUM = 0;
  SIG_IGN_NUM = 1;

type
  ESignalError = class(Exception)
  public
    PyName: string;
  end;
  ESignalValueError = class(ESignalError);
  ESignalTypeError = class(ESignalError);
  ESignalOSError = class(ESignalError)
  public
    Errno: Integer;
  end;
  { signal.ItimerError (an OSError subclass named 'itimer_error') }
  ESignalItimerError = class(ESignalOSError);
  { raised by default_int_handler }
  ESignalKeyboardInterrupt = class(ESignalError);

  TSignalHandlerKind = (shDefault, shIgnore, shHandler,
    shDefaultIntHandler, shNone);

  TSignalHandler = procedure(Signum: Integer) of object;

  TSignalDisposition = record
    Kind: TSignalHandlerKind;
    Handler: TSignalHandler;
  end;

  { signal.struct_siginfo }
  TSigInfo = record
    Signo: Integer;
    Code: Integer;
    Errno: Integer;
    Pid: Integer;
    Uid: LongWord;
    Status: Integer;
    Band: Int64;
  end;

  TItimerValue = record
    Delay: Double;
    Interval: Double;
  end;

function SignalDisposeDefault: TSignalDisposition;
function SignalDisposeIgnore: TSignalDisposition;
function SignalDisposeHandler(H: TSignalHandler): TSignalDisposition;
function SignalDisposeIntHandler: TSignalDisposition;
function SignalDisposeNone: TSignalDisposition;

{ signal.signal: returns the previous handler }
function SignalSignal(Signum: Integer;
  const Disp: TSignalDisposition): TSignalDisposition;
function SignalSetHandler(Signum: Integer;
  H: TSignalHandler): TSignalDisposition;
function SignalSetDefault(Signum: Integer): TSignalDisposition;
function SignalSetIgnore(Signum: Integer): TSignalDisposition;
function SignalGetSignal(Signum: Integer): TSignalDisposition;
{ True while the action of the system is SIG_DFL. Unlike all others here,
  this function does not install the handler for SIGINT. }
function SignalIsDefault(Signum: Integer): Boolean;
{ PyErr_CheckSignals: runs the handlers of tripped signals; returns how
  many ran. A handler's exception propagates. }
function SignalCheckSignals: Integer;
function PollSignals: Integer;
procedure SignalDefaultIntHandler(Signum: Integer);
procedure RaiseSignal(Signum: Integer);
{ strsignal: False for None }
function SignalStrSignal(Signum: Integer; out Text: string): Boolean;
function SignalValidSignals: TIntArray;
{ set_wakeup_fd: returns the old fd (-1 for none) }
function SignalSetWakeupFd(Fd: Integer;
  WarnOnFullBuffer: Boolean = True): Integer;

{ Signals enum: name of a member ('' if Signum is not one) and repr;
  SignalEnum raises ValueError '<n> is not a valid Signals' }
function SignalName(Signum: Integer): string;
function SignalEnum(Signum: Integer): Integer;
function SignalRepr(Signum: Integer): string;
function SignalNumberOf(const Name: string; out Num: Integer): Boolean;

{$IFDEF LINUX}
function SignalAlarm(Seconds: Cardinal): Cardinal;
procedure SignalPause;
function SignalSetItimer(Which: Integer; Seconds: Double;
  Interval: Double = 0.0): TItimerValue;
function SignalGetItimer(Which: Integer): TItimerValue;
procedure SignalSiginterrupt(Signum: Integer; Flag: Boolean);
function SignalThreadSelf: PtrUInt;
procedure SignalPthreadKill(ThreadId: PtrUInt; Signum: Integer);
function SignalPthreadSigmask(How: Integer;
  const Mask: array of Integer): TIntArray;
function SignalSigpending: TIntArray;
function SignalSigwait(const SigSet: array of Integer): Integer;
function SignalSigwaitinfo(const SigSet: array of Integer): TSigInfo;
{ sigtimedwait: False for None (timeout expired) }
function SignalSigtimedwait(const SigSet: array of Integer;
  Timeout: Double; out Info: TSigInfo): Boolean;
{$ENDIF}

implementation

uses
  Classes, Math, PyErrors, Sys
  {$IFDEF WINDOWS}, Windows, WinSock2{$ENDIF};

type
  { what to do for one signal, and whether it has come }
  TSignalSlot = record
    Kind: TSignalHandlerKind;
    Handler: TSignalHandler;
    Tripped: Boolean;
  end;
  TCHandler = procedure(Signum: LongInt); cdecl;

var
  Slots: array[0..NSIG - 1] of TSignalSlot;
  SlotsInit: Boolean = False;
  IsTripped: Boolean = False;
  WakeupFd: Integer = -1;
  WakeupWarn: Boolean = True;
  { the errors of writing to it that wait for a report }
  WakeupErrors: array[0..31] of Integer;
  WakeupErrorCount: Integer = 0;
  {$IFDEF WINDOWS}
  WakeupIsSocket: Boolean = False;
  {$ENDIF}

{$IFDEF LINUX}
const
  { numbers of the kernel, for the calls below }
  SA_ONSTACK = $08000000;
  SA_RESTART = $10000000;
  C_EINTR = 4;
  C_EAGAIN = 11;

type
  TCSigSet = record
    Bits: array[0..15] of QWord;
  end;
  PCSigSet = ^TCSigSet;
  TCSigAction = record
    Handler: Pointer;
    Mask: TCSigSet;
    Flags: LongInt;
    Restorer: Pointer;
  end;
  PCSigAction = ^TCSigAction;
  TCSigInfo = record
    Signo: LongInt;
    Errno: LongInt;
    Code: LongInt;
    Pad0: LongInt;
    Pid: LongInt;      { also the low half of si_band }
    Uid: LongWord;     { also the high half of si_band }
    Status: LongInt;
    Rest: array[0..24] of LongInt;
  end;
  PCSigInfo = ^TCSigInfo;
  TCTimeVal = record
    Sec: Int64;
    USec: Int64;
  end;
  TCItimerVal = record
    Interval: TCTimeVal;
    Value: TCTimeVal;
  end;
  PCItimerVal = ^TCItimerVal;
  TCTimeSpec = record
    Sec: Int64;
    NSec: Int64;
  end;
  PCTimeSpec = ^TCTimeSpec;

{ the C library's own calls }
function c_errno_location: PInteger; cdecl;
  external 'c' name '__errno_location';
function c_sigaction(Sig: LongInt; Act, OldAct: PCSigAction): LongInt;
  cdecl; external 'c' name 'sigaction';
function c_sigemptyset(S: PCSigSet): LongInt; cdecl;
  external 'c' name 'sigemptyset';
function c_sigfillset(S: PCSigSet): LongInt; cdecl;
  external 'c' name 'sigfillset';
function c_sigaddset(S: PCSigSet; Sig: LongInt): LongInt; cdecl;
  external 'c' name 'sigaddset';
function c_sigismember(S: PCSigSet; Sig: LongInt): LongInt; cdecl;
  external 'c' name 'sigismember';
function c_raise(Sig: LongInt): LongInt; cdecl; external 'c' name 'raise';
function c_strsignal(Sig: LongInt): PAnsiChar; cdecl;
  external 'c' name 'strsignal';
function c_alarm(Seconds: LongWord): LongWord; cdecl;
  external 'c' name 'alarm';
function c_pause: LongInt; cdecl; external 'c' name 'pause';
function c_setitimer(Which: LongInt; New, Old: PCItimerVal): LongInt;
  cdecl; external 'c' name 'setitimer';
function c_getitimer(Which: LongInt; Cur: PCItimerVal): LongInt;
  cdecl; external 'c' name 'getitimer';
function c_write(Fd: LongInt; Buf: Pointer; N: PtrUInt): PtrInt; cdecl;
  external 'c' name 'write';
function c_fcntl(Fd, Cmd: LongInt): LongInt; cdecl; varargs;
  external 'c' name 'fcntl';
function c_pthread_self: PtrUInt; cdecl; external 'c' name 'pthread_self';
function c_pthread_kill(T: PtrUInt; Sig: LongInt): LongInt; cdecl;
  external 'c' name 'pthread_kill';
function c_pthread_sigmask(How: LongInt; S, Old: PCSigSet): LongInt;
  cdecl; external 'c' name 'pthread_sigmask';
function c_sigpending(S: PCSigSet): LongInt; cdecl;
  external 'c' name 'sigpending';
function c_sigwait(S: PCSigSet; Sig: PInteger): LongInt; cdecl;
  external 'c' name 'sigwait';
function c_sigwaitinfo(S: PCSigSet; Info: PCSigInfo): LongInt; cdecl;
  external 'c' name 'sigwaitinfo';
function c_sigtimedwait(S: PCSigSet; Info: PCSigInfo;
  Ts: PCTimeSpec): LongInt; cdecl; external 'c' name 'sigtimedwait';

const
  F_GETFL = 3;
  O_NONBLOCK = $800;

function LibcErrno: Integer;
begin
  { where the C library puts its error number }
  Result := c_errno_location^;
end;

procedure SetLibcErrno(E: Integer);
begin
  c_errno_location^ := E;
end;
{$ENDIF}

{$IFDEF WINDOWS}
function crt_signal(Sig: LongInt; H: TCHandler): TCHandler; cdecl;
  external 'msvcrt.dll' name 'signal';
function crt_raise(Sig: LongInt): LongInt; cdecl;
  external 'msvcrt.dll' name 'raise';
function crt_write(Fd: LongInt; Buf: Pointer; N: LongWord): LongInt;
  cdecl; external 'msvcrt.dll' name '_write';
function crt_get_osfhandle(Fd: LongInt): PtrInt; cdecl;
  external 'msvcrt.dll' name '_get_osfhandle';
function crt_errno: PInteger; cdecl; external 'msvcrt.dll' name '_errno';

function LibcErrno: Integer;
begin
  Result := crt_errno^;
end;
{$ENDIF}

{ errno texts (glibc) and the OSError subclass CPython picks }
function ErrnoText(E: Integer): string;
begin
  case E of
    1: Result := 'Operation not permitted';
    2: Result := 'No such file or directory';
    3: Result := 'No such process';
    4: Result := 'Interrupted system call';
    9: Result := 'Bad file descriptor';
    11: Result := 'Resource temporarily unavailable';
    14: Result := 'Bad address';
    22: Result := 'Invalid argument';
    38: Result := 'Function not implemented';
  else
    Result := 'Unknown error ' + IntToStr(E);
  end;
end;

function OSErrorName(E: Integer): string;
begin
  case E of
    1, 13: Result := 'PermissionError';
    2: Result := 'FileNotFoundError';
    3: Result := 'ProcessLookupError';
    4: Result := 'InterruptedError';
    11: Result := 'BlockingIOError';
  else
    Result := 'OSError';
  end;
end;

function OSErr(E: Integer): ESignalOSError;
begin
  { Python's text and the name of its exception class }
  Result := ESignalOSError.CreateFmt('[Errno %d] %s', [E, ErrnoText(E)]);
  Result.PyName := OSErrorName(E);
  Result.Errno := E;
end;

function ValueErr(const Msg: string): ESignalValueError;
begin
  Result := ESignalValueError.Create(Msg);
  Result.PyName := 'ValueError';
end;

procedure CheckRange(Signum: Integer);
begin
  if (Signum < 1) or (Signum >= NSIG) then
    raise ValueErr('signal number out of range');
end;

{ math.ceil / math.floor on a Double, without Math.Ceil's Integer
  result (which overflows past 2**31) }
function CeilF(X: Double): Double;
begin
  Result := Int(X);
  { Int cuts off, so numbers above it need one more }
  if Result < X then
    Result := Result + 1;
end;

{ _Py_ThreadCanHandleSignals }
function IsMainThread: Boolean;
begin
  Result := (not IsMultiThread) or (GetCurrentThreadId = MainThreadID);
end;

{ ---- trip_signal and the C handler ---- }

{ _PyEval_AddPendingCall: the queue has place for 32 calls }
procedure NoteWakeupError(Err: Integer; Full: Boolean);
begin
  { a full pipe is only told on request }
  if Full and not WakeupWarn then
    Exit;
  if WakeupErrorCount > High(WakeupErrors) then
    Exit;
  WakeupErrors[WakeupErrorCount] := Err;
  Inc(WakeupErrorCount);
end;

{ report_wakeup_write_error and report_wakeup_send_error }
procedure ReportWakeupErrors;
var
  I, Count, Err: Integer;
  Waiting: array[0..High(WakeupErrors)] of Integer;
begin
  { a hook can raise signals itself }
  Count := WakeupErrorCount;
  Waiting := WakeupErrors;
  WakeupErrorCount := 0;
  for I := 0 to Count - 1 do
  begin
    Err := Waiting[I];
    try
      {$IFDEF WINDOWS}
      { an error of WinSock }
      if Err >= 10000 then
        raise PyErrors.PyWindowsError(Err);
      {$ENDIF}
      raise PyErrors.PyOSError(Err);
    except
      on E: EPyOSError do
        {$IFDEF WINDOWS}
        if Err >= 10000 then
          Sys.SysWriteUnraisable('', 'Exception ignored when trying to ' +
            'send to the signal wakeup fd')
        else
        {$ENDIF}
          Sys.SysWriteUnraisable('', 'Exception ignored when trying to ' +
            'write to the signal wakeup fd');
    end;
  end;
end;

procedure TripSignal(Signum: Integer);
var
  B: Byte;
  Res: PtrInt;
  Err: Integer;
  {$IFDEF LINUX}
  SaveErrno: Integer;
  {$ENDIF}
begin
  { not a signal }
  if (Signum < 1) or (Signum >= NSIG) then
    Exit;
  { only note it; the handler of the program runs later, at a safe place }
  Slots[Signum].Tripped := True;
  IsTripped := True;
  { also wake a program that waits for this descriptor }
  if WakeupFd <> -1 then
  begin
    B := Byte(Signum);
    {$IFDEF LINUX}
    { the interrupted code may be about to look at the error number }
    SaveErrno := LibcErrno;
    { _Py_write_noraise }
    repeat
      Res := c_write(WakeupFd, @B, 1);
      Err := LibcErrno;
    until (Res >= 0) or (Err <> C_EINTR);
    if Res < 0 then
      NoteWakeupError(Err, Err = C_EAGAIN);
    SetLibcErrno(SaveErrno);
    {$ENDIF}
    {$IFDEF WINDOWS}
    if WakeupIsSocket then
    begin
      Res := send(TSocket(WakeupFd), B, 1, 0);
      if Res < 0 then
      begin
        Err := WSAGetLastError;
        NoteWakeupError(Err, Err = WSAEWOULDBLOCK);
      end;
    end
    else
    begin
      Res := crt_write(WakeupFd, @B, 1);
      Err := LibcErrno;
      if Res < 0 then
        NoteWakeupError(Err, Err = 11);
    end;
    {$ENDIF}
  end;
end;

procedure CSignalHandler(Signum: LongInt); cdecl;
begin
  { the system may call this at any moment, so it does very little }
  TripSignal(Signum);
  {$IFDEF WINDOWS}
  { no sigaction: the C runtime resets the handler before calling it }
  crt_signal(Signum, @CSignalHandler);
  {$ENDIF}
end;

{ PyOS_setsig / PyOS_getsig }
{$IFDEF LINUX}
function OsSetSig(Signum: Integer; H: Pointer; out Ok: Boolean): Pointer;
var
  Act, Old: TCSigAction;
begin
  FillChar(Act, SizeOf(Act), 0);
  FillChar(Old, SizeOf(Old), 0);
  Act.Handler := H;
  c_sigemptyset(@Act.Mask);
  { use the other stack if there is one, and do not restart calls }
  Act.Flags := SA_ONSTACK;
  Ok := c_sigaction(Signum, @Act, @Old) <> -1;
  Result := Old.Handler;
end;

function OsGetSig(Signum: Integer; out Ok: Boolean): Pointer;
var
  Old: TCSigAction;
begin
  FillChar(Old, SizeOf(Old), 0);
  { without a new handler this only asks for the old one }
  Ok := c_sigaction(Signum, nil, @Old) <> -1;
  Result := Old.Handler;
end;
{$ENDIF}
{$IFDEF WINDOWS}
function OsSetSig(Signum: Integer; H: Pointer; out Ok: Boolean): Pointer;
begin
  Result := Pointer(crt_signal(Signum, TCHandler(H)));
  { -1 is an error here }
  Ok := PtrInt(Result) <> -1;
end;

function OsGetSig(Signum: Integer; out Ok: Boolean): Pointer;
begin
  { the C runtime has no query: set SIG_IGN and put the old one back }
  Result := Pointer(crt_signal(Signum, TCHandler(Pointer(1))));
  Ok := PtrInt(Result) <> -1;
  if Ok then
    crt_signal(Signum, TCHandler(Result));
end;
{$ENDIF}

{ signal_get_set_handlers }
procedure EnsureInit;
var
  I: Integer;
  H: Pointer;
  Ok: Boolean;
begin
  { only once, as soon as something needs it }
  if SlotsInit then
    Exit;
  SlotsInit := True;
  for I := 0 to NSIG - 1 do
  begin
    Slots[I].Tripped := False;
    Slots[I].Handler := nil;
    Slots[I].Kind := shNone;
    { there is no signal 0 }
    if I = 0 then
      Continue;
    {$IFDEF WINDOWS}
    { only the C runtime's signals: others would reach its invalid
      parameter handler (CPython suppresses it; they read as None) }
    if not (I in [SIG_ABRT, SIG_BREAK, SIG_FPE, SIG_ILL, SIG_INT,
      SIG_SEGV, SIG_TERM]) then
      Continue;
    {$ENDIF}
    H := OsGetSig(I, Ok);
    if not Ok then
      Continue;
    { nil is the default, 1 means to ignore it }
    if H = nil then
      Slots[I].Kind := shDefault
    { anything else was set by other code and reads as None }
    else if H = Pointer(1) then
      Slots[I].Kind := shIgnore;
  end;
  { Install Python SIGINT handler which raises KeyboardInterrupt }
  if Slots[SIG_INT].Kind = shDefault then
  begin
    Slots[SIG_INT].Kind := shDefaultIntHandler;
    OsSetSig(SIG_INT, @CSignalHandler, Ok);
  end;
end;

{ ---- dispositions ---- }

function SignalDisposeDefault: TSignalDisposition;
{ the values a program can give to SignalSignal }
begin
  Result.Kind := shDefault;
  Result.Handler := nil;
end;

function SignalDisposeIgnore: TSignalDisposition;
begin
  Result.Kind := shIgnore;
  Result.Handler := nil;
end;

function SignalDisposeHandler(H: TSignalHandler): TSignalDisposition;
begin
  Result.Kind := shHandler;
  Result.Handler := H;
end;

function SignalDisposeIntHandler: TSignalDisposition;
begin
  Result.Kind := shDefaultIntHandler;
  Result.Handler := nil;
end;

function SignalDisposeNone: TSignalDisposition;
begin
  Result.Kind := shNone;
  Result.Handler := nil;
end;

function SlotDisposition(Signum: Integer): TSignalDisposition;
begin
  Result.Kind := Slots[Signum].Kind;
  Result.Handler := Slots[Signum].Handler;
end;

procedure SignalDefaultIntHandler(Signum: Integer);
var
  E: ESignalKeyboardInterrupt;
begin
  { what Ctrl+C does when the program has no handler }
  E := ESignalKeyboardInterrupt.Create('');
  E.PyName := 'KeyboardInterrupt';
  raise E;
end;

{ ---- PyErr_CheckSignals ---- }

function SignalCheckSignals: Integer;
var
  I: Integer;
  Slot: TSignalSlot;
begin
  Result := 0;
  EnsureInit;
  if not IsMainThread then
    Exit;
  if WakeupErrorCount > 0 then
    ReportWakeupErrors;
  { nothing has come: the usual case }
  if not IsTripped then
    Exit;
  { cleared first, so that a signal from now on is seen by the next call }
  IsTripped := False;
  for I := 1 to NSIG - 1 do
  begin
    if not Slots[I].Tripped then
      Continue;
    { each signal is handled once, even if it came several times }
    Slots[I].Tripped := False;
    Slot := Slots[I];
    { the handler has been taken away since the signal came }
    if not (Slot.Kind in [shHandler, shDefaultIntHandler]) then
    begin
      try
        raise EPyOSError.CreateFmt(
          'Signal %d ignored due to race condition', [I]);
      except
        on EPyOSError do
          Sys.SysWriteUnraisable('');
      end;
      Continue;
    end;
    try
      { the number of handlers that ran }
      Inc(Result);
      if Slot.Kind = shDefaultIntHandler then
        SignalDefaultIntHandler(I)
      else
        Slot.Handler(I);
    except
      { on error, re-schedule a call to the check }
      IsTripped := True;
      raise;
    end;
  end;
end;

function PollSignals: Integer;
begin
  Result := SignalCheckSignals;
end;

{ ---- signal / getsignal ---- }

function SignalSignal(Signum: Integer;
  { set a new handler and give back the old one }
  const Disp: TSignalDisposition): TSignalDisposition;
var
  Func: Pointer;
  Ok: Boolean;
  E: ESignalTypeError;
begin
  EnsureInit;
  {$IFDEF WINDOWS}
  { Validate that signalnum is one of the allowable signals }
  case Signum of
    SIG_ABRT, SIG_BREAK, SIG_FPE, SIG_ILL, SIG_INT, SIG_SEGV, SIG_TERM: ;
  else
    raise ValueErr('invalid signal value');
  end;
  {$ENDIF}
  if not IsMainThread then
    raise ValueErr('signal only works in main thread of the main ' +
      'interpreter');
  CheckRange(Signum);
  { what the system has to do when the signal comes }
  case Disp.Kind of
    shHandler, shDefaultIntHandler:
      Func := @CSignalHandler;
    shIgnore:
      Func := Pointer(1);
    shDefault:
      Func := nil;
  else
    begin
      E := ESignalTypeError.Create('signal handler must be ' +
        'signal.SIG_IGN, signal.SIG_DFL, or a callable object');
      E.PyName := 'TypeError';
      raise E;
    end;
  end;
  { a handler without a routine }
  if (Disp.Kind = shHandler) and not Assigned(Disp.Handler) then
  begin
    E := ESignalTypeError.Create('signal handler must be ' +
      'signal.SIG_IGN, signal.SIG_DFL, or a callable object');
    E.PyName := 'TypeError';
    raise E;
  end;
  { Check for pending signals before changing signal handler }
  SignalCheckSignals;
  OsSetSig(Signum, Func, Ok);
  if not Ok then
    raise OSErr(LibcErrno);
  { now remember what to call later }
  Result := SlotDisposition(Signum);
  Slots[Signum].Kind := Disp.Kind;
  Slots[Signum].Handler := Disp.Handler;
end;

function SignalIsDefault(Signum: Integer): Boolean;
var
  Ok: Boolean;
begin
  { ask the system, not the table }
  Result := (OsGetSig(Signum, Ok) = nil) and Ok;
end;

function SignalSetHandler(Signum: Integer;
  H: TSignalHandler): TSignalDisposition;
begin
  Result := SignalSignal(Signum, SignalDisposeHandler(H));
end;

function SignalSetDefault(Signum: Integer): TSignalDisposition;
begin
  Result := SignalSignal(Signum, SignalDisposeDefault);
end;

function SignalSetIgnore(Signum: Integer): TSignalDisposition;
begin
  Result := SignalSignal(Signum, SignalDisposeIgnore);
end;

function SignalGetSignal(Signum: Integer): TSignalDisposition;
begin
  EnsureInit;
  CheckRange(Signum);
  Result := SlotDisposition(Signum);
end;

procedure RaiseSignal(Signum: Integer);
var
  Err: Integer;
begin
  EnsureInit;
  {$IFDEF LINUX}
  Err := c_raise(Signum);
  {$ENDIF}
  {$IFDEF WINDOWS}
  Err := crt_raise(Signum);
  {$ENDIF}
  if Err <> 0 then
    raise OSErr(LibcErrno);
  { a signal to this program has come by now, so handle it }
  SignalCheckSignals;
end;

function SignalStrSignal(Signum: Integer; out Text: string): Boolean;
{$IFDEF LINUX}
var
  P: PAnsiChar;
{$ENDIF}
begin
  CheckRange(Signum);
  Text := '';
  {$IFDEF LINUX}
  P := c_strsignal(Signum);
  if P <> nil then
    Text := string(P);
  { the C library has a text for unknown numbers too }
  Result := (P <> nil) and (Pos('Unknown signal', Text) = 0);
  if not Result then
    Text := '';
  {$ENDIF}
  {$IFDEF WINDOWS}
  Result := True;
  case Signum of
    SIG_INT: Text := 'Interrupt';
    SIG_ILL: Text := 'Illegal instruction';
    SIG_ABRT: Text := 'Aborted';
    SIG_FPE: Text := 'Floating point exception';
    SIG_SEGV: Text := 'Segmentation fault';
    SIG_TERM: Text := 'Terminated';
  else
    Result := False;
  end;
  {$ENDIF}
end;

{$IFDEF LINUX}
function SigSetToArray(const S: TCSigSet): TIntArray;
var
  I, N: Integer;
begin
  Result := nil;
  N := 0;
  { test each number in turn }
  for I := 1 to NSIG - 1 do
    if c_sigismember(@S, I) = 1 then
    begin
      SetLength(Result, N + 1);
      Result[N] := I;
      Inc(N);
    end;
end;

{ the sigset_t argument converter }
procedure ArrayToSigSet(const A: array of Integer; out S: TCSigSet);
var
  I: Integer;
begin
  { start with an empty set }
  c_sigemptyset(@S);
  for I := 0 to High(A) do
  begin
    if (A[I] <= 0) or (A[I] >= NSIG) then
      raise ValueErr(Format('signal number %d out of range [1; %d]',
        [A[I], NSIG - 1]));
    if c_sigaddset(@S, A[I]) <> 0 then
      raise OSErr(LibcErrno);
  end;
end;
{$ENDIF}

function SignalValidSignals: TIntArray;
{$IFDEF LINUX}
var
  S: TCSigSet;
begin
  { a full set holds all signals that the C library allows }
  if (c_sigemptyset(@S) <> 0) or (c_sigfillset(@S) <> 0) then
    raise OSErr(LibcErrno);
  Result := SigSetToArray(S);
end;
{$ENDIF}
{$IFDEF WINDOWS}
{ the seven that the C runtime of Windows knows }
begin
  Result := nil;
  SetLength(Result, 7);
  Result[0] := SIG_INT;
  Result[1] := SIG_ILL;
  Result[2] := SIG_FPE;
  Result[3] := SIG_SEGV;
  Result[4] := SIG_TERM;
  Result[5] := SIG_BREAK;
  Result[6] := SIG_ABRT;
end;
{$ENDIF}

function SignalSetWakeupFd(Fd: Integer; WarnOnFullBuffer: Boolean):
  Integer;
{$IFDEF LINUX}
var
  Fl: LongInt;
{$ENDIF}
{$IFDEF WINDOWS}
var
  Res, ResSize, Err: LongInt;
  E: ESignalOSError;
  IsSocket: Boolean;
{$ENDIF}
begin
  EnsureInit;
  if not IsMainThread then
    raise ValueErr('set_wakeup_fd only works in main thread of the main ' +
      'interpreter');
  {$IFDEF WINDOWS}
  IsSocket := False;
  {$ENDIF}
  if Fd <> -1 then
  begin
    {$IFDEF LINUX}
    { _Py_fstat + _Py_get_blocking }
    Fl := c_fcntl(Fd, F_GETFL);
    if Fl < 0 then
      raise OSErr(LibcErrno);
    { a full pipe must not block the handler }
    if (Fl and O_NONBLOCK) = 0 then
      raise ValueErr(Format('the fd %d must be in non-blocking mode',
        [Fd]));
    {$ENDIF}
    {$IFDEF WINDOWS}
    ResSize := SizeOf(Res);
    { only a socket has this option }
    if getsockopt(TSocket(Fd), SOL_SOCKET, SO_ERROR, PChar(@Res),
      ResSize) <> 0 then
    begin
      Err := WSAGetLastError;
      if (Err <> WSAENOTSOCK) and (Err <> WSANOTINITIALISED) then
      begin
        E := ESignalOSError.CreateFmt('[WinError %d] %s',
          [Err, Trim(SysErrorMessage(Err))]);
        E.PyName := 'OSError';
        E.Errno := 22;
        raise E;
      end;
      { no socket, so it has to be a descriptor of the C runtime }
      if crt_get_osfhandle(Fd) = -1 then
        raise OSErr(9);
    end
    else
      IsSocket := True;
    {$ENDIF}
  end;
  { give back the one used before }
  Result := WakeupFd;
  WakeupFd := Fd;
  WakeupWarn := WarnOnFullBuffer;
  {$IFDEF WINDOWS}
  WakeupIsSocket := IsSocket;
  {$ENDIF}
end;

{ ---- Signals enum ---- }

function SignalName(Signum: Integer): string;
{ the names differ between the systems }
begin
  case Signum of
    {$IFDEF LINUX}
    1: Result := 'SIGHUP';
    2: Result := 'SIGINT';
    3: Result := 'SIGQUIT';
    4: Result := 'SIGILL';
    5: Result := 'SIGTRAP';
    6: Result := 'SIGABRT';
    7: Result := 'SIGBUS';
    8: Result := 'SIGFPE';
    9: Result := 'SIGKILL';
    10: Result := 'SIGUSR1';
    11: Result := 'SIGSEGV';
    12: Result := 'SIGUSR2';
    13: Result := 'SIGPIPE';
    14: Result := 'SIGALRM';
    15: Result := 'SIGTERM';
    16: Result := 'SIGSTKFLT';
    17: Result := 'SIGCHLD';
    18: Result := 'SIGCONT';
    19: Result := 'SIGSTOP';
    20: Result := 'SIGTSTP';
    21: Result := 'SIGTTIN';
    22: Result := 'SIGTTOU';
    23: Result := 'SIGURG';
    24: Result := 'SIGXCPU';
    25: Result := 'SIGXFSZ';
    26: Result := 'SIGVTALRM';
    27: Result := 'SIGPROF';
    28: Result := 'SIGWINCH';
    29: Result := 'SIGIO';
    30: Result := 'SIGPWR';
    31: Result := 'SIGSYS';
    34: Result := 'SIGRTMIN';
    64: Result := 'SIGRTMAX';
    {$ENDIF}
    {$IFDEF WINDOWS}
    0: Result := 'CTRL_C_EVENT';
    1: Result := 'CTRL_BREAK_EVENT';
    2: Result := 'SIGINT';
    4: Result := 'SIGILL';
    8: Result := 'SIGFPE';
    11: Result := 'SIGSEGV';
    15: Result := 'SIGTERM';
    21: Result := 'SIGBREAK';
    22: Result := 'SIGABRT';
    {$ENDIF}
  else
    Result := '';
  end;
end;

function SignalEnum(Signum: Integer): Integer;
begin
  { only numbers that have a name }
  if SignalName(Signum) = '' then
    raise ValueErr(Format('%d is not a valid Signals', [Signum]));
  Result := Signum;
end;

function SignalRepr(Signum: Integer): string;
begin
  SignalEnum(Signum);
  Result := Format('<Signals.%s: %d>', [SignalName(Signum), Signum]);
end;

function SignalNumberOf(const Name: string; out Num: Integer): Boolean;
var
  I: Integer;
begin
  { -1 is not a signal, but it does no harm to try }
  for I := -1 to NSIG - 1 do
    if (SignalName(I) <> '') and (SignalName(I) = Name) then
    begin
      Num := I;
      Exit(True);
    end;
  {$IFDEF LINUX}
  { aliases }
  if Name = 'SIGIOT' then
  begin
    Num := SIG_IOT;
    Exit(True);
  end;
  if Name = 'SIGPOLL' then
  begin
    Num := SIG_POLL;
    Exit(True);
  end;
  if Name = 'SIGCLD' then
  begin
    Num := SIG_CHLD;
    Exit(True);
  end;
  {$ENDIF}
  Num := 0;
  Result := False;
end;

{$IFDEF LINUX}
{ ---- alarm, pause, itimers, siginterrupt ---- }

function SignalAlarm(Seconds: Cardinal): Cardinal;
begin
  { 0 stops the alarm; the result is the time that was left }
  Result := c_alarm(Seconds);
end;

procedure SignalPause;
begin
  { wait for a signal, then run its handler }
  c_pause;
  SignalCheckSignals;
end;

{ timeval_from_double: _PyTime_FromSecondsObject and _PyTime_AsTimeval,
  both rounding toward +inf }
procedure TimevalFromDouble(D: Double; out Tv: TCTimeVal);
var
  Ns, Us: Int64;
  X: Double;
begin
  { first to billionths of a second, then to millionths }
  X := CeilF(D * 1e9);
  if (X >= 9.2233720368547758e18) or (X < -9.2233720368547758e18) then
    raise ESignalError.Create('timestamp too large to convert to C ' +
      '_PyTime_t');
  Ns := Trunc(X);
  { ceiling division by 1000 }
  if Ns >= 0 then
    Us := (Ns + 999) div 1000
  else
    Us := -((-Ns) div 1000);
  { floor split into seconds and microseconds }
  Tv.Sec := Us div 1000000;
  Tv.USec := Us mod 1000000;
  if Tv.USec < 0 then
  begin
    Inc(Tv.USec, 1000000);
    Dec(Tv.Sec);
  end;
end;

function ItimerRetval(const V: TCItimerVal): TItimerValue;
begin
  { both parts in seconds }
  Result.Delay := V.Value.Sec + V.Value.USec * 1e-6;
  Result.Interval := V.Interval.Sec + V.Interval.USec * 1e-6;
end;

function ItimerErr(E: Integer): ESignalItimerError;
begin
  Result := ESignalItimerError.CreateFmt('[Errno %d] %s',
    [E, ErrnoText(E)]);
  Result.PyName := 'itimer_error';
  Result.Errno := E;
end;

function SignalSetItimer(Which: Integer; Seconds: Double;
  Interval: Double): TItimerValue;
var
  New, Old: TCItimerVal;
begin
  { when to begin, and how long between two signals after that }
  TimevalFromDouble(Seconds, New.Value);
  TimevalFromDouble(Interval, New.Interval);
  FillChar(Old, SizeOf(Old), 0);
  { Let OS check "which" value }
  if c_setitimer(Which, @New, @Old) <> 0 then
    raise ItimerErr(LibcErrno);
  Result := ItimerRetval(Old);
end;

function SignalGetItimer(Which: Integer): TItimerValue;
var
  Cur: TCItimerVal;
begin
  FillChar(Cur, SizeOf(Cur), 0);
  if c_getitimer(Which, @Cur) <> 0 then
    raise ItimerErr(LibcErrno);
  Result := ItimerRetval(Cur);
end;

procedure SignalSiginterrupt(Signum: Integer; Flag: Boolean);
var
  Act: TCSigAction;
begin
  CheckRange(Signum);
  FillChar(Act, SizeOf(Act), 0);
  { change only one flag, keep the handler }
  c_sigaction(Signum, nil, @Act);
  if Flag then
    { with Flag a call stops with an error instead of going on }
    Act.Flags := Act.Flags and not SA_RESTART
  else
    Act.Flags := Act.Flags or SA_RESTART;
  if c_sigaction(Signum, @Act, nil) < 0 then
    raise OSErr(LibcErrno);
end;

{ ---- threads, masks, waiting ---- }

function SignalThreadSelf: PtrUInt;
begin
  Result := c_pthread_self;
end;

procedure SignalPthreadKill(ThreadId: PtrUInt; Signum: Integer);
var
  Err: Integer;
begin
  EnsureInit;
  { this call gives back its error number }
  Err := c_pthread_kill(ThreadId, Signum);
  if Err <> 0 then
    raise OSErr(Err);
  { the signal may have been sent to the current thread }
  SignalCheckSignals;
end;

function SignalPthreadSigmask(How: Integer;
  const Mask: array of Integer): TIntArray;
var
  S, Previous: TCSigSet;
  Err: Integer;
begin
  EnsureInit;
  ArrayToSigSet(Mask, S);
  FillChar(Previous, SizeOf(Previous), 0);
  { the old mask is the result }
  Err := c_pthread_sigmask(How, @S, @Previous);
  if Err <> 0 then
    raise OSErr(Err);
  { if signals was unblocked, signal handlers have been called }
  SignalCheckSignals;
  Result := SigSetToArray(Previous);
end;

function SignalSigpending: TIntArray;
var
  S: TCSigSet;
begin
  { those that came while they were blocked }
  if c_sigpending(@S) <> 0 then
    raise OSErr(LibcErrno);
  Result := SigSetToArray(S);
end;

function SignalSigwait(const SigSet: array of Integer): Integer;
var
  S: TCSigSet;
  Err, Signum: Integer;
begin
  ArrayToSigSet(SigSet, S);
  Signum := 0;
  { waits until one of them comes }
  Err := c_sigwait(@S, @Signum);
  if Err <> 0 then
    raise OSErr(Err);
  Result := Signum;
end;

function FillSigInfo(const Si: TCSigInfo): TSigInfo;
begin
  Result.Signo := Si.Signo;
  Result.Code := Si.Code;
  Result.Errno := Si.Errno;
  Result.Pid := Si.Pid;
  Result.Uid := Si.Uid;
  Result.Status := Si.Status;
  { si_band is a long over the pid/uid pair }
  { put the two halves together again }
  Result.Band := Int64(QWord(LongWord(Si.Pid)) or
    (QWord(Si.Uid) shl 32));
end;

function SignalSigwaitinfo(const SigSet: array of Integer): TSigInfo;
var
  S: TCSigSet;
  Si: TCSigInfo;
  Err: Integer;
begin
  ArrayToSigSet(SigSet, S);
  repeat
    FillChar(Si, SizeOf(Si), 0);
    Err := c_sigwaitinfo(@S, @Si);
    if Err <> -1 then
      Break;
    { another signal came in between: handle it and wait on }
    if LibcErrno <> C_EINTR then
      raise OSErr(LibcErrno);
    SignalCheckSignals;
  until False;
  Result := FillSigInfo(Si);
end;

function SignalSigtimedwait(const SigSet: array of Integer;
  Timeout: Double; out Info: TSigInfo): Boolean;
var
  S: TCSigSet;
  Si: TCSigInfo;
  Ts: TCTimeSpec;
  X: Double;
  Ns, Deadline, E: Int64;
begin
  ArrayToSigSet(SigSet, S);
  X := CeilF(Timeout * 1e9);
  if (X >= 9.2233720368547758e18) or (X < -9.2233720368547758e18) then
    raise ESignalError.Create('timestamp too large to convert to C ' +
      '_PyTime_t');
  Ns := Trunc(X);
  if Ns < 0 then
    raise ValueErr('timeout must be non-negative');
  { the time at which the waiting must end }
  Deadline := Int64(GetTickCount64) * 1000000 + Ns;
  Info := Default(TSigInfo);
  repeat
    Ts.Sec := Ns div 1000000000;
    Ts.NSec := Ns mod 1000000000;
    FillChar(Si, SizeOf(Si), 0);
    if c_sigtimedwait(@S, @Si, @Ts) <> -1 then
      Break;
    E := LibcErrno;
    if E <> C_EINTR then
    begin
      { the time is over }
      if E = C_EAGAIN then
        Exit(False);
      raise OSErr(E);
    end;
    SignalCheckSignals;
    { the time that is left after another signal }
    Ns := Deadline - Int64(GetTickCount64) * 1000000;
    if Ns < 0 then
      Break;
  until False;
  Info := FillSigInfo(Si);
  Result := True;
end;
{$ENDIF}

end.
