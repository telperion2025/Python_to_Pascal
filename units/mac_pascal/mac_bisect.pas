unit mac_bisect;

{ mac_bisect - Macintosh Pascal dialect port of Python's bisect (M9).

  Down-port of units/fpc/Bisect/Bisect.pas (itself a port of CPython
  Modules/_bisectmodule.c, 3.12 branch SHA 40533a4) to the
  Macintosh-Pascal dialect subset: fixed-size caller buffers instead
  of dynamic arrays, explicit Lo/Hi parameters instead of defaults,
  error codes instead of exceptions. The key= function pointer is
  kept (Macintosh Pascal procedural types were verified working).

  Error handling mirrors tp_bisect: routines set the unit-global
  mac_LastError and return -1 / False on failure:
    0 = no error
    1 = lo must be non-negative
    2 = list index out of range (probe past Count, as in CPython)
    3 = buffer full (insort beyond mac_MaxElements)

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

const
  mac_MaxElements = 1024;
  mac_ErrNone = 0;
  mac_ErrNegativeLo = 1;
  mac_ErrIndexRange = 2;
  mac_ErrBufferFull = 3;

type
  mac_Buffer = record
    Data: array[0..mac_MaxElements - 1] of Double;
    Count: Integer;
  end;

  mac_KeyFunction = function(V: Double): Double;

var
  mac_LastError: Integer;

procedure mac_ClearBuffer(var B: mac_Buffer);
procedure mac_ClearError;
function mac_BisectLeft(var B: mac_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: mac_KeyFunction): Integer;
function mac_BisectRight(var B: mac_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: mac_KeyFunction): Integer;
function mac_BisectLeftAll(var B: mac_Buffer; X: Double;
  Key: mac_KeyFunction): Integer;
function mac_BisectRightAll(var B: mac_Buffer; X: Double;
  Key: mac_KeyFunction): Integer;
function mac_InsorLeft(var B: mac_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: mac_KeyFunction): Boolean;
function mac_InsorRight(var B: mac_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: mac_KeyFunction): Boolean;
function mac_InsorLeftAll(var B: mac_Buffer; X: Double;
  Key: mac_KeyFunction): Boolean;
function mac_InsorRightAll(var B: mac_Buffer; X: Double;
  Key: mac_KeyFunction): Boolean;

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

function KeyOf(V: Double; Key: mac_KeyFunction): Double;
begin
  if Key <> nil then
    KeyOf := Key(V)
  else
    KeyOf := V;
end;

function mac_BisectLeft(var B: mac_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: mac_KeyFunction): Integer;
var
  Mid: Integer;
  V: Double;
  Failed: Boolean;
begin
  mac_ClearError;
  Failed := False;
  if Lo < 0 then
  begin
    mac_LastError := mac_ErrNegativeLo;
    Failed := True;
  end;
  if Hi = -1 then
    Hi := B.Count;
  while (Lo < Hi) and not Failed do
  begin
    Mid := Lo + (Hi - Lo) div 2;
    if Mid >= B.Count then
    begin
      mac_LastError := mac_ErrIndexRange;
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
    mac_BisectLeft := -1
  else
    mac_BisectLeft := Lo;
end;

function mac_BisectRight(var B: mac_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: mac_KeyFunction): Integer;
var
  Mid: Integer;
  V: Double;
  Failed: Boolean;
begin
  mac_ClearError;
  Failed := False;
  if Lo < 0 then
  begin
    mac_LastError := mac_ErrNegativeLo;
    Failed := True;
  end;
  if Hi = -1 then
    Hi := B.Count;
  while (Lo < Hi) and not Failed do
  begin
    Mid := Lo + (Hi - Lo) div 2;
    if Mid >= B.Count then
    begin
      mac_LastError := mac_ErrIndexRange;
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
    mac_BisectRight := -1
  else
    mac_BisectRight := Lo;
end;

function mac_BisectLeftAll(var B: mac_Buffer; X: Double;
  Key: mac_KeyFunction): Integer;
begin
  mac_BisectLeftAll := mac_BisectLeft(B, X, 0, -1, Key);
end;

function mac_BisectRightAll(var B: mac_Buffer; X: Double;
  Key: mac_KeyFunction): Integer;
begin
  mac_BisectRightAll := mac_BisectRight(B, X, 0, -1, Key);
end;

function InsertAt(var B: mac_Buffer; Index: Integer;
  X: Double): Boolean;
var
  I: Integer;
begin
  if B.Count >= mac_MaxElements then
  begin
    mac_LastError := mac_ErrBufferFull;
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

function mac_InsorLeft(var B: mac_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: mac_KeyFunction): Boolean;
var
  Index: Integer;
begin
  Index := mac_BisectLeft(B, KeyOf(X, Key), Lo, Hi, Key);
  if Index < 0 then
    mac_InsorLeft := False
  else
    mac_InsorLeft := InsertAt(B, Index, X);
end;

function mac_InsorRight(var B: mac_Buffer; X: Double;
  Lo: Integer; Hi: Integer; Key: mac_KeyFunction): Boolean;
var
  Index: Integer;
begin
  Index := mac_BisectRight(B, KeyOf(X, Key), Lo, Hi, Key);
  if Index < 0 then
    mac_InsorRight := False
  else
    mac_InsorRight := InsertAt(B, Index, X);
end;

function mac_InsorLeftAll(var B: mac_Buffer; X: Double;
  Key: mac_KeyFunction): Boolean;
begin
  mac_InsorLeftAll := mac_InsorLeft(B, X, 0, -1, Key);
end;

function mac_InsorRightAll(var B: mac_Buffer; X: Double;
  Key: mac_KeyFunction): Boolean;
begin
  mac_InsorRightAll := mac_InsorRight(B, X, 0, -1, Key);
end;

end.
