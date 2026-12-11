unit Mimetypes;

{ Mimetypes - Pascal port of Python's mimetypes module.
  Ported from CPython 3.12 Lib/mimetypes.py: the built-in
  suffix/encoding/type tables are the CPython 3.12 tables
  (order preserved, which guess_extension depends on), and
  guess_type/guess_all_extensions/guess_extension/add_type/
  read_mime_types/init transliterate the CPython logic
  (suffix_map rewriting, case-sensitive encoding suffixes,
  case-insensitive type suffixes, strict vs non-strict
  (common) types, append-only inverse lists in add_type).

  Deviations and Pascal adaptations (documented):
  - CPython None results are '' (empty string); GuessType
    returns True when a type was found.
  - Windows registry reading is not implemented (POSIX
    knownfiles only, as on CPython non-Windows).
  - urlparse is reduced to scheme/authority/query/fragment
    stripping (no params splitting); splitdrive is the
    POSIX no-op, matching CPython on POSIX platforms.
  - ReadMimeTypesFile returns a TMimeTypes instance (the
    caller owns it) instead of CPython's dict return;
    Pascal-ergonomic addition GuessTypeOnly returns just
    the type string. Module-level state mirrors CPython's
    global database, including reading knownfiles on init.
  - MimeTypes constructor does not trigger global init()
    (no observable effect in CPython beyond the global). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EMimetypesError = class(Exception);

  TStrArrArray = array of TStringArray;

  TMimeTypes = class
  private
    FSuffixExt: TStringArray;
    FSuffixTo: TStringArray;
    FEncExt: TStringArray;
    FEncName: TStringArray;
    FStrictExt: TStringArray;
    FStrictType: TStringArray;
    FStrictInvType: TStringArray;
    FStrictInvExts: TStrArrArray;
    FCommonExt: TStringArray;
    FCommonType: TStringArray;
    FCommonInvType: TStringArray;
    FCommonInvExts: TStrArrArray;
    function FindInMap(const Exts, Types: TStringArray;
      const Ext: string; out Typ: string): Boolean;
    function MapLookup(const Exts, Types: TStringArray;
      const Ext: string): string;
    procedure MapSet(var Exts, Types: TStringArray;
      const Ext, Typ: string);
    procedure InvAppend(var InvTypes: TStringArray;
      var InvExts: TStrArrArray;
      const Typ, Ext: string);
    function InvLookup(const InvTypes: TStringArray;
      const InvExts: TStrArrArray;
      const Typ: string): TStringArray;
  public
    constructor Create;
    procedure AddType(const Typ, Ext: string;
      Strict: Boolean = True);
    function GuessType(const Url: string; Strict: Boolean;
      out MimeType, Encoding: string): Boolean;
    function GuessAllExtensions(const Typ: string;
      Strict: Boolean): TStringArray;
    function GuessExtension(const Typ: string;
      Strict: Boolean): string;
    procedure ReadLines(const Lines: TStringArray;
      Strict: Boolean = True);
    procedure ReadFile(const FileName: string;
      Strict: Boolean = True);
  end;

{ Module-level database, mirroring CPython's global _db. }
procedure MimetypesInit;
procedure MimetypesInit(const Files: TStringArray);
function MimetypesGuessType(const Url: string;
  Strict: Boolean; out MimeType, Encoding: string): Boolean;
function GuessTypeOnly(const Url: string): string;
function MimetypesGuessExtension(const Typ: string;
  Strict: Boolean): string;
function MimetypesGuessAllExtensions(const Typ: string;
  Strict: Boolean): TStringArray;
procedure MimetypesAddType(const Typ, Ext: string;
  Strict: Boolean = True);
function ReadMimeTypesFile(const FileName: string):
  TMimeTypes;

implementation

{ TABLES_START }
const
  cSuffixExt: array[0..5] of string = (
    '.svgz',
    '.tgz',
    '.taz',
    '.tz',
    '.tbz2',
    '.txz'
  );
  cSuffixTo: array[0..5] of string = (
    '.svg.gz',
    '.tar.gz',
    '.tar.gz',
    '.tar.gz',
    '.tar.bz2',
    '.tar.xz'
  );
  cEncExt: array[0..4] of string = (
    '.gz',
    '.Z',
    '.bz2',
    '.xz',
    '.br'
  );
  cEncName: array[0..4] of string = (
    'gzip',
    'compress',
    'bzip2',
    'xz',
    'br'
  );
  cStrictExt: array[0..151] of string = (
    '.js',
    '.mjs',
    '.json',
    '.webmanifest',
    '.doc',
    '.dot',
    '.wiz',
    '.nq',
    '.nt',
    '.bin',
    '.a',
    '.dll',
    '.exe',
    '.o',
    '.obj',
    '.so',
    '.oda',
    '.pdf',
    '.p7c',
    '.ps',
    '.ai',
    '.eps',
    '.trig',
    '.m3u',
    '.m3u8',
    '.xls',
    '.xlb',
    '.ppt',
    '.pot',
    '.ppa',
    '.pps',
    '.pwz',
    '.wasm',
    '.bcpio',
    '.cpio',
    '.csh',
    '.dvi',
    '.gtar',
    '.hdf',
    '.h5',
    '.latex',
    '.mif',
    '.cdf',
    '.nc',
    '.p12',
    '.pfx',
    '.ram',
    '.pyc',
    '.pyo',
    '.sh',
    '.shar',
    '.swf',
    '.sv4cpio',
    '.sv4crc',
    '.tar',
    '.tcl',
    '.tex',
    '.texi',
    '.texinfo',
    '.roff',
    '.t',
    '.tr',
    '.man',
    '.me',
    '.ms',
    '.ustar',
    '.src',
    '.xsl',
    '.rdf',
    '.wsdl',
    '.xpdl',
    '.zip',
    '.3gp',
    '.3gpp',
    '.3g2',
    '.3gpp2',
    '.aac',
    '.adts',
    '.loas',
    '.ass',
    '.au',
    '.snd',
    '.mp3',
    '.mp2',
    '.opus',
    '.aif',
    '.aifc',
    '.aiff',
    '.ra',
    '.wav',
    '.avif',
    '.bmp',
    '.gif',
    '.ief',
    '.jpg',
    '.jpe',
    '.jpeg',
    '.heic',
    '.heif',
    '.png',
    '.svg',
    '.tiff',
    '.tif',
    '.ico',
    '.ras',
    '.pnm',
    '.pbm',
    '.pgm',
    '.ppm',
    '.rgb',
    '.xbm',
    '.xpm',
    '.xwd',
    '.eml',
    '.mht',
    '.mhtml',
    '.nws',
    '.css',
    '.csv',
    '.html',
    '.htm',
    '.md',
    '.markdown',
    '.n3',
    '.txt',
    '.bat',
    '.c',
    '.h',
    '.ksh',
    '.pl',
    '.srt',
    '.rtx',
    '.tsv',
    '.vtt',
    '.py',
    '.rst',
    '.etx',
    '.sgm',
    '.sgml',
    '.vcf',
    '.xml',
    '.mp4',
    '.mpeg',
    '.m1v',
    '.mpa',
    '.mpe',
    '.mpg',
    '.mov',
    '.qt',
    '.webm',
    '.avi',
    '.movie'
  );
  cStrictType: array[0..151] of string = (
    'text/javascript',
    'text/javascript',
    'application/json',
    'application/manifest+json',
    'application/msword',
    'application/msword',
    'application/msword',
    'application/n-quads',
    'application/n-triples',
    'application/octet-stream',
    'application/octet-stream',
    'application/octet-stream',
    'application/octet-stream',
    'application/octet-stream',
    'application/octet-stream',
    'application/octet-stream',
    'application/oda',
    'application/pdf',
    'application/pkcs7-mime',
    'application/postscript',
    'application/postscript',
    'application/postscript',
    'application/trig',
    'application/vnd.apple.mpegurl',
    'application/vnd.apple.mpegurl',
    'application/vnd.ms-excel',
    'application/vnd.ms-excel',
    'application/vnd.ms-powerpoint',
    'application/vnd.ms-powerpoint',
    'application/vnd.ms-powerpoint',
    'application/vnd.ms-powerpoint',
    'application/vnd.ms-powerpoint',
    'application/wasm',
    'application/x-bcpio',
    'application/x-cpio',
    'application/x-csh',
    'application/x-dvi',
    'application/x-gtar',
    'application/x-hdf',
    'application/x-hdf5',
    'application/x-latex',
    'application/x-mif',
    'application/x-netcdf',
    'application/x-netcdf',
    'application/x-pkcs12',
    'application/x-pkcs12',
    'application/x-pn-realaudio',
    'application/x-python-code',
    'application/x-python-code',
    'application/x-sh',
    'application/x-shar',
    'application/x-shockwave-flash',
    'application/x-sv4cpio',
    'application/x-sv4crc',
    'application/x-tar',
    'application/x-tcl',
    'application/x-tex',
    'application/x-texinfo',
    'application/x-texinfo',
    'application/x-troff',
    'application/x-troff',
    'application/x-troff',
    'application/x-troff-man',
    'application/x-troff-me',
    'application/x-troff-ms',
    'application/x-ustar',
    'application/x-wais-source',
    'application/xml',
    'application/xml',
    'application/xml',
    'application/xml',
    'application/zip',
    'audio/3gpp',
    'audio/3gpp',
    'audio/3gpp2',
    'audio/3gpp2',
    'audio/aac',
    'audio/aac',
    'audio/aac',
    'audio/aac',
    'audio/basic',
    'audio/basic',
    'audio/mpeg',
    'audio/mpeg',
    'audio/opus',
    'audio/x-aiff',
    'audio/x-aiff',
    'audio/x-aiff',
    'audio/x-pn-realaudio',
    'audio/x-wav',
    'image/avif',
    'image/bmp',
    'image/gif',
    'image/ief',
    'image/jpeg',
    'image/jpeg',
    'image/jpeg',
    'image/heic',
    'image/heif',
    'image/png',
    'image/svg+xml',
    'image/tiff',
    'image/tiff',
    'image/vnd.microsoft.icon',
    'image/x-cmu-raster',
    'image/x-portable-anymap',
    'image/x-portable-bitmap',
    'image/x-portable-graymap',
    'image/x-portable-pixmap',
    'image/x-rgb',
    'image/x-xbitmap',
    'image/x-xpixmap',
    'image/x-xwindowdump',
    'message/rfc822',
    'message/rfc822',
    'message/rfc822',
    'message/rfc822',
    'text/css',
    'text/csv',
    'text/html',
    'text/html',
    'text/markdown',
    'text/markdown',
    'text/n3',
    'text/plain',
    'text/plain',
    'text/plain',
    'text/plain',
    'text/plain',
    'text/plain',
    'text/plain',
    'text/richtext',
    'text/tab-separated-values',
    'text/vtt',
    'text/x-python',
    'text/x-rst',
    'text/x-setext',
    'text/x-sgml',
    'text/x-sgml',
    'text/x-vcard',
    'text/xml',
    'video/mp4',
    'video/mpeg',
    'video/mpeg',
    'video/mpeg',
    'video/mpeg',
    'video/mpeg',
    'video/quicktime',
    'video/quicktime',
    'video/webm',
    'video/x-msvideo',
    'video/x-sgi-movie'
  );
  cCommonExt: array[0..8] of string = (
    '.rtf',
    '.midi',
    '.mid',
    '.jpg',
    '.pict',
    '.pct',
    '.pic',
    '.webp',
    '.xul'
  );
  cCommonType: array[0..8] of string = (
    'application/rtf',
    'audio/midi',
    'audio/midi',
    'image/jpg',
    'image/pict',
    'image/pict',
    'image/pict',
    'image/webp',
    'text/xul'
  );
{ TABLES_END }

const
  KnownFiles: array[0..8] of string = (
    '/etc/mime.types',
    '/etc/httpd/mime.types',
    '/etc/httpd/conf/mime.types',
    '/etc/apache/mime.types',
    '/etc/apache2/mime.types',
    '/usr/local/etc/httpd/conf/mime.types',
    '/usr/local/lib/netscape/mime.types',
    '/usr/local/etc/httpd/conf/mime.types',
    '/usr/local/etc/mime.types');

{ ---- helpers ---- }

function LowerStr(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Char(Ord(Result[I]) + 32);
end;

procedure PosixSplitext(const P: string;
  out Base, Ext: string);
var
  SepIndex, DotIndex, I: Integer;
  Prefix: string;
  AllDots: Boolean;
begin
  SepIndex := 0;
  for I := Length(P) downto 1 do
    if P[I] = '/' then
    begin
      SepIndex := I;
      Break;
    end;
  DotIndex := 0;
  for I := Length(P) downto 1 do
    if P[I] = '.' then
    begin
      DotIndex := I;
      Break;
    end;
  if DotIndex > SepIndex then
  begin
    Prefix := Copy(P, SepIndex + 1, DotIndex - SepIndex - 1);
    AllDots := True;
    for I := 1 to Length(Prefix) do
      if Prefix[I] <> '.' then
        AllDots := False;
    if AllDots then
    begin
      Base := P;
      Ext := '';
      Exit;
    end;
    Base := Copy(P, 1, DotIndex - 1);
    Ext := Copy(P, DotIndex, Length(P) - DotIndex + 1);
  end
  else
  begin
    Base := P;
    Ext := '';
  end;
end;

function SplitWords(const Line: string): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  I := 1;
  while I <= Length(Line) do
  begin
    while (I <= Length(Line)) and
      ((Line[I] = ' ') or (Line[I] = #9) or (Line[I] = #10) or
       (Line[I] = #13)) do
      Inc(I);
    if I > Length(Line) then
      Break;
    Start := I;
    while (I <= Length(Line)) and (Line[I] <> ' ') and
      (Line[I] <> #9) and (Line[I] <> #10) and
      (Line[I] <> #13) do
      Inc(I);
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(Line, Start, I - Start);
  end;
end;

{ Minimal urlparse path extraction: scheme detection like
  urllib (alpha then alnum/+/-/. up to ':'), authority and
  query/fragment stripping. Returns scheme (lowercased, ''
  when none) and the path component. }
procedure UrlPathOnly(const Url: string;
  out Scheme, Path: string);
var
  I, Colon: Integer;
  Rest: string;
begin
  Scheme := '';
  Path := Url;
  Colon := 0;
  if (Length(Url) >= 2) and
    (((Url[1] >= 'A') and (Url[1] <= 'Z')) or
     ((Url[1] >= 'a') and (Url[1] <= 'z'))) then
  begin
    I := 2;
    while I <= Length(Url) do
    begin
      if Url[I] = ':' then
      begin
        Colon := I;
        Break;
      end;
      if not (((Url[I] >= 'A') and (Url[I] <= 'Z')) or
        ((Url[I] >= 'a') and (Url[I] <= 'z')) or
        ((Url[I] >= '0') and (Url[I] <= '9')) or
        (Url[I] = '+') or (Url[I] = '-') or (Url[I] = '.')) then
        Break;
      Inc(I);
    end;
  end;
  if Colon > 0 then
  begin
    Scheme := LowerStr(Copy(Url, 1, Colon - 1));
    Rest := Copy(Url, Colon + 1, Length(Url) - Colon);
    if Copy(Rest, 1, 2) = '//' then
    begin
      I := 3;
      while (I <= Length(Rest)) and (Rest[I] <> '/') and
        (Rest[I] <> '?') and (Rest[I] <> '#') do
        Inc(I);
      if I <= Length(Rest) then
        Path := Copy(Rest, I, Length(Rest) - I + 1)
      else
        Path := '';
    end
    else
      Path := Rest;
  end;
  { strip query/fragment }
  for I := 1 to Length(Path) do
    if (Path[I] = '?') or (Path[I] = '#') then
    begin
      Path := Copy(Path, 1, I - 1);
      Break;
    end;
end;

function PosInArray(const Arr: TStringArray;
  const S: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(Arr) do
    if Arr[I] = S then
      Exit(I);
end;

{ ---- TMimeTypes ---- }

constructor TMimeTypes.Create;
var
  I: Integer;
begin
  inherited Create;
  FSuffixExt := nil;
  FSuffixTo := nil;
  for I := 0 to High(cSuffixExt) do
  begin
    SetLength(FSuffixExt, Length(FSuffixExt) + 1);
    SetLength(FSuffixTo, Length(FSuffixTo) + 1);
    FSuffixExt[High(FSuffixExt)] := cSuffixExt[I];
    FSuffixTo[High(FSuffixTo)] := cSuffixTo[I];
  end;
  FEncExt := nil;
  FEncName := nil;
  for I := 0 to High(cEncExt) do
  begin
    SetLength(FEncExt, Length(FEncExt) + 1);
    SetLength(FEncName, Length(FEncName) + 1);
    FEncExt[High(FEncExt)] := cEncExt[I];
    FEncName[High(FEncName)] := cEncName[I];
  end;
  FStrictExt := nil;
  FStrictType := nil;
  FStrictInvType := nil;
  FStrictInvExts := nil;
  FCommonExt := nil;
  FCommonType := nil;
  FCommonInvType := nil;
  FCommonInvExts := nil;
  for I := 0 to High(cStrictExt) do
    AddType(cStrictType[I], cStrictExt[I], True);
  for I := 0 to High(cCommonExt) do
    AddType(cCommonType[I], cCommonExt[I], False);
end;

function TMimeTypes.FindInMap(const Exts, Types: TStringArray;
  const Ext: string; out Typ: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  Typ := '';
  for I := 0 to High(Exts) do
    if Exts[I] = Ext then
    begin
      Typ := Types[I];
      Exit(True);
    end;
end;

function TMimeTypes.MapLookup(const Exts,
  Types: TStringArray; const Ext: string): string;
begin
  if not FindInMap(Exts, Types, Ext, Result) then
    Result := '';
end;

procedure TMimeTypes.MapSet(var Exts, Types: TStringArray;
  const Ext, Typ: string);
var
  I: Integer;
begin
  for I := 0 to High(Exts) do
    if Exts[I] = Ext then
    begin
      Types[I] := Typ;
      Exit;
    end;
  SetLength(Exts, Length(Exts) + 1);
  SetLength(Types, Length(Types) + 1);
  Exts[High(Exts)] := Ext;
  Types[High(Types)] := Typ;
end;

procedure TMimeTypes.InvAppend(var InvTypes: TStringArray;
  var InvExts: TStrArrArray;
  const Typ, Ext: string);
var
  I: Integer;
begin
  for I := 0 to High(InvTypes) do
    if InvTypes[I] = Typ then
    begin
      if PosInArray(InvExts[I], Ext) < 0 then
      begin
        SetLength(InvExts[I], Length(InvExts[I]) + 1);
        InvExts[I][High(InvExts[I])] := Ext;
      end;
      Exit;
    end;
  SetLength(InvTypes, Length(InvTypes) + 1);
  SetLength(InvExts, Length(InvExts) + 1);
  InvTypes[High(InvTypes)] := Typ;
  SetLength(InvExts[High(InvExts)], 1);
  InvExts[High(InvExts)][0] := Ext;
end;

function TMimeTypes.InvLookup(const InvTypes: TStringArray;
  const InvExts: TStrArrArray;
  const Typ: string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(InvTypes) do
    if InvTypes[I] = Typ then
      Exit(InvExts[I]);
end;

procedure TMimeTypes.AddType(const Typ, Ext: string;
  Strict: Boolean);
begin
  if Typ = '' then
    Exit;
  if Strict then
  begin
    MapSet(FStrictExt, FStrictType, Ext, Typ);
    InvAppend(FStrictInvType, FStrictInvExts, Typ, Ext);
  end
  else
  begin
    MapSet(FCommonExt, FCommonType, Ext, Typ);
    InvAppend(FCommonInvType, FCommonInvExts, Typ, Ext);
  end;
end;

function TMimeTypes.GuessType(const Url: string;
  Strict: Boolean; out MimeType, Encoding: string): Boolean;
var
  Scheme, Path, Base, Ext, LowerExt, Typ, NewBase,
    TmpStr: string;
  SuffixIdx: Integer;
  Semi, Comma: Integer;
begin
  MimeType := '';
  Encoding := '';
  UrlPathOnly(Url, Scheme, Path);
  if (Length(Scheme) <= 1) then
  begin
    Scheme := '';
    Path := Url;
    { POSIX splitdrive is a no-op; but a query/fragment in a
      bare path has no special meaning to splitext, CPython
      only strips components for real URLs -> restore full }
  end;
  if Scheme = 'data' then
  begin
    Comma := Pos(',', Path);
    if Comma = 0 then
      Exit(False);
    Semi := Pos(';', Copy(Path, 1, Comma - 1));
    if Semi > 0 then
      Typ := Copy(Path, 1, Semi - 1)
    else
      Typ := Copy(Path, 1, Comma - 1);
    if (Pos('=', Typ) > 0) or (Pos('/', Typ) = 0) then
      Typ := 'text/plain';
    MimeType := Typ;
    Exit(True);
  end;
  PosixSplitext(Path, Base, Ext);
  while True do
  begin
    LowerExt := LowerStr(Ext);
    SuffixIdx := PosInArray(FSuffixExt, LowerExt);
    if SuffixIdx < 0 then
      Break;
    TmpStr := Base + FSuffixTo[SuffixIdx];
    PosixSplitext(TmpStr, Base, Ext);
  end;
  if FindInMap(FEncExt, FEncName, Ext, Typ) then
  begin
    Encoding := Typ;
    PosixSplitext(Base, NewBase, Ext);
    Base := NewBase;
  end;
  Ext := LowerStr(Ext);
  if FindInMap(FStrictExt, FStrictType, Ext, Typ) then
  begin
    MimeType := Typ;
    Exit(True);
  end;
  if Strict then
    Exit(False);
  if FindInMap(FCommonExt, FCommonType, Ext, Typ) then
  begin
    MimeType := Typ;
    Exit(True);
  end;
  Result := False;
end;

function TMimeTypes.GuessAllExtensions(const Typ: string;
  Strict: Boolean): TStringArray;
var
  LT: string;
  I, J: Integer;
  Found: Boolean;
begin
  LT := LowerStr(Typ);
  Result := InvLookup(FStrictInvType, FStrictInvExts, LT);
  if Result <> nil then
    Result := Copy(Result);
  if not Strict then
  begin
    for I := 0 to High(FCommonInvType) do
      if FCommonInvType[I] = LT then
        for J := 0 to High(FCommonInvExts[I]) do
        begin
          Found := False;
          if Result <> nil then
            Found := PosInArray(Result,
              FCommonInvExts[I][J]) >= 0;
          if not Found then
          begin
            SetLength(Result, Length(Result) + 1);
            Result[High(Result)] := FCommonInvExts[I][J];
          end;
        end;
  end;
end;

function TMimeTypes.GuessExtension(const Typ: string;
  Strict: Boolean): string;
var
  All: TStringArray;
begin
  All := GuessAllExtensions(Typ, Strict);
  if Length(All) = 0 then
    Result := ''
  else
    Result := All[0];
end;

procedure TMimeTypes.ReadLines(const Lines: TStringArray;
  Strict: Boolean);
var
  I, J: Integer;
  Words: TStringArray;
begin
  for I := 0 to High(Lines) do
  begin
    Words := SplitWords(Lines[I]);
    for J := 0 to High(Words) do
      if (Length(Words[J]) > 0) and (Words[J][1] = '#') then
      begin
        SetLength(Words, J);
        Break;
      end;
    if Length(Words) = 0 then
      Continue;
    for J := 1 to High(Words) do
      AddType(Words[0], '.' + Words[J], Strict);
  end;
end;

procedure TMimeTypes.ReadFile(const FileName: string;
  Strict: Boolean);
var
  SL: TStringList;
  Lines: TStringArray;
  I: Integer;
begin
  SL := TStringList.Create;
  try
    try
      SL.LoadFromFile(FileName);
    except
      on E: Exception do
        raise EMimetypesError.Create(Format(
          'cannot read mime types file %s: %s',
          [FileName, E.Message]));
    end;
    SetLength(Lines, SL.Count);
    for I := 0 to SL.Count - 1 do
      Lines[I] := SL.Strings[I];
    ReadLines(Lines, Strict);
  finally
    SL.Free;
  end;
end;

{ ---- module level ---- }

var
  GDb: TMimeTypes = nil;

procedure EnsureDb;
begin
  if GDb = nil then
    MimetypesInit;
end;

procedure InitWithFiles(const Files: TStringArray;
  IncludeKnown: Boolean);
var
  I: Integer;
begin
  if GDb <> nil then
    FreeAndNil(GDb);
  GDb := TMimeTypes.Create;
  if IncludeKnown then
    for I := 0 to High(KnownFiles) do
      if FileExists(KnownFiles[I]) then
        GDb.ReadFile(KnownFiles[I], True);
  for I := 0 to High(Files) do
    if FileExists(Files[I]) then
      GDb.ReadFile(Files[I], True);
end;

procedure MimetypesInit;
begin
  InitWithFiles(nil, True);
end;

procedure MimetypesInit(const Files: TStringArray);
begin
  { CPython init(files): knownfiles + files }
  InitWithFiles(Files, True);
end;

function MimetypesGuessType(const Url: string;
  Strict: Boolean; out MimeType, Encoding: string): Boolean;
begin
  EnsureDb;
  Result := GDb.GuessType(Url, Strict, MimeType, Encoding);
end;

function GuessTypeOnly(const Url: string): string;
var
  Enc: string;
begin
  if not MimetypesGuessType(Url, True, Result, Enc) then
    Result := '';
end;

function MimetypesGuessExtension(const Typ: string;
  Strict: Boolean): string;
begin
  EnsureDb;
  Result := GDb.GuessExtension(Typ, Strict);
end;

function MimetypesGuessAllExtensions(const Typ: string;
  Strict: Boolean): TStringArray;
begin
  EnsureDb;
  Result := GDb.GuessAllExtensions(Typ, Strict);
end;

procedure MimetypesAddType(const Typ, Ext: string;
  Strict: Boolean);
begin
  EnsureDb;
  GDb.AddType(Typ, Ext, Strict);
end;

function ReadMimeTypesFile(const FileName: string): TMimeTypes;
begin
  if not FileExists(FileName) then
    Exit(nil);
  Result := TMimeTypes.Create;
  Result.ReadFile(FileName, True);
end;

end.
