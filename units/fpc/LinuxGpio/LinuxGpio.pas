unit LinuxGpio;

{ LinuxGpio - the pins, I2C, SPI and PWM of the computer that the program
  runs on: a Raspberry Pi or any other board with Linux 5.10 or newer
  (original code, from the description of the kernel's interfaces in
  linux/gpio.h, linux/i2c-dev.h and linux/spi/spidev.h).

  It needs no other program and no library. The user has to belong to the
  groups gpio, i2c and spi, which the first user of Raspberry Pi OS does. I2C
  and SPI are switched on with raspi-config.

    Chip := TGpioChip.Create;
    Led := TGpioLine.CreateOutput(Chip, 17);
    Button := TGpioLine.CreateInput(Chip, 27, gbPullUp, geBoth);
    Led.Value := True;
    if Button.WaitForEdge(10, Event) then ...

    Bus := TI2cBus.Create(1);
    Data := Bus.ReadRegister($68, $75, 1);

  TGpioChip finds the chip with the pins of the header by its name, also on
  a Raspberry Pi 5. The numbers are those of the chip, GPIO17, and not those
  of the header.

  A pin is given back when its TGpioLine is freed or the program ends. What
  its level is then depends on the board.

  THardwarePwm uses the PWM of the processor. On a Raspberry Pi it has to be
  switched on in config.txt with dtoverlay=pwm-2chan. PWM on other pins,
  timed by software, is in the unit PiRemote.

  The unit compiles on every system, and raises EPyNotImplementedError when
  it is used on another one than Linux. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors;

type
  { What the unit asks from Linux. A test can put another object into the
    variable Kernel below. Every function gives a negative error number when
    it fails }
  TLinuxKernel = class
    function Open(const Path: string): Integer; virtual;
    procedure Close(Fd: Integer); virtual;
    function Ioctl(Fd: Integer; Request: LongWord; Data: Pointer): Integer;
      virtual;
    function Read(Fd: Integer; Data: Pointer; Count: Integer): Integer;
      virtual;
    { 1 when there is something to read, 0 when the time is over; negative
      Seconds wait for ever }
    function Wait(Fd: Integer; const Seconds: Double): Integer; virtual;
  end;

  { what holds a pin when nothing is connected; gbAsIs changes nothing }
  TGpioBias = (gbAsIs, gbNone, gbPullUp, gbPullDown);
  TGpioEdges = (geNone, geRising, geFalling, geBoth);
  { gdOpenDrain can only pull the pin down, gdOpenSource only up }
  TGpioDrive = (gdPushPull, gdOpenDrain, gdOpenSource);

  TGpioLineInfo = record
    Offset: Integer;
    { of the pin, and of the program that uses it }
    Name, Consumer: string;
    InUse, IsOutput, ActiveLow: Boolean;
    Bias: TGpioBias;
  end;

  TGpioEvent = record
    { in nanoseconds since the start of the computer }
    Timestamp: QWord;
    Rising: Boolean;
    { counts the edges; a gap means that some were lost }
    Sequence: LongWord;
  end;

  { one of the /dev/gpiochip* }
  TGpioChip = class
  private
    FFd: Integer;
    FPath, FName, FLabel: string;
    FLineCount: Integer;
  public
    { with '' it takes the chip with the pins of a Raspberry Pi, or
      /dev/gpiochip0 if there is none }
    constructor Create(const APath: string = '');
    destructor Destroy; override;
    function LineInfo(Offset: Integer): TGpioLineInfo;
    { the number of a pin with a name such as 'GPIO17'; -1 if there is
      none }
    function FindLine(const Name: string): Integer;
    property Path: string read FPath;
    property Name: string read FName;
    property ChipLabel: string read FLabel;
    property LineCount: Integer read FLineCount;
  end;

  { one pin in use }
  TGpioLine = class
  private
    FFd: Integer;
    FOffset: Integer;
    FIsOutput: Boolean;
    procedure Request(Chip: TGpioChip; Flags: QWord; DebounceMicros: LongWord;
      High: Boolean; const Consumer: string);
    function GetValue: Boolean;
    procedure SetValue(High: Boolean);
  public
    { with Edges the changes can be waited for. An edge counts when the
      level has stayed for DebounceMicros. With ActiveLow a low level counts
      as True }
    constructor CreateInput(Chip: TGpioChip; AOffset: Integer;
      Bias: TGpioBias = gbAsIs; Edges: TGpioEdges = geNone;
      DebounceMicros: LongWord = 0; ActiveLow: Boolean = False;
      const Consumer: string = 'LinuxGpio');
    constructor CreateOutput(Chip: TGpioChip; AOffset: Integer;
      High: Boolean = False; Drive: TGpioDrive = gdPushPull;
      ActiveLow: Boolean = False; const Consumer: string = 'LinuxGpio');
    { gives the pin back }
    destructor Destroy; override;
    { False when the time is over; negative Seconds wait for ever. Edges are
      kept until they are read }
    function WaitForEdge(const Seconds: Double; out Event: TGpioEvent):
      Boolean;
    property Offset: Integer read FOffset;
    property IsOutput: Boolean read FIsOutput;
    property Value: Boolean read GetValue write SetValue;
  end;

  TI2cAddresses = array of Integer;

  { one of the /dev/i2c-*. An I2C device that does not answer raises an
    EPyOSError }
  TI2cBus = class
  private
    FFd: Integer;
    FPath: string;
    FFunctions: PtrUInt;
    FAddress: Integer;
    { chooses the device for Smbus }
    procedure Select(Address: Integer);
    { one transaction of the simple kind; Data has room for 34 bytes }
    procedure Smbus(Address: Integer; Write: Boolean; Command: Byte;
      Size: LongWord; Data: Pointer);
  public
    constructor Create(BusNumber: Integer);
    constructor CreatePath(const APath: string);
    destructor Destroy; override;
    { writes Data, then reads Count bytes without letting the bus go in
      between. Data may be '', and Count may be 0 }
    function Transfer(Address: Integer; const Data: RawByteString;
      Count: Integer): RawByteString;
    procedure Write(Address: Integer; const Data: RawByteString);
    function Read(Address, Count: Integer): RawByteString;
    { also works with controllers that know the simple transactions of SMBus
      only; these take 32 bytes at once }
    function ReadRegister(Address, Register, Count: Integer): RawByteString;
    procedure WriteRegister(Address, Register: Integer;
      const Data: RawByteString);
    { the addresses from 8 to 119 that answer, as i2cdetect finds them }
    function Scan: TI2cAddresses;
    property Path: string read FPath;
  end;

  { one of the /dev/spidev*.* }
  TSpiDevice = class
  private
    FFd: Integer;
    FPath: string;
    FSpeed: LongWord;
    FMode: Integer;
    procedure SetMode(Value: Integer);
  public
    { Channel is the select line, CE0 or CE1; Speed in Hz; Mode 0 to 3 }
    constructor Create(BusNumber, Channel: Integer;
      ASpeed: LongWord = 500000; AMode: Integer = 0);
    constructor CreatePath(const APath: string; ASpeed: LongWord = 500000;
      AMode: Integer = 0);
    destructor Destroy; override;
    { sends Data and gives what came in at the same time. At most 4096 bytes,
      unless the kernel is told otherwise }
    function Transfer(const Data: RawByteString): RawByteString;
    property Path: string read FPath;
    property Speed: LongWord read FSpeed write FSpeed;
    property Mode: Integer read FMode write SetMode;
  end;

  { a channel of /sys/class/pwm }
  THardwarePwm = class
  private
    FDirectory: string;
    FPeriod, FPulse: Int64;
    procedure Put(const Name, Text: string);
    procedure SetEnabled(Value: Boolean);
    function GetEnabled: Boolean;
  public
    { Directory is another place than /sys/class/pwm, for tests }
    constructor Create(ChipNumber, Channel: Integer;
      const Directory: string = '/sys/class/pwm');
    { switches the pulses off }
    destructor Destroy; override;
    { both in nanoseconds; Pulse is the time that the pin is high }
    procedure SetPulse(const Period, Pulse: Int64);
    { DutyCycle from 0 to 1 }
    procedure SetFrequency(const Hertz, DutyCycle: Double);
    { a servo: 0 to 180 degrees; the pulses are in microseconds }
    procedure SetServo(const Degrees: Double; MinPulse: Integer = 544;
      MaxPulse: Integer = 2400);
    property Enabled: Boolean read GetEnabled write SetEnabled;
    property Period: Int64 read FPeriod;
    property Pulse: Int64 read FPulse;
  end;

var
  { the real one, unless a test changes it }
  Kernel: TLinuxKernel;

implementation

uses
  Classes{$IFDEF LINUX}, BaseUnix{$ENDIF};

const
  { requests of ioctl; the size of the record is part of the number }
  GPIO_GET_CHIP_INFO = LongWord($8044B401);
  GPIO_GET_LINE_INFO = LongWord($C100B405);
  GPIO_GET_LINE = LongWord($C250B407);
  GPIO_GET_VALUES = LongWord($C010B40E);
  GPIO_SET_VALUES = LongWord($C010B40F);
  I2C_SELECT = $0703;
  I2C_FUNCTIONS = $0705;
  I2C_TRANSFER = $0707;
  I2C_SMBUS = $0720;
  SPI_MESSAGE = LongWord($40206B00);
  SPI_SET_MODE = LongWord($40016B01);
  SPI_SET_BITS = LongWord($40016B03);
  SPI_SET_SPEED = LongWord($40046B04);

  { flags of a pin }
  LINE_USED = 1;
  LINE_ACTIVE_LOW = 2;
  LINE_INPUT = 4;
  LINE_OUTPUT = 8;
  LINE_EDGE_RISING = 16;
  LINE_EDGE_FALLING = 32;
  LINE_OPEN_DRAIN = 64;
  LINE_OPEN_SOURCE = 128;
  LINE_PULL_UP = 256;
  LINE_PULL_DOWN = 512;
  LINE_NO_BIAS = 1024;
  { what an attribute sets }
  ATTRIBUTE_VALUES = 2;
  ATTRIBUTE_DEBOUNCE = 3;

  { I2C }
  HAS_PLAIN_I2C = 1;
  HAS_QUICK_WRITE = $10000;
  MESSAGE_READ = 1;
  SMBUS_QUICK = 0;
  SMBUS_BYTE = 1;
  SMBUS_I2C_BLOCK = 8;

type
  { struct gpiochip_info }
  TChipInfoData = packed record
    Name, ChipLabel: array[0..31] of Char;
    Lines: LongWord;
  end;
  { struct gpio_v2_line_attribute }
  TAttributeData = packed record
    Id, Padding: LongWord;
    Value: QWord;
  end;
  { struct gpio_v2_line_info }
  TLineInfoData = packed record
    Name, Consumer: array[0..31] of Char;
    Offset, AttributeCount: LongWord;
    Flags: QWord;
    Attributes: array[0..9] of TAttributeData;
    Padding: array[0..3] of LongWord;
  end;
  { struct gpio_v2_line_config }
  TLineConfigData = packed record
    Flags: QWord;
    AttributeCount: LongWord;
    Padding: array[0..4] of LongWord;
    Attributes: array[0..9] of packed record
      Attribute: TAttributeData;
      { for which of the lines }
      Mask: QWord;
    end;
  end;
  { struct gpio_v2_line_request }
  TLineRequestData = packed record
    Offsets: array[0..63] of LongWord;
    Consumer: array[0..31] of Char;
    Config: TLineConfigData;
    LineCount, EventBufferSize: LongWord;
    Padding: array[0..4] of LongWord;
    Fd: LongInt;
  end;
  { struct gpio_v2_line_values }
  TLineValuesData = packed record
    Bits, Mask: QWord;
  end;
  { struct gpio_v2_line_event }
  TLineEventData = packed record
    Timestamp: QWord;
    Id, Offset, Sequence, LineSequence: LongWord;
    Padding: array[0..5] of LongWord;
  end;
  { struct i2c_msg and struct i2c_rdwr_ioctl_data, with the gaps that the C
    compiler of this computer leaves }
  {$PACKRECORDS C}
  TI2cMessage = record
    Address, Flags, Size: Word;
    Data: Pointer;
  end;
  TI2cTransfer = record
    Messages: Pointer;
    Count: LongWord;
  end;
  { struct i2c_smbus_ioctl_data }
  TSmbusData = record
    ReadWrite, Command: Byte;
    Size: LongWord;
    Data: Pointer;
  end;
  {$PACKRECORDS DEFAULT}
  { struct spi_ioc_transfer }
  TSpiTransfer = packed record
    Send, Receive: QWord;
    Size, Speed: LongWord;
    DelayMicros: Word;
    BitsPerWord, ChipSelectChange, SendWires, ReceiveWires, WordDelay,
      Padding: Byte;
  end;

{ ---- The kernel ---- }

{$IFDEF LINUX}
function c_ioctl(Fd: cint; Request: culong): cint; cdecl; varargs;
  external 'c' name 'ioctl';
{ BaseUnix has its own errno on Linux, this is the one of the C library }
function c_errno: pcint; cdecl; external 'c' name '__errno_location';

const
  { a program that is started later does not get the file }
  O_CLOEXEC = $80000;

function TLinuxKernel.Open(const Path: string): Integer;
begin
  Result := BaseUnix.fpOpen(Path, O_RDWR or O_CLOEXEC);
  if Result < 0 then
    Result := -BaseUnix.fpGetErrno;
end;

procedure TLinuxKernel.Close(Fd: Integer);
begin
  BaseUnix.fpClose(Fd);
end;

function TLinuxKernel.Ioctl(Fd: Integer; Request: LongWord; Data: Pointer):
  Integer;
begin
  repeat
    Result := c_ioctl(Fd, Request, Data);
    if Result < 0 then
      Result := -c_errno()^;
  until Result <> -ESysEINTR;
end;

function TLinuxKernel.Read(Fd: Integer; Data: Pointer; Count: Integer):
  Integer;
begin
  repeat
    Result := BaseUnix.fpRead(Fd, Data, Count);
    if Result < 0 then
      Result := -BaseUnix.fpGetErrno;
  until Result <> -ESysEINTR;
end;

function TLinuxKernel.Wait(Fd: Integer; const Seconds: Double): Integer;
var
  Poll: TPollFd;
  Target: QWord;
  Left: Int64;
begin
  Target := SysUtils.GetTickCount64;
  if Seconds > 0 then
    Target := Target + Round(Seconds * 1000);
  repeat
    Poll.fd := Fd;
    Poll.events := POLLIN;
    Poll.revents := 0;
    Left := -1;
    if Seconds >= 0 then
    begin
      Left := Int64(Target) - Int64(SysUtils.GetTickCount64);
      if Left < 0 then
        Left := 0
      else if Left > MaxInt then
        Left := MaxInt;
    end;
    Result := BaseUnix.fpPoll(@Poll, 1, Left);
    if Result < 0 then
      Result := -BaseUnix.fpGetErrno;
    { a signal interrupts it, and the rest of the time is still to come }
  until Result <> -ESysEINTR;
end;
{$ELSE}
const
  ONLY_LINUX = 'LinuxGpio works on Linux only';

function TLinuxKernel.Open(const Path: string): Integer;
begin
  Result := 0;
  raise EPyNotImplementedError.Create(ONLY_LINUX + ': ' + Path);
end;

{ nothing can be open }
procedure TLinuxKernel.Close(Fd: Integer);
begin
end;

function TLinuxKernel.Ioctl(Fd: Integer; Request: LongWord; Data: Pointer):
  Integer;
begin
  Result := 0;
  raise EPyNotImplementedError.Create(ONLY_LINUX);
end;

function TLinuxKernel.Read(Fd: Integer; Data: Pointer; Count: Integer):
  Integer;
begin
  Result := 0;
  raise EPyNotImplementedError.Create(ONLY_LINUX);
end;

function TLinuxKernel.Wait(Fd: Integer; const Seconds: Double): Integer;
begin
  Result := 0;
  raise EPyNotImplementedError.Create(ONLY_LINUX);
end;
{$ENDIF}

{ raises the error behind a negative result }
function Checked(Value: Integer; const Path: string): Integer;
begin
  Result := Value;
  if Value < 0 then
    raise PyErrors.PyOSError(-Value, '''' + Path + '''');
end;

procedure PutText(const Text: string; var Target: array of Char);
var
  I: Integer;
begin
  { a zero has to stay at the end }
  for I := 0 to High(Target) - 1 do
    if I < Length(Text) then
      Target[I] := Text[I + 1]
    else
      Target[I] := #0;
  Target[High(Target)] := #0;
end;

function GetText(const Source: array of Char): string;
var
  C: Char;
begin
  Result := '';
  for C in Source do
    if C = #0 then
      Exit
    else
      Result := Result + C;
end;

{ ---- TGpioChip ---- }

constructor TGpioChip.Create(const APath: string);
var
  Data: TChipInfoData;
  Number, Fd: Integer;
begin
  inherited Create;
  FFd := -1;
  FPath := APath;
  if FPath = '' then
  begin
    { pinctrl-bcm2835, pinctrl-bcm2711 or pinctrl-rp1: the others drive the
      lamps and the power of the Pi }
    for Number := 0 to 15 do
    begin
      Fd := Kernel.Open('/dev/gpiochip' + IntToStr(Number));
      { the numbers may have gaps }
      if Fd < 0 then
        Continue;
      Data := Default(TChipInfoData);
      if (Kernel.Ioctl(Fd, GPIO_GET_CHIP_INFO, @Data) >= 0) and
          (Pos('pinctrl-', GetText(Data.ChipLabel)) = 1) then
        FPath := '/dev/gpiochip' + IntToStr(Number);
      Kernel.Close(Fd);
      if FPath <> '' then
        Break;
    end;
    if FPath = '' then
      FPath := '/dev/gpiochip0';
  end;
  FFd := Checked(Kernel.Open(FPath), FPath);
  Data := Default(TChipInfoData);
  Checked(Kernel.Ioctl(FFd, GPIO_GET_CHIP_INFO, @Data), FPath);
  FName := GetText(Data.Name);
  FLabel := GetText(Data.ChipLabel);
  FLineCount := Data.Lines;
end;

destructor TGpioChip.Destroy;
begin
  if FFd >= 0 then
    Kernel.Close(FFd);
  inherited Destroy;
end;

function TGpioChip.LineInfo(Offset: Integer): TGpioLineInfo;
var
  Data: TLineInfoData;
begin
  if (Offset < 0) or (Offset >= FLineCount) then
    raise EPyIndexError.CreateFmt('no pin %d, %s has the pins 0 to %d',
      [Offset, FPath, FLineCount - 1]);
  Data := Default(TLineInfoData);
  Data.Offset := Offset;
  Checked(Kernel.Ioctl(FFd, GPIO_GET_LINE_INFO, @Data), FPath);
  Result.Offset := Offset;
  Result.Name := GetText(Data.Name);
  Result.Consumer := GetText(Data.Consumer);
  Result.InUse := Data.Flags and LINE_USED <> 0;
  Result.IsOutput := Data.Flags and LINE_OUTPUT <> 0;
  Result.ActiveLow := Data.Flags and LINE_ACTIVE_LOW <> 0;
  Result.Bias := gbAsIs;
  if Data.Flags and LINE_PULL_UP <> 0 then
    Result.Bias := gbPullUp
  else if Data.Flags and LINE_PULL_DOWN <> 0 then
    Result.Bias := gbPullDown
  else if Data.Flags and LINE_NO_BIAS <> 0 then
    Result.Bias := gbNone;
end;

function TGpioChip.FindLine(const Name: string): Integer;
begin
  for Result := 0 to FLineCount - 1 do
    if LineInfo(Result).Name = Name then
      Exit;
  Result := -1;
end;

{ ---- TGpioLine ---- }

procedure TGpioLine.Request(Chip: TGpioChip; Flags: QWord;
  DebounceMicros: LongWord; High: Boolean; const Consumer: string);
var
  Data: TLineRequestData;

  procedure AddAttribute(Id: LongWord; Value: QWord);
  begin
    with Data.Config do
    begin
      Attributes[AttributeCount].Attribute.Id := Id;
      Attributes[AttributeCount].Attribute.Value := Value;
      { the first line, which is the only one }
      Attributes[AttributeCount].Mask := 1;
      Inc(AttributeCount);
    end;
  end;

begin
  if (FOffset < 0) or (FOffset >= Chip.LineCount) then
    raise EPyIndexError.CreateFmt('no pin %d, %s has the pins 0 to %d',
      [FOffset, Chip.Path, Chip.LineCount - 1]);
  Data := Default(TLineRequestData);
  Data.Offsets[0] := FOffset;
  Data.LineCount := 1;
  Data.Config.Flags := Flags;
  PutText(Consumer, Data.Consumer);
  if FIsOutput then
    AddAttribute(ATTRIBUTE_VALUES, Ord(High))
  else if DebounceMicros > 0 then
    AddAttribute(ATTRIBUTE_DEBOUNCE, DebounceMicros);
  { the line gets a file of its own }
  Checked(Kernel.Ioctl(Chip.FFd, GPIO_GET_LINE, @Data),
    Chip.Path + ' pin ' + IntToStr(FOffset));
  FFd := Data.Fd;
end;

constructor TGpioLine.CreateInput(Chip: TGpioChip; AOffset: Integer;
  Bias: TGpioBias; Edges: TGpioEdges; DebounceMicros: LongWord;
  ActiveLow: Boolean; const Consumer: string);
const
  BIAS_FLAGS: array[TGpioBias] of QWord = (0, LINE_NO_BIAS, LINE_PULL_UP,
    LINE_PULL_DOWN);
  EDGE_FLAGS: array[TGpioEdges] of QWord = (0, LINE_EDGE_RISING,
    LINE_EDGE_FALLING, LINE_EDGE_RISING or LINE_EDGE_FALLING);
var
  Flags: QWord;
begin
  inherited Create;
  FFd := -1;
  FOffset := AOffset;
  Flags := LINE_INPUT or BIAS_FLAGS[Bias] or EDGE_FLAGS[Edges];
  if ActiveLow then
    Flags := Flags or LINE_ACTIVE_LOW;
  Request(Chip, Flags, DebounceMicros, False, Consumer);
end;

constructor TGpioLine.CreateOutput(Chip: TGpioChip; AOffset: Integer;
  High: Boolean; Drive: TGpioDrive; ActiveLow: Boolean;
  const Consumer: string);
const
  DRIVE_FLAGS: array[TGpioDrive] of QWord = (0, LINE_OPEN_DRAIN,
    LINE_OPEN_SOURCE);
var
  Flags: QWord;
begin
  inherited Create;
  FFd := -1;
  FOffset := AOffset;
  FIsOutput := True;
  Flags := LINE_OUTPUT or DRIVE_FLAGS[Drive];
  if ActiveLow then
    Flags := Flags or LINE_ACTIVE_LOW;
  Request(Chip, Flags, 0, High, Consumer);
end;

destructor TGpioLine.Destroy;
begin
  if FFd >= 0 then
    Kernel.Close(FFd);
  inherited Destroy;
end;

function TGpioLine.GetValue: Boolean;
var
  Data: TLineValuesData;
begin
  Data.Bits := 0;
  Data.Mask := 1;
  Checked(Kernel.Ioctl(FFd, GPIO_GET_VALUES, @Data),
    'pin ' + IntToStr(FOffset));
  Result := Data.Bits and 1 <> 0;
end;

procedure TGpioLine.SetValue(High: Boolean);
var
  Data: TLineValuesData;
begin
  Data.Bits := Ord(High);
  Data.Mask := 1;
  Checked(Kernel.Ioctl(FFd, GPIO_SET_VALUES, @Data),
    'pin ' + IntToStr(FOffset));
end;

function TGpioLine.WaitForEdge(const Seconds: Double;
  out Event: TGpioEvent): Boolean;
var
  Data: TLineEventData;
  Path: string;
begin
  Event := Default(TGpioEvent);
  Path := 'pin ' + IntToStr(FOffset);
  if Checked(Kernel.Wait(FFd, Seconds), Path) = 0 then
    Exit(False);
  Data := Default(TLineEventData);
  if Checked(Kernel.Read(FFd, @Data, SizeOf(Data)), Path) <> SizeOf(Data) then
    raise EPyOSError.Create('half an event of ' + Path);
  Event.Timestamp := Data.Timestamp;
  Event.Rising := Data.Id = 1;
  Event.Sequence := Data.LineSequence;
  Result := True;
end;

{ ---- TI2cBus ---- }

constructor TI2cBus.Create(BusNumber: Integer);
begin
  CreatePath('/dev/i2c-' + IntToStr(BusNumber));
end;

constructor TI2cBus.CreatePath(const APath: string);
begin
  inherited Create;
  FPath := APath;
  FAddress := -1;
  FFd := -1;
  FFd := Checked(Kernel.Open(FPath), FPath);
  Checked(Kernel.Ioctl(FFd, I2C_FUNCTIONS, @FFunctions), FPath);
end;

destructor TI2cBus.Destroy;
begin
  if FFd >= 0 then
    Kernel.Close(FFd);
  inherited Destroy;
end;

procedure CheckAddress(Address: Integer);
begin
  if (Address < 0) or (Address > $7F) then
    raise EPyValueError.Create('an I2C address must be 0 to 127');
end;

procedure TI2cBus.Select(Address: Integer);
begin
  CheckAddress(Address);
  if Address = FAddress then
    Exit;
  { here the number itself stands in the place of the pointer }
  Checked(Kernel.Ioctl(FFd, I2C_SELECT, Pointer(PtrUInt(Address))), FPath);
  FAddress := Address;
end;

procedure TI2cBus.Smbus(Address: Integer; Write: Boolean; Command: Byte;
  Size: LongWord; Data: Pointer);
var
  Request: TSmbusData;
begin
  Select(Address);
  Request := Default(TSmbusData);
  Request.ReadWrite := Ord(not Write);
  Request.Command := Command;
  Request.Size := Size;
  Request.Data := Data;
  Checked(Kernel.Ioctl(FFd, I2C_SMBUS, @Request),
    FPath + ' address ' + IntToStr(Address));
end;

function TI2cBus.Transfer(Address: Integer; const Data: RawByteString;
  Count: Integer): RawByteString;
var
  Messages: array[0..1] of TI2cMessage;
  Request: TI2cTransfer;
  Used: Integer;
begin
  CheckAddress(Address);
  if (Count < 0) or (Count > 8192) or (Length(Data) > 8192) then
    raise EPyValueError.Create('at most 8192 bytes at once');
  Messages[0] := Default(TI2cMessage);
  Messages[1] := Default(TI2cMessage);
  Used := 0;
  { without any bytes it is a write that only asks for the device }
  if (Data <> '') or (Count = 0) then
  begin
    Messages[Used].Address := Address;
    Messages[Used].Size := Length(Data);
    Messages[Used].Data := PChar(Data);
    Inc(Used);
  end;
  Result := '';
  SetLength(Result, Count);
  if Count > 0 then
  begin
    Messages[Used].Address := Address;
    Messages[Used].Flags := MESSAGE_READ;
    Messages[Used].Size := Count;
    Messages[Used].Data := @Result[1];
    Inc(Used);
  end;
  Request := Default(TI2cTransfer);
  Request.Messages := @Messages;
  Request.Count := Used;
  Checked(Kernel.Ioctl(FFd, I2C_TRANSFER, @Request),
    FPath + ' address ' + IntToStr(Address));
end;

procedure TI2cBus.Write(Address: Integer; const Data: RawByteString);
begin
  Transfer(Address, Data, 0);
end;

function TI2cBus.Read(Address, Count: Integer): RawByteString;
begin
  if Count < 1 then
    raise EPyValueError.Create('Count must be 1 or more');
  Result := Transfer(Address, '', Count);
end;

procedure CheckRegister(Register: Integer);
begin
  if (Register < 0) or (Register > $FF) then
    raise EPyValueError.Create('a register must be 0 to 255');
end;

function TI2cBus.ReadRegister(Address, Register, Count: Integer):
  RawByteString;
var
  { the number of bytes, and then the bytes }
  Block: array[0..33] of Byte;
  Part, I: Integer;
begin
  CheckRegister(Register);
  if Count < 1 then
    raise EPyValueError.Create('Count must be 1 or more');
  if FFunctions and HAS_PLAIN_I2C <> 0 then
    Exit(Transfer(Address, Chr(Register), Count));
  Result := '';
  while Length(Result) < Count do
  begin
    Part := Count - Length(Result);
    if Part > 32 then
      Part := 32;
    FillChar(Block, SizeOf(Block), 0);
    Block[0] := Part;
    Smbus(Address, False, (Register + Length(Result)) and $FF,
      SMBUS_I2C_BLOCK, @Block);
    for I := 1 to Part do
      Result := Result + Chr(Block[I]);
  end;
end;

procedure TI2cBus.WriteRegister(Address, Register: Integer;
  const Data: RawByteString);
var
  Block: array[0..33] of Byte;
  I: Integer;
begin
  CheckRegister(Register);
  if FFunctions and HAS_PLAIN_I2C <> 0 then
  begin
    Transfer(Address, Chr(Register) + Data, 0);
    Exit;
  end;
  if (Data = '') or (Length(Data) > 32) then
    raise EPyValueError.Create('this controller takes 1 to 32 bytes at once');
  FillChar(Block, SizeOf(Block), 0);
  Block[0] := Length(Data);
  for I := 1 to Length(Data) do
    Block[I] := Ord(Data[I]);
  Smbus(Address, True, Register, SMBUS_I2C_BLOCK, @Block);
end;

function TI2cBus.Scan: TI2cAddresses;
var
  Address: Integer;
  Block: array[0..33] of Byte;
begin
  Result := nil;
  for Address := 8 to 119 do
  begin
    try
      { An empty write would confuse some memories at $50 to $5F and make
        some chips at $30 to $37 write; these are read instead. That is how
        i2cdetect does it }
      if (FFunctions and HAS_QUICK_WRITE = 0) or
          (Address in [$30..$37, $50..$5F]) then
        Smbus(Address, False, 0, SMBUS_BYTE, @Block)
      else
        Smbus(Address, True, 0, SMBUS_QUICK, nil);
    except
      { nobody there, or a driver of the kernel uses it }
      on EPyOSError do
        Continue;
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Address;
  end;
end;

{ ---- TSpiDevice ---- }

constructor TSpiDevice.Create(BusNumber, Channel: Integer; ASpeed: LongWord;
  AMode: Integer);
begin
  CreatePath(Format('/dev/spidev%d.%d', [BusNumber, Channel]), ASpeed,
    AMode);
end;

constructor TSpiDevice.CreatePath(const APath: string; ASpeed: LongWord;
  AMode: Integer);
var
  Bits: Byte;
begin
  inherited Create;
  FPath := APath;
  FSpeed := ASpeed;
  FFd := -1;
  FFd := Checked(Kernel.Open(FPath), FPath);
  SetMode(AMode);
  Bits := 8;
  Checked(Kernel.Ioctl(FFd, SPI_SET_BITS, @Bits), FPath);
  Checked(Kernel.Ioctl(FFd, SPI_SET_SPEED, @ASpeed), FPath);
end;

destructor TSpiDevice.Destroy;
begin
  if FFd >= 0 then
    Kernel.Close(FFd);
  inherited Destroy;
end;

procedure TSpiDevice.SetMode(Value: Integer);
var
  Data: Byte;
begin
  if (Value < 0) or (Value > 3) then
    raise EPyValueError.Create('an SPI mode must be 0 to 3');
  Data := Value;
  Checked(Kernel.Ioctl(FFd, SPI_SET_MODE, @Data), FPath);
  FMode := Value;
end;

function TSpiDevice.Transfer(const Data: RawByteString): RawByteString;
var
  Request: TSpiTransfer;
begin
  Result := '';
  if Data = '' then
    Exit;
  SetLength(Result, Length(Data));
  Request := Default(TSpiTransfer);
  Request.Send := PtrUInt(@Data[1]);
  Request.Receive := PtrUInt(@Result[1]);
  Request.Size := Length(Data);
  Request.Speed := FSpeed;
  Request.BitsPerWord := 8;
  Checked(Kernel.Ioctl(FFd, SPI_MESSAGE, @Request), FPath);
end;

{ ---- THardwarePwm ---- }

constructor THardwarePwm.Create(ChipNumber, Channel: Integer;
  const Directory: string);
var
  Chip: string;
  Tries: Integer;
begin
  inherited Create;
  Chip := Directory + '/pwmchip' + IntToStr(ChipNumber);
  if not SysUtils.DirectoryExists(Chip) then
    raise PyErrors.PyOSError(2, '''' + Chip + '''');
  FDirectory := Chip + '/pwm' + IntToStr(Channel);
  if SysUtils.DirectoryExists(FDirectory) then
    Exit;
  Chip := FDirectory;
  FDirectory := ExtractFileDir(FDirectory);
  Put('export', IntToStr(Channel));
  FDirectory := Chip;
  { after a moment the system also gives the files to the group gpio }
  for Tries := 1 to 100 do
  begin
    if SysUtils.FileExists(FDirectory + '/enable') and
        not SysUtils.FileIsReadOnly(FDirectory + '/enable') then
      Break;
    Sleep(10);
  end;
end;

destructor THardwarePwm.Destroy;
begin
  { a destructor must not raise }
  try
    if FPeriod > 0 then
      Enabled := False;
  except
    on EStreamError do ;
    on EPyOSError do ;
  end;
  inherited Destroy;
end;

procedure THardwarePwm.Put(const Name, Text: string);
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(FDirectory + '/' + Name, fmOpenWrite);
  try
    Stream.WriteBuffer(Text[1], Length(Text));
  finally
    Stream.Free;
  end;
end;

procedure THardwarePwm.SetPulse(const Period, Pulse: Int64);
begin
  if (Period < 1) or (Pulse < 0) or (Pulse > Period) then
    raise EPyValueError.Create('the pulse must be 0 to the period');
  { the kernel never lets the pulse be longer than the period, not even in
    between, so the order depends on the values before }
  if FPeriod = 0 then
  begin
    { they are not known, but a pulse of 0 fits always. This fails when there
      was no period yet, and then the pulse is 0 already }
    try
      Put('duty_cycle', '0');
    except
      on EStreamError do ;
    end;
  end
  else if Period < FPulse then
    Put('duty_cycle', IntToStr(Pulse));
  Put('period', IntToStr(Period));
  Put('duty_cycle', IntToStr(Pulse));
  FPeriod := Period;
  FPulse := Pulse;
end;

procedure THardwarePwm.SetFrequency(const Hertz, DutyCycle: Double);
begin
  if not (Hertz > 0) or not ((DutyCycle >= 0) and (DutyCycle <= 1)) then
    raise EPyValueError.Create('the frequency must be above 0 and the duty ' +
      'cycle 0 to 1');
  SetPulse(Round(1e9 / Hertz), Trunc(DutyCycle * Round(1e9 / Hertz)));
end;

procedure THardwarePwm.SetServo(const Degrees: Double; MinPulse,
  MaxPulse: Integer);
begin
  if not ((Degrees >= 0) and (Degrees <= 180)) then
    raise EPyValueError.Create('a servo takes 0 to 180 degrees');
  { fifty pulses in a second }
  SetPulse(20000000,
    Round((MinPulse + (MaxPulse - MinPulse) * Degrees / 180) * 1000));
end;

procedure THardwarePwm.SetEnabled(Value: Boolean);
begin
  if Value and (FPeriod = 0) then
    raise EPyValueError.Create('set a frequency first');
  Put('enable', IntToStr(Ord(Value)));
end;

function THardwarePwm.GetEnabled: Boolean;
var
  Text: TextFile;
  Line: string;
begin
  AssignFile(Text, FDirectory + '/enable');
  Reset(Text);
  ReadLn(Text, Line);
  CloseFile(Text);
  Result := Trim(Line) = '1';
end;

initialization
  Kernel := TLinuxKernel.Create;

finalization
  Kernel.Free;
end.
