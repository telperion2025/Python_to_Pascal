unit tp_machinex;

{ tp_machinex - Turbo Pascal dialect MicroPython-machine subset (M9).

  Down-port subset of units/fpc/MachineX/MachineX.pas (own
  infrastructure, MicroPython machine shape): simulated pin bank
  (input/output/open-drain modes, pulls, external drive), PWM
  frequency/duty state, ADC millivolt simulation (3300 mV
  reference), and a virtual microsecond clock. Real hardware
  backends remain the documented per-target seam.

  Errors set tp_MachLastError via tp_LastError codes:
    1 = pin out of range, 2 = wrong pin mode, 3 = invalid value

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

const
  tp_MaxPins = 64;
  tp_ModeInput = 0;
  tp_ModeOutput = 1;
  tp_ModeOpenDrain = 2;
  tp_PullNone = 0;
  tp_PullUp = 1;
  tp_PullDown = 2;
  tp_MEerrNone = 0;
  tp_MEerrRange = 1;
  tp_MEerrMode = 2;
  tp_MEerrValue = 3;

type
  tp_Pin = record
    Mode: Integer;
    Pull: Integer;
    Value: Integer;
    PwmFreqHz: LongInt;
    PwmDutyU16: LongInt;
    AnalogMv: LongInt;
  end;

  tp_Machine = record
    BoardName: string[63];
    Pins: array[0..tp_MaxPins - 1] of tp_Pin;
    PinCount: Integer;
    VirtualUs: Int64;
  end;

var
  tp_LastError: Integer;

function tp_MachineInit(var M: tp_Machine; Count: Integer;
  BoardName: string): Boolean;
procedure tp_MachineReset(var M: tp_Machine);
function tp_MachinePinCount(var M: tp_Machine): Integer;
function tp_MachineTicksMs(var M: tp_Machine): Int64;
function tp_MachineTicksUs(var M: tp_Machine): Int64;
function tp_MachineSleepMs(var M: tp_Machine; Ms: Int64): Boolean;
function tp_MachineSleepUs(var M: tp_Machine; Us: Int64): Boolean;
function tp_PinInit(var M: tp_Machine; Number: Integer;
  Mode: Integer; Pull: Integer; Initial: Integer): Boolean;
function tp_PinWrite(var M: tp_Machine; Number: Integer;
  V: Integer): Boolean;
function tp_PinRead(var M: tp_Machine; Number: Integer;
  var V: Integer): Boolean;
function tp_PinToggle(var M: tp_Machine;
  Number: Integer): Boolean;
function tp_DriveInput(var M: tp_Machine; Number: Integer;
  Level: Integer): Boolean;
function tp_PinModeOf(var M: tp_Machine; Number: Integer;
  var Mode: Integer): Boolean;
function tp_PWMSet(var M: tp_Machine; Number: Integer;
  FreqHz: LongInt; DutyU16: LongInt): Boolean;
function tp_PWMFreq(var M: tp_Machine; Number: Integer;
  var V: LongInt): Boolean;
function tp_PWMDutyU16(var M: tp_Machine; Number: Integer;
  var V: LongInt): Boolean;
function tp_PWMDutyPercent(var M: tp_Machine;
  Number: Integer): Integer;
function tp_DriveAnalog(var M: tp_Machine; Number: Integer;
  MilliVolts: LongInt): Boolean;
function tp_AdcReadMv(var M: tp_Machine; Number: Integer;
  var V: LongInt): Boolean;
function tp_AdcReadU16(var M: tp_Machine; Number: Integer;
  var V: LongInt): Boolean;

implementation

function CheckPin(var M: tp_Machine; Number: Integer): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  if (Number < 0) or (Number >= M.PinCount) then
  begin
    tp_LastError := tp_MEerrRange;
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

function tp_MachineInit(var M: tp_Machine; Count: Integer;
  BoardName: string): Boolean;
var
  I: Integer;
begin
  tp_LastError := tp_MEerrNone;
  if (Count <= 0) or (Count > tp_MaxPins) then
  begin
    tp_LastError := tp_MEerrRange;
    tp_MachineInit := False;
    Exit;
  end;
  M.BoardName := BoardName;
  M.PinCount := Count;
  M.VirtualUs := 0;
  for I := 0 to Count - 1 do
  begin
    M.Pins[I].Mode := tp_ModeInput;
    M.Pins[I].Pull := tp_PullNone;
    M.Pins[I].Value := 0;
    M.Pins[I].PwmFreqHz := 0;
    M.Pins[I].PwmDutyU16 := 0;
    M.Pins[I].AnalogMv := 0;
  end;
  tp_MachineInit := True;
end;

procedure tp_MachineReset(var M: tp_Machine);
var
  Count: Integer;
  Name: string[63];
begin
  Count := M.PinCount;
  Name := M.BoardName;
  tp_MachineInit(M, Count, Name);
end;

function tp_MachinePinCount(var M: tp_Machine): Integer;
begin
  tp_MachinePinCount := M.PinCount;
end;

function tp_MachineTicksMs(var M: tp_Machine): Int64;
begin
  tp_MachineTicksMs := M.VirtualUs div 1000;
end;

function tp_MachineTicksUs(var M: tp_Machine): Int64;
begin
  tp_MachineTicksUs := M.VirtualUs;
end;

function tp_MachineSleepMs(var M: tp_Machine; Ms: Int64): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  if Ms < 0 then
  begin
    tp_LastError := tp_MEerrValue;
    tp_MachineSleepMs := False;
    Exit;
  end;
  M.VirtualUs := M.VirtualUs + Ms * 1000;
  tp_MachineSleepMs := True;
end;

function tp_MachineSleepUs(var M: tp_Machine; Us: Int64): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  if Us < 0 then
  begin
    tp_LastError := tp_MEerrValue;
    tp_MachineSleepUs := False;
    Exit;
  end;
  M.VirtualUs := M.VirtualUs + Us;
  tp_MachineSleepUs := True;
end;

function tp_PinInit(var M: tp_Machine; Number: Integer;
  Mode: Integer; Pull: Integer; Initial: Integer): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  tp_PinInit := False;
  if not CheckPin(M, Number) then
    Exit;
  if (Mode < 0) or (Mode > 2) or (Pull < 0) or (Pull > 2) then
  begin
    tp_LastError := tp_MEerrValue;
    Exit;
  end;
  M.Pins[Number].Mode := Mode;
  M.Pins[Number].Pull := Pull;
  M.Pins[Number].Value := NormLevel(Initial);
  tp_PinInit := True;
end;

function tp_PinWrite(var M: tp_Machine; Number: Integer;
  V: Integer): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  tp_PinWrite := False;
  if not CheckPin(M, Number) then
    Exit;
  if (M.Pins[Number].Mode <> tp_ModeOutput) and
      (M.Pins[Number].Mode <> tp_ModeOpenDrain) then
  begin
    tp_LastError := tp_MEerrMode;
    Exit;
  end;
  M.Pins[Number].Value := NormLevel(V);
  tp_PinWrite := True;
end;

function tp_PinRead(var M: tp_Machine; Number: Integer;
  var V: Integer): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  V := 0;
  tp_PinRead := False;
  if not CheckPin(M, Number) then
    Exit;
  V := M.Pins[Number].Value;
  tp_PinRead := True;
end;

function tp_PinToggle(var M: tp_Machine;
  Number: Integer): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  tp_PinToggle := False;
  if not CheckPin(M, Number) then
    Exit;
  tp_PinToggle := tp_PinWrite(M, Number,
    1 - M.Pins[Number].Value);
end;

function tp_DriveInput(var M: tp_Machine; Number: Integer;
  Level: Integer): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  tp_DriveInput := False;
  if not CheckPin(M, Number) then
    Exit;
  if M.Pins[Number].Mode <> tp_ModeInput then
  begin
    tp_LastError := tp_MEerrMode;
    Exit;
  end;
  M.Pins[Number].Value := NormLevel(Level);
  tp_DriveInput := True;
end;

function tp_PinModeOf(var M: tp_Machine; Number: Integer;
  var Mode: Integer): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  Mode := 0;
  tp_PinModeOf := False;
  if not CheckPin(M, Number) then
    Exit;
  Mode := M.Pins[Number].Mode;
  tp_PinModeOf := True;
end;

function tp_PWMSet(var M: tp_Machine; Number: Integer;
  FreqHz: LongInt; DutyU16: LongInt): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  tp_PWMSet := False;
  if not CheckPin(M, Number) then
    Exit;
  if FreqHz <= 0 then
  begin
    tp_LastError := tp_MEerrValue;
    Exit;
  end;
  if (DutyU16 < 0) or (DutyU16 > 65535) then
  begin
    tp_LastError := tp_MEerrValue;
    Exit;
  end;
  M.Pins[Number].PwmFreqHz := FreqHz;
  M.Pins[Number].PwmDutyU16 := DutyU16;
  tp_PWMSet := True;
end;

function tp_PWMFreq(var M: tp_Machine; Number: Integer;
  var V: LongInt): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  V := 0;
  tp_PWMFreq := False;
  if not CheckPin(M, Number) then
    Exit;
  V := M.Pins[Number].PwmFreqHz;
  tp_PWMFreq := True;
end;

function tp_PWMDutyU16(var M: tp_Machine; Number: Integer;
  var V: LongInt): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  V := 0;
  tp_PWMDutyU16 := False;
  if not CheckPin(M, Number) then
    Exit;
  V := M.Pins[Number].PwmDutyU16;
  tp_PWMDutyU16 := True;
end;

function tp_PWMDutyPercent(var M: tp_Machine;
  Number: Integer): Integer;
var
  Duty: LongInt;
  Ok: Boolean;
begin
  Ok := tp_PWMDutyU16(M, Number, Duty);
  if not Ok then
    tp_PWMDutyPercent := 0
  else
    tp_PWMDutyPercent :=
      Integer((Duty * 100 + 32767) div 65535);
end;

function tp_DriveAnalog(var M: tp_Machine; Number: Integer;
  MilliVolts: LongInt): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  tp_DriveAnalog := False;
  if not CheckPin(M, Number) then
    Exit;
  if MilliVolts < 0 then
  begin
    tp_LastError := tp_MEerrValue;
    Exit;
  end;
  M.Pins[Number].AnalogMv := MilliVolts;
  tp_DriveAnalog := True;
end;

function tp_AdcReadMv(var M: tp_Machine; Number: Integer;
  var V: LongInt): Boolean;
begin
  tp_LastError := tp_MEerrNone;
  V := 0;
  tp_AdcReadMv := False;
  if not CheckPin(M, Number) then
    Exit;
  V := M.Pins[Number].AnalogMv;
  tp_AdcReadMv := True;
end;

function tp_AdcReadU16(var M: tp_Machine; Number: Integer;
  var V: LongInt): Boolean;
var
  Mv: LongInt;
  Ok: Boolean;
begin
  tp_LastError := tp_MEerrNone;
  V := 0;
  tp_AdcReadU16 := False;
  Ok := tp_AdcReadMv(M, Number, Mv);
  if not Ok then
    Exit;
  if Mv > 3300 then
    Mv := 3300;
  V := (Mv * 65535) div 3300;
  tp_AdcReadU16 := True;
end;

end.
