program test_Encodings;

{ Console test runner for Encodings. Expected values from
  real CPython 3.12 probed 2026-12-13 (encodings package).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, md5, Codecs, Encodings;

{$I encodings_goldens.inc}
{$I cjk_encode_goldens.inc}

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;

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

procedure CheckStr(const Expected, Actual: string;
  const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])',
      [Expected, Actual]));
end;

function SB(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function Hx(const B: TByteArray): string;
const
  H: string = '0123456789abcdef';
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + H[(B[I] shr 4) + 1] +
      H[(B[I] and 15) + 1];
end;

procedure CheckBytes(const ExpHex: string;
  const Got: TByteArray; const What: string);
var
  GotHex: string;
begin
  GotHex := Hx(Got);
  Check(GotHex = ExpHex,
    What + Format(' (expected hex [%s], got [%s])',
      [ExpHex, GotHex]));
end;

procedure CheckText(const ExpHex: string;
  const Got: string; const What: string);
var
  GotHex: string;
begin
  GotHex := Hx(SB(Got));
  Check(GotHex = ExpHex,
    What + Format(' (expected hex [%s], got [%s])',
      [ExpHex, GotHex]));
end;

function CatBytes(const A, B: TByteArray): TByteArray;
var
  I: Integer;
begin
  Result := System.Copy(A);
  SetLength(Result, Length(A) + Length(B));
  for I := 0 to High(B) do
    Result[Length(A) + I] := B[I];
end;

function EnField(const S: string; Index: Integer; Sep: Char): string;
var
  I, N, Start: Integer;
begin
  N := 0;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      if N = Index then
        Exit(Copy(S, Start, I - Start));
      Inc(N);
      Start := I + 1;
    end;
  Result := '';
end;

function EnUnhex(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(S, 2 * I + 1, 2));
end;

function EnUnhexText(const S: string): string;
var
  B: TByteArray;
begin
  B := EnUnhex(S);
  Result := '';
  SetLength(Result, Length(B));
  if Length(B) > 0 then
    Move(B[0], Result[1], Length(B));
end;

function EnPartCount(const S: string): Integer;
var
  I: Integer;
begin
  Result := 1;
  for I := 1 to Length(S) do
    if S[I] = ',' then
      Inc(Result);
end;

function EnRun(const Op: string): string;
var
  Name, Codec, Errors, Data: string;
  Dec: TIncrementalDecoder;
  Enc: TIncrementalEncoder;
  Acc: string;
  AccB: TByteArray;
  I: Integer;
begin
  Name := EnField(Op, 0, #1);
  Codec := EnField(Op, 1, #1);
  if Name = 'lookup' then
    Exit(LookupCodec(Codec).Name);
  Errors := EnField(Op, 2, #1);
  Data := EnField(Op, 3, #1);
  if Name = 'dec' then
    Result := Hx(SB(CodecDecodeBytes(EnUnhex(Data), Codec, Errors)))
  else if Name = 'enc' then
    Result := Hx(CodecEncodeText(EnUnhexText(Data), Codec, Errors))
  else if Name = 'idec' then
  begin
    Dec := GetIncrementalDecoder(Codec, Errors);
    try
      Acc := '';
      if Data <> '' then
        for I := 0 to EnPartCount(Data) - 1 do
          Acc := Acc + Dec.Decode(EnUnhex(EnField(Data, I, ',')), False);
      Acc := Acc + Dec.Decode(nil, True);
    finally
      Dec.Free;
    end;
    Result := Hx(SB(Acc));
  end
  else if Name = 'ienc' then
  begin
    Enc := GetIncrementalEncoder(Codec, Errors);
    try
      AccB := nil;
      if Data <> '' then
        for I := 0 to EnPartCount(Data) - 1 do
          AccB := CatBytes(AccB,
            Enc.Encode(EnUnhexText(EnField(Data, I, ',')), False));
      AccB := CatBytes(AccB, Enc.Encode('', True));
    finally
      Enc.Free;
    end;
    Result := Hx(AccB);
  end
  else
    Result := 'unknown op ' + Name;
end;

procedure TestGoldens;
var
  N: Integer;
  Got: string;
begin
  for N := 0 to EnGoldenCount - 1 do
  begin
    try
      Got := EnRun(EnGoldenOps[N]);
    except
      on E: Exception do
        Got := 'ERR ' + E.Message;
    end;
    if Got <> EnGoldenExpected[N] then
      Check(False, Format('golden %d %s (expected [%s], got [%s])',
        [N, StringReplace(EnGoldenOps[N], #1, ' ', [rfReplaceAll]),
         EnGoldenExpected[N], Got]))
    else
      Check(True, '');
  end;
end;

procedure ResetCatch;
begin
  Caught := False;
  EMsg := '';
  EClass := '';
end;

procedure Capture(E: Exception);
begin
  Caught := True;
  EMsg := E.Message;
  EClass := E.ClassName;
end;

procedure CheckErr(const ExpMsg, What: string);
begin
  Check(Caught and (EMsg = ExpMsg),
    What + Format(' (expected error [%s], got [%s] [%s])',
      [ExpMsg, EClass, EMsg]));
end;

{ every character in every CJK encoding }
procedure TestCjkEncode;
var
  I, Cp: Integer;
  Text, Data, Part: string;
  Bytes: TByteArray;
begin
  for I := 0 to High(CjkEncodeDigests) do
  begin
    Data := '';
    Text := '';
    for Cp := 0 to $2FFFF do
    begin
      if Cp < $80 then
        Text := Text + Chr(Cp) + #10
      else if Cp < $800 then
        Text := Text + Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F)) +
          #10
      else if (Cp >= $D800) and (Cp < $E000) then
        { no surrogates }
      else if Cp < $10000 then
        Text := Text + Chr($E0 or (Cp shr 12)) +
          Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F)) + #10
      else
        Text := Text + Chr($F0 or (Cp shr 18)) +
          Chr($80 or ((Cp shr 12) and $3F)) +
          Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F)) + #10;
      if Cp mod 1024 = 1023 then
      begin
        Bytes := Codecs.CodecEncodeText(Text, CjkEncodeDigests[I, 0],
          'ignore');
        SetString(Part, PChar(Bytes), Length(Bytes));
        Data := Data + Part;
        Text := '';
      end;
    end;
    CheckStr(CjkEncodeDigests[I, 1], md5.MD5Print(md5.MD5String(Data)),
      'all characters in ' + CjkEncodeDigests[I, 0]);
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  CheckStr('cp437', LookupCodec('ibm437').Name, 'alias ibm437');
  CheckStr('cp850', LookupCodec('cp850').Name, 'cp850');
  CheckStr('iso8859-2', LookupCodec('latin2').Name, 'alias latin2');
  CheckStr('iso8859-5', LookupCodec('cyrillic').Name, 'alias cyrillic');
  ResetCatch;
  try
    LookupCodec('mac');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('unknown encoding: mac', 'mac unknown like CPython');
  CheckStr('punycode', LookupCodec('punycode').Name, 'punycode');
  CheckStr('idna', LookupCodec('idna').Name, 'idna');
  CheckStr('cp866', LookupCodec('866').Name, 'alias 866');
  CheckStr('shift_jis', LookupCodec('shift_jis').Name,
    'shift_jis registered');
  CheckStr('shift_jis', LookupCodec('sjis').Name, 'alias sjis');
  CheckStr('big5', LookupCodec('big5').Name, 'big5 registered');
  CheckStr('iso2022_jp', LookupCodec('iso2022_jp').Name,
    'iso2022_jp registered');

  CheckBytes('81', CodecEncodeText('' + Chr(195) + '' + Chr(188) + '', 'cp437', 'strict'), 'enc cp437 ''' + Chr(195) + '' + Chr(188) + '''');
  CheckBytes('c16fc2', CodecEncodeText('A' + Chr(228) + '' + Chr(184) + '' + Chr(173) + 'B', 'cp500', 'replace'), 'enc cp500 ''A' + Chr(228) + '' + Chr(184) + '' + Chr(173) + 'B''');
  ResetCatch;
  try
    CodecEncodeText('A' + Chr(228) + '' + Chr(184) + '' + Chr(173) + 'B', 'cp437', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''charmap'' codec can''t encode character ''' + Chr(92) + 'u4e2d'' in position 1: character maps to <undefined>', 'enc cp437 ''A' + Chr(228) + '' + Chr(184) + '' + Chr(173) + 'B''');
  CheckBytes('a4', CodecEncodeText('' + Chr(226) + '' + Chr(130) + '' + Chr(172) + '', 'iso8859-15', 'strict'), 'enc iso8859-15 ''' + Chr(226) + '' + Chr(130) + '' + Chr(172) + '''');
  CheckBytes('f0d2c9d7c5d4', CodecEncodeText('' + Chr(208) + '' + Chr(159) + '' + Chr(209) + '' + Chr(128) + '' + Chr(208) + '' + Chr(184) + '' + Chr(208) + '' + Chr(178) + '' + Chr(208) + '' + Chr(181) + '' + Chr(209) + '' + Chr(130) + '', 'koi8-r', 'strict'), 'enc koi8-r ''' + Chr(208) + '' + Chr(159) + '' + Chr(209) + '' + Chr(128) + '' + Chr(208) + '' + Chr(184) + '' + Chr(208) + '' + Chr(178) + '' + Chr(208) + '' + Chr(181) + '' + Chr(209) + '' + Chr(130) + '''');
  CheckBytes('cff0e8e2e5f2', CodecEncodeText('' + Chr(208) + '' + Chr(159) + '' + Chr(209) + '' + Chr(128) + '' + Chr(208) + '' + Chr(184) + '' + Chr(208) + '' + Chr(178) + '' + Chr(208) + '' + Chr(181) + '' + Chr(209) + '' + Chr(130) + '', 'cp1251', 'strict'), 'enc cp1251 ''' + Chr(208) + '' + Chr(159) + '' + Chr(209) + '' + Chr(128) + '' + Chr(208) + '' + Chr(184) + '' + Chr(208) + '' + Chr(178) + '' + Chr(208) + '' + Chr(181) + '' + Chr(209) + '' + Chr(130) + '''');
  CheckBytes('6361668e', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '', 'mac-roman', 'strict'), 'enc mac-roman ''caf' + Chr(195) + '' + Chr(169) + '''');
  CheckBytes('e1', CodecEncodeText('' + Chr(195) + '' + Chr(159) + '', 'cp850', 'strict'), 'enc cp850 ''' + Chr(195) + '' + Chr(159) + '''');
  CheckText('c3bc', CodecDecodeBytes(SB('' + Chr(129) + ''), 'cp437', 'strict'), 'dec cp437 b''' + Chr(92) + 'x81''');
  CheckText('d0a3d0b0d0b1d0b2', CodecDecodeBytes(SB('' + Chr(147) + '' + Chr(160) + '' + Chr(161) + '' + Chr(162) + ''), 'cp866', 'strict'), 'dec cp866 b''' + Chr(92) + 'x93' + Chr(92) + 'xa0' + Chr(92) + 'xa1' + Chr(92) + 'xa2''');
  CheckText('e282ac', CodecDecodeBytes(SB('' + Chr(164) + ''), 'iso8859-15', 'strict'), 'dec iso8859-15 b''' + Chr(92) + 'xa4''');
  CheckText('c3a9', CodecDecodeBytes(SB('' + Chr(142) + ''), 'mac-roman', 'strict'), 'dec mac-roman b''' + Chr(92) + 'x8e''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('A' + Chr(129) + 'B'), 'cp1252', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''charmap'' codec can''t decode byte 0x81 in position 1: character maps to <undefined>', 'dec cp1252 b''A' + Chr(92) + 'x81B''');
  CheckText('000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7fc387c3bcc3a9c3a2c3a4c3a0c3a5c3a7c3aac3abc3a8c3afc3aec3acc384c385c389c3a6c386c3b4c3b6c3b2c3bbc3b9c3bfc396c39cc2a2c2a3c2a5e282a7c692c3a1c3adc3b3c3bac3b1c391c2aac2bac2bfe28c90c2acc2bdc2bcc2a1c2abc2bbe29691e29692e29693e29482e294a4e295a1e295a2e29596e29595e295a3e29591e29597e2959de2959ce2959be29490e29494e294b4e294ace2949ce29480e294bce2959ee2959fe2959ae29594e295a9e295a6e295a0e29590e295ace295a7e295a8e295a4e295a5e29599e29598e29592e29593e295abe295aae29498e2948ce29688e29684e2968ce29690e29680ceb1c39fce93cf80cea3cf83c2b5cf84cea6ce98cea9ceb4e2889ecf86ceb5e288a9e289a1c2b1e289a5e289a4e28ca0e28ca1c3b7e28988c2b0e28899c2b7e2889ae281bfc2b2e296a0c2a0', CodecDecodeBytes(SB('' + Chr(0) + '' + Chr(1) + '' + Chr(2) + '' + Chr(3) + '' + Chr(4) + '' + Chr(5) + '' + Chr(6) + '' + Chr(7) + '' + Chr(8) + '' + Chr(9) + '' + Chr(10) + '' + Chr(11) + '' + Chr(12) + '' + Chr(13) + '' + Chr(14) + '' + Chr(15) + '' + Chr(16) + '' + Chr(17) + '' + Chr(18) + '' + Chr(19) + '' + Chr(20) + '' + Chr(21) + '' + Chr(22) + '' + Chr(23) + '' + Chr(24) + '' + Chr(25) + '' + Chr(26) + '' + Chr(27) + '' + Chr(28) + '' + Chr(29) + '' + Chr(30) + '' + Chr(31) + ' !"#$%&''()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[' + Chr(92) + ']^_`abcdefghijklmnopqrstuvwxyz{|}~' + Chr(127) + '' + Chr(128) + '' + Chr(129) + '' + Chr(130) + '' + Chr(131) + '' + Chr(132) + '' + Chr(133) + '' + Chr(134) + '' + Chr(135) + '' + Chr(136) + '' + Chr(137) + '' + Chr(138) + '' + Chr(139) + '' + Chr(140) + '' + Chr(141) + '' + Chr(142) + '' + Chr(143) + '' + Chr(144) + '' + Chr(145) + '' + Chr(146) + '' + Chr(147) + '' + Chr(148) + '' + Chr(149) + '' + Chr(150) + '' + Chr(151) + '' + Chr(152) + '' + Chr(153) + '' + Chr(154) + '' + Chr(155) + '' + Chr(156) + '' + Chr(157) + '' + Chr(158) + '' + Chr(159) + '' + Chr(160) + '' + Chr(161) + '' + Chr(162) + '' + Chr(163) + '' + Chr(164) + '' + Chr(165) + '' + Chr(166) + '' + Chr(167) + '' + Chr(168) + '' + Chr(169) + '' + Chr(170) + '' + Chr(171) + '' + Chr(172) + '' + Chr(173) + '' + Chr(174) + '' + Chr(175) + '' + Chr(176) + '' + Chr(177) + '' + Chr(178) + '' + Chr(179) + '' + Chr(180) + '' + Chr(181) + '' + Chr(182) + '' + Chr(183) + '' + Chr(184) + '' + Chr(185) + '' + Chr(186) + '' + Chr(187) + '' + Chr(188) + '' + Chr(189) + '' + Chr(190) + '' + Chr(191) + '' + Chr(192) + '' + Chr(193) + '' + Chr(194) + '' + Chr(195) + '' + Chr(196) + '' + Chr(197) + '' + Chr(198) + '' + Chr(199) + '' + Chr(200) + '' + Chr(201) + '' + Chr(202) + '' + Chr(203) + '' + Chr(204) + '' + Chr(205) + '' + Chr(206) + '' + Chr(207) + '' + Chr(208) + '' + Chr(209) + '' + Chr(210) + '' + Chr(211) + '' + Chr(212) + '' + Chr(213) + '' + Chr(214) + '' + Chr(215) + '' + Chr(216) + '' + Chr(217) + '' + Chr(218) + '' + Chr(219) + '' + Chr(220) + '' + Chr(221) + '' + Chr(222) + '' + Chr(223) + '' + Chr(224) + '' + Chr(225) + '' + Chr(226) + '' + Chr(227) + '' + Chr(228) + '' + Chr(229) + '' + Chr(230) + '' + Chr(231) + '' + Chr(232) + '' + Chr(233) + '' + Chr(234) + '' + Chr(235) + '' + Chr(236) + '' + Chr(237) + '' + Chr(238) + '' + Chr(239) + '' + Chr(240) + '' + Chr(241) + '' + Chr(242) + '' + Chr(243) + '' + Chr(244) + '' + Chr(245) + '' + Chr(246) + '' + Chr(247) + '' + Chr(248) + '' + Chr(249) + '' + Chr(250) + '' + Chr(251) + '' + Chr(252) + '' + Chr(253) + '' + Chr(254) + '' + Chr(255) + ''), 'cp437', 'replace'), 'dec cp437 b''' + Chr(92) + 'x00' + Chr(92) + 'x01' + Chr(92) + 'x02' + Chr(92) + 'x03' + Chr(92) + 'x04' + Chr(92) + 'x');
  CheckText('000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7fe29480e29482e2948ce29490e29494e29498e2949ce294a4e294ace294b4e294bce29680e29684e29688e2968ce29690e29691e29692e29693e28ca0e296a0e28899e2889ae28988e289a4e289a5c2a0e28ca1c2b0c2b2c2b7c3b7e29590e29591e29592d191e29593e29594e29595e29596e29597e29598e29599e2959ae2959be2959ce2959de2959ee2959fe295a0e295a1d081e295a2e295a3e295a4e295a5e295a6e295a7e295a8e295a9e295aae295abe295acc2a9d18ed0b0d0b1d186d0b4d0b5d184d0b3d185d0b8d0b9d0bad0bbd0bcd0bdd0bed0bfd18fd180d181d182d183d0b6d0b2d18cd18bd0b7d188d18dd189d187d18ad0aed090d091d0a6d094d095d0a4d093d0a5d098d099d09ad09bd09cd09dd09ed09fd0afd0a0d0a1d0a2d0a3d096d092d0acd0abd097d0a8d0add0a9d0a7d0aa', CodecDecodeBytes(SB('' + Chr(0) + '' + Chr(1) + '' + Chr(2) + '' + Chr(3) + '' + Chr(4) + '' + Chr(5) + '' + Chr(6) + '' + Chr(7) + '' + Chr(8) + '' + Chr(9) + '' + Chr(10) + '' + Chr(11) + '' + Chr(12) + '' + Chr(13) + '' + Chr(14) + '' + Chr(15) + '' + Chr(16) + '' + Chr(17) + '' + Chr(18) + '' + Chr(19) + '' + Chr(20) + '' + Chr(21) + '' + Chr(22) + '' + Chr(23) + '' + Chr(24) + '' + Chr(25) + '' + Chr(26) + '' + Chr(27) + '' + Chr(28) + '' + Chr(29) + '' + Chr(30) + '' + Chr(31) + ' !"#$%&''()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[' + Chr(92) + ']^_`abcdefghijklmnopqrstuvwxyz{|}~' + Chr(127) + '' + Chr(128) + '' + Chr(129) + '' + Chr(130) + '' + Chr(131) + '' + Chr(132) + '' + Chr(133) + '' + Chr(134) + '' + Chr(135) + '' + Chr(136) + '' + Chr(137) + '' + Chr(138) + '' + Chr(139) + '' + Chr(140) + '' + Chr(141) + '' + Chr(142) + '' + Chr(143) + '' + Chr(144) + '' + Chr(145) + '' + Chr(146) + '' + Chr(147) + '' + Chr(148) + '' + Chr(149) + '' + Chr(150) + '' + Chr(151) + '' + Chr(152) + '' + Chr(153) + '' + Chr(154) + '' + Chr(155) + '' + Chr(156) + '' + Chr(157) + '' + Chr(158) + '' + Chr(159) + '' + Chr(160) + '' + Chr(161) + '' + Chr(162) + '' + Chr(163) + '' + Chr(164) + '' + Chr(165) + '' + Chr(166) + '' + Chr(167) + '' + Chr(168) + '' + Chr(169) + '' + Chr(170) + '' + Chr(171) + '' + Chr(172) + '' + Chr(173) + '' + Chr(174) + '' + Chr(175) + '' + Chr(176) + '' + Chr(177) + '' + Chr(178) + '' + Chr(179) + '' + Chr(180) + '' + Chr(181) + '' + Chr(182) + '' + Chr(183) + '' + Chr(184) + '' + Chr(185) + '' + Chr(186) + '' + Chr(187) + '' + Chr(188) + '' + Chr(189) + '' + Chr(190) + '' + Chr(191) + '' + Chr(192) + '' + Chr(193) + '' + Chr(194) + '' + Chr(195) + '' + Chr(196) + '' + Chr(197) + '' + Chr(198) + '' + Chr(199) + '' + Chr(200) + '' + Chr(201) + '' + Chr(202) + '' + Chr(203) + '' + Chr(204) + '' + Chr(205) + '' + Chr(206) + '' + Chr(207) + '' + Chr(208) + '' + Chr(209) + '' + Chr(210) + '' + Chr(211) + '' + Chr(212) + '' + Chr(213) + '' + Chr(214) + '' + Chr(215) + '' + Chr(216) + '' + Chr(217) + '' + Chr(218) + '' + Chr(219) + '' + Chr(220) + '' + Chr(221) + '' + Chr(222) + '' + Chr(223) + '' + Chr(224) + '' + Chr(225) + '' + Chr(226) + '' + Chr(227) + '' + Chr(228) + '' + Chr(229) + '' + Chr(230) + '' + Chr(231) + '' + Chr(232) + '' + Chr(233) + '' + Chr(234) + '' + Chr(235) + '' + Chr(236) + '' + Chr(237) + '' + Chr(238) + '' + Chr(239) + '' + Chr(240) + '' + Chr(241) + '' + Chr(242) + '' + Chr(243) + '' + Chr(244) + '' + Chr(245) + '' + Chr(246) + '' + Chr(247) + '' + Chr(248) + '' + Chr(249) + '' + Chr(250) + '' + Chr(251) + '' + Chr(252) + '' + Chr(253) + '' + Chr(254) + '' + Chr(255) + ''), 'koi8-r', 'replace'), 'dec koi8-r b''' + Chr(92) + 'x00' + Chr(92) + 'x01' + Chr(92) + 'x02' + Chr(92) + 'x03' + Chr(92) + 'x04' + Chr(92) + 'x');
  CheckBytes('62636865722d6b7661', CodecEncodeText('b' + Chr(195) + '' + Chr(188) + 'cher', 'punycode', 'strict'), 'enc punycode ''b' + Chr(195) + '' + Chr(188) + 'cher''');
  CheckBytes('6162632d', CodecEncodeText('abc', 'punycode', 'strict'), 'enc punycode ''abc''');
  CheckBytes('', CodecEncodeText('', 'punycode', 'strict'), 'enc punycode ''''');
  CheckBytes('2d2d64716f33346b', CodecEncodeText('' + Chr(226) + '' + Chr(152) + '' + Chr(131) + '-' + Chr(226) + '' + Chr(140) + '' + Chr(152) + '', 'punycode', 'strict'), 'enc punycode ''' + Chr(226) + '' + Chr(152) + '' + Chr(131) + '-' + Chr(226) + '' + Chr(140) + '' + Chr(152) + '''');
  CheckBytes('6878616a6268656732617a33616c', CodecEncodeText('' + Chr(207) + '' + Chr(128) + '' + Chr(206) + '' + Chr(177) + '' + Chr(207) + '' + Chr(129) + '' + Chr(206) + '' + Chr(172) + '' + Chr(206) + '' + Chr(180) + '' + Chr(206) + '' + Chr(181) + '' + Chr(206) + '' + Chr(185) + '' + Chr(206) + '' + Chr(179) + '' + Chr(206) + '' + Chr(188) + '' + Chr(206) + '' + Chr(177) + '', 'punycode', 'strict'), 'enc punycode ''' + Chr(207) + '' + Chr(128) + '' + Chr(206) + '' + Chr(177) + '' + Chr(207) + '' + Chr(129) + '' + Chr(206) + '' + Chr(172) + '' + Chr(206) + '' + Chr(180) + '' + Chr(206) + '' + Chr(181) + '' + Chr(206) + '' + Chr(185) + '' + Chr(206) + '' + Chr(179) + '' + Chr(206) + '' + Chr(188) + '' + Chr(206) + '' + Chr(177) + '''');
  CheckBytes('77677637316131313965', CodecEncodeText('' + Chr(230) + '' + Chr(151) + '' + Chr(165) + '' + Chr(230) + '' + Chr(156) + '' + Chr(172) + '' + Chr(232) + '' + Chr(170) + '' + Chr(158) + '', 'punycode', 'strict'), 'enc punycode ''' + Chr(230) + '' + Chr(151) + '' + Chr(165) + '' + Chr(230) + '' + Chr(156) + '' + Chr(172) + '' + Chr(232) + '' + Chr(170) + '' + Chr(158) + '''');
  CheckBytes('65323868', CodecEncodeText('' + Chr(240) + '' + Chr(159) + '' + Chr(152) + '' + Chr(128) + '', 'punycode', 'strict'), 'enc punycode ''' + Chr(240) + '' + Chr(159) + '' + Chr(152) + '' + Chr(128) + '''');
  CheckText('62c3bc63686572', CodecDecodeBytes(SB('bcher-kva'), 'punycode', 'strict'), 'dec punycode b''bcher-kva''');
  CheckText('616263', CodecDecodeBytes(SB('abc-'), 'punycode', 'strict'), 'dec punycode b''abc-''');
  CheckText('', CodecDecodeBytes(SB(''), 'punycode', 'strict'), 'dec punycode b''''');
  CheckText('e29883', CodecDecodeBytes(SB('n3h'), 'punycode', 'strict'), 'dec punycode b''n3h''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(255) + ''), 'punycode', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''ascii'' codec can''t decode byte 0xff in position 0: ordinal not in range(128)', 'dec punycode b''' + Chr(92) + 'xff''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('ab!c'), 'punycode', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Invalid extended code point ''!''', 'dec punycode b''ab!c''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('zzzzzzzz'), 'punycode', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('incomplete punicode string', 'dec punycode b''zzzzzzzz''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('bcher-kva'), 'punycode', 'bogus');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Unsupported error handling bogus', 'dec punycode b''bcher-kva''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(255) + ''), 'punycode', 'replace');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''ascii'' codec can''t decode byte 0xff in position 0: ordinal not in range(128)', 'dec punycode b''' + Chr(92) + 'xff''');
  CheckBytes('786e2d2d62636865722d6b76612e6465', CodecEncodeText('b' + Chr(195) + '' + Chr(188) + 'cher.de', 'idna', 'strict'), 'enc idna ''b' + Chr(195) + '' + Chr(188) + 'cher.de''');
  CheckBytes('786e2d2d62636865722d6b76612e4445', CodecEncodeText('B' + Chr(195) + '' + Chr(156) + 'CHER.DE', 'idna', 'strict'), 'enc idna ''B' + Chr(195) + '' + Chr(156) + 'CHER.DE''');
  CheckBytes('786e2d2d6d6e6368656e2d3379612e64652e', CodecEncodeText('m' + Chr(195) + '' + Chr(188) + 'nchen.de.', 'idna', 'strict'), 'enc idna ''m' + Chr(195) + '' + Chr(188) + 'nchen.de.''');
  CheckBytes('666173732e6465', CodecEncodeText('fa' + Chr(195) + '' + Chr(159) + '.de', 'idna', 'strict'), 'enc idna ''fa' + Chr(195) + '' + Chr(159) + '.de''');
  CheckBytes('786e2d2d3478612e6465', CodecEncodeText('' + Chr(207) + '' + Chr(130) + '.de', 'idna', 'strict'), 'enc idna ''' + Chr(207) + '' + Chr(130) + '.de''');
  CheckBytes('66662e6465', CodecEncodeText('' + Chr(239) + '' + Chr(172) + '' + Chr(128) + '.de', 'idna', 'strict'), 'enc idna ''' + Chr(239) + '' + Chr(172) + '' + Chr(128) + '.de''');
  CheckBytes('312e6465', CodecEncodeText('' + Chr(226) + '' + Chr(145) + '' + Chr(160) + '.de', 'idna', 'strict'), 'enc idna ''' + Chr(226) + '' + Chr(145) + '' + Chr(160) + '.de''');
  CheckBytes('786e2d2d626a30626a3036652e6465', CodecEncodeText('' + Chr(237) + '' + Chr(149) + '' + Chr(156) + '' + Chr(234) + '' + Chr(184) + '' + Chr(128) + '.de', 'idna', 'strict'), 'enc idna ''' + Chr(237) + '' + Chr(149) + '' + Chr(156) + '' + Chr(234) + '' + Chr(184) + '' + Chr(128) + '.de''');
  CheckBytes('78322e6465', CodecEncodeText('x' + Chr(194) + '' + Chr(178) + '.de', 'idna', 'strict'), 'enc idna ''x' + Chr(194) + '' + Chr(178) + '.de''');
  CheckBytes('786e2d2d3963612e6465', CodecEncodeText('e' + Chr(204) + '' + Chr(129) + '.de', 'idna', 'strict'), 'enc idna ''e' + Chr(204) + '' + Chr(129) + '.de''');
  CheckBytes('786e2d2d62636865722d6b76612e6465', CodecEncodeText('' + Chr(239) + '' + Chr(189) + '' + Chr(130) + '' + Chr(195) + '' + Chr(188) + 'cher.de', 'idna', 'strict'), 'enc idna ''' + Chr(239) + '' + Chr(189) + '' + Chr(130) + '' + Chr(195) + '' + Chr(188) + 'cher.de''');
  ResetCatch;
  try
    CodecEncodeText('xn--' + Chr(195) + '' + Chr(188) + '.de', 'idna', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Label starts with ACE prefix', 'enc idna ''xn--' + Chr(195) + '' + Chr(188) + '.de''');
  ResetCatch;
  try
    CodecEncodeText('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa', 'idna', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('label too long', 'enc idna ''aaaaaaaaaaaaaaaaaaaaaaa');
  ResetCatch;
  try
    CodecEncodeText('.de', 'idna', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('label empty or too long', 'enc idna ''.de''');
  CheckBytes('64652e', CodecEncodeText('de.', 'idna', 'strict'), 'enc idna ''de.''');
  CheckBytes('', CodecEncodeText('', 'idna', 'strict'), 'enc idna ''''');
  ResetCatch;
  try
    CodecEncodeText('b' + Chr(195) + '' + Chr(188) + 'cher.de', 'idna', 'replace');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('unsupported error handling replace', 'enc idna ''b' + Chr(195) + '' + Chr(188) + 'cher.de''');
  CheckText('62c3bc636865722e6465', CodecDecodeBytes(SB('xn--bcher-kva.de'), 'idna', 'strict'), 'dec idna b''xn--bcher-kva.de''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('xn--FA-HIA.de'), 'idna', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('(''IDNA does not round-trip'', b''xn--FA-HIA'', b''fass'')', 'dec idna b''xn--FA-HIA.de''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('xn--.com'), 'idna', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('label empty or too long', 'dec idna b''xn--.com''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('xn--a.com'), 'idna', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Invalid character ''' + Chr(92) + 'x80''', 'dec idna b''xn--a.com''');
  CheckText('e298832e6e6574', CodecDecodeBytes(SB('xn--n3h.net'), 'idna', 'strict'), 'dec idna b''xn--n3h.net''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(195) + '' + Chr(188) + '.de'), 'idna', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''ascii'' codec can''t decode byte 0xc3 in position 0: ordinal not in range(128)', 'dec idna b''' + Chr(92) + 'xc3' + Chr(92) + 'xbc.de''');
  CheckText('68656c6c6f2e6465', CodecDecodeBytes(SB('hello.de'), 'idna', 'strict'), 'dec idna b''hello.de''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('xn--bcher-kva.de'), 'idna', 'ignore');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Unsupported error handling ignore', 'dec idna b''xn--bcher-kva.de''');

  CheckBytes('82a0', CodecEncodeText('' + Chr(227) + '' + Chr(129) + '' + Chr(130) + '', 'shift_jis', 'strict'), 'cjk enc');
  CheckBytes('a4a2', CodecEncodeText('' + Chr(227) + '' + Chr(129) + '' + Chr(130) + '', 'euc_jp', 'strict'), 'cjk enc');
  CheckBytes('1b244224221b2842', CodecEncodeText('' + Chr(227) + '' + Chr(129) + '' + Chr(130) + '', 'iso2022_jp', 'strict'), 'cjk enc');
  CheckBytes('d6d0', CodecEncodeText('' + Chr(228) + '' + Chr(184) + '' + Chr(173) + '', 'gb2312', 'strict'), 'cjk enc');
  CheckBytes('a4a4', CodecEncodeText('' + Chr(228) + '' + Chr(184) + '' + Chr(173) + '', 'big5', 'strict'), 'cjk enc');
  CheckBytes('7e7b56507e7d', CodecEncodeText('' + Chr(228) + '' + Chr(184) + '' + Chr(173) + '', 'hz', 'strict'), 'cjk enc');
  CheckBytes('d6d0', CodecEncodeText('' + Chr(228) + '' + Chr(184) + '' + Chr(173) + '', 'gbk', 'strict'), 'cjk enc');
  CheckBytes('c7d1', CodecEncodeText('' + Chr(237) + '' + Chr(149) + '' + Chr(156) + '', 'euc_kr', 'strict'), 'cjk enc');
  CheckBytes('d065', CodecEncodeText('' + Chr(237) + '' + Chr(149) + '' + Chr(156) + '', 'johab', 'strict'), 'cjk enc');
  CheckBytes('1b284a5c1b2842', CodecEncodeText('' + Chr(194) + '' + Chr(165) + '', 'iso2022_jp', 'strict'), 'cjk enc');
  CheckBytes('8eb6', CodecEncodeText('' + Chr(239) + '' + Chr(189) + '' + Chr(182) + '', 'euc_jp', 'strict'), 'cjk enc');
  CheckText('e38182', CodecDecodeBytes(SB('' + Chr(130) + '' + Chr(160) + ''), 'shift_jis', 'strict'), 'cjk dec');
  CheckText('e38182', CodecDecodeBytes(SB('' + Chr(164) + '' + Chr(162) + ''), 'euc_jp', 'strict'), 'cjk dec');
  CheckText('efbdb6', CodecDecodeBytes(SB('' + Chr(142) + '' + Chr(182) + ''), 'euc_jp', 'strict'), 'cjk dec');
  CheckText('7e', CodecDecodeBytes(SB('' + Chr(143) + '' + Chr(162) + '' + Chr(183) + ''), 'euc_jp', 'strict'), 'cjk dec');
  CheckText('e38182', CodecDecodeBytes(SB('' + Chr(27) + '$B$"' + Chr(27) + '(B'), 'iso2022_jp', 'strict'), 'cjk dec');
  CheckText('ed959c', CodecDecodeBytes(SB('' + Chr(199) + '' + Chr(209) + ''), 'euc_kr', 'strict'), 'cjk dec');
  CheckText('e5958a', CodecDecodeBytes(SB('' + Chr(176) + '' + Chr(161) + ''), 'gb2312', 'strict'), 'cjk dec');
  CheckText('e4b882', CodecDecodeBytes(SB('' + Chr(129) + '@'), 'gbk', 'strict'), 'cjk dec');
  CheckText('e4b880', CodecDecodeBytes(SB('' + Chr(164) + '@'), 'big5', 'strict'), 'cjk dec');
  CheckText('e88eab', CodecDecodeBytes(SB('~{D*~}'), 'hz', 'strict'), 'cjk dec');
  CheckText('e38080', CodecDecodeBytes(SB('' + Chr(132) + 'A'), 'johab', 'strict'), 'cjk dec');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(255) + ''), 'shift_jis', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''shift_jis'' codec can''t decode byte 0xff in position 0: illegal multibyte sequence', 'cjk dec err');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(130) + ''), 'shift_jis', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''shift_jis'' codec can''t decode byte 0x82 in position 0: incomplete multibyte sequence', 'cjk dec err');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(235) + ''), 'shift_jis', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''shift_jis'' codec can''t decode byte 0xeb in position 0: illegal multibyte sequence', 'cjk dec err');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(128) + ''), 'euc_kr', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''euc_kr'' codec can''t decode byte 0x80 in position 0: incomplete multibyte sequence', 'cjk dec err');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(128) + ''), 'gb2312', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''gb2312'' codec can''t decode byte 0x80 in position 0: incomplete multibyte sequence', 'cjk dec err');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(128) + ''), 'euc_jp', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''euc_jp'' codec can''t decode byte 0x80 in position 0: incomplete multibyte sequence', 'cjk dec err');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(27) + '(I6'), 'iso2022_jp', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''iso2022_jp'' codec can''t decode bytes in position 0-2: illegal multibyte sequence', 'cjk dec err');
  ResetCatch;
  try
    CodecDecodeBytes(SB('~x'), 'hz', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''hz'' codec can''t decode byte 0x7e in position 0: illegal multibyte sequence', 'cjk dec err');
  ResetCatch;
  try
    CodecEncodeText('' + Chr(240) + '' + Chr(159) + '' + Chr(152) + '' + Chr(128) + '', 'euc_jp', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''euc_jp'' codec can''t encode character ''' + Chr(92) + 'U0001f600'' in position 0: illegal multibyte sequence', 'cjk enc err');
  CheckBytes('82a0', CodecEncodeText('' + Chr(227) + '' + Chr(129) + '' + Chr(130) + '', 'cp932', 'strict'), 'cp932 enc');
  ResetCatch;
  try
    CodecEncodeText('' + Chr(194) + '' + Chr(165) + '', 'cp932', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''cp932'' codec can''t encode character ''\xa5'' in position 0: illegal multibyte sequence', 'cp932 enc err');
  CheckBytes('8160', CodecEncodeText('' + Chr(239) + '' + Chr(189) + '' + Chr(158) + '', 'cp932', 'strict'), 'cp932 enc');
  CheckBytes('b1', CodecEncodeText('' + Chr(239) + '' + Chr(189) + '' + Chr(177) + '', 'cp932', 'strict'), 'cp932 enc');
  CheckText('c280', CodecDecodeBytes(SB('' + Chr(128) + ''), 'cp932', 'strict'), 'cp932 dec');
  CheckText('efa3b0', CodecDecodeBytes(SB('' + Chr(160) + ''), 'cp932', 'strict'), 'cp932 dec');
  CheckText('e285b0', CodecDecodeBytes(SB('' + Chr(250) + '@'), 'cp932', 'strict'), 'cp932 dec');
  CheckText('e38182', CodecDecodeBytes(SB('' + Chr(130) + '' + Chr(160) + ''), 'cp932', 'strict'), 'cp932 dec');
  CheckStr('cp932', LookupCodec('ms932').Name, 'alias ms932');
  CheckStr('cp932', LookupCodec('932').Name, 'alias 932');
  TestGoldens;
  TestCjkEncode;
  { characters that are written, but read back as others }
  CheckBytes('5c7e', Codecs.CodecEncodeText(#$C2#$A5#$E2#$80#$BE, 'euc_jp',
    'strict'), 'euc_jp one way');
  CheckBytes('5c7e', Codecs.CodecEncodeText(#$C2#$A5#$E2#$80#$BE,
    'shift_jis', 'strict'), 'shift_jis one way');
  CheckBytes('8191819281ca8161817c8160', Codecs.CodecEncodeText(
    #$C2#$A2#$C2#$A3#$C2#$AC#$E2#$80#$96#$E2#$88#$92#$E3#$80#$9C, 'cp932',
    'strict'), 'cp932 one way');
  CheckBytes('a4d4', Codecs.CodecEncodeText(#$E3#$85#$A4, 'euc_kr',
    'strict'), 'euc_kr one way');
  { the second place of those that stand twice in the table }
  CheckBytes('a451a4caa241a242', Codecs.CodecEncodeText(
    #$E5#$8D#$81#$E5#$8D#$85#$EF#$BC#$8F#$EF#$BC#$BC, 'big5', 'strict'),
    'big5 second places');
  { the half wide katakana end at U+FF9F }
  CheckBytes('8eb13f', Codecs.CodecEncodeText(#$EF#$BD#$B1#$EF#$BE#$A0,
    'euc_jp', 'replace'), 'euc_jp half wide');
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.

