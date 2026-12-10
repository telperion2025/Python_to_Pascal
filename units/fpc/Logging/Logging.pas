unit Logging;

{ Logging - Free Pascal port of Python's logging module (core subset).

  Translated from CPython Lib/logging/__init__.py (3.12 branch, SHA
  40533a4) and MemoryHandler from Lib/logging/handlers.py. Scope:
  levels and level-name maps, LogRecord + makeRecord/getMessage,
  Logger hierarchy with dotted-name manager, propagation and
  effective-level resolution, Filter (name-prefix) semantics,
  Formatter with '%', brace and '$' styles and %-spec formatting,
  Handler/StreamHandler/FileHandler/NullHandler/MemoryHandler,
  basicConfig, root-logger delegation functions, disable(),
  shutdown(), lastResort, and the named-handler registry.

  FPC adaptations (documented in NOTICE):
    - Loggers/handlers/formatters are classes; LogRecords are mutable
      records passed by var through handle chains (CPython mutates a
      shared LogRecord object the same way). Logger/handle results
      are Boolean instead of record-or-False.
    - Filters are name-prefix records (TLogFilterRec); callable
      filters and record-replacing filters are not modelled.
    - findCaller has no Pascal equivalent: records created by logger
      calls have Pathname '', Lineno 0, FuncName None unless made via
      LogMakeRecord with explicit call-site values.
    - Exception info is pre-formatted text (ExcText) supplied via
      LogException overloads (class name + message); no traceback or
      stack_info generation.
    - Formatter asctime uses the local zone (TZ environment key or
      /etc/localtime via the ZoneInfo unit, falling back to UTC;
      POSIX TZ rule strings are not interpreted); thread/process/
      processName come from host backends (MainThread/MainProcess in
      the main thread).
    - %-formatting of log args is a typed subset ('%s %d %f %r %x %c'
      with flags/width/precision); brace style supports common specs
      (align/fill/sign/zero/width/grouping/precision/type) with
      nested-width fields by name. The percent engine is local rather
      than FormatX.FormatPercent: Logging needs mapping-mode record
      fields and exact half-even float rounding (BigNum rational
      arithmetic), where FormatX is sequential typed-arg formatting
      with Double-based rounding.
    - No locks (single-threaded assumption); no dictConfig/fileConfig,
      LoggerAdapter, QueueHandler, socket/HTTP handlers, or
      captureWarnings (documented gaps). TLogCaptureHandler is an
      FPC convenience addition (captured lines), not CPython API.
    - basicConfig takes a TLogBasicConfig record instead of kwargs. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ELoggingError = class(EArgumentException);

  TLogFilterRec = record
    Name: string;  { '' allows all (CPython Filter) }
  end;

  TLogRecord = record
    Name: string;
    Msg: string;
    Args: TStringArray;
    LevelName: string;
    LevelNo: Integer;
    Pathname: string;
    Filename: string;
    ModuleName: string;
    Lineno: Integer;
    FuncName: string;
    FuncNameIsNone: Boolean;
    Created: Double;        { seconds since epoch (time.time()) }
    Msecs: Double;
    RelativeCreated: Double;
    ThreadId: Int64;
    ThreadName: string;
    ProcessId: Int64;
    ProcessName: string;
    ProcessNameIsNone: Boolean;
    TaskNameIsNone: Boolean;
    Message: string;        { set by Formatter.format }
    Asctime: string;        { set by Formatter.format when used }
    ExcText: string;
    ExcTextIsNone: Boolean;
    StackInfo: string;
    StackInfoIsNone: Boolean;
  end;

  TLogHandler = class;  { forward }
  TLogFormatter = class;

  TLogLogger = class
  private
    FHandlers: array of TLogHandler;
    FFilters: array of TLogFilterRec;
    procedure LogInternal(Level: Integer; const Msg: string;
      const Args: array of string; const ExcText: string;
      HasExc: Boolean);
  public
    Name: string;
    Level: Integer;
    Parent: TLogLogger;
    Propagate: Boolean;
    Disabled: Boolean;
    constructor Create(const AName: string; ALevel: Integer = 0);
    procedure SetLevel(ALevel: Integer); overload;
    procedure SetLevel(const LevelName: string); overload;
    function GetEffectiveLevel: Integer;
    function IsEnabledFor(ALevel: Integer): Boolean;
    procedure AddHandler(H: TLogHandler);
    procedure RemoveHandler(H: TLogHandler);
    function HasHandlers: Boolean;
    procedure AddFilter(const F: TLogFilterRec);
    procedure RemoveFilter(const F: TLogFilterRec);
    function GetChild(const Suffix: string): TLogLogger;
    function GetChildren: TStringArray;
    procedure Handle(var Rec: TLogRecord);
    procedure CallHandlers(var Rec: TLogRecord);
    procedure Log(ALevel: Integer; const Msg: string); overload;
    procedure Log(ALevel: Integer; const Msg: string;
      const Args: array of string); overload;
    procedure LogException(const Msg: string; E: Exception); overload;
    procedure LogException(const Msg: string;
      const Args: array of string; E: Exception); overload;
    procedure Debug(const Msg: string); overload;
    procedure Debug(const Msg: string; const Args: array of string); overload;
    procedure Info(const Msg: string); overload;
    procedure Info(const Msg: string; const Args: array of string); overload;
    procedure Warning(const Msg: string); overload;
    procedure Warning(const Msg: string; const Args: array of string); overload;
    procedure Error(const Msg: string); overload;
    procedure Error(const Msg: string; const Args: array of string); overload;
    procedure Critical(const Msg: string); overload;
    procedure Critical(const Msg: string; const Args: array of string); overload;
  end;

  TLogHandler = class
  private
    FFilters: array of TLogFilterRec;
    FName: string;
  public
    Level: Integer;
    FormatterObj: TLogFormatter;
    Closed: Boolean;
    constructor Create(ALevel: Integer = 0); virtual;
    procedure SetLevel(ALevel: Integer); overload;
    procedure SetLevel(const LevelName: string); overload;
    procedure SetFormatter(F: TLogFormatter);
    function GetName: string;
    procedure SetName(const AName: string);
    procedure AddFilter(const F: TLogFilterRec);
    procedure RemoveFilter(const F: TLogFilterRec);
    function FormatRecord(var Rec: TLogRecord): string; virtual;
    procedure Emit(var Rec: TLogRecord); virtual;
    function Handle(var Rec: TLogRecord): Boolean; virtual;
    procedure Flush; virtual;
    procedure CloseHandle; virtual;
    destructor Destroy; override;
  end;

  TLogStreamHandler = class(TLogHandler)
  public
    Stream: TStream;  { nil = Pascal ErrOutput text }
    Terminator: string;
    constructor Create(AStream: TStream); overload; virtual;
    constructor Create; overload; virtual;
    procedure Emit(var Rec: TLogRecord); override;
    procedure Flush; override;
  end;

  TLogFileHandler = class(TLogStreamHandler)
  private
    FStream: TFileStream;
    procedure OpenStream;
  public
    BaseFilename: string;
    Mode: string;
    DelayOpen: Boolean;
    constructor Create(const Filename: string; const AMode: string = 'a';
      ADelay: Boolean = False); reintroduce;
    procedure Emit(var Rec: TLogRecord); override;
    procedure CloseHandle; override;
  end;

  TLogNullHandler = class(TLogHandler)
  public
    function Handle(var Rec: TLogRecord): Boolean; override;
    procedure Emit(var Rec: TLogRecord); override;
  end;

  TLogMemoryHandler = class(TLogHandler)
  private
    FBuffer: array of TLogRecord;
  public
    Capacity: Integer;
    FlushLevel: Integer;
    Target: TLogHandler;
    FlushOnClose: Boolean;
    constructor Create(ACapacity: Integer; AFlushLevel: Integer = 40;
      ATarget: TLogHandler = nil; AFlushOnClose: Boolean = True); reintroduce;
    function ShouldFlush(const Rec: TLogRecord): Boolean;
    procedure SetTarget(H: TLogHandler);
    procedure Emit(var Rec: TLogRecord); override;
    procedure Flush; override;
    procedure CloseHandle; override;
    function BufferedCount: Integer;
  end;

  { FPC convenience addition (not CPython API): captures formatted
    lines in memory, e.g. for tests and embedding. }
  TLogCaptureHandler = class(TLogHandler)
  public
    Lines: TStringArray;
    procedure Clear;
    procedure Emit(var Rec: TLogRecord); override;
  end;

  TLogFormatter = class
  private
    FDefaultsNames: TStringArray;
    FDefaultsValues: TStringArray;
    procedure InitFormatter(const AFmt, ADateFmt: string; AStyle: Char;
      Validate: Boolean);
  public
    Fmt: string;
    DateFmt: string;
    Style: Char;  { percent, brace or template style }
    constructor Create; overload;
    constructor Create(const AFmt, ADateFmt: string; AStyle: Char); overload;
    constructor Create(const AFmt, ADateFmt: string; AStyle: Char;
      Validate: Boolean); overload;
    procedure SetDefaults(const Names, Values: array of string);
    function UsesTime: Boolean;
    function FormatTime(const Rec: TLogRecord; const ADateFmt: string): string;
    function FormatRecord(var Rec: TLogRecord): string;
  end;

  TLogBasicConfig = record
    Filename: string;     { '' = none }
    FileMode: string;     { '' = 'a' }
    FormatStr: string;    { '' = style default }
    DateFmt: string;
    Style: Char;          { #0 = '%' }
    Level: Integer;
    HasLevel: Boolean;
    Stream: TStream;
    HasStream: Boolean;
    Handlers: array of TLogHandler;
    Force: Boolean;
  end;

const
  LOG_CRITICAL = 50;
  LOG_FATAL = 50;
  LOG_ERROR = 40;
  LOG_WARNING = 30;
  LOG_WARN = 30;
  LOG_INFO = 20;
  LOG_DEBUG = 10;
  LOG_NOTSET = 0;

  LOG_BASIC_FORMAT = '%(levelname)s:%(name)s:%(message)s';

var
  LogRaiseExceptions: Boolean = True;

function LogCheckLevel(ALevel: Integer): Integer; overload;
function LogCheckLevel(const LevelName: string): Integer; overload;
function LogGetLevelName(ALevel: Integer): string; overload;
function LogGetLevelName(const LevelName: string): Integer; overload;
procedure LogAddLevelName(ALevel: Integer; const LevelName: string);
procedure LogGetLevelNamesMapping(out Names: TStringArray;
  out Levels: TIntArray);

function LogRecordMessage(const Rec: TLogRecord): string;
function LogRecordRepr(const Rec: TLogRecord): string;
function LogMakeRecord(const AName: string; ALevel: Integer;
  const Pathname: string; Lineno: Integer; const Msg: string;
  const Args: array of string; const FuncName: string): TLogRecord;
function LogMakeRecord(const AName: string; ALevel: Integer;
  const Msg: string): TLogRecord; overload;

function LogFilterPass(const F: TLogFilterRec;
  const Rec: TLogRecord): Boolean;
function LogDefaultFormatter: TLogFormatter;
function LogNewFormatter(const AFmt, ADateFmt: string; AStyle: Char;
  Validate: Boolean): TLogFormatter;

function LogGetLogger(const AName: string): TLogLogger; overload;
function LogGetLogger: TLogLogger; overload;
function LogRootLogger: TLogLogger;
function LogGetHandlerByName(const AName: string): TLogHandler;
function LogGetHandlerNames: TStringArray;
function LogLastResort: TLogHandler;
procedure LogSetLastResort(H: TLogHandler);
procedure LogDisable(ALevel: Integer); overload;
procedure LogDisable(const LevelName: string); overload;
procedure LogShutdown;

function LogBasicConfigDefault: TLogBasicConfig;
function LogBasicConfig(const Cfg: TLogBasicConfig): Boolean;

procedure LogRootDebug(const Msg: string); overload;
procedure LogRootDebug(const Msg: string; const Args: array of string); overload;
procedure LogRootInfo(const Msg: string); overload;
procedure LogRootInfo(const Msg: string; const Args: array of string); overload;
procedure LogRootWarning(const Msg: string); overload;
procedure LogRootWarning(const Msg: string; const Args: array of string); overload;
procedure LogRootError(const Msg: string); overload;
procedure LogRootError(const Msg: string; const Args: array of string); overload;
procedure LogRootCritical(const Msg: string); overload;
procedure LogRootCritical(const Msg: string; const Args: array of string); overload;
procedure LogRootLog(ALevel: Integer; const Msg: string); overload;
procedure LogRootLog(ALevel: Integer; const Msg: string;
  const Args: array of string); overload;

implementation

uses
  DateUtils, Json, ZoneInfo, DateTimeX, BigNum;

{ ---- globals ---- }

var
  FLevelToNameLevels: array of Integer;
  FLevelToNameNames: TStringArray;
  FNameToLevelNames: TStringArray;
  FNameToLevelLevels: array of Integer;
  FLevelMapsReady: Boolean;

  FStartEpoch: Double;
  FManagerReady: Boolean;
  FRoot: TLogLogger;
  FLoggerNames: TStringArray;
  FLoggerObjs: array of TLogLogger;
  FDisableLevel: Integer = 0;

  FAllHandlers: array of TLogHandler;
  FHandlerRegNames: TStringArray;
  FHandlerRegObjs: array of TLogHandler;

  FDefaultFormatter: TLogFormatter;
  FLastResortHandler: TLogHandler;

  FLocalZone: TZoneInfo;
  FLocalZoneLoaded: Boolean = False;
  FLocalZoneTried: Boolean = False;
  FLocalZoneTZ: string = '';

procedure EnsureLevelMaps;
  procedure AddPair(L: Integer; const N: string);
  begin
    SetLength(FLevelToNameLevels, Length(FLevelToNameLevels) + 1);
    FLevelToNameLevels[High(FLevelToNameLevels)] := L;
    SetLength(FLevelToNameNames, Length(FLevelToNameNames) + 1);
    FLevelToNameNames[High(FLevelToNameNames)] := N;
    SetLength(FNameToLevelNames, Length(FNameToLevelNames) + 1);
    FNameToLevelNames[High(FNameToLevelNames)] := N;
    SetLength(FNameToLevelLevels, Length(FNameToLevelLevels) + 1);
    FNameToLevelLevels[High(FNameToLevelLevels)] := L;
  end;
begin
  if FLevelMapsReady then
    Exit;
  FLevelMapsReady := True;
  AddPair(LOG_CRITICAL, 'CRITICAL');
  AddPair(LOG_ERROR, 'ERROR');
  AddPair(LOG_WARNING, 'WARNING');
  AddPair(LOG_INFO, 'INFO');
  AddPair(LOG_DEBUG, 'DEBUG');
  AddPair(LOG_NOTSET, 'NOTSET');
  { aliases only in name->level direction }
  SetLength(FNameToLevelNames, Length(FNameToLevelNames) + 2);
  FNameToLevelNames[High(FNameToLevelNames) - 1] := 'FATAL';
  FNameToLevelNames[High(FNameToLevelNames)] := 'WARN';
  SetLength(FNameToLevelLevels, Length(FNameToLevelLevels) + 2);
  FNameToLevelLevels[High(FNameToLevelLevels) - 1] := LOG_CRITICAL;
  FNameToLevelLevels[High(FNameToLevelLevels)] := LOG_WARNING;
end;

function NowEpochSeconds: Double;
begin
  Result := (Now - 25569.0) * 86400.0;
end;

{$IFDEF UNIX}
function c_getpid: LongInt; cdecl; external 'c' name 'getpid';
{$ENDIF}

function CurrentProcessId: Int64;
{$IFDEF UNIX}
begin
  Result := c_getpid;
end;
{$ELSE}
begin
  Result := 0;
end;
{$ENDIF}

procedure EnsureManager; forward;

{ ---- levels ---- }

function LogCheckLevel(ALevel: Integer): Integer;
begin
  Result := ALevel;
end;

function LogCheckLevel(const LevelName: string): Integer;
var
  I: Integer;
begin
  EnsureLevelMaps;
  for I := 0 to High(FNameToLevelNames) do
    if FNameToLevelNames[I] = LevelName then
    begin
      Result := FNameToLevelLevels[I];
      Exit;
    end;
  raise ELoggingError.CreateFmt('Unknown level: ''%s''', [LevelName]);
end;

function LogGetLevelName(ALevel: Integer): string;
var
  I: Integer;
begin
  EnsureLevelMaps;
  for I := 0 to High(FLevelToNameLevels) do
    if FLevelToNameLevels[I] = ALevel then
    begin
      Result := FLevelToNameNames[I];
      Exit;
    end;
  Result := 'Level ' + IntToStr(ALevel);
end;

function LogGetLevelName(const LevelName: string): Integer;
begin
  Result := LogCheckLevel(LevelName);
end;

procedure LogAddLevelName(ALevel: Integer; const LevelName: string);
var
  I: Integer;
  FoundL, FoundN: Boolean;
begin
  EnsureLevelMaps;
  FoundL := False;
  FoundN := False;
  for I := 0 to High(FLevelToNameLevels) do
    if FLevelToNameLevels[I] = ALevel then
    begin
      FLevelToNameNames[I] := LevelName;
      FoundL := True;
    end;
  for I := 0 to High(FNameToLevelNames) do
    if FNameToLevelNames[I] = LevelName then
    begin
      FNameToLevelLevels[I] := ALevel;
      FoundN := True;
    end;
  if not FoundL then
  begin
    SetLength(FLevelToNameLevels, Length(FLevelToNameLevels) + 1);
    FLevelToNameLevels[High(FLevelToNameLevels)] := ALevel;
    SetLength(FLevelToNameNames, Length(FLevelToNameNames) + 1);
    FLevelToNameNames[High(FLevelToNameNames)] := LevelName;
  end;
  if not FoundN then
  begin
    SetLength(FNameToLevelNames, Length(FNameToLevelNames) + 1);
    FNameToLevelNames[High(FNameToLevelNames)] := LevelName;
    SetLength(FNameToLevelLevels, Length(FNameToLevelLevels) + 1);
    FNameToLevelLevels[High(FNameToLevelLevels)] := ALevel;
  end;
end;

procedure LogGetLevelNamesMapping(out Names: TStringArray;
  out Levels: TIntArray);
var
  I: Integer;
begin
  EnsureLevelMaps;
  Names := nil;
  SetLength(Names, Length(FNameToLevelNames));
  for I := 0 to High(FNameToLevelNames) do
    Names[I] := FNameToLevelNames[I];
  SetLength(Levels, Length(FNameToLevelLevels));
  for I := 0 to High(FNameToLevelLevels) do
    Levels[I] := FNameToLevelLevels[I];
end;

{ ---- percent-formatting engine ---- }

type
  TPvKind = (pvNone, pvInt, pvFloat, pvStr);
  TPvValue = record
    Kind: TPvKind;
    I: Int64;
    F: Double;
    S: string;
  end;

function MakePvNone: TPvValue;
begin
  Result.Kind := pvNone;
  Result.I := 0;
  Result.F := 0;
  Result.S := '';
end;

function MakePvInt(V: Int64): TPvValue;
begin
  Result.Kind := pvInt;
  Result.I := V;
  Result.F := 0;
  Result.S := '';
end;

function MakePvFloat(V: Double): TPvValue;
begin
  Result.Kind := pvFloat;
  Result.I := 0;
  Result.F := V;
  Result.S := '';
end;

function MakePvStr(const V: string): TPvValue;
begin
  Result.Kind := pvStr;
  Result.I := 0;
  Result.F := 0;
  Result.S := V;
end;

function PythonReprStr(const S: string): string;
var
  I: Integer;
  Quote: Char;
  HasSingle, HasDouble: Boolean;
  C: Byte;
begin
  HasSingle := False;
  HasDouble := False;
  for I := 1 to Length(S) do
    if S[I] = '''' then
      HasSingle := True
    else if S[I] = '"' then
      HasDouble := True;
  if HasSingle and not HasDouble then
    Quote := '"'
  else
    Quote := '''';
  Result := Quote;
  for I := 1 to Length(S) do
  begin
    C := Byte(Ord(S[I]));
    if S[I] = Quote then
      Result := Result + '\' + Quote
    else if S[I] = '\' then
      Result := Result + '\\'
    else if S[I] = #10 then
      Result := Result + '\n'
    else if S[I] = #13 then
      Result := Result + '\r'
    else if S[I] = #9 then
      Result := Result + '\t'
    else if (C < $20) or (C = $7F) then
      Result := Result + Format('\x%.2x', [C])
    else
      Result := Result + S[I];
  end;
  Result := Result + Quote;
end;

function AsciiReprStr(const S: string): string;
var
  I: Integer;
  C: Byte;
begin
  Result := PythonReprStr(S);
  { escape non-ASCII bytes as \xNN (approximation over bytes) }
  for I := Length(Result) downto 1 do
  begin
    C := Byte(Ord(Result[I]));
    if C >= $80 then
      Result := Copy(Result, 1, I - 1) + Format('\x%.2x', [C]) +
        Copy(Result, I + 1, Length(Result));
  end;
end;

function FlagHas(const Flags: string; C: AnsiChar): Boolean;
begin
  Result := Pos(C, Flags) > 0;
end;

function PvToFloat(const PV: TPvValue): Double;
begin
  case PV.Kind of
    pvInt: Result := Double(PV.I);
    pvFloat: Result := PV.F;
    pvStr:
      begin
        try
          Result := StrToFloat(Trim(PV.S), InvariantFloatSettings);
        except
          on E: Exception do
            raise ELoggingError.Create(
              'must be real number, not str');
        end;
      end;
  else
    raise ELoggingError.Create('%f format: a number is required, not NoneType');
  end;
end;

function PvToInt(const PV: TPvValue): Int64;
begin
  case PV.Kind of
    pvInt: Result := PV.I;
    pvFloat: Result := Trunc(PV.F);
    pvStr:
      begin
        try
          Result := StrToInt64(Trim(PV.S));
        except
          on E: Exception do
            raise ELoggingError.Create(
              '%d format: a number is required, not str');
        end;
      end;
  else
    raise ELoggingError.Create('%d format: a number is required, not NoneType');
  end;
end;

function PvStringify(const PV: TPvValue): string;
begin
  case PV.Kind of
    pvNone: Result := 'None';
    pvInt: Result := IntToStr(PV.I);
    pvFloat: Result := PythonFloatRepr(PV.F);
    pvStr: Result := PV.S;
  else
    Result := '';
  end;
end;

function PvRepr(const PV: TPvValue): string;
begin
  case PV.Kind of
    pvNone: Result := 'None';
    pvInt: Result := IntToStr(PV.I);
    pvFloat: Result := PythonFloatRepr(PV.F);
    pvStr: Result := PythonReprStr(PV.S);
  else
    Result := '';
  end;
end;

procedure DoubleDecompose(F: Double; out Neg: Boolean;
  out Mant: UInt64; out Exp2: Integer);
var
  Bits: Int64;
  ExpField: Integer;
begin
  Move(F, Bits, SizeOf(Bits));
  Neg := Bits < 0;
  ExpField := Integer((UInt64(Bits) shr 52) and $7FF);
  if ExpField = 0 then
  begin
    Mant := UInt64(Bits and $FFFFFFFFFFFFF);
    Exp2 := -1074;
  end
  else
  begin
    Mant := UInt64($10000000000000) or UInt64(Bits and $FFFFFFFFFFFFF);
    Exp2 := ExpField - 1023 - 52;
  end;
end;

{ round(|F| * 10^Scale10) with round-half-even on the exact binary
  value (Python float formatting semantics), returned as digits. }
function RoundScaledAbs(F: Double; Scale10: Integer): string;
var
  Neg: Boolean;
  Mant: UInt64;
  E2, E: Integer;
  Num, Den, Q, R, TwoR, Q2, R2: TBigNum;
  Cmp: Integer;
begin
  DoubleDecompose(F, Neg, Mant, E2);
  Num := BigFromUInt64(Mant);
  Den := BigFromInt64(1);
  if Scale10 >= 0 then
    Num := BigMul(Num, BigPow(BigFromInt64(5), UInt64(Scale10)))
  else
    Den := BigMul(Den, BigPow(BigFromInt64(5), UInt64(-Scale10)));
  E := E2 + Scale10;
  if E >= 0 then
    Num := BigShl(Num, UInt32(E))
  else
    Den := BigShl(Den, UInt32(-E));
  BigFloorDivMod(Num, Den, Q, R);
  TwoR := BigAdd(R, R);
  Cmp := BigCompare(TwoR, Den);
  if Cmp > 0 then
    Q := BigAdd(Q, BigFromInt64(1))
  else if Cmp = 0 then
  begin
    { tie: round to even }
    BigFloorDivMod(Q, BigFromInt64(2), Q2, R2);
    if not BigIsZero(R2) then
      Q := BigAdd(Q, BigFromInt64(1));
  end;
  Result := BigToString(Q);
end;

{ -1/0/1 comparing |F| with 10^Exp10, exact }
function CompareAbsToPow10(F: Double; Exp10: Integer): Integer;
var
  Neg: Boolean;
  Mant: UInt64;
  E2: Integer;
  NumV, DenV, NumP, DenP, Left, Right: TBigNum;
begin
  DoubleDecompose(F, Neg, Mant, E2);
  NumV := BigFromUInt64(Mant);
  DenV := BigFromInt64(1);
  if E2 >= 0 then
    NumV := BigShl(NumV, UInt32(E2))
  else
    DenV := BigShl(DenV, UInt32(-E2));
  NumP := BigFromInt64(1);
  DenP := BigFromInt64(1);
  if Exp10 >= 0 then
  begin
    NumP := BigMul(NumP, BigPow(BigFromInt64(5), UInt64(Exp10)));
    NumP := BigShl(NumP, UInt32(Exp10));
  end
  else
  begin
    DenP := BigMul(DenP, BigPow(BigFromInt64(5), UInt64(-Exp10)));
    DenP := BigShl(DenP, UInt32(-Exp10));
  end;
  Left := BigMul(NumV, DenP);
  Right := BigMul(NumP, DenV);
  Result := BigCompare(Left, Right);
end;

function SignBitOf(F: Double): Boolean;
var
  Bits: Int64;
begin
  Move(F, Bits, SizeOf(Bits));
  Result := Bits < 0;
end;

function FmtFixedCore(F: Double; Prec: Integer; Alt: Boolean): string;
var
  Digits, IntPart, FracPart: string;
  Neg: Boolean;
  PadZeros: Integer;
begin
  Neg := SignBitOf(F);
  Digits := RoundScaledAbs(F, Prec);
  if Prec > 0 then
  begin
    if Length(Digits) > Prec then
    begin
      IntPart := Copy(Digits, 1, Length(Digits) - Prec);
      FracPart := Copy(Digits, Length(Digits) - Prec + 1, Prec);
    end
    else
    begin
      IntPart := '0';
      PadZeros := Prec + 1 - Length(Digits);
      FracPart := StringOfChar('0', PadZeros) + Digits;
      if Length(FracPart) > Prec then
        FracPart := Copy(FracPart, Length(FracPart) - Prec + 1, Prec);
    end;
    Result := IntPart + '.' + FracPart;
  end
  else
  begin
    Result := Digits;
    if Alt then
      Result := Result + '.';
  end;
  if Neg then
    Result := '-' + Result;
end;

function ExpSuffix(Exp: Integer): string;
var
  EStr: string;
begin
  EStr := IntToStr(Abs(Exp));
  if Length(EStr) < 2 then
    EStr := '0' + EStr;
  if Exp < 0 then
    Result := '-' + EStr
  else
    Result := '+' + EStr;
end;

{ Normalized significant digits (length Prec, first digit nonzero
  unless F is zero) and decimal exponent for round-half-even. }
procedure SignificantDigits(F: Double; Prec: Integer;
  out Digits: string; out Exp10: Integer; out Neg: Boolean);
var
  A: Double;
begin
  Neg := SignBitOf(F);
  A := Abs(F);
  if A = 0 then
  begin
    Exp10 := 0;
    Digits := StringOfChar('0', Prec);
    Exit;
  end;
  Exp10 := 0;
  while CompareAbsToPow10(A, Exp10 + 1) >= 0 do
    Inc(Exp10);
  while CompareAbsToPow10(A, Exp10) < 0 do
    Dec(Exp10);
  Digits := RoundScaledAbs(A, Prec - 1 - Exp10);
  if Length(Digits) > Prec then
  begin
    { rounded up to a power of ten: 10.00.. -> 1.00.. with Exp+1 }
    Inc(Exp10);
    Digits := '1' + StringOfChar('0', Prec - 1);
  end
  else if Length(Digits) < Prec then
    Digits := Digits + StringOfChar('0', Prec - Length(Digits));
end;

function FmtExpCore(F: Double; Prec: Integer; Upper, Alt: Boolean): string;
var
  Digits: string;
  Exp10: Integer;
  Neg: Boolean;
  MantStr: string;
begin
  SignificantDigits(F, Prec + 1, Digits, Exp10, Neg);
  if Prec > 0 then
    MantStr := Copy(Digits, 1, 1) + '.' + Copy(Digits, 2, Prec)
  else
  begin
    MantStr := Copy(Digits, 1, 1);
    if Alt then
      MantStr := MantStr + '.';
  end;
  if Upper then
    Result := MantStr + 'E' + ExpSuffix(Exp10)
  else
    Result := MantStr + 'e' + ExpSuffix(Exp10);
  if Neg then
    Result := '-' + Result;
end;

procedure StripTrailingZeros(var S: string);
var
  I: Integer;
begin
  I := Length(S);
  while (I > 0) and (S[I] = '0') do
    Dec(I);
  S := Copy(S, 1, I);
end;

function FmtGCore(F: Double; Prec: Integer; Upper, Alt: Boolean): string;
var
  Digits, IntPart, FracPart, MantStr: string;
  Exp10, IntCount: Integer;
  Neg: Boolean;
begin
  if Prec <= 0 then
    Prec := 1;
  SignificantDigits(F, Prec, Digits, Exp10, Neg);
  if (Exp10 < -4) or (Exp10 >= Prec) then
  begin
    { exponential form }
    MantStr := Copy(Digits, 1, 1);
    FracPart := Copy(Digits, 2, Length(Digits));
    if not Alt then
      StripTrailingZeros(FracPart);
    if (FracPart <> '') or Alt then
      MantStr := MantStr + '.' + FracPart
    else if Alt then
      MantStr := MantStr + '.' + FracPart;
    if Prec = 1 then
    begin
      if Alt then
        MantStr := Copy(Digits, 1, 1) + '.';
    end;
    if Upper then
      Result := MantStr + 'E' + ExpSuffix(Exp10)
    else
      Result := MantStr + 'e' + ExpSuffix(Exp10);
  end
  else
  begin
    IntCount := Exp10 + 1;
    if IntCount >= Length(Digits) then
    begin
      IntPart := Digits + StringOfChar('0', IntCount - Length(Digits));
      FracPart := '';
    end
    else if IntCount > 0 then
    begin
      IntPart := Copy(Digits, 1, IntCount);
      FracPart := Copy(Digits, IntCount + 1, Length(Digits));
    end
    else
    begin
      IntPart := '0';
      FracPart := StringOfChar('0', -IntCount) + Digits;
    end;
    if not Alt then
      StripTrailingZeros(FracPart)
    else if FracPart = '' then
      FracPart := '';
    Result := IntPart;
    if FracPart <> '' then
      Result := Result + '.' + FracPart
    else if Alt then
      Result := Result + '.';
  end;
  if Neg then
    Result := '-' + Result;
end;

function PadPercent(const Core: string; Width: Integer;
  LeftJustify, ZeroPad: Boolean; IsNumeric: Boolean): string;
var
  PadLen: Integer;
  PrefixLen: Integer;
begin
  Result := Core;
  if Width <= Length(Core) then
    Exit;
  PadLen := Width - Length(Core);
  if LeftJustify then
    Result := Core + StringOfChar(' ', PadLen)
  else if ZeroPad and IsNumeric then
  begin
    PrefixLen := 0;
    if (Length(Core) > 0) and (Core[1] in ['+', '-', ' ']) then
      Inc(PrefixLen);
    if (Length(Core) > PrefixLen + 1) and (Core[PrefixLen + 1] = '0') and
      (Core[PrefixLen + 2] in ['x', 'X', 'o']) then
      Inc(PrefixLen, 2);
    Result := Copy(Core, 1, PrefixLen) + StringOfChar('0', PadLen) +
      Copy(Core, PrefixLen + 1, Length(Core));
  end
  else
    Result := StringOfChar(' ', PadLen) + Core;
end;

function PercentCore(const PV: TPvValue; Flags: string;
  Prec: Integer; HasPrec: Boolean; TypeCh: AnsiChar;
  out Core: string; out IsNumeric: Boolean): Boolean;
var
  V, Magn: Int64;
  F, PrecF: Double;
  S, Digits: string;
  Neg: Boolean;
  Idx: Integer;
begin
  Result := True;
  IsNumeric := False;
  Core := '';
  case TypeCh of
    's':
      begin
        S := PvStringify(PV);
        if HasPrec and (Prec >= 0) and (Length(S) > Prec) then
          S := Copy(S, 1, Prec);
        Core := S;
      end;
    'r':
      begin
        S := PvRepr(PV);
        if HasPrec and (Prec >= 0) and (Length(S) > Prec) then
          S := Copy(S, 1, Prec);
        Core := S;
      end;
    'a':
      begin
        if PV.Kind = pvStr then
          S := AsciiReprStr(PV.S)
        else
          S := PvRepr(PV);
        if HasPrec and (Prec >= 0) and (Length(S) > Prec) then
          S := Copy(S, 1, Prec);
        Core := S;
      end;
    'd', 'i', 'u', 'x', 'X', 'o':
      begin
        IsNumeric := True;
        V := PvToInt(PV);
        Neg := V < 0;
        if TypeCh in ['x', 'X', 'o'] then
        begin
          Magn := V;
          if Neg then
            Magn := -Magn;
          Digits := '';
          if Magn = 0 then
            Digits := '0';
          while Magn > 0 do
          begin
            Idx := Integer(Magn mod 16);
            if TypeCh = 'o' then
              Idx := Integer(Magn mod 8);
            if Idx < 10 then
              Digits := Chr(Ord('0') + Idx) + Digits
            else if TypeCh = 'X' then
              Digits := Chr(Ord('A') + Idx - 10) + Digits
            else
              Digits := Chr(Ord('a') + Idx - 10) + Digits;
            if TypeCh = 'o' then
              Magn := Magn div 8
            else
              Magn := Magn div 16;
          end;
          if HasPrec and (Prec > Length(Digits)) then
            Digits := StringOfChar('0', Prec - Length(Digits)) + Digits;
          if FlagHas(Flags, '#') then
            if TypeCh = 'x' then
              Digits := '0x' + Digits
            else if TypeCh = 'X' then
              Digits := '0X' + Digits
            else
              Digits := '0o' + Digits;
          Core := Digits;
        end
        else
        begin
          Digits := IntToStr(V);
          if Neg then
            Digits := Copy(Digits, 2, Length(Digits));
          if HasPrec and (Prec > Length(Digits)) then
            Digits := StringOfChar('0', Prec - Length(Digits)) + Digits;
          if (V = 0) and HasPrec and (Prec = 0) then
            Digits := '';
          Core := Digits;
        end;
        if Neg then
          Core := '-' + Core
        else if FlagHas(Flags, '+') then
          Core := '+' + Core
        else if FlagHas(Flags, ' ') then
          Core := ' ' + Core;
      end;
    'f', 'F', 'e', 'E', 'g', 'G':
      begin
        IsNumeric := True;
        F := PvToFloat(PV);
        if F <> F then
        begin
          Core := 'nan';
          if TypeCh in ['F', 'E', 'G'] then
            Core := 'NAN';
        end
        else if (F > 1.7976931348623157e308) or (F < -1.7976931348623157e308) then
        begin
          Core := 'inf';
          if TypeCh in ['F', 'E', 'G'] then
            Core := 'INF';
          if F < 0 then
            Core := '-' + Core
          else if FlagHas(Flags, '+') then
            Core := '+' + Core
          else if FlagHas(Flags, ' ') then
            Core := ' ' + Core;
        end
        else
        begin
          if not HasPrec then
            Prec := 6;
          PrecF := Prec;
          if TypeCh in ['f', 'F'] then
            Core := FmtFixedCore(F, Integer(Trunc(PrecF)),
              FlagHas(Flags, '#'))
          else if TypeCh in ['e', 'E'] then
            Core := FmtExpCore(F, Integer(Trunc(PrecF)),
              TypeCh = 'E', FlagHas(Flags, '#'))
          else
            Core := FmtGCore(F, Integer(Trunc(PrecF)),
              TypeCh = 'G', FlagHas(Flags, '#'));
          if (Length(Core) > 0) and not (Core[1] in ['+', '-', ' ']) then
            if FlagHas(Flags, '+') then
              Core := '+' + Core
            else if FlagHas(Flags, ' ') then
              Core := ' ' + Core;
        end;
      end;
    'c':
      begin
        if PV.Kind = pvStr then
        begin
          if Length(PV.S) <> 1 then
            raise ELoggingError.Create('%c requires int or char');
          Core := PV.S;
        end
        else
          Core := Chr(Byte(PvToInt(PV) and $FF));
      end;
  else
    Result := False;
  end;
end;

function ApplyPercent(const PV: TPvValue; const Flags: string;
  Width, Prec: Integer; HasPrec: Boolean; TypeCh: AnsiChar): string;
var
  Core: string;
  IsNumeric: Boolean;
begin
  if not PercentCore(PV, Flags, Prec, HasPrec, TypeCh, Core, IsNumeric) then
    raise ELoggingError.CreateFmt(
      'unsupported format character ''%s''', [TypeCh]);
  Result := PadPercent(Core, Width, FlagHas(Flags, '-'),
    (FlagHas(Flags, '0')) and not (HasPrec and (TypeCh in ['d', 'i', 'u', 'x', 'X', 'o'])),
    IsNumeric);
end;

type
  TPercentSpec = record
    Flags: string;
    Width: Integer;
    HasWidthStar: Boolean;
    Prec: Integer;
    HasPrec: Boolean;
    HasPrecStar: Boolean;
    TypeCh: AnsiChar;
    FieldName: string;
    HasField: Boolean;
  end;

function ScanPercentSpec(const Fmt: string; P: Integer;
  out Spec: TPercentSpec; out NextPos: Integer): Boolean;
var
  StartPos: Integer;
begin
  Result := False;
  StartPos := P;
  Spec.Flags := '';
  Spec.Width := 0;
  Spec.HasWidthStar := False;
  Spec.Prec := 0;
  Spec.HasPrec := False;
  Spec.HasPrecStar := False;
  Spec.TypeCh := #0;
  Spec.FieldName := '';
  Spec.HasField := False;
  if (P > Length(Fmt)) or (Fmt[P] <> '%') then
    Exit;
  Inc(P);
  if P > Length(Fmt) then
    Exit;
  if Fmt[P] = '%' then
  begin
    Spec.TypeCh := '%';
    NextPos := P + 1;
    Result := True;
    Exit;
  end;
  if Fmt[P] = '(' then
  begin
    Inc(P);
    while (P <= Length(Fmt)) and (Fmt[P] <> ')') do
    begin
      Spec.FieldName := Spec.FieldName + Fmt[P];
      Inc(P);
    end;
    if P > Length(Fmt) then
    begin
      P := StartPos;
      Exit;
    end;
    Inc(P);
    Spec.HasField := True;
  end;
  while (P <= Length(Fmt)) and (Fmt[P] in ['#', '0', '+', '-', ' ']) do
  begin
    Spec.Flags := Spec.Flags + Fmt[P];
    Inc(P);
  end;
  if (P <= Length(Fmt)) and (Fmt[P] = '*') then
  begin
    Spec.HasWidthStar := True;
    Inc(P);
  end
  else
    while (P <= Length(Fmt)) and (Fmt[P] in ['0'..'9']) do
    begin
      Spec.Width := Spec.Width * 10 + Ord(Fmt[P]) - Ord('0');
      Inc(P);
    end;
  if (P <= Length(Fmt)) and (Fmt[P] = '.') then
  begin
    Inc(P);
    Spec.HasPrec := True;
    if (P <= Length(Fmt)) and (Fmt[P] = '*') then
    begin
      Spec.HasPrecStar := True;
      Inc(P);
    end
    else
      while (P <= Length(Fmt)) and (Fmt[P] in ['0'..'9']) do
      begin
        Spec.Prec := Spec.Prec * 10 + Ord(Fmt[P]) - Ord('0');
        Inc(P);
      end;
  end;
  if P > Length(Fmt) then
    Exit;
  if Fmt[P] in ['h', 'l', 'L'] then
    Inc(P);
  if P > Length(Fmt) then
    Exit;
  Spec.TypeCh := Fmt[P];
  NextPos := P + 1;
  Result := True;
end;

function PercentFormatArgs(const Fmt: string;
  const Args: TStringArray): string;
var
  P, NextPos, ArgIdx: Integer;
  Spec: TPercentSpec;
  PV: TPvValue;
begin
  Result := '';
  P := 1;
  ArgIdx := 0;
  while P <= Length(Fmt) do
  begin
    if Fmt[P] <> '%' then
    begin
      Result := Result + Fmt[P];
      Inc(P);
      Continue;
    end;
    if not ScanPercentSpec(Fmt, P, Spec, NextPos) then
      raise ELoggingError.Create('incomplete format');
    if Spec.TypeCh = '%' then
    begin
      Result := Result + '%';
      P := NextPos;
      Continue;
    end;
    if Spec.HasField then
      raise ELoggingError.Create(
        'format requires a mapping');
    if Spec.HasWidthStar then
    begin
      if ArgIdx >= Length(Args) then
        raise ELoggingError.Create('not enough arguments for format string');
      Spec.Width := Integer(PvToInt(MakePvStr(Args[ArgIdx])));
      Inc(ArgIdx);
    end;
    if Spec.HasPrecStar then
    begin
      if ArgIdx >= Length(Args) then
        raise ELoggingError.Create('not enough arguments for format string');
      Spec.Prec := Integer(PvToInt(MakePvStr(Args[ArgIdx])));
      Inc(ArgIdx);
    end;
    if ArgIdx >= Length(Args) then
      raise ELoggingError.Create('not enough arguments for format string');
    PV := MakePvStr(Args[ArgIdx]);
    Inc(ArgIdx);
    Result := Result + ApplyPercent(PV, Spec.Flags, Spec.Width, Spec.Prec,
      Spec.HasPrec, Spec.TypeCh);
    P := NextPos;
  end;
  if ArgIdx < Length(Args) then
    raise ELoggingError.Create(
      'not all arguments converted during string formatting');
end;

{ ---- records ---- }

function LogRecordMessage(const Rec: TLogRecord): string;
begin
  if Length(Rec.Args) = 0 then
    Result := Rec.Msg
  else
    Result := PercentFormatArgs(Rec.Msg, Rec.Args);
end;

function LogRecordRepr(const Rec: TLogRecord): string;
begin
  Result := Format('<LogRecord: %s, %d, %s, %d, "%s">',
    [Rec.Name, Rec.LevelNo, Rec.Pathname, Rec.Lineno, Rec.Msg]);
end;

function BaseNameOf(const Path: string): string;
var
  I, Last: Integer;
begin
  Last := 0;
  for I := 1 to Length(Path) do
    if Path[I] in ['/', '\'] then
      Last := I;
  if Last > 0 then
    Result := Copy(Path, Last + 1, Length(Path))
  else
    Result := Path;
end;

procedure FillRecordCommon(var Rec: TLogRecord;
  const AName: string; ALevel: Integer; const Pathname: string;
  Lineno: Integer; const Msg: string; const Args: array of string;
  const FuncName: string; HasFunc: Boolean);
var
  I: Integer;
  Dot: Integer;
begin
  EnsureManager;
  Rec.Name := AName;
  Rec.Msg := Msg;
  SetLength(Rec.Args, Length(Args));
  for I := 0 to High(Args) do
    Rec.Args[I] := Args[I];
  Rec.LevelNo := ALevel;
  Rec.LevelName := LogGetLevelName(ALevel);
  Rec.Pathname := Pathname;
  Rec.Filename := BaseNameOf(Pathname);
  Dot := 0;
  for I := 1 to Length(Rec.Filename) do
    if Rec.Filename[I] = '.' then
      Dot := I;
  if Dot > 1 then
    Rec.ModuleName := Copy(Rec.Filename, 1, Dot - 1)
  else
    Rec.ModuleName := Rec.Filename;
  Rec.Lineno := Lineno;
  Rec.FuncName := FuncName;
  Rec.FuncNameIsNone := not HasFunc;
  Rec.Created := NowEpochSeconds;
  Rec.Msecs := Frac(Rec.Created) * 1000.0;
  if Rec.Msecs < 0 then
    Rec.Msecs := -Rec.Msecs;
  Rec.RelativeCreated := (Rec.Created - FStartEpoch) * 1000.0;
  Rec.ThreadId := Int64(GetCurrentThreadID);
  if GetCurrentThreadID = MainThreadID then
    Rec.ThreadName := 'MainThread'
  else
    Rec.ThreadName := 'Thread-' + IntToStr(Rec.ThreadId);
  Rec.ProcessId := CurrentProcessId;
  Rec.ProcessName := 'MainProcess';
  Rec.ProcessNameIsNone := False;
  Rec.TaskNameIsNone := True;
  Rec.Message := '';
  Rec.Asctime := '';
  Rec.ExcText := '';
  Rec.ExcTextIsNone := True;
  Rec.StackInfo := '';
  Rec.StackInfoIsNone := True;
end;

function LogMakeRecord(const AName: string; ALevel: Integer;
  const Pathname: string; Lineno: Integer; const Msg: string;
  const Args: array of string; const FuncName: string): TLogRecord;
begin
  Result := Default(TLogRecord);
  FillRecordCommon(Result, AName, ALevel, Pathname, Lineno, Msg, Args,
    FuncName, FuncName <> '');
end;

function LogMakeRecord(const AName: string; ALevel: Integer;
  const Msg: string): TLogRecord;
begin
  Result := Default(TLogRecord);
  FillRecordCommon(Result, AName, ALevel, '', 0, Msg, [], '', False);
end;

{ ---- field lookup for formatters ---- }

function RecordFieldValue(const Rec: TLogRecord; const Field: string;
  const DefNames, DefValues: TStringArray; out PV: TPvValue): Boolean;
var
  I: Integer;
begin
  Result := True;
  PV := MakePvNone;
  if Field = 'name' then PV := MakePvStr(Rec.Name)
  else if Field = 'levelno' then PV := MakePvInt(Rec.LevelNo)
  else if Field = 'levelname' then PV := MakePvStr(Rec.LevelName)
  else if Field = 'pathname' then PV := MakePvStr(Rec.Pathname)
  else if Field = 'filename' then PV := MakePvStr(Rec.Filename)
  else if Field = 'module' then PV := MakePvStr(Rec.ModuleName)
  else if Field = 'lineno' then PV := MakePvInt(Rec.Lineno)
  else if Field = 'funcName' then
  begin
    if Rec.FuncNameIsNone then PV := MakePvNone else PV := MakePvStr(Rec.FuncName);
  end
  else if Field = 'created' then PV := MakePvFloat(Rec.Created)
  else if Field = 'asctime' then PV := MakePvStr(Rec.Asctime)
  else if Field = 'msecs' then PV := MakePvFloat(Rec.Msecs)
  else if Field = 'relativeCreated' then PV := MakePvFloat(Rec.RelativeCreated)
  else if Field = 'thread' then PV := MakePvInt(Rec.ThreadId)
  else if Field = 'threadName' then PV := MakePvStr(Rec.ThreadName)
  else if Field = 'taskName' then PV := MakePvNone
  else if Field = 'process' then PV := MakePvInt(Rec.ProcessId)
  else if Field = 'processName' then
  begin
    if Rec.ProcessNameIsNone then PV := MakePvNone else PV := MakePvStr(Rec.ProcessName);
  end
  else if Field = 'message' then PV := MakePvStr(Rec.Message)
  else if Field = 'exc_text' then
  begin
    if Rec.ExcTextIsNone then PV := MakePvNone else PV := MakePvStr(Rec.ExcText);
  end
  else if Field = 'stack_info' then
  begin
    if Rec.StackInfoIsNone then PV := MakePvNone else PV := MakePvStr(Rec.StackInfo);
  end
  else
  begin
    for I := 0 to High(DefNames) do
      if DefNames[I] = Field then
      begin
        PV := MakePvStr(DefValues[I]);
        Exit;
      end;
    Result := False;
  end;
end;

function PercentFormatRecord(const Fmt: string; const Rec: TLogRecord;
  const DefNames, DefValues: TStringArray): string;
var
  P, NextPos: Integer;
  Spec: TPercentSpec;
  PV: TPvValue;
begin
  Result := '';
  P := 1;
  while P <= Length(Fmt) do
  begin
    if Fmt[P] <> '%' then
    begin
      Result := Result + Fmt[P];
      Inc(P);
      Continue;
    end;
    if not ScanPercentSpec(Fmt, P, Spec, NextPos) then
      raise ELoggingError.Create('incomplete format');
    if Spec.TypeCh = '%' then
    begin
      Result := Result + '%';
      P := NextPos;
      Continue;
    end;
    if not Spec.HasField then
      raise ELoggingError.CreateFmt(
        'Formatting field not found in record: ''%s''', [Spec.TypeCh]);
    if Spec.HasWidthStar or Spec.HasPrecStar then
      raise ELoggingError.CreateFmt(
        'Formatting field not found in record: ''%s''', [Spec.FieldName]);
    if not RecordFieldValue(Rec, Spec.FieldName, DefNames, DefValues, PV) then
      raise ELoggingError.CreateFmt(
        'Formatting field not found in record: ''%s''', [Spec.FieldName]);
    Result := Result + ApplyPercent(PV, Spec.Flags, Spec.Width, Spec.Prec,
      Spec.HasPrec, Spec.TypeCh);
    P := NextPos;
  end;
end;

{ ---- brace style ---- }

procedure BracePad(var Core: string; Width: Integer;
  const Align, Fill: AnsiChar; IsNumeric: Boolean);
var
  PadLen, LeftPad: Integer;
  PrefixLen: Integer;
begin
  if Width <= Length(Core) then
    Exit;
  PadLen := Width - Length(Core);
  if Align = '<' then
    Core := Core + StringOfChar(Fill, PadLen)
  else if Align = '^' then
  begin
    LeftPad := PadLen div 2;
    Core := StringOfChar(Fill, LeftPad) + Core +
      StringOfChar(Fill, PadLen - LeftPad);
  end
  else if Align = '=' then
  begin
    PrefixLen := 0;
    if (Length(Core) > 0) and (Core[1] in ['+', '-', ' ']) then
      Inc(PrefixLen);
    Core := Copy(Core, 1, PrefixLen) + StringOfChar(Fill, PadLen) +
      Copy(Core, PrefixLen + 1, Length(Core));
  end
  else
    Core := StringOfChar(Fill, PadLen) + Core;
  if IsNumeric then
    Exit;
end;

function BraceGroupDigits(const Core: string): string;
var
  I, P, DotPos, EndPos: Integer;
  IntPart, Rest: string;
  Neg: Boolean;
begin
  Result := Core;
  Neg := (Length(Core) > 0) and (Core[1] = '-');
  P := Ord(Neg) + 1;
  DotPos := Pos('.', Core);
  if DotPos = 0 then
    DotPos := Pos('e', LowerCase(Core));
  if DotPos = 0 then
    EndPos := Length(Core) + 1
  else
    EndPos := DotPos;
  IntPart := Copy(Core, P, EndPos - P);
  Rest := Copy(Core, EndPos, Length(Core));
  if Length(IntPart) <= 3 then
    Exit;
  Result := '';
  if Neg then
    Result := '-';
  for I := 1 to Length(IntPart) do
  begin
    if (I > 1) and (((Length(IntPart) - I + 1) mod 3) = 0) then
      Result := Result + ',';
    Result := Result + IntPart[I];
  end;
  Result := Result + Rest;
end;

function FormatBraceField(const Rec: TLogRecord;
  const DefNames, DefValues: TStringArray;
  const Field, Conv, Spec: string): string;
var
  PV: TPvValue;
  Flags, Core: string;
  Width, Prec: Integer;
  HasPrec, IsNumeric, Grouping: Boolean;
  Align, Fill, TypeCh: AnsiChar;
  I, SpecPos, NestedClose: Integer;
  NestedName, NestedSpec: string;
  DefaultAlignLeft: Boolean;
  ExplicitEqAlign: Boolean;
  NestedPV: TPvValue;
begin
  ExplicitEqAlign := False;
  if not RecordFieldValue(Rec, Field, DefNames, DefValues, PV) then
    raise ELoggingError.CreateFmt(
      'Formatting field not found in record: ''%s''', [Field]);
  { resolve nested width field in spec (subset) }
  NestedSpec := Spec;
  I := Pos('{', NestedSpec);
  if I > 0 then
  begin
    NestedClose := Pos('}', NestedSpec);
    if NestedClose > I then
    begin
      NestedName := Copy(NestedSpec, I + 1, NestedClose - I - 1);
      if RecordFieldValue(Rec, NestedName, DefNames, DefValues, NestedPV) then
        NestedSpec := Copy(NestedSpec, 1, I - 1) +
          PvStringify(NestedPV) + Copy(NestedSpec, NestedClose + 1,
            Length(NestedSpec));
    end;
  end;
  { parse spec: [[fill]align][sign][#][0][width][,][.prec][type] }
  Align := #0;
  Fill := ' ';
  Flags := '';
  Width := 0;
  Prec := 0;
  HasPrec := False;
  Grouping := False;
  TypeCh := #0;
  SpecPos := 1;
  if Length(NestedSpec) >= 2 then
  begin
    if NestedSpec[2] in ['<', '>', '^', '='] then
    begin
      Fill := NestedSpec[1];
      Align := NestedSpec[2];
      ExplicitEqAlign := Align = '=';
      SpecPos := 3;
    end
    else if NestedSpec[1] in ['<', '>', '^', '='] then
    begin
      Align := NestedSpec[1];
      ExplicitEqAlign := Align = '=';
      Inc(SpecPos);
    end;
  end
  else if Length(NestedSpec) = 1 then
  begin
    if NestedSpec[1] in ['<', '>', '^', '='] then
    begin
      Align := NestedSpec[1];
      ExplicitEqAlign := Align = '=';
      Inc(SpecPos);
    end;
  end;
  while SpecPos <= Length(NestedSpec) do
  begin
    if NestedSpec[SpecPos] in ['+', '-', ' '] then
    begin
      Flags := Flags + NestedSpec[SpecPos];
      Inc(SpecPos);
    end
    else if NestedSpec[SpecPos] = '#' then
    begin
      Flags := Flags + '#';
      Inc(SpecPos);
    end
    else if NestedSpec[SpecPos] = '0' then
    begin
      if Align = #0 then
        Align := '=';
      if Fill = ' ' then
        Fill := '0';
      Flags := Flags + '0';
      Inc(SpecPos);
    end
    else
      Break;
  end;
  while (SpecPos <= Length(NestedSpec)) and
    (NestedSpec[SpecPos] in ['0'..'9']) do
  begin
    Width := Width * 10 + Ord(NestedSpec[SpecPos]) - Ord('0');
    Inc(SpecPos);
  end;
  if (SpecPos <= Length(NestedSpec)) and (NestedSpec[SpecPos] = ',') then
  begin
    Grouping := True;
    Inc(SpecPos);
  end;
  if (SpecPos <= Length(NestedSpec)) and (NestedSpec[SpecPos] = '.') then
  begin
    Inc(SpecPos);
    HasPrec := True;
    while (SpecPos <= Length(NestedSpec)) and
      (NestedSpec[SpecPos] in ['0'..'9']) do
    begin
      Prec := Prec * 10 + Ord(NestedSpec[SpecPos]) - Ord('0');
      Inc(SpecPos);
    end;
  end;
  if SpecPos <= Length(NestedSpec) then
    TypeCh := NestedSpec[SpecPos];
  if TypeCh = #0 then
  begin
    if PV.Kind in [pvInt, pvFloat] then
      TypeCh := 's'  { str() then format as string: numeric pad defaults }
    else
      TypeCh := 's';
    DefaultAlignLeft := PV.Kind = pvStr;
  end
  else
    DefaultAlignLeft := not (PV.Kind in [pvInt, pvFloat]);
  if Conv = 'r' then
    TypeCh := 'r'
  else if Conv = 'a' then
    TypeCh := 'a'
  else if Conv = 's' then
    TypeCh := 's';
  if not PercentCore(PV, Flags, Prec, HasPrec, TypeCh, Core, IsNumeric) then
    raise ELoggingError.CreateFmt(
      'Unknown format code ''%s'' for object', [TypeCh]);
  if Grouping then
    Core := BraceGroupDigits(Core);
  if Align = #0 then
  begin
    if DefaultAlignLeft then
      Align := '<'
    else
      Align := '>';
  end;
  if ExplicitEqAlign and not (PV.Kind in [pvInt, pvFloat]) then
    raise ELoggingError.Create('Unknown format code ''='' for string');
  BracePad(Core, Width, Align, Fill, IsNumeric);
  Result := Core;
end;

function FindMatchingClose(const Fmt: string; OpenPos: Integer): Integer;
var
  I, Depth: Integer;
begin
  Result := 0;
  Depth := 0;
  for I := OpenPos to Length(Fmt) do
  begin
    if Fmt[I] = '{' then
      Inc(Depth)
    else if Fmt[I] = '}' then
    begin
      Dec(Depth);
      if Depth = 0 then
      begin
        Result := I;
        Exit;
      end;
    end;
  end;
end;

function BraceFormatRecord(const Fmt: string; const Rec: TLogRecord;
  const DefNames, DefValues: TStringArray): string;
var
  P, ClosePos, ColonPos, BangPos, Depth, I: Integer;
  Inner, Field, Conv, Spec: string;
begin
  Result := '';
  P := 1;
  while P <= Length(Fmt) do
  begin
    if Fmt[P] = '{' then
    begin
      if (P < Length(Fmt)) and (Fmt[P + 1] = '{') then
      begin
        Result := Result + '{';
        Inc(P, 2);
        Continue;
      end;
      ClosePos := FindMatchingClose(Fmt, P);
      if ClosePos <= P then
        raise ELoggingError.Create('Single ''{'' encountered in format string');
      Inner := Copy(Fmt, P + 1, ClosePos - P - 1);
      ColonPos := 0;
      BangPos := 0;
      Depth := 0;
      for I := 1 to Length(Inner) do
      begin
        if Inner[I] = '{' then
          Inc(Depth)
        else if Inner[I] = '}' then
          Dec(Depth)
        else if Depth = 0 then
        begin
          if (Inner[I] = ':') and (ColonPos = 0) then
            ColonPos := I;
          if (Inner[I] = '!') and (BangPos = 0) then
            BangPos := I;
        end;
      end;
      Field := Inner;
      Conv := '';
      Spec := '';
      if BangPos > 0 then
      begin
        if ColonPos > BangPos then
        begin
          Field := Copy(Inner, 1, BangPos - 1);
          Conv := Copy(Inner, BangPos + 1, ColonPos - BangPos - 1);
          Spec := Copy(Inner, ColonPos + 1, Length(Inner));
        end
        else
        begin
          Field := Copy(Inner, 1, BangPos - 1);
          Conv := Copy(Inner, BangPos + 1, Length(Inner));
        end;
      end
      else if ColonPos > 0 then
      begin
        Field := Copy(Inner, 1, ColonPos - 1);
        Spec := Copy(Inner, ColonPos + 1, Length(Inner));
      end;
      Result := Result + FormatBraceField(Rec, DefNames, DefValues,
        Field, Conv, Spec);
      P := ClosePos + 1;
    end
    else if Fmt[P] = '}' then
    begin
      if (P < Length(Fmt)) and (Fmt[P + 1] = '}') then
      begin
        Result := Result + '}';
        Inc(P, 2);
      end
      else
        raise ELoggingError.Create('Single ''}'' encountered in format string');
    end
    else
    begin
      Result := Result + Fmt[P];
      Inc(P);
    end;
  end;
end;

function TemplateFormatRecord(const Fmt: string; const Rec: TLogRecord;
  const DefNames, DefValues: TStringArray): string;
var
  P, I, Start: Integer;
  Field: string;
  PV: TPvValue;
  IsIdStart, IsIdChar: Boolean;
begin
  Result := '';
  P := 1;
  while P <= Length(Fmt) do
  begin
    if Fmt[P] <> '$' then
    begin
      Result := Result + Fmt[P];
      Inc(P);
      Continue;
    end;
    if (P < Length(Fmt)) and (Fmt[P + 1] = '$') then
    begin
      Result := Result + '$';
      Inc(P, 2);
      Continue;
    end;
    Inc(P);
    if (P <= Length(Fmt)) and (Fmt[P] = '{') then
    begin
      Inc(P);
      Start := P;
      while (P <= Length(Fmt)) and (Fmt[P] <> '}') do
        Inc(P);
      if P > Length(Fmt) then
        raise ELoggingError.Create('Invalid placeholder in string: ''${''');
      Field := Copy(Fmt, Start, P - Start);
      Inc(P);
    end
    else
    begin
      Start := P;
      IsIdStart := (P <= Length(Fmt)) and
        ((Fmt[P] in ['A'..'Z', 'a'..'z', '_']));
      if not IsIdStart then
        raise ELoggingError.Create('Invalid placeholder in string: ''$''');
      while P <= Length(Fmt) do
      begin
        IsIdChar := Fmt[P] in ['A'..'Z', 'a'..'z', '0'..'9', '_'];
        if not IsIdChar then
          Break;
        Inc(P);
      end;
      Field := '';
      for I := Start to P - 1 do
        Field := Field + Fmt[I];
    end;
    if not RecordFieldValue(Rec, Field, DefNames, DefValues, PV) then
      raise ELoggingError.CreateFmt(
        'Formatting field not found in record: ''%s''', [Field]);
    Result := Result + PvStringify(PV);
  end;
end;

{ ---- filters ---- }

function LogFilterPass(const F: TLogFilterRec;
  const Rec: TLogRecord): Boolean;
begin
  if F.Name = '' then
    Exit(True);
  if F.Name = Rec.Name then
    Exit(True);
  if Copy(Rec.Name, 1, Length(F.Name)) <> F.Name then
    Exit(False);
  Result := (Length(Rec.Name) > Length(F.Name)) and
    (Rec.Name[Length(F.Name) + 1] = '.');
end;

function FiltersPass(const Filters: array of TLogFilterRec;
  const Rec: TLogRecord): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Filters) do
    if not LogFilterPass(Filters[I], Rec) then
      Exit(False);
  Result := True;
end;

{ ---- formatter ---- }

function StyleDefaultFormat(AStyle: Char): string;
begin
  case AStyle of
    '{': Result := '{message}';
    '$': Result := '${message}';
  else
    Result := '%(message)s';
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

procedure ValidatePercentFormat(const Fmt: string);
var
  I: Integer;
  Spec: TPercentSpec;
  NextPos: Integer;
  Found: Boolean;
begin
  Found := False;
  I := 1;
  while I <= Length(Fmt) do
  begin
    if (Fmt[I] = '%') and ScanPercentSpec(Fmt, I, Spec, NextPos) and
      Spec.HasField and (Spec.TypeCh in
        ['d', 'i', 'o', 'u', 'x', 'e', 'f', 'g', 'c', 'r', 's', 'a', '%',
         'D', 'I', 'O', 'U', 'X', 'E', 'F', 'G', 'C', 'R', 'S', 'A']) then
    begin
      Found := True;
      Break;
    end;
    Inc(I);
  end;
  if not Found then
    raise ELoggingError.CreateFmt(
      'Invalid format ''%s'' for ''%%'' style', [Fmt]);
end;

procedure ValidateBraceFormat(const Fmt: string);
var
  P, ClosePos, ColonPos, BangPos: Integer;
  Inner, Field, Conv: string;
  HasField: Boolean;
begin
  HasField := False;
  P := 1;
  while P <= Length(Fmt) do
  begin
    if Fmt[P] <> '{' then
    begin
      Inc(P);
      Continue;
    end;
    if (P < Length(Fmt)) and (Fmt[P + 1] = '{') then
    begin
      Inc(P, 2);
      Continue;
    end;
    ClosePos := FindMatchingClose(Fmt, P);
    if ClosePos <= P then
      raise ELoggingError.Create('invalid format: Single ''{'' encountered in format string');
    Inner := Copy(Fmt, P + 1, ClosePos - P - 1);
    BangPos := Pos('!', Inner);
    ColonPos := Pos(':', Inner);
    Field := Inner;
    Conv := '';
    if BangPos > 0 then
    begin
      if ColonPos > BangPos then
      begin
        Field := Copy(Inner, 1, BangPos - 1);
        Conv := Copy(Inner, BangPos + 1, ColonPos - BangPos - 1);
      end
      else
      begin
        Field := Copy(Inner, 1, BangPos - 1);
        Conv := Copy(Inner, BangPos + 1, Length(Inner));
      end;
    end
    else if ColonPos > 0 then
      Field := Copy(Inner, 1, ColonPos - 1);
    if Field <> '' then
    begin
      HasField := True;
      if (Pos('.', Field) > 0) or (Pos('[', Field) > 0) then
        raise ELoggingError.CreateFmt(
          'invalid format: invalid field name/expression: ''%s''', [Field]);
    end;
    if (Conv <> '') and not ((Length(Conv) = 1) and (Conv[1] in ['r', 's', 'a'])) then
      raise ELoggingError.CreateFmt(
        'invalid format: invalid conversion: ''%s''', [Conv]);
    P := ClosePos + 1;
  end;
  if not HasField then
    raise ELoggingError.Create('invalid format: no fields');
end;

procedure ValidateTemplateFormat(const Fmt: string);
var
  P, Start: Integer;
  HasField: Boolean;
begin
  HasField := False;
  P := 1;
  while P <= Length(Fmt) do
  begin
    if Fmt[P] <> '$' then
    begin
      Inc(P);
      Continue;
    end;
    if P = Length(Fmt) then
      raise ELoggingError.Create('invalid format: bare ''$'' not allowed');
    if Fmt[P + 1] = '$' then
    begin
      Inc(P, 2);
      Continue;
    end;
    if Fmt[P + 1] = '{' then
    begin
      Start := P + 2;
      P := Start;
      while (P <= Length(Fmt)) and (Fmt[P] <> '}') do
        Inc(P);
      if P > Length(Fmt) then
        raise ELoggingError.Create('invalid format: Invalid placeholder in string: ''${''');
      if P > Start then
        HasField := True;
      Inc(P);
    end
    else if Fmt[P + 1] in ['A'..'Z', 'a'..'z', '_'] then
    begin
      HasField := True;
      Inc(P, 2);
      while (P <= Length(Fmt)) and (Fmt[P] in ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
        Inc(P);
    end
    else
      raise ELoggingError.Create('invalid format: bare ''$'' not allowed');
  end;
  if not HasField then
    raise ELoggingError.Create('invalid format: no fields');
end;

constructor TLogFormatter.Create;
begin
  inherited Create;
  InitFormatter('', '', '%', True);
end;

constructor TLogFormatter.Create(const AFmt, ADateFmt: string;
  AStyle: Char);
begin
  inherited Create;
  InitFormatter(AFmt, ADateFmt, AStyle, True);
end;

constructor TLogFormatter.Create(const AFmt, ADateFmt: string;
  AStyle: Char; Validate: Boolean);
begin
  inherited Create;
  InitFormatter(AFmt, ADateFmt, AStyle, Validate);
end;

procedure TLogFormatter.InitFormatter(const AFmt, ADateFmt: string;
  AStyle: Char; Validate: Boolean);
begin
  if not (AStyle in ['%', '{', '$']) then
    raise ELoggingError.Create('Style must be one of: %,{,$');
  Style := AStyle;
  if AFmt = '' then
    Fmt := StyleDefaultFormat(AStyle)
  else
    Fmt := AFmt;
  DateFmt := ADateFmt;
  if Validate then
  begin
    if AStyle = '%' then
      ValidatePercentFormat(Fmt)
    else if AStyle = '{' then
      ValidateBraceFormat(Fmt)
    else
      ValidateTemplateFormat(Fmt);
  end;
end;

procedure TLogFormatter.SetDefaults(const Names, Values: array of string);
var
  I: Integer;
begin
  SetLength(FDefaultsNames, Length(Names));
  SetLength(FDefaultsValues, Length(Values));
  for I := 0 to High(Names) do
    FDefaultsNames[I] := Names[I];
  for I := 0 to High(Values) do
    FDefaultsValues[I] := Values[I];
end;

function TLogFormatter.UsesTime: Boolean;
begin
  case Style of
    '{': Result := Pos('{asctime', Fmt) > 0;
    '$': Result := (Pos('$asctime', Fmt) > 0) or
      (Pos('${asctime}', Fmt) > 0);
  else
    Result := Pos('%(asctime)', Fmt) > 0;
  end;
end;

{ Local zone for asctime: TZ environment key (or absolute TZ file
  path), else /etc/localtime, else UTC. Cached per TZ value so tests
  can switch zones by setting TZ. }
function LoadLocalZone: Boolean;
var
  TZName, Key: string;
begin
  TZName := GetEnvironmentVariable('TZ');
  if FLocalZoneTried and (TZName = FLocalZoneTZ) then
    Exit(FLocalZoneLoaded);
  FLocalZoneTried := True;
  FLocalZoneTZ := TZName;
  FLocalZoneLoaded := False;
  Key := TZName;
  if (Length(Key) > 0) and (Key[1] = ':') then
    Key := Copy(Key, 2, Length(Key));
  try
    if Key <> '' then
    begin
      if Key[1] = '/' then
        FLocalZone := ZoneInfoFromFile(Key, 'localtime')
      else
        FLocalZone := ZoneInfoLoad(Key);
      FLocalZoneLoaded := True;
    end;
  except
    FLocalZoneLoaded := False;
  end;
  if not FLocalZoneLoaded then
  begin
    try
      if FileExists('/etc/localtime') then
      begin
        FLocalZone := ZoneInfoFromFile('/etc/localtime', 'localtime');
        FLocalZoneLoaded := True;
      end;
    except
      FLocalZoneLoaded := False;
    end;
  end;
  Result := FLocalZoneLoaded;
end;

function TLogFormatter.FormatTime(const Rec: TLogRecord;
  const ADateFmt: string): string;
var
  UtcRec: TDateTimeRec;
  Secs: Int64;
  MsecsInt: Integer;
begin
  Secs := Trunc(Rec.Created);
  if LoadLocalZone then
    UtcRec := ZoneInfoUtcToLocal(FLocalZone, Secs).Local
  else
    UtcRec := ZoneInfoDateTimeFromWallSeconds(Secs, 0);
  if ADateFmt <> '' then
    Result := DateTimeFormat(UtcRec, ADateFmt)
  else
  begin
    Result := DateTimeFormat(UtcRec, '%Y-%m-%d %H:%M:%S');
    MsecsInt := Integer(Trunc(Rec.Msecs));
    Result := Result + ',' + Format('%.3d', [MsecsInt]);
  end;
end;

function TLogFormatter.FormatRecord(var Rec: TLogRecord): string;
var
  S: string;
begin
  Rec.Message := LogRecordMessage(Rec);
  if UsesTime then
    Rec.Asctime := FormatTime(Rec, DateFmt);
  case Style of
    '{': S := BraceFormatRecord(Fmt, Rec, FDefaultsNames, FDefaultsValues);
    '$': S := TemplateFormatRecord(Fmt, Rec, FDefaultsNames, FDefaultsValues);
  else
    S := PercentFormatRecord(Fmt, Rec, FDefaultsNames, FDefaultsValues);
  end;
  if not Rec.ExcTextIsNone then
  begin
    if (Length(S) = 0) or (S[Length(S)] <> #10) then
      S := S + #10;
    S := S + Rec.ExcText;
  end;
  if not Rec.StackInfoIsNone then
  begin
    if (Length(S) = 0) or (S[Length(S)] <> #10) then
      S := S + #10;
    S := S + Rec.StackInfo;
  end;
  Result := S;
end;

function LogDefaultFormatter: TLogFormatter;
begin
  EnsureManager;
  Result := FDefaultFormatter;
end;

function LogNewFormatter(const AFmt, ADateFmt: string; AStyle: Char;
  Validate: Boolean): TLogFormatter;
begin
  Result := TLogFormatter.Create(AFmt, ADateFmt, AStyle, Validate);
end;

{ ---- handler registry ---- }

procedure RegisterAllHandler(H: TLogHandler);
begin
  SetLength(FAllHandlers, Length(FAllHandlers) + 1);
  FAllHandlers[High(FAllHandlers)] := H;
end;

procedure RegisterNamedHandler(H: TLogHandler);
var
  I: Integer;
begin
  for I := 0 to High(FHandlerRegObjs) do
    if FHandlerRegObjs[I] = H then
      Exit;
  SetLength(FHandlerRegNames, Length(FHandlerRegNames) + 1);
  FHandlerRegNames[High(FHandlerRegNames)] := H.FName;
  SetLength(FHandlerRegObjs, Length(FHandlerRegObjs) + 1);
  FHandlerRegObjs[High(FHandlerRegObjs)] := H;
end;

procedure UnregisterNamedHandler(const AName: string);
var
  I, J: Integer;
begin
  for I := 0 to High(FHandlerRegNames) do
    if FHandlerRegNames[I] = AName then
    begin
      for J := I to High(FHandlerRegNames) - 1 do
      begin
        FHandlerRegNames[J] := FHandlerRegNames[J + 1];
        FHandlerRegObjs[J] := FHandlerRegObjs[J + 1];
      end;
      SetLength(FHandlerRegNames, Length(FHandlerRegNames) - 1);
      SetLength(FHandlerRegObjs, Length(FHandlerRegObjs) - 1);
      Exit;
    end;
end;

function LogGetHandlerByName(const AName: string): TLogHandler;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FHandlerRegNames) do
    if FHandlerRegNames[I] = AName then
    begin
      Result := FHandlerRegObjs[I];
      Exit;
    end;
end;

function LogGetHandlerNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FHandlerRegNames));
  for I := 0 to High(FHandlerRegNames) do
    Result[I] := FHandlerRegNames[I];
end;

{ ---- handlers ---- }

constructor TLogHandler.Create(ALevel: Integer);
begin
  inherited Create;
  Level := LogCheckLevel(ALevel);
  FormatterObj := nil;
  FName := '';
  Closed := False;
  FFilters := nil;
  RegisterAllHandler(Self);
end;

destructor TLogHandler.Destroy;
begin
  inherited Destroy;
end;

procedure TLogHandler.SetLevel(ALevel: Integer);
begin
  Level := LogCheckLevel(ALevel);
end;

procedure TLogHandler.SetLevel(const LevelName: string);
begin
  Level := LogCheckLevel(LevelName);
end;

procedure TLogHandler.SetFormatter(F: TLogFormatter);
begin
  FormatterObj := F;
end;

function TLogHandler.GetName: string;
begin
  Result := FName;
end;

procedure TLogHandler.SetName(const AName: string);
begin
  if FName <> '' then
    UnregisterNamedHandler(FName);
  FName := AName;
  if FName <> '' then
    RegisterNamedHandler(Self);
end;

procedure TLogHandler.AddFilter(const F: TLogFilterRec);
var
  I: Integer;
begin
  for I := 0 to High(FFilters) do
    if FFilters[I].Name = F.Name then
      Exit;
  SetLength(FFilters, Length(FFilters) + 1);
  FFilters[High(FFilters)] := F;
end;

procedure TLogHandler.RemoveFilter(const F: TLogFilterRec);
var
  I, J: Integer;
begin
  for I := 0 to High(FFilters) do
    if FFilters[I].Name = F.Name then
    begin
      for J := I to High(FFilters) - 1 do
        FFilters[J] := FFilters[J + 1];
      SetLength(FFilters, Length(FFilters) - 1);
      Exit;
    end;
end;

function TLogHandler.FormatRecord(var Rec: TLogRecord): string;
begin
  EnsureManager;
  if Assigned(FormatterObj) then
    Result := FormatterObj.FormatRecord(Rec)
  else
    Result := FDefaultFormatter.FormatRecord(Rec);
end;

procedure TLogHandler.Emit(var Rec: TLogRecord);
begin
  raise ELoggingError.Create(
    'emit must be implemented by Handler subclasses');
end;

function TLogHandler.Handle(var Rec: TLogRecord): Boolean;
begin
  if not FiltersPass(FFilters, Rec) then
    Exit(False);
  Emit(Rec);
  Result := True;
end;

procedure TLogHandler.Flush;
begin
end;

procedure TLogHandler.CloseHandle;
begin
  Closed := True;
  if FName <> '' then
    UnregisterNamedHandler(FName);
end;

constructor TLogStreamHandler.Create(AStream: TStream);
begin
  inherited Create(LOG_NOTSET);
  Stream := AStream;
  Terminator := #10;
end;

constructor TLogStreamHandler.Create;
begin
  inherited Create(LOG_NOTSET);
  Stream := nil;
  Terminator := #10;
end;

procedure TLogStreamHandler.Flush;
begin
  { TStream writes in FPC are unbuffered; text output needs a flush }
  if not Assigned(Stream) then
    System.Flush(ErrOutput);
end;

procedure TLogStreamHandler.Emit(var Rec: TLogRecord);
var
  S: string;
begin
  try
    S := FormatRecord(Rec) + Terminator;
    if Assigned(Stream) then
      Stream.Write(S[1], Length(S))
    else
      Write(ErrOutput, S);
    Flush;
  except
    on E: Exception do
    begin
      if LogRaiseExceptions then
      begin
        try
          WriteLn(ErrOutput, '--- Logging error ---');
          WriteLn(ErrOutput, E.ClassName, ': ', E.Message);
          WriteLn(ErrOutput, 'Message: ', Rec.Msg);
          WriteLn(ErrOutput, 'Arguments: ',
            '' );
        except
          { swallow output errors as CPython does }
        end;
      end;
    end;
  end;
end;

constructor TLogFileHandler.Create(const Filename: string;
  const AMode: string; ADelay: Boolean);
begin
  inherited Create(nil);
  BaseFilename := ExpandFileName(Filename);
  Mode := AMode;
  DelayOpen := ADelay;
  FStream := nil;
  Stream := nil;
  if not ADelay then
    OpenStream;
end;

procedure TLogFileHandler.OpenStream;
begin
  if Mode = 'w' then
    FStream := TFileStream.Create(BaseFilename, fmCreate)
  else if FileExists(BaseFilename) then
  begin
    FStream := TFileStream.Create(BaseFilename, fmOpenWrite);
    FStream.Seek(0, soEnd);
  end
  else
    FStream := TFileStream.Create(BaseFilename, fmCreate);
  Stream := FStream;
end;

procedure TLogFileHandler.Emit(var Rec: TLogRecord);
begin
  if not Assigned(Stream) then
  begin
    if (Mode <> 'w') or not Closed then
      OpenStream;
  end;
  if Assigned(Stream) then
    inherited Emit(Rec);
end;

procedure TLogFileHandler.CloseHandle;
begin
  if Assigned(FStream) then
  begin
    Flush;
    FStream.Free;
    FStream := nil;
    Stream := nil;
  end;
  inherited CloseHandle;
end;

function TLogNullHandler.Handle(var Rec: TLogRecord): Boolean;
begin
  Result := False;
end;

procedure TLogNullHandler.Emit(var Rec: TLogRecord);
begin
end;

constructor TLogMemoryHandler.Create(ACapacity: Integer;
  AFlushLevel: Integer; ATarget: TLogHandler; AFlushOnClose: Boolean);
begin
  inherited Create(LOG_NOTSET);
  Capacity := ACapacity;
  FlushLevel := LogCheckLevel(AFlushLevel);
  Target := ATarget;
  FlushOnClose := AFlushOnClose;
  FBuffer := nil;
end;

function TLogMemoryHandler.ShouldFlush(const Rec: TLogRecord): Boolean;
begin
  Result := (Length(FBuffer) >= Capacity) or
    (Rec.LevelNo >= FlushLevel);
end;

procedure TLogMemoryHandler.SetTarget(H: TLogHandler);
begin
  Target := H;
end;

procedure TLogMemoryHandler.Emit(var Rec: TLogRecord);
begin
  SetLength(FBuffer, Length(FBuffer) + 1);
  FBuffer[High(FBuffer)] := Rec;
  if ShouldFlush(Rec) then
    Flush;
end;

procedure TLogMemoryHandler.Flush;
var
  I: Integer;
  R: TLogRecord;
begin
  if not Assigned(Target) then
    Exit;
  for I := 0 to High(FBuffer) do
  begin
    R := FBuffer[I];
    Target.Handle(R);
  end;
  FBuffer := nil;
end;

procedure TLogMemoryHandler.CloseHandle;
begin
  if FlushOnClose then
    Flush;
  Target := nil;
  FBuffer := nil;
  inherited CloseHandle;
end;

function TLogMemoryHandler.BufferedCount: Integer;
begin
  Result := Length(FBuffer);
end;

procedure TLogCaptureHandler.Clear;
begin
  Lines := nil;
end;

procedure TLogCaptureHandler.Emit(var Rec: TLogRecord);
begin
  SetLength(Lines, Length(Lines) + 1);
  Lines[High(Lines)] := FormatRecord(Rec);
end;

{ ---- loggers ---- }

constructor TLogLogger.Create(const AName: string; ALevel: Integer);
begin
  inherited Create;
  Name := AName;
  Level := LogCheckLevel(ALevel);
  Parent := nil;
  Propagate := True;
  Disabled := False;
  FHandlers := nil;
  FFilters := nil;
end;

procedure TLogLogger.SetLevel(ALevel: Integer);
begin
  Level := LogCheckLevel(ALevel);
end;

procedure TLogLogger.SetLevel(const LevelName: string);
begin
  Level := LogCheckLevel(LevelName);
end;

function TLogLogger.GetEffectiveLevel: Integer;
var
  C: TLogLogger;
begin
  C := Self;
  while Assigned(C) do
  begin
    if C.Level <> LOG_NOTSET then
    begin
      Result := C.Level;
      Exit;
    end;
    C := C.Parent;
  end;
  Result := LOG_WARNING;
end;

function TLogLogger.IsEnabledFor(ALevel: Integer): Boolean;
begin
  if Disabled then
    Exit(False);
  if FDisableLevel >= ALevel then
    Exit(False);
  Result := ALevel >= GetEffectiveLevel;
end;

procedure TLogLogger.AddHandler(H: TLogHandler);
var
  I: Integer;
begin
  for I := 0 to High(FHandlers) do
    if FHandlers[I] = H then
      Exit;
  SetLength(FHandlers, Length(FHandlers) + 1);
  FHandlers[High(FHandlers)] := H;
end;

procedure TLogLogger.RemoveHandler(H: TLogHandler);
var
  I, J: Integer;
begin
  for I := 0 to High(FHandlers) do
    if FHandlers[I] = H then
    begin
      for J := I to High(FHandlers) - 1 do
        FHandlers[J] := FHandlers[J + 1];
      SetLength(FHandlers, Length(FHandlers) - 1);
      Exit;
    end;
end;

function TLogLogger.HasHandlers: Boolean;
var
  C: TLogLogger;
begin
  C := Self;
  Result := False;
  while Assigned(C) do
  begin
    if Length(C.FHandlers) > 0 then
      Exit(True);
    if not C.Propagate then
      Break;
    C := C.Parent;
  end;
end;

procedure TLogLogger.AddFilter(const F: TLogFilterRec);
var
  I: Integer;
begin
  for I := 0 to High(FFilters) do
    if FFilters[I].Name = F.Name then
      Exit;
  SetLength(FFilters, Length(FFilters) + 1);
  FFilters[High(FFilters)] := F;
end;

procedure TLogLogger.RemoveFilter(const F: TLogFilterRec);
var
  I, J: Integer;
begin
  for I := 0 to High(FFilters) do
    if FFilters[I].Name = F.Name then
    begin
      for J := I to High(FFilters) - 1 do
        FFilters[J] := FFilters[J + 1];
      SetLength(FFilters, Length(FFilters) - 1);
      Exit;
    end;
end;

function TLogLogger.GetChild(const Suffix: string): TLogLogger;
var
  ChildName: string;
begin
  if Name = 'root' then
    ChildName := Suffix
  else
    ChildName := Name + '.' + Suffix;
  Result := LogGetLogger(ChildName);
end;

function TLogLogger.GetChildren: TStringArray;
var
  I, J: Integer;
  L: TLogLogger;
  Tmp: string;
begin
  Result := nil;
  for I := 0 to High(FLoggerObjs) do
  begin
    L := FLoggerObjs[I];
    if Assigned(L) and (L.Parent = Self) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := L.Name;
    end;
  end;
  for I := 1 to High(Result) do
  begin
    Tmp := Result[I];
    J := I - 1;
    while (J >= 0) and (Result[J] > Tmp) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := Tmp;
  end;
end;

procedure TLogLogger.CallHandlers(var Rec: TLogRecord);
var
  C: TLogLogger;
  Found, I: Integer;
begin
  C := Self;
  Found := 0;
  while Assigned(C) do
  begin
    for I := 0 to High(C.FHandlers) do
    begin
      Inc(Found);
      if Rec.LevelNo >= C.FHandlers[I].Level then
        C.FHandlers[I].Handle(Rec);
    end;
    if not C.Propagate then
      C := nil
    else
      C := C.Parent;
  end;
  if Found = 0 then
  begin
    EnsureManager;
    if Assigned(FLastResortHandler) and
      (Rec.LevelNo >= FLastResortHandler.Level) then
      FLastResortHandler.Handle(Rec);
  end;
end;

procedure TLogLogger.Handle(var Rec: TLogRecord);
begin
  if Disabled then
    Exit;
  if not FiltersPass(FFilters, Rec) then
    Exit;
  CallHandlers(Rec);
end;

procedure TLogLogger.LogInternal(Level: Integer; const Msg: string;
  const Args: array of string; const ExcText: string; HasExc: Boolean);
var
  Rec: TLogRecord;
begin
  Rec := LogMakeRecord(Name, Level, '', 0, Msg, Args, '');
  Rec.FuncNameIsNone := True;
  if HasExc then
  begin
    Rec.ExcText := ExcText;
    Rec.ExcTextIsNone := False;
  end;
  Handle(Rec);
end;

procedure TLogLogger.Log(ALevel: Integer; const Msg: string);
begin
  if IsEnabledFor(ALevel) then
    LogInternal(ALevel, Msg, [], '', False);
end;

procedure TLogLogger.Log(ALevel: Integer; const Msg: string;
  const Args: array of string);
begin
  if IsEnabledFor(ALevel) then
    LogInternal(ALevel, Msg, Args, '', False);
end;

procedure TLogLogger.LogException(const Msg: string; E: Exception);
begin
  if IsEnabledFor(LOG_ERROR) then
    LogInternal(LOG_ERROR, Msg, [],
      E.ClassName + ': ' + E.Message, True);
end;

procedure TLogLogger.LogException(const Msg: string;
  const Args: array of string; E: Exception);
begin
  if IsEnabledFor(LOG_ERROR) then
    LogInternal(LOG_ERROR, Msg, Args,
      E.ClassName + ': ' + E.Message, True);
end;

procedure TLogLogger.Debug(const Msg: string);
begin
  Log(LOG_DEBUG, Msg);
end;

procedure TLogLogger.Debug(const Msg: string; const Args: array of string);
begin
  Log(LOG_DEBUG, Msg, Args);
end;

procedure TLogLogger.Info(const Msg: string);
begin
  Log(LOG_INFO, Msg);
end;

procedure TLogLogger.Info(const Msg: string; const Args: array of string);
begin
  Log(LOG_INFO, Msg, Args);
end;

procedure TLogLogger.Warning(const Msg: string);
begin
  Log(LOG_WARNING, Msg);
end;

procedure TLogLogger.Warning(const Msg: string; const Args: array of string);
begin
  Log(LOG_WARNING, Msg, Args);
end;

procedure TLogLogger.Error(const Msg: string);
begin
  Log(LOG_ERROR, Msg);
end;

procedure TLogLogger.Error(const Msg: string; const Args: array of string);
begin
  Log(LOG_ERROR, Msg, Args);
end;

procedure TLogLogger.Critical(const Msg: string);
begin
  Log(LOG_CRITICAL, Msg);
end;

procedure TLogLogger.Critical(const Msg: string; const Args: array of string);
begin
  Log(LOG_CRITICAL, Msg, Args);
end;

{ ---- manager / registry ---- }

function FindRegisteredLogger(const AName: string): TLogLogger;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FLoggerNames) do
    if FLoggerNames[I] = AName then
    begin
      Result := FLoggerObjs[I];
      Exit;
    end;
end;

procedure RegisterLogger(L: TLogLogger);
begin
  SetLength(FLoggerNames, Length(FLoggerNames) + 1);
  FLoggerNames[High(FLoggerNames)] := L.Name;
  SetLength(FLoggerObjs, Length(FLoggerObjs) + 1);
  FLoggerObjs[High(FLoggerObjs)] := L;
end;

function LogGetLogger(const AName: string): TLogLogger;
var
  L: TLogLogger;
  I: Integer;
  ParentName: string;
begin
  EnsureManager;
  if (AName = '') or (AName = 'root') then
    Exit(FRoot);
  L := FindRegisteredLogger(AName);
  if Assigned(L) then
    Exit(L);
  L := TLogLogger.Create(AName, LOG_NOTSET);
  RegisterLogger(L);
  I := 0;
  while I < Length(AName) do
  begin
    if AName[I + 1] = '.' then
      ParentName := Copy(AName, 1, I);
    Inc(I);
  end;
  if ParentName = '' then
    L.Parent := FRoot
  else
  begin
    { ParentName holds the text before the last dot }
    L.Parent := LogGetLogger(ParentName);
  end;
  Result := L;
end;

function LogGetLogger: TLogLogger;
begin
  Result := LogGetLogger('');
end;

function LogRootLogger: TLogLogger;
begin
  EnsureManager;
  Result := FRoot;
end;

function LogLastResort: TLogHandler;
begin
  EnsureManager;
  Result := FLastResortHandler;
end;

procedure LogSetLastResort(H: TLogHandler);
begin
  FLastResortHandler := H;
end;

procedure LogDisable(ALevel: Integer);
begin
  FDisableLevel := LogCheckLevel(ALevel);
end;

procedure LogDisable(const LevelName: string);
begin
  FDisableLevel := LogCheckLevel(LevelName);
end;

procedure LogShutdown;
var
  I: Integer;
begin
  for I := High(FAllHandlers) downto 0 do
  begin
    if Assigned(FAllHandlers[I]) then
    begin
      try
        FAllHandlers[I].Flush;
      except
        { CPython shutdown ignores handler errors }
      end;
      try
        FAllHandlers[I].CloseHandle;
      except
      end;
    end;
  end;
end;

procedure EnsureManager;
begin
  if FManagerReady then
    Exit;
  FManagerReady := True;
  EnsureLevelMaps;
  FStartEpoch := NowEpochSeconds;
  FDisableLevel := 0;
  FRoot := TLogLogger.Create('root', LOG_WARNING);
  RegisterLogger(FRoot);
  FDefaultFormatter := TLogFormatter.Create('', '', '%', True);
  FLastResortHandler := TLogStreamHandler.Create(nil);
  FLastResortHandler.SetLevel(LOG_WARNING);
end;

{ ---- basicConfig ---- }

function LogBasicConfigDefault: TLogBasicConfig;
begin
  Result := Default(TLogBasicConfig);
  Result.Filename := '';
  Result.FileMode := 'a';
  Result.FormatStr := '';
  Result.DateFmt := '';
  Result.Style := '%';
  Result.Level := 0;
  Result.HasLevel := False;
  Result.Stream := nil;
  Result.HasStream := False;
  Result.Handlers := nil;
  Result.Force := False;
end;

function LogBasicConfig(const Cfg: TLogBasicConfig): Boolean;
var
  Root: TLogLogger;
  HList: array of TLogHandler;
  H: TLogHandler;
  Fmt: TLogFormatter;
  Style: Char;
  I: Integer;
begin
  EnsureManager;
  Root := FRoot;
  if Cfg.Force then
  begin
    while Length(Root.FHandlers) > 0 do
    begin
      H := Root.FHandlers[High(Root.FHandlers)];
      Root.RemoveHandler(H);
      H.CloseHandle;
    end;
  end;
  if Length(Root.FHandlers) <> 0 then
    Exit(False);
  Style := Cfg.Style;
  if Style = #0 then
    Style := '%';
  if Length(Cfg.Handlers) > 0 then
  begin
    if Cfg.HasStream or (Cfg.Filename <> '') then
      raise ELoggingError.Create(
        '''stream'' or ''filename'' should not be specified together with ''handlers''');
    SetLength(HList, Length(Cfg.Handlers));
    for I := 0 to High(Cfg.Handlers) do
      HList[I] := Cfg.Handlers[I];
  end
  else
  begin
    if Cfg.HasStream and (Cfg.Filename <> '') then
      raise ELoggingError.Create(
        '''stream'' and ''filename'' should not be specified together');
    if Cfg.Filename <> '' then
      H := TLogFileHandler.Create(Cfg.Filename,
        Cfg.FileMode, False)
    else if Cfg.HasStream then
      H := TLogStreamHandler.Create(Cfg.Stream)
    else
      H := TLogStreamHandler.Create(nil);
    SetLength(HList, 1);
    HList[0] := H;
  end;
  if not (Style in ['%', '{', '$']) then
    raise ELoggingError.Create('Style must be one of: %,{,$');
  if Cfg.FormatStr <> '' then
    Fmt := TLogFormatter.Create(Cfg.FormatStr, Cfg.DateFmt, Style, True)
  else
    Fmt := TLogFormatter.Create(StyleBasicFormat(Style), Cfg.DateFmt,
      Style, True);
  for I := 0 to High(HList) do
  begin
    if not Assigned(HList[I].FormatterObj) then
      HList[I].SetFormatter(Fmt);
    Root.AddHandler(HList[I]);
  end;
  if Cfg.HasLevel then
    Root.SetLevel(Cfg.Level);
  Result := True;
end;

{ ---- root delegation ---- }

procedure RootEnsureConfig;
begin
  EnsureManager;
  if Length(FRoot.FHandlers) = 0 then
    LogBasicConfig(LogBasicConfigDefault);
end;

procedure LogRootDebug(const Msg: string);
begin
  RootEnsureConfig;
  FRoot.Debug(Msg);
end;

procedure LogRootDebug(const Msg: string; const Args: array of string);
begin
  RootEnsureConfig;
  FRoot.Debug(Msg, Args);
end;

procedure LogRootInfo(const Msg: string);
begin
  RootEnsureConfig;
  FRoot.Info(Msg);
end;

procedure LogRootInfo(const Msg: string; const Args: array of string);
begin
  RootEnsureConfig;
  FRoot.Info(Msg, Args);
end;

procedure LogRootWarning(const Msg: string);
begin
  RootEnsureConfig;
  FRoot.Warning(Msg);
end;

procedure LogRootWarning(const Msg: string; const Args: array of string);
begin
  RootEnsureConfig;
  FRoot.Warning(Msg, Args);
end;

procedure LogRootError(const Msg: string);
begin
  RootEnsureConfig;
  FRoot.Error(Msg);
end;

procedure LogRootError(const Msg: string; const Args: array of string);
begin
  RootEnsureConfig;
  FRoot.Error(Msg, Args);
end;

procedure LogRootCritical(const Msg: string);
begin
  RootEnsureConfig;
  FRoot.Critical(Msg);
end;

procedure LogRootCritical(const Msg: string; const Args: array of string);
begin
  RootEnsureConfig;
  FRoot.Critical(Msg, Args);
end;

procedure LogRootLog(ALevel: Integer; const Msg: string);
begin
  RootEnsureConfig;
  FRoot.Log(ALevel, Msg);
end;

procedure LogRootLog(ALevel: Integer; const Msg: string;
  const Args: array of string);
begin
  RootEnsureConfig;
  FRoot.Log(ALevel, Msg, Args);
end;

initialization
  EnsureLevelMaps;
  EnsureManager;

end.
