program test_TarFileX;

{ Console test runner for TarFileX. Expected values from real
  CPython 3.12 tarfile (probed 2026-12-11). Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  Tempfile, SysUtils, Classes, PyTypes, TestKit, Bz2X, TarFileX, md5, Json,
  PyErrors, Codecs, ArgParse, ZipFileX, Warnings, ContextLib
  {$IFDEF UNIX}, BaseUnix, Unix{$ENDIF};

{$I tarfile_goldens.inc}
{$I tarfile_bz2_goldens.inc}
{$I archive_main_goldens.inc}
{$I archive_main_test.inc}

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

{ ---- CPython goldens (src/tarfile_goldens.py) ----
  Each case replays a CPython session op by op (TTSession mirrors the
  generator's Session). TCASE=<n> runs one case; TDEBUG=1 prints the
  backtrace of every exception an op raises. }

const
  TNONE = #6;
  TROOT = '/tmp/tfgold';
  TDEST = TROOT + '/dest';
  TSRC = TROOT + '/src';

{$IFDEF UNIX}
function c_setenv(Name, Value: PChar; Overwrite: LongInt): LongInt; cdecl;
  external 'c' name 'setenv';
procedure c_tzset; cdecl; external 'c' name 'tzset';
{$ENDIF}

function THex(const S: string): string;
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

function THexDecode(const H: string): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(H) div 2);
  for I := 1 to Length(H) div 2 do
    Result[I] := Chr(StrToInt('$' + Copy(H, 2 * I - 1, 2)));
end;

function TSplit(const S: string; Sep: Char): TStringArray;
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

function TJoin(const A: TStringArray; Sep: Char): string;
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

{ inverse of the generator's pack() }
function TUnpack(const S: string): string;
var
  P, N, I: Integer;
  Seed: string;
  Toks: TStringArray;
begin
  Result := '';
  if (S <> '') and (S[1] = 'R') then
  begin
    P := Pos(':', S);
    N := StrToInt(Copy(S, 2, P - 2));
    Seed := THexDecode(Copy(S, P + 1, MaxInt));
    SetLength(Result, N);
    for I := 1 to N do
      Result[I] := Seed[(I - 1) mod Length(Seed) + 1];
    Exit;
  end;
  Toks := TSplit(S, '.');
  for I := 0 to High(Toks) do
    if (Toks[I] <> '') and (Toks[I][1] = 'z') then
      Result := Result + StringOfChar(#0, StrToInt(Copy(Toks[I], 2,
        MaxInt)))
    else
      Result := Result + THexDecode(Toks[I]);
end;

function TBlob(const B: string): string;
begin
  if Length(B) <= 64 then
    Result := THex(B)
  else
    Result := IntToStr(Length(B)) + ':' + MD5Print(MD5String(B));
end;

function TB(V: Boolean): Char;
begin
  if V then Result := '1' else Result := '0';
end;

function TOptInt(Has: Boolean; V: Int64): string;
begin
  if Has then Result := IntToStr(V) else Result := TNONE;
end;

function TFields(Ti: TTarInfo): string;
var
  Sp, Pax, Mt: string;
  I: Integer;
begin
  if Ti = nil then
    Exit('None');
  if not Ti.HasSparse then
    Sp := TNONE
  else
  begin
    Sp := '';
    for I := 0 to High(Ti.Sparse) do
    begin
      if I > 0 then
        Sp := Sp + ';';
      Sp := Sp + IntToStr(Ti.Sparse[I].Offset) + ',' +
        IntToStr(Ti.Sparse[I].Size);
    end;
  end;
  Pax := '';
  for I := 0 to Ti.PaxHeaders.Count - 1 do
  begin
    if I > 0 then
      Pax := Pax + #4;
    Pax := Pax + Ti.PaxHeaders.Keys[I] + '=' + Ti.PaxHeaders.Values[I];
  end;
  if Ti.MtimeNum.Kind = tnNone then
    Mt := TNONE
  else
    Mt := TarNumRepr(Ti.MtimeNum);
  Result := Ti.Name + #5 + TOptInt(Ti.HasMode, Ti.Mode) + #5 +
    TOptInt(Ti.HasUid, Ti.Uid) + #5 + TOptInt(Ti.HasGid, Ti.Gid) + #5 +
    IntToStr(Ti.Size) + #5 + Mt + #5 + IntToStr(Ti.Chksum) + #5 +
    THex(Ti.TypeFlag) + #5 + Ti.LinkName + #5;
  if Ti.HasUname then Result := Result + Ti.Uname else Result := Result + TNONE;
  Result := Result + #5;
  if Ti.HasGname then Result := Result + Ti.Gname else Result := Result + TNONE;
  Result := Result + #5 + IntToStr(Ti.DevMajor) + #5 +
    IntToStr(Ti.DevMinor) + #5 + IntToStr(Ti.Offset) + #5 +
    IntToStr(Ti.OffsetData) + #5 + Sp + #5 + Pax + #5 +
    TB(Ti.IsReg) + TB(Ti.IsDir) + TB(Ti.IsSym) + TB(Ti.IsLnk) +
    TB(Ti.IsChr) + TB(Ti.IsBlk) + TB(Ti.IsFifo) + TB(Ti.IsDev) +
    TB(Ti.IsSparse);
end;

function TNormGz(const B: string): string;
begin
  Result := B;
  if (Length(B) >= 8) and (Copy(B, 1, 3) = #$1f#$8b#$08) then
  begin
    UniqueString(Result);
    FillChar(Result[5], 4, 0);
  end;
end;

function TIsFloatText(const S: string): Boolean;
begin
  Result := ((Pos('.', S) > 0) or (Pos('e', S) > 0) or (Pos('n', S) > 0))
    and (Copy(S, 1, 3) <> '-0x');
end;

function TMakeInfo(const F: TStringArray; B: Integer): TTarInfo;
var
  I: Integer;
  KV: string;
  P: Integer;
begin
  Result := TTarInfo.Create(F[B]);
  try
    Result.HasMode := F[B + 1] <> TNONE;
    if Result.HasMode then Result.Mode := StrToInt64(F[B + 1]) else Result.Mode := 0;
    Result.HasUid := F[B + 2] <> TNONE;
    if Result.HasUid then Result.Uid := StrToInt64(F[B + 2]) else Result.Uid := 0;
    Result.HasGid := F[B + 3] <> TNONE;
    if Result.HasGid then Result.Gid := StrToInt64(F[B + 3]) else Result.Gid := 0;
    Result.Size := StrToInt64(F[B + 4]);
    if F[B + 5] = TNONE then
      Result.SetMtimeNone
    else if TIsFloatText(F[B + 5]) then
      Result.SetMtimeFloat(PythonFloatParse(F[B + 5]))
    else
      Result.Mtime := StrToInt64(F[B + 5]);
    Result.TypeFlag := TUnpack(F[B + 6]);
    Result.LinkName := F[B + 7];
    Result.HasUname := F[B + 8] <> TNONE;
    if Result.HasUname then Result.Uname := F[B + 8] else Result.Uname := '';
    Result.HasGname := F[B + 9] <> TNONE;
    if Result.HasGname then Result.Gname := F[B + 9] else Result.Gname := '';
    Result.DevMajor := StrToInt64(F[B + 10]);
    Result.DevMinor := StrToInt64(F[B + 11]);
    Result.PaxHeaders.Clear;
    if F[B + 12] <> '' then
      for KV in TSplit(F[B + 12], #4) do
      begin
        P := Pos('=', KV);
        if P = 0 then
          Result.PaxHeaders.Put(KV, '')
        else
          Result.PaxHeaders.Put(Copy(KV, 1, P - 1), Copy(KV, P + 1, MaxInt));
      end;
    I := 0;
    if I <> 0 then ;
  except
    Result.Free;
    raise;
  end;
end;

function TParsePax(const S: string): TTarPaxDict;
var
  KV: string;
  P: Integer;
begin
  Result := TTarPaxDict.Create;
  if S <> '' then
    for KV in TSplit(S, #4) do
    begin
      P := Pos('=', KV);
      if P = 0 then
        Result.Put(KV, '')
      else
        Result.Put(Copy(KV, 1, P - 1), Copy(KV, P + 1, MaxInt));
    end;
end;

function TNormalizeOwner(Ti: TTarInfo): TTarInfo;
begin
  Ti.Uid := 0;
  Ti.HasUid := True;
  Ti.Gid := 0;
  Ti.HasGid := True;
  Ti.Uname := 'u';
  Ti.HasUname := True;
  Ti.Gname := 'g';
  Ti.HasGname := True;
  Result := Ti;
end;

function OctStrTrim(V: LongInt): string;
begin
  Result := '';
  repeat
    Result := Chr(Ord('0') + (V and 7)) + Result;
    V := V shr 3;
  until V = 0;
end;

{$IFDEF UNIX}
function TDirEntries(const Dir: string): TStringArray;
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
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := N;
      end;
    until False;
  finally
    fpCloseDir(D^);
  end;
end;

procedure TRemoveTree(const P: string);
var
  St: Stat;
  N: string;
begin
  if fpLstat(P, St) <> 0 then
    Exit;
  if fpS_ISDIR(St.st_mode) then
  begin
    fpChmod(P, &700);
    for N in TDirEntries(P) do
      TRemoveTree(P + '/' + N);
    fpRmdir(P);
  end
  else
    fpUnlink(P);
end;

procedure TListAll(const Dir: string; var Acc: TStringArray);
var
  St: Stat;
  P, N: string;
begin
  for N in TDirEntries(Dir) do
  begin
    P := Dir + '/' + N;
    SetLength(Acc, Length(Acc) + 1);
    Acc[High(Acc)] := P;
    if (fpLstat(P, St) = 0) and fpS_ISDIR(St.st_mode) then
      TListAll(P, Acc);
  end;
end;

function TReadFile(const P: string): string;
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

function TWalk(const Dest: string): string;
var
  Paths, Lines: TStringArray;
  I, J: Integer;
  T, Rel, MtS: string;
  St: Stat;
  M: LongInt;
begin
  Paths := nil;
  Lines := nil;
  if DirectoryExists(Dest) then
    TListAll(Dest, Paths);
  for I := 1 to High(Paths) do
  begin
    T := Paths[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(Paths[J], T) > 0) do
    begin
      Paths[J + 1] := Paths[J];
      Dec(J);
    end;
    Paths[J + 1] := T;
  end;
  for I := 0 to High(Paths) do
  begin
    if fpLstat(Paths[I], St) <> 0 then
      Continue;
    Rel := Copy(Paths[I], Length(Dest) + 2, MaxInt);
    M := St.st_mode;
    SetLength(Lines, Length(Lines) + 1);
    if fpS_ISLNK(M) then
      Lines[High(Lines)] := 'l ' + Rel + ' -> ' + fpReadLink(Paths[I])
    else if fpS_ISDIR(M) then
    begin
      if St.st_mtime < 1500000000 then
        MtS := IntToStr(St.st_mtime)
      else
        MtS := 'now';
      Lines[High(Lines)] := 'd ' + Rel + ' ' + OctStrTrim(M and &7777) +
        ' ' + MtS;
    end
    else if fpS_ISREG(M) then
    begin
      if St.st_mtime < 1500000000 then
        MtS := IntToStr(St.st_mtime)
      else
        MtS := 'now';
      Lines[High(Lines)] := 'f ' + Rel + ' ' + OctStrTrim(M and &7777) + ' ' +
        IntToStr(St.st_nlink) + ' ' + TBlob(TReadFile(Paths[I])) + ' ' + MtS;
    end
    else if fpS_ISFIFO(M) then
      Lines[High(Lines)] := 'p ' + Rel + ' ' + OctStrTrim(M and &7777)
    else
      Lines[High(Lines)] := '? ' + Rel;
  end;
  Result := TJoin(Lines, #3);
end;

function TOct(const S: string): LongInt;
begin
  Result := StrToInt('&' + S);
end;

function c_lutimes(Path: PChar; Times: Pointer): LongInt; cdecl;
  external 'c' name 'lutimes';

{ os.utime(p, (t, t), follow_symlinks=False) }
procedure TSetTime(const P: string; T: Int64);
var
  TV: array[0..1] of TTimeVal;
begin
  TV[0].tv_sec := T;
  TV[0].tv_usec := 0;
  TV[1] := TV[0];
  c_lutimes(PChar(P), @TV[0]);
end;
{$ENDIF}

var
  TDbgText: string;

procedure TDbgSink(const Msg: string);
begin
  TDbgText := TDbgText + Msg + #10;
end;

type
  { io.BytesIO grows geometrically and zero-fills a gap a seek past the
    end leaves; TMemoryStream steps by 4 KiB }
  TTMemStream = class(TMemoryStream)
  protected
    function Realloc(var NewCapacity: PtrInt): Pointer; override;
  public
    function Write(const Buffer; Count: LongInt): LongInt; override;
  end;

  TTSession = class
    Buf: string;
    MS: TTMemStream;
    TF: TTarFile;
    EF: TTarExFile;
    Dead: array of TTarFile;
    DeadMS: array of TStream;
    destructor Destroy; override;
    function Run(const Op: TStringArray): string;
    function DoOp(const Op: TStringArray): string;
    function StreamBytes: string;
  end;

function TTMemStream.Realloc(var NewCapacity: PtrInt): Pointer;
begin
  if (NewCapacity > Capacity) and (NewCapacity < 2 * Capacity) then
    NewCapacity := 2 * Capacity;
  Result := inherited Realloc(NewCapacity);
end;

function TTMemStream.Write(const Buffer; Count: LongInt): LongInt;
var
  OldSize, P: Int64;
begin
  OldSize := Size;
  P := Position;
  Result := inherited Write(Buffer, Count);
  if P > OldSize then
    FillChar((PByte(Memory) + OldSize)^, P - OldSize, 0);
end;

destructor TTSession.Destroy;
var
  I: Integer;
begin
  FreeAndNil(EF);
  FreeAndNil(TF);
  for I := High(Dead) downto 0 do
    Dead[I].Free;
  for I := High(DeadMS) downto 0 do
    DeadMS[I].Free;
  MS.Free;
  inherited Destroy;
end;

function TTSession.StreamBytes: string;
begin
  Result := '';
  SetLength(Result, MS.Size);
  if MS.Size > 0 then
    Move(MS.Memory^, Result[1], MS.Size);
end;

function TTSession.Run(const Op: TStringArray): string;
begin
  TDbgText := '';
  try
    Result := DoOp(Op);
  except
    on E: Exception do
    begin
      if GetEnvironmentVariable('TDEBUG') <> '' then
        DumpExceptionBackTrace(Output);
      Result := 'ERR ' + TarExcName(E) + ' ' + E.Message;
    end;
  end;
  if TDbgText <> '' then
    Result := Result + #7 + TDbgText;
end;

function OptI(const S: string): Integer;
begin
  if S = TNONE then Result := -1 else Result := StrToInt(S);
end;

function TTSession.DoOp(const Op: TStringArray): string;
var
  K, S: string;
  A: TStringArray;
  I, Off: Integer;
  Data: string;
  Info, R: TTarInfo;
  Pax: TTarPaxDict;
  NewMS: TTMemStream;
  TmpMS: TMemoryStream;
  Members: TTarInfoArray;
  Names: TStringArray;
  St: TTarIterState;
  Enc, Filt: string;
  {$IFDEF UNIX}
  P: string;
  FS: TFileStream;
  {$ENDIF}
begin
  K := Op[0];
  A := Copy(Op, 1, MaxInt);
  if K = 'clear' then
  begin
    Buf := '';
    Exit('ok');
  end;
  if K = 'load' then
  begin
    Buf := TUnpack(A[0]);
    Exit('ok');
  end;
  if K = 'poke' then
  begin
    Off := StrToInt(A[0]);
    Data := TUnpack(A[1]);
    if Off < 0 then
      Off := Off + Length(Buf);
    if Off > Length(Buf) then
      Off := Length(Buf);
    UniqueString(Buf);
    if Off + Length(Data) > Length(Buf) then
      SetLength(Buf, Off + Length(Data));
    if Length(Data) > 0 then
      Move(Data[1], Buf[Off + 1], Length(Data));
    Exit('ok');
  end;
  if K = 'cut' then
  begin
    Buf := Copy(Buf, 1, StrToInt(A[0]));
    Exit('ok');
  end;
  if K = 'app' then
  begin
    Buf := Buf + TUnpack(A[0]);
    Exit('ok');
  end;
  if K = 'istar' then
  begin
    TmpMS := TMemoryStream.Create;
    try
      if Buf <> '' then
        TmpMS.WriteBuffer(Buf[1], Length(Buf));
      TmpMS.Position := 0;
      if IsTarFile(TmpMS) then Result := 'True' else Result := 'False';
    finally
      TmpMS.Free;
    end;
    Exit;
  end;
  if K = 'frombuf' then
  begin
    R := TTarInfo.FromBuf(TUnpack(A[0]), A[1], A[2]);
    try
      Result := TFields(R);
    finally
      R.Free;
    end;
    Exit;
  end;
  if K = 'tobuf' then
  begin
    Info := TMakeInfo(A, 0);
    try
      Result := TBlob(Info.ToBuf(StrToInt(A[13]), A[14], A[15]));
    finally
      Info.Free;
    end;
    Exit;
  end;
  if K = 'filter' then
  begin
    Info := TMakeInfo(A, 1);
    R := nil;
    try
      if A[0] = 'data' then
        R := DataFilter(Info, TDEST)
      else if A[0] = 'tar' then
        R := TarFilter(Info, TDEST)
      else
        R := FullyTrustedFilter(Info, TDEST);
      Result := TFields(R);
    finally
      if R <> Info then
        R.Free;
      Info.Free;
    end;
    Exit;
  end;
  if K = 'open0' then
  begin
    if TF <> nil then
    begin
      SetLength(Dead, Length(Dead) + 1);
      Dead[High(Dead)] := TF;
      TF := nil;
    end;
    TF := TTarFile.Open('', A[0]);
    Exit('ok');
  end;
  if K = 'open' then
  begin
    NewMS := TTMemStream.Create;
    if Buf <> '' then
      NewMS.WriteBuffer(Buf[1], Length(Buf));
    NewMS.Position := 0;
    FreeAndNil(EF);
    if TF <> nil then
    begin
      SetLength(Dead, Length(Dead) + 1);
      Dead[High(Dead)] := TF;
      TF := nil;
    end;
    if MS <> nil then
    begin
      SetLength(DeadMS, Length(DeadMS) + 1);
      DeadMS[High(DeadMS)] := MS;
    end;
    MS := NewMS;
    if A[2] = TNONE then Enc := '' else Enc := A[2];
    if A[5] = TNONE then Pax := nil else Pax := TParsePax(A[5]);
    try
      if A[9] = TNONE then I := RECORDSIZE else I := StrToInt(A[9]);
      TF := TTarFile.Open('', A[0], MS, I, OptI(A[1]), Enc, A[3], Pax,
        OptI(A[4]), OptI(A[8]), OptI(A[6]), OptI(A[7]), -1, OptI(A[10]));
    finally
      Pax.Free;
    end;
    Exit('ok');
  end;
  {$IFDEF UNIX}
  if K = 'rmdest' then
  begin
    TRemoveTree(TROOT);
    fpMkdir(TROOT, &777);
    fpMkdir(TDEST, &777);
    fpMkdir(TSRC, &777);
    Exit('ok');
  end;
  if K = 'walk' then
    Exit(TWalk(TDEST));
  if K = 'mkfile' then
  begin
    P := TSRC + '/' + A[0];
    FS := TFileStream.Create(P, fmCreate);
    try
      Data := TUnpack(A[1]);
      if Data <> '' then
        FS.WriteBuffer(Data[1], Length(Data));
    finally
      FS.Free;
    end;
    fpChmod(P, TOct(A[2]));
    TSetTime(P, StrToInt64(A[3]));
    Exit('ok');
  end;
  if K = 'mkdir' then
  begin
    P := TSRC + '/' + A[0];
    fpMkdir(P, &777);
    fpChmod(P, TOct(A[1]));
    Exit('ok');
  end;
  if K = 'mklink' then
  begin
    fpSymlink(PChar(A[1]), PChar(TSRC + '/' + A[0]));
    Exit('ok');
  end;
  if K = 'mkhard' then
  begin
    fpLink(TSRC + '/' + A[1], TSRC + '/' + A[0]);
    Exit('ok');
  end;
  if K = 'mkfifo' then
  begin
    P := TSRC + '/' + A[0];
    fpMkfifo(P, &666);
    fpChmod(P, TOct(A[1]));
    TSetTime(P, StrToInt64(A[2]));
    Exit('ok');
  end;
  if K = 'settime' then
  begin
    TSetTime(TSRC + '/' + A[0], StrToInt64(A[1]));
    Exit('ok');
  end;
  {$ENDIF}
  if TF = nil then
    Exit('notf');
  if K = 'close' then
  begin
    TF.Close;
    Buf := TNormGz(StreamBytes);
    if GetEnvironmentVariable('TDUMP') <> '' then
      with TFileStream.Create(GetEnvironmentVariable('TDUMP'), fmCreate) do
      try
        if Buf <> '' then
          WriteBuffer(Buf[1], Length(Buf));
      finally
        Free;
      end;
    Exit(TBlob(Buf));
  end;
  if K = 'abandon' then
  begin
    TF.Abandon;
    Buf := TNormGz(StreamBytes);
    Exit(TBlob(Buf));
  end;
  if K = 'names' then
  begin
    Names := TF.GetNames;
    Exit(TJoin(Names, #3));
  end;
  if K = 'members' then
  begin
    Members := TF.GetMembers;
    Result := '';
    for I := 0 to High(Members) do
    begin
      if I > 0 then
        Result := Result + #3;
      Result := Result + TFields(Members[I]);
    end;
    Exit;
  end;
  if K = 'getmember' then
    Exit(TFields(TF.GetMember(A[0])));
  if K = 'next' then
    Exit(TFields(TF.Next));
  if K = 'iter' then
  begin
    Result := '';
    S := '';
    TF.IterInit(St);
    I := 0;
    while True do
    begin
      R := TF.IterNext(St);
      if R = nil then
        Break;
      if I > 0 then
        S := S + #3;
      S := S + R.Name;
      Inc(I);
    end;
    Exit(S);
  end;
  if K = 'list' then
  begin
    S := '';
    TF.ListTo(A[0] = '1', S);
    Exit(S);
  end;
  if K = 'xf' then
  begin
    FreeAndNil(EF);
    EF := TF.ExtractFile(A[0]);
    if EF = nil then Exit('None') else Exit('ok');
  end;
  if K = 'xfi' then
  begin
    FreeAndNil(EF);
    Members := TF.GetMembers;
    I := StrToInt(A[0]);
    if (I < 0) or (I > High(Members)) then
      raise ETarIndexError.Create('list index out of range');
    EF := TF.ExtractFile(Members[I]);
    if EF = nil then Exit('None') else Exit('ok');
  end;
  if (Copy(K, 1, 2) = 'ef') and (EF = nil) then
    Exit('noef');
  if K = 'efread' then
    Exit(TBlob(EF.Read(StrToInt64(A[0]))));
  if K = 'efall' then
    Exit(TBlob(EF.Read(-1)));
  if K = 'efline' then
    Exit(TBlob(EF.ReadLine(StrToInt64(A[0]))));
  if K = 'efseek' then
    Exit(IntToStr(EF.Seek(StrToInt64(A[0]), StrToInt(A[1]))));
  if K = 'eftell' then
    Exit(IntToStr(EF.Tell));
  if K = 'add' then
  begin
    Info := TMakeInfo(A, 0);
    try
      if A[14] = '1' then
        TF.AddFileData(Info, TUnpack(A[13]))
      else
        TF.AddFile(Info, TTarFileObj(nil));
    finally
      Info.Free;
    end;
    Exit('ok');
  end;
  {$IFDEF UNIX}
  if K = 'addpath' then
  begin
    TF.Add(TSRC + '/' + A[0], A[1], A[1] <> TNONE, A[2] = '1',
      @TNormalizeOwner);
    Exit('ok');
  end;
  if K = 'xall' then
  begin
    if A[0] = TNONE then Filt := '' else Filt := A[0];
    TF.ExtractAll(TDEST, A[1] = '1', Filt);
    Exit('ok');
  end;
  if K = 'x1' then
  begin
    if A[1] = TNONE then Filt := '' else Filt := A[1];
    TF.Extract(A[0], TDEST, A[2] = '1', False, Filt);
    Exit('ok');
  end;
  {$ENDIF}
  raise Exception.Create('unknown op ' + K);
end;

procedure RunGolden(const Name, OpsText, Expected: string);
var
  J: Integer;
  Ops, Exp, Got: TStringArray;
  S: TTSession;
begin
  Ops := TSplit(OpsText, #2);
  Exp := TSplit(Expected, #2);
  Got := nil;
  SetLength(Got, Length(Ops));
  S := TTSession.Create;
  try
    for J := 0 to High(Ops) do
      Got[J] := S.Run(TSplit(Ops[J], #1));
  finally
    S.Free;
  end;
  for J := 0 to High(Ops) do
    if (J > High(Exp)) or (Got[J] <> Exp[J]) then
    begin
      Check(False, Format('%s op %d [%s]: expected [%s], got [%s]',
        [Name, J, Copy(StringReplace(Ops[J], #1, ' ', [rfReplaceAll]), 1, 160),
         Copy(Exp[J], 1, 600), Copy(Got[J], 1, 600)]));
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
  Result := TfGoldenExpected[C];
  if Bz2X.Bz2Available then
    for I := 0 to TfBz2ChangedCount - 1 do
      if TfBz2ChangedCase[I] = C then
        Exit(TfBz2ChangedExpected[I]);
end;

procedure TestGoldens;
var
  C: Integer;
begin
  {$IFDEF UNIX}
  fpUmask(&022);
  c_setenv('TZ', 'UTC', 1);
  c_tzset;
  {$ENDIF}
  TarDebugSink := @TDbgSink;
  for C := 0 to TfGoldenCount - 1 do
  begin
    if (GetEnvironmentVariable('TCASE') <> '') and
      (IntToStr(C) <> GetEnvironmentVariable('TCASE')) then
      Continue;
    {$IFNDEF UNIX}
    if TfGoldenPosixOnly[C] then
      Continue;   { recorded on a POSIX host; see the generator }
    {$ENDIF}
    RunGolden(Format('golden %d', [C]), TfGoldenOps[C], ExpectedResult(C));
  end;
  if Bz2X.Bz2Available then
    for C := 0 to TfBz2GoldenCount - 1 do
    begin
      {$IFNDEF UNIX}
      if TfBz2GoldenPosixOnly[C] then
        Continue;
      {$ENDIF}
      RunGolden(Format('bz2 golden %d', [C]), TfBz2GoldenOps[C],
        TfBz2GoldenExpected[C]);
    end;
  TarDebugSink := nil;
  {$IFDEF UNIX}
  TRemoveTree(TROOT);
  {$ENDIF}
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

{ extract without a filter gives a DeprecationWarning; GetTarInfo notes the
  archive }
procedure TestWarningAndTarFile;
const
  MESSAGE = 'Python 3.14 will, by default, filter extracted tar archives ' +
    'and reject files or modify their metadata. Use the filter argument ' +
    'to control this behavior.';
var
  Dir: string;
  Data: TByteArray;
  MS: TMemoryStream;
  TF: TTarFile;
  Info, Copied: TTarInfo;
  Catcher: Warnings.TCatchWarnings;
  Reg: Warnings.TWarnRegistry;
  First: Integer;
begin
  Dir := Tempfile.MkDTemp;
  Reg := Warnings.DefaultWarnings;
  First := Reg.RecordCount;
  Catcher := Warnings.TCatchWarnings.Create(Reg, True);
  MS := TMemoryStream.Create;
  TF := TTarFile.CreateFromStream(MS, 'w');
  try
    Catcher.Enter;
    Warnings.SimpleFilter(Warnings.waAlways);
    Info := TF.GetTarInfo(Dir, 'd');
    Check(Info.TarFile = TF, 'GetTarInfo sets TarFile');
    Copied := Info.Clone;
    Check(Copied.TarFile = TF, 'a copy keeps TarFile');
    Copied.Free;
    Info := TTarInfo.Create('hello.txt');
    Check(Info.TarFile = nil, 'TarFile is nil at first');
    TF.AddBytes(Info, StrBytes('hello'));
    Info.Free;
    TF.Close;
    FreeAndNil(TF);
    Data := nil;
    SetLength(Data, MS.Size);
    MS.Position := 0;
    MS.ReadBuffer(Data[0], MS.Size);
    TF := TTarFile.CreateFromBytes(Data);
    TF.ExtractAll(Dir, False, 'data');
    CheckInt(First, Reg.RecordCount, 'no warning with a filter');
    TF.ExtractAll(Dir, False, '');
    TF.Extract('hello.txt', Dir);
    CheckInt(First + 2, Reg.RecordCount, 'a warning for each call');
    CheckStr(MESSAGE, Reg.GetRecord(First).Message, 'its text');
    Check(Reg.GetRecord(First).Category = Warnings.EDeprecationWarning,
      'its category');
    TF.ExtractionFilter := @TarFileX.DataFilter;
    TF.ExtractAll(Dir, False, '');
    CheckInt(First + 2, Reg.RecordCount,
      'no warning with a filter of the archive');
  finally
    TF.Free;
    MS.Free;
    Catcher.Exit(Default(ContextLib.TContextExcInfo));
    Catcher.Free;
    SysUtils.DeleteFile(Dir + PathDelim + 'hello.txt');
    RmDir(Dir);
  end;
end;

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
  TestGoldens;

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
  CheckStrArray(['hello.txt', 'dir', 'link.txt'], Names,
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

  TestWarningAndTarFile;
  TestArchiveMain('tar', @TarFileX.TarFileCommand);

  if TestFinish <> 0 then
    Halt(1);
end.
