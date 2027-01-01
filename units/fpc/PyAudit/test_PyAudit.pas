program test_PyAudit;

{ The hooks of PyAudit, and the events of SocketX, Shutil, Glob, Tempfile and
  Subprocess against those of CPython (src/pyaudit_goldens.py). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, TestKit, PyAudit, SocketX, Shutil,
  Glob, Tempfile, Subprocess;

{$I pyaudit_goldens.inc}

const
  PREFIXES: array[0..4] of string = ('socket.', 'shutil.', 'glob.',
    'tempfile.', 'subprocess.');

var
  Log: string;
  Watching: Boolean;

procedure Add(const Line: string);
begin
  if Log <> '' then
    Log := Log + #10;
  Log := Log + Line;
end;

{ records the events that the generator records }
procedure Watch(const Event: string; const Args: array of const);
var
  Prefix, Line: string;
  P, Q: Integer;
begin
  if not Watching then
    Exit;
  for Prefix in PREFIXES do
    if System.Copy(Event, 1, Length(Prefix)) = Prefix then
    begin
      Line := PyAudit.AuditArgsRepr(Args);
      { the class of an object }
      if System.Copy(Line, 1, 2) = '(<' then
      begin
        P := Pos('>', Line);
        Line := '(<object' + System.Copy(Line, P, MaxInt);
      end;
      { the comma of a tuple of one }
      if (Length(Args) = 1) and Line.EndsWith(',)') then
        Line := System.Copy(Line, 1, Length(Line) - 2) + ')';
      {$IFDEF WINDOWS}
      if Prefix <> 'socket.' then
        Line := StringReplace(Line, '\\', '/', [rfReplaceAll]);
      {$ENDIF}
      { the name of a temporary file }
      if Prefix = 'tempfile.' then
      begin
        P := LastDelimiter('/', Line);
        Q := LastDelimiter('.', Line);
        TestKit.CheckInt(8, Q - P - 2, 'the length of a random name');
        Line := '(''' + Line[P + 1] + '<name>' + System.Copy(Line, Q, MaxInt);
      end;
      Add(Event + Line);
    end;
end;

{ a port that the system chose }
function HidePorts(const S: string): string;
const
  HOST = '127.0.0.1'', ';
var
  P, Q: Integer;
begin
  Result := S;
  P := Pos(HOST, Result);
  while P > 0 do
  begin
    Inc(P, Length(HOST));
    Q := P;
    while (Q <= Length(Result)) and (Result[Q] in ['0'..'9']) do
      Inc(Q);
    if Q - P >= 4 then
      Result := System.Copy(Result, 1, P - 1) + '<port>' +
        System.Copy(Result, Q, MaxInt);
    P := Pos(HOST, Result, P);
  end;
end;

procedure WriteFile(const Name, Text: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Name, fmCreate);
  try
    F.WriteBuffer(Text[1], Length(Text));
  finally
    F.Free;
  end;
end;

{ sends one packet, with sendto or sendmsg }
procedure Udp(WithSendTo: Boolean);
var
  A, B: TPySocket;
  Data: TByteArray;
begin
  Data := TByteArray.Create(120);
  A := TPySocket.Create(AF_INET, SOCK_DGRAM);
  B := TPySocket.Create(AF_INET, SOCK_DGRAM);
  try
    B.Bind(SocketX.InetAddr('127.0.0.1', 0));
    if WithSendTo then
      A.SendTo(Data, B.GetSockName)
    {$IFDEF LINUX}
    else
      A.SendMsg([Data], [], 0, B.GetSockName)
    {$ENDIF};
  finally
    A.Free;
    B.Free;
  end;
end;

procedure Tcp;
var
  S, C, A, D: TPySocket;
begin
  S := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
  C := SocketX.CreateConnection('127.0.0.1', S.GetSockName.Port, 5);
  A := S.Accept;
  D := C.Dup;
  S.Free;
  C.Free;
  A.Free;
  D.Free;
end;

{$IFDEF UNIX}
procedure UnixConnect;
var
  S: TPySocket;
begin
  S := TPySocket.Create(AF_UNIX);
  try
    S.Connect(SocketX.UnixAddr('none'));
  finally
    S.Free;
  end;
end;

procedure RunProgram(const Args: TSubprocessArgs; Opt: TRunOptions);
begin
  Opt.Popen.Stdout := Subprocess.StdDevnull;
  Subprocess.Run(Args, Opt).Free;
end;
{$ENDIF}

procedure MakeTemp;
var
  Fd: THandle;
  Name: string;
begin
  Tempfile.Mkstemp('.s', 'p', '.', False, Fd, Name);
  FileClose(Fd);
  SysUtils.DeleteFile(Name);
end;

procedure Perform(const Name: string);
var
  Host, Service: string;
  {$IFDEF UNIX}
  Opt: TRunOptions;
  {$ENDIF}
begin
  case Name of
    'socket': TPySocket.Create.Free;
    'udp': TPySocket.Create(AF_INET, SOCK_DGRAM, 17).Free;
    'tcp': Tcp;
    'sendto': Udp(True);
    'gethostbyname': SocketX.GetHostByName('127.0.0.1');
    'gethostbyname_ex': SocketX.GetHostByNameEx('127.0.0.1');
    'gethostbyaddr': SocketX.GetHostByAddr('127.0.0.1');
    'gethostname': SocketX.GetHostName;
    'getservbyname': SocketX.GetServByName('http', 'tcp');
    'getservbyname any': SocketX.GetServByName('http');
    'getservbyport': SocketX.GetServByPort(80, 'tcp');
    'getservbyport any': SocketX.GetServByPort(80);
    'getaddrinfo': SocketX.GetAddrInfo('127.0.0.1', 80);
    'getaddrinfo text': SocketX.GetAddrInfo('127.0.0.1', 'http', 2, 1, 6);
    'getaddrinfo none': SocketX.GetAddrInfoAny('80', 0, 1);
    'getnameinfo':
      SocketX.GetNameInfo(SocketX.InetAddr('127.0.0.1', 80), 3, Host,
        Service);
    'copyfile': Shutil.CopyFile('a', 'b');
    'copyfile same': Shutil.CopyFile('a', 'a');
    'copymode': Shutil.CopyMode('a', 'b');
    'copystat': Shutil.CopyStat('a', 'b');
    'copy': Shutil.Copy('a', 'b');
    'copy2': Shutil.Copy2('a', 'b');
    'copy into': Shutil.Copy('a', 'one');
    'copytree': Shutil.CopyTree('tree', 'tree2');
    'copytree none': Shutil.CopyTree('none', 'tree3');
    'move': Shutil.Move('b', 'c');
    'move into': Shutil.Move('c', 'one');
    'move none': Shutil.Move('none', 'x');
    'rmtree': Shutil.RmTree('tree2');
    'rmtree none': Shutil.RmTree('none', True);
    'make_archive': Shutil.MakeArchive('arc', 'zip', 'tree', True);
    'make_archive base':
      Shutil.MakeArchive('arc2', 'tar', '', False, 'one', True);
    'make_archive bad': Shutil.MakeArchive('arc', 'nope');
    'unpack_archive': Shutil.UnpackArchive('arc.zip', 'out', True);
    'unpack_archive format':
      Shutil.UnpackArchive('arc2.tar', 'out2', True, 'tar', 'data', True);
    'unpack_archive here': Shutil.UnpackArchive('none.zip');
    'chown none': Shutil.Chown('a', Shutil.OwnerNone, Shutil.OwnerNone);
    'chown unknown':
      Shutil.Chown('a', Shutil.OwnerName('no such user'), Shutil.OwnerId(5));
    'glob': Glob.Glob('*');
    'glob root': Glob.Glob('**', 'tree', True);
    'mkstemp': MakeTemp;
    'mkdtemp': RemoveDir(Tempfile.Mkdtemp('.d', 'q', '.'));
    {$IFDEF UNIX}
    'sendmsg (Unix)': Udp(False);
    'unix connect (Unix)': UnixConnect;
    'chown (Unix)':
      Shutil.Chown('a', Shutil.OwnerId(-1), Shutil.OwnerNone);
    'run (Unix)':
      RunProgram(Subprocess.ArgsOf(['/bin/echo', 'it''s', 'x']),
        Subprocess.RunOptions);
    'run text (Unix)':
      RunProgram(Subprocess.ArgsOf('/bin/true'), Subprocess.RunOptions);
    'run shell (Unix)':
      begin
        Opt := Subprocess.RunOptions;
        Opt.Popen.Shell := True;
        RunProgram(Subprocess.ArgsOf('exit 0'), Opt);
      end;
    'run cwd (Unix)':
      begin
        Opt := Subprocess.RunOptions;
        Opt.Popen.Cwd := 'tree';
        Opt.Popen.HasCwd := True;
        Opt.Popen.HasEnv := True;
        Opt.Popen.EnvNames := TStringArray.Create('PATH', 'A');
        Opt.Popen.EnvValues := TStringArray.Create('/bin:/usr/bin', '');
        RunProgram(Subprocess.ArgsOf(['true']), Opt);
      end;
    'run executable (Unix)':
      begin
        Opt := Subprocess.RunOptions;
        Opt.Popen.Executable := '/bin/sh';
        Opt.Popen.HasExecutable := True;
        RunProgram(Subprocess.ArgsOf(['name', '-c', ':']), Opt);
      end;
    {$ENDIF}
  else
    Add('unknown case');
  end;
end;

{ copytree() takes the files as the disk lists them, and that order is not
  the same on every disk. Want has the file f before the folder sub; if this
  disk lists sub first, its lines go before those of f. }
function AsListed(const Want: string): string;
const
  cFile = 'shutil.copyfile(''tree/f'', ';
  cFolder = 'shutil.copytree(''tree/sub'', ';
  cEnd = 'shutil.copystat(''tree'', ';
var
  Found: TSearchRec;
  First: string;
  F, D, E: Integer;
begin
  Result := Want;
  First := '';
  if FindFirst('tree' + PathDelim + '*', faAnyFile, Found) = 0 then
    repeat
      if (First = '') and (Found.Name <> '.') and (Found.Name <> '..') then
        First := Found.Name;
    until FindNext(Found) <> 0;
  FindClose(Found);
  F := Pos(cFile, Want);
  D := Pos(cFolder, Want);
  E := Pos(cEnd, Want);
  TestKit.Check((0 < F) and (F < D) and (D < E), 'the lines of copytree');
  if First = 'sub' then
    Result := System.Copy(Want, 1, F - 1) + System.Copy(Want, D, E - D) +
      System.Copy(Want, F, D - F) + System.Copy(Want, E, Length(Want));
end;

procedure TestEvents;
var
  Top, Old, Want: string;
  I: Integer;
begin
  Old := GetCurrentDir;
  Top := Tempfile.Mkdtemp;
  SetCurrentDir(Top);
  ForceDirectories('tree' + PathDelim + 'sub');
  CreateDir('one');
  WriteFile('a', 'text');
  WriteFile('tree' + PathDelim + 'f', 'f');
  WriteFile('tree' + PathDelim + 'sub' + PathDelim + 'g', 'g');
  for I := 0 to High(GOLDENS) do
  begin
    {$IFDEF WINDOWS}
    if Pos('(Unix)', GOLDENS[I][0]) > 0 then
      Continue;
    {$ENDIF}
    Log := '';
    Watching := True;
    try
      Perform(GOLDENS[I][0]);
    except
      on E: Exception do
        Add('error');
    end;
    Watching := False;
    Want := GOLDENS[I][1];
    {$IFDEF WINDOWS}
    { the getaddrinfo() of Windows leaves the protocol 0 when it was not
      asked for one, so create_connection() makes its socket with 0 }
    if GOLDENS[I][0] = 'tcp' then
      Want := StringReplace(Want, ', 2, 1, 6)', ', 2, 1, 0)',
        [rfReplaceAll]);
    {$ENDIF}
    if GOLDENS[I][0] = 'copytree' then
      Want := AsListed(Want);
    TestKit.CheckStr(Want, HidePorts(Log), GOLDENS[I][0]);
  end;
  SetCurrentDir(Old);
  Shutil.RmTree(Top);
end;

{ ---- the hooks themselves ---- }

type
  TAuditor = class
    Log, Veto: string;
    procedure Hook(const Event: string; const Args: array of const);
  end;

procedure TAuditor.Hook(const Event: string; const Args: array of const);
begin
  Log := Log + Event + PyAudit.AuditArgsRepr(Args) + ';';
  if Event = Veto then
    raise EPyValueError.Create('veto');
end;

procedure TestHooks;
var
  A, B: TAuditor;
  Count: Int64;
  Msg, Text: string;
begin
  TestKit.Check(not PyAudit.Auditing, 'no hook yet');
  PyAudit.AuditEvent('before', []);
  A := TAuditor.Create;
  B := TAuditor.Create;
  PyAudit.AuditAddHook(@A.Hook);
  TestKit.Check(PyAudit.Auditing, 'a hook');
  Count := 1 shl 40;
  Text := 'it''s';
  PyAudit.AuditEvent('x', [1, Count, True, False, 1.5, Text, 'c', nil, A,
    TAuditor]);
  TestKit.CheckStr('x(1, 1099511627776, True, False, 1.5, "it''s", ''c'', ' +
    'None, <TAuditor>, <class TAuditor>);', A.Log, 'the arguments');
  A.Log := '';
  PyAudit.AuditEvent('y', PyAudit.TAuditArgs.Create(
    PyAudit.AuditText(Text), PyAudit.AuditText(Text, False),
    PyAudit.AuditInt(Count), PyAudit.AuditInt(Count, False),
    PyAudit.AuditBool(True), PyAudit.AuditText('')));
  TestKit.CheckStr('y("it''s", None, 1099511627776, None, True, '''');',
    A.Log, 'arguments that may be None');
  A.Log := '';
  { an exception of a hook stops the hooks after it, and the operation }
  PyAudit.AuditAddHook(@B.Hook);
  A.Veto := 'z';
  Msg := '';
  try
    PyAudit.AuditEvent('z', [1]);
  except
    on E: EPyValueError do
      Msg := E.Message;
  end;
  TestKit.CheckStr('veto', Msg, 'a hook stops the operation');
  TestKit.CheckStr('sys.addaudithook();z(1,);', A.Log, 'the first hook');
  TestKit.CheckStr('', B.Log, 'the second hook');
  { and a hook that is not wanted is not added }
  A.Veto := 'sys.addaudithook';
  PyAudit.AuditAddHook(@Watch);
  Watching := True;
  Log := '';
  PyAudit.AuditEvent('socket.none', []);
  TestKit.CheckStr('', Log, 'a hook that was refused');
  PyAudit.AuditClearHooks;
  TestKit.Check(not PyAudit.Auditing, 'no hook any more');
  Watching := False;
  A.Free;
  B.Free;
end;

begin
  TestHooks;
  PyAudit.AuditAddHook(@Watch);
  TestEvents;
  Halt(TestKit.TestFinish);
end.
