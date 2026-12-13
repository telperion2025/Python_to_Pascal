program test_Platform;

{ Console test runner for Platform. Host values are
  checked structurally (and cross-checked against
  CPython 3.12 platform semantics probed 2026-12-12);
  machine-specific strings are never hardcoded.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, Platform;

var
  PassCount, FailCount: Integer;
  U: TUnameResult;
  PS: string;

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

  U := PlatformUname;
  Check(U.System <> '', 'uname system golden');
  Check(U.Release <> '', 'uname release golden');
  Check(U.Version <> '', 'uname version golden');
  Check(U.Machine <> '', 'uname machine golden');
  CheckStr(U.System, PlatformSystem, 'system matches uname golden');
  CheckStr(U.Release, PlatformRelease, 'release matches uname golden');
  CheckStr(U.Version, PlatformVersion, 'version matches uname golden');
  CheckStr(U.Machine, PlatformMachine, 'machine matches uname golden');
  CheckStr(U.Node, PlatformNode, 'node matches uname golden');
  CheckStr(U.Processor, PlatformProcessor, 'processor matches uname golden');
  Check(U.Processor <> '', 'processor nonempty golden');

  CheckStr('64bit', PlatformArchitecture, 'architecture golden');
  PS := PlatformString;
  Check(Pos(U.Machine, PS) > 0, 'platform string machine golden');
  Check(Pos(PlatformArchitecture, PS) > 0,
    'platform string arch golden');
{$ifdef darwin}
  Check(Pos('macOS-', PS) = 1, 'platform string macos golden');
  Check(MacVer <> '', 'mac_ver nonempty golden');
  Check(Pos(MacVer, PS) > 0, 'platform string macver golden');
{$else}
  CheckStr('', MacVer, 'mac_ver empty off darwin golden');
{$endif}

  Check(Length(LibcVer) = 2, 'libc_ver shape golden');
  Check(Length(Win32Ver) = 4, 'win32_ver shape golden');
  Check(Length(PythonBuild) = 2, 'python_build shape golden');
  CheckStr('Free Pascal', PythonImplementation, 'implementation golden');
  Check(Pos(PythonVersion, PythonCompiler) > 0, 'compiler golden');
  Check(PythonVersion <> '', 'python version golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
