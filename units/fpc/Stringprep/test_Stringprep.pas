program test_Stringprep;

{ Console test runner for Stringprep. Expected counts
  and spot values from real CPython 3.12 stringprep
  probed 2026-12-13 (unicodedata 3.2.0 frozen tables).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Stringprep;

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

function BitsOf(Cp: Integer): string;
  procedure AddBit(B: Boolean);
  begin
    if B then
      Result := Result + '1'
    else
      Result := Result + '0';
  end;
begin
  Result := '';
  AddBit(InTableA1(Cp));
  AddBit(InTableB1(Cp));
  AddBit(InTableC11(Cp));
  AddBit(InTableC12(Cp));
  AddBit(InTableC11C12(Cp));
  AddBit(InTableC21(Cp));
  AddBit(InTableC22(Cp));
  AddBit(InTableC21C22(Cp));
  AddBit(InTableC3(Cp));
  AddBit(InTableC4(Cp));
  AddBit(InTableC5(Cp));
  AddBit(InTableC6(Cp));
  AddBit(InTableC7(Cp));
  AddBit(InTableC8(Cp));
  AddBit(InTableC9(Cp));
  AddBit(InTableD1(Cp));
  AddBit(InTableD2(Cp));
end;

function Utf8Of(Cp: Integer): string;
begin
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) +
      Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) +
      Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) +
      Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F));
end;

procedure CheckBits(Cp: Integer; const Exp: string);
begin
  Check(BitsOf(Cp) = Exp,
    Format('bits %x (expected %s, got %s)', [Cp, Exp, BitsOf(Cp)]));
end;

function CountOf(Kind: Integer): Integer;
var
  C: Integer;
begin
  Result := 0;
  for C := 0 to $10FFFF do
  begin
    case Kind of
      0: if InTableA1(C) then Inc(Result);
      1: if InTableB1(C) then Inc(Result);
      2: if InTableC11(C) then Inc(Result);
      3: if InTableC12(C) then Inc(Result);
      4: if InTableC11C12(C) then Inc(Result);
      5: if InTableC21(C) then Inc(Result);
      6: if InTableC22(C) then Inc(Result);
      7: if InTableC21C22(C) then Inc(Result);
      8: if InTableC3(C) then Inc(Result);
      9: if InTableC4(C) then Inc(Result);
      10: if InTableC5(C) then Inc(Result);
      11: if InTableC6(C) then Inc(Result);
      12: if InTableC7(C) then Inc(Result);
      13: if InTableC8(C) then Inc(Result);
      14: if InTableC9(C) then Inc(Result);
      15: if InTableD1(C) then Inc(Result);
      16: if InTableD2(C) then Inc(Result);
    end;
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  { full-range counts (CPython 3.12 probed) }
  Check(CountOf(0) = 879309, 'count a1 golden');
  Check(CountOf(1) = 27, 'count b1 golden');
  Check(CountOf(2) = 1, 'count c11 golden');
  Check(CountOf(3) = 17, 'count c12 golden');
  Check(CountOf(4) = 18, 'count c11c12 golden');
  Check(CountOf(5) = 33, 'count c21 golden');
  Check(CountOf(6) = 62, 'count c22 golden');
  Check(CountOf(7) = 95, 'count c21c22 golden');
  Check(CountOf(8) = 137468, 'count c3 golden');
  Check(CountOf(9) = 66, 'count c4 golden');
  Check(CountOf(10) = 2048, 'count c5 golden');
  Check(CountOf(11) = 5, 'count c6 golden');
  Check(CountOf(12) = 12, 'count c7 golden');
  Check(CountOf(13) = 15, 'count c8 golden');
  Check(CountOf(14) = 97, 'count c9 golden');
  Check(CountOf(15) = 1044, 'count d1 golden');
  Check(CountOf(16) = 229973, 'count d2 golden');

  { spot rows: bits a1 b1 c11 c12 c11c12 c21 c22 c21c22
    c3 c4 c5 c6 c7 c8 c9 d1 d2 (CPython probed) }
  CheckBits($20, '00101000000000000');
  CheckBits($41, '00000000000000001');
  CheckBits($B5, '00000000000000001');
  CheckBits($FDD0, '00000000010000000');
  CheckBits($FFFE, '00000000010000000');
  CheckBits($300, '00000000000000000');
  CheckBits($590, '10000000000000000');
  CheckBits($5D0, '00000000000000010');
  CheckBits($627, '00000000000000010');
  CheckBits($E000, '00000000100000001');
  CheckBits($D800, '00000000001000001');
  CheckBits($AD, '01000000000000000');
  CheckBits($600, '10000000000000000');
  CheckBits($180E, '00000011000000000');
  CheckBits($200B, '01011000000000000');
  CheckBits($FEFF, '01000011000000000');
  CheckBits($2060, '01000011000000000');
  CheckBits($FFF9, '00000011000100000');
  CheckBits($FFF0, '10000000000000000');

  { map tables }
  Check(MapTableB3($41) = 'a', 'map b3 A golden');
  Check(MapTableB3($DF) = 'ss', 'map b3 sharp-s golden');
  Check(MapTableB3($B5) = Utf8Of($3BC), 'map b3 mu golden');
  Check(MapTableB3($130) = 'i' + Utf8Of($307), 'map b3 I-dot golden');
  Check(MapTableB3($212A) = 'k', 'map b3 kelvin golden');
  Check(MapTableB2($41) = 'a', 'map b2 A golden');
  Check(MapTableB2($DF) = 'ss', 'map b2 sharp-s golden');
  Check(MapTableB2($1F88) = Utf8Of($1F00) + Utf8Of($3B9),
    'map b2 alpha-ypogegrammeni golden');
  Check(MapTableB2($10400) = MapTableB3($10400),
    'map b2 deseret golden');
  Check(MapTableB3($61) = 'a', 'map identity golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
