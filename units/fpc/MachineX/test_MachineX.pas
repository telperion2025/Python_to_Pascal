program test_MachineX;

{ Console test runner for the MachineX unit. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MachineX;

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

var
  M: TMachine;
  Raised: Boolean;

begin
  PassCount := 0;
  FailCount := 0;

  MachineInit(M, 8, 'sim-board-1');
  Check(MachineBoardName(M) = 'sim-board-1', 'board name');
  Check(MachinePinCount(M) = 8, 'pin count');
  Check(MachineTicksMs(M) = 0, 'ticks start at zero');
  Check(MachinePinRead(M, 3) = 0, 'pins default low input value');
  Check(MachinePinModeOf(M, 3) = mpmInput, 'pins default to input');

  // Digital output
  MachinePinInit(M, 2, mpmOutput, mpNone, 0);
  Check(MachinePinModeOf(M, 2) = mpmOutput, 'pin mode output');
  MachinePinWrite(M, 2, 1);
  Check(MachinePinRead(M, 2) = 1, 'write high reads back');
  MachinePinWrite(M, 2, 7);
  Check(MachinePinRead(M, 2) = 1, 'nonzero write normalised to 1');
  MachinePinToggle(M, 2);
  Check(MachinePinRead(M, 2) = 0, 'toggle');
  MachinePinToggle(M, 2);
  Check(MachinePinRead(M, 2) = 1, 'toggle again');

  // Digital input with external drive
  MachinePinInit(M, 4, mpmInput, mpPullUp, 1);
  Check(MachinePinRead(M, 4) = 1, 'pull-up input initial');
  MachineDriveInput(M, 4, 0);
  Check(MachinePinRead(M, 4) = 0, 'external drive low');
  MachineDriveInput(M, 4, 5);
  Check(MachinePinRead(M, 4) = 1, 'external drive normalised high');

  // Mode errors
  Raised := False;
  try
    MachinePinWrite(M, 4, 1);
  except
    on E: EMachineError do
      Raised := True;
  end;
  Check(Raised, 'write to input raises');
  Raised := False;
  try
    MachineDriveInput(M, 2, 0);
  except
    on E: EMachineError do
      Raised := True;
  end;
  Check(Raised, 'drive output pin raises');
  Raised := False;
  try
    MachinePinRead(M, 99);
  except
    on E: EMachineError do
      Raised := True;
  end;
  Check(Raised, 'pin out of range raises');

  // Open drain behaves as writable output
  MachinePinInit(M, 5, mpmOpenDrain, mpNone, 1);
  MachinePinWrite(M, 5, 0);
  Check(MachinePinRead(M, 5) = 0, 'open drain write low');

  // Virtual clock
  MachineSleepMs(M, 1500);
  Check(MachineTicksMs(M) = 1500, 'sleep ms advances ticks_ms');
  Check(MachineTicksUs(M) = 1500000, 'sleep ms advances ticks_us');
  MachineSleepUs(M, 250);
  Check(MachineTicksUs(M) = 1500250, 'sleep us advances ticks_us');
  Check(MachineTicksMs(M) = 1500, 'ticks_ms floors');
  Raised := False;
  try
    MachineSleepMs(M, -1);
  except
    on E: EMachineError do
      Raised := True;
  end;
  Check(Raised, 'negative sleep raises');

  // PWM
  MachinePWMSet(M, 2, 1000, 32768);
  Check(MachinePWMFreq(M, 2) = 1000, 'pwm freq stored');
  Check(MachinePWMDutyU16(M, 2) = 32768, 'pwm duty u16 stored');
  Check(MachinePWMDutyPercent(M, 2) = 50, 'pwm duty percent rounds');
  MachinePWMSet(M, 2, 1000, MACH_PWM_MAX_U16);
  Check(MachinePWMDutyPercent(M, 2) = 100, 'pwm 100 percent');
  Raised := False;
  try
    MachinePWMSet(M, 2, 1000, 70000);
  except
    on E: EMachineError do
      Raised := True;
  end;
  Check(Raised, 'pwm duty range raises');
  Raised := False;
  try
    MachinePWMSet(M, 2, 0, 0);
  except
    on E: EMachineError do
      Raised := True;
  end;
  Check(Raised, 'pwm freq positive raises');

  // ADC simulation
  MachineDriveAnalog(M, 4, 1650);
  Check(MachineAdcReadMilliVolts(M, 4) = 1650, 'adc millivolts stored');
  Check(MachineAdcReadU16(M, 4) = 32767, 'adc half-scale u16 mapping');
  MachineDriveAnalog(M, 4, 3300);
  Check(MachineAdcReadU16(M, 4) = 65535, 'adc full-scale u16 mapping');
  MachineDriveAnalog(M, 4, 5000);
  Check(MachineAdcReadU16(M, 4) = 65535, 'adc over-range clamps');

  // Reset
  MachineReset(M);
  Check(MachineTicksUs(M) = 0, 'reset clears clock');
  Check(MachinePinModeOf(M, 2) = mpmInput, 'reset restores pin modes');
  Check(MachineBoardName(M) = 'sim-board-1', 'reset keeps board name');

  Raised := False;
  try
    MachineInit(M, 0, 'bad');
  except
    on E: EMachineError do
      Raised := True;
  end;
  Check(Raised, 'zero pin count raises');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
