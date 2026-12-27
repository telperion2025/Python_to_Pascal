unit FileCmp;

{ FileCmp - Free Pascal port of Python's filecmp module.

  Translated from CPython 3.12.13 Lib/filecmp.py in source order.

    cmp, cmpfiles, clear_cache     Cmp, CmpFiles, ClearCache
    dircmp                         TDircmp
    DEFAULT_IGNORES                DefaultIgnoresList, a copy
    demo                           Demo

  The lists of a TDircmp are made at the first use, as in Python, so that a
  folder that does not exist raises its error there and not in Create. The
  errors are those of the unit PyErrors.

  Adaptations:
  - subdirs is a dict in Python. Here SubdirNames has its keys in order and
    Subdir(Name) its values, which belong to the TDircmp.
  - Report, ReportPartialClosure and ReportFullClosure print to
    Sys.SysStdout. ReportText and the others like it return the text.
  - A subclass that shall make its own kind for the folders below has a
    constructor CreateWith with override. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

function DefaultIgnoresList: TStringArray;
procedure ClearCache;
{ True if the files are the same. Shallow: their kind, size and time are
  enough if they are the same. }
function Cmp(const F1, F2: string; Shallow: Boolean = True): Boolean;
{ compares the files Common of two folders; FunnyFiles are those that
  cannot be compared }
procedure CmpFiles(const A, B: string; const Common: TStringArray;
  Shallow: Boolean; out SameFiles, DiffFiles, FunnyFiles: TStringArray);

type
  TDircmp = class
  private
    FLeft, FRight: string;
    FHide, FIgnore: TStringArray;
    FLeftList, FRightList: TStringArray;
    FCommon, FLeftOnly, FRightOnly: TStringArray;
    FCommonDirs, FCommonFiles, FCommonFunny: TStringArray;
    FSameFiles, FDiffFiles, FFunnyFiles: TStringArray;
    FSubdirs: array of TDircmp;
    FDone: array[0..4] of Boolean;
    { does the work of a phase unless it has been done }
    procedure Need(Phase: Integer);
  protected
    procedure Phase0;
    procedure Phase1;
    procedure Phase2;
    procedure Phase3;
    procedure Phase4;
  public
    { DEFAULT_IGNORES and the names '.' and '..' are left out }
    constructor Create(const A, B: string);
    { Hide nil: '.' and '..' }
    constructor CreateWith(const A, B: string;
      const AIgnore, AHide: TStringArray); virtual;
    destructor Destroy; override;
    { phase4_closure(): makes the comparisons of all folders below }
    procedure Phase4Closure;
    procedure EnsureSubdirs;
    function Left: string;
    function Right: string;
    function Hide: TStringArray;
    function Ignore: TStringArray;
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
    { nil if there is no such folder }
    function Subdir(const Name: string): TDircmp;
    function ReportText: string;
    function ReportPartialClosureText: string;
    function ReportFullClosureText: string;
    procedure Report;
    procedure ReportPartialClosure;
    procedure ReportFullClosure;
  end;
  TDircmpClass = class of TDircmp;

{ python -m filecmp [-r] A B }
procedure Demo(const Args: array of string);

implementation

uses
  Classes, GetOptX, Os, OsPath, PyErrors, PyIO, Stat, StringX, Sys;

const
  BUFSIZE = 8 * 1024;

  DEFAULT_IGNORES: array[0..7] of string = ('RCS', 'CVS', 'tags', '.git',
    '.hg', '.bzr', '_darcs', '__pycache__');

type
  { what is enough to see that a file has changed }
  TSig = record
    Kind, Size: Int64;
    MTime: Double;
  end;

  TCacheEntry = record
    F1, F2: string;
    S1, S2: TSig;
    Outcome: Boolean;
  end;

var
  { the results of earlier calls }
  Cache: array of TCacheEntry = nil;

function HostLib: TPathLib;
begin
  Result := {$IFDEF WINDOWS}OsPath.NtPathLib{$ELSE}
    OsPath.PosixPathLib{$ENDIF};
end;

procedure ClearCache;
begin
  Cache := nil;
end;

function DefaultIgnoresList: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(DEFAULT_IGNORES));
  for I := 0 to High(Result) do
    Result[I] := DEFAULT_IGNORES[I];
end;

{ _sig(os.stat(Path)) }
function Sig(const Path: string): TSig;
var
  St: TOsStatResult;
begin
  if Pos(#0, Path) > 0 then
    raise EPyValueError.Create('embedded null byte');
  St := Os.OsStat(Path);
  Result.Kind := Stat.StatSIfmt(St.st_mode);
  Result.Size := St.st_size;
  Result.MTime := St.st_mtime;
end;

function SameSig(const A, B: TSig): Boolean;
begin
  Result := (A.Kind = B.Kind) and (A.Size = B.Size) and
    (A.MTime = B.MTime);
end;

function DoCmp(const F1, F2: string): Boolean;
var
  Fp1: TIOBase;
  Fp2: TIOBase = nil;
  B1, B2: TByteArray;
begin
  Fp1 := PyIO.IoOpen(F1, 'rb');
  try
    Fp2 := PyIO.IoOpen(F2, 'rb');
    repeat
      B1 := (Fp1 as TBufferedIOBase).Read(BUFSIZE);
      B2 := (Fp2 as TBufferedIOBase).Read(BUFSIZE);
      if (Length(B1) <> Length(B2)) or
        ((B1 <> nil) and (CompareByte(B1[0], B2[0], Length(B1)) <> 0)) then
        Exit(False);
    until B1 = nil;
    Result := True;
  finally
    Fp2.Free;
    Fp1.Free;
  end;
end;

function Cmp(const F1, F2: string; Shallow: Boolean): Boolean;
var
  Entry: TCacheEntry;
  S1, S2: TSig;
begin
  S1 := Sig(F1);
  S2 := Sig(F2);
  if (S1.Kind <> S_IFREG) or (S2.Kind <> S_IFREG) then
    Exit(False);
  if Shallow and SameSig(S1, S2) then
    Exit(True);
  if S1.Size <> S2.Size then
    Exit(False);
  { a result from before counts only if both files are unchanged }
  for Entry in Cache do
    if (Entry.F1 = F1) and (Entry.F2 = F2) and SameSig(Entry.S1, S1) and
      SameSig(Entry.S2, S2) then
      Exit(Entry.Outcome);
  Result := DoCmp(F1, F2);
  { limit the maximum size of the cache }
  if Length(Cache) > 100 then
    ClearCache;
  Entry.F1 := F1;
  Entry.F2 := F2;
  Entry.S1 := S1;
  Entry.S2 := S2;
  Entry.Outcome := Result;
  Insert(Entry, Cache, Length(Cache));
end;

procedure Append(var Names: TStringArray; const Name: string);
begin
  Insert(Name, Names, Length(Names));
end;

procedure CmpFiles(const A, B: string; const Common: TStringArray;
  Shallow: Boolean; out SameFiles, DiffFiles, FunnyFiles: TStringArray);
var
  X: string;
begin
  SameFiles := nil;
  DiffFiles := nil;
  FunnyFiles := nil;
  for X in Common do
    try
      if Cmp(HostLib.Join([A, X]), HostLib.Join([B, X]), Shallow) then
        Append(SameFiles, X)
      else
        Append(DiffFiles, X);
    except
      { funny cases: can't stat, NUL bytes, etc. }
      on E: EPyError do
        if (E is EPyOSError) or (E is EPyValueError) then
          Append(FunnyFiles, X)
        else
          raise;
    end;
end;

{ ---- Directory comparison class ---- }

function CompareNames(List: TStringList; A, B: Integer): Integer;
begin
  Result := CompareStr(List[A], List[B]);
end;

{ sorted(set(Dir) - set(Skip)) }
function Filtered(const Dir: string; const Skip: TStringArray): TStringArray;
var
  Names, Hidden: TStringList;
  X: string;
  I: Integer;
begin
  Names := TStringList.Create;
  Hidden := TStringList.Create;
  try
    Hidden.CaseSensitive := True;
    Hidden.UseLocale := False;
    for X in Skip do
      Hidden.Add(X);
    Hidden.Sorted := True;
    for X in Os.OsListdir(Dir) do
      if Hidden.IndexOf(X) < 0 then
        Names.Add(X);
    Names.CustomSort(@CompareNames);
    Result := nil;
    SetLength(Result, Names.Count);
    for I := 0 to Names.Count - 1 do
      Result[I] := Names[I];
  finally
    Hidden.Free;
    Names.Free;
  end;
end;

{ the names of A in the form for comparisons, sorted }
function NormSet(const A: TStringArray): TStringList;
var
  X: string;
begin
  Result := TStringList.Create;
  Result.CaseSensitive := True;
  Result.UseLocale := False;
  Result.Sorted := True;
  for X in A do
    Result.Add(HostLib.NormCase(X));
end;

function ReprList(const Names: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + StringX.PythonReprStr(Names[I]);
  end;
  Result := '[' + Result + ']';
end;

constructor TDircmp.Create(const A, B: string);
begin
  CreateWith(A, B, DefaultIgnoresList, nil);
end;

constructor TDircmp.CreateWith(const A, B: string;
  const AIgnore, AHide: TStringArray);
begin
  inherited Create;
  FLeft := A;
  FRight := B;
  FHide := Copy(AHide);
  if AHide = nil then
  begin
    { Names never to be shown }
    Append(FHide, '.');
    Append(FHide, '..');
  end;
  FIgnore := Copy(AIgnore);
end;

destructor TDircmp.Destroy;
var
  Sd: TDircmp;
begin
  for Sd in FSubdirs do
    Sd.Free;
  inherited Destroy;
end;

procedure TDircmp.Need(Phase: Integer);
begin
  if FDone[Phase] then
    Exit;
  case Phase of
    0: Phase0;
    1: Phase1;
    2: Phase2;
    3: Phase3;
  else
    Phase4;
  end;
  FDone[Phase] := True;
end;

{ Compare everything except common subdirectories }
procedure TDircmp.Phase0;
var
  Skip: TStringArray;
begin
  Skip := Concat(FHide, FIgnore);
  FLeftList := Filtered(FLeft, Skip);
  FRightList := Filtered(FRight, Skip);
end;

{ Compute common names }
procedure TDircmp.Phase1;
var
  A: TStringList;
  B: TStringList = nil;
  X: string;
begin
  Need(0);
  FCommon := nil;
  FLeftOnly := nil;
  FRightOnly := nil;
  A := NormSet(FLeftList);
  try
    B := NormSet(FRightList);
    for X in FLeftList do
      if B.IndexOf(HostLib.NormCase(X)) >= 0 then
        Append(FCommon, X)
      else
        Append(FLeftOnly, X);
    for X in FRightList do
      if A.IndexOf(HostLib.NormCase(X)) < 0 then
        Append(FRightOnly, X);
  finally
    B.Free;
    A.Free;
  end;
end;

{ Distinguish files, directories, funnies }
procedure TDircmp.Phase2;
var
  X: string;
  AKind, BKind: Int64;

  { the kind of a file, or -1 if there is none to be found }
  function KindOf(const Dir: string): Int64;
  begin
    try
      Result := Stat.StatSIfmt(
        Os.OsStat(HostLib.Join([Dir, X])).st_mode);
    except
      on EPyOSError do
        Result := -1;
    end;
  end;

begin
  Need(1);
  FCommonDirs := nil;
  FCommonFiles := nil;
  FCommonFunny := nil;
  for X in FCommon do
  begin
    AKind := KindOf(FLeft);
    BKind := KindOf(FRight);
    if (AKind < 0) or (AKind <> BKind) then
      Append(FCommonFunny, X)
    else if AKind = S_IFDIR then
      Append(FCommonDirs, X)
    else if AKind = S_IFREG then
      Append(FCommonFiles, X)
    else
      Append(FCommonFunny, X);
  end;
end;

{ Find out differences between common files }
procedure TDircmp.Phase3;
begin
  Need(2);
  CmpFiles(FLeft, FRight, FCommonFiles, True, FSameFiles, FDiffFiles,
    FFunnyFiles);
end;

{ Find out differences between common subdirectories }
procedure TDircmp.Phase4;
var
  X: string;
  Sd: TDircmp;
begin
  Need(2);
  for Sd in FSubdirs do
    Sd.Free;
  FSubdirs := nil;
  { The hide and ignore properties are inherited from the parent }
  for X in FCommonDirs do
    Insert(TDircmpClass(ClassType).CreateWith(HostLib.Join([FLeft, X]),
      HostLib.Join([FRight, X]), FIgnore, FHide), FSubdirs,
      Length(FSubdirs));
end;

procedure TDircmp.Phase4Closure;
var
  Sd: TDircmp;
begin
  Phase4;
  FDone[4] := True;
  for Sd in FSubdirs do
    Sd.Phase4Closure;
end;

procedure TDircmp.EnsureSubdirs;
begin
  Need(4);
end;

function TDircmp.Left: string;
begin
  Result := FLeft;
end;

function TDircmp.Right: string;
begin
  Result := FRight;
end;

function TDircmp.Hide: TStringArray;
begin
  Result := Copy(FHide);
end;

function TDircmp.Ignore: TStringArray;
begin
  Result := Copy(FIgnore);
end;

function TDircmp.LeftList: TStringArray;
begin
  Need(0);
  Result := Copy(FLeftList);
end;

function TDircmp.RightList: TStringArray;
begin
  Need(0);
  Result := Copy(FRightList);
end;

function TDircmp.Common: TStringArray;
begin
  Need(1);
  Result := Copy(FCommon);
end;

function TDircmp.LeftOnly: TStringArray;
begin
  Need(1);
  Result := Copy(FLeftOnly);
end;

function TDircmp.RightOnly: TStringArray;
begin
  Need(1);
  Result := Copy(FRightOnly);
end;

function TDircmp.CommonDirs: TStringArray;
begin
  Need(2);
  Result := Copy(FCommonDirs);
end;

function TDircmp.CommonFiles: TStringArray;
begin
  Need(2);
  Result := Copy(FCommonFiles);
end;

function TDircmp.CommonFunny: TStringArray;
begin
  Need(2);
  Result := Copy(FCommonFunny);
end;

function TDircmp.SameFiles: TStringArray;
begin
  Need(3);
  Result := Copy(FSameFiles);
end;

function TDircmp.DiffFiles: TStringArray;
begin
  Need(3);
  Result := Copy(FDiffFiles);
end;

function TDircmp.FunnyFiles: TStringArray;
begin
  Need(3);
  Result := Copy(FFunnyFiles);
end;

function TDircmp.SubdirNames: TStringArray;
begin
  Need(4);
  Result := Copy(FCommonDirs);
end;

function TDircmp.Subdir(const Name: string): TDircmp;
var
  I: Integer;
begin
  Need(4);
  Result := nil;
  for I := 0 to High(FCommonDirs) do
    if FCommonDirs[I] = Name then
      Exit(FSubdirs[I]);
end;

{ Print a report on the differences between a and b. The lists are in order
  already. }
function TDircmp.ReportText: string;
var
  Text: string;

  procedure Show(const Title: string; const Names: TStringArray);
  begin
    if Names <> nil then
      Text := Text + Title + ' : ' + ReprList(Names) + #10;
  end;

begin
  { Output format is purposely lousy }
  Need(3);
  Text := 'diff ' + FLeft + ' ' + FRight + #10;
  Show('Only in ' + FLeft, FLeftOnly);
  Show('Only in ' + FRight, FRightOnly);
  Show('Identical files', FSameFiles);
  Show('Differing files', FDiffFiles);
  Show('Trouble with common files', FFunnyFiles);
  Show('Common subdirectories', FCommonDirs);
  Show('Common funny cases', FCommonFunny);
  Result := Text;
end;

function TDircmp.ReportPartialClosureText: string;
var
  Sd: TDircmp;
begin
  Result := ReportText;
  Need(4);
  for Sd in FSubdirs do
    Result := Result + #10 + Sd.ReportText;
end;

function TDircmp.ReportFullClosureText: string;
var
  Sd: TDircmp;
begin
  Result := ReportText;
  Need(4);
  for Sd in FSubdirs do
    Result := Result + #10 + Sd.ReportFullClosureText;
end;

{ In Python the text before an error has been printed, too. }

procedure TDircmp.Report;
begin
  Sys.SysStdout.Write(ReportText);
end;

procedure TDircmp.ReportPartialClosure;
var
  Sd: TDircmp;
begin
  Report;
  Need(4);
  for Sd in FSubdirs do
  begin
    Sys.SysStdout.Write(#10);
    Sd.Report;
  end;
end;

procedure TDircmp.ReportFullClosure;
var
  Sd: TDircmp;
begin
  Report;
  Need(4);
  for Sd in FSubdirs do
  begin
    Sys.SysStdout.Write(#10);
    Sd.ReportFullClosure;
  end;
end;

procedure Demo(const Args: array of string);
var
  Options: TOptPairArray;
  Rest: TStringArray;
  Dd: TDircmp;
begin
  Options := GetOptX.GetOpt(Args, 'r', [], Rest);
  if Length(Rest) <> 2 then
    raise EGetoptError.Create('need exactly two args', '');
  Dd := TDircmp.Create(Rest[0], Rest[1]);
  try
    if Options <> nil then
      Dd.ReportFullClosure
    else
      Dd.Report;
  finally
    Dd.Free;
  end;
end;

end.
