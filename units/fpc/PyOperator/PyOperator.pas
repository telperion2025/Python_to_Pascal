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
    as CPython mutates the object) are ported.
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
  - A str on the left of % is formatted by StringX. A PyTuple
    of that unit brings several values; any other value,
    a list too, is one.
  - Float floordiv/mod follow _float_div_mod with an exact
    fmod (2026-12-17 fix: Math.Floor returned a 32-bit
    Integer and Math.FMod rounds). Float powers use MathX.Pow.
  - Whole numbers have any size: one that does not fit in 64
    bits is a TJsonValue with its digits in IntText (2026-12-27;
    such a result was a Double before). Division of two ints is
    rounded once. A power or shift with a result of more than
    100 million bytes raises EOperatorError.
  - A power with a complex result raises EOperatorError.
  - Sequence repetition counts above 100000000 raise
    EOperatorError instead of attempting the allocation.
  - is_ for scalars is value equality (CPython identity
    for immutables is implementation-defined); empty
    containers cannot be identity-keyed and compare
    non-identical.
  - The unit initialization masks FP exceptions so inf/nan
    arithmetic follows IEEE/Python semantics instead of
    raising FPC EInvalidOp/EOverflow (Math.SetExceptionMask).
    A side effect is
    process-wide once this unit is initialized.
  - countOf/indexOf on strings and dicts follow
    PySequence_Count/Index (element/key-wise equality),
    as in CPython's operator module. }

{$mode objfpc}{$H+}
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
  EOperatorOverflowError = class(EOperatorError);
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
{ operator.index for a number of any size; OpIndex raises
  EOperatorOverflowError for one that does not fit in 64 bits }
function OpIndexNumber(const V: TJsonValue): TJsonValue;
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

type
  { something that can be called with values }
  TOpCallable = function(const Args: array of TJsonValue;
    const KwNames: TStringArray;
    const KwValues: array of TJsonValue): TJsonValue;

{ operator.call: Fn(*Args, **kwargs) }
function OpCall(Fn: TOpCallable;
  const Args: array of TJsonValue): TJsonValue;
function OpCallKw(Fn: TOpCallable; const Args: array of TJsonValue;
  const KwNames: TStringArray;
  const KwValues: array of TJsonValue): TJsonValue;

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
  Math, BigNum, MathX, StringX;

const
  { a whole number of more bits than this is refused (100 million bytes) }
  cMaxBits = 800000000;

{ the name Python gives the type of a value, for messages }
function OpTypeName(const V: TJsonValue): string;
begin
  case V.Kind of
    jkNull: Result := 'NoneType';
    jkBool: Result := 'bool';
    jkNumber:
      if V.IsInt or (V.IntText <> '') then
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

{ Python counts a bool as an int everywhere below }
function IsIntLike(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkBool) or
    ((V.Kind = jkNumber) and (V.IsInt or (V.IntText <> '')));
end;

{ a float: a number that is no int }
function IsFloat(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkNumber) and not V.IsInt and (V.IntText = '');
end;

{ an int that does not fit in 64 bits }
function IsLarge(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkNumber) and not V.IsInt and (V.IntText <> '');
end;

{ True is 1 and False is 0; a large number cannot be a length or a place }
function IntLikeVal(const V: TJsonValue): Int64;
begin
  if IsLarge(V) then
    raise EOperatorOverflowError.Create(
      'Python int too large to convert to C ssize_t');
  if V.Kind = jkBool then
    Result := Ord(V.BoolValue)
  else
    Result := V.IntValue;
end;

{ an int or a bool of any size }
function IntBig(const V: TJsonValue): TBigNum;
begin
  if IsLarge(V) then
    Result := BigNum.BigFromString(V.IntText)
  else
    Result := BigNum.BigFromInt64(IntLikeVal(V));
end;

{ and back again }
function FromBig(const B: TBigNum): TJsonValue;
begin
  Result := Json.JsonBigInt(BigNum.BigToString(B));
end;

{ an int as the end of a part, where a large one means the last place }
function IntClamped(const V: TJsonValue): Int64;
begin
  if not IsLarge(V) then
    Result := IntLikeVal(V)
  else if V.IntText[1] = '-' then
    Result := -High(Int64)
  else
    Result := High(Int64);
end;

{ an int, a bool or a float }
function IsNumeric(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkNumber) or (V.Kind = jkBool);
end;

{ any of the three as a Double }
function NumAsDouble(const V: TJsonValue): Double;
begin
  if V.Kind = jkBool then
    Result := Ord(V.BoolValue)
  else if V.IsInt then
    Result := Double(V.IntValue)
  else
  begin
    Result := V.NumberValue;
    if (V.IntText <> '') and Math.IsInfinite(Result) then
      raise EOperatorOverflowError.Create(
        'int too large to convert to float');
  end;
end;

{ slice(None, None, None) }
function SliceAll: TSliceRec;
begin
  Result.HasStart := False;
  Result.HasStop := False;
  Result.HasStep := False;
  Result.Start := 0;
  Result.Stop := 0;
  Result.Step := 1;
end;

{ slice(Start, Stop) }
function SliceRange(Start, Stop: Int64): TSliceRec;
begin
  Result := SliceAll;
  Result.HasStart := True;
  Result.Start := Start;
  Result.HasStop := True;
  Result.Stop := Stop;
end;

{ the flags say which of the three numbers are given }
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

{ the three kinds of key: 0 is an int, 1 a str, 2 a slice }
function IntKeyOf(N: Int64): TItemKey;
begin
  Result.Kind := 0;
  Result.IntVal := N;
  Result.StrVal := '';
  Result.Slice := SliceAll;
end;

function StrKeyOf(const S: string): TItemKey;
{ the fields that a kind does not use are cleared }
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

{ the repr of a slice, for the message of a KeyError }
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
  { the smallest and largest start and stop for this direction }
  if Step > 0 then
  begin
    Lower := 0;
    Upper := Len;
  end
  else
  begin
    { going back, -1 means one place before the first item }
    Lower := -1;
    Upper := Len - 1;
  end;
  if Sl.HasStart then
  begin
    Start := Sl.Start;
    { a negative index counts from the end }
    if Start < 0 then
      Start := Start + Len;
    { then it is moved into the range }
    if Start < Lower then
      Start := Lower
    else if Start > Upper then
      Start := Upper;
  end
  { without a start: the end where this direction begins }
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
  { without a stop: the end where this direction finishes }
  else if Step > 0 then
    Stop := Upper
  else
    Stop := Lower;
end;

{ the number of code points in UTF-8 text }
function CpLenOf(const S: string): Integer;
var
  I, Cp, L: Integer;
begin
  Result := 0;
  I := 1;
  while I <= Length(S) do
  begin
    { the first byte tells how many bytes the character has }
    Cp := Byte(S[I]);
    if Cp < $80 then
      L := 1
    else if (Cp >= $C2) and (Cp <= $DF) then
      L := 2
    else if (Cp >= $E0) and (Cp <= $EF) then
      L := 3
    else if (Cp >= $F0) and (Cp <= $F4) then
      L := 4
    { not valid UTF-8: count the byte alone }
    else
      L := 1;
    { text cut off in the middle of a character }
    if I + L - 1 > Length(S) then
      L := Length(S) - I + 1;
    Inc(I, L);
    Inc(Result);
  end;
end;

{ code point number Idx, from 0; '' when it is past the end }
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
    { K is the number of the character that starts here }
    if K = Idx then
      Exit(Copy(S, I, L));
    Inc(I, L);
    Inc(K);
  end;
end;

{ S[start:stop:step], by code points }
function SliceString(const S: string; const Sl: TSliceRec): string;
var
  Len, Start, Stop, Step, I: Int64;
begin
  Len := CpLenOf(S);
  SliceIndices(Len, Sl, Start, Stop, Step);
  Result := '';
  { collect the characters forwards or backwards }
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

{ a negative index counts from the end; the caller checks the range }
function WrapIndex(N, Len: Int64): Int64;
begin
  Result := N;
  if Result < 0 then
    Inc(Result, Len);
end;

{ Obj[Key] for a list, a dict or a str }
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
          { a single item }
          Idx := WrapIndex(Key.IntVal, Len);
          if (Idx < 0) or (Idx >= Len) then
            raise EOperatorIndexError.Create(
              'list index out of range');
          Exit(Obj.Items[Integer(Idx)]);
        end
        else if Key.Kind = 2 then
        begin
          { a slice gives a new list }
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
          { the last match counts, though a key is there only once }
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
        { dict keys are str here, so an int or a slice is never found }
        else if Key.Kind = 0 then
          raise EOperatorKeyError.Create(IntToStr(Key.IntVal))
        else
          raise EOperatorKeyError.Create(SliceRepr(Key.Slice));
      end;
    jkString:
      begin
        { a str works on code points, not bytes }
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
  { None, a bool or a number }
  else
    raise EOperatorTypeError.Create(Format(
      '''%s'' object is not subscriptable',
      [OpTypeName(Obj)]));
  end;
end;

{ Obj[Key] = Val; Obj itself is changed }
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
        { a single item }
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
          { a slice only takes a list here }
          if Val.Kind <> jkArray then
            raise EOperatorTypeError.Create(
              'must assign iterable to extended slice');
          SliceIndices(Len, Key.Slice, Start, Stop, Step);
          if Step = 1 then
          begin
            { nothing is replaced when the end lies before the start }
            if Stop < Start then
              Stop := Start;
            { basic slice: replace [Start,Stop) with Val items }
            { the items before the slice, the new ones, the items after it }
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
            { a slice with a step cannot change the length: count its places }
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
            { then put the values into them, one by one }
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
        { an int key is kept as its text }
        KStr := Key.StrVal;
        if Key.Kind = 0 then
          KStr := IntToStr(Key.IntVal);
        Found := False;
        for I := 0 to High(Obj.Keys) do
          if Obj.Keys[I] = KStr then
          begin
            { a known key keeps its place }
            Obj.Values[I] := Val;
            Found := True;
          end;
        { a new key goes to the end }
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

{ bool(V): empty things, zero and None are false }
function OpTruth(const V: TJsonValue): Boolean;
begin
  case V.Kind of
    jkNull: Result := False;
    jkBool: Result := V.BoolValue;
    jkNumber:
      if V.IsInt then
        Result := V.IntValue <> 0
      else
        { a large int is never zero }
        Result := V.NumberValue <> 0.0;
    jkString: Result := Length(V.StringValue) > 0;
    jkArray: Result := Length(V.Items) > 0;
    jkObject: Result := Length(V.Keys) > 0;
  else
    Result := False;
  end;
end;

{ compare a whole number with a float, without rounding the whole number: -1,
  0 or 1; D is not NaN }
function CompareIntFloat(I: Int64; D: Double): Integer;
var
  T: Int64;
begin
  if D >= 9223372036854775808.0 then
    Exit(-1);
  if D < -9223372036854775808.0 then
    Exit(1);
  T := Trunc(D);
  if I < T then
    Result := -1
  else if I > T then
    Result := 1
  { the whole parts are equal, so the fraction decides }
  else if Frac(D) > 0 then
    Result := -1
  else if Frac(D) < 0 then
    Result := 1
  else
    Result := 0;
end;

{ the same for an int or bool V of any size }
function CompareToFloat(const V: TJsonValue; D: Double): Integer;
begin
  if not IsLarge(V) then
    Exit(CompareIntFloat(IntLikeVal(V), D));
  { a float below 2 to the power of 63 is nearer to zero than V is; a larger
    one has no fraction }
  if Math.IsInfinite(D) then
  begin
    if D > 0 then
      Result := -1
    else
      Result := 1;
  end
  else if Abs(D) < 9223372036854775808.0 then
    Result := BigNum.BigSign(IntBig(V))
  else
    Result := BigNum.BigCompare(IntBig(V), BigNum.BigFromDoubleExact(D));
end;

{ compare two ints or bools of any size: -1, 0 or 1 }
function CompareInts(const A, B: TJsonValue): Integer;
begin
  if IsLarge(A) or IsLarge(B) then
    Result := BigNum.BigCompare(IntBig(A), IntBig(B))
  else
    Result := Math.CompareValue(IntLikeVal(A), IntLikeVal(B));
end;

{ Python's ==: numbers by value, lists and dicts by their content }
function ValuesEqual(A, B: TJsonValue): Boolean;
var
  I, J: Integer;
  Found: Boolean;
begin
  { 1 == 1.0 == True }
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
      Exit(CompareInts(A, B) = 0);
    { NaN is equal to nothing }
    if (IsFloat(A) and MathX.IsNan(A.NumberValue)) or
      (IsFloat(B) and MathX.IsNan(B.NumberValue)) then
      Exit(False);
    if IsIntLike(A) then
      Exit(CompareToFloat(A, B.NumberValue) = 0);
    if IsIntLike(B) then
      Exit(CompareToFloat(B, A.NumberValue) = 0);
    Exit(NumAsDouble(A) = NumAsDouble(B));
  end;
  { values of two different types are never equal }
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
        { the order of the keys does not matter }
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
  { cmpUnordered is for NaN, where every comparison is false }
  TCmpRes = (cmpLess, cmpEqual, cmpGreater, cmpUnordered);

{ which of two values comes first; Op is only for the message }
function CompareOrdered(A, B: TJsonValue;
  const Op: string): TCmpRes;
var
  I, C: Integer;
  Sub: TCmpRes;
  DA, DB: Double;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    { ints are compared exactly }
    if IsIntLike(A) and IsIntLike(B) then
    begin
      C := CompareInts(A, B);
      if C < 0 then
        Exit(cmpLess)
      else if C > 0 then
        Exit(cmpGreater)
      else
        Exit(cmpEqual);
    end;
    { only the floats are used, so a large int needs no conversion }
    DA := 0.0;
    DB := 0.0;
    if IsFloat(A) then
      DA := A.NumberValue;
    if IsFloat(B) then
      DB := B.NumberValue;
    { only NaN is not equal to itself }
    if (DA <> DA) or (DB <> DB) then
      Exit(cmpUnordered);
    { a whole number and a float are compared exactly too }
    C := 0;
    if IsIntLike(A) then
      C := CompareToFloat(A, DB)
    else if IsIntLike(B) then
      C := -CompareToFloat(B, DA)
    else if DA < DB then
      C := -1
    else if DA > DB then
      C := 1;
    if C < 0 then
      Exit(cmpLess)
    else if C > 0 then
      Exit(cmpGreater)
    else
      Exit(cmpEqual);
  end;
  { byte order of UTF-8 is the order of the code points }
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
    { the first pair that differs decides }
    I := 0;
    while I < Length(A.Items) do
    begin
      { B is the start of A, so A is longer and greater }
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
    { A is the start of B }
    if Length(A.Items) < Length(B.Items) then
      Exit(cmpLess);
    Exit(cmpEqual);
  end;
  { dicts, None and mixed types have no order }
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

{ B in A; note the order of the arguments, as in operator.contains }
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
      { a dict looks at its keys, but only for a value that can be one }
      begin
        if B.Kind = jkArray then
          raise EOperatorTypeError.Create(
            'unhashable type: ''list''');
        if B.Kind = jkObject then
          raise EOperatorTypeError.Create(
            'unhashable type: ''dict''');
        { no key of another type can be in it }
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
        { the empty text is in every text }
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

{ operator.index: only ints and bools }
function OpIndex(const V: TJsonValue): Int64;
begin
  if IsIntLike(V) then
    Result := IntLikeVal(V)
  else
    raise EOperatorTypeError.Create(Format(
      '''%s'' object cannot be interpreted as an integer',
      [OpTypeName(V)]));
end;

{ the same for a number of any size }
function OpIndexNumber(const V: TJsonValue): TJsonValue;
begin
  if IsLarge(V) then
    Result := V
  else
    Result := Json.JsonInt(PyOperator.OpIndex(V));
end;

{ how many items are equal to V }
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
    { a dict is walked by its keys, a str by its characters }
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

{ the place of the first item equal to V }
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

{ the length, or the default for what has none }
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

{ where the items are in memory, nil when there are none }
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

{ the operator "is": two lists are the same one when they share memory }
function OpIs(A, B: TJsonValue): Boolean;
var
  PA, PB: Pointer;
begin
  if (A.Kind = jkArray) or (A.Kind = jkObject) or
    (B.Kind = jkArray) or (B.Kind = jkObject) then
  begin
    { different types are never the same object }
    if A.Kind <> B.Kind then
      Exit(False);
    PA := StoragePtr(A);
    PB := StoragePtr(B);
    { two empty lists have no address, so they count as different }
    Exit((PA <> nil) and (PA = PB));
  end;
  { plain values have no identity here: compare them }
  Result := ValuesEqual(A, B);
end;

function OpIsNot(A, B: TJsonValue): Boolean;
begin
  Result := not OpIs(A, B);
end;

{ ---- arithmetic ---- }

{ the message for two types that do not fit the operator }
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
    { this order avoids negating Low(Int64) directly }
    Result := -(V + 1) + 1
  else
    Result := V;
end;

{ the size without the sign; unsigned, so that Low(Int64) fits }
function Mag64(V: Int64): UInt64;
begin
  if V < 0 then
    Result := UInt64(-(V + 1)) + 1
  else
    Result := UInt64(V);
end;

{ A + B in Res, False when it does not fit in 64 bits }
function CheckedAddInt(A, B: Int64;
  out Res: Int64): Boolean;
begin
  Res := 0;
  { the limits are tested by subtracting, which cannot overflow }
  Result := not (((B > 0) and (A > High(Int64) - B)) or
    ((B < 0) and (A < Low(Int64) - B)));
  if Result then
    Res := A + B;
end;

{ A - B in the same way; adding -B would fail for the smallest number }
function CheckedSubInt(A, B: Int64;
  out Res: Int64): Boolean;
begin
  Res := 0;
  Result := not (((B < 0) and (A > High(Int64) + B)) or
    ((B > 0) and (A < Low(Int64) + B)));
  if Result then
    Res := A - B;
end;

{ would A * B fit in 64 bits? }
function ProductFits(A, B: Int64): Boolean;
var
  Limit: UInt64;
begin
  if (A = 0) or (B = 0) then
    Exit(True);
  Limit := UInt64(High(Int64));
  { there is one more negative number than positive ones }
  if (A < 0) <> (B < 0) then
    Inc(Limit);
  Result := Mag64(A) <= Limit div Mag64(B);
end;

{ a negative count means none; a huge one is refused }
function RepeatLimitCheck(N: Int64;
  const What: string): Int64;
begin
  if N < 0 then
    Exit(0);
  if N > 100000000 then
    raise EOperatorError.Create(What + ': result too large');
  Result := N;
end;

{ the count in a repetition, which must fit in 64 bits }
function RepeatCount(const V: TJsonValue; const What: string): Int64;
begin
  if IsLarge(V) then
    raise EOperatorOverflowError.Create(
      'cannot fit ''int'' into an index-sized integer');
  Result := RepeatLimitCheck(IntLikeVal(V), What);
end;

{ A + B: numbers, two texts or two lists }
function BinAdd(A, B: TJsonValue; const Sym: string): TJsonValue;
var
  R: Int64;
  I: Integer;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
    begin
      if not (IsLarge(A) or IsLarge(B)) and
        CheckedAddInt(IntLikeVal(A), IntLikeVal(B), R) then
        Exit(JsonInt(R));
      { more than 64 bits }
      Exit(FromBig(BigNum.BigAdd(IntBig(A), IntBig(B))));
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
  { a new list with the items of both }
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

{ A - B, for numbers only }
function BinSub(A, B: TJsonValue; const Sym: string): TJsonValue;
var
  R: Int64;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
    begin
      if not (IsLarge(A) or IsLarge(B)) and
        CheckedSubInt(IntLikeVal(A), IntLikeVal(B), R) then
        Exit(JsonInt(R));
      Exit(FromBig(BigNum.BigSub(IntBig(A), IntBig(B))));
    end;
    Exit(JsonNumber(NumAsDouble(A) - NumAsDouble(B)));
  end;
  raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
end;

{ S * N }
function RepeatString(const S: string; N: Int64): string;
var
  I: Int64;
begin
  Result := '';
  for I := 1 to N do
    Result := Result + S;
end;

{ A * B: numbers, or a text or list with a count }
function BinMul(A, B: TJsonValue; const Sym: string): TJsonValue;
var
  N, I, K: Int64;
  R: Int64;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
    begin
      { test before multiplying whether the product would fit }
      if not (IsLarge(A) or IsLarge(B)) and
        ProductFits(IntLikeVal(A), IntLikeVal(B)) then
      begin
        R := IntLikeVal(A) * IntLikeVal(B);
        Exit(JsonInt(R));
      end;
      Exit(FromBig(BigNum.BigMul(IntBig(A), IntBig(B))));
    end;
    Exit(JsonNumber(NumAsDouble(A) * NumAsDouble(B)));
  end;
  { sequence repetition }
  { text * n and n * text }
  if (A.Kind = jkString) and IsIntLike(B) then
  begin
    N := RepeatCount(B, 'string repeat');
    Exit(JsonString(RepeatString(A.StringValue, N)));
  end;
  if IsIntLike(A) and (B.Kind = jkString) then
  begin
    N := RepeatCount(A, 'string repeat');
    Exit(JsonString(RepeatString(B.StringValue, N)));
  end;
  { list * n and n * list, always a new list }
  if (A.Kind = jkArray) and IsIntLike(B) then
  begin
    N := RepeatCount(B, 'list repeat');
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
    N := RepeatCount(A, 'list repeat');
    Result := JsonArray([]);
    for K := 1 to N do
      for I := 0 to High(B.Items) do
      begin
        SetLength(Result.Items, Length(Result.Items) + 1);
        Result.Items[High(Result.Items)] := B.Items[I];
      end;
    Exit;
  end;
  { a sequence times something that is no int }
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

{ also tells -0.0 from 0.0 }
function SignBitDouble(X: Double): Boolean;
var
  Bits: UInt64;
begin
  Move(X, Bits, SizeOf(Bits));
  Result := (Bits shr 63) <> 0;
end;

{ div rounds towards zero, Python's // rounds down }
function FloorDivInt64(A, B: Int64): Int64;
var
  Q, R: Int64;
begin
  Q := A div B;
  R := A mod B;
  { so take one off when there is a rest and the signs differ }
  if ((R <> 0) and ((R < 0) <> (B < 0))) then
    Dec(Q);
  Result := Q;
end;

{ A / B for two ints, rounded once; B is not zero (long_true_divide in
  Objects/longobject.c) }
function DivideInts(const A, B: TJsonValue): Double;
var
  X, Y, Q, R: TBigNum;
  Shift: Integer;
  Neg: Boolean;
begin
  X := IntBig(A);
  Y := IntBig(B);
  { both are exact as floats: the processor rounds once }
  if (BigNum.BigBitLength(X) <= 53) and (BigNum.BigBitLength(Y) <= 53) then
    Exit(BigNum.BigToDouble(X) / BigNum.BigToDouble(Y));
  if BigNum.BigIsZero(X) then
  begin
    { 0 divided by a negative number is -0.0 }
    if BigNum.BigSign(Y) < 0 then
      Exit(-0.0);
    Exit(0.0);
  end;
  Neg := BigNum.BigSign(X) * BigNum.BigSign(Y) < 0;
  X := BigNum.BigAbs(X);
  Y := BigNum.BigAbs(Y);
  { scale them so that the quotient has some 66 bits }
  Shift := BigNum.BigBitLength(Y) - BigNum.BigBitLength(X) + 66;
  if Shift >= 0 then
    X := BigNum.BigShl(X, UInt32(Shift))
  else
    Y := BigNum.BigShl(Y, UInt32(-Shift));
  BigNum.BigFloorDivMod(X, Y, Q, R);
  { one more bit tells that there was a rest }
  if not BigNum.BigIsZero(R) then
  begin
    Q := BigNum.BigAdd(BigNum.BigShl(Q, 1), BigNum.BigFromInt64(1));
    Inc(Shift);
  end;
  Result := BigNum.BigScaleToDouble(Q, -Shift);
  if Math.IsInfinite(Result) then
    raise EOperatorOverflowError.Create(
      'integer division result too large for a float');
  if Neg then
    Result := -Result;
end;

{ A / B, a float even for two ints }
function BinTrueDiv(A, B: TJsonValue; const Sym: string): TJsonValue;
var
  DA, DB: Double;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    { ints and floats have different messages }
    if IsIntLike(A) and IsIntLike(B) then
    begin
      if not PyOperator.OpTruth(B) then
        raise EOperatorZeroDivisionError.Create('division by zero');
      Exit(Json.JsonNumber(DivideInts(A, B)));
    end;
    DA := NumAsDouble(A);
    DB := NumAsDouble(B);
    if DB = 0.0 then
      raise EOperatorZeroDivisionError.Create(
        'float division by zero');
    Exit(Json.JsonNumber(DA / DB));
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

  { the significand M and the exponent E, with Q = M * 2^E }
  procedure Split(Q: QWord; out M: QWord; out E: Integer);
  begin
    E := Integer((Q shr 52) and $7FF);
    M := Q and QWord($000FFFFFFFFFFFFF);
    { a subnormal number: shift until the top bit is in its place }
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
      { the top bit of a normal number is not stored }
      M := M or QWord($0010000000000000);
    { 1023 is the bias, 52 the bits behind the point }
    E := E - 1075;
  end;

begin
  { as in C: no result for these }
  if IsNan(X) or IsNan(Y) or IsInfinite(X) then
    Exit(NaN);
  { every number is smaller than infinity }
  if IsInfinite(Y) then
    Exit(X);
  AX := System.Abs(X);
  AY := System.Abs(Y);
  { X is smaller already, so X is the rest }
  if AX < AY then
    Exit(X);
  Neg := SignBitDouble(X);
  Move(AX, QX, SizeOf(QX));
  Move(AY, QY, SizeOf(QY));
  Split(QX, MX, EX);
  Split(QY, MY, EY);
  { bring the exponent of X down to that of Y, keeping only the rest }
  while EX > EY do
  begin
    K := EX - EY;
    { 53 bits and 10 more just fit in 64 }
    if K > 10 then
      K := 10;
    MX := (MX mod MY) shl K;
    Dec(EX, K);
  end;
  MX := MX mod MY;
  { Math.Ldexp loses the smallest numbers where Extended is only a Double }
  Result := MathX.Ldexp(Double(MX), EY);
  { the rest has the sign of X }
  if Neg then
    Result := -Result;
end;

{ A // B }
function BinFloorDiv(A, B: TJsonValue; const Sym: string): TJsonValue;
var
  Q, F, VX, WX, M: Double;
  BQ, BR: TBigNum;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
    begin
      if not PyOperator.OpTruth(B) then
        raise EOperatorZeroDivisionError.Create(
          'integer division or modulo by zero');
      { also for the one small quotient that needs more than 64 bits, where
        the processor would stop }
      if IsLarge(A) or IsLarge(B) or
        ((IntLikeVal(A) = Low(Int64)) and (IntLikeVal(B) = -1)) then
      begin
        BigNum.BigFloorDivMod(IntBig(A), IntBig(B), BQ, BR);
        Exit(FromBig(BQ));
      end;
      Exit(JsonInt(FloorDivInt64(IntLikeVal(A), IntLikeVal(B))));
    end;
    VX := NumAsDouble(A);
    WX := NumAsDouble(B);
    if WX = 0.0 then
      raise EOperatorZeroDivisionError.Create(
        'float floor division by zero');
    { _float_div_mod in Objects/floatobject.c (Math.Floor returns a
      32-bit Integer, which broke large quotients; ExactFMod is C's
      fmod, Math.FMod is not exact). }
    { the quotient is found from the exact rest }
    M := ExactFMod(VX, WX);
    Q := (VX - M) / WX;
    if M <> 0.0 then
    begin
      { rest and divisor of different sign: one lower }
      if (WX < 0) <> (M < 0) then
        Q := Q - 1.0;
    end;
    if Q <> 0.0 then
    begin
      { Q is almost whole: take the nearest whole number }
      F := Int(Q);
      if F > Q then
        F := F - 1.0;
      if Q - F > 0.5 then
        F := F + 1.0;
    end
    { zero keeps the sign it would have as a fraction }
    else if SignBitDouble(VX / WX) then
      F := -0.0
    else
      F := 0.0;
    Exit(JsonNumber(F));
  end;
  raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
end;

{ Fmt % Args for a text, with the errors of this unit }
function TextPercent(const Fmt: string; const Args: TJsonValue): string;
begin
  Result := '';
  try
    Result := StringX.PercentFormat(Fmt, Args);
  except
    on E: EFormatterTypeError do
      raise EOperatorTypeError.Create(E.Message);
    on E: EFormatterKeyError do
      raise EOperatorKeyError.Create(E.Message);
    on E: EFormatterOverflowError do
      raise EOperatorOverflowError.Create(E.Message);
    on E: EFormatterValueError do
      raise EOperatorValueError.Create(E.Message);
  end;
end;

{ A % B; the result has the sign of B }
function BinMod(A, B: TJsonValue; const Sym: string): TJsonValue;
var
  R, DA, DB: Double;
  IA, IB: Int64;
  BQ, BR: TBigNum;
begin
  if A.Kind = jkString then
    Exit(Json.JsonString(TextPercent(A.StringValue, B)));
  if IsNumeric(A) and IsNumeric(B) then
  begin
    if IsIntLike(A) and IsIntLike(B) then
    begin
      if not PyOperator.OpTruth(B) then
        raise EOperatorZeroDivisionError.Create(
          'integer modulo by zero');
      if IsLarge(A) or IsLarge(B) then
      begin
        BigNum.BigFloorDivMod(IntBig(A), IntBig(B), BQ, BR);
        Exit(FromBig(BR));
      end;
      IA := IntLikeVal(A);
      IB := IntLikeVal(B);
      { no rest; the processor would stop at the smallest number }
      if IB = -1 then
        Exit(JsonInt(0));
      { the rest that belongs to the quotient rounded down }
      IA := IA mod IB;
      if (IA <> 0) and ((IA < 0) <> (IB < 0)) then
        IA := IA + IB;
      Exit(Json.JsonInt(IA));
    end;
    DA := NumAsDouble(A);
    DB := NumAsDouble(B);
    if DB = 0.0 then
      raise EOperatorZeroDivisionError.Create('float modulo');
    R := ExactFMod(DA, DB);
    { move the rest to the side of the divisor }
    if R <> 0.0 then
    begin
      if (DB < 0) <> (R < 0) then
        R := R + DB;
    end
    else
    begin
      { a zero gets the sign of the divisor too }
      if SignBitDouble(DB) then
        R := -0.0
      else
        R := 0.0;
    end;
    Exit(JsonNumber(R));
  end;
  raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
end;

{ X to the power Y as floats }
function FloatPow(X, Y: Double): Double;
begin
  { the root of a negative number is complex }
  if (X < 0) and not (IsInfinite(X) or IsInfinite(Y)) and (Frac(Y) <> 0) then
    raise EOperatorError.Create(
      'pow() complex result not representable');
  try
    Result := MathX.Pow(X, Y);
  except
    on EMathError do
      raise EOperatorOverflowError.Create(
        '(34, ''Numerical result out of range'')');
  end;
end;

{ Base to the power Exp, unless that needs too much memory }
function PowerOf(const Base: TBigNum; Exp: Int64): TBigNum;
begin
  if Exp > cMaxBits div BigNum.BigBitLength(Base) then
    raise EOperatorError.Create('pow: result too large');
  Result := BigNum.BigPow(Base, UInt64(Exp));
end;

{ A ** B }
function BinPow(A, B: TJsonValue; const Sym: string): TJsonValue;
var
  Base, Exp: Int64;
  Acc: Int64;
  DA, DB: Double;
  Overflow: Boolean;
  Big: TBigNum;
begin
  if IsNumeric(A) and IsNumeric(B) then
  begin
    { two ints give an int, as long as it fits }
    if IsIntLike(A) and IsIntLike(B) then
    begin
      Big := IntBig(B);
      if BigNum.BigSign(Big) >= 0 then
      begin
        { only a small base can have an exponent of more than 64 bits; then
          the last two digits tell all that matters }
        if not BigNum.BigTryToInt64(Big, Exp) then
        begin
          if IsLarge(A) or (Mag64(IntLikeVal(A)) > 1) then
            raise EOperatorError.Create('pow: result too large');
          Exp := 100 + StrToInt(Copy(B.IntText, Length(B.IntText) - 1, 2));
        end;
        if IsLarge(A) then
          Exit(FromBig(PowerOf(IntBig(A), Exp)));
        Base := IntLikeVal(A);
        Acc := 1;
        Overflow := False;
        { with -1, 0 and 1 the exponent may be huge; only whether it is odd
          matters }
        if (Exp > 0) and (Base >= -1) and (Base <= 1) then
          Exp := 2 - (Exp and 1);
        { multiply step by step, watching the size; at most 63 steps }
        while Exp > 0 do
        begin
          Overflow := not ProductFits(Acc, Base);
          if Overflow then
            Break;
          Acc := Acc * Base;
          Dec(Exp);
        end;
        if not Overflow then
          Exit(JsonInt(Acc));
        Exit(FromBig(PowerOf(BigNum.BigFromInt64(Base), IntLikeVal(B))));
      end;
    end;
    { this would be a division by zero }
    DA := NumAsDouble(A);
    DB := NumAsDouble(B);
    if (DA = 0.0) and (DB < 0) then
      raise EOperatorZeroDivisionError.Create(
        '0.0 cannot be raised to a negative power');
    Exit(Json.JsonNumber(FloatPow(DA, DB)));
  end;
  raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
end;

{ the operators: each gives its own sign for the messages }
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

{ -V }
function OpNeg(const V: TJsonValue): TJsonValue;
begin
  if IsIntLike(V) then
  begin
    { the positive number needs more than 64 bits }
    if IsLarge(V) or (IntLikeVal(V) = Low(Int64)) then
      Exit(FromBig(BigNum.BigNeg(IntBig(V))));
    Exit(JsonInt(-IntLikeVal(V)));
  end;
  if IsFloat(V) then
    Exit(JsonNumber(-V.NumberValue));
  raise EOperatorTypeError.Create(Format(
    'bad operand type for unary -: ''%s''', [OpTypeName(V)]));
end;

{ abs(V) }
function OpAbs(const V: TJsonValue): TJsonValue;
begin
  if IsIntLike(V) then
  begin
    { the same here }
    if IsLarge(V) or (IntLikeVal(V) = Low(Int64)) then
      Exit(FromBig(BigNum.BigAbs(IntBig(V))));
    Exit(JsonInt(Abs64(IntLikeVal(V))));
  end;
  if IsFloat(V) then
    Exit(JsonNumber(Abs(V.NumberValue)));
  raise EOperatorTypeError.Create(Format(
    'bad operand type for abs(): ''%s''', [OpTypeName(V)]));
end;


{ ==== Depth pass 2026-12-17: the rest of operator ==== }

{ ---- unary ---- }

{ not V }
function OpNot(const V: TJsonValue): Boolean;
begin
  Result := not OpTruth(V);
end;

{ +V: a number stays, True becomes 1 }
function OpPos(const V: TJsonValue): TJsonValue;
begin
  if IsLarge(V) then
    Exit(V);
  if IsIntLike(V) then
    Exit(JsonInt(IntLikeVal(V)));
  if IsFloat(V) then
    Exit(JsonNumber(V.NumberValue));
  raise EOperatorTypeError.Create(Format(
    'bad operand type for unary +: ''%s''', [OpTypeName(V)]));
end;

{ ~V: every bit turned over, which is -V - 1 }
function OpInvert(const V: TJsonValue): TJsonValue;
begin
  if IsLarge(V) then
    Exit(FromBig(BigNum.BigNot(IntBig(V))));
  if IsIntLike(V) then
    Exit(JsonInt(not IntLikeVal(V)));
  raise EOperatorTypeError.Create(Format(
    'bad operand type for unary ~: ''%s''', [OpTypeName(V)]));
end;

{ the second name of the same function }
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

{ D[K] = V: a known key keeps its place, a new one goes to the end }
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

{ a dict of its own, with the same values }
function DictCopy(const D: TJsonValue): TJsonValue;
begin
  Result := JsonObject(nil, []);
  Result.Keys := Copy(D.Keys, 0, Length(D.Keys));
  Result.Values := Copy(D.Values, 0, Length(D.Values));
end;

{ and, or and exclusive or, and the union of two dicts }
function BitOp(A, B: TJsonValue; Op: Char; const Sym: string): TJsonValue;
var
  X, Y: Int64;
  I: Integer;
begin
  { two bools give a bool }
  if (A.Kind = jkBool) and (B.Kind = jkBool) then
    case Op of
      '&': Exit(JsonBool(A.BoolValue and B.BoolValue));
      '|': Exit(JsonBool(A.BoolValue or B.BoolValue));
    else
      Exit(JsonBool(A.BoolValue xor B.BoolValue));
    end;
  if IsIntLike(A) and IsIntLike(B) then
  begin
    if IsLarge(A) or IsLarge(B) then
      case Op of
        '&': Exit(FromBig(BigNum.BigAnd(IntBig(A), IntBig(B))));
        '|': Exit(FromBig(BigNum.BigOr(IntBig(A), IntBig(B))));
      else
        Exit(FromBig(BigNum.BigXor(IntBig(A), IntBig(B))));
      end;
    X := IntLikeVal(A);
    Y := IntLikeVal(B);
    case Op of
      '&': Exit(JsonInt(X and Y));
      '|': Exit(JsonInt(X or Y));
    else
      Exit(JsonInt(X xor Y));
    end;
  end;
  { A | B: the keys of A first, B wins for the values }
  if (Op = '|') and (A.Kind = jkObject) and (B.Kind = jkObject) then
  begin
    Result := DictCopy(A);
    for I := 0 to High(B.Keys) do
      DictPut(Result, B.Keys[I], B.Values[I]);
    Exit;
  end;
  raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
end;

{ the operators with their signs }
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

{ x << n and x >> n }
function ShiftOp(A, B: TJsonValue; Left: Boolean;
  const Sym: string): TJsonValue;
var
  X, N: Int64;
begin
  { only ints can be shifted }
  if not (IsIntLike(A) and IsIntLike(B)) then
    raise EOperatorTypeError.Create(UnsupportedOp(Sym, A, B));
  if CompareInts(B, Json.JsonInt(0)) < 0 then
    raise EOperatorValueError.Create('negative shift count');
  if Left then
  begin
    if not PyOperator.OpTruth(A) then
      Exit(JsonInt(0));
    if IsLarge(B) then
      raise EOperatorOverflowError.Create('too many digits in integer');
    N := IntLikeVal(B);
    if N > cMaxBits then
      raise EOperatorError.Create('left shift: result too large');
    if IsLarge(A) then
      Exit(FromBig(BigNum.BigShl(IntBig(A), UInt32(N))));
    X := IntLikeVal(A);
    { it fits when shifting back gives the same limits }
    if (N <= 63) and (X <= (High(Int64) shr N)) and
      (X >= SarInt64(Low(Int64), Byte(N))) then
      Exit(JsonInt(Int64(QWord(X) shl N)));
    Exit(FromBig(BigNum.BigShl(IntBig(A), UInt32(N))));
  end;
  { a count above the number of bits gives the same as one just above it }
  N := Min(IntClamped(B), Int64(BigNum.BigBitLength(IntBig(A))) + 1);
  if IsLarge(A) then
    Exit(FromBig(BigNum.BigShr(IntBig(A), UInt32(N))));
  X := IntLikeVal(A);
  { all bits are gone: 0, or -1 for a negative number }
  if N >= 63 then
  begin
    if X < 0 then
      Exit(JsonInt(-1));
    Exit(JsonInt(0));
  end;
  { an arithmetic shift keeps the sign }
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

{ none of the types here has @ }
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
  { at most one character per byte }
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    { the first byte tells the length }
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

{ the characters Start up to, but not including, Stop as text }
function CpJoin(const C: TStringArray; Start, Stop: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := Start to Stop - 1 do
    Result := Result + C[I];
end;

{ A + B for sequences only }
function OpConcat(A, B: TJsonValue): TJsonValue;
begin
  { numbers are refused here, unlike in OpAdd }
  if (A.Kind <> jkString) and (A.Kind <> jkArray) then
    raise EOperatorTypeError.Create(Format(
      '''%s'' object can''t be concatenated', [OpTypeName(A)]));
  Result := BinAdd(A, B, '+');
end;

{ remove one item and close the gap }
procedure ListDeleteAt(var L: TJsonValue; Idx: Integer);
var
  I: Integer;
begin
  for I := Idx to High(L.Items) - 1 do
    L.Items[I] := L.Items[I + 1];
  SetLength(L.Items, Length(L.Items) - 1);
end;

{ del Obj[Key] }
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
          { a slice: mark what goes, then keep the rest }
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
          { close the gap in both arrays }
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
  { collect first: B can be the list itself }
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
  { then make room once and add them }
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

{ the text of a key, or an error }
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
  { a dict: take its pairs over }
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
  { a text is a list of its characters }
  if B.Kind = jkString then
    C := CpSplit(B.StringValue)
  else
    C := nil;
  if B.Kind = jkString then
    N := Length(C)
  else
    N := Length(B.Items);
  { every element must have exactly two parts }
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
      { a text of two characters is a pair too }
      jkString:
        begin
          C := CpSplit(E.StringValue);
          if Length(C) <> 2 then
            raise EOperatorValueError.Create(Format(
              'dictionary update sequence element #%d has length %d; ' +
              '2 is required', [I, Length(C)]));
          KV := JsonString(C[0]);
          VV := JsonString(C[1]);
          { C was used for the element: fill it again }
          if B.Kind = jkString then
            C := CpSplit(B.StringValue);
        end;
      { and so are the two keys of a dict }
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

{ A += B: a list grows in place, anything else gives a new value }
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
    N := RepeatCount(B, 'list repeat');
    { remember the items, then write them N times }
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

{ numbers have nothing to change in place }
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
  { a dict takes over the pairs of B, which can also be a list of pairs }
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

{ always an error, as in OpMatMul }
function OpIMatMul(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  Result := JsonNull;
  raise EOperatorTypeError.Create(UnsupportedOp('@=', A, B));
end;

{ a += b for sequences only }
function OpIConcat(var A: TJsonValue; B: TJsonValue): TJsonValue;
begin
  if (A.Kind <> jkString) and (A.Kind <> jkArray) then
    raise EOperatorTypeError.Create(Format(
      '''%s'' object can''t be concatenated', [OpTypeName(A)]));
  Result := OpIAdd(A, B);
end;

{ ---- methodcaller ---- }

{ the table of methods that a methodcaller can find }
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
  { registered again: the new function replaces the old one }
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

{ without keyword arguments }
constructor TMethodCaller.Create(const Name: string;
  const Args: array of TJsonValue);
begin
  CreateKw(Name, Args, nil, []);
end;

{ the arguments are copied, so that the caller can call many times }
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

{ call the method on Obj, which the method can change }
function TMethodCaller.Call(var Obj: TJsonValue): TJsonValue;
var
  I: Integer;
  TN: string;
begin
  { the type of the object selects the method }
  TN := OpTypeName(Obj);
  for I := 0 to High(OpMethods) do
    if (OpMethods[I].TypeName = TN) and (OpMethods[I].Name = FName) then
      Exit(OpMethods[I].Fn(Obj, FArgs, FKwNames, FKwValues));
  raise EOperatorAttributeError.Create(Format(
    '''%s'' object has no attribute ''%s''', [TN, FName]));
end;

{ ---- argument helpers for the built-in methods ---- }

{ check the number of arguments; most methods take no keywords }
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

{ an int argument }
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
  { without the arguments: the whole text }
  Start := 0;
  Stop := High(Int64);
  if (Length(Args) > First) and (Args[First].Kind <> jkNull) then
  begin
    if not IsIntLike(Args[First]) then
      raise EOperatorTypeError.Create('slice indices must be integers or ' +
        'None or have an __index__ method');
    Start := IntClamped(Args[First]);
  end;
  if (Length(Args) > First + 1) and (Args[First + 1].Kind <> jkNull) then
  begin
    if not IsIntLike(Args[First + 1]) then
      raise EOperatorTypeError.Create('slice indices must be integers or ' +
        'None or have an __index__ method');
    Stop := IntClamped(Args[First + 1]);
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

{ a str argument; Msg has a %s for the type that came instead }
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

{ methods that change the list give None }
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
  { insert never fails: the place is moved into the list }
  if I < 0 then
  begin
    I := I + N;
    if I < 0 then
      I := 0;
  end;
  if I > N then
    I := N;
  SetLength(Self.Items, N + 1);
  { make room by moving the items up }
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
  { without an argument: the last item }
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
  { only the first equal item goes }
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
  { the part of the list to search }
  if Length(Args) > 1 then
  begin
    if not IsIntLike(Args[1]) then
      raise EOperatorTypeError.Create(
        'slice indices must be integers or have an __index__ method');
    Start := IntClamped(Args[1]);
  end;
  if Length(Args) > 2 then
  begin
    if not IsIntLike(Args[2]) then
      raise EOperatorTypeError.Create(
        'slice indices must be integers or have an __index__ method');
    Stop := IntClamped(Args[2]);
  end;
  { negative numbers count from the end }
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
  { Stop can be far beyond the end }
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
  { a new array, but the same items }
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
  { swap from both ends to the middle }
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
  { a key that is no str is just not there }
  if DictKeyOf(Args[0], K) then
  begin
    I := DictFind(Self, K);
    if I >= 0 then
      Exit(Self.Values[I]);
  end;
  { the default, or None }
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
  { a list where Python gives a view }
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
    { each pair is a list of two }
    Result.Items[I] := JsonArray([JsonString(Self.Keys[I]), Self.Values[I]]);
end;

{ remove one key and its value }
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
  { not there: the default, else an error }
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
  { the last pair goes }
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
  { there already: its value; else put the default in }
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
  { at most one dict or list of pairs, then name=value }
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
  { put the code point together from its UTF-8 bytes }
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
  { the characters Python counts as white space }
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
  { no room for it, which also covers a start after the stop }
  if Stop - Start < Length(Sub) then
    Exit(-1);
  { the empty text is found at once }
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
  { try each place in the chosen direction }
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

{ find, rfind, index and rindex }
function StrFindImpl(const Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const Meth: string; Dir: Integer;
  Raises: Boolean): TJsonValue;
var
  C, Sub: TStringArray;
  Start, Stop, R: Int64;
begin
  Arity(Meth, Args, KwNames, 1, 3);
  C := CpSplit(Self.StringValue);
  { the limits come after the text to look for }
  StrSliceArgs(Args, 1, Length(C), Start, Stop);
  Sub := CpSplit(NeedStr(Args[0], 'must be str, not %s'));
  R := CpFind(C, Sub, Start, Stop, Dir);
  { index raises where find gives -1 }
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
  { the empty text is between all characters and at both ends }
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
    { matches do not overlap }
    Inc(I, Length(Sub));
  end;
  Result := JsonInt(R);
end;

{ startswith and endswith }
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
  { the last place where Sub could begin }
  Stop := Stop - Length(Sub);
  { no room for it }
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
  { a negative count means all }
  if Count < 0 then
    Count := High(Int64);
  C := CpSplit(Self.StringValue);
  R := '';
  Done := 0;
  { the empty text: put the new one before every character }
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
    { and after the last }
    if Done < Count then
      R := R + NewS;
    Exit(JsonString(R));
  end;
  I := 0;
  while I < Length(C) do
  begin
    { look on until the count is used up }
    if Done < Count then
      P := CpFind(C, OldC, I, Length(C), 1)
    else
      P := -1;
    if P < 0 then
    { no more: the rest stays as it is }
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
  { what can be joined: a list, a text or the keys of a dict }
  case Args[0].Kind of
    jkArray:
      begin
        SetLength(Parts, Length(Args[0].Items));
        for I := 0 to High(Args[0].Items) do
        begin
          { the message counts the items from 0 }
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
  { the text itself goes between the parts }
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      R := R + Self.StringValue;
    R := R + Parts[I];
  end;
  Result := JsonString(R);
end;

{ add a text to a list }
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
  { collect both from positions and names }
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
    { a name given twice falls through to the error }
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
  { a negative number means no limit }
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
  { without a separator: runs of white space separate }
  if not HasSep then
  begin
    I := 0;
    while MaxSplit > 0 do
    begin
      Dec(MaxSplit);
      { skip the space in front of a word }
      while (I < N) and IsPySpace(C[Integer(I)]) do
        Inc(I);
      if I = N then
        Break;
      { the word goes from J to I }
      J := I;
      Inc(I);
      while (I < N) and not IsPySpace(C[Integer(I)]) do
        Inc(I);
      AddPart(Result, CpJoin(C, Integer(J), Integer(I)));
    end;
    { the limit is reached: the rest is one part }
    if I < N then
    begin
      while (I < N) and IsPySpace(C[Integer(I)]) do
        Inc(I);
      if I <> N then
        AddPart(Result, CpJoin(C, Integer(I), Integer(N)));
    end;
    Exit;
  end;
  { with a separator: every one of them separates }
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
  { what is left, even when it is empty }
  AddPart(Result, CpJoin(C, Integer(I), Integer(N)));
end;

{ turn a list around }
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
  { the same as split, from the right }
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
      { I is one place before the word }
      AddPart(Result, CpJoin(C, Integer(I) + 1, Integer(J) + 1));
    end;
    if I >= 0 then
    begin
      while (I >= 0) and IsPySpace(C[Integer(I)]) do
        Dec(I);
      if I >= 0 then
        AddPart(Result, CpJoin(C, 0, Integer(I) + 1));
    end;
    { the parts were found last to first }
    ReverseItems(Result);
    Exit;
  end;
  SepC := CpSplit(SepS);
  { J is the end of what is left }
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

{ strip, lstrip and rstrip }
function StripImpl(const Self: TJsonValue; const Args: array of TJsonValue;
  const KwNames: TStringArray; const Meth: string;
  Left, Right: Boolean): TJsonValue;
var
  C, Chars: TStringArray;
  UseWs: Boolean;
  I, J, K: Integer;

  { white space, or one of the given characters }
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
  { without an argument, or with None: white space }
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
  { from both ends towards each other }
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

{ partition and rpartition }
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
  { not found: the whole text and two empty ones }
  if P < 0 then
  begin
    if FromRight then
      Exit(JsonArray([JsonString(''), JsonString(''),
        JsonString(Self.StringValue)]));
    Exit(JsonArray([JsonString(Self.StringValue), JsonString(''),
      JsonString('')]));
  end;
  { before, the separator, after }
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

{ bytes are enough here: both are whole characters }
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
  { it must fit, and be at the end }
  if (P <> '') and (Length(P) <= N) and
    (Copy(Self.StringValue, N - Length(P) + 1, Length(P)) = P) then
    Result := JsonString(Copy(Self.StringValue, 1, N - Length(P)))
  else
    Result := JsonString(Self.StringValue);
end;

{ all methods the unit knows; others can be added by programs }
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

{ one key gives the item itself }
constructor TItemGetter.CreateOne(const Key: TItemKey);
begin
  inherited Create;
  SetLength(FKeys, 1);
  FKeys[0] := Key;
  FMultiple := False;
end;

{ several keys give a list, even when there is only one }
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

{ f(item) }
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

{ one name, which can have dots }
constructor TAttrGetter.CreateOne(const Name: string);
begin
  inherited Create;
  SetLength(FNames, 1);
  FNames[0] := Name;
  FMultiple := False;
end;

{ several names give a list }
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

function OpCall(Fn: TOpCallable;
  const Args: array of TJsonValue): TJsonValue;
begin
  Result := Fn(Args, nil, []);
end;

function OpCallKw(Fn: TOpCallable; const Args: array of TJsonValue;
  const KwNames: TStringArray;
  const KwValues: array of TJsonValue): TJsonValue;
begin
  Result := Fn(Args, KwNames, KwValues);
end;

{ the attributes that numbers have; other values have none here }
function GetAttrValue(const Obj: TJsonValue;
  const Name: string): TJsonValue;
begin
  case Obj.Kind of
    jkNumber:
      if IsIntLike(Obj) then
      begin
        if Name = 'real' then
          Exit(Obj);
        if Name = 'imag' then
          Exit(JsonInt(0));
        if Name = 'numerator' then
          Exit(Obj);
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
    { a bool has those of an int }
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

{ follow a.b.c from one attribute to the next }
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
    { cut the name at the dots }
    for P := 1 to Length(FNames[0]) do
      if FNames[0][P] = '.' then
      begin
        SetLength(Parts, Length(Parts) + 1);
        Parts[High(Parts)] := Copy(FNames[0], Start, P - Start);
        Start := P + 1;
      end;
    { what is after the last dot }
    SetLength(Parts, Length(Parts) + 1);
    Parts[High(Parts)] := Copy(FNames[0], Start,
      Length(FNames[0]) - Start + 1);
    for K := 0 to High(Parts) do
      Cur := GetAttrValue(Cur, Parts[K]);
    Exit(Cur);
  end;
  Result := JsonArray([]);
  { the same for each of the names }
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
  { fill the table when the program starts }
  RegisterBuiltinMethods;
  { inf and NaN are results here and must not stop the program. Through Math,
    so that a unit that restores the mask it found restores this one }
  Math.SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide,
    exOverflow, exUnderflow, exPrecision]);

end.
