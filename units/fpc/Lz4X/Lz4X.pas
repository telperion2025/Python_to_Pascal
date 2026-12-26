unit Lz4X;

{ Lz4X - the fast compression LZ4, as in the Python package lz4: blocks
  (lz4.block) and files (lz4.frame, .lz4). Feather files use it.

    Small := Lz4X.Lz4Compress(Data);          a file .lz4
    Data := Lz4X.Lz4Decompress(Small);
    Small := Lz4X.Lz4CompressBlock(Data);     without header and size
    Data := Lz4X.Lz4DecompressBlock(Small, Length(Data));

  Own code after the public descriptions of the formats (LZ4 Block Format,
  LZ4 Frame Format, xxHash). The compressor finds repeated runs through a
  table of four-byte groups; its output is valid for every LZ4 reader, but
  not the same bytes as that of the C library. Dictionaries are not
  supported.

  Goldens: src/snappy_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  ELz4Error = class(Exception);

function Lz4CompressBlock(const Data: TByteArray): TByteArray;
{ Size: the size of the result, or more; -1 when it is not known }
function Lz4DecompressBlock(const Data: TByteArray; Size: Int64 = -1):
  TByteArray;

{ in blocks of up to 4 MB, with a checksum of the whole on request }
function Lz4Compress(const Data: TByteArray; Checksum: Boolean = False):
  TByteArray;
{ one frame after the other; checksums are compared }
function Lz4Decompress(const Data: TByteArray): TByteArray;

function XxHash32(const Data: TByteArray; Seed: LongWord = 0): LongWord;

implementation

{ the first four bytes of a frame, the size of a block when writing, and the
  size of the table for the search }
const
  cMagic = $184D2204;
  cBlock = 4 * 1024 * 1024;
  cHashBits = 14;

type
  { a growing row of bytes }
  TBuffer = record
    Data: TByteArray;
    Size: Integer;
  end;

procedure Fail(const Message: string = 'invalid input');
begin
  raise ELz4Error.Create('Decompression failed: ' + Message);
end;

{ room for Count more bytes: doubled, or exact when doubling would leave the
  range }
procedure Reserve(var Buffer: TBuffer; Count: Int64);
begin
  if Buffer.Size + Count > MaxInt then
    Fail('more than 2 GB');
  if Count > Length(Buffer.Data) - Buffer.Size then
    if Buffer.Size > MaxInt div 4 then
      SetLength(Buffer.Data, Buffer.Size + Count)
    else
      SetLength(Buffer.Data, 2 * Int64(Buffer.Size) + Count + 64);
end;

{ a number of some bytes, low byte first }
procedure Put(var Buffer: TBuffer; Value: LongWord; Bytes: Integer);
begin
  Reserve(Buffer, Bytes);
  while Bytes > 0 do
  begin
    Buffer.Data[Buffer.Size] := Value and $FF;
    Value := Value shr 8;
    Inc(Buffer.Size);
    Dec(Bytes);
  end;
end;

{ the checksum of the format. All sums and products keep only 32 bits }
{ ---- xxHash }

function Rotate(V: LongWord; Bits: Integer): LongWord;
begin
  Result := (V shl Bits) or (V shr (32 - Bits));
end;

function Times(A, B: LongWord): LongWord;
begin
  Result := LongWord((QWord(A) * B) and $FFFFFFFF);
end;

function Plus(A, B: LongWord): LongWord;
begin
  Result := LongWord((QWord(A) + B) and $FFFFFFFF);
end;

{ the hash of a part of the data }
function HashOf(const Data: TByteArray; First, Count: Integer;
  Seed: LongWord): LongWord;
const
  P1 = 2654435761;
  P2 = 2246822519;
  P3 = 3266489917;
  P4 = 668265263;
  P5 = 374761393;
var
  Lanes: array[0..3] of LongWord;
  Stop, I: Integer;

  function Word32(Pos: Integer): LongWord;
  begin
    Result := Data[Pos] or (LongWord(Data[Pos + 1]) shl 8) or
      (LongWord(Data[Pos + 2]) shl 16) or (LongWord(Data[Pos + 3]) shl 24);
  end;

begin
  { 16 bytes at a time in four lanes, which are mixed at the end }
  Stop := First + Count;
  if Count >= 16 then
  begin
    Lanes[0] := Plus(Plus(Seed, P1), P2);
    Lanes[1] := Plus(Seed, P2);
    Lanes[2] := Seed;
    Lanes[3] := Plus(Seed, LongWord($100000000 - P1));
    while First + 16 <= Stop do
    begin
      for I := 0 to 3 do
        Lanes[I] := Times(Rotate(Plus(Lanes[I],
          Times(Word32(First + 4 * I), P2)), 13), P1);
      Inc(First, 16);
    end;
    Result := Plus(Plus(Rotate(Lanes[0], 1), Rotate(Lanes[1], 7)),
      Plus(Rotate(Lanes[2], 12), Rotate(Lanes[3], 18)));
  end
  else
    { shorter data skip the lanes }
    Result := Plus(Seed, P5);
  Result := Plus(Result, LongWord(Count));
  { what is left: four bytes at a time, then one }
  while First + 4 <= Stop do
  begin
    Result := Times(Rotate(Plus(Result, Times(Word32(First), P3)), 17), P4);
    Inc(First, 4);
  end;
  while First < Stop do
  begin
    Result := Times(Rotate(Plus(Result, Times(Data[First], P5)), 11), P1);
    Inc(First);
  end;
  { the final stirring, so that each bit has an influence on all others }
  Result := Times(Result xor (Result shr 15), P2);
  Result := Times(Result xor (Result shr 13), P3);
  Result := Result xor (Result shr 16);
end;

function XxHash32(const Data: TByteArray; Seed: LongWord): LongWord;
begin
  Result := HashOf(Data, 0, Length(Data), Seed);
end;

{ a block is a chain of sequences: some literals, and then a copy of bytes
  that came before }
{ ---- blocks }

{ appends to Buffer; runs may start in what is there already, but not before
  Base. Limit: the largest size of the block, or -1 }
procedure Unpack(var Buffer: TBuffer; const Data: TByteArray;
  Pos, Stop: Integer; Base: Integer; Limit: Int64);
var
  Token: Byte;
  Count, Last: Int64;
  Offset, I: Integer;

  { a count of 15 goes on in further bytes, up to one that is not 255 }
  function More(Start: Integer): Int64;
  var
    B: Byte;
  begin
    Result := Start;
    if Start < 15 then
      Exit;
    repeat
      if Pos >= Stop then
        Fail;
      B := Data[Pos];
      Inc(Pos);
      Inc(Result, B);
    until B < 255;
  end;

begin
  Last := High(Int64);
  if Limit >= 0 then
    Last := Buffer.Size + Limit;
  while True do
  begin
    if Pos >= Stop then
      Fail;
    { four bits for the literals, four for the copy }
    Token := Data[Pos];
    Inc(Pos);
    Count := More(Token shr 4);
    if (Count > Stop - Pos) or (Buffer.Size + Count > Last) then
      Fail;
    Reserve(Buffer, Count);
    if Count > 0 then
      Move(Data[Pos], Buffer.Data[Buffer.Size], Count);
    Inc(Pos, Count);
    Inc(Buffer.Size, Count);
    { the last literals have no run after them }
    if Pos = Stop then
      Exit;
    if Stop - Pos < 2 then
      Fail;
    { how far back the copy starts, low byte first }
    Offset := Data[Pos] or (Data[Pos + 1] shl 8);
    Inc(Pos, 2);
    { a copy has at least 4 bytes, so 4 is not counted }
    Count := More(Token and 15) + 4;
    if (Offset = 0) or (Offset > Buffer.Size - Base) or
      (Buffer.Size + Count > Last) then
      Fail;
    Reserve(Buffer, Count);
    { without overlap in one piece; otherwise byte by byte, because the copy
      reads what it has just written }
    if Offset >= Count then
      Move(Buffer.Data[Buffer.Size - Offset], Buffer.Data[Buffer.Size],
        Count)
    else
      for I := Buffer.Size to Buffer.Size + Count - 1 do
        Buffer.Data[I] := Buffer.Data[I - Offset];
    Inc(Buffer.Size, Count);
  end;
end;

{ a block without a frame around it; its size must be known from elsewhere }
function Lz4DecompressBlock(const Data: TByteArray; Size: Int64): TByteArray;
var
  Buffer: TBuffer;
begin
  Buffer := Default(TBuffer);
  { one byte gives at most 255 }
  if (Size > 0) and (Size <= Int64(Length(Data)) * 255) then
    Reserve(Buffer, Size);
  Unpack(Buffer, Data, 0, Length(Data), 0, Size);
  Result := Copy(Buffer.Data, 0, Buffer.Size);
end;

{ finds copies with a table: for each hash of four bytes, where they were last
  seen }
procedure Pack(var Buffer: TBuffer; const Data: TByteArray;
  First, Stop: Integer);
var
  Seen: array of Integer;
  Pos, Start, Before, Count, Misses, Slot: Integer;
  Group: LongWord;

  { what is above 15, in bytes of 255 and a last one below }
  procedure PutMore(N: Integer);
  begin
    if N < 15 then
      Exit;
    Dec(N, 15);
    while N >= 255 do
    begin
      Put(Buffer, 255, 1);
      Dec(N, 255);
    end;
    Put(Buffer, N, 1);
  end;

  { literals, and a run of Run bytes if it is not 0 }
  procedure PutSequence(Literals, Offset, Run: Integer);
  var
    Token: Integer;
  begin
    { 15 means that the count goes on }
    Token := 15;
    if Literals < 15 then
      Token := Literals;
    Token := Token shl 4;
    { 19 is 15 and the 4 that are not counted }
    if Run >= 19 then
      Token := Token or 15
    else if Run > 0 then
      Token := Token or (Run - 4);
    Put(Buffer, Token, 1);
    { literals first, then where the copy is and the rest of its length }
    PutMore(Literals);
    Reserve(Buffer, Literals);
    if Literals > 0 then
      Move(Data[Start], Buffer.Data[Buffer.Size], Literals);
    Inc(Buffer.Size, Literals);
    if Run > 0 then
    begin
      Put(Buffer, Offset, 2);
      PutMore(Run - 4);
    end;
  end;

begin
  Seen := nil;
  SetLength(Seen, 1 shl cHashBits);
  Pos := First;
  Start := First;
  Misses := 0;
  { the last run starts 12 bytes before the end or earlier, and the last 5
    bytes are literals }
  while Pos + 12 <= Stop do
  begin
    Group := PLongWord(@Data[Pos])^;
    Slot := Times(Group, 2654435761) shr (32 - cHashBits);
    { places are stored plus 1, so that 0 means "never seen" }
    Before := Seen[Slot] - 1;
    Seen[Slot] := Pos + 1;
    { too far back, or another four bytes with the same hash }
    if (Before < First) or (Pos - Before > 65535) or
      (PLongWord(@Data[Before])^ <> Group) then
    begin
      { the more misses, the longer the steps, so that data which cannot be
        packed pass quickly }
      Inc(Misses);
      Inc(Pos, 1 + Misses shr 6);
      Continue;
    end;
    Misses := 0;
    { how far do both places go on alike }
    Count := 4;
    while (Pos + Count < Stop - 5) and
      (Data[Before + Count] = Data[Pos + Count]) do
      Inc(Count);
    PutSequence(Pos - Start, Pos - Before, Count);
    Inc(Pos, Count);
    Start := Pos;
  end;
  { the rest as literals, without a copy }
  PutSequence(Stop - Start, 0, 0);
end;

{ the reader has to know the size }
function Lz4CompressBlock(const Data: TByteArray): TByteArray;
var
  Buffer: TBuffer;
begin
  Buffer := Default(TBuffer);
  Pack(Buffer, Data, 0, Length(Data));
  Result := Copy(Buffer.Data, 0, Buffer.Size);
end;

{ a frame says all that a reader needs: sizes, checksums and where it ends }
{ ---- frames }

function Lz4Compress(const Data: TByteArray; Checksum: Boolean): TByteArray;
var
  Buffer: TBuffer;
  First, Stop, SizeAt, Packed_, I: Integer;
begin
  Buffer := Default(TBuffer);
  Reserve(Buffer, Length(Data) div 2 + 32);
  Put(Buffer, cMagic, 4);
  { version 1, blocks on their own, with the size of the whole }
  Put(Buffer, $68 or (Ord(Checksum) shl 2), 1);
  { the code 7 for the size }
  { up to 4 MB in a block }
  Put(Buffer, $70, 1);
  { the size of the whole in 8 bytes; it always fits into the first four }
  Put(Buffer, LongWord(Length(Data)), 4);
  Put(Buffer, 0, 4);
  { one byte of checksum for the head, without the four bytes of the mark }
  Put(Buffer, (HashOf(Buffer.Data, 4, 10, 0) shr 8) and $FF, 1);
  First := 0;
  while First < Length(Data) do
  begin
    Stop := Length(Data);
    if Stop - First > cBlock then
      Stop := First + cBlock;
    SizeAt := Buffer.Size;
    { the place for the size of the block, which is only known afterwards }
    Put(Buffer, 0, 4);
    Pack(Buffer, Data, First, Stop);
    Packed_ := Buffer.Size - SizeAt - 4;
    if Packed_ >= Stop - First then
    begin
      { it did not get smaller: as it is }
      Packed_ := Stop - First;
      Buffer.Size := SizeAt + 4;
      Reserve(Buffer, Packed_);
      Move(Data[First], Buffer.Data[Buffer.Size], Packed_);
      Inc(Buffer.Size, Packed_);
      { the top bit says that the block is not compressed }
      Buffer.Data[SizeAt + 3] := $80;
    end;
    for I := 0 to 2 do
      Buffer.Data[SizeAt + I] := (Packed_ shr (8 * I)) and $FF;
    First := Stop;
  end;
  { a size of 0 ends the frame }
  Put(Buffer, 0, 4);
  if Checksum then
    Put(Buffer, XxHash32(Data), 4);
  Result := Copy(Buffer.Data, 0, Buffer.Size);
end;

function Lz4Decompress(const Data: TByteArray): TByteArray;
const
  cSizes: array[4..7] of Integer = (65536, 262144, 1048576, 4194304);
var
  Buffer: TBuffer;
  Pos: Integer;

  { a number, low byte first }
  function Take(Bytes: Integer): QWord;
  var
    K: Integer;
  begin
    if Bytes > Length(Data) - Pos then
      Fail('the data ends too early');
    Result := 0;
    for K := Bytes - 1 downto 0 do
      Result := (Result shl 8) or Data[Pos + K];
    Inc(Pos, Bytes);
  end;

  procedure Frame;
  var
    Start, Base, Before, Limit: Integer;
    Flags, Limits: Byte;
    Size, Count, Whole: QWord;
  begin
    Start := Pos;
    { bits: 6 and 7 version, 5 blocks on their own, 4 checksum of blocks, 3
      size, 2 checksum of the whole, 0 dictionary }
    Flags := Take(1);
    if Flags shr 6 <> 1 then
      Fail('unknown version of the frame');
    if Flags and 1 <> 0 then
      Fail('dictionaries are not supported');
    Limits := (Take(1) shr 4) and 7;
    if Limits < 4 then
      Fail('unknown size of the blocks');
    Limit := cSizes[Limits];
    Whole := 0;
    if Flags and 8 <> 0 then
      Whole := Take(8);
    Count := Pos - Start;
    if Take(1) <> (HashOf(Data, Start, Count, 0) shr 8) and $FF then
      Fail('wrong checksum of the header');
    Base := Buffer.Size;
    while True do
    begin
      Size := Take(4);
      if Size = 0 then
        Break;
      Before := Buffer.Size;
      Count := Size and $7FFFFFFF;
      if Count > Length(Data) - Pos then
        Fail('the data ends too early');
      { the block was left as it is }
      if Size shr 31 <> 0 then
      begin
        Reserve(Buffer, Count);
        Move(Data[Pos], Buffer.Data[Buffer.Size], Count);
        Inc(Buffer.Size, Count);
      end
      { blocks on their own may not look back beyond their start, others may
        look back to the start of the frame }
      else if Flags and $20 <> 0 then
        Unpack(Buffer, Data, Pos, Pos + Count, Before, Limit)
      else
        Unpack(Buffer, Data, Pos, Pos + Count, Base, Limit);
      Start := Pos;
      Inc(Pos, Count);
      { the checksum is that of the compressed bytes }
      if Flags and $10 <> 0 then
        if Take(4) <> HashOf(Data, Start, Count, 0) then
          Fail('wrong checksum of a block');
    end;
    if (Flags and 8 <> 0) and (Whole <> QWord(Buffer.Size - Base)) then
      Fail('wrong size');
    if Flags and 4 <> 0 then
      if Take(4) <> HashOf(Buffer.Data, Base, Buffer.Size - Base, 0) then
        Fail('wrong checksum of the content');
  end;

var
  Magic: LongWord;
begin
  Buffer := Default(TBuffer);
  Pos := 0;
  { frames can follow one another, and their contents are joined }
  repeat
    Magic := Take(4);
    if Magic = cMagic then
      Frame
    else if Magic and $FFFFFFF0 = $184D2A50 then
    begin
      { a frame to be skipped }
      Magic := Take(4);
      if Magic > Length(Data) - Pos then
        Fail('the data ends too early');
      Inc(Pos, Magic);
    end
    else
      Fail('no LZ4 frame');
  until Pos = Length(Data);
  Result := Copy(Buffer.Data, 0, Buffer.Size);
end;

end.
