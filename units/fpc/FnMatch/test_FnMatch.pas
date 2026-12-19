program test_FnMatch;

{ Console test runner for FnMatch. Goldens from real CPython 3.12
  fnmatch on 2026-12-10 (differential: 16,288 cases, 0 mismatches;
  translate output compared byte-for-byte).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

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

procedure TestGenerated;
const
  GPats: array[0..179] of string = (
    '.foo[a-z][a-z]',
    '\*[a-]',
    '-1',
    '[!]].**A',
    '[!a][!]][a-z]',
    '[!a][a-z]-',
    '?**',
    '*.py-[!]]\*',
    '**xa*b',
    '[ab]1[ab]*.py',
    '[!]]?a',
    '[a-z][a-[]]',
    '\*[-a]',
    '****',
    '[a-z][!a]\?',
    '[ab]-A',
    '[ab]',
    '?1',
    '[ab][a-]x',
    '\*1[!]]',
    'A',
    '**A[a-z][a',
    '[a[a-]',
    '[ab]b',
    'a',
    '*',
    '[ab][ab]a[!]]',
    '[-a]foo.',
    '[ab]',
    '[ab][a-][!a]**',
    '.**.',
    '1',
    '-.',
    '**[-a]a*b',
    'b**',
    '[]][a-z]',
    '*.py-',
    '[!]][ab',
    '[a-]?',
    '[0-9]xa',
    'a*b[0-9]',
    'foo',
    'b\?[!a][a-]',
    'foo.',
    'A',
    '?[a-z]',
    'foo[a-]\?\*',
    '[a-z]a*ba*b[ab]',
    '[ab]',
    '\?b-',
    '**',
    '[a\*[!a]',
    '1[!a]1[a-z]',
    '1*',
    'x[a-]',
    '[a*\?',
    '**b',
    '[-a]x*.py[!]]',
    '[!]]a[]]',
    'b[-a]x[-a]',
    '.',
    '\?[]]',
    '[]][]]',
    '.',
    'A-[a-]',
    '\?foo',
    'x',
    '[]]-*',
    '[]]**',
    'b',
    'a',
    '*1[0-9]1',
    '\*\*a',
    '1-foo[]]',
    'b',
    '[a-]a*b',
    'a*b[]]',
    'foo\*1[!a]',
    '[]]a[!a]',
    'foo[]]\*[a',
    '*\?',
    '[!a]',
    '1**foo-',
    '[a?',
    'A[]]b',
    '[!a]',
    'A[]]\*[ab]',
    '[!a]',
    'a\*[0-9]*',
    '[0-9]1',
    '\?*a[-a]',
    'x',
    '[ab].[!]][a',
    'A[!a]\?',
    'a*b\?',
    '\*',
    'a\*',
    'x\*bA',
    'b?[a-z]',
    'A[-a][ab]a',
    '-\?[!a][a-]',
    'a[a-]',
    '[0-9][ab]',
    '[!a][]]',
    '[a[]]',
    '[!]]-[!a][-a]',
    'b',
    '*.py[!a]b[]]',
    'x\?[a',
    'a*b?A[]]',
    '[!a]x',
    '*',
    '**\?\*',
    '[a-z]?*',
    '1[-a]*.py',
    '[0-9]?a*b',
    '[!a][ab].',
    '*[!a]',
    '[!a]A',
    'b*',
    '*.py[ab]aa*b',
    'a*b?[]][a-]',
    'A*.pyfoob',
    'x',
    'x[]]foo',
    '\?[a-][]]',
    '[]]****',
    '[ab]',
    'x**',
    '[a[a-z]-',
    '[]][a[-a]',
    'b[!]]',
    '[a-]',
    '\?\*[0-9][0-9]',
    '.[0-9][-a][ab]',
    'foo',
    'Aa',
    '[ab][!]][!]][a-]',
    '\??[]]',
    '[!a].[!a]',
    '-',
    '[aAa*b',
    '.foo1foo',
    '**',
    '1?',
    '*[a-]\?',
    '.[ab]-',
    '-*.py*',
    '-\?foo',
    '\?*',
    'b[ab]',
    '*a',
    'foo',
    'A[a-]1[-a]',
    '[a-z]',
    '[]][ab]\?',
    'a*b*.py[0-9]',
    'A\?',
    '[!a][a',
    'Aa\?',
    '[a-\?[!]]',
    'x**',
    '**?*',
    '\?',
    '[ab][a-z]',
    '[a-][ab]b[-a]',
    '[ab]a[a-z]',
    '\?',
    '[-a].\*',
    'a[a-z]',
    '[a-]',
    '*x',
    '.?[a',
    'x[a-]a*b[a-z]',
    '-',
    '[a-][!]]',
    '[ab]',
    '[a-][-a]',
    '[ab]',
    '-11'
  );
  GNames: array[0..179] of string = (
    'axxbab',
    'A',
    'baab',
    '',
    '',
    'ba',
    'foo.py',
    'Aaab',
    '.py.py',
    'foo.pyb',
    '-',
    'axxbaabA',
    '',
    '',
    '.py',
    '',
    'ba-',
    'aaab',
    'Afoo.py',
    'axxbfoo.py',
    '',
    '',
    'Ab',
    'b',
    'foo.pya',
    'A',
    'ba',
    'Afoo.pya',
    '1axxb',
    '.pyab',
    'AbaA',
    'ba-',
    '',
    '',
    '.py',
    'b',
    'bba',
    '',
    'foo.py.py',
    '',
    'abxaxxb',
    '-',
    '.pyaA',
    '.pyabx',
    'axxb',
    'x',
    'aabx',
    'foo.py',
    '-',
    'a',
    'a',
    'foo.pyab',
    'baab1',
    'a1a',
    '',
    '',
    'a',
    '',
    'ababa',
    'foo.pyab',
    'axxb.pyaab',
    '.pyfoo.py',
    '1ba',
    'bb',
    'x',
    'ab',
    'foo.pyaab',
    'aab.pyb',
    'ab',
    '1',
    'foo.pyA',
    '',
    'aab',
    'foo.py',
    '-',
    '',
    '11x',
    'A',
    '.pyAba',
    'x-.py',
    'aab',
    'a',
    '',
    '',
    '',
    'foo.pyaab',
    'b',
    '.pyx-',
    'aab',
    'axxbxx',
    'ab',
    'axxb',
    'aabx-',
    'ab-',
    '',
    '.py',
    'Ab',
    'x',
    '',
    'A',
    'baabab',
    'xab',
    '1',
    'baxa',
    '',
    'foo.py',
    '1xaxxb',
    'foo.pyab',
    '',
    '',
    '',
    'ab',
    'baabfoo.py',
    '-',
    '-',
    '-x',
    'foo.py',
    'axxb',
    '',
    'AAb',
    '-aaba',
    '1aab',
    'axxbfoo.py',
    '-',
    'aab',
    'xaxxb.py',
    'a',
    'baaxxb',
    'aab',
    '',
    'aab',
    '',
    'bfoo.pyb',
    '',
    '',
    '',
    '',
    'ba1a',
    'aab',
    'aab',
    '',
    'ba',
    '.py',
    '',
    '.py',
    '-ab',
    '',
    '',
    '',
    'axxbA',
    '',
    '',
    '',
    'baab',
    '.py',
    '-',
    '',
    '',
    '',
    'foo.pyaxxb',
    'ab',
    '',
    '1',
    '1aab',
    'ba',
    'Abax',
    'x1',
    '.py-',
    'ab',
    '',
    'A',
    'ba',
    '',
    '1',
    'abAA',
    '',
    '',
    'xb',
    'aab',
    'A'
  );
  GExp: array[0..179] of Boolean = (False, False, False, False, False, False, True, False, False, False, False, False, False, True, False, False, False, False, False, False, False, False, False, False, False, True, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, True, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, True, False, False, False, False, False, True, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, True, False, False, False, False, False, True, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, True, False, True, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False);
  TPats: array[0..39] of string = (
    '.foo[a-z][a-z]',
    '\*[a-]',
    '-1',
    '[!]].**A',
    '[!a][!]][a-z]',
    '[!a][a-z]-',
    '?**',
    '*.py-[!]]\*',
    '**xa*b',
    '[ab]1[ab]*.py',
    '[!]]?a',
    '[a-z][a-[]]',
    '\*[-a]',
    '****',
    '[a-z][!a]\?',
    '[ab]-A',
    '[ab]',
    '?1',
    '[ab][a-]x',
    '\*1[!]]',
    'A',
    '**A[a-z][a',
    '[a[a-]',
    '[ab]b',
    'a',
    '*',
    '[ab][ab]a[!]]',
    '[-a]foo.',
    '[ab][a-][!a]**',
    '.**.',
    '1',
    '-.',
    '**[-a]a*b',
    'b**',
    '[]][a-z]',
    '*.py-',
    '[!]][ab',
    '[a-]?',
    '[0-9]xa',
    'a*b[0-9]'
  );
  TExp: array[0..39] of string = (
    '(?s:\.foo[a-z][a-z])\Z',
    '(?s:\\.*[a\-])\Z',
    '(?s:\-1)\Z',
    '(?s:[^]]\..*A)\Z',
    '(?s:[^a][^]][a-z])\Z',
    '(?s:[^a][a-z]\-)\Z',
    '(?s:..*)\Z',
    '(?s:(?>.*?\.py\-[^]]\\).*)\Z',
    '(?s:(?>.*?xa).*b)\Z',
    '(?s:[ab]1[ab].*\.py)\Z',
    '(?s:[^]].a)\Z',
    '(?s:[a-z](?!)\])\Z',
    '(?s:\\.*[\-a])\Z',
    '(?s:.*)\Z',
    '(?s:[a-z][^a]\\.)\Z',
    '(?s:[ab]\-A)\Z',
    '(?s:[ab])\Z',
    '(?s:.1)\Z',
    '(?s:[ab][a\-]x)\Z',
    '(?s:\\.*1[^]])\Z',
    '(?s:A)\Z',
    '(?s:.*A[a-z]\[a)\Z',
    '(?s:[a[a\-])\Z',
    '(?s:[ab]b)\Z',
    '(?s:a)\Z',
    '(?s:.*)\Z',
    '(?s:[ab][ab]a[^]])\Z',
    '(?s:[\-a]foo\.)\Z',
    '(?s:[ab][a\-][^a].*)\Z',
    '(?s:\..*\.)\Z',
    '(?s:1)\Z',
    '(?s:\-\.)\Z',
    '(?s:(?>.*?[\-a]a).*b)\Z',
    '(?s:b.*)\Z',
    '(?s:[]][a-z])\Z',
    '(?s:.*\.py\-)\Z',
    '(?s:[^]]\[ab)\Z',
    '(?s:[a\-].)\Z',
    '(?s:[0-9]xa)\Z',
    '(?s:a.*b[0-9])\Z'
  );
var
  I: Integer;
begin
  for I := 0 to High(GPats) do
    Check(FnMatchCase(GNames[I], GPats[I]) = GExp[I],
      Format('generated fnmatchcase %d [%s] vs [%s]', [I, GNames[I], GPats[I]]));
  for I := 0 to High(TPats) do
    CheckStr(TExp[I], FnMatchTranslate(TPats[I]),
      Format('generated translate %d', [I]));
end;


{$I fnmatch_goldens.inc}

{ CPython 3.12.13 goldens (src/fnmatch_goldens.py): fnmatchcase and
  translate over UTF-8 names/patterns, matched per code point. }
procedure TestGoldens;
var
  I: Integer;
  Got: Boolean;
  T: string;
begin
  for I := 0 to FnGoldenCount - 1 do
  begin
    Got := FnMatchCase(FnGoldenNames[I], FnGoldenPats[I]);
    Check(Got = FnGoldenMatch[I], Format('golden %d fnmatchcase([%s], [%s]) expected %s',
      [I, FnGoldenNames[I], FnGoldenPats[I], BoolToStr(FnGoldenMatch[I], True)]));
    T := FnMatchTranslate(FnGoldenPats[I]);
    Check(T = FnGoldenTranslate[I], Format('golden %d translate([%s]) expected [%s], got [%s]',
      [I, FnGoldenPats[I], FnGoldenTranslate[I], T]));
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;
  TestGenerated;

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

  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
