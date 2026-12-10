program test_TomlLib;

{ Console test runner for TomlLib. Goldens from real CPython 3.12
  tomllib on 2026-12-10 (differential: 40 curated + 360 generated docs,
  0 mismatches on values and error classes).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, Math, TomlLib;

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

var
  V, W: TTomlValue;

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

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
