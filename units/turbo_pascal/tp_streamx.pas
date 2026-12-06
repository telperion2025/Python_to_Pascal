unit tp_streamx;

{ tp_streamx - Turbo Pascal dialect byte-stream buffer (M9).

  Down-port of units/fpc/StreamX/StreamX.pas to the Turbo Pascal
  dialect subset: a bounded 4096-byte caller buffer instead of a
  dynamic array (append-at-end with a separate read cursor, explicit
  compaction), Boolean success results instead of exceptions, and
  short strings instead of AnsiString.

  Write past capacity fails (returns False) without changing the
  buffer; reads clamp at the available count, as in the FPC unit.

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

const
  tp_MaxBytes = 4096;

type
  tp_StreamBuffer = record
    Data: array[0..tp_MaxBytes - 1] of Byte;
    Count: Integer;     { total bytes ever written (before compaction) }
    ReadPos: Integer;   { read cursor }
  end;

  tp_ShortString = string[255];

procedure tp_StreamInit(var B: tp_StreamBuffer);
procedure tp_StreamClear(var B: tp_StreamBuffer);
procedure tp_StreamCompact(var B: tp_StreamBuffer);
function tp_StreamAvailable(var B: tp_StreamBuffer): Integer;
function tp_StreamTotalLength(var B: tp_StreamBuffer): Integer;
function tp_StreamWriteByte(var B: tp_StreamBuffer; V: Byte): Boolean;
function tp_StreamWriteString(var B: tp_StreamBuffer;
  S: tp_ShortString): Boolean;
function tp_StreamReadByte(var B: tp_StreamBuffer;
  var V: Byte): Boolean;
function tp_StreamPeekByte(var B: tp_StreamBuffer;
  var V: Byte): Boolean;
function tp_StreamReadString(var B: tp_StreamBuffer; N: Integer;
  var S: tp_ShortString): Integer;

implementation

procedure tp_StreamInit(var B: tp_StreamBuffer);
begin
  B.Count := 0;
  B.ReadPos := 0;
end;

procedure tp_StreamClear(var B: tp_StreamBuffer);
begin
  B.Count := 0;
  B.ReadPos := 0;
end;

procedure tp_StreamCompact(var B: tp_StreamBuffer);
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

function tp_StreamAvailable(var B: tp_StreamBuffer): Integer;
begin
  tp_StreamAvailable := B.Count - B.ReadPos;
end;

function tp_StreamTotalLength(var B: tp_StreamBuffer): Integer;
begin
  tp_StreamTotalLength := B.Count;
end;

function tp_StreamWriteByte(var B: tp_StreamBuffer; V: Byte): Boolean;
begin
  if B.Count >= tp_MaxBytes then
    tp_StreamWriteByte := False
  else
  begin
    B.Data[B.Count] := V;
    B.Count := B.Count + 1;
    tp_StreamWriteByte := True;
  end;
end;

function tp_StreamWriteString(var B: tp_StreamBuffer;
  S: tp_ShortString): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := True;
  for I := 1 to Length(S) do
    if not tp_StreamWriteByte(B, Byte(S[I])) then
      Ok := False;
  tp_StreamWriteString := Ok;
end;

function tp_StreamReadByte(var B: tp_StreamBuffer;
  var V: Byte): Boolean;
begin
  if B.ReadPos < B.Count then
  begin
    V := B.Data[B.ReadPos];
    B.ReadPos := B.ReadPos + 1;
    tp_StreamReadByte := True;
  end
  else
  begin
    V := 0;
    tp_StreamReadByte := False;
  end;
end;

function tp_StreamPeekByte(var B: tp_StreamBuffer;
  var V: Byte): Boolean;
begin
  if B.ReadPos < B.Count then
  begin
    V := B.Data[B.ReadPos];
    tp_StreamPeekByte := True;
  end
  else
  begin
    V := 0;
    tp_StreamPeekByte := False;
  end;
end;

function tp_StreamReadString(var B: tp_StreamBuffer; N: Integer;
  var S: tp_ShortString): Integer;
var
  I: Integer;
begin
  if N > tp_StreamAvailable(B) then
    N := tp_StreamAvailable(B);
  if N < 0 then
    N := 0;
  S := '';
  for I := 1 to N do
  begin
    S := S + Chr(B.Data[B.ReadPos]);
    B.ReadPos := B.ReadPos + 1;
  end;
  tp_StreamReadString := N;
end;

end.
