program test_Json;

{ Console test runner for the Json unit.
  Golden values were generated from real CPython 3.12 (Lib/json) on
  2026-12-06. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MathX, Json;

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

procedure CheckNear(Expected, Actual: Double; const What: string);
begin
  Check(Abs(Expected - Actual) <= 1e-12 + Abs(Expected) * 1e-12, What +
    Format(' (expected %.17g, got %.17g)', [Expected, Actual]));
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual, What +
    Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

var
  V: TJsonValue;
  Third: Double;
  One: Double;
  SaveDecSep, SaveThouSep: Char;

begin
  PassCount := 0;
  FailCount := 0;

  // === Parse goldens ===

  V := JsonParse('{"a": 1, "b": [1, 2]}');
  Check(V.Kind = jkObject, 'parse object kind');
  CheckNear(1.0, JsonGet(V, 'a').NumberValue, 'parse object field golden');
  Check(JsonGet(V, 'b').Items[1].NumberValue = 2, 'parse nested array golden');
  V := JsonParse('[1, [2, 3], {"x": null}]');
  Check((V.Kind = jkArray) and (Length(V.Items) = 3) and
    (V.Items[2].Kind = jkObject), 'parse nested golden');
  Check(JsonParse('true').BoolValue, 'parse true golden');
  Check(not JsonParse('false').BoolValue, 'parse false golden');
  Check(JsonParse('null').Kind = jkNull, 'parse null golden');
  CheckNear(123.0, JsonParse('123').NumberValue, 'parse int golden');
  CheckNear(-0.5, JsonParse('-0.5').NumberValue, 'parse negative golden');
  CheckNear(1500.0, JsonParse('1.5e3').NumberValue, 'parse exponent golden');
  Check(MathX.IsNaN(JsonParse('NaN').NumberValue), 'parse NaN golden');
  Check(MathX.IsInf(JsonParse('-Infinity').NumberValue) and
    (JsonParse('-Infinity').NumberValue < 0), 'parse -Infinity golden');
  CheckStr('hi', JsonParse('"hi"').StringValue, 'parse string golden');
  CheckStr('a' + #10 + 'b' + #9 + '"q"' + #8,
    JsonParse('"a\nb\t\"q\"\b"').StringValue, 'parse escapes golden');
  CheckStr(Chr($C3) + Chr($A9),
    JsonParse('"\u00e9"').StringValue, 'parse unicode escape golden');
  CheckStr(Chr($F0) + Chr($9F) + Chr($98) + Chr($80),
    JsonParse('"\ud83d\ude00"').StringValue, 'parse surrogate pair golden');
  { duplicate keys: last wins, single entry }
  V := JsonParse('{"a": 1, "a": 2}');
  Check((Length(V.Keys) = 1) and (JsonGet(V, 'a').NumberValue = 2),
    'duplicate keys last wins golden');
  CheckNear(1.2345678901234568e29,
    JsonParse('123456789012345678901234567890').NumberValue,
    'parse big int precision golden');

  // === Dump goldens ===

  CheckStr('{"a": 1, "b": [1, 2]}',
    JsonDump(JsonParse('{"a": 1, "b": [1, 2]}')), 'dump default separators golden');
  CheckStr('{"a":1,"b":[1,2]}',
    JsonDump(JsonParse('{"a": 1, "b": [1, 2]}'), -1, True),
    'dump compact golden');
  CheckStr('{' + #10 + '  "a": [' + #10 + '    1,' + #10 + '    2' + #10 +
    '  ],' + #10 + '  "b": []' + #10 + '}',
    JsonDump(JsonParse('{"a": [1, 2], "b": []}'), 2),
    'dump indent=2 golden');
  CheckStr('{' + #10 + '"a": 1' + #10 + '}',
    JsonDump(JsonParse('{"a": 1}'), 0), 'dump indent=0 golden');
  CheckStr('{' + #10 + '  "a":[' + #10 + '    1' + #10 + '  ]' + #10 + '}',
    JsonDump(JsonParse('{"a": [1]}'), 2, True),
    'dump indent+compact separators golden');
  { String-indent goldens (CPython dumps indent=<str>) }
  V := JsonObject(['a'], [JsonArray([JsonInt(1), JsonInt(2)])]);
  CheckStr('{' + #10 + #9 + '"a": [' + #10 + #9 + #9 + '1,' + #10 +
    #9 + #9 + '2' + #10 + #9 + ']' + #10 + '}',
    JsonDumpWithIndent(V, #9), 'dump tab indent golden');
  V := JsonArray([JsonInt(1), JsonArray([JsonInt(2)])]);
  CheckStr('[' + #10 + '1,' + #10 + '[' + #10 + '2' + #10 + ']' + #10 + ']',
    JsonDumpWithIndent(V, ''), 'dump empty indent unit golden');
  V := JsonObject(['b', 'a'],
    [JsonInt(1), JsonObject(['x'], [JsonInt(1)])]);
  CheckStr('{' + #10 + '--"a": {' + #10 + '----"x": 1' + #10 + '--},' +
    #10 + '--"b": 1' + #10 + '}',
    JsonDumpWithIndent(V, '--', True, True),
    'dump dash indent sorted golden');

  V := JsonObject(['b', 'a'],
    [JsonInt(1), JsonInt(2)]);
  CheckStr('{"a": 2, "b": 1}', JsonDump(V, -1, False, True, True),
    'dump sort_keys golden');
  CheckStr('"h\u00e9llo\u2192"',
    JsonDump(JsonString(Chr($68) + Chr($C3) + Chr($A9) + 'llo' +
      Chr($E2) + Chr($86) + Chr($92))),
    'dump ensure_ascii golden');
  CheckStr('"' + Chr($68) + Chr($C3) + Chr($A9) + 'llo' +
      Chr($E2) + Chr($86) + Chr($92) + '"',
    JsonDump(JsonString(Chr($68) + Chr($C3) + Chr($A9) + 'llo' +
      Chr($E2) + Chr($86) + Chr($92)), -1, False, False),
    'dump ensure_ascii=False golden');

  CheckStr('0.1', JsonDump(JsonNumber(0.1)), 'dump 0.1 golden');
  CheckStr('1.0', JsonDump(JsonNumber(1.0)), 'dump 1.0 golden');
  CheckStr('1e+20', JsonDump(JsonNumber(1e20)), 'dump 1e20 golden');
  CheckStr('1e-05', JsonDump(JsonNumber(1e-5)), 'dump 1e-05 golden');
  CheckStr('100.0', JsonDump(JsonNumber(100.0)), 'dump 100.0 golden');
  CheckStr('1e+16', JsonDump(JsonNumber(1e16)), 'dump 1e16 golden');
  CheckStr('2.5e-10', JsonDump(JsonNumber(2.5e-10)), 'dump 2.5e-10 golden');
  CheckStr('123456789.12345679',
    JsonDump(JsonNumber(123456789.12345679)), 'dump long float golden');
  One := 1.0;
  Third := One / 3.0;
  CheckStr('0.3333333333333333', JsonDump(JsonNumber(Third)),
    'dump 1/3 golden');
  CheckStr('NaN', JsonDump(JsonNumber(MathX.NaN)), 'dump NaN golden');
  CheckStr('Infinity', JsonDump(JsonNumber(MathX.Inf)),
    'dump Infinity golden');
  CheckStr('-Infinity', JsonDump(JsonNumber(-MathX.Inf)),
    'dump -Infinity golden');
  CheckStr('[1,2.5,true,null,"x"]',
    JsonDump(JsonParse('[1, 2.5, true, null, "x"]'), -1, True),
    'roundtrip compact golden');

  // === Errors ===

  try
    JsonParse('01');
    Check(False, 'leading zero raises (no exception)');
  except
    on E: EJsonError do
      Check(E.Message = 'Extra data: line 1 column 2 (char 1)',
        'leading zero raises');
  end;
  try
    JsonParse('[1,]');
    Check(False, 'trailing comma array raises (no exception)');
  except
    on E: EJsonError do
      Check(E.Message =
        'Illegal trailing comma before end of array: line 1 column 3 (char 2)',
        'trailing comma array raises');
  end;
  try
    JsonParse('{a: 1}');
    Check(False, 'unquoted key raises (no exception)');
  except
    on E: EJsonError do
      Check(E.Message =
        'Expecting property name enclosed in double quotes: line 1 column 2 (char 1)',
        'unquoted key raises');
  end;
  try
    JsonParse('1 2');
    Check(False, 'extra data raises (no exception)');
  except
    on E: EJsonError do
      Check((E.Message = 'Extra data: line 1 column 3 (char 2)') and
        (E.Position = 2), 'extra data raises');
  end;
  try
    JsonParse('"a' + #9 + 'b"');
    Check(False, 'control character raises (no exception)');
  except
    on E: EJsonError do
      Check(E.Message =
        'Invalid control character at: line 1 column 3 (char 2)',
        'control character raises');
  end;
  try
    JsonParse('"\x"');
    Check(False, 'bad escape raises (no exception)');
  except
    on E: EJsonError do
      Check(E.Message = 'Invalid \escape: line 1 column 2 (char 1)',
        'bad escape raises');
  end;
  try
    JsonParse('{"a" 1}');
    Check(False, 'missing colon raises (no exception)');
  except
    on E: EJsonError do
      Check(E.Message =
        'Expecting '':'' delimiter: line 1 column 6 (char 5)',
        'missing colon raises');
  end;
  try
    JsonParse('"abc');
    Check(False, 'unterminated string raises (no exception)');
  except
    on E: EJsonError do
      Check(E.Message =
        'Unterminated string starting at: line 1 column 1 (char 0)',
        'unterminated string raises');
  end;
  try
    JsonDump(JsonNumber(MathX.NaN), -1, False, True, False, False);
    Check(False, 'dump NaN disallowed raises (no exception)');
  except
    on E: EJsonError do
      Check(E.Message =
        'Out of range float values are not JSON compliant: nan',
        'dump NaN disallowed raises');
  end;

  { Locale-independence: comma decimal separator must not leak into
    JSON output or parsing (CPython 3.12 goldens always use '.'). }
  begin
    SaveDecSep := FormatSettings.DecimalSeparator;
    SaveThouSep := FormatSettings.ThousandSeparator;
    try
      FormatSettings.DecimalSeparator := ',';
      FormatSettings.ThousandSeparator := '.';
      CheckStr('1.5', JsonDump(JsonNumber(1.5)), 'locale comma dump 1.5');
      CheckStr('1234.5', JsonDump(JsonNumber(1234.5)), 'locale comma dump 1234.5');
      CheckNear(1.5, JsonParse('1.5').NumberValue, 'locale comma parse 1.5');
      CheckNear(1234.5, JsonParse('1234.5').NumberValue, 'locale comma parse big');
    finally
      FormatSettings.DecimalSeparator := SaveDecSep;
      FormatSettings.ThousandSeparator := SaveThouSep;
    end;
  end;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
