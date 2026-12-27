program test_Lzma;

{ Console test runner for Lzma. Goldens from real
  CPython 3.12 lzma/liblzma (probed 2026-12-11).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO, TestKit, Lzma, Tempfile;

var
  Caught: Boolean;
  EMsg, EClass, ScratchFile: string;
  MS: TMemoryStream;
  Comp: TLzmaCompressor;
  Decomp: TLzmaDecompressor;

procedure ResetCatch;
begin
  EMsg := '';
  EClass := '';
  Caught := False;
end;

function HexOf(const Data: TByteArray): string;
const
  HexD: array[0..15] of Char = '0123456789abcdef';
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Data) do
    Result := Result + HexD[Data[I] shr 4] + HexD[Data[I] and 15];
end;

function BytesFromHex(const H: string): TByteArray;
var
  I, Hi, Lo: Integer;
  C: Char;
begin
  Result := nil;
  SetLength(Result, Length(H) div 2);
  for I := 0 to Length(Result) - 1 do
  begin
    C := LowerCase(H[I * 2 + 1]);
    if C <= '9' then
      Hi := Ord(C) - Ord('0')
    else
      Hi := Ord(C) - Ord('a') + 10;
    C := LowerCase(H[I * 2 + 2]);
    if C <= '9' then
      Lo := Ord(C) - Ord('0')
    else
      Lo := Ord(C) - Ord('a') + 10;
    Result[I] := Byte(Hi * 16 + Lo);
  end;
end;

function TextBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function BytesToText(const Data: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], Result[1], Length(Data));
end;

procedure ExpectError(const What, ExpMsg: string;
  const ExpClass: string = 'ELzmaError');
begin
  Check(Caught, What + ' raises');
  CheckStr(ExpClass, EClass, What + ' class');
  CheckStr(ExpMsg, EMsg, What + ' msg');
end;

procedure AppendBytesLocal(var Arr: TByteArray;
  const Data: TByteArray);
var
  I, Base: Integer;
begin
  Base := Length(Arr);
  SetLength(Arr, Base + Length(Data));
  for I := 0 to High(Data) do
    Arr[Base + I] := Data[I];
end;

function MakeFilter(Id: UInt64; Preset: Integer): TLzmaFilter;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.Id := Id;
  Result.Preset := Preset;
  Result.Lc := -1;
  Result.Lp := -1;
  Result.Pb := -1;
  Result.Mode := -1;
  Result.NiceLen := -1;
  Result.Mf := -1;
end;

function DefaultFilterArray(Id: UInt64;
  Preset: Integer): TLzmaFilterArray;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := MakeFilter(Id, Preset);
end;

function StreamBytesOf(S: TStream): TByteArray;
var
  SavedPos: Int64;
begin
  Result := nil;
  SavedPos := S.Position;
  SetLength(Result, S.Size);
  if S.Size > 0 then
  begin
    S.Position := 0;
    S.Read(Result[0], S.Size);
  end;
  S.Position := SavedPos;
end;

var
  Data: TByteArray;
  Filters: TLzmaFilterArray;
  F: TLzmaFilter;
  LF: TLzmaFile;
  OutData, FlushOut: TByteArray;
  PatText: string;
  RepI: Integer;

begin
  Check(LzmaLibVersion <> '', 'lib version golden');
  Check(LzmaIsCheckSupported(CHECK_NONE) and
    LzmaIsCheckSupported(CHECK_CRC32) and
    LzmaIsCheckSupported(CHECK_CRC64) and
    LzmaIsCheckSupported(CHECK_SHA256) and
    not LzmaIsCheckSupported(999) and
    not LzmaIsCheckSupported(-1),
    'is_check_supported golden');

  { one-shot compress goldens (probed) }
  CheckStr('fd377a585a000004e6d6b4460200210116000000742fe5a3' +
    '01000468656c6c6f00000000b137b9dbe5da1e9b00011d05b82d80af' +
    '1fb6f37d010000000004595a',
    HexOf(LzmaCompress(TextBytes('hello'))), 'xz default golden');
  CheckStr('fd377a585a0000016922de360200210116000000742fe5a3' +
    '01000468656c6c6f0000000086a6103600011905bce8eccb9042990d' +
    '010000000001595a',
    HexOf(LzmaCompress(TextBytes('hello'),
      FORMAT_XZ, CHECK_CRC32)), 'xz crc32 golden');
  CheckStr('5d00008000ffffffffffffffff00341949ee8e6821ffffffb9e00000',
    HexOf(LzmaCompress(TextBytes('hello'), FORMAT_ALONE)),
    'alone golden');
  CheckStr('01000468656c6c6f00',
    HexOf(LzmaCompress(TextBytes('hello'), FORMAT_RAW, -1, -1,
      DefaultFilterArray(FILTER_LZMA2, 6))),
    'raw lzma2 golden');
  CheckStr('fd377a585a000004e6d6b446020021010c0000008f98419c' +
    '01000468656c6c6f00000000b137b9dbe5da1e9b00011d05b82d80af' +
    '1fb6f37d010000000004595a',
    HexOf(LzmaCompress(TextBytes('hello'),
      FORMAT_XZ, -1, 0)), 'preset 0 golden');

  { decompress: auto, concatenated, trailing garbage }
  Data := LzmaCompress(TextBytes('abc'));
  CheckStr('abc', BytesToText(LzmaDecompress(Data)),
    'auto xz golden');
  Data := LzmaCompress(TextBytes('abc'), FORMAT_ALONE);
  CheckStr('abc', BytesToText(
    LzmaDecompress(Data, FORMAT_AUTO)), 'auto alone golden');
  Data := LzmaCompress(TextBytes('ab'));
  AppendBytesLocal(Data, LzmaCompress(TextBytes('cd')));
  CheckStr('abcd', BytesToText(LzmaDecompress(Data)),
    'concatenated golden');
  AppendBytesLocal(Data, TextBytes('GARBAGE!!'));
  CheckStr('abcd', BytesToText(LzmaDecompress(Data)),
    'trailing garbage ignored golden');

  { decompress errors }
  Data := LzmaCompress(TextBytes('hello world'));
  SetLength(Data, 10);
  ResetCatch;
  try LzmaDecompress(Data);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('truncated one-shot',
    'Compressed data ended before the ' +
    'end-of-stream marker was reached');

  ResetCatch;
  try LzmaDecompress(TextBytes('not xz at all'));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('garbage input', 'Input format not supported by decoder');

  ResetCatch;
  try LzmaDecompress(LzmaCompress(TextBytes('abc')),
    FORMAT_ALONE);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('xz as alone', 'Input format not supported by decoder');

  ResetCatch;
  try
    Data := LzmaCompress(TextBytes(
      StringOfChar('x', 1000)));
    LzmaDecompress(Data, FORMAT_AUTO, 100);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('memlimit', 'Memory usage limit exceeded');

  Data := LzmaCompress(TextBytes('hello world'));
  Data[30] := Data[30] xor $FF;
  ResetCatch;
  try LzmaDecompress(Data);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('corrupt flip', 'Corrupt input data');

  { validation errors (probed messages) }
  ResetCatch;
  try Comp := TLzmaCompressor.Create(99);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('bad format comp', 'Invalid container format: 99',
    'EPyValueError');

  ResetCatch;
  try Decomp := TLzmaDecompressor.Create(99);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('bad format decomp', 'Invalid container format: 99',
    'EPyValueError');

  ResetCatch;
  try Comp := TLzmaCompressor.Create(FORMAT_RAW);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('raw no filters',
    'Must specify filters for FORMAT_RAW',
    'EPyValueError');

  ResetCatch;
  try
    Comp := TLzmaCompressor.Create(FORMAT_RAW, -1, 6,
      DefaultFilterArray(FILTER_LZMA2, 6));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('raw preset+filters',
    'Cannot specify both preset and filter chain',
    'EPyValueError');

  ResetCatch;
  try
    LzmaCompress(TextBytes('hello'), FORMAT_ALONE,
      CHECK_CRC64);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('alone check',
    'Integrity checks are only supported by FORMAT_XZ',
    'EPyValueError');

  ResetCatch;
  try
    LzmaCompress(TextBytes('x'), FORMAT_XZ, -1, 99);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('preset 99', 'Invalid or unsupported options');

  ResetCatch;
  try
    LzmaCompress(TextBytes('x'), FORMAT_XZ, 999);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('check 999', 'Internal error');

  ResetCatch;
  try
    LzmaCompress(TextBytes('x'), FORMAT_XZ, 3);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('check unsupported 3',
    'Unsupported integrity check');

  CheckStr('fd377a585a000004e6d6b4460200210116000000742fe5a3010000780000000045' +
    'aeef83f8ee160a00011901a52c81cc1fb6f37d010000000004595a',
    HexOf(Lzma.LzmaCompress(TextBytes('x'), FORMAT_XZ, -1, -1,
      [Lzma.LzmaFilter(FILTER_LZMA2, 6)])), 'xz with filters golden');

  ResetCatch;
  try
    F := MakeFilter(0, -1);
    F.Id := FILTER_LZMA2;
    F.Preset := 6;
    LzmaCompress(TextBytes('x'), FORMAT_ALONE, -1, -1, [F]);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('alone lzma2 filter',
    'Invalid filter chain for FORMAT_ALONE - ' +
    'must be a single LZMA1 filter',
    'EPyValueError');

  ResetCatch;
  try
    F := MakeFilter(0, -1);
    F.Id := 12345;
    LzmaCompress(TextBytes('x'), FORMAT_RAW, -1, -1, [F]);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('raw bad filter id', 'Invalid filter ID: 12345',
    'EPyValueError');

  { streaming compressor (probed chunks) }
  Comp := TLzmaCompressor.Create;
  CheckStr('fd377a585a000004e6d6b4460200210116000000742fe5a3',
    HexOf(Comp.Compress(TextBytes('hel'))), 'comp chunk golden');
  FlushOut := Comp.Flush;
  Check(HexOf(FlushOut) =
    '01000268656c0000f6bf5a3dcfb0c98e00011b030b2fb9101fb6f37d' +
    '010000000004595a', 'comp flush golden');
  ResetCatch;
  try Comp.Compress(TextBytes('x'));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('comp after flush', 'Compressor has been flushed',
    'EPyValueError');
  ResetCatch;
  try Comp.Flush;
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('comp flush again', 'Repeated call to flush()',
    'EPyValueError');
  Comp.Free;

  { streaming decompressor state (probed) }
  Decomp := TLzmaDecompressor.Create;
  Data := LzmaCompress(TextBytes('hello world hello'));
  Check(Length(Decomp.Decompress(
    Copy(Data, 0, 5), -1)) = 0, 'stream step1 golden');
  Check(Decomp.NeedsInput, 'stream needs_input golden');
  CheckStr('hello world hello', BytesToText(
    Decomp.Decompress(Copy(Data, 5, Length(Data) - 5), -1)),
    'stream step2 golden');
  Check(Decomp.Eof and not Decomp.NeedsInput,
    'stream eof golden');
  Check(Length(Decomp.UnusedData) = 0, 'stream unused golden');
  ResetCatch;
  try Decomp.Decompress(TextBytes('extra'), -1);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('decomp after eof', 'Already at end of stream',
    'EPyEOFError');
  Decomp.Free;

  { max_length (probed) }
  Decomp := TLzmaDecompressor.Create;
  CheckStr('012', BytesToText(Decomp.Decompress(
    LzmaCompress(TextBytes('0123456789')), 3)),
    'max_length first golden');
  Check(not Decomp.NeedsInput, 'max_length needs_input golden');
  CheckStr('3456789', BytesToText(
    Decomp.Decompress(nil, 100)), 'max_length rest golden');
  Decomp.Free;

  { delta + lzma2 raw chain roundtrip (probed) }
  Filters := nil;
  SetLength(Filters, 2);
  Filters[0] := MakeFilter(FILTER_DELTA, -1);
  Filters[0].Dist := 1;
  Filters[1] := MakeFilter(FILTER_LZMA2, 6);
  PatText := '';
  for RepI := 1 to 10 do
    PatText := PatText + Chr(1) + Chr(2) + Chr(3);
  Data := LzmaCompress(TextBytes(PatText),
    FORMAT_RAW, -1, -1, Filters);
  CheckStr(PatText,
    BytesToText(LzmaDecompress(Data, FORMAT_RAW, 0, Filters)),
    'delta+lzma2 roundtrip golden');

  { TLzmaFile write/read/seek (probed behaviour) }
  MS := TMemoryStream.Create;
  LF := TLzmaFile.CreateWrite(MS);
  Check(LF.Write(TextBytes('hello file')) = 10,
    'file write ret golden');
  Check(LF.Tell = 10, 'file tell write golden');
  Check(LF.Writable and not LF.Readable,
    'file writable golden');
  ResetCatch;
  try LF.Read(-1);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('file read on write', 'File not open for reading',
    'EPyUnsupportedOperation');
  ResetCatch;
  try LF.Seek(0, 0);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('file write seek',
    'Seeking is only supported on files open for reading',
    'EPyUnsupportedOperation');
  LF.Close;
  LF.Free;
  CheckStr('hello file', BytesToText(
    LzmaDecompress(StreamBytesOf(MS))), 'file content golden');
  MS.Position := 0;
  LF := TLzmaFile.CreateRead(MS);
  CheckStr('hello file', BytesToText(LF.Read(-1)),
    'file read golden');
  Check(LF.Seek(6, 0) = 6, 'file seek golden');
  CheckStr('file', BytesToText(LF.Read(-1)), 'file seek read golden');
  Check(LF.Seek(-1, 0) = 0, 'file seek negative clamp golden');
  CheckStr('hello file', BytesToText(LF.Read(-1)),
    'file reread golden');
  ResetCatch;
  try LF.Write(TextBytes('x'));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('file write on read', 'File not open for writing',
    'EPyUnsupportedOperation');
  LF.Close;
  Check(LF.Closed, 'file closed golden');
  ResetCatch;
  try LF.Read(-1);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('file closed read', 'I/O operation on closed file',
    'EPyValueError');
  LF.Free;
  MS.Free;

  { TLzmaFile truncated stream }
  MS := TMemoryStream.Create;
  Data := LzmaCompress(TextBytes('hello'));
  SetLength(Data, 15);
  MS.Write(Data[0], Length(Data));
  MS.Position := 0;
  LF := TLzmaFile.CreateRead(MS);
  ResetCatch;
  try OutData := LF.Read(-1);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('file truncated',
    'Compressed file ended before the ' +
    'end-of-stream marker was reached',
    'EPyEOFError');
  LF.Free;
  MS.Free;

  { empty blocks between the data }
  Comp := TLzmaCompressor.Create;
  PatText := '';
  for RepI := 1 to 6 do
    if RepI = 3 then
      PatText := PatText + HexOf(Comp.Compress(TextBytes('a')))
    else
      PatText := PatText + HexOf(Comp.Compress(nil));
  CheckStr('fd377a585a000004e6d6b4460200210116000000742fe5a30100006100000000' +
    '052b652e7784023300011901a52c81cc1fb6f37d010000000004595a',
    PatText + HexOf(Comp.Flush), 'empty blocks golden');
  Comp.Free;

  { filename roundtrip }
  ScratchFile := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_lzma_probe.xz';
  LF := TLzmaFile.CreateWriteToFile(ScratchFile);
  LF.Write(TextBytes('file content here'));
  LF.Close;
  LF.Free;
  LF := TLzmaFile.CreateReadFromFile(ScratchFile);
  CheckStr('file content here', BytesToText(LF.Read(-1)),
    'filename roundtrip golden');
  LF.Close;
  LF.Free;
  DeleteFile(ScratchFile);

  if TestFinish <> 0 then
    Halt(1);
end.
