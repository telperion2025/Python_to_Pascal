unit Firmata;

{ Firmata - controls the pins of an Arduino, or of another board, from this
  computer. After the Python package pyFirmata 1.1.0 by Tino de Bruijn (MIT,
  LICENSE-pyfirmata.txt) and the description of the Firmata protocol, version
  2.6.

  The board needs the program StandardFirmata. It comes with the Arduino IDE:
  File, Examples, Firmata, StandardFirmata, and then Upload. For ESP32, STM32
  and Pico there is ConfigurableFirmata, which speaks the same language.

    Board := TFirmata.Create('/dev/ttyACM0');
    try
      Board.SetPinMode(13, Firmata.MODE_OUTPUT);
      Board.DigitalWrite(13, True);
      WriteLn(Board.AnalogRead(0):0:3);
    finally
      Board.Free;
    end;

  Differences from pyFirmata:
  - The pins, their modes and the resolution of each mode are always asked
    from the board, so there are no layouts of known boards.
  - The start is repeated until the board answers. pyFirmata waits five
    seconds and then listens once.
  - DigitalRead and AnalogRead ask the board and wait for its answer.
    pyFirmata gives the last value that an iterator thread has seen, or None.
  - I2C, pull-up resistors, the state of a pin and the sampling time are
    added.
  Not here: steppers, encoders, OneWire and the serial lines of the board,
  which StandardFirmata does not have. SendSysex and OnSysex reach them.

  A TFirmata belongs to one thread. What the board sends by itself is taken
  in whenever a method waits for something, and by Update. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors, SerialPort;

const
  { what a pin can be }
  MODE_INPUT = $00;
  MODE_OUTPUT = $01;
  MODE_ANALOG = $02;
  MODE_PWM = $03;
  MODE_SERVO = $04;
  MODE_SHIFT = $05;
  MODE_I2C = $06;
  MODE_ONEWIRE = $07;
  MODE_STEPPER = $08;
  MODE_ENCODER = $09;
  MODE_SERIAL = $0A;
  MODE_PULLUP = $0B;
  { nobody has set a mode yet }
  MODE_UNKNOWN = -1;

  { the first byte of a message }
  DIGITAL_MESSAGE = $90;
  ANALOG_MESSAGE = $E0;
  REPORT_ANALOG = $C0;
  REPORT_DIGITAL = $D0;
  SET_PIN_MODE = $F4;
  REPORT_VERSION = $F9;
  SYSTEM_RESET = $FF;
  START_SYSEX = $F0;
  END_SYSEX = $F7;

  { the second byte of a message that begins with START_SYSEX }
  ANALOG_MAPPING_QUERY = $69;
  ANALOG_MAPPING_RESPONSE = $6A;
  CAPABILITY_QUERY = $6B;
  CAPABILITY_RESPONSE = $6C;
  PIN_STATE_QUERY = $6D;
  PIN_STATE_RESPONSE = $6E;
  EXTENDED_ANALOG = $6F;
  SERVO_CONFIG = $70;
  STRING_DATA = $71;
  I2C_REQUEST = $76;
  I2C_REPLY = $77;
  I2C_CONFIG = $78;
  REPORT_FIRMWARE = $79;
  SAMPLING_INTERVAL = $7A;

  { a pin without an analog channel, and an I2C device without a register }
  NONE = -1;

type
  EFirmataError = class(EPyRuntimeError);
  { the board did not answer }
  EFirmataTimeout = class(EFirmataError);

  TFirmataMode = record
    Mode: Integer;
    { bits of a value in this mode: 10 for the analog inputs of an Uno }
    Resolution: Integer;
  end;

  TFirmataPin = record
    { what the board says the pin can do; empty for a pin that is not there
      or is used by the board itself }
    Modes: array of TFirmataMode;
    { the number of the analog input, or NONE }
    Channel: Integer;
    { the mode set by this program }
    Mode: Integer;
  end;

  { query_firmware: what PinState tells }
  TFirmataPinState = record
    Mode: Integer;
    { the value written last, not the voltage at the pin }
    State: LongWord;
  end;

  TFirmataDigitalEvent = procedure(Sender: TObject; Pin: Integer;
    Value: Boolean) of object;
  TFirmataAnalogEvent = procedure(Sender: TObject; Channel, Raw: Integer)
    of object;
  TFirmataTextEvent = procedure(Sender: TObject; const Text: string)
    of object;
  { Data as it was sent: every byte below 128 }
  TFirmataSysexEvent = procedure(Sender: TObject; Command: Byte;
    const Data: RawByteString) of object;

  TFirmata = class
  private
    FPort: TSerialBase;
    FOwnsPort: Boolean;
    FReplyTimeout: Double;
    { bytes of a message that is not complete yet }
    FPending: RawByteString;
    FPins: array of TFirmataPin;
    { the pins that were written high, eight to a port }
    FOutputs: array[0..15] of Byte;
    { the inputs as they were told last }
    FInputs: array[0..15] of Byte;
    FAnalog: array[0..15] of Integer;
    { count the messages, so that a wait can tell a new one }
    FDigitalCount, FAnalogCount: array[0..15] of LongWord;
    FReported: array[0..15] of Boolean;
    FHasFirmware, FHasCapabilities, FHasMapping: Boolean;
    FProtocolMajor, FProtocolMinor: Integer;
    FFirmwareMajor, FFirmwareMinor: Integer;
    FFirmwareName: string;
    { FNoDevice: the board said that an I2C device did not answer }
    FI2cReady, FNoDevice: Boolean;
    FI2cReplies, FStateReplies: LongWord;
    FI2cAddress, FI2cRegister: Integer;
    FI2cData: RawByteString;
    FState: TFirmataPinState;
    FStatePin: Integer;
    FLastText: string;
    FOnDigital: TFirmataDigitalEvent;
    FOnAnalog: TFirmataAnalogEvent;
    FOnText: TFirmataTextEvent;
    FOnSysex: TFirmataSysexEvent;
    procedure Start(const Limit: Double);
    { takes in what comes within Seconds; True if anything came }
    function Pump(const Seconds: Double): Boolean;
    { takes complete messages out of FPending }
    procedure Digest;
    procedure HandleSysex(const Body: RawByteString);
    procedure HandleDigital(APort, Mask: Integer);
    procedure HandleCapabilities(const Data: RawByteString);
    procedure SetPinCount(Count: Integer);
    procedure CheckPin(Pin: Integer);
    procedure CheckChannel(Channel: Integer);
    procedure WriteAnalog(Pin: Integer; Value: LongWord);
    procedure RequestI2c(Address, Flags: Integer; const Data: RawByteString);
    function GetPin(Pin: Integer): TFirmataPin;
    function GetPinCount: Integer;
    function GetPinMode(Pin: Integer): Integer;
  public
    { opens the port and waits for the board, which may need seconds: many
      boards start anew when their port is opened }
    constructor Create(const PortName: string; BaudRate: Integer = 57600;
      const StartTimeout: Double = 10);
    { with a port that is open, such as 'socket://192.168.1.20:3030' of
      SerialPort.SerialForUrl for a board with Wi-Fi }
    constructor CreateOn(APort: TSerialBase; OwnsPort: Boolean = True;
      const StartTimeout: Double = 10);
    destructor Destroy; override;

    { ---- pins ---- }
    procedure SetPinMode(Pin, Mode: Integer);
    procedure DigitalWrite(Pin: Integer; Value: Boolean);
    { an input as it is now; an output as it was written }
    function DigitalRead(Pin: Integer): Boolean;
    { from 0 to 1; Channel counts the analog inputs, 0 is A0 }
    function AnalogRead(Channel: Integer): Double;
    function AnalogReadRaw(Channel: Integer): Integer;
    { from 0 to 1, for a pin in MODE_PWM }
    procedure PwmWrite(Pin: Integer; const Value: Double);
    { puts the pin into MODE_SERVO; the times are the pulses for 0 and 180
      degrees in microseconds }
    procedure ServoConfig(Pin: Integer; MinPulse: Integer = 544;
      MaxPulse: Integer = 2400);
    { in degrees, or from 544 on the pulse in microseconds }
    procedure ServoWrite(Pin, Angle: Integer);
    { waits until the input has this value; False when the time is over }
    function WaitForPin(Pin: Integer; Value: Boolean;
      const Timeout: Double): Boolean;
    { does the pin have this mode? }
    function Supports(Pin, Mode: Integer): Boolean;
    function Resolution(Pin, Mode: Integer): Integer;
    { the pin of an analog input: 14 for A0 of an Uno }
    function PinOfChannel(Channel: Integer): Integer;
    function PinState(Pin: Integer): TFirmataPinState;

    { ---- I2C ---- }
    { is called with 0 by the methods below if the program does not call it.
      Delay is the time in microseconds that a device needs between the
      number of the register and its answer }
    procedure I2cConfig(Delay: Integer = 0);
    { StandardFirmata takes about 30 bytes at once. The protocol does not
      tell whether a device was there }
    procedure I2cWrite(Address: Integer; const Data: RawByteString);
    { the bytes that came: '' if there is no such device }
    function I2cRead(Address, Count: Integer): RawByteString;
    function I2cReadRegister(Address, Register, Count: Integer):
      RawByteString;

    { ---- the board ---- }
    { how often the board sends its analog inputs, in milliseconds }
    procedure SetSamplingInterval(Milliseconds: Integer);
    { should the board tell of changes by itself? DigitalRead and AnalogRead
      switch this on }
    procedure ReportDigital(APort: Integer; Enable: Boolean);
    procedure ReportAnalog(Channel: Integer; Enable: Boolean);
    { sends a text to the program on the board }
    procedure SendText(const Text: string);
    { Data must be bytes below 128; see ToPairs }
    procedure SendSysex(Command: Byte; const Data: RawByteString = '');
    { puts all pins back to how they were at the start }
    procedure Reset;
    { takes in what the board has sent, and waits up to Seconds for it.
      False if there was nothing }
    function Update(const Seconds: Double = 0): Boolean;

    property Port: TSerialBase read FPort;
    property PinCount: Integer read GetPinCount;
    property Pins[Pin: Integer]: TFirmataPin read GetPin;
    property PinMode[Pin: Integer]: Integer read GetPinMode write SetPinMode;
    property FirmwareName: string read FFirmwareName;
    property FirmwareMajor: Integer read FFirmwareMajor;
    property FirmwareMinor: Integer read FFirmwareMinor;
    property ProtocolMajor: Integer read FProtocolMajor;
    property ProtocolMinor: Integer read FProtocolMinor;
    { the last text of the board; it tells of errors this way }
    property LastText: string read FLastText;
    { how long to wait for an answer, in seconds }
    property ReplyTimeout: Double read FReplyTimeout write FReplyTimeout;
    { are called from within Update and every method that waits }
    property OnDigital: TFirmataDigitalEvent read FOnDigital write FOnDigital;
    property OnAnalog: TFirmataAnalogEvent read FOnAnalog write FOnAnalog;
    property OnText: TFirmataTextEvent read FOnText write FOnText;
    property OnSysex: TFirmataSysexEvent read FOnSysex write FOnSysex;
  end;

{ to_two_bytes and from_two_bytes for a whole text: every byte becomes two
  with seven bits each, the lower ones first }
function ToPairs(const Data: RawByteString): RawByteString;
function FromPairs(const Data: RawByteString): RawByteString;

implementation

uses
  Math;

const
  { how long one look at the port lasts, in seconds }
  SLICE = 0.05;
  { in I2C requests: what to do, in bits 3 and 4 }
  I2C_WRITE = $00;
  I2C_READ_ONCE = $08;

function ToPairs(const Data: RawByteString): RawByteString;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, 2 * Length(Data));
  for I := 1 to Length(Data) do
  begin
    Result[2 * I - 1] := Chr(Ord(Data[I]) and $7F);
    Result[2 * I] := Chr(Ord(Data[I]) shr 7);
  end;
end;

function FromPairs(const Data: RawByteString): RawByteString;
var
  I: Integer;
begin
  Result := '';
  { a half pair at the end is dropped }
  SetLength(Result, Length(Data) div 2);
  for I := 1 to Length(Result) do
    Result[I] := Chr((Ord(Data[2 * I - 1]) or (Ord(Data[2 * I]) shl 7)) and
      $FF);
end;

{ ---- Start and end ---- }

constructor TFirmata.Create(const PortName: string; BaudRate: Integer;
  const StartTimeout: Double);
begin
  CreateOn(SerialPort.SerialForUrl(PortName, BaudRate), True, StartTimeout);
end;

constructor TFirmata.CreateOn(APort: TSerialBase; OwnsPort: Boolean;
  const StartTimeout: Double);
begin
  inherited Create;
  FPort := APort;
  FOwnsPort := OwnsPort;
  FReplyTimeout := 2;
  FPort.Timeout := SLICE;
  Start(StartTimeout);
end;

destructor TFirmata.Destroy;
begin
  if FOwnsPort then
    FPort.Free;
  inherited Destroy;
end;

{ Asks for the firmware until there is an answer. A board that starts anew
  first runs its boot loader, which does not answer, and a question that
  comes then is lost. }
procedure TFirmata.Start(const Limit: Double);
var
  Started, Asked: Int64;

  function Seconds(Since: Int64): Double;
  begin
    Result := (SerialPort.MonotonicNs - Since) / 1e9;
  end;

  { sends a question again and again until its answer is there }
  procedure Ask(Command: Byte; constref Answered: Boolean);
  begin
    SendSysex(Command);
    Asked := SerialPort.MonotonicNs;
    while not Answered do
    begin
      if Seconds(Started) > Limit then
        raise EFirmataTimeout.Create('no answer from ' + FPort.Port +
          ': is StandardFirmata on the board, and is the speed right?');
      Pump(SLICE);
      if (not Answered) and (Seconds(Asked) >= 1) then
      begin
        SendSysex(Command);
        Asked := SerialPort.MonotonicNs;
      end;
    end;
  end;

begin
  Started := SerialPort.MonotonicNs;
  Ask(REPORT_FIRMWARE, FHasFirmware);
  Ask(CAPABILITY_QUERY, FHasCapabilities);
  Ask(ANALOG_MAPPING_QUERY, FHasMapping);
end;

{ ---- What comes from the board ---- }

function TFirmata.Pump(const Seconds: Double): Boolean;
var
  Until_: Int64;
  Got: RawByteString;
begin
  Result := False;
  Until_ := SerialPort.MonotonicNs + Round(Seconds * 1e9);
  repeat
    Got := FPort.ReadAll;
    { a wait for the first byte }
    if (Got = '') and (Seconds > 0) then
      Got := FPort.Read(1);
    if Got <> '' then
    begin
      FPending := FPending + Got;
      Digest;
      Exit(True);
    end;
  until SerialPort.MonotonicNs >= Until_;
end;

procedure TFirmata.Digest;
var
  First, Size, I: Integer;
  Message: RawByteString;
begin
  while FPending <> '' do
  begin
    First := Ord(FPending[1]);
    { bytes below 128 only follow others: here they are the rest of
      something that began before this program did }
    if First < $80 then
    begin
      Delete(FPending, 1, 1);
      Continue;
    end;
    if First = START_SYSEX then
    begin
      { up to the next byte with bit 7 }
      I := 2;
      while (I <= Length(FPending)) and (Ord(FPending[I]) < $80) do
        Inc(I);
      if I > Length(FPending) then
        Exit;
      Message := Copy(FPending, 2, I - 2);
      if Ord(FPending[I]) = END_SYSEX then
      begin
        Delete(FPending, 1, I);
        if Message <> '' then
          HandleSysex(Message);
      end
      else
        { it was cut off, and that byte begins something new }
        Delete(FPending, 1, I - 1);
      Continue;
    end;
    case First and $F0 of
      DIGITAL_MESSAGE, ANALOG_MESSAGE: Size := 3;
      REPORT_ANALOG, REPORT_DIGITAL: Size := 2;
    else
      if First = REPORT_VERSION then
        Size := 3
      else
        Size := 1;
    end;
    { it may be cut off, too }
    I := 2;
    while (I <= Length(FPending)) and (I <= Size) and
        (Ord(FPending[I]) < $80) do
      Inc(I);
    if I <= Size then
    begin
      if I > Length(FPending) then
        Exit;
      Delete(FPending, 1, I - 1);
      Continue;
    end;
    Message := Copy(FPending, 1, Size);
    Delete(FPending, 1, Size);
    if Size < 3 then
      Continue;
    I := Ord(Message[2]) or (Ord(Message[3]) shl 7);
    if First = REPORT_VERSION then
    begin
      FProtocolMajor := Ord(Message[2]);
      FProtocolMinor := Ord(Message[3]);
    end
    else if First and $F0 = DIGITAL_MESSAGE then
      HandleDigital(First and $0F, I)
    else
    begin
      FAnalog[First and $0F] := I;
      Inc(FAnalogCount[First and $0F]);
      if Assigned(FOnAnalog) then
        FOnAnalog(Self, First and $0F, I);
    end;
  end;
end;

procedure TFirmata.HandleDigital(APort, Mask: Integer);
var
  Before, Bit, Pin: Integer;
begin
  Before := FInputs[APort];
  FInputs[APort] := Mask and $FF;
  Inc(FDigitalCount[APort]);
  if not Assigned(FOnDigital) then
    Exit;
  for Bit := 0 to 7 do
    if (Before xor Mask) and (1 shl Bit) <> 0 then
    begin
      Pin := 8 * APort + Bit;
      if Pin < Length(FPins) then
        FOnDigital(Self, Pin, Mask and (1 shl Bit) <> 0);
    end;
end;

procedure TFirmata.SetPinCount(Count: Integer);
var
  Old: Integer;
begin
  Old := Length(FPins);
  if Count <= Old then
    Exit;
  SetLength(FPins, Count);
  while Old < Count do
  begin
    FPins[Old].Channel := NONE;
    FPins[Old].Mode := MODE_UNKNOWN;
    Inc(Old);
  end;
end;

{ for each pin its modes, each with a resolution, and then 127 }
procedure TFirmata.HandleCapabilities(const Data: RawByteString);
var
  I, Pin, Count: Integer;
begin
  I := 1;
  Pin := 0;
  while I <= Length(Data) do
  begin
    SetPinCount(Pin + 1);
    FPins[Pin].Modes := nil;
    while (I < Length(Data)) and (Ord(Data[I]) <> $7F) do
    begin
      Count := Length(FPins[Pin].Modes);
      SetLength(FPins[Pin].Modes, Count + 1);
      FPins[Pin].Modes[Count].Mode := Ord(Data[I]);
      FPins[Pin].Modes[Count].Resolution := Ord(Data[I + 1]);
      Inc(I, 2);
    end;
    { the 127 }
    Inc(I);
    Inc(Pin);
  end;
  FHasCapabilities := True;
end;

procedure TFirmata.HandleSysex(const Body: RawByteString);
var
  Command: Byte;
  Data, Plain: RawByteString;
  I: Integer;
begin
  Command := Ord(Body[1]);
  Data := Copy(Body, 2, MaxInt);
  case Command of
    REPORT_FIRMWARE:
      if Length(Data) >= 2 then
      begin
        FFirmwareMajor := Ord(Data[1]);
        FFirmwareMinor := Ord(Data[2]);
        FFirmwareName := FromPairs(Copy(Data, 3, MaxInt));
        FHasFirmware := True;
      end;
    CAPABILITY_RESPONSE:
      HandleCapabilities(Data);
    ANALOG_MAPPING_RESPONSE:
      begin
        SetPinCount(Length(Data));
        for I := 1 to Length(Data) do
          if Ord(Data[I]) = $7F then
            FPins[I - 1].Channel := NONE
          else
            FPins[I - 1].Channel := Ord(Data[I]);
        FHasMapping := True;
      end;
    PIN_STATE_RESPONSE:
      if Length(Data) >= 2 then
      begin
        FStatePin := Ord(Data[1]);
        FState.Mode := Ord(Data[2]);
        FState.State := 0;
        { seven bits in each byte, the lowest first }
        for I := Min(Length(Data), 6) downto 3 do
          FState.State := (FState.State shl 7) or Ord(Data[I]);
        Inc(FStateReplies);
      end;
    STRING_DATA:
      begin
        FLastText := FromPairs(Data);
        if Pos('I2C: Too few', FLastText) = 1 then
          FNoDevice := True;
        if Assigned(FOnText) then
          FOnText(Self, FLastText);
      end;
    I2C_REPLY:
      if Length(Data) >= 4 then
      begin
        FI2cAddress := Ord(Data[1]) or (Ord(Data[2]) shl 7);
        FI2cRegister := Ord(Data[3]) or (Ord(Data[4]) shl 7);
        Plain := FromPairs(Copy(Data, 5, MaxInt));
        FI2cData := Plain;
        Inc(FI2cReplies);
      end;
  end;
  if Assigned(FOnSysex) then
    FOnSysex(Self, Command, Data);
end;

function TFirmata.Update(const Seconds: Double): Boolean;
begin
  Result := Pump(Seconds);
end;

{ ---- What goes to the board ---- }

procedure TFirmata.SendSysex(Command: Byte; const Data: RawByteString);
var
  C: Char;
begin
  for C in Data do
    if Ord(C) >= $80 then
      raise EPyValueError.Create('Sysex data must be bytes below 128');
  FPort.Write(Chr(START_SYSEX) + Chr(Command) + Data + Chr(END_SYSEX));
end;

procedure TFirmata.SendText(const Text: string);
begin
  SendSysex(STRING_DATA, ToPairs(Text));
end;

procedure TFirmata.Reset;
var
  I: Integer;
begin
  FPort.Write(Chr(SYSTEM_RESET));
  for I := 0 to High(FPins) do
    FPins[I].Mode := MODE_UNKNOWN;
  for I := 0 to 15 do
  begin
    FOutputs[I] := 0;
    FReported[I] := False;
  end;
  FI2cReady := False;
end;

procedure TFirmata.SetSamplingInterval(Milliseconds: Integer);
begin
  if (Milliseconds < 1) or (Milliseconds > $3FFF) then
    raise EPyValueError.Create('The sampling interval must be 1 to 16383');
  SendSysex(SAMPLING_INTERVAL, Chr(Milliseconds and $7F) +
    Chr(Milliseconds shr 7));
end;

{ ---- Pins ---- }

procedure TFirmata.CheckPin(Pin: Integer);
begin
  if (Pin < 0) or (Pin > High(FPins)) then
    raise EPyIndexError.CreateFmt('no pin %d, the board has the pins 0 to %d',
      [Pin, High(FPins)]);
end;

procedure TFirmata.CheckChannel(Channel: Integer);
begin
  { a message has room for 16 of them }
  if (Channel < 0) or (Channel > 15) or (PinOfChannel(Channel) = NONE) then
    raise EPyIndexError.CreateFmt('no analog input %d', [Channel]);
end;

function TFirmata.GetPinCount: Integer;
begin
  Result := Length(FPins);
end;

function TFirmata.GetPin(Pin: Integer): TFirmataPin;
begin
  CheckPin(Pin);
  Result := FPins[Pin];
  { a copy, so that nobody changes the real one }
  SetLength(Result.Modes, Length(Result.Modes));
end;

function TFirmata.GetPinMode(Pin: Integer): Integer;
begin
  CheckPin(Pin);
  Result := FPins[Pin].Mode;
end;

function TFirmata.Resolution(Pin, Mode: Integer): Integer;
var
  I: Integer;
begin
  CheckPin(Pin);
  for I := 0 to High(FPins[Pin].Modes) do
    if FPins[Pin].Modes[I].Mode = Mode then
      Exit(FPins[Pin].Modes[I].Resolution);
  Result := NONE;
end;

function TFirmata.Supports(Pin, Mode: Integer): Boolean;
begin
  Result := Resolution(Pin, Mode) <> NONE;
end;

function TFirmata.PinOfChannel(Channel: Integer): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FPins) do
    if FPins[I].Channel = Channel then
      Exit(I);
  Result := NONE;
end;

procedure TFirmata.SetPinMode(Pin, Mode: Integer);
var
  Old: Boolean;
begin
  CheckPin(Pin);
  { older programs on the board switch the pull-up on when a high value is
    written to an input }
  Old := (Mode = MODE_PULLUP) and not Supports(Pin, MODE_PULLUP) and
    Supports(Pin, MODE_INPUT);
  if not (Old or Supports(Pin, Mode)) then
    raise EFirmataError.CreateFmt('pin %d cannot be used in mode %d',
      [Pin, Mode]);
  FOutputs[Pin div 8] := FOutputs[Pin div 8] and not (1 shl (Pin mod 8));
  if Old then
  begin
    FPort.Write(Chr(SET_PIN_MODE) + Chr(Pin) + Chr(MODE_INPUT));
    FPins[Pin].Mode := MODE_PULLUP;
    DigitalWrite(Pin, True);
  end
  else
  begin
    FPort.Write(Chr(SET_PIN_MODE) + Chr(Pin) + Chr(Mode));
    FPins[Pin].Mode := Mode;
  end;
end;

procedure TFirmata.DigitalWrite(Pin: Integer; Value: Boolean);
var
  Number, Mask: Integer;
begin
  CheckPin(Pin);
  Number := Pin div 8;
  if Number > 15 then
    raise EPyIndexError.CreateFmt('pin %d is too high for this message',
      [Pin]);
  Mask := 1 shl (Pin mod 8);
  if Value then
    FOutputs[Number] := FOutputs[Number] or Mask
  else
    FOutputs[Number] := FOutputs[Number] and not Mask;
  { always all eight pins of a port }
  FPort.Write(Chr(DIGITAL_MESSAGE or Number) +
    Chr(FOutputs[Number] and $7F) + Chr(FOutputs[Number] shr 7));
end;

procedure TFirmata.ReportDigital(APort: Integer; Enable: Boolean);
begin
  if (APort < 0) or (APort > 15) then
    raise EPyIndexError.CreateFmt('no port %d', [APort]);
  FReported[APort] := Enable;
  FPort.Write(Chr(REPORT_DIGITAL or APort) + Chr(Ord(Enable)));
end;

procedure TFirmata.ReportAnalog(Channel: Integer; Enable: Boolean);
begin
  CheckChannel(Channel);
  FPort.Write(Chr(REPORT_ANALOG or Channel) + Chr(Ord(Enable)));
end;

function TFirmata.DigitalRead(Pin: Integer): Boolean;
var
  Number, Mask: Integer;
  Count: LongWord;
  Started: Int64;
begin
  CheckPin(Pin);
  Number := Pin div 8;
  Mask := 1 shl (Pin mod 8);
  case FPins[Pin].Mode of
    MODE_OUTPUT:
      Exit(FOutputs[Number] and Mask <> 0);
    MODE_INPUT, MODE_PULLUP: ;
  else
    raise EFirmataError.CreateFmt('pin %d is not an input', [Pin]);
  end;
  { older messages first, so that the next one is the answer }
  while Pump(0) do ;
  Count := FDigitalCount[Number];
  { the board answers to this with the pins as they are }
  ReportDigital(Number, True);
  Started := SerialPort.MonotonicNs;
  while FDigitalCount[Number] = Count do
  begin
    if (SerialPort.MonotonicNs - Started) / 1e9 > FReplyTimeout then
      raise EFirmataTimeout.CreateFmt('no answer about pin %d', [Pin]);
    Pump(SLICE);
  end;
  Result := FInputs[Number] and Mask <> 0;
end;

function TFirmata.WaitForPin(Pin: Integer; Value: Boolean;
  const Timeout: Double): Boolean;
var
  Started: Int64;
  Mask: Integer;
begin
  Started := SerialPort.MonotonicNs;
  { this also switches on that the board tells of changes }
  if DigitalRead(Pin) = Value then
    Exit(True);
  Mask := 1 shl (Pin mod 8);
  while (Timeout < 0) or
      ((SerialPort.MonotonicNs - Started) / 1e9 < Timeout) do
  begin
    Pump(SLICE);
    if (FInputs[Pin div 8] and Mask <> 0) = Value then
      Exit(True);
  end;
  Result := False;
end;

function TFirmata.AnalogReadRaw(Channel: Integer): Integer;
var
  Count: LongWord;
  Started: Int64;
  Pin: Integer;
begin
  CheckChannel(Channel);
  Pin := PinOfChannel(Channel);
  if FPins[Pin].Mode <> MODE_ANALOG then
    SetPinMode(Pin, MODE_ANALOG);
  while Pump(0) do ;
  Count := FAnalogCount[Channel];
  { this is answered at once as well }
  ReportAnalog(Channel, True);
  Started := SerialPort.MonotonicNs;
  while FAnalogCount[Channel] = Count do
  begin
    if (SerialPort.MonotonicNs - Started) / 1e9 > FReplyTimeout then
      raise EFirmataTimeout.CreateFmt('no answer about analog input %d',
        [Channel]);
    Pump(SLICE);
  end;
  Result := FAnalog[Channel];
end;

function TFirmata.AnalogRead(Channel: Integer): Double;
var
  Raw, Bits: Integer;
begin
  Raw := AnalogReadRaw(Channel);
  Bits := Resolution(PinOfChannel(Channel), MODE_ANALOG);
  Result := Raw / ((Int64(1) shl Bits) - 1);
end;

procedure TFirmata.WriteAnalog(Pin: Integer; Value: LongWord);
var
  Data: RawByteString;
begin
  if (Pin <= 15) and (Value <= $3FFF) then
  begin
    FPort.Write(Chr(ANALOG_MESSAGE or Pin) + Chr(Value and $7F) +
      Chr(Value shr 7));
    Exit;
  end;
  { the long form: any pin, and as many bytes as the value needs }
  Data := Chr(Pin) + Chr(Value and $7F) + Chr((Value shr 7) and $7F);
  Value := Value shr 14;
  while Value > 0 do
  begin
    Data := Data + Chr(Value and $7F);
    Value := Value shr 7;
  end;
  SendSysex(EXTENDED_ANALOG, Data);
end;

procedure TFirmata.PwmWrite(Pin: Integer; const Value: Double);
var
  Bits: Integer;
begin
  CheckPin(Pin);
  if FPins[Pin].Mode <> MODE_PWM then
    raise EFirmataError.CreateFmt('pin %d is not in MODE_PWM', [Pin]);
  if not ((Value >= 0) and (Value <= 1)) then
    raise EPyValueError.Create('a PWM value must be 0 to 1');
  Bits := Resolution(Pin, MODE_PWM);
  WriteAnalog(Pin, Round(Value * ((Int64(1) shl Bits) - 1)));
end;

procedure TFirmata.ServoConfig(Pin: Integer; MinPulse, MaxPulse: Integer);
begin
  CheckPin(Pin);
  if (MinPulse < 0) or (MaxPulse > $3FFF) or (MinPulse >= MaxPulse) then
    raise EPyValueError.Create('the pulses must be 0 to 16383, the shorter ' +
      'one first');
  if not Supports(Pin, MODE_SERVO) then
    raise EFirmataError.CreateFmt('pin %d cannot drive a servo', [Pin]);
  SendSysex(SERVO_CONFIG, Chr(Pin) + Chr(MinPulse and $7F) +
    Chr(MinPulse shr 7) + Chr(MaxPulse and $7F) + Chr(MaxPulse shr 7));
  SetPinMode(Pin, MODE_SERVO);
end;

procedure TFirmata.ServoWrite(Pin, Angle: Integer);
begin
  CheckPin(Pin);
  if FPins[Pin].Mode <> MODE_SERVO then
    raise EFirmataError.CreateFmt('pin %d is not in MODE_SERVO', [Pin]);
  if (Angle < 0) or (Angle > $3FFF) or
      ((Angle > 180) and (Angle < 544)) then
    raise EPyValueError.Create('a servo takes 0 to 180 degrees, or 544 ' +
      'microseconds and more');
  WriteAnalog(Pin, Angle);
end;

function TFirmata.PinState(Pin: Integer): TFirmataPinState;
var
  Count: LongWord;
  Started: Int64;
begin
  CheckPin(Pin);
  Count := FStateReplies;
  SendSysex(PIN_STATE_QUERY, Chr(Pin));
  Started := SerialPort.MonotonicNs;
  while (FStateReplies = Count) or (FStatePin <> Pin) do
  begin
    if (SerialPort.MonotonicNs - Started) / 1e9 > FReplyTimeout then
      raise EFirmataTimeout.CreateFmt('no answer about the state of pin %d',
        [Pin]);
    Pump(SLICE);
  end;
  Result := FState;
end;

{ ---- I2C ---- }

procedure TFirmata.I2cConfig(Delay: Integer);
begin
  if (Delay < 0) or (Delay > $3FFF) then
    raise EPyValueError.Create('the delay must be 0 to 16383');
  SendSysex(I2C_CONFIG, Chr(Delay and $7F) + Chr(Delay shr 7));
  FI2cReady := True;
end;

procedure TFirmata.RequestI2c(Address, Flags: Integer;
  const Data: RawByteString);
begin
  if (Address < 0) or (Address > $7F) then
    raise EPyValueError.Create('an I2C address must be 0 to 127');
  if not FI2cReady then
    I2cConfig(0);
  SendSysex(I2C_REQUEST, Chr(Address) + Chr(Flags) + Data);
end;

procedure TFirmata.I2cWrite(Address: Integer; const Data: RawByteString);
begin
  RequestI2c(Address, I2C_WRITE, ToPairs(Data));
end;

function TFirmata.I2cReadRegister(Address, Register, Count: Integer):
  RawByteString;
var
  Request: RawByteString;
  Replies: LongWord;
  Started: Int64;
begin
  if (Count < 1) or (Count > $FF) then
    raise EPyValueError.Create('the number of bytes must be 1 to 255');
  if (Register < NONE) or (Register > $FF) then
    raise EPyValueError.Create('a register must be 0 to 255');
  Request := ToPairs(Chr(Count));
  if Register <> NONE then
    Request := ToPairs(Chr(Register)) + Request;
  Replies := FI2cReplies;
  FNoDevice := False;
  RequestI2c(Address, I2C_READ_ONCE, Request);
  Started := SerialPort.MonotonicNs;
  while (FI2cReplies = Replies) or (FI2cAddress <> Address) or
      (FI2cRegister <> Max(Register, 0)) do
  begin
    if (SerialPort.MonotonicNs - Started) / 1e9 > FReplyTimeout then
      raise EFirmataTimeout.CreateFmt('no answer about I2C device %d',
        [Address]);
    Pump(SLICE);
  end;
  Result := FI2cData;
  { older programs on the board send zeros for bytes that never came, but
    they say so before }
  if FNoDevice and (Length(Result) >= Count) then
    Result := '';
end;

function TFirmata.I2cRead(Address, Count: Integer): RawByteString;
begin
  Result := I2cReadRegister(Address, NONE, Count);
end;

end.
