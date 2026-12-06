unit mac_machinex;

{ mac_machinex - Macintosh Pascal dialect MicroPython-machine subset (M9).

  Down-port subset of units/fpc/MachineX/MachineX.pas (own
  infrastructure, MicroPython machine shape): simulated pin bank
  (input/output/open-drain modes, pulls, external drive), PWM
  frequency/duty state, ADC millivolt simulation (3300 mV
  reference), and a virtual microsecond clock. Real hardware
  backends remain the documented per-target seam.

  Errors set mac_MachLastError via mac_LastError codes:
    1 = pin out of range, 2 = wrong pin mode, 3 = invalid value

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

const
  mac_MaxPins = 64;
  mac_ModeInput = 0;
  mac_ModeOutput = 1;
  mac_ModeOpenDrain = 2;
  mac_PullNone = 0;
  mac_PullUp = 1;
  mac_PullDown = 2;
  mac_MEerrNone = 0;
  mac_MEerrRange = 1;
  mac_MEerrMode = 2;
  mac_MEerrValue = 3;

type
  mac_Pin = record
    Mode: Integer;
    Pull: Integer;
    Value: Integer;
    PwmFreqHz: LongInt;
    PwmDutyU16: LongInt;
    AnalogMv: LongInt;
  end;

  mac_Machine = record
    BoardName: string[63];
    Pins: array[0..mac_MaxPins - 1] of mac_Pin;
    PinCount: Integer;
    VirtualUs: Int64;
  end;

var
  mac_LastError: Integer;

function mac_MachineInit(var M: mac_Machine; Count: Integer;
  BoardName: string): Boolean;
procedure mac_MachineReset(var M: mac_Machine);
function mac_MachinePinCount(var M: mac_Machine): Integer;
function mac_MachineTicksMs(var M: mac_Machine): Int64;
function mac_MachineTicksUs(var M: mac_Machine): Int64;
function mac_MachineSleepMs(var M: mac_Machine; Ms: Int64): Boolean;
function mac_MachineSleepUs(var M: mac_Machine; Us: Int64): Boolean;
function mac_PinInit(var M: mac_Machine; Number: Integer;
  Mode: Integer; Pull: Integer; Initial: Integer): Boolean;
function mac_PinWrite(var M: mac_Machine; Number: Integer;
  V: Integer): Boolean;
function mac_PinRead(var M: mac_Machine; Number: Integer;
  var V: Integer): Boolean;
function mac_PinToggle(var M: mac_Machine;
  Number: Integer): Boolean;
function mac_DriveInput(var M: mac_Machine; Number: Integer;
  Level: Integer): Boolean;
function mac_PinModeOf(var M: mac_Machine; Number: Integer;
  var Mode: Integer): Boolean;
function mac_PWMSet(var M: mac_Machine; Number: Integer;
  FreqHz: LongInt; DutyU16: LongInt): Boolean;
function mac_PWMFreq(var M: mac_Machine; Number: Integer;
  var V: LongInt): Boolean;
function mac_PWMDutyU16(var M: mac_Machine; Number: Integer;
  var V: LongInt): Boolean;
function mac_PWMDutyPercent(var M: mac_Machine;
  Number: Integer): Integer;
function mac_DriveAnalog(var M: mac_Machine; Number: Integer;
  MilliVolts: LongInt): Boolean;
function mac_AdcReadMv(var M: mac_Machine; Number: Integer;
  var V: LongInt): Boolean;
function mac_AdcReadU16(var M: mac_Machine; Number: Integer;
  var V: LongInt): Boolean;

implementation

function CheckPin(var M: mac_Machine; Number: Integer): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  if (Number < 0) or (Number >= M.PinCount) then
  begin
    mac_LastError := mac_MEerrRange;
    CheckPin := False;
  end
  else
    CheckPin := True;
end;

function NormLevel(V: Integer): Integer;
var
  R: Integer;
begin
  if V <> 0 then
    R := 1
  else
    R := 0;
  NormLevel := R;
end;

function mac_MachineInit(var M: mac_Machine; Count: Integer;
  BoardName: string): Boolean;
var
  I: Integer;
begin
  mac_LastError := mac_MEerrNone;
  if (Count <= 0) or (Count > mac_MaxPins) then
  begin
    mac_LastError := mac_MEerrRange;
    mac_MachineInit := False;
    Exit;
  end;
  M.BoardName := BoardName;
  M.PinCount := Count;
  M.VirtualUs := 0;
  for I := 0 to Count - 1 do
  begin
    M.Pins[I].Mode := mac_ModeInput;
    M.Pins[I].Pull := mac_PullNone;
    M.Pins[I].Value := 0;
    M.Pins[I].PwmFreqHz := 0;
    M.Pins[I].PwmDutyU16 := 0;
    M.Pins[I].AnalogMv := 0;
  end;
  mac_MachineInit := True;
end;

procedure mac_MachineReset(var M: mac_Machine);
var
  Count: Integer;
  Name: string[63];
begin
  Count := M.PinCount;
  Name := M.BoardName;
  mac_MachineInit(M, Count, Name);
end;

function mac_MachinePinCount(var M: mac_Machine): Integer;
begin
  mac_MachinePinCount := M.PinCount;
end;

function mac_MachineTicksMs(var M: mac_Machine): Int64;
begin
  mac_MachineTicksMs := M.VirtualUs div 1000;
end;

function mac_MachineTicksUs(var M: mac_Machine): Int64;
begin
  mac_MachineTicksUs := M.VirtualUs;
end;

function mac_MachineSleepMs(var M: mac_Machine; Ms: Int64): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  if Ms < 0 then
  begin
    mac_LastError := mac_MEerrValue;
    mac_MachineSleepMs := False;
    Exit;
  end;
  M.VirtualUs := M.VirtualUs + Ms * 1000;
  mac_MachineSleepMs := True;
end;

function mac_MachineSleepUs(var M: mac_Machine; Us: Int64): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  if Us < 0 then
  begin
    mac_LastError := mac_MEerrValue;
    mac_MachineSleepUs := False;
    Exit;
  end;
  M.VirtualUs := M.VirtualUs + Us;
  mac_MachineSleepUs := True;
end;

function mac_PinInit(var M: mac_Machine; Number: Integer;
  Mode: Integer; Pull: Integer; Initial: Integer): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  mac_PinInit := False;
  if not CheckPin(M, Number) then
    Exit;
  if (Mode < 0) or (Mode > 2) or (Pull < 0) or (Pull > 2) then
  begin
    mac_LastError := mac_MEerrValue;
    Exit;
  end;
  M.Pins[Number].Mode := Mode;
  M.Pins[Number].Pull := Pull;
  M.Pins[Number].Value := NormLevel(Initial);
  mac_PinInit := True;
end;

function mac_PinWrite(var M: mac_Machine; Number: Integer;
  V: Integer): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  mac_PinWrite := False;
  if not CheckPin(M, Number) then
    Exit;
  if (M.Pins[Number].Mode <> mac_ModeOutput) and
      (M.Pins[Number].Mode <> mac_ModeOpenDrain) then
  begin
    mac_LastError := mac_MEerrMode;
    Exit;
  end;
  M.Pins[Number].Value := NormLevel(V);
  mac_PinWrite := True;
end;

function mac_PinRead(var M: mac_Machine; Number: Integer;
  var V: Integer): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  V := 0;
  mac_PinRead := False;
  if not CheckPin(M, Number) then
    Exit;
  V := M.Pins[Number].Value;
  mac_PinRead := True;
end;

function mac_PinToggle(var M: mac_Machine;
  Number: Integer): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  mac_PinToggle := False;
  if not CheckPin(M, Number) then
    Exit;
  mac_PinToggle := mac_PinWrite(M, Number,
    1 - M.Pins[Number].Value);
end;

function mac_DriveInput(var M: mac_Machine; Number: Integer;
  Level: Integer): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  mac_DriveInput := False;
  if not CheckPin(M, Number) then
    Exit;
  if M.Pins[Number].Mode <> mac_ModeInput then
  begin
    mac_LastError := mac_MEerrMode;
    Exit;
  end;
  M.Pins[Number].Value := NormLevel(Level);
  mac_DriveInput := True;
end;

function mac_PinModeOf(var M: mac_Machine; Number: Integer;
  var Mode: Integer): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  Mode := 0;
  mac_PinModeOf := False;
  if not CheckPin(M, Number) then
    Exit;
  Mode := M.Pins[Number].Mode;
  mac_PinModeOf := True;
end;

function mac_PWMSet(var M: mac_Machine; Number: Integer;
  FreqHz: LongInt; DutyU16: LongInt): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  mac_PWMSet := False;
  if not CheckPin(M, Number) then
    Exit;
  if FreqHz <= 0 then
  begin
    mac_LastError := mac_MEerrValue;
    Exit;
  end;
  if (DutyU16 < 0) or (DutyU16 > 65535) then
  begin
    mac_LastError := mac_MEerrValue;
    Exit;
  end;
  M.Pins[Number].PwmFreqHz := FreqHz;
  M.Pins[Number].PwmDutyU16 := DutyU16;
  mac_PWMSet := True;
end;

function mac_PWMFreq(var M: mac_Machine; Number: Integer;
  var V: LongInt): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  V := 0;
  mac_PWMFreq := False;
  if not CheckPin(M, Number) then
    Exit;
  V := M.Pins[Number].PwmFreqHz;
  mac_PWMFreq := True;
end;

function mac_PWMDutyU16(var M: mac_Machine; Number: Integer;
  var V: LongInt): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  V := 0;
  mac_PWMDutyU16 := False;
  if not CheckPin(M, Number) then
    Exit;
  V := M.Pins[Number].PwmDutyU16;
  mac_PWMDutyU16 := True;
end;

function mac_PWMDutyPercent(var M: mac_Machine;
  Number: Integer): Integer;
var
  Duty: LongInt;
  Ok: Boolean;
begin
  Ok := mac_PWMDutyU16(M, Number, Duty);
  if not Ok then
    mac_PWMDutyPercent := 0
  else
    mac_PWMDutyPercent :=
      Integer((Duty * 100 + 32767) div 65535);
end;

function mac_DriveAnalog(var M: mac_Machine; Number: Integer;
  MilliVolts: LongInt): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  mac_DriveAnalog := False;
  if not CheckPin(M, Number) then
    Exit;
  if MilliVolts < 0 then
  begin
    mac_LastError := mac_MEerrValue;
    Exit;
  end;
  M.Pins[Number].AnalogMv := MilliVolts;
  mac_DriveAnalog := True;
end;

function mac_AdcReadMv(var M: mac_Machine; Number: Integer;
  var V: LongInt): Boolean;
begin
  mac_LastError := mac_MEerrNone;
  V := 0;
  mac_AdcReadMv := False;
  if not CheckPin(M, Number) then
    Exit;
  V := M.Pins[Number].AnalogMv;
  mac_AdcReadMv := True;
end;

function mac_AdcReadU16(var M: mac_Machine; Number: Integer;
  var V: LongInt): Boolean;
var
  Mv: LongInt;
  Ok: Boolean;
begin
  mac_LastError := mac_MEerrNone;
  V := 0;
  mac_AdcReadU16 := False;
  Ok := mac_AdcReadMv(M, Number, Mv);
  if not Ok then
    Exit;
  if Mv > 3300 then
    Mv := 3300;
  V := (Mv * 65535) div 3300;
  mac_AdcReadU16 := True;
end;

end.
