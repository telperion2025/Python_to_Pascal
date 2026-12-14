unit Asyncio;

{ Asyncio - Pascal port of CPython 3.12 Lib/asyncio
  (base_events.py scheduling core + futures.py Future)
  scoped subset over injected clock/poll seams.

  Deviations:
  - No coroutines/tasks/async-await: there is no
    Pascal coroutine machinery in the core. Callbacks
    are objfpc method pointers taking TStringArray
    args; Future result payloads are strings.
  - No IO registration (selector backend): the loop
    polls through an injected TPollMethod (the role of
    _selector.select); _process_events is a no-op and
    call_soon_threadsafe has no wakeup backend (the
    poller is responsible for waking). The default
    poller does nothing.
  - Time comes from an injected TAsyncTimeMethod or,
    by default, GetTickCount64 milliseconds (CPython
    uses time.monotonic).
  - contextvars context arguments are not ported.
  - Future.Result transfers ownership of the stored
    exception to the raiser (CPython allows repeated
    retrieval of the same exception instance).
  - The default exception handler stores the last
    callback exception on the loop instead of logging
    through the logging module; message text for
    callback exceptions is simplified.
  - equal-when timer ordering uses a FIFO counter
    tiebreak (CPython leaves it undefined).
  - call_later/call_at delay=None TypeErrors are not
    expressible with typed Double parameters.
  - run_in_executor, transports/protocols, streams,
    subprocess and Task APIs are not ported. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EAsyncInvalidStateError = class(Exception);
  EAsyncCancelledError = class(Exception);
  EAsyncRuntimeError = class(Exception);
  EAsyncTypeError = class(Exception);

const
  AsyncMaximumSelectTimeout = 86400.0;
  AsyncMinScheduledTimerHandles = 100;
  AsyncMinCancelledTimerHandlesFraction = 0.5;

type
  TAsyncLoop = class;
  TFuture = class;

  TAsyncCallbackMethod = procedure(
    const Args: TStringArray) of object;
  TDoneCallbackMethod = procedure(Fut: TFuture) of object;
  TAsyncTimeMethod = function: Double of object;
  TAsyncPollMethod = procedure(Timeout: Double;
    HasTimeout: Boolean) of object;
  TAsyncExceptionHandlerMethod = procedure(
    const Message: string; E: Exception) of object;

  TAsyncHandle = class
  private
    FLoop: TAsyncLoop;
    FCallback: TAsyncCallbackMethod;
    FArgs: TStringArray;
    FDoneCallback: TDoneCallbackMethod;
    FFutureRef: TFuture;
    FIsDoneCallback: Boolean;
    FCancelled: Boolean;
  public
    constructor CreateNormal(ALoop: TAsyncLoop;
      Callback: TAsyncCallbackMethod;
      const Args: TStringArray);
    constructor CreateDone(ALoop: TAsyncLoop;
      Callback: TDoneCallbackMethod; Fut: TFuture);
    procedure Cancel; virtual;
    function Cancelled: Boolean;
    procedure RunHandle;
  end;

  TAsyncTimerHandle = class(TAsyncHandle)
  private
    FWhen: Double;
    FCounter: Int64;
    FScheduled: Boolean;
  public
    constructor CreateTimer(ALoop: TAsyncLoop;
      When: Double; Counter: Int64;
      Callback: TAsyncCallbackMethod;
      const Args: TStringArray);
    procedure Cancel; override;
    property When: Double read FWhen;
    property Counter: Int64 read FCounter;
    property Scheduled: Boolean
      read FScheduled write FScheduled;
  end;

  TFuture = class
  private
    FLoop: TAsyncLoop;
    FState: Integer;  { 0 pending, 1 cancelled, 2 finished }
    FResult: string;
    FException: Exception;
    FHelper: TObject;
    FCallbacks: array of TDoneCallbackMethod;
    procedure ScheduleCallbacks;
  public
    constructor Create(ALoop: TAsyncLoop);
    destructor Destroy; override;
    property Loop: TAsyncLoop read FLoop;
    function Done: Boolean;
    function Cancelled: Boolean;
    function GetResult: string;
    function ExceptionValue: Exception;
    procedure SetResult(const S: string);
    procedure SetException(E: Exception);
    function Cancel: Boolean;
    procedure AddDoneCallback(Callback: TDoneCallbackMethod);
    function RemoveDoneCallback(
      Callback: TDoneCallbackMethod): Integer;
    function CallbackCount: Integer;
  end;

  TAsyncLoop = class
  private
    FReady: array of TAsyncHandle;
    FReadyHead: Integer;
    FScheduled: array of TAsyncTimerHandle;
    FCounter: Int64;
    FStopping: Boolean;
    FRunningFlag: Boolean;
    FClosed: Boolean;
    FDebug: Boolean;
    FThreadId: TThreadID;
    FTimerCancelledCount: Int64;
    FClockResolution: Double;
    FTimeFunc: TAsyncTimeMethod;
    FPoll: TAsyncPollMethod;
    FExceptionHandler: TAsyncExceptionHandlerMethod;
    FLastExceptionInfo: string;
    FLastExceptionMessage: string;
    FExceptionCount: Int64;
    class var FGlobalRunningLoop: TAsyncLoop;
    function ReadyCount: Integer;
    procedure ReadyAppend(H: TAsyncHandle);
    function ReadyPopLeft: TAsyncHandle;
    procedure HeapPush(H: TAsyncTimerHandle);
    function HeapPop: TAsyncTimerHandle;
    function HeapPeek: TAsyncTimerHandle;
    function HeapLess(A, B: TAsyncTimerHandle): Boolean;
    procedure HeapSwap(I, J: Integer);
    procedure HeapifyFrom(Arr: array of TAsyncTimerHandle);
    procedure CheckClosed;
    procedure CheckRunning;
    procedure CheckThread;
    procedure RunUntilCompleteCb(Fut: TFuture);
    procedure CallExceptionHandler(const Message: string;
      E: Exception);
    function CallSoonDoneInternal(Callback: TDoneCallbackMethod;
      Fut: TFuture): TAsyncHandle;
  public
    constructor Create;
    destructor Destroy; override;
    property Debug: Boolean read FDebug write FDebug;
    property ClockResolution: Double
      read FClockResolution write FClockResolution;
    property TimeFunc: TAsyncTimeMethod
      read FTimeFunc write FTimeFunc;
    property PollFunc: TAsyncPollMethod
      read FPoll write FPoll;
    property ExceptionHandler: TAsyncExceptionHandlerMethod
      read FExceptionHandler write FExceptionHandler;
    property LastExceptionInfo: string
      read FLastExceptionInfo;
    property LastExceptionMessage: string
      read FLastExceptionMessage;
    property ExceptionCount: Int64 read FExceptionCount;
    property TimerCancelledCount: Int64
      read FTimerCancelledCount;
    function GetScheduledCount: Integer;
    property ScheduledCount: Integer
      read GetScheduledCount;
    function Time: Double;
    function IsRunning: Boolean;
    function IsClosed: Boolean;
    function CallSoon(Callback: TAsyncCallbackMethod;
      const Args: TStringArray): TAsyncHandle;
    function CallSoonThreadsafe(
      Callback: TAsyncCallbackMethod;
      const Args: TStringArray): TAsyncHandle;
    function CallLater(Delay: Double;
      Callback: TAsyncCallbackMethod;
      const Args: TStringArray): TAsyncTimerHandle;
    function CallAt(When: Double;
      Callback: TAsyncCallbackMethod;
      const Args: TStringArray): TAsyncTimerHandle;
    function CreateFuture: TFuture;
    function Sleep(Delay: Double): TFuture;
    procedure RunOnce;
    procedure RunForever;
    function RunUntilComplete(Fut: TFuture): string;
    procedure Stop;
    procedure Close;
    procedure NoteTimerCancelled;
  end;

implementation

{ ---- handles ---- }

constructor TAsyncHandle.CreateNormal(ALoop: TAsyncLoop;
  Callback: TAsyncCallbackMethod;
  const Args: TStringArray);
begin
  inherited Create;
  FLoop := ALoop;
  FCallback := Callback;
  FArgs := Args;
  FDoneCallback := nil;
  FFutureRef := nil;
  FIsDoneCallback := False;
  FCancelled := False;
end;

constructor TAsyncHandle.CreateDone(ALoop: TAsyncLoop;
  Callback: TDoneCallbackMethod; Fut: TFuture);
begin
  inherited Create;
  FLoop := ALoop;
  FCallback := nil;
  FArgs := nil;
  FDoneCallback := Callback;
  FFutureRef := Fut;
  FIsDoneCallback := True;
  FCancelled := False;
end;

procedure TAsyncHandle.Cancel;
begin
  FCancelled := True;
end;

function TAsyncHandle.Cancelled: Boolean;
begin
  Result := FCancelled;
end;

procedure TAsyncHandle.RunHandle;
begin
  if FIsDoneCallback then
    FDoneCallback(FFutureRef)
  else
    FCallback(FArgs);
end;

constructor TAsyncTimerHandle.CreateTimer(ALoop: TAsyncLoop;
  When: Double; Counter: Int64;
  Callback: TAsyncCallbackMethod;
  const Args: TStringArray);
begin
  inherited CreateNormal(ALoop, Callback, Args);
  FWhen := When;
  FCounter := Counter;
  FScheduled := False;
end;

procedure TAsyncTimerHandle.Cancel;
begin
  if not Cancelled then
  begin
    inherited Cancel;
    if FScheduled then
      FLoop.NoteTimerCancelled;
  end;
end;

{ ---- future ---- }

constructor TFuture.Create(ALoop: TAsyncLoop);
begin
  inherited Create;
  FLoop := ALoop;
  FState := 0;
  FResult := '';
  FException := nil;
  FHelper := nil;
  FCallbacks := nil;
end;

destructor TFuture.Destroy;
begin
  FException.Free;
  FHelper.Free;
  inherited Destroy;
end;

function TFuture.Done: Boolean;
begin
  Result := FState <> 0;
end;

function TFuture.Cancelled: Boolean;
begin
  Result := FState = 1;
end;

function TFuture.GetResult: string;
var
  E: Exception;
begin
  if FState = 1 then
    raise EAsyncCancelledError.Create('');
  if FState <> 2 then
    raise EAsyncInvalidStateError.Create(
      'Result is not set.');
  if FException <> nil then
  begin
    E := FException;
    FException := nil;
    raise E;
  end;
  Result := FResult;
end;

function TFuture.ExceptionValue: Exception;
begin
  if FState = 1 then
    raise EAsyncCancelledError.Create('');
  if FState <> 2 then
    raise EAsyncInvalidStateError.Create(
      'Exception is not set.');
  Result := FException;
end;

procedure TFuture.ScheduleCallbacks;
var
  Cbs: array of TDoneCallbackMethod;
  I: Integer;
begin
  Cbs := FCallbacks;
  FCallbacks := nil;
  for I := 0 to High(Cbs) do
    FLoop.CallSoonDoneInternal(Cbs[I], Self);
end;

procedure TFuture.SetResult(const S: string);
begin
  if FState <> 0 then
    raise EAsyncInvalidStateError.Create('invalid state');
  FResult := S;
  FState := 2;
  ScheduleCallbacks;
end;

procedure TFuture.SetException(E: Exception);
begin
  if FState <> 0 then
    raise EAsyncInvalidStateError.Create('invalid state');
  FException := E;
  FState := 2;
  ScheduleCallbacks;
end;

function TFuture.Cancel: Boolean;
begin
  Result := False;
  if FState <> 0 then
    Exit;
  FState := 1;
  ScheduleCallbacks;
  Result := True;
end;

procedure TFuture.AddDoneCallback(
  Callback: TDoneCallbackMethod);
var
  N: Integer;
begin
  if Done then
  begin
    FLoop.CallSoonDoneInternal(Callback, Self);
    Exit;
  end;
  N := System.Length(FCallbacks);
  SetLength(FCallbacks, N + 1);
  FCallbacks[N] := Callback;
end;

function SameMethod(A, B: TMethod): Boolean;
begin
  Result := (A.Code = B.Code) and (A.Data = B.Data);
end;

function TFuture.RemoveDoneCallback(
  Callback: TDoneCallbackMethod): Integer;
var
  I, W: Integer;
  CbMethod: TMethod;
begin
  CbMethod := TMethod(Callback);
  Result := 0;
  W := 0;
  for I := 0 to High(FCallbacks) do
  begin
    if SameMethod(TMethod(FCallbacks[I]), CbMethod) then
      Inc(Result)
    else
    begin
      FCallbacks[W] := FCallbacks[I];
      Inc(W);
    end;
  end;
  SetLength(FCallbacks, W);
end;

function TFuture.CallbackCount: Integer;
begin
  Result := System.Length(FCallbacks);
end;

{ ---- loop ---- }

constructor TAsyncLoop.Create;
begin
  inherited Create;
  FReady := nil;
  FReadyHead := 0;
  FScheduled := nil;
  FCounter := 0;
  FStopping := False;
  FRunningFlag := False;
  FClosed := False;
  FDebug := False;
  FThreadId := nil;
  FTimerCancelledCount := 0;
  FClockResolution := 0.000001;
  FTimeFunc := nil;
  FPoll := nil;
  FExceptionHandler := nil;
  FLastExceptionInfo := '';
  FLastExceptionMessage := '';
  FExceptionCount := 0;
end;

destructor TAsyncLoop.Destroy;
var
  I: Integer;
begin
  for I := FReadyHead to High(FReady) do
    FReady[I].Free;
  for I := 0 to High(FScheduled) do
    FScheduled[I].Free;
  inherited Destroy;
end;

function TAsyncLoop.GetScheduledCount: Integer;
begin
  Result := System.Length(FScheduled);
end;

function TAsyncLoop.Time: Double;
begin
  if TMethod(FTimeFunc).Code <> nil then
    Result := FTimeFunc()
  else
    Result := GetTickCount64 / 1000.0;
end;

function TAsyncLoop.IsRunning: Boolean;
begin
  Result := FRunningFlag;
end;

function TAsyncLoop.IsClosed: Boolean;
begin
  Result := FClosed;
end;

procedure TAsyncLoop.CheckClosed;
begin
  if FClosed then
    raise EAsyncRuntimeError.Create(
      'Event loop is closed');
end;

procedure TAsyncLoop.CheckRunning;
begin
  if FRunningFlag then
    raise EAsyncRuntimeError.Create(
      'This event loop is already running');
  if FGlobalRunningLoop <> nil then
    raise EAsyncRuntimeError.Create(
      'Cannot run the event loop while another loop is running');
end;

procedure TAsyncLoop.CheckThread;
begin
  if FThreadId = nil then
    Exit;
  if GetCurrentThreadID <> FThreadId then
    raise EAsyncRuntimeError.Create(
      'Non-thread-safe operation invoked on an event loop other ' +
      'than the current one');
end;

procedure TAsyncLoop.NoteTimerCancelled;
begin
  Inc(FTimerCancelledCount);
end;

function TAsyncLoop.ReadyCount: Integer;
begin
  Result := System.Length(FReady) - FReadyHead;
end;

procedure TAsyncLoop.ReadyAppend(H: TAsyncHandle);
var
  N: Integer;
begin
  N := System.Length(FReady);
  SetLength(FReady, N + 1);
  FReady[N] := H;
end;

function TAsyncLoop.ReadyPopLeft: TAsyncHandle;
begin
  Result := FReady[FReadyHead];
  FReady[FReadyHead] := nil;
  Inc(FReadyHead);
  if FReadyHead >= System.Length(FReady) then
  begin
    SetLength(FReady, 0);
    FReadyHead := 0;
  end;
end;

function TAsyncLoop.HeapLess(A, B: TAsyncTimerHandle): Boolean;
begin
  if A.When < B.When then
    Exit(True);
  if A.When > B.When then
    Exit(False);
  Result := A.Counter < B.Counter;
end;

procedure TAsyncLoop.HeapSwap(I, J: Integer);
var
  T: TAsyncTimerHandle;
begin
  T := FScheduled[I];
  FScheduled[I] := FScheduled[J];
  FScheduled[J] := T;
end;

procedure TAsyncLoop.HeapPush(H: TAsyncTimerHandle);
var
  I, P: Integer;
begin
  I := System.Length(FScheduled);
  SetLength(FScheduled, I + 1);
  FScheduled[I] := H;
  while I > 0 do
  begin
    P := (I - 1) div 2;
    if not HeapLess(FScheduled[I], FScheduled[P]) then
      Break;
    HeapSwap(I, P);
    I := P;
  end;
end;

function TAsyncLoop.HeapPop: TAsyncTimerHandle;
var
  I, L, R, Smallest: Integer;
begin
  Result := FScheduled[0];
  I := System.Length(FScheduled) - 1;
  FScheduled[0] := FScheduled[I];
  SetLength(FScheduled, I);
  I := 0;
  while True do
  begin
    L := 2 * I + 1;
    R := L + 1;
    Smallest := I;
    if (L < System.Length(FScheduled)) and
      HeapLess(FScheduled[L], FScheduled[Smallest]) then
      Smallest := L;
    if (R < System.Length(FScheduled)) and
      HeapLess(FScheduled[R], FScheduled[Smallest]) then
      Smallest := R;
    if Smallest = I then
      Break;
    HeapSwap(I, Smallest);
    I := Smallest;
  end;
end;

function TAsyncLoop.HeapPeek: TAsyncTimerHandle;
begin
  if System.Length(FScheduled) = 0 then
    Result := nil
  else
    Result := FScheduled[0];
end;

procedure TAsyncLoop.HeapifyFrom(
  Arr: array of TAsyncTimerHandle);
var
  I, J, L, R, Smallest, CI: Integer;
  Done: Boolean;
begin
  SetLength(FScheduled, System.Length(Arr));
  for CI := 0 to High(Arr) do
    FScheduled[CI] := Arr[CI];
  for I := (System.Length(FScheduled) div 2) - 1 downto 0 do
  begin
    Done := False;
    J := I;
    while not Done do
    begin
      L := 2 * J + 1;
      R := L + 1;
      Smallest := J;
      if (L < System.Length(FScheduled)) and
        HeapLess(FScheduled[L], FScheduled[Smallest]) then
        Smallest := L;
      if (R < System.Length(FScheduled)) and
        HeapLess(FScheduled[R], FScheduled[Smallest]) then
        Smallest := R;
      if Smallest = J then
        Done := True
      else
      begin
        HeapSwap(J, Smallest);
        J := Smallest;
      end;
    end;
  end;
end;

procedure TAsyncLoop.CallExceptionHandler(
  const Message: string; E: Exception);
begin
  if TMethod(FExceptionHandler).Code <> nil then
  begin
    FExceptionHandler(Message, E);
    Exit;
  end;
  { E is borrowed (freed by the caller after this call);
    record only its class name and message text. }
  FLastExceptionInfo := E.ClassName + ': ' + E.Message;
  FLastExceptionMessage := Message;
  Inc(FExceptionCount);
end;

function TAsyncLoop.CallSoon(Callback: TAsyncCallbackMethod;
  const Args: TStringArray): TAsyncHandle;
begin
  CheckClosed;
  if FDebug then
    CheckThread;
  Inc(FCounter);
  Result := TAsyncHandle.CreateNormal(Self, Callback, Args);
  ReadyAppend(Result);
end;

function TAsyncLoop.CallSoonThreadsafe(
  Callback: TAsyncCallbackMethod;
  const Args: TStringArray): TAsyncHandle;
begin
  CheckClosed;
  Inc(FCounter);
  Result := TAsyncHandle.CreateNormal(Self, Callback, Args);
  ReadyAppend(Result);
  { _write_to_self wakeup: no backend in this subset. }
end;

function TAsyncLoop.CallSoonDoneInternal(
  Callback: TDoneCallbackMethod; Fut: TFuture): TAsyncHandle;
begin
  Inc(FCounter);
  Result := TAsyncHandle.CreateDone(Self, Callback, Fut);
  ReadyAppend(Result);
end;

function TAsyncLoop.CallAt(When: Double;
  Callback: TAsyncCallbackMethod;
  const Args: TStringArray): TAsyncTimerHandle;
begin
  CheckClosed;
  if FDebug then
    CheckThread;
  Inc(FCounter);
  Result := TAsyncTimerHandle.CreateTimer(
    Self, When, FCounter, Callback, Args);
  HeapPush(Result);
  Result.Scheduled := True;
end;

function TAsyncLoop.CallLater(Delay: Double;
  Callback: TAsyncCallbackMethod;
  const Args: TStringArray): TAsyncTimerHandle;
begin
  Result := CallAt(Time + Delay, Callback, Args);
end;

type
  TSleepHelper = class
  public
    Fut: TFuture;
    procedure Complete(const Args: TStringArray);
  end;

procedure TSleepHelper.Complete(const Args: TStringArray);
begin
  Fut.SetResult('');
end;

function TAsyncLoop.Sleep(Delay: Double): TFuture;
var
  Helper: TSleepHelper;
begin
  Result := CreateFuture;
  Helper := TSleepHelper.Create;
  Helper.Fut := Result;
  Result.FHelper := Helper;
  CallLater(Delay, @Helper.Complete, nil);
end;

function TAsyncLoop.CreateFuture: TFuture;
begin
  Result := TFuture.Create(Self);
end;

procedure TAsyncLoop.RunOnce;
var
  SchedCount, I, NTodo: Integer;
  Timeout: Double;
  HasTimeout: Boolean;
  EndTime: Double;
  H: TAsyncTimerHandle;
  RH: TAsyncHandle;
  Kept: array of TAsyncTimerHandle;
  NK: Integer;
begin
  SchedCount := System.Length(FScheduled);
  if (SchedCount > AsyncMinScheduledTimerHandles) and
    (FTimerCancelledCount / SchedCount >
      AsyncMinCancelledTimerHandlesFraction) then
  begin
    Kept := nil;
    NK := 0;
    SetLength(Kept, SchedCount);
    for I := 0 to High(FScheduled) do
      if FScheduled[I].Cancelled then
      begin
        FScheduled[I].Scheduled := False;
        FScheduled[I].Free;
      end
      else
      begin
        Kept[NK] := FScheduled[I];
        Inc(NK);
      end;
    SetLength(Kept, NK);
    FScheduled := nil;
    HeapifyFrom(Kept);
    FTimerCancelledCount := 0;
  end
  else
  begin
    while (System.Length(FScheduled) > 0) and
      HeapPeek.Cancelled do
    begin
      Dec(FTimerCancelledCount);
      H := HeapPop;
      H.Scheduled := False;
      H.Free;
    end;
  end;
  HasTimeout := False;
  Timeout := 0;
  if (ReadyCount > 0) or FStopping then
  begin
    Timeout := 0;
    HasTimeout := True;
  end
  else if System.Length(FScheduled) > 0 then
  begin
    Timeout := HeapPeek.When - Time;
    if Timeout < 0 then
      Timeout := 0;
    if Timeout > AsyncMaximumSelectTimeout then
      Timeout := AsyncMaximumSelectTimeout;
    HasTimeout := True;
  end;
  if TMethod(FPoll).Code <> nil then
    FPoll(Timeout, HasTimeout);
  EndTime := Time + FClockResolution;
  while System.Length(FScheduled) > 0 do
  begin
    H := HeapPeek;
    if H.When >= EndTime then
      Break;
    H := HeapPop;
    H.Scheduled := False;
    ReadyAppend(H);
  end;
  NTodo := ReadyCount;
  for I := 1 to NTodo do
  begin
    RH := ReadyPopLeft;
    if RH.Cancelled then
    begin
      RH.Free;
      Continue;
    end;
    try
      RH.RunHandle;
    except
      on E: Exception do
        CallExceptionHandler(
          'Exception in callback <handle>', E);
    end;
    RH.Free;
  end;
end;

procedure TAsyncLoop.RunForever;
begin
  CheckClosed;
  CheckRunning;
  FThreadId := GetCurrentThreadID;
  FRunningFlag := True;
  FGlobalRunningLoop := Self;
  try
    while True do
    begin
      RunOnce;
      if FStopping then
        Break;
    end;
  finally
    FStopping := False;
    FRunningFlag := False;
    FThreadId := nil;
    FGlobalRunningLoop := nil;
  end;
end;

procedure TAsyncLoop.RunUntilCompleteCb(Fut: TFuture);
begin
  { CPython skips stop() only for SystemExit/KeyboardInterrupt
    futures, which this subset cannot produce. }
  Stop;
end;

function TAsyncLoop.RunUntilComplete(Fut: TFuture): string;
begin
  CheckClosed;
  CheckRunning;
  Fut.AddDoneCallback(@Self.RunUntilCompleteCb);
  try
    RunForever;
  except
    Fut.RemoveDoneCallback(@Self.RunUntilCompleteCb);
    raise;
  end;
  Fut.RemoveDoneCallback(@Self.RunUntilCompleteCb);
  if not Fut.Done then
    raise EAsyncRuntimeError.Create(
      'Event loop stopped before Future completed.');
  Result := Fut.GetResult;
end;

procedure TAsyncLoop.Stop;
begin
  FStopping := True;
end;

procedure TAsyncLoop.Close;
var
  I: Integer;
begin
  if FRunningFlag then
    raise EAsyncRuntimeError.Create(
      'Cannot close a running event loop');
  if FClosed then
    Exit;
  FClosed := True;
  for I := FReadyHead to High(FReady) do
    FReady[I].Free;
  FReady := nil;
  FReadyHead := 0;
  for I := 0 to High(FScheduled) do
    FScheduled[I].Free;
  FScheduled := nil;
  FTimerCancelledCount := 0;
end;

end.
