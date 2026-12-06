program test_mac_machinex;

{ Console test runner for the mac_machinex unit (Macintosh Pascal).
  Goldens mirror the FPC MachineX unit tests.
  Build: fpc test_mac_machinex.pas
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_machinex;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  M: mac_Machine;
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

  Check(mac_MachineInit(M, 8, 'sim-board-1'), 'init ok');
  Check(M.BoardName = 'sim-board-1', 'board name golden');
  Check(mac_MachinePinCount(M) = 8, 'pin count golden');
  Check(mac_MachineTicksMs(M) = 0, 'ticks zero golden');
  Check(mac_PinRead(M, 3, V) and (V = 0), 'default low golden');
  Check(mac_PinModeOf(M, 3, V) and (V = mac_ModeInput),
    'default input golden');

  Check(mac_PinInit(M, 2, mac_ModeOutput, mac_PullNone, 0), 'pin out ok');
  Check(mac_PinWrite(M, 2, 1), 'write high ok');
  Check(mac_PinRead(M, 2, V) and (V = 1), 'read high golden');
  Check(mac_PinWrite(M, 2, 7), 'write nonzero ok');
  Check(mac_PinRead(M, 2, V) and (V = 1), 'nonzero normalised golden');
  Check(mac_PinToggle(M, 2), 'toggle ok');
  Check(mac_PinRead(M, 2, V) and (V = 0), 'toggle golden');
  Check(mac_PinToggle(M, 2), 'toggle again ok');
  Check(mac_PinRead(M, 2, V) and (V = 1), 'toggle again golden');

  Check(mac_PinInit(M, 4, mac_ModeInput, mac_PullUp, 1), 'pin in ok');
  Check(mac_DriveInput(M, 4, 0), 'drive low ok');
  Check(mac_PinRead(M, 4, V) and (V = 0), 'drive low golden');
  Check(mac_DriveInput(M, 4, 5), 'drive high ok');
  Check(mac_PinRead(M, 4, V) and (V = 1), 'drive normalised golden');

  Check(not mac_PinWrite(M, 4, 1), 'write input fails');
  Check(mac_LastError = mac_MEerrMode, 'write input error code');
  Check(not mac_DriveInput(M, 2, 0), 'drive output fails');
  Check(not mac_PinRead(M, 99, V), 'pin range fails');
  Check(mac_LastError = mac_MEerrRange, 'pin range error code');
  Check(not mac_MachineInit(M, 0, 'bad'), 'zero pins fails');

  Check(mac_PinInit(M, 5, mac_ModeOpenDrain, mac_PullNone, 1),
    'open drain init ok');
  Check(mac_PinWrite(M, 5, 0), 'open drain write ok');
  Check(mac_PinRead(M, 5, V) and (V = 0), 'open drain golden');

  Check(mac_MachineSleepMs(M, 1500), 'sleep ms ok');
  Check(mac_MachineTicksMs(M) = 1500, 'ticks ms golden');
  Check(mac_MachineTicksUs(M) = 1500000, 'ticks us golden');
  Check(mac_MachineSleepUs(M, 250), 'sleep us ok');
  Check(mac_MachineTicksUs(M) = 1500250, 'ticks us 2 golden');
  Check(not mac_MachineSleepMs(M, -1), 'negative sleep fails');

  Check(mac_PWMSet(M, 2, 1000, 32768), 'pwm set ok');
  Check(mac_PWMFreq(M, 2, LV) and (LV = 1000), 'pwm freq golden');
  Check(mac_PWMDutyU16(M, 2, LV) and (LV = 32768), 'pwm duty golden');
  Check(mac_PWMDutyPercent(M, 2) = 50, 'pwm percent golden');
  Check(mac_PWMSet(M, 2, 1000, 65535), 'pwm max ok');
  Check(mac_PWMDutyPercent(M, 2) = 100, 'pwm 100 percent golden');
  Check(not mac_PWMSet(M, 2, 1000, 70000), 'pwm duty range fails');
  Check(not mac_PWMSet(M, 2, 0, 0), 'pwm freq fails');

  Check(mac_DriveAnalog(M, 4, 1650), 'drive analog ok');
  Check(mac_AdcReadMv(M, 4, LV) and (LV = 1650), 'adc mv golden');
  Check(mac_AdcReadU16(M, 4, LV) and (LV = 32767), 'adc half-scale golden');
  Check(mac_DriveAnalog(M, 4, 3300), 'drive full ok');
  Check(mac_AdcReadU16(M, 4, LV) and (LV = 65535), 'adc full golden');
  Check(mac_DriveAnalog(M, 4, 5000), 'drive over ok');
  Check(mac_AdcReadU16(M, 4, LV) and (LV = 65535), 'adc clamp golden');

  mac_MachineReset(M);
  Check(mac_MachineTicksUs(M) = 0, 'reset clock golden');
  Check(mac_PinModeOf(M, 2, V) and (V = mac_ModeInput),
    'reset modes golden');
  Check(M.BoardName = 'sim-board-1', 'reset name golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
