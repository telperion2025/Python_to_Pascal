unit ZipFileX;

{ ZipFileX - Free Pascal port of Python's zipfile module
  (subset).

  Translated from CPython 3.12 Lib/zipfile/__init__.py (v3.12.13):
  ZipInfo (FileHeader, _encodeFilenameFlags, _decodeExtra incl.
  zip64 and Unicode Path 0x7075 fields, from_file, is_dir, repr),
  _EndRecData/_EndRecData64 (comment search, prepended data,
  zip64 records), _strip_extra, _ZipDecrypter (traditional PKWARE
  encryption), the LZMA method wrappers, _check_compression,
  _get_compressor/_get_decompressor, _SharedFile, ZipExtFile
  (buffered read/read1/peek/readline/seek/tell with CRC checking),
  _ZipWriteFile, and ZipFile (modes r/w/x/a, _RealGetContents,
  namelist/infolist/printdir/testzip/getinfo/setpassword/comment,
  read/open for reading and writing, extract/extractall with
  _sanitize_windows_name, _writecheck, write/writestr/mkdir, close
  and _write_end_record with zip64 end records).

  Names are PascalCase of the CPython names. Python arguments that
  take a name or a ZipInfo are split into two methods (Open and
  OpenInfo, Extract and ExtractInfo, WriteStr and WriteStrInfo,
  MkDir and MkDirInfo). CPython exceptions map to EZipError
  subclasses named after them (EBadZipFile, ELargeZipFile,
  EZipValueError, EZipRuntimeError, EZipNotImplementedError,
  EZipKeyError, EZipOSError, EZipEOFError); zlib.error is EZipZlibError
  and lzma.LZMAError surfaces as ELzmaError from the Lzma unit.
  Error messages are CPython's exception args[0].

  Adaptations (documented in NOTICE):
    - Bytes (data, comments, extra fields, passwords) are
      RawByteString strings or TByteArray; file names are UTF-8.
      Names in archives without the UTF-8 flag are decoded with
      metadata_encoding (default cp437) through the Codecs and
      Encodings units.
    - The file object is a TStream (CreateStream) or a path
      (Create). A stream that raises or answers with a negative
      number when it is asked to seek is written like Python's
      unseekable files, with the sizes behind the data.
    - ZIP_BZIP2 needs libbz2 (Bz2X unit) and ZIP_LZMA liblzma (Lzma
      unit). Without the library the error is that of a CPython build
      without the module ("Compression requires the (missing) bz2
      module"). The OSError of bad bzip2 data is EZipOSError.
    - The warnings (duplicate names, too-long comments, overlapped
      entries, empty Unicode path field) go to the Warnings unit,
      without the place of the caller.
    - The ZipFile owns every TZipInfo in its file list, including
      ones passed to WriteStrInfo/OpenWriteInfo/MkDirInfo, and
      frees them in its destructor. TZipExtFile/TZipWriteFile
      objects must be freed before their ZipFile.
    - zipfile.Path is in the ZipPath unit. The command line "python -m
      zipfile" is ZipFileMain, or ZipFileCommand, which gives the texts.
    - PyZipFile is in the unit PyZipFileX. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EZipError = class(Exception);
  EBadZipFile = class(EZipError);
  ELargeZipFile = class(EZipError);
  EZipValueError = class(EZipError);
  EZipRuntimeError = class(EZipError);
  EZipNotImplementedError = class(EZipError);
  EZipKeyError = class(EZipError);
  EZipOSError = class(EZipError);
  EZipEOFError = class(EZipError);
  EZipZlibError = class(EZipError);
  EZipAttributeError = class(EZipError);

const
  ZIP64_LIMIT = (Int64(1) shl 31) - 1;
  ZIP_FILECOUNT_LIMIT = (1 shl 16) - 1;
  ZIP_MAX_COMMENT = (1 shl 16) - 1;

  ZIP_STORED = 0;
  ZIP_DEFLATED = 8;
  ZIP_BZIP2 = 12;
  ZIP_LZMA = 14;

  DEFAULT_VERSION = 20;
  ZIP64_VERSION = 45;
  BZIP2_VERSION = 46;
  LZMA_VERSION = 63;
  MAX_EXTRACT_VERSION = 63;

  { compresslevel=None }
  ZIP_LEVEL_NONE = Low(Integer);
  { FileHeader(zip64=None) }
  ZIP64_AUTO = -1;

type
  TZipInfo = class
  private
    FCRC: UInt32;
    FHasCRC: Boolean;
    function GetCRC: UInt32;
    procedure SetCRC(Value: UInt32);
  public
    OrigFilename: string;
    Filename: string;
    Year, Month, Day, Hour, Minute, Second: Integer;
    CompressType: Integer;
    CompressLevel: Integer;     { _compresslevel }
    Comment: string;            { bytes }
    Extra: string;              { bytes }
    CreateSystem: Integer;
    CreateVersion: Integer;
    ExtractVersion: Integer;
    Reserved: Integer;
    FlagBits: Integer;
    Volume: Integer;
    InternalAttr: Integer;
    ExternalAttr: UInt32;
    HeaderOffset: Int64;
    CompressSize: Int64;
    FileSize: Int64;
    RawTime: Integer;           { _raw_time }
    EndOffset: Int64;           { _end_offset; -1 = None }
    constructor Create(const AFilename: string = 'NoName');
    constructor CreateDT(const AFilename: string;
      AYear, AMonth, ADay, AHour, AMinute, ASecond: Integer);
    { ZipInfo.from_file; ArcName '' means None }
    class function FromFile(const AFilename: string;
      const ArcName: string = '';
      StrictTimestamps: Boolean = True): TZipInfo;
    function Repr: string;
    function FileHeader(Zip64: Integer = ZIP64_AUTO): string;
    procedure EncodeFilenameFlags(out Name: string;
      out Flags: Integer);
    procedure DecodeExtra(FilenameCrc: UInt32);
    function IsDir: Boolean;
    function DateTimeArray: TIntArray;
    { hasattr(zinfo, 'CRC'): a new ZipInfo has no CRC until ZipFile sets
      one; reading CRC before that raises EZipAttributeError }
    function HasCRC: Boolean;
    property CRC: UInt32 read GetCRC write SetCRC;
  end;

  TZipInfoArray = array of TZipInfo;

  TZipFile = class;

  { _ZipDecrypter }
  TZipDecrypter = class
  private
    FKey0, FKey1, FKey2: UInt32;
    procedure UpdateKeys(C: Byte);
  public
    constructor Create(const Pwd: string);
    function Decrypt(const Data: string): string;
  end;

  { compressor objects returned by _get_compressor }
  TZipCompressor = class
  public
    function Compress(const Data: string): string; virtual; abstract;
    function Flush: string; virtual; abstract;
  end;

  { decompressor objects returned by _get_decompressor }
  TZipDecompressor = class
  public
    Eof: Boolean;
    function Decompress(const Data: string;
      MaxLength: Int64): string; virtual; abstract;
    function UnconsumedTail: string; virtual;
    function FlushOut: string; virtual;
  end;

  { _SharedFile }
  TZipSharedFile = class
  private
    FZip: TZipFile;
    FPos: Int64;
  public
    constructor Create(AZip: TZipFile; APos: Int64);
    function Tell: Int64;
    function Seek(Offset: Int64; Whence: Integer = 0): Int64;
    function Read(N: Int64 = -1): string;
    procedure Close;
  end;

  { ZipExtFile }
  TZipExtFile = class
  private
    FFileObj: TZipSharedFile;
    FPwd: string;
    FCloseFileObj: Boolean;
    FCompressType: Integer;
    FCompressLeft: Int64;
    FLeft: Int64;
    FDecompressor: TZipDecompressor;
    FEof: Boolean;
    FReadBuffer: string;
    FOffset: Int64;
    FMode: string;
    FName: string;
    FExpectedCrc: Int64;        { -1 = None }
    FRunningCrc: UInt32;
    FSeekable: Boolean;
    FOrigCompressStart: Int64;
    FOrigCompressSize: Int64;
    FOrigFileSize: Int64;
    FOrigStartCrc: UInt32;
    FOrigCrc: Int64;
    FDecrypter: TZipDecrypter;
    FClosed: Boolean;
    FConstructed: Boolean;
    function InitDecrypter: Integer;
    procedure UpdateCrc(const NewData: string);
    function Read1Internal(N: Int64): string;
    function Read2(N: Int64): string;
  public
    const
      MAX_N = 1 shl 30;   { 1 << 31 - 1 in Python is 1 << 30 }
      MIN_READ_SIZE = 4096;
      MAX_SEEK_READ = 1 shl 24;
    constructor Create(AFileObj: TZipSharedFile; const AMode: string;
      AInfo: TZipInfo; const APwd: string; ACloseFileObj: Boolean);
    destructor Destroy; override;
    function Repr: string;
    function ReadLine(Limit: Int64 = -1): string;
    function Peek(N: Int64 = 1): string;
    function Readable: Boolean;
    function Read(N: Int64 = -1): string;
    function Read1(N: Int64): string;
    procedure Close;
    function Seekable: Boolean;
    function Seek(Offset: Int64; Whence: Integer = 0): Int64;
    function Tell: Int64;
    property Name: string read FName;
    property Mode: string read FMode;
    property Closed: Boolean read FClosed;
  end;

  { _ZipWriteFile }
  TZipWriteFile = class
  private
    FZInfo: TZipInfo;
    FZip64: Boolean;
    FZipFile: TZipFile;
    FCompressor: TZipCompressor;
    FFileSize: Int64;
    FCompressSize: Int64;
    FCrc: UInt32;
    FClosed: Boolean;
  public
    constructor Create(AZipFile: TZipFile; AZInfo: TZipInfo;
      AZip64: Boolean);
    destructor Destroy; override;
    function Writable: Boolean;
    function Write(const Data: string): Int64;
    procedure Close;
    property Closed: Boolean read FClosed;
  end;

  TZipNameSlot = record
    Key: string;
    Info: TZipInfo;
    Used: Boolean;
  end;

  TZipFile = class
  private
    FFp: TStream;               { self.fp; nil once closed }
    FTellable: TStream;         { _Tellable around it, or nil }
    FRealFp: TStream;           { the file object readers keep using }
    FOwnStream: Boolean;
    FFilePassed: Boolean;
    FFilename: string;
    FMode: Char;
    FCompression: Integer;
    FCompressLevel: Integer;
    FAllowZip64: Boolean;
    FDidModify: Boolean;
    FFileList: TZipInfoArray;
    FFileCount: Integer;
    FNameSlots: array of TZipNameSlot;
    FNameUsed: Integer;
    FPwd: string;
    FComment: string;
    FStrictTimestamps: Boolean;
    FMetadataEncoding: string;
    FStartDir: Int64;
    FFileRefCnt: Integer;
    FSeekable: Boolean;
    FWriting: Boolean;
    procedure Init(Mode: Char; Compression: Integer;
      AllowZip64: Boolean; CompressLevel: Integer;
      StrictTimestamps: Boolean; const MetadataEncoding: string);
    procedure Start;
    procedure NameMapPut(const Key: string; Info: TZipInfo);
    procedure AddToList(Info: TZipInfo);
    procedure RealGetContents;
    function OpenToWrite(ZInfo: TZipInfo;
      ForceZip64: Boolean): TZipWriteFile;
    function ExtractMember(Member: TZipInfo; const TargetPath: string;
      const Pwd: string): string;
    function FindName(const Name: string): TZipInfo;
    procedure WriteCheck(ZInfo: TZipInfo);
    procedure WriteEndRecord;
    procedure FpClose;
    function GetClosed: Boolean;
    procedure SetComment(const AComment: string);
  public
    { ZipFile(file, mode, compression, allowZip64, compresslevel,
      strict_timestamps=, metadata_encoding=) over a path }
    constructor Create(const AFile: string; Mode: Char = 'r';
      Compression: Integer = ZIP_STORED; AllowZip64: Boolean = True;
      CompressLevel: Integer = ZIP_LEVEL_NONE;
      StrictTimestamps: Boolean = True;
      const MetadataEncoding: string = '');
    { the same over a file-like TStream (not freed) }
    constructor CreateStream(AStream: TStream; Mode: Char = 'r';
      Compression: Integer = ZIP_STORED; AllowZip64: Boolean = True;
      CompressLevel: Integer = ZIP_LEVEL_NONE;
      StrictTimestamps: Boolean = True;
      const MetadataEncoding: string = '');
    { earlier ZipFileX entry points }
    constructor CreateFromFile(const AFilename: string;
      Mode: Char = 'r'; Compression: Integer = ZIP_STORED);
    constructor CreateFromStream(AStream: TStream;
      Mode: Char = 'r'; Compression: Integer = ZIP_STORED);
    constructor CreateFromBytes(const Data: TByteArray);
    destructor Destroy; override;

    function Repr: string;
    procedure NameList(out Names: TStringArray);
    procedure InfoList(out Infos: TZipInfoArray);
    function Count: Integer;
    { True when Info is in the file list (and so owned by the ZipFile);
      a Pascal addition for callers that build TZipInfo objects }
    function Owns(Info: TZipInfo): Boolean;
    function PrintDir: string;
    function TestZip: string;   { '' = None }
    function GetInfo(const Name: string): TZipInfo;
    procedure SetPassword(const Pwd: string);
    function Read(const Name: string;
      const Pwd: string = ''): TByteArray;
    function ReadInfo(Info: TZipInfo;
      const Pwd: string = ''): TByteArray;
    function ReadBytes(const Name: string): TByteArray;
    function ReadBytesInfo(const Info: TZipInfo): TByteArray;
    function Open(const Name: string;
      const Pwd: string = ''): TZipExtFile;
    function OpenInfo(ZInfo: TZipInfo; const Pwd: string = '';
      const NameRepr: string = ''): TZipExtFile;
    function OpenWrite(const Name: string;
      ForceZip64: Boolean = False): TZipWriteFile;
    function OpenWriteInfo(ZInfo: TZipInfo;
      ForceZip64: Boolean = False): TZipWriteFile;
    { Path '' means os.getcwd() }
    function Extract(const Member: string; const Path: string = '';
      const Pwd: string = ''): string;
    function ExtractInfo(Member: TZipInfo; const Path: string = '';
      const Pwd: string = ''): string;
    procedure ExtractAll(const Path: string = '';
      const Pwd: string = '');
    procedure ExtractAllMembers(const Members: array of string;
      const Path: string = ''; const Pwd: string = '');
    class function SanitizeWindowsName(const ArcName: string;
      PathSep: Char): string;
    procedure Write(const AFilename: string; const ArcName: string = '';
      CompressType: Integer = -1;
      CompressLevel: Integer = ZIP_LEVEL_NONE);
    procedure WriteFile(const RealPath: string;
      const ArcName: string = '');
    procedure WriteStr(const ArcName: string; const Data: TByteArray;
      CompressType: Integer = -1;
      CompressLevel: Integer = ZIP_LEVEL_NONE);
    procedure WriteStrInfo(ZInfo: TZipInfo; const Data: TByteArray;
      CompressType: Integer = -1;
      CompressLevel: Integer = ZIP_LEVEL_NONE);
    procedure MkDir(const DirectoryName: string; Mode: Integer = 511);
    procedure MkDirInfo(ZInfo: TZipInfo);
    procedure Close;

    property Closed: Boolean read GetClosed;
    property Comment: string read FComment write SetComment;
    property ArchiveComment: string read FComment write SetComment;
    property Mode: Char read FMode;
    { can be set, as in Python: ZipPath and Repr show it }
    property Filename: string read FFilename write FFilename;
    property Compression: Integer read FCompression write FCompression;
    property CompressLevel: Integer read FCompressLevel
      write FCompressLevel;
    property Level: Integer read FCompressLevel write FCompressLevel;
    property StartDir: Int64 read FStartDir;
  end;

function IsZipFile(const AFilename: string): Boolean;
function IsZipFileStream(AStream: TStream): Boolean;
procedure CheckCompression(Compression: Integer);
function GetCompressor(CompressType: Integer;
  CompressLevel: Integer = ZIP_LEVEL_NONE): TZipCompressor;
function GetDecompressor(CompressType: Integer): TZipDecompressor;
function StripExtra(const Extra: string;
  const XIds: array of Integer): string;
function SanitizeFilename(const AFilename: string): string;

{ main(), the command line: Text is what it writes to standard output, up to
  an exception too, and ErrorText what goes to standard error. The result is
  the exit status. EArgParseHelp for -h, EArgumentError for a mistake in
  Args; the errors of the archive are raised, as in Python. }
function ZipFileCommand(const Args: array of string; var Text: string;
  out ErrorText: string): Integer;
{ main() itself; it ends the program after an error }
procedure ZipFileMain;

implementation

uses
  Math, ZlibCore, DateUtils, Codecs, Encodings, Lzma, Bz2X, PyErrors, OsPath,
  Stat, ArgParse, StringX, Warnings
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

const
  { struct sizes }
  sizeEndCentDir = 22;
  sizeCentralDir = 46;
  sizeFileHeader = 30;
  sizeEndCentDir64Locator = 20;
  sizeEndCentDir64 = 56;

  { the four bytes at the start of each kind of record }
  stringEndArchive = 'PK'#5#6;
  stringCentralDir = 'PK'#1#2;
  stringFileHeader = 'PK'#3#4;
  stringEndArchive64Locator = 'PK'#6#7;
  stringEndArchive64 = 'PK'#6#6;

  { the bits of the flags in a header }
  _MASK_ENCRYPTED = 1 shl 0;
  _MASK_COMPRESS_OPTION_1 = 1 shl 1;
  _MASK_USE_DATA_DESCRIPTOR = 1 shl 3;
  _MASK_COMPRESSED_PATCH = 1 shl 5;
  _MASK_STRONG_ENCRYPTION = 1 shl 6;
  _MASK_UTF_FILENAME = 1 shl 11;

  { the mark in front of a data descriptor }
  _DD_SIGNATURE = $08074b50;

{ warnings.warn(Msg) }
procedure WarnUser(const Msg: string);
begin
  Warnings.Warn(Msg, Warnings.EUserWarning);
end;

{ ---- byte helpers ---- }

{ numbers as bytes, the lowest byte first }
function P8(V: Integer): string;
begin
  Result := Chr(V and $FF);
end;

function P16(V: Int64): string;
begin
  Result := Chr(V and $FF) + Chr((V shr 8) and $FF);
end;

function P32(V: Int64): string;
begin
  Result := Chr(V and $FF) + Chr((V shr 8) and $FF) +
    Chr((V shr 16) and $FF) + Chr((V shr 24) and $FF);
end;

function P64(V: Int64): string;
begin
  Result := P32(V and $FFFFFFFF) + P32((V shr 32) and $FFFFFFFF);
end;

{ little-endian unsigned reads, 1-based position }
function U16(const S: string; P: Integer): Integer;
begin
  Result := Ord(S[P]) or (Ord(S[P + 1]) shl 8);
end;

{ four bytes, and eight; a string counts from 1 }
function U32(const S: string; P: Integer): Int64;
begin
  Result := Int64(Ord(S[P])) or (Int64(Ord(S[P + 1])) shl 8) or
    (Int64(Ord(S[P + 2])) shl 16) or (Int64(Ord(S[P + 3])) shl 24);
end;

function U64(const S: string; P: Integer): QWord;
begin
  Result := QWord(U32(S, P)) or (QWord(U32(S, P + 4)) shl 32);
end;

{ bytes and strings, which hold bytes too in this unit }
function BytesToStr(const B: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(B));
  if Length(B) > 0 then
    Move(B[0], Result[1], Length(B));
end;

function StrToBytes(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if Length(S) > 0 then
    Move(S[1], Result[0], Length(S));
end;

{ zlib.crc32(); Crc is the sum of the data before }
function Crc32Str(const S: string; Crc: UInt32 = 0): UInt32;
begin
  { a string without characters has no first one }
  if S = '' then
    Exit(Crc);
  Result := UInt32(ZlibCore.Crc32(Crc, PByte(@S[1]), Length(S)));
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

function Max64(A, B: Int64): Int64;
begin
  if A > B then Result := A else Result := B;
end;

function Min64(A, B: Int64): Int64;
begin
  if A < B then Result := A else Result := B;
end;

{ one character of a UTF-8 text; I moves on behind it }
{ ---- repr helpers ---- }

function Utf8CodePoint(const S: string; var I: Integer): Integer;
var
  C, N, K: Integer;
begin
  C := Ord(S[I]);
  { ASCII: one byte }
  if C < $80 then
  begin
    Inc(I);
    Exit(C);
  end;
  { the first byte tells how many follow and holds the upper bits }
  if (C and $E0) = $C0 then
  begin
    N := 1;
    Result := C and $1F;
  end
  else if (C and $F0) = $E0 then
  begin
    N := 2;
    Result := C and $0F;
  end
  else if (C and $F8) = $F0 then
  begin
    N := 3;
    Result := C and $07;
  end
  else
  begin
    Inc(I);
    Exit($DC00 + C);   { surrogateescape-style stand-in }
  end;
  { cut off at the end of the text }
  if I + N > Length(S) then
  begin
    Inc(I);
    Exit($DC00 + C);
  end;
  { six more bits from each of the others }
  for K := 1 to N do
    Result := (Result shl 6) or (Ord(S[I + K]) and $3F);
  Inc(I, N + 1);
end;

{ repr() of a str held as UTF-8 }
function PyStrRepr(const S: string): string;
var
  Quote: Char;
  I, Start, Cp: Integer;
  Body: string;
begin
  { single quotes, unless only the text itself has some }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Quote := '"'
  else
    Quote := '''';
  Body := '';
  I := 1;
  while I <= Length(S) do
  begin
    Start := I;
    Cp := Utf8CodePoint(S, I);
    if Cp = Ord(Quote) then
      Body := Body + '\' + Quote
    else if Cp = Ord('\') then
      Body := Body + '\\'
    else if Cp = 9 then
      Body := Body + '\t'
    else if Cp = 10 then
      Body := Body + '\n'
    else if Cp = 13 then
      Body := Body + '\r'
    { control characters have no form that can be seen }
    else if (Cp < 32) or ((Cp >= $7F) and (Cp <= $A0)) or (Cp = $AD) then
      Body := Body + '\x' + LowerCase(IntToHex(Cp, 2))
    { a byte that was no UTF-8 }
    else if (Cp >= $D800) and (Cp <= $DFFF) then
      Body := Body + '\u' + LowerCase(IntToHex(Cp, 4))
    else
      Body := Body + Copy(S, Start, I - Start);
  end;
  Result := Quote + Body + Quote;
end;

{ repr() of a bytes object }
function PyBytesRepr(const B: string): string;
var
  Quote: Char;
  I, C: Integer;
  Body: string;
begin
  if (Pos('''', B) > 0) and (Pos('"', B) = 0) then
    Quote := '"'
  else
    Quote := '''';
  Body := '';
  for I := 1 to Length(B) do
  begin
    C := Ord(B[I]);
    { a quote of the same kind and the backslash need a backslash }
    if C = Ord(Quote) then
      Body := Body + '\' + Quote
    else if C = Ord('\') then
      Body := Body + '\\'
    else if C = 9 then
      Body := Body + '\t'
    else if C = 10 then
      Body := Body + '\n'
    else if C = 13 then
      Body := Body + '\r'
    { bytes outside ASCII as numbers }
    else if (C < 32) or (C >= 127) then
      Body := Body + '\x' + LowerCase(IntToHex(C, 2))
    else
      Body := Body + Chr(C);
  end;
  Result := 'b' + Quote + Body + Quote;
end;

{ ---- host path library ---- }

{ the rules for paths of this system, made on first use }
var
  GHostPathLib: TPathLib = nil;

function HostPath: TPathLib;
begin
  if GHostPathLib = nil then
  begin
    {$IFDEF WINDOWS}
    GHostPathLib := NtPathLib;
    {$ELSE}
    GHostPathLib := PosixPathLib;
    {$ENDIF}
  end;
  Result := GHostPathLib;
end;

{ the text of an OSError, as Python prints it }
function OsErrorText(const Path: string; Code: Integer;
  const Text: string): string;
begin
  Result := Format('[Errno %d] %s: %s', [Code, Text, PyStrRepr(Path)]);
end;

{ ---- module functions ---- }

{ _strip_extra }
function StripExtra(const Extra: string;
  const XIds: array of Integer): string;
var
  Modified, Hit: Boolean;
  Buffer: string;
  Start, I, J, XId, XLen, K: Integer;
begin
  Modified := False;
  Buffer := '';
  { Start is where the part to keep begins; both count from 0 }
  Start := 0;
  I := 0;
  while I + 4 <= Length(Extra) do
  begin
    { each field has a number, a length and its data }
    XId := U16(Extra, I + 1);
    XLen := U16(Extra, I + 3);
    J := I + 4 + XLen;
    Hit := False;
    for K := 0 to High(XIds) do
      if XIds[K] = XId then
        Hit := True;
    { keep what is in front of this field }
    if Hit then
    begin
      if I <> Start then
        Buffer := Buffer + Copy(Extra, Start + 1, I - Start);
      Start := J;
      Modified := True;
    end;
    I := J;
  end;
  { nothing found, so nothing is copied }
  if not Modified then
    Exit(Extra);
  { what follows the last field that was dropped }
  if Start <> Length(Extra) then
    Buffer := Buffer + Copy(Extra, Start + 1, MaxInt);
  Result := Buffer;
end;

{ _sanitize_filename }
function SanitizeFilename(const AFilename: string): string;
var
  NullByte: Integer;
begin
  Result := AFilename;
  NullByte := Pos(#0, Result);
  { a zero byte ends the name; it could hide the real one }
  if NullByte > 0 then
    Result := Copy(Result, 1, NullByte - 1);
  {$IFDEF WINDOWS}
  { os.sep is '\' and os.altsep is '/' }
  Result := StringReplace(Result, '\', '/', [rfReplaceAll]);
  {$ENDIF}
end;

type
  { the record at the end of an archive; the numbers have room for ZIP64 }
  TEndRec = record
    Signature: string;
    DiskNumber: Int64;
    DiskStart: Int64;
    EntriesThisDisk: Int64;
    EntriesTotal: Int64;
    Size: Int64;
    Offset: Int64;
    CommentSize: Int64;
    Comment: string;
    Location: Int64;
  end;

{ read up to N bytes from the current position }
function StreamRead(S: TStream; N: Int64): string;
var
  Got: Integer;
begin
  Result := '';
  if N <= 0 then
    Exit;
  { not more than there is }
  if N > S.Size - S.Position then
    N := S.Size - S.Position;
  if N <= 0 then
    Exit;
  SetLength(Result, N);
  Got := S.Read(Result[1], N);
  SetLength(Result, Got);
end;

{ all or an exception }
procedure StreamWrite(S: TStream; const Data: string);
begin
  if Data <> '' then
    S.WriteBuffer(Data[1], Length(Data));
end;

{ io seek semantics for in-range targets }
procedure StreamSeek(S: TStream; Offset: Int64; Whence: Integer);
var
  Target: Int64;
begin
  case Whence of
    1: Target := S.Position + Offset;
    2: Target := S.Size + Offset;
  else
    Target := Offset;
  end;
  if Target < 0 then
    raise EZipOSError.Create('[Errno 22] Invalid argument');
  S.Position := Target;
end;

{ the parts of the record from their places }
procedure UnpackEndRec(const Data: string; out E: TEndRec);
begin
  E.Signature := Copy(Data, 1, 4);
  E.DiskNumber := U16(Data, 5);
  E.DiskStart := U16(Data, 7);
  E.EntriesThisDisk := U16(Data, 9);
  E.EntriesTotal := U16(Data, 11);
  E.Size := U32(Data, 13);
  E.Offset := U32(Data, 17);
  E.CommentSize := U16(Data, 21);
end;

{ _EndRecData64 }
procedure EndRecData64(FpIn: TStream; Offset: Int64; var EndRec: TEndRec);
var
  Data: string;
  DiskNo, Disks: Int64;
  RelOff: QWord;
  ExtraSz: Int64;
  Sz: QWord;
begin
  { the locator lies directly in front of the end record }
  Offset := Offset - sizeEndCentDir64Locator;
  if Offset < 0 then
    Exit;
  FpIn.Position := Offset;
  Data := StreamRead(FpIn, sizeEndCentDir64Locator);
  if Length(Data) <> sizeEndCentDir64Locator then
    raise EZipOSError.Create('Unknown I/O error');
  { no locator: this archive has no ZIP64 data }
  if Copy(Data, 1, 4) <> stringEndArchive64Locator then
    Exit;
  DiskNo := U32(Data, 5);
  RelOff := U64(Data, 9);
  Disks := U32(Data, 17);
  { parts of an archive on several floppy disks }
  if (DiskNo <> 0) or (Disks > 1) then
    raise EBadZipFile.Create(
      'zipfiles that span multiple disks are not supported');
  { the record lies in front of the locator, normally directly }
  Offset := Offset - sizeEndCentDir64;
  if (Offset < 0) or (RelOff > QWord(Offset)) then
    raise EBadZipFile.Create(
      'Corrupt zip64 end of central directory locator');
  FpIn.Position := Int64(RelOff);
  { bytes between the two, in a longer form of the record }
  ExtraSz := Offset - Int64(RelOff);
  Data := StreamRead(FpIn, sizeEndCentDir64);
  if Length(Data) <> sizeEndCentDir64 then
    raise EZipOSError.Create('Unknown I/O error');
  { not where the locator says, perhaps because something was put in front of
    the archive }
  if (not StartsWith(Data, stringEndArchive64)) and
    (Int64(RelOff) <> Offset) then
  begin
    FpIn.Position := Offset;
    ExtraSz := 0;
    Data := StreamRead(FpIn, sizeEndCentDir64);
    if Length(Data) <> sizeEndCentDir64 then
      raise EZipOSError.Create('Unknown I/O error');
  end;
  if not StartsWith(Data, stringEndArchive64) then
    raise EBadZipFile.Create(
      'Zip64 end of central directory record not found');
  { the record must agree with the places where it was found }
  Sz := U64(Data, 5);
  if (U64(Data, 49) + U64(Data, 41) <> RelOff) or
    (Int64(Sz) + 12 <> sizeEndCentDir64 + ExtraSz) then
    raise EBadZipFile.Create(
      'Corrupt zip64 end of central directory record');
  { its numbers replace the short ones }
  EndRec.Signature := Copy(Data, 1, 4);
  EndRec.DiskNumber := U32(Data, 17);
  EndRec.DiskStart := U32(Data, 21);
  EndRec.EntriesThisDisk := Int64(U64(Data, 25));
  EndRec.EntriesTotal := Int64(U64(Data, 33));
  EndRec.Size := Int64(U64(Data, 41));
  EndRec.Offset := Int64(U64(Data, 49));
  EndRec.Location := Offset - ExtraSz;
end;

{ _EndRecData: False when no end record is found }
function EndRecData(FpIn: TStream; out EndRec: TEndRec): Boolean;
var
  FileSize, MaxCommentStart: Int64;
  Data, RecData: string;
  Start, I: Integer;
begin
  Result := False;
  FileSize := FpIn.Size;
  if FileSize >= sizeEndCentDir then
  begin
    { the usual case: no comment, so the record is the last thing in the file
      }
    FpIn.Position := FileSize - sizeEndCentDir;
    Data := StreamRead(FpIn, sizeEndCentDir);
    if (Length(Data) = sizeEndCentDir) and
      (Copy(Data, 1, 4) = stringEndArchive) and
      (Copy(Data, 21, 2) = #0#0) then
    begin
      UnpackEndRec(Data, EndRec);
      EndRec.Comment := '';
      EndRec.Location := FileSize - sizeEndCentDir;
      EndRecData64(FpIn, FileSize - sizeEndCentDir, EndRec);
      Exit(True);
    end;
  end;
  { a comment may follow; look for the record from the end }
  MaxCommentStart := Max64(FileSize - ZIP_MAX_COMMENT - sizeEndCentDir, 0);
  FpIn.Position := MaxCommentStart;
  Data := StreamRead(FpIn, ZIP_MAX_COMMENT + sizeEndCentDir);
  { data.rfind(stringEndArchive) }
  Start := -1;
  for I := Length(Data) - 3 downto 1 do
    if (Data[I] = 'P') and (Data[I + 1] = 'K') and (Data[I + 2] = #5) and
      (Data[I + 3] = #6) then
    begin
      Start := I - 1;
      Break;
    end;
  if Start >= 0 then
  begin
    { cut off right after the mark }
    RecData := Copy(Data, Start + 1, sizeEndCentDir);
    if Length(RecData) <> sizeEndCentDir then
      Exit(False);
    UnpackEndRec(RecData, EndRec);
    EndRec.Comment := Copy(Data, Start + sizeEndCentDir + 1,
      EndRec.CommentSize);
    EndRec.Location := MaxCommentStart + Start;
    EndRecData64(FpIn, MaxCommentStart + Start, EndRec);
    Exit(True);
  end;
end;

{ is_zipfile() for a stream }
function IsZipFileStream(AStream: TStream): Boolean;
var
  E: TEndRec;
begin
  { _check_zipfile; is_zipfile also swallows BadZipFile }
  try
    Result := EndRecData(AStream, E);
  except
    on EZipOSError do
      Result := False;
    on EBadZipFile do
      Result := False;
  end;
end;

{ is_zipfile() for a file name; False when it cannot be read }
function IsZipFile(const AFilename: string): Boolean;
var
  FS: TFileStream;
begin
  Result := False;
  if not FileExists(AFilename) then
    Exit;
  { a file without the right to read it }
  try
    FS := TFileStream.Create(AFilename, fmOpenRead or fmShareDenyNone);
  except
    Exit(False);
  end;
  try
    Result := IsZipFileStream(FS);
  finally
    FS.Free;
  end;
end;

{ ---- ZipInfo ---- }

{ the oldest date that the format can hold }
constructor TZipInfo.Create(const AFilename: string);
begin
  CreateDT(AFilename, 1980, 1, 1, 0, 0, 0);
end;

{ a new entry with default values }
constructor TZipInfo.CreateDT(const AFilename: string;
  AYear, AMonth, ADay, AHour, AMinute, ASecond: Integer);
begin
  inherited Create;
  OrigFilename := AFilename;
  Filename := SanitizeFilename(AFilename);
  Year := AYear;
  Month := AMonth;
  Day := ADay;
  Hour := AHour;
  Minute := AMinute;
  Second := ASecond;
  if AYear < 1980 then
    raise EZipValueError.Create(
      'ZIP does not support timestamps before 1980');
  { the default: stored without compression }
  CompressType := ZIP_STORED;
  CompressLevel := ZIP_LEVEL_NONE;
  Comment := '';
  Extra := '';
  {$IFDEF WINDOWS}
  { the system that made it: 0 is DOS, 3 is Unix }
  CreateSystem := 0;
  {$ELSE}
  CreateSystem := 3;
  {$ENDIF}
  CreateVersion := DEFAULT_VERSION;
  ExtractVersion := DEFAULT_VERSION;
  Reserved := 0;
  FlagBits := 0;
  Volume := 0;
  InternalAttr := 0;
  ExternalAttr := 0;
  CompressSize := 0;
  FileSize := 0;
  { -1 stands for not known }
  EndOffset := -1;
  HeaderOffset := 0;
  FHasCRC := False;
  RawTime := 0;
end;

{ reading it before it was set is an error, as in Python }
function TZipInfo.GetCRC: UInt32;
begin
  if not FHasCRC then
    raise EZipAttributeError.Create(
      '''ZipInfo'' object has no attribute ''CRC''');
  Result := FCRC;
end;

procedure TZipInfo.SetCRC(Value: UInt32);
begin
  FCRC := Value;
  FHasCRC := True;
end;

function TZipInfo.HasCRC: Boolean;
begin
  Result := FHasCRC;
end;

{ the names of the methods in the format; False for an unknown number }
function CompressorName(T: Integer; out Name: string): Boolean;
begin
  Result := True;
  case T of
    0: Name := 'store';
    1: Name := 'shrink';
    2, 3, 4, 5: Name := 'reduce';
    6: Name := 'implode';
    7: Name := 'tokenize';
    8: Name := 'deflate';
    9: Name := 'deflate64';
    10: Name := 'implode';
    12: Name := 'bzip2';
    14: Name := 'lzma';
    18: Name := 'terse';
    19: Name := 'lz77';
    97: Name := 'wavpack';
    98: Name := 'ppmd';
  else
    Result := False;
  end;
end;

{ the name, or the number when there is none }
function CompressorNameOr(T: Integer): string;
begin
  if not CompressorName(T, Result) then
    Result := IntToStr(T);
end;

{ repr() }
function TZipInfo.Repr: string;
var
  Hi, Lo: UInt32;
  IsD: Boolean;
begin
  Result := '<ZipInfo filename=' + PyStrRepr(Filename);
  { only what differs from the normal values is shown }
  if CompressType <> ZIP_STORED then
    Result := Result + ' compress_type=' + CompressorNameOr(CompressType);
  { the upper half holds the mode of Unix, the lower one the DOS attributes }
  Hi := ExternalAttr shr 16;
  Lo := ExternalAttr and $FFFF;
  if Hi <> 0 then
    Result := Result + ' filemode=' + PyStrRepr(StatFileMode(Integer(Hi)));
  if Lo <> 0 then
    Result := Result + ' external_attr=0x' + LowerCase(IntToHex(Lo, 1));
  IsD := IsDir;
  if (not IsD) or (FileSize <> 0) then
    Result := Result + ' file_size=' + IntToStr(FileSize);
  if ((not IsD) or (CompressSize <> 0)) and
    ((CompressType <> ZIP_STORED) or (FileSize <> CompressSize)) then
    Result := Result + ' compress_size=' + IntToStr(CompressSize);
  Result := Result + '>';
end;

{ the header in front of the data of an entry }
function TZipInfo.FileHeader(Zip64: Integer): string;
var
  DosDate, DosTime: Integer;
  ACRC: UInt32;
  ACompressSize, AFileSize: Int64;
  AExtra, AName: string;
  MinVersion, AFlagBits: Integer;
  UseZip64: Boolean;
begin
  { DOS packs a date into 16 bits and a time into 16; seconds only in steps of
    2 }
  DosDate := ((Year - 1980) shl 9) or (Month shl 5) or Day;
  DosTime := (Hour shl 11) or (Minute shl 5) or (Second div 2);
  if (FlagBits and _MASK_USE_DATA_DESCRIPTOR) <> 0 then
  begin
    { the sizes are not known yet; they follow after the data }
    ACRC := 0;
    ACompressSize := 0;
    AFileSize := 0;
  end
  else
  begin
    ACRC := CRC;
    ACompressSize := CompressSize;
    AFileSize := FileSize;
  end;
  AExtra := Extra;
  MinVersion := 0;
  { only when a size needs it }
  if Zip64 = ZIP64_AUTO then
    UseZip64 := (AFileSize > ZIP64_LIMIT) or (ACompressSize > ZIP64_LIMIT)
  else
    UseZip64 := Zip64 <> 0;
  if UseZip64 then
  begin
    { the real sizes go into an extra field, and the short ones say so }
    AExtra := AExtra + P16(1) + P16(16) + P64(AFileSize) +
      P64(ACompressSize);
    AFileSize := $FFFFFFFF;
    ACompressSize := $FFFFFFFF;
    MinVersion := ZIP64_VERSION;
  end;
  { the version that a reader needs for this method }
  if CompressType = ZIP_BZIP2 then
    MinVersion := Max(BZIP2_VERSION, MinVersion)
  else if CompressType = ZIP_LZMA then
    MinVersion := Max(LZMA_VERSION, MinVersion);
  ExtractVersion := Max(MinVersion, ExtractVersion);
  CreateVersion := Max(MinVersion, CreateVersion);
  EncodeFilenameFlags(AName, AFlagBits);
  Result := stringFileHeader + P8(ExtractVersion) + P8(Reserved) +
    P16(AFlagBits) + P16(CompressType) + P16(DosTime) + P16(DosDate) +
    P32(ACRC) + P32(ACompressSize) + P32(AFileSize) +
    P16(Length(AName)) + P16(Length(AExtra)) + AName + AExtra;
end;

{ the name in ASCII, or in UTF-8 with the flag that says so }
procedure TZipInfo.EncodeFilenameFlags(out Name: string;
  out Flags: Integer);
var
  I: Integer;
begin
  Name := Filename;
  Flags := FlagBits;
  for I := 1 to Length(Filename) do
    if Ord(Filename[I]) >= $80 then
    begin
      Flags := FlagBits or _MASK_UTF_FILENAME;
      Exit;
    end;
end;

{ look through the extra fields for the ZIP64 sizes and a better name }
procedure TZipInfo.DecodeExtra(FilenameCrc: UInt32);
var
  AExtra, Data, Field, UpName: string;
  Tp, Ln: Integer;
  UpVersion: Integer;
  UpNameCrc: UInt32;
begin
  AExtra := Extra;
  while Length(AExtra) >= 4 do
  begin
    Tp := U16(AExtra, 1);
    Ln := U16(AExtra, 3);
    { longer than the data that is left }
    if Ln + 4 > Length(AExtra) then
      raise EBadZipFile.CreateFmt('Corrupt extra field %s (size=%d)',
        [LowerCase(IntToHex(Tp, 4)), Ln]);
    { ZIP64: only those numbers are there whose short form is all ones }
    if Tp = $0001 then
    begin
      Data := Copy(AExtra, 5, Ln);
      Field := '';
      if (QWord(FileSize) = QWord($FFFFFFFFFFFFFFFF)) or
        (FileSize = $FFFFFFFF) then
      begin
        Field := 'File size';
        if Length(Data) < 8 then
          raise EBadZipFile.Create('Corrupt zip64 extra field. ' +
            Field + ' not found.');
        FileSize := Int64(U64(Data, 1));
        Data := Copy(Data, 9, MaxInt);
      end;
      if CompressSize = $FFFFFFFF then
      begin
        Field := 'Compress size';
        if Length(Data) < 8 then
          raise EBadZipFile.Create('Corrupt zip64 extra field. ' +
            Field + ' not found.');
        CompressSize := Int64(U64(Data, 1));
        Data := Copy(Data, 9, MaxInt);
      end;
      if HeaderOffset = $FFFFFFFF then
      begin
        Field := 'Header offset';
        if Length(Data) < 8 then
          raise EBadZipFile.Create('Corrupt zip64 extra field. ' +
            Field + ' not found.');
        HeaderOffset := Int64(U64(Data, 1));
      end;
    end
    { the name in UTF-8, added by Info-ZIP }
    else if Tp = $7075 then
    begin
      Data := Copy(AExtra, 5, Ln);
      if Length(Data) < 5 then
        raise EBadZipFile.Create(
          'Corrupt unicode path extra field (0x7075)');
      { the sum tells whether the name was changed since }
      UpVersion := Ord(Data[1]);
      UpNameCrc := UInt32(U32(Data, 2));
      if (UpVersion = 1) and (UpNameCrc = FilenameCrc) then
      begin
        try
          UpName := CodecDecodeBytes(StrToBytes(Copy(Data, 6, MaxInt)),
            'utf-8', 'strict');
        except
          on ECodecsUnicodeDecodeError do
            raise EBadZipFile.Create('Corrupt unicode path extra field ' +
              '(0x7075): invalid utf-8 bytes');
        end;
        if UpName <> '' then
          Filename := SanitizeFilename(UpName)
        else
          WarnUser('Empty unicode path extra field (0x7075)');
      end;
    end;
    { the next field }
    AExtra := Copy(AExtra, Ln + 5, MaxInt);
  end;
end;

function TZipInfo.IsDir: Boolean;
begin
  if EndsWith(Filename, '/') then
    Exit(True);
  {$IFDEF WINDOWS}
  Result := EndsWith(Filename, '\') or EndsWith(Filename, '/');
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

{ date_time }
function TZipInfo.DateTimeArray: TIntArray;
begin
  Result := nil;
  SetLength(Result, 6);
  Result[0] := Year;
  Result[1] := Month;
  Result[2] := Day;
  Result[3] := Hour;
  Result[4] := Minute;
  Result[5] := Second;
end;

{ an entry with the date, size and rights of a file on disk }
class function TZipInfo.FromFile(const AFilename: string;
  const ArcName: string; StrictTimestamps: Boolean): TZipInfo;
var
  IsD: Boolean;
  StMode: UInt32;
  StSize: Int64;
  DT: TDateTime;
  Y, Mo, D, H, Mi, S, Ms: Word;
  DateArr: array[0..5] of Integer;
  Arc: string;
  {$IFDEF UNIX}
  St: BaseUnix.Stat;
  {$ENDIF}
  {$IFDEF WINDOWS}
  Attr: LongInt;
  {$ENDIF}
begin
  {$IFDEF UNIX}
  { number 2 is ENOENT }
  if BaseUnix.FpStat(AFilename, St) <> 0 then
    raise EZipOSError.Create(OsErrorText(AFilename, 2,
      'No such file or directory'));
  StMode := St.st_mode;
  StSize := St.st_size;
  DT := UnixToDateTime(St.st_mtime, False);
  {$ELSE}
  Attr := FileGetAttr(AFilename);
  if Attr = -1 then
    raise EZipOSError.Create(OsErrorText(AFilename, 2,
      'No such file or directory'));
  { Windows has no mode, so make one: 777 for a directory, 444 or 666 for a
    file }
  if (Attr and faDirectory) <> 0 then
  begin
    StMode := $41FF;
    StSize := 0;
    DT := Now;
    FileAge(AFilename, DT);
  end
  else
  begin
    if (Attr and faReadOnly) <> 0 then
      StMode := $8124
    else
      StMode := $81B6;
    with TFileStream.Create(AFilename, fmOpenRead or fmShareDenyNone) do
    try
      StSize := Size;
    finally
      Free;
    end;
    FileAge(AFilename, DT);
  end;
  {$ENDIF}
  { the type of the file is in the upper four bits }
  IsD := (StMode and $F000) = $4000;
  DecodeDateTime(DT, Y, Mo, D, H, Mi, S, Ms);
  DateArr[0] := Y;
  DateArr[1] := Mo;
  DateArr[2] := D;
  DateArr[3] := H;
  DateArr[4] := Mi;
  DateArr[5] := S;
  { the format only holds the years 1980 to 2107 }
  if (not StrictTimestamps) and (DateArr[0] < 1980) then
  begin
    DateArr[0] := 1980; DateArr[1] := 1; DateArr[2] := 1;
    DateArr[3] := 0; DateArr[4] := 0; DateArr[5] := 0;
  end
  else if (not StrictTimestamps) and (DateArr[0] > 2107) then
  begin
    DateArr[0] := 2107; DateArr[1] := 12; DateArr[2] := 31;
    DateArr[3] := 23; DateArr[4] := 59; DateArr[5] := 59;
  end;
  { without another name the entry is called like the file }
  if ArcName = '' then
    Arc := AFilename
  else
    Arc := ArcName;
  { no drive and no slash at the start, so it stays below the target }
  Arc := HostPath.NormPath(HostPath.SplitDrive(Arc).Tail);
  while (Arc <> '') and ((Arc[1] = HostPath.Sep) or
    ((HostPath.AltSep <> #0) and (Arc[1] = HostPath.AltSep))) do
    Delete(Arc, 1, 1);
  if IsD then
    Arc := Arc + '/';
  Result := TZipInfo.CreateDT(Arc, DateArr[0], DateArr[1], DateArr[2],
    DateArr[3], DateArr[4], DateArr[5]);
  Result.ExternalAttr := (StMode and $FFFF) shl 16;
  { a directory also gets the attribute of DOS }
  if IsD then
  begin
    Result.FileSize := 0;
    Result.ExternalAttr := Result.ExternalAttr or $10;
  end
  else
    Result.FileSize := StSize;
end;

{ ---- _ZipDecrypter ---- }

{ the table for the sums of the old encryption, filled once }
var
  GCrcTable: array[0..255] of UInt32;
  GCrcTableReady: Boolean = False;

{ one entry of the table: eight steps, one for each bit }
function GenCrc(Crc: UInt32): UInt32;
var
  J: Integer;
begin
  for J := 0 to 7 do
    if (Crc and 1) <> 0 then
      Crc := (Crc shr 1) xor $EDB88320
    else
      Crc := Crc shr 1;
  Result := Crc;
end;

{ one byte more in the sum }
function CrcByte(Ch: Byte; Crc: UInt32): UInt32; inline;
begin
  Result := (Crc shr 8) xor GCrcTable[(Crc xor Ch) and $FF];
end;

constructor TZipDecrypter.Create(const Pwd: string);
var
  I: Integer;
begin
  { the start values are fixed in the format }
  inherited Create;
  FKey0 := 305419896;
  FKey1 := 591751049;
  FKey2 := 878082192;
  if not GCrcTableReady then
  begin
    for I := 0 to 255 do
      GCrcTable[I] := GenCrc(I);
    GCrcTableReady := True;
  end;
  { the password changes them, letter by letter }
  for I := 1 to Length(Pwd) do
    UpdateKeys(Ord(Pwd[I]));
end;

{ the next state after a plain byte }
procedure TZipDecrypter.UpdateKeys(C: Byte);
begin
  FKey0 := CrcByte(C, FKey0);
  FKey1 := UInt32((QWord(FKey1) + (FKey0 and $FF)) and $FFFFFFFF);
  FKey1 := UInt32((QWord(FKey1) * 134775813 + 1) and $FFFFFFFF);
  FKey2 := CrcByte(FKey1 shr 24, FKey2);
end;

{ a stream cipher: each byte with one byte made from the keys }
function TZipDecrypter.Decrypt(const Data: string): string;
var
  I: Integer;
  K: UInt32;
  C: Byte;
begin
  Result := Data;
  UniqueString(Result);
  for I := 1 to Length(Data) do
  begin
    { ((k * (k ^ 1)) >> 8) & 0xFF needs only the low 16 bits of k }
    K := (FKey2 or 2) and $FFFF;
    C := Ord(Data[I]) xor Byte(((K * (K xor 1)) shr 8) and $FF);
    { the plain byte goes into the keys }
    UpdateKeys(C);
    Result[I] := Chr(C);
  end;
end;

{ ---- compressors ---- }

{ only deflate leaves input behind; the others give nothing here }
function TZipDecompressor.UnconsumedTail: string;
begin
  Result := '';
end;

function TZipDecompressor.FlushOut: string;
begin
  Result := '';
end;

type
  { zlib.compressobj(level, DEFLATED, -15) }
  TZipDeflateCompressor = class(TZipCompressor)
  private
    FStrm: ZlibCore.TZStream;
    function Run(const Data: string; FlushMode: Integer): string;
  public
    constructor Create(Level: Integer);
    destructor Destroy; override;
    function Compress(const Data: string): string; override;
    function Flush: string; override;
  end;

  { zlib.decompressobj(-15) }
  TZipDeflateDecompressor = class(TZipDecompressor)
  private
    FStrm: ZlibCore.TZStream;
    FTail: string;
    FUnused: string;
  public
    constructor Create;
    destructor Destroy; override;
    function Decompress(const Data: string;
      MaxLength: Int64): string; override;
    function UnconsumedTail: string; override;
    function FlushOut: string; override;
  end;

  { zipfile.LZMACompressor }
  TZipLzmaCompressor = class(TZipCompressor)
  private
    FComp: TLzmaCompressor;
    function InitComp: string;
  public
    destructor Destroy; override;
    function Compress(const Data: string): string; override;
    function Flush: string; override;
  end;

  { zipfile.LZMADecompressor }
  TZipLzmaDecompressor = class(TZipDecompressor)
  private
    FDecomp: TLzmaDecompressor;
    FUnconsumed: string;
  public
    destructor Destroy; override;
    function Decompress(const Data: string;
      MaxLength: Int64): string; override;
  end;

type
  { bz2.BZ2Compressor }
  TZipBz2Compressor = class(TZipCompressor)
  private
    FComp: TBz2Compressor;
  public
    constructor Create(Level: Integer);
    destructor Destroy; override;
    function Compress(const Data: string): string; override;
    function Flush: string; override;
  end;

  { bz2.BZ2Decompressor }
  TZipBz2Decompressor = class(TZipDecompressor)
  private
    FDecomp: TBz2Decompressor;
  public
    constructor Create;
    destructor Destroy; override;
    function Decompress(const Data: string;
      MaxLength: Int64): string; override;
  end;

{ zlib.error with the text of the library, or a text for the number }
procedure RaiseZlib(Err: Integer; const Msg: string;
  const Strm: ZlibCore.TZStream);
var
  ZMsg: string;
begin
  ZMsg := '';
  if Err = Z_VERSION_ERROR then
    ZMsg := 'library version mismatch';
  if (ZMsg = '') and (Strm.msg <> nil) then
    ZMsg := StrPas(PChar(Strm.msg));
  if ZMsg = '' then
    case Err of
      Z_BUF_ERROR: ZMsg := 'incomplete or truncated stream';
      Z_STREAM_ERROR: ZMsg := 'inconsistent stream state';
      Z_DATA_ERROR: ZMsg := 'invalid input data';
    end;
  if ZMsg = '' then
    raise EZipZlibError.CreateFmt('Error %d %s', [Err, Msg])
  else
    raise EZipZlibError.CreateFmt('Error %d %s: %s', [Err, Msg, ZMsg]);
end;

{ -15 means the largest window and no header of zlib }
constructor TZipDeflateCompressor.Create(Level: Integer);
var
  Err: Integer;
begin
  inherited Create;
  { the library wants all fields zero }
  FillChar(FStrm, SizeOf(FStrm), 0);
  Err := ZlibCore.DeflateInit2(FStrm, Level, Z_DEFLATED, -15, 8,
    Z_DEFAULT_STRATEGY);
  if Err = Z_STREAM_ERROR then
    raise EZipValueError.Create('Invalid initialization option');
  if Err <> Z_OK then
    RaiseZlib(Err, 'while creating compression object', FStrm);
end;

destructor TZipDeflateCompressor.Destroy;
begin
  ZlibCore.DeflateEnd(FStrm);
  inherited Destroy;
end;

{ give the data to the library and collect what comes out }
function TZipDeflateCompressor.Run(const Data: string;
  FlushMode: Integer): string;
var
  Chunk: array[0..65535] of Byte;
  Err, Produced: Integer;
begin
  Result := '';
  if Data <> '' then
  begin
    FStrm.next_in := PByte(@Data[1]);
    FStrm.avail_in := Length(Data);
  end
  else
  begin
    FStrm.next_in := nil;
    FStrm.avail_in := 0;
  end;
  { a full buffer means there may be more }
  repeat
    FStrm.next_out := @Chunk[0];
    FStrm.avail_out := SizeOf(Chunk);
    Err := ZlibCore.Deflate(FStrm, FlushMode);
    if (Err <> Z_OK) and (Err <> Z_BUF_ERROR) and (Err <> Z_STREAM_END) then
      RaiseZlib(Err, 'while compressing data', FStrm);
    Produced := SizeOf(Chunk) - FStrm.avail_out;
    if Produced > 0 then
    begin
      SetLength(Result, Length(Result) + Produced);
      Move(Chunk[0], Result[Length(Result) - Produced + 1], Produced);
    end;
  until FStrm.avail_out <> 0;
end;

{ a part of the data; the result may be empty }
function TZipDeflateCompressor.Compress(const Data: string): string;
begin
  Result := Run(Data, Z_NO_FLUSH);
end;

{ what is left, with the mark for the end }
function TZipDeflateCompressor.Flush: string;
begin
  Result := Run('', Z_FINISH);
end;

{ -15 as above: there is no header }
constructor TZipDeflateDecompressor.Create;
var
  Err: Integer;
begin
  inherited Create;
  FillChar(FStrm, SizeOf(FStrm), 0);
  Err := ZlibCore.InflateInit2(FStrm, -15);
  if Err <> Z_OK then
    RaiseZlib(Err, 'while creating decompression object', FStrm);
  FTail := '';
  FUnused := '';
end;

destructor TZipDeflateDecompressor.Destroy;
begin
  ZlibCore.InflateEnd(FStrm);
  inherited Destroy;
end;

{ zlib Decompress.decompress(data, max_length) }
function TZipDeflateDecompressor.Decompress(const Data: string;
  MaxLength: Int64): string;
var
  Buf: string;
  Err, Want: Integer;
  OutLen: Int64;
  InStr: string;
begin
  Result := '';
  { keep the data alive while the library points into it }
  InStr := Data;
  if InStr <> '' then
  begin
    FStrm.next_in := PByte(@InStr[1]);
    FStrm.avail_in := Length(InStr);
  end
  else
  begin
    FStrm.next_in := nil;
    FStrm.avail_in := 0;
  end;
  OutLen := 0;
  Err := Z_OK;
  Buf := '';
  repeat
    { never more output than was asked for }
    if MaxLength > 0 then
      Want := Integer(Min64(MaxLength - OutLen, 65536))
    else
      Want := 65536;
    if Want <= 0 then
      Break;
    SetLength(Buf, Want);
    FStrm.next_out := PByte(@Buf[1]);
    FStrm.avail_out := Want;
    Err := ZlibCore.Inflate(FStrm, Z_SYNC_FLUSH);
    if (Err <> Z_OK) and (Err <> Z_BUF_ERROR) and (Err <> Z_STREAM_END) then
      RaiseZlib(Err, 'while decompressing data', FStrm);
    Want := Want - Integer(FStrm.avail_out);
    Result := Result + Copy(Buf, 1, Want);
    OutLen := OutLen + Want;
    if Err = Z_STREAM_END then
      Break;
    if (FStrm.avail_out <> 0) then
      Break;   { input exhausted }
  until (MaxLength > 0) and (OutLen >= MaxLength);
  { save_unconsumed_input }
  if Err = Z_STREAM_END then
  begin
    { bytes behind the end of the data }
    FUnused := FUnused + Copy(InStr, Length(InStr) -
      Integer(FStrm.avail_in) + 1, FStrm.avail_in);
    FTail := '';
    Eof := True;
  end
  else
    { input that was not needed yet; the caller gives it again }
    FTail := Copy(InStr, Length(InStr) - Integer(FStrm.avail_in) + 1,
      FStrm.avail_in);
end;

function TZipDeflateDecompressor.UnconsumedTail: string;
begin
  Result := FTail;
end;

{ the rest without a limit }
function TZipDeflateDecompressor.FlushOut: string;
begin
  if Eof or (FTail = '') then
    Exit('');
  Result := Decompress(FTail, 0);
end;

{ can the library be loaded? }
function LzmaAvailable: Boolean;
begin
  try
    LzmaLibVersion;
    Result := True;
  except
    on ELzmaError do
      Result := False;
  end;
end;

{ one filter with the default values; -1 leaves a field to the library }
function Lzma1Filter(Lc, Lp, Pb: Integer; DictSize: UInt32): TLzmaFilter;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.Id := FILTER_LZMA1;
  Result.Preset := PRESET_DEFAULT;
  Result.DictSize := DictSize;
  Result.Lc := Lc;
  Result.Lp := Lp;
  Result.Pb := Pb;
  Result.Mode := -1;
  Result.NiceLen := -1;
  Result.Mf := -1;
end;

{ lzma._decode_filter_properties(FILTER_LZMA1, props) }
function DecodeLzma1Props(const Props: string): TLzmaFilter;
var
  B, Lc, Lp, Pb: Integer;
begin
  { five bytes: one with three small numbers, four with the size of the
    dictionary }
  if Length(Props) <> 5 then
    raise ELzmaError.Create('Invalid or unsupported options');
  B := Ord(Props[1]);
  if B > (4 * 5 + 4) * 9 + 8 then
    raise ELzmaError.Create('Invalid or unsupported options');
  Pb := B div (9 * 5);
  B := B - Pb * 9 * 5;
  Lp := B div 9;
  Lc := B - Lp * 9;
  if Lc + Lp > 4 then
    raise ELzmaError.Create('Invalid or unsupported options');
  Result := Lzma1Filter(Lc, Lp, Pb, UInt32(U32(Props, 2)));
end;

{ the coder is made on first use, and the header goes in front of its data }
function TZipLzmaCompressor.InitComp: string;
var
  Props: string;
  Filters: TLzmaFilterArray;
begin
  { lzma._encode_filter_properties with id FILTER_LZMA1: the
    LZMA_PRESET_DEFAULT options lc=3 lp=0 pb=2 dict_size=8 MiB }
  Props := Chr((2 * 5 + 0) * 9 + 3) + P32(8 * 1024 * 1024);
  Filters := nil;
  SetLength(Filters, 1);
  Filters[0] := DecodeLzma1Props(Props);
  FComp := TLzmaCompressor.Create(FORMAT_RAW, -1, -1, Filters);
  { the version of LZMA, the length of the properties, the properties }
  Result := P8(9) + P8(4) + P16(Length(Props)) + Props;
end;

destructor TZipLzmaCompressor.Destroy;
begin
  FComp.Free;
  inherited Destroy;
end;

function TZipLzmaCompressor.Compress(const Data: string): string;
var
  Header: string;
begin
  { only once }
  Header := '';
  if FComp = nil then
    Header := InitComp;
  Result := Header + BytesToStr(FComp.Compress(StrToBytes(Data)));
end;

function TZipLzmaCompressor.Flush: string;
var
  Header: string;
begin
  Header := '';
  if FComp = nil then
    Header := InitComp;
  Result := Header + BytesToStr(FComp.Flush);
end;

destructor TZipLzmaDecompressor.Destroy;
begin
  FDecomp.Free;
  inherited Destroy;
end;

{ the header may come in several parts, so collect it first }
function TZipLzmaDecompressor.Decompress(const Data: string;
  MaxLength: Int64): string;
var
  PSize: Integer;
  Filters: TLzmaFilterArray;
  D: string;
begin
  D := Data;
  if FDecomp = nil then
  begin
    FUnconsumed := FUnconsumed + D;
    if Length(FUnconsumed) <= 4 then
      Exit('');
    { the length of the properties }
    PSize := U16(FUnconsumed, 3);
    if Length(FUnconsumed) <= 4 + PSize then
      Exit('');
    Filters := nil;
    SetLength(Filters, 1);
    Filters[0] := DecodeLzma1Props(Copy(FUnconsumed, 5, PSize));
    FDecomp := TLzmaDecompressor.Create(FORMAT_RAW, 0, Filters);
    { the rest is data }
    D := Copy(FUnconsumed, 5 + PSize, MaxInt);
    FUnconsumed := '';
  end;
  Result := BytesToStr(FDecomp.Decompress(StrToBytes(D)));
  Eof := FDecomp.Eof;
end;

{ level 1 to 9 in steps of 100 KB }
constructor TZipBz2Compressor.Create(Level: Integer);
begin
  inherited Create;
  if (Level < 1) or (Level > 9) then
    raise EZipValueError.Create('compresslevel must be between 1 and 9');
  FComp := TBz2Compressor.Create(Level);
end;

destructor TZipBz2Compressor.Destroy;
begin
  FComp.Free;
  inherited Destroy;
end;

function TZipBz2Compressor.Compress(const Data: string): string;
begin
  Result := BytesToStr(FComp.Compress(StrToBytes(Data)));
end;

function TZipBz2Compressor.Flush: string;
begin
  Result := BytesToStr(FComp.Flush);
end;

constructor TZipBz2Decompressor.Create;
begin
  inherited Create;
  FDecomp := TBz2Decompressor.Create;
end;

destructor TZipBz2Decompressor.Destroy;
begin
  FDecomp.Free;
  inherited Destroy;
end;

function TZipBz2Decompressor.Decompress(const Data: string;
  MaxLength: Int64): string;
begin
  { the errors of the bz2 unit as those of this one }
  try
    Result := BytesToStr(FDecomp.Decompress(StrToBytes(Data), MaxLength));
  except
    on E: EPyOSError do
      raise EZipOSError.Create(E.Message);
    on E: EPyEOFError do
      raise EZipEOFError.Create(E.Message);
    on E: EPyRuntimeError do
      raise EZipRuntimeError.Create(E.Message);
  end;
  Eof := FDecomp.Eof;
end;

{ _check_compression }
procedure CheckCompression(Compression: Integer);
begin
  if Compression = ZIP_STORED then
    Exit
  else if Compression = ZIP_DEFLATED then
    Exit
  else if Compression = ZIP_BZIP2 then
  begin
    if not Bz2X.Bz2Available then
      raise EZipRuntimeError.Create(
        'Compression requires the (missing) bz2 module');
  end
  else if Compression = ZIP_LZMA then
  begin
    if not LzmaAvailable then
      raise EZipRuntimeError.Create(
        'Compression requires the (missing) lzma module');
  end
  else
    raise EZipNotImplementedError.Create(
      'That compression method is not supported');
end;

{ _get_compressor }
function GetCompressor(CompressType: Integer;
  CompressLevel: Integer): TZipCompressor;
begin
  if CompressType = ZIP_DEFLATED then
  begin
    { no level given: the default of the method }
    if CompressLevel <> ZIP_LEVEL_NONE then
      Exit(TZipDeflateCompressor.Create(CompressLevel));
    Exit(TZipDeflateCompressor.Create(Z_DEFAULT_COMPRESSION));
  end
  else if CompressType = ZIP_BZIP2 then
  begin
    if CompressLevel <> ZIP_LEVEL_NONE then
      Exit(TZipBz2Compressor.Create(CompressLevel));
    Exit(TZipBz2Compressor.Create(9));
  end
  else if CompressType = ZIP_LZMA then
    Exit(TZipLzmaCompressor.Create);
  { nil: stored as it is }
  Result := nil;
end;

{ _get_decompressor }
function GetDecompressor(CompressType: Integer): TZipDecompressor;
var
  Descr: string;
begin
  CheckCompression(CompressType);
  if CompressType = ZIP_STORED then
    Result := nil
  else if CompressType = ZIP_DEFLATED then
    Result := TZipDeflateDecompressor.Create
  else if CompressType = ZIP_BZIP2 then
    Result := TZipBz2Decompressor.Create
  else if CompressType = ZIP_LZMA then
    Result := TZipLzmaDecompressor.Create
  else
  begin
    if CompressorName(CompressType, Descr) then
      raise EZipNotImplementedError.CreateFmt('compression type %d (%s)',
        [CompressType, Descr])
    else
      raise EZipNotImplementedError.CreateFmt('compression type %d',
        [CompressType]);
  end;
end;

{ ---- _SharedFile ---- }

{ a view on the file of the archive with a place of its own, so that several
  entries can be read at the same time }
constructor TZipSharedFile.Create(AZip: TZipFile; APos: Int64);
begin
  inherited Create;
  FZip := AZip;
  FPos := APos;
end;

function TZipSharedFile.Tell: Int64;
begin
  Result := FPos;
end;

function TZipSharedFile.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  { the writer needs the place in the file for itself }
  if FZip.FWriting then
    raise EZipValueError.Create('Can''t reposition in the ZIP file ' +
      'while there is an open writing handle on it. Close the writing ' +
      'handle before trying to read.');
  { go to our place first and remember the new one }
  FZip.FRealFp.Position := FPos;
  StreamSeek(FZip.FRealFp, Offset, Whence);
  FPos := FZip.FRealFp.Position;
  Result := FPos;
end;

function TZipSharedFile.Read(N: Int64): string;
begin
  if FZip.FWriting then
    raise EZipValueError.Create('Can''t read from the ZIP file while ' +
      'there is an open writing handle on it. Close the writing handle ' +
      'before trying to read.');
  FZip.FRealFp.Position := FPos;
  { a negative number means everything }
  if N < 0 then
    N := FZip.FRealFp.Size;
  Result := StreamRead(FZip.FRealFp, N);
  FPos := FZip.FRealFp.Position;
end;

{ the archive stays open while any view needs it }
procedure TZipSharedFile.Close;
begin
  if FZip <> nil then
  begin
    FZip.FpClose;
    FZip := nil;
  end;
end;

{ ---- ZipExtFile ---- }

{ the reader for one entry }
constructor TZipExtFile.Create(AFileObj: TZipSharedFile;
  const AMode: string; AInfo: TZipInfo; const APwd: string;
  ACloseFileObj: Boolean);
var
  CheckByte, H: Integer;
begin
  inherited Create;
  FFileObj := AFileObj;
  FPwd := APwd;
  FCloseFileObj := ACloseFileObj;
  FCompressType := AInfo.CompressType;
  { the bytes still to come, packed and plain }
  FCompressLeft := AInfo.CompressSize;
  FLeft := AInfo.FileSize;
  FDecompressor := GetDecompressor(FCompressType);
  FEof := False;
  FReadBuffer := '';
  FOffset := 0;
  FMode := AMode;
  FName := AInfo.Filename;
  if AInfo.HasCRC then
    FExpectedCrc := AInfo.CRC
  else
    { -1: do not check }
    FExpectedCrc := -1;
  FRunningCrc := 0;
  FSeekable := True;
  { for Seek back to the start }
  FOrigCompressStart := AFileObj.Tell;
  FOrigCompressSize := AInfo.CompressSize;
  FOrigFileSize := AInfo.FileSize;
  FOrigStartCrc := FRunningCrc;
  FOrigCrc := FExpectedCrc;
  FDecrypter := nil;
  { the last byte of the header tells whether the password fits }
  if APwd <> '' then
  begin
    { the sum was not known when the header was written, so it holds the time
      }
    if (AInfo.FlagBits and _MASK_USE_DATA_DESCRIPTOR) <> 0 then
      CheckByte := (AInfo.RawTime shr 8) and $FF
    else
      CheckByte := (AInfo.CRC shr 24) and $FF;
    H := InitDecrypter;
    if H <> CheckByte then
      raise EZipRuntimeError.Create('Bad password for file ' +
        PyStrRepr(AInfo.OrigFilename));
  end;
  FConstructed := True;
end;

destructor TZipExtFile.Destroy;
begin
  { a failed constructor leaves the shared file to the caller, as
    ZipFile.open closes zef_file itself }
  if FConstructed then
  begin
    if not FClosed then
      Close;
    FFileObj.Free;
  end;
  FDecompressor.Free;
  FDecrypter.Free;
  inherited Destroy;
end;

{ the encrypted data starts with 12 bytes of noise; gives the last one }
function TZipExtFile.InitDecrypter: Integer;
var
  Header: string;
begin
  FDecrypter.Free;
  FDecrypter := TZipDecrypter.Create(FPwd);
  Header := FFileObj.Read(12);
  FCompressLeft := FCompressLeft - 12;
  Header := FDecrypter.Decrypt(Header);
  if Length(Header) < 12 then
    raise EZipError.Create('index out of range');
  Result := Ord(Header[12]);
end;

function TZipExtFile.Repr: string;
begin
  Result := '<zipfile.ZipExtFile';
  if not FClosed then
  begin
    Result := Result + ' name=' + PyStrRepr(FName) + ' mode=' +
      PyStrRepr(FMode);
    if FCompressType <> ZIP_STORED then
      Result := Result + ' compress_type=' +
        CompressorNameOr(FCompressType);
  end
  else
    Result := Result + ' [closed]';
  Result := Result + '>';
end;

{ a line with its line end, or at most Limit bytes }
function TZipExtFile.ReadLine(Limit: Int64): string;
var
  I, N: Int64;
  ReadAhead, B: string;
  NReadAhead: Int64;
begin
  if Limit < 0 then
  begin
    { shortcut: newline already in the buffer }
    I := 0;
    for N := FOffset + 1 to Length(FReadBuffer) do
      if FReadBuffer[N] = #10 then
      begin
        I := N;
        Break;
      end;
    if I > 0 then
    begin
      Result := Copy(FReadBuffer, FOffset + 1, I - FOffset);
      FOffset := I;
      Exit;
    end;
  end;
  { io.BufferedIOBase.readline (IOBase readline over peek/read) }
  Result := '';
  while (Limit < 0) or (Length(Result) < Limit) do
  begin
    { look ahead to see where the line ends, so that no byte too many is read
      }
    NReadAhead := 1;
    ReadAhead := Peek(1);
    if ReadAhead <> '' then
    begin
      N := 0;
      while True do
      begin
        if (N >= Length(ReadAhead)) or ((Limit >= 0) and (N >= Limit)) then
          Break;
        Inc(N);
        if ReadAhead[N] = #10 then
          Break;
      end;
      NReadAhead := N;
    end;
    B := Read(NReadAhead);
    if B = '' then
      Break;
    Result := Result + B;
    if Result[Length(Result)] = #10 then
      Break;
  end;
end;

{ the bytes that come next, without moving on; may be more or less than N }
function TZipExtFile.Peek(N: Int64): string;
var
  Chunk: string;
begin
  { not enough in the buffer: read more and put it back }
  if N > Length(FReadBuffer) - FOffset then
  begin
    Chunk := Read(N);
    { no room in front, so put the pieces together }
    if Length(Chunk) > FOffset then
    begin
      FReadBuffer := Chunk + Copy(FReadBuffer, FOffset + 1, MaxInt);
      FOffset := 0;
    end
    else
      FOffset := FOffset - Length(Chunk);
  end;
  { at most 512, as in Python }
  Result := Copy(FReadBuffer, FOffset + 1, 512);
end;

function TZipExtFile.Readable: Boolean;
begin
  if FClosed then
    raise EZipValueError.Create('I/O operation on closed file.');
  Result := True;
end;

{ read N bytes, or all that is left }
function TZipExtFile.Read(N: Int64): string;
var
  EndPos: Int64;
  Data: string;
begin
  if FClosed then
    raise EZipValueError.Create('read from closed file.');
  if N < 0 then
  begin
    { first what is in the buffer }
    Result := Copy(FReadBuffer, FOffset + 1, MaxInt);
    FReadBuffer := '';
    FOffset := 0;
    while not FEof do
      Result := Result + Read1Internal(MAX_N);
    Exit;
  end;
  EndPos := N + FOffset;
  { the buffer has enough }
  if EndPos < Length(FReadBuffer) then
  begin
    Result := Copy(FReadBuffer, FOffset + 1, N);
    FOffset := EndPos;
    Exit;
  end;
  { how many are missing }
  N := EndPos - Length(FReadBuffer);
  Result := Copy(FReadBuffer, FOffset + 1, MaxInt);
  FReadBuffer := '';
  FOffset := 0;
  while (N > 0) and not FEof do
  begin
    Data := Read1Internal(N);
    { too many came: the rest stays in the buffer }
    if N < Length(Data) then
    begin
      FReadBuffer := Data;
      FOffset := N;
      Result := Result + Copy(Data, 1, N);
      Break;
    end;
    Result := Result + Data;
    N := N - Length(Data);
  end;
end;

{ go on with the sum, and compare it at the end }
procedure TZipExtFile.UpdateCrc(const NewData: string);
begin
  { not known, or the reader moved around }
  if FExpectedCrc < 0 then
    Exit;
  FRunningCrc := Crc32Str(NewData, FRunningCrc);
  if FEof and (Int64(FRunningCrc) <> FExpectedCrc) then
    raise EBadZipFile.Create('Bad CRC-32 for file ' + PyStrRepr(FName));
end;

{ at most one round of reading that gives something }
function TZipExtFile.Read1(N: Int64): string;
var
  EndPos: Int64;
  Data: string;
begin
  if N < 0 then
  begin
    Result := Copy(FReadBuffer, FOffset + 1, MaxInt);
    FReadBuffer := '';
    FOffset := 0;
    while not FEof do
    begin
      Data := Read1Internal(MAX_N);
      if Data <> '' then
      begin
        Result := Result + Data;
        Break;
      end;
    end;
    Exit;
  end;
  EndPos := N + FOffset;
  if EndPos < Length(FReadBuffer) then
  begin
    Result := Copy(FReadBuffer, FOffset + 1, N);
    FOffset := EndPos;
    Exit;
  end;
  N := EndPos - Length(FReadBuffer);
  Result := Copy(FReadBuffer, FOffset + 1, MaxInt);
  FReadBuffer := '';
  FOffset := 0;
  if N > 0 then
    while not FEof do
    begin
      Data := Read1Internal(N);
      if N < Length(Data) then
      begin
        FReadBuffer := Data;
        FOffset := N;
        Result := Result + Copy(Data, 1, N);
        Break;
      end;
      if Data <> '' then
      begin
        Result := Result + Data;
        Break;
      end;
    end;
end;

{ _read1 }
function TZipExtFile.Read1Internal(N: Int64): string;
var
  Data: string;
begin
  if FEof or (N <= 0) then
    Exit('');
  { input that the last round left over comes first }
  if FCompressType = ZIP_DEFLATED then
  begin
    Data := FDecompressor.UnconsumedTail;
    if N > Length(Data) then
      Data := Data + Read2(N - Length(Data));
  end
  else
    Data := Read2(N);
  { no compression: the data is what was read }
  if FCompressType = ZIP_STORED then
    FEof := FCompressLeft <= 0
  else if FCompressType = ZIP_DEFLATED then
  begin
    { let the output be large, so that there are few rounds }
    N := Max64(N, MIN_READ_SIZE);
    Data := FDecompressor.Decompress(Data, N);
    FEof := FDecompressor.Eof or ((FCompressLeft <= 0) and
      (FDecompressor.UnconsumedTail = ''));
    { nothing may stay behind }
    if FEof then
      Data := Data + FDecompressor.FlushOut;
  end
  else
  begin
    Data := FDecompressor.Decompress(Data, -1);
    FEof := FDecompressor.Eof or (FCompressLeft <= 0);
  end;
  { never more than the header promised }
  if FLeft < Length(Data) then
    Data := Copy(Data, 1, Max64(FLeft, 0));
  FLeft := FLeft - Length(Data);
  if FLeft <= 0 then
    FEof := True;
  UpdateCrc(Data);
  Result := Data;
end;

{ _read2 }
function TZipExtFile.Read2(N: Int64): string;
begin
  if FCompressLeft <= 0 then
    Exit('');
  { the raw bytes, in large pieces but not beyond this entry }
  N := Max64(N, MIN_READ_SIZE);
  N := Min64(N, FCompressLeft);
  Result := FFileObj.Read(N);
  FCompressLeft := FCompressLeft - Length(Result);
  { the file is shorter than the header says }
  if Result = '' then
    raise EZipEOFError.Create('');
  if FDecrypter <> nil then
    Result := FDecrypter.Decrypt(Result);
end;

{ closing twice is fine }
procedure TZipExtFile.Close;
begin
  if FClosed then
    Exit;
  try
    if FCloseFileObj then
      FFileObj.Close;
  finally
    FClosed := True;
  end;
end;

function TZipExtFile.Seekable: Boolean;
begin
  if FClosed then
    raise EZipValueError.Create('I/O operation on closed file.');
  Result := FSeekable;
end;

{ without compression it jumps, else it reads up to the place or starts again
  }
function TZipExtFile.Seek(Offset: Int64; Whence: Integer): Int64;
var
  CurrPos, NewPos, ReadOffset, BuffOffset, ReadLen: Int64;
begin
  if FClosed then
    raise EZipValueError.Create('seek on closed file.');
  CurrPos := Tell;
  case Whence of
    0: NewPos := Offset;
    1: NewPos := CurrPos + Offset;
    2: NewPos := FOrigFileSize + Offset;
  else
    raise EZipValueError.Create('whence must be os.SEEK_SET (0), ' +
      'os.SEEK_CUR (1), or os.SEEK_END (2)');
  end;
  { stay within the entry }
  if NewPos > FOrigFileSize then
    NewPos := FOrigFileSize;
  if NewPos < 0 then
    NewPos := 0;
  ReadOffset := NewPos - CurrPos;
  BuffOffset := ReadOffset + FOffset;
  { the place is in the buffer }
  if (BuffOffset >= 0) and (BuffOffset < Length(FReadBuffer)) then
  begin
    FOffset := BuffOffset;
    ReadOffset := 0;
  end
  else if (FCompressType = ZIP_STORED) and (FDecrypter = nil) and
    (ReadOffset <> 0) then
  begin
    { the sum over a part means nothing }
    FExpectedCrc := -1;
    ReadOffset := ReadOffset - (Length(FReadBuffer) - FOffset);
    FFileObj.Seek(ReadOffset, 1);
    FLeft := FLeft - ReadOffset;
    FCompressLeft := FCompressLeft - ReadOffset;
    FEof := FLeft <= 0;
    ReadOffset := 0;
    FReadBuffer := '';
    FOffset := 0;
  end
  { backwards: from the start again }
  else if ReadOffset < 0 then
  begin
    FFileObj.Seek(FOrigCompressStart, 0);
    FRunningCrc := FOrigStartCrc;
    FExpectedCrc := FOrigCrc;
    FCompressLeft := FOrigCompressSize;
    FLeft := FOrigFileSize;
    FReadBuffer := '';
    FOffset := 0;
    FDecompressor.Free;
    FDecompressor := GetDecompressor(FCompressType);
    FEof := False;
    ReadOffset := NewPos;
    if FDecrypter <> nil then
      InitDecrypter;
  end;
  { forwards: read and throw away }
  while ReadOffset > 0 do
  begin
    ReadLen := Min64(MAX_SEEK_READ, ReadOffset);
    Read(ReadLen);
    ReadOffset := ReadOffset - ReadLen;
  end;
  Result := Tell;
end;

function TZipExtFile.Tell: Int64;
begin
  if FClosed then
    raise EZipValueError.Create('tell on closed file.');
  { what was read, without what still waits in the buffer }
  Result := FOrigFileSize - FLeft - Length(FReadBuffer) + FOffset;
end;

{ ---- _ZipWriteFile ---- }

{ the writer for one entry }
constructor TZipWriteFile.Create(AZipFile: TZipFile; AZInfo: TZipInfo;
  AZip64: Boolean);
begin
  inherited Create;
  FZInfo := AZInfo;
  FZip64 := AZip64;
  FZipFile := AZipFile;
  FCompressor := GetCompressor(AZInfo.CompressType, AZInfo.CompressLevel);
  FFileSize := 0;
  FCompressSize := 0;
  FCrc := 0;
end;

destructor TZipWriteFile.Destroy;
begin
  FCompressor.Free;
  inherited Destroy;
end;

function TZipWriteFile.Writable: Boolean;
begin
  Result := True;
end;

{ the size and the sum are those of the plain data }
function TZipWriteFile.Write(const Data: string): Int64;
var
  D: string;
begin
  if FClosed then
    raise EZipValueError.Create('I/O operation on closed file.');
  Result := Length(Data);
  FFileSize := FFileSize + Result;
  FCrc := Crc32Str(Data, FCrc);
  D := Data;
  if FCompressor <> nil then
  begin
    D := FCompressor.Compress(D);
    FCompressSize := FCompressSize + Length(D);
  end;
  StreamWrite(FZipFile.FFp, D);
end;

{ write the rest, then correct the header }
procedure TZipWriteFile.Close;
var
  Buf: string;
begin
  if FClosed then
    Exit;
  try
    FClosed := True;
    if FCompressor <> nil then
    begin
      Buf := FCompressor.Flush;
      FCompressSize := FCompressSize + Length(Buf);
      StreamWrite(FZipFile.FFp, Buf);
      FZInfo.CompressSize := FCompressSize;
    end
    else
      FZInfo.CompressSize := FFileSize;
    FZInfo.CRC := FCrc;
    FZInfo.FileSize := FFileSize;
    { the header has no room for a large size }
    if not FZip64 then
    begin
      if FFileSize > ZIP64_LIMIT then
        raise EZipRuntimeError.Create(
          'File size too large, try using force_zip64');
      if FCompressSize > ZIP64_LIMIT then
        raise EZipRuntimeError.Create(
          'Compressed size too large, try using force_zip64');
    end;
    { the file cannot go back, so the sizes follow the data }
    if (FZInfo.FlagBits and _MASK_USE_DATA_DESCRIPTOR) <> 0 then
    begin
      if FZip64 then
        StreamWrite(FZipFile.FFp, P32(_DD_SIGNATURE) + P32(FZInfo.CRC) +
          P64(FZInfo.CompressSize) + P64(FZInfo.FileSize))
      else
        StreamWrite(FZipFile.FFp, P32(_DD_SIGNATURE) + P32(FZInfo.CRC) +
          P32(FZInfo.CompressSize) + P32(FZInfo.FileSize));
      FZipFile.FStartDir := FZipFile.FFp.Position;
    end
    else
    begin
      { go back and write the header again, now with the sizes }
      FZipFile.FStartDir := FZipFile.FFp.Position;
      FZipFile.FFp.Position := FZInfo.HeaderOffset;
      StreamWrite(FZipFile.FFp, FZInfo.FileHeader(Ord(FZip64)));
      FZipFile.FFp.Position := FZipFile.FStartDir;
    end;
    { only now the entry belongs to the archive }
    FZipFile.AddToList(FZInfo);
  finally
    FZipFile.FWriting := False;
  end;
end;

{ ---- ZipFile ---- }

{ the checks and the start values that all constructors share }
procedure TZipFile.Init(Mode: Char; Compression: Integer;
  AllowZip64: Boolean; CompressLevel: Integer; StrictTimestamps: Boolean;
  const MetadataEncoding: string);
begin
  if not (Mode in ['r', 'w', 'x', 'a']) then
    raise EZipValueError.Create(
      'ZipFile requires mode ''r'', ''w'', ''x'', or ''a''');
  CheckCompression(Compression);
  FAllowZip64 := AllowZip64;
  FDidModify := False;
  { the entries in order, and a hash table to find them by name }
  FFileList := nil;
  FFileCount := 0;
  FNameSlots := nil;
  FNameUsed := 0;
  FCompression := Compression;
  FCompressLevel := CompressLevel;
  FMode := Mode;
  FPwd := '';
  FComment := '';
  FStrictTimestamps := StrictTimestamps;
  FMetadataEncoding := MetadataEncoding;
  { names are always written in UTF-8 or ASCII }
  if (FMetadataEncoding <> '') and (Mode <> 'r') then
    raise EZipValueError.Create(
      'metadata_encoding is only supported for reading files');
end;

{ ---- _Tellable ---- }

type
  { an output that cannot seek, with a count of the bytes }
  TTellable = class(TStream)
  private
    FFp: TStream;
    FOffset: Int64;
  public
    constructor Create(AFp: TStream);
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
      override;
  end;

constructor TTellable.Create(AFp: TStream);
begin
  inherited Create;
  FFp := AFp;
end;

function TTellable.Write(const Buffer; Count: LongInt): LongInt;
begin
  Result := FFp.Write(Buffer, Count);
  if Result > 0 then
    Inc(FOffset, Result);
end;

{ only tell() }
function TTellable.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  if (Offset <> 0) or (Origin <> soCurrent) then
    { DOWNPORT: raise -> error code }
    raise EZipOSError.Create('underlying stream is not seekable');
  Result := FOffset;
end;

{ tell(), False where Python has an OSError }
function CanTell(Fp: TStream; out Where: Int64): Boolean;
begin
  Where := 0;
  try
    Where := Fp.Position;
    Result := Where >= 0;
  except
    on Exception do
      Result := False;
  end;
end;

function CanSeek(Fp: TStream; Where: Int64): Boolean;
begin
  try
    Result := Fp.Seek(Where, soBeginning) = Where;
  except
    on Exception do
      Result := False;
  end;
end;

{ read the list, or prepare for writing }
procedure TZipFile.Start;
begin
  FRealFp := FFp;
  { one user: the archive itself }
  FFileRefCnt := 1;
  FSeekable := True;
  FWriting := False;
  try
    if FMode = 'r' then
      RealGetContents
    else if FMode in ['w', 'x'] then
    begin
      FDidModify := True;
      if not CanTell(FFp, FStartDir) then
      begin
        FTellable := TTellable.Create(FFp);
        FFp := FTellable;
        FStartDir := 0;
        FSeekable := False;
      end
      else
        { some streams know where they are but cannot go anywhere }
        FSeekable := CanSeek(FFp, FStartDir);
    end
    else if FMode = 'a' then
    begin
      try
        { new entries replace the old list at the end }
        RealGetContents;
        FFp.Position := FStartDir;
      except
        on EBadZipFile do
        { not an archive yet: put one behind the data }
        begin
          FFp.Seek(0, soEnd);
          FDidModify := True;
          FStartDir := FFp.Position;
        end;
      end;
    end;
  except
    { the constructor failed: a file that we opened is closed }
    FFp := nil;
    if FOwnStream then
      FreeAndNil(FRealFp);
    raise;
  end;
end;

{ for a file name }
constructor TZipFile.Create(const AFile: string; Mode: Char;
  Compression: Integer; AllowZip64: Boolean; CompressLevel: Integer;
  StrictTimestamps: Boolean; const MetadataEncoding: string);
var
  Exists: Boolean;
begin
  inherited Create;
  Init(Mode, Compression, AllowZip64, CompressLevel, StrictTimestamps,
    MetadataEncoding);
  FFilePassed := False;
  FFilename := AFile;
  FOwnStream := True;
  { modeDict: r->rb, w->w+b, x->x+b, a->r+b (falling back to w+b) }
  Exists := FileExists(AFile) and not DirectoryExists(AFile);
  if (Mode <> 'x') and DirectoryExists(AFile) then
    { DOWNPORT: raise -> error code }
{$IFDEF WINDOWS}
    raise EZipOSError.Create(OsErrorText(AFile, 13, 'Permission denied'));
{$ELSE}
    raise EZipOSError.Create(OsErrorText(AFile, 21, 'Is a directory'));
{$ENDIF}
  try
    case Mode of
      'r':
        begin
          { the number of the error that Python would give }
          if not Exists then
            raise EZipOSError.Create(OsErrorText(AFile, 2,
              'No such file or directory'));
          FFp := TFileStream.Create(AFile, fmOpenRead or fmShareDenyNone);
        end;
      'w':
        FFp := TFileStream.Create(AFile, fmCreate or fmShareDenyNone);
      'x':
        begin
          { x never replaces a file }
          if Exists or DirectoryExists(AFile) then
            raise EZipOSError.Create(OsErrorText(AFile, 17,
              'File exists'));
          FFp := TFileStream.Create(AFile, fmCreate or fmShareDenyNone);
        end;
      'a':
        if Exists then
          FFp := TFileStream.Create(AFile, fmOpenReadWrite or fmShareDenyNone)
        else
          FFp := TFileStream.Create(AFile, fmCreate or fmShareDenyNone);
    end;
  { other errors become an OSError with the text of the system }
  except
    on E: EZipError do
      raise;
    on E: Exception do
      raise EZipOSError.Create(E.Message);
  end;
  Start;
end;

{ for an open stream, which stays with the caller }
constructor TZipFile.CreateStream(AStream: TStream; Mode: Char;
  Compression: Integer; AllowZip64: Boolean; CompressLevel: Integer;
  StrictTimestamps: Boolean; const MetadataEncoding: string);
begin
  inherited Create;
  Init(Mode, Compression, AllowZip64, CompressLevel, StrictTimestamps,
    MetadataEncoding);
  FFilePassed := True;
  FFilename := '';
  FOwnStream := False;
  FFp := AStream;
  Start;
end;

{ short forms with fewer parameters }
constructor TZipFile.CreateFromFile(const AFilename: string; Mode: Char;
  Compression: Integer);
begin
  Create(AFilename, Mode, Compression);
end;

constructor TZipFile.CreateFromStream(AStream: TStream; Mode: Char;
  Compression: Integer);
begin
  CreateStream(AStream, Mode, Compression);
end;

{ an archive in memory; the copy belongs to this object }
constructor TZipFile.CreateFromBytes(const Data: TByteArray);
var
  MS: TMemoryStream;
begin
  MS := TMemoryStream.Create;
  if Length(Data) > 0 then
    MS.WriteBuffer(Data[0], Length(Data));
  MS.Position := 0;
  try
    CreateStream(MS, 'r');
  except
    MS.Free;
    raise;
  end;
  FOwnStream := True;
end;

{ stable merge sort of infos by header offset (ByOffset) or by
  object address }
procedure SortInfos(var A: TZipInfoArray; ByOffset: Boolean);
var
  Tmp: TZipInfoArray;

  { is X before Y? }
  function Less(X, Y: TZipInfo): Boolean;
  begin
    if ByOffset then
      Result := X.HeaderOffset < Y.HeaderOffset
    else
      Result := PtrUInt(X) < PtrUInt(Y);
  end;

  { sort both halves, then merge them }
  procedure MergeSort(Lo, Hi: Integer);
  var
    Mid, I, J, K: Integer;
  begin
    if Hi - Lo < 1 then
      Exit;
    Mid := (Lo + Hi) div 2;
    MergeSort(Lo, Mid);
    MergeSort(Mid + 1, Hi);
    I := Lo;
    J := Mid + 1;
    K := Lo;
    while (I <= Mid) and (J <= Hi) do
    begin
      { equal ones keep their order: the left one goes first }
      if Less(A[J], A[I]) then
      begin
        Tmp[K] := A[J];
        Inc(J);
      end
      else
      begin
        Tmp[K] := A[I];
        Inc(I);
      end;
      Inc(K);
    end;
    while I <= Mid do
    begin
      Tmp[K] := A[I];
      Inc(I);
      Inc(K);
    end;
    while J <= Hi do
    begin
      Tmp[K] := A[J];
      Inc(J);
      Inc(K);
    end;
    { back into the array }
    for K := Lo to Hi do
      A[K] := Tmp[K];
  end;

begin
  Tmp := nil;
  SetLength(Tmp, Length(A));
  MergeSort(0, High(A));
end;

destructor TZipFile.Destroy;
var
  Sorted: TZipInfoArray;
  I, J: Integer;
  Tmp: TZipInfo;
begin
  { a destructor must not raise }
  try
    Close;
  except
    on E: Exception do
      ;
  end;
  { free each distinct info once }
  Sorted := Copy(FFileList, 0, FFileCount);
  { sorted by address the same objects are neighbours }
  SortInfos(Sorted, False);
  for I := 0 to High(Sorted) do
    if (I = 0) or (Sorted[I] <> Sorted[I - 1]) then
      Sorted[I].Free;
  FTellable.Free;
  if FOwnStream and (FRealFp <> nil) then
    FreeAndNil(FRealFp);
  inherited Destroy;
end;

{ the FNV-1a hash }
function NameHash(const S: string): UInt32;
var
  I: Integer;
begin
  Result := 2166136261;
  for I := 1 to Length(S) do
    Result := UInt32((QWord(Result xor Ord(S[I])) * 16777619) and $FFFFFFFF);
end;

{ a hash table with open addressing; a name that comes again gets the new
  entry }
procedure TZipFile.NameMapPut(const Key: string; Info: TZipInfo);
var
  Old: array of TZipNameSlot;
  I, Mask: Integer;
  H: UInt32;
begin
  { at most half full }
  if (FNameUsed + 1) * 2 > Length(FNameSlots) then
  begin
    Old := FNameSlots;
    FNameSlots := nil;
    if Length(Old) = 0 then
      SetLength(FNameSlots, 64)
    else
      SetLength(FNameSlots, Length(Old) * 2);
    FNameUsed := 0;
    { all entries move to the larger table }
    for I := 0 to High(Old) do
      if Old[I].Used then
        NameMapPut(Old[I].Key, Old[I].Info);
  end;
  Mask := Length(FNameSlots) - 1;
  H := NameHash(Key);
  I := Integer(H and UInt32(Mask));
  { look for the name or a free slot }
  while FNameSlots[I].Used and (FNameSlots[I].Key <> Key) do
    I := (I + 1) and Mask;
  if not FNameSlots[I].Used then
  begin
    FNameSlots[I].Used := True;
    FNameSlots[I].Key := Key;
    Inc(FNameUsed);
  end;
  FNameSlots[I].Info := Info;
end;

{ the list grows in steps of double size }
procedure TZipFile.AddToList(Info: TZipInfo);
begin
  if FFileCount = Length(FFileList) then
  begin
    if FFileCount = 0 then
      SetLength(FFileList, 16)
    else
      SetLength(FFileList, FFileCount * 2);
  end;
  FFileList[FFileCount] := Info;
  Inc(FFileCount);
  NameMapPut(Info.Filename, Info);
end;

function TZipFile.GetClosed: Boolean;
begin
  Result := FFp = nil;
end;

{ repr() }
function TZipFile.Repr: string;
begin
  Result := '<zipfile.ZipFile';
  if FFp <> nil then
  begin
    if FFilePassed then
      Result := Result + ' file=<' + FFp.ClassName + '>'
    else if FFilename <> '' then
      Result := Result + ' filename=' + PyStrRepr(FFilename);
    Result := Result + ' mode=' + PyStrRepr(FMode);
  end
  else
    Result := Result + ' [closed]';
  Result := Result + '>';
end;

{ a file name of the archive as UTF-8 }
function DecodeName(const Raw: string; Utf8: Boolean;
  const MetadataEncoding: string): string;
var
  I: Integer;
  Ascii: Boolean;
begin
  { ASCII decodes to itself in utf-8 and cp437 }
  Ascii := True;
  { most names are ASCII, which needs no work }
  for I := 1 to Length(Raw) do
    if Ord(Raw[I]) >= $80 then
    begin
      Ascii := False;
      Break;
    end;
  if Ascii and (Utf8 or (MetadataEncoding = '')) then
    Exit(Raw);
  { the flag of the entry, then the choice of the caller, then the old
    standard }
  if Utf8 then
    Result := CodecDecodeBytes(StrToBytes(Raw), 'utf-8', 'strict')
  else if MetadataEncoding <> '' then
    Result := CodecDecodeBytes(StrToBytes(Raw), MetadataEncoding,
      'strict')
  else
    Result := CodecDecodeBytes(StrToBytes(Raw), 'cp437', 'strict');
end;

{ read the list of the entries at the end of the file }
procedure TZipFile.RealGetContents;
var
  EndRec: TEndRec;
  Found: Boolean;
  SizeCd, OffsetCd, Concat, Total: Int64;
  Data, CentDir, RawName: string;
  P: Integer;
  X: TZipInfo;
  OrigFilenameCrc: UInt32;
  Flags, T, D, NameLen, ExtraLen, CommentLen: Integer;
  Sorted: TZipInfoArray;
  I, J: Integer;
  Tmp: TZipInfo;
  EndOffset: Int64;
begin
  { anything wrong here means that it is no archive }
  try
    Found := EndRecData(FFp, EndRec);
  except
    on E: Exception do
    begin
      if (E is EZipOSError) or (E is EStreamError) then
        { DOWNPORT: raise -> error code }
        raise EBadZipFile.Create('File is not a zip file');
      raise;
    end;
  end;
  if not Found then
    raise EBadZipFile.Create('File is not a zip file');
  SizeCd := EndRec.Size;
  OffsetCd := EndRec.Offset;
  FComment := EndRec.Comment;
  { bytes that were put in front of the archive, as for a program that unpacks
    itself }
  Concat := EndRec.Location - SizeCd - OffsetCd;
  FStartDir := OffsetCd + Concat;
  if FStartDir < 0 then
    raise EBadZipFile.Create('Bad offset for central directory');
  FFp.Position := FStartDir;
  Data := StreamRead(FFp, SizeCd);
  P := 1;
  Total := 0;
  { one entry each time round }
  while Total < SizeCd do
  begin
    CentDir := Copy(Data, P, sizeCentralDir);
    P := P + Length(CentDir);
    if Length(CentDir) <> sizeCentralDir then
      raise EBadZipFile.Create('Truncated central directory');
    if Copy(CentDir, 1, 4) <> stringCentralDir then
      raise EBadZipFile.Create('Bad magic number for central directory');
    { the lengths of the three parts that follow }
    NameLen := U16(CentDir, 29);
    ExtraLen := U16(CentDir, 31);
    CommentLen := U16(CentDir, 33);
    RawName := Copy(Data, P, NameLen);
    P := P + Length(RawName);
    OrigFilenameCrc := Crc32Str(RawName);
    Flags := U16(CentDir, 9);
    X := TZipInfo.Create(DecodeName(RawName,
      (Flags and _MASK_UTF_FILENAME) <> 0, FMetadataEncoding));
    try
      X.Extra := Copy(Data, P, ExtraLen);
      P := P + Length(X.Extra);
      X.Comment := Copy(Data, P, CommentLen);
      P := P + Length(X.Comment);
      { the numbers from their places in the record }
      X.HeaderOffset := U32(CentDir, 43);
      X.CreateVersion := Ord(CentDir[5]);
      X.CreateSystem := Ord(CentDir[6]);
      X.ExtractVersion := Ord(CentDir[7]);
      X.Reserved := Ord(CentDir[8]);
      X.FlagBits := Flags;
      X.CompressType := U16(CentDir, 11);
      T := U16(CentDir, 13);
      D := U16(CentDir, 15);
      X.CRC := UInt32(U32(CentDir, 17));
      X.CompressSize := U32(CentDir, 21);
      X.FileSize := U32(CentDir, 25);
      { made for a newer reader; the number has one decimal }
      if X.ExtractVersion > MAX_EXTRACT_VERSION then
        raise EZipNotImplementedError.Create('zip file version ' +
          FormatFloat('0.0', X.ExtractVersion / 10,
          DefaultFormatSettings));
      X.Volume := U16(CentDir, 35);
      X.InternalAttr := U16(CentDir, 37);
      X.ExternalAttr := UInt32(U32(CentDir, 39));
      X.RawTime := T;
      { unpack the date and the time of DOS }
      X.Year := (D shr 9) + 1980;
      X.Month := (D shr 5) and $F;
      X.Day := D and $1F;
      X.Hour := T shr 11;
      X.Minute := (T shr 5) and $3F;
      X.Second := (T and $1F) * 2;
      X.DecodeExtra(OrigFilenameCrc);
      { count from the start of the file }
      X.HeaderOffset := X.HeaderOffset + Concat;
    except
      X.Free;
      raise;
    end;
    AddToList(X);
    Total := Total + sizeCentralDir + NameLen + ExtraLen + CommentLen;
  end;
  { _end_offset over the entries sorted by header_offset }
  Sorted := Copy(FFileList, 0, FFileCount);
  SortInfos(Sorted, True);
  { an entry may reach up to the next one; used against zip bombs }
  EndOffset := FStartDir;
  for I := High(Sorted) downto 0 do
  begin
    Sorted[I].EndOffset := EndOffset;
    EndOffset := Sorted[I].HeaderOffset;
  end;
end;

{ namelist() }
procedure TZipFile.NameList(out Names: TStringArray);
var
  I: Integer;
begin
  Names := nil;
  SetLength(Names, FFileCount);
  for I := 0 to FFileCount - 1 do
    Names[I] := FFileList[I].Filename;
end;

{ infolist(); the entries still belong to the archive }
procedure TZipFile.InfoList(out Infos: TZipInfoArray);
begin
  Infos := Copy(FFileList, 0, FFileCount);
end;

function TZipFile.Count: Integer;
begin
  Result := FFileCount;
end;

{ the newest ones are the most likely, so start at the end }
function TZipFile.Owns(Info: TZipInfo): Boolean;
var
  I: Integer;
begin
  for I := FFileCount - 1 downto 0 do
    if FFileList[I] = Info then
      Exit(True);
  Result := False;
end;

{ W counts characters, as in Python }
function PadRight(const S: string; W: Integer): string;
var
  C: Char;
begin
  for C in S do
    { count the first bytes of the characters only }
    if (Ord(C) and $C0) <> $80 then
      Dec(W);
  Result := S;
  if W > 0 then
    Result := S + StringOfChar(' ', W);
end;

function PadLeft(const S: string; W: Integer): string;
begin
  Result := S;
  while Length(Result) < W do
    Result := ' ' + Result;
end;

{ printdir(), as text }
function TZipFile.PrintDir: string;
var
  I: Integer;
  Z: TZipInfo;
begin
  Result := PadRight('File Name', 46) + ' ' + PadLeft('Modified    ', 19) +
    ' ' + PadLeft('Size', 12) + #10;
  for I := 0 to FFileCount - 1 do
  begin
    Z := FFileList[I];
    Result := Result + PadRight(Z.Filename, 46) + ' ' +
      Format('%d-%.2d-%.2d %.2d:%.2d:%.2d', [Z.Year, Z.Month, Z.Day,
      Z.Hour, Z.Minute, Z.Second]) + ' ' +
      PadLeft(IntToStr(Z.FileSize), 12) + #10;
  end;
end;

{ testzip(): the first bad entry, or '' }
function TZipFile.TestZip: string;
var
  I: Integer;
  F: TZipExtFile;
begin
  for I := 0 to FFileCount - 1 do
  begin
    try
      F := Open(FFileList[I].Filename);
      { reading to the end checks the sum }
      try
        while F.Read(1 shl 20) <> '' do
          ;
      finally
        F.Free;
      end;
    except
      on EBadZipFile do
        Exit(FFileList[I].Filename);
    end;
  end;
  Result := '';
end;

{ getinfo(); of several entries with one name the last }
{ NameToInfo.get(Name) }
function TZipFile.FindName(const Name: string): TZipInfo;
var
  I, Mask: Integer;
begin
  Result := nil;
  if Length(FNameSlots) > 0 then
  begin
    Mask := Length(FNameSlots) - 1;
    I := Integer(NameHash(Name) and UInt32(Mask));
    while FNameSlots[I].Used do
    begin
      if FNameSlots[I].Key = Name then
        Exit(FNameSlots[I].Info);
      I := (I + 1) and Mask;
    end;
  end;
end;

function TZipFile.GetInfo(const Name: string): TZipInfo;
begin
  Result := FindName(Name);
  if Result = nil then
    { DOWNPORT: raise -> error code }
    raise EZipKeyError.Create('There is no item named ' + PyStrRepr(Name) +
      ' in the archive');
end;

{ for all entries that are read without a password of their own }
procedure TZipFile.SetPassword(const Pwd: string);
begin
  FPwd := Pwd;
end;

procedure TZipFile.SetComment(const AComment: string);
begin
  { longer than the field can say: cut it }
  if Length(AComment) > ZIP_MAX_COMMENT then
  begin
    WarnUser('Archive comment is too long; truncating to ' +
      IntToStr(ZIP_MAX_COMMENT) + ' bytes');
    FComment := Copy(AComment, 1, ZIP_MAX_COMMENT);
  end
  else
    FComment := AComment;
  { so that Close writes it }
  FDidModify := True;
end;

{ read() by name, and by entry }
function TZipFile.Read(const Name: string; const Pwd: string): TByteArray;
var
  F: TZipExtFile;
begin
  F := Open(Name, Pwd);
  try
    Result := StrToBytes(F.Read);
  finally
    F.Free;
  end;
end;

function TZipFile.ReadInfo(Info: TZipInfo; const Pwd: string): TByteArray;
var
  F: TZipExtFile;
begin
  F := OpenInfo(Info, Pwd);
  try
    Result := StrToBytes(F.Read);
  finally
    F.Free;
  end;
end;

{ the same without a password }
function TZipFile.ReadBytes(const Name: string): TByteArray;
begin
  Result := Read(Name);
end;

function TZipFile.ReadBytesInfo(const Info: TZipInfo): TByteArray;
begin
  Result := ReadInfo(Info);
end;

{ open() for reading, by name }
function TZipFile.Open(const Name: string; const Pwd: string): TZipExtFile;
begin
  if FFp = nil then
    raise EZipValueError.Create(
      'Attempt to use ZIP archive that was already closed');
  Result := OpenInfo(GetInfo(Name), Pwd, PyStrRepr(Name));
end;

{ the header in front of the data must fit the list at the end }
function TZipFile.OpenInfo(ZInfo: TZipInfo; const Pwd: string;
  const NameRepr: string): TZipExtFile;
var
  ZefFile: TZipSharedFile;
  FHeader, FName, FNameStr, APwd: string;
  NameR: string;
begin
  if FFp = nil then
    raise EZipValueError.Create(
      'Attempt to use ZIP archive that was already closed');
  if FWriting then
    raise EZipValueError.Create('Can''t read from the ZIP file while ' +
      'there is an open writing handle on it. Close the writing handle ' +
      'before trying to read.');
  { the text for the messages }
  if NameRepr = '' then
    NameR := ZInfo.Repr
  else
    NameR := NameRepr;
  { one more user of the file }
  Inc(FFileRefCnt);
  ZefFile := TZipSharedFile.Create(Self, ZInfo.HeaderOffset);
  try
    FHeader := ZefFile.Read(sizeFileHeader);
    if Length(FHeader) <> sizeFileHeader then
      raise EBadZipFile.Create('Truncated file header');
    if Copy(FHeader, 1, 4) <> stringFileHeader then
      raise EBadZipFile.Create('Bad magic number for file header');
    { the name; the extra data is skipped }
    FName := ZefFile.Read(U16(FHeader, 27));
    if U16(FHeader, 29) <> 0 then
      ZefFile.Seek(U16(FHeader, 29), 1);
    if (ZInfo.FlagBits and _MASK_COMPRESSED_PATCH) <> 0 then
      raise EZipNotImplementedError.Create(
        'compressed patched data (flag bit 5)');
    if (ZInfo.FlagBits and _MASK_STRONG_ENCRYPTION) <> 0 then
      raise EZipNotImplementedError.Create('strong encryption (flag bit 6)');
    FNameStr := DecodeName(FName,
      (U16(FHeader, 7) and _MASK_UTF_FILENAME) <> 0, FMetadataEncoding);
    if FNameStr <> ZInfo.OrigFilename then
      raise EBadZipFile.Create('File name in directory ' +
        PyStrRepr(ZInfo.OrigFilename) + ' and header ' +
        PyBytesRepr(FName) + ' differ.');
    { the data must not reach into the next entry }
    if (ZInfo.EndOffset >= 0) and
      (ZefFile.Tell + ZInfo.CompressSize > ZInfo.EndOffset) then
    begin
      if ZInfo.EndOffset = ZInfo.HeaderOffset then
        WarnUser('Overlapped entries: ' + PyStrRepr(ZInfo.OrigFilename) +
          ' (possible zip bomb)')
      else
        raise EBadZipFile.Create('Overlapped entries: ' +
          PyStrRepr(ZInfo.OrigFilename) + ' (possible zip bomb)');
    end;
    APwd := Pwd;
    if (ZInfo.FlagBits and _MASK_ENCRYPTED) <> 0 then
    begin
      { the password of this call, or the one of the archive }
      if APwd = '' then
        APwd := FPwd;
      if APwd = '' then
        raise EZipRuntimeError.Create('File ' + NameR +
          ' is encrypted, password required for extraction');
    end
    else
      APwd := '';
    Result := TZipExtFile.Create(ZefFile, 'r', ZInfo, APwd, True);
  { give the file back }
  except
    ZefFile.Close;
    ZefFile.Free;
    raise;
  end;
end;

{ open(name, 'w') }
function TZipFile.OpenWrite(const Name: string;
  ForceZip64: Boolean): TZipWriteFile;
var
  ZInfo: TZipInfo;
begin
  if FFp = nil then
    raise EZipValueError.Create(
      'Attempt to use ZIP archive that was already closed');
  ZInfo := TZipInfo.Create(Name);
  ZInfo.CompressType := FCompression;
  ZInfo.CompressLevel := FCompressLevel;
  try
    Result := OpenToWrite(ZInfo, ForceZip64);
  except
    ZInfo.Free;
    raise;
  end;
end;

{ the same for an entry that the caller made }
function TZipFile.OpenWriteInfo(ZInfo: TZipInfo;
  ForceZip64: Boolean): TZipWriteFile;
begin
  if FFp = nil then
    raise EZipValueError.Create(
      'Attempt to use ZIP archive that was already closed');
  Result := OpenToWrite(ZInfo, ForceZip64);
end;

{ write the first header and give the writer }
function TZipFile.OpenToWrite(ZInfo: TZipInfo;
  ForceZip64: Boolean): TZipWriteFile;
var
  Zip64: Boolean;
begin
  if ForceZip64 and not FAllowZip64 then
    raise EZipValueError.Create('force_zip64 is True, but allowZip64 ' +
      'was False when opening the ZIP file.');
  if FWriting then
    raise EZipValueError.Create('Can''t write to the ZIP file while ' +
      'there is another write handle open on it. Close the first handle ' +
      'before opening another.');
  { filled in when the writer is closed }
  ZInfo.CompressSize := 0;
  ZInfo.CRC := 0;
  ZInfo.FlagBits := 0;
  if ZInfo.CompressType = ZIP_LZMA then
    { the data has a mark at its end }
    ZInfo.FlagBits := ZInfo.FlagBits or _MASK_COMPRESS_OPTION_1;
  if not FSeekable then
    ZInfo.FlagBits := ZInfo.FlagBits or _MASK_USE_DATA_DESCRIPTOR;
  { no rights given: 600, only for the owner }
  if ZInfo.ExternalAttr = 0 then
    ZInfo.ExternalAttr := UInt32($180) shl 16;
  { packed data can be a little larger than the plain data }
  Zip64 := ForceZip64 or (ZInfo.FileSize * 1.05 > ZIP64_LIMIT);
  if (not FAllowZip64) and Zip64 then
    raise ELargeZipFile.Create('Filesize would require ZIP64 extensions');
  if FSeekable then
    { the new entry goes where the old list was }
    FFp.Position := FStartDir;
  ZInfo.HeaderOffset := FFp.Position;
  WriteCheck(ZInfo);
  FDidModify := True;
  StreamWrite(FFp, ZInfo.FileHeader(Ord(Zip64)));
  FWriting := True;
  try
    Result := TZipWriteFile.Create(Self, ZInfo, Zip64);
  except
    { The __del__ of the half-made file closes it: nothing is written }
    FWriting := False;
    raise;
  end;
end;

{ extract() by name, and by entry; gives the path of the new file }
function TZipFile.Extract(const Member: string; const Path: string;
  const Pwd: string): string;
begin
  Result := ExtractInfo(GetInfo(Member), Path, Pwd);
end;

function TZipFile.ExtractInfo(Member: TZipInfo; const Path: string;
  const Pwd: string): string;
var
  P: string;
begin
  { the current directory }
  if Path = '' then
    P := GetCurrentDir
  else
    P := Path;
  Result := ExtractMember(Member, P, Pwd);
end;

{ extractall() }
procedure TZipFile.ExtractAll(const Path: string; const Pwd: string);
var
  Names: TStringArray;
begin
  NameList(Names);
  ExtractAllMembers(Names, Path, Pwd);
end;

procedure TZipFile.ExtractAllMembers(const Members: array of string;
  const Path: string; const Pwd: string);
var
  P: string;
  I: Integer;
begin
  if Path = '' then
    P := GetCurrentDir
  else
    P := Path;
  for I := 0 to High(Members) do
    ExtractMember(GetInfo(Members[I]), P, Pwd);
end;

{ a name that Windows can use: no reserved characters, no points or spaces at
  the end }
class function TZipFile.SanitizeWindowsName(const ArcName: string;
  PathSep: Char): string;
var
  A, Part: string;
  I, Beg: Integer;
  Parts: TStringArray;
begin
  A := ArcName;
  for I := 1 to Length(A) do
    if Pos(A[I], ':<>|"?*') > 0 then
      A[I] := '_';
  Parts := nil;
  Beg := 1;
  { one part of the path after the other }
  for I := 1 to Length(A) + 1 do
    if (I > Length(A)) or (A[I] = PathSep) then
    begin
      Part := Copy(A, Beg, I - Beg);
      while (Part <> '') and (Part[Length(Part)] in [' ', '.']) do
        Delete(Part, Length(Part), 1);
      if Part <> '' then
      begin
        SetLength(Parts, Length(Parts) + 1);
        Parts[High(Parts)] := Part;
      end;
      Beg := I + 1;
    end;
  { parts without a letter are gone }
  Result := '';
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      Result := Result + PathSep;
    Result := Result + Parts[I];
  end;
end;

{ write one entry to disk; the name can never lead out of TargetPath }
function TZipFile.ExtractMember(Member: TZipInfo; const TargetPath: string;
  const Pwd: string): string;
var
  ArcName, Part, Joined, UpperDirs, Target: string;
  Sep: Char;
  I, Beg: Integer;
  Source: TZipExtFile;
  Dest: TFileStream;
  Buf: string;
begin
  Sep := HostPath.Sep;
  ArcName := StringReplace(Member.Filename, '/', Sep, [rfReplaceAll]);
  if HostPath.AltSep <> #0 then
    ArcName := StringReplace(ArcName, HostPath.AltSep, Sep, [rfReplaceAll]);
  { no drive }
  ArcName := HostPath.SplitDrive(ArcName).Tail;
  Joined := '';
  Beg := 1;
  for I := 1 to Length(ArcName) + 1 do
    if (I > Length(ArcName)) or (ArcName[I] = Sep) then
    begin
      Part := Copy(ArcName, Beg, I - Beg);
      { drop empty parts and those that go to this or the upper directory }
      if (Part <> '') and (Part <> HostPath.CurDirStr) and
        (Part <> HostPath.ParDirStr) then
      begin
        if Joined <> '' then
          Joined := Joined + Sep;
        Joined := Joined + Part;
      end;
      Beg := I + 1;
    end;
  ArcName := Joined;
  { only Windows has the reserved characters }
  if Sep = '\' then
    ArcName := SanitizeWindowsName(ArcName, Sep);
  if (ArcName = '') and not Member.IsDir then
    raise EZipValueError.Create('Empty filename.');
  Target := HostPath.NormPath(HostPath.Join([TargetPath, ArcName]));
  { make the directories above }
  UpperDirs := HostPath.DirName(Target);
  if (UpperDirs <> '') and not HostPath.Exists(UpperDirs) then
    if not ForceDirectories(UpperDirs) then
      raise EZipOSError.Create(OsErrorText(UpperDirs, 13,
        'Permission denied'));
  if Member.IsDir then
  begin
    if not HostPath.IsDir(Target) then
      if not CreateDir(Target) then
        raise EZipOSError.Create(OsErrorText(Target, 17, 'File exists'));
    Exit(Target);
  end;
  Source := OpenInfo(Member, Pwd);
  try
    Dest := TFileStream.Create(Target, fmCreate or fmShareDenyNone);
    try
      { in pieces, so that large files need little memory }
      repeat
        Buf := Source.Read(64 * 1024);
        StreamWrite(Dest, Buf);
      until Buf = '';
    finally
      Dest.Free;
    end;
  finally
    Source.Free;
  end;
  Result := Target;
end;

{ can this entry be written? }
procedure TZipFile.WriteCheck(ZInfo: TZipInfo);
var
  RequiresZip64: string;
begin
  if FindName(ZInfo.Filename) <> nil then
    WarnUser('Duplicate name: ' + PyStrRepr(ZInfo.Filename));
  if not (FMode in ['w', 'x', 'a']) then
    raise EZipValueError.Create('write() requires mode ''w'', ''x'', or ''a''');
  if FFp = nil then
    raise EZipValueError.Create(
      'Attempt to write ZIP archive that was already closed');
  CheckCompression(ZInfo.CompressType);
  if not FAllowZip64 then
  begin
    { without ZIP64 three numbers have a limit }
    RequiresZip64 := '';
    if FFileCount >= ZIP_FILECOUNT_LIMIT then
      RequiresZip64 := 'Files count'
    else if ZInfo.FileSize > ZIP64_LIMIT then
      RequiresZip64 := 'Filesize'
    else if ZInfo.HeaderOffset > ZIP64_LIMIT then
      RequiresZip64 := 'Zipfile size';
    if RequiresZip64 <> '' then
      raise ELargeZipFile.Create(RequiresZip64 +
        ' would require ZIP64 extensions');
  end;
end;

{ write() for a file or a directory on disk }
procedure TZipFile.Write(const AFilename: string; const ArcName: string;
  CompressType: Integer; CompressLevel: Integer);
var
  ZInfo: TZipInfo;
  Src: TFileStream;
  Dest: TZipWriteFile;
  Buf: string;
begin
  if FFp = nil then
    raise EZipValueError.Create(
      'Attempt to write to ZIP archive that was already closed');
  if FWriting then
    raise EZipValueError.Create(
      'Can''t write to ZIP archive while an open writing handle exists');
  ZInfo := TZipInfo.FromFile(AFilename, ArcName, FStrictTimestamps);
  if ZInfo.IsDir then
  begin
    ZInfo.CompressSize := 0;
    ZInfo.CRC := 0;
    try
      MkDirInfo(ZInfo);
    except
      { free it, unless the archive has it already }
      if (FFileCount = 0) or (FFileList[FFileCount - 1] <> ZInfo) then
        ZInfo.Free;
      raise;
    end;
  end
  else
  begin
    { what the call says, or else the default of the archive }
    if CompressType >= 0 then
      ZInfo.CompressType := CompressType
    else
      ZInfo.CompressType := FCompression;
    if CompressLevel <> ZIP_LEVEL_NONE then
      ZInfo.CompressLevel := CompressLevel
    else
      ZInfo.CompressLevel := FCompressLevel;
    Src := nil;
    Dest := nil;
    try
      Src := TFileStream.Create(AFilename, fmOpenRead or fmShareDenyNone);
      Dest := OpenWriteInfo(ZInfo);
      { copy in small pieces }
      repeat
        Buf := StreamRead(Src, 1024 * 8);
        if Buf <> '' then
          Dest.Write(Buf);
      until Buf = '';
      Dest.Close;
    except
      if Dest <> nil then
      begin
        { the entry stays unfinished }
        FWriting := False;
        Dest.Free;
        Dest := nil;
      end;
      Src.Free;
      Src := nil;
      if (FFileCount = 0) or (FFileList[FFileCount - 1] <> ZInfo) then
        ZInfo.Free;
      raise;
    end;
    Dest.Free;
    Src.Free;
  end;
end;

{ a short form }
procedure TZipFile.WriteFile(const RealPath: string; const ArcName: string);
begin
  Write(RealPath, ArcName);
end;

{ writestr() with a name: the time is now }
procedure TZipFile.WriteStr(const ArcName: string; const Data: TByteArray;
  CompressType: Integer; CompressLevel: Integer);
var
  ZInfo: TZipInfo;
  Y, Mo, D, H, Mi, S, Ms: Word;
begin
  DecodeDateTime(Now, Y, Mo, D, H, Mi, S, Ms);
  ZInfo := TZipInfo.CreateDT(ArcName, Y, Mo, D, H, Mi, S);
  ZInfo.CompressType := FCompression;
  ZInfo.CompressLevel := FCompressLevel;
  if EndsWith(ZInfo.Filename, '/') then
  begin
    { a directory: 775 and the attribute of DOS }
    ZInfo.ExternalAttr := UInt32($41FD) shl 16;
    ZInfo.ExternalAttr := ZInfo.ExternalAttr or $10;
  end
  else
    ZInfo.ExternalAttr := UInt32($180) shl 16;
  try
    WriteStrInfo(ZInfo, Data, CompressType, CompressLevel);
  except
    if (FFileCount = 0) or (FFileList[FFileCount - 1] <> ZInfo) then
      ZInfo.Free;
    raise;
  end;
end;

{ the same for an entry that the caller made }
procedure TZipFile.WriteStrInfo(ZInfo: TZipInfo; const Data: TByteArray;
  CompressType: Integer; CompressLevel: Integer);
var
  Dest: TZipWriteFile;
begin
  if FFp = nil then
    raise EZipValueError.Create(
      'Attempt to write to ZIP archive that was already closed');
  if FWriting then
    raise EZipValueError.Create(
      'Can''t write to ZIP archive while an open writing handle exists.');
  if CompressType >= 0 then
    ZInfo.CompressType := CompressType;
  if CompressLevel <> ZIP_LEVEL_NONE then
    ZInfo.CompressLevel := CompressLevel;
  ZInfo.FileSize := Length(Data);
  Dest := OpenWriteInfo(ZInfo);
  try
    Dest.Write(BytesToStr(Data));
    Dest.Close;
  finally
    if FWriting then
      FWriting := False;
    Dest.Free;
  end;
end;

{ mkdir() with a name }
procedure TZipFile.MkDir(const DirectoryName: string; Mode: Integer);
var
  Name: string;
  ZInfo: TZipInfo;
begin
  Name := DirectoryName;
  { a directory ends with a slash }
  if not EndsWith(Name, '/') then
    Name := Name + '/';
  ZInfo := TZipInfo.Create(Name);
  ZInfo.CompressSize := 0;
  ZInfo.CRC := 0;
  { the upper half: a directory with these rights }
  ZInfo.ExternalAttr := UInt32(($4000 or Mode) and $FFFF) shl 16;
  ZInfo.FileSize := 0;
  ZInfo.ExternalAttr := ZInfo.ExternalAttr or $10;
  try
    MkDirInfo(ZInfo);
  except
    if (FFileCount = 0) or (FFileList[FFileCount - 1] <> ZInfo) then
      ZInfo.Free;
    raise;
  end;
end;

{ only a header, there is no data }
procedure TZipFile.MkDirInfo(ZInfo: TZipInfo);
begin
  if not ZInfo.IsDir then
    raise EZipValueError.Create(
      'The given ZipInfo does not describe a directory');
  if FFp = nil then
    raise EZipValueError.Create(
      'Attempt to write ZIP archive that was already closed');
  if FSeekable then
    FFp.Position := FStartDir;
  ZInfo.HeaderOffset := FFp.Position;
  if ZInfo.CompressType = ZIP_LZMA then
    ZInfo.FlagBits := ZInfo.FlagBits or _MASK_COMPRESS_OPTION_1;
  WriteCheck(ZInfo);
  FDidModify := True;
  AddToList(ZInfo);
  StreamWrite(FFp, ZInfo.FileHeader(0));
  FStartDir := FFp.Position;
end;

{ write the list at the end, if anything changed }
procedure TZipFile.Close;
begin
  if FFp = nil then
    Exit;
  { an entry is still being written }
  if FWriting then
    raise EZipValueError.Create('Can''t close the ZIP file while there ' +
      'is an open writing handle on it. Close the writing handle before ' +
      'closing the zip.');
  try
    { the list goes behind the last entry }
    if (FMode in ['w', 'x', 'a']) and FDidModify then
    begin
      if FSeekable then
        FFp.Position := FStartDir;
      WriteEndRecord;
    end;
  finally
    { from now on closed; readers may still use the file }
    FFp := nil;
    FpClose;
  end;
end;

{ _fpclose }
procedure TZipFile.FpClose;
begin
  if FFileRefCnt > 0 then
    Dec(FFileRefCnt);
  if (FFileRefCnt = 0) and FOwnStream then
    FreeAndNil(FRealFp);
end;

{ _write_end_record(): one record for each entry, then the end record }
procedure TZipFile.WriteEndRecord;
var
  I: Integer;
  ZInfo: TZipInfo;
  DosDate, DosTime: Integer;
  ExtraVals: array of Int64;
  FileSize, CompressSize, HeaderOffset: Int64;
  ExtraData, CentDir, AName: string;
  MinVersion, ExtractVersion, CreateVersion, AFlagBits, K: Integer;
  Pos2, CentDirCount, CentDirSize, CentDirOffset: Int64;
  RequiresZip64: string;
begin
  for I := 0 to FFileCount - 1 do
  begin
    ZInfo := FFileList[I];
    DosDate := ((ZInfo.Year - 1980) shl 9) or (ZInfo.Month shl 5) or ZInfo.Day;
    DosTime := (ZInfo.Hour shl 11) or (ZInfo.Minute shl 5) or
      (ZInfo.Second div 2);
    ExtraVals := nil;
    { numbers that need more than 32 bits go into an extra field }
    if (ZInfo.FileSize > ZIP64_LIMIT) or
      (ZInfo.CompressSize > ZIP64_LIMIT) then
    begin
      SetLength(ExtraVals, 2);
      ExtraVals[0] := ZInfo.FileSize;
      ExtraVals[1] := ZInfo.CompressSize;
      FileSize := $FFFFFFFF;
      CompressSize := $FFFFFFFF;
    end
    else
    begin
      FileSize := ZInfo.FileSize;
      CompressSize := ZInfo.CompressSize;
    end;
    if ZInfo.HeaderOffset > ZIP64_LIMIT then
    begin
      SetLength(ExtraVals, Length(ExtraVals) + 1);
      ExtraVals[High(ExtraVals)] := ZInfo.HeaderOffset;
      HeaderOffset := $FFFFFFFF;
    end
    else
      HeaderOffset := ZInfo.HeaderOffset;
    ExtraData := ZInfo.Extra;
    MinVersion := 0;
    if Length(ExtraVals) > 0 then
    begin
      { an old field of this kind is replaced }
      ExtraData := StripExtra(ExtraData, [1]);
      CentDir := P16(1) + P16(8 * Length(ExtraVals));
      for K := 0 to High(ExtraVals) do
        CentDir := CentDir + P64(ExtraVals[K]);
      ExtraData := CentDir + ExtraData;
      MinVersion := ZIP64_VERSION;
    end;
    if ZInfo.CompressType = ZIP_BZIP2 then
      MinVersion := Max(BZIP2_VERSION, MinVersion)
    else if ZInfo.CompressType = ZIP_LZMA then
      MinVersion := Max(LZMA_VERSION, MinVersion);
    ExtractVersion := Max(MinVersion, ZInfo.ExtractVersion);
    CreateVersion := Max(MinVersion, ZInfo.CreateVersion);
    ZInfo.EncodeFilenameFlags(AName, AFlagBits);
    CentDir := stringCentralDir + P8(CreateVersion) +
      P8(ZInfo.CreateSystem) + P8(ExtractVersion) + P8(ZInfo.Reserved) +
      P16(AFlagBits) + P16(ZInfo.CompressType) + P16(DosTime) +
      { the comment, the disk, the attributes and the place follow }
      P16(DosDate) + P32(ZInfo.CRC) + P32(CompressSize) + P32(FileSize) +
      P16(Length(AName)) + P16(Length(ExtraData)) +
      P16(Length(ZInfo.Comment)) + P16(0) + P16(ZInfo.InternalAttr) +
      P32(ZInfo.ExternalAttr) + P32(HeaderOffset);
    StreamWrite(FFp, CentDir);
    StreamWrite(FFp, AName);
    StreamWrite(FFp, ExtraData);
    StreamWrite(FFp, ZInfo.Comment);
  end;
  Pos2 := FFp.Position;
  CentDirCount := FFileCount;
  CentDirSize := Pos2 - FStartDir;
  CentDirOffset := FStartDir;
  { the same question for the whole archive }
  RequiresZip64 := '';
  if CentDirCount > ZIP_FILECOUNT_LIMIT then
    RequiresZip64 := 'Files count'
  else if CentDirOffset > ZIP64_LIMIT then
    RequiresZip64 := 'Central directory offset'
  else if CentDirSize > ZIP64_LIMIT then
    RequiresZip64 := 'Central directory size';
  if RequiresZip64 <> '' then
  begin
    if not FAllowZip64 then
      raise ELargeZipFile.Create(RequiresZip64 +
        ' would require ZIP64 extensions');
    { the long record, the locator that leads to it, and short numbers that
      say so }
    StreamWrite(FFp, stringEndArchive64 + P64(sizeEndCentDir64 - 12) +
      P16(45) + P16(45) + P32(0) + P32(0) + P64(CentDirCount) +
      P64(CentDirCount) + P64(CentDirSize) + P64(CentDirOffset));
    StreamWrite(FFp, stringEndArchive64Locator + P32(0) + P64(Pos2) +
      P32(1));
    CentDirCount := Min64(CentDirCount, $FFFF);
    CentDirSize := Min64(CentDirSize, $FFFFFFFF);
    CentDirOffset := Min64(CentDirOffset, $FFFFFFFF);
  end;
  StreamWrite(FFp, stringEndArchive + P16(0) + P16(0) + P16(CentDirCount) +
    P16(CentDirCount) + P32(CentDirSize) + P32(CentDirOffset) +
    P16(Length(FComment)));
  StreamWrite(FFp, FComment);
  { the old list may have been longer }
  if FMode = 'a' then
    FFp.Size := FFp.Position;
end;

{ ---- main ---- }

{ sorted(os.listdir(Path)) }
function SortedDir(const Path: string): TStringArray;
var
  Rec: TSearchRec;
  L: TStringList;
  I: Integer;
begin
  L := TStringList.Create;
  try
    L.CaseSensitive := True;
    L.UseLocale := False;
    if FindFirst(IncludeTrailingPathDelimiter(Path) + '*',
      faAnyFile, Rec) = 0 then
      repeat
        if (Rec.Name <> '.') and (Rec.Name <> '..') then
          L.Add(Rec.Name);
      until FindNext(Rec) <> 0;
    SysUtils.FindClose(Rec);
    L.Sort;
    Result := nil;
    SetLength(Result, L.Count);
    for I := 0 to L.Count - 1 do
      Result[I] := L[I];
  finally
    L.Free;
  end;
end;

{ a file, or a directory with all that is in it }
procedure AddToZip(Zip: TZipFile; const Path, ZipPath: string);
var
  Name: string;
begin
  if HostPath.IsDir(Path) then
  begin
    { the top directory has no entry of its own when its name is empty }
    if ZipPath <> '' then
      Zip.Write(Path, ZipPath);
    for Name in SortedDir(Path) do
      AddToZip(Zip, HostPath.Join([Path, Name]),
        HostPath.Join([ZipPath, Name]));
  end
  else if HostPath.IsFile(Path) then
    Zip.Write(Path, ZipPath, ZIP_DEFLATED);
  { else: ignore }
end;

{ what the command line of zipfile does; Text gets the output }
function ZipFileCommand(const Args: array of string; var Text: string;
  out ErrorText: string): Integer;
var
  Parser: TArgumentParser;
  Options: TParsedArguments;
  Group: TMutuallyExclusiveGroup;
  A: TArgument;
  List, Names: TStringArray;
  Zip: TZipFile;
  Encoding, BadFile, ZipPath: string;
  I: Integer;

  { open for reading with the encoding of the names }
  function OpenZip(const FileName: string): TZipFile;
  begin
    Result := TZipFile.Create(FileName, 'r', ZIP_STORED, True,
      ZIP_LEVEL_NONE, True, Encoding);
  end;

begin
  Result := 0;
  ErrorText := '';
  List := nil;
  SetLength(List, Length(Args));
  for I := 0 to High(Args) do
    List[I] := Args[I];
  Options := nil;
  Zip := nil;
  Parser := TArgumentParser.Create('zipfile.py');
  try
    Parser.Description :=
      'A simple command-line interface for zipfile module.';
    { exactly one of these four must be given }
    Group := Parser.AddMutuallyExclusiveGroup(True);
    A := Group.AddArgument(['-l', '--list']);
    A.Metavar := '<zipfile>';
    A.HelpText := 'Show listing of a zipfile';
    A := Group.AddArgument(['-e', '--extract']);
    { two values: the archive and the directory }
    A.Nargs := anCount;
    A.NargsCount := 2;
    A.Metavars := ['<zipfile>', '<output_dir>'];
    A.HelpText := 'Extract zipfile into target dir';
    A := Group.AddArgument(['-c', '--create']);
    { the archive and at least one file }
    A.Nargs := anOneOrMore;
    A.Metavars := ['<name>', '<file>'];
    A.HelpText := 'Create zipfile from sources';
    A := Group.AddArgument(['-t', '--test']);
    A.Metavar := '<zipfile>';
    A.HelpText := 'Test if a zipfile is valid';
    A := Parser.AddArgument('--metadata-encoding');
    A.Metavar := '<encoding>';
    A.HelpText := 'Specify encoding of member names for -l, -e and -t';

    Options := Parser.ParseArgs(List);
    Encoding := Options.GetString('metadata_encoding');

    { -t }
    if Options.IsSet('test') then
    begin
      Zip := OpenZip(Options.GetString('test'));
      BadFile := Zip.TestZip;
      if BadFile <> '' then
        Text := Text + 'The following enclosed file is corrupted: ' +
          StringX.PythonReprStr(BadFile) + #10;
      Text := Text + 'Done testing'#10;
    end
    { -l }
    else if Options.IsSet('list') then
    begin
      Zip := OpenZip(Options.GetString('list'));
      Text := Text + Zip.PrintDir;
    end
    { -e }
    else if Options.IsSet('extract') then
    begin
      Names := Options.GetList('extract');
      Zip := OpenZip(Names[0]);
      Zip.ExtractAll(Names[1]);
    end
    else
    begin
      { -c; names are always written in UTF-8 }
      if Encoding <> '' then
      begin
        ErrorText := 'Non-conforming encodings not supported with -c.'#10;
        Exit(1);
      end;
      Names := Options.GetList('create');
      Zip := TZipFile.Create(Names[0], 'w');
      for I := 1 to High(Names) do
      begin
        { the last part of the path is the name in the archive }
        ZipPath := HostPath.BaseName(Names[I]);
        { a path with a slash at its end }
        if ZipPath = '' then
          ZipPath := HostPath.BaseName(
            HostPath.DirName(Names[I]));
        if (ZipPath = '.') or (ZipPath = '..') then
          ZipPath := '';
        AddToZip(Zip, Names[I], ZipPath);
      end;
      Zip.Close;
    end;
  finally
    Zip.Free;
    Options.Free;
    Parser.Free;
  end;
end;

{ the Python class of an exception of this unit }
function ExcName(E: Exception): string;
begin
  if E is EPyError then
    Exit(EPyError(E).PyName);
  if E is EBadZipFile then
    Exit('zipfile.BadZipFile');
  if E is ELargeZipFile then
    Exit('zipfile.LargeZipFile');
  { EZipOSError has the errno in its text only }
  if E is EZipOSError then
    case Copy(E.Message, 1, 9) of
      '[Errno 2]': Exit('FileNotFoundError');
      '[Errno 13': Exit('PermissionError');
      '[Errno 17': Exit('FileExistsError');
      '[Errno 20': Exit('NotADirectoryError');
      '[Errno 21': Exit('IsADirectoryError');
    end;
  Result := E.ClassName;
  if Copy(Result, 1, 4) = 'EZip' then
    Delete(Result, 1, 4);
end;

{ the same with the real command line }
procedure ZipFileMain;
var
  Args: TStringArray;
  Text, ErrorText: string;
  I, Code: Integer;
begin
  Args := nil;
  { the parameters without the name of the program }
  SetLength(Args, ParamCount);
  for I := 1 to ParamCount do
    Args[I - 1] := ParamStr(I);
  Text := '';
  try
    Code := ZipFileCommand(Args, Text, ErrorText);
  except
    { -h: the help is the output }
    on E: EArgParseHelp do
    begin
      Text := E.Message;
      Code := 0;
    end;
    { wrong options: code 2, as argparse does it }
    on E: EArgumentError do
    begin
      ErrorText := E.StderrText;
      Code := 2;
    end;
    { all others as the last line of a traceback }
    on E: Exception do
    begin
      ErrorText := ExcName(E) + ': ' + E.Message + #10;
      Code := 1;
    end;
  end;
  { print() to a text file has the line ends of the system }
  Write(StringReplace(Text, #10, LineEnding, [rfReplaceAll]));
  Flush(Output);
  Write(ErrOutput, StringReplace(ErrorText, #10, LineEnding,
    [rfReplaceAll]));
  { end the program with this code }
  if Code <> 0 then
    Halt(Code);
end;

finalization
  { GHostPathLib is a shared instance owned by OsPath }
end.
