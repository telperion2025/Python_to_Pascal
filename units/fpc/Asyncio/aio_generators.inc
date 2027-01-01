{ Asynchronous generators (Objects/genobject.c) and what base_events.py does
  with them }

type
  TGeneratorStepKind = (gsNext, gsSend, gsThrow, gsClose);

  IGeneratorStep = interface
    ['{5A0C64F7-6E0B-4B53-9E5D-6B1F0C7D2A11}']
    procedure TakeEarly(const E: IAsyncExc);
  end;

  { one call of a generator, as the body of a coroutine }
  TGeneratorStep = class(TInterfacedObject, IGeneratorStep)
  private
    FGen: IAsyncGenerator;
    FKind: TGeneratorStepKind;
    FValue: TJsonValue;
    FExc: Exception;
    FEarly: IAsyncExc;
  public
    constructor Create(const AGen: IAsyncGenerator;
      AKind: TGeneratorStepKind; const AValue: TJsonValue; AExc: Exception);
    destructor Destroy; override;
    procedure TakeEarly(const E: IAsyncExc);
    function Run(const Args: TJsonValue): TJsonValue;
  end;

  TGeneratorCloser = class(TAsyncCallable)
  private
    FGen: IAsyncGenerator;
  public
    constructor Create(const AGen: IAsyncGenerator);
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

constructor TAsyncGenCore.Create(const Fn: TAsyncFn);
begin
  inherited Create;
  FCoro := TAsyncCoroutine.Create(Fn);
  FCoro.FGenerator := Self;
  FKeepCoro := FCoro;
  FSent := JsonNull;
  FValue := JsonNull;
end;

destructor TAsyncGenCore.Destroy;
begin
  { a generator that never began needs no warning, and no end }
  if (FCoro <> nil) and (FCoro.FState = csCreated) then
    FCoro.FState := csClosed;
  { otherwise this raises GeneratorExit in it }
  FKeepCoro := nil;
  inherited Destroy;
end;

{ runs the body until it yields a value, ends or raises. What the body waits
  for, the coroutine around it waits for. }
function TAsyncGenCore.Go(Thrown: IAsyncExc): TAsyncGenResult;
var
  Fut: IAsyncFuture;
  Res: TAsyncStepResult;
begin
  FRunning := True;
  repeat
    FHasValue := False;
    Res := FCoro.Step(Thrown, Fut);
    Thrown := nil;
    case Res of
      srReturned: Exit(grEnded);
      srRaised: Exit(grRaised);
      srYielded: ;
    end;
    if FHasValue then
      Exit(grValue);
    try
      SuspendOn(Fut);
    except
      { a cancellation, or the like: it belongs to the body }
      Thrown := AsyncCaptureExc;
    end;
  until False;
end;

{ async_gen_unwrap_value: False stands for StopAsyncIteration }
function TAsyncGenCore.Unwrap(Res: TAsyncGenResult; out V: TJsonValue):
  Boolean;
begin
  FRunning := False;
  V := JsonNull;
  Result := Res = grValue;
  case Res of
    grValue: V := FValue;
    grEnded: FClosed := True;
    grRaised:
      begin
        if FCoro.FError.Exc is EAsyncGeneratorExit then
          FClosed := True;
        RaiseError;
      end;
  end;
end;

{ raises what the body raised. StopAsyncIteration would look like its end. }
procedure TAsyncGenCore.RaiseError;
begin
  if FCoro.FError.Exc is EAsyncStopAsyncIteration then
    raise EPyRuntimeError.Create(
      'async generator raised StopAsyncIteration');
  FCoro.FError.RaiseIt;
end;

function TAsyncGenCore.Send(const V: TJsonValue; IsSend: Boolean;
  out Res: TJsonValue): Boolean;
begin
  Res := JsonNull;
  if FRunning then
    raise EPyRuntimeError.Create(
      'anext(): asynchronous generator is already running');
  { it has ended, with or without an exception }
  if FCoro.FState = csClosed then
  begin
    FClosed := True;
    Exit(False);
  end;
  if (FCoro.FState = csCreated) and IsSend and (V.Kind <> jkNull) then
    raise EPyTypeError.Create('can''t send non-None value to a ' +
      'just-started async generator');
  FSent := V;
  Result := Unwrap(Go(nil), Res);
end;

function TAsyncGenCore.Throw(const E: IAsyncExc; out Res: TJsonValue):
  Boolean;
begin
  Res := JsonNull;
  { None, as in Python }
  if FCoro.FState = csClosed then
    Exit(True);
  if FRunning then
    raise EPyRuntimeError.Create(
      'athrow(): asynchronous generator is already running');
  if FClosed then
    Exit(False);
  Result := Unwrap(Go(E), Res);
end;

{ throw() of an asend, athrow or aclose object that did not begin: the
  exception goes into the generator }
function TAsyncGenCore.ThrowEarly(const E: IAsyncExc; Kind: Integer;
  out Res: TJsonValue): Boolean;
const
  Names: array[gsNext..gsClose] of string = ('anext', 'anext', 'athrow',
    'aclose');
var
  Got: TAsyncGenResult;
begin
  Res := JsonNull;
  if FRunning then
    raise EPyRuntimeError.Create(Names[TGeneratorStepKind(Kind)] +
      '(): asynchronous generator is already running');
  if FCoro.FState = csClosed then
    E.RaiseIt;
  Got := Go(E);
  if Kind <> Ord(gsClose) then
    Exit(Unwrap(Got, Res));
  FRunning := False;
  Result := True;
  if Got = grValue then
    raise EPyRuntimeError.Create('async generator ignored GeneratorExit');
  if (Got = grRaised) and not (FCoro.FError.Exc is EAsyncGeneratorExit) then
    RaiseError;
end;

procedure TAsyncGenCore.Close;
var
  Res: TAsyncGenResult;
begin
  if FCoro.FState = csClosed then
    Exit;
  if FRunning then
    raise EPyRuntimeError.Create(
      'aclose(): asynchronous generator is already running');
  if FClosed then
    raise EAsyncStopAsyncIteration.Create('');
  FClosed := True;
  Res := Go(TAsyncExc.Create(EAsyncGeneratorExit.Create('')));
  FRunning := False;
  case Res of
    grValue:
      raise EPyRuntimeError.Create('async generator ignored GeneratorExit');
    grRaised:
      if not (FCoro.FError.Exc is EAsyncGeneratorExit) then
        RaiseError;
    grEnded: ;
  end;
end;

{ ---- the object of the program ---- }

constructor TAsyncGenerator.Create(ACore: TAsyncGenCore);
begin
  inherited Create;
  FCore := ACore;
  FKeepCore := ACore;
end;

destructor TAsyncGenerator.Destroy;
var
  Loop: TAsyncLoop;
begin
  Loop := nil;
  if (FCore <> nil) and (FCore.FRef <> nil) then
    Loop := FCore.FRef.Loop;
  if Loop <> nil then
  begin
    Loop.ForgetGenerator(Self);
    { somebody left it in the middle: the loop it ran in closes it, as the
      body may have to wait in its finally blocks }
    if (FCore.FCoro.FState <> csClosed) and not FCore.FClosed and
      not FCore.FFinalized then
    begin
      FCore.FFinalized := True;
      if not Loop.IsClosed then
        FCore.FRef.Post(TGeneratorCloser.Create(
          TAsyncGenerator.Create(FCore)), nil);
    end;
  end;
  FKeepCore := nil;
  inherited Destroy;
end;

{ async_gen_init_hooks }
procedure TAsyncGenerator.InitHooks;
begin
  if FCore.FHooksDone then
    Exit;
  FCore.FHooksDone := True;
  if RunningLoop = nil then
    Exit;
  FCore.FRef := RunningLoop.Ref;
  RunningLoop.NoteGenerator(Self);
end;

function TAsyncGenerator.Next(out V: TJsonValue): Boolean;
var
  Keep: IAsyncGenerator;
begin
  Keep := Self;
  InitHooks;
  Result := FCore.Send(JsonNull, False, V);
  Keep := nil;
end;

function TAsyncGenerator.Send(const V: TJsonValue; out Res: TJsonValue):
  Boolean;
var
  Keep: IAsyncGenerator;
begin
  Keep := Self;
  InitHooks;
  Result := FCore.Send(V, True, Res);
  Keep := nil;
end;

function TAsyncGenerator.Throw(E: Exception; out Res: TJsonValue): Boolean;
var
  Keep: IAsyncGenerator;
  Box: IAsyncExc;
begin
  Keep := Self;
  { a variable, as a const parameter would not count as a reference }
  Box := TAsyncExc.Create(E);
  InitHooks;
  Result := FCore.Throw(Box, Res);
  Keep := nil;
end;

procedure TAsyncGenerator.Close;
var
  Keep: IAsyncGenerator;
begin
  Keep := Self;
  InitHooks;
  FCore.Close;
  Keep := nil;
end;

function TAsyncGenerator.Name: string;
begin
  Result := FCore.FCoro.Name;
end;

function TAsyncGenerator.Impl: TObject;
begin
  Result := Self;
end;

function TAsyncGenerator.Running: Boolean;
begin
  Result := FCore.FRunning;
end;

function TAsyncGenerator.Repr: string;
begin
  Result := '<async_generator object ' + Name + ' at 0x' +
    LowerCase(HexStr(Pointer(FCore))) + '>';
end;

{ ---- their steps as coroutines ---- }

constructor TGeneratorStep.Create(const AGen: IAsyncGenerator;
  AKind: TGeneratorStepKind; const AValue: TJsonValue; AExc: Exception);
begin
  inherited Create;
  FGen := AGen;
  FKind := AKind;
  FValue := AValue;
  FExc := AExc;
end;

destructor TGeneratorStep.Destroy;
begin
  { when it never ran }
  FExc.Free;
  inherited Destroy;
end;

procedure TGeneratorStep.TakeEarly(const E: IAsyncExc);
begin
  FEarly := E;
end;

procedure PassToGenerator(const Step: IInterface; const Thrown: IAsyncExc);
begin
  (Step as IGeneratorStep).TakeEarly(Thrown);
end;

function TGeneratorStep.Run(const Args: TJsonValue): TJsonValue;
var
  E: Exception;
  More: Boolean;
begin
  Result := JsonNull;
  More := True;
  if FEarly <> nil then
    { the task was cancelled before its first step }
    More := (FGen.Impl as TAsyncGenerator).FCore.ThrowEarly(FEarly,
      Ord(FKind), Result)
  else
  case FKind of
    gsNext: More := FGen.Next(Result);
    gsSend: More := FGen.Send(FValue, Result);
    gsThrow:
      begin
        E := FExc;
        FExc := nil;
        More := FGen.Throw(E, Result);
      end;
    gsClose: FGen.Close;
  end;
  if not More then
    raise EAsyncStopAsyncIteration.Create('');
end;

function StepCoro(const Gen: IAsyncGenerator; Kind: TGeneratorStepKind;
  const V: TJsonValue; E: Exception): ICoroutine;
const
  Types: array[Boolean] of string = ('asend', 'athrow');
var
  Step: TGeneratorStep;
  Fn: TAsyncFn;
  Obj: TAsyncCoroutine;
begin
  Step := TGeneratorStep.Create(Gen, Kind, V, E);
  { the name that asyncio gives an object without one }
  Fn := AsyncFn(@Step.Run, [], '<async_generator_' +
    Types[Kind in [gsThrow, gsClose]] + ' without __name__>');
  Fn.Keep := Step;
  Obj := TAsyncCoroutine.Create(Fn);
  { Python does not mind when nobody awaits it }
  Obj.FQuiet := True;
  Result := Obj;
end;

function TAsyncGenerator.NextCoro: ICoroutine;
begin
  InitHooks;
  Result := StepCoro(Self, gsNext, JsonNull, nil);
end;

function TAsyncGenerator.SendCoro(const V: TJsonValue): ICoroutine;
begin
  InitHooks;
  Result := StepCoro(Self, gsSend, V, nil);
end;

function TAsyncGenerator.ThrowCoro(E: Exception): ICoroutine;
begin
  InitHooks;
  Result := StepCoro(Self, gsThrow, JsonNull, E);
end;

function TAsyncGenerator.CloseCoro: ICoroutine;
begin
  InitHooks;
  Result := StepCoro(Self, gsClose, JsonNull, nil);
end;

{ _asyncgen_finalizer_hook: self.create_task(agen.aclose()) }
constructor TGeneratorCloser.Create(const AGen: IAsyncGenerator);
begin
  inherited Create;
  FGen := AGen;
end;

procedure TGeneratorCloser.Invoke(const Fut: IAsyncFuture);
begin
  RunningLoop.CreateTask(FGen.CloseCoro);
end;

function TGeneratorCloser.Describe: string;
begin
  Result := 'BaseEventLoop.create_task(<async_generator_athrow object>)';
end;

{ ---- making and using them ---- }

function AsyncGen(const Fn: TAsyncFn): IAsyncGenerator;
begin
  Result := TAsyncGenerator.Create(TAsyncGenCore.Create(Fn));
end;

function AsyncGen(Proc: TAsyncProc; const Name: string): IAsyncGenerator;
begin
  Result := AsyncGen(AsyncFn(Proc, Name));
end;

function AsyncGen(Proc: TAsyncNestedProc; const Name: string):
  IAsyncGenerator;
begin
  Result := AsyncGen(AsyncFn(Proc, Name));
end;

function AsyncGen(Func: TAsyncFunc; const Args: array of const;
  const Name: string): IAsyncGenerator;
begin
  Result := AsyncGen(AsyncFn(Func, Args, Name));
end;

function AsyncGen(Func: TAsyncNestedFunc; const Args: array of const;
  const Name: string): IAsyncGenerator;
begin
  Result := AsyncGen(AsyncFn(Func, Args, Name));
end;

function AsyncYield(const V: TJsonValue): TJsonValue;
var
  Gen: TAsyncGenCore;
begin
  if (CurrentCoro = nil) or (CurrentCoro.FGenerator = nil) then
    raise EPyRuntimeError.Create('yield outside of an asynchronous ' +
      'generator');
  Gen := TAsyncGenCore(CurrentCoro.FGenerator);
  Gen.FValue := V;
  Gen.FHasValue := True;
  Gen.FSent := JsonNull;
  { raises here what Throw or Close was called for }
  CurrentCoro.Suspend(nil);
  Result := Gen.FSent;
end;

{ ---- the loop's side ---- }

{ _asyncgen_firstiter_hook }
procedure TAsyncLoop.NoteGenerator(Gen: TAsyncGenerator);
begin
  if FAsyncGensShutdown then
    Warn('asynchronous generator ' + Gen.Repr + ' was scheduled after ' +
      'loop.shutdown_asyncgens() call', EResourceWarning);
  FAsyncGens.Add(Gen);
end;

procedure TAsyncLoop.ForgetGenerator(Gen: TAsyncGenerator);
begin
  FAsyncGens.Remove(Gen);
end;

procedure TAsyncLoop.ShutdownAsyncGens;
var
  Gens: array of IAsyncGenerator;
  Tasks: TAsyncFutureArray;
  What: array of IAwaitable;
  Context: TAsyncErrorContext;
  Error: IAsyncExc;
  I: Integer;
begin
  FAsyncGensShutdown := True;
  if FAsyncGens.Count = 0 then
    Exit;
  Gens := nil;
  Tasks := nil;
  What := nil;
  SetLength(Gens, FAsyncGens.Count);
  SetLength(Tasks, FAsyncGens.Count);
  SetLength(What, FAsyncGens.Count);
  { the list does not keep them alive; from here on this array does }
  for I := 0 to High(Gens) do
    Gens[I] := TAsyncGenerator(FAsyncGens[I]);
  FAsyncGens.Clear;
  for I := 0 to High(Gens) do
  begin
    Tasks[I] := AsyncEnsureFuture(Gens[I].CloseCoro);
    What[I] := Tasks[I];
  end;
  Await(AsyncGather(What, True));
  for I := 0 to High(Gens) do
  begin
    { a cancellation is no Exception in Python }
    if Tasks[I].Cancelled then
      Continue;
    Error := Tasks[I].GetExc;
    if Error = nil then
      Continue;
    Context := AsyncErrorContext('an error occurred during closing of ' +
      'asynchronous generator ' + Gens[I].Repr, Error.Exc);
    AsyncAddText(Context, 'asyncgen', Gens[I].Repr);
    CallExceptionHandler(Context);
  end;
end;
