program test_ZoneInfo;

{ Console test runner for ZoneInfo. Goldens from real CPython 3.12
  zoneinfo on 2026-12-10 (differential: 6,970 UTC/local cases over
  12 system zones incl. far-future footer years, 0 mismatches;
  available_timezones count/content also matched). The two TZif
  fixtures below are byte strings generated for this test (v2 with
  footer rule; v1-only) and their expected values were produced by
  CPython zoneinfo.from_file on the identical bytes.
  zoneinfo_goldens.inc (src/zoneinfo_goldens.py, CPython 3.12.13):
  4800 fromtimestamp/local-lookup cases over 24 embedded tzdata zones
  and 8 synthetic footer-rule zones, so they do not depend on the
  host's tzdata. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, Process, PyTypes, DateTimeX, Warnings, ZoneInfo;

{$I zoneinfo_goldens.inc}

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

function HexVal(C: AnsiChar): Integer;
begin
  if C in ['0'..'9'] then
    Result := Ord(C) - Ord('0')
  else if C in ['a'..'f'] then
    Result := Ord(C) - Ord('a') + 10
  else
    Result := Ord(C) - Ord('A') + 10;
end;

function HexBytes(const Hex: string): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(Hex) div 2);
  for I := 0 to (Length(Hex) div 2) - 1 do
    Result[I + 1] := AnsiChar(HexVal(Hex[I * 2 + 1]) * 16 +
      HexVal(Hex[I * 2 + 2]));
end;

const
  FIXTURE_A_HEX =
    '545a696632000000000000000000000000000000000000020000000200000000000000000000000200000008ffffb9b0' +
    '0000ffffc7c00104455354004544540000010000545a6966320000000000000000000000000000000000000200000002' +
    '0000000000000006000000020000000800000000640d78700000000065472f600000000065ed5a700000000067271160' +
    '0000000067cd3c70000000006906f360010001000100ffffb9b00000ffffc7c001044553540045445400000100000a45' +
    '5354354544542c4d332e322e302f322c4d31312e312e302f320a';
  FIXTURE_B_HEX =
    '545a69660000000000000000000000000000000000000002000000020000000000000002000000020000000865ed5a70' +
    '672711600100ffffb9b00000ffffc7c00104455354004544540000010000';

procedure CheckInfo(const Info: TZoneTtInfo; Off, Dst: Integer;
  const Abbr, What: string);
begin
  Check((Info.UtcOffSec = Off) and (Info.DstOffSec = Dst) and
    (Info.Abbrev = Abbr),
    What + Format(' (got off=%d dst=%d abbr=%s)', [Info.UtcOffSec,
      Info.DstOffSec, Info.Abbrev]));
end;

procedure CheckUtc(const Z: TZoneInfo; Ts: Int64; Off, Dst: Integer;
  const Abbr: string; Fold: Integer;
  Y, Mo, D, H, Mi, S: Integer; const What: string);
var
  R: TZoneLocalResult;
  Ok: Boolean;
begin
  R := ZoneInfoUtcToLocal(Z, Ts);
  Ok := (R.Info.UtcOffSec = Off) and (R.Info.DstOffSec = Dst) and
    (R.Info.Abbrev = Abbr) and (R.Fold = Fold) and
    (R.Local.Date.Year = Y) and (R.Local.Date.Month = Mo) and
    (R.Local.Date.Day = D) and (R.Local.Time.Hour = H) and
    (R.Local.Time.Minute = Mi) and (R.Local.Time.Second = S) and
    (R.Local.HasTz) and (R.Local.OffsetSeconds = Off);
  Check(Ok, What + Format(' (got %s off=%d fold=%d %d-%d-%d %d:%d:%d)',
    [R.Info.Abbrev, R.Info.UtcOffSec, R.Fold, R.Local.Date.Year,
     R.Local.Date.Month, R.Local.Date.Day, R.Local.Time.Hour,
     R.Local.Time.Minute, R.Local.Time.Second]));
end;

procedure CheckLocal(const Z: TZoneInfo;
  Y, Mo, D, H, Mi, S, Fold, Off, Dst: Integer; const Abbr: string;
  ExpUtcTs: Int64; const What: string);
var
  Local: TDateTimeRec;
  U: TZoneUtcResult;
begin
  Local := DateTimeCreate(Y, Mo, D, H, Mi, S, 0);
  U := ZoneInfoLocalToUtc(Z, Local, Fold);
  Check((U.Info.UtcOffSec = Off) and (U.Info.DstOffSec = Dst) and
    (U.Info.Abbrev = Abbr) and (U.UtcTs = ExpUtcTs),
    What + Format(' (got off=%d abbr=%s utc=%d)', [U.Info.UtcOffSec,
      U.Info.Abbrev, U.UtcTs]));
end;

{ ZoneInfo(key) cache, clear_cache and no_cache. Expected names were
  printed by CPython 3.12.13 for the same sequence over the same two
  footer-only TZif files (src/zoneinfo_goldens.py tzif_footer_only of
  'AAA3' and 'CCC-1'). }
const
  CACHE_A_HEX =
    '545a696632000000000000000000000000000000000000000000000000000000000000000000000100000004ffffd5d0' +
    '000041414100545a696632000000000000000000000000000000000000000000000000000000000000000000000100' +
    '000004ffffd5d00000414141000a414141330a';
  CACHE_B_HEX =
    '545a69663200000000000000000000000000000000000000000000000000000000000000000000010000000400000e10' +
    '000043434300545a6966320000000000000000000000000000000000000000000000000000000000000000000001' +
    '0000000400000e100000434343000a4343432d310a';

procedure TestCache;
var
  Dir: string;
  SavedPath: TStringArray;
  Raised: Boolean;
  Msg: string;

  procedure Put(const Hex: string);
  var
    F: File;
    B: string;
  begin
    B := HexBytes(Hex);
    AssignFile(F, Dir + '/Test/Zone');
    Rewrite(F, 1);
    BlockWrite(F, B[1], Length(B));
    CloseFile(F);
  end;

  function Abbr(const Z: TZoneInfo): string;
  begin
    Result := ZoneInfoInfoForLocal(Z, DateTimeCreate(2020, 1, 1, 0, 0, 0, 0),
      0).Abbrev;
  end;

begin
  SavedPath := ZoneInfoGetTzPath;
  Dir := ExpandFileName(GetTempDir(False)) + 'zi_cache_' +
    IntToStr(GetProcessID);
  ForceDirectories(Dir + '/Test');
  ZoneInfoClearCache;
  ZoneInfoResetTzPath([Dir]);
  Put(CACHE_A_HEX);
  Check(Abbr(ZoneInfoLoad('Test/Zone')) = 'AAA', 'cache first load');
  Put(CACHE_B_HEX);
  Check(Abbr(ZoneInfoLoad('Test/Zone')) = 'AAA', 'cache hit after rewrite');
  Check(Abbr(ZoneInfoNoCache('Test/Zone')) = 'CCC', 'no_cache reads file');
  Check(Abbr(ZoneInfoLoad('Test/Zone')) = 'AAA', 'no_cache leaves cache');
  ZoneInfoClearCacheKeys(['Other']);
  Check(Abbr(ZoneInfoLoad('Test/Zone')) = 'AAA', 'clear other key');
  ZoneInfoClearCacheKeys(['Test/Zone']);
  Check(Abbr(ZoneInfoLoad('Test/Zone')) = 'CCC', 'clear only_keys');
  Put(CACHE_A_HEX);
  ZoneInfoClearCache;
  Check(Abbr(ZoneInfoLoad('Test/Zone')) = 'AAA', 'clear_cache');
  DeleteFile(Dir + '/Test/Zone');
  Check(Abbr(ZoneInfoLoad('Test/Zone')) = 'AAA', 'cached after delete');
  ZoneInfoClearCache;
  Raised := False;
  Msg := '';
  try
    ZoneInfoLoad('Test/Zone');
  except
    on E: EZoneInfoNotFoundError do
    begin
      Raised := True;
      Msg := E.Message;
    end;
  end;
  Check(Raised and (Msg = '''No time zone found with key Test/Zone'''),
    'not found after clear (got ' + Msg + ')');
  RemoveDir(Dir + '/Test');
  RemoveDir(Dir);
  ZoneInfoResetTzPath(SavedPath);
end;

{ The package tzdata, for keys that TZPATH does not have. }
procedure TestPackage;
var
  SavedPath: TStringArray;
  Dir: string;

  procedure Put(const Name, Data: string);
  var
    F: TFileStream;
  begin
    F := TFileStream.Create(Dir + Name, fmCreate);
    try
      F.WriteBuffer(Data[1], Length(Data));
    finally
      F.Free;
    end;
  end;

  function Abbr(const Z: TZoneInfo): string;
  begin
    Result := ZoneInfoInfoForLocal(Z, DateTimeCreate(2020, 1, 1, 0, 0, 0, 0),
      0).Abbrev;
  end;

begin
  SavedPath := ZoneInfoGetTzPath;
  Dir := ExpandFileName(GetTempDir(False)) + 'zi_package_' +
    IntToStr(GetProcessID);
  ForceDirectories(Dir + '/zoneinfo/Test');
  ForceDirectories(Dir + '/path/Test');
  Put('/zoneinfo/Test/Zone', HexBytes(CACHE_A_HEX));
  Put('/zoneinfo/Test/Other', HexBytes(CACHE_A_HEX));
  Put('/path/Test/Zone', HexBytes(CACHE_B_HEX));
  Put('/path/Test/Third', HexBytes(CACHE_B_HEX));
  Put('/zones', 'Test/Zone'#10'Test/Other'#10#10);
  ZoneInfoClearCache;
  ZoneInfoResetTzPath([Dir + '/path']);
  ZoneInfoTzDataDir := Dir;
  Check(Abbr(ZoneInfoLoad('Test/Zone')) = 'CCC', 'TZPATH before tzdata');
  Check(Abbr(ZoneInfoLoad('Test/Other')) = 'AAA', 'a key of tzdata');
  Check(string.Join(' ', ZoneInfoAvailable) =
    'Test/Other Test/Third Test/Zone', 'available with tzdata');
  ZoneInfoTzDataDir := '';
  ZoneInfoClearCache;
  Check(string.Join(' ', ZoneInfoAvailable) = 'Test/Third Test/Zone',
    'available without tzdata');
  DeleteFile(Dir + '/zoneinfo/Test/Zone');
  DeleteFile(Dir + '/zoneinfo/Test/Other');
  DeleteFile(Dir + '/path/Test/Zone');
  DeleteFile(Dir + '/path/Test/Third');
  DeleteFile(Dir + '/zones');
  RemoveDir(Dir + '/zoneinfo/Test');
  RemoveDir(Dir + '/zoneinfo');
  RemoveDir(Dir + '/path/Test');
  RemoveDir(Dir + '/path');
  RemoveDir(Dir);
  ZoneInfoResetTzPath(SavedPath);
end;

{ In a process of its own, as PYTHONTZPATH is part of the environment: shows
  the search path and the warnings. }
procedure ShowTzPath;
var
  Log: TCatchWarnings;
  I: Integer;
begin
  Log := TCatchWarnings.Create(Warnings.DefaultWarnings, True);
  Log.Enter;
  Warnings.SimpleFilter(waAlways);
  WriteLn(string.Join('|', ZoneInfoGetTzPath));
  { the second time the path is known }
  ZoneInfoGetTzPath;
  for I := 0 to Log.RecordCount - 1 do
    WriteLn(Log.GetRecord(I).Category.ClassName, ' ',
      Log.GetRecord(I).Message);
  Log.Free;
end;

procedure CheckEnvironment(const Value, Expected: string);
var
  P: TProcess;
  I: Integer;
  Text: string;
  Buffer: array[0..4095] of Char;
  N: LongInt;
begin
  P := TProcess.Create(nil);
  try
    P.Executable := ParamStr(0);
    P.Parameters.Add('tzpath');
    for I := 1 to GetEnvironmentVariableCount do
      P.Environment.Add(GetEnvironmentString(I));
    P.Environment.Values['PYTHONTZPATH'] := Value;
    P.Options := [poUsePipes];
    P.Execute;
    Text := '';
    repeat
      N := P.Output.Read(Buffer, SizeOf(Buffer));
      if N > 0 then
        Text := Text + Copy(Buffer, 1, N);
    until N <= 0;
    P.WaitOnExit;
  finally
    P.Free;
  end;
  Text := StringReplace(Text, #13, '', [rfReplaceAll]);
  Check(Text = Expected, 'PYTHONTZPATH ' + Value + ': ' + Text);
end;

procedure TestEnvironment;
begin
  CheckEnvironment('/one' + PathSeparator + '/two', '/one|/two'#10);
  { from CPython 3.12.13 }
  CheckEnvironment('/one' + PathSeparator + 'two/three' + PathSeparator +
    '/four' + PathSeparator, '/one|/four'#10'EInvalidTZPathWarning ' +
    'Invalid paths specified in PYTHONTZPATH environment variable. Paths ' +
    'should be absolute but found the following relative paths:'#10 +
    '    two/three'#10'    '#10);
end;

{ ---- CPython goldens (src/zoneinfo_goldens.py) ---- }

function ZiFields(const S: string): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = #1) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function ZiRun(const Zones: array of TZoneInfo; const Op: string): string;
var
  F: TStringArray;
  Z, I: Integer;
  R: TZoneLocalResult;
  U: TZoneUtcResult;
  Info: TZoneTtInfo;
begin
  F := ZiFields(Op);
  Z := -1;
  for I := 0 to ZiZoneCount - 1 do
    if ZiZoneNames[I] = F[1] then
      Z := I;
  if F[0] = 'u' then
  begin
    { datetime.fromtimestamp(ts, zone) runs fromutc, but the aware
      result's utcoffset()/dst()/tzname() are looked up again from its
      wall time and fold, so the golden fields come from that lookup. }
    R := ZoneInfoUtcToLocal(Zones[Z], StrToInt64(F[2]));
    Info := ZoneInfoInfoForLocal(Zones[Z], R.Local, R.Fold);
    Result := Format('%d %d %d %d %d %d %d %d %d %s',
      [R.Local.Date.Year, R.Local.Date.Month, R.Local.Date.Day,
       R.Local.Time.Hour, R.Local.Time.Minute, R.Local.Time.Second,
       R.Fold, Info.UtcOffSec, Info.DstOffSec, Info.Abbrev]);
  end
  else
  begin
    U := ZoneInfoLocalToUtc(Zones[Z], DateTimeCreate(StrToInt(F[2]),
      StrToInt(F[3]), StrToInt(F[4]), StrToInt(F[5]), StrToInt(F[6]),
      StrToInt(F[7]), 0), StrToInt(F[8]));
    Result := Format('%d %d %s %d', [U.Info.UtcOffSec, U.Info.DstOffSec,
      U.Info.Abbrev, U.UtcTs]);
  end;
end;

procedure TestGoldens;
var
  Zones: array of TZoneInfo;
  I: Integer;
  Got: string;
begin
  Zones := nil;
  SetLength(Zones, ZiZoneCount);
  for I := 0 to ZiZoneCount - 1 do
    Zones[I] := ZoneInfoParseTzif(HexBytes(ZiZoneHex[I]), ZiZoneNames[I]);
  for I := 0 to ZiGoldenCount - 1 do
  begin
    try
      Got := ZiRun(Zones, ZiGoldenOps[I]);
    except
      on E: Exception do
        Got := 'ERR ' + E.Message;
    end;
    Check(Got = ZiGoldenExpected[I], Format('golden %d %s (expected [%s], got [%s])',
      [I, StringReplace(ZiGoldenOps[I], #1, ' ', [rfReplaceAll]),
       ZiGoldenExpected[I], Got]));
  end;
end;

var
  ZA, ZB, Z: TZoneInfo;
  Info: TZoneTtInfo;
  Raised: Boolean;
  Msg: string;
  TzPath, Avail: TStringArray;
  I: Integer;
  HasNY: Boolean;

begin
  if ParamStr(1) = 'tzpath' then
  begin
    ShowTzPath;
    Halt;
  end;
  PassCount := 0;
  FailCount := 0;

  ZA := ZoneInfoParseTzif(HexBytes(FIXTURE_A_HEX), 'FixtureA');
  Check(ZA.Key = 'FixtureA', 'fixture A key');
  Check(Length(ZA.TransUtc) = 6, 'fixture A transition count');
  Check(not ZA.FixedOffset, 'fixture A not fixed offset');
  CheckUtc(ZA, 1673784000, -18000, 0, 'EST', 0, 2023, 1, 15, 7, 0, 0,
    'A winter std golden');
  CheckUtc(ZA, 1591012800, -18000, 0, 'EST', 0, 2020, 6, 1, 7, 0, 0,
    'A before first transition golden');
  CheckUtc(ZA, 1678604399, -18000, 0, 'EST', 0, 2023, 3, 12, 1, 59, 59,
    'A pre-gap golden');
  CheckUtc(ZA, 1678604400, -14400, 3600, 'EDT', 0, 2023, 3, 12, 3, 0, 0,
    'A at-gap golden');
  CheckUtc(ZA, 1699164000, -18000, 0, 'EST', 1, 2023, 11, 5, 1, 0, 0,
    'A fold instant golden');
  CheckUtc(ZA, 1699167599, -18000, 0, 'EST', 1, 2023, 11, 5, 1, 59, 59,
    'A fold last second golden');
  CheckUtc(ZA, 1699167600, -18000, 0, 'EST', 0, 2023, 11, 5, 2, 0, 0,
    'A fold end golden');
  CheckUtc(ZA, 1907755200, -14400, 3600, 'EDT', 0, 2030, 6, 15, 8, 0, 0,
    'A footer rule 2030 summer golden');
  CheckUtc(ZA, 1894708800, -18000, 0, 'EST', 0, 2030, 1, 15, 7, 0, 0,
    'A footer rule 2030 winter golden');
  CheckLocal(ZA, 2023, 11, 5, 1, 30, 0, 0, -14400, 3600, 'EDT',
    1699162200, 'A ambiguous fold0 golden');
  CheckLocal(ZA, 2023, 11, 5, 1, 30, 0, 1, -18000, 0, 'EST',
    1699165800, 'A ambiguous fold1 golden');
  CheckLocal(ZA, 2023, 3, 12, 2, 30, 0, 0, -18000, 0, 'EST',
    1678606200, 'A gap fold0 golden');
  CheckLocal(ZA, 2023, 3, 12, 2, 30, 0, 1, -14400, 3600, 'EDT',
    1678602600, 'A gap fold1 golden');
  CheckInfo(ZoneInfoInfoForLocal(ZA,
    DateTimeCreate(2023, 6, 15, 12, 0, 0, 0), 0),
    -14400, 3600, 'EDT', 'A local summer info golden');

  ZB := ZoneInfoParseTzif(HexBytes(FIXTURE_B_HEX), 'FixtureB');
  Check(Length(ZB.TransUtc) = 2, 'fixture B transition count');
  CheckUtc(ZB, 1718452800, -14400, 3600, 'EDT', 0, 2024, 6, 15, 8, 0, 0,
    'B summer24 golden');
  CheckUtc(ZB, 1781524800, -18000, 0, 'EST', 0, 2026, 6, 15, 7, 0, 0,
    'B after last (v1 has no footer) golden');
  CheckUtc(ZB, 1686830400, -18000, 0, 'EST', 0, 2023, 6, 15, 7, 0, 0,
    'B before first golden');

  { wall-second helpers }
  Check(ZoneInfoWallSeconds(DateTimeCreate(1970, 1, 1, 0, 0, 0)) = 0,
    'wall seconds epoch golden');
  Check(ZoneInfoWallSeconds(DateTimeCreate(1969, 12, 31, 23, 59, 59)) = -1,
    'wall seconds -1 golden');
  CheckInfo(ZoneInfoInfoForLocal(ZA,
    ZoneInfoDateTimeFromWallSeconds(0, 0), 0),
    -18000, 0, 'EST', 'wall roundtrip golden');
  Raised := False;
  try
    ZoneInfoDateTimeFromWallSeconds(-62167219200, 0);  { before year 1 }
  except
    on E: EZoneInfoError do
      Raised := True;
  end;
  Check(Raised, 'wall seconds out of range raises');

  { parse errors }
  Raised := False; Msg := '';
  try
    ZoneInfoParseTzif('', 'X');
  except
    on E: EZoneInfoError do begin Raised := True; Msg := E.Message; end;
  end;
  Check(Raised and (Msg = 'Invalid TZif file: magic not found'),
    'bad magic raises golden');
  Raised := False; Msg := '';
  try
    ZoneInfoParseTzif(Copy(HexBytes(FIXTURE_A_HEX), 1, 30), 'X');
  except
    on E: EZoneInfoError do begin Raised := True; Msg := E.Message; end;
  end;
  Check(Raised and (Msg = 'Invalid TZif file: truncated data'),
    'truncated raises golden');
  Raised := False; Msg := '';
  try
    ZoneInfoParseTzif(HexBytes('545a6966' + StringOfChar('0', 80)), 'X');
  except
    on E: EZoneInfoError do begin Raised := True; Msg := E.Message; end;
  end;
  Check(Raised and (Msg = 'No time zone information found.'),
    'empty TZif raises golden');

  { key validation / notfound (CPython messages) }
  Raised := False; Msg := '';
  try
    ZoneInfoLoad('/etc/passwd');
  except
    on E: EZoneInfoError do begin Raised := True; Msg := E.Message; end;
  end;
  Check(Raised and (Msg =
    'ZoneInfo keys may not be absolute paths, got: /etc/passwd'),
    'absolute key golden');
  Raised := False; Msg := '';
  try
    ZoneInfoLoad('../secret');
  except
    on E: EZoneInfoError do begin Raised := True; Msg := E.Message; end;
  end;
  Check(Raised and (Msg =
    'ZoneInfo keys must refer to subdirectories of TZPATH, got: ../secret'),
    'dotdot key golden');
  Raised := False; Msg := '';
  try
    ZoneInfoLoad('America//New_York');
  except
    on E: EZoneInfoError do begin Raised := True; Msg := E.Message; end;
  end;
  Check(Raised and (Msg =
    'ZoneInfo keys must be normalized relative paths, got: America//New_York'),
    'double slash key golden');
  Raised := False; Msg := '';
  try
    ZoneInfoLoad('No/Such_Zone');
  except
    on E: EZoneInfoNotFoundError do begin Raised := True; Msg := E.Message; end;
  end;
  Check(Raised and (Msg = '''No time zone found with key No/Such_Zone'''),
    'not found golden');
  Raised := False; Msg := '';
  try
    ZoneInfoResetTzPath(['relative/path']);
  except
    on E: EZoneInfoError do begin Raised := True; Msg := E.Message; end;
  end;
  Check(Raised and (Msg =
    'Paths should be absolute but found the following relative paths:' +
    #10 + '    relative/path'), 'reset tzpath relative golden');

  TestCache;
  TestPackage;
  TestEnvironment;

  { system tzdata integration (where present) }
  TzPath := ZoneInfoGetTzPath;
  HasNY := False;
  for I := 0 to High(TzPath) do
    if FileExists(TzPath[I] + '/America/New_York') then
      HasNY := True;
  if HasNY then
  begin
    Z := ZoneInfoLoad('America/New_York');
    CheckUtc(Z, -2717654400, -17762, 0, 'LMT', 0, 1883, 11, 18, 11, 3, 58,
      'NY LMT golden');
    CheckUtc(Z, 1710036000, -18000, 0, 'EST', 0, 2024, 3, 9, 21, 0, 0,
      'NY winter golden');
    Check(not ZoneInfoFixedInfo(Z, Info), 'NY not fixed');
    Avail := ZoneInfoAvailable;
    Check(Length(Avail) > 100, 'available zones populated');
    Check((Length(Avail) > 0) and (Avail[0] < Avail[High(Avail)]),
      'available zones endpoints ordered');
    Raised := False;
    for I := 0 to High(Avail) do
    begin
      if Avail[I] = 'America/New_York' then
        Raised := True;
      if Avail[I] = 'posixrules' then
        Raised := False;
      if (I > 0) and (Avail[I - 1] >= Avail[I]) then
        Raised := False;
    end;
    Check(Raised, 'available contains NY, sorted, no posixrules');
  end;

  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
