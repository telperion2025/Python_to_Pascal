program test_Mmap;

{ Console test runner for Mmap. Goldens from real
  CPython 3.12 mmap (probed 2026-12-12). Resize behaviour
  is platform-conditional (Linux mremap vs unavailable
  elsewhere), mirroring CPython. Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Mmap, Tempfile;

var
  M: TMmap;
  Caught: Boolean;
  EMsg, EClass, Scratch, Path: string;
  FS: TFileStream;
  Content: TByteArray;
  I: Integer;

procedure ResetCatch;
begin
  EMsg := '';
  EClass := '';
  Caught := False;
end;

function TextBytes(const S: string): TByteArray;
var
  I: Integer;
  Saved: TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
  Saved := Result;
  Result := Saved;
end;

function BytesText(const Data: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], Result[1], Length(Data));
end;

procedure WriteBytesToFile(const Path: string;
  const Data: TByteArray);
var
  FS2: TFileStream;
begin
  FS2 := TFileStream.Create(Path, fmCreate);
  try
    if Length(Data) > 0 then
      FS2.Write(Data[0], Length(Data));
  finally
    FS2.Free;
  end;
end;

function ReadBytesFromFile(const Path: string): TByteArray;
var
  FS2: TFileStream;
begin
  Result := nil;
  FS2 := TFileStream.Create(Path, fmOpenRead);
  try
    SetLength(Result, FS2.Size);
    if FS2.Size > 0 then
      FS2.Read(Result[0], FS2.Size);
  finally
    FS2.Free;
  end;
end;

procedure ExpectError(const What, ExpMsg: string);
begin
  Check(Caught, What + ' raises');
  CheckStr('EMmapError', EClass, What + ' class');
  CheckStr(ExpMsg, EMsg, What + ' msg');
end;

begin
  Check((ACCESS_READ = 1) and (ACCESS_WRITE = 2) and
    (ACCESS_COPY = 3) and (ACCESS_DEFAULT = 0),
    'access consts golden');
  Check((PROT_READ = 1) and (PROT_WRITE = 2) and
    (PROT_EXEC = 4) and (MAP_SHARED = 1) and
    (MAP_PRIVATE = 2), 'prot consts golden');
  {$IFDEF LINUX}
  Check(MAP_ANONYMOUS = 32, 'MAP_ANONYMOUS linux golden');
  {$ELSE}
  Check(MAP_ANONYMOUS = 4096, 'MAP_ANONYMOUS darwin golden');
  {$ENDIF}

  Scratch := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_mmap_test';
  ForceDirectories(Scratch);
  Path := Scratch + '/data.bin';
  WriteBytesToFile(Path, TextBytes('hello mmap world'));

  { basic read/write/seek/find (probed) }
  M := TMmap.CreateFromFile(Path, 0, ACCESS_WRITE);
  Check(M.Size = 16, 'size golden');
  Check(M.Tell = 0, 'tell0 golden');
  CheckStr('hello', BytesText(M.Read(5)), 'read5 golden');
  Check(M.Tell = 5, 'tell after read5 golden');
  Check(M.ReadByte = 32, 'readbyte golden');
  M.Seek(0, SEEK_SET);
  CheckStr('hel', BytesText(M.Read(3)), 'seek0 read3 golden');
  CheckStr('mmap', BytesText(M.GetSlice(6, 10)), 'slice golden');
  Check(M.Find(TextBytes('mmap'), 0) = 6, 'find golden');
  Check(M.Find(TextBytes('xyz'), 0) = -1, 'find miss golden');
  Check(M.Find(TextBytes('o'), 5) = 12, 'find start golden');
  Check(M.Find(TextBytes('o'), 0, 5) = 4, 'find range golden');
  M.SetSlice(0, 5, TextBytes('HELLO'));
  CheckStr('HELLO', BytesText(M.GetSlice(0, 5)),
    'set slice golden');
  M.Seek(6, SEEK_SET);
  Check(M.Write(TextBytes('MMAP')) = 4, 'write ret golden');
  CheckStr('HELLO MMAP world', BytesText(M.GetSlice(0)),
    'after write golden');
  M.Seek(0, SEEK_SET);
  CheckStr('HELLO MMAP world', BytesText(M.ReadLine),
    'readline golden');
  M.Seek(0, SEEK_END);
  Check(M.Tell = 16, 'seek end tell golden');
  Check(Length(M.Read(1)) = 0, 'read at end golden');
  ResetCatch;
  try M.Seek(100, SEEK_SET);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('seek beyond', 'seek out of range');
  M.Seek(-5, SEEK_END);
  Check(M.Tell = 11, 'seek end negative golden');
  ResetCatch;
  try M.Seek(-100, SEEK_CUR);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('seek cur before start', 'seek out of range');
  M.Flush(0, 0);
  Check(True, 'flush ok golden');
  ResetCatch;
  try M.Flush(1000, 100);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('flush beyond', 'flush values out of range');
  M.Seek(0, SEEK_END);
  ResetCatch;
  try M.Write(TextBytes('X'));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('write beyond', 'data out of range');
  M.Seek(0, SEEK_END);
  ResetCatch;
  try M.ReadByte;
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('readbyte eof', 'read byte out of range');
  ResetCatch;
  try M.SetSlice(0, 5, TextBytes('xy'));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('slice assign mismatch',
    'mmap slice assignment is wrong size');
  CheckStr('world', BytesText(M.GetSlice(-5)),
    'slice negative golden');
  M.Close;
  Check(M.Closed, 'closed golden');
  ResetCatch;
  try M.Read(1);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('closed read', 'mmap closed or invalid');
  M.Close;
  Check(True, 'double close ok golden');
  M.Free;
  CheckStr('HELLO MMAP world',
    BytesText(ReadBytesFromFile(Path)), 'file content golden');

  { read-only access (probed) }
  M := TMmap.CreateFromFile(Path, 0, ACCESS_READ);
  CheckStr('HELLO', BytesText(M.GetSlice(0, 5)), 'ro read golden');
  ResetCatch;
  try M.Write(TextBytes('X'));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('ro write',
    'mmap can''t modify a readonly memory map.');
  ResetCatch;
  try M.Resize(30);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('ro resize',
    'mmap can''t resize a readonly or copy-on-write memory map.');
  M.Flush(0, 0);
  Check(True, 'ro flush ok golden');
  M.Close;
  M.Free;

  { empty file and length validation (probed) }
  WriteBytesToFile(Scratch + '/empty.bin', nil);
  ResetCatch;
  try M := TMmap.CreateFromFile(Scratch + '/empty.bin');
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('empty mmap', 'cannot mmap an empty file');
  ResetCatch;
  try M := TMmap.CreateFromFile(Scratch + '/empty.bin', 1);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('empty explicit len',
    'mmap length is greater than file size');
  ResetCatch;
  try M := TMmap.CreateFromFile(Path, 1000, ACCESS_READ);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('len beyond file',
    'mmap length is greater than file size');
  ResetCatch;
  try M := TMmap.CreateFromFile(Path, -5, ACCESS_READ);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('negative length',
    'memory mapped length must be positive');
  ResetCatch;
  try M := TMmap.CreateFromFile(Path, 4, ACCESS_READ, 5);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('offset unaligned', '[Errno 22] Invalid argument');
  ResetCatch;
  try M := TMmap.CreateFromFile(Path, 4, ACCESS_READ, 4096);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('offset beyond',
    'mmap length is greater than file size');

  { from-stream construction }
  FS := TFileStream.Create(Path, fmOpenReadWrite);
  M := TMmap.CreateFromStream(FS, 0, ACCESS_WRITE);
  M.Seek(0, SEEK_SET);
  M.Write(TextBytes('hello'));
  M.Close;
  M.Free;
  FS.Free;
  CheckStr('hello MMAP world',
    BytesText(ReadBytesFromFile(Path)), 'from-stream write golden');

  { anonymous mapping }
  M := TMmap.CreateAnonymous(16, ACCESS_WRITE);
  Check(M.Size = 16, 'anon size golden');
  M.SetSlice(0, 4, TextBytes('abcd'));
  CheckStr('abcd', BytesText(M.GetSlice(0, 4)), 'anon data golden');
  {$IFDEF LINUX}
  M.Resize(32);
  Check((M.Size = 32) and
    (BytesText(M.GetSlice(0, 4)) = 'abcd'),
    'anon resize linux golden');
  {$ELSE}
  ResetCatch;
  try M.Resize(32);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('anon resize unavailable',
    'mmap: resizing not available--no mremap()');
  {$ENDIF}
  M.Close;
  M.Free;

  { resize file mapping }
  M := TMmap.CreateFromFile(Path, 0, ACCESS_WRITE);
  {$IFDEF LINUX}
  M.Resize(20);
  Check(M.Size = 20, 'resize grow size golden');
  M.SetSlice(16, 20, TextBytes('END!'));
  M.Resize(10);
  Check(M.Size = 10, 'resize shrink size golden');
  {$ELSE}
  ResetCatch;
  try M.Resize(20);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('resize unavailable',
    'mmap: resizing not available--no mremap()');
  {$ENDIF}
  M.Close;
  M.Free;
  Content := ReadBytesFromFile(Path);
  {$IFDEF LINUX}
  Check((Length(Content) = 10) and
    (BytesText(Content) = 'hello MMAP'),
    'resize file content golden');
  {$ELSE}
  CheckStr('hello MMAP world', BytesText(Content),
    'no-resize file content golden');
  {$ENDIF}

  if TestFinish <> 0 then
    Halt(1);
end.
