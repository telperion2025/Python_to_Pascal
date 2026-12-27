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

  The file objects tempfile returns come from io.open(); the parts of
  io they use are translated here as TTempFileIO: io.open's mode
  checks and its choice of FileIO / BufferedRandom / BufferedReader /
  BufferedWriter, BytesIO for SpooledTemporaryFile, and TextIOWrapper
  from Lib/_pyio.py and Modules/_io/textio.c (8192-byte chunks,
  IncrementalNewlineDecoder with newlines, read/readline/seek and the
  tell() cookie algorithm, write translation) over utf-8, latin-1 and
  ascii codecs with the strict, replace and ignore error handlers.
  The class, closed-file and UnsupportedOperation messages are those
  of each io class.

  Documented adaptations:
    - Python None for the str arguments is TempNone (#0); paths are
      str only (bytes paths, gettempdirb and gettempprefixb are not
      ported).
    - Text is UTF-8 Pascal strings; Read/ReadLine sizes count code
      points as in Python. In binary mode the strings carry bytes.
      Writing str to a binary file (and bytes to a text file) is
      not detectable, so those TypeErrors are not ported.
    - The default text encoding (text_encoding(None), the locale's)
      is 'utf-8'. Other encodings raise LookupError.
    - The buffered layer is not emulated: writes reach the file at
      once, so the file read by name shows data CPython would still
      hold in its buffer until flush(). Positions, reads and the
      text layer's read-ahead are as in CPython.
    - A text tell() cookie that carries decoder state (a Python int
      >= 2**64) is returned as an opaque Int64 below TextCookieBase;
      Seek accepts it. Simple cookies are byte positions as in
      CPython.
    - read1/readinto/detach/reconfigure and the ResourceWarnings are
      not ported. File descriptors are THandle values (Windows
      handles there; fileno and TemporaryFile's name return them).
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
  SysUtils, Classes, PyTypes, PyAudit, Shutil, RandomX;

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
  ETempValueError = class(Exception);
  ETempTypeError = class(Exception);
  ETempAttributeError = class(Exception);
  ETempLookupError = class(Exception);
  { io.UnsupportedOperation (an OSError and a ValueError) }
  EUnsupportedOperation = class(EShutilOSError);
  EUnicodeEncodeError = class(ETempValueError);
  EUnicodeDecodeError = class(ETempValueError);

  TTempNameKind = (tnNone, tnStr, tnInt);

  { the io class of a file object }
  TTempIOKind = (ikFileIO, ikBufferedRandom, ikBufferedReader,
    ikBufferedWriter, ikBytesIO);

  TTempEncoding = (teUtf8, teLatin1, teAscii);

  TUcs4Array = array of LongWord;
  TInt64Array = array of Int64;

  { codecs.getincrementaldecoder(enc)(errors), wrapped in an
    IncrementalNewlineDecoder when Universal }
  TTempDecoder = record
    Enc: TTempEncoding;
    EncName: string;
    Errors: string;
    Buffer: RawByteString;       { BufferedIncrementalDecoder.buffer }
    Universal: Boolean;
    Translate: Boolean;
    PendingCR: Boolean;
    SeenNL: Integer;
  end;

  { a decoded tell() cookie }
  TTextCookie = record
    StartPos: Int64;
    DecFlags: Integer;
    BytesToFeed: Int64;
    NeedEof: Boolean;
    CharsToSkip: Int64;
  end;

  { the open() arguments after io.open's checks }
  TTempOpenSpec = record
    Mode: string;
    Buffering: Integer;
    Encoding, Errors, Newline: string;   { TempNone: None }
    Creating, Reading, Writing, Appending, Updating, Text,
      Binary: Boolean;
  end;

  { a file object: FileIO, Buffered*, BytesIO or a TextIOWrapper over
    one of them }
  TTempFileIO = class
  private
    FKind: TTempIOKind;
    FText: Boolean;
    FClosed: Boolean;
    FCanRead, FCanWrite: Boolean;
    FRawMode: string;
    FTextMode: string;
    FHasTextMode: Boolean;
    FFd: THandle;
    FMem: RawByteString;
    FMemPos: Int64;
    FNameKind: TTempNameKind;
    FName: string;
    { TextIOWrapper state }
    FEncoding: string;
    FErrors: string;
    FReadUniversal, FReadTranslate, FWriteTranslate: Boolean;
    FReadNL, FWriteNL: string;
    FHasDecoder: Boolean;
    FDecoder: TTempDecoder;
    FDecoded: TUcs4Array;
    FDecodedUsed: Int64;
    FB2CRatio: Double;
    FHasSnapshot: Boolean;
    FSnapFlags: Integer;
    FSnapInput: RawByteString;
    FTelling: Boolean;
    FCookies: array of TTextCookie;
    { raw layer }
    function RawRead(N: Int64): RawByteString;
    function RawWrite(const B: RawByteString): Int64;
    function RawSeek(Off: Int64; Whence: Integer): Int64;
    function RawTell: Int64;
    function RawTruncate(Size: Int64): Int64;
    procedure RawClose;
    { binary object methods }
    function ClassName_: string;
    function ClosedMsg: string;
    procedure CheckClosedPeriod;
    function BinRead(N: Int64): RawByteString;
    function BinReadLine(Limit: Int64): RawByteString;
    function BinWrite(const B: RawByteString): Int64;
    function BinSeek(Off: Int64; Whence: Integer): Int64;
    function BinTell: Int64;
    function BinTruncate(HasSize: Boolean; Size: Int64): Int64;
    procedure BinFlush;
    function BinReadable: Boolean;
    function BinWritable: Boolean;
    function BinSeekable: Boolean;
    { TextIOWrapper methods }
    procedure SetDecodedChars(const C: TUcs4Array);
    function GetDecodedChars(N: Int64): TUcs4Array;
    function ReadChunk: Boolean;
    function DecoderDecode(const Input: RawByteString;
      Final: Boolean): TUcs4Array;
    procedure DecoderGetState(out Buf: RawByteString; out Flags: Integer);
    procedure DecoderSetState(const Buf: RawByteString; Flags: Integer);
    procedure DecoderReset;
    function BuildCookie(const C: TTextCookie): Int64;
    function TextTell: Int64;
    function TextSeek(Cookie: Int64; Whence: Integer): Int64;
    function TextRead(N: Int64): string;
    function TextReadLine(Limit: Int64): string;
    function TextIterNext: string;
    function TextWrite(const S: string): Int64;
  protected
    FInitialized: Boolean;
  public
    { io.open(fd, mode, ...) after the opener has returned Fd; raises
      (and leaves the caller to close Fd) on the checks io.open makes
      after the raw file exists }
    procedure InitFile(Fd: THandle; const Spec: TTempOpenSpec;
      ANameKind: TTempNameKind; const AName: string);
    { io.BytesIO() or io.TextIOWrapper(io.BytesIO(), ...) }
    procedure InitMemory(const Spec: TTempOpenSpec);
    destructor Destroy; override;
    function Read(Size: Int64 = -1): string;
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
    function NameKind: TTempNameKind;
    { the name attribute: str, or the descriptor for tnInt }
    function Name: string;
    function Encoding: string;
    function Errors: string;
    { the newlines attribute: nil for None, else its items }
    function Newlines: TStringArray;
    function IsText: Boolean;
    function EnterContext: TTempFileIO; virtual;
    procedure ExitContext; virtual;
    { the bytes of a BytesIO (getvalue) }
    function GetValue: RawByteString;
    class function IsCookie(V: Int64): Boolean;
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
    FArgs: TTempOpenSpec;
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

{ io.open's checks before the file is opened }
function ParseOpenSpec(const AMode: string; Buffering: Integer;
  const AEncoding, AErrors, ANewline: string): TTempOpenSpec;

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

function Unsupported(const Msg: string): EUnsupportedOperation;
begin
  Result := EUnsupportedOperation.Create(Msg);
end;

{ the Python name of the exception }
function TempExcName(E: Exception): string;
begin
  if E is EUnsupportedOperation then Exit('UnsupportedOperation');
  if E is EUnicodeEncodeError then Exit('UnicodeEncodeError');
  if E is EUnicodeDecodeError then Exit('UnicodeDecodeError');
  if E is ETempValueError then Exit('ValueError');
  if E is ETempTypeError then Exit('TypeError');
  if E is ETempAttributeError then Exit('AttributeError');
  if E is ETempLookupError then Exit('LookupError');
  Result := ShutilExcName(E);
end;

function PyRepr(const S: string): string;
begin
  Result := ShutilPyRepr(S);
end;

{ text is handled by characters, as Python counts them }
{ ---- str <-> code points ---- }

function Utf8ToUcs4(const S: string): TUcs4Array;
{ bytes that are no valid UTF-8 become U+FFFD }
var
  I, N, K, C: Integer;
  Cp: LongWord;
begin
  Result := nil;
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    C := Ord(S[I]);
    if C < $80 then
    begin
      Cp := C;
      K := 0;
    end
    else if (C and $E0) = $C0 then
    begin
      Cp := C and $1F;
      K := 1;
    end
    else if (C and $F0) = $E0 then
    begin
      Cp := C and $0F;
      K := 2;
    end
    else if (C and $F8) = $F0 then
    begin
      Cp := C and $07;
      K := 3;
    end
    else
    begin
      Cp := $FFFD;
      K := 0;
    end;
    { the sequence is cut off at the end }
    if I + K > Length(S) then
    begin
      Cp := $FFFD;
      K := Length(S) - I;
    end
    else
      while K > 0 do
      begin
        Inc(I);
        Cp := (Cp shl 6) or LongWord(Ord(S[I]) and $3F);
        Dec(K);
      end;
    Inc(I, K + 1);
    Result[N] := Cp;
    Inc(N);
  end;
  SetLength(Result, N);
end;

{ Count characters from Start }
function Ucs4ToUtf8(const A: TUcs4Array; Start, Count: Int64): string;
var
  I: Int64;
  Cp: LongWord;
begin
  Result := '';
  for I := Start to Start + Count - 1 do
  begin
    Cp := A[I];
    if Cp < $80 then
      Result := Result + Chr(Cp)
    else if Cp < $800 then
      Result := Result + Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
    else if Cp < $10000 then
      Result := Result + Chr($E0 or (Cp shr 12)) +
        Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F))
    else
      Result := Result + Chr($F0 or (Cp shr 18)) +
        Chr($80 or ((Cp shr 12) and $3F)) +
        Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
  end;
end;

function UcsAll(const A: TUcs4Array): string;
begin
  Result := Ucs4ToUtf8(A, 0, Length(A));
end;

{ adds B at the end of A }
procedure UcsAppend(var A: TUcs4Array; const B: TUcs4Array);
var
  N, I: Integer;
begin
  N := Length(A);
  SetLength(A, N + Length(B));
  for I := 0 to High(B) do
    A[N + I] := B[I];
end;

{ as a slice in Python: positions past the end are allowed }
function UcsSlice(const A: TUcs4Array; Start, Count: Int64): TUcs4Array;
var
  I: Int64;
begin
  Result := nil;
  if Start > Length(A) then
    Start := Length(A);
  if Count > Length(A) - Start then
    Count := Length(A) - Start;
  if Count < 0 then
    Count := 0;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := A[Start + I];
end;

{ the position of Pat, or -1 }
function UcsFind(const A: TUcs4Array; const Pat: TUcs4Array;
  Start: Int64): Int64;
var
  I, J: Int64;
  Ok: Boolean;
begin
  if Start < 0 then
    Start := 0;
  for I := Start to Int64(Length(A)) - Length(Pat) do
  begin
    Ok := True;
    for J := 0 to High(Pat) do
      if A[I + J] <> Pat[J] then
      begin
        Ok := False;
        Break;
      end;
    if Ok then
      Exit(I);
  end;
  Result := -1;
end;

{ the same for a single character }
function UcsFindCh(const A: TUcs4Array; Ch: LongWord; Start: Int64): Int64;
var
  I: Int64;
begin
  if Start < 0 then
    Start := 0;
  for I := Start to High(A) do
    if A[I] = Ch then
      Exit(I);
  Result := -1;
end;

{ the escape a codec error message uses for one character }
function CharEscape(Cp: LongWord): string;
begin
  if Cp <= $FF then
    Result := '\x' + LowerCase(IntToHex(Cp, 2))
  else if Cp <= $FFFF then
    Result := '\u' + LowerCase(IntToHex(Cp, 4))
  else
    Result := '\U' + LowerCase(IntToHex(Cp, 8));
end;

{ ---- codecs ---- }

{ only the most used codecs; hyphens and blanks count as underscores }
{ codecs.lookup(name).name for the codecs this port has }
function LookupEncoding(const Name: string; out Enc: TTempEncoding;
  out CodecName: string): Boolean;
var
  N: string;
  I: Integer;
begin
  N := LowerCase(Name);
  for I := 1 to Length(N) do
    if N[I] in [' ', '-'] then
      N[I] := '_';
  Result := True;
  if (N = 'utf_8') or (N = 'utf8') or (N = 'u8') or (N = 'utf') or
    (N = 'cp65001') then
  begin
    Enc := teUtf8;
    CodecName := 'utf-8';
  end
  else if (N = 'latin_1') or (N = 'latin1') or (N = 'latin') or
    (N = 'iso_8859_1') or (N = 'iso8859_1') or (N = '8859') or
    (N = 'cp819') or (N = 'l1') then
  begin
    Enc := teLatin1;
    CodecName := 'latin-1';
  end
  else if (N = 'ascii') or (N = 'us_ascii') or (N = '646') or
    (N = 'us') then
  begin
    Enc := teAscii;
    CodecName := 'ascii';
  end
  else
    Result := False;
end;

{ the names that Python knows, though not all of them work here }
function KnownErrorHandler(const Errors: string): Boolean;
begin
  Result := (Errors = 'strict') or (Errors = 'replace') or
    (Errors = 'ignore') or (Errors = 'surrogateescape') or
    (Errors = 'backslashreplace') or (Errors = 'xmlcharrefreplace') or
    (Errors = 'namereplace') or (Errors = 'surrogatepass');
end;

function UnknownHandler(const Errors: string): ETempLookupError;
begin
  Result := ETempLookupError.Create('unknown error handler name ' +
    PyRepr(Errors));
end;

{ only characters above the limit of the codec need the handler }
{ str.encode(codec, errors) for latin-1 / ascii / utf-8 }
function EncodeText(const A: TUcs4Array; Enc: TTempEncoding;
  const CodecName, Errors: string): RawByteString;
var
  I, J, Limit: Int64;
  Cp: LongWord;
  Msg: string;
begin
  Result := '';
  if Enc = teUtf8 then
    Exit(UcsAll(A));
  if Enc = teLatin1 then
    Limit := $FF
  else
    Limit := $7F;
  I := 0;
  while I < Length(A) do
  begin
    Cp := A[I];
    if Cp <= Limit then
    begin
      Result := Result + Chr(Cp);
      Inc(I);
      Continue;
    end;
    { all bad characters in a row are one error, as in Python }
    J := I;
    while (J < Length(A)) and (A[J] > Limit) do
      Inc(J);
    if Errors = 'strict' then
    begin
      if J - I = 1 then
        Msg := Format('''%s'' codec can''t encode character ''%s'' in ' +
          'position %d: ordinal not in range(%d)',
          [CodecName, CharEscape(Cp), I, Limit + 1])
      else
        Msg := Format('''%s'' codec can''t encode characters in ' +
          'position %d-%d: ordinal not in range(%d)',
          [CodecName, I, J - 1, Limit + 1]);
      raise EUnicodeEncodeError.Create(Msg);
    end
    else if Errors = 'replace' then
    begin
      while I < J do
      begin
        Result := Result + '?';
        Inc(I);
      end;
    end
    else if Errors = 'ignore' then
      I := J
    else if KnownErrorHandler(Errors) then
      raise ETempLookupError.Create('error handler ' + PyRepr(Errors) +
        ' is not ported')
    else
      raise UnknownHandler(Errors);
    I := J;
  end;
end;

{ Consumed is less than all when the last character is incomplete }
{ codecs.utf_8_decode(data, errors, final) -> (str, consumed) }
function Utf8Decode(const Data: RawByteString; const Errors: string;
  Final: Boolean; out Consumed: Int64): TUcs4Array;
var
  N, I, Need, K, Start, EndPos: Int64;
  B, Lo, Hi: Integer;
  Cp: LongWord;
  Msg: string;

  { adds one character }
  procedure Emit(C: LongWord);
  begin
    if N >= Length(Result) then
      SetLength(Result, N * 2 + 16);
    Result[N] := C;
    Inc(N);
  end;

  { what Errors says to do with bad bytes }
  { error over Data[Start..EndPos) }
  procedure Fail(const Reason: string);
  begin
    if Errors = 'strict' then
    begin
      if EndPos - Start > 1 then
        Msg := Format('''utf-8'' codec can''t decode bytes in position ' +
          '%d-%d: %s', [Start, EndPos - 1, Reason])
      else
        Msg := Format('''utf-8'' codec can''t decode byte 0x%s in ' +
          'position %d: %s', [LowerCase(IntToHex(Ord(Data[Start + 1]), 2)),
          Start, Reason]);
      raise EUnicodeDecodeError.Create(Msg);
    end
    else if Errors = 'replace' then
      Emit($FFFD)
    else if Errors = 'ignore' then
    else if KnownErrorHandler(Errors) then
      raise ETempLookupError.Create('error handler ' + PyRepr(Errors) +
        ' is not ported')
    else
      raise UnknownHandler(Errors);
  end;

begin
  Result := nil;
  N := 0;
  I := 0;
  Consumed := Length(Data);
  while I < Length(Data) do
  begin
    B := Ord(Data[I + 1]);
    if B < $80 then
    begin
      Emit(B);
      Inc(I);
      Continue;
    end;
    { Lo and Hi bound the second byte, against overlong forms and surrogates }
    Start := I;
    Lo := $80;
    Hi := $BF;
    if (B >= $C2) and (B <= $DF) then
    begin
      Need := 1;
      Cp := B and $1F;
    end
    else if (B >= $E0) and (B <= $EF) then
    begin
      Need := 2;
      Cp := B and $0F;
      if B = $E0 then Lo := $A0;
      if B = $ED then Hi := $9F;
    end
    else if (B >= $F0) and (B <= $F4) then
    begin
      Need := 3;
      Cp := B and $07;
      if B = $F0 then Lo := $90;
      if B = $F4 then Hi := $8F;
    end
    else
    begin
      EndPos := Start + 1;
      Fail('invalid start byte');
      I := EndPos;
      Continue;
    end;
    K := 1;
    { the bytes that follow; stop at the first that does not fit }
    while K <= Need do
    begin
      if Start + K >= Length(Data) then
        Break;
      B := Ord(Data[Start + K + 1]);
      if (B < Lo) or (B > Hi) then
        Break;
      Lo := $80;
      Hi := $BF;
      Cp := (Cp shl 6) or LongWord(B and $3F);
      Inc(K);
    end;
    if K > Need then
    begin
      Emit(Cp);
      I := Start + Need + 1;
      Continue;
    end;
    { cut off: the rest may still come, unless this is the end }
    if Start + K >= Length(Data) then
    begin
      { a valid prefix runs to the end of the data }
      if not Final then
      begin
        Consumed := Start;
        Break;
      end;
      EndPos := Length(Data);
      Fail('unexpected end of data');
      I := EndPos;
      Continue;
    end;
    { ED A0..BF at the very end: a truncated surrogate, kept }
    EndPos := Start + K;
    Fail('invalid continuation byte');
    I := EndPos;
  end;
  SetLength(Result, N);
end;

{ latin-1 takes every byte, ASCII only those below 128 }
function SingleByteDecode(const Data: RawByteString; Enc: TTempEncoding;
  const Errors: string): TUcs4Array;
var
  I, N: Integer;
  B: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Data));
  N := 0;
  for I := 1 to Length(Data) do
  begin
    B := Ord(Data[I]);
    if (Enc = teAscii) and (B >= $80) then
    begin
      if Errors = 'strict' then
        raise EUnicodeDecodeError.Create(Format('''ascii'' codec can''t ' +
          'decode byte 0x%s in position %d: ordinal not in range(128)',
          [LowerCase(IntToHex(B, 2)), I - 1]))
      else if Errors = 'replace' then
      begin
        Result[N] := $FFFD;
        Inc(N);
      end
      else if Errors = 'ignore' then
      else if KnownErrorHandler(Errors) then
        raise ETempLookupError.Create('error handler ' + PyRepr(Errors) +
          ' is not ported')
      else
        raise UnknownHandler(Errors);
      Continue;
    end;
    Result[N] := B;
    Inc(N);
  end;
  SetLength(Result, N);
end;

{ IncrementalNewlineDecoder(inner decoder).decode(input, final) }
function TempDecode(var D: TTempDecoder; const Input: RawByteString;
  Final: Boolean): TUcs4Array;
var
  Data: RawByteString;
  Consumed, I, J, CRLF, CR, LF: Int64;
  O: TUcs4Array;
begin
  { bytes of an incomplete character wait in the buffer }
  if D.Enc = teUtf8 then
  begin
    Data := D.Buffer + Input;
    O := Utf8Decode(Data, D.Errors, Final, Consumed);
    D.Buffer := System.Copy(Data, Consumed + 1, MaxInt);
  end
  else
    O := SingleByteDecode(Input, D.Enc, D.Errors);
  if not D.Universal then
    Exit(O);
  { a CR held back the last time goes in front }
  if D.PendingCR and ((Length(O) > 0) or Final) then
  begin
    SetLength(O, Length(O) + 1);
    for I := High(O) downto 1 do
      O[I] := O[I - 1];
    O[0] := 13;
    D.PendingCR := False;
  end;
  { a CR at the end may be half of a CR LF, so hold it back }
  if (Length(O) > 0) and (O[High(O)] = 13) and not Final then
  begin
    SetLength(O, Length(O) - 1);
    D.PendingCR := True;
  end;
  { count the line ends of each kind, for the newlines attribute }
  CRLF := 0;
  CR := 0;
  LF := 0;
  I := 0;
  while I < Length(O) do
  begin
    if (O[I] = 13) and (I + 1 < Length(O)) and (O[I + 1] = 10) then
    begin
      Inc(CRLF);
      Inc(I, 2);
      Continue;
    end;
    if O[I] = 13 then Inc(CR);
    if O[I] = 10 then Inc(LF);
    Inc(I);
  end;
  if LF > 0 then D.SeenNL := D.SeenNL or 1;
  if CR > 0 then D.SeenNL := D.SeenNL or 2;
  if CRLF > 0 then D.SeenNL := D.SeenNL or 4;
  { turn CR LF and CR into LF, in place }
  if D.Translate and ((CRLF > 0) or (CR > 0)) then
  begin
    J := 0;
    I := 0;
    while I < Length(O) do
    begin
      if (O[I] = 13) and (I + 1 < Length(O)) and (O[I + 1] = 10) then
      begin
        O[J] := 10;
        Inc(J);
        Inc(I, 2);
        Continue;
      end;
      if O[I] = 13 then
        O[J] := 10
      else
        O[J] := O[I];
      Inc(J);
      Inc(I);
    end;
    SetLength(O, J);
  end;
  Result := O;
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

{ ---- TTempFileIO: the raw file / BytesIO ---- }

{ N bytes, or all until the end when N is negative }
function TTempFileIO.RawRead(N: Int64): RawByteString;
var
  Avail: Int64;
  {$IFDEF UNIX}
  Buf: array[0..65535] of Byte;
  R: TSsize;
  Want: Int64;
  {$ENDIF}
  {$IFDEF WINDOWS}
  Buf: array[0..65535] of Byte;
  R: LongInt;
  Want: Int64;
  {$ENDIF}
begin
  Result := '';
  { a file in memory }
  if FKind = ikBytesIO then
  begin
    Avail := Length(FMem) - FMemPos;
    if Avail < 0 then
      Avail := 0;
    if (N < 0) or (N > Avail) then
      N := Avail;
    Result := System.Copy(FMem, FMemPos + 1, N);
    Inc(FMemPos, N);
    Exit;
  end;
  { a system call may give less than was asked for }
  while (N < 0) or (Length(Result) < N) do
  begin
    if N < 0 then
      Want := SizeOf(Buf)
    else
    begin
      Want := N - Length(Result);
      if Want > SizeOf(Buf) then
        Want := SizeOf(Buf);
    end;
    {$IFDEF UNIX}
    R := fpRead(cint(FFd), Buf[0], Want);
    if R < 0 then
      raise OsErrNoFile(LastErrno);
    {$ELSE}
    R := FileRead(FFd, Buf[0], LongInt(Want));
    if R < 0 then
      raise OsErrNoFile(LastErrno);
    {$ENDIF}
    if R = 0 then
      Break;
    SetLength(Result, Length(Result) + R);
    System.Move(Buf[0], Result[Length(Result) - R + 1], R);
  end;
end;

function TTempFileIO.RawWrite(const B: RawByteString): Int64;
var
  Done: Int64;
  {$IFDEF UNIX}
  R: TSsize;
  {$ELSE}
  R: LongInt;
  {$ENDIF}
begin
  Result := Length(B);
  if FKind = ikBytesIO then
  begin
    if Length(B) = 0 then
      Exit;
    { writing past the end fills the gap with zeros }
    if FMemPos > Length(FMem) then
      FMem := FMem + StringOfChar(#0, FMemPos - Length(FMem));
    if FMemPos + Length(B) > Length(FMem) then
      SetLength(FMem, FMemPos + Length(B));
    System.Move(B[1], FMem[FMemPos + 1], Length(B));
    Inc(FMemPos, Length(B));
    Exit;
  end;
  Done := 0;
  { write until all has been taken }
  while Done < Length(B) do
  begin
    {$IFDEF UNIX}
    R := fpWrite(cint(FFd), B[Done + 1], Length(B) - Done);
    {$ELSE}
    R := FileWrite(FFd, B[Done + 1], LongInt(Length(B) - Done));
    {$ENDIF}
    if R < 0 then
      raise OsErrNoFile(LastErrno);
    Inc(Done, R);
  end;
end;

function TTempFileIO.RawSeek(Off: Int64; Whence: Integer): Int64;
begin
  { the rules of BytesIO differ a little from those of files }
  if FKind = ikBytesIO then
  begin
    { BytesIO.seek }
    case Whence of
      0:
        if Off < 0 then
          raise ETempValueError.CreateFmt('negative seek value %d', [Off]);
      1:
        begin
          Off := FMemPos + Off;
          if Off < 0 then
            Off := 0;
        end;
      2:
        begin
          Off := Length(FMem) + Off;
          if Off < 0 then
            Off := 0;
        end;
    else
      raise ETempValueError.CreateFmt('invalid whence (%d, should be 0, ' +
        '1 or 2)', [Whence]);
    end;
    FMemPos := Off;
    Exit(Off);
  end;
  {$IFDEF UNIX}
  Result := fpLseek(cint(FFd), Off, Whence);
  if Result < 0 then
    raise OsErrNoFile(LastErrno);
  { the RTL has no such errors, so check the arguments here }
  {$ELSE}
  if (Whence < 0) or (Whence > 2) then
    raise OsErrNoFile(22);
  if Whence = 1 then
    Result := FileSeek(FFd, Int64(0), 1) + Off
  else if Whence = 2 then
    Result := FileSeek(FFd, Int64(0), 2) + Off
  else
    Result := Off;
  if Result < 0 then
    raise OsErrNoFile(22);
  Result := FileSeek(FFd, Result, 0);
  if Result < 0 then
    raise OsErrNoFile(LastErrno);
  {$ENDIF}
end;

function TTempFileIO.RawTell: Int64;
begin
  if FKind = ikBytesIO then
    Exit(FMemPos);
  Result := RawSeek(0, 1);
end;

{ a file in memory can only get shorter }
function TTempFileIO.RawTruncate(Size: Int64): Int64;
begin
  if FKind = ikBytesIO then
  begin
    if Size < 0 then
      raise ETempValueError.CreateFmt('negative size value %d', [Size]);
    if Size < Length(FMem) then
      SetLength(FMem, Size);
    Exit(Size);
  end;
  if Size < 0 then
    raise OsErrNoFile(22);
  {$IFDEF UNIX}
  if fpFtruncate(cint(FFd), Size) <> 0 then
    raise OsErrNoFile(LastErrno);
  {$ELSE}
  if not FileTruncate(FFd, Size) then
    raise OsErrNoFile(LastErrno);
  {$ENDIF}
  Result := Size;
end;

procedure TTempFileIO.RawClose;
begin
  if FKind <> ikBytesIO then
    OsCloseFd(FFd);
end;

{ each class of Python has its own messages, so FKind decides }
{ ---- the binary classes ---- }

function TTempFileIO.ClassName_: string;
begin
  case FKind of
    ikFileIO: Result := '_io.FileIO';
    ikBufferedRandom: Result := '_io.BufferedRandom';
    ikBufferedReader: Result := '_io.BufferedReader';
    ikBufferedWriter: Result := '_io.BufferedWriter';
  else
    Result := '_io.BytesIO';
  end;
end;

{ the message of the closed check a class makes in its own methods }
function TTempFileIO.ClosedMsg: string;
begin
  if FKind = ikBytesIO then
    Result := 'I/O operation on closed file.'
  else
    Result := 'I/O operation on closed file';
end;

{ IOBase._checkClosed / TextIOWrapper CHECK_CLOSED }
procedure TTempFileIO.CheckClosedPeriod;
begin
  if FClosed then
    raise ETempValueError.Create('I/O operation on closed file.');
end;

{ the checks of the class, then the read }
function TTempFileIO.BinRead(N: Int64): RawByteString;
begin
  case FKind of
    ikFileIO:
      begin
        if FClosed then
          raise ETempValueError.Create(ClosedMsg);
        if not FCanRead then
          raise Unsupported('File not open for reading');
      end;
    ikBufferedRandom, ikBufferedReader:
      if FClosed then
        raise ETempValueError.Create('read of closed file');
    ikBufferedWriter:
      raise Unsupported('read');
    ikBytesIO:
      if FClosed then
        raise ETempValueError.Create(ClosedMsg);
  end;
  Result := RawRead(N);
end;

function TTempFileIO.BinReadLine(Limit: Int64): RawByteString;
var
  C: RawByteString;
begin
  { IOBase.readline reads nothing for size 0 }
  if (Limit = 0) and (FKind in [ikFileIO, ikBufferedWriter]) then
    Exit('');
  case FKind of
    ikFileIO:
      begin
        if FClosed then
          raise ETempValueError.Create(ClosedMsg);
        if not FCanRead then
          raise Unsupported('File not open for reading');
      end;
    ikBufferedRandom, ikBufferedReader:
      if FClosed then
        raise ETempValueError.Create('readline of closed file');
    ikBufferedWriter:
      raise Unsupported('read');
    ikBytesIO:
      if FClosed then
        raise ETempValueError.Create(ClosedMsg);
  end;
  Result := '';
  { byte by byte, so the position is just after the line }
  while (Limit < 0) or (Length(Result) < Limit) do
  begin
    C := RawRead(1);
    if C = '' then
      Break;
    Result := Result + C;
    if C = #10 then
      Break;
  end;
end;

function TTempFileIO.BinWrite(const B: RawByteString): Int64;
begin
  case FKind of
    ikFileIO:
      begin
        if FClosed then
          raise ETempValueError.Create(ClosedMsg);
        if not FCanWrite then
          raise Unsupported('File not open for writing');
      end;
    ikBufferedRandom, ikBufferedWriter:
      if FClosed then
        raise ETempValueError.Create('write to closed file');
    ikBufferedReader:
      raise Unsupported('write');
    ikBytesIO:
      if FClosed then
        raise ETempValueError.Create(ClosedMsg);
  end;
  Result := RawWrite(B);
end;

function TTempFileIO.BinSeek(Off: Int64; Whence: Integer): Int64;
begin
  if FClosed then
    case FKind of
      ikBufferedRandom, ikBufferedReader, ikBufferedWriter:
        raise ETempValueError.Create('seek of closed file');
    else
      raise ETempValueError.Create(ClosedMsg);
    end;
  Result := RawSeek(Off, Whence);
end;

{ a closed file has no position }
function TTempFileIO.BinTell: Int64;
begin
  if FClosed then
    raise ETempValueError.Create(ClosedMsg);
  Result := RawTell;
end;

{ without a size the file ends at the present position }
function TTempFileIO.BinTruncate(HasSize: Boolean; Size: Int64): Int64;
begin
  case FKind of
    ikFileIO:
      begin
        if FClosed then
          raise ETempValueError.Create(ClosedMsg);
        if not FCanWrite then
          raise Unsupported('File not open for writing');
      end;
    ikBufferedRandom, ikBufferedWriter:
      if FClosed then
        raise ETempValueError.Create('truncate of closed file');
    ikBufferedReader:
      begin
        if FClosed then
          raise ETempValueError.Create('truncate of closed file');
        raise Unsupported('truncate');
      end;
    ikBytesIO:
      if FClosed then
        raise ETempValueError.Create(ClosedMsg);
  end;
  if not HasSize then
    Size := RawTell;
  Result := RawTruncate(Size);
end;

{ nothing is buffered here, so only the check is left }
procedure TTempFileIO.BinFlush;
begin
  if FClosed then
    case FKind of
      ikBufferedRandom, ikBufferedWriter:
        raise ETempValueError.Create('flush of closed file');
    else
      raise ETempValueError.Create('I/O operation on closed file.');
    end;
end;

{ a writer answers without looking whether it is closed }
function TTempFileIO.BinReadable: Boolean;
begin
  if FKind = ikBufferedWriter then
    Exit(False);
  if FClosed then
    raise ETempValueError.Create(ClosedMsg);
  Result := FCanRead;
end;

function TTempFileIO.BinWritable: Boolean;
begin
  if FKind = ikBufferedReader then
    Exit(False);
  if FClosed then
    raise ETempValueError.Create(ClosedMsg);
  Result := FCanWrite;
end;

function TTempFileIO.BinSeekable: Boolean;
begin
  if FClosed then
    raise ETempValueError.Create(ClosedMsg);
  Result := True;
end;

{ a port of TextIOWrapper, with the names of its C code }
{ ---- TextIOWrapper ---- }

{ the characters that were read but not yet given out }
procedure TTempFileIO.SetDecodedChars(const C: TUcs4Array);
begin
  FDecoded := C;
  FDecodedUsed := 0;
end;

{ N characters of them, or all }
function TTempFileIO.GetDecodedChars(N: Int64): TUcs4Array;
begin
  if N < 0 then
    N := Int64(Length(FDecoded)) - FDecodedUsed;
  Result := UcsSlice(FDecoded, FDecodedUsed, N);
  Inc(FDecodedUsed, Length(Result));
end;

function TTempFileIO.DecoderDecode(const Input: RawByteString;
  Final: Boolean): TUcs4Array;
begin
  Result := TempDecode(FDecoder, Input, Final);
end;

{ the state is the waiting bytes and whether a CR is held back }
procedure TTempFileIO.DecoderGetState(out Buf: RawByteString;
  out Flags: Integer);
begin
  Buf := FDecoder.Buffer;
  Flags := 0;
  if FDecoder.Universal then
  begin
    Flags := Flags shl 1;
    if FDecoder.PendingCR then
      Flags := Flags or 1;
  end;
end;

procedure TTempFileIO.DecoderSetState(const Buf: RawByteString;
  Flags: Integer);
begin
  if FDecoder.Universal then
  begin
    FDecoder.PendingCR := (Flags and 1) <> 0;
    Flags := Flags shr 1;
  end;
  FDecoder.Buffer := Buf;
end;

{ as new, before the start of the file is read again }
procedure TTempFileIO.DecoderReset;
begin
  FDecoder.SeenNL := 0;
  FDecoder.PendingCR := False;
  FDecoder.Buffer := '';
end;

{ reads and decodes the next 8192 bytes; False at the end }
{ textiowrapper_read_chunk }
function TTempFileIO.ReadChunk: Boolean;
var
  DecBuffer, Input: RawByteString;
  DecFlags: Integer;
  Eof: Boolean;
  D: TUcs4Array;
begin
  if not FHasDecoder then
    raise Unsupported('not readable');
  DecFlags := 0;
  DecBuffer := '';
  { what came before, so that Tell can find its way back }
  if FTelling then
    DecoderGetState(DecBuffer, DecFlags);
  Input := BinRead(8192);
  Eof := Input = '';
  D := DecoderDecode(Input, Eof);
  SetDecodedChars(D);
  if Length(D) > 0 then
    { bytes for each character, a guess that TextTell starts with }
    FB2CRatio := Length(Input) / Length(D)
  else
    FB2CRatio := 0.0;
  if Length(D) > 0 then
    Eof := False;
  if FTelling then
  begin
    FHasSnapshot := True;
    FSnapFlags := DecFlags;
    FSnapInput := DecBuffer + Input;
  end;
  Result := not Eof;
end;

{ a text position is a byte position, or a number for a stored record }
class function TTempFileIO.IsCookie(V: Int64): Boolean;
begin
  Result := V < TextCookieBase + (Int64(1) shl 31);
end;

{ simple positions stay plain numbers }
function TTempFileIO.BuildCookie(const C: TTextCookie): Int64;
begin
  if (C.DecFlags = 0) and (C.BytesToFeed = 0) and (not C.NeedEof) and
    (C.CharsToSkip = 0) then
    Exit(C.StartPos);
  SetLength(FCookies, Length(FCookies) + 1);
  FCookies[High(FCookies)] := C;
  Result := TextCookieBase + High(FCookies);
end;

{ the byte position behind the characters that were given out }
function TTempFileIO.TextTell: Int64;
var
  Cookie: TTextCookie;
  Pos0, CharsToSkip, CharsDecoded, SkipBytes, SkipBack, N, I: Int64;
  SavedBuf, DecBuffer: RawByteString;
  SavedFlags, DecFlags: Integer;
  SavedNL: Integer;
  SavedPending: Boolean;

  procedure SetStateFromCookie;
  begin
    DecoderSetState('', Cookie.DecFlags);
  end;

begin
  CheckClosedPeriod;
  if not FTelling then
    raise EShutilOSError.Create('telling position disabled by next() call');
  BinFlush;
  Pos0 := BinTell;
  { nothing was read since the last seek or write }
  if (not FHasDecoder) or (not FHasSnapshot) then
    Exit(Pos0);
  FillChar(Cookie, SizeOf(Cookie), 0);
  Cookie.StartPos := Pos0 - Length(FSnapInput);
  Cookie.DecFlags := FSnapFlags;
  { none of the chunk is used yet: its start is the answer }
  if FDecodedUsed = 0 then
    Exit(BuildCookie(Cookie));
  CharsToSkip := FDecodedUsed;
  DecoderGetState(SavedBuf, SavedFlags);
  SavedNL := FDecoder.SeenNL;
  SavedPending := FDecoder.PendingCR;
  { decode parts of the chunk again to see how far they reach }
  try
    SkipBytes := Trunc(FB2CRatio * CharsToSkip);
    SkipBack := 1;
    while SkipBytes > 0 do
    begin
      SetStateFromCookie;
      CharsDecoded := Length(DecoderDecode(System.Copy(FSnapInput, 1, SkipBytes),
        False));
      if CharsDecoded <= CharsToSkip then
      begin
        DecoderGetState(DecBuffer, DecFlags);
        { a point between two characters is safe to start from }
        if Length(DecBuffer) = 0 then
        begin
          Cookie.DecFlags := DecFlags;
          Dec(CharsToSkip, CharsDecoded);
          Break;
        end;
        Dec(SkipBytes, Length(DecBuffer));
        SkipBack := 1;
      end
      { too far: go back, in growing steps }
      else
      begin
        Dec(SkipBytes, SkipBack);
        SkipBack := SkipBack * 2;
      end;
    end;
    if SkipBytes <= 0 then
    begin
      SkipBytes := 0;
      SetStateFromCookie;
    end;
    Inc(Cookie.StartPos, SkipBytes);
    Cookie.CharsToSkip := CharsToSkip;
    { the rest is decoded byte by byte up to the wanted character }
    if CharsToSkip <> 0 then
    begin
      CharsDecoded := 0;
      I := SkipBytes;
      while I < Length(FSnapInput) do
      begin
        N := Length(DecoderDecode(FSnapInput[I + 1], False));
        Inc(CharsDecoded, N);
        Inc(Cookie.BytesToFeed);
        DecoderGetState(DecBuffer, DecFlags);
        { another safe point on the way }
        if (Length(DecBuffer) = 0) and (CharsDecoded <= CharsToSkip) then
        begin
          Inc(Cookie.StartPos, Cookie.BytesToFeed);
          Dec(CharsToSkip, CharsDecoded);
          Cookie.DecFlags := DecFlags;
          Cookie.BytesToFeed := 0;
          CharsDecoded := 0;
        end;
        if CharsDecoded >= CharsToSkip then
          Break;
        Inc(I);
      end;
      { only the end of the input gives the last characters }
      if I >= Length(FSnapInput) then
      begin
        Inc(CharsDecoded, Length(DecoderDecode('', True)));
        Cookie.NeedEof := True;
        if CharsDecoded < CharsToSkip then
          raise EShutilOSError.Create(
            'can''t reconstruct logical file position');
      end;
    end;
  { the decoder must not notice any of this }
  finally
    DecoderSetState(SavedBuf, SavedFlags);
    FDecoder.SeenNL := SavedNL;
    FDecoder.PendingCR := SavedPending;
  end;
  Cookie.CharsToSkip := CharsToSkip;
  Result := BuildCookie(Cookie);
end;

function TTempFileIO.TextSeek(Cookie: Int64; Whence: Integer): Int64;
var
  C: TTextCookie;
  Input: RawByteString;
begin
  CheckClosedPeriod;
  { only a seek by 0 from the present position is allowed }
  if Whence = 1 then
  begin
    if Cookie <> 0 then
      raise Unsupported('can''t do nonzero cur-relative seeks');
    Cookie := TextTell;
    Whence := 0;
  end
  { and only to the very end }
  else if Whence = 2 then
  begin
    if Cookie <> 0 then
      raise Unsupported('can''t do nonzero end-relative seeks');
    Flush;
    SetDecodedChars(nil);
    FHasSnapshot := False;
    if FHasDecoder then
      DecoderReset;
    Exit(BinSeek(0, 2));
  end;
  if Whence <> 0 then
    raise ETempValueError.CreateFmt('invalid whence (%d, should be 0, 1 ' +
      'or 2)', [Whence]);
  { look up the record of a position that is no plain number }
  if IsCookie(Cookie) and (Cookie - TextCookieBase >= 0) and
    (Cookie - TextCookieBase < Length(FCookies)) then
    C := FCookies[Cookie - TextCookieBase]
  else
  begin
    if Cookie < 0 then
      raise ETempValueError.CreateFmt('negative seek position %d',
        [Cookie]);
    FillChar(C, SizeOf(C), 0);
    C.StartPos := Cookie;
  end;
  { go to the start point, then decode and skip up to the position }
  Flush;
  BinSeek(C.StartPos, 0);
  SetDecodedChars(nil);
  FHasSnapshot := False;
  if FHasDecoder then
  begin
    if (C.StartPos = 0) and (C.DecFlags = 0) then
      DecoderReset
    else
      DecoderSetState('', C.DecFlags);
  end;
  if C.CharsToSkip <> 0 then
  begin
    Input := BinRead(C.BytesToFeed);
    FHasSnapshot := True;
    FSnapFlags := C.DecFlags;
    FSnapInput := Input;
    SetDecodedChars(DecoderDecode(Input, C.NeedEof));
    if Length(FDecoded) < C.CharsToSkip then
      raise EShutilOSError.Create('can''t restore logical file position');
    FDecodedUsed := C.CharsToSkip;
  end
  else
  begin
    FHasSnapshot := True;
    FSnapFlags := C.DecFlags;
    FSnapInput := '';
  end;
  Result := Cookie;
end;

{ N characters, or all when N is negative }
function TTempFileIO.TextRead(N: Int64): string;
var
  Bytes: RawByteString;
  R, D: TUcs4Array;
  Remaining: Int64;
begin
  CheckClosedPeriod;
  if not FHasDecoder then
    raise Unsupported('not readable');
  if N < 0 then
  begin
    { all: the rest of the chunk and the rest of the file }
    Bytes := BinRead(-1);
    D := DecoderDecode(Bytes, True);
    R := GetDecodedChars(-1);
    UcsAppend(R, D);
    if FHasSnapshot then
    begin
      SetDecodedChars(nil);
      FHasSnapshot := False;
    end;
    Exit(UcsAll(R));
  end;
  R := GetDecodedChars(N);
  Remaining := N - Length(R);
  while Remaining > 0 do
  begin
    if not ReadChunk then
      Break;
    D := GetDecodedChars(Remaining);
    UcsAppend(R, D);
    Dec(Remaining, Length(D));
  end;
  Result := UcsAll(R);
end;

{ _PyIO_find_line_ending over Line[Start..EndAt): the position after the
  line ending relative to Start, or -1 with Consumed }
function FindLineEnding(Translated, Universal: Boolean;
  const ReadNL: TUcs4Array; const Line: TUcs4Array; Start, EndAt: Int64;
  out Consumed: Int64): Int64;
var
  Len_, S, I, E, Pos_: Int64;
  Ch: LongWord;

  { behind the end there is a zero, as in a C string }
  function At(K: Int64): LongWord;
  begin
    if K < Length(Line) then
      Result := Line[K]
    else
      Result := 0;
  end;

begin
  Consumed := 0;
  Len_ := EndAt - Start;
  { all line ends are LF already }
  if Translated then
  begin
    Pos_ := UcsFindCh(Line, 10, Start);
    if (Pos_ >= 0) and (Pos_ < EndAt) then
      Exit(Pos_ - Start + 1);
    Consumed := Len_;
    Exit(-1);
  end;
  { any of the three line ends, which stay as they are }
  if Universal then
  begin
    S := Start;
    while True do
    begin
      while (S < EndAt) and (Line[S] > 13) do
        Inc(S);
      if S >= EndAt then
      begin
        Consumed := Len_;
        Exit(-1);
      end;
      Ch := Line[S];
      Inc(S);
      if Ch = 10 then
        Exit(S - Start);
      if Ch = 13 then
      begin
        if At(S) = 10 then
          Exit(S - Start + 1)
        else
          Exit(S - Start);
      end;
    end;
  end;
  { one given character }
  if Length(ReadNL) = 1 then
  begin
    Pos_ := UcsFindCh(Line, ReadNL[0], Start);
    if (Pos_ >= 0) and (Pos_ < EndAt) then
      Exit(Pos_ - Start + 1);
    Consumed := Len_;
    Exit(-1);
  end;
  { a given pair: CR LF }
  S := Start;
  E := EndAt - (Length(ReadNL) - 1);
  if E < S then
    E := S;
  while S < E do
  begin
    Pos_ := UcsFindCh(Line, ReadNL[0], S);
    if (Pos_ < 0) or (Pos_ >= EndAt) or (Pos_ >= E) then
      Break;
    I := 1;
    while I < Length(ReadNL) do
    begin
      if At(Pos_ + I) <> ReadNL[I] then
        Break;
      Inc(I);
    end;
    if I = Length(ReadNL) then
      Exit(Pos_ - Start + Length(ReadNL));
    S := Pos_ + 1;
  end;
  { a CR at the very end may be the start of a pair }
  Pos_ := UcsFindCh(Line, ReadNL[0], E);
  if (Pos_ < 0) or (Pos_ >= EndAt) then
    Consumed := Len_
  else
    Consumed := Pos_ - Start;
  Result := -1;
end;

{ _textiowrapper_readline (Modules/_io/textio.c) }
{ collects pieces of a line from one or more chunks }
function TTempFileIO.TextReadLine(Limit: Int64): string;
var
  Line, Remaining, Chunks, NL: TUcs4Array;
  HasLine, HasRemaining, Res: Boolean;
  Start, EndPos, Chunked, OffsetToBuffer, Consumed, LineLen, R: Int64;
begin
  CheckClosedPeriod;
  NL := Utf8ToUcs4(FReadNL);
  Chunked := 0;
  Chunks := nil;
  Remaining := nil;
  HasRemaining := False;
  HasLine := False;
  Line := nil;
  Start := 0;
  EndPos := 0;
  OffsetToBuffer := 0;
  while True do
  begin
    { get characters if there are none }
    Res := True;
    while Length(FDecoded) = 0 do
    begin
      Res := ReadChunk;
      if not Res then
        Break;
    end;
    { the end of the file }
    if not Res then
    begin
      SetDecodedChars(nil);
      FHasSnapshot := False;
      Start := 0;
      EndPos := 0;
      OffsetToBuffer := 0;
      Break;
    end;
    { go on in the chunk, or put the rest of the last one in front }
    if not HasRemaining then
    begin
      Line := System.Copy(FDecoded);
      Start := FDecodedUsed;
      OffsetToBuffer := 0;
    end
    else
    begin
      Line := System.Copy(Remaining);
      UcsAppend(Line, FDecoded);
      Start := 0;
      OffsetToBuffer := Length(Remaining);
      Remaining := nil;
      HasRemaining := False;
    end;
    HasLine := True;
    LineLen := Length(Line);
    R := FindLineEnding(FReadTranslate, FReadUniversal, NL, Line, Start,
      LineLen, Consumed);
    if R >= 0 then
    begin
      EndPos := R + Start;
      { the limit cuts the line }
      if (Limit >= 0) and ((EndPos - Start) + Chunked >= Limit) then
        EndPos := Start + Limit - Chunked;
      Break;
    end;
    EndPos := Consumed + Start;
    if (Limit >= 0) and ((EndPos - Start) + Chunked >= Limit) then
    begin
      EndPos := Start + Limit - Chunked;
      Break;
    end;
    { no line end yet: keep this piece }
    if EndPos > Start then
    begin
      UcsAppend(Chunks, UcsSlice(Line, Start, EndPos - Start));
      Inc(Chunked, EndPos - Start);
    end;
    { the last character may belong to a line end, so look again }
    if EndPos < LineLen then
    begin
      Remaining := UcsSlice(Line, EndPos, LineLen - EndPos);
      HasRemaining := True;
    end;
    HasLine := False;
    Line := nil;
    SetDecodedChars(nil);
  end;
  if HasLine then
  begin
    { the next read goes on here }
    FDecodedUsed := EndPos - OffsetToBuffer;
    Line := UcsSlice(Line, Start, EndPos - Start);
  end;
  if HasRemaining then
    UcsAppend(Chunks, Remaining);
  if HasLine then
    UcsAppend(Chunks, Line);
  Result := UcsAll(Chunks);
end;

{ the number of characters, not of bytes }
function TTempFileIO.TextWrite(const S: string): Int64;
var
  A, T: TUcs4Array;
  NL: TUcs4Array;
  I, J: Integer;
  Enc: TTempEncoding;
  CodecName: string;
begin
  CheckClosedPeriod;
  if not FCanWrite then
    raise Unsupported('not writable');
  A := Utf8ToUcs4(S);
  Result := Length(A);
  T := A;
  { replace LF by the line end that was asked for }
  if FWriteTranslate and (FWriteNL <> '') and (FWriteNL <> #10) and
    (UcsFindCh(A, 10, 0) >= 0) then
  begin
    NL := Utf8ToUcs4(FWriteNL);
    T := nil;
    for I := 0 to High(A) do
      if A[I] = 10 then
        for J := 0 to High(NL) do
        begin
          SetLength(T, Length(T) + 1);
          T[High(T)] := NL[J];
        end
      else
      begin
        SetLength(T, Length(T) + 1);
        T[High(T)] := A[I];
      end;
  end;
  LookupEncoding(FEncoding, Enc, CodecName);
  BinWrite(EncodeText(T, Enc, CodecName, FErrors));
  { what was read ahead is no longer valid }
  SetDecodedChars(nil);
  FHasSnapshot := False;
  if FHasDecoder then
    DecoderReset;
end;

{ ---- TTempFileIO: set-up ---- }

{ the checks of open(), before a file is made }
function ParseOpenSpec(const AMode: string; Buffering: Integer;
  const AEncoding, AErrors, ANewline: string): TTempOpenSpec;
var
  I: Integer;
  C: Char;
begin
  Result := Default(TTempOpenSpec);
  Result.Mode := AMode;
  Result.Buffering := Buffering;
  Result.Encoding := AEncoding;
  Result.Errors := AErrors;
  Result.Newline := ANewline;
  { _io_open_impl }
  for I := 1 to Length(AMode) do
  begin
    C := AMode[I];
    { each letter once, and only those that are known }
    if (Pos(C, 'rwxabt+') = 0) or (Pos(C, System.Copy(AMode, I + 1, MaxInt)) > 0)
    then
      raise ETempValueError.Create('invalid mode: ' + PyRepr(AMode));
    case C of
      'x': Result.Creating := True;
      'r': Result.Reading := True;
      'w': Result.Writing := True;
      'a': Result.Appending := True;
      '+': Result.Updating := True;
      't': Result.Text := True;
      'b': Result.Binary := True;
    end;
  end;
  if Result.Text and Result.Binary then
    raise ETempValueError.Create('can''t have text and binary mode at once');
  if Ord(Result.Creating) + Ord(Result.Reading) + Ord(Result.Writing) +
    Ord(Result.Appending) > 1 then
    raise ETempValueError.Create(
      'must have exactly one of create/read/write/append mode');
  if Result.Binary and (AEncoding <> TempNone) then
    raise ETempValueError.Create(
      'binary mode doesn''t take an encoding argument');
  if Result.Binary and (AErrors <> TempNone) then
    raise ETempValueError.Create(
      'binary mode doesn''t take an errors argument');
  if Result.Binary and (ANewline <> TempNone) then
    raise ETempValueError.Create(
      'binary mode doesn''t take a newline argument');
  { FileIO's own mode parse }
  if Ord(Result.Creating) + Ord(Result.Reading) + Ord(Result.Writing) +
    Ord(Result.Appending) <> 1 then
    raise ETempValueError.Create('Must have exactly one of ' +
      'create/read/write/append mode and at most one plus');
end;

{ the newline argument decides both reading and writing }
{ TextIOWrapper.__init__ (newline check, codec lookup) }
procedure SetupText(Obj: TTempFileIO; const Spec: TTempOpenSpec);
var
  Enc: TTempEncoding;
  CodecName, Nl: string;
begin
  Nl := Spec.Newline;
  if (Nl <> TempNone) and (Nl <> '') and (Nl <> #10) and (Nl <> #13) and
    (Nl <> #13#10) then
    raise ETempValueError.Create('illegal newline value: ' + Nl);
  if Spec.Encoding = TempNone then
    Obj.FEncoding := 'utf-8'
  else
    Obj.FEncoding := Spec.Encoding;
  if not LookupEncoding(Obj.FEncoding, Enc, CodecName) then
    raise ETempLookupError.Create('unknown encoding: ' + Obj.FEncoding);
  if Spec.Errors = TempNone then
    Obj.FErrors := 'strict'
  else
    Obj.FErrors := Spec.Errors;
  Obj.FText := True;
  { None: accept all and translate; empty: accept all, translate nothing }
  Obj.FReadUniversal := (Nl = TempNone) or (Nl = '');
  Obj.FReadTranslate := Nl = TempNone;
  if Nl = TempNone then
    Obj.FReadNL := ''
  else
    Obj.FReadNL := Nl;
  Obj.FWriteTranslate := Nl <> '';
  Obj.FWriteNL := '';
  if (not Obj.FReadUniversal) and (Nl <> #10) then
    Obj.FWriteNL := Nl;
  {$IFDEF WINDOWS}
  if Obj.FReadUniversal then
    Obj.FWriteNL := #13#10;
  {$ENDIF}
  Obj.FHasDecoder := Obj.FCanRead;
  Obj.FDecoder := Default(TTempDecoder);
  Obj.FDecoder.Enc := Enc;
  Obj.FDecoder.EncName := CodecName;
  Obj.FDecoder.Errors := Obj.FErrors;
  Obj.FDecoder.Universal := Obj.FReadUniversal;
  Obj.FDecoder.Translate := Obj.FReadTranslate;
  Obj.FTelling := True;
end;

{ takes over an open descriptor }
procedure TTempFileIO.InitFile(Fd: THandle; const Spec: TTempOpenSpec;
  ANameKind: TTempNameKind; const AName: string);
begin
  FFd := Fd;
  FNameKind := ANameKind;
  FName := AName;
  FCanRead := Spec.Reading or Spec.Updating;
  FCanWrite := Spec.Writing or Spec.Appending or Spec.Creating or
    Spec.Updating;
  { the mode that the raw file shows }
  if Spec.Creating then
    FRawMode := 'xb'
  else if Spec.Appending then
    FRawMode := 'ab'
  else if FCanRead and FCanWrite then
    FRawMode := 'rb'
  else if FCanRead then
    FRawMode := 'rb'
  else
    FRawMode := 'wb';
  if Spec.Updating then
    FRawMode := FRawMode + '+';
  FKind := ikFileIO;
  if Spec.Appending then
    RawSeek(0, 2);
  { the class depends on the buffering and the mode }
  if Spec.Buffering = 0 then
  begin
    if not Spec.Binary then
      raise ETempValueError.Create('can''t have unbuffered text I/O');
  end
  else if Spec.Updating then
    FKind := ikBufferedRandom
  else if Spec.Creating or Spec.Writing or Spec.Appending then
    FKind := ikBufferedWriter
  else
    FKind := ikBufferedReader;
  if not Spec.Binary then
  begin
    SetupText(Self, Spec);
    FTextMode := Spec.Mode;
    FHasTextMode := True;
  end;
  FInitialized := True;
end;

{ SpooledTemporaryFile starts in memory }
procedure TTempFileIO.InitMemory(const Spec: TTempOpenSpec);
begin
  FKind := ikBytesIO;
  FCanRead := True;
  FCanWrite := True;
  FMem := '';
  FMemPos := 0;
  FNameKind := tnNone;
  if not (Pos('b', Spec.Mode) > 0) then
    SetupText(Self, Spec);
  FInitialized := True;
end;

{ closes the file, but raises nothing }
destructor TTempFileIO.Destroy;
begin
  if FInitialized and not FClosed then
  begin
    FClosed := True;
    try
      RawClose;
    except
      on E: Exception do
        ;
    end;
  end;
  inherited Destroy;
end;

{ each of them picks the text or the binary way }
{ ---- TTempFileIO: the Python methods ---- }

function TTempFileIO.Read(Size: Int64 = -1): string;
begin
  if FText then
    Result := TextRead(Size)
  else
    Result := BinRead(Size);
end;

function TTempFileIO.ReadLine(Size: Int64 = -1): string;
begin
  if FText then
    Result := TextReadLine(Size)
  else
    Result := BinReadLine(Size);
end;

{ textiowrapper_iternext: '' at the end }
function TTempFileIO.TextIterNext: string;
begin
  { iterating turns off tell() until the end is reached }
  FTelling := False;
  Result := TextReadLine(-1);
  if Result = '' then
  begin
    FHasSnapshot := False;
    FTelling := True;
  end;
end;

function TTempFileIO.IterLines: TStringArray;
var
  L: string;
begin
  Result := nil;
  CheckClosedPeriod;
  while True do
  begin
    if FText then
    begin
      { textiowrapper_iternext }
      L := TextIterNext;
      if L = '' then
        Break;
    end
    else
    begin
      L := BinReadLine(-1);
      if L = '' then
        Break;
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := L;
  end;
end;

function TTempFileIO.ReadLines(Hint: Int64 = -1): TStringArray;
var
  L: string;
  N, Len_: Int64;
begin
  { no hint: all lines }
  if Hint <= 0 then
    Exit(IterLines);
  Result := nil;
  CheckClosedPeriod;
  N := 0;
  while True do
  begin
    if FText then
    begin
      L := TextIterNext;
      if L = '' then
        Break;
      Len_ := Length(Utf8ToUcs4(L));
    end
    else
    begin
      L := BinReadLine(-1);
      if L = '' then
        Break;
      Len_ := Length(L);
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := L;
    { the two classes count a little differently }
    if (FKind = ikBytesIO) and not FText then
    begin
      { BytesIO.readlines }
      Inc(N, Len_);
      if N >= Hint then
        Break;
    end
    else
    begin
      { IOBase.readlines }
      if Len_ > Hint - N then
        Break;
      Inc(N, Len_);
    end;
  end;
end;

function TTempFileIO.Write(const S: string): Int64;
begin
  if FText then
    Result := TextWrite(S)
  else
    Result := BinWrite(S);
end;

procedure TTempFileIO.WriteLines(const Lines: array of string);
var
  I: Integer;
begin
  CheckClosedPeriod;
  for I := 0 to High(Lines) do
    Write(Lines[I]);
end;

{ text files take only positions that Tell has given }
function TTempFileIO.Seek(Offset: Int64; Whence: Integer = 0): Int64;
begin
  if FText then
    Result := TextSeek(Offset, Whence)
  else
    Result := BinSeek(Offset, Whence);
end;

function TTempFileIO.Tell: Int64;
begin
  if FText then
    Result := TextTell
  else
    Result := BinTell;
end;

function TTempFileIO.Truncate: Int64;
begin
  { write out first, so that the position is right }
  if FText then
  begin
    Flush;
    Result := BinTruncate(False, 0);
  end
  else
    Result := BinTruncate(False, 0);
end;

function TTempFileIO.Truncate(Size: Int64): Int64;
begin
  if FText then
    Flush;
  Result := BinTruncate(True, Size);
end;

procedure TTempFileIO.Flush;
begin
  if FText then
  begin
    CheckClosedPeriod;
    FTelling := True;
  end;
  BinFlush;
end;

{ a second close does nothing }
procedure TTempFileIO.Close;
begin
  if FClosed then
    Exit;
  try
    if FText then
      Flush;
  finally
    FClosed := True;
    RawClose;
  end;
end;

function TTempFileIO.Closed: Boolean;
begin
  Result := FClosed;
{ these ask the binary layer, also for text files }
end;

function TTempFileIO.Readable: Boolean;
begin
  Result := BinReadable;
end;

function TTempFileIO.Writable: Boolean;
begin
  Result := BinWritable;
end;

function TTempFileIO.Seekable: Boolean;
begin
  Result := BinSeekable;
end;

function TTempFileIO.Isatty: Boolean;
begin
  if FClosed then
    raise ETempValueError.Create(ClosedMsg);
  Result := False;
end;

{ a file in memory has no descriptor }
function TTempFileIO.Fileno: THandle;
begin
  if FKind = ikBytesIO then
    raise Unsupported('fileno');
  if FClosed then
    raise ETempValueError.Create(ClosedMsg);
  Result := FFd;
end;

{ the error for an attribute that a class does not have }
function NoAttr(const Cls, Attr: string): ETempAttributeError;
begin
  Result := ETempAttributeError.Create('''' + Cls +
    ''' object has no attribute ''' + Attr + '''');
end;

function TTempFileIO.Mode: string;
begin
  if FText then
  begin
    if not FHasTextMode then
      raise NoAttr('_io.TextIOWrapper', 'mode');
    Exit(FTextMode);
  end;
  if FKind = ikBytesIO then
    raise NoAttr('_io.BytesIO', 'mode');
  Result := FRawMode;
end;

function TTempFileIO.NameKind: TTempNameKind;
begin
  if FKind = ikBytesIO then
    raise NoAttr('_io.BytesIO', 'name');
  Result := FNameKind;
end;

function TTempFileIO.Name: string;
begin
  if FKind = ikBytesIO then
    raise NoAttr('_io.BytesIO', 'name');
  Result := FName;
end;

function TTempFileIO.Encoding: string;
begin
  if not FText then
    raise NoAttr(ClassName_, 'encoding');
  Result := FEncoding;
end;

function TTempFileIO.Errors: string;
begin
  if not FText then
    raise NoAttr(ClassName_, 'errors');
  Result := FErrors;
end;

{ the line ends that were seen so far }
function TTempFileIO.Newlines: TStringArray;
const
  Names: array[0..2] of string = (#13, #10, #13#10);
begin
  if not FText then
    raise NoAttr(ClassName_, 'newlines');
  Result := nil;
  if not (FHasDecoder and FDecoder.Universal) then
    Exit;
  { (None, "\n", "\r", ("\r", "\n"), "\r\n", ("\n", "\r\n"),
     ("\r", "\r\n"), ("\r", "\n", "\r\n"))[seennl] }
  if (FDecoder.SeenNL and 2) <> 0 then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Names[0];
  end;
  if (FDecoder.SeenNL and 1) <> 0 then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Names[1];
  end;
  if (FDecoder.SeenNL and 4) <> 0 then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Names[2];
  end;
end;

function TTempFileIO.IsText: Boolean;
begin
  Result := FText;
end;

function TTempFileIO.EnterContext: TTempFileIO;
begin
  CheckClosedPeriod;
  Result := Self;
end;

procedure TTempFileIO.ExitContext;
begin
  Close;
end;

{ the contents of a file in memory }
function TTempFileIO.GetValue: RawByteString;
begin
  Result := FMem;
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
  if FInitialized then
    try
      CloserCleanup;
    except
      on E: Exception do
        ;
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
  Pre, Suf, D, Name_: string;
  Temporary: Boolean;
  Spec: TTempOpenSpec;
  Fd: THandle;
  HaveName: Boolean;
begin
  { the arguments are constants, so work on copies }
  Pre := Prefix;
  Suf := Suffix;
  D := Dir;
  SanitizeParams(Pre, Suf, D);
  {$IFDEF WINDOWS}
  Temporary := Delete and DeleteOnClose;
  {$ELSE}
  Temporary := False;
  {$ENDIF}
  HaveName := False;
  Result := nil;
  { a wrong mode is found before the file is made }
  try
    Spec := ParseOpenSpec(AMode, Buffering, AEncoding, AErrors, ANewline);
    MkstempInner(D, Pre, Suf, Temporary, Fd, Name_);
    HaveName := True;
    Result := TTemporaryFileWrapper.Create;
    try
      Result.InitFile(Fd, Spec, tnStr, Name_);
    except
      { the descriptor is closed here, not by the destructor }
      Result.FInitialized := False;
      FreeAndNil(Result);
      OsCloseFd(Fd);
      raise;
    end;
    Result.FPath := Name_;
    Result.FDelete := Delete;
    Result.FDeleteOnClose := DeleteOnClose;
  { leave no file behind after an error }
  except
    if HaveName and not Temporary then
      OsUnlink(Name_);
    raise;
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
  Pre, Suf, D, Name_: string;
  Spec: TTempOpenSpec;
  Fd: THandle;
  {$IFDEF LINUX}
  R: cint;
  Err: Integer;
  {$ENDIF}

  { the name of such a file is its descriptor }
  function Wrap: TTempFileIO;
  begin
    Result := TTempFileIO.Create;
    try
      Result.InitFile(Fd, Spec, tnInt, IntToStr(Int64(Fd)));
    except
      Result.FInitialized := False;
      Result.Free;
      OsCloseFd(Fd);
      raise;
    end;
  end;

begin
  Pre := Prefix;
  Suf := Suffix;
  D := Dir;
  SanitizeParams(Pre, Suf, D);
  Spec := ParseOpenSpec(AMode, Buffering, AEncoding, AErrors, ANewline);
  { Linux can make a file that never has a name }
  {$IFDEF LINUX}
  if OTmpfileWorks then
  begin
    R := fpOpen(PChar(D), (O_RDWR or O_EXCL or TF_O_NOFOLLOW or
      TF_O_CLOEXEC or TF_O_TMPFILE), &600);
    if R >= 0 then
    begin
      Fd := THandle(R);
      Exit(Wrap);
    end;
    { 21 is EISDIR, the answer of a kernel without this flag }
    Err := LastErrno;
    if Err = 21 then
      OTmpfileWorks := False;
  end;
  {$ENDIF}
  { else make a file and delete it at once; it lives while it is open }
  MkstempInner(D, Pre, Suf, False, Fd, Name_);
  try
    OsUnlink(Name_);
  except
    OsCloseFd(Fd);
    raise;
  end;
  Result := Wrap;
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
  Spec: TTempOpenSpec;
begin
  inherited Create;
  Spec := Default(TTempOpenSpec);
  Spec.Mode := AMode;
  Spec.Encoding := AEncoding;
  Spec.Errors := AErrors;
  Spec.Newline := ANewline;
  Spec.Buffering := Buffering;
  { no file is made yet, only memory }
  FFile := TTempFileIO.Create;
  try
    FFile.InitMemory(Spec);
  except
    FFile.FInitialized := False;
    FreeAndNil(FFile);
    raise;
  end;
  FMaxSize := MaxSize;
  FRolled := False;
  { keep the arguments for the real file }
  FArgs := Spec;
  if (Pos('b', AMode) = 0) and (AEncoding = TempNone) then
    FArgs.Encoding := 'utf-8';
  FSuffix := Suffix;
  FPrefix := Prefix;
  FDir := Dir;
  FHasArgs := True;
end;

destructor TSpooledTemporaryFile.Destroy;
begin
  if (FFile <> nil) and not FFile.Closed then
    try
      FFile.Close;
    except
      on E: Exception do
        ;
    end;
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
  Pos_: Int64;
  Cookie: TTextCookie;
  IsComplex: Boolean;
begin
  if FRolled then
    Exit;
  if not FHasArgs then
    raise ETempAttributeError.Create('''SpooledTemporaryFile'' object has ' +
      'no attribute ''_TemporaryFileArgs''');
  Old := FFile;
  NewFile := TemporaryFile(FArgs.Mode, FArgs.Buffering, FArgs.Encoding,
    FArgs.Newline, FSuffix, FPrefix, FDir, FArgs.Errors);
  FFile := NewFile;
  FHasArgs := False;
  try
    Pos_ := Old.Tell;
    { the position may be a stored text position }
    IsComplex := TTempFileIO.IsCookie(Pos_);
    if IsComplex then
      Cookie := Old.FCookies[Pos_ - TextCookieBase];
    if NewFile.IsText then
    begin
      { the bytes go through as they are, without a new translation }
      { newfile.buffer.write(file.detach().getvalue()) }
      NewFile.BinWrite(Old.GetValue);
      if IsComplex then
      begin
        SetLength(NewFile.FCookies, Length(NewFile.FCookies) + 1);
        NewFile.FCookies[High(NewFile.FCookies)] := Cookie;
        Pos_ := TextCookieBase + High(NewFile.FCookies);
      end;
    end
    else
      NewFile.Write(Old.GetValue);
    NewFile.Seek(Pos_, 0);
  finally
    { the old one is only memory, so there is nothing to close }
    Old.FClosed := True;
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
      Result := FArgs.Mode;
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
