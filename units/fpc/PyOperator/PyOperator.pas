unit PyOperator;

{ PyOperator - Pascal port of Python's operator module
  (subset over TJsonValue).

  Ported from CPython 3.12 Lib/operator.py documented
  behaviour: itemgetter/attrgetter (including slices,
  negative indices and multiple keys), getitem/setitem,
  truth, the rich comparisons (eq/ne/lt/le/gt/ge with
  CPython cross-type semantics and TypeError messages),
  contains, index, countOf, indexOf, length_hint, is_/is_not,
  and the numeric arithmetic operators add/sub/mul/
  truediv/floordiv/mod/pow/neg/abs over int/float/bool,
  plus str/list concatenation and repetition.

  Documented gaps and adaptations:
  - Multi-key getters return a JsonArray (tuple stand-in).
  - Dict keys are strings in the value model: integer keys
    in getitem/setitem/contains are handled as CPython
    would for a missing int key on a str-keyed dict
    (getitem int -> KeyError of the int; setitem int
    creates the decimal-string key - a documented
    conflation since int/str dict keys are unrepresentable
    distinctly).
  - Depth pass 2026-12-17: not_, pos, invert/inv, and_/or_/
    xor (dict | dict merge included), lshift/rshift, matmul,
    concat, delitem and every in-place operator (iadd ...
    iconcat; list +=/*= and dict |= mutate the var operand
    as CPython mutates the object) are ported. A left shift
    past Int64 falls back to Double like the other int ops.
  - methodcaller: the value model has no methods, so
    TMethodCaller looks the name up in a registry keyed by
    type name (RegisterOpMethod). Registered at start-up:
    list append/extend/insert/pop/remove/index/count/clear/
    copy/reverse; dict get/keys/values/items/pop/popitem/
    setdefault/copy/clear/update; str find/rfind/index/
    rindex/count/startswith/endswith/replace/join/split/
    rsplit/strip/lstrip/rstrip/partition/rpartition/
    removeprefix/removesuffix (on code points; whitespace is
    str.isspace). Dict views and tuples come back as lists.
    Tuple arguments (startswith/endswith) do not exist in
    the value model. Arity errors raise TypeError, but their
    messages are not CPython's. Non-str dict keys in
    setdefault/update/|= raise EOperatorTypeError.
  - %-formatting via mod on strings is not ported.
  - Float floordiv/mod follow _float_div_mod with an exact
    fmod (2026-12-17 fix: Math.Floor returned a 32-bit
    Integer and Math.FMod rounds).
  - Int64 overflow in int arithmetic falls back to a
    Double result (CPython would produce a bigint).
  - Sequence repetition counts above 100000000 raise
    EOperatorError instead of attempting the allocation.
  - is_ for scalars is value equality (CPython identity
    for immutables is implementation-defined); empty
    containers cannot be identity-keyed and compare
    non-identical.
  - The unit initialization masks FP exceptions so inf/nan
    arithmetic follows IEEE/Python semantics instead of
    raising FPC EInvalidOp/EOverflow: MXCSR directly on
    x86_64, Math.SetExceptionMask elsewhere (FPC on
    Apple-silicon macOS traps by default: comparing a NaN
    died with EXC_BAD_INSTRUCTION). A side effect is
    process-wide once this unit is initialized.
  - countOf/indexOf on strings and dicts follow
    PySequence_Count/Index (element/key-wise equality),
    as in CPython's operator module. }

{$mode objfpc}{$H+}
{$ifdef cpux86_64}{$asmmode intel}{$endif}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Json;

type
  EOperatorError = class(Exception);
  EOperatorTypeError = class(EOperatorError);
  EOperatorIndexError = class(EOperatorError);
  EOperatorValueError = class(EOperatorError);
  EOperatorKeyError = class(EOperatorError);
  EOperatorAttributeError = class(EOperatorError);
  EOperatorZeroDivisionError = class(EOperatorError);

  TSliceRec = record
    HasStart, HasStop, HasStep: Boolean;
    Start, Stop, Step: Int64;
  end;

  TItemKey = record
    Kind: Integer; { 0 int, 1 string, 2 slice }
    IntVal: Int64;
    StrVal: string;
    Slice: TSliceRec;
  end;

  TItemGetter = class
  private
    FKeys: array of TItemKey;
    FMultiple: Boolean;
    function GetOne(const Item: TJsonValue;
      const Key: TItemKey): TJsonValue;
  public
    constructor CreateOne(const Key: TItemKey);
    constructor CreateMany(const Keys: array of TItemKey);
    function Get(const Item: TJsonValue): TJsonValue;
  end;

  TAttrGetter = class
  private
    FNames: TStringArray;
    FMultiple: Boolean;
  public
    constructor CreateOne(const Name: string);
    constructor CreateMany(const Names: TStringArray);
    function Get(const Item: TJsonValue): TJsonValue;
  end;

function SliceAll: TSliceRec;
function SliceRange(Start, Stop: Int64): TSliceRec;
function SliceFull(Start, Stop, Step: Int64;
  HasS, HasE, HasSt: Boolean): TSliceRec;
function IntKeyOf(N: Int64): TItemKey;
function StrKeyOf(const S: string): TItemKey;
function SliceKeyOf(const Sl: TSliceRec): TItemKey;

function OpGetItem(const Obj: TJsonValue;
  const Key: TItemKey): TJsonValue;
procedure OpSetItem(var Obj: TJsonValue;
  const Key: TItemKey; const Val: TJsonValue);

function OpTruth(const V: TJsonValue): Boolean;
function OpEq(A, B: TJsonValue): Boolean;
function OpNe(A, B: TJsonValue): Boolean;
function OpLt(A, B: TJsonValue): Boolean;
function OpLe(A, B: TJsonValue): Boolean;
function OpGt(A, B: TJsonValue): Boolean;
function OpGe(A, B: TJsonValue): Boolean;
function OpContains(A, B: TJsonValue): Boolean;
function OpIndex(const V: TJsonValue): Int64;
function OpCountOf(Seq, V: TJsonValue): Int64;
function OpIndexOf(Seq, V: TJsonValue): Int64;
function OpLengthHint(const V: TJsonValue;
  DefaultVal: Int64 = 0): Int64;
function OpIs(A, B: TJsonValue): Boolean;
function OpIsNot(A, B: TJsonValue): Boolean;

function OpAdd(A, B: TJsonValue): TJsonValue;
function OpSub(A, B: TJsonValue): TJsonValue;
function OpMul(A, B: TJsonValue): TJsonValue;
function OpTrueDiv(A, B: TJsonValue): TJsonValue;
function OpFloorDiv(A, B: TJsonValue): TJsonValue;
function OpMod(A, B: TJsonValue): TJsonValue;
function OpPow(A, B: TJsonValue): TJsonValue;
function OpNeg(const V: TJsonValue): TJsonValue;
function OpAbs(const V: TJsonValue): TJsonValue;

{ ---- Depth pass 2026-12-17: the rest of operator ---- }

function OpNot(const V: TJsonValue): Boolean;
function OpPos(const V: TJsonValue): TJsonValue;
function OpInvert(const V: TJsonValue): TJsonValue;
function OpInv(const V: TJsonValue): TJsonValue;
function OpAnd(A, B: TJsonValue): TJsonValue;
function OpOr(A, B: TJsonValue): TJsonValue;
function OpXor(A, B: TJsonValue): TJsonValue;
function OpLShift(A, B: TJsonValue): TJsonValue;
function OpRShift(A, B: TJsonValue): TJsonValue;
function OpMatMul(A, B: TJsonValue): TJsonValue;
function OpConcat(A, B: TJsonValue): TJsonValue;
procedure OpDelItem(var Obj: TJsonValue; const Key: TItemKey);

{ In-place operators (a op= b). A list or dict operand A is mutated
  in place, as in CPython (list +=, *=, dict |=); for every other
  type A is left alone. The result is returned in both cases. }
function OpIAdd(var A: TJsonValue; B: TJsonValue): TJsonValue;
function OpISub(var A: TJsonValue; B: TJsonValue): TJsonValue;
function OpIMul(var A: TJsonValue; B: TJsonValue): TJsonValue;
function OpITrueDiv(var A: TJsonValue; B: TJsonValue): TJsonValue;
function OpIFloorDiv(var A: TJsonValue; B: TJsonValue): TJsonValue;
function OpIMod(var A: TJsonValue; B: TJsonValue): TJsonValue;
function OpIPow(var A: TJsonValue; B: TJsonValue): TJsonValue;
function OpIAnd(var A: TJsonValue; B: TJsonValue): TJsonValue;
function OpIOr(var A: TJsonValue; B: TJsonValue): TJsonValue;
function OpIXor(var A: TJsonValue; B: TJsonValue): TJsonValue;
function OpILShift(var A: TJsonValue; B: TJsonValue): TJsonValue;
function OpIRShift(var A: TJsonValue; B: TJsonValue): TJsonValue;
function OpIMatMul(var A: TJsonValue; B: TJsonValue): TJsonValue;
function OpIConcat(var A: TJsonValue; B: TJsonValue): TJsonValue;

type
  { A method of the value model: Self is mutable (list/dict methods
    change it in place). }
  TOpMethod = function(var Self: TJsonValue;
    const Args: array of TJsonValue; const KwNames: TStringArray;
    const KwValues: array of TJsonValue): TJsonValue;

  { methodcaller(name, /, *args, **kwargs). Methods are looked up in a
    registry keyed by type name ('str', 'list', 'dict', ...); the
    built-in list, dict and str methods listed in NOTICE.md are
    registered at start-up and callers may register more. }
  TMethodCaller = class
  private
    FName: string;
    FArgs: array of TJsonValue;
    FKwNames: TStringArray;
    FKwValues: array of TJsonValue;
  public
    constructor Create(const Name: string;
      const Args: array of TJsonValue);
    constructor CreateKw(const Name: string;
      const Args: array of TJsonValue; const KwNames: TStringArray;
      const KwValues: array of TJsonValue);
    function Call(var Obj: TJsonValue): TJsonValue;
  end;

procedure RegisterOpMethod(const TypeName, Name: string; Fn: TOpMethod);

implementation

uses
  Math, StringX;

function OpTypeName(const V: TJsonValue): string;
begin
  case V.Kind of
    jkNull: Result := 'NoneType';
    jkBool: Result := 'bool';
    jkNumber:
      if V.IsInt then
        Result := 'int'
      else
        Result := 'float';
    jkString: Result := 'str';
    jkArray: Result := 'list';
    jkObject: Result := 'dict';
  else
    Result := 'object';
  end;
end;

function IsIntLike(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkBool) or
    ((V.Kind = jkNumber) and V.IsInt);
end;

function IntLikeVal(const V: TJsonValue): Int64;
begin
  if V.Kind = jkBool then
    Result := Ord(V.BoolValue)
  else
    Result := V.IntValue;
end;

function IsNumeric(const V: TJsonValue): Boolean;
begin
  Result := IsIntLike(V) or
    ((V.Kind = jkNumber) and not V.IsInt);
end;

function NumAsDouble(const V: TJsonValue): Double;
begin
  if V.Kind = jkBool then
    Result := Ord(V.BoolValue)
  else if V.IsInt then
    Result := Double(V.IntValue)
  else
    Result := V.NumberValue;
end;

function SliceAll: TSliceRec;
begin
  Result.HasStart := False;
  Result.HasStop := False;
  Result.HasStep := False;
  Result.Start := 0;
  Result.Stop := 0;
  Result.Step := 1;
end;

function SliceRange(Start, Stop: Int64): TSliceRec;
begin
  Result := SliceAll;
  Result.HasStart := True;
  Result.Start := Start;
  Result.HasStop := True;
  Result.Stop := Stop;
end;

function SliceFull(Start, Stop, Step: Int64;
  HasS, HasE, HasSt: Boolean): TSliceRec;
begin
  Result.HasStart := HasS;
  Result.Start := Start;
  Result.HasStop := HasE;
  Result.Stop := Stop;
  Result.HasStep := HasSt;
  Result.Step := Step;
end;

function IntKeyOf(N: Int64): TItemKey;
begin
  Result.Kind := 0;
  Result.IntVal := N;
  Result.StrVal := '';
  Result.Slice := SliceAll;
end;

function StrKeyOf(const S: string): TItemKey;
begin
  Result.Kind := 1;
  Result.IntVal := 0;
  Result.StrVal := S;
  Result.Slice := SliceAll;
end;

function SliceKeyOf(const Sl: TSliceRec): TItemKey;
begin
  Result.Kind := 2;
  Result.IntVal := 0;
  Result.StrVal := '';
  Result.Slice := Sl;
end;

function SliceRepr(const Sl: TSliceRec): string;
  function Part(Has: Boolean; V: Int64): string;
  begin
    if Has then
      Result := IntToStr(V)
    else
      Result := 'None';
  end;
begin
  Result := 'slice(' + Part(Sl.HasStart, Sl.Start) + ', ' +
    Part(Sl.HasStop, Sl.Stop) + ', ' +
    Part(Sl.HasStep, Sl.Step) + ')';
end;

{ CPython slice.indices() adjustment }
procedure SliceIndices(Len: Int64; const Sl: TSliceRec;
  out Start, Stop, Step: Int64);
var
  Lower, Upper: Int64;
begin
  Step := 1;
  if Sl.HasStep then
    Step := Sl.Step;
  if Step = 0 then
    raise EOperatorValueError.Create('slice step cannot be zero');
  if Step > 0 then
  begin
    Lower := 0;
    Upper := Len;
  end
  else
  begin
    Lower := -1;
    Upper := Len - 1;
  end;
  if Sl.HasStart then
  begin
    Start := Sl.Start;
    if Start < 0 then
      Start := Start + Len;
    if Start < Lower then
      Start := Lower
    else if Start > Upper then
      Start := Upper;
  end
  else if Step > 0 then
    Start := Lower
  else
    Start := Upper;
  if Sl.HasStop then
  begin
    Stop := Sl.Stop;
    if Stop < 0 then
      Stop := Stop + Len;
    if Stop < Lower then
      Stop := Lower
    else if Stop > Upper then
      Stop := Upper;
  end
  else if Step > 0 then
    Stop := Upper
  else
    Stop := Lower;
end;

function CpLenOf(const S: string): Integer;
var
  I, Cp, L: Integer;
begin
  Result := 0;
  I := 1;
  while I <= Length(S) do
  begin
    Cp := Byte(S[I]);
    if Cp < $80 then
      L := 1
    else if (Cp >= $C2) and (Cp <= $DF) then
      L := 2
    else if (Cp >= $E0) and (Cp <= $EF) then
      L := 3
    else if (Cp >= $F0) and (Cp <= $F4) then
      L := 4
    else
      L := 1;
    if I + L - 1 > Length(S) then
      L := Length(S) - I + 1;
    Inc(I, L);
    Inc(Result);
  end;
end;

function CpAt(const S: string; Idx: Integer): string;
var
  I, Cp, L, K: Integer;
begin
  Result := '';
  I := 1;
  K := 0;
  while I <= Length(S) do
  begin
    Cp := Byte(S[I]);
    if Cp < $80 then
      L := 1
    else if (Cp >= $C2) and (Cp <= $DF) then
      L := 2
    else if (Cp >= $E0) and (Cp <= $EF) then
      L := 3
    else if (Cp >= $F0) and (Cp <= $F4) then
      L := 4
    else
      L := 1;
    if I + L - 1 > Length(S) then
      L := Length(S) - I + 1;
    if K = Idx then
      Exit(Copy(S, I, L));
    Inc(I, L);
    Inc(K);
  end;
end;

function SliceString(const S: string; const Sl: TSliceRec): string;
var
  Len, Start, Stop, Step, I: Int64;
begin
  Len := CpLenOf(S);
  SliceIndices(Len, Sl, Start, Stop, Step);
  Result := '';
  I := Start;
  if Step > 0 then
  begin
    while I < Stop do
    begin
      Result := Result + CpAt(S, Integer(I));
      Inc(I, Step);
    end;
  end
  else
  begin
    while I > Stop do
    begin
      Result := Result + CpAt(S, Integer(I));
      Inc(I, Step);
    end;
  end;
end;

function WrapIndex(N, Len: Int64): Int64;
begin
  Result := N;
  if Result < 0 then
    Inc(Result, Len);
end;

function OpGetItem(const Obj: TJsonValue;
  const Key: TItemKey): TJsonValue;
var
  Idx, I, Start, Stop, Step: Int64;
  Len: Integer;
  Found: Boolean;
begin
  case Obj.Kind of
    jkArray:
      begin
        Len := Length(Obj.Items);
        if Key.Kind = 0 then
        begin
          Idx := WrapIndex(Key.IntVal, Len);
          if (Idx < 0) or (Idx >= Len) then
            raise EOperatorIndexError.Create(
              'list index out of range');
          Exit(Obj.Items[Integer(Idx)]);
        end
        else if Key.Kind = 2 then
        begin
          SliceIndices(Len, Key.Slice, Start, Stop, Step);
          Result := JsonArray([]);
          if Step > 0 then
          begin
            I := Start;
            while I < Stop do
            begin
              SetLength(Result.Items, Length(Result.Items) + 1);
              Result.Items[High(Result.Items)] :=
                Obj.Items[Integer(I)];
              Inc(I, Step);
            end;
          end
          else
          begin
            I := Start;
            while I > Stop do
            begin
              SetLength(Result.Items, Length(Result.Items) + 1);
              Result.Items[High(Result.Items)] :=
                Obj.Items[Integer(I)];
              Inc(I, Step);
            end;
          end;
          Exit;
        end
        else
          raise EOperatorTypeError.Create(
            'list indices must be integers or slices, not str');
      end;
    jkObject:
      begin
        if Key.Kind = 1 then
        begin
          Found := False;
          for I := 0 to High(Obj.Keys) do
            if Obj.Keys[I] = Key.StrVal then
            begin
              Result := Obj.Values[Integer(I)];
              Found := True;
            end;
          if not Found then
            raise EOperatorKeyError.Create(
              PythonReprStr(Key.StrVal));
          Exit;
        end
        else if Key.Kind = 0 then
          raise EOperatorKeyError.Create(IntToStr(Key.IntVal))
        else
          raise EOperatorKeyError.Create(SliceRepr(Key.Slice));
      end;
    jkString:
      begin
        Len := CpLenOf(Obj.StringValue);
        if Key.Kind = 0 then
        begin
          Idx := WrapIndex(Key.IntVal, Len);
          if (Idx < 0) or (Idx >= Len) then
            raise EOperatorIndexError.Create(
              'string index out of range');
          Exit(JsonString(CpAt(Obj.StringValue, Integer(Idx))));
        end
        else if Key.Kind = 2 then
          Exit(JsonString(SliceString(Obj.StringValue, Key.Slice)))
        else
          raise EOperatorTypeError.Create(
            'string indices must be integers, not ''str''');
      end;
  else
    raise EOperatorTypeError.Create(Format(
      '''%s'' object is not subscriptable',
      [OpTypeName(Obj)]));
  end;
end;

procedure OpSetItem(var Obj: TJsonValue;
  const Key: TItemKey; const Val: TJsonValue);
var
  Idx, I, J, Start, Stop, Step, Count: Int64;
  Len: Integer;
  Found: Boolean;
  NewItems: array of TJsonValue;
  KStr: string;
begin
  case Obj.Kind of
    jkArray:
      begin
        Len := Length(Obj.Items);
        if Key.Kind = 0 then
        begin
          Idx := WrapIndex(Key.IntVal, Len);
          if (Idx < 0) or (Idx >= Len) then
            raise EOperatorIndexError.Create(
              'list assignment index out of range');
          Obj.Items[Integer(Idx)] := Val;
        end
        else if Key.Kind = 2 then
        begin
          if Val.Kind <> jkArray then
            raise EOperatorTypeError.Create(
              'must assign iterable to extended slice');
          SliceIndices(Len, Key.Slice, Start, Stop, Step);
          if Step = 1 then
          begin
            { basic slice: replace [Start,Stop) with Val items }
            NewItems := nil;
            for I := 0 to Start - 1 do
            begin
              SetLength(NewItems, Length(NewItems) + 1);
              NewItems[High(NewItems)] := Obj.Items[Integer(I)];
            end;
            for I := 0 to High(Val.Items) do
            begin
              SetLength(NewItems, Length(NewItems) + 1);
              NewItems[High(NewItems)] := Val.Items[I];
            end;
            for I := Stop to Len - 1 do
            begin
              SetLength(NewItems, Length(NewItems) + 1);
              NewItems[High(NewItems)] := Obj.Items[Integer(I)];
            end;
            Obj.Items := NewItems;
          end
          else
          begin
            Count := 0;
            I := Start;
            if Step > 0 then
              while I < Stop do begin Inc(Count); Inc(I, Step); end
            else
              while I > Stop do begin Inc(Count); Inc(I, Step); end;
            if Count <> Length(Val.Items) then
              raise EOperatorValueError.Create(Format(
                'attempt to assign sequence of size %d to ' +
                'extended slice of size %d',
                [Length(Val.Items), Count]));
            I := Start;
            J := 0;
            if Step > 0 then
              while I < Stop do
              begin
                Obj.Items[Integer(I)] := Val.Items[Integer(J)];
                Inc(I, Step); Inc(J);
              end
            else
              while I > Stop do
              begin
                Obj.Items[Integer(I)] := Val.Items[Integer(J)];
                Inc(I, Step); Inc(J);
              end;
          end;
        end
        else
          raise EOperatorTypeError.Create(
            'list indices must be integers or slices, not str');
      end;
    jkObject:
      begin
        if Key.Kind = 2 then
          raise EOperatorTypeError.Create(
            'unhashable type: ''slice''');
        KStr := Key.StrVal;
        if Key.Kind = 0 then
          KStr := IntToStr(Key.IntVal);
        Found := False;
        for I := 0 to High(Obj.Keys) do
          if Obj.Keys[I] = KStr then
          begin
            Obj.Values[I] := Val;
            Found := True;
          end;
        if not Found then
        begin
          SetLength(Obj.Keys, Length(Obj.Keys) + 1);
          SetLength(Obj.Values, Length(Obj.Values) + 1);
          Obj.Keys[High(Obj.Keys)] := KStr;
          Obj.Values[High(Obj.Values)] := Val;
        end;
      end;
  else
    raise EOperatorTypeError.Create(Format(
      '''%s'' object does not support item assignment',
      [OpTypeName(Obj)]));
  end;
end;

function OpTruth(const V: TJsonValue): Boolean;
begin
  case V.Kind of
    jkNull: Result := False;
    jkBool: Result := V.BoolValue;
    jkNumber:
      if V.IsInt then
        Result := V.IntValue <> 0
      else
        Result := V.NumberValue <> 0.0;
    jkString: Result := Length(V.StringValue) > 0;
    jkArray: Result := Length(V.Items) > 0;
    jkObject: Result := Length(V.Keys) > 0;
  else
    Result := False;
  end;
end;

function ValuesEqual(A, B: TJsonValue): Boolean;
var
  I, J: Integer;
  Found: Boolean;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
      Exit(IntLikeVal(A) = IntLikeVal(B));
    Exit(NumAsDouble(A) = NumAsDouble(B));
  end;
  if A.Kind <> B.Kind then
    Exit(False);
  case A.Kind of
    jkNull: Result := True;
    jkBool: Result := A.BoolValue = B.BoolValue;
    jkString: Result := A.StringValue = B.StringValue;
    jkArray:
      begin
        if Length(A.Items) <> Length(B.Items) then
          Exit(False);
        for I := 0 to High(A.Items) do
          if not ValuesEqual(A.Items[I], B.Items[I]) then
            Exit(False);
        Result := True;
      end;
    jkObject:
      begin
        if Length(A.Keys) <> Length(B.Keys) then
          Exit(False);
        for I := 0 to High(A.Keys) do
        begin
          Found := False;
          for J := 0 to High(B.Keys) do
            if B.Keys[J] = A.Keys[I] then
            begin
              if not ValuesEqual(A.Values[I], B.Values[J]) then
                Exit(False);
              Found := True;
            end;
          if not Found then
            Exit(False);
        end;
        Result := True;
      end;
  else
    Result := False;
  end;
end;

function OpEq(A, B: TJsonValue): Boolean;
begin
  Result := ValuesEqual(A, B);
end;

function OpNe(A, B: TJsonValue): Boolean;
begin
  Result := not ValuesEqual(A, B);
end;

type
  TCmpRes = (cmpLess, cmpEqual, cmpGreater, cmpUnordered);

function CompareOrdered(A, B: TJsonValue;
  const Op: string): TCmpRes;
var
  I: Integer;
  Sub: TCmpRes;
  DA, DB: Double;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
    begin
      if IntLikeVal(A) < IntLikeVal(B) then
        Exit(cmpLess)
      else if IntLikeVal(A) > IntLikeVal(B) then
        Exit(cmpGreater)
      else
        Exit(cmpEqual);
    end;
    DA := NumAsDouble(A);
    DB := NumAsDouble(B);
    if (DA <> DA) or (DB <> DB) then
      Exit(cmpUnordered);
    if DA < DB then
      Exit(cmpLess)
    else if DA > DB then
      Exit(cmpGreater)
    else
      Exit(cmpEqual);
  end;
  if (A.Kind = jkString) and (B.Kind = jkString) then
  begin
    if A.StringValue < B.StringValue then
      Exit(cmpLess)
    else if A.StringValue > B.StringValue then
      Exit(cmpGreater)
    else
      Exit(cmpEqual);
  end;
  if (A.Kind = jkArray) and (B.Kind = jkArray) then
  begin
    I := 0;
    while I < Length(A.Items) do
    begin
      if I >= Length(B.Items) then
        Exit(cmpGreater);
      if not ValuesEqual(A.Items[I], B.Items[I]) then
      begin
        Sub := CompareOrdered(A.Items[I], B.Items[I], Op);
        if Sub = cmpUnordered then
          Exit(cmpUnordered);
        Exit(Sub);
      end;
      Inc(I);
    end;
    if Length(A.Items) < Length(B.Items) then
      Exit(cmpLess);
    Exit(cmpEqual);
  end;
  raise EOperatorTypeError.Create(Format(
    '''%s'' not supported between instances of ''%s'' and ''%s''',
    [Op, OpTypeName(A), OpTypeName(B)]));
end;

function OpLt(A, B: TJsonValue): Boolean;
begin
  Result := CompareOrdered(A, B, '<') = cmpLess;
end;

function OpLe(A, B: TJsonValue): Boolean;
var
  C: TCmpRes;
begin
  C := CompareOrdered(A, B, '<=');
  Result := (C = cmpLess) or (C = cmpEqual);
end;

function OpGt(A, B: TJsonValue): Boolean;
begin
  Result := CompareOrdered(A, B, '>') = cmpGreater;
end;

function OpGe(A, B: TJsonValue): Boolean;
var
  C: TCmpRes;
begin
  C := CompareOrdered(A, B, '>=');
  Result := (C = cmpGreater) or (C = cmpEqual);
end;

function OpContains(A, B: TJsonValue): Boolean;
var
  I: Integer;
begin
  case A.Kind of
    jkArray:
      begin
        for I := 0 to High(A.Items) do
          if ValuesEqual(A.Items[I], B) then
            Exit(True);
        Result := False;
      end;
    jkObject:
      begin
        if B.Kind = jkArray then
          raise EOperatorTypeError.Create(
            'unhashable type: ''list''');
        if B.Kind = jkObject then
          raise EOperatorTypeError.Create(
            'unhashable type: ''dict''');
        if B.Kind <> jkString then
          Exit(False);
        for I := 0 to High(A.Keys) do
          if A.Keys[I] = B.StringValue then
            Exit(True);
        Result := False;
      end;
    jkString:
      begin
        if B.Kind <> jkString then
          raise EOperatorTypeError.Create(Format(
            '''in <string>'' requires string as left operand, not %s',
            [OpTypeName(B)]));
        if B.StringValue = '' then
          Result := True
        else
          Result := Pos(B.StringValue, A.StringValue) > 0;
      end;
  else
    raise EOperatorTypeError.Create(Format(
      'argument of type ''%s'' is not iterable',
      [OpTypeName(A)]));
  end;
end;

function OpIndex(const V: TJsonValue): Int64;
begin
  if IsIntLike(V) then
    Result := IntLikeVal(V)
  else
    raise EOperatorTypeError.Create(Format(
      '''%s'' object cannot be interpreted as an integer',
      [OpTypeName(V)]));
end;

function OpCountOf(Seq, V: TJsonValue): Int64;
var
  I, Len: Integer;
  Elem: TJsonValue;
begin
  Result := 0;
  case Seq.Kind of
    jkArray:
      for I := 0 to High(Seq.Items) do
        if ValuesEqual(Seq.Items[I], V) then
          Inc(Result);
    jkObject:
      for I := 0 to High(Seq.Keys) do
        if ValuesEqual(JsonString(Seq.Keys[I]), V) then
          Inc(Result);
    jkString:
      begin
        Len := CpLenOf(Seq.StringValue);
        for I := 0 to Len - 1 do
        begin
          Elem := JsonString(CpAt(Seq.StringValue, I));
          if ValuesEqual(Elem, V) then
            Inc(Result);
        end;
      end;
  else
    raise EOperatorTypeError.Create(Format(
      'argument of type ''%s'' is not iterable',
      [OpTypeName(Seq)]));
  end;
end;

function OpIndexOf(Seq, V: TJsonValue): Int64;
var
  I, Len: Integer;
  Elem: TJsonValue;
begin
  case Seq.Kind of
    jkArray:
      for I := 0 to High(Seq.Items) do
        if ValuesEqual(Seq.Items[I], V) then
          Exit(I);
    jkObject:
      for I := 0 to High(Seq.Keys) do
        if ValuesEqual(JsonString(Seq.Keys[I]), V) then
          Exit(I);
    jkString:
      begin
        Len := CpLenOf(Seq.StringValue);
        for I := 0 to Len - 1 do
        begin
          Elem := JsonString(CpAt(Seq.StringValue, I));
          if ValuesEqual(Elem, V) then
            Exit(I);
        end;
      end;
  else
    raise EOperatorTypeError.Create(Format(
      'argument of type ''%s'' is not iterable',
      [OpTypeName(Seq)]));
  end;
  raise EOperatorValueError.Create(
    'sequence.index(x): x not in sequence');
end;

function OpLengthHint(const V: TJsonValue;
  DefaultVal: Int64): Int64;
begin
  case V.Kind of
    jkArray: Result := Length(V.Items);
    jkObject: Result := Length(V.Keys);
    jkString: Result := CpLenOf(V.StringValue);
  else
    Result := DefaultVal;
  end;
end;

function StoragePtr(const V: TJsonValue): Pointer;
begin
  Result := nil;
  if V.Kind = jkArray then
  begin
    if Length(V.Items) > 0 then
      Result := @V.Items[0];
  end
  else if V.Kind = jkObject then
  begin
    if Length(V.Values) > 0 then
      Result := @V.Values[0];
  end;
end;

function OpIs(A, B: TJsonValue): Boolean;
var
  PA, PB: Pointer;
begin
  if (A.Kind = jkArray) or (A.Kind = jkObject) or
    (B.Kind = jkArray) or (B.Kind = jkObject) then
  begin
    if A.Kind <> B.Kind then
      Exit(False);
    PA := StoragePtr(A);
    PB := StoragePtr(B);
    Exit((PA <> nil) and (PA = PB));
  end;
  Result := ValuesEqual(A, B);
end;

function OpIsNot(A, B: TJsonValue): Boolean;
begin
  Result := not OpIs(A, B);
end;

{ ---- arithmetic ---- }

{$ifdef cpux86_64}
procedure MaskFPExceptions;
var
  Mxcsr: LongWord;
begin
  asm
    stmxcsr Mxcsr
    or Mxcsr, $1F80
    and Mxcsr, not $3F
    ldmxcsr Mxcsr
  end;
end;
{$endif}

function UnsupportedOp(const Op: string;
  A, B: TJsonValue): string;
begin
  Result := Format(
    'unsupported operand type(s) for %s: ''%s'' and ''%s''',
    [Op, OpTypeName(A), OpTypeName(B)]);
end;

function Abs64(V: Int64): Int64;
begin
  if V < 0 then
    Result := -(V + 1) + 1
  else
    Result := V;
end;

function Mag64(V: Int64): UInt64;
begin
  if V < 0 then
    Result := UInt64(-(V + 1)) + 1
  else
    Result := UInt64(V);
end;

function CheckedAddInt(A, B: Int64;
  out Res: Int64): Boolean;
begin
  Result := True;
  Res := A + B;
  if ((B > 0) and (A > High(Int64) - B)) or
    ((B < 0) and (A < Low(Int64) - B)) then
    Result := False;
end;

function RepeatLimitCheck(N: Int64;
  const What: string): Int64;
begin
  if N < 0 then
    Exit(0);
  if N > 100000000 then
    raise EOperatorError.Create(What + ': result too large');
  Result := N;
end;

function BinAdd(A, B: TJsonValue; const Sym: string): TJsonValue;
var
  R: Int64;
  I: Integer;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
    begin
      if CheckedAddInt(IntLikeVal(A), IntLikeVal(B), R) then
        Exit(JsonInt(R));
      Exit(JsonNumber(NumAsDouble(A) + NumAsDouble(B)));
    end;
    Exit(JsonNumber(NumAsDouble(A) + NumAsDouble(B)));
  end;
  if A.Kind = jkString then
  begin
    if B.Kind <> jkString then
      raise EOperatorTypeError.Create(Format(
        'can only concatenate str (not "%s") to str',
        [OpTypeName(B)]));
    Exit(JsonString(A.StringValue + B.StringValue));
  end;
  if A.Kind = jkArray then
  begin
    if B.Kind <> jkArray then
      raise EOperatorTypeError.Create(Format(
        'can only concatenate list (not "%s") to list',
        [OpTypeName(B)]));
    Result := JsonArray([]);
    for I := 0 to High(A.Items) do
    begin
      SetLength(Result.Items, Length(Result.Items) + 1);
      Result.Items[High(Result.Items)] := A.Items[I];
    end;
    for I := 0 to High(B.Items) do
    begin
      SetLength(Result.Items, Length(Result.Items) + 1);
      Result.Items[High(Result.Items)] := B.Items[I];
    end;
    Exit;
  end;
  raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
end;

function BinSub(A, B: TJsonValue; const Sym: string): TJsonValue;
var
  R: Int64;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
    begin
      if CheckedAddInt(IntLikeVal(A), -IntLikeVal(B), R) then
        Exit(JsonInt(R));
      Exit(JsonNumber(NumAsDouble(A) - NumAsDouble(B)));
    end;
    Exit(JsonNumber(NumAsDouble(A) - NumAsDouble(B)));
  end;
  raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
end;

function RepeatString(const S: string; N: Int64): string;
var
  I: Int64;
begin
  Result := '';
  for I := 1 to N do
    Result := Result + S;
end;

function BinMul(A, B: TJsonValue; const Sym: string): TJsonValue;
var
  N, I, K: Int64;
  R: Int64;
  Overflow: Boolean;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
    begin
      Overflow := False;
      if (IntLikeVal(A) <> 0) and
        (Mag64(IntLikeVal(B)) >
         UInt64(High(Int64)) div Mag64(IntLikeVal(A))) then
        Overflow := True;
      if not Overflow then
      begin
        R := IntLikeVal(A) * IntLikeVal(B);
        Exit(JsonInt(R));
      end;
      Exit(JsonNumber(NumAsDouble(A) * NumAsDouble(B)));
    end;
    Exit(JsonNumber(NumAsDouble(A) * NumAsDouble(B)));
  end;
  { sequence repetition }
  if (A.Kind = jkString) and IsIntLike(B) then
  begin
    N := RepeatLimitCheck(IntLikeVal(B), 'string repeat');
    Exit(JsonString(RepeatString(A.StringValue, N)));
  end;
  if IsIntLike(A) and (B.Kind = jkString) then
  begin
    N := RepeatLimitCheck(IntLikeVal(A), 'string repeat');
    Exit(JsonString(RepeatString(B.StringValue, N)));
  end;
  if (A.Kind = jkArray) and IsIntLike(B) then
  begin
    N := RepeatLimitCheck(IntLikeVal(B), 'list repeat');
    Result := JsonArray([]);
    for K := 1 to N do
      for I := 0 to High(A.Items) do
      begin
        SetLength(Result.Items, Length(Result.Items) + 1);
        Result.Items[High(Result.Items)] := A.Items[I];
      end;
    Exit;
  end;
  if IsIntLike(A) and (B.Kind = jkArray) then
  begin
    N := RepeatLimitCheck(IntLikeVal(A), 'list repeat');
    Result := JsonArray([]);
    for K := 1 to N do
      for I := 0 to High(B.Items) do
      begin
        SetLength(Result.Items, Length(Result.Items) + 1);
        Result.Items[High(Result.Items)] := B.Items[I];
      end;
    Exit;
  end;
  if (A.Kind = jkString) or (A.Kind = jkArray) then
    raise EOperatorTypeError.Create(Format(
      'can''t multiply sequence by non-int of type ''%s''',
      [OpTypeName(B)]));
  if (B.Kind = jkString) or (B.Kind = jkArray) then
    raise EOperatorTypeError.Create(Format(
      'can''t multiply sequence by non-int of type ''%s''',
      [OpTypeName(A)]));
  raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
end;

function SignBitDouble(X: Double): Boolean;
var
  Bits: UInt64;
begin
  Move(X, Bits, SizeOf(Bits));
  Result := (Bits shr 63) <> 0;
end;

function FloorDivInt64(A, B: Int64): Int64;
var
  Q, R: Int64;
begin
  Q := A div B;
  R := A mod B;
  if ((R <> 0) and ((R < 0) <> (B < 0))) then
    Dec(Q);
  Result := Q;
end;

function BinTrueDiv(A, B: TJsonValue; const Sym: string): TJsonValue;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if NumAsDouble(B) = 0.0 then
    begin
      if IsIntLike(A) and IsIntLike(B) then
        raise EOperatorZeroDivisionError.Create('division by zero');
      raise EOperatorZeroDivisionError.Create(
        'float division by zero');
    end;
    Exit(JsonNumber(NumAsDouble(A) / NumAsDouble(B)));
  end;
  raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
end;

{ C fmod: the exact remainder of X / Y with the sign of X, by long
  division on the 53-bit significands (Math.FMod computes
  X - Y * Int(X / Y), which rounds). Callers exclude Y = 0. }
function ExactFMod(X, Y: Double): Double;
var
  QX, QY, MX, MY: QWord;
  EX, EY, K: Integer;
  AX, AY: Double;
  Neg: Boolean;

  procedure Split(Q: QWord; out M: QWord; out E: Integer);
  begin
    E := Integer((Q shr 52) and $7FF);
    M := Q and QWord($000FFFFFFFFFFFFF);
    if E = 0 then
    begin
      E := 1;
      while (M and QWord($0010000000000000)) = 0 do
      begin
        M := M shl 1;
        Dec(E);
      end;
    end
    else
      M := M or QWord($0010000000000000);
    E := E - 1075;
  end;

begin
  if IsNan(X) or IsNan(Y) or IsInfinite(X) then
    Exit(NaN);
  if IsInfinite(Y) then
    Exit(X);
  AX := System.Abs(X);
  AY := System.Abs(Y);
  if AX < AY then
    Exit(X);
  Neg := SignBitDouble(X);
  Move(AX, QX, SizeOf(QX));
  Move(AY, QY, SizeOf(QY));
  Split(QX, MX, EX);
  Split(QY, MY, EY);
  while EX > EY do
  begin
    K := EX - EY;
    if K > 10 then
      K := 10;
    MX := (MX mod MY) shl K;
    Dec(EX, K);
  end;
  MX := MX mod MY;
  Result := Math.Ldexp(Double(MX), EY);
  if Neg then
    Result := -Result;
end;

function BinFloorDiv(A, B: TJsonValue; const Sym: string): TJsonValue;
var
  Q, F, VX, WX, M: Double;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
    begin
      if IntLikeVal(B) = 0 then
        raise EOperatorZeroDivisionError.Create(
          'integer division or modulo by zero');
      Exit(JsonInt(FloorDivInt64(IntLikeVal(A), IntLikeVal(B))));
    end;
    if NumAsDouble(B) = 0.0 then
      raise EOperatorZeroDivisionError.Create(
        'float floor division by zero');
    { _float_div_mod in Objects/floatobject.c (Math.Floor returns a
      32-bit Integer, which broke large quotients; ExactFMod is C's
      fmod, Math.FMod is not exact). }
    VX := NumAsDouble(A);
    WX := NumAsDouble(B);
    M := ExactFMod(VX, WX);
    Q := (VX - M) / WX;
    if M <> 0.0 then
    begin
      if (WX < 0) <> (M < 0) then
        Q := Q - 1.0;
    end;
    if Q <> 0.0 then
    begin
      F := Int(Q);
      if F > Q then
        F := F - 1.0;
      if Q - F > 0.5 then
        F := F + 1.0;
    end
    else if SignBitDouble(VX / WX) then
      F := -0.0
    else
      F := 0.0;
    Exit(JsonNumber(F));
  end;
  raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
end;

function BinMod(A, B: TJsonValue; const Sym: string): TJsonValue;
var
  Q, R: Double;
  IA, IB, IQ: Int64;
begin
  if A.Kind = jkString then
    raise EOperatorTypeError.Create(
      UnsupportedOp(Sym, A, B));
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
    begin
      IA := IntLikeVal(A);
      IB := IntLikeVal(B);
      if IB = 0 then
        raise EOperatorZeroDivisionError.Create(
          'integer modulo by zero');
      IQ := FloorDivInt64(IA, IB);
      Exit(JsonInt(IA - IQ * IB));
    end;
    if NumAsDouble(B) = 0.0 then
      raise EOperatorZeroDivisionError.Create('float modulo');
    R := ExactFMod(NumAsDouble(A), NumAsDouble(B));
    if R <> 0.0 then
    begin
      if (NumAsDouble(B) < 0) <> (R < 0) then
        R := R + NumAsDouble(B);
    end
    else
    begin
      if SignBitDouble(NumAsDouble(B)) then
        R := -0.0
      else
        R := 0.0;
    end;
    Exit(JsonNumber(R));
  end;
  raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
end;

function InfWithSign(Neg: Boolean): Double;
var
  Bits: UInt64;
begin
  if Neg then
    Bits := UInt64($FFF0000000000000)
  else
    Bits := UInt64($7FF0000000000000);
  Move(Bits, Result, SizeOf(Result));
end;

function FMul(A, B: Double): Double;
begin
  try
    Result := A * B;
  except
    on EOverflow do
      Result := InfWithSign((A < 0) <> (B < 0));
  end;
end;

function FloatPow(X, Y: Double): Double;
var
  Yi, I: Integer;
  Acc, AX: Double;
begin
  if Y = Round(Y) then
  begin
    if Y > 1000000 then
      Exit(Math.Power(X, Y));
    Yi := Round(Y);
    if Yi >= 0 then
    begin
      Acc := 1.0;
      AX := X;
      while Yi > 0 do
      begin
        if (Yi and 1) = 1 then
          Acc := FMul(Acc, AX);
        Yi := Yi shr 1;
        if Yi > 0 then
          AX := FMul(AX, AX);
      end;
      Exit(Acc);
    end
    else
    begin
      Acc := 1.0;
      AX := X;
      Yi := -Yi;
      while Yi > 0 do
      begin
        if (Yi and 1) = 1 then
          Acc := FMul(Acc, AX);
        Yi := Yi shr 1;
        if Yi > 0 then
          AX := FMul(AX, AX);
      end;
      Exit(1.0 / Acc);
    end;
  end;
  if X < 0 then
    raise EOperatorError.Create(
      'pow() complex result not representable');
  Result := Math.Power(X, Y);
end;

function BinPow(A, B: TJsonValue; const Sym: string): TJsonValue;
var
  Base, Exp: Int64;
  I: Integer;
  Acc: Int64;
  Overflow: Boolean;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
    begin
      Base := IntLikeVal(A);
      Exp := IntLikeVal(B);
      if (Base = 0) and (Exp < 0) then
        raise EOperatorZeroDivisionError.Create(
          '0.0 cannot be raised to a negative power');
      if Exp >= 0 then
      begin
        Acc := 1;
        Overflow := False;
        for I := 1 to Exp do
        begin
          if (Acc <> 0) and (Base <> 0) and
            (Mag64(Acc) > UInt64(High(Int64)) div Mag64(Base)) then
            Overflow := True;
          if Overflow then
            Break;
          Acc := Acc * Base;
        end;
        if not Overflow then
          Exit(JsonInt(Acc));
        Exit(JsonNumber(FloatPow(NumAsDouble(A), NumAsDouble(B))));
      end;
    end;
    if (NumAsDouble(A) = 0.0) and (NumAsDouble(B) < 0) then
      raise EOperatorZeroDivisionError.Create(
        '0.0 cannot be raised to a negative power');
    Exit(JsonNumber(FloatPow(NumAsDouble(A), NumAsDouble(B))));
  end;
  raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
end;

function OpAdd(A, B: TJsonValue): TJsonValue;
begin
  Result := BinAdd(A, B, '+');
end;

function OpSub(A, B: TJsonValue): TJsonValue;
begin
  Result := BinSub(A, B, '-');
end;

function OpMul(A, B: TJsonValue): TJsonValue;
begin
  Result := BinMul(A, B, '*');
end;

function OpTrueDiv(A, B: TJsonValue): TJsonValue;
begin
  Result := BinTrueDiv(A, B, '/');
end;

function OpFloorDiv(A, B: TJsonValue): TJsonValue;
begin
  Result := BinFloorDiv(A, B, '//');
end;

function OpMod(A, B: TJsonValue): TJsonValue;
begin
  Result := BinMod(A, B, '%');
end;

function OpPow(A, B: TJsonValue): TJsonValue;
begin
  Result := BinPow(A, B, '** or pow()');
end;

function OpNeg(const V: TJsonValue): TJsonValue;
begin
  if IsIntLike(V) then
  begin
    if IntLikeVal(V) = Low(Int64) then
      Exit(JsonNumber(-NumAsDouble(V)));
    Exit(JsonInt(-IntLikeVal(V)));
  end;
  if (V.Kind = jkNumber) and not V.IsInt then
    Exit(JsonNumber(-V.NumberValue));
  raise EOperatorTypeError.Create(Format(
    'bad operand type for unary -: ''%s''', [OpTypeName(V)]));
end;

function OpAbs(const V: TJsonValue): TJsonValue;
begin
  if IsIntLike(V) then
  begin
    if IntLikeVal(V) = Low(Int64) then
      Exit(JsonNumber(NumAsDouble(V)));
    Exit(JsonInt(Abs64(IntLikeVal(V))));
  end;
  if (V.Kind = jkNumber) and not V.IsInt then
    Exit(JsonNumber(Abs(V.NumberValue)));
  raise EOperatorTypeError.Create(Format(
    'bad operand type for abs(): ''%s''', [OpTypeName(V)]));
end;


{ ==== Depth pass 2026-12-17: the rest of operator ==== }

{ ---- unary ---- }

function OpNot(const V: TJsonValue): Boolean;
begin
  Result := not OpTruth(V);
end;

function OpPos(const V: TJsonValue): TJsonValue;
begin
  if IsIntLike(V) then
    Exit(JsonInt(IntLikeVal(V)));
  if (V.Kind = jkNumber) and not V.IsInt then
    Exit(JsonNumber(V.NumberValue));
  raise EOperatorTypeError.Create(Format(
    'bad operand type for unary +: ''%s''', [OpTypeName(V)]));
end;

function OpInvert(const V: TJsonValue): TJsonValue;
begin
  if IsIntLike(V) then
    Exit(JsonInt(not IntLikeVal(V)));
  raise EOperatorTypeError.Create(Format(
    'bad operand type for unary ~: ''%s''', [OpTypeName(V)]));
end;

function OpInv(const V: TJsonValue): TJsonValue;
begin
  Result := OpInvert(V);
end;

{ ---- bitwise ---- }

{ Index of string key K in dict D, or -1. }
function DictFind(const D: TJsonValue; const K: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(D.Keys) do
    if D.Keys[I] = K then
      Exit(I);
  Result := -1;
end;

procedure DictPut(var D: TJsonValue; const K: string;
  const V: TJsonValue);
var
  I: Integer;
begin
  I := DictFind(D, K);
  if I >= 0 then
    D.Values[I] := V
  else
  begin
    SetLength(D.Keys, Length(D.Keys) + 1);
    SetLength(D.Values, Length(D.Values) + 1);
    D.Keys[High(D.Keys)] := K;
    D.Values[High(D.Values)] := V;
  end;
end;

function DictCopy(const D: TJsonValue): TJsonValue;
begin
  Result := JsonObject(nil, []);
  Result.Keys := Copy(D.Keys, 0, Length(D.Keys));
  Result.Values := Copy(D.Values, 0, Length(D.Values));
end;

function BitOp(A, B: TJsonValue; Op: Char; const Sym: string): TJsonValue;
var
  X, Y: Int64;
  I: Integer;
begin
  if (A.Kind = jkBool) and (B.Kind = jkBool) then
    case Op of
      '&': Exit(JsonBool(A.BoolValue and B.BoolValue));
      '|': Exit(JsonBool(A.BoolValue or B.BoolValue));
    else
      Exit(JsonBool(A.BoolValue xor B.BoolValue));
    end;
  if IsIntLike(A) and IsIntLike(B) then
  begin
    X := IntLikeVal(A);
    Y := IntLikeVal(B);
    case Op of
      '&': Exit(JsonInt(X and Y));
      '|': Exit(JsonInt(X or Y));
    else
      Exit(JsonInt(X xor Y));
    end;
  end;
  if (Op = '|') and (A.Kind = jkObject) and (B.Kind = jkObject) then
  begin
    Result := DictCopy(A);
    for I := 0 to High(B.Keys) do
      DictPut(Result, B.Keys[I], B.Values[I]);
    Exit;
  end;
  raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
end;

function OpAnd(A, B: TJsonValue): TJsonValue;
begin
  Result := BitOp(A, B, '&', '&');
end;

function OpOr(A, B: TJsonValue): TJsonValue;
begin
  Result := BitOp(A, B, '|', '|');
end;

function OpXor(A, B: TJsonValue): TJsonValue;
begin
  Result := BitOp(A, B, '^', '^');
end;

{ x << n and x >> n. A left shift past Int64 falls back to a Double
  result, like the other int operations here (CPython: a bigint). }
function ShiftOp(A, B: TJsonValue; Left: Boolean;
  const Sym: string): TJsonValue;
var
  X, N: Int64;
begin
  if not (IsIntLike(A) and IsIntLike(B)) then
    raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
  X := IntLikeVal(A);
  N := IntLikeVal(B);
  if N < 0 then
    raise EOperatorValueError.Create('negative shift count');
  if Left then
  begin
    if X = 0 then
      Exit(JsonInt(0));
    if (N <= 63) and (X <= (High(Int64) shr N)) and
      (X >= SarInt64(Low(Int64), Byte(N))) then
      Exit(JsonInt(Int64(QWord(X) shl N)));
    Exit(JsonNumber(Math.Ldexp(Double(X), Integer(Min(N, 100000)))));
  end;
  if N >= 63 then
  begin
    if X < 0 then
      Exit(JsonInt(-1));
    Exit(JsonInt(0));
  end;
  Result := JsonInt(SarInt64(X, Byte(N)));
end;

function OpLShift(A, B: TJsonValue): TJsonValue;
begin
  Result := ShiftOp(A, B, True, '<<');
end;

function OpRShift(A, B: TJsonValue): TJsonValue;
begin
  Result := ShiftOp(A, B, False, '>>');
end;

function OpMatMul(A, B: TJsonValue): TJsonValue;
begin
  Result := JsonNull;
  raise EOperatorTypeError.Create(UnsupportedOp('@', A, B));
end;

{ ---- sequences ---- }

{ The code points of S, each as its UTF-8 substring. }
function CpSplit(const S: string): TStringArray;
var
  I, Cp, L, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    Cp := Byte(S[I]);
    if Cp < $80 then
      L := 1
    else if (Cp >= $C2) and (Cp <= $DF) then
      L := 2
    else if (Cp >= $E0) and (Cp <= $EF) then
      L := 3
    else if (Cp >= $F0) and (Cp <= $F4) then
      L := 4
    else
      L := 1;
    if I + L - 1 > Length(S) then
      L := Length(S) - I + 1;
    Result[N] := Copy(S, I, L);
    Inc(N);
    Inc(I, L);
  end;
  SetLength(Result, N);
end;

function CpJoin(const C: TStringArray; Start, Stop: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := Start to Stop - 1 do
    Result := Result + C[I];
end;

function OpConcat(A, B: TJsonValue): TJsonValue;
begin
  if (A.Kind <> jkString) and (A.Kind <> jkArray) then
    raise EOperatorTypeError.Create(Format(
      '''%s'' object can''t be concatenated', [OpTypeName(A)]));
  Result := BinAdd(A, B, '+');
end;

procedure ListDeleteAt(var L: TJsonValue; Idx: Integer);
var
  I: Integer;
begin
  for I := Idx to High(L.Items) - 1 do
    L.Items[I] := L.Items[I + 1];
  SetLength(L.Items, Length(L.Items) - 1);
end;

procedure OpDelItem(var Obj: TJsonValue; const Key: TItemKey);
var
  Idx, Start, Stop, Step, I: Int64;
  Keep: array of Boolean;
  NewItems: array of TJsonValue;
  N, K: Integer;
begin
  case Obj.Kind of
    jkArray:
      begin
        N := Length(Obj.Items);
        if Key.Kind = 0 then
        begin
          Idx := WrapIndex(Key.IntVal, N);
          if (Idx < 0) or (Idx >= N) then
            raise EOperatorIndexError.Create(
              'list assignment index out of range');
          ListDeleteAt(Obj, Integer(Idx));
        end
        else if Key.Kind = 2 then
        begin
          SliceIndices(N, Key.Slice, Start, Stop, Step);
          Keep := nil;
          SetLength(Keep, N);
          for K := 0 to N - 1 do
            Keep[K] := True;
          I := Start;
          if Step > 0 then
            while I < Stop do
            begin
              Keep[Integer(I)] := False;
              Inc(I, Step);
            end
          else
            while I > Stop do
            begin
              Keep[Integer(I)] := False;
              Inc(I, Step);
            end;
          NewItems := nil;
          for K := 0 to N - 1 do
            if Keep[K] then
            begin
              SetLength(NewItems, Length(NewItems) + 1);
              NewItems[High(NewItems)] := Obj.Items[K];
            end;
          Obj.Items := NewItems;
        end
        else
          raise EOperatorTypeError.Create(
            'list indices must be integers or slices, not str');
      end;
    jkObject:
      begin
        if Key.Kind = 1 then
        begin
          K := DictFind(Obj, Key.StrVal);
          if K < 0 then
            raise EOperatorKeyError.Create(PythonReprStr(Key.StrVal));
          for I := K to High(Obj.Keys) - 1 do
          begin
            Obj.Keys[Integer(I)] := Obj.Keys[Integer(I) + 1];
            Obj.Values[Integer(I)] := Obj.Values[Integer(I) + 1];
          end;
          SetLength(Obj.Keys, Length(Obj.Keys) - 1);
          SetLength(Obj.Values, Length(Obj.Values) - 1);
        end
        else if Key.Kind = 0 then
          raise EOperatorKeyError.Create(IntToStr(Key.IntVal))
        else
          raise EOperatorKeyError.Create(SliceRepr(Key.Slice));
      end;
  else
    { PySequence_DelItem's message for an int key on a sequence,
      PyObject_DelItem's otherwise. }
    if (Obj.Kind = jkString) and (Key.Kind = 0) then
      raise EOperatorTypeError.Create(
        '''str'' object doesn''t support item deletion')
    else
      raise EOperatorTypeError.Create(Format(
        '''%s'' object does not support item deletion', [OpTypeName(Obj)]));
  end;
end;

{ ---- in-place ---- }

{ list.extend(B): items of a list, code points of a str, keys of a
  dict; anything else is not iterable. }
procedure ListExtend(var L: TJsonValue; const B: TJsonValue);
var
  Add: array of TJsonValue;
  C: TStringArray;
  I, N: Integer;
begin
  Add := nil;
  case B.Kind of
    jkArray: Add := Copy(B.Items, 0, Length(B.Items));
    jkString:
      begin
        C := CpSplit(B.StringValue);
        SetLength(Add, Length(C));
        for I := 0 to High(C) do
          Add[I] := JsonString(C[I]);
      end;
    jkObject:
      begin
        SetLength(Add, Length(B.Keys));
        for I := 0 to High(B.Keys) do
          Add[I] := JsonString(B.Keys[I]);
      end;
  else
    raise EOperatorTypeError.Create(Format(
      '''%s'' object is not iterable', [OpTypeName(B)]));
  end;
  N := Length(L.Items);
  SetLength(L.Items, N + Length(Add));
  for I := 0 to High(Add) do
    L.Items[N + I] := Add[I];
end;

{ A dict key of the value model: a str. Unhashable keys raise as in
  CPython; other hashable keys (int, float, bool, None) cannot be
  stored distinctly here and raise EOperatorTypeError (documented). }
function DictKeyOf(const K: TJsonValue; out S: string): Boolean;
begin
  S := '';
  case K.Kind of
    jkString:
      begin
        S := K.StringValue;
        Result := True;
      end;
    jkArray, jkObject:
      raise EOperatorTypeError.Create(Format('unhashable type: ''%s''',
        [OpTypeName(K)]));
  else
    Result := False;
  end;
end;

function NeedStrKey(const K: TJsonValue): string;
begin
  if not DictKeyOf(K, Result) then
    raise EOperatorTypeError.Create(
      'dict keys other than str are not representable in this value model');
end;

{ dict.update(B) for a dict or an iterable of pairs. }
procedure DictUpdate(var D: TJsonValue; const B: TJsonValue);
var
  I, N: Integer;
  E: TJsonValue;
  C: TStringArray;
  KV, VV: TJsonValue;
begin
  case B.Kind of
    jkObject:
      begin
        for I := 0 to High(B.Keys) do
          DictPut(D, B.Keys[I], B.Values[I]);
        Exit;
      end;
    jkArray, jkString: ;
  else
    raise EOperatorTypeError.Create(Format(
      '''%s'' object is not iterable', [OpTypeName(B)]));
  end;
  if B.Kind = jkString then
    C := CpSplit(B.StringValue)
  else
    C := nil;
  if B.Kind = jkString then
    N := Length(C)
  else
    N := Length(B.Items);
  for I := 0 to N - 1 do
  begin
    if B.Kind = jkString then
      E := JsonString(C[I])
    else
      E := B.Items[I];
    case E.Kind of
      jkArray:
        begin
          if Length(E.Items) <> 2 then
            raise EOperatorValueError.Create(Format(
              'dictionary update sequence element #%d has length %d; ' +
              '2 is required', [I, Length(E.Items)]));
          KV := E.Items[0];
          VV := E.Items[1];
        end;
      jkString:
        begin
          C := CpSplit(E.StringValue);
          if Length(C) <> 2 then
            raise EOperatorValueError.Create(Format(
              'dictionary update sequence element #%d has length %d; ' +
              '2 is required', [I, Length(C)]));
          KV := JsonString(C[0]);
          VV := JsonString(C[1]);
          if B.Kind = jkString then
            C := CpSplit(B.StringValue);
        end;
      jkObject:
        begin
          if Length(E.Keys) <> 2 then
            raise EOperatorValueError.Create(Format(
              'dictionary update sequence element #%d has length %d; ' +
              '2 is required', [I, Length(E.Keys)]));
          KV := JsonString(E.Keys[0]);
          VV := JsonString(E.Keys[1]);
        end;
    else
      raise EOperatorTypeError.Create(Format(
        'cannot convert dictionary update sequence element #%d to a sequence',
        [I]));
    end;
    DictPut(D, NeedStrKey(KV), VV);
  end;
end;

function OpIAdd(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  if A.Kind = jkArray then
  begin
    ListExtend(A, B);
    Exit(A);
  end;
  Result := BinAdd(A, B, '+=');
end;

function OpISub(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  Result := BinSub(A, B, '-=');
end;

function OpIMul(var A: TJsonValue; B: TJsonValue): TJsonValue;
var
  N, K: Int64;
  Orig: array of TJsonValue;
  I, Base: Integer;
begin
  if A.Kind = jkArray then
  begin
    if not IsIntLike(B) then
      raise EOperatorTypeError.Create(Format(
        'can''t multiply sequence by non-int of type ''%s''',
        [OpTypeName(B)]));
    N := RepeatLimitCheck(IntLikeVal(B), 'list repeat');
    Orig := Copy(A.Items, 0, Length(A.Items));
    SetLength(A.Items, 0);
    for K := 1 to N do
    begin
      Base := Length(A.Items);
      SetLength(A.Items, Base + Length(Orig));
      for I := 0 to High(Orig) do
        A.Items[Base + I] := Orig[I];
    end;
    Exit(A);
  end;
  { PyNumber_InPlaceMultiply: a dict has sequence methods but no
    repeat, so the right operand is not tried. }
  if A.Kind = jkObject then
    raise EOperatorTypeError.Create(UnsupportedOp('*=', A, B));
  Result := BinMul(A, B, '*=');
end;

function OpITrueDiv(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  Result := BinTrueDiv(A, B, '/=');
end;

function OpIFloorDiv(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  Result := BinFloorDiv(A, B, '//=');
end;

function OpIMod(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  Result := BinMod(A, B, '%=');
end;

function OpIPow(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  Result := BinPow(A, B, '**=');
end;

function OpIAnd(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  Result := BitOp(A, B, '&', '&=');
end;

function OpIOr(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  if A.Kind = jkObject then
  begin
    DictUpdate(A, B);
    Exit(A);
  end;
  Result := BitOp(A, B, '|', '|=');
end;

function OpIXor(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  Result := BitOp(A, B, '^', '^=');
end;

function OpILShift(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  Result := ShiftOp(A, B, True, '<<=');
end;

function OpIRShift(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  Result := ShiftOp(A, B, False, '>>=');
end;

function OpIMatMul(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  Result := JsonNull;
  raise EOperatorTypeError.Create(UnsupportedOp('@=', A, B));
end;

function OpIConcat(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  if (A.Kind <> jkString) and (A.Kind <> jkArray) then
    raise EOperatorTypeError.Create(Format(
      '''%s'' object can''t be concatenated', [OpTypeName(A)]));
  Result := OpIAdd(A, B);
end;

{ ---- methodcaller ---- }

type
  TOpMethodEntry = record
    TypeName, Name: string;
    Fn: TOpMethod;
  end;

var
  OpMethods: array of TOpMethodEntry;

procedure RegisterOpMethod(const TypeName, Name: string; Fn: TOpMethod);
var
  I: Integer;
begin
  for I := 0 to High(OpMethods) do
    if (OpMethods[I].TypeName = TypeName) and (OpMethods[I].Name = Name) then
    begin
      OpMethods[I].Fn := Fn;
      Exit;
    end;
  SetLength(OpMethods, Length(OpMethods) + 1);
  OpMethods[High(OpMethods)].TypeName := TypeName;
  OpMethods[High(OpMethods)].Name := Name;
  OpMethods[High(OpMethods)].Fn := Fn;
end;

constructor TMethodCaller.Create(const Name: string;
  const Args: array of TJsonValue);
begin
  CreateKw(Name, Args, nil, []);
end;

constructor TMethodCaller.CreateKw(const Name: string;
  const Args: array of TJsonValue; const KwNames: TStringArray;
  const KwValues: array of TJsonValue);
var
  I: Integer;
begin
  inherited Create;
  FName := Name;
  SetLength(FArgs, Length(Args));
  for I := 0 to High(Args) do
    FArgs[I] := Args[I];
  FKwNames := Copy(KwNames, 0, Length(KwNames));
  SetLength(FKwValues, Length(KwValues));
  for I := 0 to High(KwValues) do
    FKwValues[I] := KwValues[I];
end;

function TMethodCaller.Call(var Obj: TJsonValue): TJsonValue;
var
  I: Integer;
  TN: string;
begin
  TN := OpTypeName(Obj);
  for I := 0 to High(OpMethods) do
    if (OpMethods[I].TypeName = TN) and (OpMethods[I].Name = FName) then
      Exit(OpMethods[I].Fn(Obj, FArgs, FKwNames, FKwValues));
  raise EOperatorAttributeError.Create(Format(
    '''%s'' object has no attribute ''%s''', [TN, FName]));
end;

{ ---- argument helpers for the built-in methods ---- }

procedure Arity(const Meth: string; const Args: array of TJsonValue;
  const KwNames: TStringArray; MinN, MaxN: Integer);
begin
  if Length(KwNames) > 0 then
    raise EOperatorTypeError.Create(Meth + '() takes no keyword arguments');
  if (Length(Args) < MinN) or (Length(Args) > MaxN) then
    raise EOperatorTypeError.Create(Format(
      '%s() takes from %d to %d arguments (%d given)',
      [Meth, MinN, MaxN, Length(Args)]));
end;

function AsIndex(const V: TJsonValue): Int64;
begin
  if not IsIntLike(V) then
    raise EOperatorTypeError.Create(Format(
      '''%s'' object cannot be interpreted as an integer',
      [OpTypeName(V)]));
  Result := IntLikeVal(V);
end;

{ Optional start/end of str methods: None or an int. }
procedure StrSliceArgs(const Args: array of TJsonValue; First: Integer;
  Len: Int64; out Start, Stop: Int64);
begin
  Start := 0;
  Stop := High(Int64);
  if (Length(Args) > First) and (Args[First].Kind <> jkNull) then
  begin
    if not IsIntLike(Args[First]) then
      raise EOperatorTypeError.Create('slice indices must be integers or ' +
        'None or have an __index__ method');
    Start := IntLikeVal(Args[First]);
  end;
  if (Length(Args) > First + 1) and (Args[First + 1].Kind <> jkNull) then
  begin
    if not IsIntLike(Args[First + 1]) then
      raise EOperatorTypeError.Create('slice indices must be integers or ' +
        'None or have an __index__ method');
    Stop := IntLikeVal(Args[First + 1]);
  end;
  { ADJUST_INDICES }
  if Stop > Len then
    Stop := Len
  else if Stop < 0 then
  begin
    Stop := Stop + Len;
    if Stop < 0 then
      Stop := 0;
  end;
  if Start < 0 then
  begin
    Start := Start + Len;
    if Start < 0 then
      Start := 0;
  end;
end;

function NeedStr(const V: TJsonValue; const Msg: string): string;
begin
  if V.Kind <> jkString then
    raise EOperatorTypeError.Create(Format(Msg, [OpTypeName(V)]));
  Result := V.StringValue;
end;

{ Argument Clinic's _PyArg_BadArgument names None as 'None'. }
function NeedStrClinic(const V: TJsonValue; const Msg: string): string;
begin
  if V.Kind = jkNull then
    raise EOperatorTypeError.Create(Format(Msg, ['None']));
  Result := NeedStr(V, Msg);
end;

{ ---- list methods ---- }

function LmAppend(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Arity('list.append', Args, KwNames, 1, 1);
  SetLength(Self.Items, Length(Self.Items) + 1);
  Self.Items[High(Self.Items)] := Args[0];
  Result := JsonNull;
end;

function LmExtend(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Arity('list.extend', Args, KwNames, 1, 1);
  ListExtend(Self, Args[0]);
  Result := JsonNull;
end;

function LmInsert(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  I, N: Int64;
  K: Integer;
begin
  Arity('insert', Args, KwNames, 2, 2);
  I := AsIndex(Args[0]);
  N := Length(Self.Items);
  if I < 0 then
  begin
    I := I + N;
    if I < 0 then
      I := 0;
  end;
  if I > N then
    I := N;
  SetLength(Self.Items, N + 1);
  for K := Integer(N) downto Integer(I) + 1 do
    Self.Items[K] := Self.Items[K - 1];
  Self.Items[Integer(I)] := Args[1];
  Result := JsonNull;
end;

function LmPop(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  I, N: Int64;
begin
  Arity('pop', Args, KwNames, 0, 1);
  I := -1;
  if Length(Args) = 1 then
    I := AsIndex(Args[0]);
  N := Length(Self.Items);
  if N = 0 then
    raise EOperatorIndexError.Create('pop from empty list');
  if I < 0 then
    I := I + N;
  if (I < 0) or (I >= N) then
    raise EOperatorIndexError.Create('pop index out of range');
  Result := Self.Items[Integer(I)];
  ListDeleteAt(Self, Integer(I));
end;

function LmRemove(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  I: Integer;
begin
  Arity('list.remove', Args, KwNames, 1, 1);
  for I := 0 to High(Self.Items) do
    if ValuesEqual(Self.Items[I], Args[0]) then
    begin
      ListDeleteAt(Self, I);
      Exit(JsonNull);
    end;
  raise EOperatorValueError.Create('list.remove(x): x not in list');
end;

function LmIndex(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  Start, Stop, N, I: Int64;
begin
  Arity('index', Args, KwNames, 1, 3);
  N := Length(Self.Items);
  Start := 0;
  Stop := High(Int64);
  if Length(Args) > 1 then
  begin
    if not IsIntLike(Args[1]) then
      raise EOperatorTypeError.Create(
        'slice indices must be integers or have an __index__ method');
    Start := IntLikeVal(Args[1]);
  end;
  if Length(Args) > 2 then
  begin
    if not IsIntLike(Args[2]) then
      raise EOperatorTypeError.Create(
        'slice indices must be integers or have an __index__ method');
    Stop := IntLikeVal(Args[2]);
  end;
  if Start < 0 then
  begin
    Start := Start + N;
    if Start < 0 then
      Start := 0;
  end;
  if Stop < 0 then
  begin
    Stop := Stop + N;
    if Stop < 0 then
      Stop := 0;
  end;
  I := Start;
  while (I < Stop) and (I < N) do
  begin
    if ValuesEqual(Self.Items[Integer(I)], Args[0]) then
      Exit(JsonInt(I));
    Inc(I);
  end;
  raise EOperatorValueError.Create(PythonReprOf(Args[0]) + ' is not in list');
end;

function LmCount(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  I, C: Integer;
begin
  Arity('list.count', Args, KwNames, 1, 1);
  C := 0;
  for I := 0 to High(Self.Items) do
    if ValuesEqual(Self.Items[I], Args[0]) then
      Inc(C);
  Result := JsonInt(C);
end;

function LmClear(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Arity('list.clear', Args, KwNames, 0, 0);
  Self.Items := nil;
  Result := JsonNull;
end;

function LmCopy(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Arity('list.copy', Args, KwNames, 0, 0);
  Result := JsonArray([]);
  Result.Items := Copy(Self.Items, 0, Length(Self.Items));
end;

function LmReverse(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  I, J: Integer;
  T: TJsonValue;
begin
  Arity('list.reverse', Args, KwNames, 0, 0);
  I := 0;
  J := High(Self.Items);
  while I < J do
  begin
    T := Self.Items[I];
    Self.Items[I] := Self.Items[J];
    Self.Items[J] := T;
    Inc(I);
    Dec(J);
  end;
  Result := JsonNull;
end;

{ ---- dict methods ---- }

function DmGet(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  K: string;
  I: Integer;
begin
  Arity('get', Args, KwNames, 1, 2);
  if DictKeyOf(Args[0], K) then
  begin
    I := DictFind(Self, K);
    if I >= 0 then
      Exit(Self.Values[I]);
  end;
  if Length(Args) = 2 then
    Result := Args[1]
  else
    Result := JsonNull;
end;

function DmKeys(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  I: Integer;
begin
  Arity('dict.keys', Args, KwNames, 0, 0);
  Result := JsonArray([]);
  SetLength(Result.Items, Length(Self.Keys));
  for I := 0 to High(Self.Keys) do
    Result.Items[I] := JsonString(Self.Keys[I]);
end;

function DmValues(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Arity('dict.values', Args, KwNames, 0, 0);
  Result := JsonArray([]);
  Result.Items := Copy(Self.Values, 0, Length(Self.Values));
end;

function DmItems(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  I: Integer;
begin
  Arity('dict.items', Args, KwNames, 0, 0);
  Result := JsonArray([]);
  SetLength(Result.Items, Length(Self.Keys));
  for I := 0 to High(Self.Keys) do
    Result.Items[I] := JsonArray([JsonString(Self.Keys[I]), Self.Values[I]]);
end;

procedure DictDeleteAt(var D: TJsonValue; Idx: Integer);
var
  I: Integer;
begin
  for I := Idx to High(D.Keys) - 1 do
  begin
    D.Keys[I] := D.Keys[I + 1];
    D.Values[I] := D.Values[I + 1];
  end;
  SetLength(D.Keys, Length(D.Keys) - 1);
  SetLength(D.Values, Length(D.Values) - 1);
end;

function DmPop(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  K: string;
  I: Integer;
begin
  Arity('pop', Args, KwNames, 1, 2);
  if DictKeyOf(Args[0], K) then
  begin
    I := DictFind(Self, K);
    if I >= 0 then
    begin
      Result := Self.Values[I];
      DictDeleteAt(Self, I);
      Exit;
    end;
  end;
  if Length(Args) = 2 then
    Exit(Args[1]);
  raise EOperatorKeyError.Create(PythonReprOf(Args[0]));
end;

function DmPopItem(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  I: Integer;
begin
  Arity('dict.popitem', Args, KwNames, 0, 0);
  if Length(Self.Keys) = 0 then
    raise EOperatorKeyError.Create('''popitem(): dictionary is empty''');
  I := High(Self.Keys);
  Result := JsonArray([JsonString(Self.Keys[I]), Self.Values[I]]);
  DictDeleteAt(Self, I);
end;

function DmSetDefault(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  K: string;
  I: Integer;
begin
  Arity('setdefault', Args, KwNames, 1, 2);
  K := NeedStrKey(Args[0]);
  I := DictFind(Self, K);
  if I >= 0 then
    Exit(Self.Values[I]);
  if Length(Args) = 2 then
    Result := Args[1]
  else
    Result := JsonNull;
  DictPut(Self, K, Result);
end;

function DmCopy(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Arity('dict.copy', Args, KwNames, 0, 0);
  Result := DictCopy(Self);
end;

function DmClear(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Arity('dict.clear', Args, KwNames, 0, 0);
  Self.Keys := nil;
  Self.Values := nil;
  Result := JsonNull;
end;

function DmUpdate(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  I: Integer;
begin
  if Length(Args) > 1 then
    raise EOperatorTypeError.Create(Format(
      'update expected at most 1 argument, got %d', [Length(Args)]));
  if Length(Args) = 1 then
    DictUpdate(Self, Args[0]);
  for I := 0 to High(KwNames) do
    DictPut(Self, KwNames[I], KwValues[I]);
  Result := JsonNull;
end;

{ ---- str methods (on code points) ---- }

{ str.isspace for one code point (Unicode 15.0.0; the full list). }
function IsPySpace(const C: string): Boolean;
var
  Cp: LongWord;
  I, N: Integer;
begin
  Cp := Byte(C[1]);
  N := Length(C);
  if N = 2 then
    Cp := Cp and $1F
  else if N = 3 then
    Cp := Cp and $0F
  else if N = 4 then
    Cp := Cp and $07;
  for I := 2 to N do
    Cp := (Cp shl 6) or (Byte(C[I]) and $3F);
  case Cp of
    $09..$0D, $1C..$20, $85, $A0, $1680, $2000..$200A, $2028, $2029,
    $202F, $205F, $3000:
      Result := True;
  else
    Result := False;
  end;
end;

{ First (Dir > 0) or last match of Sub in C[Start..Stop), or -1. }
function CpFind(const C, Sub: TStringArray; Start, Stop: Int64;
  Dir: Integer): Int64;
var
  I: Int64;
  J: Integer;
  Ok: Boolean;
begin
  if Stop - Start < Length(Sub) then
    Exit(-1);
  if Length(Sub) = 0 then
  begin
    if Dir > 0 then
      Exit(Start);
    Exit(Stop);
  end;
  if Dir > 0 then
    I := Start
  else
    I := Stop - Length(Sub);
  while (I >= Start) and (I + Length(Sub) <= Stop) do
  begin
    Ok := True;
    for J := 0 to High(Sub) do
      if C[Integer(I) + J] <> Sub[J] then
      begin
        Ok := False;
        Break;
      end;
    if Ok then
      Exit(I);
    Inc(I, Dir);
  end;
  Result := -1;
end;

function StrFindImpl(const Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const Meth: string; Dir: Integer;
  Raises: Boolean): TJsonValue;
var
  C, Sub: TStringArray;
  Start, Stop, R: Int64;
begin
  Arity(Meth, Args, KwNames, 1, 3);
  C := CpSplit(Self.StringValue);
  StrSliceArgs(Args, 1, Length(C), Start, Stop);
  Sub := CpSplit(NeedStr(Args[0], 'must be str, not %s'));
  R := CpFind(C, Sub, Start, Stop, Dir);
  if (R < 0) and Raises then
    raise EOperatorValueError.Create('substring not found');
  Result := JsonInt(R);
end;

function SmFind(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Result := StrFindImpl(Self, Args, KwNames, 'find', 1, False);
end;

function SmRFind(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Result := StrFindImpl(Self, Args, KwNames, 'rfind', -1, False);
end;

function SmIndex(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Result := StrFindImpl(Self, Args, KwNames, 'index', 1, True);
end;

function SmRIndex(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Result := StrFindImpl(Self, Args, KwNames, 'rindex', -1, True);
end;

function SmCount(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  C, Sub: TStringArray;
  Start, Stop, I, R: Int64;
begin
  Arity('count', Args, KwNames, 1, 3);
  C := CpSplit(Self.StringValue);
  StrSliceArgs(Args, 1, Length(C), Start, Stop);
  Sub := CpSplit(NeedStr(Args[0], 'must be str, not %s'));
  if Stop - Start < Length(Sub) then
    Exit(JsonInt(0));
  if Length(Sub) = 0 then
    Exit(JsonInt(Stop - Start + 1));
  R := 0;
  I := Start;
  while True do
  begin
    I := CpFind(C, Sub, I, Stop, 1);
    if I < 0 then
      Break;
    Inc(R);
    Inc(I, Length(Sub));
  end;
  Result := JsonInt(R);
end;

function StrTailMatch(const Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const Meth: string; AtEnd: Boolean): TJsonValue;
var
  C, Sub: TStringArray;
  Start, Stop, At: Int64;
  J: Integer;
begin
  Arity(Meth, Args, KwNames, 1, 3);
  C := CpSplit(Self.StringValue);
  StrSliceArgs(Args, 1, Length(C), Start, Stop);
  Sub := CpSplit(NeedStr(Args[0], Meth +
    ' first arg must be str or a tuple of str, not %s'));
  Stop := Stop - Length(Sub);
  if Stop < Start then
    Exit(JsonBool(False));
  if Length(Sub) = 0 then
    Exit(JsonBool(True));
  if AtEnd then
    At := Stop
  else
    At := Start;
  for J := 0 to High(Sub) do
    if C[Integer(At) + J] <> Sub[J] then
      Exit(JsonBool(False));
  Result := JsonBool(True);
end;

function SmStartsWith(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Result := StrTailMatch(Self, Args, KwNames, 'startswith', False);
end;

function SmEndsWith(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Result := StrTailMatch(Self, Args, KwNames, 'endswith', True);
end;

function SmReplace(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  C, OldC: TStringArray;
  NewS, R: string;
  Count, Done, I, P: Int64;
begin
  Arity('replace', Args, KwNames, 2, 3);
  OldC := CpSplit(NeedStrClinic(Args[0], 'replace() argument 1 must be str, not %s'));
  NewS := NeedStrClinic(Args[1], 'replace() argument 2 must be str, not %s');
  Count := -1;
  if Length(Args) = 3 then
    Count := AsIndex(Args[2]);
  if Count < 0 then
    Count := High(Int64);
  C := CpSplit(Self.StringValue);
  R := '';
  Done := 0;
  if Length(OldC) = 0 then
  begin
    for I := 0 to High(C) do
    begin
      if Done < Count then
      begin
        R := R + NewS;
        Inc(Done);
      end;
      R := R + C[Integer(I)];
    end;
    if Done < Count then
      R := R + NewS;
    Exit(JsonString(R));
  end;
  I := 0;
  while I < Length(C) do
  begin
    if Done < Count then
      P := CpFind(C, OldC, I, Length(C), 1)
    else
      P := -1;
    if P < 0 then
    begin
      R := R + CpJoin(C, Integer(I), Length(C));
      Break;
    end;
    R := R + CpJoin(C, Integer(I), Integer(P)) + NewS;
    Inc(Done);
    I := P + Length(OldC);
  end;
  Result := JsonString(R);
end;

function SmJoin(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  Parts: TStringArray;
  I: Integer;
  R: string;
begin
  Arity('join', Args, KwNames, 1, 1);
  Parts := nil;
  case Args[0].Kind of
    jkArray:
      begin
        SetLength(Parts, Length(Args[0].Items));
        for I := 0 to High(Args[0].Items) do
        begin
          if Args[0].Items[I].Kind <> jkString then
            raise EOperatorTypeError.Create(Format(
              'sequence item %d: expected str instance, %s found',
              [I, OpTypeName(Args[0].Items[I])]));
          Parts[I] := Args[0].Items[I].StringValue;
        end;
      end;
    jkString: Parts := CpSplit(Args[0].StringValue);
    jkObject: Parts := Copy(Args[0].Keys, 0, Length(Args[0].Keys));
  else
    raise EOperatorTypeError.Create('can only join an iterable');
  end;
  R := '';
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      R := R + Self.StringValue;
    R := R + Parts[I];
  end;
  Result := JsonString(R);
end;

procedure AddPart(var L: TJsonValue; const S: string);
begin
  SetLength(L.Items, Length(L.Items) + 1);
  L.Items[High(L.Items)] := JsonString(S);
end;

{ split/rsplit arguments: sep=None, maxsplit=-1 (positional or keyword). }
procedure SplitArgs(const Meth: string; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue;
  out HasSep: Boolean; out Sep: string; out MaxSplit: Int64);
var
  SepV, MaxV: TJsonValue;
  HaveSep, HaveMax: Boolean;
  I: Integer;
begin
  if Length(Args) > 2 then
    raise EOperatorTypeError.Create(Format(
      '%s() takes at most 2 arguments (%d given)', [Meth, Length(Args)]));
  SepV := JsonNull;
  MaxV := JsonInt(-1);
  HaveSep := Length(Args) > 0;
  HaveMax := Length(Args) > 1;
  if HaveSep then
    SepV := Args[0];
  if HaveMax then
    MaxV := Args[1];
  for I := 0 to High(KwNames) do
    if (KwNames[I] = 'sep') and not HaveSep then
    begin
      SepV := KwValues[I];
      HaveSep := True;
    end
    else if (KwNames[I] = 'maxsplit') and not HaveMax then
    begin
      MaxV := KwValues[I];
      HaveMax := True;
    end
    else
      raise EOperatorTypeError.Create(Format(
        '%s() got an unexpected or repeated keyword argument ''%s''',
        [Meth, KwNames[I]]));
  { Argument parsing converts maxsplit before the sep type check. }
  MaxSplit := AsIndex(MaxV);
  HasSep := SepV.Kind <> jkNull;
  Sep := '';
  if HasSep then
    Sep := NeedStr(SepV, 'must be str or None, not %s');
  if MaxSplit < 0 then
    MaxSplit := High(Int64);
  if HasSep and (Sep = '') then
    raise EOperatorValueError.Create('empty separator');
end;

function SmSplit(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  HasSep: Boolean;
  SepS: string;
  MaxSplit, I, J, N, P: Int64;
  C, SepC: TStringArray;
begin
  SplitArgs('split', Args, KwNames, KwValues, HasSep, SepS, MaxSplit);
  C := CpSplit(Self.StringValue);
  N := Length(C);
  Result := JsonArray([]);
  if not HasSep then
  begin
    I := 0;
    while MaxSplit > 0 do
    begin
      Dec(MaxSplit);
      while (I < N) and IsPySpace(C[Integer(I)]) do
        Inc(I);
      if I = N then
        Break;
      J := I;
      Inc(I);
      while (I < N) and not IsPySpace(C[Integer(I)]) do
        Inc(I);
      AddPart(Result, CpJoin(C, Integer(J), Integer(I)));
    end;
    if I < N then
    begin
      while (I < N) and IsPySpace(C[Integer(I)]) do
        Inc(I);
      if I <> N then
        AddPart(Result, CpJoin(C, Integer(I), Integer(N)));
    end;
    Exit;
  end;
  SepC := CpSplit(SepS);
  I := 0;
  while MaxSplit > 0 do
  begin
    Dec(MaxSplit);
    P := CpFind(C, SepC, I, N, 1);
    if P < 0 then
      Break;
    AddPart(Result, CpJoin(C, Integer(I), Integer(P)));
    I := P + Length(SepC);
  end;
  AddPart(Result, CpJoin(C, Integer(I), Integer(N)));
end;

procedure ReverseItems(var L: TJsonValue);
var
  I, J: Integer;
  T: TJsonValue;
begin
  I := 0;
  J := High(L.Items);
  while I < J do
  begin
    T := L.Items[I];
    L.Items[I] := L.Items[J];
    L.Items[J] := T;
    Inc(I);
    Dec(J);
  end;
end;

function SmRSplit(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  HasSep: Boolean;
  SepS: string;
  MaxSplit, I, J, N, P: Int64;
  C, SepC: TStringArray;
begin
  SplitArgs('rsplit', Args, KwNames, KwValues, HasSep, SepS, MaxSplit);
  C := CpSplit(Self.StringValue);
  N := Length(C);
  Result := JsonArray([]);
  if not HasSep then
  begin
    I := N - 1;
    while MaxSplit > 0 do
    begin
      Dec(MaxSplit);
      while (I >= 0) and IsPySpace(C[Integer(I)]) do
        Dec(I);
      if I < 0 then
        Break;
      J := I;
      Dec(I);
      while (I >= 0) and not IsPySpace(C[Integer(I)]) do
        Dec(I);
      AddPart(Result, CpJoin(C, Integer(I) + 1, Integer(J) + 1));
    end;
    if I >= 0 then
    begin
      while (I >= 0) and IsPySpace(C[Integer(I)]) do
        Dec(I);
      if I >= 0 then
        AddPart(Result, CpJoin(C, 0, Integer(I) + 1));
    end;
    ReverseItems(Result);
    Exit;
  end;
  SepC := CpSplit(SepS);
  J := N;
  while MaxSplit > 0 do
  begin
    Dec(MaxSplit);
    P := CpFind(C, SepC, 0, J, -1);
    if P < 0 then
      Break;
    AddPart(Result, CpJoin(C, Integer(P) + Length(SepC), Integer(J)));
    J := P;
  end;
  AddPart(Result, CpJoin(C, 0, Integer(J)));
  ReverseItems(Result);
end;

function StripImpl(const Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const Meth: string;
  Left, Right: Boolean): TJsonValue;
var
  C, Chars: TStringArray;
  UseWs: Boolean;
  I, J, K: Integer;

  function Strippable(const Ch: string): Boolean;
  var
    Q: Integer;
  begin
    if UseWs then
      Exit(IsPySpace(Ch));
    for Q := 0 to High(Chars) do
      if Chars[Q] = Ch then
        Exit(True);
    Result := False;
  end;

begin
  Arity(Meth, Args, KwNames, 0, 1);
  UseWs := (Length(Args) = 0) or (Args[0].Kind = jkNull);
  Chars := nil;
  if not UseWs then
  begin
    if Args[0].Kind <> jkString then
      raise EOperatorTypeError.Create(Meth + ' arg must be None or str');
    Chars := CpSplit(Args[0].StringValue);
  end;
  C := CpSplit(Self.StringValue);
  I := 0;
  J := Length(C);
  if Left then
    while (I < J) and Strippable(C[I]) do
      Inc(I);
  if Right then
    while (J > I) and Strippable(C[J - 1]) do
      Dec(J);
  K := I;
  Result := JsonString(CpJoin(C, K, J));
end;

function SmStrip(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Result := StripImpl(Self, Args, KwNames, 'strip', True, True);
end;

function SmLStrip(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Result := StripImpl(Self, Args, KwNames, 'lstrip', True, False);
end;

function SmRStrip(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Result := StripImpl(Self, Args, KwNames, 'rstrip', False, True);
end;

function PartitionImpl(const Self: TJsonValue;
  const Args: array of TJsonValue; const KwNames: TStringArray;
  const Meth: string; FromRight: Boolean): TJsonValue;
var
  C, SepC: TStringArray;
  P: Int64;
begin
  Arity(Meth, Args, KwNames, 1, 1);
  SepC := CpSplit(NeedStr(Args[0], 'must be str, not %s'));
  if Length(SepC) = 0 then
    raise EOperatorValueError.Create('empty separator');
  C := CpSplit(Self.StringValue);
  if FromRight then
    P := CpFind(C, SepC, 0, Length(C), -1)
  else
    P := CpFind(C, SepC, 0, Length(C), 1);
  if P < 0 then
  begin
    if FromRight then
      Exit(JsonArray([JsonString(''), JsonString(''),
        JsonString(Self.StringValue)]));
    Exit(JsonArray([JsonString(Self.StringValue), JsonString(''),
      JsonString('')]));
  end;
  Result := JsonArray([JsonString(CpJoin(C, 0, Integer(P))),
    JsonString(Args[0].StringValue),
    JsonString(CpJoin(C, Integer(P) + Length(SepC), Length(C)))]);
end;

function SmPartition(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Result := PartitionImpl(Self, Args, KwNames, 'partition', False);
end;

function SmRPartition(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
begin
  Result := PartitionImpl(Self, Args, KwNames, 'rpartition', True);
end;

function SmRemovePrefix(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  P: string;
begin
  Arity('removeprefix', Args, KwNames, 1, 1);
  P := NeedStrClinic(Args[0], 'removeprefix() argument must be str, not %s');
  if (P <> '') and (Copy(Self.StringValue, 1, Length(P)) = P) then
    Result := JsonString(Copy(Self.StringValue, Length(P) + 1, MaxInt))
  else
    Result := JsonString(Self.StringValue);
end;

function SmRemoveSuffix(var Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const KwValues: array of TJsonValue): TJsonValue;
var
  P: string;
  N: Integer;
begin
  Arity('removesuffix', Args, KwNames, 1, 1);
  P := NeedStrClinic(Args[0], 'removesuffix() argument must be str, not %s');
  N := Length(Self.StringValue);
  if (P <> '') and (Length(P) <= N) and
    (Copy(Self.StringValue, N - Length(P) + 1, Length(P)) = P) then
    Result := JsonString(Copy(Self.StringValue, 1, N - Length(P)))
  else
    Result := JsonString(Self.StringValue);
end;

procedure RegisterBuiltinMethods;
begin
  RegisterOpMethod('list', 'append', @LmAppend);
  RegisterOpMethod('list', 'extend', @LmExtend);
  RegisterOpMethod('list', 'insert', @LmInsert);
  RegisterOpMethod('list', 'pop', @LmPop);
  RegisterOpMethod('list', 'remove', @LmRemove);
  RegisterOpMethod('list', 'index', @LmIndex);
  RegisterOpMethod('list', 'count', @LmCount);
  RegisterOpMethod('list', 'clear', @LmClear);
  RegisterOpMethod('list', 'copy', @LmCopy);
  RegisterOpMethod('list', 'reverse', @LmReverse);
  RegisterOpMethod('dict', 'get', @DmGet);
  RegisterOpMethod('dict', 'keys', @DmKeys);
  RegisterOpMethod('dict', 'values', @DmValues);
  RegisterOpMethod('dict', 'items', @DmItems);
  RegisterOpMethod('dict', 'pop', @DmPop);
  RegisterOpMethod('dict', 'popitem', @DmPopItem);
  RegisterOpMethod('dict', 'setdefault', @DmSetDefault);
  RegisterOpMethod('dict', 'copy', @DmCopy);
  RegisterOpMethod('dict', 'clear', @DmClear);
  RegisterOpMethod('dict', 'update', @DmUpdate);
  RegisterOpMethod('str', 'find', @SmFind);
  RegisterOpMethod('str', 'rfind', @SmRFind);
  RegisterOpMethod('str', 'index', @SmIndex);
  RegisterOpMethod('str', 'rindex', @SmRIndex);
  RegisterOpMethod('str', 'count', @SmCount);
  RegisterOpMethod('str', 'startswith', @SmStartsWith);
  RegisterOpMethod('str', 'endswith', @SmEndsWith);
  RegisterOpMethod('str', 'replace', @SmReplace);
  RegisterOpMethod('str', 'join', @SmJoin);
  RegisterOpMethod('str', 'split', @SmSplit);
  RegisterOpMethod('str', 'rsplit', @SmRSplit);
  RegisterOpMethod('str', 'strip', @SmStrip);
  RegisterOpMethod('str', 'lstrip', @SmLStrip);
  RegisterOpMethod('str', 'rstrip', @SmRStrip);
  RegisterOpMethod('str', 'partition', @SmPartition);
  RegisterOpMethod('str', 'rpartition', @SmRPartition);
  RegisterOpMethod('str', 'removeprefix', @SmRemovePrefix);
  RegisterOpMethod('str', 'removesuffix', @SmRemoveSuffix);
end;

{ ---- getters ---- }

constructor TItemGetter.CreateOne(const Key: TItemKey);
begin
  inherited Create;
  SetLength(FKeys, 1);
  FKeys[0] := Key;
  FMultiple := False;
end;

constructor TItemGetter.CreateMany(const Keys: array of TItemKey);
var
  I: Integer;
begin
  inherited Create;
  SetLength(FKeys, Length(Keys));
  for I := 0 to High(Keys) do
    FKeys[I] := Keys[I];
  FMultiple := True;
end;

function TItemGetter.GetOne(const Item: TJsonValue;
  const Key: TItemKey): TJsonValue;
begin
  Result := OpGetItem(Item, Key);
end;

function TItemGetter.Get(const Item: TJsonValue): TJsonValue;
var
  I: Integer;
begin
  if not FMultiple then
    Exit(GetOne(Item, FKeys[0]));
  Result := JsonArray([]);
  for I := 0 to High(FKeys) do
  begin
    SetLength(Result.Items, Length(Result.Items) + 1);
    Result.Items[High(Result.Items)] := GetOne(Item, FKeys[I]);
  end;
end;

constructor TAttrGetter.CreateOne(const Name: string);
begin
  inherited Create;
  SetLength(FNames, 1);
  FNames[0] := Name;
  FMultiple := False;
end;

constructor TAttrGetter.CreateMany(const Names: TStringArray);
var
  I: Integer;
begin
  inherited Create;
  SetLength(FNames, Length(Names));
  for I := 0 to High(Names) do
    FNames[I] := Names[I];
  FMultiple := True;
end;

function GetAttrValue(const Obj: TJsonValue;
  const Name: string): TJsonValue;
begin
  case Obj.Kind of
    jkNumber:
      if Obj.IsInt then
      begin
        if Name = 'real' then
          Exit(JsonInt(Obj.IntValue));
        if Name = 'imag' then
          Exit(JsonInt(0));
        if Name = 'numerator' then
          Exit(JsonInt(Obj.IntValue));
        if Name = 'denominator' then
          Exit(JsonInt(1));
      end
      else
      begin
        if Name = 'real' then
          Exit(JsonNumber(Obj.NumberValue));
        if Name = 'imag' then
          Exit(JsonNumber(0.0));
      end;
    jkBool:
      begin
        if Name = 'real' then
          Exit(JsonInt(Ord(Obj.BoolValue)));
        if Name = 'imag' then
          Exit(JsonInt(0));
        if Name = 'numerator' then
          Exit(JsonInt(Ord(Obj.BoolValue)));
        if Name = 'denominator' then
          Exit(JsonInt(1));
      end;
  end;
  raise EOperatorAttributeError.Create(Format(
    '''%s'' object has no attribute ''%s''',
    [OpTypeName(Obj), Name]));
end;

function TAttrGetter.Get(const Item: TJsonValue): TJsonValue;
var
  K, I, P: Integer;
  Parts: TStringArray;
  Cur: TJsonValue;
  Start: Integer;
begin
  if not FMultiple then
  begin
    Cur := Item;
    Start := 1;
    Parts := nil;
    for P := 1 to Length(FNames[0]) do
      if FNames[0][P] = '.' then
      begin
        SetLength(Parts, Length(Parts) + 1);
        Parts[High(Parts)] := Copy(FNames[0], Start, P - Start);
        Start := P + 1;
      end;
    SetLength(Parts, Length(Parts) + 1);
    Parts[High(Parts)] := Copy(FNames[0], Start,
      Length(FNames[0]) - Start + 1);
    for K := 0 to High(Parts) do
      Cur := GetAttrValue(Cur, Parts[K]);
    Exit(Cur);
  end;
  Result := JsonArray([]);
  for K := 0 to High(FNames) do
  begin
    Cur := Item;
    Start := 1;
    Parts := nil;
    for P := 1 to Length(FNames[K]) do
      if FNames[K][P] = '.' then
      begin
        SetLength(Parts, Length(Parts) + 1);
        Parts[High(Parts)] := Copy(FNames[K], Start, P - Start);
        Start := P + 1;
      end;
    SetLength(Parts, Length(Parts) + 1);
    Parts[High(Parts)] := Copy(FNames[K], Start,
      Length(FNames[K]) - Start + 1);
    for I := 0 to High(Parts) do
      Cur := GetAttrValue(Cur, Parts[I]);
    SetLength(Result.Items, Length(Result.Items) + 1);
    Result.Items[High(Result.Items)] := Cur;
  end;
end;




initialization
  RegisterBuiltinMethods;
{$ifdef cpux86_64}
  MaskFPExceptions;
{$else}
  SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide,
    exOverflow, exUnderflow, exPrecision]);
{$endif}

end.
