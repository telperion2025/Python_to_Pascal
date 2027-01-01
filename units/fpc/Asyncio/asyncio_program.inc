{ The interpreter for the programs in asyncio_goldens.inc. It has the same
  statements as the class Program in src/asyncio_goldens.py. }

type
  { the clock jumps to the next timer }
  TVirtualLoop = class(TAsyncLoop)
  private
    FNow: Double;
  protected
    function SelectEvents(Timeout: Double; HasTimeout: Boolean):
      TSelectorReadyArray; override;
  public
    function Time: Double; override;
  end;

  { a statement for an object that does not exist }
  EMissing = class(Exception);

  TFlowKind = (flNext, flReturn, flReraise);

  TThing = record
    Name: string;
    Obj: TObject;          { a lock, queue, group, timeout or loop }
    Any: IAwaitable;       { a coroutine, future or task }
    Handle: IAsyncHandle;
    Callback: IAsyncCallable;
    Gen: IAsyncGenerator;
  end;

  TProgram = class
  private
    FProcs: TJsonValue;
    FThings: array of TThing;
    FOwned: TList;
    FVarNames: TStringArray;
    FVars: array of TJsonValue;
    FContextNames: TStringArray;
    FContextVars: array of TContextVar;
    FLines, FLate: TStringList;
    function Find(const Name: string): Integer;
    procedure Put(const Name: string; const T: TThing);
    procedure PutObj(const Name: string; Obj: TObject);
    procedure PutAny(const Name: string; const Any: IAwaitable);
    procedure PutHandle(const Name: string; const H: IAsyncHandle);
    function Get(const Name: string): TThing;
    function GetAny(const Name: string): IAwaitable;
    function GetFuture(const Name: string): IAsyncFuture;
    function ContextVar(const Name: string): TContextVar;
    procedure Log(const Text: string);
    procedure Show(const Out_: string; const V: TJsonValue);
    function ProcFn(const Args: TJsonValue): TJsonValue;
    function MakeCoro(const Proc: string): ICoroutine;
    function Block(const S: TJsonValue; out Value: TJsonValue): TFlowKind;
    function Statement(const S: TJsonValue; out Value: TJsonValue):
      TFlowKind;
    function TryBlock(const S: TJsonValue; out Value: TJsonValue):
      TFlowKind;
    function TimeoutBlock(const S: TJsonValue; out Value: TJsonValue):
      TFlowKind;
    function GroupBlock(const S: TJsonValue; out Value: TJsonValue):
      TFlowKind;
    function WithBlock(const S: TJsonValue; out Value: TJsonValue):
      TFlowKind;
    procedure NewObject(const S: TJsonValue);
    procedure Drop(const Name: string);
    function GenStatement(const S: TJsonValue; out Value: TJsonValue):
      TFlowKind;
    procedure DoWait(const S: TJsonValue);
    procedure DoCompleted(const S: TJsonValue);
    procedure DoRace(const S: TJsonValue);
    procedure DoUntil(const Name: string);
    procedure DoForever;
    procedure DoRun(const Proc: string);
    procedure ConditionWait(const S: TJsonValue);
    function CallMethod(const T: TThing; const Method: string;
      const Args: TJsonValue): string;
    function FutureMethod(const Fut: IAsyncFuture; const Method: string;
      const Args: TJsonValue): string;
    function QueueMethod(Q: TAsyncQueue; const Method: string;
      const Args: TJsonValue): string;
    procedure Warned(const Rec: TWarningRecord);
  public
    constructor Create(const Source: string);
    destructor Destroy; override;
    function Run: string;
  end;

  TScriptCall = class(TAsyncCallable)
  private
    FProgram: TProgram;
    FName: string;
    FBody: TJsonValue;
  public
    constructor Create(AProgram: TProgram; const Name: string;
      const Body: TJsonValue);
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

  TTraceHandler = class(TLogHandler)
  public
    procedure Emit(var Rec: TLogRecord); override;
  end;

var
  Current: TProgram;

function TVirtualLoop.Time: Double;
begin
  Result := FNow;
end;

function TVirtualLoop.SelectEvents(Timeout: Double; HasTimeout: Boolean):
  TSelectorReadyArray;
begin
  Result := inherited SelectEvents(0, True);
  if Result <> nil then
    Exit;
  if not HasTimeout then
    raise EPyRuntimeError.Create('deadlock');
  FNow := FNow + Timeout;
end;

function MakeLoop: TAsyncLoop;
begin
  Result := TVirtualLoop.Create;
end;

{ without the addresses and the places in the code }
function Clean(const Text: string): string;
const
  Created = ' created at ';
  Selector = 'Using selector: ';
var
  I, J: Integer;
  Lines: TStringList;
begin
  Result := Text;
  I := Pos(Created, Result);
  while I > 0 do
  begin
    I := I + Length(Created);
    J := I;
    while (J <= Length(Result)) and not (Result[J] in [' ', '>']) do
      Inc(J);
    { "created at (most recent call last)" has another meaning }
    if Result[I] <> '(' then
      Result := Copy(Result, 1, I - 1) + 'X' + Copy(Result, J, MaxInt);
    I := Pos(Created, Result, I);
  end;
  if Copy(Result, 7, Length(Selector)) = Selector then
    Result := 'DEBUG ' + Selector + 'X';
  Result := StringReplace(Result, '<TVirtualLoop ', '<Loop ', []);
  if Pos(#10'  File "', Result) > 0 then
  begin
    Lines := TStringList.Create;
    Lines.LineBreak := #10;
    Lines.Text := Result;
    for I := Lines.Count - 1 downto 0 do
      if Copy(Lines[I], 1, 8) = '  File "' then
        if Copy(Lines[I - 1], 1, 8) = '  File "' then
          Lines.Delete(I)
        else
          Lines[I] := '  ...';
    J := Ord(Result[Length(Result)]);
    Result := Lines.Text;
    if J <> 10 then
      SetLength(Result, Length(Result) - 1);
    Lines.Free;
  end;
  I := Pos(' at 0x', Result);
  while I > 0 do
  begin
    J := I + 6;
    while (J <= Length(Result)) and (Result[J] in ['0'..'9', 'a'..'f']) do
      Inc(J);
    Delete(Result, I + 6, J - I - 6);
    I := Pos(' at 0x', Result, I + 6);
  end;
end;

procedure TTraceHandler.Emit(var Rec: TLogRecord);
var
  Text: string;
begin
  Text := Rec.LevelName + ' ' + LogRecordGetMessage(Rec);
  if Rec.ExcInfo.Present and (Rec.ExcInfo.TypeName <> '') then
    Text := Text + ' | ' + Rec.ExcInfo.TypeName + ': ' +
      Rec.ExcInfo.Message;
  if (Pos('never retrieved', Text) > 0) or (Pos('destroyed but', Text) > 0)
    then
    Current.FLate.Add(Clean(Text))
  else
    Current.Log(Text);
end;

constructor TScriptCall.Create(AProgram: TProgram; const Name: string;
  const Body: TJsonValue);
begin
  inherited Create;
  FProgram := AProgram;
  FName := Name;
  FBody := Body;
end;

procedure TScriptCall.Invoke(const Fut: IAsyncFuture);
var
  V: TJsonValue;
begin
  FProgram.Block(FBody, V);
end;

function TScriptCall.Describe: string;
begin
  Result := FName + '()';
end;

{ ---- the objects of a program ---- }

constructor TProgram.Create(const Source: string);
begin
  inherited Create;
  FProcs := JsonParse(Source);
  FOwned := TList.Create;
  FLines := TStringList.Create;
  FLate := TStringList.Create;
  FLate.Sorted := False;
end;

destructor TProgram.Destroy;
var
  I: Integer;
begin
  for I := 0 to FOwned.Count - 1 do
    TObject(FOwned[I]).Free;
  FOwned.Free;
  FLines.Free;
  FLate.Free;
  for I := 0 to High(FContextVars) do
    FContextVars[I].Free;
  inherited Destroy;
end;

function CompareBytes(List: TStringList; A, B: Integer): Integer;
begin
  Result := CompareStr(List[A], List[B]);
end;

function TProgram.Run: string;
var
  V, Top: TJsonValue;
  I: Integer;
  Loop: TAsyncLoop;
begin
  Current := Self;
  AsyncTaskNameCounter := 0;
  LogGetLogger('asyncio').SetLevel(LOG_NOTSET);
  DefaultWarnings.SimpleFilter(waAlways);
  DefaultWarnings.OnShowWarning := @Warned;
  Top := JsonArray([]);
  for I := 0 to High(FProcs.Keys) do
    if FProcs.Keys[I] = 'top' then
      Top := FProcs.Values[I];
  if Top.Items = nil then
    DoRun('main')
  else
    Block(Top, V);
  I := Find('loop');
  Loop := nil;
  if I >= 0 then
    Loop := TAsyncLoop(FThings[I].Obj);
  FThings := nil;
  if Loop <> nil then
  begin
    if not Loop.IsClosed then
      Loop.Close;
    FOwned.Remove(Loop);
    Loop.Free;
  end;
  AsyncSetEventLoop(nil);
  DefaultWarnings.OnShowWarning := nil;
  FLate.CustomSort(@CompareBytes);
  Result := '';
  for I := 0 to FLines.Count - 1 do
    Result := Result + #10 + FLines[I];
  for I := 0 to FLate.Count - 1 do
    Result := Result + #10'late ' + FLate[I];
  Delete(Result, 1, 1);
end;

procedure TProgram.Warned(const Rec: TWarningRecord);
begin
  FLate.Add(Clean(CategoryDisplayName(Rec.Category) + ' ' + Rec.Message));
end;

procedure TProgram.Log(const Text: string);
var
  Loop: TAsyncLoop;
  Time: string;
begin
  Loop := AsyncRunningLoop;
  Time := '-';
  if Loop <> nil then
    Time := PythonFloatRepr(Loop.Time);
  FLines.Add(Time + ' ' + Clean(Text));
end;

function TProgram.Find(const Name: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FThings) do
    if FThings[I].Name = Name then
      Exit(I);
  Result := -1;
end;

procedure TProgram.Put(const Name: string; const T: TThing);
var
  I: Integer;
  Old: TThing;
begin
  I := Find(Name);
  if I < 0 then
  begin
    I := Length(FThings);
    SetLength(FThings, I + 1);
  end;
  { freeing the old one may log something }
  Old := FThings[I];
  FThings[I] := T;
  FThings[I].Name := Name;
  Old := Default(TThing);
end;

procedure TProgram.PutObj(const Name: string; Obj: TObject);
var
  T: TThing;
begin
  T := Default(TThing);
  T.Obj := Obj;
  FOwned.Add(Obj);
  Put(Name, T);
end;

procedure TProgram.PutAny(const Name: string; const Any: IAwaitable);
var
  T: TThing;
begin
  T := Default(TThing);
  T.Any := Any;
  Put(Name, T);
end;

procedure TProgram.PutHandle(const Name: string; const H: IAsyncHandle);
var
  T: TThing;
begin
  T := Default(TThing);
  T.Handle := H;
  Put(Name, T);
end;

function TProgram.Get(const Name: string): TThing;
var
  I: Integer;
begin
  I := Find(Name);
  if I < 0 then
    raise EMissing.Create(Name);
  Result := FThings[I];
end;

function TProgram.GetAny(const Name: string): IAwaitable;
begin
  Result := Get(Name).Any;
end;

function TProgram.GetFuture(const Name: string): IAsyncFuture;
begin
  Result := AsyncEnsureFuture(GetAny(Name));
end;

function TProgram.ContextVar(const Name: string): TContextVar;
var
  I: Integer;
begin
  for I := 0 to High(FContextNames) do
    if FContextNames[I] = Name then
      Exit(FContextVars[I]);
  Result := TContextVar.Create(Name);
  I := Length(FContextNames);
  SetLength(FContextNames, I + 1);
  SetLength(FContextVars, I + 1);
  FContextNames[I] := Name;
  FContextVars[I] := Result;
end;

{ keeps a result under a name, or logs it }
procedure TProgram.Show(const Out_: string; const V: TJsonValue);
begin
  if Out_ = '' then
    Log(AsyncValueRepr(V))
  else
    PutAny(Out_, nil);
end;

function TProgram.ProcFn(const Args: TJsonValue): TJsonValue;
begin
  if Block(JsonGet(FProcs, Args.Items[0].StringValue), Result) <> flReturn
    then
    Result := JsonNull;
end;

function TProgram.MakeCoro(const Proc: string): ICoroutine;
begin
  Result := Coro(@ProcFn, [Proc], Proc);
end;

{ ---- statements ---- }

function Num(const V: TJsonValue): Double;
begin
  Result := V.NumberValue;
  if V.Kind = jkNull then
    Result := ASYNC_NONE;
end;

{ argument I as a string, '' without one }
function Opt(const S: TJsonValue; I: Integer): string;
begin
  Result := '';
  if I <= High(S.Items) then
    Result := S.Items[I].StringValue;
end;

function BoolText(B: Boolean): string;
begin
  Result := 'False';
  if B then
    Result := 'True';
end;

{ a literal, or a tuple given as an object with the key tuple }
function Literal(const V: TJsonValue): TJsonValue;
begin
  Result := V;
  if V.Kind = jkObject then
    Result := PyTuple(V.Values[0].Items);
end;

function MakeError(const A: array of TJsonValue): Exception;
var
  Name, Text: string;
begin
  Name := A[0].StringValue;
  Text := '';
  if Length(A) > 1 then
    Text := A[1].StringValue;
  case Name of
    'GeneratorExit': Result := EAsyncGeneratorExit.Create(Text);
    'StopAsyncIteration': Result := EAsyncStopAsyncIteration.Create(Text);
    'ValueError': Result := EPyValueError.Create(Text);
    'RuntimeError': Result := EPyRuntimeError.Create(Text);
    'TimeoutError': Result := EPyTimeoutError.Create(Text);
    'KeyError': Result := EPyKeyError.Create(PythonReprOf(A[1]));
    'CancelledError':
      begin
        Result := EAsyncCancelledError.Create(Text);
        EAsyncCancelledError(Result).HasArgs := Length(A) > 1;
      end;
  else
    begin
      Result := ESignalKeyboardInterrupt.Create('');
      ESignalKeyboardInterrupt(Result).PyName := Name;
    end;
  end;
end;

{ except Exception }
function IsPlain(E: Exception): Boolean;
begin
  case AsyncExcName(E) of
    'CancelledError', 'KeyboardInterrupt', 'BaseExceptionGroup',
      'GeneratorExit': Result := False;
  else
    Result := True;
  end;
end;

function IsClass(E: Exception; const Cls: string): Boolean;
begin
  case Cls of
    '*': Result := True;
    'Exception': Result := IsPlain(E);
    'RuntimeError': Result := E is EPyRuntimeError;
  else
    Result := AsyncExcName(E) = Cls;
  end;
end;

function TProgram.Block(const S: TJsonValue; out Value: TJsonValue):
  TFlowKind;
var
  I: Integer;
begin
  Value := JsonNull;
  Result := flNext;
  for I := 0 to High(S.Items) do
  begin
    try
      Result := Statement(S.Items[I], Value);
    except
      on E: EMissing do ;
    end;
    if Result <> flNext then
      Exit;
  end;
end;

function TProgram.TryBlock(const S: TJsonValue; out Value: TJsonValue):
  TFlowKind;
var
  I: Integer;
  Found: Boolean;
  Ignored: TJsonValue;
begin
  try
    try
      Result := Block(S.Items[1], Value);
    except
      on E: EMissing do
        raise;
      on E: Exception do
      begin
        Found := False;
        for I := 0 to High(S.Items[2].Items) do
          if IsClass(E, S.Items[2].Items[I].Items[0].StringValue) then
          begin
            Found := True;
            Log('except ' + AsyncExcRepr(E));
            Result := Block(S.Items[2].Items[I].Items[1], Value);
            if Result = flReraise then
              raise;
            Break;
          end;
        if not Found then
          raise;
      end;
    end;
  finally
    if High(S.Items) > 2 then
      Block(S.Items[3], Ignored);
  end;
end;

function TProgram.TimeoutBlock(const S: TJsonValue; out Value: TJsonValue):
  TFlowKind;
var
  T: TAsyncTimeout;
  Flow: TFlowKind;
  Res: TJsonValue;

  procedure Body;
  begin
    PutObj(S.Items[1].StringValue, T);
    Flow := Block(S.Items[3], Res);
  end;

begin
  if S.Items[0].StringValue = 'timeout' then
    T := AsyncTimeout(Num(S.Items[2]))
  else
    T := AsyncTimeoutAt(Num(S.Items[2]));
  try
    T.Run(@Body);
  except
    if FOwned.IndexOf(T) < 0 then
      T.Free;
    raise;
  end;
  Result := Flow;
  Value := Res;
end;

function TProgram.GroupBlock(const S: TJsonValue; out Value: TJsonValue):
  TFlowKind;
var
  G: TAsyncTaskGroup;
  Flow: TFlowKind;
  Res: TJsonValue;

  procedure Body;
  begin
    PutObj(S.Items[1].StringValue, G);
    Flow := Block(S.Items[2], Res);
  end;

begin
  G := TAsyncTaskGroup.Create;
  Res := JsonNull;
  Flow := flNext;
  G.Run(@Body);
  Result := Flow;
  Value := Res;
end;

function TProgram.WithBlock(const S: TJsonValue; out Value: TJsonValue):
  TFlowKind;
var
  Obj: TObject;
begin
  Obj := Get(S.Items[1].StringValue).Obj;
  if Obj is TAsyncLock then
    TAsyncLock(Obj).Acquire
  else if Obj is TAsyncCondition then
    TAsyncCondition(Obj).Acquire
  else if Obj is TAsyncSemaphore then
    TAsyncSemaphore(Obj).Acquire
  else if Obj is TAsyncBarrier then
    Log('enter ' + IntToStr(TAsyncBarrier(Obj).Wait))
  else if Obj is TAsyncTimeout then
    TAsyncTimeout(Obj).Enter
  else
    (Obj as TAsyncTaskGroup).Enter;
  try
    Result := Block(S.Items[2], Value);
  finally
    if Obj is TAsyncLock then
      TAsyncLock(Obj).Release
    else if Obj is TAsyncCondition then
      TAsyncCondition(Obj).Release
    else if Obj is TAsyncSemaphore then
      TAsyncSemaphore(Obj).Release;
  end;
end;

procedure TProgram.NewObject(const S: TJsonValue);
var
  Name: string;
  N: Int64;
  Obj: TObject;
begin
  Name := S.Items[1].StringValue;
  N := 0;
  if High(S.Items) > 2 then
    N := S.Items[3].IntValue;
  Obj := nil;
  case S.Items[2].StringValue of
    'Future': PutAny(Name, AsyncGetEventLoop.CreateFuture);
    'Lock': Obj := TAsyncLock.Create;
    'Event': Obj := TAsyncEvent.Create;
    'Condition':
      if High(S.Items) > 2 then
        Obj := TAsyncCondition.Create(TAsyncLock(Get(
          S.Items[3].StringValue).Obj))
      else
        Obj := TAsyncCondition.Create;
    'Semaphore': Obj := TAsyncSemaphore.Create(N);
    'BoundedSemaphore': Obj := TAsyncBoundedSemaphore.Create(N);
    'Barrier': Obj := TAsyncBarrier.Create(N);
    'Queue': Obj := TAsyncQueue.Create(N);
    'PriorityQueue': Obj := TAsyncPriorityQueue.Create(N);
    'LifoQueue': Obj := TAsyncLifoQueue.Create(N);
    'TaskGroup': Obj := TAsyncTaskGroup.Create;
  else
    raise Exception.Create('new ' + S.Items[2].StringValue);
  end;
  if Obj <> nil then
    PutObj(Name, Obj);
end;

procedure TProgram.Drop(const Name: string);
var
  I: Integer;
  Old: TThing;
begin
  I := Find(Name);
  if I < 0 then
    Exit;
  Old := FThings[I];
  Delete(FThings, I, 1);
  Old := Default(TThing);
end;

{ the statements for asynchronous generators }
function TProgram.GenStatement(const S: TJsonValue; out Value: TJsonValue):
  TFlowKind;
var
  Name: string;
  T: TThing;
  Gen: IAsyncGenerator;
  V: TJsonValue;
  More: Boolean;
  Item: ICoroutine;
begin
  Result := flNext;
  Value := JsonNull;
  Name := S.Items[1].StringValue;
  case S.Items[0].StringValue of
    'agen':
      begin
        T := Default(TThing);
        T.Gen := AsyncGen(@ProcFn, [S.Items[2].StringValue],
          S.Items[2].StringValue);
        Put(Name, T);
        Exit;
      end;
    'gtask':
      begin
        Gen := Get(S.Items[2].StringValue).Gen;
        case S.Items[3].StringValue of
          '__anext__': Item := Gen.NextCoro;
          'asend': Item := Gen.SendCoro(S.Items[4]);
          'athrow': Item := Gen.ThrowCoro(MakeError(Copy(S.Items, 4, 2)));
        else
          Item := Gen.CloseCoro;
        end;
        Gen := nil;
        PutAny(Name, AsyncEnsureFuture(Item));
        Exit;
      end;
  end;
  Gen := Get(Name).Gen;
  More := False;
  case S.Items[0].StringValue of
    'anext': More := Gen.Next(V);
    'asend': More := Gen.Send(S.Items[2], V);
    'athrow': More := Gen.Throw(MakeError(Copy(S.Items, 2, 2)), V);
    'aclose':
      begin
        try
          Gen.Close;
          Log(Name + ' closed');
        except
          on E: EAsyncStopAsyncIteration do
            Log(Name + ' was closed');
        end;
        Exit;
      end;
    'grepr':
      begin
        Log(Gen.Repr + ' ' + BoolText(Gen.Running));
        Exit;
      end;
    'afor':
      begin
        while Gen.Next(V) do
        begin
          Log(Name + ' has ' + AsyncValueRepr(V));
          Result := Block(S.Items[2], Value);
          if Result <> flNext then
            Exit;
        end;
        Exit;
      end;
  end;
  if More then
    Log(Name + ' gave ' + AsyncValueRepr(V))
  else
    Log(Name + ' ended');
end;

procedure TProgram.DoWait(const S: TJsonValue);
var
  Fs, Done, Pending: TAsyncFutureArray;
  I, J: Integer;
  When, DoneText, PendingText: string;
  Found: Boolean;
begin
  Fs := nil;
  SetLength(Fs, Length(S.Items[1].Items));
  for I := 0 to High(Fs) do
    Fs[I] := GetFuture(S.Items[1].Items[I].StringValue);
  When := Opt(S, 3);
  if When = '' then
    When := ALL_COMPLETED;
  AsyncWait(Fs, Done, Pending, Num(S.Items[2]), When);
  DoneText := '';
  PendingText := '';
  for I := 0 to High(Fs) do
  begin
    Found := False;
    for J := 0 to High(Done) do
      Found := Found or (Done[J].Obj = Fs[I].Obj);
    if Found then
      DoneText := DoneText + ' ' + S.Items[1].Items[I].StringValue
    else
      PendingText := PendingText + ' ' + S.Items[1].Items[I].StringValue;
  end;
  if DoneText = '' then
    DoneText := ' -';
  if PendingText = '' then
    PendingText := ' -';
  Log('done' + DoneText + ', pending' + PendingText);
end;

procedure TProgram.DoCompleted(const S: TJsonValue);
var
  What: array of IAwaitable;
  Items: TAsyncAsCompleted;
  V: TJsonValue;
  I: Integer;
  Timeout: Double;
begin
  What := nil;
  SetLength(What, Length(S.Items[1].Items));
  for I := 0 to High(What) do
    What[I] := GetAny(S.Items[1].Items[I].StringValue);
  Timeout := ASYNC_NONE;
  if High(S.Items) > 1 then
    Timeout := Num(S.Items[2]);
  Items := TAsyncAsCompleted.Create(What, Timeout);
  try
    while Items.Left > 0 do
      try
        Items.Next(V);
        Log('next ' + AsyncValueRepr(V));
      except
        on E: Exception do
        begin
          if not IsPlain(E) then
            raise;
          Log('next ' + AsyncExcRepr(E));
        end;
      end;
  finally
    Items.Free;
  end;
end;

procedure TProgram.DoRace(const S: TJsonValue);
var
  Fns: TAsyncFnArray;
  Res: TAsyncRaceResult;
  I: Integer;
  Text, Winner: string;
begin
  Fns := nil;
  SetLength(Fns, Length(S.Items[1].Items));
  for I := 0 to High(Fns) do
    Fns[I] := AsyncFn(@ProcFn, [S.Items[1].Items[I].StringValue]);
  Res := AsyncStaggeredRace(Fns, Num(S.Items[2]));
  Winner := 'None';
  if Res.Winner >= 0 then
    Winner := IntToStr(Res.Winner);
  Text := '';
  for I := 0 to High(Res.Exceptions) do
  begin
    if I > 0 then
      Text := Text + ', ';
    if Res.Exceptions[I] = nil then
      Text := Text + 'None'
    else
      Text := Text + AsyncExcRepr(Res.Exceptions[I].Exc);
  end;
  Log('(' + AsyncValueRepr(Res.Value) + ', ' + Winner + ', [' + Text +
    '])');
end;

procedure TProgram.ConditionWait(const S: TJsonValue);
var
  I: Integer;

  function Holds: Boolean;
  var
    J: Integer;
  begin
    for J := 0 to High(FVarNames) do
      if (FVarNames[J] = S.Items[2].StringValue) and
        (FVars[J].IntValue = S.Items[3].IntValue) then
        Exit(True);
    Result := False;
  end;

begin
  I := Find(S.Items[1].StringValue);
  TAsyncCondition(FThings[I].Obj).WaitFor(@Holds);
  Log(S.Items[1].StringValue + ' has ' + S.Items[2].StringValue + ': True');
end;

function ArgText(const Args: TJsonValue): string;
begin
  Result := '';
  if Args.Items <> nil then
    Result := Args.Items[0].StringValue;
end;

function TProgram.FutureMethod(const Fut: IAsyncFuture;
  const Method: string; const Args: TJsonValue): string;
var
  Task: IAsyncTask;
  E: IAsyncExc;
begin
  Result := 'None';
  Task := nil;
  if Fut.Impl is TAsyncTask then
    Task := TAsyncTask(Fut.Impl)
  else if (Method = 'cancelling') or (Method = 'uncancel') then
    raise EPyAttributeError.Create('''' + Copy(Fut.Repr, 2,
      Pos(' ', Fut.Repr) - 2) + ''' object has no attribute ''' + Method +
      '''');
  case Method of
    'done': Result := BoolText(Fut.Done);
    'cancelled': Result := BoolText(Fut.Cancelled);
    'cancel': Result := BoolText(Fut.Cancel(ArgText(Args)));
    'result': Result := AsyncValueRepr(Fut.GetResult);
    'set_result': Fut.SetResult(Literal(Args.Items[0]));
    'set_exception': Fut.SetException(MakeError(Args.Items));
    'exception':
      begin
        E := Fut.GetExc;
        if E <> nil then
          Result := AsyncExcRepr(E.Exc);
      end;
    'get_name': Result := PythonReprStr(Task.GetName);
    'set_name': Task.SetName(ArgText(Args));
    'cancelling': Result := IntToStr(Task.Cancelling);
    'uncancel': Result := IntToStr(Task.Uncancel);
  else
    raise Exception.Create('future ' + Method);
  end;
end;

function TProgram.QueueMethod(Q: TAsyncQueue; const Method: string;
  const Args: TJsonValue): string;
begin
  Result := 'None';
  case Method of
    'put': Q.Put(Literal(Args.Items[0]));
    'put_nowait': Q.PutNowait(Literal(Args.Items[0]));
    'get': Result := AsyncValueRepr(Q.Get);
    'get_nowait': Result := AsyncValueRepr(Q.GetNowait);
    'task_done': Q.TaskDone;
    'join': Q.Join;
    'qsize': Result := IntToStr(Q.QSize);
    'maxsize': Result := IntToStr(Q.MaxSize);
    'empty': Result := BoolText(Q.Empty);
    'full': Result := BoolText(Q.Full);
  else
    raise Exception.Create('queue ' + Method);
  end;
end;

{ gives repr() of the result }
function TProgram.CallMethod(const T: TThing; const Method: string;
  const Args: TJsonValue): string;
var
  Obj: TObject;
  When: Double;
begin
  if T.Any <> nil then
    Exit(FutureMethod(AsyncEnsureFuture(T.Any), Method, Args));
  Result := 'None';
  Obj := T.Obj;
  if T.Handle <> nil then
    case Method of
      'cancel': T.Handle.Cancel;
      'cancelled': Result := BoolText(T.Handle.Cancelled);
      'when': Result := PythonFloatRepr(T.Handle.When);
    end
  else if Obj is TAsyncQueue then
    Result := QueueMethod(TAsyncQueue(Obj), Method, Args)
  else if Obj is TAsyncLock then
    case Method of
      'acquire':
        begin
          TAsyncLock(Obj).Acquire;
          Result := 'True';
        end;
      'release': TAsyncLock(Obj).Release;
      'locked': Result := BoolText(TAsyncLock(Obj).Locked);
    end
  else if Obj is TAsyncSemaphore then
    case Method of
      'acquire':
        begin
          TAsyncSemaphore(Obj).Acquire;
          Result := 'True';
        end;
      'release': TAsyncSemaphore(Obj).Release;
      'locked': Result := BoolText(TAsyncSemaphore(Obj).Locked);
    end
  else if Obj is TAsyncEvent then
    case Method of
      'wait':
        begin
          TAsyncEvent(Obj).Wait;
          Result := 'True';
        end;
      'set': TAsyncEvent(Obj).SetEvent;
      'clear': TAsyncEvent(Obj).Clear;
      'is_set': Result := BoolText(TAsyncEvent(Obj).IsSet);
    end
  else if Obj is TAsyncCondition then
    case Method of
      'wait':
        begin
          TAsyncCondition(Obj).Wait;
          Result := 'True';
        end;
      'acquire':
        begin
          TAsyncCondition(Obj).Acquire;
          Result := 'True';
        end;
      'release': TAsyncCondition(Obj).Release;
      'notify': TAsyncCondition(Obj).Notify;
      'notify_all': TAsyncCondition(Obj).NotifyAll;
      'locked': Result := BoolText(TAsyncCondition(Obj).Locked);
    end
  else if Obj is TAsyncBarrier then
    case Method of
      'wait': Result := IntToStr(TAsyncBarrier(Obj).Wait);
      'reset': TAsyncBarrier(Obj).Reset;
      'abort': TAsyncBarrier(Obj).Abort;
      'n_waiting': Result := IntToStr(TAsyncBarrier(Obj).NWaiting);
      'parties': Result := IntToStr(TAsyncBarrier(Obj).Parties);
      'broken': Result := BoolText(TAsyncBarrier(Obj).Broken);
    end
  else if Obj is TAsyncTimeout then
    case Method of
      'when':
        begin
          When := TAsyncTimeout(Obj).When;
          if When <> ASYNC_NONE then
            Result := PythonFloatRepr(When);
        end;
      'expired': Result := BoolText(TAsyncTimeout(Obj).Expired);
      'reschedule': TAsyncTimeout(Obj).Reschedule(Num(Args.Items[0]));
    end
  else
    case Method of
      'close': TAsyncLoop(Obj).Close;
      'is_closed': Result := BoolText(TAsyncLoop(Obj).IsClosed);
      'is_running': Result := BoolText(TAsyncLoop(Obj).IsRunning);
    end;
end;

function ReprThing(const T: TThing): string;
begin
  if T.Any <> nil then
    Result := AsyncEnsureFuture(T.Any).Repr
  else if T.Handle <> nil then
    Result := T.Handle.Repr
  else if T.Obj is TAsyncLoopBound then
    Result := TAsyncLoopBound(T.Obj).Repr
  else if T.Obj is TAsyncTimeout then
    Result := TAsyncTimeout(T.Obj).Repr
  else
    Result := TAsyncTaskGroup(T.Obj).Repr;
end;

procedure TProgram.DoRun(const Proc: string);
var
  Text: string;
begin
  try
    Text := AsyncValueRepr(AsyncRun(MakeCoro(Proc), adDefault, @MakeLoop));
  except
    on E: Exception do
      Text := AsyncExcRepr(E);
  end;
  Log('run: ' + Text);
end;

procedure TProgram.DoUntil(const Name: string);
var
  What: IAwaitable;
  Text: string;
begin
  if Find(Name) >= 0 then
    What := GetAny(Name)
  else
    What := MakeCoro(Name);
  try
    Text := AsyncValueRepr(TAsyncLoop(Get('loop').Obj).RunUntilComplete(
      What));
  except
    on E: Exception do
      Text := AsyncExcRepr(E);
  end;
  What := nil;
  Log('until: ' + Text);
end;

procedure TProgram.DoForever;
var
  Text: string;
begin
  Text := 'stopped';
  try
    TAsyncLoop(Get('loop').Obj).RunForever;
  except
    on E: Exception do
      Text := AsyncExcRepr(E);
  end;
  Log('forever: ' + Text);
end;

function TProgram.Statement(const S: TJsonValue; out Value: TJsonValue):
  TFlowKind;
var
  Name, Text: string;
  I, N: Integer;
  What: array of IAwaitable;
  Task: IAsyncTask;
  Tasks: TAsyncTaskArray;
  Call: IAsyncCallable;
  Loop: TAsyncLoop;
  Item: ICoroutine;
  T: TThing;
  Args: TJsonValue;
begin
  Result := flNext;
  Value := JsonNull;
  Name := Opt(S, 1);
  case S.Items[0].StringValue of
    'log': Log(Name);
    'show': Log(Name + ' = ' + ReprThing(Get(Name)));
    'str': Log(Name + ' = ' + (Get(Name).Obj as TAsyncQueue).Str);
    'set':
      begin
        N := Length(FVars);
        for I := 0 to High(FVars) do
          if FVarNames[I] = Name then
            N := I;
        if N = Length(FVars) then
        begin
          SetLength(FVars, N + 1);
          SetLength(FVarNames, N + 1);
        end;
        FVarNames[N] := Name;
        FVars[N] := S.Items[2];
      end;
    'sleep':
      if High(S.Items) > 1 then
        Log(AsyncValueRepr(AsyncSleep(S.Items[1].NumberValue, S.Items[2])))
      else
        AsyncSleep(S.Items[1].NumberValue);
    'new': NewObject(S);
    'spawn':
      begin
        Task := AsyncCreateTask(MakeCoro(S.Items[2].StringValue),
          Opt(S, 3));
        PutAny(Name, Task);
      end;
    'coro': PutAny(Name, MakeCoro(S.Items[2].StringValue));
    'call': Show(Opt(S, 2), MakeCoro(Name).AwaitIt);
    'await': Show(Opt(S, 2), GetAny(Name).AwaitIt);
    'm':
      begin
        T := Get(Name);
        Args := JsonArray([]);
        if High(S.Items) > 2 then
          Args := S.Items[3];
        Text := CallMethod(T, S.Items[2].StringValue, Args);
        if Opt(S, 4) = '' then
          Log(Name + '.' + S.Items[2].StringValue + ' -> ' + Text);
      end;
    'cwait': ConditionWait(S);
    'gather':
      begin
        What := nil;
        SetLength(What, Length(S.Items[2].Items));
        for I := 0 to High(What) do
          What[I] := GetAny(S.Items[2].Items[I].StringValue);
        PutAny(Name, AsyncGather(What, (High(S.Items) > 2) and
          S.Items[3].BoolValue));
      end;
    'wait': DoWait(S);
    'wait_for': Show(Opt(S, 3), AsyncWaitFor(GetAny(Name),
      Num(S.Items[2])));
    'shield': PutAny(Name, AsyncShield(GetAny(S.Items[2].StringValue)));
    'completed': DoCompleted(S);
    'timeout', 'timeout_at': Result := TimeoutBlock(S, Value);
    'group': Result := GroupBlock(S, Value);
    'gspawn':
      begin
        Item := MakeCoro(S.Items[3].StringValue);
        try
          Task := (Get(Name).Obj as TAsyncTaskGroup).CreateTask(Item,
            Opt(S, 4));
        except
          Item.Close;
          raise;
        end;
        PutAny(S.Items[2].StringValue, Task);
      end;
    'try': Result := TryBlock(S, Value);
    'reraise': Result := flReraise;
    'raise': raise MakeError(Copy(S.Items, 1, 2));
    'return':
      begin
        Result := flReturn;
        if High(S.Items) > 0 then
          Value := Literal(S.Items[1]);
      end;
    'with': Result := WithBlock(S, Value);
    'loop':
      for I := 1 to S.Items[1].IntValue do
      begin
        Result := Block(S.Items[2], Value);
        if Result <> flNext then
          Exit;
      end;
    'soon':
      begin
        Call := TScriptCall.Create(Self, S.Items[2].StringValue,
          S.Items[3]);
        PutHandle(Name, AsyncGetRunningLoop.CallCallable(Call, nil));
      end;
    'later':
      begin
        Loop := AsyncGetRunningLoop;
        Call := TScriptCall.Create(Self, S.Items[3].StringValue,
          S.Items[4]);
        PutHandle(Name, Loop.CallCallableAt(Loop.Time +
          S.Items[2].NumberValue, Call, nil));
      end;
    'at':
      begin
        Call := TScriptCall.Create(Self, S.Items[3].StringValue,
          S.Items[4]);
        PutHandle(Name, AsyncGetRunningLoop.CallCallableAt(
          S.Items[2].NumberValue, Call, nil));
      end;
    'on_done':
      begin
        T := Default(TThing);
        T.Callback := TScriptCall.Create(Self, S.Items[2].StringValue,
          S.Items[3]);
        Put(S.Items[2].StringValue, T);
        GetFuture(Name).AddCallable(T.Callback);
      end;
    'off_done': Log(IntToStr(GetFuture(Name).RemoveCallable(
      Get(S.Items[2].StringValue).Callback)));
    'race': DoRace(S);
    'current':
      begin
        Task := AsyncCurrentTask;
        Text := 'None';
        if Task <> nil then
          Text := Task.GetName;
        Log('in ' + Text);
      end;
    'tasks':
      begin
        Tasks := AsyncAllTasks;
        Text := '';
        for I := 0 to High(Tasks) do
        begin
          if I > 0 then
            Text := Text + ' ';
          Text := Text + Tasks[I].GetName;
        end;
        Log('tasks ' + Text);
      end;
    'ctxset': ContextVar(Name).SetValue(S.Items[2]);
    'ctxget': Log(Name + ' is ' + AsyncValueRepr(ContextVar(Name).GetOr(
      JsonNull)));
    'eager':
      if S.Items[1].BoolValue then
        AsyncGetRunningLoop.TaskFactory := @AsyncEagerTaskFactory
      else
        AsyncGetRunningLoop.TaskFactory := nil;
    'run': DoRun(Name);
    'make':
      begin
        Loop := MakeLoop;
        PutObj('loop', Loop);
        AsyncSetEventLoop(Loop);
      end;
    'until': DoUntil(Name);
    'forever': DoForever;
    'lspawn':
      begin
        Task := TAsyncLoop(Get('loop').Obj).CreateTask(
          MakeCoro(S.Items[2].StringValue), Opt(S, 3));
        PutAny(Name, Task);
      end;
    'lsoon':
      begin
        Call := TScriptCall.Create(Self, S.Items[2].StringValue,
          S.Items[3]);
        PutHandle(Name, TAsyncLoop(Get('loop').Obj).CallCallable(Call,
          nil));
      end;
    'stop': AsyncGetRunningLoop.Stop;
    'agen', 'gtask', 'anext', 'asend', 'athrow', 'aclose', 'grepr', 'afor':
      Result := GenStatement(S, Value);
    'drop': Drop(Name);
    'debug':
      begin
        N := LOG_NOTSET;
        if S.Items[1].BoolValue then
          N := LOG_DEBUG;
        LogGetLogger('asyncio').SetLevel(N);
        Loop := AsyncRunningLoop;
        if Find('loop') >= 0 then
          Loop := TAsyncLoop(Get('loop').Obj);
        if Loop <> nil then
          Loop.Debug := S.Items[1].BoolValue;
      end;
    'tick': TVirtualLoop(AsyncGetRunningLoop).FNow := AsyncGetRunningLoop.Time
      + S.Items[1].NumberValue;
    'stack':
      begin
        N := -1;
        if High(S.Items) > 1 then
          N := S.Items[2].IntValue;
        Log(TAsyncTask(Get(Name).Any.Obj).FormatStack(N));
      end;
    'gens_off': AsyncGetRunningLoop.ShutdownAsyncGens;
    'yield':
      begin
        Args := AsyncYield(Literal(S.Items[1]));
        if Args.Kind <> jkNull then
          Log('got ' + AsyncValueRepr(Args));
      end;
  else
    raise Exception.Create('unknown statement ' + S.Items[0].StringValue);
  end;
end;
