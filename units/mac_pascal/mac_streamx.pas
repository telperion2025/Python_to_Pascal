unit mac_streamx;

{ mac_streamx - Macintosh Pascal dialect byte-stream buffer (M9).

  Down-port of units/fpc/StreamX/StreamX.pas to the Macintosh Pascal
  dialect subset: a bounded 4096-byte caller buffer instead of a
  dynamic array (append-at-end with a separate read cursor, explicit
  compaction), Boolean success results instead of exceptions, and
  short strings instead of AnsiString.

  Write past capacity fails (returns False) without changing the
  buffer; reads clamp at the available count, as in the FPC unit.

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

const
  mac_MaxBytes = 4096;

type
  mac_StreamBuffer = record
    Data: array[0..mac_MaxBytes - 1] of Byte;
    Count: Integer;     { total bytes ever written (before compaction) }
    ReadPos: Integer;   { read cursor }
  end;

  mac_ShortString = string[255];

procedure mac_StreamInit(var B: mac_StreamBuffer);
procedure mac_StreamClear(var B: mac_StreamBuffer);
procedure mac_StreamCompact(var B: mac_StreamBuffer);
function mac_StreamAvailable(var B: mac_StreamBuffer): Integer;
function mac_StreamTotalLength(var B: mac_StreamBuffer): Integer;
function mac_StreamWriteByte(var B: mac_StreamBuffer; V: Byte): Boolean;
function mac_StreamWriteString(var B: mac_StreamBuffer;
  S: mac_ShortString): Boolean;
function mac_StreamReadByte(var B: mac_StreamBuffer;
  var V: Byte): Boolean;
function mac_StreamPeekByte(var B: mac_StreamBuffer;
  var V: Byte): Boolean;
function mac_StreamReadString(var B: mac_StreamBuffer; N: Integer;
  var S: mac_ShortString): Integer;

implementation

procedure mac_StreamInit(var B: mac_StreamBuffer);
begin
  B.Count := 0;
  B.ReadPos := 0;
end;

procedure mac_StreamClear(var B: mac_StreamBuffer);
begin
  B.Count := 0;
  B.ReadPos := 0;
end;

procedure mac_StreamCompact(var B: mac_StreamBuffer);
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

function mac_StreamAvailable(var B: mac_StreamBuffer): Integer;
begin
  mac_StreamAvailable := B.Count - B.ReadPos;
end;

function mac_StreamTotalLength(var B: mac_StreamBuffer): Integer;
begin
  mac_StreamTotalLength := B.Count;
end;

function mac_StreamWriteByte(var B: mac_StreamBuffer; V: Byte): Boolean;
begin
  if B.Count >= mac_MaxBytes then
    mac_StreamWriteByte := False
  else
  begin
    B.Data[B.Count] := V;
    B.Count := B.Count + 1;
    mac_StreamWriteByte := True;
  end;
end;

function mac_StreamWriteString(var B: mac_StreamBuffer;
  S: mac_ShortString): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := True;
  for I := 1 to Length(S) do
    if not mac_StreamWriteByte(B, Byte(S[I])) then
      Ok := False;
  mac_StreamWriteString := Ok;
end;

function mac_StreamReadByte(var B: mac_StreamBuffer;
  var V: Byte): Boolean;
begin
  if B.ReadPos < B.Count then
  begin
    V := B.Data[B.ReadPos];
    B.ReadPos := B.ReadPos + 1;
    mac_StreamReadByte := True;
  end
  else
  begin
    V := 0;
    mac_StreamReadByte := False;
  end;
end;

function mac_StreamPeekByte(var B: mac_StreamBuffer;
  var V: Byte): Boolean;
begin
  if B.ReadPos < B.Count then
  begin
    V := B.Data[B.ReadPos];
    mac_StreamPeekByte := True;
  end
  else
  begin
    V := 0;
    mac_StreamPeekByte := False;
  end;
end;

function mac_StreamReadString(var B: mac_StreamBuffer; N: Integer;
  var S: mac_ShortString): Integer;
var
  I: Integer;
begin
  if N > mac_StreamAvailable(B) then
    N := mac_StreamAvailable(B);
  if N < 0 then
    N := 0;
  S := '';
  for I := 1 to N do
  begin
    S := S + Chr(B.Data[B.ReadPos]);
    B.ReadPos := B.ReadPos + 1;
  end;
  mac_StreamReadString := N;
end;

end.
