unit FuturesProcess;

{ FuturesProcess - Free Pascal translation of CPython 3.12.13
  Lib/concurrent/futures/process.py (PSF-2.0; see NOTICE.md and
  LICENSE-PSF.txt), over the units Futures and Multiprocessing.

  A TProcessPoolExecutor runs calls in other processes, and gives a TFuture
  of the unit Futures for each:

    function Square(const Args, Kwargs: TJsonValue): TJsonValue;

    Pool := TProcessPoolExecutor.Create(4);
    F := Pool.Submit(@Square, [Json.JsonInt(7)]);
    WriteLn(F.GetResult.IntValue);
    Pool.Free;

  Translated: _ThreadWakeup, _python_exit, _WorkItem, the items for the two
  queues, _SafeQueue, _get_chunks, _process_chunk, _process_worker,
  _ExecutorManagerThread, BrokenProcessPool (EBrokenProcessPool in the unit
  Futures) and ProcessPoolExecutor with initializer and
  max_tasks_per_child.

  Adaptations (see NOTICE.md):
  - A function is a plain one, not a method, because no object of this
    process exists in the other ones. Arguments and results are TJsonValue
    records, as in the unit Futures; tuples stay tuples, and integers can
    have any size.
  - Python sends a function by its name. With the start method "spawn", the
    only one on Windows, the functions are made known at the start of the
    program with FutRegister('Square', @Square), followed by
    MpFreezeSupport of the unit Multiprocessing. A function without a name
    is a PicklingError of its future. With "fork" no names are needed.
  - An exception from another process has its name and text. There is no
    __cause__ with the traceback of the other process.
  - None for max_workers and max_tasks_per_child is FUT_DEFAULT_WORKERS.
  - Freeing the executor waits until all its work is done, and the futures
    are freed with it, or, with AutoFree set, after their work.
  - _check_system_limits is left out: a system without semaphores gives an
    error when the queues are made.
  - Programs using this unit must list cthreads first in their uses clause
    on Unix. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, Json, Pickle, Threading, Futures, Multiprocessing;

const
  { how many more calls than processes wait in the queue of the processes;
    these cannot be cancelled }
  EXTRA_QUEUED_CALLS = 1;
  { WaitForMultipleObjects takes 63 objects, and two are needed for the
    results and the wake-ups }
  FUT_MAX_WINDOWS_WORKERS = 63 - 2;

type
  TFutProcFn = function(const Args, Kwargs: TJsonValue): TJsonValue;
  TFutProcInitializer = procedure(const InitArgs: TJsonValue);

  { map() with chunks: a future has the results of a whole chunk }
  TFutChunkIterator = class(TFutMapIterator)
  private
    FChunk: TJsonValue;
    FPos: Integer;
  public
    function Next(out V: TJsonValue): Boolean; override;
  end;

  TFutManagerThread = class;
  TFutProcItem = class;
  TFutCallQueue = class;
  TFutWakeup = class;

  TProcessPoolExecutor = class(TFutExecutor)
  private
    FContext: TMpContext;
    FMaxWorkers, FMaxTasks: Integer;
    FSafeToSpawn: Boolean;
    FInitializer: TFutProcInitializer;
    FInitArgs: TJsonValue;
    FManager: TFutManagerThread;
    { Shutdown was called, after which it does nothing more }
    FLeft: Boolean;
    FProcesses: TMpProcessArray;
    FShutdown, FCancelPending: Boolean;
    FBroken: string;              { '' = False }
    FShutdownLock: TThrLock;
    FIdleSemaphore: TThrSemaphore;
    { guards the lists below, which the GIL does in Python }
    FListLock: TThrLock;
    FPending: TList;              { TFutProcItem, in the order of Submit }
    FWorkIds: TList;              { those that no process has yet }
    FFutures: TList;
    FQueueCount: Int64;
    FWakeup: TFutWakeup;
    FCallQueue: TFutCallQueue;
    FResultQueue: TMpSimpleQueue;
    function SubmitCall(Fn: TFutProcFn; const Args, Kwargs: TJsonValue;
      Chunk: Boolean): TFuture;
    procedure StartManager;
    procedure AdjustProcessCount;
    procedure SpawnProcess;
    function PopItem(Id: Int64): TFutProcItem;
    procedure DropItem(Item: TFutProcItem);
    function NextWork(out Item: TFutProcItem): Boolean;
    procedure Finished(F: TFuture);
  public
    { max_workers <= 0 is an error. The context decides how processes are
      started; without one it is the default, or "spawn" with
      AMaxTasksPerChild }
    constructor Create(AMaxWorkers: Integer = FUT_DEFAULT_WORKERS;
      AContext: TMpContext = nil; AInitializer: TFutProcInitializer = nil;
      AMaxTasksPerChild: Integer = FUT_DEFAULT_WORKERS); overload;
    constructor Create(AMaxWorkers: Integer; AContext: TMpContext;
      AInitializer: TFutProcInitializer; const AInitArgs: TJsonValue;
      AMaxTasksPerChild: Integer = FUT_DEFAULT_WORKERS); overload;
    destructor Destroy; override;
    function Submit(Fn: TFutProcFn; const Args: array of TJsonValue):
      TFuture; overload;
    function Submit(Fn: TFutProcFn; const Args, Kwargs: TJsonValue):
      TFuture; overload;
    { map(fn, *iterables, timeout=None, chunksize=1) }
    function Map(Fn: TFutProcFn; const Iterables: array of TJsonValue;
      Timeout: Double = FUT_NONE; ChunkSize: Integer = 1): TFutMapIterator;
      overload;
    procedure Shutdown(Wait: Boolean = True;
      CancelFutures: Boolean = False); override;
    function ProcessCount: Integer;
    property MaxWorkers: Integer read FMaxWorkers;
    property IsShutdown: Boolean read FShutdown;
    { '' while not broken }
    property Broken: string read FBroken;
  end;

  { _ThreadWakeup: a pipe that ends the waiting of the manager }
  TFutWakeup = class
  private
    FLock: TThrLock;
    FClosed: Boolean;
    FReader, FWriter: TMpConnection;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Close;
    procedure Wakeup;
    procedure Clear;
  end;

  { _WorkItem with its id }
  TFutProcItem = class
  private
    FId: Int64;
    FFuture: TFuture;
    FFn: TFutProcFn;
    FArgs, FKwargs: TJsonValue;
    FChunk: Boolean;
  end;

  { _SafeQueue: a call that cannot be sent is an error of its future }
  TFutCallQueue = class(TMpQueue)
  private
    FExecutor: TProcessPoolExecutor;
  protected
    procedure OnFeederError(E: Exception; const Item: TPickleValue);
      override;
  end;

  { _ExecutorManagerThread: gives the calls to the processes, takes their
    results and notices when one of them dies }
  TFutManagerThread = class(TThrThread)
  private
    FExecutor: TProcessPoolExecutor;
    procedure AddCallItems;
    { False when a process has died; without a result it is None }
    function WaitForResult(out Item: TPickleValue): Boolean;
    procedure ProcessResult(const Item: TPickleValue);
    procedure ReplaceProcess(Pid: Integer);
    function IsShuttingDown: Boolean;
    procedure TerminateBroken;
    procedure FlagShuttingDown;
    function ChildrenAlive: Integer;
    procedure ShutdownWorkers;
    procedure JoinInternals(Broken: Boolean);
  public
    procedure Run; override;
  end;

{ the names of functions and initializers for the start method "spawn" }
procedure FutRegister(const Name: string; Fn: TFutProcFn); overload;
procedure FutRegister(const Name: string; Init: TFutProcInitializer);
  overload;

{ the values of TJsonValue as those that go to other processes, and back }
function FutToPickle(const V: TJsonValue): TPickleValue;
function FutFromPickle(const V: TPickleValue): TJsonValue;

implementation

uses
  BigNum, StringX, Logging;

{ ---- values ---- }

function FutToPickle(const V: TJsonValue): TPickleValue;
var
  I: Integer;
begin
  Result := Pickle.PickleNone;
  case V.Kind of
    { None }
    jkNull: ;
    jkBool: Result := Pickle.PickleBool(V.BoolValue);
    jkNumber:
      { an integer that Int64 cannot hold }
      if V.IntText <> '' then
        Result := Pickle.PickleBigInt(BigNum.BigFromString(V.IntText))
      else if V.IsInt then
        Result := Pickle.PickleInt(V.IntValue)
      else
        Result := Pickle.PickleFloat(V.NumberValue);
    jkString: Result := Pickle.PickleStr(V.StringValue);
    jkArray:
      begin
        if StringX.IsPyTuple(V) then
          Result := Pickle.PickleTuple
        else
          Result := Pickle.PickleList;
        SetLength(Result.Items, Length(V.Items));
        for I := 0 to High(V.Items) do
          Result.Items[I] := FutToPickle(V.Items[I]);
      end;
    jkObject:
      begin
        Result := Pickle.PickleDict;
        SetLength(Result.Keys, Length(V.Keys));
        SetLength(Result.DictValues, Length(V.Keys));
        for I := 0 to High(V.Keys) do
        begin
          Result.Keys[I] := Pickle.PickleStr(V.Keys[I]);
          Result.DictValues[I] := FutToPickle(V.Values[I]);
        end;
      end;
  end;
end;

function FutFromPickle(const V: TPickleValue): TJsonValue;
var
  I: Integer;
  Keys: TStringArray;
  Items: array of TJsonValue;
begin
  Items := nil;
  Keys := nil;
  case V.Kind of
    pkBool: Result := Json.JsonBool(V.BoolValue);
    pkInt: Result := Json.JsonBigInt(BigNum.BigToString(V.IntValue));
    pkFloat: Result := Json.JsonNumber(V.FloatValue);
    pkStr: Result := Json.JsonString(V.StringValue);
    pkList, pkTuple:
      begin
        SetLength(Items, Length(V.Items));
        for I := 0 to High(V.Items) do
          Items[I] := FutFromPickle(V.Items[I]);
        if V.Kind = pkTuple then
          Result := StringX.PyTuple(Items)
        else
          Result := Json.JsonArray(Items);
      end;
    pkDict:
      begin
        SetLength(Items, Length(V.Keys));
        SetLength(Keys, Length(V.Keys));
        for I := 0 to High(V.Keys) do
        begin
          Keys[I] := V.Keys[I].StringValue;
          Items[I] := FutFromPickle(V.DictValues[I]);
        end;
        Result := Json.JsonObject(Keys, Items);
      end;
  else
    { FutToPickle makes no other kinds }
    Result := Json.JsonNull;
  end;
end;

{ ---- functions ---- }

type
  TNamedFunction = record
    Name: string;
    Fn: TFutProcFn;
    Init: TFutProcInitializer;
  end;

var
  Functions: array of TNamedFunction;

procedure AddFunction(const Name: string; Fn: TFutProcFn;
  Init: TFutProcInitializer);
var
  I: Integer;
begin
  I := 0;
  { a later function takes the place of an earlier one }
  while (I < Length(Functions)) and (Functions[I].Name <> Name) do
    Inc(I);
  if I = Length(Functions) then
    SetLength(Functions, I + 1);
  Functions[I].Name := Name;
  Functions[I].Fn := Fn;
  Functions[I].Init := Init;
end;

procedure FutRegister(const Name: string; Fn: TFutProcFn);
begin
  AddFunction(Name, Fn, nil);
end;

procedure FutRegister(const Name: string; Init: TFutProcInitializer);
begin
  AddFunction(Name, nil, Init);
end;

{ a function for another process: its address when that process is a copy of
  this one, else its name. One of the two is nil. }
function FunctionRef(Fn: TFutProcFn; Init: TFutProcInitializer;
  SameMemory: Boolean): TPickleValue;
var
  I: Integer;
begin
  if not Assigned(Fn) and not Assigned(Init) then
    Exit(Pickle.PickleNone);
  if SameMemory then
  begin
    if Assigned(Fn) then
      Exit(Pickle.PickleInt(Int64(PtrUInt(Pointer(Fn)))));
    Exit(Pickle.PickleInt(Int64(PtrUInt(Pointer(Init)))));
  end;
  for I := 0 to High(Functions) do
    if (Functions[I].Fn = Fn) and (Functions[I].Init = Init) then
      Exit(Pickle.PickleStr(Functions[I].Name));
  { DOWNPORT: raise -> error code }
  raise EMpPicklingError.Create('Can''t pickle a function that was not ' +
    'given to FutRegister');
end;

function FunctionAt(const Ref: TPickleValue): TNamedFunction;
var
  I: Integer;
begin
  Result := Default(TNamedFunction);
  if Ref.Kind = pkInt then
  begin
    { the caller knows which of the two it is }
    Result.Fn := TFutProcFn(Pointer(PtrUInt(Multiprocessing.MpInt(Ref))));
    Result.Init :=
      TFutProcInitializer(Pointer(PtrUInt(Multiprocessing.MpInt(Ref))));
  end
  else if Ref.Kind = pkStr then
  begin
    for I := 0 to High(Functions) do
      if Functions[I].Name = Ref.StringValue then
        Exit(Functions[I]);
    { DOWNPORT: raise -> error code }
    raise EThreadingError.CreatePy('AttributeError', 'Can''t get attribute ' +
      StringX.PythonReprStr(Ref.StringValue) + ' on <module ''__main__''>');
  end;
end;

{ ---- the other process ---- }

{ the name of the exception, as in Python }
function NameOf(E: TObject): string;
begin
  if E is Exception then
    Result := Multiprocessing.MpExcName(Exception(E))
  else
    Result := E.ClassName;
end;

function TextOf(E: TObject): string;
begin
  if E is Exception then
    Result := Exception(E).Message
  else
    Result := '';
end;

{ fn(args, kwargs), or _process_chunk: fn for each member of args }
function RunCall(const Call: TPickleValue): TJsonValue;
var
  Fn: TFutProcFn;
  Args, Kwargs: TJsonValue;
  I: Integer;
begin
  Fn := FunctionAt(Call.Items[1]).Fn;
  Args := FutFromPickle(Call.Items[2]);
  Kwargs := FutFromPickle(Call.Items[3]);
  if not Call.Items[4].BoolValue then
    Exit(Fn(Args, Kwargs));
  Result := Json.JsonArray([]);
  SetLength(Result.Items, Length(Args.Items));
  for I := 0 to High(Args.Items) do
    Result.Items[I] := Fn(Args.Items[I], Kwargs);
end;

{ _process_worker(call_queue, result_queue, initializer, initargs,
  max_tasks). A result is a tuple (work_id, exit_pid, result), or one with
  the name and the text of an exception as well }
procedure ProcessWorker(const WorkerArgs: TPickleValue);
var
  CallQueue: TMpQueue;
  ResultQueue: TMpSimpleQueue;
  MaxTasks, Tasks: Int64;
  Call, Answer: TPickleValue;
  ExitPid: TPickleValue;
begin
  CallQueue := TMpQueue(Multiprocessing.MpObj(WorkerArgs.Items[0]));
  ResultQueue := TMpSimpleQueue(Multiprocessing.MpObj(WorkerArgs.Items[1]));
  if WorkerArgs.Items[2].Kind <> pkNone then
    try
      FunctionAt(WorkerArgs.Items[2]).Init(
        FutFromPickle(WorkerArgs.Items[3]));
    except
      on E: TObject do
      begin
        Logging.LogGetLogger('concurrent.futures').Critical(
          'Exception in initializer:', [], Logging.LogKwExcInfo(
          Logging.LogExcInfo(NameOf(E), TextOf(E))));
        { the parent notices that this process has stopped, and marks the
          pool as broken }
        Exit;
      end;
    end;
  MaxTasks := Multiprocessing.MpInt(WorkerArgs.Items[4]);
  Tasks := 0;
  ExitPid := Pickle.PickleNone;
  while True do
  begin
    Call := CallQueue.Get;
    if Call.Kind = pkNone then
    begin
      ResultQueue.Put(Pickle.PickleInt(GetProcessID));
      Exit;
    end;
    if MaxTasks <> FUT_DEFAULT_WORKERS then
    begin
      Inc(Tasks);
      if Tasks >= MaxTasks then
        ExitPid := Pickle.PickleInt(GetProcessID);
    end;
    Answer := Pickle.PickleTuple;
    Pickle.PickleListAppend(Answer, Call.Items[0]);
    Pickle.PickleListAppend(Answer, ExitPid);
    try
      Pickle.PickleListAppend(Answer, FutToPickle(RunCall(Call)));
    except
      { all exceptions belong to the call, also SystemExit }
      on E: TObject do
      begin
        Pickle.PickleListAppend(Answer, Pickle.PickleStr(NameOf(E)));
        Pickle.PickleListAppend(Answer, Pickle.PickleStr(TextOf(E)));
      end;
    end;
    ResultQueue.Put(Answer);
    if ExitPid.Kind <> pkNone then
      Exit;
  end;
end;

{ ---- _ThreadWakeup ---- }

constructor TFutWakeup.Create;
begin
  inherited Create;
  FLock := TThrLock.Create;
  Multiprocessing.MpPipe(FReader, FWriter, False);
end;

destructor TFutWakeup.Destroy;
begin
  Close;
  FReader.Free;
  FWriter.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TFutWakeup.Close;
begin
  { only the thread that calls Clear may do this }
  FLock.Acquire;
  try
    if not FClosed then
    begin
      FClosed := True;
      FWriter.Close;
      FReader.Close;
    end;
  finally
    FLock.Release;
  end;
end;

procedure TFutWakeup.Wakeup;
begin
  FLock.Acquire;
  try
    if not FClosed then
      FWriter.SendBytes('');
  finally
    FLock.Release;
  end;
end;

procedure TFutWakeup.Clear;
begin
  while FReader.Poll do
    FReader.RecvBytes;
end;

{ ---- the end of the program ---- }

type
  TExitHook = class
    procedure PythonExit;
  end;

var
  GShutdown: Boolean = False;
  ExitHook: TExitHook = nil;
  { the executors with a manager, and the lock for the list }
  Executors: TList = nil;
  ExecutorsLock: TThrLock = nil;
  { a forked process has a copy of the list, but not the threads }
  OwnerPid: SizeUInt = 0;

procedure TExitHook.PythonExit;
var
  I: Integer;
  Threads: array of TThrThread;
begin
  if GetProcessID <> OwnerPid then
    Exit;
  GShutdown := True;
  ExecutorsLock.Acquire;
  try
    Threads := nil;
    SetLength(Threads, Executors.Count);
    for I := 0 to Executors.Count - 1 do
    begin
      Threads[I] := TProcessPoolExecutor(Executors[I]).FManager;
      TProcessPoolExecutor(Executors[I]).FWakeup.Wakeup;
    end;
  finally
    ExecutorsLock.Release;
  end;
  { the work that is left is done first }
  for I := 0 to High(Threads) do
    Threads[I].Join;
end;

{ ---- _SafeQueue ---- }

procedure TFutCallQueue.OnFeederError(E: Exception;
  const Item: TPickleValue);
var
  Work: TFutProcItem;
begin
  if Item.Kind <> pkTuple then
  begin
    inherited OnFeederError(E, Item);
    Exit;
  end;
  Work := FExecutor.PopItem(Multiprocessing.MpInt(Item.Items[0]));
  { nil if a process has died, when the manager fails all calls }
  if Work <> nil then
  begin
    Work.FFuture.SetException(NameOf(E), TextOf(E));
    FExecutor.DropItem(Work);
  end;
  FExecutor.FWakeup.Wakeup;
end;

{ ---- _ExecutorManagerThread ---- }

procedure TFutManagerThread.Run;
var
  Item: TPickleValue;
begin
  while True do
  begin
    try
      AddCallItems;
    except
      on E: Exception do
      begin
        TerminateBroken;
        Exit;
      end;
    end;
    if not WaitForResult(Item) then
    begin
      TerminateBroken;
      Exit;
    end;
    { an answer; the pid of a process that ends comes only after Shutdown }
    if Item.Kind = pkTuple then
    begin
      ProcessResult(Item);
      if Item.Items[1].Kind <> pkNone then
        { the process has done all it may }
        ReplaceProcess(Multiprocessing.MpInt(Item.Items[1]))
      else
        FExecutor.FIdleSemaphore.Release;
    end;
    if IsShuttingDown then
    begin
      FlagShuttingDown;
      { When only cancelled futures are left, the next wait would never end.
        This makes sure that some are running, or that none is left. }
      AddCallItems;
      { no new work can come, so without any the thread can end }
      if FExecutor.FPending.Count = 0 then
      begin
        FExecutor.FShutdownLock.Acquire;
        try
          JoinInternals(False);
        finally
          FExecutor.FShutdownLock.Release;
        end;
        Exit;
      end;
    end;
  end;
end;

{ add_call_item_to_queue: fills the queue of the processes, never waits }
procedure TFutManagerThread.AddCallItems;
var
  Work: TFutProcItem;
  Call, Ref: TPickleValue;
begin
  while not FExecutor.FCallQueue.Full and FExecutor.NextWork(Work) do
  begin
    if Work.FFuture.SetRunningOrNotifyCancel then
    begin
      try
        Ref := FunctionRef(Work.FFn, nil, not FExecutor.FSafeToSpawn);
      except
        on E: EMpPicklingError do
        begin
          { this is found by the feeder of the queue in Python }
          FExecutor.PopItem(Work.FId);
          Work.FFuture.SetException(NameOf(E), E.Message);
          FExecutor.DropItem(Work);
          Continue;
        end;
      end;
      Call := Pickle.PickleTuple;
      Pickle.PickleListAppend(Call, Pickle.PickleInt(Work.FId));
      Pickle.PickleListAppend(Call, Ref);
      Pickle.PickleListAppend(Call, FutToPickle(Work.FArgs));
      Pickle.PickleListAppend(Call, FutToPickle(Work.FKwargs));
      Pickle.PickleListAppend(Call, Pickle.PickleBool(Work.FChunk));
      FExecutor.FCallQueue.Put(Call);
    end
    else
    begin
      { it was cancelled }
      FExecutor.PopItem(Work.FId);
      FExecutor.DropItem(Work);
    end;
  end;
end;

{ wait_result_broken_or_wakeup: until there is a result, a process has died
  or another thread calls }
function TFutManagerThread.WaitForResult(out Item: TPickleValue): Boolean;
var
  Objects: array of TObject;
  Ready: TMpObjects;
  I: Integer;
  HasResult, HasWakeup: Boolean;
begin
  Item := Pickle.PickleNone;
  Objects := nil;
  FExecutor.FListLock.Acquire;
  try
    SetLength(Objects, 2 + Length(FExecutor.FProcesses));
    for I := 0 to High(FExecutor.FProcesses) do
      Objects[2 + I] := FExecutor.FProcesses[I];
  finally
    FExecutor.FListLock.Release;
  end;
  Objects[0] := FExecutor.FResultQueue.Reader;
  Objects[1] := FExecutor.FWakeup.FReader;
  Ready := Multiprocessing.MpWait(Objects);
  HasResult := False;
  HasWakeup := False;
  for I := 0 to High(Ready) do
  begin
    HasResult := HasResult or (Ready[I] = Objects[0]);
    HasWakeup := HasWakeup or (Ready[I] = Objects[1]);
  end;
  Result := HasWakeup and not HasResult;
  if HasResult then
    try
      Item := FExecutor.FResultQueue.Reader.Recv;
      Result := True;
    except
      { half a message: its process has died }
      on E: Exception do
        Result := False;
    end;
  FExecutor.FWakeup.Clear;
end;

procedure TFutManagerThread.ProcessResult(const Item: TPickleValue);
var
  Work: TFutProcItem;
begin
  Work := FExecutor.PopItem(Multiprocessing.MpInt(Item.Items[0]));
  if Work = nil then
    Exit;
  if Length(Item.Items) > 3 then
    Work.FFuture.SetException(Item.Items[2].StringValue,
      Item.Items[3].StringValue)
  else
    Work.FFuture.SetResult(FutFromPickle(Item.Items[2]));
  FExecutor.DropItem(Work);
end;

{ a process with all its tasks done has ended; start another one }
procedure TFutManagerThread.ReplaceProcess(Pid: Integer);
var
  P: TMpProcess;
  I: Integer;
begin
  P := nil;
  FExecutor.FListLock.Acquire;
  try
    for I := 0 to High(FExecutor.FProcesses) do
      if FExecutor.FProcesses[I].Pid = Pid then
      begin
        P := FExecutor.FProcesses[I];
        System.Delete(FExecutor.FProcesses, I, 1);
        Break;
      end;
  finally
    FExecutor.FListLock.Release;
  end;
  if P <> nil then
  begin
    P.Join;
    P.Free;
  end;
  FExecutor.FShutdownLock.Acquire;
  try
    FExecutor.AdjustProcessCount;
  finally
    FExecutor.FShutdownLock.Release;
  end;
end;

function TFutManagerThread.IsShuttingDown: Boolean;
begin
  Result := GShutdown or FExecutor.FShutdown;
end;

{ all calls that are left fail, and the other processes are stopped }
procedure TFutManagerThread.TerminateBroken;
var
  Work: TFutProcItem;
  P: TMpProcess;
begin
  FExecutor.FShutdownLock.Acquire;
  try
    { Submit refuses new work right now }
    FExecutor.FBroken := 'A child process terminated abruptly, the ' +
      'process pool is not usable anymore';
    FExecutor.FShutdown := True;
    repeat
      Work := FExecutor.PopItem(-1);
      if Work = nil then
        Break;
      try
        Work.FFuture.SetException('BrokenProcessPool',
          'A process in the process pool was terminated abruptly while ' +
          'the future was running or pending.');
      except
        { it was cancelled }
        on E: EInvalidStateError do ;
      end;
      FExecutor.DropItem(Work);
    until False;
    { the queues may be left in a state in which these would hang }
    for P in FExecutor.FProcesses do
      P.Terminate;
    FExecutor.FCallQueue.TerminateBroken;
    JoinInternals(True);
  finally
    FExecutor.FShutdownLock.Release;
  end;
end;

{ flag_executor_shutting_down }
procedure TFutManagerThread.FlagShuttingDown;
var
  I: Integer;
  Items: array of TFutProcItem;
begin
  FExecutor.FShutdown := True;
  if not FExecutor.FCancelPending then
    Exit;
  FExecutor.FListLock.Acquire;
  try
    { nothing more goes to the processes }
    FExecutor.FWorkIds.Clear;
    Items := nil;
    SetLength(Items, FExecutor.FPending.Count);
    for I := 0 to High(Items) do
      Items[I] := TFutProcItem(FExecutor.FPending[I]);
  finally
    FExecutor.FListLock.Release;
  end;
  { those that run stay; without the lock, for callbacks are called }
  for I := 0 to High(Items) do
    if Items[I].FFuture.Cancel then
    begin
      FExecutor.PopItem(Items[I].FId);
      FExecutor.DropItem(Items[I]);
    end;
  { only once }
  FExecutor.FCancelPending := False;
end;

function TFutManagerThread.ChildrenAlive: Integer;
var
  P: TMpProcess;
begin
  Result := 0;
  for P in FExecutor.FProcesses do
    if P.IsAlive then
      Inc(Result);
end;

{ a None for each process ends it }
procedure TFutManagerThread.ShutdownWorkers;
var
  ToStop, Sent: Integer;
begin
  ToStop := ChildrenAlive;
  Sent := 0;
  while (Sent < ToStop) and (ChildrenAlive > 0) do
    try
      while Sent < ToStop do
      begin
        FExecutor.FCallQueue.PutNowait(Pickle.PickleNone);
        Inc(Sent);
      end;
    except
      { until the processes have taken some }
      on E: EMpFull do
        Sleep(1);
    end;
end;

{ _join_executor_internals; the caller has the lock }
procedure TFutManagerThread.JoinInternals(Broken: Boolean);
var
  P: TMpProcess;
begin
  { a broken queue is closed already }
  if not Broken then
    ShutdownWorkers;
  FExecutor.FCallQueue.Close;
  FExecutor.FCallQueue.JoinThread;
  FExecutor.FWakeup.Close;
  for P in FExecutor.FProcesses do
  begin
    if Broken then
      P.Terminate;
    P.Join;
  end;
end;

{ ---- map() ---- }

function TFutChunkIterator.Next(out V: TJsonValue): Boolean;
begin
  { a chunk has at least one result }
  if FPos >= Length(FChunk.Items) then
  begin
    FPos := 0;
    if not inherited Next(FChunk) then
    begin
      V := Json.JsonNull;
      Exit(False);
    end;
  end;
  V := FChunk.Items[FPos];
  Inc(FPos);
  Result := True;
end;

{ ---- ProcessPoolExecutor ---- }

constructor TProcessPoolExecutor.Create(AMaxWorkers: Integer;
  AContext: TMpContext; AInitializer: TFutProcInitializer;
  AMaxTasksPerChild: Integer);
begin
  Create(AMaxWorkers, AContext, AInitializer, StringX.PyTuple([]),
    AMaxTasksPerChild);
end;

constructor TProcessPoolExecutor.Create(AMaxWorkers: Integer;
  AContext: TMpContext; AInitializer: TFutProcInitializer;
  const AInitArgs: TJsonValue; AMaxTasksPerChild: Integer);
begin
  inherited Create;
  if AMaxWorkers = FUT_DEFAULT_WORKERS then
  begin
    AMaxWorkers := Multiprocessing.MpCpuCount;
    {$IFDEF WINDOWS}
    if AMaxWorkers > FUT_MAX_WINDOWS_WORKERS then
      AMaxWorkers := FUT_MAX_WINDOWS_WORKERS;
    {$ENDIF}
  end
  else if AMaxWorkers <= 0 then
    { DOWNPORT: raise -> error code }
    raise EThreadingError.CreatePy('ValueError',
      'max_workers must be greater than 0');
  {$IFDEF WINDOWS}
  if AMaxWorkers > FUT_MAX_WINDOWS_WORKERS then
    { DOWNPORT: raise -> error code }
    raise EThreadingError.CreatePy('ValueError', Format(
      'max_workers must be <= %d', [FUT_MAX_WINDOWS_WORKERS]));
  {$ENDIF}
  FMaxWorkers := AMaxWorkers;
  FContext := AContext;
  if FContext = nil then
    if AMaxTasksPerChild <> FUT_DEFAULT_WORKERS then
      FContext := Multiprocessing.MpGetContext('spawn')
    else
      FContext := Multiprocessing.MpGetContext;
  { fork() is not safe once the manager runs }
  FSafeToSpawn := FContext.StartMethod <> 'fork';
  FInitializer := AInitializer;
  FInitArgs := AInitArgs;
  if AMaxTasksPerChild <> FUT_DEFAULT_WORKERS then
  begin
    if AMaxTasksPerChild <= 0 then
      { DOWNPORT: raise -> error code }
      raise EThreadingError.CreatePy('ValueError',
        'max_tasks_per_child must be >= 1');
    if not FSafeToSpawn then
      { DOWNPORT: raise -> error code }
      raise EThreadingError.CreatePy('ValueError', 'max_tasks_per_child ' +
        'is incompatible with the ''fork'' multiprocessing start method; ' +
        'supply a different mp_context.');
  end;
  FMaxTasks := AMaxTasksPerChild;
  FShutdownLock := TThrLock.Create;
  FIdleSemaphore := TThrSemaphore.Create(0);
  FListLock := TThrLock.Create;
  FPending := TList.Create;
  FWorkIds := TList.Create;
  FFutures := TList.Create;
  FWakeup := TFutWakeup.Create;
  { A little more than the number of processes, so that none is idle, but
    not much, because a call in the queue cannot be cancelled. }
  FCallQueue := TFutCallQueue.Create(FMaxWorkers + EXTRA_QUEUED_CALLS,
    FContext);
  FCallQueue.FExecutor := Self;
  { the manager notices processes that were killed }
  FCallQueue.IgnoreEpipe := True;
  FResultQueue := TMpSimpleQueue.Create(FContext);
end;

destructor TProcessPoolExecutor.Destroy;
var
  I: Integer;
begin
  { an error in Create has left these nil }
  if FResultQueue <> nil then
    Shutdown(True);
  if FManager <> nil then
  begin
    { also after a Shutdown that did not wait }
    FManager.Join;
    ExecutorsLock.Acquire;
    try
      Executors.Remove(Self);
    finally
      ExecutorsLock.Release;
    end;
    FManager.Free;
  end;
  for I := 0 to High(FProcesses) do
    FProcesses[I].Free;
  FCallQueue.Free;
  FResultQueue.Free;
  FWakeup.Free;
  if FPending <> nil then
    for I := 0 to FPending.Count - 1 do
      TObject(FPending[I]).Free;
  FPending.Free;
  FWorkIds.Free;
  if FFutures <> nil then
    for I := 0 to FFutures.Count - 1 do
      TObject(FFutures[I]).Free;
  FFutures.Free;
  FListLock.Free;
  FIdleSemaphore.Free;
  FShutdownLock.Free;
  inherited Destroy;
end;

{ takes the item out of _pending_work_items; -1 is the first one }
function TProcessPoolExecutor.PopItem(Id: Int64): TFutProcItem;
var
  I: Integer;
begin
  Result := nil;
  FListLock.Acquire;
  try
    for I := 0 to FPending.Count - 1 do
      if (Id < 0) or (TFutProcItem(FPending[I]).FId = Id) then
      begin
        Result := TFutProcItem(FPending[I]);
        FPending.Delete(I);
        Break;
      end;
  finally
    FListLock.Release;
  end;
end;

procedure TProcessPoolExecutor.DropItem(Item: TFutProcItem);
begin
  Finished(Item.FFuture);
  Item.Free;
end;

function TProcessPoolExecutor.NextWork(out Item: TFutProcItem): Boolean;
begin
  Item := nil;
  FListLock.Acquire;
  try
    Result := FWorkIds.Count > 0;
    if Result then
    begin
      Item := TFutProcItem(FWorkIds[0]);
      FWorkIds.Delete(0);
    end;
  finally
    FListLock.Release;
  end;
end;

{ most futures live as long as the pool }
procedure TProcessPoolExecutor.Finished(F: TFuture);
begin
  if not F.AutoFree then
    Exit;
  FListLock.Acquire;
  try
    FFutures.Remove(F);
  finally
    FListLock.Release;
  end;
  F.Free;
end;

function TProcessPoolExecutor.ProcessCount: Integer;
begin
  FListLock.Acquire;
  try
    Result := Length(FProcesses);
  finally
    FListLock.Release;
  end;
end;

procedure TProcessPoolExecutor.SpawnProcess;
var
  P: TMpProcess;
  Args: TPickleValue;
begin
  Args := Multiprocessing.MpArgs([FCallQueue, FResultQueue]);
  Pickle.PickleListAppend(Args, FunctionRef(nil, FInitializer,
    not FSafeToSpawn));
  Pickle.PickleListAppend(Args, FutToPickle(FInitArgs));
  Pickle.PickleListAppend(Args, Pickle.PickleInt(FMaxTasks));
  P := TMpProcess.CreateTuple(@ProcessWorker, Args, '', mdInherit,
    FContext);
  try
    P.Start;
  except
    P.Free;
    raise;
  end;
  FListLock.Acquire;
  try
    SetLength(FProcesses, Length(FProcesses) + 1);
    FProcesses[High(FProcesses)] := P;
  finally
    FListLock.Release;
  end;
end;

procedure TProcessPoolExecutor.AdjustProcessCount;
begin
  { an idle process can do it }
  if FIdleSemaphore.Acquire(False) then
    Exit;
  if ProcessCount < FMaxWorkers then
    SpawnProcess;
end;

procedure TProcessPoolExecutor.StartManager;
begin
  if FManager <> nil then
    Exit;
  { with "fork" all processes are made before the thread }
  if not FSafeToSpawn then
    while ProcessCount < FMaxWorkers do
      SpawnProcess;
  FManager := TFutManagerThread.Create;
  FManager.FExecutor := Self;
  try
    FManager.Start;
  except
    FreeAndNil(FManager);
    raise;
  end;
  ExecutorsLock.Acquire;
  try
    Executors.Add(Self);
  finally
    ExecutorsLock.Release;
  end;
end;

function TProcessPoolExecutor.SubmitCall(Fn: TFutProcFn; const Args,
  Kwargs: TJsonValue; Chunk: Boolean): TFuture;
var
  Item: TFutProcItem;
begin
  FShutdownLock.Acquire;
  try
    { DOWNPORT: raise -> error code }
    if FBroken <> '' then
      raise EBrokenProcessPool.CreatePy('BrokenProcessPool', FBroken);
    if FShutdown then
      raise EThreadingError.CreatePy('RuntimeError',
        'cannot schedule new futures after shutdown');
    if GShutdown then
      raise EThreadingError.CreatePy('RuntimeError',
        'cannot schedule new futures after interpreter shutdown');
    Result := TFuture.Create;
    Item := TFutProcItem.Create;
    Item.FId := FQueueCount;
    Item.FFuture := Result;
    Item.FFn := Fn;
    Item.FArgs := Args;
    Item.FKwargs := Kwargs;
    Item.FChunk := Chunk;
    Inc(FQueueCount);
    FListLock.Acquire;
    try
      { the pool frees it }
      FFutures.Add(Result);
      FPending.Add(Item);
      FWorkIds.Add(Item);
    finally
      FListLock.Release;
    end;
    if FSafeToSpawn then
      AdjustProcessCount;
    StartManager;
    { Python does this before it starts a process, and then the manager can
      miss the death of the new one until the next result }
    FWakeup.Wakeup;
  finally
    FShutdownLock.Release;
  end;
end;

function TProcessPoolExecutor.Submit(Fn: TFutProcFn;
  const Args: array of TJsonValue): TFuture;
begin
  Result := SubmitCall(Fn, StringX.PyTuple(Args), Json.JsonObject(nil, []),
    False);
end;

function TProcessPoolExecutor.Submit(Fn: TFutProcFn; const Args,
  Kwargs: TJsonValue): TFuture;
begin
  Result := SubmitCall(Fn, Args, Kwargs, False);
end;

function TProcessPoolExecutor.Map(Fn: TFutProcFn;
  const Iterables: array of TJsonValue; Timeout: Double;
  ChunkSize: Integer): TFutMapIterator;
var
  Fs: TFutureArray;
  Chunk, Kwargs: TJsonValue;
  Args: array of TJsonValue;
  I, J, N: Integer;
begin
  if ChunkSize < 1 then
    { DOWNPORT: raise -> error code }
    raise EThreadingError.CreatePy('ValueError', 'chunksize must be >= 1.');
  { zip(): the shortest list tells how many calls there are }
  N := 0;
  for I := 0 to High(Iterables) do
    if (I = 0) or (Length(Iterables[I].Items) < N) then
      N := Length(Iterables[I].Items);
  Fs := nil;
  Args := nil;
  SetLength(Args, Length(Iterables));
  Kwargs := Json.JsonObject(nil, []);
  Result := TFutChunkIterator.Create(Timeout);
  try
    Chunk := StringX.PyTuple([]);
    for J := 0 to N - 1 do
    begin
      for I := 0 to High(Iterables) do
        Args[I] := Iterables[I].Items[J];
      SetLength(Chunk.Items, Length(Chunk.Items) + 1);
      Chunk.Items[High(Chunk.Items)] := StringX.PyTuple(Args);
      if (Length(Chunk.Items) = ChunkSize) or (J = N - 1) then
      begin
        SetLength(Fs, Length(Fs) + 1);
        Fs[High(Fs)] := SubmitCall(Fn, Chunk, Kwargs, True);
        Chunk := StringX.PyTuple([]);
      end;
    end;
  except
    { the calls that were made before the error go on }
    Result.Free;
    raise;
  end;
  Result.SetFutures(Fs);
end;

procedure TProcessPoolExecutor.Shutdown(Wait: Boolean;
  CancelFutures: Boolean);
begin
  FShutdownLock.Acquire;
  try
    FCancelPending := CancelFutures;
    FShutdown := True;
    FWakeup.Wakeup;
  finally
    FShutdownLock.Release;
  end;
  { the first call lets go of everything }
  if (FManager <> nil) and Wait and not FLeft then
    FManager.Join;
  FLeft := True;
end;

initialization
  OwnerPid := GetProcessID;
  Executors := TList.Create;
  ExecutorsLock := TThrLock.Create;
  ExitHook := TExitHook.Create;
  { so that the work is done before the program ends }
  Threading.ThreadingRegisterAtExit(@ExitHook.PythonExit);
  Multiprocessing.MpRegister('_process_worker', @ProcessWorker);
  Multiprocessing.MpRegisterClass(TFutCallQueue);

finalization
  { runs the exit hook, while the units below are still there }
  Threading.ThreadingShutdown;
  FreeAndNil(ExitHook);
  FreeAndNil(Executors);
  FreeAndNil(ExecutorsLock);
end.
