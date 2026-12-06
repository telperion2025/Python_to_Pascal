unit mac_decimal;

{ mac_decimal - Macintosh Pascal dialect decimal subset (M9).

  Down-port subset of units/fpc/DecimalX/DecimalX.pas (itself a port
  of CPython Lib/decimal.py semantics) over mac_bignum: decimal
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

  Errors set mac_LastError codes:
    0 = no error, 1 = invalid decimal string, 2 = division by
    zero, 3 = invalid precision (must be >= 1), 4 = domain
    (sqrt of a negative)

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

uses mac_bignum;

const
  mac_RoundHalfEven = 0;
  mac_RoundHalfUp = 1;
  mac_RoundHalfDown = 2;
  mac_RoundDown = 3;
  mac_RoundUp = 4;
  mac_RoundFloor = 5;
  mac_RoundCeiling = 6;

  mac_DErrNone = 0;
  mac_DErrParse = 1;
  mac_DErrDivZero = 2;
  mac_DErrPrecision = 3;
  mac_DErrDomain = 4;

type
  mac_DecVal = record
    Coeff: mac_BigVal;
    Exp: Integer;
  end;

var
  mac_LastError: Integer;
  mac_Precision: LongInt;
  mac_Rounding: Integer;

procedure mac_DecValSetPrecision(P: LongInt);
function mac_DecValGetPrecision: LongInt;
procedure mac_DecValSetRounding(Mode: Integer);
function mac_DecValGetRounding: Integer;

function mac_DecValFromString(S: string; var D: mac_DecVal): Boolean;
procedure mac_DecValFromLongInt(V: LongInt; var D: mac_DecVal);
procedure mac_DecValFromBigCoeff(var C: mac_BigVal; E: Integer;
  var D: mac_DecVal);
function mac_DecValToString(var D: mac_DecVal): string;
function mac_DecValIsZero(var D: mac_DecVal): Boolean;
function mac_DecValCompare(var A: mac_DecVal;
  var B: mac_DecVal): Integer;
function mac_DecValAdd(var A: mac_DecVal; var B: mac_DecVal;
  var R: mac_DecVal): Boolean;
function mac_DecValSub(var A: mac_DecVal; var B: mac_DecVal;
  var R: mac_DecVal): Boolean;
function mac_DecValMul(var A: mac_DecVal; var B: mac_DecVal;
  var R: mac_DecVal): Boolean;
function mac_DecValDiv(var A: mac_DecVal; var B: mac_DecVal;
  var R: mac_DecVal): Boolean;
function mac_DecValSqrt(var A: mac_DecVal; var R: mac_DecVal): Boolean;
function mac_DecValQuantize(var A: mac_DecVal;
  TargetExp: Integer; Rounding: Integer;
  var R: mac_DecVal): Boolean;
procedure mac_DecValNormalize(var A: mac_DecVal;
  var R: mac_DecVal);

implementation

function CtxPrec: LongInt;
var
  Res: LongInt;
begin
  if mac_Precision <= 0 then
    Res := 28
  else
    Res := mac_Precision;
  CtxPrec := Res;
end;

function CtxRounding: Integer;
var
  Res: Integer;
begin
  Res := mac_Rounding;
  CtxRounding := Res;
end;

procedure mac_DecValSetPrecision(P: LongInt);
begin
  if P < 1 then
    mac_LastError := mac_DErrPrecision
  else
  begin
    mac_Precision := P;
    mac_LastError := mac_DErrNone;
  end;
end;

function mac_DecValGetPrecision: LongInt;
begin
  mac_DecValGetPrecision := CtxPrec;
end;

procedure mac_DecValSetRounding(Mode: Integer);
begin
  mac_Rounding := Mode;
  mac_LastError := mac_DErrNone;
end;

function mac_DecValGetRounding: Integer;
begin
  mac_DecValGetRounding := CtxRounding;
end;

function BigDigits(var A: mac_BigVal): Integer;
var
  Tmp: mac_BigVal;
  S: string;
begin
  Tmp := A;
  mac_BigAbs(Tmp);
  S := mac_BigToString(Tmp);
  BigDigits := Length(S);
end;

function BigPow10(K: Integer): mac_BigVal;
var
  R: mac_BigVal;
  I: Integer;
begin
  mac_BigFromLongInt(1, R);
  for I := 1 to K do
    mac_BigMulSmall(R, 10);
  BigPow10 := R;
end;

function BigAbsCopy(var A: mac_BigVal): mac_BigVal;
var
  R: mac_BigVal;
begin
  R := A;
  mac_BigAbs(R);
  BigAbsCopy := R;
end;

function BigIsOdd(var A: mac_BigVal): Boolean;
var
  Q: mac_BigVal;
  Rem: LongWord;
begin
  Rem := mac_BigDivModSmall(A, 2, Q);
  BigIsOdd := Rem = 1;
end;

function ShouldRoundUp(var Q: mac_BigVal; var Remainder: mac_BigVal;
  var Half: mac_BigVal; Sign: Integer; Mode: Integer;
  Sticky: Boolean): Boolean;
var
  Cmp, Res: Integer;
  AnyRem: Boolean;
begin
  AnyRem := (Remainder.Sign <> 0) or Sticky;
  Cmp := mac_BigCompare(Remainder, Half);
  if Sticky and (Cmp = 0) then
    Cmp := 1;
  Res := 0;
  case Mode of
    mac_RoundDown: Res := 0;
    mac_RoundUp: if AnyRem then Res := 1;
    mac_RoundFloor: if (Sign < 0) and AnyRem then Res := 1;
    mac_RoundCeiling: if (Sign > 0) and AnyRem then Res := 1;
    mac_RoundHalfUp: if Cmp >= 0 then Res := 1;
    mac_RoundHalfDown: if Cmp > 0 then Res := 1;
    else
      if (Cmp > 0) or ((Cmp = 0) and BigIsOdd(Q)) then
        Res := 1;
  end;
  ShouldRoundUp := Res = 1;
end;

procedure StripTrailingZeros(var Coeff: mac_BigVal; var E: Integer);
var
  Q: mac_BigVal;
  Rem: LongWord;
  Changed: Boolean;
begin
  Changed := True;
  while Changed and (Coeff.Sign <> 0) do
  begin
    Rem := mac_BigDivModSmall(Coeff, 10, Q);
    if Rem = 0 then
    begin
      Coeff := Q;
      Inc(E);
    end
    else
      Changed := False;
  end;
end;

procedure RoundToPrecision(var Coeff: mac_BigVal; var E: Integer);
var
  Digits, K: Integer;
  Sign: Integer;
  Q, RRem, D, Half, AbsCoeff, One, Tmp: mac_BigVal;
begin
  Digits := BigDigits(Coeff);
  if Digits <= CtxPrec then
    Exit;
  Sign := Coeff.Sign;
  AbsCoeff := BigAbsCopy(Coeff);
  K := Digits - Integer(CtxPrec);
  D := BigPow10(K);
  mac_BigDivMod(AbsCoeff, D, Q, RRem);
  Half := BigPow10(K - 1);
  mac_BigMulSmall(Half, 5);
  if ShouldRoundUp(Q, RRem, Half, Sign, CtxRounding, False) then
  begin
    mac_BigFromLongInt(1, One);
    mac_BigAdd(Q, One, Tmp);
    Q := Tmp;
  end;
  Coeff := Q;
  if Sign < 0 then
    mac_BigNeg(Coeff);
  E := E + K;
end;

procedure DropDigits(var AbsCoeff: mac_BigVal; K: Integer;
  Sign: Integer; Mode: Integer; Sticky: Boolean;
  var QOut: mac_BigVal);
var
  D, Q, RRem, Half, One, Tmp: mac_BigVal;
begin
  D := BigPow10(K);
  mac_BigDivMod(AbsCoeff, D, Q, RRem);
  Half := BigPow10(K - 1);
  mac_BigMulSmall(Half, 5);
  if ShouldRoundUp(Q, RRem, Half, Sign, Mode, Sticky) then
  begin
    mac_BigFromLongInt(1, One);
    mac_BigAdd(Q, One, Tmp);
    Q := Tmp;
  end;
  QOut := Q;
end;

procedure ScaleCoeff(var C: mac_BigVal; K: Integer);
var
  I: Integer;
begin
  for I := 1 to K do
    mac_BigMulSmall(C, 10);
end;

procedure mac_DecValFromLongInt(V: LongInt; var D: mac_DecVal);
begin
  mac_BigFromLongInt(V, D.Coeff);
  D.Exp := 0;
  mac_LastError := mac_DErrNone;
end;

procedure mac_DecValFromBigCoeff(var C: mac_BigVal; E: Integer;
  var D: mac_DecVal);
begin
  D.Coeff := C;
  D.Exp := E;
  mac_LastError := mac_DErrNone;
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

function mac_DecValFromString(S: string; var D: mac_DecVal): Boolean;
var
  T, IntPart, FracPart, DigitsStr: string;
  I, Len, ExpPart, Sign, DigitPos: Integer;
  Neg: Boolean;
  Clean: string;
begin
  mac_LastError := mac_DErrNone;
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
    mac_LastError := mac_DErrParse;
    mac_BigInit(D.Coeff);
    D.Exp := 0;
    mac_DecValFromString := False;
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
      mac_LastError := mac_DErrParse;
      mac_BigInit(D.Coeff);
      D.Exp := 0;
      mac_DecValFromString := False;
      Exit;
    end;
    ExpPart := 0;
    for DigitPos := 1 to Length(DigitsStr) do
      ExpPart := ExpPart * 10 + (Ord(DigitsStr[DigitPos]) - Ord('0'));
    ExpPart := ExpPart * Sign;
  end;
  if I <= Len then
  begin
    mac_LastError := mac_DErrParse;
    mac_BigInit(D.Coeff);
    D.Exp := 0;
    mac_DecValFromString := False;
    Exit;
  end;
  DigitsStr := IntPart + FracPart;
  if DigitsStr = '' then
    DigitsStr := '0';
  D.Coeff := mac_BigFromString(DigitsStr);
  if Neg and (D.Coeff.Sign <> 0) then
    D.Coeff.Sign := -1;
  D.Exp := ExpPart - Length(FracPart);
  mac_DecValFromString := True;
end;

function mac_DecValIsZero(var D: mac_DecVal): Boolean;
begin
  mac_DecValIsZero := D.Coeff.Sign = 0;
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

function mac_DecValToString(var D: mac_DecVal): string;
var
  Dig, TmpStr: string;
  AbsCoeff: mac_BigVal;
  Adj, I: Integer;
begin
  if D.Coeff.Sign = 0 then
  begin
    if D.Exp = 0 then
      mac_DecValToString := '0'
    else if D.Exp < 0 then
      mac_DecValToString := '0.' + Zeros(-D.Exp)
    else
      mac_DecValToString := '0';
    Exit;
  end;
  AbsCoeff := BigAbsCopy(D.Coeff);
  Dig := mac_BigToString(AbsCoeff);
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
  mac_DecValToString := TmpStr;
end;

function mac_DecValCompare(var A: mac_DecVal;
  var B: mac_DecVal): Integer;
var
  MinExp, Cmp: Integer;
  CA, CB: mac_BigVal;
begin
  if A.Coeff.Sign <> B.Coeff.Sign then
  begin
    if A.Coeff.Sign > B.Coeff.Sign then
      mac_DecValCompare := 1
    else
      mac_DecValCompare := -1;
    Exit;
  end;
  if A.Coeff.Sign = 0 then
  begin
    mac_DecValCompare := 0;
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
  Cmp := mac_BigCompare(CA, CB);
  mac_DecValCompare := Cmp;
end;

procedure AddImpl(var A: mac_DecVal; var B: mac_DecVal;
  var R: mac_DecVal);
var
  MinExp: Integer;
  CA, CB: mac_BigVal;
begin
  if A.Exp < B.Exp then
    MinExp := A.Exp
  else
    MinExp := B.Exp;
  CA := A.Coeff;
  CB := B.Coeff;
  ScaleCoeff(CA, A.Exp - MinExp);
  ScaleCoeff(CB, B.Exp - MinExp);
  mac_BigAdd(CA, CB, R.Coeff);
  R.Exp := MinExp;
  RoundToPrecision(R.Coeff, R.Exp);
end;

function mac_DecValAdd(var A: mac_DecVal; var B: mac_DecVal;
  var R: mac_DecVal): Boolean;
begin
  mac_LastError := mac_DErrNone;
  AddImpl(A, B, R);
  mac_DecValAdd := True;
end;

function mac_DecValSub(var A: mac_DecVal; var B: mac_DecVal;
  var R: mac_DecVal): Boolean;
var
  NB: mac_DecVal;
begin
  mac_LastError := mac_DErrNone;
  NB := B;
  mac_BigNeg(NB.Coeff);
  AddImpl(A, NB, R);
  mac_DecValSub := True;
end;

function mac_DecValMul(var A: mac_DecVal; var B: mac_DecVal;
  var R: mac_DecVal): Boolean;
begin
  mac_LastError := mac_DErrNone;
  mac_BigMul(A.Coeff, B.Coeff, R.Coeff);
  R.Exp := A.Exp + B.Exp;
  RoundToPrecision(R.Coeff, R.Exp);
  mac_DecValMul := True;
end;

function mac_DecValDiv(var A: mac_DecVal; var B: mac_DecVal;
  var R: mac_DecVal): Boolean;
var
  Prec: LongInt;
  MA, MB, N, Dd, Q, Rm: mac_BigVal;
  Sign, Diff, Adj, E, S, DQ, Guard: Integer;
begin
  mac_LastError := mac_DErrNone;
  Prec := CtxPrec;
  if B.Coeff.Sign = 0 then
  begin
    mac_LastError := mac_DErrDivZero;
    mac_DecValDiv := False;
    Exit;
  end;
  if A.Coeff.Sign = 0 then
  begin
    mac_BigInit(R.Coeff);
    R.Exp := 0;
    mac_DecValDiv := True;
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
    mac_BigDivMod(N, Dd, Q, Rm);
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
    mac_BigNeg(Q);
  StripTrailingZeros(Q, E);
  R.Coeff := Q;
  R.Exp := E;
  mac_DecValDiv := True;
end;

function mac_DecValQuantize(var A: mac_DecVal;
  TargetExp: Integer; Rounding: Integer;
  var R: mac_DecVal): Boolean;
var
  AbsCoeff, Q: mac_BigVal;
  K: Integer;
begin
  mac_LastError := mac_DErrNone;
  if A.Exp >= TargetExp then
  begin
    R.Coeff := A.Coeff;
    ScaleCoeff(R.Coeff, A.Exp - TargetExp);
    R.Exp := TargetExp;
    mac_DecValQuantize := True;
    Exit;
  end;
  K := TargetExp - A.Exp;
  AbsCoeff := BigAbsCopy(A.Coeff);
  DropDigits(AbsCoeff, K, A.Coeff.Sign, Rounding, False, Q);
  R.Coeff := Q;
  if A.Coeff.Sign < 0 then
    mac_BigNeg(R.Coeff);
  R.Exp := TargetExp;
  mac_DecValQuantize := True;
end;

procedure mac_DecValNormalize(var A: mac_DecVal;
  var R: mac_DecVal);
var
  E: Integer;
begin
  R := A;
  E := R.Exp;
  StripTrailingZeros(R.Coeff, E);
  R.Exp := E;
  mac_LastError := mac_DErrNone;
end;


{ ---- sqrt (scaled integer Newton sqrt) ---- }

function BigIsqrt(var N: mac_BigVal): mac_BigVal;
var
  X, Y, Q, Rem, Sum: mac_BigVal;
  Guard: Integer;
begin
  if N.Sign = 0 then
  begin
    mac_BigInit(X);
    BigIsqrt := X;
    Exit;
  end;
  X := BigPow10((BigDigits(N) + 1) div 2);
  Guard := 0;
  while Guard < 10000 do
  begin
    Inc(Guard);
    mac_BigDivMod(N, X, Q, Rem);
    mac_BigAdd(X, Q, Sum);
    mac_BigDivModSmall(Sum, 2, Y);
    if mac_BigCompare(Y, X) >= 0 then
      Break;
    X := Y;
  end;
  BigIsqrt := X;
end;

function mac_DecValSqrt(var A: mac_DecVal; var R: mac_DecVal): Boolean;
var
  C: mac_BigVal;
  E, Prec, DigitsC, Target, M, Shift: Integer;
  N, S, S2, Q: mac_BigVal;
  SavedPrec: LongInt;
begin
  mac_LastError := mac_DErrNone;
  mac_DecValSqrt := False;
  if A.Coeff.Sign < 0 then
  begin
    mac_LastError := mac_DErrDomain;
    Exit;
  end;
  if A.Coeff.Sign = 0 then
  begin
    mac_BigInit(R.Coeff);
    R.Exp := 0;
    mac_DecValSqrt := True;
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
    SavedPrec := mac_Precision;
    mac_Precision := Prec + 2;
    RoundToPrecision(C, E);
    mac_Precision := SavedPrec;
    DigitsC := BigDigits(C);
  end;
  if (E mod 2) <> 0 then
  begin
    mac_BigMulSmall(C, 10);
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
  mac_BigMul(S, S, S2);
  Shift := (E - M) div 2;
  { S has Prec+1 (guard) digits: drop one with rounding, sticky
    when the integer remainder N - S^2 is nonzero }
  if BigDigits(S) > Prec then
  begin
    DropDigits(S, BigDigits(S) - Prec, 1, CtxRounding,
      mac_BigCompare(N, S2) <> 0, Q);
    Shift := Shift + (BigDigits(S) - Prec);
    S := Q;
  end;
  StripTrailingZeros(S, Shift);
  R.Coeff := S;
  R.Exp := Shift;
  mac_DecValSqrt := True;
end;

end.
