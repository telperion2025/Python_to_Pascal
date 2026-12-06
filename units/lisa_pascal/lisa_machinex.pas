unit lisa_machinex;

{ lisa_machinex - Lisa Pascal (Clascal-era) dialect MicroPython-machine subset (M9).

  Down-port subset of units/fpc/MachineX/MachineX.pas (own
  infrastructure, MicroPython machine shape): simulated pin bank
  (input/output/open-drain modes, pulls, external drive), PWM
  frequency/duty state, ADC millivolt simulation (3300 mV
  reference), and a virtual microsecond clock. Real hardware
  backends remain the documented per-target seam.

  Errors set lisa_MachLastError via lisa_LastError codes:
    1 = pin out of range, 2 = wrong pin mode, 3 = invalid value

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_machinex (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_MaxPins = 64;
  lisa_ModeInput = 0;
  lisa_ModeOutput = 1;
  lisa_ModeOpenDrain = 2;
  lisa_PullNone = 0;
  lisa_PullUp = 1;
  lisa_PullDown = 2;
  lisa_MEerrNone = 0;
  lisa_MEerrRange = 1;
  lisa_MEerrMode = 2;
  lisa_MEerrValue = 3;

type
  lisa_Pin = record
    Mode: Integer;
    Pull: Integer;
    Value: Integer;
    PwmFreqHz: LongInt;
    PwmDutyU16: LongInt;
    AnalogMv: LongInt;
  end;

  lisa_Machine = record
    BoardName: string[63];
    Pins: array[0..lisa_MaxPins - 1] of lisa_Pin;
    PinCount: Integer;
    VirtualUs: Int64;
  end;

var
  lisa_LastError: Integer;

function lisa_MachineInit(var M: lisa_Machine; Count: Integer;
  BoardName: string): Boolean;
procedure lisa_MachineReset(var M: lisa_Machine);
function lisa_MachinePinCount(var M: lisa_Machine): Integer;
function lisa_MachineTicksMs(var M: lisa_Machine): Int64;
function lisa_MachineTicksUs(var M: lisa_Machine): Int64;
function lisa_MachineSleepMs(var M: lisa_Machine; Ms: Int64): Boolean;
function lisa_MachineSleepUs(var M: lisa_Machine; Us: Int64): Boolean;
function lisa_PinInit(var M: lisa_Machine; Number: Integer;
  Mode: Integer; Pull: Integer; Initial: Integer): Boolean;
function lisa_PinWrite(var M: lisa_Machine; Number: Integer;
  V: Integer): Boolean;
function lisa_PinRead(var M: lisa_Machine; Number: Integer;
  var V: Integer): Boolean;
function lisa_PinToggle(var M: lisa_Machine;
  Number: Integer): Boolean;
function lisa_DriveInput(var M: lisa_Machine; Number: Integer;
  Level: Integer): Boolean;
function lisa_PinModeOf(var M: lisa_Machine; Number: Integer;
  var Mode: Integer): Boolean;
function lisa_PWMSet(var M: lisa_Machine; Number: Integer;
  FreqHz: LongInt; DutyU16: LongInt): Boolean;
function lisa_PWMFreq(var M: lisa_Machine; Number: Integer;
  var V: LongInt): Boolean;
function lisa_PWMDutyU16(var M: lisa_Machine; Number: Integer;
  var V: LongInt): Boolean;
function lisa_PWMDutyPercent(var M: lisa_Machine;
  Number: Integer): Integer;
function lisa_DriveAnalog(var M: lisa_Machine; Number: Integer;
  MilliVolts: LongInt): Boolean;
function lisa_AdcReadMv(var M: lisa_Machine; Number: Integer;
  var V: LongInt): Boolean;
function lisa_AdcReadU16(var M: lisa_Machine; Number: Integer;
  var V: LongInt): Boolean;

implementation

function CheckPin(var M: lisa_Machine; Number: Integer): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  if (Number < 0) or (Number >= M.PinCount) then
  begin
    lisa_LastError := lisa_MEerrRange;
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

function lisa_MachineInit(var M: lisa_Machine; Count: Integer;
  BoardName: string): Boolean;
var
  I: Integer;
begin
  lisa_LastError := lisa_MEerrNone;
  if (Count <= 0) or (Count > lisa_MaxPins) then
  begin
    lisa_LastError := lisa_MEerrRange;
    lisa_MachineInit := False;
    Exit;
  end;
  M.BoardName := BoardName;
  M.PinCount := Count;
  M.VirtualUs := 0;
  for I := 0 to Count - 1 do
  begin
    M.Pins[I].Mode := lisa_ModeInput;
    M.Pins[I].Pull := lisa_PullNone;
    M.Pins[I].Value := 0;
    M.Pins[I].PwmFreqHz := 0;
    M.Pins[I].PwmDutyU16 := 0;
    M.Pins[I].AnalogMv := 0;
  end;
  lisa_MachineInit := True;
end;

procedure lisa_MachineReset(var M: lisa_Machine);
var
  Count: Integer;
  Name: string[63];
begin
  Count := M.PinCount;
  Name := M.BoardName;
  lisa_MachineInit(M, Count, Name);
end;

function lisa_MachinePinCount(var M: lisa_Machine): Integer;
begin
  lisa_MachinePinCount := M.PinCount;
end;

function lisa_MachineTicksMs(var M: lisa_Machine): Int64;
begin
  lisa_MachineTicksMs := M.VirtualUs div 1000;
end;

function lisa_MachineTicksUs(var M: lisa_Machine): Int64;
begin
  lisa_MachineTicksUs := M.VirtualUs;
end;

function lisa_MachineSleepMs(var M: lisa_Machine; Ms: Int64): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  if Ms < 0 then
  begin
    lisa_LastError := lisa_MEerrValue;
    lisa_MachineSleepMs := False;
    Exit;
  end;
  M.VirtualUs := M.VirtualUs + Ms * 1000;
  lisa_MachineSleepMs := True;
end;

function lisa_MachineSleepUs(var M: lisa_Machine; Us: Int64): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  if Us < 0 then
  begin
    lisa_LastError := lisa_MEerrValue;
    lisa_MachineSleepUs := False;
    Exit;
  end;
  M.VirtualUs := M.VirtualUs + Us;
  lisa_MachineSleepUs := True;
end;

function lisa_PinInit(var M: lisa_Machine; Number: Integer;
  Mode: Integer; Pull: Integer; Initial: Integer): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  lisa_PinInit := False;
  if not CheckPin(M, Number) then
    Exit;
  if (Mode < 0) or (Mode > 2) or (Pull < 0) or (Pull > 2) then
  begin
    lisa_LastError := lisa_MEerrValue;
    Exit;
  end;
  M.Pins[Number].Mode := Mode;
  M.Pins[Number].Pull := Pull;
  M.Pins[Number].Value := NormLevel(Initial);
  lisa_PinInit := True;
end;

function lisa_PinWrite(var M: lisa_Machine; Number: Integer;
  V: Integer): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  lisa_PinWrite := False;
  if not CheckPin(M, Number) then
    Exit;
  if (M.Pins[Number].Mode <> lisa_ModeOutput) and
      (M.Pins[Number].Mode <> lisa_ModeOpenDrain) then
  begin
    lisa_LastError := lisa_MEerrMode;
    Exit;
  end;
  M.Pins[Number].Value := NormLevel(V);
  lisa_PinWrite := True;
end;

function lisa_PinRead(var M: lisa_Machine; Number: Integer;
  var V: Integer): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  V := 0;
  lisa_PinRead := False;
  if not CheckPin(M, Number) then
    Exit;
  V := M.Pins[Number].Value;
  lisa_PinRead := True;
end;

function lisa_PinToggle(var M: lisa_Machine;
  Number: Integer): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  lisa_PinToggle := False;
  if not CheckPin(M, Number) then
    Exit;
  lisa_PinToggle := lisa_PinWrite(M, Number,
    1 - M.Pins[Number].Value);
end;

function lisa_DriveInput(var M: lisa_Machine; Number: Integer;
  Level: Integer): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  lisa_DriveInput := False;
  if not CheckPin(M, Number) then
    Exit;
  if M.Pins[Number].Mode <> lisa_ModeInput then
  begin
    lisa_LastError := lisa_MEerrMode;
    Exit;
  end;
  M.Pins[Number].Value := NormLevel(Level);
  lisa_DriveInput := True;
end;

function lisa_PinModeOf(var M: lisa_Machine; Number: Integer;
  var Mode: Integer): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  Mode := 0;
  lisa_PinModeOf := False;
  if not CheckPin(M, Number) then
    Exit;
  Mode := M.Pins[Number].Mode;
  lisa_PinModeOf := True;
end;

function lisa_PWMSet(var M: lisa_Machine; Number: Integer;
  FreqHz: LongInt; DutyU16: LongInt): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  lisa_PWMSet := False;
  if not CheckPin(M, Number) then
    Exit;
  if FreqHz <= 0 then
  begin
    lisa_LastError := lisa_MEerrValue;
    Exit;
  end;
  if (DutyU16 < 0) or (DutyU16 > 65535) then
  begin
    lisa_LastError := lisa_MEerrValue;
    Exit;
  end;
  M.Pins[Number].PwmFreqHz := FreqHz;
  M.Pins[Number].PwmDutyU16 := DutyU16;
  lisa_PWMSet := True;
end;

function lisa_PWMFreq(var M: lisa_Machine; Number: Integer;
  var V: LongInt): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  V := 0;
  lisa_PWMFreq := False;
  if not CheckPin(M, Number) then
    Exit;
  V := M.Pins[Number].PwmFreqHz;
  lisa_PWMFreq := True;
end;

function lisa_PWMDutyU16(var M: lisa_Machine; Number: Integer;
  var V: LongInt): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  V := 0;
  lisa_PWMDutyU16 := False;
  if not CheckPin(M, Number) then
    Exit;
  V := M.Pins[Number].PwmDutyU16;
  lisa_PWMDutyU16 := True;
end;

function lisa_PWMDutyPercent(var M: lisa_Machine;
  Number: Integer): Integer;
var
  Duty: LongInt;
  Ok: Boolean;
begin
  Ok := lisa_PWMDutyU16(M, Number, Duty);
  if not Ok then
    lisa_PWMDutyPercent := 0
  else
    lisa_PWMDutyPercent :=
      Integer((Duty * 100 + 32767) div 65535);
end;

function lisa_DriveAnalog(var M: lisa_Machine; Number: Integer;
  MilliVolts: LongInt): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  lisa_DriveAnalog := False;
  if not CheckPin(M, Number) then
    Exit;
  if MilliVolts < 0 then
  begin
    lisa_LastError := lisa_MEerrValue;
    Exit;
  end;
  M.Pins[Number].AnalogMv := MilliVolts;
  lisa_DriveAnalog := True;
end;

function lisa_AdcReadMv(var M: lisa_Machine; Number: Integer;
  var V: LongInt): Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  V := 0;
  lisa_AdcReadMv := False;
  if not CheckPin(M, Number) then
    Exit;
  V := M.Pins[Number].AnalogMv;
  lisa_AdcReadMv := True;
end;

function lisa_AdcReadU16(var M: lisa_Machine; Number: Integer;
  var V: LongInt): Boolean;
var
  Mv: LongInt;
  Ok: Boolean;
begin
  lisa_LastError := lisa_MEerrNone;
  V := 0;
  lisa_AdcReadU16 := False;
  Ok := lisa_AdcReadMv(M, Number, Mv);
  if not Ok then
    Exit;
  if Mv > 3300 then
    Mv := 3300;
  V := (Mv * 65535) div 3300;
  lisa_AdcReadU16 := True;
end;

end.
