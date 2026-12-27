program test_Bz2X;

{ Compressed bytes are those of CPython 3.12's bz2.compress. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, StrUtils, Classes, PyTypes, PyErrors, PyIO, TestKit, Bz2X;

function Bytes(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function Text(const B: TByteArray): string;
begin
  Result := '';
  if B <> nil then
    SetString(Result, PChar(@B[0]), Length(B));
end;

function Hex(const B: TByteArray): string;
var
  V: Byte;
begin
  Result := '';
  for V in B do
    Result := Result + LowerCase(HexStr(V, 2));
end;

{ About 400 kB that do not compress away }
function BigText: string;
var
  I: Integer;
  X: UInt32;
begin
  Result := '';
  X := 12345;
  for I := 1 to 30000 do
  begin
    X := UInt32((UInt64(X) * 1103515245 + 12345) and $7FFFFFFF);
    Result := Result + IntToStr(X) + ' line'#10;
  end;
end;

procedure TestOneShot;
var
  Big, Raised: string;
  Data: TByteArray;
begin
  CheckStr('425a6839314159265359fcd04cd400000219804000100012448010200031' +
    '0c08200f283668c3e2ee48a70a121f9a099a80',
    Hex(Bz2X.Bz2Compress(Bytes('hello bz2'))), 'compress 9 bytes');
  CheckStr('425a683917724538509000000000',
    Hex(Bz2X.Bz2Compress(nil)), 'compress 0 bytes');
  CheckStr('425a683131415926535995d0446b0001f381003800200030cc09aa69aa41' +
    'd520d520f17724538509095d0446b0',
    Hex(Bz2X.Bz2Compress(Bytes(DupeString('abc', 1000)), 1)), 'compress 3000 bytes');
  Big := BigText;
  Data := Bz2X.Bz2Compress(Bytes(Big), 1);
  Check(Length(Data) < Length(Big) div 2, 'the text is compressed');
  Check(Text(Bz2X.Bz2Decompress(Data)) = Big, 'round trip');
  Data := Concat(Bz2X.Bz2Compress(Bytes('one ')),
    Bz2X.Bz2Compress(Bytes('two')));
  CheckStr('one two', Text(Bz2X.Bz2Decompress(Data)), 'two streams');
  CheckStr('one two', Text(Bz2X.Bz2Decompress(
    Concat(Data, Bytes('garbage')))), 'trailing garbage is ignored');

  Raised := '';
  try
    Bz2X.Bz2Decompress(Bytes('not bzip2 data'));
  except
    on E: EPyOSError do
      Raised := E.Message;
  end;
  CheckStr('Invalid data stream', Raised, 'invalid data');
  Raised := '';
  try
    Bz2X.Bz2Decompress(Copy(Data, 0, 20));
  except
    on E: EPyValueError do
      Raised := E.Message;
  end;
  CheckStr('Compressed data ended before the end-of-stream marker was ' +
    'reached', Raised, 'cut data');
  Raised := '';
  try
    Bz2X.Bz2Compress(nil, 10);
  except
    on E: EPyValueError do
      Raised := E.Message;
  end;
  CheckStr('compresslevel must be between 1 and 9', Raised, 'level');
end;

procedure TestIncremental;
var
  C: TBz2Compressor;
  D: TBz2Decompressor;
  Data, Part: TByteArray;
  Big, Back, Raised: string;
  I: Integer;
begin
  Big := BigText;
  C := TBz2Compressor.Create;
  Data := nil;
  I := 1;
  while I <= Length(Big) do
  begin
    Data := Concat(Data, C.Compress(Bytes(Copy(Big, I, 50000))));
    Inc(I, 50000);
  end;
  Data := Concat(Data, C.Flush);
  Raised := '';
  try
    C.Compress(nil);
  except
    on E: EPyValueError do
      Raised := E.Message;
  end;
  CheckStr('Compressor has been flushed', Raised, 'flushed');
  C.Free;
  CheckStr(Hex(Bz2X.Bz2Compress(Bytes(Big))), Hex(Data), 'in pieces');

  D := TBz2Decompressor.Create;
  Back := '';
  Part := D.Decompress(Concat(Data, Bytes('more')), 1000);
  CheckInt(1000, Length(Part), 'max length');
  Check(not D.NeedsInput, 'more output is waiting');
  repeat
    Back := Back + Text(Part);
    if D.Eof then
      Break;
    Part := D.Decompress(nil, 100000);
  until False;
  Check(Back = Big, 'decompressed in pieces');
  CheckStr('more', Text(D.UnusedData), 'unused data');
  Raised := '';
  try
    D.Decompress(nil);
  except
    on E: EPyEOFError do
      Raised := E.Message;
  end;
  CheckStr('End of stream already reached', Raised, 'after the end');
  D.Free;
end;

procedure TestFiles;
var
  FileName, Raised, Big: string;
  F: TBz2File;
  M: TMemoryStream;
begin
  FileName := GetTempFileName(GetTempDir(False), 'bz2x');
  DeleteFile(FileName);
  F := TBz2File.Create(FileName, 'w');
  CheckInt(6, F.Write(Bytes('first'#10)), 'bytes written');
  F.WriteText('second'#10);
  CheckInt(13, F.Tell, 'tell');
  F.Free;
  F := TBz2File.Create(FileName, 'ab');
  F.WriteText('third');
  F.Free;
  F := TBz2File.Create(FileName);
  CheckStr('first'#10, Text(F.ReadLine), 'line 1');
  CheckStr('sec', Text(F.Read(3)), 'part of line 2');
  CheckInt(9, F.Tell, 'tell in reading');
  CheckStr('ond'#10, Text(F.ReadLine), 'rest of line 2');
  CheckStr('third', Text(F.ReadLine), 'the appended stream');
  CheckStr('', Text(F.ReadLine), 'end');
  CheckInt(6, F.Seek(6), 'seek back');
  CheckStr('second'#10'third', F.ReadText, 'after the seek');
  CheckInt(16, F.Seek(-2, 2), 'seek from the end');
  CheckStr('rd', Text(F.Peek), 'peek');
  CheckStr('rd', F.ReadText, 'peek reads nothing');
  Raised := '';
  try
    F.WriteText('x');
  except
    on E: EPyUnsupportedOperation do
      Raised := E.Message;
  end;
  CheckStr('File not open for writing', Raised, 'write while reading');
  F.Close;
  Raised := '';
  try
    F.ReadText;
  except
    on E: EPyValueError do
      Raised := E.Message;
  end;
  CheckStr('I/O operation on closed file', Raised, 'closed');
  F.Free;
  Raised := '';
  try
    TBz2File.Create(FileName, 'x').Free;
  except
    on E: EPyFileExistsError do
      Raised := 'exists';
  end;
  CheckStr('exists', Raised, 'mode x');
  DeleteFile(FileName);
  Raised := '';
  try
    TBz2File.Create(FileName).Free;
  except
    on E: EPyFileNotFoundError do
      Raised := 'missing';
  end;
  CheckStr('missing', Raised, 'no such file');

  M := TMemoryStream.Create;
  Big := BigText;
  F := TBz2File.CreateFromStream(M, 'w', 5);
  F.WriteText(Big);
  F.Free;
  M.Position := 0;
  F := TBz2File.CreateFromStream(M);
  Check(F.ReadText = Big, 'a large file');
  F.Free;
  { A file cut short }
  M.Size := M.Size - 20;
  M.Position := 0;
  F := TBz2File.CreateFromStream(M);
  Raised := '';
  try
    F.ReadText;
  except
    on E: EPyEOFError do
      Raised := E.Message;
  end;
  CheckStr('Compressed file ended before the end-of-stream marker was ' +
    'reached', Raised, 'cut file');
  F.Free;
  M.Free;
end;

procedure TestLines;
var
  M: TMemoryStream;
  F: TBz2File;
  Buffer: array[0..9] of Byte;
  Part: string;
begin
  M := TMemoryStream.Create;
  F := TBz2File.CreateFromStream(M, 'w');
  Check(F.Writable and not F.Readable and not F.Seekable, 'a file written');
  F.WriteLines([Bytes('one'#10), Bytes('two'#10), Bytes('three')]);
  F.Free;
  M.Position := 0;
  F := TBz2File.CreateFromStream(M);
  Check(F.Readable and F.Seekable and not F.Writable, 'a file read');
  CheckInt(3, Length(F.ReadLines), 'all the lines');
  F.Seek(0);
  CheckInt(2, Length(F.ReadLines(4)), 'lines past 4 bytes');
  CheckInt(1, Length(F.ReadLines(5)), 'the last line');
  F.Seek(0);
  Buffer[0] := 0;
  CheckInt(10, F.ReadInto(@Buffer[0], 10), 'readinto');
  SetString(Part, PChar(@Buffer[0]), 10);
  CheckStr('one'#10'two'#10'th', Part, 'the bytes of readinto');
  CheckInt(3, F.ReadInto(@Buffer[0], 10), 'readinto near the end');
  CheckInt(0, F.ReadInto(@Buffer[0], 10), 'readinto at the end');
  F.Free;
  M.Free;
end;

procedure TestTextMode;
var
  M: TMemoryStream;
  T: TTextIOWrapper;
  F: TBz2File;
  Raised: string;
begin
  M := TMemoryStream.Create;
  T := Bz2X.Bz2OpenTextStream(M, 'wt', 9, 'latin-1', '', #13#10);
  T.Write('caf'#$C3#$A9#10'two'#10);
  T.Free;
  M.Position := 0;
  F := TBz2File.CreateFromStream(M);
  CheckStr('caf'#$E9#13#10'two'#13#10, F.ReadText,
    'encoded, with the line ends');
  F.Free;
  M.Position := 0;
  T := Bz2X.Bz2OpenTextStream(M, 'rt', 9, 'latin-1');
  CheckStr('caf'#$C3#$A9#10, T.ReadLine, 'decoded line');
  CheckStr('two'#10, T.Read, 'the rest');
  T.Seek(0);
  CheckStr('caf'#$C3#$A9#10'two'#10, T.Read, 'again from the start');
  T.Free;
  M.Position := 0;
  T := Bz2X.Bz2OpenTextStream(M, 'r', 9, 'ascii');
  Raised := '';
  try
    T.Read;
  except
    on E: Exception do
      Raised := E.Message;
  end;
  CheckStr('''ascii'' codec can''t decode byte 0xe9 in position 3: ' +
    'ordinal not in range(128)', Raised, 'a wrong encoding');
  T.Free;
  Raised := '';
  try
    Bz2X.Bz2OpenTextStream(M, 'rbt').Free;
  except
    on E: EPyValueError do
      Raised := E.Message;
  end;
  CheckStr('Invalid mode: ''rbt''', Raised, 'binary and text');
  M.Free;
end;

begin
  if Bz2X.Bz2Available then
  begin
    TestOneShot;
    TestIncremental;
    TestFiles;
    TestLines;
    TestTextMode;
  end
  else
    WriteLn('libbz2 is not installed: nothing to test');
  if TestFinish <> 0 then
    Halt(1);
end.
