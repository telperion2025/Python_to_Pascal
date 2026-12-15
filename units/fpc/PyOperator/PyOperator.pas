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
  - methodcaller is not ported (no callable methods exist
    in the value model). Bitwise/shift/inplace operators
    and %-formatting via mod on strings are not ported.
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

function OpAdd(A, B: TJsonValue): TJsonValue;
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
  raise EOperatorTypeError.Create(UnsupportedOp('+', A, B));
end;

function OpSub(A, B: TJsonValue): TJsonValue;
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
  raise EOperatorTypeError.Create(UnsupportedOp('-', A, B));
end;

function RepeatString(const S: string; N: Int64): string;
var
  I: Int64;
begin
  Result := '';
  for I := 1 to N do
    Result := Result + S;
end;

function OpMul(A, B: TJsonValue): TJsonValue;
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
  raise EOperatorTypeError.Create(UnsupportedOp('*', A, B));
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

function OpTrueDiv(A, B: TJsonValue): TJsonValue;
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
  raise EOperatorTypeError.Create(UnsupportedOp('/', A, B));
end;

function OpFloorDiv(A, B: TJsonValue): TJsonValue;
var
  Q, F: Double;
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
    Q := NumAsDouble(A) / NumAsDouble(B);
    F := Math.Floor(Q);
    if F = 0.0 then
      if SignBitDouble(Q) then
        F := -F;
    Exit(JsonNumber(F));
  end;
  raise EOperatorTypeError.Create(UnsupportedOp('//', A, B));
end;

function OpMod(A, B: TJsonValue): TJsonValue;
var
  Q, R: Double;
  IA, IB, IQ: Int64;
begin
  if A.Kind = jkString then
    raise EOperatorTypeError.Create(
      'unsupported operand type(s) for %: ''str'' and ''' +
      OpTypeName(B) + '''');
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
    R := Math.FMod(NumAsDouble(A), NumAsDouble(B));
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
  raise EOperatorTypeError.Create(UnsupportedOp('%', A, B));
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

function OpPow(A, B: TJsonValue): TJsonValue;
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
  raise EOperatorTypeError.Create(UnsupportedOp('** or pow()', A, B));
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
{$ifdef cpux86_64}
  MaskFPExceptions;
{$else}
  SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide,
    exOverflow, exUnderflow, exPrecision]);
{$endif}

end.
