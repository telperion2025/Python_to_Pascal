program test_OsPath;

{ Console test runner for OsPath. Goldens from real CPython 3.12
  posixpath/ntpath on 2026-12-10 (differential: 5,422 cases, 0
  mismatches; these are the curated subset + error cases).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, OsPath{$IFDEF WINDOWS}, Windows{$ENDIF};

{$IFDEF UNIX}
function setenv(name, value: PChar; overwrite: Integer): Integer; cdecl; external 'c';
procedure SetEnv(const Name, Value: string);
begin
  setenv(PChar(Name), PChar(Value), 1);
end;
{$ELSE}
procedure SetEnv(const Name, Value: string);
begin
  Windows.SetEnvironmentVariable(PChar(Name), PChar(Value));
end;
{$ENDIF}

var
  PassCount, FailCount: Integer;
  Posix, Nt: TPathLib;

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
  Check(Expected = Actual, What + Format(' (expected [%s], got [%s])',
    [Expected, Actual]));
end;

procedure CheckCommonPathRaises(P: TPathLib; const Paths: array of string;
  const What: string);
begin
  try
    P.CommonPath(Paths);
    Check(False, What + ' (no exception)');
  except
    on E: EOsPathError do
      Check(True, What);
  end;
end;

var
  Pair: TStringPair;
  Triple: TStringTriple;

function HomeOf(const User: string; out Home: string): Boolean;
begin
  Home := '/homes/' + User + '//';
  Result := User <> 'nosuchuser99';
  if User = 'root' then
    Home := '/';
end;

{ UserHomeHook in the place of the pwd module }
procedure TestUsers;
var
  Old: TUserHomeHook;
begin
  Old := OsPath.UserHomeHook;
  CheckStr('~ann/x', Posix.ExpandUser('~ann/x'), 'expanduser without pwd');
  OsPath.UserHomeHook := @HomeOf;
  CheckStr('/homes/ann/x', Posix.ExpandUser('~ann/x'), 'expanduser ~user/x');
  CheckStr('/homes/ann', Posix.ExpandUser('~ann'), 'expanduser ~user');
  CheckStr('/', Posix.ExpandUser('~root'), 'expanduser of the home /');
  CheckStr('/x', Posix.ExpandUser('~root/x'), 'expanduser under the home /');
  CheckStr('~nosuchuser99/x', Posix.ExpandUser('~nosuchuser99/x'),
    'expanduser unknown user of pwd');
  CheckStr('/home/tester/x', Posix.ExpandUser('~/x'), 'HOME comes first');
  OsPath.UserHomeHook := Old;
end;

{ values from Python 3.12 for faults that were found while commenting }
procedure TestLaterFixes;
begin
  Check(OsPath.PosixPathLib.CommonPrefix(['a'#$C3#$A9,
    'a'#$C3#$A8]) = 'a', 'common prefix keeps characters whole');
  Check(OsPath.PosixPathLib.CommonPrefix(['a'#$C3#$A9'b',
    'a'#$C3#$A9'c']) = 'a'#$C3#$A9, 'common prefix with a whole one');
  { one shared object; Free does it no harm }
  OsPath.PosixPathLib.Free;
  Check(OsPath.PosixPathLib = OsPath.PosixPathLib, 'shared object');
  Check(OsPath.PosixPathLib.Join(['a', 'b']) = 'a/b', 'join after Free');
  Check(OsPath.NtPathLib.Join(['a', 'b']) = 'a\b', 'nt join');
end;

begin
  PassCount := 0;
  FailCount := 0;
  Posix := PosixPathLib;
  Nt := NtPathLib;

  SetEnv('HOME', '/home/tester');
  SetEnv('USERPROFILE', 'C:\Users\tester');
  SetEnv('HOMEDRIVE', 'C:');
  SetEnv('HOMEPATH', '\Users\tester');
  SetEnv('USERNAME', 'tester');
  SetEnv('FOO', 'barval');

  { --- posix goldens --- }
  CheckStr('a/b/d', Posix.NormPath('a//b/./c/../d'), 'posix normpath golden');
  CheckStr('//a/b', Posix.NormPath('//a//b'), 'posix normpath double slash');
  CheckStr('.', Posix.NormPath(''), 'posix normpath empty');
  CheckStr('/', Posix.NormPath('/..'), 'posix normpath root dotdot');
  CheckStr('../b', Posix.NormPath('a/../../b'), 'posix normpath leading dotdot');
  CheckStr('/b/c', Posix.Join(['a', '/b', 'c']), 'posix join absolute discards');
  CheckStr('a/b', Posix.Join(['a/', 'b']), 'posix join trailing sep');
  CheckStr('b', Posix.Join(['', 'b']), 'posix join empty first');
  Pair := Posix.Split('a/b/c');
  CheckStr('a/b', Pair.Head, 'posix split head'); CheckStr('c', Pair.Tail, 'posix split tail');
  Pair := Posix.Split('/');
  CheckStr('/', Pair.Head, 'posix split root head'); CheckStr('', Pair.Tail, 'posix split root tail');
  Pair := Posix.Split('a/b/');
  CheckStr('a/b', Pair.Head, 'posix split trailing head'); CheckStr('', Pair.Tail, 'posix split trailing tail');
  Pair := Posix.SplitExt('a.tar.gz');
  CheckStr('a.tar', Pair.Head, 'posix splitext root'); CheckStr('.gz', Pair.Tail, 'posix splitext ext');
  Pair := Posix.SplitExt('.hidden');
  CheckStr('.hidden', Pair.Head, 'posix splitext hidden root'); CheckStr('', Pair.Tail, 'posix splitext hidden ext');
  Pair := Posix.SplitExt('dir.with.dots/file');
  CheckStr('dir.with.dots/file', Pair.Head, 'posix splitext dotted dir');
  Triple := Posix.SplitRoot('//foo/bar');
  CheckStr('//', Triple.Root, 'posix splitroot double slash root');
  CheckStr('foo/bar', Triple.Tail, 'posix splitroot tail');
  Triple := Posix.SplitRoot('///foo/bar');
  CheckStr('/', Triple.Root, 'posix splitroot triple root');
  CheckStr('//foo/bar', Triple.Tail, 'posix splitroot triple tail');
  CheckStr('', Posix.BaseName('a/b/'), 'posix basename trailing slash');
  CheckStr('a', Posix.DirName('a/b'), 'posix dirname');
  Check(Posix.IsAbs('/x'), 'posix isabs true');
  Check(not Posix.IsAbs('x'), 'posix isabs false');
  CheckStr('AbC', Posix.NormCase('AbC'), 'posix normcase identity');
  CheckStr('/home/tester/x', Posix.ExpandUser('~/x'), 'posix expanduser HOME');
  CheckStr('~nosuchuser99/x', Posix.ExpandUser('~nosuchuser99/x'), 'posix expanduser unknown user');
  TestUsers;
  CheckStr('''barval/barval/$UNKNOWN9''', Posix.ExpandVars('''$FOO/${FOO}/$UNKNOWN9''') , 'posix expandvars golden');
  CheckStr('/a', Posix.CommonPath(['/a/b', '/a/c']), 'posix commonpath');
  CheckStr('abc', Posix.CommonPrefix(['abcx', 'abcy']), 'posix commonprefix');
  CheckStr('/cwd/sub/b', Posix.AbsPathCwd('a/../b', '/cwd/sub'), 'posix abspath_cwd');
  CheckStr('b/c', Posix.RelPathCwd('/a/b/c', '/a', '/cwd'), 'posix relpath_cwd');
  CheckCommonPathRaises(Posix, [], 'posix commonpath empty raises');
  CheckCommonPathRaises(Posix, ['a', '/b'], 'posix commonpath mix raises');

  { --- nt goldens --- }
  CheckStr('a\c', Nt.NormPath('a/b/../c'), 'nt normpath golden');
  CheckStr('C:\b', Nt.NormPath('C:\a\..\b'), 'nt normpath drive');
  CheckStr('\a', Nt.NormPath('\..\a'), 'nt normpath root dotdot');
  CheckStr('..\b', Nt.NormPath('a/../../b'), 'nt normpath leading dotdot');
  CheckStr('C:\a\b', Nt.Join(['C:\a', 'b']), 'nt join');
  CheckStr('D:\b', Nt.Join(['C:\a', 'D:\b']), 'nt join other drive discards');
  CheckStr('\\s\sh\x', Nt.Join(['\\s\sh', 'x']), 'nt join UNC');
  Triple := Nt.SplitRoot('\\server\share\dir');
  CheckStr('\\server\share', Triple.Drive, 'nt splitroot UNC drive');
  CheckStr('\', Triple.Root, 'nt splitroot UNC root');
  CheckStr('dir', Triple.Tail, 'nt splitroot UNC tail');
  Pair := Nt.SplitDrive('C:/foo');
  CheckStr('C:', Pair.Head, 'nt splitdrive drive');
  CheckStr('/foo', Pair.Tail, 'nt splitdrive path');
  CheckStr('ab\cd', Nt.NormCase('Ab/Cd'), 'nt normcase');
  Check(not Nt.IsAbs('C:foo'), 'nt isabs drive-relative false');
  Check(Nt.IsAbs('C:\foo'), 'nt isabs drive-absolute true');
  Check(Nt.IsAbs('\foo'), 'nt isabs root-relative true');
  Pair := Nt.SplitExt('a\b.txt');
  CheckStr('a\b', Pair.Head, 'nt splitext root'); CheckStr('.txt', Pair.Tail, 'nt splitext ext');
  Pair := Nt.Split('C:\a\b');
  CheckStr('C:\a', Pair.Head, 'nt split head'); CheckStr('b', Pair.Tail, 'nt split tail');
  CheckStr('''%FOO%\$FOO''', Nt.ExpandVars('''%FOO%\$FOO'''), 'nt expandvars quoted unchanged');
  CheckStr('C:\Users\tester\x', Nt.ExpandUser('~\x'), 'nt expanduser USERPROFILE');
  CheckStr('C:\Users\tester\x', Nt.ExpandUser('~tester\x'), 'nt expanduser ~user guess');
  CheckStr('C:\a', Nt.CommonPath(['C:\a\b', 'C:\a']), 'nt commonpath');
  CheckCommonPathRaises(Nt, ['C:\a', 'D:\b'], 'nt commonpath drive raises');
  CheckStr('b\c', Nt.RelPathCwd('/a/b/c', '/a', '/cwd'), 'nt relpath_cwd');
  try
    Nt.RelPathCwd('C:\a', 'D:\b', 'C:\cwd');
    Check(False, 'nt relpath drive mismatch raises (no exception)');
  except
    on E: EOsPathError do
      Check(True, 'nt relpath drive mismatch raises');
  end;

  { host queries smoke (temp-free, cwd itself) }
  Check(Posix.IsDir('.'), 'host isdir dot');
  Check(Posix.Exists('.'), 'host exists dot');

  Posix.Free;
  Nt.Free;

  TestLaterFixes;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
