{ synchronize.py and semaphore.c }

const
  RECURSIVE_MUTEX = 0;
  SEMAPHORE_KIND = 1;
  SEM_VALUE_MAX = High(LongInt);

{ the start method of a context, of the default one for nil }
function IsForkContext(ACtx: TMpContext): Boolean; forward;

function MonoTime: Double;
begin
  { a clock that is never set back }
  Result := SocketX.MonotonicNs * 1e-9;
end;

function IsNone(T: Double): Boolean;
begin
  { MP_NONE is a huge negative number }
  Result := T < -1e299;
end;

procedure RaiseLastError;
{$IFDEF WINDOWS}
begin
  raise PyWindowsError(GetLastError);
end;
{$ELSE}
begin
  raise PyOSError(fpGetCErrno);
end;
{$ENDIF}

{$IFDEF UNIX}
const
  { the numbers differ between Linux and macOS }
  C_O_CREAT = {$IFDEF LINUX}$40{$ELSE}$200{$ENDIF};
  C_O_EXCL = {$IFDEF LINUX}$80{$ELSE}$800{$ENDIF};
  {$IFDEF LINUX}
  SEM_LIB = 'pthread';
  {$ELSE}
  SEM_LIB = 'c';
  {$ENDIF}
  SEM_FAILED = {$IFDEF DARWIN}Pointer(-1){$ELSE}Pointer(0){$ENDIF};

function c_sem_open(Name: PChar; Flags: Integer): Pointer; cdecl; varargs;
  external SEM_LIB name 'sem_open';
function c_sem_close(Sem: Pointer): Integer; cdecl;
  external SEM_LIB name 'sem_close';
function c_sem_unlink(Name: PChar): Integer; cdecl;
  external SEM_LIB name 'sem_unlink';
function c_sem_wait(Sem: Pointer): Integer; cdecl;
  external SEM_LIB name 'sem_wait';
function c_sem_trywait(Sem: Pointer): Integer; cdecl;
  external SEM_LIB name 'sem_trywait';
function c_sem_timedwait(Sem: Pointer; T: PTimeSpec): Integer; cdecl;
  external SEM_LIB name 'sem_timedwait';
function c_sem_post(Sem: Pointer): Integer; cdecl;
  external SEM_LIB name 'sem_post';
function c_sem_getvalue(Sem: Pointer; out V: LongInt): Integer; cdecl;
  external SEM_LIB name 'sem_getvalue';

type
  { SemLock._cleanup: removes the name at the end of the process }
  TSemName = class
    Name: string;
    procedure Unlink;
  end;

procedure TSemName.Unlink;
begin
  c_sem_unlink(PChar(Name));
  MpTrackerUnregister(Name, 'semaphore');
  Free;
end;
{$ENDIF}

{ the names of semaphores, sockets and memory: 8 random characters }
function RandomName: string;
begin
  EnterCriticalSection(BaseLock);
  try
    Result := NextCandidateName;
  finally
    LeaveCriticalSection(BaseLock);
  end;
end;

procedure TMpSemLock.Open(AKind, AValue, AMaxValue: Integer;
  ACtx: TMpContext);
{$IFDEF UNIX}
var
  I: Integer;
  N: TSemName;
{$ENDIF}
begin
  { a lock that counts, or a plain semaphore }
  FKind := AKind;
  FMaxValue := AMaxValue;
  FPid := CurrentPid;
  FIsForkCtx := IsForkContext(ACtx);
  {$IFDEF UNIX}
  FHandle := SEM_FAILED;
  if AValue < 0 then
    raise PyOSError(ESysEINVAL);
  { try new names until one is free }
  for I := 1 to 100 do
  begin
    FName := '/mp-' + RandomName;
    FHandle := c_sem_open(PChar(FName), C_O_CREAT or C_O_EXCL, &600,
      AValue);
    if FHandle <> SEM_FAILED then
      Break;
    if fpGetCErrno <> ESysEEXIST then
      RaiseLastError;
  end;
  if FHandle = SEM_FAILED then
    raise EPyFileExistsError.Create('cannot find name for semaphore');
  { a forked child has the handle, so the name can go now }
  if FIsForkCtx then
  begin
    if c_sem_unlink(PChar(FName)) < 0 then
      RaiseLastError;
    { none can open it by name any more }
    FName := '';
  end
  else
  begin
    { a new process needs the name to open it }
    FHasName := True;
    { so that it does not stay when this process is killed }
    MpTrackerRegister(FName, 'semaphore');
    N := TSemName.Create;
    N.Name := FName;
    FCleanup := TFinalizer.Create(@N.Unlink, 0);
  end;
  {$ELSE}
  FHandle := Pointer(CreateSemaphore(nil, AValue, AMaxValue, nil));
  if FHandle = nil then
    RaiseLastError;
  {$ENDIF}
  Debug('created semlock with handle ' + IntToStr(PtrInt(FHandle)));
  {$IFDEF UNIX}
  WatchForks;
  {$ENDIF}
end;

destructor TMpSemLock.Destroy;
begin
  if FCleanup <> nil then
    TFinalizer(FCleanup).Call;
  {$IFDEF UNIX}
  if FHandle <> SEM_FAILED then
    c_sem_close(FHandle);
  {$ELSE}
  if FHandle <> nil then
    CloseHandle(THandle(FHandle));
  {$ENDIF}
  inherited Destroy;
end;

procedure TMpSemLock.AfterFork;
begin
  { what the parent holds is not held by the child }
  FCount := 0;
end;

function TMpSemLock.GetState: TPickleValue;
var
  H: PtrInt;
  Name: TPickleValue;
begin
  AssertSpawning;
  {$IFDEF WINDOWS}
  { the child gets a handle of its own }
  H := SpawningPopen.DuplicateForChild(PtrInt(FHandle));
  {$ELSE}
  if FIsForkCtx then
    raise EPyRuntimeError.Create('A SemLock created in a fork context is ' +
      'being shared with a process in a spawn context. This is not ' +
      'supported. Please use the same context to create multiprocessing ' +
      'objects and Process.');
  H := PtrInt(FHandle);
  {$ENDIF}
  Name := PickleNone;
  if FHasName then
    Name := PickleStr(FName);
  Result := MpArgs([Int64(H), FKind, FMaxValue, @Name]);
end;

procedure TMpSemLock.SetState(const State: TPickleValue);
begin
  FHandle := Pointer(PtrInt(MpInt(State.Items[0])));
  FKind := MpInt(State.Items[1]);
  FMaxValue := MpInt(State.Items[2]);
  FPid := CurrentPid;
  {$IFDEF UNIX}
  { on Unix the number of the parent means nothing here }
  FHandle := SEM_FAILED;
  { but the name is known everywhere }
  FName := State.Items[3].StringValue;
  FHasName := True;
  FHandle := c_sem_open(PChar(FName), 0);
  if FHandle = SEM_FAILED then
    RaiseLastError;
  WatchForks;
  {$ENDIF}
  Debug('recreated blocker with handle ' + MpRepr(State.Items[0]));
end;

function TMpSemLock.IsMine: Boolean;
begin
  { the last thread that got it, and it still has it }
  Result := (FCount > 0) and (FLastTid = ThreadingGetIdent);
end;

{ The owner is set before the count and the count is lowered before the
  release, because no global lock keeps the other threads out in between. }

{$IFDEF UNIX}
function TMpSemLock.Acquire(Block: Boolean; Timeout: Double): Boolean;
var
  Res: Integer;
  Now_: TTimeVal;
  Deadline: TTimeSpec;
  Nsec: Int64;
begin
  { the same thread may take it again }
  if (FKind = RECURSIVE_MUTEX) and IsMine then
  begin
    InterlockedIncrement(FCount);
    Exit(True);
  end;
  Deadline := Default(TTimeSpec);
  if not IsNone(Timeout) then
  begin
    if Timeout < 0 then
      Timeout := 0;
    { the call wants a point in time, not a length }
    fpGetTimeOfDay(@Now_, nil);
    Nsec := Int64(Now_.tv_usec) * 1000 +
      Trunc(1e9 * Frac(Timeout) + 0.5);
    { whole seconds, with what the parts give together }
    Deadline.tv_sec := Now_.tv_sec + Trunc(Timeout) + Nsec div 1000000000;
    Deadline.tv_nsec := Nsec mod 1000000000;
  end;
  repeat
    { first without waiting, which is the usual case }
    Res := c_sem_trywait(FHandle);
  until (Res >= 0) or (fpGetCErrno <> ESysEINTR);
  { it was taken, so wait if that is wanted }
  if (Res < 0) and (fpGetCErrno = ESysEAGAIN) and Block then
    repeat
      if IsNone(Timeout) then
        Res := c_sem_wait(FHandle)
      else
        Res := c_sem_timedwait(FHandle, @Deadline);
    until (Res >= 0) or (fpGetCErrno <> ESysEINTR);
  if Res < 0 then
  begin
    { not free, or the time is over }
    if (fpGetCErrno = ESysEAGAIN) or (fpGetCErrno = ESysETIMEDOUT) then
      Exit(False);
    RaiseLastError;
  end;
  FLastTid := ThreadingGetIdent;
  InterlockedIncrement(FCount);
  Result := True;
end;

function TMpSemLock.GetValue: Integer;
begin
  if c_sem_getvalue(FHandle, Result) < 0 then
    RaiseLastError;
  { some systems count those that wait below 0 }
  if Result < 0 then
    Result := 0;
end;
{$ELSE}
function TMpSemLock.Acquire(Block: Boolean; Timeout: Double): Boolean;
var
  Msecs: DWORD;
begin
  if not Block then
    { the call wants milliseconds }
    Msecs := 0
  else if IsNone(Timeout) then
    Msecs := INFINITE
  else
  begin
    Timeout := Timeout * 1000;
    if Timeout < 0 then
      Timeout := 0
    else if Timeout >= 0.5 * INFINITE then
      raise EPyOverflowError.Create('timeout is too large');
    Msecs := Trunc(Timeout + 0.5);
  end;
  { the same thread may take it again }
  if (FKind = RECURSIVE_MUTEX) and IsMine then
  begin
    InterlockedIncrement(FCount);
    Exit(True);
  end;
  case WaitForSingleObject(THandle(FHandle), Msecs) of
    WAIT_TIMEOUT: Exit(False);
    { got it }
    WAIT_OBJECT_0: ;
  else
    RaiseLastError;
  end;
  FLastTid := ThreadingGetIdent;
  InterlockedIncrement(FCount);
  Result := True;
end;

function TMpSemLock.GetValue: Integer;
var
  Previous: LongInt;
begin
  { there is no call for it: take one and look while giving it back }
  Previous := 0;
  case WaitForSingleObject(THandle(FHandle), 0) of
    WAIT_OBJECT_0:
      begin
        if not ReleaseSemaphore(THandle(FHandle), 1, @Previous) then
          RaiseLastError;
        { Previous was without the one we had taken }
        Result := Previous + 1;
      end;
    { none left }
    WAIT_TIMEOUT: Result := 0;
  else
    RaiseLastError;
    Result := 0;
  end;
end;
{$ENDIF}

procedure TMpSemLock.Release;
var
  {$IFDEF UNIX}
  V: LongInt;
  {$ENDIF}
  Ok: Boolean;
begin
  if FKind = RECURSIVE_MUTEX then
  begin
    if not IsMine then
      raise EPyAssertionError.Create('attempt to release recursive lock ' +
        'not owned by thread');
    { taken more than once, so only count down }
    if FCount > 1 then
    begin
      InterlockedDecrement(FCount);
      Exit;
    end;
  end;
  {$IFDEF UNIX}
  if FKind <> RECURSIVE_MUTEX then
  begin
    if c_sem_getvalue(FHandle, V) < 0 then
      RaiseLastError;
    { one more would be too many }
    if V >= FMaxValue then
      raise EPyValueError.Create('semaphore or lock released too many ' +
        'times');
  end;
  InterlockedDecrement(FCount);
  Ok := c_sem_post(FHandle) >= 0;
  {$ELSE}
  InterlockedDecrement(FCount);
  Ok := ReleaseSemaphore(THandle(FHandle), 1, nil);
  {$ENDIF}
  if Ok then
    Exit;
  { it did not work, so set the count back }
  InterlockedIncrement(FCount);
  {$IFDEF WINDOWS}
  { Windows knows the largest value itself }
  if GetLastError = ERROR_TOO_MANY_POSTS then
    raise EPyValueError.Create('semaphore or lock released too many ' +
      'times');
  {$ENDIF}
  RaiseLastError;
end;

function TMpSemLock.IsZero: Boolean;
begin
  Result := GetValue = 0;
end;

function TMpSemLock.OwnerText(out Counted: string): string;
begin
  { the words of Python }
  Counted := 'nonzero';
  if IsMine then
  begin
    Result := MpCurrentProcess.Name;
    { the main thread is not named }
    if ThreadingCurrentThread.Name <> 'MainThread' then
      Result := Result + '|' + ThreadingCurrentThread.Name;
    Counted := IntToStr(FCount);
  end
  { free, so nobody has it }
  else if not IsZero then
  begin
    Result := 'None';
    Counted := '0';
  end
  { this process has it, but another thread }
  else if FCount > 0 then
    Result := 'SomeOtherThread'
  else
    Result := 'SomeOtherProcess';
end;

{ ---- semaphores and locks ---- }

constructor TMpSemaphore.Create(AValue: Integer; ACtx: TMpContext);
begin
  inherited Create;
  { no limit of its own }
  Open(SEMAPHORE_KIND, AValue, SEM_VALUE_MAX, ACtx);
end;

function TMpSemaphore.PyType: string;
begin
  Result := 'Semaphore';
end;

function TMpSemaphore.Repr: string;
begin
  Result := Format('<%s(value=%d)>', [PyType, GetValue]);
end;

constructor TMpBoundedSemaphore.Create(AValue: Integer; ACtx: TMpContext);
begin
  CreateBare;
  { the start is also the limit }
  Open(SEMAPHORE_KIND, AValue, AValue, ACtx);
end;

function TMpBoundedSemaphore.PyType: string;
begin
  Result := 'BoundedSemaphore';
end;

function TMpBoundedSemaphore.Repr: string;
begin
  Result := Format('<%s(value=%d, maxvalue=%d)>', [PyType, GetValue,
    FMaxValue]);
end;

constructor TMpLock.Create(ACtx: TMpContext);
begin
  inherited Create;
  { a lock is a semaphore with one place }
  Open(SEMAPHORE_KIND, 1, 1, ACtx);
end;

function TMpLock.PyType: string;
begin
  Result := 'Lock';
end;

function TMpLock.Repr: string;
var
  Counted: string;
begin
  Result := Format('<%s(owner=%s)>', [PyType, OwnerText(Counted)]);
end;

constructor TMpRLock.Create(ACtx: TMpContext);
begin
  inherited Create;
  Open(RECURSIVE_MUTEX, 1, 1, ACtx);
end;

function TMpRLock.PyType: string;
begin
  Result := 'RLock';
end;

function TMpRLock.Repr: string;
var
  Counted, Name: string;
begin
  Name := OwnerText(Counted);
  Result := Format('<%s(%s, %s)>', [PyType, Name, Counted]);
end;

{ ---- condition ---- }

constructor TMpCondition.Create(ALock: TMpSemLock; ACtx: TMpContext);
begin
  inherited Create;
  FLock := ALock;
  if FLock = nil then
  begin
    { without a lock it makes its own }
    FLock := TMpRLock.Create(ACtx);
    FOwnsLock := True;
  end;
  { how many wait }
  FSleeping := TMpSemaphore.Create(0, ACtx);
  { how many of them have been woken }
  FWoken := TMpSemaphore.Create(0, ACtx);
  { this is what they wait at }
  FWait := TMpSemaphore.Create(0, ACtx);
end;

destructor TMpCondition.Destroy;
begin
  if FOwnsLock then
    FLock.Free;
  FSleeping.Free;
  FWoken.Free;
  FWait.Free;
  inherited Destroy;
end;

function TMpCondition.PyType: string;
begin
  Result := 'Condition';
end;

function TMpCondition.GetState: TPickleValue;
begin
  AssertSpawning;
  Result := MpArgs([FLock, FSleeping, FWoken, FWait]);
end;

procedure TMpCondition.SetState(const State: TPickleValue);
begin
  FLock := TMpSemLock(MpObj(State.Items[0]));
  FSleeping := TMpSemaphore(MpObj(State.Items[1]));
  FWoken := TMpSemaphore(MpObj(State.Items[2]));
  FWait := TMpSemaphore(MpObj(State.Items[3]));
end;

function TMpCondition.Acquire(Block: Boolean; Timeout: Double): Boolean;
begin
  Result := FLock.Acquire(Block, Timeout);
end;

procedure TMpCondition.Release;
begin
  FLock.Release;
end;

function TMpCondition.Repr: string;
begin
  Result := Format('<%s(%s, %d)>', [PyType, FLock.Repr,
    { those that still sleep }
    FSleeping.GetValue - FWoken.GetValue]);
end;

function TMpCondition.Wait(Timeout: Double): Boolean;
var
  I, N: Integer;
begin
  if not FLock.IsMine then
    raise EPyAssertionError.Create('must acquire() condition before using ' +
      'wait()');
  { one more waits }
  FSleeping.Release;
  N := FLock.Count;
  { give it up fully, also if it was taken more than once }
  for I := 1 to N do
    FLock.Release;
  try
    { False when the time is over }
    Result := FWait.Acquire(True, Timeout);
  finally
    FWoken.Release;
    { as often as before }
    for I := 1 to N do
      FLock.Acquire;
  end;
end;

procedure TMpCondition.Notify(N: Integer);
var
  I, Sleepers: Integer;
begin
  if not FLock.IsMine then
    raise EPyAssertionError.Create('lock is not owned');
  { nobody may be on the way at this moment }
  if FWait.Acquire(False) then
    raise EPyAssertionError.Create('notify: Should not have been able to ' +
      'acquire _wait_semaphore');
  { those that woke up without us since the last time }
  while FWoken.Acquire(False) do
    if not FSleeping.Acquire(False) then
      raise EPyAssertionError.Create('notify: Bug in sleeping_count.' +
        'acquire- res should not be False');
  Sleepers := 0;
  { wake up at most N }
  while (Sleepers < N) and FSleeping.Acquire(False) do
  begin
    FWait.Release;
    Inc(Sleepers);
  end;
  if Sleepers > 0 then
  begin
    { until all of them have really got it }
    for I := 1 to Sleepers do
      FWoken.Acquire;
    { take back what is left when one gave up in time }
    while FWait.Acquire(False) do
      ;
  end;
end;

procedure TMpCondition.NotifyAll;
begin
  Notify(MaxInt);
end;

function TMpCondition.WaitFor(Predicate: TMpNestedPredicate;
  Timeout: Double): Boolean;
var
  EndTime, Left: Double;
begin
  Result := Predicate();
  Left := MP_NONE;
  EndTime := 0;
  if not IsNone(Timeout) then
    EndTime := MonoTime + Timeout;
  { the condition can be true already }
  while not Result do
  begin
    if not IsNone(Timeout) then
    begin
      Left := EndTime - MonoTime;
      if Left <= 0 then
        Break;
    end;
    { each wait can end without a reason }
    Wait(Left);
    Result := Predicate();
  end;
end;

function TMpCondition.WaitFor(Predicate: TMpPredicate; Timeout: Double):
  Boolean;

  function Nested: Boolean;
  begin
    Result := Predicate();
  end;

begin
  { so there is only one loop }
  Result := WaitFor(@Nested, Timeout);
end;

{ ---- event ---- }

constructor TMpEvent.Create(ACtx: TMpContext);
begin
  inherited Create;
  FCond := TMpCondition.Create(TMpLock.Create(ACtx), ACtx);
  { the lock was made here, so it must be freed there }
  FCond.FOwnsLock := True;
  FFlag := TMpSemaphore.Create(0, ACtx);
end;

destructor TMpEvent.Destroy;
begin
  FCond.Free;
  FFlag.Free;
  inherited Destroy;
end;

function TMpEvent.PyType: string;
begin
  Result := 'Event';
end;

{ CPython pickles the dictionary of the object }
function TMpEvent.GetState: TPickleValue;
begin
  Result := MpArgs([FCond, FFlag]);
end;

procedure TMpEvent.SetState(const State: TPickleValue);
begin
  FCond := TMpCondition(MpObj(State.Items[0]));
  FFlag := TMpSemaphore(MpObj(State.Items[1]));
end;

function TMpEvent.IsSet: Boolean;
begin
  FCond.Acquire;
  try
    { a flag is a semaphore with 0 or 1 }
    Result := FFlag.Acquire(False);
    if Result then
      FFlag.Release;
  finally
    FCond.Release;
  end;
end;

procedure TMpEvent.SetEvent;
begin
  FCond.Acquire;
  try
    { down to 0 first, so it never gets above 1 }
    FFlag.Acquire(False);
    FFlag.Release;
    FCond.NotifyAll;
  finally
    FCond.Release;
  end;
end;

procedure TMpEvent.Clear;
begin
  FCond.Acquire;
  try
    FFlag.Acquire(False);
  finally
    FCond.Release;
  end;
end;

function TMpEvent.Wait(Timeout: Double): Boolean;
begin
  FCond.Acquire;
  try
    { it is set already }
    if FFlag.Acquire(False) then
      FFlag.Release
    else
      FCond.Wait(Timeout);
    { it may have been cleared again, or the time was over }
    Result := FFlag.Acquire(False);
    if Result then
      FFlag.Release;
  finally
    FCond.Release;
  end;
end;

function TMpEvent.Repr: string;
var
  S: string;
begin
  S := 'unset';
  if IsSet then
    S := 'set';
  Result := Format('<%s at 0x%s %s>', [PyType,
    LowerCase(HexStr(PtrUInt(Self), 12)), S]);
end;
