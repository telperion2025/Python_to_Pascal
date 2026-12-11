program test_TarFileX;

{ Console test runner for TarFileX. Expected values from real
  CPython 3.12 tarfile (probed 2026-12-11). Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, TarFileX
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

function StrBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(Ord(S[I]));
end;

function BytesStr(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(B));
  for I := 0 to High(B) do
    Result[I + 1] := Chr(B[I]);
end;

var
  TF: TTarFile;
  Info: TTarInfo;
  Members: TTarInfoArray;
  Names: TStringArray;
  MS: TMemoryStream;
  Data: TByteArray;
  EMsg: string;
  Caught: Boolean;
  TmpDir2, TmpFile1, TmpFile2, TmpArc: string;
  F: TFileStream;
  I: Integer;
  LongName: string;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

procedure WriteTextFile(const Path, Content: string);
begin
  F := TFileStream.Create(Path, fmCreate);
  try
    if Length(Content) > 0 then
      F.WriteBuffer(Content[1], Length(Content));
  finally
    F.Free;
  end;
end;

function RepeatStr(const S: string; N: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to N do
    Result := Result + S;
end;

begin
  { TarInfo defaults }
  Info := TTarInfo.Create('hello.txt');
  Check((Info.Size = 0) and (Info.Mtime = 0) and
    (Info.Mode = $1A4) and (Info.TypeFlag = '0'),
    'TarInfo defaults golden');
  Info.Free;

  { USTAR write + read back }
  MS := TMemoryStream.Create;
  TF := TTarFile.CreateFromStream(MS, 'w', TFmtUSTAR);
  Info := TTarInfo.Create('hello.txt');
  TF.AddBytes(Info, StrBytes('hello'));
  Info.Free;
  Info := TTarInfo.Create('dir/');
  Info.TypeFlag := '5';
  TF.AddBytes(Info, nil);
  Info.Free;
  Info := TTarInfo.Create('link.txt');
  Info.TypeFlag := '2';
  Info.LinkName := 'hello.txt';
  TF.AddBytes(Info, nil);
  Info.Free;
  TF.Close;
  TF.Free;
  CheckInt(10240, Integer(MS.Size), 'ustar archive padded golden');

  MS.Position := 0;
  TF := TTarFile.CreateFromStream(MS, 'r:');
  TF.GetMembers(Members);
  CheckInt(3, Length(Members), 'ustar members count golden');
  CheckStr('hello.txt', Members[0].Name, 'ustar name golden');
  Check(Members[0].IsRegFile and (Members[0].Size = 5),
    'ustar regfile golden');
  Check(Members[1].IsDir, 'ustar dir golden');
  Check(Members[2].IsSymlink and
    (Members[2].LinkName = 'hello.txt'), 'ustar symlink golden');
  CheckStr('hello', BytesStr(TF.ExtractFileBytes('hello.txt')),
    'ustar extract golden');
  CheckInt(0, Length(TF.ExtractFileBytes('dir/')),
    'extract dir empty golden');
  TF.GetNames(Names);
  CheckStrArray(['hello.txt', 'dir/', 'link.txt'], Names,
    'ustar names golden');
  TF.Close;
  TF.Free;
  MS.Free;

  { PAX long name roundtrip }
  LongName := RepeatStr('d', 40) + '/' + RepeatStr('n', 80) + '.txt';
  MS := TMemoryStream.Create;
  TF := TTarFile.CreateFromStream(MS, 'w', TFmtPAX);
  Info := TTarInfo.Create(LongName);
  TF.AddBytes(Info, StrBytes('xyz'));
  Info.Free;
  TF.Close;
  TF.Free;
  MS.Position := 0;
  TF := TTarFile.CreateFromStream(MS, 'r:');
  TF.GetNames(Names);
  CheckStrArray([LongName], Names, 'pax longname golden');
  CheckStr('xyz', BytesStr(TF.ExtractFileBytes(LongName)),
    'pax longname data golden');
  TF.Close;
  TF.Free;
  MS.Free;

  { GNU longname write + read }
  MS := TMemoryStream.Create;
  TF := TTarFile.CreateFromStream(MS, 'w', TFmtGNU);
  Info := TTarInfo.Create(LongName);
  TF.AddBytes(Info, StrBytes('gnu'));
  Info.Free;
  TF.Close;
  TF.Free;
  MS.Position := 0;
  TF := TTarFile.CreateFromStream(MS, 'r:');
  TF.GetNames(Names);
  CheckStrArray([LongName], Names, 'gnu longname golden');
  TF.Close;
  TF.Free;
  MS.Free;

  { USTAR too-long name error }
  MS := TMemoryStream.Create;
  TF := TTarFile.CreateFromStream(MS, 'w', TFmtUSTAR);
  Info := TTarInfo.Create(RepeatStr('a', 120));
  ResetCatch;
  try
    TF.AddBytes(Info, StrBytes('x'));
    TF.Close;
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  CheckStr('name is too long', EMsg, 'ustar too long msg golden');
  Info.Free;
  TF.Free;
  MS.Free;

  { gzip transparent write/read }
  MS := TMemoryStream.Create;
  TF := TTarFile.CreateFromStream(MS, 'w:gz');
  Info := TTarInfo.Create('g.txt');
  TF.AddBytes(Info, StrBytes('gz'));
  Info.Free;
  TF.Close;
  TF.Free;
  Check((MS.Size >= 3), 'w:gz nonempty golden');
  MS.Position := 0;
  TF := TTarFile.CreateFromStream(MS, 'r');
  CheckStr('gz', BytesStr(TF.ExtractFileBytes('g.txt')),
    'w:gz roundtrip golden');
  TF.Close;
  TF.Free;
  MS.Free;

  { AddFile with directory recursion }
  TmpDir2 := IncludeTrailingPathDelimiter(GetTempDir()) +
    'fpc_tarfilex_tree';
  if DirectoryExists(TmpDir2) then
    DeleteFile(TmpDir2 + '/sub/b.txt');
  ForceDirectories(TmpDir2 + '/sub');
  WriteTextFile(TmpDir2 + '/a.txt', 'AAA');
  WriteTextFile(TmpDir2 + '/sub/b.txt', 'BBB');
  TmpArc := IncludeTrailingPathDelimiter(GetTempDir()) +
    'fpc_tarfilex_test.tar';
  DeleteFile(TmpArc);
  TF := TTarFile.CreateFromFile(TmpArc, 'w');
  TF.AddFile(TmpDir2 + '/a.txt', 'a.txt');
  TF.AddFile(TmpDir2, 'root');
  TF.Close;
  TF.Free;
  TF := TTarFile.CreateFromFile(TmpArc, 'r');
  TF.GetNames(Names);
  Check(Pos('root/', Names[1] + '/') > 0, 'AddFile dir entry golden');
  CheckStr('AAA', BytesStr(TF.ExtractFileBytes('a.txt')),
    'AddFile file golden');
  CheckStr('BBB', BytesStr(TF.ExtractFileBytes('root/sub/b.txt')),
    'AddFile nested golden');
  TF.Close;
  TF.Free;
  DeleteFile(TmpDir2 + '/a.txt');
  DeleteFile(TmpDir2 + '/sub/b.txt');
  RemoveDir(TmpDir2 + '/sub');
  RemoveDir(TmpDir2);
  DeleteFile(TmpArc);

  { errors }
  ResetCatch;
  try
    TF := TTarFile.CreateFromBytes([]);
    TF.Free;
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('empty file', EMsg, 'empty plain msg golden');

  ResetCatch;
  try
    MS := TMemoryStream.Create;
    TF := TTarFile.CreateFromStream(MS, 'r', TFmtUSTAR);
    TF.Free;
    MS.Free;
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Pos('file could not be opened successfully:', EMsg) = 1,
    'empty transparent wrapper golden');
  Check(Pos('- method tar: ReadError(''empty file'')', EMsg) > 0,
    'empty transparent tar line golden');

  Data := StrBytes(RepeatStr('hello world', 100));
  ResetCatch;
  try
    TF := TTarFile.CreateFromBytes(Data);
    TF.Free;
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('invalid header', EMsg, 'not tar msg golden');

  { bad checksum: corrupt a name byte in a valid archive }
  MS := TMemoryStream.Create;
  TF := TTarFile.CreateFromStream(MS, 'w', TFmtUSTAR);
  Info := TTarInfo.Create('hello.txt');
  TF.AddBytes(Info, StrBytes('hello'));
  Info.Free;
  TF.Close;
  TF.Free;
  SetLength(Data, MS.Size);
  MS.Position := 0;
  MS.ReadBuffer(Data[0], MS.Size);
  Data[10] := Byte('Z');
  MS.Free;
  ResetCatch;
  try
    TF := TTarFile.CreateFromBytes(Data);
    TF.Free;
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('bad checksum', EMsg, 'bad checksum msg golden');

  ResetCatch;
  try
    MS := TMemoryStream.Create;
    MS.WriteBuffer(Data[0], 300);
    MS.Position := 0;
    TF := TTarFile.CreateFromStream(MS, 'r:');
    TF.Free;
    MS.Free;
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('truncated header', EMsg, 'truncated msg golden');

  { getmember missing }
  MS := TMemoryStream.Create;
  TF := TTarFile.CreateFromStream(MS, 'w', TFmtUSTAR);
  Info := TTarInfo.Create('hello.txt');
  TF.AddBytes(Info, StrBytes('hello'));
  Info.Free;
  TF.Close;
  TF.Free;
  SetLength(Data, MS.Size);
  MS.Position := 0;
  MS.ReadBuffer(Data[0], MS.Size);
  MS.Free;
  TF := TTarFile.CreateFromBytes(Data);
  ResetCatch;
  try TF.GetMember('nope');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('filename ''nope'' not found', EMsg,
    'getmember missing msg golden');
  TF.Close;
  TF.Free;

  if TestFinish <> 0 then
    Halt(1);
end.
