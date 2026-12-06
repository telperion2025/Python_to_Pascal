program test_tp_machinex;

{ Console test runner for the tp_machinex unit (Turbo Pascal).
  Goldens mirror the FPC MachineX unit tests.
  Build: fpc test_tp_machinex.pas
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_machinex;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  M: tp_Machine;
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

  Check(tp_MachineInit(M, 8, 'sim-board-1'), 'init ok');
  Check(M.BoardName = 'sim-board-1', 'board name golden');
  Check(tp_MachinePinCount(M) = 8, 'pin count golden');
  Check(tp_MachineTicksMs(M) = 0, 'ticks zero golden');
  Check(tp_PinRead(M, 3, V) and (V = 0), 'default low golden');
  Check(tp_PinModeOf(M, 3, V) and (V = tp_ModeInput),
    'default input golden');

  Check(tp_PinInit(M, 2, tp_ModeOutput, tp_PullNone, 0), 'pin out ok');
  Check(tp_PinWrite(M, 2, 1), 'write high ok');
  Check(tp_PinRead(M, 2, V) and (V = 1), 'read high golden');
  Check(tp_PinWrite(M, 2, 7), 'write nonzero ok');
  Check(tp_PinRead(M, 2, V) and (V = 1), 'nonzero normalised golden');
  Check(tp_PinToggle(M, 2), 'toggle ok');
  Check(tp_PinRead(M, 2, V) and (V = 0), 'toggle golden');
  Check(tp_PinToggle(M, 2), 'toggle again ok');
  Check(tp_PinRead(M, 2, V) and (V = 1), 'toggle again golden');

  Check(tp_PinInit(M, 4, tp_ModeInput, tp_PullUp, 1), 'pin in ok');
  Check(tp_DriveInput(M, 4, 0), 'drive low ok');
  Check(tp_PinRead(M, 4, V) and (V = 0), 'drive low golden');
  Check(tp_DriveInput(M, 4, 5), 'drive high ok');
  Check(tp_PinRead(M, 4, V) and (V = 1), 'drive normalised golden');

  Check(not tp_PinWrite(M, 4, 1), 'write input fails');
  Check(tp_LastError = tp_MEerrMode, 'write input error code');
  Check(not tp_DriveInput(M, 2, 0), 'drive output fails');
  Check(not tp_PinRead(M, 99, V), 'pin range fails');
  Check(tp_LastError = tp_MEerrRange, 'pin range error code');
  Check(not tp_MachineInit(M, 0, 'bad'), 'zero pins fails');

  Check(tp_PinInit(M, 5, tp_ModeOpenDrain, tp_PullNone, 1),
    'open drain init ok');
  Check(tp_PinWrite(M, 5, 0), 'open drain write ok');
  Check(tp_PinRead(M, 5, V) and (V = 0), 'open drain golden');

  Check(tp_MachineSleepMs(M, 1500), 'sleep ms ok');
  Check(tp_MachineTicksMs(M) = 1500, 'ticks ms golden');
  Check(tp_MachineTicksUs(M) = 1500000, 'ticks us golden');
  Check(tp_MachineSleepUs(M, 250), 'sleep us ok');
  Check(tp_MachineTicksUs(M) = 1500250, 'ticks us 2 golden');
  Check(not tp_MachineSleepMs(M, -1), 'negative sleep fails');

  Check(tp_PWMSet(M, 2, 1000, 32768), 'pwm set ok');
  Check(tp_PWMFreq(M, 2, LV) and (LV = 1000), 'pwm freq golden');
  Check(tp_PWMDutyU16(M, 2, LV) and (LV = 32768), 'pwm duty golden');
  Check(tp_PWMDutyPercent(M, 2) = 50, 'pwm percent golden');
  Check(tp_PWMSet(M, 2, 1000, 65535), 'pwm max ok');
  Check(tp_PWMDutyPercent(M, 2) = 100, 'pwm 100 percent golden');
  Check(not tp_PWMSet(M, 2, 1000, 70000), 'pwm duty range fails');
  Check(not tp_PWMSet(M, 2, 0, 0), 'pwm freq fails');

  Check(tp_DriveAnalog(M, 4, 1650), 'drive analog ok');
  Check(tp_AdcReadMv(M, 4, LV) and (LV = 1650), 'adc mv golden');
  Check(tp_AdcReadU16(M, 4, LV) and (LV = 32767), 'adc half-scale golden');
  Check(tp_DriveAnalog(M, 4, 3300), 'drive full ok');
  Check(tp_AdcReadU16(M, 4, LV) and (LV = 65535), 'adc full golden');
  Check(tp_DriveAnalog(M, 4, 5000), 'drive over ok');
  Check(tp_AdcReadU16(M, 4, LV) and (LV = 65535), 'adc clamp golden');

  tp_MachineReset(M);
  Check(tp_MachineTicksUs(M) = 0, 'reset clock golden');
  Check(tp_PinModeOf(M, 2, V) and (V = tp_ModeInput),
    'reset modes golden');
  Check(M.BoardName = 'sim-board-1', 'reset name golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
