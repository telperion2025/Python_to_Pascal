unit StatisticsExact;

{ StatisticsExact - Python's statistics module for whole numbers of any size,
  floats, Fractions, Decimals and mixtures of them.

  Translated from CPython 3.12 Lib/statistics.py (see NOTICE.md; PSF-2.0,
  full license text in LICENSE-PSF.txt). The unit Statistics has the same
  functions for plain arrays of Double, which is faster.

  - A value is a TStatNumber: an int, a float, a Fraction or a Decimal. A
    whole number, a Double, a TFraction and a TDecimal turn into one by
    themselves (operator :=). Integers, Floats, FractionList and DecimalList
    make arrays; an array may also be filled with values of several kinds.
  - The results have the type that Python gives: the mean of ints is an int
    when it is whole and a float otherwise, the mean of Fractions is a
    Fraction, the mean of Decimals a Decimal, and so on. ReprOf shows a value
    as Python's repr.
  - Decimals follow the current context of the unit DecimalX.

  Errors:
  - StatisticsError is Statistics.EStatisticsError. TypeError (Decimals mixed
    with floats or Fractions) is PyErrors.EPyTypeError. Operations with
    Decimals can raise the errors of DecimalX. OverflowError is
    PyErrors.EPyOverflowError or Fractions.EFractionError.
  - stdev of data with an infinity or NaN is an AttributeError in Python and
    an EStatisticsError here, with the same message.

  Adaptations:
  - Optional arguments are separate routines, as in the unit Statistics:
    FMeanWeighted, HarmonicMeanWeighted, VarianceWithXbar, PvarianceWithMu,
    StdevWithXbar, PstdevWithMu.
  - A list with a float NaN is sorted by another method than Python's, so
    the order can differ; Python calls such results undefined.
  - mode and multimode take each NaN for a value of its own. For other data
    than numbers, Collections counters do the same work.
  - exp and log come from MathX; the last digit of the geometric mean can
    differ from that of the C library. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, BigNum, Fractions, DecimalX, Statistics;

type
  TStatKind = (skInt, skFloat, skFraction, skDecimal);

  TStatNumber = record
    Kind: TStatKind;
    { skInt (with the bottom 1) and skFraction }
    Ratio: TFraction;
    Float: Double;
    Dec: TDecimal;
  end;

  TStatNumbers = array of TStatNumber;

{ the conversions }
operator := (V: Int64): TStatNumber;
operator := (V: Double): TStatNumber;
operator := (const V: TFraction): TStatNumber;
operator := (const V: TDecimal): TStatNumber;
function FromBig(const V: TBigNum): TStatNumber;
function Integers(const Values: array of Int64): TStatNumbers;
function Floats(const Values: array of Double): TStatNumbers;
{ from strings such as '1/3' }
function FractionList(const Values: array of string): TStatNumbers;
{ from strings such as '0.1' }
function DecimalList(const Values: array of string): TStatNumbers;
{ float(v) }
function ToFloat(const V: TStatNumber): Double;
{ repr(v): 3, 0.5, Fraction(1, 2), Decimal('0.1') }
function ReprOf(const V: TStatNumber): string;

// === Measures of central tendency (averages) ===

function Mean(const Data: array of TStatNumber): TStatNumber;
function FMean(const Data: array of TStatNumber): Double;
function FMeanWeighted(const Data, Weights: array of TStatNumber): Double;
function GeometricMean(const Data: array of TStatNumber): Double;
function HarmonicMean(const Data: array of TStatNumber): TStatNumber;
function HarmonicMeanWeighted(const Data,
  Weights: array of TStatNumber): TStatNumber;
function Median(const Data: array of TStatNumber): TStatNumber;
function MedianLow(const Data: array of TStatNumber): TStatNumber;
function MedianHigh(const Data: array of TStatNumber): TStatNumber;
function MedianGrouped(const Data: array of TStatNumber;
  Interval: Double = 1.0): Double;
function Mode(const Data: array of TStatNumber): TStatNumber;
function Multimode(const Data: array of TStatNumber): TStatNumbers;
function Quantiles(const Data: array of TStatNumber; N: Integer = 4;
  Method: TQuantileMethod = qmExclusive): TStatNumbers;

// === Measures of spread ===

function Variance(const Data: array of TStatNumber): TStatNumber;
function VarianceWithXbar(const Data: array of TStatNumber;
  const Xbar: TStatNumber): TStatNumber;
function Pvariance(const Data: array of TStatNumber): TStatNumber;
function PvarianceWithMu(const Data: array of TStatNumber;
  const Mu: TStatNumber): TStatNumber;
{ the roots are Decimals for Decimals and floats for all other data }
function Stdev(const Data: array of TStatNumber): TStatNumber;
function StdevWithXbar(const Data: array of TStatNumber;
  const Xbar: TStatNumber): TStatNumber;
function Pstdev(const Data: array of TStatNumber): TStatNumber;
function PstdevWithMu(const Data: array of TStatNumber;
  const Mu: TStatNumber): TStatNumber;

// === Statistics for relations between two inputs ===

function Covariance(const X, Y: array of TStatNumber): Double;
function Correlation(const X, Y: array of TStatNumber;
  Method: TCorrelationMethod = cmLinear): Double;
function LinearRegression(const X, Y: array of TStatNumber;
  Proportional: Boolean = False): TLinearRegression;

// === Normal distribution ===

function NormalDistFromSamples(
  const Data: array of TStatNumber): TNormalDist;

implementation

uses
  Math, MathX, Json, PyErrors;

// ---- Numbers ---------------------------------------------------------------

operator := (V: Int64): TStatNumber;
begin
  Result := FromBig(BigNum.BigFromInt64(V));
end;

operator := (V: Double): TStatNumber;
begin
  Result := Default(TStatNumber);
  Result.Kind := skFloat;
  Result.Float := V;
end;

operator := (const V: TFraction): TStatNumber;
begin
  Result := Default(TStatNumber);
  Result.Kind := skFraction;
  Result.Ratio := V;
end;

operator := (const V: TDecimal): TStatNumber;
begin
  Result := Default(TStatNumber);
  Result.Kind := skDecimal;
  Result.Dec := V;
end;

function FromBig(const V: TBigNum): TStatNumber;
begin
  Result := Default(TStatNumber);
  Result.Kind := skInt;
  Result.Ratio.Num := V;
  Result.Ratio.Den := BigNum.BigFromInt64(1);
end;

function Integers(const Values: array of Int64): TStatNumbers;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I];
end;

function Floats(const Values: array of Double): TStatNumbers;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I];
end;

function FractionList(const Values: array of string): TStatNumbers;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Fractions.FractionFromString(Values[I]);
end;

function DecimalList(const Values: array of string): TStatNumbers;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := DecimalX.Decimal(Values[I]);
end;

function TypeName(Kind: TStatKind): string;
const
  { as in Python's messages about operands }
  Names: array[TStatKind] of string = ('int', 'float', 'Fraction',
    'decimal.Decimal');
begin
  Result := Names[Kind];
end;

function ToFloat(const V: TStatNumber): Double;
begin
  case V.Kind of
    skFloat: Result := V.Float;
    skDecimal: Result := V.Dec.ToFloat;
    skInt:
      begin
        Result := BigNum.BigScaleToDouble(BigNum.BigAbs(V.Ratio.Num), 0);
        if MathX.IsInf(Result) then
          { DOWNPORT: raise -> error code }
          raise EPyOverflowError.Create(
            'int too large to convert to float');
        if BigNum.BigSign(V.Ratio.Num) < 0 then
          Result := -Result;
      end;
  else
    Result := Fractions.FractionToDouble(V.Ratio);
  end;
end;

function ReprOf(const V: TStatNumber): string;
begin
  case V.Kind of
    skInt: Result := BigNum.BigToString(V.Ratio.Num);
    skFloat: Result := Json.PythonFloatRepr(V.Float);
    skFraction: Result := Fractions.FractionRepr(V.Ratio);
  else
    Result := V.Dec.Repr;
  end;
end;

function ToFloats(const Data: array of TStatNumber): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Data));
  for I := 0 to High(Data) do
    Result[I] := ToFloat(Data[I]);
end;

procedure RaiseOperands(const Op: string; A, B: TStatKind);
begin
  { DOWNPORT: raise -> error code }
  raise EPyTypeError.Create('unsupported operand type(s) for ' + Op + ': ''' +
    TypeName(A) + ''' and ''' + TypeName(B) + '''');
end;

{ infinities and NaN go through the operations as in Python }
function MaskFloatErrors: TFPUExceptionMask;
begin
  Result := Math.GetExceptionMask;
  Math.SetExceptionMask(Result + [exInvalidOp, exZeroDivide, exOverflow]);
end;

procedure RestoreFloatErrors(const Mask: TFPUExceptionMask);
begin
  Math.ClearExceptions(False);
  Math.SetExceptionMask(Mask);
end;

function FloatOp(Op: Char; A, B: Double): Double;
var
  Mask: TFPUExceptionMask;
begin
  Mask := MaskFloatErrors;
  try
    case Op of
      '+': Result := A + B;
      '-': Result := A - B;
      '*': Result := A * B;
    else
      Result := A / B;
    end;
  finally
    RestoreFloatErrors(Mask);
  end;
end;

{ the value of an int or a Decimal as a Decimal }
function AsDecimal(const V: TStatNumber): TDecimal;
begin
  if V.Kind = skInt then
    Result := DecimalX.DecimalFromBig(V.Ratio.Num)
  else
    Result := V.Dec;
end;

{ A Op B with the rules of Python's own types; Op is one of + - * / }
function Apply(Op: Char; const A, B: TStatNumber): TStatNumber;
var
  R: TFraction;
  X, Y: Double;
begin
  if (A.Kind = skDecimal) or (B.Kind = skDecimal) then
  begin
    if (A.Kind in [skFloat, skFraction]) or
        (B.Kind in [skFloat, skFraction]) then
      RaiseOperands(Op, A.Kind, B.Kind);
    case Op of
      '+': Result := AsDecimal(A).Add(AsDecimal(B));
      '-': Result := AsDecimal(A).Sub(AsDecimal(B));
      '*': Result := AsDecimal(A).Mul(AsDecimal(B));
    else
      Result := AsDecimal(A).TrueDiv(AsDecimal(B));
    end;
    Exit;
  end;
  if (A.Kind = skFloat) or (B.Kind = skFloat) then
  begin
    X := ToFloat(A);
    Y := ToFloat(B);
    if (Op = '/') and not MathX.IsNaN(Y) and (Y = 0) then
      { DOWNPORT: raise -> error code }
      raise EFractionZeroDivision.Create('float division by zero');
    Result := FloatOp(Op, X, Y);
    Exit;
  end;
  case Op of
    '+': R := Fractions.FractionAdd(A.Ratio, B.Ratio);
    '-': R := Fractions.FractionSub(A.Ratio, B.Ratio);
    '*': R := Fractions.FractionMul(A.Ratio, B.Ratio);
  else
    R := Fractions.FractionDiv(A.Ratio, B.Ratio);
  end;
  if (A.Kind = skFraction) or (B.Kind = skFraction) then
    Result := R
  else if Op = '/' then
    { the quotient of two ints is a float }
    Result := Fractions.FractionToDouble(R)
  else
    Result := FromBig(R.Num);
end;

{ A < B }
function Less(const A, B: TStatNumber): Boolean;
begin
  if (A.Kind = skDecimal) or (B.Kind = skDecimal) then
  begin
    if A.Kind = skFloat then
      Result := B.Dec.GtFloat(A.Float)
    else if B.Kind = skFloat then
      Result := A.Dec.LtFloat(B.Float)
    else if A.Kind = skFraction then
      Result := B.Dec.GtFraction(A.Ratio)
    else if B.Kind = skFraction then
      Result := A.Dec.LtFraction(B.Ratio)
    else
      Result := AsDecimal(A).Lt(AsDecimal(B));
  end
  else if (A.Kind = skFloat) and (B.Kind = skFloat) then
    Result := not (MathX.IsNaN(A.Float) or MathX.IsNaN(B.Float)) and
      (A.Float < B.Float)
  else if B.Kind = skFloat then
    Result := Fractions.FractionRichCmp(A.Ratio, B.Float, foLt)
  else if A.Kind = skFloat then
    Result := Fractions.FractionRichCmp(B.Ratio, A.Float, foGt)
  else
    Result := Fractions.FractionCompare(A.Ratio, B.Ratio) < 0;
end;

{ A = B }
function Same(const A, B: TStatNumber): Boolean;
begin
  if (A.Kind = skDecimal) or (B.Kind = skDecimal) then
  begin
    if A.Kind = skFloat then
      Result := B.Dec.EqFloat(A.Float)
    else if B.Kind = skFloat then
      Result := A.Dec.EqFloat(B.Float)
    else if A.Kind = skFraction then
      Result := B.Dec.EqFraction(A.Ratio)
    else if B.Kind = skFraction then
      Result := A.Dec.EqFraction(B.Ratio)
    else
      Result := AsDecimal(A).Eq(AsDecimal(B));
  end
  else if (A.Kind = skFloat) and (B.Kind = skFloat) then
    Result := not (MathX.IsNaN(A.Float) or MathX.IsNaN(B.Float)) and
      (A.Float = B.Float)
  else if B.Kind = skFloat then
    Result := Fractions.FractionEqual(A.Ratio, B.Float)
  else if A.Kind = skFloat then
    Result := Fractions.FractionEqual(B.Ratio, A.Float)
  else
    Result := Fractions.FractionEqual(A.Ratio, B.Ratio);
end;

{ _isfinite }
function IsFinite(const V: TStatNumber): Boolean;
begin
  case V.Kind of
    skFloat: Result := not (MathX.IsNaN(V.Float) or MathX.IsInf(V.Float));
    skDecimal: Result := V.Dec.IsFinite;
  else
    Result := True;
  end;
end;

// ---- Private utilities -----------------------------------------------------

type
  { a partial sum: Top / Bottom }
  TPartial = record
    Bottom, Top: TBigNum;
  end;

  { the dictionary of _sum: the sums for each denominator, kept in order }
  TPartials = record
    Items: array of TPartial;
    { partials[None]: the sum of the infinities and NaNs }
    HasSpecial: Boolean;
    Special: TStatNumber;
  end;

  { (type, sum, count) of _sum, and the ssd and c of _ss }
  TSums = record
    Kind: TStatKind;
    IsSpecial: Boolean;
    Total, Centre: TStatNumber;
    Count: Integer;
  end;

{ partials[Bottom] += Top }
procedure AddPartial(var P: TPartials; const Top, Bottom: TBigNum);
var
  Lo, Hi, Mid, I, C: Integer;
begin
  Lo := 0;
  Hi := Length(P.Items);
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    C := BigNum.BigCompare(P.Items[Mid].Bottom, Bottom);
    if C = 0 then
    begin
      P.Items[Mid].Top := BigNum.BigAdd(P.Items[Mid].Top, Top);
      Exit;
    end;
    if C < 0 then
      Lo := Mid + 1
    else
      Hi := Mid;
  end;
  SetLength(P.Items, Length(P.Items) + 1);
  for I := High(P.Items) downto Lo + 1 do
    P.Items[I] := P.Items[I - 1];
  P.Items[Lo].Bottom := Bottom;
  P.Items[Lo].Top := Top;
end;

procedure AddSpecial(var P: TPartials; const V: TStatNumber);
begin
  if P.HasSpecial then
    P.Special := Apply('+', P.Special, V)
  else
    P.Special := Apply('+', 0, V);
  P.HasSpecial := True;
end;

{ sum(Fraction(n, d) for d, n in partials.items()), in halves, so that the
  long numbers are added last }
function TotalOf(const P: TPartials; First, Last: Integer): TFraction;
var
  Mid: Integer;
begin
  if First > Last then
    Result := Fractions.FractionInt(0)
  else if First = Last then
    Result := Fractions.FractionBig(P.Items[First].Top,
      P.Items[First].Bottom)
  else
  begin
    Mid := (First + Last) div 2;
    Result := Fractions.FractionAdd(TotalOf(P, First, Mid),
      TotalOf(P, Mid + 1, Last));
  end;
end;

{ _exact_ratio of a finite value }
function ExactRatio(const V: TStatNumber): TFraction;
begin
  case V.Kind of
    skFloat: Result := Fractions.FractionFromDouble(V.Float);
    skDecimal: V.Dec.AsIntegerRatio(Result.Num, Result.Den);
  else
    Result := V.Ratio;
  end;
end;

{ _coerce }
function Coerce(T, S: TStatKind): TStatKind;
begin
  { If the types are the same, or one is int, the other wins. }
  if (T = S) or (S = skInt) then
    Exit(T);
  if T = skInt then
    Exit(S);
  { Mixed fraction & float coerces to float. }
  if (T <> skDecimal) and (S <> skDecimal) then
    Exit(skFloat);
  { Any other combination is disallowed. }
  { DOWNPORT: raise -> error code }
  raise EPyTypeError.Create('don''t know how to coerce ' +
    StringReplace(TypeName(T), 'decimal.', '', []) + ' and ' +
    StringReplace(TypeName(S), 'decimal.', '', []));
end;

{ reduce(_coerce, types, int) }
function CommonKind(const Data: array of TStatNumber): TStatKind;
var
  I: Integer;
begin
  Result := skInt;
  for I := 0 to High(Data) do
    Result := Coerce(Result, Data[I].Kind);
end;

{ _sum }
function SumOf(const Data: array of TStatNumber): TSums;
var
  P: TPartials;
  I: Integer;
  R: TFraction;
begin
  P := Default(TPartials);
  for I := 0 to High(Data) do
    if IsFinite(Data[I]) then
    begin
      R := ExactRatio(Data[I]);
      AddPartial(P, R.Num, R.Den);
    end
    else
      AddSpecial(P, Data[I]);
  Result := Default(TSums);
  Result.Count := Length(Data);
  Result.IsSpecial := P.HasSpecial;
  { The sum will be a NAN or INF. We can ignore all the finite partials, and
    just look at this special one. }
  if P.HasSpecial then
    Result.Total := P.Special
  else
    Result.Total := TotalOf(P, 0, High(P.Items));
  Result.Kind := CommonKind(Data);
end;

{ _ss(data) }
function SquaresOf(const Data: array of TStatNumber): TSums;
var
  Sx, Sxx: TPartials;
  I: Integer;
  R, S, Count: TFraction;
begin
  Sx := Default(TPartials);
  Sxx := Default(TPartials);
  for I := 0 to High(Data) do
    if IsFinite(Data[I]) then
    begin
      R := ExactRatio(Data[I]);
      AddPartial(Sx, R.Num, R.Den);
      AddPartial(Sxx, BigNum.BigMul(R.Num, R.Num),
        BigNum.BigMul(R.Den, R.Den));
    end
    else
      AddSpecial(Sx, Data[I]);
  Result := Default(TSums);
  Result.Count := Length(Data);
  Result.IsSpecial := Sx.HasSpecial;
  if Sx.HasSpecial then
  begin
    Result.Total := Sx.Special;
    Result.Centre := Sx.Special;
  end
  else if Length(Data) = 0 then
  begin
    Result.Total := Fractions.FractionInt(0);
    Result.Centre := Result.Total;
  end
  else
  begin
    Count := Fractions.FractionInt(Length(Data));
    S := TotalOf(Sx, 0, High(Sx.Items));
    R := TotalOf(Sxx, 0, High(Sxx.Items));
    { This formula has poor numeric properties for floats, but with
      fractions it is exact. }
    Result.Total := Fractions.FractionDiv(Fractions.FractionSub(
      Fractions.FractionMul(Count, R), Fractions.FractionMul(S, S)), Count);
    Result.Centre := Fractions.FractionDiv(S, Count);
  end;
  Result.Kind := CommonKind(Data);
end;

{ _ss(data, c) }
function SquaresAround(const Data: array of TStatNumber;
  const C: TStatNumber): TSums;
var
  Squares: TStatNumbers = nil;
  I: Integer;
  D: TStatNumber;
begin
  SetLength(Squares, Length(Data));
  for I := 0 to High(Data) do
  begin
    D := Apply('-', Data[I], C);
    Squares[I] := Apply('*', D, D);
  end;
  Result := SumOf(Squares);
  Result.Centre := C;
end;

{ _convert }
function Convert(const Value: TStatNumber; Kind: TStatKind): TStatNumber;
var
  Top, Bottom: TDecimal;
begin
  { This covers the cases where T is Fraction, or where value is a NAN or INF
    (Decimal or float). }
  if (Value.Kind = Kind) or (Value.Kind = skFloat) or
      (Value.Kind = skDecimal) then
    Exit(Value);
  if (Kind = skInt) and not Fractions.FractionIsInteger(Value.Ratio) then
    Kind := skFloat;
  case Kind of
    skInt: Result := FromBig(Value.Ratio.Num);
    skFloat: Result := Fractions.FractionToDouble(Value.Ratio);
    skFraction: Result := Value.Ratio;
  else
    Top := DecimalX.DecimalFromBig(Value.Ratio.Num);
    Bottom := DecimalX.DecimalFromBig(Value.Ratio.Den);
    Result := Top.TrueDiv(Bottom);
  end;
end;

{ _decimal_sqrt_of_frac: the root as a Decimal, correctly rounded }
function DecimalSqrtOfFrac(N, M: TBigNum): TDecimal;
var
  Top, Bottom, Quotient, Root, Other: TDecimal;
  NR, DR: TBigNum;

  { 4 * n * (dr*dp)**2 compared with m * (dr*np + dp*nr)**2, which is n / m
    against the square of the middle between Root and Other }
  function CompareWithMiddle: Integer;
  var
    NP, DP, L, R: TBigNum;
  begin
    Other.AsIntegerRatio(NP, DP);
    L := BigNum.BigMul(DR, DP);
    L := BigNum.BigMul(BigNum.BigShl(N, 2), BigNum.BigMul(L, L));
    R := BigNum.BigAdd(BigNum.BigMul(DR, NP), BigNum.BigMul(DP, NR));
    R := BigNum.BigMul(M, BigNum.BigMul(R, R));
    Result := BigNum.BigCompare(L, R);
  end;

begin
  { Premise:  For decimal, computing (n/m).sqrt() can be off by 1 ulp from
              the correctly rounded result.
    Method:   Check the result, moving up or down a step if needed. }
  if BigNum.BigIsZero(N) then
    Exit(DecimalX.Decimal('0.0'));
  Top := DecimalX.DecimalFromBig(N);
  Bottom := DecimalX.DecimalFromBig(M);
  Quotient := Top.TrueDiv(Bottom);
  Root := Quotient.Sqrt;
  Root.AsIntegerRatio(NR, DR);
  Other := Root.NextPlus;
  if CompareWithMiddle > 0 then
    Exit(Other);
  Other := Root.NextMinus;
  if CompareWithMiddle < 0 then
    Exit(Other);
  Result := Root;
end;

{ the end of stdev and pstdev }
function RootOf(const S: TSums; Den: Integer): TStatNumber;
var
  Mss: TFraction;
begin
  if S.IsSpecial then
    { DOWNPORT: raise -> error code }
    raise EStatisticsError.Create('''' + TypeName(S.Total.Kind) +
      ''' object has no attribute ''numerator''');
  Mss := Fractions.FractionDiv(S.Total.Ratio, Fractions.FractionInt(Den));
  if S.Kind = skDecimal then
    Result := DecimalSqrtOfFrac(Mss.Num, Mss.Den)
  else
    Result := Statistics.FloatSqrtOfFrac(Mss.Num, Mss.Den);
end;

{ the places of the values in the order of sorted(); equal values keep their
  order }
function SortedPlaces(const Data: array of TStatNumber): TIntArray;
var
  Other: TIntArray = nil;
  Width, Left, Middle, Right, I, J, K, N: Integer;
begin
  Result := nil;
  N := Length(Data);
  SetLength(Result, N);
  SetLength(Other, N);
  for I := 0 to N - 1 do
    Result[I] := I;
  Width := 1;
  while Width < N do
  begin
    Left := 0;
    while Left < N do
    begin
      Middle := Min(Left + Width, N);
      Right := Min(Middle + Width, N);
      I := Left;
      J := Middle;
      for K := Left to Right - 1 do
        if (I < Middle) and ((J >= Right) or
            not Less(Data[Result[J]], Data[Result[I]])) then
        begin
          Other[K] := Result[I];
          Inc(I);
        end
        else
        begin
          Other[K] := Result[J];
          Inc(J);
        end;
      Left := Right;
    end;
    for K := 0 to N - 1 do
      Result[K] := Other[K];
    Width := Width * 2;
  end;
end;

{ sorted }
function Sorted(const Data: array of TStatNumber): TStatNumbers;
var
  Places: TIntArray;
  I: Integer;
begin
  Result := nil;
  Places := SortedPlaces(Data);
  SetLength(Result, Length(Data));
  for I := 0 to High(Places) do
    Result[I] := Data[Places[I]];
end;

{ the sorted data of the medians }
function SortedForMedian(const Data: array of TStatNumber): TStatNumbers;
begin
  Result := Sorted(Data);
  if Length(Result) = 0 then
    raise EStatisticsError.Create('no median for empty data');
end;

{ _rank(data, start=Start) }
function RankOf(const Data: array of TStatNumber;
  Start: Double): TDoubleArray;
var
  Places: TIntArray;
  I, First, Size: Integer;
begin
  Result := nil;
  Places := SortedPlaces(Data);
  SetLength(Result, Length(Data));
  First := 0;
  while First < Length(Data) do
  begin
    Size := 1;
    while (First + Size < Length(Data)) and
        Same(Data[Places[First]], Data[Places[First + Size]]) do
      Inc(Size);
    { equal values share the middle of their ranks }
    for I := First to First + Size - 1 do
      Result[Places[I]] := Start - 1 + First + (Size + 1) / 2;
    Inc(First, Size);
  end;
end;

{ math.sumprod, which adds pairs of ints and then pairs with floats without
  rounding, and all others one by one }
function SumProdOf(const P, Q: array of TStatNumber): TStatNumber;
var
  I, Count: Integer;
  X, Y: array of Double;
  IntTotal, V: Int64;
  Term: TStatNumber;
  Sum: TBigNum;
  A, B: Double;

  function FloatPair(K: Integer): Boolean;
  begin
    Result := False;
    if not ((P[K].Kind = skFloat) and (Q[K].Kind in [skFloat, skInt])) and
        not ((Q[K].Kind = skFloat) and (P[K].Kind = skInt)) then
      Exit;
    try
      A := ToFloat(P[K]);
      B := ToFloat(Q[K]);
    except
      { the int is too large }
      on EPyOverflowError do
        Exit;
    end;
    Term := FloatOp('*', A, B);
    Result := IsFinite(Term);
  end;

begin
  Result := 0;
  I := 0;
  IntTotal := 0;
  while (I < Length(P)) and (P[I].Kind = skInt) and (Q[I].Kind = skInt) do
  begin
    Sum := BigNum.BigAdd(BigNum.BigFromInt64(IntTotal),
      BigNum.BigMul(P[I].Ratio.Num, Q[I].Ratio.Num));
    if not BigNum.BigTryToInt64(Sum, V) then
      Break;
    IntTotal := V;
    Inc(I);
  end;
  if I > 0 then
    Result := IntTotal;
  X := nil;
  Y := nil;
  SetLength(X, Length(P));
  SetLength(Y, Length(P));
  Count := 0;
  while (I < Length(P)) and FloatPair(I) do
  begin
    X[Count] := A;
    Y[Count] := B;
    Inc(Count);
    Inc(I);
  end;
  if Count > 0 then
  begin
    SetLength(X, Count);
    SetLength(Y, Count);
    Result := Apply('+', Result, MathX.SumProd(X, Y));
  end;
  while I < Length(P) do
  begin
    Term := Apply('*', P[I], Q[I]);
    Result := Apply('+', Result, Term);
    Inc(I);
  end;
end;

function IsZero(const V: TStatNumber): Boolean;
begin
  case V.Kind of
    skFloat: Result := not MathX.IsNaN(V.Float) and (V.Float = 0);
    skDecimal: Result := not V.Dec.IsTrue;
  else
    Result := not Fractions.FractionIsTrue(V.Ratio);
  end;
end;

// ---- Measures of central tendency ------------------------------------------

function Mean(const Data: array of TStatNumber): TStatNumber;
var
  S: TSums;
begin
  S := SumOf(Data);
  if S.Count < 1 then
    raise EStatisticsError.Create('mean requires at least one data point');
  Result := Convert(Apply('/', S.Total, S.Count), S.Kind);
end;

function FMean(const Data: array of TStatNumber): Double;
begin
  Result := Statistics.FMean(ToFloats(Data));
end;

function FMeanWeighted(const Data, Weights: array of TStatNumber): Double;
var
  Num, Den: TStatNumber;
begin
  if Length(Data) <> Length(Weights) then
    raise EStatisticsError.Create(
      'data and weights must be the same length');
  Num := SumProdOf(Data, Weights);
  Den := MathX.Fsum(ToFloats(Weights));
  if IsZero(Den) then
    raise EStatisticsError.Create('sum of weights must be non-zero');
  Result := ToFloat(Apply('/', Num, Den));
end;

{ math.log, also for ints that no float can hold }
function LogOf(const V: TStatNumber): Double;
var
  Shift: Integer;
begin
  Shift := 0;
  if V.Kind = skInt then
    Shift := BigNum.BigBitLength(V.Ratio.Num) - 1000;
  if Shift > 0 then
    Result := MathX.Log(BigNum.BigToDouble(
      BigNum.BigShr(V.Ratio.Num, UInt32(Shift)))) +
      Shift * 0.693147180559945309417232
  else
    Result := MathX.Log(ToFloat(V));
end;

function GeometricMean(const Data: array of TStatNumber): Double;
const
  ErrMsg = 'geometric mean requires a non-empty dataset ' +
    'containing positive numbers';
var
  Logs: TDoubleArray = nil;
  I: Integer;
  V: Double;
begin
  if Length(Data) = 0 then
    raise EStatisticsError.Create(ErrMsg);
  SetLength(Logs, Length(Data));
  for I := 0 to High(Data) do
  begin
    { the logarithm needs a number above zero }
    if Data[I].Kind = skInt then
      V := BigNum.BigSign(Data[I].Ratio.Num)
    else
      V := ToFloat(Data[I]);
    if not MathX.IsNaN(V) and (V <= 0) then
      raise EStatisticsError.Create(ErrMsg);
    Logs[I] := LogOf(Data[I]);
  end;
  Result := MathX.Exp(Statistics.FMean(Logs));
end;

{ x < 0 of _fail_neg }
procedure FailNeg(const V: TStatNumber);
begin
  if Less(V, 0) then
    raise EStatisticsError.Create(
      'harmonic mean does not support negative values');
end;

function HarmonicCore(const Data, Weights: array of TStatNumber;
  const SumWeights: TStatNumber): TStatNumber;
var
  Terms: TStatNumbers = nil;
  I: Integer;
  Weight: TStatNumber;
  S: TSums;

  function IsZeroDivision(E: Exception): Boolean;
  begin
    Result := (E is EFractionZeroDivision) or
      ((E is EDecimalSignal) and EDecimalSignal(E).IsZeroDivisionError);
  end;

begin
  SetLength(Terms, Length(Data));
  Weight := 1;
  for I := 0 to High(Data) do
  begin
    FailNeg(Data[I]);
    if Length(Weights) > 0 then
      Weight := Weights[I];
    if IsZero(Weight) then
      Terms[I] := 0
    else
      try
        Terms[I] := Apply('/', Weight, Data[I]);
      except
        on E: Exception do
        begin
          if not IsZeroDivision(E) then
            raise;
          Exit(0);
        end;
      end;
  end;
  S := SumOf(Terms);
  if Less(S.Total, 0) or IsZero(S.Total) then
    raise EStatisticsError.Create('Weighted sum must be positive');
  Result := Convert(Apply('/', SumWeights, S.Total), S.Kind);
end;

function HarmonicMean(const Data: array of TStatNumber): TStatNumber;
var
  Count: TFraction;
begin
  if Length(Data) < 1 then
    raise EStatisticsError.Create(
      'harmonic_mean requires at least one data point');
  if Length(Data) = 1 then
  begin
    FailNeg(Data[0]);
    Exit(Data[0]);
  end;
  Count := Fractions.FractionInt(Length(Data));
  Result := HarmonicCore(Data, [], Count);
end;

function HarmonicMeanWeighted(const Data,
  Weights: array of TStatNumber): TStatNumber;
var
  I: Integer;
  S: TSums;
begin
  if Length(Data) < 1 then
    raise EStatisticsError.Create(
      'harmonic_mean requires at least one data point');
  if Length(Weights) <> Length(Data) then
    raise EStatisticsError.Create(
      'Number of weights does not match data size');
  for I := 0 to High(Weights) do
    FailNeg(Weights[I]);
  S := SumOf(Weights);
  Result := HarmonicCore(Data, Weights, S.Total);
end;

function Median(const Data: array of TStatNumber): TStatNumber;
var
  S: TStatNumbers;
  N: Integer;
begin
  S := SortedForMedian(Data);
  N := Length(S);
  if Odd(N) then
    Result := S[N div 2]
  else
    Result := Apply('/', Apply('+', S[N div 2 - 1], S[N div 2]), 2);
end;

function MedianLow(const Data: array of TStatNumber): TStatNumber;
var
  S: TStatNumbers;
begin
  S := SortedForMedian(Data);
  Result := S[(Length(S) - 1) div 2];
end;

function MedianHigh(const Data: array of TStatNumber): TStatNumber;
var
  S: TStatNumbers;
begin
  S := SortedForMedian(Data);
  Result := S[Length(S) div 2];
end;

function MedianGrouped(const Data: array of TStatNumber;
  Interval: Double): Double;
var
  S: TStatNumbers;
  X: TStatNumber;
  N, I, J: Integer;
  L: Double;
begin
  S := SortedForMedian(Data);
  N := Length(S);
  { Find the value at the midpoint. Remember this corresponds to the midpoint
    of the class interval. }
  X := S[N div 2];
  { All x will lie within data[i:j]. }
  I := N div 2;
  while (I > 0) and not Less(S[I - 1], X) do
    Dec(I);
  J := N div 2 + 1;
  while (J < N) and not Less(X, S[J]) do
    Inc(J);
  L := ToFloat(X) - Interval / 2.0;    { Lower limit of the median interval }
  { I is the cumulative frequency of the preceding interval, J - I the number
    of elements in the median interval }
  Result := L + Interval * (N / 2 - I) / (J - I);
end;

function Multimode(const Data: array of TStatNumber): TStatNumbers;
var
  Numbers: TStatNumbers = nil;
  Where: TIntArray = nil;
  Counts: TIntArray = nil;
  Places: TIntArray;
  I, First, Size, N, MaxCount: Integer;
begin
  Result := nil;
  if Length(Data) = 0 then
    Exit;
  { Counts[I] is the count of the value that comes first at I }
  SetLength(Counts, Length(Data));
  SetLength(Numbers, Length(Data));
  SetLength(Where, Length(Data));
  N := 0;
  MaxCount := 1;
  for I := 0 to High(Data) do
    if ((Data[I].Kind = skFloat) and MathX.IsNaN(Data[I].Float)) or
        ((Data[I].Kind = skDecimal) and Data[I].Dec.IsNaN) then
      Counts[I] := 1
    else
    begin
      Numbers[N] := Data[I];
      Where[N] := I;
      Inc(N);
    end;
  SetLength(Numbers, N);
  { equal values stand side by side, the first of them in front }
  Places := SortedPlaces(Numbers);
  First := 0;
  while First < N do
  begin
    Size := 1;
    while (First + Size < N) and
        Same(Numbers[Places[First]], Numbers[Places[First + Size]]) do
      Inc(Size);
    Counts[Where[Places[First]]] := Size;
    MaxCount := Max(MaxCount, Size);
    Inc(First, Size);
  end;
  N := 0;
  SetLength(Result, Length(Data));
  for I := 0 to High(Data) do
    if Counts[I] = MaxCount then
    begin
      Result[N] := Data[I];
      Inc(N);
    end;
  SetLength(Result, N);
end;

function Mode(const Data: array of TStatNumber): TStatNumber;
var
  Modes: TStatNumbers;
begin
  Modes := Multimode(Data);
  if Length(Modes) = 0 then
    raise EStatisticsError.Create('no mode for empty data');
  Result := Modes[0];
end;

function Quantiles(const Data: array of TStatNumber; N: Integer;
  Method: TQuantileMethod): TStatNumbers;
var
  S: TStatNumbers;
  LD, I: Integer;
  M, J, Delta: Int64;
begin
  Result := nil;
  if N < 1 then
    raise EStatisticsError.Create('n must be at least 1');
  S := Sorted(Data);
  LD := Length(S);
  if LD < 2 then
    raise EStatisticsError.Create('must have at least two data points');
  SetLength(Result, N - 1);
  if Method = qmInclusive then
    M := LD - 1
  else
    M := LD + 1;
  for I := 1 to N - 1 do
  begin
    J := I * M div N;                        { rescale i to m/n }
    if Method = qmExclusive then
    begin
      J := EnsureRange(J, 1, LD - 1);        { clamp to 1 .. ld-1 }
      Delta := I * M - J * N;                { exact integer math }
      Dec(J);
    end
    else
      Delta := I * M mod N;
    Result[I - 1] := Apply('/', Apply('+',
      Apply('*', S[J], N - Delta), Apply('*', S[J + 1], Delta)), N);
  end;
end;

// ---- Measures of spread ----------------------------------------------------

procedure NeedPoints(Count, Least: Integer; const Name: string);
begin
  if Count >= Least then
    Exit;
  if Least = 1 then
    raise EStatisticsError.Create(Name +
      ' requires at least one data point');
  raise EStatisticsError.Create(Name + ' requires at least two data points');
end;

{ the end of variance and pvariance }
function VarianceOf(const S: TSums; Den: Integer): TStatNumber;
begin
  Result := Convert(Apply('/', S.Total, Den), S.Kind);
end;

function Variance(const Data: array of TStatNumber): TStatNumber;
var
  S: TSums;
begin
  S := SquaresOf(Data);
  NeedPoints(S.Count, 2, 'variance');
  Result := VarianceOf(S, S.Count - 1);
end;

function VarianceWithXbar(const Data: array of TStatNumber;
  const Xbar: TStatNumber): TStatNumber;
var
  S: TSums;
begin
  S := SquaresAround(Data, Xbar);
  NeedPoints(S.Count, 2, 'variance');
  Result := VarianceOf(S, S.Count - 1);
end;

function Pvariance(const Data: array of TStatNumber): TStatNumber;
var
  S: TSums;
begin
  S := SquaresOf(Data);
  NeedPoints(S.Count, 1, 'pvariance');
  Result := VarianceOf(S, S.Count);
end;

function PvarianceWithMu(const Data: array of TStatNumber;
  const Mu: TStatNumber): TStatNumber;
var
  S: TSums;
begin
  S := SquaresAround(Data, Mu);
  NeedPoints(S.Count, 1, 'pvariance');
  Result := VarianceOf(S, S.Count);
end;

function Stdev(const Data: array of TStatNumber): TStatNumber;
var
  S: TSums;
begin
  S := SquaresOf(Data);
  NeedPoints(S.Count, 2, 'stdev');
  Result := RootOf(S, S.Count - 1);
end;

function StdevWithXbar(const Data: array of TStatNumber;
  const Xbar: TStatNumber): TStatNumber;
var
  S: TSums;
begin
  S := SquaresAround(Data, Xbar);
  NeedPoints(S.Count, 2, 'stdev');
  Result := RootOf(S, S.Count - 1);
end;

function Pstdev(const Data: array of TStatNumber): TStatNumber;
var
  S: TSums;
begin
  S := SquaresOf(Data);
  NeedPoints(S.Count, 1, 'pstdev');
  Result := RootOf(S, S.Count);
end;

function PstdevWithMu(const Data: array of TStatNumber;
  const Mu: TStatNumber): TStatNumber;
var
  S: TSums;
begin
  S := SquaresAround(Data, Mu);
  NeedPoints(S.Count, 1, 'pstdev');
  Result := RootOf(S, S.Count);
end;

// ---- Statistics for relations between two inputs ---------------------------

{ xi - xbar has a float on the right side, which no Decimal takes }
function Centrable(const Data: array of TStatNumber): TDoubleArray;
var
  I: Integer;
begin
  Result := ToFloats(Data);
  for I := 0 to High(Data) do
    if Data[I].Kind = skDecimal then
      RaiseOperands('-', skDecimal, skFloat);
end;

{ the checks at the start of all three functions }
procedure CheckPairs(const X, Y: array of TStatNumber; const Name: string);
begin
  if Length(Y) <> Length(X) then
    raise EStatisticsError.Create(Name +
      ' requires that both inputs have same number of data points');
  NeedPoints(Length(X), 2, Name);
end;

function Covariance(const X, Y: array of TStatNumber): Double;
var
  FX, FY: TDoubleArray;
begin
  CheckPairs(X, Y, 'covariance');
  FX := Centrable(X);
  FY := Centrable(Y);
  Result := Statistics.Covariance(FX, FY);
end;

function Correlation(const X, Y: array of TStatNumber;
  Method: TCorrelationMethod): Double;
var
  FX, FY: TDoubleArray;
begin
  CheckPairs(X, Y, 'correlation');
  if Method = cmRanked then
  begin
    { Center rankings around zero; then the mean of both is zero }
    FX := RankOf(X, (Length(X) - 1) / -2);
    FY := RankOf(Y, (Length(X) - 1) / -2);
  end
  else
  begin
    FX := Centrable(X);
    FY := Centrable(Y);
  end;
  Result := Statistics.Correlation(FX, FY);
end;

function LinearRegression(const X, Y: array of TStatNumber;
  Proportional: Boolean): TLinearRegression;
var
  FX, FY: TDoubleArray;
  Sxy, Sxx: TStatNumber;
begin
  CheckPairs(X, Y, 'linear regression');
  if not Proportional then
  begin
    FX := Centrable(X);
    FY := Centrable(Y);
    Exit(Statistics.LinearRegression(FX, FY));
  end;
  { Add zero to coerce result to a float }
  Sxy := Apply('+', SumProdOf(X, Y), 0.0);
  Sxx := SumProdOf(X, X);
  if IsZero(Sxx) then
    raise EStatisticsError.Create('x is constant');
  Result.Slope := ToFloat(Apply('/', Sxy, Sxx));
  Result.Intercept := 0.0;
end;

// ---- Normal distribution ---------------------------------------------------

{ _mean_stdev }
function NormalDistFromSamples(
  const Data: array of TStatNumber): TNormalDist;
var
  S: TSums;
  Mss: TFraction;
begin
  S := SquaresOf(Data);
  NeedPoints(S.Count, 2, 'stdev');
  Result.Mu := ToFloat(S.Centre);
  if S.IsSpecial then
    { Handle Nans and Infs gracefully }
    Result.Sigma := FloatOp('/', Result.Mu, ToFloat(S.Total))
  else
  begin
    Mss := Fractions.FractionDiv(S.Total.Ratio,
      Fractions.FractionInt(S.Count - 1));
    Result.Sigma := Statistics.FloatSqrtOfFrac(Mss.Num, Mss.Den);
  end;
end;

end.
