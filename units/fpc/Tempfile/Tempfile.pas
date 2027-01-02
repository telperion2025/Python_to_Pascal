unit Tempfile;

{ Tempfile - Free Pascal port of Python's tempfile module.

  Translated from CPython Lib/tempfile.py (3.12 branch): template,
  TMP_MAX, _RandomNameSequence (8 characters from
  "abcdefghijklmnopqrstuvwxyz0123456789_" through random.Random's
  choices(), the RandomX Mersenne Twister seeded from OS entropy per
  process), _candidate_tempdir_list/_get_default_tempdir (the probe
  file), _mkstemp_inner, gettempprefix, gettempdir and the tempdir
  global, mkstemp, mkdtemp, mktemp, _TemporaryFileCloser/_Wrapper
  (NamedTemporaryFile with delete and delete_on_close),
  TemporaryFile (O_TMPFILE first on Linux, then mkstemp + unlink),
  SpooledTemporaryFile (rollover, _check, max_size truncate) and
  TemporaryDirectory (ignore_cleanup_errors, delete, the _rmtree
  onexc that resets permissions, cleanup/finalizer); the audit events
  of mkstemp and mkdtemp.

  The files are those of the unit PyIO, opened with io.open() as Python does
  it: buffered, with every encoding and error handler of Codecs. TTempFileIO
  stands around one and gives strings for text and for bytes; its FileObject
  is the PyIO file.

  Documented adaptations:
    - Python None for the str arguments is TempNone (#0). A path is the same
      as str and as bytes here.
    - Text is UTF-8 Pascal strings; Read/ReadLine sizes count code
      points as in Python. In binary mode the strings carry bytes.
      Writing str to a binary file (and bytes to a text file) is
      not detectable, so those TypeErrors are not ported.
    - A text tell() cookie that carries decoder state (a Python int
      >= 2**64) is returned as an opaque Int64 below TextCookieBase;
      Seek accepts it. Simple cookies are byte positions as in
      CPython.
    - File descriptors are THandle values (Windows handles there; fileno and
      TemporaryFile's name return them).
    - There are no ResourceWarnings: a file or directory object is freed by
      the program, which closes or deletes what is left.
    - TemporaryDirectory's finalizer runs from the destructor;
      cleanup errors there are swallowed as weakref.finalize does.
    - SeedNameSequence(Seed) sets tempfile._name_sequence to a
      sequence over random.Random(Seed) (a test hook; the goldens
      do the same in Python).
    - The earlier entry points (GetTempDir, Mkstemp with out
      parameters, MkstempPath, Mkdtemp, TNamedTemporaryFile with a
      TFileStream, TemporaryFileStream) are kept. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyAudit, PyErrors, Codecs, PyIO, Shutil,
  RandomX;

const
  { None for the str arguments }
  TempNone = #0;
  TMP_MAX = 10000;
  { cookies below this value carry decoder state (see Tell) }
  TextCookieBase = Low(Int64) + (Int64(1) shl 32);

var
  { tempfile.template (the default prefix) }
  Template: string = 'tmp';
  { tempfile.tempdir; TempNone is None }
  TempDir: string = TempNone;

type
  ETempfileError = class(EArgumentException);
  { the errors of the file objects are those of PyIO and Codecs }
  ETempValueError = PyErrors.EPyValueError;
  ETempTypeError = PyErrors.EPyTypeError;
  ETempAttributeError = PyErrors.EPyAttributeError;
  ETempLookupError = Codecs.ECodecsLookupError;
  EUnsupportedOperation = PyErrors.EPyUnsupportedOperation;
  EUnicodeEncodeError = Codecs.ECodecsUnicodeEncodeError;
  EUnicodeDecodeError = Codecs.ECodecsUnicodeDecodeError;

  TTempNameKind = (tnNone, tnStr, tnInt);

  { a file of io.open(), or one in memory. The methods take and give strings,
    for a binary file with one byte in each character; FileObject is the file
    itself, with everything that PyIO has for it }
  TTempFileIO = class
  private
    FFile: TIOBase;
    FNameKind: TTempNameKind;
    { the text positions that do not fit in an Int64 }
    FCookies: array of TTextCookie;
    function Bin: TBinaryIOBase;
    function Txt: TTextIOBase;
    { the method or attribute What exists only in the other kind of file }
    procedure NoAttribute(const What: string);
    { the binary file below, which has the bytes }
    function Bottom: TBinaryIOBase;
    function CookieToInt(const Cookie: TTextCookie): Int64;
    function IntToCookie(Offset: Int64): TTextCookie;
  public
    { takes over AFile }
    constructor Create(AFile: TIOBase; ANameKind: TTempNameKind);
    destructor Destroy; override;
    function Read(Size: Int64 = -1): string;
    { for a binary file only: at most one read of the system }
    function Read1(Size: Int64 = -1): string;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
    function ReadInto1(Buf: PByte; Count: SizeInt): SizeInt;
    function Peek(Size: Int64 = 0): string;
    function ReadLine(Size: Int64 = -1): string;
    function ReadLines(Hint: Int64 = -1): TStringArray;
    { list(f) }
    function IterLines: TStringArray;
    function Write(const S: string): Int64;
    procedure WriteLines(const Lines: array of string);
    function Seek(Offset: Int64; Whence: Integer = 0): Int64;
    function Tell: Int64;
    function Truncate: Int64; overload;
    function Truncate(Size: Int64): Int64; overload;
    procedure Flush;
    procedure Close; virtual;
    function Closed: Boolean;
    function Readable: Boolean;
    function Writable: Boolean;
    function Seekable: Boolean;
    function Isatty: Boolean;
    function Fileno: THandle;
    function Mode: string;
    function NameKind: TTempNameKind; virtual;
    { the name attribute: str, or the descriptor for tnInt }
    function Name: string; virtual;
    function Encoding: string;
    function Errors: string;
    { the newlines attribute: nil for None, else its items }
    function Newlines: TStringArray;
    { detach(): the stream below, which is now the caller's to free }
    function Detach: TBinaryIOBase;
    { reconfigure() of a text file, with the defaults of PyIO }
    procedure Reconfigure(const AEncoding: string = '';
      const AErrors: string = ''; const Newline: string = NewlineKeep;
      ALineBuffering: TIOOption = ioKeep;
      AWriteThrough: TIOOption = ioKeep);
    function IsText: Boolean;
    function EnterContext: TTempFileIO; virtual;
    procedure ExitContext; virtual;
    { the bytes of a BytesIO (getvalue) }
    function GetValue: RawByteString;
    class function IsCookie(V: Int64): Boolean;
    property FileObject: TIOBase read FFile;
  end;

  { tempfile._TemporaryFileWrapper with its _TemporaryFileCloser }
  TTemporaryFileWrapper = class(TTempFileIO)
  private
    FPath: string;
    FDelete, FDeleteOnClose: Boolean;
    FCleanupCalled, FCloseCalled: Boolean;
    procedure CloserCleanup;
  public
    procedure Close; override;
    { the wrapper has a name of its own, also when the file is detached }
    function NameKind: TTempNameKind; override;
    function Name: string; override;
    function EnterContext: TTempFileIO; override;
    procedure ExitContext; override;
    destructor Destroy; override;
    property Path: string read FPath;
  end;

  { tempfile.SpooledTemporaryFile }
  TSpooledTemporaryFile = class
  private
    FFile: TTempFileIO;
    FMaxSize: Int64;
    FRolled: Boolean;
    { _TemporaryFileArgs }
    FMode, FEncoding, FErrors, FNewline: string;
    FBuffering: Integer;
    FSuffix, FPrefix, FDir: string;
    FHasArgs: Boolean;
    procedure Check;
  public
    constructor Create(MaxSize: Int64 = 0; const AMode: string = 'w+b';
      Buffering: Integer = -1; const AEncoding: string = TempNone;
      const ANewline: string = TempNone; const Suffix: string = TempNone;
      const Prefix: string = TempNone; const Dir: string = TempNone;
      const AErrors: string = TempNone);
    destructor Destroy; override;
    procedure Rollover;
    function Rolled: Boolean;
    function EnterContext: TSpooledTemporaryFile;
    procedure ExitContext;
    procedure Close;
    function Closed: Boolean;
    function Encoding: string;
    function Errors: string;
    function Fileno: THandle;
    procedure Flush;
    function Isatty: Boolean;
    function Mode: string;
    function NameKind: TTempNameKind;
    function Name: string;
    function Newlines: TStringArray;
    function Readable: Boolean;
    function Read(Size: Int64 = -1): string;
    function Read1(Size: Int64 = -1): string;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
    function ReadInto1(Buf: PByte; Count: SizeInt): SizeInt;
    function Detach: TBinaryIOBase;
    function ReadLine(Size: Int64 = -1): string;
    function ReadLines(Hint: Int64 = -1): TStringArray;
    function IterLines: TStringArray;
    function Seekable: Boolean;
    function Seek(Offset: Int64; Whence: Integer = 0): Int64;
    function Tell: Int64;
    function Truncate: Int64; overload;
    function Truncate(Size: Int64): Int64; overload;
    function Writable: Boolean;
    function Write(const S: string): Int64;
    procedure WriteLines(const Lines: array of string);
    property FileObject: TTempFileIO read FFile;
  end;

  { tempfile.TemporaryDirectory }
  TTemporaryDirectory = class
  private
    FName: string;
    FIgnoreCleanupErrors: Boolean;
    FDelete: Boolean;
    FFinalizerAlive: Boolean;
  public
    constructor Create(const Suffix: string = TempNone;
      const Prefix: string = TempNone; const Dir: string = TempNone;
      IgnoreCleanupErrors: Boolean = False; ADelete: Boolean = True);
    destructor Destroy; override;
    procedure Cleanup;
    function Repr: string;
    function EnterContext: string;
    procedure ExitContext;
    property Name: string read FName;
  end;

  { legacy: a named temporary file over a TFileStream }
  TNamedTemporaryFile = class
  private
    FStream: TFileStream;
    FName: string;
    FDeleteOnClose: Boolean;
    FClosed: Boolean;
  public
    constructor Create(const Suffix: string = '';
      const Prefix: string = 'tmp'; const Dir: string = '';
      DeleteOnClose: Boolean = True);
    destructor Destroy; override;
    procedure Close;
    procedure WriteBytes(const Data: TByteArray);
    procedure WriteText(const S: string);
    function ReadAllBytes: TByteArray;
    procedure Flush;
    procedure SeekFromStart(Offset: Int64);
    property Name: string read FName;
    property Stream: TFileStream read FStream;
  end;

function GetTempPrefix: string;
function GetTempDir: string;
{ gettempprefixb and gettempdirb: the same as bytes }
function GetTempPrefixB: RawByteString;
function GetTempDirB: RawByteString;
{ mkstemp(suffix, prefix, dir, text) -> (fd, name) }
procedure Mkstemp(const Suffix, Prefix, Dir: string; Text: Boolean;
  out Fd: THandle; out PathName: string); overload;
procedure Mkstemp(const Suffix: string; const Prefix: string;
  const Dir: string; out Fd: Integer; out PathName: string); overload;
function MkstempPath(const Suffix: string = ''; const Prefix: string = 'tmp';
  const Dir: string = ''): string;
function Mkdtemp(const Suffix: string = TempNone;
  const Prefix: string = TempNone; const Dir: string = TempNone): string;
function Mktemp(const Suffix: string = ''; const Prefix: string = TempNone;
  const Dir: string = TempNone): string;
function NamedTemporaryFile(const AMode: string = 'w+b';
  Buffering: Integer = -1; const AEncoding: string = TempNone;
  const ANewline: string = TempNone; const Suffix: string = TempNone;
  const Prefix: string = TempNone; const Dir: string = TempNone;
  Delete: Boolean = True; const AErrors: string = TempNone;
  DeleteOnClose: Boolean = True): TTemporaryFileWrapper;
function TemporaryFile(const AMode: string = 'w+b';
  Buffering: Integer = -1; const AEncoding: string = TempNone;
  const ANewline: string = TempNone; const Suffix: string = TempNone;
  const Prefix: string = TempNone; const Dir: string = TempNone;
  const AErrors: string = TempNone): TTempFileIO;
function TemporaryFileStream: TFileStream;

{ tempfile._name_sequence := a sequence over random.Random(Seed) }
procedure SeedNameSequence(Seed: Int64);
{ the next name of tempfile._get_candidate_names() }
function NextCandidateName: string;

{ the Python exception class name of E }
function TempExcName(E: Exception): string;

implementation

uses
  OsPath, Secrets
  {$IFDEF UNIX}, BaseUnix, Unix{$ENDIF}
  {$IFDEF WINDOWS}, Windows{$ENDIF};

{ ---- errors ---- }

{ the texts of Linux, so that messages do not depend on the system }
function ErrnoText(Code: Integer): string;
begin
  case Code of
    1: Result := 'Operation not permitted';
    2: Result := 'No such file or directory';
    6: Result := 'No such device or address';
    9: Result := 'Bad file descriptor';
    13: Result := 'Permission denied';
    17: Result := 'File exists';
    20: Result := 'Not a directory';
    21: Result := 'Is a directory';
    22: Result := 'Invalid argument';
    28: Result := 'No space left on device';
    36: Result := 'File name too long';
    39: Result := 'Directory not empty';
    40: Result := 'Too many levels of symbolic links';
    95: Result := 'Operation not supported';
  else
    Result := SysErrorMessage(Code);
  end;
end;

type
  EShutilOSErrorClass = class of EShutilOSError;

{ the class that Python picks for the number }
function OsErrClass(Code: Integer): EShutilOSErrorClass;
begin
  case Code of
    2: Result := EShutilFileNotFoundError;
    17: Result := EShutilFileExistsError;
    20: Result := EShutilNotADirectoryError;
    21: Result := EShutilIsADirectoryError;
    1, 13: Result := EShutilPermissionError;
  else
    Result := EShutilOSError;
  end;
end;

{ an error with the file name in it }
function OsErr(Code: Integer; const AFile: string): EShutilOSError;
begin
  Result := OsErrClass(Code).CreateErrnoFile(Code, ErrnoText(Code), AFile);
end;

function OsErrNoFile(Code: Integer): EShutilOSError;
begin
  Result := OsErrClass(Code).CreateErrno(Code, ErrnoText(Code));
end;

{ raise exc again: a copy, since the original belongs to the handler
  that caught it }
function CloneExc(E: Exception): Exception;
var
  O, R: EShutilOSError;
begin
  if E is EShutilOSError then
  begin
    { all fields are copied one by one }
    O := EShutilOSError(E);
    R := EShutilOSErrorClass(O.ClassType).CreateErrno(0, '');
    R.Errno := O.Errno;
    R.HasErrno := O.HasErrno;
    R.StrError := O.StrError;
    R.HasStrError := O.HasStrError;
    R.Filename := O.Filename;
    R.HasFilename := O.HasFilename;
    R.Filename2 := O.Filename2;
    R.HasFilename2 := O.HasFilename2;
    R.WinError := O.WinError;
    R.Message := O.Message;
    Exit(R);
  end;
  Result := ExceptClass(E.ClassType).Create(E.Message);
end;

{ the Python name of the exception }
function TempExcName(E: Exception): string;
begin
  if E is EPyError then
    Exit(EPyError(E).PyName);
  if E is ECodecsUnicodeEncodeError then
    Exit('UnicodeEncodeError');
  if E is ECodecsUnicodeDecodeError then
    Exit('UnicodeDecodeError');
  if E is ECodecsUnicodeError then
    Exit('UnicodeError');
  if E is ECodecsLookupError then
    Exit('LookupError');
  Result := ShutilExcName(E);
end;

function PyRepr(const S: string): string;
begin
  Result := ShutilPyRepr(S);
end;

{ thin layers over the system calls, with the errors of Python }
{ ---- the os layer ---- }

{$IFDEF UNIX}
{ flags that the RTL does not have; on Linux two differ by processor }
const
  {$IFDEF DARWIN}
  { macOS has other values, and no nameless files }
  TF_O_NOFOLLOW = $100;
  TF_O_CLOEXEC = $1000000;
  {$ELSE}
  {$IFDEF CPUAARCH64}
  TF_O_NOFOLLOW = $8000;
  TF_O_DIRECTORY = $4000;
  {$ELSE}
  TF_O_NOFOLLOW = $20000;
  TF_O_DIRECTORY = $10000;
  {$ENDIF}
  TF_O_CLOEXEC = $80000;
  TF_O_TMPFILE = $400000 or TF_O_DIRECTORY;
  {$ENDIF}

function LastErrno: Integer;
begin
  Result := fpGetErrno;
end;

function c_getenv(Name: PChar): PChar; cdecl; external 'c' name 'getenv';
{$ENDIF}

{$IFDEF WINDOWS}
{ the errno that the C library of Windows would give }
function WinErrToErrno(Err: DWORD): Integer;
begin
  case Err of
    ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND, ERROR_INVALID_DRIVE,
    ERROR_BAD_NETPATH, ERROR_BAD_PATHNAME, ERROR_FILENAME_EXCED_RANGE:
      Result := 2;
    ERROR_ACCESS_DENIED, ERROR_SHARING_VIOLATION, ERROR_LOCK_VIOLATION,
    ERROR_WRITE_PROTECT:
      Result := 13;
    ERROR_FILE_EXISTS, ERROR_ALREADY_EXISTS:
      Result := 17;
    ERROR_DIR_NOT_EMPTY:
      Result := 41;
    ERROR_DISK_FULL, ERROR_HANDLE_DISK_FULL:
      Result := 28;
  else
    Result := 22;
  end;
end;

function LastErrno: Integer;
begin
  Result := WinErrToErrno(GetLastError);
end;
{$ENDIF}

{ the path functions of the present system }
function HostPath: TPathLib;
begin
  {$IFDEF WINDOWS}
  Result := NtPathLib;
  {$ELSE}
  Result := PosixPathLib;
  {$ENDIF}
end;

{ getenv of the C library sees what putenv has changed }
function EnvGet(const Name: string): string;
{$IFDEF UNIX}
var
  P: PChar;
begin
  P := c_getenv(PChar(Name));
  if P = nil then Result := '' else Result := StrPas(P);
end;
{$ELSE}
begin
  Result := SysUtils.GetEnvironmentVariable(Name);
end;
{$ENDIF}

{ O_EXCL makes sure that nobody else has made the file }
{ os.open(path, O_RDWR|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0o600);
  Temporary adds O_TEMPORARY on Windows }
function OsOpenExcl(const Path: string; Temporary: Boolean): THandle;
{$IFDEF UNIX}
var
  Fd: cint;
begin
  Fd := fpOpen(PChar(Path), O_RDWR or O_CREAT or O_EXCL or TF_O_NOFOLLOW or
    TF_O_CLOEXEC, &600);
  if Fd < 0 then
    raise OsErr(LastErrno, Path);
  Result := THandle(Fd);
end;
{$ELSE}
var
  H: THandle;
  Flags: DWORD;
begin
  Flags := FILE_ATTRIBUTE_NORMAL;
  { Windows itself deletes the file when it is closed }
  if Temporary then
    Flags := Flags or FILE_FLAG_DELETE_ON_CLOSE;
  H := CreateFileW(PWideChar(UnicodeString(Path)),
    GENERIC_READ or GENERIC_WRITE,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil, CREATE_NEW, Flags, 0);
  if H = INVALID_HANDLE_VALUE then
    raise OsErr(LastErrno, Path);
  Result := H;
end;
{$ENDIF}

procedure OsCloseFd(Fd: THandle);
begin
  {$IFDEF UNIX}
  fpClose(cint(Fd));
  {$ELSE}
  CloseHandle(Fd);
  {$ENDIF}
end;

procedure OsUnlink(const Path: string);
begin
  {$IFDEF UNIX}
  if fpUnlink(PChar(Path)) <> 0 then
    raise OsErr(LastErrno, Path);
  {$ELSE}
  if not DeleteFileW(PWideChar(UnicodeString(Path))) then
    raise OsErr(LastErrno, Path);
  {$ENDIF}
end;

{ only the owner may use the directory }
procedure OsMkdir700(const Path: string);
begin
  {$IFDEF UNIX}
  if fpMkdir(PChar(Path), &700) <> 0 then
    raise OsErr(LastErrno, Path);
  {$ELSE}
  if not CreateDirectoryW(PWideChar(UnicodeString(Path)), nil) then
    raise OsErr(LastErrno, Path);
  {$ENDIF}
end;

{ True for a link too, even if its target is missing }
function OsLexists(const Path: string): Boolean;
{$IFDEF UNIX}
var
  St: Stat;
begin
  Result := fpLstat(PChar(Path), St) = 0;
end;
{$ELSE}
begin
  Result := GetFileAttributesW(PWideChar(UnicodeString(Path))) <>
    INVALID_FILE_ATTRIBUTES;
end;
{$ENDIF}

function OsIsDir(const Path: string): Boolean;
{$IFDEF UNIX}
var
  St: Stat;
begin
  Result := (fpStat(PChar(Path), St) = 0) and fpS_ISDIR(St.st_mode);
end;
{$ELSE}
var
  A: DWORD;
begin
  A := GetFileAttributesW(PWideChar(UnicodeString(Path)));
  Result := (A <> INVALID_FILE_ATTRIBUTES) and
    ((A and FILE_ATTRIBUTE_DIRECTORY) <> 0);
end;
{$ENDIF}

function OsIsLink(const Path: string): Boolean;
{$IFDEF UNIX}
var
  St: Stat;
begin
  Result := (fpLstat(PChar(Path), St) = 0) and fpS_ISLNK(St.st_mode);
end;
{$ELSE}
var
  A: DWORD;
begin
  A := GetFileAttributesW(PWideChar(UnicodeString(Path)));
  { a reparse point is a link or a junction }
  Result := (A <> INVALID_FILE_ATTRIBUTES) and
    ((A and FILE_ATTRIBUTE_REPARSE_POINT) <> 0);
end;
{$ENDIF}

function OsWritableDir(const Path: string): Boolean;
begin
  {$IFDEF UNIX}
  Result := fpAccess(PChar(Path), W_OK) = 0;
  {$ELSE}
  Result := True;
  {$ENDIF}
end;

procedure OsChmod700(const Path: string);
begin
  {$IFDEF UNIX}
  if fpChmod(PChar(Path), &700) <> 0 then
    raise OsErr(LastErrno, Path);
  {$ENDIF}
end;

{ False if the directory has been deleted, for example }
function OsGetcwd(out Cwd: string): Boolean;
begin
  Cwd := GetCurrentDir;
  Result := Cwd <> '';
end;

function OsGetPid: Int64;
begin
  {$IFDEF UNIX}
  Result := fpGetPid;
  {$ELSE}
  Result := GetCurrentProcessId;
  {$ENDIF}
end;

{ ---- TTempFileIO ---- }

constructor TTempFileIO.Create(AFile: TIOBase; ANameKind: TTempNameKind);
begin
  inherited Create;
  FFile := AFile;
  FNameKind := ANameKind;
end;

{ the file closes itself and tells nobody about errors }
destructor TTempFileIO.Destroy;
begin
  FFile.Free;
  inherited Destroy;
end;

function TTempFileIO.IsText: Boolean;
begin
  Result := FFile is TTextIOBase;
end;

function TTempFileIO.Bin: TBinaryIOBase;
begin
  Result := TBinaryIOBase(FFile);
end;

function TTempFileIO.Txt: TTextIOBase;
begin
  Result := TTextIOBase(FFile);
end;

procedure TTempFileIO.NoAttribute(const What: string);
begin
  raise ETempAttributeError.Create('''' + FFile.PyClass +
    ''' object has no attribute ''' + What + '''');
end;

function TTempFileIO.Bottom: TBinaryIOBase;
begin
  if IsText then
    Result := TTextIOWrapper(FFile).Buffer
  else
    Result := Bin;
end;

{ each of these picks the text or the binary way }

function TTempFileIO.Read(Size: Int64): string;
begin
  if IsText then
    Result := Txt.Read(Size)
  else
    Result := PyIO.BytesToRaw(Bin.Read(Size));
end;

function TTempFileIO.Read1(Size: Int64): string;
begin
  if IsText or not Bin.HasRead1 then
    NoAttribute('read1');
  Result := PyIO.BytesToRaw(Bin.Read1(Size));
end;

function TTempFileIO.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
begin
  if IsText then
    NoAttribute('readinto');
  Result := Bin.ReadInto(Buf, Count);
end;

function TTempFileIO.ReadInto1(Buf: PByte; Count: SizeInt): SizeInt;
begin
  if IsText or not Bin.HasRead1 then
    NoAttribute('readinto1');
  Result := Bin.ReadInto1(Buf, Count);
end;

function TTempFileIO.Peek(Size: Int64): string;
begin
  if IsText or not Bin.HasPeek then
    NoAttribute('peek');
  Result := PyIO.BytesToRaw(Bin.Peek(Size));
end;

function TTempFileIO.ReadLine(Size: Int64): string;
begin
  if IsText then
    Result := Txt.ReadLine(Size)
  else
    Result := PyIO.BytesToRaw(Bin.ReadLine(Size));
end;

function TTempFileIO.ReadLines(Hint: Int64): TStringArray;
var
  Lines: TBytesList;
  I: Integer;
begin
  if IsText then
    Exit(Txt.ReadLines(Hint));
  Lines := Bin.ReadLines(Hint);
  Result := nil;
  SetLength(Result, Length(Lines));
  for I := 0 to High(Lines) do
    Result[I] := PyIO.BytesToRaw(Lines[I]);
end;

function TTempFileIO.IterLines: TStringArray;
var
  Line: string;
  Data: TByteArray;
  N: Integer;

  procedure Add(const S: string);
  begin
    if N = Length(Result) then
      SetLength(Result, 2 * N + 8);
    Result[N] := S;
    Inc(N);
  end;

begin
  Result := nil;
  N := 0;
  FFile.CheckClosed;
  if IsText then
    while Txt.NextLine(Line) do
      Add(Line)
  else
    while Bin.NextLine(Data) do
      Add(PyIO.BytesToRaw(Data));
  SetLength(Result, N);
end;

function TTempFileIO.Write(const S: string): Int64;
begin
  if IsText then
    Result := Txt.Write(S)
  else
    Result := Bin.WriteStr(S);
end;

procedure TTempFileIO.WriteLines(const Lines: array of string);
var
  Data: TBytesList;
  I: Integer;
begin
  if IsText then
  begin
    Txt.WriteLines(Lines);
    Exit;
  end;
  Data := nil;
  SetLength(Data, Length(Lines));
  for I := 0 to High(Lines) do
    Data[I] := PyIO.BytesOf(Lines[I]);
  Bin.WriteLines(Data);
end;

{ is this one of the numbers of CookieToInt? }
class function TTempFileIO.IsCookie(V: Int64): Boolean;
begin
  Result := V < TextCookieBase;
end;

{ a position in a text is more than a number when the decoder is in the middle
  of something. Python makes a large int of it; here the position is kept,
  and its number is a very small one }
function TTempFileIO.CookieToInt(const Cookie: TTextCookie): Int64;
begin
  if (Cookie.DecFlags = 0) and (Cookie.BytesToFeed = 0) and
    (Cookie.CharsToSkip = 0) and not Cookie.NeedEof then
    Exit(Cookie.StartPos);
  SetLength(FCookies, Length(FCookies) + 1);
  FCookies[High(FCookies)] := Cookie;
  Result := High(FCookies) - High(Int64) - 1;
end;

function TTempFileIO.IntToCookie(Offset: Int64): TTextCookie;
begin
  if not TTempFileIO.IsCookie(Offset) then
    Exit(Offset);
  if Offset - Low(Int64) > High(FCookies) then
    raise ETempValueError.Create('negative seek position ' +
      IntToStr(Offset));
  Result := FCookies[Offset - Low(Int64)];
end;

function TTempFileIO.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  if IsText then
    Result := CookieToInt(TTextIOWrapper(FFile).SeekCookie(
      IntToCookie(Offset), Whence))
  else
    Result := Bin.Seek(Offset, Whence);
end;

function TTempFileIO.Tell: Int64;
begin
  if IsText then
    Result := CookieToInt(TTextIOWrapper(FFile).TellCookie)
  else
    Result := Bin.Tell;
end;

function TTempFileIO.Truncate: Int64;
begin
  Result := FFile.Truncate;
end;

function TTempFileIO.Truncate(Size: Int64): Int64;
begin
  Result := FFile.Truncate(Size);
end;

procedure TTempFileIO.Flush;
begin
  FFile.Flush;
end;

procedure TTempFileIO.Close;
begin
  FFile.Close;
end;

function TTempFileIO.Closed: Boolean;
begin
  Result := FFile.Closed;
end;

function TTempFileIO.Readable: Boolean;
begin
  Result := FFile.Readable;
end;

function TTempFileIO.Writable: Boolean;
begin
  Result := FFile.Writable;
end;

function TTempFileIO.Seekable: Boolean;
begin
  Result := FFile.Seekable;
end;

function TTempFileIO.Isatty: Boolean;
begin
  Result := FFile.IsATTY;
end;

function TTempFileIO.Fileno: THandle;
begin
  Result := THandle(FFile.Fileno);
end;

function TTempFileIO.Mode: string;
begin
  Result := FFile.Mode;
end;

function TTempFileIO.NameKind: TTempNameKind;
begin
  if not FFile.HasName then
    { for the error }
    Self.Name;
  Result := FNameKind;
end;

function TTempFileIO.Name: string;
begin
  Result := FFile.Name;
end;

function TTempFileIO.Encoding: string;
begin
  if not IsText then
    NoAttribute('encoding');
  Result := Txt.Encoding;
end;

function TTempFileIO.Errors: string;
begin
  if not IsText then
    NoAttribute('errors');
  Result := Txt.Errors;
end;

function TTempFileIO.Newlines: TStringArray;
begin
  if not IsText then
    NoAttribute('newlines');
  Result := Txt.Newlines;
end;

function TTempFileIO.Detach: TBinaryIOBase;
begin
  if IsText then
    Result := Txt.Detach
  else if FFile is TBufferedIOBase then
    Result := TBufferedIOBase(FFile).Detach
  else
  begin
    Result := nil;
    NoAttribute('detach');
  end;
end;

procedure TTempFileIO.Reconfigure(const AEncoding, AErrors, Newline: string;
  ALineBuffering, AWriteThrough: TIOOption);
begin
  if not IsText then
    NoAttribute('reconfigure');
  TTextIOWrapper(FFile).Reconfigure(AEncoding, AErrors, Newline,
    ALineBuffering, AWriteThrough);
end;

function TTempFileIO.EnterContext: TTempFileIO;
begin
  FFile.CheckClosed;
  Result := Self;
end;

procedure TTempFileIO.ExitContext;
begin
  Close;
end;

{ the contents of a file in memory }
function TTempFileIO.GetValue: RawByteString;
begin
  if not (Bottom is TBytesIO) then
    NoAttribute('getvalue');
  Result := PyIO.BytesToRaw(TBytesIO(Bottom).GetValue);
end;

{ ---- _RandomNameSequence ---- }

const
  NameCharacters = 'abcdefghijklmnopqrstuvwxyz0123456789_';

{ gives random names of 8 characters }
type
  TRandomNameSequence = class
  private
    FRng: TRandomState;
    FRngPid: Int64;
    FHasRng: Boolean;
  public
    function Next: string;
  end;

{ random.Random() seeds from os.urandom (random_seed_urandom) }
{ fresh random numbers from the system }
procedure SeedFromEntropy(var State: TRandomState);
var
  B: TByteArray;
  W: array of UInt32;
  I: Integer;
begin
  B := SysRand.RandBytes(624 * 4);
  W := nil;
  SetLength(W, 624);
  for I := 0 to 623 do
    W[I] := UInt32(B[I * 4]) or (UInt32(B[I * 4 + 1]) shl 8) or
      (UInt32(B[I * 4 + 2]) shl 16) or (UInt32(B[I * 4 + 3]) shl 24);
  SeedByWords(State, W);
end;

function TRandomNameSequence.Next: string;
var
  I: Integer;
  Pid: Int64;
begin
  Pid := OsGetPid;
  { after a fork the child must not make the same names }
  if (not FHasRng) or (Pid <> FRngPid) then
  begin
    SeedFromEntropy(FRng);
    FRngPid := Pid;
    FHasRng := True;
  end;
  { ''.join(self.rng.choices(self.characters, k=8)) }
  Result := '';
  for I := 1 to 8 do
    Result := Result + NameCharacters[1 + Trunc(RandomX.Random(FRng) *
      Length(NameCharacters))];
end;

var
  NameSequence: TRandomNameSequence = nil;

{ one sequence for the whole program, made when first needed }
function GetCandidateNames: TRandomNameSequence;
begin
  if NameSequence = nil then
    NameSequence := TRandomNameSequence.Create;
  Result := NameSequence;
end;

{ fixed names, for tests }
procedure SeedNameSequence(Seed: Int64);
begin
  FreeAndNil(NameSequence);
  NameSequence := TRandomNameSequence.Create;
  SeedInt(NameSequence.FRng, Seed);
  NameSequence.FRngPid := OsGetPid;
  NameSequence.FHasRng := True;
end;

function NextCandidateName: string;
begin
  Result := GetCandidateNames.Next;
end;

{ the functions of tempfile.py }
{ ---- the module functions ---- }

function PyListRepr(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PyRepr(A[I]);
  end;
  Result := Result + ']';
end;

{ the places to look for a directory, in this order }
function CandidateTempdirList: TStringArray;
const
  Names: array[0..2] of string = ('TMPDIR', 'TEMP', 'TMP');
var
  I: Integer;
  D, Cwd: string;

  procedure Add(const S: string);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := S;
  end;

{ what the user has set comes first }
begin
  Result := nil;
  for I := 0 to 2 do
  begin
    D := EnvGet(Names[I]);
    if D <> '' then
      Add(D);
  end;
  {$IFDEF WINDOWS}
  Add(NtPathLib.ExpandUser('~\AppData\Local\Temp'));
  Add(NtPathLib.ExpandVars('%SYSTEMROOT%\Temp'));
  Add('c:\temp');
  Add('c:\tmp');
  Add('\temp');
  Add('\tmp');
  {$ELSE}
  Add('/tmp');
  Add('/var/tmp');
  Add('/usr/tmp');
  {$ENDIF}
  if OsGetcwd(Cwd) then
    Add(Cwd)
  else
    Add(HostPath.CurDirStr);
end;

{ the first directory in which a file can be made }
function GetDefaultTempdir: string;
var
  Namer: TRandomNameSequence;
  DirList: TStringArray;
  I, Seq: Integer;
  Dir, FileName: string;
  Fd: THandle;
  Ok, StopDir: Boolean;
  Blat: RawByteString;
begin
  Namer := TRandomNameSequence.Create;
  try
    DirList := CandidateTempdirList;
    for I := 0 to High(DirList) do
    begin
      Dir := DirList[I];
      if Dir <> HostPath.CurDirStr then
        Dir := HostPath.AbsPath(Dir);
      { try some names, in case one is taken already }
      for Seq := 0 to 99 do
      begin
        FileName := HostPath.Join([Dir, Namer.Next]);
        Ok := False;
        StopDir := False;
        try
          Fd := OsOpenExcl(FileName, False);
          { a small file shows that writing works; it is removed again }
          try
            Blat := 'blat';
            {$IFDEF UNIX}
            if fpWrite(cint(Fd), Blat[1], 4) <> 4 then
              { a full disk, for example }
              raise EShutilOSError.Create('no usable directory');
            {$ELSE}
            if FileWrite(Fd, Blat[1], 4) <> 4 then
              raise EShutilOSError.Create('no usable directory');
            {$ENDIF}
          finally
            OsCloseFd(Fd);
            OsUnlink(FileName);
          end;
          Ok := True;
        except
          { this name exists: take another }
          on E: EShutilFileExistsError do
            ;
          on E: EShutilPermissionError do
          begin
            StopDir := True;
            {$IFDEF WINDOWS}
            if OsIsDir(Dir) and OsWritableDir(Dir) then
              StopDir := False;
            {$ENDIF}
          end;
          on E: EShutilOSError do
            StopDir := True;
        end;
        if Ok then
          Exit(Dir);
        { this directory cannot be used: go to the next }
        if StopDir then
          Break;
      end;
    end;
    raise EShutilFileNotFoundError.CreateErrno(2,
      'No usable temporary directory found in ' + PyListRepr(DirList));
  finally
    Namer.Free;
  end;
end;

function GetTempPrefix: string;
begin
  Result := Template;
end;

{ found once, then kept in TempDir }
function GetTempPrefixB: RawByteString;
begin
  Result := Template;
end;

function GetTempDirB: RawByteString;
begin
  Result := Tempfile.GetTempDir;
end;

function GetTempDir: string;
begin
  if TempDir = TempNone then
    TempDir := GetDefaultTempdir;
  Result := TempDir;
end;

{ the defaults for arguments that were not given }
procedure SanitizeParams(var Prefix, Suffix, Dir: string);
begin
  if Suffix = TempNone then
    Suffix := '';
  if Prefix = TempNone then
    Prefix := Template;
  if Dir = TempNone then
    Dir := GetTempDir;
end;

{ makes a new file under a random name }
{ _mkstemp_inner; Temporary is O_TEMPORARY (Windows) }
procedure MkstempInner(Dir: string; const Pre, Suf: string;
  Temporary: Boolean; out Fd: THandle; out FileName: string);
var
  Seq: Integer;
  Done: Boolean;
begin
  Dir := HostPath.AbsPath(Dir);
  for Seq := 0 to TMP_MAX - 1 do
  begin
    FileName := HostPath.Join([Dir, Pre + GetCandidateNames.Next + Suf]);
    PyAudit.AuditEvent('tempfile.mkstemp', [FileName]);
    Done := False;
    try
      Fd := OsOpenExcl(FileName, Temporary);
      Done := True;
    except
      on E: EShutilFileExistsError do
        ;
      { no permission; on Windows it can also mean a directory of that name }
      on E: EShutilPermissionError do
      begin
        {$IFDEF WINDOWS}
        if not (OsIsDir(Dir) and OsWritableDir(Dir)) then
        {$ENDIF}
          raise;
      end;
    end;
    if Done then
      Exit;
  end;
  raise EShutilFileExistsError.CreateErrno(17,
    'No usable temporary file name found');
end;

{ the caller closes the descriptor and deletes the file }
procedure Mkstemp(const Suffix, Prefix, Dir: string; Text: Boolean;
  out Fd: THandle; out PathName: string);
var
  Pre, Suf, D: string;
begin
  Pre := Prefix;
  Suf := Suffix;
  D := Dir;
  SanitizeParams(Pre, Suf, D);
  MkstempInner(D, Pre, Suf, False, Fd, PathName);
end;

{ the older form of this library, with an Integer descriptor }
procedure Mkstemp(const Suffix: string; const Prefix: string;
  const Dir: string; out Fd: Integer; out PathName: string);
var
  H: THandle;
  D: string;
begin
  D := Dir;
  if D = '' then
    D := TempNone;
  Mkstemp(Suffix, Prefix, D, False, H, PathName);
  Fd := Integer(H);
  {$IFDEF WINDOWS}
  { the legacy signature has no handle owner: the file stays }
  CloseHandle(H);
  Fd := 0;
  {$ENDIF}
end;

{ makes the file, closes it and gives its name }
function MkstempPath(const Suffix: string = ''; const Prefix: string = 'tmp';
  const Dir: string = ''): string;
var
  H: THandle;
  D: string;
begin
  D := Dir;
  if D = '' then
    D := TempNone;
  Mkstemp(Suffix, Prefix, D, False, H, Result);
  OsCloseFd(H);
end;

{ makes a new directory that only the owner can use }
function Mkdtemp(const Suffix: string = TempNone;
  const Prefix: string = TempNone; const Dir: string = TempNone): string;
var
  Pre, Suf, D, FileName: string;
  Seq: Integer;
  Done: Boolean;
begin
  Pre := Prefix;
  Suf := Suffix;
  D := Dir;
  SanitizeParams(Pre, Suf, D);
  for Seq := 0 to TMP_MAX - 1 do
  begin
    FileName := HostPath.Join([D, Pre + GetCandidateNames.Next + Suf]);
    PyAudit.AuditEvent('tempfile.mkdtemp', [FileName]);
    Done := False;
    try
      OsMkdir700(FileName);
      Done := True;
    except
      on E: EShutilFileExistsError do
        ;
      on E: EShutilPermissionError do
      begin
        {$IFDEF WINDOWS}
        if not (OsIsDir(D) and OsWritableDir(D)) then
        {$ENDIF}
          raise;
      end;
    end;
    if Done then
      Exit(HostPath.AbsPath(FileName));
  end;
  raise EShutilFileExistsError.CreateErrno(17,
    'No usable temporary directory name found');
end;

{ only a name; another program may take it before it is used }
function Mktemp(const Suffix: string = ''; const Prefix: string = TempNone;
  const Dir: string = TempNone): string;
var
  D, Pre: string;
  Seq: Integer;
begin
  D := Dir;
  if D = TempNone then
    D := GetTempDir;
  Pre := Prefix;
  if Pre = TempNone then
    Pre := Template;
  for Seq := 0 to TMP_MAX - 1 do
  begin
    Result := HostPath.Join([D, Pre + GetCandidateNames.Next + Suffix]);
    if not OsLexists(Result) then
      Exit;
  end;
  raise EShutilFileExistsError.CreateErrno(17,
    'No usable temporary filename found');
end;

{ ---- NamedTemporaryFile / TemporaryFile ---- }

type
  { what io.open() calls to get the descriptor; it knows the name }
  TTempOpener = class
    Dir, Prefix, Suffix: string;
    { O_TEMPORARY: Windows deletes the file when it is closed }
    Temporary: Boolean;
    Fd: THandle;
    Name: string;
    HaveName: Boolean;
    function Named(const Path: string; Flags: Integer): PtrInt;
    {$IFDEF UNIX}
    function Unlinked(const Path: string; Flags: Integer): PtrInt;
    {$ENDIF}
    {$IFDEF LINUX}
    function Nameless(const Path: string; Flags: Integer): PtrInt;
    {$ENDIF}
  end;

{ None is an empty text for PyIO, but a newline has a value of its own }
function OrEmpty(const S: string): string;
begin
  Result := S;
  if S = TempNone then
    Result := '';
end;

function NewlineArg(const S: string): string;
begin
  Result := S;
  if S = TempNone then
    Result := PyIO.NewlineNone;
end;

{ io.open(); an empty "encoding" or "errors" stands for None }
function OpenWith(const Dir, AMode: string; Buffering: Integer;
  const AEncoding, AErrors, ANewline: string; Opener: TIOOpener): TIOBase;
begin
  Result := PyIO.IoOpen(Dir, AMode, Buffering, OrEmpty(AEncoding),
    OrEmpty(AErrors), NewlineArg(ANewline), True, Opener);
end;

{ the FileIO at the bottom }
function RawOf(F: TIOBase): TFileIO;
var
  B: TBinaryIOBase;
begin
  if F is TTextIOWrapper then
    B := TTextIOWrapper(F).Buffer
  else
    B := TBinaryIOBase(F);
  if B is TBufferedBase then
    B := TBufferedBase(B).Raw;
  Result := TFileIO(B);
end;

function TTempOpener.Named(const Path: string; Flags: Integer): PtrInt;
begin
  MkstempInner(Dir, Prefix, Suffix, Temporary, Fd, Name);
  HaveName := True;
  Result := PtrInt(Fd);
end;

{$IFDEF UNIX}
{ make a file and delete it at once; it lives while it is open }
function TTempOpener.Unlinked(const Path: string; Flags: Integer): PtrInt;
begin
  MkstempInner(Dir, Prefix, Suffix, False, Fd, Name);
  try
    OsUnlink(Name);
  except
    OsCloseFd(Fd);
    raise;
  end;
  Result := PtrInt(Fd);
end;
{$ENDIF}

{$IFDEF LINUX}
{ Linux can make a file that never has a name }
function TTempOpener.Nameless(const Path: string; Flags: Integer): PtrInt;
var
  R: cint;
begin
  R := fpOpen(PChar(Dir), (O_RDWR or O_EXCL or TF_O_NOFOLLOW or
    TF_O_CLOEXEC or TF_O_TMPFILE), &600);
  if R < 0 then
    raise OsErr(LastErrno, Dir);
  Fd := THandle(R);
  Result := R;
end;
{$ENDIF}

{ closes the file, then deletes it, but only once }
procedure TTemporaryFileWrapper.CloserCleanup;
var
  Windows_: Boolean;
begin
  {$IFDEF WINDOWS}
  Windows_ := True;
  {$ELSE}
  Windows_ := False;
  {$ENDIF}
  if FCleanupCalled then
    Exit;
  FCleanupCalled := True;
  try
    if not FCloseCalled then
    begin
      FCloseCalled := True;
      inherited Close;
    end;
  finally
    { on Windows the system has deleted it already }
    if FDelete and not (Windows_ and FDeleteOnClose) then
      try
        OsUnlink(FPath);
      except
        on E: EShutilFileNotFoundError do
          ;
      end;
  end;
end;

{ deletes the file too, if it was asked for }
procedure TTemporaryFileWrapper.Close;
begin
  if FCloseCalled then
    Exit;
  FCloseCalled := True;
  try
    inherited Close;
  finally
    if FDelete and FDeleteOnClose then
      CloserCleanup;
  end;
end;

function TTemporaryFileWrapper.NameKind: TTempNameKind;
begin
  Result := tnStr;
end;

function TTemporaryFileWrapper.Name: string;
begin
  Result := FPath;
end;

function TTemporaryFileWrapper.EnterContext: TTempFileIO;
begin
  inherited EnterContext;
  Result := Self;
end;

procedure TTemporaryFileWrapper.ExitContext;
begin
  { self.file.__exit__() closes the file; then the closer cleans up }
  try
    inherited Close;
  finally
    CloserCleanup;
  end;
end;

destructor TTemporaryFileWrapper.Destroy;
begin
  { not if the constructor failed }
  if FFile <> nil then
    try
      CloserCleanup;
    except
      on E: Exception do
        ; { a finalizer has nobody to tell }
    end;
  inherited Destroy;
end;

function NamedTemporaryFile(const AMode: string = 'w+b';
  Buffering: Integer = -1; const AEncoding: string = TempNone;
  const ANewline: string = TempNone; const Suffix: string = TempNone;
  const Prefix: string = TempNone; const Dir: string = TempNone;
  Delete: Boolean = True; const AErrors: string = TempNone;
  DeleteOnClose: Boolean = True): TTemporaryFileWrapper;
var
  Opener: TTempOpener;
  F: TIOBase;
begin
  Opener := TTempOpener.Create;
  F := nil;
  try
    Opener.Prefix := Prefix;
    Opener.Suffix := Suffix;
    Opener.Dir := Dir;
    SanitizeParams(Opener.Prefix, Opener.Suffix, Opener.Dir);
    {$IFDEF WINDOWS}
    Opener.Temporary := Delete and DeleteOnClose;
    {$ENDIF}
    try
      { a wrong mode is found before the file is made }
      F := OpenWith(Opener.Dir, AMode, Buffering, AEncoding, AErrors,
        ANewline, @Opener.Named);
      RawOf(F).SetName(Opener.Name);
      Result := TTemporaryFileWrapper.Create(F, tnStr);
      Result.FPath := Opener.Name;
      Result.FDelete := Delete;
      Result.FDeleteOnClose := DeleteOnClose;
    { leave no file behind after an error }
    except
      if Opener.HaveName and not Opener.Temporary then
        OsUnlink(Opener.Name);
      raise;
    end;
  finally
    Opener.Free;
  end;
end;

{ becomes False when the system does not know O_TMPFILE }
{$IFDEF LINUX}
var
  OTmpfileWorks: Boolean = True;
{$ENDIF}

{ a file without a name, which is gone when it is closed }
function TemporaryFile(const AMode: string = 'w+b';
  Buffering: Integer = -1; const AEncoding: string = TempNone;
  const ANewline: string = TempNone; const Suffix: string = TempNone;
  const Prefix: string = TempNone; const Dir: string = TempNone;
  const AErrors: string = TempNone): TTempFileIO;
{$IFDEF WINDOWS}
begin
  Result := NamedTemporaryFile(AMode, Buffering, AEncoding, ANewline,
    Suffix, Prefix, Dir, True, AErrors, True);
end;
{$ELSE}
var
  Opener: TTempOpener;

  { the name of such a file is its descriptor }
  function Wrap(Method: TIOOpener): TTempFileIO;
  var
    F: TIOBase;
  begin
    F := OpenWith(Opener.Dir, AMode, Buffering, AEncoding, AErrors, ANewline,
      Method);
    RawOf(F).SetName(PtrInt(Opener.Fd));
    Result := TTempFileIO.Create(F, tnInt);
  end;

begin
  Opener := TTempOpener.Create;
  try
    Opener.Prefix := Prefix;
    Opener.Suffix := Suffix;
    Opener.Dir := Dir;
    SanitizeParams(Opener.Prefix, Opener.Suffix, Opener.Dir);
    {$IFDEF LINUX}
    if OTmpfileWorks then
      try
        Exit(Wrap(@Opener.Nameless));
      except
        { the answer of a kernel that does not know the flag }
        on EShutilIsADirectoryError do
          OTmpfileWorks := False;
        { this directory cannot do it }
        on EShutilOSError do
          ;
        on EPyOSError do
          ;
      end;
    {$ENDIF}
    Result := Wrap(@Opener.Unlinked);
  finally
    Opener.Free;
  end;
end;
{$ENDIF}

{ a file in memory that moves to the disk when it gets large }
{ ---- SpooledTemporaryFile ---- }

constructor TSpooledTemporaryFile.Create(MaxSize: Int64 = 0;
  const AMode: string = 'w+b'; Buffering: Integer = -1;
  const AEncoding: string = TempNone; const ANewline: string = TempNone;
  const Suffix: string = TempNone; const Prefix: string = TempNone;
  const Dir: string = TempNone; const AErrors: string = TempNone);
var
  Memory: TBytesIO;
begin
  inherited Create;
  { no file is made yet, only memory }
  Memory := TBytesIO.Create;
  if Pos('b', AMode) > 0 then
    FFile := TTempFileIO.Create(Memory, tnNone)
  else
    try
      FFile := TTempFileIO.Create(TTextIOWrapper.Create(Memory,
        OrEmpty(AEncoding), OrEmpty(AErrors), NewlineArg(ANewline)),
        tnNone);
    except
      Memory.Free;
      raise;
    end;
  FMaxSize := MaxSize;
  FRolled := False;
  { keep the arguments for the real file }
  FMode := AMode;
  FBuffering := Buffering;
  FEncoding := AEncoding;
  FErrors := AErrors;
  FNewline := ANewline;
  FSuffix := Suffix;
  FPrefix := Prefix;
  FDir := Dir;
  FHasArgs := True;
end;

destructor TSpooledTemporaryFile.Destroy;
begin
  FFile.Free;
  inherited Destroy;
end;

{ called after each write }
procedure TSpooledTemporaryFile.Check;
begin
  if FRolled then
    Exit;
  if (FMaxSize <> 0) and (FFile.Tell > FMaxSize) then
    Rollover;
end;

{ moves the contents to a real file and keeps the position }
procedure TSpooledTemporaryFile.Rollover;
var
  Old, NewFile: TTempFileIO;
  Position: Int64;
begin
  if FRolled then
    Exit;
  if not FHasArgs then
    raise ETempAttributeError.Create('''SpooledTemporaryFile'' object has ' +
      'no attribute ''_TemporaryFileArgs''');
  Old := FFile;
  NewFile := Tempfile.TemporaryFile(FMode, FBuffering, FEncoding, FNewline,
    FSuffix, FPrefix, FDir, FErrors);
  FFile := NewFile;
  FHasArgs := False;
  try
    Position := Old.Tell;
    { the position may be one of the numbers that Old has given out }
    NewFile.FCookies := System.Copy(Old.FCookies);
    { the bytes go through as they are, without a new translation }
    NewFile.Bottom.WriteStr(Old.GetValue);
    NewFile.Seek(Position, 0);
  finally
    Old.Free;
  end;
  FRolled := True;
end;

function TSpooledTemporaryFile.Rolled: Boolean;
begin
  Result := FRolled;
end;

function TSpooledTemporaryFile.EnterContext: TSpooledTemporaryFile;
begin
  if FFile.Closed then
    raise ETempValueError.Create('Cannot enter context with closed file');
  Result := Self;
end;

procedure TSpooledTemporaryFile.ExitContext;
begin
  FFile.Close;
end;

procedure TSpooledTemporaryFile.Close;
begin
  FFile.Close;
end;

function TSpooledTemporaryFile.Closed: Boolean;
begin
  Result := FFile.Closed;
end;

function TSpooledTemporaryFile.Encoding: string;
begin
  Result := FFile.Encoding;
end;

function TSpooledTemporaryFile.Errors: string;
begin
  Result := FFile.Errors;
end;

{ a descriptor needs a real file }
function TSpooledTemporaryFile.Fileno: THandle;
begin
  Rollover;
  Result := FFile.Fileno;
end;

procedure TSpooledTemporaryFile.Flush;
begin
  FFile.Flush;
end;

function TSpooledTemporaryFile.Isatty: Boolean;
begin
  Result := FFile.Isatty;
end;

{ the file in memory has no mode, so the argument answers }
function TSpooledTemporaryFile.Mode: string;
begin
  try
    Result := FFile.Mode;
  except
    on E: ETempAttributeError do
    begin
      if not FHasArgs then
        raise ETempAttributeError.Create('''SpooledTemporaryFile'' object ' +
          'has no attribute ''_TemporaryFileArgs''');
      Result := FMode;
    end;
  end;
end;

{ no name before the move }
function TSpooledTemporaryFile.NameKind: TTempNameKind;
begin
  try
    Result := FFile.NameKind;
  except
    on E: ETempAttributeError do
      Result := tnNone;
  end;
end;

function TSpooledTemporaryFile.Name: string;
begin
  if NameKind = tnNone then
    Result := ''
  else
    Result := FFile.Name;
end;

function TSpooledTemporaryFile.Newlines: TStringArray;
begin
  Result := FFile.Newlines;
end;

function TSpooledTemporaryFile.Readable: Boolean;
begin
  Result := FFile.Readable;
end;

function TSpooledTemporaryFile.Read(Size: Int64 = -1): string;
begin
  Result := FFile.Read(Size);
end;

function TSpooledTemporaryFile.Read1(Size: Int64 = -1): string;
begin
  Result := FFile.Read1(Size);
end;

function TSpooledTemporaryFile.ReadInto(Buf: PByte;
  Count: SizeInt): SizeInt;
begin
  Result := FFile.ReadInto(Buf, Count);
end;

function TSpooledTemporaryFile.ReadInto1(Buf: PByte;
  Count: SizeInt): SizeInt;
begin
  Result := FFile.ReadInto1(Buf, Count);
end;

function TSpooledTemporaryFile.Detach: TBinaryIOBase;
begin
  Result := FFile.Detach;
end;

function TSpooledTemporaryFile.ReadLine(Size: Int64 = -1): string;
begin
  Result := FFile.ReadLine(Size);
end;

function TSpooledTemporaryFile.ReadLines(Hint: Int64 = -1): TStringArray;
begin
  Result := FFile.ReadLines(Hint);
end;

function TSpooledTemporaryFile.IterLines: TStringArray;
begin
  Result := FFile.IterLines;
end;

function TSpooledTemporaryFile.Seekable: Boolean;
begin
  Result := FFile.Seekable;
end;

function TSpooledTemporaryFile.Seek(Offset: Int64; Whence: Integer = 0): Int64;
begin
  Result := FFile.Seek(Offset, Whence);
end;

function TSpooledTemporaryFile.Tell: Int64;
begin
  Result := FFile.Tell;
end;

function TSpooledTemporaryFile.Truncate: Int64;
begin
  Result := FFile.Truncate;
end;

{ a larger size than the limit also makes a real file }
function TSpooledTemporaryFile.Truncate(Size: Int64): Int64;
begin
  if Size > FMaxSize then
    Rollover;
  Result := FFile.Truncate(Size);
end;

function TSpooledTemporaryFile.Writable: Boolean;
begin
  Result := FFile.Writable;
end;

function TSpooledTemporaryFile.Write(const S: string): Int64;
var
  F: TTempFileIO;
begin
  F := FFile;
  Result := F.Write(S);
  Check;
end;

{ one by one until the limit is reached, then all the rest at once }
procedure TSpooledTemporaryFile.WriteLines(const Lines: array of string);
var
  I, J: Integer;
  Rest: TStringArray;
begin
  if (FMaxSize = 0) or FRolled then
  begin
    FFile.WriteLines(Lines);
    Exit;
  end;
  for I := 0 to High(Lines) do
  begin
    Write(Lines[I]);
    if FRolled then
    begin
      Rest := nil;
      SetLength(Rest, High(Lines) - I);
      for J := I + 1 to High(Lines) do
        Rest[J - I - 1] := Lines[J];
      FFile.WriteLines(Rest);
      Exit;
    end;
  end;
end;

{ a directory that is deleted with everything in it }
{ ---- TemporaryDirectory ---- }

{ gives the owner all rights, which deleting needs }
procedure ResetPerms(const Path: string);
begin
  { _dont_follow_symlinks(os.chmod, path, 0o700): chmod has no
    follow_symlinks=False on Linux, so links are left alone }
  {$IFDEF WINDOWS}
  OsChmod700(Path);
  {$ELSE}
  if not OsIsLink(Path) then
    OsChmod700(Path);
  {$ENDIF}
end;

procedure TDRmtree(const Name: string; IgnoreErrors: Boolean;
  Repeated: Boolean = False); forward;

{ holds what the closure of _rmtree sees in Python }
type
  TTDOnExc = class
  public
    Name: string;
    IgnoreErrors, Repeated: Boolean;
    procedure OnExc(const FuncName, Path: string; E: Exception);
  end;

{ called for each error while the tree is being deleted }
procedure TTDOnExc.OnExc(const FuncName, Path: string; E: Exception);
var
  Reraise: Exception;
begin
  if E is EShutilPermissionError then
  begin
    { a second failure at the same place: give up }
    if Repeated and (Path = Name) then
    begin
      if IgnoreErrors then
        Exit;
      raise CloneExc(E);
    end;
    Reraise := nil;
    try
      { deleting needs rights on the directory that holds the entry }
      if Path <> Name then
        ResetPerms(HostPath.DirName(Path));
      ResetPerms(Path);
      try
        OsUnlink(Path);
      except
        { a directory after all: delete it as a tree }
        on E2: EShutilIsADirectoryError do
          TDRmtree(Path, IgnoreErrors);
        on E2: EShutilPermissionError do
        begin
          if not OsIsDir(Path) then
          begin
            if not IgnoreErrors then
              Reraise := CloneExc(E2);
          end
          else
            TDRmtree(Path, IgnoreErrors, Path = Name);
        end;
      end;
    except
      on E3: EShutilFileNotFoundError do
        ;
    end;
    { raised here, outside the handler that caught it }
    if Reraise <> nil then
      raise Reraise;
  end
  { already gone, which is what was wanted }
  else if E is EShutilFileNotFoundError then
  else if not IgnoreErrors then
    raise CloneExc(E);
end;

procedure TDRmtree(const Name: string; IgnoreErrors: Boolean;
  Repeated: Boolean = False);
var
  H: TTDOnExc;
begin
  H := TTDOnExc.Create;
  try
    H.Name := Name;
    H.IgnoreErrors := IgnoreErrors;
    H.Repeated := Repeated;
    RmTreeEx(Name, False, @H.OnExc);
  finally
    H.Free;
  end;
end;

{ makes the directory at once }
constructor TTemporaryDirectory.Create(const Suffix: string = TempNone;
  const Prefix: string = TempNone; const Dir: string = TempNone;
  IgnoreCleanupErrors: Boolean = False; ADelete: Boolean = True);
begin
  inherited Create;
  FName := Mkdtemp(Suffix, Prefix, Dir);
  FIgnoreCleanupErrors := IgnoreCleanupErrors;
  FDelete := ADelete;
  FFinalizerAlive := True;
end;

{ the last chance to delete it; errors are not raised here }
destructor TTemporaryDirectory.Destroy;
begin
  { the weakref.finalize: _cleanup(name, ignore_errors, delete) }
  if FFinalizerAlive then
  begin
    FFinalizerAlive := False;
    if FDelete then
      try
        TDRmtree(FName, FIgnoreCleanupErrors);
      except
        on E: Exception do
          ;
      end;
  end;
  inherited Destroy;
end;

procedure TTemporaryDirectory.Cleanup;
var
  WasAlive: Boolean;
begin
  WasAlive := FFinalizerAlive;
  FFinalizerAlive := False;
  { also when it was cleaned up before but exists again }
  if WasAlive or HostPath.Exists(FName) then
    TDRmtree(FName, FIgnoreCleanupErrors);
end;

function TTemporaryDirectory.Repr: string;
begin
  Result := '<TemporaryDirectory ' + PyRepr(FName) + '>';
end;

function TTemporaryDirectory.EnterContext: string;
begin
  Result := FName;
end;

procedure TTemporaryDirectory.ExitContext;
begin
  if FDelete then
    Cleanup;
end;

{ the simple classes and functions this library had first }
{ ---- legacy entry points ---- }

{ makes the file and opens it as a stream }
constructor TNamedTemporaryFile.Create(const Suffix: string = '';
  const Prefix: string = 'tmp'; const Dir: string = '';
  DeleteOnClose: Boolean = True);
var
  H: THandle;
  D: string;
begin
  inherited Create;
  D := Dir;
  if D = '' then
    D := TempNone;
  Mkstemp(Suffix, Prefix, D, False, H, FName);
  OsCloseFd(H);
  FDeleteOnClose := DeleteOnClose;
  FClosed := False;
  FStream := TFileStream.Create(FName, fmOpenReadWrite or fmShareDenyNone);
end;

destructor TNamedTemporaryFile.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TNamedTemporaryFile.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  FreeAndNil(FStream);
  if FDeleteOnClose then
    SysUtils.DeleteFile(FName);
end;

procedure TNamedTemporaryFile.WriteBytes(const Data: TByteArray);
begin
  if Length(Data) > 0 then
    FStream.WriteBuffer(Data[0], Length(Data));
end;

procedure TNamedTemporaryFile.WriteText(const S: string);
begin
  if Length(S) > 0 then
    FStream.WriteBuffer(S[1], Length(S));
end;

{ the position stays where it was }
function TNamedTemporaryFile.ReadAllBytes: TByteArray;
var
  Pos0, N: Int64;
begin
  Result := nil;
  Pos0 := FStream.Position;
  FStream.Seek(0, soFromBeginning);
  N := FStream.Size;
  SetLength(Result, N);
  if N > 0 then
    FStream.ReadBuffer(Result[0], N);
  FStream.Seek(Pos0, soFromBeginning);
end;

procedure TNamedTemporaryFile.Flush;
begin
end;

procedure TNamedTemporaryFile.SeekFromStart(Offset: Int64);
begin
  FStream.Seek(Offset, soFromBeginning);
end;

{ on Unix the file is deleted while it is open }
function TemporaryFileStream: TFileStream;
var
  PathName: string;
  H: THandle;
begin
  Mkstemp(TempNone, TempNone, TempNone, False, H, PathName);
  OsCloseFd(H);
  Result := TFileStream.Create(PathName, fmOpenReadWrite or fmShareDenyNone);
  SysUtils.DeleteFile(PathName);
end;

finalization
  FreeAndNil(NameSequence);
end.
