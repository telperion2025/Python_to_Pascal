program test_MathX;

{ Console test runner for the MathX unit.
  Known-answer golden values were generated from real CPython 3.12
  (Modules/mathmodule.c) on 2026-12-06; those of math_goldens.inc come from
  src/math_goldens.py. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, BigNum, MathX;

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

procedure CheckNear(Expected, Actual: Double; const What: string);
begin
  Check(Abs(Expected - Actual) <= 1e-12 + Abs(Expected) * 1e-12, What +
    Format(' (expected %.17g, got %.17g)', [Expected, Actual]));
end;

procedure CheckInt64(Expected, Actual: Int64; const What: string);
begin
  Check(Expected = Actual, What +
    Format(' (expected %d, got %d)', [Expected, Actual]));
end;

{$I math_goldens.inc}

type
  { one argument or result of a golden line: a float, a whole number, a
    truth value or an error }
  TGolden = record
    Kind: Char;
    Float: Double;
    Whole: BigNum.TBigNum;
    Error: string;
  end;
  TGoldens = array of TGolden;

function FloatValue(X: Double): TGolden;
begin
  Result := Default(TGolden);
  Result.Kind := 'f';
  Result.Float := X;
end;

function WholeValue(const X: BigNum.TBigNum): TGolden;
begin
  Result := Default(TGolden);
  Result.Kind := 'i';
  Result.Whole := X;
end;

function BoolValue(X: Boolean): TGolden;
begin
  Result := WholeValue(BigNum.BigFromInt64(Ord(X)));
end;

function ParseGolden(const S: string): TGolden;
var
  Bits: QWord;
begin
  Result := Default(TGolden);
  case S[1] of
    'n': Result := FloatValue(MathX.NaN);
    'f':
      begin
        Bits := StrToQWord('$' + Copy(S, 2, 16));
        Result.Kind := 'f';
        Move(Bits, Result.Float, SizeOf(Bits));
      end;
    'b', 'i': Result := WholeValue(BigNum.BigFromString(Copy(S, 2, MaxInt)));
  else
    Result.Kind := '!';
    Result.Error := Copy(S, 2, MaxInt);
  end;
end;

{ the values between the blanks; an error keeps its blanks }
function ParseGoldens(S: string): TGoldens;
var
  P: Integer;
begin
  Result := nil;
  while S <> '' do
  begin
    P := Pos(' ', S);
    if (S[1] = '!') or (P = 0) then
      P := Length(S) + 1;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := ParseGolden(Copy(S, 1, P - 1));
    Delete(S, 1, P);
  end;
end;

function Floats(const A: TGoldens): PyTypes.TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I].Float;
end;

type
  TWholes = array of BigNum.TBigNum;

function Wholes(const A: TGoldens): TWholes;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I].Whole;
end;

function CallOne(const Name: string; X: Double; out R: Double): Boolean;
begin
  Result := True;
  case Name of
    'sin': R := MathX.Sin(X);
    'cos': R := MathX.Cos(X);
    'tan': R := MathX.Tan(X);
    'asin': R := MathX.Asin(X);
    'acos': R := MathX.Acos(X);
    'atan': R := MathX.Atan(X);
    'sinh': R := MathX.Sinh(X);
    'cosh': R := MathX.Cosh(X);
    'tanh': R := MathX.Tanh(X);
    'asinh': R := MathX.Asinh(X);
    'acosh': R := MathX.Acosh(X);
    'atanh': R := MathX.Atanh(X);
    'exp': R := MathX.Exp(X);
    'exp2': R := MathX.Exp2(X);
    'expm1': R := MathX.Expm1(X);
    'log': R := MathX.Log(X);
    'log2': R := MathX.Log2(X);
    'log10': R := MathX.Log10(X);
    'log1p': R := MathX.Log1p(X);
    'erf': R := MathX.Erf(X);
    'erfc': R := MathX.Erfc(X);
    'gamma': R := MathX.Gamma(X);
    'lgamma': R := MathX.Lgamma(X);
    'cbrt': R := MathX.Cbrt(X);
    'sqrt': R := MathX.Sqrt(X);
    'degrees': R := MathX.Degrees(X);
    'radians': R := MathX.Radians(X);
    'fabs': R := MathX.Fabs(X);
    'ulp': R := MathX.Ulp(X);
  else
    R := 0.0;
    Result := False;
  end;
end;

{ calls the function with the arguments A, or with the two lists A and B }
function CallGolden(const Name: string; const A, B: TGoldens): TGoldens;
var
  R, F, W: Double;
  E: Integer;
  N, K: BigNum.TBigNum;
begin
  Result := nil;
  SetLength(Result, 1);
  R := 0.0;
  if (Length(A) = 1) and (A[0].Kind = 'f') and
    CallOne(Name, A[0].Float, R) then
  begin
    Result[0] := FloatValue(R);
    Exit;
  end;
  N := BigNum.BigZero;
  K := BigNum.BigZero;
  if Length(A) > 0 then
    N := A[0].Whole;
  if Length(A) > 1 then
    K := A[1].Whole;
  case Name of
    'isnan': Result[0] := BoolValue(MathX.IsNaN(A[0].Float));
    'isinf': Result[0] := BoolValue(MathX.IsInf(A[0].Float));
    'isfinite': Result[0] := BoolValue(MathX.IsFinite(A[0].Float));
    'ceil': Result[0] := WholeValue(MathX.BigCeil(A[0].Float));
    'floor': Result[0] := WholeValue(MathX.BigFloor(A[0].Float));
    'trunc': Result[0] := WholeValue(MathX.BigTrunc(A[0].Float));
    'frexp':
      begin
        MathX.Frexp(A[0].Float, F, E);
        SetLength(Result, 2);
        Result[0] := FloatValue(F);
        Result[1] := WholeValue(BigNum.BigFromInt64(E));
      end;
    'modf':
      begin
        MathX.Modf(A[0].Float, F, W);
        SetLength(Result, 2);
        Result[0] := FloatValue(F);
        Result[1] := FloatValue(W);
      end;
    'atan2': Result[0] := FloatValue(MathX.Atan2(A[0].Float, A[1].Float));
    'pow': Result[0] := FloatValue(MathX.Pow(A[0].Float, A[1].Float));
    'copysign':
      Result[0] := FloatValue(MathX.Copysign(A[0].Float, A[1].Float));
    'fmod': Result[0] := FloatValue(MathX.Fmod(A[0].Float, A[1].Float));
    'remainder':
      Result[0] := FloatValue(MathX.Remainder(A[0].Float, A[1].Float));
    'hypot': Result[0] := FloatValue(MathX.Hypot(A[0].Float, A[1].Float));
    'nextafter':
      if Length(A) = 2 then
        Result[0] := FloatValue(MathX.Nextafter(A[0].Float, A[1].Float))
      else
        Result[0] := FloatValue(MathX.Nextafter(A[0].Float, A[1].Float,
          A[2].Whole));
    'ldexp': Result[0] := FloatValue(MathX.Ldexp(A[0].Float,
      BigNum.BigToInt64(K)));
    'isclose': Result[0] := BoolValue(MathX.IsClose(A[0].Float, A[1].Float,
      A[2].Float, A[3].Float));
    'hypots': Result[0] := FloatValue(MathX.Hypot(Floats(A)));
    'fsum': Result[0] := FloatValue(MathX.Fsum(Floats(A)));
    'prod': Result[0] := FloatValue(MathX.Prod(Floats(A)));
    'dist': Result[0] := FloatValue(MathX.Dist(Floats(A), Floats(B)));
    'sumprod': Result[0] := FloatValue(MathX.SumProd(Floats(A), Floats(B)));
    'log':
      if Length(A) = 1 then
        Result[0] := FloatValue(MathX.Log(N))
      else if A[0].Kind = 'f' then
        Result[0] := FloatValue(MathX.Log(A[0].Float, A[1].Float))
      else
        Result[0] := FloatValue(MathX.Log(N, K));
    'log2': Result[0] := FloatValue(MathX.Log2(N));
    'log10': Result[0] := FloatValue(MathX.Log10(N));
    'factorial': Result[0] := WholeValue(MathX.BigFactorial(N));
    'comb': Result[0] := WholeValue(MathX.BigComb(N, K));
    'perm':
      if Length(A) = 1 then
        Result[0] := WholeValue(MathX.BigPerm(BigNum.BigToInt64(N)))
      else
        Result[0] := WholeValue(MathX.BigPerm(N, K));
    'gcd': Result[0] := WholeValue(MathX.BigGcdAll(Wholes(A)));
    'lcm': Result[0] := WholeValue(MathX.BigLcmAll(Wholes(A)));
    'isqrt': Result[0] := WholeValue(MathX.BigIsqrt(N));
    'bigprod': Result[0] := WholeValue(MathX.BigProd(Wholes(A)));
    'bigprod3': Result[0] := WholeValue(MathX.BigProd(Wholes(A),
      BigNum.BigFromInt64(-3)));
    'bigsumprod':
      Result[0] := WholeValue(MathX.BigSumProd(Wholes(A), Wholes(B)));
  else
    raise Exception.Create('no such golden: ' + Name);
  end;
end;

{ the Int64 function gives the same where the result fits, and otherwise
  'math range error'; False where there is no such function }
function CallSmall(const Name: string; const A: TGoldens;
  out R: Int64): Boolean;
var
  Small: array of Int64 = nil;
  I: Integer;
begin
  R := 0;
  SetLength(Small, Length(A));
  Result := False;
  for I := 0 to High(A) do
    if A[I].Kind = 'f' then
    begin
      case Name of
        'ceil': R := MathX.Ceil(A[0].Float);
        'floor': R := MathX.Floor(A[0].Float);
        'trunc': R := MathX.Trunc(A[0].Float);
      else
        Exit;
      end;
      Exit(True);
    end
    else if not BigNum.BigTryToInt64(A[I].Whole, Small[I]) then
      Exit;
  Result := True;
  case Name of
    'factorial': R := MathX.Factorial(Small[0]);
    'comb': R := MathX.Comb(Small[0], Small[1]);
    'perm':
      if Length(A) = 1 then
        R := MathX.Perm(Small[0])
      else
        R := MathX.Perm(Small[0], Small[1]);
    'gcd': R := MathX.GcdAll(Small);
    'lcm': R := MathX.LcmAll(Small);
    'isqrt': R := MathX.Isqrt(Small[0]);
  else
    Result := False;
  end;
end;

{ how many numbers lie between A and B }
function Steps(A, B: Double): Double;
var
  IA, IB: Int64;
begin
  Move(A, IA, SizeOf(IA));
  Move(B, IB, SizeOf(IB));
  { negative numbers go below 0, and -0.0 is one step from 0.0 }
  if IA < 0 then
    IA := Low(Int64) - IA - 1;
  if IB < 0 then
    IB := Low(Int64) - IB - 1;
  Result := Abs(Double(IA) - Double(IB));
end;

{ the name of Python's error }
function ErrorName(E: Exception): string;
begin
  if E is MathX.EMathValueError then
    Result := 'ValueError'
  else if E is MathX.EMathOverflowError then
    Result := 'OverflowError'
  else if E is MathX.EMathZeroDivisionError then
    Result := 'ZeroDivisionError'
  else
    Result := E.ClassName;
  Result := Result + ':' + E.Message;
end;

function Show(const A: TGoldens): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
    case A[I].Kind of
      'f':
        if MathX.IsNaN(A[I].Float) then
          Result := Result + ' nan'
        else
          Result := Result + Format(' %.17g', [A[I].Float]);
      'i': Result := Result + ' ' + BigNum.BigToString(A[I].Whole);
    else
      Result := Result + ' ' + A[I].Error;
    end;
end;

{ Expected and Actual are the same, but for the last digits of a float where
  the C library of Python and this unit may differ by Allowed numbers }
function SameGoldens(const Name: string; const Expected, Actual: TGoldens;
  Allowed: Integer): Boolean;
var
  I: Integer;
begin
  Result := Length(Expected) = Length(Actual);
  if not Result then
    Exit;
  for I := 0 to High(Expected) do
  begin
    if Expected[I].Kind <> Actual[I].Kind then
      Exit(False);
    case Expected[I].Kind of
      'f':
        if MathX.IsNaN(Expected[I].Float) or MathX.IsNaN(Actual[I].Float) then
          Result := MathX.IsNaN(Expected[I].Float) and
            MathX.IsNaN(Actual[I].Float)
        else
          Result := (Steps(Expected[I].Float, Actual[I].Float) <= Allowed) or
            { near its zeros lgamma is the difference of larger numbers }
            ((Name = 'lgamma') and not MathX.IsInf(Expected[I].Float) and
            (Abs(Expected[I].Float - Actual[I].Float) < 4e-15));
      'i': Result := BigNum.BigEqual(Expected[I].Whole, Actual[I].Whole);
    else
      Result := Expected[I].Error = Actual[I].Error;
    end;
    if not Result then
      Exit;
  end;
end;

procedure TestGoldens;
var
  I, P, Allowed: Integer;
  Line, Name, Args, Error: string;
  A, B, Expected, Actual: TGoldens;
  Small, Wanted: Int64;
begin
  for I := 0 to High(Goldens) do
  begin
    Line := Goldens[I];
    P := Pos('|', Line);
    Name := Copy(Line, 1, P - 1);
    Delete(Line, 1, P);
    P := Pos('|', Line);
    Args := Copy(Line, 1, P - 1);
    Expected := ParseGoldens(Copy(Line, P + 1, MaxInt));
    P := Pos('/', Args + '/');
    A := ParseGoldens(Copy(Args, 1, P - 1));
    B := ParseGoldens(Copy(Args, P + 1, MaxInt));
    case Name of
      'sin', 'cos', 'tan', 'asin', 'acos', 'atan', 'sinh', 'cosh', 'tanh',
      'asinh', 'acosh', 'atanh', 'exp', 'exp2', 'expm1', 'log', 'log2',
      'log10', 'log1p', 'erf', 'erfc', 'cbrt', 'pow', 'atan2':
        Allowed := 3;
      'gamma', 'lgamma': Allowed := 8;
    else
      Allowed := 0;
    end;
    SetLength(Actual, 1);
    Actual[0] := Default(TGolden);
    try
      Actual := CallGolden(Name, A, B);
    except
      on E: Exception do
      begin
        Actual[0].Kind := '!';
        Actual[0].Error := ErrorName(E);
      end;
    end;
    Check(SameGoldens(Name, Expected, Actual, Allowed), Name + '(' +
      Show(A) + ' /' + Show(B) + ') expected' + Show(Expected) + ', got' +
      Show(Actual));
    { once more with Int64 }
    Error := '';
    Small := 0;
    try
      if not CallSmall(Name, A, Small) then
        Continue;
    except
      on E: Exception do
        Error := ErrorName(E);
    end;
    if Expected[0].Kind = '!' then
      Check(Error = Expected[0].Error, 'small ' + Name + '(' + Show(A) +
        '): ' + Error)
    else if BigNum.BigTryToInt64(Expected[0].Whole, Wanted) then
      Check((Error = '') and (Small = Wanted), 'small ' + Name + '(' +
        Show(A) + '): ' + Error + IntToStr(Small))
    else
      Check(Error = 'OverflowError:math range error', 'small ' + Name + '(' +
        Show(A) + '): ' + Error + IntToStr(Small));
  end;
end;

{ values from Python 3.12 for faults that were found while commenting }
procedure TestLaterFixes;

  { a constant has more digits than a Double until it is passed on }
  function Same(A, B: Double): Boolean;
  begin
    Result := A = B;
  end;

begin
  Check(Same(MathX.Fmod(1e17, 3), 1.0), 'fmod 1e17');
  Check(Same(MathX.Fmod(1e300, 7), 1.0), 'fmod 1e300');
  Check(Same(MathX.Fmod(-1e17, 3), -1.0), 'fmod negative');
  Check(Same(MathX.Fmod(7 * 5e-324, 3 * 5e-324), 5e-324), 'fmod tiny');
  Check(Same(MathX.Remainder(1e17, 3), 1.0), 'remainder 1e17');
  Check(Same(MathX.Remainder(1e300, 7), 1.0), 'remainder 1e300');
  Check(Same(MathX.Remainder(1e300, 0.1),
    0.00011215964963492975), 'remainder 1e300 by 0.1');
  Check(Same(MathX.Remainder(5, 2), 1.0), 'remainder tie down');
  Check(Same(MathX.Remainder(7, 2), -1.0), 'remainder tie up');
  Check(Same(MathX.Pow(1.1, 37), 34.00394858615784), 'pow 1.1 37');
  Check(Same(MathX.Pow(1.0001, 12345), 3.4364476540328197), 'pow 1.0001');
  Check(Same(MathX.Pow(3, -5), 0.00411522633744856), 'pow negative');
  Check(Same(MathX.Pow(2, -1074), 5e-324), 'pow smallest');
  Check(Same(MathX.Pow(-MathX.Inf, 3), -MathX.Inf), 'pow -inf odd');
  Check(Same(MathX.Pow(0.5, -MathX.Inf), MathX.Inf), 'pow to -inf');
  Check(MathX.Copysign(1, MathX.Pow(-MathX.Inf, -3)) < 0,
    'pow -inf gives -0');
end;

var
  F, I: Double;
  Ex: Integer;
  M: Double;

begin
  PassCount := 0;
  FailCount := 0;

  // Constants (bit-identical to CPython's doubles)
  CheckNear(3.141592653589793, Pi, 'pi constant');
  CheckNear(2.718281828459045, E, 'e constant');
  CheckNear(6.283185307179586, Tau, 'tau constant');
  Check(IsInf(Inf()), 'inf is infinite');
  Check(IsNaN(NaN()), 'nan is nan');
  Check(IsFinite(1.5) and not IsFinite(Inf()) and not IsFinite(NaN()),
    'isfinite basics');

  // Trigonometric / hyperbolic goldens
  CheckNear(0.8414709848078965, Sin(1), 'sin golden');
  CheckNear(0.5403023058681398, Cos(1), 'cos golden');
  CheckNear(1.557407724654902, Tan(1), 'tan golden');
  CheckNear(0.30469265401539747, Asin(0.3), 'asin golden');
  CheckNear(1.266103672779499, Acos(0.3), 'acos golden');
  CheckNear(1.1071487177940906, Atan(2), 'atan golden');
  CheckNear(0.4636476090008061, Atan2(1, 2), 'atan2 golden');
  CheckNear(1.1752011936438014, Sinh(1), 'sinh golden');
  CheckNear(1.5430806348152437, Cosh(1), 'cosh golden');
  CheckNear(0.46211715726000974, Tanh(0.5), 'tanh golden');
  CheckNear(1.4436354751788103, Asinh(2), 'asinh golden');
  CheckNear(0.9624236501192069, Acosh(1.5), 'acosh golden');
  CheckNear(0.30951960420311175, Atanh(0.3), 'atanh golden');

  // Exponential / logarithmic goldens
  CheckNear(2.718281828459045, Exp(1), 'exp golden');
  CheckNear(1024.0, Exp2(10), 'exp2 golden');
  CheckNear(1.4142135623730951, Exp2(0.5), 'exp2 half golden');
  CheckNear(1.00000000005e-10, Expm1(1e-10), 'expm1 tiny golden');
  CheckNear(6.38905609893065, Expm1(2), 'expm1 golden');
  CheckNear(1.0, Log(E), 'log golden');
  CheckNear(3.0, Log2(8), 'log2 golden');
  CheckNear(2.0, Log10(100), 'log10 golden');
  CheckNear(9.999999999500001e-11, Log1p(1e-10), 'log1p tiny golden');
  CheckNear(0.4054651081081644, Log1p(0.5), 'log1p golden');

  // Power / hypot / remainder goldens
  CheckNear(1024.0, Pow(2, 10), 'pow golden');
  CheckNear(3.0, Pow(9, 0.5), 'pow sqrt golden');
  CheckNear(1.0, Pow(0, 0), 'pow(0,0) golden');
  CheckNear(5.0, Hypot(3, 4), 'hypot golden');
  CheckNear(1.4142135623730951e308, Hypot(1e308, 1e308), 'hypot big golden');
  Check(IsInf(Hypot(Inf(), NaN())), 'hypot inf/nan = inf golden');
  CheckNear(2.5, Fabs(-2.5), 'fabs golden');
  Check(Copysign(3, -1) = -3, 'copysign negative golden');
  Check(Copysign(-3, 1) = 3, 'copysign positive golden');
  CheckNear(-1.0, Fmod(-5, 2), 'fmod golden');
  CheckNear(1.0, Remainder(5, 2), 'remainder ties-to-even golden');
  CheckNear(-0.5, Remainder(7.5, 2), 'remainder golden');
  CheckNear(-1.0, Remainder(-5, 2), 'remainder negative golden');
  CheckNear(0.5, Remainder(6.5, 2), 'remainder 6.5/2 golden');
  CheckNear(180.0, Degrees(Pi), 'degrees golden');
  CheckNear(3.141592653589793, Radians(180), 'radians golden');

  // Special functions goldens
  CheckNear(0.5204998778130465, Erf(0.5), 'erf golden');
  CheckNear(0.8427007929497148, Erf(1), 'erf(1) golden');
  CheckNear(-0.9953222650189527, Erf(-2), 'erf(-2) golden');
  CheckNear(0.4795001221869535, Erfc(0.5), 'erfc golden');
  CheckNear(0.0046777349810472645, Erfc(2), 'erfc(2) golden');
  CheckNear(1.8427007929497148, Erfc(-1), 'erfc(-1) golden');
  CheckNear(24.0, Gamma(5), 'gamma(5) golden');
  CheckNear(1.7724538509055159, Gamma(0.5), 'gamma(0.5) golden');
  CheckNear(-3.544907701811032, Gamma(-0.5), 'gamma(-0.5) golden');
  CheckNear(0.886226925452758, Gamma(1.5), 'gamma(1.5) golden');
  CheckNear(2.3632718012073544, Gamma(-1.5), 'gamma(-1.5) golden');
  CheckNear(3.178053830347945, Lgamma(5), 'lgamma(5) golden');
  CheckNear(0.5723649429247004, Lgamma(0.5), 'lgamma(0.5) golden');
  CheckNear(1.265512123484645, Lgamma(-0.5), 'lgamma(-0.5) golden');
  CheckNear(-0.12078223763524543, Lgamma(1.5), 'lgamma(1.5) golden');
  CheckNear(3.0, Cbrt(27), 'cbrt golden');
  CheckNear(-2.0, Cbrt(-8), 'cbrt negative golden');
  CheckNear(1.2599210498948732, Cbrt(2), 'cbrt(2) golden');

  // Integer-valued goldens
  CheckInt64(2, Ceil(1.5), 'ceil golden');
  CheckInt64(-2, Floor(-1.5), 'floor golden');
  CheckInt64(-1, Trunc(-1.5), 'trunc golden');
  CheckInt64(-1, Ceil(-1.5), 'ceil negative golden');
  { beyond 32 bits (CPython 3.12.13, 2026-12-20) }
  CheckInt64(10000000000000000, Floor(1e16), 'floor(1e16) golden');
  CheckInt64(10000000000000000, Ceil(1e16), 'ceil(1e16) golden');
  CheckInt64(-3000000001, Floor(-3000000000.5), 'floor(-3e9-0.5) golden');
  CheckInt64(-3000000000, Ceil(-3000000000.5), 'ceil(-3e9-0.5) golden');
  CheckInt64(4294967296, Floor(4294967296.7), 'floor(2^32+0.7) golden');
  CheckInt64(2147483649, Ceil(2147483648.2), 'ceil(2^31+0.2) golden');
  CheckInt64(-9200000000000000000, Floor(-9.2e18), 'floor(-9.2e18) golden');
  CheckInt64(9200000000000000000, Ceil(9.2e18), 'ceil(9.2e18) golden');
  CheckInt64(1, Factorial(0), 'factorial(0) golden');
  CheckInt64(120, Factorial(5), 'factorial(5) golden');
  CheckInt64(2432902008176640000, Factorial(20), 'factorial(20) golden');
  CheckInt64(120, Comb(10, 3), 'comb golden');
  CheckInt64(0, Comb(5, 7), 'comb k>n golden');
  CheckInt64(155117520, Comb(30, 15), 'comb(30,15) golden');
  CheckInt64(720, Perm(10, 3), 'perm golden');
  CheckInt64(0, Perm(5, 7), 'perm k>n golden');
  CheckInt64(6, Gcd(12, 18), 'gcd golden');
  CheckInt64(6, Gcd(-12, 18), 'gcd negative golden');
  CheckInt64(0, Gcd(0, 0), 'gcd(0,0) golden');
  CheckInt64(6, GcdAll([12, 18, 30]), 'gcdall golden');
  CheckInt64(0, GcdAll([]), 'gcdall empty golden');
  CheckInt64(12, Lcm(4, 6), 'lcm golden');
  CheckInt64(0, Lcm(0, 5), 'lcm zero golden');
  CheckInt64(12, LcmAll([2, 3, 4]), 'lcmall golden');
  CheckInt64(1, LcmAll([]), 'lcmall empty golden');
  CheckInt64(4, Isqrt(17), 'isqrt golden');
  CheckInt64(0, Isqrt(0), 'isqrt(0) golden');
  CheckInt64(1000000000, Isqrt(1000000000000000000), 'isqrt(1e18) golden');
  CheckInt64(999999999, Isqrt(999999999999999999), 'isqrt big golden');

  // frexp / ldexp / modf / nextafter / ulp goldens
  Frexp(12.0, M, Ex);
  Check((M = 0.75) and (Ex = 4), 'frexp(12) golden');
  Frexp(0.125, M, Ex);
  Check((M = 0.5) and (Ex = -2), 'frexp(0.125) golden');
  Frexp(-3.0, M, Ex);
  Check((M = -0.75) and (Ex = 2), 'frexp(-3) golden');
  CheckNear(12.0, Ldexp(0.75, 4), 'ldexp golden');
  CheckNear(5e-324, Ldexp(1.0, -1074), 'ldexp min subnormal golden');
  Modf(-1.5, F, I);
  Check((F = -0.5) and (I = -1.0), 'modf golden');
  Modf(1.5, F, I);
  Check((F = 0.5) and (I = 1.0), 'modf positive golden');
  CheckNear(1.0000000000000002, Nextafter(1.0, 2.0), 'nextafter up golden');
  CheckNear(0.9999999999999999, Nextafter(1.0, 0.0), 'nextafter down golden');
  CheckNear(-5e-324, Nextafter(0.0, -1.0), 'nextafter from zero golden');
  Check(Nextafter(Ulp(0.0), 0.0) = 0.0, 'nextafter min subnormal to zero');
  CheckNear(5e-324, Ulp(0.0), 'ulp(0) golden');
  CheckNear(2.220446049250313e-16, Ulp(1.0), 'ulp(1) golden');
  CheckNear(8.881784197001252e-16, Ulp(4.0), 'ulp(4) golden');
  CheckNear(1.3877787807814457e-17, Ulp(0.1), 'ulp(0.1) golden');

  // isclose goldens
  Check(IsClose(1.0, 1.0), 'isclose equal');
  Check(IsClose(1.0, 1.0 + 1e-10), 'isclose default tol');
  Check(not IsClose(1.0, 1.01), 'isclose far');
  Check(IsClose(Inf(), Inf()), 'isclose inf equal');
  Check(not IsClose(Inf(), 1.0), 'isclose inf vs finite');
  Check(not IsClose(NaN(), NaN()), 'isclose nan');
  Check(IsClose(0.0, 1e-15, 0.0, 1e-12), 'isclose abs_tol');

  // fsum / sumprod / prod / dist goldens
  CheckNear(1.0, Fsum([0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1]),
    'fsum tenths golden');
  CheckNear(1.0, Fsum([1e16, 1.0, -1e16]), 'fsum cancellation golden');
  CheckNear(0.0, Fsum([]), 'fsum empty golden');
  Check(IsInf(Fsum([Inf(), 1.0])), 'fsum inf golden');
  Check(IsNaN(Fsum([NaN(), 1.0])), 'fsum nan golden');
  CheckNear(32.0, SumProd([1, 2, 3], [4, 5, 6]), 'sumprod golden');
  CheckNear(1.0, SumProd([1e8, 1.0, 1e8], [1e8, 1.0, -1e8]),
    'sumprod cancellation golden');
  CheckNear(0.11000000000000001, SumProd([0.1, 0.2], [0.3, 0.4]),
    'sumprod decimals golden');
  CheckNear(24.0, Prod([2, 3, 4]), 'prod golden');
  CheckNear(1.0, Prod([]), 'prod empty golden');
  CheckNear(5.0, Dist([0, 0], [3, 4]), 'dist golden');
  CheckNear(3.0, Dist([1.0], [4.0]), 'dist 1d golden');
  CheckNear(0.0, Dist([], []), 'dist empty golden');
  Check(IsNaN(Log(NaN())), 'log(nan) propagates');
  Check(IsNaN(Sqrt(NaN())), 'sqrt(nan) propagates');
  CheckNear(1.0, Pow(NaN(), 0), 'pow(nan,0)=1 golden');
  Check(IsNaN(Fmod(NaN(), 1)), 'fmod(nan,1) propagates');

  // === Domain / range errors ===

  try
    Sqrt(-1);
    Check(False, 'sqrt(-1) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'sqrt(-1) raises');
  end;
  try
    Log(0);
    Check(False, 'log(0) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'log(0) raises');
  end;
  try
    Log1p(-1);
    Check(False, 'log1p(-1) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'log1p(-1) raises');
  end;
  try
    Asin(2);
    Check(False, 'asin(2) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'asin(2) raises');
  end;
  try
    Acosh(0.5);
    Check(False, 'acosh(0.5) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'acosh(0.5) raises');
  end;
  try
    Atanh(1);
    Check(False, 'atanh(1) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'atanh(1) raises');
  end;
  try
    Gamma(0);
    Check(False, 'gamma(0) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'gamma(0) raises');
  end;
  try
    Gamma(-2);
    Check(False, 'gamma(-2) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'gamma(-2) raises');
  end;
  { negative integers beyond 32 bits are poles too (CPython 3.12.13:
    gamma/lgamma(-3e9) and (-2^32) raise ValueError: math domain error) }
  try
    Gamma(-3e9);
    Check(False, 'gamma(-3e9) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'math domain error', 'gamma(-3e9) raises');
  end;
  try
    LGamma(-4294967296.0);
    Check(False, 'lgamma(-2^32) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'math domain error', 'lgamma(-2^32) raises');
  end;
  CheckNear(-62465634398.439644, LGamma(-3000000000.5),
    'lgamma(-3e9-0.5) golden');
  try
    Lgamma(0);
    Check(False, 'lgamma(0) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'lgamma(0) raises');
  end;
  try
    Gamma(172);
    Check(False, 'gamma(172) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'math range error', 'gamma(172) range raises');
  end;
  try
    Exp(1000);
    Check(False, 'exp overflow raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'math range error', 'exp overflow raises');
  end;
  try
    Sinh(1000);
    Check(False, 'sinh overflow raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'math range error', 'sinh overflow raises');
  end;
  try
    Pow(0, -1);
    Check(False, 'pow(0,-1) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'pow(0,-1) raises');
  end;
  try
    Pow(-1, 0.5);
    Check(False, 'pow(-1,0.5) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'pow(-1,0.5) raises');
  end;
  try
    Fmod(1, 0);
    Check(False, 'fmod y=0 raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'fmod y=0 raises');
  end;
  try
    Remainder(1, 0);
    Check(False, 'remainder y=0 raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'remainder y=0 raises');
  end;
  try
    Ceil(Inf());
    Check(False, 'ceil(inf) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'cannot convert float infinity to integer',
        'ceil(inf) raises');
  end;
  try
    Ceil(NaN());
    Check(False, 'ceil(nan) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'cannot convert float NaN to integer',
        'ceil(nan) raises');
  end;
  try
    Ldexp(1.0, 10000);
    Check(False, 'ldexp overflow raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'ldexp overflow raises');
  end;

  try
    Sin(Inf());
    Check(False, 'sin(inf) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'sin(inf) raises');
  end;
  try
    Cos(Inf());
    Check(False, 'cos(inf) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'cos(inf) raises');
  end;
  try
    Tan(Inf());
    Check(False, 'tan(inf) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'tan(inf) raises');
  end;
  Check(IsInf(Log1p(Inf())), 'log1p(inf) golden');
  CheckNear(1.0, Erf(1.0e200), 'erf huge golden');
  CheckNear(0.0, Erfc(1.0e200), 'erfc huge golden');

  // === Integer-function errors (CPython 3.12 messages) ===

  try
    Factorial(-1);
    Check(False, 'factorial(-1) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message =
        'factorial() not defined for negative values',
        'factorial(-1) raises');
  end;
  try
    Factorial(21);
    Check(False, 'factorial(21) overflow raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'math range error', 'factorial(21) overflow raises');
  end;
  try
    Comb(-1, 2);
    Check(False, 'comb n<0 raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'n must be a non-negative integer',
        'comb n<0 raises');
  end;
  try
    Comb(5, -1);
    Check(False, 'comb k<0 raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'k must be a non-negative integer',
        'comb k<0 raises');
  end;
  try
    Perm(-1, 0);
    Check(False, 'perm n<0 raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'n must be a non-negative integer',
        'perm n<0 raises');
  end;
  try
    Isqrt(-1);
    Check(False, 'isqrt(-1) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'isqrt() argument must be nonnegative',
        'isqrt(-1) raises');
  end;
  try
    IsClose(1, 1, -1.0);
    Check(False, 'isclose negative tol raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'tolerances must be non-negative',
        'isclose negative tol raises');
  end;
  try
    Dist([1, 2], [1]);
    Check(False, 'dist mismatch raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message =
        'both points must have the same number of dimensions',
        'dist mismatch raises');
  end;
  try
    SumProd([1, 2], [1]);
    Check(False, 'sumprod mismatch raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'Inputs are not the same length',
        'sumprod mismatch raises');
  end;
  try
    Fsum([Inf(), -Inf()]);
    Check(False, 'fsum inf + -inf raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = '-inf + inf in fsum', 'fsum inf mix raises');
  end;
  try
    Fsum([1e308, 1e308]);
    Check(False, 'fsum intermediate overflow raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'intermediate overflow in fsum',
        'fsum intermediate overflow raises');
  end;

  TestLaterFixes;
  TestGoldens;

  { hypot and dist to the last digit, on every platform }
  Check(MathX.Hypot(0.5, 3.409135037380275) = Double(3.4456061445112685),
    'hypot last digit golden');
  Check(MathX.Hypot(1.0, 7.389975281125157) = Double(7.457327581355189),
    'hypot last digit golden 2');
  Check(MathX.Dist([0.5, 0.0], [0.0, 8.316662355154357]) =
    Double(8.331678866209476), 'dist last digit golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
