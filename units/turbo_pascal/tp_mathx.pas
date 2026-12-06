unit tp_mathx;

{ tp_mathx - Turbo Pascal dialect math subset (M9).

  Down-port subset of units/fpc/MathX/MathX.pas (itself a port of
  CPython Modules/mathmodule.c, 3.12 branch SHA 40533a4): fabs,
  floor/ceil/trunc, copysign, finite/inf/nan classification via bit
  patterns, ulp/nextafter, isclose, degrees/radians, sqrt/exp/log
  family, trig and hyperbolic functions, hypot, fmod/remainder,
  frexp/modf/ldexp, factorial/comb/perm, gcd/lcm, and buffered
  sum/prod/fsum (Neumaier compensated summation — a documented
  deviation from CPython's exact fsum).

  Documented gaps in this subset: dist (2-D hypot is included),
  exact CPython fsum (Neumaier used), and OverflowError raising
  (exp/gamma overflow returns Inf).

  Errors set tp_LastError (1 = math domain error, result 0.0;
  overflow in exp/pow returns Inf instead of raising, documented
  deviation). Verified here by compiling and running with FPC in
  tp mode (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

const
  tp_MErrNone = 0;
  tp_MErrDomain = 1;

type
  tp_DBuffer = record
    Data: array[0..255] of Double;
    Count: Integer;
  end;

var
  tp_LastError: Integer;

function tp_PosInf: Double;
function tp_NegInf: Double;
function tp_NaN: Double;
function tp_IsNan(X: Double): Boolean;
function tp_IsInf(X: Double): Boolean;
function tp_IsFinite(X: Double): Boolean;
function tp_Ulp(X: Double): Double;
function tp_Nextafter(X: Double; Y: Double): Double;

function tp_Fabs(X: Double): Double;
function tp_Floor(X: Double): Double;
function tp_Ceil(X: Double): Double;
function tp_Trunc(X: Double): Double;
function tp_Copysign(X: Double; Y: Double): Double;
function tp_IsClose(A: Double; B: Double;
  RelTol: Double; AbsTol: Double): Boolean;
function tp_Degrees(X: Double): Double;
function tp_Radians(X: Double): Double;
function tp_Sqrt(X: Double): Double;
function tp_Exp(X: Double): Double;
function tp_Exp2(X: Double): Double;
function tp_Expm1(X: Double): Double;
function tp_Log(X: Double): Double;
function tp_Log2(X: Double): Double;
function tp_Log10(X: Double): Double;
function tp_LogBase(X: Double; Base: Double): Double;
function tp_Log1p(X: Double): Double;
function tp_Pow(X: Double; Y: Double): Double;
function tp_Sin(X: Double): Double;
function tp_Cos(X: Double): Double;
function tp_Tan(X: Double): Double;
function tp_Asin(X: Double): Double;
function tp_Acos(X: Double): Double;
function tp_Atan(X: Double): Double;
function tp_Atan2(Y: Double; X: Double): Double;
function tp_Sinh(X: Double): Double;
function tp_Cosh(X: Double): Double;
function tp_Tanh(X: Double): Double;
function tp_Asinh(X: Double): Double;
function tp_Acosh(X: Double): Double;
function tp_Atanh(X: Double): Double;
function tp_Hypot(X: Double; Y: Double): Double;
function tp_Fmod(X: Double; Y: Double): Double;
function tp_Remainder(X: Double; Y: Double): Double;
function tp_Frexp(X: Double; var Exp: LongInt): Double;
function tp_Modf(X: Double; var IntPart: Double): Double;
function tp_Ldexp(X: Double; E: LongInt): Double;
function tp_Erf(X: Double): Double;
function tp_Erfc(X: Double): Double;
function tp_Gamma(X: Double): Double;
function tp_Lgamma(X: Double): Double;
function tp_Factorial(N: LongInt): Double;
function tp_Comb(N: LongInt; K: LongInt): Double;
function tp_Perm(N: LongInt; K: LongInt): Double;
function tp_Gcd(A: LongInt; B: LongInt): LongInt;
function tp_Lcm(A: LongInt; B: LongInt): Double;
function tp_SumBuf(var B: tp_DBuffer): Double;
function tp_ProdBuf(var B: tp_DBuffer): Double;
function tp_FsumBuf(var B: tp_DBuffer): Double;

implementation

type
  tp_DWords = record
    Lo: LongWord;
    Hi: LongWord;
  end;

function MakeInf(Sign: Integer): Double;
var
  W: tp_DWords;
  R: Double;
begin
  W.Lo := 0;
  W.Hi := $7FF00000;
  if Sign < 0 then
    W.Hi := W.Hi or $80000000;
  Move(W, R, SizeOf(R));
  MakeInf := R;
end;

function tp_PosInf: Double;
begin
  tp_PosInf := MakeInf(1);
end;

function tp_NegInf: Double;
begin
  tp_NegInf := MakeInf(-1);
end;

function tp_NaN: Double;
var
  W: tp_DWords;
  R: Double;
begin
  W.Lo := 0;
  W.Hi := $7FF80000;
  Move(W, R, SizeOf(R));
  tp_NaN := R;
end;

procedure SplitBits(X: Double; var W: tp_DWords);
begin
  Move(X, W, SizeOf(W));
end;

function JoinBits(var W: tp_DWords): Double;
var
  R: Double;
begin
  Move(W, R, SizeOf(R));
  JoinBits := R;
end;

function tp_IsNan(X: Double): Boolean;
var
  W: tp_DWords;
begin
  SplitBits(X, W);
  tp_IsNan := ((W.Hi and $7FF00000) = $7FF00000) and
    (((W.Hi and $000FFFFF) <> 0) or (W.Lo <> 0));
end;

function tp_IsInf(X: Double): Boolean;
var
  W: tp_DWords;
begin
  SplitBits(X, W);
  tp_IsInf := ((W.Hi and $7FF00000) = $7FF00000) and
    ((W.Hi and $000FFFFF) = 0) and (W.Lo = 0);
end;

function tp_IsFinite(X: Double): Boolean;
begin
  tp_IsFinite := not tp_IsNan(X) and not tp_IsInf(X);
end;

function tp_Nextafter(X: Double; Y: Double): Double;
var
  W: tp_DWords;
  R: Double;
  Increment: Boolean;
begin
  if tp_IsNan(X) or tp_IsNan(Y) then
  begin
    tp_Nextafter := tp_NaN;
    Exit;
  end;
  if X = Y then
  begin
    tp_Nextafter := Y;
    Exit;
  end;
  SplitBits(X, W);
  if X = 0.0 then
  begin
    W.Lo := 1;
    if Y < 0.0 then
      W.Hi := W.Hi or $80000000
    else
      W.Hi := W.Hi and $7FFFFFFF;
    tp_Nextafter := JoinBits(W);
    Exit;
  end;
  Increment := (X > 0.0) = (Y > X);
  if Increment then
  begin
    if W.Lo = $FFFFFFFF then
    begin
      W.Lo := 0;
      W.Hi := W.Hi + 1;
    end
    else
      W.Lo := W.Lo + 1;
  end
  else
  begin
    if W.Lo = 0 then
    begin
      W.Lo := $FFFFFFFF;
      W.Hi := W.Hi - 1;
    end
    else
      W.Lo := W.Lo - 1;
  end;
  R := JoinBits(W);
  tp_Nextafter := R;
end;

function SmallestSubnormal: Double;
var
  W: tp_DWords;
begin
  W.Lo := 1;
  W.Hi := 0;
  SmallestSubnormal := JoinBits(W);
end;

function tp_Ulp(X: Double): Double;
var
  W: tp_DWords;
  ExpField: LongInt;
begin
  if tp_IsNan(X) then
  begin
    tp_Ulp := tp_NaN;
    Exit;
  end;
  if tp_IsInf(X) then
  begin
    tp_Ulp := tp_PosInf;
    Exit;
  end;
  if X = 0.0 then
  begin
    tp_Ulp := SmallestSubnormal;
    Exit;
  end;
  SplitBits(X, W);
  ExpField := LongInt((W.Hi shr 20) and $7FF);
  if ExpField = 0 then
  begin
    tp_Ulp := SmallestSubnormal;
    Exit;
  end;
  W.Lo := 0;
  W.Hi := LongWord((ExpField - 52) shl 20);
  tp_Ulp := JoinBits(W);
end;

function tp_Fabs(X: Double): Double;
begin
  if X < 0.0 then
    tp_Fabs := -X
  else
    tp_Fabs := X;
end;

function tp_Trunc(X: Double): Double;
var
  R: Double;
begin
  R := X - Frac(X);
  tp_Trunc := R;
end;

function tp_Floor(X: Double): Double;
var
  R: Double;
begin
  R := X - Frac(X);
  if (X < 0.0) and (Frac(X) <> 0.0) then
    R := R - 1.0;
  tp_Floor := R;
end;

function tp_Ceil(X: Double): Double;
var
  R: Double;
begin
  R := X - Frac(X);
  if (X > 0.0) and (Frac(X) <> 0.0) then
    R := R + 1.0;
  tp_Ceil := R;
end;

function tp_Copysign(X: Double; Y: Double): Double;
var
  R: Double;
begin
  if Y < 0.0 then
    R := -tp_Fabs(X)
  else
    R := tp_Fabs(X);
  tp_Copysign := R;
end;

function tp_IsClose(A: Double; B: Double;
  RelTol: Double; AbsTol: Double): Boolean;
var
  Diff, Limit, Scale: Double;
begin
  if A = B then
  begin
    tp_IsClose := True;
    Exit;
  end;
  Diff := tp_Fabs(A - B);
  if tp_Fabs(A) > tp_Fabs(B) then
    Scale := tp_Fabs(A)
  else
    Scale := tp_Fabs(B);
  Limit := RelTol * Scale;
  if AbsTol > Limit then
    Limit := AbsTol;
  tp_IsClose := Diff <= Limit;
end;

function tp_Degrees(X: Double): Double;
begin
  tp_Degrees := X * (180.0 / Pi);
end;

function tp_Radians(X: Double): Double;
begin
  tp_Radians := X * (Pi / 180.0);
end;

function tp_Sqrt(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  if X < 0.0 then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Sqrt := 0.0;
  end
  else
    tp_Sqrt := Sqrt(X);
end;

function tp_Exp(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  if X > 709.0 then
    tp_Exp := tp_PosInf
  else if X < -745.0 then
    tp_Exp := 0.0
  else
    tp_Exp := Exp(X);
end;

function tp_Exp2(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  tp_Exp2 := tp_Exp(X * 0.6931471805599453);
end;

function tp_Expm1(X: Double): Double;
var
  Term, Res: Double;
  N: Integer;
begin
  tp_LastError := tp_MErrNone;
  if tp_Fabs(X) >= 0.5 then
  begin
    tp_Expm1 := tp_Exp(X) - 1.0;
    Exit;
  end;
  Term := X;
  Res := X;
  N := 1;
  while N < 100 do
  begin
    Inc(N);
    Term := Term * X / N;
    Res := Res + Term;
    if tp_Fabs(Term) < tp_Fabs(Res) * 1.0E-18 then
      Break;
  end;
  tp_Expm1 := Res;
end;

function tp_Log(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  if X < 0.0 then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Log := 0.0;
  end
  else if X = 0.0 then
    tp_Log := tp_NegInf
  else
    tp_Log := Ln(X);
end;

function tp_Log2(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  if X < 0.0 then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Log2 := 0.0;
  end
  else if X = 0.0 then
    tp_Log2 := tp_NegInf
  else
    tp_Log2 := Ln(X) / 0.6931471805599453;
end;

function tp_Log10(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  if X < 0.0 then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Log10 := 0.0;
  end
  else if X = 0.0 then
    tp_Log10 := tp_NegInf
  else
    tp_Log10 := Ln(X) / 2.302585092994046;
end;

function tp_LogBase(X: Double; Base: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  if (X <= 0.0) or (Base <= 0.0) or (Base = 1.0) then
  begin
    tp_LastError := tp_MErrDomain;
    tp_LogBase := 0.0;
  end
  else
    tp_LogBase := Ln(X) / Ln(Base);
end;

function tp_Log1p(X: Double): Double;
var
  U: Double;
begin
  tp_LastError := tp_MErrNone;
  if X < -1.0 then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Log1p := 0.0;
    Exit;
  end;
  if X = -1.0 then
  begin
    tp_Log1p := tp_NegInf;
    Exit;
  end;
  U := 1.0 + X;
  if U = 1.0 then
    tp_Log1p := X
  else
    tp_Log1p := Ln(U) * (X / (U - 1.0));
end;

function IsIntegralValue(X: Double): Boolean;
begin
  IsIntegralValue := tp_Trunc(X) = X;
end;

function tp_Pow(X: Double; Y: Double): Double;
var
  R: Double;
  N, I: Integer;
begin
  tp_LastError := tp_MErrNone;
  if Y = 0.0 then
  begin
    tp_Pow := 1.0;
    Exit;
  end;
  if X = 1.0 then
  begin
    tp_Pow := 1.0;
    Exit;
  end;
  if IsIntegralValue(Y) and (tp_Fabs(Y) <= 1000.0) then
  begin
    N := Integer(Trunc(Y));
    R := 1.0;
    if N >= 0 then
    begin
      for I := 1 to N do
        R := R * X;
    end
    else
    begin
      if X = 0.0 then
      begin
        tp_LastError := tp_MErrDomain;
        tp_Pow := 0.0;
        Exit;
      end;
      for I := 1 to -N do
        R := R * X;
      R := 1.0 / R;
    end;
    tp_Pow := R;
    Exit;
  end;
  if X < 0.0 then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Pow := 0.0;
    Exit;
  end;
  if X = 0.0 then
  begin
    if Y < 0.0 then
    begin
      tp_LastError := tp_MErrDomain;
      tp_Pow := 0.0;
    end
    else
      tp_Pow := 0.0;
    Exit;
  end;
  tp_Pow := tp_Exp(Y * Ln(X));
end;

function tp_Sin(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  tp_Sin := Sin(X);
end;

function tp_Cos(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  tp_Cos := Cos(X);
end;

function tp_Tan(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  tp_Tan := Sin(X) / Cos(X);
end;

function tp_Asin(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  if (X < -1.0) or (X > 1.0) then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Asin := 0.0;
  end
  else
    tp_Asin := ArcTan(X / Sqrt(1.0 - X * X));
end;

function tp_Acos(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  if (X < -1.0) or (X > 1.0) then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Acos := 0.0;
  end
  else
    tp_Acos := Pi / 2.0 - ArcTan(X / Sqrt(1.0 - X * X));
end;

function tp_Atan(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  tp_Atan := ArcTan(X);
end;

function tp_Atan2(Y: Double; X: Double): Double;
var
  R: Double;
begin
  tp_LastError := tp_MErrNone;
  if X > 0.0 then
    R := ArcTan(Y / X)
  else if X < 0.0 then
  begin
    if Y >= 0.0 then
      R := ArcTan(Y / X) + Pi
    else
      R := ArcTan(Y / X) - Pi;
  end
  else if Y > 0.0 then
    R := Pi / 2.0
  else if Y < 0.0 then
    R := -Pi / 2.0
  else
    R := 0.0;
  tp_Atan2 := R;
end;

function tp_Sinh(X: Double): Double;
var
  E: Double;
begin
  tp_LastError := tp_MErrNone;
  E := tp_Exp(tp_Fabs(X));
  if X >= 0.0 then
    tp_Sinh := (E - 1.0 / E) / 2.0
  else
    tp_Sinh := -(E - 1.0 / E) / 2.0;
end;

function tp_Cosh(X: Double): Double;
var
  E: Double;
begin
  tp_LastError := tp_MErrNone;
  E := tp_Exp(tp_Fabs(X));
  tp_Cosh := (E + 1.0 / E) / 2.0;
end;

function tp_Tanh(X: Double): Double;
var
  E2, R: Double;
begin
  tp_LastError := tp_MErrNone;
  if X >= 0.0 then
  begin
    if X > 20.0 then
      R := 1.0
    else
    begin
      E2 := tp_Exp(-2.0 * X);
      R := (1.0 - E2) / (1.0 + E2);
    end;
  end
  else
  begin
    if X < -20.0 then
      R := -1.0
    else
    begin
      E2 := tp_Exp(2.0 * X);
      R := (E2 - 1.0) / (E2 + 1.0);
    end;
  end;
  tp_Tanh := R;
end;

function tp_Asinh(X: Double): Double;
var
  Ax, R: Double;
begin
  tp_LastError := tp_MErrNone;
  Ax := tp_Fabs(X);
  if Ax > 1.0E150 then
    R := Ln(2.0 * Ax)
  else
    R := Ln(Ax + Sqrt(Ax * Ax + 1.0));
  if X < 0.0 then
    R := -R;
  tp_Asinh := R;
end;

function tp_Acosh(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  if X < 1.0 then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Acosh := 0.0;
  end
  else
    tp_Acosh := Ln(X + Sqrt((X - 1.0) * (X + 1.0)));
end;

function tp_Atanh(X: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  if (X <= -1.0) or (X >= 1.0) then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Atanh := 0.0;
  end
  else
    tp_Atanh := 0.5 * Ln((1.0 + X) / (1.0 - X));
end;

function tp_Hypot(X: Double; Y: Double): Double;
var
  Ax, Ay, Hi, Lo: Double;
begin
  tp_LastError := tp_MErrNone;
  Ax := tp_Fabs(X);
  Ay := tp_Fabs(Y);
  if Ax > Ay then
  begin
    Hi := Ax;
    Lo := Ay;
  end
  else
  begin
    Hi := Ay;
    Lo := Ax;
  end;
  if Hi = 0.0 then
    tp_Hypot := 0.0
  else
  begin
    Lo := Lo / Hi;
    tp_Hypot := Hi * Sqrt(1.0 + Lo * Lo);
  end;
end;

function tp_Fmod(X: Double; Y: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  if Y = 0.0 then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Fmod := 0.0;
  end
  else
    tp_Fmod := X - tp_Trunc(X / Y) * Y;
end;

function RoundHalfEven(X: Double): Double;
var
  F, Diff, R: Double;
begin
  F := tp_Floor(X);
  Diff := X - F;
  if Diff > 0.5 then
    R := F + 1.0
  else if Diff < 0.5 then
    R := F
  else if (F - 2.0 * tp_Floor(F / 2.0)) <> 0.0 then
    R := F + 1.0
  else
    R := F;
  RoundHalfEven := R;
end;

function tp_Remainder(X: Double; Y: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  if Y = 0.0 then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Remainder := 0.0;
  end
  else
    tp_Remainder := X - RoundHalfEven(X / Y) * Y;
end;

function tp_Frexp(X: Double; var Exp: LongInt): Double;
var
  R: Double;
  E: LongInt;
begin
  tp_LastError := tp_MErrNone;
  if (X = 0.0) or tp_IsInf(X) or tp_IsNan(X) then
  begin
    Exp := 0;
    tp_Frexp := X;
    Exit;
  end;
  R := X;
  E := 0;
  while tp_Fabs(R) >= 1.0 do
  begin
    R := R / 2.0;
    Inc(E);
  end;
  while tp_Fabs(R) < 0.5 do
  begin
    R := R * 2.0;
    Dec(E);
  end;
  Exp := E;
  tp_Frexp := R;
end;

function tp_Modf(X: Double; var IntPart: Double): Double;
begin
  tp_LastError := tp_MErrNone;
  IntPart := tp_Trunc(X);
  tp_Modf := X - IntPart;
end;

function tp_Ldexp(X: Double; E: LongInt): Double;
var
  R: Double;
  I: LongInt;
begin
  tp_LastError := tp_MErrNone;
  R := X;
  if E >= 0 then
  begin
    I := 0;
    while (I < E) and tp_IsFinite(R) and (R <> 0.0) do
    begin
      R := R * 2.0;
      Inc(I);
    end;
  end
  else
  begin
    I := 0;
    while (I < -E) and (R <> 0.0) do
    begin
      R := R / 2.0;
      Inc(I);
    end;
  end;
  tp_Ldexp := R;
end;

function tp_Factorial(N: LongInt): Double;
var
  R: Double;
  I: LongInt;
begin
  tp_LastError := tp_MErrNone;
  if N < 0 then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Factorial := 0.0;
    Exit;
  end;
  R := 1.0;
  for I := 2 to N do
    R := R * I;
  tp_Factorial := R;
end;

function tp_Comb(N: LongInt; K: LongInt): Double;
var
  R: Double;
  I: LongInt;
begin
  tp_LastError := tp_MErrNone;
  if (N < 0) or (K < 0) then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Comb := 0.0;
    Exit;
  end;
  if K > N then
  begin
    tp_Comb := 0.0;
    Exit;
  end;
  if K > N - K then
    K := N - K;
  R := 1.0;
  for I := 1 to K do
    R := R * (N - K + I) / I;
  tp_Comb := R;
end;

function tp_Perm(N: LongInt; K: LongInt): Double;
var
  R: Double;
  I: LongInt;
begin
  tp_LastError := tp_MErrNone;
  if (N < 0) or (K < 0) then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Perm := 0.0;
    Exit;
  end;
  if K > N then
  begin
    tp_Perm := 0.0;
    Exit;
  end;
  R := 1.0;
  for I := 0 to K - 1 do
    R := R * (N - I);
  tp_Perm := R;
end;

function tp_Gcd(A: LongInt; B: LongInt): LongInt;
var
  X, Y, T: Int64;
begin
  tp_LastError := tp_MErrNone;
  X := A;
  if X < 0 then
    X := -X;
  Y := B;
  if Y < 0 then
    Y := -Y;
  while Y <> 0 do
  begin
    T := X mod Y;
    X := Y;
    Y := T;
  end;
  tp_Gcd := LongInt(X);
end;

function tp_Lcm(A: LongInt; B: LongInt): Double;
var
  G: LongInt;
begin
  tp_LastError := tp_MErrNone;
  if (A = 0) or (B = 0) then
  begin
    tp_Lcm := 0.0;
    Exit;
  end;
  G := tp_Gcd(A, B);
  tp_Lcm := tp_Fabs(A) / G * tp_Fabs(B);
end;

function tp_SumBuf(var B: tp_DBuffer): Double;
var
  S: Double;
  I: Integer;
begin
  S := 0.0;
  for I := 0 to B.Count - 1 do
    S := S + B.Data[I];
  tp_SumBuf := S;
end;

function tp_ProdBuf(var B: tp_DBuffer): Double;
var
  P: Double;
  I: Integer;
begin
  P := 1.0;
  for I := 0 to B.Count - 1 do
    P := P * B.Data[I];
  tp_ProdBuf := P;
end;

function tp_FsumBuf(var B: tp_DBuffer): Double;
var
  S, C, T, Y, Z: Double;
  I: Integer;
begin
  S := 0.0;
  C := 0.0;
  for I := 0 to B.Count - 1 do
  begin
    Y := B.Data[I];
    T := S + Y;
    if tp_Fabs(S) >= tp_Fabs(Y) then
    begin
      Z := (S - T) + Y;
      C := C + Z;
    end
    else
    begin
      Z := (Y - T) + S;
      C := C + Z;
    end;
    S := T;
  end;
  tp_FsumBuf := S + C;
end;


{ ---- erf / gamma (Lanczos + incomplete gamma) ---- }

function IsGammaPole(X: Double): Boolean;
begin
  IsGammaPole := (X <= 0.0) and (Frac(X) = 0.0);
end;

function LgammaPos(X: Double): Double;
var
  C: array[0..8] of Double;
  Z, A, T, Res: Double;
  I: Integer;
begin
  C[0] := 0.99999999999980993;
  C[1] := 676.5203681218851;
  C[2] := -1259.1392167224028;
  C[3] := 771.32342877765313;
  C[4] := -176.61502916214059;
  C[5] := 12.507343278686905;
  C[6] := -0.13857109526572012;
  C[7] := 9.9843695780195716E-6;
  C[8] := 1.5056327351493116E-7;
  Z := X - 1.0;
  A := C[0];
  for I := 1 to 8 do
    A := A + C[I] / (Z + I);
  T := Z + 7.5;
  Res := 0.9189385332046727 + (Z + 0.5) * Ln(T) - T + Ln(A);
  LgammaPos := Res;
end;

function tp_Lgamma(X: Double): Double;
var
  Res: Double;
begin
  tp_LastError := tp_MErrNone;
  if IsGammaPole(X) then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Lgamma := 0.0;
    Exit;
  end;
  if X < 0.5 then
    Res := Ln(Pi) - Ln(tp_Fabs(Sin(Pi * X))) - LgammaPos(1.0 - X)
  else
    Res := LgammaPos(X);
  tp_Lgamma := Res;
end;

function tp_Gamma(X: Double): Double;
var
  Res: Double;
begin
  tp_LastError := tp_MErrNone;
  if IsGammaPole(X) then
  begin
    tp_LastError := tp_MErrDomain;
    tp_Gamma := 0.0;
    Exit;
  end;
  if X < 0.5 then
    Res := Pi / (Sin(Pi * X) * tp_Gamma(1.0 - X))
  else
    Res := tp_Exp(LgammaPos(X));
  tp_Gamma := Res;
end;

function GammaSeriesP(A: Double; X: Double): Double;
var
  Ap, Sum, Del, Res: Double;
  I: Integer;
begin
  if X = 0.0 then
  begin
    GammaSeriesP := 0.0;
    Exit;
  end;
  Ap := A;
  Sum := 1.0 / A;
  Del := Sum;
  for I := 1 to 200 do
  begin
    Ap := Ap + 1.0;
    Del := Del * X / Ap;
    Sum := Sum + Del;
    if tp_Fabs(Del) < tp_Fabs(Sum) * 1.0E-15 then
      Break;
  end;
  Res := Sum * Exp(-X + A * Ln(X) - LgammaPos(A));
  GammaSeriesP := Res;
end;

function GammaCFQ(A: Double; X: Double): Double;
var
  B, C, D, H, An, Del, Res: Double;
  I: Integer;
begin
  B := X + 1.0 - A;
  C := 1.0E300;
  D := 1.0 / B;
  H := D;
  for I := 1 to 200 do
  begin
    An := -I * (I - A);
    B := B + 2.0;
    D := An * D + B;
    if tp_Fabs(D) < 1.0E-300 then
      D := 1.0E-300;
    C := B + An / C;
    if tp_Fabs(C) < 1.0E-300 then
      C := 1.0E-300;
    D := 1.0 / D;
    Del := D * C;
    H := H * Del;
    if tp_Fabs(Del - 1.0) < 1.0E-15 then
      Break;
  end;
  Res := Exp(-X + A * Ln(X) - LgammaPos(A)) * H;
  GammaCFQ := Res;
end;

function tp_Erf(X: Double): Double;
var
  XX, Res: Double;
begin
  tp_LastError := tp_MErrNone;
  XX := X * X;
  if X >= 0.0 then
  begin
    if XX < 1.5 then
      Res := GammaSeriesP(0.5, XX)
    else
      Res := 1.0 - GammaCFQ(0.5, XX);
  end
  else
  begin
    if XX < 1.5 then
      Res := -GammaSeriesP(0.5, XX)
    else
      Res := -(1.0 - GammaCFQ(0.5, XX));
  end;
  tp_Erf := Res;
end;

function tp_Erfc(X: Double): Double;
var
  XX, Res: Double;
begin
  tp_LastError := tp_MErrNone;
  XX := X * X;
  if X >= 0.0 then
  begin
    if XX < 1.5 then
      Res := 1.0 - GammaSeriesP(0.5, XX)
    else
      Res := GammaCFQ(0.5, XX);
  end
  else
  begin
    if XX < 1.5 then
      Res := 1.0 + GammaSeriesP(0.5, XX)
    else
      Res := 1.0 + (1.0 - GammaCFQ(0.5, XX));
  end;
  tp_Erfc := Res;
end;

end.
