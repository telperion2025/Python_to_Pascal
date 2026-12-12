unit Sched;

{ Sched - Pascal port of Python's sched module.
  Ported from CPython 3.12 Lib/sched.py: the scheduler
  class transliterates enterabs/enter/cancel/empty/run
  and the queue property (events ordered by (time,
  priority, sequence) via a heap), including the
  delayfunc(0) "let other threads run" hack, premature
  delayfunc returns restarting the wait, and exceptions
  from actions leaving the queue well-defined.

  Documented adaptations:
  - Actions are plain procedures taking a single Pointer
    argument (CPython: callable plus argument tuple and
    kwargs). Pass a record/class pointer for multiple
    arguments; kwargs are not supported.
  - Times are Double seconds (CPython allows any consistent
    comparable numeric type).
  - The default time function is a millisecond monotonic
    clock and the default delay function is Sleep; custom
    time/delay functions are plain procedure pointers.
  - No internal lock: the port is single-threaded (actions
    and delay functions may reenter the same scheduler).
  - CPython's ValueError from cancel() maps to ESchedError
    with the same message text; run() returns 0 instead of
    None when the queue drains. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ESchedError = class(Exception);

  TSchedTimeFunc = function: Double;
  TSchedDelayFunc = procedure(Seconds: Double);
  TSchedAction = procedure(Arg: Pointer);

  TSchedEvent = record
    Time: Double;
    Priority: Integer;
    Sequence: Int64;
    Action: TSchedAction;
    Arg: Pointer;
  end;

  TSchedEventArray = array of TSchedEvent;

  TScheduler = class
  private
    FQueue: TSchedEventArray;
    FTimeFunc: TSchedTimeFunc;
    FDelayFunc: TSchedDelayFunc;
    FSequence: Int64;
    function EventLess(const A, B: TSchedEvent): Boolean;
    procedure SiftDown(Start: Integer);
    procedure HeapPush(const Ev: TSchedEvent);
    function HeapPop: TSchedEvent;
    procedure HeapRebuild;
    function CurrentTime: Double;
    procedure DoDelay(Seconds: Double);
  public
    constructor Create(TimeFunc: TSchedTimeFunc = nil;
      DelayFunc: TSchedDelayFunc = nil);
    function EnterAbs(ATime: Double; Priority: Integer;
      Action: TSchedAction; Arg: Pointer = nil): TSchedEvent;
    function Enter(Delay: Double; Priority: Integer;
      Action: TSchedAction; Arg: Pointer = nil): TSchedEvent;
    procedure Cancel(const Ev: TSchedEvent);
    function Empty: Boolean;
    function Run(Blocking: Boolean = True): Double;
    function QueueList: TSchedEventArray;
  end;

implementation

function DefaultTimeFunc: Double;
begin
  Result := Double(GetTickCount64) / 1000.0;
end;

procedure DefaultDelayFunc(Seconds: Double);
begin
  if Seconds > 0 then
    Sleep(Cardinal(Trunc(Seconds * 1000.0)))
  else
    Sleep(0);
end;

constructor TScheduler.Create(TimeFunc: TSchedTimeFunc;
  DelayFunc: TSchedDelayFunc);
begin
  inherited Create;
  FQueue := nil;
  FTimeFunc := TimeFunc;
  FDelayFunc := DelayFunc;
  FSequence := 0;
end;

function TScheduler.CurrentTime: Double;
begin
  if Assigned(FTimeFunc) then
    Result := FTimeFunc()
  else
    Result := DefaultTimeFunc;
end;

procedure TScheduler.DoDelay(Seconds: Double);
begin
  if Assigned(FDelayFunc) then
    FDelayFunc(Seconds)
  else
    DefaultDelayFunc(Seconds);
end;

function TScheduler.EventLess(const A, B: TSchedEvent): Boolean;
begin
  if A.Time <> B.Time then
    Exit(A.Time < B.Time);
  if A.Priority <> B.Priority then
    Exit(A.Priority < B.Priority);
  Result := A.Sequence < B.Sequence;
end;

procedure TScheduler.HeapPush(const Ev: TSchedEvent);
var
  I, Parent: Integer;
  Tmp: TSchedEvent;
begin
  SetLength(FQueue, Length(FQueue) + 1);
  I := High(FQueue);
  FQueue[I] := Ev;
  while I > 0 do
  begin
    Parent := (I - 1) div 2;
    if not EventLess(FQueue[I], FQueue[Parent]) then
      Break;
    Tmp := FQueue[I];
    FQueue[I] := FQueue[Parent];
    FQueue[Parent] := Tmp;
    I := Parent;
  end;
end;

procedure TScheduler.SiftDown(Start: Integer);
var
  I, Child, Smallest: Integer;
  Tmp: TSchedEvent;
begin
  I := Start;
  while True do
  begin
    Smallest := I;
    Child := I * 2 + 1;
    if (Child < Length(FQueue)) and
      EventLess(FQueue[Child], FQueue[Smallest]) then
      Smallest := Child;
    Inc(Child);
    if (Child < Length(FQueue)) and
      EventLess(FQueue[Child], FQueue[Smallest]) then
      Smallest := Child;
    if Smallest = I then
      Break;
    Tmp := FQueue[I];
    FQueue[I] := FQueue[Smallest];
    FQueue[Smallest] := Tmp;
    I := Smallest;
  end;
end;

function TScheduler.HeapPop: TSchedEvent;
begin
  Result := FQueue[0];
  if Length(FQueue) = 1 then
  begin
    SetLength(FQueue, 0);
    Exit;
  end;
  FQueue[0] := FQueue[High(FQueue)];
  SetLength(FQueue, Length(FQueue) - 1);
  SiftDown(0);
end;

procedure TScheduler.HeapRebuild;
var
  I: Integer;
begin
  for I := (Length(FQueue) div 2) - 1 downto 0 do
    SiftDown(I);
end;

function TScheduler.EnterAbs(ATime: Double;
  Priority: Integer; Action: TSchedAction;
  Arg: Pointer): TSchedEvent;
begin
  Result.Time := ATime;
  Result.Priority := Priority;
  Result.Sequence := FSequence;
  Inc(FSequence);
  Result.Action := Action;
  Result.Arg := Arg;
  HeapPush(Result);
end;

function TScheduler.Enter(Delay: Double;
  Priority: Integer; Action: TSchedAction;
  Arg: Pointer): TSchedEvent;
begin
  Result := EnterAbs(CurrentTime + Delay, Priority, Action,
    Arg);
end;

function SameEvent(const A, B: TSchedEvent): Boolean;
begin
  Result := (A.Time = B.Time) and
    (A.Priority = B.Priority) and
    (A.Sequence = B.Sequence) and
    (A.Action = B.Action) and (A.Arg = B.Arg);
end;

procedure TScheduler.Cancel(const Ev: TSchedEvent);
var
  I: Integer;
begin
  for I := 0 to High(FQueue) do
    if SameEvent(FQueue[I], Ev) then
    begin
      if I < High(FQueue) then
        Move(FQueue[I + 1], FQueue[I],
          (Length(FQueue) - I - 1) * SizeOf(TSchedEvent));
      SetLength(FQueue, Length(FQueue) - 1);
      HeapRebuild;
      Exit;
    end;
  raise ESchedError.Create('list.remove(x): x not in list');
end;

function TScheduler.Empty: Boolean;
begin
  Result := Length(FQueue) = 0;
end;

function TScheduler.Run(Blocking: Boolean): Double;
var
  Ev: TSchedEvent;
  Now: Double;
  Delayed: Boolean;
begin
  Result := 0;
  while True do
  begin
    if Length(FQueue) = 0 then
      Break;
    Ev := FQueue[0];
    Now := CurrentTime;
    if Ev.Time > Now then
      Delayed := True
    else
    begin
      Delayed := False;
      HeapPop;
    end;
    if Delayed then
    begin
      if not Blocking then
        Exit(Ev.Time - Now);
      DoDelay(Ev.Time - Now);
    end
    else
    begin
      Ev.Action(Ev.Arg);
      DoDelay(0);
    end;
  end;
end;

function TScheduler.QueueList: TSchedEventArray;
var
  CopyQ: TSchedEventArray;
  I, J: Integer;
  Tmp: TSchedEvent;
begin
  CopyQ := Copy(FQueue);
  { heap-pop order from the copy = sorted order; do it
    by repeatedly extracting the minimum }
  Result := nil;
  while Length(CopyQ) > 0 do
  begin
    { find minimum index }
    I := 0;
    for J := 1 to High(CopyQ) do
      if EventLess(CopyQ[J], CopyQ[I]) then
        I := J;
    Tmp := CopyQ[I];
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Tmp;
    if I < High(CopyQ) then
      Move(CopyQ[I + 1], CopyQ[I],
        (Length(CopyQ) - I - 1) * SizeOf(TSchedEvent));
    SetLength(CopyQ, Length(CopyQ) - 1);
  end;
end;

end.
