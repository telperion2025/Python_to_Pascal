unit UnitTest;

{ UnitTest - Free Pascal translation of CPython 3.12's unittest
  (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt).

  Translated from Lib/unittest: case.py (TestCase with its assertions,
  subtests, cleanups, skips and expected failures, FunctionTestCase,
  _Outcome, _AssertRaisesContext, _AssertWarnsContext), _log.py
  (assertLogs, assertNoLogs), suite.py (TestSuite with class and module
  fixtures), result.py (TestResult), runner.py (TextTestResult,
  TextTestRunner) and, of loader.py and main.py, what a program needs:
  the tests of a class in alphabetical order, -k patterns and a main
  routine with the options -v, -q, -f, -k and --durations.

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
  - Not ported: discovery by file name, buffering of the output (-b),
    IsolatedAsyncioTestCase, signal handling (-c), enterContext and
    addTypeEqualityFunc. }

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

  TTestCleanup = record
    Method: TTestMethod;
    Proc: TProcedure;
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
    function DoCleanups: Boolean;
    procedure Run(AResult: TTestResult); override;
    { Runs the test and lets its exceptions out }
    procedure Debug;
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

  TTestResult = class
  private
    FPreviousClass: TTestCaseClass;
    FTestRunEntered: Boolean;
    FModuleSetUpFailed: Boolean;
    procedure Add(var List: TTestIssues; Test: TTestBase;
      const Text: string);
  protected
    function GetDescription(Test: TTestBase): string; virtual;
  public
    FailFast: Boolean;
    ShouldStop: Boolean;
    TestsRun: Integer;
    Failures, Errors, Skipped, ExpectedFailures,
      UnexpectedSuccesses: TTestIssues;
    Durations: array of TTestDuration;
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
  BigNum, ReprLib, PPrint, DiffLib, Re, FnMatch, TimeX;

type
  { The test should stop: failfast in a subtest }
  EShouldStop = class(Exception);

  TClassState = record
    Cls: TTestCaseClass;
    SetUpFailed: Boolean;
    Cleanups: array of TProcedure;
  end;
  TModuleFixture = record
    Name: string;
    SetUp, TearDown: TProcedure;
  end;

var
  ClassStates: array of TClassState;
  ModuleFixtures: array of TModuleFixture;
  ModuleCleanups: array of TProcedure;

const
  cMaxLength = 80;
  cPlaceholderLen = 12;
  cMinBeginLen = 5;
  cMinEndLen = 5;
  cMinCommonLen = 5;
  cMinDiffLen = cMaxLength - (cMinBeginLen + cPlaceholderLen +
    cMinCommonLen + cPlaceholderLen + cMinEndLen);
  cDiffThreshold = 65536;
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
  Result.ClassRef := E.ClassType;
  Result.Name := E.ClassName;
  Result.Text := '';
  Result.IsSkip := E is ESkipTest;
  Result.IsFailure := (E is EPyAssertionError) or (E is EAssertionFailed);
  if E is Exception then
    Result.Text := Exception(E).Message;
  if E is EPyError then
    Result.Name := EPyError(E).PyName
  else if E is EAssertionFailed then
    Result.Name := 'AssertionError';
end;

function RaisedText(const R: TRaised): string;
begin
  Result := R.Name;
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
  SetLength(Result, Length(S));
  I := 1;
  N := 0;
  while I <= Length(S) do
  begin
    Len := 1;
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
  if Skip <= cPlaceholderLen then
    Exit(S);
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
  if MaxLen <= cMaxLength then
    Exit;
  PrefixLen := 0;
  while (PrefixLen < Length(C1)) and (PrefixLen < Length(C2)) and
    (C1[PrefixLen] = C2[PrefixLen]) do
    Inc(PrefixLen);
  Prefix := JoinChars(C1, 0, PrefixLen);
  CommonLen := cMaxLength - (MaxLen - PrefixLen + cMinBeginLen +
    cPlaceholderLen);
  if CommonLen > cMinCommonLen then
  begin
    Prefix := Shorten(Prefix, cMinBeginLen, CommonLen);
    S1 := Prefix + JoinChars(C1, PrefixLen, Length(C1) - PrefixLen);
    S2 := Prefix + JoinChars(C2, PrefixLen, Length(C2) - PrefixLen);
  end
  else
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
    if S[I] in [#10, #11, #12, #13] then
    begin
      Stop := I;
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
  Bits := 0;
  Move(Diff, Bits, SizeOf(Bits));
  Exponent := Integer((Bits shr 52) and $7FF);
  if Exponent = $7FF then
    Exit(False);
  Mant := Int64(Bits and $FFFFFFFFFFFFF);
  if Mant or Exponent = 0 then
    Exit(True);
  if Exponent = 0 then
    Exponent := 1
  else
    Mant := Mant or $10000000000000;
  Exponent := Exponent - 1075;
  { Mant * 2^Exponent * 10^Places * 2 <= 1 }
  Left := BigNum.BigMul(BigNum.BigFromInt64(Mant), BigNum.BigFromInt64(2));
  Right := BigNum.BigFromInt64(1);
  if Places >= 0 then
    Left := BigNum.BigMul(Left, BigNum.BigPow(BigNum.BigFromInt64(10),
      Places))
  else
    Right := BigNum.BigPow(BigNum.BigFromInt64(10), -Places);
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

procedure AddModuleCleanup(Proc: TProcedure);
begin
  SetLength(ModuleCleanups, Length(ModuleCleanups) + 1);
  ModuleCleanups[High(ModuleCleanups)] := Proc;
end;

{ Runs all of them; the first exception is what remains. }
function DoModuleCleanups(out Err: TRaised): Boolean;
var
  Proc: TProcedure;
begin
  Result := True;
  Err := Default(TRaised);
  while ModuleCleanups <> nil do
  begin
    Proc := ModuleCleanups[High(ModuleCleanups)];
    SetLength(ModuleCleanups, High(ModuleCleanups));
    try
      Proc();
    except
      on E: TObject do
      begin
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
  MaxDiff := cDefaultMaxDiff;
  FMarks := TTestMarks.Create;
  Configure(FMarks);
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
  if Marks = nil then
    raise EPyValueError.Create('no marks');
end;

procedure TTestCase.RunTest;
var
  M: TMethod;
  Method: TTestMethod;
begin
  M.Code := MethodAddress(FMethodName);
  M.Data := Self;
  Method := TTestMethod(M);
  Method();
end;

procedure TTestCase.AddCleanup(Method: TTestMethod);
begin
  SetLength(FCleanups, Length(FCleanups) + 1);
  FCleanups[High(FCleanups)].Method := Method;
  FCleanups[High(FCleanups)].Proc := nil;
end;

procedure TTestCase.AddCleanup(Proc: TProcedure);
begin
  SetLength(FCleanups, Length(FCleanups) + 1);
  FCleanups[High(FCleanups)].Method := nil;
  FCleanups[High(FCleanups)].Proc := Proc;
end;

class procedure TTestCase.AddClassCleanup(Proc: TProcedure);
var
  I: Integer;
begin
  I := IndexOfClass(TTestCaseClass(ClassType));
  SetLength(ClassStates[I].Cleanups, Length(ClassStates[I].Cleanups) + 1);
  ClassStates[I].Cleanups[High(ClassStates[I].Cleanups)] := Proc;
end;

procedure TTestCase.CallMethod(Method: TTestMethod; Nested: TTestNested;
  Proc: TProcedure);
begin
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
  OldSuccess := FOutcome.FSuccess;
  FOutcome.FSuccess := True;
  try
    CallMethod(Method, Nested, Proc);
    if IsSubTest and FOutcome.FSuccess then
      FOutcome.FResult.AddSubTest(Self, TSubTest(Test), False,
        Default(TRaised));
  except
    on EShouldStop do ;
    on E: TObject do
    begin
      Err := RaisedOf(E);
      if Err.IsSkip then
      begin
        FOutcome.FSuccess := False;
        FOutcome.FResult.AddSkip(Test, Err.Text);
      end
      else if FOutcome.FExpectingFailure then
      begin
        FOutcome.FHasExpectedFailure := True;
        FOutcome.FExpectedFailure := Err;
      end
      else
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
    if FMarks.IsSkipped(FMethodName, Reason) then
    begin
      AResult.AddSkip(Self, Reason);
      Exit;
    end;
    Expecting := FMarks.IsExpectedFailure(FMethodName);
    FOutcome := TTestOutcome.Create(AResult);
    try
      StartTime := TimeX.PerfCounter;
      ExecutePart(Self, @SetUp, nil, nil, False);
      if FOutcome.FSuccess then
      begin
        FOutcome.FExpectingFailure := Expecting;
        ExecutePart(Self, @RunTest, nil, nil, False);
        FOutcome.FExpectingFailure := False;
        ExecutePart(Self, @TearDown, nil, nil, False);
      end;
      DoCleanups;
      AResult.AddDuration(Self, TimeX.PerfCounter - StartTime);
      if FOutcome.FSuccess then
      begin
        if not Expecting then
          AResult.AddSuccess(Self)
        else if FOutcome.FHasExpectedFailure then
          AResult.AddExpectedFailure(Self, FOutcome.FExpectedFailure)
        else
          AResult.AddUnexpectedSuccess(Self);
      end;
    finally
      FreeAndNil(FOutcome);
    end;
  finally
    AResult.StopTest(Self);
  end;
end;

function TTestCase.DoCleanups: Boolean;
var
  C: TTestCleanup;
begin
  while FCleanups <> nil do
  begin
    C := FCleanups[High(FCleanups)];
    SetLength(FCleanups, High(FCleanups));
    if FOutcome <> nil then
      ExecutePart(Self, C.Method, nil, C.Proc, False)
    else
      CallMethod(C.Method, nil, C.Proc);
  end;
  Result := (FOutcome = nil) or FOutcome.FSuccess;
end;

procedure TTestCase.Debug;
var
  Reason: string;
begin
  if FMarks.IsSkipped(FMethodName, Reason) then
    raise ESkipTest.Create(Reason);
  SetUp;
  RunTest;
  TearDown;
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
  if Odd(Length(Params)) then
    raise EPyValueError.Create('SubTest takes names and values in pairs');
  if FOutcome = nil then
  begin
    CallMethod(Method, Nested, nil);
    Exit;
  end;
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
    if Parent <> nil then
      for I := 0 to High(TSubTest(Parent).FNames) do
      begin
        Known := False;
        for J := 0 to High(Part.FNames) do
          Known := Known or (Part.FNames[J] = TSubTest(Parent).FNames[I]);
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
      if not FOutcome.FSuccess then
      begin
        if FOutcome.FResult.FailFast then
          raise EShouldStop.Create('failfast');
      end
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
  if (MaxDiff = cNoMaxDiff) or (N <= MaxDiff) then
    Result := Message + Diff
  else
    Result := Message + #10'Diff is ' + IntToStr(N) + ' characters long. ' +
      'Set self.maxDiff to None to see it.';
end;

procedure TTestCase.Fail(const Msg: string);
begin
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
begin
  if First.Kind = Second.Kind then
    case First.Kind of
      pkDict: AssertDictEqual(First, Second, Msg);
      pkList: AssertListEqual(First, Second, Msg);
      pkTuple: AssertTupleEqual(First, Second, Msg);
      pkSet, pkFrozenSet: AssertSetEqual(First, Second, Msg);
      pkStr: AssertMultiLineEqual(First.StringValue, Second.StringValue,
        Msg);
    end;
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
    if PyArgs.PyIsEqual(Seq1, Seq2) then
      Exit;
    CommonShortenRepr(Seq1, Seq2, S1, S2);
    Differing := Capital + 's differ: ' + S1 + ' != ' + S2 + #10;
    I := 0;
    while (I < Len1) and (I < Len2) and
      PyArgs.PyIsEqual(Seq1.Items[I], Seq2.Items[I]) do
      Inc(I);
    if (I < Len1) and (I < Len2) then
    begin
      CommonShortenRepr(Seq1.Items[I], Seq2.Items[I], S1, S2);
      Differing := Differing + #10'First differing element ' + IntToStr(I) +
        ':'#10 + S1 + #10 + S2 + #10;
    end
    else if Len1 = Len2 then
      Exit;   { the same items in sequences of another type }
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
  if (CharCount(First) > cDiffThreshold) or
    (CharCount(Second) > cDiffThreshold) then
    Fail(FormatMessage(Msg, S1 + ' != ' + S2));
  F := First;
  S := Second;
  if (F <> '') and (S <> '') then
  begin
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
  Diff := #10;
  for Line in DiffLib.NDiff(SplitLines(F, True), SplitLines(S, True)) do
    Diff := Diff + Line;
  Fail(FormatMessage(Msg, TruncateMessage(S1 + ' != ' + S2, Diff)));
end;

procedure TTestCase.AssertCountEqual(const First, Second: TPickleValue;
  const Msg: string);
var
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
  try
    CallMethod(Method, Nested, nil);
  except
    on E: Exception do
    begin
      if not E.InheritsFrom(Expected) then
        raise;
      FRaised := RaisedOf(E);
      Raised := True;
    end;
  end;
  if not Raised then
    Fail(FormatMessage(Msg, NameOfClass(Expected) + ' not raised'));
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
  Catcher := TCatchWarnings.Create(Registry, True);
  try
    Catcher.Enter;
    Entered := True;
    Start := Registry.RecordCount;
    try
      Registry.FilterWarnings(waAlways, Expected);
      CallMethod(Method, Nested, nil);
      for I := Start to Registry.RecordCount - 1 do
      begin
        Rec := Registry.GetRecord(I);
        if not Rec.Category.InheritsFrom(Expected) then
          Continue;
        First2 := Rec.Message;
        if not HasFirst then
          First := First2;
        HasFirst := True;
        if HasPattern and not Searched(Pattern, First2, Matched) then
          Continue;
        FWarning := Rec;
        Exit;
      end;
    finally
      if Entered then
        Catcher.Exit(Default(TContextExcInfo));
    end;
  finally
    Catcher.Free;
  end;
  if HasFirst then
    Fail(FormatMessage(Msg, '"' + Pattern + '" does not match "' + First +
      '"'));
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
    OldHandlers := Logger.Handlers;
    OldLevel := Logger.Level;
    OldPropagate := Logger.Propagate;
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
    FLogRecords := Handler.Records;
    FLogOutput := Handler.Output;
  finally
    Handler.Formatter.Free;
    Handler.Formatter := nil;
    Handler.Free;
  end;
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
  Proc: TProcedure;
begin
  I := IndexOfClass(Cls);
  while ClassStates[I].Cleanups <> nil do
  begin
    Proc := ClassStates[I].Cleanups[High(ClassStates[I].Cleanups)];
    SetLength(ClassStates[I].Cleanups, High(ClassStates[I].Cleanups));
    try
      Proc();
    except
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
  if (Cls = AResult.FPreviousClass) or AResult.FModuleSetUpFailed or
    Test.FMarks.ClassSkipped then
    Exit;
  I := IndexOfClass(Cls);
  ClassStates[I].SetUpFailed := False;
  try
    Cls.SetUpClass;
  except
    on E: TObject do
    begin
      ClassStates[I].SetUpFailed := True;
      AddFixtureError(AResult, RaisedOf(E), 'setUpClass', StrClass(Cls));
    end;
  end;
  if ClassStates[I].SetUpFailed then
    DoClassCleanups(AResult, Cls, 'setUpClass');
end;

procedure TTestSuite.TearDownPreviousClass(Test: TTestCase;
  AResult: TTestResult);
var
  Previous: TTestCaseClass;
  Marks: TTestMarks;
begin
  Previous := AResult.FPreviousClass;
  if (Previous = nil) or
    ((Test <> nil) and (Test.ClassType = TClass(Previous))) then
    Exit;
  if SetUpFailed(Previous) or
    AResult.FModuleSetUpFailed then
    Exit;
  Marks := TTestMarks.Create;
  try
    Previous.Configure(Marks);
    if Marks.ClassSkipped then
      Exit;
  finally
    Marks.Free;
  end;
  try
    Previous.TearDownClass;
  except
    on E: TObject do
      AddFixtureError(AResult, RaisedOf(E), 'tearDownClass',
        StrClass(Previous));
  end;
  DoClassCleanups(AResult, Previous, 'tearDownClass');
end;

procedure TTestSuite.ModuleFixture(Test: TTestCase; AResult: TTestResult);
var
  Module: string;
  I: Integer;
  Err: TRaised;
begin
  Module := Test.UnitName;
  if (AResult.FPreviousClass <> nil) and
    (AResult.FPreviousClass.UnitName = Module) then
    Exit;
  ModuleTearDown(AResult);
  AResult.FModuleSetUpFailed := False;
  for I := 0 to High(ModuleFixtures) do
    if SameText(ModuleFixtures[I].Name, Module) and
      Assigned(ModuleFixtures[I].SetUp) then
    begin
      try
        ModuleFixtures[I].SetUp();
      except
        on E: TObject do
        begin
          AResult.FModuleSetUpFailed := True;
          AddFixtureError(AResult, RaisedOf(E), 'setUpModule', Module);
        end;
      end;
      if AResult.FModuleSetUpFailed and not DoModuleCleanups(Err) then
        AddFixtureError(AResult, Err, 'setUpModule', Module);
    end;
end;

procedure TTestSuite.ModuleTearDown(AResult: TTestResult);
var
  Module: string;
  I: Integer;
  Err: TRaised;
begin
  if (AResult.FPreviousClass = nil) or AResult.FModuleSetUpFailed then
    Exit;
  Module := AResult.FPreviousClass.UnitName;
  for I := 0 to High(ModuleFixtures) do
    if SameText(ModuleFixtures[I].Name, Module) and
      Assigned(ModuleFixtures[I].TearDown) then
      try
        ModuleFixtures[I].TearDown();
      except
        on E: TObject do
          AddFixtureError(AResult, RaisedOf(E), 'tearDownModule', Module);
      end;
  if not DoModuleCleanups(Err) then
    AddFixtureError(AResult, Err, 'tearDownModule', Module);
end;

procedure TTestSuite.Run(AResult: TTestResult);
var
  TopLevel: Boolean;
  I: Integer;
  Test: TTestBase;
begin
  TopLevel := not AResult.FTestRunEntered;
  AResult.FTestRunEntered := True;
  for I := 0 to FTests.Count - 1 do
  begin
    if AResult.ShouldStop then
      Break;
    Test := Tests[I];
    if Test is TTestCase then
    begin
      TearDownPreviousClass(TTestCase(Test), AResult);
      ModuleFixture(TTestCase(Test), AResult);
      SetUpClassOf(TTestCase(Test), AResult);
      AResult.FPreviousClass := TTestCaseClass(Test.ClassType);
      if AResult.FModuleSetUpFailed or
        SetUpFailed(AResult.FPreviousClass) then
        Continue;
    end;
    Test.Run(AResult);
  end;
  if TopLevel then
  begin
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

procedure TTestResult.StartTest(Test: TTestBase);
begin
  if Test <> nil then
    Inc(TestsRun);
end;

procedure TTestResult.StopTest(Test: TTestBase);
begin
  if Test = nil then
    Exit;
end;

procedure TTestResult.StartTestRun;
begin
end;

procedure TTestResult.StopTestRun;
begin
end;

procedure TTestResult.AddError(Test: TTestBase; const Err: TRaised);
begin
  if FailFast then
    Stop;
  Add(Errors, Test, RaisedText(Err));
end;

procedure TTestResult.AddFailure(Test: TTestBase; const Err: TRaised);
begin
  if FailFast then
    Stop;
  Add(Failures, Test, RaisedText(Err));
end;

procedure TTestResult.AddSubTest(Test: TTestCase; SubTest: TSubTest;
  Failed: Boolean; const Err: TRaised);
begin
  if not Failed or (Test = nil) then
    Exit;
  if FailFast then
    Stop;
  if Err.IsFailure then
    Add(Failures, SubTest, RaisedText(Err))
  else
    Add(Errors, SubTest, RaisedText(Err));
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
  Add(ExpectedFailures, Test, RaisedText(Err));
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

{ ---- TTextTestResult ---- }

constructor TTextTestResult.Create(AStream: TStream; ADescriptions: Boolean;
  Verbosity: Integer);
begin
  FStream := AStream;
  FShowAll := Verbosity > 1;
  FDots := Verbosity = 1;
  FDescriptions := ADescriptions;
  FNewLine := True;
end;

procedure WriteText(Stream: TStream; const S: string);
begin
  if S <> '' then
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
    Write(GetDescription(Test) + ' ... ');
    FNewLine := False;
  end;
end;

procedure TTextTestResult.WriteStatus(Test: TTestBase;
  const Status: string);
begin
  if (Test is TSubTest) or FNewLine then
  begin
    if not FNewLine then
      WriteLine;
    if Test is TSubTest then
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
  if FDots or FShowAll then
    WriteLine;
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
  if AResult.Durations = nil then
    Exit;
  List := Copy(AResult.Durations);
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
  if (Durations > 0) and (Durations < N) then
    N := Durations;
  WriteText(FStream, 'Slowest test durations'#10 + StringOfChar('-', 70) +
    #10);
  Hidden := False;
  for I := 0 to N - 1 do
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
    if Count = 0 then
      Exit;
    if Infos <> '' then
      Infos := Infos + ', ';
    Infos := Infos + Name + '=' + IntToStr(Count);
  end;

const
  cPlural: array[Boolean] of string = ('s', '');
begin
  Result := TTextTestResult.Create(FStream, Descriptions, Verbosity);
  Result.FailFast := FailFast;
  StartTime := TimeX.PerfCounter;
  Result.StartTestRun;
  try
    Test.Run(Result);
  finally
    Result.StopTestRun;
  end;
  TimeTaken := TimeX.PerfCounter - StartTime;
  Result.PrintErrors;
  if Durations <> cNoDurations then
    PrintDurations(Result);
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
  while AClass <> nil do
  begin
    Table := PMethodNameTable(PVmt(AClass)^.vMethodTable);
    if Table <> nil then
      for I := 0 to Integer(Table^.Count) - 1 do
      begin
        {$PUSH}{$R-}
        Name := Table^.Entries[I].Name^;
        {$POP}
        Known := False;
        for J := 0 to High(Result) do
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
    if not SameText(Copy(Name, 1, 4), 'test') then
      Continue;
    Wanted := Length(Patterns) = 0;
    for Pattern in Patterns do
      if Pos('*', Pattern) > 0 then
        Wanted := Wanted or FnMatch.FnMatchCase(StrClass(AClass) + '.' +
          Name, Pattern)
      else
        Wanted := Wanted or FnMatch.FnMatchCase(StrClass(AClass) + '.' +
          Name, '*' + Pattern + '*');
    if Wanted then
      Push(Result, Name);
  end;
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
  except
    Result.Free;
    raise;
  end;
end;

procedure UnitTestMain(const Classes: array of TTestCaseClass);

  procedure Usage(const Problem: string);
  begin
    WriteLn(StdErr, 'usage: ', ExtractFileName(ParamStr(0)),
      ' [-h] [-v] [-q] [-f] [-k PATTERN] [--durations N] [pattern ...]');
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
      Push(Patterns, Arg);
    Inc(I);
  end;
  Suite := LoadTests(Classes, Patterns);
  Outcome := Runner.Run(Suite);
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

end.
