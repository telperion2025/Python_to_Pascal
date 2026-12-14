unit Signal;

{ Signal - Pascal port of CPython 3.12 Lib/signal.py
  surface: signal constants (per-platform values), the
  Signals/Handlers enums by name/number, getsignal/signal
  disposition management over libc signal(), raise_signal,
  alarm, siginterrupt, set_wakeup_fd, and deferred handler
  invocation.

  Deviations:
  - Handlers are invoked only when PollSignals is called
    (CPython runs them between bytecodes in the main
    thread); pending handlers run in ascending signum
    order within one poll. Handler exceptions propagate
    out of PollSignals.
  - pthread_kill is exposed for the current thread only
    (the threading module is not ported); setitimer/
    getitimer and strsignal are not ported.
  - Initial dispositions mirror a fresh CPython process
    (all SIG_DFL except SIGINT = default_int_handler,
    which raises ESignalKeyboardInterrupt when polled);
    they are tracked in this unit's registry rather than
    queried from libc.
  - Text is byte strings (UTF-8 assumed for str). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ESignalValueError = class(Exception);
  ESignalOSError = class(Exception);
  ESignalKeyboardInterrupt = class(Exception);

{$ifdef darwin}
const
  SIG_BLOCK = 0;
  SIG_UNBLOCK = 1;
  SIG_SETMASK = 2;
  SIG_DFL_NUM = 0;
  SIG_IGN_NUM = 1;
  NSIG = 32;
  SIG_HUP = 1;
  SIG_INT = 2;
  SIG_QUIT = 3;
  SIG_ILL = 4;
  SIG_TRAP = 5;
  SIG_ABRT = 6;
  SIG_EMT = 7;
  SIG_FPE = 8;
  SIG_KILL = 9;
  SIG_BUS = 10;
  SIG_SEGV = 11;
  SIG_SYS = 12;
  SIG_PIPE = 13;
  SIG_ALRM = 14;
  SIG_TERM = 15;
  SIG_URG = 16;
  SIG_STOP = 17;
  SIG_TSTP = 18;
  SIG_CONT = 19;
  SIG_CHLD = 20;
  SIG_TTIN = 21;
  SIG_TTOU = 22;
  SIG_IO = 23;
  SIG_XCPU = 24;
  SIG_XFSZ = 25;
  SIG_VTALRM = 26;
  SIG_PROF = 27;
  SIG_WINCH = 28;
  SIG_INFO = 29;
  SIG_USR1 = 30;
  SIG_USR2 = 31;
  SIG_IOT = 6;
{$else}
const
  SIG_BLOCK = 0;
  SIG_UNBLOCK = 1;
  SIG_SETMASK = 2;
  SIG_DFL_NUM = 0;
  SIG_IGN_NUM = 1;
  NSIG = 65;
  SIG_HUP = 1;
  SIG_INT = 2;
  SIG_QUIT = 3;
  SIG_ILL = 4;
  SIG_TRAP = 5;
  SIG_ABRT = 6;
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
  SIG_PWR = 30;
  SIG_SYS = 31;
  SIG_IOT = 6;
  SIG_RTMIN = 34;
  SIG_RTMAX = 64;
{$endif}

type
  TSignalHandlerKind = (shDefault, shIgnore, shHandler,
    shDefaultIntHandler);

  TSignalHandler = procedure(Signum: Integer) of object;

  TSignalDisposition = record
    Kind: TSignalHandlerKind;
    Handler: TSignalHandler;
  end;

function SignalNameOf(Num: Integer;
  out Name: string): Boolean;
function SignalNumberOf(const Name: string;
  out Num: Integer): Boolean;
function SignalValidNumbers: TIntArray;
function SignalGetSignal(Signum: Integer): TSignalDisposition;
function SignalSignal(Signum: Integer;
  const Disp: TSignalDisposition): TSignalDisposition;
function SignalDisposeDefault: TSignalDisposition;
function SignalDisposeIgnore: TSignalDisposition;
function SignalDisposeHandler(
  H: TSignalHandler): TSignalDisposition;
function SignalSetHandler(Signum: Integer;
  H: TSignalHandler): TSignalDisposition;
function SignalSetDefault(Signum: Integer): TSignalDisposition;
function SignalSetIgnore(Signum: Integer): TSignalDisposition;
function PollSignals: Integer;
procedure RaiseSignal(Signum: Integer);
procedure SignalPthreadKillSelf(Signum: Integer);
function SignalAlarm(Seconds: Cardinal): Cardinal;
procedure SignalSiginterrupt(Signum: Integer;
  Flag: Boolean);
function SignalSetWakeupFd(Fd: Integer): Integer;
function SignalPause: Integer;
procedure SignalResetForTest;

implementation

type
  TSignalSlot = record
    Kind: TSignalHandlerKind;
    Handler: TSignalHandler;
    PendingCount: Integer;
  end;

const
  SIG_IOT_NUM = 6;

var
  Slots: array[0..64] of TSignalSlot;
  SlotsInit: Boolean = False;
  WakeFd: Integer = -1;

type
  TCHandler = procedure(Signum: Integer); cdecl;

function libc_signal_h(Signum: Integer;
  Handler: TCHandler): TCHandler; cdecl;
  external 'c' name 'signal';
function libc_raise_h(Signum: Integer): Integer; cdecl;
  external 'c' name 'raise';
function libc_alarm_h(Seconds: Cardinal): Cardinal; cdecl;
  external 'c' name 'alarm';
function libc_siginterrupt_h(Signum: Integer;
  Flag: Integer): Integer; cdecl;
  external 'c' name 'siginterrupt';
function libc_pause_h: Integer; cdecl;
  external 'c' name 'pause';
function libc_write_h(Fd: Integer;
  const Buf: Pointer; Count: Integer): Integer; cdecl;
  external 'c' name 'write';
function libc_pthread_self_h: Pointer; cdecl;
  external 'c' name 'pthread_self';
function libc_pthread_kill_h(Thread: Pointer;
  Signum: Integer): Integer; cdecl;
  external 'c' name 'pthread_kill';

procedure SignalTrap(Signum: Integer); cdecl;
var
  B: Byte;
begin
  if (Signum >= 0) and (Signum <= 64) then
    Inc(Slots[Signum].PendingCount);
  if WakeFd >= 0 then
  begin
    B := Byte(Signum);
    libc_write_h(WakeFd, @B, 1);
  end;
end;

procedure EnsureSlots;
var
  I: Integer;
begin
  if SlotsInit then
    Exit;
  SlotsInit := True;
  for I := 0 to High(Slots) do
  begin
    Slots[I].Kind := shDefault;
    Slots[I].PendingCount := 0;
  end;
  Slots[SIG_INT].Kind := shDefaultIntHandler;
  { CPython installs a C trap for SIGINT at startup so the
    process survives until the Python-level handler runs }
  libc_signal_h(SIG_INT, @SignalTrap);
end;

procedure CheckSignumRange(Signum: Integer);
begin
  if (Signum < 0) or (Signum >= NSIG) then
    raise ESignalValueError.Create(
      'signal number out of range');
end;

function SignalNameOf(Num: Integer;
  out Name: string): Boolean;
begin
  Result := True;
  case Num of
    SIG_HUP: Name := 'SIGHUP';
    SIG_INT: Name := 'SIGINT';
    SIG_QUIT: Name := 'SIGQUIT';
    SIG_ILL: Name := 'SIGILL';
    SIG_TRAP: Name := 'SIGTRAP';
    SIG_ABRT: Name := 'SIGABRT';
    SIG_BUS: Name := 'SIGBUS';
    SIG_FPE: Name := 'SIGFPE';
    SIG_KILL: Name := 'SIGKILL';
    SIG_SEGV: Name := 'SIGSEGV';
    SIG_PIPE: Name := 'SIGPIPE';
    SIG_ALRM: Name := 'SIGALRM';
    SIG_TERM: Name := 'SIGTERM';
    SIG_CHLD: Name := 'SIGCHLD';
    SIG_CONT: Name := 'SIGCONT';
    SIG_STOP: Name := 'SIGSTOP';
    SIG_TSTP: Name := 'SIGTSTP';
    SIG_TTIN: Name := 'SIGTTIN';
    SIG_TTOU: Name := 'SIGTTOU';
    SIG_URG: Name := 'SIGURG';
    SIG_XCPU: Name := 'SIGXCPU';
    SIG_XFSZ: Name := 'SIGXFSZ';
    SIG_VTALRM: Name := 'SIGVTALRM';
    SIG_PROF: Name := 'SIGPROF';
    SIG_WINCH: Name := 'SIGWINCH';
{$ifdef darwin}
    SIG_INFO: Name := 'SIGINFO';
{$endif}
    SIG_SYS: Name := 'SIGSYS';
{$ifdef darwin}
    SIG_EMT: Name := 'SIGEMT';
    SIG_USR1: Name := 'SIGUSR1';
    SIG_USR2: Name := 'SIGUSR2';
    SIG_IO: Name := 'SIGIO';
{$else}
    SIG_STKFLT: Name := 'SIGSTKFLT';
    SIG_USR1: Name := 'SIGUSR1';
    SIG_USR2: Name := 'SIGUSR2';
    SIG_IO: Name := 'SIGIO';
    SIG_PWR: Name := 'SIGPWR';
{$endif}
{$ifndef darwin}
    SIG_RTMIN: Name := 'SIGRTMIN';
    SIG_RTMAX: Name := 'SIGRTMAX';
{$endif}
  else
    Name := '';
    Result := False;
  end;
end;

function SignalNumberOf(const Name: string;
  out Num: Integer): Boolean;
var
  I: Integer;
  N: string;
begin
  Result := False;
  Num := 0;
  for I := 1 to NSIG - 1 do
  begin
    if SignalNameOf(I, N) and (N = Name) then
    begin
      Num := I;
      Exit(True);
    end;
  end;
  if Name = 'SIGIOT' then
  begin
    Num := SIG_IOT;
    Exit(True);
  end;
{$ifndef darwin}
  if Name = 'SIGPOLL' then
  begin
    Num := SIG_IO;
    Exit(True);
  end;
  if Name = 'SIGUNUSED' then
  begin
    Num := SIG_SYS;
    Exit(True);
  end;
{$endif}
end;

function SignalValidNumbers: TIntArray;
var
  I: Integer;
  N: string;
begin
  Result := nil;
  for I := 1 to NSIG - 1 do
  begin
    if SignalNameOf(I, N) then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := I;
    end;
  end;
{$ifndef darwin}
  SetLength(Result, System.Length(Result) + 1);
  Result[High(Result)] := SIG_RTMIN;
  SetLength(Result, System.Length(Result) + 1);
  Result[High(Result)] := SIG_RTMAX;
{$endif}
end;

function SignalDisposeDefault: TSignalDisposition;
begin
  Result.Kind := shDefault;
  Result.Handler := nil;
end;

function SignalDisposeIgnore: TSignalDisposition;
begin
  Result.Kind := shIgnore;
  Result.Handler := nil;
end;

function SignalDisposeHandler(
  H: TSignalHandler): TSignalDisposition;
begin
  Result.Kind := shHandler;
  Result.Handler := H;
end;

function SlotToDisposition(const Slot: TSignalSlot): TSignalDisposition;
begin
  Result.Kind := Slot.Kind;
  Result.Handler := Slot.Handler;
end;

procedure InstallLibc(Signum: Integer;
  Kind: TSignalHandlerKind);
begin
  case Kind of
    shDefault:
      libc_signal_h(Signum, TCHandler(0));
    shIgnore:
      libc_signal_h(Signum, TCHandler(1));
    shHandler, shDefaultIntHandler:
      libc_signal_h(Signum, @SignalTrap);
  end;
end;

function SignalGetSignal(Signum: Integer): TSignalDisposition;
begin
  EnsureSlots;
  CheckSignumRange(Signum);
  Result := SlotToDisposition(Slots[Signum]);
end;

function SignalSignal(Signum: Integer;
  const Disp: TSignalDisposition): TSignalDisposition;
begin
  EnsureSlots;
  CheckSignumRange(Signum);
  if (Signum = SIG_KILL) or (Signum = SIG_STOP) then
    raise ESignalOSError.Create(
      '[Errno 22] Invalid argument');
  Result := SlotToDisposition(Slots[Signum]);
  Slots[Signum].Kind := Disp.Kind;
  Slots[Signum].Handler := Disp.Handler;
  InstallLibc(Signum, Disp.Kind);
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

function PollSignals: Integer;
var
  I: Integer;
  H: TSignalHandler;
  K: TSignalHandlerKind;
begin
  EnsureSlots;
  Result := 0;
  for I := 1 to NSIG - 1 do
  begin
    while Slots[I].PendingCount > 0 do
    begin
      Dec(Slots[I].PendingCount);
      K := Slots[I].Kind;
      H := Slots[I].Handler;
      if K = shDefaultIntHandler then
        raise ESignalKeyboardInterrupt.Create('');
      if K = shHandler then
      begin
        Inc(Result);
        H(I);
      end;
    end;
  end;
end;

procedure RaiseSignal(Signum: Integer);
var
  Rc: Integer;
begin
  Rc := libc_raise_h(Signum);
  if Rc <> 0 then
    raise ESignalOSError.Create(
      '[Errno 22] Invalid argument');
end;

procedure SignalPthreadKillSelf(Signum: Integer);
var
  Rc: Integer;
begin
  Rc := libc_pthread_kill_h(libc_pthread_self_h(), Signum);
  if Rc <> 0 then
    raise ESignalOSError.Create(Format(
      '[Errno %d] Invalid argument', [Rc]));
end;

function SignalAlarm(Seconds: Cardinal): Cardinal;
begin
  Result := libc_alarm_h(Seconds);
end;

procedure SignalSiginterrupt(Signum: Integer;
  Flag: Boolean);
var
  Rc: Integer;
begin
  Rc := libc_siginterrupt_h(Signum,
    Ord(Flag));
  if Rc <> 0 then
    raise ESignalOSError.Create(Format(
      '[Errno %d] Invalid argument', [Rc]));
end;

function SignalSetWakeupFd(Fd: Integer): Integer;
begin
  Result := WakeFd;
  WakeFd := Fd;
end;

function SignalPause: Integer;
begin
  Result := libc_pause_h;
end;

procedure SignalResetForTest;
var
  I: Integer;
begin
  EnsureSlots;
  for I := 1 to NSIG - 1 do
  begin
    Slots[I].Kind := shDefault;
    Slots[I].Handler := nil;
    Slots[I].PendingCount := 0;
    libc_signal_h(I, TCHandler(0));
  end;
  Slots[SIG_INT].Kind := shDefaultIntHandler;
  libc_signal_h(SIG_INT, @SignalTrap);
  WakeFd := -1;
end;

end.
