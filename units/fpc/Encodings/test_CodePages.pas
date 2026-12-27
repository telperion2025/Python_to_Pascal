program test_CodePages;

{$mode objfpc}{$H+}

{ The code pages of Windows: the cases of class CodePageTest in CPython
  3.12.13 Lib/test/test_codecs.py (PSF), and the codecs mbcs and oem. On other
  systems it only checks that they are refused. }

uses
  {$IFDEF WINDOWS} Windows, {$ENDIF}
  SysUtils, PyTypes, Codecs, Encodings, CodePages;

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

function BytesOf(const S: RawByteString): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

{ bytes and text for messages }
function Shown(const S: RawByteString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if S[I] in [' '..'~'] then
      Result := Result + S[I]
    else
      Result := Result + '\x' + LowerCase(IntToHex(Ord(S[I]), 2));
end;

function ErrorText(E: Exception): string;
begin
  Result := E.ClassName + ': ' + E.Message;
end;

function Encoded(CodePage: LongInt; const S, Errors: string): RawByteString;
var
  B: TByteArray;
begin
  Result := '';
  try
    B := CodePages.CodePageEncode(CodePage, S, Errors);
    SetLength(Result, Length(B));
    if Length(B) > 0 then
      Move(B[0], Result[1], Length(B));
  except
    on E: ECodecsError do
      Result := ErrorText(E);
  end;
end;

function Decoded(CodePage: LongInt; const S: RawByteString;
  const Errors: string): RawByteString;
begin
  Result := '';
  try
    Result := CodePages.CodePageDecode(CodePage, BytesOf(S), Errors);
  except
    on E: ECodecsError do
      Result := ErrorText(E);
  end;
end;

procedure Same(const Expected, Got: RawByteString; const What: string);
begin
  Check(Expected = Got, What + ': expected [' + Shown(Expected) +
    '], got [' + Shown(Got) + ']');
end;

{$IFDEF WINDOWS}
{ Expected 'E' is a UnicodeEncodeError }
procedure Enc(CodePage: LongInt; const S, Errors: string;
  const Expected: RawByteString);
var
  Got: RawByteString;
begin
  Got := Encoded(CodePage, S, Errors);
  if (Expected = 'E') and (Pos('ECodecsUnicodeEncodeError: ', Got) = 1) then
    Got := 'E';
  Same(Expected, Got, 'encode ' + IntToStr(CodePage) + ' ' + Shown(S) + ' ' +
    Errors);
end;

{ Expected 'E' is a UnicodeDecodeError }
procedure Dec(CodePage: LongInt; const S: RawByteString; const Errors: string;
  const Expected: string);
var
  Got: RawByteString;
begin
  Got := Decoded(CodePage, S, Errors);
  if (Expected = 'E') and (Pos('ECodecsUnicodeDecodeError: ', Got) = 1) then
    Got := 'E';
  Same(Expected, Got, 'decode ' + IntToStr(CodePage) + ' ' + Shown(S) + ' ' +
    Errors);
end;

procedure TestErrors;
begin
  Same('ECodecsValueError: invalid code page number',
    Encoded(-1, 'a', 'strict'), 'page -1');
  Same('ECodecsValueError: invalid code page number',
    Decoded(-1, 'a', 'strict'), 'page -1');
  Check(Pos('ECodecsOSError: [WinError 87] ', Encoded(123, 'a', 'strict')) = 1,
    'page 123: ' + Encoded(123, 'a', 'strict'));
  Check(Pos('ECodecsOSError: [WinError 87] ', Decoded(123, 'a', 'strict')) = 1,
    'page 123: ' + Decoded(123, 'a', 'strict'));
  Same('ECodecsUnicodeEncodeError: ''cp932'' codec can''t encode ' +
    'characters in position 0--1: invalid character',
    Encoded(932, #$C3#$BF, 'strict'), 'name');
  Same('ECodecsUnicodeDecodeError: ''cp932'' codec can''t decode bytes in ' +
    'position 0--1: No mapping for the Unicode character exists in the ' +
    'target code page.', Decoded(932, #$81#0, 'strict'), 'name');
  Same('ECodecsUnicodeDecodeError: ''CP_UTF8'' codec can''t decode bytes ' +
    'in position 0--1: No mapping for the Unicode character exists in the ' +
    'target code page.', Decoded(65001, #$FF, 'strict'), 'name');
end;

procedure TestCp932;
const
  YUml = #$C3#$BF;
begin
  Enc(932, 'abc', 'strict', 'abc');
  Enc(932, #$EF#$BD#$84#$E9#$A8#$BE, 'strict', #$82#$84#$E9#$80);
  Enc(932, YUml, 'strict', 'E');
  Enc(932, '[' + YUml + ']', 'ignore', '[]');
  Enc(932, '[' + YUml + ']', 'replace', '[y]');
  Enc(932, '['#$E2#$82#$AC']', 'replace', '[?]');
  Enc(932, '[' + YUml + ']', 'backslashreplace', '[\xff]');
  Enc(932, '[' + YUml + ']', 'xmlcharrefreplace', '[&#255;]');
  Enc(932, #$ED#$B3#$BF, 'strict', 'E');
  Enc(932, '['#$ED#$B3#$BF']', 'surrogateescape', '['#$FF']');
  Enc(932, '['#$ED#$B3#$BF']', 'surrogatepass', 'E');
  Dec(932, 'abc', 'strict', 'abc');
  Dec(932, #$82#$84#$E9#$80, 'strict', #$EF#$BD#$84#$E9#$A8#$BE);
  Dec(932, '['#$FF']', 'strict', 'E');
  Dec(932, '['#$FF']', 'ignore', '[]');
  Dec(932, '['#$FF']', 'replace', '['#$EF#$BF#$BD']');
  Dec(932, '['#$FF']', 'backslashreplace', '[\xff]');
  Dec(932, '['#$FF']', 'surrogateescape', '['#$ED#$B3#$BF']');
  Dec(932, '['#$FF']', 'surrogatepass', 'E');
  Dec(932, #$81#0'abc', 'strict', 'E');
  Dec(932, #$81#0'abc', 'ignore', #0'abc');
  Dec(932, #$81#0'abc', 'replace', #$EF#$BF#$BD#0'abc');
  Dec(932, #$81#0'abc', 'backslashreplace', '\x81'#0'abc');
  Dec(932, #$84#$E9#$80, 'ignore', #$E9#$A8#$BE);
  Dec(932, #$84#$E9#$80, 'replace', #$EF#$BF#$BD#$E9#$A8#$BE);
end;

procedure TestCp1252;
begin
  Enc(1252, 'abc', 'strict', 'abc');
  Enc(1252, #$C3#$A9#$E2#$82#$AC, 'strict', #$E9#$80);
  Enc(1252, #$C3#$BF, 'strict', #$FF);
  Enc(1252, #$C5#$81, 'strict', 'E');
  Enc(1252, #$C5#$81, 'ignore', '');
  Enc(1252, #$C5#$81, 'replace', 'L');
  Enc(1252, #$ED#$B2#$98, 'surrogateescape', #$98);
  Enc(1252, #$ED#$B2#$98, 'surrogatepass', 'E');
  Dec(1252, 'abc', 'strict', 'abc');
  Dec(1252, #$E9#$80, 'strict', #$C3#$A9#$E2#$82#$AC);
  Dec(1252, #$FF, 'strict', #$C3#$BF);
end;

procedure TestUtf;
begin
  Enc(65000, 'abc', 'strict', 'abc');
  Enc(65000, #$C3#$A9#$E2#$82#$AC, 'strict', '+AOkgrA-');
  Enc(65000, #$F4#$8F#$BF#$BF, 'strict', '+2//f/w-');
  Enc(65000, #$ED#$B2#$80, 'strict', '+3IA-');
  Enc(65000, #$EF#$BF#$BD, 'strict', '+//0-');
  Dec(65000, 'abc', 'strict', 'abc');
  Dec(65000, '+AOkgrA-', 'strict', #$C3#$A9#$E2#$82#$AC);
  Dec(65000, '+2//f/w-', 'strict', #$F4#$8F#$BF#$BF);
  Dec(65000, '+3IA-', 'strict', #$ED#$B2#$80);
  Dec(65000, '+//0-', 'strict', #$EF#$BF#$BD);
  Dec(65000, '[+/]', 'strict', '[]');
  Dec(65000, '['#$FF']', 'strict', '['#$C3#$BF']');
  Dec(65001, #$FF#$F4#$8F#$BF#$BF, 'ignore', #$F4#$8F#$BF#$BF);
  Dec(65001, #$FF#$F4#$8F#$BF#$BF, 'replace',
    #$EF#$BF#$BD#$F4#$8F#$BF#$BF);
  Enc(65001, '['#$F4#$8F#$BF#$BF#$ED#$B2#$80']', 'ignore',
    '['#$F4#$8F#$BF#$BF']');
  Enc(65001, '['#$F4#$8F#$BF#$BF#$ED#$B2#$80']', 'replace',
    '['#$F4#$8F#$BF#$BF'?]');
  Enc(65001, '['#$ED#$B2#$80']', 'surrogatepass', '['#$ED#$B2#$80']');
end;

{ code pages that take no flags }
procedure TestFlags;
const
  Pages: array[0..16] of LongInt = (50220, 50221, 50222, 50225, 50227, 50229,
    57002, 57003, 57004, 57005, 57006, 57007, 57008, 57009, 57010, 57011,
    65000);
var
  I: Integer;
begin
  for I := 0 to High(Pages) do
    if Windows.IsValidCodePage(Pages[I]) then
      Dec(Pages[I], 'abc', 'strict', 'abc');
  Dec(42, 'abc', 'strict', #$EF#$81#$A1#$EF#$81#$A2#$EF#$81#$A3);
end;

procedure TestIncremental;

  procedure Part(const S, Expected: RawByteString; Count: Integer);
  var
    Got: string;
    Consumed: Integer;
  begin
    Got := CodePages.CodePageDecode(932, BytesOf(S), 'strict', False,
      Consumed);
    Same(Expected, Got, 'part ' + Shown(S));
    Check(Count = Consumed, 'used of ' + Shown(S) + ': ' +
      IntToStr(Consumed));
  end;

begin
  Part(#$82, '', 0);
  Part(#$E9#$80#$E9, #$E9#$A8#$BE, 2);
  Part(#$E9#$80#$E9#$80, #$E9#$A8#$BE#$E9#$A8#$BE, 4);
  Part('abc', 'abc', 3);
end;

procedure TestCodecs;
var
  D: TIncrementalDecoder;
  C: TCodec;
  Name: string;
begin
  Same('mbcs', Codecs.LookupCodec('mbcs').Name, 'mbcs');
  Same('mbcs', Codecs.LookupCodec('ANSI').Name, 'ansi');
  Same('mbcs', Codecs.LookupCodec('dbcs').Name, 'dbcs');
  Same('oem', Codecs.LookupCodec('oem').Name, 'oem');
  { the code page of the system is always known }
  Name := 'cp' + IntToStr(Windows.GetACP);
  C := Codecs.LookupCodec(Name);
  Check(C is TTextCodec, 'codec for ' + Name);
  Same('abc', Codecs.CodecDecodeBytes(BytesOf('abc'), 'mbcs'), 'mbcs');
  Same('abc', Codecs.CodecDecodeBytes(BytesOf('abc'), 'oem'), 'oem');
  Check(Length(Codecs.CodecEncodeText('abc', 'mbcs')) = 3, 'encode mbcs');
  Check(Length(Codecs.CodecEncodeText('abc', 'oem')) = 3, 'encode oem');
  if Windows.GetACP = 1252 then
  begin
    Same(#$C3#$A9#$E2#$82#$AC,
      Codecs.CodecDecodeBytes(BytesOf(#$E9#$80), 'mbcs'), 'mbcs is 1252');
    Check(Codecs.CodecEncodeText(#$C5#$81, 'mbcs', 'replace')[0] = Ord('L'),
      'mbcs replace');
  end;
  D := Codecs.GetIncrementalDecoder('mbcs');
  try
    Same('ab', D.Decode(BytesOf('ab')), 'incremental');
    Check(Length(D.GetState) = 0, 'nothing is waiting');
    D.Reset;
    Same('', D.Decode(nil, True), 'the end');
  finally
    D.Free;
  end;
end;

{ every character of the basic plane, all bytes: what goes in comes out }
procedure TestRound(CodePage: LongInt);
var
  Text: string;
  I: Integer;
  S: RawByteString;
begin
  Text := '';
  for I := 0 to 127 do
    Text := Text + Chr(I);
  for I := $80 to $7FF do
    Text := Text + Chr($C0 or (I shr 6)) + Chr($80 or (I and 63));
  for I := $800 to $FFFF do
    Text := Text + Chr($E0 or (I shr 12)) + Chr($80 or ((I shr 6) and 63)) +
      Chr($80 or (I and 63));
  S := Encoded(CodePage, Text, 'surrogatepass');
  if CodePage = 65001 then
    Same(Text, S, 'all characters')
  else
  begin
    S := Encoded(CodePage, Text, 'ignore');
    Check(Encoded(CodePage, Decoded(CodePage, S, 'strict'), 'strict') = S,
      'all characters of ' + IntToStr(CodePage));
  end;
end;

procedure RunAll;
begin
  TestErrors;
  TestCp932;
  TestCp1252;
  TestUtf;
  TestFlags;
  TestIncremental;
  TestCodecs;
  TestRound(65001);
  TestRound(1252);
  TestRound(437);
end;
{$ELSE}
procedure RunAll;
var
  Got: string;
begin
  Check(not CodePages.CodePagesAvailable, 'only on Windows');
  Same('ECodecsLookupError: code pages exist only on Windows',
    Encoded(1252, 'a', 'strict'), 'encode');
  Same('ECodecsLookupError: code pages exist only on Windows',
    Decoded(1252, 'a', 'strict'), 'decode');
  Got := '';
  try
    Got := Codecs.LookupCodec('mbcs').Name;
  except
    on E: ECodecsLookupError do
      Got := E.Message;
  end;
  Same('unknown encoding: mbcs', Got, 'no codec');
end;
{$ENDIF}

begin
  RunAll;
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
