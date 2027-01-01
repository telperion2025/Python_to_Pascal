unit Modbus;

{ Modbus - talks to PLCs, meters, inverters and other devices of industry,
  as a client (master) or as a server (slave), over TCP, TLS, UDP and serial
  lines.

  Translated from the package pymodbus 3.17.0 for Python (BSD-3-Clause; see
  NOTICE.md and LICENSE-pymodbus.txt): client/, server/, simulator/ and the
  transaction manager. The unit ModbusPdu has the messages, the frames and
  the converters between registers and numbers.

    Client := TModbusTcpClient.Create('192.168.1.10');
    try
      Regs := Client.ReadHoldingRegisters(100, 2);
      WriteLn(ModbusPdu.RegistersToFloat(Regs):0:2);
      Client.WriteCoil(5, True);
    finally
      Client.Free;
    end;

    Client := TModbusSerialClient.Create('/dev/ttyUSB0', 9600);
    Regs := Client.ReadInputRegisters(0, 4, 17);      // of the device 17

    Device := TSimDevice.Create(1);
    Device.HoldingRegisters.AddFloats(100, [21.5]);
    Device.Coils.AddBits(0, [False], 16);
    Store := TModbusSimStore.Create([Device]);
    Server := TModbusTcpServer.Create(Store, '', 502);
    Server.ServeForever;

  A request gives the values themselves. If the device refuses it, that is
  an EModbusReply with the reason in ExceptionCode; no answer in time is an
  EModbusIOError and no connection an EModbusConnection. A client connects
  when it is needed, also again after the connection was lost.

  Adaptations:
  - The clients are the blocking ones of pymodbus. There are none for
    asyncio; use a thread. A client may be used by several threads, one
    request goes after the other.
  - A client gives the bits that were asked for, where pymodbus leaves the
    bits that fill the last byte.
  - What waits to be read from before a request is thrown away, so that a
    late answer is not taken for a new one.
  - OnPacket gets each piece of received data once.
  - The simulated devices are built with methods (AddInts, AddFloats...)
    in place of lists of SimData. A server names this library and not
    Pymodbus in its identification.
  - A server runs in threads. OnAccess of a device is called in them.

  Not here: the old datastore (ModbusServerContext and the data blocks,
  which pymodbus gives up as well), the simulator with its web page, and
  connecting again in the background. As in pymodbus, a server does not
  count messages for the diagnostic functions by itself and answers in
  listen-only mode too; the application can do so with Store.Control. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, SocketX, Ssl, Threading, SerialPort,
  ModbusPdu;

const
  { how long a client waits for an answer, in seconds }
  MODBUS_TIMEOUT = 3.0;
  { how often it asks again }
  MODBUS_RETRIES = 3;
  MODBUS_MAX_CONNECTIONS = 100;
  MODBUS_MAX_SILENCE = 3600.0;

type
  { the device refuses a request }
  EModbusReply = class(EModbusError)
  public
    { MB_ILLEGAL_ADDRESS etc. }
    ExceptionCode: Integer;
    { of the request }
    FunctionCode: Integer;
    DevId: Integer;
    constructor CreateReply(ADevId, AFunctionCode, ACode: Integer);
  end;

  { trace_packet: may change the bytes }
  TModbusPacketEvent = procedure(Sender: TObject; Sending: Boolean;
    var Data: RawByteString) of object;
  { trace_pdu }
  TModbusPduEvent = procedure(Sender: TObject; Sending: Boolean;
    Pdu: TModbusPdu) of object;
  { trace_connect }
  TModbusConnectEvent = procedure(Sender: TObject; Connected: Boolean)
    of object;

  { the answer to ReadDeviceInformation }
  TModbusDeviceInfo = record
    Objects: TModbusObjects;
    Conformity: Integer;
    { there are more, from the object NextObjectId on }
    MoreFollows: Boolean;
    NextObjectId: Integer;
  end;

  { the answer to ReportDeviceId }
  TModbusDeviceIdReport = record
    Identifier: RawByteString;
    Running: Boolean;
  end;

  { the answers to DiagGetCommEventCounter and DiagGetCommEventLog }
  TModbusEventCounter = record
    Ready: Boolean;
    Count: Integer;
  end;
  TModbusEventLog = record
    Ready: Boolean;
    EventCount, MessageCount: Integer;
    { a byte for each, the newest first }
    Events: RawByteString;
  end;

  { ModbusBaseSyncClient, ModbusClientMixin and the part of the
    TransactionManager for clients }
  TModbusClient = class
  private
    FFramer: TModbusFramer;
    FLock: TThrRLock;
    FNextTid: Integer;
    { -1 for Retries + 3 }
    FMaxNoResponses, FNoResponses: Integer;
    FTimeout: Double;
    FRetries: Integer;
    FLocalEcho: Boolean;
    FEcho: RawByteString;
    FLastError: string;
    FOnPacket: TModbusPacketEvent;
    FOnPdu: TModbusPduEvent;
    FOnConnect: TModbusConnectEvent;
    procedure SendPdu(Request: TModbusPdu);
    function NextPdu(var Buffer: RawByteString; Request: TModbusPdu):
      TModbusPdu;
    { nil if the time is over }
    function GetResponse(Request: TModbusPdu): TModbusPdu;
    { executes and frees Request; the answer is of the class of Request, or
      nil with NoResponse }
    function Ask(Request: TModbusPdu; NoResponse: Boolean = False):
      TModbusPdu;
    function AskBits(Request: TModbusReadCoils; Address, Count: Integer):
      TModbusBits;
    function AskRegisters(Request: TModbusReadHoldingRegisters;
      Address, Count: Integer): TModbusRegisters;
    function AskDiagnostic(SubCode: Integer; const Data: RawByteString;
      DevId: Integer; NoResponse: Boolean = False): RawByteString;
    function AskCounter(SubCode, DevId: Integer): Integer;
  protected
    { what a client for another way of transport has to write }
    procedure DoConnect; virtual; abstract;
    procedure DoClose; virtual; abstract;
    function GetConnected: Boolean; virtual; abstract;
    procedure DoSend(const Data: RawByteString); virtual; abstract;
    { waits for some bytes, up to Seconds; '' when the time is over.
      Raises EModbusConnection when the connection is gone. }
    function DoReceive(const Seconds: Double): RawByteString; virtual;
      abstract;
    { throws away what waits; closes a connection that has ended }
    procedure DoCleanInput; virtual;
    function IsSerial: Boolean; virtual;
    { str() }
    function Place: string; virtual; abstract;
    procedure Lost(const Reason: string);
  public
    constructor Create(AFramer: TModbusFramerType; const ATimeout: Double);
    destructor Destroy; override;
    { False if there is no connection, with the reason in LastError. The
      methods below do this themselves. }
    function Connect: Boolean;
    procedure Close;
    { Sends any message and gives the answer, which may be a
      TModbusException; nil with NoResponse. The caller frees both. }
    function Execute(Request: TModbusPdu; NoResponse: Boolean = False):
      TModbusPdu;
    { After so many requests in a row without an answer the client closes
      the connection; Retries + 3 as long as this is not called. }
    procedure SetMaxNoResponses(MaxCount: Integer);
    function ToString: string; override;

    { ---- bits and registers ---- }
    { up to 2000 bits, function 1 }
    function ReadCoils(Address: Integer; Count: Integer = 1;
      DevId: Integer = 1): TModbusBits;
    { function 2 }
    function ReadDiscreteInputs(Address: Integer; Count: Integer = 1;
      DevId: Integer = 1): TModbusBits;
    { up to 125 registers, function 3 }
    function ReadHoldingRegisters(Address: Integer; Count: Integer = 1;
      DevId: Integer = 1): TModbusRegisters;
    { function 4 }
    function ReadInputRegisters(Address: Integer; Count: Integer = 1;
      DevId: Integer = 1): TModbusRegisters;
    { Function 5. With NoResponse this does not wait for the device to say
      that it is done, as for a broadcast to the device 0. }
    procedure WriteCoil(Address: Integer; Value: Boolean;
      DevId: Integer = 1; NoResponse: Boolean = False);
    { up to 1968 bits, function 15 }
    procedure WriteCoils(Address: Integer; const Values: array of Boolean;
      DevId: Integer = 1; NoResponse: Boolean = False);
    { function 6 }
    procedure WriteRegister(Address: Integer; Value: Word;
      DevId: Integer = 1; NoResponse: Boolean = False);
    { up to 123 registers, function 16 }
    procedure WriteRegisters(Address: Integer; const Values: array of Word;
      DevId: Integer = 1; NoResponse: Boolean = False);
    { function 22: the register becomes
      (old and AndMask) or (OrMask and not AndMask) }
    procedure MaskWriteRegister(Address: Integer; AndMask, OrMask: Word;
      DevId: Integer = 1; NoResponse: Boolean = False);
    { function 23: writes first, then reads }
    function ReadWriteRegisters(ReadAddress, ReadCount,
      WriteAddress: Integer; const Values: array of Word;
      DevId: Integer = 1): TModbusRegisters;
    { function 24 }
    function ReadFifoQueue(Address: Integer = 0; DevId: Integer = 1):
      TModbusRegisters;

    { ---- files, functions 20 and 21 ---- }
    { Records come from ModbusPdu.FileRecordToRead; the answers have the
      numbers of the file and the record, which the device does not send }
    function ReadFileRecord(const Records: array of TModbusFileRecord;
      DevId: Integer = 1): TModbusFileRecords;
    { ModbusPdu.FileRecordToWrite }
    procedure WriteFileRecord(const Records: array of TModbusFileRecord;
      DevId: Integer = 1; NoResponse: Boolean = False);

    { ---- about the device ---- }
    { function 7 }
    function ReadExceptionStatus(DevId: Integer = 1): Byte;
    { function 17 }
    function ReportDeviceId(DevId: Integer = 1): TModbusDeviceIdReport;
    { function 43/14; ReadCode is one of MB_INFO_... }
    function ReadDeviceInformation(ReadCode: Integer = MB_INFO_BASIC;
      ObjectId: Integer = 0; DevId: Integer = 1): TModbusDeviceInfo;

    { ---- diagnostics, functions 8, 11 and 12 ---- }
    function DiagQueryData(const Data: RawByteString; DevId: Integer = 1):
      RawByteString;
    { clears the event log with it }
    procedure DiagRestartCommunication(ClearLog: Boolean;
      DevId: Integer = 1; NoResponse: Boolean = False);
    function DiagReadDiagnosticRegister(DevId: Integer = 1): Integer;
    { the framer of this client does not follow }
    procedure DiagChangeAsciiDelimiter(Delimiter: Char = #10;
      DevId: Integer = 1);
    { a device does not answer to this }
    procedure DiagForceListenOnly(DevId: Integer = 1;
      NoResponse: Boolean = True);
    procedure DiagClearCounters(DevId: Integer = 1);
    function DiagReadBusMessageCount(DevId: Integer = 1): Integer;
    function DiagReadBusCommErrorCount(DevId: Integer = 1): Integer;
    function DiagReadBusExceptionErrorCount(DevId: Integer = 1): Integer;
    function DiagReadDeviceMessageCount(DevId: Integer = 1): Integer;
    function DiagReadDeviceNoResponseCount(DevId: Integer = 1): Integer;
    function DiagReadDeviceNakCount(DevId: Integer = 1): Integer;
    function DiagReadDeviceBusyCount(DevId: Integer = 1): Integer;
    function DiagReadBusCharOverrunCount(DevId: Integer = 1): Integer;
    function DiagReadIopOverrunCount(DevId: Integer = 1): Integer;
    procedure DiagClearOverrunCounter(DevId: Integer = 1);
    { the statistics of Modbus Plus, as words }
    function DiagGetModbusPlus(DevId: Integer = 1): TModbusRegisters;
    procedure DiagClearModbusPlus(DevId: Integer = 1);
    function DiagGetCommEventCounter(DevId: Integer = 1):
      TModbusEventCounter;
    function DiagGetCommEventLog(DevId: Integer = 1): TModbusEventLog;

    property Connected: Boolean read GetConnected;
    { why Connect gave False }
    property LastError: string read FLastError;
    { for connecting and for each try to get an answer, in seconds }
    property Timeout: Double read FTimeout write FTimeout;
    property Retries: Integer read FRetries write FRetries;
    { this side hears what it sends, as with some adapters for RS-485 }
    property LocalEcho: Boolean read FLocalEcho write FLocalEcho;
    property OnPacket: TModbusPacketEvent read FOnPacket write FOnPacket;
    property OnPdu: TModbusPduEvent read FOnPdu write FOnPdu;
    property OnConnect: TModbusConnectEvent read FOnConnect
      write FOnConnect;
  end;

  { ModbusTcpClient. A gateway may want frames of RTU over TCP. }
  TModbusTcpClient = class(TModbusClient)
  private
    FHost: string;
    FPort: Integer;
    FSource: TSockAddress;
    FSocket: TPySocket;
    function ReceiveNow(const Seconds: Double; out Ended: Boolean):
      RawByteString;
  protected
    procedure DoConnect; override;
    procedure DoClose; override;
    function GetConnected: Boolean; override;
    procedure DoSend(const Data: RawByteString); override;
    function DoReceive(const Seconds: Double): RawByteString; override;
    procedure DoCleanInput; override;
    function Place: string; override;
    function OpenSocket: TPySocket; virtual;
  public
    constructor Create(const AHost: string; APort: Integer = 502;
      AFramer: TModbusFramerType = ftSocket;
      const ATimeout: Double = MODBUS_TIMEOUT);
    destructor Destroy; override;
    { the address of this side, with SocketX.InetAddr }
    property Source: TSockAddress read FSource write FSource;
    property Host: string read FHost;
    property Port: Integer read FPort;
  end;

  { ModbusTlsClient }
  TModbusTlsClient = class(TModbusTcpClient)
  private
    FContext: TSSLContext;
    FServerName: string;
  protected
    function OpenSocket: TPySocket; override;
  public
    { The context stays with the caller, such as
      Ssl.CreateDefaultContext }
    constructor Create(const AHost: string; AContext: TSSLContext;
      APort: Integer = 802; AFramer: TModbusFramerType = ftSocket;
      const ATimeout: Double = MODBUS_TIMEOUT);
    { the name in the certificate; the host if it is not set }
    property ServerName: string read FServerName write FServerName;
  end;

  { ModbusUdpClient }
  TModbusUdpClient = class(TModbusClient)
  private
    FHost: string;
    FPort: Integer;
    FSource: TSockAddress;
    FSocket: TPySocket;
  protected
    procedure DoConnect; override;
    procedure DoClose; override;
    function GetConnected: Boolean; override;
    procedure DoSend(const Data: RawByteString); override;
    function DoReceive(const Seconds: Double): RawByteString; override;
    procedure DoCleanInput; override;
    function Place: string; override;
  public
    constructor Create(const AHost: string; APort: Integer = 502;
      AFramer: TModbusFramerType = ftSocket;
      const ATimeout: Double = MODBUS_TIMEOUT);
    destructor Destroy; override;
    property Source: TSockAddress read FSource write FSource;
  end;

  { ModbusSerialClient, for RS-485 and RS-232 }
  TModbusSerialClient = class(TModbusClient)
  private
    FPort: string;
    FBaud, FByteSize: Integer;
    FParity: TSerialParity;
    FStopBits: TSerialStopBits;
    FSerial: TSerialBase;
    procedure Guard(E: Exception);
  protected
    procedure DoConnect; override;
    procedure DoClose; override;
    function GetConnected: Boolean; override;
    procedure DoSend(const Data: RawByteString); override;
    function DoReceive(const Seconds: Double): RawByteString; override;
    function IsSerial: Boolean; override;
    function Place: string; override;
  public
    { APort is a name such as '/dev/ttyUSB0' or 'COM3', or a URL of the
      unit SerialPort. AFramer is ftRtu or ftAscii. }
    constructor Create(const APort: string; ABaud: Integer = 19200;
      AFramer: TModbusFramerType = ftRtu;
      const ATimeout: Double = MODBUS_TIMEOUT);
    destructor Destroy; override;
    { to be set before Connect }
    property ByteSize: Integer read FByteSize write FByteSize;
    property Parity: TSerialParity read FParity write FParity;
    property StopBits: TSerialStopBits read FStopBits write FStopBits;
  end;

  { ---- simulated devices ---- }

  TSimEntry = record
    Address: Integer;
    DataType: TModbusDataType;
    ReadOnly: Boolean;
    { one of these two }
    Registers: TModbusRegisters;
    Bits: TModbusBits;
  end;

  TSimBlockKind = (skShared, skBits, skRegisters);

  { A list of SimData. Count repeats all of the values. Addresses that no
    call has set are invalid, a request for them is an ILLEGAL_ADDRESS.
    A block takes no more values once its device is in a store. }
  TSimBlock = class
  private
    FKind: TSimBlockKind;
    FName: string;
    FEntries: array of TSimEntry;
    FBuilt: Boolean;
    { the values from FStart on; in FFlags 1 is invalid, 2 read only }
    FStart: Integer;
    FRegisters: TModbusRegisters;
    FFlags: array of Byte;
    procedure Add(Address: Integer; DataType: TModbusDataType;
      const Registers: TModbusRegisters; const Bits: TModbusBits;
      Count: Integer; ReadOnly: Boolean);
    procedure Build;
  public
    constructor Create(AKind: TSimBlockKind; const AName: string);
    procedure AddRegisters(Address: Integer; const Values: array of Word;
      Count: Integer = 1; ReadOnly: Boolean = False);
    { DataType from mdInt16 to mdUInt64 }
    procedure AddInts(Address: Integer; const Values: array of Int64;
      DataType: TModbusDataType; Count: Integer = 1;
      ReadOnly: Boolean = False);
    procedure AddFloats(Address: Integer; const Values: array of Double;
      DataType: TModbusDataType = mdFloat32; Count: Integer = 1;
      ReadOnly: Boolean = False);
    procedure AddText(Address: Integer; const Value: RawByteString;
      Count: Integer = 1; ReadOnly: Boolean = False);
    { In a block of bits each has an address, and ReadOnly has no effect.
      Elsewhere 16 bits make a register, the first is the lowest one. }
    procedure AddBits(Address: Integer; const Values: array of Boolean;
      Count: Integer = 1; ReadOnly: Boolean = False);
    procedure AddBitRegisters(Address: Integer; const Values: array of Word;
      Count: Integer = 1; ReadOnly: Boolean = False);
    procedure AddInvalid(Address: Integer; Count: Integer = 1);
  end;

  { what the event OnAccess is told }
  TSimAccess = class
  public
    FunctionCode: Integer;
    { of the request; Count are registers, also for bits }
    Address, Count: Integer;
    { All registers of the block, the first is that of StartAddress. A
      value put here goes into the device. }
    StartAddress: Integer;
    Registers: TModbusRegisters;
    IsWrite: Boolean;
    { the new values, which may be changed }
    NewRegisters: TModbusRegisters;
    NewBits: TModbusBits;
    { to be set to refuse the request, such as MB_DEVICE_BUSY }
    ErrorCode: Integer;
  end;

  TSimDevice = class;
  TSimAccessEvent = procedure(Device: TSimDevice; Access: TSimAccess)
    of object;

  { SimDevice and SimRuntime }
  TSimDevice = class
  private
    FId: Integer;
    FShared: Boolean;
    FBitAddressing: Boolean;
    FCoils, FDiscreteInputs, FHoldingRegisters, FInputRegisters: TSimBlock;
    FControl: TModbusControl;
    FOnAccess: TSimAccessEvent;
    function BlockOf(FuncCode: Integer): TSimBlock;
    function Check(Block: TSimBlock; Access: TSimAccess; Offset: Integer):
      Integer;
    { reads, or writes the new values of Access and reads them }
    function DoBits(Access: TSimAccess; BitCount: Integer;
      out Values: TModbusBits): Integer;
    function DoRegisters(Access: TSimAccess; out Values: TModbusRegisters):
      Integer;
    procedure Build;
  public
    { four blocks; AId 0 is for all devices that are not there }
    constructor Create(AId: Integer = 1);
    { One block for all functions: the four properties are the same. With
      UseBitAddressing the bit B of the register R is the coil 16 * R + B,
      else a coil is the lowest bit of the register at its address. }
    constructor CreateShared(AId: Integer = 1;
      UseBitAddressing: Boolean = False);
    destructor Destroy; override;
    property Id: Integer read FId;
    property Coils: TSimBlock read FCoils;
    property DiscreteInputs: TSimBlock read FDiscreteInputs;
    property HoldingRegisters: TSimBlock read FHoldingRegisters;
    property InputRegisters: TSimBlock read FInputRegisters;
    { the identification, counters and so on }
    property Control: TModbusControl read FControl;
    { called before each access of a client and of the application }
    property OnAccess: TSimAccessEvent read FOnAccess write FOnAccess;
  end;

  { SimCore: the devices of a server, with ways for the application to get
    at their values. It owns the devices. }
  TModbusSimStore = class(TModbusStore)
  private
    FDevices: array of TSimDevice;
    FLock: TThrRLock;
    procedure Refused(Code: Integer; const What: string);
  public
    constructor Create(const Devices: array of TSimDevice);
    destructor Destroy; override;
    function Device(DevId: Integer): TSimDevice;
    function ReadBits(DevId, FuncCode, Address, Count: Integer;
      out Values: TModbusBits): Integer; override;
    function ReadRegisters(DevId, FuncCode, Address, Count: Integer;
      out Values: TModbusRegisters): Integer; override;
    function WriteBits(DevId, FuncCode, Address: Integer;
      const Values: TModbusBits): Integer; override;
    function WriteRegisters(DevId, FuncCode, Address: Integer;
      const Values: TModbusRegisters): Integer; override;
    function Control(DevId: Integer): TModbusControl; override;
    function DeviceIds: TIntArray; override;
    procedure Enter; override;
    procedure Leave; override;
    { async_getValues and async_setValues, while a server runs or not.
      FuncCode is that of reading: 1 coils, 2 discrete inputs, 3 holding
      registers, 4 input registers. Raise EPyValueError for an address
      that is not there. }
    function GetBits(DevId, FuncCode, Address: Integer; Count: Integer = 1):
      TModbusBits;
    procedure SetBits(DevId, FuncCode, Address: Integer;
      const Values: array of Boolean);
    function GetRegisters(DevId, FuncCode, Address: Integer;
      Count: Integer = 1): TModbusRegisters;
    procedure SetRegisters(DevId, FuncCode, Address: Integer;
      const Values: array of Word);
  end;

  { ---- servers ---- }

  TModbusServer = class;

  { ServerRequestHandler without a connection: gives the bytes to send for
    the bytes that came }
  TModbusResponder = class
  private
    FServer: TModbusServer;
    FStore: TModbusStore;
    FFramer: TModbusFramer;
    FBuffer: RawByteString;
    function GetControl(DevId: Integer): TModbusControl;
    { frees Pdu; nil for no answer }
    function Handle(Pdu: TModbusPdu): TModbusPdu;
    function PduFrame(Pdu: TModbusPdu): RawByteString;
  public
    { AServer gives the options and the events, and may be nil }
    constructor Create(AStore: TModbusStore; AFramer: TModbusFramerType;
      AServer: TModbusServer = nil);
    destructor Destroy; override;
    { Datagram: what is not used does not wait for more }
    function Feed(const Data: RawByteString; Datagram: Boolean = False):
      RawByteString;
  end;

  { ModbusBaseServer }
  TModbusServer = class
  private
    FStore: TModbusStore;
    FFramerType: TModbusFramerType;
    FIgnoreMissingDevices, FBroadcastEnable: Boolean;
    FStop: Boolean;
    FOpen: Boolean;
    FThread: TThrThread;
    FOnPacket: TModbusPacketEvent;
    FOnPdu: TModbusPduEvent;
    FOnConnect: TModbusConnectEvent;
    procedure OpenOnce;
    procedure RunAndClose;
    procedure Trace(Sending: Boolean; var Data: RawByteString);
    procedure TraceConnect(Connected: Boolean);
  protected
    procedure DoOpen; virtual; abstract;
    { works until Stopping }
    procedure DoRun; virtual; abstract;
    procedure DoClose; virtual; abstract;
    property Stopping: Boolean read FStop;
  public
    constructor Create(AStore: TModbusStore; AFramer: TModbusFramerType);
    destructor Destroy; override;
    { serve_forever(background=True): returns when clients can connect }
    procedure Start;
    { serves in this thread until another one calls Shutdown }
    procedure ServeForever;
    procedure Shutdown;
    property Store: TModbusStore read FStore;
    { do not answer for a device that is not there, instead of
      GATEWAY_NO_RESPONSE }
    property IgnoreMissingDevices: Boolean read FIgnoreMissingDevices
      write FIgnoreMissingDevices;
    { a request to the device 0 goes to all devices and gets no answer }
    property BroadcastEnable: Boolean read FBroadcastEnable
      write FBroadcastEnable;
    { these come in the threads of the server }
    property OnPacket: TModbusPacketEvent read FOnPacket write FOnPacket;
    property OnPdu: TModbusPduEvent read FOnPdu write FOnPdu;
    property OnConnect: TModbusConnectEvent read FOnConnect
      write FOnConnect;
  end;

  { a client of a TCP server }
  TModbusConnection = class
  private
    FServer: TModbusServer;
    FContext: TSSLContext;
    FMaxSilence: Double;
    FSocket: TPySocket;
    FThread: TThrThread;
    FDone: Boolean;
    procedure Run;
    procedure Serve;
  public
    constructor Create(AServer: TModbusServer; ASocket: TPySocket;
      AContext: TSSLContext; const AMaxSilence: Double);
    destructor Destroy; override;
  end;

  { ModbusTcpServer, and ModbusTlsServer with a Context }
  TModbusTcpServer = class(TModbusServer)
  private
    FHost: string;
    FPort: Integer;
    FContext: TSSLContext;
    FMaxConnections: Integer;
    FMaxSilence: Double;
    FListener: TPySocket;
    FConnections: array of TModbusConnection;
    procedure SetMaxConnections(Value: Integer);
    procedure SetMaxSilence(const Value: Double);
    procedure Reap(All: Boolean);
  protected
    procedure DoOpen; override;
    procedure DoRun; override;
    procedure DoClose; override;
  public
    { AHost '' is for all addresses of this computer. APort 0 takes a free
      port, which Port tells after Start. The store stays with the
      caller, who frees it after the server. }
    constructor Create(AStore: TModbusStore; const AHost: string = '';
      APort: Integer = 502; AFramer: TModbusFramerType = ftSocket);
    property Port: Integer read FPort;
    { for TLS: a context for servers with a certificate; it stays with the
      caller }
    property Context: TSSLContext read FContext write FContext;
    { 1 to 100 }
    property MaxConnections: Integer read FMaxConnections
      write SetMaxConnections;
    { closes a connection that says nothing for so many seconds, up to
      3600; 0 for never }
    property MaxSilence: Double read FMaxSilence write SetMaxSilence;
  end;

  { ModbusUdpServer }
  TModbusUdpServer = class(TModbusServer)
  private
    FHost: string;
    FPort: Integer;
    FSocket: TPySocket;
  protected
    procedure DoOpen; override;
    procedure DoRun; override;
    procedure DoClose; override;
  public
    constructor Create(AStore: TModbusStore; const AHost: string = '';
      APort: Integer = 502; AFramer: TModbusFramerType = ftSocket);
    property Port: Integer read FPort;
  end;

  { ModbusSerialServer }
  TModbusSerialServer = class(TModbusServer)
  private
    FPort: string;
    FBaud, FByteSize: Integer;
    FParity: TSerialParity;
    FStopBits: TSerialStopBits;
    FLocalEcho: Boolean;
    FSerial: TSerialBase;
    procedure Serve;
  protected
    procedure DoOpen; override;
    procedure DoRun; override;
    procedure DoClose; override;
  public
    constructor Create(AStore: TModbusStore; const APort: string;
      ABaud: Integer = 19200; AFramer: TModbusFramerType = ftRtu);
    property ByteSize: Integer read FByteSize write FByteSize;
    property Parity: TSerialParity read FParity write FParity;
    property StopBits: TSerialStopBits read FStopBits write FStopBits;
    property LocalEcho: Boolean read FLocalEcho write FLocalEcho;
  end;

implementation

uses
  Math, Logging;

const
  { how often a thread looks whether it has to end, in seconds }
  TICK = 0.2;

var
  Log: TLogLogger;

{ Data without the echo of what this side has sent }
procedure SkipEcho(var Echo, Data: RawByteString);
begin
  if Echo = '' then
    Exit;
  if System.Copy(Data, 1, Length(Echo)) = Echo then
  begin
    System.Delete(Data, 1, Length(Echo));
    Echo := '';
  end
  else if System.Copy(Echo, 1, Length(Data)) = Data then
  begin
    System.Delete(Echo, 1, Length(Data));
    Data := '';
  end
  else
    Echo := '';
end;

{ a socket for reading and writing with its own limit of time }
procedure SetLimit(Sock: TPySocket; const Seconds: Double);
begin
  Sock.SetTimeout(Max(0, Seconds));
end;

{ ---- EModbusReply ---- }

constructor EModbusReply.CreateReply(ADevId, AFunctionCode,
  ACode: Integer);
begin
  inherited CreateKind('Exception Response', SysUtils.Format(
    'device %d refuses function %d: %s (%d)', [ADevId, AFunctionCode,
    ModbusPdu.ExceptionCodeName(ACode), ACode]));
  DevId := ADevId;
  FunctionCode := AFunctionCode;
  ExceptionCode := ACode;
end;

{ ---- TModbusClient ---- }

constructor TModbusClient.Create(AFramer: TModbusFramerType;
  const ATimeout: Double);
begin
  inherited Create;
  FFramer := ModbusPdu.MakeFramer(AFramer, False);
  FLock := TThrRLock.Create;
  FTimeout := ATimeout;
  FRetries := MODBUS_RETRIES;
  FMaxNoResponses := -1;
end;

destructor TModbusClient.Destroy;
begin
  FFramer.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TModbusClient.DoCleanInput;
begin
end;

function TModbusClient.IsSerial: Boolean;
begin
  Result := False;
end;

function TModbusClient.ToString: string;
begin
  Result := ClassName + ' ' + Place;
end;

function TModbusClient.Connect: Boolean;
begin
  FLock.Acquire;
  try
    if Connected then
      Exit(True);
    FLastError := '';
    try
      DoConnect;
    except
      on E: EPyOSError do
        FLastError := E.Message;
      { a serial port with settings that it does not have }
      on E: EPyValueError do
        FLastError := E.Message;
    end;
    Result := Connected;
    if not Result then
    begin
      Log.Error('Connection to %s failed: %s', [Place, FLastError]);
      Exit;
    end;
    FNextTid := 0;
    FEcho := '';
    FNoResponses := 0;
    if Assigned(FOnConnect) then
      FOnConnect(Self, True);
  finally
    FLock.Release;
  end;
end;

procedure TModbusClient.Close;
begin
  FLock.Acquire;
  try
    if not Connected then
      Exit;
    DoClose;
    if Assigned(FOnConnect) then
      FOnConnect(Self, False);
  finally
    FLock.Release;
  end;
end;

procedure TModbusClient.Lost(const Reason: string);
begin
  Log.Debug('Connection lost %s due to %s', [Place, Reason]);
  Close;
  raise EModbusConnection.Create(ToString + ': ' + Reason);
end;

procedure TModbusClient.SetMaxNoResponses(MaxCount: Integer);
begin
  FMaxNoResponses := MaxCount;
end;

procedure TModbusClient.SendPdu(Request: TModbusPdu);
var
  Packet: RawByteString;
begin
  if Assigned(FOnPdu) then
    FOnPdu(Self, True, Request);
  Packet := FFramer.BuildFrame(Request);
  if FLocalEcho then
    FEcho := Packet;
  if Assigned(FOnPacket) then
    FOnPacket(Self, True, Packet);
  DoSend(Packet);
end;

function TModbusClient.NextPdu(var Buffer: RawByteString;
  Request: TModbusPdu): TModbusPdu;
var
  Used: Integer;
begin
  Result := nil;
  while Buffer <> '' do
  begin
    Used := FFramer.HandleFrame(Buffer, Request.DevId,
      Request.TransactionId, Result);
    System.Delete(Buffer, 1, Used);
    if Result = nil then
      Exit;
    if Assigned(FOnPdu) then
      FOnPdu(Self, False, Result);
    if Result.FunctionCode and $7F = Request.FunctionCode then
      Exit;
    Log.Error('ERROR: request ask for fc=%d but got fc=%d, Skipping.',
      [Request.FunctionCode, Result.FunctionCode]);
    FreeAndNil(Result);
  end;
end;

function TModbusClient.GetResponse(Request: TModbusPdu): TModbusPdu;
var
  Buffer, Data: RawByteString;
  Deadline: Int64;
  Left: Double;
begin
  Result := nil;
  Buffer := '';
  Deadline := SocketX.MonotonicNs + Round(FTimeout * Double(1e9));
  repeat
    Left := (Deadline - SocketX.MonotonicNs) * Double(1e-9);
    if Left <= 0 then
      Exit(nil);
    Data := DoReceive(Left);
    if Data = '' then
      Exit(nil);
    if Assigned(FOnPacket) then
      FOnPacket(Self, False, Data);
    SkipEcho(FEcho, Data);
    if Data = '' then
      Continue;
    Buffer := Buffer + Data;
    Result := NextPdu(Buffer, Request);
  until Result <> nil;
end;

function TModbusClient.Execute(Request: TModbusPdu; NoResponse: Boolean):
  TModbusPdu;
var
  Tries: Integer;
  Text: string;
begin
  Result := nil;
  FLock.Acquire;
  try
    if Connected then
      DoCleanInput;
    if not Connect then
      raise EModbusConnection.Create('Failed to connect[' + ToString + ']: '
        + FLastError);
    FNextTid := FFramer.NextTransactionId(FNextTid);
    Request.TransactionId := FNextTid;
    for Tries := 0 to FRetries do
    begin
      SendPdu(Request);
      if NoResponse then
        Exit;
      Result := GetResponse(Request);
      if Result <> nil then
        Break;
    end;
    if Result = nil then
    begin
      if (FNoResponses > FMaxNoResponses)
        and ((FMaxNoResponses >= 0) or (FNoResponses > FRetries + 3)) then
      begin
        Text := 'ERROR: No response received of the last requests (default: '
          + 'retries+3), CLOSING CONNECTION.';
        if not IsSerial then
          Close;
      end
      else
      begin
        Inc(FNoResponses);
        Text := SysUtils.Format('No response received after %d retries, '
          + 'continue with next request', [FRetries]);
      end;
      Log.Error('%s', [Text]);
      raise EModbusIOError.Create(Text, Request.FunctionCode,
        Request.TransactionId, Request.DevId);
    end;
    FNoResponses := 0;
    if Result.TransactionId <> Request.TransactionId then
    begin
      Text := SysUtils.Format('ERROR: request uses transaction id=%d but '
        + 'received %d.', [Request.TransactionId, Result.TransactionId]);
      FreeAndNil(Result);
      raise EModbusIOError.Create(Text, Request.FunctionCode,
        Request.TransactionId, Request.DevId);
    end;
  finally
    FLock.Release;
  end;
end;

function TModbusClient.Ask(Request: TModbusPdu; NoResponse: Boolean):
  TModbusPdu;
var
  Error_: Exception;
begin
  Error_ := nil;
  try
    Result := Execute(Request, NoResponse);
    if Result = nil then
      Exit;
    if Result is TModbusException then
      Error_ := EModbusReply.CreateReply(Result.DevId, Request.FunctionCode,
        TModbusException(Result).ExceptionCode)
    else if not ((Result is TModbusPduClass(Request.ClassType))
      and ((not (Result is TModbusDiagnostic))
      or (TModbusDiagnostic(Result).SubCode
      = TModbusDiagnostic(Request).SubCode))) then
      Error_ := EModbusIOError.Create('The response is of another kind',
        Request.FunctionCode, Request.TransactionId, Request.DevId);
    if Error_ <> nil then
    begin
      FreeAndNil(Result);
      raise Error_;
    end;
  finally
    Request.Free;
  end;
end;

{ frees the answer }
procedure Done(Response: TModbusPdu);
begin
  Response.Free;
end;

procedure TooShort(Response: TModbusPdu; Got, Wanted: Integer);
var
  Error_: EModbusIOError;
begin
  if Got >= Wanted then
    Exit;
  Error_ := EModbusIOError.Create(SysUtils.Format(
    'The response has %d values and not %d', [Got, Wanted]),
    Response.FunctionCode, Response.TransactionId, Response.DevId);
  Response.Free;
  raise Error_;
end;

function TModbusClient.AskBits(Request: TModbusReadCoils;
  Address, Count: Integer): TModbusBits;
var
  Response: TModbusReadCoils;
begin
  Request.Address := Address;
  Request.Count := Count;
  Response := TModbusReadCoils(Ask(Request));
  TooShort(Response, Length(Response.Bits), Count);
  Result := System.Copy(Response.Bits, 0, Count);
  Done(Response);
end;

function TModbusClient.AskRegisters(Request: TModbusReadHoldingRegisters;
  Address, Count: Integer): TModbusRegisters;
var
  Response: TModbusReadHoldingRegisters;
begin
  Request.Address := Address;
  Request.Count := Count;
  Response := TModbusReadHoldingRegisters(Ask(Request));
  TooShort(Response, Length(Response.Registers), Count);
  Result := System.Copy(Response.Registers, 0, Count);
  Done(Response);
end;

function TModbusClient.ReadCoils(Address: Integer; Count: Integer;
  DevId: Integer): TModbusBits;
begin
  Result := AskBits(TModbusReadCoils.Create(True, DevId), Address, Count);
end;

function TModbusClient.ReadDiscreteInputs(Address: Integer; Count: Integer;
  DevId: Integer): TModbusBits;
begin
  Result := AskBits(TModbusReadDiscreteInputs.Create(True, DevId), Address,
    Count);
end;

function TModbusClient.ReadHoldingRegisters(Address: Integer;
  Count: Integer; DevId: Integer): TModbusRegisters;
begin
  Result := AskRegisters(TModbusReadHoldingRegisters.Create(True, DevId),
    Address, Count);
end;

function TModbusClient.ReadInputRegisters(Address: Integer; Count: Integer;
  DevId: Integer): TModbusRegisters;
begin
  Result := AskRegisters(TModbusReadInputRegisters.Create(True, DevId),
    Address, Count);
end;

procedure TModbusClient.WriteCoil(Address: Integer; Value: Boolean;
  DevId: Integer; NoResponse: Boolean);
var
  Request: TModbusWriteSingleCoil;
begin
  Request := TModbusWriteSingleCoil.Create(True, DevId);
  Request.Address := Address;
  Request.SetBits([Value]);
  Done(Ask(Request, NoResponse));
end;

procedure TModbusClient.WriteCoils(Address: Integer;
  const Values: array of Boolean; DevId: Integer; NoResponse: Boolean);
var
  Request: TModbusWriteMultipleCoils;
begin
  Request := TModbusWriteMultipleCoils.Create(True, DevId);
  Request.Address := Address;
  Request.SetBits(Values);
  Done(Ask(Request, NoResponse));
end;

procedure TModbusClient.WriteRegister(Address: Integer; Value: Word;
  DevId: Integer; NoResponse: Boolean);
var
  Request: TModbusWriteSingleRegister;
begin
  Request := TModbusWriteSingleRegister.Create(True, DevId);
  Request.Address := Address;
  Request.SetRegisters([Value]);
  Done(Ask(Request, NoResponse));
end;

procedure TModbusClient.WriteRegisters(Address: Integer;
  const Values: array of Word; DevId: Integer; NoResponse: Boolean);
var
  Request: TModbusWriteMultipleRegisters;
begin
  Request := TModbusWriteMultipleRegisters.Create(True, DevId);
  Request.Address := Address;
  Request.SetRegisters(Values);
  Done(Ask(Request, NoResponse));
end;

procedure TModbusClient.MaskWriteRegister(Address: Integer; AndMask,
  OrMask: Word; DevId: Integer; NoResponse: Boolean);
var
  Request: TModbusMaskWriteRegister;
begin
  Request := TModbusMaskWriteRegister.Create(True, DevId);
  Request.Address := Address;
  Request.AndMask := AndMask;
  Request.OrMask := OrMask;
  Done(Ask(Request, NoResponse));
end;

function TModbusClient.ReadWriteRegisters(ReadAddress, ReadCount,
  WriteAddress: Integer; const Values: array of Word; DevId: Integer):
  TModbusRegisters;
var
  Request: TModbusReadWriteRegisters;
begin
  Request := TModbusReadWriteRegisters.Create(True, DevId);
  Request.WriteAddress := WriteAddress;
  Request.SetRegisters(Values);
  Result := AskRegisters(Request, ReadAddress, ReadCount);
end;

function TModbusClient.ReadFifoQueue(Address: Integer; DevId: Integer):
  TModbusRegisters;
var
  Request: TModbusReadFifoQueue;
  Response: TModbusPdu;
begin
  Request := TModbusReadFifoQueue.Create(True, DevId);
  Request.Address := Address;
  Response := Ask(Request);
  Result := TModbusReadFifoQueue(Response).Values;
  Done(Response);
end;

function TModbusClient.ReadFileRecord(
  const Records: array of TModbusFileRecord; DevId: Integer):
  TModbusFileRecords;
var
  Request: TModbusReadFileRecord;
  Response: TModbusPdu;
  I: Integer;
begin
  Request := TModbusReadFileRecord.Create(True, DevId);
  SetLength(Request.Records, Length(Records));
  for I := 0 to High(Records) do
    Request.Records[I] := Records[I];
  Response := Ask(Request);
  Result := TModbusReadFileRecord(Response).Records;
  TooShort(Response, Length(Result), Length(Records));
  Done(Response);
  for I := 0 to High(Records) do
  begin
    Result[I].FileNumber := Records[I].FileNumber;
    Result[I].RecordNumber := Records[I].RecordNumber;
  end;
end;

procedure TModbusClient.WriteFileRecord(
  const Records: array of TModbusFileRecord; DevId: Integer;
  NoResponse: Boolean);
var
  Request: TModbusWriteFileRecord;
  I: Integer;
begin
  Request := TModbusWriteFileRecord.Create(True, DevId);
  SetLength(Request.Records, Length(Records));
  for I := 0 to High(Records) do
    Request.Records[I] := Records[I];
  Done(Ask(Request, NoResponse));
end;

function TModbusClient.ReadExceptionStatus(DevId: Integer): Byte;
var
  Response: TModbusPdu;
begin
  Response := Ask(TModbusReadExceptionStatus.Create(True, DevId));
  Result := TModbusReadExceptionStatus(Response).Status;
  Done(Response);
end;

function TModbusClient.ReportDeviceId(DevId: Integer):
  TModbusDeviceIdReport;
var
  Response: TModbusPdu;
begin
  Response := Ask(TModbusReportDeviceId.Create(True, DevId));
  Result.Identifier := TModbusReportDeviceId(Response).Identifier;
  Result.Running := TModbusReportDeviceId(Response).Running;
  Done(Response);
end;

function TModbusClient.ReadDeviceInformation(ReadCode, ObjectId,
  DevId: Integer): TModbusDeviceInfo;
var
  Request, Response: TModbusReadDeviceInformation;
begin
  Request := TModbusReadDeviceInformation.Create(True, DevId);
  Request.ReadCode := ReadCode;
  Request.ObjectId := ObjectId;
  Response := TModbusReadDeviceInformation(Ask(Request));
  Result.Objects := Response.Information;
  Result.Conformity := Response.Conformity;
  Result.MoreFollows := Response.MoreFollows;
  Result.NextObjectId := Response.NextObjectId;
  Done(Response);
end;

function TModbusClient.AskDiagnostic(SubCode: Integer;
  const Data: RawByteString; DevId: Integer; NoResponse: Boolean):
  RawByteString;
var
  Request: TModbusDiagnostic;
  Response: TModbusPdu;
begin
  Request := TModbusDiagnostic.Create(True, DevId);
  Request.SubCode := SubCode;
  Request.Data := Data;
  Response := Ask(Request, NoResponse);
  Result := '';
  if Response <> nil then
    Result := TModbusDiagnostic(Response).Data;
  Done(Response);
end;

function TModbusClient.AskCounter(SubCode, DevId: Integer): Integer;
var
  Data: RawByteString;
begin
  Data := AskDiagnostic(SubCode, #0#0, DevId);
  Result := Ord(Data[1]) shl 8 or Ord(Data[2]);
end;

function TModbusClient.DiagQueryData(const Data: RawByteString;
  DevId: Integer): RawByteString;
begin
  Result := AskDiagnostic(MB_DIAG_QUERY_DATA, Data, DevId);
end;

procedure TModbusClient.DiagRestartCommunication(ClearLog: Boolean;
  DevId: Integer; NoResponse: Boolean);
const
  TOGGLE: array[Boolean] of RawByteString = (#0#0, #$FF#0);
begin
  AskDiagnostic(MB_DIAG_RESTART_COMMUNICATION, TOGGLE[ClearLog], DevId,
    NoResponse);
end;

function TModbusClient.DiagReadDiagnosticRegister(DevId: Integer): Integer;
begin
  Result := AskCounter(MB_DIAG_REGISTER, DevId);
end;

procedure TModbusClient.DiagChangeAsciiDelimiter(Delimiter: Char;
  DevId: Integer);
begin
  AskDiagnostic(MB_DIAG_ASCII_DELIMITER, Delimiter + #0, DevId);
end;

procedure TModbusClient.DiagForceListenOnly(DevId: Integer;
  NoResponse: Boolean);
begin
  AskDiagnostic(MB_DIAG_LISTEN_ONLY, #0#0, DevId, NoResponse);
end;

procedure TModbusClient.DiagClearCounters(DevId: Integer);
begin
  AskDiagnostic(MB_DIAG_CLEAR_COUNTERS, #0#0, DevId);
end;

function TModbusClient.DiagReadBusMessageCount(DevId: Integer): Integer;
begin
  Result := AskCounter(MB_DIAG_BUS_MESSAGES, DevId);
end;

function TModbusClient.DiagReadBusCommErrorCount(DevId: Integer): Integer;
begin
  Result := AskCounter(MB_DIAG_BUS_ERRORS, DevId);
end;

function TModbusClient.DiagReadBusExceptionErrorCount(DevId: Integer):
  Integer;
begin
  Result := AskCounter(MB_DIAG_BUS_EXCEPTIONS, DevId);
end;

function TModbusClient.DiagReadDeviceMessageCount(DevId: Integer): Integer;
begin
  Result := AskCounter(MB_DIAG_DEVICE_MESSAGES, DevId);
end;

function TModbusClient.DiagReadDeviceNoResponseCount(DevId: Integer):
  Integer;
begin
  Result := AskCounter(MB_DIAG_DEVICE_NO_RESPONSE, DevId);
end;

function TModbusClient.DiagReadDeviceNakCount(DevId: Integer): Integer;
begin
  Result := AskCounter(MB_DIAG_DEVICE_NAK, DevId);
end;

function TModbusClient.DiagReadDeviceBusyCount(DevId: Integer): Integer;
begin
  Result := AskCounter(MB_DIAG_DEVICE_BUSY, DevId);
end;

function TModbusClient.DiagReadBusCharOverrunCount(DevId: Integer): Integer;
begin
  Result := AskCounter(MB_DIAG_CHARACTER_OVERRUNS, DevId);
end;

function TModbusClient.DiagReadIopOverrunCount(DevId: Integer): Integer;
begin
  Result := AskCounter(MB_DIAG_IOP_OVERRUNS, DevId);
end;

procedure TModbusClient.DiagClearOverrunCounter(DevId: Integer);
begin
  AskDiagnostic(MB_DIAG_CLEAR_OVERRUNS, #0#0, DevId);
end;

function TModbusClient.DiagGetModbusPlus(DevId: Integer): TModbusRegisters;
var
  Response: TModbusPdu;
begin
  Response := Ask(TModbusPlusStatistics.Create(True, DevId));
  Result := ModbusPdu.TextToRegisters(TModbusPlusStatistics(Response).Data);
  Done(Response);
end;

procedure TModbusClient.DiagClearModbusPlus(DevId: Integer);
var
  Request: TModbusPlusStatistics;
begin
  Request := TModbusPlusStatistics.Create(True, DevId);
  Request.Clear := True;
  Done(Ask(Request));
end;

function TModbusClient.DiagGetCommEventCounter(DevId: Integer):
  TModbusEventCounter;
var
  Response: TModbusPdu;
begin
  Response := Ask(TModbusCommEventCounter.Create(True, DevId));
  Result.Ready := TModbusCommEventCounter(Response).Ready;
  Result.Count := Response.Count;
  Done(Response);
end;

function TModbusClient.DiagGetCommEventLog(DevId: Integer):
  TModbusEventLog;
var
  Response: TModbusCommEventLog;
begin
  Response := TModbusCommEventLog(Ask(TModbusCommEventLog.Create(True,
    DevId)));
  Result.Ready := Response.Ready;
  Result.EventCount := Response.EventCount;
  Result.MessageCount := Response.MessageCount;
  Result.Events := Response.Events;
  Done(Response);
end;

{ ---- TCP and TLS ---- }

constructor TModbusTcpClient.Create(const AHost: string; APort: Integer;
  AFramer: TModbusFramerType; const ATimeout: Double);
begin
  inherited Create(AFramer, ATimeout);
  FHost := AHost;
  FPort := APort;
  FSource := SocketX.NoAddr;
end;

destructor TModbusTcpClient.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TModbusTcpClient.Place: string;
begin
  Result := FHost + ':' + IntToStr(FPort);
end;

function TModbusTcpClient.OpenSocket: TPySocket;
begin
  if FSource.Shape = asNone then
    Result := SocketX.CreateConnection(FHost, FPort, FTimeout)
  else
    Result := SocketX.CreateConnectionFrom(FHost, FPort, FSource, FTimeout);
  try
    { a request is small and has to go at once }
    Result.SetSockOpt(SocketX.IPPROTO_TCP, SocketX.TCP_NODELAY, 1);
  except
    on EPyOSError do
      { it works without }
  end;
end;

procedure TModbusTcpClient.DoConnect;
begin
  FSocket := OpenSocket;
end;

procedure TModbusTcpClient.DoClose;
begin
  FreeAndNil(FSocket);
end;

function TModbusTcpClient.GetConnected: Boolean;
begin
  Result := FSocket <> nil;
end;

procedure TModbusTcpClient.DoSend(const Data: RawByteString);
begin
  try
    SetLimit(FSocket, FTimeout);
    FSocket.SendAllStr(Data);
  except
    on E: EPyOSError do
      Lost(E.Message);
  end;
end;

function TModbusTcpClient.ReceiveNow(const Seconds: Double;
  out Ended: Boolean): RawByteString;
begin
  Result := '';
  Ended := False;
  try
    SetLimit(FSocket, Seconds);
    Result := FSocket.RecvStr(4096);
    Ended := Result = '';
  except
    on EPyTimeoutError do
      { nothing is there };
    on EPyBlockingIOError do
      { nothing is there };
    on ESSLWantReadError do
      { a part of a TLS record is there };
  end;
end;

function TModbusTcpClient.DoReceive(const Seconds: Double): RawByteString;
var
  Ended: Boolean;
begin
  Result := '';
  Ended := False;
  try
    Result := ReceiveNow(Seconds, Ended);
  except
    on E: EPyOSError do
      Lost(E.Message);
  end;
  if Ended then
    Lost('Connection unexpectedly closed without response from device '
      + 'before it closed connection');
end;

procedure TModbusTcpClient.DoCleanInput;
var
  Data: RawByteString;
  Ended: Boolean;
begin
  try
    repeat
      Data := ReceiveNow(0, Ended);
      if Data <> '' then
        Log.Warning('Cleanup recv buffer before send: %d bytes',
          [Length(Data)]);
    until Data = '';
  except
    on EPyOSError do
      Ended := True;
  end;
  { Execute connects again }
  if Ended then
    Close;
end;

constructor TModbusTlsClient.Create(const AHost: string;
  AContext: TSSLContext; APort: Integer; AFramer: TModbusFramerType;
  const ATimeout: Double);
begin
  inherited Create(AHost, APort, AFramer, ATimeout);
  FContext := AContext;
  FServerName := AHost;
end;

function TModbusTlsClient.OpenSocket: TPySocket;
var
  Plain: TPySocket;
begin
  Plain := inherited OpenSocket;
  try
    Result := FContext.WrapSocket(Plain, False, FServerName);
  finally
    Plain.Free;
  end;
end;

{ ---- UDP ---- }

constructor TModbusUdpClient.Create(const AHost: string; APort: Integer;
  AFramer: TModbusFramerType; const ATimeout: Double);
begin
  inherited Create(AFramer, ATimeout);
  FHost := AHost;
  FPort := APort;
  FSource := SocketX.NoAddr;
end;

destructor TModbusUdpClient.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TModbusUdpClient.Place: string;
begin
  Result := FHost + ':' + IntToStr(FPort);
end;

procedure TModbusUdpClient.DoConnect;
begin
  FSocket := TPySocket.Create(SocketX.AF_INET, SocketX.SOCK_DGRAM);
  try
    if FSource.Shape <> asNone then
      FSocket.Bind(FSource);
    { so that only answers of this server come in }
    FSocket.Connect(SocketX.InetAddr(FHost, FPort));
  except
    FreeAndNil(FSocket);
    raise;
  end;
end;

procedure TModbusUdpClient.DoClose;
begin
  FreeAndNil(FSocket);
end;

function TModbusUdpClient.GetConnected: Boolean;
begin
  Result := FSocket <> nil;
end;

procedure TModbusUdpClient.DoSend(const Data: RawByteString);
begin
  try
    SetLimit(FSocket, FTimeout);
    FSocket.SendStr(Data);
  except
    { the refusal of an earlier packet; this one goes with the next try }
    on EPyConnectionError do;
    on E: EPyOSError do
      Lost(E.Message);
  end;
end;

function TModbusUdpClient.DoReceive(const Seconds: Double): RawByteString;
begin
  Result := '';
  try
    SetLimit(FSocket, Seconds);
    Result := FSocket.RecvStr(4096);
  except
    on EPyTimeoutError do;
    on EPyBlockingIOError do;
    on E: EPyOSError do
      Lost(E.Message);
  end;
end;

procedure TModbusUdpClient.DoCleanInput;
begin
  try
    SetLimit(FSocket, 0);
    while FSocket.RecvStr(4096) <> '' do;
  except
    { there is nothing more }
    on EPyOSError do;
  end;
end;

{ ---- Serial lines ---- }

{ takes the settings of a line; the port is open afterwards }
function OpenSerial(const Port: string; Baud, ByteSize: Integer;
  Parity: TSerialParity; StopBits: TSerialStopBits;
  const Timeout: Double): TSerialBase;
begin
  Result := SerialPort.SerialForUrl(Port, Baud, Timeout);
  try
    Result.ByteSize := ByteSize;
    Result.Parity := Parity;
    Result.StopBits := StopBits;
    Result.WriteTimeout := MODBUS_TIMEOUT;
    if not Result.Exclusive then
      Result.Exclusive := True;
  except
    Result.Free;
    raise;
  end;
end;

procedure NeedSerialFramer(Framer: TModbusFramerType);
begin
  if Framer = ftSocket then
    raise EPyTypeError.Create('Only RTU/ASCII allowed.');
end;

{ how long a character takes, in seconds }
function CharTime(Baud, ByteSize: Integer; StopBits: TSerialStopBits):
  Double;
begin
  Result := (1 + ByteSize + 1 + Ord(StopBits <> ssOne)) / Baud;
end;

constructor TModbusSerialClient.Create(const APort: string; ABaud: Integer;
  AFramer: TModbusFramerType; const ATimeout: Double);
begin
  NeedSerialFramer(AFramer);
  inherited Create(AFramer, ATimeout);
  FPort := APort;
  FBaud := ABaud;
  FByteSize := 8;
  FParity := spNone;
  FStopBits := ssOne;
end;

destructor TModbusSerialClient.Destroy;
begin
  { not there if Create has raised }
  if FLock <> nil then
    Close;
  inherited Destroy;
end;

function TModbusSerialClient.IsSerial: Boolean;
begin
  Result := True;
end;

function TModbusSerialClient.Place: string;
begin
  Result := FPort;
end;

procedure TModbusSerialClient.DoConnect;
begin
  FSerial := OpenSerial(FPort, FBaud, FByteSize, FParity, FStopBits,
    FTimeout);
end;

procedure TModbusSerialClient.DoClose;
begin
  FreeAndNil(FSerial);
end;

function TModbusSerialClient.GetConnected: Boolean;
begin
  Result := FSerial <> nil;
end;

{ a write that takes too long leaves the port open }
procedure TModbusSerialClient.Guard(E: Exception);
begin
  if E is ESerialTimeout then
    raise EModbusConnection.Create(ToString + ': ' + E.Message);
  Lost(E.Message);
end;

procedure TModbusSerialClient.DoSend(const Data: RawByteString);
var
  Waiting: Integer;
begin
  try
    Waiting := FSerial.InWaiting;
    if Waiting > 0 then
    begin
      FSerial.Read(Waiting);
      Log.Warning('Cleanup recv buffer before send: %d bytes', [Waiting]);
    end;
    FSerial.Write(Data);
  except
    on E: EPyOSError do
      Guard(E);
  end;
end;

{ waits for the first byte and then until no more come }
function TModbusSerialClient.DoReceive(const Seconds: Double):
  RawByteString;
var
  Deadline: Int64;
  Step, Size, Waiting: Integer;
begin
  Result := '';
  { the time of 4 bytes, at least a millisecond }
  Step := Max(1, Ceil(4000 * CharTime(FBaud, FByteSize, FStopBits)));
  Deadline := SocketX.MonotonicNs + Round(Seconds * Double(1e9));
  Size := 0;
  try
    repeat
      Waiting := FSerial.InWaiting;
      if (Size > 0) and (Waiting <= Size) then
        Break;
      Size := Waiting;
      SysUtils.Sleep(Step);
    until SocketX.MonotonicNs >= Deadline;
    Size := Max(Size, FSerial.InWaiting);
    if Size > 0 then
      Result := FSerial.Read(Size);
  except
    on E: EPyOSError do
      Guard(E);
  end;
end;

{ ---- Simulated devices ---- }

constructor TSimBlock.Create(AKind: TSimBlockKind; const AName: string);
begin
  inherited Create;
  FKind := AKind;
  FName := AName;
end;

procedure TSimBlock.Add(Address: Integer; DataType: TModbusDataType;
  const Registers: TModbusRegisters; const Bits: TModbusBits;
  Count: Integer; ReadOnly: Boolean);
var
  Item: TSimEntry;
  I, Size: Integer;
begin
  if FBuilt then
    raise EPyRuntimeError.Create('the device is already in a store');
  if (Address < 0) or (Address > 65535) then
    raise EPyTypeError.Create('0 <= address < 65535');
  if (Count < 1) or (Count > 65536) then
    raise EPyTypeError.Create('1 <= count < 65536');
  Size := Length(Registers) + Length(Bits);
  if Size = 0 then
    raise EPyTypeError.Create('values= list cannot be empty');
  if Int64(Address) + Int64(Size) * Count - 1 > 65535 then
    raise EPyTypeError.Create('address= + count= outside address range');
  if (FKind = skBits) and (DataType <> mdBits) then
    raise EPyTypeError.Create(FName + ' takes only bits');
  Item.Address := Address;
  Item.DataType := DataType;
  Item.ReadOnly := ReadOnly;
  Item.Registers := nil;
  Item.Bits := nil;
  SetLength(Item.Registers, Length(Registers) * Count);
  for I := 0 to High(Item.Registers) do
    Item.Registers[I] := Registers[I mod Size];
  SetLength(Item.Bits, Length(Bits) * Count);
  for I := 0 to High(Item.Bits) do
    Item.Bits[I] := Bits[I mod Size];
  { in the order of the addresses }
  I := Length(FEntries);
  while (I > 0) and (FEntries[I - 1].Address > Address) do
    Dec(I);
  Size := Size * Count;
  if (I > 0) and (FEntries[I - 1].Address + Length(FEntries[I - 1].Registers)
    + Length(FEntries[I - 1].Bits) > Address) then
    raise EPyTypeError.Create(SysUtils.Format(
      'SimData address %d is overlapping!', [Address]));
  if (I < Length(FEntries)) and (FEntries[I].Address < Address + Size) then
    raise EPyTypeError.Create(SysUtils.Format(
      'SimData address %d is overlapping!', [FEntries[I].Address]));
  System.Insert(Item, FEntries, I);
end;

procedure TSimBlock.AddRegisters(Address: Integer;
  const Values: array of Word; Count: Integer; ReadOnly: Boolean);
var
  Regs: TModbusRegisters;
  I: Integer;
begin
  Regs := nil;
  SetLength(Regs, Length(Values));
  for I := 0 to High(Values) do
    Regs[I] := Values[I];
  Add(Address, mdRegisters, Regs, nil, Count, ReadOnly);
end;

procedure TSimBlock.AddInts(Address: Integer; const Values: array of Int64;
  DataType: TModbusDataType; Count: Integer; ReadOnly: Boolean);
begin
  Add(Address, DataType, ModbusPdu.IntsToRegisters(Values, DataType), nil,
    Count, ReadOnly);
end;

procedure TSimBlock.AddFloats(Address: Integer;
  const Values: array of Double; DataType: TModbusDataType; Count: Integer;
  ReadOnly: Boolean);
begin
  Add(Address, DataType, ModbusPdu.FloatsToRegisters(Values, DataType), nil,
    Count, ReadOnly);
end;

procedure TSimBlock.AddText(Address: Integer; const Value: RawByteString;
  Count: Integer; ReadOnly: Boolean);
begin
  if Value = '' then
    raise EPyTypeError.Create('values= cannot contain empty string');
  Add(Address, mdText, ModbusPdu.TextToRegisters(Value), nil, Count,
    ReadOnly);
end;

{ registersToBits: the first bit is the lowest one of the register }
function RegsToBits(const Regs: array of Word): TModbusBits;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, 16 * Length(Regs));
  for I := 0 to High(Result) do
    Result[I] := Odd(Regs[I div 16] shr (I mod 16));
end;

{ bitsToRegisters }
function BitsToRegs(const Bits: array of Boolean): TModbusRegisters;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, (Length(Bits) + 15) div 16);
  for I := 0 to High(Bits) do
    if Bits[I] then
      Result[I div 16] := Result[I div 16] or (1 shl (I mod 16));
end;

procedure TSimBlock.AddBits(Address: Integer;
  const Values: array of Boolean; Count: Integer; ReadOnly: Boolean);
var
  Bits: TModbusBits;
  I: Integer;
begin
  if FKind = skBits then
  begin
    Bits := nil;
    SetLength(Bits, Length(Values));
    for I := 0 to High(Values) do
      Bits[I] := Values[I];
    Add(Address, mdBits, nil, Bits, Count, ReadOnly);
    Exit;
  end;
  if Length(Values) mod 16 <> 0 then
    raise EPyTypeError.Create(SysUtils.Format(
      'SimData address=%d values= must be a multiple of 16', [Address]));
  Add(Address, mdBits, BitsToRegs(Values), nil, Count, ReadOnly);
end;

procedure TSimBlock.AddBitRegisters(Address: Integer;
  const Values: array of Word; Count: Integer; ReadOnly: Boolean);
var
  Regs: TModbusRegisters;
  I: Integer;
begin
  if FKind = skBits then
  begin
    Add(Address, mdBits, nil, RegsToBits(Values), Count, ReadOnly);
    Exit;
  end;
  Regs := nil;
  SetLength(Regs, Length(Values));
  for I := 0 to High(Values) do
    Regs[I] := Values[I];
  Add(Address, mdBits, Regs, nil, Count, ReadOnly);
end;

procedure TSimBlock.AddInvalid(Address: Integer; Count: Integer);
var
  Regs: TModbusRegisters;
begin
  Regs := nil;
  SetLength(Regs, 1);
  Add(Address, mdInvalid, Regs, nil, Count, False);
end;

procedure TSimBlock.Build;
var
  I, J, At, Size: Integer;
  Bits: TModbusBits;
  Flag: Byte;
begin
  if FBuilt then
    Exit;
  FBuilt := True;
  if FEntries = nil then
    Exit;
  I := High(FEntries);
  Size := FEntries[I].Address + Length(FEntries[I].Registers)
    + Length(FEntries[I].Bits);
  FStart := FEntries[0].Address;
  if FKind = skBits then
  begin
    { whole registers, and what is between the entries is valid }
    FStart := FStart div 16;
    Bits := nil;
    SetLength(Bits, Size - 16 * FStart);
    for I := 0 to High(FEntries) do
      for J := 0 to High(FEntries[I].Bits) do
        Bits[FEntries[I].Address - 16 * FStart + J] := FEntries[I].Bits[J];
    FRegisters := BitsToRegs(Bits);
    SetLength(FFlags, Length(FRegisters));
    Exit;
  end;
  SetLength(FRegisters, Size - FStart);
  SetLength(FFlags, Size - FStart);
  for I := 0 to High(FFlags) do
    FFlags[I] := 1;
  for I := 0 to High(FEntries) do
  begin
    Flag := Ord(FEntries[I].DataType = mdInvalid)
      or Ord(FEntries[I].ReadOnly) shl 1;
    for J := 0 to High(FEntries[I].Registers) do
    begin
      At := FEntries[I].Address - FStart + J;
      FRegisters[At] := FEntries[I].Registers[J];
      FFlags[At] := Flag;
    end;
  end;
end;

procedure CheckId(Id: Integer);
begin
  if (Id < 0) or (Id > 255) then
    raise EPyTypeError.Create('0 <= id < 255');
end;

procedure SetDefaultIdentity(Control: TModbusControl);
begin
  Control.Identity[MB_VENDOR_NAME] := 'PythonToPascal';
  Control.Identity[MB_PRODUCT_CODE] := 'P2P';
  Control.Identity[MB_MAJOR_MINOR_REVISION] := '3.17.0';
  Control.Identity[MB_VENDOR_URL] :=
    'https://github.com/telperion2025/python_to_pascal';
  Control.Identity[MB_PRODUCT_NAME] := 'Modbus Server';
  Control.Identity[MB_MODEL_NAME] := 'Modbus Server';
end;

constructor TSimDevice.Create(AId: Integer);
begin
  CheckId(AId);
  inherited Create;
  FId := AId;
  FBitAddressing := True;
  FCoils := TSimBlock.Create(skBits, 'coils');
  FDiscreteInputs := TSimBlock.Create(skBits, 'discrete inputs');
  FHoldingRegisters := TSimBlock.Create(skRegisters, 'holding registers');
  FInputRegisters := TSimBlock.Create(skRegisters, 'input registers');
  FControl := TModbusControl.Create;
  SetDefaultIdentity(FControl);
end;

constructor TSimDevice.CreateShared(AId: Integer;
  UseBitAddressing: Boolean);
begin
  CheckId(AId);
  inherited Create;
  FId := AId;
  FShared := True;
  FBitAddressing := UseBitAddressing;
  FCoils := TSimBlock.Create(skShared, 'registers');
  FDiscreteInputs := FCoils;
  FHoldingRegisters := FCoils;
  FInputRegisters := FCoils;
  FControl := TModbusControl.Create;
  SetDefaultIdentity(FControl);
end;

destructor TSimDevice.Destroy;
begin
  if not FShared then
  begin
    FDiscreteInputs.Free;
    FHoldingRegisters.Free;
    FInputRegisters.Free;
  end;
  FCoils.Free;
  FControl.Free;
  inherited Destroy;
end;

procedure TSimDevice.Build;
begin
  FCoils.Build;
  FDiscreteInputs.Build;
  FHoldingRegisters.Build;
  FInputRegisters.Build;
end;

function TSimDevice.BlockOf(FuncCode: Integer): TSimBlock;
begin
  case FuncCode of
    1, 5, 15: Result := FCoils;
    2: Result := FDiscreteInputs;
    3, 6, 16, 22, 23: Result := FHoldingRegisters;
    4: Result := FInputRegisters;
  else
    raise EPyAttributeError.Create(
      'Datastore, not supported function code');
  end;
end;

function TSimDevice.Check(Block: TSimBlock; Access: TSimAccess;
  Offset: Integer): Integer;
var
  I: Integer;
begin
  if (Offset < 0) or (Offset + Access.Count > Length(Block.FRegisters)) then
    Exit(MB_ILLEGAL_ADDRESS);
  for I := Offset to Offset + Access.Count - 1 do
    if (Block.FFlags[I] and 1 <> 0)
      or (Access.IsWrite and (Block.FFlags[I] and 2 <> 0)) then
      Exit(MB_ILLEGAL_ADDRESS);
  Result := 0;
  if not Assigned(FOnAccess) then
    Exit;
  Access.StartAddress := Block.FStart;
  Access.Registers := Block.FRegisters;
  FOnAccess(Self, Access);
  Result := Access.ErrorCode;
end;

function TSimDevice.DoBits(Access: TSimAccess; BitCount: Integer;
  out Values: TModbusBits): Integer;
var
  Block: TSimBlock;
  Offset, BitOffset, I: Integer;
  Bits: TModbusBits;
  Regs: TModbusRegisters;
begin
  Values := nil;
  Block := BlockOf(Access.FunctionCode);
  Offset := Access.Address;
  BitOffset := 0;
  if FBitAddressing then
  begin
    BitOffset := Offset mod 16;
    Offset := Offset div 16;
  end;
  Offset := Offset - Block.FStart;
  Access.Count := (BitOffset + BitCount + 15) div 16;
  Result := Check(Block, Access, Offset);
  if Result <> 0 then
    Exit;
  Bits := RegsToBits(System.Copy(Block.FRegisters, Offset, Access.Count));
  if Access.IsWrite then
  begin
    for I := 0 to Min(BitCount, Length(Access.NewBits)) - 1 do
      Bits[BitOffset + I] := Access.NewBits[I];
    Regs := BitsToRegs(Bits);
    for I := 0 to High(Regs) do
      Block.FRegisters[Offset + I] := Regs[I];
  end;
  Values := System.Copy(Bits, BitOffset, BitCount);
end;

function TSimDevice.DoRegisters(Access: TSimAccess;
  out Values: TModbusRegisters): Integer;
var
  Block: TSimBlock;
  Offset, I: Integer;
begin
  Values := nil;
  Block := BlockOf(Access.FunctionCode);
  Offset := Access.Address - Block.FStart;
  Result := Check(Block, Access, Offset);
  if Result <> 0 then
    Exit;
  if Access.IsWrite then
    for I := 0 to Min(Access.Count, Length(Access.NewRegisters)) - 1 do
      Block.FRegisters[Offset + I] := Access.NewRegisters[I];
  Values := System.Copy(Block.FRegisters, Offset, Access.Count);
end;

{ ---- TModbusSimStore ---- }

constructor TModbusSimStore.Create(const Devices: array of TSimDevice);
var
  I, J: Integer;
begin
  inherited Create;
  FLock := TThrRLock.Create;
  if Length(Devices) = 0 then
    raise EPyTypeError.Create('a server needs a device');
  for I := 0 to High(Devices) do
    for J := 0 to I - 1 do
      if Devices[I].Id = Devices[J].Id then
        raise EPyTypeError.Create(SysUtils.Format('devices= device_id: %d '
          + 'in multiple SimDevice entries', [Devices[I].Id]));
  SetLength(FDevices, Length(Devices));
  for I := 0 to High(Devices) do
  begin
    FDevices[I] := Devices[I];
    FDevices[I].Build;
  end;
end;

destructor TModbusSimStore.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FDevices) do
    FDevices[I].Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TModbusSimStore.Enter;
begin
  FLock.Acquire;
end;

procedure TModbusSimStore.Leave;
begin
  FLock.Release;
end;

function TModbusSimStore.Device(DevId: Integer): TSimDevice;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FDevices) do
    if FDevices[I].Id = DevId then
      Exit(FDevices[I])
    else if FDevices[I].Id = 0 then
      Result := FDevices[I];
  if (Result = nil) and (DevId = 0) then
    Result := FDevices[0];
  if Result = nil then
    raise EModbusNoSuchId.Create(SysUtils.Format(
      'device_id - %d does not exist, or is out of range', [DevId]));
end;

function TModbusSimStore.Control(DevId: Integer): TModbusControl;
begin
  Result := Device(DevId).Control;
end;

function TModbusSimStore.DeviceIds: TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FDevices));
  for I := 0 to High(FDevices) do
    Result[I] := FDevices[I].Id;
end;

function NewAccess(FuncCode, Address, Count: Integer; IsWrite: Boolean):
  TSimAccess;
begin
  Result := TSimAccess.Create;
  Result.FunctionCode := FuncCode;
  Result.Address := Address;
  Result.Count := Count;
  Result.IsWrite := IsWrite;
end;

function TModbusSimStore.ReadBits(DevId, FuncCode, Address, Count: Integer;
  out Values: TModbusBits): Integer;
var
  Access: TSimAccess;
begin
  Access := NewAccess(FuncCode, Address, Count, False);
  Enter;
  try
    Result := Device(DevId).DoBits(Access, Count, Values);
  finally
    Leave;
    Access.Free;
  end;
end;

function TModbusSimStore.ReadRegisters(DevId, FuncCode, Address,
  Count: Integer; out Values: TModbusRegisters): Integer;
var
  Access: TSimAccess;
begin
  Access := NewAccess(FuncCode, Address, Count, False);
  Enter;
  try
    Result := Device(DevId).DoRegisters(Access, Values);
  finally
    Leave;
    Access.Free;
  end;
end;

function TModbusSimStore.WriteBits(DevId, FuncCode, Address: Integer;
  const Values: TModbusBits): Integer;
var
  Access: TSimAccess;
  Written: TModbusBits;
begin
  Access := NewAccess(FuncCode, Address, Length(Values), True);
  Access.NewBits := System.Copy(Values, 0, Length(Values));
  Enter;
  try
    Result := Device(DevId).DoBits(Access, Length(Values), Written);
  finally
    Leave;
    Access.Free;
  end;
end;

function TModbusSimStore.WriteRegisters(DevId, FuncCode, Address: Integer;
  const Values: TModbusRegisters): Integer;
var
  Access: TSimAccess;
  Written: TModbusRegisters;
begin
  Access := NewAccess(FuncCode, Address, Length(Values), True);
  Access.NewRegisters := System.Copy(Values, 0, Length(Values));
  Enter;
  try
    Result := Device(DevId).DoRegisters(Access, Written);
  finally
    Leave;
    Access.Free;
  end;
end;

procedure TModbusSimStore.Refused(Code: Integer; const What: string);
begin
  if Code <> 0 then
    raise EPyValueError.Create('Illegal external call to ' + What + ': '
      + ModbusPdu.ExceptionCodeName(Code));
end;

function TModbusSimStore.GetBits(DevId, FuncCode, Address: Integer;
  Count: Integer): TModbusBits;
begin
  Refused(ReadBits(DevId, FuncCode, Address, Count, Result), 'GetBits');
end;

procedure TModbusSimStore.SetBits(DevId, FuncCode, Address: Integer;
  const Values: array of Boolean);
var
  Bits: TModbusBits;
  I: Integer;
begin
  Bits := nil;
  SetLength(Bits, Length(Values));
  for I := 0 to High(Values) do
    Bits[I] := Values[I];
  Refused(WriteBits(DevId, FuncCode, Address, Bits), 'SetBits');
end;

function TModbusSimStore.GetRegisters(DevId, FuncCode, Address: Integer;
  Count: Integer): TModbusRegisters;
begin
  Refused(ReadRegisters(DevId, FuncCode, Address, Count, Result),
    'GetRegisters');
end;

procedure TModbusSimStore.SetRegisters(DevId, FuncCode, Address: Integer;
  const Values: array of Word);
var
  Regs: TModbusRegisters;
  I: Integer;
begin
  Regs := nil;
  SetLength(Regs, Length(Values));
  for I := 0 to High(Values) do
    Regs[I] := Values[I];
  Refused(WriteRegisters(DevId, FuncCode, Address, Regs), 'SetRegisters');
end;

{ ---- TModbusResponder ---- }

constructor TModbusResponder.Create(AStore: TModbusStore;
  AFramer: TModbusFramerType; AServer: TModbusServer);
begin
  inherited Create;
  FStore := AStore;
  FServer := AServer;
  FFramer := ModbusPdu.MakeFramer(AFramer, True, @GetControl);
end;

destructor TModbusResponder.Destroy;
begin
  FFramer.Free;
  inherited Destroy;
end;

function TModbusResponder.GetControl(DevId: Integer): TModbusControl;
begin
  Result := FStore.Control(DevId);
end;

function TModbusResponder.PduFrame(Pdu: TModbusPdu): RawByteString;
begin
  if (FServer <> nil) and Assigned(FServer.FOnPdu) then
    FServer.FOnPdu(FServer, True, Pdu);
  Result := FFramer.BuildFrame(Pdu);
end;

function TModbusResponder.Handle(Pdu: TModbusPdu): TModbusPdu;
var
  Response, Clone: TModbusPdu;
  Payload: RawByteString;
  Id, Tid, DevId, FuncCode: Integer;
begin
  Result := nil;
  Tid := Pdu.TransactionId;
  DevId := Pdu.DevId;
  FuncCode := Pdu.FunctionCode;
  FStore.Enter;
  try
    try
      if (FServer <> nil) and FServer.BroadcastEnable and (DevId = 0) then
      begin
        Payload := Pdu.Encode;
        for Id in FStore.DeviceIds do
        begin
          Clone := TModbusPduClass(Pdu.ClassType).Create(True, Id);
          Response := Clone;
          try
            if Clone.Decode(Payload) <> '' then
              Continue;
            Clone.DevId := Id;
            Clone.Control := FStore.Control(Id);
            Response := Clone.BuildResponse(FStore);
          finally
            if Response <> Clone then
              Response.Free;
            Clone.Free;
          end;
        end;
        FreeAndNil(Pdu);
        Exit;
      end;
      Pdu.Control := FStore.Control(DevId);
      Result := Pdu.BuildResponse(FStore);
      if Result <> Pdu then
        Pdu.Free;
      Pdu := nil;
      { whether it fits into a message }
      Result.Encode;
    except
      on E: Exception do
      begin
        if Result <> Pdu then
          Result.Free;
        Result := nil;
        Pdu.Free;
        if not (E is EModbusNoSuchId) then
        begin
          Log.Error('Datastore unable to fulfill request: %s',
            [E.Message]);
          Result := TModbusException.CreateError(0, FuncCode,
            MB_DEVICE_FAILURE);
        end
        else if (FServer <> nil) and FServer.IgnoreMissingDevices then
          Exit
        else
        begin
          Log.Error('requested device id does not exist: %d', [DevId]);
          Result := TModbusException.CreateError(0, FuncCode,
            MB_GATEWAY_NO_RESPONSE);
        end;
      end;
    end;
  finally
    FStore.Leave;
  end;
  Result.TransactionId := Tid;
  Result.DevId := DevId;
end;

function TModbusResponder.Feed(const Data: RawByteString;
  Datagram: Boolean): RawByteString;
var
  Pdu: TModbusPdu;
  Used: Integer;
  Response: TModbusPdu;
begin
  Result := '';
  FBuffer := FBuffer + Data;
  repeat
    Response := nil;
    Pdu := nil;
    try
      Used := FFramer.HandleFrame(FBuffer, 0, 0, Pdu);
    except
      on E: EModbusIOError do
      begin
        Used := E.UsedLen;
        Response := TModbusException.CreateError(E.DevId, E.FunctionCode,
          MB_ILLEGAL_FUNCTION, E.TransactionId);
      end;
    end;
    System.Delete(FBuffer, 1, Used);
    if Pdu <> nil then
    begin
      if (FServer <> nil) and Assigned(FServer.FOnPdu) then
        FServer.FOnPdu(FServer, False, Pdu);
      Response := Handle(Pdu);
    end;
    if Response <> nil then
      try
        Result := Result + PduFrame(Response);
      finally
        Response.Free;
      end;
  until (Used = 0) or (FBuffer = '');
  if Datagram or (Length(FBuffer) > FFramer.MaxSize) then
    FBuffer := '';
end;

{ ---- TModbusServer ---- }

constructor TModbusServer.Create(AStore: TModbusStore;
  AFramer: TModbusFramerType);
begin
  inherited Create;
  FStore := AStore;
  FFramerType := AFramer;
end;

destructor TModbusServer.Destroy;
begin
  Shutdown;
  inherited Destroy;
end;

procedure TModbusServer.Trace(Sending: Boolean; var Data: RawByteString);
begin
  if Assigned(FOnPacket) then
    FOnPacket(Self, Sending, Data);
end;

procedure TModbusServer.TraceConnect(Connected: Boolean);
begin
  if Assigned(FOnConnect) then
    FOnConnect(Self, Connected);
end;

procedure TModbusServer.OpenOnce;
begin
  if FOpen then
    raise EPyRuntimeError.Create(
      'Can''t call serve_forever on an already running server object');
  if FThread <> nil then
    Shutdown;
  FStop := False;
  DoOpen;
  FOpen := True;
  Log.Info('Server listening.', []);
end;

procedure TModbusServer.RunAndClose;
begin
  try
    DoRun;
  finally
    DoClose;
    FOpen := False;
    Log.Info('Server graceful shutdown.', []);
  end;
end;

procedure TModbusServer.Start;
begin
  OpenOnce;
  FThread := TThrThread.CreateTarget(@RunAndClose, 'modbus server', tdTrue);
  FThread.Start;
end;

procedure TModbusServer.ServeForever;
begin
  OpenOnce;
  RunAndClose;
end;

procedure TModbusServer.Shutdown;
begin
  FStop := True;
  if FThread = nil then
    Exit;
  FThread.Join;
  FreeAndNil(FThread);
end;

{ ---- TModbusConnection ---- }

constructor TModbusConnection.Create(AServer: TModbusServer;
  ASocket: TPySocket; AContext: TSSLContext; const AMaxSilence: Double);
begin
  inherited Create;
  FServer := AServer;
  FSocket := ASocket;
  FContext := AContext;
  FMaxSilence := AMaxSilence;
  FThread := TThrThread.CreateTarget(@Run, 'modbus connection', tdTrue);
  FThread.Start;
end;

destructor TModbusConnection.Destroy;
begin
  if FThread <> nil then
    FThread.Join;
  FThread.Free;
  FSocket.Free;
  inherited Destroy;
end;

procedure TModbusConnection.Run;
begin
  try
    try
      Serve;
    except
      on E: Exception do
        Log.Debug('Client Disconnection due to %s', [E.Message]);
    end;
  finally
    FreeAndNil(FSocket);
    FDone := True;
  end;
end;

procedure TModbusConnection.Serve;
var
  Plain: TPySocket;
  Responder: TModbusResponder;
  Data: RawByteString;
  LastRequest: Int64;
begin
  FSocket.SetTimeout(MODBUS_TIMEOUT);
  if FContext <> nil then
  begin
    Plain := FSocket;
    FSocket := nil;
    try
      FSocket := FContext.WrapSocket(Plain, True);
    finally
      Plain.Free;
    end;
  end;
  FServer.TraceConnect(True);
  Responder := TModbusResponder.Create(FServer.Store, FServer.FFramerType,
    FServer);
  try
    LastRequest := SocketX.MonotonicNs;
    while not FServer.FStop do
    begin
      try
        FSocket.SetTimeout(TICK);
        Data := FSocket.RecvStr(4096);
      except
        on EPyTimeoutError do
        begin
          if (FMaxSilence > 0) and ((SocketX.MonotonicNs - LastRequest)
            * Double(1e-9) >= FMaxSilence) then
          begin
            Log.Info('Closing silent connection, nothing received for %s '
              + 'seconds', [FloatToStr(FMaxSilence)]);
            Break;
          end;
          Continue;
        end;
      end;
      if Data = '' then
        Break;
      LastRequest := SocketX.MonotonicNs;
      FServer.Trace(False, Data);
      Data := Responder.Feed(Data);
      if Data = '' then
        Continue;
      FServer.Trace(True, Data);
      FSocket.SetTimeout(MODBUS_TIMEOUT);
      FSocket.SendAllStr(Data);
    end;
  finally
    Responder.Free;
    FServer.TraceConnect(False);
  end;
end;

{ ---- TModbusTcpServer ---- }

constructor TModbusTcpServer.Create(AStore: TModbusStore;
  const AHost: string; APort: Integer; AFramer: TModbusFramerType);
begin
  inherited Create(AStore, AFramer);
  FHost := AHost;
  FPort := APort;
  FMaxConnections := MODBUS_MAX_CONNECTIONS;
end;

procedure TModbusTcpServer.SetMaxConnections(Value: Integer);
begin
  if (Value < 1) or (Value > MODBUS_MAX_CONNECTIONS) then
    raise EModbusParameter.Create(
      'max_connections= must be between 0 and 100.');
  FMaxConnections := Value;
end;

procedure TModbusTcpServer.SetMaxSilence(const Value: Double);
begin
  if not ((Value >= 0) and (Value <= MODBUS_MAX_SILENCE)) then
    raise EModbusParameter.Create(
      'max_silence= must be between 0 and 3600.0.');
  FMaxSilence := Value;
end;

procedure TModbusTcpServer.DoOpen;
begin
  if Pos(':', FHost) > 0 then
    FListener := SocketX.CreateServer(SocketX.Inet6Addr(FHost, FPort),
      SocketX.AF_INET6)
  else
    FListener := SocketX.CreateServer(SocketX.InetAddr(FHost, FPort));
  FPort := FListener.GetSockName.Port;
  FListener.SetTimeout(TICK);
end;

procedure TModbusTcpServer.Reap(All: Boolean);
var
  I, Kept: Integer;
begin
  Kept := 0;
  for I := 0 to High(FConnections) do
    if All or FConnections[I].FDone then
      FConnections[I].Free
    else
    begin
      FConnections[Kept] := FConnections[I];
      Inc(Kept);
    end;
  SetLength(FConnections, Kept);
end;

procedure TModbusTcpServer.DoRun;
var
  Sock: TPySocket;
begin
  while not Stopping do
  begin
    Sock := nil;
    try
      Sock := FListener.Accept;
    except
      on EPyTimeoutError do;
      { the client has gone again, or there are too many open files }
      on E: EPyOSError do
      begin
        Log.Warning('accept failed: %s', [E.Message]);
        SysUtils.Sleep(50);
      end;
    end;
    Reap(False);
    if Sock = nil then
      Continue;
    if Length(FConnections) >= FMaxConnections then
    begin
      Log.Warning('Connection refused, already %d connections',
        [FMaxConnections]);
      Sock.Free;
      Continue;
    end;
    SetLength(FConnections, Length(FConnections) + 1);
    FConnections[High(FConnections)] := TModbusConnection.Create(Self, Sock,
      FContext, FMaxSilence);
  end;
end;

procedure TModbusTcpServer.DoClose;
begin
  FreeAndNil(FListener);
  FStop := True;
  Reap(True);
end;

{ ---- TModbusUdpServer ---- }

constructor TModbusUdpServer.Create(AStore: TModbusStore;
  const AHost: string; APort: Integer; AFramer: TModbusFramerType);
begin
  inherited Create(AStore, AFramer);
  FHost := AHost;
  FPort := APort;
end;

procedure TModbusUdpServer.DoOpen;
begin
  FSocket := TPySocket.Create(SocketX.AF_INET, SocketX.SOCK_DGRAM);
  try
    FSocket.Bind(SocketX.InetAddr(FHost, FPort));
    FPort := FSocket.GetSockName.Port;
    FSocket.SetTimeout(TICK);
  except
    FreeAndNil(FSocket);
    raise;
  end;
end;

procedure TModbusUdpServer.DoRun;
var
  Responder: TModbusResponder;
  Data: RawByteString;
  Peer: TSockAddress;
begin
  Responder := TModbusResponder.Create(Store, FFramerType, Self);
  try
    while not Stopping do
      try
        Data := FSocket.RecvFromStr(4096, Peer);
        if Data = '' then
          Continue;
        Trace(False, Data);
        Data := Responder.Feed(Data, True);
        if Data = '' then
          Continue;
        Trace(True, Data);
        FSocket.SendToStr(Data, Peer);
      except
        on EPyTimeoutError do;
        { Windows says here that an earlier answer did not arrive }
        on E: EPyOSError do
        begin
          Log.Debug('udp: %s', [E.Message]);
          SysUtils.Sleep(1);
        end;
      end;
  finally
    Responder.Free;
  end;
end;

procedure TModbusUdpServer.DoClose;
begin
  FreeAndNil(FSocket);
end;

{ ---- TModbusSerialServer ---- }

constructor TModbusSerialServer.Create(AStore: TModbusStore;
  const APort: string; ABaud: Integer; AFramer: TModbusFramerType);
begin
  NeedSerialFramer(AFramer);
  inherited Create(AStore, AFramer);
  FPort := APort;
  FBaud := ABaud;
  FByteSize := 8;
  FParity := spNone;
  FStopBits := ssOne;
end;

procedure TModbusSerialServer.DoOpen;
begin
  FSerial := OpenSerial(FPort, FBaud, FByteSize, FParity, FStopBits, TICK);
end;

procedure TModbusSerialServer.Serve;
var
  Responder: TModbusResponder;
  Data, Echo: RawByteString;
  Waiting: Integer;
begin
  Echo := '';
  Responder := TModbusResponder.Create(Store, FFramerType, Self);
  try
    while not Stopping do
    begin
      Data := FSerial.Read(1);
      if Data = '' then
        Continue;
      Waiting := FSerial.InWaiting;
      if Waiting > 0 then
        Data := Data + FSerial.Read(Waiting);
      Trace(False, Data);
      SkipEcho(Echo, Data);
      if Data = '' then
        Continue;
      Data := Responder.Feed(Data);
      if Data = '' then
        Continue;
      if FLocalEcho then
        Echo := Data;
      Trace(True, Data);
      FSerial.Write(Data);
    end;
  finally
    Responder.Free;
  end;
end;

procedure TModbusSerialServer.DoRun;
var
  I: Integer;
begin
  while not Stopping do
    try
      if FSerial = nil then
        DoOpen;
      Serve;
    except
      on E: EPyOSError do
      begin
        { an adapter that was pulled out may come back }
        Log.Error('%s: %s', [FPort, E.Message]);
        DoClose;
        for I := 1 to 10 do
          if not Stopping then
            SysUtils.Sleep(100);
      end;
    end;
end;

procedure TModbusSerialServer.DoClose;
begin
  FreeAndNil(FSerial);
end;

initialization
  Log := Logging.LogGetLogger('modbus');
  Log.AddHandler(TLogNullHandler.Create);
end.
