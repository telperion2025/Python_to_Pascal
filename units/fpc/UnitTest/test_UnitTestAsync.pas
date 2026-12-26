program test_UnitTestAsync;

{ Tests of UnitTestAsync, and of the parts of UnitTest that keep the output
  or enter contexts, against results recorded from CPython 3.12
  (src/unittest_async_goldens.py), and of the handling of Ctrl-C. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, Pickle, ContextLib, ContextVars, Json,
  Re, Signal, Tempfile, TestKit, Asyncio, PyArgs, UnitTest, Mock, UnitTestAsync;

{$I async_goldens.inc}

var
  Log: string;
  { a context variable: the last thing that happened in its context }
  Var1: TContextVar;

procedure LogLine(const S: string);
begin
  if Log <> '' then
    Log := Log + '|';
  Log := Log + S;
end;

type
  { gives way to the event loop first, if IsAsync }
  TManager = class(TAbstractContextManager)
  private
    FName: string;
    FFails, FAsync: Boolean;
  public
    constructor Create(const AName: string; IsAsync: Boolean = False;
      Fails: Boolean = False);
    function Enter: Pointer; override;
    function Exit(const Exc: TContextExcInfo): Boolean; override;
  end;

  TAsyncOrder = class(TIsolatedAsyncioTestCase)
  private
    procedure Clean;
    procedure Later;
    procedure SubTestOf(I: Integer);
  protected
    procedure AsyncSetUp; override;
    procedure AsyncTearDown; override;
  public
    class procedure Configure(Marks: TTestMarks); override;
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure test_a;
    procedure test_context;
    procedure test_error;
    procedure test_fail;
    procedure test_skip;
    procedure test_subtests;
    procedure test_wrong;
  end;

  TAsyncBadSetUp = class(TIsolatedAsyncioTestCase)
  protected
    procedure AsyncSetUp; override;
  published
    procedure test_x;
  end;

  TAsyncBadCleanup = class(TIsolatedAsyncioTestCase)
  private
    procedure Bad;
    procedure First;
  published
    procedure test_x;
  end;

  TContexts = class(TTestCase)
  public
    class procedure SetUpClass; override;
  published
    procedure test_a;
    procedure test_b;
  end;

  TEquality = class(TTestCase)
  private
    procedure Near(const First, Second: TPickleValue; const Msg: string);
  published
    procedure test_equal;
  end;

  TOutput = class(TTestCase)
  private
    procedure SubTestOf(I: Integer);
  public
    class procedure SetUpClass; override;
    class procedure TearDownClass; override;
    class procedure Configure(Marks: TTestMarks); override;
  published
    procedure test_error;
    procedure test_expected;
    procedure test_pass;
    procedure test_subtests;
    procedure test_z_open;
  end;

  TBadOutput = class(TTestCase)
  public
    class procedure SetUpClass; override;
  published
    procedure test_x;
  end;

  { sends itself Ctrl-C }
  TInterrupted = class(TTestCase)
  published
    procedure test_1;
    procedure test_2;
  end;

constructor TManager.Create(const AName: string; IsAsync, Fails: Boolean);
begin
  inherited Create;
  FName := AName;
  FAsync := IsAsync;
  FFails := Fails;
end;

function TManager.Enter: Pointer;
begin
  if FAsync then
    Asyncio.AsyncSleep(0);
  LogLine('enter ' + FName);
  if FFails then
    raise EPyValueError.Create('enter fails');
  Result := Self;
end;

function TManager.Exit(const Exc: TContextExcInfo): Boolean;
begin
  if FAsync then
    Asyncio.AsyncSleep(0);
  LogLine('exit ' + FName);
  Result := Exc.HasExc and False;
end;

{ the value of the context variable }
function VarText: string;
begin
  Result := Var1.Get.StringValue;
end;

procedure SetVar(const S: string);
begin
  { the token would put the old value back }
  Var1.SetValue(Json.JsonString(S)).Free;
end;

class procedure TAsyncOrder.Configure(Marks: TTestMarks);
begin
  Marks.ExpectFailure('test_wrong');
end;

procedure TAsyncOrder.Clean;
begin
  LogLine('cleanup');
end;

procedure TAsyncOrder.Later;
begin
  Asyncio.AsyncSleep(0);
  LogLine('asyncCleanup ' + VarText);
end;

procedure TAsyncOrder.SetUp;
begin
  LogLine('setUp ' + VarText);
  SetVar('setUp');
  AddCleanup(@Clean);
end;

procedure TAsyncOrder.AsyncSetUp;
begin
  Asyncio.AsyncSleep(0);
  LogLine('asyncSetUp ' + VarText);
  SetVar('asyncSetUp');
  AddAsyncCleanup(@Later);
end;

procedure TAsyncOrder.AsyncTearDown;
begin
  Asyncio.AsyncSleep(0);
  LogLine('asyncTearDown ' + VarText);
end;

procedure TAsyncOrder.TearDown;
begin
  LogLine('tearDown ' + VarText);
end;

procedure TAsyncOrder.test_a;
begin
  Asyncio.AsyncSleep(0);
  LogLine('a ' + VarText);
  SetVar('a');
end;

procedure TAsyncOrder.test_context;
var
  CM: TManager;
begin
  CM := TManager.Create('plain');
  Check(EnterContext(CM) = Pointer(CM), 'EnterContext gives what Enter does');
  EnterAsyncContext(TManager.Create('async', True));
  LogLine('body');
end;

procedure TAsyncOrder.test_error;
begin
  Asyncio.AsyncSleep(0);
  raise EPyValueError.Create('late');
end;

procedure TAsyncOrder.test_fail;
begin
  Asyncio.AsyncSleep(0);
  AssertEqual(1, 2);
end;

procedure TAsyncOrder.test_skip;
begin
  Asyncio.AsyncSleep(0);
  SkipTest('no network');
end;

procedure TAsyncOrder.SubTestOf(I: Integer);

  procedure Body;
  begin
    Asyncio.AsyncSleep(0);
    AssertNotEqual(I, 1);
  end;

begin
  SubTest(['i', I], @Body);
end;

procedure TAsyncOrder.test_subtests;
var
  I: Integer;
begin
  for I := 0 to 2 do
    SubTestOf(I);
end;

procedure TAsyncOrder.test_wrong;
begin
  EnterAsyncContext(TManager.Create('bad', True, True));
end;

procedure TAsyncBadSetUp.AsyncSetUp;
begin
  raise EPyRuntimeError.Create('asyncSetUp fails');
end;

procedure TAsyncBadSetUp.test_x;
begin
  LogLine('never');
end;

procedure TAsyncBadCleanup.Bad;
begin
  Asyncio.AsyncSleep(0);
  raise EPyRuntimeError.Create('cleanup fails');
end;

procedure TAsyncBadCleanup.First;
begin
  LogLine('first');
end;

procedure TAsyncBadCleanup.test_x;
begin
  AddAsyncCleanup(@Bad);
  AddCleanup(@First);
end;

class procedure TContexts.SetUpClass;
begin
  EnterClassContext(TManager.Create('class'));
end;

procedure TContexts.test_a;
begin
  EnterContext(TManager.Create('one'));
  EnterContext(TManager.Create('two'));
  LogLine('body');
end;

procedure TContexts.test_b;
begin
  EnterContext(TManager.Create('one'));
  EnterContext(TManager.Create('bad', False, True));
end;

procedure TEquality.Near(const First, Second: TPickleValue;
  const Msg: string);
var
  A, B: Int64;
begin
  CheckStr('', Msg, 'no message was given');
  A := PyArgs.PyAsInt(First);
  B := PyArgs.PyAsInt(Second);
  if Abs(A - B) > 1 then
    Fail(Format('%d is far from %d', [A, B]));
end;

procedure TEquality.test_equal;
begin
  AddTypeEqualityFunc(pkInt, @Near);
  AssertEqual(5, 6);
  AssertEqual(5.5, 5.5);
  AssertEqual(5, 8);
end;

class procedure TOutput.Configure(Marks: TTestMarks);
begin
  Marks.ExpectFailure('test_expected');
end;

class procedure TOutput.SetUpClass;
begin
  Write('in setUpClass'#10);
end;

class procedure TOutput.TearDownClass;
begin
  Write('in tearDownClass'#10);
  raise EPyRuntimeError.Create('tearDownClass fails');
end;

procedure TOutput.test_error;
begin
  Write('some output'#10);
  Write(StdErr, 'some ');
  Flush(StdErr);
  Write(ErrOutput, 'errors'#10);
  raise EPyValueError.Create('bad value');
end;

procedure TOutput.test_expected;
begin
  Write('expected'#10);
  Fail('as said');
end;

procedure TOutput.test_pass;
begin
  Write('nobody sees this'#10);
end;

procedure TOutput.SubTestOf(I: Integer);

  procedure Body;
  begin
    Write('part ', I);
    Fail('no');
  end;

begin
  SubTest(['i', I], @Body);
end;

procedure TOutput.test_subtests;
var
  I: Integer;
begin
  for I := 0 to 1 do
    SubTestOf(I);
end;

procedure TOutput.test_z_open;
begin
  Write('no line end');
  Fail('no');
end;

class procedure TBadOutput.SetUpClass;
begin
  Write('before the error'#10);
  raise EPyRuntimeError.Create('class fails');
end;

procedure TBadOutput.test_x;
begin
end;

procedure SetUpModule;
begin
  Write('in setUpModule'#10);
end;

procedure TearDownModule;
begin
  Write('in tearDownModule'#10);
end;

{ ---- Reports ---- }

{ what F gets while Body runs, by way of a file }
type
  TCapture = record
    Saved: TextRec;
    FileName: string;
  end;

procedure StartCapture(var F: Text; const FileName: string;
  out C: TCapture);
begin
  Flush(F);
  C.Saved := TextRec(F);
  C.FileName := FileName;
  Assign(F, FileName);
  Rewrite(F);
end;

function EndCapture(var F: Text; const C: TCapture): string;
var
  Stream: TFileStream;
begin
  Close(F);
  TextRec(F) := C.Saved;
  Stream := TFileStream.Create(C.FileName, fmOpenRead);
  Result := '';
  SetLength(Result, Stream.Size);
  if Result <> '' then
    Stream.ReadBuffer(Result[1], Length(Result));
  Stream.Free;
end;

procedure TestReports;
var
  N: Integer;
  Dir: string;

  procedure Compare(const Classes: array of TTestCaseClass;
    Verbosity: Integer; Buffer: Boolean);
  var
    Stream: TStringStream;
    Runner: TTextTestRunner;
    Suite: TTestSuite;
    Outcome: TTestResult;
    What, Shown, Errors: string;
    Out1, Err1: TCapture;
  begin
    Log := '';
    What := 'report ' + IntToStr(N);
    Stream := TStringStream.Create('');
    Runner := TTextTestRunner.Create(Stream, Verbosity);
    Runner.Buffer := Buffer;
    Suite := UnitTest.LoadTests(Classes);
    StartCapture(Output, Dir + 'out', Out1);
    StartCapture(StdErr, Dir + 'err', Err1);
    Outcome := Runner.Run(Suite);
    Errors := EndCapture(StdErr, Err1);
    Shown := EndCapture(Output, Out1);
    CheckStr(cReports[N].Text, Re.ReSub('in \d+\.\d+s', 'in 0.000s',
      Stream.DataString), What);
    CheckStr(cReports[N].Log, Log, What + ' log');
    CheckStr(cReports[N].StdOut, Shown, What + ' output');
    CheckStr(cReports[N].StdErr, Errors, What + ' error output');
    Outcome.Free;
    Suite.Free;
    Runner.Free;
    Stream.Free;
    Inc(N);
  end;

begin
  N := 0;
  Dir := IncludeTrailingPathDelimiter(Tempfile.MkdTemp);
  Compare([TAsyncOrder, TAsyncBadSetUp, TAsyncBadCleanup], 2, False);
  Compare([TContexts, TEquality], 2, False);
  UnitTest.SetModuleFixture('test_UnitTestAsync', @SetUpModule,
    @TearDownModule);
  Compare([TOutput, TBadOutput, TContexts], 1, True);
  Compare([TAsyncOrder], 1, True);
  UnitTest.SetModuleFixture('test_UnitTestAsync', nil, nil);
  CheckInt(Length(cReports), N, 'every report compared');
  DeleteFile(Dir + 'out');
  DeleteFile(Dir + 'err');
  RemoveDir(Dir);
end;

{ ---- Contexts of a unit ---- }

procedure TestModuleContext;
var
  Suite: TTestSuite;
  Outcome: TTestResult;
begin
  Log := '';
  UnitTest.EnterModuleContext(TManager.Create('unit'));
  Suite := UnitTest.LoadTests([TContexts]);
  Outcome := TTestResult.Create;
  Suite.Run(Outcome);
  CheckStr('enter unit|enter class|enter one|enter two|body|exit two|' +
    'exit one|enter one|enter bad|exit one|exit class|exit unit', Log,
    'the context of the unit is left last');
  Outcome.Free;
  Suite.Free;
end;

{ ---- Debug: the errors come out ---- }

procedure TestDebug;
var
  Test: TAsyncOrder;
  Got: string;
begin
  Test := TAsyncOrder.Create('test_error');
  Got := '';
  try
    Test.Debug;
  except
    on E: EPyValueError do
      Got := E.Message;
  end;
  CheckStr('late', Got, 'Debug lets the error out');
  Test.Free;
  Log := '';
  Test := TAsyncOrder.Create('test_a');
  Test.Debug;
  CheckStr('setUp none|asyncSetUp setUp|a asyncSetUp|asyncTearDown a|' +
    'tearDown a|asyncCleanup a|cleanup', Log, 'Debug runs all parts');
  Test.Free;
end;

{ ---- Ctrl-C ---- }

procedure TInterrupted.test_1;
begin
  LogLine('one');
  Signal.RaiseSignal(SIG_INT);
  LogLine('still one');
end;

procedure TInterrupted.test_2;
begin
  LogLine('two');
end;

procedure TestInterrupt;
var
  Suite: TTestSuite;
  Outcome: TTestResult;
  Before: TSignalDisposition;
  Got: string;
begin
  Before := Signal.SignalGetSignal(SIG_INT);
  UnitTest.InstallHandler;
  Suite := UnitTest.LoadTests([TInterrupted]);
  Outcome := TTestResult.Create;
  UnitTest.RegisterResult(Outcome);
  { the first one stops the run after the test }
  Log := '';
  Suite.Run(Outcome);
  CheckStr('one|still one', Log, 'the test ends, the next one is not run');
  Check(Outcome.ShouldStop, 'the result was stopped');
  Check(Outcome.WasSuccessful, 'and it has no error');
  { the second one does what it did before }
  Outcome.ShouldStop := False;
  Got := '';
  Log := '';
  try
    Suite.Run(Outcome);
  except
    on E: ESignalKeyboardInterrupt do
      Got := 'KeyboardInterrupt';
  end;
  CheckStr('KeyboardInterrupt', Got, 'the second Ctrl-C ends the run');
  CheckStr('one', Log, 'in the middle of the test');
  Check(UnitTest.RemoveResult(Outcome), 'the result was registered');
  Check(not UnitTest.RemoveResult(Outcome), 'and is not any more');
  UnitTest.RemoveHandler;
  Check(Signal.SignalGetSignal(SIG_INT).Kind = Before.Kind,
    'the old handler is back');
  Outcome.Free;
  Suite.Free;
end;

{ ---- AsyncMock ---- }

var
  LineIndex: Integer = 0;

procedure Note(const Text: string);
begin
  if LineIndex <= High(cMockLines) then
    CheckStr(cMockLines[LineIndex], Re.ReSub('id=''\d+''', 'id=''0''', Text),
      'mock line ' + IntToStr(LineIndex))
  else
    Check(False, 'more mock lines than recorded');
  Inc(LineIndex);
end;

procedure NoteError(E: Exception);
begin
  if E is EPyError then
    Note(EPyError(E).PyName + ': ' + E.Message)
  else
    Note(E.ClassName + ': ' + E.Message);
end;

procedure NoteValue(const V: TPickleValue);
begin
  if V.Kind = pkStr then
    Note(V.StringValue)
  else
    Note(PyArgs.PyRepr(V));
end;

procedure Fails(Body: TTestNested);
begin
  try
    Body();
    Note('None');
  except
    on E: Exception do
      NoteError(E);
  end;
end;

{ await m(...) }
procedure Answer(M: TMock; const Args: array of TPickleValue;
  const Kwargs: array of TPickleValue);
begin
  try
    NoteValue(M.Call(Args, Kwargs));
  except
    on E: Exception do
      NoteError(E);
  end;
end;

procedure Asserts(M: TAsyncMock);

  procedure HasAwaits;
  begin
    M.AssertHasAwaits([Mock.MockCall([1], ['k', 2])]);
  end;

  procedure HasAwaitsAnyOrder;
  begin
    M.AssertHasAwaits([Mock.MockCall([1], ['k', 2])], True);
  end;

  procedure HasThreeAwaits;
  begin
    M.AssertHasAwaits([Mock.MockCall([1], ['k', 2]), Mock.MockCall([7]),
      Mock.MockCall(['x'])], True);
  end;

  procedure AwaitedWith;
  begin
    M.AssertAwaitedWith([1], ['k', 2]);
  end;

  procedure AwaitedOnceWith;
  begin
    M.AssertAwaitedOnceWith([1], ['k', 2]);
  end;

  procedure AnyAwait;
  begin
    M.AssertAnyAwait([1], ['k', 2]);
  end;

  procedure Awaited;
  begin
    M.AssertAwaited;
  end;

  procedure AwaitedOnce;
  begin
    M.AssertAwaitedOnce;
  end;

  procedure NotAwaited;
  begin
    M.AssertNotAwaited;
  end;

begin
  Fails(@Awaited);
  Fails(@AwaitedOnce);
  Fails(@NotAwaited);
  Fails(@AwaitedWith);
  Fails(@AwaitedOnceWith);
  Fails(@AnyAwait);
  Fails(@HasAwaits);
  Fails(@HasAwaitsAnyOrder);
  Fails(@HasThreeAwaits);
  Note(IntToStr(M.AwaitCount));
  Note(Mock.MockCallsRepr(M.AwaitArgsList));
  Note(IntToStr(M.CallCount));
  Note(Mock.MockCallsRepr(M.MockCalls));
end;

function ListOf(const ACall: TMockCall): TPickleValue;
begin
  Result := PyArgs.PyList(ACall.Args);
end;

procedure PlayMocks;
var
  M, Send: TAsyncMock;
  Waiting: TMockAwaitable;
  Task: IAsyncTask;
  I: Integer;

  procedure Other;
  begin
    Note(M['other'].Repr);
  end;

  procedure AwaitAgain;
  begin
    Waiting.Await;
  end;

  function Listed(const ACall: TMockCall): TPickleValue;
  begin
    Result := ListOf(ACall);
  end;

begin
  M := TAsyncMock.Create;
  Note(M.Repr);
  Note(M['foo'].Repr);
  Asserts(M);
  M.ReturnValue := 3;
  Answer(M, [1], ['k', 2]);
  Asserts(M);
  Note(Mock.MockCallRepr(M.AwaitArgs));
  Answer(M, ['x'], []);
  Asserts(M);
  Waiting := M.Start([5]);
  Note(IntToStr(M.CallCount));
  Note(IntToStr(M.AwaitCount));
  NoteValue(Waiting.Await);
  Note(IntToStr(M.AwaitCount));
  try
    AwaitAgain;
    Check(False, 'a second await');
  except
    on E: EPyRuntimeError do
      CheckStr('cannot reuse already awaited coroutine', E.Message,
        'a second await');
  end;
  Waiting := M.Start([6]);
  Task := Asyncio.AsyncCreateTask(Waiting.Coroutine);
  Asyncio.Await(Task);
  NoteValue(Waiting.Value);
  Note(Mock.MockCallRepr(M.AwaitArgs));
  M.ResetMock;
  Asserts(M);
  M.Free;

  M := TAsyncMock.Create('gate');
  Note(M.Repr);
  Send := M['send'] as TAsyncMock;
  Note(Send.Repr);
  Answer(Send, ['a'], []);
  Note(Mock.MockCallsRepr(M.MockCalls));
  Asserts(Send);
  Send.SetSideEffect([1, Mock.MockRaise(EPyValueError, 'bad'),
    Mock.MockDefault]);
  Send.ReturnValue := 'default';
  for I := 0 to 3 do
    Answer(Send, [I], []);
  Note(IntToStr(Send.AwaitCount));
  Send.SetSideEffect(EPyKeyError, '''k''');
  Answer(Send, [], []);
  Send.SetSideEffect(@Listed);
  Answer(Send, [1, 2], []);
  Note(Mock.MockCallsRepr(M.MethodCalls));
  M.ResetMock;
  Note(IntToStr(Send.AwaitCount));
  M.Free;

  M := TAsyncMock.CreateSpec(['load']);
  Fails(@Other);
  Check(not (M['load'] is TAsyncMock), 'a name of the spec is a plain mock');
  M.Free;
end;

procedure TestAsyncMock;
begin
  Asyncio.AsyncRun(Asyncio.Coro(@PlayMocks));
  CheckInt(Length(cMockLines), LineIndex, 'every mock line compared');
end;

begin
  Var1 := TContextVar.CreateWithDefault('var', Json.JsonString('none'));
  TestReports;
  TestModuleContext;
  TestDebug;
  TestInterrupt;
  TestAsyncMock;
  Var1.Free;
  if TestFinish <> 0 then
    Halt(1);
end.
