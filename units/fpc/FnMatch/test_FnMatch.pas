program test_FnMatch;

{ Console test runner for FnMatch. Goldens from real CPython 3.12
  fnmatch on 2026-12-10 (differential: 16,288 cases, 0 mismatches;
  translate output compared byte-for-byte).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, FnMatch, OsPath;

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

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual, What + Format(' (expected [%s], got [%s])',
    [Expected, Actual]));
end;

procedure CheckBool(Expected, Actual: Boolean; const What: string);
begin
  Check(Expected = Actual, What);
end;

begin
  PassCount := 0;
  FailCount := 0;

  { --- translate goldens (CPython 3.12 fnmatch.translate) --- }
  CheckStr('(?s:.*\.txt)\Z', FnMatchTranslate('*.txt'), 'translate star ext');
  CheckStr('(?s:a.c)\Z', FnMatchTranslate('a?c'), 'translate question');
  CheckStr('(?s:[abc]x)\Z', FnMatchTranslate('[abc]x'), 'translate class');
  CheckStr('(?s:[^abc]x)\Z', FnMatchTranslate('[!abc]x'), 'translate negated class');
  CheckStr('(?s:[]a])\Z', FnMatchTranslate('[]a]'), 'translate leading bracket');
  CheckStr('(?s:[a\-])\Z', FnMatchTranslate('[a-]'), 'translate trailing dash');
  CheckStr('(?s:[\-a])\Z', FnMatchTranslate('[-a]'), 'translate leading dash');
  CheckStr('(?s:[0-9])\Z', FnMatchTranslate('[0-9]'), 'translate range');
  CheckStr('(?s:.*)\Z', FnMatchTranslate('**'), 'translate double star');
  CheckStr('(?s:\[)\Z', FnMatchTranslate('['), 'translate lone bracket');
  CheckStr('(?s:\[\])\Z', FnMatchTranslate('[]'), 'translate empty bracket');
  CheckStr('(?s:(?!)x)\Z', FnMatchTranslate('[z-a]x'), 'translate empty range never matches');
  CheckStr('(?s:[^\-])\Z', FnMatchTranslate('[!-]'), 'translate negated dash');
  CheckStr('(?s:[a-m\-z])\Z', FnMatchTranslate('[a-m-z]'), 'translate range plus dash');
  CheckStr('(?s:[\\])\Z', FnMatchTranslate('[\]'), 'translate backslash class');
  CheckStr('(?s:[\--0])\Z', FnMatchTranslate('[--0]'), 'translate dash range');

  { --- fnmatchcase goldens --- }
  CheckBool(True, FnMatchCase('foo.txt', '*.txt'), 'case star ext');
  CheckBool(True, FnMatchCase('.hidden', '*'), 'case dotfile star');
  CheckBool(False, FnMatchCase('Ab', 'ab'), 'case sensitive');
  CheckBool(True, FnMatchCase('a1', 'a[0-9]'), 'case class digit');
  CheckBool(True, FnMatchCase('ab', 'a?'), 'case question');
  CheckBool(True, FnMatchCase('a/b', 'a*b'), 'case star crosses slash');
  CheckBool(True, FnMatchCase('', '*'), 'case empty star');
  CheckBool(True, FnMatchCase('x', '[!a]'), 'case negated');
  CheckBool(True, FnMatchCase(']', '[]a]'), 'case leading bracket member');
  CheckBool(False, FnMatchCase('a', '[z-a]'), 'case empty range never');
  CheckBool(True, FnMatchCase('-', '[a-m-z]'), 'case range-dash literal');
  CheckBool(True, FnMatchCase('m', '[a-m-z]'), 'case range member');
  CheckBool(False, FnMatchCase('n', '[a-m-z]'), 'case range nonmember');

  { --- flavour-aware fnmatch --- }
  CheckBool(True, FnMatch.FnMatch('AbC', 'aBc', pfNt), 'nt fnmatch normcase');
  CheckBool(False, FnMatch.FnMatch('AbC', 'aBc', pfPosix), 'posix fnmatch sensitive');

  { --- filter --- }
  Check(Length(FnMatchFilter(['a.txt', 'b.py', 'c.txt'], '*.txt', pfPosix)) = 2,
    'filter count');
  Check(FnMatchFilter(['a.txt', 'b.py', 'c.txt'], '*.txt', pfPosix)[0] = 'a.txt',
    'filter first');
  Check(FnMatchFilter(['a.txt', 'b.py', 'c.txt'], '*.txt', pfPosix)[1] = 'c.txt',
    'filter second');
  Check(Length(FnMatchFilter(['A.TXT'], '*.txt', pfNt)) = 1, 'filter nt normcase');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
