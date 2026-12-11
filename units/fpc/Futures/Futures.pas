unit Futures;

{ Futures - Free Pascal port of Python's concurrent.futures
  core (subset).

  Translated from the documented concurrent.futures behaviour
  (CPython 3.12; probed from real CPython on 2026-12-11):
  Future (result/exception with timeouts, cancellation, done
  callbacks), ThreadPoolExecutor (submit/map/shutdown with
  cancel_futures), and the wait/as_completed helpers.

  Adaptations:
    - Pascal's implicit Result variable forbids a method named
      Result, so the blocking call is GetResult(timeout).
    - Task values are TFutValue tagged records
      (Null/Int/Float/Text) instead of arbitrary Python objects.
    - Future.exception() is ExceptionInfo returning the captured
      class name and message (exception instances cannot be
      safely re-raised repeatedly in FPC); Result() reconstructs
      known exception classes, falling back to EFuturesError
      carrying 'ClassName: Message'.
    - ProcessPoolExecutor is not ported.
    - as_completed is eager: it returns the completion-ordered
      list, raising EFutureTimeoutError on timeout instead of
      yielding the completed subset first.
    - wait() polls completion state (2 ms) rather than using
      condition variables internally; observably identical. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, SyncObjs, PyTypes;

type
  EFuturesError = class(Exception);
  ECancelledError = class(EFuturesError);
  EFutureTimeoutError = class(EFuturesError);

  TFutValueKind = (fvNull, fvInt, fvFloat, fvText);

  TFutValue = record
    Kind: TFutValueKind;
    I: Int64;
    F: Double;
    S: string;
  end;

  TFutValueArray = array of TFutValue;

  TFuture = class;

  TDoneCallback = procedure(Fut: TFuture);

  TFutExceptionInfo = record
    HasException: Boolean;
    ClassName: string;
    MessageText: string;
  end;

  TFuture = class
  private
    FState: Integer; { 0 pending, 1 running, 2 finished, 3 cancelled }
    FValue: TFutValue;
    FExcObj: Exception;
    FExcClassName: string;
    FExcMessage: string;
    FCallbacks: array of TDoneCallback;
    FLock: TCriticalSection;
    FDoneEvent: TEvent;
    FSeq: Int64;
    procedure InvokeCallbacks;
    procedure FinishWithValue(const V: TFutValue);
    procedure FinishWithException(E: Exception);
  public
    constructor Create;
    destructor Destroy; override;
    function Cancel: Boolean;
    function IsCancelled: Boolean;
    function IsRunning: Boolean;
    function IsDone: Boolean;
    function GetResult(TimeoutSec: Double = -1): TFutValue;
    function ExceptionInfo(
      TimeoutSec: Double = -1): TFutExceptionInfo;
    procedure AddDoneCallback(CB: TDoneCallback);
    function MarkRunning: Boolean;
    property Seq: Int64 read FSeq;
  end;

  TFutureArray = array of TFuture;

  TTaskFunc = function(const Arg: TFutValue): TFutValue;
  TIntTaskFunc = function(Arg: Int64): Int64;

  TWaitSets = record
    Done: TFutureArray;
    NotDone: TFutureArray;
  end;

const
  FIRST_COMPLETED = 0;
  FIRST_EXCEPTION = 1;
  ALL_COMPLETED = 2;

type
  TWorkItem = record
    Fut: TFuture;
    Task: TTaskFunc;
    IntTask: TIntTaskFunc;
    Arg: TFutValue;
    IsIntTask: Boolean;
  end;

  TPoolWorker = class(TThread)
  private
    FPool: TObject;
    procedure Execute; override;
  end;

  TThreadPoolExecutor = class
  private
    FQueue: array of TWorkItem;
    FQueueLock: TCriticalSection;
    FQueueEvent: TEvent;
    FWorkers: array of TThread;
    FShutdown: Boolean;
    FJoined: Boolean;
    function TakeItem(out Item: TWorkItem): Boolean;
  public
    constructor Create(MaxWorkers: Integer = 0);
    destructor Destroy; override;
    function Submit(Task: TTaskFunc;
      const Arg: TFutValue): TFuture;
    function SubmitInt(Task: TIntTaskFunc;
      Arg: Int64): TFuture;
    function MapTasks(Task: TTaskFunc;
      const Args: array of TFutValue): TFutValueArray;
    procedure Shutdown(Wait: Boolean = True;
      CancelFutures: Boolean = False);
    procedure Close;
    function IsShutdown: Boolean;
  end;

function FutNull: TFutValue;
function FutInt(V: Int64): TFutValue;
function FutFloat(V: Double): TFutValue;
function FutText(const V: string): TFutValue;
function FutWait(const Futures: array of TFuture;
  TimeoutSec: Double = -1;
  ReturnWhen: Integer = ALL_COMPLETED): TWaitSets;
function FutAsCompleted(const Futures: array of TFuture;
  TimeoutSec: Double = -1): TFutureArray;

implementation

var
  FutSeqCounter: LongWord = 0;
  EventNameCounter: LongWord = 0;

function NextSeq: Int64;
begin
  Result := Int64(InterlockedIncrement(FutSeqCounter));
end;

function FutNull: TFutValue;
begin
  Result.Kind := fvNull;
  Result.I := 0;
  Result.F := 0;
  Result.S := '';
end;

function FutInt(V: Int64): TFutValue;
begin
  Result := FutNull;
  Result.Kind := fvInt;
  Result.I := V;
end;

function FutFloat(V: Double): TFutValue;
begin
  Result := FutNull;
  Result.Kind := fvFloat;
  Result.F := V;
end;

function FutText(const V: string): TFutValue;
begin
  Result := FutNull;
  Result.Kind := fvText;
  Result.S := V;
end;

function ReconstructException(const ClassName,
  MessageText: string): Exception;
begin
  if ClassName = 'EFuturesError' then
    Result := EFuturesError.Create(MessageText)
  else if ClassName = 'ECancelledError' then
    Result := ECancelledError.Create(MessageText)
  else if ClassName = 'EFutureTimeoutError' then
    Result := EFutureTimeoutError.Create(MessageText)
  else if ClassName = 'EArgumentException' then
    Result := EArgumentException.Create(MessageText)
  else if ClassName = 'EConvertError' then
    Result := EConvertError.Create(MessageText)
  else if ClassName = 'EDivByZero' then
    Result := EDivByZero.Create(MessageText)
  else if ClassName = 'EIntOverflow' then
    Result := EIntOverflow.Create(MessageText)
  else if ClassName = 'ERangeError' then
    Result := ERangeError.Create(MessageText)
  else if ClassName = 'EOutOfMemory' then
    Result := EOutOfMemory.Create(MessageText)
  else if ClassName = 'EListError' then
    Result := EListError.Create(MessageText)
  else
    Result := EFuturesError.Create(
      ClassName + ': ' + MessageText);
end;

{ ---- Future ---- }

constructor TFuture.Create;
var
  Nm: string;
  Idx: Int64;
begin
  inherited Create;
  FState := 0;
  FValue := FutNull;
  FExcObj := nil;
  FExcClassName := '';
  FExcMessage := '';
  FCallbacks := nil;
  FLock := TCriticalSection.Create;
  Idx := InterlockedIncrement(EventNameCounter);
  Nm := 'fpc_futures_' + IntToStr(Idx) + '_' +
    IntToStr(Int64(GetTickCount64 and $FFFFFF));
  FDoneEvent := TEvent.Create(nil, True, False, Nm);
  FSeq := 0;
end;

destructor TFuture.Destroy;
begin
  FExcObj.Free;
  FDoneEvent.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TFuture.InvokeCallbacks;
var
  Cbs: array of TDoneCallback;
  I: Integer;
begin
  FLock.Acquire;
  try
    Cbs := FCallbacks;
  finally
    FLock.Release;
  end;
  for I := 0 to High(Cbs) do
  begin
    try
      Cbs[I](Self);
    except
      on E: Exception do
        ;
    end;
  end;
end;

function TFuture.Cancel: Boolean;
begin
  Result := False;
  FLock.Acquire;
  try
    if FState <> 0 then
      Exit;
    FState := 3;
    FSeq := NextSeq;
  finally
    FLock.Release;
  end;
  FDoneEvent.SetEvent;
  InvokeCallbacks;
  Result := True;
end;

function TFuture.IsCancelled: Boolean;
begin
  FLock.Acquire;
  try
    Result := FState = 3;
  finally
    FLock.Release;
  end;
end;

function TFuture.IsRunning: Boolean;
begin
  FLock.Acquire;
  try
    Result := FState = 1;
  finally
    FLock.Release;
  end;
end;

function TFuture.IsDone: Boolean;
begin
  FLock.Acquire;
  try
    Result := (FState = 2) or (FState = 3);
  finally
    FLock.Release;
  end;
end;

function TFuture.MarkRunning: Boolean;
begin
  Result := False;
  FLock.Acquire;
  try
    if FState <> 0 then
      Exit;
    FState := 1;
    Result := True;
  finally
    FLock.Release;
  end;
end;

procedure TFuture.FinishWithValue(const V: TFutValue);
begin
  FLock.Acquire;
  try
    FValue := V;
    FState := 2;
    FSeq := NextSeq;
  finally
    FLock.Release;
  end;
  FDoneEvent.SetEvent;
  InvokeCallbacks;
end;

procedure TFuture.FinishWithException(E: Exception);
begin
  FLock.Acquire;
  try
    FExcClassName := E.ClassName;
    FExcMessage := E.Message;
    FExcObj := ReconstructException(FExcClassName, FExcMessage);
    FState := 2;
    FSeq := NextSeq;
  finally
    FLock.Release;
  end;
  FDoneEvent.SetEvent;
  InvokeCallbacks;
end;

procedure TFuture.AddDoneCallback(CB: TDoneCallback);
var
  AlreadyDone: Boolean;
begin
  FLock.Acquire;
  try
    SetLength(FCallbacks, Length(FCallbacks) + 1);
    FCallbacks[High(FCallbacks)] := CB;
    AlreadyDone := (FState = 2) or (FState = 3);
  finally
    FLock.Release;
  end;
  if AlreadyDone then
  begin
    try
      CB(Self);
    except
      on E: Exception do
        ;
    end;
  end;
end;

procedure WaitOrTimeout(Ev: TEvent; TimeoutSec: Double);
var
  Ms: Integer;
  WR: TWaitResult;
begin
  if TimeoutSec < 0 then
  begin
    Ev.WaitFor(INFINITE);
  end
  else
  begin
    Ms := Integer(Trunc(TimeoutSec * 1000));
    WR := Ev.WaitFor(Cardinal(Ms));
    if WR = wrTimeout then
      raise EFutureTimeoutError.Create('');
  end;
end;

function TFuture.GetResult(TimeoutSec: Double = -1): TFutValue;
var
  St: Integer;
  ExcName, ExcMsg: string;
  HasExc: Boolean;
begin
  WaitOrTimeout(FDoneEvent, TimeoutSec);
  HasExc := False;
  ExcName := '';
  ExcMsg := '';
  St := 0;
  FLock.Acquire;
  try
    St := FState;
    if St = 2 then
    begin
      HasExc := Assigned(FExcObj);
      ExcName := FExcClassName;
      ExcMsg := FExcMessage;
      Result := FValue;
    end;
  finally
    FLock.Release;
  end;
  if St = 3 then
    raise ECancelledError.Create('');
  if HasExc then
    raise ReconstructException(ExcName, ExcMsg);
end;

function TFuture.ExceptionInfo(
  TimeoutSec: Double = -1): TFutExceptionInfo;
var
  St: Integer;
begin
  WaitOrTimeout(FDoneEvent, TimeoutSec);
  FLock.Acquire;
  try
    St := FState;
    Result.HasException := Assigned(FExcObj);
    Result.ClassName := FExcClassName;
    Result.MessageText := FExcMessage;
  finally
    FLock.Release;
  end;
  if St = 3 then
    raise ECancelledError.Create('');
end;

{ ---- worker ---- }

procedure TPoolWorker.Execute;
var
  Pool: TThreadPoolExecutor;
  Item: TWorkItem;
  V: TFutValue;
begin
  Pool := TThreadPoolExecutor(FPool);
  while Pool.TakeItem(Item) do
  begin
    if not Item.Fut.MarkRunning then
      Continue;
    try
      if Item.IsIntTask then
        V := FutInt(Item.IntTask(Item.Arg.I))
      else
        V := Item.Task(Item.Arg);
      Item.Fut.FinishWithValue(V);
    except
      on E: Exception do
        Item.Fut.FinishWithException(E);
    end;
  end;
end;

{ ---- pool ---- }

constructor TThreadPoolExecutor.Create(MaxWorkers: Integer = 0);
var
  NW, I: Integer;
  Wk: TPoolWorker;
begin
  inherited Create;
  NW := MaxWorkers;
  if NW <= 0 then
  begin
    NW := TThread.ProcessorCount + 4;
    if NW < 2 then
      NW := 2;
    if NW > 32 then
      NW := 32;
  end;
  FQueue := nil;
  FQueueLock := TCriticalSection.Create;
  FQueueEvent := TEvent.Create(nil, True, False,
    'fpc_futures_queue_' +
    IntToStr(InterlockedIncrement(EventNameCounter)));
  FShutdown := False;
  FJoined := False;
  FWorkers := nil;
  SetLength(FWorkers, NW);
  for I := 0 to NW - 1 do
  begin
    Wk := TPoolWorker.Create(True);
    Wk.FPool := Self;
    FWorkers[I] := Wk;
    Wk.Start;
  end;
end;

destructor TThreadPoolExecutor.Destroy;
begin
  try
    Shutdown(True);
  except
    on E: Exception do
      ;
  end;
  if Assigned(FQueueLock) then
  begin
    FQueueLock.Free;
    FQueueLock := nil;
  end;
  if Assigned(FQueueEvent) then
  begin
    FQueueEvent.Free;
    FQueueEvent := nil;
  end;
  inherited Destroy;
end;

function TThreadPoolExecutor.IsShutdown: Boolean;
begin
  Result := FShutdown;
end;

function TThreadPoolExecutor.TakeItem(
  out Item: TWorkItem): Boolean;
begin
  Result := False;
  Item.Fut := nil;
  Item.Task := nil;
  Item.IntTask := nil;
  Item.Arg := FutNull;
  Item.IsIntTask := False;
  while True do
  begin
    FQueueLock.Acquire;
    try
      if Length(FQueue) > 0 then
      begin
        Item := FQueue[0];
        Delete(FQueue, 0, 1);
        Exit(True);
      end;
      if FShutdown then
        Exit(False);
      FQueueEvent.ResetEvent;
    finally
      FQueueLock.Release;
    end;
    FQueueEvent.WaitFor(100);
  end;
end;

function TThreadPoolExecutor.Submit(Task: TTaskFunc;
  const Arg: TFutValue): TFuture;
var
  Item: TWorkItem;
begin
  Result := TFuture.Create;
  Item.Fut := Result;
  Item.Task := Task;
  Item.IntTask := nil;
  Item.IsIntTask := False;
  Item.Arg := Arg;
  FQueueLock.Acquire;
  try
    if FShutdown then
    begin
      Result.Free;
      raise EFuturesError.Create(
        'cannot schedule new futures after shutdown');
    end;
    SetLength(FQueue, Length(FQueue) + 1);
    FQueue[High(FQueue)] := Item;
  finally
    FQueueLock.Release;
  end;
  FQueueEvent.SetEvent;
end;

function TThreadPoolExecutor.SubmitInt(Task: TIntTaskFunc;
  Arg: Int64): TFuture;
var
  Item: TWorkItem;
begin
  Result := TFuture.Create;
  Item.Fut := Result;
  Item.Task := nil;
  Item.IntTask := Task;
  Item.IsIntTask := True;
  Item.Arg := FutInt(Arg);
  FQueueLock.Acquire;
  try
    if FShutdown then
    begin
      Result.Free;
      raise EFuturesError.Create(
        'cannot schedule new futures after shutdown');
    end;
    SetLength(FQueue, Length(FQueue) + 1);
    FQueue[High(FQueue)] := Item;
  finally
    FQueueLock.Release;
  end;
  FQueueEvent.SetEvent;
end;

function TThreadPoolExecutor.MapTasks(Task: TTaskFunc;
  const Args: array of TFutValue): TFutValueArray;
var
  Futs: array of TFuture;
  I: Integer;
begin
  Result := nil;
  SetLength(Futs, Length(Args));
  for I := 0 to High(Args) do
    Futs[I] := Submit(Task, Args[I]);
  SetLength(Result, Length(Args));
  for I := 0 to High(Args) do
    Result[I] := Futs[I].GetResult(-1);
  for I := 0 to High(Futs) do
    Futs[I].Free;
end;

procedure TThreadPoolExecutor.Shutdown(Wait: Boolean = True;
  CancelFutures: Boolean = False);
var
  Pending: TFutureArray;
  I: Integer;
begin
  Pending := nil;
  FQueueLock.Acquire;
  try
    if not FShutdown then
    begin
      FShutdown := True;
      if CancelFutures then
      begin
        SetLength(Pending, Length(FQueue));
        for I := 0 to High(FQueue) do
          Pending[I] := FQueue[I].Fut;
        FQueue := nil;
      end;
    end;
  finally
    FQueueLock.Release;
  end;
  FQueueEvent.SetEvent;
  for I := 0 to High(Pending) do
    Pending[I].Cancel;
  if Wait and not FJoined then
  begin
    for I := 0 to High(FWorkers) do
    begin
      FWorkers[I].WaitFor;
      FWorkers[I].Free;
    end;
    FWorkers := nil;
    FJoined := True;
  end;
end;

procedure TThreadPoolExecutor.Close;
begin
  Shutdown(True);
end;

{ ---- wait / as_completed ---- }

function FutWait(const Futures: array of TFuture;
  TimeoutSec: Double = -1;
  ReturnWhen: Integer = ALL_COMPLETED): TWaitSets;
var
  Deadline, NowMs: QWord;
  HasDeadline: Boolean;
  I: Integer;
  AnyDone, AnyExc, AllDone: Boolean;
  F: TFuture;

  procedure Snapshot;
  var
    SI: Integer;
  begin
    Result.Done := nil;
    Result.NotDone := nil;
    for SI := 0 to High(Futures) do
    begin
      if Futures[SI].IsDone then
      begin
        SetLength(Result.Done, Length(Result.Done) + 1);
        Result.Done[High(Result.Done)] := Futures[SI];
      end
      else
      begin
        SetLength(Result.NotDone, Length(Result.NotDone) + 1);
        Result.NotDone[High(Result.NotDone)] := Futures[SI];
      end;
    end;
  end;

begin
  HasDeadline := TimeoutSec >= 0;
  if HasDeadline then
    Deadline := GetTickCount64 + QWord(Trunc(TimeoutSec * 1000))
  else
    Deadline := 0;
  while True do
  begin
    Snapshot;
    AnyDone := Length(Result.Done) > 0;
    AllDone := Length(Result.NotDone) = 0;
    AnyExc := False;
    for I := 0 to High(Result.Done) do
    begin
      F := Result.Done[I];
      if F.IsCancelled then
        AnyExc := True
      else if F.ExceptionInfo.ClassName <> '' then
        AnyExc := True;
    end;
    if AllDone then
      Break;
    if (ReturnWhen = FIRST_COMPLETED) and AnyDone then
      Break;
    if (ReturnWhen = FIRST_EXCEPTION) and (AnyDone and AnyExc) then
      Break;
    if HasDeadline then
    begin
      NowMs := GetTickCount64;
      if NowMs >= Deadline then
        Break;
    end;
    Sleep(2);
  end;
end;

function FutAsCompleted(const Futures: array of TFuture;
  TimeoutSec: Double = -1): TFutureArray;
var
  Deadline: QWord;
  HasDeadline: Boolean;
  Remaining: array of Boolean;
  I, J, BestIdx: Integer;
  BestSeq: Int64;
  F: TFuture;
begin
  Result := nil;
  SetLength(Remaining, Length(Futures));
  for I := 0 to High(Futures) do
    Remaining[I] := True;
  HasDeadline := TimeoutSec >= 0;
  if HasDeadline then
    Deadline := GetTickCount64 + QWord(Trunc(TimeoutSec * 1000))
  else
    Deadline := 0;
  while True do
  begin
    { collect all currently-done remaining futures in seq order }
    while True do
    begin
      BestIdx := -1;
      BestSeq := 0;
      for I := 0 to High(Futures) do
      begin
        if Remaining[I] and Futures[I].IsDone then
        begin
          F := Futures[I];
          if (BestIdx < 0) or (F.Seq < BestSeq) then
          begin
            BestIdx := I;
            BestSeq := F.Seq;
          end;
        end;
      end;
      if BestIdx < 0 then
        Break;
      Remaining[BestIdx] := False;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Futures[BestIdx];
    end;
    J := 0;
    for I := 0 to High(Remaining) do
      if Remaining[I] then
        Inc(J);
    if J = 0 then
      Break;
    if HasDeadline and (GetTickCount64 >= Deadline) then
      raise EFutureTimeoutError.Create('');
    Sleep(2);
  end;
end;

end.
