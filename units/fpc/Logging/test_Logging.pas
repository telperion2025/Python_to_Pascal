program test_Logging;

{ Console test runner for Logging.

  logging_goldens.inc holds cases recorded from real CPython 3.12.13
  Lib/logging by src/logging_goldens.py (see that script for the case
  groups): the str % operator, Formatter.format over fixed records,
  Formatter validation, and scenarios in a small operation language
  that this runner interprets against the unit the same way the
  generator runs them against CPython. The manual tests below cover
  what the goldens cannot: findCaller over the Pascal call stack,
  FileHandler on disk, captureWarnings, threads and the value API.
  Exits 0 on success, 1 on failure. LOGCASE=<n> runs one golden. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, Json, StringX, Warnings, Logging;

{$I logging_goldens.inc}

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

function Has(const V: TJsonValue; const Key: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  if V.Kind <> jkObject then
    Exit;
  for I := 0 to High(V.Keys) do
    if V.Keys[I] = Key then
      Exit(True);
end;

function G(const V: TJsonValue; const Key: string): TJsonValue;
begin
  Result := JsonGet(V, Key);
end;

function GS(const V: TJsonValue; const Key: string): string;
var
  X: TJsonValue;
begin
  X := JsonGet(V, Key);
  if X.Kind = jkString then
    Result := X.StringValue
  else
    Result := '';
end;

function ErrText(E: Exception): string;
begin
  Result := 'E:' + LogPyTypeOf(E) + ':' + E.Message;
end;

function BoolRepr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function DecArgs(const A: TJsonValue): TJsonValue;
begin
  Result := G(A, 'v');
  if GS(A, 't') = 'tuple' then
    Result.StringValue := PyTupleTag;
end;

function StreamText(S: TStringStream): string;
begin
  Result := S.DataString;
end;

{ ---- pct ---- }

procedure RunPct(const C: TJsonValue; const Expected: string;
  const What: string);
var
  Got: string;
begin
  try
    Got := 'R:' + LogPercentFormat(GS(C, 'f'), DecArgs(G(C, 'a')));
  except
    on E: Exception do
      Got := ErrText(E);
  end;
  CheckStr(Expected, Got, What);
end;

{ ---- fmt ---- }

function ExcOf(const X: TJsonValue): TLogExcInfo;
var
  Msg: string;
begin
  if X.Kind = jkNull then
    Exit(LogExcInfoNone);
  if X.Kind = jkString then
    Exit(LogExcInfo('', '', ''));   { (None, None, None) }
  Msg := X.Items[1].StringValue;
  if X.Items[0].StringValue = 'KeyError' then
    Msg := PythonReprStr(Msg);   { str(KeyError(x)) is repr(x) }
  Result := LogExcInfo(X.Items[0].StringValue, Msg, '');
end;

function BuildRecord(const D: TJsonValue): TLogRecord;
var
  Ei: TLogExcInfo;
  Func, SInfo, Ex: TJsonValue;
  I: Integer;
begin
  Ei := ExcOf(G(D, 'exc'));
  if (Ei.Present) and (G(D, 'exc').Kind = jkString) then
    Ei.TypeName := '';
  Func := G(D, 'func');
  SInfo := G(D, 'sinfo');
  Result := LogRecordCreate(GS(D, 'name'), G(D, 'level').IntValue,
    GS(D, 'pathname'), G(D, 'lineno').IntValue, GS(D, 'msg'),
    DecArgs(G(D, 'args')), Ei, Func.StringValue, Func.Kind = jkNull,
    SInfo.StringValue, SInfo.Kind = jkNull);
  Result.Created := G(D, 'created').NumberValue;
  Result.Msecs := Trunc((Result.Created - Trunc(Result.Created)) * 1000) + 0.0;
  Result.RelativeCreated := G(D, 'relative').NumberValue;
  Result.Thread := 1234;
  Result.ThreadName := 'MainThread';
  Result.Process := 4321;
  Result.ProcessName := 'MainProcess';
  if Has(D, 'extra') then
  begin
    Ex := G(D, 'extra');
    for I := 0 to High(Ex.Keys) do
      LogRecordSetAttr(Result, Ex.Keys[I], Ex.Values[I]);
  end;
end;

function MakeFormatter(const FD: TJsonValue): TLogFormatter;
var
  Defs: TJsonValue;
begin
  Defs := G(FD, 'defaults');
  if Defs.Kind = jkObject then
    Result := TLogFormatter.Create(GS(FD, 'fmt'), GS(FD, 'datefmt'),
      GS(FD, 'style')[1], G(FD, 'validate').BoolValue, Defs.Keys, Defs.Values)
  else
    Result := TLogFormatter.Create(GS(FD, 'fmt'), GS(FD, 'datefmt'),
      GS(FD, 'style')[1], G(FD, 'validate').BoolValue);
  Result.Converter := @LogGmTime;
end;

procedure RunFmt(const C: TJsonValue; const Expected: string;
  const What: string);
var
  F: TLogFormatter;
  Rec: TLogRecord;
  Got: string;
begin
  F := nil;
  try
    try
      F := MakeFormatter(G(C, 'f'));
      Rec := BuildRecord(G(C, 'r'));
      Got := 'R:' + F.FormatRecord(Rec);
      if G(C, 'twice').BoolValue then
        Got := Got + #2 + F.FormatRecord(Rec);
    except
      on E: Exception do
        Got := ErrText(E);
    end;
  finally
    F.Free;
  end;
  CheckStr(Expected, Got, What);
end;

{ ---- val ---- }

procedure RunVal(const C: TJsonValue; const Expected: string;
  const What: string);
var
  F: TLogFormatter;
  Got: string;
begin
  F := nil;
  try
    try
      F := TLogFormatter.Create(GS(C, 'f'), '', GS(C, 's')[1], True);
      Got := 'R:' + F.Fmt;
    except
      on E: Exception do
        Got := ErrText(E);
    end;
  finally
    F.Free;
  end;
  CheckStr(Expected, Got, What);
end;

{ ---- scenarios ---- }

type
  TDenyFilter = class(TLogFilter)
    Param: string;
    function Filter(var Rec: TLogRecord;
      var NewRec: TLogRecord): TLogFilterVerdict; override;
  end;

  TTagFilter = class(TLogFilter)
    Param: string;
    function Filter(var Rec: TLogRecord;
      var NewRec: TLogRecord): TLogFilterVerdict; override;
  end;

  TReplFilter = class(TLogFilter)
    Param: string;
    function Filter(var Rec: TLogRecord;
      var NewRec: TLogRecord): TLogFilterVerdict; override;
  end;

function TDenyFilter.Filter(var Rec: TLogRecord;
  var NewRec: TLogRecord): TLogFilterVerdict;
begin
  if Pos(Param, LogRecordGetMessage(Rec)) > 0 then
    Result := lfvReject
  else
    Result := lfvAccept;
end;

function TTagFilter.Filter(var Rec: TLogRecord;
  var NewRec: TLogRecord): TLogFilterVerdict;
begin
  LogRecordSetAttr(Rec, 'tag', JsonString(Param));
  Result := lfvAccept;
end;

function TReplFilter.Filter(var Rec: TLogRecord;
  var NewRec: TLogRecord): TLogFilterVerdict;
begin
  NewRec.Msg := Param + NewRec.Msg;
  Result := lfvReplace;
end;

var
  ScTick: Integer;
  ScIds: TStringArray;
  ScHandlers: array of TLogHandler;
  ScBufIds: TStringArray;
  ScBufs: array of TStringStream;
  ScFilterIds: TStringArray;
  ScFilters: array of TLogFilter;
  ScAdapterIds: TStringArray;
  ScAdapters: array of TLogLoggerAdapter;
  ScObjs: array of TObject;
  ScStderr: TStringStream;
  ScOut: TStringList;

function FakeTime: Double;
begin
  Result := 1700000000.0 + 0.125 * ScTick;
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

procedure Own(O: TObject);
begin
  SetLength(ScObjs, Length(ScObjs) + 1);
  ScObjs[High(ScObjs)] := O;
end;

function HandlerById(const Id: string): TLogHandler;
var
  I: Integer;
begin
  for I := 0 to High(ScIds) do
    if ScIds[I] = Id then
      Exit(ScHandlers[I]);
  raise Exception.Create('no handler ' + Id);
end;

function IdOfHandler(H: TLogHandler): string;
var
  I: Integer;
begin
  for I := 0 to High(ScIds) do
    if ScHandlers[I] = H then
      Exit(ScIds[I]);
  Result := '';
end;

procedure AddHandlerId(const Id: string; H: TLogHandler);
begin
  SetLength(ScIds, Length(ScIds) + 1);
  ScIds[High(ScIds)] := Id;
  SetLength(ScHandlers, Length(ScHandlers) + 1);
  ScHandlers[High(ScHandlers)] := H;
end;

function NewBuffer(const Id: string): TStringStream;
begin
  Result := TStringStream.Create('');
  SetLength(ScBufIds, Length(ScBufIds) + 1);
  ScBufIds[High(ScBufIds)] := Id;
  SetLength(ScBufs, Length(ScBufs) + 1);
  ScBufs[High(ScBufs)] := Result;
end;

function Lg(const AName: string): TLogLogger;
begin
  Result := LogGetLogger(AName);
end;

function TargetFilterer(const T: string): TLogFilterer;
begin
  if Copy(T, 1, 2) = 'H:' then
    Result := HandlerById(Copy(T, 3, Length(T)))
  else
    Result := Lg(Copy(T, 3, Length(T)));
end;

function KwOf(const K: TJsonValue): TLogKw;
var
  E: TJsonValue;
begin
  Result := LogKw;
  if Has(K, 'exc') then
  begin
    E := G(K, 'exc');
    if E.Kind = jkString then
      Result.ExcMode := lemCurrent
    else
      Result := LogKwExcInfo(Result, LogExcInfo(E.Items[0].StringValue,
        E.Items[1].StringValue));
  end;
  if Has(K, 'extra') then
  begin
    Result.HasExtra := True;
    Result.ExtraNames := G(K, 'extra').Keys;
    Result.ExtraValues := G(K, 'extra').Values;
  end;
  if Has(K, 'stack') then
    Result.StackInfo := G(K, 'stack').BoolValue;
  if Has(K, 'stacklevel') then
    Result.StackLevel := G(K, 'stacklevel').IntValue;
end;

function MethodLevel(const M: string; Lvl: Integer): Integer;
begin
  if M = 'debug' then Result := LOG_DEBUG
  else if M = 'info' then Result := LOG_INFO
  else if (M = 'warning') or (M = 'warn') then Result := LOG_WARNING
  else if (M = 'error') or (M = 'exception') then Result := LOG_ERROR
  else if (M = 'critical') or (M = 'fatal') then Result := LOG_CRITICAL
  else Result := Lvl;
end;

{ the body of Logger.debug/.../log for JSON arguments }
procedure LoggerCall(L: TLogLogger; const M: string; Lvl: Integer;
  const Msg: string; const Args: TJsonValue; Kw: TLogKw);
var
  Level: Integer;
begin
  Level := MethodLevel(M, Lvl);
  if (M = 'exception') and (Kw.ExcMode = lemNone) then
    Kw.ExcMode := lemCurrent;
  if L.IsEnabledFor(Level) then
    L.DoLog(Level, Msg, Args, Kw);
end;

procedure AdapterCall(A: TLogLoggerAdapter; const M: string; Lvl: Integer;
  const Msg: string; const Args: TJsonValue; Kw: TLogKw);
begin
  if (M = 'exception') and (Kw.ExcMode = lemNone) then
    Kw.ExcMode := lemCurrent;
  A.LogV(MethodLevel(M, Lvl), Msg, Args, Kw);
end;

procedure CallLog(L: TLogLogger; A: TLogLoggerAdapter; const Op: TJsonValue);
var
  K: TJsonValue;
  M, Msg: string;
  Lvl: Integer;
  Args: TJsonValue;
begin
  M := Op.Items[2].StringValue;
  Lvl := Op.Items[3].IntValue;
  Msg := Op.Items[4].StringValue;
  Args := Op.Items[5];
  K := Op.Items[6];
  if Has(K, 'cur') then
  begin
    try
      raise ELoggingError.CreatePy('ValueError', 'boom');
    except
      if A <> nil then
        AdapterCall(A, M, Lvl, Msg, Args, KwOf(K))
      else
        LoggerCall(L, M, Lvl, Msg, Args, KwOf(K));
    end;
    Exit;
  end;
  if A <> nil then
    AdapterCall(A, M, Lvl, Msg, Args, KwOf(K))
  else
    LoggerCall(L, M, Lvl, Msg, Args, KwOf(K));
end;

function ReprStrList(const L: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PythonReprStr(L[I]);
  end;
  Result := Result + ']';
end;

procedure SortStrs(var L: TStringArray);
var
  I, J: Integer;
  T: string;
begin
  for I := 1 to High(L) do
  begin
    T := L[I];
    J := I - 1;
    while (J >= 0) and (L[J] > T) do
    begin
      L[J + 1] := L[J];
      Dec(J);
    end;
    L[J + 1] := T;
  end;
end;

procedure SetLevelJson(L: TLogLogger; const V: TJsonValue);
begin
  if V.Kind = jkString then
    L.SetLevel(V.StringValue)
  else
    L.SetLevel(Integer(V.IntValue));
end;

procedure RunQuery(const Op: TJsonValue);
var
  Q: string;
  L: TLogLogger;
  Kids: TLogLoggerArray;
  Names: TStringArray;
  Levels: TIntArray;
  I: Integer;
  S: string;
  V: TJsonValue;
  M: TLogManager;
begin
  Q := Op.Items[1].StringValue;
  if Q = 'en' then
    ScOut.Add(BoolRepr(Lg(Op.Items[2].StringValue).IsEnabledFor(
      Op.Items[3].IntValue)))
  else if Q = 'eff' then
    ScOut.Add(IntToStr(Lg(Op.Items[2].StringValue).GetEffectiveLevel))
  else if Q = 'has' then
    ScOut.Add(BoolRepr(Lg(Op.Items[2].StringValue).HasHandlers))
  else if Q = 'repr' then
    ScOut.Add(Lg(Op.Items[2].StringValue).Repr)
  else if Q = 'hrepr' then
    ScOut.Add(HandlerById(Op.Items[2].StringValue).Repr)
  else if Q = 'kids' then
  begin
    Kids := Lg(Op.Items[2].StringValue).GetChildren;
    Names := nil;
    SetLength(Names, Length(Kids));
    for I := 0 to High(Kids) do
      Names[I] := Kids[I].Name;
    SortStrs(Names);
    ScOut.Add(ReprStrList(Names));
  end
  else if Q = 'parent' then
  begin
    L := Lg(Op.Items[2].StringValue).Parent;
    if L = nil then
      ScOut.Add('None')
    else
      ScOut.Add(PythonReprStr(L.Name));
  end
  else if Q = 'lname' then
  begin
    V := Op.Items[2];
    if V.Kind = jkString then
      ScOut.Add(PythonReprOf(LogGetLevelName(V.StringValue)))
    else
      ScOut.Add(PythonReprStr(LogGetLevelName(Integer(V.IntValue))));
  end
  else if Q = 'names' then
  begin
    Names := LogGetHandlerNames;
    SortStrs(Names);
    ScOut.Add(ReprStrList(Names));
  end
  else if Q = 'byname' then
  begin
    S := IdOfHandler(LogGetHandlerByName(Op.Items[2].StringValue));
    if S = '' then
      ScOut.Add('None')
    else
      ScOut.Add(PythonReprStr(S));
  end
  else if Q = 'mapping' then
  begin
    Levels := LogGetLevelNamesMapping(Names);
    { sorted(items()): by name (names are unique keys) }
    for I := 0 to High(Names) do
      Names[I] := Names[I] + #0 + IntToStr(Levels[I]);
    SortStrs(Names);
    S := '[';
    for I := 0 to High(Names) do
    begin
      if I > 0 then
        S := S + ', ';
      S := S + '(' + PythonReprStr(Copy(Names[I], 1, Pos(#0, Names[I]) - 1)) +
        ', ' + Copy(Names[I], Pos(#0, Names[I]) + 1, 20) + ')';
    end;
    ScOut.Add(S + ']');
  end
  else if Q = 'child' then
    ScOut.Add(PythonReprStr(Lg(Op.Items[2].StringValue).GetChild(
      Op.Items[3].StringValue).Name))
  else if Q = 'dict' then
  begin
    M := LogManager;
    S := '[';
    for I := 0 to High(M.LoggerDictNames) do
    begin
      if I > 0 then
        S := S + ', ';
      if M.LoggerDictObjs[I] is TLogPlaceHolder then
        S := S + '(' + PythonReprStr(M.LoggerDictNames[I]) + ', ''PlaceHolder'')'
      else
        S := S + '(' + PythonReprStr(M.LoggerDictNames[I]) + ', ''Logger'')';
    end;
    ScOut.Add(S + ']');
  end
  else
    raise Exception.Create('bad query ' + Q);
end;

procedure RunBasic(const Cfg: TJsonValue);
var
  C: TLogBasicConfig;
  I: Integer;
  V: TJsonValue;
begin
  C := LogBasicConfigDefaults;
  if Has(Cfg, 'stream') then
  begin
    C.HasStream := True;
    C.Stream := NewBuffer(GS(Cfg, 'stream'));
  end;
  if Has(Cfg, 'filename') then
    C.Filename := GS(Cfg, 'filename');
  if Has(Cfg, 'handlers') then
  begin
    C.HasHandlers := True;
    V := G(Cfg, 'handlers');
    SetLength(C.Handlers, Length(V.Items));
    for I := 0 to High(V.Items) do
      C.Handlers[I] := HandlerById(V.Items[I].StringValue);
  end;
  if Has(Cfg, 'format') then
  begin
    C.HasFormat := True;
    C.FormatStr := GS(Cfg, 'format');
  end;
  if Has(Cfg, 'datefmt') then
    C.DateFmt := GS(Cfg, 'datefmt');
  if Has(Cfg, 'style') then
    C.Style := GS(Cfg, 'style')[1];
  if Has(Cfg, 'force') then
    C.Force := G(Cfg, 'force').BoolValue;
  if Has(Cfg, 'level') then
  begin
    C.HasLevel := True;
    V := G(Cfg, 'level');
    if V.Kind = jkString then
      C.LevelName := V.StringValue
    else
      C.Level := V.IntValue;
  end;
  LogBasicConfig(C);
end;

procedure RunOp(const Op: TJsonValue);
var
  O: string;
  H: TLogHandler;
  F: TLogFormatter;
  Flt: TLogFilter;
  A: TLogLoggerAdapter;
  V: TJsonValue;
  Rec: TLogRecord;
  I: Integer;
begin
  O := Op.Items[0].StringValue;
  if O = 'sh' then
  begin
    H := TLogStreamHandler.CreateStream(NewBuffer(Op.Items[1].StringValue));
    H.SetLevel(Integer(Op.Items[2].IntValue));
    AddHandlerId(Op.Items[1].StringValue, H);
  end
  else if O = 'nh' then
    AddHandlerId(Op.Items[1].StringValue, TLogNullHandler.Create(LOG_NOTSET))
  else if O = 'fmt' then
  begin
    F := TLogFormatter.Create(Op.Items[2].StringValue,
      Op.Items[3].StringValue, Op.Items[4].StringValue[1]);
    Own(F);
    F.Converter := @LogGmTime;
    HandlerById(Op.Items[1].StringValue).SetFormatter(F);
  end
  else if O = 'term' then
    TLogStreamHandler(HandlerById(Op.Items[1].StringValue)).Terminator :=
      Op.Items[2].StringValue
  else if O = 'add' then
    Lg(Op.Items[1].StringValue).AddHandler(HandlerById(Op.Items[2].StringValue))
  else if O = 'rm' then
    Lg(Op.Items[1].StringValue).RemoveHandler(
      HandlerById(Op.Items[2].StringValue))
  else if O = 'lvl' then
    SetLevelJson(Lg(Op.Items[1].StringValue), Op.Items[2])
  else if O = 'hlvl' then
  begin
    H := HandlerById(Op.Items[1].StringValue);
    if Op.Items[2].Kind = jkString then
      H.SetLevel(Op.Items[2].StringValue)
    else
      H.SetLevel(Integer(Op.Items[2].IntValue));
  end
  else if O = 'prop' then
    Lg(Op.Items[1].StringValue).Propagate := Op.Items[2].BoolValue
  else if O = 'dis' then
    Lg(Op.Items[1].StringValue).Disabled := Op.Items[2].BoolValue
  else if O = 'log' then
    CallLog(Lg(Op.Items[1].StringValue), nil, Op)
  else if O = 'mod' then
  begin
    if Length(LogRoot.Handlers) = 0 then
      LogBasicConfig;
    LoggerCall(LogRoot, Op.Items[1].StringValue, Op.Items[2].IntValue,
      Op.Items[3].StringValue, Op.Items[4], LogKw);
  end
  else if O = 'q' then
    RunQuery(Op)
  else if O = 'filt' then
  begin
    if Op.Items[3].StringValue = 'name' then
      Flt := TLogFilter.Create(Op.Items[4].StringValue)
    else if Op.Items[3].StringValue = 'deny' then
    begin
      Flt := TDenyFilter.Create;
      TDenyFilter(Flt).Param := Op.Items[4].StringValue;
    end
    else if Op.Items[3].StringValue = 'tag' then
    begin
      Flt := TTagFilter.Create;
      TTagFilter(Flt).Param := Op.Items[4].StringValue;
    end
    else
    begin
      Flt := TReplFilter.Create;
      TReplFilter(Flt).Param := Op.Items[4].StringValue;
    end;
    SetLength(ScFilterIds, Length(ScFilterIds) + 1);
    ScFilterIds[High(ScFilterIds)] := Op.Items[1].StringValue;
    SetLength(ScFilters, Length(ScFilters) + 1);
    ScFilters[High(ScFilters)] := Flt;
    TargetFilterer(Op.Items[2].StringValue).AddFilter(Flt);
  end
  else if O = 'unfilt' then
  begin
    for I := 0 to High(ScFilterIds) do
      if ScFilterIds[I] = Op.Items[1].StringValue then
        TargetFilterer(Op.Items[2].StringValue).RemoveFilter(ScFilters[I]);
  end
  else if O = 'disable' then
  begin
    if Op.Items[1].Kind = jkString then
      LogDisable(Op.Items[1].StringValue)
    else
      LogDisable(Integer(Op.Items[1].IntValue));
  end
  else if O = 'addlvl' then
    LogAddLevelName(Op.Items[1].IntValue, Op.Items[2].StringValue)
  else if O = 'basic' then
    RunBasic(Op.Items[1])
  else if O = 'adapter' then
  begin
    V := Op.Items[3];
    if V.Kind = jkNull then
      A := TLogLoggerAdapter.Create(Lg(Op.Items[2].StringValue))
    else
      A := TLogLoggerAdapter.Create(Lg(Op.Items[2].StringValue), V.Keys,
        V.Values);
    SetLength(ScAdapterIds, Length(ScAdapterIds) + 1);
    ScAdapterIds[High(ScAdapterIds)] := Op.Items[1].StringValue;
    SetLength(ScAdapters, Length(ScAdapters) + 1);
    ScAdapters[High(ScAdapters)] := A;
  end
  else if (O = 'alog') or (O = 'arepr') then
  begin
    A := nil;
    for I := High(ScAdapterIds) downto 0 do
      if ScAdapterIds[I] = Op.Items[1].StringValue then
      begin
        A := ScAdapters[I];
        Break;
      end;
    if O = 'arepr' then
      ScOut.Add(A.Repr)
    else
      CallLog(nil, A, Op);
  end
  else if O = 'noresort' then
    LogLastResort := nil
  else if O = 'raise' then
    LogRaiseExceptions := Op.Items[1].BoolValue
  else if O = 'hname' then
    HandlerById(Op.Items[1].StringValue).Name := Op.Items[2].StringValue
  else if O = 'close' then
    HandlerById(Op.Items[1].StringValue).Close
  else if O = 'mkrec' then
  begin
    V := Op.Items[1];
    Rec := LogMakeLogRecord(V.Keys, V.Values);
    ScOut.Add(LogRecordRepr(Rec));
    ScOut.Add(LogRecordGetMessage(Rec));
  end
  else if O = 'chk' then
  begin
    if Op.Items[1].Kind = jkString then
      ScOut.Add(IntToStr(LogCheckLevel(Op.Items[1].StringValue)))
    else
      ScOut.Add(IntToStr(LogCheckLevel(Integer(Op.Items[1].IntValue))));
  end
  else if O = 'shutdown' then
    LogShutdown
  else
    raise Exception.Create('bad op ' + O);
end;

procedure ScenarioCleanup;
var
  I: Integer;
begin
  for I := 0 to High(ScAdapters) do
    ScAdapters[I].Free;
  LogResetForTests;
  for I := 0 to High(ScHandlers) do
    ScHandlers[I].Free;
  for I := 0 to High(ScFilters) do
    ScFilters[I].Free;
  for I := 0 to High(ScObjs) do
    ScObjs[I].Free;
  for I := 0 to High(ScBufs) do
    ScBufs[I].Free;
  ScStderr.Free;
  ScIds := nil;
  ScHandlers := nil;
  ScBufIds := nil;
  ScBufs := nil;
  ScFilterIds := nil;
  ScFilters := nil;
  ScAdapterIds := nil;
  ScAdapters := nil;
  ScObjs := nil;
end;

procedure RunScn(const C: TJsonValue; const Expected: string;
  const What: string);
var
  Ops: TJsonValue;
  I: Integer;
  Got: string;
begin
  LogResetForTests;
  ScTick := 0;
  ScStderr := TStringStream.Create('');
  LogStderr := ScStderr;
  LogTimeHook := @FakeTime;
  LogFindCallerHook := @FakeFindCaller;
  ScOut := TStringList.Create;
  try
    Ops := G(C, 'ops');
    for I := 0 to High(Ops.Items) do
      try
        RunOp(Ops.Items[I]);
      except
        on E: Exception do
          ScOut.Add(ErrText(E));
      end;
    for I := 0 to High(ScBufIds) do
      ScOut.Add(ScBufIds[I] + '=' + PythonReprStr(StreamText(ScBufs[I])));
    ScOut.Add('stderr=' + PythonReprStr(StreamText(ScStderr)));
    Got := '';
    for I := 0 to ScOut.Count - 1 do
    begin
      if I > 0 then
        Got := Got + #10;
      Got := Got + ScOut[I];
    end;
  finally
    ScOut.Free;
    ScenarioCleanup;
  end;
  CheckStr(Expected, Got, What);
end;

procedure TestGoldens;
var
  I, Only, P1, P2: Integer;
  Line, Grp, Expected: string;
  C: TJsonValue;
  What: string;
begin
  Only := StrToIntDef(GetEnvironmentVariable('LOGCASE'), -1);
  for I := 0 to LogGoldenCount - 1 do
  begin
    if (Only >= 0) and (I <> Only) then
      Continue;
    Line := LogGoldens[I];
    P1 := Pos(#1, Line);
    P2 := Pos(#1, Copy(Line, P1 + 1, Length(Line))) + P1;
    Grp := Copy(Line, 1, P1 - 1);
    C := JsonParse(Copy(Line, P1 + 1, P2 - P1 - 1));
    Expected := Copy(Line, P2 + 1, Length(Line));
    What := Format('golden %d %s %s', [I, Grp, Copy(Line, P1 + 1, P2 - P1 - 1)]);
    if Grp = 'pct' then
      RunPct(C, Expected, What)
    else if Grp = 'fmt' then
      RunFmt(C, Expected, What)
    else if Grp = 'val' then
      RunVal(C, Expected, What)
    else
      RunScn(C, Expected, What);
  end;
end;

{ ---- manual tests ---- }

var
  CapturedCaller: TLogCallerInfo;

type
  TCallerProbe = class(TLogHandler)
    procedure Emit(var Rec: TLogRecord); override;
  end;

procedure TCallerProbe.Emit(var Rec: TLogRecord);
begin
  CapturedCaller.Filename := Rec.Pathname;
  CapturedCaller.Lineno := Rec.Lineno;
  CapturedCaller.FuncName := Rec.FuncName;
  CapturedCaller.StackInfo := Rec.StackInfo;
  CapturedCaller.StackInfoIsNone := Rec.StackInfoIsNone;
end;

procedure HelperLogs(L: TLogLogger; Level2: Boolean);
begin
  if Level2 then
    L.Warning('from helper', [], LogKwStack(False, 2))
  else
    L.Warning('from helper', []);
end;

{ findCaller reads the Pascal call stack; with line info (-gl) it names
  this file, without it CPython's unknown triple. }
procedure TestFindCaller;
var
  L: TLogLogger;
  P: TCallerProbe;
  HaveInfo: Boolean;
  Line1, Line2: Integer;
begin
  LogResetForTests;
  L := LogGetLogger('fc');
  P := TCallerProbe.Create(LOG_NOTSET);
  L.AddHandler(P);
  L.Warning('here', []);
  HaveInfo := CapturedCaller.Filename <> '(unknown file)';
  if HaveInfo then
  begin
    Check(Pos('test_Logging', CapturedCaller.Filename) > 0,
      'findCaller file ' + CapturedCaller.Filename);
    Check(CapturedCaller.Lineno > 0, 'findCaller line');
    Check(Pos('TESTFINDCALLER', UpperCase(CapturedCaller.FuncName)) > 0,
      'findCaller func ' + CapturedCaller.FuncName);
    Line1 := CapturedCaller.Lineno;
    HelperLogs(L, False);
    Check(Pos('HELPERLOGS', UpperCase(CapturedCaller.FuncName)) > 0,
      'findCaller helper ' + CapturedCaller.FuncName);
    HelperLogs(L, True);
    Line2 := CapturedCaller.Lineno;
    Check(Pos('TESTFINDCALLER', UpperCase(CapturedCaller.FuncName)) > 0,
      'stacklevel 2 ' + CapturedCaller.FuncName);
    Check(Line2 > Line1, 'stacklevel 2 line');
    L.Warning('stack', [], LogKwStack(True));
    Check(not CapturedCaller.StackInfoIsNone, 'stack_info set');
    Check(Pos('Stack (most recent call last):'#10, CapturedCaller.StackInfo) = 1,
      'stack_info header');
    Check(Pos('test_Logging', CapturedCaller.StackInfo) > 0,
      'stack_info frames');
  end
  else
  begin
    Check(CapturedCaller.Lineno = 0, 'unknown line');
    CheckStr('(unknown function)', CapturedCaller.FuncName, 'unknown func');
  end;
  L.RemoveHandler(P);
  P.Free;
  LogResetForTests;
end;

function ReadAll(const Path: string): string;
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

procedure TestFileHandler;
var
  Dir, Path: string;
  H: TLogFileHandler;
  L: TLogLogger;
  Raised: string;
begin
  LogResetForTests;
  Dir := GetTempDir(False) + 'logtest_' + IntToStr(GetProcessID) + PathDelim;
  ForceDirectories(Dir);
  Path := Dir + 'app.log';
  DeleteFile(Path);
  L := LogGetLogger('file');
  H := TLogFileHandler.CreateFile(Path, 'w');
  L.AddHandler(H);
  L.Warning('first %s', ['line']);
  L.Error('second');
  H.Close;
  CheckStr('first line'#10'second'#10, ReadAll(Path), 'file w');
  CheckStr('<FileHandler ' + ExpandFileName(Path) + ' (NOTSET)>', H.Repr,
    'file repr');
  { mode 'w' after close does not reopen }
  L.Warning('dropped');
  CheckStr('first line'#10'second'#10, ReadAll(Path), 'w closed');
  L.RemoveHandler(H);
  H.Free;
  { append, delayed open }
  H := TLogFileHandler.CreateFile(Path, 'a', '', True);
  Check(H.Stream = nil, 'delay: no stream');
  L.AddHandler(H);
  L.Warning('third');
  Check(H.Stream <> nil, 'delay: opened');
  H.Close;
  CheckStr('first line'#10'second'#10'third'#10, ReadAll(Path), 'file a');
  { closed append handler reopens on emit, as CPython does }
  L.Warning('fourth');
  H.Close;
  CheckStr('first line'#10'second'#10'third'#10'fourth'#10, ReadAll(Path),
    'a reopen');
  L.RemoveHandler(H);
  H.Free;
  Raised := '';
  try
    TLogFileHandler.CreateFile(Path, 'x').Free;
  except
    on E: Exception do
      Raised := LogPyTypeOf(E) + ':' + E.Message;
  end;
  CheckStr('OSError:[Errno 17] File exists: ' + PythonReprStr(ExpandFileName(Path)),
    Raised, 'mode x');
  DeleteFile(Path);
  RemoveDir(Dir);
  LogResetForTests;
end;

procedure TestCaptureWarnings;
var
  L: TLogLogger;
  H: TLogStreamHandler;
  Buf, Old: TStringStream;
  Reg: TWarnRegistry;
begin
  LogResetForTests;
  Buf := TStringStream.Create('');
  H := TLogStreamHandler.CreateStream(Buf);
  L := LogGetLogger('py.warnings');
  L.AddHandler(H);
  Reg := DefaultWarnings;
  Old := TStringStream.Create('');
  Reg.OutputStream := Old;
  Reg.SimpleFilter(waAlways);
  LogCaptureWarnings(True);
  Reg.Warn('careful', EUserWarning, 'mod.py', 3, 'mod');
  LogCaptureWarnings(False);
  Reg.Warn('plain', EUserWarning, 'mod.py', 4, 'mod');
  CheckStr('mod.py:3: UserWarning: careful'#10#10, Buf.DataString,
    'captured warning');
  CheckStr('mod.py:4: UserWarning: plain'#10, Old.DataString,
    'released warning');
  Reg.OutputStream := nil;
  Reg.ResetFilters;
  L.RemoveHandler(H);
  H.Free;
  Buf.Free;
  Old.Free;
  LogResetForTests;
end;

type
  TLogThread = class(TThread)
    L: TLogLogger;
    N: Integer;
    procedure Execute; override;
  end;

procedure TLogThread.Execute;
var
  I: Integer;
begin
  for I := 1 to N do
    L.Info('t%d', [I]);
end;

type
  { Asks for the level at the moment when the cache is empty. Once a thread
    saw an entry that another had only half made, and lost a line. }
  TLevelThread = class(TThread)
    L: TLogLogger;
    procedure Execute; override;
  end;

const
  CACHE_ROUNDS = 20000;

var
  CacheReady: LongInt = 0;
  CacheRound: LongInt = 0;
  CacheWrong: LongInt = 0;

procedure TLevelThread.Execute;
var
  Round: Integer;
begin
  for Round := 1 to CACHE_ROUNDS do
  begin
    InterlockedIncrement(CacheReady);
    while InterlockedExchangeAdd(CacheRound, 0) < Round do
      ThreadSwitch;
    try
      if not L.IsEnabledFor(LOG_INFO) then
        InterlockedIncrement(CacheWrong);
    except
      InterlockedIncrement(CacheWrong);
    end;
  end;
end;

procedure TestCacheThreads;
var
  L: TLogLogger;
  T: array[0..2] of TLevelThread;
  I, Round: Integer;
begin
  LogResetForTests;
  L := LogGetLogger('cache');
  for I := 0 to High(T) do
  begin
    T[I] := TLevelThread.Create(True);
    T[I].L := L;
    T[I].Start;
  end;
  for Round := 1 to CACHE_ROUNDS do
  begin
    while InterlockedExchangeAdd(CacheReady, 0) < Length(T) * Round do
      ThreadSwitch;
    L.SetLevel(LOG_INFO);
    InterlockedIncrement(CacheRound);
  end;
  for I := 0 to High(T) do
  begin
    T[I].WaitFor;
    T[I].Free;
  end;
  Check(CacheWrong = 0, 'threads and the level cache: ' +
    IntToStr(CacheWrong) + ' wrong');
  LogResetForTests;
end;

procedure TestThreads;
var
  L: TLogLogger;
  H: TLogStreamHandler;
  Buf: TStringStream;
  T: array[0..3] of TLogThread;
  I, Lines: Integer;
  S: string;
begin
  LogResetForTests;
  Buf := TStringStream.Create('');
  H := TLogStreamHandler.CreateStream(Buf);
  H.SetFormatter(LogDefaultFormatter);
  L := LogGetLogger('thr');
  L.SetLevel(LOG_INFO);
  L.AddHandler(H);
  for I := 0 to 3 do
  begin
    T[I] := TLogThread.Create(True);
    T[I].L := L;
    T[I].N := 250;
    T[I].Start;
  end;
  for I := 0 to 3 do
  begin
    T[I].WaitFor;
    T[I].Free;
  end;
  S := Buf.DataString;
  Lines := 0;
  for I := 1 to Length(S) do
    if S[I] = #10 then
      Inc(Lines);
  Check(Lines = 1000, 'threaded lines ' + IntToStr(Lines));
  L.RemoveHandler(H);
  H.Free;
  Buf.Free;
  LogResetForTests;
end;

procedure TestValues;
var
  V: TJsonValue;
  Rec: TLogRecord;
  N: TStringArray;
  Vals: TLogValueArray;
begin
  V := LogArgs([1, 'a', 2.5, True]);
  CheckStr('(1, ''a'', 2.5, True)', LogArgsStr(V), 'args str');
  CheckStr('1 a 2.50 True', LogPercentFormat('%d %s %.2f %s', V), 'pct');
  Rec := LogRecordCreate('n', LOG_INFO, '/p/m.py', 3, 'x', JsonArray([]),
    LogExcInfoNone);
  LogRecordSetAttr(Rec, 'user', JsonString('bob'));
  LogRecordDict(Rec, N, Vals);
  CheckStr('user', N[High(N)], 'dict extra last');
  CheckStr('<LogRecord: n, 20, /p/m.py, 3, "x">', LogRecordRepr(Rec), 'repr');
  CheckStr('m', Rec.Module, 'module');
end;

begin
  PassCount := 0;
  FailCount := 0;
  TestGoldens;
  if GetEnvironmentVariable('LOGCASE') = '' then
  begin
    TestFindCaller;
    TestFileHandler;
    TestCaptureWarnings;
    TestCacheThreads;
    TestThreads;
    TestValues;
  end;
  WriteLn(Format('Logging: %d passed, %d failed', [PassCount, FailCount]));
  if FailCount > 0 then
    Halt(1);
end.
