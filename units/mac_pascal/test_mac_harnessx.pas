program test_mac_harnessx;

{ Console test runner for the mac_harnessx unit (Macintosh Pascal).
  Goldens mirror the FPC HarnessX tests.
  Build: fpc mac_streamx.pas, mac_telnetx.pas, mac_netx.pas,
  mac_harnessx.pas, then this test.
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_streamx, mac_telnetx, mac_netx, mac_harnessx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  S: mac_Session;
  Raw: mac_HChunk;
  N: Integer;
  Line: string;

procedure Check(Cond: Boolean; Msg: TMsg);
begin
  if Cond then
    PassCount := PassCount + 1
  else
  begin
    FailCount := FailCount + 1;
    WriteLn('FAIL: ', Msg);
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  Check(mac_SessionInit(S, 20, 5), 'session init ok');
  Check(mac_NetIsConnected(S.Client) and mac_NetIsConnected(S.Server),
    'both ends connected golden');
  Check(S.ServerReceived = '', 'server log empty golden');

  mac_SessionClientSendString(S, 'ls -l');
  N := mac_SessionPumpServer(S);
  Check(N = 5, 'server pumped golden');
  Check(S.ServerReceived = 'ls -l', 'server received golden');
  mac_TerminalLine(S.ServerScreen, 0, Line);
  Check(Line = 'ls -l', 'server screen golden');

  Raw.Count := 3;
  Raw.Data[0] := 65;
  Raw.Data[1] := 255;
  Raw.Data[2] := 66;
  mac_SessionClientSendBytes(S, Raw);
  mac_SessionPumpServer(S);
  Check(Length(S.ServerReceived) = 8, 'escaped byte logged golden');
  Check(S.ServerReceived[7] = Chr(255), 'escaped 255 intact golden');
  Check(S.ServerReceived[8] = 'B', 'byte after 255 golden');

  mac_SessionServerSendString(S, 'READY');
  N := mac_SessionPumpClient(S);
  Check(N = 5, 'client pumped golden');
  Check(S.ClientReceived = 'READY', 'client banner golden');
  mac_TerminalLine(S.ClientScreen, 0, Line);
  Check(Line = 'READY', 'client screen golden');

  Raw.Count := 3;
  Raw.Data[0] := 255;
  Raw.Data[1] := 251;
  Raw.Data[2] := 1;
  mac_SessionClientSendRaw(S, Raw);
  mac_SessionPumpServer(S);
  Check(S.ServerNegotiations = 1, 'server negotiation golden');
  Check((S.LastServerNegCommand = 251) and
    (S.LastServerNegOption = 1), 'server negotiation recorded golden');
  mac_SessionPumpClient(S);
  Check(S.ClientNegotiations = 1, 'client reply golden');
  Check((S.LastClientNegCommand = 253) and
    (S.LastClientNegOption = 1), 'auto DO ECHO golden');

  Raw.Count := 1;
  Raw.Data[0] := 255;
  mac_SessionClientSendRaw(S, Raw);
  mac_SessionPumpServer(S);
  Check(S.ServerNegotiations = 1, 'split negotiation buffered golden');
  Raw.Count := 2;
  Raw.Data[0] := 253;
  Raw.Data[1] := 3;
  mac_SessionClientSendRaw(S, Raw);
  mac_SessionPumpServer(S);
  Check(S.ServerNegotiations = 2, 'split negotiation done golden');
  mac_SessionPumpClient(S);
  Check((S.LastClientNegCommand = 252) and
    (S.LastClientNegOption = 3), 'auto WONT golden');

  S.AcceptEcho := False;
  Raw.Count := 3;
  Raw.Data[0] := 255;
  Raw.Data[1] := 251;
  Raw.Data[2] := 1;
  mac_SessionClientSendRaw(S, Raw);
  mac_SessionPumpServer(S);
  mac_SessionPumpClient(S);
  Check((S.LastClientNegCommand = 254) and
    (S.LastClientNegOption = 1), 'policy off DONT golden');

  Check(mac_SessionPumpServer(S) = 0, 'empty server pump golden');
  Check(mac_SessionPumpClient(S) = 0, 'empty client pump golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
