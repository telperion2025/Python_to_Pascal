program test_PiRemote;

{ Test of PiRemote. commands.txt and notes.txt are the two connections to a
  real rgpiod 0.2.0, running on Linux 6.8 in a virtual machine. Its pins are
  those of the kernel module gpio-sim, with 28 lines in a chip called
  pinctrl-sim, and at address $50 of its I2C bus is the module i2c-stub.
  TalkPi plays them again, and every byte that is written must be the same as
  then.

  To record them once more:  test_PiRemote record HOST PORT, where a shell
  that can change the simulated pins listens at port 2222 of HOST.

  SPI and the login are talks made by hand. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, TestKit, SerialPort, SerialReplay, PiRemote;

var
  { the shell, while recording }
  Shell: TSerialBase = nil;

{ what happens at the pin, as seen from outside }
procedure Outside(Gpio: Integer; High: Boolean);
const
  PULLS: array[Boolean] of string = ('pull-down', 'pull-up');
begin
  if Shell = nil then
    Exit;
  Shell.Write(Format('echo %s > /sys/devices/platform/gpio-sim.0/gpiochip0/' +
    'sim_gpio%d/pull'#10, [PULLS[High], Gpio]));
  Sleep(300);
end;

type
  TStep = (stNumber, stNoDevice, stBadHandle,
    stFrequency, stDuty, stChip);

function StepError(Pi: TPiRemote; Step: TStep): string;
begin
  Result := 'no error';
  try
    case Step of
      stNumber: Pi.ClaimInput(99);
      stNoDevice: Pi.I2cReadByteData(Pi.I2cOpen(0, $51), 0);
      stBadHandle: Pi.I2cClose(9999);
      stFrequency: Pi.Pwm(4, 10001, 50);
      stDuty: Pi.Pwm(4, 100, 101);
      stChip:
        begin
          Pi.ChipNumber := 7;
          Pi.GpioRead(4);
        end;
    end;
  except
    on E: EPiRemoteError do
      Result := IntToStr(E.Code) + ': ' + E.Message;
  end;
end;

procedure TalkPi(Commands, Notes: TSerialBase);
const
  WANTED: array[TStep] of string = (
    '-7: GPIO operation not permitted',
    '-42: i2c read failed',
    '-5: unknown handle',
    '-102: bad PWM frequency',
    '-103: bad PWM dutycycle',
    '-78: can not open gpiochip');
var
  Pi: TPiRemote;
  Info: TPiChipInfo;
  Alert: TPiAlert;
  First: QWord;
  Device: Integer;
  Step: TStep;
begin
  Pi := TPiRemote.CreateOn(Commands, Notes);
  TestKit.CheckInt(0, Pi.ChipNumber, 'the chip of the header');
  Info := Pi.ChipInfo;
  TestKit.CheckInt(28, Info.Lines, 'lines');
  TestKit.CheckStr('gpiochip0', Info.Name, 'name');
  TestKit.CheckStr('pinctrl-sim', Info.ChipLabel, 'label');
  TestKit.CheckStr('GPIO17', Pi.LineInfo(17).Name, 'name of a pin');
  TestKit.CheckStr('', Pi.LineInfo(17).User, 'nobody uses it');

  { an output keeps what is written }
  Pi.ClaimOutput(4, True);
  TestKit.CheckBool(True, Pi.GpioRead(4), 'high at the start');
  Pi.GpioWrite(4, False);
  TestKit.CheckBool(False, Pi.GpioRead(4), 'low');
  TestKit.CheckBool(True, Pi.GetMode(4) and PiRemote.MODE_OWN_OUTPUT <> 0,
    'mode');

  { an input: only the pull-up, then a signal from outside }
  Pi.ClaimInput(17, PiRemote.SET_PULL_UP);
  TestKit.CheckBool(True, Pi.GpioRead(17), 'pull-up');
  Outside(17, False);
  TestKit.CheckBool(False, Pi.GpioRead(17), 'a signal');
  Pi.FreeGpio(17);

  { alerts }
  Pi.ClaimAlert(17);
  { played again, all alerts are there at once }
  if Shell <> nil then
    TestKit.CheckBool(False, Pi.ReadAlert(0, Alert), 'no alert yet');
  Outside(17, True);
  Outside(17, False);
  TestKit.CheckBool(True, Pi.ReadAlert(2, Alert), 'an alert');
  TestKit.CheckInt(17, Alert.Gpio, 'its pin');
  TestKit.CheckInt(0, Alert.Chip, 'its chip');
  TestKit.CheckInt(1, Alert.Level, 'up');
  First := Alert.Tick;
  TestKit.CheckBool(True, Pi.ReadAlert(2, Alert), 'another alert');
  TestKit.CheckInt(0, Alert.Level, 'down');
  TestKit.CheckBool(True, (Alert.Tick > First) and
    (Alert.Tick - First < 2000000000), 'its time');
  Pi.SetWatchdog(17, 50000);
  TestKit.CheckBool(True, Pi.ReadAlert(2, Alert), 'then nothing');
  TestKit.CheckInt(PiRemote.WATCHDOG_LEVEL, Alert.Level, 'the watchdog');
  Pi.SetDebounce(17, 1000);

  { pulses }
  Pi.Pwm(4, 100, 25);
  TestKit.CheckBool(True, Pi.PwmBusy(4), 'pulses');
  Pi.Pwm(4, 0, 0);
  Pi.ClaimOutput(5);
  Pi.Servo(5, 1500);
  Pi.Servo(5, 0);
  Pi.FreeGpio(5);

  { I2C }
  Device := Pi.I2cOpen(0, $50);
  Pi.I2cWriteBlockData(Device, $10, 'abc');
  TestKit.CheckStr('abc', Pi.I2cReadBlockData(Device, $10, 3), 'block');
  Pi.I2cWriteByteData(Device, $20, 200);
  TestKit.CheckInt(200, Pi.I2cReadByteData(Device, $20), 'byte');
  Pi.I2cWriteWordData(Device, $30, $1234);
  TestKit.CheckInt($1234, Pi.I2cReadWordData(Device, $30), 'word');
  Pi.I2cWriteByte(Device, $10);
  TestKit.CheckInt(Ord('a'), Pi.I2cReadByte(Device), 'the next byte');
  Pi.I2cWriteQuick(Device, False);
  Pi.I2cClose(Device);

  TestKit.CheckBool(True, Pi.SbcName <> '', 'SbcName');
  for Step := Low(TStep) to High(TStep) do
    TestKit.CheckStr(WANTED[Step], StepError(Pi, Step), 'error');
  Pi.Free;
end;

procedure SaveScript(const Name, Script: string);
var
  Text: TextFile;
begin
  AssignFile(Text, Name);
  Rewrite(Text);
  WriteLn(Text, '# rgpiod 0.2.0.0 on Linux 6.8 with gpio-sim and i2c-stub');
  Write(Text, Script);
  CloseFile(Text);
end;

type
  { keeps the script when TPiRemote frees the port }
  TKeeper = class(TSerialRecorder)
  public
    Name: string;
    destructor Destroy; override;
  end;

destructor TKeeper.Destroy;
begin
  SaveScript(Name, Script);
  inherited Destroy;
end;

procedure RecordPi(const Host, Port: string);
var
  Commands, Notes: TKeeper;
begin
  Shell := SerialPort.SerialForUrl('socket://' + Host + ':2222');
  Outside(17, False);
  Commands := TKeeper.CreateFor(
    SerialPort.SerialForUrl('socket://' + Host + ':' + Port));
  Commands.Name := 'commands.txt';
  Notes := TKeeper.CreateFor(
    SerialPort.SerialForUrl('socket://' + Host + ':' + Port));
  Notes.Name := 'notes.txt';
  TalkPi(Commands, Notes);
  Shell.Free;
end;

type
  { tells at its end whether all was used }
  TPlayer = class(TSerialReplay)
    destructor Destroy; override;
  end;

destructor TPlayer.Destroy;
begin
  TestKit.CheckBool(True, Done, 'nothing left');
  inherited Destroy;
end;

function FileText(const Name: string): string;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  Lines.LoadFromFile(Name);
  Result := Lines.Text;
  Lines.Free;
end;

{ ---- Talks made by hand ---- }

{ a command with numbers of four bytes, and its answer }
function Talk(Command: Integer; const Words: array of LongWord;
  const Tail: RawByteString; Status: LongInt; const Reply: RawByteString):
  string;

  function Hex(Value: LongWord; Size: Integer): string;
  begin
    Result := '';
    while Size > 0 do
    begin
      Result := Result + IntToHex(Value and $FF, 2);
      Value := Value shr 8;
      Dec(Size);
    end;
  end;

var
  W: LongWord;
begin
  { the magic number is 'mdgl' }
  Result := '> 6d64676c' + Hex(4 * Length(Words) + Length(Tail), 4) +
    Hex(Command, 2) + '0000' + Hex(Length(Words), 2) + '0000';
  for W in Words do
    Result := Result + Hex(W, 4);
  Result := Result + SerialReplay.BytesToHex(Tail) + #10'< ' +
    Hex(LongWord(Status), 4) + '000000000000000000000000' +
    SerialReplay.BytesToHex(Reply) + #10;
end;

procedure TestByHand;
var
  Pi: TPiRemote;
  Text: string;
begin
  Pi := TPiRemote.CreateOn(TPlayer.CreateScript(
    Talk(100, [0, 1, 500000, 3], '', 4, '') +
    Talk(104, [4], #1#128#0, 3, #0#2#255) +
    Talk(103, [4], 'xy', 2, '') +
    Talk(102, [4, 2], '', 2, 'ab') +
    Talk(101, [4], '', 0, '') +
    Talk(90, [9600, 0], '/dev/serial0', 1, '') +
    Talk(95, [1], 'hello', 0, '') +
    Talk(96, [1], '', 2, '') +
    Talk(94, [1, 100], '', 2, 'ok') +
    Talk(94, [1, 1000], '', 0, '') +
    Talk(91, [1], '', 0, '') +
    Talk(42, [7, 2], '', -42, '') +
    Talk(43, [7], #1#2, -200, '') +
    Talk(71, [3], '', 0, '') +
    Talk(121, [], '', 0, '')),
    TPlayer.CreateScript(Talk(117, [], '', 3, '')));
  TestKit.CheckInt(4, Pi.SpiOpen(0, 1, 500000, 3), 'SpiOpen');
  TestKit.CheckStr(#0#2#255, Pi.SpiXfer(4, #1#128#0), 'SpiXfer');
  Pi.SpiWrite(4, 'xy');
  TestKit.CheckStr('ab', Pi.SpiRead(4, 2), 'SpiRead');
  Pi.SpiClose(4);
  TestKit.CheckInt(1, Pi.SerialOpen('/dev/serial0', 9600), 'SerialOpen');
  Pi.SerialWrite(1, 'hello');
  TestKit.CheckInt(2, Pi.SerialDataAvailable(1), 'SerialDataAvailable');
  TestKit.CheckStr('ok', Pi.SerialRead(1, 100), 'SerialRead');
  TestKit.CheckStr('', Pi.SerialRead(1), 'nothing there');
  Pi.SerialClose(1);
  Text := '';
  try
    Pi.I2cReadDevice(7, 2);
  except
    on E: EPiRemoteError do
      Text := E.Message;
  end;
  TestKit.CheckStr('i2c read failed', Text, 'a failure');
  try
    Pi.I2cWriteDevice(7, #1#2);
  except
    on E: EPiRemoteError do
      Text := E.Message;
  end;
  TestKit.CheckStr('unknown error', Text, 'a number without a text');
  Pi.Free;

  { something else listens there }
  Text := '';
  try
    TPiRemote.CreateOn(TSerialReplay.CreateScript(''),
      TSerialReplay.CreateScript('> ' +
        '6d64676c000000007500000000000000'#10'< 485454502f312e31')).Free;
  except
    on E: EPiRemoteError do
      Text := E.Message;
  end;
  TestKit.CheckStr('no answer from rgpiod at replay', Text, 'too short');
end;

begin
  if ParamStr(1) = 'record' then
  begin
    RecordPi(ParamStr(2), ParamStr(3));
    Halt(TestKit.TestFinish);
  end;
  TestKit.CheckStr('GPIO busy', PiRemote.ErrorText(PiRemote.GPIO_BUSY),
    'ErrorText');
  TestKit.CheckStr('can not set a group to alert', PiRemote.ErrorText(-105),
    'the last one');
  TalkPi(TPlayer.CreateScript(FileText('commands.txt')),
    TPlayer.CreateScript(FileText('notes.txt')));
  TestByHand;
  Halt(TestKit.TestFinish);
end.
