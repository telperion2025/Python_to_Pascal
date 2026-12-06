unit lisa_streamx;

{ lisa_streamx - Lisa Pascal (Clascal-era) dialect byte-stream buffer (M9).

  Down-port of units/fpc/StreamX/StreamX.pas to a conservative Lisa
  Pascal subset: a bounded 4096-byte caller buffer instead of a
  dynamic array (append-at-end with a separate read cursor, explicit
  compaction), Boolean success results instead of exceptions, and
  short strings instead of AnsiString.

  Write past capacity fails (returns False) without changing the
  buffer; reads clamp at the available count, as in the FPC unit.

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_streamx (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_MaxBytes = 4096;

type
  lisa_StreamBuffer = record
    Data: array[0..lisa_MaxBytes - 1] of Byte;
    Count: Integer;     { total bytes ever written (before compaction) }
    ReadPos: Integer;   { read cursor }
  end;

  lisa_ShortString = string[255];

procedure lisa_StreamInit(var B: lisa_StreamBuffer);
procedure lisa_StreamClear(var B: lisa_StreamBuffer);
procedure lisa_StreamCompact(var B: lisa_StreamBuffer);
function lisa_StreamAvailable(var B: lisa_StreamBuffer): Integer;
function lisa_StreamTotalLength(var B: lisa_StreamBuffer): Integer;
function lisa_StreamWriteByte(var B: lisa_StreamBuffer; V: Byte): Boolean;
function lisa_StreamWriteString(var B: lisa_StreamBuffer;
  S: lisa_ShortString): Boolean;
function lisa_StreamReadByte(var B: lisa_StreamBuffer;
  var V: Byte): Boolean;
function lisa_StreamPeekByte(var B: lisa_StreamBuffer;
  var V: Byte): Boolean;
function lisa_StreamReadString(var B: lisa_StreamBuffer; N: Integer;
  var S: lisa_ShortString): Integer;

implementation

procedure lisa_StreamInit(var B: lisa_StreamBuffer);
begin
  B.Count := 0;
  B.ReadPos := 0;
end;

procedure lisa_StreamClear(var B: lisa_StreamBuffer);
begin
  B.Count := 0;
  B.ReadPos := 0;
end;

procedure lisa_StreamCompact(var B: lisa_StreamBuffer);
var
  Remaining, I: Integer;
begin
  if B.ReadPos > 0 then
  begin
    Remaining := B.Count - B.ReadPos;
    for I := 0 to Remaining - 1 do
      B.Data[I] := B.Data[B.ReadPos + I];
    B.Count := Remaining;
    B.ReadPos := 0;
  end;
end;

function lisa_StreamAvailable(var B: lisa_StreamBuffer): Integer;
begin
  lisa_StreamAvailable := B.Count - B.ReadPos;
end;

function lisa_StreamTotalLength(var B: lisa_StreamBuffer): Integer;
begin
  lisa_StreamTotalLength := B.Count;
end;

function lisa_StreamWriteByte(var B: lisa_StreamBuffer; V: Byte): Boolean;
begin
  if B.Count >= lisa_MaxBytes then
    lisa_StreamWriteByte := False
  else
  begin
    B.Data[B.Count] := V;
    B.Count := B.Count + 1;
    lisa_StreamWriteByte := True;
  end;
end;

function lisa_StreamWriteString(var B: lisa_StreamBuffer;
  S: lisa_ShortString): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := True;
  for I := 1 to Length(S) do
    if not lisa_StreamWriteByte(B, Byte(S[I])) then
      Ok := False;
  lisa_StreamWriteString := Ok;
end;

function lisa_StreamReadByte(var B: lisa_StreamBuffer;
  var V: Byte): Boolean;
begin
  if B.ReadPos < B.Count then
  begin
    V := B.Data[B.ReadPos];
    B.ReadPos := B.ReadPos + 1;
    lisa_StreamReadByte := True;
  end
  else
  begin
    V := 0;
    lisa_StreamReadByte := False;
  end;
end;

function lisa_StreamPeekByte(var B: lisa_StreamBuffer;
  var V: Byte): Boolean;
begin
  if B.ReadPos < B.Count then
  begin
    V := B.Data[B.ReadPos];
    lisa_StreamPeekByte := True;
  end
  else
  begin
    V := 0;
    lisa_StreamPeekByte := False;
  end;
end;

function lisa_StreamReadString(var B: lisa_StreamBuffer; N: Integer;
  var S: lisa_ShortString): Integer;
var
  I: Integer;
begin
  if N > lisa_StreamAvailable(B) then
    N := lisa_StreamAvailable(B);
  if N < 0 then
    N := 0;
  S := '';
  for I := 1 to N do
  begin
    S := S + Chr(B.Data[B.ReadPos]);
    B.ReadPos := B.ReadPos + 1;
  end;
  lisa_StreamReadString := N;
end;

end.
