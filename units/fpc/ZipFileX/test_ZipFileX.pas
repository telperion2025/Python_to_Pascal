program test_ZipFileX;

{ Console test runner for ZipFileX. Expected values/messages
  from real CPython 3.12 zipfile (probed 2026-12-11).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, ZipFileX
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
  Z, Z2: TZipFile;
  Info: TZipInfo;
  Infos: TZipInfoArray;
  Names: TStringArray;
  MS: TMemoryStream;
  Data, Out1: TByteArray;
  EMsg: string;
  Caught: Boolean;
  TmpPath, SrcPath: string;
  FS: TFileStream;
  I: Integer;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

procedure WriteTextFile(const Path, Content: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Path, fmCreate);
  try
    if Length(Content) > 0 then
      F.WriteBuffer(Content[1], Length(Content));
  finally
    F.Free;
  end;
end;

begin
  { write + read back over a memory stream }
  MS := TMemoryStream.Create;
  Z := TZipFile.CreateFromStream(MS, 'w', ZIP_DEFLATED);
  Info := TZipInfo.Create('dir/hello.txt');
  Info.Year := 2020;
  Info.Month := 1;
  Info.Day := 2;
  Info.Hour := 3;
  Info.Minute := 4;
  Info.Second := 6;
  Info.CompressType := ZIP_DEFLATED;
  Z.WriteStrInfo(Info, StrBytes('hello world'));
  Z.WriteStr('stored.txt', StrBytes('rawdata'), ZIP_STORED);
  Info := TZipInfo.Create('adir/');
  Z.WriteStrInfo(Info, nil);
  Z.ArchiveComment := 'mycomment';
  Z.Close;
  Z.Free;
  Info.Free;

  MS.Position := 0;
  Z2 := TZipFile.CreateFromStream(MS, 'r');
  Z2.NameList(Names);
  CheckStrArray(['dir/hello.txt', 'stored.txt', 'adir/'], Names,
    'namelist golden');
  Z2.InfoList(Infos);
  CheckInt(8, Infos[0].CompressType, 'info method deflated golden');
  CheckInt(0, Infos[1].CompressType, 'info method stored golden');
  CheckInt(11, Integer(Infos[0].FileSize), 'info size golden');
  Check((Infos[0].Year = 2020) and (Infos[0].Month = 1) and
    (Infos[0].Day = 2) and (Infos[0].Hour = 3) and
    (Infos[0].Minute = 4) and (Infos[0].Second = 6),
    'info datetime golden');
  CheckInt(3, Infos[0].CreateSystem, 'info create_system golden');
  CheckStr('hello world', BytesStr(Z2.ReadBytes('dir/hello.txt')),
    'read deflated golden');
  CheckStr('rawdata', BytesStr(Z2.ReadBytes('stored.txt')),
    'read stored golden');
  CheckStr('mycomment', Z2.ArchiveComment, 'comment golden');
  CheckStr('', Z2.TestZip, 'testzip ok golden');

  ResetCatch;
  try Z2.ReadBytes('nope');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('There is no item named ''nope'' in the archive', EMsg,
    'read missing msg golden');
  ResetCatch;
  try Z2.GetInfo('nope');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('There is no item named ''nope'' in the archive', EMsg,
    'getinfo missing msg golden');
  Z2.Close;
  ResetCatch;
  try Z2.ReadBytes('stored.txt');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Attempt to use ZIP archive that was already closed', EMsg,
    'read closed msg golden');
  ResetCatch;
  try Z2.WriteStr('a', StrBytes('b'));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Attempt to write to ZIP archive that was already closed',
    EMsg, 'write closed msg golden');
  Z2.Free;
  MS.Free;

  { not a zip }
  Data := StrBytes('hello');
  Z2 := nil;
  ResetCatch;
  try
    Z2 := TZipFile.CreateFromBytes(Data);
    Z2.Free;
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EBadZipFile:File is not a zip file', EMsg,
    'not zip msg golden');

  { CRC corruption on a stored entry }
  MS := TMemoryStream.Create;
  Z := TZipFile.CreateFromStream(MS, 'w', ZIP_STORED);
  Z.WriteStr('a.txt', StrBytes('hello world'));
  Z.Close;
  Z.Free;
  SetLength(Data, MS.Size);
  MS.Position := 0;
  MS.ReadBuffer(Data[0], MS.Size);
  { corrupt first data byte: local header 30 + name 5 = offset 35 }
  Data[35] := Data[35] xor $FF;
  Z2 := TZipFile.CreateFromBytes(Data);
  ResetCatch;
  try Out1 := Z2.ReadBytes('a.txt');
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EBadZipFile:Bad CRC-32 for file ''a.txt''', EMsg,
    'bad crc msg golden');
  CheckStr('a.txt', Z2.TestZip, 'testzip bad name golden');
  Z2.Free;
  MS.Free;

  { central name differs from local header }
  MS := TMemoryStream.Create;
  Z := TZipFile.CreateFromStream(MS, 'w', ZIP_STORED);
  Z.WriteStr('a.txt', StrBytes('hello'));
  Z.Close;
  Z.Free;
  SetLength(Data, MS.Size);
  MS.Position := 0;
  MS.ReadBuffer(Data[0], MS.Size);
  { find PK0102 and change first name byte }
  for I := 0 to Length(Data) - 4 do
    if (Data[I] = $50) and (Data[I + 1] = $4B) and
      (Data[I + 2] = $01) and (Data[I + 3] = $02) then
    begin
      Data[I + 46] := Byte('X');
      Break;
    end;
  Z2 := TZipFile.CreateFromBytes(Data);
  ResetCatch;
  try Out1 := Z2.ReadBytes('X.txt');
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Pos('File name in directory ''X.txt'' and header', EMsg) > 0,
    'name differ msg golden');
  Z2.Free;
  MS.Free;

  { unsupported compression method (crafted) }
  MS := TMemoryStream.Create;
  Z := TZipFile.CreateFromStream(MS, 'w', ZIP_STORED);
  Z.WriteStr('a.txt', StrBytes('hello'));
  Z.Close;
  Z.Free;
  SetLength(Data, MS.Size);
  MS.Position := 0;
  MS.ReadBuffer(Data[0], MS.Size);
  Data[8] := 99;
  Data[9] := 0;
  for I := 0 to Length(Data) - 4 do
    if (Data[I] = $50) and (Data[I + 1] = $4B) and
      (Data[I + 2] = $01) and (Data[I + 3] = $02) then
    begin
      Data[I + 10] := 99;
      Data[I + 11] := 0;
      Break;
    end;
  Z2 := TZipFile.CreateFromBytes(Data);
  ResetCatch;
  try Out1 := Z2.ReadBytes('a.txt');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('That compression method is not supported', EMsg,
    'unsupported method msg golden');
  Z2.Free;
  MS.Free;

  { file modes: x / r-missing / append }
  TmpPath := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_zipfilex_test.zip';
  DeleteFile(TmpPath);
  ResetCatch;
  try
    Z := TZipFile.CreateFromFile(TmpPath, 'r');
    Z.Free;
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Pos('[Errno 2] No such file or directory:', EMsg) = 1,
    'missing file msg golden');

  Z := TZipFile.CreateFromFile(TmpPath, 'w');
  Z.WriteStr('one', StrBytes('1'));
  Z.Close;
  Z.Free;
  ResetCatch;
  try
    Z := TZipFile.CreateFromFile(TmpPath, 'x');
    Z.Free;
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Pos('[Errno 17] File exists:', EMsg) = 1,
    'mode x exists msg golden');

  Z := TZipFile.CreateFromFile(TmpPath, 'a');
  Z.WriteStr('two', StrBytes('2'));
  Z.Close;
  Z.Free;
  Z := TZipFile.CreateFromFile(TmpPath, 'r');
  Z.NameList(Names);
  CheckStrArray(['one', 'two'], Names, 'append mode golden');
  Z.Close;
  Z.Free;

  { WriteFile }
  SrcPath := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_zipfilex_src.txt';
  WriteTextFile(SrcPath, 'file-content');
  {$IFDEF UNIX}
  BaseUnix.FpChmod(PChar(SrcPath), $1A0);
  {$ENDIF}
  TmpPath := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_zipfilex_write.zip';
  DeleteFile(TmpPath);
  Z := TZipFile.CreateFromFile(TmpPath, 'w', ZIP_DEFLATED);
  Z.WriteFile(SrcPath, 'docs/readme.txt');
  Z.Close;
  Z.Free;
  Z := TZipFile.CreateFromFile(TmpPath, 'r');
  CheckStr('file-content', BytesStr(Z.ReadBytes('docs/readme.txt')),
    'WriteFile content golden');
  {$IFDEF UNIX}
  Info := Z.GetInfo('docs/readme.txt');
  CheckInt($1A0, Integer((Info.ExternalAttr shr 16) and $1FF),
    'WriteFile mode attr golden');
  {$ENDIF}
  Z.Close;
  Z.Free;
  DeleteFile(SrcPath);
  DeleteFile(TmpPath);

  { invalid mode }
  ResetCatch;
  try
    Z := TZipFile.CreateFromFile(TmpPath, 'q');
    Z.Free;
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Mode should be ''r'', ''w'', ''x'', or ''a''', EMsg,
    'invalid mode msg golden');

  if TestFinish <> 0 then
    Halt(1);
end.
