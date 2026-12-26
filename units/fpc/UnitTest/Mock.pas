unit Mock;

{ Port of unittest.mock of CPython 3.12 (Lib/unittest/mock.py).

  Copyright (C) 2007-2012 Michael Foord & the mock team and the Python
  Software Foundation; see NOTICE.md at the repository root.

  Pascal cannot replace a class by an object that answers to every name,
  so a mock is used in one of two ways. Code that takes a callback or an
  interface gets a small stand-in whose methods pass their calls on:

    function TFakeGateway.Send(const ToAddr: string): Integer;
    begin
      Result := PyArgs.PyAsInt(Gateway['send'].Call([ToAddr]));
    end;

  and the test sets the answers and checks the calls:

    Gateway['send'].ReturnValue := 200;
    ...
    Gateway['send'].AssertCalledOnceWith(['ann@example.org']);

  A variable, among them a procedural variable, is replaced for a while
  with TPatch.

  Differences from Python:
  - Keyword arguments are a second list: name, value, name, value.
  - A mock used as a value is held as its repr. ReturnMock is the mock that
    a call returns when nothing else was set.
  - An attribute that is a plain value is set and read with Attr.
  - create_autospec and patch by an import path need Python's run time,
    and are left out. MockSpecOf gives the published names of a class as a
    spec. AsyncMock is in the unit UnitTestAsync. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Pickle, PyArgs;

type
  { Raised by a call when its list of side effects has run out }
  EMockStopIteration = class(EPyError)
  public
    function PyName: string; override;
  end;

  { call(...) and call.name(...) }
  TMockCall = record
    Name: string;           { '' matches any name }
    Args: TPyValueArray;
    KwNames: TStringArray;
    KwValues: TPyValueArray;
  end;
  TMockCalls = array of TMockCall;

  TMockFunction = function(const ACall: TMockCall): TPickleValue is nested;
  TMockMethod = function(const ACall: TMockCall): TPickleValue of object;

  TMock = class;
  TMockClass = class of TMock;

  TMock = class
  private
    FName, FNewName: string;
    FParent, FNewParent: TMock;
    FSpec: TStringArray;
    FHasSpec, FSpecSet, FSealed: Boolean;
    FChildNames: TStringArray;
    FChildren: array of TMock;
    FAttrNames: TStringArray;
    FAttrValues: TPyValueArray;
    FDeleted: TStringArray;
    FReturnSet: Boolean;
    FReturnValue: TPickleValue;
    FReturnMock: TMock;
    FEffects: TPyValueArray;
    FNextEffect: Integer;
    FHasEffects, FHasError: Boolean;
    FError: TPickleValue;
    FFunction: TMockFunction;
    FMethod: TMockMethod;
    FCallArgsList, FMockCalls, FMethodCalls: TMockCalls;
    FOwned: TFPList;
    function NewChild(const AName, ANewName: string): TMock;
    procedure CheckName(const AttrName: string);
    procedure CheckCanSet(const AttrName: string);
    function FindChild(const AttrName: string): Integer;
    function GetChild(const AttrName: string): TMock;
    function GetAttr(const AttrName: string): TPickleValue;
    procedure SetAttr(const AttrName: string; const Value: TPickleValue);
    function GetReturnValue: TPickleValue;
    procedure SetReturnValue(const Value: TPickleValue);
    function GetReturnMock: TMock;
    procedure SetReturnMock(Value: TMock);
    function GetCallArgs: TMockCall;
    function ShownName: string;
    function FullName: string;
    function CallsRepr(const Prefix: string): string;
    procedure DropEffects;
  protected
    { a call is noted first and then carried out }
    procedure IncrementCall(const ACall: TMockCall);
    function ExecuteCall(const ACall: TMockCall): TPickleValue; virtual;
    { the class of a new attribute, '' for what a call returns }
    function ChildClass(const AName: string): TMockClass; virtual;
    { the name of the class in Repr }
    function KindName: string; virtual;
    { what ResetMock does with this mock alone }
    procedure ForgetCalls; virtual;
    function SpecHas(const AName: string): Boolean;
    function Signature(const ACall: TMockCall): string;
    property MockName: string read FName;
  public
    constructor Create(const AName: string = ''); overload;
    { SpecSet: only the names of the spec can be set, too }
    constructor CreateSpec(const ASpec: array of string;
      const AName: string = ''; SpecSet: Boolean = False);
    destructor Destroy; override;

    function Call(const Args: array of TPickleValue): TPickleValue; overload;
    function Call(const Args, Kwargs: array of TPickleValue): TPickleValue;
      overload;

    { The attribute as a mock, made when it is first asked for }
    property Child[const AttrName: string]: TMock read GetChild; default;
    { The attribute as a plain value }
    property Attr[const AttrName: string]: TPickleValue read GetAttr
      write SetAttr;
    { del mock.name: asking for it now raises EPyAttributeError }
    procedure DeleteAttr(const AttrName: string);
    function HasAttr(const AttrName: string): Boolean;

    property ReturnValue: TPickleValue read GetReturnValue
      write SetReturnValue;
    { Setting it takes the mock over }
    property ReturnMock: TMock read GetReturnMock write SetReturnMock;
    { One result per call; MockRaise in the list raises }
    procedure SetSideEffect(const Results: array of TPickleValue); overload;
    { Every call raises }
    procedure SetSideEffect(ErrorClass: ExceptClass;
      const Msg: string = ''); overload;
    { Every call calls it; it returns MockDefault for the ReturnValue }
    procedure SetSideEffect(Func: TMockFunction); overload;
    procedure SetSideEffect(Func: TMockMethod); overload;
    { side_effect = None }
    procedure ClearSideEffect;

    { Dotted names and values: ['send.return_value', 3, 'port', 25] }
    procedure ConfigureMock(const NamesAndValues: array of TPickleValue);
    { Takes the mock over, and records its calls as calls of this one }
    procedure AttachMock(AMock: TMock; const AttrName: string);
    { No further attribute is made for this mock and its children }
    procedure Seal;
    procedure ResetMock(AReturnValue: Boolean = False;
      ASideEffect: Boolean = False);

    function Called: Boolean;
    function CallCount: Integer;
    { The last call; EPyTypeError when there was none }
    property CallArgs: TMockCall read GetCallArgs;
    property CallArgsList: TMockCalls read FCallArgsList;
    { Calls of the attributes, and of theirs }
    property MethodCalls: TMockCalls read FMethodCalls;
    { All calls: of the mock, its attributes and what it returned }
    property MockCalls: TMockCalls read FMockCalls;

    procedure AssertCalled;
    procedure AssertCalledOnce;
    procedure AssertNotCalled;
    procedure AssertCalledWith(const Args: array of TPickleValue); overload;
    procedure AssertCalledWith(const Args,
      Kwargs: array of TPickleValue); overload;
    procedure AssertCalledOnceWith(const Args: array of TPickleValue);
      overload;
    procedure AssertCalledOnceWith(const Args,
      Kwargs: array of TPickleValue); overload;
    procedure AssertAnyCall(const Args: array of TPickleValue); overload;
    procedure AssertAnyCall(const Args,
      Kwargs: array of TPickleValue); overload;
    procedure AssertHasCalls(const Calls: array of TMockCall;
      AnyOrder: Boolean = False);

    function Repr: string;
  end;

  { patch.object(place, name, value): the variable holds the new value until
    the patch is freed.

      specialize TPatch<TClockFunction>.Create(Clock, @FixedClock) }
  generic TPatch<T> = class
  public type
    PT = ^T;
  private
    FTarget: PT;
    FOriginal: T;
    FActive: Boolean;
  public
    constructor Create(var ATarget: T; const AValue: T);
    destructor Destroy; override;
    { Puts the original back before the patch is freed }
    procedure Stop;
    property Original: T read FOriginal;
  end;

{ sentinel.name: a value that equals only itself }
function Sentinel(const Name: string): TPickleValue;
{ The DEFAULT that a side effect returns to keep the return value }
function MockDefault: TPickleValue;
{ An exception in a list of side effects }
function MockRaise(ErrorClass: ExceptClass;
  const Msg: string = ''): TPickleValue;

{ call(...); with a name, call.name(...) }
function MockCall(const Args: array of TPickleValue): TMockCall; overload;
function MockCall(const Args, Kwargs: array of TPickleValue): TMockCall;
  overload;
function MockCallOf(const Name: string;
  const Args: array of TPickleValue): TMockCall; overload;
function MockCallOf(const Name: string;
  const Args, Kwargs: array of TPickleValue): TMockCall; overload;
{ actual == expected: an empty name matches any, and ANY any value }
function MockCallsEqual(const Actual, Expected: TMockCall): Boolean;
function MockCallListsEqual(const Actual: TMockCalls;
  const Expected: array of TMockCall): Boolean;
{ The value of a keyword argument, or Default }
function MockKwarg(const ACall: TMockCall; const Name: string;
  const Default: TPickleValue): TPickleValue;
function MockCallRepr(const ACall: TMockCall): string;
function MockCallsRepr(const Calls: TMockCalls): string;

{ The published methods and properties of a class and its ancestors, for
  CreateSpec }
function MockSpecOf(AClass: TClass): TStringArray;

{ mock_open: what it returns stands for open. Its ReturnMock is the file,
  whose read, readline and readlines give the data, from the start again
  after each call, and whose write records. }
function MockOpen(const ReadData: string = ''): TMock;

implementation

uses
  TypInfo, StrUtils, PyIO, PPrint, UnitTest;

const
  { values with these module names have a special meaning }
  cRaiseModule = 'unittest.mock.raise';
  cSentinelModule = 'unittest.mock.sentinel';
  cReprModule = 'repr';
  cDefaultName = 'DEFAULT';
  { the name of a call in a chain of names }
  cReturnName = '()';
  cReprWidth = 80;
  { The names that _ATTRIB_DENY_LIST holds, and misspelt assertions }
  cDenied: array[0..7] of string = ('called', 'called_once', 'called_with',
    'called_once_with', 'any_call', 'has_calls', 'not_called', 'has_awaits');
  cTypos: array[0..4] of string = ('assert', 'assret', 'asert', 'aseert',
    'assrt');

type
  TMockRaise = record
    ErrorClass: ExceptClass;
    Msg: string;
  end;

  { The state of mock_open's file }
  TMockOpen = class(TMock)
  private
    { what the file holds }
    FData: string;
    { the place where the next read goes on }
    FStream: TStringIO;
    function OnOpen(const ACall: TMockCall): TPickleValue;
    function OnRead(const ACall: TMockCall): TPickleValue;
    function OnReadLine(const ACall: TMockCall): TPickleValue;
    function OnReadLines(const ACall: TMockCall): TPickleValue;
  public
    constructor CreateOpen(const ReadData: string);
    destructor Destroy; override;
  end;

var
  { What MockRaise values stand for, by index }
  Raises: array of TMockRaise;
  RaisesLock: TRTLCriticalSection;

function EMockStopIteration.PyName: string;
begin
  Result := 'StopIteration';
end;

{ ---- Values and calls ---- }

function Sentinel(const Name: string): TPickleValue;
begin
  Result := Pickle.PickleGlobal(cSentinelModule, Name);
end;

function MockDefault: TPickleValue;
begin
  { this value from a side effect means: use the return value }
  Result := Pickle.PickleGlobal(cSentinelModule, cDefaultName);
end;

function IsDefault(const V: TPickleValue): Boolean;
begin
  Result := (V.Kind = pkGlobal) and (V.GlobalModule = cSentinelModule) and
    (V.GlobalName = cDefaultName);
end;

function MockRaise(ErrorClass: ExceptClass; const Msg: string): TPickleValue;
var
  N: Integer;
begin
  EnterCriticalSection(RaisesLock);
  try
    { the same exception is kept only once }
    for N := 0 to High(Raises) do
      if (Raises[N].ErrorClass = ErrorClass) and (Raises[N].Msg = Msg) then
        Exit(Pickle.PickleGlobal(cRaiseModule, IntToStr(N)));
    N := Length(Raises);
    SetLength(Raises, N + 1);
    Raises[N].ErrorClass := ErrorClass;
    Raises[N].Msg := Msg;
    { the value holds the number of the exception }
    Result := Pickle.PickleGlobal(cRaiseModule, IntToStr(N));
  finally
    LeaveCriticalSection(RaisesLock);
  end;
end;

{ Raises when V stands for an exception }
procedure CheckRaise(const V: TPickleValue);
var
  R: TMockRaise;
begin
  { most values are just values }
  if (V.Kind <> pkGlobal) or (V.GlobalModule <> cRaiseModule) then
    Exit;
  EnterCriticalSection(RaisesLock);
  try
    R := Raises[StrToInt(V.GlobalName)];
  finally
    LeaveCriticalSection(RaisesLock);
  end;
  raise R.ErrorClass.Create(R.Msg);
end;

function MockCallOf(const Name: string;
  const Args, Kwargs: array of TPickleValue): TMockCall;
var
  I, N: Integer;
begin
  if Odd(Length(Kwargs)) then
    raise EPyValueError.Create('keyword arguments are names and values in pairs');
  Result := Default(TMockCall);
  Result.Name := Name;
  SetLength(Result.Args, Length(Args));
  for I := 0 to High(Args) do
    Result.Args[I] := Args[I];
  { names and values take turns }
  N := Length(Kwargs) div 2;
  SetLength(Result.KwNames, N);
  SetLength(Result.KwValues, N);
  for I := 0 to N - 1 do
  begin
    if Kwargs[2 * I].Kind <> pkStr then
      raise EPyTypeError.Create('keywords must be strings');
    Result.KwNames[I] := Kwargs[2 * I].StringValue;
    Result.KwValues[I] := Kwargs[2 * I + 1];
  end;
end;

function MockCallOf(const Name: string;
  const Args: array of TPickleValue): TMockCall;
begin
  Result := MockCallOf(Name, Args, []);
end;

function MockCall(const Args: array of TPickleValue): TMockCall;
begin
  Result := MockCallOf('', Args, []);
end;

function MockCall(const Args, Kwargs: array of TPickleValue): TMockCall;
begin
  Result := MockCallOf('', Args, Kwargs);
end;

{ (args, kwargs) == (args, kwargs) }
function SameArguments(const A, B: TMockCall): Boolean;
var
  I, J: Integer;
  Found: Boolean;
begin
  if (Length(A.Args) <> Length(B.Args)) or
    (Length(A.KwNames) <> Length(B.KwNames)) then
    Exit(False);
  for I := 0 to High(A.Args) do
    if not PyArgs.PyIsEqual(A.Args[I], B.Args[I]) then
      Exit(False);
  for I := 0 to High(A.KwNames) do
  begin
    Found := False;
    for J := 0 to High(B.KwNames) do
      { the order of the keywords does not matter }
      Found := Found or ((A.KwNames[I] = B.KwNames[J]) and
        PyArgs.PyIsEqual(A.KwValues[I], B.KwValues[J]));
    if not Found then
      Exit(False);
  end;
  Result := True;
end;

function MockCallsEqual(const Actual, Expected: TMockCall): Boolean;
begin
  { a call without a name fits any name }
  Result := ((Actual.Name = '') or (Actual.Name = Expected.Name)) and
    SameArguments(Actual, Expected);
end;

function SameSlice(const Actual: TMockCalls; Start: Integer;
  const Expected: array of TMockCall): Boolean;
var
  I: Integer;
begin
  { Expected must stand in one piece from Start on }
  for I := 0 to High(Expected) do
    if not MockCallsEqual(Actual[Start + I], Expected[I]) then
      Exit(False);
  Result := True;
end;

function MockCallListsEqual(const Actual: TMockCalls;
  const Expected: array of TMockCall): Boolean;
begin
  Result := (Length(Actual) = Length(Expected)) and
    SameSlice(Actual, 0, Expected);
end;

function MockKwarg(const ACall: TMockCall; const Name: string;
  const Default: TPickleValue): TPickleValue;
var
  I: Integer;
begin
  for I := 0 to High(ACall.KwNames) do
    if ACall.KwNames[I] = Name then
      Exit(ACall.KwValues[I]);
  Result := Default;
end;

{ _format_call_signature }
function CallSignature(const Name: string; const ACall: TMockCall): string;
var
  I: Integer;
begin
  Result := '';
  { the plain arguments, then those with a name }
  for I := 0 to High(ACall.Args) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PyArgs.PyRepr(ACall.Args[I]);
  end;
  for I := 0 to High(ACall.KwNames) do
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + ACall.KwNames[I] + '=' +
      PyArgs.PyRepr(ACall.KwValues[I]);
  end;
  Result := Name + '(' + Result + ')';
end;

function MockCallRepr(const ACall: TMockCall): string;
var
  Name: string;
begin
  Name := 'call';
  { the call of a result, such as call()() }
  if AnsiStartsStr(cReturnName, ACall.Name) then
    Name := Name + ACall.Name
  { the call of an attribute, such as call.read() }
  else if ACall.Name <> '' then
    Name := Name + '.' + ACall.Name;
  Result := CallSignature(Name, ACall);
end;

{ len of a str: its code points }
function CodePoints(const S: string): Integer;
var
  C: Char;
begin
  Result := 0;
  for C in S do
    { bytes that go on with a character are not counted }
    Inc(Result, Ord(Ord(C) and $C0 <> $80));
end;

{ pprint.pformat of the list }
function CallListRepr(const Calls: array of TMockCall): string;
var
  I: Integer;
  Lines: string;
begin
  { all calls in one line, and the same with a line for each }
  Result := '';
  Lines := '';
  for I := 0 to High(Calls) do
  begin
    if I > 0 then
    begin
      Result := Result + ', ';
      Lines := Lines + ','#10' ';
    end;
    Result := Result + MockCallRepr(Calls[I]);
    Lines := Lines + MockCallRepr(Calls[I]);
  end;
  { as pprint does, with the two brackets }
  if CodePoints(Result) + 2 > cReprWidth then
    Result := Lines;
  Result := '[' + Result + ']';
end;

function MockCallsRepr(const Calls: TMockCalls): string;
begin
  Result := CallListRepr(Calls);
end;

{ ---- TMock ---- }

function IsMagic(const Name: string): Boolean;
begin
  { at least one letter between the underscores }
  Result := (Length(Name) > 4) and AnsiStartsStr('__', Name) and
    AnsiEndsStr('__', Name);
end;

constructor TMock.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
  FOwned := TFPList.Create;
end;

constructor TMock.CreateSpec(const ASpec: array of string;
  const AName: string; SpecSet: Boolean);
var
  I: Integer;
begin
  Create(AName);
  FHasSpec := True;
  FSpecSet := SpecSet;
  SetLength(FSpec, Length(ASpec));
  for I := 0 to High(ASpec) do
    FSpec[I] := ASpec[I];
end;

destructor TMock.Destroy;
var
  I: Integer;
begin
  if FOwned <> nil then
    { the mocks that were made on demand }
    for I := 0 to FOwned.Count - 1 do
      TObject(FOwned[I]).Free;
  FOwned.Free;
  inherited Destroy;
end;

function TMock.ChildClass(const AName: string): TMockClass;
begin
  { the descendants look at the name }
  Result := TMock;
end;

function TMock.KindName: string;
begin
  Result := 'Mock';
end;

procedure TMock.ForgetCalls;
begin
  FCallArgsList := nil;
  FMockCalls := nil;
  FMethodCalls := nil;
end;

function TMock.SpecHas(const AName: string): Boolean;
begin
  Result := AnsiMatchStr(AName, FSpec);
end;

{ _get_child_mock }
function TMock.NewChild(const AName, ANewName: string): TMock;
begin
  { a sealed mock makes no new ones }
  if FSealed then
    raise EPyAttributeError.Create(FullName +
      IfThen(AName <> '', '.' + AName, cReturnName));
  Result := ChildClass(AName).Create(AName);
  { the name in the chain of the parent }
  Result.FNewName := ANewName;
  Result.FNewParent := Self;
  { only an attribute counts as a method of the parent }
  if AName <> '' then
    Result.FParent := Self;
  FOwned.Add(Result);
end;

function TMock.FindChild(const AttrName: string): Integer;
begin
  { -1 if it is not there }
  Result := High(FChildNames);
  while (Result >= 0) and (FChildNames[Result] <> AttrName) do
    Dec(Result);
end;

{ The checks of __getattr__ }
procedure TMock.CheckName(const AttrName: string);
var
  I: Integer;
  InSpec, Wrong: Boolean;
  Quoted: string;
begin
  InSpec := AnsiMatchStr(AttrName, FSpec);
  Quoted := PPrint.PpReprStr(AttrName);
  { a name that the real class does not have }
  if FHasSpec and not InSpec then
    raise EPyAttributeError.Create('Mock object has no attribute ' + Quoted);
  { a typing mistake in an assertion would otherwise pass silently }
  if not InSpec then
  begin
    Wrong := AnsiMatchStr(AttrName, cDenied);
    for I := 0 to High(cTypos) do
      Wrong := Wrong or AnsiStartsStr(cTypos[I], AttrName);
    if Wrong then
      raise EPyAttributeError.Create(Quoted + ' is not a valid assertion. ' +
        'Use a spec for the mock if ' + Quoted + ' is meant to be an ' +
        'attribute.');
  end;
  { the program has deleted it before }
  if AnsiMatchStr(AttrName, FDeleted) then
    raise EPyAttributeError.Create(AttrName);
end;

{ The checks of __setattr__ }
procedure TMock.CheckCanSet(const AttrName: string);
begin
  { only names of the specification may be set }
  if FSpecSet and not AnsiMatchStr(AttrName, FSpec) then
    raise EPyAttributeError.Create('Mock object has no attribute ''' +
      AttrName + '''');
  { no new names after Seal }
  if FSealed and not HasAttr(AttrName) then
    raise EPyAttributeError.Create('Cannot set ' + FullName + '.' + AttrName);
end;

function TMock.GetChild(const AttrName: string): TMock;
var
  N: Integer;
begin
  { it was made before }
  N := FindChild(AttrName);
  if N >= 0 then
    Exit(FChildren[N]);
  { the program has set a value here }
  if AnsiMatchStr(AttrName, FAttrNames) then
    raise EPyAttributeError.Create(PPrint.PpReprStr(AttrName) +
      ' is a value, not a mock');
  { raises if this name is not allowed }
  CheckName(AttrName);
  Result := NewChild(AttrName, AttrName);
  if IsMagic(AttrName) then
    { Magic methods are in mock_calls but not in method_calls }
    Result.FParent := nil;
  { the same mock comes back the next time }
  N := Length(FChildNames);
  SetLength(FChildNames, N + 1);
  SetLength(FChildren, N + 1);
  FChildNames[N] := AttrName;
  FChildren[N] := Result;
end;

function TMock.HasAttr(const AttrName: string): Boolean;
begin
  if (FindChild(AttrName) >= 0) or AnsiMatchStr(AttrName, FAttrNames) then
    Exit(True);
  { any allowed name would be made on demand }
  Result := not FSealed;
  if Result then
    try
      CheckName(AttrName);
    except
      on EPyAttributeError do
        Result := False;
    end;
end;

function TMock.GetAttr(const AttrName: string): TPickleValue;
var
  I: Integer;
begin
  for I := 0 to High(FAttrNames) do
    if FAttrNames[I] = AttrName then
      Exit(FAttrValues[I]);
  { a mock itself is shown by its text }
  Result := Pickle.PickleGlobal(cReprModule, GetChild(AttrName).Repr);
end;

procedure RemoveName(var Names: TStringArray; const Name: string);
var
  I, N: Integer;
begin
  { moves the names that stay to the front }
  N := 0;
  for I := 0 to High(Names) do
    if Names[I] <> Name then
    begin
      Names[N] := Names[I];
      Inc(N);
    end;
  SetLength(Names, N);
end;

procedure TMock.SetAttr(const AttrName: string; const Value: TPickleValue);
var
  I: Integer;
begin
  CheckCanSet(AttrName);
  { a mock or value with this name goes first }
  DeleteAttr(AttrName);
  { which DeleteAttr has just noted as deleted }
  RemoveName(FDeleted, AttrName);
  I := Length(FAttrNames);
  SetLength(FAttrNames, I + 1);
  SetLength(FAttrValues, I + 1);
  FAttrNames[I] := AttrName;
  FAttrValues[I] := Value;
end;

procedure TMock.DeleteAttr(const AttrName: string);
var
  I, N: Integer;
begin
  { a mock with this name }
  N := FindChild(AttrName);
  if N >= 0 then
  begin
    for I := N to High(FChildren) - 1 do
      FChildren[I] := FChildren[I + 1];
    SetLength(FChildren, High(FChildren));
    RemoveName(FChildNames, AttrName);
  end;
  { then a value with this name }
  N := 0;
  for I := 0 to High(FAttrNames) do
    if FAttrNames[I] <> AttrName then
    begin
      FAttrNames[N] := FAttrNames[I];
      FAttrValues[N] := FAttrValues[I];
      Inc(N);
    end;
  SetLength(FAttrNames, N);
  SetLength(FAttrValues, N);
  { noted only once }
  RemoveName(FDeleted, AttrName);
  N := Length(FDeleted);
  SetLength(FDeleted, N + 1);
  FDeleted[N] := AttrName;
end;

function TMock.GetReturnMock: TMock;
begin
  { made at the first use }
  if FReturnMock = nil then
  begin
    FReturnMock := NewChild('', cReturnName);
    FReturnSet := False;
  end;
  Result := FReturnMock;
end;

function TMock.GetReturnValue: TPickleValue;
begin
  if FReturnSet then
    Result := FReturnValue
  else
    Result := Pickle.PickleGlobal(cReprModule, GetReturnMock.Repr);
end;

procedure TMock.SetReturnValue(const Value: TPickleValue);
begin
  FReturnValue := Value;
  { DEFAULT means: back to a mock as the result }
  FReturnSet := not IsDefault(Value);
  { a mock that was there before stays in FOwned }
  FReturnMock := nil;
end;

{ _check_and_set_parent }
function Adoptable(AParent, Value: TMock): Boolean;
begin
  { a mock with a name or a parent stays independent }
  if (Value.FName <> '') or (Value.FNewName <> '') or
    (Value.FParent <> nil) or (Value.FNewParent <> nil) then
    Exit(False);
  { a mock must not become its own ancestor }
  while AParent <> nil do
  begin
    if AParent = Value then
      Exit(False);
    AParent := AParent.FNewParent;
  end;
  Result := True;
end;

procedure TMock.SetReturnMock(Value: TMock);
begin
  { its calls also show up in this mock }
  if Adoptable(Self, Value) then
  begin
    Value.FNewParent := Self;
    Value.FNewName := cReturnName;
  end;
  { this mock frees it, but only once }
  if (Value <> Self) and (FOwned.IndexOf(Value) < 0) then
    FOwned.Add(Value);
  FReturnMock := Value;
  FReturnSet := False;
end;

procedure TMock.DropEffects;
begin
  { only one kind of side effect at a time }
  FHasEffects := False;
  FHasError := False;
  FEffects := nil;
  FNextEffect := 0;
  FFunction := nil;
  FMethod := nil;
end;

procedure TMock.ClearSideEffect;
begin
  DropEffects;
end;

procedure TMock.SetSideEffect(const Results: array of TPickleValue);
var
  I: Integer;
begin
  DropEffects;
  FHasEffects := True;
  SetLength(FEffects, Length(Results));
  for I := 0 to High(Results) do
    FEffects[I] := Results[I];
end;

procedure TMock.SetSideEffect(ErrorClass: ExceptClass; const Msg: string);
begin
  DropEffects;
  FHasError := True;
  FError := MockRaise(ErrorClass, Msg);
end;

procedure TMock.SetSideEffect(Func: TMockFunction);
begin
  DropEffects;
  FFunction := Func;
end;

procedure TMock.SetSideEffect(Func: TMockMethod);
begin
  DropEffects;
  FMethod := Func;
end;

procedure TMock.ConfigureMock(const NamesAndValues: array of TPickleValue);
var
  Depth, MaxDepth, I, J: Integer;
  Parts: TStringArray;
  Target: TMock;
  Last: string;
begin
  if Odd(Length(NamesAndValues)) then
    raise EPyValueError.Create('ConfigureMock takes names and values in pairs');
  { Attributes are set before the attributes of attributes }
  { one round for each number of points in the names }
  MaxDepth := 0;
  Depth := 0;
  while Depth <= MaxDepth do
  begin
    I := 0;
    { names and values in turns }
    while I < Length(NamesAndValues) do
    begin
      Parts := NamesAndValues[I].StringValue.Split(['.']);
      if High(Parts) > MaxDepth then
        MaxDepth := High(Parts);
      { the others have their round later }
      if High(Parts) = Depth then
      begin
        { follow the path to the mock that owns the attribute }
        Target := Self;
        for J := 0 to High(Parts) - 1 do
          if Parts[J] = 'return_value' then
            Target := Target.ReturnMock
          else
            Target := Target.Child[Parts[J]];
        Last := Parts[High(Parts)];
        if Last = 'return_value' then
          Target.ReturnValue := NamesAndValues[I + 1]
        { a list gives one result for each call }
        else if Last = 'side_effect' then
        begin
          if NamesAndValues[I + 1].Kind in [pkList, pkTuple] then
            Target.SetSideEffect(NamesAndValues[I + 1].Items)
          else
          begin
            { an exception, or None for no side effect }
            Target.DropEffects;
            Target.FHasError := not PyArgs.PyIsNone(NamesAndValues[I + 1]);
            Target.FError := NamesAndValues[I + 1];
          end;
        end
        else
          Target.Attr[Last] := NamesAndValues[I + 1];
      end;
      Inc(I, 2);
    end;
    Inc(Depth);
  end;
end;

procedure TMock.AttachMock(AMock: TMock; const AttrName: string);
var
  N: Integer;
begin
  CheckCanSet(AttrName);
  if FindChild(AttrName) >= 0 then
    DeleteAttr(AttrName);
  RemoveName(FDeleted, AttrName);
  { take it from its former parent }
  if AMock.FNewParent <> nil then
    AMock.FNewParent.FOwned.Remove(AMock);
  { forget the names it had there }
  AMock.FParent := nil;
  AMock.FNewParent := nil;
  AMock.FName := '';
  AMock.FNewName := '';
  { now it is free, so this only fails for a circle }
  if Adoptable(Self, AMock) then
  begin
    AMock.FNewParent := Self;
    AMock.FNewName := AttrName;
    AMock.FParent := Self;
    AMock.FName := AttrName;
  end;
  if (AMock <> Self) and (FOwned.IndexOf(AMock) < 0) then
    FOwned.Add(AMock);
  N := Length(FChildNames);
  SetLength(FChildNames, N + 1);
  SetLength(FChildren, N + 1);
  FChildNames[N] := AttrName;
  FChildren[N] := AMock;
end;

procedure TMock.Seal;
var
  I: Integer;
begin
  if FSealed then
    Exit;
  { set first, as mocks may refer to each other }
  FSealed := True;
  for I := 0 to High(FChildren) do
    { only its own mocks, not those that were put in }
    if FChildren[I].FNewParent = Self then
      FChildren[I].Seal;
  if (FReturnMock <> nil) and (FReturnMock.FNewParent = Self) then
    FReturnMock.Seal;
end;

procedure TMock.ResetMock(AReturnValue, ASideEffect: Boolean);

  procedure Reset(M: TMock; Visited: TFPList; ReturnToo, EffectToo: Boolean);
  var
    I: Integer;
  begin
    { a mock may be in several places, or in a circle }
    if Visited.IndexOf(M) >= 0 then
      Exit;
    Visited.Add(M);
    M.ForgetCalls;
    if ReturnToo then
    begin
      M.FReturnSet := False;
      M.FReturnMock := nil;
    end;
    if EffectToo then
      M.DropEffects;
    { the children too }
    for I := 0 to High(M.FChildren) do
      Reset(M.FChildren[I], Visited, ReturnToo, EffectToo);
    { without the options, as in Python }
    if M.FReturnMock <> nil then
      Reset(M.FReturnMock, Visited, False, False);
  end;

var
  Visited: TFPList;
begin
  Visited := TFPList.Create;
  try
    Reset(Self, Visited, AReturnValue, ASideEffect);
  finally
    Visited.Free;
  end;
end;

procedure AddCall(var Calls: TMockCalls; const Name: string;
  const ACall: TMockCall);
var
  N: Integer;
begin
  N := Length(Calls);
  SetLength(Calls, N + 1);
  Calls[N] := ACall;
  Calls[N].Name := Name;
end;

{ _increment_mock_call }
procedure TMock.IncrementCall(const ACall: TMockCall);
var
  AttrPath, CallName: string;
  DoMethods, IsCall: Boolean;
  P: TMock;
begin
  { the list of this mock itself }
  AddCall(FCallArgsList, '', ACall);
  { is this mock a method of its parent }
  DoMethods := FParent <> nil;
  AttrPath := FName;
  CallName := FNewName;
  IsCall := CallName = cReturnName;
  AddCall(FMockCalls, '', ACall);
  { tell all parents, with a longer name at each step }
  P := FNewParent;
  while P <> nil do
  begin
    { the names of the attributes only, without calls }
    if DoMethods then
    begin
      AddCall(P.FMethodCalls, AttrPath, ACall);
      { the chain ends where a parent has no name }
      DoMethods := P.FParent <> nil;
      if DoMethods then
        AttrPath := P.FName + '.' + AttrPath;
    end;
    AddCall(P.FMockCalls, CallName, ACall);
    if P.FNewName <> '' then
    begin
      if not IsCall then
        { no point in front of a call }
        CallName := '.' + CallName;
      IsCall := P.FNewName = cReturnName;
      CallName := P.FNewName + CallName;
    end;
    P := P.FNewParent;
  end;
end;

function TMock.Call(const Args, Kwargs: array of TPickleValue): TPickleValue;
var
  C: TMockCall;
begin
  C := MockCallOf('', Args, Kwargs);
  IncrementCall(C);
  Result := ExecuteCall(C);
end;

{ _execute_mock_call }
function TMock.ExecuteCall(const ACall: TMockCall): TPickleValue;
begin
  { the call is noted even if it raises }
  if FHasError then
    CheckRaise(FError);
  { the next result of the list }
  if FHasEffects then
  begin
    { the list has been used up }
    if FNextEffect > High(FEffects) then
      raise EMockStopIteration.Create('');
    Result := FEffects[FNextEffect];
    Inc(FNextEffect);
    CheckRaise(Result);
    { DEFAULT goes on to the return value }
    if not IsDefault(Result) then
      Exit;
  end
  { a function of the program gets the call }
  else if FFunction <> nil then
  begin
    Result := FFunction(ACall);
    if not IsDefault(Result) then
      Exit;
  end
  else if FMethod <> nil then
  begin
    Result := FMethod(ACall);
    if not IsDefault(Result) then
      Exit;
  end;
  Result := GetReturnValue;
end;

function TMock.Call(const Args: array of TPickleValue): TPickleValue;
begin
  Result := Call(Args, []);
end;

function TMock.Called: Boolean;
begin
  Result := Length(FCallArgsList) > 0;
end;

function TMock.CallCount: Integer;
begin
  Result := Length(FCallArgsList);
end;

function TMock.GetCallArgs: TMockCall;
begin
  if FCallArgsList = nil then
    raise EPyTypeError.Create('the mock was not called');
  { the last call }
  Result := FCallArgsList[High(FCallArgsList)];
end;

function TMock.ShownName: string;
begin
  Result := FName;
  if Result = '' then
    Result := 'mock';
end;

{ _extract_mock_name }
function TMock.FullName: string;
var
  Names: TStringArray;
  Dot, First: string;
  P, Last: TMock;
  I: Integer;
begin
  { the names from the root down to this mock }
  Names := [FNewName];
  Dot := '.';
  { a call follows the name without a point }
  if FNewName = cReturnName then
    Dot := '';
  Last := Self;
  P := FNewParent;
  while P <> nil do
  begin
    Last := P;
    Insert([P.FNewName + Dot], Names, 0);
    Dot := '.';
    if P.FNewName = cReturnName then
      Dot := '';
    P := P.FNewParent;
  end;
  { the root has its given name, or mock }
  First := Last.ShownName;
  { the first place is taken by the name of the root }
  if (Length(Names) > 1) and (Names[1] <> '()') and (Names[1] <> '().') then
    First := First + '.';
  Names[0] := First;
  Result := '';
  for I := 0 to High(Names) do
    Result := Result + Names[I];
end;

function TMock.Repr: string;
var
  Name: string;
begin
  Name := FullName;
  { a mock without a name of its own }
  if (Name = 'mock') or (Name = 'mock.') then
    Name := ''
  else
    Name := ' name=' + PPrint.PpReprStr(Name);
  Result := '<' + KindName + Name + ' id=''' + IntToStr(PtrUInt(Self)) + '''>';
end;

function TMock.Signature(const ACall: TMockCall): string;
begin
  Result := CallSignature(ShownName, ACall);
end;

function TMock.CallsRepr(const Prefix: string): string;
begin
  Result := '';
  { only if there were any calls }
  if FMockCalls <> nil then
    Result := #10 + Prefix + ': ' + MockCallsRepr(FMockCalls) + '.';
end;

procedure Refuse(const Msg: string);
begin
  raise EPyAssertionError.Create(Msg);
end;

procedure TMock.AssertCalled;
begin
  if not Called then
    Refuse('Expected ''' + ShownName + ''' to have been called.');
end;

procedure TMock.AssertCalledOnce;
begin
  if CallCount <> 1 then
    Refuse(Format('Expected ''%s'' to have been called once. Called %d ' +
      'times.%s', [ShownName, CallCount, CallsRepr('Calls')]));
end;

procedure TMock.AssertNotCalled;
begin
  if Called then
    Refuse(Format('Expected ''%s'' to not have been called. Called %d ' +
      'times.%s', [ShownName, CallCount, CallsRepr('Calls')]));
end;

procedure TMock.AssertCalledWith(const Args, Kwargs: array of TPickleValue);
var
  Expected: TMockCall;
  Actual: string;
begin
  Expected := MockCallOf('', Args, Kwargs);
  { the last call counts }
  if Called and SameArguments(CallArgs, Expected) then
    Exit;
  Actual := 'not called.';
  if Called then
    Actual := Signature(CallArgs);
  Refuse('expected call not found.'#10'Expected: ' + Signature(Expected) +
    #10'  Actual: ' + Actual);
end;

procedure TMock.AssertCalledWith(const Args: array of TPickleValue);
begin
  AssertCalledWith(Args, []);
end;

procedure TMock.AssertCalledOnceWith(const Args,
  Kwargs: array of TPickleValue);
begin
  { the number of calls first, then the arguments }
  if CallCount <> 1 then
    Refuse(Format('Expected ''%s'' to be called once. Called %d times.%s',
      [ShownName, CallCount, CallsRepr('Calls')]));
  AssertCalledWith(Args, Kwargs);
end;

procedure TMock.AssertCalledOnceWith(const Args: array of TPickleValue);
begin
  AssertCalledOnceWith(Args, []);
end;

procedure TMock.AssertAnyCall(const Args, Kwargs: array of TPickleValue);
var
  Expected: TMockCall;
  I: Integer;
begin
  Expected := MockCallOf('', Args, Kwargs);
  for I := 0 to High(FCallArgsList) do
    if SameArguments(FCallArgsList[I], Expected) then
      Exit;
  Refuse(Signature(Expected) + ' call not found');
end;

procedure TMock.AssertAnyCall(const Args: array of TPickleValue);
begin
  AssertAnyCall(Args, []);
end;

procedure TMock.AssertHasCalls(const Calls: array of TMockCall;
  AnyOrder: Boolean);
var
  I, J, N: Integer;
  Left: TMockCalls;
  Missing, Actual: string;
begin
  { one after the other, without others between them }
  if not AnyOrder then
  begin
    for I := 0 to Length(FMockCalls) - Length(Calls) do
      if SameSlice(FMockCalls, I, Calls) then
        Exit;
    Actual := CallsRepr('  Actual');
    { without the point at the end }
    while (Actual <> '') and (Actual[Length(Actual)] = '.') do
      SetLength(Actual, Length(Actual) - 1);
    Refuse('Calls not found.'#10'Expected: ' + CallListRepr(Calls) + Actual);
  end;
  { a copy, from which each call found is taken away }
  Left := Copy(FMockCalls);
  Missing := '';
  N := 0;
  for I := 0 to High(Calls) do
  begin
    J := 0;
    { the first call that fits }
    while (J < Length(Left)) and not MockCallsEqual(Left[J], Calls[I]) do
      Inc(J);
    if J < Length(Left) then
      Delete(Left, J, 1)
    else
    begin
      if N > 0 then
        Missing := Missing + ', ';
      Missing := Missing + MockCallRepr(Calls[I]);
      Inc(N);
    end;
  end;
  if N = 0 then
    Exit;
  { a tuple with one item }
  if N = 1 then
    Missing := Missing + ',';
  Actual := '';
  for I := 0 to High(Left) do
  begin
    if I > 0 then
      Actual := Actual + ', ';
    Actual := Actual + MockCallRepr(Left[I]);
  end;
  Refuse(PPrint.PpReprStr(ShownName) + ' does not contain all of (' +
    Missing + ') in its call list, found [' + Actual + '] instead');
end;

{ ---- TPatch ---- }

constructor TPatch.Create(var ATarget: T; const AValue: T);
begin
  inherited Create;
  { the address, to put the old value back later }
  FTarget := @ATarget;
  FOriginal := ATarget;
  ATarget := AValue;
  FActive := True;
end;

procedure TPatch.Stop;
begin
  { a second Stop has no effect }
  if FActive then
    FTarget^ := FOriginal;
  FActive := False;
end;

destructor TPatch.Destroy;
begin
  Stop;
  inherited Destroy;
end;

{ ---- MockSpecOf ---- }

function MockSpecOf(AClass: TClass): TStringArray;
var
  Props: PPropList;
  I, N: Integer;
begin
  { the names of the published methods }
  Result := UnitTest.PublishedMethodNames(AClass);
  { without type information there are no properties }
  if AClass.ClassInfo = nil then
    Exit;
  Props := nil;
  N := GetPropList(PTypeInfo(AClass.ClassInfo), Props);
  if N > 0 then
  begin
    { then those of the published properties }
    for I := 0 to N - 1 do
      if not AnsiMatchStr(Props^[I]^.Name, Result) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Props^[I]^.Name;
      end;
    FreeMem(Props);
  end;
end;

{ ---- MockOpen ---- }

constructor TMockOpen.CreateOpen(const ReadData: string);
var
  Handle: TMock;
begin
  Create('open');
  FData := ReadData;
  FStream := TStringIO.Create(FData);
  { what the open function gives back }
  Handle := TMock.Create;
  { None means here: the program has set no result of its own }
  Handle.Child['write'].ReturnValue := PyArgs.PyNone;
  Handle.Child['close'].ReturnValue := PyArgs.PyNone;
  Handle.Child['read'].ReturnValue := PyArgs.PyNone;
  Handle.Child['readline'].ReturnValue := PyArgs.PyNone;
  Handle.Child['readlines'].ReturnValue := PyArgs.PyNone;
  { reading goes through these functions }
  Handle.Child['read'].SetSideEffect(@OnRead);
  Handle.Child['readline'].SetSideEffect(@OnReadLine);
  Handle.Child['readlines'].SetSideEffect(@OnReadLines);
  { the handle now belongs to this mock }
  ReturnMock := Handle;
  SetSideEffect(@OnOpen);
end;

destructor TMockOpen.Destroy;
begin
  FStream.Free;
  inherited Destroy;
end;

function TMockOpen.OnOpen(const ACall: TMockCall): TPickleValue;
begin
  { each open starts at the beginning }
  FStream.Free;
  FStream := TStringIO.Create(FData);
  Result := MockDefault;
end;

{ The size argument, or -1 }
function SizeArgument(const ACall: TMockCall): Integer;
begin
  Result := -1;
  if (Length(ACall.Args) > 0) and not PyArgs.PyIsNone(ACall.Args[0]) then
    Result := PyArgs.PyAsInt(ACall.Args[0]);
end;

function TMockOpen.OnRead(const ACall: TMockCall): TPickleValue;
begin
  Result := ReturnMock['read'].ReturnValue;
  { a result set by the program has priority }
  if PyArgs.PyIsNone(Result) then
    Result := Pickle.PickleStr(FStream.Read(SizeArgument(ACall)));
end;

function TMockOpen.OnReadLine(const ACall: TMockCall): TPickleValue;
begin
  Result := ReturnMock['readline'].ReturnValue;
  if PyArgs.PyIsNone(Result) then
    Result := Pickle.PickleStr(FStream.ReadLine);
end;

function TMockOpen.OnReadLines(const ACall: TMockCall): TPickleValue;
var
  Line: string;
begin
  Result := ReturnMock['readlines'].ReturnValue;
  if not PyArgs.PyIsNone(Result) then
    Exit;
  Result := Pickle.PickleList;
  { until the end of the text }
  repeat
    Line := FStream.ReadLine;
    if Line <> '' then
      Pickle.PickleListAppend(Result, Pickle.PickleStr(Line));
  until Line = '';
end;

function MockOpen(const ReadData: string): TMock;
begin
  Result := TMockOpen.CreateOpen(ReadData);
end;

initialization
  InitCriticalSection(RaisesLock);

finalization
  DoneCriticalSection(RaisesLock);

end.
