program test_TextWrap;

{ Console test runner for the TextWrap unit.
  Goldens come from a real CPython 3.12 textwrap reference run on
  2026-12-10 (see the unit header and NOTICE.md).
  Build: fpc TextWrap.pas, then test.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, TextWrap;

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

procedure CheckStr(const Expected, Actual, What: string);
begin
  if Expected = Actual then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
    WriteLn('  expected: ', Expected);
    WriteLn('  actual:   ', Actual);
  end;
end;

procedure CheckLines(const Actual: TStringArray;
  const Expected: array of string; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Actual) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if Actual[I] <> Expected[I] then
        Ok := False;
  if Ok then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
    Write('  expected: [');
    for I := 0 to High(Expected) do
    begin
      if I > 0 then
        Write(', ');
      Write('''', Expected[I], '''');
    end;
    WriteLn(']');
    Write('  actual:   [');
    for I := 0 to High(Actual) do
    begin
      if I > 0 then
        Write(', ');
      Write('''', Actual[I], '''');
    end;
    WriteLn(']');
  end;
end;

function OnlyB(const Line: string): Boolean;
begin
  Result := Copy(Line, 1, 1) = 'b';
end;

var
  W: TTextWrapper;
  T: string;
  SArr: TStringArray;
  Raised: Boolean;

begin
  PassCount := 0;
  FailCount := 0;

  T := 'The quick brown fox jumps over the lazy dog. ' +
    'Pack my box with five dozen liquor jugs.';

  { ---- default wrap / fill ---- }
  CheckLines(WrapDefault(T), ['The quick brown fox jumps over the lazy dog. ' +
    'Pack my box with five', 'dozen liquor jugs.'], 'wrap70 golden');
  CheckLines(Wrap(T, 20), ['The quick brown fox', 'jumps over the lazy',
    'dog. Pack my box', 'with five dozen', 'liquor jugs.'], 'wrap20 golden');
  CheckStr('The quick brown fox'#10'jumps over the lazy'#10'dog. Pack my box' +
    #10'with five dozen'#10'liquor jugs.', Fill(T, 20), 'fill20 golden');

  { ---- indents ---- }
  TextWrapperInit(W);
  W.Width := 20;
  W.InitialIndent := '>> ';
  W.SubsequentIndent := '   ';
  CheckLines(TextWrapperWrap(W, 'Hello there this is a test of the ' +
    'emergency broadcast system'),
    ['>> Hello there this', '   is a test of the', '   emergency',
     '   broadcast system'], 'initial/subsequent indent golden');
  TextWrapperInit(W);
  W.Width := 15;
  W.InitialIndent := '- ';
  CheckStr('- Hello there'#10'this is a test', TextWrapperFill(W,
    'Hello there this is a test'), 'fill initial indent golden');

  { ---- long words ---- }
  CheckLines(Wrap('supercalifragilisticexpialidocious is long', 10),
    ['supercalif', 'ragilistic', 'expialidoc', 'ious is', 'long'],
    'break long words golden');
  TextWrapperInit(W);
  W.Width := 10;
  W.BreakLongWords := False;
  CheckLines(TextWrapperWrap(W, 'supercalifragilisticexpialidocious is long'),
    ['supercalifragilisticexpialidocious', 'is long'],
    'break_long_words false golden');

  { ---- hyphens ---- }
  CheckLines(Wrap('Look, goof-ball -- use the -b option!', 12),
    ['Look, goof-', 'ball -- use', 'the -b', 'option!'],
    'break_on_hyphens true golden');
  TextWrapperInit(W);
  W.Width := 12;
  W.BreakOnHyphens := False;
  CheckLines(TextWrapperWrap(W, 'Look, goof-ball -- use the -b option!'),
    ['Look,', 'goof-ball --', 'use the -b', 'option!'],
    'break_on_hyphens false golden');

  { ---- sentence endings ---- }
  TextWrapperInit(W);
  W.Width := 30;
  W.FixSentenceEndings := True;
  CheckStr('This is a sentence.  This is'#10'another one!  Is this a third?'#10'yes.',
    TextWrapperFill(W, 'This is a sentence. This is another one! ' +
    'Is this a third? yes.'), 'fix_sentence_endings true golden');
  TextWrapperInit(W);
  W.Width := 30;
  CheckStr('This is a sentence. This is'#10'another one! Is this a third?'#10'yes.',
    TextWrapperFill(W, 'This is a sentence. This is another one! ' +
    'Is this a third? yes.'), 'fix_sentence_endings false golden');
  TextWrapperInit(W);
  W.Width := 10;
  W.FixSentenceEndings := True;
  CheckLines(TextWrapperWrap(W, 'Hi!  Are you ok?  Yes.'),
    ['Hi!  Are', 'you ok?', 'Yes.'], 'sentence ending chunks golden');

  { ---- tabs / whitespace ---- }
  CheckLines(Wrap('a'#9'b'#9'c', 8), ['a', 'b', 'c'],
    'expand tabs default golden');
  TextWrapperInit(W);
  W.Width := 8;
  W.ExpandTabs := False;
  CheckLines(TextWrapperWrap(W, 'a'#9'b'#9'c'), ['a b c'],
    'expand_tabs false golden');
  TextWrapperInit(W);
  W.Width := 8;
  W.ExpandTabs := False;
  W.ReplaceWhitespace := False;
  CheckLines(TextWrapperWrap(W, 'a'#9'b c'), ['a'#9'b c'],
    'replace_whitespace false golden');
  TextWrapperInit(W);
  W.Width := 12;
  W.TabSize := 4;
  CheckLines(TextWrapperWrap(W, 'a'#9'bcdef'), ['a   bcdef'],
    'tabsize 4 golden');

  { ---- max_lines ---- }
  TextWrapperInit(W);
  W.Width := 10;
  W.MaxLines := 2;
  CheckLines(TextWrapperWrap(W,
    'one two three four five six seven eight nine ten'),
    ['one two', '[...]'], 'max_lines 2 golden');
  TextWrapperInit(W);
  W.Width := 10;
  W.MaxLines := 1;
  CheckLines(TextWrapperWrap(W,
    'one two three four five six seven eight nine ten'),
    ['one [...]'], 'max_lines 1 golden');
  TextWrapperInit(W);
  W.Width := 10;
  W.MaxLines := 1;
  W.Placeholder := '...';
  CheckLines(TextWrapperWrap(W,
    'one two three four five six seven eight nine ten'),
    ['one two...'], 'max_lines placeholder golden');
  TextWrapperInit(W);
  W.Width := 10;
  W.MaxLines := 2;
  CheckStr('one two'#10'[...]', TextWrapperFill(W,
    'one two three four five six seven eight nine ten'),
    'fill max_lines golden');

  { ---- empty / whitespace ---- }
  CheckLines(Wrap('', 70), [], 'empty wrap golden');
  CheckStr('', Fill('', 70), 'empty fill golden');
  CheckLines(Wrap('   ', 70), [], 'spaces wrap golden');
  CheckLines(Wrap('   leading', 20), ['   leading'],
    'leading whitespace kept on first line');

  { ---- tricky chunking ---- }
  CheckLines(Wrap('a-b-c a--b x--y --leading 3-4 ab-cd', 4),
    ['a-b-', 'c a', '--b', 'x--y', '--le', 'adin', 'g', '3-4', 'ab-', 'cd'],
    'tricky chunking width 4');
  { CPython 3.12 keeps the trailing space on 'x--y ' here (3.13+
    suppresses it when space_left is 0); goldens follow the 3.12
    branch named in the porting contract. }
  CheckLines(Wrap('a-b-c a--b x--y --leading 3-4 ab-cd', 5),
    ['a-b-c', 'a--b', 'x--y ', '--lea', 'ding', '3-4', 'ab-cd'],
    'tricky chunking width 5');
  CheckLines(Wrap('a-b-c a--b x--y --leading 3-4 ab-cd', 6),
    ['a-b-c', 'a--b x', '--y --', 'leadin', 'g 3-4', 'ab-cd'],
    'tricky chunking width 6');
  CheckLines(Wrap('a-b-c a--b x--y --leading 3-4 ab-cd', 8),
    ['a-b-c a', '--b x--y', '--leadin', 'g 3-4', 'ab-cd'],
    'tricky chunking width 8');
  TextWrapperInit(W);
  W.Width := 5;
  W.BreakOnHyphens := False;
  CheckLines(TextWrapperWrap(W, 'a-b-c a--b x--y'),
    ['a-b-c', 'a--b', 'x--y'], 'simple split golden');

  { ---- boundaries ---- }
  CheckLines(Wrap('abc def', 1), ['a', 'b', 'c', 'd', 'e', 'f'],
    'width 1 golden');
  CheckLines(Wrap('hello', 70), ['hello'], 'one word golden');
  CheckLines(Wrap('abcde fghij', 5), ['abcde', 'fghij'],
    'exact width golden');
  CheckLines(Wrap('a  b   c', 3), ['a', 'b', 'c'],
    'collapsed double spaces golden');
  CheckLines(Wrap('abcdefghij-klmnop', 5),
    ['abcde', 'fghij', '-klmn', 'op'], 'long hyphenated word golden');
  TextWrapperInit(W);
  W.Width := 5;
  W.BreakLongWords := False;
  CheckLines(TextWrapperWrap(W, 'abcdefghij-klmnop'),
    ['abcdefghij-', 'klmnop'], 'long hyphenated no-break golden');

  { ---- dedent ---- }
  CheckStr(#10'hello'#10'  world'#10'there'#10,
    Dedent(#10'    hello'#10'      world'#10'    there'#10),
    'dedent indented block golden');
  CheckStr('  hello'#10#9'hello', Dedent('  hello'#10#9'hello'),
    'dedent mixed tabs/spaces golden');
  CheckStr('a'#10#10'b'#10, Dedent('    a'#10#10'    b'#10),
    'dedent blank line golden');
  CheckStr(#10'foo'#10'bar'#10, Dedent(#10#9'foo'#10#9'bar'#10),
    'dedent tabs golden');
  CheckStr(#10'x'#10, Dedent('   '#10'   x'#10),
    'dedent whitespace-only line golden');
  CheckStr('foo'#10'  bar'#10, Dedent(#9'foo'#10#9'  bar'#10),
    'dedent leading tab golden');
  CheckStr('a'#10'  b'#10'c'#10, Dedent('  a'#10'    b'#10'  c'#10),
    'dedent mixed depths golden');

  { ---- indent ---- }
  CheckStr('> one'#10'> two'#10#10'> three'#10,
    Indent('one'#10'two'#10#10'three'#10, '> '), 'indent basic golden');
  CheckStr('  one'#10'  '#10'  two'#10,
    Indent('one'#10'  '#10'two'#10, '  '), 'indent skips blank golden');
  CheckStr('> a'#10#10'> b'#10'  '#10'> c',
    Indent('a'#10#10'b'#10'  '#10'c', '> '), 'indent multiline golden');
  CheckStr('a'#10'- b'#10'c', IndentIf('a'#10'b'#10'c', '- ', @OnlyB),
    'indent custom predicate golden');
  CheckStr('> a'#13#10'> b'#10'> c'#13'> d',
    Indent('a'#13#10'b'#10'c'#13'd', '> '), 'indent CRLF golden');

  { ---- shorten ---- }
  CheckStr('Hello world!', Shorten('Hello  world!', 12),
    'shorten fits golden');
  CheckStr('Hello [...]', Shorten('Hello  world!', 11),
    'shorten truncates golden');
  CheckStr('The quick [...]', Shorten('The quick brown fox', 15),
    'shorten words golden');
  CheckStr('', Shorten('', 10), 'shorten empty golden');

  { ---- errors ---- }
  Raised := False;
  try
    Wrap('x', 0);
  except
    on E: ETextWrapError do
      Raised := True;
  end;
  Check(Raised, 'width 0 raises');
  Raised := False;
  TextWrapperInit(W);
  W.Width := 5;
  W.MaxLines := 1;
  W.Placeholder := ' [....]';
  try
    TextWrapperWrap(W, 'x');
  except
    on E: ETextWrapError do
      Raised := True;
  end;
  Check(Raised, 'placeholder too large raises');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
