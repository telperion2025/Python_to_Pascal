unit PyEngine;

{ PyEngine - runs Python code inside a Pascal program.

  Own infrastructure of this library (MIT), no port of a Python module.
  This unit has what does not depend on the interpreter: the values that
  pass between the two languages, the class TPyEngine that a program talks
  to, and the ways to give Python functions, classes and modules written in
  Pascal. The interpreter is a class derived from TPyEngine; MicroPyEngine
  has the one for MicroPython.

    Py := TMicroPyEngine.Create;
    Py['x'] := 21;
    Py.Exec('y = x * 2');
    WriteLn(Py['y'].AsInt);
    Py.Free;

  Values
  - A TPyValue holds None, a bool, an int (Int64, or pvBigInt with its
    digits), a float, a str (UTF-8), bytes, a bytearray, and tuples, lists
    and dicts of these. All of these are copies: changing the Pascal value
    does not change the Python object, and the other way round.
  - Everything else of Python - a function, a class, an instance, a set, a
    generator - is pvRef: a reference to the object itself, which lives as
    long as the value does. Attr, Call, CallMethod and Subscript work on it.
  - An object of a class derived from TPyObject is pvObject. Python holds a
    reference to it too, and it is freed with the last of them.
  - Items of a dict are its keys and values in turns. MicroPython does not
    keep the order of a dict.
  - Pascal numbers, strings and booleans turn into a TPyValue by
    themselves: Py.Call('f', [1, 2.5, 'text', True]).

  Errors
  - A Python exception that no Python code catches is raised in Pascal as
    EPythonError, with the name of its class, its text, its traceback and
    the exception object.
  - A Pascal exception in a function that Python called becomes a Python
    exception, which Python code can catch: EPyError of the unit PyErrors
    becomes the one it is named after, a class given to TPyModule.Error or
    MapError the one it belongs to, the usual ones of SysUtils their
    counterpart (EConvertError: ValueError, EDivByZero: ZeroDivisionError,
    EOutOfMemory: MemoryError, ...), and any other RuntimeError, with the
    name of the Pascal class in its text.

  Files
  - Python code reads files only from the directories in SearchPath, and
    only to import modules. It is empty at the start. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors;

type
  TPyEngine = class;
  TPyObject = class;
  TPyArgs = class;

  { pvMissing: an argument that was not given }
  TPyValueKind = (pvMissing, pvNone, pvBool, pvInt, pvBigInt, pvFloat, pvStr,
    pvBytes, pvByteArray, pvTuple, pvList, pvDict, pvObject, pvRef);

  { a Python object that is no value; made by the engine }
  IPyRef = interface
    ['{0B6E2B0E-52E4-4D5B-9C0B-0D7C1B7F2A11}']
    { nil when the engine has been freed }
    function Engine: TPyEngine;
  end;

  { a Python value; see the header }
  TPyValue = record
    Kind: TPyValueKind;
    { pvBool: 0 or 1; pvInt }
    I: Int64;
    F: Double;
    { pvStr, pvBytes, pvByteArray; the digits of pvBigInt }
    S: RawByteString;
    { pvTuple, pvList; the keys and values of pvDict in turns }
    Items: array of TPyValue;
    { pvObject: Obj, which Ref keeps alive. pvRef: Ref is an IPyRef }
    Obj: TPyObject;
    Ref: IInterface;
    function IsNone: Boolean;
    function IsMissing: Boolean;
    { These raise EPyTypeError for a value of another type. AsInt takes a
      bool too and raises EPyOverflowError for one beyond Int64; AsFloat
      takes any number; AsBytes takes bytes and bytearray. }
    function AsInt: Int64;
    function AsFloat: Double;
    function AsStr: string;
    function AsBytes: RawByteString;
    { bool(value) }
    function AsBool: Boolean;
    { the items of a tuple or a list, the pairs of a dict }
    function Count: Integer;
    { the value of a str key of a dict; False when it has none }
    function Get(const Key: string; out V: TPyValue): Boolean;
    { type(value).__name__ }
    function TypeName: string;
    { repr(value) and str(value) }
    function Repr: string;
    function ToStr: string;
    { of a pvRef: value.Name, value(...), value.Name(...), value[Key] }
    function Attr(const Name: string): TPyValue;
    procedure SetAttr(const Name: string; const V: TPyValue);
    function Callable: Boolean;
    function Call(const Args: array of TPyValue): TPyValue;
    function CallKw(const Args: array of TPyValue;
      const KwNames: array of string;
      const KwValues: array of TPyValue): TPyValue;
    function CallMethod(const Name: string;
      const Args: array of TPyValue): TPyValue;
    function Subscript(const Key: TPyValue): TPyValue;
    { list(value) of anything that can be iterated over }
    function ToList: TPyValue;
    { slice.indices(Len) when the value is a slice; else False }
    function IsSlice(Len: Int64; out Start, Stop, Step: Int64): Boolean;
    class operator := (V: Int64): TPyValue;
    class operator := (V: Double): TPyValue;
    class operator := (V: Boolean): TPyValue;
    class operator := (const V: string): TPyValue;
  end;
  PPyValue = ^TPyValue;
  TPyValueArray = array of TPyValue;

  { a Python exception in Pascal. Message is str(exception) }
  EPythonError = class(EPyError)
  public
    TypeName: string;
    { as Python prints it, with the last line "TypeName: text" }
    Traceback: string;
    { the exception object }
    Exc: TPyValue;
    function PyName: string; override;
  end;

  { the operations of an object; the order is that of pasmp.h }
  TPyOp = (opRepr, opStr, opLen, opBool, opHash, opInt, opFloat, opNeg,
    opPos, opAbs, opInvert, opIter, opNext, opGetItem, opSetItem, opDelItem,
    opContains, opLt, opGt, opEq, opLe, opGe, opOr, opXor, opAnd, opLShift,
    opRShift, opAdd, opSub, opMul, opMatMul, opFloorDiv, opTrueDiv, opMod,
    opPow, opDivMod);

  { a function that Python calls }
  TPyFunc = function(A: TPyArgs): TPyValue;
  TPyFuncArray = array of TPyFunc;
  TPyMethod = function(A: TPyArgs): TPyValue of object;

  { The arguments of a call. Bind gives the arguments their places by the
    names of the parameters; after it, A[I] is the argument of parameter I,
    pvMissing when it was not given. }
  TPyArgs = class
  private
    FEngine: TPyEngine;
    FName: string;
    function GetArg(I: Integer): TPyValue;
    procedure WrongType(I: Integer; const Wanted: string);
  public
    Items: TPyValueArray;
    KwNames: TStringArray;
    KwValues: TPyValueArray;
    constructor Create(AEngine: TPyEngine; const AName: string);
    { Names: the parameters, the first Required of them without a default;
      those behind an element '*' can only be given by name. TypeError for
      arguments that do not fit. }
    procedure Bind(const Names: array of string; Required: Integer);
    { TypeError when there are fewer or more arguments, or named ones }
    procedure CheckCount(Min, Max: Integer);
    function Count: Integer;
    { given, and not None }
    function Has(I: Integer): Boolean;
    { argument I as a value of the type: TypeError for another one, the
      default when it is not given }
    function Int(I: Integer; Default: Int64 = 0): Int64;
    function Float(I: Integer; Default: Double = 0): Double;
    function Str(I: Integer; const Default: string = ''): string;
    function Bool(I: Integer; Default: Boolean = False): Boolean;
    { an object of a Pascal class; nil when it is not given }
    function Obj(I: Integer; Cls: TClass): TPyObject;
    property Arg[I: Integer]: TPyValue read GetArg; default;
    property Engine: TPyEngine read FEngine;
    { the name the function was called by }
    property Name: string read FName;
  end;

  { What Python sees of a class derived from TPyObject; its PyDefine fills
    it in. }
  TPyClass = class
  private
    FName: string;
    FMethods: TStringArray;
    FStaticNames: TStringArray;
    FStaticFuncs: TPyFuncArray;
    FValueNames: TStringArray;
    FValues: TPyValueArray;
  public
    { Name(...) makes an object, by PyNew }
    CanCreate: Boolean;
    { object(...) is Call }
    CanCall: Boolean;
    { for X in object: Iter and Next }
    CanIterate: Boolean;
    { methods, all of which arrive at TPyObject.Method }
    procedure Methods(const Names: array of string);
    { a static method }
    procedure StaticFunc(const AName: string; F: TPyFunc);
    procedure Value(const AName: string; const V: TPyValue);
    property Name: string read FName write FName;
    property MethodNames: TStringArray read FMethods;
    property StaticNames: TStringArray read FStaticNames;
    property StaticFuncs: TPyFuncArray read FStaticFuncs;
    property ValueNames: TStringArray read FValueNames;
    property Values: TPyValueArray read FValues;
  end;

  { An object of Pascal that Python can use. A derived class says in
    PyDefine what there is, and overrides what it needs. It is reference
    counted: let a TPyValue made by PyObj hold it, and do not free it. }
  TPyObject = class(TInterfacedObject)
  public
    { the Python object for this one, or nil; the engine's }
    Wrapper: Pointer;
    { the name in Python; without the T in front if it is not overridden }
    class function PyName: string; virtual;
    class procedure PyDefine(C: TPyClass); virtual;
    { a call of the class }
    class function PyNew(A: TPyArgs): TPyObject; virtual;
    { a call of the method A.Name }
    function Method(A: TPyArgs): TPyValue; virtual;
    { an attribute that is no method; False when there is none }
    function GetAttr(const Name: string; out V: TPyValue): Boolean; virtual;
    function SetAttr(const Name: string;
      const V: TPyValue): Boolean; virtual;
    function Call(A: TPyArgs): TPyValue; virtual;
    function Repr: string; virtual;
    { str(object): Repr if it is not overridden }
    function ToString: ansistring; override;
    { opLen, opBool, opHash, opInt, opFloat, opNeg, opPos, opAbs, opInvert;
      False when the object has no such operation }
    function Unary(Op: TPyOp; out R: TPyValue): Boolean; virtual;
    { opContains to opDivMod. Reversed: the object is the right operand }
    function Binary(Op: TPyOp; const Other: TPyValue; Reversed: Boolean;
      out R: TPyValue): Boolean; virtual;
    function GetItem(const Key: TPyValue; out R: TPyValue): Boolean; virtual;
    function SetItem(const Key, V: TPyValue): Boolean; virtual;
    function DelItem(const Key: TPyValue): Boolean; virtual;
    { iter(object): the object itself if it is not overridden }
    function Iter: TPyValue; virtual;
    { False at the end }
    function Next(out R: TPyValue): Boolean; virtual;
  end;
  TPyObjectClass = class of TPyObject;

  { Turns a Pascal exception into a Python one: False if it does not know
    E, else Exc is the exception object }
  TPyErrorHook = function(Engine: TPyEngine; E: Exception;
    out Exc: TPyValue): Boolean;

  { a module that Python can import; made by TPyEngine.Module, which owns
    it }
  TPyModule = class
  private
    FEngine: TPyEngine;
    FName: string;
    FModule: TPyValue;
  public
    procedure Func(const AName: string; F: TPyFunc); overload;
    procedure Func(const AName: string; F: TPyMethod); overload;
    procedure Value(const AName: string; const V: TPyValue);
    { a class of Pascal; the result is the Python class }
    function AddClass(C: TPyObjectClass): TPyValue;
    { a new exception class with the base class Base; Pascal exceptions of
      PascalClass become it when they reach Python }
    function Error(const AName: string; const Base: TPyValue;
      PascalClass: ExceptClass = nil): TPyValue;
    { runs Python code in the module, which can define more of it }
    procedure Source(const Text: string);
    property Name: string read FName;
    property Module: TPyValue read FModule;
    property Engine: TPyEngine read FEngine;
  end;

  TPyRunMode = (rmExec, rmEval, rmSingle);

  { text that Python wrote }
  TPyOutput = procedure(const Text: string) of object;
  { a line for input(), without its end; False at the end of the input }
  TPyInput = function(out Line: string): Boolean of object;

  { an interpreter; see the header }
  TPyEngine = class
  private
    FModules: TList;
    FClasses: TList;
    FClassTypes: array of TPyObjectClass;
    FClassValues: TPyValueArray;
    FFuncNames: TStringArray;
    FFuncs: array of TPyFunc;
    FFuncMethods: array of TPyMethod;
    FFuncCount: Integer;
    FErrorClasses: array of ExceptClass;
    FErrorTypes: TPyValueArray;
    FErrorHooks: array of TPyErrorHook;
    FSearchPath: TStringArray;
    FOnOutput, FOnErrorOutput: TPyOutput;
    FOnInput: TPyInput;
    function GetVar(const Name: string): TPyValue;
    procedure SetVar(const Name: string; const V: TPyValue);
    procedure SetSearchPath(const V: TStringArray);
    function BuiltinError(const Name: string; const Args: array of TPyValue;
      out Exc: TPyValue): Boolean;
  protected
    { ---- what the engine supplies ---- }
    { InModule: where the code runs, or pvMissing for __main__ }
    function Run(const Source, FileName: string; Mode: TPyRunMode;
      const InModule: TPyValue): TPyValue; virtual; abstract;
    function NewModule(const Name: string): TPyValue; virtual; abstract;
    { a function that arrives at CallFunc with this Id }
    function NewFunction(Id: Integer; const Name: string): TPyValue;
      virtual; abstract;
    { a class whose objects are of ClassOf(Id) }
    function NewClass(Id: Integer; C: TPyClass): TPyValue; virtual; abstract;
    procedure PathChanged; virtual; abstract;

    { ---- for the engine ---- }
    { calls function Id, or the method of Self_ with the name of Id; -1
      calls Self_ }
    function CallFunc(Id: Integer; Self_: TPyObject; const Args,
      KwValues: TPyValueArray; const KwNames: TStringArray): TPyValue;
    function CreateObject(Id: Integer; const Args, KwValues: TPyValueArray;
      const KwNames: TStringArray): TPyObject;
    function AddFunc(const Name: string; F: TPyFunc; M: TPyMethod): Integer;
    { the number of a class, which is made known to Python if it is not }
    function ClassId(C: TPyObjectClass): Integer;
    function ClassValue(Id: Integer): TPyValue;
    { the exception object for a Pascal exception }
    function ErrorValue(E: Exception): TPyValue;
    procedure Output(const Text: string; ToStdErr: Boolean);
    function Input(out Line: string): Boolean;
    { 0 nothing that may be read, 1 a directory, 2 a file }
    function PathKind(const Path: string): Integer;
    function LoadFile(const Path: string): RawByteString;
    { frees the modules and the references, before the interpreter goes }
    procedure Clear;
  public
    constructor Create;
    destructor Destroy; override;

    { ---- running code ---- }
    { statements, in the module __main__ }
    procedure Exec(const Source: string; const FileName: string = '<string>');
    procedure ExecFile(const Path: string);
    { the value of an expression }
    function Eval(const Expression: string): TPyValue;
    { calls a global or built-in function }
    function Call(const Name: string;
      const Args: array of TPyValue): TPyValue;
    function Import(const Name: string): TPyValue;
    { a global variable of __main__ }
    property Vars[const Name: string]: TPyValue read GetVar write SetVar;
      default;
    function HasVar(const Name: string): Boolean;
    { another thread may call this: the running code gets a
      KeyboardInterrupt }
    procedure Interrupt; virtual; abstract;
    { gc.collect() }
    procedure Collect; virtual; abstract;
    { the interpreter and its version, such as 'MicroPython 1.29.0' }
    function Version: string; virtual; abstract;

    { ---- for the operations of TPyValue ---- }
    function GetAttr(const V: TPyValue; const Name: string): TPyValue;
      virtual; abstract;
    procedure SetAttr(const V: TPyValue; const Name: string;
      const Value: TPyValue); virtual; abstract;
    function CallValue(const F: TPyValue; const Args: array of TPyValue;
      const KwNames: array of string;
      const KwValues: array of TPyValue): TPyValue; virtual; abstract;
    function Subscript(const V, Key: TPyValue): TPyValue; virtual; abstract;
    function TextOf(const V: TPyValue; AsRepr: Boolean): string;
      virtual; abstract;
    function TypeNameOf(const V: TPyValue): string; virtual; abstract;
    function IsCallable(const V: TPyValue): Boolean; virtual; abstract;
    function Builtin(const Name: string): TPyValue; virtual; abstract;
    function MainModule: TPyValue; virtual; abstract;

    { ---- giving Python something of Pascal ---- }
    { the module of this name, made at the first call. A module that the
      interpreter has built in gets the new names too; 'builtins' has the
      names that need no import. }
    function Module(const Name: string): TPyModule;
    { a function in __main__ }
    procedure Func(const Name: string; F: TPyFunc); overload;
    procedure Func(const Name: string; F: TPyMethod); overload;
    { Pascal exceptions of the class C and those derived from it become the
      Python exception class T }
    procedure MapError(C: ExceptClass; const T: TPyValue);
    procedure AddErrorHook(Hook: TPyErrorHook);

    { directories to import modules from; empty: Python reads no files }
    property SearchPath: TStringArray read FSearchPath write SetSearchPath;
    { nil: Output, ErrOutput and Input of the program }
    property OnOutput: TPyOutput read FOnOutput write FOnOutput;
    property OnErrorOutput: TPyOutput read FOnErrorOutput
      write FOnErrorOutput;
    property OnInput: TPyInput read FOnInput write FOnInput;
  end;

{ ---- values ---- }

function PyNone: TPyValue;
function PyMissing: TPyValue;
function PyInt(V: Int64): TPyValue;
{ an int from its decimal digits, of any size }
function PyIntText(const Digits: string): TPyValue;
function PyFloat(V: Double): TPyValue;
function PyBool(V: Boolean): TPyValue;
{ UTF-8 }
function PyStr(const V: string): TPyValue;
function PyBytes(const V: RawByteString): TPyValue;
function PyByteArray(const V: RawByteString): TPyValue;
function PyTuple(const Items: array of TPyValue): TPyValue;
function PyList(const Items: array of TPyValue): TPyValue;
{ keys and values in turns }
function PyDict(const Items: array of TPyValue): TPyValue;
function PyStrList(const Items: array of string): TPyValue;
function PyObj(O: TPyObject): TPyValue;
{ equal as in Python, for values that are copies }
function PyEqual(const A, B: TPyValue): Boolean;

implementation

uses
  Json;

const
  cTypeNames: array[TPyValueKind] of string = ('missing', 'NoneType', 'bool',
    'int', 'int', 'float', 'str', 'bytes', 'bytearray', 'tuple', 'list',
    'dict', 'object', 'object');

{ ---- making values ---- }

function MakeValue(Kind: TPyValueKind): TPyValue;
begin
  Result := Default(TPyValue);
  Result.Kind := Kind;
end;

function PyNone: TPyValue;
begin
  Result := MakeValue(pvNone);
end;

function PyMissing: TPyValue;
begin
  Result := MakeValue(pvMissing);
end;

function PyInt(V: Int64): TPyValue;
begin
  Result := MakeValue(pvInt);
  Result.I := V;
end;

function PyIntText(const Digits: string): TPyValue;
var
  V: Int64;
begin
  if TryStrToInt64(Digits, V) then
    Exit(PyInt(V));
  Result := MakeValue(pvBigInt);
  Result.S := Digits;
end;

function PyFloat(V: Double): TPyValue;
begin
  Result := MakeValue(pvFloat);
  Result.F := V;
end;

function PyBool(V: Boolean): TPyValue;
begin
  Result := MakeValue(pvBool);
  Result.I := Ord(V);
end;

function PyStr(const V: string): TPyValue;
begin
  Result := MakeValue(pvStr);
  Result.S := V;
end;

function PyBytes(const V: RawByteString): TPyValue;
begin
  Result := MakeValue(pvBytes);
  Result.S := V;
end;

function PyByteArray(const V: RawByteString): TPyValue;
begin
  Result := MakeValue(pvByteArray);
  Result.S := V;
end;

function MakeSeq(Kind: TPyValueKind; const Items: array of TPyValue): TPyValue;
var
  I: Integer;
begin
  Result := MakeValue(Kind);
  SetLength(Result.Items, Length(Items));
  for I := 0 to High(Items) do
    Result.Items[I] := Items[I];
end;

function PyTuple(const Items: array of TPyValue): TPyValue;
begin
  Result := MakeSeq(pvTuple, Items);
end;

function PyList(const Items: array of TPyValue): TPyValue;
begin
  Result := MakeSeq(pvList, Items);
end;

function PyDict(const Items: array of TPyValue): TPyValue;
begin
  if Odd(Length(Items)) then
    raise EPyValueError.Create('PyDict: a key without a value');
  Result := MakeSeq(pvDict, Items);
end;

function PyStrList(const Items: array of string): TPyValue;
var
  I: Integer;
begin
  Result := MakeValue(pvList);
  SetLength(Result.Items, Length(Items));
  for I := 0 to High(Items) do
    Result.Items[I] := PyStr(Items[I]);
end;

function PyObj(O: TPyObject): TPyValue;
begin
  if O = nil then
    Exit(PyNone);
  Result := MakeValue(pvObject);
  Result.Obj := O;
  Result.Ref := O;
end;

function PyEqual(const A, B: TPyValue): Boolean;
const
  Numbers = [pvBool, pvInt, pvBigInt, pvFloat];
var
  I, J: Integer;
  Found: Boolean;
begin
  if (A.Kind in Numbers) and (B.Kind in Numbers) then
  begin
    if (A.Kind = pvBigInt) or (B.Kind = pvBigInt) then
    begin
      if (A.Kind = pvFloat) or (B.Kind = pvFloat) then
        Exit(A.AsFloat = B.AsFloat);
      Exit((A.Kind = B.Kind) and (A.S = B.S));
    end;
    if (A.Kind = pvFloat) or (B.Kind = pvFloat) then
      Exit(A.AsFloat = B.AsFloat);
    Exit(A.I = B.I);
  end;
  if (A.Kind in [pvBytes, pvByteArray]) and (B.Kind in [pvBytes, pvByteArray])
  then
    Exit(A.S = B.S);
  if A.Kind <> B.Kind then
    Exit(False);
  case A.Kind of
    pvStr:
      Result := A.S = B.S;
    pvTuple, pvList:
      begin
        if Length(A.Items) <> Length(B.Items) then
          Exit(False);
        for I := 0 to High(A.Items) do
          if not PyEqual(A.Items[I], B.Items[I]) then
            Exit(False);
        Result := True;
      end;
    pvDict:
      begin
        if Length(A.Items) <> Length(B.Items) then
          Exit(False);
        for I := 0 to Length(A.Items) div 2 - 1 do
        begin
          Found := False;
          for J := 0 to Length(B.Items) div 2 - 1 do
            if PyEqual(A.Items[2 * I], B.Items[2 * J]) then
            begin
              Found := PyEqual(A.Items[2 * I + 1], B.Items[2 * J + 1]);
              Break;
            end;
          if not Found then
            Exit(False);
        end;
        Result := True;
      end;
    pvObject:
      Result := A.Obj = B.Obj;
    pvRef:
      Result := A.Ref = B.Ref;
  else
    Result := True;
  end;
end;

{ ---- TPyValue ---- }

class operator TPyValue.:= (V: Int64): TPyValue;
begin
  Result := PyInt(V);
end;

class operator TPyValue.:= (V: Double): TPyValue;
begin
  Result := PyFloat(V);
end;

class operator TPyValue.:= (V: Boolean): TPyValue;
begin
  Result := PyBool(V);
end;

class operator TPyValue.:= (const V: string): TPyValue;
begin
  Result := PyStr(V);
end;

function TPyValue.IsNone: Boolean;
begin
  Result := Kind = pvNone;
end;

function TPyValue.IsMissing: Boolean;
begin
  Result := Kind = pvMissing;
end;

procedure WrongType(const V: TPyValue; const Wanted: string);
begin
  raise EPyTypeError.CreateFmt('%s expected, not %s', [Wanted, V.TypeName]);
end;

function TPyValue.AsInt: Int64;
begin
  if Kind = pvBigInt then
    raise EPyOverflowError.Create('int too large for Int64');
  if not (Kind in [pvInt, pvBool]) then
    WrongType(Self, 'int');
  Result := I;
end;

function TPyValue.AsFloat: Double;
begin
  case Kind of
    pvFloat:
      Result := F;
    pvInt, pvBool:
      Result := I;
    pvBigInt:
      if not TryStrToFloat(S, Result, PyTypes.InvariantFloatSettings) then
        raise EPyOverflowError.Create('int too large to convert to float');
  else
    WrongType(Self, 'float');
    Result := 0;
  end;
end;

function TPyValue.AsStr: string;
begin
  if Kind <> pvStr then
    WrongType(Self, 'str');
  Result := S;
end;

function TPyValue.AsBytes: RawByteString;
begin
  if not (Kind in [pvBytes, pvByteArray]) then
    WrongType(Self, 'bytes');
  Result := S;
end;

function RefEngine(const V: TPyValue): TPyEngine;
begin
  if V.Kind <> pvRef then
    raise EPyTypeError.CreateFmt('the %s is a copy, not a Python object',
      [V.TypeName]);
  Result := (V.Ref as IPyRef).Engine;
  if Result = nil then
    raise EPyRuntimeError.Create('the Python engine of the object is gone');
end;

function TPyValue.AsBool: Boolean;
var
  R: TPyValue;
begin
  case Kind of
    pvMissing, pvNone:
      Result := False;
    pvBool, pvInt:
      Result := I <> 0;
    pvBigInt:
      Result := True;
    pvFloat:
      Result := (F <> 0);
    pvStr, pvBytes, pvByteArray:
      Result := S <> '';
    pvTuple, pvList, pvDict:
      Result := Items <> nil;
    pvObject:
      if Obj.Unary(opBool, R) or Obj.Unary(opLen, R) then
        Result := R.AsBool
      else
        Result := True;
  else
    Result := RefEngine(Self).Builtin('bool').Call([Self]).I <> 0;
  end;
end;

function TPyValue.Count: Integer;
begin
  case Kind of
    pvTuple, pvList:
      Result := Length(Items);
    pvDict:
      Result := Length(Items) div 2;
  else
    WrongType(Self, 'tuple, list or dict');
    Result := 0;
  end;
end;

function TPyValue.Get(const Key: string; out V: TPyValue): Boolean;
var
  J: Integer;
begin
  if Kind <> pvDict then
    WrongType(Self, 'dict');
  for J := 0 to Length(Items) div 2 - 1 do
    if (Items[2 * J].Kind = pvStr) and (Items[2 * J].S = Key) then
    begin
      V := Items[2 * J + 1];
      Exit(True);
    end;
  V := PyMissing;
  Result := False;
end;

function TPyValue.TypeName: string;
var
  E: TPyEngine;
begin
  case Kind of
    pvObject:
      Result := Obj.PyName;
    pvRef:
      begin
        E := (Ref as IPyRef).Engine;
        if E = nil then
          Result := 'object'
        else
          Result := E.TypeNameOf(Self);
      end;
  else
    Result := cTypeNames[Kind];
  end;
end;

{ the quoted text of a str or of bytes, as repr() writes it }
function Quoted(const S: RawByteString; IsBytes: Boolean): string;
var
  Quote: Char;
  J: Integer;
begin
  Quote := '''';
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Quote := '"';
  Result := '';
  for J := 1 to Length(S) do
    case S[J] of
      '\':
        Result := Result + '\\';
      #10:
        Result := Result + '\n';
      #13:
        Result := Result + '\r';
      #9:
        Result := Result + '\t';
      #0..#8, #11, #12, #14..#31, #127:
        Result := Result + '\x' + LowerCase(HexStr(Ord(S[J]), 2));
      #128..#255:
        if IsBytes then
          Result := Result + '\x' + LowerCase(HexStr(Ord(S[J]), 2))
        else
          Result := Result + S[J];
    else
      if S[J] = Quote then
        Result := Result + '\' + Quote
      else
        Result := Result + S[J];
    end;
  Result := Quote + Result + Quote;
  if IsBytes then
    Result := 'b' + Result;
end;

function TPyValue.Repr: string;
var
  J: Integer;
begin
  case Kind of
    pvMissing:
      Result := '<missing>';
    pvNone:
      Result := 'None';
    pvBool:
      if I <> 0 then
        Result := 'True'
      else
        Result := 'False';
    pvInt:
      Result := IntToStr(I);
    pvBigInt:
      Result := S;
    pvFloat:
      Result := Json.PythonFloatRepr(F);
    pvStr:
      Result := Quoted(S, False);
    pvBytes:
      Result := Quoted(S, True);
    pvByteArray:
      Result := 'bytearray(' + Quoted(S, True) + ')';
    pvTuple, pvList:
      begin
        Result := '';
        for J := 0 to High(Items) do
        begin
          if J > 0 then
            Result := Result + ', ';
          Result := Result + Items[J].Repr;
        end;
        if Kind = pvList then
          Result := '[' + Result + ']'
        else if Length(Items) = 1 then
          Result := '(' + Result + ',)'
        else
          Result := '(' + Result + ')';
      end;
    pvDict:
      begin
        Result := '{';
        for J := 0 to Length(Items) div 2 - 1 do
        begin
          if J > 0 then
            Result := Result + ', ';
          Result := Result + Items[2 * J].Repr + ': ' +
            Items[2 * J + 1].Repr;
        end;
        Result := Result + '}';
      end;
    pvObject:
      Result := Obj.Repr;
  else
    Result := RefEngine(Self).TextOf(Self, True);
  end;
end;

function TPyValue.ToStr: string;
begin
  case Kind of
    pvStr:
      Result := S;
    pvObject:
      Result := Obj.ToString;
    pvRef:
      Result := RefEngine(Self).TextOf(Self, False);
  else
    Result := Repr;
  end;
end;

function TPyValue.Attr(const Name: string): TPyValue;
begin
  if Kind = pvObject then
  begin
    if not Obj.GetAttr(Name, Result) then
      raise EPyAttributeError.CreateFmt('''%s'' object has no attribute ''%s''',
        [TypeName, Name]);
  end
  else
    Result := RefEngine(Self).GetAttr(Self, Name);
end;

procedure TPyValue.SetAttr(const Name: string; const V: TPyValue);
begin
  RefEngine(Self).SetAttr(Self, Name, V);
end;

function TPyValue.Callable: Boolean;
begin
  Result := (Kind = pvRef) and RefEngine(Self).IsCallable(Self);
end;

function TPyValue.Call(const Args: array of TPyValue): TPyValue;
begin
  Result := RefEngine(Self).CallValue(Self, Args, [], []);
end;

function TPyValue.CallKw(const Args: array of TPyValue;
  const KwNames: array of string; const KwValues: array of TPyValue): TPyValue;
begin
  Result := RefEngine(Self).CallValue(Self, Args, KwNames, KwValues);
end;

function TPyValue.CallMethod(const Name: string;
  const Args: array of TPyValue): TPyValue;
var
  M: TPyValue;
begin
  M := RefEngine(Self).GetAttr(Self, Name);
  Result := M.Call(Args);
end;

function TPyValue.Subscript(const Key: TPyValue): TPyValue;
begin
  Result := RefEngine(Self).Subscript(Self, Key);
end;

function TPyValue.ToList: TPyValue;
begin
  case Kind of
    pvList, pvTuple:
      begin
        Result := Self;
        Result.Kind := pvList;
      end;
    pvRef:
      Result := RefEngine(Self).Builtin('list').Call([Self]);
  else
    raise EPyTypeError.CreateFmt('''%s'' object is not iterable', [TypeName]);
  end;
end;

function TPyValue.IsSlice(Len: Int64; out Start, Stop, Step: Int64): Boolean;
var
  R: TPyValue;
begin
  Start := 0;
  Stop := 0;
  Step := 0;
  Result := (Kind = pvRef) and (TypeName = 'slice');
  if Result then
  begin
    R := CallMethod('indices', [Len]);
    Start := R.Items[0].AsInt;
    Stop := R.Items[1].AsInt;
    Step := R.Items[2].AsInt;
  end;
end;

{ ---- EPythonError ---- }

function EPythonError.PyName: string;
begin
  Result := TypeName;
end;

{ ---- TPyArgs ---- }

constructor TPyArgs.Create(AEngine: TPyEngine; const AName: string);
begin
  inherited Create;
  FEngine := AEngine;
  FName := AName;
end;

function TPyArgs.GetArg(I: Integer): TPyValue;
begin
  if I < Length(Items) then
    Result := Items[I]
  else
    Result := PyMissing;
end;

function TPyArgs.Count: Integer;
begin
  Result := Length(Items);
end;

procedure TPyArgs.CheckCount(Min, Max: Integer);
begin
  if KwNames <> nil then
    raise EPyTypeError.CreateFmt('%s() takes no keyword arguments', [FName]);
  if (Length(Items) >= Min) and (Length(Items) <= Max) then
    Exit;
  if Min = Max then
    raise EPyTypeError.CreateFmt('%s() takes %d arguments (%d given)',
      [FName, Min, Length(Items)]);
  raise EPyTypeError.CreateFmt('%s() takes %d to %d arguments (%d given)',
    [FName, Min, Max, Length(Items)]);
end;

procedure TPyArgs.Bind(const Names: array of string; Required: Integer);
var
  Params: TStringArray;
  Places: TPyValueArray;
  I, J, Positional: Integer;
begin
  Params := nil;
  Positional := -1;
  for I := 0 to High(Names) do
    if Names[I] = '*' then
      Positional := Length(Params)
    else
    begin
      SetLength(Params, Length(Params) + 1);
      Params[High(Params)] := Names[I];
    end;
  if Positional < 0 then
    Positional := Length(Params);
  if Length(Items) > Positional then
    raise EPyTypeError.CreateFmt(
      '%s() takes at most %d positional arguments (%d given)',
      [FName, Positional, Length(Items)]);
  Places := nil;
  SetLength(Places, Length(Params));
  for I := 0 to High(Items) do
    Places[I] := Items[I];
  for I := 0 to High(KwNames) do
  begin
    J := High(Params);
    while (J >= 0) and (Params[J] <> KwNames[I]) do
      Dec(J);
    if J < 0 then
      raise EPyTypeError.CreateFmt(
        '%s() got an unexpected keyword argument ''%s''',
        [FName, KwNames[I]]);
    if not Places[J].IsMissing then
      raise EPyTypeError.CreateFmt(
        '%s() got multiple values for argument ''%s''',
        [FName, KwNames[I]]);
    Places[J] := KwValues[I];
  end;
  for I := 0 to Required - 1 do
    if Places[I].IsMissing then
      raise EPyTypeError.CreateFmt(
        '%s() missing required argument ''%s'' (pos %d)',
        [FName, Params[I], I + 1]);
  Items := Places;
  KwNames := nil;
  KwValues := nil;
end;

function TPyArgs.Has(I: Integer): Boolean;
begin
  Result := (I < Length(Items)) and
    not (Items[I].Kind in [pvMissing, pvNone]);
end;

procedure TPyArgs.WrongType(I: Integer; const Wanted: string);
begin
  raise EPyTypeError.CreateFmt('%s() argument %d must be %s, not %s',
    [FName, I + 1, Wanted, Items[I].TypeName]);
end;

function TPyArgs.Int(I: Integer; Default: Int64): Int64;
begin
  if (I >= Length(Items)) or Items[I].IsMissing then
    Exit(Default);
  if not (Items[I].Kind in [pvInt, pvBool, pvBigInt]) then
    WrongType(I, 'int');
  Result := Items[I].AsInt;
end;

function TPyArgs.Float(I: Integer; Default: Double): Double;
begin
  if (I >= Length(Items)) or Items[I].IsMissing then
    Exit(Default);
  if not (Items[I].Kind in [pvInt, pvBool, pvBigInt, pvFloat]) then
    WrongType(I, 'float');
  Result := Items[I].AsFloat;
end;

function TPyArgs.Str(I: Integer; const Default: string): string;
begin
  if (I >= Length(Items)) or Items[I].IsMissing then
    Exit(Default);
  if Items[I].Kind <> pvStr then
    WrongType(I, 'str');
  Result := Items[I].S;
end;

function TPyArgs.Bool(I: Integer; Default: Boolean): Boolean;
begin
  if (I >= Length(Items)) or Items[I].IsMissing then
    Exit(Default);
  Result := Items[I].AsBool;
end;

function TPyArgs.Obj(I: Integer; Cls: TClass): TPyObject;
begin
  if (I >= Length(Items)) or Items[I].IsMissing then
    Exit(nil);
  if (Items[I].Kind <> pvObject) or not (Items[I].Obj is Cls) then
    WrongType(I, TPyObjectClass(Cls).PyName);
  Result := Items[I].Obj;
end;

{ ---- TPyClass ---- }

procedure TPyClass.Methods(const Names: array of string);
var
  I, N: Integer;
begin
  N := Length(FMethods);
  SetLength(FMethods, N + Length(Names));
  for I := 0 to High(Names) do
    FMethods[N + I] := Names[I];
end;

procedure TPyClass.StaticFunc(const AName: string; F: TPyFunc);
begin
  SetLength(FStaticNames, Length(FStaticNames) + 1);
  SetLength(FStaticFuncs, Length(FStaticNames));
  FStaticNames[High(FStaticNames)] := AName;
  FStaticFuncs[High(FStaticFuncs)] := F;
end;

procedure TPyClass.Value(const AName: string; const V: TPyValue);
begin
  SetLength(FValueNames, Length(FValueNames) + 1);
  SetLength(FValues, Length(FValueNames));
  FValueNames[High(FValueNames)] := AName;
  FValues[High(FValues)] := V;
end;

{ ---- TPyObject ---- }

class function TPyObject.PyName: string;
begin
  Result := ClassName;
  if (Length(Result) > 1) and (Result[1] = 'T') then
    Delete(Result, 1, 1);
end;

class procedure TPyObject.PyDefine(C: TPyClass);
begin
  C.CanCreate := False;
end;

class function TPyObject.PyNew(A: TPyArgs): TPyObject;
begin
  raise EPyTypeError.CreateFmt('cannot create ''%s'' instances', [A.Name]);
  Result := nil;
end;

function TPyObject.Method(A: TPyArgs): TPyValue;
begin
  raise EPyNotImplementedError.CreateFmt('%s.%s()', [PyName, A.Name]);
  Result := PyNone;
end;

function TPyObject.GetAttr(const Name: string; out V: TPyValue): Boolean;
begin
  V := PyMissing;
  Result := False;
end;

function TPyObject.SetAttr(const Name: string; const V: TPyValue): Boolean;
begin
  Result := False;
end;

function TPyObject.Call(A: TPyArgs): TPyValue;
begin
  raise EPyTypeError.CreateFmt('''%s'' object is not callable', [PyName]);
  Result := PyNone;
end;

function TPyObject.Repr: string;
begin
  Result := '<' + PyName + ' object>';
end;

function TPyObject.ToString: ansistring;
begin
  Result := Repr;
end;

function TPyObject.Unary(Op: TPyOp; out R: TPyValue): Boolean;
begin
  R := PyMissing;
  Result := False;
end;

function TPyObject.Binary(Op: TPyOp; const Other: TPyValue;
  Reversed: Boolean; out R: TPyValue): Boolean;
begin
  R := PyMissing;
  { the same object, if the class does not know better }
  Result := Op = opEq;
  if Result then
    R := (Other.Kind = pvObject) and (Other.Obj = Self);
end;

function TPyObject.GetItem(const Key: TPyValue; out R: TPyValue): Boolean;
begin
  R := PyMissing;
  Result := False;
end;

function TPyObject.SetItem(const Key, V: TPyValue): Boolean;
begin
  Result := False;
end;

function TPyObject.DelItem(const Key: TPyValue): Boolean;
begin
  Result := False;
end;

function TPyObject.Iter: TPyValue;
begin
  Result := PyObj(Self);
end;

function TPyObject.Next(out R: TPyValue): Boolean;
begin
  R := PyMissing;
  Result := False;
end;

{ ---- TPyModule ---- }

procedure TPyModule.Func(const AName: string; F: TPyFunc);
begin
  Value(AName, FEngine.NewFunction(FEngine.AddFunc(AName, F, nil), AName));
end;

procedure TPyModule.Func(const AName: string; F: TPyMethod);
begin
  Value(AName, FEngine.NewFunction(FEngine.AddFunc(AName, nil, F), AName));
end;

procedure TPyModule.Value(const AName: string; const V: TPyValue);
begin
  FEngine.SetAttr(FModule, AName, V);
end;

function TPyModule.AddClass(C: TPyObjectClass): TPyValue;
begin
  Result := FEngine.ClassValue(FEngine.ClassId(C));
  Value(C.PyName, Result);
end;

function TPyModule.Error(const AName: string; const Base: TPyValue;
  PascalClass: ExceptClass): TPyValue;
var
  Bases: TPyValue;
begin
  Bases := PyTuple([Base]);
  Result := FEngine.Builtin('type').Call([AName, Bases, PyDict([])]);
  Value(AName, Result);
  if PascalClass <> nil then
    FEngine.MapError(PascalClass, Result);
end;

procedure TPyModule.Source(const Text: string);
begin
  FEngine.Run(Text, '<' + FName + '>', rmExec, FModule);
end;

{ ---- TPyEngine ---- }

constructor TPyEngine.Create;
begin
  inherited Create;
  FModules := TList.Create;
  FClasses := TList.Create;
end;

destructor TPyEngine.Destroy;
begin
  Clear;
  FModules.Free;
  FClasses.Free;
  inherited Destroy;
end;

procedure TPyEngine.Clear;
var
  I: Integer;
begin
  if FModules <> nil then
  begin
    for I := 0 to FModules.Count - 1 do
      TObject(FModules[I]).Free;
    FModules.Clear;
  end;
  if FClasses <> nil then
  begin
    for I := 0 to FClasses.Count - 1 do
      TObject(FClasses[I]).Free;
    FClasses.Clear;
  end;
  FClassTypes := nil;
  FClassValues := nil;
  FErrorClasses := nil;
  FErrorTypes := nil;
  FErrorHooks := nil;
end;

function TPyEngine.GetVar(const Name: string): TPyValue;
begin
  Result := GetAttr(MainModule, Name);
end;

procedure TPyEngine.SetVar(const Name: string; const V: TPyValue);
begin
  SetAttr(MainModule, Name, V);
end;

function TPyEngine.HasVar(const Name: string): Boolean;
var
  M: TPyValue;
begin
  M := MainModule;
  Result := Builtin('hasattr').Call([M, Name]).AsBool;
end;

procedure TPyEngine.SetSearchPath(const V: TStringArray);
begin
  FSearchPath := Copy(V);
  PathChanged;
end;

procedure TPyEngine.Exec(const Source: string; const FileName: string);
begin
  Run(Source, FileName, rmExec, PyMissing);
end;

procedure TPyEngine.ExecFile(const Path: string);
var
  F: TFileStream;
  Text: string;
begin
  Text := '';
  F := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Text, F.Size);
    if Text <> '' then
      F.ReadBuffer(Text[1], Length(Text));
  finally
    F.Free;
  end;
  Exec(Text, Path);
end;

function TPyEngine.Eval(const Expression: string): TPyValue;
begin
  { spaces in front would be an indentation }
  Result := Run(TrimLeft(Expression), '<string>', rmEval, PyMissing);
end;

function TPyEngine.Call(const Name: string;
  const Args: array of TPyValue): TPyValue;
var
  F: TPyValue;
begin
  if HasVar(Name) then
    F := GetVar(Name)
  else
    F := Builtin(Name);
  if F.Kind <> pvRef then
    raise EPyTypeError.CreateFmt('''%s'' object is not callable',
      [F.TypeName]);
  Result := CallValue(F, Args, [], []);
end;

function TPyEngine.Import(const Name: string): TPyValue;
var
  Names: TPyValue;
begin
  { with a name to import from it, the result is the inner module of a
    name with dots }
  Names := PyTuple(['*']);
  Result := Builtin('__import__').Call([Name, PyNone, PyNone, Names]);
end;

function TPyEngine.Module(const Name: string): TPyModule;
var
  I: Integer;
begin
  for I := 0 to FModules.Count - 1 do
    if TPyModule(FModules[I]).Name = Name then
      Exit(TPyModule(FModules[I]));
  Result := TPyModule.Create;
  FModules.Add(Result);
  Result.FEngine := Self;
  Result.FName := Name;
  Result.FModule := NewModule(Name);
end;

procedure TPyEngine.Func(const Name: string; F: TPyFunc);
begin
  SetVar(Name, NewFunction(AddFunc(Name, F, nil), Name));
end;

procedure TPyEngine.Func(const Name: string; F: TPyMethod);
begin
  SetVar(Name, NewFunction(AddFunc(Name, nil, F), Name));
end;

function TPyEngine.AddFunc(const Name: string; F: TPyFunc;
  M: TPyMethod): Integer;
begin
  Result := FFuncCount;
  if Result >= Length(FFuncNames) then
  begin
    SetLength(FFuncNames, 2 * Result + 32);
    SetLength(FFuncs, Length(FFuncNames));
    SetLength(FFuncMethods, Length(FFuncNames));
  end;
  FFuncNames[Result] := Name;
  FFuncs[Result] := F;
  FFuncMethods[Result] := M;
  Inc(FFuncCount);
end;

function TPyEngine.CallFunc(Id: Integer; Self_: TPyObject; const Args,
  KwValues: TPyValueArray; const KwNames: TStringArray): TPyValue;
var
  A: TPyArgs;
begin
  if Id < 0 then
    A := TPyArgs.Create(Self, Self_.PyName)
  else
    A := TPyArgs.Create(Self, FFuncNames[Id]);
  try
    A.Items := Args;
    A.KwNames := KwNames;
    A.KwValues := KwValues;
    if Id < 0 then
      Result := Self_.Call(A)
    else if Self_ <> nil then
      Result := Self_.Method(A)
    else if Assigned(FFuncs[Id]) then
      Result := FFuncs[Id](A)
    else
      Result := FFuncMethods[Id](A);
  finally
    A.Free;
  end;
end;

function TPyEngine.CreateObject(Id: Integer; const Args,
  KwValues: TPyValueArray; const KwNames: TStringArray): TPyObject;
var
  A: TPyArgs;
begin
  A := TPyArgs.Create(Self, FClassTypes[Id].PyName);
  try
    A.Items := Args;
    A.KwNames := KwNames;
    A.KwValues := KwValues;
    Result := FClassTypes[Id].PyNew(A);
  finally
    A.Free;
  end;
end;

function TPyEngine.ClassId(C: TPyObjectClass): Integer;
var
  D: TPyClass;
  V: TPyValue;
begin
  for Result := 0 to High(FClassTypes) do
    if FClassTypes[Result] = C then
      Exit;
  Result := Length(FClassTypes);
  D := TPyClass.Create;
  FClasses.Add(D);
  D.Name := C.PyName;
  C.PyDefine(D);
  { PyDefine can have made other classes known }
  Result := Length(FClassTypes);
  SetLength(FClassTypes, Result + 1);
  SetLength(FClassValues, Result + 1);
  FClassTypes[Result] := C;
  V := NewClass(Result, D);
  FClassValues[Result] := V;
end;

function TPyEngine.ClassValue(Id: Integer): TPyValue;
begin
  Result := FClassValues[Id];
end;

procedure TPyEngine.MapError(C: ExceptClass; const T: TPyValue);
begin
  SetLength(FErrorClasses, Length(FErrorClasses) + 1);
  SetLength(FErrorTypes, Length(FErrorClasses));
  FErrorClasses[High(FErrorClasses)] := C;
  FErrorTypes[High(FErrorTypes)] := T;
end;

procedure TPyEngine.AddErrorHook(Hook: TPyErrorHook);
begin
  SetLength(FErrorHooks, Length(FErrorHooks) + 1);
  FErrorHooks[High(FErrorHooks)] := Hook;
end;

{ an exception of a built-in class; False when the interpreter lacks it }
function TPyEngine.BuiltinError(const Name: string;
  const Args: array of TPyValue; out Exc: TPyValue): Boolean;
var
  T: TPyValue;
begin
  Exc := PyMissing;
  try
    T := Builtin(Name);
  except
    on E: EPythonError do
      Exit(False);
  end;
  Exc := T.Call(Args);
  Result := True;
end;

function TPyEngine.ErrorValue(E: Exception): TPyValue;
var
  C: TClass;
  I: Integer;
  OsErr: EPyOSError;
  Name, Text: string;
begin
  if (E is EPythonError) and (EPythonError(E).Exc.Kind = pvRef) and
    ((EPythonError(E).Exc.Ref as IPyRef).Engine = Self) then
    Exit(EPythonError(E).Exc);
  for I := 0 to High(FErrorHooks) do
    if FErrorHooks[I](Self, E, Result) then
      Exit;
  Text := E.Message;
  C := E.ClassType;
  while C <> nil do
  begin
    for I := High(FErrorClasses) downto 0 do
      if FErrorClasses[I] = C then
        Exit(FErrorTypes[I].Call([Text]));
    C := C.ClassParent;
  end;
  if E is EPyOSError then
  begin
    OsErr := EPyOSError(E);
    if OsErr.HasErrno then
      BuiltinError('OSError', [OsErr.Errno, OsErr.StrError], Result)
    else
      BuiltinError('OSError', [Text], Result);
    Exit;
  end;
  if E is EPyError then
  begin
    if BuiltinError(EPyError(E).PyName, [Text], Result) then
      Exit;
    { a class that this interpreter does not have }
    if E is EPyValueError then
      Name := 'ValueError'
    else if E is EPyLookupError then
      Name := 'LookupError'
    else if E is EPyArithmeticError then
      Name := 'ArithmeticError'
    else
    begin
      Name := 'RuntimeError';
      Text := EPyError(E).PyName + ': ' + Text;
    end;
  end
  else if (E is EDivByZero) or (E is EZeroDivide) then
    Name := 'ZeroDivisionError'
  else if (E is EIntOverflow) or (E is EOverflow) or (E is ERangeError) then
    Name := 'OverflowError'
  else if (E is EConvertError) or (E is EInvalidOp) then
    Name := 'ValueError'
  else if E is EOutOfMemory then
    Name := 'MemoryError'
  else if (E is EInOutError) or (E is EStreamError) or (E is EOSError) then
    Name := 'OSError'
  else
  begin
    Name := 'RuntimeError';
    Text := E.ClassName + ': ' + Text;
  end;
  BuiltinError(Name, [Text], Result);
end;

procedure TPyEngine.Output(const Text: string; ToStdErr: Boolean);
begin
  if ToStdErr then
  begin
    if Assigned(FOnErrorOutput) then
      FOnErrorOutput(Text)
    else
      System.Write(ErrOutput, Text);
  end
  else if Assigned(FOnOutput) then
    FOnOutput(Text)
  else
    System.Write(System.Output, Text);
end;

function TPyEngine.Input(out Line: string): Boolean;
begin
  if Assigned(FOnInput) then
    Exit(FOnInput(Line));
  Line := '';
  Flush(System.Output);
  Result := not EOF(System.Input);
  if Result then
    ReadLn(System.Input, Line);
end;

{ The program decides with SearchPath what Python may read. sys.path does
  not, because Python code can change it. }
function TPyEngine.PathKind(const Path: string): Integer;
var
  I: Integer;
  Dir, P: string;
  Allowed: Boolean;
begin
  P := StringReplace(Path, '\', '/', [rfReplaceAll]);
  if Pos('/../', '/' + P + '/') > 0 then
    Exit(0);
  Allowed := False;
  for I := 0 to High(FSearchPath) do
  begin
    Dir := StringReplace(FSearchPath[I], '\', '/', [rfReplaceAll]);
    if (Dir = '') or (Dir[Length(Dir)] <> '/') then
      Dir := Dir + '/';
    if Dir = '/' then
      { the current directory, not the root }
      Allowed := Allowed or ((P <> '') and (P[1] <> '/') and
        (Pos(':', P) = 0))
    else
      Allowed := Allowed or (Copy(P, 1, Length(Dir)) = Dir);
  end;
  if not Allowed then
    Exit(0);
  if DirectoryExists(Path) then
    Result := 1
  else if FileExists(Path) then
    Result := 2
  else
    Result := 0;
end;

function TPyEngine.LoadFile(const Path: string): RawByteString;
var
  F: TFileStream;
begin
  Result := '';
  if PathKind(Path) <> 2 then
    raise PyErrors.PyOSError(PY_ENOENT);
  F := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    if Result <> '' then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

end.
