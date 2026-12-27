program test_Codecs;

{ Console test runner for Codecs. Expected values from
  real CPython 3.12 probed 2026-12-13 (codecs module).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Codecs;

{$I codecs_goldens.inc}

type
  TTestErrorHandler = class
    function Handle(const Info: TUnicodeErrorInfo):
      TErrorHandlerResult;
  end;

  TTestSearch = class
    function Find(const Name: string;
      out Codec: TCodec): Boolean;
  end;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  IncDec: TIncrementalDecoder;
  IncEnc: TIncrementalEncoder;
  TestHandler: TTestErrorHandler;
  TestSearch: TTestSearch;
  IncAcc: string;
  IncData, IncChunk, IncBytes: TByteArray;
  IncI: Integer;

function TTestErrorHandler.Handle(
  const Info: TUnicodeErrorInfo): TErrorHandlerResult;
begin
  Result.ReplacementText := '<X>';
  Result.ReplacementBytes := nil;
  Result.NewPosition := Info.EndPos;
end;

{ Search function: maps normalized 'x_test' to a UTF-8
  codec instance (returned instances are intentionally
  leaked in this test - LookupCodec does not cache them). }
function TTestSearch.Find(const Name: string;
  out Codec: TCodec): Boolean;
begin
  Result := False;
  Codec := nil;
  if Name = 'x_test' then
  begin
    Codec := TUtf8Codec.Create;
    Result := True;
  end;
end;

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

function CatBytes(const A, B: TByteArray): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A) + Length(B));
  for I := 0 to High(A) do
    Result[I] := A[I];
  for I := 0 to High(B) do
    Result[Length(A) + I] := B[I];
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

{ ---- CPython goldens (src/codecs_goldens.py) ---- }

function CdField(const S: string; Index: Integer; Sep: Char): string;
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

function CdUnhex(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(S, 2 * I + 1, 2));
end;

function CdUnhexText(const S: string): string;
var
  B: TByteArray;
begin
  B := CdUnhex(S);
  Result := '';
  SetLength(Result, Length(B));
  if Length(B) > 0 then
    Move(B[0], Result[1], Length(B));
end;

function CdPartCount(const S: string): Integer;
var
  I: Integer;
begin
  Result := 1;
  for I := 1 to Length(S) do
    if S[I] = ',' then
      Inc(Result);
end;

function CdRun(const Op: string): string;
var
  Name, Codec, Errors, Data: string;
  Dec: TIncrementalDecoder;
  Enc: TIncrementalEncoder;
  Acc: string;
  AccB: TByteArray;
  I: Integer;
begin
  Name := CdField(Op, 0, #1);
  Codec := CdField(Op, 1, #1);
  if (Name = 'benc') or (Name = 'bdec') then
  begin
    Data := CdField(Op, 2, #1);
    if Name = 'benc' then
      Result := Hx(CodecEncodeBytes(CdUnhex(Data), Codec))
    else
      Result := Hx(CodecDecodeToBytes(CdUnhex(Data), Codec));
    Exit;
  end;
  Errors := CdField(Op, 2, #1);
  Data := CdField(Op, 3, #1);
  if Name = 'dec' then
    Result := Hx(SB(CodecDecodeBytes(CdUnhex(Data), Codec, Errors)))
  else if Name = 'enc' then
    Result := Hx(CodecEncodeText(CdUnhexText(Data), Codec, Errors))
  else if Name = 'idec' then
  begin
    Dec := GetIncrementalDecoder(Codec, Errors);
    try
      Acc := '';
      if Data <> '' then
        for I := 0 to CdPartCount(Data) - 1 do
          Acc := Acc + Dec.Decode(CdUnhex(CdField(Data, I, ',')), False);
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
        for I := 0 to CdPartCount(Data) - 1 do
          AccB := CatBytes(AccB,
            Enc.Encode(CdUnhexText(CdField(Data, I, ',')), False));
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
  for N := 0 to CdGoldenCount - 1 do
  begin
    try
      Got := CdRun(CdGoldenOps[N]);
    except
      on E: Exception do
        Got := 'ERR ' + E.Message;
    end;
    if Got <> CdGoldenExpected[N] then
      Check(False, Format('golden %d %s (expected [%s], got [%s])',
        [N, StringReplace(CdGoldenOps[N], #1, ' ', [rfReplaceAll]),
         CdGoldenExpected[N], Got]))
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

procedure CheckErrClass(const ExpClass, What: string);
begin
  Check(Caught and (EClass = ExpClass),
    What + Format(' (expected class [%s], got [%s])',
      [ExpClass, EClass]));
end;

{ More compressed bytes than the 16,384 of one library call. }
procedure TestBz2Large;
var
  Data, Back: TByteArray;
  Seed: UInt32;
  I: Integer;
begin
  Data := nil;
  SetLength(Data, 100000);
  Seed := 12345;
  for I := 0 to High(Data) do
  begin
    Seed := UInt32((UInt64(Seed) * 1103515245 + 12345) and $FFFFFFFF);
    Data[I] := Byte(Seed shr 16);
  end;
  Back := Codecs.CodecDecodeToBytes(
    Codecs.CodecEncodeBytes(Data, 'bz2'), 'bz2');
  Check((Length(Back) = Length(Data)) and
    (CompareByte(Back[0], Data[0], Length(Data)) = 0), 'bz2 large round trip');
end;

begin
  PassCount := 0;
  FailCount := 0;

  CheckStr('utf_8', NormalizeEncodingName('UTF-8'), 'normalize UTF-8');
  CheckStr('utf_8', NormalizeEncodingName('utf--8'), 'normalize utf--8');
  CheckStr('utf_8', NormalizeEncodingName('utf 8'), 'normalize utf 8');
  CheckStr('utf', NormalizeEncodingName('-utf-'), 'normalize -utf-');
  CheckStr('', NormalizeEncodingName(''), 'normalize ');
  ResetCatch;
  try
    LookupCodec('bogus-enc');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('unknown encoding: bogus-enc', 'unknown encoding');
  CheckErrClass('ECodecsLookupError', 'unknown encoding class');
  CheckStr('latin-1', LookupCodec('iso-8859-1').Name,
    'alias iso-8859-1 separators');
  CheckStr('latin-1', LookupCodec('ISO 8859 1').Name,
    'alias ISO 8859 1 separators');
  CheckStr('utf-8', LookupCodec('cp65001').Name, 'alias cp65001');
  CheckStr('utf-8', LookupCodec('U8').Name, 'alias U8');
  CheckStr('utf-8', LookupCodec('UTF_8').Name, 'alias UTF_8');
  CheckStr('latin-1', LookupCodec('LATIN1').Name, 'alias LATIN1');
  CheckStr('cp1252', LookupCodec('windows-1252').Name,
    'alias windows-1252');
  CheckStr('utf-16-le', LookupCodec('U16LE').Name, 'alias U16LE');

  CheckBytes('636166c3a9', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '', 'utf-8', 'strict'), 'enc utf-8 strict ''caf' + Chr(195) + '' + Chr(169) + '''');
  CheckBytes('630061006600e900', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '', 'utf-16-le', 'strict'), 'enc utf-16-le strict ''caf' + Chr(195) + '' + Chr(169) + '''');
  CheckBytes('00630061006600e9', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '', 'utf-16-be', 'strict'), 'enc utf-16-be strict ''caf' + Chr(195) + '' + Chr(169) + '''');
  CheckBytes('fffe630061006600e900', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '', 'utf-16', 'strict'), 'enc utf-16 strict ''caf' + Chr(195) + '' + Chr(169) + '''');
  CheckBytes('630000006100000066000000e9000000', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '', 'utf-32-le', 'strict'), 'enc utf-32-le strict ''caf' + Chr(195) + '' + Chr(169) + '''');
  CheckBytes('fffe0000630000006100000066000000e9000000', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '', 'utf-32', 'strict'), 'enc utf-32 strict ''caf' + Chr(195) + '' + Chr(169) + '''');
  CheckBytes('efbbbf', CodecEncodeText('', 'utf-8-sig', 'strict'), 'enc utf-8-sig strict ''''');
  CheckBytes('efbbbf636166c3a9', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '', 'utf-8-sig', 'strict'), 'enc utf-8-sig strict ''caf' + Chr(195) + '' + Chr(169) + '''');
  ResetCatch;
  try
    CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '', 'ascii', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''ascii'' codec can''t encode character ''' + Chr(92) + 'xe9'' in position 3: ordinal not in range(128)', 'enc ascii strict ''caf' + Chr(195) + '' + Chr(169) + '''');
  ResetCatch;
  try
    CodecEncodeText('' + Chr(206) + '' + Chr(169) + '' + Chr(206) + '' + Chr(188) + '' + Chr(206) + '' + Chr(173) + '' + Chr(206) + '' + Chr(179) + '' + Chr(206) + '' + Chr(177) + '', 'ascii', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''ascii'' codec can''t encode characters in position 0-4: ordinal not in range(128)', 'enc ascii strict ''' + Chr(206) + '' + Chr(169) + '' + Chr(206) + '' + Chr(188) + '' + Chr(206) + '' + Chr(173) + '' + Chr(206) + '' + Chr(179) + '' + Chr(206) + '' + Chr(177) + '''');
  CheckBytes('3f3f3f3f3f', CodecEncodeText('' + Chr(206) + '' + Chr(169) + '' + Chr(206) + '' + Chr(188) + '' + Chr(206) + '' + Chr(173) + '' + Chr(206) + '' + Chr(179) + '' + Chr(206) + '' + Chr(177) + '', 'latin-1', 'replace'), 'enc latin-1 replace ''' + Chr(206) + '' + Chr(169) + '' + Chr(206) + '' + Chr(188) + '' + Chr(206) + '' + Chr(173) + '' + Chr(206) + '' + Chr(179) + '' + Chr(206) + '' + Chr(177) + '''');
  CheckBytes('636166e9', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '', 'latin-1', 'backslashreplace'), 'enc latin-1 backslashreplace ''caf' + Chr(195) + '' + Chr(169) + '''');
  CheckBytes('26233233333b', CodecEncodeText('' + Chr(195) + '' + Chr(169) + '', 'ascii', 'xmlcharrefreplace'), 'enc ascii xmlcharrefreplace ''' + Chr(195) + '' + Chr(169) + '''');
  ResetCatch;
  try
    CodecEncodeText('' + Chr(237) + '' + Chr(160) + '' + Chr(128) + 'x', 'utf-8', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-8'' codec can''t encode character ''' + Chr(92) + 'ud800'' in position 0: surrogates not allowed', 'enc utf-8 strict ''' + Chr(92) + 'ud800x''');
  ResetCatch;
  try
    CodecEncodeText('' + Chr(237) + '' + Chr(160) + '' + Chr(128) + '' + Chr(237) + '' + Chr(160) + '' + Chr(129) + '', 'utf-8', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-8'' codec can''t encode characters in position 0-1: surrogates not allowed', 'enc utf-8 strict ''' + Chr(92) + 'ud800' + Chr(92) + 'ud801''');
  CheckBytes('5c756438303078', CodecEncodeText('' + Chr(237) + '' + Chr(160) + '' + Chr(128) + 'x', 'utf-8', 'backslashreplace'), 'enc utf-8 backslashreplace ''' + Chr(92) + 'ud800x''');
  CheckBytes('262335353239363b78', CodecEncodeText('' + Chr(237) + '' + Chr(160) + '' + Chr(128) + 'x', 'utf-8', 'xmlcharrefreplace'), 'enc utf-8 xmlcharrefreplace ''' + Chr(92) + 'ud800x''');
  CheckBytes('3f007800', CodecEncodeText('' + Chr(237) + '' + Chr(160) + '' + Chr(128) + 'x', 'utf-16-le', 'replace'), 'enc utf-16-le replace ''' + Chr(92) + 'ud800x''');
  CheckBytes('00d87800', CodecEncodeText('' + Chr(237) + '' + Chr(160) + '' + Chr(128) + 'x', 'utf-16-le', 'surrogatepass'), 'enc utf-16-le surrogatepass ''' + Chr(92) + 'ud800x''');
  CheckBytes('7800', CodecEncodeText('' + Chr(237) + '' + Chr(160) + '' + Chr(128) + 'x', 'utf-16-le', 'ignore'), 'enc utf-16-le ignore ''' + Chr(92) + 'ud800x''');
  CheckBytes('0000003f00000078', CodecEncodeText('' + Chr(237) + '' + Chr(160) + '' + Chr(128) + 'x', 'utf-32-be', 'replace'), 'enc utf-32-be replace ''' + Chr(92) + 'ud800x''');
  CheckBytes('636166e9', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '', 'cp1252', 'strict'), 'enc cp1252 strict ''caf' + Chr(195) + '' + Chr(169) + '''');
  CheckBytes('80', CodecEncodeText('' + Chr(226) + '' + Chr(130) + '' + Chr(172) + '', 'cp1252', 'strict'), 'enc cp1252 strict ''' + Chr(226) + '' + Chr(130) + '' + Chr(172) + '''');
  ResetCatch;
  try
    CodecEncodeText('' + Chr(237) + '' + Chr(160) + '' + Chr(128) + '', 'cp1252', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''charmap'' codec can''t encode character ''' + Chr(92) + 'ud800'' in position 0: character maps to <undefined>', 'enc cp1252 strict ''' + Chr(92) + 'ud800''');
  CheckBytes('', CodecEncodeText('' + Chr(206) + '' + Chr(169) + '', 'cp1252', 'ignore'), 'enc cp1252 ignore ''' + Chr(206) + '' + Chr(169) + '''');
  CheckBytes('615c6e625c745c7861395c5c', CodecEncodeText('a' + Chr(10) + 'b' + Chr(9) + '' + Chr(194) + '' + Chr(169) + '' + Chr(92) + '', 'unicode_escape', 'strict'), 'enc unicode_escape strict ''a' + Chr(92) + 'nb' + Chr(92) + 't' + Chr(194) + '' + Chr(169) + '' + Chr(92) + '' + Chr(92) + '''');
  CheckBytes('6361665c786539', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '', 'unicode_escape', 'strict'), 'enc unicode_escape strict ''caf' + Chr(195) + '' + Chr(169) + '''');
  CheckBytes('610a6209a9', CodecEncodeText('a' + Chr(10) + 'b' + Chr(9) + '' + Chr(194) + '' + Chr(169) + '', 'raw-unicode-escape', 'strict'), 'enc raw-unicode-escape strict ''a' + Chr(92) + 'nb' + Chr(92) + 't' + Chr(194) + '' + Chr(169) + '''');
  CheckBytes('5c7530313030', CodecEncodeText('' + Chr(196) + '' + Chr(128) + '', 'raw-unicode-escape', 'strict'), 'enc raw-unicode-escape strict ''' + Chr(196) + '' + Chr(128) + '''');
  CheckBytes('6361662b414f6b2d', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '', 'utf-7', 'strict'), 'enc utf-7 strict ''caf' + Chr(195) + '' + Chr(169) + '''');
  CheckBytes('2b41366b4476414f7441374d4473512d', CodecEncodeText('' + Chr(206) + '' + Chr(169) + '' + Chr(206) + '' + Chr(188) + '' + Chr(206) + '' + Chr(173) + '' + Chr(206) + '' + Chr(179) + '' + Chr(206) + '' + Chr(177) + '', 'utf-7', 'strict'), 'enc utf-7 strict ''' + Chr(206) + '' + Chr(169) + '' + Chr(206) + '' + Chr(188) + '' + Chr(206) + '' + Chr(173) + '' + Chr(206) + '' + Chr(179) + '' + Chr(206) + '' + Chr(177) + '''');
  CheckBytes('6361662b414f6b414b772d', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '+', 'utf-7', 'strict'), 'enc utf-7 strict ''caf' + Chr(195) + '' + Chr(169) + '+''');
  CheckBytes('6361662b414f6b2d2d', CodecEncodeText('caf' + Chr(195) + '' + Chr(169) + '-', 'utf-7', 'strict'), 'enc utf-7 strict ''caf' + Chr(195) + '' + Chr(169) + '-''');
  CheckBytes('2b414e382d', CodecEncodeText('' + Chr(195) + '' + Chr(159) + '', 'utf-7', 'strict'), 'enc utf-7 strict ''' + Chr(195) + '' + Chr(159) + '''');
  CheckBytes('68656c6c2b4150592d', CodecEncodeText('hell' + Chr(195) + '' + Chr(182) + '', 'utf-7', 'strict'), 'enc utf-7 strict ''hell' + Chr(195) + '' + Chr(182) + '''');
  CheckBytes('5572797962', CodecEncodeText('Hello', 'rot13', 'strict'), 'enc rot13 strict ''Hello''');
  CheckBytes('f09f9880', CodecEncodeText('' + Chr(240) + '' + Chr(159) + '' + Chr(152) + '' + Chr(128) + '', 'utf-8', 'strict'), 'enc utf-8 strict ''' + Chr(240) + '' + Chr(159) + '' + Chr(152) + '' + Chr(128) + '''');
  CheckBytes('3dd800de', CodecEncodeText('' + Chr(240) + '' + Chr(159) + '' + Chr(152) + '' + Chr(128) + '', 'utf-16-le', 'strict'), 'enc utf-16-le strict ''' + Chr(240) + '' + Chr(159) + '' + Chr(152) + '' + Chr(128) + '''');
  CheckText('636166c3a9', CodecDecodeBytes(SB('caf' + Chr(195) + '' + Chr(169) + ''), 'utf-8', 'strict'), 'dec utf-8 strict b''caf' + Chr(92) + 'xc3' + Chr(92) + 'xa9''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(255) + ''), 'utf-8', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-8'' codec can''t decode byte 0xff in position 0: invalid start byte', 'dec utf-8 strict b''' + Chr(92) + 'xff''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(195) + ''), 'utf-8', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-8'' codec can''t decode byte 0xc3 in position 0: unexpected end of data', 'dec utf-8 strict b''' + Chr(92) + 'xc3''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(195) + '('), 'utf-8', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-8'' codec can''t decode byte 0xc3 in position 0: invalid continuation byte', 'dec utf-8 strict b''' + Chr(92) + 'xc3(''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(225) + '' + Chr(128) + 'b'), 'utf-8', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-8'' codec can''t decode bytes in position 0-1: invalid continuation byte', 'dec utf-8 strict b''' + Chr(92) + 'xe1' + Chr(92) + 'x80b''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(224) + '' + Chr(128) + '' + Chr(128) + ''), 'utf-8', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-8'' codec can''t decode byte 0xe0 in position 0: invalid continuation byte', 'dec utf-8 strict b''' + Chr(92) + 'xe0' + Chr(92) + 'x80' + Chr(92) + 'x80''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(244) + '' + Chr(144) + '' + Chr(128) + '' + Chr(128) + ''), 'utf-8', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-8'' codec can''t decode byte 0xf4 in position 0: invalid continuation byte', 'dec utf-8 strict b''' + Chr(92) + 'xf4' + Chr(92) + 'x90' + Chr(92) + 'x80' + Chr(92) + 'x80''');
  CheckText('61efbfbd62', CodecDecodeBytes(SB('a' + Chr(255) + 'b'), 'utf-8', 'replace'), 'dec utf-8 replace b''a' + Chr(92) + 'xffb''');
  CheckText('6162', CodecDecodeBytes(SB('a' + Chr(255) + 'b'), 'utf-8', 'ignore'), 'dec utf-8 ignore b''a' + Chr(92) + 'xffb''');
  CheckText('615c78666662', CodecDecodeBytes(SB('a' + Chr(255) + 'b'), 'utf-8', 'backslashreplace'), 'dec utf-8 backslashreplace b''a' + Chr(92) + 'xffb''');
  CheckText('636166c3a9', CodecDecodeBytes(SB('caf' + Chr(233) + ''), 'latin-1', 'strict'), 'dec latin-1 strict b''caf' + Chr(92) + 'xe9''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(129) + ''), 'cp1252', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''charmap'' codec can''t decode byte 0x81 in position 0: character maps to <undefined>', 'dec cp1252 strict b''' + Chr(92) + 'x81''');
  CheckText('efbfbd', CodecDecodeBytes(SB('' + Chr(129) + ''), 'cp1252', 'replace'), 'dec cp1252 replace b''' + Chr(92) + 'x81''');
  CheckText('e282ace2809ae280a6', CodecDecodeBytes(SB('' + Chr(128) + '' + Chr(130) + '' + Chr(133) + ''), 'cp1252', 'strict'), 'dec cp1252 strict b''' + Chr(92) + 'x80' + Chr(92) + 'x82' + Chr(92) + 'x85''');
  CheckText('636166c3a9', CodecDecodeBytes(SB('c' + Chr(0) + 'a' + Chr(0) + 'f' + Chr(0) + '' + Chr(233) + '' + Chr(0) + ''), 'utf-16-le', 'strict'), 'dec utf-16-le strict b''c' + Chr(92) + 'x00a' + Chr(92) + 'x00f' + Chr(92) + 'x00' + Chr(92) + 'xe');
  CheckText('6869', CodecDecodeBytes(SB('' + Chr(255) + '' + Chr(254) + 'h' + Chr(0) + 'i' + Chr(0) + ''), 'utf-16', 'strict'), 'dec utf-16 strict b''' + Chr(92) + 'xff' + Chr(92) + 'xfeh' + Chr(92) + 'x00i' + Chr(92) + 'x00');
  CheckText('6869', CodecDecodeBytes(SB('' + Chr(254) + '' + Chr(255) + '' + Chr(0) + 'h' + Chr(0) + 'i'), 'utf-16', 'strict'), 'dec utf-16 strict b''' + Chr(92) + 'xfe' + Chr(92) + 'xff' + Chr(92) + 'x00h' + Chr(92) + 'x00i');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(0) + '' + Chr(216) + ''), 'utf-16-le', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-16-le'' codec can''t decode bytes in position 0-1: unexpected end of data', 'dec utf-16-le strict b''' + Chr(92) + 'x00' + Chr(92) + 'xd8''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(0) + '' + Chr(220) + ''), 'utf-16-le', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-16-le'' codec can''t decode bytes in position 0-1: illegal encoding', 'dec utf-16-le strict b''' + Chr(92) + 'x00' + Chr(92) + 'xdc''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(0) + '' + Chr(216) + 'A' + Chr(0) + ''), 'utf-16-le', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-16-le'' codec can''t decode bytes in position 0-1: illegal UTF-16 surrogate', 'dec utf-16-le strict b''' + Chr(92) + 'x00' + Chr(92) + 'xd8A' + Chr(92) + 'x00''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(0) + '' + Chr(216) + 'A'), 'utf-16-le', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-16-le'' codec can''t decode bytes in position 0-2: unexpected end of data', 'dec utf-16-le strict b''' + Chr(92) + 'x00' + Chr(92) + 'xd8A''');
  CheckText('efbfbd', CodecDecodeBytes(SB('' + Chr(0) + '' + Chr(216) + ''), 'utf-16-le', 'replace'), 'dec utf-16-le replace b''' + Chr(92) + 'x00' + Chr(92) + 'xd8''');
  CheckText('5c7830305c786438', CodecDecodeBytes(SB('' + Chr(0) + '' + Chr(216) + ''), 'utf-16-le', 'backslashreplace'), 'dec utf-16-le backslashreplace b''' + Chr(92) + 'x00' + Chr(92) + 'xd8''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(0) + '' + Chr(0) + '' + Chr(216) + '' + Chr(0) + ''), 'utf-32-be', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-32-be'' codec can''t decode bytes in position 0-3: code point in surrogate code point range(0xd800, 0xe000)', 'dec utf-32-be strict b''' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'xd8' + Chr(92) + 'x00''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + ''), 'utf-32-le', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-32-le'' codec can''t decode bytes in position 0-3: code point not in range(0x110000)', 'dec utf-32-le strict b''' + Chr(92) + 'xff' + Chr(92) + 'xff' + Chr(92) + 'xff' + Chr(92) + 'xff''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(0) + '' + Chr(0) + ''), 'utf-32-le', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-32-le'' codec can''t decode bytes in position 0-1: truncated data', 'dec utf-32-le strict b''' + Chr(92) + 'x00' + Chr(92) + 'x00''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(0) + ''), 'utf-32-le', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-32-le'' codec can''t decode byte 0x00 in position 0: truncated data', 'dec utf-32-le strict b''' + Chr(92) + 'x00''');
  CheckText('68', CodecDecodeBytes(SB('' + Chr(255) + '' + Chr(254) + '' + Chr(0) + '' + Chr(0) + 'h' + Chr(0) + '' + Chr(0) + '' + Chr(0) + ''), 'utf-32', 'strict'), 'dec utf-32 strict b''' + Chr(92) + 'xff' + Chr(92) + 'xfe' + Chr(92) + 'x00' + Chr(92) + 'x00h' + Chr(92) + '');
  CheckText('6869', CodecDecodeBytes(SB('' + Chr(239) + '' + Chr(187) + '' + Chr(191) + 'hi'), 'utf-8-sig', 'strict'), 'dec utf-8-sig strict b''' + Chr(92) + 'xef' + Chr(92) + 'xbb' + Chr(92) + 'xbfhi''');
  CheckText('6869', CodecDecodeBytes(SB('hi'), 'utf-8-sig', 'strict'), 'dec utf-8-sig strict b''hi''');
  CheckText('636166c3a9', CodecDecodeBytes(SB('caf' + Chr(92) + 'xe9'), 'unicode_escape', 'strict'), 'dec unicode_escape strict b''caf' + Chr(92) + '' + Chr(92) + 'xe9''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('caf' + Chr(92) + 'x'), 'unicode_escape', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''unicodeescape'' codec can''t decode bytes in position 3-4: truncated ' + Chr(92) + 'xXX escape', 'dec unicode_escape strict b''caf' + Chr(92) + '' + Chr(92) + 'x''');
  CheckText('610a62', CodecDecodeBytes(SB('a' + Chr(92) + 'nb'), 'unicode_escape', 'strict'), 'dec unicode_escape strict b''a' + Chr(92) + '' + Chr(92) + 'nb''');
  CheckText('636166c3a9', CodecDecodeBytes(SB('caf' + Chr(92) + 'u00e9'), 'raw-unicode-escape', 'strict'), 'dec raw-unicode-escape strict b''caf' + Chr(92) + '' + Chr(92) + 'u00e9''');
  CheckText('636166c3a9', CodecDecodeBytes(SB('caf+AOk-'), 'utf-7', 'strict'), 'dec utf-7 strict b''caf+AOk-''');
  CheckText('68656c6c6f', CodecDecodeBytes(SB('hello'), 'utf-7', 'strict'), 'dec utf-7 strict b''hello''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(255) + ''), 'utf-7', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf7'' codec can''t decode byte 0xff in position 0: unexpected special character', 'dec utf-7 strict b''' + Chr(92) + 'xff''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('a+b'), 'utf-7', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf7'' codec can''t decode bytes in position 1-2: unterminated shift sequence', 'dec utf-7 strict b''a+b''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('+A.'), 'utf-7', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf7'' codec can''t decode bytes in position 0-2: partial character in shift sequence', 'dec utf-7 strict b''+A.''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('+AAB.'), 'utf-7', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf7'' codec can''t decode bytes in position 0-4: non-zero padding bits in shift sequence', 'dec utf-7 strict b''+AAB.''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('+' + Chr(255) + ''), 'utf-7', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf7'' codec can''t decode bytes in position 0-1: ill-formed sequence', 'dec utf-7 strict b''+' + Chr(92) + 'xff''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('+AAA' + Chr(255) + ''), 'utf-7', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf7'' codec can''t decode byte 0xff in position 4: unexpected special character', 'dec utf-7 strict b''+AAA' + Chr(92) + 'xff''');
  CheckText('61efbfbd', CodecDecodeBytes(SB('a+b'), 'utf-7', 'replace'), 'dec utf-7 replace b''a+b''');
  CheckText('61', CodecDecodeBytes(SB('a+b'), 'utf-7', 'ignore'), 'dec utf-7 ignore b''a+b''');
  CheckText('c3a9', CodecDecodeBytes(SB('' + Chr(92) + 'u00e9'), 'unicode_escape', 'strict'), 'dec unicode_escape strict b''' + Chr(92) + '' + Chr(92) + 'u00e9''');
  CheckText('c7bf', CodecDecodeBytes(SB('' + Chr(92) + '777'), 'unicode_escape', 'strict'), 'dec unicode_escape strict b''' + Chr(92) + '' + Chr(92) + '777''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(92) + ''), 'unicode_escape', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''unicodeescape'' codec can''t decode byte 0x5c in position 0: ' + Chr(92) + ' at end of string', 'dec unicode_escape strict b''' + Chr(92) + '' + Chr(92) + '''');
  CheckText('efbfbd', CodecDecodeBytes(SB('' + Chr(92) + 'x1'), 'unicode_escape', 'replace'), 'dec unicode_escape replace b''' + Chr(92) + '' + Chr(92) + 'x1''');
  CheckText('5c783431', CodecDecodeBytes(SB('' + Chr(92) + 'x41'), 'raw-unicode-escape', 'strict'), 'dec raw-unicode-escape strict b''' + Chr(92) + '' + Chr(92) + 'x41''');
  CheckText('5c6e', CodecDecodeBytes(SB('' + Chr(92) + 'n'), 'raw-unicode-escape', 'strict'), 'dec raw-unicode-escape strict b''' + Chr(92) + '' + Chr(92) + 'n''');
  CheckText('', CodecDecodeBytes(SB('' + Chr(92) + 'u12'), 'raw-unicode-escape', 'ignore'), 'dec raw-unicode-escape ignore b''' + Chr(92) + '' + Chr(92) + 'u12''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('' + Chr(92) + 'U00110000'), 'raw-unicode-escape', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''rawunicodeescape'' codec can''t decode bytes in position 0-9: ' + Chr(92) + 'Uxxxxxxxx out of range', 'dec raw-unicode-escape strict b''' + Chr(92) + '' + Chr(92) + 'U00110000''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('hi'), 'undefined', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('undefined encoding', 'dec undefined strict b''hi''');
  ResetCatch;
  try
    CodecDecodeBytes(SB('hi'), 'rot13', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('descriptor ''translate'' for ''str'' objects doesn''t apply to a ''bytes'' object', 'dec rot13 strict b''hi''');
  CheckText('eda080', CodecDecodeBytes(SB('' + Chr(0) + '' + Chr(216) + ''), 'utf-16-le', 'surrogatepass'), 'dec utf-16-le surrogatepass b''' + Chr(92) + 'x00' + Chr(92) + 'xd8''');
  ResetCatch;
  try
    CodecEncodeText('café', 'ascii', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErrClass('ECodecsUnicodeEncodeError', 'encode error class');
  ResetCatch;
  try
    CodecDecodeBytes(SB(Chr(255)), 'utf-8', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErrClass('ECodecsUnicodeDecodeError', 'decode error class');

  CheckBytes('614756736247383d0a', CodecEncodeBytes(SB('hello'), 'base64', 'strict'), 'encb base64 b''hello''');
  CheckBytes('654868346548683465486834654868346548683465486834654868346548683465486834654868346548683465486834654868346548683465486834654868346548683465486834654868340a654868346548683465486834654868346548683465486834654868346548683465486834654868346548683465486834654868346548683465413d3d0a', CodecEncodeBytes(SB('xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'), 'base64', 'strict'), 'encb base64 b''xxxxxxxxxxxxxxxxxx');
  CheckBytes('', CodecEncodeBytes(SB(''), 'base64', 'strict'), 'encb base64 b''''');
  CheckBytes('303066666665', CodecEncodeBytes(SB('' + Chr(0) + '' + Chr(255) + '' + Chr(254) + ''), 'hex', 'strict'), 'encb hex b''' + Chr(92) + 'x00' + Chr(92) + 'xff' + Chr(92) + 'xfe''');
  CheckBytes('789ccb48cdc9c957c84090003a2e067d', CodecEncodeBytes(SB('hello hello hello'), 'zlib', 'strict'), 'encb zlib b''hello hello hello''');
  CheckBytes('68656c6c6f', CodecDecodeToBytes(SB('aGVsbG8='), 'base64', 'strict'), 'decb base64 b''aGVsbG8=''');
  ResetCatch;
  try
    CodecDecodeToBytes(SB('YQ'), 'base64', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Incorrect padding', 'decb base64 b''YQ''');
  ResetCatch;
  try
    CodecDecodeToBytes(SB('A'), 'base64', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Invalid base64-encoded string: number of data characters (1) cannot be 1 more than a multiple of 4', 'decb base64 b''A''');
  ResetCatch;
  try
    CodecDecodeToBytes(SB('hello'), 'base64', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Invalid base64-encoded string: number of data characters (5) cannot be 1 more than a multiple of 4', 'decb base64 b''hello''');
  CheckBytes('', CodecDecodeToBytes(SB('===='), 'base64', 'strict'), 'decb base64 b''====''');
  ResetCatch;
  try
    CodecDecodeToBytes(SB('AA=A'), 'base64', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Incorrect padding', 'decb base64 b''AA=A''');
  CheckBytes('61', CodecDecodeToBytes(SB('YQ==YQ=='), 'base64', 'strict'), 'decb base64 b''YQ==YQ==''');
  CheckBytes('00ff', CodecDecodeToBytes(SB('00FF'), 'hex', 'strict'), 'decb hex b''00FF''');
  ResetCatch;
  try
    CodecDecodeToBytes(SB('0'), 'hex', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Odd-length string', 'decb hex b''0''');
  ResetCatch;
  try
    CodecDecodeToBytes(SB('0g0'), 'hex', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Odd-length string', 'decb hex b''0g0''');
  ResetCatch;
  try
    CodecDecodeToBytes(SB('zz'), 'hex', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Non-hexadecimal digit found', 'decb hex b''zz''');
  ResetCatch;
  try
    CodecDecodeToBytes(SB(''), 'zlib', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Error -5 while decompressing data: incomplete or truncated stream', 'decb zlib b''''');
  ResetCatch;
  try
    CodecDecodeToBytes(SB('not zlib data'), 'zlib', 'strict');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Error -3 while decompressing data: incorrect header check', 'decb zlib b''not zlib data''');
  CheckBytes('68656c6c6f2068656c6c6f2068656c6c6f',
    CodecDecodeToBytes(CodecEncodeBytes(
      SB('hello hello hello'), 'zlib'), 'zlib'),
    'zlib roundtrip');
  ResetCatch;
  try
    CodecDecodeToBytes(SB('aGVsbG8='), 'base64', 'replace');
  except
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg = '') and
    (EClass = 'ECodecsAssertionError'),
    'bytes codec non-strict AssertionError');

  CheckBytes('efbbbf', BomUtf8, 'BOM utf8');
  CheckBytes('fffe', BomUtf16Le, 'BOM utf16le');
  CheckBytes('feff', BomUtf16Be, 'BOM utf16be');
  CheckBytes('fffe0000', BomUtf32Le, 'BOM utf32le');
  CheckBytes('0000feff', BomUtf32Be, 'BOM utf32be');

  IncDec := GetIncrementalDecoder('utf-8', 'strict');
  IncAcc := '';
  IncData := SB('caf' + Chr(195) + '' + Chr(169) + ' ' + Chr(240) + '' + Chr(159) + '' + Chr(152) + '' + Chr(128) + ' ok');
  for IncI := 0 to High(IncData) do
  begin
    IncChunk := nil;
    SetLength(IncChunk, 1);
    IncChunk[0] := IncData[IncI];
    IncAcc := IncAcc + IncDec.Decode(IncChunk, False);
  end;
  IncAcc := IncAcc + IncDec.Decode(nil, True);
  CheckText('636166c3a920f09f9880206f6b', IncAcc, 'incremental utf-8 bytewise');
  IncDec.Free;
  IncDec := GetIncrementalDecoder('utf-16-le', 'strict');
  IncAcc := '';
  IncData := SB('c' + Chr(0) + 'a' + Chr(0) + 'f' + Chr(0) + '' + Chr(233) + '' + Chr(0) + ' ' + Chr(0) + '=' + Chr(216) + '' + Chr(0) + '' + Chr(222) + ' ' + Chr(0) + 'o' + Chr(0) + 'k' + Chr(0) + '');
  for IncI := 0 to High(IncData) do
  begin
    IncChunk := nil;
    SetLength(IncChunk, 1);
    IncChunk[0] := IncData[IncI];
    IncAcc := IncAcc + IncDec.Decode(IncChunk, False);
  end;
  IncAcc := IncAcc + IncDec.Decode(nil, True);
  CheckText('636166c3a920f09f9880206f6b', IncAcc, 'incremental utf-16-le bytewise');
  IncDec.Free;
  IncDec := GetIncrementalDecoder('utf-8', 'strict');
  IncDec.Decode(SB(Chr(195)), False);
  ResetCatch;
  try
    IncDec.Decode(nil, True);
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-8'' codec can''t decode byte 0xc3 in position 0: unexpected end of data', 'incremental utf-8 truncated final');
  IncDec.Free;
  IncEnc := GetIncrementalEncoder('utf-8', 'strict');
  IncBytes := IncEnc.Encode('caf', False);
  IncBytes := CatBytes(IncBytes, IncEnc.Encode('é', True));
  CheckBytes('636166c3a9', IncBytes, 'incremental encoder utf-8');
  IncEnc.Free;

  TestHandler := TTestErrorHandler.Create;
  RegisterErrorHandler('codecstest', @TestHandler.Handle);
  CheckText('613c583e62', CodecDecodeBytes(SB('a' + Chr(255) + 'b'),
    'utf-8', 'codecstest'), 'custom decode handler');
  CheckText('6869', CodecDecodeBytes(SB('hi'), 'utf-8', 'bogus'),
    'bogus handler unused on valid input');
  ResetCatch;
  try
    CodecDecodeBytes(SB(Chr(255)), 'utf-8', 'bogus');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('unknown error handler name ''bogus''',
    'bogus handler on invalid input');
  CheckErrClass('ECodecsLookupError', 'bogus handler class');
  TestSearch := TTestSearch.Create;
  RegisterSearchFunction(@TestSearch.Find);
  CheckStr('utf-8', LookupCodec('X-Test').Name,
    'search function codec');
  CheckText('6869', CodecDecodeBytes(SB('hi'), 'x-test'),
    'search function decode');
  Codecs.UnregisterSearchFunction(@TestSearch.Find);
  ResetCatch;
  try
    Codecs.LookupCodec('X-Test');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('unknown encoding: X-Test', 'a search function that is gone');
  { one that is not registered is no error }
  Codecs.UnregisterSearchFunction(@TestSearch.Find);
  TestHandler.Free;
  TestSearch.Free;


  CheckBytes('68656c6c6f3d3230776f726c64', CodecEncodeBytes(SB('hello world'), 'quopri'), 'quopri enc');
  CheckBytes('6161616161616161616161616161616161616161616161616161616161616161616161616161616161616161616161616161616161616161616161616161616161616161616161616161613d0a61616161616161616161616161616161616161616161616161', CodecEncodeBytes(SB('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'), 'quopri'), 'quopri enc');
  CheckBytes('6361663d43333d41393d32303d46463d32307461623d3039686572653d32303d33443d323065713d32300a6e6578743d32303d32300a', CodecEncodeBytes(SB('caf' + Chr(195) + '' + Chr(169) + ' ' + Chr(255) + ' tab' + Chr(9) + 'here = eq ' + Chr(10) + 'next  ' + Chr(10) + ''), 'quopri'), 'quopri enc');
  CheckBytes('636166c3a920736f667477726170202074616209656e64', CodecDecodeToBytes(SB('caf=C3=A9 soft=' + Chr(10) + 'wrap =20tab' + Chr(9) + 'end'), 'quopri'), 'quopri dec');
  CheckBytes('3d5a5a', CodecDecodeToBytes(SB('=ZZ'), 'quopri'), 'quopri dec');
  CheckBytes('616263', CodecDecodeToBytes(SB('abc='), 'quopri'), 'quopri dec');
  CheckBytes('425a683917724538509000000000', CodecEncodeBytes(SB(''), 'bz2'), 'bz2 enc');
  CheckBytes('', CodecDecodeToBytes(SB('BZh9' + Chr(23) + 'rE8P' + Chr(144) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + ''), 'bz2'), 'bz2 roundtrip');
  CheckBytes('425a68393141592653599e625bfe000002910040000244a000211460668291ef23470bb9229c28484f312dff00', CodecEncodeBytes(SB('hello hello hello'), 'bz2'), 'bz2 enc');
  CheckBytes('68656c6c6f2068656c6c6f2068656c6c6f', CodecDecodeToBytes(SB('BZh91AY&SY' + Chr(158) + 'b[' + Chr(254) + '' + Chr(0) + '' + Chr(0) + '' + Chr(2) + '' + Chr(145) + '' + Chr(0) + '@' + Chr(0) + '' + Chr(2) + 'D' + Chr(160) + '' + Chr(0) + '!' + Chr(20) + '`f' + Chr(130) + '' + Chr(145) + '' + Chr(239) + '#G' + Chr(11) + '' + Chr(185) + '"' + Chr(156) + '(HO1-' + Chr(255) + '' + Chr(0) + ''), 'bz2'), 'bz2 roundtrip');
  ResetCatch;
  try
    CodecDecodeToBytes(SB('not bz2'), 'bz2');
  except
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg = 'Invalid data stream'), 'bz2 error case');
  ResetCatch;
  try
    CodecDecodeToBytes(SB('BZh91AY&SY' + Chr(9) + '$n' + Chr(168) + '' + Chr(0) + ''), 'bz2');
  except
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg = 'Compressed data ended before the end-of-stream marker was reached'), 'bz2 error case');
  TestBz2Large;
  CheckBytes('626567696e20363636203c646174613e0a200a656e640a', CodecEncodeBytes(SB(''), 'uu'), 'uu enc');
  CheckBytes('', CodecDecodeToBytes(SB('begin 666 <data>' + Chr(10) + ' ' + Chr(10) + 'end' + Chr(10) + ''), 'uu'), 'uu dec');
  CheckBytes('626567696e20363636203c646174613e0a253a26354c3b265c200a200a656e640a', CodecEncodeBytes(SB('hello'), 'uu'), 'uu enc');
  CheckBytes('68656c6c6f', CodecDecodeToBytes(SB('begin 666 <data>' + Chr(10) + '%:&5L;&' + Chr(92) + ' ' + Chr(10) + ' ' + Chr(10) + 'end' + Chr(10) + ''), 'uu'), 'uu dec');
  CheckBytes('626567696e20363636203c646174613e0a4d3836254138362541383625413836254138362541383625413836254138362541383625413836254138362541383625413836254138362541383625410a21383020200a200a656e640a', CodecEncodeBytes(SB('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'), 'uu'), 'uu enc');
  CheckBytes('61616161616161616161616161616161616161616161616161616161616161616161616161616161616161616161', CodecDecodeToBytes(SB('begin 666 <data>' + Chr(10) + 'M86%A86%A86%A86%A86%A86%A86%A86%A86%A86%A86%A86%A86%A86%A86%A' + Chr(10) + '!80  ' + Chr(10) + ' ' + Chr(10) + 'end' + Chr(10) + ''), 'uu'), 'uu dec');
  CheckBytes('626567696e20363636203c646174613e0a23202020200a200a656e640a', CodecEncodeBytes(SB('' + Chr(0) + '' + Chr(0) + '' + Chr(0) + ''), 'uu'), 'uu enc');
  CheckBytes('000000', CodecDecodeToBytes(SB('begin 666 <data>' + Chr(10) + '#    ' + Chr(10) + ' ' + Chr(10) + 'end' + Chr(10) + ''), 'uu'), 'uu dec');
  ResetCatch;
  try
    CodecDecodeToBytes(SB('garbage'), 'uu');
  except
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg = 'Missing "begin" line in input data'), 'uu missing begin');
  { utf-8 surrogatepass decoding (codecs.c PyCodec_SurrogatePassErrors),
    CPython 3.12.13: an encoded surrogate decodes, anything else
    re-raises the original error }
  CheckText('eda08078', CodecDecodeBytes(SB(#$ED#$A0#$80 + 'x'), 'utf-8',
    'surrogatepass'), 'dec utf-8 surrogatepass ed a0 80 x');
  CheckText('ed9fbf', CodecDecodeBytes(SB(#$ED#$9F#$BF), 'utf-8',
    'surrogatepass'), 'dec utf-8 surrogatepass ed 9f bf');
  ResetCatch;
  try
    CodecDecodeBytes(SB(#$FF), 'utf-8', 'surrogatepass');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-8'' codec can''t decode byte 0xff in position 0: invalid start byte',
    'dec utf-8 surrogatepass invalid start re-raises');
  ResetCatch;
  try
    CodecDecodeBytes(SB('a' + #$ED#$A0), 'utf-8', 'surrogatepass');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-8'' codec can''t decode byte 0xed in position 1: invalid continuation byte',
    'dec utf-8 surrogatepass truncated surrogate re-raises');
  ResetCatch;
  try
    CodecDecodeBytes(SB(#$C3), 'utf-8', 'surrogatepass');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''utf-8'' codec can''t decode byte 0xc3 in position 0: unexpected end of data',
    'dec utf-8 surrogatepass end of data re-raises');
  TestGoldens;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
