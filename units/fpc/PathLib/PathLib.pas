unit PathLib;

{ PathLib - Free Pascal port of Python's pathlib module.

  Retranslated from CPython 3.12.13 Lib/pathlib.py in source order:
  the globbing helpers (_make_selector, _compile_pattern,
  _compile_pattern_lines and the _Selector family), _PathParents,
  PurePath (_parse_path, _load_parts, _from_parsed_parts,
  _format_parsed_parts, str/repr/as_posix/as_uri, _str_normcase,
  _parts_normcase, _lines, equality and ordering, drive/root/anchor,
  name/suffix/suffixes/stem, with_name/with_stem/with_suffix,
  relative_to/is_relative_to, parts, joinpath, parent/parents,
  is_absolute, is_reserved, match), PurePosixPath, PureWindowsPath and
  Path (stat/lstat, exists, the is_* tests, samefile, read/write
  bytes and text, iterdir, _make_child_relpath, glob, rglob, walk,
  cwd, home, absolute, resolve, owner, group, readlink, touch, mkdir,
  chmod, lchmod, unlink, rmdir, rename, replace, symlink_to,
  hardlink_to, expanduser).

  os.path is the OsPath unit (splitroot, splitdrive, join, abspath,
  expanduser per flavour); fnmatch.translate is FnMatch and the
  regular expressions run on the Re unit.

  Adaptations:
  - Paths are value records (TPurePath, TPath) with functions in place
    of classes and methods; TPurePath keeps the raw argument strings
    like _raw_paths. Ordering and equality are explicit functions;
    comparing paths of different flavours raises EPathLibTypeError as
    the operators do. Hash equality is _str_normcase equality
    (PurePathNormCase).
  - Results that Python yields lazily (iterdir, glob, rglob, walk) are
    materialised arrays; errors that Python raises while iterating
    are raised by the call. PathWalk takes an optional hook that may
    change DirNames before a top-down walk descends, as a caller of
    walk() can.
  - Text is UTF-8 (read_text/write_text with the default encoding of a
    UTF-8 locale; write_text returns the number of code points).
  - case-insensitive comparison and str.splitlines in match() act on
    ASCII and on '\n' only.
  - POSIX host: os.stat/lstat/open/mkdir/chmod/utime/unlink/rmdir/
    rename/symlink/link/readlink over BaseUnix and libc;
    owner()/group() use getpwuid/getgrgid; realpath and ismount are
    translated from posixpath. chmod(follow_symlinks=False) is
    lstat + chmod, raising NotImplementedError for a symlink as
    glibc's fchmodat(AT_SYMLINK_NOFOLLOW) does under CPython.
  - Windows host: stat comes from the file attributes (mode built as
    CPython's attributes_to_mode), symlinks and junctions are not
    detected (is_symlink/is_junction are False), resolve() is
    abspath, readlink/symlink_to/hardlink_to/owner/group raise
    NotImplementedError, and OSError messages carry the Windows
    error text.
  - ~user in expanduser follows OsPath, with the users of PwdX. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EPathLibError = class(Exception)
  public
    function PyName: string; virtual;
  end;
  EPathLibValueError = class(EPathLibError)
  public
    function PyName: string; override;
  end;
  EPathLibIndexError = class(EPathLibError)
  public
    function PyName: string; override;
  end;
  EPathLibTypeError = class(EPathLibError)
  public
    function PyName: string; override;
  end;
  EPathLibNotImplementedError = class(EPathLibError)
  public
    function PyName: string; override;
  end;
  EPathLibRuntimeError = class(EPathLibError)
  public
    function PyName: string; override;
  end;
  EPathLibKeyError = class(EPathLibError)
  public
    function PyName: string; override;
  end;
  EPathLibUnicodeDecodeError = class(EPathLibError)
  public
    function PyName: string; override;
  end;
  EPathLibOSError = class(EPathLibError)
  public
    Errno: Integer;
    WinError: Integer;
    Filename, Filename2: string;
    HasFilename, HasFilename2: Boolean;
    function PyName: string; override;
  end;

  TPurePathKind = (pkPosix, pkWindows);

  TPurePath = record
    Kind: TPurePathKind;
    Raw: TStringArray;   { _raw_paths }
    Drv: string;
    Root: string;
    Parts: TStringArray; { _tail }
  end;

  TPurePathArray = array of TPurePath;

  TPath = record
    Pure: TPurePath;
  end;

  TPathArray = array of TPath;

  { None/True/False for case_sensitive }
  TPathCase = (pcDefault, pcSensitive, pcInsensitive);

  TStatResult = record
    Mode: LongWord;
    Ino, Dev, NLink: QWord;
    Uid, Gid: LongWord;
    Size: Int64;
    ATime, MTime, CTime: Double;
  end;

  TWalkEntry = record
    DirPath: TPath;
    DirNames, FileNames: TStringArray;
  end;
  TWalkEntries = array of TWalkEntry;

  { called for each top-down entry before the walk descends; may change
    DirNames (prune or reorder) }
  TPathWalkHook = procedure(Data: Pointer; const DirPath: TPath;
    var DirNames: TStringArray);
  TPathWalkErrorHook = procedure(Data: Pointer; E: EPathLibOSError);

{ ---- PurePath ---- }

function PurePathNew(Kind: TPurePathKind;
  const Args: array of string): TPurePath;
function PurePosixPath(const S: string): TPurePath; overload;
function PurePosixPath(const Args: array of string): TPurePath; overload;
function PureWindowsPath(const S: string): TPurePath; overload;
function PureWindowsPath(const Args: array of string): TPurePath; overload;
{ PurePath(): the host flavour }
function PurePathHost(const Args: array of string): TPurePath;
function PurePathToString(const P: TPurePath): string;
function PurePathRepr(const P: TPurePath): string;
function PurePathClassName(const P: TPurePath): string;
function PurePathSep(const P: TPurePath): Char;
function PurePathAsPosix(const P: TPurePath): string;
function PurePathAsUri(const P: TPurePath): string;
function PurePathDrive(const P: TPurePath): string;
function PurePathRoot(const P: TPurePath): string;
function PurePathAnchor(const P: TPurePath): string;
function PurePathParts(const P: TPurePath): TStringArray;
function PurePathIsAbsolute(const P: TPurePath): Boolean;
function PurePathIsReserved(const P: TPurePath): Boolean;
function PurePathName(const P: TPurePath): string;
function PurePathStem(const P: TPurePath): string;
function PurePathSuffix(const P: TPurePath): string;
function PurePathSuffixes(const P: TPurePath): TStringArray;
function PurePathParent(const P: TPurePath): TPurePath;
function PurePathParents(const P: TPurePath): TPurePathArray;
function PurePathParentsCount(const P: TPurePath): Integer;
{ parents[Idx]; negative indexes count from the end }
function PurePathParentsItem(const P: TPurePath; Idx: Integer): TPurePath;
function PurePathWithName(const P: TPurePath; const Name: string): TPurePath;
function PurePathWithStem(const P: TPurePath; const Stem: string): TPurePath;
function PurePathWithSuffix(const P: TPurePath;
  const Suffix: string): TPurePath;
function PurePathJoin(const P: TPurePath; const Other: string): TPurePath;
function PurePathJoinMany(const P: TPurePath;
  const Others: array of string): TPurePath;
function PurePathJoinPath(const P: TPurePath;
  const Other: TPurePath): TPurePath;
{ key / self }
function PurePathRJoin(const Key: string; const P: TPurePath): TPurePath;
function PurePathRelativeTo(const P: TPurePath; const Other: string;
  WalkUp: Boolean = False): TPurePath; overload;
function PurePathRelativeTo(const P, Other: TPurePath;
  WalkUp: Boolean = False): TPurePath; overload;
function PurePathIsRelativeTo(const P: TPurePath;
  const Other: string): Boolean; overload;
function PurePathIsRelativeTo(const P, Other: TPurePath): Boolean; overload;
function PurePathMatch(const P: TPurePath; const Pattern: string;
  CaseSensitive: TPathCase = pcDefault): Boolean;
function PurePathMatchCS(const P: TPurePath; const Pattern: string;
  CaseSensitive: Boolean): Boolean;
{ _str_normcase: equal values mean equal paths and equal hashes }
function PurePathNormCase(const P: TPurePath): string;
function PurePathEqual(const A, B: TPurePath): Boolean;
{ <, <=, >, >= (EPathLibTypeError across flavours) }
function PurePathLess(const A, B: TPurePath): Boolean;
function PurePathLessEqual(const A, B: TPurePath): Boolean;
function PurePathGreater(const A, B: TPurePath): Boolean;
function PurePathGreaterEqual(const A, B: TPurePath): Boolean;

{ ---- Path (the host flavour) ---- }

function PathCreate(const S: string): TPath; overload;
function PathCreate(const Args: array of string): TPath; overload;
function PathFromPure(const P: TPurePath): TPath;
function PathStr(const P: TPath): string;
function PathRepr(const P: TPath): string;
function PathJoin(const P: TPath; const Other: string): TPath;
function PathStat(const P: TPath; FollowSymlinks: Boolean = True): TStatResult;
function PathLStat(const P: TPath): TStatResult;
function PathExists(const P: TPath; FollowSymlinks: Boolean = True): Boolean;
function PathIsDir(const P: TPath): Boolean;
function PathIsFile(const P: TPath): Boolean;
function PathIsMount(const P: TPath): Boolean;
function PathIsSymlink(const P: TPath): Boolean;
function PathIsJunction(const P: TPath): Boolean;
function PathIsBlockDevice(const P: TPath): Boolean;
function PathIsCharDevice(const P: TPath): Boolean;
function PathIsFifo(const P: TPath): Boolean;
function PathIsSocket(const P: TPath): Boolean;
function PathSameFile(const P: TPath; const Other: string): Boolean;
  overload;
function PathSameFile(const P, Other: TPath): Boolean; overload;
function PathStatSize(const P: TPath): Int64;
function PathReadBytes(const P: TPath): TByteArray;
function PathReadText(const P: TPath): string;
function PathWriteBytes(const P: TPath; const Data: TByteArray): Integer;
function PathWriteText(const P: TPath; const Text: string): Integer;
function PathIterDir(const P: TPath): TPathArray;
function PathGlob(const P: TPath; const Pattern: string;
  CaseSensitive: TPathCase = pcDefault): TPathArray;
function PathRGlob(const P: TPath; const Pattern: string;
  CaseSensitive: TPathCase = pcDefault): TPathArray;
function PathWalk(const P: TPath; TopDown: Boolean = True;
  FollowSymlinks: Boolean = False; Hook: TPathWalkHook = nil;
  OnError: TPathWalkErrorHook = nil; Data: Pointer = nil): TWalkEntries;
function PathCurrentDir: TPath;
function PathHome: TPath;
function PathAbsolute(const P: TPath): TPath;
function PathResolve(const P: TPath; Strict: Boolean = False): TPath;
function PathOwner(const P: TPath): string;
function PathGroup(const P: TPath): string;
function PathReadLink(const P: TPath): TPath;
procedure PathTouch(const P: TPath; ExistOk: Boolean = True;
  Mode: LongWord = $1B6);
procedure PathMkDir(const P: TPath; Parents: Boolean = False;
  ExistOk: Boolean = False; Mode: LongWord = $1FF);
procedure PathChmod(const P: TPath; Mode: LongWord;
  FollowSymlinks: Boolean = True);
procedure PathLChmod(const P: TPath; Mode: LongWord);
procedure PathUnlink(const P: TPath; MissingOk: Boolean = False);
procedure PathRmDir(const P: TPath);
function PathRename(const P: TPath; const Target: string): TPath;
function PathReplace(const P: TPath; const Target: string): TPath;
procedure PathSymlinkTo(const P: TPath; const Target: string;
  TargetIsDirectory: Boolean = False);
procedure PathHardlinkTo(const P: TPath; const Target: string);
function PathExpandUser(const P: TPath): TPath;

{ Python repr() of a str }
function PathPyRepr(const S: string): string;

implementation

uses
  Classes, OsPath, FnMatch, Re
  {$IFDEF UNIX}, BaseUnix, Unix, PwdX{$ENDIF}
  {$IFDEF WINDOWS}, Windows{$ENDIF};

const
  S_IFMT = $F000;
  S_IFSOCK = $C000;
  S_IFLNK = $A000;
  S_IFREG = $8000;
  S_IFBLK = $6000;
  S_IFDIR = $4000;
  S_IFCHR = $2000;
  S_IFIFO = $1000;

  ENOENT_ = 2;
  EBADF_ = 9;
  ENOTDIR_ = 20;
  ELOOP_ = 40;

{ ---- exceptions ---- }

function EPathLibError.PyName: string;
begin
  Result := 'Exception';
end;

function EPathLibValueError.PyName: string;
begin
  Result := 'ValueError';
end;

function EPathLibIndexError.PyName: string;
begin
  Result := 'IndexError';
end;

function EPathLibTypeError.PyName: string;
begin
  Result := 'TypeError';
end;

function EPathLibNotImplementedError.PyName: string;
begin
  Result := 'NotImplementedError';
end;

function EPathLibRuntimeError.PyName: string;
begin
  Result := 'RuntimeError';
end;

function EPathLibKeyError.PyName: string;
begin
  Result := 'KeyError';
end;

function EPathLibUnicodeDecodeError.PyName: string;
begin
  Result := 'UnicodeDecodeError';
end;

function EPathLibOSError.PyName: string;
begin
  case Errno of
    2: Result := 'FileNotFoundError';
    17: Result := 'FileExistsError';
    20: Result := 'NotADirectoryError';
    21: Result := 'IsADirectoryError';
    1, 13: Result := 'PermissionError';
  else
    Result := 'OSError';
  end;
end;

function PathPyRepr(const S: string): string;
var
  Q: Char;
  I: Integer;
  C: Char;
begin
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Q := '"'
  else
    Q := '''';
  Result := Q;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    case C of
      '\': Result := Result + '\\';
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      #0..#8, #11, #12, #14..#31, #127:
        Result := Result + '\x' + LowerCase(IntToHex(Ord(C), 2));
    else
      if C = Q then
        Result := Result + '\' + Q
      else
        Result := Result + C;
    end;
  end;
  Result := Result + Q;
end;

{ ---- small helpers ---- }

var
  { made once: they have no state }
  NtFlavor, PosixFlavor: TPathLib;

function Flav(Kind: TPurePathKind): TPathLib;
begin
  if Kind = pkWindows then
    Result := NtFlavor
  else
    Result := PosixFlavor;
end;

function SepOf(Kind: TPurePathKind): Char;
begin
  if Kind = pkWindows then
    Result := '\'
  else
    Result := '/';
end;

function HostKind: TPurePathKind;
begin
  {$IFDEF WINDOWS}
  Result := pkWindows;
  {$ELSE}
  Result := pkPosix;
  {$ENDIF}
end;

function SplitOn(const S: string; Sep: Char): TStringArray;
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

function JoinStr(const A: array of string; const Sep: string): string;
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

function Slice(const A: TStringArray; Lo, Hi: Integer): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  if Lo < 0 then
    Lo := 0;
  if Hi > Length(A) then
    Hi := Length(A);
  if Hi <= Lo then
    Exit;
  SetLength(Result, Hi - Lo);
  for I := Lo to Hi - 1 do
    Result[I - Lo] := A[I];
end;

function Append(const A: TStringArray; const S: string): TStringArray;
begin
  Result := Copy(A, 0, Length(A));
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := S;
end;

function Concat2(const A, B: TStringArray): TStringArray;
var
  I: Integer;
begin
  Result := Copy(A, 0, Length(A));
  SetLength(Result, Length(A) + Length(B));
  for I := 0 to High(B) do
    Result[Length(A) + I] := B[I];
end;

function OneStr(const S: string): TStringArray;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := S;
end;

function StartsWith(const S, Prefix: string): Boolean;
begin
  Result := Copy(S, 1, Length(Prefix)) = Prefix;
end;

function EndsWith(const S, Suffix: string): Boolean;
begin
  Result := (Length(S) >= Length(Suffix)) and
    (Copy(S, Length(S) - Length(Suffix) + 1, Length(Suffix)) = Suffix);
end;

function RFindDot(const S: string): Integer;
var
  I: Integer;
begin
  for I := Length(S) downto 1 do
    if S[I] = '.' then
      Exit(I);
  Result := 0;
end;

function LowerAscii(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if Result[I] in ['A'..'Z'] then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function UpperAscii(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if Result[I] in ['a'..'z'] then
      Result[I] := Chr(Ord(Result[I]) - 32);
end;

{ ---- PurePath core ---- }

{ _is_case_sensitive(flavour) }
function IsCaseSensitive(Kind: TPurePathKind): Boolean;
begin
  Result := Flav(Kind).NormCase('Aa') = 'Aa';
end;

{ _parse_path }
procedure ParsePath(Kind: TPurePathKind; Path: string; out Drv, Root: string;
  out Parsed: TStringArray);
var
  Sep: Char;
  T: TStringTriple;
  DrvParts, Rel: TStringArray;
  I, N: Integer;
begin
  Drv := '';
  Root := '';
  Parsed := nil;
  if Path = '' then
    Exit;
  Sep := SepOf(Kind);
  if Kind = pkWindows then
    Path := StringReplace(Path, '/', '\', [rfReplaceAll]);
  T := Flav(Kind).SplitRoot(Path);
  Drv := T.Drive;
  Root := T.Root;
  if (Root = '') and StartsWith(Drv, Sep) and not EndsWith(Drv, Sep) then
  begin
    DrvParts := SplitOn(Drv, Sep);
    if (Length(DrvParts) = 4) and (DrvParts[2] <> '') and (Pos(DrvParts[2], '?.') = 0) then
      Root := Sep
    else if Length(DrvParts) = 6 then
      Root := Sep;
  end;
  Rel := SplitOn(T.Tail, Sep);
  N := 0;
  SetLength(Parsed, Length(Rel));
  for I := 0 to High(Rel) do
    if (Rel[I] <> '') and (Rel[I] <> '.') then
    begin
      Parsed[N] := Rel[I];
      Inc(N);
    end;
  SetLength(Parsed, N);
end;

{ __init__ + _load_parts }
function PurePathNew(Kind: TPurePathKind;
  const Args: array of string): TPurePath;
var
  I: Integer;
  Path: string;
begin
  Result.Kind := Kind;
  Result.Raw := nil;
  SetLength(Result.Raw, Length(Args));
  for I := 0 to High(Args) do
    Result.Raw[I] := Args[I];
  if Length(Args) = 0 then
    Path := ''
  else if Length(Args) = 1 then
    Path := Args[0]
  else
    Path := Flav(Kind).Join(Args);
  ParsePath(Kind, Path, Result.Drv, Result.Root, Result.Parts);
end;

{ _format_parsed_parts }
function FormatParsedParts(Kind: TPurePathKind; const Drv, Root: string;
  Tail: TStringArray): string;
begin
  if (Drv <> '') or (Root <> '') then
    Exit(Drv + Root + JoinStr(Tail, SepOf(Kind)));
  if (Length(Tail) > 0) and (Flav(Kind).SplitDrive(Tail[0]).Head <> '') then
    Tail := Concat2(OneStr('.'), Tail);
  Result := JoinStr(Tail, SepOf(Kind));
end;

{ _from_parsed_parts }
function FromParsedParts(Kind: TPurePathKind; const Drv, Root: string;
  const Tail: TStringArray): TPurePath;
begin
  Result.Kind := Kind;
  Result.Raw := OneStr(FormatParsedParts(Kind, Drv, Root, Tail));
  Result.Drv := Drv;
  Result.Root := Root;
  Result.Parts := Copy(Tail, 0, Length(Tail));
end;

function PurePosixPath(const S: string): TPurePath;
begin
  Result := PurePathNew(pkPosix, [S]);
end;

function PurePosixPath(const Args: array of string): TPurePath;
begin
  Result := PurePathNew(pkPosix, Args);
end;

function PureWindowsPath(const S: string): TPurePath;
begin
  Result := PurePathNew(pkWindows, [S]);
end;

function PureWindowsPath(const Args: array of string): TPurePath;
begin
  Result := PurePathNew(pkWindows, Args);
end;

function PurePathHost(const Args: array of string): TPurePath;
begin
  Result := PurePathNew(HostKind, Args);
end;

function PurePathToString(const P: TPurePath): string;
begin
  Result := FormatParsedParts(P.Kind, P.Drv, P.Root, P.Parts);
  if Result = '' then
    Result := '.';
end;

function PurePathSep(const P: TPurePath): Char;
begin
  Result := SepOf(P.Kind);
end;

function PurePathClassName(const P: TPurePath): string;
begin
  if P.Kind = pkWindows then
    Result := 'PureWindowsPath'
  else
    Result := 'PurePosixPath';
end;

function PurePathAsPosix(const P: TPurePath): string;
begin
  Result := StringReplace(PurePathToString(P), SepOf(P.Kind), '/',
    [rfReplaceAll]);
end;

function PurePathRepr(const P: TPurePath): string;
begin
  Result := PurePathClassName(P) + '(' + PathPyRepr(PurePathAsPosix(P)) + ')';
end;

{ urllib.parse.quote_from_bytes(path) with the default safe '/' }
function UrlQuote(const S: string): string;
const
  ALWAYS = ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '-', '~', '/'];
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if S[I] in ALWAYS then
      Result := Result + S[I]
    else
      Result := Result + '%' + IntToHex(Ord(S[I]), 2);
end;

function PurePathAsUri(const P: TPurePath): string;
var
  Drive, Prefix, Path: string;
begin
  if not PurePathIsAbsolute(P) then
    raise EPathLibValueError.Create(
      'relative path can''t be expressed as a file URI');
  Drive := P.Drv;
  if (Length(Drive) = 2) and (Drive[2] = ':') then
  begin
    Prefix := 'file:///' + Drive;
    Path := Copy(PurePathAsPosix(P), 3, MaxInt);
  end
  else if Drive <> '' then
  begin
    Prefix := 'file:';
    Path := PurePathAsPosix(P);
  end
  else
  begin
    Prefix := 'file://';
    Path := PurePathToString(P);
  end;
  Result := Prefix + UrlQuote(Path);
end;

function PurePathNormCase(const P: TPurePath): string;
begin
  if IsCaseSensitive(P.Kind) then
    Result := PurePathToString(P)
  else
    Result := LowerAscii(PurePathToString(P));
end;

function PartsNormCase(const P: TPurePath): TStringArray;
begin
  Result := SplitOn(PurePathNormCase(P), SepOf(P.Kind));
end;

{ _lines }
function Lines(const P: TPurePath): string;
var
  S: string;
  I: Integer;
  Sep: Char;
begin
  S := PurePathToString(P);
  if S = '.' then
    Exit('');
  Sep := SepOf(P.Kind);
  Result := S;
  for I := 1 to Length(Result) do
    if Result[I] = Sep then
      Result[I] := #10
    else if Result[I] = #10 then
      Result[I] := Sep;
end;

function PurePathEqual(const A, B: TPurePath): Boolean;
begin
  Result := (A.Kind = B.Kind) and (PurePathNormCase(A) = PurePathNormCase(B));
end;

function CompareParts(const A, B: TPurePath; const Op: string): Integer;
var
  PA, PB: TStringArray;
  I, C: Integer;
begin
  if A.Kind <> B.Kind then
    raise EPathLibTypeError.Create('''' + Op +
      ''' not supported between instances of ''' + PurePathClassName(A) +
      ''' and ''' + PurePathClassName(B) + '''');
  PA := PartsNormCase(A);
  PB := PartsNormCase(B);
  for I := 0 to High(PA) do
  begin
    if I > High(PB) then
      Break;
    C := CompareStr(PA[I], PB[I]);
    if C <> 0 then
      Exit(C);
  end;
  Result := Length(PA) - Length(PB);
end;

function PurePathLess(const A, B: TPurePath): Boolean;
begin
  Result := CompareParts(A, B, '<') < 0;
end;

function PurePathLessEqual(const A, B: TPurePath): Boolean;
begin
  Result := CompareParts(A, B, '<=') <= 0;
end;

function PurePathGreater(const A, B: TPurePath): Boolean;
begin
  Result := CompareParts(A, B, '>') > 0;
end;

function PurePathGreaterEqual(const A, B: TPurePath): Boolean;
begin
  Result := CompareParts(A, B, '>=') >= 0;
end;

function PurePathDrive(const P: TPurePath): string;
begin
  Result := P.Drv;
end;

function PurePathRoot(const P: TPurePath): string;
begin
  Result := P.Root;
end;

function PurePathAnchor(const P: TPurePath): string;
begin
  Result := P.Drv + P.Root;
end;

function PurePathName(const P: TPurePath): string;
begin
  if Length(P.Parts) = 0 then
    Exit('');
  Result := P.Parts[High(P.Parts)];
end;

function PurePathSuffix(const P: TPurePath): string;
var
  Name: string;
  I: Integer;
begin
  Name := PurePathName(P);
  I := RFindDot(Name) - 1;   { 0-based like str.rfind }
  if (0 < I) and (I < Length(Name) - 1) then
    Result := Copy(Name, I + 1, MaxInt)
  else
    Result := '';
end;

function PurePathSuffixes(const P: TPurePath): TStringArray;
var
  Name: string;
  I: Integer;
  Pieces: TStringArray;
begin
  Result := nil;
  Name := PurePathName(P);
  if EndsWith(Name, '.') then
    Exit;
  I := 1;
  while (I <= Length(Name)) and (Name[I] = '.') do
    Inc(I);
  Name := Copy(Name, I, MaxInt);
  Pieces := SplitOn(Name, '.');
  SetLength(Result, Length(Pieces) - 1);
  for I := 1 to High(Pieces) do
    Result[I - 1] := '.' + Pieces[I];
end;

function PurePathStem(const P: TPurePath): string;
var
  Name: string;
  I: Integer;
begin
  Name := PurePathName(P);
  I := RFindDot(Name) - 1;
  if (0 < I) and (I < Length(Name) - 1) then
    Result := Copy(Name, 1, I)
  else
    Result := Name;
end;

function PurePathWithName(const P: TPurePath; const Name: string): TPurePath;
var
  F: TPathLib;
begin
  if PurePathName(P) = '' then
    raise EPathLibValueError.Create(PurePathRepr(P) + ' has an empty name');
  F := Flav(P.Kind);
  if (Name = '') or (Pos(F.Sep, Name) > 0) or
    ((F.AltSep <> #0) and (Pos(F.AltSep, Name) > 0)) or (Name = '.') then
    raise EPathLibValueError.Create('Invalid name ' + PathPyRepr(Name));
  Result := FromParsedParts(P.Kind, P.Drv, P.Root,
    Append(Slice(P.Parts, 0, Length(P.Parts) - 1), Name));
end;

function PurePathWithStem(const P: TPurePath; const Stem: string): TPurePath;
begin
  Result := PurePathWithName(P, Stem + PurePathSuffix(P));
end;

function PurePathWithSuffix(const P: TPurePath;
  const Suffix: string): TPurePath;
var
  F: TPathLib;
  Name, OldSuffix: string;
begin
  F := Flav(P.Kind);
  if (Pos(F.Sep, Suffix) > 0) or
    ((F.AltSep <> #0) and (Pos(F.AltSep, Suffix) > 0)) then
    raise EPathLibValueError.Create('Invalid suffix ' + PathPyRepr(Suffix));
  if ((Suffix <> '') and not StartsWith(Suffix, '.')) or (Suffix = '.') then
    raise EPathLibValueError.Create('Invalid suffix ' + PathPyRepr(Suffix));
  Name := PurePathName(P);
  if Name = '' then
    raise EPathLibValueError.Create(PurePathRepr(P) + ' has an empty name');
  OldSuffix := PurePathSuffix(P);
  if OldSuffix = '' then
    Name := Name + Suffix
  else
    Name := Copy(Name, 1, Length(Name) - Length(OldSuffix)) + Suffix;
  Result := FromParsedParts(P.Kind, P.Drv, P.Root,
    Append(Slice(P.Parts, 0, Length(P.Parts) - 1), Name));
end;

{ with_segments(self, *segments) }
function WithSegments(const P: TPurePath;
  const Others: array of string): TPurePath;
var
  Args: TStringArray;
  I: Integer;
begin
  Args := Copy(P.Raw, 0, Length(P.Raw));
  for I := 0 to High(Others) do
    Args := Append(Args, Others[I]);
  Result := PurePathNew(P.Kind, Args);
end;

function PurePathJoinMany(const P: TPurePath;
  const Others: array of string): TPurePath;
begin
  Result := WithSegments(P, Others);
end;

function PurePathJoin(const P: TPurePath; const Other: string): TPurePath;
begin
  Result := WithSegments(P, [Other]);
end;

{ joinpath with a path argument: a path of the other flavour joins as
  its as_posix() string (GH-103631) }
function PurePathJoinPath(const P: TPurePath;
  const Other: TPurePath): TPurePath;
begin
  if Other.Kind <> P.Kind then
    Result := WithSegments(P, [PurePathAsPosix(Other)])
  else
    Result := WithSegments(P, Other.Raw);
end;

function PurePathRJoin(const Key: string; const P: TPurePath): TPurePath;
begin
  Result := PurePathNew(P.Kind, Concat2(OneStr(Key), P.Raw));
end;

function PurePathParent(const P: TPurePath): TPurePath;
begin
  if Length(P.Parts) = 0 then
    Exit(P);
  Result := FromParsedParts(P.Kind, P.Drv, P.Root,
    Slice(P.Parts, 0, Length(P.Parts) - 1));
end;

function PurePathParentsCount(const P: TPurePath): Integer;
begin
  Result := Length(P.Parts);
end;

{ _PathParents.__getitem__ }
function PurePathParentsItem(const P: TPurePath; Idx: Integer): TPurePath;
var
  N: Integer;
begin
  N := Length(P.Parts);
  if (Idx >= N) or (Idx < -N) then
    raise EPathLibIndexError.Create(IntToStr(Idx));
  if Idx < 0 then
    Idx := Idx + N;
  Result := FromParsedParts(P.Kind, P.Drv, P.Root,
    Slice(P.Parts, 0, N - Idx - 1));
end;

function PurePathParents(const P: TPurePath): TPurePathArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(P.Parts));
  for I := 0 to High(Result) do
    Result[I] := PurePathParentsItem(P, I);
end;

function PurePathIsAbsolute(const P: TPurePath): Boolean;
var
  I: Integer;
begin
  if P.Kind = pkWindows then
    Exit((P.Drv <> '') and (P.Root <> ''));
  { optimisation in CPython: work with raw paths on POSIX }
  for I := 0 to High(P.Raw) do
    if StartsWith(P.Raw[I], '/') then
      Exit(True);
  Result := False;
end;

function PartitionHead(const S: string; C: Char): string;
var
  I: Integer;
begin
  I := Pos(C, S);
  if I = 0 then
    Result := S
  else
    Result := Copy(S, 1, I - 1);
end;

function IsWinReservedName(const N: string): Boolean;
const
  BASE: array[0..5] of string = ('CON', 'PRN', 'AUX', 'NUL', 'CONIN$',
    'CONOUT$');
  { '\xb9\xb2\xb3' upper-case to themselves; as UTF-8 }
  DIG: array[0..11] of string = ('1', '2', '3', '4', '5', '6', '7', '8', '9',
    #$C2#$B9, #$C2#$B2, #$C2#$B3);
var
  I: Integer;
begin
  for I := 0 to High(BASE) do
    if N = BASE[I] then
      Exit(True);
  for I := 0 to High(DIG) do
    if (N = 'COM' + DIG[I]) or (N = 'LPT' + DIG[I]) then
      Exit(True);
  Result := False;
end;

function PurePathIsReserved(const P: TPurePath): Boolean;
var
  Name: string;
  I: Integer;
begin
  if (P.Kind = pkPosix) or (Length(P.Parts) = 0) then
    Exit(False);
  if StartsWith(P.Drv, '\\') then
    Exit(False);
  Name := PartitionHead(PartitionHead(P.Parts[High(P.Parts)], '.'), ':');
  I := Length(Name);
  while (I >= 1) and (Name[I] = ' ') do
    Dec(I);
  Name := Copy(Name, 1, I);
  Result := IsWinReservedName(UpperAscii(Name));
end;

function PurePathIsRelativeTo(const P, Other: TPurePath): Boolean;
var
  I: Integer;
begin
  if PurePathEqual(Other, P) then
    Exit(True);
  for I := 0 to Length(P.Parts) - 1 do
    if PurePathEqual(PurePathParentsItem(P, I), Other) then
      Exit(True);
  Result := False;
end;

function PurePathIsRelativeTo(const P: TPurePath;
  const Other: string): Boolean;
begin
  Result := PurePathIsRelativeTo(P, PurePathNew(P.Kind, [Other]));
end;

function PurePathRelativeTo(const P, Other: TPurePath;
  WalkUp: Boolean): TPurePath;
var
  Step, I: Integer;
  Path: TPurePath;
  Found: Boolean;
  Parts: TStringArray;
begin
  Found := False;
  Step := 0;
  for Step := 0 to Length(Other.Parts) do
  begin
    if Step = 0 then
      Path := Other
    else
      Path := PurePathParentsItem(Other, Step - 1);
    if PurePathIsRelativeTo(P, Path) then
    begin
      Found := True;
      Break;
    end
    else if not WalkUp then
      raise EPathLibValueError.Create(PathPyRepr(PurePathToString(P)) +
        ' is not in the subpath of ' + PathPyRepr(PurePathToString(Other)))
    else if PurePathName(Path) = '..' then
      raise EPathLibValueError.Create('''..'' segment in ' +
        PathPyRepr(PurePathToString(Other)) + ' cannot be walked');
  end;
  if not Found then
    raise EPathLibValueError.Create(PathPyRepr(PurePathToString(P)) +
      ' and ' + PathPyRepr(PurePathToString(Other)) +
      ' have different anchors');
  Parts := nil;
  for I := 1 to Step do
    Parts := Append(Parts, '..');
  Parts := Concat2(Parts, Slice(P.Parts, Length(Path.Parts), Length(P.Parts)));
  Result := PurePathNew(P.Kind, Parts);
end;

function PurePathRelativeTo(const P: TPurePath; const Other: string;
  WalkUp: Boolean): TPurePath;
begin
  Result := PurePathRelativeTo(P, PurePathNew(P.Kind, [Other]), WalkUp);
end;

function PurePathParts(const P: TPurePath): TStringArray;
begin
  if (P.Drv <> '') or (P.Root <> '') then
    Result := Concat2(OneStr(P.Drv + P.Root), P.Parts)
  else
    Result := Copy(P.Parts, 0, Length(P.Parts));
end;

{ ---- pattern helpers ---- }

const
  FNMATCH_PREFIX = '(?s:';
  FNMATCH_SUFFIX = ')\Z';

{ fnmatch.translate(pat)[_FNMATCH_SLICE] }
function TranslateSliced(const Pat: string): string;
var
  T: string;
begin
  T := FnMatchTranslate(Pat);
  Result := Copy(T, Length(FNMATCH_PREFIX) + 1,
    Length(T) - Length(FNMATCH_PREFIX) - Length(FNMATCH_SUFFIX));
end;

function CaseFlag(CaseSensitive: Boolean): Integer;
begin
  if CaseSensitive then
    Result := RE_NOFLAG
  else
    Result := RE_IGNORECASE;
end;

{ _compile_pattern_lines }
function CompilePatternLines(const PatternLines: string;
  CaseSensitive: Boolean): TRePattern;
var
  Parts: string;
  I, Start: Integer;
  Part: string;
begin
  Parts := '^';
  Start := 1;
  I := 1;
  while Start <= Length(PatternLines) do
  begin
    I := Start;
    while (I <= Length(PatternLines)) and (PatternLines[I] <> #10) do
      Inc(I);
    Part := Copy(PatternLines, Start, I - Start + 1);  { keeps the #10 }
    Start := I + 1;
    if Part = '*'#10 then
      Part := '.+\n'
    else if Part = '*' then
      Part := '.+'
    else
      Part := TranslateSliced(Part);
    Parts := Parts + Part;
  end;
  Parts := Parts + '\Z';
  Result := ReCompile(Parts, RE_MULTILINE or CaseFlag(CaseSensitive));
end;

function ResolveCase(Kind: TPurePathKind; C: TPathCase): Boolean;
begin
  case C of
    pcSensitive: Result := True;
    pcInsensitive: Result := False;
  else
    Result := IsCaseSensitive(Kind);
  end;
end;

function PurePathMatch(const P: TPurePath; const Pattern: string;
  CaseSensitive: TPathCase): Boolean;
var
  PathPattern: TPurePath;
  Pat: TRePattern;
  M: TReMatch;
begin
  PathPattern := PurePathNew(P.Kind, [Pattern]);
  Pat := CompilePatternLines(Lines(PathPattern),
    ResolveCase(P.Kind, CaseSensitive));
  if (PathPattern.Drv <> '') or (PathPattern.Root <> '') then
    M := Pat.Match(Lines(P))
  else if Length(PathPattern.Parts) > 0 then
    M := Pat.Search(Lines(P))
  else
    raise EPathLibValueError.Create('empty pattern');
  Result := M <> nil;
  M.Free;
end;

function PurePathMatchCS(const P: TPurePath; const Pattern: string;
  CaseSensitive: Boolean): Boolean;
begin
  if CaseSensitive then
    Result := PurePathMatch(P, Pattern, pcSensitive)
  else
    Result := PurePathMatch(P, Pattern, pcInsensitive);
end;

{ ---- host layer: os.* ---- }

function ErrnoText(Code: Integer): string;
begin
  case Code of
    1: Result := 'Operation not permitted';
    2: Result := 'No such file or directory';
    5: Result := 'Input/output error';
    9: Result := 'Bad file descriptor';
    13: Result := 'Permission denied';
    16: Result := 'Device or resource busy';
    17: Result := 'File exists';
    18: Result := 'Invalid cross-device link';
    20: Result := 'Not a directory';
    21: Result := 'Is a directory';
    22: Result := 'Invalid argument';
    28: Result := 'No space left on device';
    30: Result := 'Read-only file system';
    36: Result := 'File name too long';
    39: Result := 'Directory not empty';
    40: Result := 'Too many levels of symbolic links';
    95: Result := 'Operation not supported';
  else
    Result := SysErrorMessage(Code);
  end;
end;

function OsErr(Code: Integer; const F: string): EPathLibOSError;
begin
  Result := EPathLibOSError.Create(Format('[Errno %d] %s: %s',
    [Code, ErrnoText(Code), PathPyRepr(F)]));
  Result.Errno := Code;
  Result.Filename := F;
  Result.HasFilename := True;
end;

function OsErr2(Code: Integer; const F, F2: string): EPathLibOSError;
begin
  Result := EPathLibOSError.Create(Format('[Errno %d] %s: %s -> %s',
    [Code, ErrnoText(Code), PathPyRepr(F), PathPyRepr(F2)]));
  Result.Errno := Code;
  Result.Filename := F;
  Result.Filename2 := F2;
  Result.HasFilename := True;
  Result.HasFilename2 := True;
end;

{$IFDEF WINDOWS}
{ CPython's winerror_to_errno for the common codes }
function WinToErrno(W: DWORD): Integer;
begin
  case W of
    2, 3, 15, 53, 67, 161, 206: Result := 2;
    5, 19, 32, 33, 65, 82, 108: Result := 13;
    80, 183: Result := 17;
    145: Result := 39;
    267: Result := 20;
    17: Result := 18;
  else
    Result := 22;
  end;
end;

function WinErr(W: DWORD; const F: string): EPathLibOSError;
begin
  Result := EPathLibOSError.Create(Format('[WinError %d] %s: %s',
    [W, Trim(SysErrorMessage(W)), PathPyRepr(F)]));
  Result.Errno := WinToErrno(W);
  Result.WinError := W;
  Result.Filename := F;
  Result.HasFilename := True;
end;

function WinErr2(W: DWORD; const F, F2: string): EPathLibOSError;
begin
  Result := EPathLibOSError.Create(Format('[WinError %d] %s: %s -> %s',
    [W, Trim(SysErrorMessage(W)), PathPyRepr(F), PathPyRepr(F2)]));
  Result.Errno := WinToErrno(W);
  Result.WinError := W;
  Result.Filename := F;
  Result.Filename2 := F2;
  Result.HasFilename := True;
  Result.HasFilename2 := True;
end;
{$ENDIF}

{$IFDEF UNIX}
type
  PPasswdName = ^PChar;

function c_getpwuid(Uid: LongWord): PPasswdName; cdecl;
  external 'c' name 'getpwuid';
function c_getgrgid(Gid: LongWord): PPasswdName; cdecl;
  external 'c' name 'getgrgid';
{ libc utime: os.utime(path, None).  BaseUnix.FpUtime dereferences a
  nil buffer on aarch64 (utimensat emulation), so the libc call is
  used; touch() ignores the errno. }
function c_utime(Path: PChar; Times: Pointer): LongInt; cdecl;
  external 'c' name 'utime';

function StatToResult(const St: Stat): TStatResult;
begin
  Result.Mode := St.st_mode;
  Result.Ino := St.st_ino;
  Result.Dev := St.st_dev;
  Result.NLink := St.st_nlink;
  Result.Uid := St.st_uid;
  Result.Gid := St.st_gid;
  Result.Size := St.st_size;
  Result.ATime := St.st_atime + St.st_atime_nsec / 1e9;
  Result.MTime := St.st_mtime + St.st_mtime_nsec / 1e9;
  Result.CTime := St.st_ctime + St.st_ctime_nsec / 1e9;
end;
{$ENDIF}

{ os.stat(path, follow_symlinks=...) }
function OsStat(const F: string; Follow: Boolean): TStatResult;
{$IFDEF UNIX}
var
  St: Stat;
  R: LongInt;
begin
  if Follow then
    R := FpStat(F, St)
  else
    R := FpLstat(F, St);
  if R <> 0 then
    raise OsErr(fpgeterrno, F);
  Result := StatToResult(St);
end;
{$ELSE}
var
  Data: TWin32FileAttributeData;
  W: UnicodeString;
  Mode: LongWord;
begin
  W := UnicodeString(F);
  if not GetFileAttributesExW(PWideChar(W), GetFileExInfoStandard, @Data) then
    raise WinErr(GetLastError, F);
  Result := Default(TStatResult);
  { attributes_to_mode }
  if (Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
    Mode := S_IFDIR or $49   { 0o111 }
  else
    Mode := S_IFREG;
  if (Data.dwFileAttributes and FILE_ATTRIBUTE_READONLY) <> 0 then
    Mode := Mode or $124     { 0o444 }
  else
    Mode := Mode or $1B6;    { 0o666 }
  Result.Mode := Mode;
  Result.NLink := 1;
  Result.Size := (Int64(Data.nFileSizeHigh) shl 32) or Data.nFileSizeLow;
end;
{$ENDIF}

function IgnoreError(E: EPathLibOSError): Boolean;
begin
  Result := (E.Errno in [ENOENT_, ENOTDIR_, EBADF_, ELOOP_]) or
    (E.WinError = 21) or (E.WinError = 123) or (E.WinError = 1921);
end;

function OsListDir(const F: string): TStringArray;
{$IFDEF UNIX}
var
  D: pDir;
  E: pDirent;
  N: string;
begin
  Result := nil;
  D := FpOpendir(F);
  if D = nil then
    raise OsErr(fpgeterrno, F);
  try
    repeat
      E := FpReaddir(D^);
      if E <> nil then
      begin
        N := StrPas(PChar(@E^.d_name[0]));
        if (N <> '.') and (N <> '..') then
          Result := Append(Result, N);
      end;
    until E = nil;
  finally
    FpClosedir(D^);
  end;
end;
{$ELSE}
var
  SR: TSearchRec;
  R: LongInt;
  Dir: string;
begin
  Result := nil;
  Dir := F;
  if (Dir = '') then
    Dir := '.';
  if not DirectoryExists(Dir) then
  begin
    if FileExists(Dir) then
      raise WinErr(267, F)
    else
      raise WinErr(3, F);
  end;
  R := FindFirst(IncludeTrailingPathDelimiter(Dir) + '*', faAnyFile, SR);
  if R = 0 then
  begin
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
        Result := Append(Result, SR.Name);
    until FindNext(SR) <> 0;
    SysUtils.FindClose(SR);
  end;
end;
{$ENDIF}

{ os.scandir entry.is_dir(follow_symlinks) }
function EntryIsDir(const F: string; Follow: Boolean): Boolean;
var
  St: TStatResult;
begin
  try
    St := OsStat(F, Follow);
    Result := (St.Mode and S_IFMT) = S_IFDIR;
  except
    on EPathLibOSError do
      Result := False;
  end;
end;

{ ---- Path ---- }

function PathFromPure(const P: TPurePath): TPath;
begin
  Result.Pure := P;
end;

function PathCreate(const S: string): TPath;
begin
  Result.Pure := PurePathNew(HostKind, [S]);
end;

function PathCreate(const Args: array of string): TPath;
begin
  Result.Pure := PurePathNew(HostKind, Args);
end;

function PathStr(const P: TPath): string;
begin
  Result := PurePathToString(P.Pure);
end;

function PathRepr(const P: TPath): string;
begin
  if P.Pure.Kind = pkWindows then
    Result := 'WindowsPath('
  else
    Result := 'PosixPath(';
  Result := Result + PathPyRepr(PurePathAsPosix(P.Pure)) + ')';
end;

function PathJoin(const P: TPath; const Other: string): TPath;
begin
  Result.Pure := PurePathJoin(P.Pure, Other);
end;

function PathStat(const P: TPath; FollowSymlinks: Boolean): TStatResult;
begin
  Result := OsStat(PathStr(P), FollowSymlinks);
end;

function PathLStat(const P: TPath): TStatResult;
begin
  Result := PathStat(P, False);
end;

function PathExists(const P: TPath; FollowSymlinks: Boolean): Boolean;
begin
  try
    PathStat(P, FollowSymlinks);
  except
    on E: EPathLibOSError do
    begin
      if not IgnoreError(E) then
        raise;
      Exit(False);
    end;
  end;
  Result := True;
end;

function ModeTest(const P: TPath; Fmt: LongWord; Follow: Boolean): Boolean;
begin
  try
    Result := (PathStat(P, Follow).Mode and S_IFMT) = Fmt;
  except
    on E: EPathLibOSError do
    begin
      if not IgnoreError(E) then
        raise;
      Result := False;
    end;
  end;
end;

function PathIsDir(const P: TPath): Boolean;
begin
  Result := ModeTest(P, S_IFDIR, True);
end;

function PathIsFile(const P: TPath): Boolean;
begin
  Result := ModeTest(P, S_IFREG, True);
end;

function PathIsSymlink(const P: TPath): Boolean;
begin
  Result := ModeTest(P, S_IFLNK, False);
end;

function PathIsBlockDevice(const P: TPath): Boolean;
begin
  Result := ModeTest(P, S_IFBLK, True);
end;

function PathIsCharDevice(const P: TPath): Boolean;
begin
  Result := ModeTest(P, S_IFCHR, True);
end;

function PathIsFifo(const P: TPath): Boolean;
begin
  Result := ModeTest(P, S_IFIFO, True);
end;

function PathIsSocket(const P: TPath): Boolean;
begin
  Result := ModeTest(P, S_IFSOCK, True);
end;

function PathIsJunction(const P: TPath): Boolean;
begin
  { posixpath.isjunction is always False; junctions are not detected on
    Windows (see the header) }
  Result := False;
end;

{ posix realpath with strict; Ok=False for an unresolved loop }
function PosixJoinRealPath(Path, Rest: string; Strict: Boolean;
  Seen: TStringList; out Ok: Boolean): string; forward;

function PosixRealPath(const FileName: string; Strict: Boolean): string;
var
  Seen: TStringList;
  Ok: Boolean;
begin
  Seen := TStringList.Create;
  try
    Seen.NameValueSeparator := #1;
    Seen.CaseSensitive := True;
    Result := PosixJoinRealPath('', FileName, Strict, Seen, Ok);
  finally
    Seen.Free;
  end;
  Result := PosixPathLib.AbsPath(Result);
end;

function PosixJoinRealPath(Path, Rest: string; Strict: Boolean;
  Seen: TStringList; out Ok: Boolean): string;
var
  Name, NewPath, Target: string;
  P, Idx: Integer;
  IsLink: Boolean;
  Pair: TStringPair;
  St: TStatResult;
begin
  Ok := True;
  if PosixPathLib.IsAbs(Rest) then
  begin
    Rest := Copy(Rest, 2, MaxInt);
    Path := '/';
  end;
  while Rest <> '' do
  begin
    P := Pos('/', Rest);
    if P = 0 then
    begin
      Name := Rest;
      Rest := '';
    end
    else
    begin
      Name := Copy(Rest, 1, P - 1);
      Rest := Copy(Rest, P + 1, MaxInt);
    end;
    if (Name = '') or (Name = '.') then
      Continue;
    if Name = '..' then
    begin
      if Path <> '' then
      begin
        Pair := PosixPathLib.Split(Path);
        Path := Pair.Head;
        if Pair.Tail = '..' then
          Path := PosixPathLib.Join([Path, '..', '..']);
      end
      else
        Path := '..';
      Continue;
    end;
    NewPath := PosixPathLib.Join([Path, Name]);
    try
      St := OsStat(NewPath, False);
      IsLink := (St.Mode and S_IFMT) = S_IFLNK;
    except
      on E: EPathLibOSError do
      begin
        if Strict then
          raise;
        IsLink := False;
      end;
    end;
    if not IsLink then
    begin
      Path := NewPath;
      Continue;
    end;
    Idx := Seen.IndexOfName(NewPath);
    if Idx >= 0 then
    begin
      Path := Seen.ValueFromIndex[Idx];
      if Path <> #0 then
        Continue;
      if Strict then
        OsStat(NewPath, True)   { raises ELOOP }
      else
      begin
        Ok := False;
        Exit(PosixPathLib.Join([NewPath, Rest]));
      end;
    end;
    Seen.Add(NewPath + Seen.NameValueSeparator + #0);
    Target := '';
    {$IFDEF UNIX}
    Target := FpReadLink(NewPath);
    {$ENDIF}
    Path := PosixJoinRealPath(Path, Target, Strict, Seen, Ok);
    if not Ok then
      Exit(PosixPathLib.Join([Path, Rest]));
    Idx := Seen.IndexOfName(NewPath);
    Seen[Idx] := NewPath + Seen.NameValueSeparator + Path;
  end;
  Result := Path;
end;

function PathIsMount(const P: TPath): Boolean;
var
  S1, S2: TStatResult;
  F, Parent: string;
begin
  F := PathStr(P);
  if P.Pure.Kind = pkWindows then
  begin
    { ntpath.ismount: a drive root or a UNC share root }
    Result := (P.Pure.Root <> '') and (Length(P.Pure.Parts) = 0);
    Exit;
  end;
  try
    S1 := OsStat(F, False);
  except
    on EPathLibOSError do
      Exit(False);
  end;
  if (S1.Mode and S_IFMT) = S_IFLNK then
    Exit(False);
  Parent := PosixRealPath(PosixPathLib.Join([F, '..']), False);
  try
    S2 := OsStat(Parent, False);
  except
    on EPathLibOSError do
      Exit(False);
  end;
  if S1.Dev <> S2.Dev then
    Exit(True);
  Result := S1.Ino = S2.Ino;
end;

function SameStat(const A, B: TStatResult): Boolean;
begin
  Result := (A.Ino = B.Ino) and (A.Dev = B.Dev);
end;

function PathSameFile(const P, Other: TPath): Boolean;
var
  St: TStatResult;
begin
  St := PathStat(P);
  Result := SameStat(St, PathStat(Other));
end;

function PathSameFile(const P: TPath; const Other: string): Boolean;
var
  St: TStatResult;
begin
  St := PathStat(P);
  Result := SameStat(St, PathStat(PathFromPure(PurePathNew(P.Pure.Kind,
    [Other]))));
end;

function PathStatSize(const P: TPath): Int64;
begin
  Result := PathStat(P).Size;
end;

{ io.open(path, 'rb') / 'wb' }
{$IFDEF UNIX}
function OsOpen(const F: string; Flags: LongInt; Mode: LongWord): LongInt;
begin
  Result := FpOpen(F, Flags, Mode);
  if Result < 0 then
    raise OsErr(fpgeterrno, F);
end;
{$ENDIF}

function PathReadBytes(const P: TPath): TByteArray;
var
  F: string;
{$IFDEF UNIX}
  Fd: LongInt;
  St: Stat;
  Buf: array[0..65535] of Byte;
  N: TSsize;
  L: Integer;
{$ELSE}
  FS: TFileStream;
{$ENDIF}
begin
  F := PathStr(P);
  Result := nil;
  {$IFDEF UNIX}
  Fd := OsOpen(F, O_RDONLY, 0);
  try
    if (FpFStat(Fd, St) = 0) and fpS_ISDIR(St.st_mode) then
      raise OsErr(21, F);
    repeat
      N := FpRead(Fd, Buf[0], SizeOf(Buf));
      if N < 0 then
        raise OsErr(fpgeterrno, F);
      if N > 0 then
      begin
        L := Length(Result);
        SetLength(Result, L + N);
        System.Move(Buf[0], Result[L], N);
      end;
    until N = 0;
  finally
    FpClose(Fd);
  end;
  {$ELSE}
  if DirectoryExists(F) then
    raise WinErr2(5, F, '') ;
  try
    FS := TFileStream.Create(F, fmOpenRead or fmShareDenyNone);
  except
    on E: EFOpenError do
      raise WinErr(GetLastError, F);
  end;
  try
    SetLength(Result, FS.Size);
    if FS.Size > 0 then
      FS.ReadBuffer(Result[0], FS.Size);
  finally
    FS.Free;
  end;
  {$ENDIF}
end;

{ the strict UTF-8 decoder's checks and messages }
procedure CheckUtf8(const T: string);
var
  I, N, K, Need: Integer;
  B, Lo, Hi: Byte;

  procedure Fail(const Msg: string; EndPos: Integer);
  begin
    if EndPos > I then
      raise EPathLibUnicodeDecodeError.Create(Format(
        '''utf-8'' codec can''t decode bytes in position %d-%d: %s',
        [I - 1, EndPos - 1, Msg]))
    else
      raise EPathLibUnicodeDecodeError.Create(Format(
        '''utf-8'' codec can''t decode byte 0x%s in position %d: %s',
        [LowerCase(IntToHex(Ord(T[I]), 2)), I - 1, Msg]));
  end;

begin
  N := Length(T);
  I := 1;
  while I <= N do
  begin
    B := Ord(T[I]);
    if B < $80 then
    begin
      Inc(I);
      Continue;
    end;
    Lo := $80;
    Hi := $BF;
    case B of
      $C2..$DF: Need := 1;
      $E0: begin Need := 2; Lo := $A0; end;
      $E1..$EC, $EE, $EF: Need := 2;
      $ED: begin Need := 2; Hi := $9F; end;
      $F0: begin Need := 3; Lo := $90; end;
      $F1..$F3: Need := 3;
      $F4: begin Need := 3; Hi := $8F; end;
    else
      Fail('invalid start byte', I);
      Need := 0;
    end;
    for K := 1 to Need do
    begin
      if I + K > N then
        Fail('unexpected end of data', I + K - 1);
      B := Ord(T[I + K]);
      if (K = 1) and ((B < Lo) or (B > Hi)) then
        Fail('invalid continuation byte', I);
      if (K > 1) and ((B < $80) or (B > $BF)) then
        Fail('invalid continuation byte', I);
    end;
    Inc(I, Need + 1);
  end;
end;

function PathReadText(const P: TPath): string;
var
  B: TByteArray;
  T: string;
  I, J: Integer;
begin
  B := PathReadBytes(P);
  T := '';
  SetLength(T, Length(B));
  if Length(B) > 0 then
    System.Move(B[0], T[1], Length(B));
  CheckUtf8(T);
  { universal newlines }
  Result := '';
  SetLength(Result, Length(T));
  J := 0;
  I := 1;
  while I <= Length(T) do
  begin
    Inc(J);
    if T[I] = #13 then
    begin
      Result[J] := #10;
      if (I < Length(T)) and (T[I + 1] = #10) then
        Inc(I);
    end
    else
      Result[J] := T[I];
    Inc(I);
  end;
  SetLength(Result, J);
end;

function PathWriteBytes(const P: TPath; const Data: TByteArray): Integer;
var
  F: string;
{$IFDEF UNIX}
  Fd: LongInt;
  Done: Integer;
  N: TSsize;
{$ELSE}
  FS: TFileStream;
{$ENDIF}
begin
  F := PathStr(P);
  {$IFDEF UNIX}
  Fd := OsOpen(F, O_WRONLY or O_CREAT or O_TRUNC, $1B6);
  try
    Done := 0;
    while Done < Length(Data) do
    begin
      N := FpWrite(Fd, Data[Done], Length(Data) - Done);
      if N < 0 then
        raise OsErr(fpgeterrno, F);
      Inc(Done, N);
    end;
  finally
    FpClose(Fd);
  end;
  {$ELSE}
  if DirectoryExists(F) then
    raise WinErr(5, F);
  try
    FS := TFileStream.Create(F, fmCreate);
  except
    on E: EFCreateError do
      raise WinErr(GetLastError, F);
  end;
  try
    if Length(Data) > 0 then
      FS.WriteBuffer(Data[0], Length(Data));
  finally
    FS.Free;
  end;
  {$ENDIF}
  Result := Length(Data);
end;

function PathWriteText(const P: TPath; const Text: string): Integer;
var
  B: TByteArray;
  I: Integer;
begin
  B := nil;
  SetLength(B, Length(Text));
  if Length(Text) > 0 then
    System.Move(Text[1], B[0], Length(Text));
  PathWriteBytes(P, B);
  { the number of characters written }
  Result := 0;
  for I := 1 to Length(Text) do
    if (Ord(Text[I]) and $C0) <> $80 then
      Inc(Result);
end;

{ _make_child_relpath }
function MakeChildRelPath(const P: TPath; const Name: string): TPath;
var
  PathStr_: string;
begin
  PathStr_ := PathStr(P);
  if Length(P.Pure.Parts) > 0 then
    PathStr_ := PathStr_ + SepOf(P.Pure.Kind) + Name
  else if PathStr_ <> '.' then
    PathStr_ := PathStr_ + Name
  else
    PathStr_ := Name;
  Result.Pure.Kind := P.Pure.Kind;
  Result.Pure.Raw := OneStr(PathStr_);
  Result.Pure.Drv := P.Pure.Drv;
  Result.Pure.Root := P.Pure.Root;
  Result.Pure.Parts := Append(P.Pure.Parts, Name);
end;

function PathIterDir(const P: TPath): TPathArray;
var
  Names: TStringArray;
  I: Integer;
begin
  Names := OsListDir(PathStr(P));
  Result := nil;
  SetLength(Result, Length(Names));
  for I := 0 to High(Names) do
    Result[I] := MakeChildRelPath(P, Names[I]);
end;

{ ---- walk ---- }

type
  TWalkItem = record
    IsTuple: Boolean;
    Path: TPath;
    Entry: TWalkEntry;
  end;

function PathWalk(const P: TPath; TopDown: Boolean; FollowSymlinks: Boolean;
  Hook: TPathWalkHook; OnError: TPathWalkErrorHook;
  Data: Pointer): TWalkEntries;
var
  Stack: array of TWalkItem;
  Item: TWalkItem;
  Names, DirNames, FileNames: TStringArray;
  E: TWalkEntry;
  I, N: Integer;
  Ok: Boolean;
  Path: TPath;

  procedure Push(const It: TWalkItem);
  begin
    SetLength(Stack, Length(Stack) + 1);
    Stack[High(Stack)] := It;
  end;

  procedure Yield(const En: TWalkEntry);
  begin
    N := Length(Result);
    SetLength(Result, N + 1);
    Result[N] := En;
  end;

begin
  Result := nil;
  Stack := nil;
  Item := Default(TWalkItem);
  Item.Path := P;
  Push(Item);
  while Length(Stack) > 0 do
  begin
    Item := Stack[High(Stack)];
    SetLength(Stack, Length(Stack) - 1);
    if Item.IsTuple then
    begin
      Yield(Item.Entry);
      Continue;
    end;
    Path := Item.Path;
    Ok := True;
    Names := nil;
    try
      Names := OsListDir(PathStr(Path));
    except
      on Er: EPathLibOSError do
      begin
        if Assigned(OnError) then
          OnError(Data, Er);
        Ok := False;
      end;
    end;
    if not Ok then
      Continue;
    DirNames := nil;
    FileNames := nil;
    for I := 0 to High(Names) do
      if EntryIsDir(PathStr(MakeChildRelPath(Path, Names[I])),
        FollowSymlinks) then
        DirNames := Append(DirNames, Names[I])
      else
        FileNames := Append(FileNames, Names[I]);
    E.DirPath := Path;
    E.FileNames := FileNames;
    if TopDown then
    begin
      if Assigned(Hook) then
        Hook(Data, Path, DirNames);
      E.DirNames := DirNames;
      Yield(E);
    end
    else
    begin
      E.DirNames := DirNames;
      Item := Default(TWalkItem);
      Item.IsTuple := True;
      Item.Entry := E;
      Push(Item);
    end;
    for I := High(DirNames) downto 0 do
    begin
      Item := Default(TWalkItem);
      Item.Path := MakeChildRelPath(Path, DirNames[I]);
      Push(Item);
    end;
  end;
end;

{ ---- glob selectors ---- }

type
  TSelKind = (skTerminating, skParent, skWildcard, skRecursive,
    skDoubleRecursive);

  TSelector = class
    Kind: TSelKind;
    DirOnly: Boolean;
    Successor: TSelector;
    Match: TRePattern;
    destructor Destroy; override;
    procedure SelectFrom(const ParentPath: TPath; var Out_: TPathArray);
    procedure Select(const ParentPath: TPath; var Out_: TPathArray);
  end;

destructor TSelector.Destroy;
begin
  Successor.Free;
  inherited Destroy;
end;

procedure AddPath(var A: TPathArray; const P: TPath);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := P;
end;

{ _make_selector }
function MakeSelector(const PatternParts: TStringArray; Kind: TPurePathKind;
  CaseSensitive: TPathCase): TSelector;
var
  Pat: string;
  ChildIdx, I: Integer;
  ChildParts: TStringArray;
  HasDouble: Boolean;
begin
  Pat := PatternParts[0];
  Result := TSelector.Create;
  if Pat = '' then
  begin
    Result.Kind := skTerminating;
    Exit;
  end;
  try
    if Pat = '**' then
    begin
      ChildIdx := 1;
      while (ChildIdx < Length(PatternParts)) and
        (PatternParts[ChildIdx] = '**') do
        Inc(ChildIdx);
      ChildParts := Slice(PatternParts, ChildIdx, Length(PatternParts));
      HasDouble := False;
      for I := 0 to High(ChildParts) do
        if ChildParts[I] = '**' then
          HasDouble := True;
      if HasDouble then
        Result.Kind := skDoubleRecursive
      else
        Result.Kind := skRecursive;
    end
    else
    begin
      ChildParts := Slice(PatternParts, 1, Length(PatternParts));
      if Pat = '..' then
        Result.Kind := skParent
      else if Pos('**', Pat) > 0 then
        raise EPathLibValueError.Create(
          'Invalid pattern: ''**'' can only be an entire path component')
      else
        Result.Kind := skWildcard;
    end;
    { _Selector.__init__ }
    if Length(ChildParts) > 0 then
    begin
      Result.Successor := MakeSelector(ChildParts, Kind, CaseSensitive);
      Result.DirOnly := True;
    end
    else
    begin
      Result.Successor := TSelector.Create;
      Result.Successor.Kind := skTerminating;
      Result.DirOnly := False;
    end;
    if Result.Kind = skWildcard then
      Result.Match := ReCompile(FnMatchTranslate(Pat),
        CaseFlag(ResolveCase(Kind, CaseSensitive)));
  except
    Result.Free;
    raise;
  end;
end;

{ _Selector.select_from }
procedure TSelector.SelectFrom(const ParentPath: TPath; var Out_: TPathArray);
begin
  if Kind = skTerminating then
  begin
    Select(ParentPath, Out_);
    Exit;
  end;
  if not PathIsDir(ParentPath) then
    Exit;
  Select(ParentPath, Out_);
end;

{ _select_from }
procedure TSelector.Select(const ParentPath: TPath; var Out_: TPathArray);
var
  Names: TStringArray;
  I, J, K: Integer;
  Ok, Dup: Boolean;
  M: TReMatch;
  Child: TPath;
  Starts: TPathArray;
  Walked: TWalkEntries;
  Sub: TPathArray;
begin
  case Kind of
    skTerminating:
      AddPath(Out_, ParentPath);
    skParent:
      Successor.Select(MakeChildRelPath(ParentPath, '..'), Out_);
    skWildcard:
      begin
        Ok := True;
        Names := nil;
        try
          Names := OsListDir(PathStr(ParentPath));
        except
          on EPathLibOSError do
            Ok := False;
        end;
        if not Ok then
          Exit;
        for I := 0 to High(Names) do
        begin
          Child := MakeChildRelPath(ParentPath, Names[I]);
          if DirOnly and not EntryIsDir(PathStr(Child), True) then
            Continue;
          M := Match.Match(Names[I]);
          if M <> nil then
          begin
            M.Free;
            Successor.Select(Child, Out_);
          end;
        end;
      end;
    skRecursive, skDoubleRecursive:
      begin
        { _iterate_directories }
        Starts := nil;
        AddPath(Starts, ParentPath);
        Walked := PathWalk(ParentPath);
        for I := 0 to High(Walked) do
          for J := 0 to High(Walked[I].DirNames) do
            AddPath(Starts, MakeChildRelPath(Walked[I].DirPath,
              Walked[I].DirNames[J]));
        if Kind = skRecursive then
        begin
          for I := 0 to High(Starts) do
            Successor.Select(Starts[I], Out_);
        end
        else
        begin
          Sub := nil;
          for I := 0 to High(Starts) do
            Successor.Select(Starts[I], Sub);
          for I := 0 to High(Sub) do
          begin
            Dup := False;
            for K := 0 to I - 1 do
              if PurePathEqual(Sub[K].Pure, Sub[I].Pure) then
              begin
                Dup := True;
                Break;
              end;
            if not Dup then
              AddPath(Out_, Sub[I]);
          end;
        end;
      end;
  end;
end;

function RunSelector(const P: TPath; const Parts: TStringArray;
  CaseSensitive: TPathCase): TPathArray;
var
  Sel: TSelector;
begin
  Result := nil;
  Sel := MakeSelector(Parts, P.Pure.Kind, CaseSensitive);
  try
    Sel.SelectFrom(P, Result);
  finally
    Sel.Free;
  end;
end;

function IsSepChar(Kind: TPurePathKind; C: Char): Boolean;
begin
  Result := (C = SepOf(Kind)) or ((Kind = pkWindows) and (C = '/'));
end;

function PathGlob(const P: TPath; const Pattern: string;
  CaseSensitive: TPathCase): TPathArray;
var
  Drv, Root: string;
  Parts: TStringArray;
begin
  if Pattern = '' then
    raise EPathLibValueError.Create('Unacceptable pattern: ' +
      PathPyRepr(Pattern));
  ParsePath(P.Pure.Kind, Pattern, Drv, Root, Parts);
  if (Drv <> '') or (Root <> '') then
    raise EPathLibNotImplementedError.Create(
      'Non-relative patterns are unsupported');
  if IsSepChar(P.Pure.Kind, Pattern[Length(Pattern)]) then
    Parts := Append(Parts, '');
  if Length(Parts) = 0 then
    Parts := OneStr('');   { pattern_parts[0] of an empty list }
  Result := RunSelector(P, Parts, CaseSensitive);
end;

function PathRGlob(const P: TPath; const Pattern: string;
  CaseSensitive: TPathCase): TPathArray;
var
  Drv, Root: string;
  Parts: TStringArray;
begin
  ParsePath(P.Pure.Kind, Pattern, Drv, Root, Parts);
  if (Drv <> '') or (Root <> '') then
    raise EPathLibNotImplementedError.Create(
      'Non-relative patterns are unsupported');
  if (Pattern <> '') and IsSepChar(P.Pure.Kind, Pattern[Length(Pattern)]) then
    Parts := Append(Parts, '');
  Result := RunSelector(P, Concat2(OneStr('**'), Parts), CaseSensitive);
end;

{ ---- cwd, home, absolute, resolve ---- }

function HostGetCwd: string;
begin
  Result := GetCurrentDir;
end;

function PathAbsolute(const P: TPath): TPath;
var
  Cwd: string;
begin
  if PurePathIsAbsolute(P.Pure) then
    Exit(P);
  if P.Pure.Drv <> '' then
    Cwd := Flav(P.Pure.Kind).AbsPath(P.Pure.Drv)
  else
  begin
    Cwd := HostGetCwd;
    if (P.Pure.Root = '') and (Length(P.Pure.Parts) = 0) then
    begin
      Result.Pure := PurePathNew(P.Pure.Kind, [Cwd]);
      Exit;
    end;
  end;
  Result.Pure := PurePathNew(P.Pure.Kind, Concat2(OneStr(Cwd), P.Pure.Raw));
end;

function PathCurrentDir: TPath;
var
  Empty: TPath;
begin
  Empty.Pure := PurePathNew(HostKind, []);
  Result := PathAbsolute(Empty);
end;

procedure CheckEloop(E: EPathLibOSError);
begin
  if (E.Errno = ELOOP_) or (E.WinError = 1921) then
    raise EPathLibRuntimeError.Create('Symlink loop from ' +
      PathPyRepr(E.Filename));
end;

function PathResolve(const P: TPath; Strict: Boolean): TPath;
var
  S: string;
begin
  try
    if P.Pure.Kind = pkWindows then
      S := NtPathLib.AbsPath(PathStr(P))
    else
      S := PosixRealPath(PathStr(P), Strict);
  except
    on E: EPathLibOSError do
    begin
      CheckEloop(E);
      raise;
    end;
  end;
  Result.Pure := PurePathNew(P.Pure.Kind, [S]);
  if Strict and (P.Pure.Kind = pkWindows) then
    PathStat(Result);
  if not Strict then
    try
      PathStat(Result);
    except
      on E: EPathLibOSError do
        CheckEloop(E);
    end;
end;

function PathOwner(const P: TPath): string;
{$IFDEF UNIX}
var
  R: PPasswdName;
  Uid: LongWord;
begin
  Uid := PathStat(P).Uid;
  R := c_getpwuid(Uid);
  if R = nil then
    raise EPathLibKeyError.Create('''getpwuid(): uid not found: ' +
      IntToStr(Uid) + '''');
  Result := StrPas(R^);
end;
{$ELSE}
begin
  raise EPathLibNotImplementedError.Create(
    'Path.owner() is unsupported on this system');
end;
{$ENDIF}

function PathGroup(const P: TPath): string;
{$IFDEF UNIX}
var
  R: PPasswdName;
  Gid: LongWord;
begin
  Gid := PathStat(P).Gid;
  R := c_getgrgid(Gid);
  if R = nil then
    raise EPathLibKeyError.Create('''getgrgid(): gid not found: ' +
      IntToStr(Gid) + '''');
  Result := StrPas(R^);
end;
{$ELSE}
begin
  raise EPathLibNotImplementedError.Create(
    'Path.group() is unsupported on this system');
end;
{$ENDIF}

function PathReadLink(const P: TPath): TPath;
{$IFDEF UNIX}
var
  F, T: string;
  St: Stat;
begin
  F := PathStr(P);
  if FpLstat(F, St) <> 0 then
    raise OsErr(fpgeterrno, F);
  if not fpS_ISLNK(St.st_mode) then
    raise OsErr(22, F);
  T := FpReadLink(F);
  Result.Pure := PurePathNew(P.Pure.Kind, [T]);
end;
{$ELSE}
begin
  raise EPathLibNotImplementedError.Create(
    'os.readlink() not available on this system');
end;
{$ENDIF}

procedure PathTouch(const P: TPath; ExistOk: Boolean; Mode: LongWord);
var
  F: string;
{$IFDEF UNIX}
  Fd, Flags: LongInt;
{$ELSE}
  H: THandle;
{$ENDIF}
begin
  F := PathStr(P);
  {$IFDEF UNIX}
  if ExistOk then
    if c_utime(PChar(F), nil) = 0 then
      Exit;
  Flags := O_CREAT or O_WRONLY;
  if not ExistOk then
    Flags := Flags or O_EXCL;
  Fd := OsOpen(F, Flags, Mode);
  FpClose(Fd);
  {$ELSE}
  if ExistOk and (FileExists(F) or DirectoryExists(F)) then
  begin
    FileSetDate(F, DateTimeToFileDate(Now));
    Exit;
  end;
  if (not ExistOk) and (FileExists(F) or DirectoryExists(F)) then
    raise WinErr(80, F);
  H := FileCreate(F);
  if H = THandle(-1) then
    raise WinErr(GetLastError, F);
  FileClose(H);
  {$ENDIF}
end;

{ os.mkdir }
procedure OsMkDir(const F: string; Mode: LongWord);
begin
  {$IFDEF UNIX}
  if FpMkdir(F, Mode) <> 0 then
    raise OsErr(fpgeterrno, F);
  {$ELSE}
  if not CreateDirectoryW(PWideChar(UnicodeString(F)), nil) then
    raise WinErr(GetLastError, F);
  {$ENDIF}
end;

procedure PathMkDir(const P: TPath; Parents: Boolean; ExistOk: Boolean;
  Mode: LongWord);
var
  Parent: TPath;
begin
  try
    OsMkDir(PathStr(P), Mode);
  except
    on E: EPathLibOSError do
    begin
      if E.Errno = ENOENT_ then
      begin
        Parent.Pure := PurePathParent(P.Pure);
        if (not Parents) or PurePathEqual(Parent.Pure, P.Pure) then
          raise;
        PathMkDir(Parent, True, True);
        PathMkDir(P, False, ExistOk, Mode);
      end
      else if (not ExistOk) or not PathIsDir(P) then
        raise;
    end;
  end;
end;

procedure PathChmod(const P: TPath; Mode: LongWord; FollowSymlinks: Boolean);
var
  F: string;
  {$IFDEF UNIX}LSt: Stat;{$ENDIF}
begin
  F := PathStr(P);
  {$IFDEF UNIX}
  if not FollowSymlinks then
  begin
    { os.chmod(follow_symlinks=False) is fchmodat(AT_SYMLINK_NOFOLLOW).
      glibc (>= 2.32) performs it for anything but a symlink and fails
      a symlink with EOPNOTSUPP, which CPython reports as
      NotImplementedError.  Emulated with lstat + chmod: the lstat
      errno matches the fchmodat path-resolution errno. }
    if FpLstat(F, LSt) <> 0 then
      raise OsErr(fpgeterrno, F);
    if fpS_ISLNK(LSt.st_mode) then
      raise EPathLibNotImplementedError.Create(
        'chmod: follow_symlinks unavailable on this platform');
  end;
  if FpChmod(F, Mode) <> 0 then
    raise OsErr(fpgeterrno, F);
  {$ELSE}
  if not FollowSymlinks then
    raise EPathLibNotImplementedError.Create(
      'chmod: follow_symlinks unavailable on this platform');
  OsStat(F, True);
  if (Mode and $80) <> 0 then
    FileSetAttr(F, FileGetAttr(F) and not faReadOnly)
  else
    FileSetAttr(F, FileGetAttr(F) or faReadOnly);
  {$ENDIF}
end;

procedure PathLChmod(const P: TPath; Mode: LongWord);
begin
  PathChmod(P, Mode, False);
end;

procedure PathUnlink(const P: TPath; MissingOk: Boolean);
var
  F: string;
begin
  F := PathStr(P);
  try
    {$IFDEF UNIX}
    if FpUnlink(F) <> 0 then
      raise OsErr(fpgeterrno, F);
    {$ELSE}
    if DirectoryExists(F) then
      raise WinErr(5, F);
    if not DeleteFileW(PWideChar(UnicodeString(F))) then
      raise WinErr(GetLastError, F);
    {$ENDIF}
  except
    on E: EPathLibOSError do
      if (E.Errno <> ENOENT_) or not MissingOk then
        raise;
  end;
end;

procedure PathRmDir(const P: TPath);
var
  F: string;
begin
  F := PathStr(P);
  {$IFDEF UNIX}
  if FpRmdir(F) <> 0 then
    raise OsErr(fpgeterrno, F);
  {$ELSE}
  if not RemoveDirectoryW(PWideChar(UnicodeString(F))) then
    raise WinErr(GetLastError, F);
  {$ENDIF}
end;

procedure OsRename(const Src, Dst: string; ReplaceExisting: Boolean);
begin
  {$IFDEF UNIX}
  if FpRename(Src, Dst) <> 0 then
    raise OsErr2(fpgeterrno, Src, Dst);
  {$ELSE}
  if ReplaceExisting then
  begin
    if not MoveFileExW(PWideChar(UnicodeString(Src)),
      PWideChar(UnicodeString(Dst)), MOVEFILE_REPLACE_EXISTING) then
      raise WinErr2(GetLastError, Src, Dst);
  end
  else if not MoveFileW(PWideChar(UnicodeString(Src)),
    PWideChar(UnicodeString(Dst))) then
    raise WinErr2(GetLastError, Src, Dst);
  {$ENDIF}
end;

function PathRename(const P: TPath; const Target: string): TPath;
begin
  OsRename(PathStr(P), Target, False);
  Result.Pure := PurePathNew(P.Pure.Kind, [Target]);
end;

function PathReplace(const P: TPath; const Target: string): TPath;
begin
  OsRename(PathStr(P), Target, True);
  Result.Pure := PurePathNew(P.Pure.Kind, [Target]);
end;

procedure PathSymlinkTo(const P: TPath; const Target: string;
  TargetIsDirectory: Boolean);
begin
  {$IFDEF UNIX}
  if FpSymlink(PChar(Target), PChar(PathStr(P))) <> 0 then
    raise OsErr2(fpgeterrno, Target, PathStr(P));
  {$ELSE}
  raise EPathLibNotImplementedError.Create(
    'os.symlink() not available on this system');
  {$ENDIF}
end;

procedure PathHardlinkTo(const P: TPath; const Target: string);
begin
  {$IFDEF UNIX}
  if FpLink(Target, PathStr(P)) <> 0 then
    raise OsErr2(fpgeterrno, Target, PathStr(P));
  {$ELSE}
  raise EPathLibNotImplementedError.Create(
    'os.link() not available on this system');
  {$ENDIF}
end;

function PathExpandUser(const P: TPath): TPath;
var
  HomeDir, Drv, Root: string;
  Tail: TStringArray;
begin
  if (P.Pure.Drv = '') and (P.Pure.Root = '') and
    (Length(P.Pure.Parts) > 0) and StartsWith(P.Pure.Parts[0], '~') then
  begin
    HomeDir := Flav(P.Pure.Kind).ExpandUser(P.Pure.Parts[0]);
    if StartsWith(HomeDir, '~') then
      raise EPathLibRuntimeError.Create('Could not determine home directory.');
    ParsePath(P.Pure.Kind, HomeDir, Drv, Root, Tail);
    Result.Pure := FromParsedParts(P.Pure.Kind, Drv, Root,
      Concat2(Tail, Slice(P.Pure.Parts, 1, Length(P.Pure.Parts))));
    Exit;
  end;
  Result := P;
end;

function PathHome: TPath;
begin
  Result := PathExpandUser(PathCreate('~'));
end;

initialization
  NtFlavor := OsPath.NtPathLib;
  PosixFlavor := OsPath.PosixPathLib;

finalization
  NtFlavor.Free;
  PosixFlavor.Free;

end.
