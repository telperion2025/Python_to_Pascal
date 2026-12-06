unit mac_heap;

{ mac_heap - Macintosh Pascal dialect port of Python's heapq core (M9).

  Down-port of the plain-heap part of units/fpc/Heap/Heap.pas (itself
  a port of CPython Lib/heapq.py / Modules/_heapqmodule.c, 3.12
  branch SHA 40533a4) to the Macintosh Pascal dialect subset: bounded
  1024-element caller buffer instead of dynamic arrays, error codes
  instead of exceptions. Sift routines follow _siftdown/_siftup (and
  the _max variants) step for step, so internal arrangements match.

  Error handling: routines set mac_LastError:
    0 = no error
    1 = index out of range (pop/replace on an empty heap, as CPython)
    2 = buffer full (push beyond mac_MaxElements)
  Heappop/Heapreplace return 0.0 on the empty-heap error.

  Documented gaps for down-ports: nsmallest/nlargest/merge (the
  decorated-entry algorithm) are not ported in this dialect subset;
  they remain in the FPC Heap unit.

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

const
  mac_MaxElements = 1024;
  mac_ErrNone = 0;
  mac_ErrEmpty = 1;
  mac_ErrBufferFull = 2;

type
  mac_Buffer = record
    Data: array[0..mac_MaxElements - 1] of Double;
    Count: Integer;
  end;

var
  mac_LastError: Integer;

procedure mac_ClearBuffer(var B: mac_Buffer);
procedure mac_ClearError;
procedure mac_Heapify(var B: mac_Buffer);
function mac_Heappush(var B: mac_Buffer; Item: Double): Boolean;
function mac_Heappop(var B: mac_Buffer): Double;
function mac_Heappushpop(var B: mac_Buffer; Item: Double): Double;
function mac_Heapreplace(var B: mac_Buffer; Item: Double): Double;
procedure mac_HeapifyMax(var B: mac_Buffer);
function mac_HeappopMax(var B: mac_Buffer): Double;
function mac_HeapreplaceMax(var B: mac_Buffer; Item: Double): Double;

implementation

procedure mac_ClearBuffer(var B: mac_Buffer);
var
  I: Integer;
begin
  B.Count := 0;
  for I := 0 to mac_MaxElements - 1 do
    B.Data[I] := 0.0;
end;

procedure mac_ClearError;
begin
  mac_LastError := mac_ErrNone;
end;

procedure SiftDown(var B: mac_Buffer; StartPos: Integer; Pos: Integer);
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

procedure SiftUp(var B: mac_Buffer; Pos: Integer);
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

procedure SiftDownMax(var B: mac_Buffer; StartPos: Integer; Pos: Integer);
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

procedure SiftUpMax(var B: mac_Buffer; Pos: Integer);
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

procedure mac_Heapify(var B: mac_Buffer);
var
  I: Integer;
begin
  mac_ClearError;
  for I := (B.Count div 2) - 1 downto 0 do
    SiftUp(B, I);
end;

function mac_Heappush(var B: mac_Buffer; Item: Double): Boolean;
begin
  mac_ClearError;
  if B.Count >= mac_MaxElements then
  begin
    mac_LastError := mac_ErrBufferFull;
    mac_Heappush := False;
  end
  else
  begin
    B.Data[B.Count] := Item;
    B.Count := B.Count + 1;
    SiftDown(B, 0, B.Count - 1);
    mac_Heappush := True;
  end;
end;

function mac_Heappop(var B: mac_Buffer): Double;
var
  LastElt: Double;
begin
  mac_ClearError;
  if B.Count = 0 then
  begin
    mac_LastError := mac_ErrEmpty;
    mac_Heappop := 0.0;
  end
  else
  begin
    LastElt := B.Data[B.Count - 1];
    B.Count := B.Count - 1;
    if B.Count > 0 then
    begin
      mac_Heappop := B.Data[0];
      B.Data[0] := LastElt;
      SiftUp(B, 0);
    end
    else
      mac_Heappop := LastElt;
  end;
end;

function mac_Heappushpop(var B: mac_Buffer; Item: Double): Double;
begin
  mac_ClearError;
  mac_Heappushpop := Item;
  if (B.Count > 0) and (B.Data[0] < Item) then
  begin
    mac_Heappushpop := B.Data[0];
    B.Data[0] := Item;
    SiftUp(B, 0);
  end;
end;

function mac_Heapreplace(var B: mac_Buffer; Item: Double): Double;
begin
  mac_ClearError;
  if B.Count = 0 then
  begin
    mac_LastError := mac_ErrEmpty;
    mac_Heapreplace := 0.0;
  end
  else
  begin
    mac_Heapreplace := B.Data[0];
    B.Data[0] := Item;
    SiftUp(B, 0);
  end;
end;

procedure mac_HeapifyMax(var B: mac_Buffer);
var
  I: Integer;
begin
  mac_ClearError;
  for I := (B.Count div 2) - 1 downto 0 do
    SiftUpMax(B, I);
end;

function mac_HeappopMax(var B: mac_Buffer): Double;
var
  LastElt: Double;
begin
  mac_ClearError;
  if B.Count = 0 then
  begin
    mac_LastError := mac_ErrEmpty;
    mac_HeappopMax := 0.0;
  end
  else
  begin
    LastElt := B.Data[B.Count - 1];
    B.Count := B.Count - 1;
    if B.Count > 0 then
    begin
      mac_HeappopMax := B.Data[0];
      B.Data[0] := LastElt;
      SiftUpMax(B, 0);
    end
    else
      mac_HeappopMax := LastElt;
  end;
end;

function mac_HeapreplaceMax(var B: mac_Buffer; Item: Double): Double;
begin
  mac_ClearError;
  if B.Count = 0 then
  begin
    mac_LastError := mac_ErrEmpty;
    mac_HeapreplaceMax := 0.0;
  end
  else
  begin
    mac_HeapreplaceMax := B.Data[0];
    B.Data[0] := Item;
    SiftUpMax(B, 0);
  end;
end;

end.
