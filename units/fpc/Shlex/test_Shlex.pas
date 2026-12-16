program test_Shlex;

{ Console test runner for Shlex. Goldens from real CPython 3.12 shlex
  on 2026-12-10 (differential: 1,416 cases, 0 mismatches); since
  2026-12-16 also the transcript goldens of shlex_goldens.inc,
  recorded from CPython 3.12.13 by src/shlex_goldens.py, and a
  real-file sourcehook test.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, Shlex;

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

{ ---- CPython transcript goldens (src/shlex_goldens.py) ------------- }

{$I shlex_goldens.inc}

type
  { The default sourcehook with open() served from the script's
    'file' entries, as the generator replaces shlex.open. }
  TGoldenShlex = class(TShlex)
  public
    FileNames, FileTexts: array of string;
    function OpenSourceFile(const FileName: string): TShlexInput; override;
  end;

function TGoldenShlex.OpenSourceFile(const FileName: string): TShlexInput;
var
  I: Integer;
begin
  for I := 0 to High(FileNames) do
    if FileNames[I] = FileName then
      Exit(TShlexStringInput.Create(FileTexts[I]));
  raise Exception.Create('golden script names no file ' + FileName);
end;

function HexToStr(const H: string): string;
var
  I: Integer;
begin
  SetLength(Result, Length(H) div 2);
  for I := 1 to Length(H) div 2 do
    Result[I] := Chr(StrToInt('$' + Copy(H, 2 * I - 1, 2)));
end;

function StrToHex(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    Result := Result + LowerCase(IntToHex(Ord(S[I]), 2));
end;

{ A script string field: 'x' + hex, or '-' for None. }
function FieldIsNone(const F: string): Boolean;
begin
  Result := F = '-';
end;

function FieldStr(const F: string): string;
begin
  if F = '-' then
    Result := ''
  else
    Result := HexToStr(Copy(F, 2, MaxInt));
end;

function FieldOut(Has: Boolean; const S: string): string;
begin
  if Has then
    Result := 'x' + StrToHex(S)
  else
    Result := '-';
end;

function TokOut(Has: Boolean; const S: string): string;
begin
  if Has then
    Result := 'T x' + StrToHex(S)
  else
    Result := 'N';
end;

function RunScript(const Script: string): string;
var
  Out: TStringStream;
  Lex: TGoldenShlex;
  Ops, F: TStringArray;
  Op, Punct, S, Line: string;
  I, K: Integer;
  Has: Boolean;
  Parts: array of string;

  procedure Emit(const L: string);
  var
    T: string;
  begin
    T := L + #10;
    Out.WriteBuffer(T[1], Length(T));
  end;

begin
  Out := TStringStream.Create('');
  Parts := nil;
  Lex := nil;
  try
    Ops := Script.Split([';']);
    for Op in Ops do
    begin
      F := Op.Split([' ']);
      try
        if F[0] = 'new' then
        begin
          if F[2] = '-' then
            Punct := ''
          else if F[2] = 'T' then
            Punct := ShlexPunctuationTrue
          else
            Punct := FieldStr(F[2]);
          FreeAndNil(Lex);
          Lex := TGoldenShlex.Create(TShlexStringInput.Create(FieldStr(F[3])),
            FieldStr(F[4]), not FieldIsNone(F[4]), F[1] = '1', Punct);
          Lex.DebugOutput := Out;
        end
        else if F[0] = 'set' then
        begin
          S := FieldStr(F[2]);
          Has := not FieldIsNone(F[2]);
          if F[1] = 'wordchars' then Lex.WordChars := S
          else if F[1] = 'whitespace' then Lex.Whitespace := S
          else if F[1] = 'quotes' then Lex.Quotes := S
          else if F[1] = 'escape' then Lex.Escape := S
          else if F[1] = 'escapedquotes' then Lex.EscapedQuotes := S
          else if F[1] = 'commenters' then Lex.Commenters := S
          else if F[1] = 'token' then Lex.Token := S
          else if F[1] = 'source' then
          begin
            Lex.Source := S;
            Lex.HasSource := Has;
          end
          else if F[1] = 'eof' then
          begin
            Lex.EofValue := S;
            Lex.EofIsNone := not Has;
          end
          else if F[1] = 'infile' then
          begin
            Lex.InFile := S;
            Lex.HasInFile := Has;
          end
          else if F[1] = 'state' then
          begin
            Lex.State := S;
            Lex.StateIsNone := not Has;
          end
          else
            raise Exception.Create('bad set ' + F[1]);
        end
        else if F[0] = 'int' then
        begin
          K := StrToInt(F[2]);
          if F[1] = 'debug' then Lex.Debug := K
          else if F[1] = 'lineno' then Lex.LineNo := K
          else if F[1] = 'whitespace_split' then Lex.WhitespaceSplit := K <> 0
          else if F[1] = 'posix' then Lex.Posix := K <> 0
          else
            raise Exception.Create('bad int ' + F[1]);
        end
        else if F[0] = 'addwc' then
          Lex.WordChars := Lex.WordChars + FieldStr(F[1])
        else if F[0] = 'file' then
        begin
          { 'file' may come before 'new': keep the entries aside. }
          SetLength(Parts, Length(Parts) + 2);
          Parts[High(Parts) - 1] := FieldStr(F[1]);
          Parts[High(Parts)] := FieldStr(F[2]);
        end
        else if F[0] = 'pt' then
          Lex.PushToken(FieldStr(F[1]))
        else if F[0] = 'ps' then
          Lex.PushSource(FieldStr(F[1]), FieldStr(F[2]), not FieldIsNone(F[2]))
        else if F[0] = 'pop' then
          Lex.PopSource
        else if F[0] = 'get' then
        begin
          Has := Lex.GetToken(S);
          Emit(TokOut(Has, S));
        end
        else if F[0] = 'read' then
        begin
          Has := Lex.ReadToken(S);
          Emit(TokOut(Has, S));
        end
        else if F[0] = 'list' then
        begin
          Line := 'L';
          while Lex.NextToken(S) do
            Line := Line + ' x' + StrToHex(S);
          Emit(Line);
        end
        else if F[0] = 'el' then
          Emit('S x' + StrToHex(Lex.ErrorLeader))
        else if F[0] = 'el2' then
          Emit('S x' + StrToHex(Lex.ErrorLeader(FieldStr(F[1]), StrToInt(F[2]))))
        else if F[0] = 'info' then
          Emit(Format('I %d %s %s %s', [Lex.LineNo,
            FieldOut(Lex.HasInFile, Lex.InFile),
            FieldOut(not Lex.StateIsNone, Lex.State),
            FieldOut(True, Lex.Token)]))
        else if F[0] = 'split' then
        begin
          Line := 'L';
          for S in ShlexSplit(FieldStr(F[3]), F[1] = '1', F[2] = '1') do
            Line := Line + ' x' + StrToHex(S);
          Emit(Line);
        end
        else if F[0] = 'quote' then
          Emit('S x' + StrToHex(ShlexQuote(FieldStr(F[1]))))
        else if F[0] = 'join' then
        begin
          SetLength(Ops, Length(F) - 1);
          for I := 1 to High(F) do
            Ops[I - 1] := FieldStr(F[I]);
          Emit('S x' + StrToHex(ShlexJoin(Ops)));
        end
        else
          raise Exception.Create('bad op ' + F[0]);
        if (Lex <> nil) and (Length(Parts) > 0) then
        begin
          for I := 0 to High(Parts) div 2 do
          begin
            Lex.FileNames := Concat(Lex.FileNames, [Parts[2 * I]]);
            Lex.FileTexts := Concat(Lex.FileTexts, [Parts[2 * I + 1]]);
          end;
          Parts := nil;
        end;
      except
        on E: EShlexTypeError do
        begin
          Emit('E TypeError x' + StrToHex(E.Message));
          Break;
        end;
        on E: EShlexIndexError do
        begin
          Emit('E IndexError x' + StrToHex(E.Message));
          Break;
        end;
        on E: EShlexError do
        begin
          Emit('E ValueError x' + StrToHex(E.Message));
          Break;
        end;
      end;
    end;
    Result := Out.DataString;
  finally
    Lex.Free;
    Out.Free;
  end;
end;

procedure TestGoldens;
var
  I, Shown: Integer;
  Got, Want: string;
begin
  Shown := 0;
  for I := 0 to ShlexCaseCount - 1 do
  begin
    Got := RunScript(ShlexScripts[I]);
    Want := HexToStr(ShlexExpected[I]);
    Check(Got = Want, Format('golden %d', [I]));
    if (Got <> Want) and (Shown < 15) then
    begin
      Inc(Shown);
      WriteLn('  script: ', ShlexScripts[I]);
      WriteLn('  want: ', Want);
      WriteLn('  got:  ', Got);
    end;
  end;
end;

{ The default sourcehook on a real file: open(newfile, "r") with
  universal newlines. Expected values recorded from CPython 3.12.13
  with the same file (x CR LF y # c CR LF z) and script. A relative
  directory with '/' works on every CI platform. }
procedure TestFileSource;
const
  Dir = 'shlex_test_tmp';
  WantTok: array[0..5] of string = ('a', 'x', 'y', 'z', 'b', '');
  WantLine: array[0..5] of Integer = (1, 2, 2, 3, 1, 1);
  WantFile: array[0..5] of string = ('main.sh', 'inc.sh', 'inc.sh',
    'inc.sh', 'main.sh', 'main.sh');
var
  FS: TFileStream;
  Data: string;
  L: TShlex;
  I: Integer;
  T: string;
begin
  ForceDirectories(Dir);
  Data := 'x'#13#10'y # c'#13#10'z';
  FS := TFileStream.Create(Dir + '/inc.sh', fmCreate);
  FS.WriteBuffer(Data[1], Length(Data));
  FS.Free;
  L := TShlex.Create(TShlexStringInput.Create('a source inc.sh b'),
    Dir + '/main.sh', True);
  try
    L.WhitespaceSplit := True;
    L.Source := 'source';
    L.HasSource := True;
    for I := 0 to 5 do
    begin
      Check(L.GetToken(T) and (T = WantTok[I]) and (L.LineNo = WantLine[I])
        and (L.InFile = Dir + '/' + WantFile[I]),
        Format('file source step %d (%s, %d, %s)', [I, T, L.LineNo, L.InFile]));
    end;
  finally
    L.Free;
  end;
  { A missing file: CPython raises FileNotFoundError; the RTL raises
    EFOpenError (documented deviation). }
  L := TShlex.Create(TShlexStringInput.Create('a source missing.sh'),
    Dir + '/main.sh', True);
  try
    L.WhitespaceSplit := True;
    L.Source := 'source';
    L.HasSource := True;
    try
      while L.NextToken(T) do ;
      Check(False, 'missing source file raises (no exception)');
    except
      on E: EFOpenError do
        Check(True, 'missing source file raises');
    end;
  finally
    L.Free;
  end;
  DeleteFile(Dir + '/inc.sh');
  RemoveDir(Dir);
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

  TestGoldens;
  TestFileSource;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
