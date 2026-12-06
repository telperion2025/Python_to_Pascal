program test_lisa_machinex;

{ Console test runner for the lisa_machinex unit (Lisa Pascal).
  Goldens mirror the FPC MachineX unit tests.
  NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_machinex;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  M: lisa_Machine;
  V: Integer;
  LV: LongInt;

procedure Check(Cond: Boolean; Msg: TMsg);
begin
  if Cond then
    PassCount := PassCount + 1
  else
  begin
    FailCount := FailCount + 1;
    WriteLn('FAIL: ', Msg);
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  Check(lisa_MachineInit(M, 8, 'sim-board-1'), 'init ok');
  Check(M.BoardName = 'sim-board-1', 'board name golden');
  Check(lisa_MachinePinCount(M) = 8, 'pin count golden');
  Check(lisa_MachineTicksMs(M) = 0, 'ticks zero golden');
  Check(lisa_PinRead(M, 3, V) and (V = 0), 'default low golden');
  Check(lisa_PinModeOf(M, 3, V) and (V = lisa_ModeInput),
    'default input golden');

  Check(lisa_PinInit(M, 2, lisa_ModeOutput, lisa_PullNone, 0), 'pin out ok');
  Check(lisa_PinWrite(M, 2, 1), 'write high ok');
  Check(lisa_PinRead(M, 2, V) and (V = 1), 'read high golden');
  Check(lisa_PinWrite(M, 2, 7), 'write nonzero ok');
  Check(lisa_PinRead(M, 2, V) and (V = 1), 'nonzero normalised golden');
  Check(lisa_PinToggle(M, 2), 'toggle ok');
  Check(lisa_PinRead(M, 2, V) and (V = 0), 'toggle golden');
  Check(lisa_PinToggle(M, 2), 'toggle again ok');
  Check(lisa_PinRead(M, 2, V) and (V = 1), 'toggle again golden');

  Check(lisa_PinInit(M, 4, lisa_ModeInput, lisa_PullUp, 1), 'pin in ok');
  Check(lisa_DriveInput(M, 4, 0), 'drive low ok');
  Check(lisa_PinRead(M, 4, V) and (V = 0), 'drive low golden');
  Check(lisa_DriveInput(M, 4, 5), 'drive high ok');
  Check(lisa_PinRead(M, 4, V) and (V = 1), 'drive normalised golden');

  Check(not lisa_PinWrite(M, 4, 1), 'write input fails');
  Check(lisa_LastError = lisa_MEerrMode, 'write input error code');
  Check(not lisa_DriveInput(M, 2, 0), 'drive output fails');
  Check(not lisa_PinRead(M, 99, V), 'pin range fails');
  Check(lisa_LastError = lisa_MEerrRange, 'pin range error code');
  Check(not lisa_MachineInit(M, 0, 'bad'), 'zero pins fails');

  Check(lisa_PinInit(M, 5, lisa_ModeOpenDrain, lisa_PullNone, 1),
    'open drain init ok');
  Check(lisa_PinWrite(M, 5, 0), 'open drain write ok');
  Check(lisa_PinRead(M, 5, V) and (V = 0), 'open drain golden');

  Check(lisa_MachineSleepMs(M, 1500), 'sleep ms ok');
  Check(lisa_MachineTicksMs(M) = 1500, 'ticks ms golden');
  Check(lisa_MachineTicksUs(M) = 1500000, 'ticks us golden');
  Check(lisa_MachineSleepUs(M, 250), 'sleep us ok');
  Check(lisa_MachineTicksUs(M) = 1500250, 'ticks us 2 golden');
  Check(not lisa_MachineSleepMs(M, -1), 'negative sleep fails');

  Check(lisa_PWMSet(M, 2, 1000, 32768), 'pwm set ok');
  Check(lisa_PWMFreq(M, 2, LV) and (LV = 1000), 'pwm freq golden');
  Check(lisa_PWMDutyU16(M, 2, LV) and (LV = 32768), 'pwm duty golden');
  Check(lisa_PWMDutyPercent(M, 2) = 50, 'pwm percent golden');
  Check(lisa_PWMSet(M, 2, 1000, 65535), 'pwm max ok');
  Check(lisa_PWMDutyPercent(M, 2) = 100, 'pwm 100 percent golden');
  Check(not lisa_PWMSet(M, 2, 1000, 70000), 'pwm duty range fails');
  Check(not lisa_PWMSet(M, 2, 0, 0), 'pwm freq fails');

  Check(lisa_DriveAnalog(M, 4, 1650), 'drive analog ok');
  Check(lisa_AdcReadMv(M, 4, LV) and (LV = 1650), 'adc mv golden');
  Check(lisa_AdcReadU16(M, 4, LV) and (LV = 32767), 'adc half-scale golden');
  Check(lisa_DriveAnalog(M, 4, 3300), 'drive full ok');
  Check(lisa_AdcReadU16(M, 4, LV) and (LV = 65535), 'adc full golden');
  Check(lisa_DriveAnalog(M, 4, 5000), 'drive over ok');
  Check(lisa_AdcReadU16(M, 4, LV) and (LV = 65535), 'adc clamp golden');

  lisa_MachineReset(M);
  Check(lisa_MachineTicksUs(M) = 0, 'reset clock golden');
  Check(lisa_PinModeOf(M, 2, V) and (V = lisa_ModeInput),
    'reset modes golden');
  Check(M.BoardName = 'sim-board-1', 'reset name golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
