program test_LoggingConfig;

{ Console test runner for LoggingConfig.

  logging_config_goldens.inc holds sessions recorded from real CPython
  3.12.13 Lib/logging/config.py by src/logging_config_goldens.py:
  dictConfig and fileConfig of random and hand-written configurations,
  with their errors, then log calls, dumps of the logger tree, the
  captured stdout and stderr and the files written. This runner plays
  each session in a fresh directory the way the generator plays it
  against CPython, with the generator's "cfgtest" module registered.
  Exits 0 on success, 1 on failure. LCCASE=<n> runs one golden. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, Json, StringX, Logging, LoggingHandlers,
  LoggingConfig;

{$I logging_config_goldens.inc}

var
  PassCount, FailCount: Integer;
  RootDir: string;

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
  Check(Expected = Actual, What +
    Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function Split(const S: string; Sep: Char): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start);
      Inc(N);
      Start := I + 1;
    end;
end;

function BoolRepr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

{ 'E:<class>:<str>' and ' <- <class>:<str>' for each __cause__ }
function ErrChain(E: Exception): string;
var
  C: Exception;
begin
  Result := 'E:' + LogPyTypeOf(E) + ':' + E.Message;
  if E is ELoggingError then
    C := ELoggingError(E).Cause
  else
    C := nil;
  while C <> nil do
  begin
    Result := Result + ' <- ' + LogPyTypeOf(C) + ':' + C.Message;
    if C is ELoggingError then
      C := ELoggingError(C).Cause
    else
      C := nil;
  end;
end;

{ ---- files ---- }

function ReadBytes(const Path: string): string;
var
  F: TFileStream;
begin
  F := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    if F.Size > 0 then
      F.ReadBuffer(Result[1], F.Size);
  finally
    F.Free;
  end;
end;

procedure WriteBytes(const Path, Data: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Path, fmCreate);
  try
    if Data <> '' then
      F.WriteBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
end;

function ListDir(const Dir: string): TStringArray;
var
  SR: TSearchRec;
  N, I, J: Integer;
  T: string;
begin
  Result := nil;
  N := 0;
  if FindFirst(IncludeTrailingPathDelimiter(Dir) + AllFilesMask,
    faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
      begin
        SetLength(Result, N + 1);
        Result[N] := SR.Name;
        Inc(N);
      end;
    until FindNext(SR) <> 0;
    SysUtils.FindClose(SR);
  end;
  for I := 1 to N - 1 do
  begin
    T := Result[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(Result[J], T) > 0) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := T;
  end;
end;

procedure RemoveTree(const Dir: string);
var
  Names: TStringArray;
  I: Integer;
  P: string;
begin
  Names := ListDir(Dir);
  for I := 0 to High(Names) do
  begin
    P := IncludeTrailingPathDelimiter(Dir) + Names[I];
    if DirectoryExists(P) then
      RemoveTree(P)
    else
      SysUtils.DeleteFile(P);
  end;
  RemoveDir(Dir);
end;

function Listing(const Dir: string): string;
var
  Names: TStringArray;
  I, N: Integer;
begin
  Result := 'LS:';
  Names := ListDir(Dir);
  N := 0;
  for I := 0 to High(Names) do
  begin
    if Names[I] = 'log.ini' then
      Continue;
    if N > 0 then
      Result := Result + ';';
    Inc(N);
    Result := Result + Names[I] + '=' +
      PythonReprStr(ReadBytes(Dir + '/' + Names[I]));
  end;
end;

{ ---- the clock and the call site (logging_goldens.py) ---- }

var
  ScTick: Integer;

function FakeTime: Double;
begin
  { a Double sum: the constants alone would be added as Singles }
  Result := Double(1700000000.0) + Double(0.125) * ScTick;
  Inc(ScTick);
end;

function FakeFindCaller(StackInfo: Boolean;
  StackLevel: Integer): TLogCallerInfo;
begin
  Result.Filename := '/src/app.py';
  Result.Lineno := 7 + StackLevel - 1;
  Result.FuncName := 'main';
  Result.StackInfoIsNone := not StackInfo;
  if StackInfo then
    Result.StackInfo := 'Stack (most recent call last):'#10 +
      '  File "/src/app.py", line 7, in main'
  else
    Result.StackInfo := '';
end;

{ ---- the cfgtest module ---- }

type
  { cfgtest.TagFilter: sets record.tag }
  TTagFilter = class(TLogFilter)
  public
    Tag: TJsonValue;
    function Filter(var Rec: TLogRecord;
      var NewRec: TLogRecord): TLogFilterVerdict; override;
  end;

  { cfgtest.OldHandler: a StreamHandler whose argument is 'strm'; named
    TLog... so that its repr() says OldHandler }
  TLogOldHandler = class(TLogStreamHandler);

function TTagFilter.Filter(var Rec: TLogRecord;
  var NewRec: TLogRecord): TLogFilterVerdict;
begin
  LogRecordSetAttr(Rec, 'tag', Tag);
  Result := lfvAccept;
end;

var
  ScStdout: TStringStream;

function OptStr(V: TLogCfgValue; const Default: string): string;
begin
  if (V = nil) or (V.Kind = lcNone) then
    Result := Default
  else if V.Kind = lcStr then
    Result := V.S
  else
    raise ELoggingError.CreatePy('TypeError', 'can only concatenate str');
end;

function OwnFormatter(F: TLogFormatter): TLogFormatter;
begin
  LogOwn(F);
  Result := F;
end;

function CfgFmtFactory(const A, Extra: TLogCfgValueArray): TLogCfgValue;
var
  Fmt: string;
begin
  Fmt := OptStr(A[0], '');
  if Fmt = '' then
    Fmt := '%(message)s';
  Result := LogCfgObject(TLogFormatter.Create(OptStr(A[1], '') + Fmt));
end;

function CfgTagFilter(const A, Extra: TLogCfgValueArray): TLogCfgValue;
var
  F: TTagFilter;
begin
  F := TTagFilter.Create('');
  if A[0] = nil then
    F.Tag := JsonString('T')
  else
    F.Tag := LogCfgToJson(A[0]);
  Result := LogCfgObject(F);
end;

function CfgMakeHandler(const A, Extra: TLogCfgValueArray): TLogCfgValue;
var
  H: TLogStreamHandler;
begin
  H := TLogStreamHandler.CreateStream(ScStdout);
  H.StreamName := '';
  H.SetFormatter(OwnFormatter(TLogFormatter.Create(OptStr(A[0], '') +
    '%(message)s')));
  Result := LogCfgObject(H);
end;

function CfgOldHandler(const A, Extra: TLogCfgValueArray): TLogCfgValue;
var
  H: TLogStreamHandler;
begin
  if (A[0] = nil) or (A[0].Kind = lcNone) then
    H := TLogOldHandler.Create(LOG_NOTSET)
  else
    H := TLogOldHandler.CreateStream(ScStdout);
  H.StreamName := '';
  Result := LogCfgObject(H);
end;

function CfgMakeQueue(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  Result := LogCfgObject(TLogQueue.Create(0, True));
end;

procedure RegisterCfgTest;
begin
  LogConfigRegisterModule('cfgtest', False);
  LogConfigRegister('cfgtest.fmt_factory', LogConfigCallable('fmt_factory',
    'fmt_factory', ['fmt', 'prefix'], 0, [], False, False, nil,
    @CfgFmtFactory));
  LogConfigRegister('cfgtest.TagFilter', LogConfigCallable('TagFilter',
    'TagFilter.__init__', ['tag'], 0, [], False, True, TTagFilter,
    @CfgTagFilter));
  LogConfigRegister('cfgtest.make_handler', LogConfigCallable('make_handler',
    'make_handler', ['prefix'], 0, [], False, False, nil, @CfgMakeHandler));
  LogConfigRegister('cfgtest.OldHandler', LogConfigCallable('OldHandler',
    'OldHandler.__init__', ['strm'], 0, [], False, True, TLogOldHandler,
    @CfgOldHandler));
  LogConfigRegister('cfgtest.make_queue', LogConfigCallable('make_queue',
    'make_queue', [], 0, [], False, False, nil, @CfgMakeQueue));
  LogConfigRegister('cfgtest.LIMIT', LogCfgInt(3));
end;

{ ---- sessions ---- }

var
  ScDir: string;
  ScOut: TStringList;
  ScStderr: TStringStream;
  ScPre: array of TLogHandler;

function Subst(const S: string): string;
begin
  Result := StringReplace(S, '@D@', ScDir, [rfReplaceAll]);
end;

procedure SubstTree(V: TLogCfgValue);
var
  I: Integer;
begin
  if V.Kind = lcStr then
    V.S := Subst(V.S);
  for I := 0 to High(V.Items) do
    SubstTree(V.Items[I]);
  for I := 0 to High(V.Vals) do
    SubstTree(V.Vals[I]);
end;

{ asctime in UTC, as the generator runs with TZ=UTC }
procedure UseGmTime(H: TLogHandler);
var
  I: Integer;
begin
  if H = nil then
    Exit;
  if H.Formatter <> nil then
    H.Formatter.Converter := @LogGmTime;
  if (H is TLogMemoryHandler) and (TLogMemoryHandler(H).Target <> H) then
    UseGmTime(TLogMemoryHandler(H).Target);
  if (H is TLogQueueHandler) and (TLogQueueHandler(H).Listener <> nil) then
    with TLogQueueHandler(H).Listener do
      for I := 0 to High(Handlers) do
        UseGmTime(Handlers[I]);
end;

procedure UseGmTimeAll;
var
  M: TLogManager;
  I, J: Integer;
  L: TLogLogger;
begin
  for J := 0 to High(LogRoot.Handlers) do
    UseGmTime(LogRoot.Handlers[J]);
  M := LogManager;
  for I := 0 to High(M.LoggerDictObjs) do
    if M.LoggerDictObjs[I] is TLogLogger then
    begin
      L := TLogLogger(M.LoggerDictObjs[I]);
      for J := 0 to High(L.Handlers) do
        UseGmTime(L.Handlers[J]);
    end;
end;

function HExtra(H: TLogHandler): string;
var
  F: TLogFormatter;
  L: TLogQueueListener;
  I: Integer;
  M: TLogMemoryHandler;
begin
  Result := '/' + H.Name;
  if H.Name = '' then
    Result := '/None';
  if H.Formatter <> nil then
  begin
    F := H.Formatter;
    Result := Result + '/f=' + PythonReprStr(F.Fmt);
    if F.DateFmt <> '' then
      Result := Result + ',d=' + PythonReprStr(F.DateFmt);
  end;
  Result := Result + '/nf=' + IntToStr(Length(H.Filters));
  if H is TLogMemoryHandler then
  begin
    M := TLogMemoryHandler(H);
    if M.Target <> nil then
      Result := Result + '/t=' + M.Target.Name
    else
      Result := Result + '/t=None';
    Result := Result + ',c=' + IntToStr(M.Capacity) + ',l=' +
      IntToStr(M.FlushLevel);
  end;
  if (H is TLogQueueHandler) and (TLogQueueHandler(H).Listener <> nil) then
  begin
    L := TLogQueueHandler(H).Listener;
    Result := Result + '/L=';
    for I := 0 to High(L.Handlers) do
    begin
      if I > 0 then
        Result := Result + ',';
      Result := Result + L.Handlers[I].Name;
    end;
    Result := Result + ',' + BoolRepr(L.RespectHandlerLevel);
  end;
  if H is TLogStreamHandler then
    Result := Result + '/term=' + PythonReprStr(TLogStreamHandler(H).Terminator);
end;

function LoggerDump(const Name: string; L: TLogLogger): string;
var
  I: Integer;
begin
  Result := Name + ':' + IntToStr(L.Level) + ':' + BoolRepr(L.Propagate) +
    ':' + BoolRepr(L.Disabled) + ':[';
  for I := 0 to High(L.Handlers) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + L.Handlers[I].Repr + HExtra(L.Handlers[I]);
  end;
  Result := Result + ']:' + IntToStr(Length(L.Filters));
end;

function Dump: string;
var
  M: TLogManager;
  Names: TStringArray;
  I, J: Integer;
  T: string;
  O: TObject;
begin
  M := LogManager;
  Names := Copy(M.LoggerDictNames);
  for I := 1 to High(Names) do
  begin
    T := Names[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(Names[J], T) > 0) do
    begin
      Names[J + 1] := Names[J];
      Dec(J);
    end;
    Names[J + 1] := T;
  end;
  Result := 'D:' + LoggerDump('root', LogRoot);
  for I := 0 to High(Names) do
  begin
    O := nil;
    for J := 0 to High(M.LoggerDictNames) do
      if M.LoggerDictNames[J] = Names[I] then
        O := M.LoggerDictObjs[J];
    if O is TLogLogger then
      Result := Result + ' | ' + LoggerDump(Names[I], TLogLogger(O))
    else
      Result := Result + ' | ' + Names[I] + ':ph';
  end;
end;

function JStrs(const V: TJsonValue): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(V.Items) do
    Result[I] := V.Items[I].StringValue;
end;

procedure RunOp(const Op: TJsonValue);
var
  K, Path: string;
  I: Integer;
  L: TLogLogger;
  H: TLogStreamHandler;
  V: TLogCfgValue;
  DNames, DVals: TStringArray;
  Args: TJsonValue;
  LH: TLogHandler;
begin
  K := Op.Items[0].StringValue;
  if K = 'pre' then
  begin
    for I := 0 to High(Op.Items[1].Items) do
    begin
      L := LogGetLogger(Op.Items[1].Items[I].StringValue);
      if Op.Items[2].IntValue <> 0 then
      begin
        H := TLogStreamHandler.CreateStream(ScStdout);
        H.StreamName := '';
        H.Name := 'pre_' + Op.Items[1].Items[I].StringValue;
        SetLength(ScPre, Length(ScPre) + 1);
        ScPre[High(ScPre)] := H;
        L.AddHandler(H);
        L.SetLevel(Op.Items[2].IntValue);
      end;
    end;
  end
  else if K = 'dict' then
  begin
    V := LogCfgFromJson(Op.Items[1]);
    SubstTree(V);
    LogDictConfig(V);
    UseGmTimeAll;
    ScOut.Add('OK');
  end
  else if K = 'file' then
  begin
    Path := ScDir + '/log.ini';
    WriteBytes(Path, Subst(Op.Items[1].StringValue));
    DNames := nil;
    DVals := nil;
    if Op.Items[3].Kind <> jkNull then
    begin
      DNames := Op.Items[3].Keys;
      SetLength(DVals, Length(DNames));
      for I := 0 to High(DNames) do
        DVals[I] := Subst(Op.Items[3].Values[I].StringValue);
    end;
    if Op.Items[2].Kind <> jkNull then
      LogFileConfig(Path, DNames, DVals, Op.Items[2].BoolValue)
    else
      LogFileConfig(Path, DNames, DVals);
    UseGmTimeAll;
    ScOut.Add('OK');
  end
  else if K = 'fileerr' then
  begin
    Path := ScDir + '/' + Op.Items[1].StringValue;
    if Op.Items[1].StringValue = 'empty.ini' then
      WriteBytes(Path, '');
    LogFileConfig(Path);
  end
  else if K = 'log' then
  begin
    if Op.Items[1].StringValue = 'root' then
      L := LogRoot
    else
      L := LogGetLogger(Op.Items[1].StringValue);
    Args := PyTuple(Op.Items[4].Items);
    if L.IsEnabledFor(Op.Items[2].IntValue) then
      L.DoLog(Op.Items[2].IntValue, Op.Items[3].StringValue, Args, LogKw);
  end
  else if K = 'dump' then
    ScOut.Add(Dump)
  else if (K = 'lstart') or (K = 'lstop') then
  begin
    LH := LogGetHandlerByName(Op.Items[1].StringValue);
    if LH = nil then
      raise ELoggingError.CreatePy('AttributeError',
        '''NoneType'' object has no attribute ''listener''');
    if not (LH is TLogQueueHandler) then
      raise ELoggingError.CreatePy('AttributeError', '''' +
        LogPyClassName(LH) + ''' object has no attribute ''listener''');
    if TLogQueueHandler(LH).Listener = nil then
      raise ELoggingError.CreatePy('AttributeError',
        '''NoneType'' object has no attribute ''' +
        Copy(K, 2, MaxInt) + '''');
    if K = 'lstart' then
      TLogQueueHandler(LH).Listener.Start
    else
      TLogQueueHandler(LH).Listener.Stop;
  end
  else if K = 'valid' then
    ScOut.Add('V:' + BoolRepr(LogConfigValidIdent(Op.Items[1].StringValue)))
  else
    raise Exception.Create('unknown op ' + K);
end;

var
  ScSeq: Integer = 0;

procedure RunScn(const C: TJsonValue; const Expected: string;
  const What: string);
var
  Ops: TJsonValue;
  I: Integer;
  Got: string;
  {$IFDEF WINDOWS}
  Esc: string;
  {$ENDIF}
begin
  LogResetForTests;
  Inc(ScSeq);
  ScDir := StringReplace(IncludeTrailingPathDelimiter(RootDir) + 'scn' +
    IntToStr(ScSeq), '\', '/', [rfReplaceAll]);
  ForceDirectories(ScDir);
  ScTick := 0;
  ScStderr := TStringStream.Create('');
  ScStdout := TStringStream.Create('');
  LogStderr := ScStderr;
  LogConfigStdout := ScStdout;
  LogTimeHook := @FakeTime;
  LogFindCallerHook := @FakeFindCaller;
  ScOut := TStringList.Create;
  ScPre := nil;
  try
    Ops := JsonGet(C, 'ops');
    for I := 0 to High(Ops.Items) do
      try
        RunOp(Ops.Items[I]);
      except
        on E: Exception do
          ScOut.Add(ErrChain(E));
      end;
    LogShutdown;
    ScOut.Add('stdout=' + PythonReprStr(ScStdout.DataString));
    ScOut.Add(Listing(ScDir));
    ScOut.Add('stderr=' + PythonReprStr(ScStderr.DataString));
    Got := '';
    for I := 0 to ScOut.Count - 1 do
    begin
      if I > 0 then
        Got := Got + #10;
      Got := Got + ScOut[I];
    end;
    Got := StringReplace(Got, ScDir, '<D>', [rfReplaceAll]);
    {$IFDEF WINDOWS}
    { handlers keep absolute paths with backslashes, which repr() doubles
      once or twice }
    Esc := StringReplace(ScDir, '/', '\', [rfReplaceAll]);
    for I := 0 to 2 do
    begin
      if I > 0 then
        Esc := StringReplace(Esc, '\', '\\', [rfReplaceAll]);
      Got := StringReplace(Got, Esc, '<D>', [rfReplaceAll]);
    end;
    Got := StringReplace(Got, '<D>\\\\', '<D>/', [rfReplaceAll]);
    Got := StringReplace(Got, '<D>\\', '<D>/', [rfReplaceAll]);
    Got := StringReplace(Got, '<D>\', '<D>/', [rfReplaceAll]);
    {$ENDIF}
  finally
    ScOut.Free;
    LogClearExistingHandlers;
    LogResetForTests;
    LogFreeOwnedForTests;
    for I := 0 to High(ScPre) do
      ScPre[I].Free;
    ScPre := nil;
    LogConfigStdout := nil;
    ScStdout.Free;
    ScStderr.Free;
    RemoveTree(ScDir);
  end;
  CheckStr(Expected, Got, What);
end;

procedure RunGolden(N: Integer);
var
  Parts: TStringArray;
  C: TJsonValue;
begin
  Parts := Split(LcGoldens[N], #1);
  C := JsonParse(Parts[1]);
  RunScn(C, Parts[2], 'golden ' + IntToStr(N) + ' ' + Parts[1]);
end;

{ ---- hand-written checks ---- }

procedure TestManual;
begin
  { valid_ident }
  Check(LogConfigValidIdent('abc'), 'valid_ident abc');
  try
    LogConfigValidIdent('1x');
    Check(False, 'valid_ident 1x raises');
  except
    on E: ELoggingError do
      CheckStr('E:ValueError:Not a valid Python identifier: ''1x''',
        ErrChain(E), 'valid_ident 1x');
  end;
  { a TJsonValue configuration }
  LogResetForTests;
  try
    LogDictConfig(JsonParse('{"version": 2}'));
    Check(False, 'version 2 raises');
  except
    on E: ELoggingError do
      CheckStr('E:ValueError:Unsupported version: 2', ErrChain(E),
        'dictConfig version 2');
  end;
  LogResetForTests;
end;

var
  I, Only: Integer;
begin
  PassCount := 0;
  FailCount := 0;
  RootDir := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'lctest' +
    IntToStr(GetProcessID);
  ForceDirectories(RootDir);
  LogConfigStdoutName := '';
  LogConfigStderrName := '';
  RegisterCfgTest;
  try
    Only := StrToIntDef(GetEnvironmentVariable('LCCASE'), -1);
    if Only >= 0 then
      RunGolden(Only)
    else
    begin
      for I := 0 to LcGoldenCount - 1 do
        RunGolden(I);
      TestManual;
    end;
  finally
    RemoveTree(RootDir);
  end;
  WriteLn(Format('LoggingConfig: %d passed, %d failed',
    [PassCount, FailCount]));
  if FailCount > 0 then
    Halt(1);
end.
