unit Select;

{ Select - Free Pascal port of Python's select module.

  Translated from CPython 3.12.13 Modules/selectmodule.c: select()
  (seq2set/set2list with the negative-descriptor, FD_SETSIZE and
  timeout checks, EINTR retry with the remaining timeout), the poll
  object (register/modify/unregister/poll over an insertion-ordered
  descriptor table, unsigned-short event masks, ROUND_TIMEOUT
  millisecond timeouts) and the epoll object (sizehint/flags checks,
  register/modify/unregister through epoll_ctl, poll with the
  maxevents check, close/closed/fileno), with the POLL* and EPOLL*
  constants of Linux.

  Adaptations:
  - File objects are integer descriptors (PyObject_AsFileDescriptor
    on an int); results are arrays of records.
  - A timeout is a Double plus HasTimeout = False for None. A poll()
    timeout is in milliseconds, select()/epoll.poll() in seconds, as in
    Python.
  - OSError subclasses are one class, ESelectOSError, whose PyName is
    the class CPython picks from errno (FileNotFoundError,
    FileExistsError, PermissionError, BlockingIOError, ...); messages are
    '[Errno N] <strerror>' with glibc's texts.
  - The system calls are libc's (select, poll, epoll_create1,
    epoll_ctl, epoll_wait) with libc errno, so the same code runs on
    x86_64 and aarch64 Linux.
  - poll and epoll exist on UNIX only (epoll on Linux), as in CPython.
    On Windows select() runs over Winsock (sockets only), with
    CPython's Windows rules: an all-empty call sleeps for the timeout,
    a list longer than FD_SETSIZE raises ValueError 'too many file
    descriptors in select()', and errors are [WinError N]. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils;

const
  POLLIN = $001;
  POLLPRI = $002;
  POLLOUT = $004;
  POLLERR = $008;
  POLLHUP = $010;
  POLLNVAL = $020;
  POLLRDNORM = $040;
  POLLRDBAND = $080;
  POLLWRNORM = $100;
  POLLWRBAND = $200;
  POLLMSG = $400;
  POLLRDHUP = $2000;

  EPOLLIN = $001;
  EPOLLPRI = $002;
  EPOLLOUT = $004;
  EPOLLERR = $008;
  EPOLLHUP = $010;
  EPOLLRDNORM = $040;
  EPOLLRDBAND = $080;
  EPOLLWRNORM = $100;
  EPOLLWRBAND = $200;
  EPOLLMSG = $400;
  EPOLLRDHUP = $2000;
  EPOLLEXCLUSIVE = LongWord(1) shl 28;
  EPOLLONESHOT = LongWord(1) shl 30;
  EPOLLET = LongWord(1) shl 31;
  EPOLL_CLOEXEC = $80000;

  {$IFDEF WINDOWS}
  FD_SETSIZE = 512;
  {$ELSE}
  FD_SETSIZE = 1024;
  {$ENDIF}

type
  ESelectError = class(Exception)
  public
    PyName: string;
  end;
  ESelectValueError = class(ESelectError);
  ESelectTypeError = class(ESelectError);
  ESelectOverflowError = class(ESelectError);
  ESelectKeyError = class(ESelectError);
  ESelectOSError = class(ESelectError)
  public
    Errno: Integer;
    WinError: Integer;
  end;

  TFdArray = array of Integer;

  TPollResult = record
    Fd: Integer;
    Events: Integer;
  end;
  TPollResultArray = array of TPollResult;

  {$IFDEF UNIX}
  { select.poll }
  TPollObject = class
  private
    FFds: TFdArray;
    FMasks: array of Word;
    function Find(Fd: Integer): Integer;
  public
    procedure RegisterFd(Fd: Integer; EventMask: Int64 = POLLIN or
      POLLPRI or POLLOUT);
    procedure Modify(Fd: Integer; EventMask: Int64);
    procedure Unregister(Fd: Integer);
    { timeout in milliseconds; HasTimeout = False is None }
    function Poll(TimeoutMs: Double; HasTimeout: Boolean = True):
      TPollResultArray;
    function PollNone: TPollResultArray;
  end;
  {$ENDIF}

  {$IFDEF LINUX}
  { select.epoll }
  TEpollObject = class
  private
    FEpfd: Integer;
    procedure Ctl(Op, Fd: Integer; EventMask: Int64);
  public
    constructor Create(SizeHint: Integer = -1; Flags: Integer = 0);
    destructor Destroy; override;
    procedure Close;
    function Closed: Boolean;
    function FileNo: Integer;
    procedure RegisterFd(Fd: Integer; EventMask: Int64 = EPOLLIN or
      EPOLLPRI or EPOLLOUT);
    procedure Modify(Fd: Integer; EventMask: Int64);
    procedure Unregister(Fd: Integer);
    { timeout in seconds; HasTimeout = False is None }
    function Poll(Timeout: Double; HasTimeout: Boolean = True;
      MaxEvents: Integer = -1): TPollResultArray;
  end;
  {$ENDIF}

{ select.select(rlist, wlist, xlist, timeout); HasTimeout = False is
  None }
procedure SelectFds(const RList, WList, XList: array of Integer;
  Timeout: Double; HasTimeout: Boolean;
  out RReady, WReady, XReady: TFdArray);

{ OSError for an errno value, as PyErr_SetFromErrno raises it }
function SelectOSError(E: Integer): ESelectOSError;
{ CPython's OSError subclass name for errno E }
function OSErrorName(E: Integer): string;
{ glibc strerror text }
function ErrnoText(E: Integer): string;

implementation

uses
  Math
  {$IFDEF WINDOWS}, WinSock2, Windows{$ENDIF};

{$IFDEF UNIX}
{$IFDEF DARWIN}
function c_errno_location: PInteger; cdecl; external 'c' name '__error';
{$ELSE}
function c_errno_location: PInteger; cdecl;
  external 'c' name '__errno_location';
{$ENDIF}

type
  TCFdSet = record
    { one bit for each descriptor }
    Bits: array[0..FD_SETSIZE div (8 * SizeOf(PtrUInt)) - 1] of PtrUInt;
  end;
  PCFdSet = ^TCFdSet;
  TCTimeVal = record
    Sec: PtrInt;
    USec: PtrInt;
  end;
  PCTimeVal = ^TCTimeVal;
  TCPollFd = record
    Fd: LongInt;
    Events: SmallInt;
    REvents: SmallInt;
  end;
  PCPollFd = ^TCPollFd;

function c_select(N: LongInt; R, W, X: PCFdSet; T: PCTimeVal): LongInt;
  cdecl; external 'c' name 'select';
function c_poll(Fds: PCPollFd; N: PtrUInt; Timeout: LongInt): LongInt;
  cdecl; external 'c' name 'poll';

function LibcErrno: Integer;
begin
  { where the C library puts its error number }
  Result := c_errno_location^;
end;
{$ENDIF}

{$IFDEF LINUX}
type
  { without gaps on this processor, as the kernel wants it }
  TCEpollEvent = {$IFDEF CPUX86_64}packed{$ENDIF} record
    Events: LongWord;
    Data: QWord;
  end;
  PCEpollEvent = ^TCEpollEvent;

function c_epoll_create1(Flags: LongInt): LongInt; cdecl;
  external 'c' name 'epoll_create1';
function c_epoll_ctl(Epfd, Op, Fd: LongInt; Ev: PCEpollEvent): LongInt;
  cdecl; external 'c' name 'epoll_ctl';
function c_epoll_wait(Epfd: LongInt; Evs: PCEpollEvent;
  MaxEvents, Timeout: LongInt): LongInt; cdecl;
  external 'c' name 'epoll_wait';
function c_close(Fd: LongInt): LongInt; cdecl; external 'c' name 'close';

const
  EPOLL_CTL_ADD = 1;
  EPOLL_CTL_DEL = 2;
  EPOLL_CTL_MOD = 3;
{$ENDIF}

const
  { interrupted by a signal, and no such entry }
  C_EINTR = 4;
  C_ENOENT = 2;

function ErrnoText(E: Integer): string;
begin
  case E of
    1: Result := 'Operation not permitted';
    2: Result := 'No such file or directory';
    3: Result := 'No such process';
    4: Result := 'Interrupted system call';
    5: Result := 'Input/output error';
    9: Result := 'Bad file descriptor';
    11: Result := 'Resource temporarily unavailable';
    12: Result := 'Cannot allocate memory';
    13: Result := 'Permission denied';
    14: Result := 'Bad address';
    17: Result := 'File exists';
    20: Result := 'Not a directory';
    21: Result := 'Is a directory';
    22: Result := 'Invalid argument';
    23: Result := 'Too many open files in system';
    24: Result := 'Too many open files';
    32: Result := 'Broken pipe';
    38: Result := 'Function not implemented';
    40: Result := 'Too many levels of symbolic links';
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
    11, 115, 114: Result := 'BlockingIOError';
    17: Result := 'FileExistsError';
    20: Result := 'NotADirectoryError';
    21: Result := 'IsADirectoryError';
    32, 108: Result := 'BrokenPipeError';
    110: Result := 'TimeoutError';
    111: Result := 'ConnectionRefusedError';
    103: Result := 'ConnectionAbortedError';
    104: Result := 'ConnectionResetError';
    10: Result := 'ChildProcessError';
  else
    Result := 'OSError';
  end;
end;

function SelectOSError(E: Integer): ESelectOSError;
begin
  { Python's text and the name of its exception class }
  Result := ESelectOSError.CreateFmt('[Errno %d] %s', [E, ErrnoText(E)]);
  Result.PyName := OSErrorName(E);
  Result.Errno := E;
end;

function PlainOSError(const Msg: string): ESelectOSError;
begin
  Result := ESelectOSError.Create(Msg);
  Result.PyName := 'OSError';
end;

function ValueErr(const Msg: string): ESelectValueError;
begin
  Result := ESelectValueError.Create(Msg);
  Result.PyName := 'ValueError';
end;

function OverflowErr(const Msg: string): ESelectOverflowError;
begin
  Result := ESelectOverflowError.Create(Msg);
  Result.PyName := 'OverflowError';
end;

{ PyObject_AsFileDescriptor on an int }
function AsFileDescriptor(Fd: Int64): Integer;
begin
  if Fd < 0 then
    raise ValueErr(Format(
      'file descriptor cannot be a negative integer (%d)', [Fd]));
  if Fd > High(LongInt) then
    raise OverflowErr('Python int too large to convert to C int');
  Result := Fd;
end;

{ math.ceil / math.floor on a Double. Math.Ceil and Math.Floor return
  an Integer, which overflows past 2**31 (a 2.2 s timeout in
  nanoseconds). }
function CeilF(X: Double): Double;
begin
  { Int cuts off, so numbers above it need one more }
  Result := Int(X);
  if Result < X then
    Result := Result + 1;
end;

function FloorF(X: Double): Double;
begin
  Result := Int(X);
  { and negative ones need one less }
  if Result > X then
    Result := Result - 1;
end;

{ _PyTime_FromSecondsObject / FromMillisecondsObject with
  _PyTime_ROUND_TIMEOUT: nanoseconds, rounded away from zero... for a
  non-negative value ROUND_TIMEOUT is ROUND_UP (ceiling) }
function SecondsToNs(Seconds: Double): Int64;
var
  D: Double;
begin
  { a billionth of a second }
  D := Seconds * 1e9;
  if D >= 0 then
    D := CeilF(D)
  else
    D := FloorF(D);
  { the limits of Int64 }
  if (D >= 9.2233720368547758e18) or (D < -9.2233720368547758e18) then
    raise OverflowErr('timestamp too large to convert to C _PyTime_t');
  Result := Trunc(D);
end;

{ _PyTime_AsMilliseconds / AsTimeval with a ceiling rounding }
function NsToMsCeil(Ns: Int64): Int64;
begin
  Result := Ns div 1000000;
  if (Ns mod 1000000) > 0 then
    Inc(Result);
end;

{$IFDEF UNIX}
function MonotonicNs: Int64;
begin
  { a clock that never goes back }
  Result := Int64(GetTickCount64) * 1000000;
end;

{ seq2set }
function Seq2Set(const L: array of Integer; var S: TCFdSet;
  var MaxFd: Integer): Boolean;
var
  I, Fd: Integer;
begin
  { start with an empty set }
  FillChar(S, SizeOf(S), 0);
  for I := 0 to High(L) do
  begin
    Fd := AsFileDescriptor(L[I]);
    if Fd >= FD_SETSIZE then
      raise ValueErr('filedescriptor out of range in select()');
    { select wants to know the highest one }
    if Fd > MaxFd then
      MaxFd := Fd;
    { the right word, then the right bit in it }
    S.Bits[Fd div (8 * SizeOf(PtrUInt))] :=
      S.Bits[Fd div (8 * SizeOf(PtrUInt))] or
      (PtrUInt(1) shl (Fd mod (8 * SizeOf(PtrUInt))));
  end;
  Result := True;
end;

function FdIsSet(const S: TCFdSet; Fd: Integer): Boolean;
begin
  Result := (S.Bits[Fd div (8 * SizeOf(PtrUInt))] and
    (PtrUInt(1) shl (Fd mod (8 * SizeOf(PtrUInt))))) <> 0;
end;

{ set2list }
function Set2List(const L: array of Integer; const S: TCFdSet): TFdArray;
var
  I, N: Integer;
begin
  Result := nil;
  N := 0;
  for I := 0 to High(L) do
    { keep the order of the caller }
    if FdIsSet(S, L[I]) then
    begin
      SetLength(Result, N + 1);
      Result[N] := L[I];
      Inc(N);
    end;
end;

procedure SelectFds(const RList, WList, XList: array of Integer;
  Timeout: Double; HasTimeout: Boolean;
  out RReady, WReady, XReady: TFdArray);
var
  Ns, Deadline: Int64;
  R, W, X: TCFdSet;
  Tv: TCTimeVal;
  PTv: PCTimeVal;
  MaxFd, N, E: Integer;
  Us: Int64;
begin
  RReady := nil;
  WReady := nil;
  XReady := nil;
  Ns := 0;
  Deadline := 0;
  if HasTimeout then
  begin
    Ns := SecondsToNs(Timeout);
    if Ns < 0 then
      raise ValueErr('timeout must be non-negative');
  end;
  { no descriptor yet }
  MaxFd := -1;
  Seq2Set(RList, R, MaxFd);
  Seq2Set(WList, W, MaxFd);
  Seq2Set(XList, X, MaxFd);
  if HasTimeout then
    Deadline := MonotonicNs + Ns;
  { the time at which the waiting must end }
  repeat
    if HasTimeout then
    begin
      { select counts in millionths; round up }
      Us := Ns div 1000;
      if Ns mod 1000 > 0 then
        Inc(Us);
      Tv.Sec := Us div 1000000;
      Tv.USec := Us mod 1000000;
      PTv := @Tv;
    end
    else
      { nil waits without an end }
      PTv := nil;
    N := c_select(MaxFd + 1, @R, @W, @X, PTv);
    if N >= 0 then
      Break;
    E := LibcErrno;
    { anything but a signal is an error }
    if E <> C_EINTR then
      raise SelectOSError(E);
    { PEP 475: retry with the recomputed timeout }
    Seq2Set(RList, R, MaxFd);
    Seq2Set(WList, W, MaxFd);
    Seq2Set(XList, X, MaxFd);
    if HasTimeout then
    begin
      { the time that is left }
      Ns := Deadline - MonotonicNs;
      if Ns < 0 then
      begin
        { it is over: nothing is ready }
        FillChar(R, SizeOf(R), 0);
        FillChar(W, SizeOf(W), 0);
        FillChar(X, SizeOf(X), 0);
        Break;
      end;
    end;
  until False;
  { the sets hold only what is ready now }
  RReady := Set2List(RList, R);
  WReady := Set2List(WList, W);
  XReady := Set2List(XList, X);
end;

{ _PyLong_UnsignedShort_Converter }
function UShortMask(M: Int64): Word;
begin
  if M < 0 then
    raise ValueErr('value must be positive');
  if M > $FFFF then
    raise OverflowErr('Python int too large for C unsigned short');
  Result := M;
end;

function TPollObject.Find(Fd: Integer): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FFds) do
    if FFds[I] = Fd then
      Exit(I);
  Result := -1;
end;

procedure TPollObject.RegisterFd(Fd: Integer; EventMask: Int64);
var
  F, I: Integer;
  M: Word;
begin
  F := AsFileDescriptor(Fd);
  M := UShortMask(EventMask);
  I := Find(F);
  { known already: only the mask changes }
  if I >= 0 then
    FMasks[I] := M
  else
  begin
    I := Length(FFds);
    SetLength(FFds, I + 1);
    SetLength(FMasks, I + 1);
    FFds[I] := F;
    FMasks[I] := M;
  end;
end;

procedure TPollObject.Modify(Fd: Integer; EventMask: Int64);
var
  F, I: Integer;
  M: Word;
begin
  F := AsFileDescriptor(Fd);
  M := UShortMask(EventMask);
  I := Find(F);
  if I < 0 then
    raise SelectOSError(C_ENOENT);
  FMasks[I] := M;
end;

procedure TPollObject.Unregister(Fd: Integer);
var
  F, I, J: Integer;
  E: ESelectKeyError;
begin
  F := AsFileDescriptor(Fd);
  I := Find(F);
  if I < 0 then
  begin
    E := ESelectKeyError.Create(IntToStr(F));
    E.PyName := 'KeyError';
    raise E;
  end;
  { close the gap }
  for J := I to High(FFds) - 1 do
  begin
    FFds[J] := FFds[J + 1];
    FMasks[J] := FMasks[J + 1];
  end;
  SetLength(FFds, Length(FFds) - 1);
  SetLength(FMasks, Length(FMasks) - 1);
end;

function TPollObject.PollNone: TPollResultArray;
begin
  Result := Poll(0, False);
end;

function TPollObject.Poll(TimeoutMs: Double; HasTimeout: Boolean):
  TPollResultArray;
var
  Ufds: array of TCPollFd;
  Ns, Ms, Deadline: Int64;
  I, N, E, K: Integer;
begin
  Result := nil;
  { -1 waits without an end }
  Ms := -1;
  Ns := -1;
  Deadline := 0;
  if HasTimeout then
  begin
    Ns := SecondsToNs(TimeoutMs / 1000.0);
    { _PyTime_AsMilliseconds(ROUND_TIMEOUT) }
    if Ns >= 0 then
      Ms := NsToMsCeil(Ns)
    else
      Ms := -((-Ns) div 1000000);
    if (Ms < Low(LongInt)) or (Ms > High(LongInt)) then
      raise OverflowErr('timeout is too large');
    { a negative time also waits for ever, so it needs no end }
    if Ns >= 0 then
      Deadline := MonotonicNs + Ns;
  end;
  SetLength(Ufds, Length(FFds));
  for I := 0 to High(FFds) do
  begin
    Ufds[I].Fd := FFds[I];
    Ufds[I].Events := SmallInt(FMasks[I]);
    Ufds[I].REvents := 0;
  end;
  repeat
    if Length(Ufds) > 0 then
      N := c_poll(@Ufds[0], Length(Ufds), Ms)
    else
      { no descriptors: this is only a pause }
      N := c_poll(nil, 0, Ms);
    if N >= 0 then
      Break;
    E := LibcErrno;
    if E <> C_EINTR then
      raise SelectOSError(E);
    if HasTimeout and (Ns >= 0) then
    begin
      Ns := Deadline - MonotonicNs;
      if Ns < 0 then
      begin
        { the time is over: nothing is ready }
        N := 0;
        Break;
      end;
      Ms := NsToMsCeil(Ns);
    end;
  until False;
  SetLength(Result, N);
  K := 0;
  for I := 0 to High(Ufds) do
    { only those that something happened to }
    if (K < N) and (Ufds[I].REvents <> 0) then
    begin
      Result[K].Fd := Ufds[I].Fd;
      Result[K].Events := Word(Ufds[I].REvents);
      Inc(K);
    end;
  SetLength(Result, K);
end;
{$ENDIF}

{$IFDEF LINUX}
function ClosedEpoll: ESelectValueError;
begin
  Result := ValueErr('I/O operation on closed epoll object');
end;

constructor TEpollObject.Create(SizeHint: Integer; Flags: Integer);
begin
  inherited Create;
  FEpfd := -1;
  { the size is checked but has no other use today }
  if SizeHint = -1 then
    SizeHint := FD_SETSIZE - 1
  else if SizeHint <= 0 then
    raise ValueErr('negative sizehint');
  if (Flags <> 0) and (Flags <> EPOLL_CLOEXEC) then
    raise PlainOSError('invalid flags');
  { not passed on to programs that this one starts }
  FEpfd := c_epoll_create1(EPOLL_CLOEXEC);
  if FEpfd < 0 then
    raise SelectOSError(LibcErrno);
end;

destructor TEpollObject.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TEpollObject.Close;
begin
  if FEpfd >= 0 then
  begin
    { the number can be closed only once }
    c_close(FEpfd);
    FEpfd := -1;
  end;
end;

function TEpollObject.Closed: Boolean;
begin
  Result := FEpfd < 0;
end;

function TEpollObject.FileNo: Integer;
begin
  if FEpfd < 0 then
    raise ClosedEpoll;
  Result := FEpfd;
end;

procedure TEpollObject.Ctl(Op, Fd: Integer; EventMask: Int64);
var
  Ev: TCEpollEvent;
  R: Integer;
begin
  if FEpfd < 0 then
    raise ClosedEpoll;
  { the kernel gives Data back with each event }
  Ev.Events := LongWord(EventMask and $FFFFFFFF);
  Ev.Data := QWord(LongWord(Fd));
  if Op = EPOLL_CTL_DEL then
    R := c_epoll_ctl(FEpfd, Op, Fd, @Ev)
  else
    R := c_epoll_ctl(FEpfd, Op, Fd, @Ev);
  { for instance a descriptor that is not open }
  if R < 0 then
    raise SelectOSError(LibcErrno);
end;

{ eventmask is unsigned_int(bitwise=True): any int is masked to 32
  bits }
procedure TEpollObject.RegisterFd(Fd: Integer; EventMask: Int64);
begin
  Ctl(EPOLL_CTL_ADD, AsFileDescriptor(Fd), EventMask);
end;

procedure TEpollObject.Modify(Fd: Integer; EventMask: Int64);
begin
  Ctl(EPOLL_CTL_MOD, AsFileDescriptor(Fd), EventMask);
end;

procedure TEpollObject.Unregister(Fd: Integer);
begin
  Ctl(EPOLL_CTL_DEL, AsFileDescriptor(Fd), 0);
end;

function TEpollObject.Poll(Timeout: Double; HasTimeout: Boolean;
  MaxEvents: Integer): TPollResultArray;
var
  Ns, Ms, Deadline: Int64;
  Evs: array of TCEpollEvent;
  N, E, I: Integer;
begin
  Result := nil;
  if FEpfd < 0 then
    raise ClosedEpoll;
  Ms := -1;
  Ns := -1;
  Deadline := 0;
  if HasTimeout then
  begin
    Ns := SecondsToNs(Timeout);
    { _PyTime_AsMilliseconds(ROUND_CEILING) }
    if Ns >= 0 then
      Ms := NsToMsCeil(Ns)
    else
      Ms := -((-Ns) div 1000000);
    if (Ms < Low(LongInt)) or (Ms > High(LongInt)) then
      raise OverflowErr('timeout is too large');
    { any negative time means no end }
    if Ms < 0 then
      Ms := -1;
  end;
  { as many as Python takes by default }
  if MaxEvents = -1 then
    MaxEvents := FD_SETSIZE - 1
  else if MaxEvents < 1 then
    raise ValueErr(Format('maxevents must be greater than 0, got %d',
      [MaxEvents]));
  if Ns > 0 then
    Deadline := MonotonicNs + Ns;
  SetLength(Evs, MaxEvents);
  repeat
    { waits until something happens or the time is over }
    N := c_epoll_wait(FEpfd, @Evs[0], MaxEvents, Ms);
    if N >= 0 then
      Break;
    E := LibcErrno;
    if E <> C_EINTR then
      raise SelectOSError(E);
    if Ns > 0 then
    begin
      { the time that is left after a signal }
      Ns := Deadline - MonotonicNs;
      if Ns < 0 then
      begin
        N := 0;
        Break;
      end;
      Ms := NsToMsCeil(Ns);
    end;
  until False;
  SetLength(Result, N);
  for I := 0 to N - 1 do
  begin
    { the descriptor that was kept in Data }
    Result[I].Fd := LongInt(LongWord(Evs[I].Data));
    Result[I].Events := LongInt(Evs[I].Events);
  end;
end;
{$ENDIF}

{$IFDEF WINDOWS}
procedure SelectFds(const RList, WList, XList: array of Integer;
  Timeout: Double; HasTimeout: Boolean;
  out RReady, WReady, XReady: TFdArray);
var
  Ns: Int64;
  R, W, X: TFDSet;
  Tv: TTimeVal;
  PTv: PTimeVal;
  N, E: Integer;
  Us: Int64;
  Err: ESelectOSError;

  procedure Fill(const L: array of Integer; var S: TFDSet);
  var
    I: Integer;
  begin
    FD_ZERO(S);
    { the set of Windows is a list with a fixed size }
    if Length(L) > FD_SETSIZE then
      raise ValueErr('too many file descriptors in select()');
    for I := 0 to High(L) do
      FD_SET(TSocket(AsFileDescriptor(L[I])), S);
  end;

  function Back(const L: array of Integer; var S: TFDSet): TFdArray;
  var
    I, K: Integer;
  begin
    Result := nil;
    K := 0;
    for I := 0 to High(L) do
      { those that are still in the set are ready }
      if FD_ISSET(TSocket(L[I]), S) then
      begin
        SetLength(Result, K + 1);
        Result[K] := L[I];
        Inc(K);
      end;
  end;

begin
  RReady := nil;
  WReady := nil;
  XReady := nil;
  Ns := 0;
  if HasTimeout then
  begin
    Ns := SecondsToNs(Timeout);
    if Ns < 0 then
      raise ValueErr('timeout must be non-negative');
  end;
  Fill(RList, R);
  Fill(WList, W);
  Fill(XList, X);
  { round up to millionths of a second }
  Us := Ns div 1000;
  if Ns mod 1000 > 0 then
    Inc(Us);
  Tv.tv_sec := Us div 1000000;
  Tv.tv_usec := Us mod 1000000;
  if HasTimeout then
    PTv := @Tv
  else
    PTv := nil;
  if (Length(RList) = 0) and (Length(WList) = 0) and
    (Length(XList) = 0) then
  begin
    { Windows select() rejects three empty sets: sleep instead }
    if HasTimeout then
      Sleep(Us div 1000)
    else
      Sleep(INFINITE);
    Exit;
  end;
  { the first number has no meaning on Windows }
  N := WinSock2.select(0, @R, @W, @X, PTv);
  if N = SOCKET_ERROR then
  begin
    E := WSAGetLastError;
    Err := ESelectOSError.CreateFmt('[WinError %d] %s',
      [E, Trim(SysErrorMessage(E))]);
    Err.PyName := 'OSError';
    Err.WinError := E;
    { 22 is "invalid argument" }
    Err.Errno := 22;
    raise Err;
  end;
  RReady := Back(RList, R);
  WReady := Back(WList, W);
  XReady := Back(XList, X);
end;
{$ENDIF}

end.
