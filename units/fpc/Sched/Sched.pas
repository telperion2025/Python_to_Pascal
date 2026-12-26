unit Sched;

{ Sched - Pascal port of Python's sched module.
  Ported from CPython 3.12 Lib/sched.py: the scheduler class
  transliterates __init__/enterabs/enter/cancel/empty/run and the queue
  property (events ordered by (time, priority, sequence) via a heap),
  including the RLock every operation takes (a recursive critical
  section here, released around actions and delays as in CPython), the
  delayfunc(0) "let other threads run" hack, premature delayfunc
  returns restarting the wait, and exceptions from actions or delay
  functions propagating with the queue left well-defined. Checked
  against goldens recorded from CPython 3.12.13 with scripted clocks
  (src/sched_goldens.py).

  Documented adaptations:
  - Actions take a single Pointer argument (CPython: a callable with an
    argument tuple and kwargs). Pass a record/class pointer for several
    arguments; kwargs are not supported. Actions, time functions and
    delay functions can be plain procedures or methods (of object).
  - Times are Double seconds (CPython accepts any consistently
    comparable numbers; ints stay ints there).
  - The default time function is a millisecond monotonic clock and the
    default delay function is Sleep.
  - Events are records, so cancel() finds an event by value: by its
    sequence number, which is unique per scheduler, plus its other
    fields (a NaN time matches itself, as the identical object does in
    CPython).
  - CPython's ValueError from cancel() is ESchedError with the same
    message; run() returns 0 where CPython returns None (a deadline from
    run(blocking=False) is always > 0). }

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
  TSchedTimeMethod = function: Double of object;
  TSchedDelayMethod = procedure(Seconds: Double) of object;
  TSchedActionMethod = procedure(Arg: Pointer) of object;

  TSchedEvent = record
    Time: Double;
    Priority: Integer;
    Sequence: Int64;
    Action: TSchedAction;          { nil when ActionMethod is used }
    ActionMethod: TSchedActionMethod;
    Arg: Pointer;
  end;

  TSchedEventArray = array of TSchedEvent;

  TScheduler = class
  private
    FQueue: TSchedEventArray;
    FTimeFunc: TSchedTimeFunc;
    FDelayFunc: TSchedDelayFunc;
    FTimeMethod: TSchedTimeMethod;
    FDelayMethod: TSchedDelayMethod;
    FSequence: Int64;
    FLock: TRTLCriticalSection;
    function DoEnterAbs(ATime: Double; Priority: Integer;
      Action: TSchedAction; ActionMethod: TSchedActionMethod;
      Arg: Pointer): TSchedEvent;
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
    constructor CreateM(TimeMethod: TSchedTimeMethod;
      DelayMethod: TSchedDelayMethod);
    destructor Destroy; override;
    function EnterAbs(ATime: Double; Priority: Integer;
      Action: TSchedAction; Arg: Pointer = nil): TSchedEvent; overload;
    function EnterAbs(ATime: Double; Priority: Integer;
      Action: TSchedActionMethod; Arg: Pointer = nil): TSchedEvent; overload;
    function Enter(Delay: Double; Priority: Integer;
      Action: TSchedAction; Arg: Pointer = nil): TSchedEvent; overload;
    function Enter(Delay: Double; Priority: Integer;
      Action: TSchedActionMethod; Arg: Pointer = nil): TSchedEvent; overload;
    procedure Cancel(const Ev: TSchedEvent);
    function Empty: Boolean;
    function Run(Blocking: Boolean = True): Double;
    function QueueList: TSchedEventArray;
  end;

implementation

function DefaultTimeFunc: Double;
begin
  { seconds since the computer was started; only differences matter }
  Result := Double(GetTickCount64) / 1000.0;
end;

procedure DefaultDelayFunc(Seconds: Double);
begin
  if Seconds > 0 then
    Sleep(Cardinal(Trunc(Seconds * 1000.0)))
  else
    { a pause of 0 gives the other threads a turn }
    Sleep(0);
end;

constructor TScheduler.Create(TimeFunc: TSchedTimeFunc;
  DelayFunc: TSchedDelayFunc);
begin
  inherited Create;
  FQueue := nil;
  FTimeFunc := TimeFunc;
  FDelayFunc := DelayFunc;
  { the functions are used unless there are methods }
  FTimeMethod := nil;
  FDelayMethod := nil;
  FSequence := 0;
  InitCriticalSection(FLock);
end;

constructor TScheduler.CreateM(TimeMethod: TSchedTimeMethod;
  DelayMethod: TSchedDelayMethod);
begin
  { the queue and the lock are set up in the same way }
  Create(nil, nil);
  FTimeMethod := TimeMethod;
  FDelayMethod := DelayMethod;
end;

destructor TScheduler.Destroy;
begin
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

function TScheduler.CurrentTime: Double;
begin
  { a method comes first, then a function, then the default }
  if Assigned(FTimeMethod) then
    Result := FTimeMethod()
  else if Assigned(FTimeFunc) then
    Result := FTimeFunc()
  else
    Result := DefaultTimeFunc;
end;

procedure TScheduler.DoDelay(Seconds: Double);
begin
  if Assigned(FDelayMethod) then
    FDelayMethod(Seconds)
  else if Assigned(FDelayFunc) then
    FDelayFunc(Seconds)
  else
    DefaultDelayFunc(Seconds);
end;

function TScheduler.EventLess(const A, B: TSchedEvent): Boolean;
begin
  { the time, then the priority; the number keeps the order of entering }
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
  { put it at the end and let it move up }
  SetLength(FQueue, Length(FQueue) + 1);
  I := High(FQueue);
  FQueue[I] := Ev;
  while I > 0 do
  begin
    Parent := (I - 1) div 2;
    { the parent is not later: the heap is in order again }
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
    { find the earliest of the event and its two children }
    Smallest := I;
    Child := I * 2 + 1;
    if (Child < Length(FQueue)) and
      EventLess(FQueue[Child], FQueue[Smallest]) then
      Smallest := Child;
    Inc(Child);
    if (Child < Length(FQueue)) and
      EventLess(FQueue[Child], FQueue[Smallest]) then
      Smallest := Child;
    { it is earlier than both: done }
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
  { the event at the top is the next one }
  Result := FQueue[0];
  if Length(FQueue) = 1 then
  begin
    SetLength(FQueue, 0);
    Exit;
  end;
  { the last one takes the free place and moves down }
  FQueue[0] := FQueue[High(FQueue)];
  SetLength(FQueue, Length(FQueue) - 1);
  SiftDown(0);
end;

procedure TScheduler.HeapRebuild;
var
  I: Integer;
begin
  { every event that has children, from the bottom up }
  for I := (Length(FQueue) div 2) - 1 downto 0 do
    SiftDown(I);
end;

function TScheduler.DoEnterAbs(ATime: Double; Priority: Integer;
  Action: TSchedAction; ActionMethod: TSchedActionMethod;
  Arg: Pointer): TSchedEvent;
begin
  { another thread may run the scheduler at the same time }
  EnterCriticalSection(FLock);
  try
    Result.Time := ATime;
    Result.Priority := Priority;
    { the number makes each event different from all others }
    Result.Sequence := FSequence;
    Inc(FSequence);
    Result.Action := Action;
    Result.ActionMethod := ActionMethod;
    Result.Arg := Arg;
    HeapPush(Result);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TScheduler.EnterAbs(ATime: Double;
  Priority: Integer; Action: TSchedAction;
  Arg: Pointer): TSchedEvent;
begin
  Result := DoEnterAbs(ATime, Priority, Action, nil, Arg);
end;

function TScheduler.EnterAbs(ATime: Double;
  Priority: Integer; Action: TSchedActionMethod;
  Arg: Pointer): TSchedEvent;
begin
  Result := DoEnterAbs(ATime, Priority, nil, Action, Arg);
end;

function TScheduler.Enter(Delay: Double;
  Priority: Integer; Action: TSchedAction;
  Arg: Pointer): TSchedEvent;
begin
  { a delay counts from now }
  Result := EnterAbs(CurrentTime + Delay, Priority, Action,
    Arg);
end;

function TScheduler.Enter(Delay: Double;
  Priority: Integer; Action: TSchedActionMethod;
  Arg: Pointer): TSchedEvent;
begin
  Result := EnterAbs(CurrentTime + Delay, Priority, Action,
    Arg);
end;

function SameEvent(const A, B: TSchedEvent): Boolean;
begin
  { the time is compared bit for bit, so a NaN time matches the event
    it came from (CPython finds the identical object) }
  Result := (CompareByte(A.Time, B.Time, SizeOf(Double)) = 0) and
    (A.Priority = B.Priority) and
    (A.Sequence = B.Sequence) and
    (A.Action = B.Action) and
    (TMethod(A.ActionMethod).Code = TMethod(B.ActionMethod).Code) and
    (TMethod(A.ActionMethod).Data = TMethod(B.ActionMethod).Data) and
    (A.Arg = B.Arg);
end;

procedure TScheduler.Cancel(const Ev: TSchedEvent);
var
  I: Integer;
begin
  EnterCriticalSection(FLock);
  try
    for I := 0 to High(FQueue) do
      if SameEvent(FQueue[I], Ev) then
      begin
        { close the gap; the heap must be put in order again after that }
        if I < High(FQueue) then
          Move(FQueue[I + 1], FQueue[I],
            (Length(FQueue) - I - 1) * SizeOf(TSchedEvent));
        SetLength(FQueue, Length(FQueue) - 1);
        HeapRebuild;
        Exit;
      end;
    { the message of Python's ValueError }
    raise ESchedError.Create('list.remove(x): x not in list');
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TScheduler.Empty: Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := Length(FQueue) = 0;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TScheduler.Run(Blocking: Boolean): Double;
var
  Ev: TSchedEvent;
  Now: Double;
  Delayed: Boolean;
begin
  { 0 stands for None: no events left }
  Result := 0;
  while True do
  begin
    { the lock is not held while waiting or while an action runs }
    EnterCriticalSection(FLock);
    try
      if Length(FQueue) = 0 then
        Break;
      { look first; the event stays in the queue when it is not due yet }
      Ev := FQueue[0];
      Now := CurrentTime;
      if Ev.Time > Now then
        Delayed := True
      else
      begin
        Delayed := False;
        HeapPop;
      end;
    finally
      LeaveCriticalSection(FLock);
    end;
    if Delayed then
    begin
      { tell the caller how long to wait }
      if not Blocking then
        Exit(Ev.Time - Now);
      { the queue may have changed after the pause, so look again }
      DoDelay(Ev.Time - Now);
    end
    else
    begin
      if Assigned(Ev.ActionMethod) then
        Ev.ActionMethod(Ev.Arg)
      else
        Ev.Action(Ev.Arg);
      DoDelay(0);  { Let other threads run }
    end;
  end;
end;

function TScheduler.QueueList: TSchedEventArray;
var
  CopyQ: TSchedEventArray;
  I, J: Integer;
  Tmp: TSchedEvent;
begin
  EnterCriticalSection(FLock);
  try
    { work with a copy, so that the scheduler can go on }
    CopyQ := Copy(FQueue);
  finally
    LeaveCriticalSection(FLock);
  end;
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
