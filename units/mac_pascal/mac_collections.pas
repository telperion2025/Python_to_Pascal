unit mac_collections;

{ mac_collections - Macintosh Pascal dialect collections subset (M9).

  Down-port subset of units/fpc/CollectionsX/CollectionsX.pas over
  mac_hashmap: bounded deque (256 elements), string Counter over the
  bounded hash map, and a fixed 8-layer ChainMap. defaultdict is
  NOT ported in this dialect subset (its factory is a callable;
  Turbo Pascal procedural types are not used in these down-ports —
  see mac_bisect). Counter here is the string-key form only.

  Errors set mac_LastError:
    0 = no error
    1 = pop from empty deque / delete missing key
    2 = capacity exceeded (deque full with no maxlen, chain full)

  Memory note: mac_Map/mac_ChainMap records are large (fixed tables);
  verified here under FPC's flat memory model in tp mode — a real
  TP7 target would heap-allocate maps. See NOTICE.md. }

{$mode macpas}

interface

uses mac_hashmap;

const
  mac_MaxDeque = 256;
  mac_MaxChainMaps = 8;
  mac_MaxListItems = 256;
  mac_CErrNone = 0;
  mac_CErrEmpty = 1;
  mac_CErrFull = 2;

type
  mac_KeyList = array[0..mac_MaxListItems - 1] of mac_Key;
  mac_CountsArray = array[0..mac_MaxListItems - 1] of LongInt;

  mac_Deque = record
    Data: array[0..mac_MaxDeque - 1] of Double;
    Count: Integer;
    MaxLen: Integer;   { 0 = no maxlen (bounded by mac_MaxDeque) }
  end;

  mac_CounterS = record
    Map: mac_Map;
  end;

  mac_ChainMap = record
    Maps: array[0..mac_MaxChainMaps - 1] of mac_Map;
    Count: Integer;
  end;

var
  mac_LastError: Integer;

{ ---- deque ---- }
procedure mac_DequeInit(var D: mac_Deque; MaxLen: Integer);
procedure mac_DequeClear(var D: mac_Deque);
function mac_DequeLength(var D: mac_Deque): Integer;
function mac_DequeAppend(var D: mac_Deque; V: Double): Boolean;
function mac_DequeAppendLeft(var D: mac_Deque; V: Double): Boolean;
function mac_DequePop(var D: mac_Deque; var V: Double): Boolean;
function mac_DequePopLeft(var D: mac_Deque; var V: Double): Boolean;
function mac_DequeGet(var D: mac_Deque; Index: Integer;
  var V: Double): Boolean;
procedure mac_DequeRotate(var D: mac_Deque; N: Integer);
procedure mac_DequeReverse(var D: mac_Deque);

{ ---- Counter (string keys) ---- }
procedure mac_CounterSInit(var C: mac_CounterS);
procedure mac_CounterSAdd(var C: mac_CounterS; K: mac_Key);
procedure mac_CounterSUpdate(var C: mac_CounterS;
  var Items: mac_KeyList; Count: Integer);
function mac_CounterSGet(var C: mac_CounterS; K: mac_Key): LongInt;
function mac_CounterSTotal(var C: mac_CounterS): LongInt;
function mac_CounterSMostCommon(var C: mac_CounterS; N: Integer;
  var KeysOut: mac_KeyList; var CountsOut: mac_CountsArray): Integer;
function mac_CounterSElements(var C: mac_CounterS;
  var OutList: mac_KeyList): Integer;

{ ---- ChainMap ---- }
procedure mac_ChainInit(var M: mac_ChainMap);
function mac_ChainPushFront(var M: mac_ChainMap): Boolean;
function mac_ChainGet(var M: mac_ChainMap; K: mac_Key;
  var V: Double): Boolean;
function mac_ChainSet(var M: mac_ChainMap; K: mac_Key; V: Double): Boolean;
function mac_ChainDelete(var M: mac_ChainMap; K: mac_Key): Boolean;
function mac_ChainMapCount(var M: mac_ChainMap): Integer;

implementation

procedure mac_DequeInit(var D: mac_Deque; MaxLen: Integer);
begin
  D.Count := 0;
  D.MaxLen := MaxLen;
  mac_LastError := mac_CErrNone;
end;

procedure mac_DequeClear(var D: mac_Deque);
begin
  D.Count := 0;
end;

function mac_DequeLength(var D: mac_Deque): Integer;
begin
  mac_DequeLength := D.Count;
end;

procedure DequeShiftRight(var D: mac_Deque);
var
  I: Integer;
begin
  for I := D.Count downto 1 do
    D.Data[I] := D.Data[I - 1];
end;

procedure DequeShiftLeft(var D: mac_Deque);
var
  I: Integer;
begin
  for I := 0 to D.Count - 2 do
    D.Data[I] := D.Data[I + 1];
end;

function mac_DequeAppend(var D: mac_Deque; V: Double): Boolean;
begin
  mac_LastError := mac_CErrNone;
  if (D.MaxLen > 0) and (D.Count >= D.MaxLen) then
  begin
    DequeShiftLeft(D);
    Dec(D.Count);
  end;
  if D.Count >= mac_MaxDeque then
  begin
    mac_LastError := mac_CErrFull;
    mac_DequeAppend := False;
  end
  else
  begin
    D.Data[D.Count] := V;
    Inc(D.Count);
    mac_DequeAppend := True;
  end;
end;

function mac_DequeAppendLeft(var D: mac_Deque; V: Double): Boolean;
begin
  mac_LastError := mac_CErrNone;
  if (D.MaxLen > 0) and (D.Count >= D.MaxLen) then
    Dec(D.Count);
  if D.Count >= mac_MaxDeque then
  begin
    mac_LastError := mac_CErrFull;
    mac_DequeAppendLeft := False;
  end
  else
  begin
    DequeShiftRight(D);
    D.Data[0] := V;
    Inc(D.Count);
    mac_DequeAppendLeft := True;
  end;
end;

function mac_DequePop(var D: mac_Deque; var V: Double): Boolean;
begin
  mac_LastError := mac_CErrNone;
  if D.Count = 0 then
  begin
    mac_LastError := mac_CErrEmpty;
    V := 0.0;
    mac_DequePop := False;
  end
  else
  begin
    Dec(D.Count);
    V := D.Data[D.Count];
    mac_DequePop := True;
  end;
end;

function mac_DequePopLeft(var D: mac_Deque; var V: Double): Boolean;
begin
  mac_LastError := mac_CErrNone;
  if D.Count = 0 then
  begin
    mac_LastError := mac_CErrEmpty;
    V := 0.0;
    mac_DequePopLeft := False;
  end
  else
  begin
    V := D.Data[0];
    DequeShiftLeft(D);
    Dec(D.Count);
    mac_DequePopLeft := True;
  end;
end;

function mac_DequeGet(var D: mac_Deque; Index: Integer;
  var V: Double): Boolean;
begin
  mac_LastError := mac_CErrNone;
  if Index < 0 then
    Inc(Index, D.Count);
  if (Index < 0) or (Index >= D.Count) then
  begin
    mac_LastError := mac_CErrEmpty;
    V := 0.0;
    mac_DequeGet := False;
  end
  else
  begin
    V := D.Data[Index];
    mac_DequeGet := True;
  end;
end;

procedure mac_DequeRotate(var D: mac_Deque; N: Integer);
var
  Steps, I, R: Integer;
  V: Double;
  Ok: Boolean;
begin
  mac_LastError := mac_CErrNone;
  if D.Count <= 1 then
    Exit;
  R := N mod D.Count;
  if R < 0 then
    R := R + D.Count;
  Steps := D.Count - R;
  for I := 1 to Steps do
  begin
    Ok := mac_DequePopLeft(D, V);
    Ok := mac_DequeAppend(D, V) and Ok;
  end;
end;

procedure mac_DequeReverse(var D: mac_Deque);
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

procedure mac_CounterSInit(var C: mac_CounterS);
begin
  mac_MapInit(C.Map);
end;

function CounterValue(var C: mac_CounterS; K: mac_Key): Double;
var
  V: Double;
begin
  if mac_MapGet(C.Map, K, V) then
    CounterValue := V
  else
    CounterValue := 0.0;
end;

procedure mac_CounterSAdd(var C: mac_CounterS; K: mac_Key);
begin
  mac_MapPut(C.Map, K, CounterValue(C, K) + 1.0);
end;

procedure mac_CounterSUpdate(var C: mac_CounterS;
  var Items: mac_KeyList; Count: Integer);
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    mac_CounterSAdd(C, Items[I]);
end;

function mac_CounterSGet(var C: mac_CounterS; K: mac_Key): LongInt;
begin
  mac_CounterSGet := Trunc(CounterValue(C, K));
end;

function mac_CounterSTotal(var C: mac_CounterS): LongInt;
var
  I: Integer;
  K: mac_Key;
  Total: LongInt;
begin
  Total := 0;
  I := 0;
  while mac_MapKeyAtOrder(C.Map, I, K) do
  begin
    Total := Total + Trunc(CounterValue(C, K));
    Inc(I);
  end;
  mac_CounterSTotal := Total;
end;

function mac_CounterSMostCommon(var C: mac_CounterS; N: Integer;
  var KeysOut: mac_KeyList; var CountsOut: mac_CountsArray): Integer;
var
  Keys: mac_KeyList;
  Counts: mac_CountsArray;
  Total, I, J: Integer;
  K, TmpK: mac_Key;
  TmpC: LongInt;
  Limit: Integer;
begin
  Total := 0;
  while mac_MapKeyAtOrder(C.Map, Total, K) do
  begin
    Keys[Total] := K;
    Counts[Total] := Trunc(CounterValue(C, K));
    Inc(Total);
    if Total >= mac_MaxListItems then
      Total := mac_MaxListItems;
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
  mac_CounterSMostCommon := Limit;
end;

function mac_CounterSElements(var C: mac_CounterS;
  var OutList: mac_KeyList): Integer;
var
  I, R, Times, T: Integer;
  K: mac_Key;
begin
  R := 0;
  I := 0;
  while mac_MapKeyAtOrder(C.Map, I, K) do
  begin
    Times := Trunc(CounterValue(C, K));
    for T := 1 to Times do
      if R < mac_MaxListItems then
      begin
        OutList[R] := K;
        Inc(R);
      end;
    Inc(I);
  end;
  mac_CounterSElements := R;
end;

{ ---- ChainMap ---- }

procedure mac_ChainInit(var M: mac_ChainMap);
begin
  M.Count := 1;
  mac_MapInit(M.Maps[0]);
  mac_LastError := mac_CErrNone;
end;

function mac_ChainPushFront(var M: mac_ChainMap): Boolean;
var
  I: Integer;
begin
  mac_LastError := mac_CErrNone;
  if M.Count >= mac_MaxChainMaps then
  begin
    mac_LastError := mac_CErrFull;
    mac_ChainPushFront := False;
  end
  else
  begin
    for I := M.Count downto 1 do
      M.Maps[I] := M.Maps[I - 1];
    mac_MapInit(M.Maps[0]);
    Inc(M.Count);
    mac_ChainPushFront := True;
  end;
end;

function mac_ChainGet(var M: mac_ChainMap; K: mac_Key;
  var V: Double): Boolean;
var
  I: Integer;
  Found: Boolean;
begin
  Found := False;
  V := 0.0;
  for I := 0 to M.Count - 1 do
    if not Found then
      Found := mac_MapGet(M.Maps[I], K, V);
  mac_ChainGet := Found;
end;

function mac_ChainSet(var M: mac_ChainMap; K: mac_Key; V: Double): Boolean;
begin
  mac_LastError := mac_CErrNone;
  if M.Count = 0 then
    mac_ChainInit(M);
  mac_ChainSet := mac_MapPut(M.Maps[0], K, V);
end;

function mac_ChainDelete(var M: mac_ChainMap; K: mac_Key): Boolean;
begin
  mac_LastError := mac_CErrNone;
  if M.Count = 0 then
  begin
    mac_LastError := mac_CErrEmpty;
    mac_ChainDelete := False;
  end
  else
    mac_ChainDelete := mac_MapDelete(M.Maps[0], K);
end;

function mac_ChainMapCount(var M: mac_ChainMap): Integer;
begin
  mac_ChainMapCount := M.Count;
end;

end.
