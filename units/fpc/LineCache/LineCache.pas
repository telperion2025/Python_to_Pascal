unit LineCache;

{ LineCache - Free Pascal port of Python's linecache module.

  Translated from CPython 3.12 Lib/linecache.py, with detect_encoding() of
  Lib/tokenize.py, which finds the encoding of a source file.

  Adaptations:
  - A loader is a function that LazyCache registers with a name, instead of
    the __loader__ in the globals of a module.
  - SearchPath is the module search path sys.path. At the start it has the
    current directory alone.
  - Lines are UTF-8, whatever the encoding of the file.
  - A lock protects the cache, as the interpreter's lock does in Python. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors;

type
  { the source of the module Name, or False if there is none }
  TSourceLoader = function(const Name: string; out Source: string): Boolean;

var
  { where a relative filename is looked for }
  SearchPath: TStringArray;

{ a line, with its end; '' if there is no such file or line }
function GetLine(const FileName: string; LineNo: Integer): string;
function GetLines(const FileName: string): TStringArray;
{ clears the cache entirely }
procedure ClearCache;
{ discards entries that are out of date. (This is not checked upon each
  call!) }
procedure CheckCache;
procedure CheckCache(const FileName: string);
{ updates an entry and gives its lines, or nil if something is wrong }
function UpdateCache(const FileName: string): TStringArray;
{ registers a loader for the file, which is asked only when the lines are
  needed. True if a lazy load is registered in the cache. }
function LazyCache(const FileName, Name: string; Loader: TSourceLoader):
  Boolean;
{ whether the file is in the cache }
function IsCached(const FileName: string): Boolean;

{ tokenize.detect_encoding() for the start of a file: from its byte order
  mark or the encoding cookie of the first two lines. Raises
  ESourceEncoding, a SyntaxError in Python. }
type
  ESourceEncoding = class(EPyError)
    function PyName: string; override;
  end;

function DetectEncoding(const Data: RawByteString;
  const FileName: string = ''): string;

implementation

uses
  {$IFDEF UNIX} BaseUnix, {$ENDIF} {$IFDEF WINDOWS} Windows, {$ENDIF}
  Codecs, Encodings, PyIO, StringX, Re, Warnings;

type
  TEntry = class
    { a lazy entry has only these two }
    { nil once the text has been read }
    Loader: TSourceLoader;
    Name: string;
    Size, MTime: Int64;           { MTime is -1 for a loader's text }
    Lines: TStringArray;
    FullName: string;
  end;

var
  Cache: TStringList;
  Lock: TRTLCriticalSection;

function ESourceEncoding.PyName: string;
begin
  Result := 'SyntaxError';
end;

{ size and modification time; False if there is no such file }
function Stat(const FileName: string; out Size, MTime: Int64): Boolean;
{$IFDEF UNIX}
var
  S: BaseUnix.TStat;
begin
  Size := 0;
  MTime := 0;
  Result := (Pos(#0, FileName) = 0) and
    { on Linux a name with #0 would end too early }
    (FpStat(RawByteString(FileName), S) = 0);
  if Result then
  begin
    { in nanoseconds, as whole seconds are too coarse }
    Size := S.st_size;
    MTime := Int64(S.st_mtime) * 1000000000 +
      Int64(S.{$IFDEF DARWIN}st_mtimensec{$ELSE}st_mtime_nsec{$ENDIF});
  end;
end;
{$ELSE}
var
  D: TWin32FileAttributeData;
begin
  Size := 0;
  MTime := 0;
  Result := (Pos(#0, FileName) = 0) and GetFileAttributesExW(
    { the wide call takes all letters }
    PWideChar(UTF8Decode(FileName)), GetFileExInfoStandard, @D);
  if Result then
  begin
    { two halves of 32 bits each }
    Size := (Int64(D.nFileSizeHigh) shl 32) or D.nFileSizeLow;
    { in steps of 100 nanoseconds; only compared, never shown }
    MTime := (Int64(D.ftLastWriteTime.dwHighDateTime) shl 32) or
      D.ftLastWriteTime.dwLowDateTime;
  end;
end;
{$ENDIF}

procedure DropEntry(I: Integer);
begin
  Cache.Objects[I].Free;
  Cache.Delete(I);
end;

procedure Store(const FileName: string; Entry: TEntry);
var
  I: Integer;
begin
  { a name is in the list only once }
  if Cache.Find(FileName, I) then
    DropEntry(I);
  Cache.AddObject(FileName, Entry);
end;

{ ---- the encoding ---- }

{ imitates get_normal_name in tokenizer.c }
function NormalName(const Encoding: string): string;
var
  E: string;
begin
  { only care about the first 12 characters }
  E := StringReplace(LowerCase(Copy(Encoding, 1, 12)), '_', '-',
    [rfReplaceAll]);
  { utf-8-unix and the like are the same as utf-8 }
  if (E = 'utf-8') or (Pos('utf-8-', E) = 1) then
    Exit('utf-8');
  if (E = 'latin-1') or (E = 'iso-8859-1') or (E = 'iso-latin-1') or
    (Pos('latin-1-', E) = 1) or (Pos('iso-8859-1-', E) = 1) or
    (Pos('iso-latin-1-', E) = 1) then
    Exit('iso-8859-1');
  { other names stay as they are }
  Result := Encoding;
end;

function DetectEncoding(const Data: RawByteString; const FileName: string):
  string;
var
  Rest, First, Second: RawByteString;
  Bom: Boolean;

  function TakeLine: RawByteString;
  var
    P: Integer;
  begin
    P := Pos(#10, Rest);
    { the last line may have no line end }
    if P = 0 then
      P := Length(Rest);
    Result := Copy(Rest, 1, P);
    Rest := Copy(Rest, P + 1, MaxInt);
  end;

  procedure Fail(const Msg, Middle, After: string);
  begin
    if FileName = '' then
      raise ESourceEncoding.Create(Msg + After);
    raise ESourceEncoding.Create(Msg + Middle + PythonReprStr(FileName) +
      After);
  end;

  { '' without a cookie }
  function FindCookie(const Line: RawByteString): string;
  var
    M: TReMatch;
    Bytes: TByteArray;
  begin
    { Decode as UTF-8. Either the line is an encoding declaration, in which
      case it should be pure ASCII, or it must be UTF-8 per default
      encoding. }
    Bytes := BytesOf(Line);
    try
      CodecDecodeBytes(Bytes, 'utf-8', 'strict');
    except
      on E: Exception do
        Fail('invalid or missing encoding declaration', ' for ', '');
    end;
    Result := '';
    { the comment may stand after blanks, nothing else }
    M := ReMatch('^[ \t\f]*#.*?coding[:=][ \t]*([-\w.]+)', Line, RE_ASCII);
    if M = nil then
      Exit;
    Result := NormalName(M.Group(1));
    M.Free;
    try
      LookupCodec(Result);
    except
      on E: Exception do
        { this behaviour mimics the Python interpreter }
        Fail('unknown encoding', ' for ', ': ' + Result);
    end;
    { the mark at the start already says UTF-8, so both must agree }
    if Bom then
    begin
      if Result <> 'utf-8' then
        Fail('encoding problem', ' for ', ': utf-8');
      { this codec drops the mark }
      Result := Result + '-sig';
    end;
  end;

  { a line with nothing but blanks and a comment }
  function IsBlank(const Line: RawByteString): Boolean;
  var
    I: Integer;
  begin
    I := 1;
    while (I <= Length(Line)) and (Line[I] in [' ', #9, #12]) do
      Inc(I);
    Result := (I > Length(Line)) or (Line[I] in ['#', #13, #10]);
  end;

begin
  Rest := Data;
  { the mark of UTF-8 at the start of a file }
  Bom := Copy(Rest, 1, 3) = #$EF#$BB#$BF;
  if Bom then
    Delete(Rest, 1, 3);
  First := TakeLine;
  Result := '';
  if First <> '' then
    Result := FindCookie(First);
  { the second line counts only when the first has no code }
  if (Result = '') and (First <> '') and IsBlank(First) then
  begin
    Second := TakeLine;
    if Second <> '' then
      Result := FindCookie(Second);
  end;
  if Result = '' then
    if Bom then
      Result := 'utf-8-sig'
    else
      Result := 'utf-8';
end;

{ ---- the cache ---- }

procedure ClearCache;
begin
  EnterCriticalSection(Lock);
  try
    { from the end, so that nothing has to move }
    while Cache.Count > 0 do
      DropEntry(Cache.Count - 1);
  finally
    LeaveCriticalSection(Lock);
  end;
end;

function IsCached(const FileName: string): Boolean;
var
  I: Integer;
begin
  EnterCriticalSection(Lock);
  Result := Cache.Find(FileName, I);
  LeaveCriticalSection(Lock);
end;

function GetLine(const FileName: string; LineNo: Integer): string;
var
  Lines: TStringArray;
begin
  Lines := GetLines(FileName);
  { no error for a wrong number, as in Python }
  if (LineNo >= 1) and (LineNo <= Length(Lines)) then
    Result := Lines[LineNo - 1]
  else
    Result := '';
end;

function GetLines(const FileName: string): TStringArray;
var
  I: Integer;
begin
  EnterCriticalSection(Lock);
  try
    { the text is there already }
    if Cache.Find(FileName, I) and
      { a lazy entry has no lines yet, so it is loaded below }
      (TEntry(Cache.Objects[I]).Loader = nil) then
      Exit(TEntry(Cache.Objects[I]).Lines);
    Result := UpdateCache(FileName);
  finally
    LeaveCriticalSection(Lock);
  end;
end;

procedure CheckCache(const FileName: string);
var
  I: Integer;
  Entry: TEntry;
  Size, MTime: Int64;
begin
  EnterCriticalSection(Lock);
  try
    { it is not in the cache, so it cannot be old }
    if not Cache.Find(FileName, I) then
      Exit;
    Entry := TEntry(Cache.Objects[I]);
    { lazy cache entry, leave it lazy; no-op for files loaded via a
      loader }
    if (Entry.Loader <> nil) or (Entry.MTime = -1) then
      Exit;
    { the file is gone or was changed }
    if not Stat(Entry.FullName, Size, MTime) or (Size <> Entry.Size) or
      (MTime <> Entry.MTime) then
      DropEntry(I);
  finally
    LeaveCriticalSection(Lock);
  end;
end;

procedure CheckCache;
var
  Names: TStringArray;
  I: Integer;
begin
  { take the names first, as the list gets shorter while checking }
  Names := nil;
  EnterCriticalSection(Lock);
  try
    SetLength(Names, Cache.Count);
    for I := 0 to High(Names) do
      Names[I] := Cache[I];
  finally
    LeaveCriticalSection(Lock);
  end;
  for I := 0 to High(Names) do
    CheckCache(Names[I]);
end;

{ names like '<stdin>' are no files }
function IsFileName(const FileName: string): Boolean;
begin
  Result := (FileName <> '') and not ((FileName[1] = '<') and
    (FileName[Length(FileName)] = '>'));
end;

function IsAbsolute(const FileName: string): Boolean;
begin
  { the caller has made sure that the name is not empty }
  Result := FileName[1] in AllowDirectorySeparators;
  {$IFDEF WINDOWS}
  Result := Result or (Copy(FileName, 2, 1) = ':');
  {$ENDIF}
end;

{ str.splitlines() and a line feed after each line }
function SplitLines(const S: string): TStringArray;
var
  I, Start, Len: Integer;
begin
  Result := nil;
  Start := 1;
  I := 1;
  while I <= Length(S) do
  begin
    Len := 0;
    case S[I] of
      #13:
        if Copy(S, I + 1, 1) = #10 then
          Len := 2
        else
          Len := 1;
      #10..#12, #28..#30: Len := 1;
      #$C2:
        { U+0085, the next line sign }
        if Copy(S, I, 2) = #$C2#$85 then
          Len := 2;
      #$E2:
        { U+2028 and U+2029, line and paragraph separator }
        if (Copy(S, I, 3) = #$E2#$80#$A8) or (Copy(S, I, 3) = #$E2#$80#$A9)
        then
          Len := 3;
    end;
    { no line end here }
    if Len = 0 then
    begin
      Inc(I);
      Continue;
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(S, Start, I - Start) + #10;
    Inc(I, Len);
    Start := I;
  end;
  { the last line gets a line end too }
  if Start <= Length(S) then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(S, Start, MaxInt) + #10;
  end;
end;

{ tokenize.open() and readlines(); False on any error }
function ReadSource(const FullName: string; out Lines: TStringArray):
  Boolean;
var
  Raw: TBinaryIOBase;
  Text: TTextIOWrapper;
  Head: RawByteString;
  Line: string;
  N: Integer;
begin
  Lines := nil;
  Result := False;
  Raw := nil;
  Text := nil;
  try
    try
      Raw := OpenBinary(FullName, 'rb');
      { the first two lines are enough to find the encoding }
      Head := BytesToRaw(Raw.ReadLine);
      Head := Head + BytesToRaw(Raw.ReadLine);
      { read the same lines again, as text }
      Raw.Seek(0);
      Text := TTextIOWrapper.Create(Raw, DetectEncoding(Head, FullName));
      { which owns it now }
      Raw := nil;
      N := 0;
      Line := Text.ReadLine;
      while Line <> '' do
      begin
        { grow in big steps }
        if N = Length(Lines) then
          SetLength(Lines, 2 * N + 64);
        Lines[N] := Line;
        Inc(N);
        Line := Text.ReadLine;
      end;
      SetLength(Lines, N);
      Result := True;
    except
      on E: Exception do
        Lines := nil;
    end;
  finally
    Text.Free;
    Raw.Free;
  end;
  { the last line may lack its line end }
  if Result and (Lines <> nil) and
    (Lines[High(Lines)][Length(Lines[High(Lines)])] <> #10) then
    Lines[High(Lines)] := Lines[High(Lines)] + #10;
end;

function UpdateCache(const FileName: string): TStringArray;
var
  I: Integer;
  Entry: TEntry;
  FullName, Dir, Data: string;
  Size, MTime: Int64;
  Found: Boolean;
begin
  Result := nil;
  EnterCriticalSection(Lock);
  try
    { an old text is thrown away, but a lazy entry is still needed }
    if Cache.Find(FileName, I) and (TEntry(Cache.Objects[I]).Loader = nil)
    then
      DropEntry(I);
    if not IsFileName(FileName) then
      Exit;
    FullName := FileName;
    { no file with this name as it stands }
    if not Stat(FullName, Size, MTime) then
    begin
      { Realise a lazy loader based lookup if there is one }
      if Cache.Find(FileName, I) then
      begin
        Entry := TEntry(Cache.Objects[I]);
        Found := False;
        try
          Found := Entry.Loader(Entry.Name, Data);
        except
          on E: EPyError do
            if (E is EPyImportError) or (E is EPyOSError) then
              { a mark that is no text: go on with the search path }
              Data := #0
            else
              raise;
        end;
        if Found then
        begin
          { from now on it is a normal entry }
          Entry.Loader := nil;
          Entry.Size := Length(Data);
          { the loader has no time, so the entry never gets old }
          Entry.MTime := -1;
          Entry.Lines := SplitLines(Data);
          Entry.FullName := FullName;
          Exit(Entry.Lines);
        end;
        if Data <> #0 then
          { no luck, the loader cannot find the source for this module }
          Exit;
      end;
      { Try looking through the module search path, which is only useful
        when handling a relative filename. }
      if IsAbsolute(FileName) then
        Exit;
      Found := False;
      for Dir in SearchPath do
      begin
        FullName := FileName;
        if Dir <> '' then
          { an empty entry stands for the current folder }
          FullName := IncludeTrailingPathDelimiter(Dir) + FileName;
        Found := Stat(FullName, Size, MTime);
        if Found then
          Break;
      end;
      if not Found then
        Exit;
    end;
    { an unreadable file is not stored }
    if not ReadSource(FullName, Result) then
      Exit;
    Entry := TEntry.Create;
    Entry.Size := Size;
    Entry.MTime := MTime;
    Entry.Lines := Result;
    Entry.FullName := FullName;
    Store(FileName, Entry);
  finally
    LeaveCriticalSection(Lock);
  end;
end;

function LazyCache(const FileName, Name: string; Loader: TSourceLoader):
  Boolean;
var
  I: Integer;
  Entry: TEntry;
begin
  EnterCriticalSection(Lock);
  try
    { an entry with its text needs no loader }
    if Cache.Find(FileName, I) then
      Exit(TEntry(Cache.Objects[I]).Loader <> nil);
    Result := IsFileName(FileName) and (Name <> '') and (Loader <> nil);
    if not Result then
      Exit;
    Entry := TEntry.Create;
    Entry.Loader := Loader;
    Entry.Name := Name;
    Store(FileName, Entry);
  finally
    LeaveCriticalSection(Lock);
  end;
end;

{ the lock can be taken again by the same thread }
initialization
  InitCriticalSection(Lock);
  Cache := TStringList.Create;
  Cache.CaseSensitive := True;
  Cache.UseLocale := False;
  Cache.Sorted := True;
  { one empty entry: the current folder }
  SetLength(SearchPath, 1);
  { the lines that a warning shows }
  Warnings.GetLineHook := @GetLine;

finalization
  Warnings.GetLineHook := nil;
  ClearCache;
  Cache.Free;
  DoneCriticalSection(Lock);
end.
