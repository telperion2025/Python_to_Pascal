program test_lisa_serial;

{ Console test runner for the lisa_serial seam (Lisa Pascal dialect).
  Exercises the emulator-bridge loopback route: open, baud validation,
  write/flush/read in both directions, peer and closed-port error codes,
  and direct backend byte injection.
  NOT built in the verification environment (no Lisa toolchain); kept
  for the target. Exits 0 on success, 1 on failure. }

uses lisa_streamx, lisa_serial;

type
  TMsg = string[80];

var
  PassCount, FailCount: Integer;
  A, B: lisa_SerialPort;
  S, Got: lisa_ShortString;
  V: Byte;
  N: Integer;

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

  lisa_SerialInit(A);
  lisa_SerialInit(B);
  Check(A.State = lisa_SerialStateClosed, 'init closed');
  Check(A.Baud = 9600, 'init baud');
  Check(lisa_SerialOpen(A, 9600), 'open A');
  Check(lisa_SerialOpen(B, 19200), 'open B');
  Check(A.Baud = 9600, 'baud stored');
  Check(not lisa_SerialOpen(A, 100), 'low baud rejected');
  Check(lisa_SerialLastError = lisa_SerialErrBaud, 'low baud code');
  Check(not lisa_SerialSetBaud(A, 99999), 'high baud rejected');
  Check(lisa_SerialSetBaud(A, 4800), 'valid set baud');
  Check(A.Baud = 4800, 'baud updated');

  { No peer yet }
  S := 'abc';
  Check(lisa_SerialWriteString(A, S), 'write without peer queues');
  Check(lisa_SerialFlush(A) = 0, 'flush without peer flushes none');
  Check(lisa_SerialLastError = lisa_SerialErrNoPeer, 'no peer code');

  { Cross-link and flush }
  lisa_SerialConnectPair(A, B);
  Check(A.Peer = @B, 'A peer linked');
  Check(lisa_SerialFlush(A) = 3, 'flush three bytes');
  Check(lisa_SerialAvailable(B) = 3, 'peer sees three bytes');
  Check(lisa_SerialPeekByte(B, V) and (V = Ord('a')), 'peek first byte');
  N := lisa_SerialReadString(B, 2, Got);
  Check((N = 2) and (Got = 'ab'), 'read two bytes');
  Check(lisa_SerialReadByte(B, V) and (V = Ord('c')), 'read last byte');
  Check(lisa_SerialAvailable(B) = 0, 'peer empty');
  Check(A.BytesSent = 3, 'sent counter');
  Check(B.BytesReceived = 3, 'received counter');

  { Reverse direction }
  S := 'pong';
  Check(lisa_SerialWriteString(B, S), 'write reverse');
  Check(lisa_SerialFlush(B) = 4, 'flush reverse');
  N := lisa_SerialReadString(A, 4, Got);
  Check((N = 4) and (Got = 'pong'), 'reverse read');

  { Direct backend injection }
  Check(lisa_SerialReceiveByte(A, Ord('z')), 'inject byte');
  Check(lisa_SerialReadByte(A, V) and (V = Ord('z')), 'inject read');

  { Closed peer }
  lisa_SerialClose(B);
  S := 'x';
  lisa_SerialWriteString(A, S);
  Check(lisa_SerialFlush(A) = 0, 'flush to closed peer none');
  Check(lisa_SerialLastError = lisa_SerialErrPeerClosed, 'peer closed code');

  { Closed local port }
  lisa_SerialClose(A);
  Check(not lisa_SerialWriteByte(A, Ord('q')), 'write closed fails');
  Check(lisa_SerialLastError = lisa_SerialErrClosed, 'closed write code');
  Check(lisa_SerialFlush(A) = 0, 'flush closed none');
  Check(lisa_SerialLastError = lisa_SerialErrClosed, 'closed flush code');

  lisa_SerialDisconnect(B);
  Check(B.Peer = nil, 'disconnect clears peer');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
