unit PyErrors;

{ PyErrors - Python's built-in exceptions as Pascal classes, shared by
  the units that report errors the way the interpreter does (own
  infrastructure; the OSError behaviour follows CPython 3.12
  Objects/exceptions.c).

  - EPyError.PyName is the Python class name; Message is str(exc).
  - EPyOSError carries errno, strerror, filename(s), winerror and
    characters_written, builds the same text as OSError.__str__, and
    PyOSError picks the subclass OSError(errno, ...) would construct
    (BlockingIOError, ConnectionRefusedError, ...).
  - PyStrError is os.strerror: glibc's table on Linux, the C runtime's
    on Windows, libc's strerror elsewhere.
  - The errno names used here are the values the errno module has on the
    platform; on Windows the socket ones are the WSA codes, as there. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils{$IFDEF UNIX}, BaseUnix{$ENDIF};

const
  {$IFDEF UNIX}
  PY_EPERM = ESysEPERM;
  PY_ENOENT = ESysENOENT;
  PY_ESRCH = ESysESRCH;
  PY_EINTR = ESysEINTR;
  PY_EIO = ESysEIO;
  PY_EBADF = ESysEBADF;
  PY_ECHILD = ESysECHILD;
  PY_EAGAIN = ESysEAGAIN;
  PY_ENOMEM = ESysENOMEM;
  PY_EACCES = ESysEACCES;
  PY_EEXIST = ESysEEXIST;
  PY_ENOTDIR = ESysENOTDIR;
  PY_EISDIR = ESysEISDIR;
  PY_EINVAL = ESysEINVAL;
  PY_EMFILE = ESysEMFILE;
  PY_ESPIPE = ESysESPIPE;
  PY_EPIPE = ESysEPIPE;
  PY_EWOULDBLOCK = ESysEAGAIN;
  PY_EINPROGRESS = ESysEINPROGRESS;
  PY_EALREADY = ESysEALREADY;
  PY_ENOTSOCK = ESysENOTSOCK;
  PY_EAFNOSUPPORT = ESysEAFNOSUPPORT;
  PY_EADDRINUSE = ESysEADDRINUSE;
  PY_EADDRNOTAVAIL = ESysEADDRNOTAVAIL;
  PY_ECONNABORTED = ESysECONNABORTED;
  PY_ECONNRESET = ESysECONNRESET;
  PY_EISCONN = ESysEISCONN;
  PY_ENOTCONN = ESysENOTCONN;
  PY_ESHUTDOWN = ESysESHUTDOWN;
  PY_ETIMEDOUT = ESysETIMEDOUT;
  PY_ECONNREFUSED = ESysECONNREFUSED;
  {$ELSE}
  PY_EPERM = 1;
  PY_ENOENT = 2;
  PY_ESRCH = 3;
  PY_EINTR = 4;
  PY_EIO = 5;
  PY_EBADF = 9;
  PY_ECHILD = 10;
  PY_EAGAIN = 11;
  PY_ENOMEM = 12;
  PY_EACCES = 13;
  PY_EEXIST = 17;
  PY_ENOTDIR = 20;
  PY_EISDIR = 21;
  PY_EINVAL = 22;
  PY_EMFILE = 24;
  PY_ESPIPE = 29;
  PY_EPIPE = 32;
  PY_EWOULDBLOCK = 10035;
  PY_EINPROGRESS = 10036;
  PY_EALREADY = 10037;
  PY_ENOTSOCK = 10038;
  PY_EAFNOSUPPORT = 10047;
  PY_EADDRINUSE = 10048;
  PY_EADDRNOTAVAIL = 10049;
  PY_ECONNABORTED = 10053;
  PY_ECONNRESET = 10054;
  PY_EISCONN = 10056;
  PY_ENOTCONN = 10057;
  PY_ESHUTDOWN = 10058;
  PY_ETIMEDOUT = 10060;
  PY_ECONNREFUSED = 10061;
  {$ENDIF}

type
  EPyError = class(Exception)
  public
    function PyName: string; virtual;
  end;
  EPyTypeError = class(EPyError)
    function PyName: string; override;
  end;
  EPyValueError = class(EPyError)
    function PyName: string; override;
  end;
  EPyRuntimeError = class(EPyError)
    function PyName: string; override;
  end;
  EPyNotImplementedError = class(EPyRuntimeError)
    function PyName: string; override;
  end;
  EPyLookupError = class(EPyError)
    function PyName: string; override;
  end;
  EPyKeyError = class(EPyLookupError)
    function PyName: string; override;
  end;
  EPyIndexError = class(EPyLookupError)
    function PyName: string; override;
  end;
  EPyArithmeticError = class(EPyError)
    function PyName: string; override;
  end;
  EPyOverflowError = class(EPyArithmeticError)
    function PyName: string; override;
  end;
  EPyAttributeError = class(EPyError)
    function PyName: string; override;
  end;
  EPyAssertionError = class(EPyError)
    function PyName: string; override;
  end;
  EPyBufferError = class(EPyError)
    function PyName: string; override;
  end;
  EPyEOFError = class(EPyError)
    function PyName: string; override;
  end;
  { ImportName and ImportPath are the attributes name and path; '' stands for
    None }
  EPyImportError = class(EPyError)
  public
    ImportName, ImportPath: string;
    function PyName: string; override;
  end;
  EPyModuleNotFoundError = class(EPyImportError)
    function PyName: string; override;
  end;
  EPyUnicodeError = class(EPyValueError)
    function PyName: string; override;
  end;
  EPyMemoryError = class(EPyError)
    function PyName: string; override;
  end;
  { OSError and its subclasses. HasErrno is False for OSError('text'),
    whose errno is None. }
  EPyOSError = class(EPyError)
  public
    HasErrno: Boolean;
    Errno: Integer;
    StrError: string;
    HasFilename, HasFilename2: Boolean;
    Filename, Filename2: string;   { Python repr of the name objects }
    WinError: Integer;             { 0 when not set }
    CharactersWritten: Integer;    { BlockingIOError; -1 when not set }
    constructor Create(const Msg: string);
    constructor CreateErrno(AErrno: Integer; const AStrError: string);
    { FilenameRepr is the repr() of the filename ('' for none) }
    constructor CreateFile(AErrno: Integer; const AStrError,
      FilenameRepr: string; const FilenameRepr2: string = '');
    constructor CreateWin(AWinError, AErrno: Integer; const AStrError,
      FilenameRepr: string; const FilenameRepr2: string = '');
    function PyName: string; override;
  end;
  EPyOSErrorClass = class of EPyOSError;
  EPyBlockingIOError = class(EPyOSError)
    function PyName: string; override;
  end;
  EPyChildProcessError = class(EPyOSError)
    function PyName: string; override;
  end;
  EPyConnectionError = class(EPyOSError)
    function PyName: string; override;
  end;
  EPyBrokenPipeError = class(EPyConnectionError)
    function PyName: string; override;
  end;
  EPyConnectionAbortedError = class(EPyConnectionError)
    function PyName: string; override;
  end;
  EPyConnectionRefusedError = class(EPyConnectionError)
    function PyName: string; override;
  end;
  EPyConnectionResetError = class(EPyConnectionError)
    function PyName: string; override;
  end;
  EPyFileExistsError = class(EPyOSError)
    function PyName: string; override;
  end;
  EPyFileNotFoundError = class(EPyOSError)
    function PyName: string; override;
  end;
  EPyInterruptedError = class(EPyOSError)
    function PyName: string; override;
  end;
  EPyIsADirectoryError = class(EPyOSError)
    function PyName: string; override;
  end;
  EPyNotADirectoryError = class(EPyOSError)
    function PyName: string; override;
  end;
  EPyPermissionError = class(EPyOSError)
    function PyName: string; override;
  end;
  EPyProcessLookupError = class(EPyOSError)
    function PyName: string; override;
  end;
  EPyTimeoutError = class(EPyOSError)
    function PyName: string; override;
  end;
  { io.UnsupportedOperation, a subclass of OSError and ValueError }
  EPyUnsupportedOperation = class(EPyOSError)
    function PyName: string; override;
  end;

{ os.strerror }
function PyStrError(Errno: Integer): string;
{ the class OSError(errno, strerror) instantiates }
function PyOSErrorClass(Errno: Integer): EPyOSErrorClass;
{ OSError(errno, os.strerror(errno)[, filename]) as the right subclass,
  to be raised by the caller; the names are Python reprs }
function PyOSError(Errno: Integer; const FilenameRepr: string = '';
  const FilenameRepr2: string = ''): EPyOSError;
function PyOSErrorText(Errno: Integer; const StrError: string): EPyOSError;
{ BlockingIOError(errno, msg, characters_written) }
function PyBlockingIOError(Errno: Integer; const Msg: string;
  Written: Integer): EPyOSError;
{$IFDEF WINDOWS}
{ PyErr_SetExcFromWindowsErr: '[WinError N] text' }
function PyWindowsError(Code: Integer; const FilenameRepr: string = '';
  const FilenameRepr2: string = ''): EPyOSError;
{$ENDIF}
{ the last BaseUnix / Win32 error as an exception }
function PyLastOSError(const FilenameRepr: string = ''): EPyOSError;

{ a copy of an exception, to raise it a second time (Free Pascal frees an
  exception after its handler): of the whole object, or only of its message
  when its class has a destructor }
function CopyException(E: Exception): Exception;

var
  { sys.stderr.write(), set by the unit Sys, for units that write there but
    do not use Sys. Without a sys.stderr the text is lost. }
  StderrHook: procedure(const Text: string) = nil;

implementation

{$IFDEF WINDOWS}
uses
  PyTypes;
{$ENDIF}

{$IFDEF LINUX}
const
  { the texts of the C library, so that no locale can change them }
  GLIBC_ERRORS: array[0..133] of string = (
    'Success',
    'Operation not permitted',
    'No such file or directory',
    'No such process',
    'Interrupted system call',
    'Input/output error',
    'No such device or address',
    'Argument list too long',
    'Exec format error',
    'Bad file descriptor',
    'No child processes',
    'Resource temporarily unavailable',
    'Cannot allocate memory',
    'Permission denied',
    'Bad address',
    'Block device required',
    'Device or resource busy',
    'File exists',
    'Invalid cross-device link',
    'No such device',
    'Not a directory',
    'Is a directory',
    'Invalid argument',
    'Too many open files in system',
    'Too many open files',
    'Inappropriate ioctl for device',
    'Text file busy',
    'File too large',
    'No space left on device',
    'Illegal seek',
    'Read-only file system',
    'Too many links',
    'Broken pipe',
    'Numerical argument out of domain',
    'Numerical result out of range',
    'Resource deadlock avoided',
    'File name too long',
    'No locks available',
    'Function not implemented',
    'Directory not empty',
    'Too many levels of symbolic links',
    'Unknown error 41',
    'No message of desired type',
    'Identifier removed',
    'Channel number out of range',
    'Level 2 not synchronized',
    'Level 3 halted',
    'Level 3 reset',
    'Link number out of range',
    'Protocol driver not attached',
    'No CSI structure available',
    'Level 2 halted',
    'Invalid exchange',
    'Invalid request descriptor',
    'Exchange full',
    'No anode',
    'Invalid request code',
    'Invalid slot',
    'Unknown error 58',
    'Bad font file format',
    'Device not a stream',
    'No data available',
    'Timer expired',
    'Out of streams resources',
    'Machine is not on the network',
    'Package not installed',
    'Object is remote',
    'Link has been severed',
    'Advertise error',
    'Srmount error',
    'Communication error on send',
    'Protocol error',
    'Multihop attempted',
    'RFS specific error',
    'Bad message',
    'Value too large for defined data type',
    'Name not unique on network',
    'File descriptor in bad state',
    'Remote address changed',
    'Can not access a needed shared library',
    'Accessing a corrupted shared library',
    '.lib section in a.out corrupted',
    'Attempting to link in too many shared libraries',
    'Cannot exec a shared library directly',
    'Invalid or incomplete multibyte or wide character',
    'Interrupted system call should be restarted',
    'Streams pipe error',
    'Too many users',
    'Socket operation on non-socket',
    'Destination address required',
    'Message too long',
    'Protocol wrong type for socket',
    'Protocol not available',
    'Protocol not supported',
    'Socket type not supported',
    'Operation not supported',
    'Protocol family not supported',
    'Address family not supported by protocol',
    'Address already in use',
    'Cannot assign requested address',
    'Network is down',
    'Network is unreachable',
    'Network dropped connection on reset',
    'Software caused connection abort',
    'Connection reset by peer',
    'No buffer space available',
    'Transport endpoint is already connected',
    'Transport endpoint is not connected',
    'Cannot send after transport endpoint shutdown',
    'Too many references: cannot splice',
    'Connection timed out',
    'Connection refused',
    'Host is down',
    'No route to host',
    'Operation already in progress',
    'Operation now in progress',
    'Stale file handle',
    'Structure needs cleaning',
    'Not a XENIX named type file',
    'No XENIX semaphores available',
    'Is a named type file',
    'Remote I/O error',
    'Disk quota exceeded',
    'No medium found',
    'Wrong medium type',
    'Operation canceled',
    'Required key not available',
    'Key has expired',
    'Key has been revoked',
    'Key was rejected by service',
    'Owner died',
    'State not recoverable',
    'Operation not possible due to RF-kill',
    'Memory page has hardware error');
{$ELSE}
{$IFDEF WINDOWS}
const
  MSVC_ERRORS: array[0..42] of string = (
    'No error',
    'Operation not permitted',
    'No such file or directory',
    'No such process',
    'Interrupted function call',
    'Input/output error',
    'No such device or address',
    'Arg list too long',
    'Exec format error',
    'Bad file descriptor',
    'No child processes',
    'Resource temporarily unavailable',
    'Not enough space',
    'Permission denied',
    'Bad address',
    'Unknown error',
    'Resource device',
    'File exists',
    'Improper link',
    'No such device',
    'Not a directory',
    'Is a directory',
    'Invalid argument',
    'Too many open files in system',
    'Too many open files',
    'Inappropriate I/O control operation',
    'Unknown error',
    'File too large',
    'No space left on device',
    'Invalid seek',
    'Read-only file system',
    'Too many links',
    'Broken pipe',
    'Domain error',
    'Result too large',
    'Unknown error',
    'Resource deadlock avoided',
    'Unknown error',
    'Filename too long',
    'No locks available',
    'Function not implemented',
    'Directory not empty',
    'Illegal byte sequence');
{$ELSE}
function c_strerror(N: LongInt): PChar; cdecl; external 'c' name 'strerror';
{$ENDIF}
{$ENDIF}

function PyStrError(Errno: Integer): string;
begin
  {$IFDEF LINUX}
  { the number is the place in the table }
  if (Errno >= 0) and (Errno <= High(GLIBC_ERRORS)) then
    Result := GLIBC_ERRORS[Errno]
  else
    Result := 'Unknown error ' + IntToStr(Errno);
  {$ELSE}
  {$IFDEF WINDOWS}
  if (Errno >= 0) and (Errno <= High(MSVC_ERRORS)) then
    Result := MSVC_ERRORS[Errno]
  else
    Result := 'Unknown error';
  {$ELSE}
  Result := StrPas(c_strerror(Errno));
  {$ENDIF}
  {$ENDIF}
end;

function PyOSErrorClass(Errno: Integer): EPyOSErrorClass;
begin
  { some of these have the same value on a few systems }
  if (Errno = PY_EAGAIN) or (Errno = PY_EALREADY) or
    (Errno = PY_EINPROGRESS) or (Errno = PY_EWOULDBLOCK) then
    Result := EPyBlockingIOError
  else if (Errno = PY_EPIPE) or (Errno = PY_ESHUTDOWN) then
    Result := EPyBrokenPipeError
  else if Errno = PY_ECHILD then
    Result := EPyChildProcessError
  else if Errno = PY_ECONNABORTED then
    Result := EPyConnectionAbortedError
  else if Errno = PY_ECONNREFUSED then
    Result := EPyConnectionRefusedError
  else if Errno = PY_ECONNRESET then
    Result := EPyConnectionResetError
  else if Errno = PY_EEXIST then
    Result := EPyFileExistsError
  else if Errno = PY_ENOENT then
    Result := EPyFileNotFoundError
  else if Errno = PY_EISDIR then
    Result := EPyIsADirectoryError
  else if Errno = PY_ENOTDIR then
    Result := EPyNotADirectoryError
  else if Errno = PY_EINTR then
    Result := EPyInterruptedError
  else if (Errno = PY_EACCES) or (Errno = PY_EPERM) then
    Result := EPyPermissionError
  else if Errno = PY_ESRCH then
    Result := EPyProcessLookupError
  else if Errno = PY_ETIMEDOUT then
    Result := EPyTimeoutError
  else
    { all others have no class of their own }
    Result := EPyOSError;
end;

function PyOSError(Errno: Integer; const FilenameRepr: string;
  const FilenameRepr2: string): EPyOSError;
begin
  Result := PyOSErrorClass(Errno).CreateFile(Errno, PyStrError(Errno),
    FilenameRepr, FilenameRepr2);
end;

function PyOSErrorText(Errno: Integer; const StrError: string): EPyOSError;
begin
  Result := PyOSErrorClass(Errno).CreateErrno(Errno, StrError);
end;

function PyBlockingIOError(Errno: Integer; const Msg: string;
  Written: Integer): EPyOSError;
begin
  Result := EPyBlockingIOError.CreateErrno(Errno, Msg);
  { how much was written before it would have blocked }
  Result.CharactersWritten := Written;
end;

{$IFDEF WINDOWS}
function PyWindowsError(Code: Integer; const FilenameRepr: string;
  const FilenameRepr2: string): EPyOSError;
var
  E: Integer;
begin
  { winerror_to_errno: the Winsock codes are their own errno, except the
    ones that have a C runtime errno }
  case Code of
    10004: E := PY_EINTR;
    10009: E := PY_EBADF;
    10013: E := PY_EACCES;
    10014: E := 14;
    10022: E := PY_EINVAL;
    10024: E := PY_EMFILE;
  else
    { these have no other number in Python either }
    if (Code >= 10000) and (Code <= 11999) then
      E := Code
    else
      E := PyWinErrToErrno(Cardinal(Code));
  end;
  Result := PyOSErrorClass(E).CreateWin(Code, E,
    PyWinErrorText(Cardinal(Code)), FilenameRepr, FilenameRepr2);
end;
{$ENDIF}

function PyLastOSError(const FilenameRepr: string): EPyOSError;
begin
  {$IFDEF UNIX}
  Result := PyOSError(fpGetErrno, FilenameRepr);
  {$ELSE}
  Result := PyWindowsError(GetLastOSError, FilenameRepr);
  {$ENDIF}
end;

function EPyError.PyName: string;
begin
  Result := 'Exception';
end;

constructor EPyOSError.Create(const Msg: string);
begin
  inherited Create(Msg);
  { -1 stands for not set }
  CharactersWritten := -1;
end;

constructor EPyOSError.CreateErrno(AErrno: Integer;
  const AStrError: string);
begin
  CreateFile(AErrno, AStrError, '', '');
end;

constructor EPyOSError.CreateFile(AErrno: Integer; const AStrError,
  FilenameRepr: string; const FilenameRepr2: string);
var
  M: string;
begin
  M := Format('[Errno %d] %s', [AErrno, AStrError]);
  if FilenameRepr <> '' then
    M := M + ': ' + FilenameRepr;
  { a second name, for a rename and the like }
  if FilenameRepr2 <> '' then
    M := M + ' -> ' + FilenameRepr2;
  inherited Create(M);
  HasErrno := True;
  Errno := AErrno;
  StrError := AStrError;
  Filename := FilenameRepr;
  HasFilename := FilenameRepr <> '';
  Filename2 := FilenameRepr2;
  HasFilename2 := FilenameRepr2 <> '';
  CharactersWritten := -1;
end;

constructor EPyOSError.CreateWin(AWinError, AErrno: Integer;
  const AStrError, FilenameRepr: string; const FilenameRepr2: string);
begin
  CreateFile(AErrno, AStrError, FilenameRepr, FilenameRepr2);
  WinError := AWinError;
  { the number of Windows takes the place of the first one }
  Message := Format('[WinError %d]', [AWinError]) +
    Copy(Message, Pos(']', Message) + 1, MaxInt);
end;

function EPyOSError.PyName: string;
begin
  Result := 'OSError';
end;

function EPyUnsupportedOperation.PyName: string;
begin
  Result := 'UnsupportedOperation';
end;

function EPyTypeError.PyName: string;
begin
  Result := 'TypeError';
end;

function EPyValueError.PyName: string;
begin
  Result := 'ValueError';
end;

function EPyRuntimeError.PyName: string;
begin
  Result := 'RuntimeError';
end;

function EPyNotImplementedError.PyName: string;
begin
  Result := 'NotImplementedError';
end;

function EPyLookupError.PyName: string;
begin
  Result := 'LookupError';
end;

function EPyKeyError.PyName: string;
begin
  Result := 'KeyError';
end;

function EPyIndexError.PyName: string;
begin
  Result := 'IndexError';
end;

function EPyArithmeticError.PyName: string;
begin
  Result := 'ArithmeticError';
end;

function EPyOverflowError.PyName: string;
begin
  Result := 'OverflowError';
end;

function EPyAttributeError.PyName: string;
begin
  Result := 'AttributeError';
end;

function EPyAssertionError.PyName: string;
begin
  Result := 'AssertionError';
end;

function EPyBufferError.PyName: string;
begin
  Result := 'BufferError';
end;

function EPyEOFError.PyName: string;
begin
  Result := 'EOFError';
end;

function EPyImportError.PyName: string;
begin
  Result := 'ImportError';
end;

function EPyModuleNotFoundError.PyName: string;
begin
  Result := 'ModuleNotFoundError';
end;

function EPyUnicodeError.PyName: string;
begin
  Result := 'UnicodeError';
end;

function EPyMemoryError.PyName: string;
begin
  Result := 'MemoryError';
end;

function EPyBlockingIOError.PyName: string;
begin
  Result := 'BlockingIOError';
end;

function EPyChildProcessError.PyName: string;
begin
  Result := 'ChildProcessError';
end;

function EPyConnectionError.PyName: string;
begin
  Result := 'ConnectionError';
end;

function EPyBrokenPipeError.PyName: string;
begin
  Result := 'BrokenPipeError';
end;

function EPyConnectionAbortedError.PyName: string;
begin
  Result := 'ConnectionAbortedError';
end;

function EPyConnectionRefusedError.PyName: string;
begin
  Result := 'ConnectionRefusedError';
end;

function EPyConnectionResetError.PyName: string;
begin
  Result := 'ConnectionResetError';
end;

function EPyFileExistsError.PyName: string;
begin
  Result := 'FileExistsError';
end;

function EPyFileNotFoundError.PyName: string;
begin
  Result := 'FileNotFoundError';
end;

function EPyInterruptedError.PyName: string;
begin
  Result := 'InterruptedError';
end;

function EPyIsADirectoryError.PyName: string;
begin
  Result := 'IsADirectoryError';
end;

function EPyNotADirectoryError.PyName: string;
begin
  Result := 'NotADirectoryError';
end;

function EPyPermissionError.PyName: string;
begin
  Result := 'PermissionError';
end;

function EPyProcessLookupError.PyName: string;
begin
  Result := 'ProcessLookupError';
end;

function EPyTimeoutError.PyName: string;
begin
  Result := 'TimeoutError';
end;

{$IFDEF VER3_2}
{ The class of an exception may have strings and other counted fields. A copy
  of the bytes needs the counts put right, for each class up to TObject. The
  tables are those of the run-time library (rtl/inc/rttidecl.inc). }
type
  TInitHeader =
    {$IFNDEF FPC_REQUIRES_PROPER_ALIGNMENT} packed {$ENDIF} record
    Terminator: Pointer;
    Size: LongInt;
    OpTable, RecordOp: Pointer;
    Count: LongInt;
  end;
  PInitHeader = ^TInitHeader;
  TInitElement =
    {$IFNDEF FPC_REQUIRES_PROPER_ALIGNMENT} packed {$ENDIF} record
    TypeInfo: PPointer;
    Offset: SizeInt;
  end;
  PInitElement = ^TInitElement;

procedure AddRefTo(Data, TypeInfo: Pointer); external name 'FPC_ADDREF';

procedure CountFields(E: TObject);
var
  Vmt: PVmt;
  Table: Pointer;
  Item: PInitElement;
  I: Integer;
begin
  { the class itself first, then each class above it }
  Vmt := PVmt(E.ClassType);
  while Vmt <> nil do
  begin
    { the class has no table when it adds no counted fields }
    Table := Vmt^.vInitTable;
    if Table <> nil then
    begin
      { the table follows a kind byte and the class name, which starts with
        its length }
      Table := Table + 2 + PByte(Table)[1];
      {$IFDEF FPC_REQUIRES_PROPER_ALIGNMENT}
      Table := Align(Table, 8);
      {$ENDIF}
      Item := PInitElement(Table + SizeOf(TInitHeader));
      for I := 1 to PInitHeader(Table)^.Count do
      begin
        { one more user for each string, array or interface that was copied }
        AddRefTo(Pointer(E) + Item^.Offset, Item^.TypeInfo^);
        Inc(Item);
      end;
    end;
    Vmt := Vmt^.vParent;
  end;
end;
{$ENDIF}

function CopyException(E: Exception): Exception;
{$IFDEF VER3_2}
var
  Made: TObject;
{$ENDIF}
begin
  {$IFDEF VER3_2}
  { only a class without a destructor of its own can be copied byte by byte;
    another could free the same thing twice }
  if PVmt(E.ClassType)^.vDestroy = PVmt(Exception)^.vDestroy then
  begin
    Made := E.ClassType.NewInstance;
    Move(Pointer(E)^, Pointer(Made)^, E.InstanceSize);
    CountFields(Made);
    Result := Exception(Made);
    Exit;
  end;
  {$ENDIF}
  { another class: a new exception with the same message }
  Result := ExceptClass(E.ClassType).Create(E.Message);
end;

end.
