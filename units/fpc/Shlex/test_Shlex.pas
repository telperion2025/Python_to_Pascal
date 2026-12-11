program test_Shlex;

{ Console test runner for Shlex. Goldens from real CPython 3.12 shlex
  on 2026-12-10 (differential: 1,416 cases, 0 mismatches).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Shlex;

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

procedure CheckList(const Expected: array of string; const Actual: TStringArray;
  const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Expected) = Length(Actual);
  if Ok then
    for I := 0 to High(Expected) do
      if Expected[I] <> Actual[I] then
        Ok := False;
  Check(Ok, What);
  if not Ok then
  begin
    Write(' expected [');
    for I := 0 to High(Expected) do
    begin
      if I > 0 then Write(',');
      Write(Expected[I]);
    end;
    Write('] actual [');
    for I := 0 to High(Actual) do
    begin
      if I > 0 then Write(',');
      Write(Actual[I]);
    end;
    WriteLn(']');
  end;
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual, What + Format(' (expected [%s], got [%s])',
    [Expected, Actual]));
end;

var
  Lex: TShlexLexer;
  Tok: string;

procedure TestGenerated;
const
  GInputs: array[0..69] of string = (
    'a"b' + #9 + 'a"b # trailing comment',
    'back\slash' + #10 + '"tab\there"' + #10 + 'world',
    'a#b' + #9 + '"c d"' + #9 + '"c d"' + #9 + '''a b''',
    'hello # trailing comment',
    'foo#bar' + #9 + '"c d"' + #9 + '"it''s"',
    '''y''' + #9 + 'world',
    '\n' + #9 + '''a b'' # trailing comment',
    'foo#bar' + #10 + '"it''s"' + #10 + '"x"' + #10 + '''a b''',
    'a#b  "it''s"  "c d"',
    '"tab\there"',
    'hello' + #10 + 'x=1' + #10 + '"c d"',
    'back\slash "tab\there" word "tab\there" # trailing comment',
    'word',
    'a\ b back\slash',
    'foo#bar  a#b  ''y''',
    '"x"',
    '"c d"' + #10 + 'a#b',
    '"tab\there"  "x"  world  hello # trailing comment',
    'a\ b' + #10 + 'x=1' + #10 + '''y''',
    'foo#bar' + #10 + 'world' + #10 + '''y''',
    '''a b''' + #9 + 'back\slash' + #9 + 'world # trailing comment',
    'a\ b',
    'x=1',
    '"it''s" a#b c''d # trailing comment',
    'world' + #10 + 'foo#bar',
    'a\ b hello',
    '\n' + #10 + 'x=1',
    'hello' + #10 + 'foo#bar' + #10 + '"it''s"',
    'a"b "tab\there" ''y'' a"b',
    'foo#bar' + #10 + 'a#b # trailing comment',
    'word  back\slash  x=1',
    'back\slash',
    'a\ b' + #10 + 'x=1' + #10 + '''y'' # trailing comment',
    '''a b''' + #10 + 'a#b',
    '\n ''a b'' foo#bar # trailing comment',
    '"it''s" ''a b'' "x"',
    '''y''  world  a#b  c''d # trailing comment',
    'x=1',
    '"x"' + #10 + 'x=1' + #10 + 'a#b' + #10 + 'world',
    'a\ b x=1 a\ b a\ b # trailing comment',
    '''y''',
    'x=1',
    '"c d"' + #9 + '"tab\there"' + #9 + 'x=1',
    '''y''',
    'a\ b # trailing comment',
    'a#b "it''s" "tab\there"',
    'world',
    'word  "x"  \n  \n # trailing comment',
    'a\ b',
    'foo#bar' + #10 + 'hello',
    '''say "hi"''' + #9 + 'world' + #9 + '"tab\there" # trailing comment',
    'a#b' + #9 + '"x"',
    'x=1  hello',
    '"it''s" # trailing comment',
    '''y''  back\slash',
    '''a b'' word',
    'back\slash  "c d"',
    'foo#bar' + #10 + '"x"' + #10 + 'foo#bar' + #10 + 'x=1',
    '''a b'' # trailing comment',
    '''say "hi"''  x=1  "it''s"',
    '"x" a#b',
    'a#b' + #10 + 'x=1' + #10 + '\n # trailing comment',
    'a#b hello',
    'word',
    '''y''' + #10 + 'x=1 # trailing comment',
    'hello' + #10 + '"x"' + #10 + 'a#b' + #10 + '''y''',
    'back\slash',
    '"c d" # trailing comment',
    'word' + #10 + '''a b''',
    'word' + #10 + '''y'''
  );
  GComments: array[0..69] of Boolean = (True, False, False, True, False, False, True, False, False, False, False, True, False, False, False, False, False, True, False, False, True, False, False, True, False, False, False, False, False, True, False, False, True, False, True, False, True, False, False, True, False, False, False, False, True, False, False, True, False, False, True, False, False, True, False, False, False, False, True, False, False, True, False, False, True, False, False, True, False, False);
  GCounts: array[0..69] of Integer = (1, 3, 4, 1, 3, 2, 2, 4, 3, 1, 3, 4, 1, 2, 3, 1, 2, 4, 3, 3, 3, 1, 1, 2, 2, 2, 2, 3, 1, 2, 3, 1, 3, 2, 3, 3, 3, 1, 4, 4, 1, 1, 3, 1, 1, 3, 1, 4, 1, 2, 3, 2, 2, 1, 2, 2, 2, 4, 1, 3, 2, 3, 2, 1, 2, 4, 1, 1, 2, 2);
  GFlat: array[0..155] of string = (
    'ab' + #9 + 'ab',
    'backslash',
    'tab\there',
    'world',
    'a#b',
    'c d',
    'c d',
    'a b',
    'hello',
    'foo#bar',
    'c d',
    'it''s',
    'y',
    'world',
    'n',
    'a b',
    'foo#bar',
    'it''s',
    'x',
    'a b',
    'a#b',
    'it''s',
    'c d',
    'tab\there',
    'hello',
    'x=1',
    'c d',
    'backslash',
    'tab\there',
    'word',
    'tab\there',
    'word',
    'a b',
    'backslash',
    'foo#bar',
    'a#b',
    'y',
    'x',
    'c d',
    'a#b',
    'tab\there',
    'x',
    'world',
    'hello',
    'a b',
    'x=1',
    'y',
    'foo#bar',
    'world',
    'y',
    'a b',
    'backslash',
    'world',
    'a b',
    'x=1',
    'it''s',
    'a',
    'world',
    'foo#bar',
    'a b',
    'hello',
    'n',
    'x=1',
    'hello',
    'foo#bar',
    'it''s',
    'ab tabthere ''y'' ab',
    'foo',
    'a',
    'word',
    'backslash',
    'x=1',
    'backslash',
    'a b',
    'x=1',
    'y',
    'a b',
    'a#b',
    'n',
    'a b',
    'foo',
    'it''s',
    'a b',
    'x',
    'y',
    'world',
    'a',
    'x=1',
    'x',
    'x=1',
    'a#b',
    'world',
    'a b',
    'x=1',
    'a b',
    'a b',
    'y',
    'x=1',
    'c d',
    'tab\there',
    'x=1',
    'y',
    'a b',
    'a#b',
    'it''s',
    'tab\there',
    'world',
    'word',
    'x',
    'n',
    'n',
    'a b',
    'foo#bar',
    'hello',
    'say "hi"',
    'world',
    'tab\there',
    'a#b',
    'x',
    'x=1',
    'hello',
    'it''s',
    'y',
    'backslash',
    'a b',
    'word',
    'backslash',
    'c d',
    'foo#bar',
    'x',
    'foo#bar',
    'x=1',
    'a b',
    'say "hi"',
    'x=1',
    'it''s',
    'x',
    'a#b',
    'a',
    'x=1',
    'n',
    'a#b',
    'hello',
    'word',
    'y',
    'x=1',
    'hello',
    'x',
    'a#b',
    'y',
    'backslash',
    'c d',
    'word',
    'a b',
    'word',
    'y'
  );
var
  I, J, Off: Integer;
  Got: TStringArray;
  Ok: Boolean;
begin
  Off := 0;
  for I := 0 to High(GInputs) do
  begin
    Got := ShlexSplit(GInputs[I], GComments[I], True);
    Ok := Length(Got) = GCounts[I];
    if Ok then
      for J := 0 to GCounts[I] - 1 do
        if Got[J] <> GFlat[Off + J] then
          Ok := False;
    Check(Ok, Format('generated shlex %d [%s]', [I, GInputs[I]]));
    Inc(Off, GCounts[I]);
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;
  TestGenerated;

  CheckList(['a', 'b', 'c'], ShlexSplit('a b c'), 'split basic');
  CheckList(['a b', 'c'], ShlexSplit('''a b'' c'), 'split single quotes');
  CheckList(['a b', 'c'], ShlexSplit('"a b" c'), 'split double quotes');
  CheckList(['ab'], ShlexSplit('a"b"'), 'split adjacent quote');
  CheckList(['a"b'], ShlexSplit('"a\"b"'), 'split escaped quote in dq');
  CheckList(['a b'], ShlexSplit('a\ b'), 'split escaped space');
  CheckList([''], ShlexSplit(''''''), 'split empty quotes');
  CheckList(['a', '', 'b'], ShlexSplit('a '''' b'), 'split empty token middle');
  CheckList(['a', 'b'], ShlexSplit('# comment' + #10 + 'a b', True), 'split comment line');
  CheckList(['a'], ShlexSplit('a # trailing', True), 'split trailing comment');
  CheckList(['a#b'], ShlexSplit('a#b'), 'split hash no comments');
  CheckList(['#x'], ShlexSplit('''#x'''), 'split quoted hash');

  { non-posix keeps quotes }
  CheckList(['"a b"'], ShlexSplit('"a b"', False, False), 'split nonposix quotes');
  CheckList(['a\', 'b'], ShlexSplit('a\ b', False, False), 'split nonposix backslash literal');

  { errors }
  try
    ShlexSplit('"unterminated');
    Check(False, 'unterminated quote raises (no exception)');
  except
    on E: EShlexError do
      Check(E.Message = 'No closing quotation', 'unterminated quote raises');
  end;
  try
    ShlexSplit('abc\');
    Check(False, 'trailing escape raises (no exception)');
  except
    on E: EShlexError do
      Check(E.Message = 'No escaped character', 'trailing escape raises');
  end;

  { quote / join (CPython shlex.quote goldens) }
  CheckStr('''''', ShlexQuote(''), 'quote empty');
  CheckStr('abc', ShlexQuote('abc'), 'quote safe');
  CheckStr('''a b''', ShlexQuote('a b'), 'quote space');
  CheckStr('''a''"''"''b''', ShlexQuote('a''b'), 'quote single quote char');
  CheckStr('''a''"''"''b''', ShlexQuote('a' + Chr(39) + 'b'), 'quote apostrophe via chr');
  CheckStr('''a b'' c', ShlexJoin(['a b', 'c']), 'join quoted');

  { lexer class }
  Lex := TShlexLexer.Create('one "two three" four');
  Check(Lex.NextToken(Tok) and (Tok = 'one'), 'lexer token 1');
  Check(Lex.NextToken(Tok) and (Tok = 'two three'), 'lexer token 2');
  Check(Lex.NextToken(Tok) and (Tok = 'four'), 'lexer token 3');
  Check(not Lex.NextToken(Tok), 'lexer EOF');
  Lex.Free;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
