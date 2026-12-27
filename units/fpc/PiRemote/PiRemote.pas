unit PiRemote;

{ PiRemote - the pins, I2C, SPI and serial lines of a Raspberry Pi, used on
  the Pi itself or from another computer. After the Python module rgpio
  0.2.2 by joan2937 (public domain, the Unlicense).

  The work is done by the program rgpiod on the Pi, which also knows the
  Raspberry Pi 5:

    sudo apt install rgpiod
    sudo systemctl enable --now rgpiod

  It then listens to programs on the Pi only. From another computer the safe
  way is a tunnel, after which the Pi answers at 'localhost':

    ssh -L 8889:localhost:8889 pi@raspberrypi

  or it may listen to all computers, see DAEMON_OPTS in /etc/default/rgpiod;
  then everybody in the network can use the pins.

    Pi := TPiRemote.Create('localhost');
    try
      Pi.ClaimOutput(17);
      Pi.GpioWrite(17, True);
    finally
      Pi.Free;
    end;

  The pins have the numbers of the chip, GPIO17, and not those of the
  header.

  Differences from rgpio:
  - The chip with the pins of the header is found by its name. It is another
    one on a Raspberry Pi 5, so nothing has to be changed for it. ChipNumber
    chooses another chip.
  - Alerts are read with ReadAlert instead of by callbacks from a thread.
  - An error raises EPiRemoteError always.
  Not here: groups of pins, waves, scripts, files, shell commands, shares
  and the settings of rgpiod. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors, SerialPort;

const
  { for Flags of the Claim methods; add them }
  SET_ACTIVE_LOW = 4;
  SET_OPEN_DRAIN = 8;
  SET_OPEN_SOURCE = 16;
  SET_PULL_UP = 32;
  SET_PULL_DOWN = 64;
  SET_PULL_NONE = 128;

  { for ClaimAlert }
  RISING_EDGE = 1;
  FALLING_EDGE = 2;
  BOTH_EDGES = 3;

  { the Level of an alert that says that nothing has happened }
  WATCHDOG_LEVEL = 2;

  { bits of GetMode }
  MODE_IN_USE = 1;
  MODE_OUTPUT = 2;
  MODE_PULL_UP = 32;
  MODE_PULL_DOWN = 64;
  { this program has claimed it }
  MODE_OWN_INPUT = 256;
  MODE_OWN_OUTPUT = 512;
  MODE_OWN_ALERT = 1024;

  { error numbers that a program may want to know }
  BAD_HANDLE = -5;
  I2C_WRITE_FAILED = -41;
  I2C_READ_FAILED = -42;
  BAD_GPIO_NUMBER = -73;
  CANNOT_OPEN_CHIP = -78;
  GPIO_BUSY = -79;
  GPIO_NOT_ALLOCATED = -80;
  NO_PERMISSIONS = -93;

  { ChipNumber when the chip shall be found }
  FIND_CHIP = -1;

type
  { rgpio.error, with the number of rgpiod; 0 if there is none }
  EPiRemoteError = class(EPyRuntimeError)
  public
    Code: Integer;
    constructor CreateCode(ACode: Integer);
  end;

  { gpio_get_chip_info }
  TPiChipInfo = record
    Lines: Integer;
    Name, ChipLabel: string;
  end;

  { gpio_get_line_info }
  TPiLineInfo = record
    { bits as in GetMode }
    Flags: LongWord;
    { of the line, and of the program that uses it }
    Name, User: string;
  end;

  TPiAlert = record
    { in nanoseconds; when 0 was depends on the version of Linux }
    Tick: QWord;
    Chip, Gpio: Integer;
    { 0, 1 or WATCHDOG_LEVEL }
    Level: Integer;
  end;

  { rgpio.sbc }
  TPiRemote = class
  private
    { rgpiod tells of alerts on a second connection }
    FCommands, FNotes: TSerialBase;
    FReplyTimeout: Double;
    FNotesHandle: Integer;
    FNotesBuffer: RawByteString;
    FChipNumber, FChip: Integer;
    { sends a command. Words are its numbers, Tail bytes behind them }
    function Command(Port: TSerialBase; Number: Integer;
      const Words: array of LongWord; const Tail: RawByteString = ''):
      Integer;
    { the same for a command that gives bytes }
    function CommandBytes(Number: Integer; const Words: array of LongWord;
      const Tail: RawByteString = ''): RawByteString;
    function ReadExactly(Port: TSerialBase; Count: Integer): RawByteString;
    function OpenChip(Number: Integer): Integer;
    procedure CloseChip(Handle: Integer);
    function InfoOf(Handle: Integer): TPiChipInfo;
    { the handle of the chip in use; opens it when it is needed first }
    function Chip: Integer;
    procedure SetChipNumber(Value: Integer);
    function GetChipNumber: Integer;
    procedure LogIn;
  public
    { with '' and 0 it takes LG_ADDR and LG_PORT of the environment, or
      localhost and 8889; LG_USER logs in as SetUser does }
    constructor Create(const Host: string = ''; PortNumber: Integer = 0);
    { with two connections to rgpiod, which then belong to this object }
    constructor CreateOn(Commands, Notes: TSerialBase);
    { frees all pins, too }
    destructor Destroy; override;

    { ---- pins ---- }
    { a pin should be claimed before it is used }
    procedure ClaimInput(Gpio: Integer; Flags: Integer = 0);
    procedure ClaimOutput(Gpio: Integer; Level: Boolean = False;
      Flags: Integer = 0);
    { an input that tells of its changes, see ReadAlert }
    procedure ClaimAlert(Gpio: Integer; Edges: Integer = BOTH_EDGES;
      Flags: Integer = 0);
    procedure FreeGpio(Gpio: Integer);
    function GpioRead(Gpio: Integer): Boolean;
    procedure GpioWrite(Gpio: Integer; Level: Boolean);
    function GetMode(Gpio: Integer): LongWord;
    { waits for the next alert; False when the time is over }
    function ReadAlert(const Timeout: Double; out Alert: TPiAlert): Boolean;
    { an edge counts when the level has stayed for so many microseconds }
    procedure SetDebounce(Gpio, Micros: Integer);
    { an alert with WATCHDOG_LEVEL when there was none for so long }
    procedure SetWatchdog(Gpio, Micros: Integer);

    { ---- pulses, timed by software: good for lamps and motors ---- }
    { tx_pwm: Frequency 0.1 to 10000 Hz, or 0 for off; DutyCycle in percent;
      Cycles 0 goes on for ever }
    procedure Pwm(Gpio: Integer; const Frequency, DutyCycle: Double;
      Offset: Integer = 0; Cycles: Integer = 0);
    { tx_servo: PulseWidth 500 to 2500 microseconds, or 0 for off }
    procedure Servo(Gpio, PulseWidth: Integer; Frequency: Integer = 50;
      Offset: Integer = 0; Cycles: Integer = 0);
    { are there pulses that are not sent yet? }
    function PwmBusy(Gpio: Integer): Boolean;

    { ---- I2C. Open gives the handle for the other methods ---- }
    function I2cOpen(Bus, Address: Integer; Flags: Integer = 0): Integer;
    procedure I2cClose(Handle: Integer);
    function I2cReadDevice(Handle, Count: Integer): RawByteString;
    procedure I2cWriteDevice(Handle: Integer; const Data: RawByteString);
    procedure I2cWriteQuick(Handle: Integer; Bit: Boolean);
    function I2cReadByte(Handle: Integer): Byte;
    procedure I2cWriteByte(Handle: Integer; Value: Byte);
    function I2cReadByteData(Handle, Register: Integer): Byte;
    procedure I2cWriteByteData(Handle, Register: Integer; Value: Byte);
    function I2cReadWordData(Handle, Register: Integer): Word;
    procedure I2cWriteWordData(Handle, Register: Integer; Value: Word);
    { up to 32 bytes }
    function I2cReadBlockData(Handle, Register, Count: Integer):
      RawByteString;
    procedure I2cWriteBlockData(Handle, Register: Integer;
      const Data: RawByteString);

    { ---- SPI ---- }
    { Mode is 0 to 3 }
    function SpiOpen(Device, Channel, Baud: Integer; Mode: Integer = 0):
      Integer;
    procedure SpiClose(Handle: Integer);
    function SpiRead(Handle, Count: Integer): RawByteString;
    procedure SpiWrite(Handle: Integer; const Data: RawByteString);
    { sends Data and gives what came in at the same time }
    function SpiXfer(Handle: Integer; const Data: RawByteString):
      RawByteString;

    { ---- a serial line of the Pi ---- }
    function SerialOpen(const Device: string; Baud: Integer): Integer;
    procedure SerialClose(Handle: Integer);
    { what is there already, up to Count bytes }
    function SerialRead(Handle: Integer; Count: Integer = 1000):
      RawByteString;
    procedure SerialWrite(Handle: Integer; const Data: RawByteString);
    function SerialDataAvailable(Handle: Integer): Integer;

    { ---- the Pi ---- }
    function SbcName: string;
    function ChipInfo: TPiChipInfo;
    function LineInfo(Gpio: Integer): TPiLineInfo;
    { needed if rgpiod runs with access control. Secret is the one of the
      user in .lg_secret on the Pi. False if it was not accepted }
    function SetUser(const User, Secret: string): Boolean;
    { the chip whose pins are used: 0 for /dev/gpiochip0. Pins of another
      chip that are claimed stay as they are }
    property ChipNumber: Integer read GetChipNumber write SetChipNumber;
    { in seconds }
    property ReplyTimeout: Double read FReplyTimeout write FReplyTimeout;
  end;

{ error_text }
function ErrorText(Code: Integer): string;

implementation

uses
  MD5;

const
  MAGIC = 1818715245;
  { a reply is a status and twelve bytes that say nothing }
  REPLY_SIZE = 16;
  ALERT_SIZE = 16;

  CMD_GO = 10;
  CMD_GC = 11;
  CMD_GSIX = 12;
  CMD_GSOX = 13;
  CMD_GSAX = 14;
  CMD_GSF = 15;
  CMD_GR = 19;
  CMD_GW = 20;
  CMD_PX = 24;
  CMD_SX = 25;
  CMD_GBUSY = 27;
  CMD_GDEB = 29;
  CMD_GWDOG = 30;
  CMD_GIC = 31;
  CMD_GIL = 32;
  CMD_GMODE = 33;
  CMD_I2CO = 40;
  CMD_I2CC = 41;
  CMD_I2CRD = 42;
  CMD_I2CWD = 43;
  CMD_I2CWQ = 44;
  CMD_I2CRS = 45;
  CMD_I2CWS = 46;
  CMD_I2CRB = 47;
  CMD_I2CWB = 48;
  CMD_I2CRW = 49;
  CMD_I2CWW = 50;
  CMD_I2CRI = 53;
  CMD_I2CWI = 54;
  CMD_NC = 71;
  CMD_SERO = 90;
  CMD_SERC = 91;
  CMD_SERR = 94;
  CMD_SERW = 95;
  CMD_SERDA = 96;
  CMD_SPIO = 100;
  CMD_SPIC = 101;
  CMD_SPIR = 102;
  CMD_SPIW = 103;
  CMD_SPIX = 104;
  CMD_NOIB = 117;
  CMD_SBC = 120;
  CMD_FREE = 121;
  CMD_USER = 131;
  CMD_PASSW = 132;

  { by the negative of their number }
  ERROR_TEXTS: array[0..105] of string = (
    'No error',
    'initialisation failed',
    'micros not 0-999999',
    'can not open pathname',
    'no handle available',
    'unknown handle',
    'socket port not 1024-32000',
    'GPIO operation not permitted',
    'one or more GPIO not permitted',
    'invalid script',
    'bad tx type for GPIO and group',
    'GPIO already in use',
    'script parameter id not 0-9',
    'script has duplicate tag',
    'script has too many tags',
    'illegal script command',
    'script variable id not 0-149',
    'no more room for scripts',
    'can not allocate temporary memory',
    'socket read failed',
    'socket write failed',
    'too many script parameters (> 10)',
    'script initialising',
    'script has unresolved tag',
    'bad MICS delay (too large)',
    'bad MILS delay (too large)',
    'can not open I2C device',
    'can not open serial device',
    'can not open SPI device',
    'bad I2C bus',
    'bad I2C address',
    'bad SPI channel',
    'bad I2C open flags',
    'bad SPI open flags',
    'bad serial open flags',
    'bad SPI speed',
    'bad serial device name',
    'bad serial baud rate',
    'bad file parameter',
    'bad I2C parameter',
    'bad serial parameter',
    'i2c write failed',
    'i2c read failed',
    'bad SPI count',
    'ser write failed',
    'ser read failed',
    'ser read no data available',
    'unknown command',
    'spi xfer/read/write failed',
    'bad (NULL) pointer',
    'socket/pipe message too big',
    'bad memory allocation mode',
    'too many I2C transaction segments',
    'an I2C transaction segment failed',
    'SMBus command not supported by driver',
    'bad I2C write length',
    'bad I2C read length',
    'bad I2C command',
    'file open failed',
    'bad file mode',
    'bad file flag',
    'bad file read',
    'bad file write',
    'file not open for read',
    'file not open for write',
    'bad file seek',
    'no files match pattern',
    'no permission to access file',
    'file is a directory',
    'bad shell return status',
    'bad script name',
    'Python socket command interrupted',
    'bad event request',
    'bad GPIO number',
    'bad group size',
    'bad lineinfo IOCTL',
    'bad GPIO read',
    'bad GPIO write',
    'can not open gpiochip',
    'GPIO busy',
    'GPIO not allocated',
    'not a gpiochip',
    'not enough memory',
    'GPIO poll failed',
    'too many GPIO',
    'unexpected error',
    'bad PWM micros',
    'GPIO not the group leader',
    'SPI iOCTL failed',
    'bad gpiochip',
    'bad chipinfo IOCTL',
    'bad configuration file',
    'bad configuration value',
    'no permission to perform action',
    'bad user name',
    'bad secret for user',
    'TX queue full',
    'bad configuration id',
    'bad debounce microseconds',
    'bad watchdog microseconds',
    'bad servo frequency',
    'bad servo pulsewidth',
    'bad PWM frequency',
    'bad PWM dutycycle',
    'GPIO not set as an output',
    'can not set a group to alert');

function ErrorText(Code: Integer): string;
begin
  Result := 'unknown error';
  if (Code <= 0) and (Code >= -High(ERROR_TEXTS)) then
    Result := ERROR_TEXTS[-Code];
end;

constructor EPiRemoteError.CreateCode(ACode: Integer);
begin
  inherited Create(ErrorText(ACode));
  Code := ACode;
end;

{ ---- Numbers as bytes; the lowest byte comes first on every Pi ---- }

function PutLong(Value: LongWord): RawByteString;
begin
  Result := Chr(Value and $FF) + Chr((Value shr 8) and $FF) +
    Chr((Value shr 16) and $FF) + Chr(Value shr 24);
end;

function PutWord(Value: Word): RawByteString;
begin
  Result := Chr(Value and $FF) + Chr(Value shr 8);
end;

function GetLong(const Data: RawByteString; Position: Integer): LongWord;
begin
  Result := Ord(Data[Position]) or (LongWord(Ord(Data[Position + 1])) shl 8)
    or (LongWord(Ord(Data[Position + 2])) shl 16) or
    (LongWord(Ord(Data[Position + 3])) shl 24);
end;

{ a text of 32 bytes, which ends at the first zero }
function GetName(const Data: RawByteString; Position: Integer): string;
begin
  Result := Copy(Data, Position, 32);
  if Pos(#0, Result) > 0 then
    SetLength(Result, Pos(#0, Result) - 1);
end;

{ ---- The connection ---- }

constructor TPiRemote.Create(const Host: string; PortNumber: Integer);
var
  Url: string;
  Commands, Notes: TSerialBase;
begin
  Url := Host;
  if Url = '' then
    Url := SysUtils.GetEnvironmentVariable('LG_ADDR');
  if Url = '' then
    Url := 'localhost';
  if PortNumber = 0 then
    PortNumber := StrToIntDef(
      SysUtils.GetEnvironmentVariable('LG_PORT'), 8889);
  Url := 'socket://' + Url + ':' + IntToStr(PortNumber);
  Commands := SerialPort.SerialForUrl(Url);
  try
    Notes := SerialPort.SerialForUrl(Url);
  except
    Commands.Free;
    raise;
  end;
  CreateOn(Commands, Notes);
  LogIn;
end;

constructor TPiRemote.CreateOn(Commands, Notes: TSerialBase);
begin
  inherited Create;
  FCommands := Commands;
  FNotes := Notes;
  FReplyTimeout := 5;
  FChipNumber := FIND_CHIP;
  FChip := -1;
  { this connection only listens from now on }
  FNotesHandle := -1;
  FNotesHandle := Command(FNotes, CMD_NOIB, []);
end;

destructor TPiRemote.Destroy;
begin
  { a destructor must not raise; the Pi may be gone }
  try
    { there are none if the constructor has failed }
    if (FCommands <> nil) and (FNotesHandle >= 0) then
    begin
      Command(FCommands, CMD_NC, [FNotesHandle]);
      Command(FCommands, CMD_FREE, []);
    end;
  except
    on ESerialError do ;
    on EPiRemoteError do ;
  end;
  FCommands.Free;
  FNotes.Free;
  inherited Destroy;
end;

{ LG_USER of the environment, with the secret of ~/.lg_secret }
procedure TPiRemote.LogIn;
var
  User, Line: string;
  Text: TextFile;
  P: Integer;
begin
  User := Trim(SysUtils.GetEnvironmentVariable('LG_USER'));
  if User = '' then
    Exit;
  AssignFile(Text, IncludeTrailingPathDelimiter(SysUtils.GetUserDir) +
    '.lg_secret');
  Reset(Text);
  try
    while not Eof(Text) do
    begin
      ReadLn(Text, Line);
      P := Pos('=', Line);
      if (P > 0) and (Trim(Copy(Line, 1, P - 1)) = User) then
      begin
        SetUser(User, Trim(Copy(Line, P + 1, MaxInt)));
        Break;
      end;
    end;
  finally
    CloseFile(Text);
  end;
end;

function TPiRemote.ReadExactly(Port: TSerialBase; Count: Integer):
  RawByteString;
begin
  Port.Timeout := FReplyTimeout;
  Result := Port.Read(Count);
  if Length(Result) < Count then
    raise EPiRemoteError.Create('no answer from rgpiod at ' + Port.Port);
end;

function TPiRemote.Command(Port: TSerialBase; Number: Integer;
  const Words: array of LongWord; const Tail: RawByteString): Integer;
var
  Extension: RawByteString;
  Value: LongWord;
  Reply: RawByteString;
begin
  Extension := '';
  for Value in Words do
    Extension := Extension + PutLong(Value);
  Extension := Extension + Tail;
  { magic, size, command, and how many numbers of 8, 4 and 2 bytes }
  Port.Write(PutLong(MAGIC) + PutLong(Length(Extension)) + PutWord(Number) +
    PutWord(0) + PutWord(Length(Words)) + PutWord(0) + Extension);
  Reply := ReadExactly(Port, REPLY_SIZE);
  Result := LongInt(GetLong(Reply, 1));
  if Result < 0 then
    raise EPiRemoteError.CreateCode(Result);
end;

function TPiRemote.CommandBytes(Number: Integer;
  const Words: array of LongWord; const Tail: RawByteString): RawByteString;
var
  Count: Integer;
begin
  { the status is the number of bytes that follow }
  Count := Command(FCommands, Number, Words, Tail);
  Result := '';
  if Count > 0 then
    Result := ReadExactly(FCommands, Count);
end;

function TPiRemote.SbcName: string;
begin
  Result := CommandBytes(CMD_SBC, []);
end;

function TPiRemote.SetUser(const User, Secret: string): Boolean;
var
  Salt, Name, Answer: string;
begin
  { both sides choose a salt, and only a digest of the secret travels }
  Salt := LowerCase(IntToHex(SerialPort.MonotonicNs and $FFFFFFFFFFFFFFF, 15));
  Name := Trim(User);
  if Name = '' then
    Name := 'default';
  Answer := CommandBytes(CMD_USER, [], Salt + '.' + Name);
  Answer := Copy(Answer, 1, 15);
  Result := Command(FCommands, CMD_PASSW, [],
    MD5.MD5Print(MD5.MD5String(Salt + Secret + Answer))) <> 0;
end;

{ ---- Chips ---- }

function TPiRemote.OpenChip(Number: Integer): Integer;
begin
  Result := Command(FCommands, CMD_GO, [Number]);
end;

procedure TPiRemote.CloseChip(Handle: Integer);
begin
  Command(FCommands, CMD_GC, [Handle]);
end;

function TPiRemote.InfoOf(Handle: Integer): TPiChipInfo;
var
  Data: RawByteString;
begin
  Data := CommandBytes(CMD_GIC, [Handle]);
  if Length(Data) < 68 then
    raise EPiRemoteError.Create('not a description of a chip');
  Result.Lines := GetLong(Data, 1);
  Result.Name := GetName(Data, 5);
  Result.ChipLabel := GetName(Data, 37);
end;

function TPiRemote.Chip: Integer;
var
  Number, Handle: Integer;
begin
  if FChip >= 0 then
    Exit(FChip);
  if FChipNumber <> FIND_CHIP then
  begin
    FChip := OpenChip(FChipNumber);
    Exit(FChip);
  end;
  { pinctrl-bcm2835, pinctrl-bcm2711 or pinctrl-rp1: the others drive the
    lamps and the power of the Pi }
  for Number := 0 to 15 do
  begin
    try
      Handle := OpenChip(Number);
    except
      { the numbers may have gaps }
      on E: EPiRemoteError do
        if E.Code = CANNOT_OPEN_CHIP then
          Continue
        else
          raise;
    end;
    if Pos('pinctrl-', InfoOf(Handle).ChipLabel) = 1 then
    begin
      FChipNumber := Number;
      FChip := Handle;
      Exit(FChip);
    end;
    CloseChip(Handle);
  end;
  raise EPiRemoteError.Create('no chip with the pins of a Raspberry Pi: ' +
    'set ChipNumber');
end;

procedure TPiRemote.SetChipNumber(Value: Integer);
begin
  { the old one stays open, for its pins may be in use }
  FChip := -1;
  FChipNumber := Value;
end;

function TPiRemote.GetChipNumber: Integer;
begin
  Chip;
  Result := FChipNumber;
end;

function TPiRemote.ChipInfo: TPiChipInfo;
begin
  Result := InfoOf(Chip);
end;

function TPiRemote.LineInfo(Gpio: Integer): TPiLineInfo;
var
  Data: RawByteString;
begin
  Data := CommandBytes(CMD_GIL, [Chip, Gpio]);
  if Length(Data) < 72 then
    raise EPiRemoteError.Create('not a description of a line');
  Result.Flags := GetLong(Data, 5);
  Result.Name := GetName(Data, 9);
  Result.User := GetName(Data, 41);
end;

{ ---- Pins ---- }

procedure TPiRemote.ClaimInput(Gpio, Flags: Integer);
begin
  Command(FCommands, CMD_GSIX, [Chip, Flags, Gpio]);
end;

procedure TPiRemote.ClaimOutput(Gpio: Integer; Level: Boolean;
  Flags: Integer);
begin
  Command(FCommands, CMD_GSOX, [Chip, Flags, Gpio, Ord(Level)]);
end;

procedure TPiRemote.ClaimAlert(Gpio, Edges, Flags: Integer);
begin
  Command(FCommands, CMD_GSAX, [Chip, Flags, Edges, Gpio, FNotesHandle]);
end;

procedure TPiRemote.FreeGpio(Gpio: Integer);
begin
  Command(FCommands, CMD_GSF, [Chip, Gpio]);
end;

function TPiRemote.GpioRead(Gpio: Integer): Boolean;
begin
  Result := Command(FCommands, CMD_GR, [Chip, Gpio]) <> 0;
end;

procedure TPiRemote.GpioWrite(Gpio: Integer; Level: Boolean);
begin
  Command(FCommands, CMD_GW, [Chip, Gpio, Ord(Level)]);
end;

function TPiRemote.GetMode(Gpio: Integer): LongWord;
begin
  Result := Command(FCommands, CMD_GMODE, [Chip, Gpio]);
end;

procedure TPiRemote.SetDebounce(Gpio, Micros: Integer);
begin
  Command(FCommands, CMD_GDEB, [Chip, Gpio, Micros]);
end;

procedure TPiRemote.SetWatchdog(Gpio, Micros: Integer);
begin
  Command(FCommands, CMD_GWDOG, [Chip, Gpio, Micros]);
end;

function TPiRemote.ReadAlert(const Timeout: Double; out Alert: TPiAlert):
  Boolean;
var
  Started: Int64;
  Left: Double;
  Got: RawByteString;
  Flags: Byte;
begin
  Alert := Default(TPiAlert);
  Started := SerialPort.MonotonicNs;
  while True do
  begin
    while Length(FNotesBuffer) >= ALERT_SIZE do
    begin
      Alert.Tick := GetLong(FNotesBuffer, 1) or
        (QWord(GetLong(FNotesBuffer, 5)) shl 32);
      Alert.Chip := Ord(FNotesBuffer[9]);
      Alert.Gpio := Ord(FNotesBuffer[10]);
      Alert.Level := Ord(FNotesBuffer[11]);
      Flags := Ord(FNotesBuffer[12]);
      Delete(FNotesBuffer, 1, ALERT_SIZE);
      { with flags it is only a sign of life }
      if Flags = 0 then
        Exit(True);
    end;
    Left := Timeout;
    if Timeout > 0 then
    begin
      Left := Timeout - (SerialPort.MonotonicNs - Started) / 1e9;
      if Left < 0 then
        Left := 0;
    end;
    FNotes.Timeout := Left;
    Got := FNotes.Read(ALERT_SIZE - Length(FNotesBuffer));
    FNotesBuffer := FNotesBuffer + Got;
    if (Length(FNotesBuffer) < ALERT_SIZE) and (Timeout >= 0) and
        ((SerialPort.MonotonicNs - Started) / 1e9 >= Timeout) then
      Exit(False);
  end;
end;

{ ---- Pulses ---- }

procedure TPiRemote.Pwm(Gpio: Integer; const Frequency, DutyCycle: Double;
  Offset, Cycles: Integer);
begin
  { negative numbers cannot be sent, so rgpiod cannot refuse them }
  if (Frequency < 0) or (Frequency > 10000) then
    raise EPiRemoteError.CreateCode(-102);
  if (DutyCycle < 0) or (DutyCycle > 100) then
    raise EPiRemoteError.CreateCode(-103);
  Command(FCommands, CMD_PX, [Chip, Gpio, Trunc(Frequency * 1000),
    Trunc(DutyCycle * 1000), Offset, Cycles]);
end;

procedure TPiRemote.Servo(Gpio, PulseWidth, Frequency, Offset,
  Cycles: Integer);
begin
  if PulseWidth < 0 then
    raise EPiRemoteError.CreateCode(-101);
  Command(FCommands, CMD_SX, [Chip, Gpio, PulseWidth, Frequency, Offset,
    Cycles]);
end;

function TPiRemote.PwmBusy(Gpio: Integer): Boolean;
begin
  { 0 is TX_PWM }
  Result := Command(FCommands, CMD_GBUSY, [Chip, Gpio, 0]) <> 0;
end;

{ ---- I2C ---- }

function TPiRemote.I2cOpen(Bus, Address, Flags: Integer): Integer;
begin
  Result := Command(FCommands, CMD_I2CO, [Bus, Address, Flags]);
end;

procedure TPiRemote.I2cClose(Handle: Integer);
begin
  Command(FCommands, CMD_I2CC, [Handle]);
end;

function TPiRemote.I2cReadDevice(Handle, Count: Integer): RawByteString;
begin
  Result := CommandBytes(CMD_I2CRD, [Handle, Count]);
end;

procedure TPiRemote.I2cWriteDevice(Handle: Integer;
  const Data: RawByteString);
begin
  Command(FCommands, CMD_I2CWD, [Handle], Data);
end;

procedure TPiRemote.I2cWriteQuick(Handle: Integer; Bit: Boolean);
begin
  Command(FCommands, CMD_I2CWQ, [Handle, Ord(Bit)]);
end;

function TPiRemote.I2cReadByte(Handle: Integer): Byte;
begin
  Result := Command(FCommands, CMD_I2CRS, [Handle]) and $FF;
end;

procedure TPiRemote.I2cWriteByte(Handle: Integer; Value: Byte);
begin
  Command(FCommands, CMD_I2CWS, [Handle, Value]);
end;

function TPiRemote.I2cReadByteData(Handle, Register: Integer): Byte;
begin
  Result := Command(FCommands, CMD_I2CRB, [Handle, Register]) and $FF;
end;

procedure TPiRemote.I2cWriteByteData(Handle, Register: Integer;
  Value: Byte);
begin
  Command(FCommands, CMD_I2CWB, [Handle, Register, Value]);
end;

function TPiRemote.I2cReadWordData(Handle, Register: Integer): Word;
begin
  Result := Command(FCommands, CMD_I2CRW, [Handle, Register]) and $FFFF;
end;

procedure TPiRemote.I2cWriteWordData(Handle, Register: Integer;
  Value: Word);
begin
  Command(FCommands, CMD_I2CWW, [Handle, Register, Value]);
end;

function TPiRemote.I2cReadBlockData(Handle, Register, Count: Integer):
  RawByteString;
begin
  Result := CommandBytes(CMD_I2CRI, [Handle, Register, Count]);
end;

procedure TPiRemote.I2cWriteBlockData(Handle, Register: Integer;
  const Data: RawByteString);
begin
  Command(FCommands, CMD_I2CWI, [Handle, Register], Data);
end;

{ ---- SPI ---- }

function TPiRemote.SpiOpen(Device, Channel, Baud, Mode: Integer): Integer;
begin
  Result := Command(FCommands, CMD_SPIO, [Device, Channel, Baud, Mode]);
end;

procedure TPiRemote.SpiClose(Handle: Integer);
begin
  Command(FCommands, CMD_SPIC, [Handle]);
end;

function TPiRemote.SpiRead(Handle, Count: Integer): RawByteString;
begin
  Result := CommandBytes(CMD_SPIR, [Handle, Count]);
end;

procedure TPiRemote.SpiWrite(Handle: Integer; const Data: RawByteString);
begin
  Command(FCommands, CMD_SPIW, [Handle], Data);
end;

function TPiRemote.SpiXfer(Handle: Integer; const Data: RawByteString):
  RawByteString;
begin
  Result := CommandBytes(CMD_SPIX, [Handle], Data);
end;

{ ---- Serial lines ---- }

function TPiRemote.SerialOpen(const Device: string; Baud: Integer): Integer;
begin
  Result := Command(FCommands, CMD_SERO, [Baud, 0], Device);
end;

procedure TPiRemote.SerialClose(Handle: Integer);
begin
  Command(FCommands, CMD_SERC, [Handle]);
end;

function TPiRemote.SerialRead(Handle, Count: Integer): RawByteString;
begin
  Result := CommandBytes(CMD_SERR, [Handle, Count]);
end;

procedure TPiRemote.SerialWrite(Handle: Integer; const Data: RawByteString);
begin
  Command(FCommands, CMD_SERW, [Handle], Data);
end;

function TPiRemote.SerialDataAvailable(Handle: Integer): Integer;
begin
  Result := Command(FCommands, CMD_SERDA, [Handle]);
end;

end.
