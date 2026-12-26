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

{ the class names without the prefix, as Python prints them }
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
  { 0 or less means no limit }
  FMaxSize := AMaxSize;
  { one lock and three conditions on it: whoever holds one, holds all }
  FMutex := TThrLock.Create;
  FNotEmpty := TThrCondition.Create(FMutex);
  FNotFull := TThrCondition.Create(FMutex);
  FAllTasksDone := TThrCondition.Create(FMutex);
end;

{ the conditions use the lock, so it goes last }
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
    { every item can be reported done only once }
    if FUnfinished <= 0 then
      raise EPyValueError.Create('task_done() called too many times');
    Dec(FUnfinished);
    { the last one wakes the threads waiting in Join }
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
    { test again after waking: another thread may have added an item }
    while FUnfinished > 0 do
      FAllTasksDone.Wait;
  finally
    FAllTasksDone.Release;
  end;
end;

{ only right at this moment; other threads can change it at once }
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

{ the special value for None is negative too, so it is tested first }
procedure TPyQueueBase.CheckTimeout(Timeout: Double);
begin
  if not IsNone(Timeout) and (Timeout < 0) then
    raise EPyValueError.Create('''timeout'' must be a non-negative number');
end;

{ wait until there is an item; the caller holds the lock }
procedure TPyQueueBase.WaitForItem(Block: Boolean; Timeout: Double);
var
  EndTime, Remaining: Double;
begin
  { without waiting: an error at once }
  if not Block then
  begin
    if Size = 0 then
      raise EQueueEmpty.Create('');
    Exit;
  end;
  CheckTimeout(Timeout);
  { no limit: wait as long as it takes }
  if IsNone(Timeout) then
  begin
    while Size = 0 do
      FNotEmpty.Wait;
    Exit;
  end;
  { a monotonic clock, so that setting the time does no harm }
  EndTime := TimeX.PerfCounter + Timeout;
  while Size = 0 do
  begin
    { what is left of the time after each wake-up }
    Remaining := EndTime - TimeX.PerfCounter;
    if Remaining <= 0 then
      raise EQueueEmpty.Create('');
    FNotEmpty.Wait(Remaining);
  end;
end;

{ the same for a free place }
procedure TPyQueueBase.WaitForRoom(Block: Boolean; Timeout: Double);
var
  EndTime, Remaining: Double;
begin
  { a queue without a limit always has room }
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

{ one more item to be reported done; wake one reader }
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

{ add an item behind the last one }
procedure TPyQueue.PutItem(const Item: T);
var
  Grown: array of T;
  I: Integer;
begin
  { full: move the items to a bigger array, the first one to the front }
  if FCount = Length(FItems) then
  begin
    Grown := nil;
    SetLength(Grown, 2 * FCount + 8);
    for I := 0 to FCount - 1 do
      Grown[I] := FItems[(FHead + I) mod Length(FItems)];
    FItems := Grown;
    FHead := 0;
  end;
  { the place after the last item, going round at the end }
  FItems[(FHead + FCount) mod Length(FItems)] := Item;
  Inc(FCount);
end;

{ take the first item }
procedure TPyQueue.GetItem(out Item: T);
begin
  Item := FItems[FHead];
  { let go of a text or an array in the item }
  FItems[FHead] := Default(T);
  FHead := (FHead + 1) mod Length(FItems);
  Dec(FCount);
end;

{ the lock is held from the wait to the change }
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

{ raises EQueueFull when there is no room }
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
    { a writer may be waiting for this place }
    FNotFull.Notify;
  finally
    FNotEmpty.Release;
  end;
end;

{ raises EQueueEmpty when there is nothing }
function TPyQueue.GetNowait: T;
begin
  Result := Get(False);
end;

{ the same without an exception }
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

{ last in, first out: take the item at the other end }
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

{ ALess decides which item comes out first }
constructor TPyPriorityQueue.Create(ALess: TLess; AMaxSize: Integer);
begin
  inherited Create(AMaxSize);
  FLess := ALess;
end;

procedure TPyPriorityQueue.PutItem(const Item: T);
var
  Pos, Parent: Integer;
begin
  { at the end first, then up to its place }
  inherited PutItem(Item);
  { heapq.heappush: _siftdown }
  Pos := Self.FCount - 1;
  while Pos > 0 do
  begin
    { the parent in a heap stored in an array }
    Parent := (Pos - 1) div 2;
    if not FLess(Item, Self.FItems[Parent]) then
      Break;
    { the parent is larger: it moves down }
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
  { the smallest item is always at the front }
  Item := Self.FItems[0];
  Dec(Self.FCount);
  { the last item has to find a new place }
  Last := Self.FItems[Self.FCount];
  Self.FItems[Self.FCount] := Default(T);
  if Self.FCount = 0 then
    Exit;
  { heapq.heappop: _siftup to a leaf, then _siftdown }
  Pos := 0;
  Child := 1;
  while Child < Self.FCount do
  begin
    { move the smaller child up, down to the last row }
    if (Child + 1 < Self.FCount) and
      not FLess(Self.FItems[Child], Self.FItems[Child + 1]) then
      Inc(Child);
    Self.FItems[Pos] := Self.FItems[Child];
    Pos := Child;
    Child := 2 * Pos + 1;
  end;
  { then let the last item climb from there }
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

{ a queue without a limit and without Join }
constructor TPySimpleQueue.Create;
begin
  inherited Create;
  { it is an ordinary queue inside }
  FQueue := TItems.Create;
end;

destructor TPySimpleQueue.Destroy;
begin
  FQueue.Free;
  inherited Destroy;
end;

{ never has to wait, as there is no limit }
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

{ the lower number first, then the one that was put in earlier }
class function TPyPrioritized.Before(const A, B: TEntry): Boolean;
begin
  Result := (A.Priority < B.Priority) or
    ((A.Priority = B.Priority) and (A.Order < B.Order));
end;

{ the numbers for the order have a lock of their own }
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
  { two threads must not get the same number }
  FNextLock.Acquire;
  Entry.Order := FNext;
  Inc(FNext);
  FNextLock.Release;
  FQueue.Put(Entry, Block, Timeout);
end;

{ the data as the result, its priority in the variable }
function TPyPrioritized.Get(out Priority: Double; Block: Boolean;
  Timeout: Double): T;
var
  Entry: TEntry;
begin
  Entry := FQueue.Get(Block, Timeout);
  Priority := Entry.Priority;
  Result := Entry.Data;
end;

{ the rest is passed on to the queue inside }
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
