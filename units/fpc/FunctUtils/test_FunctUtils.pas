program test_FunctUtils;

{ Console test runner for the FunctUtils unit.
  Golden values were generated from real CPython 3.12 (Lib/functools.py)
  on 2026-12-06. Since 2026-12-17 functools_goldens.inc
  (src/functools_goldens.py, recorded from CPython 3.12.13) drives
  the value-model veneer: reduce, partial, lru_cache, cmp_to_key,
  total_ordering, singledispatch and update_wrapper, including their
  error paths; TestGoldens checks them all. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MathX, Json, PyOperator, FunctUtils;

{$I functools_goldens.inc}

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

procedure CheckArray(const Expected: array of Double;
  const Actual: TDoubleArray; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Actual) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if Actual[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What);
end;

function AddFunc(const A, B: Double): Double;
begin
  Result := A + B;
end;

function MulFunc(const A, B: Double): Double;
begin
  Result := A * B;
end;

function PowFunc(const A, B: Double): Double;
begin
  Result := MathX.Pow(A, B);
end;

function CmpAsc(const A, B: Double): Integer;
begin
  if A < B then
    Result := -1
  else if A > B then
    Result := 1
  else
    Result := 0;
end;

function CmpDesc(const A, B: Double): Integer;
begin
  if A > B then
    Result := -1
  else if A < B then
    Result := 1
  else
    Result := 0;
end;

function AbsKey(const X: Double): Double;
begin
  Result := MathX.Fabs(X);
end;

var
  SquareCalls: Integer;

function CountingSquare(const X: Double): Double;
begin
  Inc(SquareCalls);
  Result := X * X;
end;

{ --- CPython-recorded goldens (functools_goldens.inc) --- }

var
  CallLog: TJsonValueArray;

function ExcName(E: Exception): string;
begin
  if (E is EFunctTypeError) or (E is EOperatorTypeError) then
    Result := 'TypeError'
  else if (E is EFunctValueError) or (E is EOperatorValueError) then
    Result := 'ValueError'
  else if (E is EFunctAttributeError) or (E is EOperatorAttributeError) then
    Result := 'AttributeError'
  else
    Result := E.ClassName;
end;

function ErrText(E: Exception): string;
begin
  Result := 'E:' + ExcName(E) + ':' + E.Message;
end;

function Dump(const V: TJsonValue): string;
begin
  Result := JsonDump(V, -1, True);
end;

function KwToJson(const Kw: TPyKwArgs): TJsonValue;
begin
  Result := JsonObject(Kw.Names, Kw.Values);
end;

function JsonToKw(const V: TJsonValue): TPyKwArgs;
begin
  Result := MakeKw(V.Keys, V.Values);
end;

{ echo(*args, **kw) -> [list(args), kw] }
function Echo(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
var
  A, K: TJsonValue;
begin
  A := JsonArray(Args);
  K := KwToJson(Kw);
  Result := JsonArray([A, K]);
end;

function LoggingEcho(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  Result := Echo(Args, Kw);
  SetLength(CallLog, Length(CallLog) + 1);
  CallLog[High(CallLog)] := Result;
end;

function RAdd(const A, B: TJsonValue): TJsonValue;
begin
  Result := OpAdd(A, B);
end;

function RSub(const A, B: TJsonValue): TJsonValue;
begin
  Result := OpSub(A, B);
end;

function RMul(const A, B: TJsonValue): TJsonValue;
begin
  Result := OpMul(A, B);
end;

function RConcat(const A, B: TJsonValue): TJsonValue;
begin
  Result := OpConcat(A, B);
end;

function ROr(const A, B: TJsonValue): TJsonValue;
begin
  Result := OpOr(A, B);
end;

function RunReduce(const F: TStringArray): string;
var
  Fn: TPyBinary;
  Items, Init, R: TJsonValue;
begin
  case F[1] of
    'add': Fn := @RAdd;
    'sub': Fn := @RSub;
    'mul': Fn := @RMul;
    'concat': Fn := @RConcat;
  else
    Fn := @ROr;
  end;
  Items := JsonParse(F[2]);
  if Length(F) > 3 then
  begin
    Init := JsonParse(F[3]);
    R := ReduceVInit(Fn, Items.Items, Init);
  end
  else
    R := ReduceV(Fn, Items.Items);
  Result := Dump(R);
end;

function RunPartial(const F: TStringArray): string;
var
  P, Q: TPartial;
  A, K, Args, Keys, R: TJsonValue;
  I: Integer;
begin
  A := JsonParse(F[1]);
  K := JsonParse(F[2]);
  P := TPartial.Create(@Echo, A.Items, JsonToKw(K));
  try
    if F[3] <> '-' then
    begin
      A := JsonParse(F[3]);
      K := JsonParse(F[4]);
      Q := TPartial.CreateFrom(P, A.Items, JsonToKw(K));
      P.Free;
      P := Q;
    end;
    A := JsonParse(F[5]);
    K := JsonParse(F[6]);
    R := P.Call(A.Items, JsonToKw(K));
    Args := JsonArray([]);
    SetLength(Args.Items, P.ArgCount);
    for I := 0 to P.ArgCount - 1 do
      Args.Items[I] := P.Args[I];
    Keys := KwToJson(P.Keywords);
    Result := Dump(JsonArray([Args, Keys, R]));
  finally
    P.Free;
  end;
end;

function RunLRU(const F: TStringArray): string;
var
  C: TLRUCacheV;
  Script, Step, Outs, Log, R, Args, Kw: TJsonValue;
  Info: TPyCacheInfo;
  MaxV: TJsonValue;
  I: Integer;
  Typed: Boolean;
  Hits, Misses, MaxJ, Curr: TJsonValue;
begin
  CallLog := nil;
  MaxV := JsonParse(F[1]);
  Typed := F[2] = 'true';
  if MaxV.Kind = jkNull then
    C := TLRUCacheV.CreateUnbounded(@LoggingEcho, Typed)
  else
    C := TLRUCacheV.Create(@LoggingEcho, MaxV.IntValue, Typed);
  try
    Script := JsonParse(F[3]);
    Outs := JsonArray([]);
    SetLength(Outs.Items, Length(Script.Items));
    for I := 0 to High(Script.Items) do
    begin
      Step := Script.Items[I];
      case Step.Items[0].StringValue of
        'c':
          begin
            Args := Step.Items[1];
            Kw := Step.Items[2];
            try
              R := C.Call(Args.Items, JsonToKw(Kw));
            except
              on E: Exception do
                R := JsonString(ErrText(E));
            end;
          end;
        'x':
          begin
            C.CacheClear;
            R := JsonNull;
          end;
      else
        begin
          Info := C.CacheInfo;
          Hits := JsonInt(Info.Hits);
          Misses := JsonInt(Info.Misses);
          if Info.MaxSize < 0 then
            MaxJ := JsonNull
          else
            MaxJ := JsonInt(Info.MaxSize);
          Curr := JsonInt(Info.CurrSize);
          R := JsonArray([Hits, Misses, MaxJ, Curr]);
        end;
      end;
      Outs.Items[I] := R;
    end;
    Log := JsonArray(CallLog);
    Result := Dump(JsonArray([Outs, Log]));
  finally
    C.Free;
  end;
end;

function NumOf(const V: TJsonValue): Double;
begin
  if V.Kind = jkBool then
    Result := Ord(V.BoolValue)
  else if V.IsInt then
    Result := V.IntValue
  else
    Result := V.NumberValue;
end;

function Sign(X: Double): Integer;
begin
  Result := Ord(X > 0) - Ord(X < 0);
end;

function PyMod3(const V: TJsonValue): Int64;
begin
  Result := V.IntValue mod 3;
  if Result < 0 then
    Inc(Result, 3);
end;

function CpLen(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

function CmpNum(const A, B: TJsonValue): Integer;
begin
  Result := Sign(NumOf(A) - NumOf(B));
end;

function CmpRev(const A, B: TJsonValue): Integer;
begin
  Result := Sign(NumOf(B) - NumOf(A));
end;

function CmpMod3(const A, B: TJsonValue): Integer;
begin
  Result := PyMod3(A) - PyMod3(B);
end;

function CmpLen(const A, B: TJsonValue): Integer;
begin
  Result := CpLen(A.StringValue) - CpLen(B.StringValue);
end;

function CmpFirst(const A, B: TJsonValue): Integer;
begin
  Result := Sign(NumOf(A.Items[0]) - NumOf(B.Items[0]));
end;

function CmpZero(const A, B: TJsonValue): Integer;
begin
  Result := 0;
end;

function RunCmpToKey(const F: TStringArray): string;
var
  Cmp: TPyCompare;
  Items: TJsonValue;
  Sorted: TJsonValueArray;
begin
  case F[1] of
    'num': Cmp := @CmpNum;
    'rev': Cmp := @CmpRev;
    'mod3': Cmp := @CmpMod3;
    'len': Cmp := @CmpLen;
    'first': Cmp := @CmpFirst;
  else
    Cmp := @CmpZero;
  end;
  Items := JsonParse(F[2]);
  SortWithComparatorV(Items.Items, Cmp, Sorted);
  Result := Dump(JsonArray(Sorted));
end;

{ total_ordering's test class: the comparisons order by OKey (int
  mod 3, str length) and return NotImplemented across str/int;
  equality is value equality. }
function OKey(const V: TJsonValue): Int64;
begin
  if V.Kind = jkString then
    Result := CpLen(V.StringValue)
  else
    Result := PyMod3(V);
end;

function Mixed(const A, B: TJsonValue): Boolean;
begin
  Result := (A.Kind = jkString) <> (B.Kind = jkString);
end;

function OrdOf(B: Boolean): TOrderResult;
begin
  if B then
    Result := orTrue
  else
    Result := orFalse;
end;

function OLt(const A, B: TJsonValue): TOrderResult;
begin
  if Mixed(A, B) then Exit(orNotImplemented);
  Result := OrdOf(OKey(A) < OKey(B));
end;

function OLe(const A, B: TJsonValue): TOrderResult;
begin
  if Mixed(A, B) then Exit(orNotImplemented);
  Result := OrdOf(OKey(A) <= OKey(B));
end;

function OGt(const A, B: TJsonValue): TOrderResult;
begin
  if Mixed(A, B) then Exit(orNotImplemented);
  Result := OrdOf(OKey(A) > OKey(B));
end;

function OGe(const A, B: TJsonValue): TOrderResult;
begin
  if Mixed(A, B) then Exit(orNotImplemented);
  Result := OrdOf(OKey(A) >= OKey(B));
end;

function OEq(const A, B: TJsonValue): Boolean;
begin
  if Mixed(A, B) then
    Result := False
  else if A.Kind = jkString then
    Result := A.StringValue = B.StringValue
  else
    Result := A.IntValue = B.IntValue;
end;

function RunTotalOrdering(const F: TStringArray): string;
var
  Mask: Integer;
  T: TTotalOrdering;
  Fns: array[0..3] of TRichCompare;
  Op: TOrderOp;
  R: TOrderResult;
  A, B: TJsonValue;
begin
  Mask := StrToInt(F[1]);
  Fns[0] := nil; Fns[1] := nil; Fns[2] := nil; Fns[3] := nil;
  if Mask and 1 <> 0 then Fns[0] := @OLt;
  if Mask and 2 <> 0 then Fns[1] := @OLe;
  if Mask and 4 <> 0 then Fns[2] := @OGt;
  if Mask and 8 <> 0 then Fns[3] := @OGe;
  case F[2] of
    'lt': Op := ooLt;
    'le': Op := ooLe;
    'gt': Op := ooGt;
  else
    Op := ooGe;
  end;
  A := JsonParse(F[3]);
  B := JsonParse(F[4]);
  T := TTotalOrdering.Create(Fns[0], Fns[1], Fns[2], Fns[3], @OEq);
  try
    R := T.Compare(Op, A, B);
  finally
    T.Free;
  end;
  case R of
    orTrue: Result := 'T';
    orFalse: Result := 'F';
  else
    Result := 'N';
  end;
end;

function Tagged(const Tag: string;
  const Args: array of TJsonValue): TJsonValue;
var
  T, N, L: TJsonValue;
begin
  T := JsonString(Tag);
  N := JsonString(PyTypeName(Args[0]));
  L := JsonInt(Length(Args));
  Result := JsonArray([T, N, L]);
end;

function ImplDefault(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  Result := Tagged('default', Args);
end;

function ImplObject(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  Result := Tagged('object', Args);
end;

function ImplNone(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  Result := Tagged('NoneType', Args);
end;

function ImplBool(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  Result := Tagged('bool', Args);
end;

function ImplInt(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  Result := Tagged('int', Args);
end;

function ImplFloat(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  Result := Tagged('float', Args);
end;

function ImplStr(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  Result := Tagged('str', Args);
end;

function ImplList(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  Result := Tagged('list', Args);
end;

function ImplDict(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  Result := Tagged('dict', Args);
end;

function ImplFor(const T: string): TPyCallable;
begin
  case T of
    'object': Result := @ImplObject;
    'NoneType': Result := @ImplNone;
    'bool': Result := @ImplBool;
    'int': Result := @ImplInt;
    'float': Result := @ImplFloat;
    'str': Result := @ImplStr;
    'list': Result := @ImplList;
  else
    Result := @ImplDict;
  end;
end;

function RunSingleDispatch(const F: TStringArray): string;
var
  SD: TSingleDispatch;
  Types, Args: TJsonValue;
  I: Integer;
begin
  SD := TSingleDispatch.Create('fun', @ImplDefault);
  try
    Types := JsonParse(F[1]);
    for I := 0 to High(Types.Items) do
      SD.Register(Types.Items[I].StringValue,
        ImplFor(Types.Items[I].StringValue));
    Args := JsonParse(F[2]);
    Result := Dump(SD.Call(Args.Items, NoKw));
  finally
    SD.Free;
  end;
end;

function StrList(const V: TJsonValue): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(V.Items) do
    Result[I] := V.Items[I].StringValue;
end;

function RunUpdateWrapper(const F: TStringArray): string;
var
  Wrapper, Wrapped, Assigned, Updated: TJsonValue;
  AssignedNames, UpdatedNames: TStringArray;
begin
  Wrapper := JsonParse(F[1]);
  Wrapped := JsonParse(F[2]);
  Assigned := JsonParse(F[3]);
  Updated := JsonParse(F[4]);
  try
    if Assigned.Kind = jkNull then
      UpdateWrapper(Wrapper, Wrapped)
    else
    begin
      AssignedNames := StrList(Assigned);
      UpdatedNames := StrList(Updated);
      UpdateWrapperWith(Wrapper, Wrapped, AssignedNames, UpdatedNames);
    end;
    Result := Dump(Wrapper);
  except
    { a missing attribute on the wrapper: CPython's message is the
      object model's, so only the class is compared }
    on E: EFunctAttributeError do
      if Copy(E.Message, 1, 1) = #39 then
        Result := ErrText(E)
      else
        Result := 'E:AttributeError';
  end;
end;

function RunFunctoolsCase(const C: string): string;
var
  F: TStringArray;
begin
  F := C.Split(['`']);
  try
    case F[0] of
      'r': Result := RunReduce(F);
      'p': Result := RunPartial(F);
      'l': Result := RunLRU(F);
      'k': Result := RunCmpToKey(F);
      't': Result := RunTotalOrdering(F);
      's': Result := RunSingleDispatch(F);
      'w': Result := RunUpdateWrapper(F);
    else
      Result := 'unknown case kind ' + F[0];
    end;
  except
    on E: Exception do
      Result := ErrText(E);
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to FunctoolsCaseCount - 1 do
  begin
    Got := RunFunctoolsCase(FunctoolsCases[I]);
    if Got <> FunctoolsExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 25 then
        WriteLn('golden ', I, ': ', Copy(FunctoolsCases[I], 1, 200),
          LineEnding, '  got      ', Copy(Got, 1, 300), LineEnding,
          '  expected ', Copy(FunctoolsExpected[I], 1, 300));
    end;
    Check(Got = FunctoolsExpected[I], 'functools golden ' + IntToStr(I));
  end;
end;

var
  R: TDoubleArray;
  P2: TPartialBinary;
  Cache: TLRUCache;

{$I functools_dispatch_goldens.inc}

{ which class is chosen (src/functools_dispatch_goldens.py) }
procedure TestDispatch;
const
  TYPES: array[0..7] of string = ('object', 'NoneType', 'bool', 'int',
    'float', 'str', 'list', 'dict');
var
  I, J: Integer;
  Got, One: string;
begin
  for I := 0 to DispatchCount - 1 do
  begin
    Got := '';
    for J := 0 to High(TYPES) do
    begin
      try
        One := FunctUtils.DispatchClass(TYPES[J],
          DispatchRegistered[I].Split([' ']));
      except
        on E: EFunctRuntimeError do
          One := 'E:' + E.Message;
      end;
      if J > 0 then
        Got := Got + '|';
      Got := Got + One;
    end;
    Check(DispatchChosen[I] = Got, 'dispatch ' + DispatchRegistered[I] +
      ' (expected ' + DispatchChosen[I] + ', got ' + Got + ')');
  end;
end;

type
  TCell = class
    Alive: Boolean;
    Calls: Integer;
    Dict: TJsonValue;
  end;

function ShowCall(const Name: string; const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
var
  I: Integer;
  Text: string;
begin
  Text := Name;
  for I := 0 to High(Args) do
    Text := Text + ' ' + Json.JsonDump(Args[I]);
  for I := 0 to High(Kw.Names) do
    Text := Text + ' ' + Kw.Names[I] + '=' + Json.JsonDump(Kw.Values[I]);
  Result := Json.JsonString(Text);
end;

function SetState(Obj: TObject; const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  TCell(Obj).Alive := Args[0].BoolValue;
  Result := ShowCall('set_state', Args, Kw);
end;

function NegAny(Obj: TObject; const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  Inc(TCell(Obj).Calls);
  Result := ShowCall('any', Args, Kw);
end;

function NegInt(Obj: TObject; const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  Inc(TCell(Obj).Calls);
  Result := ShowCall('int', Args, Kw);
end;

function NegSequence(Obj: TObject; const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  Inc(TCell(Obj).Calls);
  Result := ShowCall('sequence', Args, Kw);
end;

function CountCalls(Obj: TObject): TJsonValue;
begin
  Inc(TCell(Obj).Calls);
  Result := Json.JsonInt(TCell(Obj).Calls * 10);
end;

function ErrorOf(P: TCachedProperty; Obj: TObject;
  var Dict: TJsonValue): string;
begin
  Result := '';
  try
    P.Get(Obj, Dict);
  except
    on E: EFunctTypeError do
      Result := E.Message;
  end;
end;

procedure CheckText(const Expected, Actual, What: string);
begin
  Check(Expected = Actual, What + ' (expected [' + Expected + '], got [' +
    Actual + '])');
end;

procedure TestMethods;
var
  Cell: TCell;
  Alive, More: TPartialMethod;
  Neg: TSingleDispatchMethod;
  Prop: TCachedProperty;
  Nothing: TJsonValue;
  Raised: string;
begin
  Cell := TCell.Create;
  Cell.Dict := Json.JsonParse('{}');
  Alive := TPartialMethod.Create(@SetState, [Json.JsonBool(True)],
    FunctUtils.MakeKw(['a', 'b'], [Json.JsonInt(1), Json.JsonInt(2)]));
  CheckText('set_state true a=1 b=2',
    Alive.Call(Cell, [], FunctUtils.NoKw).StringValue, 'partialmethod');
  Check(Cell.Alive, 'partialmethod gives self');
  More := TPartialMethod.CreateFrom(Alive, [Json.JsonString('x')],
    FunctUtils.MakeKw(['b'], [Json.JsonInt(3)]));
  Check(More.ArgCount = 2, 'a partialmethod of one is flat');
  CheckText('set_state true "x" 5 a=1 b=3 c=4',
    More.Call(Cell, [Json.JsonInt(5)],
    FunctUtils.MakeKw(['c'], [Json.JsonInt(4)])).StringValue,
    'partialmethod of one');

  Neg := TSingleDispatchMethod.Create(@NegAny);
  Neg.Register('int', @NegInt);
  Neg.Register('collections.abc.Sequence', @NegSequence);
  CheckText('int 5', Neg.Call(Cell, [Json.JsonInt(5)],
    FunctUtils.NoKw).StringValue, 'singledispatchmethod, int');
  CheckText('int true', Neg.Call(Cell, [Json.JsonBool(True)],
    FunctUtils.NoKw).StringValue, 'singledispatchmethod, bool');
  CheckText('sequence "s"', Neg.Call(Cell, [Json.JsonString('s')],
    FunctUtils.NoKw).StringValue, 'singledispatchmethod, str');
  CheckText('any 2.5', Neg.Call(Cell, [Json.JsonNumber(2.5)],
    FunctUtils.NoKw).StringValue, 'singledispatchmethod, float');
  Raised := '';
  try
    Neg.Call(Cell, [], FunctUtils.NoKw);
  except
    on E: EFunctIndexError do
      Raised := E.Message;
  end;
  CheckText('tuple index out of range', Raised, 'no argument');

  Cell.Calls := 0;
  Prop := TCachedProperty.Create(@CountCalls);
  CheckText('Cannot use cached_property instance without calling ' +
    '__set_name__ on it.', ErrorOf(Prop, Cell, Cell.Dict), 'no name');
  Prop.SetName('stdev');
  Prop.SetName('stdev');
  Raised := '';
  try
    Prop.SetName('variance');
  except
    on E: EFunctTypeError do
      Raised := E.Message;
  end;
  CheckText('Cannot assign the same cached_property to two different ' +
    'names (''stdev'' and ''variance'').', Raised, 'two names');
  Check(Prop.Get(Cell, Cell.Dict).IntValue = 10, 'cached_property');
  Check(Prop.Get(Cell, Cell.Dict).IntValue = 10, 'cached_property again');
  CheckText('{"stdev": 10}', Json.JsonDump(Cell.Dict),
    'the instance''s dict');
  Cell.Dict := Json.JsonParse('{}');
  Check(Prop.Get(Cell, Cell.Dict).IntValue = 20, 'after del');
  Nothing := Json.JsonNull;
  CheckText('No ''__dict__'' attribute on ''TCell'' instance to cache ' +
    '''stdev'' property.', ErrorOf(Prop, Cell, Nothing), 'no __dict__');
  Prop.Free;
  Neg.Free;
  More.Free;
  Alive.Free;
  Cell.Free;
end;

{ longer texts first, then by the text; the amount is no 1 on purpose }
function ByLength(const A, B: TJsonValue): Integer;
begin
  Result := 3 * (Length(B.StringValue) - Length(A.StringValue));
end;

{ cmp_to_key(), cache_parameters(), and a union and .registry of
  singledispatch; the answers are those of Python 3.12 }
procedure TestAdditions;
var
  A, B, C: FunctUtils.TCmpKey;
  Cache: TLRUCacheV;
  D: TSingleDispatch;
begin
  A := FunctUtils.CmpToKey(@ByLength, Json.JsonString('aaa'));
  B := FunctUtils.CmpToKey(@ByLength, Json.JsonString('b'));
  C := FunctUtils.CmpToKey(@ByLength, Json.JsonString('ccc'));
  Check((A < B) and (A <= B) and (A <> B) and not (A > B) and
    not (A >= B) and not (A = B), 'cmp_to_key: smaller');
  Check((A = C) and (A <= C) and (A >= C) and not (A <> C) and
    not (A < C) and not (A > C), 'cmp_to_key: equal');
  Check((B > C) and (B.Compare(C) = 6), 'cmp_to_key: larger');
  Cache := TLRUCacheV.Create(@LoggingEcho, 5, True);
  try
    Check(Json.JsonDump(Cache.CacheParameters) =
      '{"maxsize": 5, "typed": true}', 'cache_parameters');
  finally
    Cache.Free;
  end;
  Cache := FunctUtils.CacheV(@LoggingEcho);
  try
    Check(Json.JsonDump(Cache.CacheParameters) =
      '{"maxsize": null, "typed": false}', 'cache_parameters of cache()');
  finally
    Cache.Free;
  end;
  D := TSingleDispatch.Create('fun', nil);
  try
    D.Register(['int', 'str'], @LoggingEcho);
    D.Register('int', nil);
    Check(string.Join(' ', D.Registry) = 'object int str', 'registry');
    Check(D.DispatchFor('str') = TPyCallable(@LoggingEcho),
      'register a union');
    Check(D.DispatchFor('bool') = nil, 'bool goes to int');
  finally
    D.Free;
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  // === reduce goldens ===

  Check(Reduce([1, 2, 3, 4], @AddFunc) = 10, 'reduce sum golden');
  Check(Reduce([1, 2, 3, 4], @MulFunc) = 24, 'reduce product golden');
  Check(ReduceInit([1, 2, 3], @AddFunc, 100) = 106,
    'reduce with initial golden');
  Check(ReduceInit([], @AddFunc, 100) = 100,
    'reduce empty with initial golden');
  Check(Reduce([5], @AddFunc) = 5, 'reduce single golden');

  // === partial goldens ===

  P2 := MakePartialBinary(@PowFunc, 2);
  Check(CallPartialBinaryWith(P2, 3) = 8, 'partial preset first arg golden');
  P2 := MakePartialBinary2(@PowFunc, 2, 3);
  Check(CallPartialBinary(P2) = 8, 'partial preset both args golden');
  Check(CallPartialBinaryWith(P2, 4) = 16,
    'partial call-time arg overrides preset golden');

  // === cmp_to_key / sort goldens ===

  SortWithComparator([3, 1, 2], @CmpAsc, R);
  CheckArray([1, 2, 3], R, 'sort ascending comparator golden');
  SortWithComparator([3, 1, 2], @CmpDesc, R);
  CheckArray([3, 2, 1], R, 'sort descending comparator golden');
  SortByKey([3, -1, 2, -2], @AbsKey, R);
  CheckArray([-1, 2, -2, 3], R, 'sort by abs key stable golden');
  SortByKey([3, 1, 2], nil, R);
  CheckArray([1, 2, 3], R, 'sort by identity key golden');
  SortByKey([], @AbsKey, R);
  Check(Length(R) = 0, 'sort empty golden');

  // === lru_cache goldens (CPython 3.12 probe) ===

  SquareCalls := 0;
  Cache := LRUCacheCreate(@CountingSquare, 2);
  Check(LRUCacheCall(Cache, 1) = 1, 'lru value 1 golden');
  Check(LRUCacheCall(Cache, 2) = 4, 'lru value 2 golden');
  Check(LRUCacheCall(Cache, 1) = 1, 'lru hit value golden');
  Check(LRUCacheCall(Cache, 3) = 9, 'lru value 3 golden');
  Check(LRUCacheCall(Cache, 2) = 4, 'lru evicted 2 recomputed golden');
  Check(LRUCacheCall(Cache, 1) = 1, 'lru evicted 1 recomputed golden');
  Check(SquareCalls = 5, 'lru underlying calls golden');
  Check(LRUCacheHits(Cache) = 1, 'lru hits golden');
  Check(LRUCacheMisses(Cache) = 5, 'lru misses golden');
  Check(LRUCacheSize(Cache) = 2, 'lru currsize golden');
  Check(LRUCacheMaxSize(Cache) = 2, 'lru maxsize golden');
  Check(not LRUCacheIsUnbounded(Cache), 'lru bounded flag');

  SquareCalls := 0;
  Cache := LRUCacheCreate(@CountingSquare, 0);
  LRUCacheCall(Cache, 5);
  LRUCacheCall(Cache, 5);
  Check(SquareCalls = 2, 'lru maxsize 0 never caches golden');
  Check((LRUCacheHits(Cache) = 0) and (LRUCacheMisses(Cache) = 2) and
    (LRUCacheSize(Cache) = 0), 'lru maxsize 0 stats golden');

  Cache := LRUCacheCreate(@CountingSquare, -3);
  LRUCacheCall(Cache, 5);
  Check(LRUCacheMaxSize(Cache) = 0,
    'lru negative maxsize behaves as 0 golden');

  SquareCalls := 0;
  Cache := LRUCacheCreateUnbounded(@CountingSquare);
  LRUCacheCall(Cache, 1);
  LRUCacheCall(Cache, 1);
  LRUCacheCall(Cache, 2);
  Check(SquareCalls = 2, 'lru unbounded calls golden');
  Check(LRUCacheIsUnbounded(Cache), 'lru unbounded flag');
  LRUCacheClear(Cache);
  Check((LRUCacheHits(Cache) = 0) and (LRUCacheMisses(Cache) = 0) and
    (LRUCacheSize(Cache) = 0), 'lru clear resets stats golden');
  LRUCacheCall(Cache, 1);
  Check(SquareCalls = 3, 'lru clear drops entries golden');

  Cache := LRUCacheCreateDefault(@CountingSquare);
  Check(LRUCacheMaxSize(Cache) = 128, 'lru default maxsize golden');

  // === Errors ===

  try
    Reduce([], @AddFunc);
    Check(False, 'reduce empty raises (no exception)');
  except
    on E: EFunctError do
      Check(E.Message =
        'reduce() of empty iterable with no initial value',
        'reduce empty raises');
  end;
  try
    Reduce([1], nil);
    Check(False, 'reduce nil func raises (no exception)');
  except
    on E: EFunctError do
      Check(True, 'reduce nil func raises');
  end;
  try
    P2 := MakePartialBinary(@PowFunc, 2);
    CallPartialBinary(P2);
    Check(False, 'partial missing arg raises (no exception)');
  except
    on E: EFunctError do
      Check(E.Message = 'partial requires 2 arguments',
        'partial missing arg raises');
  end;
  try
    SortWithComparator([1], nil, R);
    Check(False, 'sort nil comparator raises (no exception)');
  except
    on E: EFunctError do
      Check(True, 'sort nil comparator raises');
  end;

  try
    Cache := LRUCacheCreate(nil, 2);
    Check(False, 'lru nil func raises (no exception)');
  except
    on E: EFunctError do
      Check(True, 'lru nil func raises');
  end;

  TestGoldens;
  TestDispatch;
  TestMethods;
  TestAdditions;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
