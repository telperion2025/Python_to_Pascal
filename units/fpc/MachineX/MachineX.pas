unit MachineX;

{ MachineX - MicroPython machine-style HAL core (own infrastructure, Field B).

  Models the shape of MicroPython's `machine` module (Pin, PWM, ADC,
  ticks/sleep) as a simulated pin bank: digital pins with modes,
  external-drive simulation for inputs, PWM frequency/duty state,
  ADC millivolt simulation, and a virtual microsecond clock.

  v0.1 scope / documented adaptations:
    - All hardware is simulated. Real GPIO/PWM/ADC/timing backends are
      per-target implementations behind this same API shape (the
      backend seam in ARCHITECTURE.md); this core is the portable
      state machine they must satisfy, and it is what the tests run.
    - Pin values are 0/1 (any non-zero write stores 1, as MicroPython
      treats truthy values as on).
    - OPEN_DRAIN pins read back the last written value; external drive
      is only modelled for input-mode pins.
    - sleeps advance the virtual clock instantly instead of blocking.
    - ADC reference is fixed at 3300 mV for the u16 mapping.

  Layers: this unit is entirely portable core. Down-port seams:
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils;

type
  EMachineError = class(EArgumentException);

  TMachPinMode = (mpmInput, mpmOutput, mpmOpenDrain);
  TMachPull = (mpNone, mpPullUp, mpPullDown);

  TMachPin = record
    Number: Integer;
    Mode: TMachPinMode;
    Pull: TMachPull;
    Value: Integer;        { last written / driven digital level 0..1 }
    PwmFreqHz: Integer;
    PwmDutyU16: Integer;   { 0..65535 }
    AnalogMilliVolts: Integer;
  end;

  TMachine = record
    BoardName: string;
    Pins: array of TMachPin;
    VirtualUs: Int64;
  end;

const
  MACH_ADC_REF_MV = 3300;
  MACH_PWM_MAX_U16 = 65535;

{ ---- Machine / clock ---- }
procedure MachineInit(var M: TMachine; PinCount: Integer;
  const BoardName: string);
procedure MachineReset(var M: TMachine);
function MachineBoardName(const M: TMachine): string;
function MachinePinCount(const M: TMachine): Integer;
function MachineTicksMs(const M: TMachine): Int64;
function MachineTicksUs(const M: TMachine): Int64;
procedure MachineSleepMs(var M: TMachine; Ms: Int64);
procedure MachineSleepUs(var M: TMachine; Us: Int64);

{ ---- Digital pins ---- }
procedure MachinePinInit(var M: TMachine; Number: Integer;
  Mode: TMachPinMode; Pull: TMachPull; InitialValue: Integer);
procedure MachinePinWrite(var M: TMachine; Number, Value: Integer);
function MachinePinRead(const M: TMachine; Number: Integer): Integer;
procedure MachinePinToggle(var M: TMachine; Number: Integer);
procedure MachineDriveInput(var M: TMachine; Number, Level: Integer);
function MachinePinModeOf(const M: TMachine;
  Number: Integer): TMachPinMode;

{ ---- PWM ---- }
procedure MachinePWMSet(var M: TMachine; Number, FreqHz, DutyU16: Integer);
function MachinePWMFreq(const M: TMachine; Number: Integer): Integer;
function MachinePWMDutyU16(const M: TMachine; Number: Integer): Integer;
function MachinePWMDutyPercent(const M: TMachine;
  Number: Integer): Integer;

{ ---- ADC (simulated) ---- }
procedure MachineDriveAnalog(var M: TMachine; Number, MilliVolts: Integer);
function MachineAdcReadMilliVolts(const M: TMachine;
  Number: Integer): Integer;
function MachineAdcReadU16(const M: TMachine; Number: Integer): Integer;

implementation

{ ---- Private helpers ---- }

procedure CheckMachine(const M: TMachine);  { entry point }
begin
  { a machine that nobody has set up has no pins }
  if Length(M.Pins) = 0 then
    raise EMachineError.Create('machine is not initialised');
end;

function PinRef(const M: TMachine; Number: Integer): Integer;
  { entry point }
begin
  CheckMachine(M);
  if (Number < 0) or (Number >= Length(M.Pins)) then
    raise EMachineError.CreateFmt(
      'pin %d out of range (0..%d)', [Number, Length(M.Pins) - 1]);
  Result := Number;
end;

function NormLevel(Value: Integer): Integer;
begin
  { any number but 0 is a high level }
  if Value <> 0 then
    Result := 1
  else
    Result := 0;
end;

{ ---- Machine / clock ---- }

procedure MachineInit(var M: TMachine; PinCount: Integer;
  const BoardName: string);
var
  I: Integer;
begin
  if PinCount <= 0 then
    raise EMachineError.CreateFmt(
      'pin count %d must be positive', [PinCount]);
  M.BoardName := BoardName;
  M.Pins := nil;
  SetLength(M.Pins, PinCount);
  { all pins begin as inputs without a pull resistor }
  for I := 0 to PinCount - 1 do
  begin
    M.Pins[I].Number := I;
    M.Pins[I].Mode := mpmInput;
    M.Pins[I].Pull := mpNone;
    M.Pins[I].Value := 0;
    M.Pins[I].PwmFreqHz := 0;
    M.Pins[I].PwmDutyU16 := 0;
    M.Pins[I].AnalogMilliVolts := 0;
  end;
  { the clock only moves when the program sleeps }
  M.VirtualUs := 0;
end;

procedure MachineReset(var M: TMachine);
var
  Count: Integer;
  Name: string;
begin
  CheckMachine(M);
  { remember these two, as the next call clears all }
  Count := Length(M.Pins);
  Name := M.BoardName;
  MachineInit(M, Count, Name);
end;

function MachineBoardName(const M: TMachine): string;
begin
  CheckMachine(M);
  Result := M.BoardName;
end;

function MachinePinCount(const M: TMachine): Integer;
begin
  CheckMachine(M);
  Result := Length(M.Pins);
end;

function MachineTicksMs(const M: TMachine): Int64;
begin
  CheckMachine(M);
  Result := M.VirtualUs div 1000;
end;

function MachineTicksUs(const M: TMachine): Int64;
begin
  CheckMachine(M);
  Result := M.VirtualUs;
end;

procedure MachineSleepMs(var M: TMachine; Ms: Int64);
begin
  CheckMachine(M);
  if Ms < 0 then
    raise EMachineError.Create('sleep duration must not be negative');
  M.VirtualUs := M.VirtualUs + Ms * 1000;
end;

procedure MachineSleepUs(var M: TMachine; Us: Int64);
begin
  CheckMachine(M);
  if Us < 0 then
    raise EMachineError.Create('sleep duration must not be negative');
  M.VirtualUs := M.VirtualUs + Us;
end;

{ ---- Digital pins ---- }

procedure MachinePinInit(var M: TMachine; Number: Integer;
  Mode: TMachPinMode; Pull: TMachPull; InitialValue: Integer);
var
  Idx: Integer;
begin
  { this raises an error for a wrong number }
  Idx := PinRef(M, Number);
  M.Pins[Idx].Mode := Mode;
  M.Pins[Idx].Pull := Pull;
  M.Pins[Idx].Value := NormLevel(InitialValue);
end;

procedure MachinePinWrite(var M: TMachine; Number, Value: Integer);
var
  Idx: Integer;
begin
  Idx := PinRef(M, Number);
  { only outputs can be written }
  if (M.Pins[Idx].Mode <> mpmOutput) and
      (M.Pins[Idx].Mode <> mpmOpenDrain) then
    raise EMachineError.CreateFmt(
      'pin %d is not an output', [Number]);
  M.Pins[Idx].Value := NormLevel(Value);
end;

function MachinePinRead(const M: TMachine; Number: Integer): Integer;
var
  Idx: Integer;
begin
  Idx := PinRef(M, Number);
  Result := M.Pins[Idx].Value;
end;

procedure MachinePinToggle(var M: TMachine; Number: Integer);
var
  Idx: Integer;
begin
  Idx := PinRef(M, Number);
  { from 0 to 1 and back }
  MachinePinWrite(M, Number, 1 - M.Pins[Idx].Value);
end;

procedure MachineDriveInput(var M: TMachine; Number, Level: Integer);
var
  Idx: Integer;
begin
  Idx := PinRef(M, Number);
  { this plays the part of the wire outside }
  if M.Pins[Idx].Mode <> mpmInput then
    raise EMachineError.CreateFmt(
      'pin %d is not an input', [Number]);
  M.Pins[Idx].Value := NormLevel(Level);
end;

function MachinePinModeOf(const M: TMachine;
  Number: Integer): TMachPinMode;
var
  Idx: Integer;
begin
  Idx := PinRef(M, Number);
  Result := M.Pins[Idx].Mode;
end;

{ ---- PWM ---- }

procedure MachinePWMSet(var M: TMachine; Number, FreqHz, DutyU16: Integer);
var
  Idx: Integer;
begin
  Idx := PinRef(M, Number);
  if FreqHz <= 0 then
    raise EMachineError.CreateFmt(
      'PWM frequency %d must be positive', [FreqHz]);
  if (DutyU16 < 0) or (DutyU16 > MACH_PWM_MAX_U16) then
    raise EMachineError.CreateFmt(
      'PWM duty %d out of range (0..%d)', [DutyU16, MACH_PWM_MAX_U16]);
  M.Pins[Idx].PwmFreqHz := FreqHz;
  M.Pins[Idx].PwmDutyU16 := DutyU16;
end;

function MachinePWMFreq(const M: TMachine; Number: Integer): Integer;
begin
  Result := M.Pins[PinRef(M, Number)].PwmFreqHz;
end;

function MachinePWMDutyU16(const M: TMachine; Number: Integer): Integer;
begin
  Result := M.Pins[PinRef(M, Number)].PwmDutyU16;
end;

function MachinePWMDutyPercent(const M: TMachine;
  Number: Integer): Integer;
var
  Duty: Integer;
begin
  Duty := MachinePWMDutyU16(M, Number);
  { round to nearest percent }
  Result := (Duty * 100 + MACH_PWM_MAX_U16 div 2) div MACH_PWM_MAX_U16;
end;

{ ---- ADC (simulated) ---- }

procedure MachineDriveAnalog(var M: TMachine; Number, MilliVolts: Integer);
var
  Idx: Integer;
begin
  Idx := PinRef(M, Number);
  if MilliVolts < 0 then
    raise EMachineError.Create('millivolts must not be negative');
  M.Pins[Idx].AnalogMilliVolts := MilliVolts;
end;

function MachineAdcReadMilliVolts(const M: TMachine;
  Number: Integer): Integer;
begin
  Result := M.Pins[PinRef(M, Number)].AnalogMilliVolts;
end;

function MachineAdcReadU16(const M: TMachine; Number: Integer): Integer;
var
  MV: Integer;
begin
  MV := MachineAdcReadMilliVolts(M, Number);
  { more than the reference shows as the highest value }
  if MV > MACH_ADC_REF_MV then
    MV := MACH_ADC_REF_MV;
  { 0 to the reference becomes 0 to 65535 }
  Result := (MV * MACH_PWM_MAX_U16) div MACH_ADC_REF_MV;
end;

end.
