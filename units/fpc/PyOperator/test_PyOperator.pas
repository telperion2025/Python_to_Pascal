program test_PyOperator;

{ Console test runner for PyOperator. Expected values from
  real CPython 3.12 operator probed 2026-12-12. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, Json, PyOperator;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  Lst, Dct: TJsonValue;
  ArgA, ArgB: TJsonValue; { see docs/STYLE.md, AArch64 temporaries }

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

procedure ResetCatch;
begin
  Caught := False; EMsg := ''; EClass := '';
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

function NanVal: TJsonValue;
var
  Bits: UInt64;
  D: Double;
begin
  Bits := UInt64($7FF8000000000000);
  Move(Bits, D, SizeOf(D));
  Result := JsonNumber(D);
end;

function Dump(const V: TJsonValue): string;
begin
  Result := JsonDump(V, -1, True);
end;

procedure ExpectErr(const What, ExpMsg: string);
begin
  CheckStr(ExpMsg, EMsg, What + ' msg');
end;

begin
  PassCount := 0;
  FailCount := 0;

  { itemgetter }
  CheckStr('20', Dump(TItemGetter.CreateOne(IntKeyOf(1)).Get(
    JsonArray([JsonInt(10), JsonInt(20), JsonInt(30)]))), 'itemgetter idx golden');
  CheckStr('30', Dump(TItemGetter.CreateOne(IntKeyOf(-1)).Get(
    JsonArray([JsonInt(10), JsonInt(20), JsonInt(30)]))), 'itemgetter neg golden');
  CheckStr('5', Dump(TItemGetter.CreateOne(StrKeyOf('k')).Get(
    JsonObject(SA(['k']), [JsonInt(5)]))), 'itemgetter key golden');
  CheckStr('[10,30]', Dump(TItemGetter.CreateMany(
    [IntKeyOf(0), IntKeyOf(2)]).Get(
    JsonArray([JsonInt(10), JsonInt(20), JsonInt(30)]))), 'itemgetter multi golden');
  CheckStr('[20,30]', Dump(TItemGetter.CreateOne(
    SliceKeyOf(SliceRange(1, 3))).Get(
    JsonArray([JsonInt(10), JsonInt(20), JsonInt(30), JsonInt(40)]))),
    'itemgetter slice golden');
  ResetCatch;
  try TItemGetter.CreateOne(IntKeyOf(9)).Get(JsonArray([JsonInt(1)]));
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EOperatorIndexError', EClass, 'itemgetter oob class golden');
  ExpectErr('itemgetter oob', 'list index out of range');

  { attrgetter }
  CheckStr('5', Dump(TAttrGetter.CreateOne('real').Get(JsonInt(5))),
    'attrgetter real golden');
  CheckStr('0', Dump(TAttrGetter.CreateOne('imag').Get(JsonInt(5))),
    'attrgetter imag golden');
  CheckStr('1', Dump(TAttrGetter.CreateOne('denominator').Get(JsonInt(7))),
    'attrgetter denominator golden');
  ResetCatch;
  try TAttrGetter.CreateOne('a').Get(JsonObject(SA(['a']), [JsonInt(1)]));
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EOperatorAttributeError', EClass, 'attrgetter dict class golden');
  ExpectErr('attrgetter dict', '''dict'' object has no attribute ''a''');

  { getitem / setitem }
  CheckStr('20', Dump(OpGetItem(
    JsonArray([JsonInt(10), JsonInt(20)]), IntKeyOf(1))), 'getitem golden');
  CheckStr('"c"', Dump(OpGetItem(JsonString('abc'), IntKeyOf(-1))),
    'getitem str neg golden');
  CheckStr('"he"', Dump(OpGetItem(JsonString('hello'),
    SliceKeyOf(SliceRange(0, 2)))), 'getitem str slice golden');
  Lst := JsonArray([JsonInt(1), JsonInt(2), JsonInt(3), JsonInt(4)]);
  OpSetItem(Lst, SliceKeyOf(SliceRange(1, 3)),
    JsonArray([JsonInt(9), JsonInt(9), JsonInt(9)]));
  CheckStr('[1,9,9,9,4]', Dump(Lst), 'setitem slice golden');
  Dct := JsonObject(SA(['a']), [JsonInt(1)]);
  OpSetItem(Dct, StrKeyOf('b'), JsonInt(2));
  CheckStr('{"a":1,"b":2}', Dump(Dct), 'setitem dict golden');
  ResetCatch;
  try OpSetItem(Lst, IntKeyOf(9), JsonInt(0));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  ExpectErr('setitem oob', 'list assignment index out of range');

  { truth / comparisons }
  Check(not OpTruth(JsonArray([])), 'truth empty list golden');
  Check(OpTruth(JsonString('x')), 'truth str golden');
  Check(OpTruth(NanVal), 'truth nan golden');
  ArgA := JsonInt(2); ArgB := JsonNumber(2.0);
  Check(OpEq(ArgA, ArgB), 'eq int float golden');
  ArgA := JsonArray([JsonInt(1), JsonNumber(2.0)]); ArgB := JsonArray([JsonNumber(1.0), JsonInt(2)]);
  Check(OpEq(ArgA, ArgB), 'eq list cross golden');
  ArgA := JsonInt(1); ArgB := JsonNumber(2.5);
  Check(OpLt(ArgA, ArgB), 'lt mixed golden');
  ArgA := JsonString('b'); ArgB := JsonString('a');
  Check(OpGe(ArgA, ArgB), 'ge str golden');
  ResetCatch;
  try ArgA := JsonString('a'); ArgB := JsonInt(1);
    OpLt(ArgA, ArgB);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  ExpectErr('lt str int', '''<'' not supported between instances of ''str'' and ''int''');
  ResetCatch;
  try ArgA := JsonObject([], []); ArgB := JsonObject([], []);
    OpLt(ArgA, ArgB);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  ExpectErr('lt dicts', '''<'' not supported between instances of ''dict'' and ''dict''');

  { contains / index / countOf / indexOf / length_hint }
  ArgA := JsonArray([JsonInt(1), JsonInt(2)]); ArgB := JsonInt(2);
  Check(OpContains(ArgA, ArgB),
    'contains list golden');
  ArgA := JsonObject(SA(['a']), [JsonInt(1)]); ArgB := JsonString('a');
  Check(OpContains(ArgA, ArgB),
    'contains dict golden');
  ArgA := JsonString(''); ArgB := JsonString('');
  Check(OpContains(ArgA, ArgB), 'contains empty golden');
  ResetCatch;
  try ArgA := JsonString('hello'); ArgB := JsonInt(1);
    OpContains(ArgA, ArgB);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  ExpectErr('contains str int',
    '''in <string>'' requires string as left operand, not int');
  Check(OpIndex(JsonInt(7)) = 7, 'index int golden');
  Check(OpIndex(JsonBool(True)) = 1, 'index bool golden');
  ResetCatch;
  try OpIndex(JsonNumber(2.5));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  ExpectErr('index float', '''float'' object cannot be interpreted as an integer');
  ArgA := JsonArray([JsonInt(1), JsonInt(2), JsonInt(2)]); ArgB := JsonInt(2);
  Check(OpCountOf(ArgA, ArgB) = 2, 'countOf golden');
  ArgA := JsonArray([JsonInt(1), JsonInt(2), JsonInt(3)]); ArgB := JsonInt(3);
  Check(OpIndexOf(ArgA, ArgB) = 2, 'indexOf golden');
  ResetCatch;
  try ArgA := JsonArray([JsonInt(1)]); ArgB := JsonInt(9);
    OpIndexOf(ArgA, ArgB);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  ExpectErr('indexOf missing', 'sequence.index(x): x not in sequence');
  Check(OpLengthHint(JsonString('abcd')) = 4, 'length_hint str golden');
  Check(OpLengthHint(JsonInt(5)) = 0, 'length_hint int golden');
  Check(OpLengthHint(JsonInt(5), 42) = 42, 'length_hint default golden');

  { arithmetic }
  { Two TJsonValue function results passed straight into one call share
    a temporary under FPC 3.2.2 on AArch64 (Linux: [1]+[2] gives [1,1];
    macOS: access violation). Build them in locals first. See
    docs/STYLE.md, "AArch64: managed-record temporaries". }
  Lst := JsonArray([JsonInt(1)]);
  Dct := JsonArray([JsonInt(2)]);
  CheckStr('[1,2]', Dump(OpAdd(Lst, Dct)), 'add lists golden');
  ArgA := JsonString('ab'); ArgB := JsonInt(3);
  CheckStr('"ababab"', Dump(OpMul(ArgA, ArgB)),
    'mul str repeat golden');
  ArgA := JsonInt(-1); ArgB := JsonString('ab');
  CheckStr('""', Dump(OpMul(ArgA, ArgB)),
    'mul neg repeat golden');
  ArgA := JsonInt(1); ArgB := JsonInt(2);
  CheckStr('0.5', Dump(OpTrueDiv(ArgA, ArgB)),
    'truediv golden');
  ArgA := JsonInt(-7); ArgB := JsonInt(2);
  CheckStr('-4', Dump(OpFloorDiv(ArgA, ArgB)),
    'floordiv golden');
  ArgA := JsonInt(-7); ArgB := JsonInt(2);
  CheckStr('1', Dump(OpMod(ArgA, ArgB)), 'mod golden');
  ArgA := JsonInt(2); ArgB := JsonInt(-1);
  CheckStr('0.5', Dump(OpPow(ArgA, ArgB)), 'pow neg golden');
  CheckStr('-3', Dump(OpNeg(JsonInt(3))), 'neg golden');
  CheckStr('3', Dump(OpAbs(JsonInt(-3))), 'abs golden');
  ResetCatch;
  try ArgA := JsonInt(1); ArgB := JsonInt(0);
    OpTrueDiv(ArgA, ArgB);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EOperatorZeroDivisionError', EClass, 'truediv zero class golden');
  ExpectErr('truediv zero', 'division by zero');
  ResetCatch;
  try ArgA := JsonString('a'); ArgB := JsonInt(1);
    OpAdd(ArgA, ArgB);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  ExpectErr('add str int', 'can only concatenate str (not "int") to str');
  ResetCatch;
  try ArgA := JsonInt(0); ArgB := JsonInt(-1);
    OpPow(ArgA, ArgB);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  ExpectErr('pow zero neg', '0.0 cannot be raised to a negative power');

  { is_ }
  ArgA := JsonNull; ArgB := JsonNull;
  Check(OpIs(ArgA, ArgB), 'is none golden');
  Lst := JsonArray([JsonInt(1)]);
  Dct := JsonArray([JsonInt(1)]);
  Check(OpIsNot(Lst, Dct), 'is_not distinct lists golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
