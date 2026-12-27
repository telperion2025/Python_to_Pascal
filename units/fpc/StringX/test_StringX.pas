program test_StringX;

{ Console test runner for StringX. Expected values from real
  CPython 3.12 string output on 2026-12-11. Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, md5, PyTypes, Json, PyErrors, BigNum, StringX;

{$I string_format_goldens.inc}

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

function Utf8Of(Cp: Integer): string;
begin
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) + Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) + Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
end;

{ isidentifier() of Prefix with each code point, against the digests that
  src/identifier_tables.py prints }
procedure TestIdentifiers;

  function DigestAfter(const Prefix: string): string;
  var
    Answers: string;
    Cp: Integer;
  begin
    Answers := StringOfChar(#0, $110000);
    for Cp := 0 to $10FFFF do
      if StringX.PythonIsIdentifier(Prefix + Utf8Of(Cp)) then
        Answers[Cp + 1] := #1;
    Result := MD5Print(MD5String(Answers));
  end;

begin
  CheckStr('5e00041024bf18a42738314c6d2ad673', DigestAfter(''),
    'the characters that begin an identifier');
  CheckStr('f20d8aab608f0e8b43732af9c219679f', DigestAfter('a'),
    'the characters that follow in an identifier');
  Check(not StringX.PythonIsIdentifier('') and
    not StringX.PythonIsIdentifier('1a') and
    not StringX.PythonIsIdentifier('a b') and
    not StringX.PythonIsIdentifier('a'#$C3) and
    StringX.PythonIsIdentifier('a1_'#$C3#$A9), 'isidentifier');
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
  Fmt: TStringFormatter;
  Items: TFormatParseArray;
  Half2: Double;
  EMsg, EKey, EClass: string;
  Caught, CaughtKey: Boolean;

procedure ResetCatch;
begin
  EMsg := '';
  EKey := '';
  EClass := '';
  Caught := False;
  CaughtKey := False;
end;

function EncodeItems(const A: TFormatParseArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
    Result := Result + A[I].LiteralText + '|' +
      BoolToStr(A[I].HasField, True) + '|' + A[I].FieldName +
      '|' + A[I].FormatSpec + '|' + A[I].Conversion + ';';
end;

function Joined(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + '/';
    Result := Result + A[I];
  end;
end;

function IntText(const S: string): string;
var
  V: Int64;
begin
  try
    if PythonInt(S, V) then
      Result := IntToStr(V)
    else
      Result := 'ValueError';
  except
    on E: EPyOverflowError do
      Result := 'OverflowError';
  end;
end;

{ format() of integers that Int64 cannot hold, from Python 3.12 }
procedure TestBigFormats;
const
  Rows: array[0..14, 0..2] of string = (
    ('1180591620717411303424',
    '',
    '1180591620717411303424'),
    ('1180591620717411303424',
    'd',
    '1180591620717411303424'),
    ('1180591620717411303424',
    'x',
    '400000000000000000'),
    ('-1180591620717411303424',
    '#X',
    '-0X400000000000000000'),
    ('1180591620717411303424',
    '_b',
    '100_0000_0000_0000_0000_0000_0000_0000_0000_0000_0000_0000_0000_00' +
    '00_0000_0000_0000_0000'),
    ('1180591620717411303424',
    '+,',
    '+1,180,591,620,717,411,303,424'),
    ('-1180591620717411303424',
    '>40_d',
    '          -1_180_591_620_717_411_303_424'),
    ('1180591620717411303424',
    '.3e',
    '1.181e+21'),
    ('1180591620717411303424',
    '.0f',
    '1180591620717411303424'),
    ('-1180591620717411303424',
    '%',
    '-118059162071741130342400.000000%'),
    ('1180591620717411303424',
    'c',
    'OverflowError: Python int too large to convert to C long'),
    ('1180591620717411303424',
    '.2',
    'ValueError: Precision not allowed in integer format specifier'),
    ('1180591620717411303424',
    's',
    'ValueError: Unknown format code ''s'' for object of type ''int'''),
    ('-9223372036854775808',
    'x',
    '-8000000000000000'),
    ('1180591620717411303424',
    '060,d',
    '0,000,000,000,000,000,000,000,001,180,591,620,717,411,303,424'));
var
  F: TStringFormatter;
  I: Integer;

  function Try_(const Digits, Spec: string): string;
  begin
    try
      Result := F.FormatField(Json.JsonBigInt(Digits), Spec);
    except
      on E: EFormatterOverflowError do
        Result := 'OverflowError: ' + E.Message;
      on E: EFormatterValueError do
        Result := 'ValueError: ' + E.Message;
    end;
  end;

begin
  F := TStringFormatter.Create;
  try
    for I := 0 to High(Rows) do
      CheckStr(Rows[I, 2], Try_(Rows[I, 0], Rows[I, 1]),
        'format(' + Rows[I, 0] + ', ' + Rows[I, 1] + ')');
    CheckStr('OverflowError: int too large to convert to float',
      Try_('1' + StringOfChar('0', 400), '.2f'), 'format: too large');
    CheckStr('inf%', Try_('1' + StringOfChar('0', 307), '%'),
      'format: too large for a percentage');
  finally
    F.Free;
  end;
end;

{ int() of a str, as CPython 3.12.13 answers }
procedure TestIntOfStr;

  function BigText(const S: string): string;
  var
    V: TBigNum;
    Small: Int64;
  begin
    try
      if not StringX.PythonBigOfStr(S, V) then
        Result := 'ValueError'
      else
        Result := BigNum.BigToString(V);
      { a number that fits is the same from both functions }
      if (Length(Result) < 18) and (StringX.PythonIntOfStr(S, Small) <>
        (Result <> 'ValueError')) then
        Result := Result + ' but not as Int64';
    except
      on E: EPyValueError do
        Result := E.Message;
    end;
  end;

begin
  CheckStr('12', BigText(#$D9#$A1#$D9#$A2), 'Arabic digits');
  CheckStr('10', BigText(#$C2#$A0'1_0'), 'no-break space');
  CheckStr('-7', BigText(#9'-7'#$E2#$80#$83), 'em space');
  CheckStr('90', BigText(#$F0#$9D#$9F#$97'0'), 'mathematical digit');
  CheckStr('ValueError', BigText(#28'5'), 'the character 28');
  CheckStr('ValueError', BigText('5'#127), 'the character 127');
  CheckStr('ValueError', BigText(#$C2#$B2), 'superscript two');
  CheckStr('ValueError', BigText('1__0'), 'two underscores');
  CheckStr('ValueError', BigText('_1'), 'underscore first');
  CheckStr('ValueError', BigText('+ 5'), 'space after the sign');
  CheckStr('ValueError', BigText('+-5'), 'two signs');
  CheckStr('ValueError', BigText('1 2'), 'space inside');
  CheckStr('ValueError', BigText('5'#0), 'zero byte');
  CheckStr('ValueError', BigText(''), 'empty');
  CheckStr('123456789012345678901234567890',
    BigText('123456789012345678901234567890'), 'big');
  CheckStr('ValueError', BigText(StringOfChar('9', 4301) + 'x'),
    'long and wrong');
  CheckStr('Exceeds the limit (4300 digits) for integer string ' +
    'conversion: value has 4301 digits; use sys.set_int_max_str_digits() ' +
    'to increase the limit', BigText(StringOfChar('9', 4301)), 'too long');
end;

{ "!TypeName: message" for an error of the formatter }
function FormatError(E: Exception): string;
var
  Name: string;
begin
  Name := 'ValueError';
  if E is EFormatterKeyError then
    Name := 'KeyError'
  else if E is EFormatterIndexError then
    Name := 'IndexError'
  else if E is EFormatterAttributeError then
    Name := 'AttributeError'
  else if E is EFormatterTypeError then
    Name := 'TypeError'
  else if E is EFormatterOverflowError then
    Name := 'OverflowError';
  Result := '!' + Name + ': ' + E.Message;
end;

{ format() and Formatter().format, recorded from CPython }
procedure TestFormatGoldens;
var
  F: TStringFormatter;
  V, Names: TJsonValue;
  Got: string;
  I: Integer;
begin
  F := TStringFormatter.Create;
  for I := 0 to High(cFormatCases) do
  begin
    V := Json.JsonParse(cFormatCases[I]);
    try
      Got := F.FormatField(V.Items[0], V.Items[1].StringValue);
    except
      on E: EStringFormatterError do
        Got := FormatError(E);
    end;
    CheckStr(V.Items[2].StringValue, Got, 'format ' + cFormatCases[I]);
  end;
  Names := Json.JsonParse(cFormatNames);
  for I := 0 to High(cFormatTexts) do
  begin
    V := Json.JsonParse(cFormatTexts[I]);
    try
      Got := F.Format(V.Items[0].StringValue, [Json.JsonInt(5),
        Json.JsonString('x')], Names.Keys, Names.Values);
    except
      on E: EStringFormatterError do
        Got := FormatError(E);
    end;
    CheckStr(V.Items[1].StringValue, Got, 'Formatter ' + cFormatTexts[I]);
  end;
  F.Free;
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

  { ---- Formatter (PEP 3101); goldens from CPython 3.12 ---- }
  Fmt := TStringFormatter.Create;
  CheckStr('255', Fmt.FormatField(JsonInt(255), ''), 'fmt int empty');
  CheckStr('  255', Fmt.FormatField(JsonInt(255), '5d'), 'fmt int 5d');
  CheckStr('+0255', Fmt.FormatField(JsonInt(255), '+05d'), 'fmt int +05d');
  CheckStr('0xff', Fmt.FormatField(JsonInt(255), '#x'), 'fmt int #x');
  CheckStr('0x0000ff', Fmt.FormatField(JsonInt(255), '#08x'), 'fmt int #08x');
  CheckStr('-00000ff', Fmt.FormatField(JsonInt(-255), '08x'), 'fmt int -255 08x');
  CheckStr('2.550e+02', Fmt.FormatField(JsonInt(255), '.3e'), 'fmt int .3e');
  CheckStr('25500.000000%', Fmt.FormatField(JsonInt(255), '%'), 'fmt int %');
  CheckStr('1,234,567', Fmt.FormatField(JsonInt(1234567), ',d'), 'fmt int ,d');
  CheckStr('1234_5678', Fmt.FormatField(JsonInt($12345678), '_x'), 'fmt int _x');
  CheckStr('-0042', Fmt.FormatField(JsonInt(-42), '=05'), 'fmt int =05');
  CheckStr('+  42', Fmt.FormatField(JsonInt(42), '=+5'), 'fmt int =+5');
  CheckStr('A', Fmt.FormatField(JsonInt(65), 'c'), 'fmt int c');
  CheckStr('0000A', Fmt.FormatField(JsonInt(65), '05c'), 'fmt int 05c');
  CheckStr('1.5', Fmt.FormatField(JsonNumber(1.5), ''), 'fmt float empty');
  CheckStr('1.50', Fmt.FormatField(JsonNumber(1.5), '.2f'), 'fmt float .2f');
  CheckStr('2', Fmt.FormatField(JsonNumber(1.5), '.0f'), 'fmt float .0f half-even');
  CheckStr('0.12', Fmt.FormatField(JsonNumber(0.125), '.2f'), 'fmt float 0.125 .2f');
  CheckStr('0.38', Fmt.FormatField(JsonNumber(0.375), '.2f'), 'fmt float 0.375 .2f');
  CheckStr('1.00', Fmt.FormatField(JsonNumber(1.005), '.2f'), 'fmt float 1.005 .2f');
  CheckStr('2.67', Fmt.FormatField(JsonNumber(2.675), '.2f'), 'fmt float 2.675 .2f');
  CheckStr('123456.79', Fmt.FormatField(JsonNumber(123456.789), '.2f'), 'fmt float .2f big');
  CheckStr('100000000000000000000.000000', Fmt.FormatField(JsonNumber(1E20), 'f'), 'fmt float 1e20 f');
  CheckStr('1e+20', Fmt.FormatField(JsonNumber(1E20), 'g'), 'fmt float 1e20 g');
  CheckStr('1e-05', Fmt.FormatField(JsonNumber(0.00001), 'g'), 'fmt float 1e-05 g');
  CheckStr('0.0001', Fmt.FormatField(JsonNumber(0.0001), 'g'), 'fmt float 0.0001 g');
  CheckStr('1.23457e+06', Fmt.FormatField(JsonNumber(1234567.0), 'g'), 'fmt float g thresh');
  CheckStr('1.50000', Fmt.FormatField(JsonNumber(1.5), '#g'), 'fmt float #g');
  CheckStr('100.000', Fmt.FormatField(JsonNumber(100.0), '#g'), 'fmt float 100 #g');
  CheckStr('000001.500', Fmt.FormatField(JsonNumber(1.5), '010.3f'), 'fmt float 010.3f');
  CheckStr('29.00%', Fmt.FormatField(JsonNumber(0.29), '.2%'), 'fmt float .2%');
  CheckStr('0,001,234.50', Fmt.FormatField(JsonNumber(1234.5), '012,.2f'), 'fmt float grouped zero');
  CheckStr('-0', Fmt.FormatField(JsonNumber(-0.0), 'g'), 'fmt float -0.0 g');
  CheckStr('-0.0', Fmt.FormatField(JsonNumber(-0.0), ''), 'fmt float -0.0 empty');
  CheckStr('4.89e+02', Fmt.FormatField(JsonNumber(488.9), '.3'), 'fmt float empty .3');
  CheckStr('489', Fmt.FormatField(JsonNumber(488.9), '.3g'), 'fmt float .3g');
  CheckStr('abc00', Fmt.FormatField(JsonString('abc'), '05s'), 'fmt str 05s');
  CheckStr(' abc  ', Fmt.FormatField(JsonString('abc'), '^6'), 'fmt str ^6');
  CheckStr('ab   ', Fmt.FormatField(JsonString('abc'), '5.2s'), 'fmt str 5.2s');
  CheckStr('True', Fmt.FormatField(JsonBool(True), ''), 'fmt bool empty');
  CheckStr('    1', Fmt.FormatField(JsonBool(True), '5'), 'fmt bool 5');
  CheckStr('1.00', Fmt.FormatField(JsonBool(True), '.2f'), 'fmt bool .2f');
  CheckStr('None', Fmt.FormatField(JsonNull, ''), 'fmt none empty');
  CheckStr('[1, 2]', Fmt.FormatField(JsonArray([JsonInt(1), JsonInt(2)]), ''), 'fmt list empty');
  { float via runtime division (FPC folds literal division) }
  Half2 := 5.0; Half2 := Half2 / 2.0;
  CheckStr('2', Fmt.FormatField(JsonNumber(Half2), '.0f'), 'fmt runtime div');

  ResetCatch;
  try Fmt.FormatField(JsonInt(5), '.3d');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EFormatterValueError', EClass, 'fmt int .3d class');
  CheckStr('Precision not allowed in integer format specifier', EMsg, 'fmt int .3d msg');
  ResetCatch;
  try Fmt.FormatField(JsonString('abc'), 'd');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Unknown format code ''d'' for object of type ''str''', EMsg, 'fmt str d msg');
  ResetCatch;
  try Fmt.FormatField(JsonNumber(1.5), ',s');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Cannot specify '','' with ''s''.', EMsg, 'fmt float ,s msg');
  ResetCatch;
  try Fmt.FormatField(JsonInt(5), '012,_d');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Cannot specify both '','' and ''_''.', EMsg, 'fmt both grouping msg');
  ResetCatch;
  try Fmt.FormatField(JsonNull, '>8');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EFormatterTypeError', EClass, 'fmt none class');
  CheckStr('unsupported format string passed to NoneType.__format__', EMsg, 'fmt none msg');
  ResetCatch;
  try Fmt.FormatField(JsonInt(65), '+c');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Sign not allowed with integer format specifier ''c''', EMsg, 'fmt +c msg');
  ResetCatch;
  try Fmt.FormatField(JsonInt(-1), 'c');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EFormatterOverflowError', EClass, 'fmt -1 c class');
  CheckStr('%c arg not in range(0x110000)', EMsg, 'fmt -1 c msg');

  { vformat }
  CheckStr('1 and two', Fmt.Format('{x} and {y}', [], SA(['x', 'y']),
    [JsonInt(1), JsonString('two')]), 'vformat named');
  CheckStr('a b', Fmt.Format('{} {}',
    [JsonString('a'), JsonString('b')]), 'vformat auto');
  CheckStr('a b a', Fmt.Format('{0} {1} {0}',
    [JsonString('a'), JsonString('b')]), 'vformat manual');
  CheckStr('    x', Fmt.Format('{0:{1}}',
    [JsonString('x'), JsonString('>5')]), 'vformat nested spec');
  CheckStr('x    ', Fmt.Format('{:{}}',
    [JsonString('x'), JsonInt(5)]), 'vformat nested auto spec');
  CheckStr('''hi''', Fmt.Format('{x!r}', [], SA(['x']),
    [JsonString('hi')]), 'vformat conv r');
  CheckStr('42', Fmt.Format('{x!s}', [], SA(['x']),
    [JsonInt(42)]), 'vformat conv s');
  CheckStr('20', Fmt.Format('{0[1]}',
    [JsonArray([JsonInt(10), JsonInt(20), JsonInt(30)])]), 'vformat index');
  CheckStr('5', Fmt.Format('{0.real}', [JsonInt(5)]), 'vformat attr real');
  CheckStr('{literal} x', Fmt.Format('{{literal}} {}',
    [JsonString('x')]), 'vformat escapes');
  ResetCatch;
  try Fmt.Format('{0} {}', [JsonString('a'), JsonString('b')]);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('cannot switch from manual field specification to automatic field numbering',
    EMsg, 'vformat manual-auto msg');
  ResetCatch;
  try Fmt.Format('{z}', [], SA(['x']), [JsonInt(1)]);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EFormatterKeyError', EClass, 'vformat missing key class');
  CheckStr('''z''', EMsg, 'vformat missing key msg');
  ResetCatch;
  try Fmt.Format('{x!q}', [], SA(['x']), [JsonInt(1)]);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Unknown conversion specifier q', EMsg, 'vformat bad conv msg');
  ResetCatch;
  try Fmt.Format('abc {', []);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Single ''{'' encountered in format string', EMsg, 'vformat single brace msg');
  ResetCatch;
  try Fmt.Format('{0:{1:{2}}}', [JsonString('x'), JsonString(''), JsonString('')]);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Max string recursion exceeded', EMsg, 'vformat deep nest msg');

  { parse tuples }
  Items := Fmt.Parse('a{0!r:>5}b{{c}}');
  CheckStr('a|True|0|>5|r;b{|False|||;c}|False|||;',
    EncodeItems(Items), 'parse tuples golden');
  Items := Fmt.Parse('{{{0}}}');
  CheckStr('{|False|||;|True|0||;}|False|||;',
    EncodeItems(Items), 'parse escapes golden');
  Items := Fmt.Parse('');
  Check(Length(Items) = 0, 'parse empty golden');
  ResetCatch;
  try Fmt.Parse('{0{1}}');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('unexpected ''{'' in field name', EMsg, 'parse brace in name msg');
  Fmt.Free;

  { lone surrogates (kept as their 3-byte encoding) repr as \uXXXX,
    as CPython 3.12.13 does: repr('\ud800'), ascii('\udfff\xe9'),
    repr('a\udc80b') }
  CheckStr('''\ud800''', PythonReprStr(#$ED#$A0#$80), 'repr lone surrogate');
  CheckStr('''\udfff\xe9''', PythonAsciiStr(#$ED#$BF#$BF#$C3#$A9),
    'ascii lone surrogate');
  CheckStr('''a\udc80b''', PythonReprStr('a' + #$ED#$B2#$80 + 'b'),
    'repr embedded surrogate');

  { repr escapes exactly what str.isprintable() rejects (CPython 3.12,
    Unicode 15.0): Zs other than space, Cf, Co, Cn; letters stay }
  CheckStr('''a\u3000b''', PythonReprStr('a' + #$E3#$80#$80 + 'b'),
    'repr ideographic space');
  CheckStr('''\xa0''', PythonReprStr(#$C2#$A0), 'repr no-break space');
  CheckStr('''\xad''', PythonReprStr(#$C2#$AD), 'repr soft hyphen (Cf)');
  CheckStr('''\u0378''', PythonReprStr(#$CD#$B8), 'repr unassigned (Cn)');
  CheckStr('''\ue000''', PythonReprStr(#$EE#$80#$80), 'repr private use');
  CheckStr('''\u0600''', PythonReprStr(#$D8#$80), 'repr arabic number sign');
  CheckStr('''\U000e0001''', PythonReprStr(#$F3#$A0#$80#$81),
    'repr language tag');
  CheckStr('''' + #$F0#$9F#$98#$80 + '''', PythonReprStr(#$F0#$9F#$98#$80),
    'repr emoji printable');
  CheckStr('''' + #$E0#$A4#$85 + '''', PythonReprStr(#$E0#$A4#$85),
    'repr devanagari printable');

  { tuples (FPC addition: PyTuple-tagged arrays), as CPython 3.12.13:
    repr((1,)), repr(()), repr((1, 'a')), str((None,)) }
  CheckStr('(1,)', PythonReprOf(PyTuple([JsonInt(1)])), 'repr 1-tuple');
  CheckStr('()', PythonReprOf(PyTuple([])), 'repr empty tuple');
  CheckStr('(1, ''a'')', PythonReprOf(PyTuple([JsonInt(1), JsonString('a')])),
    'repr 2-tuple');
  CheckStr('(None,)', PythonStrOf(PyTuple([JsonNull])), 'str 1-tuple');
  CheckStr('[1]', PythonReprOf(JsonArray([JsonInt(1)])), 'list stays list');

  { empty presentation type with a precision keeps '.0':
    format(0.0, '.3'), format(5.0, '.3'), format(1e20, '.3') }
  Fmt := TStringFormatter.Create;
  try
    CheckStr('0.0', Fmt.FormatField(JsonNumber(0.0), '.3'), 'fmt 0.0 .3');
    CheckStr('5.0', Fmt.FormatField(JsonNumber(5.0), '.3'), 'fmt 5.0 .3');
    CheckStr('1e+20', Fmt.FormatField(JsonNumber(1e20), '.3'), 'fmt 1e20 .3');
  finally
    Fmt.Free;
  end;

  { repr(bytes), bytes.split(), str.split(), int() }
  CheckStr('b''a\\b\t\n\r\x00\x7f\xff''',
    PythonReprBytes('a\b'#9#10#13#0#127#255), 'repr bytes');
  CheckStr('b"it''s"', PythonReprBytes('it''s'), 'repr bytes quote');
  CheckStr('b''it\''s"''', PythonReprBytes('it''s"'),
    'repr bytes both quotes');
  CheckStr('a/b'#28'c/d', Joined(PythonSplit(#9' a'#11'b'#28'c'#12'd ')),
    'split of bytes');
  CheckStr('a/b/c/d/e'#$C2#$A1, Joined(PythonSplit('a'#28'b'#$C2#$A0'c' +
    #$E2#$80#$A8#$E3#$80#$80'd'#$C2#$85'e'#$C2#$A1, True)), 'split of str');
  CheckStr('', Joined(PythonSplit(' ')), 'split of nothing');
  CheckStr('12 -1000 5 -9223372036854775808 9223372036854775807',
    IntText('12') + ' ' + IntText(' -1_000'#10) + ' ' + IntText('+005') +
    ' ' + IntText('-9223372036854775808') + ' ' +
    IntText('9223372036854775807'), 'int');
  CheckStr('ValueError ValueError ValueError ValueError ValueError ' +
    'ValueError', IntText('') + ' ' + IntText('_1') + ' ' + IntText('1_') +
    ' ' + IntText('1__0') + ' ' + IntText('- 1') + ' ' + IntText('0x1'),
    'int of no number');
  { integers that Int64 cannot hold, in repr() and with % }
  CheckStr('[1180591620717411303424, -1180591620717411303424]',
    StringX.PythonReprOf(Json.JsonArray([
    Json.JsonBigInt('1180591620717411303424'),
    Json.JsonBigInt('-1180591620717411303424')])), 'repr of big integers');
  CheckStr('1180591620717411303424|-400000000000000000|' +
    '0o200000000000000000000000|       +1180591620717411303424|' +
    '1180591620717411303424|0001180591620717411303424',
    StringX.PercentFormat('%d|%x|%#o|%+30d|%s|%.25d', StringX.PyTuple([
    Json.JsonBigInt('1180591620717411303424'),
    Json.JsonBigInt('-1180591620717411303424'),
    Json.JsonBigInt('1180591620717411303424'),
    Json.JsonBigInt('1180591620717411303424'),
    Json.JsonBigInt('1180591620717411303424'),
    Json.JsonBigInt('1180591620717411303424')])), 'big integers with %');
  CheckStr('OverflowError OverflowError', IntText('9223372036854775808') +
    ' ' + IntText('-9223372036854775809'), 'int out of range');

  TestIdentifiers;
  TestBigFormats;
  TestIntOfStr;
  TestFormatGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
