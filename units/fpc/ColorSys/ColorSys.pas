unit ColorSys;

{ ColorSys - Free Pascal port of Python's colorsys module.

  Translated from CPython Lib/colorsys.py (3.12 branch,
  SHA 40533a4): conversion functions between RGB and the YIQ, HLS
  and HSV color systems, transliterated with structure and
  formulas unchanged. All inputs and outputs are triples of
  doubles in [0.0..1.0] (except I and Q, which cover a slightly
  larger range); inputs outside the valid range may produce
  invalid outputs, as in CPython.

  Documented FPC adaptations:
    - CPython returns tuples; this port uses out parameters.
    - CPython snake_case names map to PascalCase (RgbToHsv,
      YiqToRgb, ...); module constants ONE_THIRD/ONE_SIXTH/
      TWO_THIRD are exposed as OneThird/OneSixth/TwoThird.
    - Python's float % 1.0 (sign of divisor) and int % 6 semantics
      are reproduced explicitly (mod1 / PythonMod6 below), since
      Pascal mod/fmod differ for negative operands; int(h*6)
      truncation is preserved via Trunc. The private _v helper is
      named vform. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Math;

const
  { Decimal literals (round-trip reprs). Without the project-wide
    MINFPCONSTPREC directive above, FPC would fold 1.0/3.0-style
    constant expressions to Single precision; literals are exact. }
  OneThird: Double = 0.3333333333333333;
  OneSixth: Double = 0.16666666666666666;
  TwoThird: Double = 0.6666666666666666;

procedure RgbToYiq(R, G, B: Double; out Y, I, Q: Double);
procedure YiqToRgb(Y, I, Q: Double; out R, G, B: Double);
procedure RgbToHls(R, G, B: Double; out H, L, S: Double);
procedure HlsToRgb(H, L, S: Double; out R, G, B: Double);
procedure RgbToHsv(R, G, B: Double; out H, S, V: Double);
procedure HsvToRgb(H, S, V: Double; out R, G, B: Double);

implementation

function mod1(X: Double): Double;
{ Python float % 1.0: result in [0,1) for finite X. }
begin
  Result := X - Floor(X);
end;

function vform(M1, M2, Hue: Double): Double;
{ Transliteration of _v. }
begin
  { the hue is an angle, so it starts again at 1 }
  Hue := mod1(Hue);
  { up between the two values, stay at the top, down again, stay at the bottom
    }
  if Hue < OneSixth then
    Exit(M1 + (M2 - M1) * Hue * 6.0);
  if Hue < 0.5 then
    Exit(M2);
  if Hue < TwoThird then
    Exit(M1 + (M2 - M1) * (TwoThird - Hue) * 6.0);
  Result := M1;
end;

procedure RgbToYiq(R, G, B: Double; out Y, I, Q: Double);
begin
  { the brightness, with green counting most for the eye }
  Y := 0.30 * R + 0.59 * G + 0.11 * B;
  I := 0.74 * (R - Y) - 0.27 * (B - Y);
  Q := 0.48 * (R - Y) + 0.41 * (B - Y);
end;

procedure YiqToRgb(Y, I, Q: Double; out R, G, B: Double);
begin
  { the inverse of the matrix above }
  R := Y + 0.9468822170900693 * I + 0.6235565819861433 * Q;
  G := Y - 0.27478764629897834 * I - 0.6356910791873801 * Q;
  B := Y - 1.1085450346420322 * I + 1.7090069284064666 * Q;

  { rounding can leave the range from 0 to 1 }
  if R < 0.0 then
    R := 0.0;
  if G < 0.0 then
    G := 0.0;
  if B < 0.0 then
    B := 0.0;
  if R > 1.0 then
    R := 1.0;
  if G > 1.0 then
    G := 1.0;
  if B > 1.0 then
    B := 1.0;
end;

procedure RgbToHls(R, G, B: Double; out H, L, S: Double);
var
  MaxC, MinC, SumC, RangeC, Rc, Gc, Bc: Double;
begin
  MaxC := Max(R, Max(G, B));
  MinC := Min(R, Min(G, B));
  SumC := MaxC + MinC;
  RangeC := MaxC - MinC;
  { the lightness lies in the middle between the largest and the smallest part
    }
  L := SumC / 2.0;
  { a shade of grey has no hue }
  if MinC = MaxC then
  begin
    H := 0.0;
    S := 0.0;
    Exit;
  end;
  if L <= 0.5 then
    S := RangeC / SumC
  else
    S := RangeC / (2.0 - MaxC - MinC);  { Not always 2.0-SumC: gh-106498 }
  { how far each part is away from the largest one }
  Rc := (MaxC - R) / RangeC;
  Gc := (MaxC - G) / RangeC;
  Bc := (MaxC - B) / RangeC;
  { the largest part gives the third of the circle, the others the place in it
    }
  if R = MaxC then
    H := Bc - Gc
  else if G = MaxC then
    H := 2.0 + Rc - Bc
  else
    H := 4.0 + Gc - Rc;
  { from sixths of the circle to 0 to 1 }
  H := mod1(H / 6.0);
end;

procedure HlsToRgb(H, L, S: Double; out R, G, B: Double);
var
  M1, M2: Double;
begin
  { a shade of grey }
  if S = 0.0 then
  begin
    R := L;
    G := L;
    B := L;
    Exit;
  end;
  { the largest and the smallest value of the three parts }
  if L <= 0.5 then
    M2 := L * (1.0 + S)
  else
    M2 := L + S - (L * S);
  M1 := 2.0 * L - M2;
  { each part is a third of the circle away from the next }
  R := vform(M1, M2, H + OneThird);
  G := vform(M1, M2, H);
  B := vform(M1, M2, H - OneThird);
end;

procedure RgbToHsv(R, G, B: Double; out H, S, V: Double);
var
  MaxC, MinC, RangeC, Rc, Gc, Bc: Double;
begin
  MaxC := Max(R, Max(G, B));
  MinC := Min(R, Min(G, B));
  RangeC := MaxC - MinC;
  V := MaxC;
  { a shade of grey has no hue }
  if MinC = MaxC then
  begin
    H := 0.0;
    S := 0.0;
    Exit;
  end;
  { the saturation is relative to the brightest part }
  S := RangeC / MaxC;
  Rc := (MaxC - R) / RangeC;
  Gc := (MaxC - G) / RangeC;
  Bc := (MaxC - B) / RangeC;
  { the largest part gives the third of the circle, the others the place in it
    }
  if R = MaxC then
    H := Bc - Gc
  else if G = MaxC then
    H := 2.0 + Rc - Bc
  else
    H := 4.0 + Gc - Rc;
  H := mod1(H / 6.0);
end;

procedure HsvToRgb(H, S, V: Double; out R, G, B: Double);
var
  I, I6: Integer;
  F, P, Q, T: Double;
begin
  if S = 0.0 then
  begin
    R := V;
    G := V;
    B := V;
    Exit;
  end;
  { which sixth of the circle, and how far into it }
  I := Trunc(H * 6.0);  { assume int() truncates, as in CPython }
  F := (H * 6.0) - I;
  { the lowest part, the falling one and the rising one }
  P := V * (1.0 - S);
  Q := V * (1.0 - S * F);
  T := V * (1.0 - S * (1.0 - F));
  I6 := I mod 6;  { Python % 6: remainder in [0,6) even for negative I }
  if I6 < 0 then
    Inc(I6, 6);
  case I6 of
    0: begin R := V; G := T; B := P; end;
    1: begin R := Q; G := V; B := P; end;
    2: begin R := P; G := V; B := T; end;
    3: begin R := P; G := Q; B := V; end;
    4: begin R := T; G := P; B := V; end;
  else
    begin R := V; G := P; B := Q; end;
  end;
end;

end.
