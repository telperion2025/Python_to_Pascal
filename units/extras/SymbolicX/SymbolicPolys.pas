unit SymbolicPolys;

{ SymbolicPolys - polynomials and fractions of the expressions of SymbolicX:
  Expand, Factor, Cancel, Together, Apart, Collect, the greatest common
  divisor and division, after sympy.polys and sympy.core.function (sympy
  1.14.0, BSD licence, LICENSE-sympy.txt; units/extras).

    SymbolicPolys.Factor(ParseExpr('x**4 - 1'))
      (x - 1)*(x + 1)*(x**2 + 1)
    SymbolicPolys.Apart(ParseExpr('1/(x**2 - 1)'), X)
      -1/(2*(x + 1)) + 1/(2*(x - 1))

  What is no symbol but stands like one, such as sin(x), sqrt(x) or pi, is a
  variable of the polynomial too (a generator), as in sympy.

  Below the expressions is TPoly: polynomials in up to 12 variables with
  whole coefficients of any size, their greatest common divisor by
  remainder sequences and their factors over the whole numbers (Zassenhaus
  with Hensel lifting for one variable, Kronecker's substitution for more).

  Differences: factors are looked for over the whole numbers only (no
  extension=...). Factors of a large polynomial in three variables or more
  can take half a minute; what would take much longer raises EPolyLimit. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, BigNum, Fractions, SymbolicX;

const
  MAX_GENS = 12;

type
  { more variables or higher powers than TPoly can hold, or a search that
    would take too long }
  EPolyLimit = class(ESymbolicError);
  { an expression that is no polynomial in the symbol }
  EPolyError = class(ESymbolicError);

  { the exponents of the variables, 16 bits each, the first in the highest
    bits: comparing the numbers is comparing the exponents }
  TMono = array[0..MAX_GENS div 4 - 1] of UInt64;

  { the terms, highest monomial first; no coefficient is 0 }
  TPoly = record
    Mons: array of TMono;
    Coeffs: array of TBigNum;
  end;
  TPolyArray = array of TPoly;

  TPolyFactor = record
    Poly: TPoly;
    Count: Integer;
  end;
  TPolyFactors = array of TPolyFactor;

  { the variables of the polynomials of some expressions }
  TGenerator = record
    { Base**(Tail/Root) }
    Base, Tail: TExpr;
    Root: Int64;
    { the expression itself }
    Expr: TExpr;
    { the generator to the power of RelPower is RelPoly: sqrt(2)**2 = 2. 0
      when there is no such rule }
    RelPower: Integer;
    RelPoly: TPoly;
  end;
  TPolyRing = record
    Gens: array of TGenerator;
    { exp(x + y) is taken apart: put it together again }
    JoinExp: Boolean;
  end;

  TExprFactor = record
    Expr: TExpr;
    Count: Integer;
  end;
  TExprFactors = array of TExprFactor;

{ ---- for everyone ---- }

{ expand(): products and powers of sums are multiplied out }
function Expand(const F: TExpr): TExpr;
{ expand_mul(): only products of sums, on the top }
function ExpandMul(const F: TExpr): TExpr;
{ expand_log(): log(x*y) is log(x) + log(y), where it is certain, or always
  with Force }
function ExpandLog(const F: TExpr; Force: Boolean = False): TExpr;
{ expand_trig(): sin(x + y) is sin(x)*cos(y) + sin(y)*cos(x) }
function ExpandTrig(const F: TExpr): TExpr;
{ into factors over the whole numbers; also fractions }
function Factor(const F: TExpr): TExpr;
{ factor_list(): the number in front and the factors with their powers }
function FactorList(const F: TExpr; out Coeff: TExpr): TExprFactors;
{ one fraction in lowest terms, multiplied out }
function Cancel(const F: TExpr): TExpr;
{ one fraction, not multiplied out }
function Together(const F: TExpr): TExpr;
{ partial fractions in X }
function Apart(const F, X: TExpr): TExpr;
{ the terms with the same power of X together }
function Collect(const F, X: TExpr): TExpr;
{ numerator and denominator of Together }
function Numerator(const F: TExpr): TExpr;
function Denominator(const F: TExpr): TExpr;
{ gcd(), lcm() }
function PolyGcd(const F, G: TExpr): TExpr;
function PolyLcm(const F, G: TExpr): TExpr;
{ div(F, G, X): F = Q*G + R with a lower power of X in R }
procedure PolyDiv(const F, G, X: TExpr; out Q, R: TExpr);
{ Poly(F, X).all_coeffs() from the lowest power on: the element 2 belongs to
  X**2. EPolyError when F is no polynomial in X }
function Coefficients(const F, X: TExpr): TExprArray;
function TryCoefficients(const F, X: TExpr; out C: TExprArray): Boolean;
{ the highest power of X, -1 for 0 }
function Degree(const F, X: TExpr): Integer;
{ the polynomial with these coefficients }
function FromCoefficients(const C: TExprArray; const X: TExpr): TExpr;
{ the prime factors of a whole number, in order }
function FactorInteger(const V: TBigNum): TExprFactors;

{ ---- for the units of this directory ---- }

{ the generators that all of the expressions need }
function MakeRing(const List: array of TExpr): TPolyRing;
{ F as Num/Den, in lowest terms and with a positive leading coefficient below }
procedure ToFraction(const F: TExpr; const Ring: TPolyRing; out Num,
  Den: TPoly);
function FromPoly(const P: TPoly; const Ring: TPolyRing): TExpr;
{ with the rules of the generators }
function Reduce(const P: TPoly; const Ring: TPolyRing): TPoly;
{ whether F is 0 as a fraction of its generators: certain when True }
function IsZeroFraction(const F: TExpr): Boolean;

{ gcd_terms: the terms as one product, with what all of them have in common
  taken out; over one denominator with OneFraction. Without Clear numbers
  stay below the line in x/2 + 1 }
function GcdTerms(const Args: TExprArray; Clear: Boolean = True;
  OneFraction: Boolean = True): TExpr;
{ primitive(): what goes into every term of the sum F, and the sum without it.
  var, not out: Rest may be F }
function SumContent(const F: TExpr; var Rest: TExpr): TFraction;
{ Num/Den in lowest terms }
procedure LowestTerms(var Num, Den: TPoly);

function PolyIsZero(const P: TPoly): Boolean;
function PolyIsOne(const P: TPoly): Boolean;
function PolyFromBig(const V: TBigNum): TPoly;
function PolyFromInt(V: Int64): TPoly;
{ the variable number Index }
function PolyVar(Index: Integer): TPoly;
function PolyAdd(const A, B: TPoly): TPoly;
function PolySub(const A, B: TPoly): TPoly;
function PolyNeg(const A: TPoly): TPoly;
function PolyMul(const A, B: TPoly): TPoly;
function PolyPow(const A: TPoly; N: Integer): TPoly;
{ A/B when that leaves no rest }
function PolyDivides(const A, B: TPoly; out Q: TPoly): Boolean;
function PolyGcdOf(const A, B: TPoly): TPoly;
function PolyDegree(const P: TPoly; V: Integer): Integer;
{ the factors of P that cannot be taken apart, without the number }
function FactorPoly(const P: TPoly): TPolyFactors;

{ polynomials in one symbol with expressions as coefficients, lowest first;
  the empty array is 0 }
function UTrim(const A: TExprArray): TExprArray;
function UAdd(const A, B: TExprArray): TExprArray;
function USub(const A, B: TExprArray): TExprArray;
function UMul(const A, B: TExprArray): TExprArray;
function UScale(const A: TExprArray; const C: TExpr): TExprArray;
function UDiff(const A: TExprArray): TExprArray;
procedure UDivMod(const A, B: TExprArray; out Q, R: TExprArray);
{ the greatest common divisor, with 1 in front }
function UGcd(const A, B: TExprArray): TExprArray;
{ S*A + T*B = G }
procedure UExtGcd(const A, B: TExprArray; out S, T, G: TExprArray);
{ a coefficient in lowest terms: 0 is 0 }
function Normal(const F: TExpr): TExpr;

implementation

uses
  Math;

const
  { a monomial has no exponent above this }
  MAX_EXPONENT = 30000;

{ ---- monomials ---- }

function MonoExp(const M: TMono; V: Integer): Integer; inline;
begin
  Result := (M[V shr 2] shr (48 - 16 * (V and 3))) and $FFFF;
end;

procedure MonoSet(var M: TMono; V, Value: Integer);
var
  S: Integer;
begin
  if Value > MAX_EXPONENT then
    raise EPolyLimit.Create('the power is too high for a polynomial');
  S := 48 - 16 * (V and 3);
  M[V shr 2] := (M[V shr 2] and not (UInt64($FFFF) shl S)) or
    (UInt64(Value) shl S);
end;

function MonoCompare(const A, B: TMono): Integer; inline;
var
  K: Integer;
begin
  for K := 0 to High(A) do
    if A[K] <> B[K] then
      if A[K] > B[K] then
        Exit(1)
      else
        Exit(-1);
  Result := 0;
end;

function MonoMul(const A, B: TMono): TMono; inline;
var
  K: Integer;
begin
  { each exponent is below 2**15, so that nothing is carried over }
  for K := 0 to High(A) do
  begin
    Result[K] := A[K] + B[K];
    if Result[K] and UInt64($8000800080008000) <> 0 then
      raise EPolyLimit.Create('the power is too high for a polynomial');
  end;
end;

{ A/B, if no exponent becomes negative }
function MonoDiv(const A, B: TMono; out Q: TMono): Boolean;
var
  V, D: Integer;
begin
  for V := 0 to High(A) do
    Q[V] := 0;
  for V := 0 to MAX_GENS - 1 do
  begin
    D := MonoExp(A, V) - MonoExp(B, V);
    if D < 0 then
      Exit(False);
    if D > 0 then
      MonoSet(Q, V, D);
  end;
  Result := True;
end;

function MonoIsOne(const M: TMono): Boolean; inline;
var
  K: Integer;
begin
  for K := 0 to High(M) do
    if M[K] <> 0 then
      Exit(False);
  Result := True;
end;

{ ---- TPoly ---- }

function PolyIsZero(const P: TPoly): Boolean;
begin
  Result := Length(P.Mons) = 0;
end;

function BigIsOne(const V: TBigNum): Boolean; inline;
begin
  Result := (Length(V.Limbs) = 1) and (V.Limbs[0] = 1) and not V.Negative;
end;

function PolyIsConst(const P: TPoly): Boolean;
begin
  Result := (Length(P.Mons) = 0) or
    ((Length(P.Mons) = 1) and MonoIsOne(P.Mons[0]));
end;

function PolyIsOne(const P: TPoly): Boolean;
begin
  Result := (Length(P.Mons) = 1) and MonoIsOne(P.Mons[0]) and
    BigIsOne(P.Coeffs[0]);
end;

function PolyFromBig(const V: TBigNum): TPoly;
begin
  Result := Default(TPoly);
  if BigNum.BigIsZero(V) then
    Exit;
  SetLength(Result.Mons, 1);
  SetLength(Result.Coeffs, 1);
  FillChar(Result.Mons[0], SizeOf(TMono), 0);
  Result.Coeffs[0] := V;
end;

function PolyFromInt(V: Int64): TPoly;
begin
  Result := PolyFromBig(BigNum.BigFromInt64(V));
end;

function PolyVar(Index: Integer): TPoly;
begin
  Result := PolyFromInt(1);
  MonoSet(Result.Mons[0], Index, 1);
end;

{ A + Sign*B }
function PolyCombine(const A, B: TPoly; Negate: Boolean): TPoly;
var
  I, J, K, C: Integer;
  S: TBigNum;
begin
  Result := Default(TPoly);
  SetLength(Result.Mons, Length(A.Mons) + Length(B.Mons));
  SetLength(Result.Coeffs, Length(Result.Mons));
  I := 0;
  J := 0;
  K := 0;
  while (I < Length(A.Mons)) or (J < Length(B.Mons)) do
  begin
    if I = Length(A.Mons) then
      C := -1
    else if J = Length(B.Mons) then
      C := 1
    else
      C := MonoCompare(A.Mons[I], B.Mons[J]);
    if C > 0 then
    begin
      Result.Mons[K] := A.Mons[I];
      Result.Coeffs[K] := A.Coeffs[I];
      Inc(I);
      Inc(K);
    end
    else if C < 0 then
    begin
      Result.Mons[K] := B.Mons[J];
      if Negate then
        Result.Coeffs[K] := BigNum.BigNeg(B.Coeffs[J])
      else
        Result.Coeffs[K] := B.Coeffs[J];
      Inc(J);
      Inc(K);
    end
    else
    begin
      if Negate then
        S := BigNum.BigSub(A.Coeffs[I], B.Coeffs[J])
      else
        S := BigNum.BigAdd(A.Coeffs[I], B.Coeffs[J]);
      if not BigNum.BigIsZero(S) then
      begin
        Result.Mons[K] := A.Mons[I];
        Result.Coeffs[K] := S;
        Inc(K);
      end;
      Inc(I);
      Inc(J);
    end;
  end;
  SetLength(Result.Mons, K);
  SetLength(Result.Coeffs, K);
end;

function PolyAdd(const A, B: TPoly): TPoly;
begin
  Result := PolyCombine(A, B, False);
end;

function PolySub(const A, B: TPoly): TPoly;
begin
  Result := PolyCombine(A, B, True);
end;

function PolyNeg(const A: TPoly): TPoly;
var
  K: Integer;
begin
  Result.Mons := A.Mons;
  Result.Coeffs := Copy(A.Coeffs);
  for K := 0 to High(Result.Coeffs) do
    Result.Coeffs[K] := BigNum.BigNeg(Result.Coeffs[K]);
end;

{ A times one term }
function PolyMulTerm(const A: TPoly; const M: TMono; const C: TBigNum):
  TPoly;
var
  K: Integer;
begin
  Result := Default(TPoly);
  if BigNum.BigIsZero(C) then
    Exit;
  SetLength(Result.Mons, Length(A.Mons));
  SetLength(Result.Coeffs, Length(A.Mons));
  for K := 0 to High(A.Mons) do
  begin
    Result.Mons[K] := MonoMul(A.Mons[K], M);
    if BigIsOne(C) then
      Result.Coeffs[K] := A.Coeffs[K]
    else
      Result.Coeffs[K] := BigNum.BigMul(A.Coeffs[K], C);
  end;
end;

function PolyMul(const A, B: TPoly): TPoly;

  { the terms First to Last of A times B: halves are added, so that each term
    is moved only a few times }
  function Part(First, Last: Integer): TPoly;
  var
    Mid: Integer;
    L, R: TPoly;
  begin
    if First = Last then
      Exit(PolyMulTerm(B, A.Mons[First], A.Coeffs[First]));
    Mid := (First + Last) div 2;
    L := Part(First, Mid);
    R := Part(Mid + 1, Last);
    Result := PolyAdd(L, R);
  end;

begin
  if (Length(A.Mons) = 0) or (Length(B.Mons) = 0) then
    Exit(Default(TPoly));
  if Length(A.Mons) > Length(B.Mons) then
    Exit(PolyMul(B, A));
  Result := Part(0, High(A.Mons));
end;

function PolyPow(const A: TPoly; N: Integer): TPoly;
var
  B: TPoly;
begin
  Result := PolyFromInt(1);
  B := A;
  while N > 0 do
  begin
    if Odd(N) then
      Result := PolyMul(Result, B);
    N := N shr 1;
    if N > 0 then
      B := PolyMul(B, B);
  end;
end;

function PolyDivides(const A, B: TPoly; out Q: TPoly): Boolean;
var
  R, T, W: TPoly;
  M: TMono;
  C, Rest: TBigNum;
  Count: Integer;
begin
  Q := Default(TPoly);
  if PolyIsZero(B) then
    raise EPolyError.Create('division by zero');
  W := Default(TPoly);
  R := A;
  Count := 0;
  while not PolyIsZero(R) do
  begin
    if not MonoDiv(R.Mons[0], B.Mons[0], M) then
      Exit(False);
    BigNum.BigFloorDivMod(R.Coeffs[0], B.Coeffs[0], C, Rest);
    if not BigNum.BigIsZero(Rest) then
      Exit(False);
    if Count = Length(W.Mons) then
    begin
      SetLength(W.Mons, 2 * Count + 4);
      SetLength(W.Coeffs, 2 * Count + 4);
    end;
    W.Mons[Count] := M;
    W.Coeffs[Count] := C;
    Inc(Count);
    T := PolyMulTerm(B, M, C);
    R := PolySub(R, T);
  end;
  SetLength(W.Mons, Count);
  SetLength(W.Coeffs, Count);
  Q := W;
  Result := True;
end;

{ A/B when it is known that there is no rest }
function PolyQuo(const A, B: TPoly): TPoly;
begin
  if PolyIsOne(B) then
    Exit(A);
  if not PolyDivides(A, B, Result) then
    raise EPolyError.Create('the division leaves a rest');
end;

{ the greatest common divisor of the coefficients }
function IntContent(const P: TPoly): TBigNum;
var
  K: Integer;
begin
  Result := BigNum.BigZero;
  for K := High(P.Coeffs) downto 0 do
  begin
    Result := BigNum.BigGCD(Result, P.Coeffs[K]);
    if BigIsOne(Result) then
      Exit;
  end;
end;

function PolyDivInt(const P: TPoly; const D: TBigNum): TPoly;
var
  K: Integer;
  R: TBigNum;
begin
  if BigIsOne(D) then
    Exit(P);
  Result.Mons := P.Mons;
  Result.Coeffs := nil;
  SetLength(Result.Coeffs, Length(P.Coeffs));
  for K := 0 to High(P.Coeffs) do
    BigNum.BigFloorDivMod(P.Coeffs[K], D, Result.Coeffs[K], R);
end;

function PolyDegree(const P: TPoly; V: Integer): Integer;
var
  K: Integer;
begin
  if PolyIsZero(P) then
    Exit(-1);
  Result := 0;
  for K := 0 to High(P.Mons) do
    Result := Math.Max(Result, MonoExp(P.Mons[K], V));
end;

{ the coefficients of the powers of the variable V, lowest first }
function CoeffsIn(const P: TPoly; V: Integer): TPolyArray;
var
  K, D: Integer;
  Counts: array of Integer;
begin
  Result := nil;
  SetLength(Result, PolyDegree(P, V) + 1);
  Counts := nil;
  SetLength(Counts, Length(Result));
  for K := 0 to High(P.Mons) do
    Inc(Counts[MonoExp(P.Mons[K], V)]);
  for K := 0 to High(Counts) do
  begin
    SetLength(Result[K].Mons, Counts[K]);
    SetLength(Result[K].Coeffs, Counts[K]);
    Counts[K] := 0;
  end;
  for K := 0 to High(P.Mons) do
  begin
    D := MonoExp(P.Mons[K], V);
    Result[D].Mons[Counts[D]] := P.Mons[K];
    MonoSet(Result[D].Mons[Counts[D]], V, 0);
    Result[D].Coeffs[Counts[D]] := P.Coeffs[K];
    Inc(Counts[D]);
  end;
end;

function FromCoeffsIn(const C: TPolyArray; V: Integer): TPoly;
var
  K: Integer;
  M: TMono;
  T: TPoly;
begin
  Result := Default(TPoly);
  for K := 0 to High(C) do
    if not PolyIsZero(C[K]) then
    begin
      FillChar(M, SizeOf(M), 0);
      MonoSet(M, V, K);
      T := PolyMulTerm(C[K], M, BigNum.BigFromInt64(1));
      Result := PolyAdd(Result, T);
    end;
end;

function PolyDerivative(const P: TPoly; V: Integer): TPoly;
var
  K, D, Count: Integer;
begin
  Result := Default(TPoly);
  SetLength(Result.Mons, Length(P.Mons));
  SetLength(Result.Coeffs, Length(P.Mons));
  Count := 0;
  for K := 0 to High(P.Mons) do
  begin
    D := MonoExp(P.Mons[K], V);
    if D = 0 then
      Continue;
    Result.Mons[Count] := P.Mons[K];
    MonoSet(Result.Mons[Count], V, D - 1);
    Result.Coeffs[Count] := BigNum.BigMul(P.Coeffs[K],
      BigNum.BigFromInt64(D));
    Inc(Count);
  end;
  SetLength(Result.Mons, Count);
  SetLength(Result.Coeffs, Count);
end;

{ ---- arithmetic modulo a prime below 2**31 ---- }

type
  { lowest coefficient first, no zeros at the top }
  TModPoly = array of UInt64;
  TModPolys = array of TModPoly;

procedure MTrim(var A: TModPoly);
var
  L: Integer;
begin
  L := Length(A);
  while (L > 0) and (A[L - 1] = 0) do
    Dec(L);
  SetLength(A, L);
end;

function MPowInt(B, E, P: UInt64): UInt64;
begin
  Result := 1;
  B := B mod P;
  while E > 0 do
  begin
    if Odd(E) then
      Result := Result * B mod P;
    B := B * B mod P;
    E := E shr 1;
  end;
end;

function MInverse(A, P: UInt64): UInt64;
begin
  Result := MPowInt(A, P - 2, P);
end;

function MMul(const A, B: TModPoly; P: UInt64): TModPoly;
var
  I, J: Integer;
begin
  Result := nil;
  if (Length(A) = 0) or (Length(B) = 0) then
    Exit;
  SetLength(Result, Length(A) + Length(B) - 1);
  for I := 0 to High(A) do
    if A[I] <> 0 then
      for J := 0 to High(B) do
        Result[I + J] := (Result[I + J] + A[I] * B[J]) mod P;
  MTrim(Result);
end;

function MSub(const A, B: TModPoly; P: UInt64): TModPoly;
var
  K: Integer;
begin
  Result := nil;
  SetLength(Result, Math.Max(Length(A), Length(B)));
  for K := 0 to High(Result) do
  begin
    if K < Length(A) then
      Result[K] := A[K];
    if K < Length(B) then
      Result[K] := (Result[K] + P - B[K]) mod P;
  end;
  MTrim(Result);
end;

procedure MDivMod(const A, B: TModPoly; P: UInt64; out Q, R: TModPoly);
var
  I, J: Integer;
  Inv, C: UInt64;
  W: TModPoly;
begin
  W := Copy(A);
  Q := nil;
  if Length(A) >= Length(B) then
    SetLength(Q, Length(A) - Length(B) + 1);
  Inv := MInverse(B[High(B)], P);
  for I := High(Q) downto 0 do
  begin
    C := W[I + High(B)] * Inv mod P;
    Q[I] := C;
    if C <> 0 then
      for J := 0 to High(B) do
        W[I + J] := (W[I + J] + (P - C) * B[J]) mod P;
  end;
  MTrim(W);
  R := W;
end;

function MMonic(const A: TModPoly; P: UInt64): TModPoly;
var
  K: Integer;
  Inv: UInt64;
begin
  Result := Copy(A);
  if Length(A) = 0 then
    Exit;
  Inv := MInverse(A[High(A)], P);
  for K := 0 to High(Result) do
    Result[K] := Result[K] * Inv mod P;
end;

function MGcd(const A, B: TModPoly; P: UInt64): TModPoly;
var
  X, Y, Q, R: TModPoly;
begin
  X := Copy(A);
  Y := Copy(B);
  while Length(Y) > 0 do
  begin
    MDivMod(X, Y, P, Q, R);
    X := Y;
    Y := R;
  end;
  Result := MMonic(X, P);
end;

{ S*A + T*B = 1 for A and B without common factor }
procedure MExtGcd(const A, B: TModPoly; P: UInt64; out S, T: TModPoly);
var
  R0, R1, S0, S1, T0, T1, Q, R, W: TModPoly;
  Inv: UInt64;
  K: Integer;
begin
  R0 := Copy(A);
  R1 := Copy(B);
  S0 := TModPoly.Create(1);
  S1 := nil;
  T0 := nil;
  T1 := TModPoly.Create(1);
  while Length(R1) > 0 do
  begin
    MDivMod(R0, R1, P, Q, R);
    R0 := R1;
    R1 := R;
    W := MSub(S0, MMul(Q, S1, P), P);
    S0 := S1;
    S1 := W;
    W := MSub(T0, MMul(Q, T1, P), P);
    T0 := T1;
    T1 := W;
  end;
  Inv := MInverse(R0[0], P);
  for K := 0 to High(S0) do
    S0[K] := S0[K] * Inv mod P;
  for K := 0 to High(T0) do
    T0[K] := T0[K] * Inv mod P;
  S := S0;
  T := T0;
end;

{ A**E modulo F }
function MPowMod(const A: TModPoly; E: TBigNum; const F: TModPoly;
  P: UInt64): TModPoly;
var
  B, Q, R: TModPoly;
  K, Bits: Integer;
begin
  Result := TModPoly.Create(1);
  MDivMod(A, F, P, Q, B);
  Bits := BigNum.BigBitLength(E);
  for K := 0 to Bits - 1 do
  begin
    if (E.Limbs[K shr 5] shr (K and 31)) and 1 <> 0 then
    begin
      MDivMod(MMul(Result, B, P), F, P, Q, R);
      Result := R;
    end;
    if K < Bits - 1 then
    begin
      MDivMod(MMul(B, B, P), F, P, Q, R);
      B := R;
    end;
  end;
end;

function BigMod(const V: TBigNum; P: UInt64): UInt64;
var
  K: Integer;
begin
  Result := 0;
  for K := High(V.Limbs) downto 0 do
    Result := ((Result shl 32) or V.Limbs[K]) mod P;
  if V.Negative and (Result <> 0) then
    Result := P - Result;
end;

{ ---- the greatest common divisor ---- }

const
  { to see whether two polynomials have a common divisor at all }
  TEST_PRIME = 2147483629;

{ a polynomial in V, the others replaced by numbers }
function MEvaluate(const P: TPoly; V: Integer): TModPoly;
const
  POINTS: array[0..MAX_GENS - 1] of UInt64 = (1234577, 7654321, 193939,
    99194853, 91193, 6700417, 28657, 514229, 433494437, 39916801, 479001599,
    87178291);
var
  K, U, E: Integer;
  C: UInt64;
begin
  Result := nil;
  SetLength(Result, PolyDegree(P, V) + 1);
  for K := 0 to High(P.Mons) do
  begin
    C := BigMod(P.Coeffs[K], TEST_PRIME);
    for U := 0 to MAX_GENS - 1 do
      if U <> V then
      begin
        E := MonoExp(P.Mons[K], U);
        if E > 0 then
          C := C * MPowInt(POINTS[U], E, TEST_PRIME) mod TEST_PRIME;
      end;
    E := MonoExp(P.Mons[K], V);
    Result[E] := (Result[E] + C) mod TEST_PRIME;
  end;
end;

{ the content of P in V: the common divisor of its coefficients }
function ContentIn(const P: TPoly; V: Integer): TPoly;
var
  C: TPolyArray;
  K, J: Integer;
  T: TPoly;
begin
  C := CoeffsIn(P, V);
  { the short ones first }
  for K := 1 to High(C) do
  begin
    T := C[K];
    J := K - 1;
    while (J >= 0) and (Length(C[J].Mons) > Length(T.Mons)) do
    begin
      C[J + 1] := C[J];
      Dec(J);
    end;
    C[J + 1] := T;
  end;
  Result := Default(TPoly);
  for K := 0 to High(C) do
    if not PolyIsZero(C[K]) then
    begin
      Result := PolyGcdOf(Result, C[K]);
      if PolyIsOne(Result) then
        Exit;
    end;
end;

{ the rest of A divided by B in V, after A was multiplied so that no
  fractions come up }
function PseudoRest(const A, B: TPoly; V: Integer): TPoly;
var
  R, LB, LR, T, Below: TPoly;
  CB, CR: TPolyArray;
  D, DR: Integer;
  M: TMono;
begin
  CB := CoeffsIn(B, V);
  D := High(CB);
  LB := CB[D];
  CB[D] := Default(TPoly);
  Below := FromCoeffsIn(CB, V);
  R := A;
  repeat
    DR := PolyDegree(R, V);
    if DR < D then
      Break;
    CR := CoeffsIn(R, V);
    LR := CR[DR];
    CR[DR] := Default(TPoly);
    { LB*(R without its highest term) - LR*V**(DR - D)*(B without its) }
    R := PolyMul(FromCoeffsIn(CR, V), LB);
    FillChar(M, SizeOf(M), 0);
    MonoSet(M, V, DR - D);
    T := PolyMul(PolyMulTerm(Below, M, BigNum.BigFromInt64(1)), LR);
    R := PolySub(R, T);
  until False;
  Result := R;
end;

function PositiveLead(const P: TPoly): TPoly;
begin
  if not PolyIsZero(P) and P.Coeffs[0].Negative then
    Result := PolyNeg(P)
  else
    Result := P;
end;

{ the common divisor of a single term and a polynomial }
function MonoGcd(const M, P: TPoly): TPoly;
var
  K, V: Integer;
  R: TMono;
begin
  R := M.Mons[0];
  for K := 0 to High(P.Mons) do
    for V := 0 to MAX_GENS - 1 do
      if MonoExp(R, V) > MonoExp(P.Mons[K], V) then
        MonoSet(R, V, MonoExp(P.Mons[K], V));
  Result := PolyFromBig(BigNum.BigGCD(M.Coeffs[0], IntContent(P)));
  Result.Mons[0] := R;
end;

function PolyGcdOf(const A, B: TPoly): TPoly;
var
  X, Y, CX, CY, C, R, Q: TPoly;
  V, K, DX, DY: Integer;
  GX, GY: TBigNum;
  MX, MY: TModPoly;
begin
  if PolyIsZero(A) then
    Exit(PositiveLead(B));
  if PolyIsZero(B) then
    Exit(PositiveLead(A));
  if Length(A.Mons) = 1 then
    Exit(MonoGcd(A, B));
  if Length(B.Mons) = 1 then
    Exit(MonoGcd(B, A));
  { one often divides the other }
  if (Length(A.Mons) >= Length(B.Mons)) and PolyDivides(A, B, Q) then
    Exit(PositiveLead(B));
  GX := IntContent(A);
  GY := IntContent(B);
  X := PolyDivInt(A, GX);
  Y := PolyDivInt(B, GY);
  GX := BigNum.BigGCD(GX, GY);
  { a variable that only one of them has is not in the divisor }
  for K := 0 to MAX_GENS - 1 do
  begin
    DX := PolyDegree(X, K);
    DY := PolyDegree(Y, K);
    if (DX > 0) and (DY <= 0) then
      Exit(PolyMul(PolyFromBig(GX), PolyGcdOf(ContentIn(X, K), Y)));
    if (DY > 0) and (DX <= 0) then
      Exit(PolyMul(PolyFromBig(GX), PolyGcdOf(X, ContentIn(Y, K))));
  end;
  { the main variable: the one with the lowest powers }
  V := -1;
  for K := 0 to MAX_GENS - 1 do
  begin
    DX := Math.Min(PolyDegree(X, K), PolyDegree(Y, K));
    if (DX > 0) and ((V < 0) or (DX < Math.Min(PolyDegree(X, V),
      PolyDegree(Y, V)))) then
      V := K;
  end;
  CX := ContentIn(X, V);
  CY := ContentIn(Y, V);
  C := PolyMul(PolyFromBig(GX), PolyGcdOf(CX, CY));
  X := PolyQuo(X, CX);
  Y := PolyQuo(Y, CY);
  { with numbers for the other variables, modulo a prime: a divisor there is
    at least as large as the real one, if the highest powers remain }
  MX := MEvaluate(X, V);
  MY := MEvaluate(Y, V);
  if (MX[High(MX)] <> 0) and (MY[High(MY)] <> 0) and
    (Length(MGcd(MX, MY, TEST_PRIME)) = 1) then
    Exit(C);
  if PolyDegree(X, V) < PolyDegree(Y, V) then
  begin
    R := X;
    X := Y;
    Y := R;
  end;
  repeat
    R := PseudoRest(X, Y, V);
    if PolyIsZero(R) then
      Break;
    if PolyDegree(R, V) = 0 then
      Exit(C);
    X := Y;
    { without its content the numbers stay small }
    R := PolyDivInt(R, IntContent(R));
    Y := PolyQuo(R, ContentIn(R, V));
  until False;
  Result := PositiveLead(PolyMul(C, Y));
end;

{ the square root of P, if it is a square }
function PolySqrt(const P: TPoly; out S: TPoly): Boolean;
var
  R, T, Twice, U: TPoly;
  M, Q: TMono;
  V, E: Integer;
  C, Rest: TBigNum;
begin
  S := Default(TPoly);
  if PolyIsZero(P) then
    Exit(True);
  Result := False;
  if P.Coeffs[0].Negative then
    Exit;
  C := BigNum.BigISqrt(P.Coeffs[0]);
  if not BigNum.BigEqual(BigNum.BigMul(C, C), P.Coeffs[0]) then
    Exit;
  FillChar(M, SizeOf(M), 0);
  for V := 0 to MAX_GENS - 1 do
  begin
    E := MonoExp(P.Mons[0], V);
    if Odd(E) then
      Exit;
    MonoSet(M, V, E div 2);
  end;
  T := PolyFromBig(C);
  T.Mons[0] := M;
  R := PolySub(P, PolyMul(T, T));
  S := T;
  { the next term from the highest one that is left }
  while not PolyIsZero(R) do
  begin
    Twice := PolyAdd(S, S);
    if not MonoDiv(R.Mons[0], Twice.Mons[0], Q) or
      (MonoCompare(Q, S.Mons[High(S.Mons)]) >= 0) then
      Exit;
    BigNum.BigFloorDivMod(R.Coeffs[0], Twice.Coeffs[0], C, Rest);
    if not BigNum.BigIsZero(Rest) then
      Exit;
    T := PolyFromBig(C);
    T.Mons[0] := Q;
    U := PolyMul(T, PolyAdd(Twice, T));
    R := PolySub(R, U);
    S := PolyAdd(S, T);
  end;
  Result := True;
end;

{ ---- factors of polynomials in one variable ---- }

type
  { lowest coefficient first }
  TBigPoly = array of TBigNum;
  TBigPolys = array of TBigPoly;

procedure BTrim(var A: TBigPoly);
var
  L: Integer;
begin
  L := Length(A);
  while (L > 0) and BigNum.BigIsZero(A[L - 1]) do
    Dec(L);
  SetLength(A, L);
end;

{ V modulo M, from 0 to M - 1 }
function BigRem(const V, M: TBigNum): TBigNum;
var
  Q: TBigNum;
begin
  BigNum.BigFloorDivMod(V, M, Q, Result);
end;

function BMulMod(const A, B: TBigPoly; const M: TBigNum): TBigPoly;
var
  I, J: Integer;
begin
  Result := nil;
  if (Length(A) = 0) or (Length(B) = 0) then
    Exit;
  SetLength(Result, Length(A) + Length(B) - 1);
  for I := 0 to High(A) do
    if not BigNum.BigIsZero(A[I]) then
      for J := 0 to High(B) do
        Result[I + J] := BigNum.BigAdd(Result[I + J],
          BigNum.BigMul(A[I], B[J]));
  for I := 0 to High(Result) do
    Result[I] := BigRem(Result[I], M);
  BTrim(Result);
end;

{ A + Sign*B modulo M }
function BAddMod(const A, B: TBigPoly; Negate: Boolean; const M: TBigNum):
  TBigPoly;
var
  K: Integer;
begin
  Result := nil;
  SetLength(Result, Math.Max(Length(A), Length(B)));
  for K := 0 to High(Result) do
  begin
    if K < Length(A) then
      Result[K] := A[K];
    if K < Length(B) then
      if Negate then
        Result[K] := BigNum.BigSub(Result[K], B[K])
      else
        Result[K] := BigNum.BigAdd(Result[K], B[K]);
    Result[K] := BigRem(Result[K], M);
  end;
  BTrim(Result);
end;

{ division modulo M by a polynomial with 1 in front }
procedure BDivModMonic(const A, B: TBigPoly; const M: TBigNum;
  out Q, R: TBigPoly);
var
  I, J: Integer;
  C: TBigNum;
  W: TBigPoly;
begin
  W := Copy(A);
  Q := nil;
  if Length(A) >= Length(B) then
    SetLength(Q, Length(A) - Length(B) + 1);
  for I := High(Q) downto 0 do
  begin
    C := BigRem(W[I + High(B)], M);
    Q[I] := C;
    if not BigNum.BigIsZero(C) then
      for J := 0 to High(B) do
        W[I + J] := BigNum.BigSub(W[I + J], BigNum.BigMul(C, B[J]));
  end;
  for I := 0 to High(W) do
    W[I] := BigRem(W[I], M);
  BTrim(W);
  BTrim(Q);
  R := W;
end;

function BigFromMod(const A: TModPoly): TBigPoly;
var
  K: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for K := 0 to High(A) do
    Result[K] := BigNum.BigFromUInt64(A[K]);
end;

function BigToMod(const A: TBigPoly; P: UInt64): TModPoly;
var
  K: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for K := 0 to High(A) do
    Result[K] := BigMod(A[K], P);
  MTrim(Result);
end;

{ the lemma of Hensel: from F = product of the List modulo P (all with 1 in
  front) to the same modulo Modulus, a power of P. Two halves at a time, the power
  doubles with each step }
procedure HenselLift(const F: TBigPoly; const List: TModPolys; P: UInt64;
  const Modulus: TBigNum; var Lifted: TBigPolys);
var
  Half, K: Integer;
  G, H, S, T: TModPoly;
  BG, BH, BS, BT, E, Q, R, W: TBigPoly;
  M: TBigNum;
  Left, Right: TModPolys;
begin
  if Length(List) = 1 then
  begin
    { F itself, with 1 in front }
    W := Copy(F);
    M := BigNum.BigFromInt64(1);
    if not BigIsOne(W[High(W)]) then
    begin
      { the inverse of the leading coefficient, by the method of Newton }
      M := BigNum.BigFromUInt64(MInverse(BigMod(W[High(W)], P), P));
      E := nil;
      K := 0;
      while K < 64 do
      begin
        { X := X*(2 - A*X) }
        R := nil;
        M := BigRem(BigNum.BigMul(M, BigNum.BigSub(BigNum.BigFromInt64(2),
          BigNum.BigMul(W[High(W)], M))), Modulus);
        if BigIsOne(BigRem(BigNum.BigMul(W[High(W)], M), Modulus)) then
          Break;
        Inc(K);
      end;
      for K := 0 to High(W) do
        W[K] := BigRem(BigNum.BigMul(W[K], M), Modulus);
    end;
    SetLength(Lifted, Length(Lifted) + 1);
    Lifted[High(Lifted)] := W;
    Exit;
  end;
  Half := Length(List) div 2;
  Left := Copy(List, 0, Half);
  Right := Copy(List, Half, Length(List) - Half);
  { G has the leading coefficient of F, H has 1 }
  G := TModPoly.Create(BigMod(F[High(F)], P));
  for K := 0 to High(Left) do
    G := MMul(G, Left[K], P);
  H := TModPoly.Create(1);
  for K := 0 to High(Right) do
    H := MMul(H, Right[K], P);
  MExtGcd(G, H, P, S, T);
  BG := BigFromMod(G);
  BH := BigFromMod(H);
  BS := BigFromMod(S);
  BT := BigFromMod(T);
  M := BigNum.BigFromUInt64(P);
  while BigNum.BigCompare(M, Modulus) < 0 do
  begin
    M := BigNum.BigMul(M, M);
    if BigNum.BigCompare(M, Modulus) > 0 then
      M := Modulus;
    { E := F - G*H; G and H take up what is missing }
    E := BAddMod(F, BMulMod(BG, BH, M), True, M);
    BDivModMonic(BMulMod(BS, E, M), BH, M, Q, R);
    W := BAddMod(BAddMod(BG, BMulMod(BT, E, M), False, M),
      BMulMod(Q, BG, M), False, M);
    BH := BAddMod(BH, R, False, M);
    BG := W;
    { and so do S and T, so that S*G + T*H stays 1 }
    E := BAddMod(BMulMod(BS, BG, M), BMulMod(BT, BH, M), False, M);
    E := BAddMod(E, TBigPoly.Create(BigNum.BigFromInt64(1)), True, M);
    BDivModMonic(BMulMod(BS, E, M), BH, M, Q, R);
    BS := BAddMod(BS, R, True, M);
    BT := BAddMod(BAddMod(BT, BMulMod(BT, E, M), True, M),
      BMulMod(Q, BG, M), True, M);
  end;
  HenselLift(BG, Left, P, Modulus, Lifted);
  HenselLift(BH, Right, P, Modulus, Lifted);
end;

var
  { the numbers for the method of Cantor and Zassenhaus: any will do, and the
    same each time are easier to test }
  Seed: UInt64 = 88172645463325252;

{$PUSH}{$OVERFLOWCHECKS OFF}{$RANGECHECKS OFF}
function NextRandom: UInt64;
begin
  Seed := Seed xor (Seed shl 13);
  Seed := Seed xor (Seed shr 7);
  Seed := Seed xor (Seed shl 17);
  Result := Seed shr 33;
end;
{$POP}

{ F is a product of different polynomials of the degree D that cannot be
  taken apart modulo P }
procedure MEqualDegree(const F: TModPoly; D: Integer; P: UInt64;
  var List: TModPolys);
var
  A, G, Q, R: TModPoly;
  E: TBigNum;
  K: Integer;
begin
  if High(F) = D then
  begin
    SetLength(List, Length(List) + 1);
    List[High(List)] := MMonic(F, P);
    Exit;
  end;
  { (P**D - 1)/2 }
  E := BigNum.BigShr(BigNum.BigPow(BigNum.BigFromUInt64(P), D), 1);
  repeat
    A := nil;
    SetLength(A, High(F));
    for K := 0 to High(A) do
      A[K] := NextRandom mod P;
    MTrim(A);
    if Length(A) < 2 then
      Continue;
    G := MPowMod(A, E, F, P);
    G := MGcd(F, MSub(G, TModPoly.Create(1), P), P);
  until (Length(G) > 1) and (Length(G) < Length(F));
  MDivMod(F, G, P, Q, R);
  MEqualDegree(G, D, P, List);
  MEqualDegree(Q, D, P, List);
end;

{ the factors of F modulo P; F has 1 in front and no factor twice }
function MFactor(const F: TModPoly; P: UInt64): TModPolys;
var
  W, H, G, Q, R, X: TModPoly;
  D: Integer;
begin
  Result := nil;
  W := F;
  X := TModPoly.Create(0, 1);
  H := X;
  D := 0;
  while 2 * (D + 1) <= High(W) do
  begin
    Inc(D);
    H := MPowMod(H, BigNum.BigFromUInt64(P), W, P);
    { all factors of the degree D }
    G := MGcd(W, MSub(H, X, P), P);
    if Length(G) > 1 then
    begin
      MEqualDegree(G, D, P, Result);
      MDivMod(W, G, P, Q, R);
      W := Q;
      MDivMod(H, W, P, Q, R);
      H := R;
    end;
  end;
  if Length(W) > 1 then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := MMonic(W, P);
  end;
end;

function BigPolyToPoly(const A: TBigPoly; V: Integer): TPoly;
var
  K, Count: Integer;
begin
  Result := Default(TPoly);
  SetLength(Result.Mons, Length(A));
  SetLength(Result.Coeffs, Length(A));
  Count := 0;
  for K := High(A) downto 0 do
    if not BigNum.BigIsZero(A[K]) then
    begin
      FillChar(Result.Mons[Count], SizeOf(TMono), 0);
      MonoSet(Result.Mons[Count], V, K);
      Result.Coeffs[Count] := A[K];
      Inc(Count);
    end;
  SetLength(Result.Mons, Count);
  SetLength(Result.Coeffs, Count);
end;

const
  MAX_TRIES = 300000;

{ F in one variable, V, without a factor twice, with content 1 and a positive
  number in front }
function FactorOneVar(const F: TPoly; V: Integer): TPolyArray;
var
  A, W: TBigPoly;
  D, K, J, Good, Size, Tries: Integer;
  P, BestP: UInt64;
  M, DM, Q, R: TModPoly;
  List, Best: TModPolys;
  Bound, Norm, Modulus, Half, Lead, C, Rest: TBigNum;
  Lifted: TBigPolys;
  Pick: array of Integer;
  T, G, Left: TPoly;
  Found: Boolean;

  procedure Put(const X: TPoly);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := X;
  end;

  function IsPrime(N: UInt64): Boolean;
  var
    I: UInt64;
  begin
    I := 3;
    while I * I <= N do
    begin
      if N mod I = 0 then
        Exit(False);
      Inc(I, 2);
    end;
    Result := True;
  end;

begin
  Result := nil;
  D := PolyDegree(F, V);
  if D <= 1 then
  begin
    Put(F);
    Exit;
  end;
  A := nil;
  SetLength(A, D + 1);
  for K := 0 to High(F.Mons) do
    A[MonoExp(F.Mons[K], V)] := F.Coeffs[K];
  { the prime that leaves the fewest factors }
  P := 11;
  Good := 0;
  Best := nil;
  BestP := 0;
  repeat
    Inc(P, 2);
    if not IsPrime(P) or (BigMod(A[D], P) = 0) then
      Continue;
    M := BigToMod(A, P);
    DM := nil;
    SetLength(DM, D);
    for K := 1 to D do
      DM[K - 1] := M[K] * UInt64(K) mod P;
    MTrim(DM);
    if (Length(DM) = 0) or (Length(MGcd(M, DM, P)) > 1) then
      Continue;
    List := MFactor(MMonic(M, P), P);
    Inc(Good);
    if (Best = nil) or (Length(List) < Length(Best)) then
    begin
      Best := List;
      BestP := P;
    end;
    if Length(Best) = 1 then
    begin
      Put(F);
      Exit;
    end;
  until Good = 5;
  { no coefficient of a factor is larger (Mignotte) }
  Norm := BigNum.BigZero;
  for K := 0 to D do
    Norm := BigNum.BigAdd(Norm, BigNum.BigMul(A[K], A[K]));
  Bound := BigNum.BigAdd(BigNum.BigISqrt(Norm), BigNum.BigFromInt64(1));
  Bound := BigNum.BigShl(BigNum.BigMul(Bound, A[D]), D + 1);
  Modulus := BigNum.BigFromUInt64(BestP);
  while BigNum.BigCompare(Modulus, Bound) <= 0 do
    Modulus := BigNum.BigMul(Modulus, BigNum.BigFromUInt64(BestP));
  Half := BigNum.BigShr(Modulus, 1);
  Lifted := nil;
  HenselLift(A, Best, BestP, Modulus, Lifted);
  { which of them belong together }
  Left := F;
  Size := 1;
  Tries := 0;
  while 2 * Size <= Length(Lifted) do
  begin
    Pick := nil;
    SetLength(Pick, Size);
    for K := 0 to Size - 1 do
      Pick[K] := K;
    Found := False;
    repeat
      Inc(Tries);
      if Tries > MAX_TRIES then
        raise EPolyLimit.Create('the factors would take too long to find');
      Lead := Left.Coeffs[0];
      { the lowest coefficient alone rules most of them out }
      C := Lead;
      for K := 0 to Size - 1 do
        C := BigRem(BigNum.BigMul(C, Lifted[Pick[K]][0]), Modulus);
      if BigNum.BigCompare(C, Half) > 0 then
        C := BigNum.BigSub(C, Modulus);
      Found := False;
      if MonoIsOne(Left.Mons[High(Left.Mons)]) and
        not BigNum.BigIsZero(C) then
      begin
        BigNum.BigFloorDivMod(BigNum.BigMul(Lead,
          Left.Coeffs[High(Left.Coeffs)]), C, Norm, Rest);
        Found := BigNum.BigIsZero(Rest);
      end
      else
        Found := not MonoIsOne(Left.Mons[High(Left.Mons)]);
      if Found then
      begin
        W := TBigPoly.Create(BigRem(Lead, Modulus));
        for K := 0 to Size - 1 do
          W := BMulMod(W, Lifted[Pick[K]], Modulus);
        for K := 0 to High(W) do
          if BigNum.BigCompare(W[K], Half) > 0 then
            W[K] := BigNum.BigSub(W[K], Modulus);
        T := BigPolyToPoly(W, V);
        T := PositiveLead(PolyDivInt(T, IntContent(T)));
        Found := PolyDivides(Left, T, G);
        if Found then
        begin
          Put(T);
          Left := G;
          { those are used up }
          for K := Size - 1 downto 0 do
          begin
            for J := Pick[K] to High(Lifted) - 1 do
              Lifted[J] := Lifted[J + 1];
            SetLength(Lifted, Length(Lifted) - 1);
          end;
          Break;
        end;
      end;
      { the next choice }
      K := Size - 1;
      while (K >= 0) and (Pick[K] = Length(Lifted) - Size + K) do
        Dec(K);
      if K < 0 then
        Break;
      Inc(Pick[K]);
      for J := K + 1 to Size - 1 do
        Pick[J] := Pick[J - 1] + 1;
    until False;
    if not Found then
      Inc(Size);
  end;
  if not PolyIsConst(Left) then
    Put(Left);
end;

{ ---- factors in more variables ---- }

function FactorSquareFree(const F: TPoly): TPolyArray; forward;

procedure PutPoly(var List: TPolyArray; const P: TPoly);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := P;
end;

{ every variable X(k) becomes a power of the first one, so far apart that no
  two monomials meet; the factors of that polynomial belong together in
  groups (Kronecker) }
function FactorKronecker(const F: TPoly; const Vars: array of Integer):
  TPolyArray;
var
  Steps: array of Int64;
  Image, Left, T, Q: TPoly;
  List: TPolyFactors;
  Parts: TPolyArray;
  K, J, Size, Tries: Integer;
  E: Int64;
  Pick: array of Integer;
  Found: Boolean;

  function ToImage(const P: TPoly): TPoly;
  var
    I, L: Integer;
    Terms: TPoly;
    M: TMono;
    S: Int64;
  begin
    Result := Default(TPoly);
    for I := 0 to High(P.Mons) do
    begin
      S := 0;
      for L := 0 to High(Vars) do
        S := S + Steps[L] * MonoExp(P.Mons[I], Vars[L]);
      FillChar(M, SizeOf(M), 0);
      MonoSet(M, Vars[0], S);
      Terms := PolyFromBig(P.Coeffs[I]);
      Terms.Mons[0] := M;
      Result := PolyAdd(Result, Terms);
    end;
  end;

  function FromImage(const P: TPoly): TPoly;
  var
    I, L: Integer;
    Terms: TPoly;
    M: TMono;
    S: Int64;
  begin
    Result := Default(TPoly);
    for I := 0 to High(P.Mons) do
    begin
      S := MonoExp(P.Mons[I], Vars[0]);
      FillChar(M, SizeOf(M), 0);
      for L := High(Vars) downto 0 do
      begin
        MonoSet(M, Vars[L], S div Steps[L]);
        S := S mod Steps[L];
      end;
      Terms := PolyFromBig(P.Coeffs[I]);
      Terms.Mons[0] := M;
      Result := PolyAdd(Result, Terms);
    end;
  end;

begin
  Result := nil;
  Steps := nil;
  SetLength(Steps, Length(Vars));
  E := 1;
  for K := 0 to High(Vars) do
  begin
    Steps[K] := E;
    E := E * (PolyDegree(F, Vars[K]) + 1);
    if E > 2000 then
      raise EPolyLimit.Create('too many variables and powers to factor');
  end;
  Image := ToImage(F);
  { the image can have factors twice }
  List := FactorPoly(Image);
  Parts := nil;
  for K := 0 to High(List) do
    for J := 1 to List[K].Count do
      PutPoly(Parts, List[K].Poly);
  Left := F;
  Size := 1;
  Tries := 0;
  while 2 * Size <= Length(Parts) do
  begin
    Pick := nil;
    SetLength(Pick, Size);
    for K := 0 to Size - 1 do
      Pick[K] := K;
    Found := False;
    repeat
      Inc(Tries);
      if Tries > 20000 then
        raise EPolyLimit.Create('the factors would take too long to find');
      T := Parts[Pick[0]];
      for K := 1 to Size - 1 do
        T := PolyMul(T, Parts[Pick[K]]);
      T := PositiveLead(FromImage(T));
      Found := not PolyIsConst(T) and PolyDivides(Left, T, Q) and
        not PolyIsConst(Q);
      if Found then
      begin
        PutPoly(Result, T);
        Left := Q;
        for K := Size - 1 downto 0 do
        begin
          for J := Pick[K] to High(Parts) - 1 do
            Parts[J] := Parts[J + 1];
          SetLength(Parts, Length(Parts) - 1);
        end;
        Break;
      end;
      K := Size - 1;
      while (K >= 0) and (Pick[K] = Length(Parts) - Size + K) do
        Dec(K);
      if K < 0 then
        Break;
      Inc(Pick[K]);
      for J := K + 1 to Size - 1 do
        Pick[J] := Pick[J - 1] + 1;
    until False;
    if not Found then
      Inc(Size);
  end;
  PutPoly(Result, PositiveLead(Left));
end;

{ when all terms have the same degree, one variable can be 1 }
function IsHomogeneous(const F: TPoly; out Total: Integer): Boolean;
var
  K, V, S: Integer;
begin
  Total := -1;
  for K := 0 to High(F.Mons) do
  begin
    S := 0;
    for V := 0 to MAX_GENS - 1 do
      Inc(S, MonoExp(F.Mons[K], V));
    if Total < 0 then
      Total := S
    else if S <> Total then
      Exit(False);
  end;
  Result := True;
end;

{ F with the whole number N for the variable V }
function PutNumber(const F: TPoly; V: Integer; N: Int64): TPoly;
var
  C: TPolyArray;
  K: Integer;
begin
  C := CoeffsIn(F, V);
  Result := Default(TPoly);
  for K := High(C) downto 0 do
    Result := PolyAdd(PolyMul(Result, PolyFromInt(N)), C[K]);
end;

{ a variable becomes 1, or comes back so that all degrees are the same }
function SetOne(const F: TPoly; V: Integer): TPoly;
var
  C: TPolyArray;
  K: Integer;
begin
  C := CoeffsIn(F, V);
  Result := Default(TPoly);
  for K := 0 to High(C) do
    Result := PolyAdd(Result, C[K]);
end;

function Homogenize(const F: TPoly; V: Integer): TPoly;
var
  K, U, Top: Integer;
  Sums: array of Integer;
  T: TPoly;
begin
  Sums := nil;
  SetLength(Sums, Length(F.Mons));
  Top := 0;
  for K := 0 to High(Sums) do
  begin
    for U := 0 to MAX_GENS - 1 do
      Inc(Sums[K], MonoExp(F.Mons[K], U));
    Top := Math.Max(Top, Sums[K]);
  end;
  Result := Default(TPoly);
  for K := 0 to High(Sums) do
  begin
    T := PolyFromBig(F.Coeffs[K]);
    T.Mons[0] := F.Mons[K];
    MonoSet(T.Mons[0], V, Top - Sums[K]);
    Result := PolyAdd(Result, T);
  end;
end;

{ whether numbers for the other variables show that F has no factors: when
  that leaves the power of V as it is and what remains has no factors, one
  factor of F would have to be without V, and there is none (Hilbert).
  False says nothing }
function LooksPrime(const F: TPoly; const Vars: array of Integer;
  V: Integer): Boolean;
var
  Try_, K, D: Integer;
  T: TPoly;
  List: TPolyFactors;
begin
  Result := False;
  D := PolyDegree(F, V);
  for Try_ := 1 to 6 do
  begin
    T := F;
    for K := 0 to High(Vars) do
      if Vars[K] <> V then
        T := PutNumber(T, Vars[K], Try_ + 1 + K * (Try_ mod 3 + 1));
    if PolyDegree(T, V) <> D then
      Continue;
    List := FactorPoly(T);
    if (Length(List) = 1) and (List[0].Count = 1) then
      Exit(True);
  end;
end;

{ F has no factor twice, no content, and a positive number in front }
function FactorSquareFree(const F: TPoly): TPolyArray;
var
  Vars: array of Integer;
  V, K, J, D, Low_, Total: Integer;
  C, Q, S, Disc, T: TPoly;
  P, Sub: TPolyArray;
begin
  Result := nil;
  if PolyIsConst(F) then
    Exit;
  Vars := nil;
  for V := 0 to MAX_GENS - 1 do
    if PolyDegree(F, V) > 0 then
    begin
      SetLength(Vars, Length(Vars) + 1);
      Vars[High(Vars)] := V;
    end;
  if Length(Vars) = 1 then
    Exit(FactorOneVar(F, Vars[0]));
  { factors without one of the variables }
  for K := 0 to High(Vars) do
  begin
    C := ContentIn(F, Vars[K]);
    if not PolyIsConst(C) then
    begin
      Q := PolyQuo(F, C);
      Result := FactorSquareFree(PositiveLead(C));
      Sub := FactorSquareFree(PositiveLead(Q));
      for J := 0 to High(Sub) do
        PutPoly(Result, Sub[J]);
      Exit;
    end;
  end;
  { the variable with the lowest power }
  V := Vars[0];
  for K := 1 to High(Vars) do
    if PolyDegree(F, Vars[K]) < PolyDegree(F, V) then
      V := Vars[K];
  D := PolyDegree(F, V);
  { only one factor could have it }
  if D = 1 then
  begin
    PutPoly(Result, F);
    Exit;
  end;
  if D = 2 then
  begin
    { as a quadratic equation: b*b - 4*a*c must be a square }
    P := CoeffsIn(F, V);
    Disc := PolySub(PolyMul(P[1], P[1]),
      PolyMul(PolyFromInt(4), PolyMul(P[0], P[2])));
    if PolySqrt(Disc, S) then
    begin
      T := PolyMul(PolyMul(PolyFromInt(2), P[2]), PolyVar(V));
      T := PolyAdd(T, PolySub(P[1], S));
      T := PolyQuo(T, ContentIn(T, V));
      T := PositiveLead(PolyDivInt(T, IntContent(T)));
      PutPoly(Result, T);
      PutPoly(Result, PositiveLead(PolyQuo(F, T)));
    end
    else
      PutPoly(Result, F);
    Exit;
  end;
  if IsHomogeneous(F, Total) then
  begin
    T := SetOne(F, V);
    { nothing is lost: V does not divide F }
    Sub := FactorSquareFree(PositiveLead(T));
    for J := 0 to High(Sub) do
      PutPoly(Result, PositiveLead(Homogenize(Sub[J], V)));
    Exit;
  end;
  if LooksPrime(F, Vars, V) then
  begin
    PutPoly(Result, F);
    Exit;
  end;
  { the lowest powers last, where they are multiplied most }
  for K := 0 to High(Vars) - 1 do
    for J := K + 1 to High(Vars) do
      if PolyDegree(F, Vars[J]) > PolyDegree(F, Vars[K]) then
      begin
        Low_ := Vars[J];
        Vars[J] := Vars[K];
        Vars[K] := Low_;
      end;
  Result := FactorKronecker(F, Vars);
end;

function FactorPoly(const P: TPoly): TPolyFactors;
var
  F: TPoly;

  procedure PutAll(const Sub: TPoly; Count: Integer);
  var
    List: TPolyArray;
    K: Integer;
  begin
    if PolyIsConst(Sub) then
      Exit;
    List := FactorSquareFree(PositiveLead(PolyDivInt(Sub,
      IntContent(Sub))));
    for K := 0 to High(List) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Poly := List[K];
      Result[High(Result)].Count := Count;
    end;
  end;

  { by how often the factors are in it (Yun); G has the variable V }
  procedure SquareFree(const G: TPoly);
  var
    V, Count: Integer;
    A, B, C, D, W: TPoly;
  begin
    if PolyIsConst(G) then
      Exit;
    V := 0;
    while PolyDegree(G, V) <= 0 do
      Inc(V);
    A := ContentIn(G, V);
    B := G;
    if not PolyIsConst(A) then
    begin
      SquareFree(A);
      B := PolyQuo(G, A);
    end;
    D := PolyDerivative(B, V);
    A := PolyGcdOf(B, D);
    B := PolyQuo(B, A);
    C := PolyQuo(D, A);
    Count := 1;
    while not PolyIsConst(B) do
    begin
      D := PolySub(C, PolyDerivative(B, V));
      W := PolyGcdOf(B, D);
      PutAll(W, Count);
      B := PolyQuo(B, W);
      C := PolyQuo(D, W);
      Inc(Count);
    end;
  end;

var
  M: TMono;
  K, V: Integer;
  T: TPoly;
begin
  Result := nil;
  if PolyIsConst(P) then
    Exit;
  F := PositiveLead(PolyDivInt(P, IntContent(P)));
  { powers of the variables themselves }
  T := MonoGcd(PolyMulTerm(PolyFromInt(1), F.Mons[0],
    BigNum.BigFromInt64(1)), F);
  M := T.Mons[0];
  for V := 0 to MAX_GENS - 1 do
  begin
    K := MonoExp(M, V);
    if K > 0 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Poly := PolyVar(V);
      Result[High(Result)].Count := K;
    end;
  end;
  if not MonoIsOne(M) then
    F := PolyQuo(F, T);
  SquareFree(F);
end;

{ ---- whole numbers ---- }

{ whether N is a prime, by the test of Miller and Rabin; certain below
  3.3e24, and beyond all reasonable doubt above }
function IsPrimeBig(const N: TBigNum): Boolean;
const
  BASES: array[0..12] of Integer = (2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31,
    37, 41);
var
  K, J, S: Integer;
  D, NM1, X, Two: TBigNum;

  function PowMod(B, E: TBigNum): TBigNum;
  var
    I: Integer;
  begin
    Result := BigNum.BigFromInt64(1);
    for I := 0 to BigNum.BigBitLength(E) - 1 do
    begin
      if (E.Limbs[I shr 5] shr (I and 31)) and 1 <> 0 then
        Result := BigRem(BigNum.BigMul(Result, B), N);
      B := BigRem(BigNum.BigMul(B, B), N);
    end;
  end;

begin
  Two := BigNum.BigFromInt64(2);
  if BigNum.BigCompare(N, Two) < 0 then
    Exit(False);
  for K := 0 to High(BASES) do
  begin
    X := BigNum.BigFromInt64(BASES[K]);
    if BigNum.BigEqual(N, X) then
      Exit(True);
    if BigNum.BigIsZero(BigRem(N, X)) then
      Exit(False);
  end;
  NM1 := BigNum.BigSub(N, BigNum.BigFromInt64(1));
  D := NM1;
  S := 0;
  while not Odd(D.Limbs[0]) do
  begin
    D := BigNum.BigShr(D, 1);
    Inc(S);
  end;
  for K := 0 to High(BASES) do
  begin
    X := PowMod(BigNum.BigFromInt64(BASES[K]), D);
    if BigIsOne(X) or BigNum.BigEqual(X, NM1) then
      Continue;
    Result := False;
    for J := 1 to S - 1 do
    begin
      X := BigRem(BigNum.BigMul(X, X), N);
      if BigNum.BigEqual(X, NM1) then
      begin
        Result := True;
        Break;
      end;
    end;
    if not Result then
      Exit;
  end;
  Result := True;
end;

function FactorInteger(const V: TBigNum): TExprFactors;
var
  M: TBigNum;

  procedure Put(const P: TBigNum; Count: Integer);
  var
    K, J: Integer;
    E: TExpr;
  begin
    E := SymbolicX.Number(P);
    K := 0;
    while (K < Length(Result)) and (BigNum.BigCompare(
      Result[K].Expr.Value.Num, P) < 0) do
      Inc(K);
    if (K < Length(Result)) and (Result[K].Expr = E) then
    begin
      Inc(Result[K].Count, Count);
      Exit;
    end;
    SetLength(Result, Length(Result) + 1);
    for J := High(Result) downto K + 1 do
      Result[J] := Result[J - 1];
    Result[K].Expr := E;
    Result[K].Count := Count;
  end;

  { Pollard's rho }
  procedure Split(const N: TBigNum);
  var
    X, Y, G, C, Q, R: TBigNum;
    Add, Steps: Integer;
  begin
    if BigIsOne(N) then
      Exit;
    if IsPrimeBig(N) then
    begin
      Put(N, 1);
      Exit;
    end;
    { rho does not find the root of a square }
    X := BigNum.BigISqrt(N);
    if BigNum.BigEqual(BigNum.BigMul(X, X), N) then
    begin
      Split(X);
      Split(X);
      Exit;
    end;
    Add := 0;
    Steps := 0;
    repeat
      Inc(Add);
      C := BigNum.BigFromInt64(Add);
      X := BigNum.BigFromInt64(2);
      Y := X;
      repeat
        Inc(Steps);
        if Steps > 3000000 then
          raise EPolyLimit.Create('the number is too hard to factor');
        X := BigRem(BigNum.BigAdd(BigNum.BigMul(X, X), C), N);
        Y := BigRem(BigNum.BigAdd(BigNum.BigMul(Y, Y), C), N);
        Y := BigRem(BigNum.BigAdd(BigNum.BigMul(Y, Y), C), N);
        G := BigNum.BigGCD(BigNum.BigSub(X, Y), N);
      until not BigIsOne(G);
    until not BigNum.BigEqual(G, N);
    BigNum.BigFloorDivMod(N, G, Q, R);
    Split(G);
    Split(Q);
  end;

var
  D: Int64;
  Q, R, B: TBigNum;
begin
  Result := nil;
  if BigNum.BigIsZero(V) then
  begin
    Put(V, 1);
    Exit;
  end;
  M := BigNum.BigAbs(V);
  D := 2;
  while (D < 1000) and not BigIsOne(M) do
  begin
    B := BigNum.BigFromInt64(D);
    repeat
      BigNum.BigFloorDivMod(M, B, Q, R);
      if not BigNum.BigIsZero(R) then
        Break;
      Put(B, 1);
      M := Q;
    until False;
    if D = 2 then
      D := 3
    else
      Inc(D, 2);
  end;
  Split(M);
end;

{ ---- expressions as polynomials ---- }

type
  TGenList = array of TGenerator;

{ sin(x) -> 0, x1 -> 124: the order in which sympy sorts generators }
function GenCompare(const A, B: TExpr): Integer;

  procedure Key(const E: TExpr; out Rank: Integer; out Name: string;
    out Index: Int64);
  var
    P: Integer;
  begin
    Name := E.ToString;
    P := Length(Name);
    while (P > 0) and (Name[P] in ['0'..'9']) do
      Dec(P);
    Index := StrToInt64Def(Copy(Name, P + 1, 18), 0);
    Name := Copy(Name, 1, P);
    Rank := 1000;
    if Length(Name) = 1 then
      case Name[1] of
        'a'..'o': Rank := 301 + Ord(Name[1]) - Ord('a');
        'p'..'w': Rank := 216 + Ord(Name[1]) - Ord('p');
        'x'..'z': Rank := 124 + Ord(Name[1]) - Ord('x');
      end;
  end;

var
  RA, RB: Integer;
  NA, NB: string;
  IA, IB: Int64;
begin
  Key(A, RA, NA, IA);
  Key(B, RB, NB, IB);
  Result := RA - RB;
  if Result = 0 then
    Result := CompareStr(NA, NB);
  if Result = 0 then
    Result := Math.CompareValue(IA, IB);
end;

{ the power of a number as primes: False when the number is too hard }
function SplitBase(const B: TExpr; out Primes: TExprFactors): Boolean;
begin
  Primes := nil;
  Result := False;
  if not B.IsInteger then
    Exit;
  if BigNum.BigBitLength(B.Value.Num) > 64 then
    Exit;
  try
    Primes := FactorInteger(B.Value.Num);
    Result := True;
  except
    on EPolyLimit do ;
  end;
end;

procedure NoteGen(var Gens: TGenList; const Base, Tail: TExpr; Root: Int64);
var
  K: Integer;
begin
  for K := 0 to High(Gens) do
    if (Gens[K].Base = Base) and (Gens[K].Tail = Tail) then
    begin
      Gens[K].Root := Gens[K].Root div BigNum.BigToInt64(BigNum.BigGCD(
        BigNum.BigFromInt64(Gens[K].Root), BigNum.BigFromInt64(Root))) *
        Root;
      Exit;
    end;
  if Length(Gens) >= 200 then
    raise EPolyLimit.Create('too many variables for a polynomial');
  SetLength(Gens, Length(Gens) + 1);
  Gens[High(Gens)].Base := Base;
  Gens[High(Gens)].Tail := Tail;
  Gens[High(Gens)].Root := Root;
end;

{ whether the parts of B are polynomials themselves, and not a generator }
function IsComposite(const B: TExpr): Boolean;
begin
  Result := B.Kind in [ekAdd, ekMul];
end;

{ the denominator of a number as Int64 }
function DenOf(const C: TExpr): Int64;
begin
  if not BigNum.BigTryToInt64(C.Value.Den, Result) or
    (Result > MAX_EXPONENT) then
    raise EPolyLimit.Create('the power is too high for a polynomial');
end;

function PowerOf(const C: TExpr; Root: Int64): Int64;
var
  V: TFraction;
begin
  V := Fractions.FractionMul(C.Value, Fractions.FractionInt(Root));
  if not BigNum.BigTryToInt64(V.Num, Result) or
    (System.Abs(Result) > MAX_EXPONENT) then
    raise EPolyLimit.Create('the power is too high for a polynomial');
end;

{ I is (-1)**(1/2) }
procedure PowerParts(const F: TExpr; out Base, Exponent: TExpr);
begin
  if F.IsConstant('I') then
  begin
    Base := SymbolicX.Whole(-1);
    Exponent := SymbolicX.Rational(1, 2);
  end
  else
    SymbolicX.AsBaseExp(F, Base, Exponent);
end;

procedure CollectGens(const F: TExpr; var Gens: TGenList;
  var JoinExp: Boolean);
var
  K, J: Integer;
  B, X, C, T: TExpr;
  Terms: TExprArray;
  Primes: TExprFactors;
begin
  case F.Kind of
    ekNumber:
      Exit;
    ekAdd, ekMul:
      begin
        for K := 0 to F.ArgCount - 1 do
          CollectGens(F.Arg(K), Gens, JoinExp);
        Exit;
      end;
  end;
  PowerParts(F, B, X);
  if X.IsInteger and IsComposite(B) then
  begin
    CollectGens(B, Gens, JoinExp);
    Exit;
  end;
  Terms := SymbolicX.TermsOf(X);
  if (Length(Terms) > 1) and B.IsConstant('E') then
    JoinExp := True;
  for K := 0 to High(Terms) do
  begin
    SymbolicX.AsCoeffMul(Terms[K], C, T);
    if C.Kind <> ekNumber then
      raise EPolyError.Create(F.ToString + ' is no part of a polynomial');
    if T.IsOne and C.IsInteger and (B.Kind = ekNumber) then
      Continue;
    if T.IsOne and (B.Kind = ekNumber) and SplitBase(B, Primes) and
      not B.Value.Num.Negative then
    begin
      for J := 0 to High(Primes) do
        NoteGen(Gens, Primes[J].Expr, T, DenOf(C));
      Continue;
    end;
    if T.IsOne and IsComposite(B) then
      CollectGens(B, Gens, JoinExp);
    NoteGen(Gens, B, T, DenOf(C));
  end;
end;

function GenIndex(const Ring: TPolyRing; const Base, Tail: TExpr): Integer;
begin
  for Result := 0 to High(Ring.Gens) do
    if (Ring.Gens[Result].Base = Base) and
      (Ring.Gens[Result].Tail = Tail) then
      Exit;
  raise EPolyError.Create(Base.ToString + ' is not among the variables');
end;

{ takes the common divisor out }
procedure Lowest(var Num, Den: TPoly);
var
  G: TPoly;
begin
  if PolyIsZero(Num) then
  begin
    Den := PolyFromInt(1);
    Exit;
  end;
  if not PolyIsOne(Den) then
  begin
    G := PolyGcdOf(Num, Den);
    if not PolyIsOne(G) then
    begin
      Num := PolyQuo(Num, G);
      Den := PolyQuo(Den, G);
    end;
  end;
  if Den.Coeffs[0].Negative then
  begin
    Num := PolyNeg(Num);
    Den := PolyNeg(Den);
  end;
end;

procedure ToFractionRaw(const F: TExpr; const Ring: TPolyRing;
  out Num, Den: TPoly);
var
  K, J, G: Integer;
  E: Int64;
  A, B, D, U, W: TPoly;
  Base, X, C, T: TExpr;
  Terms: TExprArray;
  Primes: TExprFactors;

  { Num/Den times the generator G to the power of E }
  procedure Times(G: Integer; E: Int64);
  var
    M: TPoly;
  begin
    if E = 0 then
      Exit;
    M := PolyFromInt(1);
    MonoSet(M.Mons[0], G, System.Abs(E));
    if E > 0 then
      Num := PolyMul(Num, M)
    else
      Den := PolyMul(Den, M);
  end;

begin
  Num := PolyFromInt(1);
  Den := PolyFromInt(1);
  case F.Kind of
    ekNumber:
      begin
        Num := PolyFromBig(F.Value.Num);
        Den := PolyFromBig(F.Value.Den);
        Exit;
      end;
    ekAdd:
      begin
        Num := Default(TPoly);
        for K := 0 to F.ArgCount - 1 do
        begin
          ToFractionRaw(F.Arg(K), Ring, A, B);
          { over the least common denominator }
          if PolyIsOne(B) and PolyIsOne(Den) then
            Num := PolyAdd(Num, A)
          else
          begin
            D := PolyGcdOf(Den, B);
            U := PolyQuo(B, D);
            W := PolyQuo(Den, D);
            Num := PolyAdd(PolyMul(Num, U), PolyMul(A, W));
            Den := PolyMul(Den, U);
          end;
        end;
        Num := Reduce(Num, Ring);
        Den := Reduce(Den, Ring);
        Lowest(Num, Den);
        Exit;
      end;
    ekMul:
      begin
        for K := 0 to F.ArgCount - 1 do
        begin
          ToFractionRaw(F.Arg(K), Ring, A, B);
          Num := PolyMul(Num, A);
          Den := PolyMul(Den, B);
        end;
        Num := Reduce(Num, Ring);
        Den := Reduce(Den, Ring);
        Lowest(Num, Den);
        Exit;
      end;
  end;
  PowerParts(F, Base, X);
  if X.IsInteger and IsComposite(Base) then
  begin
    E := PowerOf(X, 1);
    ToFractionRaw(Base, Ring, A, B);
    if E < 0 then
    begin
      if PolyIsZero(A) then
        raise EPolyError.Create('division by zero');
      D := A;
      A := B;
      B := D;
      E := -E;
    end;
    if Int64(Length(A.Mons)) * E > 100000 then
      raise EPolyLimit.Create('the power is too high for a polynomial');
    Num := Reduce(PolyPow(A, E), Ring);
    Den := Reduce(PolyPow(B, E), Ring);
    if Den.Coeffs[0].Negative then
      Lowest(Num, Den);
    Exit;
  end;
  Terms := SymbolicX.TermsOf(X);
  for K := 0 to High(Terms) do
  begin
    SymbolicX.AsCoeffMul(Terms[K], C, T);
    if T.IsOne and (Base.Kind = ekNumber) and C.IsInteger then
    begin
      ToFractionRaw(SymbolicX.PowOf(Base, C), Ring, A, B);
      Num := PolyMul(Num, A);
      Den := PolyMul(Den, B);
      Continue;
    end;
    if T.IsOne and (Base.Kind = ekNumber) and SplitBase(Base, Primes) and
      not Base.Value.Num.Negative then
    begin
      for J := 0 to High(Primes) do
      begin
        G := GenIndex(Ring, Primes[J].Expr, T);
        Times(G, PowerOf(C, Ring.Gens[G].Root) * Primes[J].Count);
      end;
      Continue;
    end;
    G := GenIndex(Ring, Base, T);
    Times(G, PowerOf(C, Ring.Gens[G].Root));
  end;
  Num := Reduce(Num, Ring);
  Den := Reduce(Den, Ring);
  Lowest(Num, Den);
end;

procedure ToFraction(const F: TExpr; const Ring: TPolyRing; out Num,
  Den: TPoly);
var
  A, B: TPoly;
begin
  ToFractionRaw(F, Ring, A, B);
  if PolyIsZero(B) then
    raise EPolyError.Create('division by zero');
  Num := A;
  Den := B;
end;

procedure LowestTerms(var Num, Den: TPoly);
begin
  Lowest(Num, Den);
end;

function MakeRing(const List: array of TExpr): TPolyRing;
var
  Gens: TGenList;
  K, J: Integer;
  T: TGenerator;
  A, B: TPoly;
begin
  Result := Default(TPolyRing);
  Gens := nil;
  for K := 0 to High(List) do
    CollectGens(List[K], Gens, Result.JoinExp);
  if Length(Gens) > MAX_GENS then
    raise EPolyLimit.Create('too many variables for a polynomial');
  for K := 0 to High(Gens) do
    Gens[K].Expr := SymbolicX.PowOf(Gens[K].Base, SymbolicX.MulOf(
      [SymbolicX.Rational(1, Gens[K].Root), Gens[K].Tail]));
  for K := 1 to High(Gens) do
  begin
    T := Gens[K];
    J := K - 1;
    while (J >= 0) and (GenCompare(Gens[J].Expr, T.Expr) > 0) do
    begin
      Gens[J + 1] := Gens[J];
      Dec(J);
    end;
    Gens[J + 1] := T;
  end;
  SetLength(Result.Gens, Length(Gens));
  for K := 0 to High(Gens) do
    Result.Gens[K] := Gens[K];
  { sqrt(2)**2 = 2, sqrt(x + 1)**2 = x + 1 }
  for K := 0 to High(Gens) do
    if (Gens[K].Root > 1) and Gens[K].Tail.IsOne and
      (Gens[K].Base.Kind in [ekNumber, ekAdd, ekMul]) then
    begin
      ToFractionRaw(Gens[K].Base, Result, A, B);
      if PolyIsOne(B) then
      begin
        Result.Gens[K].RelPower := Gens[K].Root;
        Result.Gens[K].RelPoly := A;
      end;
    end;
end;

function Reduce(const P: TPoly; const Ring: TPolyRing): TPoly;
var
  K, V, E, L: Integer;
  Done: Boolean;
  C: TPolyArray;
  T, Q: TPoly;
begin
  Result := P;
  repeat
    Done := True;
    for V := 0 to High(Ring.Gens) do
    begin
      L := Ring.Gens[V].RelPower;
      if (L = 0) or (PolyDegree(Result, V) < L) then
        Continue;
      Done := False;
      C := CoeffsIn(Result, V);
      Result := Default(TPoly);
      for K := 0 to High(C) do
      begin
        if PolyIsZero(C[K]) then
          Continue;
        E := K mod L;
        T := C[K];
        if E > 0 then
        begin
          Q := PolyFromInt(1);
          MonoSet(Q.Mons[0], V, E);
          T := PolyMul(T, Q);
        end;
        if K >= L then
          T := PolyMul(T, PolyPow(Ring.Gens[V].RelPoly, K div L));
        Result := PolyAdd(Result, T);
      end;
    end;
  until Done;
end;

function FromPoly(const P: TPoly; const Ring: TPolyRing): TExpr;
var
  Terms, Factors, Exps: TExprArray;
  K, V, E: Integer;
begin
  Terms := nil;
  SetLength(Terms, Length(P.Mons));
  for K := 0 to High(P.Mons) do
  begin
    Factors := nil;
    Exps := nil;
    SymbolicX.AppendExpr(Factors, SymbolicX.Number(P.Coeffs[K]));
    for V := 0 to High(Ring.Gens) do
    begin
      E := MonoExp(P.Mons[K], V);
      if E = 0 then
        Continue;
      if Ring.JoinExp and Ring.Gens[V].Base.IsConstant('E') then
        SymbolicX.AppendExpr(Exps, SymbolicX.MulOf([SymbolicX.Rational(E,
          Ring.Gens[V].Root), Ring.Gens[V].Tail]))
      else if E = 1 then
        SymbolicX.AppendExpr(Factors, Ring.Gens[V].Expr)
      else
        SymbolicX.AppendExpr(Factors, SymbolicX.PowOf(Ring.Gens[V].Base,
          SymbolicX.MulOf([SymbolicX.Rational(E, Ring.Gens[V].Root),
          Ring.Gens[V].Tail])));
    end;
    if Length(Exps) > 0 then
      SymbolicX.AppendExpr(Factors, SymbolicX.Exp(SymbolicX.AddOf(Exps)));
    Terms[K] := SymbolicX.MulOf(Factors);
  end;
  Result := SymbolicX.AddOf(Terms);
end;

{ P/Q as sympy puts it together }
function BuildFraction(const Num, Den: TPoly; const Ring: TPolyRing): TExpr;
var
  P, Q: TExpr;
begin
  P := FromPoly(Num, Ring);
  Q := FromPoly(Den, Ring);
  Result := SymbolicX.MulOf([P, SymbolicX.PowOf(Q, SymbolicX.Whole(-1))]);
end;

function Cancel(const F: TExpr): TExpr;
var
  Ring: TPolyRing;
  Num, Den: TPoly;
begin
  if F.Kind in [ekNumber, ekSymbol, ekConstant] then
    Exit(F);
  Ring := MakeRing([F]);
  ToFraction(F, Ring, Num, Den);
  Result := BuildFraction(Num, Den, Ring);
end;

function IsZeroFraction(const F: TExpr): Boolean;
var
  Ring: TPolyRing;
  Num, Den: TPoly;
begin
  if F.Kind = ekNumber then
    Exit(F.IsZero);
  try
    Ring := MakeRing([F]);
    ToFraction(F, Ring, Num, Den);
    Result := PolyIsZero(Num);
  except
    on ESymbolicError do
      Result := False;
  end;
end;

{ ---- Factor ---- }

function FactorList(const F: TExpr; out Coeff: TExpr): TExprFactors;
var
  Ring: TPolyRing;
  GN, GD: TBigNum;
  Num, Den: TPoly;

  procedure Put(const P: TPoly; Sign: Integer);
  var
    List: TPolyFactors;
    K: Integer;
  begin
    List := FactorPoly(P);
    for K := 0 to High(List) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Expr := FromPoly(List[K].Poly, Ring);
      Result[High(Result)].Count := Sign * List[K].Count;
    end;
  end;

begin
  Result := nil;
  Ring := MakeRing([F]);
  ToFraction(F, Ring, Num, Den);
  if PolyIsZero(Num) then
  begin
    Coeff := SymbolicX.Whole(0);
    Exit;
  end;
  GN := IntContent(Num);
  if Num.Coeffs[0].Negative then
    GN := BigNum.BigNeg(GN);
  GD := IntContent(Den);
  Coeff := SymbolicX.Number(Fractions.FractionBig(GN, GD));
  Put(Num, 1);
  Put(Den, -1);
end;

function Factor(const F: TExpr): TExpr;
var
  List: TExprFactors;
  Args: TExprArray;
  C: TExpr;
  K: Integer;
begin
  if F.Kind in [ekNumber, ekSymbol, ekConstant] then
    Exit(F);
  List := FactorList(F, C);
  Args := nil;
  for K := 0 to High(List) do
    if List[K].Count = 1 then
      SymbolicX.AppendExpr(Args, List[K].Expr)
    else
      SymbolicX.AppendExpr(Args, SymbolicX.PowOf(List[K].Expr,
        SymbolicX.Whole(List[K].Count)));
  if C.IsZero then
    Exit(C);
  Result := SymbolicX.MulOf(Args);
  if (Result.Kind = ekAdd) and not C.IsOne then
    { 2*(x + 1) stays so, and so does -(x + 1) of sympy: -x - 1 }
    Result := SymbolicX.KeepCoeff(C, Result)
  else
    Result := SymbolicX.MulOf([C, Result]);
end;

{ ---- Expand ---- }

{ the sums of the products of all terms }
function MultiplyOut(const A, B: TExpr): TExpr;
var
  TA, TB, Terms: TExprArray;
  K, J: Integer;
begin
  TA := SymbolicX.TermsOf(A);
  TB := SymbolicX.TermsOf(B);
  if Int64(Length(TA)) * Length(TB) > 5000000 then
    raise EPolyLimit.Create('the product has too many terms');
  Terms := nil;
  SetLength(Terms, Length(TA) * Length(TB));
  for K := 0 to High(TA) do
    for J := 0 to High(TB) do
      Terms[K * Length(TB) + J] := SymbolicX.MulOf([TA[K], TB[J]]);
  Result := SymbolicX.AddOf(Terms);
end;

{ (a + b + c)**N by the multinomial coefficients }
function PowerOfSum(const Base: TExpr; N: Integer): TExpr;
var
  Terms, Outs, Pick: TExprArray;
  Powers: array of TExprArray;
  K, J: Integer;
  Count: Double;

  procedure Go(Index, Left: Integer; const Coeff: TBigNum);
  var
    E: Integer;
    C, R, T: TBigNum;
  begin
    if Index = High(Terms) then
    begin
      Pick[Index] := Powers[Index][Left];
      Pick[Length(Terms)] := SymbolicX.Number(Coeff);
      SymbolicX.AppendExpr(Outs, SymbolicX.MulOf(Pick));
      Exit;
    end;
    C := Coeff;
    for E := 0 to Left do
    begin
      Pick[Index] := Powers[Index][E];
      Go(Index + 1, Left - E, C);
      { the next binomial coefficient }
      if E < Left then
      begin
        T := BigNum.BigMul(C, BigNum.BigFromInt64(Left - E));
        BigNum.BigFloorDivMod(T, BigNum.BigFromInt64(E + 1), C, R);
      end;
    end;
  end;

begin
  Terms := SymbolicX.TermsOf(Base);
  Count := 1;
  for K := 1 to High(Terms) do
    Count := Count * (N + K) / K;
  if Count > 1000000 then
    raise EPolyLimit.Create('the power has too many terms');
  Powers := nil;
  SetLength(Powers, Length(Terms));
  for K := 0 to High(Terms) do
  begin
    SetLength(Powers[K], N + 1);
    for J := 0 to N do
      Powers[K][J] := SymbolicX.PowOf(Terms[K], SymbolicX.Whole(J));
  end;
  Outs := nil;
  Pick := nil;
  SetLength(Pick, Length(Terms) + 1);
  Go(0, N, BigNum.BigFromInt64(1));
  Result := SymbolicX.AddOf(Outs);
end;

function ExpandPower(const F: TExpr): TExpr;
var
  B, X, W, R: TExpr;
  Args, Rest: TExprArray;
  K: Integer;
  N: Int64;
begin
  B := F.Arg(0);
  X := F.Arg(1);
  { x**(a + b) }
  if (X.Kind = ekAdd) and (SymbolicX.IsConstantExpr(B) or
    SymbolicX.IsPositive(B)) then
  begin
    Args := Copy(SymbolicX.TermsOf(X));
    for K := 0 to High(Args) do
      Args[K] := SymbolicX.PowOf(B, Args[K]);
    Exit(SymbolicX.MulOf(Args));
  end;
  if (B.Kind = ekMul) and SymbolicX.IsWhole(X) then
  begin
    Args := Copy(SymbolicX.FactorsOf(B));
    for K := 0 to High(Args) do
      Args[K] := SymbolicX.PowOf(Args[K], X);
    Exit(SymbolicX.MulOf(Args));
  end;
  Result := F;
  if B.Kind = ekMul then
  begin
    { (2*x)**y: what is positive has its own power }
    Args := nil;
    Rest := nil;
    for K := 0 to B.ArgCount - 1 do
      if SymbolicX.IsPositive(B.Arg(K)) then
        SymbolicX.AppendExpr(Args, SymbolicX.PowOf(B.Arg(K), X))
      else if (B.Arg(K).Kind = ekNumber) and
        (B.Arg(K) <> SymbolicX.Whole(-1)) then
      begin
        SymbolicX.AppendExpr(Args, SymbolicX.PowOf(-B.Arg(K), X));
        SymbolicX.AppendExpr(Rest, SymbolicX.Whole(-1));
      end
      else
        SymbolicX.AppendExpr(Rest, B.Arg(K));
    if (Length(Args) = 0) or (Length(Rest) = 0) then
      Exit;
    SymbolicX.AppendExpr(Args, SymbolicX.PowOf(SymbolicX.MulOf(Rest), X));
    Exit(SymbolicX.MulOf(Args));
  end;
  if (B.Kind <> ekAdd) or (X.Kind <> ekNumber) then
    Exit;
  if BigNum.BigSign(X.Value.Num) > 0 then
  begin
    { (x + 1)**(5/2): the whole part }
    if not BigNum.BigTryToInt64(Fractions.FractionFloor(X.Value), N) or
      (N > 1000000) then
      raise EPolyLimit.Create('the power has too many terms');
    if N = 0 then
      Exit;
    Result := PowerOfSum(B, N);
    if not X.IsInteger then
    begin
      R := SymbolicX.PowOf(B, SymbolicX.AddOf([X, SymbolicX.Whole(-N)]));
      Result := MultiplyOut(Result, R);
    end;
  end
  else if Fractions.FractionCompare(X.Value,
    Fractions.FractionInt(-1)) < 0 then
  begin
    W := SymbolicX.PowOf(B, SymbolicX.MulOf([SymbolicX.Whole(-1), X]));
    if W.Kind = ekPow then
      W := ExpandPower(W);
    Result := SymbolicX.PowOf(W, SymbolicX.Whole(-1));
  end;
end;

function ExpandMul(const F: TExpr): TExpr;
var
  Args, Plain, Below: TExprArray;
  K: Integer;
  Sums, B, X, C, R, Bottom: TExpr;
  HasSum: Boolean;
begin
  if F.Kind <> ekMul then
    Exit(F);
  Args := SymbolicX.FactorsOf(F);
  Plain := nil;
  Below := nil;
  Sums := SymbolicX.Whole(1);
  HasSum := False;
  for K := 0 to High(Args) do
  begin
    if Args[K].Kind = ekAdd then
    begin
      Sums := MultiplyOut(Sums, Args[K]);
      HasSum := True;
      Continue;
    end;
    SymbolicX.AsBaseExp(Args[K], B, X);
    SymbolicX.AsCoeffMul(X, C, R);
    { sums below the line are multiplied with each other }
    if (Args[K].Kind = ekPow) and (C.Kind = ekNumber) and
      C.Value.Num.Negative then
      SymbolicX.AppendExpr(Below, SymbolicX.PowOf(B,
        SymbolicX.MulOf([SymbolicX.Whole(-1), X])))
    else
      SymbolicX.AppendExpr(Plain, Args[K]);
  end;
  if Length(Below) > 0 then
  begin
    Bottom := SymbolicX.Whole(1);
    for K := 0 to High(Below) do
      Bottom := MultiplyOut(Bottom, Below[K]);
    SymbolicX.AppendExpr(Plain, SymbolicX.PowOf(Bottom,
      SymbolicX.Whole(-1)));
  end;
  if not HasSum then
    Exit(SymbolicX.MulOf(Plain));
  Result := MultiplyOut(SymbolicX.MulOf(Plain), Sums);
end;

function Expand(const F: TExpr): TExpr;
var
  Args: TExprArray;
  K, Round: Integer;
  Last, X: TExpr;
begin
  if F.ArgCount = 0 then
    Exit(F);
  Args := nil;
  SetLength(Args, F.ArgCount);
  for K := 0 to High(Args) do
    if (F.Kind = ekIntegral) and (K > 0) then
      Args[K] := F.Arg(K)
    else
      Args[K] := Expand(F.Arg(K));
  Result := SymbolicX.Rebuild(F, Args);
  { a product can turn into a power again and the other way round }
  for Round := 1 to 4 do
  begin
    Last := Result;
    case Result.Kind of
      ekMul: Result := ExpandMul(Result);
      ekPow: Result := ExpandPower(Result);
      ekFunction:
        if Result.IsFunction('exp') then
        begin
          X := Result.Arg(0);
          if X.Kind = ekAdd then
          begin
            Args := Copy(SymbolicX.TermsOf(X));
            for K := 0 to High(Args) do
              Args[K] := SymbolicX.Exp(Args[K]);
            Result := SymbolicX.MulOf(Args);
          end;
        end
        else if Result.IsFunction('log') then
          Result := ExpandLog(Result);
      ekAdd:
        begin
          Args := Copy(SymbolicX.TermsOf(Result));
          for K := 0 to High(Args) do
            if Args[K].Kind = ekMul then
              Args[K] := ExpandMul(Args[K])
            else if Args[K].Kind = ekPow then
              Args[K] := ExpandPower(Args[K]);
          Result := SymbolicX.Rebuild(Result, Args);
        end;
    end;
    if Result = Last then
      Break;
  end;
end;

{ ---- logarithms and trigonometric functions ---- }

threadvar
  { for the functions that MapExpr calls }
  ForceLog: Boolean;

function LogRule(const F: TExpr; out R: TExpr): Boolean;
var
  X, B, E: TExpr;
  Outs, Rest, Args: TExprArray;
  K: Integer;
  Root: TBigNum;
begin
  Result := False;
  if not F.IsFunction('log') then
    Exit;
  X := F.Arg(0);
  if (X.Kind = ekNumber) and not X.IsInteger and
    not X.Value.Num.Negative then
  begin
    R := SymbolicX.Log(SymbolicX.Number(X.Value.Num)) -
      SymbolicX.Log(SymbolicX.Number(X.Value.Den));
    Exit(True);
  end;
  if X.IsInteger then
  begin
    { log(8) is 3*log(2): a power of one number }
    for K := BigNum.BigBitLength(X.Value.Num) downto 2 do
    begin
      B := SymbolicX.PowOf(X, SymbolicX.Rational(1, K));
      if B.IsInteger then
      begin
        Root := B.Value.Num;
        if BigNum.BigBitLength(Root) > 1 then
        begin
          R := SymbolicX.MulOf([SymbolicX.Whole(K), SymbolicX.Log(B)]);
          Exit(True);
        end;
      end;
      if K > 64 then
        Break;
    end;
    Exit;
  end;
  if X.Kind = ekMul then
  begin
    Outs := nil;
    Rest := nil;
    Args := SymbolicX.FactorsOf(X);
    for K := 0 to High(Args) do
      if (ForceLog and not SymbolicX.CouldExtractMinus(Args[K])) or
        SymbolicX.IsPositive(Args[K]) then
      begin
        E := SymbolicX.Log(Args[K]);
        if LogRule(E, B) then
          E := B;
        SymbolicX.AppendExpr(Outs, E);
      end
      else if SymbolicX.SignsOf(Args[K]) = [sgNegative] then
      begin
        SymbolicX.AppendExpr(Outs, SymbolicX.Log(-Args[K]));
        SymbolicX.AppendExpr(Rest, SymbolicX.Whole(-1));
      end
      else
        SymbolicX.AppendExpr(Rest, Args[K]);
    if Length(Outs) = 0 then
      Exit;
    SymbolicX.AppendExpr(Outs, SymbolicX.Log(SymbolicX.MulOf(Rest)));
    R := SymbolicX.AddOf(Outs);
    Exit(R <> F);
  end;
  if (X.Kind = ekPow) or X.IsFunction('exp') then
  begin
    SymbolicX.AsBaseExp(X, B, E);
    { the angle of the base stays between -pi and pi }
    if ForceLog or (SymbolicX.IsReal(E) and (SymbolicX.IsPositive(B) or
      ((E.Kind = ekNumber) and (Fractions.FractionCompare(E.Value,
      Fractions.FractionInt(-1)) > 0) and (Fractions.FractionCompare(
      E.Value, Fractions.FractionInt(1)) <= 0)))) then
    begin
      R := SymbolicX.Log(B);
      if LogRule(R, B) then
        R := B;
      R := SymbolicX.MulOf([E, R]);
      Exit(True);
    end;
  end;
end;

function ExpandLog(const F: TExpr; Force: Boolean): TExpr;
begin
  ForceLog := Force;
  Result := ExpandMul(SymbolicX.MapExpr(F, @LogRule));
end;

{ the polynomial of Chebyshev in X, of the first kind (T) or the second }
function Chebyshev(N: Integer; const X: TExpr; First: Boolean): TExpr;
var
  A, B, C: TExpr;
  K: Integer;
begin
  A := SymbolicX.Whole(1);
  B := X;
  if not First then
    B := SymbolicX.Whole(2) * X;
  for K := 2 to N do
  begin
    C := Expand(SymbolicX.Whole(2) * X * B - A);
    A := B;
    B := C;
  end;
  Result := B;
end;

function TrigRule(const F: TExpr; out R: TExpr): Boolean;
var
  X, A, B, C, T: TExpr;
  Hyper: Boolean;
  Name: string;
  N: Integer;
begin
  Result := False;
  if F.Kind <> ekFunction then
    Exit;
  Name := F.Name;
  Hyper := (Name = 'sinh') or (Name = 'cosh') or (Name = 'tanh');
  if not Hyper and (Name <> 'sin') and (Name <> 'cos') and
    (Name <> 'tan') then
    Exit;
  X := F.Arg(0);
  if X.Kind = ekAdd then
  begin
    A := X.Arg(0);
    B := X - A;
  end
  else
  begin
    { 3*x is x and 2*x }
    SymbolicX.AsCoeffMul(X, C, T);
    if not C.IsInteger or C.IsOne or C.IsZero or
      (BigNum.BigBitLength(C.Value.Num) > 6) then
      Exit;
    N := Integer(BigNum.BigToInt64(C.Value.Num));
    if (N > 1) and ((Name = 'sin') or (Name = 'cos')) then
    begin
      A := ExpandTrig(SymbolicX.Sin(T));
      B := ExpandTrig(SymbolicX.Cos(T));
      if Name = 'cos' then
        R := Chebyshev(N, B, True)
      else if Odd(N) then
        R := Chebyshev(N, A, True)
      else
        R := B * Chebyshev(N - 1, A, False);
      if (Name = 'sin') and (N mod 4 in [0, 3]) then
        R := -R;
      R := Expand(R);
      Exit(True);
    end;
    A := T;
    B := SymbolicX.MulOf([C - SymbolicX.Whole(1), T]);
  end;
  Result := True;
  case Name of
    'sin': R := ExpandTrig(SymbolicX.Sin(A)) * ExpandTrig(SymbolicX.Cos(B))
      + ExpandTrig(SymbolicX.Cos(A)) * ExpandTrig(SymbolicX.Sin(B));
    'cos': R := ExpandTrig(SymbolicX.Cos(A)) * ExpandTrig(SymbolicX.Cos(B))
      - ExpandTrig(SymbolicX.Sin(A)) * ExpandTrig(SymbolicX.Sin(B));
    'sinh': R := ExpandTrig(SymbolicX.Sinh(A)) *
      ExpandTrig(SymbolicX.Cosh(B)) + ExpandTrig(SymbolicX.Cosh(A)) *
      ExpandTrig(SymbolicX.Sinh(B));
    'cosh': R := ExpandTrig(SymbolicX.Cosh(A)) *
      ExpandTrig(SymbolicX.Cosh(B)) + ExpandTrig(SymbolicX.Sinh(A)) *
      ExpandTrig(SymbolicX.Sinh(B));
    'tan', 'tanh':
      begin
        A := ExpandTrig(SymbolicX.Func(Name, A));
        B := ExpandTrig(SymbolicX.Func(Name, B));
        if Hyper then
          R := (A + B) / (SymbolicX.Whole(1) + A * B)
        else
          R := (A + B) / (SymbolicX.Whole(1) - A * B);
        if not A.IsFunction(Name) or not B.IsFunction(Name) then
          R := Cancel(R);
        Exit;
      end;
  end;
  R := Expand(R);
end;

function ExpandTrig(const F: TExpr): TExpr;
begin
  Result := SymbolicX.MapExpr(F, @TrigRule);
end;

{ ---- Together ---- }

{ the greatest fraction that goes into both a whole number of times; never
  negative }
function GcdOfFractions(const A, B: TFraction): TFraction;
var
  L, Q, R: TBigNum;
begin
  BigNum.BigFloorDivMod(A.Den, BigNum.BigGCD(A.Den, B.Den), Q, R);
  L := BigNum.BigMul(Q, B.Den);
  Result := Fractions.FractionBig(BigNum.BigGCD(A.Num, B.Num), L);
end;

function SumContent(const F: TExpr; var Rest: TExpr): TFraction;
var
  Args: TExprArray;
  C, R, Inv: TExpr;
  K: Integer;
begin
  Args := SymbolicX.TermsOf(F);
  Result := Fractions.FractionInt(0);
  for K := 0 to High(Args) do
  begin
    SymbolicX.AsCoeffMul(Args[K], C, R);
    if C.Kind <> ekNumber then
      C := SymbolicX.Whole(1);
    Result := GcdOfFractions(Result, C.Value);
  end;
  Inv := SymbolicX.PowOf(SymbolicX.Number(Result), SymbolicX.Whole(-1));
  for K := 0 to High(Args) do
    Args[K] := SymbolicX.MulOf([Inv, Args[K]]);
  Rest := SymbolicX.AddOf(Args);
end;

type
  { a product of powers with whole or symbolic exponents }
  TBelowPart = record
    Base, Exponent: TExpr;
  end;
  TBelow = array of TBelowPart;

{ F as Num over a list of powers }
procedure SplitFraction(const F: TExpr; out Num: TExpr; out Below: TBelow);
var
  Args, Up: TExprArray;
  K: Integer;
  B, X, C, R: TExpr;

  procedure Put(const Base, Exponent: TExpr);
  begin
    SetLength(Below, Length(Below) + 1);
    Below[High(Below)].Base := Base;
    Below[High(Below)].Exponent := Exponent;
  end;

begin
  Below := nil;
  Up := nil;
  Args := SymbolicX.FactorsOf(F);
  for K := 0 to High(Args) do
  begin
    if Args[K].Kind = ekNumber then
    begin
      SymbolicX.AppendExpr(Up, SymbolicX.Number(Args[K].Value.Num));
      if not Args[K].IsInteger then
        Put(SymbolicX.Number(Args[K].Value.Den), SymbolicX.Whole(1));
      Continue;
    end;
    SymbolicX.AsBaseExp(Args[K], B, X);
    SymbolicX.AsCoeffMul(X, C, R);
    if (C.Kind = ekNumber) and C.Value.Num.Negative then
      Put(B, -X)
    else
      SymbolicX.AppendExpr(Up, Args[K]);
  end;
  Num := SymbolicX.MulOf(Up);
end;

type
  { a power with a whole exponent }
  TPowerPart = record
    Base: TExpr;
    Count: Int64;
  end;
  TPowerParts = array of TPowerPart;

  { Term of exprtools: Coeff times the powers, those with a negative Count
    are below the line }
  TTerm = record
    Coeff: TExpr;
    Parts: TPowerParts;
  end;

{ decompose_power: exp(3*x/2) is exp(x/2)**3 }
procedure DecomposePower(const F: TExpr; out Base: TExpr; out Count: Int64);
var
  B, X, C, T: TExpr;
begin
  Base := F;
  Count := 1;
  SymbolicX.AsBaseExp(F, B, X);
  SymbolicX.AsCoeffMul(X, C, T);
  if (C.Kind <> ekNumber) or C.IsOne or
    (BigNum.BigBitLength(C.Value.Num) > 40) then
    Exit;
  Base := SymbolicX.PowOf(B, SymbolicX.MulOf([T, SymbolicX.PowOf(
    SymbolicX.Number(C.Value.Den), SymbolicX.Whole(-1))]));
  Count := BigNum.BigToInt64(C.Value.Num);
end;

{ the place of Base in Parts, -1 when it is not there }
function FindPart(const Parts: TPowerParts; const Base: TExpr): Integer;
var
  K: Integer;
begin
  Result := -1;
  for K := 0 to High(Parts) do
    if Parts[K].Base = Base then
      Exit(K);
end;

procedure AddPart(var Parts: TPowerParts; const Base: TExpr; Count: Int64);
var
  K: Integer;
begin
  K := FindPart(Parts, Base);
  if K < 0 then
  begin
    K := Length(Parts);
    SetLength(Parts, K + 1);
    Parts[K].Base := Base;
    Parts[K].Count := 0;
  end;
  Inc(Parts[K].Count, Count);
end;

function TermOf(const F: TExpr): TTerm;
var
  C, R, B: TExpr;
  Args: TExprArray;
  Content: TBigNum;
  N: Int64;
  K: Integer;
  Q: TFraction;
begin
  SymbolicX.AsCoeffMul(F, C, R);
  Result.Parts := nil;
  Args := nil;
  if not R.IsOne then
    Args := SymbolicX.FactorsOf(R);
  for K := 0 to High(Args) do
  begin
    DecomposePower(Args[K], B, N);
    if B.Kind = ekAdd then
    begin
      Q := SumContent(B, B);
      C := C * SymbolicX.PowOf(SymbolicX.Number(Q), SymbolicX.Whole(N));
    end;
    AddPart(Result.Parts, B, N);
  end;
  Result.Coeff := C;
end;

{ for x/2 + 1, which should not become (x + 2)/2: the number below the line
  goes back into the sum when a term without a fraction comes of it }
procedure ClearNot(var Coeff: TFraction; var Sum: TExpr);
var
  Args: TExprArray;
  A, C, R: TExpr;
  K: Integer;
begin
  if Fractions.FractionIsInteger(Coeff) then
    Exit;
  A := SymbolicPolys.ExpandMul(SymbolicX.PowOf(SymbolicX.Number(Coeff.Den),
    SymbolicX.Whole(-1)) * Sum);
  Args := SymbolicX.TermsOf(A);
  for K := 0 to High(Args) do
  begin
    SymbolicX.AsCoeffMul(Args[K], C, R);
    if C.IsInteger then
    begin
      Sum := A;
      Coeff := Fractions.FractionBig(Coeff.Num, BigNum.BigFromInt64(1));
      Exit;
    end;
  end;
end;

function GcdTerms(const Args: TExprArray; Clear, OneFraction: Boolean): TExpr;
var
  T: array of TTerm;
  Common, Below: TPowerParts;
  Nums, List, Under: TExprArray;
  Coeff: TFraction;
  C: TExpr;
  K, J, M: Integer;
  N: Int64;
begin
  T := nil;
  SetLength(T, Length(Args));
  for K := 0 to High(Args) do
    T[K] := TermOf(Args[K]);
  for K := 0 to High(T) do
    if T[K].Coeff.Kind <> ekNumber then
      Exit(SymbolicX.AddOf(Args));
  { the powers that every term has }
  Common := T[0].Parts;
  Coeff := Fractions.FractionAbs(T[0].Coeff.Value);
  for K := 1 to High(T) do
  begin
    Coeff := GcdOfFractions(Coeff, T[K].Coeff.Value);
    SetLength(Common, Length(Common));
    for J := 0 to High(Common) do
    begin
      M := FindPart(T[K].Parts, Common[J].Base);
      if (M < 0) or ((T[K].Parts[M].Count > 0) <>
        (Common[J].Count > 0)) then
        Common[J].Count := 0
      else if Common[J].Count > 0 then
        Common[J].Count := Math.Min(Common[J].Count, T[K].Parts[M].Count)
      else
        Common[J].Count := Math.Max(Common[J].Count, T[K].Parts[M].Count);
    end;
  end;
  C := SymbolicX.PowOf(SymbolicX.Number(Coeff), SymbolicX.Whole(-1));
  Below := nil;
  for K := 0 to High(T) do
  begin
    T[K].Coeff := T[K].Coeff * C;
    for J := 0 to High(Common) do
      if Common[J].Count <> 0 then
        AddPart(T[K].Parts, Common[J].Base, -Common[J].Count);
    for J := 0 to High(T[K].Parts) do
      if OneFraction and (T[K].Parts[J].Count < 0) then
      begin
        M := FindPart(Below, T[K].Parts[J].Base);
        N := 0;
        if M >= 0 then
          N := Below[M].Count;
        if -T[K].Parts[J].Count > N then
          AddPart(Below, T[K].Parts[J].Base, -T[K].Parts[J].Count - N);
      end;
  end;
  { what each numerator lacks }
  Nums := nil;
  for K := 0 to High(T) do
  begin
    for J := 0 to High(Below) do
      AddPart(T[K].Parts, Below[J].Base, Below[J].Count);
    List := nil;
    for J := 0 to High(T[K].Parts) do
      SymbolicX.AppendExpr(List, SymbolicX.PowOf(T[K].Parts[J].Base,
        SymbolicX.Whole(T[K].Parts[J].Count)));
    C := SymbolicX.MulOf(List);
    { Mul puts a number into a sum: 2*(x + 1) is 2*x + 2 }
    SymbolicX.AppendExpr(Nums, SymbolicX.MulOf([T[K].Coeff, C]));
  end;
  C := SymbolicX.AddOf(Nums);
  if C.Kind = ekAdd then
    Coeff := Fractions.FractionMul(Coeff, SumContent(C, C));
  if not Clear and (C.Kind = ekAdd) then
    ClearNot(Coeff, C);
  List := nil;
  for J := 0 to High(Common) do
    SymbolicX.AppendExpr(List, SymbolicX.PowOf(Common[J].Base,
      SymbolicX.Whole(Common[J].Count)));
  Under := nil;
  for J := 0 to High(Below) do
    SymbolicX.AppendExpr(Under, SymbolicX.PowOf(Below[J].Base,
      SymbolicX.Whole(Below[J].Count)));
  Result := SymbolicX.KeepCoeff(SymbolicX.Number(Coeff),
    SymbolicX.MulOf([SymbolicX.MulOf(List), C, SymbolicX.PowOf(
    SymbolicX.MulOf(Under), SymbolicX.Whole(-1))]));
end;

function Together(const F: TExpr): TExpr;
var
  Args: TExprArray;
  K: Integer;
begin
  { what is inside of a function stays as it is }
  if not (F.Kind in [ekAdd, ekMul, ekPow]) then
    Exit(F);
  if F.Kind = ekPow then
    Exit(SymbolicX.PowOf(Together(F.Arg(0)), F.Arg(1)));
  Args := nil;
  SetLength(Args, F.ArgCount);
  for K := 0 to High(Args) do
    Args[K] := Together(F.Arg(K));
  if F.Kind = ekMul then
    Result := SymbolicX.MulOf(Args)
  else
    Result := GcdTerms(Args);
end;

function Denominator(const F: TExpr): TExpr;
var
  Below: TBelow;
  Num: TExpr;
  Args: TExprArray;
  K: Integer;
begin
  SplitFraction(Together(F), Num, Below);
  Args := nil;
  for K := 0 to High(Below) do
    SymbolicX.AppendExpr(Args, SymbolicX.PowOf(Below[K].Base,
      Below[K].Exponent));
  Result := SymbolicX.MulOf(Args);
end;

function Numerator(const F: TExpr): TExpr;
var
  Below: TBelow;
begin
  SplitFraction(Together(F), Result, Below);
end;

{ ---- one variable ---- }

function Normal(const F: TExpr): TExpr;
begin
  case F.Kind of
    ekNumber, ekSymbol, ekConstant:
      Result := F;
  else
    try
      Result := Cancel(F);
    except
      on EPolyLimit do
        Result := F;
    end;
  end;
end;

function UTrim(const A: TExprArray): TExprArray;
var
  L: Integer;
begin
  L := Length(A);
  while (L > 0) and A[L - 1].IsZero do
    Dec(L);
  Result := Copy(A, 0, L);
end;

function UAdd(const A, B: TExprArray): TExprArray;
var
  K: Integer;
begin
  Result := nil;
  SetLength(Result, Math.Max(Length(A), Length(B)));
  for K := 0 to High(Result) do
  begin
    Result[K] := SymbolicX.Whole(0);
    if K < Length(A) then
      Result[K] := A[K];
    if K < Length(B) then
      Result[K] := Normal(Result[K] + B[K]);
  end;
  Result := UTrim(Result);
end;

function UScale(const A: TExprArray; const C: TExpr): TExprArray;
var
  K: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for K := 0 to High(A) do
    Result[K] := Normal(A[K] * C);
  Result := UTrim(Result);
end;

function USub(const A, B: TExprArray): TExprArray;
begin
  Result := UAdd(A, UScale(B, SymbolicX.Whole(-1)));
end;

function UMul(const A, B: TExprArray): TExprArray;
var
  K, J: Integer;
  Terms: TExprArray;
begin
  Result := nil;
  if (Length(A) = 0) or (Length(B) = 0) then
    Exit;
  SetLength(Result, Length(A) + Length(B) - 1);
  for K := 0 to High(Result) do
  begin
    Terms := nil;
    for J := Math.Max(0, K - High(B)) to Math.Min(K, High(A)) do
      SymbolicX.AppendExpr(Terms, SymbolicX.MulOf([A[J], B[K - J]]));
    Result[K] := Normal(SymbolicX.AddOf(Terms));
  end;
  Result := UTrim(Result);
end;

function UDiff(const A: TExprArray): TExprArray;
var
  K: Integer;
begin
  Result := nil;
  if Length(A) < 2 then
    Exit;
  SetLength(Result, Length(A) - 1);
  for K := 1 to High(A) do
    Result[K - 1] := Normal(SymbolicX.Whole(K) * A[K]);
end;

procedure UDivMod(const A, B: TExprArray; out Q, R: TExprArray);
var
  I, J: Integer;
  Inv, C: TExpr;
  W, V: TExprArray;
begin
  if Length(B) = 0 then
    raise EPolyError.Create('division by zero');
  W := Copy(A);
  V := nil;
  if Length(A) >= Length(B) then
    SetLength(V, Length(A) - Length(B) + 1);
  Inv := SymbolicX.PowOf(B[High(B)], SymbolicX.Whole(-1));
  for I := High(V) downto 0 do
  begin
    C := Normal(W[I + High(B)] * Inv);
    V[I] := C;
    if not C.IsZero then
      for J := 0 to High(B) - 1 do
        W[I + J] := Normal(W[I + J] - C * B[J]);
    { exactly 0 }
    W[I + High(B)] := SymbolicX.Whole(0);
  end;
  R := UTrim(W);
  Q := UTrim(V);
end;

function UMonic(const A: TExprArray): TExprArray;
begin
  if (Length(A) = 0) or A[High(A)].IsOne then
    Result := Copy(A)
  else
  begin
    Result := UScale(A, SymbolicX.PowOf(A[High(A)], SymbolicX.Whole(-1)));
    Result[High(Result)] := SymbolicX.Whole(1);
  end;
end;

function UGcd(const A, B: TExprArray): TExprArray;
var
  X, Y, Q, R: TExprArray;
begin
  X := Copy(A);
  Y := Copy(B);
  while Length(Y) > 0 do
  begin
    UDivMod(X, Y, Q, R);
    X := Y;
    { with 1 in front the numbers stay smaller }
    Y := UMonic(R);
  end;
  Result := UMonic(X);
end;

procedure UExtGcd(const A, B: TExprArray; out S, T, G: TExprArray);
var
  R0, R1, S0, S1, T0, T1, Q, R, W: TExprArray;
  C: TExpr;
begin
  R0 := Copy(A);
  R1 := Copy(B);
  S0 := nil;
  SymbolicX.AppendExpr(S0, SymbolicX.Whole(1));
  S1 := nil;
  T0 := nil;
  T1 := Copy(S0);
  while Length(R1) > 0 do
  begin
    UDivMod(R0, R1, Q, R);
    R0 := R1;
    R1 := R;
    W := USub(S0, UMul(Q, S1));
    S0 := S1;
    S1 := W;
    W := USub(T0, UMul(Q, T1));
    T0 := T1;
    T1 := W;
  end;
  if Length(R0) = 0 then
  begin
    S := nil;
    T := nil;
    G := nil;
    Exit;
  end;
  C := SymbolicX.PowOf(R0[High(R0)], SymbolicX.Whole(-1));
  G := UMonic(R0);
  S := UScale(S0, C);
  T := UScale(T0, C);
end;

function FromCoefficients(const C: TExprArray; const X: TExpr): TExpr;
var
  Terms: TExprArray;
  K: Integer;
begin
  Terms := nil;
  SetLength(Terms, Length(C));
  for K := 0 to High(C) do
    Terms[K] := SymbolicX.MulOf([C[K], SymbolicX.PowOf(X,
      SymbolicX.Whole(K))]);
  Result := SymbolicX.AddOf(Terms);
end;

function TryCoefficients(const F, X: TExpr; out C: TExprArray): Boolean;
var
  Args, A, B, P: TExprArray;
  K, J: Integer;
  N: Int64;
  Parts: array of TExprArray;
begin
  C := nil;
  if not SymbolicX.Has(F, X) then
  begin
    SymbolicX.AppendExpr(C, F);
    C := UTrim(C);
    Exit(True);
  end;
  Result := False;
  if F = X then
  begin
    SymbolicX.AppendExpr(C, SymbolicX.Whole(0));
    SymbolicX.AppendExpr(C, SymbolicX.Whole(1));
    Exit(True);
  end;
  case F.Kind of
    ekAdd:
      begin
        Args := SymbolicX.TermsOf(F);
        Parts := nil;
        A := nil;
        { all terms of one power at once }
        for K := 0 to High(Args) do
        begin
          if not TryCoefficients(Args[K], X, B) then
            Exit;
          if Length(B) > Length(Parts) then
            SetLength(Parts, Length(B));
          for J := 0 to High(B) do
            if not B[J].IsZero then
              SymbolicX.AppendExpr(Parts[J], B[J]);
        end;
        SetLength(A, Length(Parts));
        for K := 0 to High(Parts) do
          A[K] := Normal(SymbolicX.AddOf(Parts[K]));
        C := UTrim(A);
        Result := True;
      end;
    ekMul:
      begin
        Args := SymbolicX.FactorsOf(F);
        A := nil;
        SymbolicX.AppendExpr(A, SymbolicX.Whole(1));
        for K := 0 to High(Args) do
        begin
          if not TryCoefficients(Args[K], X, B) then
            Exit;
          A := UMul(A, B);
        end;
        C := A;
        Result := True;
      end;
    ekPow:
      begin
        if not F.Arg(1).IsInteger or
          not BigNum.BigTryToInt64(F.Arg(1).Value.Num, N) or (N < 0) or
          (N > 1000) or not TryCoefficients(F.Arg(0), X, B) then
          Exit;
        if Length(B) * N > 3000 then
          raise EPolyLimit.Create('the power is too high for a polynomial');
        if F.Arg(0) = X then
        begin
          SetLength(A, N + 1);
          for K := 0 to N do
            A[K] := SymbolicX.Whole(Ord(K = N));
          C := A;
          Exit(True);
        end;
        P := nil;
        SymbolicX.AppendExpr(P, SymbolicX.Whole(1));
        for K := 1 to N do
          P := UMul(P, B);
        C := P;
        Result := True;
      end;
  end;
end;

function Coefficients(const F, X: TExpr): TExprArray;
begin
  if TryCoefficients(F, X, Result) then
    Exit;
  { (x**2 - 1)/(x - 1) is one after all }
  if not TryCoefficients(Cancel(F), X, Result) then
    raise EPolyError.Create(F.ToString + ' is no polynomial in ' +
      X.ToString);
end;

function Degree(const F, X: TExpr): Integer;
begin
  Result := High(Coefficients(F, X));
end;

procedure PolyDiv(const F, G, X: TExpr; out Q, R: TExpr);
var
  A, B, QA, RA: TExprArray;
begin
  A := Coefficients(F, X);
  B := Coefficients(G, X);
  UDivMod(A, B, QA, RA);
  Q := FromCoefficients(QA, X);
  R := FromCoefficients(RA, X);
end;

function Collect(const F, X: TExpr): TExpr;
var
  Terms, Bases, Sums, Outs, Args, Rest: TExprArray;
  K, J: Integer;
  B, E, P: TExpr;
  Lists: array of TExprArray;
begin
  Terms := SymbolicX.TermsOf(Expand(F));
  Bases := nil;
  Lists := nil;
  for K := 0 to High(Terms) do
  begin
    Args := SymbolicX.FactorsOf(Terms[K]);
    P := SymbolicX.Whole(1);
    Rest := nil;
    for J := 0 to High(Args) do
    begin
      SymbolicX.AsBaseExp(Args[J], B, E);
      if (B = X) or (Args[J] = X) then
        P := Args[J]
      else
        SymbolicX.AppendExpr(Rest, Args[J]);
    end;
    J := High(Bases);
    while (J >= 0) and (Bases[J] <> P) do
      Dec(J);
    if J < 0 then
    begin
      SymbolicX.AppendExpr(Bases, P);
      J := High(Bases);
      SetLength(Lists, Length(Bases));
    end;
    SymbolicX.AppendExpr(Lists[J], SymbolicX.MulOf(Rest));
  end;
  Sums := nil;
  Outs := nil;
  for K := 0 to High(Bases) do
  begin
    P := SymbolicX.AddOf(Lists[K]);
    if Bases[K].IsOne then
      SymbolicX.AppendExpr(Sums, P)
    else
      SymbolicX.AppendExpr(Outs, SymbolicX.MulOf([P, Bases[K]]));
  end;
  for K := 0 to High(Sums) do
    SymbolicX.AppendExpr(Outs, Sums[K]);
  Result := SymbolicX.AddOf(Outs);
end;

function PolyGcd(const F, G: TExpr): TExpr;
var
  Ring: TPolyRing;
  A, B, D: TPoly;
begin
  Ring := MakeRing([F, G]);
  ToFraction(F, Ring, A, D);
  if not PolyIsOne(D) then
    raise EPolyError.Create(F.ToString + ' is no polynomial');
  ToFraction(G, Ring, B, D);
  if not PolyIsOne(D) then
    raise EPolyError.Create(G.ToString + ' is no polynomial');
  Result := FromPoly(PolyGcdOf(A, B), Ring);
end;

function PolyLcm(const F, G: TExpr): TExpr;
var
  D: TExpr;
begin
  D := PolyGcd(F, G);
  if D.IsZero then
    Exit(D);
  Result := Cancel(F * G / D);
  if (Result.Kind = ekNumber) and Result.Value.Num.Negative then
    Result := -Result;
end;

{ ---- partial fractions ---- }

function Apart(const F, X: TExpr): TExpr;
var
  Num, Den, C, E, Whole_: TExpr;
  N, D, Q, R, P, Cof, S, T, G, Digit, W: TExprArray;
  List: TExprFactors;
  Outs, Fixed: TExprArray;
  K, J: Integer;
  Frac: TExpr;
  Ring: TPolyRing;
  PN, PD: TPoly;
begin
  if not SymbolicX.Has(F, X) then
    Exit(F);
  Ring := MakeRing([F]);
  ToFraction(F, Ring, PN, PD);
  Num := FromPoly(PN, Ring);
  Den := FromPoly(PD, Ring);
  if not TryCoefficients(Num, X, N) or not TryCoefficients(Den, X, D) then
    raise EPolyError.Create(F.ToString + ' is no fraction in ' +
      X.ToString);
  if Length(D) <= 1 then
    Exit(BuildFraction(PN, PD, Ring));
  UDivMod(N, D, Q, R);
  Outs := nil;
  Whole_ := FromCoefficients(Q, X);
  if not Whole_.IsZero then
    SymbolicX.AppendExpr(Outs, Whole_);
  List := FactorList(Den, C);
  { what has no X in it goes to the number }
  Fixed := nil;
  SymbolicX.AppendExpr(Fixed, C);
  for K := 0 to High(List) do
    if not SymbolicX.Has(List[K].Expr, X) then
      SymbolicX.AppendExpr(Fixed, SymbolicX.PowOf(List[K].Expr,
        SymbolicX.Whole(List[K].Count)));
  C := SymbolicX.PowOf(SymbolicX.MulOf(Fixed), SymbolicX.Whole(-1));
  R := UScale(R, C);
  for K := 0 to High(List) do
  begin
    if not SymbolicX.Has(List[K].Expr, X) then
      Continue;
    P := Coefficients(List[K].Expr, X);
    { the product of all the others }
    Cof := nil;
    SymbolicX.AppendExpr(Cof, SymbolicX.Whole(1));
    for J := 0 to High(List) do
      if (J <> K) and SymbolicX.Has(List[J].Expr, X) then
        Cof := UMul(Cof, Coefficients(SymbolicX.PowOf(List[J].Expr,
          SymbolicX.Whole(List[J].Count)), X));
    { R/Cof modulo P**Count, written with the digits of P }
    W := nil;
    SymbolicX.AppendExpr(W, SymbolicX.Whole(1));
    for J := 1 to List[K].Count do
      W := UMul(W, P);
    UExtGcd(Cof, W, S, T, G);
    UDivMod(UMul(R, S), W, Q, Digit);
    W := Digit;
    for J := List[K].Count downto 1 do
    begin
      UDivMod(W, P, Q, Digit);
      W := Q;
      if Length(Digit) = 0 then
        Continue;
      { the numerator without its fractions: -1/(2*(x + 1)) }
      E := Factor(FromCoefficients(Digit, X));
      Frac := SymbolicX.MulOf([E, SymbolicX.PowOf(List[K].Expr,
        SymbolicX.Whole(-J))]);
      SymbolicX.AppendExpr(Outs, Frac);
    end;
  end;
  Result := SymbolicX.AddOf(Outs);
end;

end.
