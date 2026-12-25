unit DecimalX;

{ DecimalX - Free Pascal translation of CPython 3.12 Lib/_pydecimal.py,
  the pure-Python implementation of the decimal module (PSF-2.0; see
  NOTICE.md and LICENSE-PSF.txt).

  The translation follows _pydecimal.py function by function: Decimal
  keeps the same (sign, digit string, exponent, special) representation
  and every operation (arithmetic, comparisons, quantize/rescale, sqrt,
  exp/ln/log10/power with the same correctly-rounded integer
  algorithms, logical and shift/rotate operations, next_*, fma, the
  total orderings, formatting with the format-spec mini-language) runs
  the same steps. Context carries prec/rounding/Emin/Emax/capitals/
  clamp with flags and traps, and _raise_error has the same handle()
  results, so untrapped conditions return the same NaN/Infinity/
  overflow values and trapped ones raise the same signal.

  Adaptations (see NOTICE.md):
  - Operands are typed: Decimal methods take TDecimal; Python ints are
    passed by converting with Decimal(Int64) or DecimalFromBig, which
    is what _convert_other does. Comparisons with floats and with
    Fractions have their own overloads (_convert_for_comparison). The
    TypeError paths for unsupported operand types do not arise.
  - The exponent is an Int64 (Python int); a string whose exponent is
    outside +/- 4e18 raises EDecimalPyError(OverflowError). Every value
    reachable inside the context limits (MAX_EMAX, MIN_ETINY) fits.
  - String parsing accepts the ASCII digits and ASCII whitespace that
    _parser and str.strip() accept; Unicode digits and Unicode spaces
    are not recognised.
  - The hash of a quiet NaN is object identity in CPython; here it is 0.
  - Signals are TDecimalSignal values and flags/traps are sets. Python
    raises a signal class that may have several bases (Overflow is
    Inexact and Rounded); EDecimalSignal.IsA tests those bases.
  - The thread's current context is a threadvar. Contexts made by
    GetContext and SetContext (for the three template contexts) are
    owned by the unit; contexts a caller creates are the caller's to
    free.
  - localcontext() is LocalContext/EndLocalContext (a with-block); the
    copy LocalContext returns is freed by EndLocalContext.
  - Python ints passed where _pydecimal compares against an int (for
    example other > context.prec) are compared as Decimals, which is
    the same comparison.
  - __format__ type 'n' takes a TDecimalLocaleConv; the default is the
    C locale, as localeconv() returns at Python start-up. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, BigNum, Fractions;

const
  MAX_PREC = Int64(999999999999999999);
  MAX_EMAX = Int64(999999999999999999);
  MIN_EMIN = Int64(-999999999999999999);
  MIN_ETINY = MIN_EMIN - (MAX_PREC - 1);

type
  TDecimalRounding = (ROUND_DOWN, ROUND_HALF_UP, ROUND_HALF_EVEN,
    ROUND_CEILING, ROUND_FLOOR, ROUND_UP, ROUND_HALF_DOWN, ROUND_05UP);

  { the public signals, in _signals order }
  TDecimalSignal = (sigClamped, sigDivisionByZero, sigInexact, sigOverflow,
    sigRounded, sigUnderflow, sigInvalidOperation, sigSubnormal,
    sigFloatOperation);
  TDecimalSignals = set of TDecimalSignal;

  { the conditions _raise_error accepts }
  TDecimalCondition = (condClamped, condDivisionByZero, condInexact,
    condOverflow, condRounded, condUnderflow, condInvalidOperation,
    condSubnormal, condFloatOperation, condConversionSyntax,
    condDivisionImpossible, condDivisionUndefined, condInvalidContext);

  { Python exceptions other than the decimal signals: PyName is the
    CPython class (TypeError, ValueError, OverflowError, KeyError,
    AttributeError) and Message is str() of the exception }
  EDecimalPyError = class(Exception)
  public
    PyName: string;
    constructor CreatePy(const APyName, AMsg: string);
  end;

  { a trapped decimal signal; Message is str(explanation) }
  EDecimalSignal = class(Exception)
  public
    Signal: TDecimalSignal;
    function PyName: string;
    { isinstance against a signal class or ArithmeticError bases }
    function IsA(S: TDecimalSignal): Boolean;
    function IsZeroDivisionError: Boolean;
    function IsTypeError: Boolean;
  end;

  TDecimalKind = (dkFinite, dkQNaN, dkSNaN, dkInfinity);

  TDecimalContext = class;

  TDecimalLocaleConv = record
    DecimalPoint: string;
    ThousandsSep: string;
    Grouping: array of Integer;
  end;

  TDecimalTupleDigits = array of Integer;

  { DecimalTuple(sign, digits, exponent); ExpMarker is 'n', 'N' or 'F'
    for the special values and #0 for a finite exponent }
  TDecimalTuple = record
    Sign: Integer;
    Digits: TDecimalTupleDigits;
    Exponent: Int64;
    ExpMarker: Char;
  end;

  { _sign, _int, _exp, _is_special }
  TDecimal = record
    Sign: Integer;
    Digits: string;
    Exponent: Int64;
    Kind: TDecimalKind;

    function IsSpecial: Boolean;
    function IsNaNCode: Integer;          { _isnan: 0, 1 quiet, 2 signaling }
    function IsInfinityCode: Integer;     { _isinfinity: -1, 0, 1 }
    function IsTrue: Boolean;             { __bool__ }

    function Cmp(const Other: TDecimal): Integer;   { _cmp }
    function Eq(const Other: TDecimal; Ctx: TDecimalContext = nil): Boolean;
    function Ne(const Other: TDecimal; Ctx: TDecimalContext = nil): Boolean;
    function Lt(const Other: TDecimal; Ctx: TDecimalContext = nil): Boolean;
    function Le(const Other: TDecimal; Ctx: TDecimalContext = nil): Boolean;
    function Gt(const Other: TDecimal; Ctx: TDecimalContext = nil): Boolean;
    function Ge(const Other: TDecimal; Ctx: TDecimalContext = nil): Boolean;
    { comparisons with float and Fraction (_convert_for_comparison) }
    function EqFloat(F: Double): Boolean;
    function LtFloat(F: Double): Boolean;
    function LeFloat(F: Double): Boolean;
    function GtFloat(F: Double): Boolean;
    function GeFloat(F: Double): Boolean;
    function EqFraction(const F: TFraction): Boolean;
    function LtFraction(const F: TFraction): Boolean;
    function LeFraction(const F: TFraction): Boolean;
    function GtFraction(const F: TFraction): Boolean;
    function GeFraction(const F: TFraction): Boolean;

    function Compare(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function CompareSignal(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function CompareTotal(const Other: TDecimal): TDecimal;
    function CompareTotalMag(const Other: TDecimal): TDecimal;
    function Hash: Int64;
    function AsTuple: TDecimalTuple;
    procedure AsIntegerRatio(out N, D: TBigNum);
    function Repr: string;
    function ToString(Ctx: TDecimalContext = nil): string;
    function ToEngString(Ctx: TDecimalContext = nil): string;
    function StrForm(Eng: Boolean; Ctx: TDecimalContext): string;

    function Neg(Ctx: TDecimalContext = nil): TDecimal;
    function Pos(Ctx: TDecimalContext = nil): TDecimal;
    function AbsValue(Round: Boolean = True;
      Ctx: TDecimalContext = nil): TDecimal;
    function Add(const Other: TDecimal; Ctx: TDecimalContext = nil): TDecimal;
    function Sub(const Other: TDecimal; Ctx: TDecimalContext = nil): TDecimal;
    function Mul(const Other: TDecimal; Ctx: TDecimalContext = nil): TDecimal;
    function TrueDiv(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function FloorDiv(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function Modulo(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    procedure DivMod(const Other: TDecimal; out Q, R: TDecimal;
      Ctx: TDecimalContext = nil);
    function RemainderNear(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function Pow(const Other: TDecimal; Ctx: TDecimalContext = nil): TDecimal;
    function PowMod(const Other, AModulo: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function Fma(const Other, Third: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;

    function ToFloat: Double;                      { __float__ }
    function ToBigInt: TBigNum;                    { __int__ / __trunc__ }
    function RoundInt: TBigNum;                    { round(d) }
    function RoundTo(N: Int64): TDecimal;          { round(d, n) }
    function Floor: TBigNum;                       { math.floor }
    function Ceil: TBigNum;                        { math.ceil }
    function Real: TDecimal;
    function Imag: TDecimal;
    function Conjugate: TDecimal;

    function Normalize(Ctx: TDecimalContext = nil): TDecimal;
    function Quantize(const AExp: TDecimal; Ctx: TDecimalContext = nil):
      TDecimal; overload;
    function Quantize(const AExp: TDecimal; Rounding: TDecimalRounding;
      Ctx: TDecimalContext = nil): TDecimal; overload;
    function SameQuantum(const Other: TDecimal): Boolean;
    function ToIntegralExact(Ctx: TDecimalContext = nil): TDecimal; overload;
    function ToIntegralExact(Rounding: TDecimalRounding;
      Ctx: TDecimalContext = nil): TDecimal; overload;
    function ToIntegralValue(Ctx: TDecimalContext = nil): TDecimal; overload;
    function ToIntegralValue(Rounding: TDecimalRounding;
      Ctx: TDecimalContext = nil): TDecimal; overload;
    function ToIntegral(Ctx: TDecimalContext = nil): TDecimal;
    function Sqrt(Ctx: TDecimalContext = nil): TDecimal;
    function Max(const Other: TDecimal; Ctx: TDecimalContext = nil): TDecimal;
    function Min(const Other: TDecimal; Ctx: TDecimalContext = nil): TDecimal;
    function MaxMag(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function MinMag(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function Adjusted: Int64;
    function Canonical: TDecimal;
    function CopyAbs: TDecimal;
    function CopyNegate: TDecimal;
    function CopySign(const Other: TDecimal): TDecimal;
    function Exp(Ctx: TDecimalContext = nil): TDecimal;
    function Ln(Ctx: TDecimalContext = nil): TDecimal;
    function Log10(Ctx: TDecimalContext = nil): TDecimal;
    function Logb(Ctx: TDecimalContext = nil): TDecimal;
    function IsCanonical: Boolean;
    function IsFinite: Boolean;
    function IsInfinite: Boolean;
    function IsNaN: Boolean;
    function IsNormal(Ctx: TDecimalContext = nil): Boolean;
    function IsQNaN: Boolean;
    function IsSigned: Boolean;
    function IsSNaN: Boolean;
    function IsSubnormal(Ctx: TDecimalContext = nil): Boolean;
    function IsZero: Boolean;
    function LogicalAnd(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function LogicalInvert(Ctx: TDecimalContext = nil): TDecimal;
    function LogicalOr(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function LogicalXor(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function NextMinus(Ctx: TDecimalContext = nil): TDecimal;
    function NextPlus(Ctx: TDecimalContext = nil): TDecimal;
    function NextToward(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function NumberClass(Ctx: TDecimalContext = nil): string;
    function Radix: TDecimal;
    function Rotate(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function ScaleB(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function Shift(const Other: TDecimal;
      Ctx: TDecimalContext = nil): TDecimal;
    function Format(const Spec: string; Ctx: TDecimalContext = nil):
      string; overload;
    function Format(const Spec: string; Ctx: TDecimalContext;
      const Conv: TDecimalLocaleConv): string; overload;

    class operator := (V: Int64): TDecimal;
    class operator + (const A, B: TDecimal): TDecimal;
    class operator - (const A, B: TDecimal): TDecimal;
    class operator * (const A, B: TDecimal): TDecimal;
    class operator / (const A, B: TDecimal): TDecimal;
    class operator div (const A, B: TDecimal): TDecimal;
    class operator mod (const A, B: TDecimal): TDecimal;
    class operator - (const A: TDecimal): TDecimal;
    class operator = (const A, B: TDecimal): Boolean;
    class operator <> (const A, B: TDecimal): Boolean;
    class operator < (const A, B: TDecimal): Boolean;
    class operator <= (const A, B: TDecimal): Boolean;
    class operator > (const A, B: TDecimal): Boolean;
    class operator >= (const A, B: TDecimal): Boolean;
  end;

  TDecimalContext = class
  private
    FPrec, FEmin, FEmax, FCapitals, FClamp: Int64;
    FRounding: TDecimalRounding;
    procedure SetPrec(V: Int64);
    procedure SetEmin(V: Int64);
    procedure SetEmax(V: Int64);
    procedure SetCapitals(V: Int64);
    procedure SetClamp(V: Int64);
    function GetRoundingName: string;
    procedure SetRoundingName(const V: string);
  public
    Flags: TDecimalSignals;
    Traps: TDecimalSignals;
    IgnoredFlags: TDecimalSignals;   { _ignored_flags }
    { Context(): every attribute from DefaultContext }
    constructor Create;
    constructor CreateFull(APrec: Int64; ARounding: TDecimalRounding;
      AEmin, AEmax, ACapitals, AClamp: Int64;
      AFlags, ATraps: TDecimalSignals);
    property Prec: Int64 read FPrec write SetPrec;
    property Rounding: TDecimalRounding read FRounding write FRounding;
    property RoundingName: string read GetRoundingName
      write SetRoundingName;
    property Emin: Int64 read FEmin write SetEmin;
    property Emax: Int64 read FEmax write SetEmax;
    property Capitals: Int64 read FCapitals write SetCapitals;
    property Clamp: Int64 read FClamp write SetClamp;

    function Repr: string;
    procedure ClearFlags;
    procedure ClearTraps;
    function Copy: TDecimalContext;
    function Etiny: Int64;
    function Etop: Int64;

    { _raise_error(condition, explanation, *args) }
    function RaiseError(Cond: TDecimalCondition): TDecimal; overload;
    function RaiseError(Cond: TDecimalCondition;
      const Explanation: string): TDecimal; overload;
    function RaiseErrorSign(Cond: TDecimalCondition;
      const Explanation: string; ASign: Integer): TDecimal;
    function RaiseErrorArg(Cond: TDecimalCondition;
      const Explanation: string; const Arg: TDecimal): TDecimal;

    function CreateDecimal(const S: string): TDecimal; overload;
    function CreateDecimal(V: Int64): TDecimal; overload;
    function CreateDecimal(const V: TDecimal): TDecimal; overload;
    function CreateDecimalFloat(F: Double): TDecimal;
    function CreateDecimalFromFloat(F: Double): TDecimal;

    function Abs(const A: TDecimal): TDecimal;
    function Add(const A, B: TDecimal): TDecimal;
    function Canonical(const A: TDecimal): TDecimal;
    function Compare(const A, B: TDecimal): TDecimal;
    function CompareSignal(const A, B: TDecimal): TDecimal;
    function CompareTotal(const A, B: TDecimal): TDecimal;
    function CompareTotalMag(const A, B: TDecimal): TDecimal;
    function CopyAbs(const A: TDecimal): TDecimal;
    function CopyDecimal(const A: TDecimal): TDecimal;
    function CopyNegate(const A: TDecimal): TDecimal;
    function CopySign(const A, B: TDecimal): TDecimal;
    function Divide(const A, B: TDecimal): TDecimal;
    function DivideInt(const A, B: TDecimal): TDecimal;
    procedure DivMod(const A, B: TDecimal; out Q, R: TDecimal);
    function Exp(const A: TDecimal): TDecimal;
    function Fma(const A, B, C: TDecimal): TDecimal;
    function IsCanonical(const A: TDecimal): Boolean;
    function IsFinite(const A: TDecimal): Boolean;
    function IsInfinite(const A: TDecimal): Boolean;
    function IsNaN(const A: TDecimal): Boolean;
    function IsNormal(const A: TDecimal): Boolean;
    function IsQNaN(const A: TDecimal): Boolean;
    function IsSigned(const A: TDecimal): Boolean;
    function IsSNaN(const A: TDecimal): Boolean;
    function IsSubnormal(const A: TDecimal): Boolean;
    function IsZero(const A: TDecimal): Boolean;
    function Ln(const A: TDecimal): TDecimal;
    function Log10(const A: TDecimal): TDecimal;
    function Logb(const A: TDecimal): TDecimal;
    function LogicalAnd(const A, B: TDecimal): TDecimal;
    function LogicalInvert(const A: TDecimal): TDecimal;
    function LogicalOr(const A, B: TDecimal): TDecimal;
    function LogicalXor(const A, B: TDecimal): TDecimal;
    function Max(const A, B: TDecimal): TDecimal;
    function MaxMag(const A, B: TDecimal): TDecimal;
    function Min(const A, B: TDecimal): TDecimal;
    function MinMag(const A, B: TDecimal): TDecimal;
    function Minus(const A: TDecimal): TDecimal;
    function Multiply(const A, B: TDecimal): TDecimal;
    function NextMinus(const A: TDecimal): TDecimal;
    function NextPlus(const A: TDecimal): TDecimal;
    function NextToward(const A, B: TDecimal): TDecimal;
    function Normalize(const A: TDecimal): TDecimal;
    function NumberClass(const A: TDecimal): string;
    function Plus(const A: TDecimal): TDecimal;
    function Power(const A, B: TDecimal): TDecimal; overload;
    function Power(const A, B, AModulo: TDecimal): TDecimal; overload;
    function Quantize(const A, B: TDecimal): TDecimal;
    function Radix: TDecimal;
    function Remainder(const A, B: TDecimal): TDecimal;
    function RemainderNear(const A, B: TDecimal): TDecimal;
    function Rotate(const A, B: TDecimal): TDecimal;
    function SameQuantum(const A, B: TDecimal): Boolean;
    function ScaleB(const A, B: TDecimal): TDecimal;
    function Shift(const A, B: TDecimal): TDecimal;
    function Sqrt(const A: TDecimal): TDecimal;
    function Subtract(const A, B: TDecimal): TDecimal;
    function ToEngString(const A: TDecimal): string;
    function ToSciString(const A: TDecimal): string;
    function ToIntegralExact(const A: TDecimal): TDecimal;
    function ToIntegralValue(const A: TDecimal): TDecimal;
    function ToIntegral(const A: TDecimal): TDecimal;
  end;

var
  DefaultContext: TDecimalContext;
  BasicContext: TDecimalContext;
  ExtendedContext: TDecimalContext;

function RoundingName(R: TDecimalRounding): string;
function RoundingFromName(const S: string): TDecimalRounding;
function SignalName(S: TDecimalSignal): string;

function GetContext: TDecimalContext;
procedure SetContext(Ctx: TDecimalContext);
{ with localcontext(ctx) as c: ... -> C := LocalContext(Ctx); try ...
  finally EndLocalContext; end }
function LocalContext(Ctx: TDecimalContext = nil): TDecimalContext;
procedure EndLocalContext;

{ Decimal(value, context) }
function Decimal(const S: string; Ctx: TDecimalContext = nil): TDecimal;
  overload;
function Decimal(V: Int64): TDecimal; overload;
function DecimalFromBig(const V: TBigNum): TDecimal;
function DecimalFromFloatValue(F: Double; Ctx: TDecimalContext = nil):
  TDecimal;
function DecimalFromTuple(ASign: Integer; const ADigits: array of Integer;
  AExp: Int64): TDecimal; overload;
function DecimalFromTuple(ASign: Integer; const ADigits: array of Integer;
  AMarker: Char): TDecimal; overload;
{ Decimal.from_float }
function DecimalFromFloat(F: Double): TDecimal; overload;
function DecimalFromFloat(const F: TBigNum): TDecimal; overload;
{ _dec_from_triple }
function DecFromTriple(ASign: Integer; const ACoeff: string; AExp: Int64;
  AKind: TDecimalKind = dkFinite): TDecimal;
function CLocaleConv: TDecimalLocaleConv;

implementation

uses
  Math, Json;

{ ------------------------------------------------------------------ }
{ small string and integer helpers                                     }
{ ------------------------------------------------------------------ }

const
  { the names as Python writes them, in the order of the types }
  RoundingNames: array[TDecimalRounding] of string = ('ROUND_DOWN',
    'ROUND_HALF_UP', 'ROUND_HALF_EVEN', 'ROUND_CEILING', 'ROUND_FLOOR',
    'ROUND_UP', 'ROUND_HALF_DOWN', 'ROUND_05UP');
  SignalNames: array[TDecimalSignal] of string = ('Clamped',
    'DivisionByZero', 'Inexact', 'Overflow', 'Rounded', 'Underflow',
    'InvalidOperation', 'Subnormal', 'FloatOperation');
  AllSignals: TDecimalSignals = [Low(TDecimalSignal)..High(TDecimalSignal)];
  { sys.hash_info on 64-bit builds }
  { 2^61 - 1, a prime number }
  PyHashModulus = Int64(2305843009213693951);
  PyHashInf = Int64(314159);
  { exponents are kept well inside Int64 so sums cannot wrap }
  ExpLimit = Int64(4000000000000000000);

function IMax(A, B: Int64): Int64; inline;
begin
  if A > B then Result := A else Result := B;
end;

function IMin(A, B: Int64): Int64; inline;
begin
  if A < B then Result := A else Result := B;
end;

{ Python floor division and modulo on Int64 }
function FloorDivI(A, B: Int64): Int64;
begin
  Result := A div B;
  { div rounds towards zero, Python rounds down }
  if ((A mod B) <> 0) and ((A < 0) <> (B < 0)) then
    Dec(Result);
end;

function FloorModI(A, B: Int64): Int64;
begin
  Result := A mod B;
  { the result has the sign of the divisor, as in Python }
  if (Result <> 0) and ((Result < 0) <> (B < 0)) then
    Inc(Result, B);
end;

function PyRaise(const PyName, Msg: string): EDecimalPyError;
begin
  { the caller raises it; the name tells the class in Python }
  Result := EDecimalPyError.CreatePy(PyName, Msg);
end;

{ c * n }
function StrRep(C: Char; N: Int64): string;
begin
  if N <= 0 then
    Exit('');
  SetLength(Result, N);
  FillChar(Result[1], N, C);
end;

{ s[:n] with Python index semantics }
function SliceTo(const S: string; N: Int64): string;
begin
  { a negative index counts from the end }
  if N < 0 then
    N := Length(S) + N;
  if N <= 0 then
    Exit('');
  Result := System.Copy(S, 1, N);
end;

{ s[n:] with Python index semantics }
function SliceFrom(const S: string; N: Int64): string;
begin
  { a negative index counts from the end }
  if N < 0 then
  begin
    N := Length(S) + N;
    if N < 0 then
      N := 0;
  end;
  { past the end: an empty text, no error }
  if N >= Length(S) then
    Exit('');
  Result := System.Copy(S, N + 1, MaxInt);
end;

{ cuts off zeros on the left; may give an empty text }
function LStrip0(const S: string): string;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(S)) and (S[I] = '0') do
    Inc(I);
  Result := System.Copy(S, I, MaxInt);
end;

{ cuts off zeros on the right; may give an empty text }
function RStrip0(const S: string): string;
var
  I: Integer;
begin
  I := Length(S);
  while (I > 0) and (S[I] = '0') do
    Dec(I);
  Result := System.Copy(S, 1, I);
end;

{ _all_zeros(s, pos): re.match('0*$', s, pos) }
function AllZeros(const S: string; P: Int64): Boolean;
var
  I: Int64;
begin
  { P counts from 0, the characters from 1 }
  for I := P + 1 to Length(S) do
    if S[I] <> '0' then
      Exit(False);
  Result := True;
end;

{ _exact_half(s, pos): re.match('50*$', s, pos) }
function ExactHalf(const S: string; P: Int64): Boolean;
begin
  { a 5 first, and after it only zeros }
  if (P >= Length(S)) or (S[P + 1] <> '5') then
    Exit(False);
  Result := AllZeros(S, P + 1);
end;

{ ------------------------------------------------------------------ }
{ big integer helpers (Python int operations)                          }
{ ------------------------------------------------------------------ }

function BI(V: Int64): TBigNum; inline;
begin
  Result := BigFromInt64(V);
end;

{ short names keep the formulas below close to those of Python }
function BS(const S: string): TBigNum;
begin
  Result := BigFromString(S);
end;

function BStr(const A: TBigNum): string; inline;
begin
  Result := BigToString(A);
end;

var
  { the first powers of ten are needed all the time }
  Pow10Cache: array[0..63] of TBigNum;
  Pow10Ready: Boolean = False;

{ 10 ** n }
function Pow10(N: Int64): TBigNum;
var
  I: Integer;
begin
  if N < 0 then
    raise PyRaise('ValueError', 'negative power of ten');
  { the table is filled on first use }
  if not Pow10Ready then
  begin
    Pow10Cache[0] := BI(1);
    for I := 1 to High(Pow10Cache) do
      Pow10Cache[I] := BigMul(Pow10Cache[I - 1], BI(10));
    Pow10Ready := True;
  end;
  { larger ones are worked out each time }
  if N <= High(Pow10Cache) then
    Result := Pow10Cache[N]
  else
    Result := BigPow(BI(10), UInt64(N));
end;

function BAdd(const A, B: TBigNum): TBigNum; inline;
begin
  Result := BigAdd(A, B);
end;

function BSub(const A, B: TBigNum): TBigNum; inline;
begin
  Result := BigSub(A, B);
end;

function BMul(const A, B: TBigNum): TBigNum; inline;
begin
  Result := BigMul(A, B);
end;

function BFloorDiv(const A, B: TBigNum): TBigNum;
var
  Q, R: TBigNum;
begin
  { quotient rounded down, as with // in Python }
  BigFloorDivMod(A, B, Q, R);
  Result := Q;
end;

function BMod(const A, B: TBigNum): TBigNum;
var
  Q, R: TBigNum;
begin
  { the remainder that goes with it }
  BigFloorDivMod(A, B, Q, R);
  Result := R;
end;

function BCmp(const A, B: TBigNum): Integer; inline;
begin
  Result := BigCompare(A, B);
end;

function BCmpI(const A: TBigNum; V: Int64): Integer; inline;
begin
  Result := BigCompare(A, BI(V));
end;

function BIsZero(const A: TBigNum): Boolean; inline;
begin
  Result := BigIsZero(A);
end;

{ x & 1 }
function BIsOdd(const A: TBigNum): Boolean;
begin
  { zero has no limbs at all }
  Result := (Length(A.Limbs) > 0) and ((A.Limbs[0] and 1) <> 0);
end;

{ len(str(x)) }
function BLen(const A: TBigNum): Int64;
begin
  Result := Length(BigToString(A));
end;

function BToI(const A: TBigNum): Int64;
begin
  { too large for an Int64 }
  if not BigTryToInt64(A, Result) then
    raise PyRaise('OverflowError', 'Python int too large to convert to C ssize_t');
end;

{ (n & -n).bit_length() - 1 for n > 0: trailing zero bits }
function BTrailingZeroBits(const A: TBigNum): Int64;
var
  I: Integer;
  W: UInt32;
begin
  Result := 0;
  for I := 0 to High(A.Limbs) do
  begin
    W := A.Limbs[I];
    { a limb of 32 bits without any bit set }
    if W = 0 then
      Inc(Result, 32)
    else
    begin
      { count within the first limb that is not zero }
      while (W and 1) = 0 do
      begin
        W := W shr 1;
        Inc(Result);
      end;
      Exit;
    end;
  end;
end;

{ _div_nearest(a, b): q + (2*r + (q&1) > b) }
function DivNearest(const A, B: TBigNum): TBigNum;
var
  Q, R, T: TBigNum;
begin
  BigFloorDivMod(A, B, Q, R);
  { rounds to the nearest number, a half to the even one }
  T := BAdd(BAdd(R, R), BI(Ord(BIsOdd(Q))));
  if BCmp(T, B) > 0 then
    Result := BAdd(Q, BI(1))
  else
    Result := Q;
end;

{ _rshift_nearest(x, shift) }
function RShiftNearest(const X: TBigNum; AShift: Int64): TBigNum;
var
  B, Q, Masked, T: TBigNum;
begin
  B := BigShl(BI(1), AShift);
  Q := BigShr(X, AShift);
  { the part that is shifted out }
  Masked := BMod(X, B);
  { rounds to the nearest number, a half to the even one }
  T := BAdd(BAdd(Masked, Masked), BI(Ord(BIsOdd(Q))));
  if BCmp(T, B) > 0 then
    Result := BAdd(Q, BI(1))
  else
    Result := Q;
end;

{ _sqrt_nearest(n, a) }
function SqrtNearest(const N, A0: TBigNum): TBigNum;
var
  A, B, T: TBigNum;
begin
  if (BigSign(N) <= 0) or (BigSign(A0) <= 0) then
    raise PyRaise('ValueError',
      'Both arguments to _sqrt_nearest should be positive.');
  A := A0;
  B := BI(0);
  { Newton's method: repeat until nothing changes any more }
  while not BigEqual(A, B) do
  begin
    T := A;
    { a - -n // a >> 1 }
    A := BigShr(BSub(A, BFloorDiv(BigNeg(N), A)), 1);
    B := T;
  end;
  Result := A;
end;

{ _decimal_lshift_exact(n, e); Ok false is None }
function DecimalLShiftExact(const N: TBigNum; E: Int64;
  out Ok: Boolean): TBigNum;
var
  StrN: string;
  ValN: Int64;
begin
  Ok := True;
  if BIsZero(N) then
    Exit(BI(0));
  { multiplying is always exact }
  if E >= 0 then
    Exit(BMul(N, Pow10(E)));
  { how many zeros the number has at its end }
  StrN := BStr(BigAbs(N));
  ValN := Length(StrN) - Length(RStrip0(StrN));
  { dividing would lose digits }
  if ValN < -E then
  begin
    Ok := False;
    Exit(BI(0));
  end;
  Result := BFloorDiv(N, Pow10(-E));
end;

{ _ilog(x, M, L=8) }
function ILog(const X, M: TBigNum; L: Int64 = 8): TBigNum;
var
  Y, YShift, W: TBigNum;
  R, T, K: Int64;
  Cond: Boolean;
begin
  { the work is done with y = x - 1, scaled by M }
  Y := BSub(X, M);
  { how often the root was taken }
  R := 0;
  while True do
  begin
    { is y still larger than 2^-L ? }
    if R <= L then
      Cond := BCmp(BigShl(BigAbs(Y), L - R), M) >= 0
    else
      Cond := BCmp(BigShr(BigAbs(Y), R - L), M) >= 0;
    if not Cond then
      Break;
    { log(1+y) = 2 log(sqrt(1+y)), so replace y by a smaller one }
    Y := DivNearest(BigShl(BMul(M, Y), 1),
      BAdd(M, SqrtNearest(BMul(M, BAdd(M, RShiftNearest(Y, R))), M)));
    Inc(R);
  end;
  { the number of terms of the series that are needed }
  T := -FloorDivI(-10 * BLen(M), 3 * L);
  YShift := RShiftNearest(Y, R);
  W := DivNearest(M, BI(T));
  K := T - 1;
  { sum up the Taylor series, beginning with its last term }
  while K >= 1 do
  begin
    W := BSub(DivNearest(M, BI(K)), DivNearest(BMul(YShift, W), M));
    Dec(K);
  end;
  Result := DivNearest(BMul(W, Y), M);
end;

var
  { the digits of log(10) as known so far, without the point }
  Log10Digits: string = '23025850929940456840179914546843642076011014886';

{ _log10_digits(p) (_Log10Memoize.getdigits) }
function Log10DigitsOf(P: Int64): TBigNum;
var
  Extra: Int64;
  M: TBigNum;
  Digits: string;
begin
  if P < 0 then
    raise PyRaise('ValueError', 'p should be nonnegative');
  { more digits are wanted than are known }
  if P >= Length(Log10Digits) then
  begin
    { a few digits more than needed, to be sure of the rounding }
    Extra := 3;
    while True do
    begin
      M := Pow10(P + Extra + 2);
      Digits := BStr(DivNearest(ILog(BMul(BI(10), M), M), BI(100)));
      { only a row of zeros leaves the rounding open, then take more }
      if SliceFrom(Digits, -Extra) <> StrRep('0', Extra) then
        Break;
      Inc(Extra, 3);
    end;
    { cut off the zeros and the last digit, which may be wrong }
    Digits := RStrip0(Digits);
    Log10Digits := SliceTo(Digits, -1);
  end;
  { the digits before the point count as well }
  Result := BS(SliceTo(Log10Digits, P + 1));
end;

{ _dlog10(c, e, p) }
function DLog10(C: TBigNum; E, P: Int64): TBigNum;
var
  L, F, K: Int64;
  M, LogD, Log10V, LogTenPower: TBigNum;
begin
  { two digits more than asked for }
  Inc(P, 2);
  L := BLen(C);
  { split into a power of ten and a number near 1 }
  F := E + L - Ord(E + L >= 1);
  if P > 0 then
  begin
    { scale the number near 1 to P digits }
    M := Pow10(P);
    K := E + P - F;
    if K >= 0 then
      C := BMul(C, Pow10(K))
    else
      C := DivNearest(C, Pow10(-K));
    { natural logarithm, then divided by log(10) }
    LogD := ILog(C, M);
    Log10V := Log10DigitsOf(P);
    LogD := DivNearest(BMul(LogD, M), Log10V);
    { the power of ten adds a whole number }
    LogTenPower := BMul(BI(F), M);
  end
  else
  { so few digits that only the power of ten counts }
  begin
    LogD := BI(0);
    LogTenPower := DivNearest(BI(F), Pow10(-P));
  end;
  { drop the two extra digits again }
  Result := DivNearest(BAdd(LogTenPower, LogD), BI(100));
end;

{ _dlog(c, e, p) }
function DLog(C: TBigNum; E, P: Int64): TBigNum;
var
  L, F, K, Extra: Int64;
  LogD, FLogTen: TBigNum;
begin
  { two digits more than asked for }
  Inc(P, 2);
  L := BLen(C);
  { split into a power of ten and a number near 1 }
  F := E + L - Ord(E + L >= 1);
  if P > 0 then
  begin
    K := E + P - F;
    if K >= 0 then
      C := BMul(C, Pow10(K))
    else
      C := DivNearest(C, Pow10(-K));
    { the logarithm of the number near 1 }
    LogD := ILog(C, Pow10(P));
  end
  else
    LogD := BI(0);
  { add the power of ten times log(10) }
  if F <> 0 then
  begin
    { a large factor needs more digits of log(10) }
    Extra := Length(IntToStr(System.Abs(F))) - 1;
    if P + Extra >= 0 then
      FLogTen := DivNearest(BMul(BI(F), Log10DigitsOf(P + Extra)),
        Pow10(Extra))
    else
      FLogTen := BI(0);
  end
  else
    FLogTen := BI(0);
  { drop the two extra digits again }
  Result := DivNearest(BAdd(FLogTen, LogD), BI(100));
end;

{ _iexp(x, M, L=8) }
function IExp(const X, M: TBigNum; L: Int64 = 8): TBigNum;
var
  R, T, I, K: Int64;
  Y, MShift: TBigNum;
begin
  { halve x so often that the series ends quickly }
  R := BigBitLength(BFloorDiv(BigShl(X, L), M));
  { the number of terms of the series that are needed }
  T := -FloorDivI(-10 * BLen(M), 3 * L);
  Y := DivNearest(X, BI(T));
  MShift := BigShl(M, R);
  I := T - 1;
  { sum up the Taylor series for exp(x/2^R) - 1 }
  while I >= 1 do
  begin
    Y := DivNearest(BMul(X, BAdd(MShift, Y)), BMul(MShift, BI(I)));
    Dec(I);
  end;
  K := R - 1;
  { undo the halving by squaring, R times }
  while K >= 0 do
  begin
    MShift := BigShl(M, K + 2);
    Y := DivNearest(BMul(Y, BAdd(Y, MShift)), MShift);
    Dec(K);
  end;
  { plus the 1 that was left out }
  Result := BAdd(M, Y);
end;

{ _dexp(c, e, p) -> (coeff, exp) }
procedure DExp(const C: TBigNum; E, P: Int64; out Coeff: TBigNum;
  out OutExp: Int64);
var
  Extra, Q, AShift: Int64;
  CShift, Quot, Rem: TBigNum;
begin
  { two digits more than asked for }
  Inc(P, 2);
  { the digits of the number before its point }
  Extra := IMax(0, E + BLen(C) - 1);
  Q := P + Extra;
  AShift := E + Q;
  if AShift >= 0 then
    CShift := BMul(C, Pow10(AShift))
  else
    CShift := BFloorDiv(C, Pow10(-AShift));
  { the quotient becomes the exponent, the remainder is small }
  BigFloorDivMod(CShift, Log10DigitsOf(Q), Quot, Rem);
  Rem := DivNearest(Rem, Pow10(Extra));
  { three digits less: two extra ones and the scale }
  Coeff := DivNearest(IExp(Rem, Pow10(P)), BI(1000));
  OutExp := BToI(Quot) - P + 3;
end;

{ _dpower(xc, xe, yc, ye, p) -> (coeff, exp) }
procedure DPower(const XC: TBigNum; XE: Int64; const YC: TBigNum;
  YE, P: Int64; out Coeff: TBigNum; out OutExp: Int64);
var
  B, AShift: Int64;
  LXC, PC: TBigNum;
begin
  { the size of y decides how exact log(x) must be }
  B := BLen(BigAbs(YC)) + YE;
  { x^y = exp(y * log(x)) }
  LXC := DLog(XC, XE, P + B + 1);
  AShift := YE - B;
  if AShift >= 0 then
    PC := BMul(BMul(LXC, YC), Pow10(AShift))
  else
    PC := DivNearest(BMul(LXC, YC), Pow10(-AShift));
  { the power is so close to 1 that it needs a careful answer }
  if BIsZero(PC) then
  begin
    { a little above 1, or a little below it }
    if (BLen(XC) + XE >= 1) = (BigSign(YC) > 0) then
    begin
      Coeff := BAdd(Pow10(P - 1), BI(1));
      OutExp := 1 - P;
    end
    else
    begin
      Coeff := BSub(Pow10(P), BI(1));
      OutExp := -P;
    end;
  end
  else
  begin
    { one digit more than needed, dropped again below }
    DExp(PC, -(P + 1), P + 1, Coeff, OutExp);
    Coeff := DivNearest(Coeff, BI(10));
    Inc(OutExp);
  end;
end;

{ _log10_lb(c) }
function Log10Lb(const C: TBigNum): Int64;
const
  { lower bounds for -100*log10 of a number with this first digit }
  Correction: array['1'..'9'] of Integer = (100, 70, 53, 40, 31, 23, 16,
    10, 5);
var
  StrC: string;
begin
  if BigSign(C) <= 0 then
    raise PyRaise('ValueError',
      'The argument to _log10_lb should be nonnegative.');
  StrC := BStr(C);
  { 100 times the logarithm, a little too small }
  Result := 100 * Length(StrC) - Correction[StrC[1]];
end;

{ ------------------------------------------------------------------ }
{ exceptions and names                                                 }
{ ------------------------------------------------------------------ }

constructor EDecimalPyError.CreatePy(const APyName, AMsg: string);
begin
  inherited Create(AMsg);
  PyName := APyName;
end;

function EDecimalSignal.PyName: string;
begin
  Result := SignalNames[Signal];
end;

function EDecimalSignal.IsA(S: TDecimalSignal): Boolean;
begin
  if S = Signal then
    Exit(True);
  case Signal of
    { Overflow and Underflow are derived from these in Python }
    sigOverflow: Result := S in [sigInexact, sigRounded];
    sigUnderflow: Result := S in [sigInexact, sigRounded, sigSubnormal];
  else
    Result := False;
  end;
end;

function EDecimalSignal.IsZeroDivisionError: Boolean;
begin
  { the two classes with a second base class outside of decimal }
  Result := Signal = sigDivisionByZero;
end;

function EDecimalSignal.IsTypeError: Boolean;
begin
  Result := Signal = sigFloatOperation;
end;

function RoundingName(R: TDecimalRounding): string;
begin
  Result := RoundingNames[R];
end;

function RoundingFromName(const S: string): TDecimalRounding;
var
  R: TDecimalRounding;
begin
  { the names are few, so a plain search will do }
  for R := Low(TDecimalRounding) to High(TDecimalRounding) do
    if RoundingNames[R] = S then
      Exit(R);
  raise PyRaise('TypeError', S + ': invalid rounding mode');
end;

function SignalName(S: TDecimalSignal): string;
begin
  Result := SignalNames[S];
end;

{ _condition_map }
function SignalOf(C: TDecimalCondition): TDecimalSignal;
begin
  case C of
    condClamped: Result := sigClamped;
    condDivisionByZero: Result := sigDivisionByZero;
    condInexact: Result := sigInexact;
    condOverflow: Result := sigOverflow;
    condRounded: Result := sigRounded;
    condUnderflow: Result := sigUnderflow;
    condSubnormal: Result := sigSubnormal;
    condFloatOperation: Result := sigFloatOperation;
  { the five kinds of invalid operations share one signal }
  else
    Result := sigInvalidOperation;
  end;
end;

{ ------------------------------------------------------------------ }
{ _dec_from_triple and constants                                       }
{ ------------------------------------------------------------------ }

function DecFromTriple(ASign: Integer; const ACoeff: string; AExp: Int64;
  AKind: TDecimalKind): TDecimal;
begin
  Result.Sign := ASign;
  Result.Digits := ACoeff;
  Result.Exponent := AExp;
  Result.Kind := AKind;
end;

function DecInfinity(ASign: Integer): TDecimal;
begin
  Result := DecFromTriple(ASign, '0', 0, dkInfinity);
end;

function DecNaN: TDecimal;
begin
  { no digits: a NaN without a payload }
  Result := DecFromTriple(0, '', 0, dkQNaN);
end;

function DecZero: TDecimal;
begin
  Result := DecFromTriple(0, '0', 0);
end;

function DecOne: TDecimal;
begin
  Result := DecFromTriple(0, '1', 0);
end;

function DecNegOne: TDecimal;
begin
  Result := DecFromTriple(1, '1', 0);
end;

function Decimal(V: Int64): TDecimal;
begin
  Result := DecimalFromBig(BI(V));
end;

function DecimalFromBig(const V: TBigNum): TDecimal;
begin
  if BigSign(V) >= 0 then
    Result.Sign := 0
  else
    Result.Sign := 1;
  Result.Exponent := 0;
  { the digits are those of the number without its sign }
  Result.Digits := BStr(BigAbs(V));
  Result.Kind := dkFinite;
end;

{ the number as three parts for the arithmetic, never special }
{ _WorkRep }
type
  TWorkRep = record
    Sign: Integer;
    Int: TBigNum;
    Exp: Int64;
  end;

function WorkRep(const D: TDecimal): TWorkRep;
begin
  Result.Sign := D.Sign;
  { the text of the digits becomes a large integer }
  Result.Int := BS(D.Digits);
  Result.Exp := D.Exponent;
end;

function DecFromWorkRep(const W: TWorkRep): TDecimal;
begin
  Result := DecFromTriple(W.Sign, BStr(W.Int), W.Exp);
end;

{ _normalize(op1, op2, prec) }
procedure NormalizeOps(var Op1, Op2: TWorkRep; Prec: Int64);
var
  TmpLen, OtherLen, E: Int64;

  procedure Work(var Tmp, Other: TWorkRep);
  begin
    TmpLen := BLen(Tmp.Int);
    OtherLen := BLen(Other.Int);
    { below this exponent the other number is only noise }
    E := Tmp.Exp + IMin(-1, TmpLen - Prec - 2);
    { so a 1 in its place gives the same rounded result }
    if OtherLen + Other.Exp - 1 < E then
    begin
      Other.Int := BI(1);
      Other.Exp := E;
    end;
    { now bring both to the smaller exponent }
    Tmp.Int := BMul(Tmp.Int, Pow10(Tmp.Exp - Other.Exp));
    Tmp.Exp := Other.Exp;
  end;

begin
  { the one with the larger exponent is the one to be scaled }
  if Op1.Exp < Op2.Exp then
    Work(Op2, Op1)
  else
    Work(Op1, Op2);
end;

{ ------------------------------------------------------------------ }
{ thread contexts                                                      }
{ ------------------------------------------------------------------ }

var
  { the contexts that this unit made and has to free }
  OwnedLock: TRTLCriticalSection;
  OwnedContexts: array of TDecimalContext;

threadvar
  { each thread has its own current context }
  CurrentContext: TDecimalContext;
  { what was current before each LocalContext, and what it made }
  LocalStack: array of TDecimalContext;
  LocalMade: array of TDecimalContext;

procedure Own(C: TDecimalContext);
begin
  { several threads may add contexts at the same time }
  EnterCriticalSection(OwnedLock);
  try
    SetLength(OwnedContexts, Length(OwnedContexts) + 1);
    OwnedContexts[High(OwnedContexts)] := C;
  finally
    LeaveCriticalSection(OwnedLock);
  end;
end;

function GetContext: TDecimalContext;
begin
  { the first use in this thread }
  if CurrentContext = nil then
  begin
    CurrentContext := TDecimalContext.Create;
    Own(CurrentContext);
  end;
  Result := CurrentContext;
end;

procedure SetContext(Ctx: TDecimalContext);
begin
  { the three templates must never be changed by calculations }
  if (Ctx = DefaultContext) or (Ctx = BasicContext) or
    (Ctx = ExtendedContext) then
  begin
    Ctx := Ctx.Copy;
    Ctx.ClearFlags;
    Own(Ctx);
  end;
  CurrentContext := Ctx;
end;

function LocalContext(Ctx: TDecimalContext): TDecimalContext;
var
  N: Integer;
begin
  if Ctx = nil then
    Ctx := GetContext;
  { always a copy, so changes inside end with the block }
  Result := Ctx.Copy;
  N := Length(LocalStack);
  SetLength(LocalStack, N + 1);
  SetLength(LocalMade, N + 1);
  { remember the old context }
  LocalStack[N] := GetContext;
  LocalMade[N] := Result;
  SetContext(Result);
end;

procedure EndLocalContext;
var
  N: Integer;
  Saved, Made: TDecimalContext;
begin
  N := Length(LocalStack);
  { each end needs a beginning }
  if N = 0 then
    raise PyRaise('RuntimeError', 'EndLocalContext without LocalContext');
  Saved := LocalStack[N - 1];
  Made := LocalMade[N - 1];
  SetLength(LocalStack, N - 1);
  SetLength(LocalMade, N - 1);
  { the old context is current again }
  SetContext(Saved);
  { the copy belongs to the block, nobody else may use it }
  if Made <> Saved then
    Made.Free;
end;

{ nil stands for the context of the thread }
function Ctx0(C: TDecimalContext): TDecimalContext; inline;
begin
  if C = nil then
    Result := GetContext
  else
    Result := C;
end;

{ ------------------------------------------------------------------ }
{ Context                                                              }
{ ------------------------------------------------------------------ }

constructor TDecimalContext.Create;
begin
  inherited Create;
  { new contexts are copies of the default one }
  if DefaultContext <> nil then
  begin
    FPrec := DefaultContext.FPrec;
    FRounding := DefaultContext.FRounding;
    FEmin := DefaultContext.FEmin;
    FEmax := DefaultContext.FEmax;
    FCapitals := DefaultContext.FCapitals;
    FClamp := DefaultContext.FClamp;
    Traps := DefaultContext.Traps;
  end
  { the default context itself is just being made }
  else
  begin
    FPrec := 28;
    FRounding := ROUND_HALF_EVEN;
    FEmin := -999999;
    FEmax := 999999;
    FCapitals := 1;
    FClamp := 0;
    Traps := [sigDivisionByZero, sigOverflow, sigInvalidOperation];
  end;
  Flags := [];
  { only copies made for internal steps ignore signals }
  IgnoredFlags := [];
end;

constructor TDecimalContext.CreateFull(APrec: Int64;
  ARounding: TDecimalRounding; AEmin, AEmax, ACapitals, AClamp: Int64;
  AFlags, ATraps: TDecimalSignals);
begin
  Create;
  { through the properties, so that the values are checked }
  Prec := APrec;
  FRounding := ARounding;
  Emin := AEmin;
  Emax := AEmax;
  Capitals := ACapitals;
  Clamp := AClamp;
  Flags := AFlags;
  Traps := ATraps;
end;

{ _set_integer_check }
procedure TDecimalContext.SetPrec(V: Int64);
begin
  if V < 1 then
    raise PyRaise('ValueError', SysUtils.Format('prec must be in [1, inf]. got: %d',
      [V]));
  FPrec := V;
end;

procedure TDecimalContext.SetEmin(V: Int64);
begin
  if V > 0 then
    raise PyRaise('ValueError', SysUtils.Format('Emin must be in [-inf, 0]. got: %d',
      [V]));
  FEmin := V;
end;

procedure TDecimalContext.SetEmax(V: Int64);
begin
  if V < 0 then
    raise PyRaise('ValueError', SysUtils.Format('Emax must be in [0, inf]. got: %d',
      [V]));
  FEmax := V;
end;

procedure TDecimalContext.SetCapitals(V: Int64);
begin
  if (V < 0) or (V > 1) then
    raise PyRaise('ValueError', SysUtils.Format('capitals must be in [0, 1]. got %d',
      [V]));
  FCapitals := V;
end;

procedure TDecimalContext.SetClamp(V: Int64);
begin
  if (V < 0) or (V > 1) then
    raise PyRaise('ValueError', SysUtils.Format('clamp must be in [0, 1]. got %d',
      [V]));
  FClamp := V;
end;

function TDecimalContext.GetRoundingName: string;
begin
  Result := RoundingNames[FRounding];
end;

procedure TDecimalContext.SetRoundingName(const V: string);
begin
  FRounding := RoundingFromName(V);
end;

function TDecimalContext.Repr: string;
var
  S: TDecimalSignal;
  Names: string;
begin
  Result := SysUtils.Format('Context(prec=%d, rounding=%s, Emin=%d, Emax=%d, ' +
    'capitals=%d, clamp=%d', [FPrec, RoundingNames[FRounding], FEmin, FEmax,
    FCapitals, FClamp]);
  { the names of the flags that are set, in the order of the type }
  Names := '';
  for S := Low(TDecimalSignal) to High(TDecimalSignal) do
    if S in Flags then
    begin
      if Names <> '' then
        Names := Names + ', ';
      Names := Names + SignalNames[S];
    end;
  Result := Result + ', flags=[' + Names + ']';
  { and the same for the traps }
  Names := '';
  for S := Low(TDecimalSignal) to High(TDecimalSignal) do
    if S in Traps then
    begin
      if Names <> '' then
        Names := Names + ', ';
      Names := Names + SignalNames[S];
    end;
  Result := Result + ', traps=[' + Names + '])';
end;

procedure TDecimalContext.ClearFlags;
begin
  Flags := [];
end;

procedure TDecimalContext.ClearTraps;
begin
  Traps := [];
end;

function TDecimalContext.Copy: TDecimalContext;
begin
  { the values are valid already, so no checks here }
  Result := TDecimalContext.Create;
  Result.FPrec := FPrec;
  Result.FRounding := FRounding;
  Result.FEmin := FEmin;
  Result.FEmax := FEmax;
  Result.FCapitals := FCapitals;
  Result.FClamp := FClamp;
  Result.Flags := Flags;
  Result.Traps := Traps;
  Result.IgnoredFlags := IgnoredFlags;
end;

function TDecimalContext.Etiny: Int64;
begin
  { the smallest exponent of a subnormal number }
  Result := FEmin - FPrec + 1;
end;

function TDecimalContext.Etop: Int64;
begin
  { the largest exponent of a number with all its digits }
  Result := FEmax - FPrec + 1;
end;

function FixNaN(const D: TDecimal; Ctx: TDecimalContext): TDecimal; forward;

type
  { what the caller gave along: nothing, a sign or a number }
  TRaiseArg = (raNone, raSign, raDec);

{ <condition>().handle(context, *args) }
function HandleCondition(Ctx: TDecimalContext; Cond: TDecimalCondition;
  ArgKind: TRaiseArg; ASign: Integer; const Arg: TDecimal): TDecimal;
begin
  case Cond of
    condInvalidOperation:
      { a signalling NaN goes on as a quiet one, with its payload }
      if ArgKind = raDec then
        Result := FixNaN(DecFromTriple(Arg.Sign, Arg.Digits, 0, dkQNaN), Ctx)
      else
        Result := DecNaN;
    condConversionSyntax, condDivisionImpossible, condDivisionUndefined,
    condInvalidContext:
      Result := DecNaN;
    condDivisionByZero:
      { the sign comes from the two operands }
      Result := DecInfinity(ASign);
    condOverflow:
      begin
        { these modes round away from the largest number }
        if Ctx.Rounding in [ROUND_HALF_UP, ROUND_HALF_EVEN, ROUND_HALF_DOWN,
          ROUND_UP] then
          Result := DecInfinity(ASign)
        { the others stop at the largest number, except towards infinity }
        else if ASign = 0 then
        begin
          if Ctx.Rounding = ROUND_CEILING then
            Result := DecInfinity(ASign)
          else
            Result := DecFromTriple(ASign, StrRep('9', Ctx.Prec),
              Ctx.Emax - Ctx.Prec + 1);
        end
        else
        begin
          if Ctx.Rounding = ROUND_FLOOR then
            Result := DecInfinity(ASign)
          else
            Result := DecFromTriple(ASign, StrRep('9', Ctx.Prec),
              Ctx.Emax - Ctx.Prec + 1);
        end;
      end;
  else
    { DecimalException.handle returns None; callers discard it }
    Result := DecNaN;
  end;
end;

{ from a signal back to the condition with the same name }
function SignalCondition(S: TDecimalSignal): TDecimalCondition;
begin
  case S of
    sigClamped: Result := condClamped;
    sigDivisionByZero: Result := condDivisionByZero;
    sigInexact: Result := condInexact;
    sigOverflow: Result := condOverflow;
    sigRounded: Result := condRounded;
    sigUnderflow: Result := condUnderflow;
    sigInvalidOperation: Result := condInvalidOperation;
    sigSubnormal: Result := condSubnormal;
  else
    Result := condFloatOperation;
  end;
end;

function DoRaiseError(Ctx: TDecimalContext; Cond: TDecimalCondition;
  HasExplanation: Boolean; const Explanation: string; ArgKind: TRaiseArg;
  ASign: Integer; const Arg: TDecimal): TDecimal;
var
  Error: TDecimalSignal;
  E: EDecimalSignal;
begin
  Error := SignalOf(Cond);
  { the context ignores this signal: just the result }
  if Error in Ctx.IgnoredFlags then
    Exit(HandleCondition(Ctx, SignalCondition(Error), ArgKind, ASign, Arg));
  { the flag is set even if the signal is not trapped }
  Include(Ctx.Flags, Error);
  { no trap: go on with a special value }
  if not (Error in Ctx.Traps) then
    Exit(HandleCondition(Ctx, Cond, ArgKind, ASign, Arg));
  if HasExplanation then
    E := EDecimalSignal.Create(Explanation)
  else
    { without a text Python shows the argument None }
    E := EDecimalSignal.Create('None');
  E.Signal := Error;
  raise E;
end;

function TDecimalContext.RaiseError(Cond: TDecimalCondition): TDecimal;
begin
  Result := DoRaiseError(Self, Cond, False, '', raNone, 0, DecNaN);
end;

function TDecimalContext.RaiseError(Cond: TDecimalCondition;
  const Explanation: string): TDecimal;
begin
  Result := DoRaiseError(Self, Cond, True, Explanation, raNone, 0, DecNaN);
end;

function TDecimalContext.RaiseErrorSign(Cond: TDecimalCondition;
  const Explanation: string; ASign: Integer): TDecimal;
begin
  Result := DoRaiseError(Self, Cond, True, Explanation, raSign, ASign,
    DecNaN);
end;

function RaiseErrorSignNoMsg(Ctx: TDecimalContext; Cond: TDecimalCondition;
  ASign: Integer): TDecimal;
{ the same without a text, for the two signals that have none }
begin
  Result := DoRaiseError(Ctx, Cond, False, '', raSign, ASign, DecNaN);
end;

function TDecimalContext.RaiseErrorArg(Cond: TDecimalCondition;
  const Explanation: string; const Arg: TDecimal): TDecimal;
begin
  Result := DoRaiseError(Self, Cond, True, Explanation, raDec, 0, Arg);
end;

{ ------------------------------------------------------------------ }
{ string parsing (Decimal.__new__ for str, _parser)                    }
{ ------------------------------------------------------------------ }

function IsPySpace(C: Char): Boolean;
begin
  { the separators of ASCII count as white space in Python }
  Result := C in [#9..#13, ' ', #$1C..#$1F];
end;

function PyStrip(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := Length(S);
  while (A <= B) and IsPySpace(S[A]) do
    Inc(A);
  while (B >= A) and IsPySpace(S[B]) do
    Dec(B);
  Result := System.Copy(S, A, B - A + 1);
end;

{ repr() of a str }
function PyStrRepr(const S: string): string;
var
  Q: Char;
  I: Integer;
  C: Char;
begin
  { double quotes only if that saves escaping }
  if (System.Pos('''', S) > 0) and (System.Pos('"', S) = 0) then
    Q := '"'
  else
    Q := '''';
  Result := Q;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    { the quote, the backslash and three control characters }
    if C = Q then
      Result := Result + '\' + C
    else if C = '\' then
      Result := Result + '\\'
    else if C = #9 then
      Result := Result + '\t'
    else if C = #10 then
      Result := Result + '\n'
    else if C = #13 then
      Result := Result + '\r'
    { other control characters in hexadecimal }
    else if (C < ' ') or (C = #127) then
      Result := Result + '\x' + LowerCase(IntToHex(Ord(C), 2))
    else
      Result := Result + C;
  end;
  Result := Result + Q;
end;

function IsDigitCh(C: Char): Boolean; inline;
begin
  Result := C in ['0'..'9'];
end;

{ the _parser regular expression; False when it does not match }
function ParseDecimalText(const Text: string; out D: TDecimal): Boolean;
var
  S, L, IntPart, FracPart, ExpPart, Diag: string;
  P, N, Q: Integer;
  ExpV, Dummy: Int64;
  Signal: Boolean;
  Neg, ExpNeg: Boolean;
begin
  Result := False;
  S := Text;
  N := Length(S);
  P := 1;
  Neg := False;
  if (P <= N) and (S[P] in ['+', '-']) then
  begin
    Neg := S[P] = '-';
    Inc(P);
  end;
  { the rest in lower case, for the names further down }
  L := LowerCase(System.Copy(S, P, MaxInt));
  { a digit, or a point followed by a digit }
  if (P <= N) and (IsDigitCh(S[P]) or ((S[P] = '.') and (P < N) and
    IsDigitCh(S[P + 1]))) then
  begin
    Q := P;
    while (P <= N) and IsDigitCh(S[P]) do
      Inc(P);
    IntPart := System.Copy(S, Q, P - Q);
    FracPart := '';
    { a point without digits after it is allowed, as in "1." }
    if (P <= N) and (S[P] = '.') then
    begin
      Inc(P);
      Q := P;
      while (P <= N) and IsDigitCh(S[P]) do
        Inc(P);
      FracPart := System.Copy(S, Q, P - Q);
    end;
    ExpV := 0;
    { the exponent }
    if (P <= N) and (S[P] in ['e', 'E']) then
    begin
      Inc(P);
      ExpNeg := False;
      if (P <= N) and (S[P] in ['+', '-']) then
      begin
        ExpNeg := S[P] = '-';
        Inc(P);
      end;
      Q := P;
      while (P <= N) and IsDigitCh(S[P]) do
        Inc(P);
      { an "e" without any digit is not allowed }
      if P = Q then
        Exit;
      { zeros in front do not count for the length }
      ExpPart := LStrip0(System.Copy(S, Q, P - Q));
      if (Length(ExpPart) > 19) or ((ExpPart <> '') and
        not TryStrToInt64(ExpPart, ExpV)) or (ExpV > ExpLimit) then
        raise PyRaise('OverflowError', 'exponent out of range');
      if ExpNeg then
        ExpV := -ExpV;
    end;
    { something is left over }
    if P <= N then
      Exit;
    D.Sign := Ord(Neg);
    { the digits without the point and without zeros in front }
    D.Digits := LStrip0(IntPart + FracPart);
    if D.Digits = '' then
      D.Digits := '0';
    { the digits after the point lower the exponent }
    D.Exponent := ExpV - Length(FracPart);
    D.Kind := dkFinite;
    Exit(True);
  end;
  if (L = 'inf') or (L = 'infinity') then
  begin
    D := DecInfinity(Ord(Neg));
    Exit(True);
  end;
  { an "s" in front means a signalling NaN }
  Signal := (L <> '') and (L[1] = 's');
  if Signal then
    Delete(L, 1, 1);
  if System.Copy(L, 1, 3) <> 'nan' then
    Exit;
  Diag := System.Copy(L, 4, MaxInt);
  { only digits may follow; they are the payload }
  for Q := 1 to Length(Diag) do
    if not IsDigitCh(Diag[Q]) then
      Exit;
  Dummy := 0;
  D.Sign := Ord(Neg);
  D.Digits := LStrip0(Diag);
  D.Exponent := Dummy;
  if Signal then
    D.Kind := dkSNaN
  else
    D.Kind := dkQNaN;
  Result := True;
end;

function Decimal(const S: string; Ctx: TDecimalContext): TDecimal;
begin
  { white space around and underscores between do not matter }
  if not ParseDecimalText(StringReplace(PyStrip(S), '_', '', [rfReplaceAll]),
    Result) then
    { an invalid text signals and gives NaN if that is not trapped }
    Result := Ctx0(Ctx).RaiseError(condConversionSyntax,
      'Invalid literal for Decimal: ' + PyStrRepr(S));
end;

function DecimalFromTuple(ASign: Integer; const ADigits: array of Integer;
  AExp: Int64): TDecimal;
var
  I: Integer;
  Started: Boolean;
begin
  if not (ASign in [0, 1]) then
    raise PyRaise('ValueError', 'Invalid sign.  The first value in the ' +
      'tuple should be an integer; either 0 for a positive number or 1 ' +
      'for a negative number.');
  Result.Sign := ASign;
  Result.Digits := '';
  Started := False;
  for I := 0 to High(ADigits) do
    { each number must be a single digit }
    if (ADigits[I] >= 0) and (ADigits[I] <= 9) then
    begin
      { leave out zeros in front }
      if Started or (ADigits[I] <> 0) then
      begin
        Result.Digits := Result.Digits + Chr(Ord('0') + ADigits[I]);
        Started := True;
      end;
    end
    else
      raise PyRaise('ValueError', 'The second value in the tuple must be ' +
        'composed of integers in the range 0 through 9.');
  { only zeros, or no digits at all }
  if Result.Digits = '' then
    Result.Digits := '0';
  Result.Exponent := AExp;
  Result.Kind := dkFinite;
end;

function DecimalFromTuple(ASign: Integer; const ADigits: array of Integer;
  AMarker: Char): TDecimal;
var
  I: Integer;
  Started: Boolean;
begin
  if not (ASign in [0, 1]) then
    raise PyRaise('ValueError', 'Invalid sign.  The first value in the ' +
      'tuple should be an integer; either 0 for a positive number or 1 ' +
      'for a negative number.');
  Result.Sign := ASign;
  Result.Exponent := 0;
  { F stands for infinity, whatever the digits are }
  if AMarker = 'F' then
  begin
    Result.Digits := '0';
    Result.Kind := dkInfinity;
    Exit;
  end;
  Result.Digits := '';
  Started := False;
  for I := 0 to High(ADigits) do
    if (ADigits[I] >= 0) and (ADigits[I] <= 9) then
    begin
      { leave out zeros in front }
      if Started or (ADigits[I] <> 0) then
      begin
        Result.Digits := Result.Digits + Chr(Ord('0') + ADigits[I]);
        Started := True;
      end;
    end
    else
      raise PyRaise('ValueError', 'The second value in the tuple must be ' +
        'composed of integers in the range 0 through 9.');
  { n and N stand for the two kinds of NaN }
  if AMarker = 'n' then
    Result.Kind := dkQNaN
  else if AMarker = 'N' then
    Result.Kind := dkSNaN
  else
    raise PyRaise('ValueError', 'The third value in the tuple must be an ' +
      'integer, or one of the strings ''F'', ''n'', ''N''.');
end;

{ Decimal.from_float }
function DecimalFromFloat(F: Double): TDecimal;
var
  Bits: UInt64;
  ASign: Integer;
  N, D: TBigNum;
  K: Int64;
  Mant: UInt64;
  E: Integer;
begin
  { the 64 bits of the number: sign, exponent, fraction }
  Move(F, Bits, SizeOf(Bits));
  { all bits of the exponent set: infinity or NaN }
  if ((Bits shr 52) and $7FF) = $7FF then
  begin
    if (Bits and ((UInt64(1) shl 52) - 1)) <> 0 then
      { repr(f) is 'nan' whatever the sign bit }
      Exit(DecFromTriple(0, '', 0, dkQNaN));
    Exit(DecInfinity(Ord((Bits shr 63) <> 0)));
  end;
  ASign := Ord((Bits shr 63) <> 0);
  { abs(f).as_integer_ratio(): n / d with d a power of two }
  Mant := Bits and ((UInt64(1) shl 52) - 1);
  E := Integer((Bits shr 52) and $7FF);
  { subnormal numbers lack the hidden leading bit }
  if E = 0 then
    E := 1
  else
    Mant := Mant or (UInt64(1) shl 52);
  { the exponent for a mantissa without a point }
  E := E - 1075;
  if Mant = 0 then
  begin
    N := BI(0);
    K := 0;
  end
  else
  begin
    { make the denominator as small as possible }
    while (Mant and 1) = 0 do
    begin
      Mant := Mant shr 1;
      Inc(E);
    end;
    N := BigFromUInt64(Mant);
    { a whole number }
    if E >= 0 then
    begin
      N := BigShl(N, E);
      K := 0;
    end
    { a real fraction, with 2^K below }
    else
      K := -E;
  end;
  { k = d.bit_length() - 1; coeff = n * 5**k }
  D := BigPow(BI(5), UInt64(K));
  Result := DecFromTriple(ASign, BStr(BMul(N, D)), -K);
end;

{ for whole numbers, as from_float also takes an int }
function DecimalFromFloat(const F: TBigNum): TDecimal;
begin
  Result := DecimalFromBig(F);
end;

function DecimalFromFloatValue(F: Double; Ctx: TDecimalContext): TDecimal;
begin
  { sets the flag, or raises if the signal is trapped }
  Ctx0(Ctx).RaiseError(condFloatOperation,
    'strict semantics for mixing floats and Decimals are enabled');
  Result := DecimalFromFloat(F);
end;

function CLocaleConv: TDecimalLocaleConv;
begin
  { the locale named C has no groups }
  Result.DecimalPoint := '.';
  Result.ThousandsSep := '';
  SetLength(Result.Grouping, 0);
end;

{ ------------------------------------------------------------------ }
{ Decimal: rounding, _fix and helpers                                  }
{ ------------------------------------------------------------------ }

function DecIsTrue(const D: TDecimal): Boolean; inline;
begin
  { only a finite zero counts as false }
  Result := (D.Kind <> dkFinite) or (D.Digits <> '0');
end;

function FixNaN(const D: TDecimal; Ctx: TDecimalContext): TDecimal;
var
  Payload: string;
  MaxPayloadLen: Int64;
begin
  Payload := D.Digits;
  { the payload may only be as long as the context allows }
  MaxPayloadLen := Ctx.Prec - Ctx.Clamp;
  if Length(Payload) > MaxPayloadLen then
  begin
    { the last digits are kept }
    Payload := LStrip0(SliceFrom(Payload, Length(Payload) - MaxPayloadLen));
    Exit(DecFromTriple(D.Sign, Payload, D.Exponent, D.Kind));
  end;
  Result := D;
end;

{ -1: cut off, 0: exact, 1: cut off and add 1 to the last digit }
{ the _round_* functions }
function RoundDown(const D: TDecimal; Prec: Int64): Integer;
begin
  { only zeros are cut off, so nothing changes }
  if AllZeros(D.Digits, Prec) then
    Result := 0
  else
    Result := -1;
end;

function RoundHalfUp(const D: TDecimal; Prec: Int64): Integer;
begin
  { the first digit that is cut off decides }
  if D.Digits[Prec + 1] in ['5'..'9'] then
    Result := 1
  else if AllZeros(D.Digits, Prec) then
    Result := 0
  else
    Result := -1;
end;

function PickRounding(const D: TDecimal; Prec: Int64;
  Mode: TDecimalRounding): Integer;
begin
  { up is the opposite of down: a lost digit means one more }
  case Mode of
    ROUND_DOWN:
      Result := RoundDown(D, Prec);
    ROUND_UP:
      Result := -RoundDown(D, Prec);
    ROUND_HALF_UP:
      Result := RoundHalfUp(D, Prec);
    ROUND_HALF_DOWN:
      { exactly in the middle: down }
      if ExactHalf(D.Digits, Prec) then
        Result := -1
      else
        Result := RoundHalfUp(D, Prec);
    ROUND_HALF_EVEN:
      { exactly in the middle: towards the even digit }
      if ExactHalf(D.Digits, Prec) and ((Prec = 0) or
        (D.Digits[Prec] in ['0', '2', '4', '6', '8'])) then
        Result := -1
      else
        Result := RoundHalfUp(D, Prec);
    ROUND_CEILING:
      { towards plus infinity, so the sign matters }
      if D.Sign <> 0 then
        Result := RoundDown(D, Prec)
      else
        Result := -RoundDown(D, Prec);
    ROUND_FLOOR:
      { towards minus infinity }
      if D.Sign = 0 then
        Result := RoundDown(D, Prec)
      else
        Result := -RoundDown(D, Prec);
  else
    { ROUND_05UP }
    { away from zero only if the last digit is 0 or 5 }
    if (Prec <> 0) and not (D.Digits[Prec] in ['0', '5']) then
      Result := RoundDown(D, Prec)
    else
      Result := -RoundDown(D, Prec);
  end;
end;

{ adds 1 to a row of digits; may become one digit longer }
function IncDigits(const Coeff: string): string;
begin
  Result := BStr(BAdd(BS(Coeff), BI(1)));
end;

{ fits a number into the limits of its context }
{ _fix }
function Fix(const D0: TDecimal; Ctx: TDecimalContext): TDecimal;
var
  D: TDecimal;
  LEtiny, LEtop, ExpMax, NewExp, ExpMin, NDigits: Int64;
  SelfIsSubnormal: Boolean;
  Changed: Integer;
  Coeff: string;
  Ans: TDecimal;
begin
  D := D0;
  { infinity stays, a NaN may have to lose digits }
  if D.Kind <> dkFinite then
  begin
    if D.Kind in [dkQNaN, dkSNaN] then
      Exit(FixNaN(D, Ctx));
    Exit(D);
  end;
  { the limits for the exponent }
  LEtiny := Ctx.Etiny;
  LEtop := Ctx.Etop;
  { a zero needs only an exponent within the limits }
  if not DecIsTrue(D) then
  begin
    if Ctx.Clamp <> 0 then
      ExpMax := LEtop
    else
      ExpMax := Ctx.Emax;
    NewExp := IMin(IMax(D.Exponent, LEtiny), ExpMax);
    if NewExp <> D.Exponent then
    begin
      Ctx.RaiseError(condClamped);
      Exit(DecFromTriple(D.Sign, '0', NewExp));
    end;
    Exit(D);
  end;
  { the exponent that leaves exactly Prec digits }
  ExpMin := Length(D.Digits) + D.Exponent - Ctx.Prec;
  { too large even after rounding }
  if ExpMin > LEtop then
  begin
    Ans := Ctx.RaiseErrorSign(condOverflow, 'above Emax', D.Sign);
    Ctx.RaiseError(condInexact);
    Ctx.RaiseError(condRounded);
    Exit(Ans);
  end;
  { so small that fewer digits are left }
  SelfIsSubnormal := ExpMin < LEtiny;
  if SelfIsSubnormal then
    ExpMin := LEtiny;
  { there are digits to be cut off }
  if D.Exponent < ExpMin then
  begin
    { how many digits stay }
    NDigits := Length(D.Digits) + D.Exponent - ExpMin;
    { all digits are far below the last place }
    if NDigits < 0 then
    begin
      { any small number rounds the same way }
      D := DecFromTriple(D.Sign, '1', ExpMin - 1);
      NDigits := 0;
    end;
    Changed := PickRounding(D, NDigits, Ctx.Rounding);
    Coeff := SliceTo(D.Digits, NDigits);
    if Coeff = '' then
      Coeff := '0';
    { round away from zero }
    if Changed > 0 then
    begin
      Coeff := IncDigits(Coeff);
      { for example 999 becomes 1000, which is one digit too long }
      if Length(Coeff) > Ctx.Prec then
      begin
        Coeff := SliceTo(Coeff, -1);
        Inc(ExpMin);
      end;
    end;
    { rounding may have made it too large }
    if ExpMin > LEtop then
      Ans := Ctx.RaiseErrorSign(condOverflow, 'above Emax', D.Sign)
    else
      Ans := DecFromTriple(D.Sign, Coeff, ExpMin);
    { the signals in the order of the original }
    if (Changed <> 0) and SelfIsSubnormal then
      Ctx.RaiseError(condUnderflow);
    if SelfIsSubnormal then
      Ctx.RaiseError(condSubnormal);
    if Changed <> 0 then
      Ctx.RaiseError(condInexact);
    Ctx.RaiseError(condRounded);
    { rounded down to zero }
    if not DecIsTrue(Ans) then
      Ctx.RaiseError(condClamped);
    Exit(Ans);
  end;
  if SelfIsSubnormal then
    Ctx.RaiseError(condSubnormal);
  { with clamp, a large exponent is changed into zeros }
  if (Ctx.Clamp = 1) and (D.Exponent > LEtop) then
  begin
    Ctx.RaiseError(condClamped);
    Exit(DecFromTriple(D.Sign, D.Digits + StrRep('0', D.Exponent - LEtop),
      LEtop));
  end;
  { nothing had to be changed }
  Result := D;
end;

{ the same value with the exponent AExp, without any limits }
{ _rescale }
function Rescale(const D0: TDecimal; AExp: Int64;
  Mode: TDecimalRounding): TDecimal;
var
  D: TDecimal;
  NDigits: Int64;
  Changed: Integer;
  Coeff: string;
begin
  D := D0;
  if D.Kind <> dkFinite then
    Exit(D);
  if not DecIsTrue(D) then
    Exit(DecFromTriple(D.Sign, '0', AExp));
  { more digits: fill up with zeros }
  if D.Exponent >= AExp then
    Exit(DecFromTriple(D.Sign, D.Digits + StrRep('0', D.Exponent - AExp),
      AExp));
  { fewer digits: how many stay }
  NDigits := Length(D.Digits) + D.Exponent - AExp;
  { all digits are far below the last place }
  if NDigits < 0 then
  begin
    D := DecFromTriple(D.Sign, '1', AExp - 1);
    NDigits := 0;
  end;
  Changed := PickRounding(D, NDigits, Mode);
  Coeff := SliceTo(D.Digits, NDigits);
  if Coeff = '' then
    Coeff := '0';
  { round away from zero }
  if Changed = 1 then
    Coeff := IncDigits(Coeff);
  Result := DecFromTriple(D.Sign, Coeff, AExp);
end;

{ the exponent of the first digit }
function DecAdjusted(const D: TDecimal): Int64; inline;
begin
  if D.Kind <> dkFinite then
    Result := 0
  else
    Result := D.Exponent + Length(D.Digits) - 1;
end;

{ _round(places, rounding) }
function RoundPlaces(const D: TDecimal; Places: Int64;
  Mode: TDecimalRounding): TDecimal;
begin
  if Places <= 0 then
    raise PyRaise('ValueError', 'argument should be at least 1 in _round');
  if (D.Kind <> dkFinite) or not DecIsTrue(D) then
    Exit(D);
  Result := Rescale(D, DecAdjusted(D) + 1 - Places, Mode);
  { rounding gave one digit more, for example 9.99 becomes 10.0 }
  if DecAdjusted(Result) <> DecAdjusted(D) then
    Result := Rescale(Result, DecAdjusted(Result) + 1 - Places, Mode);
end;

{ _check_nans: True when a NaN result was produced in Ans }
function CheckNans(const A: TDecimal; const B: TDecimal; HasB: Boolean;
  Ctx: TDecimalContext; out Ans: TDecimal): Boolean;
var
  SelfIsNaN, OtherIsNaN: Integer;
begin
  SelfIsNaN := A.IsNaNCode;
  if HasB then
    OtherIsNaN := B.IsNaNCode
  else
    OtherIsNaN := 0;
  Result := (SelfIsNaN <> 0) or (OtherIsNaN <> 0);
  if not Result then
    Exit;
  Ctx := Ctx0(Ctx);
  { a signalling NaN comes first, and the left one before the right }
  if SelfIsNaN = 2 then
    Ans := Ctx.RaiseErrorArg(condInvalidOperation, 'sNaN', A)
  else if OtherIsNaN = 2 then
    Ans := Ctx.RaiseErrorArg(condInvalidOperation, 'sNaN', B)
  { a quiet NaN goes on as the result }
  else if SelfIsNaN <> 0 then
    Ans := FixNaN(A, Ctx)
  else
    Ans := FixNaN(B, Ctx);
  { so the result itself tells Python that there was one }
  { a NaN result is always truthy }
end;

function CheckNans1(const A: TDecimal; Ctx: TDecimalContext;
  out Ans: TDecimal): Boolean;
begin
  Result := CheckNans(A, A, False, Ctx, Ans);
end;

{ every NaN signals here, not only the signalling ones }
{ _compare_check_nans }
function CompareCheckNans(const A, B: TDecimal; Ctx: TDecimalContext;
  out Ans: TDecimal): Boolean;
begin
  Ctx := Ctx0(Ctx);
  Result := False;
  if (A.Kind <> dkFinite) or (B.Kind <> dkFinite) then
  begin
    Result := True;
    if A.Kind = dkSNaN then
      Ans := Ctx.RaiseErrorArg(condInvalidOperation,
        'comparison involving sNaN', A)
    else if B.Kind = dkSNaN then
      Ans := Ctx.RaiseErrorArg(condInvalidOperation,
        'comparison involving sNaN', B)
    else if A.Kind = dkQNaN then
      Ans := Ctx.RaiseErrorArg(condInvalidOperation,
        'comparison involving NaN', A)
    else if B.Kind = dkQNaN then
      Ans := Ctx.RaiseErrorArg(condInvalidOperation,
        'comparison involving NaN', B)
    { only infinities, which can be compared }
    else
      Result := False;
  end;
end;

function IsInteger(const D: TDecimal): Boolean;
var
  Rest: string;
begin
  if D.Kind <> dkFinite then
    Exit(False);
  if D.Exponent >= 0 then
    Exit(True);
  { all digits after the point must be zeros }
  Rest := SliceFrom(D.Digits, D.Exponent);
  Result := Rest = StrRep('0', Length(Rest));
end;

function IsEven(const D: TDecimal): Boolean;
var
  Idx: Int64;
begin
  { zero, or a zero in the last place before the point }
  if (not DecIsTrue(D)) or (D.Exponent > 0) then
    Exit(True);
  { the digit in front of the point }
  Idx := -1 + D.Exponent;
  Idx := Length(D.Digits) + Idx;
  if Idx < 0 then
    raise PyRaise('IndexError', 'string index out of range');
  Result := D.Digits[Idx + 1] in ['0', '2', '4', '6', '8'];
end;

{ int(d) for a finite d }
function DecToBig(const D: TDecimal): TBigNum;
var
  S: string;
begin
  { append the zeros }
  if D.Exponent >= 0 then
    Result := BMul(BS(D.Digits), Pow10(D.Exponent))
  else
  begin
    { cut off the digits after the point }
    S := SliceTo(D.Digits, D.Exponent);
    if S = '' then
      S := '0';
    Result := BS(S);
  end;
  if D.Sign = 1 then
    Result := BigNeg(Result);
end;

{ int(d) as an Int64 range check against lo..hi; False when outside }
function DecIntInRange(const D: TDecimal; Lo, Hi: Int64;
  out V: Int64): Boolean;
var
  B: TBigNum;
begin
  B := DecToBig(D);
  { compare as large numbers, so that nothing can wrap }
  Result := (BCmpI(B, Lo) >= 0) and (BCmpI(B, Hi) <= 0);
  if Result then
    V := BToI(B);
end;

function BigPowMod(Base, E: TBigNum; const M: TBigNum): TBigNum;
begin
  { pow(base, e, m): square and multiply }
  Result := BMod(BI(1), M);
  Base := BMod(Base, M);
  while not BIsZero(E) do
  begin
    if BIsOdd(E) then
      Result := BMod(BMul(Result, Base), M);
    E := BigShr(E, 1);
    { the last squaring would not be used }
    if not BIsZero(E) then
      Base := BMod(BMul(Base, Base), M);
  end;
end;

var
  { the inverse of 10 for the modulus of the hash }
  PyHash10Inv: TBigNum;
  PyHash10InvReady: Boolean = False;

{ ------------------------------------------------------------------ }
{ Decimal methods                                                      }
{ ------------------------------------------------------------------ }

function TDecimal.IsSpecial: Boolean;
begin
  Result := Kind <> dkFinite;
end;

function TDecimal.IsNaNCode: Integer;
begin
  { 1 for a quiet and 2 for a signalling NaN }
  case Kind of
    dkQNaN: Result := 1;
    dkSNaN: Result := 2;
  else
    Result := 0;
  end;
end;

function TDecimal.IsInfinityCode: Integer;
begin
  if Kind = dkInfinity then
  begin
    if Sign <> 0 then
      Result := -1
    else
      Result := 1;
  end
  else
    Result := 0;
end;

function TDecimal.IsTrue: Boolean;
begin
  Result := DecIsTrue(Self);
end;

function TDecimal.Cmp(const Other: TDecimal): Integer;
var
  SelfInf, OtherInf: Integer;
  SelfAdj, OtherAdj: Int64;
  SelfPadded, OtherPadded: string;
  SgnSelf: Integer;
begin
  { the callers have dealt with NaN before }
  if (Kind <> dkFinite) or (Other.Kind <> dkFinite) then
  begin
    SelfInf := IsInfinityCode;
    OtherInf := Other.IsInfinityCode;
    if SelfInf = OtherInf then
      Exit(0)
    else if SelfInf < OtherInf then
      Exit(-1)
    else
      Exit(1);
  end;
  { for the case that only the sign decides }
  if Sign = 0 then SgnSelf := 1 else SgnSelf := -1;
  { zeros are equal, whatever their sign }
  if not DecIsTrue(Self) then
  begin
    if not DecIsTrue(Other) then
      Exit(0);
    if Other.Sign = 0 then
      Exit(-1)
    else
      Exit(1);
  end;
  if not DecIsTrue(Other) then
    Exit(SgnSelf);
  { a negative number is below a positive one }
  if Other.Sign < Sign then
    Exit(-1);
  if Sign < Other.Sign then
    Exit(1);
  SelfAdj := DecAdjusted(Self);
  OtherAdj := DecAdjusted(Other);
  { the same size: compare the digits, filled up to the same length }
  if SelfAdj = OtherAdj then
  begin
    SelfPadded := Digits + StrRep('0', Exponent - Other.Exponent);
    OtherPadded := Other.Digits + StrRep('0', Other.Exponent - Exponent);
    if SelfPadded = OtherPadded then
      Result := 0
    else if SelfPadded < OtherPadded then
      { for negative numbers the order is the other way round }
      Result := -SgnSelf
    else
      Result := SgnSelf;
  end
  { more digits before the point }
  else if SelfAdj > OtherAdj then
    Result := SgnSelf
  else
    Result := -SgnSelf;
end;

function TDecimal.Eq(const Other: TDecimal; Ctx: TDecimalContext): Boolean;
var
  Ans: TDecimal;
begin
  { NaN is equal to nothing, not even to itself }
  if CheckNans(Self, Other, True, Ctx, Ans) then
    Exit(False);
  Result := Cmp(Other) = 0;
end;

function TDecimal.Ne(const Other: TDecimal; Ctx: TDecimalContext): Boolean;
begin
  Result := not Eq(Other, Ctx);
end;

function TDecimal.Lt(const Other: TDecimal; Ctx: TDecimalContext): Boolean;
var
  Ans: TDecimal;
begin
  { with a NaN every order is false }
  if CompareCheckNans(Self, Other, Ctx, Ans) then
    Exit(False);
  Result := Cmp(Other) < 0;
end;

function TDecimal.Le(const Other: TDecimal; Ctx: TDecimalContext): Boolean;
var
  Ans: TDecimal;
begin
  if CompareCheckNans(Self, Other, Ctx, Ans) then
    Exit(False);
  Result := Cmp(Other) <= 0;
end;

function TDecimal.Gt(const Other: TDecimal; Ctx: TDecimalContext): Boolean;
var
  Ans: TDecimal;
begin
  if CompareCheckNans(Self, Other, Ctx, Ans) then
    Exit(False);
  Result := Cmp(Other) > 0;
end;

function TDecimal.Ge(const Other: TDecimal; Ctx: TDecimalContext): Boolean;
var
  Ans: TDecimal;
begin
  if CompareCheckNans(Self, Other, Ctx, Ans) then
    Exit(False);
  Result := Cmp(Other) >= 0;
end;

{ _convert_for_comparison with a float operand }
function FloatOperand(F: Double; Equality: Boolean): TDecimal;
var
  C: TDecimalContext;
begin
  C := GetContext;
  { == between a float and a Decimal only sets the flag }
  if Equality then
    Include(C.Flags, sigFloatOperation)
  { the other operators may raise }
  else
    C.RaiseError(condFloatOperation,
      'strict semantics for mixing floats and Decimals are enabled');
  Result := DecimalFromFloat(F);
end;

function TDecimal.EqFloat(F: Double): Boolean;
begin
  Result := Eq(FloatOperand(F, True));
end;

function TDecimal.LtFloat(F: Double): Boolean;
begin
  Result := Lt(FloatOperand(F, False));
end;

function TDecimal.LeFloat(F: Double): Boolean;
begin
  Result := Le(FloatOperand(F, False));
end;

function TDecimal.GtFloat(F: Double): Boolean;
begin
  Result := Gt(FloatOperand(F, False));
end;

function TDecimal.GeFloat(F: Double): Boolean;
begin
  Result := Ge(FloatOperand(F, False));
end;

{ _convert_for_comparison with a Rational operand }
procedure FractionOperands(const D: TDecimal; const F: TFraction;
  out A, B: TDecimal);
begin
  { compare d * denominator with the numerator, so nothing is lost }
  if D.Kind = dkFinite then
    A := DecFromTriple(D.Sign, BStr(BMul(BS(D.Digits), F.Den)), D.Exponent)
  else
    A := D;
  B := DecimalFromBig(F.Num);
end;

function TDecimal.EqFraction(const F: TFraction): Boolean;
var
  A, B: TDecimal;
begin
  FractionOperands(Self, F, A, B);
  Result := A.Eq(B);
end;

function TDecimal.LtFraction(const F: TFraction): Boolean;
var
  A, B: TDecimal;
begin
  FractionOperands(Self, F, A, B);
  Result := A.Lt(B);
end;

function TDecimal.LeFraction(const F: TFraction): Boolean;
var
  A, B: TDecimal;
begin
  FractionOperands(Self, F, A, B);
  Result := A.Le(B);
end;

function TDecimal.GtFraction(const F: TFraction): Boolean;
var
  A, B: TDecimal;
begin
  FractionOperands(Self, F, A, B);
  Result := A.Gt(B);
end;

function TDecimal.GeFraction(const F: TFraction): Boolean;
var
  A, B: TDecimal;
begin
  FractionOperands(Self, F, A, B);
  Result := A.Ge(B);
end;

function TDecimal.Compare(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
begin
  { the test for a NaN, written as in Python }
  if (Kind <> dkFinite) or (DecIsTrue(Other) and (Other.Kind <> dkFinite)) then
    if CheckNans(Self, Other, True, Ctx, Ans) then
      Exit(Ans);
  { -1, 0 or 1 as a Decimal }
  Result := Decimal(Cmp(Other));
end;

function TDecimal.CompareSignal(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
begin
  { differs from Compare: a quiet NaN signals too }
  if CompareCheckNans(Self, Other, Ctx, Ans) then
    Exit(Ans);
  Result := Compare(Other, Ctx);
end;

function TDecimal.CompareTotal(const Other: TDecimal): TDecimal;
var
  ASign, SelfNaN, OtherNaN, C: Integer;
begin
  { negative ones come before positive ones, even with zeros }
  if (Sign <> 0) and (Other.Sign = 0) then
    Exit(DecNegOne);
  if (Sign = 0) and (Other.Sign <> 0) then
    Exit(DecOne);
  ASign := Sign;
  SelfNaN := IsNaNCode;
  OtherNaN := Other.IsNaNCode;
  { NaNs lie beyond infinity }
  if (SelfNaN <> 0) or (OtherNaN <> 0) then
  begin
    if SelfNaN = OtherNaN then
    begin
      { (len(int), int) tuple comparison }
      { the payloads are compared as numbers, the longer one is larger }
      if Length(Digits) <> Length(Other.Digits) then
      begin
        if Length(Digits) < Length(Other.Digits) then C := -1 else C := 1;
      end
      else if Digits < Other.Digits then
        C := -1
      else if Digits > Other.Digits then
        C := 1
      else
        C := 0;
      { among negative numbers the order is the other way round }
      if C < 0 then
      begin
        if ASign <> 0 then Exit(DecOne) else Exit(DecNegOne);
      end;
      if C > 0 then
      begin
        if ASign <> 0 then Exit(DecNegOne) else Exit(DecOne);
      end;
      Exit(DecZero);
    end;
    { a quiet NaN lies further out than a signalling one }
    if ASign <> 0 then
    begin
      if SelfNaN = 1 then Exit(DecNegOne);
      if OtherNaN = 1 then Exit(DecOne);
      if SelfNaN = 2 then Exit(DecNegOne);
      if OtherNaN = 2 then Exit(DecOne);
    end
    else
    begin
      if SelfNaN = 1 then Exit(DecOne);
      if OtherNaN = 1 then Exit(DecNegOne);
      if SelfNaN = 2 then Exit(DecOne);
      if OtherNaN = 2 then Exit(DecNegOne);
    end;
  end;
  if Lt(Other) then
    Exit(DecNegOne);
  if Gt(Other) then
    Exit(DecOne);
  { equal in value: the smaller exponent comes first }
  if Exponent < Other.Exponent then
  begin
    if ASign <> 0 then Exit(DecOne) else Exit(DecNegOne);
  end;
  if Exponent > Other.Exponent then
  begin
    if ASign <> 0 then Exit(DecNegOne) else Exit(DecOne);
  end;
  Result := DecZero;
end;

function TDecimal.CompareTotalMag(const Other: TDecimal): TDecimal;
begin
  Result := CopyAbs.CompareTotal(Other.CopyAbs);
end;

function TDecimal.Hash: Int64;
var
  ExpHash, H, M: TBigNum;
begin
  if Kind <> dkFinite then
  begin
    { a hash is asked for in dicts, where signals make no sense }
    if Kind = dkSNaN then
      raise PyRaise('TypeError', 'Cannot hash a signaling NaN value.');
    if Kind = dkQNaN then
      Exit(0);
    if Sign <> 0 then
      Exit(-PyHashInf)
    else
      Exit(PyHashInf);
  end;
  { the hash of a fraction is taken modulo a prime number }
  M := BI(PyHashModulus);
  if not PyHash10InvReady then
  begin
    { 10^(p-2) is the inverse of 10 modulo a prime p }
    PyHash10Inv := BigPowMod(BI(10), BI(PyHashModulus - 2), M);
    PyHash10InvReady := True;
  end;
  { 10^e modulo p, also for negative exponents }
  if Exponent >= 0 then
    ExpHash := BigPowMod(BI(10), BI(Exponent), M)
  else
    ExpHash := BigPowMod(PyHash10Inv, BI(-Exponent), M);
  { equal numbers get the same hash, whatever their type }
  H := BMod(BMul(BS(Digits), ExpHash), M);
  Result := BToI(H);
  if not Ge(DecZero) then
    Result := -Result;
  { -1 means an error in C, so Python never uses it as a hash }
  if Result = -1 then
    Result := -2;
end;

function TDecimal.AsTuple: TDecimalTuple;
var
  I: Integer;
begin
  { the parts as Python's as_tuple() gives them }
  Result.Sign := Sign;
  SetLength(Result.Digits, Length(Digits));
  for I := 1 to Length(Digits) do
    Result.Digits[I - 1] := Ord(Digits[I]) - Ord('0');
  Result.Exponent := 0;
  { #0: the exponent is a number }
  Result.ExpMarker := #0;
  case Kind of
    dkFinite: Result.Exponent := Exponent;
    dkQNaN: Result.ExpMarker := 'n';
    dkSNaN: Result.ExpMarker := 'N';
    dkInfinity: Result.ExpMarker := 'F';
  end;
end;

procedure TDecimal.AsIntegerRatio(out N, D: TBigNum);
var
  D5, D2, Shift2: Int64;
  Q, R: TBigNum;
begin
  if Kind <> dkFinite then
  begin
    if IsNaN then
      raise PyRaise('ValueError', 'cannot convert NaN to integer ratio')
    else
      raise PyRaise('OverflowError',
        'cannot convert Infinity to integer ratio');
  end;
  { zero is 0/1, whatever its exponent }
  if not DecIsTrue(Self) then
  begin
    N := BI(0);
    D := BI(1);
    Exit;
  end;
  N := BS(Digits);
  { a whole number has the denominator 1 }
  if Exponent >= 0 then
  begin
    N := BMul(N, Pow10(Exponent));
    D := BI(1);
  end
  else
  { the denominator is a power of ten: cancel the fives }
  begin
    D5 := -Exponent;
    while D5 > 0 do
    begin
      BigFloorDivMod(N, BI(5), Q, R);
      if not BIsZero(R) then
        Break;
      N := Q;
      Dec(D5);
    end;
    { and then the twos }
    D2 := -Exponent;
    Shift2 := IMin(BTrailingZeroBits(N), D2);
    if Shift2 <> 0 then
    begin
      N := BigShr(N, Shift2);
      Dec(D2, Shift2);
    end;
    { what is left of both makes the denominator }
    D := BigShl(BigPow(BI(5), UInt64(D5)), D2);
  end;
  if Sign <> 0 then
    N := BigNeg(N);
end;

function TDecimal.Repr: string;
begin
  Result := 'Decimal(''' + ToString + ''')';
end;

function TDecimal.StrForm(Eng: Boolean; Ctx: TDecimalContext): string;
var
  SignS, IntPart, FracPart, ExpS: string;
  LeftDigits, DotPlace: Int64;
begin
  { the text of a number as str() of Python gives it }
  if Sign <> 0 then SignS := '-' else SignS := '';
  if Kind <> dkFinite then
  begin
    case Kind of
      dkInfinity: Result := SignS + 'Infinity';
      { the digits of a NaN are its payload }
      dkQNaN: Result := SignS + 'NaN' + Digits;
    else
      Result := SignS + 'sNaN' + Digits;
    end;
    Exit;
  end;
  { the number of digits in front of the point, without exponent }
  LeftDigits := Exponent + Length(Digits);
  { small enough for a plain number without an exponent }
  if (Exponent <= 0) and (LeftDigits > -6) then
    DotPlace := LeftDigits
  { one digit before the point }
  else if not Eng then
    DotPlace := 1
  { with Eng the exponent is a multiple of 3 }
  else if Digits = '0' then
    DotPlace := FloorModI(LeftDigits + 1, 3) - 1
  else
    DotPlace := FloorModI(LeftDigits - 1, 3) + 1;
  { the point lies in front of all digits }
  if DotPlace <= 0 then
  begin
    IntPart := '0';
    FracPart := '.' + StrRep('0', -DotPlace) + Digits;
  end
  { the point lies behind all digits }
  else if DotPlace >= Length(Digits) then
  begin
    IntPart := Digits + StrRep('0', DotPlace - Length(Digits));
    FracPart := '';
  end
  { the point lies between the digits }
  else
  begin
    IntPart := SliceTo(Digits, DotPlace);
    FracPart := '.' + SliceFrom(Digits, DotPlace);
  end;
  { an exponent only if the point had to be moved }
  if LeftDigits = DotPlace then
    ExpS := ''
  else
  begin
    Ctx := Ctx0(Ctx);
    { the context decides between E and e }
    if Ctx.Capitals <> 0 then ExpS := 'E' else ExpS := 'e';
    if LeftDigits - DotPlace >= 0 then
      ExpS := ExpS + '+';
    ExpS := ExpS + IntToStr(LeftDigits - DotPlace);
  end;
  Result := SignS + IntPart + FracPart + ExpS;
end;

function TDecimal.ToString(Ctx: TDecimalContext): string;
begin
  Result := StrForm(False, Ctx);
end;

function TDecimal.ToEngString(Ctx: TDecimalContext): string;
begin
  Result := StrForm(True, Ctx);
end;

function TDecimal.Neg(Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
begin
  if Kind <> dkFinite then
    if CheckNans1(Self, Ctx, Ans) then
      Exit(Ans);
  Ctx := Ctx0(Ctx);
  { there is no negative zero except when rounding down }
  if (not DecIsTrue(Self)) and (Ctx.Rounding <> ROUND_FLOOR) then
    Ans := CopyAbs
  else
    Ans := CopyNegate;
  { the result is rounded to the precision of the context }
  Result := Fix(Ans, Ctx);
end;

function TDecimal.Pos(Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
begin
  if Kind <> dkFinite then
    if CheckNans1(Self, Ctx, Ans) then
      Exit(Ans);
  Ctx := Ctx0(Ctx);
  { there is no negative zero except when rounding down }
  if (not DecIsTrue(Self)) and (Ctx.Rounding <> ROUND_FLOOR) then
    Ans := CopyAbs
  else
    Ans := Self;
  Result := Fix(Ans, Ctx);
end;

function TDecimal.AbsValue(Round: Boolean; Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
begin
  { without rounding, only the sign goes away }
  if not Round then
    Exit(CopyAbs);
  if Kind <> dkFinite then
    if CheckNans1(Self, Ctx, Ans) then
      Exit(Ans);
  if Sign <> 0 then
    Result := Neg(Ctx)
  else
    Result := Pos(Ctx);
end;

function TDecimal.Add(const Other: TDecimal; Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  AExp: Int64;
  NegativeZero, ASign: Integer;
  Op1, Op2, Tmp, Res: TWorkRep;
begin
  Ctx := Ctx0(Ctx);
  if (Kind <> dkFinite) or (Other.Kind <> dkFinite) then
  begin
    if CheckNans(Self, Other, True, Ctx, Ans) then
      Exit(Ans);
    { infinity plus anything finite is infinity }
    if IsInfinityCode <> 0 then
    begin
      { two infinities with different signs have no sum }
      if (Sign <> Other.Sign) and (Other.IsInfinityCode <> 0) then
        Exit(Ctx.RaiseError(condInvalidOperation, '-INF + INF'));
      Exit(Self);
    end;
    if Other.IsInfinityCode <> 0 then
      Exit(Other);
  end;
  { the exponent of an exact sum }
  AExp := IMin(Exponent, Other.Exponent);
  NegativeZero := 0;
  { x - x gives -0 only when rounding down }
  if (Ctx.Rounding = ROUND_FLOOR) and (Sign <> Other.Sign) then
    NegativeZero := 1;
  { 0 + 0 }
  if (not DecIsTrue(Self)) and (not DecIsTrue(Other)) then
  begin
    ASign := Sign;
    if Other.Sign < ASign then
      ASign := Other.Sign;
    if NegativeZero <> 0 then
      ASign := 1;
    Exit(Fix(DecFromTriple(ASign, '0', AExp), Ctx));
  end;
  { 0 + x: only the exponent may change }
  if not DecIsTrue(Self) then
  begin
    AExp := IMax(AExp, Other.Exponent - Ctx.Prec - 1);
    Exit(Fix(Rescale(Other, AExp, Ctx.Rounding), Ctx));
  end;
  { x + 0: only the exponent may change }
  if not DecIsTrue(Other) then
  begin
    AExp := IMax(AExp, Exponent - Ctx.Prec - 1);
    Exit(Fix(Rescale(Self, AExp, Ctx.Rounding), Ctx));
  end;
  Op1 := WorkRep(Self);
  Op2 := WorkRep(Other);
  { from here on both have the same exponent }
  NormalizeOps(Op1, Op2, Ctx.Prec);
  Res.Sign := 0;
  { different signs: subtract the smaller from the larger }
  if Op1.Sign <> Op2.Sign then
  begin
    { the numbers cancel each other }
    if BigEqual(Op1.Int, Op2.Int) then
      Exit(Fix(DecFromTriple(NegativeZero, '0', AExp), Ctx));
    { the larger number has to be the first one }
    if BCmp(Op1.Int, Op2.Int) < 0 then
    begin
      Tmp := Op1;
      Op1 := Op2;
      Op2 := Tmp;
    end;
    { the result has the sign of the larger one }
    if Op1.Sign = 1 then
    begin
      Res.Sign := 1;
      ASign := Op1.Sign;
      Op1.Sign := Op2.Sign;
      Op2.Sign := ASign;
    end
    else
      Res.Sign := 0;
  end
  { two negative numbers: add them and set the sign }
  else if Op1.Sign = 1 then
  begin
    Res.Sign := 1;
    Op1.Sign := 0;
    Op2.Sign := 0;
  end
  else
    Res.Sign := 0;
  { now the sign of the second one tells what to do }
  if Op2.Sign = 0 then
    Res.Int := BAdd(Op1.Int, Op2.Int)
  else
    Res.Int := BSub(Op1.Int, Op2.Int);
  Res.Exp := Op1.Exp;
  Result := Fix(DecFromWorkRep(Res), Ctx);
end;

function TDecimal.Sub(const Other: TDecimal; Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
begin
  if (Kind <> dkFinite) or (Other.Kind <> dkFinite) then
    if CheckNans(Self, Other, True, Ctx, Ans) then
      Exit(Ans);
  { a - b = a + (-b) }
  Result := Add(Other.CopyNegate, Ctx);
end;

function TDecimal.Mul(const Other: TDecimal; Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  ResultSign: Integer;
  ResultExp: Int64;
begin
  Ctx := Ctx0(Ctx);
  { minus times minus is plus }
  ResultSign := Sign xor Other.Sign;
  if (Kind <> dkFinite) or (Other.Kind <> dkFinite) then
  begin
    if CheckNans(Self, Other, True, Ctx, Ans) then
      Exit(Ans);
    { infinity times anything but zero }
    if IsInfinityCode <> 0 then
    begin
      if not DecIsTrue(Other) then
        Exit(Ctx.RaiseError(condInvalidOperation, '(+-)INF * 0'));
      Exit(DecInfinity(ResultSign));
    end;
    { the same with the infinity on the right }
    if Other.IsInfinityCode <> 0 then
    begin
      if not DecIsTrue(Self) then
        Exit(Ctx.RaiseError(condInvalidOperation, '0 * (+-)INF'));
      Exit(DecInfinity(ResultSign));
    end;
  end;
  { the exponents are added }
  ResultExp := Exponent + Other.Exponent;
  { a product with zero }
  if (not DecIsTrue(Self)) or (not DecIsTrue(Other)) then
    Exit(Fix(DecFromTriple(ResultSign, '0', ResultExp), Ctx));
  { 1 times x needs no multiplication }
  if Digits = '1' then
    Exit(Fix(DecFromTriple(ResultSign, Other.Digits, ResultExp), Ctx));
  if Other.Digits = '1' then
    Exit(Fix(DecFromTriple(ResultSign, Digits, ResultExp), Ctx));
  { multiply the digits as large integers, then round }
  Result := Fix(DecFromTriple(ResultSign,
    BStr(BMul(BS(Digits), BS(Other.Digits))), ResultExp), Ctx);
end;

function TDecimal.TrueDiv(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  ASign: Integer;
  AExp, AShift, IdealExp: Int64;
  Coeff, Remainder, Q, R: TBigNum;
begin
  Ctx := Ctx0(Ctx);
  { minus divided by minus is plus }
  ASign := Sign xor Other.Sign;
  if (Kind <> dkFinite) or (Other.Kind <> dkFinite) then
  begin
    if CheckNans(Self, Other, True, Ctx, Ans) then
      Exit(Ans);
    if (IsInfinityCode <> 0) and (Other.IsInfinityCode <> 0) then
      Exit(Ctx.RaiseError(condInvalidOperation, '(+-)INF/(+-)INF'));
    if IsInfinityCode <> 0 then
      Exit(DecInfinity(ASign));
    { a finite number divided by infinity is almost zero }
    if Other.IsInfinityCode <> 0 then
    begin
      Ctx.RaiseError(condClamped, 'Division by infinity');
      Exit(DecFromTriple(ASign, '0', Ctx.Etiny));
    end;
  end;
  { two different errors for 0/0 and x/0 }
  if not DecIsTrue(Other) then
  begin
    if not DecIsTrue(Self) then
      Exit(Ctx.RaiseError(condDivisionUndefined, '0 / 0'));
    Exit(Ctx.RaiseErrorSign(condDivisionByZero, 'x / 0', ASign));
  end;
  { 0 divided by x }
  if not DecIsTrue(Self) then
  begin
    AExp := Exponent - Other.Exponent;
    Coeff := BI(0);
  end
  else
  begin
    { so many zeros are added that the quotient has enough digits }
    AShift := Length(Other.Digits) - Length(Digits) + Ctx.Prec + 1;
    AExp := Exponent - Other.Exponent - AShift;
    if AShift >= 0 then
      BigFloorDivMod(BMul(BS(Digits), Pow10(AShift)), BS(Other.Digits),
        Coeff, Remainder)
    else
      BigFloorDivMod(BS(Digits), BMul(BS(Other.Digits), Pow10(-AShift)),
        Coeff, Remainder);
    { not exact: make sure that rounding sees that }
    if not BIsZero(Remainder) then
    begin
      { a last digit of 0 or 5 could look like an exact result }
      if BIsZero(BMod(Coeff, BI(5))) then
        Coeff := BAdd(Coeff, BI(1));
    end
    { exact: take away zeros down to the natural exponent }
    else
    begin
      IdealExp := Exponent - Other.Exponent;
      while AExp < IdealExp do
      begin
        BigFloorDivMod(Coeff, BI(10), Q, R);
        if not BIsZero(R) then
          Break;
        Coeff := Q;
        Inc(AExp);
      end;
    end;
  end;
  Result := Fix(DecFromTriple(ASign, BStr(Coeff), AExp), Ctx);
end;

{ _divide -> (quotient, remainder) }
procedure DivideParts(const A, B: TDecimal; Ctx: TDecimalContext;
  out Q, R: TDecimal);
var
  ASign: Integer;
  IdealExp, ExpDiff: Int64;
  Op1, Op2: TWorkRep;
  QB, RB: TBigNum;
begin
  ASign := A.Sign xor B.Sign;
  { the remainder has the smaller of the two exponents }
  if B.IsInfinityCode <> 0 then
    IdealExp := A.Exponent
  else
    IdealExp := IMin(A.Exponent, B.Exponent);
  { how many digits the quotient has, more or less }
  ExpDiff := DecAdjusted(A) - DecAdjusted(B);
  { the quotient is 0, so all of A is the remainder }
  if (not DecIsTrue(A)) or (B.IsInfinityCode <> 0) or (ExpDiff <= -2) then
  begin
    Q := DecFromTriple(ASign, '0', 0);
    R := Rescale(A, IdealExp, Ctx.Rounding);
    Exit;
  end;
  { the quotient may fit into the precision }
  if ExpDiff <= Ctx.Prec then
  begin
    Op1 := WorkRep(A);
    Op2 := WorkRep(B);
    { bring both to the same exponent }
    if Op1.Exp >= Op2.Exp then
      Op1.Int := BMul(Op1.Int, Pow10(Op1.Exp - Op2.Exp))
    else
      Op2.Int := BMul(Op2.Int, Pow10(Op2.Exp - Op1.Exp));
    BigFloorDivMod(Op1.Int, Op2.Int, QB, RB);
    { it does fit }
    if BCmp(QB, Pow10(Ctx.Prec)) < 0 then
    begin
      Q := DecFromTriple(ASign, BStr(QB), 0);
      { the remainder has the sign of the first number }
      R := DecFromTriple(A.Sign, BStr(RB), IdealExp);
      Exit;
    end;
  end;
  { Python refuses a quotient with too many digits }
  Q := Ctx.RaiseError(condDivisionImpossible,
    'quotient too large in //, % or divmod');
  R := Q;
end;

procedure TDecimal.DivMod(const Other: TDecimal; out Q, R: TDecimal;
  Ctx: TDecimalContext);
var
  Ans: TDecimal;
  ASign: Integer;
begin
  Ctx := Ctx0(Ctx);
  { a NaN counts for both results }
  if CheckNans(Self, Other, True, Ctx, Ans) then
  begin
    Q := Ans;
    R := Ans;
    Exit;
  end;
  ASign := Sign xor Other.Sign;
  { infinity can be divided, but it has no remainder }
  if IsInfinityCode <> 0 then
  begin
    if Other.IsInfinityCode <> 0 then
    begin
      Ans := Ctx.RaiseError(condInvalidOperation, 'divmod(INF, INF)');
      Q := Ans;
      R := Ans;
    end
    else
    begin
      Q := DecInfinity(ASign);
      R := Ctx.RaiseError(condInvalidOperation, 'INF % x');
    end;
    Exit;
  end;
  { the errors for a division by zero }
  if not DecIsTrue(Other) then
  begin
    if not DecIsTrue(Self) then
    begin
      Ans := Ctx.RaiseError(condDivisionUndefined, 'divmod(0, 0)');
      Q := Ans;
      R := Ans;
    end
    else
    begin
      Q := Ctx.RaiseErrorSign(condDivisionByZero, 'x // 0', ASign);
      R := Ctx.RaiseError(condInvalidOperation, 'x % 0');
    end;
    Exit;
  end;
  DivideParts(Self, Other, Ctx, Q, R);
  { the quotient is a whole number that fits, only the rest is rounded }
  R := Fix(R, Ctx);
end;

function TDecimal.Modulo(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  Ans, Q: TDecimal;
begin
  Ctx := Ctx0(Ctx);
  if CheckNans(Self, Other, True, Ctx, Ans) then
    Exit(Ans);
  { infinity has no remainder }
  if IsInfinityCode <> 0 then
    Exit(Ctx.RaiseError(condInvalidOperation, 'INF % x'))
  { the errors for a division by zero }
  else if not DecIsTrue(Other) then
  begin
    if DecIsTrue(Self) then
      Exit(Ctx.RaiseError(condInvalidOperation, 'x % 0'))
    else
      Exit(Ctx.RaiseError(condDivisionUndefined, '0 % 0'));
  end;
  { the quotient is not used }
  DivideParts(Self, Other, Ctx, Q, Result);
  Result := Fix(Result, Ctx);
end;

function TDecimal.RemainderNear(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  IdealExponent, ExpDiff: Int64;
  Op1, Op2: TWorkRep;
  Q, R, T: TBigNum;
  ASign: Integer;
begin
  Ctx := Ctx0(Ctx);
  if CheckNans(Self, Other, True, Ctx, Ans) then
    Exit(Ans);
  if IsInfinityCode <> 0 then
    Exit(Ctx.RaiseError(condInvalidOperation, 'remainder_near(infinity, x)'));
  if not DecIsTrue(Other) then
  begin
    if DecIsTrue(Self) then
      Exit(Ctx.RaiseError(condInvalidOperation, 'remainder_near(x, 0)'))
    else
      Exit(Ctx.RaiseError(condDivisionUndefined, 'remainder_near(0, 0)'));
  end;
  { a finite number is its own remainder }
  if Other.IsInfinityCode <> 0 then
    Exit(Fix(Self, Ctx));
  { the exponent of an exact remainder }
  IdealExponent := IMin(Exponent, Other.Exponent);
  if not DecIsTrue(Self) then
    Exit(Fix(DecFromTriple(Sign, '0', IdealExponent), Ctx));
  ExpDiff := DecAdjusted(Self) - DecAdjusted(Other);
  { the quotient would have too many digits }
  if ExpDiff >= Ctx.Prec + 1 then
    Exit(Ctx.RaiseError(condDivisionImpossible));
  { less than half of the other number: nothing to subtract }
  if ExpDiff <= -2 then
    Exit(Fix(Rescale(Self, IdealExponent, Ctx.Rounding), Ctx));
  Op1 := WorkRep(Self);
  Op2 := WorkRep(Other);
  { bring both to the same exponent }
  if Op1.Exp >= Op2.Exp then
    Op1.Int := BMul(Op1.Int, Pow10(Op1.Exp - Op2.Exp))
  else
    Op2.Int := BMul(Op2.Int, Pow10(Op2.Exp - Op1.Exp));
  BigFloorDivMod(Op1.Int, Op2.Int, Q, R);
  { more than half is left, so the next multiple is nearer }
  T := BAdd(BAdd(R, R), BI(Ord(BIsOdd(Q))));
  if BCmp(T, Op2.Int) > 0 then
  begin
    R := BSub(R, Op2.Int);
    Q := BAdd(Q, BI(1));
  end;
  { the same limit for the quotient as in the other divisions }
  if BCmp(Q, Pow10(Ctx.Prec)) >= 0 then
    Exit(Ctx.RaiseError(condDivisionImpossible));
  ASign := Sign;
  { the remainder may lie on the other side of zero }
  if BigSign(R) < 0 then
  begin
    ASign := 1 - ASign;
    R := BigNeg(R);
  end;
  Result := Fix(DecFromTriple(ASign, BStr(R), IdealExponent), Ctx);
end;

function TDecimal.FloorDiv(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  Ans, R: TDecimal;
begin
  Ctx := Ctx0(Ctx);
  if CheckNans(Self, Other, True, Ctx, Ans) then
    Exit(Ans);
  { infinity divided by a finite number }
  if IsInfinityCode <> 0 then
  begin
    if Other.IsInfinityCode <> 0 then
      Exit(Ctx.RaiseError(condInvalidOperation, 'INF // INF'))
    else
      Exit(DecInfinity(Sign xor Other.Sign));
  end;
  { the errors for a division by zero }
  if not DecIsTrue(Other) then
  begin
    if DecIsTrue(Self) then
      Exit(Ctx.RaiseErrorSign(condDivisionByZero, 'x // 0',
        Sign xor Other.Sign))
    else
      Exit(Ctx.RaiseError(condDivisionUndefined, '0 // 0'));
  end;
  { the remainder is not used }
  DivideParts(Self, Other, Ctx, Result, R);
end;

function TDecimal.ToFloat: Double;
begin
  if IsNaNCode <> 0 then
  begin
    if Kind = dkSNaN then
      raise PyRaise('ValueError', 'Cannot convert signaling NaN to float');
    { float('nan') and float('-nan') }
    Result := NaN;
    if Sign <> 0 then
      Result := -Result;
    Exit;
  end;
  { float(str(self)): Json.PythonFloatParse is the correctly rounded
    string-to-double conversion; values far outside the double range
    are inf or 0.0 as float() returns them }
  if Kind = dkInfinity then
    Result := Infinity
  else if (Digits <> '0') and (DecAdjusted(Self) > 400) then
    Result := Infinity
  else if (Digits = '0') or (DecAdjusted(Self) < -400) then
    Result := 0.0
  else
    Exit(PythonFloatParse(ToString));
  if Sign <> 0 then
    Result := -Result;
end;

function TDecimal.ToBigInt: TBigNum;
begin
  if Kind <> dkFinite then
  begin
    if IsNaNCode <> 0 then
      raise PyRaise('ValueError', 'Cannot convert NaN to integer')
    else
      raise PyRaise('OverflowError', 'Cannot convert infinity to integer');
  end;
  Result := DecToBig(Self);
end;

function TDecimal.RoundTo(N: Int64): TDecimal;
begin
  { one unit in the place where the rounding shall happen }
  Result := Quantize(DecFromTriple(0, '1', -N));
end;

procedure RoundSpecialCheck(const D: TDecimal);
begin
  if D.Kind <> dkFinite then
  begin
    if D.IsNaN then
      raise PyRaise('ValueError', 'cannot round a NaN')
    else
      raise PyRaise('OverflowError', 'cannot round an infinity');
  end;
end;

function TDecimal.RoundInt: TBigNum;
begin
  RoundSpecialCheck(Self);
  { round() without a number of places takes the even one }
  Result := DecToBig(Rescale(Self, 0, ROUND_HALF_EVEN));
end;

function TDecimal.Floor: TBigNum;
begin
  RoundSpecialCheck(Self);
  { down, towards minus infinity }
  Result := DecToBig(Rescale(Self, 0, ROUND_FLOOR));
end;

function TDecimal.Ceil: TBigNum;
begin
  RoundSpecialCheck(Self);
  { up, towards plus infinity }
  Result := DecToBig(Rescale(Self, 0, ROUND_CEILING));
end;

function TDecimal.Real: TDecimal;
begin
  { a Decimal is a complex number without an imaginary part }
  Result := Self;
end;

function TDecimal.Imag: TDecimal;
begin
  Result := Decimal(0);
end;

function TDecimal.Conjugate: TDecimal;
begin
  Result := Self;
end;

function TDecimal.Fma(const Other, Third: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  Product: TDecimal;
begin
  { the product with infinity or NaN }
  if (Kind <> dkFinite) or (Other.Kind <> dkFinite) then
  begin
    Ctx := Ctx0(Ctx);
    { signalling NaNs first }
    if Kind = dkSNaN then
      Exit(Ctx.RaiseErrorArg(condInvalidOperation, 'sNaN', Self));
    if Other.Kind = dkSNaN then
      Exit(Ctx.RaiseErrorArg(condInvalidOperation, 'sNaN', Other));
    { a quiet NaN goes on into the sum }
    if Kind = dkQNaN then
      Product := Self
    else if Other.Kind = dkQNaN then
      Product := Other
    else if Kind = dkInfinity then
    begin
      if not DecIsTrue(Other) then
        Exit(Ctx.RaiseError(condInvalidOperation, 'INF * 0 in fma'));
      Product := DecInfinity(Sign xor Other.Sign);
    end
    else
    begin
      if not DecIsTrue(Self) then
        Exit(Ctx.RaiseError(condInvalidOperation, '0 * INF in fma'));
      Product := DecInfinity(Sign xor Other.Sign);
    end;
  end
  { the exact product: rounding happens only once, after the sum }
  else
    Product := DecFromTriple(Sign xor Other.Sign,
      BStr(BMul(BS(Digits), BS(Other.Digits))), Exponent + Other.Exponent);
  Result := Product.Add(Third, Ctx);
end;

function TDecimal.PowMod(const Other, AModulo: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  SelfIsNaN, OtherIsNaN, ModuloIsNaN, ASign: Integer;
  ModB, BaseB: TBigNum;
  BaseW, ExpW: TWorkRep;
  I: Int64;
begin
  Ctx := Ctx0(Ctx);
  SelfIsNaN := IsNaNCode;
  OtherIsNaN := Other.IsNaNCode;
  ModuloIsNaN := AModulo.IsNaNCode;
  if (SelfIsNaN <> 0) or (OtherIsNaN <> 0) or (ModuloIsNaN <> 0) then
  begin
    { signalling NaNs first, from left to right }
    if SelfIsNaN = 2 then
      Exit(Ctx.RaiseErrorArg(condInvalidOperation, 'sNaN', Self));
    if OtherIsNaN = 2 then
      Exit(Ctx.RaiseErrorArg(condInvalidOperation, 'sNaN', Other));
    if ModuloIsNaN = 2 then
      Exit(Ctx.RaiseErrorArg(condInvalidOperation, 'sNaN', AModulo));
    { then the first quiet one }
    if SelfIsNaN <> 0 then
      Exit(FixNaN(Self, Ctx));
    if OtherIsNaN <> 0 then
      Exit(FixNaN(Other, Ctx));
    Exit(FixNaN(AModulo, Ctx));
  end;
  { the limits that Python sets for pow(a, b, c) }
  if not (IsInteger(Self) and IsInteger(Other) and IsInteger(AModulo)) then
    Exit(Ctx.RaiseError(condInvalidOperation, 'pow() 3rd argument not ' +
      'allowed unless all arguments are integers'));
  if Other.Cmp(DecZero) < 0 then
    Exit(Ctx.RaiseError(condInvalidOperation, 'pow() 2nd argument cannot ' +
      'be negative when 3rd argument specified'));
  if not DecIsTrue(AModulo) then
    Exit(Ctx.RaiseError(condInvalidOperation,
      'pow() 3rd argument cannot be 0'));
  if DecAdjusted(AModulo) >= Ctx.Prec then
    Exit(Ctx.RaiseError(condInvalidOperation, 'insufficient precision: ' +
      'pow() 3rd argument must not have more than precision digits'));
  if (not DecIsTrue(Other)) and (not DecIsTrue(Self)) then
    Exit(Ctx.RaiseError(condInvalidOperation, 'at least one of pow() 1st ' +
      'argument and 2nd argument must be nonzero; 0**0 is not defined'));
  { a negative number to an odd power stays negative }
  if IsEven(Other) then
    ASign := 0
  else
    ASign := Sign;
  { the sign of the modulus does not matter }
  ModB := BigAbs(DecToBig(AModulo));
  { whole numbers, so no digits are lost }
  BaseW := WorkRep(ToIntegralValue);
  ExpW := WorkRep(Other.ToIntegralValue);
  { the base with its power of ten, modulo m }
  BaseB := BMod(BMul(BMod(BaseW.Int, ModB),
    BigPowMod(BI(10), BI(BaseW.Exp), ModB)), ModB);
  I := 0;
  { the power of ten in the exponent is raised step by step }
  while I < ExpW.Exp do
  begin
    BaseB := BigPowMod(BaseB, BI(10), ModB);
    Inc(I);
  end;
  { and then the digits of the exponent }
  BaseB := BigPowMod(BaseB, ExpW.Int, ModB);
  Result := DecFromTriple(ASign, BStr(BaseB), 0);
end;

{ _power_exact(other, p); False is None }
function PowerExact(const Self_, Other: TDecimal; P: Int64;
  out Res: TDecimal): Boolean;
var
  X, Y: TWorkRep;
  XC, YC, E, XEB, ExponentB, Rem, M, N, A, Q, R, Pw, IdealB,
    ZerosB: TBigNum;
  XE, YE, Zeros, EMax, LastDigit, XCBits, NI: Int64;
  Ok1, Ok2: Boolean;
  StrXC: string;
  BRem: TBigNum;

  procedure StripTens(var C: TBigNum; var Ex: Int64);
  var
    QQ, RR: TBigNum;
  begin
    while True do
    begin
      BigFloorDivMod(C, BI(10), QQ, RR);
      if not BIsZero(RR) then
        Break;
      C := QQ;
      Inc(Ex);
    end;
  end;

begin
  { False: the power cannot be written exactly with P digits }
  Result := False;
  X := WorkRep(Self_);
  XC := X.Int;
  XE := X.Exp;
  { no zeros at the end, so that the tests below are simple }
  StripTens(XC, XE);
  Y := WorkRep(Other);
  YC := Y.Int;
  YE := Y.Exp;
  StripTens(YC, YE);

  { the base is a power of ten }
  if BCmpI(XC, 1) = 0 then
  begin
    { xe *= yc; strip zeros of xe into ye }
    XEB := BMul(BI(XE), YC);
    while not BIsZero(XEB) do
    begin
      BigFloorDivMod(XEB, BI(10), Q, R);
      if not BIsZero(R) then
        Break;
      XEB := Q;
      Inc(YE);
    end;
    if BIsZero(XEB) then
    begin
      { Python: while xe % 10 == 0 loops forever on xe == 0; xe == 0
        only when the coefficient is 1 with exponent 0, which
        __pow__ handles before calling _power_exact }
    end;
    { the exponent of the result would not be a whole number }
    if YE < 0 then
      Exit(False);
    ExponentB := BMul(XEB, Pow10(YE));
    if Y.Sign = 1 then
      ExponentB := BigNeg(ExponentB);
    { zeros at the end, as an exact multiplication would give }
    if IsInteger(Other) and (Other.Sign = 0) then
    begin
      { zeros = min(exponent - ideal_exponent, p - 1) }
      IdealB := BMul(BI(Self_.Exponent), DecToBig(Other));
      ZerosB := BSub(ExponentB, IdealB);
      if BCmpI(ZerosB, P - 1) > 0 then
        Zeros := P - 1
      else
        Zeros := BToI(ZerosB);
    end
    else
      Zeros := 0;
    Res := DecFromTriple(0, '1' + StrRep('0', Zeros),
      BToI(BSub(ExponentB, BI(Zeros))));
    Exit(True);
  end;

  { a negative exponent: x must be a power of 2 or of 5 }
  if Y.Sign = 1 then
  begin
    LastDigit := BToI(BMod(XC, BI(10)));
    if LastDigit in [2, 4, 6, 8] then
    begin
      { xc & -xc != xc: xc is not a power of two }
      if BTrailingZeroBits(XC) <> BigBitLength(XC) - 1 then
        Exit(False);
      { x is 2 to the power E }
      E := BI(BigBitLength(XC) - 1);
      { 5^E would have more than P digits beyond this }
      EMax := P * 93 div 65;
      if YE >= Length(IntToStr(EMax)) then
        Exit(False);
      { the exponent times y; it must be a whole number }
      E := DecimalLShiftExact(BMul(E, YC), YE, Ok1);
      XEB := DecimalLShiftExact(BMul(BI(XE), YC), YE, Ok2);
      if (not Ok1) or (not Ok2) then
        Exit(False);
      if BCmpI(E, EMax) > 0 then
        Exit(False);
      { 1/2^E has the digits of 5^E }
      XC := BigPow(BI(5), UInt64(BToI(E)));
    end
    else if LastDigit = 5 then
    begin
      { the power of 5 that x may be, guessed from its size }
      E := BI(BigBitLength(XC) * 28 div 65);
      { x must divide a power of 5, so it is one itself }
      BigFloorDivMod(BigPow(BI(5), UInt64(BToI(E))), XC, Q, BRem);
      XC := Q;
      if not BIsZero(BRem) then
        Exit(False);
      { make the guess exact }
      while True do
      begin
        BigFloorDivMod(XC, BI(5), Q, R);
        if not BIsZero(R) then
          Break;
        XC := Q;
        E := BSub(E, BI(1));
      end;
      { 2^E would have more than P digits beyond this }
      EMax := P * 10 div 3;
      if YE >= Length(IntToStr(EMax)) then
        Exit(False);
      E := DecimalLShiftExact(BMul(E, YC), YE, Ok1);
      XEB := DecimalLShiftExact(BMul(BI(XE), YC), YE, Ok2);
      if (not Ok1) or (not Ok2) then
        Exit(False);
      if BCmpI(E, EMax) > 0 then
        Exit(False);
      { 1/5^E has the digits of 2^E }
      XC := BigPow(BI(2), UInt64(BToI(E)));
    end
    { any other last digit has no end after the point }
    else
      Exit(False);
    if BCmpI(XC, 1) <= 0 then
      raise PyRaise('AssertionError', Self_.ToString);
    if BIsZero(BMod(XC, BI(10))) then
      raise PyRaise('AssertionError', Self_.ToString);
    StrXC := BStr(XC);
    { too many digits }
    if Length(StrXC) > P then
      Exit(False);
    { the exponent of 1/x turns its sign }
    XE := -BToI(E) - BToI(XEB);
    Res := DecFromTriple(0, StrXC, XE);
    Exit(True);
  end;

  XCBits := 0;
  { y as the fraction m/n }
  if YE >= 0 then
  begin
    M := BMul(YC, Pow10(YE));
    N := BI(1);
  end
  { y has digits after the point }
  else
  begin
    { the exponent times y cannot be a whole number }
    if (XE <> 0) and (BLen(BigAbs(BMul(YC, BI(XE)))) <= -YE) then
      Exit(False);
    XCBits := BigBitLength(XC);
    { x is too small to be such a high power }
    if BLen(BMul(BigAbs(YC), BI(XCBits))) <= -YE then
      Exit(False);
    M := YC;
    N := Pow10(-YE);
    { cancel the twos }
    while (not BIsOdd(M)) and (not BIsOdd(N)) do
    begin
      M := BigShr(M, 1);
      N := BigShr(N, 1);
    end;
    { cancel the fives }
    while BIsZero(BMod(M, BI(5))) and BIsZero(BMod(N, BI(5))) do
    begin
      M := BFloorDiv(M, BI(5));
      N := BFloorDiv(N, BI(5));
    end;
  end;

  { the n-th root of x must be exact }
  if BCmpI(N, 1) > 0 then
  begin
    { x would have to be larger than 2^n }
    if BCmpI(N, XCBits) >= 0 then
      Exit(False);
    NI := BToI(N);
    { the exponent must be a multiple of n }
    BigFloorDivMod(BI(XE), N, Q, Rem);
    if not BIsZero(Rem) then
      Exit(False);
    XE := BToI(Q);
    { a = 1 << -(-_nbits(xc) // n) }
    { a first guess that is not too small }
    A := BigShl(BI(1), -FloorDivI(-BigBitLength(XC), NI));
    { Newton's method for the n-th root }
    while True do
    begin
      Pw := BigPow(A, UInt64(NI - 1));
      BigFloorDivMod(XC, Pw, Q, R);
      if BCmp(A, Q) <= 0 then
        Break
      else
        A := BFloorDiv(BAdd(BMul(A, BI(NI - 1)), Q), BI(NI));
    end;
    { not the n-th power of a whole number }
    if not (BigEqual(A, Q) and BIsZero(R)) then
      Exit(False);
    XC := A;
  end;

  { the result would have more than P digits }
  if (BCmpI(XC, 1) > 0) and
    (BCmp(M, BFloorDiv(BI(P * 100), BI(Log10Lb(XC)))) > 0) then
    Exit(False);
  { now raise the root to the power m }
  XC := BigPow(XC, UInt64(BToI(M)));
  XE := BToI(BMul(BI(XE), M));
  if BCmpI(XC, 1) <= 0 then
    raise PyRaise('AssertionError', Self_.ToString);
  if BIsZero(BMod(XC, BI(10))) then
    raise PyRaise('AssertionError', Self_.ToString);
  StrXC := BStr(XC);
  if Length(StrXC) > P then
    Exit(False);
  { zeros at the end, as an exact multiplication would give }
  if IsInteger(Other) and (Other.Sign = 0) then
  begin
    IdealB := BMul(BI(Self_.Exponent), DecToBig(Other));
    ZerosB := BSub(BI(XE), IdealB);
    if BCmpI(ZerosB, P - Length(StrXC)) > 0 then
      Zeros := P - Length(StrXC)
    else
      Zeros := BToI(ZerosB);
  end
  else
    Zeros := 0;
  Res := DecFromTriple(0, StrXC + StrRep('0', Zeros), XE - Zeros);
  Result := True;
end;

{ _log10_exp_bound }
function Log10ExpBound(const D: TDecimal): Int64;
var
  Adj: Int64;
  Op: TWorkRep;
  Num, Den: string;
begin
  { the exponent of the first digit }
  Adj := D.Exponent + Length(D.Digits) - 1;
  { 10 or more: the logarithm is at least Adj }
  if Adj >= 1 then
    Exit(Length(IntToStr(Adj)) - 1);
  { less than 0.1 }
  if Adj <= -2 then
    Exit(Length(IntToStr(-1 - Adj)) - 1);
  Op := WorkRep(D);
  { between 1 and 10: log10(x) is at least (1-1/x)/2.31 }
  if Adj = 0 then
  begin
    Num := BStr(BSub(Op.Int, Pow10(-Op.Exp)));
    Den := BStr(BMul(BI(231), Op.Int));
    Exit(Length(Num) - Length(Den) - Ord(Num < Den) + 2);
  end;
  { between 0.1 and 1: log10(x) is at least (1-x)/2.31 }
  Num := BStr(BSub(Pow10(-Op.Exp), Op.Int));
  Result := Length(Num) + Op.Exp - Ord(Num < '231') - 1;
end;

{ _ln_exp_bound }
function LnExpBound(const D: TDecimal): Int64;
var
  Adj: Int64;
  Op: TWorkRep;
  Num, Den: string;
begin
  { the exponent of the first digit }
  Adj := D.Exponent + Length(D.Digits) - 1;
  { 10 or more; 2.3 is a little less than log(10) }
  if Adj >= 1 then
    Exit(Length(IntToStr(Adj * 23 div 10)) - 1);
  { less than 0.1 }
  if Adj <= -2 then
    Exit(Length(IntToStr((-1 - Adj) * 23 div 10)) - 1);
  Op := WorkRep(D);
  { between 1 and 10: the logarithm is at least 1-1/x }
  if Adj = 0 then
  begin
    Num := BStr(BSub(Op.Int, Pow10(-Op.Exp)));
    Den := BStr(Op.Int);
    Exit(Length(Num) - Length(Den) - Ord(Num < Den));
  end;
  { between 0.1 and 1: the logarithm is at least 1-x }
  Result := Op.Exp + Length(BStr(BSub(Pow10(-Op.Exp), Op.Int))) - 1;
end;

{ coeff % (5 * 10 ** (len(str(coeff)) - p - 1)) <> 0 }
function NotRoundingAmbiguous(const Coeff: TBigNum; P: Int64): Boolean;
var
  L: Int64;
begin
  { the digits behind the wanted ones, less one }
  L := BLen(Coeff) - P - 1;
  if L < 0 then
    { 10 ** negative is a float in Python; coeff % (5 * 0.1**k) is
      then a float remainder. The algorithms always produce more than
      p digits, so this does not arise. }
    raise PyRaise('ValueError', 'unexpected short coefficient');
  Result := not BIsZero(BMod(Coeff, BMul(BI(5), Pow10(L))));
end;

function TDecimal.Pow(const Other: TDecimal; Ctx: TDecimalContext): TDecimal;
var
  Ans, S, NewAns: TDecimal;
  ResultSign: Integer;
  Multiplier, AExp, SelfAdj, Bound, LEtiny, P, Extra, ExpDiff, OutExp: Int64;
  Exact, HaveAns: Boolean;
  X, Y: TWorkRep;
  XC, YC, Coeff: TBigNum;
  NewCtx: TDecimalContext;
  Sg: TDecimalSignal;
begin
  Ctx := Ctx0(Ctx);
  if CheckNans(Self, Other, True, Ctx, Ans) then
    Exit(Ans);
  { anything but zero to the power 0 is 1 }
  if not DecIsTrue(Other) then
  begin
    if not DecIsTrue(Self) then
      Exit(Ctx.RaiseError(condInvalidOperation, '0 ** 0'))
    else
      Exit(DecOne);
  end;
  S := Self;
  ResultSign := 0;
  { work with the positive base and remember the sign }
  if S.Sign = 1 then
  begin
    { an odd power keeps the sign }
    if IsInteger(Other) then
    begin
      if not IsEven(Other) then
        ResultSign := 1;
    end
    { a negative base needs a whole exponent }
    else if DecIsTrue(S) then
      Exit(Ctx.RaiseError(condInvalidOperation,
        'x ** y with x negative and y not an integer'));
    S := S.CopyNegate;
  end;
  { zero to a positive or a negative power }
  if not DecIsTrue(S) then
  begin
    if Other.Sign = 0 then
      Exit(DecFromTriple(ResultSign, '0', 0))
    else
      Exit(DecInfinity(ResultSign));
  end;
  { infinity to a positive or a negative power }
  if S.IsInfinityCode <> 0 then
  begin
    if Other.Sign = 0 then
      Exit(DecInfinity(ResultSign))
    else
      Exit(DecFromTriple(ResultSign, '0', 0));
  end;
  { 1 or -1: only the exponent of the result has to be found }
  if S.Cmp(DecOne) = 0 then
  begin
    if IsInteger(Other) then
    begin
      if Other.Sign = 1 then
        { 1 to a negative power has the exponent 0 }
        Multiplier := 0
      { a large power gives as many zeros as the context allows }
      else if Other.Cmp(Decimal(Ctx.Prec)) > 0 then
        Multiplier := Ctx.Prec
      else
        Multiplier := BToI(DecToBig(Other));
      AExp := S.Exponent * Multiplier;
      if AExp < 1 - Ctx.Prec then
      begin
        AExp := 1 - Ctx.Prec;
        Ctx.RaiseError(condRounded);
      end;
    end
    { not a whole exponent: counts as rounded }
    else
    begin
      Ctx.RaiseError(condInexact);
      Ctx.RaiseError(condRounded);
      AExp := 1 - Ctx.Prec;
    end;
    Exit(DecFromTriple(ResultSign, '1' + StrRep('0', -AExp), AExp));
  end;
  SelfAdj := DecAdjusted(S);
  { x to the power of infinity: only the size of x counts }
  if Other.IsInfinityCode <> 0 then
  begin
    if (Other.Sign = 0) = (SelfAdj < 0) then
      Exit(DecFromTriple(ResultSign, '0', 0))
    else
      Exit(DecInfinity(ResultSign));
  end;
  HaveAns := False;
  Exact := False;
  { a lower limit for the size of the logarithm of the result }
  Bound := Log10ExpBound(S) + DecAdjusted(Other);
  { the result is larger than 1 }
  if (SelfAdj >= 0) = (Other.Sign = 0) then
  begin
    { sure to overflow, so any number that is too large will do }
    if Bound >= Length(IntToStr(Ctx.Emax)) then
    begin
      Ans := DecFromTriple(ResultSign, '1', Ctx.Emax + 1);
      HaveAns := True;
    end;
  end
  { the result is smaller than 1 }
  else
  begin
    LEtiny := Ctx.Etiny;
    { sure to underflow, so any number that is too small will do }
    if Bound >= Length(IntToStr(-LEtiny)) then
    begin
      Ans := DecFromTriple(ResultSign, '1', LEtiny - 1);
      HaveAns := True;
    end;
  end;
  if not HaveAns then
  begin
    { an exact result, with one more digit than the context has }
    if PowerExact(S, Other, Ctx.Prec + 1, Ans) then
    begin
      if ResultSign = 1 then
        Ans := DecFromTriple(1, Ans.Digits, Ans.Exponent);
      Exact := True;
      HaveAns := True;
    end;
  end;
  { the usual way: exp(y * log(x)) with some extra digits }
  if not HaveAns then
  begin
    P := Ctx.Prec;
    X := WorkRep(S);
    XC := X.Int;
    Y := WorkRep(Other);
    YC := Y.Int;
    if Y.Sign = 1 then
      YC := BigNeg(YC);
    Extra := 3;
    while True do
    { three more digits until the rounding is certain }
    begin
      DPower(XC, X.Exp, YC, Y.Exp, P + Extra, Coeff, OutExp);
      if NotRoundingAmbiguous(Coeff, P) then
        Break;
      Inc(Extra, 3);
    end;
    Ans := DecFromTriple(ResultSign, BStr(Coeff), OutExp);
  end;
  { an exact result of a broken power still counts as not exact }
  if Exact and not IsInteger(Other) then
  begin
    { append zeros so that rounding signals }
    if Length(Ans.Digits) <= Ctx.Prec then
    begin
      ExpDiff := Ctx.Prec + 1 - Length(Ans.Digits);
      Ans := DecFromTriple(Ans.Sign, Ans.Digits + StrRep('0', ExpDiff),
        Ans.Exponent - ExpDiff);
    end;
    { round in a copy of the context, which shows what happens }
    NewCtx := Ctx.Copy;
    try
      NewCtx.ClearFlags;
      NewCtx.Traps := [];
      NewAns := Fix(Ans, NewCtx);
      Ans := NewAns;
      { now raise the flags in the order that Python uses }
      NewCtx.RaiseError(condInexact);
      if sigSubnormal in NewCtx.Flags then
        NewCtx.RaiseError(condUnderflow);
      if sigOverflow in NewCtx.Flags then
        { Overflow needs the sign, so it is raised by itself }
        Ctx.RaiseErrorSign(condOverflow, 'above Emax', Ans.Sign);
      for Sg in [sigUnderflow, sigSubnormal, sigInexact, sigRounded,
        sigClamped] do
        if Sg in NewCtx.Flags then
          Ctx.RaiseError(SignalCondition(Sg));
    finally
      NewCtx.Free;
    end;
  end
  else
    Ans := Fix(Ans, Ctx);
  Result := Ans;
end;

function TDecimal.Normalize(Ctx: TDecimalContext): TDecimal;
var
  Ans, Dup: TDecimal;
  ExpMax, AEnd, AExp: Int64;
begin
  Ctx := Ctx0(Ctx);
  if Kind <> dkFinite then
    if CheckNans1(Self, Ctx, Ans) then
      Exit(Ans);
  { first the rounding, then the zeros }
  Dup := Fix(Self, Ctx);
  if Dup.IsInfinityCode <> 0 then
    Exit(Dup);
  { a zero always gets the exponent 0 }
  if not DecIsTrue(Dup) then
    Exit(DecFromTriple(Dup.Sign, '0', 0));
  { the largest exponent allowed }
  if Ctx.Clamp <> 0 then
    ExpMax := Ctx.Etop
  else
    ExpMax := Ctx.Emax;
  AEnd := Length(Dup.Digits);
  AExp := Dup.Exponent;
  { take away zeros at the end }
  while (Dup.Digits[AEnd] = '0') and (AExp < ExpMax) do
  begin
    Inc(AExp);
    Dec(AEnd);
  end;
  Result := DecFromTriple(Dup.Sign, SliceTo(Dup.Digits, AEnd), AExp);
end;

function DoQuantize(const Self_, AExp: TDecimal; Mode: TDecimalRounding;
  Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  SelfAdjusted: Int64;
begin
  if (Self_.Kind <> dkFinite) or (AExp.Kind <> dkFinite) then
  begin
    if CheckNans(Self_, AExp, True, Ctx, Ans) then
      Exit(Ans);
    { quantize works with two infinities or with none }
    if (AExp.IsInfinityCode <> 0) or (Self_.IsInfinityCode <> 0) then
    begin
      if (AExp.IsInfinityCode <> 0) and (Self_.IsInfinityCode <> 0) then
        Exit(Self_);
      Exit(Ctx.RaiseError(condInvalidOperation, 'quantize with one INF'));
    end;
  end;
  { the exponent of the pattern must lie within the limits }
  if not ((Ctx.Etiny <= AExp.Exponent) and (AExp.Exponent <= Ctx.Emax)) then
    Exit(Ctx.RaiseError(condInvalidOperation,
      'target exponent out of bounds in quantize'));
  { a zero only takes over the exponent }
  if not DecIsTrue(Self_) then
    Exit(Fix(DecFromTriple(Self_.Sign, '0', AExp.Exponent), Ctx));
  SelfAdjusted := DecAdjusted(Self_);
  { the limits are checked before the work is done }
  if SelfAdjusted > Ctx.Emax then
    Exit(Ctx.RaiseError(condInvalidOperation,
      'exponent of quantize result too large for current context'));
  if SelfAdjusted - AExp.Exponent + 1 > Ctx.Prec then
    Exit(Ctx.RaiseError(condInvalidOperation,
      'quantize result has too many digits for current context'));
  { the rounding itself }
  Ans := Rescale(Self_, AExp.Exponent, Mode);
  { rounding may have made the number longer }
  if DecAdjusted(Ans) > Ctx.Emax then
    Exit(Ctx.RaiseError(condInvalidOperation,
      'exponent of quantize result too large for current context'));
  if Length(Ans.Digits) > Ctx.Prec then
    Exit(Ctx.RaiseError(condInvalidOperation,
      'quantize result has too many digits for current context'));
  if DecIsTrue(Ans) and (DecAdjusted(Ans) < Ctx.Emin) then
    Ctx.RaiseError(condSubnormal);
  { digits were cut off, maybe only zeros }
  if Ans.Exponent > Self_.Exponent then
  begin
    if Ans.Cmp(Self_) <> 0 then
      Ctx.RaiseError(condInexact);
    Ctx.RaiseError(condRounded);
  end;
  Result := Fix(Ans, Ctx);
end;

function TDecimal.Quantize(const AExp: TDecimal;
  Ctx: TDecimalContext): TDecimal;
begin
  Ctx := Ctx0(Ctx);
  Result := DoQuantize(Self, AExp, Ctx.Rounding, Ctx);
end;

function TDecimal.Quantize(const AExp: TDecimal; Rounding: TDecimalRounding;
  Ctx: TDecimalContext): TDecimal;
begin
  Result := DoQuantize(Self, AExp, Rounding, Ctx0(Ctx));
end;

function TDecimal.SameQuantum(const Other: TDecimal): Boolean;
begin
  if (Kind <> dkFinite) or (Other.Kind <> dkFinite) then
    { two NaNs, or two infinities }
    Exit((IsNaN and Other.IsNaN) or (IsInfinite and Other.IsInfinite));
  Result := Exponent = Other.Exponent;
end;

function DoToIntegralExact(const D: TDecimal; Mode: TDecimalRounding;
  HasMode: Boolean; Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
begin
  if D.Kind <> dkFinite then
  begin
    if CheckNans1(D, Ctx, Ans) then
      Exit(Ans);
    Exit(D);
  end;
  { a whole number already }
  if D.Exponent >= 0 then
    Exit(D);
  if not DecIsTrue(D) then
    Exit(DecFromTriple(D.Sign, '0', 0));
  Ctx := Ctx0(Ctx);
  { the rounding of the context, unless one was given }
  if not HasMode then
    Mode := Ctx.Rounding;
  Ans := Rescale(D, 0, Mode);
  { differs from ToIntegralValue: the signals }
  if Ans.Cmp(D) <> 0 then
    Ctx.RaiseError(condInexact);
  Ctx.RaiseError(condRounded);
  Result := Ans;
end;

function TDecimal.ToIntegralExact(Ctx: TDecimalContext): TDecimal;
begin
  Result := DoToIntegralExact(Self, ROUND_HALF_EVEN, False, Ctx);
end;

function TDecimal.ToIntegralExact(Rounding: TDecimalRounding;
  Ctx: TDecimalContext): TDecimal;
begin
  Result := DoToIntegralExact(Self, Rounding, True, Ctx);
end;

function DoToIntegralValue(const D: TDecimal; Mode: TDecimalRounding;
  HasMode: Boolean; Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
begin
  Ctx := Ctx0(Ctx);
  { the rounding of the context, unless one was given }
  if not HasMode then
    Mode := Ctx.Rounding;
  if D.Kind <> dkFinite then
  begin
    if CheckNans1(D, Ctx, Ans) then
      Exit(Ans);
    Exit(D);
  end;
  if D.Exponent >= 0 then
    Result := D
  { no signals here, even if digits are lost }
  else
    Result := Rescale(D, 0, Mode);
end;

function TDecimal.ToIntegralValue(Ctx: TDecimalContext): TDecimal;
begin
  Result := DoToIntegralValue(Self, ROUND_HALF_EVEN, False, Ctx);
end;

function TDecimal.ToIntegralValue(Rounding: TDecimalRounding;
  Ctx: TDecimalContext): TDecimal;
begin
  Result := DoToIntegralValue(Self, Rounding, True, Ctx);
end;

function TDecimal.ToIntegral(Ctx: TDecimalContext): TDecimal;
begin
  Result := ToIntegralValue(Ctx);
end;

{ fix under ROUND_HALF_EVEN on the shared flags (_shallow_copy) }
function FixHalfEven(const Ans: TDecimal; Ctx: TDecimalContext): TDecimal;
var
  Saved: TDecimalRounding;
begin
  { the context is changed for a moment, so the flags land in it }
  Saved := Ctx.Rounding;
  Ctx.Rounding := ROUND_HALF_EVEN;
  try
    Result := Fix(Ans, Ctx);
  finally
    Ctx.Rounding := Saved;
  end;
end;

function TDecimal.Sqrt(Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  Prec, E, L, AShift: Int64;
  Op: TWorkRep;
  C, Remainder, N, Q: TBigNum;
  Exact: Boolean;
begin
  Ctx := Ctx0(Ctx);
  if Kind <> dkFinite then
  begin
    if CheckNans1(Self, Ctx, Ans) then
      Exit(Ans);
    if (IsInfinityCode <> 0) and (Sign = 0) then
      Exit(Self);
  end;
  { the root of zero, with half the exponent }
  if not DecIsTrue(Self) then
    Exit(Fix(DecFromTriple(Sign, '0', FloorDivI(Exponent, 2)), Ctx));
  if Sign = 1 then
    Exit(Ctx.RaiseError(condInvalidOperation, 'sqrt(-x), x > 0'));
  { one digit more than wanted, for the rounding }
  Prec := Ctx.Prec + 1;
  Op := WorkRep(Self);
  E := FloorDivI(Op.Exp, 2);
  { the exponent must be even, so that it can be halved }
  if (Op.Exp and 1) <> 0 then
  begin
    C := BMul(Op.Int, BI(10));
    L := (Length(Digits) shr 1) + 1;
  end
  else
  begin
    C := Op.Int;
    L := (Length(Digits) + 1) shr 1;
  end;
  { so many places are missing or left over in the root }
  AShift := Prec - L;
  { each digit of the root needs two digits of the number }
  if AShift >= 0 then
  begin
    C := BMul(C, Pow10(2 * AShift));
    Exact := True;
  end
  else
  { too many digits: remember whether something was lost }
  begin
    BigFloorDivMod(C, Pow10(-2 * AShift), Q, Remainder);
    C := Q;
    Exact := BIsZero(Remainder);
  end;
  E := E - AShift;
  { larger than the root, so the steps go down }
  N := Pow10(Prec);
  while True do
  { Newton's method for whole numbers }
  begin
    Q := BFloorDiv(C, N);
    if BCmp(N, Q) <= 0 then
      Break
    else
      N := BigShr(BAdd(N, Q), 1);
  end;
  { the root is exact if its square gives the number back }
  Exact := Exact and BigEqual(BMul(N, N), C);
  { use the natural exponent }
  if Exact then
  begin
    if AShift >= 0 then
      N := BFloorDiv(N, Pow10(AShift))
    else
      N := BMul(N, Pow10(-AShift));
    E := E + AShift;
  end
  { make sure that rounding sees that something is left }
  else if BIsZero(BMod(N, BI(5))) then
    N := BAdd(N, BI(1));
  Ans := DecFromTriple(0, BStr(N), E);
  Result := FixHalfEven(Ans, Ctx);
end;

function CompareTotalInt(const A, B: TDecimal): Integer;
var
  T: TDecimal;
begin
  T := A.CompareTotal(B);
  { turns -1, 0 and 1 back into a number }
  if T.Digits = '0' then
    Result := 0
  else if T.Sign = 1 then
    Result := -1
  else
    Result := 1;
end;

{ the NaN part of max/min/max_mag/min_mag; True when Ans is the result }
function MaxMinNaNs(const A, B: TDecimal; Ctx: TDecimalContext;
  out Ans: TDecimal): Boolean;
var
  SN, ON_: Integer;
begin
  Result := False;
  if (A.Kind <> dkFinite) or (B.Kind <> dkFinite) then
  begin
    SN := A.IsNaNCode;
    ON_ := B.IsNaNCode;
    if (SN <> 0) or (ON_ <> 0) then
    begin
      Result := True;
      { a single quiet NaN loses against a number }
      if (ON_ = 1) and (SN = 0) then
        Ans := Fix(A, Ctx)
      else if (SN = 1) and (ON_ = 0) then
        Ans := Fix(B, Ctx)
      { a signalling one, or two of them }
      else
        CheckNans(A, B, True, Ctx, Ans);
    end;
  end;
end;

function TDecimal.Max(const Other: TDecimal; Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  C: Integer;
begin
  Ctx := Ctx0(Ctx);
  if MaxMinNaNs(Self, Other, Ctx, Ans) then
    Exit(Ans);
  C := Cmp(Other);
  { equal numbers, such as 1 and 1.0, are told apart as well }
  if C = 0 then
    C := CompareTotalInt(Self, Other);
  if C = -1 then
    Ans := Other
  else
    Ans := Self;
  Result := Fix(Ans, Ctx);
end;

function TDecimal.Min(const Other: TDecimal; Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  C: Integer;
begin
  Ctx := Ctx0(Ctx);
  if MaxMinNaNs(Self, Other, Ctx, Ans) then
    Exit(Ans);
  C := Cmp(Other);
  { equal numbers, such as 1 and 1.0, are told apart as well }
  if C = 0 then
    C := CompareTotalInt(Self, Other);
  if C = -1 then
    Ans := Self
  else
    Ans := Other;
  Result := Fix(Ans, Ctx);
end;

function TDecimal.MaxMag(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  C: Integer;
begin
  Ctx := Ctx0(Ctx);
  if MaxMinNaNs(Self, Other, Ctx, Ans) then
    Exit(Ans);
  { the sizes without the signs }
  C := CopyAbs.Cmp(Other.CopyAbs);
  if C = 0 then
    C := CompareTotalInt(Self, Other);
  if C = -1 then
    Ans := Other
  else
    Ans := Self;
  Result := Fix(Ans, Ctx);
end;

function TDecimal.MinMag(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  C: Integer;
begin
  Ctx := Ctx0(Ctx);
  if MaxMinNaNs(Self, Other, Ctx, Ans) then
    Exit(Ans);
  { the sizes without the signs }
  C := CopyAbs.Cmp(Other.CopyAbs);
  if C = 0 then
    C := CompareTotalInt(Self, Other);
  if C = -1 then
    Ans := Self
  else
    Ans := Other;
  Result := Fix(Ans, Ctx);
end;

function TDecimal.Adjusted: Int64;
begin
  Result := DecAdjusted(Self);
end;

function TDecimal.Canonical: TDecimal;
begin
  Result := Self;
end;

function TDecimal.CopyAbs: TDecimal;
begin
  Result := DecFromTriple(0, Digits, Exponent, Kind);
end;

function TDecimal.CopyNegate: TDecimal;
begin
  { no rounding and no signals, not even for a NaN }
  if Sign <> 0 then
    Result := DecFromTriple(0, Digits, Exponent, Kind)
  else
    Result := DecFromTriple(1, Digits, Exponent, Kind);
end;

function TDecimal.CopySign(const Other: TDecimal): TDecimal;
begin
  Result := DecFromTriple(Other.Sign, Digits, Exponent, Kind);
end;

function TDecimal.Exp(Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  P, Adj, Extra, OutExp: Int64;
  Op: TWorkRep;
  C, Coeff: TBigNum;
begin
  Ctx := Ctx0(Ctx);
  if CheckNans1(Self, Ctx, Ans) then
    Exit(Ans);
  { the simple cases first }
  if IsInfinityCode = -1 then
    Exit(DecZero);
  if not DecIsTrue(Self) then
    Exit(DecOne);
  if IsInfinityCode = 1 then
    Exit(Self);
  P := Ctx.Prec;
  Adj := DecAdjusted(Self);
  { sure to overflow }
  if (Sign = 0) and (Adj > BLen(BMul(BAdd(BI(Ctx.Emax), BI(1)), BI(3)))) then
    Ans := DecFromTriple(0, '1', Ctx.Emax + 1)
  { sure to underflow }
  else if (Sign = 1) and
    (Adj > BLen(BMul(BAdd(BI(-Ctx.Etiny), BI(1)), BI(3)))) then
    Ans := DecFromTriple(0, '1', Ctx.Etiny - 1)
  { so close to 1 that only the rounding matters }
  else if (Sign = 0) and (Adj < -P) then
    Ans := DecFromTriple(0, '1' + StrRep('0', P - 1) + '1', -P)
  { the same from below }
  else if (Sign = 1) and (Adj < -P - 1) then
    Ans := DecFromTriple(0, StrRep('9', P + 1), -P - 1)
  else
  begin
    Op := WorkRep(Self);
    C := Op.Int;
    if Op.Sign = 1 then
      C := BigNeg(C);
    Extra := 3;
    { three more digits until the rounding is certain }
    while True do
    begin
      DExp(C, Op.Exp, P + Extra, Coeff, OutExp);
      if NotRoundingAmbiguous(Coeff, P) then
        Break;
      Inc(Extra, 3);
    end;
    Ans := DecFromTriple(0, BStr(Coeff), OutExp);
  end;
  Result := FixHalfEven(Ans, Ctx);
end;

function TDecimal.IsCanonical: Boolean;
{ every Decimal is written in just one way }
begin
  Result := True;
end;

function TDecimal.IsFinite: Boolean;
begin
  Result := Kind = dkFinite;
end;

function TDecimal.IsInfinite: Boolean;
begin
  Result := Kind = dkInfinity;
end;

function TDecimal.IsNaN: Boolean;
begin
  Result := Kind in [dkQNaN, dkSNaN];
end;

function TDecimal.IsNormal(Ctx: TDecimalContext): Boolean;
begin
  if (Kind <> dkFinite) or not DecIsTrue(Self) then
    Exit(False);
  { at least as large as the smallest normal number }
  Result := Ctx0(Ctx).Emin <= DecAdjusted(Self);
end;

function TDecimal.IsQNaN: Boolean;
begin
  Result := Kind = dkQNaN;
end;

function TDecimal.IsSigned: Boolean;
begin
  Result := Sign = 1;
end;

function TDecimal.IsSNaN: Boolean;
begin
  Result := Kind = dkSNaN;
end;

function TDecimal.IsSubnormal(Ctx: TDecimalContext): Boolean;
begin
  if (Kind <> dkFinite) or not DecIsTrue(Self) then
    Exit(False);
  { smaller than the smallest normal number }
  Result := DecAdjusted(Self) < Ctx0(Ctx).Emin;
end;

function TDecimal.IsZero: Boolean;
begin
  Result := (Kind = dkFinite) and (Digits = '0');
end;

function TDecimal.Ln(Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  Op: TWorkRep;
  P, Places: Int64;
  Coeff: TBigNum;
begin
  Ctx := Ctx0(Ctx);
  if CheckNans1(Self, Ctx, Ans) then
    Exit(Ans);
  { the simple cases first }
  if not DecIsTrue(Self) then
    Exit(DecInfinity(1));
  if IsInfinityCode = 1 then
    Exit(DecInfinity(0));
  if Cmp(DecOne) = 0 then
    Exit(DecZero);
  if Sign = 1 then
    Exit(Ctx.RaiseError(condInvalidOperation, 'ln of a negative value'));
  Op := WorkRep(Self);
  P := Ctx.Prec;
  { so many places give a few digits more than wanted }
  Places := P - LnExpBound(Self) + 2;
  { three more places until the rounding is certain }
  while True do
  begin
    Coeff := DLog(Op.Int, Op.Exp, Places);
    if NotRoundingAmbiguous(BigAbs(Coeff), P) then
      Break;
    Inc(Places, 3);
  end;
  Ans := DecFromTriple(Ord(BigSign(Coeff) < 0), BStr(BigAbs(Coeff)), -Places);
  Result := FixHalfEven(Ans, Ctx);
end;

function TDecimal.Log10(Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  Op: TWorkRep;
  P, Places: Int64;
  Coeff: TBigNum;
begin
  Ctx := Ctx0(Ctx);
  if CheckNans1(Self, Ctx, Ans) then
    Exit(Ans);
  { the simple cases first }
  if not DecIsTrue(Self) then
    Exit(DecInfinity(1));
  if IsInfinityCode = 1 then
    Exit(DecInfinity(0));
  if Sign = 1 then
    Exit(Ctx.RaiseError(condInvalidOperation, 'log10 of a negative value'));
  { a power of ten has a whole logarithm }
  if (Digits[1] = '1') and (SliceFrom(Digits, 1) =
    StrRep('0', Length(Digits) - 1)) then
    Ans := Decimal(Exponent + Length(Digits) - 1)
  else
  begin
    Op := WorkRep(Self);
    P := Ctx.Prec;
    { so many places give a few digits more than wanted }
    Places := P - Log10ExpBound(Self) + 2;
    { three more places until the rounding is certain }
    while True do
    begin
      Coeff := DLog10(Op.Int, Op.Exp, Places);
      if NotRoundingAmbiguous(BigAbs(Coeff), P) then
        Break;
      Inc(Places, 3);
    end;
    Ans := DecFromTriple(Ord(BigSign(Coeff) < 0), BStr(BigAbs(Coeff)),
      -Places);
  end;
  Result := FixHalfEven(Ans, Ctx);
end;

function TDecimal.Logb(Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
begin
  if CheckNans1(Self, Ctx, Ans) then
    Exit(Ans);
  Ctx := Ctx0(Ctx);
  { the size of infinity is infinity }
  if IsInfinityCode <> 0 then
    Exit(DecInfinity(0));
  { zero has no first digit }
  if not DecIsTrue(Self) then
    Exit(Ctx.RaiseErrorSign(condDivisionByZero, 'logb(0)', 1));
  Result := Fix(Decimal(DecAdjusted(Self)), Ctx);
end;

{ a row of the digits 0 and 1, without sign and exponent }
function IsLogical(const D: TDecimal): Boolean;
var
  I: Integer;
begin
  if (D.Sign <> 0) or (D.Kind <> dkFinite) or (D.Exponent <> 0) then
    Exit(False);
  for I := 1 to Length(D.Digits) do
    if not (D.Digits[I] in ['0', '1']) then
      Exit(False);
  Result := True;
end;

procedure FillLogical(Ctx: TDecimalContext; var OpA, OpB: string);
var
  Dif: Int64;
begin
  { zeros in front, or only the last digits }
  Dif := Ctx.Prec - Length(OpA);
  if Dif > 0 then
    OpA := StrRep('0', Dif) + OpA
  else if Dif < 0 then
    OpA := SliceFrom(OpA, -Ctx.Prec);
  Dif := Ctx.Prec - Length(OpB);
  if Dif > 0 then
    OpB := StrRep('0', Dif) + OpB
  else if Dif < 0 then
    OpB := SliceFrom(OpB, -Ctx.Prec);
end;

function LogicalOp(const A, B: TDecimal; Ctx: TDecimalContext;
  Op: Char): TDecimal;
var
  OpA, OpB, Res: string;
  I, X, Y, Z: Integer;
begin
  Ctx := Ctx0(Ctx);
  if (not IsLogical(A)) or (not IsLogical(B)) then
    Exit(Ctx.RaiseError(condInvalidOperation));
  OpA := A.Digits;
  OpB := B.Digits;
  FillLogical(Ctx, OpA, OpB);
  SetLength(Res, Length(OpA));
  { each digit on its own }
  for I := 1 to Length(OpA) do
  begin
    X := Ord(OpA[I]) - Ord('0');
    Y := Ord(OpB[I]) - Ord('0');
    case Op of
      '&': Z := X and Y;
      '|': Z := X or Y;
    else
      Z := X xor Y;
    end;
    Res[I] := Chr(Ord('0') + Z);
  end;
  { no zeros in front }
  Res := LStrip0(Res);
  if Res = '' then
    Res := '0';
  Result := DecFromTriple(0, Res, 0);
end;

function TDecimal.LogicalAnd(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
begin
  Result := LogicalOp(Self, Other, Ctx, '&');
end;

function TDecimal.LogicalInvert(Ctx: TDecimalContext): TDecimal;
begin
  Ctx := Ctx0(Ctx);
  { the opposite of each digit }
  Result := LogicalOp(Self, DecFromTriple(0, StrRep('1', Ctx.Prec), 0), Ctx,
    '^');
end;

function TDecimal.LogicalOr(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
begin
  Result := LogicalOp(Self, Other, Ctx, '|');
end;

function TDecimal.LogicalXor(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
begin
  Result := LogicalOp(Self, Other, Ctx, '^');
end;

function TDecimal.NextMinus(Ctx: TDecimalContext): TDecimal;
var
  Ans, NewSelf: TDecimal;
  C: TDecimalContext;
begin
  Ctx := Ctx0(Ctx);
  if CheckNans1(Self, Ctx, Ans) then
    Exit(Ans);
  { nothing lies below minus infinity }
  if IsInfinityCode = -1 then
    Exit(DecInfinity(1));
  { the largest finite number }
  if IsInfinityCode = 1 then
    Exit(DecFromTriple(0, StrRep('9', Ctx.Prec), Ctx.Etop));
  C := Ctx.Copy;
  try
    { rounding down gives the next number unless it was exact }
    C.Rounding := ROUND_FLOOR;
    C.IgnoredFlags := C.IgnoredFlags + AllSignals;
    NewSelf := Fix(Self, C);
    if NewSelf.Cmp(Self) <> 0 then
      Exit(NewSelf);
    { subtract less than the smallest step, then round down }
    Result := Sub(DecFromTriple(0, '1', C.Etiny - 1), C);
  finally
    C.Free;
  end;
end;

function TDecimal.NextPlus(Ctx: TDecimalContext): TDecimal;
var
  Ans, NewSelf: TDecimal;
  C: TDecimalContext;
begin
  Ctx := Ctx0(Ctx);
  if CheckNans1(Self, Ctx, Ans) then
    Exit(Ans);
  { nothing lies above infinity }
  if IsInfinityCode = 1 then
    Exit(DecInfinity(0));
  { the most negative finite number }
  if IsInfinityCode = -1 then
    Exit(DecFromTriple(1, StrRep('9', Ctx.Prec), Ctx.Etop));
  C := Ctx.Copy;
  try
    { rounding up gives the next number unless it was exact }
    C.Rounding := ROUND_CEILING;
    C.IgnoredFlags := C.IgnoredFlags + AllSignals;
    NewSelf := Fix(Self, C);
    if NewSelf.Cmp(Self) <> 0 then
      Exit(NewSelf);
    { add less than the smallest step, then round up }
    Result := Add(DecFromTriple(0, '1', C.Etiny - 1), C);
  finally
    C.Free;
  end;
end;

function TDecimal.NextToward(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  Comparison: Integer;
begin
  Ctx := Ctx0(Ctx);
  if CheckNans(Self, Other, True, Ctx, Ans) then
    Exit(Ans);
  Comparison := Cmp(Other);
  { equal already: only the sign is taken over }
  if Comparison = 0 then
    Exit(CopySign(Other));
  if Comparison = -1 then
    Ans := NextPlus(Ctx)
  else
    Ans := NextMinus(Ctx);
  { the signals that the two functions left out }
  if Ans.IsInfinityCode <> 0 then
  begin
    Ctx.RaiseErrorSign(condOverflow, 'Infinite result from next_toward',
      Ans.Sign);
    Ctx.RaiseError(condInexact);
    Ctx.RaiseError(condRounded);
  end
  { the result lies in the range of the subnormal numbers }
  else if DecAdjusted(Ans) < Ctx.Emin then
  begin
    Ctx.RaiseError(condUnderflow);
    Ctx.RaiseError(condSubnormal);
    Ctx.RaiseError(condInexact);
    Ctx.RaiseError(condRounded);
    if not DecIsTrue(Ans) then
      Ctx.RaiseError(condClamped);
  end;
  Result := Ans;
end;

function TDecimal.NumberClass(Ctx: TDecimalContext): string;
var
  Inf: Integer;
begin
  if IsSNaN then
    Exit('sNaN');
  if IsQNaN then
    Exit('NaN');
  { the names are those of the standard }
  Inf := IsInfinityCode;
  if Inf = 1 then
    Exit('+Infinity');
  if Inf = -1 then
    Exit('-Infinity');
  if IsZero then
  begin
    if Sign <> 0 then Exit('-Zero') else Exit('+Zero');
  end;
  if IsSubnormal(Ctx0(Ctx)) then
  begin
    if Sign <> 0 then Exit('-Subnormal') else Exit('+Subnormal');
  end;
  if Sign <> 0 then
    Result := '-Normal'
  else
    Result := '+Normal';
end;

function TDecimal.Radix: TDecimal;
begin
  Result := Decimal(10);
end;

function TDecimal.Rotate(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  ToRot, ToPad: Int64;
  RotDig, Rotated: string;
begin
  Ctx := Ctx0(Ctx);
  if CheckNans(Self, Other, True, Ctx, Ans) then
    Exit(Ans);
  { the second number must be a whole one with exponent 0 }
  if (Other.Kind <> dkFinite) or (Other.Exponent <> 0) then
    Exit(Ctx.RaiseError(condInvalidOperation));
  { and not go beyond the precision }
  if not DecIntInRange(Other, -Ctx.Prec, Ctx.Prec, ToRot) then
    Exit(Ctx.RaiseError(condInvalidOperation));
  if IsInfinityCode <> 0 then
    Exit(Self);
  RotDig := Digits;
  { exactly as many digits as the context has }
  ToPad := Ctx.Prec - Length(RotDig);
  if ToPad > 0 then
    RotDig := StrRep('0', ToPad) + RotDig
  else if ToPad < 0 then
    RotDig := SliceFrom(RotDig, -ToPad);
  { the digits leave on one side and come in at the other }
  Rotated := SliceFrom(RotDig, ToRot) + SliceTo(RotDig, ToRot);
  Rotated := LStrip0(Rotated);
  if Rotated = '' then
    Rotated := '0';
  Result := DecFromTriple(Sign, Rotated, Exponent);
end;

function TDecimal.ScaleB(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  LimInf, LimSup, V: Int64;
begin
  Ctx := Ctx0(Ctx);
  if CheckNans(Self, Other, True, Ctx, Ans) then
    Exit(Ans);
  { the second number must be a whole one with exponent 0 }
  if (Other.Kind <> dkFinite) or (Other.Exponent <> 0) then
    Exit(Ctx.RaiseError(condInvalidOperation));
  { a wide range, but not without end }
  LimInf := -2 * (Ctx.Emax + Ctx.Prec);
  LimSup := 2 * (Ctx.Emax + Ctx.Prec);
  if not DecIntInRange(Other, LimInf, LimSup, V) then
    Exit(Ctx.RaiseError(condInvalidOperation));
  if IsInfinityCode <> 0 then
    Exit(Self);
  { only the exponent changes }
  Result := Fix(DecFromTriple(Sign, Digits, Exponent + V), Ctx);
end;

function TDecimal.Shift(const Other: TDecimal;
  Ctx: TDecimalContext): TDecimal;
var
  Ans: TDecimal;
  ToRot, ToPad: Int64;
  RotDig, Shifted: string;
begin
  Ctx := Ctx0(Ctx);
  if CheckNans(Self, Other, True, Ctx, Ans) then
    Exit(Ans);
  { the second number must be a whole one with exponent 0 }
  if (Other.Kind <> dkFinite) or (Other.Exponent <> 0) then
    Exit(Ctx.RaiseError(condInvalidOperation));
  if not DecIntInRange(Other, -Ctx.Prec, Ctx.Prec, ToRot) then
    Exit(Ctx.RaiseError(condInvalidOperation));
  if IsInfinityCode <> 0 then
    Exit(Self);
  RotDig := Digits;
  { exactly as many digits as the context has }
  ToPad := Ctx.Prec - Length(RotDig);
  if ToPad > 0 then
    RotDig := StrRep('0', ToPad) + RotDig
  else if ToPad < 0 then
    RotDig := SliceFrom(RotDig, -ToPad);
  { to the right: digits are lost at the end }
  if ToRot < 0 then
    Shifted := SliceTo(RotDig, ToRot)
  { to the left: zeros come in, digits are lost in front }
  else
  begin
    Shifted := RotDig + StrRep('0', ToRot);
    Shifted := SliceFrom(Shifted, -Ctx.Prec);
  end;
  Shifted := LStrip0(Shifted);
  if Shifted = '' then
    Shifted := '0';
  Result := DecFromTriple(Sign, Shifted, Exponent);
end;

{ ------------------------------------------------------------------ }
{ __format__                                                           }
{ ------------------------------------------------------------------ }

type
  TFormatSpec = record
    Fill: string;
    Align: Char;
    SignCh: Char;
    NoNeg0: Boolean;
    Alt: Boolean;
    ZeroPad: Boolean;
    MinimumWidth: Int64;
    ThousandsSep: string;
    HasPrecision: Boolean;
    Precision: Int64;
    TypeCh: Char;            { #0 is None }
    Grouping: array of Integer;
    DecimalPoint: string;
  end;

{ the first byte tells how long a UTF-8 character is }
function Utf8CharLen(C: Char): Integer;
begin
  case Ord(C) of
    $00..$7F: Result := 1;
    $C0..$DF: Result := 2;
    $E0..$EF: Result := 3;
    $F0..$F7: Result := 4;
  else
    Result := 1;
  end;
end;

{ number of code points }
function CpLen(const S: string): Int64;
var
  I: Integer;
begin
  Result := 0;
  I := 1;
  while I <= Length(S) do
  begin
    Inc(I, Utf8CharLen(S[I]));
    Inc(Result);
  end;
end;

function StrTimes(const S: string; N: Int64): string;
var
  I: Int64;
begin
  Result := '';
  for I := 1 to N do
    Result := Result + S;
end;

{ _parse_format_specifier }
function ParseFormatSpecifier(const FormatSpec: string;
  const Conv: TDecimalLocaleConv): TFormatSpec;
var
  P, N, L, Q: Integer;
  S, Num: string;
  HasFill, HasAlign, HasThousands: Boolean;

  procedure Fail;
  begin
    raise PyRaise('ValueError', 'Invalid format specifier: ' + FormatSpec);
  end;

begin
  S := FormatSpec;
  N := Length(S);
  P := 1;
  Result.Fill := '';
  Result.Align := #0;
  HasFill := False;
  HasAlign := False;
  if N > 0 then
  begin
    { the fill character may take more than one byte }
    L := Utf8CharLen(S[1]);
    { a fill character counts only with an alignment after it }
    if (L + 1 <= N) and (S[L + 1] in ['<', '>', '=', '^']) then
    begin
      Result.Fill := System.Copy(S, 1, L);
      Result.Align := S[L + 1];
      HasFill := True;
      HasAlign := True;
      P := L + 2;
    end
    { an alignment alone }
    else if S[1] in ['<', '>', '=', '^'] then
    begin
      Result.Align := S[1];
      HasAlign := True;
      P := 2;
    end;
  end;
  Result.SignCh := #0;
  if (P <= N) and (S[P] in ['-', '+', ' ']) then
  begin
    Result.SignCh := S[P];
    Inc(P);
  end;
  { z: no minus sign in front of a zero }
  Result.NoNeg0 := (P <= N) and (S[P] = 'z');
  if Result.NoNeg0 then
    Inc(P);
  { #: always show the point }
  Result.Alt := (P <= N) and (S[P] = '#');
  if Result.Alt then
    Inc(P);
  { 0: fill with zeros after the sign }
  Result.ZeroPad := (P <= N) and (S[P] = '0');
  if Result.ZeroPad then
    Inc(P);
  Result.MinimumWidth := 0;
  if (P <= N) and (S[P] in ['1'..'9']) then
  begin
    Q := P;
    while (P <= N) and (S[P] in ['0'..'9']) do
      Inc(P);
    Num := System.Copy(S, Q, P - Q);
    if not TryStrToInt64(Num, Result.MinimumWidth) then
      raise PyRaise('ValueError', 'Too many decimal digits in format string');
  end;
  HasThousands := (P <= N) and (S[P] = ',');
  if HasThousands then
    Inc(P);
  Result.HasPrecision := False;
  Result.Precision := 0;
  if (P <= N) and (S[P] = '.') then
  begin
    { a zero must stand alone }
    if (P + 1 <= N) and (S[P + 1] = '0') then
    begin
      Result.HasPrecision := True;
      Result.Precision := 0;
      Inc(P, 2);
    end
    else if (P + 1 <= N) and (S[P + 1] in ['1'..'9']) then
    begin
      Inc(P);
      Q := P;
      while (P <= N) and (S[P] in ['0'..'9']) do
        Inc(P);
      Num := System.Copy(S, Q, P - Q);
      if not TryStrToInt64(Num, Result.Precision) then
        raise PyRaise('ValueError',
          'Too many decimal digits in format string');
      Result.HasPrecision := True;
    end
    else
      Fail;
  end;
  { the last letter tells the kind of number }
  Result.TypeCh := #0;
  if (P <= N) and (S[P] in ['e', 'E', 'f', 'F', 'g', 'G', 'n', '%']) then
  begin
    Result.TypeCh := S[P];
    Inc(P);
  end;
  { something is left that has no meaning }
  if P <= N then
    Fail;

  if Result.ZeroPad then
  begin
    { a zero in front stands for a fill and an alignment by itself }
    if HasFill then
      raise PyRaise('ValueError', 'Fill character conflicts with ''0'' in ' +
        'format specifier: ' + FormatSpec);
    if HasAlign then
      raise PyRaise('ValueError', 'Alignment conflicts with ''0'' in ' +
        'format specifier: ' + FormatSpec);
  end;
  { the defaults }
  if not HasFill then
    Result.Fill := ' ';
  if not HasAlign then
    Result.Align := '>';
  if Result.SignCh = #0 then
    Result.SignCh := '-';
  { at least one digit in total }
  if Result.HasPrecision and (Result.Precision = 0) then
    if (Result.TypeCh = #0) or (Result.TypeCh in ['g', 'G', 'n']) then
      Result.Precision := 1;
  { n takes its signs from the locale }
  if Result.TypeCh = 'n' then
  begin
    Result.TypeCh := 'g';
    if HasThousands then
      raise PyRaise('ValueError', 'Explicit thousands separator conflicts ' +
        'with ''n'' type in format specifier: ' + FormatSpec);
    Result.ThousandsSep := Conv.ThousandsSep;
    Result.Grouping := System.Copy(Conv.Grouping, 0, Length(Conv.Grouping));
    Result.DecimalPoint := Conv.DecimalPoint;
  end
  { groups of three, without end }
  else
  begin
    if HasThousands then
      Result.ThousandsSep := ','
    else
      Result.ThousandsSep := '';
    SetLength(Result.Grouping, 2);
    Result.Grouping[0] := 3;
    Result.Grouping[1] := 0;
    Result.DecimalPoint := '.';
  end;
end;

{ _format_align }
function FormatAlign(const ASign, Body: string;
  const Spec: TFormatSpec): string;
var
  Padding: string;
  PadLen, Half: Int64;
  I, Cut: Integer;
begin
  { counted in characters, not in bytes }
  PadLen := Spec.MinimumWidth - CpLen(ASign) - CpLen(Body);
  Padding := StrTimes(Spec.Fill, PadLen);
  case Spec.Align of
    '<': Result := ASign + Body + Padding;
    '>': Result := Padding + ASign + Body;
    '=': Result := ASign + Padding + Body;
    '^':
      begin
        if PadLen < 0 then
          PadLen := 0;
        Half := PadLen div 2;
        { padding[:half] in code points }
        Cut := 1;
        for I := 1 to Half do
          Inc(Cut, Utf8CharLen(Padding[Cut]));
        Result := System.Copy(Padding, 1, Cut - 1) + ASign + Body +
          System.Copy(Padding, Cut, MaxInt);
      end;
  else
    raise PyRaise('ValueError', 'Unrecognised alignment field');
  end;
end;

{ _insert_thousands_sep with _group_lengths }
function InsertThousandsSep(Digits: string; const Spec: TFormatSpec;
  MinWidth: Int64): string;
const
  CHAR_MAX = 127;
var
  Groups: array of string;
  G, NG, Idx: Integer;
  L: Int64;
  Infinite, Broke, Have: Boolean;
  Sep: string;

  procedure AddGroup(LL: Int64);
  begin
    SetLength(Groups, Length(Groups) + 1);
    Groups[High(Groups)] := StrRep('0', LL - Length(Digits)) +
      SliceFrom(Digits, -LL);
  end;

begin
  Sep := Spec.ThousandsSep;
  NG := Length(Spec.Grouping);
  Infinite := False;
  if NG = 0 then
    NG := 0
  { a 0 at the end: the group before it is repeated }
  else if (Spec.Grouping[NG - 1] = 0) and (NG >= 2) then
  begin
    Infinite := True;
    NG := NG - 1;
  end
  { the C library's sign for "no more groups" }
  else if Spec.Grouping[NG - 1] = CHAR_MAX then
    NG := NG - 1
  else
    raise PyRaise('ValueError', 'unrecognised format for grouping');
  Groups := nil;
  Broke := False;
  Idx := 0;
  while True do
  begin
    { the lengths of the groups from the right }
    if Idx < NG then
    begin
      G := Spec.Grouping[Idx];
      Have := True;
    end
    else if Infinite then
    begin
      G := Spec.Grouping[NG - 1];
      Have := True;
    end
    else
      Have := False;
    if not Have then
      Break;
    Inc(Idx);
    if G <= 0 then
      raise PyRaise('ValueError', 'group length should be positive');
    { as long as the group, but no longer than what is left }
    L := IMin(IMax(IMax(Length(Digits), MinWidth), 1), G);
    AddGroup(L);
    Digits := SliceTo(Digits, -L);
    Dec(MinWidth, L);
    { all digits are used and the width is reached }
    if (Digits = '') and (MinWidth <= 0) then
    begin
      Broke := True;
      Break;
    end;
    { the separator takes one place of the width }
    Dec(MinWidth, CpLen(Sep));
  end;
  { the rest is one long group }
  if not Broke then
  begin
    L := IMax(IMax(Length(Digits), MinWidth), 1);
    AddGroup(L);
  end;
  Result := '';
  { the groups were collected from right to left }
  for G := High(Groups) downto 0 do
  begin
    Result := Result + Groups[G];
    if G > 0 then
      Result := Result + Sep;
  end;
end;

{ _format_sign }
function FormatSign(IsNegative: Boolean; const Spec: TFormatSpec): string;
begin
  if IsNegative then
    Result := '-'
  { a plus or a space only if it was asked for }
  else if Spec.SignCh in [' ', '+'] then
    Result := Spec.SignCh
  else
    Result := '';
end;

{ _format_number }
function FormatNumber(IsNegative: Boolean; IntPart, FracPart: string;
  AExp: Int64; const Spec: TFormatSpec): string;
var
  ASign, EChar: string;
  MinWidth: Int64;
begin
  ASign := FormatSign(IsNegative, Spec);
  { the point belongs to the fraction }
  if (FracPart <> '') or Spec.Alt then
    FracPart := Spec.DecimalPoint + FracPart;
  { the exponent always has a sign }
  if (AExp <> 0) or (Spec.TypeCh in ['e', 'E']) then
  begin
    case Spec.TypeCh of
      'E', 'G': EChar := 'E';
    else
      EChar := 'e';
    end;
    if AExp >= 0 then
      FracPart := FracPart + EChar + '+' + IntToStr(AExp)
    else
      FracPart := FracPart + EChar + IntToStr(AExp);
  end;
  if Spec.TypeCh = '%' then
    FracPart := FracPart + '%';
  { how much is left for the digits in front of the point }
  if Spec.ZeroPad then
    MinWidth := Spec.MinimumWidth - CpLen(FracPart) - CpLen(ASign)
  else
    MinWidth := 0;
  IntPart := InsertThousandsSep(IntPart, Spec, MinWidth);
  Result := FormatAlign(ASign, IntPart + FracPart, Spec);
end;

function TDecimal.Format(const Spec: string; Ctx: TDecimalContext): string;
begin
  Result := Format(Spec, Ctx, CLocaleConv);
{ the plain format, without a locale }
end;

function TDecimal.Format(const Spec: string; Ctx: TDecimalContext;
  const Conv: TDecimalLocaleConv): string;
var
  FS: TFormatSpec;
  S: TDecimal;
  ASign, Body, IntPart, FracPart: string;
  Mode: TDecimalRounding;
  AdjustedSign: Integer;
  LeftDigits, DotPlace: Int64;
begin
  Ctx := Ctx0(Ctx);
  FS := ParseFormatSpecifier(Spec, Conv);
  { infinity and NaN are only aligned }
  if Kind <> dkFinite then
  begin
    ASign := FormatSign(Sign <> 0, FS);
    Body := CopyAbs.ToString;
    if FS.TypeCh = '%' then
      Body := Body + '%';
    Exit(FormatAlign(ASign, Body, FS));
  end;
  { no letter means g, in the case that the context has }
  if FS.TypeCh = #0 then
  begin
    if Ctx.Capitals <> 0 then FS.TypeCh := 'G' else FS.TypeCh := 'g';
  end;
  S := Self;
  { a percentage is 100 times larger }
  if FS.TypeCh = '%' then
    S := DecFromTriple(S.Sign, S.Digits, S.Exponent + 2);
  Mode := Ctx.Rounding;
  { round first; each kind counts the places in its own way }
  if FS.HasPrecision then
  begin
    if FS.TypeCh in ['e', 'E'] then
      S := RoundPlaces(S, FS.Precision + 1, Mode)
    else if FS.TypeCh in ['f', 'F', '%'] then
      S := Rescale(S, -FS.Precision, Mode)
    else if (FS.TypeCh in ['g', 'G']) and (Length(S.Digits) > FS.Precision) then
      S := RoundPlaces(S, FS.Precision, Mode);
  end;
  { the zeros of a zero are not shown }
  if (not DecIsTrue(S)) and (S.Exponent > 0) and (FS.TypeCh in ['f', 'F', '%']) then
    S := Rescale(S, 0, Mode);
  { a zero loses its minus sign with z }
  if (not DecIsTrue(S)) and FS.NoNeg0 and (S.Sign <> 0) then
    AdjustedSign := 0
  else
    AdjustedSign := S.Sign;
  LeftDigits := S.Exponent + Length(S.Digits);
  { one digit in front of the point }
  if FS.TypeCh in ['e', 'E'] then
  begin
    if (not DecIsTrue(S)) and FS.HasPrecision then
      DotPlace := 1 - FS.Precision
    else
      DotPlace := 1;
  end
  { no exponent }
  else if FS.TypeCh in ['f', 'F', '%'] then
    DotPlace := LeftDigits
  { g: the same rule as for str() }
  else
  begin
    if (S.Exponent <= 0) and (LeftDigits > -6) then
      DotPlace := LeftDigits
    else
      DotPlace := 1;
  end;
  { the point lies in front of all digits }
  if DotPlace < 0 then
  begin
    IntPart := '0';
    FracPart := StrRep('0', -DotPlace) + S.Digits;
  end
  { the point lies behind all digits }
  else if DotPlace > Length(S.Digits) then
  begin
    IntPart := S.Digits + StrRep('0', DotPlace - Length(S.Digits));
    FracPart := '';
  end
  else
  { the point lies between the digits }
  begin
    IntPart := SliceTo(S.Digits, DotPlace);
    if IntPart = '' then
      IntPart := '0';
    FracPart := SliceFrom(S.Digits, DotPlace);
  end;
  Result := FormatNumber(AdjustedSign <> 0, IntPart, FracPart,
    LeftDigits - DotPlace, FS);
end;

{ ------------------------------------------------------------------ }
{ operators                                                            }
{ ------------------------------------------------------------------ }

class operator TDecimal.:= (V: Int64): TDecimal;
begin
  Result := Decimal(V);
end;

class operator TDecimal.+ (const A, B: TDecimal): TDecimal;
begin
  Result := A.Add(B);
end;

class operator TDecimal.- (const A, B: TDecimal): TDecimal;
begin
  Result := A.Sub(B);
end;

class operator TDecimal.* (const A, B: TDecimal): TDecimal;
begin
  Result := A.Mul(B);
end;

class operator TDecimal./ (const A, B: TDecimal): TDecimal;
begin
  Result := A.TrueDiv(B);
end;

class operator TDecimal.div (const A, B: TDecimal): TDecimal;
begin
  Result := A.FloorDiv(B);
end;

class operator TDecimal.mod (const A, B: TDecimal): TDecimal;
begin
  Result := A.Modulo(B);
end;

class operator TDecimal.- (const A: TDecimal): TDecimal;
begin
  Result := A.Neg;
end;

class operator TDecimal.= (const A, B: TDecimal): Boolean;
begin
  Result := A.Eq(B);
end;

class operator TDecimal.<> (const A, B: TDecimal): Boolean;
begin
  Result := A.Ne(B);
end;

class operator TDecimal.< (const A, B: TDecimal): Boolean;
begin
  Result := A.Lt(B);
end;

class operator TDecimal.<= (const A, B: TDecimal): Boolean;
begin
  Result := A.Le(B);
end;

class operator TDecimal.> (const A, B: TDecimal): Boolean;
begin
  Result := A.Gt(B);
end;

class operator TDecimal.>= (const A, B: TDecimal): Boolean;
begin
  Result := A.Ge(B);
end;

{ ------------------------------------------------------------------ }
{ Context methods                                                      }
{ ------------------------------------------------------------------ }

function TDecimalContext.CreateDecimal(const S: string): TDecimal;
var
  D: TDecimal;
begin
  { stricter than Decimal(): no spaces and no underscores }
  if (S <> PyStrip(S)) or (System.Pos('_', S) > 0) then
    Exit(RaiseError(condConversionSyntax,
      'trailing or leading whitespace and underscores are not permitted.'));
  D := Decimal(S, Self);
  { the payload must fit into the context }
  if (D.IsNaNCode <> 0) and (Length(D.Digits) > FPrec - FClamp) then
    Exit(RaiseError(condConversionSyntax, 'diagnostic info too long in NaN'));
  { differs from Decimal(): the result is rounded }
  Result := Fix(D, Self);
end;

function TDecimalContext.CreateDecimal(V: Int64): TDecimal;
begin
  Result := CreateDecimal(Decimal(V));
end;

function TDecimalContext.CreateDecimal(const V: TDecimal): TDecimal;
begin
  if (V.IsNaNCode <> 0) and (Length(V.Digits) > FPrec - FClamp) then
    Exit(RaiseError(condConversionSyntax, 'diagnostic info too long in NaN'));
  Result := Fix(V, Self);
end;

function TDecimalContext.CreateDecimalFloat(F: Double): TDecimal;
begin
  { also signals that a float was used }
  Result := CreateDecimal(DecimalFromFloatValue(F, Self));
end;

function TDecimalContext.CreateDecimalFromFloat(F: Double): TDecimal;
begin
  Result := Fix(DecimalFromFloat(F), Self);
end;

{ the methods below call those of TDecimal with this context }
function TDecimalContext.Abs(const A: TDecimal): TDecimal;
begin
  Result := A.AbsValue(True, Self);
end;

function TDecimalContext.Add(const A, B: TDecimal): TDecimal;
begin
  Result := A.Add(B, Self);
end;

function TDecimalContext.Canonical(const A: TDecimal): TDecimal;
begin
  Result := A.Canonical;
end;

function TDecimalContext.Compare(const A, B: TDecimal): TDecimal;
begin
  Result := A.Compare(B, Self);
end;

function TDecimalContext.CompareSignal(const A, B: TDecimal): TDecimal;
begin
  Result := A.CompareSignal(B, Self);
end;

function TDecimalContext.CompareTotal(const A, B: TDecimal): TDecimal;
begin
  Result := A.CompareTotal(B);
end;

function TDecimalContext.CompareTotalMag(const A, B: TDecimal): TDecimal;
begin
  Result := A.CompareTotalMag(B);
end;

function TDecimalContext.CopyAbs(const A: TDecimal): TDecimal;
begin
  Result := A.CopyAbs;
end;

function TDecimalContext.CopyDecimal(const A: TDecimal): TDecimal;
begin
  Result := A;
end;

function TDecimalContext.CopyNegate(const A: TDecimal): TDecimal;
begin
  Result := A.CopyNegate;
end;

function TDecimalContext.CopySign(const A, B: TDecimal): TDecimal;
begin
  Result := A.CopySign(B);
end;

function TDecimalContext.Divide(const A, B: TDecimal): TDecimal;
begin
  Result := A.TrueDiv(B, Self);
end;

function TDecimalContext.DivideInt(const A, B: TDecimal): TDecimal;
begin
  Result := A.FloorDiv(B, Self);
end;

procedure TDecimalContext.DivMod(const A, B: TDecimal; out Q, R: TDecimal);
begin
  A.DivMod(B, Q, R, Self);
end;

function TDecimalContext.Exp(const A: TDecimal): TDecimal;
begin
  Result := A.Exp(Self);
end;

function TDecimalContext.Fma(const A, B, C: TDecimal): TDecimal;
begin
  Result := A.Fma(B, C, Self);
end;

function TDecimalContext.IsCanonical(const A: TDecimal): Boolean;
begin
  Result := A.IsCanonical;
end;

function TDecimalContext.IsFinite(const A: TDecimal): Boolean;
begin
  Result := A.IsFinite;
end;

function TDecimalContext.IsInfinite(const A: TDecimal): Boolean;
begin
  Result := A.IsInfinite;
end;

function TDecimalContext.IsNaN(const A: TDecimal): Boolean;
begin
  Result := A.IsNaN;
end;

function TDecimalContext.IsNormal(const A: TDecimal): Boolean;
begin
  Result := A.IsNormal(Self);
end;

function TDecimalContext.IsQNaN(const A: TDecimal): Boolean;
begin
  Result := A.IsQNaN;
end;

function TDecimalContext.IsSigned(const A: TDecimal): Boolean;
begin
  Result := A.IsSigned;
end;

function TDecimalContext.IsSNaN(const A: TDecimal): Boolean;
begin
  Result := A.IsSNaN;
end;

function TDecimalContext.IsSubnormal(const A: TDecimal): Boolean;
begin
  Result := A.IsSubnormal(Self);
end;

function TDecimalContext.IsZero(const A: TDecimal): Boolean;
begin
  Result := A.IsZero;
end;

function TDecimalContext.Ln(const A: TDecimal): TDecimal;
begin
  Result := A.Ln(Self);
end;

function TDecimalContext.Log10(const A: TDecimal): TDecimal;
begin
  Result := A.Log10(Self);
end;

function TDecimalContext.Logb(const A: TDecimal): TDecimal;
begin
  Result := A.Logb(Self);
end;

function TDecimalContext.LogicalAnd(const A, B: TDecimal): TDecimal;
begin
  Result := A.LogicalAnd(B, Self);
end;

function TDecimalContext.LogicalInvert(const A: TDecimal): TDecimal;
begin
  Result := A.LogicalInvert(Self);
end;

function TDecimalContext.LogicalOr(const A, B: TDecimal): TDecimal;
begin
  Result := A.LogicalOr(B, Self);
end;

function TDecimalContext.LogicalXor(const A, B: TDecimal): TDecimal;
begin
  Result := A.LogicalXor(B, Self);
end;

function TDecimalContext.Max(const A, B: TDecimal): TDecimal;
begin
  Result := A.Max(B, Self);
end;

function TDecimalContext.MaxMag(const A, B: TDecimal): TDecimal;
begin
  Result := A.MaxMag(B, Self);
end;

function TDecimalContext.Min(const A, B: TDecimal): TDecimal;
begin
  Result := A.Min(B, Self);
end;

function TDecimalContext.MinMag(const A, B: TDecimal): TDecimal;
begin
  Result := A.MinMag(B, Self);
end;

function TDecimalContext.Minus(const A: TDecimal): TDecimal;
begin
  Result := A.Neg(Self);
end;

function TDecimalContext.Multiply(const A, B: TDecimal): TDecimal;
begin
  Result := A.Mul(B, Self);
end;

function TDecimalContext.NextMinus(const A: TDecimal): TDecimal;
begin
  Result := A.NextMinus(Self);
end;

function TDecimalContext.NextPlus(const A: TDecimal): TDecimal;
begin
  Result := A.NextPlus(Self);
end;

function TDecimalContext.NextToward(const A, B: TDecimal): TDecimal;
begin
  Result := A.NextToward(B, Self);
end;

function TDecimalContext.Normalize(const A: TDecimal): TDecimal;
begin
  Result := A.Normalize(Self);
end;

function TDecimalContext.NumberClass(const A: TDecimal): string;
begin
  Result := A.NumberClass(Self);
end;

function TDecimalContext.Plus(const A: TDecimal): TDecimal;
begin
  Result := A.Pos(Self);
end;

function TDecimalContext.Power(const A, B: TDecimal): TDecimal;
begin
  Result := A.Pow(B, Self);
end;

function TDecimalContext.Power(const A, B, AModulo: TDecimal): TDecimal;
begin
  Result := A.PowMod(B, AModulo, Self);
end;

function TDecimalContext.Quantize(const A, B: TDecimal): TDecimal;
begin
  Result := A.Quantize(B, Self);
end;

function TDecimalContext.Radix: TDecimal;
begin
  Result := Decimal(10);
end;

function TDecimalContext.Remainder(const A, B: TDecimal): TDecimal;
begin
  Result := A.Modulo(B, Self);
end;

function TDecimalContext.RemainderNear(const A, B: TDecimal): TDecimal;
begin
  Result := A.RemainderNear(B, Self);
end;

function TDecimalContext.Rotate(const A, B: TDecimal): TDecimal;
begin
  Result := A.Rotate(B, Self);
end;

function TDecimalContext.SameQuantum(const A, B: TDecimal): Boolean;
begin
  Result := A.SameQuantum(B);
end;

function TDecimalContext.ScaleB(const A, B: TDecimal): TDecimal;
begin
  Result := A.ScaleB(B, Self);
end;

function TDecimalContext.Shift(const A, B: TDecimal): TDecimal;
begin
  Result := A.Shift(B, Self);
end;

function TDecimalContext.Sqrt(const A: TDecimal): TDecimal;
begin
  Result := A.Sqrt(Self);
end;

function TDecimalContext.Subtract(const A, B: TDecimal): TDecimal;
begin
  Result := A.Sub(B, Self);
end;

function TDecimalContext.ToEngString(const A: TDecimal): string;
begin
  Result := A.ToEngString(Self);
end;

function TDecimalContext.ToSciString(const A: TDecimal): string;
begin
  Result := A.ToString(Self);
end;

function TDecimalContext.ToIntegralExact(const A: TDecimal): TDecimal;
begin
  Result := A.ToIntegralExact(Self);
end;

function TDecimalContext.ToIntegralValue(const A: TDecimal): TDecimal;
begin
  Result := A.ToIntegralValue(Self);
end;

function TDecimalContext.ToIntegral(const A: TDecimal): TDecimal;
begin
  Result := A.ToIntegralValue(Self);
end;

procedure FreeOwned;
var
  I: Integer;
begin
  { all contexts that this unit made for the threads }
  for I := 0 to High(OwnedContexts) do
    OwnedContexts[I].Free;
  OwnedContexts := nil;
end;

initialization
  { the lock must be there before the first context is made }
  InitCriticalSection(OwnedLock);
  { the three contexts of the decimal module }
  DefaultContext := TDecimalContext.CreateFull(28, ROUND_HALF_EVEN,
    -999999, 999999, 1, 0, [],
    [sigDivisionByZero, sigOverflow, sigInvalidOperation]);
  { copies of the default one, except for what follows }
  BasicContext := TDecimalContext.Create;
  BasicContext.Prec := 9;
  BasicContext.Rounding := ROUND_HALF_UP;
  BasicContext.Traps := [sigDivisionByZero, sigOverflow,
    sigInvalidOperation, sigClamped, sigUnderflow];
  ExtendedContext := TDecimalContext.Create;
  ExtendedContext.Prec := 9;
  ExtendedContext.Rounding := ROUND_HALF_EVEN;
  { no signal raises, all errors give special values }
  ExtendedContext.Traps := [];

finalization
  FreeOwned;
  FreeAndNil(DefaultContext);
  FreeAndNil(BasicContext);
  FreeAndNil(ExtendedContext);
  DoneCriticalSection(OwnedLock);
end.
