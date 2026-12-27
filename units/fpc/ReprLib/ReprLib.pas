unit ReprLib;

{ ReprLib - Pascal port of Python's reprlib module.

  Ported from CPython 3.12 Lib/reprlib.py: the Repr class
  (maxlevel/maxtuple/maxlist/... limits, fillvalue, indent
  joining) and the module-level repr, over two value models:
  - TPickleValue (units/fpc/Pickle), the full Python value
    model: repr1 dispatches like CPython's type-name lookup
    to repr_list/repr_tuple (one-item trailing comma)/
    repr_dict/repr_set/repr_frozenset/repr_str/repr_int, and
    everything else (None, bool, float, bytes, bytearray,
    datetime, timedelta, timezone) to repr_instance with
    builtins.repr. _possibly_sorted is CPython 3.12's
    sorted() (listsort count_run + binarysort) over Python's
    < and == for these kinds, so mixed-type keys that make
    sorted() fail part way fall back to iteration order and
    frozenset subset (partial) orders come out as CPython's.
  - TJsonValue (the original API): list, dict with string
    keys, str, int, and repr_instance for bool/float/null.
  Checked against 2000 goldens recorded from CPython 3.12.13
  (src/reprlib_goldens.py), the values passed pickled.

  Documented gaps and adaptations:
  - array, deque and the other types of collections, types and
    dataclasses are values of kind pkObject, made by PyDeque,
    PyArray, PyOrderedDict and so on below; their data is
    fixed when they are made. Pickled globals (classes,
    functions) have no repr: EReprError.
  - sorted() is CPython's exact algorithm for fewer than 64
    items; for longer inputs it gives the same result
    whenever the order is total (all but frozenset-subset
    orders). Equality ignores identity, so NaN inside sets,
    dict keys and tuples compares as CPython's == does, not
    as its identity shortcut does.
  - recursive_repr is the class TRecursiveRepr: it wraps a repr
    function over Pascal objects, which can hold each other in
    a circle. The attributes that Python copies to the wrapper
    (__name__, __doc__ and so on) have no counterpart.
  - Indent is modelled as IndentMode None/Text/Int with
    SetIndentInt; the TypeError for a wrong-typed indent is
    not representable.
  - String truncation slices by codepoint (UTF-8 decoded).
  - EReprError carries CPython's ValueError text for a
    negative int indent. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json, Pickle;

type
  EReprError = class(Exception);

  TIndentMode = (imNone, imText, imInt);

  TRepr = class
  public
    MaxLevel: Integer;
    MaxTuple: Integer;
    MaxList: Integer;
    MaxArray: Integer;
    MaxDict: Integer;
    MaxSet: Integer;
    MaxFrozenSet: Integer;
    MaxDeque: Integer;
    MaxString: Integer;
    MaxLong: Integer;
    MaxOther: Integer;
    FillValue: string;
    IndentMode: TIndentMode;
    IndentText: string;
    IndentInt: Integer;
    constructor Create(AMaxLevel: Integer = 6;
      AMaxTuple: Integer = 6; AMaxList: Integer = 6;
      AMaxArray: Integer = 5; AMaxDict: Integer = 4;
      AMaxSet: Integer = 6; AMaxFrozenSet: Integer = 6;
      AMaxDeque: Integer = 6; AMaxString: Integer = 30;
      AMaxLong: Integer = 40; AMaxOther: Integer = 30;
      AFillValue: string = '...'; AIndent: string = '');
    function Repr(const V: TJsonValue): string; overload;
    function Repr1(const V: TJsonValue; Level: Integer): string;
      overload;
    { Full Python value model (TPickleValue): tuple, set,
      frozenset, bytes, bytearray, big ints, and the types
      of datetime and zoneinfo besides the JSON kinds. }
    function Repr(const V: TPickleValue): string; overload;
    function Repr1(const V: TPickleValue; Level: Integer): string;
      overload;
    function ReprList(const V: TJsonValue;
      Level: Integer): string;
    function ReprDict(const V: TJsonValue;
      Level: Integer): string;
    function ReprStr(const V: TJsonValue;
      Level: Integer): string;
    function ReprInt(const V: TJsonValue;
      Level: Integer): string;
    function ReprInstance(const V: TJsonValue;
      Level: Integer): string;
    procedure SetIndentInt(N: Integer);
  end;

{ Module-level repr (CPython reprlib.repr via aRepr). }
function ReprOf(const V: TJsonValue): string; overload;
function ReprOf(const V: TPickleValue): string; overload;

{ recursive_repr(fillvalue)(user_function): Repr calls UserFunction, and
  gives FillValue when that asks for the repr of the same object again.
  Make one for each repr function and keep it, as Python's decorator does;
  several threads can use it at a time. }
type
  TObjectReprFunc = function(Obj: TObject): string;

  TRecursiveRepr = class
  private
    FUserFunction: TObjectReprFunc;
    FFillValue: string;
    FLock: TRTLCriticalSection;
    { repr_running: the objects whose repr is being made, by thread }
    FRunning: array of record
      Obj: TObject;
      Thread: TThreadID;
    end;
    function IndexOfRunning(Obj: TObject): Integer;
  public
    constructor Create(AUserFunction: TObjectReprFunc;
      const AFillValue: string = '...');
    destructor Destroy; override;
    function Repr(Obj: TObject): string;
    property FillValue: string read FFillValue;
  end;

{ Python value helpers over TPickleValue, shared with PPrint
  (Pascal-ergonomic exports of the operations reprlib relies on). }
type
  { CPython's TypeError from an unsupported < comparison }
  EPyCompareError = class(Exception);
  { compares two datetimes or two times that have a ZoneInfo: below 0, 0
    or above 0. ForEquality is True for ==, which never raises. }
  TPickleDateTimeCompare = function(const A, B: TPickleValue;
    ForEquality: Boolean): Integer;

var
  { This needs the rules of the zones, so the unit DateTimePickle sets it.
    Without that unit such a comparison raises EPyCompareError, unless both
    have the same zone. }
  DateTimeCompareHook: TPickleDateTimeCompare = nil;

type
  TPickleValueArray = array of TPickleValue;
  TPyLessFunc = function(const A, B: TPickleValue): Boolean;

{ builtins.repr }
function PyValueRepr(const V: TPickleValue): string;
{ Python == and < (the latter raising EPyCompareError) }
function PyValueEq(const A, B: TPickleValue): Boolean;
function PyValueLt(const A, B: TPickleValue): Boolean;
{ CPython 3.12 listsort (count_run + binarysort) with Less as the
  comparison; exceptions from Less propagate }
function PyListSort(const Src: TPickleValueArray;
  Less: TPyLessFunc): TPickleValueArray;
{ str(type(x)), e.g. "<class 'int'>" }
function PyTypeStr(const V: TPickleValue): string;

{ The other collection types of Python, as values of kind pkObject. They
  print as Python prints them and may stand anywhere in a value; Pickle
  does not pickle them. ClassName is for a subclass. The kind is in
  GlobalModule (OBJ_...), the class name in GlobalName. }
const
  OBJ_ORDEREDDICT = 'collections.OrderedDict';
  OBJ_DEFAULTDICT = 'collections.defaultdict';
  OBJ_COUNTER = 'collections.Counter';
  OBJ_CHAINMAP = 'collections.ChainMap';
  OBJ_DEQUE = 'collections.deque';
  OBJ_USERDICT = 'collections.UserDict';
  OBJ_USERLIST = 'collections.UserList';
  OBJ_USERSTRING = 'collections.UserString';
  OBJ_NAMESPACE = 'types.SimpleNamespace';
  OBJ_MAPPINGPROXY = 'types.MappingProxyType';
  OBJ_DATACLASS = 'dataclass';
  OBJ_ARRAY = 'array.array';

{ OrderedDict, defaultdict and Counter with the items of the dict D.
  Factory is None or the class as PickleGlobal('builtins', 'list'). }
function PyOrderedDict(const D: TPickleValue;
  const ClassName: string = 'OrderedDict'): TPickleValue;
function PyDefaultDict(const Factory, D: TPickleValue;
  const ClassName: string = 'defaultdict'): TPickleValue;
function PyCounter(const D: TPickleValue;
  const ClassName: string = 'Counter'): TPickleValue;
function PyChainMap(const Maps: array of TPickleValue;
  const ClassName: string = 'ChainMap'): TPickleValue;
{ deque(Items, MaxLen); a negative MaxLen is None }
function PyDeque(const Items: array of TPickleValue; MaxLen: Integer = -1;
  const ClassName: string = 'deque'): TPickleValue;
{ UserDict, UserList and UserString, which print as their data }
function PyUserDict(const Data: TPickleValue): TPickleValue;
function PyUserList(const Data: TPickleValue): TPickleValue;
function PyUserString(const Data: string): TPickleValue;
{ types.SimpleNamespace, whose repr says namespace }
function PySimpleNamespace(const Names: array of string;
  const Values: array of TPickleValue;
  const ClassName: string = ''): TPickleValue;
function PyMappingProxy(const Mapping: TPickleValue): TPickleValue;
{ An instance of a dataclass with the generated __repr__: QualName is the
  class's __qualname__, and the fields are those with repr=True. }
function PyDataclass(const QualName: string; const Names: array of string;
  const Values: array of TPickleValue): TPickleValue;
{ array.array(TypeCode, Items) }
function PyArray(TypeCode: Char;
  const Items: array of TPickleValue): TPickleValue;
{ The maxlen of a deque, -1 for None }
function PyDequeMaxLen(const V: TPickleValue): Integer;
{ Counter.most_common(): the indices into V.Keys, the highest count
  first; EPyCompareError where counts cannot be compared }
function PyMostCommon(const V: TPickleValue): TIntArray;
{ repr() of a class given as PickleGlobal, such as "<class 'list'>"; of
  another value its repr }
function PyClassRepr(const V: TPickleValue): string;
{ cls.__name__ of an object: the last part of its GlobalName }
function PyObjectClassName(const V: TPickleValue): string;

implementation

uses
  StringX, BigNum;

function CpSlice(const S: string; Count: Integer): string;
{ first Count codepoints of S }
var
  I, Cp, L, Taken: Integer;
begin
  { the loop below runs over UTF-8 characters, not over bytes }
  Result := '';
  Taken := 0;
  I := 1;
  while (I <= Length(S)) and (Taken < Count) do
  begin
    { local UTF-8 length }
    Cp := Byte(S[I]);
    { the first byte tells how many bytes the character has }
    if Cp < $80 then
      L := 1
    else if (Cp >= $C2) and (Cp <= $DF) then
      L := 2
    else if (Cp >= $E0) and (Cp <= $EF) then
      L := 3
    else if (Cp >= $F0) and (Cp <= $F4) then
      L := 4
    { not a valid first byte: count it as one character }
    else
      L := 1;
    { the text ends inside a character }
    if I + L - 1 > Length(S) then
      L := Length(S) - I + 1;
    Result := Result + Copy(S, I, L);
    Inc(I, L);
    Inc(Taken);
  end;
end;

{ the number of characters in S }
function CpLen(const S: string): Integer;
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

{ CountCp characters of S, from character StartCp on (counted from 0) }
function CpSub(const S: string; StartCp, CountCp: Integer): string;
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
    { inside the wanted part }
    if (K >= StartCp) and (K < StartCp + CountCp) then
      Result := Result + Copy(S, I, L);
    Inc(I, L);
    Inc(K);
  end;
end;

function CpTail(const S: string; J: Integer): string;
{ last J codepoints }
var
  Total: Integer;
begin
  { count from the start, as UTF-8 cannot be read backwards easily }
  Total := CpLen(S);
  Result := CpSub(S, Total - J, J);
end;

{ ---- recursive_repr ---- }

constructor TRecursiveRepr.Create(AUserFunction: TObjectReprFunc;
  const AFillValue: string);
begin
  inherited Create;
  FUserFunction := AUserFunction;
  FFillValue := AFillValue;
  InitCriticalSection(FLock);
end;

destructor TRecursiveRepr.Destroy;
begin
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

{ the place of (Obj, this thread), or -1; the lock must be held }
function TRecursiveRepr.IndexOfRunning(Obj: TObject): Integer;
begin
  { the last one is the most likely }
  Result := High(FRunning);
  while (Result >= 0) and not ((FRunning[Result].Obj = Obj) and
    (FRunning[Result].Thread = GetCurrentThreadId)) do
    Dec(Result);
end;

function TRecursiveRepr.Repr(Obj: TObject): string;
var
  I: Integer;
begin
  EnterCriticalSection(FLock);
  try
    if IndexOfRunning(Obj) >= 0 then
      Exit(FFillValue);
    SetLength(FRunning, Length(FRunning) + 1);
    FRunning[High(FRunning)].Obj := Obj;
    FRunning[High(FRunning)].Thread := GetCurrentThreadId;
  finally
    LeaveCriticalSection(FLock);
  end;
  { without the lock, so that other threads need not wait }
  try
    Result := FUserFunction(Obj);
  finally
    EnterCriticalSection(FLock);
    try
      { the last one takes the free place }
      I := IndexOfRunning(Obj);
      FRunning[I] := FRunning[High(FRunning)];
      SetLength(FRunning, High(FRunning));
    finally
      LeaveCriticalSection(FLock);
    end;
  end;
end;

{ ---- Repr ---- }

constructor TRepr.Create(AMaxLevel: Integer = 6;
  AMaxTuple: Integer = 6; AMaxList: Integer = 6;
  AMaxArray: Integer = 5; AMaxDict: Integer = 4;
  AMaxSet: Integer = 6; AMaxFrozenSet: Integer = 6;
  AMaxDeque: Integer = 6; AMaxString: Integer = 30;
  AMaxLong: Integer = 40; AMaxOther: Integer = 30;
  AFillValue: string = '...'; AIndent: string = '');
begin
  inherited Create;
  { the limits; everything beyond them is replaced by FillValue }
  Self.MaxLevel := AMaxLevel;
  Self.MaxTuple := AMaxTuple;
  Self.MaxList := AMaxList;
  Self.MaxArray := AMaxArray;
  Self.MaxDict := AMaxDict;
  Self.MaxSet := AMaxSet;
  Self.MaxFrozenSet := AMaxFrozenSet;
  Self.MaxDeque := AMaxDeque;
  Self.MaxString := AMaxString;
  Self.MaxLong := AMaxLong;
  Self.MaxOther := AMaxOther;
  Self.FillValue := AFillValue;
  { an empty indent text means no indent at all }
  if AIndent <> '' then
    IndentMode := imText
  else
    IndentMode := imNone;
  IndentText := AIndent;
  IndentInt := 0;
end;

{ indent by N blanks, the way Python takes an int }
procedure TRepr.SetIndentInt(N: Integer);
begin
  IndentMode := imInt;
  IndentInt := N;
end;

function PySliceTail(const S: string; J: Integer): string;
{ x[len(x)-j:] with Python's negative-index wrap }
var
  L, St: Integer;
begin
  L := CpLen(S);
  { a negative start counts from the end once more }
  St := L - J;
  if St < 0 then
    St := St + L;
  if St < 0 then
    St := 0;
  Result := CpSub(S, St, L - St);
end;

{ a JSON value, with the full depth }
function TRepr.Repr(const V: TJsonValue): string;
begin
  Result := Repr1(V, MaxLevel);
end;

{ _join: put the pieces on one line, or on a line each when indenting }
function JoinPieces(Self_: TRepr;
  const Pieces: TStringArray; Level: Integer): string;
var
  Indent: string;
  Sep: string;
  I, Reps: Integer;
begin
  if Self_.IndentMode = imNone then
  begin
    Result := '';
    for I := 0 to High(Pieces) do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + Pieces[I];
    end;
    Exit;
  end;
  if Length(Pieces) = 0 then
    Exit('');
  if Self_.IndentMode = imInt then
  begin
    { the same check and text as in Python }
    if Self_.IndentInt < 0 then
      raise EReprError.Create(Format(
        'Repr.indent cannot be negative int (was %d)',
        [Self_.IndentInt]));
    Indent := '';
    for I := 1 to Self_.IndentInt do
      Indent := Indent + ' ';
  end
  else
    Indent := Self_.IndentText;
  { the deeper the level, the more indents }
  Reps := Self_.MaxLevel - Level + 1;
  Sep := ',' + #10;
  for I := 1 to Reps do
    Sep := Sep + Indent;
  { sep.join(('', *pieces, '')) }
  Result := Sep;
  for I := 0 to High(Pieces) do
    Result := Result + Pieces[I] + Sep;
  { drop the line feed at the start and one indent at the end }
  { [1:-len(indent) or None] }
  Result := Copy(Result, 2, Length(Result) - 1);
  if Length(Indent) > 0 then
    Result := Copy(Result, 1, Length(Result) - Length(Indent));
end;

{ choose the routine by the type of the value }
function TRepr.Repr1(const V: TJsonValue; Level: Integer): string;
begin
  case V.Kind of
    jkArray: Result := ReprList(V, Level);
    jkObject: Result := ReprDict(V, Level);
    jkString: Result := ReprStr(V, Level);
    { whole numbers and floats have different limits }
    jkNumber:
      if V.IsInt then
        Result := ReprInt(V, Level)
      else
        Result := ReprInstance(V, Level);
  { True, False and None }
  else
    Result := ReprInstance(V, Level);
  end;
end;

function TRepr.ReprList(const V: TJsonValue;
  Level: Integer): string;
var
  N, Max, I, NewLevel: Integer;
  Pieces: TStringArray;
  S: string;
begin
  { a list, level by level }
  N := Length(V.Items);
  Max := MaxList;
  { deep enough: only show that there is something }
  if Level <= 0 then
    if N > 0 then
      Exit('[' + FillValue + ']');
  NewLevel := Level - 1;
  Pieces := nil;
  for I := 0 to N - 1 do
  begin
    if I >= Max then
      Break;
    SetLength(Pieces, Length(Pieces) + 1);
    Pieces[High(Pieces)] := Repr1(V.Items[I], NewLevel);
  end;
  { say that items were left out }
  if N > Max then
  begin
    SetLength(Pieces, Length(Pieces) + 1);
    Pieces[High(Pieces)] := FillValue;
  end;
  S := JoinPieces(Self, Pieces, Level);
  Result := '[' + S + ']';
end;

{ insertion sort; JSON objects are small }
procedure SortStrings(var A: TStringArray);
var
  I, J: Integer;
  Tmp: string;
begin
  for I := 1 to High(A) do
  begin
    Tmp := A[I];
    J := I - 1;
    while (J >= 0) and (A[J] > Tmp) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := Tmp;
  end;
end;

function TRepr.ReprDict(const V: TJsonValue;
  Level: Integer): string;
var
  N, I, J, NewLevel: Integer;
  Keys: TStringArray;
  Pieces: TStringArray;
  S, Key: string;
  Found: Boolean;
begin
  { a dictionary, with its keys in sorted order }
  N := Length(V.Keys);
  if N = 0 then
    Exit('{}');
  if Level <= 0 then
    Exit('{' + FillValue + '}');
  NewLevel := Level - 1;
  Keys := System.Copy(V.Keys);
  SortStrings(Keys);
  Pieces := nil;
  for I := 0 to N - 1 do
  begin
    if I >= MaxDict then
      Break;
    { find the value that belongs to this key }
    Key := Keys[I];
    Found := False;
    for J := 0 to High(V.Keys) do
      if V.Keys[J] = Key then
      begin
        SetLength(Pieces, Length(Pieces) + 1);
        Pieces[High(Pieces)] :=
          Repr1(JsonString(Key), NewLevel) + ': ' +
          Repr1(V.Values[J], NewLevel);
        Found := True;
        Break;
      end;
    if not Found then
      Raise EReprError.Create('dict key vanished');
  end;
  { say that keys were left out }
  if N > MaxDict then
  begin
    SetLength(Pieces, Length(Pieces) + 1);
    Pieces[High(Pieces)] := FillValue;
  end;
  S := JoinPieces(Self, Pieces, Level);
  Result := '{' + S + '}';
end;

{ keep the start and the end of S and put FillValue between them }
function TruncateMiddle(const S: string; Limit: Integer;
  const FillValue: string): string;
var
  I, J: Integer;
begin
  { the start gets half of the room, less three for the dots }
  I := (Limit - 3) div 2;
  if ((Limit - 3) mod 2) <> 0 then
    { Python // floors toward negative; (Limit-3)//2 for
      negative numerators also floors; FPC div truncates
      toward zero - adjust }
    if Limit - 3 < 0 then
      Dec(I);
  if I < 0 then
    I := 0;
  { the end gets the rest }
  J := Limit - 3 - I;
  if J < 0 then
    J := 0;
  Result := CpSlice(S, I) + FillValue + CpTail(S, J);
end;

function TRepr.ReprStr(const V: TJsonValue;
  Level: Integer): string;
var
  S: string;
  I, J: Integer;
begin
  { quote only as much as can be shown }
  S := PythonReprStr(CpSlice(V.StringValue, MaxString));
  { too long: quote a start and an end, then cut the quotes to size }
  if CpLen(S) > MaxString then
  begin
    I := (MaxString - 3) div 2;
    if ((MaxString - 3) mod 2) <> 0 then
      if MaxString - 3 < 0 then
        Dec(I);
    if I < 0 then
      I := 0;
    J := MaxString - 3 - I;
    if J < 0 then
      J := 0;
    S := PythonReprStr(CpSlice(V.StringValue, I) +
      PySliceTail(V.StringValue, J));
    S := CpSlice(S, I) + FillValue + CpTail(S, J);
  end;
  Result := S;
end;

function TRepr.ReprInt(const V: TJsonValue;
  Level: Integer): string;
var
  S: string;
begin
  { an integer has only ASCII digits, so Length is right }
  S := IntToStr(V.IntValue);
  if Length(S) > MaxLong then
    S := TruncateMiddle(S, MaxLong, FillValue);
  Result := S;
end;

function TRepr.ReprInstance(const V: TJsonValue;
  Level: Integer): string;
var
  S: string;
begin
  { anything else: the builtin repr, cut in the middle }
  S := PythonReprOf(V);
  if CpLen(S) > MaxOther then
    S := TruncateMiddle(S, MaxOther, FillValue);
  Result := S;
end;

function ReprOf(const V: TJsonValue): string;
var
  R: TRepr;
begin
  { the module function uses the default limits }
  R := TRepr.Create;
  try
    Result := R.Repr(V);
  finally
    R.Free;
  end;
end;

{ ---- full Python value model (TPickleValue) ----

  repr1 dispatches on type(x).__name__ exactly as CPython: list, tuple,
  dict, set, frozenset, str and int have repr_* methods; everything
  else (bool, float, None, bytes, bytearray, datetime, timedelta,
  timezone) goes through repr_instance, i.e. builtins.repr truncated
  to maxother. dict and set contents go through _possibly_sorted:
  sorted() if every comparison it makes succeeds, else the iteration
  order. sorted() is CPython 3.12's listsort (count_run + binarysort
  for fewer than 64 items), so even partial orders such as frozenset
  subsets and comparisons that fail part way give CPython's result. }

{ bool, int and float compare with each other }
function IsNumKind(K: TPickleKind): Boolean;
begin
  Result := K in [pkBool, pkInt, pkFloat];
end;

{ bytes and bytearray compare with each other }
function IsBytesKind(K: TPickleKind): Boolean;
begin
  Result := K in [pkBytes, pkByteArray];
end;

{ set and frozenset compare with each other }
function IsSetKind(K: TPickleKind): Boolean;
begin
  Result := K in [pkSet, pkFrozenSet];
end;

function NumBig(const V: TPickleValue): TBigNum;
begin
  { False is 0 and True is 1 }
  if V.Kind = pkBool then
    Result := BigFromInt64(Ord(V.BoolValue))
  else
    Result := V.IntValue;
end;

{ CPython's exact int/float comparison: -1, 0, 1, or 2 when F is NaN. }
function CompareBigFloat(const B: TBigNum; F: Double): Integer;
var
  T, Frac: Double;
  C: Integer;
begin
  { NaN is the only value that differs from itself }
  if F <> F then
    Exit(2);
  { infinity is above and below every integer }
  if F > 1.7976931348623157e308 then
    Exit(-1);
  if F < -1.7976931348623157e308 then
    Exit(1);
  { compare the whole part first, exactly }
  T := Int(F);
  C := BigCompare(B, BigFromDoubleExact(T));
  if C <> 0 then
    Exit(C);
  { the same whole part: the fraction decides }
  Frac := F - T;
  if Frac > 0 then
    Result := -1
  else if Frac < 0 then
    Result := 1
  else
    Result := 0;
end;

{ numeric comparison: -1, 0, 1, or 2 (unordered: NaN) }
function NumCompare(const A, B: TPickleValue): Integer;
begin
  if (A.Kind = pkFloat) and (B.Kind = pkFloat) then
  begin
    if (A.FloatValue <> A.FloatValue) or (B.FloatValue <> B.FloatValue) then
      Exit(2);
    if A.FloatValue < B.FloatValue then
      Result := -1
    else if A.FloatValue > B.FloatValue then
      Result := 1
    else
      Result := 0;
  end
  else if A.Kind = pkFloat then
  begin
    { the arguments are the other way round, so the result is as well }
    Result := CompareBigFloat(NumBig(B), A.FloatValue);
    if Result <> 2 then
      Result := -Result;
  end
  else if B.Kind = pkFloat then
    Result := CompareBigFloat(NumBig(A), B.FloatValue)
  else
    Result := BigCompare(NumBig(A), NumBig(B));
end;

{ like strings: the first different byte decides, then the length }
function BytesCompare(const A, B: TByteArray): Integer;
var
  I, N: Integer;
begin
  N := Length(A);
  if Length(B) < N then
    N := Length(B);
  for I := 0 to N - 1 do
    if A[I] <> B[I] then
      { 1 or -1 }
      Exit(Ord(A[I] > B[I]) * 2 - 1);
  if Length(A) < Length(B) then
    Result := -1
  else if Length(A) > Length(B) then
    Result := 1
  else
    Result := 0;
end;

function DtMicros(const V: TPickleValue): Int64;
{ microseconds since 0001-01-01 of the clock of the datetime }
var
  Y, M, Days: Int64;
const
  { days before each month in a normal year }
  Cum: array[1..12] of Integer =
    (0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334);
begin
  { the days of all full years, with their leap days }
  Y := V.DTYear - 1;
  Days := Y * 365 + Y div 4 - Y div 100 + Y div 400;
  M := V.DTMonth;
  Days := Days + Cum[M];
  { the leap day of this year }
  if (M > 2) and (((V.DTYear mod 4 = 0) and (V.DTYear mod 100 <> 0)) or
    (V.DTYear mod 400 = 0)) then
    Inc(Days);
  Days := Days + V.DTDay - 1;
  Result := ((Days * 24 + V.DTHour) * 60 + V.DTMinute) * 60 + V.DTSecond;
  Result := Result * 1000000 + V.DTMicro;
end;

function CompareInt64(A, B: Int64): Integer;
begin
  Result := Ord(A > B) - Ord(A < B);
end;

{ the clock of a time in seconds, less the seconds of its offset }
function UtcSeconds(const V: TPickleValue): Int64;
var
  Offset: TPickleValue;
begin
  Offset := Pickle.PickleTimedelta(0, 0, V.DTOffsetMicros);
  Result := (V.DTHour * 60 + V.DTMinute) * 60 + V.DTSecond -
    Offset.TDDays * 86400 - Offset.TDSeconds;
end;

function HasZoneInfo(const V: TPickleValue): Boolean;
begin
  Result := V.DTHasTZ and
    (V.DTZoneKind in [pzZoneInfo, pzZoneInfoNoCache]);
end;

{ compares two datetimes or two times }
function DtCompare(const A, B: TPickleValue;
  ForEquality: Boolean): Integer;
var
  ClockA, ClockB: TPickleValue;
begin
  if (HasZoneInfo(A) or HasZoneInfo(B)) and not (HasZoneInfo(A) and
    HasZoneInfo(B) and (A.DTZoneKind = B.DTZoneKind) and
    (A.DTZoneName = B.DTZoneName)) then
  begin
    if DateTimeCompareHook = nil then
      raise EPyCompareError.Create(
        'comparing with a ZoneInfo needs the unit DateTimePickle');
    Exit(DateTimeCompareHook(A, B, ForEquality));
  end;
  { with and without a time zone: never equal }
  if A.DTHasTZ <> B.DTHasTZ then
  begin
    if ForEquality then
      Exit(1);
    if A.Kind = pkTime then
      raise EPyCompareError.Create(
        'can''t compare offset-naive and offset-aware times');
    raise EPyCompareError.Create(
      'can''t compare offset-naive and offset-aware datetimes');
  end;
  ClockA := A;
  ClockB := B;
  if (not A.DTHasTZ) or (A.DTOffsetMicros = B.DTOffsetMicros) then
  begin
    { the same offset, which then does not matter }
    ClockA.DTOffsetMicros := 0;
    ClockB.DTOffsetMicros := 0;
  end;
  if A.Kind = pkTime then
  begin
    { Python leaves the microseconds of the offsets out here }
    Result := CompareInt64(UtcSeconds(ClockA), UtcSeconds(ClockB));
    if Result = 0 then
      Result := CompareInt64(A.DTMicro, B.DTMicro);
  end
  else
    Result := CompareInt64(DtMicros(ClockA) - ClockA.DTOffsetMicros,
      DtMicros(ClockB) - ClockB.DTOffsetMicros);
end;

function DateCompare(const A, B: TPickleValue): Integer;
begin
  Result := CompareInt64((A.DTYear * 16 + A.DTMonth) * 32 + A.DTDay,
    (B.DTYear * 16 + B.DTMonth) * 32 + B.DTDay);
end;

function DeltaCompare(const A, B: TPickleValue): Integer;
begin
  Result := CompareInt64(A.TDDays, B.TDDays);
  if Result = 0 then
    Result := CompareInt64(A.TDSeconds, B.TDSeconds);
  if Result = 0 then
    Result := CompareInt64(A.TDMicros, B.TDMicros);
end;

function PyEq(const A, B: TPickleValue): Boolean; forward;

function SetContains(const S, X: TPickleValue): Boolean;
var
  I: Integer;
begin
  { is X equal to one of the items? }
  for I := 0 to High(S.Items) do
    if PyEq(S.Items[I], X) then
      Exit(True);
  Result := False;
end;

function SetIsSubset(const A, B: TPickleValue): Boolean;
var
  I: Integer;
begin
  { is every item of A also in B? }
  for I := 0 to High(A.Items) do
    if not SetContains(B, A.Items[I]) then
      Exit(False);
  Result := True;
end;

{ Python ==, for the value kinds TPickleValue holds. }
function PyEq(const A, B: TPickleValue): Boolean;
var
  I, J: Integer;
  Found: Boolean;
begin
  if IsNumKind(A.Kind) and IsNumKind(B.Kind) then
    Exit(NumCompare(A, B) = 0);
  if IsBytesKind(A.Kind) and IsBytesKind(B.Kind) then
    Exit(BytesCompare(A.DataValue, B.DataValue) = 0);
  if IsSetKind(A.Kind) and IsSetKind(B.Kind) then
    { the same number of items, and all of A in B }
    Exit((Length(A.Items) = Length(B.Items)) and SetIsSubset(A, B));
  { values of different kinds are never equal }
  if A.Kind <> B.Kind then
    Exit(False);
  case A.Kind of
    pkNone: Result := True;
    pkStr: Result := A.StringValue = B.StringValue;
    pkList, pkTuple:
      begin
        if Length(A.Items) <> Length(B.Items) then
          Exit(False);
        for I := 0 to High(A.Items) do
          if not PyEq(A.Items[I], B.Items[I]) then
            Exit(False);
        Result := True;
      end;
    pkDict:
      begin
        if Length(A.Keys) <> Length(B.Keys) then
          Exit(False);
        { the order of the keys does not matter }
        for I := 0 to High(A.Keys) do
        begin
          Found := False;
          for J := 0 to High(B.Keys) do
            if PyEq(A.Keys[I], B.Keys[J]) then
            begin
              if not PyEq(A.DictValues[I], B.DictValues[J]) then
                Exit(False);
              Found := True;
              Break;
            end;
          if not Found then
            Exit(False);
        end;
        Result := True;
      end;
    pkDateTime, pkTime: Result := DtCompare(A, B, True) = 0;
    pkDate: Result := DateCompare(A, B) = 0;
    pkTimedelta: Result := DeltaCompare(A, B) = 0;
    pkTZOffset:
      if (A.DTZoneKind in [pzOffset, pzNamed]) and
        (B.DTZoneKind in [pzOffset, pzNamed]) then
        { the name does not count }
        Result := A.DTOffsetMicros = B.DTOffsetMicros
      else
        Result := (A.DTZoneKind = B.DTZoneKind) and
          (A.DTZoneName = B.DTZoneName);
    pkGlobal:
      Result := (A.GlobalModule = B.GlobalModule) and
        (A.GlobalName = B.GlobalName);
  else
    Result := False;
  end;
end;

{ the message of Python's TypeError }
procedure RaiseNoLt(const A, B: TPickleValue);
begin
  raise EPyCompareError.Create(Format(
    '''<'' not supported between instances of ''%s'' and ''%s''',
    [PickleTypeName(A), PickleTypeName(B)]));
end;

{ Python <, raising EPyCompareError where CPython raises TypeError. }
function PyLt(const A, B: TPickleValue): Boolean;
var
  I, N: Integer;
begin
  if IsNumKind(A.Kind) and IsNumKind(B.Kind) then
    Exit(NumCompare(A, B) = -1);
  if IsBytesKind(A.Kind) and IsBytesKind(B.Kind) then
    Exit(BytesCompare(A.DataValue, B.DataValue) < 0);
  if IsSetKind(A.Kind) and IsSetKind(B.Kind) then
    { for sets, less means a true subset }
    Exit((Length(A.Items) < Length(B.Items)) and SetIsSubset(A, B));
  if (A.Kind <> B.Kind) and (A.Kind in [pkDate, pkDateTime]) and
    (B.Kind in [pkDate, pkDateTime]) then
    raise EPyCompareError.Create(
      'can''t compare datetime.datetime to datetime.date');
  if A.Kind <> B.Kind then
    RaiseNoLt(A, B);
  case A.Kind of
    pkStr: Result := A.StringValue < B.StringValue;
    pkList, pkTuple:
      begin
        N := Length(A.Items);
        if Length(B.Items) < N then
          N := Length(B.Items);
        { the first pair that differs decides }
        for I := 0 to N - 1 do
          if not PyEq(A.Items[I], B.Items[I]) then
            Exit(PyLt(A.Items[I], B.Items[I]));
        { one is the beginning of the other }
        Result := Length(A.Items) < Length(B.Items);
      end;
    pkDateTime, pkTime: Result := DtCompare(A, B, False) < 0;
    pkDate: Result := DateCompare(A, B) < 0;
    pkTimedelta: Result := DeltaCompare(A, B) < 0;
  else
    RaiseNoLt(A, B);
    Result := False;
  end;
end;

{ CPython 3.12 sorted(): listsort's count_run then binarysort (the
  whole algorithm for fewer than 64 items; for longer inputs the same
  stable result whenever the order is total). }
function PyListSort(const Src: TPickleValueArray;
  Less: TPyLessFunc): TPickleValueArray;
var
  N, RunLen, I, L, R, P: Integer;
  Descending: Boolean;
  Pivot, Tmp: TPickleValue;
begin
  Result := System.Copy(Src);
  N := Length(Result);
  if N < 2 then
    Exit;
  { find the run at the start that is already in order }
  { count_run }
  RunLen := 2;
  if Less(Result[1], Result[0]) then
  begin
    Descending := True;
    { strictly falling, so that turning it round keeps equal items in order }
    while (RunLen < N) and Less(Result[RunLen], Result[RunLen - 1]) do
      Inc(RunLen);
  end
  else
  begin
    Descending := False;
    while (RunLen < N) and not Less(Result[RunLen], Result[RunLen - 1]) do
      Inc(RunLen);
  end;
  if Descending then
    for I := 0 to RunLen div 2 - 1 do
    begin
      Tmp := Result[I];
      Result[I] := Result[RunLen - 1 - I];
      Result[RunLen - 1 - I] := Tmp;
    end;
  { binarysort of the rest }
  for I := RunLen to N - 1 do
  { the place for this item is somewhere from L to R }
  begin
    L := 0;
    R := I;
    Pivot := Result[I];
    repeat
      P := L + ((R - L) shr 1);
      { equal items stay behind the ones already there }
      if Less(Pivot, Result[P]) then
        R := P
      else
        L := P + 1;
    until L >= R;
    { make room and put it in }
    for P := I downto L + 1 do
      Result[P] := Result[P - 1];
    Result[L] := Pivot;
  end;
end;

{ for callers outside of this unit }
function PyValueLt(const A, B: TPickleValue): Boolean;
begin
  Result := PyLt(A, B);
end;

function PyValueEq(const A, B: TPickleValue): Boolean;
begin
  Result := PyEq(A, B);
end;

{ the text of type(V) }
function PyTypeStr(const V: TPickleValue): string;
begin
  Result := '<class ''' + Pickle.PickleTypeName(V) + '''>';
end;

{ reprlib._possibly_sorted }
function PossiblySorted(const Src: TPickleValueArray): TPickleValueArray;
begin
  { a comparison that fails leaves the order as it was }
  try
    Result := PyListSort(Src, @PyLt);
  except
    on EPyCompareError do
      Result := System.Copy(Src);
  end;
end;

function PyBytesRepr(const D: TByteArray;
  IsByteArray: Boolean = False): string;
{ bytes_repr / bytearray_repr: the quote is " only when the data has a
  ' and no "; bytearray's repr escapes ' even inside "-quotes. }
var
  I: Integer;
  Q: Char;
  HasSingle, HasDouble: Boolean;
  B: Byte;
begin
  HasSingle := False;
  HasDouble := False;
  { which quotes are in the data? }
  for I := 0 to High(D) do
    if D[I] = Ord('''') then
      HasSingle := True
    else if D[I] = Ord('"') then
      HasDouble := True;
  if HasSingle and not HasDouble then
    Q := '"'
  else
    Q := '''';
  Result := 'b' + Q;
  for I := 0 to High(D) do
  begin
    B := D[I];
    { characters that need a backslash }
    if (Chr(B) = Q) or (B = Ord('\')) or
      (IsByteArray and (B = Ord(''''))) then
      Result := Result + '\' + Chr(B)
    else if B = 9 then
      Result := Result + '\t'
    else if B = 10 then
      Result := Result + '\n'
    else if B = 13 then
      Result := Result + '\r'
    { the other control characters and everything above ASCII }
    else if (B < 32) or (B >= 127) then
      Result := Result + '\x' + LowerCase(IntToHex(B, 2))
    else
      Result := Result + Chr(B);
  end;
  Result := Result + Q;
end;

{ repr() of the zone of a value }
function ZoneRepr(const V: TPickleValue): string;
begin
  case V.DTZoneKind of
    pzZoneInfo, pzZoneInfoNoCache:
      Exit('zoneinfo.ZoneInfo(key=' +
        StringX.PythonReprStr(V.DTZoneName) + ')');
    pzOffset:
      { no offset has a name of its own }
      if V.DTOffsetMicros = 0 then
        Exit('datetime.timezone.utc');
  end;
  Result := 'datetime.timezone(' + Pickle.PickleTimedeltaRepr(
    Pickle.PickleTimedelta(0, 0, V.DTOffsetMicros));
  if V.DTZoneKind = pzNamed then
    Result := Result + ', ' + StringX.PythonReprStr(V.DTZoneName);
  Result := Result + ')';
end;

function PyBuiltinRepr(const V: TPickleValue): string; forward;

{ the items with commas between them }
function JoinReprs(const Items: TPickleValueArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Items) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PyBuiltinRepr(Items[I]);
  end;
end;

{ ---- the other collection types ---- }

{ an object: GlobalModule holds the kind, GlobalName the class name }
function MakeObject(const Kind, ClassName: string): TPickleValue;
begin
  Result := Pickle.PickleNone;
  Result.Kind := pkObject;
  Result.GlobalModule := Kind;
  Result.GlobalName := ClassName;
end;

{ an object with keys and values }
function DictObject(const Kind, ClassName: string;
  const D: TPickleValue): TPickleValue;
begin
  Result := MakeObject(Kind, ClassName);
  Result.Keys := Copy(D.Keys);
  Result.DictValues := Copy(D.DictValues);
end;

{ an object that wraps one other value }
function DataObject(const Kind, ClassName: string;
  const Data: TPickleValue): TPickleValue;
begin
  Result := MakeObject(Kind, ClassName);
  SetLength(Result.Items, 1);
  Result.Items[0] := Data;
end;

{ an object with named fields }
function FieldsObject(const Kind, ClassName: string;
  const Names: array of string;
  const Values: array of TPickleValue): TPickleValue;
var
  I: Integer;
begin
  Result := MakeObject(Kind, ClassName);
  SetLength(Result.Keys, Length(Names));
  SetLength(Result.DictValues, Length(Names));
  for I := 0 to High(Names) do
  begin
    Result.Keys[I] := Pickle.PickleStr(Names[I]);
    Result.DictValues[I] := Values[I];
  end;
end;

function PyOrderedDict(const D: TPickleValue;
  const ClassName: string): TPickleValue;
begin
  Result := DictObject(OBJ_ORDEREDDICT, ClassName, D);
end;

function PyDefaultDict(const Factory, D: TPickleValue;
  const ClassName: string): TPickleValue;
begin
  Result := DictObject(OBJ_DEFAULTDICT, ClassName, D);
  { the factory is the only item }
  SetLength(Result.Items, 1);
  Result.Items[0] := Factory;
end;

function PyCounter(const D: TPickleValue;
  const ClassName: string): TPickleValue;
begin
  Result := DictObject(OBJ_COUNTER, ClassName, D);
end;

function PyChainMap(const Maps: array of TPickleValue;
  const ClassName: string): TPickleValue;
var
  I: Integer;
begin
  Result := MakeObject(OBJ_CHAINMAP, ClassName);
  SetLength(Result.Items, Length(Maps));
  for I := 0 to High(Maps) do
    Result.Items[I] := Maps[I];
  { always at least one map }
  if Length(Maps) = 0 then
  begin
    SetLength(Result.Items, 1);
    Result.Items[0] := Pickle.PickleDict;
  end;
end;

function PyDeque(const Items: array of TPickleValue; MaxLen: Integer;
  const ClassName: string): TPickleValue;
var
  I, First: Integer;
begin
  Result := MakeObject(OBJ_DEQUE, ClassName);
  { a full deque drops items from the other end }
  First := 0;
  if (MaxLen >= 0) and (Length(Items) > MaxLen) then
    First := Length(Items) - MaxLen;
  SetLength(Result.Items, Length(Items) - First);
  for I := First to High(Items) do
    Result.Items[I - First] := Items[I];
  { the largest length is kept as the only dictionary value }
  SetLength(Result.DictValues, 1);
  Result.DictValues[0] := Pickle.PickleInt(MaxLen);
end;

function PyDequeMaxLen(const V: TPickleValue): Integer;
begin
  Result := Integer(BigToInt64(V.DictValues[0].IntValue));
end;

function PyUserDict(const Data: TPickleValue): TPickleValue;
begin
  Result := DataObject(OBJ_USERDICT, 'UserDict', Data);
end;

function PyUserList(const Data: TPickleValue): TPickleValue;
begin
  Result := DataObject(OBJ_USERLIST, 'UserList', Data);
end;

function PyUserString(const Data: string): TPickleValue;
begin
  Result := DataObject(OBJ_USERSTRING, 'UserString', Pickle.PickleStr(Data));
end;

function PySimpleNamespace(const Names: array of string;
  const Values: array of TPickleValue;
  const ClassName: string): TPickleValue;
begin
  Result := FieldsObject(OBJ_NAMESPACE, ClassName, Names, Values);
  if ClassName = '' then
    { without a name of its own it is Python's class }
    Result.GlobalName := 'SimpleNamespace';
end;

function PyMappingProxy(const Mapping: TPickleValue): TPickleValue;
begin
  Result := DataObject(OBJ_MAPPINGPROXY, 'mappingproxy', Mapping);
end;

function PyDataclass(const QualName: string; const Names: array of string;
  const Values: array of TPickleValue): TPickleValue;
begin
  Result := FieldsObject(OBJ_DATACLASS, QualName, Names, Values);
end;

function PyArray(TypeCode: Char;
  const Items: array of TPickleValue): TPickleValue;
var
  I: Integer;
begin
  Result := MakeObject(OBJ_ARRAY, 'array');
  { the type code is the string value of the object }
  Result.StringValue := TypeCode;
  SetLength(Result.Items, Length(Items));
  for I := 0 to High(Items) do
    Result.Items[I] := Items[I];
end;

function PyObjectClassName(const V: TPickleValue): string;
begin
  { the last part of a qualified name }
  Result := Copy(V.GlobalName, LastDelimiter('.', V.GlobalName) + 1, MaxInt);
end;

function CountLt(const A, B: TPickleValue): Boolean;
begin
  { only the counts are compared }
  Result := PyLt(A.Items[0], B.Items[0]);
end;

function PyMostCommon(const V: TPickleValue): TIntArray;
var
  Pairs, Sorted: TPickleValueArray;
  I, N: Integer;
begin
  { sorted(..., reverse=True) keeps the order of equal counts: the list is
    reversed before and after }
  N := Length(V.Keys);
  Pairs := nil;
  SetLength(Pairs, N);
  for I := 0 to N - 1 do
  begin
    { a pair of the count and the old place }
    Pairs[N - 1 - I] := Pickle.PickleTuple;
    Pickle.PickleListAppend(Pairs[N - 1 - I], V.DictValues[I]);
    Pickle.PickleListAppend(Pairs[N - 1 - I], Pickle.PickleInt(I));
  end;
  { stable, so equal counts keep their order }
  Sorted := PyListSort(Pairs, @CountLt);
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
    Result[I] := Integer(BigToInt64(Sorted[N - 1 - I].Items[1].IntValue));
end;

{ repr() of a class }
function PyClassRepr(const V: TPickleValue): string;
begin
  { a factory such as None is not a class }
  if V.Kind <> pkGlobal then
    Exit(PyBuiltinRepr(V));
  Result := V.GlobalName;
  { names from builtins stand alone }
  if (V.GlobalModule <> 'builtins') and (V.GlobalModule <> '__builtin__') then
    Result := V.GlobalModule + '.' + Result;
  Result := '<class ''' + Result + '''>';
end;

function DictText(const V: TPickleValue): string;
var
  D: TPickleValue;
begin
  { the content as a plain dictionary }
  D := Pickle.PickleDict;
  D.Keys := V.Keys;
  D.DictValues := V.DictValues;
  Result := PyBuiltinRepr(D);
end;

function CounterRepr(const V: TPickleValue): string;
var
  Order: TIntArray;
  D: TPickleValue;
  I: Integer;
begin
  { used as it is when the counts cannot be sorted }
  D := Pickle.PickleDict;
  D.Keys := V.Keys;
  D.DictValues := V.DictValues;
  try
    Order := PyMostCommon(V);
    D.Keys := Copy(V.Keys);
    D.DictValues := Copy(V.DictValues);
    for I := 0 to High(Order) do
    begin
      D.Keys[I] := V.Keys[Order[I]];
      D.DictValues[I] := V.DictValues[Order[I]];
    end;
  except
    { handle case where values are not orderable }
    on EPyCompareError do ;
  end;
  Result := PyBuiltinRepr(D);
end;

function FieldsRepr(const V: TPickleValue): string;
var
  I: Integer;
begin
  { name=value, separated by commas }
  Result := '';
  for I := 0 to High(V.Keys) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + V.Keys[I].StringValue + '=' +
      PyBuiltinRepr(V.DictValues[I]);
  end;
end;

function ObjectRepr(const V: TPickleValue): string;
var
  Name, Kind, Text: string;
  I: Integer;
begin
  Name := PyObjectClassName(V);
  Kind := V.GlobalModule;
  { an empty one has no brackets for the content }
  if (Kind = OBJ_ORDEREDDICT) or (Kind = OBJ_COUNTER) then
  begin
    if Length(V.Keys) = 0 then
      Result := Name + '()'
    else if Kind = OBJ_COUNTER then
      Result := Name + '(' + CounterRepr(V) + ')'
    else
      Result := Name + '(' + DictText(V) + ')';
  end
  else if Kind = OBJ_DEFAULTDICT then
    Result := Name + '(' + PyClassRepr(V.Items[0]) + ', ' + DictText(V) + ')'
  else if Kind = OBJ_CHAINMAP then
    Result := Name + '(' + JoinReprs(V.Items) + ')'
  else if Kind = OBJ_DEQUE then
  begin
    Result := Name + '([' + JoinReprs(V.Items) + ']';
    if PyDequeMaxLen(V) >= 0 then
      Result := Result + ', maxlen=' + IntToStr(PyDequeMaxLen(V));
    Result := Result + ')';
  end
  else if Kind = OBJ_NAMESPACE then
  begin
    { the repr uses the short name for the class itself }
    if Name = 'SimpleNamespace' then
      Name := 'namespace';
    Result := Name + '(' + FieldsRepr(V) + ')';
  end
  else if Kind = OBJ_DATACLASS then
    Result := V.GlobalName + '(' + FieldsRepr(V) + ')'
  else if Kind = OBJ_MAPPINGPROXY then
    Result := 'mappingproxy(' + PyBuiltinRepr(V.Items[0]) + ')'
  else if Kind = OBJ_ARRAY then
  begin
    Result := 'array(''' + V.StringValue + '''';
    if Length(V.Items) > 0 then
    begin
      Result := Result + ', ';
      { an array of characters is shown as one string }
      if V.StringValue = 'u' then
      begin
        Text := '';
        for I := 0 to High(V.Items) do
          Text := Text + V.Items[I].StringValue;
        Result := Result + PythonReprStr(Text);
      end
      else
        Result := Result + '[' + JoinReprs(V.Items) + ']';
    end;
    Result := Result + ')';
  end
  else
    { UserDict, UserList and UserString }
    Result := PyBuiltinRepr(V.Items[0]);
end;

{ builtins.repr }
function PyBuiltinRepr(const V: TPickleValue): string;
var
  I: Integer;
begin
  case V.Kind of
    pkList: Result := '[' + JoinReprs(V.Items) + ']';
    pkTuple:
      { one item needs a comma to be a tuple }
      if Length(V.Items) = 1 then
        Result := '(' + JoinReprs(V.Items) + ',)'
      else
        Result := '(' + JoinReprs(V.Items) + ')';
    pkSet:
      { the empty set has no literal }
      if Length(V.Items) = 0 then
        Result := 'set()'
      else
        Result := '{' + JoinReprs(V.Items) + '}';
    pkFrozenSet:
      if Length(V.Items) = 0 then
        Result := 'frozenset()'
      else
        Result := 'frozenset({' + JoinReprs(V.Items) + '})';
    pkDict:
      begin
        Result := '{';
        for I := 0 to High(V.Keys) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + PyBuiltinRepr(V.Keys[I]) + ': ' +
            PyBuiltinRepr(V.DictValues[I]);
        end;
        Result := Result + '}';
      end;
    pkNone: Result := 'None';
    pkBool:
      if V.BoolValue then
        Result := 'True'
      else
        Result := 'False';
    pkInt: Result := BigToString(V.IntValue);
    pkFloat: Result := PythonFloatRepr(V.FloatValue);
    pkStr: Result := PythonReprStr(V.StringValue);
    pkBytes: Result := PyBytesRepr(V.DataValue);
    pkByteArray: Result := 'bytearray(' + PyBytesRepr(V.DataValue, True) + ')';
    pkTimedelta: Result := Pickle.PickleTimedeltaRepr(V);
    pkTZOffset: Result := ZoneRepr(V);
    pkObject: Result := ObjectRepr(V);
    pkDate:
      Result := Format('datetime.date(%d, %d, %d)',
        [V.DTYear, V.DTMonth, V.DTDay]);
    pkDateTime, pkTime:
      begin
        if V.Kind = pkTime then
          Result := Format('datetime.time(%d, %d', [V.DTHour, V.DTMinute])
        else
          Result := Format('datetime.datetime(%d, %d, %d, %d, %d',
            [V.DTYear, V.DTMonth, V.DTDay, V.DTHour, V.DTMinute]);
        { seconds are shown only when they or the microseconds are not zero }
        if V.DTMicro <> 0 then
          Result := Result + Format(', %d, %d', [V.DTSecond, V.DTMicro])
        else if V.DTSecond <> 0 then
          Result := Result + Format(', %d', [V.DTSecond]);
        if (V.DTFold <> 0) and (V.Kind = pkDateTime) then
          Result := Result + ', fold=1';
        if V.DTHasTZ then
          Result := Result + ', tzinfo=' + ZoneRepr(V);
        { a time has the fold after the zone }
        if (V.DTFold <> 0) and (V.Kind = pkTime) then
          Result := Result + ', fold=1';
        Result := Result + ')';
      end;
  else
    raise EReprError.Create('repr of a ' + PickleTypeName(V) +
      ' value is not available');
  end;
end;

function TRepr.Repr(const V: TPickleValue): string;
begin
  Result := Repr1(V, MaxLevel);
end;

function TruncMiddleCp(const S: string; Limit: Integer;
  const FillValue: string): string;
{ s[:i] + fillvalue + s[len(s)-j:] with CPython's i and j }
var
  I, J: Integer;
begin
  { Python rounds down, also below zero }
  I := Limit - 3;
  if I < 0 then
    I := (I - 1) div 2
  else
    I := I div 2;
  if I < 0 then
    I := 0;
  J := Limit - 3 - I;
  if J < 0 then
    J := 0;
  { the start, the fill value and the end }
  Result := CpSlice(S, I) + FillValue + CpTail(S, J);
end;

function ReprIterable(Self_: TRepr; const Items: TPickleValueArray;
  Level: Integer; const Left, Right: string; MaxIter: Integer;
  const Trail: string): string;
var
  N, I: Integer;
  Pieces: TStringArray;
  S, R: string;
begin
  { the common part of all types with items }
  N := Length(Items);
  R := Right;
  { deep enough: only show that there is something }
  if (Level <= 0) and (N > 0) then
    S := Self_.FillValue
  else
  begin
    Pieces := nil;
    for I := 0 to N - 1 do
    begin
      if I >= MaxIter then
        Break;
      SetLength(Pieces, Length(Pieces) + 1);
      Pieces[High(Pieces)] := Self_.Repr1(Items[I], Level - 1);
    end;
    if N > MaxIter then
    begin
      SetLength(Pieces, Length(Pieces) + 1);
      Pieces[High(Pieces)] := Self_.FillValue;
    end;
    S := JoinPieces(Self_, Pieces, Level);
    { the comma of a tuple with one item }
    if (N = 1) and (Trail <> '') and (Self_.IndentMode = imNone) then
      R := Trail + R;
  end;
  Result := Left + S + R;
end;

function TRepr.Repr1(const V: TPickleValue; Level: Integer): string;
var
  S: string;
  Keys, Sorted: TPickleValueArray;
  Pieces: TStringArray;
  I, J, N: Integer;
begin
  case V.Kind of
    pkList:
      Result := ReprIterable(Self, V.Items, Level, '[', ']', MaxList, '');
    pkTuple:
      Result := ReprIterable(Self, V.Items, Level, '(', ')', MaxTuple, ',');
    pkSet:
      { empty sets come first, as they have no braces }
      if Length(V.Items) = 0 then
        Result := 'set()'
      else
        Result := ReprIterable(Self, PossiblySorted(V.Items), Level,
          '{', '}', MaxSet, '');
    pkFrozenSet:
      if Length(V.Items) = 0 then
        Result := 'frozenset()'
      else
        Result := ReprIterable(Self, PossiblySorted(V.Items), Level,
          'frozenset({', '})', MaxFrozenSet, '');
    pkDict:
      begin
        N := Length(V.Keys);
        if N = 0 then
          Exit('{}');
        if Level <= 0 then
          Exit('{' + FillValue + '}');
        Keys := V.Keys;
        Sorted := PossiblySorted(Keys);
        Pieces := nil;
        for I := 0 to N - 1 do
        begin
          if I >= MaxDict then
            Break;
          { x[key]: the stored key equal to this one }
          for J := 0 to High(V.Keys) do
            if PyEq(V.Keys[J], Sorted[I]) then
              Break;
          SetLength(Pieces, Length(Pieces) + 1);
          Pieces[High(Pieces)] := Repr1(Sorted[I], Level - 1) + ': ' +
            Repr1(V.DictValues[J], Level - 1);
        end;
        if N > MaxDict then
        begin
          SetLength(Pieces, Length(Pieces) + 1);
          Pieces[High(Pieces)] := FillValue;
        end;
        Result := '{' + JoinPieces(Self, Pieces, Level) + '}';
      end;
    pkStr:
      begin
        { as in ReprStr: a start and an end, quoted and cut to size }
        S := PythonReprStr(CpSlice(V.StringValue, MaxString));
        if CpLen(S) > MaxString then
        begin
          I := MaxString - 3;
          if I < 0 then
            I := (I - 1) div 2
          else
            I := I div 2;
          if I < 0 then
            I := 0;
          J := MaxString - 3 - I;
          if J < 0 then
            J := 0;
          S := PythonReprStr(CpSlice(V.StringValue, I) +
            PySliceTail(V.StringValue, J));
          S := CpSlice(S, I) + FillValue + CpTail(S, J);
        end;
        Result := S;
      end;
    pkInt:
      begin
        { numbers of any size }
        S := BigToString(V.IntValue);
        if Length(S) > MaxLong then
          S := TruncMiddleCp(S, MaxLong, FillValue);
        Result := S;
      end;
  else
    begin
      { repr1 goes by the name of the class, so not for a subclass }
      if (V.Kind = pkObject) and (V.GlobalModule = OBJ_DEQUE) and
        (V.GlobalName = 'deque') then
        Exit(ReprIterable(Self, V.Items, Level, 'deque([', '])', MaxDeque,
          ''));
      if (V.Kind = pkObject) and (V.GlobalModule = OBJ_ARRAY) then
      begin
        if Length(V.Items) = 0 then
          Exit('array(''' + V.StringValue + ''')');
        Exit(ReprIterable(Self, V.Items, Level,
          'array(''' + V.StringValue + ''', [', '])', MaxArray, ''));
      end;
      S := PyBuiltinRepr(V);
      if CpLen(S) > MaxOther then
        S := TruncMiddleCp(S, MaxOther, FillValue);
      Result := S;
    end;
  end;
end;

function PyValueRepr(const V: TPickleValue): string;
begin
  Result := PyBuiltinRepr(V);
end;

function ReprOf(const V: TPickleValue): string;
var
  R: TRepr;
begin
  R := TRepr.Create;
  try
    Result := R.Repr(V);
  finally
    R.Free;
  end;
end;


end.
