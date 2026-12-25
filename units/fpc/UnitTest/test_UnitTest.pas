program test_UnitTest;

{ Tests of UnitTest, Mock and PyArgs against results recorded from CPython
  3.12 (src/unittest_goldens.py, src/mock_goldens.py). }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, Pickle, Warnings, Logging, Re,
  TestKit, PyArgs, UnitTest, Mock;

{$I unittest_goldens.inc}
{$I mock_goldens.inc}

type
  TProbe = class(TTestCase)
  protected
    procedure RunTest; override;
  end;

  TPlain = class(TTestCase)
  private
    procedure Raises;
    procedure EvenOnly(I: Integer);
  public
    class procedure Configure(Marks: TTestMarks); override;
  published
    procedure test_error;
    procedure test_fail;
    procedure test_pass;
    procedure test_skipped;
    procedure test_skip_inside;
    procedure test_expected;
    procedure test_unexpected;
    procedure test_subtests;
  end;

  TFixtures = class(TTestCase)
  public
    class procedure SetUpClass; override;
    class procedure TearDownClass; override;
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure test_a;
    procedure test_b;
  end;

  TBadSetUp = class(TTestCase)
  public
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure test_x;
  end;

  TBadClass = class(TTestCase)
  public
    class procedure SetUpClass; override;
  published
    procedure test_x;
    procedure test_y;
  end;

  TSkipClass = class(TTestCase)
  public
    class procedure Configure(Marks: TTestMarks); override;
  published
    procedure test_x;
  end;

  TGood = class(TTestCase)
  published
    procedure test_1;
    procedure test_2;
  end;

  { The assertions that take a block }
  TBlocks = class(TTestCase)
  private
    procedure RaiseValue;
    procedure Nothing;
  published
    procedure TestRaises;
    procedure TestWarns;
    procedure TestLogs;
    procedure TestObjects;
  end;

var
  Log: string;

procedure LogLine(const S: string);
begin
  if Log <> '' then
    Log := Log + '|';
  Log := Log + S;
end;

procedure SetUpModule;
begin
  LogLine('setUpModule');
end;

procedure TearDownModule;
begin
  LogLine('tearDownModule');
end;

procedure Cleanup1;
begin
  LogLine('cleanup 1');
end;

procedure Cleanup2;
begin
  LogLine('cleanup 2');
end;

procedure ClassCleanup;
begin
  LogLine('classCleanup');
end;

procedure TProbe.RunTest;
begin
end;

class procedure TPlain.Configure(Marks: TTestMarks);
begin
  Marks.Doc('test_pass', 'First line.'#10#10'        More.');
  Marks.Skip('test_skipped', 'not now');
  Marks.ExpectFailure('test_expected');
  Marks.ExpectFailure('test_unexpected');
end;

procedure TPlain.test_error;
begin
  raise EPyValueError.Create('bad value');
end;

procedure TPlain.test_fail;
begin
  AssertEqual(1, 2);
end;

procedure TPlain.test_pass;
begin
end;

procedure TPlain.test_skipped;
begin
  raise EPyValueError.Create('');
end;

procedure TPlain.test_skip_inside;
begin
  SkipTest('halfway');
end;

procedure TPlain.test_expected;
begin
  AssertTrue(False);
end;

procedure TPlain.test_unexpected;
begin
end;

procedure TPlain.Raises;
begin
  raise EPyKeyError.Create('''k''');
end;

procedure TPlain.EvenOnly(I: Integer);

  procedure Body;
  begin
    AssertEqual(I mod 2, 0);
  end;

begin
  SubTest(['i', I], @Body);
end;

procedure TPlain.test_subtests;

  procedure Outer;
  begin
    SubTest(['b', 2, 'a', 'y'], @Raises);
  end;

var
  I: Integer;
begin
  for I := 0 to 3 do
    EvenOnly(I);
  SubTest('named', ['a', 'x'], @Outer);
end;

class procedure TFixtures.SetUpClass;
begin
  LogLine('setUpClass');
  AddClassCleanup(@ClassCleanup);
end;

class procedure TFixtures.TearDownClass;
begin
  LogLine('tearDownClass');
end;

procedure TFixtures.SetUp;
begin
  LogLine('setUp ' + MethodName);
  AddCleanup(@Cleanup1);
  AddCleanup(@Cleanup2);
end;

procedure TFixtures.TearDown;
begin
  LogLine('tearDown');
end;

procedure TFixtures.test_a;
begin
  LogLine('a');
end;

procedure TFixtures.test_b;
begin
  LogLine('b');
  Fail('no');
end;

procedure TBadSetUp.SetUp;
begin
  raise EPyRuntimeError.Create('setUp fails');
end;

procedure TBadSetUp.TearDown;
begin
  LogLine('never');
end;

procedure TBadSetUp.test_x;
begin
end;

class procedure TBadClass.SetUpClass;
begin
  raise EPyRuntimeError.Create('class fails');
end;

procedure TBadClass.test_x;
begin
end;

procedure TBadClass.test_y;
begin
end;

class procedure TSkipClass.Configure(Marks: TTestMarks);
begin
  Marks.SkipClass('whole class');
end;

procedure TSkipClass.test_x;
begin
end;

procedure TGood.test_1;
begin
end;

procedure TGood.test_2;
begin
end;

{ ---- Goldens: assertions ---- }

function Unpickled(const Hex: string): TPickleValue;
var
  Data: TByteArray;
  I: Integer;
begin
  Data := nil;
  SetLength(Data, Length(Hex) div 2);
  for I := 0 to High(Data) do
    Data[I] := StrToInt('$' + Copy(Hex, 2 * I + 1, 2));
  Result := Pickle.PickleLoads(Data);
end;

procedure TestAssertions;
var
  Probe: TProbe;
  C: TAssertCase;
  A, B: TPickleValue;
  Got, M: string;
  I: Integer;
begin
  Probe := TProbe.Create;
  for I := 0 to High(cAssertCases) do
  begin
    C := cAssertCases[I];
    A := Unpickled(C.Args);
    if Length(A.Items) > 1 then
      B := A.Items[1]
    else
      B := PyArgs.PyNone;
    M := C.Method;
    Probe.LongMessage := C.LongMessage;
    Probe.MaxDiff := C.MaxDiff;
    Got := '';
    try
      if M = 'assertEqual' then
        Probe.AssertEqual(A.Items[0], B, C.Msg)
      else if M = 'assertNotEqual' then
        Probe.AssertNotEqual(A.Items[0], B, C.Msg)
      else if M = 'assertAlmostEqual' then
        Probe.AssertAlmostEqual(PyArgs.PyAsFloat(A.Items[0]), PyArgs.PyAsFloat(B),
          PyArgs.PyAsInt(A.Items[2]), C.Msg)
      else if M = 'assertNotAlmostEqual' then
        Probe.AssertNotAlmostEqual(PyArgs.PyAsFloat(A.Items[0]), PyArgs.PyAsFloat(B),
          PyArgs.PyAsInt(A.Items[2]), C.Msg)
      else if M = 'assertSequenceEqual' then
        Probe.AssertSequenceEqual(A.Items[0], B, C.Msg)
      else if M = 'assertListEqual' then
        Probe.AssertListEqual(A.Items[0], B, C.Msg)
      else if M = 'assertTupleEqual' then
        Probe.AssertTupleEqual(A.Items[0], B, C.Msg)
      else if M = 'assertDictEqual' then
        Probe.AssertDictEqual(A.Items[0], B, C.Msg)
      else if M = 'assertSetEqual' then
        Probe.AssertSetEqual(A.Items[0], B, C.Msg)
      else if M = 'assertCountEqual' then
        Probe.AssertCountEqual(A.Items[0], B, C.Msg)
      else if M = 'assertIn' then
        Probe.AssertIn(A.Items[0], B, C.Msg)
      else if M = 'assertNotIn' then
        Probe.AssertNotIn(A.Items[0], B, C.Msg)
      else if M = 'assertLess' then
        Probe.AssertLess(A.Items[0], B, C.Msg)
      else if M = 'assertLessEqual' then
        Probe.AssertLessEqual(A.Items[0], B, C.Msg)
      else if M = 'assertGreater' then
        Probe.AssertGreater(A.Items[0], B, C.Msg)
      else if M = 'assertGreaterEqual' then
        Probe.AssertGreaterEqual(A.Items[0], B, C.Msg)
      else if M = 'assertIsNone' then
        Probe.AssertIsNone(A.Items[0], C.Msg)
      else if M = 'assertIsNotNone' then
        Probe.AssertIsNotNone(A.Items[0], C.Msg)
      else if M = 'assertRegex' then
        Probe.AssertRegex(A.Items[0].StringValue, B.StringValue, C.Msg)
      else if M = 'assertNotRegex' then
        Probe.AssertNotRegex(A.Items[0].StringValue, B.StringValue, C.Msg)
      else
        Got := 'no method ' + M;
    except
      on E: Exception do
        if E is EPyAssertionError then
          Got := E.Message
        else
          Got := E.ClassName + ': ' + E.Message;
    end;
    CheckStr(C.Expected, Got, M + ' ' + IntToStr(I) + ' ' +
      PyArgs.PyRepr(A));
  end;
  Probe.Free;
end;

{ ---- Goldens: reports ---- }

procedure TestReports;
var
  N: Integer;

  procedure Compare(const Classes: array of TTestCaseClass;
    Verbosity: Integer; FailFast: Boolean);
  var
    Stream: TStringStream;
    Runner: TTextTestRunner;
    Suite: TTestSuite;
    Outcome: TTestResult;
    What: string;
  begin
    Log := '';
    What := 'report ' + IntToStr(N);
    Stream := TStringStream.Create('');
    Runner := TTextTestRunner.Create(Stream, Verbosity);
    Runner.FailFast := FailFast;
    Suite := UnitTest.LoadTests(Classes);
    Outcome := Runner.Run(Suite);
    CheckStr(cReports[N].Text, Re.ReSub('in \d+\.\d+s', 'in 0.000s',
      Stream.DataString), What);
    CheckStr(StringReplace(StringReplace(cReports[N].Repr,
      'unittest.runner.TextTestResult', 'UnitTest.TTextTestResult', []),
      '#', '#', []), Outcome.Repr, What + ' repr');
    CheckStr(cReports[N].Log, Log, What + ' log');
    Outcome.Free;
    Suite.Free;
    Runner.Free;
    Stream.Free;
    Inc(N);
  end;

begin
  N := 0;
  UnitTest.SetModuleFixture('test_UnitTest', @SetUpModule, @TearDownModule);
  Compare([TPlain, TFixtures, TBadSetUp, TBadClass, TSkipClass, TGood], 1,
    False);
  Compare([TPlain, TFixtures, TBadSetUp, TBadClass, TSkipClass, TGood], 2,
    False);
  Compare([TPlain, TFixtures, TBadSetUp, TBadClass, TSkipClass, TGood], 0,
    False);
  Compare([TPlain, TFixtures, TBadSetUp, TBadClass, TSkipClass, TGood], 2,
    True);
  Compare([TGood], 1, False);
  Compare([TSkipClass], 1, False);
  Compare([], 1, False);
  Compare([TPlain, TGood], 1, True);
  CheckInt(Length(cReports), N, 'every report compared');
end;

{ ---- Blocks: raises, warns, logs ---- }

procedure TBlocks.RaiseValue;
begin
  raise EPyValueError.Create('wrong 42');
end;

procedure TBlocks.Nothing;
begin
end;

{ What an assertion says when it fails }
function Failure(Case_: TTestCase; Body: TTestNested): string;
begin
  Result := '';
  if Case_ = nil then
    Exit;
  try
    Body();
  except
    on E: EPyAssertionError do
      Result := E.Message;
  end;
end;

procedure TBlocks.TestRaises;

  procedure Wrong;
  begin
    AssertRaises(EPyValueError, @Nothing);
  end;

  procedure WrongWithMsg;
  begin
    AssertRaises(EPyValueError, @Nothing, 'note');
  end;

  procedure WrongRegex;
  begin
    AssertRaisesRegex(EPyValueError, '^x', @RaiseValue);
  end;

  procedure OtherClass;
  begin
    AssertRaises(EPyKeyError, @RaiseValue);
  end;

begin
  AssertRaises(EPyValueError, @RaiseValue);
  AssertEqual(LastException.Name, 'ValueError');
  AssertEqual(LastException.Text, 'wrong 42');
  AssertRaisesRegex(EPyError, '\d+$', @RaiseValue);
  AssertEqual(Failure(Self, @Wrong), 'ValueError not raised');
  AssertEqual(Failure(Self, @WrongWithMsg), 'ValueError not raised : note');
  AssertEqual(Failure(Self, @WrongRegex),
    '"^x" does not match "wrong 42"');
  AssertRaises(EPyValueError, @OtherClass);
end;

procedure TBlocks.TestWarns;
var
  Registry: TWarnRegistry;

  procedure WarnUser;
  begin
    Registry.Warn('old thing', EUserWarning, 'x.pas', 7, 'x');
  end;

  procedure Wrong;
  begin
    AssertWarns(Registry, EDeprecationWarning, @WarnUser);
  end;

  procedure WrongRegex;
  begin
    AssertWarnsRegex(Registry, EUserWarning, 'new', @WarnUser);
  end;

begin
  Registry := TWarnRegistry.Create;
  try
    AssertWarns(Registry, EUserWarning, @WarnUser);
    AssertEqual(LastWarning.Message, 'old thing');
    AssertEqual(LastWarning.Lineno, 7);
    AssertWarnsRegex(Registry, EUserWarning, 'thing$', @WarnUser);
    AssertEqual(Failure(Self, @Wrong), 'DeprecationWarning not triggered');
    AssertEqual(Failure(Self, @WrongRegex),
      '"new" does not match "old thing"');
  finally
    Registry.Free;
  end;
end;

procedure TBlocks.TestLogs;

  procedure Speak;
  begin
    Logging.LogGetLogger('foo').Info('first %s', ['message']);
    Logging.LogGetLogger('foo.bar').Error('second message', []);
    Logging.LogGetLogger('foo').Debug('unheard', []);
  end;

  procedure Silent;
  begin
    AssertLogs('foo', LOG_INFO, @Nothing);
  end;

  procedure Loud;
  begin
    AssertNoLogs('foo', LOG_INFO, @Speak);
  end;

begin
  AssertLogs('foo', LOG_INFO, @Speak);
  AssertEqual(Length(LogOutput), 2);
  AssertEqual(LogOutput[0], 'INFO:foo:first message');
  AssertEqual(LogOutput[1], 'ERROR:foo.bar:second message');
  AssertEqual(LogRecords[0], 'first message');
  AssertNoLogs('foo', LOG_CRITICAL, @Speak);
  AssertEqual(Failure(Self, @Silent),
    'no logs of level INFO or higher triggered on foo');
  AssertEqual(Failure(Self, @Loud), 'Unexpected logs found: ' +
    '[''INFO:foo:first message'', ''ERROR:foo.bar:second message'']');
end;

procedure TBlocks.TestObjects;
var
  A, B: TObject;

  procedure WrongClass;
  begin
    AssertIsInstance(Self, TGood);
  end;

  procedure WrongDelta;
  begin
    AssertWithin(1.0, 2.0, 0.5);
  end;

begin
  A := TObject.Create;
  B := TObject.Create;
  AssertIs(A, A);
  AssertIsNot(A, B);
  AssertIsNone(nil);
  AssertIsNotNone(B);
  AssertIsInstance(Self, TTestCase);
  AssertNotIsInstance(A, TTestCase);
  AssertRegex(Failure(Self, @WrongClass), '^<test_UnitTest\.TBlocks object ' +
    'at 0x[0-9a-f]+> is not an instance of <class ''test_UnitTest\.TGood''>$');
  { python3.12: assertAlmostEqual(1.0, 2.0, delta=0.5) }
  AssertEqual(Failure(Self, @WrongDelta),
    '1.0 != 2.0 within 0.5 delta (1.0 difference)');
  A.Free;
  B.Free;
end;

procedure TestBlocks;
var
  Stream: TStringStream;
  Runner: TTextTestRunner;
  Suite: TTestSuite;
  Outcome: TTestResult;
begin
  Stream := TStringStream.Create('');
  Runner := TTextTestRunner.Create(Stream);
  Suite := UnitTest.LoadTests(TBlocks);
  CheckInt(4, Suite.CountTestCases, 'block tests found');
  Outcome := Runner.Run(Suite);
  Check(Outcome.WasSuccessful, 'blocks: ' + Stream.DataString);
  Outcome.Free;
  Suite.Free;
  Runner.Free;
  Stream.Free;
end;

procedure TestLoading;
var
  T: TTestCase;
  Raised: string;
begin
  CheckStr('test_a,test_b', string.Join(',',
    UnitTest.TestCaseNames(TFixtures)), 'names');
  CheckStr('test_b', string.Join(',',
    UnitTest.TestCaseNames(TFixtures, ['_b'])), 'names with -k');
  CheckStr('test_a', string.Join(',',
    UnitTest.TestCaseNames(TFixtures, ['*.test_a', 'zz'])),
    'names with a pattern');
  T := TGood.Create('test_1');
  CheckStr('test_UnitTest.TGood.test_1', T.Id, 'id');
  CheckStr('test_1 (test_UnitTest.TGood.test_1)', T.Str, 'str');
  CheckStr('<test_UnitTest.TGood testMethod=test_1>', T.Repr, 'repr');
  T.Free;
  Raised := '';
  try
    T := TGood.Create('test_9');
    T.Free;
  except
    on E: EPyValueError do
      Raised := E.Message;
  end;
  CheckStr('no such test method in <class ''test_UnitTest.TGood''>: test_9',
    Raised, 'missing method');
end;

{ ---- Mock ---- }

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

procedure NoteValue(const V: TPickleValue);
begin
  Note(PyArgs.PyRepr(V));
end;

procedure NoteBool(B: Boolean);
begin
  Note(BoolToStr(B, 'True', 'False'));
end;

procedure NoteError(E: Exception);
begin
  if E is EPyError then
    Note(EPyError(E).PyName + ': ' + E.Message)
  else
    Note(E.ClassName + ': ' + E.Message);
end;

{ Notes None, or what the body raised }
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

{ Notes the answer of a call: the text of a string, the repr of others }
procedure NoteCall(M: TMock; const Args, Kwargs: array of TPickleValue);
var
  Answer: TPickleValue;
begin
  try
    Answer := M.Call(Args, Kwargs);
  except
    on E: Exception do
    begin
      NoteError(E);
      Exit;
    end;
  end;
  if Answer.Kind = pkStr then
    Note(Answer.StringValue)
  else
    NoteValue(Answer);
end;

procedure NoteChild(Place: TMock; const Name: string);
begin
  try
    Note(Place[Name].Repr);
  except
    on E: Exception do
      NoteError(E);
  end;
end;

procedure MockBasics;
var
  M: TMock;

  procedure CheckCalled;
  begin
    M.AssertCalled;
  end;

  procedure CheckOnce;
  begin
    M.AssertCalledOnce;
  end;

  procedure CheckNot;
  begin
    M.AssertNotCalled;
  end;

  procedure With1;
  begin
    M.AssertCalledWith([1, 'a'], ['key', PyArgs.PyNone]);
  end;

  procedure With2;
  begin
    M.AssertCalledWith([1]);
  end;

  procedure With3;
  begin
    M.AssertCalledWith([1, PyArgs.PyAny, PyArgs.PyList([1, PyArgs.PyAny])],
      ['key', PyArgs.PyAny]);
  end;

  procedure OnceWith;
  begin
    M.AssertCalledOnceWith([1]);
  end;

  procedure Any1;
  begin
    M.AssertAnyCall([1]);
  end;

  procedure Any2;
  begin
    M.AssertAnyCall([]);
  end;

  procedure Any3;
  begin
    M.AssertAnyCall([2], ['b', 1]);
  end;

  procedure Has1;
  begin
    M.AssertHasCalls([Mock.MockCall([1])]);
  end;

begin
  M := TMock.Create;
  Note(M.Repr);
  Fails(@CheckCalled);
  Fails(@CheckOnce);
  Fails(@CheckNot);
  Fails(@With1);
  Fails(@OnceWith);
  Fails(@Any1);
  Fails(@Has1);
  NoteCall(M, [], []);
  Note(M['foo'].Repr);
  Note(M['foo']['bar'].Repr);
  M['foo'].Call([]);
  Note(M['foo'].ReturnMock['bar'].Repr);
  M.Call([]);
  M.ReturnMock['x'].Call([]);
  NoteCall(M.ReturnMock['x'].ReturnMock, [], []);
  M.ReturnValue := 3;
  NoteCall(M, [1, 'it''s', PyArgs.PyList([1, 2.5])],
    ['key', PyArgs.PyDict(['a', PyArgs.PyTuple([1])])]);
  Note(Mock.MockCallRepr(M.CallArgs));
  Note(IntToStr(M.CallCount));
  Note(Mock.MockCallsRepr(M.CallArgsList));
  Note(Mock.MockCallsRepr(M.MockCalls));
  Note(Mock.MockCallsRepr(M.MethodCalls));
  Fails(@CheckOnce);
  Fails(@CheckNot);
  Fails(@With2);
  Fails(@With3);
  Fails(@OnceWith);
  Fails(@Any2);
  Fails(@Any3);
  M.ResetMock;
  Note(Mock.MockCallsRepr(M.MockCalls));
  Note(Mock.MockCallsRepr(M['foo'].MockCalls));
  NoteCall(M, [], []);
  M.Free;
end;

procedure MockNamed;
var
  M: TMock;
  SendA, SendB, SendC, SendD: TMockCall;

  procedure Once;
  begin
    M['send'].AssertCalledOnce;
  end;

  procedure OnceWith;
  begin
    M['send'].AssertCalledOnceWith(['b']);
  end;

  procedure CalledWith;
  begin
    M['send'].AssertCalledWith(['b']);
  end;

  procedure InOrder;
  begin
    M.AssertHasCalls([SendA, SendB]);
  end;

  procedure OutOfOrder;
  begin
    M.AssertHasCalls([SendB, SendA]);
  end;

  procedure AnyOrder;
  begin
    M.AssertHasCalls([SendB, SendA], True);
  end;

  procedure OneMissing;
  begin
    M.AssertHasCalls([SendC, SendA], True);
  end;

  procedure TwoMissing;
  begin
    M.AssertHasCalls([SendC, SendD], True);
  end;

  procedure ChildHas;
  begin
    M['send'].AssertHasCalls([Mock.MockCall(['a', 1])]);
  end;

  procedure ChildHasAny;
  begin
    M['send'].AssertHasCalls([Mock.MockCall(['a', PyArgs.PyAny]),
      Mock.MockCall([PyArgs.PyAny], ['retry', PyArgs.PyAny])]);
  end;

begin
  SendA := Mock.MockCallOf('send', ['a', 1]);
  SendB := Mock.MockCallOf('send', ['b'], ['retry', True]);
  SendC := Mock.MockCallOf('send', ['c']);
  SendD := Mock.MockCallOf('send', ['d']);
  M := TMock.Create('gateway');
  Note(M.Repr);
  Note(M['send'].Repr);
  NoteCall(M, [], []);
  M['send'].Call(['a', 1]);
  M['send'].Call(['b'], ['retry', True]);
  M['log']['info'].Call(['x']);
  M['log']['info'].ReturnMock['done'].Call([]);
  Note(Mock.MockCallsRepr(M.MockCalls));
  Note(Mock.MockCallsRepr(M.MethodCalls));
  Note(Mock.MockCallsRepr(M['log'].MockCalls));
  Note(Mock.MockCallsRepr(M['log']['info'].MockCalls));
  Fails(@Once);
  Fails(@OnceWith);
  Fails(@CalledWith);
  Fails(@InOrder);
  Fails(@OutOfOrder);
  Fails(@AnyOrder);
  Fails(@OneMissing);
  Fails(@TwoMissing);
  Fails(@ChildHas);
  Fails(@ChildHasAny);
  NoteBool(Mock.MockCallListsEqual(M.MockCalls, [Mock.MockCall([]), SendA,
    SendB, Mock.MockCallOf('log.info', ['x']),
    Mock.MockCallOf('log.info().done', [])]));
  M.Free;
end;

function Doubled(const ACall: TMockCall): TPickleValue;
begin
  Result := PyArgs.PyAsInt(ACall.Args[0]) * 2 +
    PyArgs.PyAsInt(Mock.MockKwarg(ACall, 'b', 0));
end;

function KeepDefault(const ACall: TMockCall): TPickleValue;
begin
  if Length(ACall.Args) = 0 then
    Result := PyArgs.PyNone
  else
    Result := Mock.MockDefault;
end;

procedure MockEffects;
var
  M: TMock;
  I: Integer;
begin
  M := TMock.Create;
  M.SetSideEffect([1, Mock.MockRaise(EPyValueError, 'wrong'),
    Mock.MockDefault, PyArgs.PyNone]);
  M.ReturnValue := 'default';
  for I := 1 to 5 do
    NoteCall(M, [], []);
  M.SetSideEffect(EPyKeyError, '''k''');
  NoteCall(M, [], []);
  M.SetSideEffect(@Doubled);
  NoteCall(M, [4], []);
  NoteCall(M, [4], ['b', 1]);
  M.SetSideEffect(@KeepDefault);
  NoteCall(M, [4], []);
  M.ClearSideEffect;
  NoteCall(M, [5], []);
  Note(IntToStr(M.CallCount));
  Note(Mock.MockCallsRepr(M.CallArgsList));
  M.Free;
end;

procedure MockAttributes;
var
  M: TMock;

  procedure SetWrite;
  begin
    M.Attr['write'] := 3;
  end;

  procedure SetNew;
  begin
    M.Attr['new'] := 1;
  end;

begin
  M := TMock.CreateSpec(['read', 'size']);
  NoteChild(M, 'read');
  NoteChild(M, 'write');
  M.Attr['write'] := 3;
  NoteValue(M.Attr['write']);
  NoteBool(M.HasAttr('other'));
  M.Free;
  M := TMock.CreateSpec(['read'], '', True);
  Fails(@SetWrite);
  M.Free;
  M := TMock.Create;
  NoteChild(M, 'assert_foo');
  NoteChild(M, 'called_once');
  NoteChild(M, 'has_calls');
  M.DeleteAttr('gone');
  NoteChild(M, 'gone');
  M.ConfigureMock(['a.b.return_value', 7, 'c', 'text',
    'a.side_effect', PyArgs.PyList([5]), 'd.return_value.e', 9]);
  NoteCall(M['a']['b'], [], []);
  Note(PyArgs.PyAsStr(M.Attr['c']));
  NoteCall(M['a'], [], []);
  M['d'].Call([]);
  NoteValue(M['d'].ReturnMock.Attr['e']);
  Note(Mock.MockCallsRepr(M.MockCalls));
  M.Seal;
  NoteChild(M, 'new');
  NoteChild(M['a'], 'new');
  NoteValue(M['a']['b'].ReturnValue);
  Fails(@SetNew);
  NoteCall(M['a']['b'], [], []);
  M.Free;
end;

procedure MockAttached;
var
  M, Child, Other: TMock;
begin
  M := TMock.Create;
  Child := TMock.Create('own');
  Note(Child.Repr);
  Child.Call([0]);
  M.AttachMock(Child, 'step');
  Note(Child.Repr);
  Child.Call([1]);
  M['other'].Call([2]);
  Note(Mock.MockCallsRepr(M.MockCalls));
  Note(Mock.MockCallsRepr(M.MethodCalls));
  M.Free;
  M := TMock.Create;
  Other := TMock.Create;
  M.ReturnMock := Other;
  Note(Other.Repr);
  M.Call([]);
  M.ReturnMock['run'].Call([1]);
  Note(Mock.MockCallsRepr(M.MockCalls));
  M.ResetMock(True);
  Note(Mock.MockCallsRepr(M.MockCalls));
  NoteBool(M.ReturnMock = Other);
  M.Free;
end;

procedure MockValues;
var
  M: TMock;
  I: Integer;

  procedure Once;
  begin
    M['step'].AssertCalledOnce;
  end;

begin
  NoteValue(Mock.Sentinel('thing'));
  NoteBool(PyArgs.PyIsEqual(Mock.Sentinel('thing'), Mock.Sentinel('thing')));
  NoteBool(PyArgs.PyIsEqual(Mock.Sentinel('thing'), Mock.Sentinel('other')));
  NoteValue(Mock.MockDefault);
  NoteValue(PyArgs.PyAny);
  NoteBool(Mock.MockCallsEqual(Mock.MockCall([1], ['a', 2]),
    Mock.MockCall([1], ['a', 2])));
  NoteBool(Mock.MockCallsEqual(Mock.MockCall([1], ['a', 2]),
    Mock.MockCall([1])));
  NoteBool(Mock.MockCallsEqual(Mock.MockCallOf('x', [1]),
    Mock.MockCallOf('y', [1])));
  Note(Mock.MockCallRepr(Mock.MockCall([1, 'x'], ['k', PyArgs.PyNone])));
  Note(Mock.MockCallRepr(Mock.MockCallOf('a.b', [3])));
  M := TMock.Create;
  for I := 0 to 11 do
    M['step'].Call([I], ['name', 'step number ' + IntToStr(I)]);
  Note(Mock.MockCallsRepr(M.MockCalls));
  Fails(@Once);
  M.Free;
end;

procedure MockFiles;
var
  M, F: TMock;

  procedure OpenedForReading;
  begin
    M.AssertCalledWith(['out.txt', 'r']);
  end;

begin
  M := Mock.MockOpen('one'#10'two'#10'three');
  M.Call(['data.txt']);
  F := M.ReturnMock;
  NoteCall(F['read'], [5], []);
  NoteCall(F['read'], [], []);
  M.Call(['data.txt']);
  NoteCall(F['readline'], [], []);
  NoteCall(F['readlines'], [], []);
  NoteCall(F['readline'], [], []);
  M.Call(['out.txt', 'w']);
  NoteCall(F['write'], ['hello'], []);
  F['close'].Call([]);
  Fails(@OpenedForReading);
  Note(Mock.MockCallsRepr(Copy(F.MockCalls, High(F.MockCalls) - 1, 2)));
  M.Free;
end;

type
  TClock = function: Integer;
  TClockPatch = specialize TPatch<TClock>;

function RealClock: Integer;
begin
  Result := 1;
end;

function FixedClock: Integer;
begin
  Result := 42;
end;

procedure TestMock;
var
  Clock: TClock;
  Patch: TClockPatch;
begin
  MockBasics;
  MockNamed;
  MockEffects;
  MockAttributes;
  MockAttached;
  MockValues;
  MockFiles;
  CheckInt(Length(cMockLines), LineIndex, 'every mock line compared');

  Clock := @RealClock;
  Patch := TClockPatch.Create(Clock, @FixedClock);
  CheckInt(42, Clock(), 'patched');
  Patch.Stop;
  CheckInt(1, Clock(), 'restored by Stop');
  Patch.Free;
  Patch := TClockPatch.Create(Clock, @FixedClock);
  CheckInt(42, Clock(), 'patched again');
  Patch.Free;
  CheckInt(1, Clock(), 'restored by Free');
  CheckStr('test_1,test_2', string.Join(',', Mock.MockSpecOf(TGood)),
    'spec of a class');
end;

begin
  TestAssertions;
  TestReports;
  TestBlocks;
  TestLoading;
  TestMock;
  if TestFinish <> 0 then
    Halt(1);
end.
