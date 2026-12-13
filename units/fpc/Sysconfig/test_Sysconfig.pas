program test_Sysconfig;

{ Console test runner for Sysconfig. Structural checks
  plus CPython 3.12 sysconfig semantics probed
  2026-12-13 (platform string format, missing config var
  returns not-found, path keys). Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, Sysconfig, Platform;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg: string;
  Plat: string;
  Map: TSysPathMap;
  V: string;
  Names: TStringArray;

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

  Plat := GetPlatform;
{$ifdef darwin}
  Check(Pos('macosx-', Plat) = 1, 'platform macosx golden');
{$else}
  Check(Pos('linux-', Plat) = 1, 'platform linux golden');
{$endif}
  Check(Pos(PlatformMachine, Plat) > 0, 'platform machine golden');

  Check(GetPrefix <> '', 'prefix golden');
  Map := GetPaths;
  Check(Pos(GetPrefix, Map.Stdlib) = 1, 'stdlib under prefix golden');
  CheckStr(Map.Stdlib, Map.Platstdlib, 'platstdlib golden');
  CheckStr(Map.Stdlib, Map.Purelib, 'purelib golden');
  CheckStr(Map.Stdlib, Map.Platlib, 'platlib golden');
  Check(Pos('/include/', Map.Include) > 0, 'include golden');
  CheckStr(Map.Include, Map.Platinclude, 'platinclude golden');
  Check(Pos('/bin', Map.Scripts) > 0, 'scripts golden');
  CheckStr(GetPrefix, Map.Data, 'data golden');
  CheckStr(Map.Stdlib, GetPath('stdlib'), 'get_path stdlib golden');
  CheckStr(Map.Scripts, GetPath('scripts'), 'get_path scripts golden');
  Caught := False; EMsg := '';
  try GetPath('nope');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Caught, 'get_path bad raises golden');
  CheckStr('unknown path component: nope', EMsg, 'get_path bad msg golden');
  CheckStr('fallback', GetPathOrDefault('nope', 'posix_prefix', 'fallback'),
    'get_path default golden');

  Check(GetConfigVar('VERSION', V), 'config VERSION present golden');
  Check(Pos('.', V) > 0, 'config VERSION dotted golden');
  Check(GetConfigVar('HOST_GNU_TYPE', V) and (V <> ''),
    'config HOST_GNU_TYPE golden');
  Check(GetConfigVar('BUILD_GNU_TYPE', V) and (V <> ''),
    'config BUILD_GNU_TYPE golden');
  Check(GetConfigVar('EXT_SUFFIX', V) and (V = '.so'),
    'config EXT_SUFFIX golden');
  Check(not GetConfigVar('NOPE_XYZ', V), 'config missing golden');

  Names := GetSchemeNames;
  Check(Length(Names) = 4, 'scheme names count golden');
  CheckStr('posix_prefix', Names[0], 'scheme first golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
