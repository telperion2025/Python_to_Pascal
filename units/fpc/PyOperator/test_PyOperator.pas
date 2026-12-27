program test_PyOperator;

{ Console test runner for PyOperator. Expected values from
  real CPython 3.12 operator probed 2026-12-12. Since 2026-12-17
  operator_goldens.inc (src/operator_goldens.py, recorded from
  CPython 3.12.13) also drives the unary, bitwise, concat, delitem
  and in-place operators and methodcaller over the value pool,
  including their error paths; TestGoldens checks them all. Exits 0
  on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, Json, StringX, PyOperator;

{$I operator_goldens.inc}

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

{ --- CPython-recorded goldens (operator_goldens.inc) --- }

function ExcName(E: Exception): string;
begin
  if E is EOperatorTypeError then Result := 'TypeError'
  else if E is EOperatorValueError then Result := 'ValueError'
  else if E is EOperatorIndexError then Result := 'IndexError'
  else if E is EOperatorKeyError then Result := 'KeyError'
  else if E is EOperatorOverflowError then Result := 'OverflowError'
  else if E is EOperatorAttributeError then Result := 'AttributeError'
  else if E is EOperatorZeroDivisionError then Result := 'ZeroDivisionError'
  else Result := E.ClassName;
end;

function GKey(const F: string): TItemKey;
var
  P: TStringArray;
  St, Sp, Se: Int64;
begin
  case F[1] of
    'i': Result := IntKeyOf(StrToInt64(Copy(F, 2, MaxInt)));
    's': Result := StrKeyOf(JsonParse(Copy(F, 2, MaxInt)).StringValue);
  else
    begin
      P := Copy(F, 2, MaxInt).Split([',']);
      St := 0; Sp := 0; Se := 1;
      if P[0] <> 'N' then St := StrToInt64(P[0]);
      if P[1] <> 'N' then Sp := StrToInt64(P[1]);
      if P[2] <> 'N' then Se := StrToInt64(P[2]);
      Result := SliceKeyOf(SliceFull(St, Sp, Se, P[0] <> 'N', P[1] <> 'N',
        P[2] <> 'N'));
    end;
  end;
end;

function RunInplace(const Op: string; var A: TJsonValue;
  const B: TJsonValue): TJsonValue;
begin
  case Op of
    'iadd': Result := OpIAdd(A, B);
    'isub': Result := OpISub(A, B);
    'imul': Result := OpIMul(A, B);
    'itruediv': Result := OpITrueDiv(A, B);
    'ifloordiv': Result := OpIFloorDiv(A, B);
    'imod': Result := OpIMod(A, B);
    'ipow': Result := OpIPow(A, B);
    'iand': Result := OpIAnd(A, B);
    'ior': Result := OpIOr(A, B);
    'ixor': Result := OpIXor(A, B);
    'ilshift': Result := OpILShift(A, B);
    'irshift': Result := OpIRShift(A, B);
    'imatmul': Result := OpIMatMul(A, B);
    'iconcat': Result := OpIConcat(A, B);
  else
    raise Exception.Create('unknown op ' + Op);
  end;
end;

{ an operand of an 'x' case: an object with the one key _t is a tuple }
function XValue(const V: TJsonValue): TJsonValue;
var
  I: Integer;
begin
  Result := V;
  if (V.Kind = jkObject) and (Length(V.Keys) = 1) and
    (V.Keys[0] = '_t') then
    Result := StringX.PyTuple(V.Values[0].Items);
  Result.Items := Copy(Result.Items);
  Result.Values := Copy(Result.Values);
  for I := 0 to High(Result.Items) do
    Result.Items[I] := XValue(Result.Items[I]);
  for I := 0 to High(Result.Values) do
    Result.Values[I] := XValue(Result.Values[I]);
end;

{ tuples, complex numbers and wrong numbers of arguments }
function RunXCase(const F: TStringArray): string;
var
  A, B, R, V, W: TJsonValue;
  G: TAttrGetter;
  IG: TItemGetter;
  MC: TMethodCaller;
begin
  R := Json.JsonNull;
  Result := '';
  A := XValue(Json.JsonParse(F[3]));
  B := Json.JsonNull;
  if Length(F) > 4 then
    B := XValue(Json.JsonParse(F[4]));
  case F[1] of
    'u':
      case F[2] of
        'not_': R := Json.JsonBool(PyOperator.OpNot(A));
        'truth': R := Json.JsonBool(PyOperator.OpTruth(A));
        'pos': R := PyOperator.OpPos(A);
        'neg': R := PyOperator.OpNeg(A);
        'abs': R := PyOperator.OpAbs(A);
        'invert': R := PyOperator.OpInvert(A);
        'index': R := PyOperator.OpIndexNumber(A);
        'length_hint': R := Json.JsonInt(PyOperator.OpLengthHint(A));
      else
        begin
          G := TAttrGetter.CreateOne(Copy(F[2], 2, MaxInt));
          try
            R := G.Get(A);
          finally
            G.Free;
          end;
        end;
      end;
    'b':
      case F[2] of
        'add': R := PyOperator.OpAdd(A, B);
        'sub': R := PyOperator.OpSub(A, B);
        'mul': R := PyOperator.OpMul(A, B);
        'truediv': R := PyOperator.OpTrueDiv(A, B);
        'floordiv': R := PyOperator.OpFloorDiv(A, B);
        'mod': R := PyOperator.OpMod(A, B);
        'pow': R := PyOperator.OpPow(A, B);
        'and_': R := PyOperator.OpAnd(A, B);
        'or_': R := PyOperator.OpOr(A, B);
        'lshift': R := PyOperator.OpLShift(A, B);
        'matmul': R := PyOperator.OpMatMul(A, B);
        'eq': R := Json.JsonBool(PyOperator.OpEq(A, B));
        'ne': R := Json.JsonBool(PyOperator.OpNe(A, B));
        'lt': R := Json.JsonBool(PyOperator.OpLt(A, B));
        'ge': R := Json.JsonBool(PyOperator.OpGe(A, B));
        'contains': R := Json.JsonBool(PyOperator.OpContains(A, B));
        'concat': R := PyOperator.OpConcat(A, B);
        'countOf': R := Json.JsonInt(PyOperator.OpCountOf(A, B));
        'indexOf': R := Json.JsonInt(PyOperator.OpIndexOf(A, B));
      end;
    'i':
      begin
        R := RunInplace(F[2], A, B);
        Exit(StringX.PythonReprOf(R) + '`' + StringX.PythonReprOf(A));
      end;
    'd':
      PyOperator.OpDelItem(A, GKey(F[2]));
    'g':
      begin
        IG := TItemGetter.CreateOne(GKey(F[2]));
        try
          R := IG.Get(A);
        finally
          IG.Free;
        end;
      end;
    'm':
      begin
        V := XValue(Json.JsonParse(F[4]));
        W := XValue(Json.JsonParse(F[5]));
        MC := TMethodCaller.CreateKw(F[2], A.Items, V.Keys, V.Values);
        try
          R := MC.Call(W);
        finally
          MC.Free;
        end;
        Exit(StringX.PythonReprOf(R) + '`' + StringX.PythonReprOf(W));
      end;
  end;
  Result := StringX.PythonReprOf(R);
end;

function RunOperatorCase(const C: string): string;
var
  F: TStringArray;
  A, B, R, ArgsV, KwV: TJsonValue;
  MC: TMethodCaller;
  G: TAttrGetter;
  KwNames: TStringArray;
  I: Integer;
begin
  F := C.Split(['`']);
  try
    case F[0] of
      'x':
        Result := RunXCase(F);
      'u':
        begin
          A := JsonParse(F[2]);
          case F[1] of
            'not_': R := JsonBool(OpNot(A));
            'pos': R := OpPos(A);
            'invert': R := OpInvert(A);
            'inv': R := PyOperator.OpInv(A);
            'truth': R := Json.JsonBool(PyOperator.OpTruth(A));
            'neg': R := PyOperator.OpNeg(A);
            'abs': R := PyOperator.OpAbs(A);
            'index': R := PyOperator.OpIndexNumber(A);
          else
            begin
              { .name for attrgetter }
              G := PyOperator.TAttrGetter.CreateOne(Copy(F[1], 2, MaxInt));
              try
                R := G.Get(A);
              finally
                G.Free;
              end;
            end;
          end;
          Result := JsonDump(R, -1, True);
        end;
      'b':
        begin
          A := JsonParse(F[2]);
          B := JsonParse(F[3]);
          case F[1] of
            'and_': R := OpAnd(A, B);
            'or_': R := OpOr(A, B);
            'xor': R := OpXor(A, B);
            'lshift': R := OpLShift(A, B);
            'rshift': R := OpRShift(A, B);
            'matmul': R := OpMatMul(A, B);
            'floordiv': R := OpFloorDiv(A, B);
            'mod': R := OpMod(A, B);
            'add': R := PyOperator.OpAdd(A, B);
            'sub': R := PyOperator.OpSub(A, B);
            'mul': R := PyOperator.OpMul(A, B);
            'truediv': R := PyOperator.OpTrueDiv(A, B);
            'pow': R := PyOperator.OpPow(A, B);
            'eq': R := Json.JsonBool(PyOperator.OpEq(A, B));
            'ne': R := Json.JsonBool(PyOperator.OpNe(A, B));
            'lt': R := Json.JsonBool(PyOperator.OpLt(A, B));
            'le': R := Json.JsonBool(PyOperator.OpLe(A, B));
            'gt': R := Json.JsonBool(PyOperator.OpGt(A, B));
            'ge': R := Json.JsonBool(PyOperator.OpGe(A, B));
            'contains': R := Json.JsonBool(PyOperator.OpContains(A, B));
          else
            R := OpConcat(A, B);
          end;
          Result := JsonDump(R, -1, True);
        end;
      'i':
        begin
          A := JsonParse(F[2]);
          B := JsonParse(F[3]);
          R := RunInplace(F[1], A, B);
          Result := JsonDump(R, -1, True) + '`' + JsonDump(A, -1, True);
        end;
      'd':
        begin
          A := JsonParse(F[1]);
          OpDelItem(A, GKey(F[2]));
          Result := 'null`' + JsonDump(A, -1, True);
        end;
      'f':
        begin
          A := JsonParse(F[1]);
          B := JsonParse(F[3]);
          if F[2] = 'T' then
            B := StringX.PyTuple(B.Items);
          R := OpMod(A, B);
          Result := JsonDump(R, -1, True);
        end;
      'm':
        begin
          ArgsV := JsonParse(F[2]);
          KwV := JsonParse(F[3]);
          A := JsonParse(F[4]);
          KwNames := nil;
          SetLength(KwNames, Length(KwV.Keys));
          for I := 0 to High(KwV.Keys) do
            KwNames[I] := KwV.Keys[I];
          MC := TMethodCaller.CreateKw(F[1], ArgsV.Items, KwNames, KwV.Values);
          try
            R := MC.Call(A);
          finally
            MC.Free;
          end;
          Result := JsonDump(R, -1, True) + '`' + JsonDump(A, -1, True);
        end;
    else
      raise Exception.Create('unknown case ' + F[0]);
    end;
  except
    on E: EOperatorError do
      Result := 'E:' + ExcName(E) + ':' + E.Message;
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to OperatorCaseCount - 1 do
  begin
    Got := RunOperatorCase(OperatorCases[I]);
    if Got <> OperatorExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 25 then
        WriteLn('golden ', I, ': ', Copy(OperatorCases[I], 1, 160), LineEnding,
          '  got      ', Copy(Got, 1, 300), LineEnding,
          '  expected ', Copy(OperatorExpected[I], 1, 300));
    end;
    Check(Got = OperatorExpected[I], 'operator golden ' + IntToStr(I));
  end;
end;

{ values from Python 3.12 for faults that were found while commenting }
procedure TestLaterFixes;

  function P(const S: string): TJsonValue;
  begin
    Result := Json.JsonParse(S);
  end;

  procedure Same(const Expected: string; const V: TJsonValue;
    const What: string);
  begin
    Check(Json.JsonDump(V) = Expected, What + ': ' + Json.JsonDump(V));
  end;

const
  Lowest = '-9223372036854775808';
var
  L: TJsonValue;
begin
  { the result needs more than 64 bits }
  Same('9223372036854775808', PyOperator.OpSub(P('0'), P(Lowest)),
    '0 - lowest');
  Same('0', PyOperator.OpSub(P(Lowest), P(Lowest)), 'lowest - lowest');
  Same('9223372036854775808', PyOperator.OpFloorDiv(P(Lowest),
    P('-1')), 'lowest // -1');
  Same('0', PyOperator.OpMod(P(Lowest), P('-1')), 'lowest % -1');
  Same('5e-324', PyOperator.OpMod(P('3.5e-323'), P('1.5e-323')),
    'the smallest numbers');
  Same(Lowest, PyOperator.OpMul(P('-4611686018427387904'), P('2')),
    'product is the lowest number');
  Same(Lowest, PyOperator.OpPow(P('-2'), P('63')), '(-2) ** 63');
  Same('1', PyOperator.OpPow(P('1'), P('4294967297')), '1 ** large');
  Same('-1', PyOperator.OpPow(P('-1'), P('4294967297')),
    '(-1) ** large');
  Same('34.00394858615784', PyOperator.OpPow(P('1.1'), P('37')),
    '1.1 ** 37');
  Same('3.4364476540328197', PyOperator.OpPow(P('1.0001'), P('12345')),
    '1.0001 ** 12345');
  { a whole number is not rounded for the comparison }
  Check(not PyOperator.OpEq(P('9007199254740993'),
    P('9007199254740992.0')), '2**53 + 1 = float');
  Check(PyOperator.OpGt(P('9007199254740993'), P('9007199254740992.0')),
    '2**53 + 1 > float');
  Check(PyOperator.OpLt(P('9223372036854775807'),
    P('9223372036854775808.0')), '2**63 - 1 < float');
  Check(PyOperator.OpLt(P('-2.5'), P('-2')), '-2.5 < -2');
  L := P('[0,1,2,3]');
  PyOperator.OpSetItem(L, PyOperator.SliceKeyOf(
    PyOperator.SliceRange(3, 1)), P('[9]'));
  Check(Json.JsonDump(L) = Json.JsonDump(P('[0,1,2,9,3]')),
    'slice with the end before the start');
end;

{ a function for OpCall: how many values it got, and the names }
function Counted(const Args: array of TJsonValue;
  const KwNames: TStringArray;
  const KwValues: array of TJsonValue): TJsonValue;
var
  I: Integer;
begin
  Result := Json.JsonArray([Json.JsonInt(Length(Args)),
    Json.JsonInt(Length(KwValues))]);
  SetLength(Result.Items, 2 + Length(KwNames));
  for I := 0 to High(KwNames) do
    Result.Items[2 + I] := Json.JsonString(KwNames[I]);
end;

{ operator.call, and results that would be too large to build }
procedure TestCallAndLimits;

  procedure Limit(const Expected: string; Shift: Boolean; const A, B: string);
  var
    Got: string;
    X, Y: TJsonValue;
  begin
    Got := 'no error';
    { in locals first, see the note about AArch64 below }
    X := Json.JsonParse(A);
    Y := Json.JsonParse(B);
    try
      if Shift then
        PyOperator.OpLShift(X, Y)
      else
        PyOperator.OpPow(X, Y);
    except
      on E: EOperatorError do
        Got := E.Message;
    end;
    CheckStr(Expected, Got, A + ' and ' + B);
  end;

begin
  CheckStr('[2, 0]', Json.JsonDump(PyOperator.OpCall(@Counted,
    [Json.JsonInt(5), Json.JsonNull])), 'call');
  CheckStr('[0, 1, "key"]', Json.JsonDump(PyOperator.OpCallKw(@Counted, [],
    SA(['key']), [Json.JsonInt(5)])), 'call with a keyword');
  Limit('pow: result too large', False, '2', '9223372036854775807');
  Limit('pow: result too large', False, '10', '1' + StringOfChar('0', 40));
  Limit('pow: result too large', False, '1' + StringOfChar('0', 40),
    '1000000000');
  Limit('left shift: result too large', True, '1', '9223372036854775807');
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

  TestGoldens;

  TestLaterFixes;
  TestCallAndLimits;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
