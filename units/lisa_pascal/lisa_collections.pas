unit lisa_collections;

{ lisa_collections - Lisa Pascal (Clascal-era) dialect collections subset (M9).

  Down-port subset of units/fpc/CollectionsX/CollectionsX.pas over
  lisa_hashmap: bounded deque (256 elements), string Counter over the
  bounded hash map, and a fixed 8-layer ChainMap. defaultdict is
  NOT ported in this dialect subset (its factory is a callable;
  Turbo Pascal procedural types are not used in these down-ports —
  see lisa_bisect). Counter here is the string-key form only.

  Errors set lisa_LastError:
    0 = no error
    1 = pop from empty deque / delete missing key
    2 = capacity exceeded (deque full with no maxlen, chain full)

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_collections
  (verified under FPC macpas mode) with lisa_ prefixes; a temporary
  FPC objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. Memory note: fixed-table records are
  large; heap allocation would be needed on constrained targets.
  See NOTICE.md. }


interface

uses lisa_hashmap;

const
  lisa_MaxDeque = 256;
  lisa_MaxChainMaps = 8;
  lisa_MaxListItems = 256;
  lisa_CErrNone = 0;
  lisa_CErrEmpty = 1;
  lisa_CErrFull = 2;

type
  lisa_KeyList = array[0..lisa_MaxListItems - 1] of lisa_Key;
  lisa_CountsArray = array[0..lisa_MaxListItems - 1] of LongInt;

  lisa_Deque = record
    Data: array[0..lisa_MaxDeque - 1] of Double;
    Count: Integer;
    MaxLen: Integer;   { 0 = no maxlen (bounded by lisa_MaxDeque) }
  end;

  lisa_CounterS = record
    Map: lisa_Map;
  end;

  lisa_ChainMap = record
    Maps: array[0..lisa_MaxChainMaps - 1] of lisa_Map;
    Count: Integer;
  end;

var
  lisa_LastError: Integer;

{ ---- deque ---- }
procedure lisa_DequeInit(var D: lisa_Deque; MaxLen: Integer);
procedure lisa_DequeClear(var D: lisa_Deque);
function lisa_DequeLength(var D: lisa_Deque): Integer;
function lisa_DequeAppend(var D: lisa_Deque; V: Double): Boolean;
function lisa_DequeAppendLeft(var D: lisa_Deque; V: Double): Boolean;
function lisa_DequePop(var D: lisa_Deque; var V: Double): Boolean;
function lisa_DequePopLeft(var D: lisa_Deque; var V: Double): Boolean;
function lisa_DequeGet(var D: lisa_Deque; Index: Integer;
  var V: Double): Boolean;
procedure lisa_DequeRotate(var D: lisa_Deque; N: Integer);
procedure lisa_DequeReverse(var D: lisa_Deque);

{ ---- Counter (string keys) ---- }
procedure lisa_CounterSInit(var C: lisa_CounterS);
procedure lisa_CounterSAdd(var C: lisa_CounterS; K: lisa_Key);
procedure lisa_CounterSUpdate(var C: lisa_CounterS;
  var Items: lisa_KeyList; Count: Integer);
function lisa_CounterSGet(var C: lisa_CounterS; K: lisa_Key): LongInt;
function lisa_CounterSTotal(var C: lisa_CounterS): LongInt;
function lisa_CounterSMostCommon(var C: lisa_CounterS; N: Integer;
  var KeysOut: lisa_KeyList; var CountsOut: lisa_CountsArray): Integer;
function lisa_CounterSElements(var C: lisa_CounterS;
  var OutList: lisa_KeyList): Integer;

{ ---- ChainMap ---- }
procedure lisa_ChainInit(var M: lisa_ChainMap);
function lisa_ChainPushFront(var M: lisa_ChainMap): Boolean;
function lisa_ChainGet(var M: lisa_ChainMap; K: lisa_Key;
  var V: Double): Boolean;
function lisa_ChainSet(var M: lisa_ChainMap; K: lisa_Key; V: Double): Boolean;
function lisa_ChainDelete(var M: lisa_ChainMap; K: lisa_Key): Boolean;
function lisa_ChainMapCount(var M: lisa_ChainMap): Integer;

implementation

procedure lisa_DequeInit(var D: lisa_Deque; MaxLen: Integer);
begin
  D.Count := 0;
  D.MaxLen := MaxLen;
  lisa_LastError := lisa_CErrNone;
end;

procedure lisa_DequeClear(var D: lisa_Deque);
begin
  D.Count := 0;
end;

function lisa_DequeLength(var D: lisa_Deque): Integer;
begin
  lisa_DequeLength := D.Count;
end;

procedure DequeShiftRight(var D: lisa_Deque);
var
  I: Integer;
begin
  for I := D.Count downto 1 do
    D.Data[I] := D.Data[I - 1];
end;

procedure DequeShiftLeft(var D: lisa_Deque);
var
  I: Integer;
begin
  for I := 0 to D.Count - 2 do
    D.Data[I] := D.Data[I + 1];
end;

function lisa_DequeAppend(var D: lisa_Deque; V: Double): Boolean;
begin
  lisa_LastError := lisa_CErrNone;
  if (D.MaxLen > 0) and (D.Count >= D.MaxLen) then
  begin
    DequeShiftLeft(D);
    Dec(D.Count);
  end;
  if D.Count >= lisa_MaxDeque then
  begin
    lisa_LastError := lisa_CErrFull;
    lisa_DequeAppend := False;
  end
  else
  begin
    D.Data[D.Count] := V;
    Inc(D.Count);
    lisa_DequeAppend := True;
  end;
end;

function lisa_DequeAppendLeft(var D: lisa_Deque; V: Double): Boolean;
begin
  lisa_LastError := lisa_CErrNone;
  if (D.MaxLen > 0) and (D.Count >= D.MaxLen) then
    Dec(D.Count);
  if D.Count >= lisa_MaxDeque then
  begin
    lisa_LastError := lisa_CErrFull;
    lisa_DequeAppendLeft := False;
  end
  else
  begin
    DequeShiftRight(D);
    D.Data[0] := V;
    Inc(D.Count);
    lisa_DequeAppendLeft := True;
  end;
end;

function lisa_DequePop(var D: lisa_Deque; var V: Double): Boolean;
begin
  lisa_LastError := lisa_CErrNone;
  if D.Count = 0 then
  begin
    lisa_LastError := lisa_CErrEmpty;
    V := 0.0;
    lisa_DequePop := False;
  end
  else
  begin
    Dec(D.Count);
    V := D.Data[D.Count];
    lisa_DequePop := True;
  end;
end;

function lisa_DequePopLeft(var D: lisa_Deque; var V: Double): Boolean;
begin
  lisa_LastError := lisa_CErrNone;
  if D.Count = 0 then
  begin
    lisa_LastError := lisa_CErrEmpty;
    V := 0.0;
    lisa_DequePopLeft := False;
  end
  else
  begin
    V := D.Data[0];
    DequeShiftLeft(D);
    Dec(D.Count);
    lisa_DequePopLeft := True;
  end;
end;

function lisa_DequeGet(var D: lisa_Deque; Index: Integer;
  var V: Double): Boolean;
begin
  lisa_LastError := lisa_CErrNone;
  if Index < 0 then
    Inc(Index, D.Count);
  if (Index < 0) or (Index >= D.Count) then
  begin
    lisa_LastError := lisa_CErrEmpty;
    V := 0.0;
    lisa_DequeGet := False;
  end
  else
  begin
    V := D.Data[Index];
    lisa_DequeGet := True;
  end;
end;

procedure lisa_DequeRotate(var D: lisa_Deque; N: Integer);
var
  Steps, I, R: Integer;
  V: Double;
  Ok: Boolean;
begin
  lisa_LastError := lisa_CErrNone;
  if D.Count <= 1 then
    Exit;
  R := N mod D.Count;
  if R < 0 then
    R := R + D.Count;
  Steps := D.Count - R;
  for I := 1 to Steps do
  begin
    Ok := lisa_DequePopLeft(D, V);
    Ok := lisa_DequeAppend(D, V) and Ok;
  end;
end;

procedure lisa_DequeReverse(var D: lisa_Deque);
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

procedure lisa_CounterSInit(var C: lisa_CounterS);
begin
  lisa_MapInit(C.Map);
end;

function CounterValue(var C: lisa_CounterS; K: lisa_Key): Double;
var
  V: Double;
begin
  if lisa_MapGet(C.Map, K, V) then
    CounterValue := V
  else
    CounterValue := 0.0;
end;

procedure lisa_CounterSAdd(var C: lisa_CounterS; K: lisa_Key);
begin
  lisa_MapPut(C.Map, K, CounterValue(C, K) + 1.0);
end;

procedure lisa_CounterSUpdate(var C: lisa_CounterS;
  var Items: lisa_KeyList; Count: Integer);
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    lisa_CounterSAdd(C, Items[I]);
end;

function lisa_CounterSGet(var C: lisa_CounterS; K: lisa_Key): LongInt;
begin
  lisa_CounterSGet := Trunc(CounterValue(C, K));
end;

function lisa_CounterSTotal(var C: lisa_CounterS): LongInt;
var
  I: Integer;
  K: lisa_Key;
  Total: LongInt;
begin
  Total := 0;
  I := 0;
  while lisa_MapKeyAtOrder(C.Map, I, K) do
  begin
    Total := Total + Trunc(CounterValue(C, K));
    Inc(I);
  end;
  lisa_CounterSTotal := Total;
end;

function lisa_CounterSMostCommon(var C: lisa_CounterS; N: Integer;
  var KeysOut: lisa_KeyList; var CountsOut: lisa_CountsArray): Integer;
var
  Keys: lisa_KeyList;
  Counts: lisa_CountsArray;
  Total, I, J: Integer;
  K, TmpK: lisa_Key;
  TmpC: LongInt;
  Limit: Integer;
begin
  Total := 0;
  while lisa_MapKeyAtOrder(C.Map, Total, K) do
  begin
    Keys[Total] := K;
    Counts[Total] := Trunc(CounterValue(C, K));
    Inc(Total);
    if Total >= lisa_MaxListItems then
      Total := lisa_MaxListItems;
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
  lisa_CounterSMostCommon := Limit;
end;

function lisa_CounterSElements(var C: lisa_CounterS;
  var OutList: lisa_KeyList): Integer;
var
  I, R, Times, T: Integer;
  K: lisa_Key;
begin
  R := 0;
  I := 0;
  while lisa_MapKeyAtOrder(C.Map, I, K) do
  begin
    Times := Trunc(CounterValue(C, K));
    for T := 1 to Times do
      if R < lisa_MaxListItems then
      begin
        OutList[R] := K;
        Inc(R);
      end;
    Inc(I);
  end;
  lisa_CounterSElements := R;
end;

{ ---- ChainMap ---- }

procedure lisa_ChainInit(var M: lisa_ChainMap);
begin
  M.Count := 1;
  lisa_MapInit(M.Maps[0]);
  lisa_LastError := lisa_CErrNone;
end;

function lisa_ChainPushFront(var M: lisa_ChainMap): Boolean;
var
  I: Integer;
begin
  lisa_LastError := lisa_CErrNone;
  if M.Count >= lisa_MaxChainMaps then
  begin
    lisa_LastError := lisa_CErrFull;
    lisa_ChainPushFront := False;
  end
  else
  begin
    for I := M.Count downto 1 do
      M.Maps[I] := M.Maps[I - 1];
    lisa_MapInit(M.Maps[0]);
    Inc(M.Count);
    lisa_ChainPushFront := True;
  end;
end;

function lisa_ChainGet(var M: lisa_ChainMap; K: lisa_Key;
  var V: Double): Boolean;
var
  I: Integer;
  Found: Boolean;
begin
  Found := False;
  V := 0.0;
  for I := 0 to M.Count - 1 do
    if not Found then
      Found := lisa_MapGet(M.Maps[I], K, V);
  lisa_ChainGet := Found;
end;

function lisa_ChainSet(var M: lisa_ChainMap; K: lisa_Key; V: Double): Boolean;
begin
  lisa_LastError := lisa_CErrNone;
  if M.Count = 0 then
    lisa_ChainInit(M);
  lisa_ChainSet := lisa_MapPut(M.Maps[0], K, V);
end;

function lisa_ChainDelete(var M: lisa_ChainMap; K: lisa_Key): Boolean;
begin
  lisa_LastError := lisa_CErrNone;
  if M.Count = 0 then
  begin
    lisa_LastError := lisa_CErrEmpty;
    lisa_ChainDelete := False;
  end
  else
    lisa_ChainDelete := lisa_MapDelete(M.Maps[0], K);
end;

function lisa_ChainMapCount(var M: lisa_ChainMap): Integer;
begin
  lisa_ChainMapCount := M.Count;
end;

end.
