program test_ServerKit;

{ Console test runner for ServerKit. The operations a client test does not
  need itself are tried here. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, PyTypes, StringX, SocketX,
  Ssl, TestKit, ServerKit;

const
  STEPS: array[0..12] of TKitStep = (
    (C: ''; R: 'plain'),
    (C: 'server|send hi\r\n'#10'line'#10'bytes 2'#10'dot'#10'dot'#10 +
      'rep 3 a\p'#10'eof'; R: ''),
    (C: 'connect'; R: ''),
    (C: 'recv|4'; R: 'b''hi\r\n'''),
    (C: 'send|x\ny\x41.\r\nq\r\n.\r\n'; R: ''),
    (C: 'recv|6'; R: 'b''a|a|a|'''),
    (C: 'send|more'; R: ''),
    (C: 'end'; R: 'b''x\n'''#10'b''yA'''#10'b''.\r\n'''#10 +
      'b''q\r\n.\r\n'''#10'b''more'''),
    (C: ''; R: 'TLS, and a client that leaves early'),
    (C: 'tlsserver|send in\r\n'#10'line'#10'line'; R: ''),
    (C: 'connect|tls'; R: ''),
    (C: 'recv|4'; R: 'b''in\r\n'''),
    (C: 'end'; R: 'b'''''#10'b''''')
  );

var
  Sock: TPySocket;
  Context: TSSLContext;

function Handle(const Verb: string; const A: TStringArray): string;
var
  Plain: TPySocket;
  Want: Integer;
begin
  Result := '';
  case Verb of
    '':
      FreeAndNil(Sock);
    'connect':
      begin
        Sock := CreateConnection('127.0.0.1', KitPort, 20);
        if KitArg(A, 0) = 'tls' then
        begin
          Plain := Sock;
          Sock := Context.WrapSocket(Plain, False, 'localhost');
          Plain.Free;
        end;
      end;
    'send':
      Sock.SendAllStr(A[0]);
    'recv':
      begin
        Want := StrToInt(A[0]);
        while Length(Result) < Want do
          Result := Result + Sock.RecvStr(Want - Length(Result));
        Result := PythonReprBytes(Result);
      end;
  end;
end;

begin
  Context := CreateDefaultContext(PurposeServerAuth, '', '', KitCaCert);
  KitRun(STEPS, @Handle);
  Context.Free;
  if TestFinish <> 0 then
    Halt(1);
end.
