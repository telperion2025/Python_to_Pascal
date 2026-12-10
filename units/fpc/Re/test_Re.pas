program test_Re;

{ Console test runner for Re. Expected values from real CPython 3.12
  re on 2026-12-11 (differentials: 8,669-case main corpus + 485-case
  pos/endpos/unicode/possessive corpus, 0 mismatches incl. error
  messages). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, PyTypes, Re;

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
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

procedure CheckInt(const Expected, Actual: Integer; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected %d, got %d)', [Expected, Actual]));
end;

function NM(M: TReMatch): TReMatch;
begin
  Result := M;
  Check(Assigned(M), 'match expected (got none)');
  if M = nil then
    Result := ReCompile('').Match('');
end;

function StringJoin(const Sep: string; const Parts: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + Parts[I];
  end;
end;

procedure ExpectError(const Pat: string; const What: string);
begin
  try
    ReCompile(Pat);
    Check(False, What + ' (no exception)');
  except
    on E: EReError do
      Check(True, What);
  end;
end;

var
  M: TReMatch;
  P: TRePattern;
  A: TStringArray;
  All: TReStringMatches;
  Matches: TReMatchList;
  I, Num: Integer;
  Names, Values: TStringArray;
  NewStr: string;

begin
  PassCount := 0;
  FailCount := 0;

  { literals, classes, quantifiers }
  CheckStr('abc', NM(ReSearch('abc', 'xabcy')).Group(0), 'search literal golden');
  Check(not Assigned(ReMatch('abc', 'xabcy')), 'match anchors at 0 golden');
  CheckStr('aaab', NM(ReMatch('a.*b', 'aaab')).Group(0), 'greedy dot golden');
  CheckStr('aaab', NM(ReMatch('a.*?b', 'aaab')).Group(0), 'lazy dot golden');
  CheckStr('123', NM(ReSearch('\d+', 'ab123cd')).Group(0), 'digit class golden');
  CheckStr('a1_', NM(ReSearch('\w+', '-a1_-.')).Group(0), 'word class golden');
  CheckStr('b', NM(ReSearch('[^a]+', 'aab')).Group(0), 'negated class golden');
  CheckStr('aaa', NM(ReMatch('a{2,3}', 'aaaa')).Group(0), 'brace quantifier golden');
  CheckStr('aaa', NM(ReSearch('a++', 'aaa')).Group(0), 'possessive golden');
  Check(not Assigned(ReMatch('a++a', 'aaa')), 'possessive no backtrack golden');
  CheckStr('a', NM(ReMatch('a+?', 'aaa')).Group(0), 'lazy plus golden');

  { groups, backrefs, named groups }
  M := NM(ReSearch('(\d+)-(\d+)', 'x 123-45 y'));
  CheckStr('123', M.Group(1), 'group1 golden');
  CheckStr('45', M.Group(2), 'group2 golden');
  CheckInt(2, M.Start(1), 'group1 start golden');
  CheckInt(5, M.EndOf(1), 'group1 end golden');
  CheckInt(2, M.LastIndex, 'lastindex golden');
  CheckStr('', M.LastGroup, 'lastgroup unnamed golden');
  CheckStr('abcabc', NM(ReMatch('(abc)\1', 'abcabc')).Group(0), 'backref golden');
  P := ReCompile('(?P<word>\w+)@(?P<host>\w+)');
  M := NM(P.Search(' user@host '));
  CheckStr('user', M.Group('word'), 'named group golden');
  CheckStr('host', M.Group('host'), 'named group2 golden');
  CheckStr('host', M.LastGroup, 'lastgroup name golden');
  M.GroupDict(Names, Values);
  Check((Length(Names) = 2) and (Names[0] = 'word') and
    (Values[1] = 'host'), 'groupdict golden');
  M := NM(ReSearch('(a)|(b)', 'b'));
  CheckStr('', M.Group(1), 'unmatched group empty golden');
  CheckInt(-1, M.Start(1), 'unmatched group start -1 golden');
  CheckStr('b', M.Group(2), 'alternation group golden');
  CheckStr('a', NM(ReMatch('(a)*', 'aa')).Group(1), 'repeated group capture golden');

  { anchors and boundaries }
  CheckStr('b', NM(ReSearch('^b', 'a' + #10 + 'b', RE_MULTILINE)).Group(0),
    'multiline caret golden');
  Check(not Assigned(ReSearch('^b', 'a' + #10 + 'b')),
    'caret only at start golden');
  CheckStr('b', NM(ReSearch('b$', 'ab' + #10)).Group(0), 'dollar before final newline golden');
  Check(not Assigned(ReSearch('a$', 'ba' + #13 + #10)), 'dollar not before CR golden');
  CheckStr('a', NM(ReSearch('\b\w+\b', 'a word!')).Group(0), 'word boundary golden');
  Check(not Assigned(ReSearch('\B', '')), 'non-boundary empty golden');
  CheckStr('a', NM(ReMatch('\Aa', 'abc')).Group(0), 'backslash-A golden');
  CheckStr('abc', NM(ReSearch('abc\Z', 'abc')).Group(0), 'backslash-Z golden');
  CheckStr('', NM(ReCompile('$').Search('ab', 0, 0)).Group(0), 'dollar at endpos 0 golden');

  { flags }
  CheckStr('AbC', NM(ReSearch('(?i)abc', 'xxAbCyy')).Group(0), 'global ignorecase golden');
  CheckStr('K', NM(ReSearch('k', 'K', RE_IGNORECASE)).Group(0), 'ignorecase K golden');
  CheckStr(#$E2#$84#$AA, NM(ReSearch('k', #$E2#$84#$AA, RE_IGNORECASE)).Group(0),
    'ignorecase Kelvin golden');
  CheckStr(#$C5#$BF, NM(ReSearch('S', #$C5#$BF, RE_IGNORECASE)).Group(0),
    'ignorecase long-s golden');
  CheckStr('caf', NM(ReSearch('(?a)\w+', 'café')).Group(0), 'ascii flag golden');
  CheckStr('a', NM(ReSearch('(?s).', 'a b')).Group(0), 'dotall flag golden');
  Check(not Assigned(ReSearch('.', #10)), 'dot excludes newline golden');
  CheckStr('abc', NM(ReSearch('(?x)a b c', 'abc')).Group(0), 'verbose flag golden');
  CheckStr('Ab', NM(ReSearch('(?i:a)b', 'Ab')).Group(0), 'scoped flags golden');

  { unicode }
  CheckStr('١٢٣', NM(ReSearch('\d+', 'a١٢٣b')).Group(0), 'arabic digits golden');
  CheckStr('é', NM(ReSearch('é', 'café')).Group(0), 'unicode literal golden');
  M := NM(ReSearch('.', '😀x'));
  CheckInt(1, M.EndOf(0), 'emoji codepoint span golden');
  CheckStr('—', NM(ReSearch('\N{EM DASH}', 'a—b')).Group(0), 'named escape golden');
  CheckStr('一', NM(ReSearch('\N{CJK UNIFIED IDEOGRAPH-4E00}', '一文')).Group(0),
    'cjk named escape golden');

  { lookahead/behind, atomic, conditional }
  CheckStr('a', NM(ReSearch('a(?=b)', 'ab')).Group(0), 'lookahead golden');
  Check(not Assigned(ReSearch('a(?!b)', 'ab')), 'negative lookahead golden');
  CheckStr('b', NM(ReSearch('(?<=a)b', 'ab')).Group(0), 'lookbehind golden');
  CheckStr('b', NM(ReSearch('(?<!x)b', 'ab')).Group(0), 'negative lookbehind golden');
  Check(not Assigned(ReMatch('(?>a+)ab', 'aaab')), 'atomic group golden');
  CheckStr('aaab', NM(ReMatch('(a+)ab', 'aaab')).Group(0), 'non-atomic backtracks golden');
  CheckStr('ab', NM(ReMatch('(a)?(?(1)b|c)', 'ab')).Group(0), 'conditional yes golden');
  CheckStr('c', NM(ReMatch('(a)?(?(1)b|c)', 'c')).Group(0), 'conditional no golden');

  { pos / endpos }
  M := NM(ReCompile('b').Match('ab', 1));
  CheckInt(1, M.Start(0), 'match pos golden');
  Check(not Assigned(ReCompile('b').Match('ab', 0, 1)), 'match endpos bound golden');
  Check(NM(ReCompile('').Search('ab', 2)).Start(0) = 2, 'search at end golden');
  CheckStr('', NM(ReCompile('$').Search('ab', 0, 0)).Group(0), 'search dollar endpos0 golden');

  { finditer / findall empty-match scanner semantics }
  Matches := ReCompile('|a').FindIter('aaabbb');
  A := nil;
  for I := 0 to High(Matches) do
  begin
    SetLength(A, Length(A) + 1);
    A[I] := IntToStr(Matches[I].Start(0)) + '-' + IntToStr(Matches[I].EndOf(0)) +
      ':' + Matches[I].Group(0);
  end;
  CheckStr('0-0:,0-1:a,1-1:,1-2:a,2-2:,2-3:a,3-3:,4-4:,5-5:,6-6:',
    StringJoin(',', A), 'finditer alternation empty golden');
  CheckStr('1,22,333', StringJoin(',', ReFindAll('\d+', 'a1 b22 c333')),
    'findall golden');
  All := ReCompile('(\w)(\d)').FindAllGroups('a1b2');
  Check((Length(All) = 2) and (All[1][0] = 'b') and (All[1][1] = '2'),
    'findall groups golden');

  { sub / subn }
  CheckStr('host@user', ReSub('(\w+)@(\w+)', '\2@\1', 'user@host'),
    'sub backrefs golden');
  CheckStr('<hi>', ReSub('(?P<x>\w+)', '<\g<x>>', 'hi'), 'sub named template golden');
  CheckStr('A', ReSub('\w+', '\101', 'hi'), 'sub octal template golden');
  CheckStr('-a-b--d-', ReSub('x*', '-', 'abxd'), 'sub empty matches golden');
  CheckStr('AAa', ReSub('a', 'A', 'aaa', 2), 'sub count golden');
  ReCompile('a').Subn('A', 'aaa', 0, NewStr, Num);
  CheckStr('AAA', NewStr, 'subn text golden');
  CheckInt(3, Num, 'subn count golden');
  CheckStr('x<123>y', NM(ReSearch('(\d+)', 'x123y')).Expand('x<\1>y'),
    'expand golden');

  { split }
  A := ReSplit('\s+', 'one two  three');
  CheckStr('one|two|three', StringJoin('|', A), 'split golden');
  A := ReCompile('(x)').Split('axbxc');
  CheckStr('a|x|b|x|c', StringJoin('|', A), 'split groups golden');
  A := ReCompile(',').Split('a,b,c', 1);
  CheckStr('a|b,c', StringJoin('|', A), 'split maxsplit golden');
  A := ReCompile('a*').Split('aa');
  CheckInt(3, Length(A), 'split empty matches golden');

  { escape }
  CheckStr('a\.b\*c', ReEscape('a.b*c'), 'escape golden');
  CheckStr('a\ b', ReEscape('a b'), 'escape space golden');

  { errors }
  ExpectError('*a', 'nothing to repeat golden');
  ExpectError('a**', 'multiple repeat golden');
  ExpectError('a{2,1}', 'min greater max golden');
  ExpectError('(', 'unterminated group golden');
  ExpectError(')', 'unbalanced parenthesis golden');
  ExpectError('[a', 'unterminated charset golden');
  ExpectError('[z-a]', 'bad range golden');
  ExpectError('[\d-a]', 'bad range class golden');
  ExpectError('(?P<n>a)(?P<n>b)', 'group name redefinition golden');
  ExpectError('(?P<n>a)(?P=m)', 'unknown group name golden');
  ExpectError('(a)\2', 'invalid group reference golden');
  ExpectError('(?<=a+)b', 'variable lookbehind golden');
  ExpectError('a(?i)b', 'global flags not at start golden');
  ExpectError('\q', 'bad escape golden');
  ExpectError('\x1', 'incomplete hex escape golden');
  ExpectError('\N{NO SUCH NAME}', 'undefined char name golden');
  ExpectError('(?z)a', 'unknown extension golden');
  try
    ReCompile('a', RE_LOCALE);
    Check(False, 'locale flag raises (no exception)');
  except
    on E: EReError do
      CheckStr('cannot use LOCALE flag with a str pattern', E.Message,
        'locale flag golden');
  end;
  try
    ReCompile('[\d-a]');
    Check(False, 'bad range position (no exception)');
  except
    on E: EReError do
      CheckStr('bad character range \d-a at position 1', E.Message,
        'bad range position golden');
  end;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
