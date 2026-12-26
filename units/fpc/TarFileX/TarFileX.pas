unit TarFileX;

{ TarFileX - Free Pascal port of Python's tarfile module.

  Translated from CPython 3.12.13 Lib/tarfile.py, together with the
  parts of gzip.py (GzipFile, _GzipReader, _PaddedFile), lzma.py
  (LZMAFile), bz2.py (BZ2File), _compression.py (DecompressReader) and the C
  io.BufferedReader that tarfile reaches through its file objects, so
  that reads, seeks and errors happen in the same order as in CPython.

  Covered: TarInfo (frombuf/tobuf in USTAR, GNU and PAX formats, GNU
  longname/longlink, old GNU sparse, pax 0.0/0.1/1.0 sparse, pax
  global headers, hdrcharset=BINARY, base-256 numbers), TarFile with
  every open mode ('r', 'r:*', 'r:', 'r:gz', 'r:bz2', 'r:xz', 'a',
  'w', 'x', 'w:gz', 'w:bz2', 'w:xz', 'x:gz', 'x:bz2', 'x:xz' and the
  stream modes 'r|*', 'r|', 'r|gz', 'r|bz2', 'r|xz', 'w|', 'w|gz',
  'w|bz2', 'w|xz'), getmember(s)/getnames/next/
  iteration, extractfile (ExFileObject), add/addfile/gettarinfo,
  extract/extractall with the PEP 706 filters (fully_trusted, tar,
  data), list, is_tarfile.

  Adaptations, documented:
  - Python str values are UTF-8 Pascal strings; lone surrogates from
    the surrogateescape handler are held as their 3-byte form, as in
    the Codecs unit. bytes values are Pascal strings of raw bytes.
  - Integers are Int64 (Python ints are unbounded): header numbers
    past Int64 raise EInvalidHeaderError instead of being read.
  - bz2 needs libbz2 (unit Bz2X). Without the library 'bz2' compression
    raises CompressionError('bz2 module is not available'), exactly as
    CPython built without the bz2 module does.
  - Filters are plain functions; TarFile.extraction_filter is a
    function variable. A missing filter gives CPython's
    DeprecationWarning through the unit Warnings, whose filters ignore
    it unless the program asks for deprecations.
  - os.path.realpath(strict=ALLOW_MISSING) is translated from
    posixpath for POSIX hosts; on Windows it falls back to abspath.
  - The command line "python -m tarfile" is TarFileMain, or
    TarFileCommand, which gives the texts. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

const
  NUL = #0;
  BLOCKSIZE = 512;
  RECORDSIZE = BLOCKSIZE * 20;
  GNU_MAGIC = 'ustar  '#0;
  POSIX_MAGIC = 'ustar'#0'00';

  LENGTH_NAME = 100;
  LENGTH_LINK = 100;
  LENGTH_PREFIX = 155;

  REGTYPE = '0';
  AREGTYPE = #0;
  LNKTYPE = '1';
  SYMTYPE = '2';
  CHRTYPE = '3';
  BLKTYPE = '4';
  DIRTYPE = '5';
  FIFOTYPE = '6';
  CONTTYPE = '7';

  GNUTYPE_LONGNAME = 'L';
  GNUTYPE_LONGLINK = 'K';
  GNUTYPE_SPARSE = 'S';

  XHDTYPE = 'x';
  XGLTYPE = 'g';
  SOLARIS_XHDTYPE = 'X';

  USTAR_FORMAT = 0;
  GNU_FORMAT = 1;
  PAX_FORMAT = 2;
  DEFAULT_FORMAT = PAX_FORMAT;

  { names kept from the earlier subset port }
  TFmtUSTAR = USTAR_FORMAT;
  TFmtGNU = GNU_FORMAT;
  TFmtPAX = PAX_FORMAT;

  ENCODING = 'utf-8';
  TAR_ENCODING = ENCODING;

type
  ETarError = class(Exception);
  EExtractError = class(ETarError);
  EReadError = class(ETarError);
  ECompressionError = class(ETarError);
  EStreamError = class(ETarError);
  EHeaderError = class(ETarError);
  EEmptyHeaderError = class(EHeaderError);
  ETruncatedHeaderError = class(EHeaderError);
  EEOFHeaderError = class(EHeaderError);
  EInvalidHeaderError = class(EHeaderError);
  ESubsequentHeaderError = class(EHeaderError);

  { PEP 706 filter errors; MemberName is tarinfo.name }
  EFilterError = class(ETarError)
  public
    MemberName: string;
    FilterPath: string;
  end;
  EAbsolutePathError = class(EFilterError)
  public
    constructor CreateFor(const AName: string);
  end;
  EOutsideDestinationError = class(EFilterError)
  public
    constructor CreateFor(const AName, APath: string);
  end;
  ESpecialFileError = class(EFilterError)
  public
    constructor CreateFor(const AName: string);
  end;
  EAbsoluteLinkError = class(EFilterError)
  public
    constructor CreateFor(const AName: string);
  end;
  ELinkOutsideDestinationError = class(EFilterError)
  public
    constructor CreateFor(const AName, APath: string);
  end;
  ELinkFallbackError = class(EFilterError)
  public
    constructor CreateFor(const AName, APath: string);
  end;

  { Python built-in exceptions raised by the translated code }
  ETarOSError = class(Exception)
  public
    Errno: Integer;
    StrError: string;
    Filename: string;
    HasFilename: Boolean;
    constructor CreateErrno(AErrno: Integer; const AStrError: string);
    constructor CreateErrnoFile(AErrno: Integer;
      const AStrError, AFilename: string);
  end;
  ETarFileNotFoundError = class(ETarOSError);
  ETarFileExistsError = class(ETarOSError);
  ETarNotADirectoryError = class(ETarOSError);
  ETarIsADirectoryError = class(ETarOSError);
  ETarPermissionError = class(ETarOSError);
  ETarBadGzipFile = class(ETarOSError);
  ETarUnsupportedOperation = class(ETarOSError);
  ETarEOFError = class(Exception);
  ETarValueError = class(Exception);
  ETarKeyError = class(Exception);
  ETarTypeError = class(Exception);
  ETarOverflowError = class(Exception);
  ETarAttributeError = class(Exception);
  ETarIndexError = class(Exception);
  { zlib.error }
  ETarZlibError = class(Exception);

  { Insertion-ordered str -> str dict (pax_headers) }
  TTarPaxDict = class
  public
    Keys: array of string;
    Values: array of string;
    function Count: Integer;
    function IndexOf(const Key: string): Integer;
    function Has(const Key: string): Boolean;
    function Get(const Key: string; const Default: string = ''): string;
    procedure Put(const Key, Value: string);
    procedure Clear;
    procedure Assign(Src: TTarPaxDict);
    function Clone: TTarPaxDict;
  end;

  TTarNumKind = (tnNone, tnInt, tnFloat);

  { an int, a float or None (TarInfo.mtime) }
  TTarNum = record
    Kind: TTarNumKind;
    I: Int64;
    F: Double;
  end;

  TTarSparseEntry = record
    Offset: Int64;
    Size: Int64;
  end;
  TTarSparseArray = array of TTarSparseEntry;

  TTarFile = class;

  TTarInfo = class
  private
    function GetMtimeInt: Int64;
    procedure SetMtimeInt(V: Int64);
  public
    Name: string;
    Mode: Int64;
    HasMode: Boolean;          { False: mode is None }
    Uid: Int64;
    HasUid: Boolean;
    Gid: Int64;
    HasGid: Boolean;
    Size: Int64;
    MtimeNum: TTarNum;
    Chksum: Int64;
    TypeFlag: string;          { TarInfo.type (bytes) }
    LinkName: string;
    Uname: string;
    HasUname: Boolean;
    Gname: string;
    HasGname: Boolean;
    DevMajor: Int64;
    DevMinor: Int64;
    Offset: Int64;
    OffsetData: Int64;
    Sparse: TTarSparseArray;
    HasSparse: Boolean;        { False: sparse is None }
    PaxHeaders: TTarPaxDict;
    { _sparse_structs }
    SparseStructs: TTarSparseArray;
    SparseIsExtended: Boolean;
    SparseOrigSize: Int64;
    HasSparseStructs: Boolean;
    { _link_target }
    LinkTarget: string;
    HasLinkTarget: Boolean;
    { the archive whose GetTarInfo made this, else nil; it does not belong
      to the member and may be gone already }
    TarFile: TTarFile;
    constructor Create(const AName: string = '');
    destructor Destroy; override;
    { copy.copy / copy.deepcopy (pax_headers and sparse are copied) }
    function Clone: TTarInfo;
    procedure CopyFrom(Src: TTarInfo);
    function Repr: string;
    function ToBuf(Format: Integer = DEFAULT_FORMAT;
      const Encoding: string = TAR_ENCODING;
      const Errors: string = 'surrogateescape'): string;
    function CreateUstarHeader(const Encoding, Errors: string): string;
    function CreateGnuHeader(const Encoding, Errors: string): string;
    function CreatePaxHeader(const Encoding: string): string;
    class function CreatePaxGlobalHeader(Pax: TTarPaxDict): string;
    class function FromBuf(const Buf, Encoding,
      Errors: string): TTarInfo;
    class function FromTarFile(ATarFile: TTarFile): TTarInfo;
    function IsReg: Boolean;
    function IsFile: Boolean;
    function IsDir: Boolean;
    function IsSym: Boolean;
    function IsLnk: Boolean;
    function IsChr: Boolean;
    function IsBlk: Boolean;
    function IsFifo: Boolean;
    function IsSparse: Boolean;
    function IsDev: Boolean;
    { old subset API }
    function IsRegFile: Boolean;
    function IsSymlink: Boolean;
    function IsHardlink: Boolean;
    function PaxGet(const Key: string;
      const Default: string = ''): string;
    procedure SetMtimeFloat(V: Double);
    procedure SetMtimeNone;
    property Path: string read Name write Name;
    property LinkPath: string read LinkName write LinkName;
    property Mtime: Int64 read GetMtimeInt write SetMtimeInt;
  end;

  TTarInfoArray = array of TTarInfo;

  { A Python binary file object as tarfile uses it. }
  TTarFileObj = class
  public
    function Read(Size: Int64 = -1): string; virtual; abstract;
    procedure Write(const S: string); virtual;
    function Tell: Int64; virtual; abstract;
    function Seek(Pos: Int64; Whence: Integer = 0): Int64; virtual;
    procedure Close; virtual;
    function Closed: Boolean; virtual;
    function Seekable: Boolean; virtual;
    { the .name attribute, when the object has a str one }
    function GetName(out AName: string): Boolean; virtual;
  end;

  { io.BytesIO / an open binary file, over a TStream }
  TTarStreamFile = class(TTarFileObj)
  private
    FStream: TStream;
    FOwns: Boolean;
    FClosed: Boolean;
    FName: string;
    FHasName: Boolean;
    FReadable, FWritable: Boolean;
    procedure CheckOpen;
  public
    constructor Create(AStream: TStream; AOwns: Boolean;
      const AName: string = ''; AHasName: Boolean = False);
    { builtins.open(name, mode) for 'rb', 'r+b', 'wb', 'xb', 'ab' }
    constructor CreateOpen(const AName, AMode: string);
    destructor Destroy; override;
    function Read(Size: Int64 = -1): string; override;
    procedure Write(const S: string); override;
    function Tell: Int64; override;
    function Seek(Pos: Int64; Whence: Integer = 0): Int64; override;
    procedure Close; override;
    function Closed: Boolean; override;
    function Seekable: Boolean; override;
    function GetName(out AName: string): Boolean; override;
    property Stream: TStream read FStream;
  end;

  { io.BufferedReader (C implementation) over a raw reader }
  TTarBufferedReader = class(TTarFileObj)
  private
    FRaw: TTarFileObj;
    FOwnsRaw: Boolean;
    FBuf: string;
    FBufSize: Int64;
    FPos: Int64;
    FReadEnd: Int64;
    FRawPos: Int64;
    FAbsPos: Int64;
    FClosed: Boolean;
    function ReadAhead: Int64;
    function RawOffset: Int64;
    function RawTell: Int64;
    function RawRead(var Dest: string; At, Len: Int64): Int64;
    function FillBuffer: Int64;
    procedure ResetBuf;
    function ReadGeneric(N: Int64): string;
    function ReadAll: string;
    procedure CheckOpen;
  public
    constructor Create(ARaw: TTarFileObj; AOwnsRaw: Boolean;
      ABufSize: Int64 = 8192);
    destructor Destroy; override;
    function Read(Size: Int64 = -1): string; override;
    function ReadLine(Limit: Int64 = -1): string;
    function Peek(N: Int64 = 0): string;
    function Tell: Int64; override;
    function Seek(Pos: Int64; Whence: Integer = 0): Int64; override;
    procedure Close; override;
    function Closed: Boolean; override;
    function Seekable: Boolean; override;
    function GetName(out AName: string): Boolean; override;
    property Raw: TTarFileObj read FRaw;
  end;

  { ExFileObject: io.BufferedReader over _FileInFile }
  TTarExFile = class(TTarBufferedReader)
  public
    constructor Create(TarFile: TTarFile; Info: TTarInfo);
    function ReadAllBytes: TByteArray;
  end;

  { TarFile.__iter__ generator state }
  TTarIterState = record
    Phase: Integer;
    Index: Integer;
  end;

  TTarFilterFunc = function(Member: TTarInfo;
    const DestPath: string): TTarInfo;
  TTarAddFilterFunc = function(Member: TTarInfo): TTarInfo;

  TTarFile = class
  private
    FExtFileObj: Boolean;
    FOwnsFileObj: Boolean;
    FExtraObjs: array of TTarFileObj;
    FLegacyStream: TStream;
    FClosed: Boolean;
    FMembers: TList;
    FOwned: TList;              { TarInfos to free (members and others) }
    FLoaded: Boolean;
    FFirstMember: TTarInfo;
    FHasFirstMember: Boolean;
    FInodeKeys: array of string;
    FInodeNames: array of string;
    procedure Init(const AName: string; AHasName: Boolean;
      const AMode: string; AFileObj: TTarFileObj; AExt: Boolean;
      AFormat: Integer; const AEncoding, AErrors: string;
      APax: TTarPaxDict; AIgnoreZeros: Integer; AErrorLevel: Integer;
      ADereference: Integer; ADebug: Integer; ACopyBufSize: Int64);
    procedure Load;
    procedure Check(const AMode: string = '');
    function GetMemberFrom(const AName: string; Limit: TTarInfo;
      Normalize: Boolean): TTarInfo;
    function FindLinkTarget(Info: TTarInfo): TTarInfo;
    procedure Dbg(Level: Integer; const Msg: string);
    function GetFilterFunction(const FilterName: string;
      Filter: TTarFilterFunc): TTarFilterFunc;
    function GetExtractTarInfo(Member: TTarInfo;
      FilterFunction: TTarFilterFunc; const APath: string;
      out Unfiltered: TTarInfo): TTarInfo;
    procedure ExtractOne(Info: TTarInfo; const APath: string;
      SetAttrs, NumericOwner: Boolean;
      FilterFunction: TTarFilterFunc);
    procedure HandleNonFatalError(E: Exception);
    procedure HandleFatalError(E: Exception);
    procedure LogNoDirectoryFixup(Member: TTarInfo; const Reason: string);
    procedure ExtractMember(Info: TTarInfo; TargetPath: string;
      SetAttrs: Boolean; NumericOwner: Boolean;
      FilterFunction: TTarFilterFunc; const ExtractionRoot: string;
      HasRoot: Boolean);
    function Keep(Info: TTarInfo): TTarInfo;
    procedure Keep2(Filtered, Unfiltered: TTarInfo);
    procedure AddOwnedObj(O: TTarFileObj);
    procedure TakeOver(Src: TTarFile);
    procedure DoExtractAll(const APath: string; HasMembers: Boolean;
      const Members: array of TTarInfo; NumericOwner: Boolean;
      const FilterName: string; Filter: TTarFilterFunc);
    procedure DoExtract(Member: TTarInfo; const APath: string;
      SetAttrs, NumericOwner: Boolean; FF: TTarFilterFunc);
    function GetClosed: Boolean;
    function GetMembersCount: Integer;
    function GetMemberAt(I: Integer): TTarInfo;
  public
    Name: string;               { abspath(name), '' when None }
    HasName: Boolean;
    Mode: string;               { 'r', 'a', 'w' or 'x' }
    FileObj: TTarFileObj;
    Format: Integer;
    Encoding: string;
    Errors: string;
    PaxHeaders: TTarPaxDict;
    Debug: Integer;
    Dereference: Boolean;
    IgnoreZeros: Boolean;
    ErrorLevel: Integer;
    CopyBufSize: Int64;         { 0: None }
    Offset: Int64;
    ExtractionFilter: TTarFilterFunc;
    { TarFile(name, mode, fileobj, ...). Integer options use -1 for
      None. Pax may be nil; it is copied. }
    constructor Create(const AName: string; const AMode: string = 'r';
      AFormat: Integer = -1; const AEncoding: string = '';
      const AErrors: string = 'surrogateescape';
      APax: TTarPaxDict = nil; AIgnoreZeros: Integer = -1;
      AErrorLevel: Integer = -1; ADereference: Integer = -1;
      ADebug: Integer = -1; ACopyBufSize: Int64 = 0);
    constructor CreateFileObj(AFileObj: TTarFileObj; AOwnsFileObj: Boolean;
      const AName: string = ''; AHasName: Boolean = False;
      const AMode: string = 'r'; AFormat: Integer = -1;
      const AEncoding: string = ''; const AErrors: string = 'surrogateescape';
      APax: TTarPaxDict = nil; AIgnoreZeros: Integer = -1;
      AErrorLevel: Integer = -1; ADereference: Integer = -1;
      ADebug: Integer = -1; ACopyBufSize: Int64 = 0);
    { TarFile.open(name, mode, fileobj, bufsize, **kwargs).
      AStream may be nil (then AName is opened). CompressLevel is
      compresslevel (gz, -1 = default 9) and Preset is the xz preset
      (-1 = None). }
    class function Open(const AName: string; const AMode: string = 'r';
      AStream: TStream = nil; BufSize: Integer = RECORDSIZE;
      AFormat: Integer = -1; const AEncoding: string = '';
      const AErrors: string = 'surrogateescape';
      APax: TTarPaxDict = nil; AIgnoreZeros: Integer = -1;
      AErrorLevel: Integer = -1; CompressLevel: Integer = -1;
      Preset: Integer = -1; ADereference: Integer = -1;
      ADebug: Integer = -1; ACopyBufSize: Int64 = 0): TTarFile;
    class function OpenFileObj(const AName: string; AHasName: Boolean;
      const AMode: string; AFileObj: TTarFileObj;
      BufSize: Integer = RECORDSIZE;
      AFormat: Integer = -1; const AEncoding: string = '';
      const AErrors: string = 'surrogateescape';
      APax: TTarPaxDict = nil; AIgnoreZeros: Integer = -1;
      AErrorLevel: Integer = -1; CompressLevel: Integer = -1;
      Preset: Integer = -1; ADereference: Integer = -1;
      ADebug: Integer = -1; ACopyBufSize: Int64 = 0): TTarFile;
    { legacy subset constructors }
    constructor CreateFromFile(const Filename: string;
      const AMode: string = 'r'; AFormat: Integer = TFmtPAX);
    constructor CreateFromStream(AStream: TStream;
      const AMode: string = 'r'; AFormat: Integer = TFmtPAX);
    constructor CreateFromBytes(const Data: TByteArray);
    destructor Destroy; override;
    procedure Close;
    { __exit__ with an exception: close the file without the end blocks }
    procedure Abandon;
    function GetMember(const AName: string): TTarInfo;
    function GetMembers: TTarInfoArray; overload;
    procedure GetMembers(out Members: TTarInfoArray); overload;
    function GetNames: TStringArray; overload;
    procedure GetNames(out Names: TStringArray); overload;
    function GetTarInfo(const AName: string; const ArcName: string = '';
      HasArcName: Boolean = False): TTarInfo;
    procedure List(Verbose: Boolean = True);
    { list() output appended to Acc (kept on an exception) }
    procedure ListTo(Verbose: Boolean; var Acc: string);
    procedure IterInit(out St: TTarIterState);
    { next member of the iteration, nil at the end }
    function IterNext(var St: TTarIterState): TTarInfo;
    procedure Add(const AName: string; const ArcName: string = '';
      HasArcName: Boolean = False; Recursive: Boolean = True;
      Filter: TTarAddFilterFunc = nil);
    procedure AddFile(Info: TTarInfo; Src: TTarFileObj = nil); overload;
    procedure AddFile(Info: TTarInfo; Src: TStream); overload;
    procedure AddFileData(Info: TTarInfo; const Data: string);
    procedure ExtractAll(const APath: string = '.';
      NumericOwner: Boolean = False; const FilterName: string = '';
      Filter: TTarFilterFunc = nil);
    procedure ExtractAllMembers(const APath: string;
      const Members: array of TTarInfo; NumericOwner: Boolean = False;
      const FilterName: string = ''; Filter: TTarFilterFunc = nil);
    procedure Extract(const MemberName: string; const APath: string = '';
      SetAttrs: Boolean = True; NumericOwner: Boolean = False;
      const FilterName: string = ''; Filter: TTarFilterFunc = nil);
      overload;
    procedure Extract(Member: TTarInfo; const APath: string = '';
      SetAttrs: Boolean = True; NumericOwner: Boolean = False;
      const FilterName: string = ''; Filter: TTarFilterFunc = nil);
      overload;
    { nil when Python returns None; the caller frees the result }
    function ExtractFile(const MemberName: string): TTarExFile; overload;
    function ExtractFile(Member: TTarInfo): TTarExFile; overload;
    procedure MakeDir(Info: TTarInfo; const TargetPath: string);
    procedure MakeFile(Info: TTarInfo; const TargetPath: string);
    procedure MakeUnknown(Info: TTarInfo; const TargetPath: string);
    procedure MakeFifo(Info: TTarInfo; const TargetPath: string);
    procedure MakeDev(Info: TTarInfo; const TargetPath: string);
    procedure MakeLink(Info: TTarInfo; const TargetPath: string);
    procedure MakeLinkWithFilter(Info: TTarInfo; const TargetPath: string;
      FilterFunction: TTarFilterFunc; const ExtractionRoot: string;
      HasRoot: Boolean);
    procedure Chown(Info: TTarInfo; const TargetPath: string;
      NumericOwner: Boolean);
    procedure Chmod(Info: TTarInfo; const TargetPath: string);
    procedure Utime(Info: TTarInfo; const TargetPath: string);
    function Next: TTarInfo;
    { the TarInfo becomes owned by the TarFile and is freed with it }
    function Own(Info: TTarInfo): TTarInfo;
    { legacy subset API }
    function ExtractFileBytes(const AName: string): TByteArray;
    function ExtractFileBytesInfo(const Info: TTarInfo): TByteArray;
    procedure AddBytes(const Info: TTarInfo; const Data: TByteArray);
    procedure AddFile(const RealPath: string;
      const ArcName: string = ''); overload;
    property Closed: Boolean read GetClosed;
    property MembersCount: Integer read GetMembersCount;
    property Members[I: Integer]: TTarInfo read GetMemberAt;
  end;

var
  { receives TarFile._dbg output when set (default: stderr) }
  TarDebugSink: procedure(const Msg: string) = nil;

{ module functions }
function Stn(const S: string; Length_: Integer;
  const Encoding, Errors: string): string;
function Nts(const S: string; const Encoding, Errors: string): string;
function Nti(const S: string): Int64;
function Itn(N: Int64; Digits: Integer = 8;
  Format: Integer = DEFAULT_FORMAT): string;
function ItnNum(const N: TTarNum; Digits: Integer = 8;
  Format: Integer = DEFAULT_FORMAT): string;
procedure CalcChksums(const Buf: string; out Unsigned, Signed: Int64);
function FullyTrustedFilter(Member: TTarInfo;
  const DestPath: string): TTarInfo;
function TarFilter(Member: TTarInfo; const DestPath: string): TTarInfo;
function DataFilter(Member: TTarInfo; const DestPath: string): TTarInfo;
function IsTarFile(const AName: string): Boolean; overload;
function IsTarFile(AStream: TStream): Boolean; overload;
function TarNumInt(V: Int64): TTarNum;
function TarNumFloat(V: Double): TTarNum;
function TarNumNone: TTarNum;
function TarNumRepr(const N: TTarNum): string;
{ Python exception class name of E }
function TarExcName(E: Exception): string;
function TarPyStrRepr(const S: string): string;
function TarPyBytesRepr(const B: string): string;
{ os.path.realpath(P, strict=ALLOW_MISSING) }
function TarRealPath(const P: string): string;

{ main(), the command line: Text is what it writes to standard output, up to
  an exception too, and ErrorText what goes to standard error. The result is
  the exit status. EArgParseHelp for -h, EArgumentError for a mistake in
  Args; the errors of the archive are raised, as in Python. }
function TarFileCommand(const Args: array of string; var Text: string;
  out ErrorText: string): Integer;
{ main() itself; it ends the program after an error }
procedure TarFileMain;

implementation

uses
  Math, zlib, Codecs, Encodings, Lzma, Bz2X, PyErrors, OsPath, Stat, Json,
  ArgParse, StringX, Warnings
  {$IFDEF UNIX}, BaseUnix, Unix{$ELSE}, TimeX{$ENDIF};

{$IFDEF UNIX}
type
  { struct tm of the C library }
  TTarLibcTm = record
    tm_sec, tm_min, tm_hour, tm_mday, tm_mon, tm_year, tm_wday, tm_yday,
      tm_isdst: LongInt;
    tm_gmtoff: PtrInt;
    tm_zone: PChar;
  end;

{ the local time of an instant, a new device file, and the owner of a link }
function c_localtime_r(T: PInt64; R: Pointer): Pointer; cdecl;
  external 'c' name 'localtime_r';
function c_mknod(Path: PChar; Mode: LongWord; Dev: QWord): LongInt; cdecl;
  external 'c' name 'mknod';
function c_lchown(Path: PChar; Owner, Group: LongWord): LongInt; cdecl;
  external 'c' name 'lchown';
{$ENDIF}
{$IFDEF WINDOWS}
{ the values that Windows needs to change the time of a file }
const
  TF_FILE_WRITE_ATTRIBUTES = $100;
  TF_SHARE_ALL = 7;
  TF_OPEN_EXISTING = 3;
  { without it a directory cannot be opened }
  TF_FLAG_BACKUP_SEMANTICS = $02000000;

function TF_CreateFileW(Name: PWideChar; Access, Share: LongWord;
  Security: Pointer; Disposition, Flags: LongWord; Template: THandle):
  THandle;
  stdcall; external 'kernel32.dll' name 'CreateFileW';
{ a FILETIME is 64 bits, the low half first }
function TF_SetFileTime(H: THandle; C, A, W: PInt64): LongBool;
  stdcall; external 'kernel32.dll' name 'SetFileTime';
{$ENDIF}

const
  DEFAULT_BUFFER_SIZE = 8192;
  GZ_READ_BUFFER_SIZE = 128 * 1024;
  { the bits of the flags in the header of gzip }
  GZ_FTEXT = 1;
  GZ_FHCRC = 2;
  GZ_FEXTRA = 4;
  GZ_FNAME = 8;
  GZ_FCOMMENT = 16;

{ ---- small helpers ---- }

function Min64(A, B: Int64): Int64;
begin
  if A < B then Result := A else Result := B;
end;

function Max64(A, B: Int64): Int64;
begin
  if A > B then Result := A else Result := B;
end;

function RepeatChar(C: Char; N: Int64): string;
begin
  Result := '';
  if N <= 0 then
    Exit;
  SetLength(Result, N);
  FillChar(Result[1], N, Ord(C));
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

{ the same as the methods of Python with these names }
function StartsStr(const Prefix, S: string): Boolean;
begin
  Result := Copy(S, 1, Length(Prefix)) = Prefix;
end;

function EndsStr(const Suffix, S: string): Boolean;
begin
  Result := (Length(S) >= Length(Suffix)) and
    (Copy(S, Length(S) - Length(Suffix) + 1, Length(Suffix)) = Suffix);
end;

function RStripChars(const S, Chars: string): string;
var
  L: Integer;
begin
  L := Length(S);
  while (L > 0) and (Pos(S[L], Chars) > 0) do
    Dec(L);
  Result := Copy(S, 1, L);
end;

function LStripChars(const S, Chars: string): string;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(S)) and (Pos(S[I], Chars) > 0) do
    Inc(I);
  Result := Copy(S, I, MaxInt);
end;

{ white space of Python in ASCII }
function PyIsSpace(C: Char): Boolean;
begin
  Result := C in [#9..#13, #28..#32];
end;

function PyStrip(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := Length(S);
  while (A <= B) and PyIsSpace(S[A]) do
    Inc(A);
  while (B >= A) and PyIsSpace(S[B]) do
    Dec(B);
  Result := Copy(S, A, B - A + 1);
end;

{ ---- repr helpers ---- }

{ one character of a UTF-8 text; I moves on behind it }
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
    { no UTF-8: a number that stands for the single byte }
    Exit($DC00 + C);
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

{ repr() of a text }
function TarPyStrRepr(const S: string): string;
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
    else if (Cp >= $D800) and (Cp <= $DFFF) then
      Body := Body + '\u' + LowerCase(IntToHex(Cp, 4))
    else
      Body := Body + Copy(S, Start, I - Start);
  end;
  Result := Quote + Body + Quote;
end;

{ repr() of bytes }
function TarPyBytesRepr(const B: string): string;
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
    { all outside ASCII as numbers }
    else if (C < 32) or (C >= 127) then
      Body := Body + '\x' + LowerCase(IntToHex(C, 2))
    else
      Body := Body + Chr(C);
  end;
  Result := 'b' + Quote + Body + Quote;
end;

{ ---- Python int() / float() parsing ---- }

{ int(S, Base) for Base 8 or 10 on an ASCII str; False on ValueError
  (and on values past Int64, a documented adaptation). }
function PyParseInt(const S0: string; Base: Integer; out V: Int64): Boolean;
var
  S: string;
  I: Integer;
  Neg, PrevDigit, AnyDigit: Boolean;
  D: Integer;
  Acc: QWord;
  Limit: QWord;
begin
  Result := False;
  V := 0;
  S := PyStrip(S0);
  if S = '' then
    Exit;
  I := 1;
  Neg := False;
  if S[I] in ['+', '-'] then
  begin
    Neg := S[I] = '-';
    Inc(I);
  end;
  { an underscore is allowed only after a digit }
  PrevDigit := False;
  { 0o in front is allowed for base 8 }
  if (Base = 8) and (I + 1 <= Length(S)) and (S[I] = '0') and
    (S[I + 1] in ['o', 'O']) then
  begin
    Inc(I, 2);
    { an underscore may follow the base prefix }
    PrevDigit := True;
  end;
  AnyDigit := False;
  Acc := 0;
  { the lowest number is one further from zero than the highest }
  if Neg then
    Limit := QWord(High(Int64)) + 1
  else
    Limit := QWord(High(Int64));
  while I <= Length(S) do
  begin
    if S[I] = '_' then
    begin
      if not PrevDigit then
        Exit;
      PrevDigit := False;
      Inc(I);
      Continue;
    end;
    if not (S[I] in ['0'..'9']) then
      Exit;
    D := Ord(S[I]) - Ord('0');
    if D >= Base then
      Exit;
    { the next digit would go past the limit }
    if Acc > (Limit - QWord(D)) div QWord(Base) then
      Exit;
    Acc := Acc * QWord(Base) + QWord(D);
    AnyDigit := True;
    PrevDigit := True;
    Inc(I);
  end;
  { no digit, or an underscore at the end }
  if (not AnyDigit) or (not PrevDigit) then
    Exit;
  if Neg then
  begin
    { this one has no positive partner }
    if Acc = QWord(High(Int64)) + 1 then
      V := Low(Int64)
    else
      V := -Int64(Acc);
  end
  else
    V := Int64(Acc);
  Result := True;
end;

{ the error that int() raises }
function IntLiteralError(const S: string; Base: Integer;
  IsBytes: Boolean): ETarValueError;
var
  R: string;
begin
  if IsBytes then
    R := TarPyBytesRepr(S)
  else
    R := TarPyStrRepr(S);
  Result := ETarValueError.CreateFmt(
    'invalid literal for int() with base %d: %s', [Base, R]);
end;

{ int(S), with the error of Python }
function PyIntOrRaise(const S: string; IsBytes: Boolean = False): Int64;
begin
  if not PyParseInt(S, 10, Result) then
    raise IntLiteralError(S, 10, IsBytes);
end;

{ float(S); False on ValueError }
function PyParseFloat(const S0: string; out V: Double): Boolean;
var
  S, L, Body, Clean: string;
  I: Integer;
  Neg, PrevDigit, Digits, Dot, Expo: Boolean;
begin
  Result := False;
  V := 0;
  S := PyStrip(S0);
  if S = '' then
    Exit;
  Neg := False;
  Body := S;
  if Body[1] in ['+', '-'] then
  begin
    Neg := Body[1] = '-';
    Delete(Body, 1, 1);
  end;
  { the names of special values, in any letter case }
  L := LowerCase(Body);
  if (L = 'inf') or (L = 'infinity') then
  begin
    if Neg then V := NegInfinity else V := Infinity;
    Exit(True);
  end;
  if L = 'nan' then
  begin
    V := NaN;
    Exit(True);
  end;
  { digits with single underscores between digits, optional fraction,
    optional exponent }
  Clean := '';
  PrevDigit := False;
  Digits := False;
  Dot := False;
  Expo := False;
  I := 1;
  while I <= Length(Body) do
  begin
    case Body[I] of
      '0'..'9':
        begin
          Clean := Clean + Body[I];
          PrevDigit := True;
          if not Expo then
            Digits := True;
        end;
      '_':
        begin
          { only between two digits }
          if (not PrevDigit) or (I = Length(Body)) or
            not (Body[I + 1] in ['0'..'9']) then
            Exit;
          PrevDigit := False;
        end;
      '.':
        begin
          { one point, and not in the exponent }
          if Dot or Expo then
            Exit;
          Dot := True;
          PrevDigit := False;
          Clean := Clean + '.';
        end;
      'e', 'E':
        begin
          { one exponent, and only after digits }
          if Expo or not Digits then
            Exit;
          Expo := True;
          PrevDigit := False;
          Clean := Clean + 'e';
          if (I < Length(Body)) and (Body[I + 1] in ['+', '-']) then
          begin
            Inc(I);
            Clean := Clean + Body[I];
          end;
          { it needs a digit }
          if (I = Length(Body)) or not (Body[I + 1] in ['0'..'9']) then
            Exit;
        end;
    else
      Exit;
    end;
    Inc(I);
  end;
  if not Digits then
    Exit;
  { the real work is done by the routine that rounds correctly }
  try
    V := PythonFloatParse(Clean);
  except
    Exit;
  end;
  if Neg then
    V := -V;
  Result := True;
end;

{ ---- exceptions ---- }

{ the errors of the filters, with the texts of Python }
constructor EAbsolutePathError.CreateFor(const AName: string);
begin
  inherited Create('member ' + TarPyStrRepr(AName) +
    ' has an absolute path');
  MemberName := AName;
end;

constructor EOutsideDestinationError.CreateFor(const AName, APath: string);
begin
  inherited Create(TarPyStrRepr(AName) + ' would be extracted to ' +
    TarPyStrRepr(APath) + ', which is outside the destination');
  MemberName := AName;
  FilterPath := APath;
end;

constructor ESpecialFileError.CreateFor(const AName: string);
begin
  inherited Create(TarPyStrRepr(AName) + ' is a special file');
  MemberName := AName;
end;

constructor EAbsoluteLinkError.CreateFor(const AName: string);
begin
  inherited Create(TarPyStrRepr(AName) + ' is a link to an absolute path');
  MemberName := AName;
end;

constructor ELinkOutsideDestinationError.CreateFor(const AName,
  APath: string);
begin
  inherited Create(TarPyStrRepr(AName) + ' would link to ' +
    TarPyStrRepr(APath) + ', which is outside the destination');
  MemberName := AName;
  FilterPath := APath;
end;

constructor ELinkFallbackError.CreateFor(const AName, APath: string);
begin
  inherited Create('link ' + TarPyStrRepr(AName) +
    ' would be extracted as a copy of ' + TarPyStrRepr(APath) +
    ', which was rejected');
  MemberName := AName;
  FilterPath := APath;
end;

{ an OSError with a number and its text }
constructor ETarOSError.CreateErrno(AErrno: Integer;
  const AStrError: string);
begin
  inherited Create(SysUtils.Format('[Errno %d] %s', [AErrno, AStrError]));
  Errno := AErrno;
  StrError := AStrError;
  HasFilename := False;
end;

{ the same with the name of the file }
constructor ETarOSError.CreateErrnoFile(AErrno: Integer;
  const AStrError, AFilename: string);
begin
  inherited Create(SysUtils.Format('[Errno %d] %s: %s',
    [AErrno, AStrError, TarPyStrRepr(AFilename)]));
  Errno := AErrno;
  StrError := AStrError;
  Filename := AFilename;
  HasFilename := True;
end;

{ the usual texts, the same on each system }
function ErrnoText(Code: Integer): string;
begin
  case Code of
    1: Result := 'Operation not permitted';
    2: Result := 'No such file or directory';
    5: Result := 'Input/output error';
    9: Result := 'Bad file descriptor';
    13: Result := 'Permission denied';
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
  else
    Result := SysErrorMessage(Code);
  end;
end;

{ OSError subclass for errno, with the file name }
function OsErr(Code: Integer; const AFile: string): ETarOSError;
var
  T: string;
begin
  T := ErrnoText(Code);
  case Code of
    2: Result := ETarFileNotFoundError.CreateErrnoFile(Code, T, AFile);
    17: Result := ETarFileExistsError.CreateErrnoFile(Code, T, AFile);
    20: Result := ETarNotADirectoryError.CreateErrnoFile(Code, T, AFile);
    21: Result := ETarIsADirectoryError.CreateErrnoFile(Code, T, AFile);
    1, 13: Result := ETarPermissionError.CreateErrnoFile(Code, T, AFile);
  else
    Result := ETarOSError.CreateErrnoFile(Code, T, AFile);
  end;
end;

{ OSError with two file names (os.link, os.symlink) }
function OsErr2(Code: Integer; const A, B: string): ETarOSError;
begin
  Result := OsErr(Code, A);
  Result.Message := SysUtils.Format('[Errno %d] %s: %s -> %s',
    [Code, ErrnoText(Code), TarPyStrRepr(A), TarPyStrRepr(B)]);
end;

{ the name of the Python class; a class stands before the ones that it derives
  from }
function TarExcName(E: Exception): string;
begin
  if E is EAbsolutePathError then Exit('AbsolutePathError');
  if E is EOutsideDestinationError then Exit('OutsideDestinationError');
  if E is ESpecialFileError then Exit('SpecialFileError');
  if E is EAbsoluteLinkError then Exit('AbsoluteLinkError');
  if E is ELinkOutsideDestinationError then
    Exit('LinkOutsideDestinationError');
  if E is ELinkFallbackError then Exit('LinkFallbackError');
  if E is EFilterError then Exit('FilterError');
  if E is EEmptyHeaderError then Exit('EmptyHeaderError');
  if E is ETruncatedHeaderError then Exit('TruncatedHeaderError');
  if E is EEOFHeaderError then Exit('EOFHeaderError');
  if E is EInvalidHeaderError then Exit('InvalidHeaderError');
  if E is ESubsequentHeaderError then Exit('SubsequentHeaderError');
  if E is EHeaderError then Exit('HeaderError');
  if E is EExtractError then Exit('ExtractError');
  if E is EReadError then Exit('ReadError');
  if E is ECompressionError then Exit('CompressionError');
  if E is EStreamError then Exit('StreamError');
  if E is ETarError then Exit('TarError');
  if E is ETarFileNotFoundError then Exit('FileNotFoundError');
  if E is ETarFileExistsError then Exit('FileExistsError');
  if E is ETarNotADirectoryError then Exit('NotADirectoryError');
  if E is ETarIsADirectoryError then Exit('IsADirectoryError');
  if E is ETarPermissionError then Exit('PermissionError');
  if E is ETarBadGzipFile then Exit('BadGzipFile');
  if E is ETarUnsupportedOperation then Exit('UnsupportedOperation');
  if E is ETarOSError then Exit('OSError');
  if E is ETarEOFError then Exit('EOFError');
  if E is ETarValueError then Exit('ValueError');
  if E is ETarKeyError then Exit('KeyError');
  if E is ETarTypeError then Exit('TypeError');
  if E is ETarOverflowError then Exit('OverflowError');
  if E is ETarAttributeError then Exit('AttributeError');
  if E is ETarIndexError then Exit('IndexError');
  if E is ETarZlibError then Exit('error');
  if E is ELzmaError then Exit('LZMAError');
  if E is EPyRuntimeError then Exit('RuntimeError');
  if E is ECodecsUnicodeEncodeError then Exit('UnicodeEncodeError');
  if E is ECodecsUnicodeDecodeError then Exit('UnicodeDecodeError');
  if E is ECodecsLookupError then Exit('LookupError');
  Result := E.ClassName;
end;

{ ---- TTarPaxDict ---- }

{ a dictionary of texts that keeps the order; there are only a few keys }
function TTarPaxDict.Count: Integer;
begin
  Result := Length(Keys);
end;

function TTarPaxDict.IndexOf(const Key: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Keys) do
    if Keys[I] = Key then
      Exit(I);
  Result := -1;
end;

function TTarPaxDict.Has(const Key: string): Boolean;
begin
  Result := IndexOf(Key) >= 0;
end;

function TTarPaxDict.Get(const Key: string; const Default: string): string;
var
  I: Integer;
begin
  I := IndexOf(Key);
  if I < 0 then
    Result := Default
  else
    Result := Values[I];
end;

{ a known key keeps its place }
procedure TTarPaxDict.Put(const Key, Value: string);
var
  I: Integer;
begin
  I := IndexOf(Key);
  if I >= 0 then
    Values[I] := Value
  else
  begin
    SetLength(Keys, Length(Keys) + 1);
    SetLength(Values, Length(Values) + 1);
    Keys[High(Keys)] := Key;
    Values[High(Values)] := Value;
  end;
end;

{ both arrays change together }
procedure TTarPaxDict.Clear;
begin
  Keys := nil;
  Values := nil;
end;

{ real copies, so that a change here does not reach the other one }
procedure TTarPaxDict.Assign(Src: TTarPaxDict);
begin
  Keys := Copy(Src.Keys);
  Values := Copy(Src.Values);
end;

function TTarPaxDict.Clone: TTarPaxDict;
begin
  Result := TTarPaxDict.Create;
  Result.Assign(Self);
end;

{ ---- TTarNum ---- }

{ a number of a header: int, float or None }
function TarNumInt(V: Int64): TTarNum;
begin
  Result.Kind := tnInt;
  Result.I := V;
  Result.F := V;
end;

function TarNumFloat(V: Double): TTarNum;
begin
  Result.Kind := tnFloat;
  Result.I := 0;
  Result.F := V;
end;

function TarNumNone: TTarNum;
begin
  Result.Kind := tnNone;
  Result.I := 0;
  Result.F := 0;
end;

{ repr() of the number }
function TarNumRepr(const N: TTarNum): string;
begin
  case N.Kind of
    tnNone: Result := 'None';
    tnInt: Result := IntToStr(N.I);
  else
    Result := PythonFloatRepr(N.F);
  end;
end;

{ int(x) of a float }
function FloatToInt(F: Double): Int64;
begin
  { int() refuses these too }
  if IsNan(F) then
    raise ETarValueError.Create('cannot convert float NaN to integer');
  if IsInfinite(F) then
    raise ETarOverflowError.Create(
      'cannot convert float infinity to integer');
  if (F >= 9.2233720368547758e18) or (F < -9.2233720368547758e18) then
    raise ETarOverflowError.Create('int too large for the port');
  Result := Trunc(F);
end;

{ int(N) }
function NumToInt(const N: TTarNum; const What: string): Int64;
begin
  case N.Kind of
    tnInt: Result := N.I;
    tnFloat: Result := FloatToInt(N.F);
  else
    raise ETarTypeError.Create(
      'int() argument must be a string, a bytes-like object or a real ' +
      'number, not ''NoneType''');
  end;
end;

{ ---- module functions ---- }

{ str.encode() and bytes.decode() }
function EncodeStr(const S, Encoding, Errors: string): string;
begin
  Result := BytesToStr(CodecEncodeText(S, Encoding, Errors));
end;

function DecodeStr(const B, Encoding, Errors: string): string;
begin
  Result := CodecDecodeBytes(StrToBytes(B), Encoding, Errors);
end;

{ a text for a field of fixed length, cut or filled with zeros }
function Stn(const S: string; Length_: Integer;
  const Encoding, Errors: string): string;
var
  B: string;
begin
  B := EncodeStr(S, Encoding, Errors);
  Result := Copy(B, 1, Length_) + RepeatChar(#0, Length_ - Length(B));
end;

{ the text of a field up to the first zero }
function Nts(const S: string; const Encoding, Errors: string): string;
var
  P: Integer;
  B: string;
begin
  B := S;
  P := Pos(#0, B);
  if P > 0 then
    B := Copy(B, 1, P - 1);
  Result := DecodeStr(B, Encoding, Errors);
end;

{ the number in a field: octal digits, or bytes when the first one is 128 or
  255 }
function Nti(const S: string): Int64;
var
  I: Integer;
  N: QWord;
  T: string;
  Neg: Boolean;
begin
  if Length(S) = 0 then
    raise ETarIndexError.Create('index out of range');
  if Ord(S[1]) in [$80, $FF] then
  begin
    { base-256; values past Int64 are an adaptation }
    Neg := Ord(S[1]) = $FF;
    N := 0;
    for I := 2 to Length(S) do
    { more than fits }
    begin
      if (not Neg) and (N shr 55 <> 0) then
        raise EInvalidHeaderError.Create('invalid header');
      N := (N shl 8) or Ord(S[I]);
    end;
    if Neg then
    begin
      { -(256 ** (len(s) - 1) - n) }
      if Length(S) - 1 >= 8 then
      begin
        { more than eight bytes: the upper ones may only repeat the sign }
        for I := 2 to Length(S) - 8 do
          if Ord(S[I]) <> $FF then
            raise EInvalidHeaderError.Create('invalid header');
        Result := Int64(N);
        if (Length(S) - 1 > 8) and (Result >= 0) then
          raise EInvalidHeaderError.Create('invalid header');
        if Length(S) - 1 = 8 then
          Result := Int64(N);
      end
      else
        { a short field: subtract what the sign stands for }
        Result := Int64(N) - (Int64(1) shl (8 * (Length(S) - 1)));
    end
    else
    begin
      if N > QWord(High(Int64)) then
        raise EInvalidHeaderError.Create('invalid header');
      Result := Int64(N);
    end;
  end
  else
  begin
    { the usual form: octal digits }
    try
      T := Nts(S, 'ascii', 'strict');
    except
      on ECodecsUnicodeError do
        raise EInvalidHeaderError.Create('invalid header');
    end;
    T := PyStrip(T);
    { an empty field counts as 0 }
    if T = '' then
      T := '0';
    if not PyParseInt(T, 8, Result) then
      raise EInvalidHeaderError.Create('invalid header');
  end;
end;

{ the other way: octal when it fits, else bytes, which only GNU allows }
function Itn(N: Int64; Digits: Integer; Format: Integer): string;
var
  I: Integer;
  V: Int64;
  Lim: QWord;
begin
  { one place is for the zero at the end }
  if (N >= 0) and ((Digits - 1) * 3 < 63) and
    (N < Int64(1) shl ((Digits - 1) * 3)) then
  begin
    Result := OctStr(N, Digits - 1) + #0;
    Exit;
  end;
  if Format = GNU_FORMAT then
  begin
    if (Digits - 1) * 8 < 63 then
    begin
      { can it be written in the bytes that are left? }
      Lim := QWord(1) shl ((Digits - 1) * 8);
      if not ((N >= -Int64(Lim)) and (N < Int64(Lim))) then
        raise ETarValueError.Create('overflow in number field');
    end;
    { the first byte marks this form and holds the sign }
    if N >= 0 then
      Result := #$80
    else
      Result := #$FF;
    SetLength(Result, Digits);
    V := N;
    for I := Digits downto 2 do
    begin
      Result[I] := Chr(V and $FF);
      { keep the sign, so that a negative number fills up with ones }
      V := SarInt64(V, 8);
    end;
    Exit;
  end;
  raise ETarValueError.Create('overflow in number field');
end;

{ the same for a number of a header }
function ItnNum(const N: TTarNum; Digits: Integer; Format: Integer): string;
begin
  Result := Itn(NumToInt(N, ''), Digits, Format);
end;

{ both sums of a header; old programs added signed bytes }
procedure CalcChksums(const Buf: string; out Unsigned, Signed: Int64);
var
  I: Integer;
  B: Byte;
begin
  { the field of the sum itself counts as eight spaces }
  Unsigned := 256;
  Signed := 256;
  for I := 1 to 512 do
  begin
    { so skip it }
    if (I >= 149) and (I <= 156) then
      Continue;
    B := Ord(Buf[I]);
    Unsigned := Unsigned + B;
    Signed := Signed + ShortInt(B);
  end;
end;

{ ---- TTarFileObj ---- }

{ what a file object does unless its class knows better }
procedure TTarFileObj.Write(const S: string);
begin
  raise ETarUnsupportedOperation.Create('write');
end;

function TTarFileObj.Seek(Pos: Int64; Whence: Integer): Int64;
begin
  Result := 0;
  raise ETarUnsupportedOperation.Create('seek');
end;

procedure TTarFileObj.Close;
begin
end;

function TTarFileObj.Closed: Boolean;
begin
  Result := False;
end;

function TTarFileObj.Seekable: Boolean;
begin
  Result := True;
end;

function TTarFileObj.GetName(out AName: string): Boolean;
begin
  AName := '';
  Result := False;
end;

{ copyfileobj(src, dst, length, exception, bufsize) }
type
  TExcKind = (ekOSError, ekReadError);

procedure CopyFileObj(Src, Dst: TTarFileObj; Length_: Int64;
  HasLength: Boolean; Exc: TExcKind; BufSize: Int64);
var
  Blocks, Remainder, B: Int64;
  Buf: string;

  { the kind of error is the choice of the caller }
  procedure Fail;
  begin
    if Exc = ekReadError then
      raise EReadError.Create('unexpected end of data')
    else
      raise ETarOSError.Create('unexpected end of data');
  end;

begin
  { the default of Python }
  if BufSize <= 0 then
    BufSize := 16 * 1024;
  if HasLength and (Length_ = 0) then
    Exit;
  if not HasLength then
  begin
    { shutil.copyfileobj }
    repeat
      Buf := Src.Read(BufSize);
      if Buf = '' then
        Break;
      Dst.Write(Buf);
    until False;
    Exit;
  end;
  { whole blocks first, then the rest }
  Blocks := Length_ div BufSize;
  Remainder := Length_ mod BufSize;
  B := 0;
  while B < Blocks do
  begin
    Buf := Src.Read(BufSize);
    if Length(Buf) < BufSize then
      Fail;
    Dst.Write(Buf);
    Inc(B);
  end;
  if Remainder <> 0 then
  begin
    Buf := Src.Read(Remainder);
    if Length(Buf) < Remainder then
      Fail;
    Dst.Write(Buf);
  end;
end;

{ ---- TTarStreamFile ---- }

{ a stream as a file object; AOwns frees it at the end }
constructor TTarStreamFile.Create(AStream: TStream; AOwns: Boolean;
  const AName: string; AHasName: Boolean);
begin
  inherited Create;
  FStream := AStream;
  FOwns := AOwns;
  FName := AName;
  FHasName := AHasName;
  FReadable := True;
  FWritable := True;
end;

{$IFDEF UNIX}
type
  { a THandleStream that closes its descriptor }
  TTarFdStream = class(THandleStream)
  public
    destructor Destroy; override;
  end;

destructor TTarFdStream.Destroy;
begin
  if Handle >= 0 then
    fpClose(Handle);
  inherited Destroy;
end;

{ io.open(name, mode): the open(2) flags and errno of CPython }
constructor TTarStreamFile.CreateOpen(const AName, AMode: string);
var
  M: string;
  Flags: LongInt;
  Fd: LongInt;
  St: BaseUnix.Stat;
begin
  inherited Create;
  FOwns := True;
  FName := AName;
  FHasName := True;
  { bytes are the only kind here }
  M := StringReplace(AMode, 'b', '', [rfReplaceAll]);
  if M = 'r' then
    Flags := O_RDONLY
  else if M = 'r+' then
    Flags := O_RDWR
  else if M = 'x' then
    Flags := O_WRONLY or O_CREAT or O_EXCL
  else if M = 'a' then
    Flags := O_WRONLY or O_CREAT or O_APPEND
  else
    Flags := O_WRONLY or O_CREAT or O_TRUNC;
  { the rights 666, less those that umask takes away }
  Fd := fpOpen(AName, Flags, &666);
  if Fd < 0 then
    raise OsErr(fpgeterrno, AName);
  { a directory can be opened for reading, but Python refuses it }
  if (fpFStat(Fd, St) = 0) and fpS_ISDIR(St.st_mode) then
  begin
    fpClose(Fd);
    raise OsErr(21, AName);
  end;
  FStream := TTarFdStream.Create(Fd);
  { so that Tell gives the right place }
  if M = 'a' then
    FStream.Seek(0, soEnd);
  FReadable := (M = 'r') or (M = 'r+');
  FWritable := M <> 'r';
end;
{$ELSE}
constructor TTarStreamFile.CreateOpen(const AName, AMode: string);
var
  M: string;
begin
  inherited Create;
  FOwns := True;
  FName := AName;
  FHasName := True;
  M := StringReplace(AMode, 'b', '', [rfReplaceAll]);
  if DirectoryExists(AName) then
  begin
    if M = 'r' then
      raise OsErr(21, AName)
    else if M = 'x' then
      raise OsErr(17, AName)
    else
      raise OsErr(21, AName);
  end;
  if (M = 'r') or (M = 'r+') then
  begin
    if not FileExists(AName) then
      raise OsErr(2, AName);
    try
      if M = 'r' then
        FStream := TFileStream.Create(AName, fmOpenRead or fmShareDenyNone)
      else
        FStream := TFileStream.Create(AName, fmOpenReadWrite);
    except
      on E: EStreamError do
        raise OsErr(13, AName);
      on E: EFOpenError do
        raise OsErr(13, AName);
    end;
    FReadable := True;
    FWritable := M = 'r+';
  end
  else
  begin
    { mode x never replaces a file }
    if (M = 'x') and FileExists(AName) then
      raise OsErr(17, AName);
    if (ExtractFileDir(AName) <> '') and
      not DirectoryExists(ExtractFileDir(AName)) then
      raise OsErr(2, AName);
    { there is no real mode for appending, so go to the end }
    try
      if (M = 'a') and FileExists(AName) then
      begin
        FStream := TFileStream.Create(AName, fmOpenReadWrite);
        FStream.Seek(0, soEnd);
      end
      else
        FStream := TFileStream.Create(AName, fmCreate);
    except
      on E: EFCreateError do
        raise OsErr(13, AName);
      on E: EFOpenError do
        raise OsErr(13, AName);
    end;
    FReadable := False;
    FWritable := True;
  end;
end;

{$ENDIF}

{ the stream goes too if it belongs to this object }
destructor TTarStreamFile.Destroy;
begin
  if FOwns then
    FreeAndNil(FStream);
  inherited Destroy;
end;

{ the error of Python for a closed file }
procedure TTarStreamFile.CheckOpen;
begin
  if FClosed then
    raise ETarValueError.Create('I/O operation on closed file.');
end;

{ up to Size bytes; a negative number means all }
function TTarStreamFile.Read(Size: Int64): string;
var
  Avail, N: Int64;
begin
  CheckOpen;
  if not FReadable then
    raise ETarUnsupportedOperation.Create('read');
  Avail := FStream.Size - FStream.Position;
  if Avail < 0 then
    Avail := 0;
  if (Size < 0) or (Size > Avail) then
    Size := Avail;
  Result := '';
  if Size <= 0 then
    Exit;
  SetLength(Result, Size);
  N := FStream.Read(Result[1], Size);
  SetLength(Result, N);
end;

{ write at the current place, which may lie behind the end }
procedure TTarStreamFile.Write(const S: string);
var
  P, Sz: Int64;
  Z: string;
begin
  CheckOpen;
  if not FWritable then
    raise ETarUnsupportedOperation.Create('write');
  if S = '' then
    Exit;
  P := FStream.Position;
  Sz := FStream.Size;
  if P > Sz then
  begin
    { BytesIO and files fill the gap with zero bytes }
    FStream.Position := Sz;
    Z := RepeatChar(#0, P - Sz);
    FStream.WriteBuffer(Z[1], Length(Z));
  end;
  FStream.WriteBuffer(S[1], Length(S));
end;

function TTarStreamFile.Tell: Int64;
begin
  CheckOpen;
  Result := FStream.Position;
end;

function TTarStreamFile.Seek(Pos: Int64; Whence: Integer): Int64;
var
  Target: Int64;
begin
  CheckOpen;
  case Whence of
    0: Target := Pos;
    1: Target := FStream.Position + Pos;
    2: Target := FStream.Size + Pos;
  else
    raise ETarValueError.CreateFmt(
      'invalid whence (%d, should be 0, 1 or 2)', [Whence]);
  end;
  { a file has no place before its start }
  if Target < 0 then
    raise ETarValueError.CreateFmt('negative seek value %d', [Target]);
  FStream.Position := Target;
  Result := Target;
end;

{ closing twice is fine }
procedure TTarStreamFile.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  if FOwns then
    FreeAndNil(FStream);
end;

function TTarStreamFile.Closed: Boolean;
begin
  Result := FClosed;
end;

function TTarStreamFile.Seekable: Boolean;
begin
  CheckOpen;
  Result := True;
end;

function TTarStreamFile.GetName(out AName: string): Boolean;
begin
  AName := FName;
  Result := FHasName;
end;

{ ---- TTarBufferedReader (Modules/_io/bufferedio.c) ---- }

{ a buffer in front of a slow file; the names are those of the C code }
constructor TTarBufferedReader.Create(ARaw: TTarFileObj; AOwnsRaw: Boolean;
  ABufSize: Int64);
begin
  inherited Create;
  FRaw := ARaw;
  FOwnsRaw := AOwnsRaw;
  FBufSize := ABufSize;
  SetLength(FBuf, FBufSize);
  FPos := 0;
  FRawPos := 0;
  { -1 stands for an empty buffer }
  FReadEnd := -1;
  FAbsPos := -1;
  { not every file knows its place }
  try
    RawTell;
  except
    FAbsPos := -1;
  end;
end;

destructor TTarBufferedReader.Destroy;
begin
  if FOwnsRaw then
    FreeAndNil(FRaw);
  inherited Destroy;
end;

{ bytes in the buffer that were not read yet }
function TTarBufferedReader.ReadAhead: Int64;
begin
  if FReadEnd <> -1 then
    Result := FReadEnd - FPos
  else
    Result := 0;
end;

{ how far the file is ahead of the reader }
function TTarBufferedReader.RawOffset: Int64;
begin
  if (FReadEnd <> -1) and (FRawPos >= 0) then
    Result := FRawPos - FPos
  else
    Result := 0;
end;

{ ask the file for its place }
function TTarBufferedReader.RawTell: Int64;
begin
  Result := FRaw.Tell;
  if Result < 0 then
    raise ETarOSError.Create('Raw stream returned invalid position');
  FAbsPos := Result;
end;

{ read into Dest from the place At on }
function TTarBufferedReader.RawRead(var Dest: string; At, Len: Int64): Int64;
var
  Data: string;
begin
  Data := FRaw.Read(Len);
  Result := Length(Data);
  if Result > Len then
    raise ETarOSError.CreateFmt('raw readinto() returned invalid length ' +
      '%d (should have been between 0 and %d)', [Result, Len]);
  { zero bytes means the end }
  if Result > 0 then
  begin
    Move(Data[1], Dest[At + 1], Result);
    if FAbsPos <> -1 then
      Inc(FAbsPos, Result);
  end;
end;

{ add what one reading gives behind the data in the buffer }
function TTarBufferedReader.FillBuffer: Int64;
var
  Start, Len, N: Int64;
begin
  if FReadEnd <> -1 then
    Start := FReadEnd
  else
    Start := 0;
  Len := FBufSize - Start;
  N := RawRead(FBuf, Start, Len);
  if N <= 0 then
    Exit(N);
  FReadEnd := Start + N;
  FRawPos := Start + N;
  Result := N;
end;

{ forget the buffer }
procedure TTarBufferedReader.ResetBuf;
begin
  FReadEnd := -1;
end;

{ what is still in the buffer may be read after closing }
procedure TTarBufferedReader.CheckOpen;
begin
  if FClosed and (ReadAhead = 0) then
    raise ETarValueError.Create('read of closed file');
end;

{ exactly N bytes, unless the file ends before }
function TTarBufferedReader.ReadGeneric(N: Int64): string;
var
  CurrentSize, Remaining, Written, R: Int64;
begin
  CurrentSize := ReadAhead;
  { all of it is in the buffer }
  if N <= CurrentSize then
  begin
    Result := Copy(FBuf, FPos + 1, N);
    Inc(FPos, N);
    Exit;
  end;
  SetLength(Result, N);
  Remaining := N;
  Written := 0;
  { take what is there }
  if CurrentSize > 0 then
  begin
    Move(FBuf[FPos + 1], Result[1], CurrentSize);
    Dec(Remaining, CurrentSize);
    Inc(Written, CurrentSize);
    Inc(FPos, CurrentSize);
  end;
  ResetBuf;
  { whole blocks go directly to the result }
  while Remaining > 0 do
  begin
    { MINUS_LAST_BLOCK }
    R := (Remaining div FBufSize) * FBufSize;
    if R = 0 then
      Break;
    R := RawRead(Result, Written, R);
    if R = 0 then
    begin
      SetLength(Result, Written);
      Exit;
    end;
    Dec(Remaining, R);
    Inc(Written, R);
  end;
  { the rest comes through the buffer }
  FPos := 0;
  FRawPos := 0;
  FReadEnd := 0;
  while (Remaining > 0) and (FReadEnd < FBufSize) do
  begin
    R := FillBuffer;
    if R = 0 then
    begin
      SetLength(Result, Written);
      Exit;
    end;
    { all of this round is needed }
    if Remaining > R then
    begin
      Move(FBuf[FPos + 1], Result[Written + 1], R);
      Inc(Written, R);
      Inc(FPos, R);
      Dec(Remaining, R);
    end
    else if Remaining > 0 then
    begin
      { only a part of it }
      Move(FBuf[FPos + 1], Result[Written + 1], Remaining);
      Inc(Written, Remaining);
      Inc(FPos, Remaining);
      Remaining := 0;
    end;
    if Remaining = 0 then
      Break;
  end;
  SetLength(Result, Written);
end;

{ the buffer, then all that the file has }
function TTarBufferedReader.ReadAll: string;
var
  CurrentSize: Int64;
  Data, Tmp: string;
begin
  CurrentSize := ReadAhead;
  Data := '';
  if CurrentSize > 0 then
  begin
    Data := Copy(FBuf, FPos + 1, CurrentSize);
    Inc(FPos, CurrentSize);
  end;
  ResetBuf;
  Tmp := FRaw.Read(-1);
  if FAbsPos <> -1 then
    Inc(FAbsPos, Length(Tmp));
  Result := Data + Tmp;
end;

{ -1 stands for all }
function TTarBufferedReader.Read(Size: Int64): string;
begin
  if Size < -1 then
    raise ETarValueError.Create('read length must be non-negative or -1');
  CheckOpen;
  if Size = -1 then
    Result := ReadAll
  else
    Result := ReadGeneric(Size);
end;

{ a line with its line end, or at most Limit bytes }
function TTarBufferedReader.ReadLine(Limit: Int64): string;
var
  N, I, R: Int64;
  Found: Int64;
begin
  CheckOpen;
  Result := '';
  N := ReadAhead;
  if (Limit >= 0) and (N > Limit) then
    N := Limit;
  Found := -1;
  { look in the buffer first }
  for I := 0 to N - 1 do
    if FBuf[FPos + I + 1] = #10 then
    begin
      Found := I;
      Break;
    end;
  if Found >= 0 then
  begin
    Result := Copy(FBuf, FPos + 1, Found + 1);
    Inc(FPos, Found + 1);
    Exit;
  end;
  { the limit is reached }
  if N = Limit then
  begin
    Result := Copy(FBuf, FPos + 1, N);
    Inc(FPos, N);
    Exit;
  end;
  { no line end yet: take all and go on }
  Result := Copy(FBuf, FPos + 1, N);
  Inc(FPos, N);
  if Limit >= 0 then
    Dec(Limit, N);
  while True do
  begin
    ResetBuf;
    R := FillBuffer;
    if R <= 0 then
      Break;
    N := R;
    if (Limit >= 0) and (N > Limit) then
      N := Limit;
    Found := -1;
    { look in the new data }
    for I := 0 to N - 1 do
      if FBuf[I + 1] = #10 then
      begin
        Found := I;
        Break;
      end;
    if Found >= 0 then
    begin
      Result := Result + Copy(FBuf, 1, Found + 1);
      FPos := Found + 1;
      Break;
    end;
    Result := Result + Copy(FBuf, 1, N);
    FPos := N;
    if N = Limit then
      Break;
    if Limit >= 0 then
      Dec(Limit, N);
  end;
end;

{ what comes next, without moving on; at least one byte unless at the end }
function TTarBufferedReader.Peek(N: Int64): string;
var
  Have: Int64;
begin
  CheckOpen;
  Have := ReadAhead;
  if Have > 0 then
    Exit(Copy(FBuf, FPos + 1, Have));
  ResetBuf;
  FPos := 0;
  if FillBuffer <= 0 then
    Exit('');
  FPos := 0;
  Result := Copy(FBuf, 1, FReadEnd);
end;

{ the place of the reader, not the one of the file }
function TTarBufferedReader.Tell: Int64;
begin
  Result := RawTell - RawOffset;
  if Result < 0 then
    Result := 0;
end;

{ a place inside the buffer needs no work on the file }
function TTarBufferedReader.Seek(Pos: Int64; Whence: Integer): Int64;
var
  Current, Avail, Off, Target: Int64;
begin
  if not (Whence in [0, 1, 2]) then
    raise ETarValueError.CreateFmt('whence value %d unsupported', [Whence]);
  if FClosed and (ReadAhead = 0) then
    raise ETarValueError.Create('seek of closed file');
  if not FRaw.Seekable then
    raise ETarUnsupportedOperation.Create('File or stream is not seekable.');
  Target := Pos;
  { from the end the place is not known, so ask the file }
  if Whence <> 2 then
  begin
    if FAbsPos <> -1 then
      Current := FAbsPos
    else
      Current := RawTell;
    Avail := ReadAhead;
    if Avail > 0 then
    begin
      { the distance from the current place }
      if Whence = 0 then
        Off := Target - (Current - RawOffset)
      else
        Off := Target;
      if (Off >= -FPos) and (Off <= Avail) then
      begin
        Inc(FPos, Off);
        Exit(Current - Avail + Off);
      end;
    end;
  end;
  { the file is ahead of the reader }
  if Whence = 1 then
    Dec(Target, RawOffset);
  Result := FRaw.Seek(Target, Whence);
  if Result < 0 then
    raise ETarOSError.Create('Raw stream returned invalid position');
  FAbsPos := Result;
  FRawPos := -1;
  ResetBuf;
end;

{ closes the file below as well }
procedure TTarBufferedReader.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  FRaw.Close;
end;

function TTarBufferedReader.Closed: Boolean;
begin
  Result := FRaw.Closed;
end;

function TTarBufferedReader.Seekable: Boolean;
begin
  Result := FRaw.Seekable;
end;

function TTarBufferedReader.GetName(out AName: string): Boolean;
begin
  Result := FRaw.GetName(AName);
end;

{ ---- decompressors ---- }

type
  { the common form of the three decompressors }
  TTarDecompressor = class
  public
    Eof: Boolean;
    NeedsInput: Boolean;
    UnusedData: string;
    constructor Create; virtual;
    function Decompress(const Data: string;
      MaxLength: Int64): string; virtual; abstract;
  end;
  TTarDecompressorClass = class of TTarDecompressor;

  { zlib._ZlibDecompressor(wbits=-15) }
  TTarZlibDecompressor = class(TTarDecompressor)
  private
    FStrm: z_stream;
    FInput: string;
    FInit: Boolean;
  public
    constructor Create; override;
    destructor Destroy; override;
    function Decompress(const Data: string;
      MaxLength: Int64): string; override;
  end;

  { lzma.LZMADecompressor() }
  TTarLzmaDecompressor = class(TTarDecompressor)
  private
    FDec: TLzmaDecompressor;
  public
    constructor Create; override;
    destructor Destroy; override;
    function Decompress(const Data: string;
      MaxLength: Int64): string; override;
  end;

  { bz2.BZ2Decompressor() }
  TTarBz2Decompressor = class(TTarDecompressor)
  private
    FDec: TBz2Decompressor;
  public
    constructor Create; override;
    destructor Destroy; override;
    function Decompress(const Data: string;
      MaxLength: Int64): string; override;
  end;

{ at the start there is nothing to work on }
constructor TTarDecompressor.Create;
begin
  inherited Create;
  NeedsInput := True;
end;

{ zlib.error with the text of the library, or a text for the number }
procedure RaiseZlib(Err: Integer; const Msg: string; const Strm: z_stream);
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
    raise ETarZlibError.CreateFmt('Error %d %s', [Err, Msg])
  else
    raise ETarZlibError.CreateFmt('Error %d %s: %s', [Err, Msg, ZMsg]);
end;

constructor TTarZlibDecompressor.Create;
var
  Err: Integer;
begin
  inherited Create;
  { the library wants all fields zero }
  FillChar(FStrm, SizeOf(FStrm), 0);
  Err := inflateInit2_(FStrm, -15, zlibVersion, SizeOf(FStrm));
  if Err <> Z_OK then
    RaiseZlib(Err, 'while creating decompression object', FStrm);
  FInit := True;
  FInput := '';
end;

destructor TTarZlibDecompressor.Destroy;
begin
  if FInit then
    inflateEnd(FStrm);
  inherited Destroy;
end;

{ at most MaxLength bytes; input that is left waits for the next call }
function TTarZlibDecompressor.Decompress(const Data: string;
  MaxLength: Int64): string;
var
  InStr, Buf: string;
  Err, Want, Got: Integer;
  OutLen: Int64;
begin
  if Eof then
    raise ETarEOFError.Create('End of stream already reached');
  Result := '';
  { what the last call left over comes first }
  InStr := FInput + Data;
  FInput := '';
  if InStr <> '' then
  begin
    FStrm.next_in := pBytef(@InStr[1]);
    FStrm.avail_in := Length(InStr);
  end
  else
  begin
    FStrm.next_in := nil;
    FStrm.avail_in := 0;
  end;
  OutLen := 0;
  Err := Z_OK;
  repeat
    if MaxLength >= 0 then
    begin
      { enough for this call }
      if OutLen >= MaxLength then
        Break;
      Want := Integer(Min64(MaxLength - OutLen, 65536));
    end
    else
      Want := 65536;
    SetLength(Buf, Want);
    FStrm.next_out := pBytef(@Buf[1]);
    FStrm.avail_out := Want;
    Err := inflate(FStrm, Z_SYNC_FLUSH);
    Got := Want - Integer(FStrm.avail_out);
    if Got > 0 then
    begin
      Result := Result + Copy(Buf, 1, Got);
      Inc(OutLen, Got);
    end;
  { room left in the buffer: there is nothing more }
  until FStrm.avail_out <> 0;
  { the end of the data }
  if Err = Z_STREAM_END then
  begin
    Eof := True;
    inflateEnd(FStrm);
    FInit := False;
  end
  else if (Err <> Z_OK) and (Err <> Z_BUF_ERROR) then
  begin
    { the text goes away, so the library must not point to it }
    FStrm.next_in := nil;
    RaiseZlib(Err, 'while decompressing data', FStrm);
  end;
  if Eof then
  begin
    NeedsInput := False;
    { bytes behind the end belong to something else }
    if FStrm.avail_in > 0 then
      UnusedData := Copy(InStr, Length(InStr) - Integer(FStrm.avail_in) + 1,
        FStrm.avail_in);
  end
  else if FStrm.avail_in = 0 then
    NeedsInput := True
  else
  begin
    NeedsInput := False;
    { keep the input that was not used }
    FInput := Copy(InStr, Length(InStr) - Integer(FStrm.avail_in) + 1,
      FStrm.avail_in);
  end;
end;

{ finds the kind of the data by itself }
constructor TTarLzmaDecompressor.Create;
begin
  inherited Create;
  FDec := TLzmaDecompressor.Create(FORMAT_AUTO);
end;

destructor TTarLzmaDecompressor.Destroy;
begin
  FDec.Free;
  inherited Destroy;
end;

{ the same through the unit Lzma }
function TTarLzmaDecompressor.Decompress(const Data: string;
  MaxLength: Int64): string;
begin
  if FDec.Eof then
    raise ETarEOFError.Create('Already at end of stream');
  Result := BytesToStr(FDec.Decompress(StrToBytes(Data), MaxLength));
  Eof := FDec.Eof;
  NeedsInput := FDec.NeedsInput;
  UnusedData := BytesToStr(FDec.UnusedData);
end;

{ The errors of Bz2X as those of this unit }
function Bz2Decompress(Dec: TBz2Decompressor; const Data: string;
  MaxLength: Int64): string;
begin
  try
    Result := BytesToStr(Dec.Decompress(StrToBytes(Data), MaxLength));
  except
    on E: EPyOSError do
      raise ETarOSError.Create(E.Message);
    on E: EPyEOFError do
      raise ETarEOFError.Create(E.Message);
  end;
end;

constructor TTarBz2Decompressor.Create;
begin
  inherited Create;
  FDec := TBz2Decompressor.Create;
end;

destructor TTarBz2Decompressor.Destroy;
begin
  FDec.Free;
  inherited Destroy;
end;

{ the same through the unit Bz2X }
function TTarBz2Decompressor.Decompress(const Data: string;
  MaxLength: Int64): string;
begin
  Result := Bz2Decompress(FDec, Data, MaxLength);
  Eof := FDec.Eof;
  NeedsInput := FDec.NeedsInput;
  UnusedData := BytesToStr(FDec.UnusedData);
end;

{ ---- _compression.DecompressReader ---- }

type
  { a compressed file that reads like a plain one }
  TTarDecompressReader = class(TTarFileObj)
  protected
    FFp: TTarFileObj;
    FEof: Boolean;
    FPos: Int64;
    FSize: Int64;
    FFactory: TTarDecompressorClass;
    FDecomp: TTarDecompressor;
    { trailing_error: ends the reading after a complete stream; nil: none }
    FTrailingError: ExceptClass;
    FClosed: Boolean;
    procedure NewDecompressor;
    procedure Rewind; virtual;
  public
    constructor Create(AFp: TTarFileObj; AFactory: TTarDecompressorClass;
      ATrailingError: ExceptClass);
    destructor Destroy; override;
    function Read(Size: Int64 = -1): string; override;
    function ReadAllRaw: string;
    function Tell: Int64; override;
    function Seek(Offset: Int64; Whence: Integer = 0): Int64; override;
    procedure Close; override;
    function Closed: Boolean; override;
    function Seekable: Boolean; override;
  end;

constructor TTarDecompressReader.Create(AFp: TTarFileObj;
  AFactory: TTarDecompressorClass; ATrailingError: ExceptClass);
begin
  inherited Create;
  FFp := AFp;
  FEof := False;
  FPos := 0;
  { -1: the size is only known after reading to the end }
  FSize := -1;
  FFactory := AFactory;
  FTrailingError := ATrailingError;
  FDecomp := FFactory.Create;
end;

destructor TTarDecompressReader.Destroy;
begin
  FDecomp.Free;
  inherited Destroy;
end;

{ one stream has ended, and another may follow }
procedure TTarDecompressReader.NewDecompressor;
begin
  FreeAndNil(FDecomp);
  FDecomp := FFactory.Create;
end;

{ one piece of data, at most Size bytes }
function TTarDecompressReader.Read(Size: Int64): string;
var
  RawBlock, Data: string;
  HaveData: Boolean;
begin
  if Size < 0 then
    Exit(ReadAllRaw);
  if (Size = 0) or FEof then
    Exit('');
  Data := '';
  HaveData := False;
  while True do
  begin
    { the last stream is complete: is there another one behind it? }
    if FDecomp.Eof then
    begin
      RawBlock := FDecomp.UnusedData;
      if RawBlock = '' then
        RawBlock := FFp.Read(DEFAULT_BUFFER_SIZE);
      if RawBlock = '' then
        Break;
      NewDecompressor;
      try
        Data := FDecomp.Decompress(RawBlock, Size);
      except
        on E: Exception do
        begin
          { what follows is no stream: ignore it, as the caller wants }
          if (FTrailingError <> nil) and (E is FTrailingError) then
            Break;
          raise;
        end;
      end;
    end
    else
    begin
      { give new input only when the old is used up }
      if FDecomp.NeedsInput then
      begin
        RawBlock := FFp.Read(DEFAULT_BUFFER_SIZE);
        if RawBlock = '' then
          raise ETarEOFError.Create('Compressed file ended before the ' +
            'end-of-stream marker was reached');
      end
      else
        RawBlock := '';
      Data := FDecomp.Decompress(RawBlock, Size);
    end;
    if Data <> '' then
    begin
      HaveData := True;
      Break;
    end;
  end;
  { the end; now the size is known }
  if not HaveData then
  begin
    FEof := True;
    FSize := FPos;
    Exit('');
  end;
  Inc(FPos, Length(Data));
  Result := Data;
end;

{ all that is left, piece by piece }
function TTarDecompressReader.ReadAllRaw: string;
var
  Data: string;
begin
  Result := '';
  repeat
    Data := Read(High(Int64));
    Result := Result + Data;
  until Data = '';
end;

{ back to the start }
procedure TTarDecompressReader.Rewind;
begin
  FFp.Seek(0);
  FEof := False;
  FPos := 0;
  NewDecompressor;
end;

function TTarDecompressReader.Tell: Int64;
begin
  Result := FPos;
end;

{ forwards by reading, backwards by starting again }
function TTarDecompressReader.Seek(Offset: Int64; Whence: Integer): Int64;
var
  Data: string;
begin
  case Whence of
    0: ;
    1: Offset := FPos + Offset;
    2:
      begin
        { read to the end to learn the size }
        if FSize < 0 then
          while Read(DEFAULT_BUFFER_SIZE) <> '' do
            ;
        Offset := FSize + Offset;
      end;
  else
    raise ETarValueError.CreateFmt('Invalid value for whence: %d', [Whence]);
  end;
  { the place lies behind us }
  if Offset < FPos then
    Rewind
  else
    Dec(Offset, FPos);
  while Offset > 0 do
  begin
    Data := Read(Min64(DEFAULT_BUFFER_SIZE, Offset));
    if Data = '' then
      Break;
    Dec(Offset, Length(Data));
  end;
  Result := FPos;
end;

procedure TTarDecompressReader.Close;
begin
  FClosed := True;
end;

function TTarDecompressReader.Closed: Boolean;
begin
  Result := FClosed;
end;

function TTarDecompressReader.Seekable: Boolean;
begin
  Result := FFp.Seekable;
end;

{ ---- gzip._PaddedFile ---- }

type
  { a file with some bytes put back in front }
  TTarPaddedFile = class(TTarFileObj)
  private
    FBuffer: string;
    FLength: Int64;
    FFile: TTarFileObj;
    FRead: Int64;
    FReadNone: Boolean;
  public
    constructor Create(AFile: TTarFileObj);
    function Read(Size: Int64 = -1): string; override;
    procedure Prepend(const S: string);
    function Tell: Int64; override;
    function Seek(Off: Int64; Whence: Integer = 0): Int64; override;
    function Seekable: Boolean; override;
  end;

constructor TTarPaddedFile.Create(AFile: TTarFileObj);
begin
  inherited Create;
  FBuffer := '';
  FLength := 0;
  FFile := AFile;
  FRead := 0;
  FReadNone := False;
end;

{ first the bytes that were put back, then the file }
function TTarPaddedFile.Read(Size: Int64): string;
var
  R: Int64;
begin
  if FReadNone then
    Exit(FFile.Read(Size));
  { enough of them }
  if FRead + Size <= FLength then
  begin
    R := FRead;
    Inc(FRead, Size);
    Exit(Copy(FBuffer, R + 1, Size));
  end;
  R := FRead;
  FReadNone := True;
  Result := Copy(FBuffer, R + 1, MaxInt) + FFile.Read(Size - FLength + R);
end;

{ put bytes back }
procedure TTarPaddedFile.Prepend(const S: string);
begin
  if FReadNone then
    FBuffer := S
  else
  begin
    { the buffer still has them, so only go back }
    Dec(FRead, Length(S));
    Exit;
  end;
  FLength := Length(FBuffer);
  FRead := 0;
  FReadNone := False;
end;

function TTarPaddedFile.Tell: Int64;
begin
  Result := FFile.Tell;
end;

{ a new place: what was put back is out of date }
function TTarPaddedFile.Seek(Off: Int64; Whence: Integer): Int64;
begin
  FReadNone := True;
  FBuffer := '';
  Result := FFile.Seek(Off);
end;

function TTarPaddedFile.Seekable: Boolean;
begin
  Result := True;
end;

{ ---- gzip._GzipReader ---- }

type
  { gzip on top of the common reader }
  TTarGzipReader = class(TTarDecompressReader)
  private
    FPadded: TTarPaddedFile;
    FNewMember: Boolean;
    FCrc: LongWord;
    FStreamSize: Int64;
    function ReadExact(N: Int64): string;
    function ReadGzipHeader: Boolean;
    procedure ReadEof;
  protected
    procedure Rewind; override;
  public
    constructor Create(AFp: TTarFileObj);
    destructor Destroy; override;
    function Read(Size: Int64 = -1): string; override;
  end;

constructor TTarGzipReader.Create(AFp: TTarFileObj);
begin
  FPadded := TTarPaddedFile.Create(AFp);
  { nil: an error in trailing data is an error }
  inherited Create(FPadded, TTarZlibDecompressor, nil);
  FNewMember := True;
end;

destructor TTarGzipReader.Destroy;
begin
  FPadded.Free;
  inherited Destroy;
end;

{ exactly N bytes or an error }
function TTarGzipReader.ReadExact(N: Int64): string;
var
  B: string;
begin
  Result := FPadded.Read(N);
  while Length(Result) < N do
  begin
    B := FPadded.Read(N - Length(Result));
    if B = '' then
      raise ETarEOFError.Create('Compressed file ended before the ' +
        'end-of-stream marker was reached');
    Result := Result + B;
  end;
end;

{ the header of one member; False at the end of the file }
function TTarGzipReader.ReadGzipHeader: Boolean;
var
  Magic, H, S: string;
  Flag: Integer;
  XLen: Int64;
begin
  Magic := FPadded.Read(2);
  { the end of the file }
  if Magic = '' then
    Exit(False);
  if Magic <> #$1F#$8B then
    raise ETarBadGzipFile.Create('Not a gzipped file (' +
      TarPyBytesRepr(Magic) + ')');
  { method, flags, time and two bytes that are not needed }
  H := ReadExact(8);
  if Ord(H[1]) <> 8 then
    raise ETarBadGzipFile.Create('Unknown compression method');
  Flag := Ord(H[2]);
  { extra data with its length in front }
  if (Flag and GZ_FEXTRA) <> 0 then
  begin
    S := ReadExact(2);
    XLen := Ord(S[1]) or (Ord(S[2]) shl 8);
    ReadExact(XLen);
  end;
  { the name and the comment end with a zero byte }
  if (Flag and GZ_FNAME) <> 0 then
    repeat
      S := FPadded.Read(1);
    until (S = '') or (S = #0);
  if (Flag and GZ_FCOMMENT) <> 0 then
    repeat
      S := FPadded.Read(1);
    until (S = '') or (S = #0);
  { a sum of the header; it is not checked, as in Python }
  if (Flag and GZ_FHCRC) <> 0 then
    ReadExact(2);
  Result := True;
end;

{ behind the data: its sum and its length }
procedure TTarGzipReader.ReadEof;
var
  S, C: string;
  Crc32_, ISize: LongWord;
begin
  S := ReadExact(8);
  Crc32_ := LongWord(Ord(S[1])) or (LongWord(Ord(S[2])) shl 8) or
    (LongWord(Ord(S[3])) shl 16) or (LongWord(Ord(S[4])) shl 24);
  ISize := LongWord(Ord(S[5])) or (LongWord(Ord(S[6])) shl 8) or
    (LongWord(Ord(S[7])) shl 16) or (LongWord(Ord(S[8])) shl 24);
  if Crc32_ <> FCrc then
    raise ETarBadGzipFile.Create('CRC check failed 0x' +
      LowerCase(IntToHex(Crc32_, 1)) + ' != 0x' +
      LowerCase(IntToHex(FCrc, 1)))
  { the length has only 32 bits }
  else if ISize <> LongWord(FStreamSize and $FFFFFFFF) then
    raise ETarBadGzipFile.Create('Incorrect length of data produced');
  { zero bytes may fill the file up to a block }
  C := #0;
  while C = #0 do
    C := FPadded.Read(1);
  { the first other byte starts the next member }
  if C <> '' then
    FPadded.Prepend(C);
end;

{ the next thing to read is a header again }
procedure TTarGzipReader.Rewind;
begin
  inherited Rewind;
  FNewMember := True;
end;

function TTarGzipReader.Read(Size: Int64): string;
var
  Buf, Uncompress: string;
begin
  if Size < 0 then
    Exit(ReadAllRaw);
  if Size = 0 then
    Exit('');
  Buf := '';
  while True do
  begin
    { the member is complete: check its sum, then look for the next one }
    if FDecomp.Eof then
    begin
      ReadEof;
      FNewMember := True;
      NewDecompressor;
    end;
    if FNewMember then
    begin
      FCrc := crc32(0, nil, 0);
      FStreamSize := 0;
      { no other member, so this is the end }
      if not ReadGzipHeader then
      begin
        FSize := FPos;
        Exit('');
      end;
      FNewMember := False;
    end;
    { give new input only when the old is used up }
    if FDecomp.NeedsInput then
    begin
      Buf := FPadded.Read(GZ_READ_BUFFER_SIZE);
      Uncompress := FDecomp.Decompress(Buf, Size);
    end
    else
      Uncompress := FDecomp.Decompress('', Size);
    { bytes behind the data belong to the sum and the next member }
    if FDecomp.UnusedData <> '' then
      FPadded.Prepend(FDecomp.UnusedData);
    if Uncompress <> '' then
      Break;
    { the file ended in the middle of the data }
    if Buf = '' then
      raise ETarEOFError.Create('Compressed file ended before the ' +
        'end-of-stream marker was reached');
  end;
  { the sum and the size are those of the plain data }
  FCrc := crc32(FCrc, pBytef(@Uncompress[1]), Length(Uncompress));
  Inc(FStreamSize, Length(Uncompress));
  Inc(FPos, Length(Uncompress));
  Result := Uncompress;
end;

{ ---- deflate compressor (zlib.compressobj(level, DEFLATED, -15)) ---- }

type
  TTarDeflater = class
  private
    FStrm: z_stream;
    function Run(const Data: string; FlushMode: Integer): string;
  public
    constructor Create(Level: Integer);
    destructor Destroy; override;
    function Compress(const Data: string): string;
    function Flush: string;
  end;

constructor TTarDeflater.Create(Level: Integer);
var
  Err: Integer;
begin
  inherited Create;
  { the library wants all fields zero }
  FillChar(FStrm, SizeOf(FStrm), 0);
  Err := deflateInit2_(FStrm, Level, Z_DEFLATED, -15, 8,
    Z_DEFAULT_STRATEGY, zlibVersion, SizeOf(FStrm));
  if Err = Z_STREAM_ERROR then
    raise ETarValueError.Create('Invalid initialization option');
  if Err <> Z_OK then
    RaiseZlib(Err, 'while creating compression object', FStrm);
end;

destructor TTarDeflater.Destroy;
begin
  deflateEnd(FStrm);
  inherited Destroy;
end;

{ give the data to the library and collect what comes out }
function TTarDeflater.Run(const Data: string; FlushMode: Integer): string;
var
  Chunk: array[0..65535] of Byte;
  Err, Produced: Integer;
begin
  Result := '';
  if Data <> '' then
  begin
    FStrm.next_in := pBytef(@Data[1]);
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
    Err := deflate(FStrm, FlushMode);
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
function TTarDeflater.Compress(const Data: string): string;
begin
  Result := Run(Data, Z_NO_FLUSH);
end;

{ what is left, with the mark for the end }
function TTarDeflater.Flush: string;
begin
  Result := Run('', Z_FINISH);
end;

{ zlib.crc32(); Crc is the sum of the data before }
function Crc32Str(Crc: LongWord; const S: string): LongWord;
begin
  if S = '' then
    Exit(Crc);
  Result := crc32(Crc, pBytef(@S[1]), Length(S));
end;

{ a number as four bytes, the lowest first }
function Le32(V: LongWord): string;
begin
  Result := Chr(V and $FF) + Chr((V shr 8) and $FF) +
    Chr((V shr 16) and $FF) + Chr((V shr 24) and $FF);
end;

var
  { the tests set the time with this }
  GTarTimeHook: function: Int64 = nil;

{ seconds since 1970 }
function NowUnix: Int64;
begin
  if Assigned(GTarTimeHook) then
    Exit(GTarTimeHook());
  Result := Trunc((Now - EncodeDate(1970, 1, 1)) * 86400.0);
  {$IFDEF UNIX}
  Result := fpTime;
  {$ENDIF}
end;

{ the rules for paths of this system }
function HostPath: TPathLib;
begin
  {$IFDEF WINDOWS}
  Result := NtPathLib;
  {$ELSE}
  Result := PosixPathLib;
  {$ENDIF}
end;

{ ---- gzip.GzipFile ---- }

type
  TTarGzipFile = class(TTarFileObj)
  private
    FMode: Integer;              { 1 READ, 2 WRITE }
    FFileObj: TTarFileObj;       { nil when closed }
    FMyFileObj: TTarFileObj;     { opened from a name }
    FInner: TTarFileObj;         { the file object to free }
    FBuffer: TTarBufferedReader;
    FComp: TTarDeflater;
    FCrc: LongWord;
    FSize: Int64;
    FOffset: Int64;
    FName: string;
    procedure CheckNotClosed;
  public
    constructor Create(const AFilename: string; AHasFilename: Boolean;
      const AMode: string; CompressLevel: Integer; AFileObj: TTarFileObj);
    destructor Destroy; override;
    function Read(Size: Int64 = -1): string; override;
    procedure Write(const S: string); override;
    function Tell: Int64; override;
    function Seek(Offset: Int64; Whence: Integer = 0): Int64; override;
    procedure Close; override;
    function Closed: Boolean; override;
    function Seekable: Boolean; override;
    function GetName(out AName: string): Boolean; override;
  end;

{ from a name or from an open file; AMode as in Python }
constructor TTarGzipFile.Create(const AFilename: string;
  AHasFilename: Boolean; const AMode: string; CompressLevel: Integer;
  AFileObj: TTarFileObj);
var
  M, FName_, Fn: string;
  Flags: Integer;
  Xfl: Char;
  N: string;
begin
  inherited Create;
  M := AMode;
  if Pos('b', M) = 0 then
    M := M + 'b';
  try
    if AFileObj = nil then
    begin
      FMyFileObj := TTarStreamFile.CreateOpen(AFilename, M);
      AFileObj := FMyFileObj;
    end;
    { the name for the header: the one given, or that of the file }
    if AHasFilename then
      FName_ := AFilename
    else if not AFileObj.GetName(FName_) then
      FName_ := '';
    if M[1] = 'r' then
    begin
      FMode := 1;
      FBuffer := TTarBufferedReader.Create(TTarGzipReader.Create(AFileObj),
        True);
      FName := FName_;
    end
    else if M[1] in ['w', 'a', 'x'] then
    begin
      FMode := 2;
      FName := FName_;
      { the start value of the sum }
      FCrc := crc32(0, nil, 0);
      FSize := 0;
      FOffset := 0;
      FComp := TTarDeflater.Create(CompressLevel);
    end
    else
      raise ETarValueError.Create('Invalid mode: ' + TarPyStrRepr(M));
    FFileObj := AFileObj;
    if FMode = 2 then
    begin
      { _write_gzip_header }
      FFileObj.Write(#$1F#$8B);
      FFileObj.Write(#$08);
      Fn := HostPath.BaseName(FName);
      try
        N := EncodeStr(Fn, 'latin-1', 'strict');
        if EndsStr('.gz', N) then
          N := Copy(N, 1, Length(N) - 3);
      except
        on ECodecsUnicodeEncodeError do
          N := '';
      end;
      { a flag tells whether a name follows }
      Flags := 0;
      if N <> '' then
        Flags := GZ_FNAME;
      FFileObj.Write(Chr(Flags));
      FFileObj.Write(Le32(LongWord(NowUnix and $FFFFFFFF)));
      { one byte for the strongest or the fastest compression }
      if CompressLevel = 9 then
        Xfl := #2
      else if CompressLevel = 1 then
        Xfl := #4
      else
        Xfl := #0;
      FFileObj.Write(Xfl);
      { 255: the system is not known }
      FFileObj.Write(#$FF);
      if N <> '' then
        FFileObj.Write(N + #0);
    end;
  except
    { the constructor failed: close what was opened here }
    FFileObj := nil;
    if FMyFileObj <> nil then
    begin
      FMyFileObj.Close;
      FreeAndNil(FMyFileObj);
    end;
    raise;
  end;
end;

destructor TTarGzipFile.Destroy;
begin
  FBuffer.Free;
  FComp.Free;
  FMyFileObj.Free;
  inherited Destroy;
end;

{ the error of Python for a closed file }
procedure TTarGzipFile.CheckNotClosed;
begin
  if FFileObj = nil then
    raise ETarValueError.Create('I/O operation on closed file');
end;

function TTarGzipFile.Read(Size: Int64): string;
begin
  CheckNotClosed;
  if FMode <> 1 then
    raise ETarOSError.CreateErrno(9, 'read() on write-only GzipFile object');
  Result := FBuffer.Read(Size);
end;

procedure TTarGzipFile.Write(const S: string);
begin
  CheckNotClosed;
  if FMode <> 2 then
    raise ETarOSError.CreateErrno(9, 'write() on read-only GzipFile object');
  if S <> '' then
  begin
    { the sum and the size go to the end of the file }
    FFileObj.Write(FComp.Compress(S));
    Inc(FSize, Length(S));
    FCrc := Crc32Str(FCrc, S);
    Inc(FOffset, Length(S));
  end;
end;

function TTarGzipFile.Tell: Int64;
begin
  CheckNotClosed;
  Result := Seek(0, 1);
end;

{ while writing a jump forwards fills up with zeros }
function TTarGzipFile.Seek(Offset: Int64; Whence: Integer): Int64;
var
  Count, I: Int64;
  Chunk: string;
begin
  if FMode = 2 then
  begin
    CheckNotClosed;
    if Whence <> 0 then
    begin
      if Whence = 1 then
        Offset := FOffset + Offset
      else
        raise ETarValueError.Create('Seek from end not supported');
    end;
    if Offset < FOffset then
      raise ETarOSError.Create('Negative seek in write mode');
    { how many zeros are missing }
    Count := Offset - FOffset;
    Chunk := RepeatChar(#0, 4 * DEFAULT_BUFFER_SIZE);
    I := 0;
    while I < Count div (4 * DEFAULT_BUFFER_SIZE) do
    begin
      Write(Chunk);
      Inc(I);
    end;
    Write(RepeatChar(#0, Count mod (4 * DEFAULT_BUFFER_SIZE)));
  end
  else if FMode = 1 then
  begin
    CheckNotClosed;
    Exit(FBuffer.Seek(Offset, Whence));
  end;
  Result := FOffset;
end;

procedure TTarGzipFile.Close;
var
  F: TTarFileObj;
begin
  F := FFileObj;
  if F = nil then
    Exit;
  try
    { the rest of the data, the sum and the size }
    if FMode = 2 then
    begin
      F.Write(FComp.Flush);
      F.Write(Le32(FCrc));
      F.Write(Le32(LongWord(FSize and $FFFFFFFF)));
    end
    else if FMode = 1 then
      FBuffer.Close;
  finally
    FFileObj := nil;
    { only a file opened here is closed here }
    if FMyFileObj <> nil then
      FMyFileObj.Close;
  end;
end;

function TTarGzipFile.Closed: Boolean;
begin
  Result := FFileObj = nil;
end;

function TTarGzipFile.Seekable: Boolean;
begin
  Result := True;
end;

function TTarGzipFile.GetName(out AName: string): Boolean;
begin
  AName := FName;
  Result := True;
end;

{ ---- lzma.LZMAFile and bz2.BZ2File ---- }

type
  { What the two classes have in common in lzma.py and bz2.py }
  TTarPackedFile = class(TTarFileObj)
  private
    FMode: Integer;              { 0 closed, 1 read, 3 write }
    FFp: TTarFileObj;
    FMyFp: TTarFileObj;
    FBuffer: TTarBufferedReader;
    FPos: Int64;
    procedure CheckNotClosed;
  protected
    { Opens the file of a mode that the constructor has checked; FMode is
      set }
    procedure Start(const AFilename: string; AFileObj: TTarFileObj;
      const AMode: string; AFactory: TTarDecompressorClass;
      ATrailingError: ExceptClass);
    function CompressData(const S: string): string; virtual; abstract;
    function FlushData: string; virtual; abstract;
  public
    destructor Destroy; override;
    function Read(Size: Int64 = -1): string; override;
    procedure Write(const S: string); override;
    function Tell: Int64; override;
    function Seek(Offset: Int64; Whence: Integer = 0): Int64; override;
    procedure Close; override;
    function Closed: Boolean; override;
    function Seekable: Boolean; override;
  end;

  TTarLzmaFile = class(TTarPackedFile)
  private
    FComp: TLzmaCompressor;
  protected
    function CompressData(const S: string): string; override;
    function FlushData: string; override;
  public
    constructor Create(const AFilename: string; AFileObj: TTarFileObj;
      const AMode: string; Preset: Integer);
    destructor Destroy; override;
  end;

  TTarBz2File = class(TTarPackedFile)
  private
    FComp: TBz2Compressor;
  protected
    function CompressData(const S: string): string; override;
    function FlushData: string; override;
  public
    constructor Create(const AFilename: string; AFileObj: TTarFileObj;
      const AMode: string; CompressLevel: Integer);
    destructor Destroy; override;
  end;

{ the part that both constructors share }
procedure TTarPackedFile.Start(const AFilename: string;
  AFileObj: TTarFileObj; const AMode: string;
  AFactory: TTarDecompressorClass; ATrailingError: ExceptClass);
var
  M: string;
begin
  { only a name: open the file }
  if AFileObj = nil then
  begin
    M := AMode;
    if Pos('b', M) = 0 then
      M := M + 'b';
    try
      FMyFp := TTarStreamFile.CreateOpen(AFilename, M);
    except
      FMode := 0;
      raise;
    end;
    FFp := FMyFp;
  end
  else
    FFp := AFileObj;
  if FMode = 1 then
    FBuffer := TTarBufferedReader.Create(
      TTarDecompressReader.Create(FFp, AFactory, ATrailingError), True);
end;

constructor TTarLzmaFile.Create(const AFilename: string;
  AFileObj: TTarFileObj; const AMode: string; Preset: Integer);
begin
  inherited Create;
  FMode := 0;
  { reading finds all settings in the file }
  if (AMode = 'r') or (AMode = 'rb') then
  begin
    if Preset <> -1 then
      raise ETarValueError.Create('Cannot specify a preset compression ' +
        'level when opening a file for reading');
    FMode := 1;
  end
  else if (AMode = 'w') or (AMode = 'wb') or (AMode = 'a') or
    (AMode = 'ab') or (AMode = 'x') or (AMode = 'xb') then
  begin
    FComp := TLzmaCompressor.Create(FORMAT_XZ, -1, Preset);
    FPos := 0;
    FMode := 3;
  end
  else
    raise ETarValueError.Create('Invalid mode: ' + TarPyStrRepr(AMode));
  { an lzma error behind the data ends the reading }
  Start(AFilename, AFileObj, AMode, TTarLzmaDecompressor, ELzmaError);
end;

destructor TTarLzmaFile.Destroy;
begin
  FComp.Free;
  inherited Destroy;
end;

function TTarLzmaFile.CompressData(const S: string): string;
begin
  Result := BytesToStr(FComp.Compress(StrToBytes(S)));
end;

function TTarLzmaFile.FlushData: string;
begin
  Result := BytesToStr(FComp.Flush);
end;

constructor TTarBz2File.Create(const AFilename: string;
  AFileObj: TTarFileObj; const AMode: string; CompressLevel: Integer);
begin
  inherited Create;
  { checked for reading too, as in Python }
  if (CompressLevel < 1) or (CompressLevel > 9) then
    raise ETarValueError.Create('compresslevel must be between 1 and 9');
  if AMode = 'r' then
    FMode := 1
  else if (AMode = 'w') or (AMode = 'x') then
  begin
    FComp := TBz2Compressor.Create(CompressLevel);
    FMode := 3;
  end
  else
    raise ETarValueError.Create('Invalid mode: ' + TarPyStrRepr(AMode));
  { an OSError behind the data ends the reading }
  Start(AFilename, AFileObj, AMode, TTarBz2Decompressor, ETarOSError);
end;

destructor TTarBz2File.Destroy;
begin
  FComp.Free;
  inherited Destroy;
end;

function TTarBz2File.CompressData(const S: string): string;
begin
  Result := BytesToStr(FComp.Compress(StrToBytes(S)));
end;

function TTarBz2File.FlushData: string;
begin
  Result := BytesToStr(FComp.Flush);
end;

destructor TTarPackedFile.Destroy;
begin
  FBuffer.Free;
  FMyFp.Free;
  inherited Destroy;
end;

{ the error of Python for a closed file }
procedure TTarPackedFile.CheckNotClosed;
begin
  if FMode = 0 then
    raise ETarValueError.Create('I/O operation on closed file');
end;

{ the buffer does the work }
function TTarPackedFile.Read(Size: Int64): string;
begin
  CheckNotClosed;
  if FMode <> 1 then
    raise ETarUnsupportedOperation.Create('File not open for reading');
  Result := FBuffer.Read(Size);
end;

{ FPos counts the plain bytes }
procedure TTarPackedFile.Write(const S: string);
begin
  CheckNotClosed;
  if FMode <> 3 then
    raise ETarUnsupportedOperation.Create('File not open for writing');
  FFp.Write(CompressData(S));
  Inc(FPos, Length(S));
end;

function TTarPackedFile.Tell: Int64;
begin
  CheckNotClosed;
  if FMode = 1 then
    Result := FBuffer.Tell
  else
    Result := FPos;
end;

{ only for reading }
function TTarPackedFile.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  CheckNotClosed;
  if FMode <> 1 then
    raise ETarUnsupportedOperation.Create(
      'Seeking is only supported on files open for reading');
  if not FBuffer.Seekable then
    raise ETarUnsupportedOperation.Create(
      'The underlying file object does not support seeking');
  Result := FBuffer.Seek(Offset, Whence);
end;

{ closing twice is fine }
procedure TTarPackedFile.Close;
begin
  if FMode = 0 then
    Exit;
  try
    if FMode = 1 then
      FBuffer.Close
    { the rest of the packed data }
    else if FMode = 3 then
      FFp.Write(FlushData);
  finally
    try
      if FMyFp <> nil then
        FMyFp.Close;
    { closed in any case }
    finally
      FMode := 0;
    end;
  end;
end;

function TTarPackedFile.Closed: Boolean;
begin
  Result := FMode = 0;
end;

function TTarPackedFile.Seekable: Boolean;
begin
  Result := (FMode = 1) and FBuffer.Seekable;
end;

{ ---- _StreamProxy ---- }

type
  { looks at the first block to find the kind of compression }
  TTarStreamProxy = class(TTarFileObj)
  private
    FFileObj: TTarFileObj;
    FBuf: string;
    FPassThrough: Boolean;
  public
    constructor Create(AFileObj: TTarFileObj);
    function Read(Size: Int64 = -1): string; override;
    function Tell: Int64; override;
    function GetCompType: string;
    procedure Close; override;
  end;

constructor TTarStreamProxy.Create(AFileObj: TTarFileObj);
begin
  inherited Create;
  FFileObj := AFileObj;
  { read once, given to the reader later }
  FBuf := FFileObj.Read(BLOCKSIZE);
end;

function TTarStreamProxy.Read(Size: Int64): string;
begin
  { after the first block all comes from the file }
  if FPassThrough then
    Exit(FFileObj.Read(Size));
  FPassThrough := True;
  Result := FBuf;
end;

function TTarStreamProxy.Tell: Int64;
begin
  Result := 0;
  raise ETarAttributeError.Create(
    '''_StreamProxy'' object has no attribute ''tell''');
end;

{ the first bytes tell the kind }
function TTarStreamProxy.GetCompType: string;
begin
  if StartsStr(#$1F#$8B#$08, FBuf) then
    Result := 'gz'
  else if (Copy(FBuf, 1, 3) = 'BZh') and (Copy(FBuf, 5, 6) = '1AY&SY') then
    Result := 'bz2'
  else if StartsStr(#$5D#$00#$00#$80, FBuf) or
    StartsStr(#$FD'7zXZ', FBuf) then
    Result := 'xz'
  else
    Result := 'tar';
end;

procedure TTarStreamProxy.Close;
begin
  FFileObj.Close;
end;

{ ---- _Stream ---- }

type
  { an archive that is only read forwards, or only written: from a pipe or a
    socket }
  TTarStream = class(TTarFileObj)
  private
    FExtFileObj: Boolean;
    FName: string;
    FMode: string;
    FCompType: string;
    FFileObj: TTarFileObj;
    FOwnedObjs: array of TTarFileObj;
    FBufSize: Int64;
    FBuf: string;
    FPos: Int64;
    FClosed: Boolean;
    FCrc: LongWord;
    FDBuf: string;
    FDeflate: TTarDeflater;
    FInflate: z_stream;
    FInflateInit: Boolean;
    FInflateEof: Boolean;
    FLzmaDec: TLzmaDecompressor;
    FLzmaComp: TLzmaCompressor;
    FBz2Dec: TBz2Decompressor;
    FBz2Comp: TBz2Compressor;
    procedure InitWriteGz(CompressLevel: Integer);
    procedure InitReadGz;
    procedure RawWrite(const S: string);
    function RawRead(Size: Int64): string;
    function DoRead(Size: Int64): string;
    function ZlibDecompress(const Data: string): string;
  public
    constructor Create(const AName: string; const AMode, ACompType: string;
      AFileObj: TTarFileObj; ABufSize: Int64; CompressLevel: Integer);
    destructor Destroy; override;
    procedure Write(const S: string); override;
    procedure Close; override;
    function Closed: Boolean; override;
    function Tell: Int64; override;
    function Seek(Pos: Int64; Whence: Integer = 0): Int64; override;
    function Read(Size: Int64 = -1): string; override;
    function Seekable: Boolean; override;
    function GetName(out AName: string): Boolean; override;
  end;

constructor TTarStream.Create(const AName: string; const AMode,
  ACompType: string; AFileObj: TTarFileObj; ABufSize: Int64;
  CompressLevel: Integer);
var
  Proxy: TTarStreamProxy;
  CT: string;

  { remember what the destructor must free }
  procedure Own(O: TTarFileObj);
  begin
    SetLength(FOwnedObjs, Length(FOwnedObjs) + 1);
    FOwnedObjs[High(FOwnedObjs)] := O;
  end;

begin
  inherited Create;
  FExtFileObj := True;
  { no file given: open the name }
  if AFileObj = nil then
  begin
    if AMode = 'r' then
      AFileObj := TTarStreamFile.CreateOpen(AName, 'rb')
    else
      AFileObj := TTarStreamFile.CreateOpen(AName, 'wb');
    Own(AFileObj);
    FExtFileObj := False;
  end;
  CT := ACompType;
  { find the kind of compression }
  if CT = '*' then
  begin
    Proxy := TTarStreamProxy.Create(AFileObj);
    Own(Proxy);
    AFileObj := Proxy;
    CT := Proxy.GetCompType;
  end;
  FName := AName;
  FMode := AMode;
  FCompType := CT;
  FFileObj := AFileObj;
  FBufSize := ABufSize;
  FBuf := '';
  FPos := 0;
  FClosed := False;
  { prepare the coder or the decoder }
  try
    if CT = 'gz' then
    begin
      FCrc := crc32(0, nil, 0);
      if AMode = 'r' then
        InitReadGz
      else
        InitWriteGz(CompressLevel);
    end
    else if CT = 'bz2' then
    begin
      if not Bz2X.Bz2Available then
        raise ECompressionError.Create('bz2 module is not available');
      if AMode = 'r' then
        FBz2Dec := TBz2Decompressor.Create
      else if (CompressLevel < 1) or (CompressLevel > 9) then
        raise ETarValueError.Create('compresslevel must be between 1 and 9')
      else
        FBz2Comp := TBz2Compressor.Create(CompressLevel);
    end
    else if CT = 'xz' then
    begin
      if AMode = 'r' then
      begin
        FDBuf := '';
        FLzmaDec := TLzmaDecompressor.Create(FORMAT_AUTO);
      end
      else
        FLzmaComp := TLzmaCompressor.Create(FORMAT_XZ);
    end
    else if CT <> 'tar' then
      raise ECompressionError.Create('unknown compression type ' +
        TarPyStrRepr(CT));
  { the constructor failed: close what was opened here }
  except
    if not FExtFileObj then
      FFileObj.Close;
    FClosed := True;
    raise;
  end;
end;

destructor TTarStream.Destroy;
var
  I: Integer;
begin
  FDeflate.Free;
  if FInflateInit then
    inflateEnd(FInflate);
  FLzmaDec.Free;
  FLzmaComp.Free;
  FBz2Dec.Free;
  FBz2Comp.Free;
  { the last one first, since it may use the others }
  for I := High(FOwnedObjs) downto 0 do
    FOwnedObjs[I].Free;
  inherited Destroy;
end;

procedure TTarStream.InitWriteGz(CompressLevel: Integer);
var
  N: string;
begin
  { the header is written at once }
  FDeflate := TTarDeflater.Create(CompressLevel);
  RawWrite(#$1F#$8B#$08#$08 + Le32(LongWord(NowUnix and $FFFFFFFF)) +
    #$02#$FF);
  { the header holds the name without its ending }
  if EndsStr('.gz', FName) then
    FName := Copy(FName, 1, Length(FName) - 3);
  FName := HostPath.BaseName(FName);
  N := EncodeStr(FName, 'iso-8859-1', 'replace');
  RawWrite(N + #0);
end;

{ pack the data and hand it on }
procedure TTarStream.Write(const S: string);
var
  D: string;
begin
  if FCompType = 'gz' then
    FCrc := Crc32Str(FCrc, S);
  Inc(FPos, Length(S));
  D := S;
  if FCompType = 'gz' then
    D := FDeflate.Compress(S)
  else if FCompType = 'xz' then
    D := BytesToStr(FLzmaComp.Compress(StrToBytes(S)))
  else if FCompType = 'bz2' then
    D := BytesToStr(FBz2Comp.Compress(StrToBytes(S)));
  RawWrite(D);
end;

{ whole blocks go to the file, the rest waits }
procedure TTarStream.RawWrite(const S: string);
begin
  FBuf := FBuf + S;
  while Length(FBuf) > FBufSize do
  begin
    FFileObj.Write(Copy(FBuf, 1, FBufSize));
    Delete(FBuf, 1, FBufSize);
  end;
end;

procedure TTarStream.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  try
    { what the coder still holds }
    if (FMode = 'w') and (FCompType <> 'tar') then
    begin
      if FCompType = 'gz' then
        FBuf := FBuf + FDeflate.Flush
      else if FCompType = 'xz' then
        FBuf := FBuf + BytesToStr(FLzmaComp.Flush)
      else if FCompType = 'bz2' then
        FBuf := FBuf + BytesToStr(FBz2Comp.Flush);
    end;
    { the last block may be short }
    if (FMode = 'w') and (FBuf <> '') then
    begin
      FFileObj.Write(FBuf);
      FBuf := '';
      { the end of gzip: the sum and the size }
      if FCompType = 'gz' then
      begin
        FFileObj.Write(Le32(FCrc));
        FFileObj.Write(Le32(LongWord(FPos and $FFFFFFFF)));
      end;
    end;
  finally
    if not FExtFileObj then
      FFileObj.Close;
  end;
end;

function TTarStream.Closed: Boolean;
begin
  Result := FClosed;
end;

{ the header of gzip, read byte by byte }
procedure TTarStream.InitReadGz;
var
  S: string;
  Flag, XLen: Integer;
  Err: Integer;
begin
  FillChar(FInflate, SizeOf(FInflate), 0);
  Err := inflateInit2_(FInflate, -15, zlibVersion, SizeOf(FInflate));
  if Err <> Z_OK then
    RaiseZlib(Err, 'while creating decompression object', FInflate);
  FInflateInit := True;
  FDBuf := '';
  { two bytes that every gzip file starts with }
  if RawRead(2) <> #$1F#$8B then
    raise EReadError.Create('not a gzip file');
  { 8 is deflate }
  if RawRead(1) <> #$08 then
    raise ECompressionError.Create('unsupported compression method');
  S := RawRead(1);
  if S = '' then
    raise ETarTypeError.Create(
      'ord() expected a character, but string of length 0 found');
  Flag := Ord(S[1]);
  { the time and two bytes that are not needed }
  RawRead(6);
  { extra data with its length in front }
  if (Flag and 4) <> 0 then
  begin
    S := RawRead(1);
    S := S + RawRead(1);
    if Length(S) < 2 then
      raise ETarTypeError.Create(
        'ord() expected a character, but string of length 0 found');
    XLen := Ord(S[1]) + 256 * Ord(S[2]);
    Read(XLen);
  end;
  { the name and the comment end with a zero byte }
  if (Flag and 8) <> 0 then
    repeat
      S := RawRead(1);
    until (S = '') or (S = #0);
  if (Flag and 16) <> 0 then
    repeat
      S := RawRead(1);
    until (S = '') or (S = #0);
  { a sum of the header; it is not checked, as in Python }
  if (Flag and 2) <> 0 then
    RawRead(2);
end;

function TTarStream.Tell: Int64;
begin
  Result := FPos;
end;

{ only forwards, by reading }
function TTarStream.Seek(Pos: Int64; Whence: Integer): Int64;
var
  Blocks, Remainder, I: Int64;
begin
  if Pos - FPos >= 0 then
  begin
    Blocks := (Pos - FPos) div FBufSize;
    Remainder := (Pos - FPos) mod FBufSize;
    I := 0;
    while I < Blocks do
    begin
      Read(FBufSize);
      Inc(I);
    end;
    Read(Remainder);
  end
  else
    raise EStreamError.Create('seeking backwards is not allowed');
  Result := FPos;
end;

{ FPos counts the plain bytes }
function TTarStream.Read(Size: Int64): string;
begin
  Result := DoRead(Size);
  Inc(FPos, Length(Result));
end;

{ zlib Decompress.decompress(data) (no max_length) }
function TTarStream.ZlibDecompress(const Data: string): string;
var
  Buf: string;
  Err, Want, Got: Integer;
  InStr: string;
begin
  Result := '';
  InStr := Data;
  { data behind the end is ignored }
  if FInflateEof then
    Exit;
  if InStr <> '' then
  begin
    FInflate.next_in := pBytef(@InStr[1]);
    FInflate.avail_in := Length(InStr);
  end
  else
  begin
    FInflate.next_in := nil;
    FInflate.avail_in := 0;
  end;
  repeat
    Want := 65536;
    SetLength(Buf, Want);
    FInflate.next_out := pBytef(@Buf[1]);
    FInflate.avail_out := Want;
    Err := inflate(FInflate, Z_SYNC_FLUSH);
    if (Err <> Z_OK) and (Err <> Z_BUF_ERROR) and (Err <> Z_STREAM_END) then
      RaiseZlib(Err, 'while decompressing data', FInflate);
    Got := Want - Integer(FInflate.avail_out);
    Result := Result + Copy(Buf, 1, Got);
    if Err = Z_STREAM_END then
    begin
      FInflateEof := True;
      Break;
    end;
  until FInflate.avail_out <> 0;
end;

function TTarStream.DoRead(Size: Int64): string;
var
  C: Int64;
  T, Buf: string;
begin
  if FCompType = 'tar' then
    { no compression: the bytes as they are }
    Exit(RawRead(Size));
  C := Length(FDBuf);
  T := FDBuf;
  { read and unpack until there is enough }
  while C < Size do
  begin
    { bytes that were read with the header come first }
    if FBuf <> '' then
    begin
      Buf := FBuf;
      FBuf := '';
    end
    else
    begin
      Buf := FFileObj.Read(FBufSize);
      if Buf = '' then
        Break;
    end;
    try
      if FCompType = 'gz' then
        Buf := ZlibDecompress(Buf)
      else if FCompType = 'bz2' then
        Buf := Bz2Decompress(FBz2Dec, Buf, -1)
      else
      begin
        if FLzmaDec.Eof then
          raise ETarEOFError.Create('Already at end of stream');
        Buf := BytesToStr(FLzmaDec.Decompress(StrToBytes(Buf)));
      end;
    { all errors of the libraries become one }
    except
      on E: ETarZlibError do
        raise EReadError.Create('invalid compressed data');
      on E: ELzmaError do
        raise EReadError.Create('invalid compressed data');
      on E: ETarOSError do
        raise EReadError.Create('invalid compressed data');
    end;
    T := T + Buf;
    Inc(C, Length(Buf));
  end;
  { what is too much waits for the next call }
  FDBuf := Copy(T, Size + 1, MaxInt);
  Result := Copy(T, 1, Size);
end;

{ the packed bytes, in blocks }
function TTarStream.RawRead(Size: Int64): string;
var
  C: Int64;
  T, Buf: string;
begin
  { what is left from the last call }
  C := Length(FBuf);
  T := FBuf;
  while C < Size do
  begin
    Buf := FFileObj.Read(FBufSize);
    if Buf = '' then
      Break;
    T := T + Buf;
    Inc(C, Length(Buf));
  end;
  FBuf := Copy(T, Size + 1, MaxInt);
  Result := Copy(T, 1, Size);
end;

function TTarStream.Seekable: Boolean;
begin
  Result := False;
  raise ETarAttributeError.Create(
    '''_Stream'' object has no attribute ''seekable''');
end;

function TTarStream.GetName(out AName: string): Boolean;
begin
  AName := FName;
  Result := True;
end;

{ ---- _FileInFile ---- }

type
  { one part of a file: real data, or a hole that counts as zeros }
  TTarMapEntry = record
    Data: Boolean;
    Start, Stop: Int64;
    Offset: Int64;
  end;

  { the data of one member, seen as a file of its own }
  TTarFileInFile = class(TTarFileObj)
  private
    FFileObj: TTarFileObj;
    FOffset: Int64;
    FSize: Int64;
    FPosition: Int64;
    FName: string;
    FClosed: Boolean;
    FMapIndex: Integer;
    FMap: array of TTarMapEntry;
  public
    constructor Create(AFileObj: TTarFileObj; AOffset, ASize: Int64;
      const AName: string; const BlockInfo: TTarSparseArray;
      HasBlockInfo: Boolean);
    function Read(Size: Int64 = -1): string; override;
    function Tell: Int64; override;
    function Seek(Position: Int64; Whence: Integer = 0): Int64; override;
    procedure Close; override;
    function Closed: Boolean; override;
    function Seekable: Boolean; override;
    function GetName(out AName: string): Boolean; override;
  end;

constructor TTarFileInFile.Create(AFileObj: TTarFileObj;
  AOffset, ASize: Int64; const AName: string;
  const BlockInfo: TTarSparseArray; HasBlockInfo: Boolean);
var
  Blocks: TTarSparseArray;
  I: Integer;
  LastPos, RealPos: Int64;

  { one more part, from A up to B; O is its place in the archive }
  procedure AddMap(D: Boolean; A, B, O: Int64);
  begin
    SetLength(FMap, Length(FMap) + 1);
    FMap[High(FMap)].Data := D;
    FMap[High(FMap)].Start := A;
    FMap[High(FMap)].Stop := B;
    FMap[High(FMap)].Offset := O;
  end;

begin
  inherited Create;
  FFileObj := AFileObj;
  FOffset := AOffset;
  FSize := ASize;
  FPosition := 0;
  FName := AName;
  FClosed := False;
  { a sparse file has a list of its data; a normal one is a single part }
  if HasBlockInfo then
    Blocks := BlockInfo
  else
  begin
    SetLength(Blocks, 1);
    Blocks[0].Offset := 0;
    Blocks[0].Size := ASize;
  end;
  FMapIndex := 0;
  FMap := nil;
  LastPos := 0;
  RealPos := FOffset;
  for I := 0 to High(Blocks) do
  begin
    { a gap in front of the data }
    if Blocks[I].Offset > LastPos then
      AddMap(False, LastPos, Blocks[I].Offset, 0);
    AddMap(True, Blocks[I].Offset, Blocks[I].Offset + Blocks[I].Size,
      RealPos);
    Inc(RealPos, Blocks[I].Size);
    LastPos := Blocks[I].Offset + Blocks[I].Size;
  end;
  { a gap at the end }
  if LastPos < FSize then
    AddMap(False, LastPos, FSize, 0);
end;

function TTarFileInFile.Read(Size: Int64): string;
var
  Length_: Int64;
  B: string;
  E: TTarMapEntry;
  Guard: Integer;
begin
  { never more than the member has }
  if Size < 0 then
    Size := FSize - FPosition
  else
    Size := Min64(Size, FSize - FPosition);
  Result := '';
  { one part after the other }
  while Size > 0 do
  begin
    Guard := 0;
    { find the part with the current place; it is mostly the same or the next
      }
    while True do
    begin
      if Length(FMap) = 0 then
        raise ETarValueError.Create('list index out of range');
      E := FMap[FMapIndex];
      if (E.Start <= FPosition) and (FPosition < E.Stop) then
        Break;
      Inc(FMapIndex);
      if FMapIndex = Length(FMap) then
      begin
        FMapIndex := 0;
        Inc(Guard);
        if Guard > 2 then
          { CPython loops forever here; stop instead }
          raise EReadError.Create('unexpected end of data');
      end;
    end;
    { as far as this part goes }
    Length_ := Min64(Size, E.Stop - FPosition);
    if E.Data then
    begin
      { other readers use the same file, so go to the place each time }
      FFileObj.Seek(E.Offset + (FPosition - E.Start));
      B := FFileObj.Read(Length_);
      if Length(B) <> Length_ then
        raise EReadError.Create('unexpected end of data');
      Result := Result + B;
    end
    else
      { a hole reads as zeros }
      Result := Result + RepeatChar(#0, Length_);
    Dec(Size, Length_);
    Inc(FPosition, Length_);
  end;
end;

function TTarFileInFile.Tell: Int64;
begin
  Result := FPosition;
end;

{ never outside the member }
function TTarFileInFile.Seek(Position: Int64; Whence: Integer): Int64;
begin
  case Whence of
    0: FPosition := Min64(Max64(Position, 0), FSize);
    1:
      if Position < 0 then
        FPosition := Max64(FPosition + Position, 0)
      else
        FPosition := Min64(FPosition + Position, FSize);
    2: FPosition := Max64(Min64(FSize + Position, FSize), 0);
  else
    raise ETarValueError.Create('Invalid argument');
  end;
  Result := FPosition;
end;

procedure TTarFileInFile.Close;
begin
  FClosed := True;
end;

function TTarFileInFile.Closed: Boolean;
begin
  Result := FClosed;
end;

function TTarFileInFile.Seekable: Boolean;
begin
  Result := FFileObj.Seekable;
end;

function TTarFileInFile.GetName(out AName: string): Boolean;
begin
  AName := FName;
  Result := True;
end;

{ ---- ExFileObject ---- }

{ a buffer on top of the data of a member }
constructor TTarExFile.Create(TarFile: TTarFile; Info: TTarInfo);
begin
  inherited Create(TTarFileInFile.Create(TarFile.FileObj, Info.OffsetData,
    Info.Size, Info.Name, Info.Sparse, Info.HasSparse), True);
end;

function TTarExFile.ReadAllBytes: TByteArray;
begin
  Result := StrToBytes(Read(-1));
end;

{ ---- a str read-only file object (for AddFileData) ---- }

type
  { a text in memory as a file }
  TTarStrFile = class(TTarFileObj)
  private
    FData: string;
    FPos: Int64;
  public
    constructor Create(const AData: string);
    function Read(Size: Int64 = -1): string; override;
    function Tell: Int64; override;
  end;

constructor TTarStrFile.Create(const AData: string);
begin
  inherited Create;
  FData := AData;
  FPos := 0;
end;

function TTarStrFile.Read(Size: Int64): string;
begin
  { not more than there is }
  if (Size < 0) or (Size > Length(FData) - FPos) then
    Size := Length(FData) - FPos;
  Result := Copy(FData, FPos + 1, Size);
  Inc(FPos, Size);
end;

function TTarStrFile.Tell: Int64;
begin
  Result := FPos;
end;

{ ---- TarInfo ---- }

type
  { TarInfo.get_info() plus the keys the header writers add }
  TTarHdr = record
    Name: string;
    Mode: Int64;
    Uid, Gid, Size: Int64;
    Mtime: TTarNum;
    Chksum: Int64;
    TypeFlag: string;
    LinkName: string;
    Uname, Gname: string;
    DevMajor, DevMinor: Int64;
    Magic: string;
    Prefix: string;
  end;

{ the values of a header for which nothing was given }
function EmptyHdr: TTarHdr;
begin
  Result.Name := '';
  Result.Mode := 0;
  Result.Uid := 0;
  Result.Gid := 0;
  Result.Size := 0;
  Result.Mtime := TarNumInt(0);
  Result.Chksum := 0;
  Result.TypeFlag := REGTYPE;
  Result.LinkName := '';
  Result.Uname := '';
  Result.Gname := '';
  Result.DevMajor := 0;
  Result.DevMinor := 0;
  Result.Magic := POSIX_MAGIC;
  Result.Prefix := '';
end;

{ is T one of these types? }
function InTypes(const T: string; const Types: array of string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Types) do
    if T = Types[I] then
      Exit(True);
  Result := False;
end;

{ the types that this unit knows }
function IsSupportedType(const T: string): Boolean;
begin
  Result := InTypes(T, [REGTYPE, AREGTYPE, LNKTYPE, SYMTYPE, DIRTYPE,
    FIFOTYPE, CONTTYPE, CHRTYPE, BLKTYPE, GNUTYPE_LONGNAME,
    GNUTYPE_LONGLINK, GNUTYPE_SPARSE]);
end;

{ the types that only GNU tar has }
function IsGnuType(const T: string): Boolean;
begin
  Result := InTypes(T, [GNUTYPE_LONGNAME, GNUTYPE_LONGLINK,
    GNUTYPE_SPARSE]);
end;

{ round up to a whole number of blocks }
function BlockRound(Count: Int64): Int64;
var
  Blocks: Int64;
begin
  if Count < 0 then
    raise EInvalidHeaderError.Create('invalid offset');
  Blocks := Count div BLOCKSIZE;
  if Count mod BLOCKSIZE <> 0 then
    Inc(Blocks);
  Result := Blocks * BLOCKSIZE;
end;

{ fill the data up to a whole block with zeros }
function CreatePayload(const Payload: string): string;
var
  R: Integer;
begin
  Result := Payload;
  R := Length(Payload) mod BLOCKSIZE;
  if R > 0 then
    Result := Result + RepeatChar(#0, BLOCKSIZE - R);
end;

{ only characters below 128? }
function IsAsciiStr(const S: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if Ord(S[I]) >= $80 then
      Exit(False);
  Result := True;
end;

{ the 512 bytes of a header; each field has a fixed length }
function CreateHeader(const Info: TTarHdr; Format: Integer;
  const Encoding, Errors: string): string;
var
  DevMaj, DevMin, Buf, Ck: string;
  U, S: Int64;
begin
  { only devices have these two numbers }
  if (Info.TypeFlag = CHRTYPE) or (Info.TypeFlag = BLKTYPE) then
  begin
    DevMaj := Itn(Info.DevMajor, 8, Format);
    DevMin := Itn(Info.DevMinor, 8, Format);
  end
  else
  begin
    DevMaj := Stn('', 8, Encoding, Errors);
    DevMin := Stn('', 8, Encoding, Errors);
  end;
  Buf := Stn(Info.Name, 100, Encoding, Errors) +
    Itn(Info.Mode and $FFF, 8, Format) +
    Itn(Info.Uid, 8, Format) +
    Itn(Info.Gid, 8, Format) +
    Itn(Info.Size, 12, Format) +
    ItnNum(Info.Mtime, 12, Format) +
    '        ' +
    Info.TypeFlag +
    Stn(Info.LinkName, 100, Encoding, Errors) +
    Info.Magic +
    Stn(Info.Uname, 32, Encoding, Errors) +
    Stn(Info.Gname, 32, Encoding, Errors) +
    DevMaj + DevMin +
    Stn(Info.Prefix, 155, Encoding, Errors);
  { struct.pack("512s", ...) }
  if Length(Buf) > BLOCKSIZE then
    SetLength(Buf, BLOCKSIZE)
  else
    Buf := Buf + RepeatChar(#0, BLOCKSIZE - Length(Buf));
  CalcChksums(Buf, U, S);
  { the sum with six octal digits goes into its field }
  Ck := OctStr(U, 6);
  if Length(Ck) > 6 then
    Ck := Copy(Ck, Length(Ck) - 5, 6);
  Ck := Ck + #0;
  Result := Copy(Buf, 1, 148) + Ck + Copy(Buf, 156, 357);
end;

{ a long name: a header of its own, with the name as data }
function CreateGnuLongHeader(const AName, AType, Encoding,
  Errors: string): string;
var
  Info: TTarHdr;
  N: string;
begin
  { the zero at the end belongs to the name }
  N := EncodeStr(AName, Encoding, Errors) + #0;
  Info := EmptyHdr;
  Info.Name := '././@LongLink';
  Info.TypeFlag := AType;
  Info.Size := Length(N);
  Info.Magic := GNU_MAGIC;
  Result := CreateHeader(Info, USTAR_FORMAT, Encoding, Errors) +
    CreatePayload(N);
end;

{ can it be written as UTF-8? Bytes that were no text cannot }
function Utf8Ok(const S: string): Boolean;
begin
  try
    CodecEncodeText(S, 'utf-8', 'strict');
    Result := True;
  except
    on ECodecsUnicodeEncodeError do
      Result := False;
  end;
end;

{ a block of keywords and values that belongs to the next header or to all }
function CreatePaxGenericHeader(Pax: TTarPaxDict; const AType,
  Encoding: string): string;
var
  Binary: Boolean;
  Records, Kw, Val: string;
  I: Integer;
  L, N, P: Int64;
  Info: TTarHdr;
begin
  { one bad value is enough }
  Binary := False;
  for I := 0 to Pax.Count - 1 do
    if not Utf8Ok(Pax.Values[I]) then
    begin
      Binary := True;
      Break;
    end;
  Records := '';
  { tell the reader that the values are plain bytes }
  if Binary then
    Records := Records + '21 hdrcharset=BINARY'#10;
  for I := 0 to Pax.Count - 1 do
  begin
    Kw := EncodeStr(Pax.Keys[I], 'utf-8', 'strict');
    if Binary then
      Val := EncodeStr(Pax.Values[I], Encoding, 'surrogateescape')
    else
      Val := EncodeStr(Pax.Values[I], 'utf-8', 'strict');
    { the space, the equals sign and the line end }
    L := Length(Kw) + Length(Val) + 3;
    N := 0;
    P := 0;
    { the number in front counts its own digits too, so try until it fits }
    while True do
    begin
      N := L + Length(IntToStr(P));
      if N = P then
        Break;
      P := N;
    end;
    Records := Records + IntToStr(P) + ' ' + Kw + '=' + Val + #10;
  end;
  Info := EmptyHdr;
  Info.Name := '././@PaxHeader';
  Info.TypeFlag := AType;
  Info.Size := Length(Records);
  Info.Magic := POSIX_MAGIC;
  Result := CreateHeader(Info, USTAR_FORMAT, 'ascii', 'replace') +
    CreatePayload(Records);
end;

{ a plain, empty file with the rights 644 }
constructor TTarInfo.Create(const AName: string);
begin
  inherited Create;
  Name := AName;
  Mode := $1A4;
  HasMode := True;
  Uid := 0;
  HasUid := True;
  Gid := 0;
  HasGid := True;
  Size := 0;
  MtimeNum := TarNumInt(0);
  Chksum := 0;
  TypeFlag := REGTYPE;
  LinkName := '';
  Uname := '';
  HasUname := True;
  Gname := '';
  HasGname := True;
  DevMajor := 0;
  DevMinor := 0;
  Offset := 0;
  OffsetData := 0;
  Sparse := nil;
  HasSparse := False;
  PaxHeaders := TTarPaxDict.Create;
end;

destructor TTarInfo.Destroy;
begin
  PaxHeaders.Free;
  inherited Destroy;
end;

{ all fields; the lists are copied for real }
procedure TTarInfo.CopyFrom(Src: TTarInfo);
begin
  TarFile := Src.TarFile;
  Name := Src.Name;
  Mode := Src.Mode;
  HasMode := Src.HasMode;
  Uid := Src.Uid;
  HasUid := Src.HasUid;
  Gid := Src.Gid;
  HasGid := Src.HasGid;
  Size := Src.Size;
  MtimeNum := Src.MtimeNum;
  Chksum := Src.Chksum;
  TypeFlag := Src.TypeFlag;
  LinkName := Src.LinkName;
  Uname := Src.Uname;
  HasUname := Src.HasUname;
  Gname := Src.Gname;
  HasGname := Src.HasGname;
  DevMajor := Src.DevMajor;
  DevMinor := Src.DevMinor;
  Offset := Src.Offset;
  OffsetData := Src.OffsetData;
  Sparse := Copy(Src.Sparse);
  HasSparse := Src.HasSparse;
  PaxHeaders.Assign(Src.PaxHeaders);
  SparseStructs := Copy(Src.SparseStructs);
  SparseIsExtended := Src.SparseIsExtended;
  SparseOrigSize := Src.SparseOrigSize;
  HasSparseStructs := Src.HasSparseStructs;
  LinkTarget := Src.LinkTarget;
  HasLinkTarget := Src.HasLinkTarget;
end;

function TTarInfo.Clone: TTarInfo;
begin
  Result := TTarInfo.Create('');
  Result.CopyFrom(Self);
end;

{ repr() }
function TTarInfo.Repr: string;
begin
  Result := '<TarInfo ' + TarPyStrRepr(Name) + ' at 0x' +
    LowerCase(IntToHex(PtrUInt(Self), 1)) + '>';
end;

{ the time in whole seconds; 0 for None }
function TTarInfo.GetMtimeInt: Int64;
begin
  case MtimeNum.Kind of
    tnInt: Result := MtimeNum.I;
    tnFloat: Result := FloatToInt(MtimeNum.F);
  else
    Result := 0;
  end;
end;

{ the time as int, float or None }
procedure TTarInfo.SetMtimeInt(V: Int64);
begin
  MtimeNum := TarNumInt(V);
end;

procedure TTarInfo.SetMtimeFloat(V: Double);
begin
  MtimeNum := TarNumFloat(V);
end;

procedure TTarInfo.SetMtimeNone;
begin
  MtimeNum := TarNumNone;
end;

{ get_info(): the fields as they go into a header }
function GetInfo(Self_: TTarInfo): TTarHdr;
begin
  Result := EmptyHdr;
  Result.Name := Self_.Name;
  Result.Mode := Self_.Mode and $FFF;
  Result.Uid := Self_.Uid;
  Result.Gid := Self_.Gid;
  Result.Size := Self_.Size;
  Result.Mtime := Self_.MtimeNum;
  Result.Chksum := Self_.Chksum;
  Result.TypeFlag := Self_.TypeFlag;
  Result.LinkName := Self_.LinkName;
  Result.Uname := Self_.Uname;
  Result.Gname := Self_.Gname;
  Result.DevMajor := Self_.DevMajor;
  Result.DevMinor := Self_.DevMinor;
  { the name of a directory ends with a slash in the archive }
  if (Result.TypeFlag = DIRTYPE) and not EndsStr('/', Result.Name) then
    Result.Name := Result.Name + '/';
end;

{ tobuf(): one or more blocks in the wanted format }
function TTarInfo.ToBuf(Format: Integer; const Encoding,
  Errors: string): string;
begin
  { None in one of these fields cannot be written }
  if not HasMode then
    raise ETarValueError.Create('mode may not be None');
  if not HasUid then
    raise ETarValueError.Create('uid may not be None');
  if not HasGid then
    raise ETarValueError.Create('gid may not be None');
  if MtimeNum.Kind = tnNone then
    raise ETarValueError.Create('mtime may not be None');
  if not HasUname then
    raise ETarValueError.Create('uname may not be None');
  if not HasGname then
    raise ETarValueError.Create('gname may not be None');
  case Format of
    USTAR_FORMAT: Result := CreateUstarHeader(Encoding, Errors);
    GNU_FORMAT: Result := CreateGnuHeader(Encoding, Errors);
    PAX_FORMAT: Result := CreatePaxHeader(Encoding);
  else
    raise ETarValueError.Create('invalid format');
  end;
end;

{ a long name in two fields; it can only be cut at a slash }
function PosixSplitName(const AName, Encoding, Errors: string;
  out Prefix: string): string;
var
  Comps: TStringArray;
  I, J: Integer;
  P, N: string;
begin
  Comps := AName.Split(['/']);
  { try each slash, from the left }
  for I := 1 to High(Comps) do
  begin
    P := '';
    for J := 0 to I - 1 do
    begin
      if J > 0 then
        P := P + '/';
      P := P + Comps[J];
    end;
    N := '';
    for J := I to High(Comps) do
    begin
      if J > I then
        N := N + '/';
      N := N + Comps[J];
    end;
    { both parts fit }
    if (Length(EncodeStr(P, Encoding, Errors)) <= LENGTH_PREFIX) and
      (Length(EncodeStr(N, Encoding, Errors)) <= LENGTH_NAME) then
    begin
      Prefix := P;
      Exit(N);
    end;
  end;
  raise ETarValueError.Create('name is too long');
end;

{ the plain format: names must fit }
function TTarInfo.CreateUstarHeader(const Encoding, Errors: string): string;
var
  Info: TTarHdr;
  P: string;
begin
  Info := GetInfo(Self);
  Info.Magic := POSIX_MAGIC;
  if Length(EncodeStr(Info.LinkName, Encoding, Errors)) > LENGTH_LINK then
    raise ETarValueError.Create('linkname is too long');
  if Length(EncodeStr(Info.Name, Encoding, Errors)) > LENGTH_NAME then
  begin
    Info.Name := PosixSplitName(Info.Name, Encoding, Errors, P);
    Info.Prefix := P;
  end;
  Result := CreateHeader(Info, USTAR_FORMAT, Encoding, Errors);
end;

{ GNU: names that are too long get blocks of their own in front }
function TTarInfo.CreateGnuHeader(const Encoding, Errors: string): string;
var
  Info: TTarHdr;
begin
  Info := GetInfo(Self);
  Info.Magic := GNU_MAGIC;
  Result := '';
  if Length(EncodeStr(Info.LinkName, Encoding, Errors)) > LENGTH_LINK then
    Result := Result + CreateGnuLongHeader(Info.LinkName, GNUTYPE_LONGLINK,
      Encoding, Errors);
  if Length(EncodeStr(Info.Name, Encoding, Errors)) > LENGTH_NAME then
    Result := Result + CreateGnuLongHeader(Info.Name, GNUTYPE_LONGNAME,
      Encoding, Errors);
  Result := Result + CreateHeader(Info, GNU_FORMAT, Encoding, Errors);
end;

{ POSIX: all that does not fit goes into a block of keywords in front }
function TTarInfo.CreatePaxHeader(const Encoding: string): string;
var
  Info: TTarHdr;
  Pax: TTarPaxDict;
  I: Integer;
  Names, HNames: array[0..3] of string;
  Lengths: array[0..3] of Integer;
  V: string;
  NeedsPax: Boolean;
  ValStr: string;

  { one of the four texts by number }
  function StrField(Idx: Integer): string;
  begin
    case Idx of
      0: Result := Info.Name;
      1: Result := Info.LinkName;
      2: Result := Info.Uname;
    else
      Result := Info.Gname;
    end;
  end;

  { a number that needs too many digits goes into the block }
  procedure IntField(const FName: string; var Val: Int64; Digits: Integer);
  begin
    NeedsPax := False;
    if not ((Val >= 0) and (Val < Int64(1) shl ((Digits - 1) * 3))) then
    begin
      ValStr := IntToStr(Val);
      Val := 0;
      NeedsPax := True;
    end;
    if NeedsPax and not Pax.Has(FName) then
      Pax.Put(FName, ValStr);
  end;

var
  R: Int64;
  InRange: Boolean;
begin
  Info := GetInfo(Self);
  Info.Magic := POSIX_MAGIC;
  { a copy, because more keywords are added }
  Pax := PaxHeaders.Clone;
  try
    Names[0] := 'name'; HNames[0] := 'path'; Lengths[0] := LENGTH_NAME;
    Names[1] := 'linkname'; HNames[1] := 'linkpath';
    Lengths[1] := LENGTH_LINK;
    Names[2] := 'uname'; HNames[2] := 'uname'; Lengths[2] := 32;
    Names[3] := 'gname'; HNames[3] := 'gname'; Lengths[3] := 32;
    { a text that is too long or not ASCII needs a keyword }
    for I := 0 to 3 do
    begin
      { the caller gave a value already }
      if Pax.Has(HNames[I]) then
        Continue;
      V := StrField(I);
      if not IsAsciiStr(V) then
      begin
        Pax.Put(HNames[I], V);
        Continue;
      end;
      if Length(V) > Lengths[I] then
        Pax.Put(HNames[I], V);
    end;
    IntField('uid', Info.Uid, 8);
    IntField('gid', Info.Gid, 8);
    IntField('size', Info.Size, 12);
    { mtime: int or float }
    NeedsPax := False;
    if Info.Mtime.Kind = tnFloat then
    begin
      if IsNan(Info.Mtime.F) then
        raise ETarValueError.Create('cannot convert float NaN to integer');
      if IsInfinite(Info.Mtime.F) then
        raise ETarOverflowError.Create(
          'cannot convert float infinity to integer');
      { far enough from the limits of Int64 }
      InRange := (Abs(Info.Mtime.F) < 1e18);
      R := 0;
      if InRange then
      begin
        R := Round(Info.Mtime.F);
        InRange := (R >= 0) and (R < Int64(1) shl 33);
      end;
      { the keyword keeps the fraction, the field gets whole seconds }
      ValStr := PythonFloatRepr(Info.Mtime.F);
      if not InRange then
        Info.Mtime := TarNumInt(0)
      else
        Info.Mtime := TarNumInt(R);
      NeedsPax := True;
    end
    else if not ((Info.Mtime.I >= 0) and
      (Info.Mtime.I < Int64(1) shl 33)) then
    begin
      ValStr := IntToStr(Info.Mtime.I);
      Info.Mtime := TarNumInt(0);
      NeedsPax := True;
    end;
    if NeedsPax and not Pax.Has('mtime') then
      Pax.Put('mtime', ValStr);
    if Pax.Count > 0 then
      Result := CreatePaxGenericHeader(Pax, XHDTYPE, Encoding)
    else
      Result := '';
    Result := Result + CreateHeader(Info, USTAR_FORMAT, 'ascii', 'replace');
  finally
    Pax.Free;
  end;
end;

{ one block that holds for the whole archive }
class function TTarInfo.CreatePaxGlobalHeader(Pax: TTarPaxDict): string;
begin
  Result := CreatePaxGenericHeader(Pax, XGLTYPE, 'utf-8');
end;

{ the number of zero bytes }
function CountNul(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if S[I] = #0 then
      Inc(Result);
end;

{ frombuf(): read the fields of a header }
class function TTarInfo.FromBuf(const Buf, Encoding,
  Errors: string): TTarInfo;
var
  Ck, U, S, Off, Num: Int64;
  Obj: TTarInfo;
  Prefix: string;
  Pos_, I: Integer;
begin
  if Length(Buf) = 0 then
    raise EEmptyHeaderError.Create('empty header');
  if Length(Buf) <> BLOCKSIZE then
    raise ETruncatedHeaderError.Create('truncated header');
  { two such blocks end an archive }
  if CountNul(Buf) = BLOCKSIZE then
    raise EEOFHeaderError.Create('end of file header');
  { either way to add up the bytes is accepted }
  Ck := Nti(Copy(Buf, 149, 8));
  CalcChksums(Buf, U, S);
  if (Ck <> U) and (Ck <> S) then
    raise EInvalidHeaderError.Create('bad checksum');
  Obj := TTarInfo.Create('');
  try
    { the fields with their fixed places }
    Obj.Name := Nts(Copy(Buf, 1, 100), Encoding, Errors);
    Obj.Mode := Nti(Copy(Buf, 101, 8));
    Obj.Uid := Nti(Copy(Buf, 109, 8));
    Obj.Gid := Nti(Copy(Buf, 117, 8));
    Obj.Size := Nti(Copy(Buf, 125, 12));
    Obj.MtimeNum := TarNumInt(Nti(Copy(Buf, 137, 12)));
    Obj.Chksum := Ck;
    Obj.TypeFlag := Copy(Buf, 157, 1);
    Obj.LinkName := Nts(Copy(Buf, 158, 100), Encoding, Errors);
    Obj.Uname := Nts(Copy(Buf, 266, 32), Encoding, Errors);
    Obj.Gname := Nts(Copy(Buf, 298, 32), Encoding, Errors);
    Obj.DevMajor := Nti(Copy(Buf, 330, 8));
    Obj.DevMinor := Nti(Copy(Buf, 338, 8));
    Prefix := Nts(Copy(Buf, 346, 155), Encoding, Errors);
    { old archives have no type for a directory }
    if (Obj.TypeFlag = AREGTYPE) and EndsStr('/', Obj.Name) then
      Obj.TypeFlag := DIRTYPE;
    { the first four parts of a sparse file; more may follow in other blocks }
    if Obj.TypeFlag = GNUTYPE_SPARSE then
    begin
      Pos_ := 386;
      Obj.SparseStructs := nil;
      for I := 0 to 3 do
      begin
        Off := Nti(Copy(Buf, Pos_ + 1, 12));
        Num := Nti(Copy(Buf, Pos_ + 13, 12));
        SetLength(Obj.SparseStructs, Length(Obj.SparseStructs) + 1);
        Obj.SparseStructs[High(Obj.SparseStructs)].Offset := Off;
        Obj.SparseStructs[High(Obj.SparseStructs)].Size := Num;
        Inc(Pos_, 24);
      end;
      Obj.SparseIsExtended := Ord(Buf[483]) <> 0;
      Obj.SparseOrigSize := Nti(Copy(Buf, 484, 12));
      Obj.HasSparseStructs := True;
    end;
    { the slash at the end is only for the archive }
    if Obj.IsDir then
      Obj.Name := RStripChars(Obj.Name, '/');
    { put a long name together again; GNU uses this field for other things }
    if (Prefix <> '') and not IsGnuType(Obj.TypeFlag) then
      Obj.Name := Prefix + '/' + Obj.Name;
  except
    Obj.Free;
    raise;
  end;
  Result := Obj;
end;

{ ---- member processing (TarInfo._proc_*) ---- }

{ the values of a POSIX block replace those of the header }
procedure ApplyPaxInfo(Self_: TTarInfo; Pax: TTarPaxDict;
  const Encoding, Errors: string);
var
  I: Integer;
  K, V: string;
  N: Int64;
  F: Double;
begin
  for I := 0 to Pax.Count - 1 do
  begin
    K := Pax.Keys[I];
    V := Pax.Values[I];
    if K = 'GNU.sparse.name' then
      Self_.Name := V
    else if K = 'GNU.sparse.size' then
      Self_.Size := PyIntOrRaise(V)
    else if K = 'GNU.sparse.realsize' then
      Self_.Size := PyIntOrRaise(V)
    { the usual names of the keywords }
    else if K = 'path' then
      Self_.Name := RStripChars(V, '/')
    else if K = 'linkpath' then
      Self_.LinkName := V
    else if K = 'size' then
    begin
      { a bad number counts as 0 }
      if not PyParseInt(V, 10, N) then
        N := 0;
      Self_.Size := N;
    end
    else if K = 'mtime' then
    { a fraction of a second is possible }
    begin
      if PyParseFloat(V, F) then
        Self_.MtimeNum := TarNumFloat(F)
      else
        Self_.MtimeNum := TarNumInt(0);
    end
    else if K = 'uid' then
    begin
      if not PyParseInt(V, 10, N) then
        N := 0;
      Self_.Uid := N;
      Self_.HasUid := True;
    end
    else if K = 'gid' then
    begin
      if not PyParseInt(V, 10, N) then
        N := 0;
      Self_.Gid := N;
      Self_.HasGid := True;
    end
    else if K = 'uname' then
    begin
      Self_.Uname := V;
      Self_.HasUname := True;
    end
    else if K = 'gname' then
    begin
      Self_.Gname := V;
      Self_.HasGname := True;
    end;
  end;
  { all keywords are kept, also those without a field }
  Self_.PaxHeaders.Assign(Pax);
end;

{ as UTF-8, or in the encoding of the archive when that fails }
function DecodePaxField(const Value, Encoding, FallbackEncoding,
  FallbackErrors: string): string;
begin
  try
    Result := DecodeStr(Value, Encoding, 'strict');
  except
    on ECodecsUnicodeDecodeError do
      Result := DecodeStr(Value, FallbackEncoding, FallbackErrors);
  end;
end;

function ProcMember(Self_: TTarInfo; TarFile: TTarFile): TTarInfo; forward;

{ the header at the current place, with all blocks that belong to it }
class function TTarInfo.FromTarFile(ATarFile: TTarFile): TTarInfo;
var
  Buf: string;
  Obj: TTarInfo;
begin
  Buf := ATarFile.FileObj.Read(BLOCKSIZE);
  Obj := FromBuf(Buf, ATarFile.Encoding, ATarFile.Errors);
  try
    Obj.Offset := ATarFile.FileObj.Tell - BLOCKSIZE;
    Result := ProcMember(Obj, ATarFile);
  except
    Obj.Free;
    raise;
  end;
  { a block of its own, such as a long name, was only a help for the next
    header }
  if Result <> Obj then
    Obj.Free;
end;

{ the header that a help block belongs to; without it the archive is broken }
function NextHeader(TarFile: TTarFile): TTarInfo;
begin
  try
    Result := TTarInfo.FromTarFile(TarFile);
  except
    on E: EHeaderError do
      raise ESubsequentHeaderError.Create(E.Message);
  end;
end;

{ a normal member: its data follows, and the next header after that }
function ProcBuiltin(Self_: TTarInfo; TarFile: TTarFile): TTarInfo;
var
  Off: Int64;
begin
  Self_.OffsetData := TarFile.FileObj.Tell;
  Off := Self_.OffsetData;
  { only files have data in the archive }
  if Self_.IsReg or not IsSupportedType(Self_.TypeFlag) then
    Inc(Off, BlockRound(Self_.Size));
  TarFile.Offset := Off;
  { the values that hold for the whole archive }
  ApplyPaxInfo(Self_, TarFile.PaxHeaders, TarFile.Encoding, TarFile.Errors);
  if Self_.IsDir then
    Self_.Name := RStripChars(Self_.Name, '/');
  Result := Self_;
end;

{ a long name of GNU: the data is the name of the next member }
function ProcGnuLong(Self_: TTarInfo; TarFile: TTarFile): TTarInfo;
var
  Buf: string;
  Nxt: TTarInfo;
begin
  Buf := TarFile.FileObj.Read(BlockRound(Self_.Size));
  Nxt := NextHeader(TarFile);
  try
    { the member starts where its first block starts }
    Nxt.Offset := Self_.Offset;
    if Self_.TypeFlag = GNUTYPE_LONGNAME then
      Nxt.Name := Nts(Buf, TarFile.Encoding, TarFile.Errors)
    else if Self_.TypeFlag = GNUTYPE_LONGLINK then
      Nxt.LinkName := Nts(Buf, TarFile.Encoding, TarFile.Errors);
    { the slash at the end is only for the archive }
    if Nxt.IsDir and EndsStr('/', Nxt.Name) then
      Nxt.Name := Copy(Nxt.Name, 1, Length(Nxt.Name) - 1);
  except
    Nxt.Free;
    raise;
  end;
  Result := Nxt;
end;

{ a file with holes, in the old GNU form }
function ProcSparse(Self_: TTarInfo; TarFile: TTarFile): TTarInfo;
var
  Structs: TTarSparseArray;
  IsExt: Boolean;
  OrigSize, Off, Num: Int64;
  Buf: string;
  Pos_, I: Integer;
begin
  Structs := Copy(Self_.SparseStructs);
  IsExt := Self_.SparseIsExtended;
  OrigSize := Self_.SparseOrigSize;
  { the lists go, their content is kept above }
  Self_.SparseStructs := nil;
  Self_.HasSparseStructs := False;
  { more parts in further blocks, 21 in each }
  while IsExt do
  begin
    Buf := TarFile.FileObj.Read(BLOCKSIZE);
    Pos_ := 0;
    for I := 0 to 20 do
    begin
      Off := Nti(Copy(Buf, Pos_ + 1, 12));
      Num := Nti(Copy(Buf, Pos_ + 13, 12));
      { unused places are zero }
      if (Off <> 0) and (Num <> 0) then
      begin
        SetLength(Structs, Length(Structs) + 1);
        Structs[High(Structs)].Offset := Off;
        Structs[High(Structs)].Size := Num;
      end;
      Inc(Pos_, 24);
    end;
    if Length(Buf) < 505 then
      raise ETarIndexError.Create('index out of range');
    { another block of this kind follows }
    IsExt := Ord(Buf[505]) <> 0;
  end;
  Self_.Sparse := Structs;
  Self_.HasSparse := True;
  Self_.OffsetData := TarFile.FileObj.Tell;
  { the archive holds only the real data; Size becomes the full size }
  TarFile.Offset := Self_.OffsetData + BlockRound(Self_.Size);
  Self_.Size := OrigSize;
  Result := Self_;
end;

{ one record of a POSIX block, not decoded yet }
type
  TRawHeader = record
    Length_: Int64;
    Keyword: string;
    Value: string;
  end;

{ version 0.0 of sparse files: a keyword for each number }
procedure ProcGnuSparse00(Nxt: TTarInfo; const Raw: array of TRawHeader);
var
  Offs, Nums: array of Int64;
  I: Integer;
  S: string;
  V: Int64;
begin
  Offs := nil;
  Nums := nil;
  for I := 0 to High(Raw) do
  begin
    if (Raw[I].Keyword = 'GNU.sparse.offset') or
      (Raw[I].Keyword = 'GNU.sparse.numbytes') then
    begin
      try
        S := DecodeStr(Raw[I].Value, 'utf-8', 'strict');
      except
        on ECodecsUnicodeDecodeError do
          raise EInvalidHeaderError.Create('invalid header');
      end;
      if not PyParseInt(S, 10, V) then
        raise EInvalidHeaderError.Create('invalid header');
      if Raw[I].Keyword = 'GNU.sparse.offset' then
      begin
        SetLength(Offs, Length(Offs) + 1);
        Offs[High(Offs)] := V;
      end
      else
      begin
        SetLength(Nums, Length(Nums) + 1);
        Nums[High(Nums)] := V;
      end;
    end;
  end;
  { as many pairs as there are, as zip() does }
  SetLength(Nxt.Sparse, Min(Length(Offs), Length(Nums)));
  for I := 0 to High(Nxt.Sparse) do
  begin
    Nxt.Sparse[I].Offset := Offs[I];
    Nxt.Sparse[I].Size := Nums[I];
  end;
  Nxt.HasSparse := True;
end;

{ version 0.1: all numbers in one keyword, with commas between them }
procedure ProcGnuSparse01(Nxt: TTarInfo; Pax: TTarPaxDict);
var
  Parts: TStringArray;
  Vals: array of Int64;
  I: Integer;
begin
  Parts := Pax.Get('GNU.sparse.map').Split([',']);
  { an empty text gives one empty part, as in Python }
  if Length(Parts) = 0 then
  begin
    SetLength(Parts, 1);
    Parts[0] := '';
  end;
  SetLength(Vals, Length(Parts));
  for I := 0 to High(Parts) do
    Vals[I] := PyIntOrRaise(Parts[I]);
  SetLength(Nxt.Sparse, Length(Vals) div 2);
  for I := 0 to High(Nxt.Sparse) do
  begin
    Nxt.Sparse[I].Offset := Vals[2 * I];
    Nxt.Sparse[I].Size := Vals[2 * I + 1];
  end;
  Nxt.HasSparse := True;
end;

{ cut the first line off }
procedure SplitNl(var Buf: string; out Head: string);
var
  P: Integer;
begin
  P := Pos(#10, Buf);
  if P = 0 then
    raise ETarValueError.Create(
      'not enough values to unpack (expected 2, got 1)');
  Head := Copy(Buf, 1, P - 1);
  Buf := Copy(Buf, P + 1, MaxInt);
end;

{ version 1.0: the numbers stand in front of the data, one on each line }
procedure ProcGnuSparse10(Nxt: TTarInfo; TarFile: TTarFile);
var
  Buf, Head: string;
  Fields: Int64;
  Vals: array of Int64;
  I: Integer;
begin
  Vals := nil;
  Buf := TarFile.FileObj.Read(BLOCKSIZE);
  SplitNl(Buf, Head);
  { the first line tells how many pairs follow }
  Fields := PyIntOrRaise(Head, True);
  while Length(Vals) < Fields * 2 do
  begin
    { the line goes on in the next block }
    if Pos(#10, Buf) = 0 then
      Buf := Buf + TarFile.FileObj.Read(BLOCKSIZE);
    SplitNl(Buf, Head);
    SetLength(Vals, Length(Vals) + 1);
    Vals[High(Vals)] := PyIntOrRaise(Head, True);
  end;
  { the data starts behind the numbers }
  Nxt.OffsetData := TarFile.FileObj.Tell;
  SetLength(Nxt.Sparse, Length(Vals) div 2);
  for I := 0 to High(Nxt.Sparse) do
  begin
    Nxt.Sparse[I].Offset := Vals[2 * I];
    Nxt.Sparse[I].Size := Vals[2 * I + 1];
  end;
  Nxt.HasSparse := True;
end;

{ _header_length_prefix_re.match(buf, pos): 1..20 digits then a space }
function MatchLengthPrefix(const Buf: string; Pos_: Integer;
  out Digits: string): Boolean;
var
  I: Integer;
begin
  { 21 digits are enough to see that there are too many }
  I := Pos_;
  while (I <= Length(Buf)) and (Buf[I] in ['0'..'9']) and
    (I - Pos_ < 21) do
    Inc(I);
  Result := (I > Pos_) and (I - Pos_ <= 20) and (I <= Length(Buf)) and
    (Buf[I] = ' ');
  if Result then
    Digits := Copy(Buf, Pos_, I - Pos_);
end;

{ a POSIX block: records of the form LENGTH KEYWORD=VALUE }
function ProcPax(Self_: TTarInfo; TarFile: TTarFile): TTarInfo;
var
  Buf, Digits, KV, RawKw, RawVal, Enc, Kw, Val: string;
  Pax: TTarPaxDict;
  OwnPax: Boolean;
  Pos_, EndOff, EqPos: Integer;
  Len_: Int64;
  Raw: array of TRawHeader;
  I: Integer;
  Nxt: TTarInfo;
  Off: Int64;
  HasEnc: Boolean;
begin
  Buf := TarFile.FileObj.Read(BlockRound(Self_.Size));
  { for the whole archive, so change its own dictionary }
  if Self_.TypeFlag = XGLTYPE then
  begin
    Pax := TarFile.PaxHeaders;
    OwnPax := False;
  end
  else
  begin
    { for the next member only, so work on a copy }
    Pax := TarFile.PaxHeaders.Clone;
    OwnPax := True;
  end;
  try
    Pos_ := 1;
    HasEnc := False;
    Enc := '';
    Raw := nil;
    { a zero byte ends the records }
    while (Length(Buf) >= Pos_) and (Buf[Pos_] <> #0) do
    begin
      if not MatchLengthPrefix(Buf, Pos_, Digits) then
        raise EInvalidHeaderError.Create('invalid header');
      { far more than any block has; the test below refuses it }
      if Length(Digits) > 18 then
        Len_ := High(Int64)
      else
        Len_ := StrToInt64(Digits);
      { the shortest record has five characters }
      if Len_ < 5 then
        raise EInvalidHeaderError.Create('invalid header');
      if (Pos_ - 1) + Len_ > Length(Buf) then
        raise EInvalidHeaderError.Create('invalid header');
      { the place of the line end }
      EndOff := Pos_ + Integer(Len_) - 1;
      KV := Copy(Buf, Pos_ + Length(Digits) + 1,
        EndOff - (Pos_ + Length(Digits) + 1));
      { split at the first equals sign }
      EqPos := Pos('=', KV);
      if EqPos > 0 then
      begin
        RawKw := Copy(KV, 1, EqPos - 1);
        RawVal := Copy(KV, EqPos + 1, MaxInt);
      end
      else
      begin
        RawKw := KV;
        RawVal := '';
      end;
      { no keyword, no equals sign, or no line end at the end }
      if (RawKw = '') or (EqPos = 0) or (Buf[EndOff] <> #10) then
        raise EInvalidHeaderError.Create('invalid header');
      SetLength(Raw, Length(Raw) + 1);
      Raw[High(Raw)].Length_ := Len_;
      Raw[High(Raw)].Keyword := RawKw;
      Raw[High(Raw)].Value := RawVal;
      { the first of these tells how the names are written }
      if (RawKw = 'hdrcharset') and not HasEnc then
      begin
        if RawVal = 'BINARY' then
          Enc := TarFile.Encoding
        else
          Enc := 'utf-8';
        HasEnc := True;
      end;
      Inc(Pos_, Integer(Len_));
    end;
    if not HasEnc then
      Enc := 'utf-8';
    { now that the encoding is known, decode all }
    for I := 0 to High(Raw) do
    begin
      Kw := DecodePaxField(Raw[I].Keyword, 'utf-8', 'utf-8', TarFile.Errors);
      { only names can have another encoding than UTF-8 }
      if (Kw = 'path') or (Kw = 'linkpath') or (Kw = 'uname') or
        (Kw = 'gname') then
        Val := DecodePaxField(Raw[I].Value, Enc, TarFile.Encoding,
          TarFile.Errors)
      else
        Val := DecodePaxField(Raw[I].Value, 'utf-8', 'utf-8', TarFile.Errors);
      Pax.Put(Kw, Val);
    end;
    { the member that the block belongs to }
    Nxt := NextHeader(TarFile);
    try
      { the three ways to describe a sparse file }
      if Pax.Has('GNU.sparse.map') then
        ProcGnuSparse01(Nxt, Pax)
      else if Pax.Has('GNU.sparse.size') then
        ProcGnuSparse00(Nxt, Raw)
      else if (Pax.Has('GNU.sparse.major') and
        (Pax.Get('GNU.sparse.major') = '1')) and
        (Pax.Has('GNU.sparse.minor') and
        (Pax.Get('GNU.sparse.minor') = '0')) then
        ProcGnuSparse10(Nxt, TarFile);
      { not for a block that holds for the whole archive; ProcBuiltin did that
        already }
      if (Self_.TypeFlag = XHDTYPE) or (Self_.TypeFlag = SOLARIS_XHDTYPE) then
      begin
        ApplyPaxInfo(Nxt, Pax, TarFile.Encoding, TarFile.Errors);
        Nxt.Offset := Self_.Offset;
        { the size in the header was wrong, so find the next header again }
        if Pax.Has('size') then
        begin
          Off := Nxt.OffsetData;
          if Nxt.IsReg or not IsSupportedType(Nxt.TypeFlag) then
            Inc(Off, BlockRound(Nxt.Size));
          TarFile.Offset := Off;
        end;
      end;
    except
      Nxt.Free;
      raise;
    end;
    Result := Nxt;
  finally
    if OwnPax then
      Pax.Free;
  end;
end;

{ the type decides what follows the header }
function ProcMember(Self_: TTarInfo; TarFile: TTarFile): TTarInfo;
var
  T: string;
begin
  T := Self_.TypeFlag;
  if (T = GNUTYPE_LONGNAME) or (T = GNUTYPE_LONGLINK) then
    Result := ProcGnuLong(Self_, TarFile)
  else if T = GNUTYPE_SPARSE then
    Result := ProcSparse(Self_, TarFile)
  else if (T = XHDTYPE) or (T = XGLTYPE) or (T = SOLARIS_XHDTYPE) then
    Result := ProcPax(Self_, TarFile)
  else
    Result := ProcBuiltin(Self_, TarFile);
end;

{ what kind of member it is }
function TTarInfo.IsReg: Boolean;
begin
  Result := InTypes(TypeFlag, [REGTYPE, AREGTYPE, CONTTYPE, GNUTYPE_SPARSE]);
end;

function TTarInfo.IsFile: Boolean;
begin
  Result := IsReg;
end;

function TTarInfo.IsDir: Boolean;
begin
  Result := TypeFlag = DIRTYPE;
end;

function TTarInfo.IsSym: Boolean;
begin
  Result := TypeFlag = SYMTYPE;
end;

function TTarInfo.IsLnk: Boolean;
begin
  Result := TypeFlag = LNKTYPE;
end;

function TTarInfo.IsChr: Boolean;
begin
  Result := TypeFlag = CHRTYPE;
end;

function TTarInfo.IsBlk: Boolean;
begin
  Result := TypeFlag = BLKTYPE;
end;

function TTarInfo.IsFifo: Boolean;
begin
  Result := TypeFlag = FIFOTYPE;
end;

function TTarInfo.IsSparse: Boolean;
begin
  Result := HasSparse;
end;

function TTarInfo.IsDev: Boolean;
begin
  Result := InTypes(TypeFlag, [CHRTYPE, BLKTYPE, FIFOTYPE]);
end;

function TTarInfo.IsRegFile: Boolean;
begin
  Result := IsReg;
end;

function TTarInfo.IsSymlink: Boolean;
begin
  Result := IsSym;
end;

function TTarInfo.IsHardlink: Boolean;
begin
  Result := IsLnk;
end;

{ pax_headers.get() }
function TTarInfo.PaxGet(const Key: string; const Default: string): string;
begin
  Result := PaxHeaders.Get(Key, Default);
end;

{ ---- os.path.realpath(strict=ALLOW_MISSING) ---- }

{$IFDEF UNIX}
{ the type and the rights of a file or a link itself; False when it is missing
  }
function LstatMode(const P: string; out Mode: LongWord): Boolean;
var
  St: BaseUnix.Stat;
  E: Integer;
begin
  if fpLstat(P, St) = 0 then
  begin
    Mode := St.st_mode;
    Exit(True);
  end;
  E := fpGetErrno;
  if E = ESysENOENT then
    Exit(False);
  raise OsErr(E, P);
end;

{ where a link points to }
function ReadLinkStr(const P: string): string;
var
  Buf: array[0..4095] of Char;
  N: TSsize;
begin
  N := fpReadLink(PChar(P), @Buf[0], SizeOf(Buf));
  if N < 0 then
    raise OsErr(fpGetErrno, P);
  SetString(Result, PChar(@Buf[0]), N);
end;

{ the links that were followed already, with their targets }
type
  TSeenMap = record
    Keys: array of string;
    Vals: array of string;
    Resolved: array of Boolean;
  end;

function SeenIndex(const Seen: TSeenMap; const K: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Seen.Keys) do
    if Seen.Keys[I] = K then
      Exit(I);
  Result := -1;
end;

{ follow all links in Rest, starting from Path; Ok is False for a loop }
function JoinRealPath(Path, Rest: string; var Seen: TSeenMap;
  out Ok: Boolean): string;
var
  PL: TPathLib;
  NameS, NewPath: string;
  P, Idx: Integer;
  SP: TStringPair;
  Mode: LongWord;
  IsLink, SubOk: Boolean;
  St: BaseUnix.Stat;
begin
  PL := PosixPathLib;
  { from the root again }
  if PL.IsAbs(Rest) then
  begin
    Rest := Copy(Rest, 2, MaxInt);
    Path := '/';
  end;
  { one part of the path after the other }
  while Rest <> '' do
  begin
    P := Pos('/', Rest);
    if P > 0 then
    begin
      NameS := Copy(Rest, 1, P - 1);
      Rest := Copy(Rest, P + 1, MaxInt);
    end
    else
    begin
      NameS := Rest;
      Rest := '';
    end;
    { these two change nothing }
    if (NameS = '') or (NameS = '.') then
      Continue;
    if NameS = '..' then
    begin
      { go up, but not above a path that starts with two points }
      if Path <> '' then
      begin
        SP := PL.Split(Path);
        Path := SP.Head;
        if SP.Tail = '..' then
          Path := PL.Join([Path, '..', '..']);
      end
      else
        Path := '..';
      Continue;
    end;
    NewPath := PL.Join([Path, NameS]);
    { a name that is missing counts as a plain one }
    IsLink := LstatMode(NewPath, Mode) and fpS_ISLNK(Mode);
    if not IsLink then
    begin
      Path := NewPath;
      Continue;
    end;
    Idx := SeenIndex(Seen, NewPath);
    if Idx >= 0 then
    begin
      { this link was resolved before }
      if Seen.Resolved[Idx] then
      begin
        Path := Seen.Vals[Idx];
        Continue;
      end;
      { symlink loop; strict: os.stat raises ELOOP }
      if fpStat(NewPath, St) <> 0 then
        raise OsErr(fpGetErrno, NewPath);
      raise OsErr(40, NewPath);
    end;
    { not resolved yet: seen again before the end it is a loop }
    SetLength(Seen.Keys, Length(Seen.Keys) + 1);
    SetLength(Seen.Vals, Length(Seen.Vals) + 1);
    SetLength(Seen.Resolved, Length(Seen.Resolved) + 1);
    Idx := High(Seen.Keys);
    Seen.Keys[Idx] := NewPath;
    Seen.Vals[Idx] := '';
    Seen.Resolved[Idx] := False;
    Path := JoinRealPath(Path, ReadLinkStr(NewPath), Seen, SubOk);
    if not SubOk then
    begin
      Ok := False;
      Exit(PL.Join([Path, Rest]));
    end;
    Idx := SeenIndex(Seen, NewPath);
    Seen.Vals[Idx] := Path;
    Seen.Resolved[Idx] := True;
  end;
  Ok := True;
  Result := Path;
end;
{$ENDIF}

{ the path without links, so that no link can lead out of a directory }
function TarRealPath(const P: string): string;
{$IFDEF UNIX}
var
  Seen: TSeenMap;
  Ok: Boolean;
{$ENDIF}
begin
  {$IFDEF UNIX}
  Seen.Keys := nil;
  Seen.Vals := nil;
  Seen.Resolved := nil;
  Result := PosixPathLib.AbsPath(JoinRealPath('', P, Seen, Ok));
  {$ELSE}
  Result := HostPath.AbsPath(P);
  {$ENDIF}
end;

{ ---- extraction filters (PEP 706) ---- }

type
  { what a filter wants to change in a member }
  TNewAttrs = record
    HasName: Boolean;
    Name: string;
    HasMode: Boolean;
    Mode: Int64;
    ModeNone: Boolean;
    ClearOwner: Boolean;   { uid/gid/uname/gname -> None }
    ClearUid, ClearGid, ClearUname, ClearGname: Boolean;
    HasLinkName: Boolean;
    LinkName: string;
  end;

{ the checks of the filters tar and data; raises an error for a dangerous
  member }
function GetFilteredAttrs(Member: TTarInfo; DestPath: string;
  ForData: Boolean): TNewAttrs;
var
  PL: TPathLib;
  NameS, TargetPath, Normalized: string;
  M: Int64;
  MNone: Boolean;
begin
  Result := Default(TNewAttrs);
  PL := HostPath;
  NameS := Member.Name;
  DestPath := TarRealPath(DestPath);
  { an absolute name becomes a relative one }
  if StartsStr('/', NameS) or StartsStr(PL.Sep, NameS) then
  begin
    NameS := LStripChars(Member.Name, '/' + PL.Sep);
    Result.HasName := True;
    Result.Name := NameS;
  end;
  { such as a drive letter }
  if PL.IsAbs(NameS) then
    raise EAbsolutePathError.CreateFor(Member.Name);
  TargetPath := TarRealPath(PL.Join([DestPath, NameS]));
  { the points in the name, or a link, lead out of the target }
  if PL.CommonPath([TargetPath, DestPath]) <> DestPath then
    raise EOutsideDestinationError.CreateFor(Member.Name, TargetPath);
  if Member.HasMode then
  begin
    { no write access for others, and no special bits }
    M := Member.Mode and $1ED;
    MNone := False;
    if ForData then
    begin
      if Member.IsReg or Member.IsLnk then
      begin
        { may the owner run it? If not, nobody may }
        if (M and $40) = 0 then
          M := M and not Int64($49);
        { the owner can always read and write }
        M := M or $180;
      end
      { the rights of these are ignored }
      else if Member.IsDir or Member.IsSym then
        MNone := True
      else
        raise ESpecialFileError.CreateFor(Member.Name);
    end;
    if MNone or (M <> Member.Mode) then
    begin
      Result.HasMode := True;
      Result.Mode := M;
      Result.ModeNone := MNone;
    end;
  end;
  if ForData then
  { the owner of the files is the user who unpacks }
  begin
    Result.ClearUid := Member.HasUid;
    Result.ClearGid := Member.HasGid;
    Result.ClearUname := Member.HasUname;
    Result.ClearGname := Member.HasGname;
    if Member.IsLnk or Member.IsSym then
    begin
      { a link must stay inside the target too }
      if PL.IsAbs(Member.LinkName) then
        raise EAbsoluteLinkError.CreateFor(Member.Name);
      Normalized := PL.NormPath(Member.LinkName);
      if Normalized <> Member.LinkName then
      begin
        Result.HasLinkName := True;
        Result.LinkName := Normalized;
      end;
      { a symbolic link starts from its own place, a hard link from the top }
      if Member.IsSym then
        TargetPath := PL.Join([DestPath, PL.DirName(NameS), Member.LinkName])
      else
        TargetPath := PL.Join([DestPath, Member.LinkName]);
      TargetPath := TarRealPath(TargetPath);
      if PL.CommonPath([TargetPath, DestPath]) <> DestPath then
        raise ELinkOutsideDestinationError.CreateFor(Member.Name,
          TargetPath);
    end;
  end;
end;

{ is there anything to change? }
function AnyAttrs(const A: TNewAttrs): Boolean;
begin
  Result := A.HasName or A.HasMode or A.ClearUid or A.ClearGid or
    A.ClearUname or A.ClearGname or A.HasLinkName;
end;

{ a changed copy; the member itself stays as it is }
function ApplyAttrs(Member: TTarInfo; const A: TNewAttrs): TTarInfo;
begin
  Result := Member.Clone;
  if A.HasName then
    Result.Name := A.Name;
  if A.HasMode then
  begin
    Result.HasMode := not A.ModeNone;
    if A.ModeNone then
      Result.Mode := 0
    else
      Result.Mode := A.Mode;
  end;
  if A.HasLinkName then
    Result.LinkName := A.LinkName;
  if A.ClearUid then
  begin
    Result.HasUid := False;
    Result.Uid := 0;
  end;
  if A.ClearGid then
  begin
    Result.HasGid := False;
    Result.Gid := 0;
  end;
  if A.ClearUname then
  begin
    Result.HasUname := False;
    Result.Uname := '';
  end;
  if A.ClearGname then
  begin
    Result.HasGname := False;
    Result.Gname := '';
  end;
end;

{ the filter that allows everything }
function FullyTrustedFilter(Member: TTarInfo;
  const DestPath: string): TTarInfo;
begin
  Result := Member;
end;

{ the filter for archives that are handled like the program tar does }
function TarFilter(Member: TTarInfo; const DestPath: string): TTarInfo;
var
  A: TNewAttrs;
begin
  A := GetFilteredAttrs(Member, DestPath, False);
  if AnyAttrs(A) then
    Result := ApplyAttrs(Member, A)
  else
    Result := Member;
end;

{ the filter for archives that only hold data; the strictest one }
function DataFilter(Member: TTarInfo; const DestPath: string): TTarInfo;
var
  A: TNewAttrs;
begin
  A := GetFilteredAttrs(Member, DestPath, True);
  if AnyAttrs(A) then
    Result := ApplyAttrs(Member, A)
  else
    Result := Member;
end;

{ ---- pwd / grp (from /etc/passwd and /etc/group) ---- }

{ a line of /etc/passwd or /etc/group, by number or by name }
function LookupDb(const Path: string; ById: Boolean; Id: Int64;
  const AName: string; out OutName: string; out OutId: Int64): Boolean;
var
  SL: TStringList;
  I: Integer;
  F: TStringArray;
  V: Int64;
begin
  Result := False;
  OutName := '';
  OutId := 0;
  {$IFDEF UNIX}
  if not FileExists(Path) then
    Exit;
  SL := TStringList.Create;
  try
    try
      SL.LoadFromFile(Path);
    except
      Exit;
    end;
    for I := 0 to SL.Count - 1 do
    begin
      { name, password and number are the first three fields of both }
      F := SL[I].Split([':']);
      if Length(F) < 3 then
        Continue;
      if not TryStrToInt64(F[2], V) then
        Continue;
      if (ById and (V = Id)) or ((not ById) and (F[0] = AName)) then
      begin
        OutName := F[0];
        OutId := V;
        Exit(True);
      end;
    end;
  finally
    SL.Free;
  end;
  {$ENDIF}
end;

{ ---- operating system helpers ---- }

{ follows links, so a broken link does not exist }
function PathExists(const P: string): Boolean;
{$IFDEF UNIX}
var
  St: BaseUnix.Stat;
{$ENDIF}
begin
  {$IFDEF UNIX}
  Result := fpStat(P, St) = 0;
  {$ELSE}
  Result := FileExists(P) or DirectoryExists(P);
  {$ENDIF}
end;

{ a link itself, even when it is broken }
function PathLexists(const P: string): Boolean;
{$IFDEF UNIX}
var
  St: BaseUnix.Stat;
{$ENDIF}
begin
  {$IFDEF UNIX}
  Result := fpLstat(P, St) = 0;
  {$ELSE}
  Result := PathExists(P);
  {$ENDIF}
end;

{ also a link to a directory }
function PathIsDir(const P: string): Boolean;
{$IFDEF UNIX}
var
  St: BaseUnix.Stat;
{$ENDIF}
begin
  {$IFDEF UNIX}
  Result := (fpStat(P, St) = 0) and fpS_ISDIR(St.st_mode);
  {$ELSE}
  Result := DirectoryExists(P);
  {$ENDIF}
end;

{ one directory; an error for one that is there already }
procedure OsMkdir(const P: string; Mode: LongWord);
begin
  {$IFDEF UNIX}
  if fpMkdir(P, Mode) <> 0 then
    raise OsErr(fpGetErrno, P);
  {$ELSE}
  if PathExists(P) then
    raise OsErr(17, P);
  if not CreateDir(P) then
    raise OsErr(2, P);
  {$ENDIF}
end;

{ the directory with all above it }
procedure OsMakeDirs(const P: string);
var
  PL: TPathLib;
  SP: TStringPair;
  Head, Tail: string;
begin
  PL := HostPath;
  SP := PL.Split(P);
  Head := SP.Head;
  Tail := SP.Tail;
  { a slash at the end }
  if Tail = '' then
  begin
    SP := PL.Split(Head);
    Head := SP.Head;
    Tail := SP.Tail;
  end;
  if (Head <> '') and (Tail <> '') and not PathExists(Head) then
  begin
    try
      { another program may have made it since }
      OsMakeDirs(Head);
    except
      on ETarFileExistsError do
        ;
    end;
  end;
  if Tail = '.' then
    Exit;
  { 777, less what umask takes away }
  OsMkdir(P, $1FF);
end;

{ ---- TarFile ---- }

{ repr() of an error, for the messages }
function TarFileExcRepr(E: Exception): string;
begin
  Result := TarExcName(E) + '(' + TarPyStrRepr(E.Message) + ')';
end;

{ what all constructors do; -1 stands for a value that was not given }
procedure TTarFile.Init(const AName: string; AHasName: Boolean;
  const AMode: string; AFileObj: TTarFileObj; AExt: Boolean;
  AFormat: Integer; const AEncoding, AErrors: string;
  APax: TTarPaxDict; AIgnoreZeros: Integer; AErrorLevel: Integer;
  ADereference: Integer; ADebug: Integer; ACopyBufSize: Int64);
var
  FMode_, NameS: string;
  HasN: Boolean;
  Info: TTarInfo;
  Buf: string;
  Done: Boolean;
begin
  FMembers := TList.Create;
  FOwned := TList.Create;
  PaxHeaders := TTarPaxDict.Create;
  Format := DEFAULT_FORMAT;
  Encoding := TAR_ENCODING;
  Errors := 'surrogateescape';
  Debug := 0;
  Dereference := False;
  IgnoreZeros := False;
  ErrorLevel := 1;
  ExtractionFilter := nil;
  if (AMode <> 'r') and (AMode <> 'a') and (AMode <> 'w') and
    (AMode <> 'x') then
    raise ETarValueError.Create('mode must be ''r'', ''a'', ''w'' or ''x''');
  Mode := AMode;
  if AMode = 'r' then FMode_ := 'rb'
  else if AMode = 'a' then FMode_ := 'r+b'
  else if AMode = 'w' then FMode_ := 'wb'
  else FMode_ := 'xb';
  NameS := AName;
  HasN := AHasName;
  { no file given: open the name }
  if AFileObj = nil then
  begin
    { there is nothing to append to }
    if (Mode = 'a') and not PathExists(NameS) then
    begin
      Mode := 'w';
      FMode_ := 'wb';
    end;
    AFileObj := TTarStreamFile.CreateOpen(NameS, FMode_);
    FOwnsFileObj := True;
    FExtFileObj := False;
  end
  else
  begin
    { a file may know its name }
    if not HasN then
      HasN := AFileObj.GetName(NameS);
    FExtFileObj := AExt;
  end;
  { kept to see later that the archive is not added to itself }
  if HasN and (NameS <> '') then
  begin
    Name := HostPath.AbsPath(NameS);
    HasName := True;
  end
  else
  begin
    Name := '';
    HasName := False;
  end;
  FileObj := AFileObj;
  if AFormat <> -1 then
    Format := AFormat;
  if ADereference <> -1 then
    Dereference := ADereference <> 0;
  if AIgnoreZeros <> -1 then
    IgnoreZeros := AIgnoreZeros <> 0;
  if AEncoding <> '' then
    Encoding := AEncoding;
  Errors := AErrors;
  if (APax <> nil) and (Format = PAX_FORMAT) then
    PaxHeaders.Assign(APax);
  if ADebug <> -1 then
    Debug := ADebug;
  if AErrorLevel <> -1 then
    ErrorLevel := AErrorLevel;
  CopyBufSize := ACopyBufSize;
  FClosed := False;
  FLoaded := False;
  { the archive may start in the middle of a file }
  Offset := FileObj.Tell;
  try
    { read the first header at once, to see whether this is an archive }
    if Mode = 'r' then
    begin
      FHasFirstMember := False;
      FFirstMember := nil;
      FFirstMember := Next;
      FHasFirstMember := FFirstMember <> nil;
    end;
    if Mode = 'a' then
    begin
      { go behind the last member }
      Done := False;
      while not Done do
      begin
        FileObj.Seek(Offset);
        try
          Info := TTarInfo.FromTarFile(Self);
          FMembers.Add(Keep(Info));
        except
          { the end mark: write over it }
          on E: EEOFHeaderError do
          begin
            FileObj.Seek(Offset);
            Done := True;
          end;
          on E: EHeaderError do
            raise EReadError.Create(E.Message);
        end;
      end;
    end;
    { a new archive has no old members to read }
    if (Mode = 'a') or (Mode = 'w') or (Mode = 'x') then
    begin
      FLoaded := True;
      { keywords for the whole archive come first }
      if PaxHeaders.Count > 0 then
      begin
        Buf := TTarInfo.CreatePaxGlobalHeader(PaxHeaders);
        FileObj.Write(Buf);
        Inc(Offset, Length(Buf));
      end;
    end;
  except
    { the constructor failed: close what was opened here }
    if not FExtFileObj then
      FileObj.Close;
    FClosed := True;
    raise;
  end;
end;

{ for a file name }
constructor TTarFile.Create(const AName: string; const AMode: string;
  AFormat: Integer; const AEncoding: string; const AErrors: string;
  APax: TTarPaxDict; AIgnoreZeros: Integer; AErrorLevel: Integer;
  ADereference: Integer; ADebug: Integer; ACopyBufSize: Int64);
begin
  inherited Create;
  Init(AName, True, AMode, nil, False, AFormat, AEncoding, AErrors, APax,
    AIgnoreZeros, AErrorLevel, ADereference, ADebug, ACopyBufSize);
end;

constructor TTarFile.CreateFileObj(AFileObj: TTarFileObj;
  AOwnsFileObj: Boolean; const AName: string; AHasName: Boolean;
  const AMode: string; AFormat: Integer; const AEncoding: string;
  const AErrors: string; APax: TTarPaxDict; AIgnoreZeros: Integer;
  AErrorLevel: Integer; ADereference: Integer; ADebug: Integer;
  ACopyBufSize: Int64);
begin
  inherited Create;
  FOwnsFileObj := AOwnsFileObj;
  Init(AName, AHasName, AMode, AFileObj, True, AFormat, AEncoding, AErrors,
    APax, AIgnoreZeros, AErrorLevel, ADereference, ADebug, ACopyBufSize);
end;

destructor TTarFile.Destroy;
var
  I: Integer;
begin
  { all members that this archive made or took over }
  if FOwned <> nil then
    for I := FOwned.Count - 1 downto 0 do
      TTarInfo(FOwned[I]).Free;
  FOwned.Free;
  FMembers.Free;
  PaxHeaders.Free;
  { the file last, since the objects above may use it }
  if FOwnsFileObj then
    FreeAndNil(FileObj);
  for I := High(FExtraObjs) downto 0 do
    FExtraObjs[I].Free;
  FLegacyStream.Free;
  inherited Destroy;
end;

{ remember an object that must live as long as the archive }
procedure TTarFile.AddOwnedObj(O: TTarFileObj);
begin
  SetLength(FExtraObjs, Length(FExtraObjs) + 1);
  FExtraObjs[High(FExtraObjs)] := O;
end;

{ the archive frees this member at the end }
function TTarFile.Keep(Info: TTarInfo): TTarInfo;
begin
  if (Info <> nil) and (FOwned.IndexOf(Info) < 0) then
    FOwned.Add(Info);
  Result := Info;
end;

function TTarFile.Own(Info: TTarInfo): TTarInfo;
begin
  Result := Keep(Info);
end;

{ kwargs a sub-opener does not take reach TarFile.__init__ }
procedure CheckKwargs(CompressLevel, Preset: Integer;
  AllowLevel, AllowPreset: Boolean);
begin
  if (CompressLevel <> -1) and not AllowLevel then
    raise ETarTypeError.Create('TarFile.__init__() got an unexpected ' +
      'keyword argument ''compresslevel''');
  if (Preset <> -1) and not AllowPreset then
    raise ETarTypeError.Create('TarFile.__init__() got an unexpected ' +
      'keyword argument ''preset''');
end;

type
  { the parameters of open() in one record, so that they pass easily }
  TOpenArgs = record
    Name: string;
    HasName: Boolean;
    Format: Integer;
    Encoding, Errors: string;
    Pax: TTarPaxDict;
    IgnoreZeros, ErrorLevel, Dereference, Debug: Integer;
    CopyBufSize: Int64;
    CompressLevel, Preset: Integer;
  end;

{ taropen(): an archive without compression }
function DoTarOpen(const A: TOpenArgs; const AMode: string;
  AFileObj: TTarFileObj; AllowLevel, AllowPreset: Boolean;
  OwnsObj: Boolean): TTarFile;
begin
  if (AMode <> 'r') and (AMode <> 'a') and (AMode <> 'w') and
    (AMode <> 'x') then
    raise ETarValueError.Create('mode must be ''r'', ''a'', ''w'' or ''x''');
  CheckKwargs(A.CompressLevel, A.Preset, AllowLevel, AllowPreset);
  { without a file object the archive opens the name itself }
  if AFileObj = nil then
    Result := TTarFile.Create(A.Name, AMode, A.Format, A.Encoding, A.Errors,
      A.Pax, A.IgnoreZeros, A.ErrorLevel, A.Dereference, A.Debug,
      A.CopyBufSize)
  else
    Result := TTarFile.CreateFileObj(AFileObj, OwnsObj, A.Name, A.HasName,
      AMode, A.Format, A.Encoding, A.Errors, A.Pax, A.IgnoreZeros,
      A.ErrorLevel, A.Dereference, A.Debug, A.CopyBufSize);
end;

{ gzopen() }
function DoGzOpen(const A: TOpenArgs; const AMode: string;
  AFileObj: TTarFileObj): TTarFile;
var
  G: TTarGzipFile;
  Level: Integer;
begin
  if (AMode <> 'r') and (AMode <> 'w') and (AMode <> 'x') then
    raise ETarValueError.Create('mode must be ''r'', ''w'' or ''x''');
  Level := A.CompressLevel;
  if Level = -1 then
    Level := 9;
  try
    { the archive reads and writes through this file }
    G := TTarGzipFile.Create(A.Name, A.HasName, AMode + 'b', Level, AFileObj);
  except
    on E: ETarOSError do
    begin
      if (AFileObj <> nil) and (AMode = 'r') then
        raise EReadError.Create('not a gzip file');
      raise;
    end;
  end;
  try
    Result := DoTarOpen(A, AMode, G, True, False, False);
  { not an archive, or not packed with gzip }
  except
    on E: ETarOSError do
    begin
      G.Close;
      G.Free;
      if AMode = 'r' then
        raise EReadError.Create('not a gzip file');
      raise;
    end;
    on E: Exception do
    begin
      G.Close;
      G.Free;
      raise;
    end;
  end;
  { the packed file belongs to the archive }
  Result.FExtFileObj := False;
  Result.FOwnsFileObj := True;
end;

{ bz2open() }
function DoBz2Open(const A: TOpenArgs; const AMode: string;
  AFileObj: TTarFileObj): TTarFile;
var
  B: TTarBz2File;
  Level: Integer;
begin
  if (AMode <> 'r') and (AMode <> 'w') and (AMode <> 'x') then
    raise ETarValueError.Create('mode must be ''r'', ''w'' or ''x''');
  if not Bz2X.Bz2Available then
    raise ECompressionError.Create('bz2 module is not available');
  Level := A.CompressLevel;
  if Level = -1 then
    Level := 9;
  B := TTarBz2File.Create(A.Name, AFileObj, AMode, Level);
  try
    Result := DoTarOpen(A, AMode, B, True, False, False);
  { with the text of Python for data that is not bzip2 }
  except
    on E: Exception do
    begin
      B.Close;
      B.Free;
      if (AMode = 'r') and ((E is ETarOSError) or (E is ETarEOFError)) then
        raise EReadError.Create('not a bzip2 file');
      raise;
    end;
  end;
  { the packed file belongs to the archive }
  Result.FExtFileObj := False;
  Result.FOwnsFileObj := True;
end;

{ xzopen() }
function DoXzOpen(const A: TOpenArgs; const AMode: string;
  AFileObj: TTarFileObj): TTarFile;
var
  L: TTarLzmaFile;
begin
  if (AMode <> 'r') and (AMode <> 'w') and (AMode <> 'x') then
    raise ETarValueError.Create('mode must be ''r'', ''w'' or ''x''');
  L := TTarLzmaFile.Create(A.Name, AFileObj, AMode, A.Preset);
  try
    Result := DoTarOpen(A, AMode, L, False, True, False);
  except
    on E: ELzmaError do
    begin
      L.Close;
      L.Free;
      if AMode = 'r' then
        raise EReadError.Create('not an lzma file');
      raise;
    end;
    on E: ETarEOFError do
    begin
      L.Close;
      L.Free;
      if AMode = 'r' then
        raise EReadError.Create('not an lzma file');
      raise;
    end;
    on E: Exception do
    begin
      L.Close;
      L.Free;
      raise;
    end;
  end;
  { the packed file belongs to the archive }
  Result.FExtFileObj := False;
  Result.FOwnsFileObj := True;
end;

{ the opener for a kind of compression }
function OpenMeth(const CompType: string; const A: TOpenArgs;
  const AMode: string; AFileObj: TTarFileObj): TTarFile;
begin
  if CompType = 'tar' then
    Result := DoTarOpen(A, AMode, AFileObj, False, False, False)
  else if CompType = 'gz' then
    Result := DoGzOpen(A, AMode, AFileObj)
  else if CompType = 'bz2' then
    Result := DoBz2Open(A, AMode, AFileObj)
  else
    Result := DoXzOpen(A, AMode, AFileObj);
end;

{ open(): finds the right opener from the mode }
class function TTarFile.OpenFileObj(const AName: string; AHasName: Boolean;
  const AMode: string; AFileObj: TTarFileObj; BufSize: Integer;
  AFormat: Integer; const AEncoding: string; const AErrors: string;
  APax: TTarPaxDict; AIgnoreZeros: Integer; AErrorLevel: Integer;
  CompressLevel: Integer; Preset: Integer; ADereference: Integer;
  ADebug: Integer; ACopyBufSize: Int64): TTarFile;
const
  Order: array[0..3] of string = ('gz', 'bz2', 'xz', 'tar');
var
  A: TOpenArgs;
  Msgs, FileMode_, CompType: string;
  I, P: Integer;
  Saved: Int64;
  Stream: TTarStream;
  Level: Integer;
begin
  A.Name := AName;
  A.HasName := AHasName;
  A.Format := AFormat;
  A.Encoding := AEncoding;
  A.Errors := AErrors;
  A.Pax := APax;
  A.IgnoreZeros := AIgnoreZeros;
  A.ErrorLevel := AErrorLevel;
  A.Dereference := ADereference;
  A.Debug := ADebug;
  A.CopyBufSize := ACopyBufSize;
  A.CompressLevel := CompressLevel;
  A.Preset := Preset;
  { no name and no file }
  if ((not AHasName) or (AName = '')) and (AFileObj = nil) then
    raise ETarValueError.Create('nothing to open');
  { no compression given: try each one until it works }
  if (AMode = 'r') or (AMode = 'r:*') then
  begin
    Msgs := '';
    Saved := 0;
    for I := 0 to High(Order) do
    begin
      { to go back before the next try }
      if AFileObj <> nil then
        Saved := AFileObj.Tell;
      try
        Exit(OpenMeth(Order[I], A, 'r', AFileObj));
      except
        on E: EReadError do
        begin
          { collect what went wrong each time }
          if Msgs <> '' then
            Msgs := Msgs + #10;
          Msgs := Msgs + '- method ' + Order[I] + ': ' + TarFileExcRepr(E);
          if AFileObj <> nil then
            AFileObj.Seek(Saved);
        end;
        on E: ECompressionError do
        begin
          if Msgs <> '' then
            Msgs := Msgs + #10;
          Msgs := Msgs + '- method ' + Order[I] + ': ' + TarFileExcRepr(E);
          if AFileObj <> nil then
            AFileObj.Seek(Saved);
        end;
      end;
    end;
    raise EReadError.Create('file could not be opened successfully:'#10 +
      Msgs);
  end;
  { a colon: the compression is given }
  P := Pos(':', AMode);
  if P > 0 then
  begin
    FileMode_ := Copy(AMode, 1, P - 1);
    CompType := Copy(AMode, P + 1, MaxInt);
    if FileMode_ = '' then
      FileMode_ := 'r';
    if CompType = '' then
      CompType := 'tar';
    if (CompType <> 'tar') and (CompType <> 'gz') and (CompType <> 'bz2') and
      (CompType <> 'xz') then
      raise ECompressionError.Create('unknown compression type ' +
        TarPyStrRepr(CompType));
    Exit(OpenMeth(CompType, A, FileMode_, AFileObj));
  end;
  { a bar: the archive is a stream that cannot go back }
  P := Pos('|', AMode);
  if P > 0 then
  begin
    FileMode_ := Copy(AMode, 1, P - 1);
    CompType := Copy(AMode, P + 1, MaxInt);
    if FileMode_ = '' then
      FileMode_ := 'r';
    if CompType = '' then
      CompType := 'tar';
    if (FileMode_ <> 'r') and (FileMode_ <> 'w') then
      raise ETarValueError.Create('mode must be ''r'' or ''w''');
    Level := CompressLevel;
    if Level = -1 then
      Level := 9;
    Stream := TTarStream.Create(AName, FileMode_, CompType, AFileObj,
      BufSize, Level);
    try
      { the stream has used the level already }
      A.CompressLevel := -1;
      Result := DoTarOpen(A, FileMode_, Stream, False, False, False);
    except
      Stream.Close;
      Stream.Free;
      raise;
    end;
    Result.FExtFileObj := False;
    Result.FOwnsFileObj := True;
    Exit;
  end;
  { only a letter: no compression }
  if (AMode = 'a') or (AMode = 'w') or (AMode = 'x') then
    Exit(DoTarOpen(A, AMode, AFileObj, False, False, False));
  raise ETarValueError.Create('undiscernible mode');
end;

class function TTarFile.Open(const AName: string; const AMode: string;
  AStream: TStream; BufSize: Integer; AFormat: Integer;
  const AEncoding: string; const AErrors: string; APax: TTarPaxDict;
  AIgnoreZeros: Integer; AErrorLevel: Integer; CompressLevel: Integer;
  Preset: Integer; ADereference: Integer; ADebug: Integer;
  ACopyBufSize: Int64): TTarFile;
var
  W: TTarFileObj;
  WasOwned: Boolean;
begin
  W := nil;
  { a file stream can tell its name }
  if AStream <> nil then
  begin
    if AStream is TFileStream then
      W := TTarStreamFile.Create(AStream, False,
        TFileStream(AStream).FileName, True)
    else
      W := TTarStreamFile.Create(AStream, False);
  end;
  try
    Result := OpenFileObj(AName, AName <> '', AMode, W, BufSize, AFormat,
      AEncoding, AErrors, APax, AIgnoreZeros, AErrorLevel, CompressLevel,
      Preset, ADereference, ADebug, ACopyBufSize);
  except
    W.Free;
    raise;
  end;
  { the archive must free the object around the stream }
  if W <> nil then
  begin
    WasOwned := Result.FOwnsFileObj and (Result.FileObj = W);
    if not WasOwned then
      Result.AddOwnedObj(W);
  end;
end;

{ Legacy subset constructors: TarFile.open(name or fileobj, mode). }
procedure TTarFile.TakeOver(Src: TTarFile);
var
  I: Integer;
begin
  FExtFileObj := Src.FExtFileObj;
  FOwnsFileObj := Src.FOwnsFileObj;
  for I := 0 to High(Src.FExtraObjs) do
    AddOwnedObj(Src.FExtraObjs[I]);
  Src.FExtraObjs := nil;
  FMembers := Src.FMembers;
  Src.FMembers := nil;
  FOwned := Src.FOwned;
  Src.FOwned := nil;
  FLoaded := Src.FLoaded;
  FFirstMember := Src.FFirstMember;
  FHasFirstMember := Src.FHasFirstMember;
  FInodeKeys := Src.FInodeKeys;
  FInodeNames := Src.FInodeNames;
  Name := Src.Name;
  HasName := Src.HasName;
  Mode := Src.Mode;
  FileObj := Src.FileObj;
  Src.FileObj := nil;
  Src.FOwnsFileObj := False;
  Format := Src.Format;
  Encoding := Src.Encoding;
  Errors := Src.Errors;
  PaxHeaders := Src.PaxHeaders;
  Src.PaxHeaders := nil;
  Debug := Src.Debug;
  Dereference := Src.Dereference;
  IgnoreZeros := Src.IgnoreZeros;
  ErrorLevel := Src.ErrorLevel;
  CopyBufSize := Src.CopyBufSize;
  FClosed := Src.FClosed;
  Offset := Src.Offset;
  ExtractionFilter := Src.ExtractionFilter;
  Src.Free;
end;

{ the short forms of open() }
constructor TTarFile.CreateFromFile(const Filename: string;
  const AMode: string; AFormat: Integer);
begin
  inherited Create;
  TakeOver(OpenFileObj(Filename, True, AMode, nil, RECORDSIZE, AFormat));
end;

constructor TTarFile.CreateFromStream(AStream: TStream; const AMode: string;
  AFormat: Integer);
var
  W: TTarStreamFile;
begin
  inherited Create;
  W := TTarStreamFile.Create(AStream, False);
  AddOwnedObj(W);
  TakeOver(OpenFileObj('', False, AMode, W, RECORDSIZE, AFormat));
end;

{ an archive in memory; the copy belongs to this object }
constructor TTarFile.CreateFromBytes(const Data: TByteArray);
var
  MS: TMemoryStream;
begin
  MS := TMemoryStream.Create;
  if Length(Data) > 0 then
    MS.WriteBuffer(Data[0], Length(Data));
  MS.Position := 0;
  FLegacyStream := MS;
  CreateFromStream(MS, 'r:');
end;

{ write the end of the archive and close the file }
procedure TTarFile.Close;
var
  R: Int64;
begin
  if FClosed then
    Exit;
  FClosed := True;
  try
    if (Mode = 'a') or (Mode = 'w') or (Mode = 'x') then
    begin
      { two empty blocks are the end mark }
      FileObj.Write(RepeatChar(#0, BLOCKSIZE * 2));
      Inc(Offset, BLOCKSIZE * 2);
      { fill up to a whole record, as tapes needed it }
      R := Offset mod RECORDSIZE;
      if R > 0 then
        FileObj.Write(RepeatChar(#0, RECORDSIZE - R));
    end;
  finally
    if not FExtFileObj then
      FileObj.Close;
  end;
end;

{ close without writing the end mark, after an error }
procedure TTarFile.Abandon;
begin
  if not FExtFileObj then
    FileObj.Close;
  FClosed := True;
end;

function TTarFile.GetClosed: Boolean;
begin
  Result := FClosed;
end;

{ is the archive open, and in one of these modes? }
procedure TTarFile.Check(const AMode: string);
begin
  if FClosed then
    raise ETarOSError.Create('TarFile is closed');
  if (AMode <> '') and (Pos(Mode, AMode) = 0) then
    raise ETarOSError.Create('bad operation for mode ' + TarPyStrRepr(Mode));
end;

{ getmember(); the last one with this name counts }
function TTarFile.GetMember(const AName: string): TTarInfo;
begin
  Result := GetMemberFrom(RStripChars(AName, '/'), nil, False);
  if Result = nil then
    raise ETarKeyError.Create('filename ' + TarPyStrRepr(AName) +
      ' not found');
end;

{ getmembers(): reads the archive to its end first }
function TTarFile.GetMembers: TTarInfoArray;
var
  I: Integer;
begin
  Check;
  if not FLoaded then
    Load;
  Result := nil;
  SetLength(Result, FMembers.Count);
  for I := 0 to FMembers.Count - 1 do
    Result[I] := TTarInfo(FMembers[I]);
end;

procedure TTarFile.GetMembers(out Members: TTarInfoArray);
begin
  Members := GetMembers;
end;

{ getnames() }
function TTarFile.GetNames: TStringArray;
var
  M: TTarInfoArray;
  I: Integer;
begin
  M := GetMembers;
  Result := nil;
  SetLength(Result, Length(M));
  for I := 0 to High(M) do
    Result[I] := M[I].Name;
end;

procedure TTarFile.GetNames(out Names: TStringArray);
begin
  Names := GetNames;
end;

{ only those read so far }
function TTarFile.GetMembersCount: Integer;
begin
  Result := FMembers.Count;
end;

function TTarFile.GetMemberAt(I: Integer): TTarInfo;
begin
  Result := TTarInfo(FMembers[I]);
end;

{ ---- gettarinfo / add / addfile ---- }

{ gettarinfo(): a header with the data of a file on disk; nil for a socket }
function TTarFile.GetTarInfo(const AName: string; const ArcName: string;
  HasArcName: Boolean): TTarInfo;
var
  Arc, LinkName_, T, InodeKey: string;
  SP: TStringPair;
  I: Integer;
  {$IFDEF UNIX}
  St: BaseUnix.Stat;
  R: LongInt;
  Nm: string;
  Id: Int64;
  {$ENDIF}
  Info: TTarInfo;
  StMode: LongWord;
  StSize, StMtimeSec, StMtimeNsec, StUid, StGid: Int64;
  StIno, StDev, StNlink, StRdev: QWord;
begin
  Check('awx');
  if HasArcName then
    Arc := ArcName
  else
    Arc := AName;
  { no drive, only slashes, and none at the start }
  SP := HostPath.SplitDrive(Arc);
  Arc := SP.Tail;
  Arc := StringReplace(Arc, HostPath.Sep, '/', [rfReplaceAll]);
  Arc := LStripChars(Arc, '/');
  {$IFDEF UNIX}
  { the link itself, or the file that it points to }
  if not Dereference then
    R := fpLstat(AName, St)
  else
    R := fpStat(AName, St);
  if R <> 0 then
    raise OsErr(fpGetErrno, AName);
  StMode := St.st_mode;
  StSize := St.st_size;
  StMtimeSec := St.st_mtime;
  StMtimeNsec := St.st_mtime_nsec;
  StUid := St.st_uid;
  StGid := St.st_gid;
  StIno := St.st_ino;
  StDev := St.st_dev;
  StNlink := St.st_nlink;
  StRdev := St.st_rdev;
  {$ELSE}
  if DirectoryExists(AName) then
  begin
    { Windows has no mode, so make one: a directory with 777, or a file with
      666 }
    StMode := $41FF;
    StSize := 0;
  end
  else if FileExists(AName) then
  begin
    StMode := $81B6;
    with TFileStream.Create(AName, fmOpenRead or fmShareDenyNone) do
    try
      StSize := Size;
    finally
      Free;
    end;
  end
  else
    raise OsErr(2, AName);
  StMtimeSec := 0;
  if FileAge(AName) <> -1 then
    StMtimeSec := Trunc((FileDateToDateTime(FileAge(AName)) -
      EncodeDate(1970, 1, 1)) * 86400.0);
  StMtimeNsec := 0;
  StUid := 0;
  StGid := 0;
  StIno := 0;
  StDev := 0;
  StNlink := 1;
  StRdev := 0;
  {$ENDIF}
  LinkName_ := '';
  { a normal file; the same inode was added before when it has a second name }
  if (StMode and $F000) = $8000 then
  begin
    InodeKey := IntToStr(StIno) + ':' + IntToStr(StDev);
    I := -1;
    if StIno <> 0 then
    begin
      { the newest entry for this file }
      I := High(FInodeKeys);
      while (I >= 0) and (FInodeKeys[I] <> InodeKey) do
        Dec(I);
    end;
    if (not Dereference) and (StNlink > 1) and (I >= 0) and
      (Arc <> FInodeNames[I]) then
    begin
      { only a link to the first name }
      T := LNKTYPE;
      LinkName_ := FInodeNames[I];
    end
    else
    begin
      T := REGTYPE;
      { remember the name for the next one }
      if StIno <> 0 then
      begin
        if I >= 0 then
          FInodeNames[I] := Arc
        else
        begin
          SetLength(FInodeKeys, Length(FInodeKeys) + 1);
          SetLength(FInodeNames, Length(FInodeNames) + 1);
          FInodeKeys[High(FInodeKeys)] := InodeKey;
          FInodeNames[High(FInodeNames)] := Arc;
        end;
      end;
    end;
  end
  else if (StMode and $F000) = $4000 then
    T := DIRTYPE
  else if (StMode and $F000) = $1000 then
    T := FIFOTYPE
  else if (StMode and $F000) = $A000 then
  begin
    T := SYMTYPE;
    {$IFDEF UNIX}
    LinkName_ := ReadLinkStr(AName);
    {$ENDIF}
  end
  else if (StMode and $F000) = $2000 then
    T := CHRTYPE
  else if (StMode and $F000) = $6000 then
    T := BLKTYPE
  else
    { a socket cannot be stored }
    Exit(nil);
  Info := TTarInfo.Create('');
  Info.TarFile := Self;  { Not needed }
  Info.Name := Arc;
  Info.Mode := StMode;
  Info.Uid := StUid;
  Info.Gid := StGid;
  if T = REGTYPE then
    Info.Size := StSize
  else
    Info.Size := 0;
  { with the fraction of a second, if there is one }
  if StMtimeNsec = 0 then
    Info.MtimeNum := TarNumFloat(StMtimeSec)
  else
    Info.MtimeNum := TarNumFloat(StMtimeSec + StMtimeNsec / 1e9);
  Info.TypeFlag := T;
  Info.LinkName := LinkName_;
  {$IFDEF UNIX}
  { the names of the owner and the group }
  if LookupDb('/etc/passwd', True, Info.Uid, '', Nm, Id) then
    Info.Uname := Nm;
  if LookupDb('/etc/group', True, Info.Gid, '', Nm, Id) then
    Info.Gname := Nm;
  if (T = CHRTYPE) or (T = BLKTYPE) then
  begin
    { glibc major()/minor() }
    Info.DevMajor := ((StRdev shr 8) and $FFF) or
      ((StRdev shr 32) and not QWord($FFF));
    Info.DevMinor := (StRdev and $FF) or ((StRdev shr 12) and not QWord($FF));
  end;
  {$ENDIF}
  Result := Keep(Info);
end;

{ addfile(): the header and then the data }
procedure TTarFile.AddFile(Info: TTarInfo; Src: TTarFileObj);
var
  Copy_: TTarInfo;
  Buf: string;
  Blocks, Remainder: Int64;
begin
  Check('awx');
  { a copy, since the caller may change the member later }
  Copy_ := Info.Clone;
  try
    Buf := Copy_.ToBuf(Format, Encoding, Errors);
    FileObj.Write(Buf);
    Inc(Offset, Length(Buf));
    if Src <> nil then
    begin
      CopyFileObj(Src, FileObj, Copy_.Size, True, ekOSError, CopyBufSize);
      { fill the last block with zeros }
      Blocks := Copy_.Size div BLOCKSIZE;
      Remainder := Copy_.Size mod BLOCKSIZE;
      if Remainder > 0 then
      begin
        FileObj.Write(RepeatChar(#0, BLOCKSIZE - Remainder));
        Inc(Blocks);
      end;
      Inc(Offset, Blocks * BLOCKSIZE);
    end;
  except
    Copy_.Free;
    raise;
  end;
  FMembers.Add(Keep(Copy_));
end;

{ the same for a stream }
procedure TTarFile.AddFile(Info: TTarInfo; Src: TStream);
var
  W: TTarStreamFile;
begin
  if Src = nil then
  begin
    AddFile(Info, TTarFileObj(nil));
    Exit;
  end;
  W := TTarStreamFile.Create(Src, False);
  try
    AddFile(Info, TTarFileObj(W));
  finally
    W.Free;
  end;
end;

{ the same for a text in memory }
procedure TTarFile.AddFileData(Info: TTarInfo; const Data: string);
var
  W: TTarStrFile;
begin
  W := TTarStrFile.Create(Data);
  try
    AddFile(Info, TTarFileObj(W));
  finally
    W.Free;
  end;
end;

{ insertion sort by bytes; a directory is mostly small }
procedure SortStrings(var A: TStringArray);
var
  I, J: Integer;
  T: string;
begin
  for I := 1 to High(A) do
  begin
    T := A[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(A[J], T) > 0) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := T;
  end;
end;

{ os.listdir (dangling symlinks included) }
function ListDir(const P: string): TStringArray;
{$IFDEF UNIX}
var
  D: pDir;
  E: pDirent;
  N: string;
begin
  Result := nil;
  D := fpOpenDir(P);
  if D = nil then
    raise OsErr(fpgeterrno, P);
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
{$ELSE}
var
  SR: TSearchRec;
begin
  Result := nil;
  if FindFirst(IncludeTrailingPathDelimiter(P) + '*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := SR.Name;
      end;
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
end;
{$ENDIF}

{ add(): a file, or a directory with all in it }
procedure TTarFile.Add(const AName: string; const ArcName: string;
  HasArcName: Boolean; Recursive: Boolean; Filter: TTarAddFilterFunc);
var
  Arc: string;
  Info, Filtered: TTarInfo;
  F: TTarStreamFile;
  Entries: TStringArray;
  I: Integer;
begin
  Check('awx');
  if HasArcName then
    Arc := ArcName
  else
    Arc := AName;
  { the archive cannot hold itself }
  if HasName and (HostPath.AbsPath(AName) = Name) then
  begin
    Dbg(2, 'tarfile: Skipped ' + TarPyStrRepr(AName));
    Exit;
  end;
  Dbg(1, AName);
  Info := GetTarInfo(AName, Arc, True);
  if Info = nil then
  begin
    Dbg(1, 'tarfile: Unsupported type ' + TarPyStrRepr(AName));
    Exit;
  end;
  { the filter may change the member or leave it out with nil }
  if Assigned(Filter) then
  begin
    Filtered := Filter(Info);
    if Filtered = nil then
    begin
      Dbg(2, 'tarfile: Excluded ' + TarPyStrRepr(AName));
      Exit;
    end;
    Info := Keep(Filtered);
  end;
  if Info.IsReg then
  begin
    F := TTarStreamFile.CreateOpen(AName, 'rb');
    try
      AddFile(Info, TTarFileObj(F));
    finally
      F.Free;
    end;
  end
  else if Info.IsDir then
  begin
    AddFile(Info, TTarFileObj(nil));
    { the entries in a fixed order }
    if Recursive then
    begin
      Entries := ListDir(AName);
      SortStrings(Entries);
      for I := 0 to High(Entries) do
        Add(HostPath.Join([AName, Entries[I]]),
          HostPath.Join([Arc, Entries[I]]), True, Recursive, Filter);
    end;
  end
  else
    AddFile(Info, TTarFileObj(nil));
end;

{ a member with this data }
procedure TTarFile.AddBytes(const Info: TTarInfo; const Data: TByteArray);
begin
  Info.Size := Length(Data);
  AddFileData(Info, BytesToStr(Data));
end;

{ a short form with the path and another name }
procedure TTarFile.AddFile(const RealPath: string; const ArcName: string);
begin
  if ArcName = '' then
    Add(RealPath)
  else
    Add(RealPath, ArcName, True);
end;

{ ---- list ---- }

{ list(), as text }
procedure TTarFile.ListTo(Verbose: Boolean; var Acc: string);
var
  St: TTarIterState;
  Info: TTarInfo;
  S: string;
  Tm: {$IFDEF UNIX}TTarLibcTm{$ELSE}TStructTime{$ENDIF};
  T: Int64;

  { one column; letters that have no form are shown as numbers }
  procedure SafePrint(const X: string);
  begin
    Acc := Acc + BytesToStr(CodecEncodeText(X, 'utf-8',
      'backslashreplace')) + ' ';
  end;

begin
  Check;
  IterInit(St);
  while True do
  begin
    Info := IterNext(St);
    if Info = nil then
      Break;
    if Verbose then
    begin
      if not Info.HasMode then
        SafePrint('??????????')
      else
        SafePrint(StatFileMode(Integer(Info.Mode)));
      { the name of the owner, or else the number }
      if Info.HasUname and (Info.Uname <> '') then
        S := Info.Uname
      else if Info.HasUid then
        S := IntToStr(Info.Uid)
      else
        S := 'None';
      S := S + '/';
      if Info.HasGname and (Info.Gname <> '') then
        S := S + Info.Gname
      else if Info.HasGid then
        S := S + IntToStr(Info.Gid)
      else
        S := S + 'None';
      SafePrint(S);
      { a device has two numbers in place of a size }
      if Info.IsChr or Info.IsBlk then
        SafePrint(SysUtils.Format('%10s', [IntToStr(Info.DevMajor) + ',' +
          IntToStr(Info.DevMinor)]))
      else
        SafePrint(SysUtils.Format('%10d', [Info.Size]));
      if Info.MtimeNum.Kind = tnNone then
        SafePrint('????-??-?? ??:??:??')
      else
      begin
        if Info.MtimeNum.Kind = tnInt then
          T := Info.MtimeNum.I
        else
          T := Floor64(Info.MtimeNum.F);
        {$IFDEF UNIX}
        FillChar(Tm, SizeOf(Tm), 0);
        c_localtime_r(@T, @Tm);
        SafePrint(SysUtils.Format('%d-%.2d-%.2d %.2d:%.2d:%.2d',
          [Tm.tm_year + 1900, Tm.tm_mon + 1, Tm.tm_mday, Tm.tm_hour,
          Tm.tm_min, Tm.tm_sec]));
        {$ELSE}
        Tm := TimeX.LocalTime(T);
        SafePrint(SysUtils.Format('%d-%.2d-%.2d %.2d:%.2d:%.2d',
          [Tm.TmYear, Tm.TmMon, Tm.TmMday, Tm.TmHour, Tm.TmMin,
          Tm.TmSec]));
        {$ENDIF}
      end;
    end;
    { a directory is shown with a slash }
    if Info.IsDir then
      SafePrint(Info.Name + '/')
    else
      SafePrint(Info.Name);
    if Verbose then
    begin
      if Info.IsSym then
        SafePrint('-> ' + Info.LinkName);
      if Info.IsLnk then
        SafePrint('link to ' + Info.LinkName);
    end;
    Acc := Acc + #10;
  end;
end;

{ print() writes '\n', which a text-mode stdout turns into the host's
  line ending }
procedure TTarFile.List(Verbose: Boolean);
var
  Acc: string;
begin
  Acc := '';
  try
    ListTo(Verbose, Acc);
  finally
    System.Write(StringReplace(Acc, #10, LineEnding, [rfReplaceAll]));
  end;
end;

{ ---- iteration (TarFile.__iter__) ---- }

{ start a walk over the members; it reads only as far as needed }
procedure TTarFile.IterInit(out St: TTarIterState);
begin
  St.Phase := 0;
  St.Index := 0;
end;

function TTarFile.IterNext(var St: TTarIterState): TTarInfo;
begin
  Result := nil;
  case St.Phase of
    0:
      begin
        { all are read: walk over the list }
        if FLoaded then
        begin
          St.Phase := 1;
          St.Index := 0;
          Exit(IterNext(St));
        end;
        St.Index := 0;
        St.Phase := 2;
        { the constructor has read one already }
        if FFirstMember <> nil then
        begin
          Result := Next;
          Inc(St.Index);
          Exit;
        end;
        Exit(IterNext(St));
      end;
    { only the list }
    1:
      begin
        if St.Index < FMembers.Count then
        begin
          Result := TTarInfo(FMembers[St.Index]);
          Inc(St.Index);
        end
        else
          St.Phase := 3;
      end;
    { the list as far as it goes, then the file }
    2:
      begin
        if St.Index < FMembers.Count then
          Result := TTarInfo(FMembers[St.Index])
        else if not FLoaded then
        begin
          Result := Next;
          if Result = nil then
          begin
            FLoaded := True;
            St.Phase := 3;
            Exit(nil);
          end;
        end
        else
        begin
          St.Phase := 3;
          Exit(nil);
        end;
        Inc(St.Index);
      end;
  else
    Result := nil;
  end;
end;

{ ---- extraction ---- }

{ the filter to use: a function, a name, or the choice of the archive }
function TTarFile.GetFilterFunction(const FilterName: string;
  Filter: TTarFilterFunc): TTarFilterFunc;
begin
  if Assigned(Filter) then
    Exit(Filter);
  if FilterName = '' then
  begin
    if Assigned(ExtractionFilter) then
      Exit(ExtractionFilter);
    Warnings.Warn('Python 3.14 will, by default, filter extracted tar ' +
      'archives and reject files or modify their metadata. ' +
      'Use the filter argument to control this behavior.',
      Warnings.EDeprecationWarning);
    { the default of Python 3.12 }
    Exit(@FullyTrustedFilter);
  end;
  if FilterName = 'fully_trusted' then
    Result := @FullyTrustedFilter
  else if FilterName = 'tar' then
    Result := @TarFilter
  else if FilterName = 'data' then
    Result := @DataFilter
  else
    raise ETarValueError.Create('filter ' + TarPyStrRepr(FilterName) +
      ' not found');
end;

{ only a warning, unless errorlevel is 2 }
procedure TTarFile.HandleNonFatalError(E: Exception);
begin
  if ErrorLevel > 1 then
    raise E;
  Dbg(1, 'tarfile: ' + E.Message);
end;

{ an error, unless errorlevel is 0 }
procedure TTarFile.HandleFatalError(E: Exception);
var
  O: ETarOSError;
begin
  if ErrorLevel > 0 then
    raise E;
  if E is ETarOSError then
  begin
    O := ETarOSError(E);
    if not O.HasFilename then
    begin
      if O.StrError <> '' then
        Dbg(1, 'tarfile: ' + O.StrError)
      else
        Dbg(1, 'tarfile: None');
    end
    else
      Dbg(1, 'tarfile: ' + O.StrError + ' ' + TarPyStrRepr(O.Filename));
  end
  else
    Dbg(1, 'tarfile: ' + TarExcName(E) + ' ' + E.Message);
  E.Free;
end;

{ the errors that a filter may raise }
function IsFilterError(E: Exception): Boolean;
begin
  Result := (E is EFilterError) or (E is ETarOSError) or
    (E is EExtractError);
end;

{ the member as the filter returns it; nil when it is left out }
function TTarFile.GetExtractTarInfo(Member: TTarInfo;
  FilterFunction: TTarFilterFunc; const APath: string;
  out Unfiltered: TTarInfo): TTarInfo;
var
  Filtered, C: TTarInfo;
begin
  Unfiltered := Member;
  Filtered := nil;
  try
    Filtered := FilterFunction(Unfiltered, APath);
    Keep2(Filtered, Unfiltered);
  except
    on E: Exception do
    begin
      { which kind it is decides, together with errorlevel, whether it stops
        the work }
      if (E is ETarOSError) or (E is EFilterError) then
        HandleFatalError(TObject(AcquireExceptionObject) as Exception)
      else if E is EExtractError then
        HandleNonFatalError(TObject(AcquireExceptionObject) as Exception)
      else
        raise;
    end;
  end;
  if Filtered = nil then
  begin
    Dbg(2, 'tarfile: Excluded ' + TarPyStrRepr(Unfiltered.Name));
    Unfiltered := nil;
    Exit(nil);
  end;
  { the place of the other file of a hard link }
  if Filtered.IsLnk then
  begin
    C := Keep(Filtered.Clone);
    C.LinkTarget := HostPath.Join([APath, C.LinkName]);
    C.HasLinkTarget := True;
    Filtered := C;
  end;
  Result := Filtered;
end;

{ a new object from the filter is freed with the archive }
procedure TTarFile.Keep2(Filtered, Unfiltered: TTarInfo);
begin
  if (Filtered <> nil) and (Filtered <> Unfiltered) and
    (FMembers.IndexOf(Filtered) < 0) then
    Keep(Filtered);
end;

{ write one member and handle its errors }
procedure TTarFile.ExtractOne(Info: TTarInfo; const APath: string;
  SetAttrs, NumericOwner: Boolean; FilterFunction: TTarFilterFunc);
begin
  Check('r');
  try
    ExtractMember(Info, HostPath.Join([APath, Info.Name]), SetAttrs,
      NumericOwner, FilterFunction, APath, True);
  except
    on E: Exception do
    begin
      if E is ETarOSError then
        HandleFatalError(TObject(AcquireExceptionObject) as Exception)
      else if E is EExtractError then
        HandleNonFatalError(TObject(AcquireExceptionObject) as Exception)
      else
        raise;
    end;
  end;
end;

{ extractall() with a list, and for the whole archive }
procedure TTarFile.ExtractAllMembers(const APath: string;
  const Members: array of TTarInfo; NumericOwner: Boolean;
  const FilterName: string; Filter: TTarFilterFunc);
begin
  DoExtractAll(APath, True, Members, NumericOwner, FilterName, Filter);
end;

procedure TTarFile.ExtractAll(const APath: string; NumericOwner: Boolean;
  const FilterName: string; Filter: TTarFilterFunc);
begin
  DoExtractAll(APath, False, [], NumericOwner, FilterName, Filter);
end;

procedure TTarFile.DoExtractAll(const APath: string; HasMembers: Boolean;
  const Members: array of TTarInfo; NumericOwner: Boolean;
  const FilterName: string; Filter: TTarFilterFunc);
var
  Directories: array of TTarInfo;
  FF: TTarFilterFunc;
  Member, Info, Unfiltered, T: TTarInfo;
  St: TTarIterState;
  I, J, K: Integer;
  DirPath: string;
  {$IFDEF UNIX}
  LSt: BaseUnix.Stat;
  {$ENDIF}
  Skip: Boolean;
begin
  Directories := nil;
  FF := GetFilterFunction(FilterName, Filter);
  K := 0;
  if not HasMembers then
    IterInit(St);
  while True do
  begin
    { from the list, or from the file }
    if HasMembers then
    begin
      if K > High(Members) then
        Break;
      Member := Members[K];
      Inc(K);
    end
    else
    begin
      Member := IterNext(St);
      if Member = nil then
        Break;
    end;
    Info := GetExtractTarInfo(Member, FF, APath, Unfiltered);
    if Info = nil then
      Continue;
    { a directory gets its rights at the end: it could be read-only }
    if Info.IsDir then
    begin
      SetLength(Directories, Length(Directories) + 1);
      Directories[High(Directories)] := Unfiltered;
    end;
    ExtractOne(Info, APath, not Info.IsDir, NumericOwner, FF);
  end;
  { directories.sort(key=lambda a: a.name, reverse=True) (stable) }
  for I := 1 to High(Directories) do
  begin
    T := Directories[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(Directories[J].Name, T.Name) < 0) do
    begin
      Directories[J + 1] := Directories[J];
      Dec(J);
    end;
    Directories[J + 1] := T;
  end;
  { the deepest directories first; writing into one changes its time }
  for I := 0 to High(Directories) do
  begin
    Unfiltered := Directories[I];
    try
      Skip := False;
      Info := nil;
      try
        Info := FF(Unfiltered, APath);
        Keep2(Info, Unfiltered);
      except
        on E: Exception do
        begin
          { the filter refuses it now }
          if IsFilterError(E) then
          begin
            LogNoDirectoryFixup(Unfiltered, TarFileExcRepr(E));
            Skip := True;
          end
          else
            raise;
        end;
      end;
      if Skip then
        Continue;
      { left out by the filter }
      if Info = nil then
      begin
        LogNoDirectoryFixup(Unfiltered, 'excluded by filter');
        Continue;
      end;
      DirPath := HostPath.Join([APath, Info.Name]);
      {$IFDEF UNIX}
      if fpLstat(DirPath, LSt) <> 0 then
      begin
        if fpGetErrno = ESysENOENT then
        begin
          LogNoDirectoryFixup(Info, 'missing');
          Continue;
        end;
        raise OsErr(fpGetErrno, DirPath);
      end;
      if not fpS_ISDIR(LSt.st_mode) then
      begin
        LogNoDirectoryFixup(Info, 'not a directory');
        Continue;
      end;
      {$ELSE}
      if not PathExists(DirPath) then
      begin
        LogNoDirectoryFixup(Info, 'missing');
        Continue;
      end;
      if not DirectoryExists(DirPath) then
      begin
        LogNoDirectoryFixup(Info, 'not a directory');
        Continue;
      end;
      {$ENDIF}
      { now the owner, the time and the rights }
      Chown(Info, DirPath, NumericOwner);
      Utime(Info, DirPath);
      Chmod(Info, DirPath);
    except
      on E: EExtractError do
        HandleNonFatalError(TObject(AcquireExceptionObject) as Exception);
    end;
  end;
end;

{ a note that a directory keeps its rights }
procedure TTarFile.LogNoDirectoryFixup(Member: TTarInfo;
  const Reason: string);
begin
  Dbg(2, 'tarfile: Not fixing up directory ' + TarPyStrRepr(Member.Name) +
    ' (' + Reason + ')');
end;

{ extract() by name, and by member }
procedure TTarFile.Extract(const MemberName: string; const APath: string;
  SetAttrs: Boolean; NumericOwner: Boolean; const FilterName: string;
  Filter: TTarFilterFunc);
var
  FF: TTarFilterFunc;
  M: TTarInfo;
begin
  FF := GetFilterFunction(FilterName, Filter);
  M := GetMember(MemberName);
  DoExtract(M, APath, SetAttrs, NumericOwner, FF);
end;

procedure TTarFile.Extract(Member: TTarInfo; const APath: string;
  SetAttrs: Boolean; NumericOwner: Boolean; const FilterName: string;
  Filter: TTarFilterFunc);
begin
  DoExtract(Member, APath, SetAttrs, NumericOwner,
    GetFilterFunction(FilterName, Filter));
end;

procedure TTarFile.DoExtract(Member: TTarInfo; const APath: string;
  SetAttrs, NumericOwner: Boolean; FF: TTarFilterFunc);
var
  Info, Unfiltered: TTarInfo;
begin
  Info := GetExtractTarInfo(Member, FF, APath, Unfiltered);
  if Info <> nil then
    ExtractOne(Info, APath, SetAttrs, NumericOwner, nil);
end;

{ extractfile() by name, and by member; nil for a directory or a device }
function TTarFile.ExtractFile(const MemberName: string): TTarExFile;
begin
  Check('r');
  Result := ExtractFile(GetMember(MemberName));
end;

function TTarFile.ExtractFile(Member: TTarInfo): TTarExFile;
begin
  Check('r');
  { also for a type that is not known }
  if Member.IsReg or not IsSupportedType(Member.TypeFlag) then
    Result := TTarExFile.Create(Self, Member)
  else if Member.IsLnk or Member.IsSym then
  begin
    { a stream cannot go back to the other file }
    if FileObj is TTarStream then
      raise EStreamError.Create('cannot extract (sym)link as file object');
    Result := ExtractFile(FindLinkTarget(Member));
  end
  else
    Result := nil;
end;

{ _extract_member(): write a member to this path }
procedure TTarFile.ExtractMember(Info: TTarInfo; TargetPath: string;
  SetAttrs: Boolean; NumericOwner: Boolean; FilterFunction: TTarFilterFunc;
  const ExtractionRoot: string; HasRoot: Boolean);
var
  UpperDirs: string;
begin
  TargetPath := RStripChars(TargetPath, '/');
  TargetPath := StringReplace(TargetPath, '/', HostPath.Sep, [rfReplaceAll]);
  { make the directories above }
  UpperDirs := HostPath.DirName(TargetPath);
  if (UpperDirs <> '') and not PathExists(UpperDirs) then
    OsMakeDirs(UpperDirs);
  if Info.IsLnk or Info.IsSym then
    Dbg(1, Info.Name + ' -> ' + Info.LinkName)
  else
    Dbg(1, Info.Name);
  { one routine for each kind }
  if Info.IsReg then
    MakeFile(Info, TargetPath)
  else if Info.IsDir then
    MakeDir(Info, TargetPath)
  else if Info.IsFifo then
    MakeFifo(Info, TargetPath)
  else if Info.IsChr or Info.IsBlk then
    MakeDev(Info, TargetPath)
  else if Info.IsLnk or Info.IsSym then
    MakeLinkWithFilter(Info, TargetPath, FilterFunction, ExtractionRoot,
      HasRoot)
  else if not IsSupportedType(Info.TypeFlag) then
    MakeUnknown(Info, TargetPath)
  else
    MakeFile(Info, TargetPath);
  { a link has no rights and no time of its own here }
  if SetAttrs then
  begin
    Chown(Info, TargetPath, NumericOwner);
    if not Info.IsSym then
    begin
      Chmod(Info, TargetPath);
      Utime(Info, TargetPath);
    end;
  end;
end;

{ the real rights come later; until then only the owner may use it }
procedure TTarFile.MakeDir(Info: TTarInfo; const TargetPath: string);
begin
  try
    if not Info.HasMode then
      OsMkdir(TargetPath, $1FF)
    else
      OsMkdir(TargetPath, $1C0);
  except
    { a directory that is there already is fine }
    on E: ETarFileExistsError do
      if not PathIsDir(TargetPath) then
        raise;
  end;
end;

{ a file with the data of the member }
procedure TTarFile.MakeFile(Info: TTarInfo; const TargetPath: string);
var
  Target: TTarStreamFile;
  I: Integer;
  {$IFDEF UNIX}
  St: BaseUnix.Stat;
  {$ENDIF}
begin
  FileObj.Seek(Info.OffsetData);
  {$IFDEF UNIX}
  { a directory cannot be opened for writing }
  if (fpStat(TargetPath, St) = 0) and fpS_ISDIR(St.st_mode) then
    raise OsErr(21, TargetPath);
  {$ENDIF}
  Target := TTarStreamFile.CreateOpen(TargetPath, 'wb');
  try
    { only the real parts; the gaps become holes }
    if Info.HasSparse then
    begin
      for I := 0 to High(Info.Sparse) do
      begin
        Target.Seek(Info.Sparse[I].Offset);
        CopyFileObj(FileObj, Target, Info.Sparse[I].Size, True, ekReadError,
          CopyBufSize);
      end;
      Target.Seek(Info.Size);
      { a hole at the end needs the right size }
      Target.Stream.Size := Info.Size;
    end
    else
      CopyFileObj(FileObj, Target, Info.Size, True, ekReadError,
        CopyBufSize);
  finally
    Target.Free;
  end;
end;

{ write what is there and say so }
procedure TTarFile.MakeUnknown(Info: TTarInfo; const TargetPath: string);
begin
  MakeFile(Info, TargetPath);
  Dbg(1, 'tarfile: Unknown file type ' + TarPyBytesRepr(Info.TypeFlag) +
    ', extracted as regular file.');
end;

{ 666, less what umask takes away }
procedure TTarFile.MakeFifo(Info: TTarInfo; const TargetPath: string);
begin
  {$IFDEF UNIX}
  if fpMkFifo(TargetPath, $1B6) <> 0 then
    raise OsErr(fpGetErrno, TargetPath);
  {$ELSE}
  raise EExtractError.Create('fifo not supported by system');
  {$ENDIF}
end;

{ a device file; only root may make one }
procedure TTarFile.MakeDev(Info: TTarInfo; const TargetPath: string);
{$IFDEF UNIX}
var
  M: LongWord;
  Dev: QWord;
{$ENDIF}
begin
  {$IFDEF UNIX}
  if Info.HasMode then
    M := LongWord(Info.Mode)
  else
    { no rights given: 600 }
    M := $180;
  if Info.IsBlk then
    { the type stands in the upper bits }
    M := M or $6000
  else
    M := M or $2000;
  { glibc makedev() }
  Dev := ((QWord(Info.DevMajor) and $FFF) shl 8) or
    ((QWord(Info.DevMajor) and not QWord($FFF)) shl 32) or
    (QWord(Info.DevMinor) and $FF) or
    ((QWord(Info.DevMinor) and not QWord($FF)) shl 12);
  if c_mknod(PChar(TargetPath), M, Dev) <> 0 then
    raise OsErr(fpGetErrno, TargetPath);
  {$ELSE}
  raise EExtractError.Create('special devices not supported by system');
  {$ENDIF}
end;

{ without a filter }
procedure TTarFile.MakeLink(Info: TTarInfo; const TargetPath: string);
begin
  MakeLinkWithFilter(Info, TargetPath, nil, '', False);
end;

{ a link, or a copy of the file when links do not work }
procedure TTarFile.MakeLinkWithFilter(Info: TTarInfo;
  const TargetPath: string; FilterFunction: TTarFilterFunc;
  const ExtractionRoot: string; HasRoot: Boolean);
var
  KeyErrorToExtractError, Done: Boolean;
  Unfiltered, Filtered: TTarInfo;
begin
  KeyErrorToExtractError := False;
  Done := False;
  try
    {$IFDEF UNIX}
    if Info.IsSym then
    begin
      { replace what is there }
      if PathLexists(TargetPath) then
        if fpUnlink(TargetPath) <> 0 then
          raise OsErr(fpGetErrno, TargetPath);
      if fpSymlink(PChar(Info.LinkName), PChar(TargetPath)) <> 0 then
        raise OsErr2(fpGetErrno, Info.LinkName, TargetPath);
      Done := True;
    end
    else
    begin
      { the other file was unpacked already }
      if PathExists(Info.LinkTarget) then
      begin
        if fpLink(Info.LinkTarget, TargetPath) <> 0 then
          raise OsErr2(fpGetErrno, Info.LinkTarget, TargetPath);
        Done := True;
      end;
    end;
    {$ELSE}
    raise ETarOSError.Create('symbolic links are not supported');
    {$ENDIF}
  except
    { go on and copy the file from the archive }
    on E: ETarOSError do
      KeyErrorToExtractError := True;
  end;
  if Done then
    Exit;
  try
    { the member that the link means }
    Unfiltered := FindLinkTarget(Info);
  except
    on E: ETarKeyError do
    begin
      if KeyErrorToExtractError then
        raise EExtractError.Create('unable to resolve link inside archive');
      raise;
    end;
  end;
  { the copy must pass the filter as well }
  if not Assigned(FilterFunction) then
    Filtered := Unfiltered
  else
  begin
    if not HasRoot then
      raise EExtractError.Create('makelink_with_filter: if filter_function ' +
        'is not None, extraction_root must also not be None');
    try
      Filtered := FilterFunction(Unfiltered, ExtractionRoot);
      Keep2(Filtered, Unfiltered);
    except
      on E: Exception do
      begin
        if IsFilterError(E) then
          raise ELinkFallbackError.CreateFor(Info.Name, Unfiltered.Name);
        raise;
      end;
    end;
  end;
  if Filtered <> nil then
    ExtractMember(Filtered, TargetPath, True, False, FilterFunction,
      ExtractionRoot, HasRoot);
end;

{ only root may give files to others }
function IsRoot: Boolean;
begin
  {$IFDEF UNIX}
  Result := fpGetEUid = 0;
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

{ -1 leaves the owner or the group as it is }
procedure TTarFile.Chown(Info: TTarInfo; const TargetPath: string;
  NumericOwner: Boolean);
var
  G, U, Id: Int64;
  Nm: string;
  R: Integer;
begin
  if not IsRoot then
    Exit;
  if Info.HasGid then G := Info.Gid else G := -1;
  if Info.HasUid then U := Info.Uid else U := -1;
  { the names count first, since the numbers differ between computers }
  if not NumericOwner then
  begin
    if Info.HasGname and (Info.Gname <> '') and
      LookupDb('/etc/group', False, 0, Info.Gname, Nm, Id) then
      G := Id;
    if Info.HasUname and (Info.Uname <> '') and
      LookupDb('/etc/passwd', False, 0, Info.Uname, Nm, Id) then
      U := Id;
  end;
  {$IFDEF UNIX}
  if Info.IsSym then
    R := c_lchown(PChar(TargetPath), LongWord(U), LongWord(G))
  else
    R := fpChown(TargetPath, TUid(U), TGid(G));
  if R <> 0 then
    raise EExtractError.Create('could not change owner');
  {$ELSE}
  R := 0;
  if R <> 0 then
    raise EExtractError.Create('could not change owner');
  {$ENDIF}
end;

{ only the lower twelve bits: the rights and the special bits }
procedure TTarFile.Chmod(Info: TTarInfo; const TargetPath: string);
begin
  if not Info.HasMode then
    Exit;
  {$IFDEF UNIX}
  if fpChmod(TargetPath, TMode(Info.Mode and $FFF)) <> 0 then
    raise EExtractError.Create('could not change mode');
  {$ENDIF}
end;

{ the time of the last change, in whole seconds }
procedure TTarFile.Utime(Info: TTarInfo; const TargetPath: string);
var
  T: Int64;
  {$IFDEF UNIX}
  Buf: TUTimBuf;
  {$ELSE}
  H: THandle;
  Done: Boolean;
  {$ENDIF}
begin
  if Info.MtimeNum.Kind = tnNone then
    Exit;
  T := Info.GetMtimeInt;
  {$IFDEF UNIX}
  Buf.actime := T;
  Buf.modtime := T;
  if fpUtime(TargetPath, @Buf) <> 0 then
    raise EExtractError.Create('could not change modification time');
  {$ELSE}
  { 100 ns since 1601 }
  T := T * 10000000 + 116444736000000000;
  H := TF_CreateFileW(PWideChar(UnicodeString(TargetPath)),
    TF_FILE_WRITE_ATTRIBUTES, TF_SHARE_ALL, nil, TF_OPEN_EXISTING,
    TF_FLAG_BACKUP_SEMANTICS, 0);
  Done := (H <> THandle(-1)) and TF_SetFileTime(H, nil, @T, @T);
  if H <> THandle(-1) then
    FileClose(H);
  if not Done then
    raise EExtractError.Create('could not change modification time');
  {$ENDIF}
end;

{ ---- next / lookup ---- }

{ the next member of the file; nil at the end }
function TTarFile.Next: TTarInfo;
var
  Info: TTarInfo;
  Retry: Boolean;
begin
  Check('ra');
  { the one that the constructor has read }
  if FFirstMember <> nil then
  begin
    Result := FFirstMember;
    FFirstMember := nil;
    Exit;
  end;
  { the last byte before the header must be there, or the file is cut off }
  if Offset <> FileObj.Tell then
  begin
    if Offset = 0 then
      Exit(nil);
    FileObj.Seek(Offset - 1);
    if FileObj.Read(1) = '' then
      raise EReadError.Create('unexpected end of data');
  end;
  Info := nil;
  repeat
    Retry := False;
    try
      Info := TTarInfo.FromTarFile(Self);
    { which errors matter depends on the place: at the start this is no
      archive }
    except
      on E: EEOFHeaderError do
      begin
        { skip the empty block and go on }
        if IgnoreZeros then
        begin
          Dbg(2, SysUtils.Format('0x%X: %s', [Offset, E.Message]));
          Inc(Offset, BLOCKSIZE);
          Retry := True;
        end;
      end;
      on E: EInvalidHeaderError do
      begin
        if IgnoreZeros then
        begin
          Dbg(2, SysUtils.Format('0x%X: %s', [Offset, E.Message]));
          Inc(Offset, BLOCKSIZE);
          Retry := True;
        end
        { behind the first member a bad header counts as the end }
        else if Offset = 0 then
          raise EReadError.Create(E.Message);
      end;
      on E: EEmptyHeaderError do
        if Offset = 0 then
          raise EReadError.Create('empty file');
      on E: ETruncatedHeaderError do
        if Offset = 0 then
          raise EReadError.Create(E.Message);
      on E: ESubsequentHeaderError do
        raise EReadError.Create(E.Message);
      on E: ETarZlibError do
        raise EReadError.Create('zlib error: ' + E.Message);
    end;
  until not Retry;
  if Info <> nil then
    FMembers.Add(Keep(Info))
  { nothing more to read }
  else
    FLoaded := True;
  Result := Info;
end;

{ look from the end; Limit means only those in front of this member }
function TTarFile.GetMemberFrom(const AName: string; Limit: TTarInfo;
  Normalize: Boolean): TTarInfo;
var
  M: TTarInfoArray;
  Skipping: Boolean;
  Idx, I, Upto: Integer;
  N, MN: string;
begin
  M := GetMembers;
  Skipping := False;
  Upto := Length(M);
  if Limit <> nil then
  begin
    Idx := -1;
    for I := 0 to High(M) do
      if M[I] = Limit then
      begin
        Idx := I;
        Break;
      end;
    { not the same object: look for its place in the file }
    if Idx < 0 then
      Skipping := True
    else
      Upto := Idx;
  end;
  N := AName;
  if Normalize then
    N := HostPath.NormPath(N);
  for I := Upto - 1 downto 0 do
  begin
    if Skipping then
    begin
      if Limit.Offset = M[I].Offset then
        Skipping := False;
      Continue;
    end;
    { compare the paths in their simplest form }
    if Normalize then
      MN := HostPath.NormPath(M[I].Name)
    else
      MN := M[I].Name;
    if N = MN then
      Exit(M[I]);
  end;
  if Skipping then
    raise ETarValueError.Create(Limit.Repr);
  Result := nil;
end;

{ read all headers }
procedure TTarFile.Load;
begin
  while Next <> nil do
    ;
  FLoaded := True;
end;

{ the member that a link points to }
function TTarFile.FindLinkTarget(Info: TTarInfo): TTarInfo;
var
  LinkName_, D: string;
  Limit: TTarInfo;
begin
  { a symbolic link starts from its own directory }
  if Info.IsSym then
  begin
    D := HostPath.DirName(Info.Name);
    if (D <> '') and (Info.LinkName <> '') then
      LinkName_ := D + '/' + Info.LinkName
    else
      LinkName_ := D + Info.LinkName;
    Limit := nil;
  end
  else
  begin
    { a hard link names a member that comes before it }
    LinkName_ := Info.LinkName;
    Limit := Info;
  end;
  Result := GetMemberFrom(LinkName_, Limit, True);
  if Result = nil then
    raise ETarKeyError.Create('linkname ' + TarPyStrRepr(LinkName_) +
      ' not found');
end;

{ a message for the debug level, to the errors or to the caller }
procedure TTarFile.Dbg(Level: Integer; const Msg: string);
begin
  if Level <= Debug then
  begin
    if Assigned(TarDebugSink) then
      TarDebugSink(Msg)
    else
      Writeln(StdErr, Msg);
  end;
end;

{ ---- legacy helpers ---- }

{ all data of a member; nil when it has none }
function TTarFile.ExtractFileBytes(const AName: string): TByteArray;
var
  F: TTarExFile;
begin
  F := ExtractFile(AName);
  if F = nil then
    Exit(nil);
  try
    Result := StrToBytes(F.Read(-1));
  finally
    F.Free;
  end;
end;

function TTarFile.ExtractFileBytesInfo(const Info: TTarInfo): TByteArray;
var
  F: TTarExFile;
begin
  F := ExtractFile(Info);
  if F = nil then
    Exit(nil);
  try
    Result := StrToBytes(F.Read(-1));
  finally
    F.Free;
  end;
end;

{ ---- is_tarfile ---- }

{ is_tarfile() for a name; an error when the file is missing }
function IsTarFile(const AName: string): Boolean;
var
  T: TTarFile;
begin
  try
    T := TTarFile.Open(AName);
    try
      T.Close;
    finally
      T.Free;
    end;
    Result := True;
  except
    on ETarError do
      Result := False;
  end;
end;

{ the same for a stream, which stays at its place }
function IsTarFile(AStream: TStream): Boolean;
var
  T: TTarFile;
  P: Int64;
begin
  try
    P := AStream.Position;
    T := TTarFile.Open('', 'r', AStream);
    try
      AStream.Position := P;
      T.Close;
    finally
      T.Free;
    end;
    Result := True;
  except
    on ETarError do
      Result := False;
  end;
end;

{ ---- main ---- }

{ what the command line of tarfile does; Text gets the output }
function TarFileCommand(const Args: array of string; var Text: string;
  out ErrorText: string): Integer;
var
  Parser: TArgumentParser;
  Options: TParsedArguments;
  Group: TMutuallyExclusiveGroup;
  A: TArgument;
  List, Names: TStringArray;
  Tar: TTarFile;
  Infos: TTarInfoArray;
  Src, Dir, Filter, Mode, Reprs: string;
  Verbose: Boolean;
  I: Integer;

  { is_tarfile(Src), with the message for one that is not }
  function IsTar: Boolean;
  begin
    Result := IsTarFile(Src);
    if not Result then
    begin
      ErrorText := StringX.PythonReprStr(Src) + ' is not a tar archive.'#10;
      TarFileCommand := 1;
    end;
  end;

begin
  Result := 0;
  ErrorText := '';
  List := nil;
  SetLength(List, Length(Args));
  for I := 0 to High(Args) do
    List[I] := Args[I];
  Options := nil;
  Tar := nil;
  Parser := TArgumentParser.Create('tarfile.py');
  try
    Parser.Description :=
      'A simple command-line interface for tarfile module.';
    { the options, in the order of the help }
    A := Parser.AddArgument(['-v', '--verbose']);
    A.Action := aaStoreTrue;
    A.HelpText := 'Verbose output';
    A := Parser.AddArgument('--filter');
    A.Metavar := '<filtername>';
    A.Choices := ['fully_trusted', 'tar', 'data'];
    A.HelpText := 'Filter for extraction';
    { exactly one of these four must be given }
    Group := Parser.AddMutuallyExclusiveGroup(True);
    A := Group.AddArgument(['-l', '--list']);
    A.Metavar := '<tarfile>';
    A.HelpText := 'Show listing of a tarfile';
    A := Group.AddArgument(['-e', '--extract']);
    A.Nargs := anOneOrMore;
    A.Metavars := ['<tarfile>', '<output_dir>'];
    A.HelpText := 'Extract tarfile into target dir';
    A := Group.AddArgument(['-c', '--create']);
    A.Nargs := anOneOrMore;
    A.Metavars := ['<name>', '<file>'];
    A.HelpText := 'Create tarfile from sources';
    A := Group.AddArgument(['-t', '--test']);
    A.Metavar := '<tarfile>';
    A.HelpText := 'Test if a tarfile is valid';

    Options := Parser.ParseArgs(List);
    Verbose := Options.GetBoolean('verbose');
    Filter := Options.GetString('filter');

    { only useful for -e }
    if (Filter <> '') and not Options.IsSet('extract') then
    begin
      ErrorText := '--filter is only valid for extraction'#10;
      Exit(1);
    end;

    { -t: read all headers }
    if Options.IsSet('test') then
    begin
      Src := Options.GetString('test');
      if not IsTar then
        Exit;
      Tar := TTarFile.Open(Src, 'r');
      Infos := Tar.GetMembers;
      Reprs := '';
      for I := 0 to High(Infos) do
      begin
        if I > 0 then
          Reprs := Reprs + ', ';
        Reprs := Reprs + Infos[I].Repr;
      end;
      { Python prints the members to the errors }
      ErrorText := '[' + Reprs + ']'#10;
      if Verbose then
        Text := Text + StringX.PythonReprStr(Src) + ' is a tar archive.'#10;
    end
    { -l }
    else if Options.IsSet('list') then
    begin
      Src := Options.GetString('list');
      if not IsTar then
        Exit;
      { with any compression }
      Tar := TTarFile.Open(Src, 'r:*');
      Tar.ListTo(Verbose, Text);
    end
    { -e: without a directory into the current one }
    else if Options.IsSet('extract') then
    begin
      Names := Options.GetList('extract');
      Src := Names[0];
      Dir := '.';
      if Length(Names) = 2 then
        Dir := Names[1]
      else if Length(Names) > 2 then
      begin
        ErrorText := Parser.FormatHelp;
        Exit(1);
      end;
      if not IsTar then
        Exit;
      Tar := TTarFile.Open(Src, 'r:*');
      Tar.ExtractAll(Dir, False, Filter);
      if Verbose then
      begin
        Text := Text + StringX.PythonReprStr(Src) + ' file is extracted';
        if Dir <> '.' then
          Text := Text + ' into ' + StringX.PythonReprStr(Dir) +
            ' directory';
        Text := Text + '.'#10;
      end;
    end
    { -c: the ending of the name decides on the compression }
    else
    begin
      Names := Options.GetList('create');
      case HostPath.SplitExt(Names[0]).Tail of
        '.gz', '.tgz': Mode := 'w:gz';
        '.xz', '.txz': Mode := 'w:xz';
        '.bz2', '.tbz', '.tbz2', '.tb2': Mode := 'w:bz2';
      else
        Mode := 'w';
      end;
      Tar := TTarFile.Open(Names[0], Mode);
      { on an error the archive is closed without its end mark }
      try
        for I := 1 to High(Names) do
          Tar.Add(Names[I]);
      except
        Tar.Abandon;
        { DOWNPORT: raise -> error code }
        raise;
      end;
      Tar.Close;
      if Verbose then
        Text := Text + StringX.PythonReprStr(Names[0]) + ' file created.'#10;
    end;
  finally
    Tar.Free;
    Options.Free;
    Parser.Free;
  end;
end;

{ the same with the real command line }
procedure TarFileMain;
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
    Code := TarFileCommand(Args, Text, ErrorText);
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
      ErrorText := TarExcName(E) + ': ' + E.Message + #10;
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

end.
