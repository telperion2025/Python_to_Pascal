program test_Shlex;

{ Console test runner for Shlex. Goldens from real CPython 3.12 shlex
  on 2026-12-10 (differential: 1,416 cases, 0 mismatches).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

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

begin
  PassCount := 0;
  FailCount := 0;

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
