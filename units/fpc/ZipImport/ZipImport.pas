unit ZipImport;

{ ZipImport - Pascal port of CPython 3.12's zipimport, Lib/zipimport.py:
  imports modules from Zip archives.

  A program that uses this unit can have archives in SysPath, 'x.zip' or
  'x.zip/dir', because the unit puts its path hook in front of the one for
  directories, as Python does. The rest is in the unit Importlib, and so is
  what it says about running the modules that are found.

  Differences from Python:
  - Data is decompressed with zlib directly, so that there is no message
    "zlib UNAVAILABLE". Its errors are EZipImportZlibError, zlib.error.
  - Text is UTF-8.
  - load_module() does not set __builtins__.
  - get_resource_reader is LoaderResourceReader of the unit
    ImportlibResources, which gives a ZipReader. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Importlib;

type
  EZipImportError = class(EPyImportError)
    function PyName: string; override;
  end;

  { zlib.error }
  EZipImportZlibError = class(EPyError)
    function PyName: string; override;
  end;

  { the tuple in _files }
  TZipTocEntry = record
    { with the archive before it }
    Path: string;
    Compress: Word;
    DataSize, FileSize: LongWord;
    FileOffset: Int64;
    Time, Date: Word;
    Crc: LongWord;
  end;

  { _files: what _read_directory returns }
  IZipDirectory = interface
    ['{5E7F4E3C-0A5C-4B1E-8C53-6B0E5E6E0A01}']
    function Contains(const Name: string): Boolean;
    function TryGet(const Name: string; out Entry: TZipTocEntry): Boolean;
    function Names: TStringArray;
  end;

  { zipimporter(archivepath): Create raises ZipImportError when the path is
    not that of an archive, or of a directory in one }
  TZipImporter = class(TLoaderBasics, IPathEntryFinder)
  private
    FFiles: IZipDirectory;
    FArchive, FPrefix: string;
    function ModulePath(const Fullname: string): string;
    function ModuleInfo(const Fullname: string; out IsPkg: Boolean):
      Boolean;
    function ReadEntry(const Entry: TZipTocEntry): TByteArray;
    function Unmarshal(const Pathname, FullPath, Fullname: string;
      const Data: TByteArray): ICode;
    function ModuleCode(const Fullname: string; out IsPkg: Boolean;
      out ModPath: string): ICode;
  public
    constructor Create(const Path: string);
    { nil if the module was not found. A spec without loader is that of a
      part of a namespace package. }
    function FindSpec(const Fullname: string; const Target: IModule):
      IModuleSpec;
    { ZipImportError if the module couldn't be imported }
    function GetCode(const Fullname: string): ICode; override;
    { OSError if the file wasn't found }
    function GetData(const Path: string): TByteArray; override;
    function GetFilename(const Fullname: string): string; override;
    { False if the archive does contain the module, but has no source for
      it }
    function GetSource(const Fullname: string; out Source: string): Boolean;
      override;
    function IsPackage(const Fullname: string): Boolean; override;
    { Deprecated since Python 3.10. Use ExecModule instead. }
    function LoadModule(const Fullname: string): IModule; override;
    { Reload the file data of the archive path. }
    procedure InvalidateCaches;
    function TypeName: string; override;
    function Repr: string; override;
    property Archive: string read FArchive;
    { ends with the path separator, or is empty }
    property Prefix: string read FPrefix;
    property Files: IZipDirectory read FFiles;
  end;

  { zipimporter as an entry of sys.path_hooks }
  TZipImporterHook = class(TInterfacedObject, IPathHook)
    function Hook(const Path: string): IPathEntryFinder;
  end;

{ _zip_directory_cache.clear(): the archives are read again by the next
  zipimporter }
procedure ClearZipDirectoryCache;
{ its keys }
function ZipDirectoryCacheKeys: TStringArray;

implementation

uses
  ZlibCore, StringX, Os, Codecs, Warnings;

const
  PathSep = {$IFDEF WINDOWS}'\'{$ELSE}'/'{$ENDIF};
  EndCentralDirSize = 22;
  EndArchive: RawByteString = 'PK'#5#6;
  MaxCommentLen = (1 shl 16) - 1;

type
  TZipDirectory = class(TInterfacedObject, IZipDirectory)
  private
    FNames: TStringList;           { sorted; the objects are the indexes }
    FEntries: array of TZipTocEntry;
  public
    constructor Create;
    destructor Destroy; override;
    procedure SetItem(const Name: string; const Entry: TZipTocEntry);
    function Contains(const Name: string): Boolean;
    function TryGet(const Name: string; out Entry: TZipTocEntry): Boolean;
    function Names: TStringArray;
  end;

  TCachedDirectory = record
    Archive: string;
    Files: IZipDirectory;
  end;

  TSearchEntry = record
    Suffix: string;
    IsBytecode, IsPackage: Boolean;
  end;

const
  { _zip_searchorder defines how we search for a module in the Zip archive: we
    first search for a package __init__, then for non-package .pyc, and .py
    entries. The .pyc entries are swapped by initzipimport() if we run in
    optimized mode. Also, '/' is replaced by path_sep there. }
  SearchOrder: array[0..3] of TSearchEntry = (
    (Suffix: PathSep + '__init__.pyc'; IsBytecode: True; IsPackage: True),
    (Suffix: PathSep + '__init__.py'; IsBytecode: False; IsPackage: True),
    (Suffix: '.pyc'; IsBytecode: True; IsPackage: False),
    (Suffix: '.py'; IsBytecode: False; IsPackage: False));

var
  { _zip_directory_cache }
  Cache: array of TCachedDirectory = nil;
  CacheGuard: TRTLCriticalSection;

{ the names that Python shows for these errors }
function EZipImportError.PyName: string;
begin
  Result := 'ZipImportError';
end;

function EZipImportZlibError.PyName: string;
begin
  Result := 'error';
end;

{ an error with the name and the path that ImportError carries }
function ZipError(const Msg, Name, Path: string): EZipImportError;
begin
  Result := EZipImportError.Create(Msg);
  Result.ImportName := Name;
  Result.ImportPath := Path;
end;

{ ---- TZipDirectory and its cache ---- }

constructor TZipDirectory.Create;
begin
  inherited Create;
  FNames := TStringList.Create;
  { compare names byte by byte, as Python compares texts }
  FNames.CaseSensitive := True;
  FNames.UseLocale := False;
  FNames.Sorted := True;
end;

destructor TZipDirectory.Destroy;
begin
  FNames.Free;
  inherited Destroy;
end;

{ dict[name] = entry; the entries keep the order in which they came }
procedure TZipDirectory.SetItem(const Name: string;
  const Entry: TZipTocEntry);
var
  I, N: Integer;
begin
  I := FNames.IndexOf(Name);
  if I >= 0 then
    N := PtrInt(FNames.Objects[I])
  else
  begin
    N := FNames.Count;
    if N >= Length(FEntries) then
      SetLength(FEntries, 2 * N + 8);
    { the number of the entry travels as the object of the name }
    FNames.AddObject(Name, TObject(PtrInt(N)));
  end;
  FEntries[N] := Entry;
end;

function TZipDirectory.Contains(const Name: string): Boolean;
begin
  Result := FNames.IndexOf(Name) >= 0;
end;

function TZipDirectory.TryGet(const Name: string;
  out Entry: TZipTocEntry): Boolean;
var
  I: Integer;
begin
  I := FNames.IndexOf(Name);
  Result := I >= 0;
  if Result then
    Entry := FEntries[PtrInt(FNames.Objects[I])]
  else
    Entry := Default(TZipTocEntry);
end;

{ in the order of the archive, not in that of the sorted list }
function TZipDirectory.Names: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, FNames.Count);
  for I := 0 to High(Result) do
    Result[PtrInt(FNames.Objects[I])] := FNames[I];
end;

{ the place of an archive in the cache; the caller holds the lock }
function CacheIndex(const Archive: string): Integer;
begin
  for Result := 0 to High(Cache) do
    if Cache[Result].Archive = Archive then
      Exit;
  Result := -1;
end;

function CachedDirectory(const Archive: string; out Files: IZipDirectory):
  Boolean;
var
  I: Integer;
begin
  Files := nil;
  EnterCriticalSection(CacheGuard);
  try
    I := CacheIndex(Archive);
    Result := I >= 0;
    if Result then
      Files := Cache[I].Files;
  finally
    LeaveCriticalSection(CacheGuard);
  end;
end;

{ nil removes the archive }
procedure SetCached(const Archive: string; const Files: IZipDirectory);
var
  I, J: Integer;
begin
  EnterCriticalSection(CacheGuard);
  try
    I := CacheIndex(Archive);
    if Files <> nil then
    begin
      if I < 0 then
      begin
        I := Length(Cache);
        SetLength(Cache, I + 1);
        Cache[I].Archive := Archive;
      end;
      Cache[I].Files := Files;
    end
    else if I >= 0 then
    begin
      { close the gap }
      for J := I + 1 to High(Cache) do
        Cache[J - 1] := Cache[J];
      SetLength(Cache, Length(Cache) - 1);
    end;
  finally
    LeaveCriticalSection(CacheGuard);
  end;
end;

procedure ClearZipDirectoryCache;
begin
  EnterCriticalSection(CacheGuard);
  Cache := nil;
  LeaveCriticalSection(CacheGuard);
end;

function ZipDirectoryCacheKeys: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  EnterCriticalSection(CacheGuard);
  try
    SetLength(Result, Length(Cache));
    for I := 0 to High(Cache) do
      Result[I] := Cache[I].Archive;
  finally
    LeaveCriticalSection(CacheGuard);
  end;
end;

{ ---- reading ---- }

function OpenArchive(const Archive: string): Integer;
begin
  Result := OsOpen(Archive, O_RDONLY
    {$IFDEF WINDOWS} or O_BINARY or O_NOINHERIT{$ELSE} or O_CLOEXEC{$ENDIF});
end;

{ fp.read(Count) }
function ReadBytes(Fd: Integer; Count: Int64): RawByteString;
var
  Part: TByteArray;
  Got, N: Integer;
begin
  Result := '';
  Got := 0;
  { a read can give less than was asked for }
  while Got < Count do
  begin
    if Count - Got > 1 shl 20 then
      Part := OsRead(Fd, 1 shl 20)
    else
      Part := OsRead(Fd, Count - Got);
    N := Length(Part);
    if N = 0 then
      Exit;
    SetLength(Result, Got + N);
    Move(Part[0], Result[Got + 1], N);
    Inc(Got, N);
  end;
end;

{ _unpack_uint16 and _unpack_uint32 at an offset from 0 }
{ numbers in a zip file have the low byte first }
function U16(const S: RawByteString; At: Integer): Word;
begin
  Result := Ord(S[At + 1]) or Ord(S[At + 2]) shl 8;
end;

function U32(const S: RawByteString; At: Integer): LongWord;
begin
  Result := U16(S, At) or LongWord(U16(S, At + 2)) shl 16;
end;

function ToBytes(const S: RawByteString): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

{ the last place of Sub in S, from 1; 0 when it is not there }
function RFindBytes(const Sub, S: RawByteString): Integer;
begin
  Result := Length(S) - Length(Sub) + 1;
  while (Result > 0) and
    (CompareByte(S[Result], Sub[1], Length(Sub)) <> 0) do
    Dec(Result);
  if Result < 0 then
    Result := 0;
end;

{ Given a path to a Zip archive, build a dict, mapping file names (local to
  the archive, using SEP as a separator) to toc entries. }
function ReadDirectory(const Archive: string): IZipDirectory;
var
  Files: TZipDirectory;
  Fd, Count: Integer;
  Buffer, Data, RawName: RawByteString;
  Name, Quoted: string;
  HeaderPosition, FileSize, CommentStart, HeaderSize, HeaderOffset,
    ArcOffset, FileOffset, P, NameSize: Int64;
  Flags: Word;
  Entry: TZipTocEntry;

  { the error for all failures while reading }
  function CannotRead: EZipImportError;
  begin
    Result := ZipError('can''t read Zip file: ' + Quoted, '', Archive);
  end;

  function Seek(Offset: Int64; Whence: Integer): Int64;
  begin
    try
      Result := OsLseek(Fd, Offset, Whence);
    except
      on EPyOSError do
        raise CannotRead;
    end;
  end;

  function Read(Size: Int64): RawByteString;
  begin
    try
      Result := ReadBytes(Fd, Size);
    except
      on EPyOSError do
        raise CannotRead;
    end;
  end;

begin
  { the path as it stands in the messages }
  Quoted := PythonReprStr(Archive);
  try
    Fd := OpenArchive(Archive);
  except
    on EPyOSError do
      raise ZipError('can''t open Zip file: ' + Quoted, '', Archive);
  end;
  { the end record is the last thing in the file, if there is no comment }
  try
    HeaderPosition := Seek(-EndCentralDirSize, 2);
    Buffer := Read(EndCentralDirSize);
    if Length(Buffer) <> EndCentralDirSize then
      raise CannotRead;
    if Copy(Buffer, 1, 4) <> EndArchive then
    begin
      { Bad: End of Central Dir signature
        Check if there's a comment. }
      { with a comment it lies somewhere in the last 64 KB }
      FileSize := Seek(0, 2);
      CommentStart := FileSize - MaxCommentLen - EndCentralDirSize;
      if CommentStart < 0 then
        CommentStart := 0;
      Seek(CommentStart, 0);
      Data := Read(MaxCommentLen + EndCentralDirSize);
      P := RFindBytes(EndArchive, Data) - 1;
      if P < 0 then
        raise ZipError('not a Zip file: ' + Quoted, '', Archive);
      Buffer := Copy(Data, P + 1, EndCentralDirSize);
      if Length(Buffer) <> EndCentralDirSize then
        raise ZipError('corrupt Zip file: ' + Quoted, '', Archive);
      HeaderPosition := FileSize - Length(Data) + P;
    end;
    HeaderSize := U32(Buffer, 12);
    HeaderOffset := U32(Buffer, 16);
    if HeaderPosition < HeaderSize then
      raise ZipError('bad central directory size: ' + Quoted, '', Archive);
    if HeaderPosition < HeaderOffset then
      raise ZipError('bad central directory offset: ' + Quoted, '',
        Archive);
    { the directory ends where the end record begins }
    Dec(HeaderPosition, HeaderSize);
    { more than 0 when something stands in front of the archive }
    ArcOffset := HeaderPosition - HeaderOffset;
    if ArcOffset < 0 then
      raise ZipError('bad central directory size or offset: ' + Quoted, '',
        Archive);
    Files := TZipDirectory.Create;
    Result := Files;
    { Start of Central Directory }
    Count := 0;
    Seek(HeaderPosition, 0);
    while True do
    begin
      Buffer := ReadBytes(Fd, 46);
      if Length(Buffer) < 4 then
        raise EPyEOFError.Create('EOF read where not expected');
      { Start of file header }
      if Copy(Buffer, 1, 4) <> 'PK'#1#2 then
        Break;                     { Bad: Central Dir File Header }
      if Length(Buffer) <> 46 then
        raise EPyEOFError.Create('EOF read where not expected');
      Flags := U16(Buffer, 8);
      Entry.Compress := U16(Buffer, 10);
      Entry.Time := U16(Buffer, 12);
      Entry.Date := U16(Buffer, 14);
      Entry.Crc := U32(Buffer, 16);
      Entry.DataSize := U32(Buffer, 20);
      Entry.FileSize := U32(Buffer, 24);
      NameSize := U16(Buffer, 28);
      { the length of name, extra field and comment together }
      HeaderSize := NameSize + U16(Buffer, 30) + U16(Buffer, 32);
      FileOffset := U32(Buffer, 42);
      if FileOffset > HeaderOffset then
        raise ZipError('bad local header offset: ' + Quoted, '', Archive);
      Entry.FileOffset := FileOffset + ArcOffset;
      RawName := Read(NameSize);
      if Length(RawName) <> NameSize then
        raise CannotRead;
      { On Windows, calling fseek to skip over the fields we don't use is
        slower than reading the data because fseek flushes stdio's internal
        buffers. See issue #8745. }
      if Length(Read(HeaderSize - NameSize)) <> HeaderSize - NameSize then
        raise CannotRead;
      if Flags and $800 <> 0 then
        { UTF-8 file names extension }
        Name := CodecDecodeBytes(ToBytes(RawName), 'utf-8', 'strict')
      else
        { Historical ZIP filename encoding; ASCII is the same in it }
        Name := CodecDecodeBytes(ToBytes(RawName), 'cp437', 'strict');
      {$IFDEF WINDOWS}
      Name := StringReplace(Name, '/', PathSep, [rfReplaceAll]);
      {$ENDIF}
      { the path of a file is the archive's path with its name behind }
      Entry.Path := ImportPathJoin([Archive, Name]);
      Files.SetItem(Name, Entry);
      Inc(Count);
    end;
  finally
    OsClose(Fd);
  end;
  VerboseMessage(Format('zipimport: found %d names in ', [Count]) + Quoted);
end;

{ zlib.decompress(data, -15) }
function Inflate15(const Data: RawByteString): RawByteString;
var
  Strm: ZlibCore.TZStream;
  Ret, Got: Integer;
  Msg: string;
  Chunk: array[0..16383] of Byte;
begin
  Result := '';
  { -15: data without a header }
  FillChar(Strm, SizeOf(Strm), 0);
  Ret := ZlibCore.InflateInit2(Strm, -15);
  if Ret <> Z_OK then
    raise EZipImportZlibError.CreateFmt(
      'Error %d while preparing to decompress data', [Ret]);
  try
    if Data <> '' then
    begin
      Strm.next_in := @Data[1];
      Strm.avail_in := Length(Data);
    end;
    repeat
      Strm.next_out := @Chunk[0];
      Strm.avail_out := SizeOf(Chunk);
      Ret := ZlibCore.Inflate(Strm, Z_NO_FLUSH);
      Got := SizeOf(Chunk) - Strm.avail_out;
      if Got > 0 then
      begin
        SetLength(Result, Length(Result) + Got);
        Move(Chunk[0], Result[Length(Result) - Got + 1], Got);
      end;
    { Z_OK means that there may be more }
    until (Ret <> Z_OK);
    if Ret = Z_STREAM_END then
      Exit;
    if Strm.msg <> nil then
      Msg := StrPas(PChar(Strm.msg))
    else if Ret = Z_BUF_ERROR then
      Msg := 'incomplete or truncated stream'
    else if Ret = Z_DATA_ERROR then
      Msg := 'invalid input data'
    else
      Msg := 'inconsistent stream state';
    raise EZipImportZlibError.CreateFmt(
      'Error %d while decompressing data: %s', [Ret, Msg]);
  finally
    ZlibCore.InflateEnd(Strm);
  end;
end;

{ _get_data: Given a path to a Zip file and a toc_entry, return the
  (uncompressed) data. }
function TZipImporter.ReadEntry(const Entry: TZipTocEntry): TByteArray;
var
  Fd: Integer;
  Buffer, Data: RawByteString;
  Quoted: string;

  procedure Seek(Offset: Int64);
  begin
    try
      OsLseek(Fd, Offset, 0);
    except
      on EPyOSError do
        raise ZipError('can''t read Zip file: ' + Quoted, '', FArchive);
    end;
  end;

begin
  { the archive is opened again for each file }
  Quoted := PythonReprStr(FArchive);
  Fd := OpenArchive(FArchive);
  try
    { Check to make sure the local file header is correct }
    Seek(Entry.FileOffset);
    Buffer := ReadBytes(Fd, 30);
    if Length(Buffer) <> 30 then
      raise EPyEOFError.Create('EOF read where not expected');
    if Copy(Buffer, 1, 4) <> 'PK'#3#4 then
      { Bad: Local File Header }
      raise ZipError('bad local file header: ' + Quoted, '', FArchive);
    { name and extra field stand between the header and the data }
    { Start of file data }
    Seek(Entry.FileOffset + 30 + U16(Buffer, 26) + U16(Buffer, 28));
    Data := ReadBytes(Fd, Entry.DataSize);
    if Length(Data) <> Entry.DataSize then
      raise EPyOSError.Create('zipimport: can''t read data');
  finally
    OsClose(Fd);
  end;
  if Entry.Compress = 0 then
    { data is not compressed }
    Exit(ToBytes(Data));
  { Decompress with zlib }
  { the message about zlib is the one of Python in verbose mode }
  VerboseMessage('zipimport: zlib available');
  Result := ToBytes(Inflate15(Data));
end;

{ ---- the time of an entry ---- }

type
  { with room for what the C libraries have after these }
  TTmRec = record
    Sec, Min, Hour, MDay, Mon, Year, WDay, YDay, IsDst: LongInt;
    Rest: array[0..7] of Int64;
  end;

{$IFDEF WINDOWS}
function c_mktime(var Tm: TTmRec): Int64; cdecl;
  external 'msvcrt.dll' name '_mktime64';
{$ELSE}
function c_mktime(var Tm: TTmRec): PtrInt; cdecl;
  external 'c' name 'mktime';
{$ENDIF}

{ Convert the date/time values found in the Zip archive to a value that's
  compatible with the time stamp stored in .pyc files. }
function ParseDosTime(D, T: Word): Int64;
var
  Tm: TTmRec;
begin
  FillChar(Tm, SizeOf(Tm), 0);
  { DOS counts years from 1980, C from 1900 }
  Tm.Year := (D shr 9) + 80;
  Tm.Mon := ((D shr 5) and $0F) - 1;
  Tm.MDay := D and $1F;
  Tm.Hour := T shr 11;
  Tm.Min := (T shr 5) and $3F;
  { seconds are stored in steps of two }
  Tm.Sec := (T and $1F) * 2;
  { let the library find out about summer time }
  Tm.IsDst := -1;
  Result := c_mktime(Tm);
end;

{ ---- TZipImporter ---- }

constructor TZipImporter.Create(const Path: string);
var
  Rest, Head, Tail: string;
  Parts: TStringArray;
  I: Integer;
  St: TOsStatResult;
  Found: Boolean;
begin
  inherited Create;
  if Path = '' then
    raise ZipError('archive path is empty', '', Path);
  Rest := Path;
  {$IFDEF WINDOWS}
  Rest := StringReplace(Rest, '/', PathSep, [rfReplaceAll]);
  {$ENDIF}
  Parts := nil;
  { the path may go on inside of the archive: take parts off its end until }
  repeat
    { a file is found }
    try
      St := OsStat(Rest);
      Found := True;
    except
      on EPyOSError do
        Found := False;
    end;
    { only a regular file can be an archive }
    if Found then
    begin
      { it exists; stat.S_ISREG }
      if St.st_mode and $F000 <> $8000 then
        { it's a not file }
        raise ZipError('not a Zip file', '', Rest);
      Break;
    end;
    { On Windows a ValueError is raised for too long paths. Back up one path
      element. }
    ImportPathSplit(Rest, Head, Tail);
    { nothing left to take off }
    if Head = Rest then
      raise ZipError('not a Zip file', '', Rest);
    Rest := Head;
    Insert(Tail, Parts, 0);
  until False;
  { read each archive only once }
  if not CachedDirectory(Rest, FFiles) then
  begin
    FFiles := ReadDirectory(Rest);
    SetCached(Rest, FFiles);
  end;
  FArchive := Rest;
  { a prefix directory following the ZIP file path. }
  FPrefix := '';
  { the parts taken off lead to the folder within the archive }
  for I := 0 to High(Parts) do
    if Parts[I] <> '' then
      FPrefix := FPrefix + Parts[I] + PathSep;
end;

{ _get_module_path: Given a (sub)modulename, write the potential file path in
  the archive (without extension) to the path buffer. }
function TZipImporter.ModulePath(const Fullname: string): string;
var
  I: Integer;
begin
  { only the last name counts, for the prefix holds the packages }
  I := Length(Fullname);
  while (I > 0) and (Fullname[I] <> '.') do
    Dec(I);
  Result := FPrefix + Copy(Fullname, I + 1, MaxInt);
end;

{ _get_module_info: False when the module is not there }
function TZipImporter.ModuleInfo(const Fullname: string;
  out IsPkg: Boolean): Boolean;
var
  Path: string;
  I: Integer;
begin
  IsPkg := False;
  Path := ModulePath(Fullname);
  { the first suffix that the archive has decides }
  for I := 0 to High(SearchOrder) do
    if FFiles.Contains(Path + SearchOrder[I].Suffix) then
    begin
      IsPkg := SearchOrder[I].IsPackage;
      Exit(True);
    end;
  Result := False;
end;

function TZipImporter.FindSpec(const Fullname: string;
  const Target: IModule): IModuleSpec;
var
  IsPkg: Boolean;
  Path: string;
  Locations: ISearchPath;
begin
  { a module or a package of its own }
  if ModuleInfo(Fullname, IsPkg) then
    Exit(SpecFromLoader(Fullname, Self, '', IsPkg));
  { Not a module or regular package. See if this is a directory, and therefore
    possibly a portion of a namespace package.

    We're only interested in the last path component of fullname earlier
    components are recorded in self.prefix. }
  Path := ModulePath(Fullname);
  if not FFiles.Contains(Path + PathSep) then
    Exit(nil);
  { This is possibly a portion of a namespace package. Return the string
    representing its path, without a trailing separator. }
  Result := TModuleSpec.Create(Fullname, nil, True);
  Locations := Result.SubmoduleSearchLocations;
  Locations.Append(FArchive + PathSep + Path);
end;

{ Given the contents of a .py[co] file, unmarshal the data and return the code
  object. Raises ImportError it the magic word doesn't match, or if the
  recorded .py[co] metadata does not match the source. nil: it is stale }
function TZipImporter.Unmarshal(const Pathname, FullPath, Fullname: string;
  const Data: TByteArray): ICode;
var
  Flags, StoredTime, StoredSize: LongWord;
  Source: TZipTocEntry;
  HasSource: Boolean;
  Mtime: Int64;

  { a number of four bytes in the header of the file }
  function Stored(At: Integer): LongWord;
  begin
    Result := LongWord(Data[At]) or LongWord(Data[At + 1]) shl 8 or
      LongWord(Data[At + 2]) shl 16 or LongWord(Data[At + 3]) shl 24;
  end;

begin
  { checks the magic number and gives the flags }
  Flags := ClassifyPyc(Data, Fullname, FullPath);
  { strip 'c' from *.pyc }
  HasSource := FFiles.TryGet(Copy(FullPath, 1, Length(FullPath) - 1),
    Source);
  { bit 0: the file is checked by a hash and not by its time }
  if Flags and 1 <> 0 then
  { bit 1: the hash must be checked }
  begin
    if HasSource and (CheckHashBasedPycs <> 'never') and
      ((Flags and 2 <> 0) or (CheckHashBasedPycs = 'always')) then
      ValidateHashPyc(Data, SourceHash(ReadEntry(Source)), Fullname,
        FullPath);
  end
  else if HasSource then
  begin
    { otherwise by time and size of the source }
    Mtime := ParseDosTime(Source.Date, Source.Time);
    StoredTime := Stored(8);
    StoredSize := Stored(12);
    { We don't use _bootstrap_external._validate_timestamp_pyc to allow for a
      more lenient timestamp check: dostime only stores even seconds, so be
      lenient. }
    if (Mtime <> 0) and ((Abs(StoredTime - Mtime) > 1) or
      (StoredSize <> Source.FileSize)) then
    begin
      VerboseMessage('bytecode is stale for ' + PythonReprStr(Fullname));
      Exit(nil);
    end;
  end;
  { the code begins behind 16 bytes of header }
  Result := UnmarshalCode(Copy(Data, 16, MaxInt), Pathname);
  if Result = nil then
    raise EPyTypeError.Create('compiled module ' + PythonReprStr(Pathname) +
      ' is not a code object');
end;

{ _get_module_code: Get the code object associated with the module specified
  by 'fullname'. }
function TZipImporter.ModuleCode(const Fullname: string;
  out IsPkg: Boolean; out ModPath: string): ICode;
var
  Path, FullPath, ImportError: string;
  HasError: Boolean;
  I: Integer;
  Entry: TZipTocEntry;
  Data: TByteArray;
  Source: RawByteString;
begin
  Path := ModulePath(Fullname);
  HasError := False;
  ImportError := '';
  { try each kind of file in turn }
  for I := 0 to High(SearchOrder) do
  begin
    FullPath := Path + SearchOrder[I].Suffix;
    VerboseMessage('trying ' + FArchive + PathSep + FullPath, 2);
    if not FFiles.TryGet(FullPath, Entry) then
      Continue;
    Data := ReadEntry(Entry);
    Result := nil;
    if SearchOrder[I].IsBytecode then
      try
        Result := Unmarshal(Entry.Path, FullPath, Fullname, Data);
      except
        { remember the error; the source may still work }
        on E: EPyImportError do
        begin
          HasError := True;
          ImportError := E.Message;
        end;
      end
    else
    begin
      { _compile_source: Given a string buffer containing Python source code,
        compile it and return a code object. }
      Source := '';
      SetLength(Source, Length(Data));
      if Data <> nil then
        Move(Data[0], Source[1], Length(Data));
      { compile() wants line feeds only }
      Source := StringReplace(Source, #13#10, #10, [rfReplaceAll]);
      Source := StringReplace(Source, #13, #10, [rfReplaceAll]);
      Result := CompileSource(ToBytes(Source), Entry.Path);
    end;
    if Result = nil then
      { bad magic number or non-matching mtime in byte code, try next }
      Continue;
    IsPkg := SearchOrder[I].IsPackage;
    ModPath := Entry.Path;
    Exit;
  end;
  { a file was there, but it could not be used }
  if HasError then
    raise ZipError('module load failed: ' + ImportError, Fullname, '');
  raise ZipError('can''t find module ' + PythonReprStr(Fullname), Fullname,
    '');
end;

function TZipImporter.GetCode(const Fullname: string): ICode;
var
  IsPkg: Boolean;
  ModPath: string;
begin
  Result := ModuleCode(Fullname, IsPkg, ModPath);
end;

{ get_data: a path in the archive, with or without the archive's path }
function TZipImporter.GetData(const Path: string): TByteArray;
var
  Key: string;
  Entry: TZipTocEntry;
begin
  Key := Path;
  {$IFDEF WINDOWS}
  Key := StringReplace(Key, '/', PathSep, [rfReplaceAll]);
  {$ENDIF}
  if Copy(Key, 1, Length(FArchive) + 1) = FArchive + PathSep then
    Delete(Key, 1, Length(FArchive) + 1);
  if not FFiles.TryGet(Key, Entry) then
    raise EPyOSError.CreateFile(0, '', PythonReprStr(Key));
  Result := ReadEntry(Entry);
end;

{ Return a string matching __file__ for the named module }
function TZipImporter.GetFilename(const Fullname: string): string;
var
  IsPkg: Boolean;
  ModPath: string;
begin
  { Deciding the filename requires working out where the code would come from
    if the module was actually loaded }
  ModuleCode(Fullname, IsPkg, ModPath);
  Result := ModPath;
end;

{ False when there is only byte code }
function TZipImporter.GetSource(const Fullname: string;
  out Source: string): Boolean;
var
  IsPkg: Boolean;
  Path: string;
  Entry: TZipTocEntry;
begin
  Source := '';
  if not ModuleInfo(Fullname, IsPkg) then
    raise ZipError('can''t find module ' + PythonReprStr(Fullname),
      Fullname, '');
  Path := ModulePath(Fullname);
  if IsPkg then
    Path := ImportPathJoin([Path, '__init__.py'])
  else
    Path := Path + '.py';
  { we have the module, but no source }
  Result := FFiles.TryGet(Path, Entry);
  if Result then
    Source := CodecDecodeBytes(ReadEntry(Entry), 'utf-8', 'strict');
end;

function TZipImporter.IsPackage(const Fullname: string): Boolean;
begin
  if not ModuleInfo(Fullname, Result) then
    raise ZipError('can''t find module ' + PythonReprStr(Fullname),
      Fullname, '');
end;

{ load_module: the old way, still there for old callers }
function TZipImporter.LoadModule(const Fullname: string): IModule;
var
  Code: ICode;
  IsPkg: Boolean;
  ModPath: string;
begin
  DefaultWarnings.Warn('zipimport.zipimporter.load_module() is deprecated ' +
    'and slated for removal in Python 3.12; use exec_module() instead',
    EDeprecationWarning, '<frozen zipimport>', 1, 'zipimport');
  Code := ModuleCode(Fullname, IsPkg, ModPath);
  { a module that is loaded again stays the same object }
  Result := SysModules.Get(Fullname);
  if Result = nil then
  begin
    Result := TModule.Create(Fullname);
    SysModules.SetItem(Fullname, Result);
  end;
  Result.SetAttr('__loader__', ModuleObj(ILoader(Self)));
  try
    if IsPkg then
      { add __path__ to the module *before* the code gets executed }
      Result.SetAttr('__path__', ModuleList([ImportPathJoin([FArchive,
        ModulePath(Fullname)])]));
    FixUpModule(Result, Fullname, ModPath);
    ExecuteCode(Code, Result);
  { a module that failed must not stay in the list }
  except
    SysModules.Pop(Fullname);
    raise;
  end;
  { the code may have put another module in its place }
  if not SysModules.TryGet(Fullname, Result) then
    raise EPyImportError.Create('Loaded module ' + PythonReprStr(Fullname) +
      ' not found in sys.modules');
  VerboseMessage('import ' + Fullname + ' # loaded from Zip ' + ModPath);
end;

{ read the directory again, for the archive may have changed }
procedure TZipImporter.InvalidateCaches;
begin
  try
    FFiles := ReadDirectory(FArchive);
    SetCached(FArchive, FFiles);
  except
    { the archive is gone or damaged: it has no files then }
    on EZipImportError do
    begin
      SetCached(FArchive, nil);
      FFiles := TZipDirectory.Create;
    end;
  end;
end;

function TZipImporter.TypeName: string;
begin
  Result := 'zipimporter';
end;

function TZipImporter.Repr: string;
begin
  Result := '<zipimporter object "' + FArchive + PathSep + FPrefix + '">';
end;

{ the path hook: an importer, or an error when Path is no archive }
function TZipImporterHook.Hook(const Path: string): IPathEntryFinder;
begin
  Result := TZipImporter.Create(Path);
end;

initialization
  InitCriticalSection(CacheGuard);
  { from now on archives in the search path work }
  AddStandardPathHook(TZipImporterHook.Create);

finalization
  Cache := nil;
  DoneCriticalSection(CacheGuard);

end.
