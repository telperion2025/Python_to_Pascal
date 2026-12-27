program test_Fractions;

{ Console test runner for the Fractions unit.
  Golden values were generated from real CPython 3.12 (Lib/fractions.py)
  on 2026-12-06. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MathX, BigNum, Json, Fractions;

{$I fractions_goldens.inc}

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

procedure CheckFrac(const ExpectedNum, ExpectedDen: string;
  const F: TFraction; const What: string);
begin
  Check((BigToString(F.Num) = ExpectedNum) and
    (BigToString(F.Den) = ExpectedDen), What +
    Format(' (expected %s/%s, got %s/%s)', [ExpectedNum, ExpectedDen,
    BigToString(F.Num), BigToString(F.Den)]));
end;

{ values from Python 3.12 for faults that were found while commenting }
procedure TestLaterFixes;

  { a constant has more digits than a Double until it is passed on }
  function Same(A, B: Double): Boolean;
  begin
    Result := A = B;
  end;

begin
  Check(Same(Fractions.FractionToDouble(Fractions.FractionBig(
    BigNum.BigFromString('9007199254740993'), BigNum.BigFromInt64(1))),
    9007199254740992.0), 'to double rounds once');
  Check(Same(Fractions.FractionToDouble(Fractions.FractionBig(
    BigNum.BigFromString('-100000000000000000000000000000000000001'),
    BigNum.BigFromString('300000000000000000000000000000000000007'))),
    -0.3333333333333333), 'to double long parts');
  Check(Same(Fractions.FractionToDouble(Fractions.FractionBig(
    BigNum.BigFromInt64(1), BigNum.BigPow(BigNum.BigFromInt64(10), 320))),
    1e-320), 'to double tiny');
end;

function ParseFloat(const S: string): Double;
begin
  if S = 'nan' then
    Result := MathX.NaN
  else if S = 'inf' then
    Result := MathX.Inf
  else if S = '-inf' then
    Result := -MathX.Inf
  else
    Result := Json.PythonFloatParse(S);
end;

function Bits(V: Boolean): string;
begin
  Result := IntToStr(Ord(V));
end;

{ the six comparisons, in the order of TFractionOp }
function Comparisons(const A, B: TFraction): string; overload;
var
  Op: TFractionOp;
begin
  Result := '';
  for Op in TFractionOp do
    Result := Result + ' ' + Bits(Fractions.FractionRichCmp(A, B, Op));
  Delete(Result, 1, 1);
  { the operators must agree }
  if Result <> Bits(A < B) + ' ' + Bits(A <= B) + ' ' + Bits(A = B) + ' ' +
      Bits(not (A = B)) + ' ' + Bits(A > B) + ' ' + Bits(A >= B) then
    Result := 'operators differ';
end;

function Comparisons(const A: TFraction; B: Double): string; overload;
var
  Op: TFractionOp;
begin
  Result := '';
  for Op in TFractionOp do
    Result := Result + ' ' + Bits(Fractions.FractionRichCmp(A, B, Op));
  Delete(Result, 1, 1);
end;

function RunBinary(const Kind: string; const A, B: TFraction): string;
var
  Q: TBigNum;
  R: TFraction;
begin
  case Kind of
    '+': Result := Fractions.FractionToString(A + B);
    '-': Result := Fractions.FractionToString(A - B);
    '*': Result := Fractions.FractionToString(A * B);
    '/': Result := Fractions.FractionToString(A / B);
    '%': Result := Fractions.FractionToString(A mod B);
    '//': Result := BigNum.BigToString(Fractions.FractionFloorDiv(A, B));
    'divmod':
      begin
        Fractions.FractionDivMod(A, B, Q, R);
        Result := BigNum.BigToString(Q) + ' ' +
          Fractions.FractionToString(R);
      end;
    'ratio':
      Result := Fractions.FractionToString(Fractions.FractionRatio(A, B));
    'pwr': Result := Json.PythonFloatRepr(Fractions.FractionPowFloat(A, B));
  else
    Result := Comparisons(A, B);
  end;
end;

function RunCase(const G: TGolden): string;
var
  A: TFraction;
begin
  if G.Kind = 'from' then
    Exit(Fractions.FractionToString(Fractions.FractionFromDouble(
      ParseFloat(G.A))));
  A := Fractions.FractionFromString(G.A);
  case G.Kind of
    'str', 'abs', 'neg':
      begin
        if G.Kind = 'abs' then
          A := Fractions.FractionAbs(A)
        else if G.Kind = 'neg' then
          A := -A;
        Result := Fractions.FractionToString(A);
      end;
    'fmt': Result := Fractions.FractionFormat(A, G.B);
    'repr': Result := Fractions.FractionRepr(A);
    'hash': Result := IntToStr(Fractions.FractionHash(A));
    'bool': Result := Bits(Fractions.FractionIsTrue(A));
    'trunc': Result := BigNum.BigToString(Fractions.FractionTrunc(A));
    'floor': Result := BigNum.BigToString(Fractions.FractionFloor(A));
    'ceil': Result := BigNum.BigToString(Fractions.FractionCeil(A));
    'round': Result := BigNum.BigToString(Fractions.FractionRound(A));
    'float': Result := Json.PythonFloatRepr(Fractions.FractionToDouble(A));
    'isint': Result := Bits(Fractions.FractionIsInteger(A));
    'rnd': Result := Fractions.FractionToString(
      Fractions.FractionRoundDigits(A, StrToInt(G.B)));
    'pow': Result := Fractions.FractionToString(A ** StrToInt(G.B));
    'pwf': Result := Json.PythonFloatRepr(
      Fractions.FractionPowFloat(A, ParseFloat(G.B)));
    'flt': Result := Comparisons(A, ParseFloat(G.B));
    'lim': Result := Fractions.FractionToString(
      Fractions.FractionLimitDenominator(A, BigNum.BigFromString(G.B)));
  else
    Result := RunBinary(G.Kind, A, Fractions.FractionFromString(G.B));
  end;
end;

{ the classes that stand for Python's }
function ErrorText(E: Exception; const Expected: string): string;
begin
  if E is EFractionZeroDivision then
    Result := 'ZeroDivisionError: ' + E.Message
  else if (E is EFractionError) and
      (Pos('OverflowError: ', Expected) = 1) then
    Result := 'OverflowError: ' + E.Message
  else if E is EFractionError then
    Result := 'ValueError: ' + E.Message
  else
    Result := E.ClassName + ': ' + E.Message;
end;

{ the last digits of a power depend on the platform: on Windows, Free Pascal
  computes them with Double and not with Extended }
function SamePower(const G: TGolden; const Got: string): Boolean;
begin
  Result := ((G.Kind = 'pwf') or (G.Kind = 'pwr')) and
    (Pos('Error', G.R + Got) = 0) and (Pos('n', G.R + Got) = 0) and
    (Abs(ParseFloat(Got) / ParseFloat(G.R) - 1) < 1e-14);
end;

procedure TestGoldens;
var
  I: Integer;
  Got: string;
begin
  for I := 0 to High(Goldens) do
  begin
    try
      Got := RunCase(Goldens[I]);
    except
      on E: Exception do
        Got := ErrorText(E, Goldens[I].R);
    end;
    Check((Got = Goldens[I].R) or SamePower(Goldens[I], Got),
      Goldens[I].Kind + ' ' + Goldens[I].A + ' ' +
      Goldens[I].B + ': expected ' + Goldens[I].R + ', got ' + Got);
  end;
end;

{ things that have no string form }
procedure TestTyped;
var
  A: TFraction;
begin
  A := 3;
  Check(Fractions.FractionRepr(A) = 'Fraction(3, 1)', 'from an integer');
  Check(Fractions.FractionRepr(A / 2 + 1) = 'Fraction(5, 2)',
    'integers in an expression');
  Check(Fractions.FractionRepr(Fractions.FractionLimitDenominator(
    Fractions.FractionFromDouble(3.14159265358979))) =
    'Fraction(3126535, 995207)', 'limit_denominator default');
end;

var
  F: TFraction;

begin
  PassCount := 0;
  FailCount := 0;

  // Construction / normalisation goldens
  CheckFrac('3', '4', FractionInt(6, 8), 'reduce 6/8 golden');
  CheckFrac('-1', '2', FractionInt(1, -2), 'sign moves to numerator golden');
  CheckFrac('2', '1', FractionInt(4, 2), 'integer golden');
  CheckFrac('-1', '2', FractionInt(-2, 4), 'negative reduce golden');
  CheckFrac('0', '1', FractionInt(0, 7), 'zero normalises golden');
  Check(FractionToString(FractionInt(3, 4)) = '3/4',
    'fraction tostring golden');
  Check(FractionToString(FractionInt(4, 2)) = '2',
    'integer tostring golden');
  Check(FractionIsInteger(FractionInt(4, 2)), 'is_integer true golden');
  Check(not FractionIsInteger(FractionInt(1, 2)), 'is_integer false golden');

  // From float (exact ratio) goldens
  F := FractionFromDouble(0.1);
  CheckFrac('3602879701896397', '36028797018963968', F,
    'from_float 0.1 exact golden');
  CheckFrac('3', '2', FractionFromDouble(1.5), 'from_float 1.5 golden');
  CheckFrac('-1', '4', FractionFromDouble(-0.25), 'from_float -0.25 golden');

  // From decimal string goldens
  CheckFrac('5', '4', FractionFromDecimalString('1.25'),
    'string decimal golden');
  CheckFrac('125', '1', FractionFromDecimalString('1.25e2'),
    'string scientific golden');
  CheckFrac('3', '4', FractionFromDecimalString('3/4'),
    'string ratio golden');
  CheckFrac('-1', '2', FractionFromDecimalString('-.5'),
    'string leading dot golden');
  CheckFrac('1000', '1', FractionFromDecimalString('  +1_000  '),
    'string whitespace/underscore golden');
  CheckFrac('1', '1000', FractionFromDecimalString('1e-3'),
    'string negative exponent golden');

  // Arithmetic goldens
  CheckFrac('5', '6', FractionAdd(FractionInt(1, 2), FractionInt(1, 3)),
    'add golden');
  CheckFrac('1', '6', FractionSub(FractionInt(1, 2), FractionInt(1, 3)),
    'sub golden');
  CheckFrac('1', '2', FractionMul(FractionInt(2, 3), FractionInt(3, 4)),
    'mul golden');
  CheckFrac('2', '3', FractionDiv(FractionInt(1, 2), FractionInt(3, 4)),
    'div golden');
  CheckFrac('-1', '2', FractionNeg(FractionInt(1, 2)), 'neg golden');
  CheckFrac('1', '2', FractionAbs(FractionInt(-1, 2)), 'abs golden');
  Check(FractionCompare(FractionInt(1, 3), FractionInt(1, 2)) = -1,
    'compare less golden');
  Check(FractionCompare(FractionInt(2, 4), FractionInt(1, 2)) = 0,
    'compare equal golden');
  Check(FractionEqual(FractionInt(2, 4), FractionInt(1, 2)),
    'equal golden');
  CheckNear(0.3333333333333333,
    FractionToDouble(FractionInt(1, 3)), 'to_double 1/3 golden');
  CheckNear(1.5, FractionToDouble(FractionInt(3, 2)),
    'to_double 3/2 golden');

  // limit_denominator goldens (docstring examples)
  CheckFrac('22', '7',
    FractionLimitDenominator(
      FractionFromDecimalString('3.141592653589793'), 10),
    'limit_denominator(10) golden');
  CheckFrac('311', '99',
    FractionLimitDenominator(
      FractionFromDecimalString('3.141592653589793'), 100),
    'limit_denominator(100) golden');
  CheckFrac('355', '113',
    FractionLimitDenominator(
      FractionFromDecimalString('3.141592653589793'), 1000),
    'limit_denominator(1000) golden');
  CheckFrac('4321', '8765',
    FractionLimitDenominator(FractionInt(4321, 8765), 10000),
    'limit_denominator unchanged golden');
  CheckFrac('-22', '7',
    FractionLimitDenominator(FractionInt(-355, 113), 10),
    'limit_denominator negative golden');

  // === Errors ===

  try
    FractionInt(1, 0);
    Check(False, 'zero denominator raises (no exception)');
  except
    on E: EFractionError do
      Check(E.Message = 'Fraction(1, 0)', 'zero denominator raises');
  end;
  try
    FractionDiv(FractionInt(1, 2), FractionInt(0));
    Check(False, 'divide by zero fraction raises (no exception)');
  except
    on E: EFractionError do
      Check(E.Message = 'Fraction(1, 0)',
        'divide by zero fraction raises');
  end;
  try
    FractionFromDecimalString('abc');
    Check(False, 'bad literal raises (no exception)');
  except
    on E: EFractionError do
      Check(E.Message = 'Invalid literal for Fraction: ''abc''',
        'bad literal raises');
  end;
  try
    FractionFromDecimalString('1.5/2');
    Check(False, 'decimal in ratio raises (no exception)');
  except
    on E: EFractionError do
      Check(True, 'decimal in ratio raises');
  end;
  try
    FractionFromDouble(MathX.Inf());
    Check(False, 'from_float inf raises (no exception)');
  except
    on E: EFractionError do
      Check(E.Message = 'cannot convert Infinity to integer ratio',
        'from_float inf raises');
  end;
  try
    FractionFromDouble(MathX.NaN());
    Check(False, 'from_float nan raises (no exception)');
  except
    on E: EFractionError do
      Check(E.Message = 'cannot convert NaN to integer ratio',
        'from_float nan raises');
  end;
  try
    FractionLimitDenominator(FractionInt(1, 2), 0);
    Check(False, 'limit_denominator(0) raises (no exception)');
  except
    on E: EFractionError do
      Check(E.Message = 'max_denominator should be at least 1',
        'limit_denominator(0) raises');
  end;

  TestLaterFixes;
  TestGoldens;
  TestTyped;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
