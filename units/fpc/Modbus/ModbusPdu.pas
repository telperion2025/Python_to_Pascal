unit ModbusPdu;

{ ModbusPdu - the messages of Modbus and the frames around them, without
  input and output.

  Translated from the package pymodbus 3.17.0 for Python (BSD-3-Clause; see
  NOTICE.md and LICENSE-pymodbus.txt): constants.py, exceptions.py, pdu/,
  framer/base.py and the converters of client/mixin.py. The unit Modbus has
  the clients and servers.

    Request := TModbusReadHoldingRegisters.Create(True, 1);
    Request.Address := 100;
    Request.Count := 4;
    Frame := Framer.BuildFrame(Request);

  A message (PDU) is an object. IsRequest tells which of its two forms it
  has; Encode gives its bytes, with the id of the device in front, and
  Decode reads them. A framer puts such bytes into a frame of Modbus TCP
  (ftSocket), RTU or ASCII and takes them out again.

  Adaptations:
  - A register is a Word, so there is no error for a register out of range.
  - Decode gives the text of what is wrong, '' for a good message, where
    from_bytes() gives a text or None.
  - build_response() asks an object of the class TModbusStore for values.
  - The diagnostic messages, a class for each sub function in Python, are
    one class with a SubCode; PyName gives the name of the class in Python.
  - The events of the event log are bytes, made by RemoteReceiveEvent and
    RemoteSendEvent, and the statistics of Modbus Plus are words.
  - The converters have a function for each kind of value. A text is bytes,
    in the encoding of the caller. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors;

const
  { ExcCodes: why a device refuses a request }
  MB_ILLEGAL_FUNCTION = $01;
  MB_ILLEGAL_ADDRESS = $02;
  MB_ILLEGAL_VALUE = $03;
  MB_DEVICE_FAILURE = $04;
  MB_ACKNOWLEDGE = $05;
  MB_DEVICE_BUSY = $06;
  MB_NEGATIVE_ACKNOWLEDGE = $07;
  MB_MEMORY_PARITY_ERROR = $08;
  MB_GATEWAY_PATH_UNAVAILABLE = $0A;
  MB_GATEWAY_NO_RESPONSE = $0B;

  { DeviceInformation: how much ReadDeviceInformation asks for }
  MB_INFO_BASIC = 1;
  MB_INFO_REGULAR = 2;
  MB_INFO_EXTENDED = 3;
  MB_INFO_SPECIFIC = 4;

  { the objects of a device identification }
  MB_VENDOR_NAME = 0;
  MB_PRODUCT_CODE = 1;
  MB_MAJOR_MINOR_REVISION = 2;
  MB_VENDOR_URL = 3;
  MB_PRODUCT_NAME = 4;
  MB_MODEL_NAME = 5;
  MB_USER_APPLICATION_NAME = 6;

  { sub functions of the function 8 }
  MB_DIAG_QUERY_DATA = $00;
  MB_DIAG_RESTART_COMMUNICATION = $01;
  MB_DIAG_REGISTER = $02;
  MB_DIAG_ASCII_DELIMITER = $03;
  MB_DIAG_LISTEN_ONLY = $04;
  MB_DIAG_CLEAR_COUNTERS = $0A;
  MB_DIAG_BUS_MESSAGES = $0B;
  MB_DIAG_BUS_ERRORS = $0C;
  MB_DIAG_BUS_EXCEPTIONS = $0D;
  MB_DIAG_DEVICE_MESSAGES = $0E;
  MB_DIAG_DEVICE_NO_RESPONSE = $0F;
  MB_DIAG_DEVICE_NAK = $10;
  MB_DIAG_DEVICE_BUSY = $11;
  MB_DIAG_CHARACTER_OVERRUNS = $12;
  MB_DIAG_IOP_OVERRUNS = $13;
  MB_DIAG_CLEAR_OVERRUNS = $14;
  MB_DIAG_MODBUS_PLUS = $15;

  { events of the event log, next to those of the two functions }
  MB_EVENT_RESTART = $00;
  MB_EVENT_LISTEN_ONLY = $04;

type
  TModbusRegisters = array of Word;
  TModbusBits = array of Boolean;

  { ModbusException }
  EModbusError = class(EPyError)
  public
    constructor CreateKind(const Category, Text: string);
    function PyName: string; override;
  end;
  { ModbusIOException: no answer, or one that makes no sense }
  EModbusIOError = class(EModbusError)
  public
    { with the bit that marks an error, as fcode in Python }
    FunctionCode: Integer;
    TransactionId, DevId, UsedLen: Integer;
    constructor Create(const Text: string; AFunctionCode: Integer = 0;
      ATransactionId: Integer = 0; ADevId: Integer = 0;
      AUsedLen: Integer = 0);
    function PyName: string; override;
  end;
  { ParameterException }
  EModbusParameter = class(EModbusError)
  public
    constructor Create(const Text: string);
    function PyName: string; override;
  end;
  { NoSuchIdException }
  EModbusNoSuchId = class(EModbusError)
  public
    constructor Create(const Text: string);
    function PyName: string; override;
  end;
  { ConnectionException }
  EModbusConnection = class(EModbusError)
  public
    constructor Create(const Text: string);
    function PyName: string; override;
  end;

  { ---- what a server knows of a device besides its registers ---- }

  { the counters of the diagnostic functions; mcEvents is the event counter }
  TModbusCounter = (mcBusMessage, mcBusCommunicationError,
    mcBusExceptionError, mcDeviceMessage, mcDeviceNoResponse, mcDeviceNak,
    mcDeviceBusy, mcBusCharacterOverrun, mcEvents);

  { ModbusControlBlock, with its ModbusDeviceIdentification,
    ModbusCountersHandler and ModbusPlusStatistics }
  TModbusControl = class
  private
    FIdentity: array[0..255] of string;
    FEvents: RawByteString;
    function GetIdentity(Id: Integer): string;
    procedure SetIdentity(Id: Integer; const Value: string);
  public
    Counters: array[TModbusCounter] of LongWord;
    Diagnostic: array[0..15] of Boolean;
    { the statistics of Modbus Plus, as many words as pymodbus has }
    PlusStatistics: array[0..54] of Word;
    ListenOnly: Boolean;
    { the end of a frame of Modbus ASCII, behind the CR }
    Delimiter: Char;
    constructor Create;
    { Counters.summary(): a bit for each counter that is not 0 }
    function Summary: Integer;
    { the newest event is the first; at most 64 are kept }
    procedure AddEvent(Event: Byte);
    procedure ClearEvents;
    procedure Reset;
    { DeviceInformationFactory.get: the objects that a request asks for }
    function Identification(ReadCode, ObjectId: Integer): TIntArray;
    property Events: RawByteString read FEvents;
    { the texts by the numbers MB_VENDOR_NAME to MB_USER_APPLICATION_NAME;
      $80 to $FF are free for own ones }
    property Identity[Id: Integer]: string read GetIdentity
      write SetIdentity;
  end;

  { Where a server takes values from and puts them. All functions give 0,
    or a code MB_ILLEGAL_ADDRESS etc. that the client is told. FuncCode is
    the function of the request: 1, 5 and 15 mean coils, 2 discrete inputs,
    4 input registers and the others holding registers. }
  TModbusStore = class
  public
    function ReadBits(DevId, FuncCode, Address, Count: Integer;
      out Values: TModbusBits): Integer; virtual; abstract;
    function ReadRegisters(DevId, FuncCode, Address, Count: Integer;
      out Values: TModbusRegisters): Integer; virtual; abstract;
    function WriteBits(DevId, FuncCode, Address: Integer;
      const Values: TModbusBits): Integer; virtual; abstract;
    function WriteRegisters(DevId, FuncCode, Address: Integer;
      const Values: TModbusRegisters): Integer; virtual; abstract;
    { raises EModbusNoSuchId for a device that is not there }
    function Control(DevId: Integer): TModbusControl; virtual; abstract;
    { the devices that a broadcast goes to }
    function DeviceIds: TIntArray; virtual; abstract;
    { around the work on one request: no other thread may come between }
    procedure Enter; virtual;
    procedure Leave; virtual;
  end;

  { ---- messages ---- }

  { ModbusPdu. Own messages are made known with RegisterPdu. }
  TModbusPdu = class
  private
    FFunctionCode: Integer;
  public
    IsRequest: Boolean;
    DevId, TransactionId: Integer;
    { -1 as long as they are not set }
    Address, Count: Integer;
    { of the device that has to answer; the message does not own it }
    Control: TModbusControl;
    constructor Create(AIsRequest: Boolean; ADevId: Integer = 0;
      ATransactionId: Integer = 0); virtual;
    class function ClassFunctionCode: Integer; virtual;
    { decode_sub_function_code: -1 for none }
    class function SubCodeOf(const Data: RawByteString): Integer; virtual;
    class function HasSubCode(Code: Integer): Boolean; virtual;
    { how long the message at the start of Data is; 0 to wait for more }
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; virtual;
    { the name of the class in Python }
    function PyName: string; virtual;
    function IsError: Boolean; virtual;
    procedure RaiseError(const Text: string);
    { device id and function code }
    function Preamble: RawByteString;
    function Encode: RawByteString; virtual;
    { '' if all is well }
    function Decode(const Data: RawByteString): string; virtual;
    { The answer to a request: this object, changed, or a new one. }
    function BuildResponse(Store: TModbusStore): TModbusPdu; virtual;
    function RespondError(Code: Integer): TModbusPdu;
    { str() }
    function ToString: string; override;
    property FunctionCode: Integer read FFunctionCode;
  end;
  TModbusPduClass = class of TModbusPdu;

  { PDUexception: the device refuses }
  TModbusException = class(TModbusPdu)
  public
    ExceptionCode: Integer;
    constructor CreateError(ADevId, AFunctionCode, ACode: Integer;
      ATransactionId: Integer = 0);
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function IsError: Boolean; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { 1: read coils }
  TModbusReadCoils = class(TModbusPdu)
  protected
    class function MaxCount: Integer; virtual;
    function Verify: string; virtual;
  public
    Bits: TModbusBits;
    procedure SetBits(const Values: array of Boolean);
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { 2 }
  TModbusReadDiscreteInputs = class(TModbusReadCoils)
  public
    class function ClassFunctionCode: Integer; override;
    function PyName: string; override;
  end;

  { 5 }
  TModbusWriteSingleCoil = class(TModbusReadCoils)
  protected
    class function MaxCount: Integer; override;
    function Verify: string; override;
  public
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
  end;

  { 15 }
  TModbusWriteMultipleCoils = class(TModbusReadCoils)
  protected
    class function MaxCount: Integer; override;
  public
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
  end;

  { 3: read holding registers }
  TModbusReadHoldingRegisters = class(TModbusPdu)
  protected
    class function MaxCount: Integer; virtual;
    function Verify: string; virtual;
  public
    Registers: TModbusRegisters;
    procedure SetRegisters(const Values: array of Word);
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { 4 }
  TModbusReadInputRegisters = class(TModbusReadHoldingRegisters)
  public
    class function ClassFunctionCode: Integer; override;
    function PyName: string; override;
  end;

  { 6 }
  TModbusWriteSingleRegister = class(TModbusReadHoldingRegisters)
  protected
    class function MaxCount: Integer; override;
    function Verify: string; override;
  public
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
  end;

  { 16 }
  TModbusWriteMultipleRegisters = class(TModbusReadHoldingRegisters)
  protected
    class function MaxCount: Integer; override;
    function Verify: string; override;
  public
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
  end;

  { 22 }
  TModbusMaskWriteRegister = class(TModbusReadHoldingRegisters)
  protected
    class function MaxCount: Integer; override;
  public
    AndMask, OrMask: Word;
    constructor Create(AIsRequest: Boolean; ADevId: Integer = 0;
      ATransactionId: Integer = 0); override;
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { 23: writes Registers to WriteAddress, then reads Count from Address }
  TModbusReadWriteRegisters = class(TModbusReadHoldingRegisters)
  protected
    function Verify: string; override;
  public
    WriteAddress: Integer;
    constructor Create(AIsRequest: Boolean; ADevId: Integer = 0;
      ATransactionId: Integer = 0); override;
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { 7 }
  TModbusReadExceptionStatus = class(TModbusPdu)
  public
    Status: Byte;
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { 8: SubCode is one of MB_DIAG_... }
  TModbusDiagnostic = class(TModbusPdu)
  public
    SubCode: Integer;
    Data: RawByteString;
    constructor Create(AIsRequest: Boolean; ADevId: Integer = 0;
      ATransactionId: Integer = 0); override;
    class function ClassFunctionCode: Integer; override;
    class function SubCodeOf(const AData: RawByteString): Integer; override;
    class function HasSubCode(Code: Integer): Boolean; override;
    class function CalculateSize(AIsRequest: Boolean;
      const AData: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const AData: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { 8, sub function 21: the statistics of Modbus Plus }
  TModbusPlusStatistics = class(TModbusDiagnostic)
  public
    { get, or clear them }
    Clear: Boolean;
    constructor Create(AIsRequest: Boolean; ADevId: Integer = 0;
      ATransactionId: Integer = 0); override;
    class function HasSubCode(Code: Integer): Boolean; override;
    class function CalculateSize(AIsRequest: Boolean;
      const AData: RawByteString): Integer; override;
    function Encode: RawByteString; override;
    function Decode(const AData: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { 11 }
  TModbusCommEventCounter = class(TModbusPdu)
  public
    { the device is free for the next request }
    Ready: Boolean;
    constructor Create(AIsRequest: Boolean; ADevId: Integer = 0;
      ATransactionId: Integer = 0); override;
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { 12 }
  TModbusCommEventLog = class(TModbusPdu)
  public
    Ready: Boolean;
    MessageCount, EventCount: Word;
    { a byte for each, the newest first }
    Events: RawByteString;
    constructor Create(AIsRequest: Boolean; ADevId: Integer = 0;
      ATransactionId: Integer = 0); override;
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { 17 }
  TModbusReportDeviceId = class(TModbusPdu)
  public
    Identifier: RawByteString;
    { the device runs }
    Running: Boolean;
    constructor Create(AIsRequest: Boolean; ADevId: Integer = 0;
      ATransactionId: Integer = 0); override;
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { FileRecord: RecordLength counts registers }
  TModbusFileRecord = record
    FileNumber, RecordNumber, RecordLength: Integer;
    Data: RawByteString;
  end;
  TModbusFileRecords = array of TModbusFileRecord;

  { 20. A server answers with a text and no real records, as pymodbus. }
  TModbusReadFileRecord = class(TModbusPdu)
  public
    Records: TModbusFileRecords;
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { 21. A server only says that it is done, as pymodbus. }
  TModbusWriteFileRecord = class(TModbusReadFileRecord)
  public
    class function ClassFunctionCode: Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
  end;

  { 24. A server answers with 0, 1, 2, 3, as pymodbus. }
  TModbusReadFifoQueue = class(TModbusPdu)
  public
    Values: TModbusRegisters;
    constructor Create(AIsRequest: Boolean; ADevId: Integer = 0;
      ATransactionId: Integer = 0); override;
    class function ClassFunctionCode: Integer; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { an object of a device identification }
  TModbusObject = record
    Id: Integer;
    Value: RawByteString;
  end;
  TModbusObjects = array of TModbusObject;

  { 43, sub function 14 }
  TModbusReadDeviceInformation = class(TModbusPdu)
  private
    FSpaceLeft: Integer;
    procedure Append(Id: Integer; const Value: RawByteString);
  public
    ReadCode, ObjectId: Integer;
    { in the order of the message; an id may be there more than once }
    Information: TModbusObjects;
    NumberOfObjects, Conformity, NextObjectId: Integer;
    { there are more objects, to be asked for from NextObjectId on }
    MoreFollows: Boolean;
    constructor Create(AIsRequest: Boolean; ADevId: Integer = 0;
      ATransactionId: Integer = 0); override;
    class function ClassFunctionCode: Integer; override;
    class function SubCodeOf(const Data: RawByteString): Integer; override;
    class function HasSubCode(Code: Integer): Boolean; override;
    class function CalculateSize(AIsRequest: Boolean;
      const Data: RawByteString): Integer; override;
    function PyName: string; override;
    function Encode: RawByteString; override;
    function Decode(const Data: RawByteString): string; override;
    function BuildResponse(Store: TModbusStore): TModbusPdu; override;
    function ToString: string; override;
  end;

  { ---- frames ---- }

  TModbusFramerType = (ftSocket, ftRtu, ftAscii);

  TModbusControlFunc = function(DevId: Integer): TModbusControl of object;

  { FramerBase }
  TModbusFramer = class
  private
    FIsRequest: Boolean;
    FControl: TModbusControlFunc;
  public
    { AIsRequest: this side reads requests, that is, it is a server.
      AControl gives the delimiter of ASCII; nil for the usual one. }
    constructor Create(AIsRequest: Boolean;
      AControl: TModbusControlFunc = nil);
    { Takes a frame from the start of Data. The function gives how many
      bytes it used or skipped, 0 to wait for more; Payload is '' if there
      was no whole frame. }
    function DecodeFrame(const Data: RawByteString; out DevId, Tid: Integer;
      out Payload: RawByteString): Integer; virtual; abstract;
    function EncodeFrame(const Payload: RawByteString; Tid: Integer):
      RawByteString; virtual; abstract;
    function NextTransactionId(Tid: Integer): Integer; virtual;
    class function MaxSize: Integer; virtual;
    function BuildFrame(Pdu: TModbusPdu): RawByteString;
    { The next message in Data, or nil. Frames of other devices and
      transactions are left out, unless the expected number is 0. Raises
      EModbusIOError for a message of an unknown kind. The caller frees
      Pdu. }
    function HandleFrame(const Data: RawByteString; ExpectedDevId,
      ExpectedTid: Integer; out Pdu: TModbusPdu): Integer;
    property IsRequest: Boolean read FIsRequest;
  end;

  { Modbus TCP }
  TModbusSocketFramer = class(TModbusFramer)
  public
    function DecodeFrame(const Data: RawByteString; out DevId, Tid: Integer;
      out Payload: RawByteString): Integer; override;
    function EncodeFrame(const Payload: RawByteString; Tid: Integer):
      RawByteString; override;
    function NextTransactionId(Tid: Integer): Integer; override;
  end;

  TModbusRtuFramer = class(TModbusFramer)
  public
    function DecodeFrame(const Data: RawByteString; out DevId, Tid: Integer;
      out Payload: RawByteString): Integer; override;
    function EncodeFrame(const Payload: RawByteString; Tid: Integer):
      RawByteString; override;
    { with the bytes in the order in which they are sent }
    class function ComputeCrc(const Data: RawByteString): Word;
  end;

  TModbusAsciiFramer = class(TModbusFramer)
  private
    function Delimiter(DevId: Integer): Char;
  public
    function DecodeFrame(const Data: RawByteString; out DevId, Tid: Integer;
      out Payload: RawByteString): Integer; override;
    function EncodeFrame(const Payload: RawByteString; Tid: Integer):
      RawByteString; override;
    class function MaxSize: Integer; override;
    class function ComputeLrc(const Data: RawByteString): Byte;
  end;

  { ---- values in registers ---- }

  { DATATYPE of the client and DataType of the simulator }
  TModbusDataType = (mdInvalid, mdInt16, mdUInt16, mdInt32, mdUInt32,
    mdInt64, mdUInt64, mdFloat32, mdFloat64, mdText, mdBits, mdRegisters);
  { which word of a value of several registers comes first }
  TModbusWordOrder = (woBig, woLittle);

function MakeFramer(Kind: TModbusFramerType; IsRequest: Boolean;
  Control: TModbusControlFunc = nil): TModbusFramer;

{ DefinePDU.add: a class for a function code that is not known here. A new
  class goes before an older one for the same function. }
procedure RegisterPdu(PduClass: TModbusPduClass);
{ DefinePDU.lookupPduClass; nil for none }
function LookupPdu(const Data: RawByteString): TModbusPduClass;

{ 'ILLEGAL_ADDRESS' }
function ExceptionCodeName(Code: Integer): string;

{ a record to read, Length in registers }
function FileRecordToRead(FileNumber, RecordNumber, Length: Integer):
  TModbusFileRecord;
{ a record to write; the bytes must be an even number }
function FileRecordToWrite(FileNumber, RecordNumber: Integer;
  const Data: RawByteString): TModbusFileRecord;

{ the bytes of the event log }
function RemoteReceiveEvent(Overrun, Listen, Broadcast: Boolean): Byte;
function RemoteSendEvent(Read, DeviceAbort, DeviceBusy, DeviceNak,
  WriteTimeout, Listen: Boolean): Byte;

{ pack_bitstring and unpack_bitstring: the first bit is the lowest one of
  the first byte }
function PackBits(const Bits: array of Boolean; AlignByte: Boolean = True):
  RawByteString;
function UnpackBits(const Data: RawByteString): TModbusBits;

{ convert_to_registers. The number of registers comes from DataType, which
  must be one of whole numbers for Int..., of floats for Float.... A value
  of mdUInt64 above the range of Int64 is given as Int64(Value). }
function IntToRegisters(Value: Int64; DataType: TModbusDataType;
  WordOrder: TModbusWordOrder = woBig): TModbusRegisters;
function IntsToRegisters(const Values: array of Int64;
  DataType: TModbusDataType; WordOrder: TModbusWordOrder = woBig):
  TModbusRegisters;
function FloatToRegisters(const Value: Double;
  DataType: TModbusDataType = mdFloat32; WordOrder: TModbusWordOrder = woBig):
  TModbusRegisters;
function FloatsToRegisters(const Values: array of Double;
  DataType: TModbusDataType = mdFloat32; WordOrder: TModbusWordOrder = woBig):
  TModbusRegisters;
function TextToRegisters(const Value: RawByteString;
  WordOrder: TModbusWordOrder = woBig): TModbusRegisters;
function BitsToRegisters(const Values: array of Boolean;
  WordOrder: TModbusWordOrder = woBig): TModbusRegisters;

{ convert_from_registers. The functions for one value want exactly its
  registers. QWord(RegistersToInt(...)) is a value of mdUInt64. The first
  bit of RegistersToBits is the lowest one of the high byte, as in
  pymodbus. }
function RegistersToInt(const Registers: array of Word;
  DataType: TModbusDataType; WordOrder: TModbusWordOrder = woBig): Int64;
function RegistersToInts(const Registers: array of Word;
  DataType: TModbusDataType; WordOrder: TModbusWordOrder = woBig):
  TInt64Array;
function RegistersToFloat(const Registers: array of Word;
  DataType: TModbusDataType = mdFloat32; WordOrder: TModbusWordOrder = woBig):
  Double;
function RegistersToFloats(const Registers: array of Word;
  DataType: TModbusDataType = mdFloat32; WordOrder: TModbusWordOrder = woBig):
  TDoubleArray;
{ without the zero bytes at the end }
function RegistersToText(const Registers: array of Word;
  WordOrder: TModbusWordOrder = woBig): RawByteString;
function RegistersToBits(const Registers: array of Word;
  WordOrder: TModbusWordOrder = woBig): TModbusBits;

implementation

uses
  Math;

const
  STATUS_WAITING = $FFFF;
  STATUS_READY = $0000;
  STATUS_ON = $FF00;
  STATUS_OFF = $0000;
  GET_STATISTICS = 3;
  CLEAR_STATISTICS = 4;
  MAX_TRANSACTION_ID = 65535;

{ ---- Errors ---- }

constructor EModbusError.CreateKind(const Category, Text: string);
begin
  inherited Create('Modbus Error: [' + Category + '] ' + Text);
end;

function EModbusError.PyName: string;
begin
  Result := 'ModbusException';
end;

constructor EModbusIOError.Create(const Text: string;
  AFunctionCode: Integer; ATransactionId: Integer; ADevId: Integer;
  AUsedLen: Integer);
begin
  inherited CreateKind('Input/Output', Text);
  if AFunctionCode < $80 then
    AFunctionCode := AFunctionCode + $80;
  FunctionCode := AFunctionCode;
  TransactionId := ATransactionId;
  DevId := ADevId;
  UsedLen := AUsedLen;
end;

function EModbusIOError.PyName: string;
begin
  Result := 'ModbusIOException';
end;

constructor EModbusParameter.Create(const Text: string);
begin
  inherited CreateKind('Invalid Parameter', Text);
end;

function EModbusParameter.PyName: string;
begin
  Result := 'ParameterException';
end;

constructor EModbusNoSuchId.Create(const Text: string);
begin
  inherited CreateKind('No Such id', Text);
end;

function EModbusNoSuchId.PyName: string;
begin
  Result := 'NoSuchIdException';
end;

constructor EModbusConnection.Create(const Text: string);
begin
  inherited CreateKind('Connection', Text);
end;

function EModbusConnection.PyName: string;
begin
  Result := 'ConnectionException';
end;

{ ---- Bytes ---- }

{ struct.pack of a B and an H, with its check of the range }
function U8(Value: Integer): RawByteString;
begin
  if (Value < 0) or (Value > $FF) then
    raise EModbusParameter.Create(SysUtils.Format(
      '%d does not fit into a byte', [Value]));
  Result := Chr(Value);
end;

function U16(Value: Integer): RawByteString;
begin
  if (Value < 0) or (Value > $FFFF) then
    raise EModbusParameter.Create(SysUtils.Format(
      '%d does not fit into a register', [Value]));
  Result := Chr(Value shr 8) + Chr(Value and $FF);
end;

{ the byte and the word at a place, which counts from 0 as in Python }
function ByteAt(const Data: RawByteString; Index: Integer): Integer;
begin
  if (Index < 0) or (Index >= Length(Data)) then
    raise EModbusIOError.Create('Message is too short');
  Result := Ord(Data[Index + 1]);
end;

function WordAt(const Data: RawByteString; Index: Integer): Integer;
begin
  Result := ByteAt(Data, Index) shl 8 or ByteAt(Data, Index + 1);
end;

{ data[Start:Stop] and data[Start:] }
function Slice(const Data: RawByteString; Start: Integer;
  Stop: Integer = MaxInt): RawByteString;
begin
  if Stop > Length(Data) then
    Stop := Length(Data);
  if Start >= Stop then
    Exit('');
  Result := System.Copy(Data, Start + 1, Stop - Start);
end;

function WordsIn(const Data: RawByteString; Start: Integer):
  TModbusRegisters;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Max(0, Length(Data) - Start) div 2);
  for I := 0 to High(Result) do
    Result[I] := WordAt(Data, Start + 2 * I);
end;

function WordsToBytes(const Values: array of Word): RawByteString;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, 2 * Length(Values));
  for I := 0 to High(Values) do
  begin
    Result[2 * I + 1] := Chr(Values[I] shr 8);
    Result[2 * I + 2] := Chr(Values[I] and $FF);
  end;
end;

{ repr() of bytes }
function BytesRepr(const Data: RawByteString): string;
var
  Quote, C: Char;
begin
  Quote := '''';
  if (Pos('''', Data) > 0) and (Pos('"', Data) = 0) then
    Quote := '"';
  Result := 'b' + Quote;
  for C in Data do
    case C of
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      '\': Result := Result + '\\';
    else
      if C = Quote then
        Result := Result + '\' + C
      else if (C < ' ') or (C > '~') then
        Result := Result + '\x' + LowerCase(IntToHex(Ord(C), 2))
      else
        Result := Result + C;
    end;
  Result := Result + Quote;
end;

function PyBool(Value: Boolean): string;
begin
  if Value then
    Result := 'True'
  else
    Result := 'False';
end;

function BitsRepr(const Values: TModbusBits): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(Values) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PyBool(Values[I]);
  end;
  Result := Result + ']';
end;

function RegistersRepr(const Values: TModbusRegisters): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(Values) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + IntToStr(Values[I]);
  end;
  Result := Result + ']';
end;

function PackBits(const Bits: array of Boolean; AlignByte: Boolean):
  RawByteString;
var
  I, Size: Integer;
begin
  Size := (Length(Bits) + 7) div 8;
  if (not AlignByte) and Odd(Size) then
    Inc(Size);
  Result := StringOfChar(#0, Size);
  for I := 0 to High(Bits) do
    if Bits[I] then
      Result[I div 8 + 1] := Chr(Ord(Result[I div 8 + 1])
        or (1 shl (I mod 8)));
end;

function UnpackBits(const Data: RawByteString): TModbusBits;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, 8 * Length(Data));
  for I := 0 to High(Result) do
    Result[I] := Odd(Ord(Data[I div 8 + 1]) shr (I mod 8));
end;

{ ---- Device ---- }

constructor TModbusControl.Create;
begin
  inherited Create;
  Delimiter := #10;
end;

function TModbusControl.GetIdentity(Id: Integer): string;
begin
  if (Id < 0) or (Id > 255) then
    Exit('');
  Result := FIdentity[Id];
end;

procedure TModbusControl.SetIdentity(Id: Integer; const Value: string);
begin
  if ((Id >= 0) and (Id <= 6)) or ((Id >= $80) and (Id <= $FF)) then
    FIdentity[Id] := Value;
end;

function TModbusControl.Summary: Integer;
var
  C: TModbusCounter;
begin
  Result := 0;
  for C := mcBusMessage to mcBusCharacterOverrun do
    if Counters[C] <> 0 then
      Result := Result or (1 shl Ord(C));
end;

procedure TModbusControl.AddEvent(Event: Byte);
begin
  FEvents := System.Copy(Chr(Event) + FEvents, 1, 64);
  Inc(Counters[mcEvents]);
end;

procedure TModbusControl.ClearEvents;
begin
  FEvents := '';
end;

procedure TModbusControl.Reset;
begin
  FEvents := '';
  FillChar(Counters, SizeOf(Counters), 0);
  FillChar(Diagnostic, SizeOf(Diagnostic), 0);
end;

function TModbusControl.Identification(ReadCode, ObjectId: Integer):
  TIntArray;

  procedure Take(First, Last: Integer);
  var
    I: Integer;
  begin
    for I := First to Last do
      if ((I < 7) or (I >= $80)) and (Identity[I] <> '') then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := I;
      end;
  end;

begin
  Result := nil;
  case ReadCode of
    MB_INFO_BASIC:
      if ObjectId < 3 then
        Take(ObjectId, 2)
      else
        Take(0, 2);
    MB_INFO_REGULAR:
      if Identity[ObjectId] <> '' then
        Take(ObjectId, 6)
      else
        Take(0, 6);
    MB_INFO_EXTENDED:
      if Identity[ObjectId] <> '' then
        Take(ObjectId, 255)
      else
        Take(0, 255);
  else
    begin
      SetLength(Result, 1);
      Result[0] := ObjectId;
    end;
  end;
end;

function RemoteReceiveEvent(Overrun, Listen, Broadcast: Boolean): Byte;
begin
  Result := $80 or Ord(Overrun) shl 4 or Ord(Listen) shl 5
    or Ord(Broadcast) shl 6;
end;

function RemoteSendEvent(Read, DeviceAbort, DeviceBusy, DeviceNak,
  WriteTimeout, Listen: Boolean): Byte;
begin
  Result := $40 or Ord(Read) or Ord(DeviceAbort) shl 1
    or Ord(DeviceBusy) shl 2 or Ord(DeviceNak) shl 3
    or Ord(WriteTimeout) shl 4 or Ord(Listen) shl 5;
end;

procedure TModbusStore.Enter;
begin
end;

procedure TModbusStore.Leave;
begin
end;

{ ---- ModbusPdu ---- }

constructor TModbusPdu.Create(AIsRequest: Boolean; ADevId: Integer;
  ATransactionId: Integer);
begin
  inherited Create;
  FFunctionCode := ClassFunctionCode;
  IsRequest := AIsRequest;
  DevId := ADevId;
  TransactionId := ATransactionId;
  Address := -1;
  Count := -1;
  if (DevId < 0) or (DevId > 255) then
    RaiseError(SysUtils.Format('Invalid device id(%d)', [DevId]));
  if (TransactionId < 0) or (TransactionId > MAX_TRANSACTION_ID) then
    RaiseError(SysUtils.Format('Invalid transaction id(%d)',
      [TransactionId]));
end;

class function TModbusPdu.ClassFunctionCode: Integer;
begin
  Result := -1;
end;

class function TModbusPdu.SubCodeOf(const Data: RawByteString): Integer;
begin
  Result := -1;
end;

class function TModbusPdu.HasSubCode(Code: Integer): Boolean;
begin
  Result := False;
end;

class function TModbusPdu.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  Result := 2;
end;

function TModbusPdu.PyName: string;
begin
  Result := ClassName;
end;

function TModbusPdu.IsError: Boolean;
begin
  Result := False;
end;

procedure TModbusPdu.RaiseError(const Text: string);
begin
  raise EModbusIOError.Create(Text, Max(0, FFunctionCode), TransactionId,
    DevId);
end;

function TModbusPdu.Preamble: RawByteString;
begin
  Result := U8(DevId) + U8(FFunctionCode);
end;

function TModbusPdu.Encode: RawByteString;
begin
  Result := '';
end;

function TModbusPdu.Decode(const Data: RawByteString): string;
begin
  DevId := ByteAt(Data, 0);
  FFunctionCode := ByteAt(Data, 1);
  Result := '';
end;

function TModbusPdu.BuildResponse(Store: TModbusStore): TModbusPdu;
begin
  Result := RespondError(MB_DEVICE_BUSY);
end;

function TModbusPdu.RespondError(Code: Integer): TModbusPdu;
begin
  Result := TModbusException.CreateError(DevId, FFunctionCode, Code,
    TransactionId);
end;

function TModbusPdu.ToString: string;
const
  KIND: array[Boolean] of string = ('response', 'request');
begin
  Result := SysUtils.Format(
    '%s-%s (dev_id=%d, function_code=%d, transaction_id=%d)',
    [PyName, KIND[IsRequest], DevId, FFunctionCode, TransactionId]);
end;

{ ---- PDUexception ---- }

constructor TModbusException.CreateError(ADevId, AFunctionCode,
  ACode: Integer; ATransactionId: Integer);
begin
  Create(False, ADevId, ATransactionId);
  FFunctionCode := AFunctionCode or $80;
  ExceptionCode := ACode;
end;

class function TModbusException.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  if Length(Data) < 3 then
    Result := 0
  else
    Result := 3;
end;

function TModbusException.PyName: string;
begin
  Result := 'PDUexception';
end;

function TModbusException.IsError: Boolean;
begin
  Result := True;
end;

function TModbusException.Encode: RawByteString;
begin
  Result := Preamble + U8(ExceptionCode);
end;

function TModbusException.Decode(const Data: RawByteString): string;
begin
  FFunctionCode := ByteAt(Data, 1);
  ExceptionCode := ByteAt(Data, 2);
  Result := '';
end;

function TModbusException.BuildResponse(Store: TModbusStore): TModbusPdu;
begin
  Result := Self;
end;

function TModbusException.ToString: string;
begin
  Result := inherited ToString + ', exception_code='
    + IntToStr(ExceptionCode);
end;

function ExceptionCodeName(Code: Integer): string;
begin
  case Code of
    MB_ILLEGAL_FUNCTION: Result := 'ILLEGAL_FUNCTION';
    MB_ILLEGAL_ADDRESS: Result := 'ILLEGAL_ADDRESS';
    MB_ILLEGAL_VALUE: Result := 'ILLEGAL_VALUE';
    MB_DEVICE_FAILURE: Result := 'DEVICE_FAILURE';
    MB_ACKNOWLEDGE: Result := 'ACKNOWLEDGE';
    MB_DEVICE_BUSY: Result := 'DEVICE_BUSY';
    MB_NEGATIVE_ACKNOWLEDGE: Result := 'NEGATIVE_ACKNOWLEDGE';
    MB_MEMORY_PARITY_ERROR: Result := 'MEMORY_PARITY_ERROR';
    MB_GATEWAY_PATH_UNAVAILABLE: Result := 'GATEWAY_PATH_UNAVAILABLE';
    MB_GATEWAY_NO_RESPONSE: Result := 'GATEWAY_NO_RESPONSE';
  else
    Result := 'code ' + IntToStr(Code);
  end;
end;

{ ---- data_message.py: bits ---- }

{ the size of a message with a fixed one }
function Fixed(const Data: RawByteString; Size: Integer): Integer;
begin
  if Length(Data) < Size then
    Result := 0
  else
    Result := Size;
end;

{ the size of a message whose byte at Index counts the bytes behind it }
function Counted(const Data: RawByteString; Index: Integer): Integer;
begin
  Result := 0;
  if Length(Data) > Index then
    Result := Fixed(Data, ByteAt(Data, Index) + Index + 1);
end;

class function TModbusReadCoils.MaxCount: Integer;
begin
  Result := 2000;
end;

class function TModbusReadCoils.ClassFunctionCode: Integer;
begin
  Result := 1;
end;

function TModbusReadCoils.PyName: string;
begin
  Result := 'PDUreadCoils';
end;

procedure TModbusReadCoils.SetBits(const Values: array of Boolean);
var
  I: Integer;
begin
  SetLength(Bits, Length(Values));
  for I := 0 to High(Values) do
    Bits[I] := Values[I];
  Count := Length(Values);
end;

function TModbusReadCoils.Verify: string;
begin
  Result := '';
  if (Count < 1) or (Count > MaxCount) then
    Result := SysUtils.Format('Invalid count(%d)', [Count])
  else if IsRequest and ((Address < 0) or (Address > 65535)) then
    Result := SysUtils.Format('Invalid address(%d)', [Address]);
end;

class function TModbusReadCoils.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  if Length(Data) < 4 then
    Result := 0
  else if AIsRequest then
    Result := Fixed(Data, 6)
  else
    Result := Counted(Data, 2);
end;

function TModbusReadCoils.Encode: RawByteString;
var
  Wrong: string;
  Packed_: RawByteString;
begin
  Wrong := Verify;
  if Wrong <> '' then
    RaiseError(Wrong);
  if IsRequest then
    Exit(Preamble + U16(Address) + U16(Count));
  Packed_ := PackBits(Bits);
  Result := Preamble + U8(Length(Packed_)) + Packed_;
end;

function TModbusReadCoils.Decode(const Data: RawByteString): string;
var
  ByteCount: Integer;
begin
  if IsRequest then
  begin
    Address := WordAt(Data, 2);
    Count := WordAt(Data, 4);
  end
  else
  begin
    ByteCount := ByteAt(Data, 2);
    Bits := UnpackBits(Slice(Data, 3));
    Count := Length(Bits);
    if Count <> ByteCount * 8 then
      Exit(SysUtils.Format('byte_count(%d) * 8 not identical to count(%d)',
        [ByteCount, Count]));
  end;
  Result := Verify;
end;

function TModbusReadCoils.BuildResponse(Store: TModbusStore): TModbusPdu;
var
  Values: TModbusBits;
  Code: Integer;
begin
  Code := Store.ReadBits(DevId, FFunctionCode, Address, Count, Values);
  if Code <> 0 then
    Exit(RespondError(Code));
  IsRequest := False;
  Bits := Values;
  Result := Self;
end;

function TModbusReadCoils.ToString: string;
begin
  Result := inherited ToString + SysUtils.Format(
    ', address=%d, count=%d, bits=%s', [Address, Count, BitsRepr(Bits)]);
end;

class function TModbusReadDiscreteInputs.ClassFunctionCode: Integer;
begin
  Result := 2;
end;

function TModbusReadDiscreteInputs.PyName: string;
begin
  Result := 'PDUreadDiscreteInputs';
end;

class function TModbusWriteSingleCoil.MaxCount: Integer;
begin
  Result := 1;
end;

class function TModbusWriteSingleCoil.ClassFunctionCode: Integer;
begin
  Result := 5;
end;

function TModbusWriteSingleCoil.PyName: string;
begin
  Result := 'PDUwriteSingleCoil';
end;

function TModbusWriteSingleCoil.Verify: string;
begin
  Result := inherited Verify;
  if (Result = '') and (Length(Bits) <> 1) then
    Result := 'Invalid bits(' + BitsRepr(Bits) + ')';
end;

class function TModbusWriteSingleCoil.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  Result := Fixed(Data, 6);
end;

function TModbusWriteSingleCoil.Encode: RawByteString;
var
  Wrong: string;
begin
  Wrong := Verify;
  if Wrong <> '' then
    RaiseError(Wrong);
  Result := Preamble + U16(Address);
  if Bits[0] then
    Result := Result + U16(STATUS_ON)
  else
    Result := Result + U16(STATUS_OFF);
end;

function TModbusWriteSingleCoil.Decode(const Data: RawByteString): string;
var
  Value: Integer;
begin
  Address := WordAt(Data, 2);
  Value := WordAt(Data, 4);
  if (Value = STATUS_ON) or (Value = STATUS_OFF) then
    SetBits([Value = STATUS_ON])
  else
    SetBits([]);
  Result := Verify;
end;

function TModbusWriteSingleCoil.BuildResponse(Store: TModbusStore):
  TModbusPdu;
var
  Code: Integer;
begin
  if Bits = nil then
    Exit(RespondError(MB_ILLEGAL_VALUE));
  Code := Store.WriteBits(DevId, FFunctionCode, Address, Bits);
  if Code <> 0 then
    Exit(RespondError(Code));
  Result := inherited BuildResponse(Store);
end;

class function TModbusWriteMultipleCoils.MaxCount: Integer;
begin
  Result := 1968;
end;

class function TModbusWriteMultipleCoils.ClassFunctionCode: Integer;
begin
  Result := 15;
end;

function TModbusWriteMultipleCoils.PyName: string;
begin
  Result := 'PDUwriteMultipleCoils';
end;

class function TModbusWriteMultipleCoils.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  if AIsRequest then
    Result := Counted(Data, 6)
  else
    Result := Fixed(Data, 6);
end;

function TModbusWriteMultipleCoils.Encode: RawByteString;
var
  Wrong: string;
begin
  Wrong := Verify;
  if Wrong <> '' then
    RaiseError(Wrong);
  Result := Preamble + U16(Address) + U16(Count);
  if IsRequest then
    Result := Result + U8((Count + 7) div 8) + PackBits(Bits);
end;

function TModbusWriteMultipleCoils.Decode(const Data: RawByteString):
  string;
var
  ByteCount: Integer;
begin
  Address := WordAt(Data, 2);
  Count := WordAt(Data, 4);
  if IsRequest then
  begin
    ByteCount := ByteAt(Data, 6);
    Bits := UnpackBits(Slice(Data, 7));
    if Length(Bits) > Count then
      SetLength(Bits, Count);
    if (Count + 7) div 8 <> ByteCount then
      Exit(SysUtils.Format('byte_count(%d) not identical to count(%d)',
        [ByteCount, Count]));
  end;
  Result := Verify;
end;

function TModbusWriteMultipleCoils.BuildResponse(Store: TModbusStore):
  TModbusPdu;
var
  Code: Integer;
begin
  Code := Store.WriteBits(DevId, FFunctionCode, Address, Bits);
  if Code <> 0 then
    Exit(RespondError(Code));
  Result := inherited BuildResponse(Store);
end;

{ ---- data_message.py: registers ---- }

class function TModbusReadHoldingRegisters.MaxCount: Integer;
begin
  Result := 125;
end;

class function TModbusReadHoldingRegisters.ClassFunctionCode: Integer;
begin
  Result := 3;
end;

function TModbusReadHoldingRegisters.PyName: string;
begin
  Result := 'PDUreadHoldingRegisters';
end;

procedure TModbusReadHoldingRegisters.SetRegisters(
  const Values: array of Word);
var
  I: Integer;
begin
  SetLength(Registers, Length(Values));
  for I := 0 to High(Values) do
    Registers[I] := Values[I];
  Count := Length(Values);
end;

function TModbusReadHoldingRegisters.Verify: string;
begin
  Result := '';
  if (Count < 1) or (Count > MaxCount) then
    Result := SysUtils.Format('Invalid count(%d)', [Count])
  else if IsRequest and ((Address < 0) or (Address > 65535)) then
    Result := SysUtils.Format('Invalid address(%d)', [Address]);
end;

class function TModbusReadHoldingRegisters.CalculateSize(
  AIsRequest: Boolean; const Data: RawByteString): Integer;
begin
  if Length(Data) < 5 then
    Result := 0
  else if AIsRequest then
    Result := Fixed(Data, 6)
  else
    Result := Counted(Data, 2);
end;

function TModbusReadHoldingRegisters.Encode: RawByteString;
var
  Wrong: string;
begin
  Wrong := Verify;
  if Wrong <> '' then
    RaiseError(Wrong);
  if IsRequest then
    Result := Preamble + U16(Address) + U16(Count)
  else
    Result := Preamble + U8(2 * Length(Registers))
      + WordsToBytes(Registers);
end;

{ registers behind the byte that counts them }
function CountedWords(const Data: RawByteString; out Values:
  TModbusRegisters): string;
var
  ByteCount: Integer;
begin
  Values := nil;
  ByteCount := ByteAt(Data, 2);
  if ByteCount + 3 <> Length(Data) then
    Exit(SysUtils.Format('byte_count %d > length of packet %d',
      [ByteCount, Length(Data)]));
  if Odd(ByteCount) then
    Exit(SysUtils.Format('byte_count %d is not a multiple of 2',
      [ByteCount]));
  Values := WordsIn(Data, 3);
  Result := '';
end;

function TModbusReadHoldingRegisters.Decode(const Data: RawByteString):
  string;
var
  Values: TModbusRegisters;
begin
  if IsRequest then
  begin
    Address := WordAt(Data, 2);
    Count := WordAt(Data, 4);
  end
  else
  begin
    Result := CountedWords(Data, Values);
    if Result <> '' then
      Exit;
    Registers := Values;
    Count := Length(Registers);
  end;
  Result := Verify;
end;

function TModbusReadHoldingRegisters.BuildResponse(Store: TModbusStore):
  TModbusPdu;
var
  Values: TModbusRegisters;
  Code: Integer;
begin
  Code := Store.ReadRegisters(DevId, FFunctionCode, Address, Count, Values);
  if Code <> 0 then
    Exit(RespondError(Code));
  IsRequest := False;
  Registers := Values;
  Result := Self;
end;

function TModbusReadHoldingRegisters.ToString: string;
begin
  Result := inherited ToString + SysUtils.Format(
    ', address=%d, count=%d, registers=%s', [Address, Count,
    RegistersRepr(Registers)]);
end;

class function TModbusReadInputRegisters.ClassFunctionCode: Integer;
begin
  Result := 4;
end;

function TModbusReadInputRegisters.PyName: string;
begin
  Result := 'PDUreadInputRegisters';
end;

class function TModbusWriteSingleRegister.MaxCount: Integer;
begin
  Result := 1;
end;

class function TModbusWriteSingleRegister.ClassFunctionCode: Integer;
begin
  Result := 6;
end;

function TModbusWriteSingleRegister.PyName: string;
begin
  Result := 'PDUwriteSingleRegister';
end;

function TModbusWriteSingleRegister.Verify: string;
begin
  Result := inherited Verify;
  if (Result = '') and (Length(Registers) <> 1) then
    Result := 'Invalid registers(' + RegistersRepr(Registers) + ')';
end;

class function TModbusWriteSingleRegister.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  Result := Fixed(Data, 6);
end;

function TModbusWriteSingleRegister.Encode: RawByteString;
var
  Wrong: string;
begin
  Wrong := Verify;
  if Wrong <> '' then
    RaiseError(Wrong);
  Result := Preamble + U16(Address) + U16(Registers[0]);
end;

function TModbusWriteSingleRegister.Decode(const Data: RawByteString):
  string;
begin
  Address := WordAt(Data, 2);
  SetRegisters([WordAt(Data, 4)]);
  Result := Verify;
end;

function TModbusWriteSingleRegister.BuildResponse(Store: TModbusStore):
  TModbusPdu;
var
  Code: Integer;
begin
  Code := Store.WriteRegisters(DevId, FFunctionCode, Address, Registers);
  if Code <> 0 then
    Exit(RespondError(Code));
  Result := inherited BuildResponse(Store);
end;

class function TModbusWriteMultipleRegisters.MaxCount: Integer;
begin
  Result := 123;
end;

class function TModbusWriteMultipleRegisters.ClassFunctionCode: Integer;
begin
  Result := 16;
end;

function TModbusWriteMultipleRegisters.PyName: string;
begin
  Result := 'PDUwriteMultipleRegisters';
end;

function TModbusWriteMultipleRegisters.Verify: string;
begin
  Result := inherited Verify;
  if (Result = '') and IsRequest and (Length(Registers) <> Count) then
    Result := 'Invalid registers(' + RegistersRepr(Registers) + ')';
end;

class function TModbusWriteMultipleRegisters.CalculateSize(
  AIsRequest: Boolean; const Data: RawByteString): Integer;
begin
  if AIsRequest then
    Result := Counted(Data, 6)
  else
    Result := Fixed(Data, 6);
end;

function TModbusWriteMultipleRegisters.Encode: RawByteString;
var
  Wrong: string;
begin
  Wrong := Verify;
  if Wrong <> '' then
    RaiseError(Wrong);
  Result := Preamble + U16(Address) + U16(Count);
  if IsRequest then
    Result := Result + U8(Count * 2) + WordsToBytes(Registers);
end;

function TModbusWriteMultipleRegisters.Decode(const Data: RawByteString):
  string;
var
  ByteCount: Integer;
begin
  Address := WordAt(Data, 2);
  Count := WordAt(Data, 4);
  if IsRequest then
  begin
    ByteCount := ByteAt(Data, 6);
    if Length(Data) < ByteCount + 7 then
      Exit(SysUtils.Format('byte_count(%d) larger than packet)',
        [ByteCount]));
    if Odd(ByteCount) then
      Exit(SysUtils.Format('byte_count %d is not a multiple of 2',
        [ByteCount]));
    Registers := WordsIn(Data, 7);
    if Count * 2 <> ByteCount then
      Exit(SysUtils.Format('byte_count(%d) not identical to count(%d)',
        [ByteCount, Count]));
  end;
  Result := Verify;
end;

function TModbusWriteMultipleRegisters.BuildResponse(Store: TModbusStore):
  TModbusPdu;
var
  Code: Integer;
begin
  Code := Store.WriteRegisters(DevId, FFunctionCode, Address, Registers);
  if Code <> 0 then
    Exit(RespondError(Code));
  IsRequest := False;
  Result := Self;
end;

constructor TModbusMaskWriteRegister.Create(AIsRequest: Boolean;
  ADevId: Integer; ATransactionId: Integer);
begin
  inherited Create(AIsRequest, ADevId, ATransactionId);
  AndMask := $FFFF;
  Count := 1;
end;

class function TModbusMaskWriteRegister.MaxCount: Integer;
begin
  Result := 123;
end;

class function TModbusMaskWriteRegister.ClassFunctionCode: Integer;
begin
  Result := $16;
end;

function TModbusMaskWriteRegister.PyName: string;
begin
  Result := 'PDUmaskWriteRegister';
end;

class function TModbusMaskWriteRegister.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  Result := Fixed(Data, 8);
end;

function TModbusMaskWriteRegister.Encode: RawByteString;
var
  Wrong: string;
begin
  Wrong := Verify;
  if Wrong <> '' then
    RaiseError(Wrong);
  Result := Preamble + U16(Address) + U16(AndMask) + U16(OrMask);
end;

function TModbusMaskWriteRegister.Decode(const Data: RawByteString): string;
begin
  Address := WordAt(Data, 2);
  AndMask := WordAt(Data, 4);
  OrMask := WordAt(Data, 6);
  Count := 1;
  Result := Verify;
end;

function TModbusMaskWriteRegister.BuildResponse(Store: TModbusStore):
  TModbusPdu;
var
  Values: TModbusRegisters;
  Code: Integer;
begin
  Code := Store.ReadRegisters(DevId, FFunctionCode, Address, Count, Values);
  if Code <> 0 then
    Exit(RespondError(Code));
  Values[0] := (Values[0] and AndMask) or (OrMask and not AndMask);
  SetLength(Values, 1);
  Code := Store.WriteRegisters(DevId, FFunctionCode, Address, Values);
  if Code <> 0 then
    Exit(RespondError(Code));
  IsRequest := False;
  Result := Self;
end;

function TModbusMaskWriteRegister.ToString: string;
begin
  Result := inherited ToString + SysUtils.Format(
    ', and_mask=%d, or_mask=%d', [AndMask, OrMask]);
end;

constructor TModbusReadWriteRegisters.Create(AIsRequest: Boolean;
  ADevId: Integer; ATransactionId: Integer);
begin
  inherited Create(AIsRequest, ADevId, ATransactionId);
  WriteAddress := -1;
end;

class function TModbusReadWriteRegisters.ClassFunctionCode: Integer;
begin
  Result := 23;
end;

function TModbusReadWriteRegisters.PyName: string;
begin
  Result := 'PDUreadWriteMultipleRegisters';
end;

function TModbusReadWriteRegisters.Verify: string;
begin
  Result := inherited Verify;
  if (Result <> '') or not IsRequest then
    Exit;
  if (Length(Registers) < 1) or (Length(Registers) > 121) then
    Result := SysUtils.Format('Invalid write count(%d)',
      [Length(Registers)])
  else if (WriteAddress < 0) or (WriteAddress > 65535) then
    Result := SysUtils.Format('Invalid write_address(%d)', [WriteAddress]);
end;

class function TModbusReadWriteRegisters.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  if Length(Data) < 5 then
    Result := 0
  else if AIsRequest then
    Result := Counted(Data, 10)
  else
    Result := Counted(Data, 2);
end;

function TModbusReadWriteRegisters.Encode: RawByteString;
var
  Wrong: string;
begin
  Wrong := Verify;
  if Wrong <> '' then
    RaiseError(Wrong);
  Result := Preamble;
  if IsRequest then
    Result := Result + U16(Address) + U16(Count) + U16(WriteAddress)
      + U16(Length(Registers));
  Result := Result + U8(2 * Length(Registers)) + WordsToBytes(Registers);
end;

function TModbusReadWriteRegisters.Decode(const Data: RawByteString):
  string;
var
  WriteCount, ByteCount: Integer;
  Values: TModbusRegisters;
begin
  if IsRequest then
  begin
    Address := WordAt(Data, 2);
    Count := WordAt(Data, 4);
    WriteAddress := WordAt(Data, 6);
    WriteCount := WordAt(Data, 8);
    ByteCount := ByteAt(Data, 10);
    if ByteCount + 11 <> Length(Data) then
      Exit(SysUtils.Format('byte_count %d > length of packet %d',
        [ByteCount, Length(Data)]));
    if ByteCount <> WriteCount * 2 then
      Exit(SysUtils.Format('byte_count %d * 2 not identical to %d',
        [ByteCount, WriteCount]));
    Registers := WordsIn(Data, 11);
  end
  else
  begin
    Result := CountedWords(Data, Values);
    if Result <> '' then
      Exit;
    Registers := Values;
    Count := Length(Registers);
  end;
  Result := Verify;
end;

function TModbusReadWriteRegisters.BuildResponse(Store: TModbusStore):
  TModbusPdu;
var
  Code: Integer;
begin
  Code := Store.WriteRegisters(DevId, FFunctionCode, WriteAddress,
    Registers);
  if Code <> 0 then
    Exit(RespondError(Code));
  Result := inherited BuildResponse(Store);
end;

function TModbusReadWriteRegisters.ToString: string;
begin
  Result := inherited ToString + ', write_address='
    + IntToStr(WriteAddress);
end;

{ ---- diag_message.py ---- }

constructor TModbusDiagnostic.Create(AIsRequest: Boolean; ADevId: Integer;
  ATransactionId: Integer);
begin
  inherited Create(AIsRequest, ADevId, ATransactionId);
  Data := #0#0;
end;

class function TModbusDiagnostic.ClassFunctionCode: Integer;
begin
  Result := 8;
end;

class function TModbusDiagnostic.SubCodeOf(const AData: RawByteString):
  Integer;
begin
  { a message that is not all there may have only the first byte }
  if Length(AData) > 3 then
    Result := WordAt(AData, 2)
  else
    Result := ByteAt(AData, 2);
end;

class function TModbusDiagnostic.HasSubCode(Code: Integer): Boolean;
begin
  Result := Code in [$00..$04, $0A..$14];
end;

class function TModbusDiagnostic.CalculateSize(AIsRequest: Boolean;
  const AData: RawByteString): Integer;
begin
  Result := Fixed(AData, 6);
  { the data to be sent back has any length }
  if (Result > 0) and (WordAt(AData, 2) = MB_DIAG_QUERY_DATA) then
    Result := Length(AData);
end;

function TModbusDiagnostic.PyName: string;
begin
  case SubCode of
    $00: Result := 'PDUreturnQueryData';
    $01: Result := 'PDUrestartCommunicationsOption';
    $02: Result := 'PDUreturnDiagnosticRegister';
    $03: Result := 'PDUchangeAsciiInputDelimiter';
    $04: Result := 'PDUforceListenOnlyMode';
    $0A: Result := 'PDUclearCounters';
    $0B: Result := 'PDUreturnBusMessageCount';
    $0C: Result := 'PDUreturnBusCommunicationErrorCount';
    $0D: Result := 'PDUreturnBusExceptionErrorCount';
    $0E: Result := 'PDUreturnDeviceMessageCount';
    $0F: Result := 'PDUreturnDeviceNoResponseCount';
    $10: Result := 'PDUreturnDeviceNAKCount';
    $11: Result := 'PDUreturnDeviceBusyCount';
    $12: Result := 'PDUreturnDeviceBusCharacterOverrunCount';
    $13: Result := 'PDUreturnIopOverrunCount';
    $14: Result := 'PDUclearOverrunCount';
    $15: Result := 'PDUgetClearModbusPlus';
  else
    Result := 'PDUdiagnostic';
  end;
end;

function TModbusDiagnostic.Encode: RawByteString;
begin
  Result := Preamble + U16(SubCode) + Data;
end;

function TModbusDiagnostic.Decode(const AData: RawByteString): string;
begin
  SubCode := WordAt(AData, 2);
  Data := Slice(AData, 4);
  Result := '';
end;

function TModbusDiagnostic.BuildResponse(Store: TModbusStore): TModbusPdu;

  procedure Answer(Counter: TModbusCounter);
  begin
    Data := U16(Control.Counters[Counter] and $FFFF);
  end;

var
  I, Bits: Integer;
begin
  if Control = nil then
    Exit(RespondError(MB_DEVICE_FAILURE));
  IsRequest := False;
  case SubCode of
    MB_DIAG_REGISTER:
      begin
        Bits := 0;
        for I := 0 to 15 do
          if Control.Diagnostic[I] then
            Bits := Bits or (1 shl I);
        Data := U16(Bits);
      end;
    MB_DIAG_ASCII_DELIMITER: Control.Delimiter := Chr(ByteAt(Data, 0));
    MB_DIAG_LISTEN_ONLY: Control.ListenOnly := True;
    MB_DIAG_CLEAR_COUNTERS: Control.Reset;
    MB_DIAG_BUS_MESSAGES: Answer(mcBusMessage);
    MB_DIAG_BUS_ERRORS: Answer(mcBusCommunicationError);
    MB_DIAG_BUS_EXCEPTIONS: Answer(mcBusExceptionError);
    MB_DIAG_DEVICE_MESSAGES: Answer(mcDeviceMessage);
    MB_DIAG_DEVICE_NO_RESPONSE: Answer(mcDeviceNoResponse);
    MB_DIAG_DEVICE_NAK: Answer(mcDeviceNak);
    MB_DIAG_DEVICE_BUSY: Answer(mcDeviceBusy);
    MB_DIAG_CHARACTER_OVERRUNS, MB_DIAG_IOP_OVERRUNS:
      Answer(mcBusCharacterOverrun);
    MB_DIAG_CLEAR_OVERRUNS: Control.Counters[mcBusCharacterOverrun] := 0;
  end;
  Result := Self;
end;

function TModbusDiagnostic.ToString: string;
begin
  Result := inherited ToString + ', message=' + BytesRepr(Data);
end;

constructor TModbusPlusStatistics.Create(AIsRequest: Boolean;
  ADevId: Integer; ATransactionId: Integer);
begin
  inherited Create(AIsRequest, ADevId, ATransactionId);
  SubCode := MB_DIAG_MODBUS_PLUS;
end;

class function TModbusPlusStatistics.HasSubCode(Code: Integer): Boolean;
begin
  Result := Code = MB_DIAG_MODBUS_PLUS;
end;

class function TModbusPlusStatistics.CalculateSize(AIsRequest: Boolean;
  const AData: RawByteString): Integer;
begin
  Result := Fixed(AData, 6);
  if AIsRequest or (Result = 0)
    or (WordAt(AData, 4) = CLEAR_STATISTICS) then
    Exit;
  Result := Counted(AData, 7);
end;

function TModbusPlusStatistics.Encode: RawByteString;
begin
  Result := Preamble + U16(SubCode);
  if Clear then
    Result := Result + U16(CLEAR_STATISTICS)
  else
  begin
    Result := Result + U16(GET_STATISTICS);
    if not IsRequest then
      Result := Result + U16(Length(Data)) + Data;
  end;
end;

function TModbusPlusStatistics.Decode(const AData: RawByteString): string;
var
  Operation, ByteCount: Integer;
begin
  Result := '';
  SubCode := WordAt(AData, 2);
  Operation := WordAt(AData, 4);
  Clear := Operation = CLEAR_STATISTICS;
  if not (Clear or (Operation = GET_STATISTICS)) then
    Exit('getclear code illegal, only CLEAR_STATISTICS, GET_STATISTICS '
      + 'are allowed.');
  Data := '';
  if IsRequest or Clear then
    Exit;
  ByteCount := WordAt(AData, 6);
  if 8 + ByteCount <> Length(AData) then
    Exit(SysUtils.Format('Byte_count wrong  8 + %d != %d (length of '
      + 'message).', [ByteCount, Length(AData)]));
  Data := Slice(AData, 8);
end;

function TModbusPlusStatistics.BuildResponse(Store: TModbusStore):
  TModbusPdu;
begin
  if Control = nil then
    Exit(RespondError(MB_DEVICE_FAILURE));
  IsRequest := False;
  if Clear then
    FillChar(Control.PlusStatistics, SizeOf(Control.PlusStatistics), 0)
  else
    Data := WordsToBytes(Control.PlusStatistics);
  Result := Self;
end;

function TModbusPlusStatistics.ToString: string;
begin
  Result := inherited ToString + ', getclear=';
  if Clear then
    Result := Result + '0004'
  else
    Result := Result + '0003';
end;

{ ---- other_message.py ---- }

class function TModbusReadExceptionStatus.ClassFunctionCode: Integer;
begin
  Result := 7;
end;

function TModbusReadExceptionStatus.PyName: string;
begin
  Result := 'PDUreadExceptionStatus';
end;

class function TModbusReadExceptionStatus.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  if AIsRequest then
    Result := Fixed(Data, 2)
  else
    Result := Fixed(Data, 3);
end;

function TModbusReadExceptionStatus.Encode: RawByteString;
begin
  Result := Preamble;
  if not IsRequest then
    Result := Result + U8(Status);
end;

function TModbusReadExceptionStatus.Decode(const Data: RawByteString):
  string;
begin
  if not IsRequest then
    Status := ByteAt(Data, 2);
  Result := '';
end;

function TModbusReadExceptionStatus.BuildResponse(Store: TModbusStore):
  TModbusPdu;
begin
  if Control = nil then
    Exit(RespondError(MB_DEVICE_FAILURE));
  Status := Control.Summary;
  IsRequest := False;
  Result := Self;
end;

function TModbusReadExceptionStatus.ToString: string;
begin
  Result := inherited ToString + ', status=' + IntToStr(Status);
end;

function StatusWord(Ready: Boolean): RawByteString;
begin
  if Ready then
    Result := U16(STATUS_READY)
  else
    Result := U16(STATUS_WAITING);
end;

constructor TModbusCommEventCounter.Create(AIsRequest: Boolean;
  ADevId: Integer; ATransactionId: Integer);
begin
  inherited Create(AIsRequest, ADevId, ATransactionId);
  Ready := True;
  Count := 0;
end;

class function TModbusCommEventCounter.ClassFunctionCode: Integer;
begin
  Result := $0B;
end;

function TModbusCommEventCounter.PyName: string;
begin
  Result := 'PDUgetCommEventCounter';
end;

class function TModbusCommEventCounter.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  if AIsRequest then
    Result := Fixed(Data, 2)
  else
    Result := Fixed(Data, 6);
end;

function TModbusCommEventCounter.Encode: RawByteString;
begin
  Result := Preamble;
  if not IsRequest then
    Result := Result + StatusWord(Ready) + U16(Count);
end;

function TModbusCommEventCounter.Decode(const Data: RawByteString): string;
begin
  if not IsRequest then
  begin
    Ready := WordAt(Data, 2) = STATUS_READY;
    Count := WordAt(Data, 4);
  end;
  Result := '';
end;

function TModbusCommEventCounter.BuildResponse(Store: TModbusStore):
  TModbusPdu;
begin
  if Control = nil then
    Exit(RespondError(MB_DEVICE_FAILURE));
  Count := Control.Counters[mcEvents] and $FFFF;
  IsRequest := False;
  Result := Self;
end;

function TModbusCommEventCounter.ToString: string;
begin
  Result := inherited ToString + SysUtils.Format(', count=%d, status=%s',
    [Count, PyBool(Ready)]);
end;

constructor TModbusCommEventLog.Create(AIsRequest: Boolean; ADevId: Integer;
  ATransactionId: Integer);
begin
  inherited Create(AIsRequest, ADevId, ATransactionId);
  Ready := True;
end;

class function TModbusCommEventLog.ClassFunctionCode: Integer;
begin
  Result := $0C;
end;

function TModbusCommEventLog.PyName: string;
begin
  Result := 'PDUgetCommEventLog';
end;

class function TModbusCommEventLog.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  if AIsRequest then
    Result := Fixed(Data, 2)
  else if Length(Data) < 9 then
    Result := 0
  else
    Result := Counted(Data, 2);
end;

function TModbusCommEventLog.Encode: RawByteString;
begin
  Result := Preamble;
  if not IsRequest then
    Result := Result + U8(6 + Length(Events)) + StatusWord(Ready)
      + U16(EventCount) + U16(MessageCount) + Events;
end;

function TModbusCommEventLog.Decode(const Data: RawByteString): string;
var
  ByteCount: Integer;
begin
  Result := '';
  if IsRequest then
    Exit;
  ByteCount := ByteAt(Data, 2);
  if ByteCount < 6 then
    Exit(SysUtils.Format('Invalid byte count: %d', [ByteCount]));
  Ready := WordAt(Data, 3) = STATUS_READY;
  EventCount := WordAt(Data, 5);
  MessageCount := WordAt(Data, 7);
  Events := Slice(Data, 9, ByteCount + 3);
end;

function TModbusCommEventLog.BuildResponse(Store: TModbusStore): TModbusPdu;
begin
  if Control = nil then
    Exit(RespondError(MB_DEVICE_FAILURE));
  Ready := True;
  MessageCount := Control.Counters[mcBusMessage] and $FFFF;
  EventCount := Control.Counters[mcEvents] and $FFFF;
  Events := Control.Events;
  IsRequest := False;
  Result := Self;
end;

function TModbusCommEventLog.ToString: string;
var
  I: Integer;
  List: string;
begin
  List := '';
  for I := 1 to Length(Events) do
  begin
    if I > 1 then
      List := List + ', ';
    List := List + IntToStr(Ord(Events[I]));
  end;
  Result := inherited ToString + SysUtils.Format(
    ', status=%s, message_count=%d, event_count=%d, events=[%s]',
    [PyBool(Ready), MessageCount, EventCount, List]);
end;

constructor TModbusReportDeviceId.Create(AIsRequest: Boolean;
  ADevId: Integer; ATransactionId: Integer);
begin
  inherited Create(AIsRequest, ADevId, ATransactionId);
  Identifier := #0;
  Running := True;
end;

class function TModbusReportDeviceId.ClassFunctionCode: Integer;
begin
  Result := $11;
end;

function TModbusReportDeviceId.PyName: string;
begin
  Result := 'PDUreportDeviceId';
end;

class function TModbusReportDeviceId.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  if AIsRequest then
    Result := Fixed(Data, 2)
  else if Length(Data) < 4 then
    Result := 0
  else
    Result := Counted(Data, 2);
end;

function TModbusReportDeviceId.Encode: RawByteString;
const
  RUNS: array[Boolean] of Char = (#0, #$FF);
begin
  Result := Preamble;
  if not IsRequest then
    Result := Result + U8(Length(Identifier) + 1) + Identifier
      + RUNS[Running];
end;

function TModbusReportDeviceId.Decode(const Data: RawByteString): string;
var
  ByteCount: Integer;
begin
  Result := '';
  if IsRequest then
    Exit;
  ByteCount := ByteAt(Data, 2);
  if (ByteCount < 1) or (ByteCount > Length(Data) - 3) then
    Exit(SysUtils.Format('byte_count %d outside 1..%d ',
      [ByteCount, Length(Data) - 1]));
  Identifier := Slice(Data, 3, ByteCount + 2);
  Running := Data[Length(Data)] = #$FF;
end;

function TModbusReportDeviceId.BuildResponse(Store: TModbusStore):
  TModbusPdu;
var
  Id: Integer;
begin
  if Control = nil then
    Exit(RespondError(MB_DEVICE_FAILURE));
  Identifier := '';
  for Id in Control.Identification(MB_INFO_BASIC, 0) do
  begin
    if Identifier <> '' then
      Identifier := Identifier + '-';
    Identifier := Identifier + Control.Identity[Id];
  end;
  if Identifier = '' then
    Identifier := 'Pymodbus';
  IsRequest := False;
  Result := Self;
end;

function TModbusReportDeviceId.ToString: string;
begin
  Result := inherited ToString + SysUtils.Format(
    ', status=%s, identifier=%s', [PyBool(Running), BytesRepr(Identifier)]);
end;

function FileRecordToRead(FileNumber, RecordNumber, Length: Integer):
  TModbusFileRecord;
begin
  Result.FileNumber := FileNumber;
  Result.RecordNumber := RecordNumber;
  Result.RecordLength := Length;
  Result.Data := '';
end;

function FileRecordToWrite(FileNumber, RecordNumber: Integer;
  const Data: RawByteString): TModbusFileRecord;
begin
  if Odd(System.Length(Data)) then
    raise EModbusParameter.Create(
      'length of record_data must be a multiple of 2');
  Result.FileNumber := FileNumber;
  Result.RecordNumber := RecordNumber;
  Result.RecordLength := System.Length(Data) div 2;
  Result.Data := Data;
end;

class function TModbusReadFileRecord.ClassFunctionCode: Integer;
begin
  Result := $14;
end;

function TModbusReadFileRecord.PyName: string;
begin
  Result := 'PDUreadFileRecord';
end;

class function TModbusReadFileRecord.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  if Length(Data) < 6 then
    Result := 0
  else
    Result := Counted(Data, 2);
end;

function TModbusReadFileRecord.Encode: RawByteString;
var
  I: Integer;
  Body: RawByteString;
begin
  Body := '';
  for I := 0 to High(Records) do
    if IsRequest then
      Body := Body + #6 + U16(Records[I].FileNumber)
        + U16(Records[I].RecordNumber) + U16(Records[I].RecordLength)
    else
      Body := Body + U8(Length(Records[I].Data) + 1) + #6 + Records[I].Data;
  Result := Preamble + U8(Length(Body)) + Body;
end;

procedure AddRecord(var Records: TModbusFileRecords;
  const Item: TModbusFileRecord);
begin
  SetLength(Records, Length(Records) + 1);
  Records[High(Records)] := Item;
end;

function TModbusReadFileRecord.Decode(const Data: RawByteString): string;
var
  ByteCount, At, Size: Integer;
begin
  Result := '';
  Records := nil;
  ByteCount := ByteAt(Data, 2);
  if (ByteCount + 3 <> Length(Data))
    or (IsRequest and (ByteCount mod 7 <> 0)) then
    Exit(SysUtils.Format('Invalid byte count: %d', [ByteCount]));
  At := 3;
  while At < ByteCount + 3 do
    if IsRequest then
    begin
      AddRecord(Records, FileRecordToRead(WordAt(Data, At + 1),
        WordAt(Data, At + 3), WordAt(Data, At + 5)));
      At := At + 7;
    end
    else
    begin
      Size := ByteAt(Data, At);
      if (not Odd(Size)) or (At + 1 + Size > Length(Data)) then
        Exit(SysUtils.Format('Invalid record length: %d', [Size]));
      AddRecord(Records, FileRecordToWrite(0, 0,
        Slice(Data, At + 2, At + 1 + Size)));
      At := At + 1 + Size;
    end;
end;

function TModbusReadFileRecord.BuildResponse(Store: TModbusStore):
  TModbusPdu;
var
  I: Integer;
begin
  for I := 0 to High(Records) do
  begin
    Records[I].Data := 'SERVER DUMMY RECORD.';
    Records[I].RecordLength := Length(Records[I].Data) div 2;
  end;
  IsRequest := False;
  Result := Self;
end;

function TModbusReadFileRecord.ToString: string;
var
  I: Integer;
begin
  Result := inherited ToString + ', records=[';
  for I := 0 to High(Records) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + SysUtils.Format('FileRecord(file_number=%d, '
      + 'record_number=%d, record_data=%s, record_length=%d)',
      [Records[I].FileNumber, Records[I].RecordNumber,
      BytesRepr(Records[I].Data), Records[I].RecordLength]);
  end;
  Result := Result + ']';
end;

class function TModbusWriteFileRecord.ClassFunctionCode: Integer;
begin
  Result := $15;
end;

function TModbusWriteFileRecord.PyName: string;
begin
  Result := 'PDUwriteFileRecord';
end;

function TModbusWriteFileRecord.Encode: RawByteString;
var
  I: Integer;
  Body: RawByteString;
begin
  Body := '';
  for I := 0 to High(Records) do
    Body := Body + #6 + U16(Records[I].FileNumber)
      + U16(Records[I].RecordNumber) + U16(Records[I].RecordLength)
      + Records[I].Data;
  Result := Preamble + U8(Length(Body)) + Body;
end;

function TModbusWriteFileRecord.Decode(const Data: RawByteString): string;
var
  ByteCount, At, Size: Integer;
begin
  Result := '';
  Records := nil;
  ByteCount := ByteAt(Data, 2);
  if ByteCount + 3 <> Length(Data) then
    Exit(SysUtils.Format('Invalid byte count: %d', [ByteCount]));
  At := 3;
  while At < ByteCount + 3 do
  begin
    if At + 7 > ByteCount + 3 then
      Exit(SysUtils.Format('Invalid byte count: %d', [ByteCount]));
    Size := WordAt(Data, At + 5);
    if At + 7 + 2 * Size > ByteCount + 3 then
      Exit(SysUtils.Format('Invalid record length: %d', [Size]));
    AddRecord(Records, FileRecordToWrite(WordAt(Data, At + 1),
      WordAt(Data, At + 3), Slice(Data, At + 7, At + 7 + 2 * Size)));
    At := At + 7 + 2 * Size;
  end;
end;

function TModbusWriteFileRecord.BuildResponse(Store: TModbusStore):
  TModbusPdu;
begin
  IsRequest := False;
  Result := Self;
end;

constructor TModbusReadFifoQueue.Create(AIsRequest: Boolean;
  ADevId: Integer; ATransactionId: Integer);
begin
  inherited Create(AIsRequest, ADevId, ATransactionId);
  Address := 0;
end;

class function TModbusReadFifoQueue.ClassFunctionCode: Integer;
begin
  Result := $18;
end;

function TModbusReadFifoQueue.PyName: string;
begin
  Result := 'PDUreadFifoQueue';
end;

class function TModbusReadFifoQueue.CalculateSize(AIsRequest: Boolean;
  const Data: RawByteString): Integer;
begin
  Result := Fixed(Data, 4);
  if AIsRequest or (Result = 0) then
    Exit;
  if Length(Data) < 6 then
    Exit(0);
  Result := Fixed(Data, 4 + WordAt(Data, 2));
end;

function TModbusReadFifoQueue.Encode: RawByteString;
begin
  if IsRequest then
    Result := Preamble + U16(Address)
  else
    Result := Preamble + U16(2 + 2 * Length(Values)) + U16(Length(Values))
      + WordsToBytes(Values);
end;

function TModbusReadFifoQueue.Decode(const Data: RawByteString): string;
var
  ByteCount, Items: Integer;
begin
  Result := '';
  if IsRequest then
  begin
    Address := WordAt(Data, 2);
    Exit;
  end;
  Values := nil;
  ByteCount := WordAt(Data, 2);
  Items := WordAt(Data, 4);
  if ByteCount + 4 <> Length(Data) then
    Exit(SysUtils.Format('Illegal bytecount %d', [ByteCount]));
  if 6 + Items * 2 <> Length(Data) then
    Exit(SysUtils.Format('Invalid fifo count: %d', [Items]));
  Values := WordsIn(Data, 6);
end;

function TModbusReadFifoQueue.BuildResponse(Store: TModbusStore):
  TModbusPdu;
var
  I: Integer;
begin
  IsRequest := False;
  SetLength(Values, 4);
  for I := 0 to 3 do
    Values[I] := I;
  Result := Self;
end;

function TModbusReadFifoQueue.ToString: string;
begin
  Result := inherited ToString + SysUtils.Format(', address=%d, values=%s',
    [Address, RegistersRepr(Values)]);
end;

{ ---- PDUreadDeviceInformation ---- }

constructor TModbusReadDeviceInformation.Create(AIsRequest: Boolean;
  ADevId: Integer; ATransactionId: Integer);
begin
  inherited Create(AIsRequest, ADevId, ATransactionId);
  ReadCode := MB_INFO_BASIC;
  Conformity := $83;
  FSpaceLeft := 253 - 6;
end;

class function TModbusReadDeviceInformation.ClassFunctionCode: Integer;
begin
  Result := $2B;
end;

function TModbusReadDeviceInformation.PyName: string;
begin
  Result := 'PDUreadDeviceInformation';
end;

class function TModbusReadDeviceInformation.SubCodeOf(
  const Data: RawByteString): Integer;
begin
  Result := ByteAt(Data, 2);
end;

class function TModbusReadDeviceInformation.HasSubCode(Code: Integer):
  Boolean;
begin
  Result := Code = $0E;
end;

class function TModbusReadDeviceInformation.CalculateSize(
  AIsRequest: Boolean; const Data: RawByteString): Integer;
var
  Items: Integer;
begin
  if AIsRequest then
    Exit(Fixed(Data, 5));
  Result := Fixed(Data, 8);
  if Result = 0 then
    Exit;
  Items := ByteAt(Data, 7);
  while (Items > 0) and (Result > 0) do
  begin
    Result := Counted(Data, Result + 1);
    Dec(Items);
  end;
end;

function TModbusReadDeviceInformation.Encode: RawByteString;
const
  MORE: array[Boolean] of Char = (#0, #$FF);
var
  Body: RawByteString;
  I: Integer;
begin
  Result := Preamble + #$0E + U8(ReadCode);
  if IsRequest then
    Exit(Result + U8(ObjectId));
  Body := '';
  NumberOfObjects := 0;
  FSpaceLeft := 253 - 6;
  for I := 0 to High(Information) do
  begin
    FSpaceLeft := FSpaceLeft - 2 - Length(Information[I].Value);
    if FSpaceLeft <= 0 then
    begin
      NextObjectId := Information[I].Id;
      MoreFollows := True;
      Break;
    end;
    Body := Body + U8(Information[I].Id) + U8(Length(Information[I].Value))
      + Information[I].Value;
    Inc(NumberOfObjects);
  end;
  Result := Result + U8(Conformity) + MORE[MoreFollows] + U8(NextObjectId)
    + U8(NumberOfObjects) + Body;
end;

procedure TModbusReadDeviceInformation.Append(Id: Integer;
  const Value: RawByteString);
begin
  SetLength(Information, Length(Information) + 1);
  Information[High(Information)].Id := Id;
  Information[High(Information)].Value := Value;
end;

function TModbusReadDeviceInformation.Decode(const Data: RawByteString):
  string;
var
  At, Size: Integer;
begin
  Result := '';
  ReadCode := ByteAt(Data, 3);
  if IsRequest then
  begin
    ObjectId := ByteAt(Data, 4);
    Exit;
  end;
  Conformity := ByteAt(Data, 4);
  MoreFollows := ByteAt(Data, 5) <> 0;
  NextObjectId := ByteAt(Data, 6);
  NumberOfObjects := ByteAt(Data, 7);
  Information := nil;
  At := 8;
  while At < Length(Data) do
  begin
    Size := ByteAt(Data, At + 1);
    Append(ByteAt(Data, At), Slice(Data, At + 2, At + 2 + Size));
    At := At + 2 + Size;
  end;
end;

function TModbusReadDeviceInformation.BuildResponse(Store: TModbusStore):
  TModbusPdu;
var
  Id: Integer;
begin
  if (ObjectId < 0) or (ObjectId > $FF) or (ReadCode < 1)
    or (ReadCode > 4) then
    Exit(RespondError(MB_ILLEGAL_VALUE));
  if Control = nil then
    Exit(RespondError(MB_DEVICE_FAILURE));
  if (ReadCode = MB_INFO_SPECIFIC) and (((ObjectId >= 7)
    and (ObjectId < $80)) or (Control.Identity[ObjectId] = '')) then
    Exit(RespondError(MB_ILLEGAL_ADDRESS));
  Information := nil;
  for Id in Control.Identification(ReadCode, ObjectId) do
    Append(Id, Control.Identity[Id]);
  IsRequest := False;
  Result := Self;
end;

function TModbusReadDeviceInformation.ToString: string;
const
  MORE: array[Boolean] of Integer = (0, 255);
var
  I, J, Times: Integer;
  Dict, List: string;
  Earlier: Boolean;
begin
  { a dictionary, with a list for an id that comes again }
  Dict := '';
  for I := 0 to High(Information) do
  begin
    Earlier := False;
    for J := 0 to I - 1 do
      Earlier := Earlier or (Information[J].Id = Information[I].Id);
    if Earlier then
      Continue;
    List := '';
    Times := 0;
    for J := I to High(Information) do
      if Information[J].Id = Information[I].Id then
      begin
        if Times > 0 then
          List := List + ', ';
        List := List + BytesRepr(Information[J].Value);
        Inc(Times);
      end;
    if Times > 1 then
      List := '[' + List + ']';
    if Dict <> '' then
      Dict := Dict + ', ';
    Dict := Dict + IntToStr(Information[I].Id) + ': ' + List;
  end;
  Result := inherited ToString + SysUtils.Format(
    ', read_code=%d, object_id=%d, information={%s}, number_of_objects=%d, '
    + 'conformity=%d, next_object_id=%d, more_follows=%d, space_left=%d',
    [ReadCode, ObjectId, Dict, NumberOfObjects, Conformity, NextObjectId,
    MORE[MoreFollows], FSpaceLeft]);
end;

{ ---- DefinePDU ---- }

var
  PduClasses: array of TModbusPduClass;

procedure RegisterPdu(PduClass: TModbusPduClass);
begin
  SetLength(PduClasses, Length(PduClasses) + 1);
  PduClasses[High(PduClasses)] := PduClass;
end;

function LookupPdu(const Data: RawByteString): TModbusPduClass;
var
  I, Code, Sub: Integer;
begin
  Result := nil;
  if Length(Data) < 2 then
    Exit;
  Code := ByteAt(Data, 1);
  if Code > $80 then
    Exit(TModbusException);
  for I := High(PduClasses) downto 0 do
    if PduClasses[I].ClassFunctionCode = Code then
    begin
      if Length(Data) = 2 then
        Exit(PduClasses[I]);
      Sub := PduClasses[I].SubCodeOf(Data);
      if (Sub < 0) or PduClasses[I].HasSubCode(Sub) then
        Exit(PduClasses[I]);
    end;
end;

{ ---- FramerBase ---- }

constructor TModbusFramer.Create(AIsRequest: Boolean;
  AControl: TModbusControlFunc);
begin
  inherited Create;
  FIsRequest := AIsRequest;
  FControl := AControl;
end;

class function TModbusFramer.MaxSize: Integer;
begin
  Result := 264;
end;

function TModbusFramer.NextTransactionId(Tid: Integer): Integer;
begin
  Result := 0;
end;

function TModbusFramer.BuildFrame(Pdu: TModbusPdu): RawByteString;
begin
  Result := EncodeFrame(Pdu.Encode, Pdu.TransactionId);
end;

function TModbusFramer.HandleFrame(const Data: RawByteString;
  ExpectedDevId, ExpectedTid: Integer; out Pdu: TModbusPdu): Integer;
var
  Used, DevId, Tid, Code: Integer;
  Payload: RawByteString;
  PduClass: TModbusPduClass;
  Wrong: string;
begin
  Pdu := nil;
  Result := 0;
  while Result < Length(Data) do
  begin
    Used := DecodeFrame(Slice(Data, Result), DevId, Tid, Payload);
    Result := Result + Used;
    if (Used = 0) or (Payload = '') then
      Exit;
    if ((ExpectedDevId <> 0) and (DevId <> ExpectedDevId))
      or ((ExpectedTid <> 0) and (Tid <> 0) and (Tid <> ExpectedTid)) then
      Continue;
    Code := 0;
    if Length(Payload) > 1 then
      Code := ByteAt(Payload, 1);
    PduClass := LookupPdu(Payload);
    if (PduClass = nil) or (FIsRequest and (PduClass = TModbusException))
      or (PduClass.CalculateSize(FIsRequest, Payload)
      <> Length(Payload)) then
      raise EModbusIOError.Create('Unknown response ', Code, Tid, DevId,
        Result);
    if PduClass = TModbusException then
      Pdu := TModbusException.CreateError(ByteAt(Payload, 0), Code,
        MB_ILLEGAL_FUNCTION)
    else
      Pdu := PduClass.Create(FIsRequest, 0);
    try
      Wrong := Pdu.Decode(Payload);
    except
      on E: EModbusError do
        Wrong := E.Message;
    end;
    if Wrong <> '' then
    begin
      FreeAndNil(Pdu);
      Pdu := TModbusException.CreateError(0, Code, MB_ILLEGAL_VALUE);
    end;
    Pdu.DevId := DevId;
    Pdu.TransactionId := Tid;
    Exit;
  end;
end;

function MakeFramer(Kind: TModbusFramerType; IsRequest: Boolean;
  Control: TModbusControlFunc): TModbusFramer;
begin
  case Kind of
    ftRtu: Result := TModbusRtuFramer.Create(IsRequest, Control);
    ftAscii: Result := TModbusAsciiFramer.Create(IsRequest, Control);
  else
    Result := TModbusSocketFramer.Create(IsRequest, Control);
  end;
end;

{ ---- FramerSocket ---- }

function TModbusSocketFramer.DecodeFrame(const Data: RawByteString;
  out DevId, Tid: Integer; out Payload: RawByteString): Integer;
const
  MIN_SIZE = 8;
var
  Size: Integer;
begin
  DevId := 0;
  Tid := 0;
  Payload := '';
  if Length(Data) < MIN_SIZE then
    Exit(0);
  { another protocol, or a length that cannot be: all of it is garbage }
  if WordAt(Data, 2) <> 0 then
    Exit(Length(Data));
  Size := WordAt(Data, 4) + 6;
  if (Size < MIN_SIZE) or (Size > MaxSize) then
    Exit(Length(Data));
  if Length(Data) < Size then
    Exit(0);
  { some devices count one byte too few in an error }
  if (Size = 8) and (Length(Data) = 9) then
    Size := 9;
  Tid := WordAt(Data, 0);
  DevId := ByteAt(Data, 6);
  Payload := Slice(Data, 6, Size);
  Result := Size;
end;

function TModbusSocketFramer.EncodeFrame(const Payload: RawByteString;
  Tid: Integer): RawByteString;
begin
  Result := U16(Tid) + #0#0 + U16(Length(Payload)) + Payload;
end;

function TModbusSocketFramer.NextTransactionId(Tid: Integer): Integer;
begin
  if Tid >= 65000 then
    Result := 1
  else
    Result := Tid + 1;
end;

{ ---- FramerRTU ---- }

var
  CrcTable: array[0..255] of Word;

procedure MakeCrcTable;
var
  I, J: Integer;
  Crc: Word;
begin
  for I := 0 to 255 do
  begin
    Crc := I;
    for J := 1 to 8 do
      if Odd(Crc) then
        Crc := (Crc shr 1) xor $A001
      else
        Crc := Crc shr 1;
    CrcTable[I] := Crc;
  end;
end;

class function TModbusRtuFramer.ComputeCrc(const Data: RawByteString): Word;
var
  C: Char;
begin
  Result := $FFFF;
  for C in Data do
    Result := (Result shr 8) xor CrcTable[(Result xor Ord(C)) and $FF];
  Result := Swap(Result);
end;

function TModbusRtuFramer.DecodeFrame(const Data: RawByteString;
  out DevId, Tid: Integer; out Payload: RawByteString): Integer;
const
  MIN_SIZE = 4;
var
  Start, VoidLen, HuntEnd, Size: Integer;
  PduClass: TModbusPduClass;
  Rest: RawByteString;
begin
  Tid := 0;
  DevId := 0;
  Payload := '';
  VoidLen := 0;
  HuntEnd := 0;
  { a frame has no mark at its start, so each byte may be one }
  for Start := 0 to Length(Data) - 1 do
  begin
    if (Length(Data) - Start < MIN_SIZE)
      or ((HuntEnd > 0) and (HuntEnd < Start)) then
    begin
      DevId := 0;
      Exit(VoidLen);
    end;
    Rest := Slice(Data, Start);
    DevId := ByteAt(Rest, 0);
    PduClass := LookupPdu(Rest);
    if PduClass = nil then
      Continue;
    Size := PduClass.CalculateSize(FIsRequest,
      Slice(Rest, 0, Length(Rest) - 2));
    if (Size = 0) or (Length(Rest) < Size + 2) then
    begin
      if VoidLen > 0 then
        Continue;
      Exit(0);
    end;
    if ComputeCrc(Slice(Rest, 0, Size)) <> WordAt(Rest, Size) then
    begin
      VoidLen := Length(Data);
      if HuntEnd = 0 then
        HuntEnd := Start + MaxSize;
      Continue;
    end;
    Payload := Slice(Rest, 0, Size);
    Exit(Start + Size + 2);
  end;
  DevId := 0;
  Result := 0;
end;

function TModbusRtuFramer.EncodeFrame(const Payload: RawByteString;
  Tid: Integer): RawByteString;
begin
  Result := Payload + U16(ComputeCrc(Payload));
end;

{ ---- FramerAscii ---- }

class function TModbusAsciiFramer.MaxSize: Integer;
begin
  Result := 516;
end;

function TModbusAsciiFramer.Delimiter(DevId: Integer): Char;
begin
  Result := #10;
  if FControl = nil then
    Exit;
  try
    Result := FControl(DevId).Delimiter;
  except
    on EModbusNoSuchId do
      { the usual one };
  end;
end;

{ a2b_hex; False for a text that is not hexadecimal }
function FromHex(const Text: RawByteString; out Data: RawByteString):
  Boolean;
var
  I, Digit: Integer;
begin
  Data := '';
  if Odd(Length(Text)) then
    Exit(False);
  SetLength(Data, Length(Text) div 2);
  for I := 1 to Length(Text) do
  begin
    case Text[I] of
      '0'..'9': Digit := Ord(Text[I]) - Ord('0');
      'A'..'F': Digit := Ord(Text[I]) - Ord('A') + 10;
      'a'..'f': Digit := Ord(Text[I]) - Ord('a') + 10;
    else
      Exit(False);
    end;
    if Odd(I) then
      Data[(I + 1) div 2] := Chr(Digit shl 4)
    else
      Data[I div 2] := Chr(Ord(Data[I div 2]) or Digit);
  end;
  Result := True;
end;

function TModbusAsciiFramer.DecodeFrame(const Data: RawByteString;
  out DevId, Tid: Integer; out Payload: RawByteString): Integer;
const
  MIN_SIZE = 8;
var
  Used, At, EndAt: Integer;
  Buffer, Id, Lrc, Body: RawByteString;
begin
  DevId := 0;
  Tid := 0;
  Payload := '';
  Used := 0;
  while Length(Data) - Used >= MIN_SIZE do
  begin
    Buffer := Slice(Data, Used);
    if Buffer[1] <> ':' then
    begin
      At := Pos(':', Buffer);
      if At = 0 then
        Exit(Length(Data));
      Used := Used + At - 1;
      Continue;
    end;
    if not FromHex(Slice(Buffer, 1, 3), Id) then
    begin
      Used := Used + 3;
      Continue;
    end;
    { the places here count from 0 }
    EndAt := Pos(#13 + Delimiter(Ord(Id[1])), Buffer) - 1;
    if EndAt < 0 then
      Exit(Used);
    At := Pos(':', Slice(Buffer, 1, EndAt));
    if At > 0 then
    begin
      Used := Used + At;
      Continue;
    end;
    Used := Used + EndAt + 2;
    if not (FromHex(Slice(Buffer, EndAt - 2, EndAt), Lrc)
      and FromHex(Slice(Buffer, 1, EndAt - 2), Body)) then
      Continue;
    if (Lrc = '') or (ComputeLrc(Body) <> Ord(Lrc[1])) then
      Continue;
    DevId := Ord(Id[1]);
    Payload := Body;
    Exit(Used);
  end;
  Result := Used;
end;

function TModbusAsciiFramer.EncodeFrame(const Payload: RawByteString;
  Tid: Integer): RawByteString;
var
  C: Char;
  DevId: Integer;
begin
  DevId := 0;
  if Payload <> '' then
    DevId := Ord(Payload[1]);
  Result := ':';
  for C in Payload do
    Result := Result + IntToHex(Ord(C), 2);
  Result := Result + IntToHex(ComputeLrc(Payload), 2) + #13
    + Delimiter(DevId);
end;

class function TModbusAsciiFramer.ComputeLrc(const Data: RawByteString):
  Byte;
var
  C: Char;
  Sum: Integer;
begin
  Sum := 0;
  for C in Data do
    Sum := (Sum + Ord(C)) and $FF;
  Result := (256 - Sum) and $FF;
end;

{ ---- Converters ---- }

const
  TYPE_NAMES: array[TModbusDataType] of string = ('INVALID', 'INT16',
    'UINT16', 'INT32', 'UINT32', 'INT64', 'UINT64', 'FLOAT32', 'FLOAT64',
    'STRING', 'BITS', 'REGISTERS');

{ registers for each value }
function RegistersOf(DataType: TModbusDataType): Integer;
begin
  case DataType of
    mdInt32, mdUInt32, mdFloat32: Result := 2;
    mdInt64, mdUInt64, mdFloat64: Result := 4;
  else
    Result := 1;
  end;
end;

procedure NeedType(DataType: TModbusDataType; Floats: Boolean);
begin
  if Floats then
  begin
    if DataType in [mdFloat32, mdFloat64] then
      Exit;
  end
  else if DataType in [mdInt16..mdUInt64, mdRegisters] then
    Exit;
  raise EPyTypeError.Create('Illegal data_type ' + TYPE_NAMES[DataType]);
end;

{ puts the lowest Words words of Value into Regs from At on }
procedure PutValue(var Regs: TModbusRegisters; At, Words: Integer;
  Value: QWord; WordOrder: TModbusWordOrder);
var
  I, Place: Integer;
begin
  for I := 0 to Words - 1 do
  begin
    if WordOrder = woBig then
      Place := At + Words - 1 - I
    else
      Place := At + I;
    Regs[Place] := (Value shr (16 * I)) and $FFFF;
  end;
end;

function TakeValue(const Regs: array of Word; At, Words: Integer;
  WordOrder: TModbusWordOrder): QWord;
var
  I, Place: Integer;
begin
  Result := 0;
  for I := 0 to Words - 1 do
  begin
    if WordOrder = woBig then
      Place := At + I
    else
      Place := At + Words - 1 - I;
    Result := (Result shl 16) or Regs[Place];
  end;
end;

procedure CheckRange(Value: Int64; DataType: TModbusDataType);
var
  Lowest, Highest: Int64;
begin
  case DataType of
    mdInt16: begin Lowest := Low(SmallInt); Highest := High(SmallInt); end;
    mdUInt16, mdRegisters: begin Lowest := 0; Highest := High(Word); end;
    mdInt32: begin Lowest := Low(LongInt); Highest := High(LongInt); end;
    mdUInt32: begin Lowest := 0; Highest := High(LongWord); end;
  else
    Exit;
  end;
  if (Value < Lowest) or (Value > Highest) then
    raise EModbusParameter.Create(SysUtils.Format(
      '%d is outside of %d..%d', [Value, Lowest, Highest]));
end;

function IntsToRegisters(const Values: array of Int64;
  DataType: TModbusDataType; WordOrder: TModbusWordOrder):
  TModbusRegisters;
var
  I, Words: Integer;
  Bits: QWord;
begin
  NeedType(DataType, False);
  Words := RegistersOf(DataType);
  Result := nil;
  SetLength(Result, Words * Length(Values));
  for I := 0 to High(Values) do
  begin
    CheckRange(Values[I], DataType);
    Move(Values[I], Bits, SizeOf(Bits));
    PutValue(Result, I * Words, Words, Bits, WordOrder);
  end;
end;

function IntToRegisters(Value: Int64; DataType: TModbusDataType;
  WordOrder: TModbusWordOrder): TModbusRegisters;
begin
  Result := IntsToRegisters([Value], DataType, WordOrder);
end;

{ the bits of a value as float32; also for infinity and NaN, which must not
  be converted by the processor }
function SingleBits(const Value: Double): LongWord;
var
  Bits: QWord;
  Small: Single;
  Limit: Double;
begin
  Move(Value, Bits, SizeOf(Bits));
  if (Bits shr 52) and $7FF = $7FF then
    Exit(LongWord((Bits shr 63) shl 31) or $7F800000
      or LongWord((Bits shr 29) and $7FFFFF));
  { from here on it would be rounded to infinity }
  Limit := 3.4028235677973366e38;
  if Abs(Value) >= Limit then
    raise EPyOverflowError.Create('float too large to pack with f format');
  { rounded to nothing: not every processor may do that without an error }
  if (Bits shr 52) and $7FF < 1023 - 150 then
    Exit(LongWord((Bits shr 63) shl 31));
  Small := Value;
  Move(Small, Result, SizeOf(Result));
end;

function FloatsToRegisters(const Values: array of Double;
  DataType: TModbusDataType; WordOrder: TModbusWordOrder):
  TModbusRegisters;
var
  I, Words: Integer;
  Bits: QWord;
begin
  NeedType(DataType, True);
  Words := RegistersOf(DataType);
  Result := nil;
  SetLength(Result, Words * Length(Values));
  for I := 0 to High(Values) do
  begin
    if DataType = mdFloat32 then
      Bits := SingleBits(Values[I])
    else
      Move(Values[I], Bits, SizeOf(Bits));
    PutValue(Result, I * Words, Words, Bits, WordOrder);
  end;
end;

function FloatToRegisters(const Value: Double; DataType: TModbusDataType;
  WordOrder: TModbusWordOrder): TModbusRegisters;
begin
  Result := FloatsToRegisters([Value], DataType, WordOrder);
end;

procedure Reverse(var Regs: TModbusRegisters);
var
  I, Last: Integer;
  Held: Word;
begin
  Last := High(Regs);
  for I := 0 to Length(Regs) div 2 - 1 do
  begin
    Held := Regs[I];
    Regs[I] := Regs[Last - I];
    Regs[Last - I] := Held;
  end;
end;

function TextToRegisters(const Value: RawByteString;
  WordOrder: TModbusWordOrder): TModbusRegisters;
begin
  if Odd(Length(Value)) then
    Result := WordsIn(Value + #0, 0)
  else
    Result := WordsIn(Value, 0);
  if WordOrder = woLittle then
    Reverse(Result);
end;

function BitsToRegisters(const Values: array of Boolean;
  WordOrder: TModbusWordOrder): TModbusRegisters;
begin
  Result := WordsIn(PackBits(Values, False), 0);
  if WordOrder = woLittle then
    Reverse(Result);
end;

procedure NeedMultiple(Count, Words: Integer);
begin
  if Count mod Words <> 0 then
    raise EModbusError.Create(SysUtils.Format('Modbus Error: Registers '
      + 'illegal size (%d) expected multiple of %d!', [Count, Words]));
end;

procedure NeedOne(Count: Integer; DataType: TModbusDataType);
begin
  if Count <> RegistersOf(DataType) then
    raise EModbusError.Create(SysUtils.Format('Modbus Error: Registers '
      + 'illegal size (%d) expected %d!', [Count, RegistersOf(DataType)]));
end;

function RegistersToInts(const Registers: array of Word;
  DataType: TModbusDataType; WordOrder: TModbusWordOrder): TInt64Array;
var
  I, Words: Integer;
  Bits: QWord;
begin
  NeedType(DataType, False);
  Words := RegistersOf(DataType);
  NeedMultiple(Length(Registers), Words);
  Result := nil;
  SetLength(Result, Length(Registers) div Words);
  for I := 0 to High(Result) do
  begin
    Bits := TakeValue(Registers, I * Words, Words, WordOrder);
    { the sign goes through all of the value }
    if (DataType = mdInt16) and (Bits > $7FFF) then
      Bits := Bits or QWord($FFFFFFFFFFFF0000)
    else if (DataType = mdInt32) and (Bits > $7FFFFFFF) then
      Bits := Bits or QWord($FFFFFFFF00000000);
    Move(Bits, Result[I], SizeOf(Bits));
  end;
end;

function RegistersToInt(const Registers: array of Word;
  DataType: TModbusDataType; WordOrder: TModbusWordOrder): Int64;
begin
  NeedOne(Length(Registers), DataType);
  Result := RegistersToInts(Registers, DataType, WordOrder)[0];
end;

function RegistersToFloats(const Registers: array of Word;
  DataType: TModbusDataType; WordOrder: TModbusWordOrder): TDoubleArray;
var
  I, Words: Integer;
  Bits: QWord;
  Half: LongWord;
  Small: Single;
begin
  NeedType(DataType, True);
  Words := RegistersOf(DataType);
  NeedMultiple(Length(Registers), Words);
  Result := nil;
  SetLength(Result, Length(Registers) div Words);
  for I := 0 to High(Result) do
  begin
    Bits := TakeValue(Registers, I * Words, Words, WordOrder);
    if DataType = mdFloat32 then
    begin
      Half := Bits;
      if (Half shr 23) and $FF <> $FF then
      begin
        Move(Half, Small, SizeOf(Small));
        Result[I] := Small;
        Continue;
      end;
      Bits := QWord($7FF0000000000000) or (QWord(Half and $7FFFFF) shl 29);
      if Half shr 31 <> 0 then
        Bits := Bits or QWord($8000000000000000);
    end;
    Move(Bits, Result[I], SizeOf(Bits));
  end;
end;

function RegistersToFloat(const Registers: array of Word;
  DataType: TModbusDataType; WordOrder: TModbusWordOrder): Double;
begin
  NeedOne(Length(Registers), DataType);
  Result := RegistersToFloats(Registers, DataType, WordOrder)[0];
end;

function RegistersInOrder(const Registers: array of Word;
  WordOrder: TModbusWordOrder): RawByteString;
var
  Copied: TModbusRegisters;
  I: Integer;
begin
  Copied := nil;
  SetLength(Copied, Length(Registers));
  for I := 0 to High(Registers) do
    Copied[I] := Registers[I];
  if WordOrder = woLittle then
    Reverse(Copied);
  Result := WordsToBytes(Copied);
end;

function RegistersToText(const Registers: array of Word;
  WordOrder: TModbusWordOrder): RawByteString;
var
  Size: Integer;
begin
  Result := RegistersInOrder(Registers, WordOrder);
  Size := Length(Result);
  while (Size > 0) and (Result[Size] = #0) do
    Dec(Size);
  SetLength(Result, Size);
end;

function RegistersToBits(const Registers: array of Word;
  WordOrder: TModbusWordOrder): TModbusBits;
begin
  Result := UnpackBits(RegistersInOrder(Registers, WordOrder));
end;

procedure RegisterAll;
const
  ALL: array[0..19] of TModbusPduClass = (TModbusReadCoils,
    TModbusReadDiscreteInputs, TModbusWriteSingleCoil,
    TModbusWriteMultipleCoils, TModbusReadHoldingRegisters,
    TModbusReadInputRegisters, TModbusWriteSingleRegister,
    TModbusWriteMultipleRegisters, TModbusReadWriteRegisters,
    TModbusMaskWriteRegister, TModbusDiagnostic, TModbusPlusStatistics,
    TModbusReadDeviceInformation, TModbusReadExceptionStatus,
    TModbusCommEventCounter, TModbusCommEventLog, TModbusReportDeviceId,
    TModbusReadFileRecord, TModbusWriteFileRecord, TModbusReadFifoQueue);
var
  I: Integer;
begin
  for I := Low(ALL) to High(ALL) do
    RegisterPdu(ALL[I]);
end;

initialization
  MakeCrcTable;
  RegisterAll;
end.
