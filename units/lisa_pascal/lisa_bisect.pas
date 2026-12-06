unit lisa_bisect;

{ lisa_bisect - Lisa Pascal (Clascal-era) dialect port of Python's bisect (M9).

  Down-port of units/fpc/Bisect/Bisect.pas (itself a port of CPython
  Modules/_bisectmodule.c, 3.12 branch SHA 40533a4) to a conservative
  Lisa Pascal subset: fixed-size caller buffers instead of dynamic
  arrays, explicit Lo/Hi parameters instead of defaults, error codes
  instead of exceptions. The key= function pointer is kept, as in
  mac_bisect.

  Error handling mirrors tp_bisect: routines set the unit-global
  lisa_LastError and return -1 / False on failure:
    0 = no error
    1 = lo must be non-negative
    2 = list index out of range (probe past Count, as in CPython)
    3 = buffer full (insort beyond lisa_MaxElements)

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. This source is translated from
  mac_bisect (verified under FPC macpas mode) with lisa_ prefixes;
  a temporary FPC objfpc syntax check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_MaxElements = 1024;
  lisa_ErrNone = 0;
  lisa_ErrNegativeLo = 1;
  lisa_ErrIndexRange = 2;
  lisa_ErrBufferFull = 3;

type
  lisa_Buffer = record
    Data: array[0..lisa_MaxElements - 1] of Double;
    Count: Integer;
  end;

  lisa_KeyFunction = function(V: Double): Double;

var
  lisa_LastError: Integer;

procedure lisa_ClearBuffer(var B: lisa_Buffer);
procedure lisa_ClearError;
function lisa_BisectLeft(var B: lisa_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: lisa_KeyFunction): Integer;
function lisa_BisectRight(var B: lisa_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: lisa_KeyFunction): Integer;
function lisa_BisectLeftAll(var B: lisa_Buffer; X: Double;
  Key: lisa_KeyFunction): Integer;
function lisa_BisectRightAll(var B: lisa_Buffer; X: Double;
  Key: lisa_KeyFunction): Integer;
function lisa_InsorLeft(var B: lisa_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: lisa_KeyFunction): Boolean;
function lisa_InsorRight(var B: lisa_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: lisa_KeyFunction): Boolean;
function lisa_InsorLeftAll(var B: lisa_Buffer; X: Double;
  Key: lisa_KeyFunction): Boolean;
function lisa_InsorRightAll(var B: lisa_Buffer; X: Double;
  Key: lisa_KeyFunction): Boolean;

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

function KeyOf(V: Double; Key: lisa_KeyFunction): Double;
begin
  if Key <> nil then
    KeyOf := Key(V)
  else
    KeyOf := V;
end;

function lisa_BisectLeft(var B: lisa_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: lisa_KeyFunction): Integer;
var
  Mid: Integer;
  V: Double;
  Failed: Boolean;
begin
  lisa_ClearError;
  Failed := False;
  if Lo < 0 then
  begin
    lisa_LastError := lisa_ErrNegativeLo;
    Failed := True;
  end;
  if Hi = -1 then
    Hi := B.Count;
  while (Lo < Hi) and not Failed do
  begin
    Mid := Lo + (Hi - Lo) div 2;
    if Mid >= B.Count then
    begin
      lisa_LastError := lisa_ErrIndexRange;
      Failed := True;
    end
    else
    begin
      V := KeyOf(B.Data[Mid], Key);
      if V < X then
        Lo := Mid + 1
      else
        Hi := Mid;
    end;
  end;
  if Failed then
    lisa_BisectLeft := -1
  else
    lisa_BisectLeft := Lo;
end;

function lisa_BisectRight(var B: lisa_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: lisa_KeyFunction): Integer;
var
  Mid: Integer;
  V: Double;
  Failed: Boolean;
begin
  lisa_ClearError;
  Failed := False;
  if Lo < 0 then
  begin
    lisa_LastError := lisa_ErrNegativeLo;
    Failed := True;
  end;
  if Hi = -1 then
    Hi := B.Count;
  while (Lo < Hi) and not Failed do
  begin
    Mid := Lo + (Hi - Lo) div 2;
    if Mid >= B.Count then
    begin
      lisa_LastError := lisa_ErrIndexRange;
      Failed := True;
    end
    else
    begin
      V := KeyOf(B.Data[Mid], Key);
      if X < V then
        Hi := Mid
      else
        Lo := Mid + 1;
    end;
  end;
  if Failed then
    lisa_BisectRight := -1
  else
    lisa_BisectRight := Lo;
end;

function lisa_BisectLeftAll(var B: lisa_Buffer; X: Double;
  Key: lisa_KeyFunction): Integer;
begin
  lisa_BisectLeftAll := lisa_BisectLeft(B, X, 0, -1, Key);
end;

function lisa_BisectRightAll(var B: lisa_Buffer; X: Double;
  Key: lisa_KeyFunction): Integer;
begin
  lisa_BisectRightAll := lisa_BisectRight(B, X, 0, -1, Key);
end;

function InsertAt(var B: lisa_Buffer; Index: Integer;
  X: Double): Boolean;
var
  I: Integer;
begin
  if B.Count >= lisa_MaxElements then
  begin
    lisa_LastError := lisa_ErrBufferFull;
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

function lisa_InsorLeft(var B: lisa_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: lisa_KeyFunction): Boolean;
var
  Index: Integer;
begin
  Index := lisa_BisectLeft(B, KeyOf(X, Key), Lo, Hi, Key);
  if Index < 0 then
    lisa_InsorLeft := False
  else
    lisa_InsorLeft := InsertAt(B, Index, X);
end;

function lisa_InsorRight(var B: lisa_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: lisa_KeyFunction): Boolean;
var
  Index: Integer;
begin
  Index := lisa_BisectRight(B, KeyOf(X, Key), Lo, Hi, Key);
  if Index < 0 then
    lisa_InsorRight := False
  else
    lisa_InsorRight := InsertAt(B, Index, X);
end;

function lisa_InsorLeftAll(var B: lisa_Buffer; X: Double;
  Key: lisa_KeyFunction): Boolean;
begin
  lisa_InsorLeftAll := lisa_InsorLeft(B, X, 0, -1, Key);
end;

function lisa_InsorRightAll(var B: lisa_Buffer; X: Double;
  Key: lisa_KeyFunction): Boolean;
begin
  lisa_InsorRightAll := lisa_InsorRight(B, X, 0, -1, Key);
end;

end.
