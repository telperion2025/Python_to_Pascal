unit lisa_mathx;

{ lisa_mathx - Lisa Pascal (Clascal-era) dialect math subset (M9).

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

  Errors set lisa_LastError (1 = math domain error, result 0.0;
  overflow in exp/pow returns Inf instead of raising, documented
  deviation). Verified here by compiling and running with FPC in
  tp mode (FPC 3.2.2). See NOTICE.md. }


interface

const
  lisa_MErrNone = 0;
  lisa_MErrDomain = 1;

type
  lisa_DBuffer = record
    Data: array[0..255] of Double;
    Count: Integer;
  end;

var
  lisa_LastError: Integer;

function lisa_PosInf: Double;
function lisa_NegInf: Double;
function lisa_NaN: Double;
function lisa_IsNan(X: Double): Boolean;
function lisa_IsInf(X: Double): Boolean;
function lisa_IsFinite(X: Double): Boolean;
function lisa_Ulp(X: Double): Double;
function lisa_Nextafter(X: Double; Y: Double): Double;

function lisa_Fabs(X: Double): Double;
function lisa_Floor(X: Double): Double;
function lisa_Ceil(X: Double): Double;
function lisa_Trunc(X: Double): Double;
function lisa_Copysign(X: Double; Y: Double): Double;
function lisa_IsClose(A: Double; B: Double;
  RelTol: Double; AbsTol: Double): Boolean;
function lisa_Degrees(X: Double): Double;
function lisa_Radians(X: Double): Double;
function lisa_Sqrt(X: Double): Double;
function lisa_Exp(X: Double): Double;
function lisa_Exp2(X: Double): Double;
function lisa_Expm1(X: Double): Double;
function lisa_Log(X: Double): Double;
function lisa_Log2(X: Double): Double;
function lisa_Log10(X: Double): Double;
function lisa_LogBase(X: Double; Base: Double): Double;
function lisa_Log1p(X: Double): Double;
function lisa_Pow(X: Double; Y: Double): Double;
function lisa_Sin(X: Double): Double;
function lisa_Cos(X: Double): Double;
function lisa_Tan(X: Double): Double;
function lisa_Asin(X: Double): Double;
function lisa_Acos(X: Double): Double;
function lisa_Atan(X: Double): Double;
function lisa_Atan2(Y: Double; X: Double): Double;
function lisa_Sinh(X: Double): Double;
function lisa_Cosh(X: Double): Double;
function lisa_Tanh(X: Double): Double;
function lisa_Asinh(X: Double): Double;
function lisa_Acosh(X: Double): Double;
function lisa_Atanh(X: Double): Double;
function lisa_Hypot(X: Double; Y: Double): Double;
function lisa_Fmod(X: Double; Y: Double): Double;
function lisa_Remainder(X: Double; Y: Double): Double;
function lisa_Frexp(X: Double; var Exp: LongInt): Double;
function lisa_Modf(X: Double; var IntPart: Double): Double;
function lisa_Ldexp(X: Double; E: LongInt): Double;
function lisa_Erf(X: Double): Double;
function lisa_Erfc(X: Double): Double;
function lisa_Gamma(X: Double): Double;
function lisa_Lgamma(X: Double): Double;
function lisa_Factorial(N: LongInt): Double;
function lisa_Comb(N: LongInt; K: LongInt): Double;
function lisa_Perm(N: LongInt; K: LongInt): Double;
function lisa_Gcd(A: LongInt; B: LongInt): LongInt;
function lisa_Lcm(A: LongInt; B: LongInt): Double;
function lisa_SumBuf(var B: lisa_DBuffer): Double;
function lisa_ProdBuf(var B: lisa_DBuffer): Double;
function lisa_FsumBuf(var B: lisa_DBuffer): Double;

implementation

type
  lisa_DWords = record
    Lo: LongWord;
    Hi: LongWord;
  end;

function MakeInf(Sign: Integer): Double;
var
  W: lisa_DWords;
  R: Double;
begin
  W.Lo := 0;
  W.Hi := $7FF00000;
  if Sign < 0 then
    W.Hi := W.Hi or $80000000;
  Move(W, R, SizeOf(R));
  MakeInf := R;
end;

function lisa_PosInf: Double;
begin
  lisa_PosInf := MakeInf(1);
end;

function lisa_NegInf: Double;
begin
  lisa_NegInf := MakeInf(-1);
end;

function lisa_NaN: Double;
var
  W: lisa_DWords;
  R: Double;
begin
  W.Lo := 0;
  W.Hi := $7FF80000;
  Move(W, R, SizeOf(R));
  lisa_NaN := R;
end;

procedure SplitBits(X: Double; var W: lisa_DWords);
begin
  Move(X, W, SizeOf(W));
end;

function JoinBits(var W: lisa_DWords): Double;
var
  R: Double;
begin
  Move(W, R, SizeOf(R));
  JoinBits := R;
end;

function lisa_IsNan(X: Double): Boolean;
var
  W: lisa_DWords;
begin
  SplitBits(X, W);
  lisa_IsNan := ((W.Hi and $7FF00000) = $7FF00000) and
    (((W.Hi and $000FFFFF) <> 0) or (W.Lo <> 0));
end;

function lisa_IsInf(X: Double): Boolean;
var
  W: lisa_DWords;
begin
  SplitBits(X, W);
  lisa_IsInf := ((W.Hi and $7FF00000) = $7FF00000) and
    ((W.Hi and $000FFFFF) = 0) and (W.Lo = 0);
end;

function lisa_IsFinite(X: Double): Boolean;
begin
  lisa_IsFinite := not lisa_IsNan(X) and not lisa_IsInf(X);
end;

function lisa_Nextafter(X: Double; Y: Double): Double;
var
  W: lisa_DWords;
  R: Double;
  Increment: Boolean;
begin
  if lisa_IsNan(X) or lisa_IsNan(Y) then
  begin
    lisa_Nextafter := lisa_NaN;
    Exit;
  end;
  if X = Y then
  begin
    lisa_Nextafter := Y;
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
    lisa_Nextafter := JoinBits(W);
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
  lisa_Nextafter := R;
end;

function SmallestSubnormal: Double;
var
  W: lisa_DWords;
begin
  W.Lo := 1;
  W.Hi := 0;
  SmallestSubnormal := JoinBits(W);
end;

function lisa_Ulp(X: Double): Double;
var
  W: lisa_DWords;
  ExpField: LongInt;
begin
  if lisa_IsNan(X) then
  begin
    lisa_Ulp := lisa_NaN;
    Exit;
  end;
  if lisa_IsInf(X) then
  begin
    lisa_Ulp := lisa_PosInf;
    Exit;
  end;
  if X = 0.0 then
  begin
    lisa_Ulp := SmallestSubnormal;
    Exit;
  end;
  SplitBits(X, W);
  ExpField := LongInt((W.Hi shr 20) and $7FF);
  if ExpField = 0 then
  begin
    lisa_Ulp := SmallestSubnormal;
    Exit;
  end;
  W.Lo := 0;
  W.Hi := LongWord((ExpField - 52) shl 20);
  lisa_Ulp := JoinBits(W);
end;

function lisa_Fabs(X: Double): Double;
begin
  if X < 0.0 then
    lisa_Fabs := -X
  else
    lisa_Fabs := X;
end;

function lisa_Trunc(X: Double): Double;
var
  R: Double;
begin
  R := X - Frac(X);
  lisa_Trunc := R;
end;

function lisa_Floor(X: Double): Double;
var
  R: Double;
begin
  R := X - Frac(X);
  if (X < 0.0) and (Frac(X) <> 0.0) then
    R := R - 1.0;
  lisa_Floor := R;
end;

function lisa_Ceil(X: Double): Double;
var
  R: Double;
begin
  R := X - Frac(X);
  if (X > 0.0) and (Frac(X) <> 0.0) then
    R := R + 1.0;
  lisa_Ceil := R;
end;

function lisa_Copysign(X: Double; Y: Double): Double;
var
  R: Double;
begin
  if Y < 0.0 then
    R := -lisa_Fabs(X)
  else
    R := lisa_Fabs(X);
  lisa_Copysign := R;
end;

function lisa_IsClose(A: Double; B: Double;
  RelTol: Double; AbsTol: Double): Boolean;
var
  Diff, Limit, Scale: Double;
begin
  if A = B then
  begin
    lisa_IsClose := True;
    Exit;
  end;
  Diff := lisa_Fabs(A - B);
  if lisa_Fabs(A) > lisa_Fabs(B) then
    Scale := lisa_Fabs(A)
  else
    Scale := lisa_Fabs(B);
  Limit := RelTol * Scale;
  if AbsTol > Limit then
    Limit := AbsTol;
  lisa_IsClose := Diff <= Limit;
end;

function lisa_Degrees(X: Double): Double;
begin
  lisa_Degrees := X * (180.0 / Pi);
end;

function lisa_Radians(X: Double): Double;
begin
  lisa_Radians := X * (Pi / 180.0);
end;

function lisa_Sqrt(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  if X < 0.0 then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Sqrt := 0.0;
  end
  else
    lisa_Sqrt := Sqrt(X);
end;

function lisa_Exp(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  if X > 709.0 then
    lisa_Exp := lisa_PosInf
  else if X < -745.0 then
    lisa_Exp := 0.0
  else
    lisa_Exp := Exp(X);
end;

function lisa_Exp2(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  lisa_Exp2 := lisa_Exp(X * 0.6931471805599453);
end;

function lisa_Expm1(X: Double): Double;
var
  Term, Res: Double;
  N: Integer;
begin
  lisa_LastError := lisa_MErrNone;
  if lisa_Fabs(X) >= 0.5 then
  begin
    lisa_Expm1 := lisa_Exp(X) - 1.0;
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
    if lisa_Fabs(Term) < lisa_Fabs(Res) * 1.0E-18 then
      Break;
  end;
  lisa_Expm1 := Res;
end;

function lisa_Log(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  if X < 0.0 then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Log := 0.0;
  end
  else if X = 0.0 then
    lisa_Log := lisa_NegInf
  else
    lisa_Log := Ln(X);
end;

function lisa_Log2(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  if X < 0.0 then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Log2 := 0.0;
  end
  else if X = 0.0 then
    lisa_Log2 := lisa_NegInf
  else
    lisa_Log2 := Ln(X) / 0.6931471805599453;
end;

function lisa_Log10(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  if X < 0.0 then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Log10 := 0.0;
  end
  else if X = 0.0 then
    lisa_Log10 := lisa_NegInf
  else
    lisa_Log10 := Ln(X) / 2.302585092994046;
end;

function lisa_LogBase(X: Double; Base: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  if (X <= 0.0) or (Base <= 0.0) or (Base = 1.0) then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_LogBase := 0.0;
  end
  else
    lisa_LogBase := Ln(X) / Ln(Base);
end;

function lisa_Log1p(X: Double): Double;
var
  U: Double;
begin
  lisa_LastError := lisa_MErrNone;
  if X < -1.0 then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Log1p := 0.0;
    Exit;
  end;
  if X = -1.0 then
  begin
    lisa_Log1p := lisa_NegInf;
    Exit;
  end;
  U := 1.0 + X;
  if U = 1.0 then
    lisa_Log1p := X
  else
    lisa_Log1p := Ln(U) * (X / (U - 1.0));
end;

function IsIntegralValue(X: Double): Boolean;
begin
  IsIntegralValue := lisa_Trunc(X) = X;
end;

function lisa_Pow(X: Double; Y: Double): Double;
var
  R: Double;
  N, I: Integer;
begin
  lisa_LastError := lisa_MErrNone;
  if Y = 0.0 then
  begin
    lisa_Pow := 1.0;
    Exit;
  end;
  if X = 1.0 then
  begin
    lisa_Pow := 1.0;
    Exit;
  end;
  if IsIntegralValue(Y) and (lisa_Fabs(Y) <= 1000.0) then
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
        lisa_LastError := lisa_MErrDomain;
        lisa_Pow := 0.0;
        Exit;
      end;
      for I := 1 to -N do
        R := R * X;
      R := 1.0 / R;
    end;
    lisa_Pow := R;
    Exit;
  end;
  if X < 0.0 then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Pow := 0.0;
    Exit;
  end;
  if X = 0.0 then
  begin
    if Y < 0.0 then
    begin
      lisa_LastError := lisa_MErrDomain;
      lisa_Pow := 0.0;
    end
    else
      lisa_Pow := 0.0;
    Exit;
  end;
  lisa_Pow := lisa_Exp(Y * Ln(X));
end;

function lisa_Sin(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  lisa_Sin := Sin(X);
end;

function lisa_Cos(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  lisa_Cos := Cos(X);
end;

function lisa_Tan(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  lisa_Tan := Sin(X) / Cos(X);
end;

function lisa_Asin(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  if (X < -1.0) or (X > 1.0) then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Asin := 0.0;
  end
  else
    lisa_Asin := ArcTan(X / Sqrt(1.0 - X * X));
end;

function lisa_Acos(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  if (X < -1.0) or (X > 1.0) then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Acos := 0.0;
  end
  else
    lisa_Acos := Pi / 2.0 - ArcTan(X / Sqrt(1.0 - X * X));
end;

function lisa_Atan(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  lisa_Atan := ArcTan(X);
end;

function lisa_Atan2(Y: Double; X: Double): Double;
var
  R: Double;
begin
  lisa_LastError := lisa_MErrNone;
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
  lisa_Atan2 := R;
end;

function lisa_Sinh(X: Double): Double;
var
  E: Double;
begin
  lisa_LastError := lisa_MErrNone;
  E := lisa_Exp(lisa_Fabs(X));
  if X >= 0.0 then
    lisa_Sinh := (E - 1.0 / E) / 2.0
  else
    lisa_Sinh := -(E - 1.0 / E) / 2.0;
end;

function lisa_Cosh(X: Double): Double;
var
  E: Double;
begin
  lisa_LastError := lisa_MErrNone;
  E := lisa_Exp(lisa_Fabs(X));
  lisa_Cosh := (E + 1.0 / E) / 2.0;
end;

function lisa_Tanh(X: Double): Double;
var
  E2, R: Double;
begin
  lisa_LastError := lisa_MErrNone;
  if X >= 0.0 then
  begin
    if X > 20.0 then
      R := 1.0
    else
    begin
      E2 := lisa_Exp(-2.0 * X);
      R := (1.0 - E2) / (1.0 + E2);
    end;
  end
  else
  begin
    if X < -20.0 then
      R := -1.0
    else
    begin
      E2 := lisa_Exp(2.0 * X);
      R := (E2 - 1.0) / (E2 + 1.0);
    end;
  end;
  lisa_Tanh := R;
end;

function lisa_Asinh(X: Double): Double;
var
  Ax, R: Double;
begin
  lisa_LastError := lisa_MErrNone;
  Ax := lisa_Fabs(X);
  if Ax > 1.0E150 then
    R := Ln(2.0 * Ax)
  else
    R := Ln(Ax + Sqrt(Ax * Ax + 1.0));
  if X < 0.0 then
    R := -R;
  lisa_Asinh := R;
end;

function lisa_Acosh(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  if X < 1.0 then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Acosh := 0.0;
  end
  else
    lisa_Acosh := Ln(X + Sqrt((X - 1.0) * (X + 1.0)));
end;

function lisa_Atanh(X: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  if (X <= -1.0) or (X >= 1.0) then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Atanh := 0.0;
  end
  else
    lisa_Atanh := 0.5 * Ln((1.0 + X) / (1.0 - X));
end;

function lisa_Hypot(X: Double; Y: Double): Double;
var
  Ax, Ay, Hi, Lo: Double;
begin
  lisa_LastError := lisa_MErrNone;
  Ax := lisa_Fabs(X);
  Ay := lisa_Fabs(Y);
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
    lisa_Hypot := 0.0
  else
  begin
    Lo := Lo / Hi;
    lisa_Hypot := Hi * Sqrt(1.0 + Lo * Lo);
  end;
end;

function lisa_Fmod(X: Double; Y: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  if Y = 0.0 then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Fmod := 0.0;
  end
  else
    lisa_Fmod := X - lisa_Trunc(X / Y) * Y;
end;

function RoundHalfEven(X: Double): Double;
var
  F, Diff, R: Double;
begin
  F := lisa_Floor(X);
  Diff := X - F;
  if Diff > 0.5 then
    R := F + 1.0
  else if Diff < 0.5 then
    R := F
  else if (F - 2.0 * lisa_Floor(F / 2.0)) <> 0.0 then
    R := F + 1.0
  else
    R := F;
  RoundHalfEven := R;
end;

function lisa_Remainder(X: Double; Y: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  if Y = 0.0 then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Remainder := 0.0;
  end
  else
    lisa_Remainder := X - RoundHalfEven(X / Y) * Y;
end;

function lisa_Frexp(X: Double; var Exp: LongInt): Double;
var
  R: Double;
  E: LongInt;
begin
  lisa_LastError := lisa_MErrNone;
  if (X = 0.0) or lisa_IsInf(X) or lisa_IsNan(X) then
  begin
    Exp := 0;
    lisa_Frexp := X;
    Exit;
  end;
  R := X;
  E := 0;
  while lisa_Fabs(R) >= 1.0 do
  begin
    R := R / 2.0;
    Inc(E);
  end;
  while lisa_Fabs(R) < 0.5 do
  begin
    R := R * 2.0;
    Dec(E);
  end;
  Exp := E;
  lisa_Frexp := R;
end;

function lisa_Modf(X: Double; var IntPart: Double): Double;
begin
  lisa_LastError := lisa_MErrNone;
  IntPart := lisa_Trunc(X);
  lisa_Modf := X - IntPart;
end;

function lisa_Ldexp(X: Double; E: LongInt): Double;
var
  R: Double;
  I: LongInt;
begin
  lisa_LastError := lisa_MErrNone;
  R := X;
  if E >= 0 then
  begin
    I := 0;
    while (I < E) and lisa_IsFinite(R) and (R <> 0.0) do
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
  lisa_Ldexp := R;
end;

function lisa_Factorial(N: LongInt): Double;
var
  R: Double;
  I: LongInt;
begin
  lisa_LastError := lisa_MErrNone;
  if N < 0 then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Factorial := 0.0;
    Exit;
  end;
  R := 1.0;
  for I := 2 to N do
    R := R * I;
  lisa_Factorial := R;
end;

function lisa_Comb(N: LongInt; K: LongInt): Double;
var
  R: Double;
  I: LongInt;
begin
  lisa_LastError := lisa_MErrNone;
  if (N < 0) or (K < 0) then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Comb := 0.0;
    Exit;
  end;
  if K > N then
  begin
    lisa_Comb := 0.0;
    Exit;
  end;
  if K > N - K then
    K := N - K;
  R := 1.0;
  for I := 1 to K do
    R := R * (N - K + I) / I;
  lisa_Comb := R;
end;

function lisa_Perm(N: LongInt; K: LongInt): Double;
var
  R: Double;
  I: LongInt;
begin
  lisa_LastError := lisa_MErrNone;
  if (N < 0) or (K < 0) then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Perm := 0.0;
    Exit;
  end;
  if K > N then
  begin
    lisa_Perm := 0.0;
    Exit;
  end;
  R := 1.0;
  for I := 0 to K - 1 do
    R := R * (N - I);
  lisa_Perm := R;
end;

function lisa_Gcd(A: LongInt; B: LongInt): LongInt;
var
  X, Y, T: Int64;
begin
  lisa_LastError := lisa_MErrNone;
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
  lisa_Gcd := LongInt(X);
end;

function lisa_Lcm(A: LongInt; B: LongInt): Double;
var
  G: LongInt;
begin
  lisa_LastError := lisa_MErrNone;
  if (A = 0) or (B = 0) then
  begin
    lisa_Lcm := 0.0;
    Exit;
  end;
  G := lisa_Gcd(A, B);
  lisa_Lcm := lisa_Fabs(A) / G * lisa_Fabs(B);
end;

function lisa_SumBuf(var B: lisa_DBuffer): Double;
var
  S: Double;
  I: Integer;
begin
  S := 0.0;
  for I := 0 to B.Count - 1 do
    S := S + B.Data[I];
  lisa_SumBuf := S;
end;

function lisa_ProdBuf(var B: lisa_DBuffer): Double;
var
  P: Double;
  I: Integer;
begin
  P := 1.0;
  for I := 0 to B.Count - 1 do
    P := P * B.Data[I];
  lisa_ProdBuf := P;
end;

function lisa_FsumBuf(var B: lisa_DBuffer): Double;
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
    if lisa_Fabs(S) >= lisa_Fabs(Y) then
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
  lisa_FsumBuf := S + C;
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

function lisa_Lgamma(X: Double): Double;
var
  Res: Double;
begin
  lisa_LastError := lisa_MErrNone;
  if IsGammaPole(X) then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Lgamma := 0.0;
    Exit;
  end;
  if X < 0.5 then
    Res := Ln(Pi) - Ln(lisa_Fabs(Sin(Pi * X))) - LgammaPos(1.0 - X)
  else
    Res := LgammaPos(X);
  lisa_Lgamma := Res;
end;

function lisa_Gamma(X: Double): Double;
var
  Res: Double;
begin
  lisa_LastError := lisa_MErrNone;
  if IsGammaPole(X) then
  begin
    lisa_LastError := lisa_MErrDomain;
    lisa_Gamma := 0.0;
    Exit;
  end;
  if X < 0.5 then
    Res := Pi / (Sin(Pi * X) * lisa_Gamma(1.0 - X))
  else
    Res := lisa_Exp(LgammaPos(X));
  lisa_Gamma := Res;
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
    if lisa_Fabs(Del) < lisa_Fabs(Sum) * 1.0E-15 then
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
    if lisa_Fabs(D) < 1.0E-300 then
      D := 1.0E-300;
    C := B + An / C;
    if lisa_Fabs(C) < 1.0E-300 then
      C := 1.0E-300;
    D := 1.0 / D;
    Del := D * C;
    H := H * Del;
    if lisa_Fabs(Del - 1.0) < 1.0E-15 then
      Break;
  end;
  Res := Exp(-X + A * Ln(X) - LgammaPos(A)) * H;
  GammaCFQ := Res;
end;

function lisa_Erf(X: Double): Double;
var
  XX, Res: Double;
begin
  lisa_LastError := lisa_MErrNone;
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
  lisa_Erf := Res;
end;

function lisa_Erfc(X: Double): Double;
var
  XX, Res: Double;
begin
  lisa_LastError := lisa_MErrNone;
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
  lisa_Erfc := Res;
end;

end.
