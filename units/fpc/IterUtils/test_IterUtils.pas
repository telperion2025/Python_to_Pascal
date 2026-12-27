program test_IterUtils;

{ Console test runner for the IterUtils unit.
  Golden values were generated from real CPython 3.12 (itertools) on
  2026-12-06, plus 3000 recorded cases in itertools_goldens.inc
  (src/itertools_goldens.py) and 3000 in iterators_goldens.inc for the
  iterators over any type (src/iterators_goldens.py). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MathX, Json, PyTypes, PyErrors, IterUtils;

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

procedure CheckRows(const ExpectedFlat: array of Double;
  RowLen: Integer; const Actual: TDoubleArrays;
  const What: string);
var
  I, J: Integer;
  Ok: Boolean;
begin
  Ok := (RowLen > 0) and
    (Length(Actual) * RowLen = Length(ExpectedFlat));
  if Ok then
    for I := 0 to High(Actual) do
    begin
      if Length(Actual[I]) <> RowLen then
        Ok := False;
      for J := 0 to RowLen - 1 do
        if Ok and (Actual[I][J] <> ExpectedFlat[I * RowLen + J]) then
          Ok := False;
    end;
  Check(Ok, What);
end;

function LessThan3(const X: Double): Boolean;
begin
  Result := X < 3;
end;

function IsOdd(const X: Double): Boolean;
begin
  Result := Trunc(X) mod 2 <> 0;
end;

function MulFunc(const A, B: Double): Double;
begin
  Result := A * B;
end;

function PowFunc(const A, B: Double): Double;
begin
  Result := MathX.Pow(A, B);
end;

function DecadeKey(const X: Double): Double;
begin
  Result := Trunc(X / 10);
end;

var
  R: TDoubleArray;
  Rows: TDoubleArrays;
  Groups: TGroupArray;
  Pairs: TDoubleArrays;
  Singles: TDoubleArrays;

{$I itertools_goldens.inc}

function ItSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function ItHex(const H: string): Double;
var
  Bits: QWord;
begin
  Bits := QWord(StrToInt64('$' + H));
  Move(Bits, Result, SizeOf(Double));
end;

function ItList(const S: string): TDoubleArray;
var
  P: TStringArray;
  I: Integer;
begin
  Result := nil;
  P := ItSplit(S, ',');
  SetLength(Result, Length(P));
  for I := 0 to High(P) do
    Result[I] := ItHex(P[I]);
end;

{ a list of lists joined by ';' (an empty string is no lists; an
  empty list between separators is kept) }
function ItLists(const S: string): TDoubleArrays;
var
  P: TStringArray;
  I, Start: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  P := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = ';') then
    begin
      SetLength(P, Length(P) + 1);
      P[High(P)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
  SetLength(Result, Length(P));
  for I := 0 to High(P) do
    Result[I] := ItList(P[I]);
end;

function ItShow(const A: TDoubleArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + PythonFloatRepr(A[I]);
  end;
end;

function ItShow2(const R: TDoubleArrays): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(R) do
  begin
    if I > 0 then
      Result := Result + '|';
    Result := Result + ItShow(R[I]);
  end;
end;

function PredPos(const X: Double): Boolean;
begin
  Result := X > 0;
end;

function PredLt2(const X: Double): Boolean;
begin
  Result := X < 2;
end;

function PredInt(const X: Double): Boolean;
begin
  Result := X = Int(X);
end;

function FnAdd(const A, B: Double): Double;
begin
  Result := A + B;
end;

function FnMul(const A, B: Double): Double;
begin
  Result := A * B;
end;

function FnSub(const A, B: Double): Double;
begin
  Result := A - B;
end;

{ Python max(a, b)/min(a, b): the first argument wins ties }
function FnMax(const A, B: Double): Double;
begin
  if B > A then
    Result := B
  else
    Result := A;
end;

function FnMin(const A, B: Double): Double;
begin
  if B < A then
    Result := B
  else
    Result := A;
end;

{ float(math.floor(x)) }
function KeyFloor(const X: Double): Double;
begin
  Result := System.Int(X);
  if X < Result then
    Result := Result - 1.0;
  if Result = 0 then
    Result := 0.0;
end;

function KeyAbs(const X: Double): Double;
begin
  Result := Abs(X);
end;

function CopySignD(X, Y: Double): Double;
var
  Bits: QWord;
begin
  X := Abs(X);
  Move(Y, Bits, SizeOf(Bits));
  if (Bits shr 63) = 1 then
    Result := -X
  else
    Result := X;
end;

{ Python float floor division x // 2 (floatobject.c _float_div_mod) }
function KeyHalf(const X: Double): Double;
const
  W = 2.0;
var
  Md, Dv, FloorDiv: Double;
begin
  Md := MathX.Fmod(X, W);
  Dv := (X - Md) / W;
  if Md <> 0 then
  begin
    if (W < 0) <> (Md < 0) then
      Dv := Dv - 1.0;
  end;
  if Dv <> 0 then
  begin
    FloorDiv := System.Int(Dv);
    if Dv < FloorDiv then
      FloorDiv := FloorDiv - 1.0;
    if Dv - FloorDiv > 0.5 then
      FloorDiv := FloorDiv + 1.0;
  end
  else
    FloorDiv := CopySignD(0.0, X / W);
  Result := FloorDiv;
end;

function ItPred(const N: string): TUnaryFunc;
begin
  if N = 'pos' then
    Result := @PredPos
  else if N = 'lt2' then
    Result := @PredLt2
  else
    Result := @PredInt;
end;

function ItFunc(const N: string): TBinaryFunc;
begin
  if N = 'add' then
    Result := @FnAdd
  else if N = 'mul' then
    Result := @FnMul
  else if N = 'sub' then
    Result := @FnSub
  else if N = 'max' then
    Result := @FnMax
  else
    Result := @FnMin;
end;

function ItRun(const Op: string): string;
var
  F: TStringArray;
  R: TDoubleArray;
  RR: TDoubleArrays;
  G: TGroupArray;
  I: Integer;
  Key: TKeyFunc;
begin
  F := ItSplit(Op + #1, #1);
  if F[0] = 'count' then
  begin
    CountN(ItHex(F[1]), ItHex(F[2]), StrToInt(F[3]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'cycle' then
  begin
    CycleN(ItList(F[1]), StrToInt(F[2]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'repeat' then
  begin
    RepeatValue(ItHex(F[1]), StrToInt(F[2]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'acc' then
  begin
    Accumulate(ItList(F[1]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'acci' then
  begin
    AccumulateInitial(ItList(F[1]), ItHex(F[2]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'accf' then
  begin
    AccumulateFunc(ItList(F[1]), ItFunc(F[2]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'accfi' then
  begin
    AccumulateFuncInitial(ItList(F[1]), ItFunc(F[2]), ItHex(F[3]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'chain' then
  begin
    ChainAll(ItLists(F[1]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'comb' then
  begin
    Combinations(ItList(F[1]), StrToInt(F[2]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'cwr' then
  begin
    CombinationsWithReplacement(ItList(F[1]), StrToInt(F[2]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'perm' then
  begin
    Permutations(ItList(F[1]), StrToInt(F[2]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'permall' then
  begin
    Permutations(ItList(F[1]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'product' then
  begin
    Product(ItLists(F[1]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'compress' then
  begin
    Compress(ItList(F[1]), ItList(F[2]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'dropwhile' then
  begin
    DropWhile(ItPred(F[2]), ItList(F[1]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'takewhile' then
  begin
    TakeWhile(ItPred(F[2]), ItList(F[1]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'filterfalse' then
  begin
    FilterFalse(ItPred(F[2]), ItList(F[1]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'groupby' then
  begin
    if F[2] = 'floor' then
      Key := @KeyFloor
    else if F[2] = 'abs' then
      Key := @KeyAbs
    else if F[2] = 'half' then
      Key := @KeyHalf
    else
      Key := nil;
    GroupBy(ItList(F[1]), Key, G);
    Result := '';
    for I := 0 to High(G) do
    begin
      if I > 0 then
        Result := Result + '|';
      Result := Result + PythonFloatRepr(G[I].Key) + ':' +
        ItShow(G[I].Items);
    end;
  end
  else if F[0] = 'islice' then
  begin
    Islice(ItList(F[1]), StrToInt(F[2]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'isliceR' then
  begin
    IsliceRange(ItList(F[1]), StrToInt(F[2]), StrToInt(F[3]),
      StrToInt(F[4]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'starmap' then
  begin
    Starmap(ItFunc(F[2]), ItLists(F[1]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'tee' then
  begin
    Tee(ItList(F[1]), StrToInt(F[2]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'ziplong' then
  begin
    ZipLongestAll(ItLists(F[1]), ItHex(F[2]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'pairwise' then
  begin
    Pairwise(ItList(F[1]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'batched' then
  begin
    Batched(ItList(F[1]), StrToInt(F[2]), RR);
    Result := ItShow2(RR);
  end
  else
    Result := 'BAD OP ' + F[0];
end;

{ ---- TIterTools: the cases of src/iterators_goldens.py ---- }

{$I iterators_goldens.inc}

type
  TStrings = specialize TArray<string>;
  TTools = TStrIterTools;
  TStrIter = specialize IPyIterator<string>;
  TRowIter = specialize IPyIterator<TStrings>;

  { an iterator that logs what it is asked, as class Source there }
  generic TSource<T> = class(specialize TPyIterator<T>)
  public type
    TShow = function(const X: T): string;
  private
    FName: string;
    FItems: specialize TArray<T>;
    FIndex: Integer;
    FShow: TShow;
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(const Name: string; const Items: array of T;
      Show: TShow);
  end;

var
  Trace: string;

procedure Log(const S: string);
begin
  if Trace <> '' then
    Trace := Trace + ' ';
  Trace := Trace + S;
end;

constructor TSource.Create(const Name: string; const Items: array of T;
  Show: TShow);
var
  I: Integer;
begin
  inherited Create;
  FName := Name;
  SetLength(FItems, Length(Items));
  for I := 0 to High(Items) do
    FItems[I] := Items[I];
  FShow := Show;
end;

function TSource.GetNext(out Value: T): Boolean;
begin
  Value := Default(T);
  Result := FIndex < Length(FItems);
  if not Result then
  begin
    Log(FName + '<!');
    Exit;
  end;
  Value := FItems[FIndex];
  Inc(FIndex);
  Log(FName + '<' + FShow(Value));
end;

type
  TStrSource = specialize TSource<string>;

function ShowStr(const S: string): string;
begin
  Result := S;
end;

function ShowBool(const B: Boolean): string;
begin
  if B then
    Result := '1'
  else
    Result := '0';
end;

var
  SourceCount: Integer;

{ the sources of chain.from_iterable are named a, b, ... in order }
function ShowSource(const S: TStrIter): string;
begin
  Result := Chr(Ord('a') + SourceCount);
  Inc(SourceCount);
end;

function ShowRow(const R: TStrings): string;
begin
  Result := '(' + string.Join(',', R) + ')';
end;

function JoinPlus(const A, B: string): string;
begin
  Result := A + '+' + B;
end;

function IsLong(const S: string): Boolean;
begin
  Result := Length(S) > 1;
end;

function KeyLen(const S: string): Integer;
begin
  Result := Length(S);
end;

type
  { callbacks that are methods }
  TCallbacks = class
    Separator: string;
    function Join(const A, B: string): string;
    function HasA(const S: string): Boolean;
    function First(const S: string): string;
    function JoinAll(const Args: array of string): string;
  end;

function TCallbacks.Join(const A, B: string): string;
begin
  Result := A + Separator + B;
end;

function TCallbacks.HasA(const S: string): Boolean;
begin
  Result := Pos('a', S) > 0;
end;

function TCallbacks.First(const S: string): string;
begin
  Result := Copy(S, 1, 1);
end;

function TCallbacks.JoinAll(const Args: array of string): string;
begin
  Result := string.Join(Separator, Args);
end;

procedure Pull(const It: TStrIter);
begin
  if It.MoveNext then
    Log('>' + It.Current)
  else
    Log('>!');
end;

procedure PullRow(const It: TRowIter);
begin
  if It.MoveNext then
    Log('>' + ShowRow(It.Current))
  else
    Log('>!');
end;

{ 'n:x,y,...' }
function ReadList(const S: string): TStrings;
var
  P: Integer;
begin
  P := Pos(':', S);
  if Copy(S, 1, P - 1) = '0' then
    Exit(nil);
  { TStringHelper.Split leaves out a last empty part }
  Result := Copy(S, P + 1, MaxInt).Split([',']);
  if Length(Result) < StrToInt(Copy(S, 1, P - 1)) then
    SetLength(Result, StrToInt(Copy(S, 1, P - 1)));
end;

function ReadSources(const S: string): TTools.TIters;
var
  Parts: TStrings;
  I: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  Parts := S.Split([';']);
  SetLength(Result, Length(Parts));
  for I := 0 to High(Parts) do
    Result[I] := TStrSource.Create(Chr(Ord('a') + I), ReadList(Parts[I]),
      @ShowStr);
end;

function ReadNum(const S: string): Int64;
begin
  if S = 'N' then
    Result := IterNone
  else
    Result := StrToInt64(S);
end;

{ the script of a groupby case: g is next() of the groupby, i and p of
  the last group and of the one before }
type
  generic TShowKey<K> = function(const X: K): string;

generic procedure RunGroupBy<K>(const Script: string;
  const Groups: specialize IPyIterator<specialize TIterGroup<string, K>>;
  ShowKey: specialize TShowKey<K>);
var
  Ch: Char;
  Group, Prev: TStrIter;
begin
  Group := nil;
  Prev := nil;
  for Ch in Script do
    if Ch = 'g' then
    begin
      if Groups.MoveNext then
      begin
        Log('>' + ShowKey(Groups.Current.Key) + ':');
        Prev := Group;
        Group := Groups.Current.Group;
      end
      else
        Log('>!');
    end
    else if (Ch = 'i') and (Group <> nil) then
      Pull(Group)
    else if (Ch = 'p') and (Prev <> nil) then
      Pull(Prev);
end;

function ShowInt(const I: Integer): string;
begin
  Result := IntToStr(I);
end;

procedure RunIterCase(const Op: string; Calls: TCallbacks);
type
  TIterSource = specialize TSource<TStrIter>;
  TBoolSource = specialize TSource<Boolean>;
  TByLen = specialize TGroupByTools<string, Integer>;
  TByFirst = specialize TGroupByTools<string, string>;
var
  F: TStrings;
  Src, It: TStrIter;
  Rows: TRowIter;
  Sources, Tees: TTools.TIters;
  Outer: specialize IPyIterator<TStrIter>;
  Flags: array of Boolean;
  Selectors: specialize IPyIterator<Boolean>;
  I: Integer;
  Ch: Char;
begin
  F := Op.Split([#1]);
  if Length(F) < 4 then
    SetLength(F, 4);
  Src := nil;
  It := nil;
  Rows := nil;
  case F[0] of
    'repeat', 'chain', 'chain_from', 'product', 'zip_longest':
      Sources := nil;
  else
    Src := TStrSource.Create('a', ReadList(F[2]), @ShowStr);
  end;
  case F[0] of
    'chain', 'chain_from', 'product', 'zip_longest':
      Sources := ReadSources(F[2]);
  end;
  case F[0] of
    'cycle':
      It := TTools.Cycle(Src);
    'repeat':
      if F[3] = 'N' then
        It := TTools.RepeatValue(F[2])
      else
        It := TTools.RepeatValue(F[2], StrToInt(F[3]));
    'accumulate':
      It := TTools.Accumulate(Src, @JoinPlus);
    'accumulate_initial':
      It := TTools.Accumulate(Src, @Calls.Join, F[3]);
    'chain':
      It := TTools.Chain(Sources);
    'chain_from':
      begin
        SourceCount := 0;
        Outer := TIterSource.Create('S', Sources, @ShowSource);
        It := TTools.ChainFromIterable(Outer);
      end;
    'combinations':
      Rows := TTools.Combinations(Src, ReadNum(F[3]));
    'combinations_wr':
      Rows := TTools.CombinationsWithReplacement(Src, ReadNum(F[3]));
    'permutations':
      if F[3] = 'N' then
        Rows := TTools.Permutations(Src)
      else
        Rows := TTools.Permutations(Src, ReadNum(F[3]));
    'product':
      Rows := TTools.Product(Sources, StrToInt(F[3]));
    'compress':
      begin
        Flags := nil;
        SetLength(Flags, Length(F[3]));
        for I := 0 to High(Flags) do
          Flags[I] := F[3][I + 1] = '1';
        Selectors := TBoolSource.Create('s', Flags, @ShowBool);
        It := TTools.Compress(Src, Selectors);
      end;
    'dropwhile':
      if F[3] = 'long' then
        It := TTools.DropWhile(@IsLong, Src)
      else
        It := TTools.DropWhile(@Calls.HasA, Src);
    'takewhile':
      if F[3] = 'long' then
        It := TTools.TakeWhile(@IsLong, Src)
      else
        It := TTools.TakeWhile(@Calls.HasA, Src);
    'filterfalse':
      if F[3] = 'long' then
        It := TTools.FilterFalse(@IsLong, Src)
      else
        It := TTools.FilterFalse(@Calls.HasA, Src);
    'islice':
      It := TTools.Islice(Src, ReadNum(F[3]));
    'islice3':
      It := TTools.Islice(Src, ReadNum(F[3]), ReadNum(F[4]),
        ReadNum(F[5]));
    'pairwise':
      Rows := TTools.Pairwise(Src);
    'batched':
      Rows := TTools.Batched(Src, StrToInt(F[3]));
    'zip_longest':
      Rows := TTools.ZipLongest(Sources, F[3]);
    'tee':
      begin
        Tees := TTools.Tee(Src, StrToInt(F[3]));
        for Ch in F[1] do
          Pull(Tees[Ord(Ch) - Ord('0')]);
        Exit;
      end;
    'groupby_len':
      begin
        specialize RunGroupBy<Integer>(F[1],
          TByLen.GroupBy(Src, @KeyLen), @ShowInt);
        Exit;
      end;
    'groupby_first':
      begin
        specialize RunGroupBy<string>(F[1],
          TByFirst.GroupBy(Src, @Calls.First), @ShowStr);
        Exit;
      end;
  else
    raise Exception.Create('unknown operation ' + F[0]);
  end;
  for I := 1 to StrToInt(F[1]) do
    if It <> nil then
      Pull(It)
    else
      PullRow(Rows);
end;

procedure TestIterGoldens;
var
  I: Integer;
  Calls: TCallbacks;
begin
  Calls := TCallbacks.Create;
  Calls.Separator := '+';
  for I := 0 to IterGoldenCount - 1 do
  begin
    Trace := '';
    try
      RunIterCase(IterGoldenOps[I], Calls);
    except
      on E: EPyValueError do
        Log('ERR ' + E.Message);
    end;
    Check(Trace = IterGoldenExpected[I], 'iterator golden ' +
      StringReplace(IterGoldenOps[I], #1, ' ', [rfReplaceAll]) + ': ' +
      Trace + ' <> ' + IterGoldenExpected[I]);
  end;
  Calls.Free;
end;

{ ---- TIterTools with other element types ---- }

type
  TPoint = record
    Name: string;
    X: Integer;
  end;
  TPointTools = specialize TIterTools<TPoint>;
  TByPoint = specialize TGroupByTools<Int64, TPoint>;

function PointOf(const N: Int64): TPoint;
begin
  Result.Name := 'p' + IntToStr(N div 2);
  Result.X := N div 2;
end;

function SamePoint(const A, B: TPoint): Boolean;
begin
  Result := (A.Name = B.Name) and (A.X = B.X);
end;

function AddInts(const A, B: Int64): Int64;
begin
  Result := A + B;
end;

procedure TestIterTypes;
var
  Text: string;
  Calls: TCallbacks;
  Objs: array[0..2] of TObject;
  O: TObject;
  Row: specialize TArray<TObject>;
  Points: TPointTools.IIter;
  P: TPoint;
  G: TByPoint.TGroup;
  N: Int64;
  D: Double;
  S: string;
  Ts: TIntIterTools.TIters;
  Count: Integer;
begin
  { for S in ...; the function a method of an object }
  Calls := TCallbacks.Create;
  Calls.Separator := '-';
  S := '';
  for S in TTools.Starmap(@Calls.JoinAll,
    TTools.Pairwise(TTools.Iter(['a', 'b', 'c']))) do
    Log(S);
  Check(S = 'b-c', 'starmap with a method');
  Calls.Free;

  { objects: the same objects come out, and stay the caller's }
  for Count := 0 to 2 do
    Objs[Count] := TObject.Create;
  Count := 0;
  for O in TObjIterTools.Chain([TObjIterTools.Iter(Objs),
    TObjIterTools.Iter([Objs[1]])]) do
  begin
    Check(O = Objs[Count - 2 * Ord(Count = 3)], 'chain of objects');
    Inc(Count);
  end;
  Check(Count = 4, 'chain of objects: length');
  Count := 0;
  for Row in TObjIterTools.Combinations(TObjIterTools.Iter(Objs), 2) do
  begin
    Check(Row[0] <> Row[1], 'combinations of objects');
    Inc(Count);
  end;
  Check(Count = 3, 'combinations of objects: length');
  for Count := 0 to 2 do
    Objs[Count].Free;

  { records }
  Points := TPointTools.Cycle(TPointTools.Iter([PointOf(2),
    PointOf(4)]));
  S := '';
  for P in TPointTools.Islice(Points, 1, 4) do
    S := S + P.Name + ' ';
  Check(S = 'p2 p1 p2 ', 'islice of cycle of records');
  S := '';
  for G in TByPoint.GroupBy(TIntIterTools.Islice(CountInt(1), 4),
    @PointOf, @SamePoint) do
    S := S + G.Key.Name + ':' + IntToStr(Length(G.Group.ToArray)) + ' ';
  Check(S = 'p0:1 p1:2 p2:1 ', 'groupby with a record key');
  S := '';
  try
    for G in TByPoint.GroupBy(TIntIterTools.Iter([1, 2]), @PointOf) do
      S := S + G.Key.Name;
  except
    on E: EPyTypeError do
      S := E.Message;
  end;
  Check(S = 'this type needs a function that compares it',
    'a record key without a comparison');

  { count }
  S := '';
  for N in TIntIterTools.Accumulate(TIntIterTools.Islice(
    CountInt(10, -3), 4), @AddInts) do
    S := S + IntToStr(N) + ' ';
  Check(S = '10 17 21 22 ', 'accumulate(islice(count(10, -3), 4))');
  S := '';
  for D in TFloatIterTools.Islice(CountFloat(0.1, 0.1), 4) do
    S := S + PythonFloatRepr(D) + ' ';
  Check(S = '0.1 0.2 0.30000000000000004 0.4 ', 'count(0.1, 0.1)');
  S := '';
  try
    for N in CountInt(High(Int64) - 1) do
      S := S + IntToStr(N) + ' ';
  except
    on E: EPyOverflowError do
      S := S + '!';
  end;
  Check(S = '9223372036854775806 9223372036854775807 !',
    'count past Int64');

  { accumulate without a function, and filterfalse(None) }
  S := '';
  for N in TIntSumTools.Accumulate(TIntIterTools.Iter([1, 2, 3, 4])) do
    S := S + IntToStr(N) + ' ';
  for N in TIntSumTools.Accumulate(TIntIterTools.Iter([1, 2]), 100) do
    S := S + IntToStr(N) + ' ';
  Check(S = '1 3 6 10 100 101 103 ', 'accumulate of ints');
  S := '';
  for Text in TStrSumTools.Accumulate(TStrIterTools.Iter(['a', 'b', 'c'])) do
    S := S + Text + ' ';
  for D in TFloatSumTools.Accumulate(TFloatIterTools.Iter([0.1, 0.2, 0.3])) do
    S := S + Json.PythonFloatRepr(D) + ' ';
  Check(S = 'a ab abc 0.1 0.30000000000000004 0.6000000000000001 ',
    'accumulate of strings and floats');
  S := '';
  for N in TIntIterTools.FilterFalse(TIntIterTools.Iter([0, 1, 0, -2])) do
    S := S + IntToStr(N) + ' ';
  for Text in TStrIterTools.FilterFalse(TStrIterTools.Iter(['', 'x', ''])) do
    S := S + '<' + Text + '> ';
  for D in TFloatIterTools.FilterFalse(TFloatIterTools.Iter(
    [-0.0, MathX.NaN, 1.5, 0.0])) do
    S := S + Json.PythonFloatRepr(D) + ' ';
  Check(S = '0 0 <> <> -0.0 0.0 ', 'filterfalse(None)');

  { a tee whose iterators are far apart }
  Ts := TIntIterTools.Tee(TIntIterTools.Islice(CountInt, 300000));
  N := 0;
  for N in Ts[0] do ;
  Check(N = 299999, 'tee, first');
  Check(Length(Ts[1].ToArray) = 300000, 'tee, second');
end;

procedure TestGoldens;
var
  N: Integer;
  Got: string;
begin
  for N := 0 to ItGoldenCount - 1 do
  begin
    try
      Got := ItRun(ItGoldenOps[N]);
    except
      on E: EIterError do
        Got := 'ERR ' + E.Message;
    end;
    if Got <> ItGoldenExpected[N] then
      Check(False, Format('golden %d %s (expected [%s], got [%s])',
        [N, StringReplace(ItGoldenOps[N], #1, ' ', [rfReplaceAll]),
         ItGoldenExpected[N], Got]))
    else
      Check(True, '');
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  // === count / cycle / repeat ===

  CountN(10, 5, 4, R);
  CheckArray([10, 15, 20, 25], R, 'count golden');
  CycleN([1, 2], 5, R);
  CheckArray([1, 2, 1, 2, 1], R, 'cycle golden');
  CycleN([], 5, R);
  Check(Length(R) = 0, 'cycle empty golden');
  RepeatValue(7, -1, R);
  Check(Length(R) = 0, 'repeat negative golden');
  RepeatValue(7, 3, R);
  CheckArray([7, 7, 7], R, 'repeat golden');

  // === accumulate ===

  Accumulate([1, 2, 3, 4], R);
  CheckArray([1, 3, 6, 10], R, 'accumulate golden');
  AccumulateInitial([1, 2], 100, R);
  CheckArray([100, 101, 103], R, 'accumulate initial golden');
  AccumulateFunc([1, 2, 3, 4], @MulFunc, R);
  CheckArray([1, 2, 6, 24], R, 'accumulate func golden');
  AccumulateFuncInitial([1, 2], @MulFunc, 10, R);
  CheckArray([10, 10, 20], R, 'accumulate func+initial golden');
  Accumulate([], R);
  Check(Length(R) = 0, 'accumulate empty golden');

  // === chain ===

  Chain2([1, 2], [3], R);
  CheckArray([1, 2, 3], R, 'chain2 golden');
  SetLength(Singles, 3);
  Singles[0] := nil; SetLength(Singles[0], 2);
  Singles[0][0] := 1; Singles[0][1] := 2;
  Singles[1] := nil; SetLength(Singles[1], 1);
  Singles[1][0] := 3;
  Singles[2] := nil;
  ChainAll(Singles, R);
  CheckArray([1, 2, 3], R, 'chain all golden');

  // === combinations / permutations / product ===

  Combinations([10, 20, 30, 40], 2, Rows);
  CheckRows([10, 20, 10, 30, 10, 40, 20, 30, 20, 40, 30, 40], 2, Rows,
    'combinations golden');
  Combinations([1, 2], 0, Rows);
  Check((Length(Rows) = 1) and (Length(Rows[0]) = 0),
    'combinations r=0 golden');
  Combinations([1, 2], 5, Rows);
  Check(Length(Rows) = 0, 'combinations r>len golden');
  CombinationsWithReplacement([10, 20, 30], 2, Rows);
  CheckRows([10, 10, 10, 20, 10, 30, 20, 20, 20, 30, 30, 30], 2, Rows,
    'combinations_with_replacement golden');
  Permutations([10, 20, 30], 2, Rows);
  CheckRows([10, 20, 10, 30, 20, 10, 20, 30, 30, 10, 30, 20], 2, Rows,
    'permutations r=2 golden');
  Permutations([1, 2, 3], Rows);
  CheckRows([1, 2, 3, 1, 3, 2, 2, 1, 3, 2, 3, 1, 3, 1, 2, 3, 2, 1], 3,
    Rows, 'permutations full golden');

  SetLength(Pairs, 2);
  Pairs[0] := nil; SetLength(Pairs[0], 2);
  Pairs[0][0] := 1; Pairs[0][1] := 2;
  Pairs[1] := nil; SetLength(Pairs[1], 2);
  Pairs[1][0] := 3; Pairs[1][1] := 4;
  Product(Pairs, Rows);
  CheckRows([1, 3, 1, 4, 2, 3, 2, 4], 2, Rows, 'product golden');
  SetLength(Pairs, 0);
  Product(Pairs, Rows);
  Check((Length(Rows) = 1) and (Length(Rows[0]) = 0),
    'product no inputs golden');
  SetLength(Pairs, 2);
  Pairs[0] := nil; SetLength(Pairs[0], 2);
  Pairs[0][0] := 1; Pairs[0][1] := 2;
  Pairs[1] := nil;
  Product(Pairs, Rows);
  Check(Length(Rows) = 0, 'product empty input golden');

  // === compress / predicates ===

  Compress([10, 20, 30, 40], [1, 0, 1], R);
  CheckArray([10, 30], R, 'compress golden');
  DropWhile(@LessThan3, [1, 2, 3, 1], R);
  CheckArray([3, 1], R, 'dropwhile golden');
  TakeWhile(@LessThan3, [1, 2, 3, 1], R);
  CheckArray([1, 2], R, 'takewhile golden');
  FilterFalse(@IsOdd, [1, 2, 3, 4], R);
  CheckArray([2, 4], R, 'filterfalse golden');
  FilterFalse(nil, [0, 1, 2, 0, 3], R);
  CheckArray([0, 0], R, 'filterfalse none golden');

  // === groupby ===

  GroupBy([1, 1, 2, 3, 3, 1], Groups);
  Check((Length(Groups) = 4) and (Groups[0].Key = 1) and
    (Groups[1].Key = 2) and (Groups[2].Key = 3) and
    (Groups[3].Key = 1) and (Length(Groups[0].Items) = 2) and
    (Length(Groups[2].Items) = 2), 'groupby golden');
  GroupBy([10, 11, 20, 21], @DecadeKey, Groups);
  Check((Length(Groups) = 2) and (Groups[0].Key = 1) and
    (Groups[1].Key = 2) and (Length(Groups[0].Items) = 2) and
    (Groups[1].Items[1] = 21), 'groupby key golden');

  // === islice ===

  IsliceRange([0, 1, 2, 3, 4, 5], 1, 5, 2, R);
  CheckArray([1, 3], R, 'islice range golden');
  Islice([0, 1, 2, 3], 2, R);
  CheckArray([0, 1], R, 'islice stop golden');

  // === starmap / tee / zip_longest / pairwise / batched ===

  SetLength(Pairs, 2);
  Pairs[0] := nil; SetLength(Pairs[0], 2);
  Pairs[0][0] := 2; Pairs[0][1] := 3;
  Pairs[1] := nil; SetLength(Pairs[1], 2);
  Pairs[1][0] := 2; Pairs[1][1] := 4;
  Starmap(@PowFunc, Pairs, R);
  CheckArray([8, 16], R, 'starmap golden');

  Tee([1, 2, 3], 2, Rows);
  CheckRows([1, 2, 3, 1, 2, 3], 3, Rows, 'tee golden');

  ZipLongest2([1, 2, 3], [10], -1, Rows);
  CheckRows([1, 10, 2, -1, 3, -1], 2, Rows, 'zip_longest fill golden');
  Pairwise([1, 2, 3, 4], Rows);
  CheckRows([1, 2, 2, 3, 3, 4], 2, Rows, 'pairwise golden');

  Batched([1, 2, 3, 4, 5], 2, Rows);
  Check((Length(Rows) = 3) and (Length(Rows[0]) = 2) and
    (Length(Rows[1]) = 2) and (Length(Rows[2]) = 1) and
    (Rows[2][0] = 5), 'batched golden');
  BatchedStrict([1, 2, 3, 4], 2, Rows);
  Check(Length(Rows) = 2, 'batched strict exact fit golden');

  // === Errors ===

  try
    Combinations([1, 2], -1, Rows);
    Check(False, 'combinations r<0 raises (no exception)');
  except
    on E: EIterError do
      Check(E.Message = 'r must be non-negative',
        'combinations r<0 raises');
  end;
  try
    IsliceRange([0, 1, 2], -1, 2, 1, R);
    Check(False, 'islice negative raises (no exception)');
  except
    on E: EIterError do
      Check(E.Message =
        'Indices for islice() must be None or an integer: 0 <= x <= sys.maxsize.',
        'islice negative raises');
  end;
  try
    IsliceRange([0, 1, 2], 0, 3, -1, R);
    Check(False, 'islice neg step raises (no exception)');
  except
    on E: EIterError do
      Check(E.Message =
        'Step for islice() must be a positive integer or None.',
        'islice neg step raises');
  end;
  try
    BatchedStrict([1, 2, 3], 2, Rows);
    Check(False, 'batched strict incomplete raises (no exception)');
  except
    on E: EIterError do
      Check(E.Message = 'batched(): incomplete batch',
        'batched strict incomplete raises');
  end;
  try
    Batched([1], 0, Rows);
    Check(False, 'batched n=0 raises (no exception)');
  except
    on E: EIterError do
      Check(E.Message = 'n must be at least one',
        'batched n=0 raises');
  end;

  TestGoldens;
  TestIterGoldens;
  TestIterTypes;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
