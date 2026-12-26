program test_Firmata;

{ Test of Firmata. uno.txt is a talk with the real StandardFirmata 2.5 for
  the Arduino Uno, running in the AVR simulator simavr. There pin 7 is wired
  to pin 8, A0 has 2.5 V and A1 has 1 V, and an EEPROM with the bytes 0, 1,
  2 ... is at address $50 of the I2C bus. TalkUno plays it again, and every
  byte that is written must be the same as then.

  To record it once more, with such a board:  test_Firmata record PORT

  The rest are small talks made by hand from the description of the
  protocol. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, TestKit, SerialPort, SerialReplay, Firmata;

type
  { notes what the events tell }
  TNotes = class
    Text: string;
    procedure Digital(Sender: TObject; Pin: Integer; Value: Boolean);
    procedure Analog(Sender: TObject; Channel, Raw: Integer);
    procedure Words(Sender: TObject; const What: string);
    procedure Sysex(Sender: TObject; Command: Byte;
      const Data: RawByteString);
  end;

procedure TNotes.Digital(Sender: TObject; Pin: Integer; Value: Boolean);
begin
  Text := Text + Format('D%d=%d ', [Pin, Ord(Value)]);
end;

procedure TNotes.Analog(Sender: TObject; Channel, Raw: Integer);
begin
  Text := Text + Format('A%d=%d ', [Channel, Raw]);
end;

procedure TNotes.Words(Sender: TObject; const What: string);
begin
  Text := Text + 'T=' + What + ' ';
end;

procedure TNotes.Sysex(Sender: TObject; Command: Byte;
  const Data: RawByteString);
begin
  Text := Text + Format('S%x=%s ', [Command, SerialReplay.BytesToHex(Data)]);
end;

{ ---- The Uno ---- }

procedure TalkUno(Port: TSerialBase);
var
  Board: TFirmata;
  State: TFirmataPinState;
begin
  Board := TFirmata.CreateOn(Port, False);
  TestKit.CheckStr('StandardFirmata.ino', Board.FirmwareName, 'name');
  TestKit.CheckInt(2, Board.FirmwareMajor, 'major version');
  TestKit.CheckInt(20, Board.PinCount, 'number of pins');
  TestKit.CheckInt(0, Length(Board.Pins[0].Modes), 'the serial line');
  TestKit.CheckInt(0, Board.Pins[14].Channel, 'pin 14 is A0');
  TestKit.CheckInt(Firmata.NONE, Board.Pins[13].Channel, 'pin 13');
  TestKit.CheckInt(19, Board.PinOfChannel(5), 'A5');
  TestKit.CheckInt(10, Board.Resolution(14, Firmata.MODE_ANALOG), 'bits');
  TestKit.CheckBool(True, Board.Supports(3, Firmata.MODE_PWM), 'PWM on 3');
  TestKit.CheckBool(False, Board.Supports(2, Firmata.MODE_PWM),
    'no PWM on 2');

  { the wire from 7 to 8 }
  Board.SetPinMode(7, Firmata.MODE_OUTPUT);
  Board.SetPinMode(8, Firmata.MODE_INPUT);
  Board.DigitalWrite(7, True);
  TestKit.CheckBool(True, Board.DigitalRead(8), 'high');
  TestKit.CheckBool(True, Board.DigitalRead(7), 'the output itself');
  Board.DigitalWrite(7, False);
  TestKit.CheckBool(False, Board.DigitalRead(8), 'low');
  Board.DigitalWrite(7, True);
  TestKit.CheckBool(True, Board.WaitForPin(8, True, 2), 'WaitForPin');

  TestKit.CheckNear(0.5, Board.AnalogRead(0), 'A0', 0.002);
  TestKit.CheckNear(0.2, Board.AnalogRead(1), 'A1', 0.002);
  Board.ReportAnalog(0, False);
  Board.ReportAnalog(1, False);

  Board.SetPinMode(5, Firmata.MODE_PWM);
  Board.PwmWrite(5, 0.5);
  State := Board.PinState(5);
  TestKit.CheckInt(Firmata.MODE_PWM, State.Mode, 'mode of pin 5');
  TestKit.CheckInt(128, State.State, 'value of pin 5');
  Board.ServoConfig(9, 1000, 2000);
  Board.ServoWrite(9, 90);
  State := Board.PinState(9);
  TestKit.CheckInt(Firmata.MODE_SERVO, State.Mode, 'mode of pin 9');
  TestKit.CheckInt(90, State.State, 'value of pin 9');

  TestKit.CheckStr('101112',
    SerialReplay.BytesToHex(Board.I2cReadRegister($50, $10, 3)), 'EEPROM');
  Board.I2cWrite($50, #$20#$AB#$CD);
  TestKit.CheckStr('abcd22',
    SerialReplay.BytesToHex(Board.I2cReadRegister($50, $20, 3)),
    'what was written');
  Board.I2cWrite($50, #$40);
  TestKit.CheckStr('4041',
    SerialReplay.BytesToHex(Board.I2cRead($50, 2)), 'without a register');
  TestKit.CheckStr('', Board.I2cRead($51, 1), 'no device');
  TestKit.CheckStr('I2C: Too few bytes received', Board.LastText,
    'it says so');
  Board.SetSamplingInterval(100);
  Board.Reset;
  TestKit.CheckInt(Firmata.MODE_UNKNOWN, Board.PinMode[7], 'after Reset');
  Board.Free;
end;

procedure RecordUno(const PortName: string);
var
  Port: TSerialRecorder;
  Text: TextFile;
  Line, Bytes: string;
  Mark: Char;
begin
  Port := TSerialRecorder.CreateFor(TSerialPort.Create(PortName, 57600));
  { a real board starts anew now }
  Sleep(3000);
  Port.ResetInputBuffer;
  TalkUno(Port);
  AssignFile(Text, 'uno.txt');
  Rewrite(Text);
  WriteLn(Text, '# StandardFirmata 2.5 on a simulated Arduino Uno');
  { lines of the same kind in a row become one }
  Bytes := '';
  Mark := ' ';
  for Line in Port.Script.Split([#10]) do
    if (Line = '') or (Line[1] <> Mark) then
    begin
      if Bytes <> '' then
        WriteLn(Text, Mark, Bytes);
      Mark := (Line + ' ')[1];
      Bytes := System.Copy(Line, 2, MaxInt);
    end
    else
      Bytes := Bytes + System.Copy(Line, 2, MaxInt);
  CloseFile(Text);
  Port.Free;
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

procedure ReplayUno;
var
  Port: TSerialReplay;
begin
  Port := TSerialReplay.CreateScript(FileText('uno.txt'));
  TalkUno(Port);
  TestKit.CheckBool(True, Port.Done, 'nothing left');
  Port.Free;
end;

{ ---- Talks made by hand ---- }

const
  { a board with 18 pins: 0 can be nothing, 1 has a pull-up mode, 2 has not,
    16 has PWM with 16 bits, a servo, and 17 is an analog input with 12
    bits }
  SMALL =
    '> f079f7'#10 +
    '< f079020541000001f7'#10 +
    '> f06bf7'#10 +
    '< f06c 7f 000101010b017f 000101017f 7f7f7f7f7f7f7f7f7f7f7f7f7f' +
      ' 0310040e7f 020c7f f7'#10 +
    '> f069f7'#10 +
    '< f06a 7f7f7f7f7f7f7f7f7f7f7f7f7f7f7f7f7f 03 f7'#10;

var
  Port: TSerialReplay;
  Board: TFirmata;
  Notes: TNotes;

procedure Open(const Script: string);
begin
  Port := TSerialReplay.CreateScript(SMALL + Script);
  Board := TFirmata.CreateOn(Port, True, 0.5);
  Board.ReplyTimeout := 0.05;
  Notes := TNotes.Create;
  Board.OnDigital := @Notes.Digital;
  Board.OnAnalog := @Notes.Analog;
  Board.OnText := @Notes.Words;
  Board.OnSysex := @Notes.Sysex;
end;

procedure Close(const What: string);
begin
  TestKit.CheckBool(True, Port.Done, What + ': nothing left');
  Board.Free;
  Notes.Free;
end;

procedure TestModes;
begin
  Open('> f40101'#10'> 910000'#10);
  TestKit.CheckStr('A'#128, Board.FirmwareName, 'a name with bit 7');
  TestKit.CheckInt(18, Board.PinCount, 'pins');
  TestKit.CheckInt(16, Board.Resolution(16, Firmata.MODE_PWM), 'PWM bits');
  Board.PinMode[1] := Firmata.MODE_OUTPUT;
  { a port of pins that nobody has changed }
  Board.DigitalWrite(9, False);
  Close('output');

  { the new way and the old way to a pull-up }
  Open('> f4010b'#10'> f40200'#10'> 900400'#10'> d001'#10'< 900600'#10);
  Board.SetPinMode(1, Firmata.MODE_PULLUP);
  Board.SetPinMode(2, Firmata.MODE_PULLUP);
  TestKit.CheckInt(Firmata.MODE_PULLUP, Board.PinMode[2], 'old pull-up');
  TestKit.CheckBool(True, Board.DigitalRead(2), 'and what it gives');
  Close('pull-up');
end;

procedure TestHighPins;
begin
  { value ff80, then 90 degrees, the long form for a pin above 15 }
  Open('> f41003'#10'> f06f10007f03f7'#10 +
    '> f0701020046012f7'#10'> f41004'#10'> f06f105a00f7'#10 +
    '> f41102'#10'> c301'#10'< e37f1f'#10);
  Board.SetPinMode(16, Firmata.MODE_PWM);
  Board.PwmWrite(16, $FF80 / $FFFF);
  Board.ServoConfig(16);
  Board.ServoWrite(16, 90);
  TestKit.CheckNear(1, Board.AnalogRead(3), '12 bits', 0);
  Close('high pins');
end;

procedure TestEvents;
begin
  { a stray byte, a message that is cut off by another one, an unknown one,
    a change of two pins, a text, and a message in two halves }
  Open('> ff'#10'< 05 9101 910300 f071 910000 c100 e30102 f9 f9 0206 ' +
    'f07148006900f7 f001 02'#10'> f00203f7'#10'< 03f7 f0f7'#10);
  Board.Reset;
  TestKit.CheckBool(True, Board.Update, 'something came');
  TestKit.CheckStr('D8=1 D9=1 D8=0 D9=0 A3=257 T=Hi S71=48006900 ',
    Notes.Text, 'events');
  TestKit.CheckInt(2, Board.ProtocolMajor, 'major');
  TestKit.CheckInt(6, Board.ProtocolMinor, 'minor');
  Notes.Text := '';
  Board.SendSysex(2, #3);
  TestKit.CheckBool(True, Board.Update, 'the other half');
  TestKit.CheckStr('S1=0203 ', Notes.Text, 'a message in two halves');
  TestKit.CheckBool(False, Board.Update, 'nothing more');
  Close('events');
end;

procedure TestWait;
begin
  Open('> f40100'#10'> d001'#10'< 900000'#10);
  Board.SetPinMode(1, Firmata.MODE_INPUT);
  TestKit.CheckBool(False, Board.WaitForPin(1, True, 0.02), 'no change');
  Close('wait');
end;

procedure TestI2c;
begin
  { another register and another device answer first }
  Open('> f0780a00f7'#10'> f076680875000600f7'#10 +
    '< f0776800010001 00f7 f0776900750002 00f7 f077680075007f013400f7'#10);
  Board.I2cConfig(10);
  TestKit.CheckStr(#255#52, Board.I2cReadRegister($68, $75, 6), 'its answer');
  Close('I2C');
end;

type
  TStep = (stSilent, stNoPin, stNoMode, stNoInput, stNoChannel, stNoPwm,
    stBadPwm, stBadServo, stBadAddress, stBadSysex, stNoReply, stNoState);

function StepError(Step: TStep): string;
begin
  Result := 'no error';
  try
    case Step of
      stSilent: TFirmata.CreateOn(TSerialReplay.CreateScript('> f079f7'),
        True, 0.1).Free;
      stNoPin: Board.SetPinMode(18, 0);
      stNoMode: Board.SetPinMode(1, Firmata.MODE_PWM);
      stNoInput: Board.DigitalRead(1);
      stNoChannel: Board.AnalogRead(0);
      stNoPwm: Board.PwmWrite(16, 0);
      stBadPwm:
        begin
          Board.SetPinMode(16, Firmata.MODE_PWM);
          Board.PwmWrite(16, 1.01);
        end;
      stBadServo: Board.ServoConfig(16, 2000, 1000);
      stBadAddress: Board.I2cWrite(128, 'x');
      stBadSysex: Board.SendSysex(1, #128);
      stNoReply:
        begin
          Board.SetPinMode(1, Firmata.MODE_INPUT);
          Board.DigitalRead(1);
        end;
      stNoState: Board.PinState(1);
    end;
  except
    on E: Exception do
      Result := E.ClassName + ': ' + E.Message;
  end;
end;

procedure TestErrors;
const
  WANTED: array[TStep] of string = (
    'EFirmataTimeout: no answer from replay: is StandardFirmata on the ' +
      'board, and is the speed right?',
    'EPyIndexError: no pin 18, the board has the pins 0 to 17',
    'EFirmataError: pin 1 cannot be used in mode 3',
    'EFirmataError: pin 1 is not an input',
    'EPyIndexError: no analog input 0',
    'EFirmataError: pin 16 is not in MODE_PWM',
    'EPyValueError: a PWM value must be 0 to 1',
    'EPyValueError: the pulses must be 0 to 16383, the shorter one first',
    'EPyValueError: an I2C address must be 0 to 127',
    'EPyValueError: Sysex data must be bytes below 128',
    'EFirmataTimeout: no answer about pin 1',
    'EFirmataTimeout: no answer about the state of pin 1');
var
  Step: TStep;
begin
  Open('> f41003'#10'> f40100'#10'> d001'#10'> f06d01f7'#10);
  for Step := Low(TStep) to High(TStep) do
    TestKit.CheckStr(WANTED[Step], StepError(Step), 'error');
  Close('errors');
end;

begin
  if ParamStr(1) = 'record' then
  begin
    RecordUno(ParamStr(2));
    Halt(TestKit.TestFinish);
  end;
  TestKit.CheckStr('01004801', SerialReplay.BytesToHex(
    Firmata.ToPairs(#1#$C8)), 'ToPairs');
  TestKit.CheckStr(#1#$C8, Firmata.FromPairs(#1#0#$48#1#5), 'FromPairs');
  ReplayUno;
  TestModes;
  TestHighPins;
  TestEvents;
  TestWait;
  TestI2c;
  TestErrors;
  Halt(TestKit.TestFinish);
end.
