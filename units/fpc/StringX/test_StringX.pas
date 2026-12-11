program test_StringX;

{ Console test runner for StringX. Expected values from real
  CPython 3.12 string output on 2026-12-11. Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, StringX;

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

function SA(const S: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 0 to High(S) do
    Result[I] := S[I];
end;

function JoinArr(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + A[I];
  end;
end;

var
  T: TTemplate;
  EMsg, EKey: string;
  Caught, CaughtKey: Boolean;

procedure ResetCatch;
begin
  EMsg := '';
  EKey := '';
  Caught := False;
  CaughtKey := False;
end;

begin
  PassCount := 0;
  FailCount := 0;

  { module constants (CPython string.*) }
  CheckStr(' ' + #9 + #10 + #13 + #11 + #12, Whitespace, 'whitespace golden');
  CheckStr('abcdefghijklmnopqrstuvwxyz', AsciiLowercase, 'ascii_lowercase golden');
  CheckStr('ABCDEFGHIJKLMNOPQRSTUVWXYZ', AsciiUppercase, 'ascii_uppercase golden');
  CheckStr('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ', AsciiLetters,
    'ascii_letters golden');
  CheckStr('0123456789', Digits, 'digits golden');
  CheckStr('0123456789abcdefABCDEF', HexDigits, 'hexdigits golden');
  CheckStr('01234567', OctDigits, 'octdigits golden');
  CheckStr('!"#$%&''()*+,-./:;<=>?@[' + #92 + ']^_`{|}~', Punctuation,
    'punctuation golden');
  CheckStr('0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ' +
    '!"#$%&''()*+,-./:;<=>?@[' + #92 + ']^_`{|}~ ' + #9 + #10 + #13 + #11 + #12,
    Printable, 'printable golden');
  CheckInt(100, Length(Printable), 'printable len golden');

  { capwords }
  CheckStr('Abc Def', Capwords('  aBc  dEf '), 'capwords golden');
  CheckStr('', Capwords(''), 'capwords empty golden');
  CheckStr('', Capwords('   '), 'capwords blank golden');
  CheckStr('A--B--C', Capwords('a--b--c', '--'), 'capwords sep golden');
  CheckStr('Hello World', Capwords('HELLO WORLD'), 'capwords upper golden');
  ResetCatch;
  try
    Capwords('abc', '');
  except
    on E: EStringTemplateError do begin Caught := True; EMsg := E.Message; end;
  end;
  Check(Caught, 'capwords empty sep raises golden');
  CheckStr('empty separator', EMsg, 'capwords empty sep msg golden');

  { substitute basics }
  T := TTemplate.Create('Hello $name!');
  CheckStr('Hello World!', T.Substitute(SA(['name']), SA(['World'])),
    'substitute simple golden');
  CheckStr('Hello $name!', T.TemplateText, 'template text golden');
  CheckStr('$', T.Delimiter, 'default delimiter golden');
  T.Free;

  T := TTemplate.Create('${name}xyz');
  CheckStr('abxyz', T.Substitute(SA(['name']), SA(['ab'])),
    'substitute braced golden');
  T.Free;

  T := TTemplate.Create('a $$ b');
  CheckStr('a $ b', T.Substitute(SA([]), SA([])), 'substitute escape golden');
  T.Free;

  T := TTemplate.Create('$a$b');
  CheckStr('12', T.Substitute(SA(['a', 'b']), SA(['1', '2'])),
    'substitute adjacent golden');
  T.Free;

  { greedy identifier + KeyError }
  T := TTemplate.Create('$namexyz');
  ResetCatch;
  try
    T.Substitute(SA(['name']), SA(['ab']));
  except
    on E: EStringTemplateKeyError do
    begin CaughtKey := True; EMsg := E.Message; EKey := E.KeyName; end;
  end;
  Check(CaughtKey, 'greedy missing key raises golden');
  CheckStr('namexyz', EKey, 'greedy key name golden');
  CheckStr('''namexyz''', EMsg, 'greedy key msg golden');
  T.Free;

  { case-sensitive lookup despite IGNORECASE pattern }
  T := TTemplate.Create('$USER');
  ResetCatch;
  try
    T.Substitute(SA(['user']), SA(['x']));
  except
    on E: EStringTemplateKeyError do
    begin CaughtKey := True; EMsg := E.Message; EKey := E.KeyName; end;
  end;
  Check(CaughtKey, 'case key raises golden');
  CheckStr('''USER''', EMsg, 'case key msg golden');
  CheckStr('x', T.Substitute(SA(['USER']), SA(['x'])), 'case key hit golden');
  T.Free;

  { invalid placeholders: line/col formula }
  T := TTemplate.Create('a $ b');
  ResetCatch;
  try
    T.Substitute(SA([]), SA([]));
  except
    on E: EStringTemplateError do begin Caught := True; EMsg := E.Message; end;
  end;
  Check(Caught, 'invalid1 raises golden');
  CheckStr('Invalid placeholder in string: line 1, col 3', EMsg,
    'invalid1 msg golden');
  T.Free;

  T := TTemplate.Create('ab' + Chr(10) + '$ x');
  ResetCatch;
  try
    T.Substitute(SA([]), SA([]));
  except
    on E: EStringTemplateError do begin Caught := True; EMsg := E.Message; end;
  end;
  CheckStr('Invalid placeholder in string: line 2, col 1', EMsg,
    'invalid2 msg golden');
  T.Free;

  T := TTemplate.Create('ab' + Chr(10) + 'xy $');
  ResetCatch;
  try
    T.Substitute(SA([]), SA([]));
  except
    on E: EStringTemplateError do begin Caught := True; EMsg := E.Message; end;
  end;
  CheckStr('Invalid placeholder in string: line 2, col 4', EMsg,
    'invalid3 msg golden');
  T.Free;

  { unicode prefix: col counts codepoints, not bytes }
  T := TTemplate.Create('h' + Chr($C3) + Chr($A9) + 'llo $ x');
  ResetCatch;
  try
    T.Substitute(SA([]), SA([]));
  except
    on E: EStringTemplateError do begin Caught := True; EMsg := E.Message; end;
  end;
  CheckStr('Invalid placeholder in string: line 1, col 7', EMsg,
    'invalid unicode msg golden');
  T.Free;

  { safe_substitute }
  T := TTemplate.Create('hi $missing end');
  CheckStr('hi $missing end', T.SafeSubstitute(SA([]), SA([])),
    'safe missing golden');
  T.Free;

  T := TTemplate.Create('a $ b ${} ${a-b}');
  CheckStr('a $ b ${} ${a-b}',
    T.SafeSubstitute(SA(['a']), SA(['A'])), 'safe invalid golden');
  T.Free;

  T := TTemplate.Create('$9x');
  CheckStr('$9x', T.SafeSubstitute(SA([]), SA([])), 'safe dollar9 golden');
  T.Free;

  T := TTemplate.Create('${a-b}');
  CheckStr('${a-b}', T.SafeSubstitute(SA(['a']), SA(['A'])),
    'safe bracedbad golden');
  T.Free;

  { mapping + kwargs priority (ChainMap) }
  T := TTemplate.Create('$a $b');
  CheckStr('K M', T.Substitute(SA(['a', 'b']), SA(['M', 'M']),
    SA(['a']), SA(['K'])), 'kw priority golden');
  CheckStr('M M', T.Substitute(SA(['a', 'b']), SA(['M', 'M'])),
    'mapping only golden');
  T.Free;

  { custom delimiter }
  T := TTemplate.Create('%x %% %y');
  T.Delimiter := '%';
  CheckStr('1 % 2', T.Substitute(SA(['x', 'y']), SA(['1', '2'])),
    'custom delimiter golden');
  T.Free;

  { is_valid / get_identifiers }
  T := TTemplate.Create('a $x ${y} $$');
  Check(T.IsValid, 'is_valid true golden');
  T.Free;

  T := TTemplate.Create('a $');
  Check(not T.IsValid, 'is_valid false golden');
  T.Free;

  T := TTemplate.Create('$b ${a} $b $$ $c');
  CheckStr('b,a,c', JoinArr(T.GetIdentifiers), 'get_identifiers golden');
  T.Free;

  T := TTemplate.Create('no placeholders');
  CheckStr('', JoinArr(T.GetIdentifiers), 'get_identifiers empty golden');
  CheckStr('no placeholders', T.Substitute(SA([]), SA([])),
    'substitute literal golden');
  T.Free;

  { empty delimiter precondition }
  T := TTemplate.Create('$a');
  T.Delimiter := '';
  ResetCatch;
  try
    T.Substitute(SA(['a']), SA(['1']));
  except
    on E: EStringTemplateError do begin Caught := True; EMsg := E.Message; end;
  end;
  Check(Caught, 'empty delimiter raises golden');
  CheckStr('delimiter must not be empty', EMsg, 'empty delimiter msg golden');
  T.Free;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
