unit PyLibDecimal;

{ PyLibDecimal - the unit DecimalX as the module decimal of an embedded
  Python.

  Own infrastructure of this library (MIT), no port of a Python module.

    Py := TMicroPyEngine.Create;
    PyLibDecimal.Install(Py);
    Py.Exec('from decimal import Decimal; print(Decimal("0.1") + 2)');

  It works with every TPyEngine. What Python code gets is the module decimal
  of CPython 3.12 as its Lib/_pydecimal.py has it, with these differences:
  - Python code has a current context of its own for each engine, for all
    threads together; the one of the Pascal program (DecimalX.GetContext)
    is left alone.
  - An object of a class derived from Decimal cannot be an operand of
    another Decimal: write Decimal(...) for that.
  - math.floor, math.ceil and math.trunc go through a float; use
    to_integral_value. round() works, as Install gives Python one that
    knows Decimal.
  - There is no Fraction to compare with.

  A TPyValue with a TDecimal in it, to give to Python, is made by PyDecimal,
  and AsDecimal takes it out of one. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyEngine, DecimalX;

{ makes the module decimal }
procedure Install(Py: TPyEngine);

{ a Decimal of Python; Install must have been called for Py }
function PyDecimal(Py: TPyEngine; const D: TDecimal): TPyValue;
{ the number in a Decimal or an int; EPyTypeError for another value }
function AsDecimal(const V: TPyValue): TDecimal;

implementation

uses
  PyErrors, BigNum;

type
  TContextObject = class;

  { what belongs to the module of one engine }
  TStateObject = class(TPyObject)
  private
    FEngine: TPyEngine;
    { the current context and the one that new ones are copies of }
    FCurrent, FDefault: TPyValue;
    FTuple: TPyValue;
    FSignals: array[TDecimalSignal] of TPyValue;
    { makes the context of Python the one of the unit; the result is for
      Leave }
    function Enter: TDecimalContext;
    procedure Leave(Old: TDecimalContext);
    function MakeContext(C: TDecimalContext): TPyValue;
    procedure SetCurrent(const V: TPyValue);
  public
    destructor Destroy; override;
    function GetContext(A: TPyArgs): TPyValue;
    function SetContext(A: TPyArgs): TPyValue;
    function LocalContext(A: TPyArgs): TPyValue;
  end;

  TDecimalObject = class(TPyObject)
  private
    FState: TStateObject;
    FValue: TDecimal;
    { an operation of two numbers; False for a type that it does not take }
    function Compute(Op: TPyOp; const Other: TPyValue; Reversed: Boolean;
      out R: TPyValue): Boolean;
  public
    class function PyName: string; override;
    class procedure PyDefine(C: TPyClass); override;
    class function PyNew(A: TPyArgs): TPyObject; override;
    function Method(A: TPyArgs): TPyValue; override;
    function GetAttr(const Name: string; out V: TPyValue): Boolean; override;
    function Repr: string; override;
    function ToString: ansistring; override;
    function Unary(Op: TPyOp; out R: TPyValue): Boolean; override;
    function Binary(Op: TPyOp; const Other: TPyValue; Reversed: Boolean;
      out R: TPyValue): Boolean; override;
  end;

  TContextObject = class(TPyObject)
  private
    FState: TStateObject;
    FContext: TDecimalContext;
    { the template contexts are copied when they become the current one }
    FTemplate: Boolean;
    procedure Change(A: TPyArgs; First: Integer);
  public
    destructor Destroy; override;
    class function PyName: string; override;
    class procedure PyDefine(C: TPyClass); override;
    class function PyNew(A: TPyArgs): TPyObject; override;
    function Method(A: TPyArgs): TPyValue; override;
    function GetAttr(const Name: string; out V: TPyValue): Boolean; override;
    function SetAttr(const Name: string; const V: TPyValue): Boolean;
      override;
    function Repr: string; override;
  end;

  { the flags or the traps of a context, which look like a dict }
  TSignalDict = class(TPyObject)
  private
    FContext: TContextObject;
    FContextValue: TPyValue;
    FTraps: Boolean;
    function GetSet: TDecimalSignals;
  public
    class function PyName: string; override;
    class procedure PyDefine(C: TPyClass); override;
    function Method(A: TPyArgs): TPyValue; override;
    function Unary(Op: TPyOp; out R: TPyValue): Boolean; override;
    function GetItem(const Key: TPyValue; out R: TPyValue): Boolean;
      override;
    function SetItem(const Key, V: TPyValue): Boolean; override;
    function Iter: TPyValue; override;
    function Repr: string; override;
  end;

  { what localcontext() gives }
  TContextManager = class(TPyObject)
  private
    FState: TStateObject;
    FNew, FSaved: TPyValue;
  public
    class procedure PyDefine(C: TPyClass); override;
    function Method(A: TPyArgs): TPyValue; override;
  end;

const
  cSource =
    'import builtins'#10 +
    'from collections import namedtuple'#10 +
    'DecimalTuple = namedtuple("DecimalTuple", ' +
    '("sign", "digits", "exponent"))'#10 +
    'class DecimalException(ArithmeticError): pass'#10 +
    'class Clamped(DecimalException): pass'#10 +
    'class InvalidOperation(DecimalException): pass'#10 +
    'class DivisionByZero(DecimalException, ZeroDivisionError): pass'#10 +
    'class Inexact(DecimalException): pass'#10 +
    'class Rounded(DecimalException): pass'#10 +
    'class Subnormal(DecimalException): pass'#10 +
    'class Overflow(Inexact, Rounded): pass'#10 +
    'class Underflow(Inexact, Rounded, Subnormal): pass'#10 +
    'class FloatOperation(DecimalException, TypeError): pass'#10;
  { behind the class Decimal }
  cRound =
    '_round = builtins.round'#10 +
    'def round(number, ndigits=None):'#10 +
    '    if isinstance(number, Decimal):'#10 +
    '        if ndigits is None: return number.__round__()'#10 +
    '        return number.__round__(ndigits)'#10 +
    '    if ndigits is None: return _round(number)'#10 +
    '    return _round(number, ndigits)'#10 +
    'builtins.round = round'#10 +
    'del round'#10;

  { methods of a Decimal and of a context, by their operands }
  cUnary: array[0..30] of string = ('canonical', 'copy_abs', 'copy_negate',
    'exp', 'is_canonical', 'is_finite', 'is_infinite', 'is_nan',
    'is_normal', 'is_qnan', 'is_signed', 'is_snan', 'is_subnormal',
    'is_zero', 'ln', 'log10', 'logb', 'logical_invert', 'next_minus',
    'next_plus', 'normalize', 'number_class', 'radix', 'sqrt',
    'to_eng_string', 'to_integral', 'to_integral_exact',
    'to_integral_value', 'adjusted', 'conjugate', 'as_tuple');
  cBinary: array[0..18] of string = ('compare', 'compare_signal',
    'compare_total', 'compare_total_mag', 'copy_sign', 'logical_and',
    'logical_or', 'logical_xor', 'max', 'max_mag', 'min', 'min_mag',
    'next_toward', 'quantize', 'remainder_near', 'rotate', 'same_quantum',
    'scaleb', 'shift');

var
  { the engines that have the module }
  States: array of TStateObject;

function StateOf(Py: TPyEngine): TStateObject;
var
  I: Integer;
begin
  for I := 0 to High(States) do
    if States[I].FEngine = Py then
      Exit(States[I]);
  raise EPyRuntimeError.Create(
    'this Python engine has no module decimal: call PyLibDecimal.Install');
end;

function IsIn(const Name: string; const Names: array of string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    if Names[I] = Name then
      Exit(True);
  Result := False;
end;

{ ---- values ---- }

function MakeDecimal(State: TStateObject; const D: TDecimal): TPyValue;
var
  O: TDecimalObject;
begin
  O := TDecimalObject.Create;
  O.FState := State;
  O.FValue := D;
  Result := PyEngine.PyObj(O);
end;

function PyDecimal(Py: TPyEngine; const D: TDecimal): TPyValue;
begin
  Result := MakeDecimal(StateOf(Py), D);
end;

{ a Decimal or an int; False for anything else }
function ToDecimal(const V: TPyValue; out D: TDecimal): Boolean;
begin
  Result := True;
  case V.Kind of
    pvInt, pvBool:
      D := DecimalX.Decimal(V.I);
    pvBigInt:
      D := DecimalX.DecimalFromBig(BigNum.BigFromString(V.S));
  else
    Result := (V.Kind = pvObject) and (V.Obj is TDecimalObject);
    if Result then
      D := TDecimalObject(V.Obj).FValue
    else
      D := DecimalX.Decimal(0);
  end;
end;

function AsDecimal(const V: TPyValue): TDecimal;
begin
  if not ToDecimal(V, Result) then
    raise EPyTypeError.CreateFmt('Unable to convert %s to Decimal',
      [V.Repr]);
end;

function BigValue(const V: TBigNum): TPyValue;
begin
  Result := PyEngine.PyIntText(BigNum.BigToString(V));
end;

{ the context in argument I, or nil }
function ContextArg(A: TPyArgs; I: Integer): TDecimalContext;
begin
  if not A.Has(I) then
    Exit(nil);
  if (A[I].Kind <> pvObject) or not (A[I].Obj is TContextObject) then
    raise EPyTypeError.Create('optional argument must be a context');
  Result := TContextObject(A[I].Obj).FContext;
end;

{ the methods without another operand; Rounding is '' for the one of the
  context }
function DoUnary(State: TStateObject; const Name: string; const D: TDecimal;
  const Rounding: string; Ctx: TDecimalContext): TPyValue;
var
  R: TDecimal;
  T: TDecimalTuple;
  Digits, Exponent: TPyValue;
  I: Integer;
begin
  case Name of
    'is_canonical': Exit(D.IsCanonical);
    'is_finite': Exit(D.IsFinite);
    'is_infinite': Exit(D.IsInfinite);
    'is_nan': Exit(D.IsNaN);
    'is_normal': Exit(D.IsNormal(Ctx));
    'is_qnan': Exit(D.IsQNaN);
    'is_signed': Exit(D.IsSigned);
    'is_snan': Exit(D.IsSNaN);
    'is_subnormal': Exit(D.IsSubnormal(Ctx));
    'is_zero': Exit(D.IsZero);
    'adjusted': Exit(D.Adjusted);
    'number_class': Exit(D.NumberClass(Ctx));
    'to_eng_string': Exit(D.ToEngString(Ctx));
    'as_tuple':
      begin
        T := D.AsTuple;
        Digits := PyEngine.PyTuple([]);
        SetLength(Digits.Items, Length(T.Digits));
        for I := 0 to High(T.Digits) do
          Digits.Items[I] := T.Digits[I];
        if T.ExpMarker = #0 then
          Exponent := T.Exponent
        else
          Exponent := string(T.ExpMarker);
        Exit(State.FTuple.Call([T.Sign, Digits, Exponent]));
      end;
    'canonical': R := D.Canonical;
    'conjugate': R := D.Conjugate;
    'copy_abs': R := D.CopyAbs;
    'copy_negate': R := D.CopyNegate;
    'exp': R := D.Exp(Ctx);
    'ln': R := D.Ln(Ctx);
    'log10': R := D.Log10(Ctx);
    'logb': R := D.Logb(Ctx);
    'logical_invert': R := D.LogicalInvert(Ctx);
    'next_minus': R := D.NextMinus(Ctx);
    'next_plus': R := D.NextPlus(Ctx);
    'normalize': R := D.Normalize(Ctx);
    'radix': R := D.Radix;
    'sqrt': R := D.Sqrt(Ctx);
    'to_integral_exact':
      if Rounding = '' then
        R := D.ToIntegralExact(Ctx)
      else
        R := D.ToIntegralExact(DecimalX.RoundingFromName(Rounding), Ctx);
  else
    { to_integral and to_integral_value }
    if Rounding = '' then
      R := D.ToIntegralValue(Ctx)
    else
      R := D.ToIntegralValue(DecimalX.RoundingFromName(Rounding), Ctx);
  end;
  Result := MakeDecimal(State, R);
end;

function DoBinary(State: TStateObject; const Name: string;
  const D, Other: TDecimal; const Rounding: string;
  Ctx: TDecimalContext): TPyValue;
var
  R: TDecimal;
begin
  case Name of
    'same_quantum': Exit(D.SameQuantum(Other));
    'compare': R := D.Compare(Other, Ctx);
    'compare_signal': R := D.CompareSignal(Other, Ctx);
    'compare_total': R := D.CompareTotal(Other);
    'compare_total_mag': R := D.CompareTotalMag(Other);
    'copy_sign': R := D.CopySign(Other);
    'logical_and': R := D.LogicalAnd(Other, Ctx);
    'logical_or': R := D.LogicalOr(Other, Ctx);
    'logical_xor': R := D.LogicalXor(Other, Ctx);
    'max': R := D.Max(Other, Ctx);
    'max_mag': R := D.MaxMag(Other, Ctx);
    'min': R := D.Min(Other, Ctx);
    'min_mag': R := D.MinMag(Other, Ctx);
    'next_toward': R := D.NextToward(Other, Ctx);
    'remainder_near': R := D.RemainderNear(Other, Ctx);
    'rotate': R := D.Rotate(Other, Ctx);
    'scaleb': R := D.ScaleB(Other, Ctx);
    'shift': R := D.Shift(Other, Ctx);
  else
    { quantize }
    if Rounding = '' then
      R := D.Quantize(Other, Ctx)
    else
      R := D.Quantize(Other, DecimalX.RoundingFromName(Rounding), Ctx);
  end;
  Result := MakeDecimal(State, R);
end;

{ ---- TStateObject ---- }

destructor TStateObject.Destroy;
var
  I: Integer;
begin
  for I := High(States) downto 0 do
    if States[I] = Self then
      Delete(States, I, 1);
  inherited Destroy;
end;

function TStateObject.Enter: TDecimalContext;
begin
  Result := DecimalX.GetContext;
  DecimalX.SetContext(TContextObject(FCurrent.Obj).FContext);
end;

procedure TStateObject.Leave(Old: TDecimalContext);
begin
  DecimalX.SetContext(Old);
end;

{ the object for a context, which it frees at its end }
function TStateObject.MakeContext(C: TDecimalContext): TPyValue;
var
  O: TContextObject;
begin
  O := TContextObject.Create;
  O.FState := Self;
  O.FContext := C;
  Result := PyEngine.PyObj(O);
end;

procedure TStateObject.SetCurrent(const V: TPyValue);
var
  C: TDecimalContext;
begin
  if (V.Kind <> pvObject) or not (V.Obj is TContextObject) then
    raise EPyTypeError.Create('optional argument must be a context');
  FCurrent := V;
  if TContextObject(V.Obj).FTemplate then
  begin
    { calculations must not change a template }
    C := TContextObject(V.Obj).FContext.Copy;
    C.ClearFlags;
    FCurrent := MakeContext(C);
  end;
end;

function TStateObject.GetContext(A: TPyArgs): TPyValue;
begin
  A.CheckCount(0, 0);
  Result := FCurrent;
end;

function TStateObject.SetContext(A: TPyArgs): TPyValue;
begin
  A.CheckCount(1, 1);
  SetCurrent(A[0]);
  Result := PyEngine.PyNone;
end;

function TStateObject.LocalContext(A: TPyArgs): TPyValue;
var
  O: TContextManager;
  C: TDecimalContext;
begin
  A.Bind(['ctx', '*', 'prec', 'rounding', 'Emin', 'Emax', 'capitals',
    'clamp', 'flags', 'traps'], 0);
  C := ContextArg(A, 0);
  if C = nil then
    C := TContextObject(FCurrent.Obj).FContext;
  O := TContextManager.Create;
  Result := PyEngine.PyObj(O);
  O.FState := Self;
  O.FNew := MakeContext(C.Copy);
  TContextObject(O.FNew.Obj).Change(A, 1);
end;

class procedure TContextManager.PyDefine(C: TPyClass);
begin
  C.Methods(['__enter__', '__exit__']);
end;

function TContextManager.Method(A: TPyArgs): TPyValue;
begin
  if A.Name = '__enter__' then
  begin
    FSaved := FState.FCurrent;
    FState.FCurrent := FNew;
    Exit(FNew);
  end;
  FState.FCurrent := FSaved;
  Result := False;
end;

{ ---- TDecimalObject ---- }

class function TDecimalObject.PyName: string;
begin
  Result := 'Decimal';
end;

function FromFloat(A: TPyArgs): TPyValue;
var
  State: TStateObject;
  D: TDecimal;
begin
  A.CheckCount(1, 1);
  State := StateOf(A.Engine);
  if A[0].Kind = pvFloat then
    D := DecimalX.DecimalFromFloat(A[0].F)
  else if not (A[0].Kind in [pvInt, pvBool, pvBigInt]) or
    not ToDecimal(A[0], D) then
    raise EPyTypeError.Create('argument must be int or float.');
  Result := MakeDecimal(State, D);
end;

class procedure TDecimalObject.PyDefine(C: TPyClass);
begin
  C.CanCreate := True;
  C.Methods(cUnary);
  C.Methods(cBinary);
  C.Methods(['fma', 'as_integer_ratio', '__round__', '__format__',
    '__floor__', '__ceil__', '__trunc__']);
  C.StaticFunc('from_float', @FromFloat);
end;

{ Decimal((sign, digits, exponent)) }
function FromTuple(const V: TPyValue): TDecimal;
var
  Digits: array of Integer;
  I: Integer;
begin
  if V.Count <> 3 then
    raise EPyValueError.Create('Invalid tuple size in creation of Decimal ' +
      'from list or tuple.  The list or tuple should have exactly three ' +
      'elements.');
  if not (V.Items[0].Kind in [pvInt, pvBool]) or
    not (V.Items[0].I in [0, 1]) then
    raise EPyValueError.Create('Invalid sign.  The first value in the ' +
      'tuple should be an integer; either 0 for a positive number or 1 ' +
      'for a negative number.');
  Digits := nil;
  if V.Items[1].Kind in [pvTuple, pvList] then
  begin
    SetLength(Digits, V.Items[1].Count);
    for I := 0 to High(Digits) do
    begin
      { -1 is no digit either }
      Digits[I] := -1;
      if (V.Items[1].Items[I].Kind = pvInt) and
        (V.Items[1].Items[I].I in [0..9]) then
        Digits[I] := V.Items[1].Items[I].I;
    end;
  end;
  if V.Items[2].Kind = pvInt then
    Exit(DecimalX.DecimalFromTuple(V.Items[0].I, Digits, V.Items[2].I));
  if (V.Items[2].Kind = pvStr) and (Length(V.Items[2].S) = 1) then
    Exit(DecimalX.DecimalFromTuple(V.Items[0].I, Digits,
      V.Items[2].S[1]));
  raise EPyValueError.Create('The third value in the tuple must be an ' +
    'integer, or one of the strings ''F'', ''n'', ''N''.');
end;

class function TDecimalObject.PyNew(A: TPyArgs): TPyObject;
var
  State: TStateObject;
  Old, Ctx: TDecimalContext;
  D: TDecimal;
  O: TDecimalObject;
begin
  A.Bind(['value', 'context'], 0);
  State := StateOf(A.Engine);
  Old := State.Enter;
  try
    Ctx := ContextArg(A, 1);
    case A[0].Kind of
      pvMissing:
        D := DecimalX.Decimal(0);
      pvStr:
        D := DecimalX.Decimal(A[0].S, Ctx);
      pvFloat:
        D := DecimalX.DecimalFromFloatValue(A[0].F, Ctx);
      pvTuple, pvList:
        D := FromTuple(A[0]);
    else
      { what as_tuple gives }
      if (A[0].Kind = pvRef) and (A[0].TypeName = 'DecimalTuple') then
        D := FromTuple(A[0].ToList)
      else if not ToDecimal(A[0], D) then
        raise EPyTypeError.CreateFmt(
          'conversion from %s to Decimal is not supported',
          [A[0].TypeName]);
    end;
  finally
    State.Leave(Old);
  end;
  O := TDecimalObject.Create;
  O.FState := State;
  O.FValue := D;
  Result := O;
end;

function TDecimalObject.Method(A: TPyArgs): TPyValue;
var
  Old, Ctx: TDecimalContext;
  Other, Third: TDecimal;
  N, D: TBigNum;
begin
  Old := FState.Enter;
  try
    if IsIn(A.Name, cUnary) then
    begin
      if Pos('to_integral', A.Name) = 1 then
      begin
        A.Bind(['rounding', 'context'], 0);
        Ctx := ContextArg(A, 1);
        if A.Has(0) then
          Exit(DoUnary(FState, A.Name, FValue, A.Str(0), Ctx));
      end
      else
      begin
        A.Bind(['context'], 0);
        Ctx := ContextArg(A, 0);
      end;
      Exit(DoUnary(FState, A.Name, FValue, '', Ctx));
    end;
    if IsIn(A.Name, cBinary) then
    begin
      if A.Name = 'quantize' then
      begin
        A.Bind(['exp', 'rounding', 'context'], 1);
        Other := AsDecimal(A[0]);
        Ctx := ContextArg(A, 2);
        if A.Has(1) then
          Exit(DoBinary(FState, A.Name, FValue, Other, A.Str(1), Ctx));
      end
      else
      begin
        A.Bind(['other', 'context'], 1);
        Other := AsDecimal(A[0]);
        Ctx := ContextArg(A, 1);
      end;
      Exit(DoBinary(FState, A.Name, FValue, Other, '', Ctx));
    end;
    case A.Name of
      'fma':
        begin
          A.Bind(['other', 'third', 'context'], 2);
          Other := AsDecimal(A[0]);
          Third := AsDecimal(A[1]);
          Result := MakeDecimal(FState, FValue.Fma(Other, Third,
            ContextArg(A, 2)));
        end;
      'as_integer_ratio':
        begin
          FValue.AsIntegerRatio(N, D);
          Result := PyEngine.PyTuple([BigValue(N), BigValue(D)]);
        end;
      '__round__':
        begin
          A.CheckCount(0, 1);
          if A.Count = 1 then
            Result := MakeDecimal(FState, FValue.RoundTo(A.Int(0)))
          else
            Result := BigValue(FValue.RoundInt);
        end;
      '__floor__':
        Result := BigValue(FValue.Floor);
      '__ceil__':
        Result := BigValue(FValue.Ceil);
      '__trunc__':
        Result := BigValue(FValue.ToBigInt);
    else
      { __format__ }
      A.CheckCount(1, 1);
      Result := FValue.Format(A.Str(0));
    end;
  finally
    FState.Leave(Old);
  end;
end;

function TDecimalObject.GetAttr(const Name: string;
  out V: TPyValue): Boolean;
begin
  Result := True;
  case Name of
    'real':
      V := PyEngine.PyObj(Self);
    'imag':
      V := MakeDecimal(FState, DecimalX.Decimal(0));
  else
    Result := False;
  end;
end;

function TDecimalObject.Repr: string;
begin
  Result := 'Decimal(''' + ToString + ''')';
end;

function TDecimalObject.ToString: ansistring;
var
  Old: TDecimalContext;
begin
  Old := FState.Enter;
  try
    Result := FValue.ToString;
  finally
    FState.Leave(Old);
  end;
end;

function TDecimalObject.Unary(Op: TPyOp; out R: TPyValue): Boolean;
var
  Old: TDecimalContext;
begin
  Result := True;
  Old := FState.Enter;
  try
    case Op of
      opBool: R := FValue.IsTrue;
      opHash: R := FValue.Hash;
      opInt: R := BigValue(FValue.ToBigInt);
      opFloat: R := FValue.ToFloat;
      opNeg: R := MakeDecimal(FState, FValue.Neg);
      opPos: R := MakeDecimal(FState, FValue.Pos);
      opAbs: R := MakeDecimal(FState, FValue.AbsValue);
    else
      Result := False;
    end;
  finally
    FState.Leave(Old);
  end;
end;

function TDecimalObject.Compute(Op: TPyOp; const Other: TPyValue;
  Reversed: Boolean; out R: TPyValue): Boolean;
var
  X, Y, Q, Rest: TDecimal;
begin
  Result := True;
  if Other.Kind = pvFloat then
  begin
    { only comparisons mix with a float }
    case Op of
      opEq: R := FValue.EqFloat(Other.F);
      opLt: R := FValue.LtFloat(Other.F);
      opLe: R := FValue.LeFloat(Other.F);
      opGt: R := FValue.GtFloat(Other.F);
      opGe: R := FValue.GeFloat(Other.F);
    else
      Result := False;
    end;
    Exit;
  end;
  if not ToDecimal(Other, Y) then
    Exit(False);
  X := FValue;
  if Reversed then
  begin
    X := Y;
    Y := FValue;
  end;
  case Op of
    opEq: R := X.Eq(Y);
    opLt: R := X.Lt(Y);
    opLe: R := X.Le(Y);
    opGt: R := X.Gt(Y);
    opGe: R := X.Ge(Y);
    opAdd: R := MakeDecimal(FState, X.Add(Y));
    opSub: R := MakeDecimal(FState, X.Sub(Y));
    opMul: R := MakeDecimal(FState, X.Mul(Y));
    opTrueDiv: R := MakeDecimal(FState, X.TrueDiv(Y));
    opFloorDiv: R := MakeDecimal(FState, X.FloorDiv(Y));
    opMod: R := MakeDecimal(FState, X.Modulo(Y));
    opPow: R := MakeDecimal(FState, X.Pow(Y));
    opDivMod:
      begin
        X.DivMod(Y, Q, Rest);
        R := PyEngine.PyTuple([MakeDecimal(FState, Q),
          MakeDecimal(FState, Rest)]);
      end;
  else
    Result := False;
  end;
end;

function TDecimalObject.Binary(Op: TPyOp; const Other: TPyValue;
  Reversed: Boolean; out R: TPyValue): Boolean;
var
  Old: TDecimalContext;
begin
  Old := FState.Enter;
  try
    Result := Compute(Op, Other, Reversed, R);
  finally
    FState.Leave(Old);
  end;
end;

{ ---- TContextObject ---- }

destructor TContextObject.Destroy;
begin
  FContext.Free;
  inherited Destroy;
end;

class function TContextObject.PyName: string;
begin
  Result := 'Context';
end;

class procedure TContextObject.PyDefine(C: TPyClass);
begin
  C.CanCreate := True;
  C.Methods(cUnary);
  C.Methods(cBinary);
  C.Methods(['abs', 'add', 'divide', 'divide_int', 'divmod', 'minus',
    'multiply', 'plus', 'power', 'remainder', 'subtract', 'fma',
    'to_sci_string', 'copy', 'copy_decimal', 'create_decimal',
    'create_decimal_from_float', 'clear_flags', 'clear_traps', 'Etiny',
    'Etop']);
end;

function SignalOf(const V: TPyValue): TDecimalSignal;
var
  Name: TPyValue;
begin
  if V.Callable then
  begin
    Name := V.Attr('__name__');
    for Result := Low(TDecimalSignal) to High(TDecimalSignal) do
      if DecimalX.SignalName(Result) = Name.ToStr then
        Exit;
  end;
  raise EPyKeyError.Create('invalid error flag');
end;

{ a list of signals, or a dict of them }
function SignalsOf(const V: TPyValue): TDecimalSignals;
var
  I: Integer;
begin
  Result := [];
  if (V.Kind = pvObject) and (V.Obj is TSignalDict) then
    Exit(TSignalDict(V.Obj).GetSet);
  if V.Kind = pvDict then
  begin
    for I := 0 to V.Count - 1 do
      if V.Items[2 * I + 1].AsBool then
        Include(Result, SignalOf(V.Items[2 * I]));
  end
  else if V.Kind in [pvList, pvTuple] then
    for I := 0 to V.Count - 1 do
      Include(Result, SignalOf(V.Items[I]))
  else
    raise EPyTypeError.Create('argument must be a signal dict');
end;

{ sets what the arguments from First on give: prec, rounding, Emin, Emax,
  capitals, clamp, flags, traps }
procedure TContextObject.Change(A: TPyArgs; First: Integer);
begin
  if A.Has(First) then
    FContext.Prec := A.Int(First);
  if A.Has(First + 1) then
    FContext.RoundingName := A.Str(First + 1);
  if A.Has(First + 2) then
    FContext.Emin := A.Int(First + 2);
  if A.Has(First + 3) then
    FContext.Emax := A.Int(First + 3);
  if A.Has(First + 4) then
    FContext.Capitals := A.Int(First + 4);
  if A.Has(First + 5) then
    FContext.Clamp := A.Int(First + 5);
  if A.Has(First + 6) then
    FContext.Flags := SignalsOf(A[First + 6]);
  if A.Has(First + 7) then
    FContext.Traps := SignalsOf(A[First + 7]);
end;

class function TContextObject.PyNew(A: TPyArgs): TPyObject;
var
  State: TStateObject;
  O: TContextObject;
begin
  A.Bind(['prec', 'rounding', 'Emin', 'Emax', 'capitals', 'clamp', 'flags',
    'traps'], 0);
  State := StateOf(A.Engine);
  O := TContextObject.Create;
  try
    O.FState := State;
    O.FContext := TContextObject(State.FDefault.Obj).FContext.Copy;
    O.FContext.ClearFlags;
    O.Change(A, 0);
  except
    O.Free;
    raise;
  end;
  Result := O;
end;

function TContextObject.Method(A: TPyArgs): TPyValue;
var
  Old: TDecimalContext;
  X, Y, Q, R: TDecimal;
begin
  Old := FState.Enter;
  try
    if IsIn(A.Name, cUnary) then
    begin
      if A.Name = 'radix' then
      begin
        A.CheckCount(0, 0);
        Exit(MakeDecimal(FState, FContext.Radix));
      end;
      A.CheckCount(1, 1);
      Exit(DoUnary(FState, A.Name, AsDecimal(A[0]), '', FContext));
    end;
    if IsIn(A.Name, cBinary) then
    begin
      A.CheckCount(2, 2);
      X := AsDecimal(A[0]);
      Y := AsDecimal(A[1]);
      Exit(DoBinary(FState, A.Name, X, Y, '', FContext));
    end;
    case A.Name of
      'copy', 'clear_flags', 'clear_traps', 'Etiny', 'Etop':
        begin
          A.CheckCount(0, 0);
          Result := PyEngine.PyNone;
          case A.Name of
            'copy': Result := FState.MakeContext(FContext.Copy);
            'clear_flags': FContext.ClearFlags;
            'clear_traps': FContext.ClearTraps;
            'Etiny': Result := FContext.Etiny;
          else
            Result := FContext.Etop;
          end;
          Exit;
        end;
      'create_decimal':
        begin
          A.CheckCount(0, 1);
          if A.Count = 0 then
            R := DecimalX.Decimal(0)
          else if A[0].Kind = pvStr then
            R := FContext.CreateDecimal(A[0].S)
          else if A[0].Kind = pvFloat then
            R := FContext.CreateDecimalFloat(A[0].F)
          else if A[0].Kind in [pvTuple, pvList] then
            R := FContext.CreateDecimal(FromTuple(A[0]))
          else
            R := FContext.CreateDecimal(AsDecimal(A[0]));
          Exit(MakeDecimal(FState, R));
        end;
      'create_decimal_from_float':
        begin
          A.CheckCount(1, 1);
          if A[0].Kind = pvFloat then
            R := FContext.CreateDecimalFromFloat(A[0].F)
          else
            R := FContext.CreateDecimal(AsDecimal(A[0]));
          Exit(MakeDecimal(FState, R));
        end;
      'power':
        begin
          A.Bind(['a', 'b', 'modulo'], 2);
          X := AsDecimal(A[0]);
          Y := AsDecimal(A[1]);
          if A.Has(2) then
          begin
            Q := AsDecimal(A[2]);
            R := FContext.Power(X, Y, Q);
          end
          else
            R := FContext.Power(X, Y);
          Exit(MakeDecimal(FState, R));
        end;
      'fma':
        begin
          A.CheckCount(3, 3);
          X := AsDecimal(A[0]);
          Y := AsDecimal(A[1]);
          Q := AsDecimal(A[2]);
          Exit(MakeDecimal(FState, FContext.Fma(X, Y, Q)));
        end;
      'abs', 'minus', 'plus', 'to_sci_string', 'copy_decimal':
        begin
          A.CheckCount(1, 1);
          X := AsDecimal(A[0]);
          case A.Name of
            'abs': R := FContext.Abs(X);
            'minus': R := FContext.Minus(X);
            'plus': R := FContext.Plus(X);
            'copy_decimal': R := X;
          else
            Exit(FContext.ToSciString(X));
          end;
          Exit(MakeDecimal(FState, R));
        end;
    end;
    A.CheckCount(2, 2);
    X := AsDecimal(A[0]);
    Y := AsDecimal(A[1]);
    case A.Name of
      'add': R := FContext.Add(X, Y);
      'subtract': R := FContext.Subtract(X, Y);
      'multiply': R := FContext.Multiply(X, Y);
      'divide': R := FContext.Divide(X, Y);
      'divide_int': R := FContext.DivideInt(X, Y);
      'remainder': R := FContext.Remainder(X, Y);
    else
      { divmod }
      FContext.DivMod(X, Y, Q, R);
      Exit(PyEngine.PyTuple([MakeDecimal(FState, Q),
        MakeDecimal(FState, R)]));
    end;
    Result := MakeDecimal(FState, R);
  finally
    FState.Leave(Old);
  end;
end;

function TContextObject.GetAttr(const Name: string;
  out V: TPyValue): Boolean;
var
  D: TSignalDict;
begin
  Result := True;
  case Name of
    'prec': V := FContext.Prec;
    'rounding': V := FContext.RoundingName;
    'Emin': V := FContext.Emin;
    'Emax': V := FContext.Emax;
    'capitals': V := FContext.Capitals;
    'clamp': V := FContext.Clamp;
    'flags', 'traps':
      begin
        D := TSignalDict.Create;
        V := PyEngine.PyObj(D);
        D.FContext := Self;
        D.FContextValue := PyEngine.PyObj(Self);
        D.FTraps := Name = 'traps';
      end;
  else
    Result := False;
  end;
end;

function TContextObject.SetAttr(const Name: string;
  const V: TPyValue): Boolean;
begin
  Result := True;
  case Name of
    'prec': FContext.Prec := V.AsInt;
    'rounding': FContext.RoundingName := V.AsStr;
    'Emin': FContext.Emin := V.AsInt;
    'Emax': FContext.Emax := V.AsInt;
    'capitals': FContext.Capitals := V.AsInt;
    'clamp': FContext.Clamp := V.AsInt;
    'flags': FContext.Flags := SignalsOf(V);
    'traps': FContext.Traps := SignalsOf(V);
  else
    Result := False;
  end;
end;

function TContextObject.Repr: string;
begin
  Result := FContext.Repr;
end;

{ ---- TSignalDict ---- }

class function TSignalDict.PyName: string;
begin
  Result := 'SignalDict';
end;

class procedure TSignalDict.PyDefine(C: TPyClass);
begin
  C.CanIterate := True;
  C.Methods(['keys', 'values', 'items', 'get', 'copy']);
end;

function TSignalDict.GetSet: TDecimalSignals;
begin
  if FTraps then
    Result := FContext.FContext.Traps
  else
    Result := FContext.FContext.Flags;
end;

function TSignalDict.Method(A: TPyArgs): TPyValue;
var
  S: TDecimalSignal;

  procedure Add(const V: TPyValue);
  begin
    Insert(V, Result.Items, Length(Result.Items));
  end;

begin
  if A.Name = 'get' then
  begin
    A.CheckCount(1, 2);
    Exit(SignalOf(A[0]) in GetSet);
  end;
  A.CheckCount(0, 0);
  if A.Name = 'keys' then
    Exit(Iter);
  if A.Name = 'copy' then
    Result := PyEngine.PyDict([])
  else
    Result := PyEngine.PyList([]);
  for S := Low(TDecimalSignal) to High(TDecimalSignal) do
    case A.Name of
      'values':
        Add(PyEngine.PyBool(S in GetSet));
      'items':
        Add(PyEngine.PyTuple([FContext.FState.FSignals[S], S in GetSet]));
    else
      Add(FContext.FState.FSignals[S]);
      Add(PyEngine.PyBool(S in GetSet));
    end;
end;

function TSignalDict.Unary(Op: TPyOp; out R: TPyValue): Boolean;
begin
  Result := Op = opLen;
  if Result then
    R := Ord(High(TDecimalSignal)) + 1;
end;

function TSignalDict.GetItem(const Key: TPyValue; out R: TPyValue): Boolean;
begin
  R := SignalOf(Key) in GetSet;
  Result := True;
end;

function TSignalDict.SetItem(const Key, V: TPyValue): Boolean;
var
  S: TDecimalSignals;
begin
  S := GetSet;
  if V.AsBool then
    Include(S, SignalOf(Key))
  else
    Exclude(S, SignalOf(Key));
  if FTraps then
    FContext.FContext.Traps := S
  else
    FContext.FContext.Flags := S;
  Result := True;
end;

function TSignalDict.Iter: TPyValue;
begin
  Result := PyEngine.PyList(FContext.FState.FSignals);
end;

function TSignalDict.Repr: string;
var
  S: TDecimalSignal;
begin
  Result := '';
  for S := Low(TDecimalSignal) to High(TDecimalSignal) do
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + FContext.FState.FSignals[S].Repr + ': ' +
      PyEngine.PyBool(S in GetSet).Repr;
  end;
  Result := '{' + Result + '}';
end;

{ ---- errors ---- }

function ErrorHook(Engine: TPyEngine; E: Exception;
  out Exc: TPyValue): Boolean;
var
  Name: string;
begin
  Result := True;
  if E is EDecimalSignal then
    Exc := Engine.Module('decimal').Module.Attr(EDecimalSignal(E).PyName)
      .Call([E.Message])
  else if E is EDecimalPyError then
  begin
    Name := EDecimalPyError(E).PyName;
    Exc := Engine.Builtin(Name).Call([E.Message]);
  end
  else
    Result := False;
end;

procedure Install(Py: TPyEngine);
var
  M: TPyModule;
  State: TStateObject;
  Rounding: TDecimalRounding;
  S: TDecimalSignal;

  { one of the contexts that others are copies of }
  function Template(const Name: string; C: TDecimalContext): TPyValue;
  begin
    Result := State.MakeContext(C.Copy);
    TContextObject(Result.Obj).FTemplate := True;
    M.Value(Name, Result);
  end;

begin
  M := Py.Module('decimal');
  M.Source(cSource);
  Py.AddErrorHook(@ErrorHook);
  State := TStateObject.Create;
  M.Value('_state', PyEngine.PyObj(State));
  State.FEngine := Py;
  Insert(State, States, Length(States));
  State.FTuple := M.Module.Attr('DecimalTuple');
  for S := Low(TDecimalSignal) to High(TDecimalSignal) do
    State.FSignals[S] := M.Module.Attr(DecimalX.SignalName(S));
  M.AddClass(TDecimalObject);
  M.AddClass(TContextObject);
  State.FDefault := Template('DefaultContext', DecimalX.DefaultContext);
  Template('BasicContext', DecimalX.BasicContext);
  Template('ExtendedContext', DecimalX.ExtendedContext);
  State.SetCurrent(State.FDefault);
  M.Func('getcontext', @State.GetContext);
  M.Func('setcontext', @State.SetContext);
  M.Func('localcontext', @State.LocalContext);
  for Rounding := Low(TDecimalRounding) to High(TDecimalRounding) do
    M.Value(DecimalX.RoundingName(Rounding),
      DecimalX.RoundingName(Rounding));
  M.Value('MAX_PREC', MAX_PREC);
  M.Value('MAX_EMAX', MAX_EMAX);
  M.Value('MIN_EMIN', MIN_EMIN);
  M.Value('MIN_ETINY', MIN_ETINY);
  M.Value('HAVE_THREADS', True);
  M.Value('HAVE_CONTEXTVAR', True);
  M.Source(cRound);
end;

end.
