program test_CollectionsX;

{ Console test runner for the CollectionsX unit.
  Golden values were generated from real CPython 3.12 (collections) on
  2026-12-06, plus 4005 steps on deques of strings and ints in
  deque_goldens.inc (src/deque_goldens.py). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, HashMap, PyTypes, PyErrors, PyStr, IterUtils,
  CollectionsX, FormatX;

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

procedure CheckDoubles(const Expected: array of Double;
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

procedure CheckStrings(const Expected: array of string;
  const Actual: TStringArray; const What: string);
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

var
  EMsg: string;
  CaughtFlag: Boolean;

procedure CheckStrEq(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

procedure ResetCatch;
begin
  EMsg := '';
  CaughtFlag := False;
end;

function StrFactory: string;
begin
  Result := 'SF';
end;

function FortyTwo: Double;
begin
  Result := 42;
end;

{ ---- TPyDeque: the sessions of src/deque_goldens.py ---- }

{$I deque_goldens.inc}

type
  { the deques d and e of a session, and the iterator of d }
  generic TDequeSession<T> = class
  public type
    TDequeT = specialize TPyDeque<T>;
    TParse = function(const S: string): T;
  private
    FD, FE: TDequeT;
    FIter: specialize IPyIterator<T>;
    FParse: TParse;
    function ReprOf(const V: T): string;
    function ReprAndFree(D: TDequeT): string;
    function Apply(const F: TStringArray): string;
  public
    constructor Create(Parse: TParse);
    destructor Destroy; override;
    { the step's result, or its exception, and the repr of d }
    function Step(const F: TStringArray): string;
  end;

function BoolRepr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

constructor TDequeSession.Create(Parse: TParse);
begin
  inherited Create;
  FParse := Parse;
end;

destructor TDequeSession.Destroy;
begin
  FIter := nil;
  FD.Free;
  FE.Free;
  inherited Destroy;
end;

function TDequeSession.ReprOf(const V: T): string;
begin
  Result := ValueRepr(TypeInfo(T), @V);
end;

function TDequeSession.ReprAndFree(D: TDequeT): string;
begin
  Result := D.Repr;
  D.Free;
end;

function TDequeSession.Apply(const F: TStringArray): string;
var
  Values: specialize TArray<T>;
  I, First: Integer;
  MaxLen: SizeInt;
  D: TDequeT;
begin
  Result := '';
  case F[0] of
    'ds', 'es', 'di', 'ei': First := 2;
    'extend', 'extendleft': First := 1;
  else
    First := Length(F);
  end;
  Values := nil;
  SetLength(Values, Length(F) - First);
  for I := First to High(F) do
    Values[I - First] := FParse(F[I]);
  case F[0] of
    'ds', 'es', 'di', 'ei':
      begin
        if F[1] = 'N' then
          MaxLen := DequeUnbounded
        else
          MaxLen := StrToInt(F[1]);
        D := TDequeT.Create(Values, MaxLen);
        if F[0][1] = 'd' then
        begin
          FIter := nil;
          FD.Free;
          FD := D;
        end
        else
        begin
          FE.Free;
          FE := D;
        end;
      end;
    'append': FD.Append(FParse(F[1]));
    'appendleft': FD.AppendLeft(FParse(F[1]));
    'pop': Result := ReprOf(FD.Pop);
    'popleft': Result := ReprOf(FD.PopLeft);
    'extend': FD.Extend(Values);
    'extendleft': FD.ExtendLeft(Values);
    'extend_e': FD.Extend(FE);
    'extend_self': FD.Extend(FD);
    'rotate': FD.Rotate(StrToInt(F[1]));
    'reverse': FD.Reverse;
    'insert': FD.Insert(StrToInt(F[1]), FParse(F[2]));
    'remove': FD.Remove(FParse(F[1]));
    'index': Result := IntToStr(FD.Index(FParse(F[1])));
    'index3': Result := IntToStr(FD.Index(FParse(F[1]), StrToInt(F[2]),
      StrToInt(F[3])));
    'count': Result := IntToStr(FD.Count(FParse(F[1])));
    'in': Result := BoolRepr(FD.Contains(FParse(F[1])));
    'get': Result := ReprOf(FD[StrToInt(F[1])]);
    'set': FD[StrToInt(F[1])] := FParse(F[2]);
    'del': FD.Delete(StrToInt(F[1]));
    'mul': Result := ReprAndFree(FD.Mul(StrToInt(F[1])));
    'imul':
      if FD.Len < 60 then
        FD.IMul(StrToInt(F[1]));
    'add': Result := ReprAndFree(FD.Add(FE));
    'compare': Result := '[' + BoolRepr(FD.Eq(FE)) + ', ' +
      BoolRepr(not FD.Eq(FE)) + ', ' + BoolRepr(FD.Lt(FE)) + ', ' +
      BoolRepr(FD.Le(FE)) + ', ' + BoolRepr(FD.Gt(FE)) + ', ' +
      BoolRepr(FD.Ge(FE)) + ']';
    'iter': FIter := FD.Iter;
    'reversed': FIter := FD.Reversed;
    'next':
      if FIter.MoveNext then
        Result := ReprOf(FIter.Current)
      else
        Result := 'StopIteration';
    'copy': Result := ReprAndFree(FD.Copy);
    'clear': FD.Clear;
  else
    Result := 'unknown step ' + F[0];
  end;
end;

function TDequeSession.Step(const F: TStringArray): string;
begin
  try
    Result := Apply(F);
  except
    on E: EPyError do
      Result := E.PyName + ': ' + E.Message;
  end;
  Result := Result + ' ' + FD.Repr;
end;

function ParseStr(const S: string): string;
begin
  Result := S;
end;

function ParseInt(const S: string): Int64;
begin
  Result := StrToInt64(S);
end;

{ S split at the bytes #1, keeping empty parts }
function SplitFields(const S: string): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = #1) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

procedure TestDequeGoldens;
type
  TStrSession = specialize TDequeSession<string>;
  TIntSession = specialize TDequeSession<Int64>;
var
  Strs: TStrSession;
  Ints: TIntSession;
  UseInts: Boolean;
  F: TStringArray;
  I: Integer;
  Got: string;
begin
  Strs := TStrSession.Create(@ParseStr);
  Ints := TIntSession.Create(@ParseInt);
  UseInts := False;
  for I := 0 to DequeGoldenCount - 1 do
  begin
    F := SplitFields(DequeGoldenOps[I]);
    if (F[0] = 'ds') or (F[0] = 'di') then
      UseInts := F[0] = 'di';
    if UseInts then
      Got := Ints.Step(F)
    else
      Got := Strs.Step(F);
    Check(Got = DequeGoldenExpected[I], 'deque golden ' + IntToStr(I) +
      ' ' + StringReplace(DequeGoldenOps[I], #1, ' ', [rfReplaceAll]) +
      ': ' + Got + ' <> ' + DequeGoldenExpected[I]);
  end;
  Strs.Free;
  Ints.Free;
end;

{ ---- TPyDeque with other element types ---- }

type
  TPoint = record
    Name: string;
    X: Integer;
  end;
  TPointDeque = specialize TPyDeque<TPoint>;
  TFloatDeque = specialize TPyDeque<Double>;

function PointOf(const Name: string; X: Integer): TPoint;
begin
  Result.Name := Name;
  Result.X := X;
end;

function SamePoint(const A, B: TPoint): Boolean;
begin
  Result := (A.Name = B.Name) and (A.X = B.X);
end;

function ComparePoints(const A, B: TPoint): Integer;
begin
  Result := A.X - B.X;
end;

function PointRepr(const P: TPoint): string;
begin
  Result := P.Name + '@' + IntToStr(P.X);
end;

procedure TestDequeTypes;
var
  Points, More: TPointDeque;
  Objs: TObjDeque;
  Floats: TFloatDeque;
  A, B: TObject;
  Msg, S: string;
  P: TPoint;
  I: Integer;
begin
  { records, with functions of their own }
  Points := TPointDeque.Create([PointOf('p', 1), PointOf('q', 2)], 3);
  Msg := '';
  try
    Points.Index(PointOf('q', 2));
  except
    on E: EPyTypeError do
      Msg := E.Message;
  end;
  Check(Msg = 'this type needs a function that compares it',
    'deque of records without OnEqual');
  Check(Points.Repr = 'deque([<TPoint>, <TPoint>], maxlen=3)',
    'deque of records without OnRepr');
  Points.OnEqual := @SamePoint;
  Points.OnCompare := @ComparePoints;
  Points.OnRepr := @PointRepr;
  Check(Points.Index(PointOf('q', 2)) = 1, 'deque of records: index');
  More := Points.Copy;
  More.Append(PointOf('r', 3));
  More.Append(PointOf('s', 4));
  Check(More.Repr = 'deque([q@2, r@3, s@4], maxlen=3)',
    'deque of records: a copy keeps the functions');
  Check(Points.Lt(More) and More.Gt(Points), 'deque of records: <');
  S := '';
  for P in More do
    S := S + P.Name;
  Check(S = 'qrs', 'deque of records: for ... in');
  { an item of the deque as the argument, while the deque grows }
  for I := 1 to 20 do
    Points.Append(Points[0]);
  Check(Points.Repr = 'deque([q@2, p@1, p@1], maxlen=3)',
    'append of an own item');
  More.Free;
  Points.Free;

  { objects: compared as objects, and not freed }
  A := TObject.Create;
  B := TObject.Create;
  Objs := TObjDeque.Create([A, B, nil, A]);
  Check(Objs.Count(A) = 2, 'deque of objects: count');
  Objs.Remove(A);
  Check((Objs.Len = 3) and (Objs[0] = B) and (Objs[2] = A),
    'deque of objects: remove');
  Check(Objs.Repr = 'deque([TObject, None, TObject])',
    'deque of objects: repr');
  { deques as items: by their items, and one that contains itself }
  More := TPointDeque.Create;
  Points := TPointDeque.Create;
  Check(More.Equals(Points) and not More.Equals(A), 'Equals of deques');
  Points.Free;
  Objs.Clear;
  Objs.Append(More);
  Objs.Append(Objs);
  Check(Objs.ToString = 'deque([deque([]), [...]])',
    'deque in itself: repr');
  Msg := '';
  try
    Objs.GetHashCode;
  except
    on E: EPyTypeError do
      Msg := E.Message;
  end;
  Check(Msg = 'unhashable type: ''collections.deque''', 'hash of a deque');
  More.Free;
  Objs.Free;
  A.Free;
  B.Free;

  { from an iterator of itertools, and floats }
  Floats := TFloatDeque.Create(TFloatIterTools.Islice(CountFloat(0.5), 4),
    2);
  Check(Floats.Repr = 'deque([2.5, 3.5], maxlen=2)',
    'deque of an iterator');
  Floats.Append(Math.NaN);
  Check(Floats.Count(Floats[1]) = 0, 'nan is not equal to itself');
  Check(Floats.Repr = 'deque([3.5, nan], maxlen=2)', 'deque of floats');
  Floats.Free;
end;

{ namedtuples with values of every kind; the answers are from CPython
  3.12.13 }
procedure TestNamedValues;
var
  Point, Node: TNamedTupleType;
  P, N, M: TNamedTuple;
  Names: TStringArray;
  Values, Defaults: TNamedValueArray;
  Plain, V: TNamedValue;

  function LessText(const A, B: TNamedValue): string;
  begin
    try
      Result := BoolToStr(CollectionsX.NamedValueLess(A, B), 'True', 'False');
    except
      on E: ECollectionsError do
        Result := E.Message;
    end;
  end;

begin
  Point := CollectionsX.NamedTupleTypeOf('P', ['x', 'y'], nil, False);
  Defaults := nil;
  SetLength(Defaults, 1);
  Defaults[0] := NamedNone;
  Node := CollectionsX.NamedTupleTypeOf('N', ['p', 'q'], Defaults, False);
  P := CollectionsX.NamedTupleNew(Point, [CollectionsX.NamedInt(1),
    CollectionsX.NamedFloat(2.5)]);
  Plain := CollectionsX.NamedPlainTuple([CollectionsX.NamedInt(1),
    CollectionsX.NamedString('a'),
    CollectionsX.NamedBool(True)]);
  N := CollectionsX.NamedTupleNew(Node, [CollectionsX.NamedNested(P), Plain]);
  CheckStrEq('N(p=P(x=1, y=2.5), q=(1, ''a'', True))',
    CollectionsX.NamedTupleRepr(N),
    'nested namedtuple');
  M := CollectionsX.NamedTupleReplace(N, ['q'],
    [CollectionsX.NamedList([CollectionsX.NamedInt(1),
    CollectionsX.NamedPlainTuple([CollectionsX.NamedInt(2)])])]);
  CheckStrEq('N(p=P(x=1, y=2.5), q=[1, (2,)])', CollectionsX.NamedTupleRepr(M),
    'list and tuple of one item');
  CheckStrEq('N(p=1, q=None)',
    CollectionsX.NamedTupleRepr(CollectionsX.NamedTupleNew(Node,
      [CollectionsX.NamedInt(1)])), 'default None');
  CheckStrEq('N(p=1.0, q=())',
    CollectionsX.NamedTupleRepr(CollectionsX.NamedTupleNew(Node,
    [CollectionsX.NamedFloat(1), CollectionsX.NamedPlainTuple([])])),
      'float and empty tuple');
  V := CollectionsX.NamedPlainTuple([CollectionsX.NamedInt(1),
    CollectionsX.NamedDouble(2.5)]);
  Check((CollectionsX.NamedTupleCountValue(N, V) = 1) and
    (CollectionsX.NamedTupleIndexValue(N, V) = 0),
      'count and index of a nested one');
  Check(CollectionsX.NamedTupleEqualValues(N, [V,
    CollectionsX.NamedPlainTuple([CollectionsX.NamedFloat(1),
    CollectionsX.NamedString('a'), CollectionsX.NamedInt(1)])]),
      'equal to a tuple of tuples');
  Check(not CollectionsX.NamedTupleEqual(N, M), 'not equal to one with a list');
  Check(not CollectionsX.NamedValueEqual(Plain,
    CollectionsX.NamedList([CollectionsX.NamedInt(1),
    CollectionsX.NamedString('a'), CollectionsX.NamedBool(True)])),
      'a list is not a tuple');
  P := CollectionsX.NamedTupleOfValue(CollectionsX.NamedTupleGetField(N, 'p'));
  Check(CollectionsX.NamedTupleGetField(P, 'y').D = 2.5,
    'a field of the inner one');
  CollectionsX.NamedTupleAsDict(N, Names, Values);
  CheckStrEq('P(x=1, y=2.5)', CollectionsX.NamedValueRepr(Values[0]),
    '_asdict');
  { order }
  M := CollectionsX.NamedTupleReplace(P, ['y'], [CollectionsX.NamedInt(3)]);
  Check(CollectionsX.NamedTupleLess(P, M) and
    not CollectionsX.NamedTupleLess(M, P) and
    not CollectionsX.NamedTupleLess(P, P), 'namedtuple <');
  CheckStrEq('True', LessText(CollectionsX.NamedPlainTuple([]), Plain),
    '() < (1, ...)');
  CheckStrEq('''<'' not supported between instances of ''int'' and ''str''',
    LessText(CollectionsX.NamedPlainTuple([CollectionsX.NamedInt(1),
      CollectionsX.NamedDouble(2)]), Plain),
    'int < str');
  CheckStrEq('''<'' not supported between instances of ''P'' and ''list''',
    LessText(CollectionsX.NamedNested(P), CollectionsX.NamedList([])),
      'P < list');
  CheckStrEq('False', LessText(CollectionsX.NamedInt(High(Int64)),
    CollectionsX.NamedFloat(9223372036854775807.0 / 2)), 'int < float');
  CheckStrEq('True', LessText(CollectionsX.NamedInt(High(Int64)),
    CollectionsX.NamedFloat(9223372036854775808.0)), '2**63-1 < 2.0**63');
  CheckStrEq('True', LessText(CollectionsX.NamedInt(-3),
    CollectionsX.NamedFloat(-2.5)),
    '-3 < -2.5');
  CheckStrEq('False', LessText(CollectionsX.NamedFloat(-2.5),
    CollectionsX.NamedInt(-3)),
    '-2.5 < -3');
  CheckStrEq('False', LessText(CollectionsX.NamedFloat(NaN),
    CollectionsX.NamedInt(1)), 'nan < 1');
  Check(not CollectionsX.NamedValueEqual(CollectionsX.NamedFloat(NaN),
    CollectionsX.NamedInt(1)), 'nan == 1');
end;

{ letters outside ASCII; the answers are from CPython 3.12.13 }
procedure TestUserStringLetters;
const
  { o and u with two dots, the capitals, the sharp s and a dot }
  OE = #$C3#$B6;
  UE = #$C3#$BC;
  OE_UP = #$C3#$96;
  UE_UP = #$C3#$9C;
  SZ = #$C3#$9F;
  DOT = #$C2#$B7;
  TEXT = 'Gr' + OE + SZ + 'e ' + UE + 'ber Stra' + SZ + 'e';
var
  U: TUserString;
  Lines: TStringArray;

  procedure Same(const Expected, Actual, What: string);
  begin
    CheckStrEq(Expected, Actual, 'UserString ' + What);
  end;

begin
  U := CollectionsX.NewUserString(TEXT);
  Same('17', IntToStr(CollectionsX.UserStringLen(U)), 'len');
  Same(OE, CollectionsX.UserStringGetChar(U, 2), '[2]');
  Same(UE + 'ber', CollectionsX.UserStringData(
    CollectionsX.UserStringSlice(U, 6, 10)), '[6:10]');
  Same('GR' + OE_UP + 'SSE ' + UE_UP + 'BER STRASSE',
    CollectionsX.UserStringUpper(U), 'upper');
  Same('gr' + OE + 'sse ' + UE + 'ber strasse',
    CollectionsX.UserStringCasefold(U), 'casefold');
  Same('gR' + OE_UP + 'SSE ' + UE_UP + 'BER sTRASSE',
    CollectionsX.UserStringSwapcase(U), 'swapcase');
  Same('Gr' + OE + SZ + 'e ' + UE_UP + 'ber Stra' + SZ + 'e',
    CollectionsX.UserStringTitle(U), 'title');
  Same(DOT + DOT + TEXT + DOT + DOT,
    CollectionsX.UserStringCenter(U, 21, DOT), 'center');
  Same('00' + TEXT, CollectionsX.UserStringZfill(U, 19), 'zfill');
  Same('2', IntToStr(CollectionsX.UserStringCountSub(U, SZ)), 'count');
  Same('11', IntToStr(CollectionsX.UserStringIndexSub(U, 'Str')), 'index');
  Same('Gr' + OE + SZ + 'E ' + UE + 'bEr Stra' + SZ + 'E',
    CollectionsX.UserStringTranslate(U, PyStr.MakeTrans('e', 'E')),
    'translate');
  { the line separator }
  Lines := CollectionsX.UserStringSplitLines(
    CollectionsX.NewUserString('a'#$E2#$80#$A8'b'));
  Same('2 a b', IntToStr(Length(Lines)) + ' ' + Lines[0] + ' ' + Lines[1],
    'splitlines');
  { a small 2 and a half }
  Check(CollectionsX.UserStringIsDigit(
    CollectionsX.NewUserString(#$C2#$B2)), 'UserString isdigit');
  Check(CollectionsX.UserStringIsNumeric(
    CollectionsX.NewUserString(#$C2#$BD)), 'UserString isnumeric');
end;

var
  D: TDeque;
  C: TCounterD;
  CS: TCounterS;
  DD: TDefaultDict;
  CM: TChainMap;
  M1, M2: THashMap;
  R: TDoubleArray;
  RS: TStringArray;
  KeysD: TDoubleArray;
  KeysS: TStringArray;
  Counts: TInt64Array;
  V: Double;
  S1, S2, S3: string;
  DD2: TDefaultDictS;
  CM2: TChainMapS;
  UD, UD2: TUserDict;
  UL, UL2: TUserList;
  US: TUserString;
  M3: THashMap;
  NVs: TNamedValueArray;
  PntT, P2T, SampT: TNamedTupleType;
  Pnt: TNamedTuple;

begin
  PassCount := 0;
  FailCount := 0;

  // === deque goldens ===

  D := NewDeque();
  DequeAppend(D, 1);
  DequeAppend(D, 2);
  DequeAppend(D, 3);
  Check(DequeLength(D) = 3, 'deque length golden');
  Check(DequePop(D) = 3, 'deque pop golden');
  Check(DequePopLeft(D) = 1, 'deque popleft golden');
  D := NewDeque();
  DequeExtendLeft(D, [1, 2, 3]);
  Check(DequeGet(D, 0) = 3, 'deque extendleft[0] golden');
  Check(DequeGet(D, 2) = 1, 'deque extendleft[2] golden');
  D := NewDeque();
  DequeExtend(D, [1, 2, 3]);
  DequeRotate(D);
  Check((DequeGet(D, 0) = 3) and (DequeGet(D, 1) = 1),
    'deque rotate right golden');
  DequeRotate(D, -1);
  Check((DequeGet(D, 0) = 1) and (DequeGet(D, 2) = 3),
    'deque rotate left golden');
  D := NewDeque(3);
  DequeExtend(D, [1, 2, 3]);
  DequeAppend(D, 4);
  Check((DequeLength(D) = 3) and (DequeGet(D, 0) = 2) and
    (DequeGet(D, 2) = 4), 'deque maxlen append golden');
  DequeAppendLeft(D, 0);
  Check((DequeGet(D, 0) = 0) and (DequeGet(D, 2) = 3),
    'deque maxlen appendleft golden');
  Check(DequeCount(D, 2) = 1, 'deque count golden');
  DequeRemove(D, 2);
  Check(DequeLength(D) = 2, 'deque remove golden');
  Check(DequeGet(D, -1) = 3, 'deque negative index golden');
  DequeReverse(D);
  Check(DequeGet(D, 0) = 3, 'deque reverse golden');

  // === Counter (Double) goldens ===

  C := CounterFromDoubles([1, 1, 2]);
  Check(CounterGetD(C, 1) = 2, 'counter count golden');
  Check(CounterGetD(C, 99) = 0, 'counter missing reads 0 golden');
  Check(CounterTotalD(C) = 3, 'counter total golden');
  CounterMostCommonAllD(C, KeysD, Counts);
  Check((Length(KeysD) = 2) and (KeysD[0] = 1) and (Counts[0] = 2) and
    (KeysD[1] = 2) and (Counts[1] = 1), 'counter most_common golden');
  CounterMostCommonD(C, 0, KeysD, Counts);
  Check(Length(KeysD) = 0, 'counter most_common(0) golden');
  CounterMostCommonD(C, -1, KeysD, Counts);
  Check(Length(KeysD) = 0, 'counter most_common(-1) golden');
  CounterElementsD(C, R);
  CheckDoubles([1, 1, 2], R, 'counter elements golden');
  CounterSubtractFrom(C, [1, 1, 1]);
  Check(CounterGetD(C, 1) = -1, 'counter subtract keeps negative golden');
  CounterElementsD(C, R);
  CheckDoubles([2], R, 'counter elements after subtract golden');

  C := CounterAddOpD(CounterFromDoubles([1, 1, 2]),
    CounterFromDoubles([1, 3]));
  Check((CounterGetD(C, 1) = 3) and (CounterGetD(C, 2) = 1) and
    (CounterGetD(C, 3) = 1), 'counter add op golden');
  C := CounterMaxOpD(CounterFromDoubles([1, 1, 2]),
    CounterFromDoubles([1, 3]));
  Check((CounterGetD(C, 1) = 2) and (CounterGetD(C, 3) = 1),
    'counter or op golden');
  C := CounterMinOpD(CounterFromDoubles([1, 1, 2]),
    CounterFromDoubles([1, 3]));
  Check((CounterGetD(C, 1) = 1) and (CounterGetD(C, 2) = 0) and
    (CounterGetD(C, 3) = 0), 'counter and op golden');

  // === Counter (string) goldens ===

  CS := CounterFromStrings(['b', 'a', 'b', 'c', 'a', 'b']);
  Check(CounterGetS(CS, 'b') = 3, 'counterS count golden');
  CounterMostCommonAllS(CS, KeysS, Counts);
  CheckStrings(['b', 'a', 'c'], KeysS, 'counterS most_common order golden');
  CounterElementsS(CS, RS);
  CheckStrings(['b', 'b', 'b', 'a', 'a', 'c'], RS,
    'counterS elements golden');

  // === defaultdict / ChainMap goldens ===

  DD := NewDefaultDict(@FortyTwo);
  Check(DefaultDictGet(DD, 7) = 42, 'defaultdict factory inserts golden');
  Check(DefaultDictGet(DD, 7) = 42, 'defaultdict stored golden');
  DefaultDictSet(DD, 7, 5);
  Check(DefaultDictGet(DD, 7) = 5, 'defaultdict set golden');
  DD := NewDefaultDict(nil);
  Check(DefaultDictGet(DD, 1) = 0, 'defaultdict nil factory is 0 golden');

  HashMapInit(M1);
  HashMapPutDouble(M1, 1, 10);
  HashMapPutDouble(M1, 2, 20);
  HashMapInit(M2);
  HashMapPutDouble(M2, 2, 99);
  HashMapPutDouble(M2, 3, 30);
  CM := NewChainMap(M2);
  ChainMapNewChild(CM, M1);
  Check(ChainMapGetDouble(CM, 2, V) and (V = 20),
    'chainmap first map wins golden');
  Check(ChainMapGetDouble(CM, 3, V) and (V = 30),
    'chainmap falls through golden');
  Check(not ChainMapGetDouble(CM, 9, V), 'chainmap missing golden');
  ChainMapPutDouble(CM, 2, 21);
  Check(ChainMapGetDouble(CM, 2, V) and (V = 21),
    'chainmap put writes first map golden');

  // === Errors ===

  D := NewDeque();
  try
    DequePop(D);
    Check(False, 'deque pop empty raises (no exception)');
  except
    on E: ECollectionsError do
      Check(E.Message = 'pop from an empty deque',
        'deque pop empty raises');
  end;
  try
    DequePopLeft(D);
    Check(False, 'deque popleft empty raises (no exception)');
  except
    on E: ECollectionsError do
      Check(E.Message = 'pop from an empty deque',
        'deque popleft empty raises');
  end;
  try
    NewDeque(-1);
    Check(False, 'deque maxlen<0 raises (no exception)');
  except
    on E: ECollectionsError do
      Check(E.Message = 'maxlen must be non-negative',
        'deque maxlen<0 raises');
  end;
  try
    D := NewDeque();
    DequeAppend(D, 1);
    DequeRemove(D, 9);
    Check(False, 'deque remove missing raises (no exception)');
  except
    on E: ECollectionsError do
      Check(E.Message = 'deque.remove(x): x not in deque',
        'deque remove missing raises');
  end;
  try
    D := NewDeque();
    DequeAppend(D, 1);
    DequeGet(D, 5);
    Check(False, 'deque index oob raises (no exception)');
  except
    on E: ECollectionsError do
      Check(E.Message = 'deque index out of range',
        'deque index oob raises');
  end;


  // === v0.2 additions: deque ===

  D := NewDeque();
  DequeExtend(D, [1, 2, 3, 2]);
  Check(DequeIndex(D, 2) = 1, 'deque index golden');
  Check(DequeIndexRange(D, 2, 2, 4) = 3, 'deque index range golden');
  ResetCatch;
  try DequeIndex(D, 9); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  Check(CaughtFlag, 'deque index missing raises');
  CheckStrEq('9 is not in deque', EMsg, 'deque index missing msg golden');
  D := NewDeque();
  DequeExtend(D, [1, 2]);
  DequeInsert(D, 1, 9);
  Check((DequeGet(D, 0) = 1) and (DequeGet(D, 1) = 9) and
    (DequeGet(D, 2) = 2), 'deque insert golden');
  D := NewDeque();
  DequeExtend(D, [1, 2, 3]);
  DequeInsert(D, -1, 9);
  Check(DequeGet(D, 2) = 9, 'deque insert neg golden');
  DequeInsert(D, -99, 0);
  Check(DequeGet(D, 0) = 0, 'deque insert very neg golden');
  DequeInsert(D, 99, 7);
  Check(DequeGet(D, -1) = 7, 'deque insert oob end golden');
  DequeSet(D, -1, 8);
  Check(DequeGet(D, -1) = 8, 'deque setitem golden');
  ResetCatch;
  try DequeSet(D, 99, 1); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('deque index out of range', EMsg, 'deque setitem oob msg golden');
  D := DequeCopy(D);
  Check(DequeLength(D) = 6, 'deque copy len golden');

  // === v0.2 additions: Counter (string) ===

  CS := CounterAddOpS(CounterFromStrings(['a', 'b', 'b', 'b']),
    CounterFromStrings(['b', 'c', 'c']));
  CheckStrEq('Counter({''b'': 4, ''c'': 2, ''a'': 1})',
    CounterReprS(CS), 'counterS addop repr golden');
  CS := CounterSubOpS(CounterFromStrings(['a', 'b', 'b', 'b', 'c']),
    CounterFromStrings(['b', 'c', 'c', 'd']));
  CheckStrEq('Counter({''b'': 2, ''a'': 1})', CounterReprS(CS),
    'counterS subop repr golden');
  CS := CounterMaxOpS(CounterFromStrings(['a', 'b', 'b', 'b']),
    CounterFromStrings(['b', 'c', 'c']));
  CheckStrEq('Counter({''b'': 3, ''c'': 2, ''a'': 1})',
    CounterReprS(CS), 'counterS orop repr golden');
  CS := CounterMinOpS(CounterFromStrings(['a', 'b', 'b', 'b']),
    CounterFromStrings(['b', 'c', 'c']));
  CheckStrEq('Counter({''b'': 1})', CounterReprS(CS),
    'counterS andop repr golden');
  CS := NewCounterS;
  CounterSetS(CS, 'a', 1);
  CounterSetS(CS, 'b', 0);
  CounterSetS(CS, 'c', -2);
  CheckStrEq('Counter({''a'': 1})', CounterReprS(CounterPosS(CS)),
    'counterS pos golden');
  CheckStrEq('Counter({''c'': 2})', CounterReprS(CounterNegS(CS)),
    'counterS neg golden');
  Check(CounterTotalS(CS) = -1, 'counterS total golden');
  CounterSubtractFromS(CS, ['a', 'a']);
  Check(CounterGetS(CS, 'a') = -1, 'counterS subtract golden');
  CS := CounterFromStrings(['a', 'b', 'b', 'b']);
  CounterIAddS(CS, CounterFromStrings(['b', 'c', 'c']));
  CheckStrEq('Counter({''b'': 4, ''c'': 2, ''a'': 1})',
    CounterReprS(CS), 'counterS iadd golden');
  CS := CounterFromStrings(['a', 'b', 'b', 'b', 'c']);
  CounterISubS(CS, CounterFromStrings(['b', 'c', 'c', 'd']));
  CheckStrEq('Counter({''b'': 2, ''a'': 1})', CounterReprS(CS),
    'counterS isub golden');
  CS := CounterFromStrings(['a', 'b', 'b', 'b']);
  CounterIIorS(CS, CounterFromStrings(['b', 'c', 'c']));
  CheckStrEq('Counter({''b'': 3, ''c'': 2, ''a'': 1})',
    CounterReprS(CS), 'counterS ior golden');
  CS := CounterFromStrings(['a', 'b', 'b', 'b']);
  CounterIIandS(CS, CounterFromStrings(['b', 'c', 'c']));
  CheckStrEq('Counter({''b'': 1})', CounterReprS(CS),
    'counterS iand golden');
  CS := NewCounterS;
  CounterSetS(CS, 'a', 0);
  Check(CounterEqS(CS, NewCounterS), 'counterS eq missing-zero golden');
  Check(CounterLeS(CounterFromStrings(['a', 'b']),
    CounterFromStrings(['a', 'a', 'b'])), 'counterS le golden');
  Check(CounterLtS(CounterFromStrings(['a', 'b']),
    CounterFromStrings(['a', 'a', 'b'])), 'counterS lt golden');
  Check(not CounterLeS(CounterFromStrings(['a', 'a', 'b']),
    CounterFromStrings(['a', 'b'])), 'counterS not-le golden');
  Check(CounterGeS(CounterFromStrings(['a', 'a', 'b']),
    CounterFromStrings(['a', 'b'])), 'counterS ge golden');
  Check(CounterGtS(CounterFromStrings(['a', 'a', 'b']),
    CounterFromStrings(['a', 'b'])), 'counterS gt golden');
  CS := NewCounterS;
  CounterSetS(CS, 'a', 2);
  HashMapInit(M3);
  HashMapPutString(M3, 'a', 3);
  HashMapPutString(M3, 'b', 1);
  CounterUpdateMapS(CS, M3);
  Check((CounterGetS(CS, 'a') = 5) and (CounterGetS(CS, 'b') = 1),
    'counterS update-map golden');
  CounterDelS(CS, 'b');
  CounterDelS(CS, 'zzz');
  Check(CounterGetS(CS, 'b') = 0, 'counterS del golden');
  CheckStrEq('Counter()', CounterReprS(NewCounterS),
    'counterS empty repr golden');
  ResetCatch;
  try CounterFromKeysS; except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Counter.fromkeys() is undefined.  Use Counter(iterable) instead.',
    EMsg, 'counterS fromkeys msg golden');

  // === v0.2 additions: Counter (double) ===

  C := CounterFromDoubles([1, 1, 2]);
  CounterSetD(C, 3, 0);
  CounterSetD(C, 4, -5);
  CheckStrEq('Counter({1: 2, 2: 1})', CounterReprD(CounterPosD(C)),
    'counterD pos golden');
  CheckStrEq('Counter({4: 5})', CounterReprD(CounterNegD(C)),
    'counterD neg golden');
  Check(CounterEqD(CounterFromDoubles([1, 1]),
    CounterFromDoubles([1, 1])), 'counterD eq golden');
  Check(CounterLtD(CounterFromDoubles([1]),
    CounterFromDoubles([1, 1])), 'counterD lt golden');
  C := CounterFromDoubles([1, 1, 1, 2, 2, 2, 2]);
  CounterIAddD(C, CounterFromDoubles([2, 3, 3]));
  CheckStrEq('Counter({2: 5, 1: 3, 3: 2})', CounterReprD(C),
    'counterD iadd golden');
  C := CounterFromDoubles([1]);
  CounterSetD(C, 2, 2);
  HashMapInit(M3);
  HashMapPutDouble(M3, 2, 3);
  HashMapPutDouble(M3, 5, 1);
  CounterUpdateMapD(C, M3);
  Check((CounterGetD(C, 2) = 5) and (CounterGetD(C, 5) = 1),
    'counterD update-map golden');
  ResetCatch;
  try CounterFromKeysD; except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Counter.fromkeys() is undefined.  Use Counter(iterable) instead.',
    EMsg, 'counterD fromkeys msg golden');

  // === v0.2 additions: defaultdict (string) ===

  DD2 := NewDefaultDictS(@StrFactory);
  CheckStrEq('SF', DefaultDictGetS(DD2, 'k'), 'defaultdictS factory golden');
  CheckStrEq('SF', DefaultDictGetS(DD2, 'k'), 'defaultdictS stored golden');
  DefaultDictSetS(DD2, 'k', 'v');
  CheckStrEq('v', DefaultDictGetS(DD2, 'k'), 'defaultdictS set golden');
  DD2 := NewDefaultDictS(nil);
  CheckStrEq('', DefaultDictGetS(DD2, 'x'),
    'defaultdictS nil factory golden');

  // === v0.2 additions: ChainMap (string) ===

  HashMapInit(M1);
  HashMapPutString(M1, 'a', 1);
  HashMapInit(M2);
  HashMapPutString(M2, 'a', 9);
  HashMapPutString(M2, 'b', 2);
  CM2 := NewChainMapS(M2);
  ChainMapSNewChild(CM2, M1);
  Check(ChainMapGetS(CM2, 'a', V) and (V = 1),
    'chainmapS first wins golden');
  Check(ChainMapGetS(CM2, 'b', V) and (V = 2),
    'chainmapS falls through golden');
  Check(ChainMapLenS(CM2) = 2, 'chainmapS len golden');
  ChainMapKeysS(CM2, RS);
  CheckStrings(['a', 'b'], RS, 'chainmapS keys golden');
  Check(ChainMapContainsS(CM2, 'b') and not ChainMapContainsS(CM2, 'z'),
    'chainmapS contains golden');
  CheckStrEq('ChainMap({''a'': 1}, {''a'': 9, ''b'': 2})',
    ChainMapReprS(CM2), 'chainmapS repr golden');
  ResetCatch;
  try ChainMapDeleteS(CM2, 'b'); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Key not found in the first mapping: ''b''', EMsg,
    'chainmapS del msg golden');
  Check(ChainMapPopS(CM2, 'a', V) and (V = 1), 'chainmapS pop golden');
  Check(ChainMapGetS(CM2, 'a', V) and (V = 9),
    'chainmapS pop falls through golden');
  CM2 := ChainMapFromKeysS(['x', 'y'], 7);
  ChainMapPopItemS(CM2, S1, V);
  Check((S1 = 'y') and (V = 7), 'chainmapS popitem LIFO golden');
  CM2 := NewChainMapSEmpty;
  ResetCatch;
  try ChainMapPopItemS(CM2, S1, V); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('No keys found in the first mapping.', EMsg,
    'chainmapS popitem empty msg golden');
  { fresh maps: the pop above deleted 'a' from the shared M1 }
  HashMapInit(M1);
  HashMapPutString(M1, 'a', 1);
  CM2 := NewChainMapS(M1);
  ChainMapSNewChild(CM2, M2);
  CM2 := ChainMapSParents(CM2);
  Check(ChainMapGetS(CM2, 'a', V) and (V = 1) and
    not ChainMapGetS(CM2, 'b', V),
    'chainmapS parents golden');
  ChainMapSNewChildEmpty(CM2);
  ChainMapPutS(CM2, 'b', 5);
  Check(ChainMapGetS(CM2, 'b', V) and (V = 5),
    'chainmapS new_child empty put golden');
  ChainMapClearS(CM2);
  Check(not ChainMapContainsS(CM2, 'b') or ChainMapGetS(CM2, 'a', V),
    'chainmapS clear first only golden');

  // === v0.2 additions: UserDict ===

  UD := NewUserDict;
  UserDictSet(UD, 'a', 1);
  UserDictSet(UD, 'b', 2.5);
  CheckStrEq('{''a'': 1, ''b'': 2.5}', UserDictRepr(UD),
    'userdict repr golden');
  Check((UserDictLen(UD) = 2) and UserDictContains(UD, 'a') and
    not UserDictContains(UD, 'z'), 'userdict len/contains golden');
  Check(UserDictGet(UD, 'z', 99) = 99, 'userdict get default golden');
  ResetCatch;
  try UserDictGetItem(UD, 'z'); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('''z''', EMsg, 'userdict getitem missing msg golden');
  ResetCatch;
  try UserDictDel(UD, 'z'); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('''z''', EMsg, 'userdict del missing msg golden');
  Check(UserDictPop(UD, 'a', V) and (V = 1), 'userdict pop golden');
  Check(not UserDictPop(UD, 'a', V), 'userdict pop missing golden');
  Check(UserDictPopDefault(UD, 'a', 99, V) = False,
    'userdict popdefault missing golden');
  Check(V = 99, 'userdict popdefault value golden');
  UD := UserDictFromKeys(['a', 'b'], 0);
  UserDictSet(UD, 'a', 1);
  UserDictSet(UD, 'b', 2);
  UserDictPopItem(UD, S1, V);
  Check((S1 = 'a') and (V = 1), 'userdict popitem first golden');
  ResetCatch;
  try
    UD2 := NewUserDict;
    UserDictPopItem(UD2, S1, V);
  except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('', EMsg, 'userdict popitem empty msg golden');
  UD := NewUserDict;
  Check(UserDictSetDefault(UD, 'a', 5) = 5, 'userdict setdefault insert golden');
  Check(UserDictSetDefault(UD, 'a', 9) = 5, 'userdict setdefault keep golden');
  UserDictUpdatePairs(UD, ['c', 'd'], [3, 4]);
  Check(UserDictLen(UD) = 3, 'userdict update pairs golden');
  UD2 := UserDictOr(UD, UserDictFromKeys(['a', 'z'], 0));
  Check((UserDictGetItem(UD2, 'a') = 0) and
    (UserDictGetItem(UD2, 'z') = 0), 'userdict or golden');
  UserDictIOr(UD, UserDictFromKeys(['q'], 1));
  Check(UserDictContains(UD, 'q'), 'userdict ior golden');
  UD2 := UserDictCopy(UD);
  UserDictSet(UD2, 'a', 100);
  Check(UserDictGetItem(UD, 'a') = 5, 'userdict copy independence golden');
  Check(UserDictEq(UD, UserDictCopy(UD)), 'userdict eq golden');
  UserDictKeys(UserDictFromKeys(['b', 'a'], 0), RS);
  CheckStrings(['b', 'a'], RS, 'userdict keys order golden');
  UserDictClear(UD);
  Check(UserDictLen(UD) = 0, 'userdict clear golden');

  // === v0.2 additions: UserList ===

  UL := NewUserList([1, 2, 3]);
  UserListAppend(UL, 4);
  CheckStrEq('[1, 2, 3, 4]', UserListRepr(UL), 'userlist repr golden');
  Check(UserListGet(UL, -1) = 4, 'userlist get neg golden');
  CheckStrEq('[2, 3]', UserListRepr(UserListSlice(UL, 1, 3)),
    'userlist slice golden');
  CheckStrEq('[1, 3]', UserListRepr(UserListSlice(UL, 0, 4, 2)),
    'userlist slice step golden');
  ResetCatch;
  try UserListGet(UL, 9); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('list index out of range', EMsg, 'userlist get oob msg golden');
  ResetCatch;
  try UserListSet(UL, 9, 0); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('list assignment index out of range', EMsg,
    'userlist set oob msg golden');
  ResetCatch;
  try UserListDel(UL, 9); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('list assignment index out of range', EMsg,
    'userlist del oob msg golden');
  UL2 := NewUserList([]);
  ResetCatch;
  try UserListPop(UL2); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('pop from empty list', EMsg, 'userlist pop empty msg golden');
  Check(UserListPop(UL) = 4, 'userlist pop default golden');
  ResetCatch;
  try UserListRemove(UL, 9); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('list.remove(x): x not in list', EMsg,
    'userlist remove missing msg golden');
  ResetCatch;
  try UserListIndex(UL, 9); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('9 is not in list', EMsg, 'userlist index missing msg golden');
  Check(UserListIndexRange(UL, 2, 1, 3) = 1, 'userlist index range golden');
  Check(UserListCount(UL, 2) = 1, 'userlist count golden');
  CheckStrEq('[]', UserListRepr(UserListMul(UL, 0)), 'userlist mul0 golden');
  CheckStrEq('[1, 2, 3]', UserListRepr(UserListMul(UL, 1)),
    'userlist mul1 golden');
  CheckStrEq('[1, 2, 3, 5]',
    UserListRepr(UserListAdd(UL, NewUserList([5]))),
    'userlist add golden');
  Check(UserListCompare(NewUserList([1, 2]),
    NewUserList([1, 3])) < 0, 'userlist lt golden');
  Check(UserListCompare(NewUserList([1, 2]),
    NewUserList([1, 2, 0])) < 0, 'userlist shorter-lt golden');
  Check(UserListEq(NewUserList([1, 2, 3]), UL), 'userlist eq golden');
  UL := NewUserList([3, 1, 2]);
  UserListSort(UL, True);
  CheckStrEq('[3, 2, 1]', UserListRepr(UL), 'userlist sort desc golden');
  UserListSort(UL);
  CheckStrEq('[1, 2, 3]', UserListRepr(UL), 'userlist sort asc golden');
  UserListInsert(UL, -100, 0);
  Check(UserListGet(UL, 0) = 0, 'userlist insert neg golden');
  UserListInsert(UL, 99, 9);
  Check(UserListGet(UL, -1) = 9, 'userlist insert oob golden');
  UL2 := UserListIAdd(UL, [8]);
  Check(UserListGet(UL2, -1) = 8, 'userlist iadd golden');
  UL2 := UserListIMul(UL, 0);
  CheckStrEq('[]', UserListRepr(UL2), 'userlist imul0 golden');
  UL := NewUserList([1, 2]);
  UL2 := UserListCopy(UL);
  UserListAppend(UL2, 3);
  Check(UserListLen(UL) = 2, 'userlist copy independence golden');
  UserListReverse(UL2);
  CheckStrEq('[3, 2, 1]', UserListRepr(UL2), 'userlist reverse golden');
  UserListClear(UL2);
  Check(UserListLen(UL2) = 0, 'userlist clear golden');
  Check(UserListContains(NewUserList([7]), 7), 'userlist contains golden');

  // === v0.2 additions: UserString ===

  US := NewUserString('Hello World');
  CheckStrEq('''Hello World''', UserStringReprOf(US),
    'userstring repr golden');
  Check(UserStringLen(US) = 11, 'userstring len golden');
  CheckStrEq('e', UserStringGetChar(US, 1), 'userstring getitem golden');
  CheckStrEq('d', UserStringGetChar(US, -1), 'userstring getitem neg golden');
  ResetCatch;
  try UserStringGetChar(US, 99); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('string index out of range', EMsg,
    'userstring getitem oob msg golden');
  CheckStrEq('ell', UserStringData(UserStringSlice(US, 1, 4)),
    'userstring slice golden');
  CheckStrEq('lle', UserStringData(UserStringSlice(
    NewUserString('Hello'), 3, 0, -1)), 'userstring slice negstep golden');
  ResetCatch;
  try UserStringSlice(US, 0, 4, 0); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('slice step cannot be zero', EMsg,
    'userstring slice step0 msg golden');
  Check(UserStringContains(US, 'ell'), 'userstring contains golden');
  Check(UserStringCompare(NewUserString('abc'), 'abd') < 0,
    'userstring lt golden');
  Check(UserStringEq(US, 'Hello World'), 'userstring eq golden');
  CheckStrEq('Hello World!', UserStringData(UserStringAdd(US, '!')),
    'userstring add golden');
  CheckStrEq('ababab',
    UserStringData(UserStringMul(NewUserString('ab'), 3)),
    'userstring mul golden');
  CheckStrEq('Hello world',
    UserStringCapitalize(NewUserString('hELLO wORLD')),
    'userstring capitalize golden');
  CheckStrEq('Hello World_Example' + Chr(39) + 'S',
    UserStringTitle(NewUserString('hello world_example' + Chr(39) + 's')),
    'userstring title golden');
  CheckStrEq('--ab-', UserStringCenter(NewUserString('ab'), 5, '-'),
    'userstring center golden');
  CheckStrEq('ab---', UserStringLjust(NewUserString('ab'), 5, '-'),
    'userstring ljust golden');
  CheckStrEq('---ab', UserStringRjust(NewUserString('ab'), 5, '-'),
    'userstring rjust golden');
  CheckStrEq('-0042', UserStringZfill(NewUserString('-42'), 5),
    'userstring zfill golden');
  ResetCatch;
  try UserStringCenter(US, 3, 'xy'); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('The fill character must be exactly one character long',
    EMsg, 'userstring center fill msg golden');
  Check(UserStringCountSub(NewUserString('aaa'), 'a') = 3,
    'userstring count golden');
  Check(UserStringCountRange(NewUserString('aaa'), 'a', 1, 2) = 1,
    'userstring count range golden');
  Check(UserStringCountSub(NewUserString('abc'), '') = 4,
    'userstring count empty golden');
  Check(UserStringFind(NewUserString('abc'), 'z') = -1,
    'userstring find missing golden');
  ResetCatch;
  try UserStringIndexSub(NewUserString('abc'), 'z'); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('substring not found', EMsg,
    'userstring index missing msg golden');
  Check(UserStringRFind(NewUserString('abcabc'), 'b') = 4,
    'userstring rfind golden');
  Check(UserStringStartswithAny(NewUserString('abc'), ['x', 'ab']),
    'userstring startswith-any golden');
  Check(UserStringEndswithAt(NewUserString('abc'), 'b', 0, 2),
    'userstring endswith range golden');
  CheckStrEq('hi', UserStringStrip(NewUserString('xxhixx'), 'x'),
    'userstring strip golden');
  CheckStrEq('hixx', UserStringLstrip(NewUserString('xxhixx'), 'x'),
    'userstring lstrip golden');
  CheckStrEq('xxhi', UserStringRstrip(NewUserString('xxhixx'), 'x'),
    'userstring rstrip golden');
  CheckStrEq('c', UserStringRemoveprefix(NewUserString('abc'), 'ab'),
    'userstring removeprefix golden');
  CheckStrEq('abc', UserStringRemovesuffix(NewUserString('abc'), 'z'),
    'userstring removesuffix missing golden');
  CheckStrEq('-a-b-c-', UserStringReplace(NewUserString('abc'), '', '-'),
    'userstring replace empty-old golden');
  CheckStrEq('bba', UserStringReplace(NewUserString('aaa'), 'a', 'b', 2),
    'userstring replace count golden');
  UserStringPartition(NewUserString('a=b=c'), '=', S1, S2, S3);
  Check((S1 = 'a') and (S2 = '=') and (S3 = 'b=c'),
    'userstring partition golden');
  UserStringPartition(NewUserString('abc'), 'z', S1, S2, S3);
  Check((S1 = 'abc') and (S2 = '') and (S3 = ''),
    'userstring partition missing golden');
  UserStringRPartition(NewUserString('a=b=c'), '=', S1, S2, S3);
  Check((S1 = 'a=b') and (S2 = '=') and (S3 = 'c'),
    'userstring rpartition golden');
  ResetCatch;
  try UserStringPartition(US, '', S1, S2, S3); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('empty separator', EMsg, 'userstring partition empty-sep msg golden');
  CheckStrings(['a', 'b', 'c'],
    UserStringSplitWS(NewUserString('  a  b c ')),
    'userstring split-ws golden');
  CheckStrings(['a', 'b', '', 'c'],
    UserStringSplitSep(NewUserString('a,b,,c'), ','),
    'userstring split-sep golden');
  CheckStrings(['a', 'b,c'],
    UserStringSplitSep(NewUserString('a,b,c'), ',', 1),
    'userstring split-sep maxsplit golden');
  CheckStrings(['a,b', 'c'],
    UserStringRSplitSep(NewUserString('a,b,c'), ',', 1),
    'userstring rsplit-sep maxsplit golden');
  CheckStrings(['a', ''], CollectionsX.UserStringRSplitSep(
    CollectionsX.NewUserString('aaa'), 'aa'), 'userstring rsplit-sep overlap');
  CheckStrings(['a', '', ''], CollectionsX.UserStringRSplitSep(
    CollectionsX.NewUserString('aaaaa'), 'aa'),
    'userstring rsplit-sep overlap twice');
  CheckStrings(['x,', ''], CollectionsX.UserStringRSplitSep(
    CollectionsX.NewUserString('x,,'), ',', 1),
    'userstring rsplit-sep empty tail');
  Check(CollectionsX.UserStringCountRange(
    CollectionsX.NewUserString('abc'), '', 3, 1) = 0,
    'userstring count of nothing in an empty range');
  CheckStrings(['a', 'b c'],
    UserStringSplitWS(NewUserString('a b c'), 1),
    'userstring split-ws maxsplit golden');
  CheckStrings(['a b', 'c'],
    UserStringRSplitWS(NewUserString('a b c'), 1),
    'userstring rsplit-ws maxsplit golden');
  ResetCatch;
  try UserStringSplitSep(US, ''); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('empty separator', EMsg, 'userstring split empty-sep msg golden');
  CheckStrEq('a,b', UserStringJoin(NewUserString(','), ['a', 'b']),
    'userstring join golden');
  CheckStrEq('a   b', UserStringExpandTabs(NewUserString('a' + Chr(9) + 'b'), 4),
    'userstring expandtabs golden');
  CheckStrEq('ab', UserStringExpandTabs(NewUserString('a' + Chr(9) + 'b'), 0),
    'userstring expandtabs0 golden');
  Check(UserStringIsLower(NewUserString('abc1')),
    'userstring islower golden');
  Check(UserStringIsTitle(NewUserString('Hello World')),
    'userstring istitle golden');
  Check(UserStringIsIdentifier(NewUserString('_a1')),
    'userstring isidentifier golden');
  Check(not UserStringIsIdentifier(NewUserString('1a')),
    'userstring not-identifier golden');
  Check(UserStringIsSpace(NewUserString('  ')), 'userstring isspace golden');
  Check(UserStringIsAlpha(NewUserString('abc')),
    'userstring isalpha golden');
  CheckStrEq('aBc', UserStringSwapcase(NewUserString('AbC')),
    'userstring swapcase golden');
  Check(UserStringToInt(NewUserString(' 42 ')) = 42,
    'userstring int golden');
  Check(UserStringToInt(NewUserString('1_000')) = 1000,
    'userstring int underscore golden');
  ResetCatch;
  try UserStringToInt(NewUserString('x')); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('invalid literal for int() with base 10: ''x''', EMsg,
    'userstring int bad msg golden');
  Check(Abs(UserStringToFloat(NewUserString('1.5')) - 1.5) < 1e-12,
    'userstring float golden');
  ResetCatch;
  try UserStringToFloat(NewUserString('x')); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('could not convert string to float: ''x''', EMsg,
    'userstring float bad msg golden');
  CheckStrEq('a=3', UserStringMod(NewUserString('%s=%d'),
    [FormatX.FmtStr('a'), FormatX.FmtInt(3)]), 'userstring mod golden');
  RS := nil;
  SetLength(RS, 2);
  RS[0] := 'a';
  RS[1] := 'b';

  // === v0.2 additions: namedtuple ===

  PntT := NamedTupleTypeOf('Point', ['x', 'y'], nil, False);
  Pnt := NamedTupleMake(PntT,
    [NamedDouble(11), NamedDouble(22)]);
  CheckStrEq('Point(x=11, y=22)', NamedTupleRepr(Pnt),
    'namedtuple repr golden');
  CheckStrings(['x', 'y'], NamedTupleFields(PntT),
    'namedtuple fields golden');
  Check(NamedTupleLen(Pnt) = 2, 'namedtuple len golden');
  Check(NamedTupleGetIndex(Pnt, -1).D = 22,
    'namedtuple getitem neg golden');
  Check(NamedTupleGetField(Pnt, 'x').D = 11,
    'namedtuple getfield golden');
  ResetCatch;
  try NamedTupleGetIndex(Pnt, 5); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('tuple index out of range', EMsg,
    'namedtuple getitem oob msg golden');
  ResetCatch;
  try NamedTupleGetField(Pnt, 'z'); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('''Point'' object has no attribute ''z''', EMsg,
    'namedtuple bad attr msg golden');
  ResetCatch;
  try NamedTupleNew(PntT, [NamedDouble(1)]); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Point.__new__() missing 1 required positional argument: ''y''',
    EMsg, 'namedtuple ctor short msg golden');
  ResetCatch;
  try NamedTupleNew(PntT,
    [NamedDouble(1), NamedDouble(2), NamedDouble(3)]);
  except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Point.__new__() takes 3 positional arguments but 4 were given',
    EMsg, 'namedtuple ctor long msg golden');
  ResetCatch;
  try NamedTupleMake(PntT, [NamedDouble(1)]); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Expected 2 arguments, got 1', EMsg,
    'namedtuple make short msg golden');
  CheckStrEq('Point(x=100, y=22)',
    NamedTupleRepr(NamedTupleReplace(Pnt, ['x'], [NamedDouble(100)])),
    'namedtuple replace golden');
  ResetCatch;
  try NamedTupleReplace(Pnt, ['z'], [NamedDouble(1)]); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Got unexpected field names: [''z'']', EMsg,
    'namedtuple replace bad msg golden');
  NamedTupleAsDict(Pnt, RS, NVs);
  Check((Length(RS) = 2) and (RS[0] = 'x') and (NVs[1].D = 22),
    'namedtuple asdict golden');
  Check(NamedTupleCountValue(NamedTupleMake(PntT,
    [NamedDouble(1), NamedDouble(1)]), NamedDouble(1)) = 2,
    'namedtuple count golden');
  Check(NamedTupleIndexValue(Pnt, NamedDouble(22)) = 1,
    'namedtuple index golden');
  ResetCatch;
  try NamedTupleIndexValue(Pnt, NamedDouble(9)); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('tuple.index(x): x not in tuple', EMsg,
    'namedtuple index missing msg golden');
  Check(NamedTupleEqualValues(Pnt, [NamedDouble(11), NamedDouble(22)]),
    'namedtuple eq tuple golden');
  Pnt := NamedTupleNewByName(PntT, ['y', 'x'],
    [NamedDouble(22), NamedDouble(11)]);
  CheckStrEq('Point(x=11, y=22)', NamedTupleRepr(Pnt),
    'namedtuple byname golden');
  ResetCatch;
  try NamedTupleNewByName(PntT, ['x', 'z'],
    [NamedDouble(1), NamedDouble(2)]);
  except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Point.__new__() got an unexpected keyword argument ''z''',
    EMsg, 'namedtuple byname unknown msg golden');
  ResetCatch;
  try NamedTupleNewByName(PntT, ['x', 'x'],
    [NamedDouble(1), NamedDouble(9)]);
  except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Point.__new__() got multiple values for argument ''x''',
    EMsg, 'namedtuple byname dup msg golden');
  { defaults }
  NVs := nil;
  SetLength(NVs, 1);
  NVs[0] := NamedDouble(0);
  P2T := NamedTupleTypeOf('P2', ['x', 'y'], NVs, False);
  CheckStrEq('P2(x=5, y=0)',
    NamedTupleRepr(NamedTupleNew(P2T, [NamedDouble(5)])),
    'namedtuple defaults golden');
  NamedTupleFieldDefaults(P2T, RS, NVs);
  Check((Length(RS) = 1) and (RS[0] = 'y') and (NVs[0].D = 0),
    'namedtuple field_defaults golden');
  ResetCatch;
  try NamedTupleNew(P2T, []); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('P2.__new__() missing 1 required positional argument: ''x''',
    EMsg, 'namedtuple defaults missing msg golden');
  { missing-3 message }
  PntT := NamedTupleTypeOf('P3', ['x', 'y', 'z'], nil, False);
  ResetCatch;
  try NamedTupleNew(PntT, []); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('P3.__new__() missing 3 required positional arguments: ''x'', ''y'', and ''z''',
    EMsg, 'namedtuple missing3 msg golden');
  { validation }
  ResetCatch;
  try NamedTupleTypeOf('1bad', ['x'], nil, False); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Type names and field names must be valid identifiers: ''1bad''',
    EMsg, 'namedtuple bad typename msg golden');
  ResetCatch;
  try NamedTupleTypeOf('P', ['class'], nil, False); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Type names and field names cannot be a keyword: ''class''',
    EMsg, 'namedtuple keyword field msg golden');
  ResetCatch;
  try NamedTupleTypeOf('P', ['_x'], nil, False); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Field names cannot start with an underscore: ''_x''',
    EMsg, 'namedtuple underscore field msg golden');
  ResetCatch;
  try NamedTupleTypeOf('P', ['x', 'x'], nil, False); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Encountered duplicate field name: ''x''', EMsg,
    'namedtuple dup field msg golden');
  PntT := NamedTupleTypeOf('P', ['class', '_x', 'x', 'x'], nil, True);
  CheckStrings(['_0', '_1', 'x', '_3'], NamedTupleFields(PntT),
    'namedtuple rename golden');
  NVs := nil;
  SetLength(NVs, 2);
  NVs[0] := NamedDouble(1);
  NVs[1] := NamedDouble(2);
  ResetCatch;
  try NamedTupleTypeOf('P', ['x'], NVs, False); except on E: ECollectionsError do begin CaughtFlag := True; EMsg := E.Message; end; end;
  CheckStrEq('Got more default values than field names', EMsg,
    'namedtuple too-many-defaults msg golden');
  SampT := NamedTupleTypeFromFieldString('Samp', 's v', nil, False);
  Pnt := NamedTupleMake(SampT,
    [NamedString('a"b'), NamedDouble(1.5)]);
  CheckStrEq('Samp(s=' + Chr(39) + 'a"b' + Chr(39) + ', v=1.5)',
    NamedTupleRepr(Pnt), 'namedtuple string repr golden');


  TestDequeGoldens;
  TestDequeTypes;
  TestNamedValues;
  TestUserStringLetters;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
