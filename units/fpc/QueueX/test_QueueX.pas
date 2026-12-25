program test_QueueX;

{ After Lib/test/test_queue.py of CPython 3.12. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyErrors, TestKit, QueueX;

type
  TIntQueue = specialize TPyQueue<Integer>;
  TIntLifo = specialize TPyLifoQueue<Integer>;
  TIntPriority = specialize TPyPriorityQueue<Integer>;
  TTextQueue = specialize TPySimpleQueue<string>;
  TTasks = specialize TPyPrioritized<string>;

  { Takes numbers until it gets 0, and adds them up }
  TWorker = class(TThread)
  private
    FSource: TIntQueue;
  protected
    procedure Execute; override;
  public
    Sum: Int64;
    constructor Create(ASource: TIntQueue);
  end;

  { Puts one number, and waits for room if it must }
  TProducer = class(TThread)
  private
    FTarget: TIntQueue;
    FCount: Integer;
  protected
    procedure Execute; override;
  public
    constructor Create(ATarget: TIntQueue; ACount: Integer);
  end;

constructor TWorker.Create(ASource: TIntQueue);
begin
  FSource := ASource;
  inherited Create(False);
end;

procedure TWorker.Execute;
var
  V: Integer;
begin
  repeat
    V := FSource.Get;
    Sum := Sum + V;
    FSource.TaskDone;
  until V = 0;
end;

constructor TProducer.Create(ATarget: TIntQueue; ACount: Integer);
begin
  FTarget := ATarget;
  FCount := ACount;
  inherited Create(False);
end;

procedure TProducer.Execute;
var
  I: Integer;
begin
  for I := 1 to FCount do
    FTarget.Put(I);
end;

function Less(const A, B: Integer): Boolean;
begin
  Result := A < B;
end;

{ The error of Get (or, with IsPut, of Put) without room or items }
function Refusal(Q: TIntQueue; IsPut, Block: Boolean;
  Timeout: Double): string;
begin
  Result := '';
  try
    if IsPut then
      Q.Put(9, Block, Timeout)
    else
      Q.Get(Block, Timeout);
  except
    on E: EPyError do
      Result := E.PyName + ':' + E.Message;
  end;
end;

procedure TestOrder;
const
  cItems: array[0..2] of Integer = (111, 333, 222);
var
  Queues: array[0..2] of TIntQueue;
  Expected: array[0..2] of string;
  Got, Raised, Name: string;
  I, V, Round: Integer;
begin
  Queues[0] := TIntQueue.Create(3);
  Expected[0] := '111 333 222';
  Queues[1] := TIntLifo.Create(3);
  Expected[1] := '222 333 111';
  Queues[2] := TIntPriority.Create(@Less, 3);
  Expected[2] := '111 222 333';
  for I := 0 to 2 do
  begin
    Name := Queues[I].ClassName;
    for Round := 1 to 3 do
    begin
      Check(Queues[I].Empty, Name + ' starts empty');
      for V in cItems do
        Queues[I].Put(V);
      CheckInt(3, Queues[I].QSize, Name + ' size');
      Check(Queues[I].Full, Name + ' is full');
      CheckStr('Full:', Refusal(Queues[I], True, False, THR_NONE),
        Name + ' put without waiting');
      CheckStr('Full:', Refusal(Queues[I], True, True, 0.01),
        Name + ' put with a timeout');
      Got := '';
      while not Queues[I].Empty do
        Got := Trim(Got + ' ' + IntToStr(Queues[I].Get));
      CheckStr(Expected[I], Got, Name + ' order');
      CheckStr('Empty:', Refusal(Queues[I], False, False, THR_NONE),
        Name + ' get without waiting');
      CheckStr('Empty:', Refusal(Queues[I], False, True, 0.01),
        Name + ' get with a timeout');
      Check(not Queues[I].TryGet(V), Name + ' TryGet');
    end;
    CheckStr('ValueError:''timeout'' must be a non-negative number',
      Refusal(Queues[I], False, True, -1), Name + ' negative timeout');
    for V := 1 to 9 do
      Queues[I].TaskDone;
    Raised := '';
    try
      Queues[I].TaskDone;
    except
      on E: EPyValueError do
        Raised := E.Message;
    end;
    CheckStr('task_done() called too many times', Raised, Name);
    Queues[I].Join;
    Queues[I].Free;
  end;
end;

procedure TestPriorities;
var
  Q: TIntPriority;
  Tasks: TTasks;
  I, X, Previous, V: Integer;
  Sorted: Boolean;
  P: Double;
begin
  Q := TIntPriority.Create(@Less);
  X := 7;
  for I := 1 to 1000 do
  begin
    X := (X * 421 + 1663) mod 7875;
    Q.PutNowait(X);
    if I mod 5 = 0 then
      Q.GetNowait;
  end;
  Check(not Q.Full, 'no limit');
  Sorted := True;
  Previous := -1;
  while Q.TryGet(V) do
  begin
    Sorted := Sorted and (V >= Previous);
    Previous := V;
  end;
  Check(Sorted, 'the least first');
  Q.Free;

  Tasks := TTasks.Create;
  Tasks.Put(2, 'code');
  Tasks.Put(1, 'eat');
  Tasks.Put(2, 'test');
  Tasks.Put(3, 'sleep');
  CheckInt(4, Tasks.QSize, 'tasks');
  CheckStr('eat', Tasks.Get(P), 'first task');
  CheckNear(1, P, 'its priority');
  CheckStr('code', Tasks.Get(P), 'second task');
  CheckStr('test', Tasks.Get(P), 'equal priorities keep their order');
  CheckStr('sleep', Tasks.Get(P), 'last task');
  Check(Tasks.Empty and not Tasks.Full, 'all tasks done');
  Tasks.Free;
end;

procedure TestSimple;
var
  Q: TTextQueue;
  S, Raised: string;
  I: Integer;
begin
  Q := TTextQueue.Create;
  for I := 1 to 20 do
    Q.Put(IntToStr(I));
  CheckInt(20, Q.QSize, 'simple size');
  CheckStr('1', Q.Get, 'simple get');
  CheckStr('2', Q.GetNowait, 'simple get_nowait');
  I := 0;
  while Q.TryGet(S) do
    I := I + StrToInt(S);
  CheckInt(207, I, 'simple TryGet');
  Check(Q.Empty, 'simple empty');
  Raised := '';
  try
    Q.GetNowait;
  except
    on E: EQueueEmpty do
      Raised := E.PyName;
  end;
  CheckStr('Empty', Raised, 'simple Empty');
  Q.Free;
end;

procedure TestThreads;
var
  Q: TIntQueue;
  Workers: array[0..2] of TWorker;
  Producers: array[0..1] of TProducer;
  I: Integer;
  Sum: Int64;
begin
  { A queue with little room, so that both sides have to wait }
  Q := TIntQueue.Create(2);
  for I := 0 to 2 do
    Workers[I] := TWorker.Create(Q);
  for I := 0 to 1 do
    Producers[I] := TProducer.Create(Q, 1000);
  for I := 0 to 1 do
  begin
    Producers[I].WaitFor;
    Producers[I].Free;
  end;
  Q.Join;
  Check(Q.Empty, 'join waits for all tasks');
  for I := 0 to 2 do
    Q.Put(0);
  Sum := 0;
  for I := 0 to 2 do
  begin
    Workers[I].WaitFor;
    Sum := Sum + Workers[I].Sum;
    Workers[I].Free;
  end;
  CheckInt(2 * 500500, Sum, 'each item is taken once');
  Q.Free;
end;

begin
  TestOrder;
  TestPriorities;
  TestSimple;
  TestThreads;
  if TestFinish <> 0 then
    Halt(1);
end.
