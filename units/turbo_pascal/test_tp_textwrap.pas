program test_tp_textwrap;

{ Console test runner for the tp_textwrap unit (Turbo Pascal dialect).
  Goldens mirror the FPC TextWrap unit, which used real CPython 3.12
  textwrap output (2026-12-10). Dialect bounds: input is a short
  string, output lines are short strings.
  Build: fpc test_tp_textwrap.pas
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_textwrap;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  W: tp_TextWrapper;
  T, S: tp_ShortString;
  L: tp_TextLines;
  Ok: Boolean;

procedure Check(Cond: Boolean; Msg: TMsg);
begin
  if Cond then
    PassCount := PassCount + 1
  else
  begin
    FailCount := FailCount + 1;
    WriteLn('FAIL: ', Msg);
  end;
end;

procedure CheckStr(Expected: tp_ShortString; Actual: tp_ShortString;
  Msg: TMsg);
begin
  Check(Expected = Actual, Msg);
  if Expected <> Actual then
    WriteLn('  expected [', Expected, '] got [', Actual, ']');
end;

procedure CheckLines(const Actual: tp_TextLines;
  const Expected: array of string; Msg: TMsg);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Actual.Count = Length(Expected);
  if Ok then
    for I := 0 to Length(Expected) - 1 do
      if Actual.Data[I] <> Expected[I] then
        Ok := False;
  Check(Ok, Msg);
  if not Ok then
  begin
    Write('  expected [');
    for I := 0 to Length(Expected) - 1 do
    begin
      if I > 0 then
        Write(', ');
      Write('''', Expected[I], '''');
    end;
    WriteLn(']');
    Write('  actual   [');
    for I := 0 to Actual.Count - 1 do
    begin
      if I > 0 then
        Write(', ');
      Write('''', Actual.Data[I], '''');
    end;
    WriteLn(']');
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;
  tp_TextClearError;

  T := 'The quick brown fox jumps over the lazy dog. ' +
    'Pack my box with five dozen liquor jugs.';

  { ---- default wrap / fill ---- }
  Ok := tp_WrapDefault(T, L);
  Check(Ok, 'wrap70 returns true');
  CheckLines(L, ['The quick brown fox jumps over the lazy dog. ' +
    'Pack my box with five', 'dozen liquor jugs.'], 'wrap70 golden');
  Ok := tp_Wrap(T, 20, L);
  CheckLines(L, ['The quick brown fox', 'jumps over the lazy',
    'dog. Pack my box', 'with five dozen', 'liquor jugs.'], 'wrap20 golden');
  Ok := tp_Fill(T, 20, S);
  CheckStr('The quick brown fox'#10'jumps over the lazy'#10'dog. Pack my box' +
    #10'with five dozen'#10'liquor jugs.', S, 'fill20 golden');

  { ---- indents ---- }
  tp_TextWrapperInit(W);
  W.Width := 20;
  W.InitialIndent := '>> ';
  W.SubsequentIndent := '   ';
  Ok := tp_TextWrapperWrap(W, 'Hello there this is a test of the ' +
    'emergency broadcast system', L);
  CheckLines(L, ['>> Hello there this', '   is a test of the', '   emergency',
    '   broadcast system'], 'initial/subsequent indent golden');
  tp_TextWrapperInit(W);
  W.Width := 15;
  W.InitialIndent := '- ';
  Ok := tp_TextWrapperFill(W, 'Hello there this is a test', S);
  CheckStr('- Hello there'#10'this is a test', S, 'fill initial indent golden');

  { ---- long words ---- }
  Ok := tp_Wrap('supercalifragilisticexpialidocious is long', 10, L);
  CheckLines(L, ['supercalif', 'ragilistic', 'expialidoc', 'ious is', 'long'],
    'break long words golden');
  tp_TextWrapperInit(W);
  W.Width := 10;
  W.BreakLongWords := False;
  Ok := tp_TextWrapperWrap(W,
    'supercalifragilisticexpialidocious is long', L);
  CheckLines(L, ['supercalifragilisticexpialidocious', 'is long'],
    'break_long_words false golden');

  { ---- hyphens ---- }
  Ok := tp_Wrap('Look, goof-ball -- use the -b option!', 12, L);
  CheckLines(L, ['Look, goof-', 'ball -- use', 'the -b', 'option!'],
    'break_on_hyphens true golden');
  tp_TextWrapperInit(W);
  W.Width := 12;
  W.BreakOnHyphens := False;
  Ok := tp_TextWrapperWrap(W, 'Look, goof-ball -- use the -b option!', L);
  CheckLines(L, ['Look,', 'goof-ball --', 'use the -b', 'option!'],
    'break_on_hyphens false golden');

  { ---- sentence endings ---- }
  tp_TextWrapperInit(W);
  W.Width := 30;
  W.FixSentenceEndings := True;
  Ok := tp_TextWrapperFill(W, 'This is a sentence. This is another one! ' +
    'Is this a third? yes.', S);
  CheckStr('This is a sentence.  This is'#10'another one!  Is this a third?'#10 +
    'yes.', S, 'fix_sentence_endings true golden');
  tp_TextWrapperInit(W);
  W.Width := 30;
  Ok := tp_TextWrapperFill(W, 'This is a sentence. This is another one! ' +
    'Is this a third? yes.', S);
  CheckStr('This is a sentence. This is'#10'another one! Is this a third?'#10 +
    'yes.', S, 'fix_sentence_endings false golden');
  tp_TextWrapperInit(W);
  W.Width := 10;
  W.FixSentenceEndings := True;
  Ok := tp_TextWrapperWrap(W, 'Hi!  Are you ok?  Yes.', L);
  CheckLines(L, ['Hi!  Are', 'you ok?', 'Yes.'], 'sentence ending chunks golden');

  { ---- tabs / whitespace ---- }
  Ok := tp_Wrap('a'#9'b'#9'c', 8, L);
  CheckLines(L, ['a', 'b', 'c'], 'expand tabs default golden');
  tp_TextWrapperInit(W);
  W.Width := 8;
  W.ExpandTabs := False;
  Ok := tp_TextWrapperWrap(W, 'a'#9'b'#9'c', L);
  CheckLines(L, ['a b c'], 'expand_tabs false golden');
  tp_TextWrapperInit(W);
  W.Width := 8;
  W.ExpandTabs := False;
  W.ReplaceWhitespace := False;
  Ok := tp_TextWrapperWrap(W, 'a'#9'b c', L);
  CheckLines(L, ['a'#9'b c'], 'replace_whitespace false golden');
  tp_TextWrapperInit(W);
  W.Width := 12;
  W.TabSize := 4;
  Ok := tp_TextWrapperWrap(W, 'a'#9'bcdef', L);
  CheckLines(L, ['a   bcdef'], 'tabsize 4 golden');

  { ---- max_lines ---- }
  tp_TextWrapperInit(W);
  W.Width := 10;
  W.MaxLines := 2;
  Ok := tp_TextWrapperWrap(W,
    'one two three four five six seven eight nine ten', L);
  CheckLines(L, ['one two', '[...]'], 'max_lines 2 golden');
  tp_TextWrapperInit(W);
  W.Width := 10;
  W.MaxLines := 1;
  Ok := tp_TextWrapperWrap(W,
    'one two three four five six seven eight nine ten', L);
  CheckLines(L, ['one [...]'], 'max_lines 1 golden');
  tp_TextWrapperInit(W);
  W.Width := 10;
  W.MaxLines := 1;
  W.Placeholder := '...';
  Ok := tp_TextWrapperWrap(W,
    'one two three four five six seven eight nine ten', L);
  CheckLines(L, ['one two...'], 'max_lines placeholder golden');
  tp_TextWrapperInit(W);
  W.Width := 10;
  W.MaxLines := 2;
  Ok := tp_TextWrapperFill(W,
    'one two three four five six seven eight nine ten', S);
  CheckStr('one two'#10'[...]', S, 'fill max_lines golden');

  { ---- empty / whitespace ---- }
  Ok := tp_Wrap('', 70, L);
  CheckLines(L, [], 'empty wrap golden');
  Ok := tp_Fill('', 70, S);
  CheckStr('', S, 'empty fill golden');
  Ok := tp_Wrap('   ', 70, L);
  CheckLines(L, [], 'spaces wrap golden');
  Ok := tp_Wrap('   leading', 20, L);
  CheckLines(L, ['   leading'], 'leading whitespace kept on first line');

  { ---- tricky chunking ---- }
  Ok := tp_Wrap('a-b-c a--b x--y --leading 3-4 ab-cd', 4, L);
  CheckLines(L, ['a-b-', 'c a', '--b', 'x--y', '--le', 'adin', 'g', '3-4',
    'ab-', 'cd'], 'tricky chunking width 4');
  { CPython 3.12 keeps the trailing space on 'x--y ' here. }
  Ok := tp_Wrap('a-b-c a--b x--y --leading 3-4 ab-cd', 5, L);
  CheckLines(L, ['a-b-c', 'a--b', 'x--y ', '--lea', 'ding', '3-4', 'ab-cd'],
    'tricky chunking width 5');
  Ok := tp_Wrap('a-b-c a--b x--y --leading 3-4 ab-cd', 6, L);
  CheckLines(L, ['a-b-c', 'a--b x', '--y --', 'leadin', 'g 3-4', 'ab-cd'],
    'tricky chunking width 6');
  Ok := tp_Wrap('a-b-c a--b x--y --leading 3-4 ab-cd', 8, L);
  CheckLines(L, ['a-b-c a', '--b x--y', '--leadin', 'g 3-4', 'ab-cd'],
    'tricky chunking width 8');
  tp_TextWrapperInit(W);
  W.Width := 5;
  W.BreakOnHyphens := False;
  Ok := tp_TextWrapperWrap(W, 'a-b-c a--b x--y', L);
  CheckLines(L, ['a-b-c', 'a--b', 'x--y'], 'simple split golden');

  { ---- boundaries ---- }
  Ok := tp_Wrap('abc def', 1, L);
  CheckLines(L, ['a', 'b', 'c', 'd', 'e', 'f'], 'width 1 golden');
  Ok := tp_Wrap('hello', 70, L);
  CheckLines(L, ['hello'], 'one word golden');
  Ok := tp_Wrap('abcde fghij', 5, L);
  CheckLines(L, ['abcde', 'fghij'], 'exact width golden');
  Ok := tp_Wrap('a  b   c', 3, L);
  CheckLines(L, ['a', 'b', 'c'], 'collapsed double spaces golden');
  Ok := tp_Wrap('abcdefghij-klmnop', 5, L);
  CheckLines(L, ['abcde', 'fghij', '-klmn', 'op'],
    'long hyphenated word golden');
  tp_TextWrapperInit(W);
  W.Width := 5;
  W.BreakLongWords := False;
  Ok := tp_TextWrapperWrap(W, 'abcdefghij-klmnop', L);
  CheckLines(L, ['abcdefghij-', 'klmnop'], 'long hyphenated no-break golden');

  { ---- dedent ---- }
  tp_Dedent(#10'    hello'#10'      world'#10'    there'#10, S);
  CheckStr(#10'hello'#10'  world'#10'there'#10, S, 'dedent indented block golden');
  tp_Dedent('  hello'#10#9'hello', S);
  CheckStr('  hello'#10#9'hello', S, 'dedent mixed tabs/spaces golden');
  tp_Dedent('    a'#10#10'    b'#10, S);
  CheckStr('a'#10#10'b'#10, S, 'dedent blank line golden');
  tp_Dedent(#10#9'foo'#10#9'bar'#10, S);
  CheckStr(#10'foo'#10'bar'#10, S, 'dedent tabs golden');
  tp_Dedent('   '#10'   x'#10, S);
  CheckStr(#10'x'#10, S, 'dedent whitespace-only line golden');
  tp_Dedent(#9'foo'#10#9'  bar'#10, S);
  CheckStr('foo'#10'  bar'#10, S, 'dedent leading tab golden');
  tp_Dedent('  a'#10'    b'#10'  c'#10, S);
  CheckStr('a'#10'  b'#10'c'#10, S, 'dedent mixed depths golden');

  { ---- indent ---- }
  tp_Indent('one'#10'two'#10#10'three'#10, '> ', S);
  CheckStr('> one'#10'> two'#10#10'> three'#10, S, 'indent basic golden');
  tp_Indent('one'#10'  '#10'two'#10, '  ', S);
  CheckStr('  one'#10'  '#10'  two'#10, S, 'indent skips blank golden');
  tp_Indent('a'#10#10'b'#10'  '#10'c', '> ', S);
  CheckStr('> a'#10#10'> b'#10'  '#10'> c', S, 'indent multiline golden');
  tp_IndentAll('a'#10#10'b'#10'  '#10'c', '> ', S);
  CheckStr('> a'#10'> '#10'> b'#10'>   '#10'> c', S, 'indent all golden');
  tp_Indent('a'#13#10'b'#10'c'#13'd', '> ', S);
  CheckStr('> a'#13#10'> b'#10'> c'#13'> d', S, 'indent CRLF golden');

  { ---- shorten ---- }
  Ok := tp_Shorten('Hello  world!', 12, S);
  CheckStr('Hello world!', S, 'shorten fits golden');
  Ok := tp_Shorten('Hello  world!', 11, S);
  CheckStr('Hello [...]', S, 'shorten truncates golden');
  Ok := tp_Shorten('The quick brown fox', 15, S);
  CheckStr('The quick [...]', S, 'shorten words golden');
  Ok := tp_Shorten('', 10, S);
  CheckStr('', S, 'shorten empty golden');

  { ---- errors ---- }
  Ok := tp_Wrap('x', 0, L);
  Check(not Ok, 'width 0 raises');
  Check(tp_LastError = tp_TextErrWidth, 'width 0 error code');
  tp_TextWrapperInit(W);
  W.Width := 5;
  W.MaxLines := 1;
  W.Placeholder := ' [....]';
  Ok := tp_TextWrapperWrap(W, 'x', L);
  Check(not Ok, 'placeholder too large raises');
  Check(tp_LastError = tp_TextErrPlaceholder,
    'placeholder too large error code');

  { ---- dialect bound: over-long words truncate at the short-string
    limit, and the wrapper still terminates ---- }
  T := '';
  while Length(T) < 255 do
    T := T + 'a';
  tp_TextWrapperInit(W);
  W.Width := 300;
  W.BreakLongWords := False;
  Ok := tp_TextWrapperWrap(W, T, L);
  Check(Ok, 'long input wraps');
  Check(L.Count = 1, 'long word yields one line');
  Check(Length(L.Data[0]) = 255, 'long word truncated at 255');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
