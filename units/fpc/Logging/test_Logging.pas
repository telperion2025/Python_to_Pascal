program test_Logging;

{ Console test runner for Logging. Expected strings verified against
  real CPython 3.12 logging on 2026-12-10 (formatter differential:
  273 cases over fixed records incl. exact half-even float
  formatting, 0 mismatches; hierarchy/handler/basicConfig behaviours
  mirrored from CPython probe runs). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Logging;

{$IFDEF UNIX}
function c_setenv(Name, Value: PAnsiChar; Overwrite: Integer): Integer;
  cdecl; external 'c' name 'setenv';
{$ENDIF}

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

procedure CheckInt(Expected, Actual: Integer; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected %d, got %d)', [Expected, Actual]));
end;

function FixedRecord(const Msg: string; const Args: array of string;
  ALevel: Integer = LOG_INFO): TLogRecord;
begin
  Result := LogMakeRecord('test', ALevel, '/x/y/mod.py', 42, Msg, Args, 'run');
  Result.Created := 1700000000.123;
  Result.Msecs := 123.0;
  Result.RelativeCreated := 4567.89;
  Result.ThreadId := 987654321;
  Result.ThreadName := 'MainThread';
  Result.ProcessId := 4242;
  Result.ProcessName := 'MainProcess';
end;

function FmtText(const FmtStr, DateFmt: string; Style: Char;
  var Rec: TLogRecord): string;
var
  F: TLogFormatter;
begin
  F := TLogFormatter.Create(FmtStr, DateFmt, Style, True);
  try
    Result := F.FormatRecord(Rec);
  finally
    F.Free;
  end;
end;

function NewCapture(const FmtStr: string): TLogCaptureHandler;
begin
  Result := TLogCaptureHandler.Create;
  Result.SetFormatter(TLogFormatter.Create(FmtStr, '', '%', True));
end;

type
  TReentrantCapture = class(TLogCaptureHandler)
    Target: TLogLogger;
    Fired: Boolean;
    procedure Emit(var Rec: TLogRecord); override;
  end;

procedure TReentrantCapture.Emit(var Rec: TLogRecord);
begin
  inherited Emit(Rec);
  if not Fired then
  begin
    Fired := True;
    Target.Info('inner');
  end;
end;

var
  Rec: TLogRecord;
  F: TLogFormatter;
  Raised: Boolean;
  Msg: string;
  Root, LA, LB, L: TLogLogger;
  Cap, Cap2, Cap3, CapF, CapM, CapE, CapB, InnerCap: TLogCaptureHandler;
  ReCap: TReentrantCapture;
  Filt: TLogFilterRec;
  MemH: TLogMemoryHandler;
  NullH: TLogNullHandler;
  StreamH: TLogStreamHandler;
  FileH: TLogFileHandler;
  MemStream: TMemoryStream;
  Buf: string;
  Lines: TStringList;
  Path: string;
  Cfg: TLogBasicConfig;
  Sep: Char;

begin
  PassCount := 0;
  FailCount := 0;

  { ---- levels ---- }
  CheckInt(50, LOG_CRITICAL, 'level critical golden');
  CheckInt(10, LOG_DEBUG, 'level debug golden');
  CheckStr('INFO', LogGetLevelName(LOG_INFO), 'getLevelName int golden');
  CheckInt(LOG_INFO, LogGetLevelName('INFO'), 'getLevelName str golden');
  CheckInt(LOG_WARNING, LogGetLevelName('WARN'), 'WARN alias golden');
  CheckInt(LOG_CRITICAL, LogGetLevelName('FATAL'), 'FATAL alias golden');
  CheckStr('Level 15', LogGetLevelName(15), 'unknown level name golden');
  LogAddLevelName(15, 'NOTICE');
  CheckStr('NOTICE', LogGetLevelName(15), 'addLevelName golden');
  CheckInt(15, LogGetLevelName('NOTICE'), 'addLevelName reverse golden');
  Raised := False; Msg := '';
  try
    LogCheckLevel('NOPE');
  except
    on Ex: ELoggingError do begin Raised := True; Msg := Ex.Message; end;
  end;
  Check(Raised and (Msg = 'Unknown level: ''NOPE'''),
    'unknown level raises golden');

  { ---- records ---- }
  Rec := LogMakeRecord('nm', LOG_INFO, '/x/y/mod.py', 42, 'hello %s',
    ['world'], 'run');
  CheckStr('mod.py', Rec.Filename, 'record filename golden');
  CheckStr('mod', Rec.ModuleName, 'record module golden');
  CheckStr('INFO', Rec.LevelName, 'record levelname golden');
  CheckStr('<LogRecord: nm, 20, /x/y/mod.py, 42, "hello %s">',
    LogRecordRepr(Rec), 'record repr golden');
  CheckStr('hello world', LogRecordMessage(Rec), 'record message golden');
  Check((Rec.Created > 0) and (Rec.Msecs >= 0) and (Rec.Msecs < 1000) and
    (Rec.RelativeCreated >= 0), 'record timing fields sane');
  CheckStr('MainProcess', Rec.ProcessName, 'record processName golden');
  Raised := False;
  try
    Rec := LogMakeRecord('nm', LOG_INFO, '', 0, 'x %s %s', ['only'], '');
    LogRecordMessage(Rec);
  except
    on Ex: ELoggingError do
      Raised := Ex.Message = 'not enough arguments for format string';
  end;
  Check(Raised, 'record args shortage raises');

  { ---- formatter (%) ---- }
  Rec := FixedRecord('hello %s', ['world']);
  CheckStr('INFO:test:hello world',
    FmtText('%(levelname)s:%(name)s:%(message)s', '', '%', Rec),
    'format basic golden');
  Rec := FixedRecord('hello', []);
  CheckStr('INFO     hello',
    FmtText('%(levelname)-8s %(message)s', '', '%', Rec),
    'format left-justify golden');
  Rec := FixedRecord('hello', []);
{$IFDEF UNIX}
  c_setenv('TZ', 'UTC', 1);
{$ENDIF}
  CheckStr('2023-11-14 22:13:20,123',
    FmtText('%(asctime)s', '', '%', Rec), 'format asctime golden');
  CheckStr('2023/11/14 22:13:20',
    FmtText('%(asctime)s', '%Y/%m/%d %H:%M:%S', '%', Rec),
    'format asctime datefmt golden');
  Rec := FixedRecord('hello', []);
  CheckStr('1700000000.123 4567.89 123',
    FmtText('%(created).3f %(relativeCreated).2f %(msecs)d', '', '%', Rec),
    'format numeric fields golden');
  Rec := FixedRecord('x %.0f', ['2.5']);
  CheckStr('x 2', FmtText('%(message)s', '', '%', Rec),
    'format half-even rounding golden');
  Rec := FixedRecord('neg %.2f', ['-0.001']);
  CheckStr('neg -0.00', FmtText('%(message)s', '', '%', Rec),
    'format negative zero golden');
  Sep := FormatSettings.DecimalSeparator;
  try
    FormatSettings.DecimalSeparator := ',';
    Rec := FixedRecord('x %.2f', ['1.5']);
    CheckStr('x 1.50', FmtText('%(message)s', '', '%', Rec),
      'float parse is locale-invariant golden');
  finally
    FormatSettings.DecimalSeparator := Sep;
  end;
  Rec := FixedRecord('oops', []);
  Rec.ExcText := 'ValueError: preset';
  Rec.ExcTextIsNone := False;
  CheckStr('oops' + #10 + 'ValueError: preset',
    FmtText('%(message)s', '', '%', Rec), 'format exc_text golden');
  Raised := False; Msg := '';
  try
    Rec := FixedRecord('hello', []);
    FmtText('%(nope)s', '', '%', Rec);
  except
    on Ex: ELoggingError do begin Raised := True; Msg := Ex.Message; end;
  end;
  Check(Raised and (Msg = 'Formatting field not found in record: ''nope'''),
    'format missing field golden');
  Raised := False; Msg := '';
  try
    F := TLogFormatter.Create('plain', '', '%', True);
    F.Free;
  except
    on Ex: ELoggingError do begin Raised := True; Msg := Ex.Message; end;
  end;
  Check(Raised and (Msg = 'Invalid format ''plain'' for ''%'' style'),
    'format validate golden');

  { ---- formatter brace/template ---- }
  Rec := FixedRecord('hello', []);
  CheckStr('INFO:test:hello',
    FmtText('{levelname}:{name}:{message}', '', '{', Rec),
    'brace format golden');
  Rec := FixedRecord('hello', []);
  CheckStr('INFO     :hello',
    FmtText('{levelname:<9}:{message}', '', '{', Rec),
    'brace align golden');
  Rec := FixedRecord('hello', []);
  CheckStr('INFO:test:hello',
    FmtText('${levelname}:${name}:${message}', '', '$', Rec),
    'template format golden');

  { ---- hierarchy / propagation ---- }
  Root := LogRootLogger;
  CheckStr('root', Root.Name, 'root name golden');
  CheckInt(LOG_WARNING, Root.Level, 'root default level golden');
  LA := LogGetLogger('hier');
  LA.SetLevel(LOG_INFO);
  LB := LogGetLogger('hier.sub');
  Check(LB = LogGetLogger('hier.sub'), 'getLogger identity golden');
  Check(LB.Parent = LA, 'parent linkage golden');
  Check(LB.GetChild('x.y') = LogGetLogger('hier.sub.x.y'), 'getChild golden');
  CheckInt(LOG_INFO, LB.GetEffectiveLevel, 'effective level inherit golden');
  LA.SetLevel(LOG_NOTSET);
  CheckInt(LOG_WARNING, LB.GetEffectiveLevel, 'effective level root golden');
  LA.SetLevel(LOG_INFO);

  Cap := NewCapture('%(levelname)s:%(name)s:%(message)s');
  LB.AddHandler(Cap);
  LB.Info('one %s', ['x']);
  LB.Debug('dbg');
  LB.Warning('w');
  CheckInt(2, Length(Cap.Lines), 'level gating count golden');
  CheckStr('INFO:hier.sub:one x', Cap.Lines[0], 'capture info golden');
  CheckStr('WARNING:hier.sub:w', Cap.Lines[1], 'capture warning golden');

  Cap2 := NewCapture('%(levelname)s:%(name)s:%(message)s');
  LA.AddHandler(Cap2);
  LB.Info('two');
  CheckInt(3, Length(Cap.Lines), 'propagation child count golden');
  CheckInt(1, Length(Cap2.Lines), 'propagation parent count golden');
  CheckStr('INFO:hier.sub:two', Cap2.Lines[0], 'propagation line golden');
  LB.Propagate := False;
  LB.Info('three');
  CheckInt(4, Length(Cap.Lines), 'no-propagate child count golden');
  CheckInt(1, Length(Cap2.Lines), 'no-propagate parent count golden');
  LB.Propagate := True;
  LB.SetLevel(LOG_ERROR);
  LB.Warning('suppressed');
  CheckInt(4, Length(Cap.Lines), 'setLevel gate golden');
  LB.SetLevel(LOG_NOTSET);

  { handler level }
  Cap3 := NewCapture('%(levelname)s:%(name)s:%(message)s');
  Cap3.SetLevel(LOG_ERROR);
  L := LogGetLogger('hier.other');
  L.Propagate := False;
  L.AddHandler(Cap3);
  L.Info('no');
  L.Error('yes');
  CheckInt(1, Length(Cap3.Lines), 'handler level count golden');
  CheckStr('ERROR:hier.other:yes', Cap3.Lines[0], 'handler level line golden');

  { filter }
  CapF := NewCapture('%(levelname)s:%(name)s:%(message)s');
  Filt.Name := 'hier.sub';
  CapF.AddFilter(Filt);
  LA.AddHandler(CapF);
  L := LogGetLogger('hier.subdeep');
  L.Propagate := True;
  L.Info('blocked');
  CheckInt(0, Length(CapF.Lines), 'filter blocks sibling golden');
  L := LogGetLogger('hier.sub.x');
  L.Info('allowed');
  CheckInt(1, Length(CapF.Lines), 'filter allows child golden');
  CheckStr('INFO:hier.sub.x:allowed', CapF.Lines[0], 'filter line golden');

  { disabled logger / global disable }
  LB.Disabled := True;
  LB.Error('hidden');
  CheckInt(5, Length(Cap.Lines), 'disabled logger suppresses golden');
  CheckInt(3, Length(Cap2.Lines), 'disabled logger suppresses parent golden');
  LB.Disabled := False;
  LogDisable(LOG_WARNING);
  Check(not LB.IsEnabledFor(LOG_WARNING), 'global disable warning golden');
  Check(LB.IsEnabledFor(LOG_ERROR), 'global disable error passes golden');
  LogDisable(LOG_NOTSET);
  Check(LB.IsEnabledFor(LOG_WARNING), 'global disable reset golden');

  { ---- memory handler ---- }
  CapM := NewCapture('%(levelname)s:%(name)s:%(message)s');
  MemH := TLogMemoryHandler.Create(2, LOG_ERROR, CapM, True);
  L := LogGetLogger('memtest');
  L.SetLevel(LOG_DEBUG);
  L.Propagate := False;
  L.AddHandler(MemH);
  L.Info('m1');
  CheckInt(0, Length(CapM.Lines), 'memory buffers golden');
  CheckInt(1, MemH.BufferedCount, 'memory buffered count golden');
  L.Info('m2');
  CheckInt(2, Length(CapM.Lines), 'memory capacity flush golden');
  L.Info('m3');
  L.Error('m4');
  CheckInt(4, Length(CapM.Lines), 'memory level flush golden');
  CheckStr('ERROR:memtest:m4', CapM.Lines[3], 'memory flush order golden');

  { ---- null handler ---- }
  NullH := TLogNullHandler.Create;
  L := LogGetLogger('nulltest');
  L.SetLevel(LOG_DEBUG);
  L.Propagate := False;
  L.AddHandler(NullH);
  L.Debug('nothing');
  Check(L.HasHandlers, 'null handler hasHandlers golden');

  { ---- exception logging ---- }
  CapE := NewCapture('%(message)s');
  L := LogGetLogger('exctest');
  L.Propagate := False;
  L.AddHandler(CapE);
  try
    raise ELoggingError.Create('bad');
  except
    on Ex: Exception do
      L.LogException('oops', Ex);
  end;
  CheckStr('oops' + #10 + 'ELoggingError: bad', CapE.Lines[0],
    'exception format golden');

  { ---- stream handler ---- }
  MemStream := TMemoryStream.Create;
  StreamH := TLogStreamHandler.Create(MemStream);
  StreamH.SetFormatter(TLogFormatter.Create('%(message)s', '', '%', True));
  L := LogGetLogger('streamtest');
  L.SetLevel(LOG_INFO);
  L.Propagate := False;
  L.AddHandler(StreamH);
  L.Info('hello');
  MemStream.Position := 0;
  SetLength(Buf, MemStream.Size);
  if MemStream.Size > 0 then
    MemStream.Read(Buf[1], MemStream.Size);
  CheckStr('hello' + #10, Buf, 'stream handler golden');
  MemStream.Free;

  { ---- file handler ---- }
  Path := IncludeTrailingPathDelimiter(GetTempDir) +
    'logging_test_fixture.log';
  DeleteFile(Path);
  FileH := TLogFileHandler.Create(Path, 'w', False);
  FileH.SetFormatter(TLogFormatter.Create('%(message)s', '', '%', True));
  L := LogGetLogger('filetest');
  L.SetLevel(LOG_INFO);
  L.Propagate := False;
  L.AddHandler(FileH);
  L.Info('line1');
  L.Info('line2');
  FileH.CloseHandle;
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(Path);
    CheckInt(2, Lines.Count, 'file handler line count golden');
    CheckStr('line2', Lines[1], 'file handler content golden');
  finally
    Lines.Free;
  end;
  DeleteFile(Path);

  { ---- re-entrant logging under the recursive lock ---- }
  ReCap := TReentrantCapture.Create;
  ReCap.SetFormatter(TLogFormatter.Create(
    '%(levelname)s:%(name)s:%(message)s', '', '%', True));
  ReCap.Fired := False;
  InnerCap := NewCapture('%(levelname)s:%(name)s:%(message)s');
  L := LogGetLogger('reentrant');
  L.SetLevel(LOG_INFO);
  L.Propagate := False;
  L.AddHandler(ReCap);
  ReCap.Target := LogGetLogger('reentrant.inner');
  ReCap.Target.SetLevel(LOG_INFO);
  ReCap.Target.Propagate := False;
  ReCap.Target.AddHandler(InnerCap);
  L.Info('outer');
  CheckInt(1, Length(ReCap.Lines), 'reentrant outer captured golden');
  CheckInt(1, Length(InnerCap.Lines), 'reentrant inner captured golden');
  CheckStr('INFO:reentrant.inner:inner', InnerCap.Lines[0],
    'reentrant inner line golden');

  { ---- basicConfig (last: reconfigures root) ---- }
  Cfg := LogBasicConfigDefault;
  Cfg.Level := LOG_DEBUG;
  Cfg.HasLevel := True;
  Cfg.Force := True;
  CapB := TLogCaptureHandler.Create;
  SetLength(Cfg.Handlers, 1);
  Cfg.Handlers[0] := CapB;
  Check(LogBasicConfig(Cfg), 'basicConfig applies golden');
  Check(not LogBasicConfig(LogBasicConfigDefault),
    'basicConfig second call no-op golden');
  LogRootWarning('rootmsg');
  CheckInt(1, Length(CapB.Lines), 'basicConfig root capture count golden');
  CheckStr('WARNING:root:rootmsg', CapB.Lines[0],
    'basicConfig root capture golden');
  MemStream := TMemoryStream.Create;
  Cfg := LogBasicConfigDefault;
  Cfg.Force := True;
  Cfg.HasStream := True;
  Cfg.Stream := MemStream;
  Cfg.FormatStr := '%(message)s';
  Check(LogBasicConfig(Cfg), 'basicConfig force stream golden');
  LogRootInfo('streamed');
  MemStream.Position := 0;
  SetLength(Buf, MemStream.Size);
  if MemStream.Size > 0 then
    MemStream.Read(Buf[1], MemStream.Size);
  CheckStr('streamed' + #10, Buf, 'basicConfig stream content golden');
  MemStream.Free;

  LogShutdown;
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
