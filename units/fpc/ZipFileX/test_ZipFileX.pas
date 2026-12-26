program test_ZipFileX;

{ Console test runner for ZipFileX. Expected values/messages
  from real CPython 3.12 zipfile (probed 2026-12-11; the invalid-mode
  message re-checked against 3.12.13 on 2026-12-20).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  Tempfile, SysUtils, Classes, PyTypes, TestKit, Bz2X, ZipFileX, md5, Codecs,
  Lzma, PyErrors, Json, ArgParse, TarFileX, Warnings
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

{$I zipfile_goldens.inc}
{$I zipfile_bz2_goldens.inc}
{$I ../TarFileX/archive_main_goldens.inc}
{$I ../TarFileX/archive_main_test.inc}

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

{ ---- CPython goldens (src/zipfile_goldens.py) ----
  Each case replays a CPython session op by op (TZSession mirrors the
  generator's Session). ZCASE=<n> runs one case; ZDEBUG=1 prints the
  backtrace of every exception an op raises. }

const
  ZNONE = 'N';

function ZHex(const S: string): string;
const
  Digits: array[0..15] of Char = '0123456789abcdef';
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(S) * 2);
  for I := 1 to Length(S) do
  begin
    Result[2 * I - 1] := Digits[Ord(S[I]) shr 4];
    Result[2 * I] := Digits[Ord(S[I]) and 15];
  end;
end;

function ZUnhex(const H: string): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(H) div 2);
  for I := 1 to Length(H) div 2 do
    Result[I] := Chr(StrToInt('$' + Copy(H, 2 * I - 1, 2)));
end;

function ZBlob(const B: string): string;
begin
  if Length(B) <= 64 then
    Result := ZHex(B)
  else
    Result := IntToStr(Length(B)) + ':' + MD5Print(MD5String(B));
end;

function ZSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function ZBytesStr(const B: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(B));
  if Length(B) > 0 then
    Move(B[0], Result[1], Length(B));
end;

function ZStrBytes(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if Length(S) > 0 then
    Move(S[1], Result[0], Length(S));
end;

function ZErrName(E: Exception): string;
begin
  if E is EBadZipFile then Result := 'BadZipFile'
  else if E is ELargeZipFile then Result := 'LargeZipFile'
  else if E is EZipValueError then Result := 'ValueError'
  else if E is EZipRuntimeError then Result := 'RuntimeError'
  else if E is EZipNotImplementedError then Result := 'NotImplementedError'
  else if E is EZipKeyError then Result := 'KeyError'
  else if E is EZipOSError then Result := 'OSError'
  else if E is EZipEOFError then Result := 'EOFError'
  else if E is EZipZlibError then Result := 'error'
  else if E is EZipAttributeError then Result := 'AttributeError'
  else if E is ELzmaError then Result := 'LZMAError'
  else if E is ECodecsUnicodeDecodeError then Result := 'UnicodeDecodeError'
  else Result := E.ClassName;
end;

function ZInfoFields(Z: TZipInfo): string;
begin
  Result := Format('%s %s %d-%d-%d-%d-%d-%d %d %s %s %d %d %d %d %d %d %d %d %d %d %d %d ',
    [Z.Filename, Z.OrigFilename, Z.Year, Z.Month, Z.Day, Z.Hour, Z.Minute,
     Z.Second, Z.CompressType, ZHex(Z.Comment), ZHex(Z.Extra),
     Z.CreateSystem, Z.CreateVersion, Z.ExtractVersion, Z.Reserved,
     Z.FlagBits, Z.Volume, Z.InternalAttr, Int64(Z.ExternalAttr),
     Z.HeaderOffset, Int64(Z.CRC), Z.CompressSize, Z.FileSize]) + Z.Repr;
end;

procedure ZWalk(const Root, Rel: string; var Lines: TStringArray);
var
  SR: TSearchRec;
  P, R: string;
  FS: TFileStream;
  Data: string;
begin
  if FindFirst(IncludeTrailingPathDelimiter(Root + Rel) + '*', faAnyFile or
    faDirectory, SR) = 0 then
  try
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then
        Continue;
      if Rel = '' then
        R := SR.Name
      else
        R := Rel + '/' + SR.Name;
      P := Root + R;
      if (SR.Attr and faDirectory) <> 0 then
      begin
        SetLength(Lines, Length(Lines) + 1);
        Lines[High(Lines)] := 'D ' + R;
        ZWalk(Root, R, Lines);
      end
      else
      begin
        FS := TFileStream.Create(P, fmOpenRead);
        try
          Data := '';
          SetLength(Data, FS.Size);
          if FS.Size > 0 then
            FS.ReadBuffer(Data[1], FS.Size);
        finally
          FS.Free;
        end;
        SetLength(Lines, Length(Lines) + 1);
        Lines[High(Lines)] := 'F ' + R + ' ' + ZBlob(Data);
      end;
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
end;

procedure ZRemoveTree(const Dir: string);
var
  SR: TSearchRec;
  P: string;
begin
  if FindFirst(IncludeTrailingPathDelimiter(Dir) + '*', faAnyFile or
    faDirectory, SR) = 0 then
  try
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then
        Continue;
      P := IncludeTrailingPathDelimiter(Dir) + SR.Name;
      if (SR.Attr and faDirectory) <> 0 then
        ZRemoveTree(P)
      else
        DeleteFile(P);
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
  RemoveDir(Dir);
end;

function ZSorted(const A: TStringArray): TStringArray;
var
  I, J: Integer;
  T: string;
begin
  Result := Copy(A);
  for I := 1 to High(Result) do
  begin
    T := Result[I];
    J := I - 1;
    while (J >= 0) and (Result[J] > T) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := T;
  end;
end;

function ZJoin(const A: TStringArray; Sep: Char): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + A[I];
  end;
end;

type
  { io.BytesIO grows geometrically; TMemoryStream's 4 KiB steps make
    the 65536-entry archives quadratic }
  TZMemStream = class(TMemoryStream)
  protected
    function Realloc(var NewCapacity: PtrInt): Pointer; override;
  public
    { '', 'tellonly' or 'blind': what it can do besides writing }
    Kind: string;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
      override;
  end;

  TZSession = class
    Buf: string;
    { of the streams to come }
    Kind: string;
    MS: TZMemStream;
    ZF: TZipFile;
    EF: TZipExtFile;
    WF: TZipWriteFile;
    destructor Destroy; override;
    procedure DropZip;
    procedure DropWriteHandle;
    function MakeInfo(const F: TStringArray; Base: Integer): TZipInfo;
    function Run(const Op: TStringArray): string;
    function DoOp(const Op: TStringArray): string;
  end;

var
  { how many records Warned has returned }
  WarnedSeen: Integer = 0;

function TZMemStream.Realloc(var NewCapacity: PtrInt): Pointer;
begin
  if (NewCapacity > Capacity) and (NewCapacity < 2 * Capacity) then
    NewCapacity := 2 * Capacity;
  Result := inherited Realloc(NewCapacity);
end;

function TZMemStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  if (Kind = 'blind') or ((Kind = 'tellonly') and
    ((Offset <> 0) or (Origin <> soCurrent))) then
    raise Classes.EStreamError.Create('seek');
  Result := inherited Seek(Offset, Origin);
end;

{ the warnings since the last call }
function Warned: string;
var
  R: Warnings.TWarnRegistry;
  Rec: Warnings.TWarningRecord;
begin
  Result := '';
  R := Warnings.DefaultWarnings;
  while WarnedSeen < R.RecordCount do
  begin
    Rec := R.GetRecord(WarnedSeen);
    Inc(WarnedSeen);
    if Result <> '' then
      Result := Result + #3;
    Result := Result + Rec.CategoryName + ': ' + Rec.Message;
  end;
end;

destructor TZSession.Destroy;
begin
  DropZip;
  inherited Destroy;
end;

procedure TZSession.DropZip;
begin
  FreeAndNil(EF);
  FreeAndNil(WF);
  FreeAndNil(ZF);
  FreeAndNil(MS);
end;

{ the script drops its reference to the previous write handle;
  CPython's refcounting then runs IOBase.__del__, which closes it }
procedure TZSession.DropWriteHandle;
begin
  if WF <> nil then
  begin
    try
      WF.Close;
    except
      on Exception do
        ;
    end;
    FreeAndNil(WF);
  end;
end;

function TZSession.MakeInfo(const F: TStringArray; Base: Integer): TZipInfo;
begin
  Result := TZipInfo.CreateDT(F[Base], StrToInt(F[Base + 1]),
    StrToInt(F[Base + 2]), StrToInt(F[Base + 3]), StrToInt(F[Base + 4]),
    StrToInt(F[Base + 5]), StrToInt(F[Base + 6]));
  Result.CompressType := StrToInt(F[Base + 7]);
  if F[Base + 8] <> ZNONE then
    Result.CompressLevel := StrToInt(F[Base + 8]);
end;

function TZSession.Run(const Op: TStringArray): string;
begin
  try
    Result := DoOp(Op);
  except
    on E: Exception do
    begin
      if GetEnvironmentVariable('ZDEBUG') <> '' then
        DumpExceptionBackTrace(Output);
      Result := 'ERR ' + ZErrName(E) + ' ' + E.Message;
    end;
  end;
end;

function TZSession.DoOp(const Op: TStringArray): string;
var
  K, D, Pwd: string;
  Off, I: Integer;
  Names, Lines: TStringArray;
  Infos: TZipInfoArray;
  ZI: TZipInfo;
  Level: Integer;
  Dir: string;
begin
  K := Op[0];
  Result := 'ok';
  if K = 'load' then
  begin
    Buf := ZUnhex(Op[1]);
    Exit;
  end;
  if K = 'poke' then
  begin
    Off := StrToInt(Op[1]);
    D := ZUnhex(Op[2]);
    if Off < 0 then
      Off := Off + Length(Buf);
    for I := 1 to Length(D) do
      if Off + I <= Length(Buf) then
        Buf[Off + I] := D[I]
      else
        Buf := Buf + D[I];
    Exit;
  end;
  if K = 'cut' then
  begin
    Buf := Copy(Buf, 1, StrToInt(Op[1]));
    Exit;
  end;
  if K = 'prepend' then
  begin
    Buf := ZUnhex(Op[1]) + Buf;
    Exit;
  end;
  if K = 'stream' then
  begin
    Kind := Op[1];
    Exit;
  end;
  if K = 'warned' then
    Exit(Warned);
  if K = 'isz' then
  begin
    DropZip;
    MS := TZMemStream.Create;
    if Buf <> '' then
      MS.WriteBuffer(Buf[1], Length(Buf));
    MS.Position := 0;
    if IsZipFileStream(MS) then
      Result := 'True'
    else
      Result := 'False';
    FreeAndNil(MS);
    Exit;
  end;
  if K = 'zf' then
  begin
    DropZip;
    MS := TZMemStream.Create;
    if Buf <> '' then
      MS.WriteBuffer(Buf[1], Length(Buf));
    MS.Position := 0;
    MS.Kind := Kind;
    if Op[3] = ZNONE then
      Level := ZIP_LEVEL_NONE
    else
      Level := StrToInt(Op[3]);
    if Length(Op[1]) <> 1 then
      ZF := TZipFile.CreateStream(MS, 'q', StrToInt(Op[2]), Op[4] = '1',
        Level, True, '')
    else if Op[5] = ZNONE then
      ZF := TZipFile.CreateStream(MS, Op[1][1], StrToInt(Op[2]),
        Op[4] = '1', Level)
    else
      ZF := TZipFile.CreateStream(MS, Op[1][1], StrToInt(Op[2]),
        Op[4] = '1', Level, True, Op[5]);
    Exit;
  end;
  if ZF = nil then
    Exit('nozf');
  if (Copy(K, 1, 2) = 'ef') and (EF = nil) then
    Exit('noef');
  if (Copy(K, 1, 2) = 'wf') and (WF = nil) then
    Exit('nowf');
  if K = 'close' then
  begin
    ZF.Close;
    MS.Kind := '';
    Buf := '';
    SetLength(Buf, MS.Size);
    if MS.Size > 0 then
    begin
      MS.Position := 0;
      MS.ReadBuffer(Buf[1], MS.Size);
    end;
    Result := ZBlob(Buf);
  end
  else if K = 'names' then
  begin
    ZF.NameList(Names);
    Result := ZJoin(Names, #3);
  end
  else if K = 'infos' then
  begin
    ZF.InfoList(Infos);
    Result := '';
    for I := 0 to High(Infos) do
    begin
      if I > 0 then
        Result := Result + #3;
      Result := Result + ZInfoFields(Infos[I]);
    end;
  end
  else if K = 'getinfo' then
    Result := ZInfoFields(ZF.GetInfo(Op[1]))
  else if K = 'comment' then
    ZF.Comment := ZUnhex(Op[1])
  else if K = 'getcomment' then
    Result := ZHex(ZF.Comment)
  else if K = 'testzip' then
  begin
    Result := ZF.TestZip;
    if Result = '' then
      Result := 'None';
  end
  else if K = 'setpwd' then
    ZF.SetPassword(ZUnhex(Op[1]))
  else if K = 'read' then
    Result := ZBlob(ZBytesStr(ZF.Read(Op[1], ZUnhex(Op[2]))))
  else if K = 'readi' then
  begin
    ZF.InfoList(Infos);
    Result := ZBlob(ZBytesStr(ZF.ReadInfo(Infos[StrToInt(Op[1])],
      ZUnhex(Op[2]))));
  end
  else if K = 'open' then
  begin
    FreeAndNil(EF);
    EF := ZF.Open(Op[1], ZUnhex(Op[2]));
  end
  else if K = 'openi' then
  begin
    FreeAndNil(EF);
    ZF.InfoList(Infos);
    EF := ZF.OpenInfo(Infos[StrToInt(Op[1])], ZUnhex(Op[2]));
  end
  else if K = 'efread' then
    Result := ZBlob(EF.Read(StrToInt(Op[1])))
  else if K = 'efread1' then
    Result := ZBlob(EF.Read1(StrToInt(Op[1])))
  else if K = 'efline' then
    Result := ZBlob(EF.ReadLine(StrToInt(Op[1])))
  else if K = 'efpeek' then
    Result := ZBlob(EF.Peek(StrToInt(Op[1])))
  else if K = 'efseek' then
    Result := IntToStr(EF.Seek(StrToInt(Op[1]), StrToInt(Op[2])))
  else if K = 'eftell' then
    Result := IntToStr(EF.Tell)
  else if K = 'efclose' then
    EF.Close
  else if K = 'openw' then
  begin
    DropWriteHandle;
    WF := ZF.OpenWrite(Op[1], Op[2] = '1');
  end
  else if K = 'openwi' then
  begin
    DropWriteHandle;
    ZI := MakeInfo(Op, 1);
    try
      WF := ZF.OpenWriteInfo(ZI, Op[10] = '1');
    except
      ZI.Free;
      raise;
    end;
  end
  else if K = 'wfwrite' then
    Result := IntToStr(WF.Write(ZUnhex(Op[1])))
  else if K = 'wfclose' then
    WF.Close
  else if K = 'writestri' then
  begin
    ZI := MakeInfo(Op, 1);
    ZI.Comment := ZUnhex(Op[10]);
    ZI.Extra := ZUnhex(Op[11]);
    if Op[13] = ZNONE then I := -1 else I := StrToInt(Op[13]);
    if Op[14] = ZNONE then Level := ZIP_LEVEL_NONE
    else Level := StrToInt(Op[14]);
    try
      ZF.WriteStrInfo(ZI, ZStrBytes(ZUnhex(Op[12])), I, Level);
    except
      if not ZF.Owns(ZI) then
        ZI.Free;
      raise;
    end;
  end
  else if K = 'mkdir' then
    ZF.MkDir(Op[1], StrToInt(Op[2]))
  else if K = 'mkdiri' then
  begin
    ZI := MakeInfo(Op, 1);
    try
      ZF.MkDirInfo(ZI);
    except
      if not ZF.Owns(ZI) then
        ZI.Free;
      raise;
    end;
  end
  else if K = 'bulk' then
  begin
    for I := 0 to StrToInt(Op[1]) - 1 do
    begin
      ZI := TZipInfo.CreateDT(Format('f%.5d', [I]), 2000, 1, 1, 0, 0, 0);
      try
        ZF.WriteStrInfo(ZI, nil);
      except
        if not ZF.Owns(ZI) then
          ZI.Free;
        raise;
      end;
    end;
  end
  else if K = 'extractall' then
  begin
    Dir := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'zfx_' +
      IntToStr(GetProcessID) + '_' + IntToStr(Random(1000000));
    ForceDirectories(Dir);
    try
      ZF.ExtractAll(Dir, ZUnhex(Op[1]));
      Lines := nil;
      ZWalk(IncludeTrailingPathDelimiter(Dir), '', Lines);
      Result := ZJoin(ZSorted(Lines), #3);
    finally
      ZRemoveTree(Dir);
    end;
  end
  else
    raise Exception.Create('unknown op ' + K);
end;

procedure RunGolden(const Name, OpsText, Expected: string);
var
  J: Integer;
  Ops, Exp, Got: TStringArray;
  S: TZSession;
begin
  Ops := ZSplit(OpsText, #2);
  Exp := ZSplit(Expected, #2);
  Got := nil;
  SetLength(Got, Length(Ops));
  Warned;
  S := TZSession.Create;
  try
    for J := 0 to High(Ops) do
      Got[J] := S.Run(ZSplit(Ops[J], #1));
  finally
    S.Free;
  end;
  for J := 0 to High(Ops) do
    if (J > High(Exp)) or (Got[J] <> Exp[J]) then
    begin
      Check(False, Format('%s op %d [%s]: expected [%s], got [%s]',
        [Name, J, Copy(StringReplace(Ops[J], #1, ' ', [rfReplaceAll]), 1, 120),
         Copy(Exp[J], 1, 400), Copy(Got[J], 1, 400)]));
      Break;
    end
    else if J = High(Ops) then
      Check(True, '');
end;

procedure TestGoldens;
var
  C: Integer;
begin
  for C := 0 to ZfGoldenCount - 1 do
  begin
    if (GetEnvironmentVariable('ZCASE') <> '') and
      (IntToStr(C) <> GetEnvironmentVariable('ZCASE')) then
      Continue;
    {$IFNDEF UNIX}
    if ZfGoldenPosixOnly[C] then
      Continue;   { recorded on a POSIX host; see the generator }
    {$ENDIF}
    RunGolden(Format('golden %d', [C]), ZfGoldenOps[C], ZfGoldenExpected[C]);
  end;
  if Bz2X.Bz2Available then
    for C := 0 to ZfBz2GoldenCount - 1 do
    begin
      {$IFNDEF UNIX}
      if ZfBz2GoldenPosixOnly[C] then
        Continue;
      {$ENDIF}
      RunGolden(Format('bz2 golden %d', [C]), ZfBz2GoldenOps[C],
        ZfBz2GoldenExpected[C]);
    end;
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
  Z.Free;   { the ZipFile owns the infos written through it }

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
  { ZipInfo.create_system is 0 when sys.platform == 'win32', else 3 }
  {$IFDEF WINDOWS}
  CheckInt(0, Infos[0].CreateSystem, 'info create_system golden');
  {$ELSE}
  CheckInt(3, Infos[0].CreateSystem, 'info create_system golden');
  {$ENDIF}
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
  CheckStr('ZipFile requires mode ''r'', ''w'', ''x'', or ''a''', EMsg,
    'invalid mode msg golden');

  Warnings.DefaultWarnings.Recording := True;
  Warnings.DefaultWarnings.SimpleFilter(waAlways);
  TestGoldens;

  TestArchiveMain('zip', @ZipFileX.ZipFileCommand);

  if TestFinish <> 0 then
    Halt(1);
end.
