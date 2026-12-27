program test_OsNt;

{ Tests of OsNt and of the parts of Os that differ between the systems: the
  functions of register_at_fork, and on Windows the pipes that do not block,
  the parent and exec. What Windows answers is compared with another way to
  ask it. The program starts itself with one argument as the child. Exits 0
  on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads, BaseUnix,{$ENDIF}
  {$IFDEF WINDOWS}Windows,{$ENDIF}
  SysUtils, PyTypes, PyErrors, Os, OsNt, TestKit;

var
  Order: string;

{$IFDEF UNIX}
procedure Before1;
begin
  Order := Order + 'b1 ';
end;

procedure Before2;
begin
  Order := Order + 'b2 ';
end;

procedure Child1;
begin
  Order := Order + 'c1 ';
end;

procedure Child2;
begin
  Order := Order + 'c2 ';
end;

procedure Parent1;
begin
  Order := Order + 'p1 ';
end;

procedure Parent2;
begin
  Order := Order + 'p2 ';
end;

{ In CPython 3.12.13 the same three calls give 'b2 b1 p1 p2 ' in the parent
  and 'b2 b1 c1 c2 ' in the child. }
procedure TestAtFork;
var
  Pid, Status, Code: Integer;
begin
  Os.OsRegisterAtFork(@Before1, @Child1, @Parent1);
  Os.OsRegisterAtFork(@Before2, nil, @Parent2);
  Os.OsRegisterAtFork(nil, @Child2, nil);
  Order := '';
  Pid := Os.OsFork;
  if Pid = 0 then
  begin
    Code := 1;
    if Order = 'b2 b1 c1 c2 ' then
      Code := 0;
    Os.OsExit(Code);
  end;
  TestKit.CheckStr('b2 b1 p1 p2 ', Order, 'the order in the parent');
  Os.OsWaitpid(Pid, 0, Status);
  TestKit.CheckInt(0, Os.OsWaitstatusToExitcode(Status),
    'the order in the child');
end;
{$ENDIF}

{ exec with an environment, once with a name that is looked for in PATH }
procedure TestExecErrors;
var
  Got: string;
begin
  Got := '';
  try
    Os.OsExecve('/no such/program', ['x'], ['A=B'], ['c']);
  except
    on E: EPyValueError do
      Got := E.Message;
  end;
  TestKit.CheckStr('illegal environment variable name', Got,
    'a bad name in the environment');
  Got := '';
  try
    Os.OsExecv('no such program', []);
  except
    on E: EPyValueError do
      Got := E.Message;
  end;
  TestKit.CheckStr('execv() arg 2 must not be empty', Got, 'no arguments');
  Got := '';
  try
    Os.OsExecvp('no such program at all', ['x']);
  except
    on E: EPyOSError do
      Got := E.PyName;
  end;
  TestKit.CheckStr('FileNotFoundError', Got, 'no program');
end;

{$IFDEF WINDOWS}
const
  P_WAIT_ = 0;

function MessageOf(E: Exception): string;
begin
  Result := E.Message;
  SetLength(Result, Pos(']', Result));
end;

procedure TestDrives;
var
  Drives, Volumes, Mounts: TStringArray;
  I, J, Found: Integer;
  Mask: DWORD;
begin
  Drives := OsNt.ListDrives;
  Mask := GetLogicalDrives;
  Found := 0;
  for I := 0 to 31 do
    if Mask and (DWORD(1) shl I) <> 0 then
    begin
      if Found <= High(Drives) then
        TestKit.CheckStr(Chr(Ord('A') + I) + ':\', Drives[Found],
          'a drive');
      Inc(Found);
    end;
  TestKit.CheckInt(Found, Length(Drives), 'the number of drives');
  Volumes := OsNt.ListVolumes;
  TestKit.Check(Length(Volumes) > 0, 'there is a volume');
  Found := 0;
  for I := 0 to High(Volumes) do
  begin
    TestKit.Check(Pos('\\?\Volume{', Volumes[I]) = 1, 'the name of a volume');
    Mounts := OsNt.ListMounts(Volumes[I]);
    for J := 0 to High(Mounts) do
      if Mounts[J] = 'C:\' then
        Inc(Found);
  end;
  TestKit.CheckInt(1, Found, 'one volume is C:');
end;

procedure TestDllDirectory;
var
  D: TAddedDllDirectory;
  Got: string;
begin
  D := OsNt.AddDllDirectory('C:\');
  try
    TestKit.CheckStr('<AddedDllDirectory(''C:\\'')>', D.Repr,
      'repr of a directory');
    D.Close;
    TestKit.CheckStr('<AddedDllDirectory()>', D.Repr, 'repr after close');
    Got := '';
    try
      D.Close;
    except
      on E: EPyTypeError do
        Got := E.Message;
    end;
    TestKit.CheckStr('Provided cookie was not returned from ' +
      'os.add_dll_directory', Got, 'closed twice');
  finally
    D.Free;
  end;
  Got := '';
  try
    OsNt.AddDllDirectory('C:\no such folder of the test');
  except
    on E: EPyOSError do
      Got := E.PyName;
  end;
  TestKit.CheckStr('FileNotFoundError', Got, 'no directory');
end;

procedure TestHandles;
var
  R, W: Integer;
  H: THandle;
  Got: string;
begin
  H := CreateEventW(nil, True, False, nil);
  TestKit.CheckBool(False, OsNt.GetHandleInheritable(H), 'a new handle');
  OsNt.SetHandleInheritable(H, True);
  TestKit.CheckBool(True, OsNt.GetHandleInheritable(H), 'inheritable');
  OsNt.SetHandleInheritable(H, False);
  TestKit.CheckBool(False, OsNt.GetHandleInheritable(H), 'and not again');
  CloseHandle(H);
  Got := '';
  try
    OsNt.GetHandleInheritable(H);
  except
    on E: EPyOSError do
      Got := MessageOf(E);
  end;
  TestKit.CheckStr('[WinError 6]', Got, 'a closed handle');
  Os.OsPipe(R, W);
  TestKit.CheckBool(True, Os.OsGetBlocking(R), 'a pipe blocks');
  Os.OsSetBlocking(R, False);
  TestKit.CheckBool(False, Os.OsGetBlocking(R), 'a pipe that does not');
  Os.OsSetBlocking(R, True);
  TestKit.CheckBool(True, Os.OsGetBlocking(R), 'it blocks again');
  Os.OsClose(R);
  Os.OsClose(W);
end;

procedure TestStartFile;
var
  Got: string;
begin
  Got := '';
  try
    OsNt.StartFile('C:\no such file of the test.txt');
  except
    on E: EPyOSError do
      Got := E.PyName;
  end;
  TestKit.CheckStr('FileNotFoundError', Got, 'no file to start');
end;

procedure TestProcesses;
var
  Code: Int64;
begin
  TestKit.CheckStr(
    LowerCase(SysUtils.GetEnvironmentVariable('USERNAME')),
    LowerCase(OsNt.GetLogin), 'the user');
  Code := Os.OsSpawnv(P_WAIT_, ParamStr(0), ['test',
    IntToStr(Os.OsGetpid)]);
  TestKit.CheckInt64(7, Code, 'the child knows its parent');
  Code := Os.OsSpawnve(P_WAIT_, ParamStr(0), ['test', 'env'],
    ['OSNT', 'SystemRoot'],
    ['a b=c', SysUtils.GetEnvironmentVariable('SystemRoot')]);
  TestKit.CheckInt64(8, Code, 'the environment of the child');
end;

procedure RunChild;
begin
  if ParamStr(1) = 'env' then
  begin
    if SysUtils.GetEnvironmentVariable('OSNT') = 'a b=c' then
      Os.OsExit(8);
  end
  else if IntToStr(Os.OsGetppid) = ParamStr(1) then
    Os.OsExit(7);
  Os.OsExit(1);
end;
{$ENDIF}

begin
  {$IFDEF WINDOWS}
  if ParamCount > 0 then
    RunChild;
  TestDrives;
  TestDllDirectory;
  TestHandles;
  TestStartFile;
  TestProcesses;
  {$ELSE}
  TestAtFork;
  {$ENDIF}
  TestExecErrors;
  Halt(TestKit.TestFinish);
end.
