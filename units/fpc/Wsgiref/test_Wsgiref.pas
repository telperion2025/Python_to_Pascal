program test_Wsgiref;

{ Console test runner for Wsgiref. Expected values from
  real CPython 3.12 wsgiref probed 2026-12-14 over
  scripted fake-server streams (handler Date pinned
  via ClockNow=1700000000).
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, Classes, PyTypes, StringX, Wsgiref;
var Acc: string;
var PassCount, FailCount: Integer;
var FW: TFileWrapper;
var Cli: TWsgiHandler;
var Val: TWsgiValidator;
var CliOK: Boolean;
var InStream: TStringStream;
var OutStream: TStringStream;
var ErrStream: TStringStream;
var BaseEnv: TWsgiEnviron;
var InStreamSeed: string;
var Env1, Env2: TWsgiEnviron;
var Hdr: THeaders;
var Res: TWsgiResult;
var Written: string;
var CapStatus: string;
var CapPairs: TWsgiHeaderPairs;
var ShiftName: string;
var ShiftOk: Boolean;
type
  TApps = class
    procedure AppSimple(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppOneLine(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppWrite(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppError(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppExcInfo(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppExcInfoVal(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppDoubleStart(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppEnviron(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppOk(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppBadStatus(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppStatusWarn(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppStatusHeader(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppNoCt(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppCt204(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppRead(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppReadline(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppCloseInput(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppErrorsWrite(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppBadHeaderName(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppBadHeaderValue(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppNoStart(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    procedure AppFileWrap(Env: TWsgiEnviron;
      SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
    function CaptureSR(const Status: string;
      const Headers: TWsgiHeaderPairs;
      HasExcInfo: Boolean): TWsgiWriteMethod;
    procedure SinkWrite(const Data: string);
  end;
var Apps: TApps;
procedure TApps.SinkWrite(const Data: string);
begin
end;
function TApps.CaptureSR(const Status: string;
  const Headers: TWsgiHeaderPairs;
  HasExcInfo: Boolean): TWsgiWriteMethod;
begin
  CapStatus := Status;
  CapPairs := Headers;
  Result := @Self.SinkWrite;
end;
function PairsOf(const Names, Values: TStringArray): TWsgiHeaderPairs;
var J: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(Names));
  for J := 0 to High(Names) do
    Result[J] := WsgiHeaderPair(Names[J], Values[J]);
end;
function MakeEnv(const Pairs: TWsgiHeaderPairs): TWsgiEnviron;
var J: Integer;
begin
  Result := TWsgiEnviron.Create;
  for J := 0 to High(Pairs) do
    Result.SetStr(Pairs[J].Name, Pairs[J].Value);
end;
procedure PairArr(const Pairs: TWsgiHeaderPairs;
  out Names, Values: TStringArray);
var J: Integer;
begin
  Names := nil;
  Values := nil;
  SetLength(Names, System.Length(Pairs));
  SetLength(Values, System.Length(Pairs));
  for J := 0 to High(Pairs) do
  begin
    Names[J] := Pairs[J].Name;
    Values[J] := Pairs[J].Value;
  end;
end;
function HexOf(const B: TByteArray): string;
const H: string = '0123456789abcdef';
var J: Integer;
begin
  Result := '';
  for J := 0 to High(B) do
    Result := Result + H[(B[J] shr 4) + 1] + H[(B[J] and 15) + 1];
end;
function StrBytesOf(const S: string): TByteArray;
var J: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for J := 1 to System.Length(S) do Result[J-1] := Byte(S[J]);
end;
function ErrCat(E: Exception): string;
begin
  if E is EWsgiAssertError then Result := 'AssertionError ' + E.Message
  else if E is EWsgiValueError then Result := 'ValueError ' + E.Message
  else if E is EWsgiKeyError then Result := 'KeyError ' + E.Message
  else if E is EWsgiRuntimeError then Result := 'RuntimeError ' + E.Message
  else if E is EWsgiTypeError then Result := 'TypeError ' + E.Message
  else Result := 'Other ' + E.ClassName + ' ' + E.Message;
end;
procedure AddLog(const S: string);
begin
  if Acc <> '' then Acc := Acc + #10;
  Acc := Acc + S;
end;
procedure Chk(const Got, Exp: string);
begin
  if Got <> Exp then
  begin
    Inc(FailCount);
    WriteLn('FAIL');
    WriteLn(' exp=[', Exp, ']');
    WriteLn(' got=[', Got, ']');
  end
  else
    Inc(PassCount);
end;
function HeaderPairsRepr(const P: TWsgiHeaderPairs): string;
var J: Integer;
begin
  Result := '[';
  for J := 0 to High(P) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + '(' + PythonReprStr(P[J].Name) + ', ' +
      PythonReprStr(P[J].Value) + ')';
  end;
  Result := Result + ']';
end;
function StrListRepr(const A: TStringArray): string;
var J: Integer;
begin
  Result := '[';
  for J := 0 to High(A) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + PythonReprStr(A[J]);
  end;
  Result := Result + ']';
end;
function EnvSortedLinesRepr(Env: TWsgiEnviron): TStringArray;
var J, K: Integer; Tmp: string;
begin
  Result := nil;
  SetLength(Result, Env.Count);
  for J := 0 to Env.Count - 1 do
    Result[J] := Env.KeyAt(J);
  for J := 1 to High(Result) do
  begin
    Tmp := Result[J];
    K := J - 1;
    while (K >= 0) and (Result[K] > Tmp) do
    begin
      Result[K + 1] := Result[K];
      Dec(K);
    end;
    Result[K + 1] := Tmp;
  end;
  for J := 0 to High(Result) do
    Result[J] := Result[J] + '=' + Env.EntryRepr(Result[J]);
end;
procedure AddEnvLines(Env: TWsgiEnviron);
var Lines: TStringArray; J: Integer;
begin
  Lines := EnvSortedLinesRepr(Env);
  for J := 0 to High(Lines) do
    AddLog('env ' + Lines[J]);
end;
procedure AppLinesCommon(const Status: string;
  const Pairs: TWsgiHeaderPairs;
  const BodyLines: TStringArray;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
begin
  SR(Status, Pairs, False);
  Result.KindFile := False;
  Result.FileWrap := nil;
  Result.Lines := BodyLines;
end;
procedure TApps.AppSimple(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
var P: TWsgiHeaderPairs; L: TStringArray;
begin
  P := PairsOf(['Content-Type', 'X-Test'], ['text/plain', 'yes']);
  L := nil; SetLength(L, 2); L[0] := 'Hello'; L[1] := ' World';
  AppLinesCommon('200 OK', P, L, SR, Result);
end;
procedure TApps.AppOneLine(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
var P: TWsgiHeaderPairs; L: TStringArray;
begin
  P := PairsOf(['Content-Type'], ['text/plain']);
  L := nil; SetLength(L, 1); L[0] := 'only';
  AppLinesCommon('200 OK', P, L, SR, Result);
end;
procedure TApps.AppWrite(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
var P: TWsgiHeaderPairs; W: TWsgiWriteMethod; L: TStringArray;
begin
  P := PairsOf(['Content-Type'], ['text/plain']);
  W := SR('200 OK', P, False);
  W('chunk1');
  W('chunk2');
  L := nil;
  Result.KindFile := False;
  Result.FileWrap := nil;
  Result.Lines := L;
end;
procedure TApps.AppError(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
begin
  raise Exception.Create('boom');
end;
procedure TApps.AppExcInfo(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
var P: TWsgiHeaderPairs; L: TStringArray;
begin
  try
    raise Exception.Create('inner problem');
  except
    on E: Exception do
    begin
      P := PairsOf(['Content-Type'], ['text/plain']);
      SR('500 Error', P, True);
    end;
  end;
  L := nil; SetLength(L, 1); L[0] := 'error page';
  Result.KindFile := False;
  Result.FileWrap := nil;
  Result.Lines := L;
end;
procedure TApps.AppDoubleStart(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
var P: TWsgiHeaderPairs; L: TStringArray;
begin
  P := PairsOf(['Content-Type'], ['text/plain']);
  SR('200 OK', P, False);
  SR('200 OK', P, False);
  L := nil; SetLength(L, 1); L[0] := 'never';
  Result.KindFile := False;
  Result.FileWrap := nil;
  Result.Lines := L;
end;
procedure TApps.AppEnviron(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
var Keys: TStringArray; J: Integer; Body: string; P: TWsgiHeaderPairs;
  L: TStringArray;
begin
  Keys := nil;
  SetLength(Keys, 17);
  Keys[0] := 'REQUEST_METHOD'; Keys[1] := 'PATH_INFO';
  Keys[2] := 'QUERY_STRING'; Keys[3] := 'SCRIPT_NAME';
  Keys[4] := 'SERVER_PROTOCOL'; Keys[5] := 'SERVER_NAME';
  Keys[6] := 'SERVER_PORT'; Keys[7] := 'HTTP_HOST';
  Keys[8] := 'CONTENT_TYPE'; Keys[9] := 'CONTENT_LENGTH';
  Keys[10] := 'HTTP_X_TEST'; Keys[11] := 'HTTPS';
  Keys[12] := 'wsgi.url_scheme'; Keys[13] := 'wsgi.version';
  Keys[14] := 'wsgi.run_once'; Keys[15] := 'wsgi.multithread';
  Keys[16] := 'wsgi.multiprocess';
  Body := '';
  for J := 0 to High(Keys) do
  begin
    if J > 0 then Body := Body + #10;
    Body := Body + Keys[J] + '=' + Env.EntryRepr(Keys[J]);
  end;
  P := PairsOf(['Content-Type'], ['text/plain; charset=utf-8']);
  L := nil; SetLength(L, 1); L[0] := Body;
  AppLinesCommon('200 OK', P, L, SR, Result);
end;
procedure TApps.AppFileWrap(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
var P: TWsgiHeaderPairs;
begin
  P := PairsOf(['Content-Type'], ['application/octet-stream']);
  SR('200 OK', P, False);
  Result.KindFile := True;
  Result.Lines := nil;
  Result.FileWrap := TFileWrapper.Create(
    TStringStream.Create('file-data-1234'));
end;

function AppMethodOf(const Name: string): TWsgiAppMethod; forward;
function BoolRepr(B: Boolean): string;
begin
  if B then Result := 'True' else Result := 'False';
end;
function BytesReprOf(const B: string): string;
var J, V: Integer; Q: Char; HasSq, HasDq: Boolean;
begin
  HasSq := False; HasDq := False;
  for J := 1 to System.Length(B) do
  begin
    if B[J] = Chr(39) then HasSq := True;
    if B[J] = '"' then HasDq := True;
  end;
  if HasSq and (not HasDq) then Q := '"' else Q := Chr(39);
  Result := 'b' + Q;
  for J := 1 to System.Length(B) do
  begin
    V := Byte(B[J]);
    if V = Byte(Q) then Result := Result + '\' + Q
    else if V = 92 then Result := Result + '\\'
    else if V = 10 then Result := Result + '\n'
    else if V = 13 then Result := Result + '\r'
    else if V = 9 then Result := Result + '\t'
    else if (V >= 32) and (V < 127) then Result := Result + Chr(V)
    else Result := Result + Format('\x%02x', [V]);
  end;
  Result := Result + Q;
end;
function BytesListReprOf(const A: TStringArray): string;
var J: Integer;
begin
  Result := '';
  for J := 0 to High(A) do
    Result := Result + BytesReprOf(A[J]);
end;
function ShiftReprOf(Ok: Boolean; const Nm: string): string;
begin
  if Ok then Result := PythonReprStr(Nm) else Result := 'None';
end;
var ShiftRepr: string;
procedure SetupHandlerRun(const Pairs: TWsgiHeaderPairs;
  const AppName: string; Cgi: Boolean);
begin
  InStream := TStringStream.Create('');
  OutStream := TStringStream.Create('');
  ErrStream := TStringStream.Create('');
  BaseEnv := MakeEnv(Pairs);
  Cli := TWsgiHandler.Create(InStream, OutStream, ErrStream,
    BaseEnv, False, False, not Cgi);
  Cli.OsEnviron := TWsgiEnviron.Create;
  Cli.ServerSoftware := 'WSGIServer/0.2 CPython/3.12.16';
  Cli.ClockNow := 1700000000;
  Cli.Run(AppMethodOf(AppName));
  AddLog('run ok');
  AddLog('sent ' + HexOf(StrBytesOf(OutStream.DataString)));
  Cli.Free;
  BaseEnv.Free;
  InStream.Free;
  OutStream.Free;
  ErrStream.Free;
end;

procedure SetLines(out Result: TWsgiResult;
  const Lines: TStringArray);
begin
  Result.KindFile := False;
  Result.FileWrap := nil;
  Result.Lines := Lines;
end;
procedure TApps.AppOk(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
begin
  SR('200 OK', PairsOf(['Content-Type'], ['text/plain']), False);
  SetLines(Result, ['ok']);
end;
procedure TApps.AppBadStatus(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
begin
  SR('20 OK', PairsOf(['Content-Type'], ['text/plain']), False);
  SetLines(Result, ['x']);
end;
procedure TApps.AppStatusWarn(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
begin
  SR('200', PairsOf(['Content-Type'], ['text/plain']), False);
  SetLines(Result, ['x']);
end;
procedure TApps.AppStatusHeader(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
begin
  SR('200 OK', PairsOf(['Status', 'Content-Type'],
    ['200 OK', 'text/plain']), False);
  SetLines(Result, ['x']);
end;
procedure TApps.AppNoCt(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
begin
  SR('200 OK', PairsOf(['X-A'], ['1']), False);
  SetLines(Result, ['x']);
end;
procedure TApps.AppCt204(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
begin
  SR('204 No Content', PairsOf(['Content-Type'],
    ['text/plain']), False);
  SetLines(Result, ['']);
end;
procedure TApps.AppRead(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
var Stream: TStream; Buf: array[0..4] of Byte; N: Integer; S: string;
begin
  Stream := Env.GetStream('wsgi.input');
  N := Integer(Stream.Read(Buf[0], 5));
  SetLength(S, N);
  if N > 0 then Move(Buf[0], S[1], N);
  SR('200 OK', PairsOf(['Content-Type'], ['text/plain']), False);
  SetLines(Result, [S]);
end;
procedure TApps.AppReadline(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
var Stream: TStream; Line: string;
begin
  Stream := Env.GetStream('wsgi.input');
  Line := (Stream as TInputWrapper).Readline(-1);
  SR('200 OK', PairsOf(['Content-Type'], ['text/plain']), False);
  SetLines(Result, [Line]);
end;
procedure TApps.AppCloseInput(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
var Stream: TStream;
begin
  Stream := Env.GetStream('wsgi.input');
  (Stream as TInputWrapper).CloseIt;
  SR('200 OK', PairsOf(['Content-Type'], ['text/plain']), False);
  SetLines(Result, ['x']);
end;
procedure TApps.AppErrorsWrite(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
var Stream: TStream;
begin
  Stream := Env.GetStream('wsgi.errors');
  (Stream as TErrorWrapper).WriteString('log-line' + #10);
  SR('200 OK', PairsOf(['Content-Type'], ['text/plain']), False);
  SetLines(Result, ['ok']);
end;
procedure TApps.AppBadHeaderName(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
begin
  SR('200 OK', PairsOf(['Bad Name', 'Content-Type'],
    ['x', 'text/plain']), False);
  SetLines(Result, ['x']);
end;
procedure TApps.AppBadHeaderValue(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
begin
  SR('200 OK', PairsOf(['X-A', 'Content-Type'],
    ['a' + Chr(1) + 'b', 'text/plain']), False);
  SetLines(Result, ['x']);
end;
procedure TApps.AppExcInfoVal(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
begin
  try
    raise Exception.Create('inner');
  except
    on E: Exception do
      SR('500 Error', PairsOf(['Content-Type'],
        ['text/plain']), True);
  end;
  SetLines(Result, ['errpage']);
end;
procedure TApps.AppNoStart(Env: TWsgiEnviron;
  SR: TWsgiStartResponseMethod; out Result: TWsgiResult);
begin
  SetLines(Result, ['x']);
end;

function AppOfVal(const Name: string): TWsgiAppMethod;
begin
  if Name = 'bad_status' then Result := @Apps.AppBadStatus
  else if Name = 'status_warn' then Result := @Apps.AppStatusWarn
  else if Name = 'status_header' then Result := @Apps.AppStatusHeader
  else if Name = 'no_ct' then Result := @Apps.AppNoCt
  else if Name = 'ct204' then Result := @Apps.AppCt204
  else if Name = 'read' then Result := @Apps.AppRead
  else if Name = 'readline' then Result := @Apps.AppReadline
  else if Name = 'close_input' then Result := @Apps.AppCloseInput
  else if Name = 'errors_write' then Result := @Apps.AppErrorsWrite
  else if Name = 'bad_header_name' then Result := @Apps.AppBadHeaderName
  else if Name = 'bad_header_value' then Result := @Apps.AppBadHeaderValue
  else if Name = 'exc_info' then Result := @Apps.AppExcInfoVal
  else if Name = 'no_start' then Result := @Apps.AppNoStart
  else Result := @Apps.AppOk;
end;
procedure RunCaseVal(const AppName, Unused: string);
var J: Integer;
begin
  InStream := TStringStream.Create(InStreamSeed);
  OutStream := TStringStream.Create('');
  ErrStream := TStringStream.Create('');
  Cli := TWsgiHandler.Create(InStream, OutStream, ErrStream,
    BaseEnv, False, False, True);
  Cli.OsEnviron := TWsgiEnviron.Create;
  Cli.ServerSoftware := 'WSGIServer/0.2 TestVal/1.0';
  Cli.ClockNow := 1700000000;
  Val := TWsgiValidator.CreateValidator(AppOfVal(AppName));
  Cli.Run(@Val.LintApp);
  AddLog('run ok');
  for J := 0 to High(Val.WarningsList) do
    AddLog('warn ' + Val.WarningsList[J]);
  AddLog('sent ' + HexOf(StrBytesOf(OutStream.DataString)));
  Val.Free;
  Cli.Free;
  InStream.Free;
  OutStream.Free;
  ErrStream.Free;
end;
function AppMethodOf(const Name: string): TWsgiAppMethod;
begin
  if Name = 'simple' then Result := @Apps.AppSimple
  else if Name = 'one_line' then Result := @Apps.AppOneLine
  else if Name = 'write' then Result := @Apps.AppWrite
  else if Name = 'error' then Result := @Apps.AppError
  else if Name = 'exc_info' then Result := @Apps.AppExcInfo
  else if Name = 'double_start' then Result := @Apps.AppDoubleStart
  else if Name = 'environ' then Result := @Apps.AppEnviron
  else Result := @Apps.AppFileWrap;
end;

begin
  PassCount := 0;
  FailCount := 0;
  Acc := '';
  Apps := TApps.Create;
  try
    Hdr := THeaders.CreateFromPairs(PairsOf(['Content-Type', 'X-A', 'X-A'], ['text/plain', '1', '2']));
    AddLog(Format('len %d', [Hdr.Count]));
    AddLog('repr ' + Hdr.Repr);
    AddLog('str ' + PythonReprStr(Hdr.AsString));
    AddLog('get ' + PythonReprStr(Hdr.GetOrDefault('x-a', '')));
    AddLog('getall ' + StrListRepr(Hdr.GetAll('X-A')));
    AddLog('keys ' + StrListRepr(Hdr.Keys));
    AddLog('values ' + StrListRepr(Hdr.Values));
    AddLog('has ' + BoolRepr(Hdr.Contains('content-type')));
    Hdr.SetItem('X-A', '9');
    AddLog('after_set ' + Hdr.Repr);
    AddLog('setdefault ' + PythonReprStr(Hdr.SetDefault('X-A', 'zz')));
    AddLog('setdefault2 ' + PythonReprStr(Hdr.SetDefault('X-New', 'nv')));
    Hdr.DelItem('X-Missing');
    AddLog('after_del_missing ' + Hdr.Repr);
    Hdr.AddHeader('Content-Disposition', 'attachment', True, ['filename'], ['bud.gif'], [True]);
    Hdr.AddHeader('X-Empty', '', False, [], [], []);
    Hdr.AddHeader('X-Params', 'v', True, ['my_param', 'other'], ['', 'x y'], [False, True]);
    AddLog('final ' + Hdr.Repr);
    AddLog('finalstr ' + PythonReprStr(Hdr.AsString));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'len 3' + Chr(10) + 'repr Headers([(''Content-Type'', ''text/plain''), (''X-A'', ''1''), (''X-A'', ''2'')])' + Chr(10) + 'str ''Content-Type: text/plain' + Chr(92) + 'r' + Chr(92) + 'nX-A: 1' + Chr(92) + 'r' + Chr(92) + 'nX-A: 2' + Chr(92) + 'r' + Chr(92) + 'n' + Chr(92) + 'r' + Chr(92) + 'n''' + Chr(10) + 'get ''1''' + Chr(10) + 'getall [''1'', ''2'']' + Chr(10) + 'keys [''Content-Type'', ''X-A'', ''X-A'']' + Chr(10) + 'values [''text/plain'', ''1'', ''2'']' + Chr(10) + 'has True' + Chr(10) + 'after_set Headers([(''Content-Type'', ''text/plain''), (''X-A'', ''9'')])' + Chr(10) + 'setdefault ''9''' + Chr(10) + 'setdefault2 ''nv''' + Chr(10) + 'after_del_missing Headers([(''Content-Type'', ''text/plain''), (''X-A'', ''9''), (''X-New'', ''nv'')])' + Chr(10) + 'final Headers([(''Content-Type'', ''text/plain''), (''X-A'', ''9''), (''X-New'', ''nv''), (''Content-Disposition'', ''attachment; filename="bud.gif"''), (''X-Empty'', ''''), (''X-Params'', ''v; my-param; other="x y"'')])' + Chr(10) + 'finalstr ''Content-Type: text/plain' + Chr(92) + 'r' + Chr(92) + 'nX-A: 9' + Chr(92) + 'r' + Chr(92) + 'nX-New: nv' + Chr(92) + 'r' + Chr(92) + 'nContent-Disposition: attachment; filename="bud.gif"' + Chr(92) + 'r' + Chr(92) + 'nX-Empty: ' + Chr(92) + 'r' + Chr(92) + 'nX-Params: v; my-param; other="x y"' + Chr(92) + 'r' + Chr(92) + 'n' + Chr(92) + 'r' + Chr(92) + 'n''');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    Hdr := THeaders.CreateFromPairs(PairsOf(['Bad' + Chr(1) + 'Name'], ['x']));
    AddLog('badname ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Hdr := THeaders.CreateFromPairs(PairsOf(['X-Good'], ['a' + Chr(11) + 'b']));
    AddLog('badvalue ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR ValueError Control characters not allowed in headers' + Chr(10) + 'ERR ValueError Control characters not allowed in headers');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    Env1 := MakeEnv(PairsOf(['HTTPS'], ['yes']));
    AddLog('guess ' + PythonReprStr(GuessScheme(Env1)));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Env1 := MakeEnv(PairsOf(['HTTPS'], ['on']));
    AddLog('guess ' + PythonReprStr(GuessScheme(Env1)));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Env1 := MakeEnv(PairsOf(['HTTPS'], ['1']));
    AddLog('guess ' + PythonReprStr(GuessScheme(Env1)));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Env1 := MakeEnv(PairsOf(['HTTPS'], ['true']));
    AddLog('guess ' + PythonReprStr(GuessScheme(Env1)));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Env1 := MakeEnv(PairsOf([], []));
    AddLog('guess ' + PythonReprStr(GuessScheme(Env1)));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Env1 := MakeEnv(PairsOf(['wsgi.url_scheme', 'HTTP_HOST', 'SCRIPT_NAME'], ['http', 'example.com', '/app']));
    AddLog('app_uri ' + PythonReprStr(ApplicationUri(Env1)));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Env1 := MakeEnv(PairsOf(['wsgi.url_scheme', 'SERVER_NAME', 'SERVER_PORT', 'SCRIPT_NAME'], ['https', 'srv', '443', '']));
    AddLog('app_uri ' + PythonReprStr(ApplicationUri(Env1)));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Env1 := MakeEnv(PairsOf(['wsgi.url_scheme', 'SERVER_NAME', 'SERVER_PORT', 'SCRIPT_NAME'], ['http', 'srv', '8080', '/a b']));
    AddLog('app_uri ' + PythonReprStr(ApplicationUri(Env1)));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Env1 := MakeEnv(PairsOf(['wsgi.url_scheme', 'HTTP_HOST', 'SCRIPT_NAME', 'PATH_INFO', 'QUERY_STRING'], ['http', 'h', '', '/x y', 'a=1&b=2']));
    AddLog('req_uri ' + PythonReprStr(RequestUri(Env1, True)));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Env1 := MakeEnv(PairsOf(['wsgi.url_scheme', 'HTTP_HOST', 'SCRIPT_NAME', 'PATH_INFO', 'QUERY_STRING'], ['http', 'h', '/app', '/x;y=z,1', 'q']));
    AddLog('req_uri ' + PythonReprStr(RequestUri(Env1, False)));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'guess ''https''' + Chr(10) + 'guess ''https''' + Chr(10) + 'guess ''https''' + Chr(10) + 'guess ''http''' + Chr(10) + 'guess ''http''' + Chr(10) + 'app_uri ''http://example.com/app''' + Chr(10) + 'app_uri ''https://srv/''' + Chr(10) + 'app_uri ''http://srv:8080/a%20b''' + Chr(10) + 'req_uri ''http://h/x%20y?a=1&b=2''' + Chr(10) + 'req_uri ''http://h/app/x;y=z,1''');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    Env1 := MakeEnv(PairsOf(['PATH_INFO', 'SCRIPT_NAME'], ['/a/b/../c', '']));
    ShiftOk := ShiftPathInfo(Env1, ShiftName);
    ShiftRepr := ShiftReprOf(ShiftOk, ShiftName);
    AddLog('shift ' + ShiftRepr + Format(' script=%s path=%s', [PythonReprStr(Env1.GetStrDef('SCRIPT_NAME', '')), PythonReprStr(Env1.GetStrDef('PATH_INFO', ''))]));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'shift ''a'' script=''/a'' path=''/b/../c''');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    Env1 := MakeEnv(PairsOf(['PATH_INFO', 'SCRIPT_NAME'], ['/x/./y//z/', '/pre']));
    ShiftOk := ShiftPathInfo(Env1, ShiftName);
    ShiftRepr := ShiftReprOf(ShiftOk, ShiftName);
    AddLog('shift ' + ShiftRepr + Format(' script=%s path=%s', [PythonReprStr(Env1.GetStrDef('SCRIPT_NAME', '')), PythonReprStr(Env1.GetStrDef('PATH_INFO', ''))]));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Env1 := MakeEnv(PairsOf(['PATH_INFO', 'SCRIPT_NAME'], ['/', '/a']));
    ShiftOk := ShiftPathInfo(Env1, ShiftName);
    ShiftRepr := ShiftReprOf(ShiftOk, ShiftName);
    AddLog('shift ' + ShiftRepr + Format(' script=%s path=%s', [PythonReprStr(Env1.GetStrDef('SCRIPT_NAME', '')), PythonReprStr(Env1.GetStrDef('PATH_INFO', ''))]));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Env1 := MakeEnv(PairsOf(['PATH_INFO', 'SCRIPT_NAME'], ['', '']));
    ShiftOk := ShiftPathInfo(Env1, ShiftName);
    ShiftRepr := ShiftReprOf(ShiftOk, ShiftName);
    AddLog('shift ' + ShiftRepr + Format(' script=%s path=%s', [PythonReprStr(Env1.GetStrDef('SCRIPT_NAME', '')), PythonReprStr(Env1.GetStrDef('PATH_INFO', ''))]));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Env1 := MakeEnv(PairsOf(['PATH_INFO', 'SCRIPT_NAME'], ['/.', '']));
    ShiftOk := ShiftPathInfo(Env1, ShiftName);
    ShiftRepr := ShiftReprOf(ShiftOk, ShiftName);
    AddLog('shift ' + ShiftRepr + Format(' script=%s path=%s', [PythonReprStr(Env1.GetStrDef('SCRIPT_NAME', '')), PythonReprStr(Env1.GetStrDef('PATH_INFO', ''))]));
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'shift ''x'' script=''/pre/x'' path=''/y/z/''' + Chr(10) + 'shift '''' script=''/a/'' path=''''' + Chr(10) + 'shift None script='''' path=''''' + Chr(10) + 'shift None script='''' path=''''');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    Env1 := MakeEnv(PairsOf([], []));
    SetupTestingDefaults(Env1);
    AddEnvLines(Env1);
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Env1 := MakeEnv(PairsOf(['SERVER_NAME', 'HTTPS', 'PATH_INFO'], ['srv', 'yes', '/p']));
    SetupTestingDefaults(Env1);
    AddEnvLines(Env1);
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'env HTTP_HOST=''127.0.0.1''' + Chr(10) + 'env PATH_INFO=''/''' + Chr(10) + 'env REQUEST_METHOD=''GET''' + Chr(10) + 'env SCRIPT_NAME=''''' + Chr(10) + 'env SERVER_NAME=''127.0.0.1''' + Chr(10) + 'env SERVER_PORT=''80''' + Chr(10) + 'env SERVER_PROTOCOL=''HTTP/1.0''' + Chr(10) + 'env wsgi.errors=<stream>' + Chr(10) + 'env wsgi.input=<stream>' + Chr(10) + 'env wsgi.multiprocess=0' + Chr(10) + 'env wsgi.multithread=0' + Chr(10) + 'env wsgi.run_once=0' + Chr(10) + 'env wsgi.url_scheme=''http''' + Chr(10) + 'env wsgi.version=(1, 0)' + Chr(10) + 'env HTTPS=''yes''' + Chr(10) + 'env HTTP_HOST=''srv''' + Chr(10) + 'env PATH_INFO=''/p''' + Chr(10) + 'env REQUEST_METHOD=''GET''' + Chr(10) + 'env SERVER_NAME=''srv''' + Chr(10) + 'env SERVER_PORT=''443''' + Chr(10) + 'env SERVER_PROTOCOL=''HTTP/1.0''' + Chr(10) + 'env wsgi.errors=<stream>' + Chr(10) + 'env wsgi.input=<stream>' + Chr(10) + 'env wsgi.multiprocess=0' + Chr(10) + 'env wsgi.multithread=0' + Chr(10) + 'env wsgi.run_once=0' + Chr(10) + 'env wsgi.url_scheme=''https''' + Chr(10) + 'env wsgi.version=(1, 0)');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    AddLog('date ' + PythonReprStr(FormatDateTimeWsgi(0)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('date ' + PythonReprStr(FormatDateTimeWsgi(1700000000)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('date ' + PythonReprStr(FormatDateTimeWsgi(-1)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('date ' + PythonReprStr(FormatDateTimeWsgi(951782400)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('hop ' + PythonReprStr('Connection') + ' ' + BoolRepr(IsHopByHop('Connection')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('hop ' + PythonReprStr('TE') + ' ' + BoolRepr(IsHopByHop('TE')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('hop ' + PythonReprStr('Content-Length') + ' ' + BoolRepr(IsHopByHop('Content-Length')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('hop ' + PythonReprStr('transfer-encoding') + ' ' + BoolRepr(IsHopByHop('transfer-encoding')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('normpath ' + PythonReprStr('') + ' ' + PythonReprStr(PosixNormPath('')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('normpath ' + PythonReprStr('/') + ' ' + PythonReprStr(PosixNormPath('/')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('normpath ' + PythonReprStr('//') + ' ' + PythonReprStr(PosixNormPath('//')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('normpath ' + PythonReprStr('///a') + ' ' + PythonReprStr(PosixNormPath('///a')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('normpath ' + PythonReprStr('/a//b/./c/') + ' ' + PythonReprStr(PosixNormPath('/a//b/./c/')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('normpath ' + PythonReprStr('a/../../b') + ' ' + PythonReprStr(PosixNormPath('a/../../b')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('normpath ' + PythonReprStr('..') + ' ' + PythonReprStr(PosixNormPath('..')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('normpath ' + PythonReprStr('/..') + ' ' + PythonReprStr(PosixNormPath('/..')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'date ''Thu, 01 Jan 1970 00:00:00 GMT''' + Chr(10) + 'date ''Tue, 14 Nov 2023 22:13:20 GMT''' + Chr(10) + 'date ''Wed, 31 Dec 1969 23:59:59 GMT''' + Chr(10) + 'date ''Tue, 29 Feb 2000 00:00:00 GMT''' + Chr(10) + 'hop ''Connection'' True' + Chr(10) + 'hop ''TE'' True' + Chr(10) + 'hop ''Content-Length'' False' + Chr(10) + 'hop ''transfer-encoding'' True' + Chr(10) + 'normpath '''' ''.''' + Chr(10) + 'normpath ''/'' ''/''' + Chr(10) + 'normpath ''//'' ''//''' + Chr(10) + 'normpath ''///a'' ''/a''' + Chr(10) + 'normpath ''/a//b/./c/'' ''/a/b/c''' + Chr(10) + 'normpath ''a/../../b'' ''../b''' + Chr(10) + 'normpath ''..'' ''..''' + Chr(10) + 'normpath ''/..'' ''/''');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    Env1 := GetEnvironForRequest(MakeEnv(PairsOf(['SERVER_NAME', 'SERVER_PORT', 'GATEWAY_INTERFACE', 'REMOTE_HOST', 'CONTENT_LENGTH', 'SCRIPT_NAME'], ['srv', '80', 'CGI/1.1', '', '', ''])), 'WSGIServer/0.2', 'HTTP/1.1', 'POST', '/a%20b/c?x=1&y=2', '192.0.2.77', '192.0.2.77', PairsOf(['Content-Type', 'Content-Length', 'X-Test', 'X-Test', 'Accept'], ['application/json', '42', ' one ', 'two', 'text/html']));
    AddEnvLines(Env1);
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'env CONTENT_LENGTH=''42''' + Chr(10) + 'env CONTENT_TYPE=''application/json''' + Chr(10) + 'env GATEWAY_INTERFACE=''CGI/1.1''' + Chr(10) + 'env HTTP_ACCEPT=''text/html''' + Chr(10) + 'env HTTP_X_TEST=''one,two''' + Chr(10) + 'env PATH_INFO=''/a b/c''' + Chr(10) + 'env QUERY_STRING=''x=1&y=2''' + Chr(10) + 'env REMOTE_ADDR=''192.0.2.77''' + Chr(10) + 'env REMOTE_HOST=''''' + Chr(10) + 'env REQUEST_METHOD=''POST''' + Chr(10) + 'env SCRIPT_NAME=''''' + Chr(10) + 'env SERVER_NAME=''srv''' + Chr(10) + 'env SERVER_PORT=''80''' + Chr(10) + 'env SERVER_PROTOCOL=''HTTP/1.1''' + Chr(10) + 'env SERVER_SOFTWARE=''WSGIServer/0.2''');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    Env1 := GetEnvironForRequest(MakeEnv(PairsOf(['SERVER_NAME', 'SERVER_PORT', 'SCRIPT_NAME'], ['srv', '80', ''])), 'WSGIServer/0.2', 'HTTP/1.0', 'GET', '/plain', '198.51.100.9', '198.51.100.9', PairsOf(['X-Test'], ['v']));
    AddEnvLines(Env1);
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'env CONTENT_TYPE=''text/plain''' + Chr(10) + 'env HTTP_X_TEST=''v''' + Chr(10) + 'env PATH_INFO=''/plain''' + Chr(10) + 'env QUERY_STRING=''''' + Chr(10) + 'env REMOTE_ADDR=''198.51.100.9''' + Chr(10) + 'env REQUEST_METHOD=''GET''' + Chr(10) + 'env SCRIPT_NAME=''''' + Chr(10) + 'env SERVER_NAME=''srv''' + Chr(10) + 'env SERVER_PORT=''80''' + Chr(10) + 'env SERVER_PROTOCOL=''HTTP/1.0''' + Chr(10) + 'env SERVER_SOFTWARE=''WSGIServer/0.2''');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    SetupHandlerRun(PairsOf(['SERVER_PROTOCOL', 'REQUEST_METHOD', 'PATH_INFO', 'QUERY_STRING', 'SCRIPT_NAME', 'SERVER_NAME', 'SERVER_PORT', 'HTTP_HOST', 'CONTENT_LENGTH', 'HTTPS', 'HTTP_X_TEST'], ['HTTP/1.1', 'GET', '/hello', '', '', 'localhost', '80', 'localhost', '0', 'yes', 'v1']), 'simple', False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'sent 485454502f312e3020323030204f4b0d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e322043507974686f6e2f332e31322e31360d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a582d546573743a207965730d0a0d0a48656c6c6f20576f726c64');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    SetupHandlerRun(PairsOf(['SERVER_PROTOCOL', 'REQUEST_METHOD', 'PATH_INFO', 'QUERY_STRING', 'SCRIPT_NAME', 'SERVER_NAME', 'SERVER_PORT', 'HTTP_HOST', 'CONTENT_LENGTH', 'HTTPS', 'HTTP_X_TEST'], ['HTTP/1.1', 'GET', '/hello', '', '', 'localhost', '80', 'localhost', '0', 'yes', 'v1']), 'one_line', False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'sent 485454502f312e3020323030204f4b0d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e322043507974686f6e2f332e31322e31360d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a20340d0a0d0a6f6e6c79');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    SetupHandlerRun(PairsOf(['SERVER_PROTOCOL', 'REQUEST_METHOD', 'PATH_INFO', 'QUERY_STRING', 'SCRIPT_NAME', 'SERVER_NAME', 'SERVER_PORT', 'HTTP_HOST', 'CONTENT_LENGTH', 'HTTPS', 'HTTP_X_TEST'], ['HTTP/1.1', 'GET', '/hello', '', '', 'localhost', '80', 'localhost', '0', 'yes', 'v1']), 'write', False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'sent 485454502f312e3020323030204f4b0d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e322043507974686f6e2f332e31322e31360d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a0d0a6368756e6b316368756e6b32');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    SetupHandlerRun(PairsOf(['SERVER_PROTOCOL', 'REQUEST_METHOD', 'PATH_INFO', 'QUERY_STRING', 'SCRIPT_NAME', 'SERVER_NAME', 'SERVER_PORT', 'HTTP_HOST', 'CONTENT_LENGTH', 'HTTPS', 'HTTP_X_TEST'], ['HTTP/1.1', 'GET', '/hello', '', '', 'localhost', '80', 'localhost', '0', 'yes', 'v1']), 'error', False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e322043507974686f6e2f332e31322e31360d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    SetupHandlerRun(PairsOf(['SERVER_PROTOCOL', 'REQUEST_METHOD', 'PATH_INFO', 'QUERY_STRING', 'SCRIPT_NAME', 'SERVER_NAME', 'SERVER_PORT', 'HTTP_HOST', 'CONTENT_LENGTH', 'HTTPS', 'HTTP_X_TEST'], ['HTTP/1.1', 'GET', '/hello', '', '', 'localhost', '80', 'localhost', '0', 'yes', 'v1']), 'exc_info', False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'sent 485454502f312e3020353030204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e322043507974686f6e2f332e31322e31360d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2031300d0a0d0a6572726f722070616765');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    SetupHandlerRun(PairsOf(['SERVER_PROTOCOL', 'REQUEST_METHOD', 'PATH_INFO', 'QUERY_STRING', 'SCRIPT_NAME', 'SERVER_NAME', 'SERVER_PORT', 'HTTP_HOST', 'CONTENT_LENGTH', 'HTTPS', 'HTTP_X_TEST'], ['HTTP/1.1', 'GET', '/hello', '', '', 'localhost', '80', 'localhost', '0', 'yes', 'v1']), 'double_start', False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e322043507974686f6e2f332e31322e31360d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    SetupHandlerRun(PairsOf(['SERVER_PROTOCOL', 'REQUEST_METHOD', 'PATH_INFO', 'QUERY_STRING', 'SCRIPT_NAME', 'SERVER_NAME', 'SERVER_PORT', 'HTTP_HOST', 'CONTENT_LENGTH', 'HTTPS', 'HTTP_X_TEST'], ['HTTP/1.1', 'GET', '/hello', '', '', 'localhost', '80', 'localhost', '0', 'yes', 'v1']), 'environ', False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'sent 485454502f312e3020323030204f4b0d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e322043507974686f6e2f332e31322e31360d0a436f6e74656e742d547970653a20746578742f706c61696e3b20636861727365743d7574662d380d0a436f6e74656e742d4c656e6774683a203333370d0a0d0a524551554553545f4d4554484f443d27474554270a504154485f494e464f3d272f68656c6c6f270a51554552595f535452494e473d27270a5343524950545f4e414d453d27270a5345525645525f50524f544f434f4c3d27485454502f312e31270a5345525645525f4e414d453d276c6f63616c686f7374270a5345525645525f504f52543d273830270a485454505f484f53543d276c6f63616c686f7374270a434f4e54454e545f545950453d4e6f6e650a434f4e54454e545f4c454e4754483d2730270a485454505f585f544553543d277631270a48545450533d27796573270a777367692e75726c5f736368656d653d276874747073270a777367692e76657273696f6e3d28312c2030290a777367692e72756e5f6f6e63653d46616c73650a777367692e6d756c74697468726561643d46616c73650a777367692e6d756c746970726f636573733d46616c7365');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    SetupHandlerRun(PairsOf(['SERVER_PROTOCOL', 'REQUEST_METHOD', 'PATH_INFO', 'QUERY_STRING', 'SCRIPT_NAME', 'SERVER_NAME', 'SERVER_PORT', 'HTTP_HOST', 'CONTENT_LENGTH', 'HTTPS', 'HTTP_X_TEST'], ['HTTP/1.1', 'GET', '/hello', '', '', 'localhost', '80', 'localhost', '0', 'yes', 'v1']), 'filewrap', False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'sent 485454502f312e3020323030204f4b0d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e322043507974686f6e2f332e31322e31360d0a436f6e74656e742d547970653a206170706c69636174696f6e2f6f637465742d73747265616d0d0a0d0a66696c652d646174612d31323334');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    SetupHandlerRun(PairsOf(['SERVER_PROTOCOL', 'REQUEST_METHOD', 'PATH_INFO', 'QUERY_STRING', 'SCRIPT_NAME', 'SERVER_NAME', 'SERVER_PORT', 'HTTP_HOST', 'CONTENT_LENGTH', 'HTTPS', 'HTTP_X_TEST'], ['HTTP/0.9', 'GET', '/hello', '', '', 'localhost', '80', 'localhost', '0', 'yes', 'v1']), 'simple', False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'sent 48656c6c6f20576f726c64');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    SetupHandlerRun(PairsOf(['SERVER_PROTOCOL', 'REQUEST_METHOD', 'PATH_INFO', 'QUERY_STRING', 'SCRIPT_NAME', 'SERVER_NAME', 'SERVER_PORT', 'HTTP_HOST', 'CONTENT_LENGTH', 'HTTPS', 'HTTP_X_TEST'], ['HTTP/1.1', 'GET', '/hello', '', '', 'localhost', '80', 'localhost', '0', 'yes', 'v1']), 'simple', True);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'sent 5374617475733a20323030204f4b0d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a582d546573743a207965730d0a0d0a48656c6c6f20576f726c64');
  Apps.Free;
  Hdr.Free; Hdr := nil;
  Acc := '';
  Apps := TApps.Create;
  try
    Env1 := MakeEnv(PairsOf(['SERVER_NAME', 'PATH_INFO', 'wsgi.multithread', 'wsgi.version'], ['srv', '/x', '', '']));
    Env1.SetInt('wsgi.multithread', 0);
    Env1.SetTuple2('wsgi.version', 1, 0);
    CapStatus := ''; CapPairs := nil;
    DemoApp(Env1, @Apps.CaptureSR, Res);
    AddLog('demo_sr ' + PythonReprStr(CapStatus) + ' ' + HeaderPairsRepr(CapPairs));
    AddLog('demo_body [' + BytesListReprOf(Res.Lines) + ']');
    Env1.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'demo_sr ''200 OK'' [(''Content-Type'', ''text/plain; charset=utf-8'')]' + Chr(10) + 'demo_body [b"Hello world!' + Chr(92) + 'n' + Chr(92) + 'nPATH_INFO = ''/x''' + Chr(92) + 'nSERVER_NAME = ''srv''' + Chr(92) + 'nwsgi.multithread = 0' + Chr(92) + 'nwsgi.version = (1, 0)' + Chr(92) + 'n"]');
  Apps.Free;
  Hdr.Free; Hdr := nil;

  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  try
    RunCaseVal('ok', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e3020323030204f4b0d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a0d0a6f6b');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  try
    RunCaseVal('bad_status', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  try
    RunCaseVal('status_warn', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'warn The status string (''200'') should be a three-digit integer followed by a single space and a status explanation' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  try
    RunCaseVal('status_header', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  try
    RunCaseVal('no_ct', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  try
    RunCaseVal('ct204', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  InStreamSeed := 'hello-world';
  try
    RunCaseVal('read', 'hello-world');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e3020323030204f4b0d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a0d0a68656c6c6f');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  InStreamSeed := 'line1' + Chr(10) + 'rest';
  try
    RunCaseVal('readline', 'line1' + Chr(10) + 'rest');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e3020323030204f4b0d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a0d0a6c696e65310a');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  try
    RunCaseVal('close_input', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  try
    RunCaseVal('errors_write', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e3020323030204f4b0d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a0d0a6f6b');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  try
    RunCaseVal('bad_header_name', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  try
    RunCaseVal('bad_header_value', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  try
    RunCaseVal('exc_info', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e3020353030204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a0d0a65727270616765');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  try
    RunCaseVal('no_start', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  BaseEnv.DeleteKey('SERVER_PORT');
  try
    RunCaseVal('ok', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  BaseEnv.SetStr('REQUEST_METHOD', 'FETCH');
  try
    RunCaseVal('ok', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'warn Unknown REQUEST_METHOD: ''FETCH''' + Chr(10) + 'sent 485454502f312e3020323030204f4b0d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a0d0a6f6b');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  BaseEnv.SetStr('HTTP_CONTENT_LENGTH', '5');
  try
    RunCaseVal('ok', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  BaseEnv.SetStr('SCRIPT_NAME', 'abc');
  try
    RunCaseVal('ok', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  BaseEnv.SetStr('SCRIPT_NAME', '/');
  try
    RunCaseVal('ok', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  BaseEnv.SetStr('CONTENT_LENGTH', 'abc');
  try
    RunCaseVal('ok', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  Acc := '';
  Apps := TApps.Create;
  BaseEnv := TWsgiEnviron.Create;
  SetupTestingDefaults(BaseEnv);
  BaseEnv.SetInt('X_NUM', 5);
  try
    RunCaseVal('ok', '');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'run ok' + Chr(10) + 'warn QUERY_STRING is not in the WSGI environment; the cgi module will use sys.argv when this variable is missing, so application errors are more likely' + Chr(10) + 'sent 485454502f312e302035303020496e7465726e616c20536572766572204572726f720d0a446174653a205475652c203134204e6f7620323032332032323a31333a323020474d540d0a5365727665723a20575347495365727665722f302e32205465737456616c2f312e300d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a436f6e74656e742d4c656e6774683a2035390d0a0d0a4120736572766572206572726f72206f636375727265642e2020506c6561736520636f6e74616374207468652061646d696e6973747261746f722e');
  BaseEnv.Free;
  Apps.Free;
  { Manual: FileWrapper chunking at small block size. }
  Acc := '';
  FW := TFileWrapper.Create(TStringStream.Create('abcdefghij'), 4);
  while FW.NextChunk(Written) do
    AddLog('chunk ' + PythonReprStr(Written));
  Chk(Acc, 'chunk ''abcd''' + Chr(10) + 'chunk ''efgh''' +
    Chr(10) + 'chunk ''ij''');
  FW.Free;
  { Manual: empty Headers string form is a bare CRLF. }
  Hdr := THeaders.Create;
  Chk(Hdr.AsString, #13#10);
  Hdr.Free;
  Hdr := nil;
  { Manual: write() before start_response() asserts. }
  Acc := '';
  InStream := TStringStream.Create('');
  OutStream := TStringStream.Create('');
  ErrStream := TStringStream.Create('');
  BaseEnv := TWsgiEnviron.Create;
  Cli := TWsgiHandler.Create(InStream, OutStream, ErrStream,
    BaseEnv, False, False, True);
  try
    Cli.WriteData('x');
    AddLog('write ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR AssertionError write() before start_response()');
  Cli.Free;
  BaseEnv.Free;
  InStream.Free;
  OutStream.Free;
  ErrStream.Free;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
