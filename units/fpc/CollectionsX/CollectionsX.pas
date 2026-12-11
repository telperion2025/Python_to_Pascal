unit CollectionsX;

{ CollectionsX - Free Pascal port of Python's collections container types.

  Translated from CPython Lib/collections/__init__.py (3.12 branch,
  SHA 40533a4): deque, Counter, defaultdict, ChainMap and the
  OrderedDict operations HashMap already provides, per the
  Python_to_Pascal doctrine. See NOTICE.md for attribution and the
  change summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  v0.1 scope / adaptations:
    - deque holds Doubles in a normalised array (AppendLeft/PopLeft
      are O(n) shifts; documented complexity deviation from CPython's
      block deque, observable order identical).
    - Counter comes in Double-key (CounterD) and string-key
      (CounterS) forms over HashMap; counts are stored as Doubles in
      the map (exact to 2^53).
    - missing Counter counts read as 0, as in CPython.
    - namedtuple/UserDict/UserList/UserString are not ported
      (code-generation / subclassing helpers with no core analogue).
    - Errors map to ECollectionsError with CPython 3.12 messages.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic arrays -> caller buffers + count
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, HashMap, PyTypes;

type
  ECollectionsError = class(EArgumentException);
  TStringArray = PyTypes.TStringArray;
  TInt64Array = PyTypes.TInt64Array;

{ ---- deque ---- }

type
  TDeque = record
    Items: TDoubleArray;
    MaxLen: Integer; { 0 = unbounded }
  end;

function NewDeque(MaxLen: Integer = 0): TDeque;
function DequeLength(const D: TDeque): Integer;
procedure DequeAppend(var D: TDeque; V: Double);
procedure DequeAppendLeft(var D: TDeque; V: Double);
function DequePop(var D: TDeque): Double;
function DequePopLeft(var D: TDeque): Double;
procedure DequeExtend(var D: TDeque; const A: array of Double);
procedure DequeExtendLeft(var D: TDeque; const A: array of Double);
procedure DequeRotate(var D: TDeque; N: Integer = 1);
procedure DequeClear(var D: TDeque);
procedure DequeReverse(var D: TDeque);
function DequeGet(const D: TDeque; Index: Integer): Double;
function DequeCount(const D: TDeque; V: Double): Integer;
procedure DequeRemove(var D: TDeque; V: Double);

{ ---- Counter (Double keys) ---- }

type
  TCounterD = record
    Map: THashMap;
  end;

function NewCounterD: TCounterD;
function CounterFromDoubles(const A: array of Double): TCounterD;
procedure CounterAddElem(var C: TCounterD; V: Double);
procedure CounterUpdate(var C: TCounterD; const A: array of Double);
procedure CounterSubtractFrom(var C: TCounterD;
  const A: array of Double);
function CounterGetD(const C: TCounterD; V: Double): Integer;
procedure CounterSetD(var C: TCounterD; V: Double; N: Integer);
function CounterTotalD(const C: TCounterD): Int64;
procedure CounterMostCommonAllD(const C: TCounterD;
  out Keys: TDoubleArray; out Counts: TInt64Array);
procedure CounterMostCommonD(const C: TCounterD; N: Integer;
  out Keys: TDoubleArray; out Counts: TInt64Array);
procedure CounterElementsD(const C: TCounterD;
  out Result: TDoubleArray);
function CounterAddOpD(const A, B: TCounterD): TCounterD;
function CounterSubOpD(const A, B: TCounterD): TCounterD;
function CounterMaxOpD(const A, B: TCounterD): TCounterD;
function CounterMinOpD(const A, B: TCounterD): TCounterD;

{ ---- Counter (string keys) ---- }

type
  TCounterS = record
    Map: THashMap;
  end;

function NewCounterS: TCounterS;
function CounterFromStrings(const A: array of string): TCounterS;
procedure CounterAddElemS(var C: TCounterS; const V: string);
procedure CounterUpdateS(var C: TCounterS; const A: array of string);
function CounterGetS(const C: TCounterS; const V: string): Integer;
procedure CounterMostCommonAllS(const C: TCounterS;
  out Keys: TStringArray; out Counts: TInt64Array);
procedure CounterMostCommonS(const C: TCounterS; N: Integer;
  out Keys: TStringArray; out Counts: TInt64Array);
procedure CounterElementsS(const C: TCounterS;
  out Result: TStringArray);

{ ---- defaultdict / ChainMap / OrderedDict ---- }

type
  TFactoryFunc = function: Double;

  TDefaultDict = record
    Map: THashMap;
    Factory: TFactoryFunc;
  end;

  { OrderedDict is HashMap with its insertion-order semantics;
    OrderedMoveToEnd lives in the HashMap unit. }
  TOrderedDict = THashMap;

  TChainMap = record
    Maps: array of THashMap;
  end;

function NewDefaultDict(Factory: TFactoryFunc): TDefaultDict;
function DefaultDictGet(var D: TDefaultDict; Key: Double): Double;
procedure DefaultDictSet(var D: TDefaultDict; Key: Double;
  Value: Double);

function NewChainMap(const First: THashMap): TChainMap;
procedure ChainMapNewChild(var C: TChainMap; const M: THashMap);
function ChainMapGetDouble(const C: TChainMap; Key: Double;
  out Value: Double): Boolean;
procedure ChainMapPutDouble(var C: TChainMap; Key: Double;
  Value: Double);

implementation

uses
  MathX;

// ---- deque ----------------------------------------------------------------

function NewDeque(MaxLen: Integer): TDeque;
begin
  if MaxLen < 0 then
    raise ECollectionsError.Create('maxlen must be non-negative');
  Result.Items := nil;
  Result.MaxLen := MaxLen;
end;

function DequeLength(const D: TDeque): Integer;
begin
  Result := Length(D.Items);
end;

procedure DequeTrimRight(var D: TDeque);
begin
  if (D.MaxLen > 0) and (Length(D.Items) > D.MaxLen) then
    SetLength(D.Items, D.MaxLen);
end;

procedure DequeDropLeftmost(var D: TDeque);
begin
  if Length(D.Items) > 1 then
    Move(D.Items[1], D.Items[0],
      (Length(D.Items) - 1) * SizeOf(Double));
  SetLength(D.Items, Length(D.Items) - 1);
end;

procedure DequeAppend(var D: TDeque; V: Double);
begin
  SetLength(D.Items, Length(D.Items) + 1);
  D.Items[High(D.Items)] := V;
  if (D.MaxLen > 0) and (Length(D.Items) > D.MaxLen) then
    DequeDropLeftmost(D);
end;

procedure DequeAppendLeft(var D: TDeque; V: Double);
begin
  SetLength(D.Items, Length(D.Items) + 1);
  if Length(D.Items) > 1 then
    Move(D.Items[0], D.Items[1],
      (Length(D.Items) - 1) * SizeOf(Double));
  D.Items[0] := V;
  DequeTrimRight(D);
end;

function DequePop(var D: TDeque): Double;
begin
  if Length(D.Items) = 0 then
    raise ECollectionsError.Create('pop from an empty deque');
  Result := D.Items[High(D.Items)];
  SetLength(D.Items, Length(D.Items) - 1);
end;

function DequePopLeft(var D: TDeque): Double;
begin
  if Length(D.Items) = 0 then
    raise ECollectionsError.Create('pop from an empty deque');
  Result := D.Items[0];
  DequeDropLeftmost(D);
end;

procedure DequeExtend(var D: TDeque; const A: array of Double);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    DequeAppend(D, A[I]);
end;

procedure DequeExtendLeft(var D: TDeque; const A: array of Double);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    DequeAppendLeft(D, A[I]);
end;

procedure DequeRotate(var D: TDeque; N: Integer);
var
  L, R, I: Integer;
  Tmp: TDoubleArray = nil;
begin
  L := Length(D.Items);
  if L = 0 then
    Exit;
  R := ((N mod L) + L) mod L;
  if R = 0 then
    Exit;
  SetLength(Tmp, L);
  for I := 0 to L - 1 do
    Tmp[I] := D.Items[(I - R + L) mod L];
  D.Items := Tmp;
end;

procedure DequeClear(var D: TDeque);
begin
  D.Items := nil;
end;

procedure DequeReverse(var D: TDeque);
var
  I, J: Integer;
  Tmp: Double;
begin
  I := 0;
  J := High(D.Items);
  while I < J do
  begin
    Tmp := D.Items[I];
    D.Items[I] := D.Items[J];
    D.Items[J] := Tmp;
    Inc(I);
    Dec(J);
  end;
end;

function DequeGet(const D: TDeque; Index: Integer): Double;
var
  Idx: Integer;
begin
  Idx := Index;
  if Idx < 0 then
    Inc(Idx, Length(D.Items));
  if (Idx < 0) or (Idx > High(D.Items)) then
    raise ECollectionsError.Create('deque index out of range');
  Result := D.Items[Idx];
end;

function DequeCount(const D: TDeque; V: Double): Integer;
var
  I: Integer;
begin
  Result := 0;
  if MathX.IsNaN(V) then
    Exit;
  for I := 0 to High(D.Items) do
    if (not MathX.IsNaN(D.Items[I])) and (D.Items[I] = V) then
      Inc(Result);
end;

procedure DequeRemove(var D: TDeque; V: Double);
var
  I, Idx: Integer;
begin
  Idx := -1;
  if not MathX.IsNaN(V) then
    for I := 0 to High(D.Items) do
      if (not MathX.IsNaN(D.Items[I])) and (D.Items[I] = V) then
      begin
        Idx := I;
        Break;
      end;
  if Idx < 0 then
    raise ECollectionsError.Create('deque.remove(x): x not in deque');
  if Idx < High(D.Items) then
    Move(D.Items[Idx + 1], D.Items[Idx],
      (Length(D.Items) - Idx - 1) * SizeOf(Double));
  SetLength(D.Items, Length(D.Items) - 1);
end;

// ---- Counter helpers -----------------------------------------------------------

procedure CounterFromMapOrder(const CMap: THashMap;
  out KeysBytes: TBytesArray; out Values: TDoubleArray);
begin
  HashMapKeys(CMap, KeysBytes);
  HashMapValues(CMap, Values);
end;

procedure StableSortByCountDesc(var Counts: TInt64Array;
  var Order: array of Integer);
var
  I, J, TmpI: Integer;
  TmpC: Int64;
begin
  for I := 1 to High(Order) do
  begin
    TmpI := Order[I];
    TmpC := Counts[I];
    J := I - 1;
    while (J >= 0) and (Counts[J] < TmpC) do
    begin
      Counts[J + 1] := Counts[J];
      Order[J + 1] := Order[J];
      Dec(J);
    end;
    Counts[J + 1] := TmpC;
    Order[J + 1] := TmpI;
  end;
end;

// ---- Counter (Double keys) ------------------------------------------------------

function NewCounterD: TCounterD;
begin
  Result.Map.Keys := nil;
  Result.Map.Values := nil;
  Result.Map.Used := nil;
  Result.Map.Tomb := nil;
  Result.Map.Order := nil;
  Result.Map.Count := 0;
  Result.Map.TombCount := 0;
  HashMapInit(Result.Map);
end;

function CounterFromDoubles(const A: array of Double): TCounterD;
var
  I: Integer;
begin
  Result := NewCounterD;
  for I := 0 to High(A) do
    CounterAddElem(Result, A[I]);
end;

procedure CounterAddElem(var C: TCounterD; V: Double);
var
  Cur: Double;
begin
  if HashMapGetDouble(C.Map, V, Cur) then
    HashMapPutDouble(C.Map, V, Cur + 1)
  else
    HashMapPutDouble(C.Map, V, 1);
end;

procedure CounterUpdate(var C: TCounterD; const A: array of Double);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    CounterAddElem(C, A[I]);
end;

procedure CounterSubtractFrom(var C: TCounterD;
  const A: array of Double);
var
  I: Integer;
  Cur: Double;
begin
  for I := 0 to High(A) do
  begin
    if HashMapGetDouble(C.Map, A[I], Cur) then
      HashMapPutDouble(C.Map, A[I], Cur - 1)
    else
      HashMapPutDouble(C.Map, A[I], -1);
  end;
end;

function CounterGetD(const C: TCounterD; V: Double): Integer;
var
  Cur: Double;
begin
  if HashMapGetDouble(C.Map, V, Cur) then
    Result := System.Trunc(Cur)
  else
    Result := 0;
end;

procedure CounterSetD(var C: TCounterD; V: Double; N: Integer);
begin
  HashMapPutDouble(C.Map, V, N);
end;

function CounterTotalD(const C: TCounterD): Int64;
var
  Vals: TDoubleArray;
  I: Integer;
begin
  HashMapValues(C.Map, Vals);
  Result := 0;
  for I := 0 to High(Vals) do
    Result := Result + System.Trunc(Vals[I]);
end;

procedure CounterMostCommonAllD(const C: TCounterD;
  out Keys: HashMap.TDoubleArray; out Counts: TInt64Array);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  Order: array of Integer = nil;
  I: Integer;
  D: Double;
  Bits: UInt64;
begin
  CounterFromMapOrder(C.Map, KB, Vals);
  SetLength(Order, Length(KB));
  Counts := nil;
  SetLength(Counts, Length(KB));
  for I := 0 to High(KB) do
  begin
    Order[I] := I;
    Counts[I] := System.Trunc(Vals[I]);
  end;
  StableSortByCountDesc(Counts, Order);
  Keys := nil;
  SetLength(Keys, Length(KB));
  for I := 0 to High(KB) do
  begin
    Bits := 0;
    Move(KB[Order[I]][0], Bits, 8);
    Move(Bits, D, SizeOf(D));
    Keys[I] := D;
  end;
end;

procedure CounterMostCommonD(const C: TCounterD; N: Integer;
  out Keys: HashMap.TDoubleArray; out Counts: TInt64Array);
var
  AllKeys: TDoubleArray;
  AllCounts: TInt64Array;
  Take, I: Integer;
begin
  Keys := nil;
  Counts := nil;
  if N <= 0 then
    Exit;
  CounterMostCommonAllD(C, AllKeys, AllCounts);
  Take := N;
  if Take > Length(AllKeys) then
    Take := Length(AllKeys);
  SetLength(Keys, Take);
  SetLength(Counts, Take);
  for I := 0 to Take - 1 do
  begin
    Keys[I] := AllKeys[I];
    Counts[I] := AllCounts[I];
  end;
end;

procedure CounterElementsD(const C: TCounterD;
  out Result: HashMap.TDoubleArray);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I, J, K: Integer;
  Bits: UInt64;
  D: Double;
  N: Int64;
begin
  Result := nil;
  CounterFromMapOrder(C.Map, KB, Vals);
  for I := 0 to High(KB) do
  begin
    N := System.Trunc(Vals[I]);
    if N <= 0 then
      Continue;
    Bits := 0;
    Move(KB[I][0], Bits, 8);
    Move(Bits, D, SizeOf(D));
    for J := 1 to N do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := D;
    end;
  end;
end;

function CounterCombineD(const A, B: TCounterD;
  Op: Integer): TCounterD;
var
  KeysA, KeysB: TDoubleArray;
  CountsA, CountsB: TInt64Array;
  I, J: Integer;
  Found: Boolean;
  VA, VB, VR: Int64;
begin
  Result := NewCounterD;
  HashMapInit(Result.Map);
  CounterMostCommonAllD(A, KeysA, CountsA);
  CounterMostCommonAllD(B, KeysB, CountsB);
  for I := 0 to High(KeysA) do
  begin
    VA := CountsA[I];
    VB := 0;
    Found := False;
    for J := 0 to High(KeysB) do
      if KeysB[J] = KeysA[I] then
      begin
        VB := CountsB[J];
        Found := True;
      end;
    case Op of
      0: VR := VA + VB;
      1: VR := VA - VB;
      2: if VA > VB then VR := VA else VR := VB;
      else
        if VA < VB then VR := VA else VR := VB;
    end;
    if VR > 0 then
      CounterSetD(Result, KeysA[I], Integer(VR));
  end;
  for I := 0 to High(KeysB) do
  begin
    Found := False;
    for J := 0 to High(KeysA) do
      if KeysA[J] = KeysB[I] then
        Found := True;
    if not Found then
    begin
      VB := CountsB[I];
      case Op of
        0: VR := VB;
        1: VR := -VB;
        2: VR := VB;
        else
          VR := 0;
      end;
      if VR > 0 then
        CounterSetD(Result, KeysB[I], Integer(VR));
    end;
  end;
end;

function CounterAddOpD(const A, B: TCounterD): TCounterD;
begin
  Result := CounterCombineD(A, B, 0);
end;

function CounterSubOpD(const A, B: TCounterD): TCounterD;
begin
  Result := CounterCombineD(A, B, 1);
end;

function CounterMaxOpD(const A, B: TCounterD): TCounterD;
begin
  Result := CounterCombineD(A, B, 2);
end;

function CounterMinOpD(const A, B: TCounterD): TCounterD;
begin
  Result := CounterCombineD(A, B, 3);
end;

// ---- Counter (string keys) ------------------------------------------------------

function NewCounterS: TCounterS;
begin
  Result.Map.Keys := nil;
  Result.Map.Values := nil;
  Result.Map.Used := nil;
  Result.Map.Tomb := nil;
  Result.Map.Order := nil;
  Result.Map.Count := 0;
  Result.Map.TombCount := 0;
  HashMapInit(Result.Map);
end;

function CounterFromStrings(const A: array of string): TCounterS;
var
  I: Integer;
begin
  Result := NewCounterS;
  for I := 0 to High(A) do
    CounterAddElemS(Result, A[I]);
end;

procedure CounterAddElemS(var C: TCounterS; const V: string);
var
  Cur: Double;
begin
  if HashMapGetString(C.Map, V, Cur) then
    HashMapPutString(C.Map, V, Cur + 1)
  else
    HashMapPutString(C.Map, V, 1);
end;

procedure CounterUpdateS(var C: TCounterS; const A: array of string);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    CounterAddElemS(C, A[I]);
end;

function CounterGetS(const C: TCounterS; const V: string): Integer;
var
  Cur: Double;
begin
  if HashMapGetString(C.Map, V, Cur) then
    Result := System.Trunc(Cur)
  else
    Result := 0;
end;

procedure CounterRankedS(const C: TCounterS;
  out Keys: TStringArray; out Counts: TInt64Array);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  Order: array of Integer = nil;
  I: Integer;
begin
  CounterFromMapOrder(C.Map, KB, Vals);
  SetLength(Order, Length(KB));
  Counts := nil;
  SetLength(Counts, Length(KB));
  for I := 0 to High(KB) do
  begin
    Order[I] := I;
    Counts[I] := System.Trunc(Vals[I]);
  end;
  StableSortByCountDesc(Counts, Order);
  Keys := nil;
  SetLength(Keys, Length(KB));
  for I := 0 to High(KB) do
  begin
    SetLength(Keys[I], Length(KB[Order[I]]));
    Move(KB[Order[I]][0], Keys[I][1], Length(KB[Order[I]]));
  end;
end;

procedure CounterMostCommonAllS(const C: TCounterS;
  out Keys: TStringArray; out Counts: TInt64Array);
begin
  CounterRankedS(C, Keys, Counts);
end;

procedure CounterMostCommonS(const C: TCounterS; N: Integer;
  out Keys: TStringArray; out Counts: TInt64Array);
var
  AllKeys: TStringArray;
  AllCounts: TInt64Array;
  Take, I: Integer;
begin
  Keys := nil;
  Counts := nil;
  if N <= 0 then
    Exit;
  CounterRankedS(C, AllKeys, AllCounts);
  Take := N;
  if Take > Length(AllKeys) then
    Take := Length(AllKeys);
  SetLength(Keys, Take);
  SetLength(Counts, Take);
  for I := 0 to Take - 1 do
  begin
    Keys[I] := AllKeys[I];
    Counts[I] := AllCounts[I];
  end;
end;

procedure CounterElementsS(const C: TCounterS;
  out Result: TStringArray);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I, J: Integer;
  S: string;
  N: Int64;
begin
  Result := nil;
  CounterFromMapOrder(C.Map, KB, Vals);
  for I := 0 to High(KB) do
  begin
    N := System.Trunc(Vals[I]);
    if N <= 0 then
      Continue;
    S := '';
    SetLength(S, Length(KB[I]));
    Move(KB[I][0], S[1], Length(KB[I]));
    for J := 1 to N do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := S;
    end;
  end;
end;

// ---- defaultdict ----------------------------------------------------------------

function NewDefaultDict(Factory: TFactoryFunc): TDefaultDict;
begin
  Result.Map.Keys := nil;
  Result.Map.Values := nil;
  Result.Map.Used := nil;
  Result.Map.Tomb := nil;
  Result.Map.Order := nil;
  Result.Map.Count := 0;
  Result.Map.TombCount := 0;
  HashMapInit(Result.Map);
  Result.Factory := Factory;
end;

function DefaultDictGet(var D: TDefaultDict; Key: Double): Double;
begin
  if HashMapGetDouble(D.Map, Key, Result) then
    Exit;
  if Assigned(D.Factory) then
    Result := D.Factory()
  else
    Result := 0.0;
  HashMapPutDouble(D.Map, Key, Result);
end;

procedure DefaultDictSet(var D: TDefaultDict; Key: Double;
  Value: Double);
begin
  HashMapPutDouble(D.Map, Key, Value);
end;

// ---- ChainMap -------------------------------------------------------------------

function NewChainMap(const First: THashMap): TChainMap;
begin
  Result.Maps := nil;
  SetLength(Result.Maps, 1);
  Result.Maps[0] := First;
end;

procedure ChainMapNewChild(var C: TChainMap; const M: THashMap);
var
  I: Integer;
begin
  SetLength(C.Maps, Length(C.Maps) + 1);
  for I := High(C.Maps) downto 1 do
    C.Maps[I] := C.Maps[I - 1];
  C.Maps[0] := M;
end;

function ChainMapGetDouble(const C: TChainMap; Key: Double;
  out Value: Double): Boolean;
var
  I: Integer;
begin
  Result := False;
  Value := 0.0;
  for I := 0 to High(C.Maps) do
    if HashMapGetDouble(C.Maps[I], Key, Value) then
    begin
      Result := True;
      Exit;
    end;
end;

procedure ChainMapPutDouble(var C: TChainMap; Key: Double;
  Value: Double);
begin
  if Length(C.Maps) = 0 then
    raise ECollectionsError.Create('chain map has no maps');
  HashMapPutDouble(C.Maps[0], Key, Value);
end;

end.
