unit mac_mathx;

{ mac_mathx - Macintosh Pascal dialect math subset (M9).

  Down-port subset of units/fpc/MathX/MathX.pas (itself a port of
  CPython Modules/mathmodule.c, 3.12 branch SHA 40533a4): fabs,
  floor/ceil/trunc, copysign, finite/inf/nan classification via bit
  patterns, ulp/nextafter, isclose, degrees/radians, sqrt/exp/log
  family, trig and hyperbolic functions, hypot, fmod/remainder,
  frexp/modf/ldexp, factorial/comb/perm, gcd/lcm, and buffered
  sum/prod/fsum (Neumaier compensated summation — a documented
  deviation from CPython's exact fsum).

  Documented gaps in this subset: erf/erfc, gamma/lgamma,
  sinh/cosh inverses beyond asinh/acosh/atanh (included), dist
  (2-D hypot helper included), rint/round-half-even included via
  remainder support functions.

  Errors set mac_LastError (1 = math domain error, result 0.0;
  overflow in exp/pow returns Inf instead of raising, documented
  deviation). Verified here by compiling and running with FPC in
  tp mode (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

const
  mac_MErrNone = 0;
  mac_MErrDomain = 1;

type
  mac_DBuffer = record
    Data: array[0..255] of Double;
    Count: Integer;
  end;

var
  mac_LastError: Integer;

function mac_PosInf: Double;
function mac_NegInf: Double;
function mac_NaN: Double;
function mac_IsNan(X: Double): Boolean;
function mac_IsInf(X: Double): Boolean;
function mac_IsFinite(X: Double): Boolean;
function mac_Ulp(X: Double): Double;
function mac_Nextafter(X: Double; Y: Double): Double;

function mac_Fabs(X: Double): Double;
function mac_Floor(X: Double): Double;
function mac_Ceil(X: Double): Double;
function mac_Trunc(X: Double): Double;
function mac_Copysign(X: Double; Y: Double): Double;
function mac_IsClose(A: Double; B: Double;
  RelTol: Double; AbsTol: Double): Boolean;
function mac_Degrees(X: Double): Double;
function mac_Radians(X: Double): Double;
function mac_Sqrt(X: Double): Double;
function mac_Exp(X: Double): Double;
function mac_Exp2(X: Double): Double;
function mac_Expm1(X: Double): Double;
function mac_Log(X: Double): Double;
function mac_Log2(X: Double): Double;
function mac_Log10(X: Double): Double;
function mac_LogBase(X: Double; Base: Double): Double;
function mac_Log1p(X: Double): Double;
function mac_Pow(X: Double; Y: Double): Double;
function mac_Sin(X: Double): Double;
function mac_Cos(X: Double): Double;
function mac_Tan(X: Double): Double;
function mac_Asin(X: Double): Double;
function mac_Acos(X: Double): Double;
function mac_Atan(X: Double): Double;
function mac_Atan2(Y: Double; X: Double): Double;
function mac_Sinh(X: Double): Double;
function mac_Cosh(X: Double): Double;
function mac_Tanh(X: Double): Double;
function mac_Asinh(X: Double): Double;
function mac_Acosh(X: Double): Double;
function mac_Atanh(X: Double): Double;
function mac_Hypot(X: Double; Y: Double): Double;
function mac_Fmod(X: Double; Y: Double): Double;
function mac_Remainder(X: Double; Y: Double): Double;
function mac_Frexp(X: Double; var Exp: LongInt): Double;
function mac_Modf(X: Double; var IntPart: Double): Double;
function mac_Ldexp(X: Double; E: LongInt): Double;
function mac_Factorial(N: LongInt): Double;
function mac_Comb(N: LongInt; K: LongInt): Double;
function mac_Perm(N: LongInt; K: LongInt): Double;
function mac_Gcd(A: LongInt; B: LongInt): LongInt;
function mac_Lcm(A: LongInt; B: LongInt): Double;
function mac_SumBuf(var B: mac_DBuffer): Double;
function mac_ProdBuf(var B: mac_DBuffer): Double;
function mac_FsumBuf(var B: mac_DBuffer): Double;

implementation

type
  mac_DWords = record
    Lo: LongWord;
    Hi: LongWord;
  end;

function MakeInf(Sign: Integer): Double;
var
  W: mac_DWords;
  R: Double;
begin
  W.Lo := 0;
  W.Hi := $7FF00000;
  if Sign < 0 then
    W.Hi := W.Hi or $80000000;
  Move(W, R, SizeOf(R));
  MakeInf := R;
end;

function mac_PosInf: Double;
begin
  mac_PosInf := MakeInf(1);
end;

function mac_NegInf: Double;
begin
  mac_NegInf := MakeInf(-1);
end;

function mac_NaN: Double;
var
  W: mac_DWords;
  R: Double;
begin
  W.Lo := 0;
  W.Hi := $7FF80000;
  Move(W, R, SizeOf(R));
  mac_NaN := R;
end;

procedure SplitBits(X: Double; var W: mac_DWords);
begin
  Move(X, W, SizeOf(W));
end;

function JoinBits(var W: mac_DWords): Double;
var
  R: Double;
begin
  Move(W, R, SizeOf(R));
  JoinBits := R;
end;

function mac_IsNan(X: Double): Boolean;
var
  W: mac_DWords;
begin
  SplitBits(X, W);
  mac_IsNan := ((W.Hi and $7FF00000) = $7FF00000) and
    (((W.Hi and $000FFFFF) <> 0) or (W.Lo <> 0));
end;

function mac_IsInf(X: Double): Boolean;
var
  W: mac_DWords;
begin
  SplitBits(X, W);
  mac_IsInf := ((W.Hi and $7FF00000) = $7FF00000) and
    ((W.Hi and $000FFFFF) = 0) and (W.Lo = 0);
end;

function mac_IsFinite(X: Double): Boolean;
begin
  mac_IsFinite := not mac_IsNan(X) and not mac_IsInf(X);
end;

function mac_Nextafter(X: Double; Y: Double): Double;
var
  W: mac_DWords;
  R: Double;
  Increment: Boolean;
begin
  if mac_IsNan(X) or mac_IsNan(Y) then
  begin
    mac_Nextafter := mac_NaN;
    Exit;
  end;
  if X = Y then
  begin
    mac_Nextafter := Y;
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
    mac_Nextafter := JoinBits(W);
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
  mac_Nextafter := R;
end;

function SmallestSubnormal: Double;
var
  W: mac_DWords;
begin
  W.Lo := 1;
  W.Hi := 0;
  SmallestSubnormal := JoinBits(W);
end;

function mac_Ulp(X: Double): Double;
var
  W: mac_DWords;
  ExpField: LongInt;
begin
  if mac_IsNan(X) then
  begin
    mac_Ulp := mac_NaN;
    Exit;
  end;
  if mac_IsInf(X) then
  begin
    mac_Ulp := mac_PosInf;
    Exit;
  end;
  if X = 0.0 then
  begin
    mac_Ulp := SmallestSubnormal;
    Exit;
  end;
  SplitBits(X, W);
  ExpField := LongInt((W.Hi shr 20) and $7FF);
  if ExpField = 0 then
  begin
    mac_Ulp := SmallestSubnormal;
    Exit;
  end;
  W.Lo := 0;
  W.Hi := LongWord((ExpField - 52) shl 20);
  mac_Ulp := JoinBits(W);
end;

function mac_Fabs(X: Double): Double;
begin
  if X < 0.0 then
    mac_Fabs := -X
  else
    mac_Fabs := X;
end;

function mac_Trunc(X: Double): Double;
var
  R: Double;
begin
  R := X - Frac(X);
  mac_Trunc := R;
end;

function mac_Floor(X: Double): Double;
var
  R: Double;
begin
  R := X - Frac(X);
  if (X < 0.0) and (Frac(X) <> 0.0) then
    R := R - 1.0;
  mac_Floor := R;
end;

function mac_Ceil(X: Double): Double;
var
  R: Double;
begin
  R := X - Frac(X);
  if (X > 0.0) and (Frac(X) <> 0.0) then
    R := R + 1.0;
  mac_Ceil := R;
end;

function mac_Copysign(X: Double; Y: Double): Double;
var
  R: Double;
begin
  if Y < 0.0 then
    R := -mac_Fabs(X)
  else
    R := mac_Fabs(X);
  mac_Copysign := R;
end;

function mac_IsClose(A: Double; B: Double;
  RelTol: Double; AbsTol: Double): Boolean;
var
  Diff, Limit, Scale: Double;
begin
  if A = B then
  begin
    mac_IsClose := True;
    Exit;
  end;
  Diff := mac_Fabs(A - B);
  if mac_Fabs(A) > mac_Fabs(B) then
    Scale := mac_Fabs(A)
  else
    Scale := mac_Fabs(B);
  Limit := RelTol * Scale;
  if AbsTol > Limit then
    Limit := AbsTol;
  mac_IsClose := Diff <= Limit;
end;

function mac_Degrees(X: Double): Double;
begin
  mac_Degrees := X * (180.0 / Pi);
end;

function mac_Radians(X: Double): Double;
begin
  mac_Radians := X * (Pi / 180.0);
end;

function mac_Sqrt(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  if X < 0.0 then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Sqrt := 0.0;
  end
  else
    mac_Sqrt := Sqrt(X);
end;

function mac_Exp(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  if X > 709.0 then
    mac_Exp := mac_PosInf
  else if X < -745.0 then
    mac_Exp := 0.0
  else
    mac_Exp := Exp(X);
end;

function mac_Exp2(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  mac_Exp2 := mac_Exp(X * 0.6931471805599453);
end;

function mac_Expm1(X: Double): Double;
var
  Term, Res: Double;
  N: Integer;
begin
  mac_LastError := mac_MErrNone;
  if mac_Fabs(X) >= 0.5 then
  begin
    mac_Expm1 := mac_Exp(X) - 1.0;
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
    if mac_Fabs(Term) < mac_Fabs(Res) * 1.0E-18 then
      Break;
  end;
  mac_Expm1 := Res;
end;

function mac_Log(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  if X < 0.0 then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Log := 0.0;
  end
  else if X = 0.0 then
    mac_Log := mac_NegInf
  else
    mac_Log := Ln(X);
end;

function mac_Log2(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  if X < 0.0 then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Log2 := 0.0;
  end
  else if X = 0.0 then
    mac_Log2 := mac_NegInf
  else
    mac_Log2 := Ln(X) / 0.6931471805599453;
end;

function mac_Log10(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  if X < 0.0 then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Log10 := 0.0;
  end
  else if X = 0.0 then
    mac_Log10 := mac_NegInf
  else
    mac_Log10 := Ln(X) / 2.302585092994046;
end;

function mac_LogBase(X: Double; Base: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  if (X <= 0.0) or (Base <= 0.0) or (Base = 1.0) then
  begin
    mac_LastError := mac_MErrDomain;
    mac_LogBase := 0.0;
  end
  else
    mac_LogBase := Ln(X) / Ln(Base);
end;

function mac_Log1p(X: Double): Double;
var
  U: Double;
begin
  mac_LastError := mac_MErrNone;
  if X < -1.0 then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Log1p := 0.0;
    Exit;
  end;
  if X = -1.0 then
  begin
    mac_Log1p := mac_NegInf;
    Exit;
  end;
  U := 1.0 + X;
  if U = 1.0 then
    mac_Log1p := X
  else
    mac_Log1p := Ln(U) * (X / (U - 1.0));
end;

function IsIntegralValue(X: Double): Boolean;
begin
  IsIntegralValue := mac_Trunc(X) = X;
end;

function mac_Pow(X: Double; Y: Double): Double;
var
  R: Double;
  N, I: Integer;
begin
  mac_LastError := mac_MErrNone;
  if Y = 0.0 then
  begin
    mac_Pow := 1.0;
    Exit;
  end;
  if X = 1.0 then
  begin
    mac_Pow := 1.0;
    Exit;
  end;
  if IsIntegralValue(Y) and (mac_Fabs(Y) <= 1000.0) then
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
        mac_LastError := mac_MErrDomain;
        mac_Pow := 0.0;
        Exit;
      end;
      for I := 1 to -N do
        R := R * X;
      R := 1.0 / R;
    end;
    mac_Pow := R;
    Exit;
  end;
  if X < 0.0 then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Pow := 0.0;
    Exit;
  end;
  if X = 0.0 then
  begin
    if Y < 0.0 then
    begin
      mac_LastError := mac_MErrDomain;
      mac_Pow := 0.0;
    end
    else
      mac_Pow := 0.0;
    Exit;
  end;
  mac_Pow := mac_Exp(Y * Ln(X));
end;

function mac_Sin(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  mac_Sin := Sin(X);
end;

function mac_Cos(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  mac_Cos := Cos(X);
end;

function mac_Tan(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  mac_Tan := Sin(X) / Cos(X);
end;

function mac_Asin(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  if (X < -1.0) or (X > 1.0) then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Asin := 0.0;
  end
  else
    mac_Asin := ArcTan(X / Sqrt(1.0 - X * X));
end;

function mac_Acos(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  if (X < -1.0) or (X > 1.0) then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Acos := 0.0;
  end
  else
    mac_Acos := Pi / 2.0 - ArcTan(X / Sqrt(1.0 - X * X));
end;

function mac_Atan(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  mac_Atan := ArcTan(X);
end;

function mac_Atan2(Y: Double; X: Double): Double;
var
  R: Double;
begin
  mac_LastError := mac_MErrNone;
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
  mac_Atan2 := R;
end;

function mac_Sinh(X: Double): Double;
var
  E: Double;
begin
  mac_LastError := mac_MErrNone;
  E := mac_Exp(mac_Fabs(X));
  if X >= 0.0 then
    mac_Sinh := (E - 1.0 / E) / 2.0
  else
    mac_Sinh := -(E - 1.0 / E) / 2.0;
end;

function mac_Cosh(X: Double): Double;
var
  E: Double;
begin
  mac_LastError := mac_MErrNone;
  E := mac_Exp(mac_Fabs(X));
  mac_Cosh := (E + 1.0 / E) / 2.0;
end;

function mac_Tanh(X: Double): Double;
var
  E2, R: Double;
begin
  mac_LastError := mac_MErrNone;
  if X >= 0.0 then
  begin
    if X > 20.0 then
      R := 1.0
    else
    begin
      E2 := mac_Exp(-2.0 * X);
      R := (1.0 - E2) / (1.0 + E2);
    end;
  end
  else
  begin
    if X < -20.0 then
      R := -1.0
    else
    begin
      E2 := mac_Exp(2.0 * X);
      R := (E2 - 1.0) / (E2 + 1.0);
    end;
  end;
  mac_Tanh := R;
end;

function mac_Asinh(X: Double): Double;
var
  Ax, R: Double;
begin
  mac_LastError := mac_MErrNone;
  Ax := mac_Fabs(X);
  if Ax > 1.0E150 then
    R := Ln(2.0 * Ax)
  else
    R := Ln(Ax + Sqrt(Ax * Ax + 1.0));
  if X < 0.0 then
    R := -R;
  mac_Asinh := R;
end;

function mac_Acosh(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  if X < 1.0 then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Acosh := 0.0;
  end
  else
    mac_Acosh := Ln(X + Sqrt((X - 1.0) * (X + 1.0)));
end;

function mac_Atanh(X: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  if (X <= -1.0) or (X >= 1.0) then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Atanh := 0.0;
  end
  else
    mac_Atanh := 0.5 * Ln((1.0 + X) / (1.0 - X));
end;

function mac_Hypot(X: Double; Y: Double): Double;
var
  Ax, Ay, Hi, Lo: Double;
begin
  mac_LastError := mac_MErrNone;
  Ax := mac_Fabs(X);
  Ay := mac_Fabs(Y);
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
    mac_Hypot := 0.0
  else
  begin
    Lo := Lo / Hi;
    mac_Hypot := Hi * Sqrt(1.0 + Lo * Lo);
  end;
end;

function mac_Fmod(X: Double; Y: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  if Y = 0.0 then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Fmod := 0.0;
  end
  else
    mac_Fmod := X - mac_Trunc(X / Y) * Y;
end;

function RoundHalfEven(X: Double): Double;
var
  F, Diff, R: Double;
begin
  F := mac_Floor(X);
  Diff := X - F;
  if Diff > 0.5 then
    R := F + 1.0
  else if Diff < 0.5 then
    R := F
  else if (F - 2.0 * mac_Floor(F / 2.0)) <> 0.0 then
    R := F + 1.0
  else
    R := F;
  RoundHalfEven := R;
end;

function mac_Remainder(X: Double; Y: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  if Y = 0.0 then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Remainder := 0.0;
  end
  else
    mac_Remainder := X - RoundHalfEven(X / Y) * Y;
end;

function mac_Frexp(X: Double; var Exp: LongInt): Double;
var
  R: Double;
  E: LongInt;
begin
  mac_LastError := mac_MErrNone;
  if (X = 0.0) or mac_IsInf(X) or mac_IsNan(X) then
  begin
    Exp := 0;
    mac_Frexp := X;
    Exit;
  end;
  R := X;
  E := 0;
  while mac_Fabs(R) >= 1.0 do
  begin
    R := R / 2.0;
    Inc(E);
  end;
  while mac_Fabs(R) < 0.5 do
  begin
    R := R * 2.0;
    Dec(E);
  end;
  Exp := E;
  mac_Frexp := R;
end;

function mac_Modf(X: Double; var IntPart: Double): Double;
begin
  mac_LastError := mac_MErrNone;
  IntPart := mac_Trunc(X);
  mac_Modf := X - IntPart;
end;

function mac_Ldexp(X: Double; E: LongInt): Double;
var
  R: Double;
  I: LongInt;
begin
  mac_LastError := mac_MErrNone;
  R := X;
  if E >= 0 then
  begin
    I := 0;
    while (I < E) and mac_IsFinite(R) and (R <> 0.0) do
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
  mac_Ldexp := R;
end;

function mac_Factorial(N: LongInt): Double;
var
  R: Double;
  I: LongInt;
begin
  mac_LastError := mac_MErrNone;
  if N < 0 then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Factorial := 0.0;
    Exit;
  end;
  R := 1.0;
  for I := 2 to N do
    R := R * I;
  mac_Factorial := R;
end;

function mac_Comb(N: LongInt; K: LongInt): Double;
var
  R: Double;
  I: LongInt;
begin
  mac_LastError := mac_MErrNone;
  if (N < 0) or (K < 0) then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Comb := 0.0;
    Exit;
  end;
  if K > N then
  begin
    mac_Comb := 0.0;
    Exit;
  end;
  if K > N - K then
    K := N - K;
  R := 1.0;
  for I := 1 to K do
    R := R * (N - K + I) / I;
  mac_Comb := R;
end;

function mac_Perm(N: LongInt; K: LongInt): Double;
var
  R: Double;
  I: LongInt;
begin
  mac_LastError := mac_MErrNone;
  if (N < 0) or (K < 0) then
  begin
    mac_LastError := mac_MErrDomain;
    mac_Perm := 0.0;
    Exit;
  end;
  if K > N then
  begin
    mac_Perm := 0.0;
    Exit;
  end;
  R := 1.0;
  for I := 0 to K - 1 do
    R := R * (N - I);
  mac_Perm := R;
end;

function mac_Gcd(A: LongInt; B: LongInt): LongInt;
var
  X, Y, T: Int64;
begin
  mac_LastError := mac_MErrNone;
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
  mac_Gcd := LongInt(X);
end;

function mac_Lcm(A: LongInt; B: LongInt): Double;
var
  G: LongInt;
begin
  mac_LastError := mac_MErrNone;
  if (A = 0) or (B = 0) then
  begin
    mac_Lcm := 0.0;
    Exit;
  end;
  G := mac_Gcd(A, B);
  mac_Lcm := mac_Fabs(A) / G * mac_Fabs(B);
end;

function mac_SumBuf(var B: mac_DBuffer): Double;
var
  S: Double;
  I: Integer;
begin
  S := 0.0;
  for I := 0 to B.Count - 1 do
    S := S + B.Data[I];
  mac_SumBuf := S;
end;

function mac_ProdBuf(var B: mac_DBuffer): Double;
var
  P: Double;
  I: Integer;
begin
  P := 1.0;
  for I := 0 to B.Count - 1 do
    P := P * B.Data[I];
  mac_ProdBuf := P;
end;

function mac_FsumBuf(var B: mac_DBuffer): Double;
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
    if mac_Fabs(S) >= mac_Fabs(Y) then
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
  mac_FsumBuf := S + C;
end;

end.
