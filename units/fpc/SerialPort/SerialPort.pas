unit SerialPort;

{ SerialPort - serial ports: a port of the Python package pySerial 3.5 by
  Chris Liechti (BSD-3-Clause, LICENSE-pyserial.txt).

    Port := TSerialPort.Create('/dev/ttyACM0', 115200, 1.0);
    try
      Port.Write('hello'#10);
      WriteLn(Port.ReadLine);
    finally
      Port.Free;
    end;

  TSerialPort is serial.Serial, for Linux, macOS and Windows. ComPorts lists
  the ports of the computer with what USB tells about them, as
  serial.tools.list_ports does, and GrepPorts picks some of them by a regular
  expression. SerialForUrl opens a device by its name, 'socket://host:port'
  for a serial line that is reached over the network, or 'loop://' for a port
  that hears itself.

  Everything that is sent and received is bytes, held in a RawByteString.

  Differences from pySerial:
  - Python's None as a time limit is NO_TIMEOUT.
  - A text that USB does not give is '', not None.
  - Exclusive is on or off; off is None of pySerial, no lock asked for.
  - On Linux a link such as /dev/serial/by-id/... is followed to its device,
    and ports that a newer kernel lists without a chip behind them are left
    out.
  - TSocketSerial reads ahead, so InWaiting gives the number of bytes and
    not only 0 or 1.
  Not here: RFC 2217, spy:// (see SerialReplay), hwgrep:// and cp2110://. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, Sockets;

const
  { wait as long as it takes }
  NO_TIMEOUT = -1.0;
  { how many bytes ReadUntil may read at most }
  NO_LIMIT = -1;

type
  TTcpSocket = Sockets.TSocket;

  { serial.SerialException }
  ESerialError = class(EPyOSError)
    function PyName: string; override;
  end;
  { SerialTimeoutException: the time for writing is over. A read that takes
    too long is no error, it only gives fewer bytes. }
  ESerialTimeout = class(ESerialError)
    function PyName: string; override;
  end;
  EPortNotOpen = class(ESerialError)
    constructor Create;
    function PyName: string; override;
  end;

  TSerialParity = (spNone, spEven, spOdd, spMark, spSpace);
  TSerialStopBits = (ssOne, ssOnePointFive, ssTwo);

  { get_settings and apply_settings }
  TSerialSettings = record
    BaudRate: Integer;
    ByteSize: Integer;
    Parity: TSerialParity;
    StopBits: TSerialStopBits;
    XonXoff, RtsCts, DsrDtr: Boolean;
    Timeout, WriteTimeout, InterByteTimeout: Double;
  end;

  { serial.rs485.RS485Settings; the delays in seconds, negative for none }
  TRs485Settings = record
    Enabled: Boolean;
    RtsLevelForTx, RtsLevelForRx, Loopback: Boolean;
    DelayBeforeTx, DelayBeforeRx: Double;
  end;

  { SerialBase: what all ports have in common. The methods that begin with
    Do are what a new kind of port has to write; they are only called while
    the port is open. }
  TSerialBase = class
  private
    FPort: string;
    FIsOpen: Boolean;
    FSettings: TSerialSettings;
    FExclusive: Boolean;
    FRts, FDtr, FBreak: Boolean;
    FRs485: TRs485Settings;
    procedure SetPort(const Value: string);
    procedure SetBaudRate(Value: Integer);
    procedure SetByteSize(Value: Integer);
    procedure SetParity(Value: TSerialParity);
    procedure SetStopBits(Value: TSerialStopBits);
    procedure SetTimeout(Value: Double);
    procedure SetWriteTimeout(Value: Double);
    procedure SetInterByteTimeout(Value: Double);
    procedure SetXonXoff(Value: Boolean);
    procedure SetRtsCts(Value: Boolean);
    procedure SetDsrDtr(Value: Boolean);
    procedure SetExclusive(Value: Boolean);
    procedure SetRts(Value: Boolean);
    procedure SetDtr(Value: Boolean);
    procedure SetBreakCondition(Value: Boolean);
    procedure SetRs485(const Value: TRs485Settings);
    function GetInWaiting: Integer;
    function GetOutWaiting: Integer;
    function GetCts: Boolean;
    function GetDsr: Boolean;
    function GetRi: Boolean;
    function GetCd: Boolean;
    procedure Changed;
  protected
    procedure DoOpen; virtual; abstract;
    procedure DoClose; virtual; abstract;
    { takes over the settings }
    procedure DoConfigure; virtual;
    { up to Count bytes, fewer when the time is over }
    function DoRead(Count: Integer): RawByteString; virtual; abstract;
    function DoWrite(const Data: RawByteString): Integer; virtual; abstract;
    function DoInWaiting: Integer; virtual; abstract;
    function DoOutWaiting: Integer; virtual;
    procedure DoFlush; virtual;
    procedure DoResetInput; virtual; abstract;
    procedure DoResetOutput; virtual;
    procedure DoSetRts; virtual;
    procedure DoSetDtr; virtual;
    procedure DoSetBreak; virtual;
    { the lines that the other side drives }
    procedure DoGetLines(out Cts, Dsr, Ri, Cd: Boolean); virtual;
    procedure NeedOpen;
  public
    { opens the port at once, unless its name is '' }
    constructor Create(const APort: string = ''; ABaudRate: Integer = 9600;
      ATimeout: Double = NO_TIMEOUT; AExclusive: Boolean = False); virtual;
    destructor Destroy; override;
    procedure Open;
    procedure Close;

    { read(size): waits until all bytes are there or Timeout has passed }
    function Read(Count: Integer = 1): RawByteString;
    { read_until(expected, size): the bytes up to and with Expected }
    function ReadUntil(const Expected: RawByteString = #10;
      Limit: Integer = NO_LIMIT): RawByteString;
    { a line without its end, be that LF or CR LF }
    function ReadLine: RawByteString;
    { read_all: what is there already }
    function ReadAll: RawByteString;
    function Write(const Data: RawByteString): Integer;
    { waits until all is sent }
    procedure Flush;
    procedure ResetInputBuffer;
    procedure ResetOutputBuffer;
    procedure SendBreak(const Seconds: Double = 0.25); virtual;
    { stops a Read or a Write that another thread waits in }
    procedure CancelRead; virtual;
    procedure CancelWrite; virtual;

    function GetSettings: TSerialSettings;
    procedure ApplySettings(const Value: TSerialSettings);
    { repr() without the id }
    function ToString: string; override;

    property IsOpen: Boolean read FIsOpen;
    { a new name closes the port and opens the other one }
    property Port: string read FPort write SetPort;
    property BaudRate: Integer read FSettings.BaudRate write SetBaudRate;
    { 5 to 8 }
    property ByteSize: Integer read FSettings.ByteSize write SetByteSize;
    property Parity: TSerialParity read FSettings.Parity write SetParity;
    property StopBits: TSerialStopBits read FSettings.StopBits
      write SetStopBits;
    { in seconds: NO_TIMEOUT waits for ever, 0 does not wait }
    property Timeout: Double read FSettings.Timeout write SetTimeout;
    property WriteTimeout: Double read FSettings.WriteTimeout
      write SetWriteTimeout;
    property InterByteTimeout: Double read FSettings.InterByteTimeout
      write SetInterByteTimeout;
    property XonXoff: Boolean read FSettings.XonXoff write SetXonXoff;
    property RtsCts: Boolean read FSettings.RtsCts write SetRtsCts;
    property DsrDtr: Boolean read FSettings.DsrDtr write SetDsrDtr;
    { no other program may open the port as well }
    property Exclusive: Boolean read FExclusive write SetExclusive;
    { the lines of this side; DTR resets most Arduino boards }
    property Rts: Boolean read FRts write SetRts;
    property Dtr: Boolean read FDtr write SetDtr;
    property BreakCondition: Boolean read FBreak write SetBreakCondition;
    property Rs485: TRs485Settings read FRs485 write SetRs485;
    property InWaiting: Integer read GetInWaiting;
    property OutWaiting: Integer read GetOutWaiting;
    property Cts: Boolean read GetCts;
    property Dsr: Boolean read GetDsr;
    property Ri: Boolean read GetRi;
    property Cd: Boolean read GetCd;
  end;

  { a port of this computer }
  TSerialPort = class(TSerialBase)
  private
    {$IFDEF UNIX}
    FFd: Integer;
    { a byte in one of these ends a wait: [0] is read, [1] is written }
    FAbortRead, FAbortWrite: array[0..1] of LongInt;
    procedure ClosePipes;
    procedure ModemLine(Line: LongInt; Value: Boolean);
    {$ELSE}
    FHandle: THandle;
    FReadEvent, FWriteEvent: THandle;
    FReadOverlapped, FWriteOverlapped: Pointer;
    FOldTimeouts: Pointer;
    procedure CloseHandles;
    procedure QueueSizes(out Incoming, Outgoing: Integer);
    {$ENDIF}
  protected
    procedure DoOpen; override;
    procedure DoClose; override;
    procedure DoConfigure; override;
    function DoRead(Count: Integer): RawByteString; override;
    function DoWrite(const Data: RawByteString): Integer; override;
    function DoInWaiting: Integer; override;
    function DoOutWaiting: Integer; override;
    procedure DoFlush; override;
    procedure DoResetInput; override;
    procedure DoResetOutput; override;
    procedure DoSetRts; override;
    procedure DoSetDtr; override;
    procedure DoSetBreak; override;
    procedure DoGetLines(out ACts, ADsr, ARi, ACd: Boolean); override;
  public
    constructor Create(const APort: string = ''; ABaudRate: Integer = 9600;
      ATimeout: Double = NO_TIMEOUT; AExclusive: Boolean = False); override;
    {$IFDEF WINDOWS}
    destructor Destroy; override;
    {$ENDIF}
    procedure CancelRead; override;
    procedure CancelWrite; override;
    {$IFDEF UNIX}
    property Fileno: Integer read FFd;
    {$ELSE}
    property Handle: THandle read FHandle;
    {$ENDIF}
  end;

  { loop://: what is written comes back. RTS is wired to CTS and DTR to
    DSR. }
  TLoopSerial = class(TSerialBase)
  private
    FQueue: RawByteString;
  protected
    procedure DoOpen; override;
    procedure DoClose; override;
    function DoRead(Count: Integer): RawByteString; override;
    function DoWrite(const Data: RawByteString): Integer; override;
    function DoInWaiting: Integer; override;
    procedure DoResetInput; override;
    procedure DoGetLines(out ACts, ADsr, ARi, ACd: Boolean); override;
  end;

  { socket://host:port: a serial line behind a TCP server, such as ser2net,
    or a board with Wi-Fi. The settings of the line have no effect. }
  TSocketSerial = class(TSerialBase)
  private
    FSocket: TTcpSocket;
    FBuffer: RawByteString;
    { takes what has come; waits up to Seconds, negative for ever }
    procedure Fetch(const Seconds: Double);
  protected
    procedure DoOpen; override;
    procedure DoClose; override;
    function DoRead(Count: Integer): RawByteString; override;
    function DoWrite(const Data: RawByteString): Integer; override;
    function DoInWaiting: Integer; override;
    procedure DoResetInput; override;
  end;

  { serial.tools.list_ports_common.ListPortInfo }
  TSerialPortInfo = record
    { '/dev/ttyACM0', '/dev/cu.usbmodem101', 'COM3' }
    Device: string;
    Name: string;
    Description: string;
    HardwareId: string;
    { the rest is known of USB devices only }
    IsUsb: Boolean;
    Vid, Pid: Word;
    SerialNumber, Location, Manufacturer, Product, InterfaceName: string;
  end;
  TSerialPortInfos = array of TSerialPortInfo;

{ serial_for_url }
function SerialForUrl(const Url: string; BaudRate: Integer = 9600;
  const Timeout: Double = NO_TIMEOUT): TSerialBase;

{ list_ports.comports, sorted }
function ComPorts(IncludeLinks: Boolean = False): TSerialPortInfos;
{ list_ports.grep: the pattern may fit the name, the description or the
  hardware id, large and small letters are the same }
function GrepPorts(const Pattern: string; IncludeLinks: Boolean = False):
  TSerialPortInfos;
{ str() of a port: '/dev/ttyACM0 - Arduino Uno' }
function PortText(const Info: TSerialPortInfo): string;
{ a port without USB, and usb_description and usb_info put into one }
function MakePortInfo(const Device: string): TSerialPortInfo;
procedure ApplyUsbInfo(var Info: TSerialPortInfo);
{ sorts the way people count: ttyS2 comes before ttyS10 }
procedure SortPorts(var Infos: TSerialPortInfos);

{$IFDEF LINUX}
{ ComPorts for a system that is kept in other directories }
function ComPortsIn(const DevDir, SysDir: string; IncludeLinks: Boolean):
  TSerialPortInfos;
{$ENDIF}

{ the settings of RS485Settings() }
function DefaultRs485: TRs485Settings;

{ time.monotonic_ns: a clock for time limits, exact to some milliseconds }
function MonotonicNs: Int64;

implementation

uses
  Classes, Re
  {$IFDEF UNIX}, BaseUnix, Unix, TermIO{$ENDIF}
  {$IFDEF WINDOWS}, Windows, WinSock2, Registry{$ENDIF};

{$IFDEF DARWIN}
  {$linkframework IOKit}
  {$linkframework CoreFoundation}
{$ENDIF}

{ ---- Errors ---- }

function ESerialError.PyName: string;
begin
  Result := 'SerialException';
end;

function ESerialTimeout.PyName: string;
begin
  Result := 'SerialTimeoutException';
end;

constructor EPortNotOpen.Create;
begin
  inherited Create('Attempting to use a port that is not open');
end;

function EPortNotOpen.PyName: string;
begin
  Result := 'PortNotOpenError';
end;

{ ---- Time limits ---- }

function MonotonicNs: Int64;
begin
  Result := Int64(SysUtils.GetTickCount64) * 1000000;
end;

type
  { serial.serialutil.Timeout }
  TTimeLimit = record
    Infinite, NonBlocking: Boolean;
    { on the clock of MonotonicNs }
    Target: Int64;
  end;

function StartLimit(const Seconds: Double): TTimeLimit;
begin
  Result.Infinite := Seconds < 0;
  Result.NonBlocking := Seconds = 0;
  Result.Target := MonotonicNs;
  if Seconds > 0 then
    Result.Target := Result.Target + Round(Seconds * 1e9);
end;

{ in seconds; negative if there is no limit }
function TimeLeft(const Limit: TTimeLimit): Double;
begin
  if Limit.Infinite then
    Exit(-1);
  if Limit.NonBlocking then
    Exit(0);
  Result := (Limit.Target - MonotonicNs) / 1e9;
  if Result < 0 then
    Result := 0;
end;

function Expired(const Limit: TTimeLimit): Boolean;
begin
  Result := (not Limit.Infinite) and (TimeLeft(Limit) <= 0);
end;

{ ---- TSerialBase ---- }

constructor TSerialBase.Create(const APort: string; ABaudRate: Integer;
  ATimeout: Double; AExclusive: Boolean);
begin
  inherited Create;
  { the defaults of pySerial: 8 bits, no parity, one stop bit }
  FSettings.ByteSize := 8;
  FSettings.Parity := spNone;
  FSettings.StopBits := ssOne;
  FSettings.WriteTimeout := NO_TIMEOUT;
  FSettings.InterByteTimeout := NO_TIMEOUT;
  FRts := True;
  FDtr := True;
  FRs485 := DefaultRs485;
  FRs485.Enabled := False;
  { through the properties, for these check the values }
  BaudRate := ABaudRate;
  Timeout := ATimeout;
  FExclusive := AExclusive;
  FPort := APort;
  if APort <> '' then
    Open;
end;

destructor TSerialBase.Destroy;
begin
  { a destructor must not raise, and there is nothing left to do about a
    port that cannot even be closed }
  try
    Close;
  except
    on ESerialError do ;
  end;
  inherited Destroy;
end;

procedure TSerialBase.NeedOpen;
begin
  if not FIsOpen then
    raise EPortNotOpen.Create;
end;

procedure TSerialBase.Open;
begin
  if FPort = '' then
    raise ESerialError.Create(
      'Port must be configured before it can be used.');
  if FIsOpen then
    raise ESerialError.Create('Port is already open.');
  DoOpen;
  FIsOpen := True;
end;

procedure TSerialBase.Close;
begin
  if not FIsOpen then
    Exit;
  FIsOpen := False;
  DoClose;
end;

{ an open port has to hear of a new setting }
procedure TSerialBase.Changed;
begin
  if FIsOpen then
    DoConfigure;
end;

procedure TSerialBase.SetPort(const Value: string);
var
  WasOpen: Boolean;
begin
  WasOpen := FIsOpen;
  Close;
  FPort := Value;
  if WasOpen then
    Open;
end;

procedure TSerialBase.SetBaudRate(Value: Integer);
begin
  if Value < 0 then
    raise EPyValueError.CreateFmt('Not a valid baudrate: %d', [Value]);
  FSettings.BaudRate := Value;
  Changed;
end;

procedure TSerialBase.SetByteSize(Value: Integer);
begin
  if (Value < 5) or (Value > 8) then
    raise EPyValueError.CreateFmt('Not a valid byte size: %d', [Value]);
  FSettings.ByteSize := Value;
  Changed;
end;

procedure TSerialBase.SetParity(Value: TSerialParity);
begin
  FSettings.Parity := Value;
  Changed;
end;

procedure TSerialBase.SetStopBits(Value: TSerialStopBits);
begin
  FSettings.StopBits := Value;
  Changed;
end;

{ every negative time stands for no limit }
function OrNone(const Seconds: Double): Double;
begin
  Result := Seconds;
  if Seconds < 0 then
    Result := NO_TIMEOUT;
end;

procedure TSerialBase.SetTimeout(Value: Double);
begin
  FSettings.Timeout := OrNone(Value);
  Changed;
end;

procedure TSerialBase.SetWriteTimeout(Value: Double);
begin
  FSettings.WriteTimeout := OrNone(Value);
  Changed;
end;

procedure TSerialBase.SetInterByteTimeout(Value: Double);
begin
  FSettings.InterByteTimeout := OrNone(Value);
  Changed;
end;

procedure TSerialBase.SetXonXoff(Value: Boolean);
begin
  FSettings.XonXoff := Value;
  Changed;
end;

procedure TSerialBase.SetRtsCts(Value: Boolean);
begin
  FSettings.RtsCts := Value;
  Changed;
end;

procedure TSerialBase.SetDsrDtr(Value: Boolean);
begin
  FSettings.DsrDtr := Value;
  Changed;
end;

procedure TSerialBase.SetExclusive(Value: Boolean);
begin
  FExclusive := Value;
  Changed;
end;

procedure TSerialBase.SetRs485(const Value: TRs485Settings);
begin
  FRs485 := Value;
  Changed;
end;

procedure TSerialBase.SetRts(Value: Boolean);
begin
  FRts := Value;
  if FIsOpen then
    DoSetRts;
end;

procedure TSerialBase.SetDtr(Value: Boolean);
begin
  FDtr := Value;
  if FIsOpen then
    DoSetDtr;
end;

procedure TSerialBase.SetBreakCondition(Value: Boolean);
begin
  FBreak := Value;
  if FIsOpen then
    DoSetBreak;
end;

function TSerialBase.GetSettings: TSerialSettings;
begin
  Result := FSettings;
end;

procedure TSerialBase.ApplySettings(const Value: TSerialSettings);
begin
  { these two check their value, and all the others need no check }
  SetBaudRate(Value.BaudRate);
  SetByteSize(Value.ByteSize);
  FSettings := Value;
  FSettings.Timeout := OrNone(Value.Timeout);
  FSettings.WriteTimeout := OrNone(Value.WriteTimeout);
  FSettings.InterByteTimeout := OrNone(Value.InterByteTimeout);
  Changed;
end;

{ a kind of port that has no such setting, line or queue leaves these as
  they are }
procedure TSerialBase.DoConfigure;
begin
end;

function TSerialBase.DoOutWaiting: Integer;
begin
  Result := 0;
end;

procedure TSerialBase.DoFlush;
begin
end;

procedure TSerialBase.DoResetOutput;
begin
end;

procedure TSerialBase.DoSetRts;
begin
end;

procedure TSerialBase.DoSetDtr;
begin
end;

procedure TSerialBase.DoSetBreak;
begin
end;

{ a port without lines is always ready }
procedure TSerialBase.DoGetLines(out Cts, Dsr, Ri, Cd: Boolean);
begin
  Cts := True;
  Dsr := True;
  Ri := False;
  Cd := True;
end;

function TSerialBase.Read(Count: Integer): RawByteString;
begin
  NeedOpen;
  if Count <= 0 then
    Exit('');
  Result := DoRead(Count);
end;

function TSerialBase.ReadUntil(const Expected: RawByteString;
  Limit: Integer): RawByteString;
var
  Clock: TTimeLimit;
  Got: RawByteString;
  Size, L: Integer;
begin
  Result := '';
  L := Length(Expected);
  Clock := StartLimit(FSettings.Timeout);
  repeat
    { one by one, so that nothing behind Expected is taken away }
    Got := Read(1);
    if Got = '' then
      Exit;
    Result := Result + Got;
    Size := Length(Result);
    if (L > 0) and (Size >= L) and
        (Copy(Result, Size - L + 1, L) = Expected) then
      Exit;
    if (Limit >= 0) and (Size >= Limit) then
      Exit;
  until Expired(Clock);
end;

function TSerialBase.ReadLine: RawByteString;
var
  Size: Integer;
  Got: RawByteString;
begin
  { io.RawIOBase.readline: the time limit counts for each byte anew }
  Result := '';
  repeat
    Got := Read(1);
    Result := Result + Got;
  until (Got = '') or (Got = #10);
  Size := Length(Result);
  if (Size > 0) and (Result[Size] = #10) then
    Dec(Size);
  if (Size > 0) and (Result[Size] = #13) then
    Dec(Size);
  SetLength(Result, Size);
end;

function TSerialBase.ReadAll: RawByteString;
begin
  Result := Read(InWaiting);
end;

function TSerialBase.Write(const Data: RawByteString): Integer;
begin
  NeedOpen;
  if Data = '' then
    Exit(0);
  Result := DoWrite(Data);
end;

procedure TSerialBase.Flush;
begin
  NeedOpen;
  DoFlush;
end;

procedure TSerialBase.ResetInputBuffer;
begin
  NeedOpen;
  DoResetInput;
end;

procedure TSerialBase.ResetOutputBuffer;
begin
  NeedOpen;
  DoResetOutput;
end;

procedure TSerialBase.SendBreak(const Seconds: Double);
begin
  NeedOpen;
  BreakCondition := True;
  Sleep(Round(Seconds * 1000));
  BreakCondition := False;
end;

procedure TSerialBase.CancelRead;
begin
end;

procedure TSerialBase.CancelWrite;
begin
end;

function TSerialBase.GetInWaiting: Integer;
begin
  NeedOpen;
  Result := DoInWaiting;
end;

function TSerialBase.GetOutWaiting: Integer;
begin
  NeedOpen;
  Result := DoOutWaiting;
end;

function TSerialBase.GetCts: Boolean;
var
  A, B, C: Boolean;
begin
  NeedOpen;
  DoGetLines(Result, A, B, C);
end;

function TSerialBase.GetDsr: Boolean;
var
  A, B, C: Boolean;
begin
  NeedOpen;
  DoGetLines(A, Result, B, C);
end;

function TSerialBase.GetRi: Boolean;
var
  A, B, C: Boolean;
begin
  NeedOpen;
  DoGetLines(A, B, Result, C);
end;

function TSerialBase.GetCd: Boolean;
var
  A, B, C: Boolean;
begin
  NeedOpen;
  DoGetLines(A, B, C, Result);
end;

function TSerialBase.ToString: string;
const
  PARITIES: array[TSerialParity] of Char = ('N', 'E', 'O', 'M', 'S');
  STOPS: array[TSerialStopBits] of string = ('1', '1.5', '2');
  BOOLS: array[Boolean] of string = ('False', 'True');
var
  Name, Limit: string;
begin
  Name := 'None';
  if FPort <> '' then
    Name := '''' + FPort + '''';
  Limit := 'None';
  if FSettings.Timeout >= 0 then
    Limit := FloatToStr(FSettings.Timeout,
      PyTypes.InvariantFloatSettings);
  Result := ClassName + '<open=' + BOOLS[FIsOpen] + '>(port=' + Name +
    ', baudrate=' + IntToStr(FSettings.BaudRate) + ', bytesize=' +
    IntToStr(FSettings.ByteSize) + ', parity=''' +
    PARITIES[FSettings.Parity] + ''', stopbits=' + STOPS[FSettings.StopBits] +
    ', timeout=' + Limit + ', xonxoff=' + BOOLS[FSettings.XonXoff] +
    ', rtscts=' + BOOLS[FSettings.RtsCts] + ', dsrdtr=' +
    BOOLS[FSettings.DsrDtr] + ')';
end;

function DefaultRs485: TRs485Settings;
begin
  Result.Enabled := True;
  Result.RtsLevelForTx := True;
  Result.RtsLevelForRx := False;
  Result.Loopback := False;
  Result.DelayBeforeTx := -1;
  Result.DelayBeforeRx := -1;
end;

{ ---- TSerialPort ---- }

{$IFDEF UNIX}
  {$I serial_posix.inc}
{$ELSE}
  {$I serial_windows.inc}
{$ENDIF}

{ ---- TLoopSerial ---- }

procedure TLoopSerial.DoOpen;
begin
  FQueue := '';
end;

procedure TLoopSerial.DoClose;
begin
  FQueue := '';
end;

function TLoopSerial.DoRead(Count: Integer): RawByteString;
var
  Clock: TTimeLimit;
begin
  Clock := StartLimit(Timeout);
  { another thread may write meanwhile }
  while (Length(FQueue) < Count) and not Expired(Clock) do
    Sleep(1);
  Result := Copy(FQueue, 1, Count);
  Delete(FQueue, 1, Length(Result));
end;

function TLoopSerial.DoWrite(const Data: RawByteString): Integer;
begin
  FQueue := FQueue + Data;
  Result := Length(Data);
end;

function TLoopSerial.DoInWaiting: Integer;
begin
  Result := Length(FQueue);
end;

procedure TLoopSerial.DoResetInput;
begin
  FQueue := '';
end;

procedure TLoopSerial.DoGetLines(out ACts, ADsr, ARi, ACd: Boolean);
begin
  ACts := Rts;
  ADsr := Dtr;
  ARi := False;
  ACd := True;
end;

{ ---- TSocketSerial ---- }

{$I tcp_client.inc}

procedure TSocketSerial.DoOpen;
const
  SCHEME = 'socket://';
var
  Rest, Host: string;
  P, Number: Integer;
begin
  FBuffer := '';
  Rest := Port;
  if Copy(LowerCase(Rest), 1, Length(SCHEME)) = SCHEME then
    Delete(Rest, 1, Length(SCHEME));
  { the last colon, for an IPv6 address has some of its own }
  P := LastDelimiter(':', Rest);
  Host := Copy(Rest, 1, P - 1);
  Number := StrToIntDef(Copy(Rest, P + 1, MaxInt), -1);
  if (P < 2) or (Number < 0) or (Number > 65535) then
    raise ESerialError.Create('expected a string in the form ' +
      '"socket://<host>:<port>": ' + Port);
  { [::1]:7000 }
  if (Host[1] = '[') and (Host[Length(Host)] = ']') then
    Host := Copy(Host, 2, Length(Host) - 2);
  FSocket := NO_SOCKET;
  try
    FSocket := TcpConnect(Host, Number, 5);
  except
    on E: ESerialError do
      raise ESerialError.Create('Could not open port ' + Port + ': ' +
        E.Message);
  end;
end;

procedure TSocketSerial.DoClose;
begin
  Sockets.CloseSocket(FSocket);
  FSocket := NO_SOCKET;
end;

procedure TSocketSerial.Fetch(const Seconds: Double);
var
  Got: RawByteString;
  Count, Error: Integer;
begin
  { nothing there, or not in time }
  if not TcpWait(FSocket, False, Seconds) then
    Exit;
  Got := '';
  SetLength(Got, 4096);
  Count := Sockets.fpRecv(FSocket, @Got[1], Length(Got), 0);
  if Count < 0 then
  begin
    Error := Sockets.SocketError;
    if MustWait(Error) then
      Exit;
    raise ESerialError.Create('connection failed (' + TcpErrorText(Error) +
      ')');
  end;
  { an empty answer is the end of the connection }
  if Count = 0 then
    raise ESerialError.Create('socket disconnected');
  SetLength(Got, Count);
  FBuffer := FBuffer + Got;
end;

function TSocketSerial.DoRead(Count: Integer): RawByteString;
var
  Clock: TTimeLimit;
begin
  Clock := StartLimit(Timeout);
  while Length(FBuffer) < Count do
  begin
    Fetch(TimeLeft(Clock));
    if (Length(FBuffer) < Count) and Expired(Clock) then
      Break;
  end;
  Result := Copy(FBuffer, 1, Count);
  Delete(FBuffer, 1, Length(Result));
end;

function TSocketSerial.DoWrite(const Data: RawByteString): Integer;
var
  Clock: TTimeLimit;
  Count, Error: Integer;
begin
  Result := 0;
  Clock := StartLimit(WriteTimeout);
  while Result < Length(Data) do
  begin
    Count := Sockets.fpSend(FSocket, @Data[Result + 1],
      Length(Data) - Result, SEND_FLAGS);
    if Count >= 0 then
    begin
      Inc(Result, Count);
      Continue;
    end;
    Error := Sockets.SocketError;
    if not MustWait(Error) then
      raise ESerialError.Create('connection failed (' + TcpErrorText(Error) +
        ')');
    if not TcpWait(FSocket, True, TimeLeft(Clock)) then
      raise ESerialTimeout.Create('Write timeout');
  end;
end;

function TSocketSerial.DoInWaiting: Integer;
begin
  { not when there is something already: the other side may have hung up
    after its last words, and these must still be read }
  if FBuffer = '' then
    Fetch(0);
  Result := Length(FBuffer);
end;

procedure TSocketSerial.DoResetInput;
var
  Before: Integer;
begin
  repeat
    Before := Length(FBuffer);
    Fetch(0);
  until Length(FBuffer) = Before;
  FBuffer := '';
end;

function SerialForUrl(const Url: string; BaudRate: Integer;
  const Timeout: Double): TSerialBase;
var
  Low: string;
  P: Integer;
begin
  Low := LowerCase(Url);
  P := Pos('://', Low);
  if P = 0 then
    Exit(TSerialPort.Create(Url, BaudRate, Timeout));
  Low := Copy(Low, 1, P - 1);
  if Low = 'loop' then
    Result := TLoopSerial.Create(Url, BaudRate, Timeout)
  else if Low = 'socket' then
    Result := TSocketSerial.Create(Url, BaudRate, Timeout)
  else
    raise EPyValueError.Create('invalid URL, protocol ''' + Low +
      ''' not known');
end;

{ ---- The list of ports ---- }

function MakePortInfo(const Device: string): TSerialPortInfo;
begin
  Result := Default(TSerialPortInfo);
  Result.Device := Device;
  Result.Name := Device;
  {$IFDEF UNIX}
  Result.Name := ExtractFileName(Device);
  {$ENDIF}
  Result.Description := 'n/a';
  Result.HardwareId := 'n/a';
end;

procedure ApplyUsbInfo(var Info: TSerialPortInfo);
begin
  { usb_description }
  if Info.InterfaceName <> '' then
    Info.Description := Info.Product + ' - ' + Info.InterfaceName
  else if Info.Product <> '' then
    Info.Description := Info.Product
  else
    Info.Description := Info.Name;
  { usb_info }
  Info.HardwareId := 'USB VID:PID=' + IntToHex(Info.Vid, 4) + ':' +
    IntToHex(Info.Pid, 4);
  if Info.SerialNumber <> '' then
    Info.HardwareId := Info.HardwareId + ' SER=' + Info.SerialNumber;
  if Info.Location <> '' then
    Info.HardwareId := Info.HardwareId + ' LOCATION=' + Info.Location;
end;

function PortText(const Info: TSerialPortInfo): string;
begin
  Result := Info.Device + ' - ' + Info.Description;
end;

{ numsplit: compares runs of digits as numbers. Below 0 if A comes first }
function CompareDevices(const A, B: string): Integer;
var
  I, J, StartI, StartJ: Integer;
  PartA, PartB: string;
begin
  I := 1;
  J := 1;
  while (I <= Length(A)) and (J <= Length(B)) do
  begin
    if (A[I] in ['0'..'9']) and (B[J] in ['0'..'9']) then
    begin
      { leading zeros say nothing }
      while (I < Length(A)) and (A[I] = '0') and (A[I + 1] in ['0'..'9']) do
        Inc(I);
      while (J < Length(B)) and (B[J] = '0') and (B[J + 1] in ['0'..'9']) do
        Inc(J);
      StartI := I;
      while (I <= Length(A)) and (A[I] in ['0'..'9']) do
        Inc(I);
      StartJ := J;
      while (J <= Length(B)) and (B[J] in ['0'..'9']) do
        Inc(J);
      PartA := Copy(A, StartI, I - StartI);
      PartB := Copy(B, StartJ, J - StartJ);
      { the longer number is the larger one }
      Result := Length(PartA) - Length(PartB);
      if Result = 0 then
        Result := CompareStr(PartA, PartB);
    end
    else
    begin
      Result := Ord(A[I]) - Ord(B[J]);
      Inc(I);
      Inc(J);
    end;
    if Result <> 0 then
      Exit;
  end;
  { one is the beginning of the other }
  Result := (Length(A) - I) - (Length(B) - J);
end;

procedure SortPorts(var Infos: TSerialPortInfos);
var
  I, J: Integer;
  Item: TSerialPortInfo;
begin
  { by insertion, as nobody has many ports }
  for I := 1 to High(Infos) do
  begin
    Item := Infos[I];
    J := I - 1;
    while (J >= 0) and (CompareDevices(Infos[J].Device, Item.Device) > 0) do
    begin
      Infos[J + 1] := Infos[J];
      Dec(J);
    end;
    Infos[J + 1] := Item;
  end;
end;

procedure AddPort(var Infos: TSerialPortInfos; const Info: TSerialPortInfo);
begin
  SetLength(Infos, Length(Infos) + 1);
  Infos[High(Infos)] := Info;
end;

{$IFDEF LINUX}
  {$I ports_linux.inc}
{$ENDIF}
{$IFDEF DARWIN}
  {$I ports_darwin.inc}
{$ENDIF}
{$IFDEF WINDOWS}
  {$I ports_windows.inc}
{$ENDIF}

function ComPorts(IncludeLinks: Boolean): TSerialPortInfos;
begin
  {$IFDEF LINUX}
  Result := ComPortsIn('/dev', '/sys', IncludeLinks);
  {$ELSE}
  Result := SystemPorts;
  {$ENDIF}
  SortPorts(Result);
end;

function GrepPorts(const Pattern: string; IncludeLinks: Boolean):
  TSerialPortInfos;
var
  Info: TSerialPortInfo;
  Search: TRePattern;

  function Fits(const Text: string): Boolean;
  var
    Match: TReMatch;
  begin
    Match := Search.Search(Text);
    Result := Match <> nil;
    Match.Free;
  end;

begin
  Result := nil;
  { Re keeps the pattern for the next time, so it is not freed here }
  Search := Re.ReCompile(Pattern, Re.RE_IGNORECASE);
  for Info in ComPorts(IncludeLinks) do
    if Fits(Info.Device) or Fits(Info.Description) or
        Fits(Info.HardwareId) then
      AddPort(Result, Info);
end;

end.
