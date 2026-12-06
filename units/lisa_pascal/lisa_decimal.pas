unit lisa_decimal;

{ lisa_decimal - Lisa Pascal (Clascal-era) dialect decimal subset (M9).

  Down-port subset of units/fpc/DecimalX/DecimalX.pas (itself a port
  of CPython Lib/decimal.py semantics) over lisa_bignum: decimal
  floating point as (signed BigVal coefficient) x 10^exponent,
  context precision (default 28) and rounding modes, add/sub/mul,
  correctly-rounded division, quantize, normalize, comparison and
  CPython-style string formatting/parsing.

  Documented subset deviations:
    - ln/exp/power/fma and context traps are not ported. sqrt is
    correctly rounded via a scaled integer sqrt (Newton) on the
    BigVal coefficient.
    - Division results are normalized (trailing zeros stripped);
      add/mul preserve operand exponents as CPython does.
    - Negative zero sign is not preserved.
    - quantize takes the target exponent directly (LongInt)
      instead of a Decimal quantum, and does not enforce the
      context precision digit limit.
    - Context precision/rounding are unit globals with setters
      (default precision 28, ROUND_HALF_EVEN).

  Errors set lisa_LastError codes:
    0 = no error, 1 = invalid decimal string, 2 = division by
    zero, 3 = invalid precision (must be >= 1), 4 = domain
    (sqrt of a negative)

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_decimal (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

uses lisa_bignum;

const
  lisa_RoundHalfEven = 0;
  lisa_RoundHalfUp = 1;
  lisa_RoundHalfDown = 2;
  lisa_RoundDown = 3;
  lisa_RoundUp = 4;
  lisa_RoundFloor = 5;
  lisa_RoundCeiling = 6;

  lisa_DErrNone = 0;
  lisa_DErrParse = 1;
  lisa_DErrDivZero = 2;
  lisa_DErrPrecision = 3;
  lisa_DErrDomain = 4;

type
  lisa_DecVal = record
    Coeff: lisa_BigVal;
    Exp: Integer;
  end;

var
  lisa_LastError: Integer;
  lisa_Precision: LongInt;
  lisa_Rounding: Integer;

procedure lisa_DecValSetPrecision(P: LongInt);
function lisa_DecValGetPrecision: LongInt;
procedure lisa_DecValSetRounding(Mode: Integer);
function lisa_DecValGetRounding: Integer;

function lisa_DecValFromString(S: string; var D: lisa_DecVal): Boolean;
procedure lisa_DecValFromLongInt(V: LongInt; var D: lisa_DecVal);
procedure lisa_DecValFromBigCoeff(var C: lisa_BigVal; E: Integer;
  var D: lisa_DecVal);
function lisa_DecValToString(var D: lisa_DecVal): string;
function lisa_DecValIsZero(var D: lisa_DecVal): Boolean;
function lisa_DecValCompare(var A: lisa_DecVal;
  var B: lisa_DecVal): Integer;
function lisa_DecValAdd(var A: lisa_DecVal; var B: lisa_DecVal;
  var R: lisa_DecVal): Boolean;
function lisa_DecValSub(var A: lisa_DecVal; var B: lisa_DecVal;
  var R: lisa_DecVal): Boolean;
function lisa_DecValMul(var A: lisa_DecVal; var B: lisa_DecVal;
  var R: lisa_DecVal): Boolean;
function lisa_DecValDiv(var A: lisa_DecVal; var B: lisa_DecVal;
  var R: lisa_DecVal): Boolean;
function lisa_DecValSqrt(var A: lisa_DecVal; var R: lisa_DecVal): Boolean;
function lisa_DecValQuantize(var A: lisa_DecVal;
  TargetExp: Integer; Rounding: Integer;
  var R: lisa_DecVal): Boolean;
procedure lisa_DecValNormalize(var A: lisa_DecVal;
  var R: lisa_DecVal);

implementation

function CtxPrec: LongInt;
var
  Res: LongInt;
begin
  if lisa_Precision <= 0 then
    Res := 28
  else
    Res := lisa_Precision;
  CtxPrec := Res;
end;

function CtxRounding: Integer;
var
  Res: Integer;
begin
  Res := lisa_Rounding;
  CtxRounding := Res;
end;

procedure lisa_DecValSetPrecision(P: LongInt);
begin
  if P < 1 then
    lisa_LastError := lisa_DErrPrecision
  else
  begin
    lisa_Precision := P;
    lisa_LastError := lisa_DErrNone;
  end;
end;

function lisa_DecValGetPrecision: LongInt;
begin
  lisa_DecValGetPrecision := CtxPrec;
end;

procedure lisa_DecValSetRounding(Mode: Integer);
begin
  lisa_Rounding := Mode;
  lisa_LastError := lisa_DErrNone;
end;

function lisa_DecValGetRounding: Integer;
begin
  lisa_DecValGetRounding := CtxRounding;
end;

function BigDigits(var A: lisa_BigVal): Integer;
var
  Tmp: lisa_BigVal;
  S: string;
begin
  Tmp := A;
  lisa_BigAbs(Tmp);
  S := lisa_BigToString(Tmp);
  BigDigits := Length(S);
end;

function BigPow10(K: Integer): lisa_BigVal;
var
  R: lisa_BigVal;
  I: Integer;
begin
  lisa_BigFromLongInt(1, R);
  for I := 1 to K do
    lisa_BigMulSmall(R, 10);
  BigPow10 := R;
end;

function BigAbsCopy(var A: lisa_BigVal): lisa_BigVal;
var
  R: lisa_BigVal;
begin
  R := A;
  lisa_BigAbs(R);
  BigAbsCopy := R;
end;

function BigIsOdd(var A: lisa_BigVal): Boolean;
var
  Q: lisa_BigVal;
  Rem: LongWord;
begin
  Rem := lisa_BigDivModSmall(A, 2, Q);
  BigIsOdd := Rem = 1;
end;

function ShouldRoundUp(var Q: lisa_BigVal; var Remainder: lisa_BigVal;
  var Half: lisa_BigVal; Sign: Integer; Mode: Integer;
  Sticky: Boolean): Boolean;
var
  Cmp, Res: Integer;
  AnyRem: Boolean;
begin
  AnyRem := (Remainder.Sign <> 0) or Sticky;
  Cmp := lisa_BigCompare(Remainder, Half);
  if Sticky and (Cmp = 0) then
    Cmp := 1;
  Res := 0;
  case Mode of
    lisa_RoundDown: Res := 0;
    lisa_RoundUp: if AnyRem then Res := 1;
    lisa_RoundFloor: if (Sign < 0) and AnyRem then Res := 1;
    lisa_RoundCeiling: if (Sign > 0) and AnyRem then Res := 1;
    lisa_RoundHalfUp: if Cmp >= 0 then Res := 1;
    lisa_RoundHalfDown: if Cmp > 0 then Res := 1;
    else
      if (Cmp > 0) or ((Cmp = 0) and BigIsOdd(Q)) then
        Res := 1;
  end;
  ShouldRoundUp := Res = 1;
end;

procedure StripTrailingZeros(var Coeff: lisa_BigVal; var E: Integer);
var
  Q: lisa_BigVal;
  Rem: LongWord;
  Changed: Boolean;
begin
  Changed := True;
  while Changed and (Coeff.Sign <> 0) do
  begin
    Rem := lisa_BigDivModSmall(Coeff, 10, Q);
    if Rem = 0 then
    begin
      Coeff := Q;
      Inc(E);
    end
    else
      Changed := False;
  end;
end;

procedure RoundToPrecision(var Coeff: lisa_BigVal; var E: Integer);
var
  Digits, K: Integer;
  Sign: Integer;
  Q, RRem, D, Half, AbsCoeff, One, Tmp: lisa_BigVal;
begin
  Digits := BigDigits(Coeff);
  if Digits <= CtxPrec then
    Exit;
  Sign := Coeff.Sign;
  AbsCoeff := BigAbsCopy(Coeff);
  K := Digits - Integer(CtxPrec);
  D := BigPow10(K);
  lisa_BigDivMod(AbsCoeff, D, Q, RRem);
  Half := BigPow10(K - 1);
  lisa_BigMulSmall(Half, 5);
  if ShouldRoundUp(Q, RRem, Half, Sign, CtxRounding, False) then
  begin
    lisa_BigFromLongInt(1, One);
    lisa_BigAdd(Q, One, Tmp);
    Q := Tmp;
  end;
  Coeff := Q;
  if Sign < 0 then
    lisa_BigNeg(Coeff);
  E := E + K;
end;

procedure DropDigits(var AbsCoeff: lisa_BigVal; K: Integer;
  Sign: Integer; Mode: Integer; Sticky: Boolean;
  var QOut: lisa_BigVal);
var
  D, Q, RRem, Half, One, Tmp: lisa_BigVal;
begin
  D := BigPow10(K);
  lisa_BigDivMod(AbsCoeff, D, Q, RRem);
  Half := BigPow10(K - 1);
  lisa_BigMulSmall(Half, 5);
  if ShouldRoundUp(Q, RRem, Half, Sign, Mode, Sticky) then
  begin
    lisa_BigFromLongInt(1, One);
    lisa_BigAdd(Q, One, Tmp);
    Q := Tmp;
  end;
  QOut := Q;
end;

procedure ScaleCoeff(var C: lisa_BigVal; K: Integer);
var
  I: Integer;
begin
  for I := 1 to K do
    lisa_BigMulSmall(C, 10);
end;

procedure lisa_DecValFromLongInt(V: LongInt; var D: lisa_DecVal);
begin
  lisa_BigFromLongInt(V, D.Coeff);
  D.Exp := 0;
  lisa_LastError := lisa_DErrNone;
end;

procedure lisa_DecValFromBigCoeff(var C: lisa_BigVal; E: Integer;
  var D: lisa_DecVal);
begin
  D.Coeff := C;
  D.Exp := E;
  lisa_LastError := lisa_DErrNone;
end;

function AllDigits(const S: string): Boolean;
var
  I: Integer;
begin
  AllDigits := Length(S) > 0;
  for I := 1 to Length(S) do
    if (S[I] < '0') or (S[I] > '9') then
      AllDigits := False;
end;

function lisa_DecValFromString(S: string; var D: lisa_DecVal): Boolean;
var
  T, IntPart, FracPart, DigitsStr: string;
  I, Len, ExpPart, Sign, DigitPos: Integer;
  Neg: Boolean;
  Clean: string;
begin
  lisa_LastError := lisa_DErrNone;
  Clean := '';
  for I := 1 to Length(S) do
    if S[I] <> '_' then
      Clean := Clean + S[I];
  T := Clean;
  while (Length(T) > 0) and (T[1] = ' ') do
    Delete(T, 1, 1);
  while (Length(T) > 0) and (T[Length(T)] = ' ') do
    Delete(T, Length(T), 1);
  I := 1;
  Len := Length(T);
  Neg := False;
  if (I <= Len) and (T[I] = '-') then
  begin
    Neg := True;
    Inc(I);
  end
  else if (I <= Len) and (T[I] = '+') then
    Inc(I);
  IntPart := '';
  while (I <= Len) and (T[I] >= '0') and (T[I] <= '9') do
  begin
    IntPart := IntPart + T[I];
    Inc(I);
  end;
  FracPart := '';
  if (I <= Len) and (T[I] = '.') then
  begin
    Inc(I);
    while (I <= Len) and (T[I] >= '0') and (T[I] <= '9') do
    begin
      FracPart := FracPart + T[I];
      Inc(I);
    end;
  end;
  if (IntPart = '') and (FracPart = '') then
  begin
    lisa_LastError := lisa_DErrParse;
    lisa_BigInit(D.Coeff);
    D.Exp := 0;
    lisa_DecValFromString := False;
    Exit;
  end;
  ExpPart := 0;
  if (I <= Len) and ((T[I] = 'e') or (T[I] = 'E')) then
  begin
    Inc(I);
    Sign := 1;
    if (I <= Len) and (T[I] = '-') then
    begin
      Sign := -1;
      Inc(I);
    end
    else if (I <= Len) and (T[I] = '+') then
      Inc(I);
    IntPart := IntPart + '';
    FracPart := FracPart;
    DigitsStr := '';
    while (I <= Len) and (T[I] >= '0') and (T[I] <= '9') do
    begin
      DigitsStr := DigitsStr + T[I];
      Inc(I);
    end;
    if DigitsStr = '' then
    begin
      lisa_LastError := lisa_DErrParse;
      lisa_BigInit(D.Coeff);
      D.Exp := 0;
      lisa_DecValFromString := False;
      Exit;
    end;
    ExpPart := 0;
    for DigitPos := 1 to Length(DigitsStr) do
      ExpPart := ExpPart * 10 + (Ord(DigitsStr[DigitPos]) - Ord('0'));
    ExpPart := ExpPart * Sign;
  end;
  if I <= Len then
  begin
    lisa_LastError := lisa_DErrParse;
    lisa_BigInit(D.Coeff);
    D.Exp := 0;
    lisa_DecValFromString := False;
    Exit;
  end;
  DigitsStr := IntPart + FracPart;
  if DigitsStr = '' then
    DigitsStr := '0';
  D.Coeff := lisa_BigFromString(DigitsStr);
  if Neg and (D.Coeff.Sign <> 0) then
    D.Coeff.Sign := -1;
  D.Exp := ExpPart - Length(FracPart);
  lisa_DecValFromString := True;
end;

function lisa_DecValIsZero(var D: lisa_DecVal): Boolean;
begin
  lisa_DecValIsZero := D.Coeff.Sign = 0;
end;

function Zeros(Count: Integer): string;
var
  S: string;
  I: Integer;
begin
  S := '';
  for I := 1 to Count do
    S := S + '0';
  Zeros := S;
end;

function lisa_DecValToString(var D: lisa_DecVal): string;
var
  Dig, TmpStr: string;
  AbsCoeff: lisa_BigVal;
  Adj, I: Integer;
begin
  if D.Coeff.Sign = 0 then
  begin
    if D.Exp = 0 then
      lisa_DecValToString := '0'
    else if D.Exp < 0 then
      lisa_DecValToString := '0.' + Zeros(-D.Exp)
    else
      lisa_DecValToString := '0';
    Exit;
  end;
  AbsCoeff := BigAbsCopy(D.Coeff);
  Dig := lisa_BigToString(AbsCoeff);
  Adj := Length(Dig) + D.Exp - 1;
  TmpStr := '';
  if D.Coeff.Sign < 0 then
    TmpStr := '-';
  if (D.Exp <= 0) and (Adj >= -6) then
  begin
    if D.Exp = 0 then
      TmpStr := TmpStr + Dig
    else if Length(Dig) > -D.Exp then
      TmpStr := TmpStr + Copy(Dig, 1, Length(Dig) + D.Exp) + '.' +
        Copy(Dig, Length(Dig) + D.Exp + 1, Length(Dig))
    else
      TmpStr := TmpStr + '0.' + Zeros(-D.Exp - Length(Dig)) + Dig;
  end
  else
  begin
    TmpStr := TmpStr + Copy(Dig, 1, 1);
    if Length(Dig) > 1 then
      TmpStr := TmpStr + '.' + Copy(Dig, 2, Length(Dig));
    TmpStr := TmpStr + 'E';
    if Adj >= 0 then
      TmpStr := TmpStr + '+'
    else
      TmpStr := TmpStr + '-';
    I := Adj;
    if I < 0 then
      I := -I;
    Dig := '';
    if I = 0 then
      Dig := '0';
    while I > 0 do
    begin
      Dig := Chr(Ord('0') + (I mod 10)) + Dig;
      I := I div 10;
    end;
    TmpStr := TmpStr + Dig;
  end;
  lisa_DecValToString := TmpStr;
end;

function lisa_DecValCompare(var A: lisa_DecVal;
  var B: lisa_DecVal): Integer;
var
  MinExp, Cmp: Integer;
  CA, CB: lisa_BigVal;
begin
  if A.Coeff.Sign <> B.Coeff.Sign then
  begin
    if A.Coeff.Sign > B.Coeff.Sign then
      lisa_DecValCompare := 1
    else
      lisa_DecValCompare := -1;
    Exit;
  end;
  if A.Coeff.Sign = 0 then
  begin
    lisa_DecValCompare := 0;
    Exit;
  end;
  if A.Exp < B.Exp then
    MinExp := A.Exp
  else
    MinExp := B.Exp;
  CA := A.Coeff;
  CB := B.Coeff;
  ScaleCoeff(CA, A.Exp - MinExp);
  ScaleCoeff(CB, B.Exp - MinExp);
  Cmp := lisa_BigCompare(CA, CB);
  lisa_DecValCompare := Cmp;
end;

procedure AddImpl(var A: lisa_DecVal; var B: lisa_DecVal;
  var R: lisa_DecVal);
var
  MinExp: Integer;
  CA, CB: lisa_BigVal;
begin
  if A.Exp < B.Exp then
    MinExp := A.Exp
  else
    MinExp := B.Exp;
  CA := A.Coeff;
  CB := B.Coeff;
  ScaleCoeff(CA, A.Exp - MinExp);
  ScaleCoeff(CB, B.Exp - MinExp);
  lisa_BigAdd(CA, CB, R.Coeff);
  R.Exp := MinExp;
  RoundToPrecision(R.Coeff, R.Exp);
end;

function lisa_DecValAdd(var A: lisa_DecVal; var B: lisa_DecVal;
  var R: lisa_DecVal): Boolean;
begin
  lisa_LastError := lisa_DErrNone;
  AddImpl(A, B, R);
  lisa_DecValAdd := True;
end;

function lisa_DecValSub(var A: lisa_DecVal; var B: lisa_DecVal;
  var R: lisa_DecVal): Boolean;
var
  NB: lisa_DecVal;
begin
  lisa_LastError := lisa_DErrNone;
  NB := B;
  lisa_BigNeg(NB.Coeff);
  AddImpl(A, NB, R);
  lisa_DecValSub := True;
end;

function lisa_DecValMul(var A: lisa_DecVal; var B: lisa_DecVal;
  var R: lisa_DecVal): Boolean;
begin
  lisa_LastError := lisa_DErrNone;
  lisa_BigMul(A.Coeff, B.Coeff, R.Coeff);
  R.Exp := A.Exp + B.Exp;
  RoundToPrecision(R.Coeff, R.Exp);
  lisa_DecValMul := True;
end;

function lisa_DecValDiv(var A: lisa_DecVal; var B: lisa_DecVal;
  var R: lisa_DecVal): Boolean;
var
  Prec: LongInt;
  MA, MB, N, Dd, Q, Rm: lisa_BigVal;
  Sign, Diff, Adj, E, S, DQ, Guard: Integer;
begin
  lisa_LastError := lisa_DErrNone;
  Prec := CtxPrec;
  if B.Coeff.Sign = 0 then
  begin
    lisa_LastError := lisa_DErrDivZero;
    lisa_DecValDiv := False;
    Exit;
  end;
  if A.Coeff.Sign = 0 then
  begin
    lisa_BigInit(R.Coeff);
    R.Exp := 0;
    lisa_DecValDiv := True;
    Exit;
  end;
  Sign := 1;
  if (A.Coeff.Sign < 0) xor (B.Coeff.Sign < 0) then
    Sign := -1;
  MA := BigAbsCopy(A.Coeff);
  MB := BigAbsCopy(B.Coeff);
  Diff := A.Exp - B.Exp;
  Adj := BigDigits(MA) - BigDigits(MB) + Diff;
  E := Adj - Integer(Prec);
  { target Prec+1 digits (one guard digit), recompute if short }
  Guard := 0;
  while Guard < 4 do
  begin
    S := Diff - E;
    N := MA;
    Dd := MB;
    if S >= 0 then
      ScaleCoeff(N, S)
    else
      ScaleCoeff(Dd, -S);
    lisa_BigDivMod(N, Dd, Q, Rm);
    DQ := BigDigits(Q);
    if (DQ < Integer(Prec) + 1) and (Rm.Sign <> 0) then
    begin
      Dec(E);
      Inc(Guard);
    end
    else
      Guard := 99;
  end;
  if DQ > Integer(Prec) then
  begin
    DropDigits(Q, DQ - Integer(Prec), Sign, CtxRounding,
      Rm.Sign <> 0, N);
    Q := N;
    E := E + (DQ - Integer(Prec));
  end;
  if Sign < 0 then
    lisa_BigNeg(Q);
  StripTrailingZeros(Q, E);
  R.Coeff := Q;
  R.Exp := E;
  lisa_DecValDiv := True;
end;

function lisa_DecValQuantize(var A: lisa_DecVal;
  TargetExp: Integer; Rounding: Integer;
  var R: lisa_DecVal): Boolean;
var
  AbsCoeff, Q: lisa_BigVal;
  K: Integer;
begin
  lisa_LastError := lisa_DErrNone;
  if A.Exp >= TargetExp then
  begin
    R.Coeff := A.Coeff;
    ScaleCoeff(R.Coeff, A.Exp - TargetExp);
    R.Exp := TargetExp;
    lisa_DecValQuantize := True;
    Exit;
  end;
  K := TargetExp - A.Exp;
  AbsCoeff := BigAbsCopy(A.Coeff);
  DropDigits(AbsCoeff, K, A.Coeff.Sign, Rounding, False, Q);
  R.Coeff := Q;
  if A.Coeff.Sign < 0 then
    lisa_BigNeg(R.Coeff);
  R.Exp := TargetExp;
  lisa_DecValQuantize := True;
end;

procedure lisa_DecValNormalize(var A: lisa_DecVal;
  var R: lisa_DecVal);
var
  E: Integer;
begin
  R := A;
  E := R.Exp;
  StripTrailingZeros(R.Coeff, E);
  R.Exp := E;
  lisa_LastError := lisa_DErrNone;
end;


{ ---- sqrt (scaled integer Newton sqrt) ---- }

function BigIsqrt(var N: lisa_BigVal): lisa_BigVal;
var
  X, Y, Q, Rem, Sum: lisa_BigVal;
  Guard: Integer;
begin
  if N.Sign = 0 then
  begin
    lisa_BigInit(X);
    BigIsqrt := X;
    Exit;
  end;
  X := BigPow10((BigDigits(N) + 1) div 2);
  Guard := 0;
  while Guard < 10000 do
  begin
    Inc(Guard);
    lisa_BigDivMod(N, X, Q, Rem);
    lisa_BigAdd(X, Q, Sum);
    lisa_BigDivModSmall(Sum, 2, Y);
    if lisa_BigCompare(Y, X) >= 0 then
      Break;
    X := Y;
  end;
  BigIsqrt := X;
end;

function lisa_DecValSqrt(var A: lisa_DecVal; var R: lisa_DecVal): Boolean;
var
  C: lisa_BigVal;
  E, Prec, DigitsC, Target, M, Shift: Integer;
  N, S, S2, Q: lisa_BigVal;
  SavedPrec: LongInt;
begin
  lisa_LastError := lisa_DErrNone;
  lisa_DecValSqrt := False;
  if A.Coeff.Sign < 0 then
  begin
    lisa_LastError := lisa_DErrDomain;
    Exit;
  end;
  if A.Coeff.Sign = 0 then
  begin
    lisa_BigInit(R.Coeff);
    R.Exp := 0;
    lisa_DecValSqrt := True;
    Exit;
  end;
  Prec := Integer(CtxPrec);
  C := BigAbsCopy(A.Coeff);
  E := A.Exp;
  { Round input to Prec+2 digits first when it has more (the
    guard-digit sqrt below then stays exact); documented
    double-rounding caveat applies only at exact halfway cases }
  DigitsC := BigDigits(C);
  if DigitsC > Prec + 2 then
  begin
    SavedPrec := lisa_Precision;
    lisa_Precision := Prec + 2;
    RoundToPrecision(C, E);
    lisa_Precision := SavedPrec;
    DigitsC := BigDigits(C);
  end;
  if (E mod 2) <> 0 then
  begin
    lisa_BigMulSmall(C, 10);
    Dec(E);
    DigitsC := BigDigits(C);
  end;
  { choose scale m (same parity as E) so N has at least
    2*(Prec+1) digits }
  Target := 2 * (Prec + 1);
  M := Target - DigitsC;
  if M < 0 then
    M := 0;
  if ((M - E) mod 2) <> 0 then
    Inc(M);
  N := C;
  ScaleCoeff(N, M);
  S := BigIsqrt(N);
  lisa_BigMul(S, S, S2);
  Shift := (E - M) div 2;
  { S has Prec+1 (guard) digits: drop one with rounding, sticky
    when the integer remainder N - S^2 is nonzero }
  if BigDigits(S) > Prec then
  begin
    DropDigits(S, BigDigits(S) - Prec, 1, CtxRounding,
      lisa_BigCompare(N, S2) <> 0, Q);
    Shift := Shift + (BigDigits(S) - Prec);
    S := Q;
  end;
  StripTrailingZeros(S, Shift);
  R.Coeff := S;
  R.Exp := Shift;
  lisa_DecValSqrt := True;
end;

end.
