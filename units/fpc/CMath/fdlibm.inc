{ fdlibm.inc - double-precision libm routines for CMath.

  Transliterated from fdlibm as maintained in FreeBSD's msun
  (lib/msun/src: e_exp.c, e_log.c, s_log1p.c, s_expm1.c, s_atan.c,
  e_hypot.c, e_rem_pio2.c, k_rem_pio2.c, k_sin.c, k_cos.c, k_tan.c,
  s_sin.c, s_cos.c, s_tan.c). The C library CPython calls on Linux
  (glibc) gives results within an ulp of these, and using one
  implementation keeps results identical on every platform FPC
  targets (FPC's own Sin/Cos do not reduce huge arguments).

  ====================================================
  Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.

  Developed at SunSoft, a Sun Microsystems, Inc. business.
  Permission to use, copy, modify, and distribute this
  software is freely granted, provided that this notice
  is preserved.
  ====================================================
  (e_rem_pio2.c, s_sin.c, s_cos.c and s_tan.c optimized by
  Bruce D. Evans.)

  Constants are written as their IEEE bit patterns (the hex given
  in the C comments) so no decimal rounding is involved. }

{ the number with the bits B }
function D(B: QWord): Double; inline;
begin
  Move(B, Result, SizeOf(Result));
end;

{ the sign, the exponent and the first 20 bits of the fraction. Comparing this
  word as an integer is a quick test for the size of a number }
function HighWord(X: Double): LongInt; inline;
var
  B: QWord;
begin
  Move(X, B, SizeOf(B));
  Result := LongInt(LongWord(B shr 32));
end;

{ the last 32 bits of the fraction }
function LowWord(X: Double): LongWord; inline;
var
  B: QWord;
begin
  Move(X, B, SizeOf(B));
  Result := LongWord(B and $FFFFFFFF);
end;

{ the number made of these two halves }
function InsertWords(Hi: LongWord; Lo: LongWord): Double; inline;
var
  B: QWord;
begin
  B := (QWord(Hi) shl 32) or Lo;
  Move(B, Result, SizeOf(Result));
end;

{ replaces the sign, the exponent and the upper bits of the fraction }
procedure SetHighWord(var X: Double; Hi: LongWord); inline;
begin
  X := InsertWords(Hi, LowWord(X));
end;

{ replaces the last 32 bits; with 0 a number keeps so few digits that its
  product with another such number is exact }
procedure SetLowWord(var X: Double; Lo: LongWord); inline;
begin
  X := InsertWords(LongWord(HighWord(X)), Lo);
end;

{ scalbn for the ranges k_rem_pio2 needs. }
function FdScalbn(X: Double; N: LongInt): Double;
begin
  { steps of 1000, because 2^N itself might not fit a Double }
  while N > 1000 do
  begin
    X := X * D($7E70000000000000); { 2^1000 }
    Dec(N, 1000);
  end;
  while N < -1000 do
  begin
    X := X * D($0170000000000000); { 2^-1000 }
    Inc(N, 1000);
  end;
  { the factor 2^N is made by writing N into the bits of the exponent }
  Result := X * InsertWords(LongWord(($3FF + N) shl 20), 0);
end;

{ ---- e_exp.c ---- }
{ e^X. X is written as K * ln 2 + R with a small R; then e^X is 2^K * e^R, and
  e^R comes from a short formula }
function FdExp(X: Double): Double;
const
  { above the first the result is too large for a Double, below the second it
    is 0 }
  O_THRESHOLD: QWord = $40862E42FEFA39EF;
  U_THRESHOLD: QWord = QWord($C0874910D52D3051);
  { ln 2 in two parts. The first has zeros at its end, so that K times it is
    exact; the second is the rest }
  LN2HI0: QWord = $3FE62E42FEE00000;
  LN2LO0: QWord = $3DEA39EF35793C76;
  { 1 / ln 2 }
  INVLN2: QWord = $3FF71547652B82FE;
  { the coefficients of the polynomial for e^R }
  P1: QWord = $3FC555555555553E;
  P2: QWord = QWord($BF66C16C16BEBD93);
  P3: QWord = $3F11566AAF25DE2C;
  P4: QWord = QWord($BEBBBD41C5D26BF1);
  P5: QWord = $3E66376972BEA4D0;
var
  Y, Hi, Lo, C, T, TwoPK: Double;
  K, XSB: LongInt;
  HX: LongWord;
begin
  Hi := 0.0;
  Lo := 0.0;
  K := 0;
  HX := LongWord(HighWord(X));
  { 1 for a negative number }
  XSB := (HX shr 31) and 1;
  { without the sign }
  HX := HX and $7FFFFFFF;
  { the size is 709.78 or more: too large, too small, infinite or not a number
    }
  if HX >= $40862E42 then
  begin
    if HX >= $7FF00000 then
    begin
      { NaN stays NaN }
      if ((HX and $FFFFF) or LowWord(X)) <> 0 then
        Exit(X + X);
      { e^infinity and e^-infinity }
      if XSB = 0 then
        Exit(X)
      else
        Exit(0.0);
    end;
    { the result does not fit: infinity }
    if X > D(O_THRESHOLD) then
      Exit(D($7FF0000000000000));
    if X < D(U_THRESHOLD) then
      Exit(0.0);
  end;
  { the size is above half of ln 2: something has to be taken off }
  if HX > $3FD62E42 then
  begin
    { below 1.5 * ln 2 the K is 1 or -1, no need to divide }
    if HX < $3FF0A2B2 then
    begin
      if XSB = 0 then
      begin
        Hi := X - D(LN2HI0);
        Lo := D(LN2LO0);
      end
      else
      begin
        Hi := X + D(LN2HI0);
        Lo := -D(LN2LO0);
      end;
      K := 1 - XSB - XSB;
    end
    else
    begin
      { the nearest whole number to X / ln 2 }
      if XSB = 0 then
        K := Trunc(D(INVLN2) * X + 0.5)
      else
        K := Trunc(D(INVLN2) * X - 0.5);
      T := K;
      Hi := X - T * D(LN2HI0);
      Lo := T * D(LN2LO0);
    end;
    { R; what is lost in this subtraction is made good below with Lo }
    X := Hi - Lo;
  end
  { below 2^-28 the next term would not change the result }
  else if HX < $3E300000 then
    Exit(1.0 + X)
  else
    K := 0;
  T := X * X;
  { 2^K; for results below the normal numbers 1000 is added first and taken
    off at the end }
  if K >= -1021 then
    TwoPK := InsertWords(LongWord($3FF + K) shl 20, 0)
  else
    TwoPK := InsertWords(LongWord($3FF + (K + 1000)) shl 20, 0);
  { the formula itself: with this C, e^R is 1 + R + R * C / (2 - C) }
  C := X - T * (D(P1) + T * (D(P2) + T * (D(P3) + T * (D(P4) + T * D(P5)))));
  if K = 0 then
    Exit(1.0 - ((X * C) / (C - 2.0) - X))
  else
    Y := 1.0 - ((Lo - (X * C) / (2.0 - C)) - Hi);
  if K >= -1021 then
  begin
    { 2^1024 does not fit a Double, so it is done in two steps }
    if K = 1024 then
      Exit(Y * 2.0 * D($7FE0000000000000));
    Exit(Y * TwoPK);
  end;
  { back by 2^-1000, which may give a subnormal number }
  Result := Y * TwoPK * D($0170000000000000);
end;

{ ---- e_log.c ---- }
{ The natural logarithm. X is written as 2^K * (1 + F) with 1 + F between
  sqrt(2) / 2 and sqrt(2); the result is K * ln 2 + ln(1 + F) }
function FdLog(X: Double): Double;
const
  { ln 2 in two parts, as in FdExp }
  LN2_HI: QWord = $3FE62E42FEE00000;
  LN2_LO: QWord = $3DEA39EF35793C76;
  TWO54: QWord = $4350000000000000;
  { the coefficients of the polynomial in S squared, where S is F / (2 + F) }
  Lg1: QWord = $3FE5555555555593;
  Lg2: QWord = $3FD999999997FA04;
  Lg3: QWord = $3FD2492494229359;
  Lg4: QWord = $3FCC71C51D8E78AF;
  Lg5: QWord = $3FC7466496CB03DE;
  Lg6: QWord = $3FC39A09D078C69F;
  Lg7: QWord = $3FC2F112DF3E5244;
var
  HFSQ, F, S, Z, R, W, T1, T2, DK: Double;
  K, HX, I, J: LongInt;
  LX: LongWord;
begin
  HX := HighWord(X);
  LX := LowWord(X);
  K := 0;
  { negative, zero or subnormal }
  if HX < $00100000 then
  begin
    { ln 0 is minus infinity }
    if ((HX and $7FFFFFFF) or LongInt(LX)) = 0 then
      Exit(D(QWord($FFF0000000000000)));
    { a negative number has no logarithm }
    if HX < 0 then
      Exit(D($7FF8000000000000));
    { a subnormal number is made a normal one first; K remembers by how much }
    Dec(K, 54);
    X := X * D(TWO54);
    HX := HighWord(X);
  end;
  { infinity and NaN stay what they are }
  if HX >= $7FF00000 then
    Exit(X + X);
  { the exponent without its offset }
  Inc(K, (HX shr 20) - 1023);
  HX := HX and $000FFFFF;
  { 1 if the fraction is above sqrt(2): then it is halved and K gets one more
    }
  I := (HX + $95F64) and $100000;
  SetHighWord(X, LongWord(HX or (I xor $3FF00000)));
  Inc(K, I shr 20);
  F := X - 1.0;
  { F is very small, below 2^-20 in size: two terms of the series are enough }
  if (($000FFFFF and (2 + HX)) < 3) then
  begin
    { X was a power of 2 }
    if F = 0.0 then
    begin
      if K = 0 then
        Exit(0.0);
      DK := K;
      Exit(DK * D(LN2_HI) + DK * D(LN2_LO));
    end;
    R := F * F * (0.5 - 0.33333333333333333 * F);
    if K = 0 then
      Exit(F - R);
    DK := K;
    Exit(DK * D(LN2_HI) - ((R - DK * D(LN2_LO)) - F));
  end;
  S := F / (2.0 + F);
  DK := K;
  Z := S * S;
  { I or J is negative unless F lies near the end of the range, where another
    way of adding up loses less }
  I := HX - $6147A;
  W := Z * Z;
  J := $6B851 - HX;
  { even and odd terms apart, which modern processors compute at the same time
    }
  T1 := W * (D(Lg2) + W * (D(Lg4) + W * D(Lg6)));
  T2 := Z * (D(Lg1) + W * (D(Lg3) + W * (D(Lg5) + W * D(Lg7))));
  I := I or J;
  R := T2 + T1;
  if I > 0 then
  begin
    HFSQ := 0.5 * F * F;
    if K = 0 then
      Exit(F - (HFSQ - S * (HFSQ + R)));
    Exit(DK * D(LN2_HI) - ((HFSQ - (S * (HFSQ + R) + DK * D(LN2_LO))) - F));
  end;
  { K = 0 needs no share of ln 2 }
  if K = 0 then
    Exit(F - S * (F - R));
  Result := DK * D(LN2_HI) - ((S * (F - R) - DK * D(LN2_LO)) - F);
end;

{ ---- s_log1p.c ---- }
{ ln(1 + X), exact also for an X so small that 1 + X would be rounded to 1 }
function FdLog1p(X: Double): Double;
const
  LN2_HI: QWord = $3FE62E42FEE00000;
  LN2_LO: QWord = $3DEA39EF35793C76;
  { the same coefficients as in FdLog }
  Lp1: QWord = $3FE5555555555593;
  Lp2: QWord = $3FD999999997FA04;
  Lp3: QWord = $3FD2492494229359;
  Lp4: QWord = $3FCC71C51D8E78AF;
  Lp5: QWord = $3FC7466496CB03DE;
  Lp6: QWord = $3FC39A09D078C69F;
  Lp7: QWord = $3FC2F112DF3E5244;
var
  HFSQ, F, C, S, Z, R, U: Double;
  K, HX, HU, AX: LongInt;
begin
  { what the compiler can not see: these are set on every way that uses them }
  F := 0.0;
  C := 0.0;
  HU := 0;
  HX := HighWord(X);
  AX := HX and $7FFFFFFF;
  K := 1;
  { X is below sqrt(2) - 1 }
  if HX < $3FDA827A then
  begin
    { X is -1 or less }
    if AX >= $3FF00000 then
    begin
      { ln 0 is minus infinity }
      if X = -1.0 then
        Exit(D(QWord($FFF0000000000000)));
      { a negative number has no logarithm }
      Exit(D($7FF8000000000000));
    end;
    if AX < $3E200000 then
    begin
      { below 2^-54 the result is X itself, below 2^-29 two terms of the
        series are enough }
      if AX < $3C900000 then
        Exit(X)
      else
        Exit(X - X * X * 0.5);
    end;
    { 1 + X is already between sqrt(2) / 2 and sqrt(2): nothing to take off }
    if (HX > 0) or (HX <= LongInt(LongWord($BFD2BEC4))) then
    begin
      K := 0;
      F := X;
      HU := 1;
    end;
  end;
  if HX >= $7FF00000 then
    Exit(X + X);
  if K <> 0 then
  begin
    { below 2^53 the sum 1 + X may be rounded; C is the part that was lost,
      divided by the sum }
    if HX < $43400000 then
    begin
      U := 1.0 + X;
      HU := HighWord(U);
      K := (HU shr 20) - 1023;
      if K > 0 then
        C := 1.0 - (U - X)
      else
        C := X - (U - 1.0);
      C := C / U;
    end
    { for larger numbers the 1 does not matter }
    else
    begin
      U := X;
      HU := HighWord(U);
      K := (HU shr 20) - 1023;
      C := 0;
    end;
    { U becomes 1 + F with F in the range of the formula, as in FdLog }
    HU := HU and $000FFFFF;
    if HU < $6A09E then
      SetHighWord(U, LongWord(HU or $3FF00000))
    else
    begin
      Inc(K);
      SetHighWord(U, LongWord(HU or $3FE00000));
      HU := ($00100000 - HU) shr 2;
    end;
    F := U - 1.0;
  end;
  HFSQ := 0.5 * F * F;
  { F is very small }
  if HU = 0 then
  begin
    if F = 0.0 then
    begin
      if K = 0 then
        Exit(0.0);
      C := C + K * D(LN2_LO);
      Exit(K * D(LN2_HI) + C);
    end;
    R := HFSQ * (1.0 - 0.66666666666666666 * F);
    if K = 0 then
      Exit(F - R);
    Exit(K * D(LN2_HI) - ((R - (K * D(LN2_LO) + C)) - F));
  end;
  { from here on as in FdLog, with C added to the lower part of ln 2 }
  S := F / (2.0 + F);
  Z := S * S;
  R := Z * (D(Lp1) + Z * (D(Lp2) + Z * (D(Lp3) + Z * (D(Lp4) + Z *
    (D(Lp5) + Z * (D(Lp6) + Z * D(Lp7)))))));
  if K = 0 then
    Exit(F - (HFSQ - S * (HFSQ + R)));
  Result := K * D(LN2_HI) - ((HFSQ - (S * (HFSQ + R) + (K * D(LN2_LO) + C))) - F);
end;

{ ---- s_expm1.c ---- }
{ e^X - 1, exact also for a small X, where the subtraction would leave few
  digits }
function FdExpm1(X: Double): Double;
const
  { above this the result is too large for a Double }
  O_THRESHOLD: QWord = $40862E42FEFA39EF;
  { ln 2 in two parts, and 1 / ln 2 }
  LN2_HI: QWord = $3FE62E42FEE00000;
  LN2_LO: QWord = $3DEA39EF35793C76;
  INVLN2: QWord = $3FF71547652B82FE;
  { the coefficients of the polynomial }
  Q1: QWord = QWord($BFA11111111110F4);
  Q2: QWord = $3F5A01A019FE5585;
  Q3: QWord = QWord($BF14CE199EAADBB7);
  Q4: QWord = $3ED0CFCA86E65239;
  Q5: QWord = QWord($BE8AFDB76E09C32D);
var
  Y, Hi, Lo, C, T, E, HXS, HFX, R1, TwoPK: Double;
  K: LongInt;
  XSB, HX: LongWord;
begin
  C := 0.0;
  HX := LongWord(HighWord(X));
  { the sign alone }
  XSB := HX and $80000000;
  HX := HX and $7FFFFFFF;
  { the size is 56 * ln 2 or more }
  if HX >= $4043687A then
  begin
    if HX >= $40862E42 then
    begin
      if HX >= $7FF00000 then
      begin
        { NaN stays NaN }
        if ((HX and $FFFFF) or LowWord(X)) <> 0 then
          Exit(X + X);
        if XSB = 0 then
          Exit(X)
        else
          Exit(-1.0);
      end;
      if X > D(O_THRESHOLD) then
        Exit(D($7FF0000000000000));
    end;
    { e^X is too small to matter beside the 1 }
    if XSB <> 0 then
      Exit(-1.0);
  end;
  { the same reduction as in FdExp: X = K * ln 2 + R }
  if HX > $3FD62E42 then
  begin
    if HX < $3FF0A2B2 then
    begin
      if XSB = 0 then
      begin
        Hi := X - D(LN2_HI);
        Lo := D(LN2_LO);
        K := 1;
      end
      else
      begin
        Hi := X + D(LN2_HI);
        Lo := -D(LN2_LO);
        K := -1;
      end;
    end
    else
    begin
      if XSB = 0 then
        K := Trunc(D(INVLN2) * X + 0.5)
      else
        K := Trunc(D(INVLN2) * X - 0.5);
      T := K;
      Hi := X - T * D(LN2_HI);
      Lo := T * D(LN2_LO);
    end;
    X := Hi - Lo;
    { what was lost when Lo was taken off }
    C := (Hi - X) - Lo;
  end
  { below 2^-54 the result is X itself }
  else if HX < $3C900000 then
    Exit(X)
  else
    K := 0;
  { the formula for e^R - 1, with E for its correction }
  HFX := 0.5 * X;
  HXS := X * HFX;
  R1 := 1.0 + HXS * (D(Q1) + HXS * (D(Q2) + HXS * (D(Q3) + HXS * (D(Q4) +
    HXS * D(Q5)))));
  T := 3.0 - R1 * HFX;
  E := HXS * ((R1 - T) / (6.0 - X * T));
  { nothing was taken off, so C is 0 }
  if K = 0 then
    Exit(X - (X * E - HXS));
  TwoPK := InsertWords(LongWord($3FF + K) shl 20, 0);
  E := (X * (E - C) - C);
  E := E - HXS;
  { the cases by K: which order of adding loses the fewest digits }
  if K = -1 then
    Exit(0.5 * (X - E) - 0.5);
  if K = 1 then
  begin
    if X < -0.25 then
      Exit(-2.0 * (E - (X + 0.5)))
    else
      Exit(1.0 + 2.0 * (X - E));
  end;
  { far from 1: e^X first, and then 1 less }
  if (K <= -2) or (K > 56) then
  begin
    Y := 1.0 - (E - X);
    { 2^1024 does not fit a Double, so it is done in two steps }
    if K = 1024 then
      Y := Y * 2.0 * D($7FE0000000000000)
    else
      Y := Y * TwoPK;
    Exit(Y - 1.0);
  end;
  T := 1.0;
  if K < 20 then
  begin
    { 1 - 2^-K }
    SetHighWord(T, LongWord($3FF00000 - ($200000 shr K)));
    Y := T - (E - X);
    Y := Y * TwoPK;
  end
  else
  begin
    { 2^-K }
    SetHighWord(T, LongWord(($3FF - K) shl 20));
    Y := X - (E + T);
    Y := Y + 1.0;
    Y := Y * TwoPK;
  end;
  Result := Y;
end;

{ ---- s_atan.c ---- }
{ The arc tangent. X is brought near 0 with the arc tangent of 0.5, 1, 1.5 or
  infinity, which is added again at the end }
function FdAtan(X: Double): Double;
const
  { those four values, each in two parts }
  AtanHi: array[0..3] of QWord = ($3FDDAC670561BB4F, $3FE921FB54442D18,
    $3FEF730BD281F69B, $3FF921FB54442D18);
  AtanLo: array[0..3] of QWord = ($3C7A2B7F222F65E2, $3C81A62633145C07,
    $3C7007887AF0CBBD, $3C91A62633145C07);
  { the coefficients of the polynomial }
  AT: array[0..10] of QWord = ($3FD555555555550D, QWord($BFC999999998EBC4),
    $3FC24924920083FF, QWord($BFBC71C6FE231671), $3FB745CDC54C206E,
    QWord($BFB3B0F2AF749A6D), $3FB10D66A0D03D51, QWord($BFADDE2D52DEFD9A),
    $3FA97B4B24760DEB, QWord($BFA2B4442C6A6C2F), $3F90AD3AE322DA11);
var
  W, S1, S2, Z: Double;
  IX, HX, ID: LongInt;
begin
  HX := HighWord(X);
  IX := HX and $7FFFFFFF;
  { from 2^66 on the result is pi / 2 }
  if IX >= $44100000 then
  begin
    if (IX > $7FF00000) or ((IX = $7FF00000) and (LowWord(X) <> 0)) then
      Exit(X + X);
    if HX > 0 then
      Exit(D(AtanHi[3]) + D(AtanLo[3]))
    else
      Exit(-D(AtanHi[3]) - D(AtanLo[3]));
  end;
  { below 0.4375 nothing is taken off }
  if IX < $3FDC0000 then
  begin
    { below 2^-27 the result is X itself }
    if IX < $3E400000 then
      Exit(X);
    { marks that nothing was taken off }
    ID := -1;
  end
  else
  begin
    X := Abs(X);
    { below 1.1875 }
    if IX < $3FF30000 then
    begin
      { below 0.6875: compared with 0.5, otherwise with 1 }
      if IX < $3FE60000 then
      begin
        ID := 0;
        X := (2.0 * X - 1.0) / (2.0 + X);
      end
      else
      begin
        ID := 1;
        X := (X - 1.0) / (X + 1.0);
      end;
    end
    else
    begin
      { below 2.4375: compared with 1.5, otherwise with infinity }
      if IX < $40038000 then
      begin
        ID := 2;
        X := (X - 1.5) / (1.0 + 1.5 * X);
      end
      else
      begin
        ID := 3;
        X := -1.0 / X;
      end;
    end;
  end;
  Z := X * X;
  W := Z * Z;
  { odd and even terms apart }
  S1 := Z * (D(AT[0]) + W * (D(AT[2]) + W * (D(AT[4]) + W * (D(AT[6]) +
    W * (D(AT[8]) + W * D(AT[10]))))));
  S2 := W * (D(AT[1]) + W * (D(AT[3]) + W * (D(AT[5]) + W * (D(AT[7]) +
    W * D(AT[9])))));
  if ID < 0 then
    Exit(X - X * (S1 + S2));
  Z := D(AtanHi[ID]) - ((X * (S1 + S2) - D(AtanLo[ID])) - X);
  { the arc tangent of -X is that of X with the other sign }
  if HX < 0 then
    Result := -Z
  else
    Result := Z;
end;

{ ---- e_hypot.c ---- }
{ The square root of X * X + Y * Y, without overflow on the way and with an
  error below one unit in the last place }
function FdHypot(X, Y: Double): Double;
var
  A, B, T1, T2, Y1, Y2, W: Double;
  J, K, HA, HB: LongInt;
begin
  HA := HighWord(X) and $7FFFFFFF;
  HB := HighWord(Y) and $7FFFFFFF;
  { A is the larger one }
  if HB > HA then
  begin
    A := Y;
    B := X;
    J := HA;
    HA := HB;
    HB := J;
  end
  else
  begin
    A := X;
    B := Y;
  end;
  A := Abs(A);
  B := Abs(B);
  { more than 2^60 times larger: the other one does not matter }
  if (HA - HB) > $3C00000 then
    Exit(A + B);
  K := 0;
  { above 2^500 the square might be too large }
  if HA > $5F300000 then
  begin
    { infinity wins, even over NaN; otherwise NaN }
    if HA >= $7FF00000 then
    begin
      W := Abs(X + 0.0) - Abs(Y + 0);
      if ((HA and $FFFFF) or LongInt(LowWord(A))) = 0 then
        W := A;
      if ((HB xor $7FF00000) or LongInt(LowWord(B))) = 0 then
        W := B;
      Exit(W);
    end;
    { both are made smaller by 2^600, which K remembers }
    Dec(HA, $25800000);
    Dec(HB, $25800000);
    Inc(K, 600);
    SetHighWord(A, LongWord(HA));
    SetHighWord(B, LongWord(HB));
  end;
  { below 2^-500 the square might be too small }
  if HB < $20B00000 then
  begin
    { a subnormal number or 0: 2^1022 as the factor }
    if HB <= $000FFFFF then
    begin
      if (HB or LongInt(LowWord(B))) = 0 then
        Exit(A);
      T1 := InsertWords($7FD00000, 0);
      B := B * T1;
      A := A * T1;
      Dec(K, 1022);
    end
    else
    begin
      Inc(HA, $25800000);
      Inc(HB, $25800000);
      Dec(K, 600);
      SetHighWord(A, LongWord(HA));
      SetHighWord(B, LongWord(HB));
    end;
  end;
  { two formulas, depending on whether A is more than twice as large as B. The
    numbers are split, so that the largest products are exact }
  W := A - B;
  if W > B then
  begin
    T1 := InsertWords(LongWord(HA), 0);
    T2 := A - T1;
    W := System.Sqrt(T1 * T1 - (B * (-B) - T2 * (A + T1)));
  end
  else
  begin
    A := A + A;
    Y1 := InsertWords(LongWord(HB), 0);
    Y2 := B - Y1;
    T1 := InsertWords(LongWord(HA + $00100000), 0);
    T2 := A - T1;
    W := System.Sqrt(T1 * Y1 - (W * (-W) - (T1 * Y2 + T2 * B)));
  end;
  { the factor is taken back }
  if K <> 0 then
    Result := InsertWords(LongWord((1023 + K) shl 20), 0) * W
  else
    Result := W;
end;

{ ---- k_sin.c / k_cos.c / k_tan.c ---- }
{ The sine between -pi/4 and pi/4. Y is the part of the angle that did not fit
  into X; IY = 0 says that there is none }
function FdKernelSin(X, Y: Double; IY: LongInt): Double;
const
  { the coefficients of the polynomial }
  S1: QWord = QWord($BFC5555555555549);
  S2: QWord = $3F8111111110F8A6;
  S3: QWord = QWord($BF2A01A019C161D5);
  S4: QWord = $3EC71DE357B1FE7D;
  S5: QWord = QWord($BE5AE5E68A2B9CEB);
  S6: QWord = $3DE5D93A5ACFD57C;
var
  Z, R, V, W: Double;
begin
  Z := X * X;
  W := Z * Z;
  R := D(S2) + Z * (D(S3) + Z * D(S4)) + Z * W * (D(S5) + Z * D(S6));
  V := Z * X;
  if IY = 0 then
    Result := X + V * (D(S1) + Z * R)
  else
    Result := X - ((Z * (0.5 * Y - V * R) - Y) - V * D(S1));
end;

{ The cosine between -pi/4 and pi/4; Y as in FdKernelSin }
function FdKernelCos(X, Y: Double): Double;
const
  { the coefficients of the polynomial }
  C1: QWord = $3FA555555555554C;
  C2: QWord = QWord($BF56C16C16C15177);
  C3: QWord = $3EFA01A019CB1590;
  C4: QWord = QWord($BE927E4F809C52AD);
  C5: QWord = $3E21EE9EBDB4B1C4;
  C6: QWord = QWord($BDA8FAE9BE8838D4);
var
  HZ, Z, R, W: Double;
begin
  Z := X * X;
  W := Z * Z;
  R := Z * (D(C1) + Z * (D(C2) + Z * D(C3))) + W * W * (D(C4) + Z *
    (D(C5) + Z * D(C6)));
  HZ := 0.5 * Z;
  { 1 - Z / 2 is the main part; what is lost in it is added with the rest }
  W := 1.0 - HZ;
  Result := W + (((1.0 - W) - HZ) + (Z * R - X * Y));
end;

{ The tangent between -pi/4 and pi/4, or with IY = -1 the value of -1 /
  tangent; Y as in FdKernelSin }
function FdKernelTan(X, Y: Double; IY: LongInt): Double;
const
  { the coefficients of the polynomial }
  T: array[0..12] of QWord = ($3FD5555555555563, $3FC111111110FE7A,
    $3FABA1BA1BB341FE, $3F9664F48406D637, $3F8226E3E96E8493,
    $3F6D6D22C9560328, $3F57DBC8FEE08315, $3F4344D8F2F26501,
    $3F3026F71A8D1068, $3F147E88A03792A6, $3F12B80F32F0A7E9,
    QWord($BEF375CBDB605373), $3EFB2A7074BF7AD4);
  { pi / 4 in two parts }
  PIO4: QWord = $3FE921FB54442D18;
  PIO4LO: QWord = $3C81A62633145C07;
var
  Z, R, V, W, S, A, TT: Double;
  IX, HX: LongInt;
begin
  HX := HighWord(X);
  IX := HX and $7FFFFFFF;
  { above 0.6744 the polynomial is not good enough: it takes the distance from
    pi / 4 instead }
  if IX >= $3FE59428 then
  begin
    if HX < 0 then
    begin
      X := -X;
      Y := -Y;
    end;
    Z := D(PIO4) - X;
    W := D(PIO4LO) - Y;
    X := Z + W;
    Y := 0.0;
  end;
  Z := X * X;
  W := Z * Z;
  { odd and even terms apart }
  R := D(T[1]) + W * (D(T[3]) + W * (D(T[5]) + W * (D(T[7]) + W * (D(T[9]) +
    W * D(T[11])))));
  V := Z * (D(T[2]) + W * (D(T[4]) + W * (D(T[6]) + W * (D(T[8]) +
    W * (D(T[10]) + W * D(T[12]))))));
  S := Z * X;
  R := Y + Z * (S * (R + V) + Y);
  R := R + D(T[0]) * S;
  W := X + R;
  { back from the distance, with the sign that X had }
  if IX >= $3FE59428 then
  begin
    V := IY;
    Exit((1 - ((HX shr 30) and 2)) * (V - 2.0 * (X - (W * W / (W + V) - R))));
  end;
  if IY = 1 then
    Exit(W);
  { -1 / W with more digits than one division gives: Z and TT are short
    numbers, whose product is exact }
  Z := W;
  SetLowWord(Z, 0);
  V := R - (Z - X);
  A := -1.0 / W;
  TT := A;
  SetLowWord(TT, 0);
  S := 1.0 + TT * Z;
  Result := TT + A * (S + TT * V);
end;

{ ---- k_rem_pio2.c (double precision only, prec = 1) ---- }
const
  { 2 / pi in pieces of 24 bits: enough for the largest Double }
  IPIO2: array[0..65] of LongInt = (
    $A2F983, $6E4E44, $1529FC, $2757D1, $F534DD, $C0DB62,
    $95993C, $439041, $FE5163, $ABDEBB, $C561B7, $246E3A,
    $424DD2, $E00649, $2EEA09, $D1921C, $FE1DEB, $1CB129,
    $A73EE8, $8235F5, $2EBB44, $84E99C, $7026B4, $5F7E41,
    $3991D6, $398353, $39F49C, $845F8B, $BDF928, $3B1FF8,
    $97FFDE, $05980F, $EF2F11, $8B5A0A, $6D1F6D, $367ECF,
    $27CB09, $B74F46, $3F669E, $5FEA2D, $7527BA, $C7EBE5,
    $F17B3D, $0739F7, $8A5292, $EA6BFB, $5FB11F, $8D5D08,
    $560330, $46FC7B, $6BABF0, $CFBC20, $9AF436, $1DA9E3,
    $91615E, $E61B08, $659985, $5F14A0, $68408D, $FFD880,
    $4D7327, $310606, $1556CA, $73A8C9, $60E27B, $C08C6B);
  { pi / 2 in pieces of 24 bits }
  PIO2T: array[0..7] of QWord = ($3FF921FB40000000, $3E74442D00000000,
    $3CF8469880000000, $3B78CC5160000000, $39F01B8380000000,
    $387A252040000000, $36E3822280000000, $3569F31D00000000);

{ X less the nearest multiple of pi / 2, for large numbers, by the method of
  Payne and Hanek. X holds the number in up to three pieces of 24 bits with
  the exponent E0. The rest comes in two parts in Y, and the result is the
  last three bits of the multiple }
function FdKernelRemPio2(const X: array of Double; var Y: array of Double;
  E0, NX: LongInt): LongInt;
const
  TWO24 = 16777216.0;
  TWON24 = 5.9604644775390625E-8;
var
  JZ, JX, JV, JP, JK, Carry, N, I, J, K, M, Q0, IH: LongInt;
  IQ: array[0..19] of LongInt;
  Z, FW: Double;
  F, FQ, Q: array[0..19] of Double;
  Recompute: Boolean;
begin
  { the number of pieces of 2 / pi to begin with }
  JK := 4; { init_jk[1] }
  JP := JK;
  JX := NX - 1;
  { the first piece that matters: those before it only give multiples of 8,
    that is, whole turns }
  JV := (E0 - 3) div 24;
  if JV < 0 then
    JV := 0;
  { the exponent that belongs to Q[0] }
  Q0 := E0 - 24 * (JV + 1);
  J := JV - JX;
  M := JX + JK;
  { the pieces of 2 / pi that are needed, with zeros in front }
  for I := 0 to M do
  begin
    if J < 0 then
      F[I] := 0.0
    else
      F[I] := IPIO2[J];
    Inc(J);
  end;
  { the products of X and 2 / pi, piece by piece }
  for I := 0 to JK do
  begin
    FW := 0.0;
    for J := 0 to JX do
      FW := FW + X[J] * F[JX + I - J];
    Q[I] := FW;
  end;
  { the pieces in use; more are taken if they are not enough }
  JZ := JK;
  repeat
    Recompute := False;
    { the sum becomes whole numbers of 24 bits in IQ, the lowest first }
    I := 0;
    J := JZ;
    Z := Q[JZ];
    while J > 0 do
    begin
      FW := Trunc(TWON24 * Z);
      IQ[I] := Trunc(Z - TWO24 * FW);
      Z := Q[J - 1] + FW;
      Inc(I);
      Dec(J);
    end;
    { the whole part, of which only the remainder by 8 is of interest }
    Z := FdScalbn(Z, Q0);
    Z := Z - 8.0 * Int(Z * 0.125);
    N := Trunc(Z);
    Z := Z - N;
    IH := 0;
    { bits of the whole part that are still in the last piece }
    if Q0 > 0 then
    begin
      I := IQ[JZ - 1] shr (24 - Q0);
      Inc(N, I);
      Dec(IQ[JZ - 1], I shl (24 - Q0));
      { IH above 0: the fraction is a half or more }
      IH := IQ[JZ - 1] shr (23 - Q0);
    end
    else if Q0 = 0 then
      IH := IQ[JZ - 1] shr 23
    else if Z >= 0.5 then
      IH := 2;
    { then the next multiple is nearer: N goes up, and the fraction becomes 1
      less the fraction }
    if IH > 0 then
    begin
      Inc(N);
      Carry := 0;
      { this subtraction, piece by piece; Carry is set after the first piece
        that is not 0 }
      for I := 0 to JZ - 1 do
      begin
        J := IQ[I];
        if Carry = 0 then
        begin
          if J <> 0 then
          begin
            Carry := 1;
            IQ[I] := $1000000 - J;
          end;
        end
        else
          IQ[I] := $FFFFFF - J;
      end;
      { the bits that belong to the whole part are removed }
      if Q0 > 0 then
        case Q0 of
          1: IQ[JZ - 1] := IQ[JZ - 1] and $7FFFFF;
          2: IQ[JZ - 1] := IQ[JZ - 1] and $3FFFFF;
        end;
      if IH = 2 then
      begin
        Z := 1.0 - Z;
        if Carry <> 0 then
          Z := Z - FdScalbn(1.0, Q0);
      end;
    end;
    { all leading digits have cancelled: too few pieces may have been used }
    if Z = 0.0 then
    begin
      J := 0;
      for I := JZ - 1 downto JK do
        J := J or IQ[I];
      { there is nothing in the additional pieces either: as many more as
        there are zeros }
      if J = 0 then
      begin
        K := 1;
        while IQ[JK - K] = 0 do
          Inc(K);
        for I := JZ + 1 to JZ + K do
        begin
          F[JX + I] := IPIO2[JV + I];
          FW := 0.0;
          for J := 0 to JX do
            FW := FW + X[J] * F[JX + I - J];
          Q[I] := FW;
        end;
        Inc(JZ, K);
        Recompute := True;
      end;
    end;
  until not Recompute;
  { pieces of zero at the end are dropped }
  if Z = 0.0 then
  begin
    Dec(JZ);
    Dec(Q0, 24);
    while IQ[JZ] = 0 do
    begin
      Dec(JZ);
      Dec(Q0, 24);
    end;
  end
  else
  begin
    { what is left in Z becomes one or two further pieces }
    Z := FdScalbn(Z, -Q0);
    if Z >= TWO24 then
    begin
      FW := Trunc(TWON24 * Z);
      IQ[JZ] := Trunc(Z - TWO24 * FW);
      Inc(JZ);
      Inc(Q0, 24);
      IQ[JZ] := Trunc(FW);
    end
    else
      IQ[JZ] := Trunc(Z);
  end;
  { the whole numbers become numbers with their exponents again }
  FW := FdScalbn(1.0, Q0);
  for I := JZ downto 0 do
  begin
    Q[I] := FW * IQ[I];
    FW := FW * TWON24;
  end;
  { the fraction times pi / 2, in pieces }
  for I := JZ downto 0 do
  begin
    FW := 0.0;
    K := 0;
    while (K <= JP) and (K <= JZ - I) do
    begin
      FW := FW + D(PIO2T[K]) * Q[I + K];
      Inc(K);
    end;
    FQ[JZ - I] := FW;
  end;
  { added up from the smallest, so that little is lost }
  FW := 0.0;
  for I := JZ downto 0 do
    FW := FW + FQ[I];
  { for a fraction that was turned over the sign is the other one }
  if IH = 0 then
    Y[0] := FW
  else
    Y[0] := -FW;
  { the part that did not fit into Y[0] }
  FW := FQ[0] - FW;
  for I := 1 to JZ do
    FW := FW + FQ[I];
  if IH = 0 then
    Y[1] := FW
  else
    Y[1] := -FW;
  { the sine and the cosine only need the quarter of the turn }
  Result := N and 7;
end;

{ ---- e_rem_pio2.c ---- }
{ X less the nearest multiple of pi / 2, as Y0 + Y1. The result is the
  multiple; for large numbers only its last bits }
function FdRemPio2(X: Double; out Y0, Y1: Double): LongInt;
const
  { 2 / pi }
  INVPIO2: QWord = $3FE45F306DC9C883;
  { pi / 2 in parts: each first one is short, so that its product with a
    multiple is exact, and the one with T is all that is missing behind it }
  PIO2_1: QWord = $3FF921FB54400000;
  PIO2_1T: QWord = $3DD0B4611A626331;
  PIO2_2: QWord = $3DD0B4611A600000;
  PIO2_2T: QWord = $3BA3198A2E037073;
  PIO2_3: QWord = $3BA3198A2E000000;
  PIO2_3T: QWord = $397B839A252049C1;
  TWO24 = 16777216.0;
var
  Z, W, T, R, FN: Double;
  TX: array[0..2] of Double;
  TY: array[0..1] of Double;
  E0, I, J, NX, N, IX, HX: LongInt;
  Low: LongWord;
  High: LongInt;

  { for numbers up to about 2^20 * pi / 2 }
  function Medium: LongInt;
  begin
    { fn = rnint(x*invpio2): round to nearest even via 0x1.8p52 }
    FN := (X * D(INVPIO2) + 6755399441055744.0) - 6755399441055744.0;
    N := Trunc(FN);
    { the first try; it is good to 85 bits }
    R := X - FN * D(PIO2_1);
    W := FN * D(PIO2_1T);
    J := IX shr 20;
    Y0 := R - W;
    High := HighWord(Y0);
    I := J - ((High shr 20) and $7FF);
    { more than 16 bits have cancelled: the second part of pi / 2 is needed }
    if I > 16 then
    begin
      T := R;
      W := FN * D(PIO2_2);
      R := T - W;
      W := FN * D(PIO2_2T) - ((T - R) - W);
      Y0 := R - W;
      High := HighWord(Y0);
      I := J - ((High shr 20) and $7FF);
      { more than 49 bits have cancelled: the third part, enough for every
        number of this size }
      if I > 49 then
      begin
        T := R;
        W := FN * D(PIO2_3);
        R := T - W;
        W := FN * D(PIO2_3T) - ((T - R) - W);
        Y0 := R - W;
      end;
    end;
    { what did not fit into Y0 }
    Y1 := (R - Y0) - W;
    Result := N;
  end;

begin
  HX := HighWord(X);
  IX := HX and $7FFFFFFF;
  { up to about 5 * pi / 4: the multiple is known without a division }
  if IX <= $400F6A7A then
  begin
    { near pi / 2 or pi most digits cancel, so the careful way }
    if (IX and $FFFFF) = $921FB then
      Exit(Medium);
    { up to about 3 * pi / 4: once }
    if IX <= $4002D97C then
    begin
      if HX > 0 then
      begin
        Z := X - D(PIO2_1);
        Y0 := Z - D(PIO2_1T);
        Y1 := (Z - Y0) - D(PIO2_1T);
        Exit(1);
      end;
      Z := X + D(PIO2_1);
      Y0 := Z + D(PIO2_1T);
      Y1 := (Z - Y0) + D(PIO2_1T);
      Exit(-1);
    end;
    { twice }
    if HX > 0 then
    begin
      Z := X - 2 * D(PIO2_1);
      Y0 := Z - 2 * D(PIO2_1T);
      Y1 := (Z - Y0) - 2 * D(PIO2_1T);
      Exit(2);
    end;
    Z := X + 2 * D(PIO2_1);
    Y0 := Z + 2 * D(PIO2_1T);
    Y1 := (Z - Y0) + 2 * D(PIO2_1T);
    Exit(-2);
  end;
  { up to about 9 * pi / 4 }
  if IX <= $401C463B then
  begin
    { up to about 7 * pi / 4: three times }
    if IX <= $4015FDBC then
    begin
      { near 3 * pi / 2, the careful way }
      if IX = $4012D97C then
        Exit(Medium);
      if HX > 0 then
      begin
        Z := X - 3 * D(PIO2_1);
        Y0 := Z - 3 * D(PIO2_1T);
        Y1 := (Z - Y0) - 3 * D(PIO2_1T);
        Exit(3);
      end;
      Z := X + 3 * D(PIO2_1);
      Y0 := Z + 3 * D(PIO2_1T);
      Y1 := (Z - Y0) + 3 * D(PIO2_1T);
      Exit(-3);
    end;
    { near 2 * pi, the careful way }
    if IX = $401921FB then
      Exit(Medium);
    { four times }
    if HX > 0 then
    begin
      Z := X - 4 * D(PIO2_1);
      Y0 := Z - 4 * D(PIO2_1T);
      Y1 := (Z - Y0) - 4 * D(PIO2_1T);
      Exit(4);
    end;
    Z := X + 4 * D(PIO2_1);
    Y0 := Z + 4 * D(PIO2_1T);
    Y1 := (Z - Y0) + 4 * D(PIO2_1T);
    Exit(-4);
  end;
  { not too large for whole multiples in a Double }
  if IX < $413921FB then
    Exit(Medium);
  { infinity and NaN give NaN }
  if IX >= $7FF00000 then
  begin
    Y0 := X - X;
    Y1 := Y0;
    Exit(0);
  end;
  Low := LowWord(X);
  { X is cut into three pieces of 24 bits for the method for large numbers }
  E0 := (IX shr 20) - 1046;
  Z := InsertWords(LongWord(IX - (E0 shl 20)), Low);
  for I := 0 to 1 do
  begin
    TX[I] := Trunc(Z);
    Z := (Z - TX[I]) * TWO24;
  end;
  TX[2] := Z;
  { zeros at the end are left out }
  NX := 3;
  while TX[NX - 1] = 0.0 do
    Dec(NX);
  N := FdKernelRemPio2(TX, TY, E0, NX);
  { the size was reduced; a negative X turns the signs }
  if HX < 0 then
  begin
    Y0 := -TY[0];
    Y1 := -TY[1];
    Exit(-N);
  end;
  Y0 := TY[0];
  Y1 := TY[1];
  Result := N;
end;

{ ---- s_sin.c / s_cos.c / s_tan.c ---- }
{ The sine of an angle in radians }
function FdSin(X: Double): Double;
var
  Y0, Y1: Double;
  N, IX: LongInt;
begin
  IX := HighWord(X) and $7FFFFFFF;
  { up to pi / 4 nothing has to be taken off }
  if IX <= $3FE921FB then
  begin
    { below 2^-26 the sine is the angle itself }
    if IX < $3E500000 then
      if Trunc(X) = 0 then
        Exit(X);
    Exit(FdKernelSin(X, 0.0, 0));
  end;
  { infinity and NaN give NaN }
  if IX >= $7FF00000 then
    Exit(X - X);
  N := FdRemPio2(X, Y0, Y1);
  { each quarter of a turn has its own formula }
  case N and 3 of
    0: Result := FdKernelSin(Y0, Y1, 1);
    1: Result := FdKernelCos(Y0, Y1);
    2: Result := -FdKernelSin(Y0, Y1, 1);
  else
    Result := -FdKernelCos(Y0, Y1);
  end;
end;

{ The cosine of an angle in radians }
function FdCos(X: Double): Double;
var
  Y0, Y1: Double;
  N, IX: LongInt;
begin
  IX := HighWord(X) and $7FFFFFFF;
  { up to pi / 4 nothing has to be taken off }
  if IX <= $3FE921FB then
  begin
    { below about 2^-27 the cosine is 1 }
    if IX < $3E46A09E then
      if Trunc(X) = 0 then
        Exit(1.0);
    Exit(FdKernelCos(X, 0.0));
  end;
  { infinity and NaN give NaN }
  if IX >= $7FF00000 then
    Exit(X - X);
  N := FdRemPio2(X, Y0, Y1);
  { each quarter of a turn has its own formula }
  case N and 3 of
    0: Result := FdKernelCos(Y0, Y1);
    1: Result := -FdKernelSin(Y0, Y1, 1);
    2: Result := -FdKernelCos(Y0, Y1);
  else
    Result := FdKernelSin(Y0, Y1, 1);
  end;
end;

{ The tangent of an angle in radians }
function FdTan(X: Double): Double;
var
  Y0, Y1: Double;
  N, IX: LongInt;
begin
  IX := HighWord(X) and $7FFFFFFF;
  { up to pi / 4 nothing has to be taken off }
  if IX <= $3FE921FB then
  begin
    { below 2^-27 the tangent is the angle itself }
    if IX < $3E400000 then
      if Trunc(X) = 0 then
        Exit(X);
    Exit(FdKernelTan(X, 0.0, 1));
  end;
  { infinity and NaN give NaN }
  if IX >= $7FF00000 then
    Exit(X - X);
  N := FdRemPio2(X, Y0, Y1);
  { 1 for an even multiple of pi / 2, -1 for an odd one, where the tangent is
    -1 divided by the other one }
  Result := FdKernelTan(Y0, Y1, 1 - ((N and 1) shl 1));
end;
