program test_LoggingHandlers;

{ Console test runner for LoggingHandlers.

  logging_handlers_goldens.inc holds cases recorded from real CPython
  3.12.13 Lib/logging/handlers.py by src/logging_handlers_goldens.py:
  TimedRotatingFileHandler.computeRollover over random times, kinds
  and zones ("cr"), and scripted sessions ("scn") that this runner
  interprets in a fresh directory the same way the generator runs them
  against CPython. The zones' TZif files are embedded; the runner
  writes them out and points TZ at them. Sessions marked "posix" move
  or remove files that a handler holds open, which Windows does not
  allow, and are skipped there. Exits 0 on success, 1 on failure.
  LHCASE=<n> runs one golden. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads, BaseUnix,{$ENDIF}
  {$IFDEF WINDOWS}Windows,{$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, Json, StringX, Logging,
  LoggingHandlers;

{$I logging_handlers_goldens.inc}

var
  PassCount, FailCount, SkipCount: Integer;
  ZoneDir, RootDir: string;
  ZonePaths: array of string;
  SavedTZ: string;
  HadTZ: Boolean;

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

function G(const V: TJsonValue; const Key: string): TJsonValue;
begin
  Result := JsonGet(V, Key);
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

function HexToBytes(const H: string): string;
var
  I: Integer;
begin
  SetLength(Result, Length(H) div 2);
  for I := 1 to Length(H) div 2 do
    Result[I] := Chr(StrToInt('$' + Copy(H, 2 * I - 1, 2)));
end;

procedure WriteBytes(const Path, Data: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Path, fmCreate or fmShareDenyNone);
  try
    if Data <> '' then
      F.WriteBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
end;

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

{ ---- environment and file times ---- }

{$IFDEF UNIX}
function c_setenv(Name, Value: PAnsiChar; Overwrite: LongInt): LongInt;
  cdecl; external 'c' name 'setenv';
function c_unsetenv(Name: PAnsiChar): LongInt;
  cdecl; external 'c' name 'unsetenv';
{$ENDIF}

procedure SetTZ(const Value: string);
begin
{$IFDEF UNIX}
  c_setenv('TZ', PAnsiChar(Value), 1);
{$ELSE}
  SetEnvironmentVariableA('TZ', PAnsiChar(Value));
{$ENDIF}
end;

procedure RestoreTZ;
begin
  if HadTZ then
    SetTZ(SavedTZ)
  else
  {$IFDEF UNIX}
    c_unsetenv('TZ');
  {$ELSE}
    SetEnvironmentVariableA('TZ', nil);
  {$ENDIF}
end;

procedure ZoneTZ(const Name: string);
var
  I: Integer;
begin
  for I := 0 to LhZoneCount - 1 do
    if LhZoneNames[I] = Name then
    begin
      SetTZ(ZonePaths[I]);
      Exit;
    end;
  raise Exception.Create('unknown zone ' + Name);
end;

procedure SetMTime(const Path: string; T: Int64);
{$IFDEF UNIX}
var
  Buf: TUTimBuf;
begin
  Buf.actime := T;
  Buf.modtime := T;
  if fpUtime(Path, @Buf) <> 0 then
    raise Exception.Create('utime failed: ' + Path);
end;
{$ELSE}
var
  H: THandle;
  FT: TFileTime;
  V: Int64;
  W: UnicodeString;
begin
  V := T * 10000000 + 116444736000000000;
  FT.dwLowDateTime := DWORD(V and $FFFFFFFF);
  FT.dwHighDateTime := DWORD(V shr 32);
  W := UnicodeString(Path);
  H := CreateFileW(PWideChar(W), GENERIC_WRITE, FILE_SHARE_READ or
    FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, 0, 0);
  if H = INVALID_HANDLE_VALUE then
    raise Exception.Create('utime failed: ' + Path);
  try
    SetFileTime(H, nil, @FT, @FT);
  finally
    CloseHandle(H);
  end;
end;
{$ENDIF}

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
    FindClose(SR);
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
      DeleteFile(P);
  end;
  RemoveDir(Dir);
end;

function Listing(const Dir: string): string;
var
  Names: TStringArray;
  I: Integer;
  P: string;
begin
  Result := 'LS:';
  Names := ListDir(Dir);
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      Result := Result + ';';
    P := IncludeTrailingPathDelimiter(Dir) + Names[I];
    if DirectoryExists(P) then
      Result := Result + Names[I] + '/'
    else
      Result := Result + Names[I] + '=' + PythonReprStr(ReadBytes(P));
  end;
end;

{ ---- the clock and the call site ---- }

var
  ScNow: Double;

function FakeTime: Double;
begin
  Result := ScNow;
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

{ ---- namers and rotators (methods, as the unit takes them) ---- }

type
  THooks = class
    function Gz(const Name: string): string;
    function Pre(const Name: string): string;
    procedure RotMark(const Src, Dst: string);
  end;

function THooks.Gz(const Name: string): string;
begin
  Result := Name + '.gz';
end;

function THooks.Pre(const Name: string): string;
begin
  Result := IncludeTrailingPathDelimiter(ExtractFileDir(Name)) + 'old_' +
    ExtractFileName(Name);
end;

procedure THooks.RotMark(const Src, Dst: string);
var
  Data: string;
begin
  { open(src) of a missing file, as rot_mark in the generator }
  if not FileExists(Src) then
    raise ELoggingError.CreatePy('FileNotFoundError',
      '[Errno 2] No such file or directory: ' + PythonReprStr(Src));
  Data := ReadBytes(Src);
  WriteBytes(Dst, '#' + Data);
  if not DeleteFile(Src) then
    raise Exception.Create('remove failed');
end;

var
  Hooks: THooks;

{ ---- cr ---- }

function AtTimeOf(const V: TJsonValue): TLogAtTime;
begin
  if V.Kind = jkNull then
    Result := LogNoAtTime
  else
    Result := LogAtTime(V.Items[0].IntValue, V.Items[1].IntValue,
      V.Items[2].IntValue);
end;

procedure RunCr(const C: TJsonValue; const Expected: string;
  const What: string);
var
  H: TLogTimedRotatingFileHandler;
  Got: string;
  Times: TJsonValue;
  I: Integer;
begin
  ZoneTZ(G(C, 'zone').StringValue);
  ScNow := G(C, 'now').IntValue;
  LogTimeHook := @FakeTime;
  H := nil;
  try
    try
      H := TLogTimedRotatingFileHandler.CreateTimed(
        IncludeTrailingPathDelimiter(RootDir) + 'cr.log',
        G(C, 'when').StringValue, G(C, 'interval').IntValue, 0, '', True,
        G(C, 'utc').BoolValue, AtTimeOf(G(C, 'at')));
      Got := 'R:' + IntToStr(H.RolloverAt) + ' ' + IntToStr(H.Interval) +
        ' ' + H.Suffix;
      Times := G(C, 'times');
      for I := 0 to High(Times.Items) do
        Got := Got + ' ' + IntToStr(H.ComputeRollover(Times.Items[I].IntValue));
      H.Close;
    except
      on E: Exception do
        Got := ErrText(E);
    end;
  finally
    H.Free;
    LogTimeHook := nil;
    ZoneTZ('UTC');
  end;
  CheckStr(Expected, Got, What);
end;

{ ---- scn ---- }

var
  ScDir: string;
  ScOut: TStringList;
  ScIds: TStringArray;
  ScHandlers: array of TLogHandler;
  ScHList: TStringArray;
  ScBufIds: TStringArray;
  ScBufs: array of TStringStream;
  ScQIds: TStringArray;
  ScQueues: array of TLogQueue;
  ScLIds: TStringArray;
  ScListeners: array of TLogQueueListener;
  ScRunning: TStringArray;
  ScStderr: TStringStream;

function IndexOf(const A: TStringArray; const S: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(I);
  Result := -1;
end;

procedure AppendStr(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

procedure RemoveStr(var A: TStringArray; const S: string);
var
  I, J: Integer;
begin
  I := IndexOf(A, S);
  if I < 0 then
    Exit;
  for J := I to High(A) - 1 do
    A[J] := A[J + 1];
  SetLength(A, Length(A) - 1);
end;

function H(const Id: string): TLogHandler;
var
  I: Integer;
begin
  I := IndexOf(ScIds, Id);
  if I < 0 then
    raise ELoggingError.CreatePy('KeyError', PythonReprStr(Id));
  Result := ScHandlers[I];
end;

procedure AddH(const Id: string; AH: TLogHandler);
begin
  if IndexOf(ScIds, Id) >= 0 then
    raise Exception.Create('handler id reused: ' + Id);
  AppendStr(ScIds, Id);
  SetLength(ScHandlers, Length(ScHandlers) + 1);
  ScHandlers[High(ScHandlers)] := AH;
  if IndexOf(ScHList, Id) < 0 then
    AppendStr(ScHList, Id);
end;

function Q(const Id: string): TLogQueue;
begin
  Result := ScQueues[IndexOf(ScQIds, Id)];
end;

function Lsn(const Id: string): TLogQueueListener;
begin
  Result := ScListeners[IndexOf(ScLIds, Id)];
end;

function P(const Name: string): string;
begin
  Result := IncludeTrailingPathDelimiter(ScDir) + Name;
end;

function ExcOf(const X: TJsonValue): TLogExcInfo;
begin
  if X.Kind = jkNull then
    Result := LogExcInfoNone
  else
    Result := LogExcInfo(X.Items[0].StringValue, X.Items[1].StringValue);
end;

function ReprOrNone(IsNone: Boolean; const S: string): string;
begin
  if IsNone then
    Result := 'None'
  else
    Result := PythonReprStr(S);
end;

function RecSummary(const It: TLogQueueItem): string;
var
  R: TLogRecord;
  Args, Exc, Msg: string;
begin
  if It.IsNone then
    Exit('None');
  R := It.Rec;
  if R.Args.Kind = jkNull then
    Args := 'None'
  else
    Args := LogArgsStr(R.Args);
  if R.ExcInfo.Present then
    Exc := '<exc>'
  else
    Exc := 'None';
  if R.HasMessage then
    Msg := PythonReprStr(R.Message)
  else
    Msg := '''<unset>''';
  Result := '(' + PythonReprStr(R.Name) + ', ' + IntToStr(R.LevelNo) + ', ' +
    PythonReprStr(R.Msg) + ', ' + Args + ', ' + Exc + ', ' +
    ReprOrNone(R.ExcTextIsNone, R.ExcText) + ', ' +
    ReprOrNone(R.StackInfoIsNone, R.StackInfo) + ', ' + Msg + ')';
end;

procedure DoLogOp(const Op: TJsonValue);
var
  L: TLogLogger;
  Lvl: Integer;
  Kw: TLogKw;
  Args: TJsonValue;
begin
  L := LogGetLogger(Op.Items[1].StringValue);
  Lvl := Op.Items[2].IntValue;
  Kw := LogKw;
  if Op.Items[5].Kind <> jkNull then
    Kw := LogKwExcInfo(Kw, ExcOf(Op.Items[5]));
  Args := PyTuple(Op.Items[4].Items);
  if L.IsEnabledFor(Lvl) then
    L.DoLog(Lvl, Op.Items[3].StringValue, Args, Kw);
end;

procedure RunOp(const Op: TJsonValue);
var
  K, Id: string;
  It: TJsonValue;
  Buf: TStringStream;
  HS: array of TLogHandler;
  I: Integer;
  AH: TLogHandler;
  Rec: TLogRecord;
  Tg: TLogHandler;
  D: Int64;
  Files: TStringArray;
begin
  K := Op.Items[0].StringValue;
  if K = 'tz' then
    ZoneTZ(Op.Items[1].StringValue)
  else if K = 'time' then
    ScNow := Op.Items[1].IntValue
  else if K = 'sh' then
  begin
    Buf := TStringStream.Create('');
    AppendStr(ScBufIds, Op.Items[1].StringValue);
    SetLength(ScBufs, Length(ScBufs) + 1);
    ScBufs[High(ScBufs)] := Buf;
    AddH(Op.Items[1].StringValue, TLogStreamHandler.CreateStream(Buf));
  end
  else if K = 'rot' then
    AddH(Op.Items[1].StringValue, TLogRotatingFileHandler.CreateRotating(
      P(Op.Items[2].StringValue), Op.Items[3].StringValue,
      Op.Items[4].IntValue, Op.Items[5].IntValue, '', Op.Items[6].BoolValue))
  else if K = 'timed' then
    AddH(Op.Items[1].StringValue, TLogTimedRotatingFileHandler.CreateTimed(
      P(Op.Items[2].StringValue), Op.Items[3].StringValue,
      Op.Items[4].IntValue, Op.Items[5].IntValue, '', Op.Items[6].BoolValue,
      Op.Items[7].BoolValue, AtTimeOf(Op.Items[8])))
  else if K = 'watch' then
    AddH(Op.Items[1].StringValue, TLogWatchedFileHandler.CreateWatched(
      P(Op.Items[2].StringValue), Op.Items[3].StringValue, '',
      Op.Items[4].BoolValue))
  else if K = 'buf' then
    AddH(Op.Items[1].StringValue,
      TLogBufferingHandler.CreateBuffering(Op.Items[2].IntValue))
  else if K = 'mem' then
  begin
    if Op.Items[4].Kind = jkNull then
      Tg := nil
    else
      Tg := H(Op.Items[4].StringValue);
    AddH(Op.Items[1].StringValue, TLogMemoryHandler.CreateMemory(
      Op.Items[2].IntValue, Op.Items[3].IntValue, Tg, Op.Items[5].BoolValue));
  end
  else if K = 'q' then
  begin
    AppendStr(ScQIds, Op.Items[1].StringValue);
    SetLength(ScQueues, Length(ScQueues) + 1);
    ScQueues[High(ScQueues)] := TLogQueue.Create(Op.Items[3].IntValue,
      Op.Items[2].StringValue = 'queue');
  end
  else if K = 'qh' then
    AddH(Op.Items[1].StringValue,
      TLogQueueHandler.CreateQueue(Q(Op.Items[2].StringValue)))
  else if K = 'ql' then
  begin
    It := Op.Items[3];
    HS := nil;
    SetLength(HS, Length(It.Items));
    for I := 0 to High(It.Items) do
      HS[I] := H(It.Items[I].StringValue);
    AppendStr(ScLIds, Op.Items[1].StringValue);
    SetLength(ScListeners, Length(ScListeners) + 1);
    ScListeners[High(ScListeners)] := TLogQueueListener.Create(
      Q(Op.Items[2].StringValue), HS, Op.Items[4].BoolValue);
  end
  else if K = 'qlstart' then
  begin
    Lsn(Op.Items[1].StringValue).Start;
    AppendStr(ScRunning, Op.Items[1].StringValue);
  end
  else if K = 'qlstop' then
  begin
    Lsn(Op.Items[1].StringValue).Stop;
    RemoveStr(ScRunning, Op.Items[1].StringValue);
  end
  else if K = 'qget' then
  begin
    try
      ScOut.Add('G:' + RecSummary(Q(Op.Items[1].StringValue).Get(False)));
    except
      on E: ELoggingError do
        if E.PyType = 'queue.Empty' then
          ScOut.Add('G:Empty')
        else
          raise;
    end;
  end
  else if K = 'fmt' then
    H(Op.Items[1].StringValue).Formatter :=
      TLogFormatter.Create(Op.Items[2].StringValue)
  else if K = 'hlvl' then
    H(Op.Items[1].StringValue).SetLevel(Integer(Op.Items[2].IntValue))
  else if K = 'add' then
    LogGetLogger(Op.Items[1].StringValue).AddHandler(
      H(Op.Items[2].StringValue))
  else if K = 'llvl' then
    LogGetLogger(Op.Items[1].StringValue).SetLevel(
      Integer(Op.Items[2].IntValue))
  else if K = 'log' then
    DoLogOp(Op)
  else if K = 'namer' then
  begin
    AH := H(Op.Items[1].StringValue);
    if Op.Items[2].StringValue = 'gz' then
      TLogBaseRotatingHandler(AH).Namer := @Hooks.Gz
    else
      TLogBaseRotatingHandler(AH).Namer := @Hooks.Pre;
  end
  else if K = 'rotator' then
    TLogBaseRotatingHandler(H(Op.Items[1].StringValue)).Rotator :=
      @Hooks.RotMark
  else if K = 'write' then
  begin
    WriteBytes(P(Op.Items[1].StringValue), Op.Items[2].StringValue);
    SetMTime(P(Op.Items[1].StringValue), Trunc(ScNow));
  end
  else if K = 'mtime' then
    SetMTime(P(Op.Items[1].StringValue), Op.Items[2].IntValue)
  else if K = 'mv' then
  begin
    if FileExists(P(Op.Items[1].StringValue)) then
    begin
      if not RenameFile(P(Op.Items[1].StringValue),
        P(Op.Items[2].StringValue)) then
        raise Exception.Create('rename failed');
    end
    else
      ScOut.Add('NOFILE');
  end
  else if K = 'rm' then
  begin
    if FileExists(P(Op.Items[1].StringValue)) then
    begin
      if not DeleteFile(P(Op.Items[1].StringValue)) then
        raise Exception.Create('remove failed');
    end
    else
      ScOut.Add('NOFILE');
  end
  else if K = 'mkdir' then
    CreateDir(P(Op.Items[1].StringValue))
  else if K = 'ls' then
    ScOut.Add(Listing(ScDir))
  else if K = 'close' then
    H(Op.Items[1].StringValue).Close
  else if K = 'flush' then
    H(Op.Items[1].StringValue).Flush
  else if K = 'target' then
  begin
    AH := H(Op.Items[1].StringValue);
    if not (AH is TLogMemoryHandler) then
      raise ELoggingError.CreatePy('AttributeError', 'setTarget');
    if Op.Items[2].Kind = jkNull then
      TLogMemoryHandler(AH).SetTarget(nil)
    else
      TLogMemoryHandler(AH).SetTarget(H(Op.Items[2].StringValue));
  end
  else if K = 'roll' then
    TLogBaseRotatingHandler(H(Op.Items[1].StringValue)).DoRollover
  else if K = 'should' then
  begin
    Rec := LogRecordCreate('x', Op.Items[2].IntValue, '/src/app.py', 7,
      Op.Items[3].StringValue, PyTuple([]), LogExcInfoNone);
    ScOut.Add('S:' + BoolRepr(TLogBaseRotatingHandler(
      H(Op.Items[1].StringValue)).ShouldRollover(Rec)));
  end
  else if K = 'compute' then
    ScOut.Add('C:' + IntToStr(TLogTimedRotatingFileHandler(
      H(Op.Items[1].StringValue)).ComputeRollover(Op.Items[2].IntValue)))
  else if K = 'files' then
  begin
    Files := TLogTimedRotatingFileHandler(
      H(Op.Items[1].StringValue)).GetFilesToDelete;
    Id := 'F:';
    for I := 0 to High(Files) do
    begin
      if I > 0 then
        Id := Id + ',';
      Id := Id + ExtractFileName(Files[I]);
    end;
    ScOut.Add(Id);
  end
  else if K = 'attr' then
  begin
    AH := H(Op.Items[1].StringValue);
    if AH is TLogTimedRotatingFileHandler then
      with TLogTimedRotatingFileHandler(AH) do
        ScOut.Add('A:' + When + ' ' + IntToStr(Interval) + ' ' + Suffix +
          ' ' + IntToStr(RolloverAt) + ' ' + IntToStr(BackupCount))
    else if AH is TLogRotatingFileHandler then
      with TLogRotatingFileHandler(AH) do
        ScOut.Add('A:' + Mode + ' ' + IntToStr(MaxBytes) + ' ' +
          IntToStr(BackupCount))
    else if AH is TLogMemoryHandler then
      with TLogMemoryHandler(AH) do
        ScOut.Add('A:' + IntToStr(Length(Buffer)) + ' ' +
          IntToStr(Capacity) + ' ' + IntToStr(FlushLevel) + ' ' +
          BoolRepr(Target = nil))
    else if AH is TLogBufferingHandler then
      with TLogBufferingHandler(AH) do
        ScOut.Add('A:' + IntToStr(Length(Buffer)) + ' ' +
          IntToStr(Capacity))
    else if AH is TLogWatchedFileHandler then
      with TLogWatchedFileHandler(AH) do
      begin
        D := Dev;
        ScOut.Add('A:' + BoolRepr(D = -1) + ' ' +
          BoolRepr(Stream = nil));
      end;
  end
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
  ZoneTZ('UTC');
  Inc(ScSeq);
  ScDir := IncludeTrailingPathDelimiter(RootDir) + 'scn' + IntToStr(ScSeq);
  ForceDirectories(ScDir);
  ScNow := 1700000000.0;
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
    for I := 0 to High(ScRunning) do
      Lsn(ScRunning[I]).Stop;
    for I := High(ScHList) downto 0 do
      try
        H(ScHList[I]).Close;
      except
        on E: Exception do
          ScOut.Add('close ' + ErrText(E));
      end;
    for I := 0 to High(ScBufIds) do
      ScOut.Add(ScBufIds[I] + '=' + PythonReprStr(ScBufs[I].DataString));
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
    { messages hold repr()s of paths, and the stderr line is a repr() of
      them again: each level doubles the backslashes }
    Esc := ScDir;
    for I := 1 to 2 do
    begin
      Esc := StringReplace(Esc, '\', '\\', [rfReplaceAll]);
      Got := StringReplace(Got, Esc, '<D>', [rfReplaceAll]);
    end;
    Got := StringReplace(Got, '<D>\\\\', '<D>/', [rfReplaceAll]);
    Got := StringReplace(Got, '<D>\\', '<D>/', [rfReplaceAll]);
    Got := StringReplace(Got, '<D>\', '<D>/', [rfReplaceAll]);
    {$ENDIF}
  finally
    ScOut.Free;
    for I := 0 to High(ScListeners) do
      ScListeners[I].Free;
    LogResetForTests;
    for I := 0 to High(ScHandlers) do
      ScHandlers[I].Free;
    for I := 0 to High(ScQueues) do
      ScQueues[I].Free;
    for I := 0 to High(ScBufs) do
      ScBufs[I].Free;
    ScStderr.Free;
    LogStderr := nil;
    LogTimeHook := nil;
    LogFindCallerHook := nil;
    ScIds := nil;
    ScHandlers := nil;
    ScHList := nil;
    ScBufIds := nil;
    ScBufs := nil;
    ScQIds := nil;
    ScQueues := nil;
    ScLIds := nil;
    ScListeners := nil;
    ScRunning := nil;
    RemoveTree(ScDir);
  end;
  CheckStr(Expected, Got, What);
end;

procedure TestGoldens;
var
  I, Only: Integer;
  Parts: TStringArray;
  C: TJsonValue;
  What: string;
begin
  Only := StrToIntDef(GetEnvironmentVariable('LHCASE'), -1);
  for I := 0 to LhGoldenCount - 1 do
  begin
    if (Only >= 0) and (I <> Only) then
      Continue;
    Parts := Split(LhGoldens[I], #1);
    C := JsonParse(Parts[1]);
    What := 'golden ' + IntToStr(I) + ' ' + Parts[0] + ' ' + Parts[1];
    if Parts[0] = 'cr' then
      RunCr(C, Parts[2], What)
    else
    begin
      {$IFDEF WINDOWS}
      if G(C, 'posix').BoolValue then
      begin
        Inc(SkipCount);
        Continue;
      end;
      {$ENDIF}
      RunScn(C, Parts[2], What);
    end;
  end;
end;

{ Values from CPython 3.12.13: queue.Queue().task_done() raises
  ValueError, SimpleQueue has no task_done, QueueListener.stop() twice
  raises AttributeError (its sentinel is
  still enqueued: qsize() 1), and logging.shutdown() honours a MemoryHandler's
  flushOnClose ('' and 1 buffered record; then 'flushed\n' and 0). }
procedure TestManual;
var
  Qu: TLogQueue;
  L: TLogQueueListener;
  Got: string;
  Buf: TStringStream;
  SH: TLogStreamHandler;
  M1, M2: TLogMemoryHandler;
  Lg: TLogLogger;
begin
  LogResetForTests;
  Qu := TLogQueue.Create;
  try
    try
      Qu.TaskDone;
      Got := 'no error';
    except
      on E: Exception do
        Got := ErrText(E);
    end;
    CheckStr('E:ValueError:task_done() called too many times', Got,
      'task_done too many');
    L := TLogQueueListener.Create(Qu, []);
    try
      L.Start;
      L.Stop;
      try
        L.Stop;
        Got := 'no error';
      except
        on E: Exception do
          Got := ErrText(E);
      end;
      CheckStr('E:AttributeError:''NoneType'' object has no attribute ''join''',
        Got, 'stop twice');
    finally
      L.Free;
    end;
    { the second stop() still enqueued its sentinel: qsize() == 1 }
    Check(Qu.QSize = 1, 'second sentinel left');
    Qu.GetNoWait;
    Qu.TaskDone;
    Qu.Join;
    Check(Qu.Empty, 'queue drained');
  finally
    Qu.Free;
  end;
  Qu := TLogQueue.Create(0, False);
  try
    Check(not Qu.HasTaskDone, 'SimpleQueue has no task_done');
  finally
    Qu.Free;
  end;

  Buf := TStringStream.Create('');
  SH := TLogStreamHandler.CreateStream(Buf);
  M1 := TLogMemoryHandler.CreateMemory(10, LOG_ERROR, SH, False);
  M2 := nil;
  try
    Lg := LogGetLogger('z');
    Lg.AddHandler(M1);
    Lg.Warning('kept');
    LogShutdown;
    CheckStr('', Buf.DataString, 'shutdown without flushOnClose');
    Check(Length(M1.Buffer) = 1, 'record kept in buffer');
    M2 := TLogMemoryHandler.CreateMemory(10, LOG_ERROR, SH);
    Lg.RemoveHandler(M1);
    Lg.AddHandler(M2);
    Lg.Warning('flushed');
    LogShutdown;
    CheckStr('flushed'#10, Buf.DataString, 'shutdown with flushOnClose');
    Check(Length(M2.Buffer) = 0, 'buffer flushed');
  finally
    LogResetForTests;
    M2.Free;
    M1.Free;
    SH.Free;
    Buf.Free;
  end;
end;

type
  { keeps the events, where there is no log }
  TEventRecorder = class(TLogNTEventLogHandler)
  public
    procedure AddSource; override;
    procedure ReportEvent(EventId, Category: LongWord; Kind: Word;
      const Text: string); override;
  protected
    function Available: Boolean; override;
  end;

var
  Events: string;

procedure TEventRecorder.AddSource;
begin
  Events := Events + 'source ' + AppName + ' ' + LogType + '|';
  { an ordinary user may not do this }
  raise PyErrors.EPyOSError.CreateWin(5, 13, 'Access is denied', '');
end;

procedure TEventRecorder.ReportEvent(EventId, Category: LongWord; Kind: Word;
  const Text: string);
begin
  Events := Events + IntToStr(EventId) + ' ' + IntToStr(Category) + ' ' +
    IntToStr(Kind) + ' ' + Text + '|';
end;

function TEventRecorder.Available: Boolean;
begin
  Result := True;
end;

procedure TestEventLog;
var
  Log: TLogLogger;
  Recorder: TEventRecorder;
  {$IFDEF WINDOWS}
  Real: TLogNTEventLogHandler;
  {$ENDIF}
begin
  Events := '';
  Recorder := TEventRecorder.CreateEventLog('prog');
  Log := Logging.LogGetLogger('eventlog');
  Log.Propagate := False;
  Log.SetLevel(1);
  Log.AddHandler(Recorder);
  Log.Debug('d');
  Log.Info('i');
  Log.Warning('w');
  Log.Error('e');
  Log.Critical('c');
  Log.Log(7, 'own');
  Log.RemoveHandler(Recorder);
  Recorder.Free;
  CheckStr('source prog Application|1 0 4 d|1 0 4 i|1 0 2 w|1 0 1 e|' +
    '1 0 1 c|1 0 1 own|', Events, 'NTEventLogHandler');
  {$IFDEF WINDOWS}
  { it writes to the registry and to the log of the computer, so only on a
    computer that is there for tests }
  if SysUtils.GetEnvironmentVariable('CI') <> '' then
  begin
    Real := TLogNTEventLogHandler.CreateEventLog('python_to_pascal test');
    Log.AddHandler(Real);
    { HandleError would write to stderr; ReportEvent raises }
    Real.ReportEvent(1, 0, EVENTLOG_INFORMATION_TYPE, 'a test');
    Log.Info('another test');
    Log.RemoveHandler(Real);
    Real.Free;
    Check(True, 'the event log of Windows');
  end;
  {$ENDIF}
end;

procedure Setup;
var
  I: Integer;
begin
  HadTZ := GetEnvironmentVariable('TZ') <> '';
  SavedTZ := GetEnvironmentVariable('TZ');
  RootDir := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'lhtest' +
    IntToStr(GetProcessID);
  if DirectoryExists(RootDir) then
    RemoveTree(RootDir);
  ForceDirectories(RootDir);
  ZoneDir := IncludeTrailingPathDelimiter(RootDir) + 'zones';
  ForceDirectories(ZoneDir);
  SetLength(ZonePaths, LhZoneCount);
  for I := 0 to LhZoneCount - 1 do
  begin
    ZonePaths[I] := IncludeTrailingPathDelimiter(ZoneDir) + 'z' + IntToStr(I);
    WriteBytes(ZonePaths[I], HexToBytes(LhZoneData[I]));
  end;
  Hooks := THooks.Create;
end;

procedure TearDown;
begin
  Hooks.Free;
  RestoreTZ;
  RemoveTree(RootDir);
end;

begin
  PassCount := 0;
  FailCount := 0;
  SkipCount := 0;
  Setup;
  try
    TestGoldens;
    if GetEnvironmentVariable('LHCASE') = '' then
    begin
      TestManual;
      TestEventLog;
    end;
  finally
    TearDown;
  end;
  WriteLn(Format('LoggingHandlers: %d passed, %d failed, %d skipped',
    [PassCount, FailCount, SkipCount]));
  if FailCount > 0 then
    Halt(1);
end.
