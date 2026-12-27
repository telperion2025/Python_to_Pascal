unit Boards;

{ Boards - one way to use the pins of all kinds of boards from this computer:
  Arduino, ESP32, micro:bit, Raspberry Pi Pico, Raspberry Pi and STM32
  (original code on top of the units Firmata, MicroPython, PiRemote and
  LinuxGpio).

    Board := Boards.OpenBoard;
    try
      Board.SetMode('LED', pmOutput);
      Board.DigitalWrite('LED', True);
      WriteLn(Board.AnalogRead('A0'):0:3);
    finally
      Board.Free;
    end;

  OpenBoard finds out what is plugged in, and which of the two programs that
  the board needs is on it:
  - StandardFirmata from the Arduino IDE, for Arduino boards. For the other
    boards there is ConfigurableFirmata.
  - MicroPython, from micropython.org for ESP32, Pico and STM32, and from
    python.microbit.org for the micro:bit.
  A Raspberry Pi needs rgpiod, see the unit PiRemote. A program that runs on
  the Pi itself can also do without, by TLinuxBoard.

  Pins have the names that stand on the board:
    Arduino    '13' or 'D13', and 'A0' for the analog inputs
    ESP32      '2', 'GPIO2' or 'D2'
    Pico       '15' or 'GP15', and 'LED'
    micro:bit  '0' or 'P0', and the buttons 'A' and 'B'
    STM32      'PA5' or the names that MicroPython has for the board
    Pi         '17' or 'GPIO17', the number of the chip and not of the header
  A number works as well, as in DigitalRead(8).

  The methods wait for the board, so each of them needs about a hundredth of
  a second over a serial line. What must be faster belongs on the board. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors, SerialPort, Firmata, MicroPython, PiRemote, LinuxGpio;

type
  { the board cannot do this }
  EBoardError = class(EPyRuntimeError);

  TPinMode = (
    pmInput,
    { with a resistor in the chip that holds the pin when nothing is
      connected; not every board has both }
    pmInputPullUp, pmInputPullDown,
    pmOutput,
    { pulses, for the brightness of a lamp or the speed of a motor }
    pmPwm,
    pmAnalog,
    { pulses for a servo motor }
    pmServo);
  TPinModes = set of TPinMode;

  TBoardAddresses = array of Integer;

  { what all boards can do. The methods that begin with Do are what a new
    kind of board has to write; Pin is the name as the program gave it }
  TBoard = class
  private
    FPinNames: array of string;
    FPinModes: array of TPinMode;
    function IndexOf(const Pin: string): Integer;
    procedure Need(const Pin: string; Modes: TPinModes; const What: string);
  protected
    { the same name for the same pin, 13 for D13 }
    function Canonical(const Pin: string): string; virtual;
    procedure DoSetMode(const Pin: string; Mode: TPinMode); virtual; abstract;
    procedure DoWrite(const Pin: string; Value: Boolean); virtual; abstract;
    function DoRead(const Pin: string): Boolean; virtual; abstract;
    function DoAnalog(const Pin: string): Double; virtual; abstract;
    procedure DoPwm(const Pin: string; const Value: Double); virtual;
      abstract;
    { Micros is the length of the pulse }
    procedure DoServo(const Pin: string; Micros: Integer); virtual; abstract;
    { asks again and again }
    function DoWait(const Pin: string; Value: Boolean;
      const Timeout: Double): Boolean; virtual;
    procedure DoI2cWrite(Address: Integer; const Data: RawByteString);
      virtual; abstract;
    { '' if nobody answers }
    function DoI2cRead(Address, Count: Integer): RawByteString; virtual;
      abstract;
    { ModeOf gives an error if no mode was set }
    function ModeOf(const Pin: string): TPinMode;
  public
    { ---- pins ---- }
    procedure SetMode(const Pin: string; Mode: TPinMode);
    procedure SetMode(Pin: Integer; Mode: TPinMode);
    procedure DigitalWrite(const Pin: string; Value: Boolean);
    procedure DigitalWrite(Pin: Integer; Value: Boolean);
    { True is a high level. A button that connects the pin to ground, with
      pmInputPullUp, is pressed when this is False }
    function DigitalRead(const Pin: string): Boolean;
    function DigitalRead(Pin: Integer): Boolean;
    { from 0 to 1, where 1 is the highest voltage that the board can measure.
      The first call sets pmAnalog }
    function AnalogRead(const Pin: string): Double;
    function AnalogRead(Pin: Integer): Double;
    { from 0 to 1; needs pmPwm }
    procedure PwmWrite(const Pin: string; const Value: Double);
    procedure PwmWrite(Pin: Integer; const Value: Double);
    { 0 to 180 degrees; needs pmServo }
    procedure ServoWrite(const Pin: string; const Degrees: Double);
    procedure ServoWrite(Pin: Integer; const Degrees: Double);
    { waits until the input has this value. False when the time is over;
      negative Seconds wait for ever }
    function WaitForPin(const Pin: string; Value: Boolean;
      const Seconds: Double = -1): Boolean;
    function WaitForPin(Pin: Integer; Value: Boolean;
      const Seconds: Double = -1): Boolean;

    { ---- I2C; a device that does not answer raises an error ---- }
    { the addresses of all devices that answer }
    function I2cScan: TBoardAddresses; virtual;
    procedure I2cWrite(Address: Integer; const Data: RawByteString);
    function I2cRead(Address, Count: Integer): RawByteString;
    function I2cReadRegister(Address, Register, Count: Integer):
      RawByteString; virtual;
    procedure I2cWriteRegister(Address, Register: Integer;
      const Data: RawByteString);

    { what the board says about itself }
    function Name: string; virtual; abstract;
  end;

  { a board with StandardFirmata or ConfigurableFirmata }
  TFirmataBoard = class(TBoard)
  private
    FBoard: TFirmata;
    function Number(const Pin: string): Integer;
  protected
    function Canonical(const Pin: string): string; override;
    procedure DoSetMode(const Pin: string; Mode: TPinMode); override;
    procedure DoWrite(const Pin: string; Value: Boolean); override;
    function DoRead(const Pin: string): Boolean; override;
    function DoAnalog(const Pin: string): Double; override;
    procedure DoPwm(const Pin: string; const Value: Double); override;
    procedure DoServo(const Pin: string; Micros: Integer); override;
    function DoWait(const Pin: string; Value: Boolean;
      const Timeout: Double): Boolean; override;
    procedure DoI2cWrite(Address: Integer; const Data: RawByteString);
      override;
    function DoI2cRead(Address, Count: Integer): RawByteString; override;
  public
    constructor Create(const PortName: string; BaudRate: Integer = 57600);
    { ABoard then belongs to this object }
    constructor CreateOn(ABoard: TFirmata);
    destructor Destroy; override;
    function I2cReadRegister(Address, Register, Count: Integer):
      RawByteString; override;
    function Name: string; override;
    { for all that TBoard does not have }
    property Device: TFirmata read FBoard;
  end;

  { a board with MicroPython and its module machine: ESP32, Pico, STM32.
    Older versions for STM32 have no PWM in it }
  TMicroPythonBoard = class(TBoard)
  private
    FPython: TMicroPython;
    FName, FPlatform: string;
    { the pin as an expression of Python }
    function PinOf(const Pin: string): string;
  protected
    { what the board has to know, as Python code }
    function Helper: string; virtual;
    function Canonical(const Pin: string): string; override;
    procedure DoSetMode(const Pin: string; Mode: TPinMode); override;
    procedure DoWrite(const Pin: string; Value: Boolean); override;
    function DoRead(const Pin: string): Boolean; override;
    function DoAnalog(const Pin: string): Double; override;
    procedure DoPwm(const Pin: string; const Value: Double); override;
    procedure DoServo(const Pin: string; Micros: Integer); override;
    function DoWait(const Pin: string; Value: Boolean;
      const Timeout: Double): Boolean; override;
    procedure DoI2cWrite(Address: Integer; const Data: RawByteString);
      override;
    function DoI2cRead(Address, Count: Integer): RawByteString; override;
  public
    { APython then belongs to this object }
    constructor CreateOn(APython: TMicroPython; const APlatform: string);
    destructor Destroy; override;
    { the pins for I2C. Without this call they are those that MicroPython
      has for its first bus, and the board decides which }
    procedure SetI2cPins(const Scl, Sda: string); virtual;
    function I2cScan: TBoardAddresses; override;
    function Name: string; override;
    { for all that TBoard does not have }
    property Python: TMicroPython read FPython;
  end;

  { a micro:bit. Some of its pins drive the display; to use P3, P4, P6, P7,
    P9 and P10, call Python.Exec('microbit.display.off()') first }
  TMicrobitBoard = class(TMicroPythonBoard)
  protected
    function Helper: string; override;
    function Canonical(const Pin: string): string; override;
  public
    procedure SetI2cPins(const Scl, Sda: string); override;
    { rolls a text over the display, or shows one sign }
    procedure Scroll(const Text: string);
    procedure Show(const Text: string);
  end;

  { a Raspberry Pi with rgpiod, this one or another one }
  TPiBoard = class(TBoard)
  private
    FPi: TPiRemote;
    FHost: string;
    FI2cBus: Integer;
    function Number(const Pin: string): Integer;
  protected
    function Canonical(const Pin: string): string; override;
    procedure DoSetMode(const Pin: string; Mode: TPinMode); override;
    procedure DoWrite(const Pin: string; Value: Boolean); override;
    function DoRead(const Pin: string): Boolean; override;
    function DoAnalog(const Pin: string): Double; override;
    procedure DoPwm(const Pin: string; const Value: Double); override;
    procedure DoServo(const Pin: string; Micros: Integer); override;
    procedure DoI2cWrite(Address: Integer; const Data: RawByteString);
      override;
    function DoI2cRead(Address, Count: Integer): RawByteString; override;
  public
    constructor Create(const Host: string = '');
    { APi then belongs to this object }
    constructor CreateOn(APi: TPiRemote; const Host: string);
    destructor Destroy; override;
    function I2cScan: TBoardAddresses; override;
    function I2cReadRegister(Address, Register, Count: Integer):
      RawByteString; override;
    function Name: string; override;
    { 1 is the one of the header }
    property I2cBus: Integer read FI2cBus write FI2cBus;
    property Pi: TPiRemote read FPi;
  end;

  { the board that the program runs on, by the Linux kernel alone. It has no
    PWM and no servos; use TPiBoard, or THardwarePwm of LinuxGpio }
  TLinuxBoard = class(TBoard)
  private
    FChip: TGpioChip;
    FLines: array of TGpioLine;
    FI2c: TI2cBus;
    FI2cBus: Integer;
    function Number(const Pin: string): Integer;
    function LineOf(const Pin: string): TGpioLine;
    function Bus: TI2cBus;
  protected
    function Canonical(const Pin: string): string; override;
    procedure DoSetMode(const Pin: string; Mode: TPinMode); override;
    procedure DoWrite(const Pin: string; Value: Boolean); override;
    function DoRead(const Pin: string): Boolean; override;
    function DoAnalog(const Pin: string): Double; override;
    procedure DoPwm(const Pin: string; const Value: Double); override;
    procedure DoServo(const Pin: string; Micros: Integer); override;
    procedure DoI2cWrite(Address: Integer; const Data: RawByteString);
      override;
    function DoI2cRead(Address, Count: Integer): RawByteString; override;
  public
    constructor Create(AI2cBus: Integer = 1);
    destructor Destroy; override;
    function I2cScan: TBoardAddresses; override;
    function I2cReadRegister(Address, Register, Count: Integer):
      RawByteString; override;
    function Name: string; override;
  end;

  { what is behind a port, as far as its USB numbers tell }
  TBoardKind = (
    { no board that this unit knows }
    bkNone,
    { a chip that turns USB into a serial line. It is on many ESP32 boards
      and on copies of the Arduino }
    bkSerialChip,
    bkArduino, bkMicrobit, bkPico, bkEsp32, bkStm32);

  TBoardInfo = record
    Port: TSerialPortInfo;
    Kind: TBoardKind;
    { 'Arduino Uno' }
    Description: string;
  end;
  TBoardInfos = array of TBoardInfo;

{ the boards that are plugged in }
function FindBoards: TBoardInfos;
function GuessBoard(const Port: TSerialPortInfo): TBoardInfo;

{ Where is one of these:
    ''                    the first board that is plugged in
    '/dev/ttyACM0'        a port, or 'COM3' on Windows
    'socket://host:3030'  a board with Firmata over Wi-Fi
    'pi://raspberrypi'    a Raspberry Pi with rgpiod
    'local'               the board that the program runs on }
function OpenBoard(const Where: string = ''): TBoard;

{ a board with MicroPython: TMicrobitBoard or TMicroPythonBoard. Python then
  belongs to the board }
function MicroPythonBoard(Python: TMicroPython): TMicroPythonBoard;

implementation

const
  { the pulses of a servo for 0 and 180 degrees, in microseconds }
  SERVO_SHORT = 544;
  SERVO_LONG = 2400;
  MODE_NAMES: array[TPinMode] of string = ('pmInput', 'pmInputPullUp',
    'pmInputPullDown', 'pmOutput', 'pmPwm', 'pmAnalog', 'pmServo');
  INPUTS = [pmInput, pmInputPullUp, pmInputPullDown];

{ takes one of the beginnings away if a number follows: GPIO17 gives 17 }
function StripPrefix(const Pin: string; const Prefixes: array of string):
  string;
var
  Prefix, Rest: string;
  Value: Integer;
begin
  Result := UpperCase(Pin);
  for Prefix in Prefixes do
    if Copy(Result, 1, Length(Prefix)) = Prefix then
    begin
      Rest := Copy(Result, Length(Prefix) + 1, MaxInt);
      { D07 and 07 are the same pin as 7 }
      if TryStrToInt(Rest, Value) and (Value >= 0) and
          (Rest[1] in ['0'..'9']) then
        Exit(IntToStr(Value));
    end;
end;

function PinNumber(const Pin: string): Integer;
begin
  if not TryStrToInt(Pin, Result) then
    raise EBoardError.CreateFmt('this board has no pin ''%s''', [Pin]);
end;

{ ---- TBoard ---- }

function TBoard.Canonical(const Pin: string): string;
begin
  Result := Pin;
end;

function TBoard.IndexOf(const Pin: string): Integer;
begin
  for Result := 0 to High(FPinNames) do
    if FPinNames[Result] = Pin then
      Exit;
  Result := -1;
end;

function TBoard.ModeOf(const Pin: string): TPinMode;
var
  I: Integer;
begin
  I := IndexOf(Pin);
  if I < 0 then
    raise EBoardError.CreateFmt('call SetMode for pin %s first', [Pin]);
  Result := FPinModes[I];
end;

procedure TBoard.Need(const Pin: string; Modes: TPinModes;
  const What: string);
var
  Mode: TPinMode;
begin
  Mode := ModeOf(Pin);
  if not (Mode in Modes) then
    raise EBoardError.CreateFmt('%s does not work with pin %s in %s',
      [What, Pin, MODE_NAMES[Mode]]);
end;

procedure TBoard.SetMode(const Pin: string; Mode: TPinMode);
var
  Real: string;
  I: Integer;
begin
  Real := Canonical(Pin);
  DoSetMode(Real, Mode);
  I := IndexOf(Real);
  if I < 0 then
  begin
    I := Length(FPinNames);
    SetLength(FPinNames, I + 1);
    SetLength(FPinModes, I + 1);
    FPinNames[I] := Real;
  end;
  FPinModes[I] := Mode;
end;

procedure TBoard.DigitalWrite(const Pin: string; Value: Boolean);
var
  Real: string;
begin
  Real := Canonical(Pin);
  Need(Real, [pmOutput], 'DigitalWrite');
  DoWrite(Real, Value);
end;

function TBoard.DigitalRead(const Pin: string): Boolean;
var
  Real: string;
begin
  Real := Canonical(Pin);
  Need(Real, INPUTS + [pmOutput], 'DigitalRead');
  Result := DoRead(Real);
end;

function TBoard.AnalogRead(const Pin: string): Double;
var
  Real: string;
begin
  Real := Canonical(Pin);
  if IndexOf(Real) < 0 then
    SetMode(Real, pmAnalog);
  Need(Real, [pmAnalog], 'AnalogRead');
  Result := DoAnalog(Real);
end;

procedure TBoard.PwmWrite(const Pin: string; const Value: Double);
var
  Real: string;
begin
  Real := Canonical(Pin);
  Need(Real, [pmPwm], 'PwmWrite');
  if not ((Value >= 0) and (Value <= 1)) then
    raise EPyValueError.Create('a PWM value must be 0 to 1');
  DoPwm(Real, Value);
end;

procedure TBoard.ServoWrite(const Pin: string; const Degrees: Double);
var
  Real: string;
begin
  Real := Canonical(Pin);
  Need(Real, [pmServo], 'ServoWrite');
  if not ((Degrees >= 0) and (Degrees <= 180)) then
    raise EPyValueError.Create('a servo takes 0 to 180 degrees');
  DoServo(Real, Round(SERVO_SHORT +
    (SERVO_LONG - SERVO_SHORT) * Degrees / 180));
end;

function TBoard.DoWait(const Pin: string; Value: Boolean;
  const Timeout: Double): Boolean;
var
  Started: QWord;
begin
  Started := SysUtils.GetTickCount64;
  repeat
    if DoRead(Pin) = Value then
      Exit(True);
    Sleep(2);
  until (Timeout >= 0) and
    ((SysUtils.GetTickCount64 - Started) / 1000 >= Timeout);
  Result := False;
end;

function TBoard.WaitForPin(const Pin: string; Value: Boolean;
  const Seconds: Double): Boolean;
var
  Real: string;
begin
  Real := Canonical(Pin);
  Need(Real, INPUTS, 'WaitForPin');
  Result := DoWait(Real, Value, Seconds);
end;

procedure TBoard.SetMode(Pin: Integer; Mode: TPinMode);
begin
  SetMode(IntToStr(Pin), Mode);
end;

procedure TBoard.DigitalWrite(Pin: Integer; Value: Boolean);
begin
  DigitalWrite(IntToStr(Pin), Value);
end;

function TBoard.DigitalRead(Pin: Integer): Boolean;
begin
  Result := DigitalRead(IntToStr(Pin));
end;

function TBoard.AnalogRead(Pin: Integer): Double;
begin
  Result := AnalogRead(IntToStr(Pin));
end;

procedure TBoard.PwmWrite(Pin: Integer; const Value: Double);
begin
  PwmWrite(IntToStr(Pin), Value);
end;

procedure TBoard.ServoWrite(Pin: Integer; const Degrees: Double);
begin
  ServoWrite(IntToStr(Pin), Degrees);
end;

function TBoard.WaitForPin(Pin: Integer; Value: Boolean;
  const Seconds: Double): Boolean;
begin
  Result := WaitForPin(IntToStr(Pin), Value, Seconds);
end;

procedure CheckI2c(Address, Register, Count: Integer);
begin
  if (Address < 0) or (Address > $7F) then
    raise EPyValueError.Create('an I2C address must be 0 to 127');
  if (Register < 0) or (Register > $FF) then
    raise EPyValueError.Create('a register must be 0 to 255');
  if Count < 1 then
    raise EPyValueError.Create('Count must be 1 or more');
end;

procedure NoDevice(Address: Integer);
begin
  raise EBoardError.CreateFmt('no I2C device answers at address $%.2x',
    [Address]);
end;

function TBoard.I2cScan: TBoardAddresses;
var
  Address: Integer;
begin
  Result := nil;
  for Address := 8 to 119 do
    if DoI2cRead(Address, 1) <> '' then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Address;
    end;
end;

procedure TBoard.I2cWrite(Address: Integer; const Data: RawByteString);
begin
  CheckI2c(Address, 0, 1);
  DoI2cWrite(Address, Data);
end;

function TBoard.I2cRead(Address, Count: Integer): RawByteString;
begin
  CheckI2c(Address, 0, Count);
  Result := DoI2cRead(Address, Count);
  if Result = '' then
    NoDevice(Address);
end;

function TBoard.I2cReadRegister(Address, Register, Count: Integer):
  RawByteString;
begin
  CheckI2c(Address, Register, Count);
  DoI2cWrite(Address, Chr(Register));
  Result := DoI2cRead(Address, Count);
  if Result = '' then
    NoDevice(Address);
end;

procedure TBoard.I2cWriteRegister(Address, Register: Integer;
  const Data: RawByteString);
begin
  CheckI2c(Address, Register, 1);
  DoI2cWrite(Address, Chr(Register) + Data);
end;

{ ---- TFirmataBoard ---- }

constructor TFirmataBoard.Create(const PortName: string; BaudRate: Integer);
begin
  CreateOn(TFirmata.Create(PortName, BaudRate));
end;

constructor TFirmataBoard.CreateOn(ABoard: TFirmata);
begin
  inherited Create;
  FBoard := ABoard;
end;

destructor TFirmataBoard.Destroy;
begin
  FBoard.Free;
  inherited Destroy;
end;

function TFirmataBoard.Name: string;
begin
  Result := FBoard.FirmwareName;
end;

function TFirmataBoard.Canonical(const Pin: string): string;
var
  Channel: Integer;
begin
  Result := StripPrefix(Pin, ['', 'D', 'GPIO', 'GP']);
  { the lamp of the Uno, the Mega, the Leonardo and most others }
  if Result = 'LED' then
    Exit('13');
  if Copy(Result, 1, 1) = 'A' then
  begin
    Channel := StrToIntDef(StripPrefix(Result, ['A']), -1);
    if (Channel >= 0) and
        (FBoard.PinOfChannel(Channel) >= 0) then
      Result := IntToStr(FBoard.PinOfChannel(Channel));
  end;
end;

function TFirmataBoard.Number(const Pin: string): Integer;
begin
  Result := PinNumber(Pin);
end;

procedure TFirmataBoard.DoSetMode(const Pin: string; Mode: TPinMode);
const
  MODES: array[TPinMode] of Integer = (Firmata.MODE_INPUT,
    Firmata.MODE_PULLUP, Firmata.MODE_UNKNOWN, Firmata.MODE_OUTPUT,
    Firmata.MODE_PWM, Firmata.MODE_ANALOG, Firmata.MODE_SERVO);
begin
  if Mode = pmInputPullDown then
    raise EBoardError.Create('Firmata has no pull-down');
  if Mode = pmServo then
    FBoard.ServoConfig(Number(Pin), SERVO_SHORT, SERVO_LONG)
  else
    FBoard.SetPinMode(Number(Pin), MODES[Mode]);
end;

procedure TFirmataBoard.DoWrite(const Pin: string; Value: Boolean);
begin
  FBoard.DigitalWrite(Number(Pin), Value);
end;

function TFirmataBoard.DoRead(const Pin: string): Boolean;
begin
  Result := FBoard.DigitalRead(Number(Pin));
end;

function TFirmataBoard.DoAnalog(const Pin: string): Double;
begin
  Result := FBoard.AnalogRead(FBoard.Pins[Number(Pin)].Channel);
end;

procedure TFirmataBoard.DoPwm(const Pin: string; const Value: Double);
begin
  FBoard.PwmWrite(Number(Pin), Value);
end;

procedure TFirmataBoard.DoServo(const Pin: string; Micros: Integer);
begin
  FBoard.ServoWrite(Number(Pin), Micros);
end;

function TFirmataBoard.DoWait(const Pin: string; Value: Boolean;
  const Timeout: Double): Boolean;
begin
  { the board tells of the change by itself }
  Result := FBoard.WaitForPin(Number(Pin), Value, Timeout);
end;

procedure TFirmataBoard.DoI2cWrite(Address: Integer;
  const Data: RawByteString);
begin
  FBoard.I2cWrite(Address, Data);
end;

function TFirmataBoard.DoI2cRead(Address, Count: Integer): RawByteString;
begin
  Result := FBoard.I2cRead(Address, Count);
end;

function TFirmataBoard.I2cReadRegister(Address, Register, Count: Integer):
  RawByteString;
begin
  CheckI2c(Address, Register, Count);
  Result := FBoard.I2cReadRegister(Address, Register, Count);
  if Result = '' then
    NoDevice(Address);
end;

{ ---- TMicroPythonBoard ---- }

const
  { _p has the object of each pin. The numbers of the modes are those of
    TPinMode. The names begin with _ to stay out of the way }
  MACHINE_HELPER =
    'import machine,time'#10 +
    '_p={}'#10 +
    '_i=None'#10 +
    'def _m(n,m):'#10 +
    ' P=machine.Pin'#10 +
    ' o=_p.get(n)'#10 +
    ' if hasattr(o,"deinit"):o.deinit()'#10 +
    ' if m==0:o=P(n,P.IN)'#10 +
    ' elif m==1:o=P(n,P.IN,P.PULL_UP)'#10 +
    ' elif m==2:o=P(n,P.IN,P.PULL_DOWN)'#10 +
    ' elif m==3:o=P(n,P.OUT)'#10 +
    ' elif m==5:'#10 +
    '  o=machine.ADC(P(n))'#10 +
    { an ESP32 measures only up to 1 V without this }
    '  if hasattr(o,"atten"):o.atten(o.ATTN_11DB)'#10 +
    ' else:'#10 +
    '  o=machine.PWM(P(n))'#10 +
    '  o.freq(1000 if m==4 else 50)'#10 +
    '  o.duty_u16(0)'#10 +
    ' _p[n]=o'#10 +
    'def _w(n,v):_p[n].value(v)'#10 +
    'def _r(n):return _p[n].value()'#10 +
    'def _a(n):return _p[n].read_u16()/65535'#10 +
    'def _d(n,v):_p[n].duty_u16(round(v*65535))'#10 +
    'def _s(n,u):'#10 +
    ' o=_p[n]'#10 +
    ' if hasattr(o,"duty_ns"):o.duty_ns(u*1000)'#10 +
    ' else:o.duty_u16(u*65535//20000)'#10 +
    'def _t():return time.ticks_ms()'#10 +
    'def _u(a,b):return time.ticks_diff(a,b)'#10 +
    'def _b(c=None,d=None):'#10 +
    ' global _i'#10 +
    ' if c is not None:'#10 +
    '  _i=machine.SoftI2C(scl=machine.Pin(c),sda=machine.Pin(d))'#10 +
    ' if _i is None:'#10 +
    '  try:_i=machine.I2C(0)'#10 +
    '  except (ValueError,TypeError):_i=machine.I2C(1)'#10 +
    ' return _i'#10 +
    'def _iw(a,b):_b().writeto(a,b)'#10 +
    'def _ir(a,n):return _b().readfrom(a,n)'#10;

  MICROBIT_HELPER =
    'import microbit'#10 +
    '_p={}'#10 +
    'def _m(n,m):'#10 +
    ' if n in ("A","B"):'#10 +
    '  if m>2:raise ValueError("a button is an input")'#10 +
    '  o=microbit.button_a if n=="A" else microbit.button_b'#10 +
    ' else:'#10 +
    '  o=getattr(microbit,"pin"+str(n))'#10 +
    '  if m<3:'#10 +
    '   o.set_pull((o.NO_PULL,o.PULL_UP,o.PULL_DOWN)[m])'#10 +
    '   o.read_digital()'#10 +
    '  elif m==3:o.write_digital(0)'#10 +
    '  elif m!=5:'#10 +
    '   o.write_analog(0)'#10 +
    '   o.set_analog_period_microseconds(1000 if m==4 else 20000)'#10 +
    ' _p[n]=o'#10 +
    'def _w(n,v):_p[n].write_digital(v)'#10 +
    { a button gives a low level when it is pressed, as on the board }
    'def _r(n):'#10 +
    ' o=_p[n]'#10 +
    ' if n in ("A","B"):return 0 if o.is_pressed() else 1'#10 +
    ' return o.read_digital()'#10 +
    'def _a(n):return _p[n].read_analog()/1023'#10 +
    'def _d(n,v):_p[n].write_analog(round(v*1023))'#10 +
    'def _s(n,u):_p[n].write_analog(round(u*1023/20000))'#10 +
    'def _t():return microbit.running_time()'#10 +
    'def _u(a,b):return a-b'#10 +
    'def _b():return microbit.i2c'#10 +
    'def _iw(a,b):microbit.i2c.write(a,b)'#10 +
    'def _ir(a,n):return microbit.i2c.read(a,n)'#10;

  { the same for both }
  COMMON_HELPER =
    'def _wait(n,v,t):'#10 +
    ' s=_t()'#10 +
    ' while _r(n)!=v:'#10 +
    '  if t>=0 and _u(_t(),s)>=t:return False'#10 +
    ' return True'#10;

constructor TMicroPythonBoard.CreateOn(APython: TMicroPython;
  const APlatform: string);
begin
  inherited Create;
  FPython := APython;
  FPlatform := APlatform;
  FPython.Exec(Helper + COMMON_HELPER);
end;

destructor TMicroPythonBoard.Destroy;
begin
  FPython.Free;
  inherited Destroy;
end;

function TMicroPythonBoard.Helper: string;
begin
  Result := MACHINE_HELPER;
end;

function TMicroPythonBoard.Name: string;
begin
  { 'Raspberry Pi Pico with RP2040' }
  if FName = '' then
  begin
    FPython.Exec('import os');
    if FPython.EvalBool('hasattr(os,"uname")') then
      FName := FPython.EvalStr('os.uname()[4]');
    if FName = '' then
      FName := FPlatform;
  end;
  Result := FName;
end;

function TMicroPythonBoard.Canonical(const Pin: string): string;
begin
  if FPlatform = 'rp2' then
    Exit(StripPrefix(Pin, ['', 'GP', 'GPIO']));
  if FPlatform = 'esp32' then
    Exit(StripPrefix(Pin, ['', 'GPIO', 'IO', 'D']));
  { on an STM32 the names have letters, and large and small ones may both be
    there }
  Result := StripPrefix(Pin, ['']);
  if not (Result[1] in ['0'..'9']) then
    Result := Pin;
end;

function TMicroPythonBoard.PinOf(const Pin: string): string;
var
  Value: Integer;
begin
  if TryStrToInt(Pin, Value) then
    Result := Pin
  else
    Result := MicroPython.QuoteStr(Pin);
end;

procedure TMicroPythonBoard.DoSetMode(const Pin: string; Mode: TPinMode);
begin
  FPython.Exec('_m(' + PinOf(Pin) + ',' + IntToStr(Ord(Mode)) + ')');
end;

procedure TMicroPythonBoard.DoWrite(const Pin: string; Value: Boolean);
begin
  FPython.Exec('_w(' + PinOf(Pin) + ',' + IntToStr(Ord(Value)) + ')');
end;

function TMicroPythonBoard.DoRead(const Pin: string): Boolean;
begin
  Result := FPython.EvalInt('int(_r(' + PinOf(Pin) + '))') <> 0;
end;

function TMicroPythonBoard.DoAnalog(const Pin: string): Double;
begin
  Result := FPython.EvalFloat('_a(' + PinOf(Pin) + ')');
end;

{ a number with a point, whatever the language of this computer is }
function PyFloat(const Value: Double): string;
begin
  Str(Value:0:6, Result);
end;

procedure TMicroPythonBoard.DoPwm(const Pin: string; const Value: Double);
begin
  FPython.Exec('_d(' + PinOf(Pin) + ',' + PyFloat(Value) + ')');
end;

procedure TMicroPythonBoard.DoServo(const Pin: string; Micros: Integer);
begin
  FPython.Exec('_s(' + PinOf(Pin) + ',' + IntToStr(Micros) + ')');
end;

function TMicroPythonBoard.DoWait(const Pin: string; Value: Boolean;
  const Timeout: Double): Boolean;
var
  Millis: Int64;
  Before: Double;
begin
  Millis := -1;
  if Timeout >= 0 then
    Millis := Round(Timeout * 1000);
  Before := FPython.Timeout;
  { the board is silent for so long }
  FPython.Timeout := SerialPort.NO_TIMEOUT;
  if Timeout >= 0 then
    FPython.Timeout := Timeout + 10;
  try
    Result := FPython.EvalBool(Format('_wait(%s,%d,%d)',
      [PinOf(Pin), Ord(Value), Millis]));
  finally
    FPython.Timeout := Before;
  end;
end;

procedure TMicroPythonBoard.SetI2cPins(const Scl, Sda: string);
begin
  FPython.Exec('_b(' + PinOf(Canonical(Scl)) + ',' +
    PinOf(Canonical(Sda)) + ')');
end;

{ is it the error of a bus where nobody answers? }
function IsSilence(const Error: EMicroPythonExecError): Boolean;
begin
  Result := Pos('OSError', Error.Message) = 1;
end;

procedure TMicroPythonBoard.DoI2cWrite(Address: Integer;
  const Data: RawByteString);
begin
  try
    FPython.Exec(Format('_iw(%d,%s)', [Address,
      MicroPython.QuoteBytes(Data)]));
  except
    on E: EMicroPythonExecError do
    begin
      if IsSilence(E) then
        NoDevice(Address);
      raise;
    end;
  end;
end;

function TMicroPythonBoard.DoI2cRead(Address, Count: Integer):
  RawByteString;
begin
  try
    Result := FPython.EvalBytes(Format('_ir(%d,%d)', [Address, Count]));
  except
    on E: EMicroPythonExecError do
    begin
      if not IsSilence(E) then
        raise;
      Result := '';
    end;
  end;
end;

function TMicroPythonBoard.I2cScan: TBoardAddresses;
var
  C: Char;
begin
  Result := nil;
  { an address fits into a byte }
  for C in FPython.EvalBytes('bytes(_b().scan())') do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Ord(C);
  end;
end;

{ ---- TMicrobitBoard ---- }

function TMicrobitBoard.Helper: string;
begin
  Result := MICROBIT_HELPER;
end;

function TMicrobitBoard.Canonical(const Pin: string): string;
begin
  Result := StripPrefix(Pin, ['', 'P', 'PIN']);
end;

procedure TMicrobitBoard.SetI2cPins(const Scl, Sda: string);
begin
  FPython.Exec('microbit.i2c.init(scl=microbit.pin' +
    IntToStr(PinNumber(Canonical(Scl))) + ',sda=microbit.pin' +
    IntToStr(PinNumber(Canonical(Sda))) + ')');
end;

procedure TMicrobitBoard.Scroll(const Text: string);
begin
  { without waiting for the end of it }
  FPython.Exec('microbit.display.scroll(' + MicroPython.QuoteStr(Text) +
    ',wait=False)');
end;

procedure TMicrobitBoard.Show(const Text: string);
begin
  if Text = '' then
    FPython.Exec('microbit.display.clear()')
  else
    FPython.Exec('microbit.display.show(' + MicroPython.QuoteStr(Text) +
      ')');
end;

{ ---- TPiBoard ---- }

constructor TPiBoard.Create(const Host: string);
begin
  CreateOn(TPiRemote.Create(Host), Host);
end;

constructor TPiBoard.CreateOn(APi: TPiRemote; const Host: string);
begin
  inherited Create;
  FPi := APi;
  FHost := Host;
  FI2cBus := 1;
end;

destructor TPiBoard.Destroy;
begin
  FPi.Free;
  inherited Destroy;
end;

function TPiBoard.Name: string;
begin
  Result := FPi.SbcName;
end;

function TPiBoard.Canonical(const Pin: string): string;
begin
  Result := StripPrefix(Pin, ['', 'GPIO', 'BCM', 'GP']);
end;

function TPiBoard.Number(const Pin: string): Integer;
begin
  Result := PinNumber(Pin);
end;

procedure TPiBoard.DoSetMode(const Pin: string; Mode: TPinMode);
begin
  case Mode of
    pmInput:
      FPi.ClaimInput(Number(Pin), PiRemote.SET_PULL_NONE);
    pmInputPullUp:
      FPi.ClaimInput(Number(Pin), PiRemote.SET_PULL_UP);
    pmInputPullDown:
      FPi.ClaimInput(Number(Pin), PiRemote.SET_PULL_DOWN);
    pmOutput, pmPwm, pmServo:
      FPi.ClaimOutput(Number(Pin));
    pmAnalog:
      raise EBoardError.Create('a Raspberry Pi has no analog inputs');
  end;
end;

procedure TPiBoard.DoWrite(const Pin: string; Value: Boolean);
begin
  FPi.GpioWrite(Number(Pin), Value);
end;

function TPiBoard.DoRead(const Pin: string): Boolean;
begin
  Result := FPi.GpioRead(Number(Pin));
end;

{ is never called, as DoSetMode raises }
function TPiBoard.DoAnalog(const Pin: string): Double;
begin
  Result := 0;
  raise EBoardError.Create('no analog input ' + Pin);
end;

procedure TPiBoard.DoPwm(const Pin: string; const Value: Double);
begin
  { fast enough for the eye, and slow enough for software }
  FPi.Pwm(Number(Pin), 200, Value * 100);
end;

procedure TPiBoard.DoServo(const Pin: string; Micros: Integer);
begin
  FPi.Servo(Number(Pin), Micros);
end;

procedure TPiBoard.DoI2cWrite(Address: Integer; const Data: RawByteString);
var
  Handle: Integer;
begin
  Handle := FPi.I2cOpen(FI2cBus, Address);
  try
    FPi.I2cWriteDevice(Handle, Data);
  finally
    FPi.I2cClose(Handle);
  end;
end;

function TPiBoard.DoI2cRead(Address, Count: Integer): RawByteString;
var
  Handle: Integer;
begin
  Result := '';
  Handle := FPi.I2cOpen(FI2cBus, Address);
  try
    try
      Result := FPi.I2cReadDevice(Handle, Count);
    except
      { '' says that nobody answered }
      on E: EPiRemoteError do
        if E.Code <> PiRemote.I2C_READ_FAILED then
          raise;
    end;
  finally
    FPi.I2cClose(Handle);
  end;
end;

function TPiBoard.I2cScan: TBoardAddresses;
var
  Address, Handle: Integer;
begin
  Result := nil;
  for Address := 8 to 119 do
  begin
    Handle := FPi.I2cOpen(FI2cBus, Address);
    try
      try
        { an empty write would confuse some memories, see TI2cBus.Scan }
        if Address in [$30..$37, $50..$5F] then
          FPi.I2cReadByte(Handle)
        else
          FPi.I2cWriteQuick(Handle, False);
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Address;
      except
        on EPiRemoteError do ;
      end;
    finally
      FPi.I2cClose(Handle);
    end;
  end;
end;

function TPiBoard.I2cReadRegister(Address, Register, Count: Integer):
  RawByteString;
var
  Handle, Part: Integer;
begin
  CheckI2c(Address, Register, Count);
  Result := '';
  Handle := FPi.I2cOpen(FI2cBus, Address);
  try
    { rgpiod gives 32 bytes at most }
    while Length(Result) < Count do
    begin
      Part := Count - Length(Result);
      if Part > 32 then
        Part := 32;
      Result := Result + FPi.I2cReadBlockData(Handle,
        (Register + Length(Result)) and $FF, Part);
    end;
  finally
    FPi.I2cClose(Handle);
  end;
end;

{ ---- TLinuxBoard ---- }

constructor TLinuxBoard.Create(AI2cBus: Integer);
begin
  inherited Create;
  FI2cBus := AI2cBus;
  FChip := TGpioChip.Create;
  SetLength(FLines, FChip.LineCount);
end;

destructor TLinuxBoard.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FLines) do
    FLines[I].Free;
  FI2c.Free;
  FChip.Free;
  inherited Destroy;
end;

function TLinuxBoard.Name: string;
begin
  Result := FChip.ChipLabel;
end;

function TLinuxBoard.Canonical(const Pin: string): string;
begin
  Result := StripPrefix(Pin, ['', 'GPIO', 'BCM', 'GP']);
end;

function TLinuxBoard.Number(const Pin: string): Integer;
begin
  Result := PinNumber(Pin);
  if (Result < 0) or (Result > High(FLines)) then
    raise EBoardError.CreateFmt('this board has no pin ''%s''', [Pin]);
end;

function TLinuxBoard.LineOf(const Pin: string): TGpioLine;
begin
  Result := FLines[Number(Pin)];
end;

procedure TLinuxBoard.DoSetMode(const Pin: string; Mode: TPinMode);
var
  I: Integer;
begin
  I := Number(Pin);
  if not (Mode in INPUTS + [pmOutput]) then
    raise EBoardError.Create(MODE_NAMES[Mode] + ' needs rgpiod or hardware: ' +
      'see TPiBoard and THardwarePwm');
  { the old mode is given back first }
  FreeAndNil(FLines[I]);
  case Mode of
    pmInput:
      FLines[I] := TGpioLine.CreateInput(FChip, I, gbNone);
    pmInputPullUp:
      FLines[I] := TGpioLine.CreateInput(FChip, I, gbPullUp);
    pmInputPullDown:
      FLines[I] := TGpioLine.CreateInput(FChip, I, gbPullDown);
  else
    FLines[I] := TGpioLine.CreateOutput(FChip, I);
  end;
end;

procedure TLinuxBoard.DoWrite(const Pin: string; Value: Boolean);
begin
  LineOf(Pin).Value := Value;
end;

function TLinuxBoard.DoRead(const Pin: string): Boolean;
begin
  Result := LineOf(Pin).Value;
end;

{ these three are never called, as DoSetMode raises }
function TLinuxBoard.DoAnalog(const Pin: string): Double;
begin
  Result := 0;
  raise EBoardError.Create('no analog input ' + Pin);
end;

procedure TLinuxBoard.DoPwm(const Pin: string; const Value: Double);
begin
  raise EBoardError.Create('no PWM on pin ' + Pin);
end;

procedure TLinuxBoard.DoServo(const Pin: string; Micros: Integer);
begin
  raise EBoardError.Create('no servo on pin ' + Pin);
end;

{ the bus is opened when it is used first, for it may be switched off }
function TLinuxBoard.Bus: TI2cBus;
begin
  if FI2c = nil then
    FI2c := TI2cBus.Create(FI2cBus);
  Result := FI2c;
end;

procedure TLinuxBoard.DoI2cWrite(Address: Integer;
  const Data: RawByteString);
begin
  Bus.Write(Address, Data);
end;

function TLinuxBoard.DoI2cRead(Address, Count: Integer): RawByteString;
begin
  Result := Bus.Read(Address, Count);
end;

function TLinuxBoard.I2cScan: TBoardAddresses;
var
  Address: Integer;
begin
  Result := nil;
  for Address in Bus.Scan do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Address;
  end;
end;

function TLinuxBoard.I2cReadRegister(Address, Register, Count: Integer):
  RawByteString;
begin
  CheckI2c(Address, Register, Count);
  Result := Bus.ReadRegister(Address, Register, Count);
end;

{ ---- Which board is it? ---- }

type
  TUsbName = record
    Vid, Pid: Word;
    Kind: TBoardKind;
    Description: string;
  end;

const
  { a Pid of 0 stands for all others of the maker; more exact lines come
    first. The numbers of the Arduinos are from boards.txt of the Arduino
    IDE }
  USB_NAMES: array[0..37] of TUsbName = (
    (Vid: $2341; Pid: $0001; Kind: bkArduino; Description: 'Arduino Uno'),
    (Vid: $2341; Pid: $0043; Kind: bkArduino; Description: 'Arduino Uno'),
    (Vid: $2341; Pid: $0243; Kind: bkArduino; Description: 'Arduino Uno'),
    (Vid: $2A03; Pid: $0043; Kind: bkArduino; Description: 'Arduino Uno'),
    (Vid: $2341; Pid: $006A; Kind: bkArduino;
      Description: 'Arduino Uno Mini'),
    (Vid: $2341; Pid: $0010; Kind: bkArduino;
      Description: 'Arduino Mega 2560'),
    (Vid: $2341; Pid: $0042; Kind: bkArduino;
      Description: 'Arduino Mega 2560'),
    (Vid: $2341; Pid: $0242; Kind: bkArduino;
      Description: 'Arduino Mega 2560'),
    (Vid: $2A03; Pid: $0010; Kind: bkArduino;
      Description: 'Arduino Mega 2560'),
    (Vid: $2A03; Pid: $0042; Kind: bkArduino;
      Description: 'Arduino Mega 2560'),
    (Vid: $2341; Pid: $8036; Kind: bkArduino;
      Description: 'Arduino Leonardo'),
    (Vid: $2A03; Pid: $8036; Kind: bkArduino;
      Description: 'Arduino Leonardo'),
    (Vid: $2341; Pid: $8037; Kind: bkArduino; Description: 'Arduino Micro'),
    (Vid: $2A03; Pid: $8037; Kind: bkArduino; Description: 'Arduino Micro'),
    (Vid: $2341; Pid: 0; Kind: bkArduino; Description: 'Arduino'),
    (Vid: $2A03; Pid: 0; Kind: bkArduino; Description: 'Arduino'),
    (Vid: $0D28; Pid: $0204; Kind: bkMicrobit; Description: 'micro:bit'),
    (Vid: $2E8A; Pid: $0005; Kind: bkPico;
      Description: 'Raspberry Pi Pico with MicroPython'),
    (Vid: $2E8A; Pid: 0; Kind: bkPico; Description: 'Raspberry Pi Pico'),
    (Vid: $303A; Pid: 0; Kind: bkEsp32; Description: 'ESP32'),
    (Vid: $F055; Pid: 0; Kind: bkStm32;
      Description: 'STM32 with MicroPython'),
    (Vid: $0483; Pid: $3744; Kind: bkNone; Description: 'ST-Link/V1'),
    (Vid: $0483; Pid: $3748; Kind: bkNone; Description: 'ST-Link/V2'),
    (Vid: $0483; Pid: $374B; Kind: bkStm32;
      Description: 'STM32 Nucleo or Discovery'),
    (Vid: $0483; Pid: $374E; Kind: bkStm32;
      Description: 'STM32 Nucleo or Discovery'),
    (Vid: $0483; Pid: $374F; Kind: bkStm32;
      Description: 'STM32 Nucleo or Discovery'),
    (Vid: $0483; Pid: $3752; Kind: bkStm32;
      Description: 'STM32 Nucleo or Discovery'),
    (Vid: $0483; Pid: $3753; Kind: bkStm32;
      Description: 'STM32 Nucleo or Discovery'),
    (Vid: $0483; Pid: $3754; Kind: bkStm32;
      Description: 'STM32 Nucleo or Discovery'),
    (Vid: $0483; Pid: $5740; Kind: bkStm32; Description: 'STM32'),
    (Vid: $10C4; Pid: $EA60; Kind: bkSerialChip; Description: 'CP210x'),
    (Vid: $10C4; Pid: $EA70; Kind: bkSerialChip; Description: 'CP2105'),
    (Vid: $1A86; Pid: $7523; Kind: bkSerialChip; Description: 'CH340'),
    (Vid: $1A86; Pid: $55D3; Kind: bkSerialChip; Description: 'CH343'),
    (Vid: $1A86; Pid: $55D4; Kind: bkSerialChip; Description: 'CH9102'),
    (Vid: $0403; Pid: $6001; Kind: bkSerialChip; Description: 'FT232R'),
    (Vid: $0403; Pid: $6010; Kind: bkSerialChip; Description: 'FT2232'),
    (Vid: $0403; Pid: $6015; Kind: bkSerialChip; Description: 'FT231X'));

function GuessBoard(const Port: TSerialPortInfo): TBoardInfo;
var
  I: Integer;
begin
  Result.Port := Port;
  Result.Kind := bkNone;
  Result.Description := Port.Description;
  if not Port.IsUsb then
    Exit;
  for I := 0 to High(USB_NAMES) do
    if (USB_NAMES[I].Vid = Port.Vid) and
        ((USB_NAMES[I].Pid = Port.Pid) or (USB_NAMES[I].Pid = 0)) then
    begin
      Result.Kind := USB_NAMES[I].Kind;
      Result.Description := USB_NAMES[I].Description;
      Exit;
    end;
end;

function FindBoards: TBoardInfos;
var
  Port: TSerialPortInfo;
  Info: TBoardInfo;
  Pass: Boolean;
begin
  Result := nil;
  { those that are boards for sure come first }
  for Pass := False to True do
    for Port in SerialPort.ComPorts do
    begin
      Info := GuessBoard(Port);
      if (Info.Kind = bkNone) or
          ((Info.Kind = bkSerialChip) <> Pass) then
        Continue;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Info;
    end;
end;

function MicroPythonBoard(Python: TMicroPython): TMicroPythonBoard;
var
  Platform: string;
begin
  try
    Platform := Python.Platform;
  except
    Python.Free;
    raise;
  end;
  if Platform = 'microbit' then
    Result := TMicrobitBoard.CreateOn(Python, Platform)
  else
    Result := TMicroPythonBoard.CreateOn(Python, Platform);
end;

{ asks for both programs, the more likely one first }
function OpenPort(const PortName: string; Kind: TBoardKind): TBoard;
var
  Tries: Integer;
  UseFirmata: Boolean;
begin
  UseFirmata := Kind = bkArduino;
  for Tries := 1 to 2 do
  begin
    try
      if UseFirmata then
        Exit(TFirmataBoard.CreateOn(TFirmata.Create(PortName, 57600, 6)))
      else
        Exit(MicroPythonBoard(TMicroPython.Create(PortName, 115200, True,
          4)));
    except
      { no answer, or none that makes sense. If the port itself cannot be
        opened, that error goes on }
      on EFirmataError do ;
      on EMicroPythonError do ;
    end;
    UseFirmata := not UseFirmata;
  end;
  raise EBoardError.Create('the board at ' + PortName + ' does not answer: ' +
    'it needs StandardFirmata or MicroPython');
end;

function OpenBoard(const Where: string): TBoard;
var
  Found: TBoardInfos;
  Port: TSerialPortInfo;
  Kind: TBoardKind;
begin
  if Where = 'local' then
    Exit(TLinuxBoard.Create);
  if Copy(Where, 1, 5) = 'pi://' then
    Exit(TPiBoard.Create(Copy(Where, 6, MaxInt)));
  if Pos('://', Where) > 0 then
    Exit(TFirmataBoard.Create(Where));
  if Where = '' then
  begin
    Found := FindBoards;
    if Found = nil then
      raise EBoardError.Create('no board is plugged in');
    Exit(OpenPort(Found[0].Port.Device, Found[0].Kind));
  end;
  Kind := bkNone;
  for Port in SerialPort.ComPorts do
    if SameText(Port.Device, Where) then
      Kind := GuessBoard(Port).Kind;
  Result := OpenPort(Where, Kind);
end;

end.
