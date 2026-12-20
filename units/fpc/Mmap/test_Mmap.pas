program test_Mmap;

{ Console test runner for Mmap.

  TestGoldens replays the 1300 scripted sessions recorded from
  CPython 3.12.13 by src/mmap_goldens.py (mmap_goldens.inc): each
  case creates files, opens descriptors, maps them and calls the
  mapping's methods, and every op's result (value or exception
  class and message) must match CPython's. POSIX runs every case;
  Windows runs the cases the generator marks 'P', whose ops behave
  the same under the Windows branch of mmapmodule.c. MMCASE=<n>
  runs one case. A few checks of the earlier entry points follow.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Mmap, md5
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

{$I mmap_goldens.inc}

const
  NONE = #6;

var
  Root: string;

function TSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start);
      Inc(N);
      Start := I + 1;
    end;
end;

function Unhx(const S: string): TByteArray;
var
  Seed: TByteArray;
  N, I, P: Integer;
  Hex: string;
begin
  Result := nil;
  if (S <> '') and (S[1] = 'R') then
  begin
    P := Pos(':', S);
    N := StrToInt(Copy(S, 2, P - 2));
    Seed := Unhx(Copy(S, P + 1, MaxInt));
    SetLength(Result, N);
    for I := 0 to N - 1 do
      Result[I] := Seed[I mod Length(Seed)];
    Exit;
  end;
  Hex := S;
  SetLength(Result, Length(Hex) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(Hex, 2 * I + 1, 2));
end;

function BytesStr(const B: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(B));
  if Length(B) > 0 then
    Move(B[0], Result[1], Length(B));
end;

function FmtBytes(const B: TByteArray): string;
var
  I: Integer;
begin
  if Length(B) > 64 then
    Exit('L' + IntToStr(Length(B)) + ':' + MD5Print(MD5String(BytesStr(B))));
  Result := 'b:';
  for I := 0 to High(B) do
    Result := Result + LowerCase(IntToHex(B[I], 2));
end;

function Opt(const S: string; Default: Int64): Int64;
begin
  if S = NONE then
    Result := Default
  else
    Result := StrToInt64(S);
end;

function BoolStr(B: Boolean): string;
begin
  if B then Result := 'True' else Result := 'False';
end;

function ReadFileBytes(const Path: string): TByteArray;
var
  FS: TFileStream;
begin
  Result := nil;
  FS := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, FS.Size);
    if FS.Size > 0 then
      FS.ReadBuffer(Result[0], FS.Size);
  finally
    FS.Free;
  end;
end;

{$IFDEF UNIX}
function MadvValue(const S: string): Integer;
begin
  if S = 'MADV_NORMAL' then Exit(MADV_NORMAL);
  if S = 'MADV_RANDOM' then Exit(MADV_RANDOM);
  if S = 'MADV_SEQUENTIAL' then Exit(MADV_SEQUENTIAL);
  if S = 'MADV_WILLNEED' then Exit(MADV_WILLNEED);
  if S = 'MADV_DONTNEED' then Exit(MADV_DONTNEED);
  {$IFDEF LINUX}
  if S = 'MADV_DONTFORK' then Exit(MADV_DONTFORK);
  if S = 'MADV_DOFORK' then Exit(MADV_DOFORK);
  if S = 'MADV_DONTDUMP' then Exit(MADV_DONTDUMP);
  if S = 'MADV_DODUMP' then Exit(MADV_DODUMP);
  {$ENDIF}
  Result := StrToInt(S);
end;
{$ENDIF}

type
  TMSession = class
  public
    FdNames, FdVals: TStringList;
    Maps: TStringList;   { slot -> TMmap }
    Views: TStringList;  { view slot -> TMmap }
    constructor Create;
    destructor Destroy; override;
    function Run(const Op: TStringArray): string;
    function Fd(const Slot: string): PtrInt;
    function Map(const Slot: string): TMmap;
    procedure Finish;
  end;

constructor TMSession.Create;
begin
  inherited Create;
  FdNames := TStringList.Create;
  FdVals := TStringList.Create;
  Maps := TStringList.Create;
  Views := TStringList.Create;
end;

destructor TMSession.Destroy;
begin
  Finish;
  FdNames.Free;
  FdVals.Free;
  Maps.Free;
  Views.Free;
  inherited Destroy;
end;

procedure TMSession.Finish;
var
  I: Integer;
begin
  for I := 0 to Views.Count - 1 do
    TMmap(Views.Objects[I]).ReleaseBuffer;
  Views.Clear;
  for I := 0 to Maps.Count - 1 do
    Maps.Objects[I].Free;
  Maps.Clear;
  for I := 0 to FdVals.Count - 1 do
    {$IFDEF UNIX}FpClose(StrToInt(FdVals[I])){$ELSE}FileClose(THandle(StrToInt64(FdVals[I]))){$ENDIF};
  FdVals.Clear;
  FdNames.Clear;
end;

function TMSession.Fd(const Slot: string): PtrInt;
begin
  Result := PtrInt(StrToInt64(FdVals[FdNames.IndexOf(Slot)]));
end;

function TMSession.Map(const Slot: string): TMmap;
var
  I: Integer;
begin
  I := Maps.IndexOf(Slot);
  if I < 0 then
    raise Exception.Create('no map ' + Slot);
  Result := TMmap(Maps.Objects[I]);
end;

function TMSession.Run(const Op: TStringArray): string;
var
  K: string;
  M: TMmap;
  H: PtrInt;
  I: Integer;
  N: Int64;
  B: TByteArray;
  FS: TFileStream;
  List: string;
  Cat: string;
  Count: Int64;
  {$IFDEF UNIX}
  Flags: LongInt;
  {$ENDIF}
begin
  K := Op[0];
  try
    if K = 'reset' then
      Exit('ok');
    if K = 'mkfile' then
    begin
      B := Unhx(Op[2]);
      FS := TFileStream.Create(Root + Op[1], fmCreate);
      try
        if Length(B) > 0 then
          FS.WriteBuffer(B[0], Length(B));
      finally
        FS.Free;
      end;
      Exit('ok');
    end;
    if K = 'open' then
    begin
      {$IFDEF UNIX}
      if Op[3] = 'r' then Flags := O_RDONLY else Flags := O_RDWR;
      H := FpOpen(Root + Op[2], Flags);
      {$ELSE}
      if Op[3] = 'r' then
        H := PtrInt(FileOpen(Root + Op[2], fmOpenRead or fmShareDenyNone))
      else
        H := PtrInt(FileOpen(Root + Op[2], fmOpenReadWrite or fmShareDenyNone));
      {$ENDIF}
      if H = -1 then
        raise Exception.Create('open failed');
      FdNames.Add(Op[1]);
      FdVals.Add(IntToStr(H));
      Exit('ok');
    end;
    if K = 'closefd' then
    begin
      I := FdNames.IndexOf(Op[1]);
      {$IFDEF UNIX}FpClose(StrToInt(FdVals[I])){$ELSE}FileClose(THandle(StrToInt64(FdVals[I]))){$ENDIF};
      FdNames.Delete(I);
      FdVals.Delete(I);
      Exit('ok');
    end;
    if K = 'filedata' then
      Exit(FmtBytes(ReadFileBytes(Root + Op[1])));
    if K = 'filesize' then
      Exit(IntToStr(Length(ReadFileBytes(Root + Op[1]))));
    if K = 'new' then
    begin
      if Op[2] = '-1' then
        H := -1
      else if Op[2] = 'bad' then
        H := 999
      else
        H := Fd(Op[2]);
      {$IFDEF UNIX}
      M := TMmap.Create(H, StrToInt64(Op[3]), Opt(Op[4], MAP_SHARED),
        Opt(Op[5], PROT_WRITE or PROT_READ), Opt(Op[6], ACCESS_DEFAULT),
        Opt(Op[7], 0));
      {$ELSE}
      M := TMmap.CreateAccess(H, StrToInt64(Op[3]),
        Opt(Op[6], ACCESS_DEFAULT), Opt(Op[7], 0));
      {$ENDIF}
      Maps.AddObject(Op[1], M);
      Exit('ok');
    end;
    if K = 'release' then
    begin
      I := Views.IndexOf(Op[1]);
      TMmap(Views.Objects[I]).ReleaseBuffer;
      Views.Delete(I);
      Exit('ok');
    end;
    M := Map(Op[1]);
    if K = 'read' then
    begin
      if Op[2] = NONE then
        Exit(FmtBytes(M.Read));
      Exit(FmtBytes(M.Read(StrToInt64(Op[2]))));
    end;
    if K = 'read_byte' then
      Exit(IntToStr(M.ReadByte));
    if K = 'readline' then
      Exit(FmtBytes(M.ReadLine));
    if K = 'write' then
      Exit(IntToStr(M.Write(Unhx(Op[2]))));
    if K = 'write_byte' then
    begin
      M.WriteByte(StrToInt64(Op[2]));
      Exit('None');
    end;
    if K = 'seek' then
    begin
      if Op[3] = NONE then
        M.Seek(StrToInt64(Op[2]))
      else
        M.Seek(StrToInt64(Op[2]), StrToInt(Op[3]));
      Exit('None');
    end;
    if K = 'tell' then
      Exit(IntToStr(M.Tell));
    if K = 'size' then
      Exit(IntToStr(M.Size));
    if (K = 'find') or (K = 'rfind') then
    begin
      B := Unhx(Op[2]);
      if Op[3] = NONE then
      begin
        if K = 'find' then N := M.Find(B) else N := M.RFind(B);
      end
      else if Op[4] = NONE then
      begin
        if K = 'find' then N := M.Find(B, StrToInt64(Op[3]))
        else N := M.RFind(B, StrToInt64(Op[3]));
      end
      else if K = 'find' then
        N := M.Find(B, StrToInt64(Op[3]), StrToInt64(Op[4]))
      else
        N := M.RFind(B, StrToInt64(Op[3]), StrToInt64(Op[4]));
      Exit(IntToStr(N));
    end;
    if K = 'flush' then
    begin
      if Op[2] = NONE then
        M.Flush
      else if Op[3] = NONE then
        M.Flush(StrToInt64(Op[2]))
      else
        M.Flush(StrToInt64(Op[2]), StrToInt64(Op[3]));
      Exit('None');
    end;
    if K = 'move' then
    begin
      M.Move(StrToInt64(Op[2]), StrToInt64(Op[3]), StrToInt64(Op[4]));
      Exit('None');
    end;
    if K = 'resize' then
    begin
      M.Resize(StrToInt64(Op[2]));
      Exit('None');
    end;
    {$IFDEF UNIX}
    if K = 'madvise' then
    begin
      if Op[3] = NONE then
        M.Madvise(MadvValue(Op[2]))
      else if Op[4] = NONE then
        M.Madvise(MadvValue(Op[2]), StrToInt64(Op[3]))
      else
        M.Madvise(MadvValue(Op[2]), StrToInt64(Op[3]), StrToInt64(Op[4]));
      Exit('None');
    end;
    {$ENDIF}
    if K = 'close' then
    begin
      M.Close;
      Exit('None');
    end;
    if K = 'closed' then
      Exit(BoolStr(M.Closed));
    if K = 'len' then
      Exit(IntToStr(M.Len));
    if K = 'repr' then
      Exit(M.Repr);
    if K = 'getitem' then
      Exit(IntToStr(M.GetItem(StrToInt64(Op[2]))));
    if K = 'getslice' then
      Exit(FmtBytes(M.GetSlice(Opt(Op[2], MmapNone), Opt(Op[3], MmapNone),
        Opt(Op[4], MmapNone))));
    if K = 'setitem' then
    begin
      M.SetItem(StrToInt64(Op[2]), StrToInt64(Op[3]));
      Exit('ok');
    end;
    if K = 'setslice' then
    begin
      M.SetSlice(Opt(Op[2], MmapNone), Opt(Op[3], MmapNone),
        Opt(Op[4], MmapNone), Unhx(Op[5]));
      Exit('ok');
    end;
    if K = 'delitem' then
    begin
      M.DelItem(StrToInt64(Op[2]));
      Exit('ok');
    end;
    if K = 'delslice' then
    begin
      M.DelSlice(StrToInt64(Op[2]), StrToInt64(Op[3]), MmapNone);
      Exit('ok');
    end;
    if K = 'iter' then
    begin
      { list(m): the length hint, then sq_item until IndexError }
      M.Len;
      List := '';
      Cat := '';
      Count := 0;
      try
        while True do
        begin
          B := M.Item(Count);
          if Count > 0 then
            List := List + ',';
          List := List + FmtBytes(B);
          Cat := Cat + BytesStr(B);
          Inc(Count);
        end;
      except
        on EMmapIndexError do ;
      end;
      if Count > 64 then
        Exit('N' + IntToStr(Count) + ':' + MD5Print(MD5String(Cat)));
      Exit('[' + List + ']');
    end;
    if K = 'enter' then
    begin
      M.EnterContext;
      Exit('ok');
    end;
    if K = 'exit' then
    begin
      M.ExitContext;
      Exit('ok');
    end;
    if K = 'export' then
    begin
      M.GetBuffer;
      Views.AddObject(Op[2], M);
      Exit('ok');
    end;
    if K = 'data' then
      Exit(FmtBytes(M.GetSlice(MmapNone, MmapNone, MmapNone)));
    Result := 'unknown op ' + K;
  except
    on E: Exception do
      Result := 'ERR ' + MmapExcName(E) + ' ' + E.Message;
  end;
end;

procedure ClearRoot;
var
  SR: TSearchRec;
begin
  if FindFirst(Root + '*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
        DeleteFile(Root + SR.Name);
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
end;

procedure TestGoldens;
var
  C, J, Ran: Integer;
  Ops, Exp, Got: TStringArray;
  Ses: TMSession;
begin
  Ran := 0;
  for C := 0 to MmGoldenCount - 1 do
  begin
    if (GetEnvironmentVariable('MMCASE') <> '') and
      (IntToStr(C) <> GetEnvironmentVariable('MMCASE')) then
      Continue;
    Ops := TSplit(MmGoldenOps[C], #2);
    {$IFNDEF UNIX}
    if TSplit(Ops[0], #1)[1] <> 'P' then
      Continue;
    {$ENDIF}
    Inc(Ran);
    Exp := TSplit(MmGoldenExpected[C], #2);
    Got := nil;
    SetLength(Got, Length(Ops));
    ClearRoot;
    Ses := TMSession.Create;
    try
      for J := 0 to High(Ops) do
        Got[J] := Ses.Run(TSplit(Ops[J], #1));
    finally
      Ses.Free;
    end;
    for J := 0 to High(Ops) do
      if (J > High(Exp)) or (Got[J] <> Exp[J]) then
      begin
        if J <= High(Exp) then
          CheckStr(Exp[J], Got[J], Format('golden %d op %d [%s]',
            [C, J, StringReplace(Ops[J], #1, ' ', [rfReplaceAll])]))
        else
          Check(False, Format('golden %d op %d: no expected value', [C, J]));
        Break;
      end
      else
        Check(True, '');
  end;
  ClearRoot;
  WriteLn('golden cases run: ', Ran);
end;

procedure TestEarlierApi;
var
  M: TMmap;
  FS: TFileStream;
  Path: string;
  B: TByteArray;
begin
  Path := Root + 'legacy.bin';
  FS := TFileStream.Create(Path, fmCreate);
  FS.WriteBuffer(PChar('hello mmap world')^, 16);
  FS.Free;
  M := TMmap.CreateFromFile(Path, 0, ACCESS_WRITE);
  try
    Check(M.Size = 16, 'CreateFromFile size');
    CheckStr('hello', BytesStr(M.Read(5)), 'CreateFromFile read');
    M.Seek(0);
    M.Write(Unhx('48454c4c4f'));
    CheckStr('<mmap.mmap closed=False, access=ACCESS_WRITE, length=16, ' +
      'pos=5, offset=0>', M.Repr, 'CreateFromFile repr');
  finally
    M.Free;
  end;
  CheckStr('HELLO mmap world', BytesStr(ReadFileBytes(Path)),
    'CreateFromFile wrote through');
  FS := TFileStream.Create(Path, fmOpenReadWrite or fmShareDenyNone);
  M := TMmap.CreateFromStream(FS, 5, ACCESS_READ);
  try
    CheckStr('HELLO', BytesStr(M.GetSlice(MmapNone, MmapNone, MmapNone)),
      'CreateFromStream data');
    Check(M.AccessCode = ACCESS_READ, 'AccessCode');
  finally
    M.Free;
    FS.Free;
  end;
  M := TMmap.CreateAnonymous(8);
  try
    M.SetSlice(0, 4, MmapNone, Unhx('61626364'));
    B := M.Read;
    CheckStr('abcd'#0#0#0#0, BytesStr(B), 'CreateAnonymous data');
  finally
    M.Free;
  end;
  DeleteFile(Path);
  Check(PAGESIZE >= 4096, 'PAGESIZE');
  Check(ALLOCATIONGRANULARITY >= PAGESIZE, 'ALLOCATIONGRANULARITY');
end;

begin
  Root := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'fpc_mmgold' +
    PathDelim;
  ForceDirectories(Root);
  TestGoldens;
  TestEarlierApi;
  RemoveDir(Root);
  if TestFinish <> 0 then
    Halt(1);
end.
