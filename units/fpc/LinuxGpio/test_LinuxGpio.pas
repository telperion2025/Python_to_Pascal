program test_LinuxGpio;

{ Test of LinuxGpio. TFakeKernel stands in the place of Linux. It reads and
  writes the records at the offsets that the C compiler gives for
  linux/gpio.h, linux/i2c.h, linux/i2c-dev.h and linux/spi/spidev.h (Linux
  6.8, 64 bits), and knows the requests by the numbers from there. So this
  part runs on every system.

  With a real kernel, as root:  test_LinuxGpio live
  needs the kernel modules gpio-sim, with a chip called pinctrl-sim that has
  28 lines and a line 17 called GPIO17, and i2c-stub with chip_addr=0x50.

  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyErrors, TestKit, LinuxGpio;

type
  TFakeKernel = class(TLinuxKernel)
  private
    FNextFd: Integer;
  public
    { what was asked, in words }
    Log: string;
    { of the pins, and of the edges to come }
    Levels: QWord;
    Edges: Integer;
    { the memory of an I2C device at $50, and the byte that is next }
    Memory: array[0..255] of Byte;
    Cursor: Byte;
    PlainI2c: Boolean;
    Selected: PtrUInt;
    { the pin of each file, from 100 on }
    Pins: array[100..199] of Integer;
    procedure Note(const Text: string; const Values: array of const);
    function Open(const Path: string): Integer; override;
    procedure Close(Fd: Integer); override;
    function Ioctl(Fd: Integer; Request: LongWord; Data: Pointer): Integer;
      override;
    function Read(Fd: Integer; Data: Pointer; Count: Integer): Integer;
      override;
    function Wait(Fd: Integer; const Seconds: Double): Integer; override;
  end;

procedure TFakeKernel.Note(const Text: string;
  const Values: array of const);
begin
  Log := Log + Format(Text, Values) + '; ';
end;

function TFakeKernel.Open(const Path: string): Integer;
begin
  { ENOENT; chip 1 is a gap }
  Result := -2;
  if Path = '/dev/gpiochip0' then
    Result := 10
  else if Path = '/dev/gpiochip2' then
    Result := 12
  else if Path = '/dev/i2c-1' then
    Result := 20
  else if Path = '/dev/spidev0.1' then
    Result := 30;
end;

procedure TFakeKernel.Close(Fd: Integer);
begin
  if Fd >= 30 then
    Note('close %d', [Fd]);
end;

{ numbers at an offset }
function Long(Data: Pointer; Offset: PtrUInt): PLongWord;
begin
  Result := PLongWord(PByte(Data) + Offset);
end;

function Quad(Data: Pointer; Offset: PtrUInt): PQWord;
begin
  Result := PQWord(PByte(Data) + Offset);
end;

procedure PutName(Data: Pointer; Offset: PtrUInt; const Name: string);
begin
  System.Move(PChar(Name)^, (PByte(Data) + Offset)^, Length(Name) + 1);
end;

function TFakeKernel.Ioctl(Fd: Integer; Request: LongWord; Data: Pointer):
  Integer;
var
  I, J, Address, Size: Integer;
  Message, Buffer: PByte;
begin
  Result := 0;
  case Request of
    { GPIO_GET_CHIPINFO_IOCTL }
    $8044B401:
      if Fd = 12 then
      begin
        PutName(Data, 0, 'gpiochip2');
        PutName(Data, 32, 'pinctrl-rp1');
        Long(Data, 64)^ := 54;
      end
      else
      begin
        PutName(Data, 0, 'gpiochip0');
        PutName(Data, 32, 'gpio-brcmstb');
        Long(Data, 64)^ := 4;
      end;
    { GPIO_V2_GET_LINEINFO_IOCTL }
    $C100B405:
      begin
        PutName(Data, 0, 'GPIO' + IntToStr(Long(Data, 64)^));
        if Long(Data, 64)^ = 4 then
        begin
          PutName(Data, 32, 'onewire');
          { used, active low, output, pull-down }
          Quad(Data, 72)^ := 1 or 2 or 8 or $200;
        end;
      end;
    { GPIO_V2_GET_LINE_IOCTL }
    $C250B407:
      begin
        { EBUSY }
        if Long(Data, 0)^ = 4 then
          Exit(-16);
        Inc(FNextFd);
        Pins[99 + FNextFd] := Long(Data, 0)^;
        Long(Data, 588)^ := 99 + FNextFd;
        Note('line %d of %d for %s flags %x', [Long(Data, 0)^,
          Long(Data, 560)^, PChar(Data) + 256, Quad(Data, 288)^]);
        { one attribute: number, value, and which lines }
        if Long(Data, 296)^ = 1 then
          Note('attribute %d is %d for %d', [Long(Data, 320)^,
            Quad(Data, 328)^, Quad(Data, 336)^]);
      end;
    { GPIO_V2_LINE_GET_VALUES_IOCTL }
    $C010B40E:
      Quad(Data, 0)^ := (Levels shr Pins[Fd]) and Quad(Data, 8)^;
    { GPIO_V2_LINE_SET_VALUES_IOCTL }
    $C010B40F:
      Note('pin %d set %d for %d', [Pins[Fd], Quad(Data, 0)^,
        Quad(Data, 8)^]);
    { I2C_SLAVE }
    $0703:
      Selected := PtrUInt(Data);
    { I2C_FUNCS: plain I2C, or the quick write and the block transfers }
    $0705:
      if PlainI2c then
        PPtrUInt(Data)^ := $0EFF0009
      else
        PPtrUInt(Data)^ := $0C010000;
    { I2C_RDWR: address, flags, length and buffer of each message }
    $0707:
      for I := 0 to Integer(Long(Data, SizeOf(Pointer))^) - 1 do
      begin
        Message := PByte(PPointer(Data)^) + I * (8 + SizeOf(Pointer));
        {$IFNDEF CPU64}
        Message := PByte(PPointer(Data)^) + I * 12;
        {$ENDIF}
        Address := PWord(Message)^;
        Size := PWord(Message + 4)^;
        Buffer := PPointer(Message + 8)^;
        { ENXIO, or EREMOTEIO on other controllers }
        if Address <> $50 then
          Exit(-6);
        if PWord(Message + 2)^ and 1 <> 0 then
          for J := 0 to Size - 1 do
          begin
            Buffer[J] := Memory[Cursor];
            Cursor := (Cursor + 1) and $FF;
          end
        else
          for J := 0 to Size - 1 do
            if J = 0 then
              Cursor := Buffer[J]
            else
            begin
              Memory[Cursor] := Buffer[J];
              Cursor := (Cursor + 1) and $FF;
            end;
      end;
    { I2C_SMBUS: read, command, kind and data }
    $0720:
      begin
        Note('smbus %d at %x command %x kind %d', [PByte(Data)[0], Selected,
          PByte(Data)[1], Long(Data, 4)^]);
        if (Selected <> $50) and (Selected <> $68) then
          Exit(-6);
        if Long(Data, 4)^ = 8 then
        begin
          Buffer := PPointer(PByte(Data) + 8)^;
          for J := 1 to Buffer[0] do
            if PByte(Data)[0] = 1 then
              Buffer[J] := Memory[PByte(Data)[1] + J - 1]
            else
              Memory[PByte(Data)[1] + J - 1] := Buffer[J];
        end;
      end;
    { SPI_IOC_WR_MODE, SPI_IOC_WR_BITS_PER_WORD, SPI_IOC_WR_MAX_SPEED_HZ }
    $40016B01:
      Note('spi mode %d', [PByte(Data)^]);
    $40016B03:
      Note('spi bits %d', [PByte(Data)^]);
    $40046B04:
      Note('spi speed %d', [PLongWord(Data)^]);
    { SPI_IOC_MESSAGE(1): the wire goes back, each bit turned around }
    $40206B00:
      begin
        Note('spi %d bytes at %d with %d bits', [Long(Data, 16)^,
          Long(Data, 20)^, PByte(Data)[26]]);
        for J := 0 to Integer(Long(Data, 16)^) - 1 do
          PByte(PtrUInt(Quad(Data, 8)^))[J] :=
            PByte(PtrUInt(Quad(Data, 0)^))[J] xor $FF;
      end;
  else
    { ENOTTY }
    Result := -25;
  end;
end;

function TFakeKernel.Wait(Fd: Integer; const Seconds: Double): Integer;
begin
  Result := Ord(Edges > 0);
end;

function TFakeKernel.Read(Fd: Integer; Data: Pointer; Count: Integer):
  Integer;
begin
  { a rising edge has the number 1, a falling one 2 }
  Quad(Data, 0)^ := 5000000000 + Edges;
  Long(Data, 8)^ := 1 + Edges mod 2;
  Long(Data, 12)^ := Pins[Fd];
  Long(Data, 20)^ := 7;
  Dec(Edges);
  Result := Count;
end;

var
  Fake: TFakeKernel;

{ what was asked since the last time }
function Log: string;
begin
  Result := Trim(Fake.Log);
  Fake.Log := '';
end;

procedure TestPins;
var
  Chip: TGpioChip;
  Line: TGpioLine;
  Info: TGpioLineInfo;
  Event: TGpioEvent;
begin
  Chip := TGpioChip.Create;
  TestKit.CheckStr('/dev/gpiochip2', Chip.Path, 'the chip of the header');
  TestKit.CheckStr('gpiochip2', Chip.Name, 'name');
  TestKit.CheckStr('pinctrl-rp1', Chip.ChipLabel, 'label');
  TestKit.CheckInt(54, Chip.LineCount, 'lines');
  TestKit.CheckInt(17, Chip.FindLine('GPIO17'), 'FindLine');
  TestKit.CheckInt(-1, Chip.FindLine('GPIO99'), 'no such line');
  Info := Chip.LineInfo(4);
  TestKit.CheckStr('GPIO4', Info.Name, 'name of a pin');
  TestKit.CheckStr('onewire', Info.Consumer, 'who uses it');
  TestKit.CheckBool(True, Info.InUse and Info.IsOutput and Info.ActiveLow,
    'flags');
  TestKit.CheckInt(Ord(gbPullDown), Ord(Info.Bias), 'bias');
  TestKit.CheckBool(False, Chip.LineInfo(5).InUse, 'free');

  Line := TGpioLine.CreateOutput(Chip, 17, True);
  Line.Value := False;
  Line.Free;
  TestKit.CheckStr('line 17 of 1 for LinuxGpio flags 8; attribute 2 is 1 ' +
    'for 1; pin 17 set 0 for 1; close 100;', Log, 'output');
  TGpioLine.CreateOutput(Chip, 3, False, gdOpenDrain, True, 'me').Free;
  TestKit.CheckStr('line 3 of 1 for me flags 4A; attribute 2 is 0 for 1; ' +
    'close 101;', Log, 'open drain, active low');
  Line := TGpioLine.CreateInput(Chip, 27, gbPullUp, geBoth, 2000);
  TestKit.CheckStr('line 27 of 1 for LinuxGpio flags 134; attribute 3 is ' +
    '2000 for 1;', Log, 'input');
  TestKit.CheckBool(False, Line.Value, 'low');
  Fake.Levels := QWord(1) shl 27;
  TestKit.CheckBool(True, Line.Value, 'high');
  Fake.Edges := 2;
  TestKit.CheckBool(True, Line.WaitForEdge(1, Event), 'an edge');
  TestKit.CheckBool(True, Event.Rising, 'up');
  TestKit.CheckInt64(5000000002, Event.Timestamp, 'when');
  TestKit.CheckInt(7, Event.Sequence, 'which');
  TestKit.CheckBool(True, Line.WaitForEdge(1, Event) and not Event.Rising,
    'down');
  TestKit.CheckBool(False, Line.WaitForEdge(1, Event), 'no more');
  Line.Free;
  Chip.Free;
  Chip := TGpioChip.Create('/dev/gpiochip0');
  TestKit.CheckInt(4, Chip.LineCount, 'another chip');
  Chip.Free;
  Log;
end;

procedure TestI2c;
var
  Bus: TI2cBus;
  I: Integer;
  Found: TI2cAddresses;
begin
  for I := 0 to 255 do
    Fake.Memory[I] := I;
  Fake.PlainI2c := True;
  Bus := TI2cBus.Create(1);
  TestKit.CheckStr('ABC', Bus.ReadRegister($50, $41, 3), 'ReadRegister');
  Bus.WriteRegister($50, $41, 'xy');
  TestKit.CheckStr('xyC', Bus.Transfer($50, #$41, 3), 'WriteRegister');
  Bus.Write($50, #$30);
  TestKit.CheckStr('01', Bus.Read($50, 2), 'Write and Read');
  TestKit.CheckStr('', Log, 'all by plain I2C');
  Bus.Free;

  { a controller that knows SMBus only }
  Fake.PlainI2c := False;
  Bus := TI2cBus.Create(1);
  TestKit.CheckInt(40, Length(Bus.ReadRegister($50, 0, 40)), 'long');
  TestKit.CheckStr('smbus 1 at 50 command 0 kind 8; smbus 1 at 50 command ' +
    '20 kind 8;', Log, 'in two parts');
  Bus.WriteRegister($50, $41, 'AB');
  TestKit.CheckStr('ABC', Bus.ReadRegister($50, $41, 3), 'both ways');
  Found := Bus.Scan;
  TestKit.CheckInt(2, Length(Found), 'Scan');
  TestKit.CheckInt($50, Found[0], 'first');
  TestKit.CheckInt($68, Found[1], 'second');
  TestKit.CheckBool(True, Pos('smbus 1 at 50 command 0 kind 1;', Fake.Log) > 0,
    'a memory is read');
  TestKit.CheckBool(True, Pos('smbus 0 at 68 command 0 kind 0;', Fake.Log) > 0,
    'others are only called');
  Bus.Free;
  Log;
end;

procedure TestSpi;
var
  Device: TSpiDevice;
begin
  Device := TSpiDevice.Create(0, 1, 1000000, 3);
  TestKit.CheckStr(#$FE#$7F#0, Device.Transfer(#1#$80#$FF), 'Transfer');
  TestKit.CheckStr('', Device.Transfer(''), 'nothing');
  Device.Free;
  TestKit.CheckStr('spi mode 3; spi bits 8; spi speed 1000000; spi 3 bytes ' +
    'at 1000000 with 8 bits; close 30;', Log, 'SPI');
end;

function FileLine(const Name: string): string;
var
  Text: TextFile;
begin
  AssignFile(Text, Name);
  Reset(Text);
  ReadLn(Text, Result);
  CloseFile(Text);
end;

procedure TestPwm;
var
  Root, Where, Name: string;
  Pwm: THardwarePwm;
  Text: TextFile;
begin
  Root := SysUtils.GetTempFileName(SysUtils.GetTempDir, 'pwm');
  SysUtils.DeleteFile(Root);
  Where := Root + '/pwmchip0/pwm1';
  SysUtils.ForceDirectories(Where);
  for Name in TStringArray.Create('period', 'duty_cycle', 'enable') do
  begin
    AssignFile(Text, Where + '/' + Name);
    Rewrite(Text);
    CloseFile(Text);
  end;
  Pwm := THardwarePwm.Create(0, 1, Root);
  Pwm.SetFrequency(1000, 0.25);
  TestKit.CheckStr('1000000', FileLine(Where + '/period'), 'period');
  TestKit.CheckInt64(250000, Pwm.Pulse, 'pulse');
  Pwm.Enabled := True;
  TestKit.CheckBool(True, Pwm.Enabled, 'enabled');
  Pwm.SetServo(90);
  TestKit.CheckStr('20000000', FileLine(Where + '/period'), '50 Hz');
  TestKit.CheckStr('1472000', FileLine(Where + '/duty_cycle'), 'the middle');
  Pwm.Free;
  TestKit.CheckStr('0', System.Copy(FileLine(Where + '/enable'), 1, 1),
    'off at the end');
  for Name in TStringArray.Create('period', 'duty_cycle', 'enable') do
    SysUtils.DeleteFile(Where + '/' + Name);
  SysUtils.RemoveDir(Where);
  SysUtils.RemoveDir(Root + '/pwmchip0');
  SysUtils.RemoveDir(Root);
end;

type
  TStep = (stBusy, stNoFile, stNoPin, stNoLine, stNoDevice, stAddress,
    stRegister, stCount, stSpiMode, stPwm);

function StepError(Step: TStep): string;
var
  Chip: TGpioChip;
  Bus: TI2cBus;
begin
  Fake.PlainI2c := True;
  Chip := TGpioChip.Create;
  Bus := TI2cBus.Create(1);
  Result := 'no error';
  try
    case Step of
      stBusy: TGpioLine.CreateInput(Chip, 4).Free;
      stNoFile: TI2cBus.Create(7).Free;
      stNoPin: Chip.LineInfo(54);
      stNoLine: TGpioLine.CreateInput(Chip, -1).Free;
      stNoDevice: Bus.Read($51, 1);
      stAddress: Bus.Read(128, 1);
      stRegister: Bus.ReadRegister($50, 256, 1);
      stCount: Bus.Read($50, 0);
      stSpiMode: TSpiDevice.Create(0, 1, 500000, 4).Free;
      stPwm: THardwarePwm.Create(0, 0, 'no-such-directory').Free;
    end;
  except
    on E: EPyOSError do
      Result := IntToStr(E.Errno) + ' ' + E.Filename;
    on E: Exception do
      Result := E.Message;
  end;
  Bus.Free;
  Chip.Free;
end;

procedure TestErrors;
const
  WANTED: array[TStep] of string = (
    '16 ''/dev/gpiochip2 pin 4''',
    '2 ''/dev/i2c-7''',
    'no pin 54, /dev/gpiochip2 has the pins 0 to 53',
    'no pin -1, /dev/gpiochip2 has the pins 0 to 53',
    '6 ''/dev/i2c-1 address 81''',
    'an I2C address must be 0 to 127',
    'a register must be 0 to 255',
    'Count must be 1 or more',
    'an SPI mode must be 0 to 3',
    '2 ''no-such-directory/pwmchip0''');
var
  Step: TStep;
begin
  for Step := Low(TStep) to High(TStep) do
    TestKit.CheckStr(WANTED[Step], StepError(Step), 'error');
end;

{ ---- With a real kernel ---- }

{ the simulated chip lets us pull at a pin from outside }
procedure Outside(High: Boolean);
const
  PULLS: array[Boolean] of string = ('pull-down', 'pull-up');
var
  Text: TextFile;
begin
  AssignFile(Text,
    '/sys/devices/platform/gpio-sim.0/gpiochip0/sim_gpio17/pull');
  Rewrite(Text);
  WriteLn(Text, PULLS[High]);
  CloseFile(Text);
end;

procedure TestLive;
var
  Chip: TGpioChip;
  Line, Other: TGpioLine;
  Event: TGpioEvent;
  Bus: TI2cBus;
  Found: TI2cAddresses;
  Errno: Integer;
begin
  Chip := TGpioChip.Create;
  TestKit.CheckStr('pinctrl-sim', Chip.ChipLabel, 'label');
  TestKit.CheckInt(28, Chip.LineCount, 'lines');
  TestKit.CheckInt(17, Chip.FindLine('GPIO17'), 'FindLine');
  Line := TGpioLine.CreateOutput(Chip, 4, True);
  TestKit.CheckBool(True, Line.Value, 'high at the start');
  Line.Value := False;
  TestKit.CheckBool(False, Line.Value, 'low');
  TestKit.CheckStr('LinuxGpio', Chip.LineInfo(4).Consumer, 'who uses it');
  TestKit.CheckBool(True, Chip.LineInfo(4).IsOutput, 'an output');
  Errno := 0;
  try
    Other := TGpioLine.CreateInput(Chip, 4);
    Other.Free;
  except
    on E: EPyOSError do
      Errno := E.Errno;
  end;
  TestKit.CheckInt(16, Errno, 'busy');
  Line.Free;
  TestKit.CheckBool(False, Chip.LineInfo(4).InUse, 'given back');
  Outside(False);
  Line := TGpioLine.CreateInput(Chip, 17, gbPullUp, geBoth);
  TestKit.CheckBool(True, Line.Value, 'pull-up');
  TestKit.CheckInt(Ord(gbPullUp), Ord(Chip.LineInfo(17).Bias), 'bias');
  while Line.WaitForEdge(0, Event) do ;
  Outside(False);
  TestKit.CheckBool(False, Line.Value, 'pulled down');
  Outside(True);
  TestKit.CheckBool(True, Line.WaitForEdge(1, Event) and not Event.Rising,
    'down');
  TestKit.CheckBool(True, Line.WaitForEdge(1, Event) and Event.Rising, 'up');
  TestKit.CheckBool(False, Line.WaitForEdge(0.1, Event), 'nothing more');
  Line.Free;
  { the other way round, and with a time for the edge to settle }
  Line := TGpioLine.CreateInput(Chip, 17, gbAsIs, geRising, 5000, True);
  TestKit.CheckBool(False, Line.Value, 'active low');
  Outside(False);
  TestKit.CheckBool(True, Line.WaitForEdge(1, Event) and Event.Rising,
    'after debounce');
  Line.Free;
  Chip.Free;

  Bus := TI2cBus.Create(0);
  Bus.WriteRegister($50, $10, 'hello');
  TestKit.CheckStr('hello', Bus.ReadRegister($50, $10, 5), 'I2C');
  Found := Bus.Scan;
  TestKit.CheckInt(1, Length(Found), 'Scan');
  TestKit.CheckInt($50, Found[0], 'its address');
  Bus.Free;
end;

begin
  if ParamStr(1) = 'live' then
  begin
    TestLive;
    Halt(TestKit.TestFinish);
  end;
  LinuxGpio.Kernel.Free;
  Fake := TFakeKernel.Create;
  LinuxGpio.Kernel := Fake;
  TestPins;
  TestI2c;
  TestSpi;
  TestPwm;
  TestErrors;
  Halt(TestKit.TestFinish);
end.
