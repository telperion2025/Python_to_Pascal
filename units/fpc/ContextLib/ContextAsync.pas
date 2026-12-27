unit ContextAsync;

{ ContextAsync - the asynchronous context managers of Python's contextlib:
  asynccontextmanager, AsyncExitStack, aclosing and the asynchronous side of
  nullcontext and ContextDecorator.

  Translated from CPython 3.12 Lib/contextlib.py (see NOTICE.md; PSF-2.0,
  full license text in LICENSE-PSF.txt).

  In the unit Asyncio, "await f()" is a plain call inside a coroutine. So an
  asynchronous context manager is a ContextLib.TAbstractContextManager whose
  Enter and Exit may wait, "async with" is ContextLib.RunContext, called
  inside a coroutine, and these classes of ContextLib serve both sides:
    TClosing (aclosing), TNullContext, TDecorated (AsyncContextDecorator).
  This unit adds what is left:

  - TAsyncGeneratorContext is @asynccontextmanager. The generator is a
    procedure that calls Ctx.YieldValue once, and that may wait before and
    after that. See the unit ContextGen for an example; everything said there
    about exceptions holds here too, but the exception that closes a
    generator is Asyncio.EAsyncGeneratorExit.
  - TAsyncExitStack is AsyncExitStack: the ExitStack with Python's names for
    the asynchronous entries. Both kinds of entries go on the same stack.

  Enter and Exit of TAsyncGeneratorContext must run inside a coroutine; the
  generator waits on behalf of the task that uses the manager, which can
  cancel it as usual. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  SysUtils, ContextLib, Asyncio, PyErrors;

type
  TAsyncGeneratorContext = class;
  TAsyncContextGenerator = procedure(Ctx: TAsyncGeneratorContext) of object;
  TAsyncContextNestedGenerator = procedure(Ctx: TAsyncGeneratorContext)
    is nested;

  TAsyncGeneratorContext = class(TAbstractContextManager)
  private
    FMethod: TAsyncContextGenerator;
    FNested: TAsyncContextNestedGenerator;
    FArg: Pointer;
    FCoro: ICoroutine;
    FUsed, FEnded, FYielded: Boolean;
    FValue: Pointer;
    { what the coroutine of the generator ended with; the exception goes
      through as a box, so that nothing is freed too early }
    FThrown, FError: IAsyncExc;
    FErrorIsThrown: Boolean;
    procedure Body;
    procedure CheckError;
    function Step(const Thrown: IAsyncExc): Boolean;
    procedure CloseAfter(const Message: string);
  public
    constructor Create(Generator: TAsyncContextGenerator;
      Arg: Pointer = nil); overload;
    constructor Create(Generator: TAsyncContextNestedGenerator;
      Arg: Pointer = nil); overload;
    destructor Destroy; override;
    { for the generator: gives Value to the async with statement, and returns
      when its body has ended }
    procedure YieldValue(Value: Pointer = nil);
    { __aenter__ and __aexit__ }
    function Enter: Pointer; override;
    function Exit(const Exc: TContextExcInfo): Boolean; override;
    { a new object with the same generator and argument }
    function RecreateCm: TAbstractContextManager; override;
    { aclose() of the generator }
    procedure AClose;
    property Arg: Pointer read FArg;
  end;

  TAClosing = class(TClosing);

  TAsyncExitStack = class(TExitStack)
  public
    { enter_async_context }
    function EnterAsyncContext(CM: TAbstractContextManager): Pointer;
    { push_async_exit }
    function PushAsyncExit(CM: TAbstractContextManager):
      TAbstractContextManager; overload;
    function PushAsyncExit(Func: TExitFunc): TExitFunc; overload;
    { push_async_callback }
    function PushAsyncCallback(Proc: TCallbackProc;
      Arg: Pointer = nil): TCallbackProc;
    { aclose }
    procedure AClose;
  end;

implementation

{ ---- the generator ---- }

constructor TAsyncGeneratorContext.Create(Generator: TAsyncContextGenerator;
  Arg: Pointer);
begin
  inherited Create;
  FMethod := Generator;
  FArg := Arg;
end;

constructor TAsyncGeneratorContext.Create(
  Generator: TAsyncContextNestedGenerator; Arg: Pointer);
begin
  inherited Create;
  FNested := Generator;
  FArg := Arg;
end;

destructor TAsyncGeneratorContext.Destroy;
begin
  { what is left of the generator runs now; its errors have nowhere to go }
  try
    if FCoro <> nil then
      FCoro.Close;
  except
  end;
  FCoro := nil;
  inherited Destroy;
end;

procedure TAsyncGeneratorContext.Body;
var
  Text: string;
begin
  try
    if Assigned(FMethod) then
      FMethod(Self)
    else
      FNested(Self);
  except
    on E: Exception do
    begin
      { the exception of YieldValue has the text of the box itself, and not
        only an equal one }
      if FThrown <> nil then
      begin
        Text := FThrown.Exc.Message;
        FErrorIsThrown := (E.ClassType = FThrown.Exc.ClassType) and
          (Pointer(E.Message) = Pointer(Text));
      end;
      raise;
    end;
  end;
end;

procedure TAsyncGeneratorContext.YieldValue(Value: Pointer);
begin
  if (FCoro = nil) or (FCoro.Impl.State <> csRunning) then
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create('yield outside of the generator');
  FValue := Value;
  FYielded := True;
  { give way to Step, which sees FYielded }
  Asyncio.AsyncSleep(0);
end;

procedure TAsyncGeneratorContext.CheckError;
var
  E: IAsyncExc;
begin
  E := FError;
  FError := nil;
  if E <> nil then
    E.RaiseIt;
end;

{ anext(gen), or gen.athrow(Thrown): True when the generator yields, False
  when it ends (StopAsyncIteration) or raises }
function TAsyncGeneratorContext.Step(const Thrown: IAsyncExc): Boolean;
var
  Fut: IAsyncFuture;
  Throw: IAsyncExc;
begin
  FErrorIsThrown := False;
  FError := nil;
  if FEnded then
  begin
    { an ended generator raises what is thrown into it }
    FError := Thrown;
    FErrorIsThrown := Thrown <> nil;
    System.Exit(False);
  end;
  if not AsyncInCoroutine then
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create('await outside of a coroutine');
  if FCoro = nil then
    FCoro := Asyncio.Coro(@Body, 'asynccontextmanager');
  FThrown := Thrown;
  Throw := Thrown;
  while True do
  begin
    FYielded := False;
    if FCoro.Impl.Step(Throw, Fut) <> srYielded then
    begin
      FEnded := True;
      FError := FCoro.Impl.Error;
      FCoro := nil;
      FThrown := nil;
      System.Exit(False);
    end;
    if FYielded then
      System.Exit(True);
    { The generator waits for a future, or only gives way. The task that runs
      this coroutine does the same. }
    Throw := nil;
    try
      if Fut = nil then
        Asyncio.AsyncSleep(0)
      else
        Asyncio.Await(Fut);
    except
      on E: Exception do
        { The generator reads the result or the exception of its future
          itself. All else was thrown into the task, such as a
          cancellation. }
        if (Fut = nil) or not Fut.Done or
            ((E is EAsyncCancelledError) and not Fut.Cancelled) then
          Throw := Asyncio.AsyncBoxCopy(E);
    end;
  end;
end;

function TAsyncGeneratorContext.Enter: Pointer;
begin
  { these objects work once, for one async with statement }
  if FUsed then
    { DOWNPORT: raise -> error code }
    raise EPyAttributeError.Create(
      '''_AsyncGeneratorContextManager'' object has no attribute ''args''');
  FUsed := True;
  if Step(nil) then
    System.Exit(FValue);
  CheckError;
  { DOWNPORT: raise -> error code }
  raise EPyRuntimeError.Create('generator didn''t yield');
end;

procedure TAsyncGeneratorContext.CloseAfter(const Message: string);
begin
  { Python raises the error first and closes the generator in the finally
    part, where another error takes the place of the first. The other order
    does the same without an exception that is replaced, which Free Pascal
    would not free. }
  AClose;
  { DOWNPORT: raise -> error code }
  raise EPyRuntimeError.Create(Message);
end;

function TAsyncGeneratorContext.Exit(const Exc: TContextExcInfo): Boolean;
var
  Thrown: IAsyncExc;
begin
  Result := False;
  if not Exc.HasExc then
  begin
    if Step(nil) then
      CloseAfter('generator didn''t stop');
    CheckError;
    System.Exit;
  end;
  if Exc.ExcObj <> nil then
    Thrown := Asyncio.AsyncBoxCopy(Exc.ExcObj)
  else
    { Need to force instantiation }
    Thrown := TAsyncExc.Create(
      ExceptClass(Exc.ExcClass).Create(Exc.ExcMessage));
  { a text of its own, by which Body knows the exception again }
  Thrown.Exc.Message := Copy(Thrown.Exc.Message, 1, MaxInt);
  if Step(Thrown) then
    CloseAfter('generator didn''t stop after athrow()');
  { it ended without an exception, so it has dealt with the one from the
    body }
  if FError = nil then
    System.Exit(True);
  { only re-raise if it's *not* the exception that was passed to throw(),
    because Exit must not raise an exception unless Exit itself failed }
  if FErrorIsThrown then
  begin
    FError := nil;
    System.Exit(False);
  end;
  CheckError;
end;

function TAsyncGeneratorContext.RecreateCm: TAbstractContextManager;
begin
  if Assigned(FMethod) then
    Result := TAsyncGeneratorContext.Create(FMethod, FArg)
  else
    Result := TAsyncGeneratorContext.Create(FNested, FArg);
end;

procedure TAsyncGeneratorContext.AClose;
begin
  { one that has not started has nothing to clean up }
  if (FCoro = nil) or FEnded then
  begin
    FEnded := True;
    System.Exit;
  end;
  if Step(TAsyncExc.Create(EAsyncGeneratorExit.Create(''))) then
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create('async generator ignored GeneratorExit');
  if (FError <> nil) and (FError.Exc is EAsyncGeneratorExit) then
    FError := nil;
  CheckError;
end;

{ ---- AsyncExitStack ---- }

function TAsyncExitStack.EnterAsyncContext(
  CM: TAbstractContextManager): Pointer;
begin
  if CM = nil then
    { DOWNPORT: raise -> error code }
    raise EContextError.Create('''builtins.NoneType'' object does not ' +
      'support the asynchronous context manager protocol');
  Result := EnterContext(CM);
end;

function TAsyncExitStack.PushAsyncExit(
  CM: TAbstractContextManager): TAbstractContextManager;
begin
  Result := Push(CM);
end;

function TAsyncExitStack.PushAsyncExit(Func: TExitFunc): TExitFunc;
begin
  Result := Push(Func);
end;

function TAsyncExitStack.PushAsyncCallback(Proc: TCallbackProc;
  Arg: Pointer): TCallbackProc;
begin
  Result := Callback(Proc, Arg);
end;

procedure TAsyncExitStack.AClose;
begin
  Close;
end;

end.
