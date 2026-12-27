unit LoggingHandlers;

{ LoggingHandlers - Free Pascal translation of CPython 3.12
  Lib/logging/handlers.py (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt).

  Translated class by class: BaseRotatingHandler (namer, rotator,
  rotation_filename, rotate), RotatingFileHandler, TimedRotating-
  FileHandler (computeRollover with atTime, weekly rollover and the DST
  correction, getFilesToDelete with and without a namer, doRollover),
  WatchedFileHandler, BufferingHandler, MemoryHandler, QueueHandler and
  QueueListener (with respect_handler_level).

  Adaptations (see NOTICE.md):
  - namer and rotator are method pointers (nil = None).
  - atTime is a TLogAtTime record (hour, minute, second).
    interval is an integer number of units.
  - 'when' is upper-cased with ASCII rules.
  - time.time() is Logging.LogTime (LogTimeHook); time.localtime and
    time.gmtime are LogLocalTime and LogGmTime, so the local zone is the
    TZ variable or /etc/localtime, as in the Logging unit.
  - os.stat's st_mtime/st_dev/st_ino come from fpStat/fpFStat on UNIX
    and from GetFileAttributesEx/GetFileInformationByHandle (volume
    serial and file index, as CPython uses) on Windows. os.rename is
    SysUtils.RenameFile, which replaces an existing target on UNIX and
    fails on Windows, as os.rename does.
  - The queue is a TLogQueue: queue.Queue (maxsize, task_done, join) or,
    created with ATaskDone = False, queue.SimpleQueue. Items are
    TLogQueueItem records (a record, or None for the sentinel).
    queue.Full and queue.Empty are ELoggingError with PyType
    'queue.Full' / 'queue.Empty'.
  - BufferingHandler keeps copies of the records (records are values in
    the Logging unit), so a target's writes to a buffered record are
    not seen by handlers called after the MemoryHandler.
  - The QueueListener thread is a TThread.
  - SocketHandler, DatagramHandler, SysLogHandler, SMTPHandler and
    HTTPHandler are in the unit LoggingNet.
  - NTEventLogHandler needs the package pywin32 in Python, whose file
    win32service.pyd holds the text of its message 1. Here the event log is
    used directly, and the default for DllName is EventCreate.exe of
    Windows, whose message 1 is the text too. On other systems it says, in
    Python's words, that the log is not there, and does nothing.

  Verification: CPython 3.12.13 goldens (src/logging_handlers_goldens.py):
  computeRollover over random times, kinds and zones, and scripted
  sessions compared by directory listings with file contents, handler
  output and stderr. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, PyTypes, Json, Logging, Re;

const
  DEFAULT_TCP_LOGGING_PORT = 9020;
  DEFAULT_UDP_LOGGING_PORT = 9021;
  DEFAULT_HTTP_LOGGING_PORT = 9022;
  DEFAULT_SOAP_LOGGING_PORT = 9023;
  SYSLOG_UDP_PORT = 514;
  SYSLOG_TCP_PORT = 514;

type
  TLogNamer = function(const DefaultName: string): string of object;
  TLogRotator = procedure(const Source, Dest: string) of object;

  TLogBaseRotatingHandler = class(TLogFileHandler)
  public
    Namer: TLogNamer;
    Rotator: TLogRotator;
    constructor CreateBase(const AFilename, AMode: string;
      const AEncoding: string = ''; ADelay: Boolean = False;
      const AErrors: string = '');
    procedure Emit(var Rec: TLogRecord); override;
    function ShouldRollover(var Rec: TLogRecord): Boolean; virtual; abstract;
    procedure DoRollover; virtual; abstract;
    function RotationFilename(const DefaultName: string): string; virtual;
    procedure Rotate(const Source, Dest: string); virtual;
  end;

  TLogRotatingFileHandler = class(TLogBaseRotatingHandler)
  public
    MaxBytes: Int64;
    BackupCount: Integer;
    constructor CreateRotating(const AFilename: string;
      const AMode: string = 'a'; AMaxBytes: Int64 = 0;
      ABackupCount: Integer = 0; const AEncoding: string = '';
      ADelay: Boolean = False; const AErrors: string = '');
    procedure DoRollover; override;
    function ShouldRollover(var Rec: TLogRecord): Boolean; override;
  end;

  TLogAtTime = record
    Present: Boolean;
    Hour, Minute, Second: Integer;
  end;

  TLogTimedRotatingFileHandler = class(TLogBaseRotatingHandler)
  public
    When: string;
    Interval: Int64;
    BackupCount: Integer;
    Utc: Boolean;
    AtTime: TLogAtTime;
    Suffix: string;
    ExtMatch: TRePattern;
    DayOfWeek: Integer;
    RolloverAt: Int64;
    constructor CreateTimed(const AFilename: string;
      const AWhen: string = 'h'; AInterval: Int64 = 1;
      ABackupCount: Integer = 0; const AEncoding: string = '';
      ADelay: Boolean = False; AUtc: Boolean = False;
      const AErrors: string = ''); overload;
    constructor CreateTimed(const AFilename: string; const AWhen: string;
      AInterval: Int64; ABackupCount: Integer; const AEncoding: string;
      ADelay, AUtc: Boolean; const AAtTime: TLogAtTime;
      const AErrors: string = ''); overload;
    destructor Destroy; override;
    function ComputeRollover(CurrentTime: Int64): Int64;
    function ShouldRollover(var Rec: TLogRecord): Boolean; override;
    function GetFilesToDelete: TStringArray;
    procedure DoRollover; override;
  end;

  TLogWatchedFileHandler = class(TLogFileHandler)
  public
    Dev, Ino: Int64;
    constructor CreateWatched(const AFilename: string;
      const AMode: string = 'a'; const AEncoding: string = '';
      ADelay: Boolean = False; const AErrors: string = '');
    procedure StatStream;
    procedure ReopenIfNeeded;
    procedure Emit(var Rec: TLogRecord); override;
  end;

  TLogBufferingHandler = class(TLogHandler)
  protected
    { BufferingHandler.close, callable from MemoryHandler.close }
    procedure CloseBuffering;
  public
    Capacity: Integer;
    Buffer: TLogRecordArray;
    constructor CreateBuffering(ACapacity: Integer);
    function ShouldFlush(const Rec: TLogRecord): Boolean; virtual;
    procedure Emit(var Rec: TLogRecord); override;
    procedure Flush; override;
    procedure Close; override;
  end;

  TLogMemoryHandler = class(TLogBufferingHandler)
  private
    FFlushOnClose: Boolean;
  public
    FlushLevel: Integer;
    Target: TLogHandler;
    constructor CreateMemory(ACapacity: Integer;
      AFlushLevel: Integer = LOG_ERROR; ATarget: TLogHandler = nil;
      AFlushOnClose: Boolean = True);
    function ShouldFlush(const Rec: TLogRecord): Boolean; override;
    procedure SetTarget(ATarget: TLogHandler);
    procedure Flush; override;
    procedure Close; override;
    function FlushOnClose: Boolean; override;
  end;

  TLogQueueItem = record
    IsNone: Boolean;
    Rec: TLogRecord;
  end;

  { queue.Queue (ATaskDone) or queue.SimpleQueue }
  TLogQueue = class
  private
    FLock: TRTLCriticalSection;
    FEvent: PRTLEvent;
    FDoneEvent: PRTLEvent;
    FItems: array of TLogQueueItem;
    FHead, FCount: Integer;
    FMaxSize: Integer;
    FTaskDone: Boolean;
    FUnfinished: Integer;
  public
    constructor Create(AMaxSize: Integer = 0; ATaskDone: Boolean = True);
    destructor Destroy; override;
    procedure Put(const Item: TLogQueueItem; Block: Boolean = True);
    procedure PutNoWait(const Item: TLogQueueItem);
    function Get(Block: Boolean = True): TLogQueueItem;
    function GetNoWait: TLogQueueItem;
    function QSize: Integer;
    function Empty: Boolean;
    function HasTaskDone: Boolean;
    procedure TaskDone;
    procedure Join;
    property MaxSize: Integer read FMaxSize;
  end;

  TLogQueueListener = class;

  TLogQueueHandler = class(TLogHandler)
  public
    Queue: TLogQueue;
    Listener: TLogQueueListener;
    constructor CreateQueue(AQueue: TLogQueue);
    procedure Enqueue(const Rec: TLogRecord); virtual;
    function Prepare(var Rec: TLogRecord): TLogRecord; virtual;
    procedure Emit(var Rec: TLogRecord); override;
  end;

  TLogQueueListener = class
  private
    FThread: TThread;
  public
    Queue: TLogQueue;
    Handlers: TLogHandlerArray;
    RespectHandlerLevel: Boolean;
    constructor Create(AQueue: TLogQueue;
      const AHandlers: array of TLogHandler;
      ARespectHandlerLevel: Boolean = False);
    destructor Destroy; override;
    function Dequeue(Block: Boolean): TLogQueueItem; virtual;
    procedure Start;
    function Prepare(const Rec: TLogRecord): TLogRecord; virtual;
    procedure Handle(const Rec: TLogRecord); virtual;
    procedure Monitor;
    procedure EnqueueSentinel; virtual;
    procedure Stop;
  end;

const
  { kinds of events }
  EVENTLOG_ERROR_TYPE = 1;
  EVENTLOG_WARNING_TYPE = 2;
  EVENTLOG_INFORMATION_TYPE = 4;

type
  { sends the records to the event log of Windows. A name in the registry
    tells Windows about the program; to make it takes an administrator, and
    without it the events are still written }
  TLogNTEventLogHandler = class(TLogHandler)
  protected
    { False without an event log }
    function Available: Boolean; virtual;
  public
    AppName: string;
    { a file with the texts of the messages }
    DllName: string;
    LogType: string;
    constructor CreateEventLog(const AAppName: string;
      const ADllName: string = ''; const ALogType: string = 'Application');
    { in the registry }
    procedure AddSource; virtual;
    procedure ReportEvent(EventId, Category: LongWord; Kind: Word;
      const Text: string); virtual;
    function GetMessageID(const Rec: TLogRecord): LongWord; virtual;
    function GetEventCategory(const Rec: TLogRecord): LongWord; virtual;
    function GetEventType(const Rec: TLogRecord): Word; virtual;
    procedure Emit(var Rec: TLogRecord); override;
  end;

function LogAtTime(AHour, AMinute: Integer; ASecond: Integer = 0): TLogAtTime;
function LogNoAtTime: TLogAtTime;
function LogQueueRecord(const Rec: TLogRecord): TLogQueueItem;
function LogQueueSentinel: TLogQueueItem;

implementation

uses
  DateUtils, DateTimeX, StringX, PyErrors
  {$IFDEF UNIX}, BaseUnix{$ENDIF}
  {$IFDEF WINDOWS}, Windows{$ENDIF};

const
  MIDNIGHT = 24 * 60 * 60;

procedure PyRaise(const PyType, Msg: string);
begin
  raise ELoggingError.CreatePy(PyType, Msg);
end;

function LogAtTime(AHour, AMinute: Integer; ASecond: Integer): TLogAtTime;
begin
  Result.Present := True;
  Result.Hour := AHour;
  Result.Minute := AMinute;
  Result.Second := ASecond;
end;

function LogNoAtTime: TLogAtTime;
begin
  { all fields 0, so not present }
  Result := Default(TLogAtTime);
end;

function LogQueueRecord(const Rec: TLogRecord): TLogQueueItem;
begin
  Result.IsNone := False;
  Result.Rec := Rec;
end;

function LogQueueSentinel: TLogQueueItem;
begin
  Result := Default(TLogQueueItem);
  { the listener stops when it finds this one }
  Result.IsNone := True;
end;

{ ---- os helpers ---- }

{ len() of a str held as UTF-8 }
function CodePointLen(const S: string): Int64;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    { count each byte but the followers }
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

function PathExists(const P: string): Boolean;
begin
  { a folder counts too }
  Result := FileExists(P) or DirectoryExists(P);
end;

function PathIsFile(const P: string): Boolean;
begin
  Result := FileExists(P) and not DirectoryExists(P);
end;

function OSErrorMsg(Code: Integer; const Path: string): string;
begin
  Result := '[Errno ' + IntToStr(Code) + '] ' + SysErrorMessage(Code) +
    ': ' + PythonReprStr(Path);
end;

procedure OsRename(const Src, Dst: string);
begin
  { both names go into the message }
  if not RenameFile(Src, Dst) then
    PyRaise('OSError', OSErrorMsg(GetLastOSError, Src) + ' -> ' +
      PythonReprStr(Dst));
end;

procedure OsRemove(const P: string);
begin
  if not SysUtils.DeleteFile(P) then
    PyRaise('OSError', OSErrorMsg(GetLastOSError, P));
end;

function OsListDir(const Dir: string): TStringArray;
var
  SR: TSearchRec;
  N: Integer;
begin
  Result := nil;
  N := 0;
  if FindFirst(IncludeTrailingPathDelimiter(Dir) + AllFilesMask,
    faAnyFile, SR) = 0 then
  begin
    try
      repeat
        { the folder itself and the one above }
        if (SR.Name <> '.') and (SR.Name <> '..') then
        begin
          SetLength(Result, N + 1);
          Result[N] := SR.Name;
          Inc(N);
        end;
      until FindNext(SR) <> 0;
    finally
      SysUtils.FindClose(SR);
    end;
  end
  { an empty folder is fine, a missing one is not }
  else if not DirectoryExists(Dir) then
    PyRaise('FileNotFoundError', '[Errno 2] No such file or directory: ' +
      PythonReprStr(Dir));
end;

{$IFDEF WINDOWS}
function FileTimeToUnix(const FT: TFileTime): Int64;
var
  V: Int64;
begin
  V := (Int64(FT.dwHighDateTime) shl 32) or FT.dwLowDateTime;
  { 100 ns ticks since 1601; st_mtime is truncated toward -inf }
  V := V - 116444736000000000;
  if V >= 0 then
    Result := V div 10000000
  else
    Result := -((-V + 9999999) div 10000000);
end;
{$ENDIF}

{ os.stat(P)[ST_MTIME] }
function OsMTime(const P: string): Int64;
{$IFDEF UNIX}
var
  St: Stat;
begin
  if fpStat(P, St) <> 0 then
    PyRaise('OSError', OSErrorMsg(fpgeterrno, P));
  Result := St.st_mtime;
end;
{$ELSE}
var
  Data: TWin32FileAttributeData;
  W: UnicodeString;
begin
  W := UnicodeString(P);
  if not GetFileAttributesExW(PWideChar(W), GetFileExInfoStandard, @Data) then
    PyRaise('OSError', OSErrorMsg(GetLastError, P));
  Result := FileTimeToUnix(Data.ftLastWriteTime);
end;
{$ENDIF}

{ os.stat(P) dev/ino; False when the file does not exist }
function OsStatDevIno(const P: string; out ADev, AIno: Int64): Boolean;
{$IFDEF UNIX}
var
  St: Stat;
  E: Integer;
begin
  if fpStat(P, St) <> 0 then
  begin
    E := fpgeterrno;
    { only a missing file is no error }
    if E = ESysENOENT then
      Exit(False);
    PyRaise('OSError', OSErrorMsg(E, P));
  end;
  ADev := Int64(St.st_dev);
  AIno := Int64(St.st_ino);
  Result := True;
end;
{$ELSE}
var
  H: THandle;
  Info: BY_HANDLE_FILE_INFORMATION;
  W: UnicodeString;
  E: DWORD;
begin
  W := UnicodeString(P);
  { no access rights are asked for, only the information }
  H := CreateFileW(PWideChar(W), 0, FILE_SHARE_READ or FILE_SHARE_WRITE or
    FILE_SHARE_DELETE, nil, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    E := GetLastError;
    if (E = ERROR_FILE_NOT_FOUND) or (E = ERROR_PATH_NOT_FOUND) then
      Exit(False);
    PyRaise('OSError', OSErrorMsg(E, P));
  end;
  try
    if not GetFileInformationByHandle(H, Info) then
      PyRaise('OSError', OSErrorMsg(GetLastError, P));
    ADev := Info.dwVolumeSerialNumber;
    { Windows has this number in two halves }
    AIno := (Int64(Info.nFileIndexHigh) shl 32) or Info.nFileIndexLow;
  finally
    CloseHandle(H);
  end;
  Result := True;
end;
{$ENDIF}

{ os.fstat(stream.fileno()) dev/ino }
procedure OsFStatDevIno(S: TStream; out ADev, AIno: Int64);
{$IFDEF UNIX}
var
  St: Stat;
begin
  { only a stream with a file behind it has these numbers }
  if not (S is THandleStream) then
    PyRaise('io.UnsupportedOperation', 'fileno');
  if fpFStat(THandleStream(S).Handle, St) <> 0 then
    PyRaise('OSError', OSErrorMsg(fpgeterrno, ''));
  ADev := Int64(St.st_dev);
  AIno := Int64(St.st_ino);
end;
{$ELSE}
var
  Info: BY_HANDLE_FILE_INFORMATION;
begin
  if not (S is THandleStream) then
    PyRaise('io.UnsupportedOperation', 'fileno');
  if not GetFileInformationByHandle(THandleStream(S).Handle, Info) then
    PyRaise('OSError', OSErrorMsg(GetLastError, ''));
  ADev := Info.dwVolumeSerialNumber;
  AIno := (Int64(Info.nFileIndexHigh) shl 32) or Info.nFileIndexLow;
end;
{$ENDIF}

{ tm_wday: Monday = 0 }
function WeekDay(const T: TLogStructTime): Integer;
begin
  { the library counts Monday as 1 }
  Result := DayOfTheWeek(EncodeDate(T.DT.Date.Year, T.DT.Date.Month,
    T.DT.Date.Day)) - 1;
end;

{ ---- BaseRotatingHandler ---- }

constructor TLogBaseRotatingHandler.CreateBase(const AFilename,
  AMode: string; const AEncoding: string; ADelay: Boolean;
  const AErrors: string);
begin
  inherited CreateFile(AFilename, AMode, AEncoding, ADelay, AErrors);
  Mode := AMode;
  Encoding := AEncoding;
  Errors := AErrors;
  Namer := nil;
  Rotator := nil;
end;

procedure TLogBaseRotatingHandler.Emit(var Rec: TLogRecord);
begin
  { an error on the way must not stop the program }
  try
    if ShouldRollover(Rec) then
      DoRollover;
    inherited Emit(Rec);
  except
    on E: Exception do
      HandleError(Rec);
  end;
end;

function TLogBaseRotatingHandler.RotationFilename(
  const DefaultName: string): string;
begin
  { a program can build the names in its own way }
  if not Assigned(Namer) then
    Result := DefaultName
  else
    Result := Namer(DefaultName);
end;

procedure TLogBaseRotatingHandler.Rotate(const Source, Dest: string);
begin
  if not Assigned(Rotator) then
  begin
    { without the file there is nothing to move }
    if PathExists(Source) then
      OsRename(Source, Dest);
  end
  else
    Rotator(Source, Dest);
end;

{ ---- RotatingFileHandler ---- }

constructor TLogRotatingFileHandler.CreateRotating(const AFilename: string;
  const AMode: string; AMaxBytes: Int64; ABackupCount: Integer;
  const AEncoding: string; ADelay: Boolean; const AErrors: string);
var
  M, Enc: string;
begin
  M := AMode;
  { with mode w each start would throw the old text away }
  if AMaxBytes > 0 then
    M := 'a';
  Enc := AEncoding;
  if Pos('b', M) = 0 then
    if Enc = '' then
      Enc := 'utf-8';   { io.text_encoding(None) }
  CreateBase(AFilename, M, Enc, ADelay, AErrors);
  MaxBytes := AMaxBytes;
  BackupCount := ABackupCount;
end;

procedure TLogRotatingFileHandler.DoRollover;
var
  I: Integer;
  Sfn, Dfn: string;
  S: TStream;
begin
  { close the file first, as Windows cannot rename an open one }
  if (not FStreamIsNone) and (FStream <> nil) then
  begin
    S := FStream;
    FStream := nil;
    FStreamIsNone := True;
    S.Free;
  end;
  if BackupCount > 0 then
  begin
    { from the oldest to the newest, so nothing is lost }
    for I := BackupCount - 1 downto 1 do
    begin
      Sfn := RotationFilename(BaseFilename + '.' + IntToStr(I));
      Dfn := RotationFilename(BaseFilename + '.' + IntToStr(I + 1));
      if PathExists(Sfn) then
      begin
        { the oldest one falls out }
        if PathExists(Dfn) then
          OsRemove(Dfn);
        OsRename(Sfn, Dfn);
      end;
    end;
    { the newest old file always has the number 1 }
    Dfn := RotationFilename(BaseFilename + '.1');
    if PathExists(Dfn) then
      OsRemove(Dfn);
    Rotate(BaseFilename, Dfn);
  end;
  if not Delay then
  begin
    FStream := OpenFile;
    FStreamIsNone := False;
  end;
end;

function TLogRotatingFileHandler.ShouldRollover(var Rec: TLogRecord): Boolean;
var
  P: Int64;
  Msg: string;
begin
  { the size is needed, so the file must be open }
  if FStreamIsNone or (FStream = nil) then
  begin
    FStream := OpenFile;
    FStreamIsNone := False;
  end;
  if MaxBytes > 0 then
  begin
    P := FStream.Position;
    { one message is always written, even when it is too long }
    if P = 0 then
      Exit(False);
    Msg := FormatRecord(Rec) + #10;
    { Python counts characters here, not bytes }
    if P + CodePointLen(Msg) >= MaxBytes then
    begin
      { a device such as /dev/null cannot be moved }
      if PathExists(BaseFilename) and not PathIsFile(BaseFilename) then
        Exit(False);
      Exit(True);
    end;
  end;
  Result := False;
end;

{ ---- TimedRotatingFileHandler ---- }

constructor TLogTimedRotatingFileHandler.CreateTimed(const AFilename: string;
  const AWhen: string; AInterval: Int64; ABackupCount: Integer;
  const AEncoding: string; ADelay: Boolean; AUtc: Boolean;
  const AErrors: string);
begin
  { the same without a time of the day }
  CreateTimed(AFilename, AWhen, AInterval, ABackupCount, AEncoding, ADelay,
    AUtc, LogNoAtTime, AErrors);
end;

constructor TLogTimedRotatingFileHandler.CreateTimed(const AFilename: string;
  const AWhen: string; AInterval: Int64; ABackupCount: Integer;
  const AEncoding: string; ADelay, AUtc: Boolean; const AAtTime: TLogAtTime;
  const AErrors: string);
var
  Enc, Pat, Filename: string;
  T: Int64;
begin
  Enc := AEncoding;
  if Enc = '' then
    Enc := 'utf-8';   { io.text_encoding(None) }
  CreateBase(AFilename, 'a', Enc, ADelay, AErrors);
  When := UpperCase(AWhen);
  BackupCount := ABackupCount;
  Utc := AUtc;
  AtTime := AAtTime;
  { each kind has a length in seconds, a name and a pattern for it }
  if When = 'S' then
  begin
    Interval := 1;
    Suffix := '%Y-%m-%d_%H-%M-%S';
    Pat := '(?<!\d)\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2}(?!\d)';
  end
  else if When = 'M' then
  begin
    Interval := 60;
    Suffix := '%Y-%m-%d_%H-%M';
    Pat := '(?<!\d)\d{4}-\d{2}-\d{2}_\d{2}-\d{2}(?!\d)';
  end
  else if When = 'H' then
  begin
    Interval := 60 * 60;
    Suffix := '%Y-%m-%d_%H';
    Pat := '(?<!\d)\d{4}-\d{2}-\d{2}_\d{2}(?!\d)';
  end
  else if (When = 'D') or (When = 'MIDNIGHT') then
  begin
    Interval := 60 * 60 * 24;
    Suffix := '%Y-%m-%d';
    Pat := '(?<!\d)\d{4}-\d{2}-\d{2}(?!\d)';
  end
  { W0 to W6, for one day of the week }
  else if (When <> '') and (When[1] = 'W') then
  begin
    Interval := 60 * 60 * 24 * 7;
    if CodePointLen(When) <> 2 then
      PyRaise('ValueError', 'You must specify a day for weekly rollover ' +
        'from 0 to 6 (0 is Monday): ' + When);
    if (When[2] < '0') or (When[2] > '6') then
      PyRaise('ValueError', 'Invalid day specified for weekly rollover: ' +
        When);
    DayOfWeek := Ord(When[2]) - Ord('0');
    Suffix := '%Y-%m-%d';
    Pat := '(?<!\d)\d{4}-\d{2}-\d{2}(?!\d)';
  end
  else
    PyRaise('ValueError', 'Invalid rollover interval specified: ' + When);
  ExtMatch := TRePattern.Create(Pat, RE_ASCII);
  { so every second or third day can be asked for }
  Interval := Interval * AInterval;
  Filename := BaseFilename;
  { count from the last change, so a restart does not matter }
  if PathExists(Filename) then
    T := OsMTime(Filename)
  else
    T := Trunc(LogTime);
  RolloverAt := ComputeRollover(T);
end;

destructor TLogTimedRotatingFileHandler.Destroy;
begin
  FreeAndNil(ExtMatch);
  inherited Destroy;
end;

function TLogTimedRotatingFileHandler.ComputeRollover(
  CurrentTime: Int64): Int64;
var
  T: TLogStructTime;
  CurrentHour, CurrentMinute, CurrentSecond, CurrentDay, Day,
    DaysToWait, DstNow, DstAtRollover: Integer;
  RotateTs, R, Addend: Int64;
begin
  { the simple kinds: just add }
  Result := CurrentTime + Interval;
  { these two are tied to a time of the day }
  if (When = 'MIDNIGHT') or ((When <> '') and (When[1] = 'W')) then
  begin
    if Utc then
      T := LogGmTime(CurrentTime)
    else
      T := LogLocalTime(CurrentTime);
    CurrentHour := T.DT.Time.Hour;
    CurrentMinute := T.DT.Time.Minute;
    CurrentSecond := T.DT.Time.Second;
    CurrentDay := WeekDay(T);
    if not AtTime.Present then
      RotateTs := MIDNIGHT
    else
      { the time of the day in seconds }
      RotateTs := (AtTime.Hour * 60 + AtTime.Minute) * 60 + AtTime.Second;
    { so long until that time comes }
    R := RotateTs - ((CurrentHour * 60 + CurrentMinute) * 60 +
      CurrentSecond);
    { it is over for today, so take tomorrow }
    if R <= 0 then
    begin
      R := R + MIDNIGHT;
      CurrentDay := (CurrentDay + 1) mod 7;
    end;
    Result := CurrentTime + R;
    { now find the right day of the week }
    if When[1] = 'W' then
    begin
      Day := CurrentDay;
      if Day <> DayOfWeek then
      begin
        if Day < DayOfWeek then
          DaysToWait := DayOfWeek - Day
        else
          { only next week }
          DaysToWait := 6 - Day + DayOfWeek + 1;
        Result := Result + DaysToWait * MIDNIGHT;
      end;
      { a week is in it already; add more for a longer interval }
      Result := Result + Interval - MIDNIGHT * 7;
    end
    else
      Result := Result + Interval - MIDNIGHT;
    { the clock may change before that time }
    if not Utc then
    begin
      DstNow := T.IsDst;
      DstAtRollover := LogLocalTime(Result).IsDst;
      if DstNow <> DstAtRollover then
      begin
        { summer time begins in between, so one hour less }
        if DstNow = 0 then
        begin
          Addend := -3600;
          { that hour does not exist, so stay }
          if LogLocalTime(Result - 3600).IsDst = 0 then
            Addend := 0;
        end
        else
          { summer time ends in between, so one hour more }
          Addend := 3600;
        Result := Result + Addend;
      end;
    end;
  end;
end;

function TLogTimedRotatingFileHandler.ShouldRollover(
  var Rec: TLogRecord): Boolean;
var
  T: Int64;
begin
  T := Trunc(LogTime);
  if T >= RolloverAt then
  begin
    { a device such as /dev/null cannot be moved, so wait again }
    if PathExists(BaseFilename) and not PathIsFile(BaseFilename) then
    begin
      RolloverAt := ComputeRollover(T);
      Exit(False);
    end;
    Exit(True);
  end;
  Result := False;
end;

{ few names, so a simple way is enough }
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

function TLogTimedRotatingFileHandler.GetFilesToDelete: TStringArray;
var
  DirName, BaseName, Prefix, FileName, Dfn: string;
  FileNames, Res: TStringArray;
  I, N, PLen: Integer;
  M, M2: TReMatch;
begin
  DirName := ExtractFileDir(BaseFilename);
  BaseName := ExtractFileName(BaseFilename);
  FileNames := OsListDir(DirName);
  Res := nil;
  N := 0;
  { the names are known: base, dot and date }
  if not Assigned(Namer) then
  begin
    Prefix := BaseName + '.';
    PLen := Length(Prefix);
    for I := 0 to High(FileNames) do
    begin
      FileName := FileNames[I];
      if Copy(FileName, 1, PLen) = Prefix then
      begin
        { the rest must be a date and nothing else }
        M := ExtMatch.FullMatch(Copy(FileName, PLen + 1, MaxInt));
        if M <> nil then
        begin
          M.Free;
          SetLength(Res, N + 1);
          Res[N] := IncludeTrailingPathDelimiter(DirName) + FileName;
          Inc(N);
        end;
      end;
    end;
  end
  { the program builds the names, so try each date that is found }
  else
  begin
    for I := 0 to High(FileNames) do
    begin
      FileName := FileNames[I];
      M := ExtMatch.Search(FileName);
      while M <> nil do
      begin
        M2 := nil;
        try
          Dfn := Namer(BaseFilename + '.' + M.Group(0));
          { the same name comes out, so it is one of ours }
          if ExtractFileName(Dfn) = FileName then
          begin
            SetLength(Res, N + 1);
            Res[N] := IncludeTrailingPathDelimiter(DirName) + FileName;
            Inc(N);
          end
          else
            { not this one, so look for another date behind it }
            M2 := ExtMatch.Search(FileName, M.Start(0) + 1);
        finally
          M.Free;
        end;
        M := M2;
      end;
    end;
  end;
  { there are fewer than may stay }
  if N < BackupCount then
    Res := nil
  else
  begin
    { the dates sort like texts, so the oldest come first }
    SortStrings(Res);
    { the newest ones stay }
    SetLength(Res, N - BackupCount);
  end;
  Result := Res;
end;

procedure TLogTimedRotatingFileHandler.DoRollover;
var
  CurrentTime, T: Int64;
  TimeTuple: TLogStructTime;
  DstNow, DstThen, Addend: Integer;
  Dfn: string;
  S: TStream;
  Del: TStringArray;
  I: Integer;
begin
  CurrentTime := Trunc(LogTime);
  { the name tells when the file was begun }
  T := RolloverAt - Interval;
  if Utc then
    TimeTuple := LogGmTime(T)
  else
  begin
    TimeTuple := LogLocalTime(T);
    DstNow := LogLocalTime(CurrentTime).IsDst;
    DstThen := TimeTuple.IsDst;
    { the clock was changed since then }
    if DstNow <> DstThen then
    begin
      if DstNow <> 0 then
        Addend := 3600
      else
        Addend := -3600;
      TimeTuple := LogLocalTime(T + Addend);
    end;
  end;
  Dfn := RotationFilename(BaseFilename + '.' +
    LogStrftime(Suffix, TimeTuple));
  if PathExists(Dfn) then
    Exit;   { Already rolled over. }
  { close the file first, as Windows cannot rename an open one }
  if (not FStreamIsNone) and (FStream <> nil) then
  begin
    S := FStream;
    FStream := nil;
    FStreamIsNone := True;
    S.Free;
  end;
  Rotate(BaseFilename, Dfn);
  { throw away what is too old }
  if BackupCount > 0 then
  begin
    Del := GetFilesToDelete;
    for I := 0 to High(Del) do
      OsRemove(Del[I]);
  end;
  if not Delay then
  begin
    FStream := OpenFile;
    FStreamIsNone := False;
  end;
  { the next time counts from now }
  RolloverAt := ComputeRollover(CurrentTime);
end;

{ ---- WatchedFileHandler ---- }

constructor TLogWatchedFileHandler.CreateWatched(const AFilename: string;
  const AMode: string; const AEncoding: string; ADelay: Boolean;
  const AErrors: string);
var
  Enc: string;
begin
  Enc := AEncoding;
  if Pos('b', AMode) = 0 then
    if Enc = '' then
      Enc := 'utf-8';   { io.text_encoding(None) }
  inherited CreateFile(AFilename, AMode, Enc, ADelay, AErrors);
  { numbers that no file has }
  Dev := -1;
  Ino := -1;
  StatStream;
end;

procedure TLogWatchedFileHandler.StatStream;
begin
  if (not FStreamIsNone) and (FStream <> nil) then
    OsFStatDevIno(FStream, Dev, Ino);
end;

procedure TLogWatchedFileHandler.ReopenIfNeeded;
var
  Found: Boolean;
  D, I: Int64;
  S: TStream;
begin
  D := 0;
  I := 0;
  { the file under this name may be another one now }
  Found := OsStatDevIno(BaseFilename, D, I);
  { another program has moved or removed it }
  if (not Found) or (D <> Dev) or (I <> Ino) then
  begin
    if (not FStreamIsNone) and (FStream <> nil) then
    begin
      Flush;
      S := FStream;
      FStream := nil;
      FStreamIsNone := True;
      { let go of the old file and open the new one }
      S.Free;
      FStream := OpenFile;
      FStreamIsNone := False;
      { remember the numbers of the new file }
      StatStream;
    end;
  end;
end;

procedure TLogWatchedFileHandler.Emit(var Rec: TLogRecord);
begin
  ReopenIfNeeded;
  inherited Emit(Rec);
end;

{ ---- BufferingHandler ---- }

constructor TLogBufferingHandler.CreateBuffering(ACapacity: Integer);
begin
  Create(LOG_NOTSET);
  Capacity := ACapacity;
  Buffer := nil;
end;

function TLogBufferingHandler.ShouldFlush(const Rec: TLogRecord): Boolean;
begin
  Result := Length(Buffer) >= Capacity;
end;

procedure TLogBufferingHandler.Emit(var Rec: TLogRecord);
begin
  SetLength(Buffer, Length(Buffer) + 1);
  { a copy of the record, so later changes do not matter }
  Buffer[High(Buffer)] := Rec;
  if ShouldFlush(Rec) then
    Flush;
end;

procedure TLogBufferingHandler.Flush;
begin
  Acquire;
  try
    Buffer := nil;
  finally
    Release;
  end;
end;

procedure TLogBufferingHandler.CloseBuffering;
begin
  { also when the last flush fails }
  try
    Flush;
  finally
    inherited Close;
  end;
end;

procedure TLogBufferingHandler.Close;
begin
  CloseBuffering;
end;

{ ---- MemoryHandler ---- }

constructor TLogMemoryHandler.CreateMemory(ACapacity: Integer;
  AFlushLevel: Integer; ATarget: TLogHandler; AFlushOnClose: Boolean);
begin
  CreateBuffering(ACapacity);
  FlushLevel := AFlushLevel;
  Target := ATarget;
  FFlushOnClose := AFlushOnClose;
end;

function TLogMemoryHandler.ShouldFlush(const Rec: TLogRecord): Boolean;
begin
  { full, or a message that is too important to wait }
  Result := (Length(Buffer) >= Capacity) or (Rec.LevelNo >= FlushLevel);
end;

procedure TLogMemoryHandler.SetTarget(ATarget: TLogHandler);
begin
  Acquire;
  try
    Target := ATarget;
  finally
    Release;
  end;
end;

procedure TLogMemoryHandler.Flush;
var
  I: Integer;
begin
  Acquire;
  try
    { without a target the records are kept }
    if Target <> nil then
    begin
      for I := 0 to High(Buffer) do
        Target.Handle(Buffer[I]);
      Buffer := nil;
    end;
  finally
    Release;
  end;
end;

procedure TLogMemoryHandler.Close;
begin
  try
    if FFlushOnClose then
      Flush;
  finally
    Acquire;
    try
      { no more records from here on }
      Target := nil;
      CloseBuffering;
    finally
      Release;
    end;
  end;
end;

function TLogMemoryHandler.FlushOnClose: Boolean;
begin
  Result := FFlushOnClose;
end;

{ ---- the queue ---- }

constructor TLogQueue.Create(AMaxSize: Integer; ATaskDone: Boolean);
begin
  inherited Create;
  InitCriticalSection(FLock);
  FEvent := RTLEventCreate;
  FDoneEvent := RTLEventCreate;
  FMaxSize := AMaxSize;
  FTaskDone := ATaskDone;
  { grows when needed }
  SetLength(FItems, 16);
  FHead := 0;
  FCount := 0;
  FUnfinished := 0;
end;

destructor TLogQueue.Destroy;
begin
  RTLEventDestroy(FEvent);
  RTLEventDestroy(FDoneEvent);
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TLogQueue.Put(const Item: TLogQueueItem; Block: Boolean);
var
  NewItems: array of TLogQueueItem;
  I: Integer;
begin
  while True do
  begin
    EnterCriticalSection(FLock);
    { 0 or less means no limit; the lock stays with us }
    if (FMaxSize <= 0) or (FCount < FMaxSize) then
      Break;
    LeaveCriticalSection(FLock);
    if not Block then
      PyRaise('queue.Full', '');
    { wait a little, as nobody tells when there is room }
    Sleep(1);
  end;
  try
    { the ring is full, so take one of double size }
    if FCount = Length(FItems) then
    begin
      NewItems := nil;
      SetLength(NewItems, Length(FItems) * 2);
      for I := 0 to FCount - 1 do
        { from the oldest on, so the ring starts at 0 again }
        NewItems[I] := FItems[(FHead + I) mod Length(FItems)];
      FItems := NewItems;
      FHead := 0;
    end;
    FItems[(FHead + FCount) mod Length(FItems)] := Item;
    Inc(FCount);
    Inc(FUnfinished);
    { wake up the one who waits }
    RTLEventSetEvent(FEvent);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TLogQueue.PutNoWait(const Item: TLogQueueItem);
begin
  Put(Item, False);
end;

function TLogQueue.Get(Block: Boolean): TLogQueueItem;
begin
  while True do
  begin
    EnterCriticalSection(FLock);
    try
      if FCount > 0 then
      begin
        Result := FItems[FHead];
        { let go of the texts in it }
        FItems[FHead] := Default(TLogQueueItem);
        FHead := (FHead + 1) mod Length(FItems);
        Dec(FCount);
        Exit;
      end;
      { reset under the lock, so no new item is missed }
      RTLEventResetEvent(FEvent);
    finally
      LeaveCriticalSection(FLock);
    end;
    if not Block then
      PyRaise('queue.Empty', '');
    { look again after a while in any case }
    RTLEventWaitFor(FEvent, 50);
  end;
end;

function TLogQueue.GetNoWait: TLogQueueItem;
begin
  Result := Get(False);
end;

function TLogQueue.QSize: Integer;
begin
  EnterCriticalSection(FLock);
  try
    Result := FCount;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TLogQueue.Empty: Boolean;
begin
  Result := QSize = 0;
end;

function TLogQueue.HasTaskDone: Boolean;
begin
  Result := FTaskDone;
end;

procedure TLogQueue.TaskDone;
begin
  if not FTaskDone then
    PyRaise('AttributeError',
      '''_queue.SimpleQueue'' object has no attribute ''task_done''');
  EnterCriticalSection(FLock);
  try
    if FUnfinished <= 0 then
      PyRaise('ValueError', 'task_done() called too many times');
    Dec(FUnfinished);
    if FUnfinished = 0 then
      { all is done, so wake up those in Join }
      RTLEventSetEvent(FDoneEvent);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TLogQueue.Join;
begin
  if not FTaskDone then
    PyRaise('AttributeError',
      '''_queue.SimpleQueue'' object has no attribute ''join''');
  while True do
  begin
    EnterCriticalSection(FLock);
    try
      if FUnfinished = 0 then
        Exit;
      RTLEventResetEvent(FDoneEvent);
    finally
      LeaveCriticalSection(FLock);
    end;
    RTLEventWaitFor(FDoneEvent, 50);
  end;
end;

{ ---- QueueHandler ---- }

constructor TLogQueueHandler.CreateQueue(AQueue: TLogQueue);
begin
  Create(LOG_NOTSET);
  Queue := AQueue;
  Listener := nil;
end;

procedure TLogQueueHandler.Enqueue(const Rec: TLogRecord);
begin
  { never wait, as this is the thread of the program }
  Queue.PutNoWait(LogQueueRecord(Rec));
end;

function TLogQueueHandler.Prepare(var Rec: TLogRecord): TLogRecord;
var
  Msg: string;
begin
  { the finished text, as the values may not live long enough }
  Msg := FormatRecord(Rec);
  Result := Rec;   { copy.copy(record) }
  Result.Message := Msg;
  Result.HasMessage := True;
  Result.Msg := Msg;
  { it is formatted already, so no values and no error are left }
  Result.Args := JsonNull;
  Result.ExcInfo := LogExcInfoNone;
  Result.ExcText := '';
  Result.ExcTextIsNone := True;
  Result.StackInfo := '';
  Result.StackInfoIsNone := True;
end;

procedure TLogQueueHandler.Emit(var Rec: TLogRecord);
begin
  try
    Enqueue(Prepare(Rec));
  except
    on E: Exception do
      HandleError(Rec);
  end;
end;

{ ---- QueueListener ---- }

type
  TListenerThread = class(TThread)
  private
    FListener: TLogQueueListener;
  protected
    procedure Execute; override;
  public
    constructor Create(AListener: TLogQueueListener);
  end;

constructor TListenerThread.Create(AListener: TLogQueueListener);
begin
  FListener := AListener;
  { the owner frees it }
  FreeOnTerminate := False;
  inherited Create(True);
end;

procedure TListenerThread.Execute;
begin
  FListener.Monitor;
end;

constructor TLogQueueListener.Create(AQueue: TLogQueue;
  const AHandlers: array of TLogHandler; ARespectHandlerLevel: Boolean);
var
  I: Integer;
begin
  inherited Create;
  Queue := AQueue;
  Handlers := nil;
  SetLength(Handlers, Length(AHandlers));
  for I := 0 to High(AHandlers) do
    Handlers[I] := AHandlers[I];
  FThread := nil;
  RespectHandlerLevel := ARespectHandlerLevel;
end;

destructor TLogQueueListener.Destroy;
begin
  if FThread <> nil then
  { wait for it, as it uses this object }
  begin
    FThread.WaitFor;
    FreeAndNil(FThread);
  end;
  inherited Destroy;
end;

function TLogQueueListener.Dequeue(Block: Boolean): TLogQueueItem;
begin
  Result := Queue.Get(Block);
end;

procedure TLogQueueListener.Start;
begin
  FThread := TListenerThread.Create(Self);
  FThread.Start;
end;

function TLogQueueListener.Prepare(const Rec: TLogRecord): TLogRecord;
begin
  { a class below can change the record here }
  Result := Rec;
end;

procedure TLogQueueListener.Handle(const Rec: TLogRecord);
var
  R: TLogRecord;
  I: Integer;
  Process: Boolean;
begin
  R := Prepare(Rec);
  for I := 0 to High(Handlers) do
  begin
    { normally each handler gets all records }
    if not RespectHandlerLevel then
      Process := True
    else
      Process := R.LevelNo >= Handlers[I].Level;
    if Process then
      Handlers[I].Handle(R);
  end;
end;

procedure TLogQueueListener.Monitor;
var
  Q: TLogQueue;
  HasTaskDone: Boolean;
  Item: TLogQueueItem;
begin
  Q := Queue;
  HasTaskDone := Q.HasTaskDone;
  while True do
  begin
    { one record after the other, until the mark for the end }
    try
      Item := Dequeue(True);
      if Item.IsNone then
      begin
        if HasTaskDone then
          Q.TaskDone;
        Break;
      end;
      { here the handlers do the slow work }
      Handle(Item.Rec);
      if HasTaskDone then
        Q.TaskDone;
    except
      on E: ELoggingError do
        { the queue was closed }
        if E.PyType = 'queue.Empty' then
          Break
        else
          raise;
    end;
  end;
end;

procedure TLogQueueListener.EnqueueSentinel;
begin
  Queue.PutNoWait(LogQueueSentinel);
end;

procedure TLogQueueListener.Stop;
begin
  { all records before this one are still handled }
  EnqueueSentinel;
  { it was never started }
  if FThread = nil then
    PyRaise('AttributeError', '''NoneType'' object has no attribute ''join''');
  FThread.WaitFor;
  FreeAndNil(FThread);
end;

{ ---- NTEventLogHandler ---- }

{$IFDEF WINDOWS}
const
  EVENT_KEY = 'SYSTEM\CurrentControlSet\Services\EventLog\';

function EV_RegisterEventSourceW(Server, Source: PWideChar): THandle;
  stdcall; external 'advapi32.dll' name 'RegisterEventSourceW';
function EV_DeregisterEventSource(Log: THandle): LongBool;
  stdcall; external 'advapi32.dll' name 'DeregisterEventSource';
function EV_ReportEventW(Log: THandle; Kind, Category: Word;
  EventId: DWORD; Sid: Pointer; NumStrings: Word; DataSize: DWORD;
  Strings: PPWideChar; Data: Pointer): LongBool;
  stdcall; external 'advapi32.dll' name 'ReportEventW';
function EV_RegCreateKeyExW(Key: PtrUInt; SubKey: PWideChar;
  Reserved: DWORD; AClass: PWideChar; Options, Sam: DWORD; Sec: Pointer;
  out NewKey: PtrUInt; Disposition: Pointer): LongInt;
  stdcall; external 'advapi32.dll' name 'RegCreateKeyExW';
function EV_RegSetValueExW(Key: PtrUInt; ValueName: PWideChar;
  Reserved, Kind: DWORD; Data: Pointer; Size: DWORD): LongInt;
  stdcall; external 'advapi32.dll' name 'RegSetValueExW';
function EV_RegCloseKey(Key: PtrUInt): LongInt;
  stdcall; external 'advapi32.dll' name 'RegCloseKey';

{ the strings hold UTF-8, whatever their code page says }
function EventWide(const S: string): UnicodeString;
begin
  Result := UTF8Decode(S);
end;

procedure CheckEventCode(Code: DWORD);
begin
  if Code <> 0 then
    raise PyErrors.PyWindowsError(Code);
end;
{$ENDIF}

constructor TLogNTEventLogHandler.CreateEventLog(const AAppName, ADllName,
  ALogType: string);
begin
  inherited Create;
  AppName := AAppName;
  LogType := ALogType;
  DllName := ADllName;
  if DllName = '' then
    { its messages 1 to 1000 are the text that comes with them }
    DllName := '%SystemRoot%\System32\EventCreate.exe';
  if not Available then
  begin
    WriteLn('The Python Win32 extensions for NT (service, event ' +
      'logging) appear not to be available.');
    Exit;
  end;
  { Administrative privileges are required to add a source to the registry.
    This may not be available for a user that just wants to add to an
    existing source - handle this specific case. }
  try
    AddSource;
  except
    on E: EPyOSError do
      { not access denied }
      if E.WinError <> 5 then
        raise;
  end;
end;

function TLogNTEventLogHandler.Available: Boolean;
begin
  Result := {$IFDEF WINDOWS}True{$ELSE}False{$ENDIF};
end;

{ win32evtlogutil.AddSourceToRegistry }
procedure TLogNTEventLogHandler.AddSource;
{$IFDEF WINDOWS}
const
  { HKEY_LOCAL_MACHINE, KEY_SET_VALUE, REG_EXPAND_SZ and REG_DWORD }
  MACHINE = PtrUInt(PtrInt(LongInt($80000002)));
  SET_VALUE = 2;
  KIND_EXPAND = 2;
  KIND_DWORD = 4;
var
  Key: PtrUInt;
  Path: UnicodeString;
  Types: DWORD;
begin
  CheckEventCode(EV_RegCreateKeyExW(MACHINE,
    PWideChar(EventWide(EVENT_KEY + LogType + '\' + AppName)), 0, nil, 0,
    SET_VALUE, nil, Key, nil));
  try
    Path := EventWide(DllName);
    { its size in bytes, with the zero at the end }
    CheckEventCode(EV_RegSetValueExW(Key, 'EventMessageFile', 0, KIND_EXPAND,
      PWideChar(Path), (Length(Path) + 1) * 2));
    Types := EVENTLOG_ERROR_TYPE or EVENTLOG_WARNING_TYPE or
      EVENTLOG_INFORMATION_TYPE;
    CheckEventCode(EV_RegSetValueExW(Key, 'TypesSupported', 0, KIND_DWORD,
      @Types, SizeOf(Types)));
  finally
    EV_RegCloseKey(Key);
  end;
end;
{$ELSE}
begin
end;
{$ENDIF}

{ win32evtlogutil.ReportEvent }
procedure TLogNTEventLogHandler.ReportEvent(EventId, Category: LongWord;
  Kind: Word; const Text: string);
{$IFDEF WINDOWS}
var
  Log: THandle;
  Wide: UnicodeString;
  Strings: array[0..0] of PWideChar;
begin
  Log := EV_RegisterEventSourceW(nil, PWideChar(EventWide(AppName)));
  if Log = 0 then
    raise PyErrors.PyWindowsError(GetLastError);
  try
    Wide := EventWide(Text);
    Strings[0] := PWideChar(Wide);
    if not EV_ReportEventW(Log, Kind, Category, EventId, nil, 1, 0,
      @Strings[0], nil) then
      raise PyErrors.PyWindowsError(GetLastError);
  finally
    EV_DeregisterEventSource(Log);
  end;
end;
{$ELSE}
begin
end;
{$ENDIF}

{ Return the message ID for the event record: 1 is the message that is the
  text alone. A program with messages of its own can override it. }
function TLogNTEventLogHandler.GetMessageID(const Rec: TLogRecord): LongWord;
begin
  Result := 1;
end;

function TLogNTEventLogHandler.GetEventCategory(const Rec: TLogRecord):
  LongWord;
begin
  Result := 0;
end;

function TLogNTEventLogHandler.GetEventType(const Rec: TLogRecord): Word;
begin
  { the typemap; levels of a program's own count as errors }
  case Rec.LevelNo of
    LOG_DEBUG, LOG_INFO: Result := EVENTLOG_INFORMATION_TYPE;
    LOG_WARNING: Result := EVENTLOG_WARNING_TYPE;
  else
    Result := EVENTLOG_ERROR_TYPE;
  end;
end;

procedure TLogNTEventLogHandler.Emit(var Rec: TLogRecord);
var
  Id, Category: LongWord;
  Kind: Word;
begin
  if not Available then
    Exit;
  try
    Id := GetMessageID(Rec);
    Category := GetEventCategory(Rec);
    Kind := GetEventType(Rec);
    ReportEvent(Id, Category, Kind, FormatRecord(Rec));
  except
    on Exception do
      HandleError(Rec);
  end;
end;

end.
