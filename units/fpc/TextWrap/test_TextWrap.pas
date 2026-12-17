program test_TextWrap;

{ Console test runner for the TextWrap unit.
  Goldens come from a real CPython 3.12 textwrap reference run on
  2026-12-10 (see the unit header and NOTICE.md); since 2026-12-17
  also the goldens of textwrap_goldens.inc, recorded from CPython
  3.12.13 by src/textwrap_goldens.py.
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

{ ---- CPython goldens (src/textwrap_goldens.py) --------------------- }

{$I textwrap_goldens.inc}

{ json.dumps of a UTF-8 string (ensure_ascii: \uXXXX, surrogate pairs) }
function JStr(const S: string): string;
var
  I, N, K: Integer;
  CP: LongWord;
  B: Byte;
begin
  Result := '"';
  I := 1;
  while I <= Length(S) do
  begin
    B := Ord(S[I]);
    if B < $80 then
    begin
      case Chr(B) of
        '"': Result := Result + '\"';
        '\': Result := Result + '\\';
        #10: Result := Result + '\n';
        #13: Result := Result + '\r';
        #9: Result := Result + '\t';
        #8: Result := Result + '\b';
        #12: Result := Result + '\f';
      else
        if B < 32 then
          Result := Result + '\u' + LowerCase(IntToHex(B, 4))
        else
          Result := Result + Chr(B);
      end;
      Inc(I);
      Continue;
    end;
    if (B and $E0) = $C0 then begin N := 2; CP := B and $1F; end
    else if (B and $F0) = $E0 then begin N := 3; CP := B and $0F; end
    else begin N := 4; CP := B and $07; end;
    for K := I + 1 to I + N - 1 do
      CP := (CP shl 6) or (Ord(S[K]) and $3F);
    Inc(I, N);
    if CP >= $10000 then
    begin
      Dec(CP, $10000);
      Result := Result + '\u' + LowerCase(IntToHex($D800 + (CP shr 10), 4)) +
        '\u' + LowerCase(IntToHex($DC00 + (CP and $3FF), 4));
    end
    else
      Result := Result + '\u' + LowerCase(IntToHex(CP, 4));
  end;
  Result := Result + '"';
end;

function JStrs(const A: array of string): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + JStr(A[I]);
  end;
  Result := Result + ']';
end;

function HexField(const F: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to (Length(F) - 1) div 2 do
    Result := Result + Chr(StrToInt('$' + Copy(F, 2 * I, 2)));
end;

function ConfigField(const F: string): TTextWrapper;
var
  P: TStringArray;
begin
  P := F.Split([',']);
  Result := Default(TTextWrapper);
  TextWrapperInit(Result);
  Result.Width := StrToInt(P[0]);
  Result.InitialIndent := HexField(P[1]);
  Result.SubsequentIndent := HexField(P[2]);
  Result.ExpandTabs := P[3] = '1';
  Result.ReplaceWhitespace := P[4] = '1';
  Result.FixSentenceEndings := P[5] = '1';
  Result.BreakLongWords := P[6] = '1';
  Result.DropWhitespace := P[7] = '1';
  Result.BreakOnHyphens := P[8] = '1';
  Result.TabSize := StrToInt(P[9]);
  if P[10] = '-' then
    Result.MaxLines := TextWrapNoMaxLines
  else
    Result.MaxLines := StrToInt(P[10]);
  Result.Placeholder := HexField(P[11]);
end;

function RunWrapCase(const CaseStr: string): string;
var
  F: TStringArray;
  Op: string;
begin
  F := CaseStr.Split(['|']);
  Op := F[0];
  try
    if Op = 'wrap' then
      Result := JStrs(TextWrapperWrap(ConfigField(F[1]), HexField(F[2])))
    else if Op = 'fill' then
      Result := JStr(TextWrapperFill(ConfigField(F[1]), HexField(F[2])))
    else if Op = 'chunks' then
      Result := JStrs(TextWrapperSplitChunks(ConfigField(F[1]), HexField(F[2])))
    else if Op = 'shorten' then
      Result := JStr(ShortenWith(ConfigField(F[1]), HexField(F[2])))
    else if Op = 'dedent' then
      Result := JStr(Dedent(HexField(F[1])))
    else if Op = 'indent' then
      Result := JStr(Indent(HexField(F[1]), HexField(F[2])))
    else
      raise Exception.Create('bad op ' + Op);
  except
    on E: ETextWrapError do
      Result := 'E:ValueError:' + E.Message;
  end;
end;

procedure TestGoldens;
var
  I, Shown: Integer;
  Got: string;
begin
  Shown := 0;
  for I := 0 to TextWrapCaseCount - 1 do
  begin
    Got := RunWrapCase(TextWrapCases[I]);
    Check(Got = TextWrapExpected[I], Format('golden %d', [I]));
    if (Got <> TextWrapExpected[I]) and (Shown < 10) then
    begin
      Inc(Shown);
      WriteLn('  case: ', Copy(TextWrapCases[I], 1, 300));
      WriteLn('  want: ', Copy(TextWrapExpected[I], 1, 400));
      WriteLn('  got:  ', Copy(Got, 1, 400));
    end;
  end;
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

  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
