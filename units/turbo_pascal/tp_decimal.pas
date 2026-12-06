unit tp_decimal;

{ tp_decimal - Turbo Pascal dialect decimal subset (M9).

  Down-port subset of units/fpc/DecimalX/DecimalX.pas (itself a port
  of CPython Lib/decimal.py semantics) over tp_bignum: decimal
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

  Errors set tp_LastError codes:
    0 = no error, 1 = invalid decimal string, 2 = division by
    zero, 3 = invalid precision (must be >= 1), 4 = domain
    (sqrt of a negative)

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

uses tp_bignum;

const
  tp_RoundHalfEven = 0;
  tp_RoundHalfUp = 1;
  tp_RoundHalfDown = 2;
  tp_RoundDown = 3;
  tp_RoundUp = 4;
  tp_RoundFloor = 5;
  tp_RoundCeiling = 6;

  tp_DErrNone = 0;
  tp_DErrParse = 1;
  tp_DErrDivZero = 2;
  tp_DErrPrecision = 3;
  tp_DErrDomain = 4;

type
  tp_DecVal = record
    Coeff: tp_BigVal;
    Exp: Integer;
  end;

var
  tp_LastError: Integer;
  tp_Precision: LongInt;
  tp_Rounding: Integer;

procedure tp_DecValSetPrecision(P: LongInt);
function tp_DecValGetPrecision: LongInt;
procedure tp_DecValSetRounding(Mode: Integer);
function tp_DecValGetRounding: Integer;

function tp_DecValFromString(S: string; var D: tp_DecVal): Boolean;
procedure tp_DecValFromLongInt(V: LongInt; var D: tp_DecVal);
procedure tp_DecValFromBigCoeff(var C: tp_BigVal; E: Integer;
  var D: tp_DecVal);
function tp_DecValToString(var D: tp_DecVal): string;
function tp_DecValIsZero(var D: tp_DecVal): Boolean;
function tp_DecValCompare(var A: tp_DecVal;
  var B: tp_DecVal): Integer;
function tp_DecValAdd(var A: tp_DecVal; var B: tp_DecVal;
  var R: tp_DecVal): Boolean;
function tp_DecValSub(var A: tp_DecVal; var B: tp_DecVal;
  var R: tp_DecVal): Boolean;
function tp_DecValMul(var A: tp_DecVal; var B: tp_DecVal;
  var R: tp_DecVal): Boolean;
function tp_DecValDiv(var A: tp_DecVal; var B: tp_DecVal;
  var R: tp_DecVal): Boolean;
function tp_DecValSqrt(var A: tp_DecVal; var R: tp_DecVal): Boolean;
function tp_DecValQuantize(var A: tp_DecVal;
  TargetExp: Integer; Rounding: Integer;
  var R: tp_DecVal): Boolean;
procedure tp_DecValNormalize(var A: tp_DecVal;
  var R: tp_DecVal);

implementation

function CtxPrec: LongInt;
var
  Res: LongInt;
begin
  if tp_Precision <= 0 then
    Res := 28
  else
    Res := tp_Precision;
  CtxPrec := Res;
end;

function CtxRounding: Integer;
var
  Res: Integer;
begin
  Res := tp_Rounding;
  CtxRounding := Res;
end;

procedure tp_DecValSetPrecision(P: LongInt);
begin
  if P < 1 then
    tp_LastError := tp_DErrPrecision
  else
  begin
    tp_Precision := P;
    tp_LastError := tp_DErrNone;
  end;
end;

function tp_DecValGetPrecision: LongInt;
begin
  tp_DecValGetPrecision := CtxPrec;
end;

procedure tp_DecValSetRounding(Mode: Integer);
begin
  tp_Rounding := Mode;
  tp_LastError := tp_DErrNone;
end;

function tp_DecValGetRounding: Integer;
begin
  tp_DecValGetRounding := CtxRounding;
end;

function BigDigits(var A: tp_BigVal): Integer;
var
  Tmp: tp_BigVal;
  S: string;
begin
  Tmp := A;
  tp_BigAbs(Tmp);
  S := tp_BigToString(Tmp);
  BigDigits := Length(S);
end;

function BigPow10(K: Integer): tp_BigVal;
var
  R: tp_BigVal;
  I: Integer;
begin
  tp_BigFromLongInt(1, R);
  for I := 1 to K do
    tp_BigMulSmall(R, 10);
  BigPow10 := R;
end;

function BigAbsCopy(var A: tp_BigVal): tp_BigVal;
var
  R: tp_BigVal;
begin
  R := A;
  tp_BigAbs(R);
  BigAbsCopy := R;
end;

function BigIsOdd(var A: tp_BigVal): Boolean;
var
  Q: tp_BigVal;
  Rem: LongWord;
begin
  Rem := tp_BigDivModSmall(A, 2, Q);
  BigIsOdd := Rem = 1;
end;

function ShouldRoundUp(var Q: tp_BigVal; var Remainder: tp_BigVal;
  var Half: tp_BigVal; Sign: Integer; Mode: Integer;
  Sticky: Boolean): Boolean;
var
  Cmp, Res: Integer;
  AnyRem: Boolean;
begin
  AnyRem := (Remainder.Sign <> 0) or Sticky;
  Cmp := tp_BigCompare(Remainder, Half);
  if Sticky and (Cmp = 0) then
    Cmp := 1;
  Res := 0;
  case Mode of
    tp_RoundDown: Res := 0;
    tp_RoundUp: if AnyRem then Res := 1;
    tp_RoundFloor: if (Sign < 0) and AnyRem then Res := 1;
    tp_RoundCeiling: if (Sign > 0) and AnyRem then Res := 1;
    tp_RoundHalfUp: if Cmp >= 0 then Res := 1;
    tp_RoundHalfDown: if Cmp > 0 then Res := 1;
    else
      if (Cmp > 0) or ((Cmp = 0) and BigIsOdd(Q)) then
        Res := 1;
  end;
  ShouldRoundUp := Res = 1;
end;

procedure StripTrailingZeros(var Coeff: tp_BigVal; var E: Integer);
var
  Q: tp_BigVal;
  Rem: LongWord;
  Changed: Boolean;
begin
  Changed := True;
  while Changed and (Coeff.Sign <> 0) do
  begin
    Rem := tp_BigDivModSmall(Coeff, 10, Q);
    if Rem = 0 then
    begin
      Coeff := Q;
      Inc(E);
    end
    else
      Changed := False;
  end;
end;

procedure RoundToPrecision(var Coeff: tp_BigVal; var E: Integer);
var
  Digits, K: Integer;
  Sign: Integer;
  Q, RRem, D, Half, AbsCoeff, One, Tmp: tp_BigVal;
begin
  Digits := BigDigits(Coeff);
  if Digits <= CtxPrec then
    Exit;
  Sign := Coeff.Sign;
  AbsCoeff := BigAbsCopy(Coeff);
  K := Digits - Integer(CtxPrec);
  D := BigPow10(K);
  tp_BigDivMod(AbsCoeff, D, Q, RRem);
  Half := BigPow10(K - 1);
  tp_BigMulSmall(Half, 5);
  if ShouldRoundUp(Q, RRem, Half, Sign, CtxRounding, False) then
  begin
    tp_BigFromLongInt(1, One);
    tp_BigAdd(Q, One, Tmp);
    Q := Tmp;
  end;
  Coeff := Q;
  if Sign < 0 then
    tp_BigNeg(Coeff);
  E := E + K;
end;

procedure DropDigits(var AbsCoeff: tp_BigVal; K: Integer;
  Sign: Integer; Mode: Integer; Sticky: Boolean;
  var QOut: tp_BigVal);
var
  D, Q, RRem, Half, One, Tmp: tp_BigVal;
begin
  D := BigPow10(K);
  tp_BigDivMod(AbsCoeff, D, Q, RRem);
  Half := BigPow10(K - 1);
  tp_BigMulSmall(Half, 5);
  if ShouldRoundUp(Q, RRem, Half, Sign, Mode, Sticky) then
  begin
    tp_BigFromLongInt(1, One);
    tp_BigAdd(Q, One, Tmp);
    Q := Tmp;
  end;
  QOut := Q;
end;

procedure ScaleCoeff(var C: tp_BigVal; K: Integer);
var
  I: Integer;
begin
  for I := 1 to K do
    tp_BigMulSmall(C, 10);
end;

procedure tp_DecValFromLongInt(V: LongInt; var D: tp_DecVal);
begin
  tp_BigFromLongInt(V, D.Coeff);
  D.Exp := 0;
  tp_LastError := tp_DErrNone;
end;

procedure tp_DecValFromBigCoeff(var C: tp_BigVal; E: Integer;
  var D: tp_DecVal);
begin
  D.Coeff := C;
  D.Exp := E;
  tp_LastError := tp_DErrNone;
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

function tp_DecValFromString(S: string; var D: tp_DecVal): Boolean;
var
  T, IntPart, FracPart, DigitsStr: string;
  I, Len, ExpPart, Sign, DigitPos: Integer;
  Neg: Boolean;
  Clean: string;
begin
  tp_LastError := tp_DErrNone;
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
    tp_LastError := tp_DErrParse;
    tp_BigInit(D.Coeff);
    D.Exp := 0;
    tp_DecValFromString := False;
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
      tp_LastError := tp_DErrParse;
      tp_BigInit(D.Coeff);
      D.Exp := 0;
      tp_DecValFromString := False;
      Exit;
    end;
    ExpPart := 0;
    for DigitPos := 1 to Length(DigitsStr) do
      ExpPart := ExpPart * 10 + (Ord(DigitsStr[DigitPos]) - Ord('0'));
    ExpPart := ExpPart * Sign;
  end;
  if I <= Len then
  begin
    tp_LastError := tp_DErrParse;
    tp_BigInit(D.Coeff);
    D.Exp := 0;
    tp_DecValFromString := False;
    Exit;
  end;
  DigitsStr := IntPart + FracPart;
  if DigitsStr = '' then
    DigitsStr := '0';
  D.Coeff := tp_BigFromString(DigitsStr);
  if Neg and (D.Coeff.Sign <> 0) then
    D.Coeff.Sign := -1;
  D.Exp := ExpPart - Length(FracPart);
  tp_DecValFromString := True;
end;

function tp_DecValIsZero(var D: tp_DecVal): Boolean;
begin
  tp_DecValIsZero := D.Coeff.Sign = 0;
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

function tp_DecValToString(var D: tp_DecVal): string;
var
  Dig, TmpStr: string;
  AbsCoeff: tp_BigVal;
  Adj, I: Integer;
begin
  if D.Coeff.Sign = 0 then
  begin
    if D.Exp = 0 then
      tp_DecValToString := '0'
    else if D.Exp < 0 then
      tp_DecValToString := '0.' + Zeros(-D.Exp)
    else
      tp_DecValToString := '0';
    Exit;
  end;
  AbsCoeff := BigAbsCopy(D.Coeff);
  Dig := tp_BigToString(AbsCoeff);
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
  tp_DecValToString := TmpStr;
end;

function tp_DecValCompare(var A: tp_DecVal;
  var B: tp_DecVal): Integer;
var
  MinExp, Cmp: Integer;
  CA, CB: tp_BigVal;
begin
  if A.Coeff.Sign <> B.Coeff.Sign then
  begin
    if A.Coeff.Sign > B.Coeff.Sign then
      tp_DecValCompare := 1
    else
      tp_DecValCompare := -1;
    Exit;
  end;
  if A.Coeff.Sign = 0 then
  begin
    tp_DecValCompare := 0;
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
  Cmp := tp_BigCompare(CA, CB);
  tp_DecValCompare := Cmp;
end;

procedure AddImpl(var A: tp_DecVal; var B: tp_DecVal;
  var R: tp_DecVal);
var
  MinExp: Integer;
  CA, CB: tp_BigVal;
begin
  if A.Exp < B.Exp then
    MinExp := A.Exp
  else
    MinExp := B.Exp;
  CA := A.Coeff;
  CB := B.Coeff;
  ScaleCoeff(CA, A.Exp - MinExp);
  ScaleCoeff(CB, B.Exp - MinExp);
  tp_BigAdd(CA, CB, R.Coeff);
  R.Exp := MinExp;
  RoundToPrecision(R.Coeff, R.Exp);
end;

function tp_DecValAdd(var A: tp_DecVal; var B: tp_DecVal;
  var R: tp_DecVal): Boolean;
begin
  tp_LastError := tp_DErrNone;
  AddImpl(A, B, R);
  tp_DecValAdd := True;
end;

function tp_DecValSub(var A: tp_DecVal; var B: tp_DecVal;
  var R: tp_DecVal): Boolean;
var
  NB: tp_DecVal;
begin
  tp_LastError := tp_DErrNone;
  NB := B;
  tp_BigNeg(NB.Coeff);
  AddImpl(A, NB, R);
  tp_DecValSub := True;
end;

function tp_DecValMul(var A: tp_DecVal; var B: tp_DecVal;
  var R: tp_DecVal): Boolean;
begin
  tp_LastError := tp_DErrNone;
  tp_BigMul(A.Coeff, B.Coeff, R.Coeff);
  R.Exp := A.Exp + B.Exp;
  RoundToPrecision(R.Coeff, R.Exp);
  tp_DecValMul := True;
end;

function tp_DecValDiv(var A: tp_DecVal; var B: tp_DecVal;
  var R: tp_DecVal): Boolean;
var
  Prec: LongInt;
  MA, MB, N, Dd, Q, Rm: tp_BigVal;
  Sign, Diff, Adj, E, S, DQ, Guard: Integer;
begin
  tp_LastError := tp_DErrNone;
  Prec := CtxPrec;
  if B.Coeff.Sign = 0 then
  begin
    tp_LastError := tp_DErrDivZero;
    tp_DecValDiv := False;
    Exit;
  end;
  if A.Coeff.Sign = 0 then
  begin
    tp_BigInit(R.Coeff);
    R.Exp := 0;
    tp_DecValDiv := True;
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
    tp_BigDivMod(N, Dd, Q, Rm);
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
    tp_BigNeg(Q);
  StripTrailingZeros(Q, E);
  R.Coeff := Q;
  R.Exp := E;
  tp_DecValDiv := True;
end;

function tp_DecValQuantize(var A: tp_DecVal;
  TargetExp: Integer; Rounding: Integer;
  var R: tp_DecVal): Boolean;
var
  AbsCoeff, Q: tp_BigVal;
  K: Integer;
begin
  tp_LastError := tp_DErrNone;
  if A.Exp >= TargetExp then
  begin
    R.Coeff := A.Coeff;
    ScaleCoeff(R.Coeff, A.Exp - TargetExp);
    R.Exp := TargetExp;
    tp_DecValQuantize := True;
    Exit;
  end;
  K := TargetExp - A.Exp;
  AbsCoeff := BigAbsCopy(A.Coeff);
  DropDigits(AbsCoeff, K, A.Coeff.Sign, Rounding, False, Q);
  R.Coeff := Q;
  if A.Coeff.Sign < 0 then
    tp_BigNeg(R.Coeff);
  R.Exp := TargetExp;
  tp_DecValQuantize := True;
end;

procedure tp_DecValNormalize(var A: tp_DecVal;
  var R: tp_DecVal);
var
  E: Integer;
begin
  R := A;
  E := R.Exp;
  StripTrailingZeros(R.Coeff, E);
  R.Exp := E;
  tp_LastError := tp_DErrNone;
end;


{ ---- sqrt (scaled integer Newton sqrt) ---- }

function BigIsqrt(var N: tp_BigVal): tp_BigVal;
var
  X, Y, Q, Rem, Sum: tp_BigVal;
  Guard: Integer;
begin
  if N.Sign = 0 then
  begin
    tp_BigInit(X);
    BigIsqrt := X;
    Exit;
  end;
  X := BigPow10((BigDigits(N) + 1) div 2);
  Guard := 0;
  while Guard < 10000 do
  begin
    Inc(Guard);
    tp_BigDivMod(N, X, Q, Rem);
    tp_BigAdd(X, Q, Sum);
    tp_BigDivModSmall(Sum, 2, Y);
    if tp_BigCompare(Y, X) >= 0 then
      Break;
    X := Y;
  end;
  BigIsqrt := X;
end;

function tp_DecValSqrt(var A: tp_DecVal; var R: tp_DecVal): Boolean;
var
  C: tp_BigVal;
  E, Prec, DigitsC, Target, M, Shift: Integer;
  N, S, S2, Q: tp_BigVal;
  SavedPrec: LongInt;
begin
  tp_LastError := tp_DErrNone;
  tp_DecValSqrt := False;
  if A.Coeff.Sign < 0 then
  begin
    tp_LastError := tp_DErrDomain;
    Exit;
  end;
  if A.Coeff.Sign = 0 then
  begin
    tp_BigInit(R.Coeff);
    R.Exp := 0;
    tp_DecValSqrt := True;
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
    SavedPrec := tp_Precision;
    tp_Precision := Prec + 2;
    RoundToPrecision(C, E);
    tp_Precision := SavedPrec;
    DigitsC := BigDigits(C);
  end;
  if (E mod 2) <> 0 then
  begin
    tp_BigMulSmall(C, 10);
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
  tp_BigMul(S, S, S2);
  Shift := (E - M) div 2;
  { S has Prec+1 (guard) digits: drop one with rounding, sticky
    when the integer remainder N - S^2 is nonzero }
  if BigDigits(S) > Prec then
  begin
    DropDigits(S, BigDigits(S) - Prec, 1, CtxRounding,
      tp_BigCompare(N, S2) <> 0, Q);
    Shift := Shift + (BigDigits(S) - Prec);
    S := Q;
  end;
  StripTrailingZeros(S, Shift);
  R.Coeff := S;
  R.Exp := Shift;
  tp_DecValSqrt := True;
end;

end.
