program test_ContextGen;

{ Tests of the units ContextGen and ContextAsync. The scripts and their
  results come from CPython 3.12 (src/contextgen_goldens.py). Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyErrors, ContextLib, Asyncio, ContextGen, ContextAsync;

{$I contextgen_goldens.inc}

type
  { runs one script, as src/contextgen_goldens.py does }
  TScript = class
  private
    FAsync: Boolean;
    FLog: string;
    FSetup, FHandler, FAfter, FBody, FUse: string;
    FSync: TGeneratorContext;
    FAsyncCtx: TAsyncGeneratorContext;
    procedure Log(const S: string);
    procedure Wait;
    procedure YieldIt(Value: PtrInt);
    procedure Guarded;
    procedure Generate;
    procedure SyncGen(Ctx: TGeneratorContext);
    procedure AsyncGen(Ctx: TAsyncGeneratorContext);
    function Make: TAbstractContextManager;
    procedure Fail;
    procedure WithBody(Arg, Entered: Pointer);
    procedure StackBody(Arg, Entered: Pointer);
    procedure Decorated(Arg: Pointer);
    function Below(const Exc: TContextExcInfo): Boolean;
    procedure Use;
  public
    { the log and the outcome }
    function Run(const Parts: string; IsAsync: Boolean): string;
  end;

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

function ErrorText(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName + '(' + E.Message + ')'
  else
    Result := E.ClassName + '(' + E.Message + ')';
end;

procedure TScript.Log(const S: string);
begin
  if FLog <> '' then
    FLog := FLog + ';';
  FLog := FLog + S;
end;

procedure TScript.Wait;
begin
  if FAsync then
    Asyncio.AsyncSleep(0);
end;

procedure TScript.YieldIt(Value: PtrInt);
begin
  if FAsync then
    FAsyncCtx.YieldValue(Pointer(Value))
  else
    FSync.YieldValue(Pointer(Value));
end;

{ the first yield, with one of the handlers around it }
procedure TScript.Guarded;
var
  Same: Exception;
begin
  case FHandler of
    'none': YieldIt(7);
    'finally':
      try
        YieldIt(7);
      finally
        Log('finally');
        Wait;
      end;
    'swallow':
      try
        YieldIt(7);
      except
        on E: Exception do
        begin
          Wait;
          Log('caught ' + ErrorText(E));
        end;
      end;
    'reraise':
      try
        YieldIt(7);
      except
        on E: Exception do
        begin
          Log('caught ' + ErrorText(E));
          Wait;
          raise;
        end;
      end;
    'new':
      try
        YieldIt(7);
      except
        raise EPyTypeError.Create('new');
      end;
    'same':
      begin
        Same := nil;
        try
          YieldIt(7);
        except
          on E: Exception do
            Same := ExceptClass(E.ClassType).Create(E.Message);
        end;
        if Same <> nil then
        begin
          Log('again');
          raise Same;
        end;
      end;
  else
    try
      YieldIt(7);
    except
      on E: EPyValueError do
        Log('only');
    end;
  end;
end;

procedure TScript.Generate;
begin
  Log('start');
  Wait;
  if FSetup = 'raise' then
    raise EPyLookupError.Create('setup');
  if FSetup = 'noyield' then
    Exit;
  Guarded;
  Log('after');
  Wait;
  case FAfter of
    'raise': raise EPyLookupError.Create('after');
    'yield':
      begin
        YieldIt(8);
        Log('never');
      end;
    'dirty':
      try
        YieldIt(8);
      finally
        Wait;
        raise EPyTypeError.Create('cleanup');
      end;
    'stubborn':
      begin
        try
          YieldIt(8);
        except
          on E: EPyError do
            Log('closed by ' + E.PyName);
        end;
        YieldIt(9);
      end;
  end;
end;

procedure TScript.SyncGen(Ctx: TGeneratorContext);
begin
  FSync := Ctx;
  Generate;
end;

procedure TScript.AsyncGen(Ctx: TAsyncGeneratorContext);
begin
  FAsyncCtx := Ctx;
  Generate;
end;

function TScript.Make: TAbstractContextManager;
begin
  if FAsync then
    Result := TAsyncGeneratorContext.Create(@AsyncGen)
  else
    Result := TGeneratorContext.Create(@SyncGen);
end;

procedure TScript.Fail;
begin
  case FBody of
    'ValueError': raise EPyValueError.Create('body');
    'KeyError': raise EPyKeyError.Create('body');
    'RuntimeError': raise EPyRuntimeError.Create('body');
  end;
end;

procedure TScript.WithBody(Arg, Entered: Pointer);
begin
  Log('body ' + IntToStr(PtrInt(Entered)));
  Wait;
  Fail;
end;

function TScript.Below(const Exc: TContextExcInfo): Boolean;
begin
  if Exc.HasExc then
    Log('below ' + ErrorText(Exc.ExcObj))
  else
    Log('below None');
  Result := False;
end;

{ Arg is the manager to enter, Entered the stack }
procedure TScript.StackBody(Arg, Entered: Pointer);
var
  Value: Pointer;
  Manager: TAbstractContextManager;
begin
  Manager := TAbstractContextManager(Arg);
  TExitStack(Entered).Push(@Below);
  if FAsync then
    Value := TAsyncExitStack(Entered).EnterAsyncContext(Manager)
  else
    Value := TExitStack(Entered).EnterContext(Manager);
  Log('body ' + IntToStr(PtrInt(Value)));
  Fail;
end;

procedure TScript.Decorated(Arg: Pointer);
begin
  Log('call');
  Wait;
  Fail;
end;

procedure TScript.Use;
var
  Manager: TAbstractContextManager;
  Stack: TExitStack;
  Func: TDecorated;
begin
  Manager := Make;
  Stack := nil;
  Func := nil;
  try
    case FUse of
      'with': ContextLib.RunContext(Manager, @WithBody, nil);
      'stack':
        begin
          if FAsync then
            Stack := TAsyncExitStack.Create
          else
            Stack := TExitStack.Create;
          ContextLib.RunContext(Stack, @StackBody, Manager);
        end;
    else
      Func := TDecorated.Create(Manager, @Decorated);
      Func.Call;
      Log('second');
      Func.Call;
    end;
  finally
    Func.Free;
    Stack.Free;
    Manager.Free;
  end;
end;

function TScript.Run(const Parts: string; IsAsync: Boolean): string;
var
  Words: TStringArray;
begin
  Words := Parts.Split([' ']);
  FSetup := Words[0];
  FHandler := Words[1];
  FAfter := Words[2];
  FBody := Words[3];
  FUse := Words[4];
  FAsync := IsAsync;
  FLog := '';
  try
    if IsAsync then
      Asyncio.AsyncRun(Asyncio.Coro(@Use))
    else
      Use;
    Result := FLog + '|ok';
  except
    on E: Exception do
      Result := FLog + '|' + ErrorText(E);
  end;
end;

procedure TestGoldens;
var
  Script: TScript;
  I: Integer;
  P: TStringArray;
  Got: string;
begin
  Script := TScript.Create;
  try
    for I := 0 to High(Goldens) do
    begin
      P := Goldens[I].Split(['|']);
      Got := Script.Run(P[0], False);
      Check(Got = P[1] + '|' + P[2], P[0] + ': expected ' + P[1] + '|' +
        P[2] + ', got ' + Got);
      Got := Script.Run(P[0], True);
      Check(Got = P[3] + '|' + P[4], 'async ' + P[0] + ': expected ' +
        P[3] + '|' + P[4] + ', got ' + Got);
    end;
  finally
    Script.Free;
  end;
end;

{ the rest of the protocol }
procedure TestUse;
var
  Trace: string;
  Manager: TGeneratorContext;

  procedure Gen(Ctx: TGeneratorContext);
  begin
    Trace := Trace + 'in ' + string(PChar(Ctx.Arg)) + ';';
    try
      Ctx.YieldValue(Ctx.Arg);
    finally
      Trace := Trace + 'out;';
    end;
  end;

begin
  Trace := '';
  Manager := TGeneratorContext.Create(@Gen, PChar('x'));
  Check(Manager.Enter = Manager.Arg, 'the value of the yield');
  Check(not Manager.Exit(ContextLib.EmptyExcInfo), 'exit gives False');
  Check(Trace = 'in x;out;', 'a nested generator with an argument');
  try
    Manager.Enter;
    Check(False, 'the second use raises (no exception)');
  except
    on E: EPyAttributeError do
      Check(E.Message = '''_GeneratorContextManager'' object has no ' +
        'attribute ''args''', 'the second use raises');
  end;
  try
    Manager.YieldValue;
    Check(False, 'yield from outside raises (no exception)');
  except
    on E: EPyRuntimeError do
      Check(True, 'yield from outside raises');
  end;
  Manager.Free;

  { one that is entered and then dropped }
  Trace := '';
  Manager := TGeneratorContext.Create(@Gen, PChar('y'));
  Manager.Enter;
  Manager.Free;
  Check(Trace = 'in y;out;', 'free closes the generator');
end;

{ a future and a cancellation inside an asynchronous generator }
procedure TestWaiting;
var
  Trace: string;

  procedure Gen(Ctx: TAsyncGeneratorContext);
  begin
    Asyncio.AsyncSleep(0.001);
    Trace := Trace + 'in;';
    try
      Ctx.YieldValue(nil);
    finally
      Trace := Trace + 'cleanup;';
      Asyncio.AsyncSleep(0.001);
      Trace := Trace + 'out;';
    end;
  end;

  procedure Slow(Ctx: TAsyncGeneratorContext);
  begin
    Trace := Trace + 'slow;';
    try
      Asyncio.AsyncSleep(100);
    except
      on E: EAsyncCancelledError do
      begin
        Trace := Trace + 'cancelled;';
        raise;
      end;
    end;
    Ctx.YieldValue(nil);
  end;

  { the future raises inside the generator }
  procedure Failing(Ctx: TAsyncGeneratorContext);
  var
    Fut: IAsyncFuture;
  begin
    Fut := Asyncio.AsyncGetRunningLoop.CreateFuture;
    Fut.SetException(EPyValueError.Create('from the future'));
    try
      Asyncio.Await(Fut);
    except
      on E: EPyValueError do
        Trace := Trace + E.Message + ';';
    end;
    Ctx.YieldValue(nil);
  end;

  procedure Main;
  var
    Manager: TAsyncGeneratorContext;

    procedure EnterSlow;
    begin
      Manager.Enter;
    end;

  var
    Task: IAsyncTask;
  begin
    Manager := TAsyncGeneratorContext.Create(@Gen);
    Manager.Enter;
    Trace := Trace + 'body;';
    Manager.Exit(ContextLib.EmptyExcInfo);
    Manager.Free;

    Manager := TAsyncGeneratorContext.Create(@Slow);
    Task := Asyncio.AsyncCreateTask(Asyncio.Coro(@EnterSlow));
    Asyncio.AsyncSleep(0.002);
    Task.Cancel;
    try
      Asyncio.Await(Task);
    except
      on E: EAsyncCancelledError do
        Trace := Trace + 'task ended;';
    end;
    Manager.Free;

    Manager := TAsyncGeneratorContext.Create(@Failing);
    Manager.Enter;
    Manager.Exit(ContextLib.EmptyExcInfo);
    Manager.Free;
  end;

begin
  Trace := '';
  Asyncio.AsyncRun(Asyncio.Coro(@Main));
  Check(Trace = 'in;body;cleanup;out;slow;cancelled;task ended;' +
    'from the future;', 'waiting in a generator, got ' + Trace);
end;

begin
  PassCount := 0;
  FailCount := 0;
  TestUse;
  TestWaiting;
  TestGoldens;
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
