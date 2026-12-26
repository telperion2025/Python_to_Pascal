unit UnitTestAsync;

{ UnitTestAsync - tests of asynchronous code: IsolatedAsyncioTestCase
  (Lib/unittest/async_case.py) and AsyncMock (of Lib/unittest/mock.py) of
  CPython 3.12.

  Copyright (C) 2007-2012 Michael Foord & the mock team and the Python
  Software Foundation (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt).

  A test is written as for the unit UnitTest. Each one has an event loop of
  its own, and may wait with the routines of the unit Asyncio:

    type
      TTestClient = class(TIsolatedAsyncioTestCase)
      protected
        procedure AsyncSetUp; override;
      published
        procedure TestFetch;
      end;

    procedure TTestClient.TestFetch;
    begin
      Asyncio.AsyncSleep(0.1);
      AssertEqual('data', FClient.Fetch);
    end;

  Differences from Python:
  - Every test is run as a coroutine, as "async def" has no counterpart in
    Pascal. SetUp, TearDown and the methods given to AddCleanup are not, as
    in Python; AsyncSetUp, AsyncTearDown and those given to AddAsyncCleanup
    are.
  - EnterAsyncContext takes a manager of the unit ContextLib whose Enter and
    Exit may wait, and frees it after its Exit.
  - "await f(x)" is just a call in the unit Asyncio, so TAsyncMock.Call
    calls the mock and awaits the result. Start only calls it, and gives an
    object to await later.
  - A mock that a TAsyncMock makes for a name of its spec is a TMock, as in
    Python.
  - Programs using this unit must list cthreads first in their uses clause
    on Unix. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Pickle, ContextLib, Asyncio, PyArgs,
  UnitTest, Mock;

type
  TIsolatedAsyncioTestCase = class(TTestCase)
  private
    FRunner: TAsyncRunner;
    FContext: IAsyncContext;
    FCleanup: TTestCleanup;
    procedure RunAsync(Method: TTestMethod);
    procedure RunSync(Method: TTestMethod);
    procedure InContext(Arg: Pointer);
    procedure DoCleanup;
    procedure SetUpRunner;
    procedure TearDownRunner;
  protected
    procedure CallSetUp; override;
    procedure CallTestMethod; override;
    procedure CallTearDown; override;
    procedure CallCleanup(const Cleanup: TTestCleanup); override;
    { after SetUp and before TearDown }
    procedure AsyncSetUp; virtual;
    procedure AsyncTearDown; virtual;
  public
    constructor Create(const AMethodName: string = 'RunTest'); override;
    destructor Destroy; override;
    procedure AddAsyncCleanup(Method: TTestMethod); overload;
    procedure AddAsyncCleanup(Proc: TProcedure); overload;
    function EnterAsyncContext(CM: TAbstractContextManager): Pointer;
    procedure Run(AResult: TTestResult); override;
    procedure Debug; override;
  end;

  { StopAsyncIteration: a list of side effects has run out }
  EMockStopAsyncIteration = class(EPyError)
  public
    function PyName: string; override;
  end;

  TAsyncMock = class;

  { what a call returns before it is awaited; it belongs to the mock }
  TMockAwaitable = class
  private
    FMock: TAsyncMock;
    FCall: TMockCall;
    FDone: Boolean;
    FValue: TPickleValue;
    procedure Body;
  public
    { Runs it to its end; once only }
    function Await: TPickleValue;
    { for AsyncCreateTask and AsyncGather; the value is in Value then }
    function Coroutine: ICoroutine;
    property Value: TPickleValue read FValue;
  end;

  TAsyncMock = class(TMock)
  private
    FAwaits: TMockCalls;
    FStarted: TFPList;
    function GetAwaitArgs: TMockCall;
    procedure RequireOnce;
  protected
    function ExecuteCall(const ACall: TMockCall): TPickleValue; override;
    function ChildClass(const AName: string): TMockClass; override;
    function KindName: string; override;
    procedure ForgetCalls; override;
  public
    destructor Destroy; override;
    { mock(...) without await }
    function Start(const Args: array of TPickleValue): TMockAwaitable;
      overload;
    function Start(const Args,
      Kwargs: array of TPickleValue): TMockAwaitable; overload;

    function AwaitCount: Integer;
    { The last await; EPyTypeError when there was none }
    property AwaitArgs: TMockCall read GetAwaitArgs;
    property AwaitArgsList: TMockCalls read FAwaits;

    procedure AssertAwaited;
    procedure AssertAwaitedOnce;
    procedure AssertNotAwaited;
    procedure AssertAwaitedWith(const Args: array of TPickleValue); overload;
    procedure AssertAwaitedWith(const Args,
      Kwargs: array of TPickleValue); overload;
    procedure AssertAwaitedOnceWith(const Args: array of TPickleValue);
      overload;
    procedure AssertAwaitedOnceWith(const Args,
      Kwargs: array of TPickleValue); overload;
    procedure AssertAnyAwait(const Args: array of TPickleValue); overload;
    procedure AssertAnyAwait(const Args,
      Kwargs: array of TPickleValue); overload;
    procedure AssertHasAwaits(const Calls: array of TMockCall;
      AnyOrder: Boolean = False);
  end;

implementation

{ ---- TIsolatedAsyncioTestCase ---- }

constructor TIsolatedAsyncioTestCase.Create(const AMethodName: string);
begin
  inherited Create(AMethodName);
  { SetUp, the test and TearDown share their context variables }
  FContext := Asyncio.AsyncCopyContext;
end;

destructor TIsolatedAsyncioTestCase.Destroy;
begin
  FRunner.Free;
  inherited Destroy;
end;

procedure TIsolatedAsyncioTestCase.AsyncSetUp;
begin
end;

procedure TIsolatedAsyncioTestCase.AsyncTearDown;
begin
end;

{ _callAsync: the event loop runs until the method has ended }
procedure TIsolatedAsyncioTestCase.RunAsync(Method: TTestMethod);
begin
  FRunner.Run(Asyncio.Coro(Method), FContext);
end;

{ the address of a method, for the callback of the context }
type
  PTestMethod = ^TTestMethod;

procedure TIsolatedAsyncioTestCase.InContext(Arg: Pointer);
begin
  PTestMethod(Arg)^();
end;

{ context.run(method) }
procedure TIsolatedAsyncioTestCase.RunSync(Method: TTestMethod);
begin
  FContext.Context.Run(@InContext, @Method);
end;

procedure TIsolatedAsyncioTestCase.CallSetUp;
begin
  { so that SetUp can ask for the event loop }
  FRunner.GetLoop;
  RunSync(@SetUp);
  RunAsync(@AsyncSetUp);
end;

procedure TIsolatedAsyncioTestCase.CallTestMethod;
begin
  RunAsync(@RunTest);
end;

procedure TIsolatedAsyncioTestCase.CallTearDown;
begin
  RunAsync(@AsyncTearDown);
  RunSync(@TearDown);
end;

procedure TIsolatedAsyncioTestCase.DoCleanup;
begin
  inherited CallCleanup(FCleanup);
end;

procedure TIsolatedAsyncioTestCase.CallCleanup(const Cleanup: TTestCleanup);
begin
  FCleanup := Cleanup;
  if Cleanup.IsAsync then
    RunAsync(@DoCleanup)
  else
    RunSync(@DoCleanup);
end;

procedure TIsolatedAsyncioTestCase.AddAsyncCleanup(Method: TTestMethod);
var
  Cleanup: TTestCleanup;
begin
  Cleanup := Default(TTestCleanup);
  Cleanup.Method := Method;
  Cleanup.IsAsync := True;
  PushCleanup(Cleanup);
end;

procedure TIsolatedAsyncioTestCase.AddAsyncCleanup(Proc: TProcedure);
var
  Cleanup: TTestCleanup;
begin
  Cleanup := Default(TTestCleanup);
  Cleanup.Proc := Proc;
  Cleanup.IsAsync := True;
  PushCleanup(Cleanup);
end;

function TIsolatedAsyncioTestCase.EnterAsyncContext(
  CM: TAbstractContextManager): Pointer;
var
  Cleanup: TTestCleanup;
begin
  try
    Result := CM.Enter;
  except
    { it was not entered, so it is not left }
    CM.Free;
    raise;
  end;
  Cleanup := Default(TTestCleanup);
  Cleanup.Manager := CM;
  Cleanup.IsAsync := True;
  PushCleanup(Cleanup);
end;

procedure TIsolatedAsyncioTestCase.SetUpRunner;
begin
  FRunner := TAsyncRunner.Create(adOn);
end;

procedure TIsolatedAsyncioTestCase.TearDownRunner;
begin
  { closes the loop }
  FreeAndNil(FRunner);
end;

procedure TIsolatedAsyncioTestCase.Run(AResult: TTestResult);
begin
  SetUpRunner;
  try
    inherited Run(AResult);
  finally
    TearDownRunner;
  end;
end;

procedure TIsolatedAsyncioTestCase.Debug;
begin
  SetUpRunner;
  try
    inherited Debug;
  finally
    TearDownRunner;
  end;
end;

{ ---- TAsyncMock ---- }

function EMockStopAsyncIteration.PyName: string;
begin
  Result := 'StopAsyncIteration';
end;

function TMockAwaitable.Await: TPickleValue;
begin
  if FDone then
    raise EPyRuntimeError.Create('cannot reuse already awaited coroutine');
  FDone := True;
  FValue := FMock.ExecuteCall(FCall);
  Result := FValue;
end;

procedure TMockAwaitable.Body;
begin
  Await;
end;

function TMockAwaitable.Coroutine: ICoroutine;
begin
  Result := Asyncio.Coro(@Body, 'AsyncMockMixin._execute_mock_call');
end;

destructor TAsyncMock.Destroy;
var
  I: Integer;
begin
  if FStarted <> nil then
    for I := 0 to FStarted.Count - 1 do
      TObject(FStarted[I]).Free;
  FStarted.Free;
  inherited Destroy;
end;

{ the await is noted first; it may raise after that }
function TAsyncMock.ExecuteCall(const ACall: TMockCall): TPickleValue;
begin
  SetLength(FAwaits, Length(FAwaits) + 1);
  FAwaits[High(FAwaits)] := ACall;
  try
    Result := inherited ExecuteCall(ACall);
  except
    { PEP 479: a StopIteration cannot leave a coroutine }
    on EMockStopIteration do
      raise EMockStopAsyncIteration.Create('');
  end;
end;

function TAsyncMock.ChildClass(const AName: string): TMockClass;
begin
  if (AName <> '') and SpecHas(AName) then
    Result := TMock
  else
    Result := TAsyncMock;
end;

function TAsyncMock.KindName: string;
begin
  Result := 'AsyncMock';
end;

procedure TAsyncMock.ForgetCalls;
begin
  inherited ForgetCalls;
  FAwaits := nil;
end;

function TAsyncMock.Start(const Args,
  Kwargs: array of TPickleValue): TMockAwaitable;
begin
  Result := TMockAwaitable.Create;
  if FStarted = nil then
    FStarted := TFPList.Create;
  FStarted.Add(Result);
  Result.FMock := Self;
  Result.FCall := Mock.MockCall(Args, Kwargs);
  { the call counts even if nobody awaits it }
  IncrementCall(Result.FCall);
end;

function TAsyncMock.Start(const Args: array of TPickleValue): TMockAwaitable;
begin
  Result := Start(Args, []);
end;

function TAsyncMock.AwaitCount: Integer;
begin
  Result := Length(FAwaits);
end;

function TAsyncMock.GetAwaitArgs: TMockCall;
begin
  if FAwaits = nil then
    raise EPyTypeError.Create('''NoneType'' object is not subscriptable');
  Result := FAwaits[High(FAwaits)];
end;

procedure Refuse(const Msg: string);
begin
  raise EPyAssertionError.Create(Msg);
end;

{ how the messages call a mock without a name }
function NameOr(const Name: string): string;
begin
  Result := Name;
  if Result = '' then
    Result := 'mock';
end;

procedure TAsyncMock.AssertAwaited;
begin
  if AwaitCount = 0 then
    Refuse('Expected ' + NameOr(MockName) + ' to have been awaited.');
end;

procedure TAsyncMock.RequireOnce;
begin
  if AwaitCount <> 1 then
    Refuse(Format('Expected %s to have been awaited once. Awaited %d times.',
      [NameOr(MockName), AwaitCount]));
end;

procedure TAsyncMock.AssertAwaitedOnce;
begin
  RequireOnce;
end;

procedure TAsyncMock.AssertNotAwaited;
begin
  if AwaitCount <> 0 then
    Refuse(Format('Expected %s to not have been awaited. Awaited %d times.',
      [NameOr(MockName), AwaitCount]));
end;

procedure TAsyncMock.AssertAwaitedWith(const Args,
  Kwargs: array of TPickleValue);
var
  Expected: TMockCall;
begin
  Expected := Mock.MockCall(Args, Kwargs);
  if FAwaits = nil then
    Refuse('Expected await: ' + Signature(Expected) + #10'Not awaited');
  { the last await counts }
  if not Mock.MockCallsEqual(AwaitArgs, Expected) then
    Refuse('expected await not found.'#10'Expected: ' + Signature(Expected) +
      #10'  Actual: ' + Signature(AwaitArgs));
end;

procedure TAsyncMock.AssertAwaitedWith(const Args: array of TPickleValue);
begin
  AssertAwaitedWith(Args, []);
end;

procedure TAsyncMock.AssertAwaitedOnceWith(const Args,
  Kwargs: array of TPickleValue);
begin
  RequireOnce;
  AssertAwaitedWith(Args, Kwargs);
end;

procedure TAsyncMock.AssertAwaitedOnceWith(
  const Args: array of TPickleValue);
begin
  AssertAwaitedOnceWith(Args, []);
end;

procedure TAsyncMock.AssertAnyAwait(const Args,
  Kwargs: array of TPickleValue);
var
  Expected, C: TMockCall;
begin
  Expected := Mock.MockCall(Args, Kwargs);
  for C in FAwaits do
    if Mock.MockCallsEqual(C, Expected) then
      Exit;
  Refuse(Signature(Expected) + ' await not found');
end;

procedure TAsyncMock.AssertAnyAwait(const Args: array of TPickleValue);
begin
  AssertAnyAwait(Args, []);
end;

procedure TAsyncMock.AssertHasAwaits(const Calls: array of TMockCall;
  AnyOrder: Boolean);
var
  I, J: Integer;
  Left, Wanted: TMockCalls;
  Missing: string;
  Count: Integer;
begin
  Wanted := nil;
  SetLength(Wanted, Length(Calls));
  for I := 0 to High(Calls) do
    Wanted[I] := Calls[I];
  { one after the other, without others between them }
  if not AnyOrder then
  begin
    for I := 0 to Length(FAwaits) - Length(Calls) do
      if Mock.MockCallListsEqual(Copy(FAwaits, I, Length(Calls)), Calls) then
        Exit;
    Refuse('Awaits not found.'#10'Expected: ' + Mock.MockCallsRepr(Wanted) +
      #10'Actual: ' + Mock.MockCallsRepr(FAwaits));
  end;
  { a copy, from which each await found is taken away }
  Left := Copy(FAwaits);
  Missing := '';
  Count := 0;
  for I := 0 to High(Wanted) do
  begin
    J := 0;
    while (J < Length(Left)) and
      not Mock.MockCallsEqual(Left[J], Wanted[I]) do
      Inc(J);
    if J < Length(Left) then
      System.Delete(Left, J, 1)
    else
    begin
      if Count > 0 then
        Missing := Missing + ', ';
      Missing := Missing + Mock.MockCallRepr(Wanted[I]);
      Inc(Count);
    end;
  end;
  if Count = 0 then
    Exit;
  { a tuple with one item }
  if Count = 1 then
    Missing := Missing + ',';
  Refuse('(' + Missing + ') not all found in await list');
end;

end.
