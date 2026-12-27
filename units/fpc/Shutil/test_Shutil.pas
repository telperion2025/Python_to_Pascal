program test_Shutil;

{ Console test runner for Shutil. Error-message expected values
  from real CPython 3.12 shutil output probed 2026-12-11;
  filesystem effects are property checks in a scratch tree.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF LINUX} OsPosix, {$ENDIF}
  SysUtils, Classes, StrUtils, PyTypes, PyErrors, TestKit, PathLib, Os,
  Shutil, md5, OsPath, TarFileX, ZipFileX, Bz2X
  {$IFDEF UNIX}, BaseUnix, Unix{$ENDIF};

{$IFDEF UNIX}
{$I shutil_goldens.inc}
{$I shutil_bz2_goldens.inc}
{$ENDIF}

{ ---- CPython goldens (src/shutil_goldens.py) ----
  Each case replays a CPython session op by op in /tmp/shgold (POSIX
  hosts). SCASE=<n> runs one case; SDEBUG=1 prints the backtrace of
  every exception an op raises. }

{$IFDEF UNIX}
const
  SNONE = #6;
  SROOT = '/tmp/shgold';

function c_setenv(Name, Value: PChar; Overwrite: LongInt): LongInt; cdecl;
  external 'c' name 'setenv';
function c_unsetenv(Name: PChar): LongInt; cdecl;
  external 'c' name 'unsetenv';
procedure c_tzset; cdecl; external 'c' name 'tzset';
function c_lutimes(Path: PChar; Times: Pointer): LongInt; cdecl;
  external 'c' name 'lutimes';
function c_isatty(Fd: LongInt): LongInt; cdecl; external 'c' name 'isatty';

function SHex(const S: string): string;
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

function SHexDecode(const H: string): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(H) div 2);
  for I := 1 to Length(H) div 2 do
    Result[I] := Chr(StrToInt('$' + System.Copy(H, 2 * I - 1, 2)));
end;

function SUnpack(const S: string): string;
var
  P, N, I: Integer;
  Seed: string;
begin
  if (S <> '') and (S[1] = 'R') then
  begin
    P := Pos(':', S);
    N := StrToInt(System.Copy(S, 2, P - 2));
    Seed := SHexDecode(System.Copy(S, P + 1, MaxInt));
    Result := '';
    SetLength(Result, N);
    for I := 1 to N do
      Result[I] := Seed[(I - 1) mod Length(Seed) + 1];
  end
  else
    Result := SHexDecode(S);
end;

function SBlob(const B: string): string;
begin
  if Length(B) <= 32 then
    Result := SHex(B)
  else
    Result := IntToStr(Length(B)) + ':' + MD5Print(MD5String(B));
end;

function SSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := System.Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function SJoin(const A: TStringArray; Sep: Char): string;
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

function SSorted(const A: TStringArray): TStringArray;
var
  I, J: Integer;
  T: string;
begin
  Result := System.Copy(A);
  for I := 1 to High(Result) do
  begin
    T := Result[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(Result[J], T) > 0) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := T;
  end;
end;

procedure SAppend(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

function SOct(V: LongInt): string;
begin
  Result := '';
  repeat
    Result := Chr(Ord('0') + (V and 7)) + Result;
    V := V shr 3;
  until V = 0;
end;

function STm(T: Int64): string;
begin
  if T < 1500000000 then
    Result := IntToStr(T)
  else
    Result := 'now';
end;

function SErr(E: Exception): string;
var
  Items: TStringArray;
  I: Integer;
  One: TShutilErrorItems;
begin
  if (E is EShutilError) and EShutilError(E).IsList then
  begin
    Items := nil;
    for I := 0 to High(EShutilError(E).Items) do
    begin
      One := nil;
      SetLength(One, 1);
      One[0] := EShutilError(E).Items[I];
      { repr(x): the list repr without its brackets }
      SAppend(Items, System.Copy(ShutilErrorItemsRepr(One), 2,
        Length(ShutilErrorItemsRepr(One)) - 2));
    end;
    Result := 'ERR Error ' + SJoin(SSorted(Items), #3);
  end
  else
    Result := 'ERR ' + ShutilExcName(E) + ' ' + E.Message;
end;

function SReadFile(const P: string): string;
var
  FS: TFileStream;
begin
  Result := '';
  FS := TFileStream.Create(P, fmOpenRead);
  try
    SetLength(Result, FS.Size);
    if FS.Size > 0 then
      FS.ReadBuffer(Result[1], FS.Size);
  finally
    FS.Free;
  end;
end;

function SDirNames(const Dir: string): TStringArray;
var
  D: pDir;
  E: pDirent;
  N: string;
begin
  Result := nil;
  D := fpOpenDir(Dir);
  if D = nil then
    Exit;
  try
    repeat
      E := fpReadDir(D^);
      if E = nil then
        Break;
      N := StrPas(PChar(@E^.d_name[0]));
      if (N <> '.') and (N <> '..') then
        SAppend(Result, N);
    until False;
  finally
    fpCloseDir(D^);
  end;
end;

procedure SListAll(const Dir: string; var Acc: TStringArray);
var
  N, P: string;
  St: BaseUnix.Stat;
begin
  for N in SDirNames(Dir) do
  begin
    P := Dir + '/' + N;
    SAppend(Acc, P);
    if (fpLstat(P, St) = 0) and fpS_ISDIR(St.st_mode) then
      SListAll(P, Acc);
  end;
end;

function SWalk(const Top: string): string;
var
  Paths, Lines: TStringArray;
  P, Rel: string;
  St: BaseUnix.Stat;
  M: LongInt;
begin
  if fpLstat(Top, St) <> 0 then
    Exit('missing');
  if not fpS_ISDIR(St.st_mode) then
    Exit('notdir');
  Paths := nil;
  SListAll(Top, Paths);
  Paths := SSorted(Paths);
  Lines := nil;
  for P in Paths do
  begin
    if fpLstat(P, St) <> 0 then
      Continue;
    Rel := System.Copy(P, Length(Top) + 2, MaxInt);
    M := St.st_mode;
    if fpS_ISLNK(M) then
      SAppend(Lines, 'l ' + Rel + ' -> ' + fpReadLink(P) + ' ' +
        STm(St.st_mtime))
    else if fpS_ISDIR(M) then
      SAppend(Lines, 'd ' + Rel + ' ' + SOct(M and &7777) + ' ' +
        STm(St.st_mtime))
    else if fpS_ISREG(M) then
      SAppend(Lines, 'f ' + Rel + ' ' + SOct(M and &7777) + ' ' +
        IntToStr(St.st_nlink) + ' ' + SBlob(SReadFile(P)) + ' ' +
        STm(St.st_mtime))
    else if fpS_ISFIFO(M) then
      SAppend(Lines, 'p ' + Rel + ' ' + SOct(M and &7777) + ' ' +
        STm(St.st_mtime))
    else
      SAppend(Lines, '? ' + Rel);
  end;
  Result := SJoin(Lines, #3);
end;

procedure SRemoveTree(const P: string);
var
  St: BaseUnix.Stat;
  N: string;
begin
  if fpLstat(P, St) <> 0 then
    Exit;
  if fpS_ISDIR(St.st_mode) then
  begin
    fpChmod(P, &700);
    for N in SDirNames(P) do
      SRemoveTree(P + '/' + N);
    fpRmdir(P);
  end
  else
    fpUnlink(P);
end;

procedure SSetTime(const P: string; T: Int64);
var
  TV: array[0..1] of TTimeVal;
begin
  TV[0].tv_sec := T;
  TV[0].tv_usec := 0;
  TV[1] := TV[0];
  c_lutimes(PChar(P), @TV[0]);
end;

function SRelRoot(const P: string): string;
begin
  Result := PosixPathLib.RelPath(P, SROOT);
end;

function SPyBool(B: Boolean): string;
begin
  if B then Result := 'True' else Result := 'False';
end;

function SArgsText(const A: TShutilArgs; const Filter: string;
  HasFilter: Boolean): string;
var
  Keys, Vals, Parts: TStringArray;
  I, J: Integer;
  K, V: string;
begin
  Keys := nil;
  Vals := nil;
  for I := 0 to High(A) do
  begin
    J := 0;
    while (J <= High(Keys)) and (Keys[J] <> A[I].Name) do
      Inc(J);
    if A[I].IsNone then V := 'None' else V := A[I].Value;
    if J > High(Keys) then
    begin
      SAppend(Keys, A[I].Name);
      SAppend(Vals, V);
    end
    else
      Vals[J] := V;
  end;
  if HasFilter then
  begin
    SAppend(Keys, 'filter');
    SAppend(Vals, Filter);
  end;
  { sorted by key }
  for I := 1 to High(Keys) do
  begin
    K := Keys[I];
    V := Vals[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(Keys[J], K) > 0) do
    begin
      Keys[J + 1] := Keys[J];
      Vals[J + 1] := Vals[J];
      Dec(J);
    end;
    Keys[J + 1] := K;
    Vals[J + 1] := V;
  end;
  Parts := nil;
  for I := 0 to High(Keys) do
    SAppend(Parts, Keys[I] + '=' + Vals[I]);
  Result := SJoin(Parts, ',');
end;

function SFakeArchiver(const BaseName, BaseDir: string;
  const Kw: TShutilArchiveKw): string;
var
  Own, Grp, Root, Extras: string;
  I: Integer;
  E: TShutilArgs;
begin
  if Kw.HasOwner then Own := Kw.Owner else Own := 'None';
  if Kw.HasGroup then Grp := Kw.Group else Grp := 'None';
  if Kw.HasRootDir then Root := Kw.RootDir else Root := SNONE;
  E := nil;
  for I := 0 to High(Kw.Extra) do
    if (Kw.Extra[I].Name <> 'dry_run') and (Kw.Extra[I].Name <> 'logger')
      and (Kw.Extra[I].Name <> 'owner') and (Kw.Extra[I].Name <> 'group')
      and (Kw.Extra[I].Name <> 'root_dir') then
    begin
      SetLength(E, Length(E) + 1);
      E[High(E)] := Kw.Extra[I];
    end;
  Extras := SArgsText(E, '', False);
  Result := BaseName + '|' + BaseDir + '|' + SRelRoot(GetCurrentDir) + '|' +
    SPyBool(Kw.DryRun) + '|' + Own + '|' + Grp + '|' + Root + '|' + Extras;
end;

procedure SFakeUnpacker(const Filename, ExtractDir: string;
  const Extra: TShutilArgs; const Filter: string; HasFilter: Boolean);
begin
  raise EShutilReadError.Create('fake|' + Filename + '|' +
    SRelRoot(ExtractDir) + '|' + SArgsText(Extra, Filter, HasFilter));
end;

function SCustomCopy(const Src, Dst: string; FollowSymlinks: Boolean): string;
begin
  Result := CopyFile(Src, Dst);
end;

function SCopyFn(const Name: string): TShutilCopyFunc;
begin
  if Name = 'copy' then
    Result := @Shutil.Copy
  else if Name = 'copy2' then
    Result := @Copy2
  else
    Result := @SCustomCopy;
end;

function SParseArgs(const S: string): TShutilArgs;
var
  KV: string;
  P: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  for KV in SSplit(S, #4) do
  begin
    SetLength(Result, Length(Result) + 1);
    P := Pos('=', KV);
    Result[High(Result)].Name := System.Copy(KV, 1, P - 1);
    Result[High(Result)].Value := System.Copy(KV, P + 1, MaxInt);
    Result[High(Result)].IsNone := Result[High(Result)].Value = SNONE;
    if Result[High(Result)].IsNone then
      Result[High(Result)].Value := '';
  end;
end;

function SOwner(const S: string): TShutilOwner;
begin
  if S = SNONE then
    Result := OwnerNone
  else if System.Copy(S, 1, 2) = 'i:' then
    Result := OwnerId(StrToInt64(System.Copy(S, 3, MaxInt)))
  else
    Result := OwnerName(System.Copy(S, 3, MaxInt));
end;

function SFormatsRepr(const F: TShutilFormatInfos; WithExts: Boolean): string;
var
  I, J: Integer;
  E: string;
begin
  Result := '[';
  for I := 0 to High(F) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + ShutilPyRepr(F[I].Name) + ', ';
    if WithExts then
    begin
      E := '[';
      for J := 0 to High(F[I].Extensions) do
      begin
        if J > 0 then
          E := E + ', ';
        E := E + ShutilPyRepr(F[I].Extensions[J]);
      end;
      Result := Result + E + '], ';
    end;
    Result := Result + ShutilPyRepr(F[I].Description) + ')';
  end;
  Result := Result + ']';
end;

function SArcList(const Path, Owners: string): string;
var
  Lines: TStringArray;
  Z: TZipFile;
  Infos: TZipInfoArray;
  T: TTarFile;
  Members: TTarInfoArray;
  I: Integer;
  S, Me: string;
begin
  Lines := nil;
  Me := PosixPathLib.BaseName(Path);
  if AnsiEndsStr('.zip', Path) then
  begin
    Z := TZipFile.Create(Path);
    try
      Z.InfoList(Infos);
      for I := 0 to High(Infos) do
      begin
        if AnsiEndsStr(Me, Infos[I].Filename) then
          Continue;
        if Infos[I].Year >= 2017 then
          S := 'now'
        else
          S := Format('%d-%d-%d-%d-%d-%d', [Infos[I].Year, Infos[I].Month,
            Infos[I].Day, Infos[I].Hour, Infos[I].Minute, Infos[I].Second]);
        SAppend(Lines, Format('%s %s %d %s %d %s',
          [Infos[I].Filename, S, Infos[I].CompressType,
          SOct(LongInt(Infos[I].ExternalAttr shr 16)), Infos[I].FileSize,
          LowerCase(IntToHex(Int64(Infos[I].CRC), 8))]));
      end;
      Z.Close;
    finally
      Z.Free;
    end;
    Exit(SJoin(SSorted(Lines), #3));
  end;
  T := TTarFile.Open(Path);
  try
    Members := T.GetMembers;
    for I := 0 to High(Members) do
    begin
      if AnsiEndsStr(Me, Members[I].Name) then
        Continue;
      S := Members[I].Name + ' ' + Members[I].TypeFlag + ' ' +
        SOct(LongInt(Members[I].Mode)) + ' ' + IntToStr(Members[I].Size) +
        ' ' + STm(Members[I].Mtime) + ' ' + Members[I].LinkName;
      if Pos('u', Owners) > 0 then
        S := S + ' ' + IntToStr(Members[I].Uid) + ' ' + Members[I].Uname;
      if Pos('g', Owners) > 0 then
        S := S + ' ' + IntToStr(Members[I].Gid) + ' ' + Members[I].Gname;
      SAppend(Lines, S);
    end;
    T.Close;
  finally
    T.Free;
  end;
  Result := SJoin(Lines, #3);
end;

type
  TSSession = class
    Calls: TStringArray;
    procedure OnExc(const FuncName, Path: string; E: Exception);
    function Run(const Op: TStringArray): string;
    function DoOp(const Op: TStringArray): string;
  end;

procedure TSSession.OnExc(const FuncName, Path: string; E: Exception);
begin
  SAppend(Calls, FuncName + '|' + Path + '|' + SErr(E));
end;

function TSSession.Run(const Op: TStringArray): string;
begin
  try
    Result := DoOp(Op);
  except
    on E: Exception do
    begin
      if GetEnvironmentVariable('SDEBUG') <> '' then
        DumpExceptionBackTrace(Output);
      Result := SErr(E);
    end;
  end;
end;

procedure SSetEnv(const Name, Value: string);
begin
  if Value = SNONE then
    c_unsetenv(PChar(Name))
  else
    c_setenv(PChar(Name), PChar(Value), 1);
end;

function SArchExt(const Fmt: string): string;
begin
  if Fmt = 'zip' then Result := '.zip'
  else if Fmt = 'tar' then Result := '.tar'
  else if Fmt = 'gztar' then Result := '.tar.gz'
  else if Fmt = 'bztar' then Result := '.tar.bz2'
  else if Fmt = 'xztar' then Result := '.tar.xz'
  else Result := '';
end;

function TSSession.DoOp(const Op: TStringArray): string;
var
  K, R, Data: string;
  A: TStringArray;
  FS: TFileStream;
  Src, Dst: TStringStream;
  Ign: TShutilIgnore;
  Mode: LongInt;
  TS: TTerminalSize;
  U: TDiskUsage;
  OnE: TShutilOnExc;
begin
  K := Op[0];
  A := System.Copy(Op, 1, MaxInt);
  if K = 'reset' then
  begin
    fpChdir('/');
    SRemoveTree(SROOT);
    fpMkdir(SROOT, &777);
    fpChdir(SROOT);
    Exit('ok');
  end;
  if K = 'mkfile' then
  begin
    FS := TFileStream.Create(A[0], fmCreate);
    try
      Data := SUnpack(A[1]);
      if Data <> '' then
        FS.WriteBuffer(Data[1], Length(Data));
    finally
      FS.Free;
    end;
    fpChmod(A[0], StrToInt('&' + A[2]));
    SSetTime(A[0], StrToInt64(A[3]));
    Exit('ok');
  end;
  if K = 'mkdir' then
  begin
    fpMkdir(A[0], &777);
    fpChmod(A[0], StrToInt('&' + A[1]));
    Exit('ok');
  end;
  if K = 'mklink' then
  begin
    fpSymlink(PChar(A[1]), PChar(A[0]));
    Exit('ok');
  end;
  if K = 'mkhard' then
  begin
    fpLink(A[1], A[0]);
    Exit('ok');
  end;
  if K = 'mkfifo' then
  begin
    fpMkfifo(A[0], &666);
    fpChmod(A[0], StrToInt('&' + A[1]));
    Exit('ok');
  end;
  if K = 'settime' then
  begin
    SSetTime(A[0], StrToInt64(A[1]));
    Exit('ok');
  end;
  if K = 'walk' then
    Exit(SWalk(A[0]));
  if K = 'copyfileobj' then
  begin
    Src := TStringStream.Create(SUnpack(A[0]));
    Dst := TStringStream.Create('');
    try
      CopyFileObj(Src, Dst, StrToInt64(A[1]));
      Result := SBlob(Dst.DataString);
    finally
      Src.Free;
      Dst.Free;
    end;
    Exit;
  end;
  if K = 'copyfile' then
    Exit(CopyFile(A[0], A[1], A[2] = '1'));
  if K = 'copymode' then
  begin
    CopyMode(A[0], A[1], A[2] = '1');
    Exit('ok');
  end;
  if K = 'copystat' then
  begin
    CopyStat(A[0], A[1], A[2] = '1');
    Exit('ok');
  end;
  if K = 'copy' then
    Exit(Shutil.Copy(A[0], A[1], A[2] = '1'));
  if K = 'copy2' then
    Exit(Copy2(A[0], A[1], A[2] = '1'));
  if K = 'copytree' then
  begin
    Ign := nil;
    if A[3] <> SNONE then
      Ign := IgnorePatterns(SSplit(A[3], #3));
    try
      Result := CopyTreeEx(A[0], A[1], A[2] = '1', Ign, SCopyFn(A[4]),
        A[5] = '1', A[6] = '1');
    finally
      Ign.Free;
    end;
    Exit;
  end;
  if K = 'rmtree' then
  begin
    Calls := nil;
    if A[2] = 'record' then
      OnE := @OnExc
    else
      OnE := nil;
    RmTreeEx(A[0], A[1] = '1', OnE);
    R := SJoin(SSorted(Calls), #3);
    if Calls <> nil then
      R := 'ok' + #3 + R
    else
      R := 'ok';
    Exit(R);
  end;
  if K = 'move' then
  begin
    R := Shutil.Move(A[0], A[1], SCopyFn(A[2]));
    if R = '' then R := 'None';
    Exit(R);
  end;
  if K = 'mkarch' then
  begin
    try
      R := MakeArchive(A[0], A[1], A[2], A[2] <> SNONE, A[3], A[3] <> SNONE,
        A[4] = '1', A[5], A[5] <> SNONE, A[6], A[6] <> SNONE);
    except
      { as the generator does: a partial archive's members depend on the
        host's directory order, so drop it }
      R := SArchExt(A[1]);
      if (R <> '') and FileExists(A[0] + R) then
        DeleteFile(A[0] + R);
      raise;
    end;
    if PosixPathLib.IsAbs(R) then
      R := '<abs>' + SRelRoot(R);
    Exit(R);
  end;
  if K = 'arclist' then
    Exit(SArcList(A[0], A[1]));
  if K = 'unpack' then
  begin
    if A[2] = SNONE then R := '' else R := A[2];
    UnpackArchive(A[0], A[1], A[1] <> SNONE, R, A[3], A[3] <> SNONE);
    Exit('ok');
  end;
  if K = 'formats' then
    Exit(SFormatsRepr(GetArchiveFormats, False));
  if K = 'uformats' then
    Exit(SFormatsRepr(GetUnpackFormats, True));
  if K = 'regarch' then
  begin
    RegisterArchiveFormat(A[0], @SFakeArchiver, SParseArgs(A[1]), A[2]);
    Exit('ok');
  end;
  if K = 'unregarch' then
  begin
    UnregisterArchiveFormat(A[0]);
    Exit('ok');
  end;
  if K = 'regunpack' then
  begin
    RegisterUnpackFormat(A[0], SSplit(A[1], #3), @SFakeUnpacker,
      SParseArgs(A[2]), A[3]);
    Exit('ok');
  end;
  if K = 'unregunpack' then
  begin
    UnregisterUnpackFormat(A[0]);
    Exit('ok');
  end;
  if K = 'chown' then
  begin
    Chown(A[0], SOwner(A[1]), SOwner(A[2]));
    Exit('ok');
  end;
  if K = 'termsize' then
  begin
    SSetEnv('COLUMNS', A[0]);
    SSetEnv('LINES', A[1]);
    try
      TS := GetTerminalSize(StrToInt(A[2]), StrToInt(A[3]));
    finally
      c_unsetenv('COLUMNS');
      c_unsetenv('LINES');
    end;
    Exit(IntToStr(TS.Columns) + 'x' + IntToStr(TS.Lines));
  end;
  if K = 'which' then
  begin
    Mode := StrToInt(A[1]);
    R := WhichEx(A[0], Mode, A[2], A[2] <> SNONE);
    if R = '' then R := 'None';
    Exit(R);
  end;
  if K = 'diskusage' then
  begin
    U := DiskUsage(A[0]);
    if (U.Total >= U.Used) and (U.Used >= 0) and (U.Free >= 0) then
      Exit('ok');
    Exit('bad');
  end;
  raise Exception.Create('unknown op ' + K);
end;

procedure RunGolden(const Name, OpsText, Expected: string; Tty: Boolean);
var
  J: Integer;
  Ops, Exp, Got: TStringArray;
  S: TSSession;
begin
  Ops := SSplit(OpsText, #2);
  Exp := SSplit(Expected, #2);
  Got := nil;
  SetLength(Got, Length(Ops));
  S := TSSession.Create;
  try
    for J := 0 to High(Ops) do
      Got[J] := S.Run(SSplit(Ops[J], #1));
  finally
    S.Free;
  end;
  { a fresh registry for the next case, as importlib.reload does }
  ResetShutilRegistries;
  for J := 0 to High(Ops) do
    if (J > High(Exp)) or ((Got[J] <> Exp[J]) and not (Tty and
      (System.Copy(Ops[J], 1, 8) = 'termsize'))) then
    begin
      Check(False, Format('%s op %d [%s]: expected [%s], got [%s]',
        [Name, J, System.Copy(StringReplace(Ops[J], #1, ' ', [rfReplaceAll]),
        1, 160), System.Copy(Exp[J], 1, 700), System.Copy(Got[J], 1, 700)]));
      Break;
    end
    else if J = High(Ops) then
      Check(True, '');
end;

{ The result of case C: with libbz2 some cases come out differently }
function ExpectedResult(C: Integer): string;
var
  I: Integer;
begin
  Result := ShGoldenExpected[C];
  if Bz2X.Bz2Available then
    for I := 0 to ShBz2ChangedCount - 1 do
      if ShBz2ChangedCase[I] = C then
        Exit(ShBz2ChangedExpected[I]);
end;

procedure TestGoldens;
var
  C: Integer;
  Cwd: string;
  Tty: Boolean;
begin
  fpUmask(&022);
  c_setenv('TZ', 'UTC', 1);
  c_tzset;
  c_unsetenv('COLUMNS');
  c_unsetenv('LINES');
  Tty := c_isatty(1) <> 0;
  Cwd := GetCurrentDir;
  for C := 0 to ShGoldenCount - 1 do
  begin
    if (GetEnvironmentVariable('SCASE') <> '') and
      (IntToStr(C) <> GetEnvironmentVariable('SCASE')) then
      Continue;
    RunGolden(Format('golden %d', [C]), ShGoldenOps[C], ExpectedResult(C),
      Tty);
  end;
  if Bz2X.Bz2Available then
    for C := 0 to ShBz2GoldenCount - 1 do
      RunGolden(Format('bz2 golden %d', [C]), ShBz2GoldenOps[C],
        ShBz2GoldenExpected[C], Tty);
  fpChdir(Cwd);
  SRemoveTree(SROOT);
end;
{$ENDIF}


var
  Scratch, SrcDir, SrcFile, DstFile, SubDir: string;
  EMsg, EClass: string;
  Caught: Boolean;
  DU: TDiskUsage;
  {$IFDEF UNIX}
  St: BaseUnix.Stat;
  U: utimbuf;
  {$ENDIF}

procedure ResetCatch;
begin
  EMsg := '';
  EClass := '';
  Caught := False;
end;

procedure WriteScratch(const Name, Content: string);
var
  F: TextFile;
begin
  AssignFile(F, Scratch + '/' + Name);
  Rewrite(F);
  Write(F, Content);
  CloseFile(F);
end;

type
  TLogged = class
    Text: string;
    procedure Add(Debug: Boolean; const Line: string);
  end;

procedure TLogged.Add(Debug: Boolean; const Line: string);
begin
  if Debug then
    Text := Text + 'debug '
  else
    Text := Text + 'info ';
  Text := Text + StringReplace(Line, '\', '/', [rfReplaceAll]) + '|';
end;

function NoArchive(const BaseName, BaseDir: string;
  const Kw: TShutilArchiveKw): string;
begin
  Result := BaseDir;
end;

{ the logger of make_archive; the texts are what CPython 3.12.13 gives }
procedure TestLogger;
var
  Log: TLogged;
  Home: string;

  procedure Archive(const Name, Format: string; HasRoot: Boolean;
    const Root: string; HasBase, DryRun: Boolean; const Expected: string);
  begin
    Log.Text := '';
    Shutil.MakeArchive(Name, Format, Root, HasRoot, 'src', HasBase, DryRun,
      '', False, '', False, @Log.Add);
    CheckStr(Expected, Log.Text, 'make_archive logs ' + Format);
  end;

begin
  Home := GetCurrentDir;
  CreateDir(Scratch + '/log');
  ChDir(Scratch + '/log');
  CreateDir('src');
  CreateDir('src/sub');
  WriteScratch('log/src/one.txt', '1');
  WriteScratch('log/src/sub/two.txt', '2');
  Log := TLogged.Create;
  Archive('out/z', 'zip', True, '.', True, False, 'info creating out|' +
    'info creating ''out/z.zip'' and adding ''src'' to it|' +
    'info adding ''src''|info adding ''src/sub''|' +
    'info adding ''src/one.txt''|info adding ''src/sub/two.txt''|');
  Archive('out2/t', 'tar', False, '', True, False,
    'info creating out2|info Creating tar archive|');
  Archive('out3/t', 'gztar', True, 'src', False, True,
    'info creating out3|info Creating tar archive|');
  Shutil.RegisterArchiveFormat('own', @NoArchive, nil);
  Archive('q', 'own', True, 'src', False, False,
    'debug changing into ''src''|debug changing back to ''' +
    StringReplace(GetCurrentDir, '\', '/', [rfReplaceAll]) + '''|');
  Shutil.UnregisterArchiveFormat('own');
  Log.Free;
  ChDir(Home);
end;

{ links, on Windows as elsewhere }
procedure TestLinks;
var
  Dir: string;
begin
  Dir := Scratch + '/linked';
  CreateDir(Dir);
  WriteScratch('linked/file.txt', 'text');
  try
    Os.OsSymlink('file.txt', Dir + '/link');
    Os.OsSymlink('gone', Dir + '/dangling');
  except
    on E: EPyOSError do
    begin
      { ERROR_PRIVILEGE_NOT_HELD }
      if E.WinError <> 1314 then
        raise;
      WriteLn('note: this user may not make links; checks skipped');
      Exit;
    end;
  end;
  Shutil.CopyTreeEx(Dir, Scratch + '/linked2', True, nil, @Shutil.Copy2, False,
    False);
  CheckStr('file.txt', Os.OsReadlink(Scratch + '/linked2/link'),
    'copytree copies a link');
  CheckStr('gone', Os.OsReadlink(Scratch + '/linked2/dangling'),
    'copytree copies a link to nothing');
  Shutil.CopyFile(Dir + '/link', Scratch + '/linked2/again', False);
  CheckStr('file.txt', Os.OsReadlink(Scratch + '/linked2/again'),
    'copyfile copies a link');
  { rmtree does not enter links to directories }
  Os.OsSymlink(ExpandFileName(Dir), Scratch + '/linked2/dir', True);
  Shutil.RmTree(Scratch + '/linked2');
  Check(FileExists(Dir + '/file.txt') and
    not DirectoryExists(Scratch + '/linked2'), 'rmtree and links');
end;

function ReadScratch(const Name: string): string;
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.LoadFromFile(Scratch + '/' + Name);
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

{$IFDEF LINUX}
{ copystat and copy2 take the extended attributes along; the answers are
  those of CPython 3.12.13 }
procedure TestXattrs;
var
  Dir: string;
  Target: array[0..15] of Char;

  procedure Make(const Name: string);
  begin
    FileClose(FileCreate(Dir + Name));
  end;

  procedure Put(const Name, Attribute, Value: string);
  begin
    OsPosix.SetXattr(Dir + Name, Attribute, SysUtils.BytesOf(Value));
  end;

  { the attributes that a user may set, in order }
  function Shown(const Name: string): string;
  var
    List: TStringList;
    Attribute, Text: string;
    Value: TBytes;
  begin
    List := TStringList.Create;
    try
      for Attribute in OsPosix.ListXattr(Dir + Name, False) do
        if Pos('user.', Attribute) = 1 then
        begin
          Value := OsPosix.GetXattr(Dir + Name, Attribute, False);
          SetString(Text, PAnsiChar(Value), Length(Value));
          List.Add(Attribute + '=' + Text);
        end;
      List.Sort;
      List.LineBreak := ' ';
      Result := Trim(List.Text);
    finally
      List.Free;
    end;
  end;

begin
  Dir := Scratch + '/xattr/';
  ForceDirectories(Dir);
  Make('a');
  try
    Put('a', 'user.one', '1');
  except
    on E: EPyOSError do
      { this disk has no such attributes, so there is nothing to test }
      Exit;
  end;
  Put('a', 'user.empty', '');
  Make('b');
  Put('b', 'user.one', 'old');
  Put('b', 'user.own', 'o');
  Shutil.CopyStat(Dir + 'a', Dir + 'b');
  CheckStr('user.empty= user.one=1 user.own=o', Shown('b'),
    'copystat of attributes');
  Shutil.Copy2(Dir + 'a', Dir + 'c');
  CheckStr('user.empty= user.one=1', Shown('c'), 'copy2 of attributes');
  Shutil.Copy(Dir + 'a', Dir + 'd');
  CheckStr('', Shown('d'), 'copy leaves the attributes');
  FpSymlink('a', PChar(Dir + 'link'));
  Shutil.Copy2(Dir + 'link', Dir + 'e');
  CheckStr('user.empty= user.one=1', Shown('e'), 'copy2 through a link');
  Shutil.Copy2(Dir + 'link', Dir + 'f', False);
  Check(FpReadlink(PChar(Dir + 'f'), @Target, SizeOf(Target)) = 1,
    'copy2 of a link itself');
  FpChmod(Dir + 'a', &444);
  Shutil.Copy2(Dir + 'a', Dir + 'g');
  CheckStr('user.empty= user.one=1', Shown('g'),
    'copy2 of a file that is only for reading');
end;
{$ENDIF}

function IgnoreLogs(const Dir: string;
  const Names: TStringArray): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Names) do
    if (Length(Names[I]) >= 4) and
      (System.Copy(Names[I], Length(Names[I]) - 3, 4) = '.log') then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Names[I];
    end;
end;

{ repr() of a path as CPython prints it in OSError messages. }
function R(const Path: string): string;
begin
  Result := '''' + StringReplace(Path, '\', '\\', [rfReplaceAll]) + '''';
end;

{ Expected message prefixes per platform. On Windows they were taken from
  CPython 3.12.10 running the same calls on a GitHub Windows runner:
  copyfile goes through open() (C-runtime errno), copytree/rmtree through
  os.scandir/os.makedirs (Win32 errors), disk_usage through
  nt._getdiskusage (no filename). }
const
{$IFDEF WINDOWS}
  MsgCopyToDir = '[Errno 13] Permission denied: ';
  MsgTreeExists = '[WinError 183] Cannot create a file when that file ' +
    'already exists: ';
  MsgNotADir = '[WinError 267] The directory name is invalid: ';
  MsgRmMissing = '[WinError 3] The system cannot find the path specified: ';
{$ELSE}
  MsgCopyToDir = '[Errno 21] Is a directory: ';
  MsgTreeExists = '[Errno 17] File exists: ';
  MsgNotADir = '[Errno 20] Not a directory: ';
  MsgRmMissing = '[Errno 2] No such file or directory: ';
{$ENDIF}
  MsgNoEnt = '[Errno 2] No such file or directory: ';

begin
  {$IFDEF UNIX}
  TestGoldens;
  {$ENDIF}
  Scratch := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_shutil_test';
  if DirectoryExists(Scratch) then
    RmTree(Scratch, True);
  ForceDirectories(Scratch + '/src/sub');

  WriteScratch('src/a.txt', 'AAA');
  WriteScratch('src/sub/b.txt', 'BBB');
  WriteScratch('src/skip.log', 'LOG');
  SrcDir := Scratch + '/src';
  SrcFile := Scratch + '/src/a.txt';
  SubDir := Scratch + '/src/sub';

  { copyfile: content + into new name }
  CopyFile(SrcFile, Scratch + '/copy.txt');
  CheckStr('AAA', Trim(ReadScratch('copy.txt')), 'copyfile content golden');

  { copyfile onto a directory: IsADirectoryError [Errno 21] }
  ResetCatch;
  try
    CopyFile(SrcFile, Scratch);
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
      EClass := E.ClassName;
    end;
  end;
  Check(Caught, 'copyfile to dir raises golden');
  CheckStr(MsgCopyToDir + R(Scratch), EMsg, 'copyfile to dir msg golden');

  { copy into an existing directory keeps the basename }
  ForceDirectories(Scratch + '/destdir');
  Copy(SrcFile, Scratch + '/destdir');
  CheckStr('AAA', Trim(ReadScratch('destdir/a.txt')),
    'copy to dir golden');

  { same file }
  ResetCatch;
  try
    CopyFile(SrcFile, SrcFile);
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
      EClass := E.ClassName;
    end;
  end;
  Check(Caught and (EClass = 'ESameFileError'), 'samefile raises golden');
  CheckStr(R(SrcFile) + ' and ' + R(SrcFile) + ' are the same file', EMsg,
    'samefile msg golden');

  { missing source }
  ResetCatch;
  try
    CopyFile(Scratch + '/missing.txt', Scratch + '/out.txt');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'copyfile missing raises golden');
  CheckStr(MsgNoEnt + R(Scratch + '/missing.txt'), EMsg,
    'copyfile missing msg golden');

  { missing destination directory }
  ResetCatch;
  try
    CopyFile(SrcFile, Scratch + '/no_dir/out.txt');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'copyfile dst-missing-dir raises golden');
  CheckStr(MsgNoEnt + R(Scratch + '/no_dir/out.txt'), EMsg,
    'copyfile dst-missing-dir msg golden');

  {$IFNDEF WINDOWS}
  { copymode + copy2 mtime preservation }
  BaseUnix.FpChmod(PChar(SrcFile), $1A0); { 0600 }
  Copy(SrcFile, Scratch + '/mode_copy.txt');
  BaseUnix.FpStat(Scratch + '/mode_copy.txt', St);
  CheckInt($1A0, Integer(St.st_mode and $1FF), 'copymode golden');
  U.actime := 1000000000;
  U.modtime := 1000000000;
  BaseUnix.FpUtime(PChar(SrcFile), @U);
  Copy2(SrcFile, Scratch + '/copy2.txt');
  BaseUnix.FpStat(Scratch + '/copy2.txt', St);
  CheckInt64(1000000000, Int64(St.st_mtime), 'copy2 mtime golden');
  {$ENDIF}

  { copytree: nested content, exists error, not-a-dir error }
  CopyTree(SrcDir, Scratch + '/tree_copy');
  CheckStr('BBB', Trim(ReadScratch('tree_copy/sub/b.txt')),
    'copytree nested golden');
  ResetCatch;
  try
    CopyTree(SrcDir, Scratch + '/tree_copy');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'copytree exists raises golden');
  CheckStr(MsgTreeExists + R(Scratch + '/tree_copy'), EMsg,
    'copytree exists msg golden');
  ResetCatch;
  try
    CopyTree(SrcFile, Scratch + '/tree_from_file');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  CheckStr(MsgNotADir + R(SrcFile), EMsg, 'copytree not-a-dir msg golden');

  { copytree with ignore callable }
  CopyTreeIgnore(SrcDir, Scratch + '/tree_ign', False,
    @IgnoreLogs, False);
  Check(not FileExists(Scratch + '/tree_ign/skip.log'),
    'copytree ignore golden');
  Check(FileExists(Scratch + '/tree_ign/a.txt'),
    'copytree ignore keeps others golden');

  {$IFNDEF WINDOWS}
  { copytree symlinks=True preserves the link }
  Check(BaseUnix.FpSymlink(PChar(SrcFile),
    PChar(Scratch + '/src/link_a.txt')) = 0, 'symlink setup golden');
  CopyTree(SrcDir, Scratch + '/tree_links', True, False);
  Check(PathIsSymlink(PathCreate(Scratch + '/tree_links/link_a.txt')),
    'copytree symlink preserved golden');
  CheckStr('AAA', Trim(ReadScratch('tree_links/link_a.txt')),
    'copytree symlink content golden');
  {$ENDIF}

  { rmtree errors }
  ResetCatch;
  try
    RmTree(SrcFile);
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  CheckStr(MsgNotADir + R(SrcFile), EMsg, 'rmtree file msg golden');
  ResetCatch;
  try
    RmTree(Scratch + '/no_such_dir');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  CheckStr(MsgRmMissing + R(Scratch + '/no_such_dir'), EMsg,
    'rmtree missing msg golden');
  ResetCatch;
  try
    RmTree(Scratch + '/no_such_dir', True);
  except
    on E: Exception do
      Caught := True;
  end;
  Check(not Caught, 'rmtree missing ignore_errors golden');

  {$IFNDEF WINDOWS}
  ResetCatch;
  try
    RmTree(Scratch + '/src/link_a.txt');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  CheckStr(Format('[Errno None] None: ''%s''',
    [Scratch + '/src/link_a.txt']), EMsg, 'rmtree symlink msg golden');
  {$ENDIF}

  {$IFNDEF WINDOWS}
  { rmtree a whole tree incl. dangling symlink (tree_links is created by
    the symlink section above, which needs POSIX symlinks) }
  RmTree(Scratch + '/tree_links', False);
  Check(not DirectoryExists(Scratch + '/tree_links'),
    'rmtree tree golden');
  {$ENDIF}

  { move to a new name and into a directory }
  Move(Scratch + '/copy.txt', Scratch + '/moved.txt');
  Check(FileExists(Scratch + '/moved.txt') and
    not FileExists(Scratch + '/copy.txt'), 'move rename golden');
  Move(Scratch + '/moved.txt', Scratch + '/destdir');
  Check(FileExists(Scratch + '/destdir/moved.txt'), 'move into dir golden');

  { which }
  Check(Which('sh') <> '', 'which sh found golden');
  CheckStr('', Which('no_such_cmd_xyz_123'), 'which missing golden');
  {$IFNDEF WINDOWS}
  WriteScratch('tool.sh', '#!/bin/sh' + Chr(10));
  BaseUnix.FpChmod(PChar(Scratch + '/tool.sh'), $1ED); { 0755 }
  CheckStr(Scratch + '/tool.sh', Which(Scratch + '/tool.sh'),
    'which explicit exec golden');
  BaseUnix.FpChmod(PChar(Scratch + '/tool.sh'), $1A4); { 0644 }
  CheckStr('', Which(Scratch + '/tool.sh'),
    'which nonexec golden');
  {$ENDIF}

  { disk_usage properties }
  DU := DiskUsage(Scratch);
  Check(DU.Total > 0, 'disk total positive golden');
  Check((DU.Used >= 0) and (DU.Used <= DU.Total),
    'disk used bounds golden');
  Check((DU.Free >= 0) and (DU.Free <= DU.Total),
    'disk free bounds golden');
  ResetCatch;
  try
    DU := DiskUsage(Scratch + '/no_such_dir');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'disk missing raises golden');
  {$IFDEF WINDOWS}
  CheckStr('[WinError 3] The system cannot find the path specified', EMsg,
    'disk missing msg golden');
  {$ELSE}
  CheckStr(MsgNoEnt + R(Scratch + '/no_such_dir'), EMsg,
    'disk missing msg golden');
  {$ENDIF}

  { SameFile }
  Check(SameFile(SrcFile, SrcFile), 'samefile self golden');
  Check(not SameFile(SrcFile, Scratch + '/copy2.txt'),
    'samefile different golden');
  Check(not SameFile(SrcFile, Scratch + '/missing.txt'),
    'samefile missing golden');

  {$IFDEF LINUX}
  TestXattrs;
  {$ENDIF}
  TestLinks;
  TestLogger;

  RmTree(Scratch, False);
  Check(not DirectoryExists(Scratch), 'cleanup golden');

  if TestFinish <> 0 then
    Halt(1);
end.
