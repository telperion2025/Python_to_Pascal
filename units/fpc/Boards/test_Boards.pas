program test_Boards;

{ Test of Boards. The .txt files are talks with simulated boards that run the
  real programs: uno.txt with StandardFirmata 2.5 in the AVR simulator,
  python.txt and microbit.txt with MicroPython 1.22.1 and made-up modules
  machine and microbit, and pi.txt with rgpiod 0.2.0 on Linux 6.8 with
  simulated pins. The units Firmata, MicroPython and PiRemote have more about
  them in their own tests, and src/boards/README.md tells how to build them.

  To record one of them once more:
    test_Boards record uno PORT        (also python and microbit)
    test_Boards record pi socket://HOST:8889
  To try TLinuxBoard on Linux with the kernel module gpio-sim:
    test_Boards live

  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyErrors, TestKit, SerialPort, SerialReplay, Firmata,
  MicroPython, PiRemote, LinuxGpio, Boards;

type
  TStep = (stNoMode, stWrongMode, stNoPin, stPwm, stServo, stNoDevice,
    stAddress);

{ the error of a call, as text }
function StepError(Board: TBoard; const Pin: string; Step: TStep): string;
begin
  Result := 'no error';
  try
    case Step of
      stNoMode: Board.DigitalRead(12);
      stWrongMode: Board.PwmWrite(Pin, 0);
      stNoPin: Board.SetMode('XYZ', pmOutput);
      stPwm:
        begin
          Board.SetMode(Pin, pmPwm);
          Board.PwmWrite(Pin, 2);
        end;
      stServo:
        begin
          Board.SetMode(Pin, pmServo);
          Board.ServoWrite(Pin, 181);
        end;
      stNoDevice: Board.I2cRead($51, 1);
      stAddress: Board.I2cRead(200, 1);
    end;
  except
    on E: Exception do
      Result := E.ClassName + ': ' + E.Message;
  end;
end;

{ ---- What every board has to do. One pin is wired to another one ---- }

procedure TalkPins(Board: TBoard; const Output, Input: string);
begin
  Board.SetMode(Output, pmOutput);
  Board.SetMode(Input, pmInput);
  Board.DigitalWrite(Output, True);
  TestKit.CheckBool(True, Board.DigitalRead(Output), 'the output itself');
  TestKit.CheckBool(True, Board.DigitalRead(Input), 'high');
  Board.DigitalWrite(Output, False);
  TestKit.CheckBool(False, Board.DigitalRead(Input), 'low');
  TestKit.CheckBool(True, Board.WaitForPin(Input, False, 2), 'WaitForPin');
end;

procedure TalkMemory(Board: TBoard);
begin
  Board.I2cWriteRegister($50, $20, 'xyz');
  TestKit.CheckStr('xyz', Board.I2cReadRegister($50, $20, 3), 'register');
  Board.I2cWrite($50, #$21);
  TestKit.CheckStr('yz', Board.I2cRead($50, 2), 'without a register');
end;

procedure TalkErrors(Board: TBoard; const Pin, NoPin: string);
begin
  TestKit.CheckStr('EBoardError: call SetMode for pin 12 first',
    StepError(Board, Pin, stNoMode), 'no mode');
  Board.SetMode(Pin, pmOutput);
  TestKit.CheckStr('EBoardError: PwmWrite does not work with pin ' + Pin +
    ' in pmOutput', StepError(Board, Pin, stWrongMode), 'another mode');
  TestKit.CheckStr(NoPin, StepError(Board, Pin, stNoPin), 'no such pin');
  TestKit.CheckStr('EPyValueError: a PWM value must be 0 to 1',
    StepError(Board, Pin, stPwm), 'PWM');
  TestKit.CheckStr('EPyValueError: a servo takes 0 to 180 degrees',
    StepError(Board, Pin, stServo), 'servo');
  TestKit.CheckStr('EPyValueError: an I2C address must be 0 to 127',
    StepError(Board, Pin, stAddress), 'address');
end;

{ ---- The boards ---- }

procedure TalkUno(Port: TSerialBase);
var
  Board: TFirmataBoard;
  Text: string;
begin
  Board := TFirmataBoard.CreateOn(TFirmata.CreateOn(Port));
  TestKit.CheckStr('StandardFirmata.ino', Board.Name, 'name');
  TalkPins(Board, 'D7', '8');
  Board.SetMode(7, pmInputPullUp);
  Board.SetMode('LED', pmOutput);
  Board.DigitalWrite(13, True);
  TestKit.CheckNear(0.5, Board.AnalogRead('A0'), 'A0', 0.002);
  { A1 }
  TestKit.CheckNear(0.2, Board.AnalogRead(15), 'pin 15', 0.002);
  Board.SetMode(9, pmPwm);
  Board.PwmWrite(9, 0.25);
  TestKit.CheckInt(64, Board.Device.PinState(9).State, 'PWM');
  Board.SetMode(9, pmServo);
  Board.ServoWrite(9, 90);
  TalkMemory(Board);
  TestKit.CheckStr('EBoardError: no I2C device answers at address $51',
    StepError(Board, '', stNoDevice), 'no device');
  TalkErrors(Board, '9', 'EBoardError: this board has no pin ''XYZ''');
  Text := '';
  try
    Board.SetMode(2, pmInputPullDown);
  except
    on E: EBoardError do
      Text := E.Message;
  end;
  TestKit.CheckStr('Firmata has no pull-down', Text, 'pull-down');
  Board.Free;
end;

procedure TalkPython(Port: TSerialBase);
var
  Board: TBoard;
  Found: TBoardAddresses;
begin
  Board := Boards.MicroPythonBoard(TMicroPython.CreateOn(Port));
  { of the computer that MicroPython runs on here }
  TestKit.CheckStr('linux', Board.Name, 'name');
  TalkPins(Board, '2', '3');
  Board.SetMode(4, pmInputPullUp);
  TestKit.CheckBool(True, Board.DigitalRead(4), 'pull-up');
  TestKit.CheckBool(False, Board.WaitForPin(4, False, 0.05), 'the time');
  { the pins of an STM32 have names }
  Board.SetMode('PA5', pmOutput);
  Board.DigitalWrite('PA5', True);
  TestKit.CheckBool(True, Board.DigitalRead('PA5'), 'a pin with a name');
  TestKit.CheckNear(32768 / 65535, Board.AnalogRead(26), 'AnalogRead', 1e-6);
  Board.SetMode(5, pmPwm);
  Board.PwmWrite(5, 0.5);
  TestKit.CheckInt64(32768, TMicroPythonBoard(Board).Python.EvalInt(
    '_p[5].duty_u16()'), 'PWM');
  Board.SetMode(5, pmServo);
  Board.ServoWrite(5, 90);
  { 1472 of 20000 microseconds }
  TestKit.CheckInt64(4823, TMicroPythonBoard(Board).Python.EvalInt(
    '_p[5].duty_u16()'), 'servo');
  TestKit.CheckInt64(50, TMicroPythonBoard(Board).Python.EvalInt(
    '_p[5].freq()'), 'its frequency');
  Found := Board.I2cScan;
  TestKit.CheckInt(1, Length(Found), 'I2cScan');
  TestKit.CheckInt($50, Found[0], 'its address');
  TalkMemory(Board);
  TMicroPythonBoard(Board).SetI2cPins('22', '21');
  TalkMemory(Board);
  TestKit.CheckStr('EBoardError: no I2C device answers at address $51',
    StepError(Board, '', stNoDevice), 'no device');
  { the made-up module takes any name for a pin }
  TalkErrors(Board, '6', 'no error');
  Board.Free;
end;

procedure TalkMicrobit(Port: TSerialBase);
var
  Board: TMicrobitBoard;
begin
  { it cannot say 'microbit' here }
  Board := TMicrobitBoard.CreateOn(TMicroPython.CreateOn(Port), 'microbit');
  Board.SetMode('P0', pmOutput);
  Board.DigitalWrite(0, True);
  TestKit.CheckBool(True, Board.DigitalRead('0'), 'high');
  Board.SetMode('p1', pmInputPullUp);
  TestKit.CheckBool(False, Board.DigitalRead('P1'), 'low');
  Board.SetMode('A', pmInput);
  TestKit.CheckBool(True, Board.DigitalRead('a'), 'a button that is up');
  TestKit.CheckNear(512 / 1023, Board.AnalogRead('P2'), 'AnalogRead', 1e-6);
  Board.SetMode('P8', pmPwm);
  Board.PwmWrite('P8', 1);
  Board.SetMode('P8', pmServo);
  Board.ServoWrite('P8', 0);
  TestKit.CheckInt64(28, Board.Python.EvalInt('microbit._l[8]'), 'servo');
  Board.Show('7');
  TestKit.CheckStr('7', Board.Python.EvalStr('microbit._l["show"]'), 'Show');
  Board.Show('');
  Board.Scroll('it''s on');
  TestKit.CheckInt(1, Length(Board.I2cScan), 'I2cScan');
  TalkMemory(Board);
  TalkErrors(Board, '8', 'EMicroPythonExecError: AttributeError: ''module'' ' +
    'object has no attribute ''pinXYZ''');
  Board.Free;
end;

procedure TalkPi(Port, Notes: TSerialBase);
var
  Board: TPiBoard;
  Found: TBoardAddresses;
begin
  Board := TPiBoard.CreateOn(TPiRemote.CreateOn(Port, Notes), '');
  TestKit.CheckBool(True, Board.Name <> '', 'name');
  Board.SetMode('GPIO4', pmOutput);
  Board.DigitalWrite(4, True);
  TestKit.CheckBool(True, Board.DigitalRead(4), 'high');
  Board.SetMode(17, pmInputPullUp);
  TestKit.CheckBool(True, Board.DigitalRead('BCM17'), 'pull-up');
  TestKit.CheckBool(True, Board.WaitForPin(17, True, 1), 'WaitForPin');
  Board.SetMode(5, pmPwm);
  Board.PwmWrite(5, 0.5);
  Board.SetMode(5, pmServo);
  Board.ServoWrite(5, 90);
  Board.I2cBus := 0;
  Found := Board.I2cScan;
  TestKit.CheckInt(1, Length(Found), 'I2cScan');
  TestKit.CheckInt($50, Found[0], 'its address');
  TestKit.CheckInt(40, Length(Board.I2cReadRegister($50, 0, 40)),
    'two blocks');
  TestKit.CheckStr('EBoardError: no I2C device answers at address $51',
    StepError(Board, '', stNoDevice), 'no device');
  TalkErrors(Board, '6', 'EBoardError: this board has no pin ''XYZ''');
  Board.Free;
end;

{ ---- Record and play ---- }

type
  TKind = (kUno, kPython, kMicrobit, kPi);

const
  FILES: array[TKind] of string = ('uno', 'python', 'microbit', 'pi');

type
  { writes its script when the board frees it }
  TKeeper = class(TSerialRecorder)
  public
    Name: string;
    destructor Destroy; override;
  end;

  { tells at its end whether all was used }
  TPlayer = class(TSerialReplay)
    destructor Destroy; override;
  end;

destructor TKeeper.Destroy;
var
  Text: TextFile;
begin
  if Name <> '' then
  begin
    AssignFile(Text, Name);
    Rewrite(Text);
    System.Write(Text, Script);
    CloseFile(Text);
  end;
  inherited Destroy;
end;

destructor TPlayer.Destroy;
begin
  TestKit.CheckBool(True, Done, 'nothing left');
  inherited Destroy;
end;

procedure Talk(Kind: TKind; Port, Notes: TSerialBase);
begin
  case Kind of
    kUno: TalkUno(Port);
    kPython: TalkPython(Port);
    kMicrobit: TalkMicrobit(Port);
    kPi: TalkPi(Port, Notes);
  end;
end;

procedure RecordTalk(const What, Where: string);
var
  Kind: TKind;
  Port: TKeeper;
  Notes: TSerialBase;
begin
  for Kind := Low(TKind) to High(TKind) do
    if FILES[Kind] = What then
    begin
      Port := TKeeper.CreateFor(SerialPort.SerialForUrl(Where, 57600));
      Port.Name := What + '.txt';
      Notes := nil;
      if Kind = kPi then
        Notes := SerialPort.SerialForUrl(Where);
      Talk(Kind, Port, Notes);
    end;
end;

procedure PlayTalk(Kind: TKind);
var
  Lines: TStringList;
  Notes: TSerialBase;
begin
  Lines := TStringList.Create;
  Lines.LoadFromFile(FILES[Kind] + '.txt');
  Notes := nil;
  if Kind = kPi then
    Notes := TSerialReplay.CreateScript(
      '> 6d64676c000000007500000000000000'#10 +
      '< 00000000000000000000000000000000');
  Talk(Kind, TPlayer.CreateScript(Lines.Text), Notes);
  Lines.Free;
end;

{ ---- The rest ---- }

function Usb(Vid, Pid: Word): TBoardInfo;
var
  Info: TSerialPortInfo;
begin
  Info := SerialPort.MakePortInfo('/dev/ttyACM0');
  Info.IsUsb := True;
  Info.Vid := Vid;
  Info.Pid := Pid;
  Info.Product := 'Gadget';
  SerialPort.ApplyUsbInfo(Info);
  Result := Boards.GuessBoard(Info);
end;

procedure TestGuess;
var
  Info: TBoardInfo;
begin
  Info := Usb($2341, $0043);
  TestKit.CheckStr('Arduino Uno', Info.Description, 'Uno');
  TestKit.CheckInt(Ord(bkArduino), Ord(Info.Kind), 'its kind');
  TestKit.CheckStr('/dev/ttyACM0', Info.Port.Device, 'its port');
  TestKit.CheckStr('Arduino', Usb($2341, $1234).Description,
    'another Arduino');
  TestKit.CheckInt(Ord(bkMicrobit), Ord(Usb($0D28, $0204).Kind),
    'micro:bit');
  TestKit.CheckInt(Ord(bkPico), Ord(Usb($2E8A, $0005).Kind), 'Pico');
  TestKit.CheckInt(Ord(bkEsp32), Ord(Usb($303A, $1001).Kind), 'ESP32');
  TestKit.CheckInt(Ord(bkStm32), Ord(Usb($0483, $374B).Kind), 'Nucleo');
  TestKit.CheckInt(Ord(bkSerialChip), Ord(Usb($10C4, $EA60).Kind),
    'a serial chip');
  Info := Usb($1111, $2222);
  TestKit.CheckInt(Ord(bkNone), Ord(Info.Kind), 'something else');
  TestKit.CheckStr('Gadget', Info.Description, 'what it says');
  TestKit.CheckInt(Ord(bkNone), Ord(Boards.GuessBoard(
    SerialPort.MakePortInfo('/dev/ttyS0')).Kind), 'not USB');
end;

procedure TestLive;
var
  Board: TBoard;
  Text: string;
begin
  Board := TLinuxBoard.Create(0);
  TestKit.CheckStr('pinctrl-sim', Board.Name, 'name');
  Board.SetMode('GPIO4', pmOutput);
  Board.DigitalWrite(4, True);
  TestKit.CheckBool(True, Board.DigitalRead(4), 'high');
  Board.SetMode(4, pmInputPullDown);
  TestKit.CheckBool(False, Board.DigitalRead(4), 'pull-down');
  Board.SetMode(17, pmInputPullUp);
  TestKit.CheckBool(True, Board.WaitForPin(17, True, 1), 'pull-up');
  TestKit.CheckInt(1, Length(Board.I2cScan), 'I2cScan');
  TestKit.CheckInt(3, Length(Board.I2cReadRegister($50, 0, 3)), 'I2C');
  Text := '';
  try
    Board.SetMode(5, pmPwm);
  except
    on E: EBoardError do
      Text := E.Message;
  end;
  TestKit.CheckStr('pmPwm needs rgpiod or hardware: see TPiBoard and ' +
    'THardwarePwm', Text, 'PWM');
  Board.Free;
end;

var
  Kind: TKind;
  Text: string;
begin
  if ParamStr(1) = 'record' then
  begin
    RecordTalk(ParamStr(2), ParamStr(3));
    Halt(TestKit.TestFinish);
  end;
  if ParamStr(1) = 'live' then
  begin
    TestLive;
    Halt(TestKit.TestFinish);
  end;
  TestGuess;
  for Kind := Low(TKind) to High(TKind) do
    PlayTalk(Kind);
  Text := '';
  try
    Boards.OpenBoard('no-such-port').Free;
  except
    on E: ESerialError do
      Text := 'a serial error';
  end;
  TestKit.CheckStr('a serial error', Text, 'no such port');
  Halt(TestKit.TestFinish);
end.
