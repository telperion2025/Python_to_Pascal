unit Logging;

{ Logging - Free Pascal translation of CPython 3.12 Lib/logging/
  __init__.py (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt).

  The translation follows __init__.py class by class: the level maps
  and _checkLevel, LogRecord (with getMessage doing the full str %
  operator of Objects/unicodeobject.c PyUnicode_Format, mapping
  arguments included), the record factory and makeLogRecord,
  PercentStyle/StrFormatStyle/StringTemplateStyle with their
  validation regular expressions, Formatter (formatTime with a
  converter, formatException, formatStack, defaults), Buffering-
  Formatter, Filter and Filterer (filter objects, plain functions and
  methods; a filter can replace the record), the handler registry,
  Handler with its own recursive lock, handleError, StreamHandler,
  FileHandler, _StderrHandler and lastResort, PlaceHolder and Manager
  (_fixupParents/_fixupChildren, the per-logger level cache and
  _clear_cache), Logger (findCaller with stacklevel, makeRecord with
  extra, _log, handle, callHandlers, getChild/getChildren), RootLogger,
  LoggerAdapter, basicConfig, the module-level functions, disable,
  shutdown, NullHandler and captureWarnings.

  Adaptations (see NOTICE.md):
  - Python objects passed as message arguments, extra values and
    formatter defaults are TJsonValue (None, bool, int, float, str,
    list, dict; StringX.PyTuple marks an array as a tuple). A
    record's args is a tuple or an object (the mapping, after
    LogRecord's one-mapping rule). Ints are Int64; float-to-int
    conversion for %d is exact through BigNum. The message itself is
    a string. StrFormatStyle renders in markup order as str.format
    does (Objects/stringlib/unicode_format.h), with field access,
    conversions and format specs from StringX.TStringFormatter.
  - LogRecords are value records passed by var down the handle chain,
    so Formatter.format's writes (message, asctime, exc_text) are seen
    by later handlers as they are in CPython. Attributes that CPython
    can set to None carry an IsNone flag; extra attributes are a
    name/value list. A filter that returns a replacement record gets a
    copy of the current record to change; buffering handlers keep
    copies.
  - Exception info is a TLogExcInfo (type name, str() of the value and
    an optional pre-formatted traceback block). An exception that was
    never raised has no traceback in CPython either, so formatException
    prints "Type: message" in both. exc_info=True takes the exception
    being handled (ExceptObject) or, outside a handler, (None, None,
    None), which formats as "NoneType: None" as in CPython.
  - findCaller walks the Pascal call stack (get_frame/
    get_caller_frame) and reads file, line and routine names from the
    line-info unit, skipping frames in Logging.pas the way CPython
    skips frames in logging/__init__.py. Without -gl line info the
    result is CPython's fallback ("(unknown file)", 0, "(unknown
    function)"). Routine names are as the debug info spells them
    (upper case). stack_info=True formats the same frames as
    "Stack (most recent call last):" plus File lines without source.
    LogFindCallerHook replaces the walker.
  - handleError writes "--- Logging error ---", the exception line,
    "Call stack:" and the Logged from file/line fallback (CPython
    prints Python tracebacks there), then the Message and Arguments
    lines, to LogStderr (nil = the process stderr).
  - Errors raised to callers are ELoggingError carrying the Python
    exception class name in PyType, with CPython's messages.
  - time.time() is LogTimeHook (default: the system clock in UTC);
    Formatter.converter is a TLogTimeConverter (LogLocalTime uses the
    TZ variable or /etc/localtime through ZoneInfo, LogGmTime is
    time.gmtime) and strftime is DateTimeX.DateTimeFormat with %Z
    taken from the converter.
  - thread/threadName come from GetCurrentThreadID (MainThread for the
    main thread, else LogThreadNameHook or 'Thread-<id>'); taskName is
    None (no asyncio tasks).
  - Logger.warn/LoggerAdapter.warn do not emit the DeprecationWarning.
  - Loggers are owned by the manager. Handlers, formatters and filters
    belong to whoever created them, except the handlers and formatter
    basicConfig creates, which the unit frees at finalization.
  - captureWarnings hooks the Warnings unit's showwarning hook.
  - FileHandler streams opened in append mode write at the current end
    of the file on every write, as O_APPEND does.
  - logging.handlers is the LoggingHandlers unit and logging.config the
    LoggingConfig unit. The old TLogCaptureHandler convenience class of the
    previous subset is gone.

  Verification: 6938 CPython 3.12.13 goldens (src/logging_goldens.py):
  the % operator, Formatter.format over random records and styles,
  style validation, and scripted logger/handler/filter/adapter/
  basicConfig sessions compared by their stream and stderr output. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json, DateTimeX, Warnings;

type
  TLogValue = TJsonValue;
  TLogValueArray = array of TJsonValue;

  { An exception logging raises; PyType is the Python class name. }
  ELoggingError = class(Exception)
  public
    PyType: string;
    { __cause__ ("raise ... from e"); owned }
    Cause: Exception;
    constructor CreatePy(const APyType, AMsg: string);
    destructor Destroy; override;
  end;

  TLogExcInfo = record
    Present: Boolean;     { exc_info is not None }
    TypeName: string;     { '' = (None, None, None) }
    Message: string;      { str(exc) }
    Traceback: string;    { optional "Traceback ..." block, LF-terminated }
  end;

  TLogRecord = record
    Name: string;
    NameIsNone: Boolean;
    Msg: string;
    Args: TLogValue;               { array = tuple, object = mapping }
    LevelName: string;
    LevelNo: Integer;
    Pathname: string;
    Filename: string;
    Module: string;
    ExcInfo: TLogExcInfo;
    ExcText: string;
    ExcTextIsNone: Boolean;
    StackInfo: string;
    StackInfoIsNone: Boolean;
    Lineno: Integer;
    FuncName: string;
    FuncNameIsNone: Boolean;
    Created: Double;
    Msecs: Double;
    RelativeCreated: Double;
    Thread: Int64;
    ThreadIsNone: Boolean;
    ThreadName: string;
    ThreadNameIsNone: Boolean;
    ProcessName: string;
    ProcessNameIsNone: Boolean;
    Process: Int64;
    ProcessIsNone: Boolean;
    TaskName: string;
    TaskNameIsNone: Boolean;
    ExtraNames: TStringArray;      { attributes added by extra/filters }
    ExtraValues: TLogValueArray;
    Message: string;
    HasMessage: Boolean;
    Asctime: string;
    HasAsctime: Boolean;
  end;
  PLogRecord = ^TLogRecord;
  TLogRecordArray = array of TLogRecord;

  { logging keyword arguments: exc_info, extra, stack_info, stacklevel }
  TLogExcMode = (lemNone, lemCurrent, lemGiven);
  TLogKw = record
    ExcMode: TLogExcMode;
    Exc: TLogExcInfo;
    HasExtra: Boolean;
    ExtraNames: TStringArray;
    ExtraValues: TLogValueArray;
    StackInfo: Boolean;
    StackLevel: Integer;
  end;

  TLogRecordFactory = function(const AName: string; ALevel: Integer;
    const Pathname: string; Lineno: Integer; const Msg: string;
    const Args: TLogValue; const ExcInfo: TLogExcInfo;
    const Func: string; FuncIsNone: Boolean; const SInfo: string;
    SInfoIsNone: Boolean): TLogRecord;

  { struct_time as the converter returns it }
  TLogStructTime = record
    DT: TDateTimeRec;     { HasTz/OffsetSeconds = tm_gmtoff }
    Zone: string;         { tm_zone }
    IsDst: Integer;       { tm_isdst }
  end;
  TLogTimeConverter = function(Secs: Double): TLogStructTime;

  TLogCallerInfo = record
    Filename: string;
    Lineno: Integer;
    FuncName: string;
    StackInfo: string;
    StackInfoIsNone: Boolean;
  end;
  TLogFindCallerFunc = function(StackInfo: Boolean;
    StackLevel: Integer): TLogCallerInfo;

  { ---- filters ---- }

  TLogFilterVerdict = (lfvReject, lfvAccept, lfvReplace);

  { logging.Filter. Filter may change Rec in place (shared with later
    filters and handlers, as CPython's record object is) or fill
    NewRec, which starts as a copy of Rec, and return lfvReplace. }
  TLogFilter = class
  public
    Name: string;
    NLen: Integer;
    constructor Create(const AName: string = '');
    function Filter(var Rec: TLogRecord;
      var NewRec: TLogRecord): TLogFilterVerdict; virtual;
  end;

  TLogFilterFunc = function(var Rec: TLogRecord;
    var NewRec: TLogRecord): TLogFilterVerdict;
  TLogFilterMethod = function(var Rec: TLogRecord;
    var NewRec: TLogRecord): TLogFilterVerdict of object;

  TLogFilterEntry = record
    Obj: TLogFilter;
    Fn: TLogFilterFunc;
    Meth: TLogFilterMethod;
  end;

  TLogFilterer = class
  public
    Filters: array of TLogFilterEntry;
    procedure AddFilter(F: TLogFilter); overload;
    procedure AddFilter(F: TLogFilterFunc); overload;
    procedure AddFilter(F: TLogFilterMethod); overload;
    procedure RemoveFilter(F: TLogFilter); overload;
    procedure RemoveFilter(F: TLogFilterFunc); overload;
    procedure RemoveFilter(F: TLogFilterMethod); overload;
    { Filterer.filter: False, or True with Final set to the record the
      caller goes on with (Rec itself, or a replacement). }
    function FilterRecord(var Rec: TLogRecord;
      out Replaced: Boolean; var Final: TLogRecord): Boolean;
  end;

  { ---- formatters ---- }

  TLogStyle = class
  public
    Fmt: string;
    DefaultsNames: TStringArray;
    DefaultsValues: TLogValueArray;
    HasDefaults: Boolean;
    constructor Create(const AFmt: string; const DNames: TStringArray;
      const DValues: array of TLogValue; AHasDefaults: Boolean); virtual;
    class function DefaultFormat: string; virtual;
    class function AsctimeFormat: string; virtual;
    class function AsctimeSearch: string; virtual;
    function UsesTime: Boolean; virtual;
    procedure Validate; virtual;
    function DoFormat(const Rec: TLogRecord): string; virtual;
    function FormatRecord(const Rec: TLogRecord): string;
  end;
  TLogStyleClass = class of TLogStyle;

  TLogPercentStyle = class(TLogStyle);

  TLogStrFormatStyle = class(TLogStyle)
  public
    class function DefaultFormat: string; override;
    class function AsctimeFormat: string; override;
    class function AsctimeSearch: string; override;
    procedure Validate; override;
    function DoFormat(const Rec: TLogRecord): string; override;
  end;

  TLogStringTemplateStyle = class(TLogStyle)
  public
    class function DefaultFormat: string; override;
    class function AsctimeFormat: string; override;
    class function AsctimeSearch: string; override;
    function UsesTime: Boolean; override;
    procedure Validate; override;
    function DoFormat(const Rec: TLogRecord): string; override;
  end;

  TLogFormatter = class
  public
    Style: TLogStyle;
    Fmt: string;
    DateFmt: string;
    Converter: TLogTimeConverter;
    DefaultTimeFormat: string;
    DefaultMsecFormat: string;    { '' = None }
    constructor Create(const AFmt: string = ''; const ADateFmt: string = '';
      AStyle: Char = '%'; AValidate: Boolean = True); overload;
    constructor Create(const AFmt, ADateFmt: string; AStyle: Char;
      AValidate: Boolean; const DNames: TStringArray;
      const DValues: array of TLogValue); overload;
    destructor Destroy; override;
    function FormatTime(const Rec: TLogRecord;
      const ADateFmt: string): string; virtual;
    function FormatException(const Ei: TLogExcInfo): string; virtual;
    function UsesTime: Boolean; virtual;
    function FormatMessage(const Rec: TLogRecord): string; virtual;
    function FormatStack(const StackInfo: string): string; virtual;
    function FormatRecord(var Rec: TLogRecord): string; virtual;
  end;

  TLogBufferingFormatter = class
  public
    LineFmt: TLogFormatter;   { nil = the default formatter }
    constructor Create(ALineFmt: TLogFormatter = nil);
    function FormatHeader(const Records: TLogRecordArray): string; virtual;
    function FormatFooter(const Records: TLogRecordArray): string; virtual;
    function FormatRecords(var Records: TLogRecordArray): string; virtual;
  end;

  { ---- handlers ---- }

  TLogHandler = class(TLogFilterer)
  private
    FName: string;
    FLock: TRTLCriticalSection;
    procedure SetNameProp(const AName: string);
  public
    Level: Integer;
    Formatter: TLogFormatter;
    Closed: Boolean;
    HasLock: Boolean;
    constructor Create(ALevel: Integer = 0); virtual;
    destructor Destroy; override;
    property Name: string read FName write SetNameProp;
    procedure CreateLock; virtual;
    procedure Acquire;
    procedure Release;
    procedure SetLevel(ALevel: Integer); overload;
    procedure SetLevel(const LevelName: string); overload;
    function FormatRecord(var Rec: TLogRecord): string;
    procedure Emit(var Rec: TLogRecord); virtual;
    function Handle(var Rec: TLogRecord): Boolean; virtual;
    procedure SetFormatter(Fmt: TLogFormatter);
    procedure Flush; virtual;
    procedure Close; virtual;
    procedure HandleError(const Rec: TLogRecord); virtual;
    function FlushOnClose: Boolean; virtual;
    function Repr: string; virtual;
  end;
  TLogHandlerClass = class of TLogHandler;
  TLogHandlerArray = array of TLogHandler;

  TLogStreamHandler = class(TLogHandler)
  protected
    FStream: TStream;   { nil = sys.stderr (LogStderr) }
    FStreamIsNone: Boolean;
    function GetStream: TStream; virtual;
  public
    Terminator: string;
    StreamName: string;   { the stream's name attribute ('' = none) }
    constructor Create(ALevel: Integer = 0); override;
    constructor CreateStream(AStream: TStream);
    property Stream: TStream read GetStream;
    procedure Flush; override;
    procedure Emit(var Rec: TLogRecord); override;
    function SetStream(AStream: TStream): TStream;
    function Repr: string; override;
  end;

  TLogFileHandler = class(TLogStreamHandler)
  protected
    function OpenFile: TStream; virtual;
  public
    BaseFilename: string;
    Mode: string;
    Encoding: string;
    Errors: string;
    Delay: Boolean;
    constructor CreateFile(const AFilename: string;
      const AMode: string = 'a'; const AEncoding: string = '';
      ADelay: Boolean = False; const AErrors: string = '');
    destructor Destroy; override;
    procedure Close; override;
    procedure Emit(var Rec: TLogRecord); override;
    function Repr: string; override;
  end;

  { _StderrHandler: its stream is always the current sys.stderr }
  TLogStderrHandler = class(TLogStreamHandler)
  protected
    function GetStream: TStream; override;
  end;

  TLogNullHandler = class(TLogHandler)
  public
    function Handle(var Rec: TLogRecord): Boolean; override;
    procedure Emit(var Rec: TLogRecord); override;
    procedure CreateLock; override;
  end;

  { ---- loggers ---- }

  TLogManager = class;
  TLogLogger = class;
  TLogLoggerClass = class of TLogLogger;
  TLogLoggerArray = array of TLogLogger;

  TLogPlaceHolder = class
  public
    LoggerMap: TLogLoggerArray;
    constructor Create(ALogger: TLogLogger);
    procedure Append(ALogger: TLogLogger);
  end;

  TLogLogger = class(TLogFilterer)
  private
    FCacheLevels: array of Integer;
    FCacheValues: array of Boolean;
    procedure CacheClear;
  public
    Name: string;
    Level: Integer;
    Parent: TLogLogger;
    Propagate: Boolean;
    Handlers: TLogHandlerArray;
    Disabled: Boolean;
    Manager: TLogManager;
    constructor Create(const AName: string; ALevel: Integer = 0); virtual;
    procedure SetLevel(ALevel: Integer); overload;
    procedure SetLevel(const LevelName: string); overload;
    procedure Debug(const Msg: string); overload;
    procedure Debug(const Msg: string; const Args: array of const); overload;
    procedure Debug(const Msg: string; const Args: array of const;
      const Kw: TLogKw); overload;
    procedure Info(const Msg: string); overload;
    procedure Info(const Msg: string; const Args: array of const); overload;
    procedure Info(const Msg: string; const Args: array of const;
      const Kw: TLogKw); overload;
    procedure Warning(const Msg: string); overload;
    procedure Warning(const Msg: string; const Args: array of const); overload;
    procedure Warning(const Msg: string; const Args: array of const;
      const Kw: TLogKw); overload;
    procedure Warn(const Msg: string; const Args: array of const); overload;
    procedure Error(const Msg: string); overload;
    procedure Error(const Msg: string; const Args: array of const); overload;
    procedure Error(const Msg: string; const Args: array of const;
      const Kw: TLogKw); overload;
    procedure Exception(const Msg: string); overload;
    procedure Exception(const Msg: string; const Args: array of const); overload;
    procedure Exception(const Msg: string; const Args: array of const;
      const Kw: TLogKw); overload;
    procedure Critical(const Msg: string); overload;
    procedure Critical(const Msg: string; const Args: array of const); overload;
    procedure Critical(const Msg: string; const Args: array of const;
      const Kw: TLogKw); overload;
    procedure Fatal(const Msg: string; const Args: array of const); overload;
    procedure Log(ALevel: Integer; const Msg: string); overload;
    procedure Log(ALevel: Integer; const Msg: string;
      const Args: array of const); overload;
    procedure Log(ALevel: Integer; const Msg: string;
      const Args: array of const; const Kw: TLogKw); overload;
    { Python-object arguments: Args is the args tuple (a JSON array). }
    procedure LogV(ALevel: Integer; const Msg: string;
      const Args: TLogValue; const Kw: TLogKw); virtual;
    function FindCaller(StackInfo: Boolean;
      StackLevel: Integer): TLogCallerInfo; virtual;
    function MakeRecord(const AName: string; ALevel: Integer;
      const Fn: string; Lno: Integer; const Msg: string;
      const Args: TLogValue; const ExcInfo: TLogExcInfo;
      const Func: string; FuncIsNone: Boolean; const Kw: TLogKw;
      const SInfo: string; SInfoIsNone: Boolean): TLogRecord; virtual;
    procedure DoLog(ALevel: Integer; const Msg: string;
      const Args: TLogValue; const Kw: TLogKw); virtual;
    procedure Handle(var Rec: TLogRecord); virtual;
    procedure AddHandler(H: TLogHandler);
    procedure RemoveHandler(H: TLogHandler);
    function HasHandlers: Boolean;
    procedure CallHandlers(var Rec: TLogRecord); virtual;
    function GetEffectiveLevel: Integer;
    function IsEnabledFor(ALevel: Integer): Boolean;
    function GetChild(const Suffix: string): TLogLogger;
    function GetChildren: TLogLoggerArray;
    function Repr: string; virtual;
  end;

  TLogRootLogger = class(TLogLogger)
  public
    constructor CreateRoot(ALevel: Integer);
  end;

  TLogManager = class
  private
    FDisable: Integer;
    procedure SetDisable(AValue: Integer);
  public
    Root: TLogLogger;
    EmittedNoHandlerWarning: Boolean;
    LoggerDictNames: TStringArray;
    LoggerDictObjs: array of TObject;   { TLogLogger or TLogPlaceHolder }
    LoggerClass: TLogLoggerClass;       { nil = module logger class }
    LogRecordFactory: TLogRecordFactory;
    constructor Create(ARoot: TLogLogger);
    destructor Destroy; override;
    property Disable: Integer read FDisable write SetDisable;
    function LookupDict(const AName: string): Integer;
    function GetLogger(const AName: string): TLogLogger;
    procedure SetLoggerClass(AClass: TLogLoggerClass);
    procedure SetLogRecordFactory(F: TLogRecordFactory);
    procedure FixupParents(ALogger: TLogLogger);
    procedure FixupChildren(PH: TLogPlaceHolder; ALogger: TLogLogger);
    procedure ClearCache;
  end;

  TLogLoggerAdapter = class
  public
    Logger: TLogLogger;
    HasExtra: Boolean;          { extra is not None }
    ExtraNames: TStringArray;
    ExtraValues: TLogValueArray;
    constructor Create(ALogger: TLogLogger); overload;
    constructor Create(ALogger: TLogLogger; const ENames: TStringArray;
      const EValues: array of TLogValue); overload;
    procedure Process(var Msg: string; var Kw: TLogKw); virtual;
    procedure Debug(const Msg: string; const Args: array of const); overload;
    procedure Debug(const Msg: string; const Args: array of const;
      const Kw: TLogKw); overload;
    procedure Info(const Msg: string; const Args: array of const); overload;
    procedure Info(const Msg: string; const Args: array of const;
      const Kw: TLogKw); overload;
    procedure Warning(const Msg: string; const Args: array of const); overload;
    procedure Warning(const Msg: string; const Args: array of const;
      const Kw: TLogKw); overload;
    procedure Warn(const Msg: string; const Args: array of const);
    procedure Error(const Msg: string; const Args: array of const); overload;
    procedure Error(const Msg: string; const Args: array of const;
      const Kw: TLogKw); overload;
    procedure Exception(const Msg: string; const Args: array of const); overload;
    procedure Exception(const Msg: string; const Args: array of const;
      const Kw: TLogKw); overload;
    procedure Critical(const Msg: string; const Args: array of const); overload;
    procedure Critical(const Msg: string; const Args: array of const;
      const Kw: TLogKw); overload;
    procedure Log(ALevel: Integer; const Msg: string;
      const Args: array of const); overload;
    procedure Log(ALevel: Integer; const Msg: string;
      const Args: array of const; const Kw: TLogKw); overload;
    procedure LogV(ALevel: Integer; const Msg: string;
      const Args: TLogValue; const Kw: TLogKw); virtual;
    function IsEnabledFor(ALevel: Integer): Boolean;
    procedure SetLevel(ALevel: Integer);
    function GetEffectiveLevel: Integer;
    function HasHandlers: Boolean;
    function Name: string;
    function Repr: string; virtual;
  end;

  TLogBasicConfig = record
    Force: Boolean;
    Encoding: string;
    Errors: string;          { '' = 'backslashreplace' }
    HasHandlers: Boolean;
    Handlers: TLogHandlerArray;
    HasStream: Boolean;
    Stream: TStream;         { nil with HasStream = sys.stderr }
    Filename: string;        { '' = none }
    FileMode: string;        { '' = 'a' }
    DateFmt: string;
    Style: Char;             { #0 = '%' }
    HasFormat: Boolean;
    FormatStr: string;
    HasLevel: Boolean;
    Level: Integer;
    LevelName: string;       { used when HasLevel and LevelName <> '' }
  end;

const
  LOG_CRITICAL = 50;
  LOG_FATAL = LOG_CRITICAL;
  LOG_ERROR = 40;
  LOG_WARNING = 30;
  LOG_WARN = LOG_WARNING;
  LOG_INFO = 20;
  LOG_DEBUG = 10;
  LOG_NOTSET = 0;

  LOG_BASIC_FORMAT = '%(levelname)s:%(name)s:%(message)s';

var
  LogRaiseExceptions: Boolean = True;
  LogThreads: Boolean = True;
  LogMultiprocessing: Boolean = True;
  { multiprocessing.current_process().name, set by that unit }
  LogCurrentProcessName: function: string = nil;
  LogProcesses: Boolean = True;
  LogAsyncioTasks: Boolean = True;
  { sys.stderr for StreamHandler(None), lastResort and handleError;
    nil = the process standard error. }
  LogStderr: TStream = nil;
  { lastResort; set to nil for the "No handlers could be found" path. }
  LogLastResort: TLogHandler = nil;
  LogTimeHook: function: Double = nil;
  LogThreadNameHook: function: string = nil;
  LogFindCallerHook: TLogFindCallerFunc = nil;

{ ---- values ---- }
function LogArgs(const Args: array of const): TLogValue;
function LogValueFromVarRec(const V: TVarRec): TLogValue;
function LogValueStr(const V: TLogValue): string;
function LogValueRepr(const V: TLogValue): string;
function LogArgsStr(const Args: TLogValue): string;

{ the str % operator: Args is a tuple (JSON array) or one object }
function LogPercentFormat(const Fmt: string; const Args: TLogValue): string;

{ ---- keyword arguments ---- }
function LogKw: TLogKw;
function LogKwExcInfo(const Kw: TLogKw; const Ei: TLogExcInfo): TLogKw; overload;
function LogKwExcInfo(const Ei: TLogExcInfo): TLogKw; overload;
function LogKwExcCurrent: TLogKw;
function LogKwExtra(const Names: array of string;
  const Values: array of TLogValue): TLogKw; overload;
function LogKwExtra(const Kw: TLogKw; const Names: array of string;
  const Values: array of TLogValue): TLogKw; overload;
function LogKwStack(StackInfo: Boolean; StackLevel: Integer = 1): TLogKw; overload;
function LogKwStack(const Kw: TLogKw; StackInfo: Boolean;
  StackLevel: Integer = 1): TLogKw; overload;
function LogExcInfo(const TypeName, Message: string;
  const Traceback: string = ''): TLogExcInfo; overload;
function LogExcInfo(E: Exception): TLogExcInfo; overload;
function LogExcInfoNone: TLogExcInfo;
function LogExcInfoCurrent: TLogExcInfo;
function LogPyTypeOf(E: Exception): string;

{ ---- levels ---- }
function LogGetLevelNamesMapping(out Names: TStringArray): TIntArray;
function LogGetLevelName(ALevel: Integer): string; overload;
function LogGetLevelName(const LevelName: string): TLogValue; overload;
procedure LogAddLevelName(ALevel: Integer; const LevelName: string);
function LogCheckLevel(ALevel: Integer): Integer; overload;
function LogCheckLevel(const LevelName: string): Integer; overload;

{ ---- records ---- }
function LogRecordCreate(const AName: string; ALevel: Integer;
  const Pathname: string; Lineno: Integer; const Msg: string;
  const Args: TLogValue; const ExcInfo: TLogExcInfo;
  const Func: string = ''; FuncIsNone: Boolean = True;
  const SInfo: string = ''; SInfoIsNone: Boolean = True): TLogRecord;
function LogRecordGetMessage(const Rec: TLogRecord): string;
function LogRecordRepr(const Rec: TLogRecord): string;
function LogRecordGetAttr(const Rec: TLogRecord; const AName: string;
  out V: TLogValue): Boolean;
procedure LogRecordSetAttr(var Rec: TLogRecord; const AName: string;
  const V: TLogValue);
procedure LogRecordDict(const Rec: TLogRecord; out Names: TStringArray;
  out Values: TLogValueArray);
procedure LogSetLogRecordFactory(F: TLogRecordFactory);
function LogGetLogRecordFactory: TLogRecordFactory;
function LogMakeLogRecord(const Names: array of string;
  const Values: array of TLogValue): TLogRecord;

{ ---- time ---- }
function LogLocalTime(Secs: Double): TLogStructTime;
function LogGmTime(Secs: Double): TLogStructTime;
function LogStrftime(const Fmt: string; const T: TLogStructTime): string;
{ time.time(): LogTimeHook, else the system clock }
function LogTime: Double;

{ ---- module ---- }
function LogDefaultFormatter: TLogFormatter;
function LogGetHandlerByName(const AName: string): TLogHandler;
function LogGetHandlerNames: TStringArray;
procedure LogSetLoggerClass(AClass: TLogLoggerClass);
function LogGetLoggerClass: TLogLoggerClass;
function LogRoot: TLogLogger;
function LogManager: TLogManager;
function LogGetLogger: TLogLogger; overload;
function LogGetLogger(const AName: string): TLogLogger; overload;
function LogBasicConfigDefaults: TLogBasicConfig;
procedure LogBasicConfig; overload;
procedure LogBasicConfig(const Cfg: TLogBasicConfig); overload;
procedure LogCritical(const Msg: string; const Args: array of const); overload;
procedure LogCritical(const Msg: string; const Args: array of const;
  const Kw: TLogKw); overload;
procedure LogFatal(const Msg: string; const Args: array of const);
procedure LogError(const Msg: string; const Args: array of const); overload;
procedure LogError(const Msg: string; const Args: array of const;
  const Kw: TLogKw); overload;
procedure LogException(const Msg: string; const Args: array of const); overload;
procedure LogException(const Msg: string; const Args: array of const;
  const Kw: TLogKw); overload;
procedure LogWarning(const Msg: string; const Args: array of const); overload;
procedure LogWarning(const Msg: string; const Args: array of const;
  const Kw: TLogKw); overload;
procedure LogWarn(const Msg: string; const Args: array of const);
procedure LogInfo(const Msg: string; const Args: array of const); overload;
procedure LogInfo(const Msg: string; const Args: array of const;
  const Kw: TLogKw); overload;
procedure LogDebug(const Msg: string; const Args: array of const); overload;
procedure LogDebug(const Msg: string; const Args: array of const;
  const Kw: TLogKw); overload;
procedure LogLog(ALevel: Integer; const Msg: string;
  const Args: array of const); overload;
procedure LogLog(ALevel: Integer; const Msg: string;
  const Args: array of const; const Kw: TLogKw); overload;
procedure LogDisable(ALevel: Integer = LOG_CRITICAL); overload;
procedure LogDisable(const LevelName: string); overload;
procedure LogShutdown;
procedure LogCaptureWarnings(Capture: Boolean);
{ _after_at_fork_child_reinit_locks: a program that forks with threads calls
  the first one before and the second one after it in both processes }
procedure LogBeforeFork;
procedure LogAfterFork(InChild: Boolean);
{ Restores the module to its import-time state (fresh manager and root
  at WARNING, default level names, factory and logger class, no
  disable, lastResort restored). Not CPython API; for tests. }
procedure LogResetForTests;
{ frees the objects basicConfig and configurations made (LogOwn); for
  tests, after LogShutdown }
procedure LogFreeOwnedForTests;

{ ---- for LoggingConfig (not CPython API) ---- }
{ logging.config._clearExistingHandlers: empty the handler registry,
  shut down every handler and forget them }
procedure LogClearExistingHandlers;
{ hand an object made by a configuration to the unit, which frees it at
  finalization (as for the objects basicConfig makes) }
procedure LogOwn(O: TObject);
{ type(obj).__name__ of a logging object }
function LogPyClassName(Obj: TObject): string;

implementation

uses
  Math, DateUtils, PyErrors, BigNum, FormatX, StringX, Re, ZoneInfo
  {$IFDEF UNIX}, BaseUnix, Unix{$ENDIF};

type
  TLogOwnedList = array of TObject;

var
  FLevelToNameLevels: TIntArray;
  FLevelToNameNames: TStringArray;
  FNameToLevelNames: TStringArray;
  FNameToLevelLevels: TIntArray;

  FStartTime: Double;
  FLock: TRTLCriticalSection;
  FManager: TLogManager = nil;
  FRoot: TLogLogger = nil;
  FLoggerClass: TLogLoggerClass = nil;
  FRecordFactory: TLogRecordFactory = nil;
  FDefaultFormatter: TLogFormatter = nil;
  FDefaultLastResort: TLogHandler = nil;

  FHandlerNames: TStringArray;           { _handlers (weak dict) }
  FHandlerObjs: array of TLogHandler;
  FHandlerList: array of TLogHandler;    { _handlerList (weak refs) }

  FOwned: TLogOwnedList;                 { made by basicConfig }

  FLocalZone: TZoneInfo;
  FLocalZoneLoaded: Boolean = False;
  FLocalZoneTried: Boolean = False;
  FLocalZoneTZ: string = '';

  FWarningsCaptured: Boolean = False;
  FWarningsSink: TObject = nil;

procedure AcquireLock;
begin
  EnterCriticalSection(FLock);
end;

procedure ReleaseLock;
begin
  LeaveCriticalSection(FLock);
end;

procedure LogBeforeFork;
begin
  { held during the fork, so the child gets the lists in a good state }
  AcquireLock;
end;

procedure LogAfterFork(InChild: Boolean);
var
  I: Integer;
begin
  if InChild then
  begin
    { the old locks may be held by threads that do not exist here }
    { only the thread that forked lives on in the child }
    InitCriticalSection(FLock);
    for I := 0 to High(FHandlerList) do
      FHandlerList[I].CreateLock;
  end
  else
    ReleaseLock;
end;

{ raise an error under the name of the Python class }
procedure PyRaise(const PyType, Msg: string);
begin
  raise ELoggingError.CreatePy(PyType, Msg);
end;

constructor ELoggingError.CreatePy(const APyType, AMsg: string);
begin
  inherited Create(AMsg);
  PyType := APyType;
  Cause := nil;
end;

destructor ELoggingError.Destroy;
begin
  FreeAndNil(Cause);
  inherited Destroy;
end;

procedure AddObj(var L: TLogOwnedList; O: TObject);
begin
  SetLength(L, Length(L) + 1);
  L[High(L)] := O;
end;

{ ---- UTF-8 helpers (Python str lengths count code points) ---- }

function Utf8SeqLen(B: Byte): Integer;
begin
  if B < $80 then Result := 1
  else if (B and $E0) = $C0 then Result := 2
  else if (B and $F0) = $E0 then Result := 3
  else if (B and $F8) = $F0 then Result := 4
  { no valid first byte: count it as one character }
  else Result := 1;
end;

function CpLength(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  I := 1;
  while I <= Length(S) do
  begin
    Inc(I, Utf8SeqLen(Byte(S[I])));
    Inc(Result);
  end;
end;

{ the first N code points of S }
function CpCopy(const S: string; N: Integer): string;
var
  I, K: Integer;
begin
  I := 1;
  K := 0;
  while (I <= Length(S)) and (K < N) do
  begin
    Inc(I, Utf8SeqLen(Byte(S[I])));
    Inc(K);
  end;
  { the last character may be cut short }
  if I > Length(S) + 1 then
    I := Length(S) + 1;
  Result := Copy(S, 1, I - 1);
end;

function CodePointToUtf8(Cp: LongInt): string;
begin
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) + Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) + Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
end;

function Utf8FirstCodePoint(const S: string): LongInt;
var
  L, I: Integer;
begin
  L := Utf8SeqLen(Byte(S[1]));
  if L = 1 then
    { one byte: plain ASCII }
    Exit(Byte(S[1]));
  case L of
    2: Result := Byte(S[1]) and $1F;
    3: Result := Byte(S[1]) and $0F;
  else
    Result := Byte(S[1]) and $07;
  end;
  for I := 2 to L do
    if I <= Length(S) then
      Result := (Result shl 6) or (Byte(S[I]) and $3F);
end;

{ ---- values ---- }

function LogValueFromVarRec(const V: TVarRec): TLogValue;
begin
  case V.VType of
    vtInteger: Result := JsonInt(V.VInteger);
    vtInt64: Result := JsonInt(V.VInt64^);
    { a very big value turns negative here }
    vtQWord: Result := JsonInt(Int64(V.VQWord^));
    vtBoolean: Result := JsonBool(V.VBoolean);
    vtExtended: Result := JsonNumber(V.VExtended^);
    vtCurrency: Result := JsonNumber(V.VCurrency^);
    vtChar: Result := JsonString(V.VChar);
    vtWideChar: Result := JsonString(UTF8Encode(WideString(V.VWideChar)));
    vtString: Result := JsonString(V.VString^);
    vtAnsiString: Result := JsonString(AnsiString(V.VAnsiString));
    vtUnicodeString:
      Result := JsonString(UTF8Encode(UnicodeString(V.VUnicodeString)));
    vtWideString: Result := JsonString(UTF8Encode(WideString(V.VWideString)));
    vtPChar:
      if V.VPChar = nil then
        Result := JsonNull
      else
        Result := JsonString(AnsiString(V.VPChar));
    vtPointer:
      if V.VPointer = nil then
        Result := JsonNull
      else
        raise ELoggingError.CreatePy('TypeError',
          'unsupported argument type (pointer)');
  else
    raise ELoggingError.CreatePy('TypeError', 'unsupported argument type');
  end;
end;

function LogArgs(const Args: array of const): TLogValue;
var
  Items: TLogValueArray;
  I: Integer;
begin
  Items := nil;
  SetLength(Items, Length(Args));
  for I := 0 to High(Args) do
    Items[I] := LogValueFromVarRec(Args[I]);
  Result := PyTuple(Items);
end;

function LogValueStr(const V: TLogValue): string;
begin
  Result := PythonStrOf(V);
end;

function LogValueRepr(const V: TLogValue): string;
begin
  Result := PythonReprOf(V);
end;

{ record args as a tuple: a JSON array argument list is the tuple }
function AsTuple(const V: TLogValue): TLogValue;
begin
  Result := V;
  { JSON knows no tuple, so a tag on the list marks it }
  if Result.Kind = jkArray then
    Result.StringValue := PyTupleTag;
end;

{ str(record.args): a tuple or a mapping }
function LogArgsStr(const Args: TLogValue): string;
begin
  Result := PythonStrOf(AsTuple(Args));
end;

function PyTypeName(const V: TLogValue): string;
begin
  case V.Kind of
    jkNull: Result := 'NoneType';
    jkBool: Result := 'bool';
    jkNumber: if V.IsInt then Result := 'int' else Result := 'float';
    jkString: Result := 'str';
    jkArray:
      { list and tuple differ only by that tag }
      if IsPyTuple(V) then
        Result := 'tuple'
      else
        Result := 'list';
  else
    Result := 'dict';
  end;
end;

function ValueTruthy(const V: TLogValue): Boolean;
begin
  case V.Kind of
    jkNull: Result := False;
    jkBool: Result := V.BoolValue;
    jkNumber:
      if V.IsInt then Result := V.IntValue <> 0
      else Result := V.NumberValue <> 0;
    jkString: Result := V.StringValue <> '';
    jkArray: Result := Length(V.Items) > 0;
  else
    Result := Length(V.Keys) > 0;
  end;
end;

{ ---- the str % operator (PyUnicode_Format) ---- }

const
  F_LJUST = 1;
  F_SIGN = 2;
  F_BLANK = 4;
  F_ALT = 8;
  F_ZERO = 16;

type
  TFmtCtx = record
    Fmt: string;
    Pos: Integer;        { 0-based position of the next char }
    Cnt: Integer;        { fmtcnt }
    Args: TLogValue;
    ArgLen: Integer;
    ArgIdx: Integer;
    HasDict: Boolean;
    Dict: TLogValue;
    Output: string;
  end;

  TFmtArg = record
    Ch: Char;
    Flags: Integer;
    Width: Int64;
    Prec: Integer;
    Sign: Boolean;
  end;

{ PyUnicode_READ at fmtpos: past the end it reads the terminating
  NUL, as CPython does after a trailing '%' }
function FmtRead(const Ctx: TFmtCtx): Char;
begin
  if Ctx.Pos < Length(Ctx.Fmt) then
    Result := Ctx.Fmt[Ctx.Pos + 1]
  else
    Result := #0;
end;

function GetNextArg(var Ctx: TFmtCtx): TLogValue;
var
  ArgIdx: Integer;
begin
  ArgIdx := Ctx.ArgIdx;
  if ArgIdx < Ctx.ArgLen then
  begin
    Inc(Ctx.ArgIdx);
    { -1 stands for one single value that is no tuple }
    if Ctx.ArgLen < 0 then
      Exit(Ctx.Args)
    else
      Exit(Ctx.Args.Items[ArgIdx]);
  end;
  PyRaise('TypeError', 'not enough arguments for format string');
end;

function IsPyInt(const V: TLogValue): Boolean;
begin
  Result := ((V.Kind = jkNumber) and V.IsInt) or (V.Kind = jkBool);
end;

function PyIntValue(const V: TLogValue): Int64;
begin
  if V.Kind = jkBool then
    Result := Ord(V.BoolValue)
  else
    Result := V.IntValue;
end;

function MapLookup(const D: TLogValue; const Key: string;
  out V: TLogValue): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(D.Keys) do
    if D.Keys[I] = Key then
    begin
      V := D.Values[I];
      Exit(True);
    end;
  Result := False;
end;

procedure FmtArgParse(var Ctx: TFmtCtx; var Arg: TFmtArg);
var
  KeyStart, KeyLen, PCount: Integer;
  Key: string;
  V: TLogValue;
begin
  if Arg.Ch = '(' then
  begin
    { the name may have parentheses inside }
    PCount := 1;
    if not Ctx.HasDict then
      PyRaise('TypeError', 'format requires a mapping');
    { step over the opening one }
    Inc(Ctx.Pos);
    Dec(Ctx.Cnt);
    KeyStart := Ctx.Pos;
    while PCount > 0 do
    begin
      Dec(Ctx.Cnt);
      if Ctx.Cnt < 0 then
        Break;
      Arg.Ch := FmtRead(Ctx);
      if Arg.Ch = ')' then
        Dec(PCount)
      else if Arg.Ch = '(' then
        Inc(PCount);
      Inc(Ctx.Pos);
    end;
    KeyLen := Ctx.Pos - KeyStart - 1;
    if (Ctx.Cnt < 0) or (PCount > 0) then
      PyRaise('ValueError', 'incomplete format key');
    { the name without the last parenthesis }
    Key := Copy(Ctx.Fmt, KeyStart + 1, KeyLen);
    if not MapLookup(Ctx.Dict, Key, V) then
      PyRaise('KeyError', PythonReprStr(Key));
    { from here on the only value is the one with this name }
    Ctx.Args := V;
    Ctx.ArgLen := -1;
    Ctx.ArgIdx := -2;
  end;
  { all flags, in any order }
  while True do
  begin
    Dec(Ctx.Cnt);
    if Ctx.Cnt < 0 then
      Break;
    Arg.Ch := FmtRead(Ctx);
    Inc(Ctx.Pos);
    case Arg.Ch of
      '-': begin Arg.Flags := Arg.Flags or F_LJUST; Continue; end;
      '+': begin Arg.Flags := Arg.Flags or F_SIGN; Continue; end;
      ' ': begin Arg.Flags := Arg.Flags or F_BLANK; Continue; end;
      '#': begin Arg.Flags := Arg.Flags or F_ALT; Continue; end;
      '0': begin Arg.Flags := Arg.Flags or F_ZERO; Continue; end;
    end;
    Break;
  end;
  if Arg.Ch = '*' then
  begin
    V := GetNextArg(Ctx);
    if not IsPyInt(V) then
      PyRaise('TypeError', '* wants int');
    Arg.Width := PyIntValue(V);
    { a negative width means: put the text to the left }
    if Arg.Width < 0 then
    begin
      Arg.Flags := Arg.Flags or F_LJUST;
      Arg.Width := -Arg.Width;
    end;
    Dec(Ctx.Cnt);
    if Ctx.Cnt >= 0 then
    begin
      Arg.Ch := FmtRead(Ctx);
      Inc(Ctx.Pos);
    end;
  end
  else if Arg.Ch in ['0'..'9'] then
  begin
    Arg.Width := Ord(Arg.Ch) - Ord('0');
    while True do
    begin
      Dec(Ctx.Cnt);
      if Ctx.Cnt < 0 then
        Break;
      Arg.Ch := FmtRead(Ctx);
      Inc(Ctx.Pos);
      if not (Arg.Ch in ['0'..'9']) then
        Break;
      { stop before the number gets too big }
      if Arg.Width > (High(Int64) - (Ord(Arg.Ch) - Ord('0'))) div 10 then
        PyRaise('ValueError', 'width too big');
      Arg.Width := Arg.Width * 10 + (Ord(Arg.Ch) - Ord('0'));
    end;
  end;
  if Arg.Ch = '.' then
  begin
    Arg.Prec := 0;
    Dec(Ctx.Cnt);
    if Ctx.Cnt >= 0 then
    begin
      Arg.Ch := FmtRead(Ctx);
      Inc(Ctx.Pos);
    end;
    if Arg.Ch = '*' then
    begin
      V := GetNextArg(Ctx);
      if not IsPyInt(V) then
        PyRaise('TypeError', '* wants int');
      if (PyIntValue(V) > High(LongInt)) or (PyIntValue(V) < Low(LongInt)) then
        PyRaise('OverflowError', 'Python int too large to convert to C int');
      Arg.Prec := Integer(PyIntValue(V));
      { a negative precision counts as 0 }
      if Arg.Prec < 0 then
        Arg.Prec := 0;
      Dec(Ctx.Cnt);
      if Ctx.Cnt >= 0 then
      begin
        Arg.Ch := FmtRead(Ctx);
        Inc(Ctx.Pos);
      end;
    end
    else if Arg.Ch in ['0'..'9'] then
    begin
      Arg.Prec := Ord(Arg.Ch) - Ord('0');
      while True do
      begin
        Dec(Ctx.Cnt);
        if Ctx.Cnt < 0 then
          Break;
        Arg.Ch := FmtRead(Ctx);
        Inc(Ctx.Pos);
        if not (Arg.Ch in ['0'..'9']) then
          Break;
        if Arg.Prec > (High(LongInt) - (Ord(Arg.Ch) - Ord('0'))) div 10 then
          PyRaise('ValueError', 'precision too big');
        Arg.Prec := Arg.Prec * 10 + (Ord(Arg.Ch) - Ord('0'));
      end;
    end;
  end;
  { C has these letters for the size; Python reads and ignores them }
  if Ctx.Cnt >= 0 then
    if Arg.Ch in ['h', 'l', 'L'] then
    begin
      Dec(Ctx.Cnt);
      if Ctx.Cnt >= 0 then
      begin
        Arg.Ch := FmtRead(Ctx);
        Inc(Ctx.Pos);
      end;
    end;
  if Ctx.Cnt < 0 then
    PyRaise('ValueError', 'incomplete format');
end;

{ int(x) of a float, exactly, as decimal text }
function FloatToIntText(F: Double): string;
begin
  if IsNan(F) then
    PyRaise('ValueError', 'cannot convert float NaN to integer');
  if IsInfinite(F) then
    PyRaise('OverflowError', 'cannot convert float infinity to integer');
  F := Int(F);
  { small enough for an Int64 }
  if Abs(F) < 9.0e18 then
    Result := IntToStr(Trunc(F))
  else
    Result := BigToString(BigFromDoubleExact(F));
end;

{ PyNumber_ToBase on decimal text: base 8/16 with 0o/0x prefix }
function DecTextToBase(const DecS: string; Base: Integer): string;
var
  Neg: Boolean;
  Digits: string;
  B, Q, R: TBigNum;
  D: Int64;
  Body: string;
begin
  Neg := (DecS <> '') and (DecS[1] = '-');
  if Neg then
    Digits := Copy(DecS, 2, Length(DecS))
  else
    Digits := DecS;
  B := BigFromString(Digits);
  Body := '';
  if Digits = '0' then
    Body := '0'
  else
    while not BigIsZero(B) do
    { the lowest digit comes first, so build the text from the right }
    begin
      BigFloorDivMod(B, BigFromInt64(Base), Q, R);
      BigTryToInt64(R, D);
      Body := '0123456789abcdef'[D + 1] + Body;
      B := Q;
    end;
  if Base = 8 then
    Body := '0o' + Body
  else
    Body := '0x' + Body;
  if Neg then
    Result := '-' + Body
  else
    Result := Body;
end;

{ _PyUnicode_FormatLong over the decimal text of the value }
function FormatLongText(const DecS: string; Alt: Boolean; Prec: Integer;
  TypeCh: Char): string;
var
  Buf: string;
  Sign: Boolean;
  NumNonDigits, NumDigits, I: Integer;
begin
  case TypeCh of
    'o': begin Buf := DecTextToBase(DecS, 8); NumNonDigits := 2; end;
    'x', 'X': begin Buf := DecTextToBase(DecS, 16); NumNonDigits := 2; end;
  else
    Buf := DecS;
    NumNonDigits := 0;
  end;
  Sign := Buf[1] = '-';
  if Sign then
    Inc(NumNonDigits);
  { digits without the sign and without the 0x }
  NumDigits := Length(Buf) - NumNonDigits;
  { without the # flag the 0x is taken away again }
  if (not Alt) and (TypeCh in ['o', 'x', 'X']) then
  begin
    Dec(NumNonDigits, 2);
    { keep the sign in front }
    if Sign then
      Buf := '-' + Copy(Buf, 4, Length(Buf))
    else
      Buf := Copy(Buf, 3, Length(Buf));
  end;
  { the precision asks for more digits, so fill up with zeros }
  if Prec > NumDigits then
    Buf := Copy(Buf, 1, NumNonDigits) + StringOfChar('0', Prec - NumDigits) +
      Copy(Buf, NumNonDigits + 1, Length(Buf));
  { also the x of the prefix gets big }
  if TypeCh = 'X' then
    for I := 1 to Length(Buf) do
      if Buf[I] in ['a'..'x'] then
        Buf[I] := Chr(Ord(Buf[I]) - 32);
  Result := Buf;
end;

{ mainformatlong: True when the value was written directly }
function MainFormatLong(const V: TLogValue; var Arg: TFmtArg;
  out Str: string; var Output: string): Boolean;
var
  DecS: string;
  TypeCh: Char;

  procedure WrongType;
  begin
    if TypeCh in ['o', 'x', 'X'] then
      PyRaise('TypeError', Format('%%%s format: an integer is required, not %s',
        [TypeCh, PyTypeName(V)]))
    else
      PyRaise('TypeError', Format('%%%s format: a real number is required, not %s',
        [TypeCh, PyTypeName(V)]));
  end;

begin
  Result := False;
  TypeCh := Arg.Ch;
  if not ((V.Kind = jkNumber) or (V.Kind = jkBool)) then
    WrongType;
  if (V.Kind = jkNumber) and not V.IsInt then
  begin
    { these three take whole numbers only }
    if TypeCh in ['o', 'x', 'X'] then
      WrongType;
    DecS := FloatToIntText(V.NumberValue);
  end
  else
    DecS := IntToStr(PyIntValue(V));
  { no width and no flags, so write it at once }
  if (V.Kind = jkNumber) and V.IsInt and (Arg.Width = -1) and (Arg.Prec = -1)
    and ((Arg.Flags and (F_SIGN or F_BLANK)) = 0) and (TypeCh <> 'X') then
  begin
    { fast path: _PyLong_FormatWriter }
    case TypeCh of
      'o':
        if (Arg.Flags and F_ALT) <> 0 then Output := Output + DecTextToBase(DecS, 8)
        else Output := Output + FormatLongText(DecS, False, -1, 'o');
      'x':
        if (Arg.Flags and F_ALT) <> 0 then Output := Output + DecTextToBase(DecS, 16)
        else Output := Output + FormatLongText(DecS, False, -1, 'x');
    else
      Output := Output + DecS;
    end;
    Exit(True);
  end;
  Str := FormatLongText(DecS, (Arg.Flags and F_ALT) <> 0, Arg.Prec, TypeCh);
end;

function PyFloatOf(const V: TLogValue): Double;
begin
  case V.Kind of
    jkNumber:
      if V.IsInt then Result := V.IntValue else Result := V.NumberValue;
    jkBool: Result := Ord(V.BoolValue);
  else
    PyRaise('TypeError', 'must be real number, not ' + PyTypeName(V));
    Result := 0;
  end;
end;

{ PyOS_double_to_string(x, ch, prec, flags) }
function DoubleToString(X: Double; Ch: Char; Prec: Integer;
  Alt: Boolean): string;
var
  Upper: Boolean;
begin
  Upper := Ch in ['E', 'F', 'G'];
  if IsNan(X) then
  begin
    if Upper then Result := 'NAN' else Result := 'nan';
    Exit;
  end;
  if IsInfinite(X) then
  begin
    if Upper then Result := 'INF' else Result := 'inf';
    if X < 0 then
      Result := '-' + Result;
    Exit;
  end;
  case Ch of
    'f', 'F': Result := FormatFloatFixed(X, Prec, Alt);
    'e', 'E': Result := FormatFloatExp(X, Prec, Upper, Alt);
  else
    { a precision of 0 counts as 1 here }
    if Prec = 0 then
      Prec := 1;
    Result := FormatFloatGeneral(X, Prec, Upper, Alt);
  end;
end;

function FormatChar(const V: TLogValue): string;
var
  X: Int64;
begin
  if V.Kind = jkString then
  begin
    { the text must be one character long, not one byte }
    if CpLength(V.StringValue) = 1 then
      Exit(V.StringValue);
    PyRaise('TypeError', '%c requires int or char');
  end;
  if not IsPyInt(V) then
    PyRaise('TypeError', '%c requires int or char');
  X := PyIntValue(V);
  if (X < 0) or (X > $10FFFF) then
    PyRaise('OverflowError', '%c arg not in range(0x110000)');
  Result := CodePointToUtf8(LongInt(X));
end;

{ unicode_format_arg_format: True when written directly }
function FmtArgFormat(var Ctx: TFmtCtx; var Arg: TFmtArg;
  out Str: string): Boolean;
var
  V: TLogValue;
  Prec: Integer;
  Shown: Char;
begin
  Result := False;
  Str := '';
  V := GetNextArg(Ctx);
  case Arg.Ch of
    's', 'r', 'a':
      begin
        { a whole number reads the same in all three forms }
        if (V.Kind = jkNumber) and V.IsInt and (Arg.Width = -1) and
          (Arg.Prec = -1) then
        begin
          Ctx.Output := Ctx.Output + IntToStr(V.IntValue);
          Exit(True);
        end;
        if Arg.Ch = 's' then
          Str := PythonStrOf(V)
        else if Arg.Ch = 'r' then
          Str := PythonReprOf(V)
        else
          Str := PythonAsciiOf(V);
      end;
    'i', 'd', 'u', 'o', 'x', 'X':
      begin
        if MainFormatLong(V, Arg, Str, Ctx.Output) then
          Exit(True);
        Arg.Sign := True;
      end;
    'e', 'E', 'f', 'F', 'g', 'G':
      begin
        Prec := Arg.Prec;
        { the default of C and Python }
        if Prec < 0 then
          Prec := 6;
        if (Arg.Width = -1) and (Arg.Prec = -1) and
          ((Arg.Flags and (F_SIGN or F_BLANK)) = 0) then
        begin
          Ctx.Output := Ctx.Output + DoubleToString(PyFloatOf(V), Arg.Ch,
            Prec, (Arg.Flags and F_ALT) <> 0);
          Exit(True);
        end;
        Arg.Sign := True;
        Str := DoubleToString(PyFloatOf(V), Arg.Ch, Prec,
          (Arg.Flags and F_ALT) <> 0);
      end;
    'c':
      begin
        Str := FormatChar(V);
        if (Arg.Width = -1) and (Arg.Prec = -1) then
        begin
          Ctx.Output := Ctx.Output + Str;
          Exit(True);
        end;
      end;
  else
    { show only what can be printed }
    if (Ord(Arg.Ch) >= 31) and (Ord(Arg.Ch) <= 126) then
      Shown := Arg.Ch
    else
      Shown := '?';
    PyRaise('ValueError', Format(
      'unsupported format character ''%s'' (0x%s) at index %d',
      [Shown, LowerCase(IntToHex(Utf8FirstCodePoint(Copy(Ctx.Fmt, Ctx.Pos, 4)), 1)),
      CpLength(Copy(Ctx.Fmt, 1, Ctx.Pos - 1))]));
  end;
end;

procedure FmtArgOutput(var Ctx: TFmtCtx; var Arg: TFmtArg;
  const Str: string);
var
  Len, PIndex: Integer;
  SignChar: string;
  Fill: Char;
  Body: string;
begin
  Fill := ' ';
  { zeros are only used for numbers }
  if Arg.Sign and ((Arg.Flags and F_ZERO) <> 0) then
    Fill := '0';
  Len := CpLength(Str);
  { nothing to fill and nothing to cut }
  if ((Arg.Width = -1) or (Arg.Width <= Len)) and
    ((Arg.Prec = -1) or (Arg.Prec >= Len)) and
    ((Arg.Flags and (F_SIGN or F_BLANK)) = 0) then
  begin
    Ctx.Output := Ctx.Output + Str;
    Exit;
  end;
  Body := Str;
  if Arg.Ch in ['s', 'r', 'a'] then
    { for texts the precision is the greatest length }
    if (Arg.Prec >= 0) and (Len > Arg.Prec) then
    begin
      Body := CpCopy(Str, Arg.Prec);
      Len := Arg.Prec;
    end;
  PIndex := 1;
  SignChar := '';
  if Arg.Sign then
  begin
    { the number has a sign: take it out and write it on its own }
    if (Body <> '') and (Body[1] in ['-', '+']) then
    begin
      SignChar := Body[1];
      Dec(Len);
      PIndex := 2;
    end
    else if (Arg.Flags and F_SIGN) <> 0 then
      SignChar := '+'
    else if (Arg.Flags and F_BLANK) <> 0 then
      SignChar := ' '
    else
      Arg.Sign := False;
  end;
  { the text is never cut by the width }
  if Arg.Width < Len then
    Arg.Width := Len;
  if Arg.Sign then
  begin
    { zeros come between the sign and the digits }
    if Fill <> ' ' then
      Ctx.Output := Ctx.Output + SignChar;
    if Arg.Width > Len then
      Dec(Arg.Width);
  end;
  if ((Arg.Flags and F_ALT) <> 0) and (Arg.Ch in ['x', 'X', 'o']) then
  begin
    { the same for the 0x: it stands before the zeros }
    if Fill <> ' ' then
    begin
      Ctx.Output := Ctx.Output + '0' + Arg.Ch;
      Inc(PIndex, 2);
    end;
    Dec(Arg.Width, 2);
    if Arg.Width < 0 then
      Arg.Width := 0;
    Dec(Len, 2);
  end;
  { fill on the left side }
  if (Arg.Width > Len) and ((Arg.Flags and F_LJUST) = 0) then
  begin
    Ctx.Output := Ctx.Output + StringOfChar(Fill, Arg.Width - Len);
    Arg.Width := Len;
  end;
  { spaces come before the sign and the 0x }
  if Fill = ' ' then
  begin
    if Arg.Sign then
      Ctx.Output := Ctx.Output + SignChar;
    if ((Arg.Flags and F_ALT) <> 0) and (Arg.Ch in ['x', 'X', 'o']) then
    begin
      Ctx.Output := Ctx.Output + '0' + Arg.Ch;
      Inc(PIndex, 2);
    end;
  end;
  if Len > 0 then
    Ctx.Output := Ctx.Output + CpCopy(Copy(Body, PIndex, Length(Body)), Len);
  { with the - flag the spaces come behind }
  if Arg.Width > Len then
    Ctx.Output := Ctx.Output + StringOfChar(' ', Arg.Width - Len);
end;

procedure FmtArg(var Ctx: TFmtCtx);
var
  Arg: TFmtArg;
  Str: string;
begin
  Arg.Ch := FmtRead(Ctx);
  { two percent signs stand for one }
  if Arg.Ch = '%' then
  begin
    Inc(Ctx.Pos);
    Dec(Ctx.Cnt);
    Ctx.Output := Ctx.Output + '%';
    Exit;
  end;
  { the values that mean: not given }
  Arg.Flags := 0;
  Arg.Width := -1;
  Arg.Prec := -1;
  Arg.Sign := False;
  FmtArgParse(Ctx, Arg);
  if not FmtArgFormat(Ctx, Arg, Str) then
    FmtArgOutput(Ctx, Arg, Str);
  { a single value was given, but the format has not used it }
  if Ctx.HasDict and (Ctx.ArgIdx < Ctx.ArgLen) then
    PyRaise('TypeError', 'not all arguments converted during string formatting');
end;

function LogPercentFormat(const Fmt: string; const Args: TLogValue): string;
var
  Ctx: TFmtCtx;
  NonFmtPos: Integer;
begin
  Ctx.Fmt := Fmt;
  Ctx.Pos := 0;
  Ctx.Cnt := Length(Fmt);
  Ctx.Output := '';
  Ctx.Args := Args;
  { a tuple gives one value after the other }
  if IsPyTuple(Args) then
  begin
    Ctx.ArgLen := Length(Args.Items);
    Ctx.ArgIdx := 0;
  end
  else
  { anything else is one single value }
  begin
    Ctx.ArgLen := -1;
    Ctx.ArgIdx := -2;
  end;
  Ctx.HasDict := Args.Kind = jkObject;
  if Ctx.HasDict then
    Ctx.Dict := Args;
  while True do
  begin
    Dec(Ctx.Cnt);
    if Ctx.Cnt < 0 then
      Break;
    if FmtRead(Ctx) <> '%' then
    { copy the plain text up to the next format }
    begin
      NonFmtPos := Ctx.Pos;
      while (Ctx.Pos < Length(Fmt)) and (FmtRead(Ctx) <> '%') do
        Inc(Ctx.Pos);
      Ctx.Output := Ctx.Output + Copy(Fmt, NonFmtPos + 1, Ctx.Pos - NonFmtPos);
      Ctx.Cnt := Length(Fmt) - Ctx.Pos;
    end
    else
    begin
      Inc(Ctx.Pos);
      FmtArg(Ctx);
    end;
  end;
  { too many values }
  if (Ctx.ArgIdx < Ctx.ArgLen) and not Ctx.HasDict then
    PyRaise('TypeError', 'not all arguments converted during string formatting');
  Result := Ctx.Output;
end;

{ ---- keyword arguments and exception info ---- }

function LogKw: TLogKw;
begin
  Result := Default(TLogKw);
  Result.ExcMode := lemNone;
  { 1 is the caller itself }
  Result.StackLevel := 1;
end;

function LogKwExcInfo(const Kw: TLogKw; const Ei: TLogExcInfo): TLogKw;
begin
  Result := Kw;
  Result.ExcMode := lemGiven;
  Result.Exc := Ei;
end;

function LogKwExcInfo(const Ei: TLogExcInfo): TLogKw;
begin
  Result := LogKwExcInfo(LogKw, Ei);
end;

function LogKwExcCurrent: TLogKw;
begin
  Result := LogKw;
  Result.ExcMode := lemCurrent;
end;

function LogKwExtra(const Kw: TLogKw; const Names: array of string;
  const Values: array of TLogValue): TLogKw;
var
  I: Integer;
begin
  Result := Kw;
  { the names and values belong together by their place }
  Result.HasExtra := True;
  Result.ExtraNames := nil;
  Result.ExtraValues := nil;
  SetLength(Result.ExtraNames, Length(Names));
  SetLength(Result.ExtraValues, Length(Names));
  for I := 0 to High(Names) do
  begin
    Result.ExtraNames[I] := Names[I];
    Result.ExtraValues[I] := Values[I];
  end;
end;

function LogKwExtra(const Names: array of string;
  const Values: array of TLogValue): TLogKw;
begin
  Result := LogKwExtra(LogKw, Names, Values);
end;

function LogKwStack(const Kw: TLogKw; StackInfo: Boolean;
  StackLevel: Integer): TLogKw;
begin
  Result := Kw;
  Result.StackInfo := StackInfo;
  Result.StackLevel := StackLevel;
end;

function LogKwStack(StackInfo: Boolean; StackLevel: Integer): TLogKw;
begin
  Result := LogKwStack(LogKw, StackInfo, StackLevel);
end;

function LogExcInfo(const TypeName, Message: string;
  const Traceback: string): TLogExcInfo;
begin
  Result.Present := True;
  Result.TypeName := TypeName;
  Result.Message := Message;
  Result.Traceback := Traceback;
end;

{ the name that the class of this error has in Python }
function LogPyTypeOf(E: Exception): string;
begin
  if E is ELoggingError then
    Result := ELoggingError(E).PyType
  else if E is EPyError then
    Result := EPyError(E).PyName
  else if E is EFormatterKeyError then
    Result := 'KeyError'
  else if E is EFormatterIndexError then
    Result := 'IndexError'
  else if E is EFormatterAttributeError then
    Result := 'AttributeError'
  else if E is EFormatterTypeError then
    Result := 'TypeError'
  else if E is EFormatterOverflowError then
    Result := 'OverflowError'
  else if E is EFormatterValueError then
    Result := 'ValueError'
  else if E is EStringTemplateKeyError then
    Result := 'KeyError'
  else if E is EStringTemplateError then
    Result := 'ValueError'
  else if (E is EFOpenError) or (E is EFCreateError) or (E is EInOutError) then
    Result := 'OSError'
  else
    Result := E.ClassName;
end;

function LogExcInfo(E: Exception): TLogExcInfo;
begin
  Result := LogExcInfo(LogPyTypeOf(E), E.Message, '');
end;

function LogExcInfoNone: TLogExcInfo;
begin
  Result := Default(TLogExcInfo);
end;

{ sys.exc_info() }
function LogExcInfoCurrent: TLogExcInfo;
begin
  { only inside of an except block is there such an object }
  if (ExceptObject <> nil) and (ExceptObject is Exception) then
    Result := LogExcInfo(Exception(ExceptObject))
  else
  begin
    Result := Default(TLogExcInfo);
    Result.Present := True;   { (None, None, None) }
  end;
end;

function ExcInfoRepr(const Ei: TLogExcInfo): string;
begin
  if not Ei.Present then
    Exit('None');
  if Ei.TypeName = '' then
    Exit('(None, None, None)');
  Result := '(<class ''' + Ei.TypeName + '''>, ' + Ei.TypeName + '(' +
    PythonReprStr(Ei.Message) + '), None)';
end;

{ ---- levels ---- }

procedure InitLevelMaps;
begin
  FLevelToNameLevels := nil;
  FLevelToNameNames := nil;
  FNameToLevelNames := nil;
  FNameToLevelLevels := nil;
  { WARN and FATAL are second names, so one list is longer }
  FLevelToNameLevels := TIntArray.Create(LOG_CRITICAL, LOG_ERROR,
    LOG_WARNING, LOG_INFO, LOG_DEBUG, LOG_NOTSET);
  FLevelToNameNames := TStringArray.Create('CRITICAL', 'ERROR', 'WARNING',
    'INFO', 'DEBUG', 'NOTSET');
  FNameToLevelNames := TStringArray.Create('CRITICAL', 'FATAL', 'ERROR',
    'WARN', 'WARNING', 'INFO', 'DEBUG', 'NOTSET');
  FNameToLevelLevels := TIntArray.Create(LOG_CRITICAL, LOG_FATAL, LOG_ERROR,
    LOG_WARNING, LOG_WARNING, LOG_INFO, LOG_DEBUG, LOG_NOTSET);
end;

function NameToLevelIndex(const LevelName: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FNameToLevelNames) do
    if FNameToLevelNames[I] = LevelName then
      Exit(I);
  Result := -1;
end;

function LogGetLevelNamesMapping(out Names: TStringArray): TIntArray;
begin
  { a copy, so that the caller cannot change the table }
  Names := Copy(FNameToLevelNames);
  Result := Copy(FNameToLevelLevels);
end;

function LogGetLevelName(ALevel: Integer): string;
var
  I: Integer;
begin
  for I := 0 to High(FLevelToNameLevels) do
    if FLevelToNameLevels[I] = ALevel then
      Exit(FLevelToNameNames[I]);
  { a level without a name }
  Result := 'Level ' + IntToStr(ALevel);
end;

{ getLevelName(str): the level number, or 'Level <name>' }
function LogGetLevelName(const LevelName: string): TLogValue;
var
  I: Integer;
begin
  I := NameToLevelIndex(LevelName);
  if I >= 0 then
    Result := JsonInt(FNameToLevelLevels[I])
  else
    Result := JsonString('Level ' + LevelName);
end;

procedure LogAddLevelName(ALevel: Integer; const LevelName: string);
var
  I: Integer;
  Found: Boolean;
begin
  AcquireLock;
  try
    { a level that is known gets the new name }
    Found := False;
    for I := 0 to High(FLevelToNameLevels) do
      if FLevelToNameLevels[I] = ALevel then
      begin
        FLevelToNameNames[I] := LevelName;
        Found := True;
      end;
    { a new level goes to the end }
    if not Found then
    begin
      SetLength(FLevelToNameLevels, Length(FLevelToNameLevels) + 1);
      FLevelToNameLevels[High(FLevelToNameLevels)] := ALevel;
      SetLength(FLevelToNameNames, Length(FLevelToNameNames) + 1);
      FLevelToNameNames[High(FLevelToNameNames)] := LevelName;
    end;
    { the other direction, from the name to the level }
    I := NameToLevelIndex(LevelName);
    if I >= 0 then
      FNameToLevelLevels[I] := ALevel
    else
    begin
      SetLength(FNameToLevelNames, Length(FNameToLevelNames) + 1);
      FNameToLevelNames[High(FNameToLevelNames)] := LevelName;
      SetLength(FNameToLevelLevels, Length(FNameToLevelLevels) + 1);
      FNameToLevelLevels[High(FNameToLevelLevels)] := ALevel;
    end;
  finally
    ReleaseLock;
  end;
end;

function LogCheckLevel(ALevel: Integer): Integer;
begin
  Result := ALevel;
end;

function LogCheckLevel(const LevelName: string): Integer;
var
  I: Integer;
begin
  I := NameToLevelIndex(LevelName);
  if I < 0 then
    PyRaise('ValueError', 'Unknown level: ' + PythonReprStr(LevelName));
  Result := FNameToLevelLevels[I];
end;

{ ---- time ---- }

function SystemTime: Double;
{$IFDEF UNIX}
var
  TV: TTimeVal;
begin
  fpgettimeofday(@TV, nil);
  Result := TV.tv_sec + TV.tv_usec / 1000000.0;
end;
{$ELSE}
begin
  Result := (LocalTimeToUniversal(Now) - UnixDateDelta) * 86400.0;
end;
{$ENDIF}

function LogTime: Double;
begin
  { a test can set a clock of its own }
  if Assigned(LogTimeHook) then
    Result := LogTimeHook()
  else
    Result := SystemTime;
end;

{$IFDEF UNIX}
function c_getpid: LongInt; cdecl; external 'c' name 'getpid';
function c_getenv_lg(Name: PAnsiChar): PAnsiChar;
  cdecl; external 'c' name 'getenv';
{$ENDIF}

function CurrentProcessId: Int64;
begin
{$IFDEF UNIX}
  Result := c_getpid;
{$ELSE}
  Result := GetProcessID;
{$ENDIF}
end;

function LoadLocalZone: Boolean;
var
  TZName, Key: string;
{$IFDEF UNIX}
  Pv: PAnsiChar;
{$ENDIF}
begin
{$IFDEF UNIX}
  Pv := c_getenv_lg('TZ');
  if Pv <> nil then
    TZName := string(Pv)
  else
    TZName := '';
{$ELSE}
  TZName := GetEnvironmentVariable('TZ');
{$ENDIF}
  { the variable is the same as last time, so nothing to load }
  if FLocalZoneTried and (TZName = FLocalZoneTZ) then
    Exit(FLocalZoneLoaded);
  FLocalZoneTried := True;
  FLocalZoneTZ := TZName;
  FLocalZoneLoaded := False;
  Key := TZName;
  { a colon in front is allowed by POSIX and means nothing }
  if (Length(Key) > 0) and (Key[1] = ':') then
    Key := Copy(Key, 2, Length(Key));
  try
    if Key <> '' then
    begin
      { a path to a file, or the name of a zone }
      if (Key[1] = '/') or ((Length(Key) > 2) and (Key[2] = ':')) then
        FLocalZone := ZoneInfoFromFile(Key, 'localtime')
      else
        FLocalZone := ZoneInfoLoad(Key);
      FLocalZoneLoaded := True;
    end;
  { a bad name is no reason to stop }
  except
    FLocalZoneLoaded := False;
  end;
  { the setting of the system }
  if not FLocalZoneLoaded then
    try
      if FileExists('/etc/localtime') then
      begin
        FLocalZone := ZoneInfoFromFile('/etc/localtime', 'localtime');
        FLocalZoneLoaded := True;
      end;
    except
      FLocalZoneLoaded := False;
    end;
  Result := FLocalZoneLoaded;
end;

function FloorSecs(Secs: Double): Int64;
begin
  { Trunc goes toward zero, so negative times need one less }
  Result := Trunc(Secs);
  if (Secs < 0) and (Result <> Secs) then
    Dec(Result);
end;

function LogGmTime(Secs: Double): TLogStructTime;
begin
  Result.DT := ZoneInfoDateTimeFromWallSeconds(FloorSecs(Secs), 0);
  Result.DT.HasTz := True;
  Result.DT.OffsetSeconds := 0;
  Result.DT.OffsetMicroseconds := 0;
  Result.Zone := 'GMT';
  Result.IsDst := 0;
end;

function LogLocalTime(Secs: Double): TLogStructTime;
var
  L: TZoneLocalResult;
begin
  { without any zone, use UTC }
  if not LoadLocalZone then
    Exit(LogGmTime(Secs));
  L := ZoneInfoUtcToLocal(FLocalZone, FloorSecs(Secs));
  Result.DT := L.Local;
  Result.DT.HasTz := True;
  Result.DT.OffsetSeconds := L.Info.UtcOffSec;
  Result.DT.OffsetMicroseconds := 0;
  Result.Zone := L.Info.Abbrev;
  Result.IsDst := Ord(L.Info.IsDst);
end;

{ time.strftime: %Z from the struct's zone name, the rest as datetime }
function LogStrftime(const Fmt: string; const T: TLogStructTime): string;
var
  I: Integer;
  Pre: string;
begin
  Pre := '';
  I := 1;
  while I <= Length(Fmt) do
  begin
    if (Fmt[I] = '%') and (I < Length(Fmt)) then
    begin
      { the name of the zone goes in now; its % signs are doubled }
      if Fmt[I + 1] = 'Z' then
        Pre := Pre + StringReplace(T.Zone, '%', '%%', [rfReplaceAll])
      else
        { all others stay for the next step }
        Pre := Pre + Fmt[I] + Fmt[I + 1];
      Inc(I, 2);
    end
    else
    begin
      Pre := Pre + Fmt[I];
      Inc(I);
    end;
  end;
  Result := DateTimeFormat(T.DT, Pre);
end;

{ ---- records ---- }

function BaseNameOf(const Path: string): string;
var
  I, Last: Integer;
begin
  Last := 0;
  for I := 1 to Length(Path) do
    { the last separator; Windows has more kinds of it }
    if (Path[I] = '/') {$IFDEF WINDOWS} or (Path[I] = '\') or
      ((Path[I] = ':') and (I = 2)) {$ENDIF} then
      Last := I;
  Result := Copy(Path, Last + 1, Length(Path));
end;

{ os.path.splitext(filename)[0] }
function SplitExtRoot(const Name: string): string;
var
  I, Dot, Start: Integer;
begin
  Dot := 0;
  for I := Length(Name) downto 1 do
    if Name[I] = '.' then
    begin
      Dot := I;
      Break;
    end;
  if Dot = 0 then
    Exit(Name);
  { leading dots are not an extension }
  Start := 1;
  while (Start < Dot) and (Name[Start] = '.') do
    Inc(Start);
  if Start >= Dot then
    Exit(Name);
  Result := Copy(Name, 1, Dot - 1);
end;

function CurrentThreadName: string;
begin
  if GetCurrentThreadID = MainThreadID then
    Result := 'MainThread'
  { a program can tell the names of its threads }
  else if Assigned(LogThreadNameHook) then
    Result := LogThreadNameHook()
  else
    Result := 'Thread-' + IntToStr(Int64(GetCurrentThreadID));
end;

function LogRecordCreate(const AName: string; ALevel: Integer;
  const Pathname: string; Lineno: Integer; const Msg: string;
  const Args: TLogValue; const ExcInfo: TLogExcInfo;
  const Func: string; FuncIsNone: Boolean;
  const SInfo: string; SInfoIsNone: Boolean): TLogRecord;
var
  Ct: Double;
begin
  { one time for all fields }
  Ct := LogTime;
  Result := Default(TLogRecord);
  Result.Name := AName;
  Result.Msg := Msg;
  Result.Args := AsTuple(Args);
  { no values means an empty tuple }
  if Result.Args.Kind = jkNull then
    Result.Args := PyTuple([]);
  { one object alone gives its fields by name }
  if (Args.Kind = jkArray) and (Length(Args.Items) = 1) and
    (Args.Items[0].Kind = jkObject) and (Length(Args.Items[0].Keys) > 0) then
    Result.Args := Args.Items[0];
  Result.LevelName := LogGetLevelName(ALevel);
  Result.LevelNo := ALevel;
  Result.Pathname := Pathname;
  Result.Filename := BaseNameOf(Pathname);
  Result.Module := SplitExtRoot(Result.Filename);
  Result.ExcInfo := ExcInfo;
  Result.ExcText := '';
  Result.ExcTextIsNone := True;
  Result.StackInfo := SInfo;
  Result.StackInfoIsNone := SInfoIsNone;
  Result.Lineno := Lineno;
  Result.FuncName := Func;
  Result.FuncNameIsNone := FuncIsNone;
  Result.Created := Ct;
  { the part after the full second }
  Result.Msecs := Trunc((Ct - Trunc(Ct)) * 1000) + 0.0;
  Result.RelativeCreated := (Result.Created - FStartTime) * 1000;
  { these fields cost time, so they can be switched off }
  if LogThreads then
  begin
    Result.Thread := Int64(GetCurrentThreadID);
    Result.ThreadName := CurrentThreadName;
  end
  else
  begin
    Result.ThreadIsNone := True;
    Result.ThreadNameIsNone := True;
  end;
  if not LogMultiprocessing then
    Result.ProcessNameIsNone := True
  else if Assigned(LogCurrentProcessName) then
    Result.ProcessName := LogCurrentProcessName()
  else
    Result.ProcessName := 'MainProcess';
  if LogProcesses then
    Result.Process := CurrentProcessId
  else
    Result.ProcessIsNone := True;
  Result.TaskNameIsNone := True;
end;

function LogRecordRepr(const Rec: TLogRecord): string;
var
  NameS: string;
begin
  if Rec.NameIsNone then
    NameS := 'None'
  else
    NameS := Rec.Name;
  Result := '<LogRecord: ' + NameS + ', ' + IntToStr(Rec.LevelNo) + ', ' +
    Rec.Pathname + ', ' + IntToStr(Rec.Lineno) + ', "' + Rec.Msg + '">';
end;

function LogRecordGetMessage(const Rec: TLogRecord): string;
begin
  Result := Rec.Msg;
  { without values, a % in the text stays as it is }
  if ValueTruthy(Rec.Args) then
    Result := LogPercentFormat(Result, Rec.Args);
end;

function StrOrNone(const S: string; IsNone: Boolean): TLogValue;
begin
  if IsNone then
    Result := JsonNull
  else
    Result := JsonString(S);
end;

function IntOrNone(V: Int64; IsNone: Boolean): TLogValue;
begin
  if IsNone then
    Result := JsonNull
  else
    Result := JsonInt(V);
end;

const
  RecordAttrNames: array[0..20] of string = ('name', 'msg', 'args',
    'levelname', 'levelno', 'pathname', 'filename', 'module', 'exc_info',
    'exc_text', 'stack_info', 'lineno', 'funcName', 'created', 'msecs',
    'relativeCreated', 'thread', 'threadName', 'processName', 'process',
    'taskName');

{ the numbers are the places in the list above }
function BuiltinAttr(const Rec: TLogRecord; Idx: Integer): TLogValue;
begin
  case Idx of
    0: Result := StrOrNone(Rec.Name, Rec.NameIsNone);
    1: Result := JsonString(Rec.Msg);
    2: Result := Rec.Args;
    3: Result := JsonString(Rec.LevelName);
    4: Result := JsonInt(Rec.LevelNo);
    5: Result := JsonString(Rec.Pathname);
    6: Result := JsonString(Rec.Filename);
    7: Result := JsonString(Rec.Module);
    8: if Rec.ExcInfo.Present then
         Result := JsonString(ExcInfoRepr(Rec.ExcInfo))
       else
         Result := JsonNull;
    9: Result := StrOrNone(Rec.ExcText, Rec.ExcTextIsNone);
    10: Result := StrOrNone(Rec.StackInfo, Rec.StackInfoIsNone);
    11: Result := JsonInt(Rec.Lineno);
    12: Result := StrOrNone(Rec.FuncName, Rec.FuncNameIsNone);
    13: Result := JsonNumber(Rec.Created);
    14: Result := JsonNumber(Rec.Msecs);
    15: Result := JsonNumber(Rec.RelativeCreated);
    16: Result := IntOrNone(Rec.Thread, Rec.ThreadIsNone);
    17: Result := StrOrNone(Rec.ThreadName, Rec.ThreadNameIsNone);
    18: Result := StrOrNone(Rec.ProcessName, Rec.ProcessNameIsNone);
    19: Result := IntOrNone(Rec.Process, Rec.ProcessIsNone);
  else
    Result := StrOrNone(Rec.TaskName, Rec.TaskNameIsNone);
  end;
end;

function LogRecordGetAttr(const Rec: TLogRecord; const AName: string;
  out V: TLogValue): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(RecordAttrNames) do
    if RecordAttrNames[I] = AName then
    begin
      V := BuiltinAttr(Rec, I);
      Exit(True);
    end;
  { fields that the program has added }
  for I := 0 to High(Rec.ExtraNames) do
    if Rec.ExtraNames[I] = AName then
    begin
      V := Rec.ExtraValues[I];
      Exit(True);
    end;
  { these two exist only after formatting }
  if (AName = 'message') and Rec.HasMessage then
  begin
    V := JsonString(Rec.Message);
    Exit(True);
  end;
  if (AName = 'asctime') and Rec.HasAsctime then
  begin
    V := JsonString(Rec.Asctime);
    Exit(True);
  end;
  Result := False;
end;

function ValueAsString(const V: TLogValue; out S: string;
  out IsNone: Boolean): Boolean;
begin
  IsNone := V.Kind = jkNull;
  S := '';
  if V.Kind = jkString then
    S := V.StringValue;
  Result := IsNone or (V.Kind = jkString);
end;

{ setattr(record, name, value): typed fields take values of their
  Python type (or None where CPython allows it); other names become
  extra attributes. }
procedure LogRecordSetAttr(var Rec: TLogRecord; const AName: string;
  const V: TLogValue);
var
  I: Integer;
  S: string;
  IsNone: Boolean;

  procedure Bad;
  begin
    PyRaise('TypeError', 'cannot set LogRecord.' + AName + ' to ' +
      PyTypeName(V));
  end;

  function NumF: Double;
  begin
    if V.Kind <> jkNumber then
      Bad;
    if V.IsInt then
      Result := V.IntValue
    else
      Result := V.NumberValue;
  end;

  function NumI: Int64;
  begin
    if not IsPyInt(V) then
      Bad;
    Result := PyIntValue(V);
  end;

begin
  if AName = 'message' then
  begin
    if not ValueAsString(V, S, IsNone) or IsNone then Bad;
    Rec.Message := S;
    Rec.HasMessage := True;
    Exit;
  end;
  if AName = 'asctime' then
  begin
    if not ValueAsString(V, S, IsNone) or IsNone then Bad;
    Rec.Asctime := S;
    Rec.HasAsctime := True;
    Exit;
  end;
  for I := 0 to High(RecordAttrNames) do
    if RecordAttrNames[I] = AName then
    begin
      case I of
        0: begin if not ValueAsString(V, S, IsNone) then Bad;
             Rec.Name := S; Rec.NameIsNone := IsNone; end;
        1: begin if V.Kind = jkString then Rec.Msg := V.StringValue
             { any other kind is turned into its text }
             else Rec.Msg := PythonStrOf(V); end;
        2: Rec.Args := V;   { makeLogRecord keeps lists as given }
        3: begin if not ValueAsString(V, S, IsNone) or IsNone then Bad;
             Rec.LevelName := S; end;
        4: Rec.LevelNo := Integer(NumI);
        5: begin if not ValueAsString(V, S, IsNone) or IsNone then Bad;
             Rec.Pathname := S; end;
        6: begin if not ValueAsString(V, S, IsNone) or IsNone then Bad;
             Rec.Filename := S; end;
        7: begin if not ValueAsString(V, S, IsNone) or IsNone then Bad;
             Rec.Module := S; end;
        8: if V.Kind = jkNull then Rec.ExcInfo := LogExcInfoNone else Bad;
        9: begin if not ValueAsString(V, S, IsNone) then Bad;
             Rec.ExcText := S; Rec.ExcTextIsNone := IsNone; end;
        10: begin if not ValueAsString(V, S, IsNone) then Bad;
             Rec.StackInfo := S; Rec.StackInfoIsNone := IsNone; end;
        11: Rec.Lineno := Integer(NumI);
        12: begin if not ValueAsString(V, S, IsNone) then Bad;
             Rec.FuncName := S; Rec.FuncNameIsNone := IsNone; end;
        13: Rec.Created := NumF;
        14: Rec.Msecs := NumF;
        15: Rec.RelativeCreated := NumF;
        16: if V.Kind = jkNull then Rec.ThreadIsNone := True
            else begin Rec.Thread := NumI; Rec.ThreadIsNone := False; end;
        17: begin if not ValueAsString(V, S, IsNone) then Bad;
             Rec.ThreadName := S; Rec.ThreadNameIsNone := IsNone; end;
        18: begin if not ValueAsString(V, S, IsNone) then Bad;
             Rec.ProcessName := S; Rec.ProcessNameIsNone := IsNone; end;
        19: if V.Kind = jkNull then Rec.ProcessIsNone := True
            else begin Rec.Process := NumI; Rec.ProcessIsNone := False; end;
        20: begin if not ValueAsString(V, S, IsNone) then Bad;
             Rec.TaskName := S; Rec.TaskNameIsNone := IsNone; end;
      end;
      Exit;
    end;
  { no field of the record, so it is one of the program }
  for I := 0 to High(Rec.ExtraNames) do
    if Rec.ExtraNames[I] = AName then
    begin
      Rec.ExtraValues[I] := V;
      Exit;
    end;
  SetLength(Rec.ExtraNames, Length(Rec.ExtraNames) + 1);
  Rec.ExtraNames[High(Rec.ExtraNames)] := AName;
  SetLength(Rec.ExtraValues, Length(Rec.ExtraValues) + 1);
  Rec.ExtraValues[High(Rec.ExtraValues)] := V;
end;

{ record.__dict__ in CPython's insertion order }
procedure LogRecordDict(const Rec: TLogRecord; out Names: TStringArray;
  out Values: TLogValueArray);
var
  I, N: Integer;
begin
  Names := nil;
  Values := nil;
  { two more for the message and the time }
  SetLength(Names, Length(RecordAttrNames) + Length(Rec.ExtraNames) + 2);
  SetLength(Values, Length(Names));
  N := 0;
  for I := 0 to High(RecordAttrNames) do
  begin
    Names[N] := RecordAttrNames[I];
    Values[N] := BuiltinAttr(Rec, I);
    Inc(N);
  end;
  for I := 0 to High(Rec.ExtraNames) do
  begin
    Names[N] := Rec.ExtraNames[I];
    Values[N] := Rec.ExtraValues[I];
    Inc(N);
  end;
  if Rec.HasMessage then
  begin
    Names[N] := 'message';
    Values[N] := JsonString(Rec.Message);
    Inc(N);
  end;
  if Rec.HasAsctime then
  begin
    Names[N] := 'asctime';
    Values[N] := JsonString(Rec.Asctime);
    Inc(N);
  end;
  { cut off what was not used }
  SetLength(Names, N);
  SetLength(Values, N);
end;

procedure LogSetLogRecordFactory(F: TLogRecordFactory);
begin
  FRecordFactory := F;
end;

function LogGetLogRecordFactory: TLogRecordFactory;
begin
  Result := FRecordFactory;
end;

function CallFactory(const AName: string; ALevel: Integer;
  const Pathname: string; Lineno: Integer; const Msg: string;
  const Args: TLogValue; const ExcInfo: TLogExcInfo; const Func: string;
  FuncIsNone: Boolean; const SInfo: string;
  SInfoIsNone: Boolean): TLogRecord;
begin
  { the program may build its records in its own way }
  if Assigned(FRecordFactory) then
    Result := FRecordFactory(AName, ALevel, Pathname, Lineno, Msg, Args,
      ExcInfo, Func, FuncIsNone, SInfo, SInfoIsNone)
  else
    Result := LogRecordCreate(AName, ALevel, Pathname, Lineno, Msg, Args,
      ExcInfo, Func, FuncIsNone, SInfo, SInfoIsNone);
end;

{ makeLogRecord: _logRecordFactory(None, None, '', 0, '', (), None,
  None) then __dict__.update. The None level becomes level 0 named
  'Level None' here. }
function LogMakeLogRecord(const Names: array of string;
  const Values: array of TLogValue): TLogRecord;
var
  I: Integer;
begin
  Result := CallFactory('', 0, '', 0, '', PyTuple([]), LogExcInfoNone,
    '', True, '', True);
  Result.NameIsNone := True;
  Result.LevelName := 'Level None';
  for I := 0 to High(Names) do
    LogRecordSetAttr(Result, Names[I], Values[I]);
end;

{ ---- filters ---- }

constructor TLogFilter.Create(const AName: string);
begin
  inherited Create;
  Name := AName;
  NLen := Length(AName);
end;

function TLogFilter.Filter(var Rec: TLogRecord;
  var NewRec: TLogRecord): TLogFilterVerdict;
begin
  { an empty name lets all pass }
  if NLen = 0 then
    Exit(lfvAccept);
  if Name = Rec.Name then
    Exit(lfvAccept);
  { another branch of the tree }
  if Copy(Rec.Name, 1, NLen) <> Name then
    Exit(lfvReject);
  { record.name[self.nlen] == '.' (IndexError cannot occur: the names
    differ and the prefix matched, so the record name is longer) }
  if Rec.Name[NLen + 1] = '.' then
    Result := lfvAccept
  else
    Result := lfvReject;
end;

function SameEntry(const A, B: TLogFilterEntry): Boolean;
begin
  { a method is two pointers: the code and the object }
  Result := (A.Obj = B.Obj) and (A.Fn = B.Fn) and
    (TMethod(A.Meth).Code = TMethod(B.Meth).Code) and
    (TMethod(A.Meth).Data = TMethod(B.Meth).Data);
end;

procedure FiltererAdd(Self: TLogFilterer; const E: TLogFilterEntry);
var
  I: Integer;
begin
  for I := 0 to High(Self.Filters) do
    { each filter only once }
    if SameEntry(Self.Filters[I], E) then
      Exit;
  SetLength(Self.Filters, Length(Self.Filters) + 1);
  Self.Filters[High(Self.Filters)] := E;
end;

procedure FiltererRemove(Self: TLogFilterer; const E: TLogFilterEntry);
var
  I, J: Integer;
begin
  for I := 0 to High(Self.Filters) do
    if SameEntry(Self.Filters[I], E) then
    begin
      { move the later ones down }
      for J := I to High(Self.Filters) - 1 do
        Self.Filters[J] := Self.Filters[J + 1];
      SetLength(Self.Filters, Length(Self.Filters) - 1);
      Exit;
    end;
end;

function EntryOf(Obj: TLogFilter; Fn: TLogFilterFunc;
  Meth: TLogFilterMethod): TLogFilterEntry;
begin
  Result.Obj := Obj;
  Result.Fn := Fn;
  Result.Meth := Meth;
end;

procedure TLogFilterer.AddFilter(F: TLogFilter);
begin
  FiltererAdd(Self, EntryOf(F, nil, nil));
end;

procedure TLogFilterer.AddFilter(F: TLogFilterFunc);
begin
  FiltererAdd(Self, EntryOf(nil, F, nil));
end;

procedure TLogFilterer.AddFilter(F: TLogFilterMethod);
begin
  FiltererAdd(Self, EntryOf(nil, nil, F));
end;

procedure TLogFilterer.RemoveFilter(F: TLogFilter);
begin
  FiltererRemove(Self, EntryOf(F, nil, nil));
end;

procedure TLogFilterer.RemoveFilter(F: TLogFilterFunc);
begin
  FiltererRemove(Self, EntryOf(nil, F, nil));
end;

procedure TLogFilterer.RemoveFilter(F: TLogFilterMethod);
begin
  FiltererRemove(Self, EntryOf(nil, nil, F));
end;

function TLogFilterer.FilterRecord(var Rec: TLogRecord;
  out Replaced: Boolean; var Final: TLogRecord): Boolean;
var
  I: Integer;
  Cur: PLogRecord;
  Tmp: TLogRecord;
  Snapshot: array of TLogFilterEntry;
  V: TLogFilterVerdict;
begin
  Replaced := False;
  Cur := @Rec;
  { a copy, as a filter may remove itself }
  Snapshot := Copy(Filters);
  for I := 0 to High(Snapshot) do
  begin
    { a copy that the filter may fill and give back }
    Tmp := Cur^;
    if Assigned(Snapshot[I].Obj) then
      V := Snapshot[I].Obj.Filter(Cur^, Tmp)
    { three kinds of filters: object, function and method }
    else if Assigned(Snapshot[I].Fn) then
      V := Snapshot[I].Fn(Cur^, Tmp)
    else
      V := Snapshot[I].Meth(Cur^, Tmp);
    if V = lfvReject then
      Exit(False);
    { from here on the next filters see the new record }
    if V = lfvReplace then
    begin
      Final := Tmp;
      Cur := @Final;
      Replaced := True;
    end;
  end;
  Result := True;
end;

{ ---- styles ---- }

var
  FPercentValidation: TRePattern = nil;
  FStrFmtSpec: TRePattern = nil;
  FStrFieldSpec: TRePattern = nil;

{ made at the first use, as most programs never need it }
function PercentValidation: TRePattern;
begin
  if FPercentValidation = nil then
    FPercentValidation := TRePattern.Create(
      '%\(\w+\)[#0+ -]*(\*|\d+)?(\.(\*|\d+))?[diouxefgcrsa%]', RE_IGNORECASE);
  Result := FPercentValidation;
end;

function StrFmtSpec: TRePattern;
begin
  if FStrFmtSpec = nil then
    FStrFmtSpec := TRePattern.Create(
      '^(.?[<>=^])?[+ -]?#?0?(\d+|{\w+})?[,_]?(\.(\d+|{\w+}))?[bcdefgnosx%]?$',
      RE_IGNORECASE);
  Result := FStrFmtSpec;
end;

function StrFieldSpec: TRePattern;
begin
  if FStrFieldSpec = nil then
    FStrFieldSpec := TRePattern.Create('^(\d+|\w+)(\.\w+|\[[^]]+\])*$', 0);
  Result := FStrFieldSpec;
end;

{ only the answer counts, so free the match }
function ReHit(M: TReMatch): Boolean;
begin
  Result := M <> nil;
  M.Free;
end;

{ defaults | record.__dict__ }
procedure StyleValues(const Style: TLogStyle; const Rec: TLogRecord;
  out Names: TStringArray; out Values: TLogValueArray);
var
  RN: TStringArray;
  RV: TLogValueArray;
  I, J, N: Integer;
  Dup: Boolean;
begin
  LogRecordDict(Rec, RN, RV);
  { no defaults, so the fields of the record are all }
  if not (Style.HasDefaults and (Length(Style.DefaultsNames) > 0)) then
  begin
    Names := RN;
    Values := RV;
    Exit;
  end;
  Names := nil;
  Values := nil;
  SetLength(Names, Length(Style.DefaultsNames) + Length(RN));
  SetLength(Values, Length(Names));
  N := 0;
  for I := 0 to High(Style.DefaultsNames) do
  begin
    Dup := False;
    for J := 0 to High(RN) do
      if RN[J] = Style.DefaultsNames[I] then
      begin
        Dup := True;
        Break;
      end;
    { the record has this field, so the default is not used }
    if Dup then
      Continue;
    Names[N] := Style.DefaultsNames[I];
    Values[N] := Style.DefaultsValues[I];
    Inc(N);
  end;
  for I := 0 to High(RN) do
  begin
    Names[N] := RN[I];
    Values[N] := RV[I];
    Inc(N);
  end;
  SetLength(Names, N);
  SetLength(Values, N);
end;

constructor TLogStyle.Create(const AFmt: string; const DNames: TStringArray;
  const DValues: array of TLogValue; AHasDefaults: Boolean);
var
  I: Integer;
begin
  inherited Create;
  if AFmt <> '' then
    Fmt := AFmt
  else
    Fmt := DefaultFormat;
  HasDefaults := AHasDefaults;
  DefaultsNames := Copy(DNames);
  DefaultsValues := nil;
  SetLength(DefaultsValues, Length(DValues));
  for I := 0 to High(DValues) do
    DefaultsValues[I] := DValues[I];
end;

class function TLogStyle.DefaultFormat: string;
begin
  Result := '%(message)s';
end;

class function TLogStyle.AsctimeFormat: string;
begin
  Result := '%(asctime)s';
end;

class function TLogStyle.AsctimeSearch: string;
begin
  Result := '%(asctime)';
end;

function TLogStyle.UsesTime: Boolean;
begin
  { only then the time has to be made into a text }
  Result := Pos(AsctimeSearch, Fmt) > 0;
end;

procedure TLogStyle.Validate;
begin
  if not ReHit(PercentValidation.Search(Fmt)) then
    PyRaise('ValueError', 'Invalid format ''' + Fmt + ''' for ''' +
      DefaultFormat[1] + ''' style');
end;

function TLogStyle.DoFormat(const Rec: TLogRecord): string;
var
  Names: TStringArray;
  Values: TLogValueArray;
begin
  StyleValues(Self, Rec, Names, Values);
  Result := LogPercentFormat(Fmt, JsonObject(Names, Values));
end;

function TLogStyle.FormatRecord(const Rec: TLogRecord): string;
begin
  try
    Result := DoFormat(Rec);
  except
    { a missing name gets a better message }
    on E: Exception do
      if LogPyTypeOf(E) = 'KeyError' then
        PyRaise('ValueError', 'Formatting field not found in record: ' +
          E.Message)
      else
        raise;
  end;
end;

class function TLogStrFormatStyle.DefaultFormat: string;
begin
  Result := '{message}';
end;

class function TLogStrFormatStyle.AsctimeFormat: string;
begin
  Result := '{asctime}';
end;

class function TLogStrFormatStyle.AsctimeSearch: string;
begin
  Result := '{asctime';
end;


type
  TParseItem = record
    Literal: string;
    NeedsExpanding: Boolean;
    FieldPresent: Boolean;
    FieldName: string;
    Spec: string;
    Conversion: string;   { '' = None }
  end;

{ MarkupIterator_next + parse_field (Objects/stringlib/
  unicode_format.h): one item per call; False at the end. Positions
  are byte offsets, which is the same walk for these ASCII markers. }
function MarkupNext(const S: string; var P: Integer;
  out Item: TParseItem): Boolean;
var
  C: Char;
  AtEnd, MarkupFollows: Boolean;
  FieldStart, SpecStart, Count, LitStart, LitLen: Integer;
begin
  Item.Literal := '';
  Item.NeedsExpanding := False;
  Item.FieldPresent := False;
  Item.FieldName := '';
  Item.Spec := '';
  Item.Conversion := '';
  if P > Length(S) then
    Exit(False);
  Result := True;
  C := #0;
  MarkupFollows := False;
  LitStart := P;
  while P <= Length(S) do
  begin
    C := S[P];
    Inc(P);
    { plain text up to the next brace }
    if C in ['{', '}'] then
    begin
      MarkupFollows := True;
      Break;
    end;
  end;
  AtEnd := P > Length(S);
  LitLen := P - LitStart;
  { a closing brace alone is an error }
  if (C = '}') and MarkupFollows and (AtEnd or (S[P] <> C)) then
    PyRaise('ValueError', 'Single ''}'' encountered in format string');
  { so is an opening one at the very end }
  if AtEnd and MarkupFollows and (C = '{') then
    PyRaise('ValueError', 'Single ''{'' encountered in format string');
  if (not AtEnd) and MarkupFollows then
  begin
    { a double brace stands for one, so no field follows }
    if S[P] = C then
    begin
      Inc(P);
      MarkupFollows := False;
    end
    else
      { the brace does not belong to the text }
      Dec(LitLen);
  end;
  Item.Literal := Copy(S, LitStart, LitLen);
  if not MarkupFollows then
    Exit;
  { parse_field }
  Item.FieldPresent := True;
  FieldStart := P;
  C := #0;
  while P <= Length(S) do
  begin
    C := S[P];
    Inc(P);
    if C = '{' then
      PyRaise('ValueError', 'unexpected ''{'' in field name');
    { inside of brackets all signs belong to the name }
    if C = '[' then
    begin
      while (P <= Length(S)) and (S[P] <> ']') do
        Inc(P);
      Continue;
    end;
    { one of these ends the name }
    if C in ['}', ':', '!'] then
      Break;
  end;
  Item.FieldName := Copy(S, FieldStart, P - 1 - FieldStart);
  if (C = '!') or (C = ':') then
  begin
    if C = '!' then
    begin
      if P > Length(S) then
        PyRaise('ValueError',
          'end of string while looking for conversion specifier');
      { one character, which can have more than one byte }
      Item.Conversion := Copy(S, P, Utf8SeqLen(Byte(S[P])));
      Inc(P, Length(Item.Conversion));
      if P <= Length(S) then
      begin
        C := S[P];
        Inc(P);
        if C = '}' then
          Exit;
        if C <> ':' then
          PyRaise('ValueError', 'expected '':'' after conversion specifier');
      end;
    end;
    SpecStart := P;
    { braces in the format can be nested }
    Count := 1;
    while P <= Length(S) do
    begin
      C := S[P];
      Inc(P);
      if C = '{' then
      begin
        Item.NeedsExpanding := True;
        Inc(Count);
      end
      else if C = '}' then
      begin
        Dec(Count);
        if Count = 0 then
        begin
          Item.Spec := Copy(S, SpecStart, P - 1 - SpecStart);
          Exit;
        end;
      end;
    end;
    PyRaise('ValueError', 'unmatched ''{'' in format spec');
  end
  else if C <> '}' then
    PyRaise('ValueError', 'expected ''}'' before end of string');
end;

{ str.format(**values): build_string/output_markup of
  Objects/stringlib/unicode_format.h. Fields are looked up, converted
  and formatted as the markup is read, so errors come in the same
  order as CPython's. Attribute and index access, conversions and the
  format-spec mini-language are StringX's. }
function StrDotFormat(const S: string; const Names: TStringArray;
  const Values: TLogValueArray; F: TStringFormatter;
  Depth: Integer): string;
var
  P, I: Integer;
  Item: TParseItem;
  First, Spec, Used: string;
  Obj: TLogValue;
  AllDigits: Boolean;
  Cp: LongInt;
begin
  { fields inside of fields go only one level deep }
  if Depth <= 0 then
    PyRaise('ValueError', 'Max string recursion exceeded');
  Result := '';
  P := 1;
  while MarkupNext(S, P, Item) do
  begin
    Result := Result + Item.Literal;
    if not Item.FieldPresent then
      Continue;
    { field_name_split: an integer (or empty, auto-numbered) first part
      indexes the positional arguments, of which there are none }
    I := 1;
    while (I <= Length(Item.FieldName)) and
      not (Item.FieldName[I] in ['.', '[']) do
      Inc(I);
    First := Copy(Item.FieldName, 1, I - 1);
    AllDigits := True;
    for I := 1 to Length(First) do
      if not (First[I] in ['0'..'9']) then
        AllDigits := False;
    if AllDigits then
    begin
      if First = '' then
        First := '0';
      PyRaise('IndexError', 'Replacement index ' + First +
        ' out of range for positional args tuple');
    end;
    F.GetField(Item.FieldName, [], Names, Values, Obj, Used);
    { !r, !s and !a }
    if Item.Conversion <> '' then
    begin
      Cp := Utf8FirstCodePoint(Item.Conversion);
      if (Cp = Ord('r')) or (Cp = Ord('s')) or (Cp = Ord('a')) then
        Obj := F.ConvertField(Obj, Item.Conversion)
      else if (Cp > 32) and (Cp < 127) then
        PyRaise('ValueError', 'Unknown conversion specifier ' +
          Item.Conversion)
      else
        PyRaise('ValueError', 'Unknown conversion specifier \x' +
          LowerCase(IntToHex(Cp, 1)));
    end;
    { the format may hold fields of its own }
    Spec := Item.Spec;
    if Item.NeedsExpanding then
      Spec := StrDotFormat(Spec, Names, Values, F, Depth - 1);
    Result := Result + F.FormatField(Obj, Spec);
  end;
end;

function TLogStrFormatStyle.DoFormat(const Rec: TLogRecord): string;
var
  Names: TStringArray;
  Values: TLogValueArray;
  F: TStringFormatter;
begin
  StyleValues(Self, Rec, Names, Values);
  F := TStringFormatter.Create;
  try
    Result := StrDotFormat(Fmt, Names, Values, F, 2);
  finally
    F.Free;
  end;
end;

procedure TLogStrFormatStyle.Validate;
var
  P: Integer;
  Item: TParseItem;
  HaveFields: Boolean;
begin
  HaveFields := False;
  P := 1;
  { read it all once, only to find mistakes }
  try
    while MarkupNext(Fmt, P, Item) do
    begin
      if Item.FieldPresent and (Item.FieldName <> '') then
      begin
        if not ReHit(StrFieldSpec.Match(Item.FieldName)) then
          PyRaise('ValueError', 'invalid field name/expression: ' +
            PythonReprStr(Item.FieldName));
        HaveFields := True;
      end;
      { only these three are known }
      if (Item.Conversion <> '') and (Pos(Item.Conversion, 'rsa') = 0) then
        PyRaise('ValueError', 'invalid conversion: ' +
          PythonReprStr(Item.Conversion));
      if (Item.Spec <> '') and not ReHit(StrFmtSpec.Match(Item.Spec)) then
        PyRaise('ValueError', 'bad specifier: ' + PythonReprStr(Item.Spec));
    end;
  { one text for all mistakes }
  except
    on E: ELoggingError do
      if E.PyType = 'ValueError' then
        PyRaise('ValueError', 'invalid format: ' + E.Message)
      else
        raise;
  end;
  if not HaveFields then
    PyRaise('ValueError', 'invalid format: no fields');
end;

class function TLogStringTemplateStyle.DefaultFormat: string;
begin
  Result := '${message}';
end;

class function TLogStringTemplateStyle.AsctimeFormat: string;
begin
  Result := '${asctime}';
end;

class function TLogStringTemplateStyle.AsctimeSearch: string;
begin
  Result := '${asctime}';
end;

function TLogStringTemplateStyle.UsesTime: Boolean;
begin
  { this style has two ways to write a name }
  Result := (Pos('$asctime', Fmt) > 0) or (Pos(AsctimeSearch, Fmt) > 0);
end;

procedure TLogStringTemplateStyle.Validate;
var
  T: TTemplate;
  Valid: Boolean;
  Ids: TStringArray;
begin
  T := TTemplate.Create(Fmt);
  try
    Valid := T.IsValid;
    if Valid then
      Ids := T.GetIdentifiers
    else
      Ids := nil;
  finally
    T.Free;
  end;
  if not Valid then
    PyRaise('ValueError', 'invalid format: bare ''$'' not allowed');
  if Length(Ids) = 0 then
    PyRaise('ValueError', 'invalid format: no fields');
end;

function TLogStringTemplateStyle.DoFormat(const Rec: TLogRecord): string;
var
  Names: TStringArray;
  Values: TLogValueArray;
  Strs: TStringArray;
  I: Integer;
  T: TTemplate;
begin
  StyleValues(Self, Rec, Names, Values);
  { a template takes texts only }
  Strs := nil;
  SetLength(Strs, Length(Values));
  for I := 0 to High(Values) do
    Strs[I] := PythonStrOf(Values[I]);
  T := TTemplate.Create(Fmt);
  try
    Result := T.Substitute(Names, Strs);
  finally
    T.Free;
  end;
end;

{ ---- formatter ---- }

function StyleClassOf(AStyle: Char): TLogStyleClass;
begin
  case AStyle of
    '%': Result := TLogPercentStyle;
    '{': Result := TLogStrFormatStyle;
    '$': Result := TLogStringTemplateStyle;
  else
    Result := nil;
  end;
end;

function StyleBasicFormat(AStyle: Char): string;
begin
  case AStyle of
    '{': Result := '{levelname}:{name}:{message}';
    '$': Result := '${levelname}:${name}:${message}';
  else
    Result := LOG_BASIC_FORMAT;
  end;
end;

constructor TLogFormatter.Create(const AFmt: string; const ADateFmt: string;
  AStyle: Char; AValidate: Boolean);
begin
  { the names of the defaults are missing here }
  Create(AFmt, ADateFmt, AStyle, AValidate, nil, []);
  Style.HasDefaults := False;
end;

constructor TLogFormatter.Create(const AFmt, ADateFmt: string; AStyle: Char;
  AValidate: Boolean; const DNames: TStringArray;
  const DValues: array of TLogValue);
var
  SC: TLogStyleClass;
begin
  inherited Create;
  SC := StyleClassOf(AStyle);
  if SC = nil then
    PyRaise('ValueError', 'Style must be one of: %,{,$');
  Style := SC.Create(AFmt, DNames, DValues, True);
  { find a mistake now, not at the first message }
  if AValidate then
    try
      Style.Validate;
    except
      FreeAndNil(Style);
      raise;
    end;
  Fmt := Style.Fmt;
  DateFmt := ADateFmt;
  { the time of this place; UTC can be set instead }
  Converter := @LogLocalTime;
  DefaultTimeFormat := '%Y-%m-%d %H:%M:%S';
  DefaultMsecFormat := '%s,%03d';
end;

destructor TLogFormatter.Destroy;
begin
  Style.Free;
  inherited Destroy;
end;

function TLogFormatter.FormatTime(const Rec: TLogRecord;
  const ADateFmt: string): string;
var
  Ct: TLogStructTime;
begin
  Ct := Converter(Rec.Created);
  if ADateFmt <> '' then
    Result := LogStrftime(ADateFmt, Ct)
  else
  begin
    Result := LogStrftime(DefaultTimeFormat, Ct);
    { the milliseconds have a format of their own }
    if DefaultMsecFormat <> '' then
      Result := LogPercentFormat(DefaultMsecFormat,
        PyTuple([JsonString(Result), JsonNumber(Rec.Msecs)]));
  end;
end;

{ traceback.print_exception(ei) without the final newline }
function TLogFormatter.FormatException(const Ei: TLogExcInfo): string;
begin
  { this text ends with a new line when it is there }
  Result := Ei.Traceback;
  if Ei.TypeName = '' then
    Result := Result + 'NoneType: None'
  else if Ei.Message = '' then
    Result := Result + Ei.TypeName
  else
    Result := Result + Ei.TypeName + ': ' + Ei.Message;
end;

function TLogFormatter.UsesTime: Boolean;
begin
  Result := Style.UsesTime;
end;

function TLogFormatter.FormatMessage(const Rec: TLogRecord): string;
begin
  Result := Style.FormatRecord(Rec);
end;

function TLogFormatter.FormatStack(const StackInfo: string): string;
begin
  Result := StackInfo;
end;

function EndsWithLF(const S: string): Boolean;
begin
  Result := (S <> '') and (S[Length(S)] = #10);
end;

function TLogFormatter.FormatRecord(var Rec: TLogRecord): string;
begin
  Rec.Message := LogRecordGetMessage(Rec);
  Rec.HasMessage := True;
  { make the time only when it is used }
  if UsesTime then
  begin
    Rec.Asctime := FormatTime(Rec, DateFmt);
    Rec.HasAsctime := True;
  end;
  Result := FormatMessage(Rec);
  if Rec.ExcInfo.Present then
    { the text is kept, so the next handler need not make it }
    if Rec.ExcTextIsNone or (Rec.ExcText = '') then
    begin
      Rec.ExcText := FormatException(Rec.ExcInfo);
      Rec.ExcTextIsNone := False;
    end;
  if (not Rec.ExcTextIsNone) and (Rec.ExcText <> '') then
  begin
    { the error begins on a line of its own }
    if not EndsWithLF(Result) then
      Result := Result + #10;
    Result := Result + Rec.ExcText;
  end;
  if (not Rec.StackInfoIsNone) and (Rec.StackInfo <> '') then
  begin
    if not EndsWithLF(Result) then
      Result := Result + #10;
    Result := Result + FormatStack(Rec.StackInfo);
  end;
end;

constructor TLogBufferingFormatter.Create(ALineFmt: TLogFormatter);
begin
  inherited Create;
  LineFmt := ALineFmt;
end;

function TLogBufferingFormatter.FormatHeader(
  const Records: TLogRecordArray): string;
begin
  Result := '';
end;

function TLogBufferingFormatter.FormatFooter(
  const Records: TLogRecordArray): string;
begin
  Result := '';
end;

function TLogBufferingFormatter.FormatRecords(
  var Records: TLogRecordArray): string;
var
  I: Integer;
  F: TLogFormatter;
begin
  Result := '';
  if Length(Records) > 0 then
  begin
    F := LineFmt;
    { without a formatter, use the common one }
    if F = nil then
      F := LogDefaultFormatter;
    Result := Result + FormatHeader(Records);
    for I := 0 to High(Records) do
      Result := Result + F.FormatRecord(Records[I]);
    Result := Result + FormatFooter(Records);
  end;
end;

function PyClassNameOf(Obj: TObject): string; forward;

{ ---- sys.stderr ---- }

procedure StderrWrite(const S: string);
begin
  if S = '' then
    Exit;
  { a test can send it into a stream }
  if LogStderr <> nil then
    LogStderr.WriteBuffer(S[1], Length(S))
  else
  begin
    Write(ErrOutput, S);
    Flush(ErrOutput);
  end;
end;

{ ---- handler registry ---- }

procedure AddHandlerRef(H: TLogHandler);
begin
  AcquireLock;
  try
    SetLength(FHandlerList, Length(FHandlerList) + 1);
    FHandlerList[High(FHandlerList)] := H;
  finally
    ReleaseLock;
  end;
end;

procedure RemoveHandlerRef(H: TLogHandler);
var
  I, J: Integer;
begin
  AcquireLock;
  try
    for I := 0 to High(FHandlerList) do
      if FHandlerList[I] = H then
      begin
        for J := I to High(FHandlerList) - 1 do
          FHandlerList[J] := FHandlerList[J + 1];
        SetLength(FHandlerList, Length(FHandlerList) - 1);
        Break;
      end;
  finally
    ReleaseLock;
  end;
end;

function HandlerIndex(const AName: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FHandlerNames) do
    if FHandlerNames[I] = AName then
      Exit(I);
  Result := -1;
end;

procedure DelHandlerName(const AName: string);
var
  I, J: Integer;
begin
  I := HandlerIndex(AName);
  { not there, so nothing to do }
  if I < 0 then
    Exit;
  for J := I to High(FHandlerNames) - 1 do
  begin
    FHandlerNames[J] := FHandlerNames[J + 1];
    FHandlerObjs[J] := FHandlerObjs[J + 1];
  end;
  SetLength(FHandlerNames, Length(FHandlerNames) - 1);
  SetLength(FHandlerObjs, Length(FHandlerObjs) - 1);
end;

procedure SetHandlerName(const AName: string; H: TLogHandler);
var
  I: Integer;
begin
  I := HandlerIndex(AName);
  if I >= 0 then
  begin
    { a name that is known gets the new handler }
    FHandlerObjs[I] := H;
    Exit;
  end;
  SetLength(FHandlerNames, Length(FHandlerNames) + 1);
  FHandlerNames[High(FHandlerNames)] := AName;
  SetLength(FHandlerObjs, Length(FHandlerObjs) + 1);
  FHandlerObjs[High(FHandlerObjs)] := H;
end;

function LogGetHandlerByName(const AName: string): TLogHandler;
var
  I: Integer;
begin
  I := HandlerIndex(AName);
  if I >= 0 then
    Result := FHandlerObjs[I]
  else
    Result := nil;
end;

function LogGetHandlerNames: TStringArray;
begin
  Result := Copy(FHandlerNames);
end;

{ ---- Handler ---- }

constructor TLogHandler.Create(ALevel: Integer);
begin
  inherited Create;
  FName := '';
  { an unknown level raises an error }
  Level := LogCheckLevel(ALevel);
  Formatter := nil;
  Closed := False;
  AddHandlerRef(Self);
  CreateLock;
end;

destructor TLogHandler.Destroy;
var
  I: Integer;
begin
  AcquireLock;
  try
    I := HandlerIndex(FName);
    { another handler may have taken the name since }
    if (FName <> '') and (I >= 0) and (FHandlerObjs[I] = Self) then
      DelHandlerName(FName);
  finally
    ReleaseLock;
  end;
  RemoveHandlerRef(Self);
  if HasLock then
    DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TLogHandler.SetNameProp(const AName: string);
begin
  AcquireLock;
  try
    { the old name becomes free }
    if HandlerIndex(FName) >= 0 then
      DelHandlerName(FName);
    FName := AName;
    if AName <> '' then
      SetHandlerName(AName, Self);
  finally
    ReleaseLock;
  end;
end;

procedure TLogHandler.CreateLock;
begin
  InitCriticalSection(FLock);
  HasLock := True;
end;

procedure TLogHandler.Acquire;
begin
  if HasLock then
    EnterCriticalSection(FLock);
end;

procedure TLogHandler.Release;
begin
  if HasLock then
    LeaveCriticalSection(FLock);
end;

procedure TLogHandler.SetLevel(ALevel: Integer);
begin
  Level := LogCheckLevel(ALevel);
end;

procedure TLogHandler.SetLevel(const LevelName: string);
begin
  Level := LogCheckLevel(LevelName);
end;

function TLogHandler.FormatRecord(var Rec: TLogRecord): string;
var
  F: TLogFormatter;
begin
  if Formatter <> nil then
    F := Formatter
  else
    F := LogDefaultFormatter;
  Result := F.FormatRecord(Rec);
end;

procedure TLogHandler.Emit(var Rec: TLogRecord);
begin
  { a class below has to write this }
  PyRaise('NotImplementedError',
    'emit must be implemented by Handler subclasses');
end;

function TLogHandler.Handle(var Rec: TLogRecord): Boolean;
var
  Replaced: Boolean;
  NewRec: TLogRecord;
begin
  NewRec := Default(TLogRecord);
  Result := FilterRecord(Rec, Replaced, NewRec);
  if Result then
  begin
    { only one thread at a time may write }
    Acquire;
    try
      { a filter has put another record in its place }
      if Replaced then
        Emit(NewRec)
      else
        Emit(Rec);
    finally
      Release;
    end;
  end;
end;

procedure TLogHandler.SetFormatter(Fmt: TLogFormatter);
begin
  Formatter := Fmt;
end;

procedure TLogHandler.Flush;
begin
end;

procedure TLogHandler.Close;
begin
  AcquireLock;
  try
    Closed := True;
    { the name can be used again }
    if (FName <> '') and (HandlerIndex(FName) >= 0) then
      DelHandlerName(FName);
  finally
    ReleaseLock;
  end;
end;

procedure TLogHandler.HandleError(const Rec: TLogRecord);
var
  Ei: TLogExcInfo;
  Line: string;
begin
  { a program that is finished should not show this }
  if not LogRaiseExceptions then
    Exit;
  { the error that is just being handled }
  Ei := LogExcInfoCurrent;
  try
    StderrWrite('--- Logging error ---'#10);
    if Ei.TypeName = '' then
      Line := 'NoneType: None'
    else if Ei.Message = '' then
      Line := Ei.TypeName
    else
      Line := Ei.TypeName + ': ' + Ei.Message;
    StderrWrite(Ei.Traceback + Line + #10);
    StderrWrite('Call stack:'#10);
    { the place in the program that sent the message }
    StderrWrite('Logged from file ' + Rec.Filename + ', line ' +
      IntToStr(Rec.Lineno) + #10);
    StderrWrite('Message: ' + PythonReprStr(Rec.Msg) + #10 +
      'Arguments: ' + LogArgsStr(Rec.Args) + #10);
  except
    { nothing left where this could be told }
    on EStreamError do ;
    on EInOutError do ;
  end;
end;

function TLogHandler.FlushOnClose: Boolean;
begin
  Result := True;
end;

function TLogHandler.Repr: string;
begin
  Result := '<' + PyClassNameOf(Self) + ' (' + LogGetLevelName(Level) + ')>';
end;

{ ---- StreamHandler ---- }

constructor TLogStreamHandler.Create(ALevel: Integer);
begin
  inherited Create(ALevel);
  Terminator := #10;
  FStream := nil;
  FStreamIsNone := False;   { the default stream is sys.stderr }
  StreamName := '<stderr>';
end;

constructor TLogStreamHandler.CreateStream(AStream: TStream);
begin
  Create(LOG_NOTSET);
  FStream := AStream;
  if AStream <> nil then
  begin
    { a file has a name to show, another stream has none }
    if AStream is TFileStream then
      StreamName := TFileStream(AStream).FileName
    else
      StreamName := '';
  end;
end;

function TLogStreamHandler.GetStream: TStream;
begin
  Result := FStream;
end;

procedure TLogStreamHandler.Flush;
begin
  Acquire;
  try
    { TStream writes are unbuffered; sys.stderr is flushed on write }
  finally
    Release;
  end;
end;

procedure StreamWrite(H: TLogStreamHandler; const S: string);
var
  St: TStream;
begin
  { no stream at all is an error, as in Python }
  if H.FStreamIsNone then
    PyRaise('AttributeError', '''NoneType'' object has no attribute ''write''');
  St := H.Stream;
  { nil without that mark is the error output }
  if St = nil then
    StderrWrite(S)
  else if S <> '' then
    St.WriteBuffer(S[1], Length(S));
end;

procedure TLogStreamHandler.Emit(var Rec: TLogRecord);
var
  Msg: string;
begin
  try
    Msg := FormatRecord(Rec);
    StreamWrite(Self, Msg + Terminator);
    Flush;
  except
    { this one is too grave to be hidden }
    on E: EStackOverflow do
      raise;
    { a log message must never stop the program }
    on E: Exception do
      HandleError(Rec);
  end;
end;

{ setStream: returns the old stream (nil when unchanged; the old
  stream is nil also when it was sys.stderr). AStream = nil means
  None. }
function TLogStreamHandler.SetStream(AStream: TStream): TStream;
begin
  { nil can mean two things, so look at the mark too }
  if (AStream = FStream) and not ((AStream = nil) and not FStreamIsNone) then
    Exit(nil);
  Result := FStream;
  Acquire;
  try
    { the old stream gets all its text first }
    Flush;
    FStream := AStream;
    FStreamIsNone := AStream = nil;
    if AStream is TFileStream then
      StreamName := TFileStream(AStream).FileName
    else
      StreamName := '';
  finally
    Release;
  end;
end;

function TLogStreamHandler.Repr: string;
var
  N: string;
begin
  N := StreamName;
  if N <> '' then
    N := N + ' ';
  Result := '<' + PyClassNameOf(Self) + ' ' + N + '(' + LogGetLevelName(Level) + ')>';
end;

{ ---- FileHandler ---- }

{ os.path.abspath }
function AbsPath(const P: string): string;
begin
  Result := ExpandFileName(P);
end;

function OSErrorText(Code: Integer; const Path: string): string;
begin
  Result := '[Errno ' + IntToStr(Code) + '] ' + SysErrorMessage(Code) +
    ': ' + PythonReprStr(Path);
end;

constructor TLogFileHandler.CreateFile(const AFilename: string;
  const AMode: string; const AEncoding: string; ADelay: Boolean;
  const AErrors: string);
begin
  { the full path, as the program may change its folder }
  BaseFilename := AbsPath(AFilename);
  Mode := AMode;
  Encoding := AEncoding;
  { a binary file has no encoding }
  if Pos('b', AMode) = 0 then
    if Encoding = '' then
      Encoding := 'utf-8';
  Errors := AErrors;
  Delay := ADelay;
  { open the file only with the first message }
  if ADelay then
  begin
    { Handler.__init__ only; the stream is None until first emit }
    Create(LOG_NOTSET);
    FStream := nil;
    FStreamIsNone := True;
  end
  else
  begin
    Create(LOG_NOTSET);
    FStream := OpenFile;
  end;
  StreamName := BaseFilename;
end;

destructor TLogFileHandler.Destroy;
begin
  { the file was opened here, so close it here }
  if not FStreamIsNone then
    FreeAndNil(FStream);
  inherited Destroy;
end;

type
  { a file opened in append mode: every write goes to the current end
    of the file (O_APPEND), even after another writer truncated it }
  TLogAppendStream = class(TFileStream)
  public
    function Write(const Buffer; Count: Longint): Longint; override;
  end;

function TLogAppendStream.Write(const Buffer; Count: Longint): Longint;
begin
  Seek(0, soEnd);
  Result := inherited Write(Buffer, Count);
end;

function TLogFileHandler.OpenFile: TStream;
var
  M: string;
  Exists: Boolean;
begin
  { b and t make no difference here }
  M := StringReplace(StringReplace(Mode, 'b', '', []), 't', '', []);
  Exists := FileExists(BaseFilename);
  try
    if (M = 'w') or (M = 'w+') then
      Result := TFileStream.Create(BaseFilename, fmCreate or fmShareDenyNone)
    else if (M = 'x') or (M = 'x+') then
    begin
      { x is only for files that do not exist }
      if Exists then
        PyRaise('OSError', '[Errno 17] File exists: ' +
          PythonReprStr(BaseFilename));
      Result := TFileStream.Create(BaseFilename, fmCreate or fmShareDenyNone);
    end
    else if (M = 'a') or (M = 'a+') then
    begin
      if Exists then
        Result := TLogAppendStream.Create(BaseFilename, fmOpenReadWrite or
          fmShareDenyNone)
      else
        Result := TLogAppendStream.Create(BaseFilename, fmCreate or
          fmShareDenyNone);
      { so that Position is right from the start }
      Result.Seek(0, soEnd);
    end
    else if (M = 'r+') then
    begin
      if not Exists then
        PyRaise('OSError', '[Errno 2] No such file or directory: ' +
          PythonReprStr(BaseFilename));
      Result := TFileStream.Create(BaseFilename, fmOpenReadWrite or
        fmShareDenyNone);
    end
    else
      PyRaise('ValueError', 'invalid mode: ' + PythonReprStr(Mode));
  except
    { one kind of error for all, with the Python name }
    on E: EFOpenError do
      PyRaise('OSError', E.Message);
    on E: EFCreateError do
      PyRaise('OSError', E.Message);
  end;
end;

{ Handler.close on a FileHandler (StreamHandler.close is Handler.close) }
procedure CloseBase(H: TLogHandler);
begin
  AcquireLock;
  try
    H.Closed := True;
    if (H.FName <> '') and (HandlerIndex(H.FName) >= 0) then
      DelHandlerName(H.FName);
  finally
    ReleaseLock;
  end;
end;

procedure TLogFileHandler.Close;
var
  S: TStream;
begin
  Acquire;
  try
    try
      { the file may never have been opened }
      if (not FStreamIsNone) and (FStream <> nil) then
      begin
        try
          Flush;
        { let go of the file also when the last write fails }
        finally
          S := FStream;
          FStream := nil;
          FStreamIsNone := True;
          S.Free;
        end;
      end;
    finally
      CloseBase(Self);
    end;
  finally
    Release;
  end;
end;

procedure TLogFileHandler.Emit(var Rec: TLogRecord);
begin
  { the file is opened when it is needed }
  if FStreamIsNone or (FStream = nil) then
    { a closed file in mode w would lose its text if opened again }
    if (Mode <> 'w') or not Closed then
    begin
      FStream := OpenFile;
      FStreamIsNone := False;
    end;
  { without a file the message is dropped }
  if (not FStreamIsNone) and (FStream <> nil) then
    inherited Emit(Rec);
end;

function TLogFileHandler.Repr: string;
begin
  Result := '<' + PyClassNameOf(Self) + ' ' + BaseFilename + ' (' +
    LogGetLevelName(Level) + ')>';
end;

{ ---- _StderrHandler ---- }

function TLogStderrHandler.GetStream: TStream;
begin
  Result := nil;   { always the current sys.stderr }
end;

{ ---- NullHandler ---- }

function TLogNullHandler.Handle(var Rec: TLogRecord): Boolean;
begin
  Result := False;
end;

procedure TLogNullHandler.Emit(var Rec: TLogRecord);
begin
end;

procedure TLogNullHandler.CreateLock;
{ it writes nothing, so it needs no lock }
begin
  HasLock := False;
end;

{ ---- Python class names for repr ---- }

function PyClassNameOf(Obj: TObject): string;
var
  N: string;
begin
  if Obj is TLogStderrHandler then
    Exit('_StderrHandler');
  N := Obj.ClassName;
  { take off the letters that all these classes begin with }
  if (Length(N) > 4) and (Copy(N, 1, 4) = 'TLog') then
    Result := Copy(N, 5, Length(N))
  else
    Result := N;
end;

{ ---- findCaller over the Pascal call stack ---- }

type
  TFrameInfo = record
    HasInfo: Boolean;
    Filename: string;
    Lineno: Integer;
    FuncName: string;
  end;

{ Parses the line-info text "  $ADDR  FUNC,  line N of FILE". }
function FrameInfoOf(Addr: CodePointer): TFrameInfo;
var
  S, Rest, NumS: string;
  P, Q: Integer;
begin
  Result := Default(TFrameInfo);
  try
    S := BackTraceStrFunc(Addr);
  except
    Exit;
  end;
  { without debug information there is no line number }
  P := Pos(' line ', S);
  if P = 0 then
    Exit;
  Rest := Copy(S, P + 6, Length(S));
  Q := Pos(' of ', Rest);
  if Q = 0 then
    Exit;
  NumS := Trim(Copy(Rest, 1, Q - 1));
  Result.Lineno := StrToIntDef(NumS, 0);
  Result.Filename := Trim(Copy(Rest, Q + 4, Length(Rest)));
  { the routine name sits between the address and the comma }
  S := Trim(Copy(S, 1, P - 1));
  if (S <> '') and (S[Length(S)] = ',') then
    Delete(S, Length(S), 1);
  Q := Pos(' ', S);
  if (S <> '') and (S[1] = '$') then
  begin
    if Q > 0 then
      S := Trim(Copy(S, Q + 1, Length(S)))
    else
      S := '';
  end;
  Result.FuncName := S;
  Result.HasInfo := Result.Filename <> '';
end;

function IsInternalFrame(const F: TFrameInfo): Boolean;
begin
  Result := F.HasInfo and
    { routines of this unit are not the caller }
    (LowerCase(ExtractFileName(F.Filename)) = 'logging.pas');
end;

function DefaultFindCaller(StackInfo: Boolean;
  StackLevel: Integer): TLogCallerInfo;
const
  MaxFrames = 256;
var
  Frames: array of TFrameInfo;
  Fr, NextFr: Pointer;
  Addr: CodePointer;
  N, Idx, I: Integer;
  F: TFrameInfo;
  S: string;
begin
  Result := Default(TLogCallerInfo);
  Result.StackInfoIsNone := True;
  Frames := nil;
  { a stop, in case the stack is damaged }
  SetLength(Frames, MaxFrames);
  N := 0;
  Fr := get_frame;
  while (Fr <> nil) and (N < MaxFrames) do
  begin
    Addr := get_caller_addr(Fr);
    if Addr = nil then
      Break;
    Frames[N] := FrameInfoOf(Addr);
    Inc(N);
    NextFr := get_caller_frame(Fr);
    { the next frame must lie higher, or the chain is broken }
    if (NextFr = nil) or (PtrUInt(NextFr) <= PtrUInt(Fr)) then
      Break;
    Fr := NextFr;
  end;
  SetLength(Frames, N);
  { CPython starts at findCaller's own frame and moves outwards,
    counting the frames that are not inside the logging package. }
  Idx := -1;
  I := 0;
  while StackLevel > 0 do
  { more levels asked for than there are }
  begin
    if I >= N then
      Break;
    Idx := I;
    Inc(I);
    if not IsInternalFrame(Frames[Idx]) then
      Dec(StackLevel);
  end;
  { a program built without line information ends here }
  if (Idx < 0) or not Frames[Idx].HasInfo then
  begin
    Result.Filename := '(unknown file)';
    Result.Lineno := 0;
    Result.FuncName := '(unknown function)';
    Exit;
  end;
  F := Frames[Idx];
  Result.Filename := F.Filename;
  Result.Lineno := F.Lineno;
  Result.FuncName := F.FuncName;
  if StackInfo then
  begin
    S := 'Stack (most recent call last):'#10;
    { from the outermost call to the place of the message }
    for I := N - 1 downto Idx do
      if Frames[I].HasInfo then
        S := S + '  File "' + Frames[I].Filename + '", line ' +
          IntToStr(Frames[I].Lineno) + ', in ' + Frames[I].FuncName + #10;
    { the last line has no end }
    if EndsWithLF(S) then
      Delete(S, Length(S), 1);
    Result.StackInfo := S;
    Result.StackInfoIsNone := False;
  end;
end;

{ ---- PlaceHolder ---- }

constructor TLogPlaceHolder.Create(ALogger: TLogLogger);
begin
  inherited Create;
  LoggerMap := nil;
  SetLength(LoggerMap, 1);
  LoggerMap[0] := ALogger;
end;

procedure TLogPlaceHolder.Append(ALogger: TLogLogger);
var
  I: Integer;
begin
  for I := 0 to High(LoggerMap) do
    { each logger only once }
    if LoggerMap[I] = ALogger then
      Exit;
  SetLength(LoggerMap, Length(LoggerMap) + 1);
  LoggerMap[High(LoggerMap)] := ALogger;
end;

procedure LogSetLoggerClass(AClass: TLogLoggerClass);
begin
  if AClass = nil then
    PyRaise('TypeError', 'logger not derived from logging.Logger: None');
  FLoggerClass := AClass;
end;

function LogGetLoggerClass: TLogLoggerClass;
begin
  Result := FLoggerClass;
end;

{ ---- Manager ---- }

constructor TLogManager.Create(ARoot: TLogLogger);
begin
  inherited Create;
  Root := ARoot;
  FDisable := 0;
  EmittedNoHandlerWarning := False;
  LoggerDictNames := nil;
  LoggerDictObjs := nil;
  LoggerClass := nil;
  LogRecordFactory := nil;
end;

destructor TLogManager.Destroy;
var
  I: Integer;
begin
  { also frees all loggers, but not the root }
  for I := 0 to High(LoggerDictObjs) do
    LoggerDictObjs[I].Free;
  inherited Destroy;
end;

procedure TLogManager.SetDisable(AValue: Integer);
begin
  FDisable := LogCheckLevel(AValue);
end;

function TLogManager.LookupDict(const AName: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(LoggerDictNames) do
    if LoggerDictNames[I] = AName then
      Exit(I);
  Result := -1;
end;

procedure DictPut(M: TLogManager; const AName: string; Obj: TObject);
var
  I: Integer;
begin
  I := M.LookupDict(AName);
  if I >= 0 then
  begin
    M.LoggerDictObjs[I] := Obj;
    Exit;
  end;
  SetLength(M.LoggerDictNames, Length(M.LoggerDictNames) + 1);
  M.LoggerDictNames[High(M.LoggerDictNames)] := AName;
  SetLength(M.LoggerDictObjs, Length(M.LoggerDictObjs) + 1);
  M.LoggerDictObjs[High(M.LoggerDictObjs)] := Obj;
end;

function TLogManager.GetLogger(const AName: string): TLogLogger;
var
  I: Integer;
  PH: TLogPlaceHolder;
  Cls: TLogLoggerClass;
begin
  AcquireLock;
  try
    { the class for this manager, or else the one for all }
    Cls := LoggerClass;
    if Cls = nil then
      Cls := FLoggerClass;
    I := LookupDict(AName);
    if I >= 0 then
    begin
      { only a child was made so far, and this name kept a place }
      if LoggerDictObjs[I] is TLogPlaceHolder then
      begin
        PH := TLogPlaceHolder(LoggerDictObjs[I]);
        Result := Cls.Create(AName);
        Result.Manager := Self;
        LoggerDictObjs[I] := Result;
        { its children now hang below the new logger }
        FixupChildren(PH, Result);
        FixupParents(Result);
        PH.Free;
      end
      else
        Result := TLogLogger(LoggerDictObjs[I]);
    end
    else
    begin
      Result := Cls.Create(AName);
      Result.Manager := Self;
      DictPut(Self, AName, Result);
      FixupParents(Result);
    end;
  finally
    ReleaseLock;
  end;
end;

procedure TLogManager.SetLoggerClass(AClass: TLogLoggerClass);
begin
  LoggerClass := AClass;
end;

procedure TLogManager.SetLogRecordFactory(F: TLogRecordFactory);
begin
  LogRecordFactory := F;
end;

{ str.rfind(ch, 0, EndEx) over 0-based indices; -1 when absent }
function RFindDot(const S: string; EndEx: Integer): Integer;
var
  I: Integer;
begin
  { the search starts before this place }
  if EndEx > Length(S) then
    EndEx := Length(S);
  for I := EndEx - 1 downto 0 do
    if S[I + 1] = '.' then
      Exit(I);
  Result := -1;
end;

procedure TLogManager.FixupParents(ALogger: TLogLogger);
var
  AName, SubStr: string;
  I, J: Integer;
  Rv: TLogLogger;
begin
  AName := ALogger.Name;
  { go up in the name, one dot after the other }
  I := RFindDot(AName, Length(AName));
  Rv := nil;
  while (I > 0) and (Rv = nil) do
  begin
    SubStr := Copy(AName, 1, I);
    J := LookupDict(SubStr);
    { nobody has made this one yet, so keep the place }
    if J < 0 then
      DictPut(Self, SubStr, TLogPlaceHolder.Create(ALogger))
    else if LoggerDictObjs[J] is TLogLogger then
      Rv := TLogLogger(LoggerDictObjs[J])
    else
      { the place is kept already, so note one more child }
      TLogPlaceHolder(LoggerDictObjs[J]).Append(ALogger);
    I := RFindDot(AName, I - 1);
  end;
  { no logger with a name above, so it is the root }
  if Rv = nil then
    Rv := Root;
  ALogger.Parent := Rv;
end;

procedure TLogManager.FixupChildren(PH: TLogPlaceHolder; ALogger: TLogLogger);
var
  AName: string;
  NameLen, I: Integer;
  C: TLogLogger;
begin
  AName := ALogger.Name;
  NameLen := Length(AName);
  for I := 0 to High(PH.LoggerMap) do
  begin
    C := PH.LoggerMap[I];
    { the child may hang below one that is nearer to it }
    if Copy(C.Parent.Name, 1, NameLen) <> AName then
    begin
      ALogger.Parent := C.Parent;
      C.Parent := ALogger;
    end;
  end;
end;

procedure TLogManager.ClearCache;
var
  I: Integer;
begin
  AcquireLock;
  try
    { all of them, as a change goes down to the children }
    for I := 0 to High(LoggerDictObjs) do
      if LoggerDictObjs[I] is TLogLogger then
        TLogLogger(LoggerDictObjs[I]).CacheClear;
    Root.CacheClear;
  finally
    ReleaseLock;
  end;
end;

{ ---- Logger ---- }

constructor TLogLogger.Create(const AName: string; ALevel: Integer);
begin
  inherited Create;
  Name := AName;
  Level := LogCheckLevel(ALevel);
  Parent := nil;
  { also hand messages on to the parent }
  Propagate := True;
  Handlers := nil;
  Disabled := False;
  Manager := FManager;
  CacheClear;
end;

procedure TLogLogger.CacheClear;
begin
  FCacheLevels := nil;
  FCacheValues := nil;
end;

procedure TLogLogger.SetLevel(ALevel: Integer);
begin
  Level := LogCheckLevel(ALevel);
  { the kept answers may be wrong now }
  Manager.ClearCache;
end;

procedure TLogLogger.SetLevel(const LevelName: string);
begin
  Level := LogCheckLevel(LevelName);
  Manager.ClearCache;
end;

procedure TLogLogger.Debug(const Msg: string);
begin
  if IsEnabledFor(LOG_DEBUG) then
    DoLog(LOG_DEBUG, Msg, PyTuple([]), LogKw);
end;

procedure TLogLogger.Debug(const Msg: string; const Args: array of const);
begin
  if IsEnabledFor(LOG_DEBUG) then
    DoLog(LOG_DEBUG, Msg, LogArgs(Args), LogKw);
end;

procedure TLogLogger.Debug(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  if IsEnabledFor(LOG_DEBUG) then
    DoLog(LOG_DEBUG, Msg, LogArgs(Args), Kw);
end;

procedure TLogLogger.Info(const Msg: string);
begin
  if IsEnabledFor(LOG_INFO) then
    DoLog(LOG_INFO, Msg, PyTuple([]), LogKw);
end;

procedure TLogLogger.Info(const Msg: string; const Args: array of const);
begin
  if IsEnabledFor(LOG_INFO) then
    DoLog(LOG_INFO, Msg, LogArgs(Args), LogKw);
end;

procedure TLogLogger.Info(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  if IsEnabledFor(LOG_INFO) then
    DoLog(LOG_INFO, Msg, LogArgs(Args), Kw);
end;

procedure TLogLogger.Warning(const Msg: string);
begin
  if IsEnabledFor(LOG_WARNING) then
    DoLog(LOG_WARNING, Msg, PyTuple([]), LogKw);
end;

procedure TLogLogger.Warning(const Msg: string; const Args: array of const);
begin
  if IsEnabledFor(LOG_WARNING) then
    DoLog(LOG_WARNING, Msg, LogArgs(Args), LogKw);
end;

procedure TLogLogger.Warning(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  if IsEnabledFor(LOG_WARNING) then
    DoLog(LOG_WARNING, Msg, LogArgs(Args), Kw);
end;

procedure TLogLogger.Warn(const Msg: string; const Args: array of const);
begin
  Warning(Msg, Args);
end;

procedure TLogLogger.Error(const Msg: string);
begin
  if IsEnabledFor(LOG_ERROR) then
    DoLog(LOG_ERROR, Msg, PyTuple([]), LogKw);
end;

procedure TLogLogger.Error(const Msg: string; const Args: array of const);
begin
  if IsEnabledFor(LOG_ERROR) then
    DoLog(LOG_ERROR, Msg, LogArgs(Args), LogKw);
end;

procedure TLogLogger.Error(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  if IsEnabledFor(LOG_ERROR) then
    DoLog(LOG_ERROR, Msg, LogArgs(Args), Kw);
end;

{ exception(): exc_info defaults to True }
function ExcDefault(const Kw: TLogKw): TLogKw;
begin
  Result := Kw;
  if Result.ExcMode = lemNone then
    { an error that was given stays }
    Result.ExcMode := lemCurrent;
end;

procedure TLogLogger.Exception(const Msg: string);
begin
  Error(Msg, [], ExcDefault(LogKw));
end;

procedure TLogLogger.Exception(const Msg: string; const Args: array of const);
begin
  Error(Msg, Args, ExcDefault(LogKw));
end;

procedure TLogLogger.Exception(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  Error(Msg, Args, ExcDefault(Kw));
end;

procedure TLogLogger.Critical(const Msg: string);
begin
  if IsEnabledFor(LOG_CRITICAL) then
    DoLog(LOG_CRITICAL, Msg, PyTuple([]), LogKw);
end;

procedure TLogLogger.Critical(const Msg: string; const Args: array of const);
begin
  if IsEnabledFor(LOG_CRITICAL) then
    DoLog(LOG_CRITICAL, Msg, LogArgs(Args), LogKw);
end;

procedure TLogLogger.Critical(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  if IsEnabledFor(LOG_CRITICAL) then
    DoLog(LOG_CRITICAL, Msg, LogArgs(Args), Kw);
end;

procedure TLogLogger.Fatal(const Msg: string; const Args: array of const);
begin
  Critical(Msg, Args);
end;

procedure TLogLogger.Log(ALevel: Integer; const Msg: string);
begin
  LogV(ALevel, Msg, PyTuple([]), LogKw);
end;

procedure TLogLogger.Log(ALevel: Integer; const Msg: string;
  const Args: array of const);
begin
  LogV(ALevel, Msg, LogArgs(Args), LogKw);
end;

procedure TLogLogger.Log(ALevel: Integer; const Msg: string;
  const Args: array of const; const Kw: TLogKw);
begin
  LogV(ALevel, Msg, LogArgs(Args), Kw);
end;

procedure TLogLogger.LogV(ALevel: Integer; const Msg: string;
  const Args: TLogValue; const Kw: TLogKw);
begin
  if IsEnabledFor(ALevel) then
    DoLog(ALevel, Msg, Args, Kw);
end;

function TLogLogger.FindCaller(StackInfo: Boolean;
  StackLevel: Integer): TLogCallerInfo;
begin
  { a program can tell the place on its own }
  if Assigned(LogFindCallerHook) then
    Result := LogFindCallerHook(StackInfo, StackLevel)
  else
    Result := DefaultFindCaller(StackInfo, StackLevel);
end;

function TLogLogger.MakeRecord(const AName: string; ALevel: Integer;
  const Fn: string; Lno: Integer; const Msg: string;
  const Args: TLogValue; const ExcInfo: TLogExcInfo;
  const Func: string; FuncIsNone: Boolean; const Kw: TLogKw;
  const SInfo: string; SInfoIsNone: Boolean): TLogRecord;
var
  I: Integer;
  Key: string;
  Dummy: TLogValue;
begin
  Result := CallFactory(AName, ALevel, Fn, Lno, Msg, Args, ExcInfo, Func,
    FuncIsNone, SInfo, SInfoIsNone);
  { names that are used already are not allowed }
  if Kw.HasExtra then
    for I := 0 to High(Kw.ExtraNames) do
    begin
      Key := Kw.ExtraNames[I];
      if (Key = 'message') or (Key = 'asctime') or
        LogRecordGetAttr(Result, Key, Dummy) then
        PyRaise('KeyError', PythonReprStr('Attempt to overwrite ' +
          PythonReprStr(Key) + ' in LogRecord'));
      LogRecordSetAttr(Result, Key, Kw.ExtraValues[I]);
    end;
end;

procedure TLogLogger.DoLog(ALevel: Integer; const Msg: string;
  const Args: TLogValue; const Kw: TLogKw);
var
  CI: TLogCallerInfo;
  Ei: TLogExcInfo;
  Rec: TLogRecord;
begin
  { the place in the program }
  CI := FindCaller(Kw.StackInfo, Kw.StackLevel);
  { the current error, a given one, or none }
  case Kw.ExcMode of
    lemCurrent: Ei := LogExcInfoCurrent;
    lemGiven: Ei := Kw.Exc;
  else
    Ei := LogExcInfoNone;
  end;
  Rec := MakeRecord(Name, ALevel, CI.Filename, CI.Lineno, Msg, Args, Ei,
    CI.FuncName, False, Kw, CI.StackInfo, CI.StackInfoIsNone);
  Handle(Rec);
end;

procedure TLogLogger.Handle(var Rec: TLogRecord);
var
  Replaced: Boolean;
  NewRec: TLogRecord;
begin
  if Disabled then
    Exit;
  NewRec := Default(TLogRecord);
  if not FilterRecord(Rec, Replaced, NewRec) then
    Exit;
  if Replaced then
    CallHandlers(NewRec)
  else
    CallHandlers(Rec);
end;

procedure TLogLogger.AddHandler(H: TLogHandler);
var
  I: Integer;
begin
  AcquireLock;
  try
    for I := 0 to High(Handlers) do
      { each handler only once }
      if Handlers[I] = H then
        Exit;
    SetLength(Handlers, Length(Handlers) + 1);
    Handlers[High(Handlers)] := H;
  finally
    ReleaseLock;
  end;
end;

procedure TLogLogger.RemoveHandler(H: TLogHandler);
var
  I, J: Integer;
begin
  AcquireLock;
  try
    for I := 0 to High(Handlers) do
      if Handlers[I] = H then
      begin
        for J := I to High(Handlers) - 1 do
          Handlers[J] := Handlers[J + 1];
        SetLength(Handlers, Length(Handlers) - 1);
        { the lock is given back on the way out }
        Exit;
      end;
  finally
    ReleaseLock;
  end;
end;

function TLogLogger.HasHandlers: Boolean;
var
  C: TLogLogger;
begin
  C := Self;
  Result := False;
  { this logger, and then all above it }
  while C <> nil do
  begin
    if Length(C.Handlers) > 0 then
      Exit(True);
    { the way up ends here }
    if not C.Propagate then
      Break
    else
      C := C.Parent;
  end;
end;

procedure TLogLogger.CallHandlers(var Rec: TLogRecord);
var
  C: TLogLogger;
  Found, I: Integer;
  H: TLogHandler;
begin
  C := Self;
  Found := 0;
  while C <> nil do
  begin
    I := 0;
    { the length may change while a handler works }
    while I < Length(C.Handlers) do
    begin
      H := C.Handlers[I];
      { a handler counts also when its level is too high }
      Inc(Found);
      if Rec.LevelNo >= H.Level then
        H.Handle(Rec);
      Inc(I);
    end;
    if not C.Propagate then
      C := nil
    else
      C := C.Parent;
  end;
  { nobody listens, so use the last resort }
  if Found = 0 then
  begin
    if LogLastResort <> nil then
    begin
      if Rec.LevelNo >= LogLastResort.Level then
        LogLastResort.Handle(Rec);
    end
    { tell this only once }
    else if LogRaiseExceptions and not Manager.EmittedNoHandlerWarning then
    begin
      StderrWrite('No handlers could be found for logger "' + Name + '"'#10);
      Manager.EmittedNoHandlerWarning := True;
    end;
  end;
end;

function TLogLogger.GetEffectiveLevel: Integer;
var
  L: TLogLogger;
begin
  L := Self;
  while L <> nil do
  begin
    { 0 means: ask the parent }
    if L.Level <> 0 then
      Exit(L.Level);
    L := L.Parent;
  end;
  Result := LOG_NOTSET;
end;

function TLogLogger.IsEnabledFor(ALevel: Integer): Boolean;
var
  I: Integer;
begin
  if Disabled then
    Exit(False);
  { every message asks this, so the answers are kept }
  { CPython reads the cache without the lock, because its interpreter lock
    makes that safe. Here another thread may be growing the arrays. }
  AcquireLock;
  try
    for I := 0 to High(FCacheLevels) do
      if FCacheLevels[I] = ALevel then
        Exit(FCacheValues[I]);
    if Manager.Disable >= ALevel then
      Result := False
    else
      Result := ALevel >= GetEffectiveLevel;
    SetLength(FCacheLevels, Length(FCacheLevels) + 1);
    FCacheLevels[High(FCacheLevels)] := ALevel;
    SetLength(FCacheValues, Length(FCacheValues) + 1);
    FCacheValues[High(FCacheValues)] := Result;
  finally
    ReleaseLock;
  end;
end;

function TLogLogger.GetChild(const Suffix: string): TLogLogger;
var
  S: string;
begin
  S := Suffix;
  { the root has no name to put in front }
  if FRoot <> Self then
    S := Name + '.' + Suffix;
  Result := Manager.GetLogger(S);
end;

function HierLevel(L: TLogLogger): Integer;
var
  I: Integer;
begin
  if L = L.Manager.Root then
    Exit(0);
  { the depth is the number of dots plus one }
  Result := 1;
  for I := 1 to Length(L.Name) do
    if L.Name[I] = '.' then
      Inc(Result);
end;

function TLogLogger.GetChildren: TLogLoggerArray;
var
  I: Integer;
  Item: TLogLogger;
begin
  Result := nil;
  AcquireLock;
  try
    for I := 0 to High(Manager.LoggerDictObjs) do
      if Manager.LoggerDictObjs[I] is TLogLogger then
      begin
        Item := TLogLogger(Manager.LoggerDictObjs[I]);
        { only direct children, not those with a gap between }
        if (Item.Parent = Self) and
          (HierLevel(Item) = 1 + HierLevel(Item.Parent)) then
        begin
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := Item;
        end;
      end;
  finally
    ReleaseLock;
  end;
end;

function TLogLogger.Repr: string;
begin
  Result := '<' + PyClassNameOf(Self) + ' ' + Name + ' (' +
    LogGetLevelName(GetEffectiveLevel) + ')>';
end;

constructor TLogRootLogger.CreateRoot(ALevel: Integer);
begin
  Create('root', ALevel);
end;

{ ---- LoggerAdapter ---- }

constructor TLogLoggerAdapter.Create(ALogger: TLogLogger);
begin
  inherited Create;
  Logger := ALogger;
  HasExtra := False;
end;

constructor TLogLoggerAdapter.Create(ALogger: TLogLogger;
  const ENames: TStringArray; const EValues: array of TLogValue);
var
  I: Integer;
begin
  Create(ALogger);
  HasExtra := True;
  ExtraNames := Copy(ENames);
  SetLength(ExtraValues, Length(EValues));
  for I := 0 to High(EValues) do
    ExtraValues[I] := EValues[I];
end;

procedure TLogLoggerAdapter.Process(var Msg: string; var Kw: TLogKw);
begin
  { the fields of the adapter take the place of those of the call }
  Kw.HasExtra := HasExtra;
  Kw.ExtraNames := Copy(ExtraNames);
  Kw.ExtraValues := Copy(ExtraValues);
end;

procedure TLogLoggerAdapter.LogV(ALevel: Integer; const Msg: string;
  const Args: TLogValue; const Kw: TLogKw);
var
  M: string;
  K: TLogKw;
begin
  { ask first, as Process may be slow }
  if IsEnabledFor(ALevel) then
  begin
    M := Msg;
    K := Kw;
    Process(M, K);
    Logger.LogV(ALevel, M, Args, K);
  end;
end;

procedure TLogLoggerAdapter.Debug(const Msg: string; const Args: array of const);
begin
  LogV(LOG_DEBUG, Msg, LogArgs(Args), LogKw);
end;

procedure TLogLoggerAdapter.Debug(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  LogV(LOG_DEBUG, Msg, LogArgs(Args), Kw);
end;

procedure TLogLoggerAdapter.Info(const Msg: string; const Args: array of const);
begin
  LogV(LOG_INFO, Msg, LogArgs(Args), LogKw);
end;

procedure TLogLoggerAdapter.Info(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  LogV(LOG_INFO, Msg, LogArgs(Args), Kw);
end;

procedure TLogLoggerAdapter.Warning(const Msg: string;
  const Args: array of const);
begin
  LogV(LOG_WARNING, Msg, LogArgs(Args), LogKw);
end;

procedure TLogLoggerAdapter.Warning(const Msg: string;
  const Args: array of const; const Kw: TLogKw);
begin
  LogV(LOG_WARNING, Msg, LogArgs(Args), Kw);
end;

procedure TLogLoggerAdapter.Warn(const Msg: string; const Args: array of const);
begin
  Warning(Msg, Args);
end;

procedure TLogLoggerAdapter.Error(const Msg: string; const Args: array of const);
begin
  LogV(LOG_ERROR, Msg, LogArgs(Args), LogKw);
end;

procedure TLogLoggerAdapter.Error(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  LogV(LOG_ERROR, Msg, LogArgs(Args), Kw);
end;

procedure TLogLoggerAdapter.Exception(const Msg: string;
  const Args: array of const);
begin
  LogV(LOG_ERROR, Msg, LogArgs(Args), ExcDefault(LogKw));
end;

procedure TLogLoggerAdapter.Exception(const Msg: string;
  const Args: array of const; const Kw: TLogKw);
begin
  LogV(LOG_ERROR, Msg, LogArgs(Args), ExcDefault(Kw));
end;

procedure TLogLoggerAdapter.Critical(const Msg: string;
  const Args: array of const);
begin
  LogV(LOG_CRITICAL, Msg, LogArgs(Args), LogKw);
end;

procedure TLogLoggerAdapter.Critical(const Msg: string;
  const Args: array of const; const Kw: TLogKw);
begin
  LogV(LOG_CRITICAL, Msg, LogArgs(Args), Kw);
end;

procedure TLogLoggerAdapter.Log(ALevel: Integer; const Msg: string;
  const Args: array of const);
begin
  LogV(ALevel, Msg, LogArgs(Args), LogKw);
end;

procedure TLogLoggerAdapter.Log(ALevel: Integer; const Msg: string;
  const Args: array of const; const Kw: TLogKw);
begin
  LogV(ALevel, Msg, LogArgs(Args), Kw);
end;

function TLogLoggerAdapter.IsEnabledFor(ALevel: Integer): Boolean;
begin
  Result := Logger.IsEnabledFor(ALevel);
end;

procedure TLogLoggerAdapter.SetLevel(ALevel: Integer);
begin
  Logger.SetLevel(ALevel);
end;

function TLogLoggerAdapter.GetEffectiveLevel: Integer;
begin
  Result := Logger.GetEffectiveLevel;
end;

function TLogLoggerAdapter.HasHandlers: Boolean;
begin
  Result := Logger.HasHandlers;
end;

function TLogLoggerAdapter.Name: string;
begin
  Result := Logger.Name;
end;

function TLogLoggerAdapter.Repr: string;
begin
  Result := '<' + PyClassNameOf(Self) + ' ' + Logger.Name + ' (' +
    LogGetLevelName(Logger.GetEffectiveLevel) + ')>';
end;

{ ---- module ---- }

function LogDefaultFormatter: TLogFormatter;
begin
  Result := FDefaultFormatter;
end;

function LogRoot: TLogLogger;
begin
  Result := FRoot;
end;

function LogManager: TLogManager;
begin
  Result := FManager;
end;

function LogGetLogger: TLogLogger;
begin
  Result := FRoot;
end;

function LogGetLogger(const AName: string): TLogLogger;
begin
  { the name of the root means the root }
  if (AName = '') or (AName = FRoot.Name) then
    Exit(FRoot);
  Result := FManager.GetLogger(AName);
end;

function LogBasicConfigDefaults: TLogBasicConfig;
begin
  Result := Default(TLogBasicConfig);
  Result.Style := '%';
  Result.FileMode := 'a';
end;

procedure LogBasicConfig;
begin
  LogBasicConfig(LogBasicConfigDefaults);
end;

procedure LogBasicConfig(const Cfg: TLogBasicConfig);
var
  HList: TLogHandlerArray;
  H: TLogHandler;
  Fmt: TLogFormatter;
  Style: Char;
  Mode, Errors, Encoding, Fs: string;
  I: Integer;
begin
  AcquireLock;
  try
    Errors := Cfg.Errors;
    if Errors = '' then
      Errors := 'backslashreplace';
    { bad characters are written with a backslash }
    Encoding := Cfg.Encoding;
    { start again: take all old handlers away }
    if Cfg.Force then
    begin
      HList := Copy(FRoot.Handlers);
      for I := 0 to High(HList) do
      begin
        FRoot.RemoveHandler(HList[I]);
        HList[I].Close;
      end;
    end;
    { only the first call counts }
    if Length(FRoot.Handlers) <> 0 then
      Exit;
    HList := nil;
    { look for settings that exclude each other }
    if not Cfg.HasHandlers then
    begin
      if Cfg.HasStream and (Cfg.Filename <> '') then
        PyRaise('ValueError',
          '''stream'' and ''filename'' should not be specified together');
    end
    else if Cfg.HasStream or (Cfg.Filename <> '') then
      PyRaise('ValueError', '''stream'' or ''filename'' should not be ' +
        'specified together with ''handlers''');
    if not Cfg.HasHandlers then
    begin
      Mode := Cfg.FileMode;
      if Mode = '' then
        Mode := 'a';
      if Cfg.Filename <> '' then
      begin
        { a binary file has no encoding, so no rule for errors }
        if Pos('b', Mode) > 0 then
          Errors := ''
        else if Encoding = '' then
          Encoding := 'utf-8';
        H := TLogFileHandler.CreateFile(Cfg.Filename, Mode, Encoding, False,
          Errors);
      end
      else if Cfg.HasStream and (Cfg.Stream <> nil) then
        H := TLogStreamHandler.CreateStream(Cfg.Stream)
      else
        H := TLogStreamHandler.Create(LOG_NOTSET);
      { made here, so it is freed at the end }
      AddObj(FOwned, H);
      SetLength(HList, 1);
      HList[0] := H;
    end
    else
      HList := Copy(Cfg.Handlers);
    Style := Cfg.Style;
    if Style = #0 then
      Style := '%';
    if StyleClassOf(Style) = nil then
      PyRaise('ValueError', 'Style must be one of: %,{,$');
    if Cfg.HasFormat then
      Fs := Cfg.FormatStr
    else
      Fs := StyleBasicFormat(Style);
    Fmt := TLogFormatter.Create(Fs, Cfg.DateFmt, Style);
    AddObj(FOwned, Fmt);
    for I := 0 to High(HList) do
    begin
      { a formatter of its own stays }
      if HList[I].Formatter = nil then
        HList[I].SetFormatter(Fmt);
      FRoot.AddHandler(HList[I]);
    end;
    { the level can come as a name or as a number }
    if Cfg.HasLevel then
    begin
      if Cfg.LevelName <> '' then
        FRoot.SetLevel(Cfg.LevelName)
      else
        FRoot.SetLevel(Cfg.Level);
    end;
  finally
    ReleaseLock;
  end;
end;

procedure EnsureRootConfigured;
begin
  { the first message makes a simple setup }
  if Length(FRoot.Handlers) = 0 then
    LogBasicConfig;
end;

procedure LogCritical(const Msg: string; const Args: array of const);
begin
  EnsureRootConfigured;
  FRoot.Critical(Msg, Args);
end;

procedure LogCritical(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  EnsureRootConfigured;
  FRoot.Critical(Msg, Args, Kw);
end;

procedure LogFatal(const Msg: string; const Args: array of const);
begin
  LogCritical(Msg, Args);
end;

procedure LogError(const Msg: string; const Args: array of const);
begin
  EnsureRootConfigured;
  FRoot.Error(Msg, Args);
end;

procedure LogError(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  EnsureRootConfigured;
  FRoot.Error(Msg, Args, Kw);
end;

procedure LogException(const Msg: string; const Args: array of const);
begin
  LogError(Msg, Args, ExcDefault(LogKw));
end;

procedure LogException(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  LogError(Msg, Args, ExcDefault(Kw));
end;

procedure LogWarning(const Msg: string; const Args: array of const);
begin
  EnsureRootConfigured;
  FRoot.Warning(Msg, Args);
end;

procedure LogWarning(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  EnsureRootConfigured;
  FRoot.Warning(Msg, Args, Kw);
end;

procedure LogWarn(const Msg: string; const Args: array of const);
begin
  LogWarning(Msg, Args);
end;

procedure LogInfo(const Msg: string; const Args: array of const);
begin
  EnsureRootConfigured;
  FRoot.Info(Msg, Args);
end;

procedure LogInfo(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  EnsureRootConfigured;
  FRoot.Info(Msg, Args, Kw);
end;

procedure LogDebug(const Msg: string; const Args: array of const);
begin
  EnsureRootConfigured;
  FRoot.Debug(Msg, Args);
end;

procedure LogDebug(const Msg: string; const Args: array of const;
  const Kw: TLogKw);
begin
  EnsureRootConfigured;
  FRoot.Debug(Msg, Args, Kw);
end;

procedure LogLog(ALevel: Integer; const Msg: string;
  const Args: array of const);
begin
  EnsureRootConfigured;
  FRoot.Log(ALevel, Msg, Args);
end;

procedure LogLog(ALevel: Integer; const Msg: string;
  const Args: array of const; const Kw: TLogKw);
begin
  EnsureRootConfigured;
  FRoot.Log(ALevel, Msg, Args, Kw);
end;

procedure LogDisable(ALevel: Integer);
begin
  FRoot.Manager.Disable := ALevel;
  { the kept answers may be wrong now }
  FRoot.Manager.ClearCache;
end;

procedure LogDisable(const LevelName: string);
begin
  FRoot.Manager.Disable := LogCheckLevel(LevelName);
  FRoot.Manager.ClearCache;
end;

procedure LogShutdown;
var
  L: array of TLogHandler;
  I: Integer;
  H: TLogHandler;
begin
  { a copy, as closing changes the list }
  L := Copy(FHandlerList);
  { the last one made is closed first }
  for I := High(L) downto 0 do
  begin
    H := L[I];
    try
      H.Acquire;
      try
        if H.FlushOnClose then
          H.Flush;
        H.Close;
      finally
        H.Release;
      end;
    except
      { the stream may be gone already, which is no harm at the end }
      on E: Exception do
        if (LogPyTypeOf(E) <> 'OSError') and (LogPyTypeOf(E) <> 'ValueError') and
          LogRaiseExceptions then
          raise;
    end;
  end;
end;

{ ---- captureWarnings ---- }

type
  TWarningsSink = class
  public
    procedure Show(const Rec: TWarningRecord);
  end;

{ _showwarning with file=None }
procedure TWarningsSink.Show(const Rec: TWarningRecord);
var
  S: string;
  L: TLogLogger;
  NH: TLogNullHandler;
begin
  S := DefaultWarnings.FormatWarningText(Rec);
  L := LogGetLogger('py.warnings');
  { so that the last resort is not used for warnings }
  if Length(L.Handlers) = 0 then
  begin
    NH := TLogNullHandler.Create(LOG_NOTSET);
    AddObj(FOwned, NH);
    L.AddHandler(NH);
  end;
  L.Warning(S, []);
end;

procedure LogCaptureWarnings(Capture: Boolean);
begin
  if Capture then
  begin
    if not FWarningsCaptured then
    begin
      if FWarningsSink = nil then
        { made once and kept, as the pointer stays in use }
        FWarningsSink := TWarningsSink.Create;
      DefaultWarnings.OnShowWarning := @TWarningsSink(FWarningsSink).Show;
      FWarningsCaptured := True;
    end;
  end
  else if FWarningsCaptured then
  begin
    { back to the normal way }
    DefaultWarnings.OnShowWarning := nil;
    FWarningsCaptured := False;
  end;
end;

{ ---- module state ---- }

procedure CreateModuleState;
begin
  InitLevelMaps;
  FLoggerClass := TLogLogger;
  FRecordFactory := nil;
  FRoot := TLogRootLogger.CreateRoot(LOG_WARNING);
  FManager := TLogManager.Create(FRoot);
  FRoot.Manager := FManager;
end;

procedure FreeModuleState;
begin
  FreeAndNil(FManager);
  FreeAndNil(FRoot);
end;

{ used before a new configuration is read }
procedure LogClearExistingHandlers;
var
  L: array of TLogHandler;
  I: Integer;
  H: TLogHandler;
begin
  AcquireLock;
  try
    FHandlerNames := nil;
    FHandlerObjs := nil;
    L := Copy(FHandlerList);
  finally
    ReleaseLock;
  end;
  { shutdown(handlerList) }
  { the last one made is closed first }
  for I := High(L) downto 0 do
  begin
    H := L[I];
    try
      H.Acquire;
      try
        if H.FlushOnClose then
          H.Flush;
        H.Close;
      finally
        H.Release;
      end;
    except
      on E: Exception do
        if (LogPyTypeOf(E) <> 'OSError') and (LogPyTypeOf(E) <> 'ValueError') and
          LogRaiseExceptions then
          raise;
    end;
  end;
  AcquireLock;
  try
    FHandlerList := nil;
  finally
    ReleaseLock;
  end;
end;

procedure LogOwn(O: TObject);
begin
  AcquireLock;
  try
    AddObj(FOwned, O);
  finally
    ReleaseLock;
  end;
end;

function LogPyClassName(Obj: TObject): string;
begin
  Result := PyClassNameOf(Obj);
end;

procedure LogResetForTests;
begin
  { back to the state of the start }
  if FWarningsCaptured then
    LogCaptureWarnings(False);
  FreeModuleState;
  CreateModuleState;
  LogLastResort := FDefaultLastResort;
  LogRaiseExceptions := True;
  LogThreads := True;
  LogMultiprocessing := True;
  LogProcesses := True;
  LogAsyncioTasks := True;
  LogStderr := nil;
  LogTimeHook := nil;
  LogFindCallerHook := nil;
end;

procedure FreeOwned;
var
  I: Integer;
begin
  { handlers first, as they may still use a formatter }
  for I := High(FOwned) downto 0 do
    if FOwned[I] is TLogHandler then
      FreeAndNil(FOwned[I]);
  for I := High(FOwned) downto 0 do
    FOwned[I].Free;
  FOwned := nil;
end;

procedure LogFreeOwnedForTests;
begin
  AcquireLock;
  try
    FreeOwned;
  finally
    ReleaseLock;
  end;
end;

initialization
  InitCriticalSection(FLock);
  { the times of all records count from here }
  FStartTime := SystemTime;
  CreateModuleState;
  FDefaultFormatter := TLogFormatter.Create;
  FDefaultLastResort := TLogStderrHandler.Create(LOG_WARNING);
  LogLastResort := FDefaultLastResort;

finalization
  { an error must not stop the end of the program }
  try
    LogShutdown;
  except
  end;
  if FWarningsCaptured then
    LogCaptureWarnings(False);
  FreeAndNil(FWarningsSink);
  FreeModuleState;
  FreeOwned;
  FreeAndNil(FDefaultLastResort);
  FreeAndNil(FDefaultFormatter);
  FreeAndNil(FPercentValidation);
  FreeAndNil(FStrFmtSpec);
  FreeAndNil(FStrFieldSpec);
  DoneCriticalSection(FLock);

end.
