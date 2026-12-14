program test_SocketServer;

{ Console test runner for SocketServer. Loopback-only
  tests with deterministic synchronization (handler
  signals via flags polled with generous deadlines; no
  exact timing assertions). Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF} SysUtils, Classes, Sockets, BaseUnix, SocketServer;

type
  TEchoHandler = class(TStreamRequestHandler)
  public
    procedure Handle; override;
  end;

  TDatagramEchoHandler = class(TDatagramRequestHandler)
  public
    procedure Handle; override;
  end;

  TServerThread = class(TThread)
  public
    Server: TBaseServer;
    procedure Execute; override;
  end;

procedure TEchoHandler.Handle;
var
  Line: string;
  I: Integer;
begin
  Line := ReadLine;
  for I := 1 to Length(Line) do
    Line[I] := UpCase(Line[I]);
  if Length(Line) > 0 then
    WFile.Write(Line[1], Length(Line));
end;

procedure TDatagramEchoHandler.Handle;
var
  I: Integer;
begin
  for I := 0 to High(Packet) do
    Packet[I] := Byte(UpCase(Chr(Packet[I])));
  SendResponse(Packet);
end;

procedure TServerThread.Execute;
begin
  Server.ServeForever(0.05);
end;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg: string;
  Srv: TThreadingTCPServer;
  USrv: TThreadingUDPServer;
  Th: TServerThread;
  Cli, UdpCli: Integer;
  SA: TInetSockAddr;
  Len: Integer;
  Buf: array[0..255] of Byte;
  N: Integer;
  Got: string;
  SendBuf: array[0..7] of Byte;

function Addr(const Host: string; Port: Integer): TServerAddress;
begin
  Result.Host := Host;
  Result.Port := Port;
end;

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
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function RecvN(Fd: Integer; Count: Integer): string;
var
  T0: int64;
  N: Integer;
begin
  Result := '';
  T0 := GetTickCount64;
  while Length(Result) < Count do
  begin
    N := fpRecv(Fd, @Buf[0], Count - Length(Result), 0);
    if N > 0 then
    begin
      SetLength(Result, Length(Result) + N);
      Move(Buf[0], Result[Length(Result) - N + 1], N);
    end
    else if GetTickCount64 - T0 > 10000 then
      Break;
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  { bind conflict raises OSError-style error }
  Srv := TThreadingTCPServer.Create(
    Addr('127.0.0.1', 0), TEchoHandler);
  Check(Srv.ServerAddress.Port > 0, 'ephemeral port golden');
  CheckStr('127.0.0.1', Srv.ServerAddress.Host, 'bind host golden');
  Check(Srv.RequestQueueSize = 5, 'queue size golden');
  Check(not Srv.AllowReuseAddress, 'reuse default golden');

  Caught := False; EMsg := '';
  try
    TThreadingTCPServer.Create(
      Addr('127.0.0.1', Srv.ServerAddress.Port), TEchoHandler);
  except
    on E: Exception do begin Caught := True; EMsg := E.Message; end;
  end;
  Check(Caught, 'bind conflict raises golden');
  Check(Pos('[Errno ', EMsg) = 1, 'bind conflict msg golden');

  Th := TServerThread.Create(True);
  Th.Server := Srv;
  Th.FreeOnTerminate := False;
  Th.Start;

  Cli := fpSocket(AF_INET, SOCK_STREAM, 0);
  FillChar(SA, SizeOf(SA), 0);
  SA.sin_family := AF_INET;
  SA.sin_port := htons(Word(Srv.ServerAddress.Port));
  SA.sin_addr.s_addr := htonl(StrToHostAddr('127.0.0.1').s_addr);
  Len := SizeOf(SA);
  Check(fpConnect(Cli, PSockAddr(@SA), Len) = 0, 'connect golden');
  SendBuf[0] := Byte('h'); SendBuf[1] := Byte('e');
  SendBuf[2] := Byte('l'); SendBuf[3] := Byte('l');
  SendBuf[4] := Byte('o'); SendBuf[5] := 10;
  fpSend(Cli, @SendBuf[0], 6, 0);
  Got := RecvN(Cli, 6);
  CheckStr('HELLO' + #10, Got, 'echo golden');
  fpClose(Cli);

  Srv.Shutdown;
  Th.WaitFor;
  Check(True, 'shutdown returns golden');
  Th.Free;
  Srv.ServerClose;
  Srv.Free;

  { UDP }
  USrv := TThreadingUDPServer.Create(
    Addr('127.0.0.1', 0),
    TDatagramEchoHandler);
  Check(USrv.ServerAddress.Port > 0, 'udp ephemeral port golden');
  Th := TServerThread.Create(True);
  Th.Server := USrv;
  Th.FreeOnTerminate := False;
  Th.Start;

  UdpCli := fpSocket(AF_INET, SOCK_DGRAM, 0);
  FillChar(SA, SizeOf(SA), 0);
  SA.sin_family := AF_INET;
  SA.sin_port := htons(Word(USrv.ServerAddress.Port));
  SA.sin_addr.s_addr := htonl(StrToHostAddr('127.0.0.1').s_addr);
  Len := SizeOf(SA);
  SendBuf[0] := Byte('p'); SendBuf[1] := Byte('i');
  SendBuf[2] := Byte('n'); SendBuf[3] := Byte('g');
  fpSendTo(UdpCli, @SendBuf[0], 4, 0, PSockAddr(@SA), Len);
  N := fpRecv(UdpCli, @Buf[0], SizeOf(Buf), 0);
  Got := '';
  if N > 0 then
  begin
    SetLength(Got, N);
    Move(Buf[0], Got[1], N);
  end;
  CheckStr('PING', Got, 'udp echo golden');
  fpClose(UdpCli);

  USrv.Shutdown;
  Th.WaitFor;
  Th.Free;
  USrv.ServerClose;
  USrv.Free;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
