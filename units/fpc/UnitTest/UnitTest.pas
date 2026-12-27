unit UnitTest;

{ UnitTest - Free Pascal translation of CPython 3.12's unittest
  (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt).

  Translated from Lib/unittest: case.py (TestCase with its assertions,
  subtests, cleanups, skips and expected failures, FunctionTestCase,
  _Outcome, _AssertRaisesContext, _AssertWarnsContext), _log.py
  (assertLogs, assertNoLogs), suite.py (TestSuite with class and module
  fixtures), result.py (TestResult with its buffer), signals.py, runner.py
  (TextTestResult, TextTestRunner) and, of loader.py and main.py, what a
  program needs: the tests of a class in alphabetical order, -k patterns
  and a main routine with the options -v, -q, -f, -c, -b, -k and
  --durations. The unit UnitTestAsync has IsolatedAsyncioTestCase and
  AsyncMock, the unit Mock the other mocks, MockSpec create_autospec and
  MockPatch the patch of environment variables.

  A test class is a descendant of TTestCase whose published methods with
  a name that starts with "test" (in any letter case) are the tests:

    type
      TTestSums = class(TTestCase)
      published
        procedure TestAdd;
      end;

    procedure TTestSums.TestAdd;
    begin
      AssertEqual(4, 2 + 2);
    end;

    begin
      UnitTest.UnitTestMain([TTestSums]);
    end.

  Values are Python values (PyArgs.TPickleValue). With the unit PyArgs in
  the uses clause integers, floats, strings and Booleans turn into them by
  themselves, and PyArgs.PyList, PyTuple, PyDict and PySet make the others.

  Adaptations:
  - Python's decorators are calls in the class method Configure:
    Marks.Skip('TestX', 'reason'), Marks.ExpectFailure('TestX'),
    Marks.SkipClass('reason'), and Marks.Doc('TestX', 'text') for the
    first line of a docstring.
  - "with self.assertRaises(E): ..." takes the block as a method or as a
    nested procedure; the exception is in LastException afterwards. The
    same goes for SubTest, AssertLogs, AssertNoLogs and AssertWarns.
  - A test fails with EPyAssertionError or FPC's EAssertionFailed, and any
    other exception is an error. The report names an exception by its
    Python name when it has one, otherwise by its Pascal class.
  - The report has no traceback lines: "Traceback (most recent call
    last):" and the frames are missing, the exception's text is there.
  - A module is the unit that declares the class; its fixtures are set
    with SetModuleFixture.
  - The lines for the items of a set come in the order of the set, which
    Python leaves open.
  - EnterContext and its relatives take a manager of the unit ContextLib
    over: it is freed after its Exit.
  - -b keeps what the test writes to the text files Output, StdErr and
    ErrOutput of its thread; what goes to a handle directly is not kept.
  - With -c, Ctrl-C ends the run after the test that runs now. Pascal
    programs notice a signal only when they look for one, so a second
    Ctrl-C ends a test that waits in vain only if the test calls
    Signal.SignalCheckSignals or something that does.
  - Not ported: discovery by file name, since a Pascal program cannot load
    the source of a test. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Pickle, ContextLib, Warnings, Logging, PyArgs;

const
  { maxDiff = None }
  cNoMaxDiff = -1;
  { durations = None, and all of them }
  cNoDurations = -1;
  cAllDurations = 0;
  { the lines above the output in the text of an error }
  STDOUT_LINE = #10'Stdout:'#10;
  STDERR_LINE = #10'Stderr:'#10;

type
  EPyAssertionError = PyErrors.EPyAssertionError;
  ESkipTest = class(EPyError)
  public
    function PyName: string; override;
  end;

  TTestMethod = procedure of object;
  TTestNested = procedure is nested;

  { What is left of a caught exception }
  TRaised = record
    Name: string;           { the Python name or the Pascal class }
    ClassRef: TClass;
    Text: string;
    IsFailure: Boolean;
    IsSkip: Boolean;
  end;

  TTestResult = class;
  TTestCase = class;
  TTestCaseClass = class of TTestCase;

  { What the decorators of Python say about a class and its tests }
  TTestMarks = class
  private
    FNames, FReasons: TStringArray;
    FExpected: TStringArray;
    FDocNames, FDocs: TStringArray;
    FClassSkip: Boolean;
    FClassReason: string;
  public
    procedure Skip(const TestName, Reason: string);
    procedure SkipIf(Condition: Boolean; const TestName, Reason: string);
    procedure SkipUnless(Condition: Boolean; const TestName, Reason: string);
    procedure SkipClass(const Reason: string);
    procedure ExpectFailure(const TestName: string);
    procedure Doc(const TestName, Text: string);
    function IsSkipped(const TestName: string; out Reason: string): Boolean;
    function IsExpectedFailure(const TestName: string): Boolean;
    function DocOf(const TestName: string): string;
    property ClassSkipped: Boolean read FClassSkip;
    property ClassReason: string read FClassReason;
  end;

  {$M+}
  { What a suite holds and a result reports on; its descendants publish
    their tests }
  TTestBase = class
  public
    procedure Run(AResult: TTestResult); virtual; abstract;
    function CountTestCases: Integer; virtual; abstract;
    function Id: string; virtual;
    function Str: string; virtual;
    function ShortDescription: string; virtual;
  end;
  {$M-}

  { compares two values of one type; raises when they differ }
  TTestEquality = procedure(const First, Second: TPickleValue;
    const Msg: string) of object;

  TTestCleanup = record
    Method: TTestMethod;
    Proc: TProcedure;
    Manager: TAbstractContextManager;  { to be left and freed }
    IsAsync: Boolean;       { for UnitTestAsync: may wait for something }
  end;
  TTestCleanups = array of TTestCleanup;

  { The parts of a test, for _Outcome.testPartExecutor }
  TTestOutcome = class
  private
    FExpectingFailure: Boolean;
    FResult: TTestResult;
    FSuccess: Boolean;
    FHasExpectedFailure: Boolean;
    FExpectedFailure: TRaised;
  public
    constructor Create(AResult: TTestResult);
  end;

  TTestCase = class(TTestBase)
  private
    FMethodName: string;
    FOutcome: TTestOutcome;
    FCleanups: TTestCleanups;
    FSubTest: TTestBase;
    FMarks: TTestMarks;
    FRaised: TRaised;
    FWarning: TWarningRecord;
    FLogRecords, FLogOutput: TStringArray;
    FCleanup: TTestCleanup;
    FEqualKinds: array of TPickleKind;
    FEqualFuncs: array of TTestEquality;
    procedure RunCleanup;
    procedure ExecutePart(Test: TTestBase; Method: TTestMethod;
      Nested: TTestNested; Proc: TProcedure; IsSubTest: Boolean);
    procedure CallMethod(Method: TTestMethod; Nested: TTestNested;
      Proc: TProcedure);
    procedure CheckRaises(Expected: ExceptClass; const Pattern: string;
      HasPattern: Boolean; Method: TTestMethod; Nested: TTestNested;
      const Msg: string);
    procedure CheckWarns(Registry: TWarnRegistry; Expected: TClass;
      const Pattern: string; HasPattern: Boolean; Method: TTestMethod;
      Nested: TTestNested; const Msg: string);
    procedure CheckLogs(Logger: TLogLogger; Level: Integer; NoLogs: Boolean;
      Method: TTestMethod; Nested: TTestNested; const Msg: string);
    procedure SequenceEqual(const Seq1, Seq2: TPickleValue;
      const Msg, SeqTypeName: string);
    procedure DoSubTest(const Msg: string; HasMsg: Boolean;
      const Params: array of TPickleValue; Method: TTestMethod;
      Nested: TTestNested);
    function TruncateMessage(const Message, Diff: string): string;
  protected
    { The method that Run calls: the published method of that name }
    procedure RunTest; virtual;
    { what Run calls for the parts of a test (_callSetUp and so on) }
    procedure CallSetUp; virtual;
    procedure CallTestMethod; virtual;
    procedure CallTearDown; virtual;
    procedure CallCleanup(const Cleanup: TTestCleanup); virtual;
    procedure PushCleanup(const Cleanup: TTestCleanup);
  public
    LongMessage: Boolean;
    MaxDiff: Integer;
    constructor Create(const AMethodName: string = 'RunTest'); virtual;
    destructor Destroy; override;
    procedure SetUp; virtual;
    procedure TearDown; virtual;
    class procedure SetUpClass; virtual;
    class procedure TearDownClass; virtual;
    class procedure Configure(Marks: TTestMarks); virtual;
    procedure AddCleanup(Method: TTestMethod); overload;
    procedure AddCleanup(Proc: TProcedure); overload;
    class procedure AddClassCleanup(Proc: TProcedure);
    { Enters the context manager and leaves it, with the cleanups, at the
      end of the test, the class or the unit; returns what Enter gives. }
    function EnterContext(CM: TAbstractContextManager): Pointer;
    class function EnterClassContext(CM: TAbstractContextManager): Pointer;
    { AssertEqual compares two values of this kind with Func. }
    procedure AddTypeEqualityFunc(Kind: TPickleKind; Func: TTestEquality);
    function DoCleanups: Boolean;
    procedure Run(AResult: TTestResult); override;
    { Runs the test and lets its exceptions out }
    procedure Debug; virtual;
    function CountTestCases: Integer; override;
    function Id: string; override;
    function Str: string; override;
    function ShortDescription: string; override;
    function Repr: string;
    procedure SkipTest(const Reason: string);
    function FormatMessage(const Msg, StandardMsg: string): string;
    { Params are name, value, name, value ... }
    procedure SubTest(const Params: array of TPickleValue;
      Body: TTestNested); overload;
    procedure SubTest(const Params: array of TPickleValue;
      Body: TTestMethod); overload;
    procedure SubTest(const Msg: string; const Params: array of TPickleValue;
      Body: TTestNested); overload;
    procedure SubTest(const Msg: string; const Params: array of TPickleValue;
      Body: TTestMethod); overload;

    procedure Fail(const Msg: string = '');
    procedure AssertTrue(Expr: Boolean; const Msg: string = '');
    procedure AssertFalse(Expr: Boolean; const Msg: string = '');
    procedure AssertEqual(const First, Second: TPickleValue;
      const Msg: string = '');
    procedure AssertNotEqual(const First, Second: TPickleValue;
      const Msg: string = '');
    procedure AssertAlmostEqual(First, Second: Double; Places: Integer = 7;
      const Msg: string = '');
    procedure AssertNotAlmostEqual(First, Second: Double;
      Places: Integer = 7; const Msg: string = '');
    { assertAlmostEqual(first, second, delta=...) }
    procedure AssertWithin(First, Second, Delta: Double;
      const Msg: string = '');
    procedure AssertNotWithin(First, Second, Delta: Double;
      const Msg: string = '');
    procedure AssertSequenceEqual(const Seq1, Seq2: TPickleValue;
      const Msg: string = '');
    procedure AssertListEqual(const List1, List2: TPickleValue;
      const Msg: string = '');
    procedure AssertTupleEqual(const Tuple1, Tuple2: TPickleValue;
      const Msg: string = '');
    procedure AssertSetEqual(const Set1, Set2: TPickleValue;
      const Msg: string = '');
    procedure AssertDictEqual(const D1, D2: TPickleValue;
      const Msg: string = '');
    procedure AssertMultiLineEqual(const First, Second: string;
      const Msg: string = '');
    procedure AssertCountEqual(const First, Second: TPickleValue;
      const Msg: string = '');
    procedure AssertIn(const Member, Container: TPickleValue;
      const Msg: string = '');
    procedure AssertNotIn(const Member, Container: TPickleValue;
      const Msg: string = '');
    procedure AssertLess(const A, B: TPickleValue; const Msg: string = '');
    procedure AssertLessEqual(const A, B: TPickleValue;
      const Msg: string = '');
    procedure AssertGreater(const A, B: TPickleValue; const Msg: string = '');
    procedure AssertGreaterEqual(const A, B: TPickleValue;
      const Msg: string = '');
    procedure AssertIsNone(const V: TPickleValue; const Msg: string = '');
      overload;
    procedure AssertIsNone(Obj: TObject; const Msg: string = ''); overload;
    procedure AssertIsNotNone(const V: TPickleValue; const Msg: string = '');
      overload;
    procedure AssertIsNotNone(Obj: TObject; const Msg: string = '');
      overload;
    procedure AssertIs(Obj1, Obj2: TObject; const Msg: string = '');
    procedure AssertIsNot(Obj1, Obj2: TObject; const Msg: string = '');
    procedure AssertIsInstance(Obj: TObject; Cls: TClass;
      const Msg: string = '');
    procedure AssertNotIsInstance(Obj: TObject; Cls: TClass;
      const Msg: string = '');
    procedure AssertRegex(const Text, Pattern: string;
      const Msg: string = '');
    procedure AssertNotRegex(const Text, Pattern: string;
      const Msg: string = '');
    procedure AssertRaises(Expected: ExceptClass; Body: TTestNested;
      const Msg: string = ''); overload;
    procedure AssertRaises(Expected: ExceptClass; Body: TTestMethod;
      const Msg: string = ''); overload;
    procedure AssertRaisesRegex(Expected: ExceptClass; const Pattern: string;
      Body: TTestNested; const Msg: string = ''); overload;
    procedure AssertRaisesRegex(Expected: ExceptClass; const Pattern: string;
      Body: TTestMethod; const Msg: string = ''); overload;
    procedure AssertWarns(Registry: TWarnRegistry; Expected: TClass;
      Body: TTestNested; const Msg: string = ''); overload;
    procedure AssertWarns(Registry: TWarnRegistry; Expected: TClass;
      Body: TTestMethod; const Msg: string = ''); overload;
    procedure AssertWarnsRegex(Registry: TWarnRegistry; Expected: TClass;
      const Pattern: string; Body: TTestNested; const Msg: string = '');
      overload;
    procedure AssertWarnsRegex(Registry: TWarnRegistry; Expected: TClass;
      const Pattern: string; Body: TTestMethod; const Msg: string = '');
      overload;
    { Logger '' is the root logger; the messages are in LogOutput. }
    procedure AssertLogs(const Logger: string; Level: Integer;
      Body: TTestNested; const Msg: string = ''); overload;
    procedure AssertLogs(const Logger: string; Level: Integer;
      Body: TTestMethod; const Msg: string = ''); overload;
    procedure AssertNoLogs(const Logger: string; Level: Integer;
      Body: TTestNested; const Msg: string = ''); overload;
    procedure AssertNoLogs(const Logger: string; Level: Integer;
      Body: TTestMethod; const Msg: string = ''); overload;

    property MethodName: string read FMethodName;
    { After AssertRaises, AssertWarns and AssertLogs }
    property LastException: TRaised read FRaised;
    property LastWarning: TWarningRecord read FWarning;
    property LogRecords: TStringArray read FLogRecords;  { the messages }
    property LogOutput: TStringArray read FLogOutput;  { LEVEL:name:message }
  end;

  { FunctionTestCase; the name stands for the function's __name__ }
  TFunctionTestCase = class(TTestCase)
  private
    FName, FDescription: string;
    FTest, FSetUp, FTearDown: TProcedure;
  protected
    procedure RunTest; override;
  public
    constructor CreateFunction(ATest: TProcedure; const AName: string;
      ASetUp: TProcedure = nil; ATearDown: TProcedure = nil;
      const ADescription: string = '');
    procedure SetUp; override;
    procedure TearDown; override;
    function Id: string; override;
    function Str: string; override;
    function ShortDescription: string; override;
  end;

  { _SubTest: a test case and what tells its part from the others }
  TSubTest = class(TTestBase)
  private
    FTestCase: TTestCase;
    FMessage: string;
    FHasMessage: Boolean;
    FNames: TStringArray;
    FValues: TPyValueArray;
    function SubDescription: string;
  public
    procedure Run(AResult: TTestResult); override;
    function CountTestCases: Integer; override;
    function Id: string; override;
    function Str: string; override;
    function ShortDescription: string; override;
    property TestCase: TTestCase read FTestCase;
  end;

  { _ErrorHolder: stands for a class or module fixture in a result }
  TErrorHolder = class(TTestBase)
  private
    FDescription: string;
  public
    constructor Create(const ADescription: string);
    procedure Run(AResult: TTestResult); override;
    function CountTestCases: Integer; override;
    function Id: string; override;
    function Str: string; override;
  end;

  { Owns its tests. }
  TTestSuite = class(TTestBase)
  private
    FTests: TFPList;
    function GetTest(Index: Integer): TTestBase;
    procedure SetUpClassOf(Test: TTestCase; AResult: TTestResult);
    procedure ModuleFixture(Test: TTestCase; AResult: TTestResult);
    procedure ModuleTearDown(AResult: TTestResult);
    procedure TearDownPreviousClass(Test: TTestCase; AResult: TTestResult);
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddTest(Test: TTestBase);
    procedure AddTests(const Tests: array of TTestBase);
    procedure Run(AResult: TTestResult); override;
    function CountTestCases: Integer; override;
    function Count: Integer;
    property Tests[Index: Integer]: TTestBase read GetTest; default;
  end;

  { One line of a report; the texts outlive the test. }
  TTestIssue = record
    TestId: string;
    TestStr: string;
    Description: string;    { getDescription }
    Text: string;           { the exception's text, or the reason }
  end;
  TTestIssues = array of TTestIssue;
  TTestDuration = record
    Test: string;
    Elapsed: Double;
  end;

  { how a text file wrote before its output was kept }
  TSavedText = record
    InOutFunc, FlushFunc: CodePointer;
    UserData: array[1..32] of Byte;
  end;

  TTestResult = class
  private
    FPreviousClass: TTestCaseClass;
    FTestRunEntered: Boolean;
    FModuleSetUpFailed: Boolean;
    FMirrorOutput, FBuffering: Boolean;
    FStdout, FStderr: string;
    FTexts: array[0..2] of TSavedText;
    procedure Add(var List: TTestIssues; Test: TTestBase;
      const Text: string);
    procedure FlushOutput;
    function ErrorText(const Err: TRaised): string;
    procedure SetUpOutput;
    procedure RestoreOutput;
  protected
    function GetDescription(Test: TTestBase): string; virtual;
  public
    FailFast: Boolean;
    ShouldStop: Boolean;
    { Keeps the output of a test, and shows it if the test fails }
    Buffer: Boolean;
    TestsRun: Integer;
    Failures, Errors, Skipped, ExpectedFailures,
      UnexpectedSuccesses: TTestIssues;
    Durations: array of TTestDuration;
    destructor Destroy; override;
    procedure StartTest(Test: TTestBase); virtual;
    procedure StopTest(Test: TTestBase); virtual;
    procedure StartTestRun; virtual;
    procedure StopTestRun; virtual;
    procedure AddError(Test: TTestBase; const Err: TRaised); virtual;
    procedure AddFailure(Test: TTestBase; const Err: TRaised); virtual;
    { Failed False: the subtest passed, and Err is empty. }
    procedure AddSubTest(Test: TTestCase; SubTest: TSubTest;
      Failed: Boolean; const Err: TRaised); virtual;
    procedure AddSuccess(Test: TTestBase); virtual;
    procedure AddSkip(Test: TTestBase; const Reason: string); virtual;
    procedure AddExpectedFailure(Test: TTestBase; const Err: TRaised);
      virtual;
    procedure AddUnexpectedSuccess(Test: TTestBase); virtual;
    procedure AddDuration(Test: TTestBase; Elapsed: Double); virtual;
    procedure PrintErrors; virtual;
    function WasSuccessful: Boolean;
    procedure Stop;
    function Repr: string;
  end;

  TTextTestResult = class(TTestResult)
  private
    FStream: TStream;
    FShowAll, FDots, FDescriptions, FNewLine: Boolean;
    procedure Write(const S: string);
    procedure WriteLine(const S: string = '');
    procedure WriteStatus(Test: TTestBase; const Status: string);
    procedure PrintErrorList(const Flavour: string;
      const List: TTestIssues);
  protected
    function GetDescription(Test: TTestBase): string; override;
  public
    constructor Create(AStream: TStream; ADescriptions: Boolean;
      Verbosity: Integer);
    procedure StartTest(Test: TTestBase); override;
    procedure AddError(Test: TTestBase; const Err: TRaised); override;
    procedure AddFailure(Test: TTestBase; const Err: TRaised); override;
    procedure AddSubTest(Test: TTestCase; SubTest: TSubTest;
      Failed: Boolean; const Err: TRaised); override;
    procedure AddSuccess(Test: TTestBase); override;
    procedure AddSkip(Test: TTestBase; const Reason: string); override;
    procedure AddExpectedFailure(Test: TTestBase; const Err: TRaised);
      override;
    procedure AddUnexpectedSuccess(Test: TTestBase); override;
    procedure PrintErrors; override;
  end;

  TTextTestRunner = class
  private
    FStream: TStream;
    FOwned: TStream;
    procedure PrintDurations(AResult: TTestResult);
  public
    Descriptions: Boolean;
    Verbosity: Integer;
    FailFast: Boolean;
    Buffer: Boolean;
    Durations: Integer;
    { AStream nil writes to standard error. }
    constructor Create(AStream: TStream = nil; AVerbosity: Integer = 1);
    destructor Destroy; override;
    { The caller frees the result. }
    function Run(Test: TTestBase): TTestResult;
  end;

{ The published methods of a class and its ancestors, each name once }
function PublishedMethodNames(AClass: TClass): TStringArray;
{ loader.getTestCaseNames: the published methods whose names start with
  "test", sorted; with patterns, those whose id matches one of them. A
  pattern without * is searched for anywhere in the id, as with -k. }
function TestCaseNames(AClass: TTestCaseClass): TStringArray; overload;
function TestCaseNames(AClass: TTestCaseClass;
  const Patterns: array of string): TStringArray; overload;
{ The suite of a class, and of several classes. }
function LoadTests(AClass: TTestCaseClass): TTestSuite; overload;
function LoadTests(const Classes: array of TTestCaseClass): TTestSuite;
  overload;
function LoadTests(const Classes: array of TTestCaseClass;
  const Patterns: array of string): TTestSuite; overload;

{ setUpModule and tearDownModule of a unit; either may be nil. }
procedure SetModuleFixture(const UnitName: string; ASetUp,
  ATearDown: TProcedure);
procedure AddModuleCleanup(Proc: TProcedure);
function EnterModuleContext(CM: TAbstractContextManager): Pointer;

{ signals.py: after InstallHandler, the first Ctrl-C stops the registered
  results after the test that runs, and the second one does what it did
  before. TTextTestRunner registers its result. }
procedure InstallHandler;
procedure RemoveHandler;
procedure RegisterResult(AResult: TTestResult);
function RemoveResult(AResult: TTestResult): Boolean;

{ unittest.main() for these classes: reads the command line, runs the
  tests and ends the program with exit code 0, 1 (failures) or 5 (no
  tests ran). }
procedure UnitTestMain(const Classes: array of TTestCaseClass);

{ What an exception is called in a report }
function RaisedOf(E: TObject): TRaised;
{ traceback.format_exception_only: 'ValueError: text' and a line end }
function RaisedText(const R: TRaised): string;

implementation

uses
  BigNum, ReprLib, PPrint, DiffLib, Re, FnMatch, TimeX, Signal;

type
  { The test should stop: failfast in a subtest }
  EShouldStop = class(Exception);

  { what is known about the class of a test }
  TClassState = record
    Cls: TTestCaseClass;
    SetUpFailed: Boolean;
    Cleanups: TTestCleanups;
  end;
  TModuleFixture = record
    Name: string;
    SetUp, TearDown: TProcedure;
  end;

var
  { these live as long as the program, as the classes do }
  ClassStates: array of TClassState;
  ModuleFixtures: array of TModuleFixture;
  ModuleCleanups: TTestCleanups;

const
  { how long a value may be in a message, and what is kept of it }
  cMaxLength = 80;
  cPlaceholderLen = 12;
  cMinBeginLen = 5;
  cMinEndLen = 5;
  cMinCommonLen = 5;
  cMinDiffLen = cMaxLength - (cMinBeginLen + cPlaceholderLen +
    cMinCommonLen + cPlaceholderLen + cMinEndLen);
  { longer texts are not compared line by line }
  cDiffThreshold = 65536;
  { a longer list of differences is left out of the message }
  cDefaultMaxDiff = 80 * 8;

function ESkipTest.PyName: string;
begin
  Result := 'unittest.case.SkipTest';
end;

{ ---- Small helpers ---- }

procedure Push(var List: TStringArray; const S: string);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := S;
end;

function StrClass(Cls: TClass): string;
begin
  Result := Cls.UnitName + '.' + Cls.ClassName;
end;

function RaisedOf(E: TObject): TRaised;
begin
  { kept, because the exception object is gone after the handler }
  Result.ClassRef := E.ClassType;
  Result.Name := E.ClassName;
  Result.Text := '';
  Result.IsSkip := E is ESkipTest;
  { a wrong assertion, not an error in the test }
  Result.IsFailure := (E is EPyAssertionError) or (E is EAssertionFailed);
  if E is Exception then
    Result.Text := Exception(E).Message;
  { the name that Python has for it }
  if E is EPyError then
    Result.Name := EPyError(E).PyName
  else if E is EAssertionFailed then
    Result.Name := 'AssertionError';
end;

function RaisedText(const R: TRaised): string;
begin
  Result := R.Name;
  { a line for the report, without the place in the program }
  if R.Text <> '' then
    Result := Result + ': ' + R.Text;
  Result := Result + #10;
end;

function NameOfClass(Cls: TClass): string;
var
  E: TObject;
begin
  Result := Cls.ClassName;
  if Cls.InheritsFrom(EPyError) then
  begin
    { PyName is a method of the object }
    E := Cls.NewInstance;
    try
      Result := EPyError(E).PyName;
    finally
      E.FreeInstance;
    end;
  end;
end;

{ Text as code points, one string each }
function CharsOf(const S: string): TStringArray;
var
  I, N, Len: Integer;
begin
  Result := nil;
  { at most one character for each byte }
  SetLength(Result, Length(S));
  I := 1;
  N := 0;
  while I <= Length(S) do
  begin
    Len := 1;
    { the first byte of a longer character }
    if Ord(S[I]) >= $C0 then
      while (I + Len <= Length(S)) and (Ord(S[I + Len]) and $C0 = $80) do
        Inc(Len);
    Result[N] := Copy(S, I, Len);
    Inc(N);
    Inc(I, Len);
  end;
  SetLength(Result, N);
end;

function JoinChars(const C: TStringArray; First, Count: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := First to First + Count - 1 do
    Result := Result + C[I];
end;

function CharCount(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    { not the bytes that go on with a character }
    if Ord(S[I]) and $C0 <> $80 then
      Inc(Result);
end;

function Shorten(const S: string; PrefixLen, SuffixLen: Integer): string;
var
  C: TStringArray;
  Skip: Integer;
begin
  C := CharsOf(S);
  Skip := Length(C) - PrefixLen - SuffixLen;
  { the note would not be shorter than the text }
  if Skip <= cPlaceholderLen then
    Exit(S);
  { the start, a note, and the end }
  Result := JoinChars(C, 0, PrefixLen) + '[' + IntToStr(Skip) + ' chars]' +
    JoinChars(C, Length(C) - SuffixLen, SuffixLen);
end;

procedure CommonShortenRepr(const First, Second: TPickleValue;
  out S1, S2: string);
var
  C1, C2: TStringArray;
  MaxLen, PrefixLen, CommonLen: Integer;
  Prefix: string;
begin
  S1 := PyArgs.PyRepr(First);
  S2 := PyArgs.PyRepr(Second);
  C1 := CharsOf(S1);
  C2 := CharsOf(S2);
  MaxLen := Length(C1);
  if Length(C2) > MaxLen then
    MaxLen := Length(C2);
  { short enough as they are }
  if MaxLen <= cMaxLength then
    Exit;
  PrefixLen := 0;
  { the part at the start that both have in common }
  while (PrefixLen < Length(C1)) and (PrefixLen < Length(C2)) and
    (C1[PrefixLen] = C2[PrefixLen]) do
    Inc(PrefixLen);
  Prefix := JoinChars(C1, 0, PrefixLen);
  { how much of the common part may stay }
  CommonLen := cMaxLength - (MaxLen - PrefixLen + cMinBeginLen +
    cPlaceholderLen);
  { shorten only the common part }
  if CommonLen > cMinCommonLen then
  begin
    Prefix := Shorten(Prefix, cMinBeginLen, CommonLen);
    S1 := Prefix + JoinChars(C1, PrefixLen, Length(C1) - PrefixLen);
    S2 := Prefix + JoinChars(C2, PrefixLen, Length(C2) - PrefixLen);
  end
  else
  { shorten the common part and also what follows }
  begin
    Prefix := Shorten(Prefix, cMinBeginLen, cMinCommonLen);
    S1 := Prefix + Shorten(JoinChars(C1, PrefixLen, Length(C1) - PrefixLen),
      cMinDiffLen, cMinEndLen);
    S2 := Prefix + Shorten(JoinChars(C2, PrefixLen, Length(C2) - PrefixLen),
      cMinDiffLen, cMinEndLen);
  end;
end;

{ str.splitlines for the line ends of files }
function SplitLines(const S: string; KeepEnds: Boolean): TStringArray;
var
  I, Start, Stop: Integer;
begin
  Result := nil;
  I := 1;
  Start := 1;
  while I <= Length(S) do
  begin
    { also vertical tab and form feed }
    if S[I] in [#10, #11, #12, #13] then
    begin
      Stop := I;
      { two characters, but one line end }
      if (S[I] = #13) and (I < Length(S)) and (S[I + 1] = #10) then
        Inc(I);
      if KeepEnds then
        Push(Result, Copy(S, Start, I - Start + 1))
      else
        Push(Result, Copy(S, Start, Stop - Start));
      Start := I + 1;
    end;
    Inc(I);
  end;
  { a last line without an end }
  if Start <= Length(S) then
    Push(Result, Copy(S, Start, MaxInt));
end;

function PFormat(const V: TPickleValue): string;
begin
  Result := PPrint.PpFormatValue(V, PPrint.PpDefaultOptions);
end;

function DiffOfPrints(const A, B: TPickleValue): string;
var
  Lines: TStringArray;
  I: Integer;
begin
  { each value takes several lines, then the lines are compared }
  Lines := DiffLib.NDiff(SplitLines(PFormat(A), False),
    SplitLines(PFormat(B), False));
  Result := '';
  for I := 0 to High(Lines) do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + Lines[I];
  end;
  Result := #10 + Result;
end;

{ round(Diff, Places) == 0 for Diff >= 0, exactly: Python rounds the
  exact value of the float, halves to even. }
function RoundsToZero(Diff: Double; Places: Integer): Boolean;
var
  Bits: QWord;
  Mant: Int64;
  Exponent: Integer;
  Left, Right: TBigNum;
begin
  { take the number apart into its bits }
  Bits := 0;
  Move(Diff, Bits, SizeOf(Bits));
  Exponent := Integer((Bits shr 52) and $7FF);
  { infinite, or not a number }
  if Exponent = $7FF then
    Exit(False);
  Mant := Int64(Bits and $FFFFFFFFFFFFF);
  { zero }
  if Mant or Exponent = 0 then
    Exit(True);
  { a very small number has no hidden bit }
  if Exponent = 0 then
    Exponent := 1
  else
    Mant := Mant or $10000000000000;
  { now the value is Mant * 2^Exponent }
  Exponent := Exponent - 1075;
  { Mant * 2^Exponent * 10^Places * 2 <= 1 }
  Left := BigNum.BigMul(BigNum.BigFromInt64(Mant), BigNum.BigFromInt64(2));
  Right := BigNum.BigFromInt64(1);
  { a negative number of places goes to the other side }
  if Places >= 0 then
    Left := BigNum.BigMul(Left, BigNum.BigPow(BigNum.BigFromInt64(10),
      Places))
  else
    Right := BigNum.BigPow(BigNum.BigFromInt64(10), -Places);
  { the same for the power of two }
  if Exponent >= 0 then
    Left := BigNum.BigShl(Left, Exponent)
  else
    Right := BigNum.BigShl(Right, -Exponent);
  Result := BigNum.BigCompare(Left, Right) <= 0;
end;

function ObjectRepr(Obj: TObject): string;
begin
  if Obj = nil then
    Result := 'None'
  else
    Result := '<' + StrClass(Obj.ClassType) + ' object at 0x' +
      LowerCase(HexStr(Pointer(Obj))) + '>';
end;

function IndexOfClass(Cls: TTestCaseClass): Integer;
begin
  for Result := 0 to High(ClassStates) do
    if ClassStates[Result].Cls = Cls then
      Exit;
  { a class that is seen for the first time }
  SetLength(ClassStates, Length(ClassStates) + 1);
  Result := High(ClassStates);
  ClassStates[Result].Cls := Cls;
  ClassStates[Result].SetUpFailed := False;
  ClassStates[Result].Cleanups := nil;
end;

{ IndexOfClass can move the array, so it cannot stand in the index }
function SetUpFailed(Cls: TTestCaseClass): Boolean;
var
  I: Integer;
begin
  I := IndexOfClass(Cls);
  Result := ClassStates[I].SetUpFailed;
end;

procedure SetModuleFixture(const UnitName: string; ASetUp,
  ATearDown: TProcedure);
var
  I: Integer;
begin
  { a unit has only one pair of these }
  I := 0;
  while (I < Length(ModuleFixtures)) and
    not SameText(ModuleFixtures[I].Name, UnitName) do
    Inc(I);
  if I = Length(ModuleFixtures) then
    SetLength(ModuleFixtures, I + 1);
  ModuleFixtures[I].Name := UnitName;
  ModuleFixtures[I].SetUp := ASetUp;
  ModuleFixtures[I].TearDown := ATearDown;
end;

{ one more to do at the end }
procedure AddTo(var List: TTestCleanups; const Cleanup: TTestCleanup);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := Cleanup;
end;

{ the last one that was added, which is taken off before it runs, as it
  may add others }
function TakeFrom(var List: TTestCleanups): TTestCleanup;
begin
  Result := List[High(List)];
  SetLength(List, High(List));
end;

function ProcCleanup(Proc: TProcedure): TTestCleanup;
begin
  Result := Default(TTestCleanup);
  Result.Proc := Proc;
end;

{ enters a manager and gives the cleanup that leaves it }
function EnterManager(CM: TAbstractContextManager;
  out Cleanup: TTestCleanup): Pointer;
begin
  Cleanup := Default(TTestCleanup);
  Cleanup.Manager := CM;
  try
    Result := CM.Enter;
  except
    { it was not entered, so it is not left }
    CM.Free;
    raise;
  end;
end;

procedure DoCleanup(const Cleanup: TTestCleanup);
begin
  if Assigned(Cleanup.Method) then
    Cleanup.Method()
  else if Assigned(Cleanup.Proc) then
    Cleanup.Proc()
  else if Cleanup.Manager <> nil then
    try
      { __exit__(None, None, None) }
      Cleanup.Manager.Exit(Default(TContextExcInfo));
    finally
      Cleanup.Manager.Free;
    end;
end;

procedure AddModuleCleanup(Proc: TProcedure);
begin
  AddTo(ModuleCleanups, ProcCleanup(Proc));
end;

function EnterModuleContext(CM: TAbstractContextManager): Pointer;
var
  Cleanup: TTestCleanup;
begin
  Result := EnterManager(CM, Cleanup);
  AddTo(ModuleCleanups, Cleanup);
end;

{ Runs all of them; the first exception is what remains. }
function DoModuleCleanups(out Err: TRaised): Boolean;
begin
  Result := True;
  Err := Default(TRaised);
  { the last one that was added runs first }
  while ModuleCleanups <> nil do
  begin
    try
      DoCleanup(TakeFrom(ModuleCleanups));
    except
      { Ctrl-C ends the run }
      on ESignalKeyboardInterrupt do
        raise;
      on E: TObject do
      begin
        { only the first error is reported }
        if Result then
          Err := RaisedOf(E);
        Result := False;
      end;
    end;
  end;
end;

{ ---- TTestMarks ---- }

procedure TTestMarks.Skip(const TestName, Reason: string);
begin
  Push(FNames, TestName);
  Push(FReasons, Reason);
end;

procedure TTestMarks.SkipIf(Condition: Boolean; const TestName,
  Reason: string);
begin
  if Condition then
    Skip(TestName, Reason);
end;

procedure TTestMarks.SkipUnless(Condition: Boolean; const TestName,
  Reason: string);
begin
  if not Condition then
    Skip(TestName, Reason);
end;

procedure TTestMarks.SkipClass(const Reason: string);
begin
  FClassSkip := True;
  FClassReason := Reason;
end;

procedure TTestMarks.ExpectFailure(const TestName: string);
begin
  Push(FExpected, TestName);
end;

procedure TTestMarks.Doc(const TestName, Text: string);
begin
  Push(FDocNames, TestName);
  Push(FDocs, Text);
end;

function TTestMarks.IsSkipped(const TestName: string;
  out Reason: string): Boolean;
var
  I: Integer;
begin
  { the reason of the whole class goes first }
  Reason := FClassReason;
  Result := FClassSkip;
  for I := 0 to High(FNames) do
    if SameText(FNames[I], TestName) then
    begin
      if Reason = '' then
        Reason := FReasons[I];
      Exit(True);
    end;
end;

function TTestMarks.IsExpectedFailure(const TestName: string): Boolean;
var
  S: string;
begin
  Result := False;
  for S in FExpected do
    Result := Result or SameText(S, TestName);
end;

function TTestMarks.DocOf(const TestName: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FDocNames) do
    if SameText(FDocNames[I], TestName) then
      Result := FDocs[I];
end;

{ ---- TTestBase ---- }

function TTestBase.Id: string;
begin
  Result := StrClass(ClassType);
end;

function TTestBase.Str: string;
begin
  Result := Id;
end;

function TTestBase.ShortDescription: string;
begin
  Result := '';
end;

{ ---- TTestOutcome ---- }

constructor TTestOutcome.Create(AResult: TTestResult);
begin
  FResult := AResult;
  FSuccess := True;
end;

{ ---- TTestCase: running ---- }

constructor TTestCase.Create(const AMethodName: string);
begin
  inherited Create;
  FMethodName := AMethodName;
  LongMessage := True;
  { the usual values of Python }
  MaxDiff := cDefaultMaxDiff;
  FMarks := TTestMarks.Create;
  { the class marks its tests here }
  Configure(FMarks);
  { RunTest can be overridden instead }
  if (MethodAddress(AMethodName) = nil) and
    not SameText(AMethodName, 'RunTest') then
    raise EPyValueError.Create('no such test method in <class ''' +
      StrClass(ClassType) + '''>: ' + AMethodName);
end;

destructor TTestCase.Destroy;
begin
  FMarks.Free;
  inherited Destroy;
end;

{ for the descendants }
procedure TTestCase.SetUp;
begin
end;

procedure TTestCase.TearDown;
begin
end;

class procedure TTestCase.SetUpClass;
begin
end;

class procedure TTestCase.TearDownClass;
begin
end;

class procedure TTestCase.Configure(Marks: TTestMarks);
begin
  { nothing to mark here; the check is for a wrong call }
  if Marks = nil then
    raise EPyValueError.Create('no marks');
end;

procedure TTestCase.RunTest;
var
  M: TMethod;
  Method: TTestMethod;
begin
  { a method value from the address and this object }
  M.Code := MethodAddress(FMethodName);
  M.Data := Self;
  Method := TTestMethod(M);
  Method();
end;

procedure TTestCase.AddCleanup(Method: TTestMethod);
var
  Cleanup: TTestCleanup;
begin
  Cleanup := Default(TTestCleanup);
  Cleanup.Method := Method;
  PushCleanup(Cleanup);
end;

procedure TTestCase.AddCleanup(Proc: TProcedure);
begin
  PushCleanup(ProcCleanup(Proc));
end;

class procedure TTestCase.AddClassCleanup(Proc: TProcedure);
var
  I: Integer;
begin
  { the class itself, not an object }
  I := IndexOfClass(TTestCaseClass(ClassType));
  AddTo(ClassStates[I].Cleanups, ProcCleanup(Proc));
end;

class function TTestCase.EnterClassContext(
  CM: TAbstractContextManager): Pointer;
var
  I: Integer;
  Cleanup: TTestCleanup;
begin
  Result := EnterManager(CM, Cleanup);
  I := IndexOfClass(TTestCaseClass(ClassType));
  AddTo(ClassStates[I].Cleanups, Cleanup);
end;

function TTestCase.EnterContext(CM: TAbstractContextManager): Pointer;
var
  Cleanup: TTestCleanup;
begin
  Result := EnterManager(CM, Cleanup);
  PushCleanup(Cleanup);
end;

procedure TTestCase.AddTypeEqualityFunc(Kind: TPickleKind;
  Func: TTestEquality);
var
  I: Integer;
begin
  { the last one for a kind counts }
  I := 0;
  while (I < Length(FEqualKinds)) and (FEqualKinds[I] <> Kind) do
    Inc(I);
  if I = Length(FEqualKinds) then
  begin
    SetLength(FEqualKinds, I + 1);
    SetLength(FEqualFuncs, I + 1);
  end;
  FEqualKinds[I] := Kind;
  FEqualFuncs[I] := Func;
end;

procedure TTestCase.PushCleanup(const Cleanup: TTestCleanup);
begin
  AddTo(FCleanups, Cleanup);
end;

procedure TTestCase.CallMethod(Method: TTestMethod; Nested: TTestNested;
  Proc: TProcedure);
begin
  { only one of the three is given }
  if Assigned(Method) then
    Method()
  else if Assigned(Nested) then
    Nested()
  else if Assigned(Proc) then
    Proc();
end;

{ _Outcome.testPartExecutor around one call }
procedure TTestCase.ExecutePart(Test: TTestBase; Method: TTestMethod;
  Nested: TTestNested; Proc: TProcedure; IsSubTest: Boolean);
var
  OldSuccess: Boolean;
  Err: TRaised;
begin
  { the success of this part alone is wanted }
  OldSuccess := FOutcome.FSuccess;
  FOutcome.FSuccess := True;
  try
    CallMethod(Method, Nested, Proc);
    { a subtest that went well }
    if IsSubTest and FOutcome.FSuccess then
      FOutcome.FResult.AddSubTest(Self, TSubTest(Test), False,
        Default(TRaised));
  except
    { the test stops, but everything has been reported }
    on EShouldStop do ;
    { Ctrl-C ends the run }
    on ESignalKeyboardInterrupt do
      raise;
    on E: TObject do
    begin
      Err := RaisedOf(E);
      { not an error: the test was left out }
      if Err.IsSkip then
      begin
        FOutcome.FSuccess := False;
        FOutcome.FResult.AddSkip(Test, Err.Text);
      end
      { kept until the end of the test }
      else if FOutcome.FExpectingFailure then
      begin
        FOutcome.FHasExpectedFailure := True;
        FOutcome.FExpectedFailure := Err;
      end
      else
      { a failed assertion, or some other error }
      begin
        FOutcome.FSuccess := False;
        if IsSubTest then
          FOutcome.FResult.AddSubTest(Self, TSubTest(Test), True, Err)
        else if Err.IsFailure then
          FOutcome.FResult.AddFailure(Test, Err)
        else
          FOutcome.FResult.AddError(Test, Err);
      end;
    end;
  end;
  { the test is only right if all of its parts are }
  FOutcome.FSuccess := FOutcome.FSuccess and OldSuccess;
end;

procedure TTestCase.Run(AResult: TTestResult);
var
  Reason: string;
  Expecting: Boolean;
  StartTime: Double;
begin
  AResult.StartTest(Self);
  try
    { skipped by a mark: not even SetUp runs }
    if FMarks.IsSkipped(FMethodName, Reason) then
    begin
      AResult.AddSkip(Self, Reason);
      Exit;
    end;
    Expecting := FMarks.IsExpectedFailure(FMethodName);
    FOutcome := TTestOutcome.Create(AResult);
    try
      StartTime := TimeX.PerfCounter;
      { without SetUp, neither the test nor TearDown runs }
      ExecutePart(Self, @CallSetUp, nil, nil, False);
      if FOutcome.FSuccess then
      begin
        FOutcome.FExpectingFailure := Expecting;
        ExecutePart(Self, @CallTestMethod, nil, nil, False);
        FOutcome.FExpectingFailure := False;
        ExecutePart(Self, @CallTearDown, nil, nil, False);
      end;
      { the cleanups run in any case }
      DoCleanups;
      AResult.AddDuration(Self, TimeX.PerfCounter - StartTime);
      if FOutcome.FSuccess then
      begin
        { nothing went wrong }
        if not Expecting then
          AResult.AddSuccess(Self)
        else if FOutcome.FHasExpectedFailure then
          AResult.AddExpectedFailure(Self, FOutcome.FExpectedFailure)
        { the failure was expected but did not come }
        else
          AResult.AddUnexpectedSuccess(Self);
      end;
    finally
      FreeAndNil(FOutcome);
    end;
  finally
    { also after a test that was skipped }
    AResult.StopTest(Self);
  end;
end;

procedure TTestCase.CallSetUp;
begin
  SetUp;
end;

procedure TTestCase.CallTestMethod;
begin
  RunTest;
end;

procedure TTestCase.CallTearDown;
begin
  TearDown;
end;

procedure TTestCase.CallCleanup(const Cleanup: TTestCleanup);
begin
  DoCleanup(Cleanup);
end;

{ the cleanup that DoCleanups has taken }
procedure TTestCase.RunCleanup;
var
  Cleanup: TTestCleanup;
begin
  { a copy, as the cleanup may call DoCleanups }
  Cleanup := FCleanup;
  CallCleanup(Cleanup);
end;

function TTestCase.DoCleanups: Boolean;
begin
  { the last one that was added runs first }
  while FCleanups <> nil do
  begin
    FCleanup := TakeFrom(FCleanups);
    { inside of a test, errors go into the result }
    if FOutcome <> nil then
      ExecutePart(Self, @RunCleanup, nil, nil, False)
    else
      RunCleanup;
  end;
  Result := (FOutcome = nil) or FOutcome.FSuccess;
end;

procedure TTestCase.Debug;
var
  Reason: string;
begin
  { here nothing is caught, so that a debugger sees all errors }
  if FMarks.IsSkipped(FMethodName, Reason) then
    raise ESkipTest.Create(Reason);
  CallSetUp;
  CallTestMethod;
  CallTearDown;
  DoCleanups;
end;

function TTestCase.CountTestCases: Integer;
begin
  Result := 1;
end;

function TTestCase.Id: string;
begin
  Result := StrClass(ClassType) + '.' + FMethodName;
end;

function TTestCase.Str: string;
begin
  Result := FMethodName + ' (' + Id + ')';
end;

function TTestCase.ShortDescription: string;
var
  P: Integer;
begin
  Result := Trim(FMarks.DocOf(FMethodName));
  { the first line only }
  P := Pos(#10, Result);
  if P > 0 then
    Result := Trim(Copy(Result, 1, P - 1));
end;

function TTestCase.Repr: string;
begin
  Result := '<' + StrClass(ClassType) + ' testMethod=' + FMethodName + '>';
end;

procedure TTestCase.SkipTest(const Reason: string);
begin
  raise ESkipTest.Create(Reason);
end;

procedure TTestCase.DoSubTest(const Msg: string; HasMsg: Boolean;
  const Params: array of TPickleValue; Method: TTestMethod;
  Nested: TTestNested);
var
  Part: TSubTest;
  Parent: TTestBase;
  I, J, N: Integer;
  Known: Boolean;
begin
  { names and values take turns }
  if Odd(Length(Params)) then
    raise EPyValueError.Create('SubTest takes names and values in pairs');
  { in Debug there is no result }
  if FOutcome = nil then
  begin
    CallMethod(Method, Nested, nil);
    Exit;
  end;
  { a subtest may stand inside another one }
  Parent := FSubTest;
  Part := TSubTest.Create;
  try
    Part.FTestCase := Self;
    Part.FMessage := Msg;
    Part.FHasMessage := HasMsg;
    for I := 0 to Length(Params) div 2 - 1 do
    begin
      Push(Part.FNames, Params[2 * I].StringValue);
      SetLength(Part.FValues, I + 1);
      Part.FValues[I] := Params[2 * I + 1];
    end;
    { the values of the outer subtest are shown too }
    if Parent <> nil then
      for I := 0 to High(TSubTest(Parent).FNames) do
      begin
        Known := False;
        for J := 0 to High(Part.FNames) do
          Known := Known or (Part.FNames[J] = TSubTest(Parent).FNames[I]);
        { a name of the inner one wins }
        if not Known then
        begin
          N := Length(Part.FNames);
          Push(Part.FNames, TSubTest(Parent).FNames[I]);
          SetLength(Part.FValues, N + 1);
          Part.FValues[N] := TSubTest(Parent).FValues[I];
        end;
      end;
    FSubTest := Part;
    try
      ExecutePart(Part, Method, Nested, nil, True);
      { a wrong subtest does not stop the test, unless it is told so }
      if not FOutcome.FSuccess then
      begin
        if FOutcome.FResult.FailFast then
          raise EShouldStop.Create('failfast');
      end
      { the expected failure has come, so the rest is not needed }
      else if FOutcome.FHasExpectedFailure then
        raise EShouldStop.Create('expected failure');
    finally
      FSubTest := Parent;
    end;
  finally
    Part.Free;
  end;
end;

procedure TTestCase.SubTest(const Params: array of TPickleValue;
  Body: TTestNested);
begin
  DoSubTest('', False, Params, nil, Body);
end;

procedure TTestCase.SubTest(const Params: array of TPickleValue;
  Body: TTestMethod);
begin
  DoSubTest('', False, Params, Body, nil);
end;

procedure TTestCase.SubTest(const Msg: string;
  const Params: array of TPickleValue; Body: TTestNested);
begin
  DoSubTest(Msg, True, Params, nil, Body);
end;

procedure TTestCase.SubTest(const Msg: string;
  const Params: array of TPickleValue; Body: TTestMethod);
begin
  DoSubTest(Msg, True, Params, Body, nil);
end;

{ ---- TTestCase: assertions ---- }

function TTestCase.FormatMessage(const Msg, StandardMsg: string): string;
begin
  if Msg = '' then
    Result := StandardMsg
  { both texts }
  else if LongMessage then
    Result := StandardMsg + ' : ' + Msg
  else
    Result := Msg;
end;

function TTestCase.TruncateMessage(const Message, Diff: string): string;
var
  N: Integer;
begin
  N := CharCount(Diff);
  { the differences may be too long }
  if (MaxDiff = cNoMaxDiff) or (N <= MaxDiff) then
    Result := Message + Diff
  else
    Result := Message + #10'Diff is ' + IntToStr(N) + ' characters long. ' +
      'Set self.maxDiff to None to see it.';
end;

procedure TTestCase.Fail(const Msg: string);
begin
  { Python shows None if there is no message }
  if Msg = '' then
    raise EPyAssertionError.Create('None');
  raise EPyAssertionError.Create(Msg);
end;

procedure TTestCase.AssertTrue(Expr: Boolean; const Msg: string);
begin
  if not Expr then
    Fail(FormatMessage(Msg, 'False is not true'));
end;

procedure TTestCase.AssertFalse(Expr: Boolean; const Msg: string);
begin
  if Expr then
    Fail(FormatMessage(Msg, 'True is not false'));
end;

procedure TTestCase.AssertEqual(const First, Second: TPickleValue;
  const Msg: string);
var
  S1, S2: string;
  I: Integer;
begin
  { a check of the test itself goes first }
  if First.Kind = Second.Kind then
    for I := 0 to High(FEqualKinds) do
      if FEqualKinds[I] = First.Kind then
      begin
        FEqualFuncs[I](First, Second, Msg);
        Exit;
      end;
  { the special checks give a better message; most of them raise }
  if First.Kind = Second.Kind then
    case First.Kind of
      pkDict: AssertDictEqual(First, Second, Msg);
      pkList: AssertListEqual(First, Second, Msg);
      pkTuple: AssertTupleEqual(First, Second, Msg);
      pkSet, pkFrozenSet: AssertSetEqual(First, Second, Msg);
      pkStr: AssertMultiLineEqual(First.StringValue, Second.StringValue,
        Msg);
    end;
  { different kinds, or a kind without a check of its own }
  if not PyArgs.PyIsEqual(First, Second) then
  begin
    CommonShortenRepr(First, Second, S1, S2);
    Fail(FormatMessage(Msg, S1 + ' != ' + S2));
  end;
end;

procedure TTestCase.AssertNotEqual(const First, Second: TPickleValue;
  const Msg: string);
begin
  if PyArgs.PyIsEqual(First, Second) then
    Fail(FormatMessage(Msg, PyArgs.PyRepr(First) + ' == ' +
      PyArgs.PyRepr(Second)));
end;

procedure TTestCase.AssertAlmostEqual(First, Second: Double;
  Places: Integer; const Msg: string);
var
  Diff: Double;
begin
  { also for two infinite values }
  if First = Second then
    Exit;
  Diff := Abs(First - Second);
  if not RoundsToZero(Diff, Places) then
    Fail(FormatMessage(Msg, PyArgs.PyRepr(First) + ' != ' +
      PyArgs.PyRepr(Second) + ' within ' + IntToStr(Places) + ' places (' +
      PyArgs.PyRepr(Diff) + ' difference)'));
end;

procedure TTestCase.AssertNotAlmostEqual(First, Second: Double;
  Places: Integer; const Msg: string);
begin
  if (First = Second) or RoundsToZero(Abs(First - Second), Places) then
    Fail(FormatMessage(Msg, PyArgs.PyRepr(First) + ' == ' +
      PyArgs.PyRepr(Second) + ' within ' + IntToStr(Places) + ' places'));
end;

procedure TTestCase.AssertWithin(First, Second, Delta: Double;
  const Msg: string);
var
  Diff: Double;
begin
  if First = Second then
    Exit;
  Diff := Abs(First - Second);
  { written with not, so that NaN counts as different }
  if not (Diff <= Delta) then
    Fail(FormatMessage(Msg, PyArgs.PyRepr(First) + ' != ' +
      PyArgs.PyRepr(Second) + ' within ' + PyArgs.PyRepr(Delta) +
      ' delta (' + PyArgs.PyRepr(Diff) + ' difference)'));
end;

procedure TTestCase.AssertNotWithin(First, Second, Delta: Double;
  const Msg: string);
var
  Diff: Double;
begin
  Diff := Abs(First - Second);
  if (First = Second) or not (Diff > Delta) then
    Fail(FormatMessage(Msg, PyArgs.PyRepr(First) + ' == ' +
      PyArgs.PyRepr(Second) + ' within ' + PyArgs.PyRepr(Delta) +
      ' delta (' + PyArgs.PyRepr(Diff) + ' difference)'));
end;

function HasItems(const V: TPickleValue): Boolean;
begin
  Result := V.Kind in [pkList, pkTuple];
end;

procedure TTestCase.SequenceEqual(const Seq1, Seq2: TPickleValue;
  const Msg, SeqTypeName: string);
var
  Differing, S1, S2, Capital: string;
  I, Len1, Len2: Integer;
begin
  { what differs, for the message }
  Differing := '';
  Len1 := Length(Seq1.Items);
  Len2 := Length(Seq2.Items);
  Capital := UpCase(SeqTypeName[1]) + Copy(SeqTypeName, 2, MaxInt);
  if not HasItems(Seq1) then
    Differing := 'First ' + SeqTypeName +
      ' has no length.    Non-sequence?'
  else if not HasItems(Seq2) then
    Differing := 'Second ' + SeqTypeName +
      ' has no length.    Non-sequence?'
  else
  begin
    { nothing to report }
    if PyArgs.PyIsEqual(Seq1, Seq2) then
      Exit;
    CommonShortenRepr(Seq1, Seq2, S1, S2);
    Differing := Capital + 's differ: ' + S1 + ' != ' + S2 + #10;
    { the first place where they differ }
    I := 0;
    while (I < Len1) and (I < Len2) and
      PyArgs.PyIsEqual(Seq1.Items[I], Seq2.Items[I]) do
      Inc(I);
    { there is such a place in both }
    if (I < Len1) and (I < Len2) then
    begin
      CommonShortenRepr(Seq1.Items[I], Seq2.Items[I], S1, S2);
      Differing := Differing + #10'First differing element ' + IntToStr(I) +
        ':'#10 + S1 + #10 + S2 + #10;
    end
    else if Len1 = Len2 then
      Exit;   { the same items in sequences of another type }
    { one has more items than the other }
    if Len1 > Len2 then
      Differing := Differing + #10'First ' + SeqTypeName + ' contains ' +
        IntToStr(Len1 - Len2) + ' additional elements.'#10 +
        'First extra element ' + IntToStr(Len2) + ':'#10 +
        PyArgs.PyRepr(Seq1.Items[Len2]) + #10
    else if Len1 < Len2 then
      Differing := Differing + #10'Second ' + SeqTypeName + ' contains ' +
        IntToStr(Len2 - Len1) + ' additional elements.'#10 +
        'First extra element ' + IntToStr(Len1) + ':'#10 +
        PyArgs.PyRepr(Seq2.Items[Len1]) + #10;
  end;
  { the message ends with a comparison of the lines }
  Fail(FormatMessage(Msg, TruncateMessage(Differing,
    DiffOfPrints(Seq1, Seq2))));
end;

procedure TTestCase.AssertSequenceEqual(const Seq1, Seq2: TPickleValue;
  const Msg: string);
begin
  SequenceEqual(Seq1, Seq2, Msg, 'sequence');
end;

procedure TTestCase.AssertListEqual(const List1, List2: TPickleValue;
  const Msg: string);
begin
  if List1.Kind <> pkList then
    Fail('First sequence is not a list: ' + PyArgs.PyRepr(List1));
  if List2.Kind <> pkList then
    Fail('Second sequence is not a list: ' + PyArgs.PyRepr(List2));
  SequenceEqual(List1, List2, Msg, 'list');
end;

procedure TTestCase.AssertTupleEqual(const Tuple1, Tuple2: TPickleValue;
  const Msg: string);
begin
  if Tuple1.Kind <> pkTuple then
    Fail('First sequence is not a tuple: ' + PyArgs.PyRepr(Tuple1));
  if Tuple2.Kind <> pkTuple then
    Fail('Second sequence is not a tuple: ' + PyArgs.PyRepr(Tuple2));
  SequenceEqual(Tuple1, Tuple2, Msg, 'tuple');
end;

procedure TTestCase.AssertSetEqual(const Set1, Set2: TPickleValue;
  const Msg: string);
var
  Lines1, Lines2: string;
  I: Integer;
begin
  { fails in the same way as Python does without the method }
  if not (Set1.Kind in [pkSet, pkFrozenSet]) then
    Fail('first argument does not support set difference: ''' +
      Pickle.PickleTypeName(Set1) +
      ''' object has no attribute ''difference''');
  if not (Set2.Kind in [pkSet, pkFrozenSet]) then
    Fail('second argument does not support set difference: ''' +
      Pickle.PickleTypeName(Set2) +
      ''' object has no attribute ''difference''');
  Lines1 := '';
  Lines2 := '';
  { the items that the other one does not have }
  for I := 0 to High(Set1.Items) do
    if not PyArgs.PyContains(Set2, Set1.Items[I]) then
      Lines1 := Lines1 + #10 + PyArgs.PyRepr(Set1.Items[I]);
  for I := 0 to High(Set2.Items) do
    if not PyArgs.PyContains(Set1, Set2.Items[I]) then
      Lines2 := Lines2 + #10 + PyArgs.PyRepr(Set2.Items[I]);
  if Lines1 + Lines2 = '' then
    Exit;
  if Lines1 <> '' then
    Lines1 := 'Items in the first set but not the second:' + Lines1;
  if Lines2 <> '' then
  begin
    Lines2 := 'Items in the second set but not the first:' + Lines2;
    { an empty line between the two parts }
    if Lines1 <> '' then
      Lines2 := #10 + Lines2;
  end;
  Fail(FormatMessage(Msg, Lines1 + Lines2));
end;

procedure TTestCase.AssertDictEqual(const D1, D2: TPickleValue;
  const Msg: string);
var
  S1, S2: string;
begin
  if D1.Kind <> pkDict then
    Fail(PyArgs.PyRepr(D1) + ' is not an instance of <class ''dict''> : ' +
      'First argument is not a dictionary');
  if D2.Kind <> pkDict then
    Fail(PyArgs.PyRepr(D2) + ' is not an instance of <class ''dict''> : ' +
      'Second argument is not a dictionary');
  { equal, whatever the order of the keys }
  if PyArgs.PyIsEqual(D1, D2) then
    Exit;
  CommonShortenRepr(D1, D2, S1, S2);
  Fail(FormatMessage(Msg, TruncateMessage(S1 + ' != ' + S2,
    DiffOfPrints(D1, D2))));
end;

procedure TTestCase.AssertMultiLineEqual(const First, Second: string;
  const Msg: string);
var
  F, S, S1, S2, Diff: string;
  Line: string;
begin
  if First = Second then
    Exit;
  CommonShortenRepr(First, Second, S1, S2);
  { this would take too long }
  if (CharCount(First) > cDiffThreshold) or
    (CharCount(Second) > cDiffThreshold) then
    Fail(FormatMessage(Msg, S1 + ' != ' + S2));
  F := First;
  S := Second;
  if (F <> '') and (S <> '') then
  begin
    { without a line end, the last line would not fit the others }
    if (F[Length(F)] <> #10) or (S[Length(S)] <> #10) then
    begin
      F := F + #10;
      S := S + #10;
    end;
  end
  else if (S <> '') and (S[Length(S)] <> #10) then
    S := S + #10
  else if (F <> '') and (F[Length(F)] <> #10) then
    F := F + #10;
  { the lines keep their ends, so they need none here }
  Diff := #10;
  for Line in DiffLib.NDiff(SplitLines(F, True), SplitLines(S, True)) do
    Diff := Diff + Line;
  Fail(FormatMessage(Msg, TruncateMessage(S1 + ' != ' + S2, Diff)));
end;

procedure TTestCase.AssertCountEqual(const First, Second: TPickleValue;
  const Msg: string);
var
  { items that have been counted already }
  Used1, Used2: array of Boolean;
  Lines: string;

  function ItemsOf(const V: TPickleValue): Integer;
  begin
    if not (V.Kind in [pkList, pkTuple, pkSet, pkFrozenSet]) then
      raise EPyTypeError.Create('''' + Pickle.PickleTypeName(V) +
        ''' object is not iterable');
    Result := Length(V.Items);
  end;

  procedure Count(const Item: TPickleValue);
  var
    I, N1, N2: Integer;
  begin
    { counts the items equal to this one on both sides }
    N1 := 0;
    N2 := 0;
    for I := 0 to High(Used1) do
      if not Used1[I] and PyArgs.PyIsEqual(First.Items[I], Item) then
      begin
        Used1[I] := True;
        Inc(N1);
      end;
    for I := 0 to High(Used2) do
      if not Used2[I] and PyArgs.PyIsEqual(Second.Items[I], Item) then
      begin
        Used2[I] := True;
        Inc(N2);
      end;
    { the same number: no difference }
    if N1 = N2 then
      Exit;
    if Lines <> '' then
      Lines := Lines + #10;
    Lines := Lines + 'First has ' + IntToStr(N1) + ', Second has ' +
      IntToStr(N2) + ':  ' + PyArgs.PyRepr(Item);
  end;

var
  I: Integer;
begin
  Used1 := nil;
  Used2 := nil;
  SetLength(Used1, ItemsOf(First));
  SetLength(Used2, ItemsOf(Second));
  Lines := '';
  { each different item is counted once }
  for I := 0 to High(Used1) do
    if not Used1[I] then
      Count(First.Items[I]);
  for I := 0 to High(Used2) do
    if not Used2[I] then
      Count(Second.Items[I]);
  if Lines <> '' then
    Fail(FormatMessage(Msg, TruncateMessage(
      'Element counts were not equal:'#10, Lines)));
end;

procedure TTestCase.AssertIn(const Member, Container: TPickleValue;
  const Msg: string);
begin
  if not PyArgs.PyContains(Container, Member) then
    Fail(FormatMessage(Msg, PyArgs.PyRepr(Member) + ' not found in ' +
      PyArgs.PyRepr(Container)));
end;

procedure TTestCase.AssertNotIn(const Member, Container: TPickleValue;
  const Msg: string);
begin
  if PyArgs.PyContains(Container, Member) then
    Fail(FormatMessage(Msg, PyArgs.PyRepr(Member) +
      ' unexpectedly found in ' + PyArgs.PyRepr(Container)));
end;

procedure TTestCase.AssertLess(const A, B: TPickleValue; const Msg: string);
begin
  { less than is the only order that all kinds have }
  if not ReprLib.PyValueLt(A, B) then
    Fail(FormatMessage(Msg, PyArgs.PyRepr(A) + ' not less than ' +
      PyArgs.PyRepr(B)));
end;

procedure TTestCase.AssertLessEqual(const A, B: TPickleValue;
  const Msg: string);
begin
  if not (ReprLib.PyValueLt(A, B) or PyArgs.PyIsEqual(A, B)) then
    Fail(FormatMessage(Msg, PyArgs.PyRepr(A) +
      ' not less than or equal to ' + PyArgs.PyRepr(B)));
end;

procedure TTestCase.AssertGreater(const A, B: TPickleValue;
  const Msg: string);
begin
  { the same with the two values changed over }
  if not ReprLib.PyValueLt(B, A) then
    Fail(FormatMessage(Msg, PyArgs.PyRepr(A) + ' not greater than ' +
      PyArgs.PyRepr(B)));
end;

procedure TTestCase.AssertGreaterEqual(const A, B: TPickleValue;
  const Msg: string);
begin
  if not (ReprLib.PyValueLt(B, A) or PyArgs.PyIsEqual(A, B)) then
    Fail(FormatMessage(Msg, PyArgs.PyRepr(A) +
      ' not greater than or equal to ' + PyArgs.PyRepr(B)));
end;

procedure TTestCase.AssertIsNone(const V: TPickleValue; const Msg: string);
begin
  if V.Kind <> pkNone then
    Fail(FormatMessage(Msg, PyArgs.PyRepr(V) + ' is not None'));
end;

procedure TTestCase.AssertIsNone(Obj: TObject; const Msg: string);
begin
  if Obj <> nil then
    Fail(FormatMessage(Msg, ObjectRepr(Obj) + ' is not None'));
end;

procedure TTestCase.AssertIsNotNone(const V: TPickleValue;
  const Msg: string);
begin
  if V.Kind = pkNone then
    Fail(FormatMessage(Msg, 'unexpectedly None'));
end;

procedure TTestCase.AssertIsNotNone(Obj: TObject; const Msg: string);
begin
  if Obj = nil then
    Fail(FormatMessage(Msg, 'unexpectedly None'));
end;

procedure TTestCase.AssertIs(Obj1, Obj2: TObject; const Msg: string);
begin
  if Obj1 <> Obj2 then
    Fail(FormatMessage(Msg, ObjectRepr(Obj1) + ' is not ' +
      ObjectRepr(Obj2)));
end;

procedure TTestCase.AssertIsNot(Obj1, Obj2: TObject; const Msg: string);
begin
  if Obj1 = Obj2 then
    Fail(FormatMessage(Msg, 'unexpectedly identical: ' +
      ObjectRepr(Obj1)));
end;

procedure TTestCase.AssertIsInstance(Obj: TObject; Cls: TClass;
  const Msg: string);
begin
  if not (Obj is Cls) then
    Fail(FormatMessage(Msg, ObjectRepr(Obj) +
      ' is not an instance of <class ''' + StrClass(Cls) + '''>'));
end;

procedure TTestCase.AssertNotIsInstance(Obj: TObject; Cls: TClass;
  const Msg: string);
begin
  if Obj is Cls then
    Fail(FormatMessage(Msg, ObjectRepr(Obj) +
      ' is an instance of <class ''' + StrClass(Cls) + '''>'));
end;

{ re.search; True with what matched }
function Searched(const Pattern, Text: string; out Matched: string): Boolean;
var
  M: TReMatch;
begin
  M := Re.ReSearch(Pattern, Text);
  { nil if nothing was found }
  Result := M <> nil;
  Matched := '';
  if Result then
  begin
    Matched := M.Group(0);
    M.Free;
  end;
end;

procedure TTestCase.AssertRegex(const Text, Pattern: string;
  const Msg: string);
var
  Matched: string;
begin
  { an empty pattern would always match }
  if Pattern = '' then
    Fail('expected_regex must not be empty.');
  if not Searched(Pattern, Text, Matched) then
    Fail(FormatMessage(Msg, 'Regex didn''t match: ' +
      PPrint.PpReprStr(Pattern) + ' not found in ' +
      PPrint.PpReprStr(Text)));
end;

procedure TTestCase.AssertNotRegex(const Text, Pattern: string;
  const Msg: string);
var
  Matched: string;
begin
  if Searched(Pattern, Text, Matched) then
    Fail(FormatMessage(Msg, 'Regex matched: ' + PPrint.PpReprStr(Matched) +
      ' matches ' + PPrint.PpReprStr(Pattern) + ' in ' +
      PPrint.PpReprStr(Text)));
end;

procedure TTestCase.CheckRaises(Expected: ExceptClass; const Pattern: string;
  HasPattern: Boolean; Method: TTestMethod; Nested: TTestNested;
  const Msg: string);
var
  Raised: Boolean;
  Matched: string;
begin
  Raised := False;
  { the call must raise the expected exception }
  try
    CallMethod(Method, Nested, nil);
  except
    on E: Exception do
    begin
      { some other exception goes on to the runner }
      if not E.InheritsFrom(Expected) then
        raise;
      { the test can look at it afterwards }
      FRaised := RaisedOf(E);
      Raised := True;
    end;
  end;
  if not Raised then
    Fail(FormatMessage(Msg, NameOfClass(Expected) + ' not raised'));
  { the pattern must be somewhere in the text }
  if HasPattern and not Searched(Pattern, FRaised.Text, Matched) then
    Fail(FormatMessage(Msg, '"' + Pattern + '" does not match "' +
      FRaised.Text + '"'));
end;

procedure TTestCase.AssertRaises(Expected: ExceptClass; Body: TTestNested;
  const Msg: string);
begin
  CheckRaises(Expected, '', False, nil, Body, Msg);
end;

procedure TTestCase.AssertRaises(Expected: ExceptClass; Body: TTestMethod;
  const Msg: string);
begin
  CheckRaises(Expected, '', False, Body, nil, Msg);
end;

procedure TTestCase.AssertRaisesRegex(Expected: ExceptClass;
  const Pattern: string; Body: TTestNested; const Msg: string);
begin
  CheckRaises(Expected, Pattern, True, nil, Body, Msg);
end;

procedure TTestCase.AssertRaisesRegex(Expected: ExceptClass;
  const Pattern: string; Body: TTestMethod; const Msg: string);
begin
  CheckRaises(Expected, Pattern, True, Body, nil, Msg);
end;

procedure TTestCase.CheckWarns(Registry: TWarnRegistry; Expected: TClass;
  const Pattern: string; HasPattern: Boolean; Method: TTestMethod;
  Nested: TTestNested; const Msg: string);
var
  Catcher: TCatchWarnings;
  Entered, HasFirst: Boolean;
  First, First2, Matched: string;
  Rec: TWarningRecord;
  I, Start: Integer;
begin
  HasFirst := False;
  First := '';
  { True: the warnings are recorded and not shown }
  Catcher := TCatchWarnings.Create(Registry, True);
  try
    Catcher.Enter;
    Entered := True;
    { there may be older records }
    Start := Registry.RecordCount;
    try
      { each warning is wanted, not only the first of a kind }
      Registry.FilterWarnings(waAlways, Expected);
      CallMethod(Method, Nested, nil);
      for I := Start to Registry.RecordCount - 1 do
      begin
        Rec := Registry.GetRecord(I);
        { some other warning }
        if not Rec.Category.InheritsFrom(Expected) then
          Continue;
        First2 := Rec.Message;
        { the first one is shown if none fits the pattern }
        if not HasFirst then
          First := First2;
        HasFirst := True;
        if HasPattern and not Searched(Pattern, First2, Matched) then
          Continue;
        { the test can look at it afterwards }
        FWarning := Rec;
        Exit;
      end;
    finally
      { also runs after the Exit above }
      if Entered then
        Catcher.Exit(Default(TContextExcInfo));
    end;
  finally
    Catcher.Free;
  end;
  if HasFirst then
    Fail(FormatMessage(Msg, '"' + Pattern + '" does not match "' + First +
      '"'));
  { the name without the E that Pascal classes begin with }
  Matched := Expected.ClassName;
  if Matched[1] = 'E' then
    Delete(Matched, 1, 1);
  Fail(FormatMessage(Msg, Matched + ' not triggered'));
end;

procedure TTestCase.AssertWarns(Registry: TWarnRegistry; Expected: TClass;
  Body: TTestNested; const Msg: string);
begin
  CheckWarns(Registry, Expected, '', False, nil, Body, Msg);
end;

procedure TTestCase.AssertWarns(Registry: TWarnRegistry; Expected: TClass;
  Body: TTestMethod; const Msg: string);
begin
  CheckWarns(Registry, Expected, '', False, Body, nil, Msg);
end;

procedure TTestCase.AssertWarnsRegex(Registry: TWarnRegistry;
  Expected: TClass; const Pattern: string; Body: TTestNested;
  const Msg: string);
begin
  CheckWarns(Registry, Expected, Pattern, True, nil, Body, Msg);
end;

procedure TTestCase.AssertWarnsRegex(Registry: TWarnRegistry;
  Expected: TClass; const Pattern: string; Body: TTestMethod;
  const Msg: string);
begin
  CheckWarns(Registry, Expected, Pattern, True, Body, nil, Msg);
end;

type
  { _CapturingHandler }
  TCapturingHandler = class(TLogHandler)
  public
    Records, Output: TStringArray;
    procedure Emit(var Rec: TLogRecord); override;
  end;

procedure TCapturingHandler.Emit(var Rec: TLogRecord);
begin
  { keeps the texts instead of writing them }
  Push(Output, FormatRecord(Rec));
  Push(Records, Rec.Message);
end;

procedure TTestCase.CheckLogs(Logger: TLogLogger; Level: Integer;
  NoLogs: Boolean; Method: TTestMethod; Nested: TTestNested;
  const Msg: string);
var
  Handler: TCapturingHandler;
  OldHandlers: TLogHandlerArray;
  OldLevel, I: Integer;
  OldPropagate: Boolean;
  Found: TPickleValue;
begin
  Handler := TCapturingHandler.Create;
  try
    Handler.SetLevel(Level);
    Handler.SetFormatter(TLogFormatter.Create(
      '%(levelname)s:%(name)s:%(message)s'));
    { what must be restored at the end }
    OldHandlers := Logger.Handlers;
    OldLevel := Logger.Level;
    OldPropagate := Logger.Propagate;
    { only our handler listens, and no parent gets the records }
    Logger.Handlers := nil;
    SetLength(Logger.Handlers, 1);
    Logger.Handlers[0] := Handler;
    Logger.SetLevel(Level);
    Logger.Propagate := False;
    try
      CallMethod(Method, Nested, nil);
    finally
      Logger.Handlers := OldHandlers;
      Logger.Propagate := OldPropagate;
      Logger.SetLevel(OldLevel);
    end;
    { the test can look at them }
    FLogRecords := Handler.Records;
    FLogOutput := Handler.Output;
  finally
    { the handler does not own its formatter }
    Handler.Formatter.Free;
    Handler.Formatter := nil;
    Handler.Free;
  end;
  { no logs were expected, but there are some }
  if NoLogs and (FLogOutput <> nil) then
  begin
    Found := Pickle.PickleList;
    SetLength(Found.Items, Length(FLogOutput));
    for I := 0 to High(FLogOutput) do
      Found.Items[I] := FLogOutput[I];
    Fail(FormatMessage(Msg, 'Unexpected logs found: ' +
      PyArgs.PyRepr(Found)));
  end;
  if not NoLogs and (FLogOutput = nil) then
    Fail(FormatMessage(Msg, 'no logs of level ' +
      Logging.LogGetLevelName(Level) + ' or higher triggered on ' +
      Logger.Name));
end;

procedure TTestCase.AssertLogs(const Logger: string; Level: Integer;
  Body: TTestNested; const Msg: string);
begin
  CheckLogs(Logging.LogGetLogger(Logger), Level, False, nil, Body, Msg);
end;

procedure TTestCase.AssertLogs(const Logger: string; Level: Integer;
  Body: TTestMethod; const Msg: string);
begin
  CheckLogs(Logging.LogGetLogger(Logger), Level, False, Body, nil, Msg);
end;

procedure TTestCase.AssertNoLogs(const Logger: string; Level: Integer;
  Body: TTestNested; const Msg: string);
begin
  CheckLogs(Logging.LogGetLogger(Logger), Level, True, nil, Body, Msg);
end;

procedure TTestCase.AssertNoLogs(const Logger: string; Level: Integer;
  Body: TTestMethod; const Msg: string);
begin
  CheckLogs(Logging.LogGetLogger(Logger), Level, True, Body, nil, Msg);
end;

{ ---- TFunctionTestCase ---- }

constructor TFunctionTestCase.CreateFunction(ATest: TProcedure;
  const AName: string; ASetUp, ATearDown: TProcedure;
  const ADescription: string);
begin
  { without a method name, as a function is called }
  Create;
  FTest := ATest;
  FName := AName;
  FSetUp := ASetUp;
  FTearDown := ATearDown;
  FDescription := ADescription;
end;

procedure TFunctionTestCase.RunTest;
begin
  FTest();
end;

procedure TFunctionTestCase.SetUp;
begin
  if Assigned(FSetUp) then
    FSetUp();
end;

procedure TFunctionTestCase.TearDown;
begin
  if Assigned(FTearDown) then
    FTearDown();
end;

function TFunctionTestCase.Id: string;
begin
  Result := FName;
end;

function TFunctionTestCase.Str: string;
begin
  Result := 'unittest.case.FunctionTestCase (' + FName + ')';
end;

function TFunctionTestCase.ShortDescription: string;
begin
  Result := FDescription;
end;

{ ---- TSubTest ---- }

procedure TSubTest.Run(AResult: TTestResult);
begin
  raise EPyNotImplementedError.Create('subtests cannot be run directly');
end;

function TSubTest.CountTestCases: Integer;
begin
  Result := 1;
end;

function TSubTest.SubDescription: string;
var
  I: Integer;
  Params: string;
begin
  { the message in brackets, then the values }
  Result := '';
  if FHasMessage then
    Result := '[' + FMessage + ']';
  if FNames <> nil then
  begin
    Params := '';
    for I := 0 to High(FNames) do
    begin
      if I > 0 then
        Params := Params + ', ';
      Params := Params + FNames[I] + '=' + PyArgs.PyRepr(FValues[I]);
    end;
    if Result <> '' then
      Result := Result + ' ';
    Result := Result + '(' + Params + ')';
  end;
  { neither of them was given }
  if Result = '' then
    Result := '(<subtest>)';
end;

function TSubTest.Id: string;
begin
  Result := FTestCase.Id + ' ' + SubDescription;
end;

function TSubTest.Str: string;
begin
  Result := FTestCase.Str + ' ' + SubDescription;
end;

function TSubTest.ShortDescription: string;
begin
  Result := FTestCase.ShortDescription;
end;

{ ---- TErrorHolder ---- }

constructor TErrorHolder.Create(const ADescription: string);
begin
  FDescription := ADescription;
end;

procedure TErrorHolder.Run(AResult: TTestResult);
begin
  { as in Python, nothing to run }
  if AResult = nil then
    Exit;
end;

function TErrorHolder.CountTestCases: Integer;
begin
  Result := 0;
end;

function TErrorHolder.Id: string;
begin
  Result := FDescription;
end;

function TErrorHolder.Str: string;
begin
  Result := FDescription;
end;

{ ---- TTestSuite ---- }

constructor TTestSuite.Create;
begin
  FTests := TFPList.Create;
end;

destructor TTestSuite.Destroy;
var
  I: Integer;
begin
  { the suite owns its tests }
  for I := 0 to FTests.Count - 1 do
    TObject(FTests[I]).Free;
  FTests.Free;
  inherited Destroy;
end;

procedure TTestSuite.AddTest(Test: TTestBase);
begin
  FTests.Add(Test);
end;

procedure TTestSuite.AddTests(const Tests: array of TTestBase);
var
  T: TTestBase;
begin
  for T in Tests do
    AddTest(T);
end;

function TTestSuite.Count: Integer;
begin
  Result := FTests.Count;
end;

function TTestSuite.GetTest(Index: Integer): TTestBase;
begin
  Result := TTestBase(FTests[Index]);
end;

function TTestSuite.CountTestCases: Integer;
var
  I: Integer;
begin
  { a suite may hold other suites }
  Result := 0;
  for I := 0 to FTests.Count - 1 do
    Result := Result + Tests[I].CountTestCases;
end;

{ _createClassOrModuleLevelException }
procedure AddFixtureError(AResult: TTestResult; const Err: TRaised;
  const MethodName, Parent: string);
var
  Holder: TErrorHolder;
begin
  { an object that only carries the name in the report }
  Holder := TErrorHolder.Create(MethodName + ' (' + Parent + ')');
  try
    if Err.IsSkip then
      AResult.AddSkip(Holder, Err.Text)
    else
      AResult.AddError(Holder, Err);
  finally
    Holder.Free;
  end;
end;

procedure DoClassCleanups(AResult: TTestResult; Cls: TTestCaseClass;
  const MethodName: string);
var
  I: Integer;
begin
  I := IndexOfClass(Cls);
  while ClassStates[I].Cleanups <> nil do
  begin
    { the last one that was added runs first }
    try
      DoCleanup(TakeFrom(ClassStates[I].Cleanups));
    except
      { Ctrl-C ends the run }
      on ESignalKeyboardInterrupt do
        raise;
      on E: TObject do
        AddFixtureError(AResult, RaisedOf(E), MethodName, StrClass(Cls));
    end;
  end;
end;

procedure TTestSuite.SetUpClassOf(Test: TTestCase; AResult: TTestResult);
var
  Cls: TTestCaseClass;
  I: Integer;
begin
  Cls := TTestCaseClass(Test.ClassType);
  { the class is the same, or its tests will not run }
  if (Cls = AResult.FPreviousClass) or AResult.FModuleSetUpFailed or
    Test.FMarks.ClassSkipped then
    Exit;
  I := IndexOfClass(Cls);
  ClassStates[I].SetUpFailed := False;
  AResult.SetUpOutput;
  try
    try
      Cls.SetUpClass;
    except
      { Ctrl-C ends the run }
      on ESignalKeyboardInterrupt do
        raise;
      on E: TObject do
      begin
        ClassStates[I].SetUpFailed := True;
        AddFixtureError(AResult, RaisedOf(E), 'setUpClass', StrClass(Cls));
      end;
    end;
    { what was prepared before the error must still be cleaned up }
    if ClassStates[I].SetUpFailed then
      DoClassCleanups(AResult, Cls, 'setUpClass');
  finally
    AResult.RestoreOutput;
  end;
end;

procedure TTestSuite.TearDownPreviousClass(Test: TTestCase;
  AResult: TTestResult);
var
  Previous: TTestCaseClass;
  Marks: TTestMarks;
begin
  Previous := AResult.FPreviousClass;
  { this is the first class, or still the same one }
  if (Previous = nil) or
    ((Test <> nil) and (Test.ClassType = TClass(Previous))) then
    Exit;
  { what was not set up is not torn down }
  if SetUpFailed(Previous) or
    AResult.FModuleSetUpFailed then
    Exit;
  { asks the class for its marks }
  Marks := TTestMarks.Create;
  try
    Previous.Configure(Marks);
    { a skipped class was not set up either }
    if Marks.ClassSkipped then
      Exit;
  finally
    Marks.Free;
  end;
  AResult.SetUpOutput;
  try
    try
      Previous.TearDownClass;
    except
      { Ctrl-C ends the run }
      on ESignalKeyboardInterrupt do
        raise;
      on E: TObject do
        AddFixtureError(AResult, RaisedOf(E), 'tearDownClass',
          StrClass(Previous));
    end;
    DoClassCleanups(AResult, Previous, 'tearDownClass');
  finally
    AResult.RestoreOutput;
  end;
end;

procedure TTestSuite.ModuleFixture(Test: TTestCase; AResult: TTestResult);
var
  Module: string;
  I: Integer;
  Err: TRaised;
begin
  Module := Test.UnitName;
  { still in the same unit }
  if (AResult.FPreviousClass <> nil) and
    (AResult.FPreviousClass.UnitName = Module) then
    Exit;
  { the former unit has ended }
  ModuleTearDown(AResult);
  AResult.FModuleSetUpFailed := False;
  for I := 0 to High(ModuleFixtures) do
    if SameText(ModuleFixtures[I].Name, Module) and
      Assigned(ModuleFixtures[I].SetUp) then
    begin
      AResult.SetUpOutput;
      try
        try
          ModuleFixtures[I].SetUp();
        except
          { Ctrl-C ends the run }
          on ESignalKeyboardInterrupt do
            raise;
          on E: TObject do
          begin
            AResult.FModuleSetUpFailed := True;
            AddFixtureError(AResult, RaisedOf(E), 'setUpModule', Module);
          end;
        end;
        { clean up at once, as the tests will not run }
        if AResult.FModuleSetUpFailed and not DoModuleCleanups(Err) then
          AddFixtureError(AResult, Err, 'setUpModule', Module);
      finally
        AResult.RestoreOutput;
      end;
    end;
end;

procedure TTestSuite.ModuleTearDown(AResult: TTestResult);
var
  Module: string;
  I: Integer;
  Err: TRaised;
begin
  { no unit yet, or its setup has failed }
  if (AResult.FPreviousClass = nil) or AResult.FModuleSetUpFailed then
    Exit;
  Module := AResult.FPreviousClass.UnitName;
  AResult.SetUpOutput;
  try
    for I := 0 to High(ModuleFixtures) do
      if SameText(ModuleFixtures[I].Name, Module) and
        Assigned(ModuleFixtures[I].TearDown) then
        try
          ModuleFixtures[I].TearDown();
        except
          { Ctrl-C ends the run }
          on ESignalKeyboardInterrupt do
            raise;
          on E: TObject do
            AddFixtureError(AResult, RaisedOf(E), 'tearDownModule', Module);
        end;
    if not DoModuleCleanups(Err) then
      AddFixtureError(AResult, Err, 'tearDownModule', Module);
  finally
    AResult.RestoreOutput;
  end;
end;

procedure TTestSuite.Run(AResult: TTestResult);
var
  TopLevel: Boolean;
  I: Integer;
  Test: TTestBase;
begin
  { only the outermost suite ends the last class and unit }
  TopLevel := not AResult.FTestRunEntered;
  AResult.FTestRunEntered := True;
  for I := 0 to FTests.Count - 1 do
  begin
    { a Ctrl-C during the test before this one }
    Signal.SignalCheckSignals;
    { somebody has called Stop }
    if AResult.ShouldStop then
      Break;
    Test := Tests[I];
    if Test is TTestCase then
    begin
      { the order matters: the old class ends before the unit changes }
      TearDownPreviousClass(TTestCase(Test), AResult);
      ModuleFixture(TTestCase(Test), AResult);
      SetUpClassOf(TTestCase(Test), AResult);
      AResult.FPreviousClass := TTestCaseClass(Test.ClassType);
      { the error has been reported already }
      if AResult.FModuleSetUpFailed or
        SetUpFailed(AResult.FPreviousClass) then
        Continue;
    end;
    Test.Run(AResult);
  end;
  if TopLevel then
  begin
    { nil: there is no next test }
    TearDownPreviousClass(nil, AResult);
    ModuleTearDown(AResult);
    AResult.FTestRunEntered := False;
    AResult.FPreviousClass := nil;
  end;
end;

{ ---- TTestResult ---- }

procedure TTestResult.Add(var List: TTestIssues; Test: TTestBase;
  const Text: string);
begin
  { the texts are kept, as the test may be freed before the report }
  SetLength(List, Length(List) + 1);
  with List[High(List)] do
  begin
    TestId := Test.Id;
    TestStr := Test.Str;
    Description := GetDescription(Test);
  end;
  List[High(List)].Text := Text;
end;

function TTestResult.GetDescription(Test: TTestBase): string;
begin
  Result := Test.Str;
end;

destructor TTestResult.Destroy;
begin
  { the handler of Ctrl-C must not find it any more }
  RemoveResult(Self);
  inherited Destroy;
end;

{ what a text file does with its buffer while the output is kept: the
  user data hold the address of the text it goes to }
function KeepText(var F: TextRec): Integer;
var
  Target: PString;
  Part: string;
begin
  Move(F.UserData, Target, SizeOf(Target));
  Part := '';
  SetString(Part, PChar(F.BufPtr), F.BufPos);
  Target^ := Target^ + Part;
  F.BufPos := 0;
  Result := 0;
end;

procedure KeepOutputOf(var F: Text; Target: PString; out Saved: TSavedText);
begin
  { what was written before goes where it belongs }
  Flush(F);
  Saved.InOutFunc := TextRec(F).InOutFunc;
  Saved.FlushFunc := TextRec(F).FlushFunc;
  Move(TextRec(F).UserData, Saved.UserData, SizeOf(Saved.UserData));
  TextRec(F).InOutFunc := @KeepText;
  TextRec(F).FlushFunc := @KeepText;
  Move(Target, TextRec(F).UserData, SizeOf(Target));
end;

procedure LetOutputOf(var F: Text; const Saved: TSavedText);
begin
  Flush(F);
  TextRec(F).InOutFunc := Saved.InOutFunc;
  TextRec(F).FlushFunc := Saved.FlushFunc;
  Move(Saved.UserData, TextRec(F).UserData, SizeOf(Saved.UserData));
end;

{ _setupStdout }
procedure TTestResult.SetUpOutput;
begin
  if not Buffer or FBuffering then
    Exit;
  FBuffering := True;
  KeepOutputOf(Output, @FStdout, FTexts[0]);
  { these two are both the standard error }
  KeepOutputOf(StdErr, @FStderr, FTexts[1]);
  KeepOutputOf(ErrOutput, @FStderr, FTexts[2]);
end;

{ with a line end, if there is anything }
function EndedLine(const S: string): string;
begin
  Result := S;
  if (S <> '') and (S[Length(S)] <> #10) then
    Result := Result + #10;
end;

{ _restoreStdout }
procedure TTestResult.RestoreOutput;
begin
  if not FBuffering then
    Exit;
  LetOutputOf(Output, FTexts[0]);
  LetOutputOf(StdErr, FTexts[1]);
  LetOutputOf(ErrOutput, FTexts[2]);
  FBuffering := False;
  { after an error it is shown after all }
  if FMirrorOutput then
  begin
    if FStdout <> '' then
      System.Write(Output, STDOUT_LINE, EndedLine(FStdout));
    if FStderr <> '' then
      System.Write(StdErr, STDERR_LINE, EndedLine(FStderr));
    Flush(Output);
    Flush(StdErr);
  end;
  FStdout := '';
  FStderr := '';
end;

{ what the text files still hold }
procedure TTestResult.FlushOutput;
begin
  Flush(Output);
  Flush(StdErr);
  Flush(ErrOutput);
end;

{ _exc_info_to_string: the exception, and the output up to now }
function TTestResult.ErrorText(const Err: TRaised): string;
begin
  Result := RaisedText(Err);
  if not FBuffering then
    Exit;
  FlushOutput;
  if FStdout <> '' then
    Result := Result + STDOUT_LINE + EndedLine(FStdout);
  if FStderr <> '' then
    Result := Result + STDERR_LINE + EndedLine(FStderr);
end;

procedure TTestResult.StartTest(Test: TTestBase);
begin
  if Test <> nil then
    Inc(TestsRun);
  FMirrorOutput := False;
  SetUpOutput;
end;

procedure TTestResult.StopTest(Test: TTestBase);
begin
  RestoreOutput;
  { Test is for the descendants }
  if Test <> nil then
    FMirrorOutput := False;
end;

procedure TTestResult.StartTestRun;
begin
end;

procedure TTestResult.StopTestRun;
begin
end;

procedure TTestResult.AddError(Test: TTestBase; const Err: TRaised);
begin
  { the run ends after the first error, if wanted }
  if FailFast then
    Stop;
  Add(Errors, Test, ErrorText(Err));
  FMirrorOutput := True;
end;

procedure TTestResult.AddFailure(Test: TTestBase; const Err: TRaised);
begin
  if FailFast then
    Stop;
  Add(Failures, Test, ErrorText(Err));
  FMirrorOutput := True;
end;

procedure TTestResult.AddSubTest(Test: TTestCase; SubTest: TSubTest;
  Failed: Boolean; const Err: TRaised);
begin
  { subtests that went well are not counted }
  if not Failed or (Test = nil) then
    Exit;
  if FailFast then
    Stop;
  if Err.IsFailure then
    Add(Failures, SubTest, ErrorText(Err))
  else
    Add(Errors, SubTest, ErrorText(Err));
  FMirrorOutput := True;
end;

procedure TTestResult.AddSuccess(Test: TTestBase);
begin
  if Test = nil then
    Exit;
end;

procedure TTestResult.AddSkip(Test: TTestBase; const Reason: string);
begin
  Add(Skipped, Test, Reason);
end;

procedure TTestResult.AddExpectedFailure(Test: TTestBase;
  const Err: TRaised);
begin
  Add(ExpectedFailures, Test, ErrorText(Err));
end;

procedure TTestResult.AddUnexpectedSuccess(Test: TTestBase);
begin
  if FailFast then
    Stop;
  Add(UnexpectedSuccesses, Test, '');
end;

procedure TTestResult.AddDuration(Test: TTestBase; Elapsed: Double);
begin
  SetLength(Durations, Length(Durations) + 1);
  Durations[High(Durations)].Test := Test.Str;
  Durations[High(Durations)].Elapsed := Elapsed;
end;

procedure TTestResult.PrintErrors;
begin
end;

function TTestResult.WasSuccessful: Boolean;
begin
  { a success that was not expected is also a fault }
  Result := (Failures = nil) and (Errors = nil) and
    (UnexpectedSuccesses = nil);
end;

procedure TTestResult.Stop;
begin
  ShouldStop := True;
end;

function TTestResult.Repr: string;
begin
  Result := '<' + StrClass(ClassType) + ' run=' + IntToStr(TestsRun) +
    ' errors=' + IntToStr(Length(Errors)) + ' failures=' +
    IntToStr(Length(Failures)) + '>';
end;

{ ---- signals.py ---- }

type
  { _InterruptHandler }
  TInterruptHandler = class
  private
    FCalled: Boolean;
    FOriginal: TSignalDisposition;
    procedure CallDefault(Signum: Integer);
    procedure Handle(Signum: Integer);
  end;

var
  InterruptHandler: TInterruptHandler = nil;
  { _results }
  RunningResults: array of TTestResult;

procedure TInterruptHandler.CallDefault(Signum: Integer);
begin
  case FOriginal.Kind of
    { the action of the system is treated as Python's own handler }
    shDefault, shDefaultIntHandler: Signal.SignalDefaultIntHandler(Signum);
    shHandler: FOriginal.Handler(Signum);
  end;
  { an ignored signal is ignored }
end;

procedure TInterruptHandler.Handle(Signum: Integer);
var
  Installed: TSignalDisposition;
  R: TTestResult;
begin
  Installed := Signal.SignalGetSignal(SIG_INT);
  { called by the handler that has taken its place }
  if (Installed.Kind <> shHandler) or
    (TMethod(Installed.Handler).Data <> Pointer(Self)) then
    CallDefault(Signum);
  { the second time }
  if FCalled then
    CallDefault(Signum);
  FCalled := True;
  for R in RunningResults do
    R.Stop;
end;

procedure InstallHandler;
begin
  if InterruptHandler <> nil then
    Exit;
  InterruptHandler := TInterruptHandler.Create;
  InterruptHandler.FOriginal := Signal.SignalGetSignal(SIG_INT);
  Signal.SignalSetHandler(SIG_INT, @InterruptHandler.Handle);
end;

procedure RemoveHandler;
begin
  if InterruptHandler <> nil then
    Signal.SignalSignal(SIG_INT, InterruptHandler.FOriginal);
end;

procedure RegisterResult(AResult: TTestResult);
var
  R: TTestResult;
begin
  { once is enough }
  for R in RunningResults do
    if R = AResult then
      Exit;
  SetLength(RunningResults, Length(RunningResults) + 1);
  RunningResults[High(RunningResults)] := AResult;
end;

function RemoveResult(AResult: TTestResult): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := High(RunningResults) downto 0 do
    if RunningResults[I] = AResult then
    begin
      System.Delete(RunningResults, I, 1);
      Result := True;
    end;
end;

{ ---- TTextTestResult ---- }

constructor TTextTestResult.Create(AStream: TStream; ADescriptions: Boolean;
  Verbosity: Integer);
begin
  FStream := AStream;
  { 2 shows a line for each test, 1 a letter, 0 nothing }
  FShowAll := Verbosity > 1;
  FDots := Verbosity = 1;
  FDescriptions := ADescriptions;
  { the text output is at the start of a line }
  FNewLine := True;
end;

procedure WriteText(Stream: TStream; const S: string);
begin
  if S <> '' then
    { S[1] of an empty string would be a range error }
    Stream.WriteBuffer(S[1], Length(S));
end;

procedure TTextTestResult.Write(const S: string);
begin
  WriteText(FStream, S);
end;

procedure TTextTestResult.WriteLine(const S: string);
begin
  WriteText(FStream, S + #10);
end;

function TTextTestResult.GetDescription(Test: TTestBase): string;
var
  Line: string;
begin
  Result := Test.Str;
  Line := Test.ShortDescription;
  if FDescriptions and (Line <> '') then
    Result := Result + #10 + Line;
end;

procedure TTextTestResult.StartTest(Test: TTestBase);
begin
  inherited StartTest(Test);
  if FShowAll then
  begin
    { the result comes behind this }
    Write(GetDescription(Test) + ' ... ');
    FNewLine := False;
  end;
end;

procedure TTextTestResult.WriteStatus(Test: TTestBase;
  const Status: string);
begin
  { the name must be written again on a new line }
  if (Test is TSubTest) or FNewLine then
  begin
    if not FNewLine then
      WriteLine;
    if Test is TSubTest then
      { subtests are indented }
      Write('  ');
    Write(GetDescription(Test) + ' ... ');
  end;
  WriteLine(Status);
  FNewLine := True;
end;

procedure TTextTestResult.AddSubTest(Test: TTestCase; SubTest: TSubTest;
  Failed: Boolean; const Err: TRaised);
const
  cLong: array[Boolean] of string = ('ERROR', 'FAIL');
begin
  if Failed then
  begin
    { a subtest that went well shows nothing }
    if FShowAll then
      WriteStatus(SubTest, cLong[Err.IsFailure])
    else if FDots then
      Write(cLong[Err.IsFailure][1]);
  end;
  inherited AddSubTest(Test, SubTest, Failed, Err);
end;

procedure TTextTestResult.AddSuccess(Test: TTestBase);
begin
  inherited AddSuccess(Test);
  if FShowAll then
    WriteStatus(Test, 'ok')
  else if FDots then
    Write('.');
end;

procedure TTextTestResult.AddError(Test: TTestBase; const Err: TRaised);
begin
  inherited AddError(Test, Err);
  if FShowAll then
    WriteStatus(Test, 'ERROR')
  else if FDots then
    Write('E');
end;

procedure TTextTestResult.AddFailure(Test: TTestBase; const Err: TRaised);
begin
  inherited AddFailure(Test, Err);
  if FShowAll then
    WriteStatus(Test, 'FAIL')
  else if FDots then
    Write('F');
end;

procedure TTextTestResult.AddSkip(Test: TTestBase; const Reason: string);
begin
  inherited AddSkip(Test, Reason);
  if FShowAll then
    WriteStatus(Test, 'skipped ' + PPrint.PpReprStr(Reason))
  else if FDots then
    Write('s');
end;

procedure TTextTestResult.AddExpectedFailure(Test: TTestBase;
  const Err: TRaised);
begin
  inherited AddExpectedFailure(Test, Err);
  if FShowAll then
    WriteLine('expected failure')
  else if FDots then
    Write('x');
end;

procedure TTextTestResult.AddUnexpectedSuccess(Test: TTestBase);
begin
  inherited AddUnexpectedSuccess(Test);
  if FShowAll then
    WriteLine('unexpected success')
  else if FDots then
    Write('u');
end;

procedure TTextTestResult.PrintErrors;
var
  I: Integer;
begin
  { the line with the letters has no end yet }
  if FDots or FShowAll then
    WriteLine;
  { errors first, then failures }
  PrintErrorList('ERROR', Errors);
  PrintErrorList('FAIL', Failures);
  if UnexpectedSuccesses <> nil then
  begin
    WriteLine(StringOfChar('=', 70));
    for I := 0 to High(UnexpectedSuccesses) do
      WriteLine('UNEXPECTED SUCCESS: ' +
        UnexpectedSuccesses[I].Description);
  end;
end;

procedure TTextTestResult.PrintErrorList(const Flavour: string;
  const List: TTestIssues);
var
  I: Integer;
begin
  for I := 0 to High(List) do
  begin
    WriteLine(StringOfChar('=', 70));
    WriteLine(Flavour + ': ' + List[I].Description);
    WriteLine(StringOfChar('-', 70));
    WriteLine(List[I].Text);
  end;
end;

{ ---- TTextTestRunner ---- }

constructor TTextTestRunner.Create(AStream: TStream; AVerbosity: Integer);
begin
  FStream := AStream;
  { the usual output is the error output }
  if AStream = nil then
  begin
    FOwned := THandleStream.Create(StdErrorHandle);
    FStream := FOwned;
  end;
  Verbosity := AVerbosity;
  Descriptions := True;
  Durations := cNoDurations;
end;

destructor TTextTestRunner.Destroy;
begin
  FOwned.Free;
  inherited Destroy;
end;

function SecondsText(V: Double): string;
begin
  Result := FloatToStrF(V, ffFixed, 15, 3, PyTypes.InvariantFloatSettings) +
    's';
end;

procedure TTextTestRunner.PrintDurations(AResult: TTestResult);
var
  List: array of TTestDuration;
  Item: TTestDuration;
  I, J, N: Integer;
  Hidden: Boolean;
  S: string;
begin
  { not measured }
  if AResult.Durations = nil then
    Exit;
  List := Copy(AResult.Durations);
  { the slowest first }
  for I := 1 to High(List) do
  begin
    Item := List[I];
    J := I - 1;
    while (J >= 0) and (List[J].Elapsed < Item.Elapsed) do
    begin
      List[J + 1] := List[J];
      Dec(J);
    end;
    List[J + 1] := Item;
  end;
  N := Length(List);
  { 0 means all of them }
  if (Durations > 0) and (Durations < N) then
    N := Durations;
  WriteText(FStream, 'Slowest test durations'#10 + StringOfChar('-', 70) +
    #10);
  Hidden := False;
  for I := 0 to N - 1 do
    { very short ones only with -v }
    if (Verbosity < 2) and (List[I].Elapsed < 0.001) then
      Hidden := True
    else
    begin
      S := SecondsText(List[I].Elapsed);
      while Length(S) < 10 do
        S := S + ' ';
      WriteText(FStream, S + ' ' + List[I].Test + #10);
    end;
  if Hidden then
    WriteText(FStream, #10'(durations < 0.001s were hidden; use -v to ' +
      'show these durations)'#10)
  else
    WriteText(FStream, #10);
end;

function TTextTestRunner.Run(Test: TTestBase): TTestResult;
var
  StartTime, TimeTaken: Double;
  Infos: string;

  procedure Info(const Name: string; Count: Integer);
  begin
    { only numbers above zero are shown }
    if Count = 0 then
      Exit;
    if Infos <> '' then
      Infos := Infos + ', ';
    Infos := Infos + Name + '=' + IntToStr(Count);
  end;

const
  { indexed by whether the number is 1 }
  cPlural: array[Boolean] of string = ('s', '');
begin
  Result := TTextTestResult.Create(FStream, Descriptions, Verbosity);
  RegisterResult(Result);
  Result.FailFast := FailFast;
  Result.Buffer := Buffer;
  StartTime := TimeX.PerfCounter;
  Result.StartTestRun;
  try
    Test.Run(Result);
  finally
    Result.StopTestRun;
  end;
  TimeTaken := TimeX.PerfCounter - StartTime;
  { errors and failures with their texts }
  Result.PrintErrors;
  if Durations <> cNoDurations then
    PrintDurations(Result);
  { the closing lines }
  WriteText(FStream, StringOfChar('-', 70) + #10'Ran ' +
    IntToStr(Result.TestsRun) + ' test' + cPlural[Result.TestsRun = 1] +
    ' in ' + SecondsText(TimeTaken) + #10#10);
  Infos := '';
  if not Result.WasSuccessful then
  begin
    WriteText(FStream, 'FAILED');
    Info('failures', Length(Result.Failures));
    Info('errors', Length(Result.Errors));
  end
  else if (Result.TestsRun = 0) and (Result.Skipped = nil) then
    WriteText(FStream, 'NO TESTS RAN')
  else
    WriteText(FStream, 'OK');
  Info('skipped', Length(Result.Skipped));
  Info('expected failures', Length(Result.ExpectedFailures));
  Info('unexpected successes', Length(Result.UnexpectedSuccesses));
  if Infos <> '' then
    WriteText(FStream, ' (' + Infos + ')');
  WriteText(FStream, #10);
end;

{ ---- Loading ---- }

{ The published methods of a class and its ancestors; the layout is that
  of the RTL's tmethodnametable. }
{ the compiler keeps the published methods of a class in this form }
type
  TMethodNameRec = packed record
    Name: PShortString;
    Addr: CodePointer;
  end;
  TMethodNameTable = packed record
    Count: DWord;
    Entries: packed array[0..0] of TMethodNameRec;
  end;
  PMethodNameTable = ^TMethodNameTable;

function TestCaseNames(AClass: TTestCaseClass): TStringArray;
begin
  Result := TestCaseNames(AClass, []);
end;

function PublishedMethodNames(AClass: TClass): TStringArray;
var
  Table: PMethodNameTable;
  I, J: Integer;
  Name: string;
  Known: Boolean;
begin
  Result := nil;
  { this class and then its ancestors }
  while AClass <> nil do
  begin
    Table := PMethodNameTable(PVmt(AClass)^.vMethodTable);
    if Table <> nil then
      for I := 0 to Integer(Table^.Count) - 1 do
      begin
        { the array is longer than its type says }
        {$PUSH}{$R-}
        Name := Table^.Entries[I].Name^;
        {$POP}
        Known := False;
        for J := 0 to High(Result) do
          { an overridden method counts once }
          Known := Known or SameText(Result[J], Name);
        if not Known then
          Push(Result, Name);
      end;
    AClass := AClass.ClassParent;
  end;
end;

function TestCaseNames(AClass: TTestCaseClass;
  const Patterns: array of string): TStringArray;
var
  I, J: Integer;
  Name, Swap, Pattern: string;
  Published: TStringArray;
  Wanted: Boolean;
begin
  Result := nil;
  Published := PublishedMethodNames(AClass);
  for Name in Published do
  begin
    { the case does not matter in Pascal }
    if not SameText(Copy(Name, 1, 4), 'test') then
      Continue;
    { without a pattern, all tests are wanted }
    Wanted := Length(Patterns) = 0;
    for Pattern in Patterns do
      { a pattern without a star may stand anywhere in the name }
      if Pos('*', Pattern) > 0 then
        Wanted := Wanted or FnMatch.FnMatchCase(StrClass(AClass) + '.' +
          Name, Pattern)
      else
        Wanted := Wanted or FnMatch.FnMatchCase(StrClass(AClass) + '.' +
          Name, '*' + Pattern + '*');
    if Wanted then
      Push(Result, Name);
  end;
  { in the order of their names, as in Python }
  for I := 1 to High(Result) do
  begin
    Swap := Result[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(Result[J], Swap) > 0) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := Swap;
  end;
end;

function LoadTests(AClass: TTestCaseClass): TTestSuite;
begin
  Result := LoadTests([AClass], []);
end;

function LoadTests(const Classes: array of TTestCaseClass): TTestSuite;
begin
  Result := LoadTests(Classes, []);
end;

function LoadTests(const Classes: array of TTestCaseClass;
  const Patterns: array of string): TTestSuite;
var
  Cls: TTestCaseClass;
  Name: string;
  Names: TStringArray;
begin
  Result := TTestSuite.Create;
  try
    for Cls in Classes do
    begin
      Names := TestCaseNames(Cls, Patterns);
      for Name in Names do
        Result.AddTest(Cls.Create(Name));
    end;
  { an unknown name, or an error in Configure }
  except
    Result.Free;
    raise;
  end;
end;

procedure UnitTestMain(const Classes: array of TTestCaseClass);

  procedure Usage(const Problem: string);
  begin
    WriteLn(StdErr, 'usage: ', ExtractFileName(ParamStr(0)),
      ' [-h] [-v] [-q] [-f] [-c] [-b] [-k PATTERN] [--durations N] ',
      '[pattern ...]');
    if Problem <> '' then
      WriteLn(StdErr, ExtractFileName(ParamStr(0)), ': error: ', Problem);
    if Problem <> '' then
      Halt(2);
    Halt(0);
  end;

var
  Runner: TTextTestRunner;
  Suite: TTestSuite;
  Outcome: TTestResult;
  Patterns: TStringArray;
  I, Code: Integer;
  Arg: string;

  function NextArg: string;
  begin
    { the option is the last argument }
    if I = ParamCount then
      Usage('argument ' + Arg + ': expected one argument');
    Inc(I);
    Result := ParamStr(I);
  end;

begin
  Patterns := nil;
  Runner := TTextTestRunner.Create;
  I := 1;
  while I <= ParamCount do
  begin
    Arg := ParamStr(I);
    if (Arg = '-h') or (Arg = '--help') then
      Usage('')
    else if (Arg = '-v') or (Arg = '--verbose') then
      Runner.Verbosity := 2
    else if (Arg = '-q') or (Arg = '--quiet') then
      Runner.Verbosity := 0
    else if (Arg = '-f') or (Arg = '--failfast') then
      Runner.FailFast := True
    else if (Arg = '-c') or (Arg = '--catch') then
      InstallHandler
    else if (Arg = '-b') or (Arg = '--buffer') then
      Runner.Buffer := True
    else if Arg = '-k' then
      Push(Patterns, NextArg)
    else if Arg = '--durations' then
    begin
      if not TryStrToInt(NextArg, Runner.Durations) then
        Usage('argument --durations: invalid int value: ''' + ParamStr(I) +
          '''');
    end
    else if Copy(Arg, 1, 1) = '-' then
      Usage('unrecognized arguments: ' + Arg)
    else
      { a plain argument is a pattern too, as there are no modules here }
      Push(Patterns, Arg);
    Inc(I);
  end;
  Suite := LoadTests(Classes, Patterns);
  Outcome := Runner.Run(Suite);
  { 5 is what Python gives when no test ran }
  if (Outcome.TestsRun = 0) and (Outcome.Skipped = nil) and
    Outcome.WasSuccessful then
    Code := 5
  else if Outcome.WasSuccessful then
    Code := 0
  else
    Code := 1;
  Outcome.Free;
  Suite.Free;
  Runner.Free;
  Halt(Code);
end;

finalization
  { the classes and units that never came to their end }
  InterruptHandler.Free;

end.
