unit lisa_serial;

{ lisa_serial - Lisa serial transport seam (Mac-Pi / Lisa-Pi Phase 2).

  Lisa has no TCP stack. The Lisa-Pi design terminates IP on the Pi and
  bridges the Pi to the Lisa serial port, so the harness protocol needs
  one transport shape it can feed bytes through either way. This unit
  defines that seam for the Lisa side, in the same conservative
  Clascal-era subset as lisa_streamx/lisa_netx:

    * lisa_SerialPort owns two bounded lisa_StreamBuffer queues (Tx and
      Rx), a status and a baud setting.
    * A caller writes bytes into Tx with lisa_SerialWrite*; the emulator
      bridge (or a real serial driver) calls lisa_SerialFlush to move
      them onto the wire. Bytes arriving from the wire are placed in Rx
      with lisa_SerialReceive*, and the harness reads them through
      lisa_SerialRead*.
    * lisa_SerialConnectPair cross-links two ports (Tx of one becomes Rx
      of the other at Flush). That is the emulator-bridged test route
      until a real Lisa toolchain or hardware is available.

  Error codes follow the lisa_ convention: operations return Boolean or
  a count, and failures set lisa_SerialLastError:
    1 = port not open, 2 = no peer connected, 3 = peer not open,
    4 = receive queue full, 5 = transmit queue full, 6 = invalid baud.

  This is a design-first seam, not a hardware driver: the actual Lisa
  serial register access (SCC/Z8530) is the per-target backend behind
  Receive/Flush. NOT compiled with a Lisa toolchain (none available);
  temp-checked under FPC objfpc like the other lisa_ units. }

interface

uses lisa_streamx;

const
  lisa_SerialErrNone = 0;
  lisa_SerialErrClosed = 1;
  lisa_SerialErrNoPeer = 2;
  lisa_SerialErrPeerClosed = 3;
  lisa_SerialErrRxFull = 4;
  lisa_SerialErrTxFull = 5;
  lisa_SerialErrBaud = 6;

  lisa_SerialMinBaud = 300;
  lisa_SerialMaxBaud = 19200;

type
  lisa_SerialState = (lisa_SerialStateClosed, lisa_SerialStateOpen);
  lisa_SerialPortPtr = ^lisa_SerialPort;

  lisa_SerialPort = record
    State: lisa_SerialState;
    Baud: LongInt;
    Tx: lisa_StreamBuffer;
    Rx: lisa_StreamBuffer;
    Peer: lisa_SerialPortPtr;
    BytesSent: LongInt;
    BytesReceived: LongInt;
  end;

var
  lisa_SerialLastError: Integer;

procedure lisa_SerialInit(var P: lisa_SerialPort);
function lisa_SerialOpen(var P: lisa_SerialPort; Baud: LongInt): Boolean;
procedure lisa_SerialClose(var P: lisa_SerialPort);
function lisa_SerialSetBaud(var P: lisa_SerialPort;
  Baud: LongInt): Boolean;
procedure lisa_SerialConnectPair(var A, B: lisa_SerialPort);
procedure lisa_SerialDisconnect(var P: lisa_SerialPort);
function lisa_SerialWriteByte(var P: lisa_SerialPort; V: Byte): Boolean;
function lisa_SerialWriteString(var P: lisa_SerialPort;
  S: lisa_ShortString): Boolean;
function lisa_SerialFlush(var P: lisa_SerialPort): Integer;
function lisa_SerialReceiveByte(var P: lisa_SerialPort;
  V: Byte): Boolean;
function lisa_SerialAvailable(var P: lisa_SerialPort): Integer;
function lisa_SerialPeekByte(var P: lisa_SerialPort;
  var V: Byte): Boolean;
function lisa_SerialReadByte(var P: lisa_SerialPort;
  var V: Byte): Boolean;
function lisa_SerialReadString(var P: lisa_SerialPort; N: Integer;
  var S: lisa_ShortString): Integer;

implementation

procedure lisa_SerialInit(var P: lisa_SerialPort);
begin
  P.State := lisa_SerialStateClosed;
  P.Baud := 9600;
  lisa_StreamInit(P.Tx);
  lisa_StreamInit(P.Rx);
  P.Peer := nil;
  P.BytesSent := 0;
  P.BytesReceived := 0;
  lisa_SerialLastError := lisa_SerialErrNone;
end;

function lisa_SerialOpen(var P: lisa_SerialPort; Baud: LongInt): Boolean;
begin
  if (Baud < lisa_SerialMinBaud) or (Baud > lisa_SerialMaxBaud) then
  begin
    lisa_SerialLastError := lisa_SerialErrBaud;
    lisa_SerialOpen := False;
  end
  else
  begin
    P.State := lisa_SerialStateOpen;
    P.Baud := Baud;
    lisa_SerialLastError := lisa_SerialErrNone;
    lisa_SerialOpen := True;
  end;
end;

procedure lisa_SerialClose(var P: lisa_SerialPort);
begin
  P.State := lisa_SerialStateClosed;
end;

function lisa_SerialSetBaud(var P: lisa_SerialPort;
  Baud: LongInt): Boolean;
begin
  if (Baud < lisa_SerialMinBaud) or (Baud > lisa_SerialMaxBaud) then
  begin
    lisa_SerialLastError := lisa_SerialErrBaud;
    lisa_SerialSetBaud := False;
  end
  else
  begin
    P.Baud := Baud;
    lisa_SerialLastError := lisa_SerialErrNone;
    lisa_SerialSetBaud := True;
  end;
end;

procedure lisa_SerialConnectPair(var A, B: lisa_SerialPort);
begin
  A.Peer := @B;
  B.Peer := @A;
end;

procedure lisa_SerialDisconnect(var P: lisa_SerialPort);
begin
  P.Peer := nil;
end;

function lisa_SerialWriteByte(var P: lisa_SerialPort; V: Byte): Boolean;
begin
  if P.State <> lisa_SerialStateOpen then
  begin
    lisa_SerialLastError := lisa_SerialErrClosed;
    lisa_SerialWriteByte := False;
  end
  else if not lisa_StreamWriteByte(P.Tx, V) then
  begin
    lisa_SerialLastError := lisa_SerialErrTxFull;
    lisa_SerialWriteByte := False;
  end
  else
  begin
    lisa_SerialLastError := lisa_SerialErrNone;
    lisa_SerialWriteByte := True;
  end;
end;

function lisa_SerialWriteString(var P: lisa_SerialPort;
  S: lisa_ShortString): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := True;
  for I := 1 to Length(S) do
    if not lisa_SerialWriteByte(P, Byte(S[I])) then
      Ok := False;
  lisa_SerialWriteString := Ok;
end;

{ Move queued Tx bytes to the peer's Rx queue. Returns the byte count. }
function lisa_SerialFlush(var P: lisa_SerialPort): Integer;
var
  V: Byte;
  Count: Integer;
begin
  Count := 0;
  if P.State <> lisa_SerialStateOpen then
  begin
    lisa_SerialLastError := lisa_SerialErrClosed;
    lisa_SerialFlush := 0;
    Exit;
  end;
  if P.Peer = nil then
  begin
    lisa_SerialLastError := lisa_SerialErrNoPeer;
    lisa_SerialFlush := 0;
    Exit;
  end;
  if P.Peer^.State <> lisa_SerialStateOpen then
  begin
    lisa_SerialLastError := lisa_SerialErrPeerClosed;
    lisa_SerialFlush := 0;
    Exit;
  end;
  while lisa_StreamReadByte(P.Tx, V) do
  begin
    if not lisa_StreamWriteByte(P.Peer^.Rx, V) then
    begin
      lisa_SerialLastError := lisa_SerialErrRxFull;
      Break;
    end;
    Count := Count + 1;
    P.BytesSent := P.BytesSent + 1;
    P.Peer^.BytesReceived := P.Peer^.BytesReceived + 1;
  end;
  lisa_StreamCompact(P.Tx);
  if Count > 0 then
    lisa_SerialLastError := lisa_SerialErrNone;
  lisa_SerialFlush := Count;
end;

{ Backend entry: the wire driver deposits one byte into the Rx queue. }
function lisa_SerialReceiveByte(var P: lisa_SerialPort;
  V: Byte): Boolean;
begin
  if P.State <> lisa_SerialStateOpen then
  begin
    lisa_SerialLastError := lisa_SerialErrClosed;
    lisa_SerialReceiveByte := False;
  end
  else if not lisa_StreamWriteByte(P.Rx, V) then
  begin
    lisa_SerialLastError := lisa_SerialErrRxFull;
    lisa_SerialReceiveByte := False;
  end
  else
  begin
    P.BytesReceived := P.BytesReceived + 1;
    lisa_SerialLastError := lisa_SerialErrNone;
    lisa_SerialReceiveByte := True;
  end;
end;

function lisa_SerialAvailable(var P: lisa_SerialPort): Integer;
begin
  lisa_SerialAvailable := lisa_StreamAvailable(P.Rx);
end;

function lisa_SerialPeekByte(var P: lisa_SerialPort;
  var V: Byte): Boolean;
begin
  lisa_SerialPeekByte := lisa_StreamPeekByte(P.Rx, V);
end;

function lisa_SerialReadByte(var P: lisa_SerialPort;
  var V: Byte): Boolean;
begin
  lisa_SerialReadByte := lisa_StreamReadByte(P.Rx, V);
end;

function lisa_SerialReadString(var P: lisa_SerialPort; N: Integer;
  var S: lisa_ShortString): Integer;
begin
  lisa_SerialReadString := lisa_StreamReadString(P.Rx, N, S);
end;

begin
  lisa_SerialLastError := lisa_SerialErrNone;
end.
