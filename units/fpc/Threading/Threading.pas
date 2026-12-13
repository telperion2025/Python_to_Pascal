unit Threading;

{ Threading - Pascal port of CPython 3.12 Lib/threading.py
  subset over FPC TThread/SyncObjs: Thread, Lock, RLock,
  Event, Condition, Semaphore/BoundedSemaphore, Barrier,
  Timer, local, and the current/main/enumerate queries.

  Deviations:
  - Targets are method pointers (procedure of object);
    CPython callables/args tuples are represented by the
    receiver object's state. Auto-generated thread names
    are 'Thread-N' without CPython 3.12's target suffix.
  - NativeId returns the FPC thread id cast to Int64
    (CPython returns the OS thread id; equal on Linux,
    a mach port number on Darwin in CPython).
  - Thread exceptions are captured into the thread
    object's ExceptionClass/ExceptionMessage properties
    instead of being printed via threading.excepthook.
  - stack_size is not supported (raises EThreadingError).
  - Condition.wait releases/reacquires the underlying
    lock with CPython's save/restore counts for RLock;
    timeouts poll at 1 ms granularity internally for
    Lock/RLock acquisition.
  - ThreadLocal storage is keyed by thread identity and
    retained after thread exit (a reused OS thread may
    observe stale values; entries are not collected).
  - Programs using this unit must list cthreads first
    in their uses clause (FPC threading requirement, as
    with the Futures unit).
  - Text is byte strings (UTF-8 assumed for str). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, SyncObjs, PyTypes, Futures;

type
  EThreadingError = class(Exception);
  EThreadingValueError = class(Exception);
  EBROKENBarrierError = class(EThreadingError);

  TThreadTarget = procedure of object;

  TThreadObj = class;

  TThreadRunner = class(Classes.TThread)
  private
    FOwner: TThreadObj;
  public
    constructor CreateForOwner(O: TThreadObj);
    procedure Execute; override;
  end;

  TThreadObj = class
  private
    FName: string;
    FDaemon: Boolean;
    FTarget: TThreadTarget;
    FHasTarget: Boolean;
    FRunner: TThreadRunner;
    FStarted: Boolean;
    FIdent: Int64;
    FNativeId: Int64;
    FHasException: Boolean;
    FExceptionClass: string;
    FExceptionMessage: string;
    FFinished: TEvent;
    procedure SetDaemon(V: Boolean);
    procedure ExecuteTarget;
  public
    constructor Create;
    constructor CreateNamed(const AName: string);
    constructor CreateWithTarget(ATarget: TThreadTarget;
      const AName: string = '');
    destructor Destroy; override;
    procedure Run; virtual;
    procedure Start;
    function Join(TimeoutMs: Integer = -1): Boolean;
    function IsAlive: Boolean;
    property Name: string read FName write FName;
    property Daemon: Boolean read FDaemon write SetDaemon;
    function IsDaemon: Boolean;
    property Ident: Int64 read FIdent;
    property NativeId: Int64 read FNativeId;
    property HasException: Boolean read FHasException;
    property ExceptionClass: string read FExceptionClass;
    property ExceptionMessage: string read FExceptionMessage;
  end;

  TTimer = class(TThreadObj)
  private
    FInterval: Double;
    FTimerTarget: TThreadTarget;
    FCancelEvent: TEvent;
  public
    constructor Create(IntervalSec: Double;
      ATarget: TThreadTarget);
    destructor Destroy; override;
    procedure Run; override;
    procedure Cancel;
  end;

type
  TThreadObjArray = array of TThreadObj;

function ThreadingCurrentThread: TThreadObj;
function ThreadingMainThread: TThreadObj;
function ThreadingGetIdent: Int64;
function ThreadingActiveCount: Integer;
function ThreadingEnumerate: TThreadObjArray;

type
  TLockObj = class
  private
    FCS: TCriticalSection;
    FCount: Integer;
    FOwner: Int64;
  public
    constructor Create;
    destructor Destroy; override;
    function Acquire(Blocking: Boolean = True;
      TimeoutMs: Integer = -1): Boolean;
    procedure Release;
    function Locked: Boolean;
    procedure Enter;
    procedure Leave;
  end;


  TRlockObj = class
  private
    FCS: TCriticalSection;
    FOwner: Int64;
    FCount: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    function Acquire(Blocking: Boolean = True;
      TimeoutMs: Integer = -1): Boolean;
    procedure Release;
    function Locked: Boolean;
    function IsOwned: Boolean;
    procedure Enter;
    procedure Leave;
    function ReleaseAllSave: Integer;
    procedure AcquireRestore(Count: Integer);
  end;

  TThreadEvent = class
  private
    FEvent: TEvent;
  public
    constructor Create;
    destructor Destroy; override;
    function IsSet: Boolean;
    procedure SetEvent;
    procedure Clear;
    function Wait(TimeoutMs: Integer = -1): Boolean;
  end;

  TConditionObj = class
  private
    FLock: TRlockObj;
    FOwnLock: Boolean;
    FPlainLock: TLockObj;
    FUsePlain: Boolean;
    FWaiters: array of TEvent;
    FCS: TCriticalSection;
    function ReleaseAll: Integer;
    procedure AcquireRestore(Count: Integer);
  public
    constructor Create; overload;
    constructor CreateWithRLock(L: TRlockObj);
    constructor CreateWithLock(L: TLockObj);
    destructor Destroy; override;
    function Acquire(Blocking: Boolean = True;
      TimeoutMs: Integer = -1): Boolean;
    procedure Release;
    function Wait(TimeoutMs: Integer = -1): Boolean;
    procedure Notify(Num: Integer = 1);
    procedure NotifyAll;
  end;

  TSemaphoreObj = class
  private
    FCS: TCriticalSection;
    FEvent: TEvent;
    FCount: Integer;
    FInitial: Integer;
    FBounded: Boolean;
  public
    constructor Create(InitialValue: Integer = 1;
      Bounded: Boolean = False);
    destructor Destroy; override;
    function Acquire(Blocking: Boolean = True;
      TimeoutMs: Integer = -1): Boolean;
    procedure Release;
  end;

  TBarrier = class
  private
    FParties: Integer;
    FCount: Integer;
    FGeneration: Integer;
    FState: Integer;
    FAction: TThreadTarget;
    FTimeoutMs: Integer;
    FCond: TConditionObj;
    procedure BreakInternal;
    procedure ExitInternal;
  public
    constructor Create(Parties: Integer;
      Action: TThreadTarget = nil;
      TimeoutMs: Integer = -1);
    destructor Destroy; override;
    function Wait(TimeoutMs: Integer = -1): Integer;
    procedure Reset;
    procedure Abort;
    property Parties: Integer read FParties;
    function NWaiting: Integer;
    function Broken: Boolean;
  end;

  TThreadLocalObj = class
  private
    FKeys: TStringArray;
    FValues: array of TFutValue;
    FOwners: array of Int64;
    FCS: TCriticalSection;
    function FindSlot(Owner: Int64;
      const Name: string): Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure SetValue(const Name: string;
      const V: TFutValue);
    function GetValue(const Name: string;
      out V: TFutValue): Boolean;
    function HasValue(const Name: string): Boolean;
    procedure DelValue(const Name: string);
  end;

implementation

uses
  StringX;

{ ---- registry ---- }

var
  GEventCounter: LongWord = 0;

function NewNamedEvent: TEvent;
var
  Idx: LongWord;
  Nm: string;
begin
  Idx := InterlockedIncrement(GEventCounter);
  Nm := 'fpc_threading_' + IntToStr(Idx) + '_' +
    IntToStr(Int64(GetTickCount64 and $FFFFFF));
  Result := TEvent.Create(nil, True, False, Nm);
end;

var
  GMainFPThread: Classes.TThread = nil;
  GRegCS: TCriticalSection = nil;
  GThreads: array of TThreadObj;
  GCounter: Integer = 0;
  GMainThread: TThreadObj = nil;

function CurrentThreadKey: Int64;
begin
  Result := Int64(PtrUInt(Classes.TThread.CurrentThread));
end;

procedure RegistryAdd(T: TThreadObj);
begin
  SetLength(GThreads, System.Length(GThreads) + 1);
  GThreads[High(GThreads)] := T;
end;

procedure RegistryRemove(T: TThreadObj);
var
  I: Integer;
begin
  for I := 0 to High(GThreads) do
    if GThreads[I] = T then
    begin
      if I < High(GThreads) then
        Move(GThreads[I + 1], GThreads[I],
          (System.Length(GThreads) - I - 1) *
          SizeOf(TThreadObj));
      SetLength(GThreads, System.Length(GThreads) - 1);
      Exit;
    end;
end;

function RegistryFindByKey(Key: Int64): TThreadObj;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(GThreads) do
    if GThreads[I].FIdent = Key then
      Exit(GThreads[I]);
end;

function ThreadingMainThread: TThreadObj;
begin
  if GMainThread = nil then
  begin
    GMainThread := TThreadObj.CreateNamed('MainThread');
    GMainThread.FDaemon := False;
    GMainThread.FIdent := CurrentThreadKey;
    GMainThread.FNativeId := GMainThread.FIdent;
    GMainThread.FStarted := True;
  end;
  Result := GMainThread;
end;

function ThreadingCurrentThread: TThreadObj;
var
  Key: Int64;
  T: TThreadObj;
begin
  Key := CurrentThreadKey;
  if (GMainThread <> nil) and (GMainThread.FIdent = Key) then
    Exit(GMainThread);
  if Classes.TThread.CurrentThread = GMainFPThread then
    Exit(ThreadingMainThread);
  GRegCS.Acquire;
  try
    T := RegistryFindByKey(Key);
  finally
    GRegCS.Release;
  end;
  if T <> nil then
    Exit(T);
  { unregistered thread (not started through this unit):
    return a transient wrapper (documented) }
  Result := TThreadObj.Create;
  Result.FName := 'Thread';
  Result.FIdent := Key;
  Result.FNativeId := Key;
  Result.FStarted := True;
end;

function ThreadingGetIdent: Int64;
begin
  Result := ThreadingCurrentThread.Ident;
end;

function ThreadingActiveCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  GRegCS.Acquire;
  try
    for I := 0 to High(GThreads) do
      if GThreads[I].IsAlive then
        Inc(Result);
  finally
    GRegCS.Release;
  end;
  if (GMainThread <> nil) then
    Inc(Result);
end;

function ThreadingEnumerate: TThreadObjArray;
begin
  Result := nil;
  GRegCS.Acquire;
  try
    SetLength(Result, System.Length(GThreads) + 1);
    Result[0] := ThreadingMainThread;
    if System.Length(GThreads) > 0 then
      Move(GThreads[0], Result[1],
        System.Length(GThreads) * SizeOf(TThreadObj));
  finally
    GRegCS.Release;
  end;
end;

{ ---- TThreadObj ---- }

constructor TThreadRunner.CreateForOwner(O: TThreadObj);
begin
  inherited Create(True);
  FOwner := O;
  FreeOnTerminate := False;
end;

procedure TThreadRunner.Execute;
begin
  FOwner.ExecuteTarget;
end;

constructor TThreadObj.Create;
begin
  CreateNamed('');
end;

constructor TThreadObj.CreateNamed(const AName: string);
var
  Cur: TThreadObj;
begin
  inherited Create;
  if AName <> '' then
    FName := AName
  else
  begin
    GCounter := GCounter + 1;
    FName := Format('Thread-%d', [GCounter]);
  end;
  if Classes.TThread.CurrentThread = GMainFPThread then
    FDaemon := False
  else
  begin
    FDaemon := False;
    GRegCS.Acquire;
    try
      Cur := RegistryFindByKey(CurrentThreadKey);
      if Cur <> nil then
        FDaemon := Cur.FDaemon;
    finally
      GRegCS.Release;
    end;
  end;
  FTarget := nil;
  FHasTarget := False;
  FRunner := nil;
  FStarted := False;
  FIdent := 0;
  FNativeId := 0;
  FHasException := False;
  FExceptionClass := '';
  FExceptionMessage := '';
  FFinished := NewNamedEvent;
end;

constructor TThreadObj.CreateWithTarget(
  ATarget: TThreadTarget;
  const AName: string = '');
begin
  CreateNamed(AName);
  FTarget := ATarget;
  FHasTarget := True;
end;

destructor TThreadObj.Destroy;
begin
  try
    if FRunner <> nil then
    begin
      if IsAlive then
        Join(-1);
      FRunner.Free;
    end;
  except
    on E: Exception do
      ;
  end;
  FFinished.Free;
  inherited Destroy;
end;

procedure TThreadObj.SetDaemon(V: Boolean);
begin
  if FStarted then
    raise EThreadingError.Create(
      'cannot set daemon status of active thread');
  FDaemon := V;
end;

function TThreadObj.IsDaemon: Boolean;
begin
  Result := FDaemon;
end;

procedure TThreadObj.ExecuteTarget;
begin
  try
    Run;
  except
    on E: Exception do
    begin
      FHasException := True;
      FExceptionClass := E.ClassName;
      FExceptionMessage := E.Message;
    end;
  end;
  FFinished.SetEvent;
  GRegCS.Acquire;
  try
    RegistryRemove(Self);
  finally
    GRegCS.Release;
  end;
end;

procedure TThreadObj.Run;
begin
  if FHasTarget then
    FTarget;
end;

procedure TThreadObj.Start;
begin
  if FStarted then
    raise EThreadingError.Create(
      'threads can only be started once');
  FStarted := True;
  FRunner := TThreadRunner.CreateForOwner(Self);
  FIdent := Int64(FRunner.ThreadID);
  FNativeId := FIdent;
  GRegCS.Acquire;
  try
    RegistryAdd(Self);
  finally
    GRegCS.Release;
  end;
  FRunner.Start;
end;

function TThreadObj.IsAlive: Boolean;
begin
  Result := FStarted and
    (FFinished.WaitFor(0) <> wrSignaled);
end;

function TThreadObj.Join(TimeoutMs: Integer = -1): Boolean;
var
  WR: TWaitResult;
begin
  if not FStarted then
    Exit(True);
  if TimeoutMs < 0 then
    WR := FFinished.WaitFor(INFINITE)
  else
    WR := FFinished.WaitFor(Cardinal(TimeoutMs));
  Result := WR = wrSignaled;
end;

{ ---- Timer ---- }

constructor TTimer.Create(IntervalSec: Double;
  ATarget: TThreadTarget);
begin
  inherited CreateWithTarget(ATarget);
  FInterval := IntervalSec;
  FTimerTarget := ATarget;
  FCancelEvent := NewNamedEvent;
end;

destructor TTimer.Destroy;
begin
  Cancel;
  inherited Destroy;
  FCancelEvent.Free;
end;

procedure TTimer.Run;
var
  Ms: Cardinal;
  WR: TWaitResult;
begin
  Ms := Cardinal(Round(FInterval * 1000));
  WR := FCancelEvent.WaitFor(Ms);
  if (WR <> wrSignaled) and (FTimerTarget <> nil) then
    FTimerTarget;
end;

procedure TTimer.Cancel;
begin
  if FCancelEvent <> nil then
    FCancelEvent.SetEvent;
end;

{ ---- Lock ---- }

constructor TLockObj.Create;
begin
  inherited Create;
  FCS := TCriticalSection.Create;
  FCount := 0;
  FOwner := 0;
end;

destructor TLockObj.Destroy;
begin
  FCS.Free;
  inherited Destroy;
end;

function TLockObj.Acquire(Blocking: Boolean = True;
  TimeoutMs: Integer = -1): Boolean;
var
  Deadline: UInt64;
  Me: Int64;
begin
  Me := CurrentThreadKey;
  if FOwner = Me then
  begin
    { CPython Lock is not recursive: same-thread
      re-acquire blocks (or times out) }
    if not Blocking then
      Exit(False);
    if TimeoutMs < 0 then
    begin
      while True do
        Sleep(1);
    end;
    Deadline := GetTickCount64 + Cardinal(TimeoutMs);
    while GetTickCount64 < Deadline do
      Sleep(1);
    Exit(False);
  end;
  if not Blocking then
  begin
    Result := FCS.TryEnter;
    if Result then
    begin
      FOwner := Me;
      Inc(FCount);
    end;
    Exit;
  end;
  if TimeoutMs < 0 then
  begin
    FCS.Acquire;
    FOwner := Me;
    Inc(FCount);
    Exit(True);
  end;
  Deadline := GetTickCount64 + Cardinal(TimeoutMs);
  while True do
  begin
    if FCS.TryEnter then
    begin
      FOwner := Me;
      Inc(FCount);
      Exit(True);
    end;
    if GetTickCount64 >= Deadline then
      Exit(False);
    Sleep(1);
  end;
end;

procedure TLockObj.Release;
begin
  if FCount = 0 then
    raise EThreadingError.Create(
      'release unlocked lock');
  Dec(FCount);
  if FCount = 0 then
    FOwner := 0;
  FCS.Release;
end;

function TLockObj.Locked: Boolean;
begin
  Result := FCount > 0;
end;

procedure TLockObj.Enter;
begin
  Acquire(True, -1);
end;

procedure TLockObj.Leave;
begin
  Release;
end;

{ ---- RLock ---- }

constructor TRlockObj.Create;
begin
  inherited Create;
  FCS := TCriticalSection.Create;
  FOwner := 0;
  FCount := 0;
end;

destructor TRlockObj.Destroy;
begin
  FCS.Free;
  inherited Destroy;
end;

function TRlockObj.Acquire(Blocking: Boolean = True;
  TimeoutMs: Integer = -1): Boolean;
var
  Me: Int64;
  Deadline: UInt64;
begin
  Me := CurrentThreadKey;
  if FOwner = Me then
  begin
    Inc(FCount);
    Exit(True);
  end;
  if not Blocking then
  begin
    Result := FCS.TryEnter;
    if Result then
    begin
      FOwner := Me;
      FCount := 1;
    end;
    Exit;
  end;
  if TimeoutMs < 0 then
  begin
    FCS.Acquire;
    FOwner := Me;
    FCount := 1;
    Exit(True);
  end;
  Deadline := GetTickCount64 + Cardinal(TimeoutMs);
  while True do
  begin
    if FCS.TryEnter then
    begin
      FOwner := Me;
      FCount := 1;
      Exit(True);
    end;
    if GetTickCount64 >= Deadline then
      Exit(False);
    Sleep(1);
  end;
end;

procedure TRlockObj.Release;
begin
  if FOwner <> CurrentThreadKey then
    raise EThreadingError.Create(
      'cannot release un-acquired lock');
  Dec(FCount);
  if FCount = 0 then
  begin
    FOwner := 0;
    FCS.Release;
  end;
end;

function TRlockObj.Locked: Boolean;
begin
  Result := FCount > 0;
end;

function TRlockObj.IsOwned: Boolean;
begin
  Result := FOwner = CurrentThreadKey;
end;

procedure TRlockObj.Enter;
begin
  Acquire(True, -1);
end;

procedure TRlockObj.Leave;
begin
  Release;
end;

function TRlockObj.ReleaseAllSave: Integer;
begin
  Result := FCount;
  if FCount > 0 then
  begin
    FOwner := 0;
    FCount := 0;
    FCS.Release;
  end;
end;

procedure TRlockObj.AcquireRestore(Count: Integer);
begin
  if Count > 0 then
  begin
    FCS.Acquire;
    FOwner := CurrentThreadKey;
    FCount := Count;
  end;
end;

{ ---- Event ---- }

constructor TThreadEvent.Create;
begin
  inherited Create;
  FEvent := NewNamedEvent;
end;

destructor TThreadEvent.Destroy;
begin
  FEvent.Free;
  inherited Destroy;
end;

function TThreadEvent.IsSet: Boolean;
begin
  Result := FEvent.WaitFor(0) = wrSignaled;
end;

procedure TThreadEvent.SetEvent;
begin
  FEvent.SetEvent;
end;

procedure TThreadEvent.Clear;
begin
  FEvent.ResetEvent;
end;

function TThreadEvent.Wait(TimeoutMs: Integer = -1): Boolean;
begin
  if TimeoutMs < 0 then
    Result := FEvent.WaitFor(INFINITE) = wrSignaled
  else
    Result := FEvent.WaitFor(Cardinal(TimeoutMs)) = wrSignaled;
end;

{ ---- Condition ---- }

constructor TConditionObj.Create;
begin
  inherited Create;
  FLock := TRlockObj.Create;
  FOwnLock := True;
  FUsePlain := False;
  FPlainLock := nil;
  FCS := TCriticalSection.Create;
  FWaiters := nil;
end;

constructor TConditionObj.CreateWithRLock(L: TRlockObj);
begin
  inherited Create;
  FLock := L;
  FOwnLock := False;
  FUsePlain := False;
  FPlainLock := nil;
  FCS := TCriticalSection.Create;
  FWaiters := nil;
end;

constructor TConditionObj.CreateWithLock(L: TLockObj);
begin
  inherited Create;
  FLock := nil;
  FOwnLock := False;
  FUsePlain := True;
  FPlainLock := L;
  FCS := TCriticalSection.Create;
  FWaiters := nil;
end;

destructor TConditionObj.Destroy;
begin
  if FOwnLock and (FLock <> nil) then
    FLock.Free;
  FCS.Free;
  inherited Destroy;
end;

function TConditionObj.Acquire(Blocking: Boolean = True;
  TimeoutMs: Integer = -1): Boolean;
begin
  if FUsePlain then
    Result := FPlainLock.Acquire(Blocking, TimeoutMs)
  else
    Result := FLock.Acquire(Blocking, TimeoutMs);
end;

procedure TConditionObj.Release;
begin
  if FUsePlain then
    FPlainLock.Release
  else
    FLock.Release;
end;

function TConditionObj.ReleaseAll: Integer;
begin
  if FUsePlain then
  begin
    FPlainLock.Release;
    Result := 1;
  end
  else
    Result := FLock.ReleaseAllSave;
end;

procedure TConditionObj.AcquireRestore(Count: Integer);
begin
  if FUsePlain then
  begin
    if Count > 0 then
      FPlainLock.Acquire(True, -1);
  end
  else
    FLock.AcquireRestore(Count);
end;

function TConditionObj.Wait(TimeoutMs: Integer = -1): Boolean;
var
  Ev: TEvent;
  Saved: Integer;
  WR: TWaitResult;
  I: Integer;
begin
  Ev := NewNamedEvent;
  FCS.Acquire;
  try
    SetLength(FWaiters, System.Length(FWaiters) + 1);
    FWaiters[High(FWaiters)] := Ev;
  finally
    FCS.Release;
  end;
  Saved := ReleaseAll;
  if TimeoutMs < 0 then
    WR := Ev.WaitFor(INFINITE)
  else
    WR := Ev.WaitFor(Cardinal(TimeoutMs));
  FCS.Acquire;
  try
    for I := 0 to High(FWaiters) do
      if FWaiters[I] = Ev then
      begin
        if I < High(FWaiters) then
          Move(FWaiters[I + 1], FWaiters[I],
            (System.Length(FWaiters) - I - 1) *
            SizeOf(TEvent));
        SetLength(FWaiters, System.Length(FWaiters) - 1);
        Break;
      end;
  finally
    FCS.Release;
  end;
  AcquireRestore(Saved);
  Ev.Free;
  Result := WR <> wrTimeout;
end;

procedure TConditionObj.Notify(Num: Integer = 1);
var
  Taken: array of TEvent;
  I, N: Integer;
begin
  FCS.Acquire;
  try
    N := Num;
    if N > System.Length(FWaiters) then
      N := System.Length(FWaiters);
    SetLength(Taken, N);
    for I := 0 to N - 1 do
      Taken[I] := FWaiters[I];
    if N > 0 then
    begin
      if System.Length(FWaiters) - N > 0 then
        Move(FWaiters[N], FWaiters[0],
          (System.Length(FWaiters) - N) * SizeOf(TEvent));
      SetLength(FWaiters, System.Length(FWaiters) - N);
    end;
  finally
    FCS.Release;
  end;
  for I := 0 to High(Taken) do
    Taken[I].SetEvent;
end;

procedure TConditionObj.NotifyAll;
begin
  Notify(System.Length(FWaiters) + 1);
end;

{ ---- Semaphore ---- }

constructor TSemaphoreObj.Create(InitialValue: Integer = 1;
  Bounded: Boolean = False);
begin
  inherited Create;
  if InitialValue < 0 then
    raise EThreadingValueError.Create(
      'semaphore initial value must be >= 0');
  FCS := TCriticalSection.Create;
  FEvent := NewNamedEvent;
  FCount := InitialValue;
  FInitial := InitialValue;
  FBounded := Bounded;
end;

destructor TSemaphoreObj.Destroy;
begin
  FCS.Free;
  FEvent.Free;
  inherited Destroy;
end;

function TSemaphoreObj.Acquire(Blocking: Boolean = True;
  TimeoutMs: Integer = -1): Boolean;
var
  Deadline: UInt64;
  Remaining: Integer;
  WR: TWaitResult;
begin
  if not Blocking then
  begin
    FCS.Acquire;
    try
      if FCount > 0 then
      begin
        Dec(FCount);
        Exit(True);
      end;
      Exit(False);
    finally
      FCS.Release;
    end;
  end;
  if TimeoutMs >= 0 then
    Deadline := GetTickCount64 + Cardinal(TimeoutMs);
  while True do
  begin
    FCS.Acquire;
    if FCount > 0 then
    begin
      Dec(FCount);
      FCS.Release;
      Exit(True);
    end;
    FEvent.ResetEvent;
    FCS.Release;
    if TimeoutMs < 0 then
      WR := FEvent.WaitFor(INFINITE)
    else
    begin
      Remaining := Integer(Int64(Deadline) -
        Int64(GetTickCount64));
      if Remaining <= 0 then
        Exit(False);
      WR := FEvent.WaitFor(Cardinal(Remaining));
      if WR = wrTimeout then
      begin
        FCS.Acquire;
        try
          if FCount > 0 then
          begin
            Dec(FCount);
            Exit(True);
          end;
        finally
          FCS.Release;
        end;
        Exit(False);
      end;
    end;
  end;
end;

procedure TSemaphoreObj.Release;
begin
  FCS.Acquire;
  try
    Inc(FCount);
    if FBounded and (FCount > FInitial) then
    begin
      Dec(FCount);
      raise EThreadingValueError.Create(
        'Semaphore released too many times');
    end;
    if FCount > 0 then
      FEvent.SetEvent;
  finally
    FCS.Release;
  end;
end;

{ ---- Barrier ---- }

constructor TBarrier.Create(Parties: Integer;
  Action: TThreadTarget = nil;
  TimeoutMs: Integer = -1);
begin
  inherited Create;
  if Parties < 1 then
    raise EThreadingValueError.Create(
      'parties must be >= 1');
  FParties := Parties;
  FCount := 0;
  FGeneration := 0;
  FState := 0;
  FAction := Action;
  FTimeoutMs := TimeoutMs;
  FCond := TConditionObj.Create;
end;

destructor TBarrier.Destroy;
begin
  FCond.Free;
  inherited Destroy;
end;

function TBarrier.Broken: Boolean;
begin
  Result := FState = -2;
end;

function TBarrier.NWaiting: Integer;
begin
  FCond.Acquire(True, -1);
  try
    if FState = 0 then
      Result := FCount
    else
      Result := 0;
  finally
    FCond.Release;
  end;
end;

procedure TBarrier.BreakInternal;
begin
  FState := -2;
  FCond.NotifyAll;
end;

procedure TBarrier.ExitInternal;
begin
  if FCount = 0 then
  begin
    if (FState = -1) or (FState = 1) then
    begin
      FState := 0;
      FCond.NotifyAll;
    end;
  end;
end;

function TBarrier.Wait(TimeoutMs: Integer = -1): Integer;
var
  Index: Integer;
  EffTimeout: Integer;
  Gen: Integer;
  WR: Boolean;
begin
  if TimeoutMs < 0 then
    EffTimeout := FTimeoutMs
  else
    EffTimeout := TimeoutMs;
  FCond.Acquire(True, -1);
  try
    { _enter: block while draining/resetting }
    while (FState = -1) or (FState = 1) do
      FCond.Wait(-1);
    if FState < 0 then
      raise EBROKENBarrierError.Create('');
    Index := FCount;
    Inc(FCount);
    try
      if Index + 1 = FParties then
      begin
        { _release }
        try
          if FAction <> nil then
            FAction;
          FState := 1;
          FCond.NotifyAll;
        except
          BreakInternal;
          raise;
        end;
      end
      else
      begin
        { _wait }
        Gen := FGeneration;
        while (FState = 0) and (FGeneration = Gen) do
        begin
          WR := FCond.Wait(EffTimeout);
          if (not WR) and (FState = 0) and
            (FGeneration = Gen) then
          begin
            BreakInternal;
            raise EBROKENBarrierError.Create('');
          end;
        end;
        if FState < 0 then
          raise EBROKENBarrierError.Create('');
      end;
      Result := Index;
    finally
      Dec(FCount);
      ExitInternal;
    end;
  finally
    FCond.Release;
  end;
end;

procedure TBarrier.Reset;
begin
  FCond.Acquire(True, -1);
  try
    if FCount > 0 then
    begin
      if FState = 0 then
        FState := -1
      else if FState = -2 then
        FState := -1;
      FCond.NotifyAll;
    end
    else
    begin
      FState := 0;
      FCond.NotifyAll;
    end;
    { wait until count drains to 0 (state back to 0) }
    while FState = -1 do
      FCond.Wait(-1);
  finally
    FCond.Release;
  end;
end;

procedure TBarrier.Abort;
begin
  FCond.Acquire(True, -1);
  try
    BreakInternal;
  finally
    FCond.Release;
  end;
end;

{ ---- ThreadLocal ---- }

constructor TThreadLocalObj.Create;
begin
  inherited Create;
  FCS := TCriticalSection.Create;
  FKeys := nil;
  FValues := nil;
  FOwners := nil;
end;

destructor TThreadLocalObj.Destroy;
begin
  FCS.Free;
  inherited Destroy;
end;

function TThreadLocalObj.FindSlot(Owner: Int64;
  const Name: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FKeys) do
    if (FOwners[I] = Owner) and (FKeys[I] = Name) then
      Exit(I);
end;

procedure TThreadLocalObj.SetValue(const Name: string;
  const V: TFutValue);
var
  Owner: Int64;
  Idx: Integer;
begin
  Owner := ThreadingGetIdent;
  FCS.Acquire;
  try
    Idx := FindSlot(Owner, Name);
    if Idx >= 0 then
    begin
      FValues[Idx] := V;
      Exit;
    end;
    SetLength(FKeys, System.Length(FKeys) + 1);
    SetLength(FValues, System.Length(FValues) + 1);
    SetLength(FOwners, System.Length(FOwners) + 1);
    FKeys[High(FKeys)] := Name;
    FValues[High(FValues)] := V;
    FOwners[High(FOwners)] := Owner;
  finally
    FCS.Release;
  end;
end;

function TThreadLocalObj.GetValue(const Name: string;
  out V: TFutValue): Boolean;
var
  Idx: Integer;
begin
  FCS.Acquire;
  try
    Idx := FindSlot(ThreadingGetIdent, Name);
    Result := Idx >= 0;
    if Result then
      V := FValues[Idx]
    else
      V := FutNull;
  finally
    FCS.Release;
  end;
end;

function TThreadLocalObj.HasValue(const Name: string): Boolean;
var
  V: TFutValue;
begin
  Result := GetValue(Name, V);
end;

procedure TThreadLocalObj.DelValue(const Name: string);
var
  Idx, I: Integer;
  Owner: Int64;
begin
  Owner := ThreadingGetIdent;
  FCS.Acquire;
  try
    Idx := FindSlot(Owner, Name);
    if Idx < 0 then
      raise EThreadingError.Create(Format(
        '''local'' object has no attribute %s',
        [PythonReprStr(Name)]));
    for I := Idx to System.Length(FKeys) - 2 do
    begin
      FKeys[I] := FKeys[I + 1];
      FValues[I] := FValues[I + 1];
      FOwners[I] := FOwners[I + 1];
    end;
    SetLength(FKeys, System.Length(FKeys) - 1);
    SetLength(FValues, System.Length(FValues) - 1);
    SetLength(FOwners, System.Length(FOwners) - 1);
  finally
    FCS.Release;
  end;
end;

initialization
  GMainFPThread := Classes.TThread.CurrentThread;
  GRegCS := TCriticalSection.Create;

end.
