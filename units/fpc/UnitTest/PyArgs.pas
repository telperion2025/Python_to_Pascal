unit PyArgs;

{ PyArgs - Python values from Pascal literals.

  Original infrastructure of the units UnitTest and Mock (MIT). A Python
  value is Pickle's TPickleValue, which knows tuple, set, bytes, big int
  and datetime besides the kinds of JSON. This unit makes one from a
  Pascal value wherever it is asked for:

    var V: TPickleValue;
    V := 3;                                       (int)
    V := PyArgs.PyList([1, 2.5, 'x', True]);      (list)
    V := PyArgs.PyDict(['a', 1, 'b', PyArgs.PyTuple([2, 3])]);

  PyAny is unittest.mock.ANY, which is equal to every value.

  PyIsEqual and PyRepr are == and repr() with PyAny understood also
  inside lists, tuples and dicts; the work is done by the unit ReprLib. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json, Pickle, ReprLib;

type
  TPickleValue = Pickle.TPickleValue;
  TPyValueArray = ReprLib.TPickleValueArray;

operator := (const V: Int64): TPickleValue;
operator := (const V: Double): TPickleValue;
operator := (const V: string): TPickleValue;
operator := (const V: Boolean): TPickleValue;
operator := (const V: TJsonValue): TPickleValue;

function PyNone: TPickleValue;
function PyAny: TPickleValue;
function PyList(const Items: array of TPickleValue): TPickleValue;
function PyTuple(const Items: array of TPickleValue): TPickleValue;
function PySet(const Items: array of TPickleValue): TPickleValue;
{ Key, value, key, value ... }
function PyDict(const KeysAndValues: array of TPickleValue): TPickleValue;
function PyBytes(const S: string): TPickleValue;
{ json.loads as a Python value: true lists and dicts }
function PyFromJson(const V: TJsonValue): TPickleValue;

{ The value as a Pascal one; EPyTypeError for another kind. An int or a
  bool is a float, too, and a bool an int. }
function PyAsInt(const V: TPickleValue): Int64;
function PyAsFloat(const V: TPickleValue): Double;
function PyAsStr(const V: TPickleValue): string;
function PyAsBool(const V: TPickleValue): Boolean;

function PyIsNone(const V: TPickleValue): Boolean;
function PyIsAny(const V: TPickleValue): Boolean;
function PyIsEqual(const A, B: TPickleValue): Boolean;
function PyRepr(const V: TPickleValue): string;
{ item in container, for list, tuple, set, dict (its keys) and str;
  EPyTypeError for the others }
function PyContains(const Container, Item: TPickleValue): Boolean;

implementation

uses
  BigNum, PPrint, PyErrors;

const
  cAnyModule = 'unittest.mock';
  cAnyName = 'ANY';

operator := (const V: Int64): TPickleValue;
begin
  { these let a test write plain values where Python objects are expected }
  Result := Pickle.PickleInt(V);
end;

operator := (const V: Double): TPickleValue;
begin
  Result := Pickle.PickleFloat(V);
end;

operator := (const V: string): TPickleValue;
begin
  Result := Pickle.PickleStr(V);
end;

operator := (const V: Boolean): TPickleValue;
begin
  Result := Pickle.PickleBool(V);
end;

operator := (const V: TJsonValue): TPickleValue;
begin
  Result := PyFromJson(V);
end;

function PyNone: TPickleValue;
begin
  Result := Pickle.PickleNone;
end;

function PyAny: TPickleValue;
begin
  { a special name stands for the object that equals everything }
  Result := Pickle.PickleGlobal(cAnyModule, cAnyName);
end;

procedure SetItems(var V: TPickleValue; const Items: array of TPickleValue);
var
  I: Integer;
begin
  SetLength(V.Items, Length(Items));
  for I := 0 to High(Items) do
    V.Items[I] := Items[I];
end;

function PyList(const Items: array of TPickleValue): TPickleValue;
begin
  Result := Pickle.PickleList;
  SetItems(Result, Items);
end;

function PyTuple(const Items: array of TPickleValue): TPickleValue;
begin
  Result := Pickle.PickleTuple;
  SetItems(Result, Items);
end;

function PySet(const Items: array of TPickleValue): TPickleValue;
var
  I, J: Integer;
  Known: Boolean;
begin
  Result := Pickle.PickleSet;
  for I := 0 to High(Items) do
  begin
    Known := False;
    { a set holds each value only once }
    for J := 0 to High(Result.Items) do
      Known := Known or ReprLib.PyValueEq(Result.Items[J], Items[I]);
    if not Known then
    begin
      SetLength(Result.Items, Length(Result.Items) + 1);
      Result.Items[High(Result.Items)] := Items[I];
    end;
  end;
end;

function PyDict(const KeysAndValues: array of TPickleValue): TPickleValue;
var
  I: Integer;
begin
  if Odd(Length(KeysAndValues)) then
    raise EPyValueError.Create('PyDict takes keys and values in pairs');
  Result := Pickle.PickleDict;
  I := 0;
  while I < Length(KeysAndValues) do
  begin
    { a key that is there already gets the new value }
    Pickle.PickleDictSet(Result, KeysAndValues[I], KeysAndValues[I + 1]);
    Inc(I, 2);
  end;
end;

function PyBytes(const S: string): TPickleValue;
var
  Data: TByteArray;
begin
  Data := nil;
  SetLength(Data, Length(S));
  { S[1] of an empty string would be a range error }
  if S <> '' then
    Move(S[1], Data[0], Length(S));
  Result := Pickle.PickleBytes(Data);
end;

function PyFromJson(const V: TJsonValue): TPickleValue;
var
  I: Integer;
begin
  Result := Pickle.PickleNone;
  case V.Kind of
    { None }
    jkNull: ;
    jkBool: Result := Pickle.PickleBool(V.BoolValue);
    jkNumber:
      if V.IsInt then
        Result := Pickle.PickleInt(V.IntValue)
      else
        Result := Pickle.PickleFloat(V.NumberValue);
    jkString: Result := Pickle.PickleStr(V.StringValue);
    jkArray:
      begin
        Result := Pickle.PickleList;
        SetLength(Result.Items, Length(V.Items));
        for I := 0 to High(V.Items) do
          Result.Items[I] := PyFromJson(V.Items[I]);
      end;
    jkObject:
      begin
        Result := Pickle.PickleDict;
        SetLength(Result.Keys, Length(V.Keys));
        SetLength(Result.DictValues, Length(V.Keys));
        for I := 0 to High(V.Keys) do
        begin
          Result.Keys[I] := Pickle.PickleStr(V.Keys[I]);
          Result.DictValues[I] := PyFromJson(V.Values[I]);
        end;
      end;
  end;
end;

procedure WrongKind(const V: TPickleValue; const Wanted: string);
begin
  raise EPyTypeError.Create(PyRepr(V) + ' is not ' + Wanted);
end;

function PyAsInt(const V: TPickleValue): Int64;
begin
  { only keeps the compiler quiet, as WrongKind always raises }
  Result := 0;
  case V.Kind of
    pkInt: Result := BigNum.BigToInt64(V.IntValue);
    { True counts as 1, as in Python }
    pkBool: Result := Ord(V.BoolValue);
  else
    WrongKind(V, 'an integer');
  end;
end;

function PyAsFloat(const V: TPickleValue): Double;
begin
  Result := 0;
  case V.Kind of
    pkFloat: Result := V.FloatValue;
    pkInt: Result := BigNum.BigToDouble(V.IntValue);
    pkBool: Result := Ord(V.BoolValue);
  else
    WrongKind(V, 'a number');
  end;
end;

function PyAsStr(const V: TPickleValue): string;
begin
  if V.Kind <> pkStr then
    WrongKind(V, 'a string');
  Result := V.StringValue;
end;

function PyAsBool(const V: TPickleValue): Boolean;
begin
  if V.Kind <> pkBool then
    WrongKind(V, 'a boolean');
  Result := V.BoolValue;
end;

function PyIsNone(const V: TPickleValue): Boolean;
begin
  Result := V.Kind = pkNone;
end;

function PyIsAny(const V: TPickleValue): Boolean;
begin
  Result := (V.Kind = pkGlobal) and (V.GlobalModule = cAnyModule) and
    (V.GlobalName = cAnyName);
end;

function PyIsEqual(const A, B: TPickleValue): Boolean;
var
  I, J: Integer;
  Found: Boolean;
begin
  { ANY is equal to everything }
  if PyIsAny(A) or PyIsAny(B) then
    Exit(True);
  { item by item, as an item may be ANY }
  if (A.Kind = B.Kind) and (A.Kind in [pkList, pkTuple]) then
  begin
    if Length(A.Items) <> Length(B.Items) then
      Exit(False);
    for I := 0 to High(A.Items) do
      if not PyIsEqual(A.Items[I], B.Items[I]) then
        Exit(False);
    Exit(True);
  end;
  { the order of the keys does not matter }
  if (A.Kind = pkDict) and (B.Kind = pkDict) then
  begin
    if Length(A.Keys) <> Length(B.Keys) then
      Exit(False);
    for I := 0 to High(A.Keys) do
    begin
      Found := False;
      for J := 0 to High(B.Keys) do
        if ReprLib.PyValueEq(A.Keys[I], B.Keys[J]) then
        begin
          Found := PyIsEqual(A.DictValues[I], B.DictValues[J]);
          Break;
        end;
      if not Found then
        Exit(False);
    end;
    Exit(True);
  end;
  { classes, sentinels and the like: by their names }
  if (A.Kind = pkGlobal) and (B.Kind = pkGlobal) then
    Exit((A.GlobalModule = B.GlobalModule) and
      (A.GlobalName = B.GlobalName));
  Result := ReprLib.PyValueEq(A, B);
end;

function PyRepr(const V: TPickleValue): string;
var
  I: Integer;
begin
  case V.Kind of
    pkGlobal:
      if PyIsAny(V) then
        Result := '<ANY>'
      { the kinds that this library gives a special meaning }
      else if V.GlobalModule = 'unittest.mock.sentinel' then
        Result := 'sentinel.' + V.GlobalName
      else if V.GlobalModule = 'repr' then
        Result := V.GlobalName   { an object, given by its repr }
      else
        { a class, as Python writes it }
        Result := '<class ' + PPrint.PpReprStr(V.GlobalModule + '.' +
          V.GlobalName) + '>';
    pkList, pkTuple:
      begin
        Result := '';
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + PyRepr(V.Items[I]);
        end;
        if V.Kind = pkList then
          Result := '[' + Result + ']'
        { a tuple with one item needs the comma }
        else if Length(V.Items) = 1 then
          Result := '(' + Result + ',)'
        else
          Result := '(' + Result + ')';
      end;
    pkDict:
      begin
        Result := '';
        for I := 0 to High(V.Keys) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + PyRepr(V.Keys[I]) + ': ' +
            PyRepr(V.DictValues[I]);
        end;
        Result := '{' + Result + '}';
      end;
  else
    Result := ReprLib.PyValueRepr(V);
  end;
end;

function PyContains(const Container, Item: TPickleValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  case Container.Kind of
    { is one of the items equal }
    pkList, pkTuple, pkSet, pkFrozenSet:
      for I := 0 to High(Container.Items) do
        if PyIsEqual(Container.Items[I], Item) then
          Exit(True);
    { for a dict only the keys count }
    pkDict:
      for I := 0 to High(Container.Keys) do
        if PyIsEqual(Container.Keys[I], Item) then
          Exit(True);
    { a text can only contain another text }
    pkStr:
      if Item.Kind = pkStr then
        { Pos finds no empty text, but Python does }
        Result := (Item.StringValue = '') or
          (Pos(Item.StringValue, Container.StringValue) > 0)
      else
        raise EPyTypeError.Create('''in <string>'' requires string as left ' +
          'operand, not ' + Pickle.PickleTypeName(Item));
  else
    raise EPyTypeError.Create('argument of type ''' +
      Pickle.PickleTypeName(Container) + ''' is not iterable');
  end;
end;

end.
