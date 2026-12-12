program test_NtUrl2Path;

{ Console test runner for NtUrl2Path. Expected values from
  real CPython 3.12 nturl2path output probed 2026-12-12.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, NtUrl2Path;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;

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

procedure ExpectUrlErr(const U, ExpMsg: string);
begin
  Caught := False; EMsg := ''; EClass := '';
  try Url2Pathname(U);
  except on E: Exception do
    begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end;
  end;
  Check(Caught, 'url2pathname ' + U + ' raises');
  CheckStr('ENtUrl2PathError', EClass, 'url2pathname ' + U + ' class');
  CheckStr(ExpMsg, EMsg, 'url2pathname ' + U + ' msg');
end;

procedure ExpectPathErr(const P, ExpMsg: string);
begin
  Caught := False; EMsg := ''; EClass := '';
  try Pathname2Url(P);
  except on E: Exception do
    begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end;
  end;
  Check(Caught, 'pathname2url ' + P + ' raises');
  CheckStr('ENtUrl2PathError', EClass, 'pathname2url ' + P + ' class');
  CheckStr(ExpMsg, EMsg, 'pathname2url ' + P + ' msg');
end;

begin
  PassCount := 0;
  FailCount := 0;

  { url2pathname goldens (CPython 3.12 probed) }
  CheckStr('C:\foo\bar\spam.foo',
    Url2Pathname('///C|/foo/bar/spam.foo'), 'url2pathname ///C|');
  CheckStr('C:\foo\bar\spam.foo',
    Url2Pathname('///C:/foo/bar/spam.foo'), 'url2pathname ///C:');
  CheckStr('C:\foo', Url2Pathname('C|/foo'), 'url2pathname C|');
  CheckStr('C:\foo', Url2Pathname('//localhost/C|/foo'),
    'url2pathname localhost');
  CheckStr('C:\foo bar\baz', Url2Pathname('///C|/foo%20bar/baz'),
    'url2pathname quoted');
  CheckStr('\foo\bar', Url2Pathname('/foo/bar'), 'url2pathname abs');
  CheckStr('foo\bar', Url2Pathname('foo/bar'), 'url2pathname rel');
  CheckStr('\file.txt', Url2Pathname('///file.txt'), 'url2pathname file');
  CheckStr('\\UNC\share\file', Url2Pathname('//UNC/share/file'),
    'url2pathname unc');
  CheckStr('B:\foo', Url2Pathname('ab|/foo'), 'url2pathname ab drive');
  CheckStr('C:\lower', Url2Pathname('c|/lower'), 'url2pathname lower drive');
  CheckStr('C:', Url2Pathname('C|'), 'url2pathname bare drive');
  CheckStr('C:', Url2Pathname('///C|'), 'url2pathname ///C|');
  CheckStr('', Url2Pathname(''), 'url2pathname empty');
  CheckStr('\', Url2Pathname('/'), 'url2pathname slash');
  CheckStr('\', Url2Pathname('///'), 'url2pathname ///');
  ExpectUrlErr('|foo', 'string index out of range');
  ExpectUrlErr('1|/foo', 'Bad URL: 1|/foo');
  ExpectUrlErr('///|/foo', 'Bad URL: /|/foo');
  ExpectUrlErr('|', 'string index out of range');
  ExpectUrlErr('a:b|c', 'Bad URL: a|b|c');

  { pathname2url goldens (CPython 3.12 probed) }
  CheckStr('///C:/foo/bar/spam.foo',
    Pathname2Url('C:\foo\bar\spam.foo'), 'pathname2url basic');
  CheckStr('///C:/foo', Pathname2Url('c:\foo'), 'pathname2url lower');
  CheckStr('foo/bar', Pathname2Url('foo\bar'), 'pathname2url rel');
  CheckStr('///C:foo', Pathname2Url('C:foo'), 'pathname2url drive-rel');
  CheckStr('///C:/foo', Pathname2Url('\\?\C:\foo'),
    'pathname2url //?/ drive');
  CheckStr('//server/share/f',
    Pathname2Url('\\?\UNC\server\share\f'), 'pathname2url //?/UNC/');
  CheckStr('///C:/foo%20bar/baz.txt',
    Pathname2Url('C:\foo bar\baz.txt'), 'pathname2url quoted');
  CheckStr('/foo/bar', Pathname2Url('\foo\bar'), 'pathname2url rooted');
  CheckStr('///C:/caf%C3%A9/file',
    Pathname2Url('C:\café\file'), 'pathname2url utf8');
  CheckStr('', Pathname2Url(''), 'pathname2url empty');
  CheckStr('///:', Pathname2Url(':'), 'pathname2url colon');
  CheckStr('///9:/x', Pathname2Url('9:\x'), 'pathname2url digit drive');
  ExpectPathErr('\\?\foo', 'Bad path: foo');
  ExpectPathErr('a:b:c', 'Bad path: a:b:c');
  ExpectPathErr('AB:\foo', 'Bad path: AB:/foo');
  ExpectPathErr('::', 'Bad path: ::');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
