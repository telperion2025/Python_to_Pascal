unit tp_collections;

{ tp_collections - Turbo Pascal dialect collections subset (M9).

  Down-port subset of units/fpc/CollectionsX/CollectionsX.pas over
  tp_hashmap: bounded deque (256 elements), string Counter over the
  bounded hash map, and a fixed 8-layer ChainMap. defaultdict is
  NOT ported in this dialect subset (its factory is a callable;
  Turbo Pascal procedural types are not used in these down-ports —
  see tp_bisect). Counter here is the string-key form only.

  Errors set tp_LastError:
    0 = no error
    1 = pop from empty deque / delete missing key
    2 = capacity exceeded (deque full with no maxlen, chain full)

  Memory note: tp_Map/tp_ChainMap records are large (fixed tables);
  verified here under FPC's flat memory model in tp mode — a real
  TP7 target would heap-allocate maps. See NOTICE.md. }

{$mode tp}

interface

uses tp_hashmap;

const
  tp_MaxDeque = 256;
  tp_MaxChainMaps = 8;
  tp_MaxListItems = 256;
  tp_CErrNone = 0;
  tp_CErrEmpty = 1;
  tp_CErrFull = 2;

type
  tp_KeyList = array[0..tp_MaxListItems - 1] of tp_Key;
  tp_CountsArray = array[0..tp_MaxListItems - 1] of LongInt;

  tp_Deque = record
    Data: array[0..tp_MaxDeque - 1] of Double;
    Count: Integer;
    MaxLen: Integer;   { 0 = no maxlen (bounded by tp_MaxDeque) }
  end;

  tp_CounterS = record
    Map: tp_Map;
  end;

  tp_ChainMap = record
    Maps: array[0..tp_MaxChainMaps - 1] of tp_Map;
    Count: Integer;
  end;

var
  tp_LastError: Integer;

{ ---- deque ---- }
procedure tp_DequeInit(var D: tp_Deque; MaxLen: Integer);
procedure tp_DequeClear(var D: tp_Deque);
function tp_DequeLength(var D: tp_Deque): Integer;
function tp_DequeAppend(var D: tp_Deque; V: Double): Boolean;
function tp_DequeAppendLeft(var D: tp_Deque; V: Double): Boolean;
function tp_DequePop(var D: tp_Deque; var V: Double): Boolean;
function tp_DequePopLeft(var D: tp_Deque; var V: Double): Boolean;
function tp_DequeGet(var D: tp_Deque; Index: Integer;
  var V: Double): Boolean;
procedure tp_DequeRotate(var D: tp_Deque; N: Integer);
procedure tp_DequeReverse(var D: tp_Deque);

{ ---- Counter (string keys) ---- }
procedure tp_CounterSInit(var C: tp_CounterS);
procedure tp_CounterSAdd(var C: tp_CounterS; K: tp_Key);
procedure tp_CounterSUpdate(var C: tp_CounterS;
  var Items: tp_KeyList; Count: Integer);
function tp_CounterSGet(var C: tp_CounterS; K: tp_Key): LongInt;
function tp_CounterSTotal(var C: tp_CounterS): LongInt;
function tp_CounterSMostCommon(var C: tp_CounterS; N: Integer;
  var KeysOut: tp_KeyList; var CountsOut: tp_CountsArray): Integer;
function tp_CounterSElements(var C: tp_CounterS;
  var OutList: tp_KeyList): Integer;

{ ---- ChainMap ---- }
procedure tp_ChainInit(var M: tp_ChainMap);
function tp_ChainPushFront(var M: tp_ChainMap): Boolean;
function tp_ChainGet(var M: tp_ChainMap; K: tp_Key;
  var V: Double): Boolean;
function tp_ChainSet(var M: tp_ChainMap; K: tp_Key; V: Double): Boolean;
function tp_ChainDelete(var M: tp_ChainMap; K: tp_Key): Boolean;
function tp_ChainMapCount(var M: tp_ChainMap): Integer;

implementation

procedure tp_DequeInit(var D: tp_Deque; MaxLen: Integer);
begin
  D.Count := 0;
  D.MaxLen := MaxLen;
  tp_LastError := tp_CErrNone;
end;

procedure tp_DequeClear(var D: tp_Deque);
begin
  D.Count := 0;
end;

function tp_DequeLength(var D: tp_Deque): Integer;
begin
  tp_DequeLength := D.Count;
end;

procedure DequeShiftRight(var D: tp_Deque);
var
  I: Integer;
begin
  for I := D.Count downto 1 do
    D.Data[I] := D.Data[I - 1];
end;

procedure DequeShiftLeft(var D: tp_Deque);
var
  I: Integer;
begin
  for I := 0 to D.Count - 2 do
    D.Data[I] := D.Data[I + 1];
end;

function tp_DequeAppend(var D: tp_Deque; V: Double): Boolean;
begin
  tp_LastError := tp_CErrNone;
  if (D.MaxLen > 0) and (D.Count >= D.MaxLen) then
  begin
    DequeShiftLeft(D);
    Dec(D.Count);
  end;
  if D.Count >= tp_MaxDeque then
  begin
    tp_LastError := tp_CErrFull;
    tp_DequeAppend := False;
  end
  else
  begin
    D.Data[D.Count] := V;
    Inc(D.Count);
    tp_DequeAppend := True;
  end;
end;

function tp_DequeAppendLeft(var D: tp_Deque; V: Double): Boolean;
begin
  tp_LastError := tp_CErrNone;
  if (D.MaxLen > 0) and (D.Count >= D.MaxLen) then
    Dec(D.Count);
  if D.Count >= tp_MaxDeque then
  begin
    tp_LastError := tp_CErrFull;
    tp_DequeAppendLeft := False;
  end
  else
  begin
    DequeShiftRight(D);
    D.Data[0] := V;
    Inc(D.Count);
    tp_DequeAppendLeft := True;
  end;
end;

function tp_DequePop(var D: tp_Deque; var V: Double): Boolean;
begin
  tp_LastError := tp_CErrNone;
  if D.Count = 0 then
  begin
    tp_LastError := tp_CErrEmpty;
    V := 0.0;
    tp_DequePop := False;
  end
  else
  begin
    Dec(D.Count);
    V := D.Data[D.Count];
    tp_DequePop := True;
  end;
end;

function tp_DequePopLeft(var D: tp_Deque; var V: Double): Boolean;
begin
  tp_LastError := tp_CErrNone;
  if D.Count = 0 then
  begin
    tp_LastError := tp_CErrEmpty;
    V := 0.0;
    tp_DequePopLeft := False;
  end
  else
  begin
    V := D.Data[0];
    DequeShiftLeft(D);
    Dec(D.Count);
    tp_DequePopLeft := True;
  end;
end;

function tp_DequeGet(var D: tp_Deque; Index: Integer;
  var V: Double): Boolean;
begin
  tp_LastError := tp_CErrNone;
  if Index < 0 then
    Inc(Index, D.Count);
  if (Index < 0) or (Index >= D.Count) then
  begin
    tp_LastError := tp_CErrEmpty;
    V := 0.0;
    tp_DequeGet := False;
  end
  else
  begin
    V := D.Data[Index];
    tp_DequeGet := True;
  end;
end;

procedure tp_DequeRotate(var D: tp_Deque; N: Integer);
var
  Steps, I, R: Integer;
  V: Double;
  Ok: Boolean;
begin
  tp_LastError := tp_CErrNone;
  if D.Count <= 1 then
    Exit;
  R := N mod D.Count;
  if R < 0 then
    R := R + D.Count;
  Steps := D.Count - R;
  for I := 1 to Steps do
  begin
    Ok := tp_DequePopLeft(D, V);
    Ok := tp_DequeAppend(D, V) and Ok;
  end;
end;

procedure tp_DequeReverse(var D: tp_Deque);
var
  I: Integer;
  Tmp: Double;
begin
  for I := 0 to (D.Count div 2) - 1 do
  begin
    Tmp := D.Data[I];
    D.Data[I] := D.Data[D.Count - 1 - I];
    D.Data[D.Count - 1 - I] := Tmp;
  end;
end;

{ ---- Counter (string keys) ---- }

procedure tp_CounterSInit(var C: tp_CounterS);
begin
  tp_MapInit(C.Map);
end;

function CounterValue(var C: tp_CounterS; K: tp_Key): Double;
var
  V: Double;
begin
  if tp_MapGet(C.Map, K, V) then
    CounterValue := V
  else
    CounterValue := 0.0;
end;

procedure tp_CounterSAdd(var C: tp_CounterS; K: tp_Key);
begin
  tp_MapPut(C.Map, K, CounterValue(C, K) + 1.0);
end;

procedure tp_CounterSUpdate(var C: tp_CounterS;
  var Items: tp_KeyList; Count: Integer);
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    tp_CounterSAdd(C, Items[I]);
end;

function tp_CounterSGet(var C: tp_CounterS; K: tp_Key): LongInt;
begin
  tp_CounterSGet := Trunc(CounterValue(C, K));
end;

function tp_CounterSTotal(var C: tp_CounterS): LongInt;
var
  I: Integer;
  K: tp_Key;
  Total: LongInt;
begin
  Total := 0;
  I := 0;
  while tp_MapKeyAtOrder(C.Map, I, K) do
  begin
    Total := Total + Trunc(CounterValue(C, K));
    Inc(I);
  end;
  tp_CounterSTotal := Total;
end;

function tp_CounterSMostCommon(var C: tp_CounterS; N: Integer;
  var KeysOut: tp_KeyList; var CountsOut: tp_CountsArray): Integer;
var
  Keys: tp_KeyList;
  Counts: tp_CountsArray;
  Total, I, J: Integer;
  K, TmpK: tp_Key;
  TmpC: LongInt;
  Limit: Integer;
begin
  Total := 0;
  while tp_MapKeyAtOrder(C.Map, Total, K) do
  begin
    Keys[Total] := K;
    Counts[Total] := Trunc(CounterValue(C, K));
    Inc(Total);
    if Total >= tp_MaxListItems then
      Total := tp_MaxListItems;
  end;
  { stable insertion sort by count descending (first-encountered
    order breaks ties, as in CPython Counter.most_common) }
  for I := 1 to Total - 1 do
  begin
    TmpK := Keys[I];
    TmpC := Counts[I];
    J := I - 1;
    while (J >= 0) and (Counts[J] < TmpC) do
    begin
      Keys[J + 1] := Keys[J];
      Counts[J + 1] := Counts[J];
      Dec(J);
    end;
    Keys[J + 1] := TmpK;
    Counts[J + 1] := TmpC;
  end;
  Limit := Total;
  if (N > 0) and (N < Limit) then
    Limit := N;
  for I := 0 to Limit - 1 do
  begin
    KeysOut[I] := Keys[I];
    CountsOut[I] := Counts[I];
  end;
  tp_CounterSMostCommon := Limit;
end;

function tp_CounterSElements(var C: tp_CounterS;
  var OutList: tp_KeyList): Integer;
var
  I, R, Times, T: Integer;
  K: tp_Key;
begin
  R := 0;
  I := 0;
  while tp_MapKeyAtOrder(C.Map, I, K) do
  begin
    Times := Trunc(CounterValue(C, K));
    for T := 1 to Times do
      if R < tp_MaxListItems then
      begin
        OutList[R] := K;
        Inc(R);
      end;
    Inc(I);
  end;
  tp_CounterSElements := R;
end;

{ ---- ChainMap ---- }

procedure tp_ChainInit(var M: tp_ChainMap);
begin
  M.Count := 1;
  tp_MapInit(M.Maps[0]);
  tp_LastError := tp_CErrNone;
end;

function tp_ChainPushFront(var M: tp_ChainMap): Boolean;
var
  I: Integer;
begin
  tp_LastError := tp_CErrNone;
  if M.Count >= tp_MaxChainMaps then
  begin
    tp_LastError := tp_CErrFull;
    tp_ChainPushFront := False;
  end
  else
  begin
    for I := M.Count downto 1 do
      M.Maps[I] := M.Maps[I - 1];
    tp_MapInit(M.Maps[0]);
    Inc(M.Count);
    tp_ChainPushFront := True;
  end;
end;

function tp_ChainGet(var M: tp_ChainMap; K: tp_Key;
  var V: Double): Boolean;
var
  I: Integer;
  Found: Boolean;
begin
  Found := False;
  V := 0.0;
  for I := 0 to M.Count - 1 do
    if not Found then
      Found := tp_MapGet(M.Maps[I], K, V);
  tp_ChainGet := Found;
end;

function tp_ChainSet(var M: tp_ChainMap; K: tp_Key; V: Double): Boolean;
begin
  tp_LastError := tp_CErrNone;
  if M.Count = 0 then
    tp_ChainInit(M);
  tp_ChainSet := tp_MapPut(M.Maps[0], K, V);
end;

function tp_ChainDelete(var M: tp_ChainMap; K: tp_Key): Boolean;
begin
  tp_LastError := tp_CErrNone;
  if M.Count = 0 then
  begin
    tp_LastError := tp_CErrEmpty;
    tp_ChainDelete := False;
  end
  else
    tp_ChainDelete := tp_MapDelete(M.Maps[0], K);
end;

function tp_ChainMapCount(var M: tp_ChainMap): Integer;
begin
  tp_ChainMapCount := M.Count;
end;

end.
