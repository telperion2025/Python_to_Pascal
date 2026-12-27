program test_LoggingListen;

{ Console test runner for LoggingListen. logging_listen_goldens.inc, which
  src/logging_listen_goldens.py writes from real CPython 3.12.13, has what a
  client sends, and what the loggers are after it. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyErrors, SocketX, Logging, LoggingConfig,
  LoggingListen, TestKit;

{$I logging_listen_goldens.inc}

type
  TChecker = class
    function Verify(const Data: TByteArray; out Verified: TByteArray):
      Boolean;
  end;

var
  Printed: string;
  Checker: TChecker;

{ nothing for text after '!', and the rest of text after '+' }
function TChecker.Verify(const Data: TByteArray; out Verified: TByteArray):
  Boolean;
begin
  Verified := Data;
  Result := (Data = nil) or (Data[0] <> Ord('!'));
  if (Data <> nil) and (Data[0] = Ord('+')) then
    Verified := Copy(Data, 1, Length(Data) - 1);
end;

{ called in the thread of the request; the client waits for its end }
procedure Remember(const Text: string);
begin
  Printed := Printed + Text;
end;

{ the lines of socketserver around an error say who the client was, and the
  goldens have no messages of the JSON parser }
function Shown(const Text: string): string;
const
  JsonError = 'JSONDecodeError';
var
  Rule: string;
  I: Integer;
begin
  if Copy(Text, 1, Length(JsonError)) = JsonError then
    Exit(JsonError + Copy(Text, Pos(#10, Text), Length(Text)));
  Rule := StringOfChar('-', 40);
  if Copy(Text, 1, Length(Rule)) <> Rule then
    Exit(Text);
  Result := StringReplace(Text, LineEnding, #10, [rfReplaceAll]);
  { after the rule and one more line }
  for I := 1 to 2 do
    Delete(Result, 1, Pos(#10, Result));
  { then the frames, which are not those of Python }
  while (Pos('Traceback ', Result) = 1) or (Pos('  ', Result) = 1) do
    Delete(Result, 1, Pos(#10, Result));
  Result := 'handler: ' + Copy(Result, 1, Pos(#10, Result));
end;

function StateText(Ready: Boolean): string;
var
  Name: string;
  L: TLogLogger;
  H: TLogHandler;
  Part: string;
begin
  Result := '';
  for Name in TStringArray.Create('', 'a', 'a.b') do
  begin
    if Name = '' then
      L := Logging.LogRoot
    else
      L := Logging.LogGetLogger(Name);
    Part := '';
    for H in L.Handlers do
    begin
      if Part <> '' then
        Part := Part + ',';
      Part := Part + Format('%s/%d/%s', [Logging.LogPyClassName(H), H.Level,
        H.Name]);
    end;
    Result := Result + Format('%s:%d:%d:%d:[%s] ', [Name, L.Level,
      Ord(L.Propagate), Ord(L.Disabled), Part]);
  end;
  Result := Result + 'ready=' + IntToStr(Ord(Ready));
end;

procedure Send(Port: Integer; const Data: RawByteString);
var
  C: TPySocket;
begin
  C := SocketX.CreateConnection('localhost', Port);
  try
    try
      if Data <> '' then
        C.SendAllStr(Data);
      C.Shutdown(SocketX.SHUT_WR);
      { the server closes when it is done }
      while C.Recv(100) <> nil do
        ;
    except
      { it did not read all of it and has closed already, which can show at
        any of these calls: reset, broken pipe or not connected }
      on EPyOSError do ;
    end;
  finally
    C.Free;
  end;
end;

procedure TestCases;
var
  Server: TConfigServer;
  I: Integer;
begin
  Server := LoggingListen.Listen(0, @Checker.Verify);
  TestKit.CheckBool(False, Server.IsAlive, 'before Start');
  Server.Start;
  TestKit.CheckBool(True, Server.Ready.Wait(30), 'the server listens');
  TestKit.CheckBool(True, Server.IsAlive and (Server.Port > 0), 'the port');
  for I := 0 to High(Cases) do
  begin
    Printed := '';
    Server.Ready.Clear;
    Send(Server.Port, Cases[I].Data);
    TestKit.CheckStr(Cases[I].State, StateText(Server.Ready.IsSet),
      Format('case %d: the loggers', [I]));
    TestKit.CheckStr(Cases[I].Printed, Shown(Printed),
      Format('case %d: the errors', [I]));
  end;
  LoggingListen.StopListening;
  Server.Join;
  TestKit.CheckBool(False, Server.IsAlive, 'after StopListening');
  Server.Free;
end;

{ without Verify; then the port is free again, and nobody listens }
procedure TestAgain;
var
  Server: TConfigServer;
  I, Port: Integer;
  Refused: Boolean;
begin
  { nothing to stop }
  LoggingListen.StopListening;
  Port := 0;
  for I := 1 to 2 do
  begin
    Server := LoggingListen.Listen(Port);
    Server.Start;
    TestKit.CheckBool(True, Server.Ready.Wait(30), 'it listens again');
    Port := Server.Port;
    Send(Port, Cases[0].Data);
    TestKit.CheckStr('n', Logging.LogRoot.Handlers[0].Name,
      'the handler without Verify');
    LoggingListen.StopListening;
    Server.Join;
    Server.Free;
  end;
  Refused := False;
  try
    Send(Port, '');
  except
    on EPyOSError do
      Refused := True;
  end;
  TestKit.CheckBool(True, Refused, 'nobody listens');
end;

begin
  Checker := TChecker.Create;
  LoggingListen.PrintError := @Remember;
  TestCases;
  TestAgain;
  Checker.Free;
  Halt(TestKit.TestFinish);
end.
