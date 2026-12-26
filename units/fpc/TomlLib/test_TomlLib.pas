program test_TomlLib;

{ Console test runner for TomlLib. Goldens from real CPython 3.12
  tomllib on 2026-12-10 (differential: 40 curated + 360 generated docs,
  0 mismatches on values and error classes).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, Math, PyErrors, Json, StringX, DateTimeX, TomlLib;

{$I toml_goldens.inc}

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
  Check(Expected = Actual, What + Format(' (expected [%s], got [%s])',
    [Expected, Actual]));
end;

procedure CheckInt(const Expected, Actual: Int64; const What: string);
begin
  Check(Expected = Actual, What + Format(' (expected %d, got %d)',
    [Expected, Actual]));
end;

function GetS(const V: TTomlValue; const Key: string): string;
var
  W: TTomlValue;
begin
  if TomlGet(V, Key, W) then
    Result := W.S
  else
    Result := '<missing>';
end;

function GetI(const V: TTomlValue; const Key: string): Int64;
var
  W: TTomlValue;
begin
  if TomlGet(V, Key, W) then
    Result := W.I
  else
    Result := High(Int64);
end;

function GetB(const V: TTomlValue; const Key: string): Boolean;
var
  W: TTomlValue;
begin
  if TomlGet(V, Key, W) then
    Result := W.B
  else
    Result := False;
end;

function GetF(const V: TTomlValue; const Key: string): Double;
var
  W: TTomlValue;
begin
  if TomlGet(V, Key, W) then
    Result := W.F
  else
    Result := 0;
end;

function GetT(const V: TTomlValue; const Key: string): TTomlValue;
begin
  if not TomlGet(V, Key, Result) then
    raise Exception.Create('missing key ' + Key);
end;

procedure ExpectError(const Doc, What: string);
begin
  try
    TomlLoads(Doc);
    Check(False, What + ' (no exception)');
  except
    on E: ETomllibError do
      Check(True, What);
  end;
end;

{ the value as src/toml_goldens.py shows it }
function Show(const V: TTomlValue): string;
var
  I: Integer;
  DT: TDateTimeRec;
  D: TDateRec;
  T: TTimeRec;
begin
  case V.Kind of
    tkString: Result := StringX.PythonReprStr(V.S);
    tkInt: Result := V.IntText;
    tkFloat:
      if IsNan(V.F) then
        Result := 'nan'
      else if IsInfinite(V.F) then
      begin
        Result := 'inf';
        if V.F < 0 then
          Result := '-inf';
      end
      else
        Result := Json.PythonFloatRepr(V.F);
    tkBool:
      if V.B then
        Result := 'True'
      else
        Result := 'False';
    tkDateTime:
      if TomlLib.TomlAsDate(V, D) then
        Result := '<' + DateTimeX.DateIsoFormat(D) + '>'
      else if TomlLib.TomlAsTime(V, T) then
        Result := '<' + DateTimeX.TimeIsoFormat(T) + '>'
      else if TomlLib.TomlAsDateTime(V, DT) then
        Result := '<' + DateTimeX.DateTimeIsoFormat(DT) + '>'
      else
        Result := '<?' + V.S + '>';
    tkArray:
      begin
        Result := '';
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + Show(V.Items[I]);
        end;
        Result := '[' + Result + ']';
      end;
  else
    Result := '';
    for I := 0 to High(V.Keys) do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + StringX.PythonReprStr(V.Keys[I]) + ': ' +
        Show(V.Vals[I]);
    end;
    Result := '{' + Result + '}';
  end;
end;

function Answer(const Doc: string): string;
begin
  try
    Result := Show(TomlLib.TomlLoads(Doc)) + '|' +
      Show(TomlLib.TomlLoads(Doc, @TomlLib.TomlFloatText));
  except
    on E: ETomllibError do
      Result := 'TOMLDecodeError: ' + E.Message;
    on E: EPyValueError do
      Result := 'ValueError: ' + E.Message;
  end;
end;

procedure TestGoldens;
var
  I: Integer;
begin
  for I := 0 to High(TOML_CASES) div 2 do
    CheckStr(TOML_CASES[2 * I + 1], Answer(TOML_CASES[2 * I]),
      'golden ' + TOML_CASES[2 * I]);
end;

{ a parse_float that must not be }
function FloatTable(const S: string): TTomlValue;
begin
  Result := TomlLib.TomlLoads('x = ' + S, @TomlLib.TomlFloatText);
end;

procedure TestLoad;
var
  Stream: TStringStream;
  V: TTomlValue;
  Deep: string;
begin
  Stream := TStringStream.Create('a = 1'#13#10'b = 99999999999999999999');
  try
    V := TomlLib.TomlLoad(Stream);
  finally
    Stream.Free;
  end;
  CheckStr('{''a'': 1, ''b'': 99999999999999999999}', Show(V), 'load');
  Check(V.Vals[1].BigInt and (V.Vals[1].I = High(Int64)), 'a big integer');
  Check(not V.Vals[0].BigInt and (V.Vals[0].I = 1), 'a small integer');
  try
    TomlLib.TomlLoads('a = 1.5', @FloatTable);
    Check(False, 'parse_float with a table');
  except
    on E: EPyValueError do
      CheckStr('parse_float must not return dicts or lists', E.Message,
        'parse_float with a table');
  end;
  { deeper than any stack }
  Deep := 'a = ' + StringOfChar('[', 1000000);
  ExpectError(Deep, 'too many arrays');
  ExpectError('a = "'#$C3'"', 'bytes that are no UTF-8');
end;

var
  V, W: TTomlValue;
  DT: TDateTimeRec;
  DRec: TDateRec;
  TRec: TTimeRec;

begin
  PassCount := 0;
  FailCount := 0;

  { scalars }
  V := TomlLoads('a = 1' + #10 + 'b = "x"' + #10 + 'c = true' + #10 + 'd = 1.5' + #10);
  CheckInt(1, GetI(V, 'a'), 'int golden');
  CheckStr('x', GetS(V, 'b'), 'string golden');
  Check(GetB(V, 'c'), 'bool golden');
  Check(Abs(GetF(V, 'd') - 1.5) < 1e-15, 'float golden');

  V := TomlLoads('a = 0xFF' + #10 + 'b = 0o17' + #10 + 'c = 0b101' + #10 +
    'd = 1_000' + #10 + 'e = -42' + #10 + 'f = +7' + #10);
  CheckInt(255, GetI(V, 'a'), 'hex golden');
  CheckInt(15, GetI(V, 'b'), 'octal golden');
  CheckInt(5, GetI(V, 'c'), 'binary golden');
  CheckInt(1000, GetI(V, 'd'), 'underscore int golden');
  CheckInt(-42, GetI(V, 'e'), 'negative int golden');

  V := TomlLoads('a = inf' + #10 + 'b = nan' + #10 + 'c = 1e3' + #10);
  Check(IsInfinite(GetF(V, 'a')), 'inf golden');
  Check(IsNaN(GetF(V, 'b')), 'nan golden');
  Check(Abs(GetF(V, 'c') - 1000.0) < 1e-9, 'exponent float golden');

  { strings }
  V := TomlLoads('s = "esc \" \b \t \n"' + #10);
  CheckStr('esc " ' + #8 + ' ' + #9 + ' ' + #10, GetS(V, 's'), 'basic escapes');
  V := TomlLoads('s = ''literal \n text''' + #10);
  CheckStr('literal \n text', GetS(V, 's'), 'literal string');
  V := TomlLoads('s = """' + #10 + 'first' + #10 + 'second"""' + #10);
  CheckStr('first' + #10 + 'second', GetS(V, 's'), 'multiline basic');
  V := TomlLoads('s = """a \' + #10 + '   b"""' + #10);
  CheckStr('a b', GetS(V, 's'), 'multiline line-ending backslash');

  { arrays / inline tables }
  V := TomlLoads('a = [1, 2, 3]' + #10 + 'b = {x = 1, y = "z"}' + #10 + 'e = {}' + #10);
  Check(TomlGet(V, 'a', W) and (W.Kind = tkArray) and (Length(W.Items) = 3) and
    (W.Items[1].I = 2), 'array golden');
  Check(TomlGet(V, 'b', W) and (W.Kind = tkTable), 'inline table golden');
  CheckInt(1, GetI(GetT(V, 'b'), 'x'), 'inline table value');
  Check(TomlGet(V, 'e', W) and (W.Kind = tkTable) and (Length(W.Keys) = 0), 'empty inline table');

  { tables / dotted / array-of-tables }
  V := TomlLoads('[owner]' + #10 + 'name = "Tom"' + #10 + '[database]' + #10 +
    'ports = [8000, 8001]' + #10 + '[database.settings]' + #10 + 'x = 1' + #10);
  CheckStr('Tom', GetS(GetT(V, 'owner'), 'name'), 'table value');
  CheckInt(1, GetI(GetT(GetT(V, 'database'), 'settings'), 'x'), 'nested table value');

  V := TomlLoads('a.b.c = 1' + #10 + 'a.b.d = 2' + #10 + 'a.e = 3' + #10);
  CheckInt(2, GetI(GetT(GetT(V, 'a'), 'b'), 'd'), 'dotted keys value');

  V := TomlLoads('[[products]]' + #10 + 'name = "Hammer"' + #10 +
    '[[products]]' + #10 + 'name = "Nail"' + #10 + 'sku = 738594937' + #10);
  Check(TomlGet(V, 'products', W) and (W.Kind = tkArray) and
    (Length(W.Items) = 2), 'array of tables length');
  CheckStr('Nail', W.Items[1].Vals[TomlFindKey(W.Items[1], 'name')].S,
    'array of tables element');

  V := TomlLoads('"quoted key" = 1' + #10 + '''literal key'' = 2' + #10);
  CheckInt(1, GetI(V, 'quoted key'), 'quoted key');
  CheckInt(2, GetI(V, 'literal key'), 'literal key');

  { datetimes (canonical text storage; see NOTICE) }
  V := TomlLoads('d1 = 1979-05-27' + #10 + 'd2 = 07:32:00' + #10 +
    'd3 = 1979-05-27 07:32:00' + #10 + 'd4 = 1979-05-27t07:32:00.999999Z' + #10 +
    'd5 = 1979-05-27T07:32:00.5+07:30' + #10);
  CheckStr('1979-05-27', GetS(V, 'd1'), 'date golden');
  CheckStr('07:32:00', GetS(V, 'd2'), 'time golden');
  CheckStr('1979-05-27T07:32:00', GetS(V, 'd3'), 'local datetime golden');
  CheckStr('1979-05-27T07:32:00.999999Z', GetS(V, 'd4'), 'offset datetime golden');
  CheckStr('1979-05-27T07:32:00.5+07:30', GetS(V, 'd5'), 'offset datetime frac golden');

  { errors (CPython 3.12 messages probed 2026-12-10) }
  ExpectError('a = ' + #10, 'invalid value at eol raises');
  ExpectError('[a]' + #10 + '[a]' + #10, 'duplicate table raises');
  ExpectError('a=1' + #10 + 'a=2' + #10, 'duplicate key raises');
  ExpectError('a = "unterminated' + #10, 'unterminated string raises');
  ExpectError('a = {b=1,}' + #10, 'inline trailing comma raises');
  ExpectError('= 1' + #10, 'invalid statement raises');
  ExpectError('a = 01' + #10, 'leading zero raises');
  ExpectError('a = 1979-02-30' + #10, 'invalid date raises');
  ExpectError('a.b=1' + #10 + '[a]' + #10 + 'c=2' + #10, 'dotted then header raises');

  { expanded edge cases (toml-test style; expected from CPython
    tomllib 2026-12-11) }
  V := TomlLoads('x = 9223372036854775807' + #10 + 'y = -9223372036854775808' + #10);
  CheckInt(9223372036854775807, GetI(V, 'x'), 'max int64 golden');
  CheckInt(-9223372036854775807 - 1, GetI(V, 'y'), 'min int64 golden');
  V := TomlLoads('a = 1e6' + #10 + 'b = -2.5E-3' + #10 +
    'c = 224_617.445_991_228' + #10);
  Check(Abs(GetF(V, 'a') - 1000000.0) < 1e-9, 'float exponent golden');
  Check(Abs(GetF(V, 'b') + 0.0025) < 1e-12, 'float negative exponent golden');
  Check(Abs(GetF(V, 'c') - 224617.445991228) < 1e-9, 'float underscores golden');
  V := TomlLoads('"quoted key" = 1' + #10 + 'bare-key_2 = 2' + #10 +
    'a.b.c = 3' + #10);
  CheckInt(1, GetI(V, 'quoted key'), 'hard quoted key golden');
  CheckInt(2, GetI(V, 'bare-key_2'), 'hard bare key golden');
  CheckInt(3, GetI(GetT(GetT(V, 'a'), 'b'), 'c'), 'hard dotted key golden');
  V := TomlLoads('s = ''a "b" c''' + #10);
  CheckStr('a "b" c', GetS(V, 's'), 'literal quotes golden');
  V := TomlLoads('s = "Aé😀"' + #10);
  CheckStr('Aé😀', GetS(V, 's'), 'unicode escapes golden');
  V := TomlLoads('a = [[1, 2], [3, 4]]' + #10);
  Check(TomlGet(V, 'a', W) and (Length(W.Items) = 2) and
    (W.Items[1].Items[0].I = 3), 'nested array golden');
  V := TomlLoads('a = [' + #10 + '  1, # comment' + #10 + '  2,' + #10 + ']' + #10);
  Check(TomlGet(V, 'a', W) and (Length(W.Items) = 2), 'array comments golden');
  V := TomlLoads('t = {a.b = 1, a.c = 2}' + #10);
  CheckInt(2, GetI(GetT(GetT(V, 't'), 'a'), 'c'), 'inline dotted golden');
  ExpectError('x = _1' + #10, 'leading underscore int raises');
  ExpectError('x = 1_' + #10, 'trailing underscore int raises');
  ExpectError('x = 1__2' + #10, 'double underscore int raises');
  ExpectError('x = 01.0' + #10, 'float leading zero raises');
  ExpectError('x = 1979-05-32' + #10, 'invalid day raises');
  ExpectError('x = "\q"' + #10, 'bad escape raises');
  ExpectError('x = "a' + #1 + 'b"' + #10, 'control char in string raises');

  { typed datetime accessors }
  V := TomlLoads('x = 1979-05-27T00:32:00.999999-07:00' + #10 +
    'd = 1979-05-27' + #10 + 't = 07:32:00.999' + #10);
  Check(TomlGet(V, 'x', W) and TomlAsDateTime(W, DT) and
    (DT.Date.Year = 1979) and (DT.Date.Month = 5) and (DT.Date.Day = 27) and
    (DT.Time.Hour = 0) and (DT.Time.Minute = 32) and
    (DT.Time.Microsecond = 999999) and DT.HasTz and
    (DT.OffsetSeconds = -25200), 'typed offset datetime golden');
  Check(TomlGet(V, 'd', W) and TomlAsDate(W, DRec) and
    (DRec.Year = 1979) and (DRec.Month = 5) and (DRec.Day = 27),
    'typed date golden');
  Check(TomlGet(V, 'd', W) and TomlAsDateTime(W, DT) and
    (DT.Time.Hour = 0) and (DT.Time.Second = 0) and not DT.HasTz,
    'typed date as datetime golden');
  Check(TomlGet(V, 't', W) and TomlAsTime(W, TRec) and
    (TRec.Hour = 7) and (TRec.Minute = 32) and (TRec.Second = 0) and
    (TRec.Microsecond = 999000), 'typed time golden');
  Check(TomlGet(V, 'd', W) and not TomlAsTime(W, TRec),
    'typed date is not time golden');
  Check(TomlGet(V, 'x', W) and not TomlAsDate(W, DRec),
    'typed datetime is not date golden');

  TestGoldens;
  TestLoad;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
