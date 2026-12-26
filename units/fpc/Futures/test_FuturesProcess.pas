program test_FuturesProcess;

{ The operations of src/futures_process_goldens.py on process pools, with
  the results of CPython 3.12.13. On Windows only those with the start
  method "spawn" run. The program starts itself with "part" and a number
  for each quarter of them, and a number alone runs one case. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, BaseUnix, {$ELSE} Windows, {$ENDIF}
  SysUtils, Process, PyTypes, Json, StringX, Threading, Futures,
  Multiprocessing,
  FuturesProcess, TestKit;

{$I process_goldens.inc}

var
  Started: TJsonValue;

{ ---- what runs in the processes ---- }

function Sq(const Args, Kwargs: TJsonValue): TJsonValue;
begin
  Result := Json.JsonInt(Args.Items[0].IntValue * Args.Items[0].IntValue);
end;

function DivOf(const Args, Kwargs: TJsonValue): TJsonValue;
var
  A, B, Q: Int64;
begin
  A := Args.Items[0].IntValue;
  B := Args.Items[1].IntValue;
  if B = 0 then
    raise EThreadingError.CreatePy('ZeroDivisionError',
      'integer division or modulo by zero');
  Q := A div B;
  if (A mod B <> 0) and ((A < 0) <> (B < 0)) then
    Dec(Q);
  Result := Json.JsonInt(Q);
end;

function Echo(const Args, Kwargs: TJsonValue): TJsonValue;
begin
  Result := Json.JsonArray([Args, Kwargs]);
end;

function Fail(const Args, Kwargs: TJsonValue): TJsonValue;
var
  Text: string;
begin
  Result := Json.JsonNull;
  Text := Args.Items[1].StringValue;
  { str() of a KeyError is the repr() of the key }
  if Args.Items[0].StringValue = 'KeyError' then
    Text := StringX.PythonReprStr(Text);
  raise EThreadingError.CreatePy(Args.Items[0].StringValue, Text);
end;

function Slow(const Args, Kwargs: TJsonValue): TJsonValue;
begin
  Sleep(1000);
  Result := Args.Items[0];
end;

function Die(const Args, Kwargs: TJsonValue): TJsonValue;
begin
  Result := Json.JsonNull;
  {$IFDEF UNIX}
  fpExit(3);
  {$ELSE}
  TerminateProcess(GetCurrentProcess, 3);
  {$ENDIF}
end;

function PidOf(const Args, Kwargs: TJsonValue): TJsonValue;
begin
  Result := Json.JsonInt(GetProcessID);
end;

function GetInit(const Args, Kwargs: TJsonValue): TJsonValue;
begin
  Result := Started;
end;

procedure Init(const InitArgs: TJsonValue);
begin
  Started := InitArgs;
end;

procedure BadInit(const InitArgs: TJsonValue);
begin
  raise EThreadingError.CreatePy('ValueError', 'no start');
end;

{ this one has no name }
function Unnamed(const Args, Kwargs: TJsonValue): TJsonValue;
begin
  Result := Json.JsonInt(5);
end;

function FunctionOf(const Name: string): TFutProcFn;
begin
  case Name of
    'sq': Result := @Sq;
    'div': Result := @DivOf;
    'echo': Result := @Echo;
    'fail': Result := @Fail;
    'slow': Result := @Slow;
    'die': Result := @Die;
    'pid': Result := @PidOf;
  else
    Result := @GetInit;
  end;
end;

procedure RegisterAll;
const
  NAMES: array[0..7] of string = ('sq', 'div', 'echo', 'fail', 'slow',
    'die', 'pid', 'getinit');
var
  Name: string;
begin
  for Name in NAMES do
    FuturesProcess.FutRegister(Name, FunctionOf(Name));
  FuturesProcess.FutRegister('init', @Init);
  FuturesProcess.FutRegister('badinit', @BadInit);
end;

{ ---- the operations ---- }

type
  TSession = class
  private
    FContext: TMpContext;
    FPoolNames, FFutureNames: TStringArray;
    FPools: array of TProcessPoolExecutor;
    FFutures: array of TFuture;
    function Pool(const Name: string): TProcessPoolExecutor;
    function Future(const Name: string): TFuture;
    procedure AddFuture(const Name: string; F: TFuture);
    procedure AddPool(const Op: TJsonValue);
    function MapAll(const Op: TJsonValue): string;
    function Pids(const Op: TJsonValue): string;
    function Perform(const Op: TJsonValue; out Text: string): Boolean;
  public
    destructor Destroy; override;
    function Run(const Source: TJsonValue): string;
  end;

{ the lists with the key "t" are tuples }
function Value(const V: TJsonValue): TJsonValue;
var
  I: Integer;
begin
  Result := V;
  if (V.Kind = jkObject) and (Length(V.Keys) = 1) and (V.Keys[0] = 't') then
    Exit(StringX.PyTuple(Value(V.Values[0]).Items));
  SetLength(Result.Items, Length(V.Items));
  for I := 0 to High(V.Items) do
    Result.Items[I] := Value(V.Items[I]);
  SetLength(Result.Values, Length(V.Values));
  for I := 0 to High(V.Values) do
    Result.Values[I] := Value(V.Values[I]);
end;

function BoolText(B: Boolean): string;
begin
  Result := BoolToStr(B, 'True', 'False');
end;

function ErrorText(E: Exception): string;
begin
  Result := Multiprocessing.MpExcName(E) + ':' + E.Message;
end;

function IndexOf(const Names: TStringArray; const Name: string): Integer;
begin
  for Result := 0 to High(Names) do
    if Names[Result] = Name then
      Exit;
  Result := -1;
end;

destructor TSession.Destroy;
var
  P: TProcessPoolExecutor;
begin
  for P in FPools do
    P.Free;
  inherited Destroy;
end;

function TSession.Pool(const Name: string): TProcessPoolExecutor;
begin
  Result := FPools[IndexOf(FPoolNames, Name)];
end;

function TSession.Future(const Name: string): TFuture;
begin
  Result := FFutures[IndexOf(FFutureNames, Name)];
end;

procedure TSession.AddFuture(const Name: string; F: TFuture);
begin
  SetLength(FFutureNames, Length(FFutureNames) + 1);
  SetLength(FFutures, Length(FFutures) + 1);
  FFutureNames[High(FFutureNames)] := Name;
  FFutures[High(FFutures)] := F;
end;

procedure TSession.AddPool(const Op: TJsonValue);
var
  P: TProcessPoolExecutor;
  Start: TFutProcInitializer;
  Args: TJsonValue;
  Tasks: Integer;
begin
  Start := nil;
  Args := StringX.PyTuple([]);
  Tasks := FUT_DEFAULT_WORKERS;
  if Length(Op.Items) > 3 then
  begin
    if Op.Items[3].StringValue = 'init' then
      Start := @Init
    else if Op.Items[3].StringValue = 'badinit' then
      Start := @BadInit;
    Args := StringX.PyTuple(Value(Op.Items[4]).Items);
  end;
  if Length(Op.Items) > 5 then
    Tasks := Op.Items[5].IntValue;
  P := TProcessPoolExecutor.Create(Op.Items[2].IntValue, FContext, Start,
    Args, Tasks);
  SetLength(FPoolNames, Length(FPoolNames) + 1);
  SetLength(FPools, Length(FPools) + 1);
  FPoolNames[High(FPoolNames)] := Op.Items[1].StringValue;
  FPools[High(FPools)] := P;
end;

function TSession.MapAll(const Op: TJsonValue): string;
var
  It: TFutMapIterator;
  V: TJsonValue;
  Chunk: Integer;
  Mark: string;
begin
  Chunk := 1;
  if Length(Op.Items) > 4 then
    Chunk := Op.Items[4].IntValue;
  It := Pool(Op.Items[1].StringValue).Map(
    FunctionOf(Op.Items[2].StringValue), Value(Op.Items[3]).Items, FUT_NONE,
    Chunk);
  Result := '';
  Mark := '';
  try
    try
      while It.Next(V) do
      begin
        Result := Result + Mark + StringX.PythonReprOf(V);
        Mark := ', ';
      end;
    except
      on E: Exception do
        Result := Result + Mark + ErrorText(E);
    end;
  finally
    It.Free;
  end;
end;

function TSession.Pids(const Op: TJsonValue): string;
var
  Seen: TStringArray;
  I: Integer;
  Text: string;
begin
  Seen := nil;
  Result := '';
  for I := 1 to Op.Items[2].IntValue do
  begin
    Text := IntToStr(Pool(Op.Items[1].StringValue).Submit(@PidOf, []).
      GetResult.IntValue);
    if IndexOf(Seen, Text) < 0 then
    begin
      SetLength(Seen, Length(Seen) + 1);
      Seen[High(Seen)] := Text;
    end;
    if I > 1 then
      Result := Result + ' ';
    Result := Result + IntToStr(IndexOf(Seen, Text));
  end;
end;

function TSession.Perform(const Op: TJsonValue; out Text: string): Boolean;
var
  F: TFuture;
  Fs: TFutureArray;
  Done: TFutDoneAndNotDone;
  X: TFutExc;
  Kwargs: TJsonValue;
  Timeout: Double;
  Name: string;
  I: Integer;
begin
  Text := '';
  Result := True;
  Name := '';
  if Op.Items[1].Kind = jkString then
    Name := Op.Items[1].StringValue;
  case Op.Items[0].StringValue of
    'pool':
      begin
        AddPool(Op);
        Result := False;
      end;
    'submit':
      begin
        Kwargs := Json.JsonObject(nil, []);
        if Length(Op.Items) > 5 then
          Kwargs := Value(Op.Items[5]);
        AddFuture(Name, Pool(Op.Items[2].StringValue).Submit(
          FunctionOf(Op.Items[3].StringValue),
          StringX.PyTuple(Value(Op.Items[4]).Items), Kwargs));
        Result := False;
      end;
    'result':
      begin
        Timeout := FUT_NONE;
        if Length(Op.Items) > 2 then
          Timeout := Op.Items[2].NumberValue;
        Text := StringX.PythonReprOf(Future(Name).GetResult(Timeout));
      end;
    'exception':
      begin
        X := Future(Name).GetException;
        Result := X.Present;
        Text := X.PyType + ':' + X.Message;
      end;
    'state':
      begin
        F := Future(Name);
        Text := BoolText(F.Cancelled) + ' ' + BoolText(F.Running) + ' ' +
          BoolText(F.Done);
      end;
    'cancel': Text := BoolText(Future(Name).Cancel);
    'wait':
      begin
        Fs := nil;
        SetLength(Fs, High(Op.Items));
        for I := 1 to High(Op.Items) do
          Fs[I - 1] := Future(Op.Items[I].StringValue);
        Done := Futures.FuturesWait(Fs);
        Text := Format('%d %d', [Length(Done.Done), Length(Done.NotDone)]);
      end;
    'sleep':
      begin
        Sleep(Round(Op.Items[1].NumberValue * 1000));
        Result := False;
      end;
    'map': Text := MapAll(Op);
    'pids': Text := Pids(Op);
    'shutdown':
      begin
        Pool(Name).Shutdown((Length(Op.Items) < 3) or Op.Items[2].BoolValue,
          (Length(Op.Items) > 3) and Op.Items[3].BoolValue);
        Result := False;
      end;
  end;
end;

function TSession.Run(const Source: TJsonValue): string;
var
  I: Integer;
  Text, Mark: string;
  Shown: Boolean;
begin
  FContext := Multiprocessing.MpGetContext(Source.Items[0].StringValue);
  Result := '';
  Mark := '';
  for I := 1 to High(Source.Items) do
  begin
    try
      Shown := Perform(Source.Items[I], Text);
    except
      on E: Exception do
      begin
        Shown := True;
        Text := 'E:' + ErrorText(E);
      end;
    end;
    if Shown then
    begin
      Result := Result + Mark + Text;
      Mark := #10;
    end;
  end;
end;

const
  PARTS = 4;

procedure RunCases;
var
  I: Integer;
  Source: TJsonValue;
  Session: TSession;
begin
  for I := 0 to High(CASES) do
  begin
    if (ParamCount = 1) and (ParamStr(1) <> IntToStr(I)) then
      Continue;
    if (ParamCount = 2) and (ParamStr(2) <> IntToStr(I mod PARTS)) then
      Continue;
    Source := Json.JsonParse(CASES[I].C);
    {$IFNDEF UNIX}
    if Source.Items[0].StringValue = 'fork' then
      Continue;
    {$ENDIF}
    Session := TSession.Create;
    try
      TestKit.CheckStr(CASES[I].R, Session.Run(Source),
        IntToStr(I) + ' ' + CASES[I].C);
    finally
      Session.Free;
    end;
  end;
end;

{ all cases, in processes that run at the same time }
procedure RunParts;
var
  Running: array[0..PARTS - 1] of TProcess;
  I: Integer;
begin
  for I := 0 to PARTS - 1 do
  begin
    Running[I] := TProcess.Create(nil);
    Running[I].Executable := ParamStr(0);
    Running[I].Parameters.Add('part');
    Running[I].Parameters.Add(IntToStr(I));
    Running[I].Execute;
  end;
  for I := 0 to PARTS - 1 do
  begin
    Running[I].WaitOnExit;
    TestKit.CheckInt(0, Running[I].ExitCode, 'part ' + IntToStr(I));
    Running[I].Free;
  end;
end;

type
  TCounter = class
    Count: Integer;
    procedure Done(F: TFuture);
    function Hold(const Args, Kwargs: TJsonValue): TJsonValue;
  end;

procedure TCounter.Done(F: TFuture);
begin
  InterLockedIncrement(Count);
end;

function TCounter.Hold(const Args, Kwargs: TJsonValue): TJsonValue;
begin
  Sleep(500);
  Result := Args.Items[0];
end;

{ what only the port has }
procedure TestPort;
var
  P: TProcessPoolExecutor;
  F: TFuture;
  C: TCounter;
  Threads: TThreadPoolExecutor;
  I: Integer;
begin
  { a function that has no name for the new process }
  P := TProcessPoolExecutor.Create(1, Multiprocessing.MpGetContext('spawn'));
  try
    F := P.Submit(@Unnamed, []);
    TestKit.CheckStr('PicklingError', F.GetException.PyType,
      'a function without a name');
    TestKit.CheckInt(9, P.Submit(@Sq, [Json.JsonInt(3)]).GetResult.IntValue,
      'the pool goes on');
  finally
    P.Free;
  end;
  C := TCounter.Create;
  P := TProcessPoolExecutor.Create(2);
  try
    for I := 1 to 50 do
    begin
      F := P.Submit(@Sq, [Json.JsonInt(I)]);
      F.AddDoneCallback(@C.Done);
    end;
  finally
    { waits for all }
    P.Free;
  end;
  TestKit.CheckInt(50, C.Count, 'callbacks');
  { processes that are forked while a pool of threads is at work }
  Threads := TThreadPoolExecutor.Create(1);
  F := Threads.Submit(@C.Hold, [Json.JsonInt(4)]);
  P := TProcessPoolExecutor.Create(1);
  TestKit.CheckInt(4, P.Submit(@Sq, [Json.JsonInt(2)]).GetResult.IntValue,
    'a process beside threads');
  P.Free;
  TestKit.CheckInt(4, F.GetResult.IntValue, 'the thread goes on');
  Threads.Free;
  C.Free;
  P := TProcessPoolExecutor.Create;
  TestKit.CheckInt(Multiprocessing.MpCpuCount, P.MaxWorkers,
    'the default number of processes');
  P.Free;
  { a pool that is not freed ends with the program, after its work }
  P := TProcessPoolExecutor.Create(1);
  P.Submit(@Slow, [Json.JsonInt(1)]);
end;

begin
  RegisterAll;
  Multiprocessing.MpFreezeSupport;
  if ParamCount = 0 then
  begin
    RunParts;
    TestPort;
  end
  else
    RunCases;
  Halt(TestKit.TestFinish);
end.
