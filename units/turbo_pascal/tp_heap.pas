unit tp_heap;

{ tp_heap - Turbo Pascal dialect port of Python's heapq core (M9).

  Down-port of the plain-heap part of units/fpc/Heap/Heap.pas (itself
  a port of CPython Lib/heapq.py / Modules/_heapqmodule.c, 3.12
  branch SHA 40533a4) to the Turbo Pascal dialect subset: bounded
  1024-element caller buffer instead of dynamic arrays, error codes
  instead of exceptions. Sift routines follow _siftdown/_siftup (and
  the _max variants) step for step, so internal arrangements match.

  Error handling: routines set tp_LastError:
    0 = no error
    1 = index out of range (pop/replace on an empty heap, as CPython)
    2 = buffer full (push beyond tp_MaxElements)
  Heappop/Heapreplace return 0.0 on the empty-heap error.

  Documented gaps for down-ports: nsmallest/nlargest/merge (the
  decorated-entry algorithm) are not ported in this dialect subset;
  they remain in the FPC Heap unit.

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

const
  tp_MaxElements = 1024;
  tp_ErrNone = 0;
  tp_ErrEmpty = 1;
  tp_ErrBufferFull = 2;

type
  tp_Buffer = record
    Data: array[0..tp_MaxElements - 1] of Double;
    Count: Integer;
  end;

var
  tp_LastError: Integer;

procedure tp_ClearBuffer(var B: tp_Buffer);
procedure tp_ClearError;
procedure tp_Heapify(var B: tp_Buffer);
function tp_Heappush(var B: tp_Buffer; Item: Double): Boolean;
function tp_Heappop(var B: tp_Buffer): Double;
function tp_Heappushpop(var B: tp_Buffer; Item: Double): Double;
function tp_Heapreplace(var B: tp_Buffer; Item: Double): Double;
procedure tp_HeapifyMax(var B: tp_Buffer);
function tp_HeappopMax(var B: tp_Buffer): Double;
function tp_HeapreplaceMax(var B: tp_Buffer; Item: Double): Double;

implementation

procedure tp_ClearBuffer(var B: tp_Buffer);
var
  I: Integer;
begin
  B.Count := 0;
  for I := 0 to tp_MaxElements - 1 do
    B.Data[I] := 0.0;
end;

procedure tp_ClearError;
begin
  tp_LastError := tp_ErrNone;
end;

procedure SiftDown(var B: tp_Buffer; StartPos: Integer; Pos: Integer);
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

procedure SiftUp(var B: tp_Buffer; Pos: Integer);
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

procedure SiftDownMax(var B: tp_Buffer; StartPos: Integer; Pos: Integer);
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

procedure SiftUpMax(var B: tp_Buffer; Pos: Integer);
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

procedure tp_Heapify(var B: tp_Buffer);
var
  I: Integer;
begin
  tp_ClearError;
  for I := (B.Count div 2) - 1 downto 0 do
    SiftUp(B, I);
end;

function tp_Heappush(var B: tp_Buffer; Item: Double): Boolean;
begin
  tp_ClearError;
  if B.Count >= tp_MaxElements then
  begin
    tp_LastError := tp_ErrBufferFull;
    tp_Heappush := False;
  end
  else
  begin
    B.Data[B.Count] := Item;
    B.Count := B.Count + 1;
    SiftDown(B, 0, B.Count - 1);
    tp_Heappush := True;
  end;
end;

function tp_Heappop(var B: tp_Buffer): Double;
var
  LastElt: Double;
begin
  tp_ClearError;
  if B.Count = 0 then
  begin
    tp_LastError := tp_ErrEmpty;
    tp_Heappop := 0.0;
  end
  else
  begin
    LastElt := B.Data[B.Count - 1];
    B.Count := B.Count - 1;
    if B.Count > 0 then
    begin
      tp_Heappop := B.Data[0];
      B.Data[0] := LastElt;
      SiftUp(B, 0);
    end
    else
      tp_Heappop := LastElt;
  end;
end;

function tp_Heappushpop(var B: tp_Buffer; Item: Double): Double;
begin
  tp_ClearError;
  tp_Heappushpop := Item;
  if (B.Count > 0) and (B.Data[0] < Item) then
  begin
    tp_Heappushpop := B.Data[0];
    B.Data[0] := Item;
    SiftUp(B, 0);
  end;
end;

function tp_Heapreplace(var B: tp_Buffer; Item: Double): Double;
begin
  tp_ClearError;
  if B.Count = 0 then
  begin
    tp_LastError := tp_ErrEmpty;
    tp_Heapreplace := 0.0;
  end
  else
  begin
    tp_Heapreplace := B.Data[0];
    B.Data[0] := Item;
    SiftUp(B, 0);
  end;
end;

procedure tp_HeapifyMax(var B: tp_Buffer);
var
  I: Integer;
begin
  tp_ClearError;
  for I := (B.Count div 2) - 1 downto 0 do
    SiftUpMax(B, I);
end;

function tp_HeappopMax(var B: tp_Buffer): Double;
var
  LastElt: Double;
begin
  tp_ClearError;
  if B.Count = 0 then
  begin
    tp_LastError := tp_ErrEmpty;
    tp_HeappopMax := 0.0;
  end
  else
  begin
    LastElt := B.Data[B.Count - 1];
    B.Count := B.Count - 1;
    if B.Count > 0 then
    begin
      tp_HeappopMax := B.Data[0];
      B.Data[0] := LastElt;
      SiftUpMax(B, 0);
    end
    else
      tp_HeappopMax := LastElt;
  end;
end;

function tp_HeapreplaceMax(var B: tp_Buffer; Item: Double): Double;
begin
  tp_ClearError;
  if B.Count = 0 then
  begin
    tp_LastError := tp_ErrEmpty;
    tp_HeapreplaceMax := 0.0;
  end
  else
  begin
    tp_HeapreplaceMax := B.Data[0];
    B.Data[0] := Item;
    SiftUpMax(B, 0);
  end;
end;

end.
