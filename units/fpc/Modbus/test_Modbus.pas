program test_Modbus;

{ Console test runner for ModbusPdu and Modbus. Messages, frames, values
  and the answers of a server are compared with pymodbus 3.17
  (src/modbus_goldens.py); then clients talk to servers of this program on
  the loopback.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyErrors, TestKit, SocketX, Ssl, Threading, ModbusPdu,
  Modbus;

{$I modbus_goldens.inc}
type
  TCertFile = record
    Name, Text: string;
  end;

{$I ../Ssl/ssl_certs.inc}

type
  { keeps what is sent and gives prepared answers }
  TFakeClient = class(TModbusClient)
  protected
    procedure DoConnect; override;
    procedure DoClose; override;
    function GetConnected: Boolean; override;
    procedure DoSend(const Data: RawByteString); override;
    function DoReceive(const Seconds: Double): RawByteString; override;
    function Place: string; override;
  public
    Open: Boolean;
    Sent: RawByteString;
    Answers: TStringArray;
    Request: string;
    Received: Integer;
    procedure Shown(Sender: TObject; Sending: Boolean; Pdu: TModbusPdu);
    { Answers with a frame of Modbus TCP around Payload }
    procedure Answer(const Payload: RawByteString);
  end;

  TWatcher = class
  public
    Packets, Pdus, Connects, Disconnects: Integer;
    Accesses: string;
    procedure OnPacket(Sender: TObject; Sending: Boolean;
      var Data: RawByteString);
    procedure OnPdu(Sender: TObject; Sending: Boolean; Pdu: TModbusPdu);
    procedure OnConnect(Sender: TObject; Connected: Boolean);
    procedure OnAccess(Device: TSimDevice; Access: TSimAccess);
  end;

  { one end of a wire for a serial port, which is a socket here }
  TWire = class
  public
    Listener, Line: TPySocket;
    constructor Create;
    destructor Destroy; override;
    function Url: string;
    procedure Take;
    function Read(Count: Integer): RawByteString;
  end;

var
  F: TStringArray;
  Row: string;
  Fake: TFakeClient;
  Responder: TModbusResponder;
  Store: TModbusSimStore;
  Options: TModbusServer;

procedure TFakeClient.DoConnect;
begin
  Open := True;
end;

procedure TFakeClient.DoClose;
begin
  Open := False;
end;

function TFakeClient.GetConnected: Boolean;
begin
  Result := Open;
end;

procedure TFakeClient.DoSend(const Data: RawByteString);
begin
  Sent := Sent + Data;
end;

function TFakeClient.DoReceive(const Seconds: Double): RawByteString;
begin
  Result := '';
  Inc(Received);
  if Answers = nil then
    Exit;
  Result := Answers[0];
  System.Delete(Answers, 0, 1);
end;

function TFakeClient.Place: string;
begin
  Result := 'nowhere';
end;

procedure TFakeClient.Shown(Sender: TObject; Sending: Boolean;
  Pdu: TModbusPdu);
var
  Tid: Integer;
begin
  if not Sending then
    Exit;
  Tid := Pdu.TransactionId;
  Pdu.TransactionId := 0;
  Request := Pdu.ToString;
  Pdu.TransactionId := Tid;
end;

procedure TFakeClient.Answer(const Payload: RawByteString);
begin
  SetLength(Answers, Length(Answers) + 1);
  { the transaction 0 fits to any request }
  Answers[High(Answers)] := #0#1#0#0#0 + Chr(Length(Payload)) + Payload;
end;

procedure TWatcher.OnPacket(Sender: TObject; Sending: Boolean;
  var Data: RawByteString);
begin
  Inc(Packets);
end;

procedure TWatcher.OnPdu(Sender: TObject; Sending: Boolean;
  Pdu: TModbusPdu);
begin
  Inc(Pdus);
end;

procedure TWatcher.OnConnect(Sender: TObject; Connected: Boolean);
begin
  if Connected then
    Inc(Connects)
  else
    Inc(Disconnects);
end;

procedure TWatcher.OnAccess(Device: TSimDevice; Access: TSimAccess);
begin
  Accesses := Accesses + SysUtils.Format('%d:%d@%d+%d ',
    [Device.Id, Access.FunctionCode, Access.Address, Access.Count]);
  if Access.Address = 101 then
    Access.ErrorCode := MB_DEVICE_BUSY
  else if Access.IsWrite and (Access.NewRegisters <> nil) then
    Access.NewRegisters[0] := Access.NewRegisters[0] + 1
  else if Access.Address = 100 then
    Access.Registers[100 - Access.StartAddress] := 4711;
end;

constructor TWire.Create;
begin
  inherited Create;
  Listener := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
  Listener.SetTimeout(5);
end;

destructor TWire.Destroy;
begin
  Listener.Free;
  Line.Free;
  inherited Destroy;
end;

function TWire.Url: string;
begin
  Result := 'socket://127.0.0.1:' + IntToStr(Listener.GetSockName.Port);
end;

procedure TWire.Take;
begin
  Line := Listener.Accept;
  Line.SetTimeout(5);
end;

function TWire.Read(Count: Integer): RawByteString;
var
  Part: RawByteString;
begin
  Result := '';
  while Length(Result) < Count do
  begin
    Part := Line.RecvStr(Count - Length(Result));
    if Part = '' then
      Exit;
    Result := Result + Part;
  end;
end;

{ ---- goldens ---- }

function B(I: Integer): string;
var
  J: Integer;
begin
  Result := '';
  if I > High(F) then
    Exit;
  SetLength(Result, Length(F[I]) div 2);
  for J := 1 to Length(Result) do
    Result[J] := Chr(StrToInt('$' + System.Copy(F[I], 2 * J, 2)));
end;

function Hex(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    Result := Result + LowerCase(IntToHex(Ord(C), 2));
end;

procedure Same(const Expected, Actual, What: string);
begin
  TestKit.CheckStr(Expected, Actual, System.Copy(Row, 1, 90) + ' ' + What);
end;

function Bools(const Text: string): TModbusBits;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Text));
  for I := 1 to Length(Text) do
    Result[I - 1] := Text[I] = '1';
end;

function BitText(const Values: array of Boolean): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Values) do
    Result := Result + IntToStr(Ord(Values[I]));
end;

function Join(const Values: array of Word): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Values) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + IntToStr(Values[I]);
  end;
end;

function Ones(Count: Integer): TModbusRegisters;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := 1;
end;

{ calls the method that the row names }
procedure Ask(const Name: string);
var
  C: TFakeClient;
begin
  C := Fake;
  case Name of
    'coils': C.ReadCoils(5, 3, 17);
    'inputs': C.ReadDiscreteInputs(65535, 2000);
    'holding': C.ReadHoldingRegisters(107, 125);
    'inputregs': C.ReadInputRegisters(8, 1, 255);
    'coil1': C.WriteCoil(172, True);
    'coil0': C.WriteCoil(172, False);
    'multicoils': C.WriteCoils(19, Bools('1011001110'));
    'reg': C.WriteRegister(1, $1234);
    'regs': C.WriteRegisters(1, [10, 258, 65535]);
    'mask': C.MaskWriteRegister(4, $F2, $25);
    'rw': C.ReadWriteRegisters(3, 6, 14, [255, 256, 7]);
    'fifo': C.ReadFifoQueue(1246);
    'readfile': C.ReadFileRecord([ModbusPdu.FileRecordToRead(4, 1, 1),
      ModbusPdu.FileRecordToRead(3, 9, 1)]);
    'writefile': C.WriteFileRecord([ModbusPdu.FileRecordToWrite(4, 7,
      #6#$AF#4#$BE#$10#$0D)]);
    'status': C.ReadExceptionStatus;
    'deviceid': C.ReportDeviceId;
    'info': C.ReadDeviceInformation(MB_INFO_EXTENDED, $80);
    'query': C.DiagQueryData(#$A5#$37#1);
    'restart1': C.DiagRestartCommunication(True);
    'restart0': C.DiagRestartCommunication(False);
    'diagreg': C.DiagReadDiagnosticRegister;
    'delimiter': C.DiagChangeAsciiDelimiter(#$3B);
    'listen': C.DiagForceListenOnly(1, False);
    'clear': C.DiagClearCounters;
    'busmsg': C.DiagReadBusMessageCount;
    'buserr': C.DiagReadBusCommErrorCount;
    'busexc': C.DiagReadBusExceptionErrorCount;
    'devmsg': C.DiagReadDeviceMessageCount;
    'devno': C.DiagReadDeviceNoResponseCount;
    'devnak': C.DiagReadDeviceNakCount;
    'devbusy': C.DiagReadDeviceBusyCount;
    'overrun': C.DiagReadBusCharOverrunCount;
    'iop': C.DiagReadIopOverrunCount;
    'clearoverrun': C.DiagClearOverrunCounter;
    'plus': C.DiagGetModbusPlus;
    'plusclear': C.DiagClearModbusPlus;
    'eventcounter': C.DiagGetCommEventCounter;
    'eventlog': C.DiagGetCommEventLog;
    'coils0': C.ReadCoils(0, 0);
    'coils2001': C.ReadCoils(0, 2001);
    'coilsaddr': C.ReadCoils(65536, 1);
    'holding126': C.ReadHoldingRegisters(0, 126);
    'holdingneg': C.ReadHoldingRegisters(-1, 1);
    'coils1969': C.WriteCoils(0, Bools(StringOfChar('1', 1969)));
    'regs124': C.WriteRegisters(0, Ones(124));
    'device256': C.ReadCoils(0, 1, 256);
    'rwaddr': C.ReadWriteRegisters(0, 1, 70000, [1]);
    'rw122': C.ReadWriteRegisters(0, 1, 0, Ones(122));
  else
    TestKit.Check(False, 'no case for ' + Name);
  end;
end;

procedure DoAsk(Bad: Boolean);
var
  Text: string;
begin
  Fake.Sent := '';
  Fake.Request := '';
  Text := '';
  try
    Ask(B(1));
  except
    on E: EModbusError do
      Text := E.Message;
  end;
  if Bad then
  begin
    Same(B(2), Text, 'refused');
    Same('', Fake.Sent, 'nothing sent');
    Exit;
  end;
  Same(Hex(B(2)), Hex(System.Copy(Fake.Sent, 7, MaxInt)), 'bytes');
  Same(B(3), Fake.Request, 'text');
end;

procedure DoMessage;
var
  Pdu: TModbusPdu;
  PduClass: TModbusPduClass;
  Wrong: string;
  Back: RawByteString;
begin
  PduClass := ModbusPdu.LookupPdu(B(2));
  if B(3) = '' then
  begin
    TestKit.Check(PduClass = nil, Row + ' unknown');
    Exit;
  end;
  if PduClass = nil then
  begin
    TestKit.Check(False, Row + ' is known');
    Exit;
  end;
  Same(B(4), IntToStr(PduClass.CalculateSize(B(1) = '1', B(2))), 'size');
  if High(F) < 5 then
    Exit;
  Pdu := PduClass.Create((B(1) = '1') and (PduClass <> TModbusException));
  try
    try
      Wrong := Pdu.Decode(B(2));
    except
      on E: EModbusError do
        Wrong := E.Message;
    end;
    Same(B(5), Wrong, 'decoded');
    Same(B(3), Pdu.PyName, 'name');
    if B(5) <> '' then
      Exit;
    Pdu.DevId := Ord(B(2)[1]);
    Same(B(6), Pdu.ToString, 'text');
    try
      Back := Pdu.Encode;
    except
      on EModbusError do
        Back := '';
    end;
    Same(Hex(B(7)), Hex(Back), 'encoded');
  finally
    Pdu.Free;
  end;
end;

function KindOf(const Name: string): TModbusFramerType;
begin
  case Name of
    'rtu': Result := ftRtu;
    'ascii': Result := ftAscii;
  else
    Result := ftSocket;
  end;
end;

procedure DoBuild;
var
  Framer: TModbusFramer;
begin
  Framer := ModbusPdu.MakeFramer(KindOf(B(1)), True);
  Same(Hex(B(3)), Hex(Framer.EncodeFrame(B(2), 258)), 'frame');
  Framer.Free;
end;

procedure DoFrame;
var
  Framer: TModbusFramer;
  Pdu: TModbusPdu;
  Used: Integer;
  Text: string;
begin
  Framer := ModbusPdu.MakeFramer(KindOf(B(1)), B(2) = '1');
  Pdu := nil;
  try
    Used := Framer.HandleFrame(B(3), StrToInt(B(4)), StrToInt(B(5)), Pdu);
    Text := '';
    if Pdu <> nil then
      Text := Pdu.ToString;
    Same(B(6), IntToStr(Used), 'used');
    Same(B(7), Text, 'message');
    Same('', B(8), 'no error');
  except
    on E: EModbusIOError do
    begin
      Same(B(6), IntToStr(E.UsedLen), 'used');
      Same(B(8), IntToStr(E.FunctionCode), 'function');
      Same(B(9), IntToStr(E.TransactionId), 'transaction');
      Same(B(10), IntToStr(E.DevId), 'device');
      Same(B(11), E.Message, 'error');
    end;
  end;
  Pdu.Free;
  Framer.Free;
end;

{ the same as devices() of the script }
function MakeDevices: TModbusSimStore;
var
  Devices: array[0..2] of TSimDevice;
  I: Integer;
begin
  Devices[0] := TSimDevice.Create(1);
  Devices[0].Coils.AddBits(3, [True, False, True]);
  Devices[0].Coils.AddBitRegisters(20, [$1234]);
  Devices[0].DiscreteInputs.AddBits(100, [True], 20);
  { in another order than the addresses }
  Devices[0].HoldingRegisters.AddInvalid(112, 2);
  Devices[0].HoldingRegisters.AddInts(100, [1, -2], mdInt16);
  Devices[0].HoldingRegisters.AddInts(104, [-3, 70000], mdInt32, 2);
  Devices[0].HoldingRegisters.AddFloats(102, [21.5]);
  Devices[0].HoldingRegisters.AddText(120, 'Hello');
  Devices[0].HoldingRegisters.AddRegisters(123, [9], 3, True);
  Devices[0].InputRegisters.AddRegisters(0, [$ABCD], 125);
  for I := 1 to 2 do
  begin
    Devices[I] := TSimDevice.CreateShared(I + 1, I = 2);
    Devices[I].Coils.AddRegisters(10, [$8001], 4);
    Devices[I].Coils.AddBits(14, Bools('1111100000000000'));
  end;
  for I := 0 to 2 do
  begin
    Devices[I].Control.Identity[MB_VENDOR_NAME] := 'Acme';
    Devices[I].Control.Identity[MB_PRODUCT_CODE] := 'A1';
    Devices[I].Control.Identity[MB_MAJOR_MINOR_REVISION] := '2.7';
    Devices[I].Control.Identity[MB_VENDOR_URL] := '';
    Devices[I].Control.Identity[MB_PRODUCT_NAME] := '';
    Devices[I].Control.Identity[MB_MODEL_NAME] := '';
  end;
  with Devices[0].Control do
  begin
    Identity[$80] := 'own';
    Identity[$FF] := StringOfChar('x', 200);
    { not one of those that a device has }
    Identity[8] := 'reserved';
    Counters[mcBusMessage] := 11;
    Counters[mcBusCommunicationError] := 12;
    Counters[mcBusExceptionError] := 13;
    Counters[mcDeviceMessage] := 14;
    Counters[mcDeviceNak] := 16;
    Counters[mcDeviceBusy] := 17;
    Counters[mcBusCharacterOverrun] := 18;
    Diagnostic[0] := True;
    Diagnostic[9] := True;
    AddEvent(ModbusPdu.RemoteReceiveEvent(True, False, False));
    AddEvent(ModbusPdu.RemoteSendEvent(True, False, False, True, False,
      False));
  end;
  Result := TModbusSimStore.Create(Devices);
end;

procedure EndServer;
begin
  FreeAndNil(Responder);
  FreeAndNil(Options);
  FreeAndNil(Store);
end;

procedure DoServer;
begin
  EndServer;
  Store := MakeDevices;
  Options := TModbusTcpServer.Create(Store);
  Options.BroadcastEnable := B(2) = '1';
  Options.IgnoreMissingDevices := B(3) = '1';
  Responder := TModbusResponder.Create(Store, ftSocket, Options);
end;

procedure DoServe;
begin
  Same(Hex(B(2)), Hex(Responder.Feed(B(1))), 'answer');
end;

function RegsOf(const Data: RawByteString): TModbusRegisters;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Data) div 2);
  for I := 0 to High(Result) do
    Result[I] := Ord(Data[2 * I + 1]) shl 8 or Ord(Data[2 * I + 2]);
end;

function BytesOf(const Regs: TModbusRegisters): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Regs) do
    Result := Result + Chr(Regs[I] shr 8) + Chr(Regs[I] and $FF);
end;

{ the bits of floats, eight bytes for each }
function FloatBytes(const Values: array of Double): string;
var
  Bits: QWord;
  I, J: Integer;
begin
  Result := '';
  for I := 0 to High(Values) do
  begin
    Move(Values[I], Bits, 8);
    for J := 7 downto 0 do
      Result := Result + Chr((Bits shr (8 * J)) and $FF);
  end;
end;

procedure DoConvert;
var
  Kind: TModbusDataType;
  Order: TModbusWordOrder;
  Parts: array of string;
  Ints, IntsBack: TInt64Array;
  Floats, FloatsBack: TDoubleArray;
  Regs: TModbusRegisters;
  Bits: QWord;
  I, J: Integer;
  Text: string;
begin
  case B(1) of
    'INT16': Kind := mdInt16;
    'UINT16': Kind := mdUInt16;
    'INT32': Kind := mdInt32;
    'UINT32': Kind := mdUInt32;
    'INT64': Kind := mdInt64;
    'UINT64': Kind := mdUInt64;
    'FLOAT32': Kind := mdFloat32;
    'FLOAT64': Kind := mdFloat64;
    'STRING': Kind := mdText;
  else
    Kind := mdBits;
  end;
  Order := woBig;
  if B(2) = 'little' then
    Order := woLittle;
  Regs := RegsOf(B(4));
  case Kind of
    mdText:
      begin
        Same(Hex(B(4)), Hex(BytesOf(ModbusPdu.TextToRegisters(B(3),
          Order))), 'registers');
        { the zero byte at the end goes }
        Text := B(3);
        if Text[Length(Text)] = #0 then
          SetLength(Text, Length(Text) - 1);
        Same(Hex(Text), Hex(ModbusPdu.RegistersToText(Regs, Order)),
          'back');
      end;
    mdBits:
      Same(Hex(B(4)), Hex(BytesOf(ModbusPdu.BitsToRegisters(Bools(B(3)),
        Order))), 'registers');
    mdFloat32, mdFloat64:
      begin
        Text := B(3);
        SetLength(Floats, Length(Text) div 8);
        for I := 0 to High(Floats) do
        begin
          Bits := 0;
          for J := 1 to 8 do
            Bits := Bits shl 8 or Ord(Text[8 * I + J]);
          Move(Bits, Floats[I], 8);
        end;
        Same(Hex(B(4)), Hex(BytesOf(ModbusPdu.FloatsToRegisters(Floats,
          Kind, Order))), 'registers');
        FloatsBack := ModbusPdu.RegistersToFloats(Regs, Kind, Order);
        if Kind = mdFloat64 then
          Same(Hex(Text), Hex(FloatBytes(FloatsBack)), 'back')
        else
          Same(Hex(B(4)), Hex(BytesOf(ModbusPdu.FloatsToRegisters(
            FloatsBack, Kind, Order))), 'there and back');
      end;
  else
    begin
      Parts := B(3).Split([' ']);
      SetLength(Ints, Length(Parts));
      for I := 0 to High(Parts) do
        Ints[I] := StrToInt64(Parts[I]);
      Same(Hex(B(4)), Hex(BytesOf(ModbusPdu.IntsToRegisters(Ints, Kind,
        Order))), 'registers');
      IntsBack := ModbusPdu.RegistersToInts(Regs, Kind, Order);
      TestKit.CheckInt(Length(Ints), Length(IntsBack), Row + ' count');
      for I := 0 to High(Ints) do
        TestKit.CheckInt64(Ints[I], IntsBack[I], Row + ' back');
      if Length(Ints) = 1 then
        TestKit.CheckInt64(Ints[0], ModbusPdu.RegistersToInt(Regs, Kind,
          Order), Row + ' one');
    end;
  end;
end;

procedure DoFromBits;
var
  Order: TModbusWordOrder;
begin
  Order := woBig;
  if B(1) = 'little' then
    Order := woLittle;
  Same(B(3), BitText(ModbusPdu.RegistersToBits(RegsOf(B(2)), Order)),
    'bits');
end;

procedure RunGoldens;
var
  I, J: Integer;
begin
  Fake := TFakeClient.Create(ftSocket, 1);
  Fake.Retries := 0;
  Fake.OnPdu := @Fake.Shown;
  for I := 0 to High(GOLDENS) do
  begin
    Row := GOLDENS[I];
    F := TStringArray(Row.Split([' ']));
    for J := 1 to High(F) do
      TestKit.Check(F[J][1] = 'x', 'field');
    case F[0] of
      'ask': DoAsk(False);
      'bad': DoAsk(True);
      'message': DoMessage;
      'build': DoBuild;
      'frame': DoFrame;
      'server': DoServer;
      'serve': DoServe;
      'convert': DoConvert;
      'frombits': DoFromBits;
    else
      TestKit.Check(False, 'unknown row ' + F[0]);
    end;
  end;
  EndServer;
  Fake.Free;
end;

{ ---- the converters and devices by hand ---- }

procedure TestValues;
var
  Text: string;
  Device: TSimDevice;
begin
  TestKit.CheckNear(21.5, ModbusPdu.RegistersToFloat([$41AC, 0]),
    'one float', 0);
  TestKit.Check(QWord(ModbusPdu.RegistersToInt([$FFFF, $FFFF, $FFFF,
    $FFFE], mdUInt64)) = QWord($FFFFFFFFFFFFFFFE), 'a large uint64');
  Text := '';
  try
    ModbusPdu.RegistersToFloats([1, 2, 3]);
  except
    on E: EModbusError do
      Text := E.Message;
  end;
  TestKit.CheckStr('Modbus Error: Registers illegal size (3) expected '
    + 'multiple of 2!', Text, 'three registers for floats');
  Text := '';
  try
    ModbusPdu.IntToRegisters(40000, mdInt16);
  except
    on E: EModbusParameter do
      Text := E.PyName;
  end;
  TestKit.CheckStr('ParameterException', Text, '40000 as int16');
  Text := '';
  try
    ModbusPdu.IntToRegisters(1, mdFloat32);
  except
    on E: EPyTypeError do
      Text := E.Message;
  end;
  TestKit.CheckStr('Illegal data_type FLOAT32', Text, 'int as float');
  Text := '';
  try
    ModbusPdu.FloatToRegisters(1e39);
  except
    on E: EPyOverflowError do
      Text := E.Message;
  end;
  TestKit.CheckStr('float too large to pack with f format', Text,
    '1e39 as float32');

  Device := TSimDevice.Create(1);
  Device.HoldingRegisters.AddRegisters(10, [1, 2, 3]);
  Text := '';
  try
    Device.HoldingRegisters.AddRegisters(12, [1]);
  except
    on E: EPyTypeError do
      Text := Text + E.Message + '|';
  end;
  try
    Device.HoldingRegisters.AddRegisters(9, [1, 2]);
  except
    on E: EPyTypeError do
      Text := Text + E.Message + '|';
  end;
  try
    Device.HoldingRegisters.AddRegisters(65535, [1, 2]);
  except
    on E: EPyTypeError do
      Text := Text + E.Message + '|';
  end;
  try
    Device.Coils.AddRegisters(0, [1]);
  except
    on E: EPyTypeError do
      Text := Text + E.Message + '|';
  end;
  try
    Device.HoldingRegisters.AddBits(100, [True]);
  except
    on E: EPyTypeError do
      Text := Text + E.Message + '|';
  end;
  Device.HoldingRegisters.AddRegisters(9, [1]);
  Device.HoldingRegisters.AddRegisters(13, [1]);
  Device.Free;
  TestKit.CheckStr('SimData address 12 is overlapping!|SimData address 10 '
    + 'is overlapping!|address= + count= outside address range|coils takes '
    + 'only bits|SimData address=100 values= must be a multiple of 16|',
    Text, 'mistakes in a device');
end;

{ ---- the client with prepared answers ---- }

procedure TestClient;
var
  Client: TFakeClient;
  Text: string;
  I: Integer;
  Info: TModbusDeviceInfo;
begin
  Client := TFakeClient.Create(ftRtu, 0.05);
  Client.Answers := nil;
  SetLength(Client.Answers, 3);
  { garbage, a frame of another device, and the answer in two pieces }
  Client.Answers[0] := #1#3#2#0#7 + '??';
  Client.Answers[1] := #2#3#2#0;
  Client.Answers[2] := #7#$BD#$86;
  TestKit.CheckStr('7', Join(Client.ReadHoldingRegisters(5, 1, 2)),
    'the answer in pieces');
  { a refusal }
  SetLength(Client.Answers, 1);
  Client.Answers[0] := #1#$83#2#$C0#$F1;
  Text := '';
  try
    Client.ReadHoldingRegisters(5);
  except
    on E: EModbusReply do
      Text := SysUtils.Format('%d %d %d ', [E.DevId, E.FunctionCode,
        E.ExceptionCode]) + E.Message;
  end;
  TestKit.CheckStr('1 3 2 Modbus Error: [Exception Response] device 1 '
    + 'refuses function 3: ILLEGAL_ADDRESS (2)', Text, 'a refusal');
  { more tries, and then no connection }
  Client.Retries := 1;
  Client.SetMaxNoResponses(1);
  Client.Received := 0;
  Text := '';
  for I := 1 to 3 do
    try
      Client.ReadHoldingRegisters(5);
    except
      on E: EModbusIOError do
        Text := Text + System.Copy(E.Message, 30, 19) + '|';
    end;
  TestKit.CheckInt(6, Client.Received, 'two tries for each');
  TestKit.Check(not Client.Connected, 'closed after too many');
  TestKit.CheckStr('No response receive|No response receive|ERROR: No '
    + 'response |', Text, 'three times no answer');
  Client.Free;

  Client := TFakeClient.Create(ftSocket, 0.05);
  Client.Answer(#1#$2B#$0E#1#$83#$FF#2#2#0#2'ab'#1#0);
  Info := Client.ReadDeviceInformation;
  TestKit.CheckStr('ab', Info.Objects[0].Value, 'an object');
  TestKit.CheckInt(2, Length(Info.Objects), 'objects');
  TestKit.CheckInt(2, Info.NextObjectId, 'next');
  TestKit.CheckBool(True, Info.MoreFollows, 'more');
  { fewer registers than were asked for }
  Client.Close;
  Client.Answer(#1#3#2#0#7);
  Text := '';
  try
    Client.ReadHoldingRegisters(5, 2);
  except
    on E: EModbusIOError do
      Text := E.Message;
  end;
  TestKit.CheckStr('Modbus Error: [Input/Output] The response has 1 values '
    + 'and not 2', Text, 'too few');
  { with its own echo }
  Client.Close;
  Client.LocalEcho := True;
  Client.Answers := nil;
  SetLength(Client.Answers, 2);
  Client.Answers[0] := #0#1#0#0#0#6#1#6#0;
  Client.Answers[1] := #1#0#2 + #0#1#0#0#0#6#1#6#0#1#0#2;
  Client.WriteRegister(1, 2);
  TestKit.CheckInt(0, Length(Client.Answers), 'the echo is no answer');
  Client.Free;
end;

{ ---- over the loopback ---- }

{ the methods that a client has, against the devices of MakeDevices }
procedure Exercise(Client: TModbusClient; const What: string);
var
  Text: string;
  Counter: TModbusEventCounter;
  Report: TModbusDeviceIdReport;
  EventLog: TModbusEventLog;
  Records: TModbusFileRecords;
begin
  TestKit.CheckBool(True, Client.Connect, What + ' connects');
  TestKit.CheckStr('101', BitText(Client.ReadCoils(3, 3)), What + ' coils');
  Client.WriteCoil(4, True);
  Client.WriteCoils(6, [True, False, True]);
  TestKit.CheckStr('1111010', BitText(Client.ReadCoils(3, 7)),
    What + ' coils written');
  TestKit.CheckStr('11', BitText(Client.ReadDiscreteInputs(118, 2)),
    What + ' inputs');
  TestKit.CheckStr('43981 43981', Join(Client.ReadInputRegisters(3, 2)),
    What + ' input registers');
  TestKit.CheckNear(21.5, ModbusPdu.RegistersToFloat(
    Client.ReadHoldingRegisters(102, 2)), What + ' a float', 0);
  TestKit.CheckStr('Hello', ModbusPdu.RegistersToText(
    Client.ReadHoldingRegisters(120, 3)), What + ' a text');
  Client.WriteRegister(100, 500);
  Client.WriteRegisters(101, [$12, 7]);
  Client.MaskWriteRegister(101, $F2, $25);
  TestKit.CheckStr('500 23 7', Join(Client.ReadHoldingRegisters(100, 3)),
    What + ' registers written');
  TestKit.CheckStr('500 8 9', Join(Client.ReadWriteRegisters(100, 3, 101,
    [8, 9])), What + ' written and read');
  TestKit.CheckStr('0 1 2 3', Join(Client.ReadFifoQueue), What + ' queue');
  Records := Client.ReadFileRecord([ModbusPdu.FileRecordToRead(4, 1, 10)]);
  TestKit.CheckStr('SERVER DUMMY RECORD.', Records[0].Data,
    What + ' a file');
  TestKit.CheckInt(4, Records[0].FileNumber, What + ' number of the file');
  Client.WriteFileRecord([ModbusPdu.FileRecordToWrite(4, 1, 'ab')]);
  TestKit.CheckInt($EF, Client.ReadExceptionStatus,
    What + ' status');
  Report := Client.ReportDeviceId;
  TestKit.CheckStr('Acme-A1-2.7', Report.Identifier, What + ' identifier');
  TestKit.CheckBool(True, Report.Running, What + ' runs');
  TestKit.CheckStr(#1#2, Client.DiagQueryData(#1#2), What + ' query');
  TestKit.CheckInt($201, Client.DiagReadDiagnosticRegister,
    What + ' diagnostic register');
  TestKit.CheckInt(11, Client.DiagReadBusMessageCount, What + ' counter');
  Counter := Client.DiagGetCommEventCounter;
  TestKit.CheckInt(2, Counter.Count, What + ' events');
  EventLog := Client.DiagGetCommEventLog;
  TestKit.CheckStr('4990', Hex(EventLog.Events), What + ' event log');
  TestKit.CheckInt(55, Length(Client.DiagGetModbusPlus), What + ' plus');
  Client.DiagClearModbusPlus;
  Client.DiagRestartCommunication(True);
  Text := '';
  try
    Client.ReadHoldingRegisters(5000, 2);
  except
    on E: EModbusReply do
      Text := ModbusPdu.ExceptionCodeName(E.ExceptionCode);
  end;
  TestKit.CheckStr('ILLEGAL_ADDRESS', Text, What + ' refused');
  try
    Client.ReadHoldingRegisters(100, 2, 77);
  except
    on E: EModbusReply do
      Text := ModbusPdu.ExceptionCodeName(E.ExceptionCode);
  end;
  TestKit.CheckStr('GATEWAY_NO_RESPONSE', Text, What + ' missing device');
  { one that is not waited for; the next request goes past its answer }
  Client.WriteRegister(100, 1, 1, True);
  TestKit.CheckStr('1', Join(Client.ReadHoldingRegisters(100)),
    What + ' without an answer');
end;

procedure TestTcp(Kind: TModbusFramerType; const What: string);
var
  Data: TModbusSimStore;
  Server: TModbusTcpServer;
  Client: TModbusTcpClient;
  Watcher, Other: TWatcher;
begin
  Data := MakeDevices;
  Server := TModbusTcpServer.Create(Data, '127.0.0.1', 0, Kind);
  Watcher := TWatcher.Create;
  Other := TWatcher.Create;
  Server.OnPdu := @Watcher.OnPdu;
  Server.OnConnect := @Watcher.OnConnect;
  Server.OnPacket := @Watcher.OnPacket;
  Server.Start;
  Client := TModbusTcpClient.Create('127.0.0.1', Server.Port, Kind, 5);
  Client.OnPdu := @Other.OnPdu;
  Client.OnConnect := @Other.OnConnect;
  Client.OnPacket := @Other.OnPacket;
  Exercise(Client, What);
  { the application at the same store }
  Data.SetRegisters(1, 3, 100, [99]);
  TestKit.CheckStr('99', Join(Client.ReadHoldingRegisters(100)),
    What + ' set by the application');
  TestKit.CheckStr('111', BitText(Data.GetBits(1, 1, 3, 3)),
    What + ' seen by the application');
  Client.Close;
  TestKit.CheckBool(False, Client.Connected, What + ' closed');
  { a request connects again }
  TestKit.CheckStr('99', Join(Client.ReadHoldingRegisters(100)),
    What + ' connected again');
  TestKit.CheckInt(2, Other.Connects, What + ' connections');
  TestKit.CheckInt(1, Other.Disconnects, What + ' ends');
  Client.Free;
  Server.Free;
  TestKit.CheckInt(2, Watcher.Connects, What + ' connections of the server');
  TestKit.CheckInt(2, Watcher.Disconnects, What + ' ends of the server');
  TestKit.Check((Watcher.Pdus > 60) and (Watcher.Packets > 60)
    and (Other.Pdus > 60) and (Other.Packets > 60), What + ' events');
  Data.Free;
  Watcher.Free;
  Other.Free;
end;

procedure TestServerLimits;
var
  Data: TModbusSimStore;
  Server: TModbusTcpServer;
  Client, Second: TModbusTcpClient;
  Text: string;
  Port, I: Integer;
begin
  Data := MakeDevices;
  Server := TModbusTcpServer.Create(Data, '127.0.0.1', 0);
  Text := '';
  try
    Server.MaxConnections := 101;
  except
    on E: EModbusParameter do
      Text := E.Message;
  end;
  TestKit.CheckStr('Modbus Error: [Invalid Parameter] max_connections= must '
    + 'be between 0 and 100.', Text, 'too many connections');
  Server.MaxConnections := 1;
  Server.MaxSilence := 0.3;
  Server.Start;
  Port := Server.Port;
  Client := TModbusTcpClient.Create('127.0.0.1', Port);
  Second := TModbusTcpClient.Create('127.0.0.1', Port);
  Client.ReadCoils(3);
  Text := '';
  try
    Second.ReadCoils(3);
  except
    on E: EModbusConnection do
      Text := E.PyName;
  end;
  TestKit.CheckStr('ConnectionException', Text, 'one connection only');
  { the server closes the silent one, and the client connects again }
  for I := 1 to 20 do
    try
      SysUtils.Sleep(100);
      Second.ReadCoils(3);
      Text := 'let in';
      Break;
    except
      on EModbusConnection do;
    end;
  TestKit.CheckStr('let in', Text, 'silent connections end');
  Second.Close;
  SysUtils.Sleep(400);
  TestKit.CheckStr('1', BitText(Client.ReadCoils(3)),
    'connected again by itself');
  Server.Shutdown;
  Text := '';
  try
    Client.ReadCoils(3);
  except
    on E: EModbusConnection do
      Text := 'gone';
  end;
  TestKit.CheckStr('gone', Text, 'after the end of the server');
  { and the same object serves again }
  Server.Start;
  TestKit.CheckStr('1', BitText(Client.ReadCoils(3)), 'started again');
  Client.Free;
  Second.Free;
  Server.Free;
  Data.Free;
end;

procedure TestSilent;
var
  Listener: TPySocket;
  Client: TModbusTcpClient;
  Text: string;
  Started: Int64;
begin
  Listener := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
  Client := TModbusTcpClient.Create('127.0.0.1', Listener.GetSockName.Port,
    ftSocket, 0.1);
  Client.Retries := 2;
  Text := '';
  Started := SocketX.MonotonicNs;
  try
    Client.ReadCoils(3);
  except
    on E: EModbusIOError do
      Text := E.Message;
  end;
  TestKit.CheckStr('Modbus Error: [Input/Output] No response received after '
    + '2 retries, continue with next request', Text, 'no answer');
  TestKit.Check(SocketX.MonotonicNs - Started > 280000000, 'three tries');
  Client.Free;
  Listener.Free;
end;

procedure TestAccess;
var
  Device: TSimDevice;
  Data: TModbusSimStore;
  Server: TModbusTcpServer;
  Client: TModbusTcpClient;
  Watcher: TWatcher;
  Text: string;
begin
  Device := TSimDevice.Create(5);
  Device.HoldingRegisters.AddRegisters(90, [0], 20);
  Watcher := TWatcher.Create;
  Device.OnAccess := @Watcher.OnAccess;
  Data := TModbusSimStore.Create([Device]);
  Server := TModbusTcpServer.Create(Data, '127.0.0.1', 0);
  Server.Start;
  Client := TModbusTcpClient.Create('127.0.0.1', Server.Port);
  TestKit.CheckStr('4711 0', Join(Client.ReadHoldingRegisters(100, 2, 5)),
    'a value made when it is read');
  Client.WriteRegister(95, 8, 5);
  TestKit.CheckStr('9', Join(Client.ReadHoldingRegisters(95, 1, 5)),
    'a value changed when it is written');
  Text := '';
  try
    Client.ReadHoldingRegisters(101, 1, 5);
  except
    on E: EModbusReply do
      Text := ModbusPdu.ExceptionCodeName(E.ExceptionCode);
  end;
  TestKit.CheckStr('DEVICE_BUSY', Text, 'refused by the application');
  TestKit.CheckStr('5:3@100+2 5:6@95+1 5:6@95+1 5:3@95+1 5:3@101+1 ',
    Watcher.Accesses, 'the accesses');
  Client.Free;
  Server.Free;
  Data.Free;
  Watcher.Free;
end;

procedure TestUdp;
var
  Data: TModbusSimStore;
  Server: TModbusUdpServer;
  Client: TModbusUdpClient;
begin
  Data := MakeDevices;
  Server := TModbusUdpServer.Create(Data, '127.0.0.1', 0);
  Server.Start;
  Client := TModbusUdpClient.Create('127.0.0.1', Server.Port);
  Exercise(Client, 'udp');
  Client.Free;
  Server.Free;
  Data.Free;
end;

procedure WriteText(const Path, Text: string);
var
  T: Text;
begin
  AssignFile(T, Path);
  Rewrite(T);
  Write(T, Text);
  CloseFile(T);
end;

{ one of the certificates in ssl_certs.inc }
function PemOf(const Name: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(CERT_FILES) do
    if CERT_FILES[I].Name = Name then
      Result := CERT_FILES[I].Text;
end;

procedure TestTls;
var
  Data: TModbusSimStore;
  Server: TModbusTcpServer;
  Client: TModbusTlsClient;
  ForServer, ForClient: TSSLContext;
  Path: string;
begin
  Path := SysUtils.GetTempFileName('', 'modbus'
    + IntToStr(System.GetProcessID) + '_');
  WriteText(Path, PemOf('keycert3.pem'));
  ForServer := TSSLContext.Create(PROTOCOL_TLS_SERVER);
  ForServer.LoadCertChain(Path);
  WriteText(Path, PemOf('pycacert.pem'));
  ForClient := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
  ForClient.LoadVerifyLocations(Path);
  SysUtils.DeleteFile(Path);
  Data := MakeDevices;
  Server := TModbusTcpServer.Create(Data, '127.0.0.1', 0);
  Server.Context := ForServer;
  Server.Start;
  Client := TModbusTlsClient.Create('127.0.0.1', ForClient, Server.Port);
  TestKit.CheckBool(False, Client.Connect, 'the name does not fit');
  TestKit.Check(Client.LastError <> '', 'the reason');
  Client.ServerName := 'localhost';
  Exercise(Client, 'tls');
  Client.Free;
  Server.Free;
  Data.Free;
  ForClient.Free;
  ForServer.Free;
end;

{ the serial client asks a server that a TCP connection leads to, as with
  ser2net }
procedure TestSerial(Kind: TModbusFramerType; const What: string);
var
  Data: TModbusSimStore;
  Server: TModbusTcpServer;
  Client: TModbusSerialClient;
begin
  Data := MakeDevices;
  Server := TModbusTcpServer.Create(Data, '127.0.0.1', 0, Kind);
  Server.Start;
  Client := TModbusSerialClient.Create('socket://127.0.0.1:'
    + IntToStr(Server.Port), 115200, Kind);
  Exercise(Client, What);
  Client.Free;
  Server.Free;
  Data.Free;
end;

procedure TestSerialServer;
const
  { reads the register 100 of the device 1 }
  REQUEST = #1#3#0#100#0#1#$C5#$D5;
var
  Data: TModbusSimStore;
  Server: TModbusSerialServer;
  Wire: TWire;
  Text: string;
begin
  Data := MakeDevices;
  Wire := TWire.Create;
  Server := TModbusSerialServer.Create(Data, Wire.Url);
  Server.LocalEcho := True;
  Server.Start;
  Wire.Take;
  Wire.Line.SendAllStr(REQUEST);
  TestKit.CheckStr('01030200017984', Hex(Wire.Read(7)), 'serial server');
  { its echo, and the next request in pieces }
  Wire.Line.SendAllStr(#1#3#2#0#1#$79#$84);
  Wire.Line.SendAllStr(System.Copy(REQUEST, 1, 3));
  SysUtils.Sleep(50);
  Wire.Line.SendAllStr(System.Copy(REQUEST, 4, 5));
  TestKit.CheckStr('01030200017984', Hex(Wire.Read(7)),
    'serial server in pieces');
  Server.Free;
  Wire.Free;
  Data.Free;
  Text := '';
  try
    TModbusSerialClient.Create('loop://', 9600, ftSocket).Free;
  except
    on E: EPyTypeError do
      Text := E.Message;
  end;
  TestKit.CheckStr('Only RTU/ASCII allowed.', Text, 'the wrong framer');
end;

begin
  RunGoldens;
  TestValues;
  TestClient;
  TestTcp(ftSocket, 'tcp');
  TestTcp(ftRtu, 'rtu over tcp');
  TestTcp(ftAscii, 'ascii over tcp');
  TestServerLimits;
  TestSilent;
  TestAccess;
  TestUdp;
  TestTls;
  TestSerial(ftRtu, 'serial rtu');
  TestSerial(ftAscii, 'serial ascii');
  TestSerialServer;
  Halt(TestKit.TestFinish);
end.
