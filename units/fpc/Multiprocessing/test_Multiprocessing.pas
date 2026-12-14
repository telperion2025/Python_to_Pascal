program test_Multiprocessing;

{ Console test runner for Multiprocessing. Expected
  values from real CPython 3.12 multiprocessing (fork
  context) probed 2026-12-14.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses {$IFDEF UNIX}cthreads,{$ENDIF} SysUtils, Classes, PyTypes, StringX, Json, BigNum, Pickle,
  Multiprocessing;
var Acc: string;
var PassCount, FailCount: Integer;
var BigData, BigBack: TByteArray;
var I: Integer;
var Ctx: TMpContext;
var RConn, WConn: TMpConnection;
var Proc, Proc2: TMpProcess;
var Pool: TMpPool;
var AsyncRes: TMpAsyncResult;
var MapRes: TStringArray;
var Q: TMpQueue;
var SQ: TMpSimpleQueue;
var PVal: TPickleValue;
type
  TTargets = class
    Conn: TMpConnection;
    Q: TMpQueue;
    SQ: TMpSimpleQueue;
    procedure TargetSend(const Args: TStringArray);
    procedure TargetEcho(const Args: TStringArray);
    procedure TargetList(const Args: TStringArray);
    procedure TargetSleep(const Args: TStringArray);
    procedure TargetDaemonChild(const Args: TStringArray);
    procedure TargetQueuePut(const Args: TStringArray);
    procedure TargetSimplePut(const Args: TStringArray);
  end;
var Targets: TTargets;
function StrBytesOf(const S: string): TByteArray;
var J: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for J := 1 to System.Length(S) do Result[J-1] := Byte(S[J]);
end;
function BytesStrOf(const B: TByteArray): string;
var J: Integer;
begin
  Result := '';
  for J := 0 to High(B) do Result := Result + Chr(B[J]);
end;
function Hex2(V: Integer): string;
const HD: string = '0123456789abcdef';
begin
  Result := HD[(V shr 4) + 1] + HD[(V and 15) + 1];
end;
function BytesReprOfStr(const B: string): string;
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
    else Result := Result + '\x' + Hex2(V);
  end;
  Result := Result + Q;
end;
procedure TTargets.TargetSend(const Args: TStringArray);
begin
  Conn.Send(PickleStr('hello'));
end;
procedure TTargets.TargetEcho(const Args: TStringArray);
begin
  Conn.Send(PickleStr(Args[0] + '|' + Args[1]));
end;
procedure TTargets.TargetList(const Args: TStringArray);
var L, Inner: TPickleValue;
begin
  Inner := PickleList;
  PickleListAppend(Inner, PickleStr('n'));
  L := PickleList;
  PickleListAppend(L, PickleInt(1));
  PickleListAppend(L, PickleStr('x'));
  PickleListAppend(L, PickleBool(True));
  PickleListAppend(L, PickleNone);
  PickleListAppend(L, PickleFloat(2.5));
  PickleListAppend(L, Inner);
  Conn.Send(L);
end;
procedure TTargets.TargetSleep(const Args: TStringArray);
begin
  Sleep(30000);
end;
procedure TTargets.TargetDaemonChild(const Args: TStringArray);
var C2: TMpContext; P2: TMpProcess;
begin
  C2 := TMpContext.CreateMethod('fork');
  P2 := C2.NewProcess(@TargetSend);
  P2.Start;
  P2.Join;
  C2.Free;
end;
procedure TTargets.TargetQueuePut(const Args: TStringArray);
begin
  Q.Put(PickleStr(Args[0]));
end;
procedure TTargets.TargetSimplePut(const Args: TStringArray);
begin
  SQ.Put(PickleStr(Args[0]));
end;
function PickleReprOf(const V: TPickleValue): string;
var J: Integer;
begin
  case V.Kind of
    pkNone: Result := 'None';
    pkBool: if V.BoolValue then Result := 'True' else Result := 'False';
    pkInt: Result := BigToString(V.IntValue);
    pkFloat: Result := PythonFloatRepr(V.FloatValue);
    pkStr: Result := PythonReprStr(V.StringValue);
    pkBytes: Result := BytesReprOfStr(BytesStrOf(V.DataValue));
    pkList:
      begin
        Result := '[';
        for J := 0 to High(V.Items) do
        begin
          if J > 0 then Result := Result + ', ';
          Result := Result + PickleReprOf(V.Items[J]);
        end;
        Result := Result + ']';
      end;
    pkTuple:
      begin
        Result := '(';
        for J := 0 to High(V.Items) do
        begin
          if J > 0 then Result := Result + ', ';
          Result := Result + PickleReprOf(V.Items[J]);
        end;
        if System.Length(V.Items) = 1 then Result := Result + ',';
        Result := Result + ')';
      end;
    pkDict:
      begin
        Result := '{';
        for J := 0 to High(V.Keys) do
        begin
          if J > 0 then Result := Result + ', ';
          Result := Result + PickleReprOf(V.Keys[J]) + ': ' +
            PickleReprOf(V.DictValues[J]);
        end;
        Result := Result + '}';
      end;
  else
    Result := '<pickle>';
  end;
end;
function MapClassName(const CN: string): string;
begin
  if CN = 'ETestValueError' then
    Result := 'ValueError'
  else
    Result := CN;
end;
function ErrCat(E: Exception): string;
var PE: EMpPoolTaskError;
begin
  if E is EMpPoolTaskError then
  begin
    PE := EMpPoolTaskError(E);
    Result := MapClassName(PE.ErrorClass) + ' ' +
      PE.ErrorMessageText;
    Exit;
  end;
  if E is EMpTimeoutError then Result := 'TimeoutError ' + E.Message
  else if E is EMpProcessError then Result := 'ProcessError ' + E.Message
  else if E is EMpValueError then Result := 'ValueError ' + E.Message
  else if E is EMpRuntimeError then Result := 'RuntimeError ' + E.Message
  else if E is EMpAssertionError then Result := 'AssertionError ' + E.Message
  else if E is EMpEOFError then Result := 'EOFError ' + E.Message
  else if E is EMpOSError then Result := 'OSError ' + E.Message
  else if E is EMpEmptyError then Result := 'Empty ' + E.Message
  else if E is EMpFullError then Result := 'Full ' + E.Message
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
function BoolStr(B: Boolean): string;
begin
  if B then Result := 'True' else Result := 'False';
end;

function ExitRepr(P: TMpProcess): string;
begin
  if P.HasExitCode then
    Result := IntToStr(P.ExitCodeValue)
  else
    Result := 'None';
end;
var MethodNoneRepr: string;
var CurrentPidMp: Int64;
function c_getpid_mp: Longint; cdecl; external 'c' name 'getpid';

function TargetOf(const Name: string): TProcessTargetMethod;
begin
  if Name = 'echo' then Result := @Targets.TargetEcho
  else if Name = 'list' then Result := @Targets.TargetList
  else if Name = 'sleep' then Result := @Targets.TargetSleep
  else if Name = 'daemon_child' then Result := @Targets.TargetDaemonChild
  else Result := @Targets.TargetSend;
end;
function ProcOf(const Name: string): TMpProcess;
begin
  if Name = 'Q' then Result := Proc2 else Result := Proc;
end;

type
  ETestValueError = class(Exception);
  TPoolTargets = class
    procedure Double_(const Args: TStringArray;
      out Result: string);
    procedure Upper_(const Args: TStringArray;
      out Result: string);
    procedure Fail_(const Args: TStringArray;
      out Result: string);
    procedure Sleepy_(const Args: TStringArray;
      out Result: string);
  end;
procedure TPoolTargets.Double_(const Args: TStringArray;
  out Result: string);
begin
  Result := IntToStr(StrToInt64Def(Args[0], 0) * 2);
end;
procedure TPoolTargets.Upper_(const Args: TStringArray;
  out Result: string);
begin
  Result := UpperCase(Args[0]);
end;
procedure TPoolTargets.Fail_(const Args: TStringArray;
  out Result: string);
begin
  raise ETestValueError.Create('bad');
end;
procedure TPoolTargets.Sleepy_(const Args: TStringArray;
  out Result: string);
begin
  Sleep(500);
  Result := 'slept';
end;
var PoolTargets: TPoolTargets;
function StrListRepr2(const A: TStringArray): string;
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
procedure RegisterAll;
begin
  Pool.RegisterFunc('double', @PoolTargets.Double_);
  Pool.RegisterFunc('upper', @PoolTargets.Upper_);
  Pool.RegisterFunc('fail', @PoolTargets.Fail_);
  Pool.RegisterFunc('sleepy', @PoolTargets.Sleepy_);
end;
begin
  PassCount := 0;
  FailCount := 0;
  CurrentPidMp := c_getpid_mp;
  if MpGetStartMethod(True) = '' then MethodNoneRepr := 'None' else MethodNoneRepr := PythonReprStr(MpGetStartMethod(True));
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  RConn := nil; WConn := nil; Proc := nil; Proc2 := nil;
  try
    AddLog('method_none ' + MethodNoneRepr);
    try
      Ctx := MpGetContext('bogus');
      AddLog('bogus ok');
    except on E: Exception do AddLog('bogus ' + ErrCat(E));
    end;
    MpSetStartMethod('fork');
    AddLog('method ' + PythonReprStr(MpGetStartMethod(False)));
    try
      MpSetStartMethod('fork');
      AddLog('twice ok');
    except on E: Exception do AddLog('twice ' + ErrCat(E));
    end;
    MpSetStartMethod('fork', True);
    AddLog('forced ' + PythonReprStr(MpGetStartMethod(False)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'method_none None' + Chr(10) + 'bogus ValueError cannot find context for ''bogus''' + Chr(10) + 'method ''fork''' + Chr(10) + 'twice RuntimeError context has already been set' + Chr(10) + 'forced ''fork''');
  if Proc <> nil then Proc.Free;
  if Proc2 <> nil then Proc2.Free;
  if RConn <> nil then RConn.Free;
  if WConn <> nil then WConn.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  RConn := nil; WConn := nil; Proc := nil; Proc2 := nil;
  try
    MpPipe(False, RConn, WConn);
    Targets.Conn := WConn;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc := Ctx.NewProcess(TargetOf('send'), 'Worker1', [], False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('state alive=' + BoolStr(ProcOf('P').IsAlive) + ' haspid=' + BoolStr(ProcOf('P').HasPid) + ' exit=' + ExitRepr(ProcOf('P')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Start;
    AddLog('started ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('alive alive=' + BoolStr(ProcOf('P').IsAlive) + ' haspid=' + BoolStr(ProcOf('P').HasPid));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := RConn.Recv;
    AddLog('recv ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Join;
    AddLog('joined ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('info name=' + PythonReprStr(ProcOf('P').Name) + ' daemon=' + BoolStr(ProcOf('P').Daemon) + ' pidpos=' + BoolStr(ProcOf('P').PidValue > 0) + ' alive=' + BoolStr(ProcOf('P').IsAlive) + ' exit=' + ExitRepr(ProcOf('P')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Join;
    AddLog('joined ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'state alive=False haspid=False exit=None' + Chr(10) + 'started ok' + Chr(10) + 'alive alive=True haspid=True' + Chr(10) + 'recv ''hello''' + Chr(10) + 'joined ok' + Chr(10) + 'info name=''Worker1'' daemon=False pidpos=True alive=False exit=0' + Chr(10) + 'close ok' + Chr(10) + 'ERR ValueError process object is closed');
  if Proc <> nil then Proc.Free;
  if Proc2 <> nil then Proc2.Free;
  if RConn <> nil then RConn.Free;
  if WConn <> nil then WConn.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  RConn := nil; WConn := nil; Proc := nil; Proc2 := nil;
  try
    MpPipe(False, RConn, WConn);
    Targets.Conn := WConn;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc := Ctx.NewProcess(TargetOf('echo'), 'Echo', ['a1', 'b2'], False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Start;
    AddLog('started ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := RConn.Recv;
    AddLog('recv ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Join;
    AddLog('joined ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('info name=' + PythonReprStr(ProcOf('P').Name) + ' daemon=' + BoolStr(ProcOf('P').Daemon) + ' pidpos=' + BoolStr(ProcOf('P').PidValue > 0) + ' alive=' + BoolStr(ProcOf('P').IsAlive) + ' exit=' + ExitRepr(ProcOf('P')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'started ok' + Chr(10) + 'recv ''a1|b2''' + Chr(10) + 'joined ok' + Chr(10) + 'info name=''Echo'' daemon=False pidpos=True alive=False exit=0');
  if Proc <> nil then Proc.Free;
  if Proc2 <> nil then Proc2.Free;
  if RConn <> nil then RConn.Free;
  if WConn <> nil then WConn.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  RConn := nil; WConn := nil; Proc := nil; Proc2 := nil;
  try
    MpPipe(False, RConn, WConn);
    Targets.Conn := WConn;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc := Ctx.NewProcess(TargetOf('list'), 'Lister', [], False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Start;
    AddLog('started ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := RConn.Recv;
    AddLog('recv ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Join;
    AddLog('joined ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('info name=' + PythonReprStr(ProcOf('P').Name) + ' daemon=' + BoolStr(ProcOf('P').Daemon) + ' pidpos=' + BoolStr(ProcOf('P').PidValue > 0) + ' alive=' + BoolStr(ProcOf('P').IsAlive) + ' exit=' + ExitRepr(ProcOf('P')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'started ok' + Chr(10) + 'recv [1, ''x'', True, None, 2.5, [''n'']]' + Chr(10) + 'joined ok' + Chr(10) + 'info name=''Lister'' daemon=False pidpos=True alive=False exit=0');
  if Proc <> nil then Proc.Free;
  if Proc2 <> nil then Proc2.Free;
  if RConn <> nil then RConn.Free;
  if WConn <> nil then WConn.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  RConn := nil; WConn := nil; Proc := nil; Proc2 := nil;
  try
    MpPipe(False, RConn, WConn);
    Targets.Conn := WConn;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('poll ' + BoolStr(RConn.Poll(0.0)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    WConn.SendBytes(StrBytesOf('raw-bytes'));
    AddLog('sentb ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('poll ' + BoolStr(RConn.Poll(0.0)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('recv_bytes ' + BytesReprOfStr(BytesStrOf(RConn.RecvBytes)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    WConn.Close;
    AddLog('close_w ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('recv_bytes ' + BytesReprOfStr(BytesStrOf(RConn.RecvBytes)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    RConn.Close;
    AddLog('close_r ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'poll False' + Chr(10) + 'sentb ok' + Chr(10) + 'poll True' + Chr(10) + 'recv_bytes b''raw-bytes''' + Chr(10) + 'close_w ok' + Chr(10) + 'ERR EOFError ' + Chr(10) + 'close_r ok');
  if Proc <> nil then Proc.Free;
  if Proc2 <> nil then Proc2.Free;
  if RConn <> nil then RConn.Free;
  if WConn <> nil then WConn.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  RConn := nil; WConn := nil; Proc := nil; Proc2 := nil;
  try
    MpPipe(False, RConn, WConn);
    Targets.Conn := WConn;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc := Ctx.NewProcess(TargetOf('sleep'), 'Sleeper', [], False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Start;
    AddLog('started ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Join(200);
    AddLog('jointimeout ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('info name=' + PythonReprStr(ProcOf('P').Name) + ' daemon=' + BoolStr(ProcOf('P').Daemon) + ' pidpos=' + BoolStr(ProcOf('P').PidValue > 0) + ' alive=' + BoolStr(ProcOf('P').IsAlive) + ' exit=' + ExitRepr(ProcOf('P')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Terminate;
    AddLog('terminate ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Join;
    AddLog('joined ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('info name=' + PythonReprStr(ProcOf('P').Name) + ' daemon=' + BoolStr(ProcOf('P').Daemon) + ' pidpos=' + BoolStr(ProcOf('P').PidValue > 0) + ' alive=' + BoolStr(ProcOf('P').IsAlive) + ' exit=' + ExitRepr(ProcOf('P')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'started ok' + Chr(10) + 'jointimeout ok' + Chr(10) + 'info name=''Sleeper'' daemon=False pidpos=True alive=True exit=None' + Chr(10) + 'terminate ok' + Chr(10) + 'joined ok' + Chr(10) + 'info name=''Sleeper'' daemon=False pidpos=True alive=False exit=-15');
  if Proc <> nil then Proc.Free;
  if Proc2 <> nil then Proc2.Free;
  if RConn <> nil then RConn.Free;
  if WConn <> nil then WConn.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  RConn := nil; WConn := nil; Proc := nil; Proc2 := nil;
  try
    MpPipe(False, RConn, WConn);
    Targets.Conn := WConn;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc := Ctx.NewProcess(TargetOf('sleep'), 'Sleeper', [], False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Start;
    AddLog('started ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog(Format('active %d', [System.Length(MpActiveChildren)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Terminate;
    AddLog('terminate ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Join;
    AddLog('joined ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog(Format('active %d', [System.Length(MpActiveChildren)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'started ok' + Chr(10) + 'active 1' + Chr(10) + 'terminate ok' + Chr(10) + 'joined ok' + Chr(10) + 'active 0');
  if Proc <> nil then Proc.Free;
  if Proc2 <> nil then Proc2.Free;
  if RConn <> nil then RConn.Free;
  if WConn <> nil then WConn.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  RConn := nil; WConn := nil; Proc := nil; Proc2 := nil;
  try
    MpPipe(False, RConn, WConn);
    Targets.Conn := WConn;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc := Ctx.NewProcess(TargetOf('sleep'), 'Sleeper', [], False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Join;
    AddLog('joined ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR AssertionError can only join a started process');
  if Proc <> nil then Proc.Free;
  if Proc2 <> nil then Proc2.Free;
  if RConn <> nil then RConn.Free;
  if WConn <> nil then WConn.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  RConn := nil; WConn := nil; Proc := nil; Proc2 := nil;
  try
    AddLog('current name=' + PythonReprStr(MpCurrentProcess.Name) + ' daemon=' + BoolStr(MpCurrentProcess.Daemon) + ' pidself=' + BoolStr(MpCurrentProcess.PidValue = CurrentPidMp) + ' authlen=' + IntToStr(System.Length(MpCurrentProcess.Authkey)) + ' main=' + BoolStr(MpCurrentProcess.IsMainProcess));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('cpu>=1 ' + BoolStr(MpCpuCount >= 1));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'current name=''MainProcess'' daemon=False pidself=True authlen=32 main=True' + Chr(10) + 'cpu>=1 True');
  if Proc <> nil then Proc.Free;
  if Proc2 <> nil then Proc2.Free;
  if RConn <> nil then RConn.Free;
  if WConn <> nil then WConn.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  RConn := nil; WConn := nil; Proc := nil; Proc2 := nil;
  try
    MpPipe(False, RConn, WConn);
    Targets.Conn := WConn;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc := Ctx.NewProcess(TargetOf('sleep'), 'Sleeper', [], False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Start;
    AddLog('started ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Terminate;
    AddLog('terminate ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Join;
    AddLog('joined ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('state alive=' + BoolStr(ProcOf('P').IsAlive) + ' haspid=' + BoolStr(ProcOf('P').HasPid) + ' exit=' + ExitRepr(ProcOf('P')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'started ok' + Chr(10) + 'ERR ValueError Cannot close a process while it is still running. You should first call join() or terminate().' + Chr(10) + 'terminate ok' + Chr(10) + 'joined ok' + Chr(10) + 'close ok' + Chr(10) + 'ERR ValueError process object is closed');
  if Proc <> nil then Proc.Free;
  if Proc2 <> nil then Proc2.Free;
  if RConn <> nil then RConn.Free;
  if WConn <> nil then WConn.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  RConn := nil; WConn := nil; Proc := nil; Proc2 := nil;
  try
    MpPipe(False, RConn, WConn);
    Targets.Conn := WConn;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc := Ctx.NewProcess(TargetOf('send'), 'Worker1', [], False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Start;
    AddLog('started ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := RConn.Recv;
    AddLog('recv ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Join;
    AddLog('joined ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('P').Start;
    AddLog('start_again ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'started ok' + Chr(10) + 'recv ''hello''' + Chr(10) + 'joined ok' + Chr(10) + 'ERR AssertionError cannot start a process twice');
  if Proc <> nil then Proc.Free;
  if Proc2 <> nil then Proc2.Free;
  if RConn <> nil then RConn.Free;
  if WConn <> nil then WConn.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  RConn := nil; WConn := nil; Proc := nil; Proc2 := nil;
  try
    MpPipe(False, RConn, WConn);
    Targets.Conn := WConn;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc := Ctx.NewProcess(TargetOf('send'), 'DaemonParent', [], True);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc2 := Ctx.NewProcess(TargetOf('daemon_child'), 'DaemonChild', [], True);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('Q').Start;
    AddLog('started ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    ProcOf('Q').Join;
    AddLog('joined ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('info name=' + PythonReprStr(ProcOf('Q').Name) + ' daemon=' + BoolStr(ProcOf('Q').Daemon) + ' pidpos=' + BoolStr(ProcOf('Q').PidValue > 0) + ' alive=' + BoolStr(ProcOf('Q').IsAlive) + ' exit=' + ExitRepr(ProcOf('Q')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'started ok' + Chr(10) + 'joined ok' + Chr(10) + 'info name=''DaemonChild'' daemon=True pidpos=True alive=False exit=1');
  if Proc <> nil then Proc.Free;
  if Proc2 <> nil then Proc2.Free;
  if RConn <> nil then RConn.Free;
  if WConn <> nil then WConn.Free;
  Targets.Free;
  Ctx.Free;

  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  Q := nil; SQ := nil; Proc := nil; Targets.Q := nil; Targets.SQ := nil;
  try
    SQ := Ctx.NewSimpleQueue;
    Targets.SQ := SQ;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('sqempty ' + BoolStr(SQ.Empty));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    SQ.Put(PickleStr('a'));
    AddLog('sqput ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('sqempty ' + BoolStr(SQ.Empty));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := SQ.Get;
    AddLog('sqget ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('sqempty ' + BoolStr(SQ.Empty));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    SQ.Close;
    AddLog('sqclose ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    SQ.Put(PickleStr('x'));
    AddLog('sqput ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'sqempty True' + Chr(10) + 'sqput ok' + Chr(10) + 'sqempty False' + Chr(10) + 'sqget ''a''' + Chr(10) + 'sqempty True' + Chr(10) + 'sqclose ok' + Chr(10) + 'ERR OSError handle is closed');
  if Proc <> nil then Proc.Free;
  if Q <> nil then Q.Free;
  if SQ <> nil then SQ.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  Q := nil; SQ := nil; Proc := nil; Targets.Q := nil; Targets.SQ := nil;
  try
    SQ := Ctx.NewSimpleQueue;
    Targets.SQ := SQ;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc := Ctx.NewProcess(@Targets.TargetSimplePut, 'SQWorker', ['from-child']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc.Start;
    AddLog('started ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := SQ.Get;
    AddLog('sqget ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc.Join;
    AddLog('joined ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('info name=' + PythonReprStr(Proc.Name) + ' exit=' + ExitRepr(Proc));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'started ok' + Chr(10) + 'sqget ''from-child''' + Chr(10) + 'joined ok' + Chr(10) + 'info name=''SQWorker'' exit=0');
  if Proc <> nil then Proc.Free;
  if Q <> nil then Q.Free;
  if SQ <> nil then SQ.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  Q := nil; SQ := nil; Proc := nil; Targets.Q := nil; Targets.SQ := nil;
  try
    Q := Ctx.NewQueue(0);
    Targets.Q := Q;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc := Ctx.NewProcess(@Targets.TargetQueuePut, 'QWorker', ['from-child']);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc.Start;
    AddLog('started ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := Q.Get(True, 5000);
    AddLog('get ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Proc.Join;
    AddLog('joined ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.JoinThread;
    AddLog('jointhread ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'started ok' + Chr(10) + 'get ''from-child''' + Chr(10) + 'joined ok' + Chr(10) + 'close ok' + Chr(10) + 'jointhread ok');
  if Proc <> nil then Proc.Free;
  if Q <> nil then Q.Free;
  if SQ <> nil then SQ.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  Q := nil; SQ := nil; Proc := nil; Targets.Q := nil; Targets.SQ := nil;
  try
    Q := Ctx.NewQueue(0);
    Targets.Q := Q;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := Q.Get(True, 200);
    AddLog('get ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := Q.GetNowait;
    AddLog('getnowait ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.PutNowait(PickleStr('x'));
    AddLog('putnowait ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := Q.Get(True, 5000);
    AddLog('get ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('empty ' + BoolStr(Q.Empty));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR Empty ' + Chr(10) + 'ERR Empty ' + Chr(10) + 'putnowait ok' + Chr(10) + 'get ''x''' + Chr(10) + 'empty True');
  if Proc <> nil then Proc.Free;
  if Q <> nil then Q.Free;
  if SQ <> nil then SQ.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  Q := nil; SQ := nil; Proc := nil; Targets.Q := nil; Targets.SQ := nil;
  try
    Q := Ctx.NewQueue(0);
    Targets.Q := Q;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.Put(PickleStr('one'));
    AddLog('put ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.Put(PickleStr('two'));
    AddLog('put ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.Put(PickleStr('three'));
    AddLog('put ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := Q.Get;
    AddLog('get ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := Q.Get;
    AddLog('get ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := Q.Get;
    AddLog('get ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.JoinThread;
    AddLog('jointhread ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'put ok' + Chr(10) + 'put ok' + Chr(10) + 'put ok' + Chr(10) + 'get ''one''' + Chr(10) + 'get ''two''' + Chr(10) + 'get ''three''' + Chr(10) + 'close ok' + Chr(10) + 'jointhread ok');
  if Proc <> nil then Proc.Free;
  if Q <> nil then Q.Free;
  if SQ <> nil then SQ.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  Q := nil; SQ := nil; Proc := nil; Targets.Q := nil; Targets.SQ := nil;
  try
    Q := Ctx.NewQueue(2);
    Targets.Q := Q;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.PutNowait(PickleStr('a'));
    AddLog('putnowait ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.PutNowait(PickleStr('b'));
    AddLog('putnowait ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.PutNowait(PickleStr('c'));
    AddLog('putnowait ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := Q.GetNowait;
    AddLog('getnowait ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.PutNowait(PickleStr('c'));
    AddLog('putnowait ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := Q.Get;
    AddLog('get ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := Q.Get;
    AddLog('get ' + PickleReprOf(PVal));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.JoinThread;
    AddLog('jointhread ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'putnowait ok' + Chr(10) + 'putnowait ok' + Chr(10) + 'ERR Full ' + Chr(10) + 'ERR Empty ' + Chr(10) + 'ERR Full ' + Chr(10) + 'get ''a''' + Chr(10) + 'get ''b''' + Chr(10) + 'close ok' + Chr(10) + 'jointhread ok');
  if Proc <> nil then Proc.Free;
  if Q <> nil then Q.Free;
  if SQ <> nil then SQ.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  Q := nil; SQ := nil; Proc := nil; Targets.Q := nil; Targets.SQ := nil;
  try
    Q := Ctx.NewQueue(0);
    Targets.Q := Q;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.Put(PickleStr('a'));
    AddLog('put ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Q.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PVal := Q.Get;
    AddLog('getclosed ok');
  except on E: Exception do AddLog('ERR ValueError closed-queue');
  end;
  try
    Q.JoinThread;
    AddLog('jointhread ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'put ok' + Chr(10) + 'close ok' + Chr(10) + 'ERR ValueError closed-queue' + Chr(10) + 'jointhread ok');
  if Proc <> nil then Proc.Free;
  if Q <> nil then Q.Free;
  if SQ <> nil then SQ.Free;
  Targets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  PoolTargets := TPoolTargets.Create;
  Pool := nil; AsyncRes := nil;
  try
    Pool := Ctx.NewPool(2);
    RegisterAll;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('apply ' + PythonReprStr(Pool.Apply('double', ['21'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('apply ' + PythonReprStr(Pool.Apply('upper', ['aBc'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AsyncRes := Pool.ApplyAsync('double', ['5']);
    AddLog('get ' + PythonReprStr(AsyncRes.Get(5000)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('ready ' + BoolStr(AsyncRes.Ready) + ' successful ' + BoolStr(AsyncRes.Successful));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    MapRes := Pool.Map('double', [['1'], ['2'], ['3']]);
    AddLog('map ' + StrListRepr2(MapRes));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Pool.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Pool.Join;
    AddLog('join ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'apply ''42''' + Chr(10) + 'apply ''ABC''' + Chr(10) + 'get ''10''' + Chr(10) + 'ready True successful True' + Chr(10) + 'map [''2'', ''4'', ''6'']' + Chr(10) + 'close ok' + Chr(10) + 'join ok');
  if Pool <> nil then Pool.Free;
  PoolTargets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  PoolTargets := TPoolTargets.Create;
  Pool := nil; AsyncRes := nil;
  try
    Pool := Ctx.NewPool(2);
    RegisterAll;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('apply ' + PythonReprStr(Pool.Apply('fail', ['x'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Pool.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Pool.Join;
    AddLog('join ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR ValueError bad' + Chr(10) + 'close ok' + Chr(10) + 'join ok');
  if Pool <> nil then Pool.Free;
  PoolTargets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  PoolTargets := TPoolTargets.Create;
  Pool := nil; AsyncRes := nil;
  try
    Pool := Ctx.NewPool(1);
    RegisterAll;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AsyncRes := Pool.ApplyAsync('sleepy', ['x']);
    AddLog('get ' + PythonReprStr(AsyncRes.Get(50)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('get ' + PythonReprStr(AsyncRes.Get(5000)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('ready ' + BoolStr(AsyncRes.Ready) + ' successful ' + BoolStr(AsyncRes.Successful));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Pool.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Pool.Join;
    AddLog('join ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR TimeoutError ' + Chr(10) + 'get ''slept''' + Chr(10) + 'ready True successful True' + Chr(10) + 'close ok' + Chr(10) + 'join ok');
  if Pool <> nil then Pool.Free;
  PoolTargets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  PoolTargets := TPoolTargets.Create;
  Pool := nil; AsyncRes := nil;
  try
    Pool := Ctx.NewPool(2);
    RegisterAll;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('apply ' + PythonReprStr(Pool.Apply('double', ['3'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Pool.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('apply ' + PythonReprStr(Pool.Apply('double', ['4'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Pool.Join;
    AddLog('join ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'apply ''6''' + Chr(10) + 'close ok' + Chr(10) + 'ERR ValueError Pool not running' + Chr(10) + 'join ok');
  if Pool <> nil then Pool.Free;
  PoolTargets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  PoolTargets := TPoolTargets.Create;
  Pool := nil; AsyncRes := nil;
  try
    Pool := Ctx.NewPool(2);
    RegisterAll;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Pool.Join;
    AddLog('join ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Pool.Terminate;
    AddLog('terminate ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Pool.Join;
    AddLog('join ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR ValueError Pool is still running' + Chr(10) + 'terminate ok' + Chr(10) + 'join ok');
  if Pool <> nil then Pool.Free;
  PoolTargets.Free;
  Ctx.Free;
  Acc := '';
  Ctx := MpGetContext('fork');
  PoolTargets := TPoolTargets.Create;
  Pool := nil; AsyncRes := nil;
  try
    Pool := Ctx.NewPool(1);
    RegisterAll;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AsyncRes := Pool.ApplyAsync('sleepy', ['x']);
    AddLog('submit ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Pool.Terminate;
    AddLog('terminate ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Pool.Join;
    AddLog('join ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'submit ok' + Chr(10) + 'terminate ok' + Chr(10) + 'join ok');
  if Pool <> nil then Pool.Free;
  PoolTargets.Free;
  Ctx.Free;
  { Manual: Kill() sends SIGKILL; exitcode is -9. }
  Acc := '';
  Ctx := MpGetContext('fork');
  Targets := TTargets.Create;
  MpPipe(False, RConn, WConn);
  Targets.Conn := WConn;
  Proc := Ctx.NewProcess(@Targets.TargetSleep, 'Sleeper');
  try
    Proc.Start;
    Proc.Kill;
    Proc.Join;
    AddLog('exit ' + ExitRepr(Proc));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'exit -9');
  Proc.Free;
  RConn.Free;
  WConn.Free;
  Targets.Free;
  Ctx.Free;
  { Manual: large SendBytes/RecvBytes roundtrip (>16384). }
  Acc := '';
  MpPipe(False, RConn, WConn);
  SetLength(BigData, 20000);
  for I := 0 to High(BigData) do
    BigData[I] := Byte((I * 7) mod 251);
  WConn.SendBytes(BigData);
  BigBack := RConn.RecvBytes;
  AddLog('len=' + IntToStr(System.Length(BigBack)) +
    ' first=' + IntToStr(BigBack[0]) +
    ' mid=' + IntToStr(BigBack[10000]) +
    ' last=' + IntToStr(BigBack[19999]));
  Chk(Acc, 'len=20000 first=0 mid=222 last=186');
  RConn.Free;
  WConn.Free;
  { Manual: spawn context is unavailable in this build. }
  Acc := '';
  try
    Ctx := MpGetContext('spawn');
    AddLog('spawn ok');
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR ProcessError start method not available in this build: spawn');
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
