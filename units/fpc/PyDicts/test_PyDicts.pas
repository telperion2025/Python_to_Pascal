program test_PyDicts;

{ Tests for the unit PyDicts: the random sessions of real CPython 3.12 in
  pydicts_goldens.inc (src/pydicts_goldens.py), and by hand the types,
  functions and descendants that the sessions leave out, with results of
  CPython 3.12.13. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, PyErrors, IterUtils, CollectionsX, PyDicts;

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

procedure CheckStrEq(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

{ ---- the sessions of src/pydicts_goldens.py ---- }

{$I pydicts_goldens.inc}

type
  { the collections d and e of a session, and the iterator of d }
  generic TSession<K> = class
  public type
    TMap = specialize TPyMapping<K, Int64>;
    TDict = specialize TPyDict<K, Int64>;
    TDefault = specialize TPyDefaultDict<K, Int64>;
    TOrdered = specialize TPyOrderedDict<K, Int64>;
    TCount = specialize TPyCounter<K, Int64>;
    TChain = specialize TPyChainMap<K, Int64>;
    TUser = specialize TPyUserDict<K, Int64>;
    TList = specialize TPyUserList<K>;
    TPair = specialize TPyPair<K, Int64>;
    TKeys = specialize TArray<K>;
    TPairs = specialize TArray<TPair>;
    IKeys = specialize IPyIterator<K>;
    IPairs = specialize IPyIterator<TPair>;
    TParse = function(const S: string): K;
  private
    FD, FE: TMap;
    FL, FM: TList;          { d and e of a session with lists }
    FAll: array of TObject;
    FKeys: IKeys;
    FPairs: IPairs;
    FParse: TParse;
    FCompare: TList.TCompare;
    function Keep(Map: TMap): TMap;
    function KeepList(List: TList): TList;
    function ReprAndFree(Obj: TObject): string;
    function KeyRepr(const Key: K): string;
    function PairRepr(const Item: TPair): string;
    function KeysRepr(const Keys: array of K): string;
    function PairsRepr(const Pairs: array of TPair): string;
    function ParseKeys(const F: TStringArray; First: Integer):
      TKeys;
    function ParsePairs(const F: TStringArray; First, Count: Integer):
      TPairs;
    function Make(const Name: string; const Items: TPairs): TMap;
    procedure MakeChain(const F: TStringArray);
    function NextItem: string;
    function ApplyMap(const F: TStringArray): string;
    function ApplyDict(const F: TStringArray): string;
    function ApplyCounter(const F: TStringArray): string;
    function ApplyWrapper(const F: TStringArray): string;
    function ApplyList(const F: TStringArray): string;
  public
    constructor Create(Parse: TParse; Compare: TList.TCompare);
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

function ZeroFactory: Int64;
begin
  Result := 0;
end;

constructor TSession.Create(Parse: TParse; Compare: TList.TCompare);
begin
  inherited Create;
  FParse := Parse;
  FCompare := Compare;
end;

destructor TSession.Destroy;
var
  I: Integer;
begin
  FKeys := nil;
  FPairs := nil;
  for I := 0 to High(FAll) do
    FAll[I].Free;
  inherited Destroy;
end;

{ the maps of a ChainMap are shared, so all live to the end }
function TSession.Keep(Map: TMap): TMap;
begin
  SetLength(FAll, Length(FAll) + 1);
  FAll[High(FAll)] := Map;
  Result := Map;
end;

function TSession.KeepList(List: TList): TList;
begin
  SetLength(FAll, Length(FAll) + 1);
  FAll[High(FAll)] := List;
  Result := List;
end;

function TSession.ReprAndFree(Obj: TObject): string;
begin
  Result := Obj.ToString;
  Obj.Free;
end;

function TSession.KeyRepr(const Key: K): string;
begin
  Result := CollectionsX.ValueRepr(TypeInfo(K), @Key);
end;

function TSession.PairRepr(const Item: TPair): string;
begin
  Result := '(' + KeyRepr(Item.Key) + ', ' + IntToStr(Item.Value) + ')';
end;

function TSession.KeysRepr(const Keys: array of K): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Keys) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + KeyRepr(Keys[I]);
  end;
  Result := '[' + Result + ']';
end;

function TSession.PairsRepr(const Pairs: array of TPair): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Pairs) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PairRepr(Pairs[I]);
  end;
  Result := '[' + Result + ']';
end;

function TSession.ParseKeys(const F: TStringArray; First: Integer):
  TKeys;
var
  I: Integer;
begin
  Result := nil;
  if First > High(F) then
    Exit;
  SetLength(Result, Length(F) - First);
  for I := First to High(F) do
    Result[I - First] := FParse(F[I]);
end;

function TSession.ParsePairs(const F: TStringArray; First,
  Count: Integer): TPairs;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
  begin
    Result[I].Key := FParse(F[First + 2 * I]);
    Result[I].Value := StrToInt64(F[First + 2 * I + 1]);
  end;
end;

function TSession.Make(const Name: string; const Items: TPairs): TMap;
var
  Factory: TDefault;
begin
  case Name of
    'dict': Result := TDict.Create(Items);
    'od': Result := TOrdered.Create(Items);
    'counter': Result := TCount.Create(Items);
    'ud': Result := TUser.Create(Items);
    'dn': Result := TDefault.Create(Items);
  else
    Factory := TDefault.Create(@ZeroFactory);
    Factory.FactoryRepr := '<class ''int''>';
    Factory.Update(Items);
    Result := Factory;
  end;
  Keep(Result);
end;

procedure TSession.MakeChain(const F: TStringArray);
var
  Maps: array of TMap;
  I, Pos, Count: Integer;
begin
  Maps := nil;
  SetLength(Maps, StrToInt(F[2]));
  Pos := 3;
  for I := 0 to High(Maps) do
  begin
    Count := StrToInt(F[Pos + 1]);
    Maps[I] := Make(F[Pos], ParsePairs(F, Pos + 2, Count));
    Inc(Pos, 2 + 2 * Count);
  end;
  FD := Keep(TChain.Create(Maps));
end;

function TSession.NextItem: string;
begin
  Result := 'StopIteration';
  if FKeys <> nil then
  begin
    if FKeys.MoveNext then
      Result := KeyRepr(FKeys.Current);
  end
  else if FPairs.MoveNext then
    Result := PairRepr(FPairs.Current);
end;

{ the steps that all dictionaries have }
function TSession.ApplyMap(const F: TStringArray): string;
var
  Copy, Map: TMap;
  Value: Int64;
  Values: string;
  Keys: TKeys;
  Pairs: TPairs;
begin
  Result := '';
  case F[0] of
    'd':
      begin
        FKeys := nil;
        FPairs := nil;
        FD := Make(F[1], ParsePairs(F, 3, (Length(F) - 3) div 2));
      end;
    'e': FE := Make(F[1], ParsePairs(F, 3, (Length(F) - 3) div 2));
    'chain': MakeChain(F);
    'set': FD[FParse(F[1])] := StrToInt64(F[2]);
    'del': FD.DelItem(FParse(F[1]));
    'get': Result := IntToStr(FD[FParse(F[1])]);
    'getd': Result := IntToStr(FD.Get(FParse(F[1]), StrToInt64(F[2])));
    'tryget':
      if FD.TryGet(FParse(F[1]), Value) then
        Result := '[' + IntToStr(Value) + ']'
      else
        Result := '[None]';
    'in': Result := BoolRepr(FD.Contains(FParse(F[1])));
    'pop': Result := IntToStr(FD.Pop(FParse(F[1])));
    'popd': Result := IntToStr(FD.Pop(FParse(F[1]), StrToInt64(F[2])));
    'popitem':
      if Length(F) = 1 then
        Result := PairRepr(FD.PopItem)
      else
        Result := PairRepr((FD as TOrdered).PopItem(F[1] = 'True'));
    'setdefault': Result := IntToStr(
      FD.SetDefault(FParse(F[1]), StrToInt64(F[2])));
    'clear': FD.Clear;
    'update_e': FD.Update(FE);
    'update':
      begin
        Pairs := ParsePairs(F, 1, Length(F) div 2);
        FD.Update(Pairs);
      end;
    'eq':
      begin
        Copy := FD.CopyMapping;
        Result := '[' + BoolRepr(FD.Eq(FE)) + ', ' + BoolRepr(FE.Eq(FD)) +
          ', ' + BoolRepr(FD.Equals(Copy)) + ']';
        Copy.Free;
      end;
    'lists':
      begin
        Values := '';
        for Value in FD.Values do
          Values := Values + ', ' + IntToStr(Value);
        Delete(Values, 1, 2);
        Keys := FD.Iter.ToArray;
        Result := '[' + KeysRepr(Keys) + ', ';
        Keys := FD.Keys;
        Result := Result + KeysRepr(Keys) + ', [' + Values + '], ';
        Pairs := FD.Pairs;
        Result := Result + PairsRepr(Pairs) + ', ' +
          IntToStr(FD.Len) + ', ' +
          BoolRepr(FD.Bool) + ']';
      end;
    'copy': FD := Keep(FD.CopyMapping);
    'swap':
      begin
        Map := FD;
        FD := FE;
        FE := Map;
        FKeys := nil;
        FPairs := nil;
      end;
    'iter':
      begin
        FKeys := FD.Iter;
        FPairs := nil;
      end;
    'iteritems':
      begin
        FPairs := FD.IterItems;
        FKeys := nil;
      end;
    'next': Result := NextItem;
  else
    if FD is TDict then
      Result := ApplyDict(F)
    else
      Result := ApplyWrapper(F);
  end;
end;

function TSession.ApplyDict(const F: TStringArray): string;
var
  D, E: TDict;
  Keys: TKeys;
  Pairs: TPairs;
begin
  Result := '';
  D := TDict(FD);
  E := FE as TDict;
  case F[0] of
    'or': Result := ReprAndFree(D.BitOr(E));
    'ror': Result := ReprAndFree(E.BitOr(D));
    'ior': D.IOr(E);
    'reversed':
      begin
        FKeys := D.Reversed;
        FPairs := nil;
      end;
    'reversed_lists':
      begin
        Keys := D.Reversed.ToArray;
        Pairs := D.ReversedItems.ToArray;
        Result := '[' + KeysRepr(Keys) + ', ' + PairsRepr(Pairs) + ']';
      end;
    'move': (D as TOrdered).MoveToEnd(FParse(F[1]), F[2] = 'True');
  else
    Result := ApplyCounter(F);
  end;
end;

function TSession.ApplyCounter(const F: TStringArray): string;
var
  D, E: TCount;
  Key: K;
  Keys: TKeys;
  Pairs: TPairs;
  It: IKeys;
begin
  Result := '';
  D := FD as TCount;
  { half of the steps with an array, and half with an iterator }
  if Copy(F[0], 1, 2) = 'c_' then
  begin
    Keys := ParseKeys(F, 1);
    It := specialize TArrayIterator<K>.Create(Keys);
  end;
  E := nil;
  if FE is TCount then
    E := TCount(FE);
  case F[0] of
    'c_update':
      if Odd(Length(F)) then
        D.Update(Keys)
      else
        D.Update(It);
    'c_subtract':
      if Odd(Length(F)) then
        D.Subtract(Keys)
      else
        D.Subtract(It);
    'c_subtract_e': D.Subtract(FE);
    'total': Result := IntToStr(D.Total);
    'common':
      begin
        if Length(F) = 1 then
          Pairs := D.MostCommon
        else
          Pairs := D.MostCommon(StrToInt(F[1]));
        Result := PairsRepr(Pairs);
      end;
    'elements':
      begin
        Keys := D.Elements.ToArray;
        Result := KeysRepr(Keys);
      end;
    'pos_neg': Result := '[' + ReprAndFree(D.Pos) + ', ' +
      ReprAndFree(D.Neg) + ']';
    'iadd': D.IAdd(FE);
    'isub': D.ISub(FE);
    'iand': D.IAnd(E);
    'binary':
      begin
        Result := '[' + ReprAndFree(D.Add(E)) + ', ';
        Result := Result + ReprAndFree(D.Sub(E)) + ', ';
        Result := Result + ReprAndFree(D.BitOr(E)) + ', ';
        Result := Result + ReprAndFree(D.BitAnd(E)) + ']';
      end;
    'compare': Result := '[' + BoolRepr(D.Eq(E)) + ', ' +
      BoolRepr(D.Lt(E)) + ', ' + BoolRepr(D.Le(E)) + ', ' +
      BoolRepr(D.Gt(E)) + ', ' + BoolRepr(D.Ge(E)) + ']';
    'near':
      begin
        Key := FParse(F[1]);
        E := D.Copy;
        FE := Keep(E);
        E[Key] := E[Key] + 1;
      end;
  else
    Result := 'unknown step ' + F[0];
  end;
end;

{ ChainMap and UserDict }
function TSession.ApplyWrapper(const F: TStringArray): string;
var
  Chain: TChain;
  User: TUser;
begin
  Result := '';
  Chain := nil;
  User := nil;
  if FD is TChain then
    Chain := TChain(FD)
  else
    User := FD as TUser;
  case F[0] of
    'child':
      if Length(F) = 1 then
        FD := Keep(Chain.NewChild)
      else
        FD := Keep(Chain.NewChild(
          Make('dict', ParsePairs(F, 2, Length(F) div 2 - 1))));
    'parents': FD := Keep(Chain.Parents);
    'ch_or': Result := ReprAndFree(Chain.BitOr(FE));
    'ch_ror': Result := ReprAndFree(Chain.RBitOr(FE));
    'ch_ior': Chain.IOr(FE);
    'u_or': Result := ReprAndFree(User.BitOr(FE));
    'u_ror': Result := ReprAndFree(User.RBitOr(FE));
    'u_ior': User.IOr(FE);
  else
    Result := 'unknown step ' + F[0];
  end;
end;

function CompareMod5(const A, B: Int64): Integer;
begin
  Result := Sign(Abs(A) mod 5 - Abs(B) mod 5);
end;

function ParseBound(const S: string): Int64;
begin
  if S = 'N' then
    Result := SliceNone
  else
    Result := StrToInt64(S);
end;

function TSession.ApplyList(const F: TStringArray): string;
var
  A: TKeys;
  I: Integer;
begin
  Result := '';
  case F[0] of
    'ld', 'le', 'setslice': A := ParseKeys(F, 2 + 2 * Ord(F[0] = 'setslice'));
    'extend', 'add': A := ParseKeys(F, 1);
  else
    A := nil;
  end;
  case F[0] of
    'ld': FL := KeepList(TList.Create(A));
    'le': FM := KeepList(TList.Create(A));
    'append': FL.Append(FParse(F[1]));
    'extend': FL.Extend(A);
    'extend_e': FL.Extend(FM);
    'extend_self': FL.Extend(FL);
    'insert': FL.Insert(StrToInt(F[1]), FParse(F[2]));
    'pop':
      if Length(F) = 1 then
        Result := KeyRepr(FL.Pop)
      else
        Result := KeyRepr(FL.Pop(StrToInt(F[1])));
    'remove': FL.Remove(FParse(F[1]));
    'reverse': FL.Reverse;
    'sort': FL.Sort(F[1] = 'True');
    'sortkey': FL.Sort(FCompare, F[1] = 'True');
    'getitem': Result := KeyRepr(FL[StrToInt(F[1])]);
    'setitem': FL[StrToInt(F[1])] := FParse(F[2]);
    'delitem': FL.Delete(StrToInt(F[1]));
    'getslice': Result := ReprAndFree(FL.GetSlice(ParseBound(F[1]),
      ParseBound(F[2]), ParseBound(F[3])));
    'setslice': FL.SetSlice(ParseBound(F[1]), ParseBound(F[2]), A,
      ParseBound(F[3]));
    'delslice': FL.DelSlice(ParseBound(F[1]), ParseBound(F[2]),
      ParseBound(F[3]));
    'lcount': Result := '[' + IntToStr(FL.Count(FParse(F[1]))) + ', ' +
      BoolRepr(FL.Contains(FParse(F[1]))) + ', ' + IntToStr(FL.Len) + ']';
    'index':
      begin
        if Length(F) = 2 then
          I := FL.Index(FParse(F[1]))
        else
          I := FL.Index(FParse(F[1]), StrToInt(F[2]), StrToInt(F[3]));
        Result := IntToStr(I);
      end;
    'add':
      begin
        Result := '[' + ReprAndFree(FL.Add(FM)) + ', ';
        Result := Result + ReprAndFree(FL.Add(A)) + ', ';
        Result := Result + ReprAndFree(FL.RAdd(A)) + ']';
      end;
    'mul': Result := ReprAndFree(FL.Mul(StrToInt(F[1])));
    'imul': FL.IMul(StrToInt(F[1]));
    'iadd_l': FL.IAdd(FM);
    'lcompare':
      begin
        Result := '[' + BoolRepr(FL.Eq(FM)) + ', ' + BoolRepr(FL.Lt(FM)) +
          ', ' + BoolRepr(FL.Le(FM)) + ', ' + BoolRepr(FL.Gt(FM)) + ', ' +
          BoolRepr(FL.Ge(FM)) + ', ';
        Result := Result + BoolRepr(FL.Eq(KeepList(FL.Copy))) + ']';
      end;
    'lnear': FM := KeepList(FL.Add([FParse(F[1])]));
    'liter':
      if F[1] = 'True' then
        FKeys := FL.Iter
      else
        FKeys := FL.Reversed;
    'next': Result := NextItem;
  else
    Result := 'unknown step ' + F[0];
  end;
end;

function TSession.Step(const F: TStringArray): string;
begin
  try
    if (FL <> nil) or (F[0] = 'ld') then
      Result := ApplyList(F)
    else
      Result := ApplyMap(F);
  except
    on E: EPyError do
      Result := E.PyName + ': ' + E.Message;
  end;
  if FL <> nil then
    Result := Result + ' ' + FL.Repr
  else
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

type
  TStrSession = specialize TSession<string>;
  TIntSession = specialize TSession<Int64>;

  { runs the steps one after the other, whatever their keys are }
  TRunner = class
  private
    FStr: TStrSession;
    FInt: TIntSession;
    FHasMap: Boolean;
  public
    destructor Destroy; override;
    function Step(const Op: string): string;
  end;

destructor TRunner.Destroy;
begin
  FStr.Free;
  FInt.Free;
  inherited Destroy;
end;

function TRunner.Step(const Op: string): string;
var
  F: TStringArray;
  Kind: string;
begin
  F := SplitFields(Op);
  Kind := '';
  { a session starts with d, and a session of a ChainMap with chain }
  case F[0] of
    'd': Kind := F[2];
    'chain', 'ld': Kind := F[1];
  end;
  if (Kind <> '') and ((F[0] <> 'ld') or FHasMap or
    ((FStr <> nil) <> (Kind = 's'))) then
  begin
    FreeAndNil(FStr);
    FreeAndNil(FInt);
  end;
  if Kind <> '' then
  begin
    FHasMap := F[0] <> 'ld';
    if (Kind = 's') and (FStr = nil) then
      FStr := TStrSession.Create(@ParseStr, nil);
    if (Kind = 'i') and (FInt = nil) then
      FInt := TIntSession.Create(@ParseInt, @CompareMod5);
  end;
  if FStr <> nil then
    Result := FStr.Step(F)
  else
    Result := FInt.Step(F);
end;

procedure TestGoldens;
var
  Runner: TRunner;
  I: Integer;
begin
  Runner := TRunner.Create;
  try
    for I := 0 to DictGoldenCount - 1 do
      CheckStrEq(DictGoldenExpected[I], Runner.Step(DictGoldenOps[I]),
        Format('step %d %s', [I, StringReplace(DictGoldenOps[I], #1, ' ',
        [rfReplaceAll])]));
  finally
    Runner.Free;
  end;
end;

{ ---- by hand ---- }

type
  TPoint = record
    X, Y: Integer;
  end;

  TPointDict = specialize TPyDict<TPoint, string>;
  TPointFuncs = specialize TPyFuncs<TPoint, string>;
  TFloatDict = specialize TPyDict<Double, Int64>;
  TFloatCounter = specialize TPyCounter<string, Double>;
  TStrCounter = specialize TPyCounter<string, Int64>;
  TIntCounter = specialize TPyCounter<Int64, Int64>;
  TObjDict = specialize TPyDict<string, TObject>;
  TObjKeys = specialize TPyDict<TObject, Int64>;
  TObjOrdered = specialize TPyOrderedDict<string, TObject>;
  TObjDefault = specialize TPyDefaultDict<string, TObject>;
  TObjChain = specialize TPyChainMap<string, TObject>;
  TDequeDict = specialize TPyDefaultDict<string, TStrDeque>;
  TStrMap = specialize TPyMapping<string, Int64>;
  TStrDict = specialize TPyDict<string, Int64>;
  TStrUser = specialize TPyUserDict<string, Int64>;
  TStrChain = specialize TPyChainMap<string, Int64>;
  TIntMap = specialize TPyMapping<Int64, Int64>;
  TIntDict = specialize TPyDict<Int64, Int64>;
  TIntChain = specialize TPyChainMap<Int64, Int64>;
  TFloatList = specialize TPyUserList<Double>;
  TStrList = specialize TPyUserList<string>;

  { keys in capitals, and a value for a key that is not there }
  TUpperDict = class(TStrUser)
  protected
    function Missing(const Key: string; out Value: Int64): Boolean;
      override;
    function NewSame: TStrMap; override;
  public
    procedure SetItem(const Key: string; const Value: Int64); override;
  end;

  TDefaultChain = class(TStrChain)
  protected
    function Missing(const Key: string; out Value: Int64): Boolean;
      override;
  end;

  { a mapping of its own: the squares of 0 to 3 }
  TSquares = class(TIntMap)
  protected
    function NewSame: TIntMap; override;
  public
    function Lookup(const Key: Int64; out Value: Int64): Boolean; override;
    procedure SetItem(const Key, Value: Int64); override;
    procedure DelItem(const Key: Int64); override;
    function Iter: TIntMap.IKeys; override;
    function Len: SizeInt; override;
  end;

  TMaker = class
    Made: Integer;
    function Make: TStrDeque;
  end;

function TUpperDict.Missing(const Key: string; out Value: Int64): Boolean;
begin
  Value := -1;
  Result := Key <> '';
end;

function TUpperDict.NewSame: TStrMap;
begin
  Result := TUpperDict.Create;
end;

procedure TUpperDict.SetItem(const Key: string; const Value: Int64);
begin
  inherited SetItem(UpperCase(Key), Value);
end;

function TDefaultChain.Missing(const Key: string;
  out Value: Int64): Boolean;
begin
  Value := 99;
  Result := Key <> '';
end;

function TSquares.NewSame: TIntMap;
begin
  Result := TSquares.Create;
end;

function TSquares.Lookup(const Key: Int64; out Value: Int64): Boolean;
begin
  Result := (Key >= 0) and (Key < 4);
  Value := 0;
  if Result then
    Value := Key * Key;
end;

procedure TSquares.SetItem(const Key, Value: Int64);
begin
  raise EPyTypeError.CreateFmt('%d: %d', [Key, Value]);
end;

procedure TSquares.DelItem(const Key: Int64);
begin
  raise EPyTypeError.CreateFmt('%d', [Key]);
end;

function TSquares.Iter: TIntMap.IKeys;
begin
  Result := specialize TArrayIterator<Int64>.Create([0, 1, 2, 3]);
end;

function TSquares.Len: SizeInt;
begin
  Result := 4;
end;

function TMaker.Make: TStrDeque;
begin
  Inc(Made);
  Result := TStrDeque.Create;
end;

function PointOf(X, Y: Integer): TPoint;
begin
  Result.X := X;
  Result.Y := Y;
end;

function SamePoint(const A, B: TPoint): Boolean;
begin
  Result := (A.X = B.X) and (A.Y = B.Y);
end;

function HashPoint(const P: TPoint): LongWord;
begin
  Result := LongWord(P.X and $FFFF) * 31 + LongWord(P.Y and $FFFF);
end;

function PointRepr(const P: TPoint): string;
begin
  Result := Format('(%d, %d)', [P.X, P.Y]);
end;

function HashText(Obj: TObject): string;
begin
  Result := '';
  try
    Obj.GetHashCode;
  except
    on E: EPyTypeError do
      Result := E.Message;
  end;
  Obj.Free;
end;

procedure TestTypes;
var
  Points, More: TPointDict;
  Funcs: TPointFuncs;
  Floats: TFloatDict;
  Count, Other, Sum: TFloatCounter;
  Msg: string;
begin
  { records as keys }
  Points := TPointDict.Create;
  Msg := '';
  try
    Points[PointOf(1, 2)] := 'a';
    Points[PointOf(1, 2)] := 'b';
  except
    on E: EPyTypeError do
      Msg := E.Message;
  end;
  CheckStrEq('this type needs a function that compares it', Msg,
    'records without KeyEqual');
  Points.Clear;
  Funcs := Default(TPointFuncs);
  Funcs.KeyEqual := @SamePoint;
  Funcs.KeyHash := @HashPoint;
  Funcs.KeyRepr := @PointRepr;
  Points.Funcs := Funcs;
  Points[PointOf(1, 2)] := 'a';
  Points[PointOf(3, 4)] := 'b';
  Points[PointOf(1, 2)] := 'c';
  More := Points.Copy;
  CheckStrEq('{(1, 2): ''c'', (3, 4): ''b''}', More.Repr,
    'records as keys, and a copy keeps the functions');
  Check(More.Eq(Points), 'records as keys: ==');
  try
    Msg := '';
    Points.DelItem(PointOf(2, 1));
  except
    on E: EPyKeyError do
      Msg := E.Message;
  end;
  CheckStrEq('(2, 1)', Msg, 'KeyError of a record');
  More.Free;
  Points.Free;

  { 0.0 and -0.0 are one key, and a NaN is found again }
  Floats := TFloatDict.Create([0.0, -0.0, NaN, NaN], [1, 2, 3, 4]);
  CheckStrEq('{0.0: 2, nan: 4}', Floats.Repr, 'floats as keys');
  Check((Floats[NaN] = 4) and Floats.Contains(NaN), 'NaN as a key');
  Floats.Free;

  { counts that are floats }
  Count := TFloatCounter.Create(['a', 'b'], [1.5, -0.5]);
  Count['a'] := Count['a'] + 1;
  CheckStrEq('Counter({''a'': 2.5, ''b'': -0.5})', Count.Repr,
    'float counts');
  Check(Count.Total = 2.0, 'float counts: total');
  Other := TFloatCounter.Create(['b'], [1.0]);
  Sum := Count.Add(Other);
  CheckStrEq('Counter({''a'': 2.5, ''b'': 0.5})', Sum.Repr,
    'float counts: +');
  Sum.Free;
  Sum := Count.Neg;
  CheckStrEq('Counter({''b'': 0.5})', Sum.Repr, 'float counts: -c');
  Sum.Free;
  Msg := '';
  try
    Count.Elements.MoveNext;
  except
    on E: EPyTypeError do
      Msg := E.Message;
  end;
  CheckStrEq('''float'' object cannot be interpreted as an integer', Msg,
    'float counts: elements');
  Other.Free;
  Count.Free;
end;

procedure TestObjects;
var
  Dict: TObjDict;
  Ordered: TObjOrdered;
  Def: TObjDefault;
  Chain: TObjChain;
  A, B: TDequeDict;
  Maker: TMaker;
  Key: TObject;
  Objs: TObjKeys;
  Same: Boolean;
begin
  { collections as values }
  Maker := TMaker.Create;
  A := TDequeDict.Create(@Maker.Make);
  A.FactoryRepr := '<class ''collections.deque''>';
  A['x'].Append('p');
  A['y'].Clear;
  A['x'].Append('q');
  CheckStrEq('defaultdict(<class ''collections.deque''>, ' +
    '{''x'': deque([''p'', ''q'']), ''y'': deque([])})', A.Repr,
    'defaultdict(deque)');
  Check(Maker.Made = 2, 'the factory is called once for a key');
  Check(not A.Contains('z') and (A.Get('z', nil) = nil) and
    (Maker.Made = 2), 'in and get() do not call the factory');
  B := TDequeDict.Create;
  B['x'] := TStrDeque.Create(['p', 'q']);
  B['y'] := TStrDeque.Create;
  Same := A.Eq(B);
  B['y'].Append('z');
  Check(Same and not A.Eq(B), 'values are compared by their items');
  A.FreeValues;
  B.FreeValues;
  Check(A.Len + B.Len = 0, 'FreeValues');
  CheckStrEq('defaultdict(None, {})', B.Repr, 'defaultdict(None)');
  A.Free;
  B.Free;

  { collections that contain themselves }
  Dict := TObjDict.Create;
  Dict['self'] := Dict;
  CheckStrEq('{''self'': {...}}', Dict.Repr, 'dict in itself');
  Dict.Free;
  Ordered := TObjOrdered.Create;
  Ordered['self'] := Ordered;
  CheckStrEq('OrderedDict({''self'': ...})', Ordered.Repr,
    'OrderedDict in itself');
  Ordered.Free;
  Def := TObjDefault.Create;
  Def['self'] := Def;
  CheckStrEq('defaultdict(None, {''self'': defaultdict(None, {...})})',
    Def.Repr, 'defaultdict in itself');
  Def.Free;
  Chain := TObjChain.Create;
  Chain['self'] := Chain;
  CheckStrEq('ChainMap({''self'': ...})', Chain.Repr, 'ChainMap in itself');
  Chain.Free;

  { they are no keys, but other objects are }
  Key := TObject.Create;
  Objs := TObjKeys.Create([Key], [1]);
  Check((Objs[Key] = 1) and not Objs.Contains(Maker) and
    not Objs.Contains(nil),
    'objects as keys');
  Objs.Free;
  Key.Free;
  Maker.Free;
  CheckStrEq('unhashable type: ''dict''', HashText(TObjDict.Create),
    'hash of a dict');
  CheckStrEq('unhashable type: ''collections.OrderedDict''',
    HashText(TObjOrdered.Create), 'hash of an OrderedDict');
  CheckStrEq('unhashable type: ''collections.defaultdict''',
    HashText(TObjDefault.Create), 'hash of a defaultdict');
  CheckStrEq('unhashable type: ''Counter''', HashText(TStrCounter.Create),
    'hash of a Counter');
  CheckStrEq('unhashable type: ''UserList''', HashText(TStrList.Create),
    'hash of a UserList');
end;

procedure TestDescendants;
var
  Upper, Copy, Both: TStrUser;
  Dict: TStrDict;
  Chain: TDefaultChain;
  Squares: TSquares;
  Ints: TIntDict;
  IntChain: TIntChain;
  Count: TIntCounter;
  Letters: TStrCounter;
  Common: TStrCounter.TPairs;
  Msg, S: string;
  Key: Int64;
begin
  Upper := TUpperDict.Create(['a', 'b'], [1, 2]);
  Upper.SetDefault('A', 9);
  CheckStrEq('{''A'': 1, ''B'': 2}', Upper.Repr, 'SetItem is used');
  Check((Upper['zz'] = -1) and (Upper.Get('zz', 5) = 5) and
    not Upper.Contains('zz'), 'Missing is used by Items only');
  Dict := TStrDict.Create(['c'], [3]);
  Both := Upper.BitOr(Dict);
  CheckStrEq('{''A'': 1, ''B'': 2, ''C'': 3}', Both.Repr, 'UserDict |');
  Check(Both is TUpperDict, 'UserDict | keeps the class');
  Both.Free;
  Copy := Upper.Copy;
  CheckStrEq('{''A'': 1, ''B'': 2}', Copy.Repr, 'copy of a UserDict');
  Copy.Free;
  Dict.Clear;
  Dict['low'] := 1;
  Upper.IOr(Dict);
  CheckStrEq('{''A'': 1, ''B'': 2, ''low'': 1}', Upper.Repr,
    '|= changes the data directly');
  Check(Upper.PopItem.Key = 'A', 'popitem of UserDict: the first item');
  Upper.Free;

  Chain := TDefaultChain.Create([Dict]);
  Check((Chain['b'] = 99) and (Chain.Get('b', 0) = 0),
    'ChainMap with Missing');
  Chain.Free;
  Msg := '';
  try
    TStrDict.Create(['a', 'b'], [1]).Free;
  except
    on E: EPyValueError do
      Msg := E.Message;
  end;
  CheckStrEq('there must be a value for each key', Msg,
    'more keys than values');
  Dict.Free;

  { a mapping that is no dictionary }
  Squares := TSquares.Create;
  Ints := TIntDict.Create(Squares);
  CheckStrEq('{0: 0, 1: 1, 2: 4, 3: 9}', Ints.Repr, 'dict of a mapping');
  Check(Squares.Eq(Ints) and Ints.Eq(Squares), 'mapping == dict');
  Ints.DelItem(2);
  Check(not Squares.Eq(Ints) and not Ints.Eq(Squares), 'mapping != dict');
  Ints.Clear;
  Ints[7] := 7;
  Ints[1] := 5;
  IntChain := TIntChain.Create([Squares, Ints]);
  S := '';
  for Key in IntChain do
    S := S + Format('%d:%d ', [Key, IntChain[Key]]);
  CheckStrEq('7:7 1:1 0:0 2:4 3:9 ', S, 'ChainMap of a mapping');
  Check(IntChain.Len = 5, 'ChainMap of a mapping: len');
  IntChain.Free;
  Count := TIntCounter.Create([1]);
  Count.IAdd(Squares);
  CheckStrEq('Counter({3: 9, 2: 4, 1: 2})', Count.Repr,
    'Counter += mapping');
  Count.Free;
  Ints.Free;
  Squares.Free;

  Letters := TStrCounter.Create(PyDicts.Letters('hello w'#$C3#$B6'rld'));
  Common := Letters.MostCommon(2);
  Check((Length(Common) = 2) and (Common[0].Key = 'l') and
    (Common[0].Value = 3) and (Common[1].Key = 'h'), 'most_common(2)');
  Check(Letters[#$C3#$B6] = 1, 'a letter of two bytes');
  Letters.Free;
  Msg := '';
  try
    TStrCounter.CreateFromKeys(['a'], 2).Free;
  except
    on E: EPyNotImplementedError do
      Msg := E.Message;
  end;
  CheckStrEq('Counter.fromkeys() is undefined.  Use Counter(iterable) ' +
    'instead.', Msg, 'Counter.fromkeys');
end;

procedure TestFloatList;
var
  A, B, C, D: TFloatList;
begin
  A := TFloatList.Create([1.0, NaN, 2.5]);
  B := A.Copy;
  C := TFloatList.Create([1.0, NaN, 3.0]);
  D := TFloatList.Create([1.0, 2.0]);
  Check(A.Eq(B) and (A.Count(NaN) = 1), 'the same NaN is equal');
  Check(A.Lt(C) and not A.Lt(D) and not A.Gt(D) and not A.Le(D) and
    not A.Ge(D), 'a NaN has no order');
  D.Free;
  C.Free;
  B.Free;
  A.Free;
end;

{ many items: the table grows and shrinks }
procedure TestLarge;
var
  D, E: TIntDict;
  I, Sum: Int64;
begin
  D := TIntDict.Create;
  for I := 0 to 99999 do
    D[I * 65536] := I;
  for I := 0 to 99999 do
    if I mod 3 <> 0 then
      D.DelItem(I * 65536);
  E := D.Copy;
  Sum := 0;
  for I in E do
    Sum := Sum + E[I];
  Check((E.Len = 33334) and (Sum = 1666683333), 'many items');
  Check(E.Eq(D) and (D.Reversed.ToArray[0] = 99999 * 65536),
    'many items: == and reversed');
  E.Free;
  D.Free;
end;

{ steps of a file, for longer runs than the ones above: a line has the
  operation, a byte 2 and the result, with \n for a newline }
procedure TestFile(const Name: string);
var
  T: TextFile;
  Line, Got: string;
  Runner: TRunner;
  P, N: Integer;
begin
  N := 0;
  Runner := TRunner.Create;
  AssignFile(T, Name);
  Reset(T);
  while not Eof(T) do
  begin
    ReadLn(T, Line);
    Inc(N);
    P := Pos(#2, Line);
    Got := Runner.Step(StringReplace(Copy(Line, 1, P - 1), '\n', #10,
      [rfReplaceAll]));
    CheckStrEq(Copy(Line, P + 1, Length(Line)),
      StringReplace(Got, #10, '\n', [rfReplaceAll]),
      Format('line %d %s', [N, StringReplace(Copy(Line, 1, P - 1), #1, ' ',
      [rfReplaceAll])]));
  end;
  CloseFile(T);
  Runner.Free;
end;

begin
  if ParamCount = 1 then
    TestFile(ParamStr(1))
  else
  begin
    TestGoldens;
    TestTypes;
    TestObjects;
    TestDescendants;
    TestFloatList;
    TestLarge;
  end;
  WriteLn(Format('%d passed, %d failed', [PassCount, FailCount]));
  if FailCount > 0 then
    Halt(1);
end.
