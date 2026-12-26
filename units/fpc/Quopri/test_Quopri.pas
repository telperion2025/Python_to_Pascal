program test_Quopri;

{ Console test runner for Quopri. Expected values from real
  CPython 3.12 quopri.encodestring/decodestring output on
  2026-12-11. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, StreamX, Classes, PyErrors, Codecs, Json,
  Tempfile, Quopri;

{$I quopri_main_goldens.inc}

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

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function StrToBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(Ord(S[I]));
end;

function BytesToStr(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(B));
  for I := 0 to High(B) do
    Result[I + 1] := Chr(B[I]);
end;

var
  InS, OutS: TByteStream;
  Raw: TByteArray;

{ The command line, against src/base64_main_goldens.py }
procedure TestMain;
var
  J: TJsonValue;
  Bytes: TByteArray;
  Args: TStringArray;
  Tmp, Home, ErrorText, Text: string;
  Input, Output: TBytesStream;
  F: TFileStream;
  I, K, Code: Integer;
begin
  Home := GetCurrentDir;
  Tmp := Tempfile.Mkdtemp;
  SetCurrentDir(Tmp);
  for I := 0 to MainCount - 1 do
  begin
    J := Json.JsonParse(MainCases[I]);
    Args := nil;
    SetLength(Args, Length(J.Items[0].Items));
    for K := 0 to High(Args) do
      Args[K] := J.Items[0].Items[K].StringValue;
    Bytes := Codecs.CodecEncodeText(J.Items[1].StringValue, 'latin-1');
    F := TFileStream.Create('x.txt', fmCreate);
    if Bytes <> nil then
      F.WriteBuffer(Bytes[0], Length(Bytes));
    F.Free;
    Input := TBytesStream.Create(TBytes(Bytes));
    Output := TBytesStream.Create;
    try
      Code := Quopri.QuopriOutput(Args, Input, Output, ErrorText);
    except
      on E: EPyError do
      begin
        Code := 1;
        ErrorText := E.PyName + ': ' + E.Message + #10;
      end;
    end;
    Bytes := nil;
    SetLength(Bytes, Output.Size);
    if Output.Size > 0 then
      Move(Output.Bytes[0], Bytes[0], Output.Size);
    Text := Codecs.CodecDecodeBytes(Bytes, 'latin-1');
    Output.Free;
    Input.Free;
    CheckStr(MainExpected[I], Json.JsonDump(Json.JsonArray([
      Json.JsonInt(Code), Json.JsonString(Text),
      Json.JsonString(ErrorText)])), MainCases[I]);
  end;
  DeleteFile('x.txt');
  SetCurrentDir(Home);
  RemoveDir(Tmp);
end;

begin
  PassCount := 0;
  FailCount := 0;

  CheckStr('', BytesToStr(EncodeString(StrToBytes(''), false, false)), 'encode case 0 golden');
  CheckStr('Hello, World!' + Chr(10), BytesToStr(EncodeString(StrToBytes('Hello, World!' + Chr(10)), false, false)), 'encode case 1 golden');
  CheckStr('plain text no newline', BytesToStr(EncodeString(StrToBytes('plain text no newline'), false, false)), 'encode case 2 golden');
  CheckStr('a=20' + Chr(10), BytesToStr(EncodeString(StrToBytes('a ' + Chr(10)), false, false)), 'encode case 3 golden');
  CheckStr('a=09' + Chr(10), BytesToStr(EncodeString(StrToBytes('a' + Chr(9) + Chr(10)), false, false)), 'encode case 4 golden');
  CheckStr('abc=20', BytesToStr(EncodeString(StrToBytes('abc '), false, false)), 'encode case 5 golden');
  CheckStr('a=3Db=3D' + Chr(10), BytesToStr(EncodeString(StrToBytes('a=b=' + Chr(10)), false, false)), 'encode case 6 golden');
  CheckStr('=00=01=02=03=04=05=06=07=08=09' + Chr(10) + '=0B=0C' + Chr(13) + '=0E=0F=10=11=12=13=14=15=16=17=18=19=1A=1B=1C=1D=1E=1F !"#$%&''()*+,-=' + Chr(10) + './0123456789:;<=3D>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[' + Chr(92) + ']^_`abcdefghijklmnopqrstuv=' + Chr(10) + 'wxyz{|}~=7F=80=81=82=83=84=85=86=87=88=89=8A=8B=8C=8D=8E=8F=90=91=92=93=94=' + Chr(10) + '=95=96=97=98=99=9A=9B=9C=9D=9E=9F=A0=A1=A2=A3=A4=A5=A6=A7=A8=A9=AA=AB=AC=AD=' + Chr(10) + '=AE=AF=B0=B1=B2=B3=B4=B5=B6=B7=B8=B9=BA=BB=BC=BD=BE=BF=C0=C1=C2=C3=C4=C5=C6=' + Chr(10) + '=C7=C8=C9=CA=CB=CC=CD=CE=CF=D0=D1=D2=D3=D4=D5=D6=D7=D8=D9=DA=DB=DC=DD=DE=DF=' + Chr(10) + '=E0=E1=E2=E3=E4=E5=E6=E7=E8=E9=EA=EB=EC=ED=EE=EF=F0=F1=F2=F3=F4=F5=F6=F7=F8=' + Chr(10) + '=F9=FA=FB=FC=FD=FE=FF', BytesToStr(EncodeString(StrToBytes(Chr(0) + Chr(1) + Chr(2) + Chr(3) + Chr(4) + Chr(5) + Chr(6) + Chr(7) + Chr(8) + Chr(9) + Chr(10) + Chr(11) + Chr(12) + Chr(13) + Chr(14) + Chr(15) + Chr(16) + Chr(17) + Chr(18) + Chr(19) + Chr(20) + Chr(21) + Chr(22) + Chr(23) + Chr(24) + Chr(25) + Chr(26) + Chr(27) + Chr(28) + Chr(29) + Chr(30) + Chr(31) + ' !"#$%&''()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[' + Chr(92) + ']^_`abcdefghijklmnopqrstuvwxyz{|}~' + Chr(127) + Chr(128) + Chr(129) + Chr(130) + Chr(131) + Chr(132) + Chr(133) + Chr(134) + Chr(135) + Chr(136) + Chr(137) + Chr(138) + Chr(139) + Chr(140) + Chr(141) + Chr(142) + Chr(143) + Chr(144) + Chr(145) + Chr(146) + Chr(147) + Chr(148) + Chr(149) + Chr(150) + Chr(151) + Chr(152) + Chr(153) + Chr(154) + Chr(155) + Chr(156) + Chr(157) + Chr(158) + Chr(159) + Chr(160) + Chr(161) + Chr(162) + Chr(163) + Chr(164) + Chr(165) + Chr(166) + Chr(167) + Chr(168) + Chr(169) + Chr(170) + Chr(171) + Chr(172) + Chr(173) + Chr(174) + Chr(175) + Chr(176) + Chr(177) + Chr(178) + Chr(179) + Chr(180) + Chr(181) + Chr(182) + Chr(183) + Chr(184) + Chr(185) + Chr(186) + Chr(187) + Chr(188) + Chr(189) + Chr(190) + Chr(191) + Chr(192) + Chr(193) + Chr(194) + Chr(195) + Chr(196) + Chr(197) + Chr(198) + Chr(199) + Chr(200) + Chr(201) + Chr(202) + Chr(203) + Chr(204) + Chr(205) + Chr(206) + Chr(207) + Chr(208) + Chr(209) + Chr(210) + Chr(211) + Chr(212) + Chr(213) + Chr(214) + Chr(215) + Chr(216) + Chr(217) + Chr(218) + Chr(219) + Chr(220) + Chr(221) + Chr(222) + Chr(223) + Chr(224) + Chr(225) + Chr(226) + Chr(227) + Chr(228) + Chr(229) + Chr(230) + Chr(231) + Chr(232) + Chr(233) + Chr(234) + Chr(235) + Chr(236) + Chr(237) + Chr(238) + Chr(239) + Chr(240) + Chr(241) + Chr(242) + Chr(243) + Chr(244) + Chr(245) + Chr(246) + Chr(247) + Chr(248) + Chr(249) + Chr(250) + Chr(251) + Chr(252) + Chr(253) + Chr(254) + Chr(255)), false, false)), 'encode case 7 golden');
  CheckStr('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa=' + Chr(10) + 'aaaaaaaaaaaaaaaaaaaaaaaaa', BytesToStr(EncodeString(StrToBytes('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'), false, false)), 'encode case 8 golden');
  CheckStr('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa=' + Chr(10) + '=FFbbbbbbbbbb', BytesToStr(EncodeString(StrToBytes('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa' + Chr(255) + 'bbbbbbbbbb'), false, false)), 'encode case 9 golden');
  CheckStr('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa=' + Chr(10) + '=FF', BytesToStr(EncodeString(StrToBytes('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa' + Chr(255)), false, false)), 'encode case 10 golden');
  CheckStr('a' + Chr(13) + Chr(10) + 'b' + Chr(13) + Chr(10), BytesToStr(EncodeString(StrToBytes('a' + Chr(13) + Chr(10) + 'b' + Chr(13) + Chr(10)), false, false)), 'encode case 11 golden');
  CheckStr('a' + Chr(10) + 'b' + Chr(10) + 'c' + Chr(10), BytesToStr(EncodeString(StrToBytes('a' + Chr(10) + 'b' + Chr(13) + Chr(10) + 'c' + Chr(10)), false, false)), 'encode case 12 golden');
  CheckStr('a' + Chr(13) + 'b' + Chr(10), BytesToStr(EncodeString(StrToBytes('a' + Chr(13) + 'b' + Chr(10)), false, false)), 'encode case 13 golden');
  CheckStr('=2E' + Chr(10), BytesToStr(EncodeString(StrToBytes('.' + Chr(10)), false, false)), 'encode case 14 golden');
  CheckStr('.a' + Chr(10), BytesToStr(EncodeString(StrToBytes('.a' + Chr(10)), false, false)), 'encode case 15 golden');
  CheckStr('..', BytesToStr(EncodeString(StrToBytes('..'), false, false)), 'encode case 16 golden');
  CheckStr('=2E=00x', BytesToStr(EncodeString(StrToBytes('.' + Chr(0) + 'x'), false, false)), 'encode case 17 golden');
  CheckStr('a=20b=09c' + Chr(10), BytesToStr(EncodeString(StrToBytes('a b' + Chr(9) + 'c' + Chr(10)), true, false)), 'encode case 18 golden');
  CheckStr('a b' + Chr(9) + 'c' + Chr(10), BytesToStr(EncodeString(StrToBytes('a b' + Chr(9) + 'c' + Chr(10)), false, false)), 'encode case 19 golden');
  CheckStr('a_b=5Fc=3Dd' + Chr(10), BytesToStr(EncodeString(StrToBytes('a b_c=d' + Chr(10)), false, true)), 'encode case 20 golden');
  CheckStr('=5Funder=5Fscore=5F' + Chr(10), BytesToStr(EncodeString(StrToBytes('_under_score_' + Chr(10)), false, true)), 'encode case 21 golden');
  CheckStr('x=20y=09z' + Chr(10), BytesToStr(EncodeString(StrToBytes('x y' + Chr(9) + 'z' + Chr(10)), true, true)), 'encode case 22 golden');
  CheckStr('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa', BytesToStr(EncodeString(StrToBytes('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'), false, false)), 'encode case 23 golden');
  CheckStr('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa', BytesToStr(EncodeString(StrToBytes('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'), false, false)), 'encode case 24 golden');
  CheckStr('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa=' + Chr(10) + 'aa' + Chr(10), BytesToStr(EncodeString(StrToBytes('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa' + Chr(10)), false, false)), 'encode case 25 golden');
  CheckStr('line1' + Chr(10) + 'line2=20' + Chr(10) + 'line3=09' + Chr(10) + 'end=20', BytesToStr(EncodeString(StrToBytes('line1' + Chr(10) + 'line2 ' + Chr(10) + 'line3' + Chr(9) + Chr(10) + 'end '), false, false)), 'encode case 26 golden');
  CheckStr('=00=01=02=7F=80=FF', BytesToStr(EncodeString(StrToBytes(Chr(0) + Chr(1) + Chr(2) + Chr(127) + Chr(128) + Chr(255)), false, false)), 'encode case 27 golden');
  CheckStr('word word word word word word word word word word word word word word word =' + Chr(10) + 'word word word word word word word word word word word word word word word=20' + Chr(10), BytesToStr(EncodeString(StrToBytes('word word word word word word word word word word word word word word word word word word word word word word word word word word word word word word ' + Chr(10)), false, false)), 'encode case 28 golden');
  CheckStr('', BytesToStr(DecodeString(StrToBytes(''), false)), 'decode case 0 golden');
  CheckStr('Hello, World!' + Chr(10), BytesToStr(DecodeString(StrToBytes('Hello, World!' + Chr(10)), false)), 'decode case 1 golden');
  CheckStr('a b' + Chr(9) + 'c', BytesToStr(DecodeString(StrToBytes('a=20b=09c'), false)), 'decode case 2 golden');
  CheckStr('a' + Chr(255) + Chr(255) + Chr(10), BytesToStr(DecodeString(StrToBytes('a=ff=FF=0a'), false)), 'decode case 3 golden');
  CheckStr('abcd', BytesToStr(DecodeString(StrToBytes('ab=' + Chr(10) + 'cd'), false)), 'decode case 4 golden');
  CheckStr('abcd', BytesToStr(DecodeString(StrToBytes('ab=' + Chr(13) + Chr(10) + 'cd'), false)), 'decode case 5 golden');
  CheckStr('ab', BytesToStr(DecodeString(StrToBytes('ab=' + Chr(13) + 'cd' + Chr(10)), false)), 'decode case 6 golden');
  CheckStr('a=b', BytesToStr(DecodeString(StrToBytes('a==b'), false)), 'decode case 7 golden');
  CheckStr('ab', BytesToStr(DecodeString(StrToBytes('ab='), false)), 'decode case 8 golden');
  CheckStr('ab=A', BytesToStr(DecodeString(StrToBytes('ab=A'), false)), 'decode case 9 golden');
  CheckStr('ab=ZZ', BytesToStr(DecodeString(StrToBytes('ab=ZZ'), false)), 'decode case 10 golden');
  CheckStr('ab=2', BytesToStr(DecodeString(StrToBytes('ab=2'), false)), 'decode case 11 golden');
  CheckStr('AB', BytesToStr(DecodeString(StrToBytes('=41=42='), false)), 'decode case 12 golden');
  CheckStr('a b c', BytesToStr(DecodeString(StrToBytes('a_b_c'), true)), 'decode case 13 golden');
  CheckStr('a_b_c', BytesToStr(DecodeString(StrToBytes('a_b_c'), false)), 'decode case 14 golden');
  CheckStr('trail  ' + Chr(10) + 'next' + Chr(9) + Chr(10), BytesToStr(DecodeString(StrToBytes('trail  ' + Chr(10) + 'next' + Chr(9) + Chr(10)), false)), 'decode case 15 golden');
  CheckStr('no newline at end', BytesToStr(DecodeString(StrToBytes('no newline at end'), false)), 'decode case 16 golden');
  CheckStr('=20', BytesToStr(DecodeString(StrToBytes('==20'), false)), 'decode case 17 golden');
  CheckStr('x=y', BytesToStr(DecodeString(StrToBytes('x=3Dy'), false)), 'decode case 18 golden');
  CheckStr(Chr(0) + Chr(1) + Chr(2) + Chr(3) + Chr(4) + Chr(5) + Chr(6) + Chr(7) + Chr(8) + Chr(9) + Chr(10) + Chr(11) + Chr(12) + Chr(13) + Chr(14) + Chr(15) + Chr(16) + Chr(17) + Chr(18) + Chr(19) + Chr(20) + Chr(21) + Chr(22) + Chr(23) + Chr(24) + Chr(25) + Chr(26) + Chr(27) + Chr(28) + Chr(29) + Chr(30) + Chr(31) + ' !"#$%&''()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[' + Chr(92) + ']^_`abcdefghijklmnopqrstuvwxyz{|}~' + Chr(127) + Chr(128) + Chr(129) + Chr(130) + Chr(131) + Chr(132) + Chr(133) + Chr(134) + Chr(135) + Chr(136) + Chr(137) + Chr(138) + Chr(139) + Chr(140) + Chr(141) + Chr(142) + Chr(143) + Chr(144) + Chr(145) + Chr(146) + Chr(147) + Chr(148) + Chr(149) + Chr(150) + Chr(151) + Chr(152) + Chr(153) + Chr(154) + Chr(155) + Chr(156) + Chr(157) + Chr(158) + Chr(159) + Chr(160) + Chr(161) + Chr(162) + Chr(163) + Chr(164) + Chr(165) + Chr(166) + Chr(167) + Chr(168) + Chr(169) + Chr(170) + Chr(171) + Chr(172) + Chr(173) + Chr(174) + Chr(175) + Chr(176) + Chr(177) + Chr(178) + Chr(179) + Chr(180) + Chr(181) + Chr(182) + Chr(183) + Chr(184) + Chr(185) + Chr(186) + Chr(187) + Chr(188) + Chr(189) + Chr(190) + Chr(191) + Chr(192) + Chr(193) + Chr(194) + Chr(195) + Chr(196) + Chr(197) + Chr(198) + Chr(199) + Chr(200) + Chr(201) + Chr(202) + Chr(203) + Chr(204) + Chr(205) + Chr(206) + Chr(207) + Chr(208) + Chr(209) + Chr(210) + Chr(211) + Chr(212) + Chr(213) + Chr(214) + Chr(215) + Chr(216) + Chr(217) + Chr(218) + Chr(219) + Chr(220) + Chr(221) + Chr(222) + Chr(223) + Chr(224) + Chr(225) + Chr(226) + Chr(227) + Chr(228) + Chr(229) + Chr(230) + Chr(231) + Chr(232) + Chr(233) + Chr(234) + Chr(235) + Chr(236) + Chr(237) + Chr(238) + Chr(239) + Chr(240) + Chr(241) + Chr(242) + Chr(243) + Chr(244) + Chr(245) + Chr(246) + Chr(247) + Chr(248) + Chr(249) + Chr(250) + Chr(251) + Chr(252) + Chr(253) + Chr(254) + Chr(255), BytesToStr(DecodeString(StrToBytes(Chr(0) + Chr(1) + Chr(2) + Chr(3) + Chr(4) + Chr(5) + Chr(6) + Chr(7) + Chr(8) + Chr(9) + Chr(10) + Chr(11) + Chr(12) + Chr(13) + Chr(14) + Chr(15) + Chr(16) + Chr(17) + Chr(18) + Chr(19) + Chr(20) + Chr(21) + Chr(22) + Chr(23) + Chr(24) + Chr(25) + Chr(26) + Chr(27) + Chr(28) + Chr(29) + Chr(30) + Chr(31) + ' !"#$%&''()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[' + Chr(92) + ']^_`abcdefghijklmnopqrstuvwxyz{|}~' + Chr(127) + Chr(128) + Chr(129) + Chr(130) + Chr(131) + Chr(132) + Chr(133) + Chr(134) + Chr(135) + Chr(136) + Chr(137) + Chr(138) + Chr(139) + Chr(140) + Chr(141) + Chr(142) + Chr(143) + Chr(144) + Chr(145) + Chr(146) + Chr(147) + Chr(148) + Chr(149) + Chr(150) + Chr(151) + Chr(152) + Chr(153) + Chr(154) + Chr(155) + Chr(156) + Chr(157) + Chr(158) + Chr(159) + Chr(160) + Chr(161) + Chr(162) + Chr(163) + Chr(164) + Chr(165) + Chr(166) + Chr(167) + Chr(168) + Chr(169) + Chr(170) + Chr(171) + Chr(172) + Chr(173) + Chr(174) + Chr(175) + Chr(176) + Chr(177) + Chr(178) + Chr(179) + Chr(180) + Chr(181) + Chr(182) + Chr(183) + Chr(184) + Chr(185) + Chr(186) + Chr(187) + Chr(188) + Chr(189) + Chr(190) + Chr(191) + Chr(192) + Chr(193) + Chr(194) + Chr(195) + Chr(196) + Chr(197) + Chr(198) + Chr(199) + Chr(200) + Chr(201) + Chr(202) + Chr(203) + Chr(204) + Chr(205) + Chr(206) + Chr(207) + Chr(208) + Chr(209) + Chr(210) + Chr(211) + Chr(212) + Chr(213) + Chr(214) + Chr(215) + Chr(216) + Chr(217) + Chr(218) + Chr(219) + Chr(220) + Chr(221) + Chr(222) + Chr(223) + Chr(224) + Chr(225) + Chr(226) + Chr(227) + Chr(228) + Chr(229) + Chr(230) + Chr(231) + Chr(232) + Chr(233) + Chr(234) + Chr(235) + Chr(236) + Chr(237) + Chr(238) + Chr(239) + Chr(240) + Chr(241) + Chr(242) + Chr(243) + Chr(244) + Chr(245) + Chr(246) + Chr(247) + Chr(248) + Chr(249) + Chr(250) + Chr(251) + Chr(252) + Chr(253) + Chr(254) + Chr(255)), false)), 'decode case 19 golden');

  { helper-function goldens (CPython quopri.needsquoting/quote/ishex) }
  Check(NeedsQuoting(Ord(' '), True, False), 'needsquoting space quotetabs golden');
  Check(not NeedsQuoting(Ord(' '), False, False), 'needsquoting space plain golden');
  Check(NeedsQuoting(Ord('_'), False, True), 'needsquoting underscore header golden');
  Check(not NeedsQuoting(Ord('_'), False, False), 'needsquoting underscore plain golden');
  Check(NeedsQuoting(Ord('='), False, False), 'needsquoting escape golden');
  Check(NeedsQuoting(0, False, False), 'needsquoting nul golden');
  Check(NeedsQuoting(127, False, False), 'needsquoting del golden');
  Check(not NeedsQuoting(Ord('a'), True, True), 'needsquoting letter golden');
  CheckStr('=3D', QuoteByte(Ord('=')), 'quote escape golden');
  CheckStr('=00', QuoteByte(0), 'quote nul golden');
  CheckStr('=FF', QuoteByte(255), 'quote ff golden');
  Check(IsHexByte(Ord('9')) and IsHexByte(Ord('f')) and IsHexByte(Ord('F')), 'ishex golden');
  Check(not IsHexByte(Ord('g')) and not IsHexByte(Ord('/')), 'not ishex golden');
  Check(MaxLineSize = 76, 'maxlinesize golden');

  { stream forms round trip through the in-memory core }
  InS := StreamFromBytes(StrToBytes('a b' + Chr(10) + 'c=d'));
  OutS := StreamCreate;
  EncodeStream(InS, OutS, False, False);
  Raw := StreamToBytes(OutS);
  CheckStr('a b' + Chr(10) + 'c=3Dd', BytesToStr(Raw), 'encode stream golden');
  OutS := StreamCreate;
  DecodeStream(InS, OutS, False);
  CheckStr('', BytesToStr(StreamToBytes(OutS)), 'decode stream drained golden');

  { round trips }
  CheckStr('Hello' + Chr(9) + 'World' + Chr(0) + Chr(255),
    BytesToStr(DecodeString(EncodeString(
      StrToBytes('Hello' + Chr(9) + 'World' + Chr(0) + Chr(255))))),
    'round trip golden');
  CheckStr('a b' + Chr(10) + 'c d',
    BytesToStr(DecodeString(EncodeString(
      StrToBytes('a b' + Chr(10) + 'c d'), False, True), True)),
    'round trip header golden');

  TestMain;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
