program test_Base64X;

{ Console test runner for the Base64X unit.
  Goldens come from a real CPython 3.12 base64 run on 2026-12-10
  (/opt/local/bin/python3.12; RFC 4648 test vectors where they exist;
  see NOTICE.md). Randomized differential testing (4,456 decode cases +
  1,010 encode cases across b64/b32/b32hex/b16, lenient/strict,
  casefold, altchars, map01) was run separately against CPython 3.12.
  Build: fpc Base64X.pas, then test.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyErrors, Codecs, Json, Tempfile, Base64X;

{$I base64_main_goldens.inc}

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

procedure CheckStr(const Expected, Actual, What: string);
begin
  if Expected = Actual then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
    WriteLn('  expected: ', Expected);
    WriteLn('  actual:   ', Actual);
  end;
end;

procedure CheckBytes(const Expected: array of Byte;
  const Actual: TByteArray; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Actual) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if Actual[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What);
end;

function BytesOf(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(Ord(S[I]));
end;

function BytesOf(const B: array of Byte): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(B));
  for I := 0 to High(B) do
    Result[I] := B[I];
end;

function StrOf(const A: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(A));
  for I := 0 to Length(A) - 1 do
    Result[I + 1] := Chr(A[I]);
end;

function HexOf(const A: TByteArray): string;
var
  I: Integer;
  Hex: string;
begin
  Hex := '0123456789ABCDEF';
  Result := '';
  for I := 0 to Length(A) - 1 do
  begin
    Result := Result + Hex[(A[I] shr 4) + 1];
    Result := Result + Hex[(A[I] and 15) + 1];
  end;
end;

function RangeBytes(N: Integer): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
    Result[I] := Byte(I);
end;

{ encodebytes, decodebytes, encode and decode; results of CPython 3.12.13 }
procedure TestLegacy;
const
  EncodedLines =
    'ByZFZIOiweD/Hj1ce5q52PcWNVRzkrHQ7w4tTGuKqcjnBiVEY4KhwN/+HTxb' +
    'epm41/YVNFNykbDP'#10'7g0sS2qJqMfmBSRDYoGgv979HDtaeZi31vUUM1Jx' +
    'kK/O7QwrSmmIp8blBCNCYYCfvt38GzpZeJe2'#10 +
    '1fQTMlFwj67N7AsqSWiHpg=='#10;

  { The output of decode() and, after a bar, its error }
  function Decoded(const S: string): string;
  var
    Input, Output: TStringStream;
  begin
    Input := TStringStream.Create(S);
    Output := TStringStream.Create('');
    try
      try
        Base64X.DecodeStream(Input, Output);
        Result := Output.DataString;
      except
        on E: EBase64Error do
          Result := Output.DataString + '|' + E.Message;
      end;
    finally
      Input.Free;
      Output.Free;
    end;
  end;

  function Encoded(const Data: TByteArray): string;
  var
    Input: TBytesStream;
    Output: TStringStream;
  begin
    Input := TBytesStream.Create(TBytes(Data));
    Output := TStringStream.Create('');
    try
      Base64X.EncodeStream(Input, Output);
      Result := Output.DataString;
    finally
      Input.Free;
      Output.Free;
    end;
  end;

var
  Data, Big: TByteArray;
  I: Integer;
begin
  Data := nil;
  SetLength(Data, 130);
  for I := 0 to High(Data) do
    Data[I] := (I * 31 + 7) and $FF;
  CheckStr(EncodedLines, Base64X.EncodeBytes(Data), 'encodebytes');
  CheckStr('', Base64X.EncodeBytes(nil), 'encodebytes of nothing');
  CheckStr(EncodedLines, Encoded(Data), 'encode');
  CheckStr('', Encoded(nil), 'encode of nothing');
  Check(Length(Encoded(Copy(Data, 0, 57))) = 77, 'encode of one full line');
  Check(Length(Encoded(Copy(Data, 0, 114))) = 154, 'encode of two full lines');
  CheckStr(StrOf(Data), StrOf(Base64X.DecodeBytes(EncodedLines)),
    'decodebytes');
  CheckStr(StrOf(Data), Decoded(EncodedLines), 'decode');
  CheckStr('hello', Decoded('aGVs'#10'bG8='#10), 'decode two lines');
  CheckStr('hihi', Decoded('aGk='#10'aGk='), 'each line has its padding');
  CheckStr('hi', StrOf(Base64X.DecodeBytes('aGk='#10'aGk=')),
    'decodebytes ends at the padding');
  CheckStr('hel|Incorrect padding', Decoded('aGVs'#10'bG8'#10),
    'the lines before an error are written');
  CheckStr('', Decoded(#10#10), 'decode of empty lines');
  { More than one buffer }
  Big := nil;
  SetLength(Big, 20000);
  for I := 0 to High(Big) do
    Big[I] := (I * 7) and $FF;
  Check(Decoded(Encoded(Big)) = StrOf(Big), 'a large round trip');
end;

var
  E: TByteArray;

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
      Code := Base64X.Base64Output(Args, Input, Output, ErrorText);
    except
      on E: EBase64Error do
      begin
        Code := 1;
        ErrorText := 'binascii.Error: ' + E.Message + #10;
      end;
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
  { ---- base64 encode: RFC 4648 vectors + binary + altchars ---- }
  CheckStr('', B64Encode(BytesOf('')), 'b64encode empty');
  CheckStr('Zg==', B64Encode(BytesOf('f')), 'b64encode f');
  CheckStr('Zm8=', B64Encode(BytesOf('fo')), 'b64encode fo');
  CheckStr('Zm9v', B64Encode(BytesOf('foo')), 'b64encode foo');
  CheckStr('Zm9vYg==', B64Encode(BytesOf('foob')), 'b64encode foob');
  CheckStr('Zm9vYmE=', B64Encode(BytesOf('fooba')), 'b64encode fooba');
  CheckStr('Zm9vYmFy', B64Encode(BytesOf('foobar')), 'b64encode foobar');
  CheckStr('AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8gISIjJCUmJygp' +
    'KissLS4vMDEyMzQ1Njc4OTo7PD0+P0BBQkNERUZHSElKS0xNTk9QUVJTVFVWV1hZ' +
    'WltcXV5fYGFiY2RlZmdoaWprbG1ub3BxcnN0dXZ3eHl6e3x9fn+AgYKDhIWGh4iJ' +
    'iouMjY6PkJGSk5SVlpeYmZqbnJ2en6ChoqOkpaanqKmqq6ytrq+wsbKztLW2t7i5' +
    'uru8vb6/wMHCw8TFxsfIycrLzM3Oz9DR0tPU1dbX2Nna29zd3t/g4eLj5OXm5+jp' +
    '6uvs7e7v8PHy8/T19vf4+fr7/P3+/w==',
    B64Encode(RangeBytes(256)), 'b64encode 0..255');
  CheckStr('+/++7w==', B64Encode(BytesOf([$FB, $FF, $BE, $EF])),
    'b64encode alt-sensitive bytes standard');
  CheckStr('+/++7w==', StandardB64Encode(BytesOf([$FB, $FF, $BE, $EF])),
    'standard_b64encode');
  CheckStr('-_--7w==', B64EncodeAlt(BytesOf([$FB, $FF, $BE, $EF]), '-_'),
    'b64encode altchars -_');
  CheckStr('-_--7w==', UrlsafeB64Encode(BytesOf([$FB, $FF, $BE, $EF])),
    'urlsafe_b64encode');

  { ---- base64 decode lenient ---- }
  Check(Length(B64Decode('')) = 0, 'b64decode empty');
  CheckStr('f', StrOf(B64Decode('Zg==')), 'b64decode f');
  CheckStr('fo', StrOf(B64Decode('Zm8=')), 'b64decode fo');
  CheckStr('foo', StrOf(B64Decode('Zm9v')), 'b64decode foo');
  CheckStr('foob', StrOf(B64Decode('Zm9vYg==')), 'b64decode foob');
  CheckStr('fooba', StrOf(B64Decode('Zm9vYmE=')), 'b64decode fooba');
  CheckStr('foobar', StrOf(B64Decode('Zm9vYmFy')), 'b64decode foobar');
  CheckStr('foob', StrOf(B64Decode('Zm 9v'#9#13#10'Yg=='#10)),
    'b64decode discards non-alphabet');
  CheckStr('foob', StrOf(B64Decode('Z!m9v!Yg==')),
    'b64decode skips invalid chars');
  CheckStr('a', StrOf(B64Decode('YQ==')), 'b64decode padded');

  { 'YQ' (missing padding) must raise }
  try
    E := B64Decode('YQ');
    Inc(FailCount);
    WriteLn('FAIL: b64decode incorrect padding (YQ) did not raise');
  except
    on Ex: EBase64Error do
    begin
      CheckStr('Incorrect padding', Ex.Message,
        'b64decode incorrect padding message');
    end;
  end;

  CheckStr('a', StrOf(B64Decode('YQ====')), 'b64decode extended padding');
  CheckStr('a', StrOf(B64Decode('YQ==YQ==')), 'b64decode stops at padding');
  CheckStr('a', StrOf(B64Decode('YQ==!!!!')), 'b64decode ignores trailing');
  Check(Length(B64Decode('=')) = 0, 'b64decode lone pad');
  Check(Length(B64Decode('====')) = 0, 'b64decode only pads');

  try
    E := B64Decode('A');
    Inc(FailCount);
    WriteLn('FAIL: b64decode invalid length did not raise');
  except
    on Ex: EBase64Error do
      CheckStr('Invalid base64-encoded string: number of data ' +
        'characters (1) cannot be 1 more than a multiple of 4',
        Ex.Message, 'b64decode invalid length message');
  end;

  try
    E := B64Decode('AA=A');
    Inc(FailCount);
    WriteLn('FAIL: b64decode discontinuous padding did not raise');
  except
    on Ex: EBase64Error do
      CheckStr('Incorrect padding', Ex.Message,
        'b64decode discontinuous lenient error');
  end;

  { altchars }
  CheckBytes([$FB, $FF, $BE, $EF],
    B64DecodeAlt('-_--7w==', '-_'), 'b64decode altchars -_');
  CheckBytes([$FB, $FF, $BE, $EF],
    UrlsafeB64Decode('-_--7w=='), 'urlsafe_b64decode');
  CheckBytes([$FB, $FF, $BE, $EF],
    B64Decode('+/++7w=='), 'b64decode standard');
  CheckBytes([$FB, $FF, $BE, $EF],
    StandardB64Decode('+/++7w=='), 'standard_b64decode');

  { ---- base64 decode strict (validate=True) ---- }
  CheckStr('foobar', StrOf(B64DecodeStrict('Zm9vYmFy')),
    'b64decode strict good');
  CheckStr('a', StrOf(B64DecodeStrict('YQ==')), 'strict padded');
  Check(Length(B64DecodeStrict('')) = 0, 'strict empty');

  { '====' strict: leading padding }
  try
    E := B64DecodeStrict('====');
    Inc(FailCount);
    WriteLn('FAIL: strict leading padding did not raise');
  except
    on Ex: EBase64Error do
      CheckStr('Leading padding not allowed', Ex.Message,
        'strict leading padding message');
  end;

  { 'YQ==YQ==' strict: excess data after padding }
  try
    E := B64DecodeStrict('YQ==YQ==');
    Inc(FailCount);
    WriteLn('FAIL: strict excess data did not raise');
  except
    on Ex: EBase64Error do
      CheckStr('Excess data after padding', Ex.Message,
        'strict excess data message');
  end;

  { 'YQ====' strict: excess data after padding }
  try
    E := B64DecodeStrict('YQ====');
    Inc(FailCount);
    WriteLn('FAIL: strict excess data after padding did not raise');
  except
    on Ex: EBase64Error do
      CheckStr('Excess data after padding', Ex.Message,
        'strict excess data after padding message');
  end;

  { 'XYZW=' strict: excess padding not allowed }
  try
    E := B64DecodeStrict('XYZW=');
    Inc(FailCount);
    WriteLn('FAIL: strict excess padding did not raise');
  except
    on Ex: EBase64Error do
      CheckStr('Excess padding not allowed', Ex.Message,
        'strict excess padding message');
  end;

  { 'AA=A' strict: discontinuous padding }
  try
    E := B64DecodeStrict('AA=A');
    Inc(FailCount);
    WriteLn('FAIL: strict discontinuous padding did not raise');
  except
    on Ex: EBase64Error do
      CheckStr('Discontinuous padding not allowed', Ex.Message,
        'strict discontinuous padding message');
  end;

  { 'Zm 9v' strict: invalid byte }
  try
    E := B64DecodeStrict('Zm 9v');
    Inc(FailCount);
    WriteLn('FAIL: strict invalid byte did not raise');
  except
    on Ex: EBase64Error do
      CheckStr('Only base64 data is allowed', Ex.Message,
        'strict invalid byte message');
  end;

  { strict altchars }
  CheckBytes([$FB, $FF, $BE, $EF],
    B64DecodeAltStrict('-_--7w==', '-_'), 'strict altchars -_');

  { ---- base32 ---- }
  CheckStr('', B32Encode(BytesOf('')), 'b32encode empty');
  CheckStr('MY======', B32Encode(BytesOf('f')), 'b32encode f');
  CheckStr('MZXQ====', B32Encode(BytesOf('fo')), 'b32encode fo');
  CheckStr('MZXW6===', B32Encode(BytesOf('foo')), 'b32encode foo');
  CheckStr('MZXW6YQ=', B32Encode(BytesOf('foob')), 'b32encode foob');
  CheckStr('MZXW6YTB', B32Encode(BytesOf('fooba')), 'b32encode fooba');
  CheckStr('MZXW6YTBOI======', B32Encode(BytesOf('foobar')),
    'b32encode foobar');
  CheckStr('AAAQEAYEAUDAOCAJBIFQYDIOB4IBCEQTCQKRMFYYDENBWHA5DYPQ====',
    B32Encode(RangeBytes(32)), 'b32encode 0..31');

  Check(Length(B32DecodeNoMap('', False)) = 0, 'b32decode empty');
  CheckStr('f', StrOf(B32DecodeNoMap('MY======', False)), 'b32decode f');
  CheckStr('fo', StrOf(B32DecodeNoMap('MZXQ====', False)), 'b32decode fo');
  CheckStr('foo', StrOf(B32DecodeNoMap('MZXW6===', False)), 'b32decode foo');
  CheckStr('foob', StrOf(B32DecodeNoMap('MZXW6YQ=', False)),
    'b32decode foob');
  CheckStr('fooba', StrOf(B32DecodeNoMap('MZXW6YTB', False)),
    'b32decode fooba');
  CheckStr('foobar', StrOf(B32DecodeNoMap('MZXW6YTBOI======', False)),
    'b32decode foobar');
  CheckStr('foobar', StrOf(B32DecodeNoMap('mzxw6ytboi======', True)),
    'b32decode casefold');
  try
    E := B32DecodeNoMap('mzxw6ytboi======', False);
    Inc(FailCount);
    WriteLn('FAIL: b32decode lowercase without casefold did not raise');
  except
    on Ex: EBase64Error do Inc(PassCount);
  end;
  CheckStr('Y', StrOf(B32DecodeNoMap('LE======', False)), 'b32decode L');
  CheckStr('Y', StrOf(B32Decode('1E======', False, 'L')),
    'b32decode map01=L digit 1');
  CheckStr('Y', StrOf(B32Decode('LE======', False, 'L')),
    'b32decode map01=L letter');
  CheckStr('p', StrOf(B32Decode('0A======', False, 'L')),
    'b32decode map01 digit 0 -> O');
  CheckStr('p', StrOf(B32Decode('OA======', False, '')), 'b32decode O');
  CheckStr('p', StrOf(B32DecodeNoMap('OA======', False)),
    'b32decodeNoMap O');

  { map01 length check test }
  try
    E := B32Decode('LE======', False, 'NO');
    Inc(FailCount);
    WriteLn('FAIL: b32decode map01 length did not raise');
  except
    on Ex: EBase64Error do
      CheckStr('map01 must be a string of length 1', Ex.Message,
        'b32decode map01 length message');
  end;

  { incorrect padding / non-digit }
  try
    E := B32DecodeNoMap('MY', False);
    Inc(FailCount);
    WriteLn('FAIL: b32decode incorrect padding did not raise');
  except
    on Ex: EBase64Error do
      CheckStr('Incorrect padding', Ex.Message, 'b32 incorrect padding');
  end;
  try
    E := B32DecodeNoMap('M1======', False);
    Inc(FailCount);
    WriteLn('FAIL: b32decode non-base32 digit did not raise');
  except
    on Ex: EBase64Error do
      CheckStr('Non-base32 digit found', Ex.Message, 'b32 non-digit');
  end;

  { base32hex }
  CheckStr('', B32HexEncode(BytesOf('')), 'b32hexencode empty');
  CheckStr('CO======', B32HexEncode(BytesOf('f')), 'b32hexencode f');
  CheckStr('CPNG====', B32HexEncode(BytesOf('fo')), 'b32hexencode fo');
  CheckStr('CPNMU===', B32HexEncode(BytesOf('foo')), 'b32hexencode foo');
  CheckStr('CPNMUOG=', B32HexEncode(BytesOf('foob')), 'b32hexencode foob');
  CheckStr('CPNMUOJ1', B32HexEncode(BytesOf('fooba')),
    'b32hexencode fooba');
  CheckStr('CPNMUOJ1E8======', B32HexEncode(BytesOf('foobar')),
    'b32hexencode foobar');
  CheckStr('000G40O40K30E209185GO38E1S8124GJ2GAHC5OO34D1M70T3OFG====',
    B32HexEncode(RangeBytes(32)), 'b32hexencode 0..31');
  CheckStr('foobar', StrOf(B32HexDecode('CPNMUOJ1E8======', False)),
    'b32hexdecode foobar');
  CheckStr('foobar', StrOf(B32HexDecode('cpnmuoj1e8======', True)),
    'b32hexdecode casefold');

  { ---- base16 ---- }
  CheckStr('', B16Encode(BytesOf('')), 'b16encode empty');
  CheckStr('66', B16Encode(BytesOf('f')), 'b16encode f');
  CheckStr('666F', B16Encode(BytesOf('fo')), 'b16encode fo');
  CheckStr('666F6F', B16Encode(BytesOf('foo')), 'b16encode foo');
  CheckStr('666F6F62', B16Encode(BytesOf('foob')), 'b16encode foob');
  CheckStr('666F6F6261', B16Encode(BytesOf('fooba')), 'b16encode fooba');
  CheckStr('666F6F626172', B16Encode(BytesOf('foobar')),
    'b16encode foobar');
  CheckStr('000102030405060708090A0B0C0D0E0F101112131415161718191A1B1C' +
    '1D1E1F202122232425262728292A2B2C2D2E2F303132333435363738393A3B3C' +
    '3D3E3F404142434445464748494A4B4C4D4E4F505152535455565758595A5B5C' +
    '5D5E5F606162636465666768696A6B6C6D6E6F707172737475767778797A7B7C' +
    '7D7E7F808182838485868788898A8B8C8D8E8F909192939495969798999A9B9C' +
    '9D9E9FA0A1A2A3A4A5A6A7A8A9AAABACADAEAFB0B1B2B3B4B5B6B7B8B9BABBBC' +
    'BDBEBFC0C1C2C3C4C5C6C7C8C9CACBCCCDCECFD0D1D2D3D4D5D6D7D8D9DADBDC' +
    'DDDEDFE0E1E2E3E4E5E6E7E8E9EAEBECEDEEEFF0F1F2F3F4F5F6F7F8F9FAFBFC' +
    'FDFEFF', B16Encode(RangeBytes(256)), 'b16encode 0..255');

  Check(Length(B16Decode('', False)) = 0, 'b16decode empty');
  CheckStr('f', StrOf(B16Decode('66', False)), 'b16decode f');
  CheckStr('fo', StrOf(B16Decode('666F', False)), 'b16decode fo');
  CheckStr('foo', StrOf(B16Decode('666F6F', False)), 'b16decode foo');
  CheckStr('foobar', StrOf(B16Decode('666F6F626172', False)),
    'b16decode foobar');
  CheckStr('foobar', StrOf(B16Decode('666f6f626172', True)),
    'b16decode casefold');
  try
    E := B16Decode('666f', False);
    Inc(FailCount);
    WriteLn('FAIL: b16decode lowercase without casefold did not raise');
  except
    on Ex: EBase64Error do Inc(PassCount);
  end;
  try
    E := B16Decode('666', False);
    Inc(FailCount);
    WriteLn('FAIL: b16decode odd length did not raise');
  except
    on Ex: EBase64Error do
      CheckStr('Odd-length string', Ex.Message, 'b16 odd-length message');
  end;
  try
    E := B16Decode('666G', False);
    Inc(FailCount);
    WriteLn('FAIL: b16decode non-base16 digit did not raise');
  except
    on Ex: EBase64Error do
      CheckStr('Non-base16 digit found', Ex.Message, 'b16 non-digit');
  end;

  { ---- round trips incl. empty + one element + boundaries ---- }
  Check(StrOf(B64Decode(B64Encode(BytesOf('')))) = '', 'b64 rt empty');
  Check(StrOf(B64Decode(B64Encode(BytesOf('x')))) = 'x', 'b64 rt one');
  Check(StrOf(B64Decode(B64Encode(RangeBytes(256)))) =
    StrOf(RangeBytes(256)), 'b64 rt 256 binary');
  Check(StrOf(B32DecodeNoMap(B32Encode(RangeBytes(255)), False)) =
    StrOf(RangeBytes(255)), 'b32 rt 255 binary');
  Check(StrOf(B32HexDecode(B32HexEncode(RangeBytes(32)), False)) =
    StrOf(RangeBytes(32)), 'b32hex rt binary');
  Check(StrOf(B16Decode(B16Encode(RangeBytes(256)), False)) =
    StrOf(RangeBytes(256)), 'b16 rt 256 binary');
  Check(StrOf(UrlsafeB64Decode(UrlsafeB64Encode(RangeBytes(3)))) =
    StrOf(RangeBytes(3)), 'urlsafe rt');
  Check(HexOf(B64Decode('YQ==')) = '61', 'b64 hex check');

  { ---- a85/b85 goldens (CPython 3.12, 2026-12-10) ---- }
  CheckStr('', A85Encode(BytesOf(''), False, 0, False, False), 'a85 empty');
  CheckStr('@/', A85Encode(BytesOf('a'), False, 0, False, False), 'a85 a');
  CheckStr('@:E_W', A85Encode(BytesOf('abcd'), False, 0, False, False), 'a85 abcd');
  CheckStr('BOu!rD]j7BEbo7', A85Encode(BytesOf('hello world'), False, 0, False, False),
    'a85 hello world');
  CheckStr('z', A85Encode(BytesOf([0, 0, 0, 0]), False, 0, False, False), 'a85 foldnuls z');
  CheckStr('yy', A85Encode(BytesOf('        '), True, 0, False, False), 'a85 foldspaces y');
  CheckStr('<~@:E_W~>', A85Encode(BytesOf('abcd'), False, 0, False, True), 'a85 adobe');
  CheckStr('@/p9-', A85Encode(BytesOf('a'), False, 0, True, False), 'a85 pad');
  CheckStr('VE', B85Encode(BytesOf('a'), False), 'b85 a');
  CheckStr('VPa!s', B85Encode(BytesOf('abcd'), False), 'b85 abcd');
  CheckStr('Xk~0{Zy<MXa%^M', B85Encode(BytesOf('hello world'), False), 'b85 hello world');
  CheckStr('00000', B85Encode(BytesOf([0, 0, 0, 0]), False), 'b85 zeros');
  CheckStr('VE_OC', B85Encode(BytesOf('a'), True), 'b85 pad');
  CheckStr('abcd', StrOf(A85Decode('@:E_W', False, False)), 'a85 decode abcd');
  CheckStr('abcd', StrOf(A85Decode('<~@:E_W~>', False, True)), 'a85 decode adobe');
  Check(HexOf(A85Decode('z', False, False)) = '00000000', 'a85 decode z');
  Check(HexOf(A85Decode('y', True, False)) = '20202020', 'a85 decode foldspaces y');
  CheckStr('hello world', StrOf(B85Decode('Xk~0{Zy<MXa%^M')), 'b85 decode hello');
  Check(HexOf(B85Decode('VE_OC')) = '61000000', 'b85 decode padded keeps NULs');
  Check(StrOf(A85Decode(A85Encode(RangeBytes(255), True, 80, False, True), True, True)) =
    StrOf(RangeBytes(255)), 'a85 rt adobe wrap foldspaces');
  Check(StrOf(B85Decode(B85Encode(RangeBytes(255), False))) =
    StrOf(RangeBytes(255)), 'b85 rt binary');
  try
    A85Decode('uuuuu', False, False);
    Check(False, 'a85 overflow raises (no exception)');
  except
    on Ex: EBase64Error do
      CheckStr('Ascii85 overflow', Ex.Message, 'a85 overflow raises');
  end;
  try
    A85Decode('az!', False, False);
    Check(False, 'a85 z raises (no exception)');
  except
    on Ex: EBase64Error do
      CheckStr('z inside Ascii85 5-tuple', Ex.Message, 'a85 z raises');
  end;
  try
    B85Decode('~~~~~');
    Check(False, 'b85 overflow raises (no exception)');
  except
    on Ex: EBase64Error do
      CheckStr('base85 overflow in hunk starting at byte 0', Ex.Message,
        'b85 overflow raises');
  end;
  { probed 2026-12-12: wrapcol+pad+adobe combined, max-valid
    a85 group, adobe missing terminator }
  CheckStr('<~BOu!rD]j' + #10 + '7BEbo8/BOu' + #10 +
    '!rD]j7BEbo' + #10 + '80~>',
    A85Encode(BytesOf('hello world hello world!'),
      False, 10, True, True), 'a85 wrap+pad+adobe (probed)');
  Check(HexOf(A85Decode('s8W-!', False, False)) = 'FFFFFFFF',
    'a85 max-valid group (probed)');
  try
    A85Decode('hello', False, True);
    Check(False, 'a85 adobe missing raises (no exception)');
  except
    on Ex: EBase64Error do
      CheckStr('Ascii85 encoded byte sequences must end with ' +
        'b''~>''', Ex.Message, 'a85 adobe missing raises (probed)');
  end;

  TestLegacy;

  TestMain;

  { ---- summary ---- }
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1)
  else
    Halt(0);
end.
