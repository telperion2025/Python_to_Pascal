unit ZipPath;

{ ZipPath - Free Pascal port of zipfile.Path, the members of a ZIP archive
  as paths.

  Translated from CPython 3.12.13 Lib/zipfile/_path/__init__.py (Path,
  CompleteDirs, FastLookup) and Lib/zipfile/_path/glob.py. See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  A TZipPath is a TZipFile and a place in it. PathOf makes the first one,
  and the routines take it from there:

    P := ZipPath.PathOf(Zip);
    for Q in ZipPath.IterDir(P) do
      WriteLn(ZipPath.Name(Q));
    WriteLn(ZipPath.ReadText(ZipPath.JoinPath(P, ['b', 'c.txt']), 'utf-8'));

  Adaptations:
    - PathOf takes an open TZipFile, not the name of a file; the TZipFile
      stays with the caller and must live as long as its paths.
    - Python turns the ZipFile into a CompleteDirs, whose namelist() has the
      directories that are only implied by the names of files. Here the
      TZipFile stays as it is, and CompleteNames gives that list. For an
      archive in mode 'r' it is made once, for the others anew each time.
    - parent of the root is a pathlib.Path in Python. Here Parent raises an
      EPyValueError for the root, and ParentDir gives the directory of the
      archive.
    - Open gives a TTextIOWrapper, or with 'b' in Mode a TBinaryIOBase over
      the member. Free it to close it. An empty Encoding is None.
    - The errors of the archive are those of the ZipFileX unit, the others
      those of PyErrors. Two paths are equal (SamePath) when their TZipFile
      is the same object.
    - ImportlibResources has a smaller TZipPath of its own, a Traversable. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, PyIO, ZipFileX;

type
  TZipPath = record
    Root: TZipFile;
    { '' for the root; a directory ends with '/' }
    At: string;
    { CompleteNames, and the same in order, for an archive in mode 'r' }
    Names, Lookup: TStringArray;
  end;
  TZipPathArray = array of TZipPath;

{ zipfile.Path(Zip, At) }
function PathOf(Zip: TZipFile; const At: string = ''): TZipPath;
{ CompleteDirs.namelist(): the names, and the directories they imply }
function CompleteNames(Zip: TZipFile): TStringArray;

{ joinpath(), and the '/' of Python }
function JoinPath(const P: TZipPath; const Others: array of string):
  TZipPath;
function Parent(const P: TZipPath): TZipPath;
{ str(parent) of the root }
function ParentDir(const P: TZipPath): string;
function SamePath(const A, B: TZipPath): Boolean;
{ str() and repr() }
function ToStr(const P: TZipPath): string;
function Repr(const P: TZipPath): string;

function Name(const P: TZipPath): string;
function Stem(const P: TZipPath): string;
function Suffix(const P: TZipPath): string;
function Suffixes(const P: TZipPath): TStringArray;
{ str(filename): the path of the archive with At after it }
function FileName(const P: TZipPath): string;

function IsDir(const P: TZipPath): Boolean;
function IsFile(const P: TZipPath): Boolean;
function Exists(const P: TZipPath): Boolean;
{ always False, as in Python }
function IsSymlink(const P: TZipPath): Boolean;

function IterDir(const P: TZipPath): TZipPathArray;
function Match(const P: TZipPath; const Pattern: string): Boolean;
function Glob(const P: TZipPath; const Pattern: string): TZipPathArray;
function RGlob(const P: TZipPath; const Pattern: string): TZipPathArray;
{ relative_to(other, *extra) }
function RelativeTo(const P, Other: TZipPath): string;
function RelativeTo(const P, Other: TZipPath;
  const Extra: array of string): string;

function Open(const P: TZipPath; const Mode: string = 'r';
  const Encoding: string = ''; const Errors: string = '';
  const Newline: string = PyIO.NewlineNone; const Pwd: string = ''): TIOBase;
function ReadText(const P: TZipPath; const Encoding: string = '';
  const Errors: string = '';
  const Newline: string = PyIO.NewlineNone): string;
function ReadBytes(const P: TZipPath): TByteArray;

{ _path.glob.translate: the regular expression of a pattern }
function TranslateGlob(const Pattern: string): string;

implementation

uses
  Classes, OsPath, PathLib, Re, StringX;

var
  { names in an archive always follow the rules of Unix }
  Posix: TPathLib;

{ S.rstrip('/') }
function RStripSep(const S: string): string;
var
  N: Integer;
begin
  N := Length(S);
  { all slashes at the end go }
  while (N > 0) and (S[N] = '/') do
    Dec(N);
  Result := Copy(S, 1, N);
end;

{ ---- CompleteDirs and FastLookup ---- }

function SortedNames(const Names: TStringArray): TStringArray;
var
  L: TStringList;
  I: Integer;
begin
  L := TStringList.Create;
  try
    { by bytes, as Python sorts by code points }
    L.CaseSensitive := True;
    L.UseLocale := False;
    for I := 0 to High(Names) do
      L.Add(Names[I]);
    L.Sort;
    Result := nil;
    SetLength(Result, L.Count);
    for I := 0 to L.Count - 1 do
      Result[I] := L[I];
  finally
    L.Free;
  end;
end;

{ look in a sorted list by halving it }
function Contains(const Sorted: TStringArray; const S: string): Boolean;
var
  Lo, Hi, Mid, C: Integer;
begin
  Lo := 0;
  Hi := High(Sorted);
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    C := CompareStr(Sorted[Mid], S);
    if C = 0 then
      Exit(True);
    if C < 0 then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
  Result := False;
end;

{ the names in the archive and the directories that they imply }
function CompleteNames(Zip: TZipFile): TStringArray;
var
  Names, Sorted: TStringArray;
  Seen: TStringList;
  I, Count, At: Integer;
  Path, Dir: string;
begin
  Zip.NameList(Names);
  Sorted := SortedNames(Names);
  { the names keep their order; the directories are added behind them }
  Result := Copy(Names);
  Count := Length(Result);
  Seen := TStringList.Create;
  try
    { the directories found so far, sorted for a fast search }
    Seen.CaseSensitive := True;
    Seen.UseLocale := False;
    Seen.Sorted := True;
    for I := 0 to High(Names) do
    begin
      { _parents }
      Path := RStripSep(Names[I]);
      { go up, one directory at a time }
      while RStripSep(Path) <> '' do
      begin
        Path := Posix.Split(Path).Head;
        { the top of the archive has no name }
        if RStripSep(Path) = '' then
          Break;
        { a directory ends with a slash }
        Dir := Path + '/';
        { it has an entry of its own, or another name gave it already }
        if Contains(Sorted, Dir) or Seen.Find(Dir, At) then
          Continue;
        Seen.Add(Dir);
        { grow in large steps }
        if Count = Length(Result) then
          SetLength(Result, Count * 2 + 4);
        Result[Count] := Dir;
        Inc(Count);
      end;
    end;
  finally
    Seen.Free;
  end;
  { cut off what was not used }
  SetLength(Result, Count);
end;

function NamesOf(const P: TZipPath): TStringArray;
begin
  { an archive that is only read cannot change, so its list was made once }
  if P.Root.Mode = 'r' then
    Result := P.Names
  else
    { while writing the names change, so make the list each time }
    Result := CompleteNames(P.Root);
end;

{ name in _name_set() }
function HasMember(const P: TZipPath; const Member: string): Boolean;
begin
  if P.Root.Mode = 'r' then
    Result := Contains(P.Lookup, Member)
  { all three lists are only kept for reading }
  else
    Result := Contains(SortedNames(CompleteNames(P.Root)), Member);
end;

{ ---- Path ---- }

{ Path(root, at) }
function PathOf(Zip: TZipFile; const At: string): TZipPath;
begin
  Result.Root := Zip;
  Result.At := At;
  Result.Names := nil;
  Result.Lookup := nil;
  { make the lists once }
  if Zip.Mode = 'r' then
  begin
    Result.Names := CompleteNames(Zip);
    Result.Lookup := SortedNames(Result.Names);
  end;
end;

{ _next }
function NextPath(const P: TZipPath; const At: string): TZipPath;
begin
  { the same archive and the same lists }
  Result := P;
  Result.At := At;
end;

{ joinpath() and the / operator }
function JoinPath(const P: TZipPath; const Others: array of string):
  TZipPath;
var
  Parts: TStringArray;
  I: Integer;
  At: string;
begin
  Parts := nil;
  SetLength(Parts, Length(Others) + 1);
  { the place of this path comes first }
  Parts[0] := P.At;
  for I := 0 to High(Others) do
    Parts[I + 1] := Others[I];
  At := Posix.Join(Parts);
  { resolve_dir }
  if HasMember(P, At + '/') and not HasMember(P, At) then
    At := At + '/';
  Result := NextPath(P, At);
end;

{ the directory above }
function Parent(const P: TZipPath): TZipPath;
var
  At: string;
begin
  if P.At = '' then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('the parent of the root is no path in the ' +
      'archive: use ParentDir');
  At := Posix.DirName(RStripSep(P.At));
  if At <> '' then
    At := At + '/';
  Result := NextPath(P, At);
end;

{ a path at the top of the archive is named after the archive itself }
{ the errors of pathlib and of os.fspath for a file name that is None }
procedure CheckArchiveName(const P: TZipPath);
begin
  if P.Root.Filename = '' then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create('argument should be a str or an os.PathLike ' +
      'object where __fspath__ returns a str, not ''NoneType''');
end;

{ parent of the path at the top: where the archive lies }
function ParentDir(const P: TZipPath): string;
begin
  CheckArchiveName(P);
  Result := PathLib.PurePathToString(PathLib.PurePathParent(
    { this is a real file, so the rules of this system count }
    PathLib.PurePathHost([P.Root.Filename])));
end;

{ the same open archive and the same place }
function SamePath(const A, B: TZipPath): Boolean;
begin
  Result := (A.Root = B.Root) and (A.At = B.At);
end;

{ str(): the name of the archive and the place in it }
function ToStr(const P: TZipPath): string;
begin
  if P.Root.Filename = '' then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create('expected str, bytes or os.PathLike object, ' +
      'not NoneType');
  Result := Posix.Join([P.Root.Filename, P.At]);
end;

{ repr() }
function Repr(const P: TZipPath): string;
var
  Archive: string;
begin
  Archive := 'None';
  { an archive in memory has no name }
  if P.Root.Filename <> '' then
    Archive := StringX.PythonReprStr(P.Root.Filename);
  Result := 'Path(' + Archive + ', ' + StringX.PythonReprStr(P.At) + ')';
end;

{ _base }
function BasePath(const P: TZipPath): TPurePath;
begin
  { the place in the archive, or the archive itself at the top }
  if P.At <> '' then
    Exit(PathLib.PurePosixPath(P.At));
  CheckArchiveName(P);
  Result := PathLib.PurePosixPath(P.Root.Filename);
end;

{ the parts of the name, as pathlib gives them }
function Name(const P: TZipPath): string;
begin
  Result := PathLib.PurePathName(BasePath(P));
end;

function Stem(const P: TZipPath): string;
begin
  Result := PathLib.PurePathStem(BasePath(P));
end;

{ the last ending, with its dot }
function Suffix(const P: TZipPath): string;
begin
  Result := PathLib.PurePathSuffix(BasePath(P));
end;

{ all endings }
function Suffixes(const P: TZipPath): TStringArray;
begin
  Result := PathLib.PurePathSuffixes(BasePath(P));
end;

{ filename }
function FileName(const P: TZipPath): string;
begin
  CheckArchiveName(P);
  Result := PathLib.PurePathToString(PathLib.PurePathHost(
    [P.Root.Filename, P.At]));
end;

{ the top and all names with a slash at the end }
function IsDir(const P: TZipPath): Boolean;
begin
  Result := (P.At = '') or (P.At[Length(P.At)] = '/');
end;

{ also for a directory that only follows from other names }
function Exists(const P: TZipPath): Boolean;
begin
  Result := HasMember(P, P.At);
end;

{ a file must exist, and a directory is no file }
function IsFile(const P: TZipPath): Boolean;
begin
  Result := Exists(P) and not IsDir(P);
end;

function IsSymlink(const P{%H-}: TZipPath): Boolean;
begin
  { python/cpython#82102 }
  Result := False;
end;

procedure Append(var List: TZipPathArray; const P: TZipPath);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := P;
end;

{ iterdir(): what lies directly in this directory }
function IterDir(const P: TZipPath): TZipPathArray;
var
  Member, Here: string;
begin
  if not IsDir(P) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Can''t listdir a file');
  Result := nil;
  Here := RStripSep(P.At);
  for Member in NamesOf(P) do
    { _is_child }
    if Posix.DirName(RStripSep(Member)) = Here then
      Append(Result, NextPath(P, Member));
end;

{ match(): from the right, as in pathlib }
function Match(const P: TZipPath; const Pattern: string): Boolean;
begin
  Result := PathLib.PurePathMatch(PathLib.PurePosixPath(P.At), Pattern);
end;

{ a pattern of glob as a regular expression }
function TranslateGlob(const Pattern: string): string;
var
  M: TReMatch;
  List: TReMatchList;
  I: Integer;
  S: string;
begin
  Result := '';
  { separate: sets of characters are kept as they are }
  List := Re.ReFindIter('([^\[]+)|(?P<set>[\[].*?[\]])|([\[][^\]]*$)',
    Pattern);
  for I := 0 to High(List) do
  begin
    M := List[I];
    S := M.Group('set');
    { no set: everything is plain but the stars and the question mark }
    if S = '' then
    begin
      S := Re.ReEscape(M.Group(0));
      { two stars go through directories, one star does not }
      S := StringReplace(S, '\*\*', '.*', [rfReplaceAll]);
      S := StringReplace(S, '\*', '[^/]*', [rfReplaceAll]);
      S := StringReplace(S, '\?', '.', [rfReplaceAll]);
    end;
    Result := Result + S;
    M.Free;
  end;
  { match_dirs: the names of directories end with a slash }
  Result := Result + '[/]?';
end;

{ glob(): all names that match below this path }
function Glob(const P: TZipPath; const Pattern: string): TZipPathArray;
var
  Compiled: TRePattern;
  M: TReMatch;
  Member: string;
begin
  if Pattern = '' then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Unacceptable pattern: ''''');
  Result := nil;
  { the place itself is plain text }
  Compiled := Re.ReCompile(Re.ReEscape(P.At) + TranslateGlob(Pattern));
  for Member in NamesOf(P) do
  begin
    { nil when it does not match }
    M := Compiled.FullMatch(Member);
    if M <> nil then
      Append(Result, NextPath(P, Member));
    M.Free;
  end;
end;

{ rglob(): at any depth }
function RGlob(const P: TZipPath; const Pattern: string): TZipPathArray;
begin
  Result := Glob(P, '**/' + Pattern);
end;

{ relative_to() }
function RelativeTo(const P, Other: TZipPath): string;
begin
  Result := RelativeTo(P, Other, []);
end;

function RelativeTo(const P, Other: TZipPath;
  const Extra: array of string): string;
begin
  Result := Posix.RelPath(ToStr(P), ToStr(JoinPath(Other, Extra)));
end;

{ ---- the streams ---- }

type
  { a ZipExtFile or a _ZipWriteFile as a stream of PyIO }
  TMemberStream = class(TBinaryIOBase)
  private
    { only one of the two is there }
    FReader: TZipExtFile;
    FWriter: TZipWriteFile;
    FMember: string;
  protected
    function TryName(out AName, ARepr: string): Boolean; override;
  public
    constructor Create(AReader: TZipExtFile; AWriter: TZipWriteFile;
      const AMember: string);
    destructor Destroy; override;
    procedure Close; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function Seekable: Boolean; override;
    function Seek(Offset: Int64; Whence: Integer = SEEK_SET): Int64;
      override;
    function Tell: Int64; override;
    function HasRead1: Boolean; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryRead1(Size: Int64; out Data: TByteArray): Boolean; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
  end;

{ the characters as bytes }
function BytesOf(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

{ the stream owns the reader or the writer }
constructor TMemberStream.Create(AReader: TZipExtFile;
  AWriter: TZipWriteFile; const AMember: string);
begin
  inherited Create;
  FReader := AReader;
  FWriter := AWriter;
  FMember := AMember;
end;

{ the inherited part closes the stream, so it comes first }
destructor TMemberStream.Destroy;
begin
  inherited Destroy;
  FReader.Free;
  FWriter.Free;
end;

{ only a reader has a name in Python }
function TMemberStream.TryName(out AName, ARepr: string): Boolean;
begin
  AName := FMember;
  ARepr := StringX.PythonReprStr(FMember);
  Result := FReader <> nil;
end;

procedure TMemberStream.Close;
begin
  { a second Close does nothing }
  if Closed then
    Exit;
  inherited Close;
  if FReader <> nil then
    FReader.Close;
  if FWriter <> nil then
    FWriter.Close;
end;

{ what can be done with the stream depends on which of the two is there }
function TMemberStream.Readable: Boolean;
begin
  CheckClosed;
  Result := FReader <> nil;
end;

function TMemberStream.Writable: Boolean;
begin
  CheckClosed;
  Result := FWriter <> nil;
end;

function TMemberStream.Seekable: Boolean;
begin
  CheckClosed;
  Result := (FReader <> nil) and FReader.Seekable;
end;

{ the writer cannot seek; the inherited method raises the error }
function TMemberStream.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  if FReader = nil then
    Exit(inherited Seek(Offset, Whence));
  Result := FReader.Seek(Offset, Whence);
end;

function TMemberStream.Tell: Int64;
begin
  if FReader = nil then
    Exit(inherited Tell);
  Result := FReader.Tell;
end;

function TMemberStream.HasRead1: Boolean;
begin
  Result := True;
end;

{ True: these streams always have data or are at their end }
function TMemberStream.TryRead(Size: Int64; out Data: TByteArray): Boolean;
begin
  CheckReadable;
  Data := BytesOf(FReader.Read(Size));
  Result := True;
end;

{ at most one read of the archive }
function TMemberStream.TryRead1(Size: Int64; out Data: TByteArray): Boolean;
begin
  CheckReadable;
  Data := BytesOf(FReader.Read1(Size));
  Result := True;
end;

{ write() takes a string }
function TMemberStream.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
var
  S: string;
begin
  CheckWritable;
  SetString(S, PChar(Buf), Count);
  Result := FWriter.Write(S);
end;

{ open(): 'r' or 'w', with 'b' for bytes }
function Open(const P: TZipPath; const Mode: string;
  const Encoding: string; const Errors: string; const Newline: string;
  const Pwd: string): TIOBase;
var
  Stream: TMemberStream;
begin
  if IsDir(P) then
    { DOWNPORT: raise -> error code }
    raise EPyIsADirectoryError.Create(ToStr(P));
  if (Copy(Mode, 1, 1) = 'r') and not Exists(P) then
    { DOWNPORT: raise -> error code }
    raise EPyFileNotFoundError.Create(ToStr(P));
  { the letter for the direction }
  case Copy(Mode, 1, 1) of
    'r': Stream := TMemberStream.Create(P.Root.Open(P.At, Pwd), nil, P.At);
    'w':
      begin
        { the archive can only be read with a password }
        if Pwd <> '' then
          { DOWNPORT: raise -> error code }
          raise EPyValueError.Create('pwd is only supported for reading ' +
            'files');
        Stream := TMemberStream.Create(nil, P.Root.OpenWrite(P.At), P.At);
      end;
  else
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('open() requires mode "r" or "w"');
  end;
  try
    { bytes: the stream itself }
    if Pos('b', Mode) > 0 then
    begin
      if (Encoding <> '') or (Errors <> '') or
        (Newline <> PyIO.NewlineNone) then
        { DOWNPORT: raise -> error code }
        raise EPyValueError.Create('encoding args invalid for binary ' +
          'operation');
      Exit(Stream);
    end;
    { text: the wrapper owns the stream }
    Result := TTextIOWrapper.Create(Stream, Encoding, Errors, Newline);
  except
    { not used after all }
    Stream.Free;
    { DOWNPORT: raise -> error code }
    raise;
  end;
end;

{ read_text() }
function ReadText(const P: TZipPath; const Encoding: string;
  const Errors: string; const Newline: string): string;
var
  F: TTextIOWrapper;
begin
  { mode r always gives a text stream }
  F := TTextIOWrapper(Open(P, 'r', Encoding, Errors, Newline));
  try
    Result := F.Read;
  finally
    F.Free;
  end;
end;

{ read_bytes() }
function ReadBytes(const P: TZipPath): TByteArray;
var
  F: TBinaryIOBase;
begin
  F := TBinaryIOBase(Open(P, 'rb'));
  try
    Result := F.Read;
  finally
    F.Free;
  end;
end;

initialization
  Posix := OsPath.PosixPathLib;

finalization
  Posix.Free;

end.
