unit SnappyX;

{ SnappyX - the fast compression Snappy, as in the Python package
  python-snappy. Parquet files use it for their pages.

    Small := SnappyX.SnappyCompress(Data);
    Data := SnappyX.SnappyDecompress(Small);

  Own code after the public description of the format
  (format_description.txt of google/snappy). The compressor finds repeated
  runs through a table of four-byte groups; its output is valid for every
  Snappy reader, but not the same bytes as Google's. Framed streams (.sz)
  are not supported.

  Goldens: src/snappy_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  ESnappyError = class(Exception);

function SnappyCompress(const Data: TByteArray): TByteArray;
function SnappyDecompress(const Data: TByteArray): TByteArray;
{ the size after decompression, read from the start of the data }
function SnappyLength(const Data: TByteArray): Int64;

implementation

{ pieces that are compressed on their own, and the size of the table for the
  search }
const
  cBlock = 65536;
  cHashBits = 14;

procedure Fail;
begin
  raise ESnappyError.Create('Error while decompressing: invalid input');
end;

{ the size after decompression is in front: seven bits in each byte, the
  lowest first }
function ReadLength(const Data: TByteArray; out Pos: Integer): Int64;
var
  Shift: Integer;
begin
  Result := 0;
  Pos := 0;
  Shift := 0;
  repeat
    if (Pos > High(Data)) or (Shift > 28) then
      Fail;
    Result := Result or (Int64(Data[Pos] and $7F) shl Shift);
    Inc(Shift, 7);
    Inc(Pos);
  until Data[Pos - 1] < $80;
  if Result > $FFFFFFFF then
    Fail;
end;

function SnappyLength(const Data: TByteArray): Int64;
var
  Pos: Integer;
begin
  Result := ReadLength(Data, Pos);
end;

function SnappyDecompress(const Data: TByteArray): TByteArray;
var
  Size, Count, Offset, Extra: Int64;
  Pos, Done, I: Integer;
  Tag: Byte;

  { a number, low byte first }
  function Take(Bytes: Integer): Int64;
  var
    K: Integer;
  begin
    if Bytes > Length(Data) - Pos then
      Fail;
    Result := 0;
    for K := Bytes - 1 downto 0 do
      Result := (Result shl 8) or Data[Pos + K];
    Inc(Pos, Bytes);
  end;

begin
  Result := nil;
  Size := ReadLength(Data, Pos);
  { an element of three bytes gives at most 64 }
  if Size > Int64(Length(Data)) * 32 then
    Fail;
  SetLength(Result, Size);
  Done := 0;
  while Pos < Length(Data) do
  begin
    Tag := Data[Pos];
    Inc(Pos);
    { the two lowest bits tell what comes: 0 for literals, 1 to 3 for a copy
      with 1, 2 or 4 bytes of distance }
    if Tag and 3 = 0 then
    begin
      Count := (Tag shr 2) + 1;
      { 60 to 63 say that 1 to 4 bytes hold the length }
      if Count > 60 then
      begin
        Extra := Take(Count - 60);
        Count := Extra + 1;
      end;
      if (Count > Length(Data) - Pos) or (Count > Size - Done) then
        Fail;
      Move(Data[Pos], Result[Done], Count);
      Inc(Pos, Count);
      Inc(Done, Count);
      Continue;
    end;
    { 4 to 11 bytes from up to 2047 back; the top bits of the distance are in
      the first byte }
    case Tag and 3 of
      1:
      begin
        Count := ((Tag shr 2) and 7) + 4;
        Offset := (Int64(Tag shr 5) shl 8) or Take(1);
      end;
      2:
      begin
        Count := (Tag shr 2) + 1;
        Offset := Take(2);
      end;
    else
      Count := (Tag shr 2) + 1;
      Offset := Take(4);
    end;
    { a copy cannot start before the data or end behind the promised size }
    if (Offset = 0) or (Offset > Done) or (Count > Size - Done) then
      Fail;
    if Offset >= Count then
      Move(Result[Done - Offset], Result[Done], Count)
    else
      { the run repeats itself }
      for I := Done to Done + Count - 1 do
        Result[I] := Result[I - Offset];
    Inc(Done, Count);
  end;
  if Done <> Size then
    Fail;
end;

function SnappyCompress(const Data: TByteArray): TByteArray;
var
  Out_: TByteArray;
  Size: Integer;
  { where a group of four bytes was seen last, plus 1 }
  Seen: array of Integer;

  procedure Put(B: Byte);
  begin
    Out_[Size] := B;
    Inc(Size);
  end;

  { bytes that are written as they are }
  procedure PutLiteral(First, Count: Integer);
  var
    N, Bytes: Integer;
  begin
    if Count = 0 then
      Exit;
    N := Count - 1;
    { up to 60 bytes the length is in the first byte }
    if N < 60 then
      Put(N shl 2)
    else
    begin
      Bytes := 1;
      while (Bytes < 4) and (N shr (8 * Bytes) > 0) do
        Inc(Bytes);
      Put((59 + Bytes) shl 2);
      while Bytes > 0 do
      begin
        Put(N and $FF);
        N := N shr 8;
        Dec(Bytes);
      end;
    end;
    Move(Data[First], Out_[Size], Count);
    Inc(Size, Count);
  end;

  { a copy; one element holds at most 64 bytes }
  procedure PutCopy(Offset, Count: Integer);
  var
    N: Integer;
  begin
    while Count > 0 do
    begin
      N := Count;
      if N > 64 then
        N := 64;
      { no rest of fewer than four }
      if (Count > 64) and (Count < 68) then
        N := 60;
      { the form with two bytes, if length and distance are small enough }
      if (N >= 4) and (N <= 11) and (Offset < 2048) then
      begin
        Put(1 or ((N - 4) shl 2) or ((Offset shr 8) shl 5));
        Put(Offset and $FF);
      end
      else
      begin
        Put(2 or ((N - 1) shl 2));
        Put(Offset and $FF);
        Put(Offset shr 8);
      end;
      Dec(Count, N);
    end;
  end;

var
  First, Stop, Pos, Start, Before, Count, Misses: Integer;
  Group, N: LongWord;
  Slot: Integer;
begin
  Out_ := nil;
  Seen := nil;
  { the largest size that the data can get, so that no write needs a check }
  SetLength(Out_, 32 + Length(Data) + Length(Data) div 6);
  SetLength(Seen, 1 shl cHashBits);
  Size := 0;
  { the size, seven bits in each byte }
  N := Length(Data);
  while N >= $80 do
  begin
    Put((N and $7F) or $80);
    N := N shr 7;
  end;
  Put(N);

  First := 0;
  { distances in a piece of 64 KB always fit into two bytes }
  while First < Length(Data) do
  begin
    Stop := First + cBlock;
    if Stop > Length(Data) then
      Stop := Length(Data);
    Pos := First;
    Start := First;
    Misses := 0;
    while Pos + 4 <= Stop do
    begin
      { four bytes that were seen before are the start of a copy }
      Group := PLongWord(@Data[Pos])^;
      Slot := ((QWord(Group) * $1E35A7BD) and $FFFFFFFF) shr
        (32 - cHashBits);
      { places are stored plus 1, so that 0 means "never seen" }
      Before := Seen[Slot] - 1;
      Seen[Slot] := Pos + 1;
      if (Before < First) or (PLongWord(@Data[Before])^ <> Group) then
      begin
        { data that does not repeat is passed with longer steps }
        Inc(Misses);
        Inc(Pos, 1 + Misses shr 5);
        Continue;
      end;
      Misses := 0;
      { the bytes since the last copy, and then this one }
      PutLiteral(Start, Pos - Start);
      Count := 4;
      while (Pos + Count < Stop) and
        (Data[Before + Count] = Data[Pos + Count]) do
        Inc(Count);
      PutCopy(Pos - Before, Count);
      Inc(Pos, Count);
      Start := Pos;
    end;
    { what is left at the end of the piece }
    PutLiteral(Start, Stop - Start);
    First := Stop;
  end;
  Result := Copy(Out_, 0, Size);
end;

end.
