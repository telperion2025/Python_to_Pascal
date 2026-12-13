program test_Gc;

{ Console test runner for Gc. Expected values from real
  CPython 3.12 gc probed 2026-12-13 (adapted for the
  documented no-collector model). Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Gc;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  T: TTriple;
  Stats: TGenStatsArray;
  Sentinel: TObject;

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

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

begin
  PassCount := 0;
  FailCount := 0;
  Sentinel := TObject.Create;

  T := GcGetThreshold;
  Check((T.V0 = 700) and (T.V1 = 10) and (T.V2 = 10),
    'default threshold golden');
  GcSetThreshold(10, 20, 30);
  T := GcGetThreshold;
  Check((T.V0 = 10) and (T.V1 = 20) and (T.V2 = 30),
    'set threshold golden');
  GcSetThreshold(5);
  T := GcGetThreshold;
  Check((T.V0 = 5) and (T.V1 = 20) and (T.V2 = 30),
    'set threshold partial golden');
  GcSetThreshold(700, 10, 10);

  T := GcGetCount;
  Check((T.V0 = 0) and (T.V1 = 0) and (T.V2 = 0), 'get_count golden');

  Check(GcIsEnabled, 'enabled golden');
  GcDisable;
  Check(not GcIsEnabled, 'disabled golden');
  GcEnable;
  Check(GcIsEnabled, 'reenabled golden');

  Check(GcCollect = 0, 'collect golden');
  Check(GcCollect(1) = 0, 'collect gen1 golden');
  Stats := GcGetStats;
  Check((Stats[0].Collections = 0) and (Stats[1].Collections = 1) and
    (Stats[2].Collections = 1), 'stats collections golden');
  Check((Stats[0].Collected = 0) and (Stats[0].Uncollectable = 0),
    'stats zeros golden');

  Caught := False; EMsg := ''; EClass := '';
  try GcCollect(3);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'collect bad gen raises golden');
  CheckStr('EGcValueError', EClass, 'collect bad gen class golden');

  Check(GcFreezeCount = 0, 'freeze count0 golden');
  GcFreeze;
  Check(GcFreezeCount = 1, 'freeze count1 golden');
  GcUnfreeze;
  Check(GcFreezeCount = 0, 'unfreeze golden');
  GcUnfreeze;
  Check(GcFreezeCount = 0, 'unfreeze floor golden');

  GcCallbackAppend(Pointer(Sentinel));
  Check(GcCallbacksCount = 1, 'callback append golden');
  GcCallbackRemove(Pointer(Sentinel));
  Check(GcCallbacksCount = 0, 'callback remove golden');
  Caught := False; EMsg := '';
  try GcCallbackRemove(Pointer(Sentinel));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Caught, 'callback remove missing raises golden');
  CheckStr('list.remove(x): x not in list', EMsg,
    'callback remove msg golden');

  Check(GcGetReferentsCount = 0, 'referents golden');
  Check(GcGetReferrersCount = 0, 'referrers golden');
  Check(GcGetObjectsCount = 0, 'objects golden');

  Sentinel.Free;
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
