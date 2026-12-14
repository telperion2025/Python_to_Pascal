program test_Curses;

{ Console test runner for Curses. Expected values
  from real CPython 3.12 curses (ncurses) probed
  2026-12-14 against the embedded xterm entry.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, Classes, PyTypes, StringX, Curses;
var Acc: string;
var PassCount, FailCount: Integer;
var Term2: TTerminfo;
var Term: TTerminfo;
var SVal: string;
var HasVal: Boolean;
function StrBytesOf(const S: string): TByteArray;
var J: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for J := 1 to System.Length(S) do Result[J-1] := Byte(S[J]);
end;
function Hex2(V: Integer): string;
const HD: string = '0123456789abcdef';
begin
  Result := HD[(V shr 4) + 1] + HD[(V and 15) + 1];
end;
function BytesReprOfStr(const B: string): string;
var J, V: Integer; Q: Char; HasSq, HasDq: Boolean;
begin
  HasSq := False; HasDq := False;
  for J := 1 to System.Length(B) do
  begin
    if B[J] = Chr(39) then HasSq := True;
    if B[J] = '"' then HasDq := True;
  end;
  if HasSq and (not HasDq) then Q := '"' else Q := Chr(39);
  Result := 'b' + Q;
  for J := 1 to System.Length(B) do
  begin
    V := Byte(B[J]);
    if V = Byte(Q) then Result := Result + '\' + Q
    else if V = 92 then Result := Result + '\\'
    else if V = 10 then Result := Result + '\n'
    else if V = 13 then Result := Result + '\r'
    else if V = 9 then Result := Result + '\t'
    else if (V >= 32) and (V < 127) then Result := Result + Chr(V)
    else Result := Result + '\x' + Hex2(V);
  end;
  Result := Result + Q;
end;
function FirstTermName: string;
var P: Integer;
begin
  P := Pos('|', Term.Names);
  if P > 0 then
    Result := Copy(Term.Names, 1, P - 1)
  else
    Result := Term.Names;
end;
function ErrCat(E: Exception): string;
begin
  if E is ECursesError then Result := 'error ' + E.Message
  else Result := 'Other ' + E.ClassName + ' ' + E.Message;
end;
procedure AddLog(const S: string);
begin
  if Acc <> '' then Acc := Acc + #10;
  Acc := Acc + S;
end;
procedure Chk(const Got, Exp: string);
begin
  if Got <> Exp then
  begin
    Inc(FailCount);
    WriteLn('FAIL');
    WriteLn(' exp=[', Exp, ']');
    WriteLn(' got=[', Got, ']');
  end
  else
    Inc(PassCount);
end;

begin
  PassCount := 0;
  FailCount := 0;
  Term := SetupTermFromBytes(StrBytesOf('' + Chr(26) + '' + Chr(1) + '0' + Chr(0) + '&' + Chr(0) + '' + Chr(15) + '' + Chr(0) + '' + Chr(157) + '' + Chr(1) + '' + Chr(16) + '' + Chr(6) + 'xterm|xterm terminal emulator (X Window System)' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + 'P' + Chr(0) + '' + Chr(8) + '' + Chr(0) + '' + Chr(24) + '' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(8) + '' + Chr(0) + '@' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(4) + '' + Chr(0) + '' + Chr(6) + '' + Chr(0) + '' + Chr(8) + '' + Chr(0) + '' + Chr(25) + '' + Chr(0) + '' + Chr(30) + '' + Chr(0) + '&' + Chr(0) + '*' + Chr(0) + '.' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '9' + Chr(0) + 'J' + Chr(0) + 'L' + Chr(0) + 'P' + Chr(0) + 'W' + Chr(0) + '' + Chr(255) + '' + Chr(255) + 'Y' + Chr(0) + 'f' + Chr(0) + '' + Chr(255) + '' + Chr(255) + 'j' + Chr(0) + 'n' + Chr(0) + 'x' + Chr(0) + '|' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(128) + '' + Chr(0) + '' + Chr(132) + '' + Chr(0) + '' + Chr(137) + '' + Chr(0) + '' + Chr(142) + '' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '' + Chr(160) + '' + Chr(0) + '' + Chr(165) + '' + Chr(0) + '' + Chr(170) + '' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '' + Chr(175) + '' + Chr(0) + '' + Chr(180) + '' + Chr(0) + '' + Chr(185) + '' + Chr(0) + '' + Chr(190) + '' + Chr(0) + '' + Chr(199) + '' + Chr(0) + '' + Chr(203) + '' + Chr(0) + '' + Chr(210) + '' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '' + Chr(228) + '' + Chr(0) + '' + Chr(233) + '' + Chr(0) + '' + Chr(239) + '' + Chr(0) + '' + Chr(245) + '' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(7) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(25) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(29) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(31) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '$' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '(' + Chr(1) + ',' + Chr(1) + '2' + Chr(1) + '6' + Chr(1) + ':' + Chr(1) + '>' + Chr(1) + 'D' + Chr(1) + 'J' + Chr(1) + 'P' + Chr(1) + 'V' + Chr(1) + '' + Chr(92) + '' + Chr(1) + '`' + Chr(1) + '' + Chr(255) + '' + Chr(255) + 'e' + Chr(1) + '' + Chr(255) + '' + Chr(255) + 'i' + Chr(1) + 'n' + Chr(1) + 's' + Chr(1) + 'w' + Chr(1) + '~' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(133) + '' + Chr(1) + '' + Chr(137) + '' + Chr(1) + '' + Chr(145) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(153) + '' + Chr(1) + '' + Chr(162) + '' + Chr(1) + '' + Chr(171) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(174) + '' + Chr(1) + '' + Chr(183) + '' + Chr(1) + '' + Chr(192) + '' + Chr(1) + '' + Chr(201) + '' + Chr(1) + '' + Chr(210) + '' + Chr(1) + '' + Chr(219) + '' + Chr(1) + '' + Chr(228) + '' + Chr(1) + '' + Chr(237) + '' + Chr(1) + '' + Chr(246) + '' + Chr(1) + '' + Chr(255) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(8) + '' + Chr(2) + '' + Chr(12) + '' + Chr(2) + '' + Chr(17) + '' + Chr(2) + '' + Chr(22) + '' + Chr(2) + '*' + Chr(2) + '-' + Chr(2) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '?' + Chr(2) + 'B' + Chr(2) + 'M' + Chr(2) + 'P' + Chr(2) + 'R' + Chr(2) + 'U' + Chr(2) + '' + Chr(178) + '' + Chr(2) + '' + Chr(255) + '' + Chr(255) + '' + Chr(181) + '' + Chr(2) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(183) + '' + Chr(2) + '' + Chr(187) + '' + Chr(2) + '' + Chr(191) + '' + Chr(2) + '' + Chr(195) + '' + Chr(2) + '' + Chr(199) + '' + Chr(2) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(203) + '' + Chr(2) + '' + Chr(255) + '' + Chr(255) + '' + Chr(0) + '' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(4) + '' + Chr(3) + '' + Chr(10) + '' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(16) + '' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(20) + '' + Chr(3) + '' + Chr(24) + '' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(28) + '' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '#' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '*' + Chr(3) + '1' + Chr(3) + '8' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '?' + Chr(3) + '' + Chr(255) + '' + Chr(255) + 'F' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + 'M' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + 'T' + Chr(3) + 'Z' + Chr(3) + '`' + Chr(3) + 'g' + Chr(3) + 'n' + Chr(3) + 'u' + Chr(3) + '|' + Chr(3) + '' + Chr(132) + '' + Chr(3) + '' + Chr(140) + '' + Chr(3) + '' + Chr(148) + '' + Chr(3) + '' + Chr(156) + '' + Chr(3) + '' + Chr(164) + '' + Chr(3) + '' + Chr(172) + '' + Chr(3) + '' + Chr(180) + '' + Chr(3) + '' + Chr(188) + '' + Chr(3) + '' + Chr(195) + '' + Chr(3) + '' + Chr(202) + '' + Chr(3) + '' + Chr(209) + '' + Chr(3) + '' + Chr(216) + '' + Chr(3) + '' + Chr(224) + '' + Chr(3) + '' + Chr(232) + '' + Chr(3) + '' + Chr(240) + '' + Chr(3) + '' + Chr(248) + '' + Chr(3) + '' + Chr(0) + '' + Chr(4) + '' + Chr(8) + '' + Chr(4) + '' + Chr(16) + '' + Chr(4) + '' + Chr(24) + '' + Chr(4) + '' + Chr(31) + '' + Chr(4) + '&' + Chr(4) + '-' + Chr(4) + '4' + Chr(4) + '<' + Chr(4) + 'D' + Chr(4) + 'L' + Chr(4) + 'T' + Chr(4) + '' + Chr(92) + '' + Chr(4) + 'd' + Chr(4) + 'l' + Chr(4) + 't' + Chr(4) + '{' + Chr(4) + '' + Chr(130) + '' + Chr(4) + '' + Chr(137) + '' + Chr(4) + '' + Chr(144) + '' + Chr(4) + '' + Chr(152) + '' + Chr(4) + '' + Chr(160) + '' + Chr(4) + '' + Chr(168) + '' + Chr(4) + '' + Chr(176) + '' + Chr(4) + '' + Chr(184) + '' + Chr(4) + '' + Chr(192) + '' + Chr(4) + '' + Chr(200) + '' + Chr(4) + '' + Chr(208) + '' + Chr(4) + '' + Chr(215) + '' + Chr(4) + '' + Chr(222) + '' + Chr(4) + '' + Chr(229) + '' + Chr(4) + '' + Chr(234) + '' + Chr(4) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(241) + '' + Chr(4) + '' + Chr(252) + '' + Chr(4) + '' + Chr(1) + '' + Chr(5) + '' + Chr(20) + '' + Chr(5) + '' + Chr(24) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '!' + Chr(5) + 'g' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(173) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(178) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(184) + '' + Chr(5) + '' + Chr(201) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(219) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(223) + '' + Chr(5) + '' + Chr(233) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(243) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(10) + '' + Chr(6) + '' + Chr(13) + '' + Chr(6) + '' + Chr(27) + '[Z' + Chr(0) + '' + Chr(7) + '' + Chr(0) + '' + Chr(13) + '' + Chr(0) + '' + Chr(27) + '[%i%p1%d;%p2%dr' + Chr(0) + '' + Chr(27) + '[3g' + Chr(0) + '' + Chr(27) + '[H' + Chr(27) + '[2J' + Chr(0) + '' + Chr(27) + '[K' + Chr(0) + '' + Chr(27) + '[J' + Chr(0) + '' + Chr(27) + '[%i%p1%dG' + Chr(0) + '' + Chr(27) + '[%i%p1%d;%p2%dH' + Chr(0) + '' + Chr(10) + '' + Chr(0) + '' + Chr(27) + '[H' + Chr(0) + '' + Chr(27) + '[?25l' + Chr(0) + '' + Chr(8) + '' + Chr(0) + '' + Chr(27) + '[?12l' + Chr(27) + '[?25h' + Chr(0) + '' + Chr(27) + '[C' + Chr(0) + '' + Chr(27) + '[A' + Chr(0) + '' + Chr(27) + '[?12;25h' + Chr(0) + '' + Chr(27) + '[P' + Chr(0) + '' + Chr(27) + '[M' + Chr(0) + '' + Chr(27) + '(0' + Chr(0) + '' + Chr(27) + '[5m' + Chr(0) + '' + Chr(27) + '[1m' + Chr(0) + '' + Chr(27) + '[?1049h' + Chr(27) + '[22;0;0t' + Chr(0) + '' + Chr(27) + '[2m' + Chr(0) + '' + Chr(27) + '[4h' + Chr(0) + '' + Chr(27) + '[8m' + Chr(0) + '' + Chr(27) + '[7m' + Chr(0) + '' + Chr(27) + '[7m' + Chr(0) + '' + Chr(27) + '[4m' + Chr(0) + '' + Chr(27) + '[%p1%dX' + Chr(0) + '' + Chr(27) + '(B' + Chr(0) + '' + Chr(27) + '(B' + Chr(27) + '[m' + Chr(0) + '' + Chr(27) + '[?1049l' + Chr(27) + '[23;0;0t' + Chr(0) + '' + Chr(27) + '[4l' + Chr(0) + '' + Chr(27) + '[27m' + Chr(0) + '' + Chr(27) + '[24m' + Chr(0) + '' + Chr(27) + '[?5h$<100/>' + Chr(27) + '[?5l' + Chr(0) + '' + Chr(27) + '[!p' + Chr(27) + '[?3;4l' + Chr(27) + '[4l' + Chr(27) + '>' + Chr(0) + '' + Chr(27) + '[L' + Chr(0) + '' + Chr(127) + '' + Chr(0) + '' + Chr(27) + '[3~' + Chr(0) + '' + Chr(27) + 'OB' + Chr(0) + '' + Chr(27) + 'OP' + Chr(0) + '' + Chr(27) + '[21~' + Chr(0) + '' + Chr(27) + 'OQ' + Chr(0) + '' + Chr(27) + 'OR' + Chr(0) + '' + Chr(27) + 'OS' + Chr(0) + '' + Chr(27) + '[15~' + Chr(0) + '' + Chr(27) + '[17~' + Chr(0) + '' + Chr(27) + '[18~' + Chr(0) + '' + Chr(27) + '[19~' + Chr(0) + '' + Chr(27) + '[20~' + Chr(0) + '' + Chr(27) + 'OH' + Chr(0) + '' + Chr(27) + '[2~' + Chr(0) + '' + Chr(27) + 'OD' + Chr(0) + '' + Chr(27) + '[6~' + Chr(0) + '' + Chr(27) + '[5~' + Chr(0) + '' + Chr(27) + 'OC' + Chr(0) + '' + Chr(27) + '[1;2B' + Chr(0) + '' + Chr(27) + '[1;2A' + Chr(0) + '' + Chr(27) + 'OA' + Chr(0) + '' + Chr(27) + '[?1l' + Chr(27) + '>' + Chr(0) + '' + Chr(27) + '[?1h' + Chr(27) + '=' + Chr(0) + '' + Chr(27) + '[?1034l' + Chr(0) + '' + Chr(27) + '[?1034h' + Chr(0) + '' + Chr(27) + 'E' + Chr(0) + '' + Chr(27) + '[%p1%dP' + Chr(0) + '' + Chr(27) + '[%p1%dM' + Chr(0) + '' + Chr(27) + '[%p1%dB' + Chr(0) + '' + Chr(27) + '[%p1%d@' + Chr(0) + '' + Chr(27) + '[%p1%dS' + Chr(0) + '' + Chr(27) + '[%p1%dL' + Chr(0) + '' + Chr(27) + '[%p1%dD' + Chr(0) + '' + Chr(27) + '[%p1%dC' + Chr(0) + '' + Chr(27) + '[%p1%dT' + Chr(0) + '' + Chr(27) + '[%p1%dA' + Chr(0) + '' + Chr(27) + '[i' + Chr(0) + '' + Chr(27) + '[4i' + Chr(0) + '' + Chr(27) + '[5i' + Chr(0) + '%p1%c' + Chr(27) + '[%p2%{1}%-%db' + Chr(0) + '' + Chr(27) + 'c' + Chr(0) + '' + Chr(27) + '[!p' + Chr(27) + '[?3;4l' + Chr(27) + '[4l' + Chr(27) + '>' + Chr(0) + '' + Chr(27) + '8' + Chr(0) + '' + Chr(27) + '[%i%p1%dd' + Chr(0) + '' + Chr(27) + '7' + Chr(0) + '' + Chr(10) + '' + Chr(0) + '' + Chr(27) + 'M' + Chr(0) + '%?%p9%t' + Chr(27) + '(0%e' + Chr(27) + '(B%;' + Chr(27) + '[0%?%p6%t;1%;%?%p5%t;2%;%?%p2%t;4%;%?%p1%p3%|%t;7%;%?%p4%t;5%;%?%p7%t;8%;m' + Chr(0) + '' + Chr(27) + 'H' + Chr(0) + '' + Chr(9) + '' + Chr(0) + '' + Chr(27) + 'Ow' + Chr(0) + '' + Chr(27) + 'Oy' + Chr(0) + '' + Chr(27) + 'Ou' + Chr(0) + '' + Chr(27) + 'Oq' + Chr(0) + '' + Chr(27) + 'Os' + Chr(0) + '``aaffggiijjkkllmmnnooppqqrrssttuuvvwwxxyyzz{{||}}~~' + Chr(0) + '' + Chr(27) + '[Z' + Chr(0) + '' + Chr(27) + '[?7h' + Chr(0) + '' + Chr(27) + '[?7l' + Chr(0) + '' + Chr(27) + 'OE' + Chr(0) + '' + Chr(27) + 'OF' + Chr(0) + '' + Chr(27) + 'OM' + Chr(0) + '' + Chr(27) + '[3;2~' + Chr(0) + '' + Chr(27) + '[1;2F' + Chr(0) + '' + Chr(27) + '[1;2H' + Chr(0) + '' + Chr(27) + '[2;2~' + Chr(0) + '' + Chr(27) + '[1;2D' + Chr(0) + '' + Chr(27) + '[6;2~' + Chr(0) + '' + Chr(27) + '[5;2~' + Chr(0) + '' + Chr(27) + '[1;2C' + Chr(0) + '' + Chr(27) + '[23~' + Chr(0) + '' + Chr(27) + '[24~' + Chr(0) + '' + Chr(27) + '[1;2P' + Chr(0) + '' + Chr(27) + '[1;2Q' + Chr(0) + '' + Chr(27) + '[1;2R' + Chr(0) + '' + Chr(27) + '[1;2S' + Chr(0) + '' + Chr(27) + '[15;2~' + Chr(0) + '' + Chr(27) + '[17;2~' + Chr(0) + '' + Chr(27) + '[18;2~' + Chr(0) + '' + Chr(27) + '[19;2~' + Chr(0) + '' + Chr(27) + '[20;2~' + Chr(0) + '' + Chr(27) + '[21;2~' + Chr(0) + '' + Chr(27) + '[23;2~' + Chr(0) + '' + Chr(27) + '[24;2~' + Chr(0) + '' + Chr(27) + '[1;5P' + Chr(0) + '' + Chr(27) + '[1;5Q' + Chr(0) + '' + Chr(27) + '[1;5R' + Chr(0) + '' + Chr(27) + '[1;5S' + Chr(0) + '' + Chr(27) + '[15;5~' + Chr(0) + '' + Chr(27) + '[17;5~' + Chr(0) + '' + Chr(27) + '[18;5~' + Chr(0) + '' + Chr(27) + '[19;5~' + Chr(0) + '' + Chr(27) + '[20;5~' + Chr(0) + '' + Chr(27) + '[21;5~' + Chr(0) + '' + Chr(27) + '[23;5~' + Chr(0) + '' + Chr(27) + '[24;5~' + Chr(0) + '' + Chr(27) + '[1;6P' + Chr(0) + '' + Chr(27) + '[1;6Q' + Chr(0) + '' + Chr(27) + '[1;6R' + Chr(0) + '' + Chr(27) + '[1;6S' + Chr(0) + '' + Chr(27) + '[15;6~' + Chr(0) + '' + Chr(27) + '[17;6~' + Chr(0) + '' + Chr(27) + '[18;6~' + Chr(0) + '' + Chr(27) + '[19;6~' + Chr(0) + '' + Chr(27) + '[20;6~' + Chr(0) + '' + Chr(27) + '[21;6~' + Chr(0) + '' + Chr(27) + '[23;6~' + Chr(0) + '' + Chr(27) + '[24;6~' + Chr(0) + '' + Chr(27) + '[1;3P' + Chr(0) + '' + Chr(27) + '[1;3Q' + Chr(0) + '' + Chr(27) + '[1;3R' + Chr(0) + '' + Chr(27) + '[1;3S' + Chr(0) + '' + Chr(27) + '[15;3~' + Chr(0) + '' + Chr(27) + '[17;3~' + Chr(0) + '' + Chr(27) + '[18;3~' + Chr(0) + '' + Chr(27) + '[19;3~' + Chr(0) + '' + Chr(27) + '[20;3~' + Chr(0) + '' + Chr(27) + '[21;3~' + Chr(0) + '' + Chr(27) + '[23;3~' + Chr(0) + '' + Chr(27) + '[24;3~' + Chr(0) + '' + Chr(27) + '[1;4P' + Chr(0) + '' + Chr(27) + '[1;4Q' + Chr(0) + '' + Chr(27) + '[1;4R' + Chr(0) + '' + Chr(27) + '[1K' + Chr(0) + '' + Chr(27) + '[?69l' + Chr(0) + '' + Chr(27) + '[%i%d;%dR' + Chr(0) + '' + Chr(27) + '[6n' + Chr(0) + '' + Chr(27) + '[?%[;0123456789]c' + Chr(0) + '' + Chr(27) + '[c' + Chr(0) + '' + Chr(27) + '[39;49m' + Chr(0) + '' + Chr(27) + '[3%?%p1%{1}%=%t4%e%p1%{3}%=%t6%e%p1%{4}%=%t1%e%p1%{6}%=%t3%e%p1%d%;m' + Chr(0) + '' + Chr(27) + '[4%?%p1%{1}%=%t4%e%p1%{3}%=%t6%e%p1%{4}%=%t1%e%p1%{6}%=%t3%e%p1%d%;m' + Chr(0) + '' + Chr(27) + '[3m' + Chr(0) + '' + Chr(27) + '[23m' + Chr(0) + '' + Chr(27) + '[?69h' + Chr(27) + '[%i%p1%ds' + Chr(0) + '' + Chr(27) + '[?69h' + Chr(27) + '[%i;%p1%ds' + Chr(0) + '' + Chr(27) + '[<' + Chr(0) + '' + Chr(27) + '[3%p1%dm' + Chr(0) + '' + Chr(27) + '[4%p1%dm' + Chr(0) + '' + Chr(27) + '[?69h' + Chr(27) + '[%i%p1%d;%p2%ds' + Chr(0) + '' + Chr(27) + 'l' + Chr(0) + '' + Chr(27) + 'm' + Chr(0) + '' + Chr(3) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + 'V' + Chr(0) + '' + Chr(175) + '' + Chr(0) + 'V' + Chr(4) + '' + Chr(1) + '' + Chr(1) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(9) + '' + Chr(0) + '' + Chr(18) + '' + Chr(0) + '' + Chr(25) + '' + Chr(0) + '%' + Chr(0) + '*' + Chr(0) + '<' + Chr(0) + 'C' + Chr(0) + 'J' + Chr(0) + 'O' + Chr(0) + 'U' + Chr(0) + '_' + Chr(0) + '' + Chr(127) + '' + Chr(0) + '' + Chr(133) + '' + Chr(0) + '' + Chr(142) + '' + Chr(0) + '' + Chr(151) + '' + Chr(0) + '' + Chr(158) + '' + Chr(0) + '' + Chr(165) + '' + Chr(0) + '' + Chr(172) + '' + Chr(0) + '' + Chr(179) + '' + Chr(0) + '' + Chr(186) + '' + Chr(0) + '' + Chr(193) + '' + Chr(0) + '' + Chr(200) + '' + Chr(0) + '' + Chr(207) + '' + Chr(0) + '' + Chr(214) + '' + Chr(0) + '' + Chr(221) + '' + Chr(0) + '' + Chr(228) + '' + Chr(0) + '' + Chr(235) + '' + Chr(0) + '' + Chr(242) + '' + Chr(0) + '' + Chr(249) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(7) + '' + Chr(1) + '' + Chr(14) + '' + Chr(1) + '' + Chr(21) + '' + Chr(1) + '' + Chr(28) + '' + Chr(1) + '#' + Chr(1) + '*' + Chr(1) + '1' + Chr(1) + '8' + Chr(1) + '?' + Chr(1) + 'F' + Chr(1) + 'M' + Chr(1) + 'T' + Chr(1) + '[' + Chr(1) + 'b' + Chr(1) + 'i' + Chr(1) + 'p' + Chr(1) + 'w' + Chr(1) + '~' + Chr(1) + '' + Chr(133) + '' + Chr(1) + '' + Chr(140) + '' + Chr(1) + '' + Chr(147) + '' + Chr(1) + '' + Chr(154) + '' + Chr(1) + '' + Chr(161) + '' + Chr(1) + '' + Chr(168) + '' + Chr(1) + '' + Chr(175) + '' + Chr(1) + '' + Chr(182) + '' + Chr(1) + '' + Chr(189) + '' + Chr(1) + '' + Chr(196) + '' + Chr(1) + '' + Chr(203) + '' + Chr(1) + '' + Chr(210) + '' + Chr(1) + '' + Chr(217) + '' + Chr(1) + '' + Chr(224) + '' + Chr(1) + '' + Chr(231) + '' + Chr(1) + '' + Chr(238) + '' + Chr(1) + '' + Chr(245) + '' + Chr(1) + '' + Chr(252) + '' + Chr(1) + '' + Chr(3) + '' + Chr(2) + '' + Chr(7) + '' + Chr(2) + '' + Chr(11) + '' + Chr(2) + '' + Chr(15) + '' + Chr(2) + '' + Chr(19) + '' + Chr(2) + '' + Chr(23) + '' + Chr(2) + '' + Chr(27) + '' + Chr(2) + '' + Chr(31) + '' + Chr(2) + '#' + Chr(2) + '''' + Chr(2) + '+' + Chr(2) + '/' + Chr(2) + '3' + Chr(2) + '7' + Chr(2) + ';' + Chr(2) + 'A' + Chr(2) + '[' + Chr(2) + '`' + Chr(2) + '' + Chr(133) + '' + Chr(2) + '' + Chr(0) + '' + Chr(0) + '' + Chr(3) + '' + Chr(0) + '' + Chr(6) + '' + Chr(0) + '' + Chr(9) + '' + Chr(0) + '' + Chr(12) + '' + Chr(0) + '' + Chr(15) + '' + Chr(0) + '' + Chr(18) + '' + Chr(0) + '' + Chr(21) + '' + Chr(0) + '' + Chr(24) + '' + Chr(0) + '' + Chr(27) + '' + Chr(0) + '' + Chr(30) + '' + Chr(0) + '!' + Chr(0) + '$' + Chr(0) + '''' + Chr(0) + '*' + Chr(0) + '-' + Chr(0) + '0' + Chr(0) + '3' + Chr(0) + '6' + Chr(0) + ';' + Chr(0) + '@' + Chr(0) + 'E' + Chr(0) + 'J' + Chr(0) + 'O' + Chr(0) + 'S' + Chr(0) + 'X' + Chr(0) + ']' + Chr(0) + 'b' + Chr(0) + 'g' + Chr(0) + 'l' + Chr(0) + 'r' + Chr(0) + 'x' + Chr(0) + '~' + Chr(0) + '' + Chr(132) + '' + Chr(0) + '' + Chr(138) + '' + Chr(0) + '' + Chr(144) + '' + Chr(0) + '' + Chr(150) + '' + Chr(0) + '' + Chr(156) + '' + Chr(0) + '' + Chr(162) + '' + Chr(0) + '' + Chr(168) + '' + Chr(0) + '' + Chr(173) + '' + Chr(0) + '' + Chr(178) + '' + Chr(0) + '' + Chr(183) + '' + Chr(0) + '' + Chr(188) + '' + Chr(0) + '' + Chr(193) + '' + Chr(0) + '' + Chr(199) + '' + Chr(0) + '' + Chr(205) + '' + Chr(0) + '' + Chr(211) + '' + Chr(0) + '' + Chr(217) + '' + Chr(0) + '' + Chr(223) + '' + Chr(0) + '' + Chr(229) + '' + Chr(0) + '' + Chr(235) + '' + Chr(0) + '' + Chr(241) + '' + Chr(0) + '' + Chr(247) + '' + Chr(0) + '' + Chr(253) + '' + Chr(0) + '' + Chr(3) + '' + Chr(1) + '' + Chr(9) + '' + Chr(1) + '' + Chr(15) + '' + Chr(1) + '' + Chr(21) + '' + Chr(1) + '' + Chr(27) + '' + Chr(1) + '!' + Chr(1) + '''' + Chr(1) + '-' + Chr(1) + '3' + Chr(1) + '9' + Chr(1) + '=' + Chr(1) + 'B' + Chr(1) + 'G' + Chr(1) + 'L' + Chr(1) + 'Q' + Chr(1) + 'V' + Chr(1) + 'Z' + Chr(1) + '^' + Chr(1) + 'b' + Chr(1) + 'f' + Chr(1) + 'j' + Chr(1) + 'p' + Chr(1) + 'v' + Chr(1) + '|' + Chr(1) + '' + Chr(130) + '' + Chr(1) + '' + Chr(136) + '' + Chr(1) + '' + Chr(142) + '' + Chr(1) + '' + Chr(148) + '' + Chr(1) + '' + Chr(153) + '' + Chr(1) + '' + Chr(159) + '' + Chr(1) + '' + Chr(164) + '' + Chr(1) + '' + Chr(167) + '' + Chr(1) + '' + Chr(172) + '' + Chr(1) + '' + Chr(175) + '' + Chr(1) + '' + Chr(27) + '[?2004l' + Chr(0) + '' + Chr(27) + '[?2004h' + Chr(0) + '' + Chr(27) + ']112' + Chr(7) + '' + Chr(0) + '' + Chr(27) + ']12;%p1%s' + Chr(7) + '' + Chr(0) + '' + Chr(27) + '[3J' + Chr(0) + '' + Chr(27) + ']52;%p1%s;%p2%s' + Chr(7) + '' + Chr(0) + '' + Chr(27) + '[201~' + Chr(0) + '' + Chr(27) + '[200~' + Chr(0) + '' + Chr(27) + '[>c' + Chr(0) + '' + Chr(27) + '[2 q' + Chr(0) + '' + Chr(27) + '[%p1%d q' + Chr(0) + '' + Chr(27) + '[?1006;1000%?%p1%{1}%=%th%el%;' + Chr(0) + '' + Chr(27) + '[>0q' + Chr(0) + '' + Chr(27) + '[?1004l' + Chr(0) + '' + Chr(27) + '[?1004h' + Chr(0) + '' + Chr(27) + '[3;3~' + Chr(0) + '' + Chr(27) + '[3;4~' + Chr(0) + '' + Chr(27) + '[3;5~' + Chr(0) + '' + Chr(27) + '[3;6~' + Chr(0) + '' + Chr(27) + '[3;7~' + Chr(0) + '' + Chr(27) + '[1;2B' + Chr(0) + '' + Chr(27) + '[1;3B' + Chr(0) + '' + Chr(27) + '[1;4B' + Chr(0) + '' + Chr(27) + '[1;5B' + Chr(0) + '' + Chr(27) + '[1;6B' + Chr(0) + '' + Chr(27) + '[1;7B' + Chr(0) + '' + Chr(27) + '[1;3F' + Chr(0) + '' + Chr(27) + '[1;4F' + Chr(0) + '' + Chr(27) + '[1;5F' + Chr(0) + '' + Chr(27) + '[1;6F' + Chr(0) + '' + Chr(27) + '[1;7F' + Chr(0) + '' + Chr(27) + '[1;3H' + Chr(0) + '' + Chr(27) + '[1;4H' + Chr(0) + '' + Chr(27) + '[1;5H' + Chr(0) + '' + Chr(27) + '[1;6H' + Chr(0) + '' + Chr(27) + '[1;7H' + Chr(0) + '' + Chr(27) + '[2;3~' + Chr(0) + '' + Chr(27) + '[2;4~' + Chr(0) + '' + Chr(27) + '[2;5~' + Chr(0) + '' + Chr(27) + '[2;6~' + Chr(0) + '' + Chr(27) + '[2;7~' + Chr(0) + '' + Chr(27) + '[1;3D' + Chr(0) + '' + Chr(27) + '[1;4D' + Chr(0) + '' + Chr(27) + '[1;5D' + Chr(0) + '' + Chr(27) + '[1;6D' + Chr(0) + '' + Chr(27) + '[1;7D' + Chr(0) + '' + Chr(27) + '[6;3~' + Chr(0) + '' + Chr(27) + '[6;4~' + Chr(0) + '' + Chr(27) + '[6;5~' + Chr(0) + '' + Chr(27) + '[6;6~' + Chr(0) + '' + Chr(27) + '[6;7~' + Chr(0) + '' + Chr(27) + '[5;3~' + Chr(0) + '' + Chr(27) + '[5;4~' + Chr(0) + '' + Chr(27) + '[5;5~' + Chr(0) + '' + Chr(27) + '[5;6~' + Chr(0) + '' + Chr(27) + '[5;7~' + Chr(0) + '' + Chr(27) + '[1;3C' + Chr(0) + '' + Chr(27) + '[1;4C' + Chr(0) + '' + Chr(27) + '[1;5C' + Chr(0) + '' + Chr(27) + '[1;6C' + Chr(0) + '' + Chr(27) + '[1;7C' + Chr(0) + '' + Chr(27) + '[1;2A' + Chr(0) + '' + Chr(27) + '[1;3A' + Chr(0) + '' + Chr(27) + '[1;4A' + Chr(0) + '' + Chr(27) + '[1;5A' + Chr(0) + '' + Chr(27) + '[1;6A' + Chr(0) + '' + Chr(27) + '[1;7A' + Chr(0) + '' + Chr(27) + 'Ox' + Chr(0) + '' + Chr(27) + 'Ot' + Chr(0) + '' + Chr(27) + 'Ov' + Chr(0) + '' + Chr(27) + 'Or' + Chr(0) + '' + Chr(27) + 'OE' + Chr(0) + '' + Chr(27) + 'Ok' + Chr(0) + '' + Chr(27) + 'Ol' + Chr(0) + '' + Chr(27) + 'Oo' + Chr(0) + '' + Chr(27) + 'On' + Chr(0) + '' + Chr(27) + 'Oj' + Chr(0) + '' + Chr(27) + 'Om' + Chr(0) + '' + Chr(27) + 'Op' + Chr(0) + '' + Chr(27) + '[I' + Chr(0) + '' + Chr(27) + '[O' + Chr(0) + '' + Chr(27) + '[29m' + Chr(0) + '' + Chr(27) + '' + Chr(92) + '[>41;[1-6][0-9][0-9];0c' + Chr(0) + '' + Chr(27) + '[9m' + Chr(0) + '' + Chr(27) + '[<%i%p3%d;%p1%d;%p2%d;%?%p4%tM%em%;' + Chr(0) + '' + Chr(27) + 'P>' + Chr(92) + '|XTerm' + Chr(92) + '(([1-9][0-9]+)' + Chr(92) + ')' + Chr(27) + '' + Chr(92) + '' + Chr(92) + '' + Chr(0) + 'AX' + Chr(0) + 'XF' + Chr(0) + 'XT' + Chr(0) + 'BD' + Chr(0) + 'BE' + Chr(0) + 'Cr' + Chr(0) + 'Cs' + Chr(0) + 'E3' + Chr(0) + 'Ms' + Chr(0) + 'PE' + Chr(0) + 'PS' + Chr(0) + 'RV' + Chr(0) + 'Se' + Chr(0) + 'Ss' + Chr(0) + 'XM' + Chr(0) + 'XR' + Chr(0) + 'fd' + Chr(0) + 'fe' + Chr(0) + 'kDC3' + Chr(0) + 'kDC4' + Chr(0) + 'kDC5' + Chr(0) + 'kDC6' + Chr(0) + 'kDC7' + Chr(0) + 'kDN' + Chr(0) + 'kDN3' + Chr(0) + 'kDN4' + Chr(0) + 'kDN5' + Chr(0) + 'kDN6' + Chr(0) + 'kDN7' + Chr(0) + 'kEND3' + Chr(0) + 'kEND4' + Chr(0) + 'kEND5' + Chr(0) + 'kEND6' + Chr(0) + 'kEND7' + Chr(0) + 'kHOM3' + Chr(0) + 'kHOM4' + Chr(0) + 'kHOM5' + Chr(0) + 'kHOM6' + Chr(0) + 'kHOM7' + Chr(0) + 'kIC3' + Chr(0) + 'kIC4' + Chr(0) + 'kIC5' + Chr(0) + 'kIC6' + Chr(0) + 'kIC7' + Chr(0) + 'kLFT3' + Chr(0) + 'kLFT4' + Chr(0) + 'kLFT5' + Chr(0) + 'kLFT6' + Chr(0) + 'kLFT7' + Chr(0) + 'kNXT3' + Chr(0) + 'kNXT4' + Chr(0) + 'kNXT5' + Chr(0) + 'kNXT6' + Chr(0) + 'kNXT7' + Chr(0) + 'kPRV3' + Chr(0) + 'kPRV4' + Chr(0) + 'kPRV5' + Chr(0) + 'kPRV6' + Chr(0) + 'kPRV7' + Chr(0) + 'kRIT3' + Chr(0) + 'kRIT4' + Chr(0) + 'kRIT5' + Chr(0) + 'kRIT6' + Chr(0) + 'kRIT7' + Chr(0) + 'kUP' + Chr(0) + 'kUP3' + Chr(0) + 'kUP4' + Chr(0) + 'kUP5' + Chr(0) + 'kUP6' + Chr(0) + 'kUP7' + Chr(0) + 'ka2' + Chr(0) + 'kb1' + Chr(0) + 'kb3' + Chr(0) + 'kc2' + Chr(0) + 'kp5' + Chr(0) + 'kpADD' + Chr(0) + 'kpCMA' + Chr(0) + 'kpDIV' + Chr(0) + 'kpDOT' + Chr(0) + 'kpMUL' + Chr(0) + 'kpSUB' + Chr(0) + 'kpZRO' + Chr(0) + 'kxIN' + Chr(0) + 'kxOUT' + Chr(0) + 'rmxx' + Chr(0) + 'rv' + Chr(0) + 'smxx' + Chr(0) + 'xm' + Chr(0) + 'xr' + Chr(0) + ''));
  Acc := '';
  try
    HasVal := Term.TigetStr('cup', SVal);
    if HasVal then AddLog('str ' + 'cup' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'cup' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('clear', SVal);
    if HasVal then AddLog('str ' + 'clear' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'clear' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('home', SVal);
    if HasVal then AddLog('str ' + 'home' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'home' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('cub1', SVal);
    if HasVal then AddLog('str ' + 'cub1' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'cub1' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('cuu1', SVal);
    if HasVal then AddLog('str ' + 'cuu1' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'cuu1' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('bold', SVal);
    if HasVal then AddLog('str ' + 'bold' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'bold' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('sgr0', SVal);
    if HasVal then AddLog('str ' + 'sgr0' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'sgr0' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('rep', SVal);
    if HasVal then AddLog('str ' + 'rep' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'rep' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('cvvis', SVal);
    if HasVal then AddLog('str ' + 'cvvis' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'cvvis' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('cubf', SVal);
    if HasVal then AddLog('str ' + 'cubf' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'cubf' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('mc5', SVal);
    if HasVal then AddLog('str ' + 'mc5' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'mc5' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('protr', SVal);
    if HasVal then AddLog('str ' + 'protr' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'protr' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('ll', SVal);
    if HasVal then AddLog('str ' + 'll' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'll' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('co', SVal);
    if HasVal then AddLog('str ' + 'co' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'co' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'str cup b''' + Chr(92) + 'x1b[%i%p1%d;%p2%dH''' + Chr(10) + 'str clear b''' + Chr(92) + 'x1b[H' + Chr(92) + 'x1b[2J''' + Chr(10) + 'str home b''' + Chr(92) + 'x1b[H''' + Chr(10) + 'str cub1 b''' + Chr(92) + 'x08''' + Chr(10) + 'str cuu1 b''' + Chr(92) + 'x1b[A''' + Chr(10) + 'str bold b''' + Chr(92) + 'x1b[1m''' + Chr(10) + 'str sgr0 b''' + Chr(92) + 'x1b(B' + Chr(92) + 'x1b[m''' + Chr(10) + 'str rep b''%p1%c' + Chr(92) + 'x1b[%p2%{1}%-%db''' + Chr(10) + 'str cvvis b''' + Chr(92) + 'x1b[?12;25h''' + Chr(10) + 'str cubf None' + Chr(10) + 'str mc5 b''' + Chr(92) + 'x1b[5i''' + Chr(10) + 'str protr None' + Chr(10) + 'str ll None' + Chr(10) + 'str co None');
  Acc := '';
  try
    AddLog('num ' + 'cols' + ' ' + IntToStr(Term.TigetNum('cols')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('num ' + 'lines' + ' ' + IntToStr(Term.TigetNum('lines')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('num ' + 'colors' + ' ' + IntToStr(Term.TigetNum('colors')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('num ' + 'pairs' + ' ' + IntToStr(Term.TigetNum('pairs')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('num ' + 'll' + ' ' + IntToStr(Term.TigetNum('ll')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('num ' + 'co' + ' ' + IntToStr(Term.TigetNum('co')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('num ' + 'zzzz' + ' ' + IntToStr(Term.TigetNum('zzzz')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('flag ' + 'am' + ' ' + IntToStr(Term.TigetFlag('am')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('flag ' + 'bce' + ' ' + IntToStr(Term.TigetFlag('bce')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('flag ' + 'xsb' + ' ' + IntToStr(Term.TigetFlag('xsb')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('flag ' + 'gnu_has_meta_key' + ' ' + IntToStr(Term.TigetFlag('gnu_has_meta_key')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('flag ' + 'zzzz' + ' ' + IntToStr(Term.TigetFlag('zzzz')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('flag ' + 'auto_left_margin' + ' ' + IntToStr(Term.TigetFlag('auto_left_margin')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'num cols 80' + Chr(10) + 'num lines 24' + Chr(10) + 'num colors 8' + Chr(10) + 'num pairs 64' + Chr(10) + 'num ll -2' + Chr(10) + 'num co -2' + Chr(10) + 'num zzzz -2' + Chr(10) + 'flag am 1' + Chr(10) + 'flag bce 1' + Chr(10) + 'flag xsb 0' + Chr(10) + 'flag gnu_has_meta_key -1' + Chr(10) + 'flag zzzz -1' + Chr(10) + 'flag auto_left_margin -1');
  Acc := '';
  try
    AddLog('tparm ' + BytesReprOfStr('%i%p1%d') + ' -> ' + BytesReprOfStr(TParm('%i%p1%d', ['2'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('' + Chr(27) + '[%i%p1%d;%p2%dH') + ' -> ' + BytesReprOfStr(TParm('' + Chr(27) + '[%i%p1%d;%p2%dH', ['3', '4'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%{8}%/%d') + ' -> ' + BytesReprOfStr(TParm('%p1%{8}%/%d', ['17'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%{2}%*%d') + ' -> ' + BytesReprOfStr(TParm('%p1%{2}%*%d', ['21'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%''A''%+%d') + ' -> ' + BytesReprOfStr(TParm('%p1%''A''%+%d', ['1'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%2d') + ' -> ' + BytesReprOfStr(TParm('%p1%2d', ['5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%02d') + ' -> ' + BytesReprOfStr(TParm('%p1%02d', ['5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%03d') + ' -> ' + BytesReprOfStr(TParm('%p1%03d', ['1234'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%3d') + ' -> ' + BytesReprOfStr(TParm('%p1%3d', ['7'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%x') + ' -> ' + BytesReprOfStr(TParm('%p1%x', ['255'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%X') + ' -> ' + BytesReprOfStr(TParm('%p1%X', ['255'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%o') + ' -> ' + BytesReprOfStr(TParm('%p1%o', ['8'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%c') + ' -> ' + BytesReprOfStr(TParm('%p1%c', ['65'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%+%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%+%d', ['20', '22'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%-%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%-%d', ['20', '22'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%/%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%/%d', ['17', '5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%m%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%m%d', ['17', '5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%~%d') + ' -> ' + BytesReprOfStr(TParm('%p1%~%d', ['0'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%!%d') + ' -> ' + BytesReprOfStr(TParm('%p1%!%d', ['0'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%=%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%=%d', ['3', '3'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%<%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%<%d', ['3', '4'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%&%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%&%d', ['6', '3'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%|%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%|%d', ['6', '3'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%^%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%^%d', ['6', '3'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%A%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%A%d', ['1', '0'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%O%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%O%d', ['1', '0'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%?%p1%p2%>%tbig%esmall%;') + ' -> ' + BytesReprOfStr(TParm('%?%p1%p2%>%tbig%esmall%;', ['5', '3'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%?%p1%p2%>%tbig%esmall%;') + ' -> ' + BytesReprOfStr(TParm('%?%p1%p2%>%tbig%esmall%;', ['3', '5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%?%p1%t%?%p2%tboth%enone%;%eonly1%;') + ' -> ' + BytesReprOfStr(TParm('%?%p1%t%?%p2%tboth%enone%;%eonly1%;', ['1', '1'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%?%p1%t%?%p2%tboth%enone%;%eonly1%;') + ' -> ' + BytesReprOfStr(TParm('%?%p1%t%?%p2%tboth%enone%;%eonly1%;', ['1', '0'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%?%p1%t%?%p2%tboth%enone%;%eonly1%;') + ' -> ' + BytesReprOfStr(TParm('%?%p1%t%?%p2%tboth%enone%;%eonly1%;', ['0', '0'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%Pa%ga%d') + ' -> ' + BytesReprOfStr(TParm('%p1%Pa%ga%d', ['9'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%i%p1%d%p2%d') + ' -> ' + BytesReprOfStr(TParm('%i%p1%d%p2%d', ['1', '2'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%''A''%+%c') + ' -> ' + BytesReprOfStr(TParm('%p1%''A''%+%c', ['1'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%q%d') + ' -> ' + BytesReprOfStr(TParm('%q%d', ['5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%10d') + ' -> ' + BytesReprOfStr(TParm('%p1%10d', ['5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%lx') + ' -> ' + BytesReprOfStr(TParm('%p1%lx', ['255'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('100%%') + ' -> ' + BytesReprOfStr(TParm('100%%', [])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p9%d') + ' -> ' + BytesReprOfStr(TParm('%p9%d', ['1'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%d') + ' -> ' + BytesReprOfStr(TParm('%p1%d', ['-7'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%u') + ' -> ' + BytesReprOfStr(TParm('%p1%u', ['-1'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'tparm b''%i%p1%d'' -> b''3''' + Chr(10) + 'tparm b''' + Chr(92) + 'x1b[%i%p1%d;%p2%dH'' -> b''' + Chr(92) + 'x1b[4;5H''' + Chr(10) + 'tparm b''%p1%{8}%/%d'' -> b''2''' + Chr(10) + 'tparm b''%p1%{2}%*%d'' -> b''42''' + Chr(10) + 'tparm b"%p1%''A''%+%d" -> b''66''' + Chr(10) + 'tparm b''%p1%2d'' -> b'' 5''' + Chr(10) + 'tparm b''%p1%02d'' -> b''05''' + Chr(10) + 'tparm b''%p1%03d'' -> b''1234''' + Chr(10) + 'tparm b''%p1%3d'' -> b''  7''' + Chr(10) + 'tparm b''%p1%x'' -> b''ff''' + Chr(10) + 'tparm b''%p1%X'' -> b''FF''' + Chr(10) + 'tparm b''%p1%o'' -> b''10''' + Chr(10) + 'tparm b''%p1%c'' -> b''A''' + Chr(10) + 'tparm b''%p1%p2%+%d'' -> b''42''' + Chr(10) + 'tparm b''%p1%p2%-%d'' -> b''-2''' + Chr(10) + 'tparm b''%p1%p2%/%d'' -> b''3''' + Chr(10) + 'tparm b''%p1%p2%m%d'' -> b''2''' + Chr(10) + 'tparm b''%p1%~%d'' -> b''-1''' + Chr(10) + 'tparm b''%p1%!%d'' -> b''1''' + Chr(10) + 'tparm b''%p1%p2%=%d'' -> b''1''' + Chr(10) + 'tparm b''%p1%p2%<%d'' -> b''1''' + Chr(10) + 'tparm b''%p1%p2%&%d'' -> b''2''' + Chr(10) + 'tparm b''%p1%p2%|%d'' -> b''7''' + Chr(10) + 'tparm b''%p1%p2%^%d'' -> b''5''' + Chr(10) + 'tparm b''%p1%p2%A%d'' -> b''0''' + Chr(10) + 'tparm b''%p1%p2%O%d'' -> b''1''' + Chr(10) + 'tparm b''%?%p1%p2%>%tbig%esmall%;'' -> b''big''' + Chr(10) + 'tparm b''%?%p1%p2%>%tbig%esmall%;'' -> b''small''' + Chr(10) + 'tparm b''%?%p1%t%?%p2%tboth%enone%;%eonly1%;'' -> b''both''' + Chr(10) + 'tparm b''%?%p1%t%?%p2%tboth%enone%;%eonly1%;'' -> b''none''' + Chr(10) + 'tparm b''%?%p1%t%?%p2%tboth%enone%;%eonly1%;'' -> b''only1''' + Chr(10) + 'tparm b''%p1%Pa%ga%d'' -> b''9''' + Chr(10) + 'tparm b''%i%p1%d%p2%d'' -> b''23''' + Chr(10) + 'tparm b"%p1%''A''%+%c" -> b''B''' + Chr(10) + 'tparm b''%q%d'' -> b''5''' + Chr(10) + 'tparm b''%p1%10d'' -> b''         5''' + Chr(10) + 'ERR error tparm() returned NULL' + Chr(10) + 'tparm b''100%%'' -> b''100%''' + Chr(10) + 'tparm b''%p9%d'' -> b''0''' + Chr(10) + 'tparm b''%p1%d'' -> b''-7''' + Chr(10) + 'tparm b''%p1%u'' -> b''''');
  Acc := '';
  try
    AddLog(Format('consts KEY_UP=%d COLOR_RED=%d A_BOLD=%d KEY_F1=%d', [KEY_UP, COLOR_RED, A_BOLD, KEY_F1]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'consts KEY_UP=259 COLOR_RED=1 A_BOLD=2097152 KEY_F1=265');

  { Manual: %s string parameters (Pascal adaptation;
    CPython's wrapper rejects str args for tparm). }
  Acc := '';
  AddLog('tparm ' + BytesReprOfStr(
    TParm('%p1%s-%p2%s', ['a', 'b'])));
  Chk(Acc, 'tparm b''a-b''');
  { Manual: names field carries the full alias list. }
  Chk(Copy(Term.Names, 1, 5), 'xterm');
  { Manual: SetupTermByName has no database backend. }
  Acc := '';
  try
    SetupTermByName('xterm', -1);
    AddLog('setupterm ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR error setupterm: terminfo database lookup not available');
  { Manual: truncated terminfo data is rejected. }
  Acc := '';
  try
    Term2 := SetupTermFromBytes(StrBytesOf('short'));
    AddLog('parse ok');
    Term2.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR error invalid terminfo data');
  Term.Free;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
