unit tp_bisect;

{ tp_bisect - Turbo Pascal dialect port of Python's bisect module (M9).

  Down-port of units/fpc/Bisect/Bisect.pas (itself a port of CPython
  Modules/_bisectmodule.c, 3.12 branch SHA 40533a4) to the Turbo
  Pascal dialect subset: fixed-size caller buffers instead of dynamic
  arrays, explicit Lo/Hi parameters instead of defaults, error codes
  instead of exceptions, and no key= function pointer (Turbo Pascal
  procedural types are not used; the FPC header documents dropping
  key= as an accepted down-port seam).

  Error handling: routines set the unit-global tp_LastError and
  return -1 / False on failure:
    0 = no error
    1 = lo must be non-negative
    2 = list index out of range (probe past Count, as in CPython)
    3 = buffer full (insort beyond tp_MaxElements)

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

const
  tp_MaxElements = 1024;
  tp_ErrNone = 0;
  tp_ErrNegativeLo = 1;
  tp_ErrIndexRange = 2;
  tp_ErrBufferFull = 3;

type
  tp_Buffer = record
    Data: array[0..tp_MaxElements - 1] of Double;
    Count: Integer;
  end;

var
  tp_LastError: Integer;

procedure tp_ClearBuffer(var B: tp_Buffer);
procedure tp_ClearError;
function tp_BisectLeft(var B: tp_Buffer; X: Double;
  Lo: Integer; Hi: Integer): Integer;
function tp_BisectRight(var B: tp_Buffer; X: Double;
  Lo: Integer; Hi: Integer): Integer;
function tp_BisectLeftAll(var B: tp_Buffer; X: Double): Integer;
function tp_BisectRightAll(var B: tp_Buffer; X: Double): Integer;
function tp_InsorLeft(var B: tp_Buffer; X: Double;
  Lo: Integer; Hi: Integer): Boolean;
function tp_InsorRight(var B: tp_Buffer; X: Double;
  Lo: Integer; Hi: Integer): Boolean;
function tp_InsorLeftAll(var B: tp_Buffer; X: Double): Boolean;
function tp_InsorRightAll(var B: tp_Buffer; X: Double): Boolean;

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

function tp_BisectLeft(var B: tp_Buffer; X: Double;
  Lo: Integer; Hi: Integer): Integer;
var
  Mid: Integer;
  V: Double;
begin
  tp_ClearError;
  if Lo < 0 then
  begin
    tp_LastError := tp_ErrNegativeLo;
    tp_BisectLeft := -1;
  end
  else
  begin
    if Hi = -1 then
      Hi := B.Count;
    while Lo < Hi do
    begin
      Mid := Lo + (Hi - Lo) div 2;
      if Mid >= B.Count then
      begin
        tp_LastError := tp_ErrIndexRange;
        Lo := Hi;
      end
      else
      begin
        V := B.Data[Mid];
        if V < X then
          Lo := Mid + 1
        else
          Hi := Mid;
      end;
    end;
    if tp_LastError = tp_ErrNone then
      tp_BisectLeft := Lo
    else
      tp_BisectLeft := -1;
  end;
end;

function tp_BisectRight(var B: tp_Buffer; X: Double;
  Lo: Integer; Hi: Integer): Integer;
var
  Mid: Integer;
  V: Double;
begin
  tp_ClearError;
  if Lo < 0 then
  begin
    tp_LastError := tp_ErrNegativeLo;
    tp_BisectRight := -1;
  end
  else
  begin
    if Hi = -1 then
      Hi := B.Count;
    while Lo < Hi do
    begin
      Mid := Lo + (Hi - Lo) div 2;
      if Mid >= B.Count then
      begin
        tp_LastError := tp_ErrIndexRange;
        Lo := Hi;
      end
      else
      begin
        V := B.Data[Mid];
        if X < V then
          Hi := Mid
        else
          Lo := Mid + 1;
      end;
    end;
    if tp_LastError = tp_ErrNone then
      tp_BisectRight := Lo
    else
      tp_BisectRight := -1;
  end;
end;

function tp_BisectLeftAll(var B: tp_Buffer; X: Double): Integer;
begin
  tp_BisectLeftAll := tp_BisectLeft(B, X, 0, -1);
end;

function tp_BisectRightAll(var B: tp_Buffer; X: Double): Integer;
begin
  tp_BisectRightAll := tp_BisectRight(B, X, 0, -1);
end;

function InsertAt(var B: tp_Buffer; Index: Integer;
  X: Double): Boolean;
var
  I: Integer;
begin
  if B.Count >= tp_MaxElements then
  begin
    tp_LastError := tp_ErrBufferFull;
    InsertAt := False;
  end
  else
  begin
    if Index > B.Count then
      Index := B.Count;
    if Index < 0 then
      Index := 0;
    I := B.Count;
    while I > Index do
    begin
      B.Data[I] := B.Data[I - 1];
      I := I - 1;
    end;
    B.Data[Index] := X;
    B.Count := B.Count + 1;
    InsertAt := True;
  end;
end;

function tp_InsorLeft(var B: tp_Buffer; X: Double;
  Lo: Integer; Hi: Integer): Boolean;
var
  Index: Integer;
begin
  Index := tp_BisectLeft(B, X, Lo, Hi);
  if Index < 0 then
    tp_InsorLeft := False
  else
    tp_InsorLeft := InsertAt(B, Index, X);
end;

function tp_InsorRight(var B: tp_Buffer; X: Double;
  Lo: Integer; Hi: Integer): Boolean;
var
  Index: Integer;
begin
  Index := tp_BisectRight(B, X, Lo, Hi);
  if Index < 0 then
    tp_InsorRight := False
  else
    tp_InsorRight := InsertAt(B, Index, X);
end;

function tp_InsorLeftAll(var B: tp_Buffer; X: Double): Boolean;
begin
  tp_InsorLeftAll := tp_InsorLeft(B, X, 0, -1);
end;

function tp_InsorRightAll(var B: tp_Buffer; X: Double): Boolean;
begin
  tp_InsorRightAll := tp_InsorRight(B, X, 0, -1);
end;

end.
