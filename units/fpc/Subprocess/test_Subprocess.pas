program test_Subprocess;

{ Console test runner for Subprocess. Expected values from real
  CPython 3.12 subprocess behaviour probed 2026-12-11 (echo/cat/
  exit codes are deterministic; timeout uses a generous elapsed
  bound, never an exact timing assert).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF} SysUtils, PyTypes, TestKit, Subprocess;

function SA(const V: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V));
  for I := 0 to High(V) do
    Result[I] := V[I];
end;

var
  R: TCompletedResult;
  P: TPopen;
  OutS, ErrS, EMsg: string;
  RC: Integer;
  Running: Boolean;
  T0: QWord;
  Caught: Boolean;
  CpeRc: Integer;
  CpeCmd0, TeCmd0: string;
  TeTimeout: Double;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

{ Commands per platform. On Windows, use what every Windows has (cmd.exe,
  ping) instead of /bin tools; cmd's echo ends lines with CRLF. 'ping -n 6'
  takes about 5 s, like 'sleep 5' (timeout.exe refuses redirected stdin). }
{$IFDEF WINDOWS}
const
  NL = #13#10;
function EchoCmd(const Text: string): TStringArray;
begin
  Result := SA(['cmd', '/c', 'echo ' + Text]);
end;
function CatExit3: TStringArray;
begin
  Result := SA(['cmd', '/c', 'more & exit /b 3']);
end;
function FalseCmd: TStringArray;
begin
  Result := SA(['cmd', '/c', 'exit /b 1']);
end;
function OutErrExit7: TStringArray;
begin
  Result := SA(['cmd', '/c', 'echo out& 1>&2 echo err& exit /b 7']);
end;
function Sleep5: TStringArray;
begin
  Result := SA(['ping', '-n', '6', '127.0.0.1']);
end;
{$ELSE}
const
  NL = #10;
function EchoCmd(const Text: string): TStringArray;
begin
  Result := SA(['/bin/echo', Text]);
end;
function CatExit3: TStringArray;
begin
  Result := SA(['/bin/sh', '-c', 'cat; exit 3']);
end;
function FalseCmd: TStringArray;
begin
  Result := SA(['/usr/bin/false']);
end;
function OutErrExit7: TStringArray;
begin
  Result := SA(['/bin/sh', '-c', 'echo out; echo err >&2; exit 7']);
end;
function Sleep5: TStringArray;
begin
  Result := SA(['/bin/sleep', '5']);
end;
{$ENDIF}

begin
  { run: stdout capture, exit 0 }
  R := RunCmd(EchoCmd('hello world'));
  CheckInt(0, R.ReturnCode, 'run echo rc golden');
  CheckStr('hello world' + NL, R.Stdout, 'run echo stdout golden');
  CheckStr('', R.Stderr, 'run echo stderr golden');
  CheckStr(EchoCmd('x')[0], R.Args[0], 'run args golden');

  { run: stdin piping + nonzero exit without check }
  R := RunCmd(CatExit3, 'input-data');
  CheckInt(3, R.ReturnCode, 'run cat rc golden');
  { cat copies stdin exactly; Windows 'more' appends a line ending }
  Check(Pos('input-data', R.Stdout) = 1, 'run cat stdin golden');

  { check_output }
  CheckStr('hi' + NL,
    CheckOutputCmd(EchoCmd('hi')), 'check_output golden');

  { check=True raises CalledProcessError (CPython 3.12 message) }
  ResetCatch;
  CpeRc := -999;
  CpeCmd0 := '';
  try
    R := RunCmd(FalseCmd, '', -1, True);
  except
    on E: ECalledProcessError do
    begin
      Caught := True;
      CpeRc := E.ReturnCode;
      CpeCmd0 := E.Cmd[0];
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'run check raises golden');
  {$IFDEF WINDOWS}
  CheckStr('Command ''[''cmd'', ''/c'', ''exit /b 1'']'' returned ' +
    'non-zero exit status 1.', EMsg, 'run check msg golden');
  {$ELSE}
  CheckStr('Command ''[''/usr/bin/false'']'' returned non-zero exit status 1.',
    EMsg, 'run check msg golden');
  {$ENDIF}
  CheckInt(1, CpeRc, 'called rc field golden');
  CheckStr(FalseCmd[0], CpeCmd0, 'called cmd field golden');

  { separate stdout/stderr via TPopen.Communicate }
  P := TPopen.Create(OutErrExit7);
  RC := P.Communicate('', OutS, ErrS);
  CheckInt(7, RC, 'popen rc golden');
  CheckStr('out' + NL, OutS, 'popen stdout golden');
  CheckStr('err' + NL, ErrS, 'popen stderr golden');
  { repeat Communicate returns the cached outcome }
  RC := P.Communicate('ignored', OutS, ErrS);
  CheckInt(7, RC, 'popen repeat rc golden');
  CheckStr('out' + NL, OutS, 'popen repeat stdout golden');
  P.Free;

  { timeout: /bin/sleep killed, TimeoutExpired raised }
  T0 := GetTickCount64;
  ResetCatch;
  TeTimeout := -1;
  TeCmd0 := '';
  try
    R := RunCmd(Sleep5, '', 0.3);
  except
    on E: ESubprocessTimeout do
    begin
      Caught := True;
      TeTimeout := E.TimeoutSec;
      TeCmd0 := E.Cmd[0];
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'run timeout raises golden');
  Check(GetTickCount64 - T0 < 4000, 'run timeout prompt golden');
  Check(Pos('timed out after 0.3 seconds', EMsg) > 0,
    'run timeout msg golden');
  CheckNear(0.3, TeTimeout, 'timeout field golden');
  CheckStr(Sleep5[0], TeCmd0, 'timeout cmd field golden');

  { missing executable: CPython FileNotFoundError-style message }
  ResetCatch;
  try
    R := RunCmd(SA(['/nope/cmd_xyz']));
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'run missing exe raises golden');
  {$IFDEF WINDOWS}
  CheckStr('[WinError 2] The system cannot find the file specified',
    EMsg, 'run missing exe msg golden');
  {$ELSE}
  CheckStr('[Errno 2] No such file or directory: ''/nope/cmd_xyz''',
    EMsg, 'run missing exe msg golden');
  {$ENDIF}

  { poll / kill / wait lifecycle }
  P := TPopen.Create(Sleep5);
  RC := P.Poll(Running);
  Check(Running, 'poll running golden');
  P.Kill;
  RC := P.Wait(5);
  Check(P.HasReturnCode, 'wait after kill golden');
  RC := P.Poll(Running);
  Check(not Running, 'poll after kill golden');
  P.Free;

  { terminate lifecycle }
  P := TPopen.Create(Sleep5);
  P.Terminate;
  T0 := GetTickCount64;
  RC := P.Wait(5);
  Check(GetTickCount64 - T0 < 4000, 'terminate prompt golden');
  P.Free;

  if TestFinish <> 0 then
    Halt(1);
end.
