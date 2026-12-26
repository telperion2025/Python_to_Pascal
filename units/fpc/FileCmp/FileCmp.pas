unit FileCmp;

{ FileCmp - Pascal port of Python's filecmp module.
  Ported from CPython 3.12 Lib/filecmp.py: cmp() with stat
  signatures (type, size, mtime) and the comparison cache,
  cmpfiles(), and the dircmp class (phases 0-4: listing,
  common-name computation, file/dir/funny classification,
  content comparison, subdirectory objects) with report(),
  report_partial_closure() and report_full_closure() text
  matching CPython's printed output.

  Deviations and Pascal adaptations (documented):
  - Stat signatures carry st_mtime as CPython's float
    (seconds + nanoseconds * 1e-9) on Linux and Windows;
    other UNIX hosts use whole seconds.
  - dircmp computes phases 0-3 eagerly in the constructor
    (CPython computes lazily on attribute access), so a
    missing directory raises from the constructor; phase 4
    (subdirectory objects) stays lazy via EnsureSubdirs.
  - subdirs is accessed by name (Subdir) instead of a dict;
    report* methods return text (ReportText,
    ReportPartialClosureText, ReportFullClosureText)
    instead of printing.
  - DEFAULT_IGNORES is exposed as DefaultIgnoresList
    (a copy); the demo() CLI helper is not ported.
  - Missing-file errors raise EFileCmpError with an
    errno-style message instead of OSError.
  - Directory listing needs a POSIX-ish host filesystem
    (stat via BaseUnix on UNIX; a FindFirst fallback
    elsewhere with directory/regular types only). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EFileCmpError = class(Exception);

function DefaultIgnoresList: TStringArray;
procedure ClearCache;
function Cmp(const F1, F2: string;
  Shallow: Boolean = True): Boolean;
procedure CmpFiles(const A, B: string;
  const Common: TStringArray; Shallow: Boolean;
  out SameFiles, DiffFiles, FunnyFiles: TStringArray);

type
  TDircmp = class
  private
    FLeft, FRight: string;
    FHide, FIgnore: TStringArray;
    FLeftList, FRightList: TStringArray;
    FCommon, FLeftOnly, FRightOnly: TStringArray;
    FCommonDirs, FCommonFiles, FCommonFunny: TStringArray;
    FSameFiles, FDiffFiles, FFunnyFiles: TStringArray;
    FSubdirNames: TStringArray;
    FSubdirs: array of TDircmp;
    FPhase4Done: Boolean;
    procedure Phase0;
    procedure Phase1;
    procedure Phase2;
    procedure Phase3;
    procedure InitLists(const A, B: string;
      const Ignore, Hide: TStringArray);
  public
    constructor Create(const A, B: string);
    constructor CreateWith(const A, B: string;
      const Ignore, Hide: TStringArray);
    destructor Destroy; override;
    procedure EnsureSubdirs;
    function Left: string;
    function Right: string;
    function LeftList: TStringArray;
    function RightList: TStringArray;
    function Common: TStringArray;
    function LeftOnly: TStringArray;
    function RightOnly: TStringArray;
    function CommonDirs: TStringArray;
    function CommonFiles: TStringArray;
    function CommonFunny: TStringArray;
    function SameFiles: TStringArray;
    function DiffFiles: TStringArray;
    function FunnyFiles: TStringArray;
    function SubdirNames: TStringArray;
    function Subdir(const Name: string): TDircmp;
    function ReportText: string;
    function ReportPartialClosureText: string;
    function ReportFullClosureText: string;
  end;

implementation

uses
  {$IFDEF UNIX}
  BaseUnix, UnixType,
  {$ENDIF}
  Math;

const
  { bytes read from each file at a time }
  cBufSize = 8 * 1024;

  { names that are left out unless the caller gives other ones }
  cDefaultIgnores: array[0..7] of string = (
    'RCS', 'CVS', 'tags', '.git', '.hg', '.bzr',
    '_darcs', '__pycache__');

  cHideDefault: array[0..1] of string = ('.', '..');

{ the names of the file kinds, as on a POSIX system }
{$IFNDEF UNIX}
const
  S_IFMT = $F000;
  S_IFREG = $8000;
  S_IFDIR = $4000;
{$ENDIF}

{ what is enough to see that a file has changed }
type
  TSig = record
    ModeType: Integer;
    Size: Int64;
    Mtime: Double;  { os.stat().st_mtime: sec + nsec * 1e-9 }
  end;

  TSigArray = array of TSig;

{ results of earlier calls; the same index in all lists is one entry }
var
  CacheF1: TStringArray = nil;
  CacheF2: TStringArray = nil;
  CacheS1: TSigArray = nil;
  CacheS2: TSigArray = nil;
  CacheRes: array of Boolean = nil;

procedure ClearCache;
begin
  CacheF1 := nil;
  CacheF2 := nil;
  CacheS1 := nil;
  CacheS2 := nil;
  CacheRes := nil;
end;

function DefaultIgnoresList: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(cDefaultIgnores));
  { a copy, so that the caller may change it }
  for I := 0 to High(cDefaultIgnores) do
    Result[I] := cDefaultIgnores[I];
end;

function JoinPath(const Dir, Name: string): string;
begin
  Result := IncludeTrailingPathDelimiter(Dir) + Name;
end;

function StatSig(const Path: string; out Sig: TSig): Boolean;
{$IFDEF UNIX}
var
  St: Stat;
  Rc: cint;
{$ELSE}
var
  SR: TSearchRec;
  FindRc: Integer;
  {$IFDEF WINDOWS}
  Ticks: Int64;
  {$ENDIF}
{$ENDIF}
begin
  Result := False;
  FillChar(Sig, SizeOf(Sig), 0);
  {$IFDEF UNIX}
  { follows links, like os.stat in Python }
  Rc := FpStat(Path, St);
  if Rc <> 0 then
    Exit(False);
  { only the kind of file, not the rights }
  Sig.ModeType := St.st_mode and S_IFMT;
  Sig.Size := St.st_size;
  {$IFDEF LINUX}
  Sig.Mtime := Double(Int64(St.st_mtime)) + Double(Int64(St.st_mtime_nsec)) * 1e-9;
  {$ELSE}
  Sig.Mtime := Int64(St.st_mtime);
  {$ENDIF}
  Result := True;
  {$ELSE}
  FindRc := FindFirst(Path, faAnyFile, SR);
  if FindRc <> 0 then
    Exit(False);
  try
    { there are only two kinds here }
    if (SR.Attr and faDirectory) <> 0 then
      Sig.ModeType := S_IFDIR
    else
      Sig.ModeType := S_IFREG;
    Sig.Size := SR.Size;
    {$IFDEF WINDOWS}
    { st_mtime from the real FILETIME (100 ns ticks), as CPython:
      seconds + nanoseconds * 1e-9. (SR.Time is a packed DOS date with
      2-second resolution, not a TDateTime.) }
    Ticks := ((Int64(SR.FindData.ftLastWriteTime.dwHighDateTime) shl 32)
      or Int64(SR.FindData.ftLastWriteTime.dwLowDateTime))
      { the ticks begin in 1601, and this many of them lead up to 1970 }
      - 116444736000000000;
    Sig.Mtime := Double(Ticks div 10000000) +
      Double((Ticks mod 10000000) * 100) * 1e-9;
    {$ELSE}
    Sig.Mtime := Trunc((FileDateToDateTime(SR.Time) - UnixDateDelta) *
      SecsPerDay);
    {$ENDIF}
    Result := True;
  finally
    FindClose(SR);
  end;
  {$ENDIF}
end;

function SigEqual(const A, B: TSig): Boolean;
begin
  Result := (A.ModeType = B.ModeType) and (A.Size = B.Size) and
    (A.Mtime = B.Mtime);
end;

procedure RaiseStatError(const Path: string);
begin
  { tell a missing file from any other trouble }
  if not FileExists(Path) and not DirectoryExists(Path) then
    raise EFileCmpError.Create(Format(
      '[Errno 2] No such file or directory: ''%s''', [Path]));
  raise EFileCmpError.Create(Format(
    'cannot stat ''%s''', [Path]));
end;

function DoCmp(const F1, F2: string): Boolean;
var
  FS1, FS2: TFileStream;
  B1, B2: array[0..8191] of Byte;
  N1, N2: Integer;
begin
  FS1 := TFileStream.Create(F1, fmOpenRead);
  try
    FS2 := TFileStream.Create(F2, fmOpenRead);
    try
      while True do
      begin
        N1 := FS1.Read(B1, cBufSize);
        N2 := FS2.Read(B2, cBufSize);
        { the last blocks may be shorter, and then the sizes tell the
          difference }
        if (N1 <> N2) or (not CompareMem(@B1, @B2, N1)) then
          Exit(False);
        { both files have ended and no byte was different }
        if N1 = 0 then
          Exit(True);
      end;
    finally
      FS2.Free;
    end;
  finally
    FS1.Free;
  end;
end;

function Cmp(const F1, F2: string; Shallow: Boolean): Boolean;
var
  S1, S2: TSig;
  I: Integer;
  Outcome: Boolean;
begin
  { the error names the file that has the trouble }
  if not StatSig(F1, S1) then
    RaiseStatError(F1);
  if not StatSig(F2, S2) then
    RaiseStatError(F2);
  { only plain files can be equal }
  if (S1.ModeType <> S_IFREG) or (S2.ModeType <> S_IFREG) then
    Exit(False);
  { the same size and time are enough for a shallow comparison }
  if Shallow and SigEqual(S1, S2) then
    Exit(True);
  { different sizes need no reading }
  if S1.Size <> S2.Size then
    Exit(False);
  { a result from before counts only if both files are unchanged }
  for I := 0 to High(CacheF1) do
    if (CacheF1[I] = F1) and (CacheF2[I] = F2) and
      SigEqual(CacheS1[I], S1) and SigEqual(CacheS2[I], S2) then
      Exit(CacheRes[I]);
  Outcome := DoCmp(F1, F2);
  { begin anew rather than let the lists grow without end }
  if Length(CacheF1) > 100 then
    ClearCache;
  SetLength(CacheF1, Length(CacheF1) + 1);
  SetLength(CacheF2, Length(CacheF2) + 1);
  SetLength(CacheS1, Length(CacheS1) + 1);
  SetLength(CacheS2, Length(CacheS2) + 1);
  SetLength(CacheRes, Length(CacheRes) + 1);
  CacheF1[High(CacheF1)] := F1;
  { all lists have the same length, so any High will do }
  CacheF2[High(CacheF1)] := F2;
  CacheS1[High(CacheS1)] := S1;
  CacheS2[High(CacheS2)] := S2;
  CacheRes[High(CacheRes)] := Outcome;
  Result := Outcome;
end;

function CmpIndex(const A, B: string;
  Shallow: Boolean): Integer;
begin
  { 0 for equal, 1 for different, 2 for files that cannot be read }
  try
    if Cmp(A, B, Shallow) then
      Result := 0
    else
      Result := 1;
  except
    Result := 2;
  end;
end;

procedure AppendStr(var Arr: TStringArray; const S: string);
begin
  SetLength(Arr, Length(Arr) + 1);
  Arr[High(Arr)] := S;
end;

procedure CmpFiles(const A, B: string;
  const Common: TStringArray; Shallow: Boolean;
  out SameFiles, DiffFiles, FunnyFiles: TStringArray);
var
  I, Idx: Integer;
begin
  SameFiles := nil;
  DiffFiles := nil;
  FunnyFiles := nil;
  for I := 0 to High(Common) do
  begin
    Idx := CmpIndex(JoinPath(A, Common[I]),
      JoinPath(B, Common[I]), Shallow);
    if Idx = 0 then
      AppendStr(SameFiles, Common[I])
    else if Idx = 1 then
      AppendStr(DiffFiles, Common[I])
    else
      AppendStr(FunnyFiles, Common[I]);
  end;
end;

function InStringArray(const Arr: TStringArray;
  const S: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(Arr) do
    { a simple search, as folders are mostly small }
    if Arr[I] = S then
      Exit(True);
end;

procedure SortStrings(var Arr: TStringArray);
var
  I, J: Integer;
  Tmp: string;
begin
  for I := 0 to High(Arr) do
    for J := I + 1 to High(Arr) do
      { in the order of the bytes, like sorted() for plain names }
      if Arr[J] < Arr[I] then
      begin
        Tmp := Arr[I];
        Arr[I] := Arr[J];
        Arr[J] := Tmp;
      end;
end;

function ListDirectory(const Dir: string;
  const Skip: TStringArray): TStringArray;
var
  SR: TSearchRec;
  Rc: Integer;
  Pattern: string;
begin
  Result := nil;
  { all entries of the folder }
  Pattern := IncludeTrailingPathDelimiter(Dir) + '*';
  { also a link to nothing, which faAnyFile leaves out }
  {$PUSH}{$WARN SYMBOL_PLATFORM OFF}
  Rc := FindFirst(Pattern, faAnyFile or faSymLink, SR);
  {$POP}
  if Rc <> 0 then
    raise EFileCmpError.Create(Format(
      '[Errno 2] No such file or directory: ''%s''', [Dir]));
  try
    repeat
      { the folder itself and the one above it are never listed }
      if (SR.Name <> '.') and (SR.Name <> '..') and
        not InStringArray(Skip, SR.Name) then
        AppendStr(Result, SR.Name);
      Rc := FindNext(SR);
    until Rc <> 0;
  finally
    FindClose(SR);
  end;
end;

function CopyArr(const Arr: TStringArray): TStringArray;
begin
  Result := Copy(Arr);
end;

function PyReprStr(const S: string): string;
var
  I: Integer;
  Quote: Char;
begin
  Quote := '''';
  { the double quote only if it saves a backslash }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Quote := '"';
  Result := Quote;
  for I := 1 to Length(S) do
  begin
    case S[I] of
      '\': Result := Result + '\\';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      #9: Result := Result + '\t';
    else
      if S[I] = Quote then
        Result := Result + '\' + Quote
      { control characters as hexadecimal numbers }
      else if Ord(S[I]) < 32 then
        Result := Result + '\x' + LowerCase(IntToHex(Ord(S[I]), 2))
      else
        Result := Result + S[I];
    end;
  end;
  Result := Result + Quote;
end;

function PyReprList(const Arr: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(Arr) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PyReprStr(Arr[I]);
  end;
  Result := Result + ']';
end;

{ ---- TDircmp ---- }

constructor TDircmp.Create(const A, B: string);
begin
  inherited Create;
  InitLists(A, B, DefaultIgnoresList, nil);
end;

constructor TDircmp.CreateWith(const A, B: string;
  const Ignore, Hide: TStringArray);
begin
  inherited Create;
  InitLists(A, B, Ignore, Hide);
end;

destructor TDircmp.Destroy;
var
  I: Integer;
begin
  { frees the comparisons of all folders below too }
  for I := 0 to High(FSubdirs) do
    FSubdirs[I].Free;
  inherited Destroy;
end;

procedure TDircmp.InitLists(const A, B: string;
  const Ignore, Hide: TStringArray);
begin
  FLeft := A;
  FRight := B;
  { no names given, so use the usual ones }
  if Hide = nil then
  begin
    SetLength(FHide, Length(cHideDefault));
    FHide[0] := cHideDefault[0];
    FHide[1] := cHideDefault[1];
  end
  else
    FHide := Copy(Hide);
  FIgnore := Copy(Ignore);
  FPhase4Done := False;
  FSubdirNames := nil;
  FSubdirs := nil;
  { all but the folders below is done at once }
  Phase0;
  Phase1;
  Phase2;
  Phase3;
end;

procedure TDircmp.Phase0;
var
  Skip: TStringArray;
  I: Integer;
begin
  { one list of all names to leave out }
  Skip := nil;
  for I := 0 to High(FHide) do
    AppendStr(Skip, FHide[I]);
  for I := 0 to High(FIgnore) do
    AppendStr(Skip, FIgnore[I]);
  FLeftList := ListDirectory(FLeft, Skip);
  FRightList := ListDirectory(FRight, Skip);
  SortStrings(FLeftList);
  SortStrings(FRightList);
end;

procedure TDircmp.Phase1;
var
  I: Integer;
begin
  FCommon := nil;
  FLeftOnly := nil;
  FRightOnly := nil;
  { the names on both sides, and those on the left side only }
  for I := 0 to High(FLeftList) do
    if InStringArray(FRightList, FLeftList[I]) then
      AppendStr(FCommon, FLeftList[I])
    else
      AppendStr(FLeftOnly, FLeftList[I]);
  { now those on the right side only }
  for I := 0 to High(FRightList) do
    if not InStringArray(FLeftList, FRightList[I]) then
      AppendStr(FRightOnly, FRightList[I]);
end;

procedure TDircmp.Phase2;
var
  I: Integer;
  SA, SB: TSig;
  OkA, OkB: Boolean;
begin
  FCommonDirs := nil;
  FCommonFiles := nil;
  FCommonFunny := nil;
  for I := 0 to High(FCommon) do
  begin
    { the kind of each entry on both sides }
    OkA := StatSig(JoinPath(FLeft, FCommon[I]), SA);
    OkB := StatSig(JoinPath(FRight, FCommon[I]), SB);
    if OkA and OkB then
    begin
      { for example a file on one side and a folder on the other }
      if SA.ModeType <> SB.ModeType then
        AppendStr(FCommonFunny, FCommon[I])
      else if SA.ModeType = S_IFDIR then
        AppendStr(FCommonDirs, FCommon[I])
      else if SA.ModeType = S_IFREG then
        AppendStr(FCommonFiles, FCommon[I])
      { devices, pipes and the like }
      else
        AppendStr(FCommonFunny, FCommon[I]);
    end
    { at least one of them cannot be read, such as a dead link }
    else
      AppendStr(FCommonFunny, FCommon[I]);
  end;
end;

procedure TDircmp.Phase3;
begin
  { a shallow comparison, as in Python }
  CmpFiles(FLeft, FRight, FCommonFiles, True,
    FSameFiles, FDiffFiles, FFunnyFiles);
end;

procedure TDircmp.EnsureSubdirs;
var
  I: Integer;
begin
  { only once, and only if somebody asks for it }
  if FPhase4Done then
    Exit;
  FPhase4Done := True;
  for I := 0 to High(FCommonDirs) do
  begin
    SetLength(FSubdirNames, Length(FSubdirNames) + 1);
    SetLength(FSubdirs, Length(FSubdirs) + 1);
    FSubdirNames[High(FSubdirNames)] := FCommonDirs[I];
    { the same names are left out below }
    FSubdirs[High(FSubdirs)] := TDircmp.CreateWith(
      JoinPath(FLeft, FCommonDirs[I]),
      JoinPath(FRight, FCommonDirs[I]), FIgnore, FHide);
  end;
end;

function TDircmp.Left: string;
begin
  Result := FLeft;
end;

function TDircmp.Right: string;
begin
  Result := FRight;
end;

function TDircmp.LeftList: TStringArray;
begin
  Result := CopyArr(FLeftList);
end;

function TDircmp.RightList: TStringArray;
begin
  Result := CopyArr(FRightList);
end;

function TDircmp.Common: TStringArray;
begin
  Result := CopyArr(FCommon);
end;

function TDircmp.LeftOnly: TStringArray;
begin
  Result := CopyArr(FLeftOnly);
end;

function TDircmp.RightOnly: TStringArray;
begin
  Result := CopyArr(FRightOnly);
end;

function TDircmp.CommonDirs: TStringArray;
begin
  Result := CopyArr(FCommonDirs);
end;

function TDircmp.CommonFiles: TStringArray;
begin
  Result := CopyArr(FCommonFiles);
end;

function TDircmp.CommonFunny: TStringArray;
begin
  Result := CopyArr(FCommonFunny);
end;

function TDircmp.SameFiles: TStringArray;
begin
  Result := CopyArr(FSameFiles);
end;

function TDircmp.DiffFiles: TStringArray;
begin
  Result := CopyArr(FDiffFiles);
end;

function TDircmp.FunnyFiles: TStringArray;
begin
  Result := CopyArr(FFunnyFiles);
end;

function TDircmp.SubdirNames: TStringArray;
begin
  EnsureSubdirs;
  Result := CopyArr(FSubdirNames);
end;

function TDircmp.Subdir(const Name: string): TDircmp;
var
  I: Integer;
begin
  EnsureSubdirs;
  { nil if there is no such folder }
  Result := nil;
  for I := 0 to High(FSubdirNames) do
    if FSubdirNames[I] = Name then
      Exit(FSubdirs[I]);
end;

function SortedCopy(const Arr: TStringArray): TStringArray;
begin
  Result := Copy(Arr);
  SortStrings(Result);
end;

function TDircmp.ReportText: string;
begin
  Result := Format('diff %s %s'#10, [FLeft, FRight]);
  { each line only if there is something to tell }
  if Length(FLeftOnly) > 0 then
    Result := Result + Format('Only in %s : %s'#10,
      [FLeft, PyReprList(SortedCopy(FLeftOnly))]);
  if Length(FRightOnly) > 0 then
    Result := Result + Format('Only in %s : %s'#10,
      [FRight, PyReprList(SortedCopy(FRightOnly))]);
  if Length(FSameFiles) > 0 then
    Result := Result + Format('Identical files : %s'#10,
      [PyReprList(SortedCopy(FSameFiles))]);
  if Length(FDiffFiles) > 0 then
    Result := Result + Format('Differing files : %s'#10,
      [PyReprList(SortedCopy(FDiffFiles))]);
  if Length(FFunnyFiles) > 0 then
    Result := Result + Format('Trouble with common files : %s'#10,
      [PyReprList(SortedCopy(FFunnyFiles))]);
  if Length(FCommonDirs) > 0 then
    Result := Result + Format('Common subdirectories : %s'#10,
      [PyReprList(SortedCopy(FCommonDirs))]);
  if Length(FCommonFunny) > 0 then
    Result := Result + Format('Common funny cases : %s'#10,
      [PyReprList(SortedCopy(FCommonFunny))]);
end;

function TDircmp.ReportPartialClosureText: string;
var
  I: Integer;
begin
  { this folder and those directly below it }
  Result := ReportText;
  EnsureSubdirs;
  for I := 0 to High(FSubdirs) do
    Result := Result + #10 + FSubdirs[I].ReportText;
end;

function TDircmp.ReportFullClosureText: string;
var
  I: Integer;
begin
  Result := ReportText;
  EnsureSubdirs;
  for I := 0 to High(FSubdirs) do
    { calls itself for the folders below }
    Result := Result + #10 + FSubdirs[I].ReportFullClosureText;
end;

end.
