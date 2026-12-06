unit lisa_heap;

{ lisa_heap - Lisa Pascal (Clascal-era) dialect port of Python's heapq core (M9).

  Down-port of the plain-heap part of units/fpc/Heap/Heap.pas (itself
  a port of CPython Lib/heapq.py / Modules/_heapqmodule.c, 3.12
  branch SHA 40533a4) to the Turbo Pascal dialect subset: bounded
  1024-element caller buffer instead of dynamic arrays, error codes
  instead of exceptions. Sift routines follow _siftdown/_siftup (and
  the _max variants) step for step, so internal arrangements match.

  Error handling: routines set lisa_LastError:
    0 = no error
    1 = index out of range (pop/replace on an empty heap, as CPython)
    2 = buffer full (push beyond lisa_MaxElements)
  Heappop/Heapreplace return 0.0 on the empty-heap error.

  Documented gaps for down-ports: nsmallest/nlargest/merge (the
  decorated-entry algorithm) are not ported in this dialect subset;
  they remain in the FPC Heap unit.

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_heap (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_MaxElements = 1024;
  lisa_ErrNone = 0;
  lisa_ErrEmpty = 1;
  lisa_ErrBufferFull = 2;

type
  lisa_Buffer = record
    Data: array[0..lisa_MaxElements - 1] of Double;
    Count: Integer;
  end;

var
  lisa_LastError: Integer;

procedure lisa_ClearBuffer(var B: lisa_Buffer);
procedure lisa_ClearError;
procedure lisa_Heapify(var B: lisa_Buffer);
function lisa_Heappush(var B: lisa_Buffer; Item: Double): Boolean;
function lisa_Heappop(var B: lisa_Buffer): Double;
function lisa_Heappushpop(var B: lisa_Buffer; Item: Double): Double;
function lisa_Heapreplace(var B: lisa_Buffer; Item: Double): Double;
procedure lisa_HeapifyMax(var B: lisa_Buffer);
function lisa_HeappopMax(var B: lisa_Buffer): Double;
function lisa_HeapreplaceMax(var B: lisa_Buffer; Item: Double): Double;

implementation

procedure lisa_ClearBuffer(var B: lisa_Buffer);
var
  I: Integer;
begin
  B.Count := 0;
  for I := 0 to lisa_MaxElements - 1 do
    B.Data[I] := 0.0;
end;

procedure lisa_ClearError;
begin
  lisa_LastError := lisa_ErrNone;
end;

procedure SiftDown(var B: lisa_Buffer; StartPos: Integer; Pos: Integer);
var
  ParentPos: Integer;
  Parent: Double;
  NewItem: Double;
begin
  NewItem := B.Data[Pos];
  while Pos > StartPos do
  begin
    ParentPos := (Pos - 1) div 2;
    Parent := B.Data[ParentPos];
    if NewItem < Parent then
    begin
      B.Data[Pos] := Parent;
      Pos := ParentPos;
    end
    else
      Break;
  end;
  B.Data[Pos] := NewItem;
end;

procedure SiftUp(var B: lisa_Buffer; Pos: Integer);
var
  EndPos, StartPos, ChildPos, RightPos: Integer;
  NewItem: Double;
begin
  EndPos := B.Count;
  StartPos := Pos;
  NewItem := B.Data[Pos];
  ChildPos := 2 * Pos + 1;
  while ChildPos < EndPos do
  begin
    RightPos := ChildPos + 1;
    if (RightPos < EndPos) and not (B.Data[ChildPos] < B.Data[RightPos]) then
      ChildPos := RightPos;
    B.Data[Pos] := B.Data[ChildPos];
    Pos := ChildPos;
    ChildPos := 2 * Pos + 1;
  end;
  B.Data[Pos] := NewItem;
  SiftDown(B, StartPos, Pos);
end;

procedure SiftDownMax(var B: lisa_Buffer; StartPos: Integer; Pos: Integer);
var
  ParentPos: Integer;
  Parent: Double;
  NewItem: Double;
begin
  NewItem := B.Data[Pos];
  while Pos > StartPos do
  begin
    ParentPos := (Pos - 1) div 2;
    Parent := B.Data[ParentPos];
    if Parent < NewItem then
    begin
      B.Data[Pos] := Parent;
      Pos := ParentPos;
    end
    else
      Break;
  end;
  B.Data[Pos] := NewItem;
end;

procedure SiftUpMax(var B: lisa_Buffer; Pos: Integer);
var
  EndPos, StartPos, ChildPos, RightPos: Integer;
  NewItem: Double;
begin
  EndPos := B.Count;
  StartPos := Pos;
  NewItem := B.Data[Pos];
  ChildPos := 2 * Pos + 1;
  while ChildPos < EndPos do
  begin
    RightPos := ChildPos + 1;
    if (RightPos < EndPos) and not (B.Data[RightPos] < B.Data[ChildPos]) then
      ChildPos := RightPos;
    B.Data[Pos] := B.Data[ChildPos];
    Pos := ChildPos;
    ChildPos := 2 * Pos + 1;
  end;
  B.Data[Pos] := NewItem;
  SiftDownMax(B, StartPos, Pos);
end;

procedure lisa_Heapify(var B: lisa_Buffer);
var
  I: Integer;
begin
  lisa_ClearError;
  for I := (B.Count div 2) - 1 downto 0 do
    SiftUp(B, I);
end;

function lisa_Heappush(var B: lisa_Buffer; Item: Double): Boolean;
begin
  lisa_ClearError;
  if B.Count >= lisa_MaxElements then
  begin
    lisa_LastError := lisa_ErrBufferFull;
    lisa_Heappush := False;
  end
  else
  begin
    B.Data[B.Count] := Item;
    B.Count := B.Count + 1;
    SiftDown(B, 0, B.Count - 1);
    lisa_Heappush := True;
  end;
end;

function lisa_Heappop(var B: lisa_Buffer): Double;
var
  LastElt: Double;
begin
  lisa_ClearError;
  if B.Count = 0 then
  begin
    lisa_LastError := lisa_ErrEmpty;
    lisa_Heappop := 0.0;
  end
  else
  begin
    LastElt := B.Data[B.Count - 1];
    B.Count := B.Count - 1;
    if B.Count > 0 then
    begin
      lisa_Heappop := B.Data[0];
      B.Data[0] := LastElt;
      SiftUp(B, 0);
    end
    else
      lisa_Heappop := LastElt;
  end;
end;

function lisa_Heappushpop(var B: lisa_Buffer; Item: Double): Double;
begin
  lisa_ClearError;
  lisa_Heappushpop := Item;
  if (B.Count > 0) and (B.Data[0] < Item) then
  begin
    lisa_Heappushpop := B.Data[0];
    B.Data[0] := Item;
    SiftUp(B, 0);
  end;
end;

function lisa_Heapreplace(var B: lisa_Buffer; Item: Double): Double;
begin
  lisa_ClearError;
  if B.Count = 0 then
  begin
    lisa_LastError := lisa_ErrEmpty;
    lisa_Heapreplace := 0.0;
  end
  else
  begin
    lisa_Heapreplace := B.Data[0];
    B.Data[0] := Item;
    SiftUp(B, 0);
  end;
end;

procedure lisa_HeapifyMax(var B: lisa_Buffer);
var
  I: Integer;
begin
  lisa_ClearError;
  for I := (B.Count div 2) - 1 downto 0 do
    SiftUpMax(B, I);
end;

function lisa_HeappopMax(var B: lisa_Buffer): Double;
var
  LastElt: Double;
begin
  lisa_ClearError;
  if B.Count = 0 then
  begin
    lisa_LastError := lisa_ErrEmpty;
    lisa_HeappopMax := 0.0;
  end
  else
  begin
    LastElt := B.Data[B.Count - 1];
    B.Count := B.Count - 1;
    if B.Count > 0 then
    begin
      lisa_HeappopMax := B.Data[0];
      B.Data[0] := LastElt;
      SiftUpMax(B, 0);
    end
    else
      lisa_HeappopMax := LastElt;
  end;
end;

function lisa_HeapreplaceMax(var B: lisa_Buffer; Item: Double): Double;
begin
  lisa_ClearError;
  if B.Count = 0 then
  begin
    lisa_LastError := lisa_ErrEmpty;
    lisa_HeapreplaceMax := 0.0;
  end
  else
  begin
    lisa_HeapreplaceMax := B.Data[0];
    B.Data[0] := Item;
    SiftUpMax(B, 0);
  end;
end;

end.
