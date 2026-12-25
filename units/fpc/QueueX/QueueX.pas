unit QueueX;

{ Port of the queue module of CPython 3.12 (Lib/queue.py).

  Copyright (C) Python Software Foundation; see NOTICE.md at the repository
  root.

  The queues are generic: specialize TPyQueue<Integer>. TPyPriorityQueue
  takes a function that says whether A comes before B; Python compares the
  items, which are often (priority, data) tuples, for which there is
  TPyPrioritized. Timeouts are seconds, and THR_NONE is None.

  A program that uses threads lists cthreads first in its uses on Unix. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors, Threading;

const
  THR_NONE = Threading.THR_NONE;

type
  { queue.Empty and queue.Full }
  EQueueEmpty = class(EPyError)
  public
    function PyName: string; override;
  end;
  EQueueFull = class(EPyError)
  public
    function PyName: string; override;
  end;

  { What the queues share that does not depend on the item }
  TPyQueueBase = class
  private
    FMutex: TThrLock;
    FNotEmpty, FNotFull, FAllTasksDone: TThrCondition;
    FUnfinished: Int64;
    FMaxSize: Integer;
    procedure CheckTimeout(Timeout: Double);
    { Wait until there is an item, or room. Called with the mutex held. }
    procedure WaitForItem(Block: Boolean; Timeout: Double);
    procedure WaitForRoom(Block: Boolean; Timeout: Double);
    procedure Added;
  protected
    function Size: Integer; virtual; abstract;
  public
    constructor Create(AMaxSize: Integer = 0);
    destructor Destroy; override;
    { A task from Get is finished; Join waits until all are }
    procedure TaskDone;
    procedure Join;
    function QSize: Integer;
    function Empty: Boolean;
    function Full: Boolean;
    property MaxSize: Integer read FMaxSize;
  end;

  { Queue: first in, first out }
  generic TPyQueue<T> = class(TPyQueueBase)
  protected
    FItems: array of T;
    FHead, FCount: Integer;
    function Size: Integer; override;
    procedure PutItem(const Item: T); virtual;
    procedure GetItem(out Item: T); virtual;
  public
    procedure Put(const Item: T; Block: Boolean = True;
      Timeout: Double = THR_NONE);
    procedure PutNowait(const Item: T);
    function Get(Block: Boolean = True; Timeout: Double = THR_NONE): T;
    function GetNowait: T;
    { Get that returns False in place of EQueueEmpty }
    function TryGet(out Item: T): Boolean;
  end;

  { LifoQueue: last in, first out }
  generic TPyLifoQueue<T> = class(specialize TPyQueue<T>)
  protected
    procedure GetItem(out Item: T); override;
  end;

  { PriorityQueue: the least item first, kept as a heap }
  generic TPyPriorityQueue<T> = class(specialize TPyQueue<T>)
  public type
    TLess = function(const A, B: T): Boolean;
  private
    FLess: TLess;
  protected
    procedure PutItem(const Item: T); override;
    procedure GetItem(out Item: T); override;
  public
    constructor Create(ALess: TLess; AMaxSize: Integer = 0);
  end;

  { SimpleQueue: no size limit and no tasks }
  generic TPySimpleQueue<T> = class
  private type
    TItems = specialize TPyQueue<T>;
  private
    FQueue: TItems;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Put(const Item: T);
    function Get(Block: Boolean = True; Timeout: Double = THR_NONE): T;
    function GetNowait: T;
    function TryGet(out Item: T): Boolean;
    function QSize: Integer;
    function Empty: Boolean;
  end;

  { (priority, data) with a queue of its own. Equal priorities come out in
    the order they went in, for which Python programs add a counter. }
  generic TPyPrioritized<T> = class
  public type
    TEntry = record
      Priority: Double;
      Order: Int64;
      Data: T;
    end;
  private type
    TEntries = specialize TPyPriorityQueue<TEntry>;
  private
    FQueue: TEntries;
    FNext: Int64;
    FNextLock: TThrLock;
    class function Before(const A, B: TEntry): Boolean; static;
  public
    constructor Create(AMaxSize: Integer = 0);
    destructor Destroy; override;
    procedure Put(Priority: Double; const Data: T; Block: Boolean = True;
      Timeout: Double = THR_NONE);
    function Get(out Priority: Double; Block: Boolean = True;
      Timeout: Double = THR_NONE): T;
    procedure TaskDone;
    procedure Join;
    function QSize: Integer;
    function Empty: Boolean;
    function Full: Boolean;
  end;

implementation

uses
  TimeX;

{ The constant has more digits than a Double, so = would not do }
function IsNone(Timeout: Double): Boolean;
begin
  Result := Timeout < -1e299;
end;

function EQueueEmpty.PyName: string;
begin
  Result := 'Empty';
end;

function EQueueFull.PyName: string;
begin
  Result := 'Full';
end;

{ ---- TPyQueueBase ---- }

constructor TPyQueueBase.Create(AMaxSize: Integer);
begin
  inherited Create;
  FMaxSize := AMaxSize;
  FMutex := TThrLock.Create;
  FNotEmpty := TThrCondition.Create(FMutex);
  FNotFull := TThrCondition.Create(FMutex);
  FAllTasksDone := TThrCondition.Create(FMutex);
end;

destructor TPyQueueBase.Destroy;
begin
  FAllTasksDone.Free;
  FNotFull.Free;
  FNotEmpty.Free;
  FMutex.Free;
  inherited Destroy;
end;

procedure TPyQueueBase.TaskDone;
begin
  FAllTasksDone.Acquire;
  try
    if FUnfinished <= 0 then
      raise EPyValueError.Create('task_done() called too many times');
    Dec(FUnfinished);
    if FUnfinished = 0 then
      FAllTasksDone.NotifyAll;
  finally
    FAllTasksDone.Release;
  end;
end;

procedure TPyQueueBase.Join;
begin
  FAllTasksDone.Acquire;
  try
    while FUnfinished > 0 do
      FAllTasksDone.Wait;
  finally
    FAllTasksDone.Release;
  end;
end;

function TPyQueueBase.QSize: Integer;
begin
  FMutex.Acquire;
  try
    Result := Size;
  finally
    FMutex.Release;
  end;
end;

function TPyQueueBase.Empty: Boolean;
begin
  Result := QSize = 0;
end;

function TPyQueueBase.Full: Boolean;
begin
  Result := (FMaxSize > 0) and (QSize >= FMaxSize);
end;

procedure TPyQueueBase.CheckTimeout(Timeout: Double);
begin
  if not IsNone(Timeout) and (Timeout < 0) then
    raise EPyValueError.Create('''timeout'' must be a non-negative number');
end;

procedure TPyQueueBase.WaitForItem(Block: Boolean; Timeout: Double);
var
  EndTime, Remaining: Double;
begin
  if not Block then
  begin
    if Size = 0 then
      raise EQueueEmpty.Create('');
    Exit;
  end;
  CheckTimeout(Timeout);
  if IsNone(Timeout) then
  begin
    while Size = 0 do
      FNotEmpty.Wait;
    Exit;
  end;
  EndTime := TimeX.PerfCounter + Timeout;
  while Size = 0 do
  begin
    Remaining := EndTime - TimeX.PerfCounter;
    if Remaining <= 0 then
      raise EQueueEmpty.Create('');
    FNotEmpty.Wait(Remaining);
  end;
end;

procedure TPyQueueBase.WaitForRoom(Block: Boolean; Timeout: Double);
var
  EndTime, Remaining: Double;
begin
  if FMaxSize <= 0 then
    Exit;
  if not Block then
  begin
    if Size >= FMaxSize then
      raise EQueueFull.Create('');
    Exit;
  end;
  CheckTimeout(Timeout);
  if IsNone(Timeout) then
  begin
    while Size >= FMaxSize do
      FNotFull.Wait;
    Exit;
  end;
  EndTime := TimeX.PerfCounter + Timeout;
  while Size >= FMaxSize do
  begin
    Remaining := EndTime - TimeX.PerfCounter;
    if Remaining <= 0 then
      raise EQueueFull.Create('');
    FNotFull.Wait(Remaining);
  end;
end;

procedure TPyQueueBase.Added;
begin
  Inc(FUnfinished);
  FNotEmpty.Notify;
end;

{ ---- TPyQueue: the items are a ring ---- }

function TPyQueue.Size: Integer;
begin
  Result := FCount;
end;

procedure TPyQueue.PutItem(const Item: T);
var
  Grown: array of T;
  I: Integer;
begin
  if FCount = Length(FItems) then
  begin
    Grown := nil;
    SetLength(Grown, 2 * FCount + 8);
    for I := 0 to FCount - 1 do
      Grown[I] := FItems[(FHead + I) mod Length(FItems)];
    FItems := Grown;
    FHead := 0;
  end;
  FItems[(FHead + FCount) mod Length(FItems)] := Item;
  Inc(FCount);
end;

procedure TPyQueue.GetItem(out Item: T);
begin
  Item := FItems[FHead];
  FItems[FHead] := Default(T);
  FHead := (FHead + 1) mod Length(FItems);
  Dec(FCount);
end;

procedure TPyQueue.Put(const Item: T; Block: Boolean; Timeout: Double);
begin
  FNotFull.Acquire;
  try
    WaitForRoom(Block, Timeout);
    PutItem(Item);
    Added;
  finally
    FNotFull.Release;
  end;
end;

procedure TPyQueue.PutNowait(const Item: T);
begin
  Put(Item, False);
end;

function TPyQueue.Get(Block: Boolean; Timeout: Double): T;
begin
  FNotEmpty.Acquire;
  try
    WaitForItem(Block, Timeout);
    GetItem(Result);
    FNotFull.Notify;
  finally
    FNotEmpty.Release;
  end;
end;

function TPyQueue.GetNowait: T;
begin
  Result := Get(False);
end;

function TPyQueue.TryGet(out Item: T): Boolean;
begin
  FNotEmpty.Acquire;
  try
    Result := FCount > 0;
    if Result then
    begin
      GetItem(Item);
      FNotFull.Notify;
    end;
  finally
    FNotEmpty.Release;
  end;
end;

procedure TPyLifoQueue.GetItem(out Item: T);
var
  Last: Integer;
begin
  Last := (Self.FHead + Self.FCount - 1) mod Length(Self.FItems);
  Item := Self.FItems[Last];
  Self.FItems[Last] := Default(T);
  Dec(Self.FCount);
end;

{ ---- TPyPriorityQueue: FHead stays 0 ---- }

constructor TPyPriorityQueue.Create(ALess: TLess; AMaxSize: Integer);
begin
  inherited Create(AMaxSize);
  FLess := ALess;
end;

procedure TPyPriorityQueue.PutItem(const Item: T);
var
  Pos, Parent: Integer;
begin
  inherited PutItem(Item);
  { heapq.heappush: _siftdown }
  Pos := Self.FCount - 1;
  while Pos > 0 do
  begin
    Parent := (Pos - 1) div 2;
    if not FLess(Item, Self.FItems[Parent]) then
      Break;
    Self.FItems[Pos] := Self.FItems[Parent];
    Pos := Parent;
  end;
  Self.FItems[Pos] := Item;
end;

procedure TPyPriorityQueue.GetItem(out Item: T);
var
  Pos, Child, Parent: Integer;
  Last: T;
begin
  Item := Self.FItems[0];
  Dec(Self.FCount);
  Last := Self.FItems[Self.FCount];
  Self.FItems[Self.FCount] := Default(T);
  if Self.FCount = 0 then
    Exit;
  { heapq.heappop: _siftup to a leaf, then _siftdown }
  Pos := 0;
  Child := 1;
  while Child < Self.FCount do
  begin
    if (Child + 1 < Self.FCount) and
      not FLess(Self.FItems[Child], Self.FItems[Child + 1]) then
      Inc(Child);
    Self.FItems[Pos] := Self.FItems[Child];
    Pos := Child;
    Child := 2 * Pos + 1;
  end;
  while Pos > 0 do
  begin
    Parent := (Pos - 1) div 2;
    if not FLess(Last, Self.FItems[Parent]) then
      Break;
    Self.FItems[Pos] := Self.FItems[Parent];
    Pos := Parent;
  end;
  Self.FItems[Pos] := Last;
end;

{ ---- TPySimpleQueue ---- }

constructor TPySimpleQueue.Create;
begin
  inherited Create;
  FQueue := TItems.Create;
end;

destructor TPySimpleQueue.Destroy;
begin
  FQueue.Free;
  inherited Destroy;
end;

procedure TPySimpleQueue.Put(const Item: T);
begin
  FQueue.Put(Item);
end;

function TPySimpleQueue.Get(Block: Boolean; Timeout: Double): T;
begin
  Result := FQueue.Get(Block, Timeout);
end;

function TPySimpleQueue.GetNowait: T;
begin
  Result := FQueue.Get(False);
end;

function TPySimpleQueue.TryGet(out Item: T): Boolean;
begin
  Result := FQueue.TryGet(Item);
end;

function TPySimpleQueue.QSize: Integer;
begin
  Result := FQueue.QSize;
end;

function TPySimpleQueue.Empty: Boolean;
begin
  Result := FQueue.Empty;
end;

{ ---- TPyPrioritized ---- }

class function TPyPrioritized.Before(const A, B: TEntry): Boolean;
begin
  Result := (A.Priority < B.Priority) or
    ((A.Priority = B.Priority) and (A.Order < B.Order));
end;

constructor TPyPrioritized.Create(AMaxSize: Integer);
begin
  inherited Create;
  FNextLock := TThrLock.Create;
  FQueue := TEntries.Create(@Before, AMaxSize);
end;

destructor TPyPrioritized.Destroy;
begin
  FQueue.Free;
  FNextLock.Free;
  inherited Destroy;
end;

procedure TPyPrioritized.Put(Priority: Double; const Data: T;
  Block: Boolean; Timeout: Double);
var
  Entry: TEntry;
begin
  Entry.Priority := Priority;
  Entry.Data := Data;
  FNextLock.Acquire;
  Entry.Order := FNext;
  Inc(FNext);
  FNextLock.Release;
  FQueue.Put(Entry, Block, Timeout);
end;

function TPyPrioritized.Get(out Priority: Double; Block: Boolean;
  Timeout: Double): T;
var
  Entry: TEntry;
begin
  Entry := FQueue.Get(Block, Timeout);
  Priority := Entry.Priority;
  Result := Entry.Data;
end;

procedure TPyPrioritized.TaskDone;
begin
  FQueue.TaskDone;
end;

procedure TPyPrioritized.Join;
begin
  FQueue.Join;
end;

function TPyPrioritized.QSize: Integer;
begin
  Result := FQueue.QSize;
end;

function TPyPrioritized.Empty: Boolean;
begin
  Result := FQueue.Empty;
end;

function TPyPrioritized.Full: Boolean;
begin
  Result := FQueue.Full;
end;

end.
