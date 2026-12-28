unit ZlibCore;

{ ZlibCore - the zlib compression library in Free Pascal.

  Translated from the C source of zlib 1.3 (adler32.c, crc32.c, deflate.c,
  trees.c, inflate.c, inffast.c, inftrees.c, compress.c, uncompr.c),
  Copyright (C) 1995-2023 Jean-loup Gailly and Mark Adler; see
  LICENSE-zlib.txt. This is an altered version, not the original library.

  It needs no C library and none of the units zlib, paszlib and zstream of
  Free Pascal, of which the last two accept data that refers to a place
  before its own begin and answer with whatever is in memory.

  Compressed bytes are those of the C library, and so are the return codes,
  the messages and the number of bytes used. The names are those of zlib.h
  without the underscores; TZStream has the fields of z_stream that a
  program uses. A program in need of Python's interface takes ZlibX.

  Adaptations:
  - The Init functions do not take a version and a size of the record.
    zalloc, zfree and opaque are gone: memory comes from GetMem, which
    raises EOutOfMemory, so that Z_MEM_ERROR is never returned.
  - total_in, total_out and the checksums have the same size on each
    system.
  - Bits are collected in 64 bits, and matches are compared and copied in
    pieces of 8 bytes. The results are the same.
  - Not here: the gz functions for files (see GzipX), inflateBack and
    inflateUndermine. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

const
  ZLIB_VERSION = '1.3';
  ZLIB_VERNUM = $1300;

  MAX_WBITS = 15;
  MAX_MEM_LEVEL = 9;
  DEF_MEM_LEVEL = 8;

  { values of Flush }
  Z_NO_FLUSH = 0;
  Z_PARTIAL_FLUSH = 1;
  Z_SYNC_FLUSH = 2;
  Z_FULL_FLUSH = 3;
  Z_FINISH = 4;
  Z_BLOCK = 5;
  Z_TREES = 6;

  { results }
  Z_OK = 0;
  Z_STREAM_END = 1;
  Z_NEED_DICT = 2;
  Z_ERRNO = -1;
  Z_STREAM_ERROR = -2;
  Z_DATA_ERROR = -3;
  Z_MEM_ERROR = -4;
  Z_BUF_ERROR = -5;
  Z_VERSION_ERROR = -6;

  { levels }
  Z_NO_COMPRESSION = 0;
  Z_BEST_SPEED = 1;
  Z_BEST_COMPRESSION = 9;
  Z_DEFAULT_COMPRESSION = -1;

  { strategies }
  Z_FILTERED = 1;
  Z_HUFFMAN_ONLY = 2;
  Z_RLE = 3;
  Z_FIXED = 4;
  Z_DEFAULT_STRATEGY = 0;

  { values of data_type }
  Z_BINARY = 0;
  Z_TEXT = 1;
  Z_ASCII = Z_TEXT;
  Z_UNKNOWN = 2;

  { the only method }
  Z_DEFLATED = 8;

type
  PZStream = ^TZStream;
  { z_stream. Fill it with zeros before the Init function, and do not move
    it to another address after that; DeflateCopy and InflateCopy copy it. }
  TZStream = record
    { the next byte of input, and how many there are }
    next_in: PByte;
    avail_in: Cardinal;
    total_in: QWord;
    { where the next byte of output goes, and how much room there is }
    next_out: PByte;
    avail_out: Cardinal;
    total_out: QWord;
    { the last error, or nil }
    msg: PChar;
    state: Pointer;
    data_type: Integer;
    { Adler-32 or CRC-32 of the data that is not compressed }
    adler: Cardinal;
  end;
  z_stream = TZStream;

  PGzHeader = ^TGzHeader;
  { gz_header: the head of a gzip stream }
  TGzHeader = record
    text: Integer;
    time: Cardinal;
    xflags: Integer;
    os: Integer;
    extra: PByte;
    extra_len: Cardinal;
    { room at extra, name and comment when a head is read }
    extra_max: Cardinal;
    { these two end with a byte of zero }
    name: PByte;
    name_max: Cardinal;
    comment: PByte;
    comm_max: Cardinal;
    hcrc: Integer;
    { 1 when all was read, -1 if there is no such head }
    done: Integer;
  end;

function ZlibVersion: string;
{ the text for a result }
function ZError(Err: Integer): PChar;

{ ---- checksums ---- }

{ Buf = nil gives the value to start with }
function Adler32(Adler: Cardinal; Buf: PByte; Len: SizeUInt): Cardinal;
function Crc32(Crc: Cardinal; Buf: PByte; Len: SizeUInt): Cardinal;
{ The checksum of A + B from those of A and B, and the length of B }
function Adler32Combine(Adler1, Adler2: Cardinal; Len2: Int64): Cardinal;
function Crc32Combine(Crc1, Crc2: Cardinal; Len2: Int64): Cardinal;

{ ---- compression ---- }

{ WindowBits: 9 to 15 for a zlib stream, negative for bare data, and 16 more
  for a gzip stream }
function DeflateInit(var Strm: TZStream; Level: Integer): Integer;
function DeflateInit2(var Strm: TZStream; Level, Method, WindowBits, MemLevel,
  Strategy: Integer): Integer;
function Deflate(var Strm: TZStream; Flush: Integer): Integer;
function DeflateEnd(var Strm: TZStream): Integer;
function DeflateReset(var Strm: TZStream): Integer;
function DeflateSetDictionary(var Strm: TZStream; Dictionary: PByte;
  DictLength: Cardinal): Integer;
{ Dictionary may be nil; else it has room for 32 KB }
function DeflateGetDictionary(var Strm: TZStream; Dictionary: PByte;
  out DictLength: Cardinal): Integer;
function DeflateCopy(out Dest: TZStream; var Source: TZStream): Integer;
function DeflateParams(var Strm: TZStream; Level, Strategy: Integer): Integer;
function DeflateTune(var Strm: TZStream; GoodLength, MaxLazy, NiceLength,
  MaxChain: Integer): Integer;
function DeflateBound(var Strm: TZStream; SourceLen: QWord): QWord;
function DeflatePending(var Strm: TZStream; out Pending: Cardinal;
  out Bits: Integer): Integer;
function DeflatePrime(var Strm: TZStream; Bits, Value: Integer): Integer;
{ Head must stay until it is written }
function DeflateSetHeader(var Strm: TZStream; Head: PGzHeader): Integer;

{ ---- decompression ---- }

{ WindowBits: 8 to 15 for a zlib stream, 0 to take it from the stream,
  negative for bare data, 16 more for a gzip stream, 32 more for either }
function InflateInit(var Strm: TZStream): Integer;
function InflateInit2(var Strm: TZStream; WindowBits: Integer): Integer;
function Inflate(var Strm: TZStream; Flush: Integer): Integer;
function InflateEnd(var Strm: TZStream): Integer;
function InflateReset(var Strm: TZStream): Integer;
function InflateReset2(var Strm: TZStream; WindowBits: Integer): Integer;
function InflateSetDictionary(var Strm: TZStream; Dictionary: PByte;
  DictLength: Cardinal): Integer;
{ Dictionary may be nil; else it has room for 32 KB }
function InflateGetDictionary(var Strm: TZStream; Dictionary: PByte;
  out DictLength: Cardinal): Integer;
function InflateCopy(out Dest: TZStream; var Source: TZStream): Integer;
{ Goes on after damaged data, at the next full flush }
function InflateSync(var Strm: TZStream): Integer;
function InflateSyncPoint(var Strm: TZStream): Integer;
function InflatePrime(var Strm: TZStream; Bits, Value: Integer): Integer;
function InflateMark(var Strm: TZStream): Int64;
{ Head must stay until its field done is not 0 }
function InflateGetHeader(var Strm: TZStream; Head: PGzHeader): Integer;
{ whether the checksums are compared }
function InflateValidate(var Strm: TZStream; Check: Boolean): Integer;
function InflateCodesUsed(var Strm: TZStream): QWord;

{ ---- all at once ---- }

{ DestLen is the room at Dest before, and the size of the result after }
function Compress(Dest: PByte; var DestLen: QWord; Source: PByte;
  SourceLen: QWord): Integer;
function Compress2(Dest: PByte; var DestLen: QWord; Source: PByte;
  SourceLen: QWord; Level: Integer): Integer;
{ the room that Compress needs at most }
function CompressBound(SourceLen: QWord): QWord;
function Uncompress(Dest: PByte; var DestLen: QWord; Source: PByte;
  SourceLen: QWord): Integer;
{ SourceLen becomes the number of bytes used }
function Uncompress2(Dest: PByte; var DestLen: QWord; Source: PByte;
  var SourceLen: QWord): Integer;

implementation

const
  { the system in the head of a gzip stream }
  {$IFDEF WINDOWS}
  OS_CODE = 10;
  {$ELSE}
  {$IFDEF DARWIN}
  OS_CODE = 19;
  {$ELSE}
  OS_CODE = 3;
  {$ENDIF}
  {$ENDIF}

  MIN_MATCH = 3;
  MAX_MATCH = 258;
  { the bit in the head of a zlib stream that announces a dictionary }
  PRESET_DICT = $20;
  STORED_BLOCK = 0;
  STATIC_TREES = 1;
  DYN_TREES = 2;

function ZlibVersion: string;
begin
  Result := ZLIB_VERSION;
end;

function ZError(Err: Integer): PChar;
begin
  case Err of
    Z_NEED_DICT: Result := 'need dictionary';
    Z_STREAM_END: Result := 'stream end';
    Z_ERRNO: Result := 'file error';
    Z_STREAM_ERROR: Result := 'stream error';
    Z_DATA_ERROR: Result := 'data error';
    Z_MEM_ERROR: Result := 'insufficient memory';
    Z_BUF_ERROR: Result := 'buffer error';
    Z_VERSION_ERROR: Result := 'incompatible version';
  else
    Result := '';
  end;
end;

{ ---- Adler-32 ---- }

const
  { the largest prime below 65536 }
  ADLER_BASE = 65521;
  { so many bytes can be added before the sums leave 32 bits }
  ADLER_NMAX = 5552;

function Adler32(Adler: Cardinal; Buf: PByte; Len: SizeUInt): Cardinal;
var
  Sum1, Sum2: Cardinal;
  Stop: PByte;
  N: SizeUInt;
begin
  if Buf = nil then
    Exit(1);
  Sum1 := Adler and $FFFF;
  Sum2 := Adler shr 16;
  { once without data, too, which brings Adler in range }
  repeat
    N := Len;
    if N > ADLER_NMAX then
      N := ADLER_NMAX;
    Dec(Len, N);
    { eight at a time, then the rest }
    Stop := Buf + (N and not SizeUInt(7));
    while Buf < Stop do
    begin
      Sum1 := Sum1 + Buf[0];
      Sum2 := Sum2 + Sum1;
      Sum1 := Sum1 + Buf[1];
      Sum2 := Sum2 + Sum1;
      Sum1 := Sum1 + Buf[2];
      Sum2 := Sum2 + Sum1;
      Sum1 := Sum1 + Buf[3];
      Sum2 := Sum2 + Sum1;
      Sum1 := Sum1 + Buf[4];
      Sum2 := Sum2 + Sum1;
      Sum1 := Sum1 + Buf[5];
      Sum2 := Sum2 + Sum1;
      Sum1 := Sum1 + Buf[6];
      Sum2 := Sum2 + Sum1;
      Sum1 := Sum1 + Buf[7];
      Sum2 := Sum2 + Sum1;
      Inc(Buf, 8);
    end;
    Stop := Buf + (N and 7);
    while Buf < Stop do
    begin
      Sum1 := Sum1 + Buf^;
      Sum2 := Sum2 + Sum1;
      Inc(Buf);
    end;
    Sum1 := Sum1 mod ADLER_BASE;
    Sum2 := Sum2 mod ADLER_BASE;
  until Len = 0;
  Result := Sum1 or (Sum2 shl 16);
end;

function Adler32Combine(Adler1, Adler2: Cardinal; Len2: Int64): Cardinal;
var
  Sum1, Sum2, Rest: Int64;
begin
  if Len2 < 0 then
    Exit($FFFFFFFF);
  Rest := Len2 mod ADLER_BASE;
  Sum1 := Adler1 and $FFFF;
  { the first sum counts once more for each byte of the second part }
  Sum2 := (Rest * Sum1) mod ADLER_BASE;
  Inc(Sum1, Int64(Adler2 and $FFFF) + ADLER_BASE - 1);
  Inc(Sum2, Int64(Adler1 shr 16) + Int64(Adler2 shr 16) + ADLER_BASE - Rest);
  if Sum1 >= ADLER_BASE then
    Dec(Sum1, ADLER_BASE);
  if Sum1 >= ADLER_BASE then
    Dec(Sum1, ADLER_BASE);
  if Sum2 >= 2 * ADLER_BASE then
    Dec(Sum2, 2 * ADLER_BASE);
  if Sum2 >= ADLER_BASE then
    Dec(Sum2, ADLER_BASE);
  Result := Cardinal(Sum1 or (Sum2 shl 16));
end;

{ ---- CRC-32 ---- }

const
  { the polynomial, with its bits in reverse }
  CRC_POLY = Cardinal($EDB88320);

var
  { CrcTables[K, B]: the CRC of byte B with K bytes of zero behind it. All
    tables of this unit are filled once, before the program begins. }
  CrcTables: array[0..7, 0..255] of Cardinal;
  { x^(2^N) modulo the polynomial }
  X2NTable: array[0..31] of Cardinal;

{ A * B modulo the polynomial }
function MultModP(A, B: Cardinal): Cardinal;
var
  M: Cardinal;
begin
  M := Cardinal(1) shl 31;
  Result := 0;
  while M <> 0 do
  begin
    if A and M <> 0 then
    begin
      Result := Result xor B;
      if A and (M - 1) = 0 then
        Exit;
    end;
    M := M shr 1;
    if B and 1 <> 0 then
      B := (B shr 1) xor CRC_POLY
    else
      B := B shr 1;
  end;
end;

procedure MakeCrcTables;
var
  I, J: Integer;
  C: Cardinal;
begin
  for I := 0 to 255 do
  begin
    C := I;
    for J := 0 to 7 do
      if C and 1 <> 0 then
        C := (C shr 1) xor CRC_POLY
      else
        C := C shr 1;
    CrcTables[0, I] := C;
  end;
  for J := 1 to 7 do
    for I := 0 to 255 do
    begin
      C := CrcTables[J - 1, I];
      CrcTables[J, I] := CrcTables[0, C and $FF] xor (C shr 8);
    end;
  { x^1 }
  C := Cardinal(1) shl 30;
  X2NTable[0] := C;
  for I := 1 to 31 do
  begin
    C := MultModP(C, C);
    X2NTable[I] := C;
  end;
end;

function Crc32(Crc: Cardinal; Buf: PByte; Len: SizeUInt): Cardinal;
var
  C, D: Cardinal;
begin
  if Buf = nil then
    Exit(0);
  C := not Crc;
  { eight bytes with one look each }
  while Len >= 8 do
  begin
    C := C xor LEtoN(unaligned(PCardinal(Buf)^));
    D := LEtoN(unaligned(PCardinal(Buf + 4)^));
    C := CrcTables[7, C and $FF] xor
      CrcTables[6, (C shr 8) and $FF] xor
      CrcTables[5, (C shr 16) and $FF] xor
      CrcTables[4, C shr 24] xor
      CrcTables[3, D and $FF] xor
      CrcTables[2, (D shr 8) and $FF] xor
      CrcTables[1, (D shr 16) and $FF] xor
      CrcTables[0, D shr 24];
    Inc(Buf, 8);
    Dec(Len, 8);
  end;
  while Len > 0 do
  begin
    C := CrcTables[0, (C xor Buf^) and $FF] xor (C shr 8);
    Inc(Buf);
    Dec(Len);
  end;
  Result := not C;
end;

function Crc32Combine(Crc1, Crc2: Cardinal; Len2: Int64): Cardinal;
var
  P: Cardinal;
  K: Integer;
begin
  if Len2 < 0 then
    Exit(0);
  { x^(8 * Len2); 8 is 2^3 }
  P := Cardinal(1) shl 31;
  K := 3;
  while Len2 > 0 do
  begin
    if Len2 and 1 <> 0 then
      P := MultModP(X2NTable[K and 31], P);
    Len2 := Len2 shr 1;
    Inc(K);
  end;
  Result := MultModP(P, Crc1) xor Crc2;
end;

{ ---- the codes of deflate (trees.c) ---- }

const
  LENGTH_CODES = 29;
  LITERALS = 256;
  L_CODES = LITERALS + 1 + LENGTH_CODES;
  D_CODES = 30;
  BL_CODES = 19;
  HEAP_SIZE = 2 * L_CODES + 1;
  MAX_BITS = 15;
  MAX_BL_BITS = 7;
  { the end of a block }
  END_BLOCK = 256;
  { the last length 3 to 6 times more }
  REP_3_6 = 16;
  { 3 to 10 lengths of zero }
  REPZ_3_10 = 17;
  { 11 to 138 lengths of zero }
  REPZ_11_138 = 18;
  { the place of the least frequent node in the heap }
  SMALLEST = 1;

  { extra bits for each code of a length, a distance and a code length }
  ExtraLBits: array[0..LENGTH_CODES - 1] of Integer = (0, 0, 0, 0, 0, 0, 0,
    0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0);
  ExtraDBits: array[0..D_CODES - 1] of Integer = (0, 0, 0, 0, 1, 1, 2, 2, 3,
    3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13);
  ExtraBlBits: array[0..BL_CODES - 1] of Integer = (0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 2, 3, 7);
  { The lengths of the codes for code lengths are sent in this order, so
    that the ones at the end are probably zero and can be left out }
  BlOrder: array[0..BL_CODES - 1] of Byte = (16, 17, 18, 0, 8, 7, 9, 6, 10,
    5, 11, 4, 12, 3, 13, 2, 14, 1, 15);

type
  { ct_data }
  TCtData = record
    { the frequency, and later the string of bits }
    FreqCode: Word;
    { the father in the tree, and later the length of that string }
    DadLen: Word;
  end;
  PCtData = ^TCtData;

  { static_tree_desc }
  PStaticTreeDesc = ^TStaticTreeDesc;
  TStaticTreeDesc = record
    { the static tree or nil }
    StaticTree: PCtData;
    ExtraBits: PInteger;
    { the first code with extra bits }
    ExtraBase: Integer;
    { the number of codes, and the longest }
    Elems, MaxLength: Integer;
  end;

  { tree_desc }
  TTreeDesc = record
    DynTree: PCtData;
    { the largest code that occurs }
    MaxCode: Integer;
    StatDesc: PStaticTreeDesc;
  end;

  TBitCounts = array[0..MAX_BITS] of Word;

  TDeflateStatus = (dsInit, dsGzip, dsExtra, dsName, dsComment, dsHcrc,
    dsBusy, dsFinish);

  { deflate_state }
  PDeflateState = ^TDeflateState;
  TDeflateState = record
    { the stream that this belongs to }
    Strm: PZStream;
    Status: TDeflateStatus;
    { output that still waits, and the next byte of it }
    PendingBuf: PByte;
    PendingBufSize: Integer;
    PendingOut: PByte;
    Pending: Integer;
    { 0 for bare data, 1 zlib, 2 gzip; negative after the trailer }
    Wrap: Integer;
    GzHead: PGzHeader;
    { how much of the extra field, the name or the comment is written }
    GzIndex: Cardinal;
    LastFlush: Integer;

    WSize, WBits, WMask: Integer;
    { Two windows, one behind the other. Input is read into the second
      half, which moves to the first when it is full. }
    Window: PByte;
    WindowSize: Integer;
    { the string before with the same hash, by place modulo WSize }
    Prev: PWord;
    { the last string for each hash, or 0 }
    Head: PWord;
    { the hash of the string to insert }
    InsH: Integer;
    HashSize, HashBits, HashMask, HashShift: Integer;
    { where the block begins in the window; negative if it is not there any
      more }
    BlockStart: Integer;
    MatchLength, PrevMatch: Integer;
    MatchAvailable: Boolean;
    StrStart, MatchStart: Integer;
    { the number of bytes in the window from StrStart on }
    LookAhead: Integer;
    PrevLength: Integer;
    MaxChainLength, MaxLazyMatch: Integer;
    Level, Strategy: Integer;
    GoodMatch, NiceMatch: Integer;

    DynLTree: array[0..HEAP_SIZE - 1] of TCtData;
    DynDTree: array[0..2 * D_CODES] of TCtData;
    BlTree: array[0..2 * BL_CODES] of TCtData;
    LDesc, DDesc, BlDesc: TTreeDesc;
    { the number of codes for each length }
    BlCount: TBitCounts;
    { the sons of Heap[N] are Heap[2 * N] and Heap[2 * N + 1] }
    Heap: array[0..2 * L_CODES] of Integer;
    HeapLen, HeapMax: Integer;
    { decides between trees of the same frequency }
    Depth: array[0..2 * L_CODES] of Byte;

    { Distance and literal or length, three bytes for each symbol. They are
      in the upper part of PendingBuf, which is overwritten only after they
      are read. }
    SymBuf: PByte;
    LitBufSize, SymNext, SymEnd: Integer;
    { the size of the block in bits with its own and with the static trees }
    OptLen, StaticLen: Int64;
    { for level 0: how often the window has moved, up to 2 }
    Matches: Integer;
    { bytes at the end of the window that are not in the hash table yet }
    Insert: Integer;

    { bits that do not make a byte yet, or are not written yet }
    BiBuf: QWord;
    BiValid: Integer;
    { up to here the window has data or zeros }
    HighWater: Integer;
  end;

  TBlockState = (bsNeedMore, bsBlockDone, bsFinishStarted, bsFinishDone);

var
  StaticLTree: array[0..L_CODES + 1] of TCtData;
  StaticDTree: array[0..D_CODES - 1] of TCtData;
  { distances 1 to 256, and then 257 to 32768 in steps of 128 }
  DistCode: array[0..511] of Byte;
  { for a length less 3 }
  LengthCode: array[0..MAX_MATCH - MIN_MATCH] of Byte;
  BaseLength: array[0..LENGTH_CODES - 1] of Integer;
  BaseDist: array[0..D_CODES - 1] of Integer;
  StaticLDesc, StaticDDesc, StaticBlDesc: TStaticTreeDesc;

procedure PutByte(S: PDeflateState; B: Byte); inline;
begin
  S^.PendingBuf[S^.Pending] := B;
  Inc(S^.Pending);
end;

{ the lower byte first }
procedure PutShort(S: PDeflateState; W: Word); inline;
begin
  PutByte(S, W and $FF);
  PutByte(S, W shr 8);
end;

{ the higher byte first }
procedure PutShortMSB(S: PDeflateState; W: Word); inline;
begin
  PutByte(S, W shr 8);
  PutByte(S, W and $FF);
end;

procedure PutLong(S: PDeflateState; V: Cardinal);
begin
  PutShort(S, V and $FFFF);
  PutShort(S, V shr 16);
end;

{ Length bits of Value, 1 to 16 }
procedure SendBits(S: PDeflateState; Value, Length: Integer); inline;
begin
  S^.BiBuf := S^.BiBuf or (QWord(Value) shl S^.BiValid);
  if S^.BiValid + Length >= 64 then
  begin
    unaligned(PQWord(S^.PendingBuf + S^.Pending)^) := NtoLE(S^.BiBuf);
    Inc(S^.Pending, 8);
    S^.BiBuf := QWord(Value) shr (64 - S^.BiValid);
    Inc(S^.BiValid, Length - 64);
  end
  else
    Inc(S^.BiValid, Length);
end;

procedure SendCode(S: PDeflateState; const Code: TCtData); inline;
begin
  SendBits(S, Code.FreqCode, Code.DadLen);
end;

{ _tr_flush_bits: writes the whole bytes }
procedure FlushBits(S: PDeflateState);
begin
  while S^.BiValid >= 8 do
  begin
    PutByte(S, S^.BiBuf and $FF);
    S^.BiBuf := S^.BiBuf shr 8;
    Dec(S^.BiValid, 8);
  end;
end;

{ bi_windup: goes on with a whole byte }
procedure WindUp(S: PDeflateState);
begin
  FlushBits(S);
  if S^.BiValid > 0 then
    PutByte(S, S^.BiBuf and $FF);
  S^.BiBuf := 0;
  S^.BiValid := 0;
end;

{ bi_reverse }
function Reversed(Code, Len: Integer): Integer;
begin
  Result := 0;
  while Len > 0 do
  begin
    Result := (Result shl 1) or (Code and 1);
    Code := Code shr 1;
    Dec(Len);
  end;
end;

{ gen_codes: the strings of bits for the lengths in Tree }
procedure GenCodes(Tree: PCtData; MaxCode: Integer; const Counts: TBitCounts);
var
  NextCode: array[0..MAX_BITS] of Integer;
  Code, Bits, N, Len: Integer;
begin
  Code := 0;
  NextCode[0] := 0;
  for Bits := 1 to MAX_BITS do
  begin
    Code := (Code + Counts[Bits - 1]) shl 1;
    NextCode[Bits] := Code;
  end;
  for N := 0 to MaxCode do
  begin
    Len := Tree[N].DadLen;
    if Len = 0 then
      Continue;
    Tree[N].FreqCode := Reversed(NextCode[Len], Len);
    Inc(NextCode[Len]);
  end;
end;

{ tr_static_init }
procedure MakeStaticTrees;
var
  Code, N, Len, Dist: Integer;
  Counts: TBitCounts;
begin
  Len := 0;
  for Code := 0 to LENGTH_CODES - 2 do
  begin
    BaseLength[Code] := Len;
    for N := 1 to 1 shl ExtraLBits[Code] do
    begin
      LengthCode[Len] := Code;
      Inc(Len);
    end;
  end;
  { length 258 has a code of its own, without extra bits }
  LengthCode[MAX_MATCH - MIN_MATCH] := LENGTH_CODES - 1;
  BaseLength[LENGTH_CODES - 1] := 0;
  Dist := 0;
  for Code := 0 to 15 do
  begin
    BaseDist[Code] := Dist;
    for N := 1 to 1 shl ExtraDBits[Code] do
    begin
      DistCode[Dist] := Code;
      Inc(Dist);
    end;
  end;
  { from now on in steps of 128 }
  Dist := Dist shr 7;
  for Code := 16 to D_CODES - 1 do
  begin
    BaseDist[Code] := Dist shl 7;
    for N := 1 to 1 shl (ExtraDBits[Code] - 7) do
    begin
      DistCode[256 + Dist] := Code;
      Inc(Dist);
    end;
  end;
  FillChar(Counts, SizeOf(Counts), 0);
  for N := 0 to L_CODES + 1 do
  begin
    case N of
      0..143: Len := 8;
      144..255: Len := 9;
      256..279: Len := 7;
    else
      Len := 8;
    end;
    StaticLTree[N].DadLen := Len;
    Inc(Counts[Len]);
  end;
  GenCodes(@StaticLTree[0], L_CODES + 1, Counts);
  for N := 0 to D_CODES - 1 do
  begin
    StaticDTree[N].DadLen := 5;
    StaticDTree[N].FreqCode := Reversed(N, 5);
  end;
  StaticLDesc.StaticTree := @StaticLTree[0];
  StaticLDesc.ExtraBits := @ExtraLBits[0];
  StaticLDesc.ExtraBase := LITERALS + 1;
  StaticLDesc.Elems := L_CODES;
  StaticLDesc.MaxLength := MAX_BITS;
  StaticDDesc.StaticTree := @StaticDTree[0];
  StaticDDesc.ExtraBits := @ExtraDBits[0];
  StaticDDesc.ExtraBase := 0;
  StaticDDesc.Elems := D_CODES;
  StaticDDesc.MaxLength := MAX_BITS;
  StaticBlDesc.StaticTree := nil;
  StaticBlDesc.ExtraBits := @ExtraBlBits[0];
  StaticBlDesc.ExtraBase := 0;
  StaticBlDesc.Elems := BL_CODES;
  StaticBlDesc.MaxLength := MAX_BL_BITS;
end;

{ init_block }
procedure InitBlock(S: PDeflateState);
var
  N: Integer;
begin
  for N := 0 to L_CODES - 1 do
    S^.DynLTree[N].FreqCode := 0;
  for N := 0 to D_CODES - 1 do
    S^.DynDTree[N].FreqCode := 0;
  for N := 0 to BL_CODES - 1 do
    S^.BlTree[N].FreqCode := 0;
  S^.DynLTree[END_BLOCK].FreqCode := 1;
  S^.OptLen := 0;
  S^.StaticLen := 0;
  S^.SymNext := 0;
  S^.Matches := 0;
end;

{ the trees are parts of the record }
procedure SetDynTrees(S: PDeflateState);
begin
  S^.LDesc.DynTree := @S^.DynLTree[0];
  S^.DDesc.DynTree := @S^.DynDTree[0];
  S^.BlDesc.DynTree := @S^.BlTree[0];
end;

{ _tr_init }
procedure InitTrees(S: PDeflateState);
begin
  SetDynTrees(S);
  S^.LDesc.StatDesc := @StaticLDesc;
  S^.DDesc.StatDesc := @StaticDDesc;
  S^.BlDesc.StatDesc := @StaticBlDesc;
  S^.BiBuf := 0;
  S^.BiValid := 0;
  InitBlock(S);
end;

{ whether N comes before M: by frequency, then by depth }
function Smaller(S: PDeflateState; Tree: PCtData; N, M: Integer): Boolean;
  inline;
begin
  Result := (Tree[N].FreqCode < Tree[M].FreqCode) or
    ((Tree[N].FreqCode = Tree[M].FreqCode) and (S^.Depth[N] <= S^.Depth[M]));
end;

{ pqdownheap: moves the node at K down until both sons are larger }
procedure DownHeap(S: PDeflateState; Tree: PCtData; K: Integer);
var
  V, J: Integer;
begin
  V := S^.Heap[K];
  J := K shl 1;
  while J <= S^.HeapLen do
  begin
    { the smaller son }
    if (J < S^.HeapLen) and Smaller(S, Tree, S^.Heap[J + 1], S^.Heap[J]) then
      Inc(J);
    if Smaller(S, Tree, V, S^.Heap[J]) then
      Break;
    S^.Heap[K] := S^.Heap[J];
    K := J;
    J := J shl 1;
  end;
  S^.Heap[K] := V;
end;

{ gen_bitlen: the best lengths for a tree, and the size of the block with
  them }
procedure GenBitLen(S: PDeflateState; var Desc: TTreeDesc);
var
  Tree, STree: PCtData;
  Extra: PInteger;
  Base, MaxLength, H, N, M, Bits, XBits, Overflow: Integer;
begin
  Tree := Desc.DynTree;
  STree := Desc.StatDesc^.StaticTree;
  Extra := Desc.StatDesc^.ExtraBits;
  Base := Desc.StatDesc^.ExtraBase;
  MaxLength := Desc.StatDesc^.MaxLength;
  Overflow := 0;
  FillChar(S^.BlCount, SizeOf(S^.BlCount), 0);
  { first the best lengths, of which some may be too long }
  Tree[S^.Heap[S^.HeapMax]].DadLen := 0;
  for H := S^.HeapMax + 1 to HEAP_SIZE - 1 do
  begin
    N := S^.Heap[H];
    Bits := Tree[Tree[N].DadLen].DadLen + 1;
    if Bits > MaxLength then
    begin
      Bits := MaxLength;
      Inc(Overflow);
    end;
    Tree[N].DadLen := Bits;
    { not a leaf }
    if N > Desc.MaxCode then
      Continue;
    Inc(S^.BlCount[Bits]);
    XBits := 0;
    if N >= Base then
      XBits := Extra[N - Base];
    Inc(S^.OptLen, Int64(Tree[N].FreqCode) * (Bits + XBits));
    if STree <> nil then
      Inc(S^.StaticLen, Int64(Tree[N].FreqCode) * (STree[N].DadLen + XBits));
  end;
  if Overflow = 0 then
    Exit;
  { the first length that could grow }
  repeat
    Bits := MaxLength - 1;
    while S^.BlCount[Bits] = 0 do
      Dec(Bits);
    { one leaf goes down the tree, and one that was too long becomes its
      brother }
    Dec(S^.BlCount[Bits]);
    Inc(S^.BlCount[Bits + 1], 2);
    Dec(S^.BlCount[MaxLength]);
    Dec(Overflow, 2);
  until Overflow <= 0;
  { the lengths again, the most frequent codes last }
  H := HEAP_SIZE;
  for Bits := MaxLength downto 1 do
  begin
    N := S^.BlCount[Bits];
    while N <> 0 do
    begin
      Dec(H);
      M := S^.Heap[H];
      if M > Desc.MaxCode then
        Continue;
      if Tree[M].DadLen <> Bits then
      begin
        Inc(S^.OptLen, Int64(Bits - Tree[M].DadLen) * Tree[M].FreqCode);
        Tree[M].DadLen := Bits;
      end;
      Dec(N);
    end;
  end;
end;

{ build_tree: a tree of Huffman from the frequencies }
procedure BuildTree(S: PDeflateState; var Desc: TTreeDesc);
var
  Tree, STree: PCtData;
  Elems, N, M, MaxCode, Node: Integer;
begin
  Tree := Desc.DynTree;
  STree := Desc.StatDesc^.StaticTree;
  Elems := Desc.StatDesc^.Elems;
  MaxCode := -1;
  S^.HeapLen := 0;
  S^.HeapMax := HEAP_SIZE;
  for N := 0 to Elems - 1 do
    if Tree[N].FreqCode <> 0 then
    begin
      Inc(S^.HeapLen);
      S^.Heap[S^.HeapLen] := N;
      MaxCode := N;
      S^.Depth[N] := 0;
    end
    else
      Tree[N].DadLen := 0;
  { The format wants one distance code at least, and pkzip wants two codes
    for a tree, so codes that do not occur are added }
  while S^.HeapLen < 2 do
  begin
    Node := 0;
    if MaxCode < 2 then
    begin
      Inc(MaxCode);
      Node := MaxCode;
    end;
    Inc(S^.HeapLen);
    S^.Heap[S^.HeapLen] := Node;
    Tree[Node].FreqCode := 1;
    S^.Depth[Node] := 0;
    Dec(S^.OptLen);
    if STree <> nil then
      Dec(S^.StaticLen, STree[Node].DadLen);
  end;
  Desc.MaxCode := MaxCode;
  for N := S^.HeapLen div 2 downto 1 do
    DownHeap(S, Tree, N);
  { the two least frequent nodes become the sons of a new one }
  Node := Elems;
  repeat
    N := S^.Heap[SMALLEST];
    S^.Heap[SMALLEST] := S^.Heap[S^.HeapLen];
    Dec(S^.HeapLen);
    DownHeap(S, Tree, SMALLEST);
    M := S^.Heap[SMALLEST];
    { the end of the heap keeps the nodes sorted by frequency }
    Dec(S^.HeapMax);
    S^.Heap[S^.HeapMax] := N;
    Dec(S^.HeapMax);
    S^.Heap[S^.HeapMax] := M;
    { a block has less than 65536 symbols, so the sum fits }
    Tree[Node].FreqCode := Tree[N].FreqCode + Tree[M].FreqCode;
    if S^.Depth[N] >= S^.Depth[M] then
      S^.Depth[Node] := S^.Depth[N] + 1
    else
      S^.Depth[Node] := S^.Depth[M] + 1;
    Tree[N].DadLen := Node;
    Tree[M].DadLen := Node;
    S^.Heap[SMALLEST] := Node;
    Inc(Node);
    DownHeap(S, Tree, SMALLEST);
  until S^.HeapLen < 2;
  Dec(S^.HeapMax);
  S^.Heap[S^.HeapMax] := S^.Heap[SMALLEST];
  GenBitLen(S, Desc);
  GenCodes(Tree, MaxCode, S^.BlCount);
end;

{ How often a length may repeat before it is written, and from which number
  on it is written as a repetition }
procedure RepeatCounts(CurLen, NextLen: Integer; out MaxCount,
  MinCount: Integer); inline;
begin
  MaxCount := 7;
  MinCount := 4;
  if NextLen = 0 then
  begin
    MaxCount := 138;
    MinCount := 3;
  end
  else if CurLen = NextLen then
  begin
    MaxCount := 6;
    MinCount := 3;
  end;
end;

{ scan_tree: counts the codes that the lengths of a tree need }
procedure ScanTree(S: PDeflateState; Tree: PCtData; MaxCode: Integer);
var
  N, PrevLen, CurLen, NextLen, Count, MaxCount, MinCount: Integer;
begin
  PrevLen := -1;
  NextLen := Tree[0].DadLen;
  Count := 0;
  RepeatCounts(-1, NextLen, MaxCount, MinCount);
  { a guard }
  Tree[MaxCode + 1].DadLen := $FFFF;
  for N := 0 to MaxCode do
  begin
    CurLen := NextLen;
    NextLen := Tree[N + 1].DadLen;
    Inc(Count);
    if (Count < MaxCount) and (CurLen = NextLen) then
      Continue;
    if Count < MinCount then
      Inc(S^.BlTree[CurLen].FreqCode, Count)
    else if CurLen <> 0 then
    begin
      if CurLen <> PrevLen then
        Inc(S^.BlTree[CurLen].FreqCode);
      Inc(S^.BlTree[REP_3_6].FreqCode);
    end
    else if Count <= 10 then
      Inc(S^.BlTree[REPZ_3_10].FreqCode)
    else
      Inc(S^.BlTree[REPZ_11_138].FreqCode);
    Count := 0;
    PrevLen := CurLen;
    RepeatCounts(CurLen, NextLen, MaxCount, MinCount);
  end;
end;

{ send_tree: writes the lengths of a tree }
procedure SendTree(S: PDeflateState; Tree: PCtData; MaxCode: Integer);
var
  N, PrevLen, CurLen, NextLen, Count, MaxCount, MinCount: Integer;
begin
  PrevLen := -1;
  NextLen := Tree[0].DadLen;
  Count := 0;
  RepeatCounts(-1, NextLen, MaxCount, MinCount);
  for N := 0 to MaxCode do
  begin
    CurLen := NextLen;
    NextLen := Tree[N + 1].DadLen;
    Inc(Count);
    if (Count < MaxCount) and (CurLen = NextLen) then
      Continue;
    if Count < MinCount then
      while Count > 0 do
      begin
        SendCode(S, S^.BlTree[CurLen]);
        Dec(Count);
      end
    else if CurLen <> 0 then
    begin
      if CurLen <> PrevLen then
      begin
        SendCode(S, S^.BlTree[CurLen]);
        Dec(Count);
      end;
      SendCode(S, S^.BlTree[REP_3_6]);
      SendBits(S, Count - 3, 2);
    end
    else if Count <= 10 then
    begin
      SendCode(S, S^.BlTree[REPZ_3_10]);
      SendBits(S, Count - 3, 3);
    end
    else
    begin
      SendCode(S, S^.BlTree[REPZ_11_138]);
      SendBits(S, Count - 11, 7);
    end;
    Count := 0;
    PrevLen := CurLen;
    RepeatCounts(CurLen, NextLen, MaxCount, MinCount);
  end;
end;

{ build_bl_tree: the tree for the code lengths. The result is the place in
  BlOrder of the last one to send. }
function BuildBlTree(S: PDeflateState): Integer;
begin
  ScanTree(S, @S^.DynLTree[0], S^.LDesc.MaxCode);
  ScanTree(S, @S^.DynDTree[0], S^.DDesc.MaxCode);
  BuildTree(S, S^.BlDesc);
  { four are sent at least }
  Result := BL_CODES - 1;
  while (Result >= 3) and (S^.BlTree[BlOrder[Result]].DadLen = 0) do
    Dec(Result);
  Inc(S^.OptLen, 3 * (Int64(Result) + 1) + 5 + 5 + 4);
end;

{ send_all_trees: the head of a block with its own trees }
procedure SendAllTrees(S: PDeflateState; LCodes, DCodes, BlCodes: Integer);
var
  Rank: Integer;
begin
  SendBits(S, LCodes - 257, 5);
  SendBits(S, DCodes - 1, 5);
  SendBits(S, BlCodes - 4, 4);
  for Rank := 0 to BlCodes - 1 do
    SendBits(S, S^.BlTree[BlOrder[Rank]].DadLen, 3);
  SendTree(S, @S^.DynLTree[0], LCodes - 1);
  SendTree(S, @S^.DynDTree[0], DCodes - 1);
end;

{ _tr_stored_block: a block of data as it is }
procedure StoredBlock(S: PDeflateState; Buf: PByte; StoredLen: Integer;
  Last: Boolean);
begin
  SendBits(S, (STORED_BLOCK shl 1) + Ord(Last), 3);
  WindUp(S);
  PutShort(S, StoredLen and $FFFF);
  PutShort(S, (StoredLen and $FFFF) xor $FFFF);
  if StoredLen > 0 then
    Move(Buf^, S^.PendingBuf[S^.Pending], StoredLen);
  Inc(S^.Pending, StoredLen);
end;

{ _tr_align: an empty static block, so that all before it can be read }
procedure AlignBlock(S: PDeflateState);
begin
  SendBits(S, STATIC_TREES shl 1, 3);
  SendCode(S, StaticLTree[END_BLOCK]);
  FlushBits(S);
end;

{ DistCode for a distance less 1 }
function DCode(Dist: Integer): Integer; inline;
begin
  if Dist < 256 then
    Result := DistCode[Dist]
  else
    Result := DistCode[256 + (Dist shr 7)];
end;

{ compress_block: writes the symbols with these trees }
procedure CompressBlock(S: PDeflateState; LTree, DTree: PCtData);
var
  Sym, Stop: PByte;
  Dist, Lc, Code, Extra, Bits: Integer;
  Value: QWord;
begin
  Sym := S^.SymBuf;
  Stop := Sym + S^.SymNext;
  while Sym < Stop do
  begin
    Dist := Sym[0] or (Integer(Sym[1]) shl 8);
    Lc := Sym[2];
    Inc(Sym, 3);
    if Dist = 0 then
    begin
      SendBits(S, LTree[Lc].FreqCode, LTree[Lc].DadLen);
      Continue;
    end;
    { length, its extra bits, distance and its extra bits: 48 bits at most,
      which are put together first }
    Code := LengthCode[Lc];
    Value := LTree[Code + LITERALS + 1].FreqCode;
    Bits := LTree[Code + LITERALS + 1].DadLen;
    Extra := ExtraLBits[Code];
    if Extra <> 0 then
    begin
      Value := Value or (QWord(Lc - BaseLength[Code]) shl Bits);
      Inc(Bits, Extra);
    end;
    Dec(Dist);
    Code := DCode(Dist);
    Value := Value or (QWord(DTree[Code].FreqCode) shl Bits);
    Inc(Bits, DTree[Code].DadLen);
    Extra := ExtraDBits[Code];
    if Extra <> 0 then
    begin
      Value := Value or (QWord(Dist - BaseDist[Code]) shl Bits);
      Inc(Bits, Extra);
    end;
    S^.BiBuf := S^.BiBuf or (Value shl S^.BiValid);
    if S^.BiValid + Bits >= 64 then
    begin
      unaligned(PQWord(S^.PendingBuf + S^.Pending)^) := NtoLE(S^.BiBuf);
      Inc(S^.Pending, 8);
      S^.BiBuf := Value shr (64 - S^.BiValid);
      Inc(S^.BiValid, Bits - 64);
    end
    else
      Inc(S^.BiValid, Bits);
  end;
  SendCode(S, LTree[END_BLOCK]);
end;

{ detect_data_type: a guess from the bytes that occur }
function DetectDataType(S: PDeflateState): Integer;
const
  { 0 to 6, 14 to 25 and 28 to 31 are not in a text }
  BLOCK_MASK = Cardinal($F3FFC07F);
var
  N: Integer;
begin
  for N := 0 to 31 do
    if (BLOCK_MASK and (Cardinal(1) shl N) <> 0) and
      (S^.DynLTree[N].FreqCode <> 0) then
      Exit(Z_BINARY);
  if (S^.DynLTree[9].FreqCode <> 0) or (S^.DynLTree[10].FreqCode <> 0) or
    (S^.DynLTree[13].FreqCode <> 0) then
    Exit(Z_TEXT);
  for N := 32 to LITERALS - 1 do
    if S^.DynLTree[N].FreqCode <> 0 then
      Exit(Z_TEXT);
  Result := Z_BINARY;
end;

{ _tr_flush_block: writes the block in the smallest of the three ways. Buf
  is nil if the data is not in the window any more. }
procedure TreesFlushBlock(S: PDeflateState; Buf: PByte; StoredLen: Integer;
  Last: Boolean);
var
  OptLenB, StaticLenB: Int64;
  MaxBlIndex: Integer;
begin
  MaxBlIndex := 0;
  if S^.Level > 0 then
  begin
    if S^.Strm^.data_type = Z_UNKNOWN then
      S^.Strm^.data_type := DetectDataType(S);
    BuildTree(S, S^.LDesc);
    BuildTree(S, S^.DDesc);
    MaxBlIndex := BuildBlTree(S);
    { in bytes, with the three bits of the head }
    OptLenB := (S^.OptLen + 3 + 7) shr 3;
    StaticLenB := (S^.StaticLen + 3 + 7) shr 3;
    if (StaticLenB <= OptLenB) or (S^.Strategy = Z_FIXED) then
      OptLenB := StaticLenB;
  end
  else
  begin
    OptLenB := Int64(StoredLen) + 5;
    StaticLenB := OptLenB;
  end;
  if (Int64(StoredLen) + 4 <= OptLenB) and (Buf <> nil) then
    StoredBlock(S, Buf, StoredLen, Last)
  else if StaticLenB = OptLenB then
  begin
    SendBits(S, (STATIC_TREES shl 1) + Ord(Last), 3);
    CompressBlock(S, @StaticLTree[0], @StaticDTree[0]);
  end
  else
  begin
    SendBits(S, (DYN_TREES shl 1) + Ord(Last), 3);
    SendAllTrees(S, S^.LDesc.MaxCode + 1, S^.DDesc.MaxCode + 1,
      MaxBlIndex + 1);
    CompressBlock(S, @S^.DynLTree[0], @S^.DynDTree[0]);
  end;
  InitBlock(S);
  if Last then
    WindUp(S);
end;

{ _tr_tally_lit: notes a byte. True when the block is full. }
function TallyLit(S: PDeflateState; C: Byte): Boolean; inline;
var
  Sym: PByte;
begin
  Sym := S^.SymBuf + S^.SymNext;
  Sym[0] := 0;
  Sym[1] := 0;
  Sym[2] := C;
  Inc(S^.SymNext, 3);
  Inc(S^.DynLTree[C].FreqCode);
  Result := S^.SymNext = S^.SymEnd;
end;

{ _tr_tally_dist: notes a match; Len is the length less 3 }
function TallyDist(S: PDeflateState; Dist, Len: Integer): Boolean; inline;
var
  Sym: PByte;
begin
  Sym := S^.SymBuf + S^.SymNext;
  Sym[0] := Dist and $FF;
  Sym[1] := Dist shr 8;
  Sym[2] := Len;
  Inc(S^.SymNext, 3);
  Inc(S^.DynLTree[LengthCode[Len] + LITERALS + 1].FreqCode);
  Inc(S^.DynDTree[DCode(Dist - 1)].FreqCode);
  Result := S^.SymNext = S^.SymEnd;
end;

{ ---- deflate.c ---- }

const
  { so much input is needed for the longest match and the string after it }
  MIN_LOOKAHEAD = MAX_MATCH + MIN_MATCH + 1;
  { so many bytes behind the data are set to zero, as LongestMatch may look
    at them }
  WIN_INIT = MAX_MATCH;
  { a match of length 3 that is further away than this is not worth it }
  TOO_FAR = 4096;
  { the largest stored block }
  MAX_STORED = 65535;

type
  TCompressFunc = (cfStored, cfFast, cfSlow);
  TConfig = record
    { with a match this long the search is shorter }
    GoodLength: Integer;
    { with a match this long the next place is not tried }
    MaxLazy: Integer;
    { a match this long ends the search }
    NiceLength: Integer;
    MaxChain: Integer;
    Func: TCompressFunc;
  end;

const
  { configuration_table: what the levels mean }
  Configuration: array[0..9] of TConfig = (
    (GoodLength: 0; MaxLazy: 0; NiceLength: 0; MaxChain: 0; Func: cfStored),
    (GoodLength: 4; MaxLazy: 4; NiceLength: 8; MaxChain: 4; Func: cfFast),
    (GoodLength: 4; MaxLazy: 5; NiceLength: 16; MaxChain: 8; Func: cfFast),
    (GoodLength: 4; MaxLazy: 6; NiceLength: 32; MaxChain: 32; Func: cfFast),
    (GoodLength: 4; MaxLazy: 4; NiceLength: 16; MaxChain: 16; Func: cfSlow),
    (GoodLength: 8; MaxLazy: 16; NiceLength: 32; MaxChain: 32; Func: cfSlow),
    (GoodLength: 8; MaxLazy: 16; NiceLength: 128; MaxChain: 128;
      Func: cfSlow),
    (GoodLength: 8; MaxLazy: 32; NiceLength: 128; MaxChain: 256;
      Func: cfSlow),
    (GoodLength: 32; MaxLazy: 128; NiceLength: 258; MaxChain: 1024;
      Func: cfSlow),
    (GoodLength: 32; MaxLazy: 258; NiceLength: 258; MaxChain: 4096;
      Func: cfSlow));

{ the error with its text }
function ErrReturn(var Strm: TZStream; Err: Integer): Integer;
begin
  Strm.msg := ZError(Err);
  Result := Err;
end;

{ deflateStateCheck, the other way round }
function DeflateValid(var Strm: TZStream): Boolean;
begin
  Result := (Strm.state <> nil) and
    (PDeflateState(Strm.state)^.Strm = @Strm);
end;

procedure ClearHash(S: PDeflateState);
begin
  FillChar(S^.Head^, S^.HashSize * SizeOf(Word), 0);
end;

{ the hash of the last three bytes, when C is added }
procedure UpdateHash(S: PDeflateState; C: Byte); inline;
begin
  S^.InsH := ((S^.InsH shl S^.HashShift) xor C) and S^.HashMask;
end;

{ INSERT_STRING: notes the string at Str. The result is the last place with
  the same hash. }
function InsertString(S: PDeflateState; Str: Integer): Integer; inline;
begin
  UpdateHash(S, S^.Window[Str + MIN_MATCH - 1]);
  Result := S^.Head[S^.InsH];
  S^.Prev[Str and S^.WMask] := Result;
  S^.Head[S^.InsH] := Str;
end;

procedure SlideTable(P: PWord; Count, WSize: Integer);
var
  Stop: PWord;
  M: Integer;
begin
  Stop := P + Count;
  while P < Stop do
  begin
    M := P^ - WSize;
    if M < 0 then
      M := 0;
    P^ := M;
    Inc(P);
  end;
end;

{ slide_hash: the window moves by its size }
procedure SlideHash(S: PDeflateState);
begin
  SlideTable(S^.Head, S^.HashSize, S^.WSize);
  SlideTable(S^.Prev, S^.WSize, S^.WSize);
end;

{ read_buf: takes input, and adds it to the checksum }
function ReadBuf(var Strm: TZStream; Buf: PByte; Size: Cardinal): Cardinal;
var
  Len: Cardinal;
begin
  Len := Strm.avail_in;
  if Len > Size then
    Len := Size;
  if Len = 0 then
    Exit(0);
  Dec(Strm.avail_in, Len);
  Move(Strm.next_in^, Buf^, Len);
  case PDeflateState(Strm.state)^.Wrap of
    1: Strm.adler := Adler32(Strm.adler, Buf, Len);
    2: Strm.adler := Crc32(Strm.adler, Buf, Len);
  end;
  Inc(Strm.next_in, Len);
  Inc(Strm.total_in, Len);
  Result := Len;
end;

{ fill_window: reads input until there is enough for a match }
procedure FillWindow(S: PDeflateState);
var
  More, N, Str, Curr: Integer;
begin
  repeat
    More := S^.WindowSize - S^.LookAhead - S^.StrStart;
    { the second half is nearly full, so it moves to the first }
    if S^.StrStart >= S^.WSize + (S^.WSize - MIN_LOOKAHEAD) then
    begin
      Move(S^.Window[S^.WSize], S^.Window^, S^.WSize - More);
      Dec(S^.MatchStart, S^.WSize);
      Dec(S^.StrStart, S^.WSize);
      Dec(S^.BlockStart, S^.WSize);
      if S^.Insert > S^.StrStart then
        S^.Insert := S^.StrStart;
      SlideHash(S);
      Inc(More, S^.WSize);
    end;
    if S^.Strm^.avail_in = 0 then
      Break;
    N := ReadBuf(S^.Strm^, S^.Window + S^.StrStart + S^.LookAhead, More);
    Inc(S^.LookAhead, N);
    { strings at the end of the last input that had not three bytes yet }
    if S^.LookAhead + S^.Insert >= MIN_MATCH then
    begin
      Str := S^.StrStart - S^.Insert;
      S^.InsH := S^.Window[Str];
      UpdateHash(S, S^.Window[Str + 1]);
      while S^.Insert > 0 do
      begin
        InsertString(S, Str);
        Inc(Str);
        Dec(S^.Insert);
        if S^.LookAhead + S^.Insert < MIN_MATCH then
          Break;
      end;
    end;
  until (S^.LookAhead >= MIN_LOOKAHEAD) or (S^.Strm^.avail_in = 0);
  { zeros behind the data, so that the search never sees memory that was not
    written }
  if S^.HighWater < S^.WindowSize then
  begin
    Curr := S^.StrStart + S^.LookAhead;
    if S^.HighWater < Curr then
    begin
      N := S^.WindowSize - Curr;
      if N > WIN_INIT then
        N := WIN_INIT;
      FillChar(S^.Window[Curr], N, 0);
      S^.HighWater := Curr + N;
    end
    else if S^.HighWater < Curr + WIN_INIT then
    begin
      N := Curr + WIN_INIT - S^.HighWater;
      if N > S^.WindowSize - S^.HighWater then
        N := S^.WindowSize - S^.HighWater;
      FillChar(S^.Window[S^.HighWater], N, 0);
      Inc(S^.HighWater, N);
    end;
  end;
end;

function DeflateInit(var Strm: TZStream; Level: Integer): Integer;
begin
  Result := DeflateInit2(Strm, Level, Z_DEFLATED, MAX_WBITS, DEF_MEM_LEVEL,
    Z_DEFAULT_STRATEGY);
end;

function DeflateInit2(var Strm: TZStream; Level, Method, WindowBits, MemLevel,
  Strategy: Integer): Integer;
var
  S: PDeflateState;
  Wrap: Integer;
begin
  Strm.msg := nil;
  if Level = Z_DEFAULT_COMPRESSION then
    Level := 6;
  Wrap := 1;
  if WindowBits < 0 then
  begin
    { no head and no trailer }
    Wrap := 0;
    if WindowBits < -15 then
      Exit(Z_STREAM_ERROR);
    WindowBits := -WindowBits;
  end
  else if WindowBits > 15 then
  begin
    { gzip }
    Wrap := 2;
    Dec(WindowBits, 16);
  end;
  if (MemLevel < 1) or (MemLevel > MAX_MEM_LEVEL) or (Method <> Z_DEFLATED) or
    (WindowBits < 8) or (WindowBits > 15) or (Level < 0) or (Level > 9) or
    (Strategy < 0) or (Strategy > Z_FIXED) or
    ((WindowBits = 8) and (Wrap <> 1)) then
    Exit(Z_STREAM_ERROR);
  { a window of 256 bytes does not work }
  if WindowBits = 8 then
    WindowBits := 9;
  S := AllocMem(SizeOf(TDeflateState));
  Strm.state := S;
  S^.Strm := @Strm;
  S^.Status := dsInit;
  S^.Wrap := Wrap;
  S^.WBits := WindowBits;
  S^.WSize := 1 shl WindowBits;
  S^.WMask := S^.WSize - 1;
  S^.HashBits := MemLevel + 7;
  S^.HashSize := 1 shl S^.HashBits;
  S^.HashMask := S^.HashSize - 1;
  S^.HashShift := (S^.HashBits + MIN_MATCH - 1) div MIN_MATCH;
  S^.LitBufSize := 1 shl (MemLevel + 6);
  S^.PendingBufSize := S^.LitBufSize * 4;
  try
    S^.Window := GetMem(S^.WSize * 2);
    { with zeros, although nothing reads what was not written }
    S^.Prev := AllocMem(S^.WSize * SizeOf(Word));
    S^.Head := GetMem(S^.HashSize * SizeOf(Word));
    S^.PendingBuf := GetMem(S^.PendingBufSize);
  except
    DeflateEnd(Strm);
    raise;
  end;
  S^.SymBuf := S^.PendingBuf + S^.LitBufSize;
  { one symbol less than there is room for }
  S^.SymEnd := (S^.LitBufSize - 1) * 3;
  S^.Level := Level;
  S^.Strategy := Strategy;
  Result := DeflateReset(Strm);
end;

{ the four numbers of a level }
procedure ApplyLevel(S: PDeflateState; Level: Integer);
begin
  S^.Level := Level;
  S^.MaxLazyMatch := Configuration[Level].MaxLazy;
  S^.GoodMatch := Configuration[Level].GoodLength;
  S^.NiceMatch := Configuration[Level].NiceLength;
  S^.MaxChainLength := Configuration[Level].MaxChain;
end;

{ deflateResetKeep and lm_init }
function DeflateReset(var Strm: TZStream): Integer;
var
  S: PDeflateState;
begin
  if not DeflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  Strm.total_in := 0;
  Strm.total_out := 0;
  Strm.msg := nil;
  Strm.data_type := Z_UNKNOWN;
  S^.Pending := 0;
  S^.PendingOut := S^.PendingBuf;
  S^.Wrap := Abs(S^.Wrap);
  if S^.Wrap = 2 then
  begin
    S^.Status := dsGzip;
    Strm.adler := 0;
  end
  else
  begin
    S^.Status := dsInit;
    Strm.adler := 1;
  end;
  { no call yet }
  S^.LastFlush := -2;
  InitTrees(S);
  S^.WindowSize := 2 * S^.WSize;
  ClearHash(S);
  ApplyLevel(S, S^.Level);
  S^.StrStart := 0;
  S^.BlockStart := 0;
  S^.LookAhead := 0;
  S^.Insert := 0;
  S^.MatchLength := MIN_MATCH - 1;
  S^.PrevLength := MIN_MATCH - 1;
  S^.MatchAvailable := False;
  S^.InsH := 0;
  Result := Z_OK;
end;

function DeflateEnd(var Strm: TZStream): Integer;
var
  S: PDeflateState;
begin
  if not DeflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  Result := Z_OK;
  { the stream was not finished }
  if S^.Status = dsBusy then
    Result := Z_DATA_ERROR;
  FreeMem(S^.PendingBuf);
  FreeMem(S^.Head);
  FreeMem(S^.Prev);
  FreeMem(S^.Window);
  FreeMem(S);
  Strm.state := nil;
end;

function DeflateSetDictionary(var Strm: TZStream; Dictionary: PByte;
  DictLength: Cardinal): Integer;
var
  S: PDeflateState;
  Wrap, Str, N: Integer;
  Avail: Cardinal;
  Next: PByte;
begin
  if not DeflateValid(Strm) or (Dictionary = nil) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  Wrap := S^.Wrap;
  if (Wrap = 2) or ((Wrap = 1) and (S^.Status <> dsInit)) or
    (S^.LookAhead > 0) then
    Exit(Z_STREAM_ERROR);
  { the head tells which dictionary it was }
  if Wrap = 1 then
    Strm.adler := Adler32(Strm.adler, Dictionary, DictLength);
  { no checksum in ReadBuf }
  S^.Wrap := 0;
  if DictLength >= Cardinal(S^.WSize) then
  begin
    if Wrap = 0 then
    begin
      { it takes the place of all that was there }
      ClearHash(S);
      S^.StrStart := 0;
      S^.BlockStart := 0;
      S^.Insert := 0;
    end;
    { only the end can be used }
    Inc(Dictionary, DictLength - Cardinal(S^.WSize));
    DictLength := S^.WSize;
  end;
  { it goes into the window as if it were input }
  Avail := Strm.avail_in;
  Next := Strm.next_in;
  Strm.avail_in := DictLength;
  Strm.next_in := Dictionary;
  FillWindow(S);
  while S^.LookAhead >= MIN_MATCH do
  begin
    Str := S^.StrStart;
    for N := 1 to S^.LookAhead - (MIN_MATCH - 1) do
    begin
      InsertString(S, Str);
      Inc(Str);
    end;
    S^.StrStart := Str;
    S^.LookAhead := MIN_MATCH - 1;
    FillWindow(S);
  end;
  Inc(S^.StrStart, S^.LookAhead);
  S^.BlockStart := S^.StrStart;
  S^.Insert := S^.LookAhead;
  S^.LookAhead := 0;
  S^.MatchLength := MIN_MATCH - 1;
  S^.PrevLength := MIN_MATCH - 1;
  S^.MatchAvailable := False;
  Strm.next_in := Next;
  Strm.avail_in := Avail;
  S^.Wrap := Wrap;
  Result := Z_OK;
end;

function DeflateGetDictionary(var Strm: TZStream; Dictionary: PByte;
  out DictLength: Cardinal): Integer;
var
  S: PDeflateState;
  Len: Integer;
begin
  DictLength := 0;
  if not DeflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  Len := S^.StrStart + S^.LookAhead;
  if Len > S^.WSize then
    Len := S^.WSize;
  if (Dictionary <> nil) and (Len > 0) then
    Move(S^.Window[S^.StrStart + S^.LookAhead - Len], Dictionary^, Len);
  DictLength := Len;
  Result := Z_OK;
end;

function DeflateSetHeader(var Strm: TZStream; Head: PGzHeader): Integer;
begin
  if not DeflateValid(Strm) or (PDeflateState(Strm.state)^.Wrap <> 2) then
    Exit(Z_STREAM_ERROR);
  PDeflateState(Strm.state)^.GzHead := Head;
  Result := Z_OK;
end;

function DeflatePending(var Strm: TZStream; out Pending: Cardinal;
  out Bits: Integer): Integer;
begin
  Pending := 0;
  Bits := 0;
  if not DeflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  Pending := PDeflateState(Strm.state)^.Pending;
  Bits := PDeflateState(Strm.state)^.BiValid;
  Result := Z_OK;
end;

function DeflatePrime(var Strm: TZStream; Bits, Value: Integer): Integer;
var
  S: PDeflateState;
begin
  if not DeflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  { two bytes must fit below the symbols }
  if (Bits < 0) or (Bits > 16) or (S^.SymBuf < S^.PendingOut + 2) then
    Exit(Z_BUF_ERROR);
  if Bits > 0 then
    SendBits(S, Value and ((1 shl Bits) - 1), Bits);
  FlushBits(S);
  Result := Z_OK;
end;

{ RANK: the order of the values of Flush, with Z_BLOCK behind Z_NO_FLUSH }
function FlushRank(Flush: Integer): Integer;
begin
  Result := Flush * 2;
  if Flush > 4 then
    Dec(Result, 9);
end;

function DeflateParams(var Strm: TZStream; Level, Strategy: Integer): Integer;
var
  S: PDeflateState;
begin
  if not DeflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  if Level = Z_DEFAULT_COMPRESSION then
    Level := 6;
  if (Level < 0) or (Level > 9) or (Strategy < 0) or (Strategy > Z_FIXED) then
    Exit(Z_STREAM_ERROR);
  if ((Strategy <> S^.Strategy) or
    (Configuration[S^.Level].Func <> Configuration[Level].Func)) and
    (S^.LastFlush <> -2) then
  begin
    { what came until now is compressed in the old way }
    if Deflate(Strm, Z_BLOCK) = Z_STREAM_ERROR then
      Exit(Z_STREAM_ERROR);
    if (Strm.avail_in > 0) or
      (S^.StrStart - S^.BlockStart + S^.LookAhead <> 0) then
      Exit(Z_BUF_ERROR);
  end;
  if S^.Level <> Level then
  begin
    if (S^.Level = 0) and (S^.Matches <> 0) then
    begin
      { level 0 moves the window without the hash table }
      if S^.Matches = 1 then
        SlideHash(S)
      else
        ClearHash(S);
      S^.Matches := 0;
    end;
    ApplyLevel(S, Level);
  end;
  S^.Strategy := Strategy;
  Result := Z_OK;
end;

function DeflateTune(var Strm: TZStream; GoodLength, MaxLazy, NiceLength,
  MaxChain: Integer): Integer;
var
  S: PDeflateState;
begin
  if not DeflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  S^.GoodMatch := GoodLength;
  S^.MaxLazyMatch := MaxLazy;
  S^.NiceMatch := NiceLength;
  S^.MaxChainLength := MaxChain;
  Result := Z_OK;
end;

function DeflateBound(var Strm: TZStream; SourceLen: QWord): QWord;
var
  S: PDeflateState;
  FixedLen, StoreLen, WrapLen: QWord;

  { with the zero at its end }
  function TextSize(P: PByte): QWord;
  begin
    if P = nil then
      Exit(0);
    Result := 1;
    while P^ <> 0 do
    begin
      Inc(P);
      Inc(Result);
    end;
  end;

begin
  { fixed blocks with codes of 9 bits }
  FixedLen := SourceLen + (SourceLen shr 3) + (SourceLen shr 8) +
    (SourceLen shr 9) + 4;
  { stored blocks of 127 bytes, for the smallest memory level }
  StoreLen := SourceLen + (SourceLen shr 5) + (SourceLen shr 7) +
    (SourceLen shr 11) + 7;
  if not DeflateValid(Strm) then
  begin
    if FixedLen > StoreLen then
      Exit(FixedLen + 6);
    Exit(StoreLen + 6);
  end;
  S := Strm.state;
  case S^.Wrap of
    0: WrapLen := 0;
    1:
      begin
        WrapLen := 6;
        if S^.StrStart > 0 then
          Inc(WrapLen, 4);
      end;
    2:
      begin
        WrapLen := 18;
        if S^.GzHead <> nil then
        begin
          if S^.GzHead^.extra <> nil then
            Inc(WrapLen, 2 + QWord(S^.GzHead^.extra_len));
          Inc(WrapLen, TextSize(S^.GzHead^.name));
          Inc(WrapLen, TextSize(S^.GzHead^.comment));
          if S^.GzHead^.hcrc <> 0 then
            Inc(WrapLen, 2);
        end;
      end;
  else
    WrapLen := 6;
  end;
  if (S^.WBits <> 15) or (S^.HashBits <> 8 + 7) then
  begin
    if (S^.WBits <= S^.HashBits) and (S^.Level > 0) then
      Exit(FixedLen + WrapLen);
    Exit(StoreLen + WrapLen);
  end;
  { the usual settings }
  Result := SourceLen + (SourceLen shr 12) + (SourceLen shr 14) +
    (SourceLen shr 25) + 13 - 6 + WrapLen;
end;

function DeflateCopy(out Dest: TZStream; var Source: TZStream): Integer;
var
  D, S: PDeflateState;
begin
  if not DeflateValid(Source) then
  begin
    Dest := Default(TZStream);
    Exit(Z_STREAM_ERROR);
  end;
  Dest := Source;
  S := Source.state;
  D := AllocMem(SizeOf(TDeflateState));
  D^ := S^;
  Dest.state := D;
  D^.Strm := @Dest;
  D^.Window := nil;
  D^.Prev := nil;
  D^.Head := nil;
  D^.PendingBuf := nil;
  try
    D^.Window := GetMem(D^.WindowSize);
    D^.Prev := GetMem(D^.WSize * SizeOf(Word));
    D^.Head := GetMem(D^.HashSize * SizeOf(Word));
    D^.PendingBuf := GetMem(D^.PendingBufSize);
  except
    DeflateEnd(Dest);
    raise;
  end;
  Move(S^.Window^, D^.Window^, D^.WindowSize);
  Move(S^.Prev^, D^.Prev^, D^.WSize * SizeOf(Word));
  Move(S^.Head^, D^.Head^, D^.HashSize * SizeOf(Word));
  Move(S^.PendingBuf^, D^.PendingBuf^, D^.PendingBufSize);
  D^.PendingOut := D^.PendingBuf + (S^.PendingOut - S^.PendingBuf);
  D^.SymBuf := D^.PendingBuf + D^.LitBufSize;
  SetDynTrees(D);
  Result := Z_OK;
end;

{ flush_pending: hands out as much as there is room for }
procedure FlushPending(var Strm: TZStream);
var
  S: PDeflateState;
  Len: Cardinal;
begin
  S := Strm.state;
  FlushBits(S);
  Len := S^.Pending;
  if Len > Strm.avail_out then
    Len := Strm.avail_out;
  if Len = 0 then
    Exit;
  Move(S^.PendingOut^, Strm.next_out^, Len);
  Inc(Strm.next_out, Len);
  Inc(S^.PendingOut, Len);
  Inc(Strm.total_out, Len);
  Dec(Strm.avail_out, Len);
  Dec(S^.Pending, Len);
  if S^.Pending = 0 then
    S^.PendingOut := S^.PendingBuf;
end;

{ The number of equal bytes at A and B from the third on, up to 258. The
  first two are known to be equal. }
function MatchSize(A, B: PByte): Integer; inline;
var
  Diff: QWord;
begin
  { 2 + 32 * 8 = 258 }
  Result := 2;
  repeat
    Diff := unaligned(PQWord(A + Result)^) xor unaligned(PQWord(B + Result)^);
    if Diff <> 0 then
    begin
      {$IFDEF ENDIAN_LITTLE}
      Inc(Result, BsfQWord(Diff) shr 3);
      {$ELSE}
      Inc(Result, (63 - BsrQWord(Diff)) shr 3);
      {$ENDIF}
      Exit;
    end;
    Inc(Result, 8);
  until Result >= MAX_MATCH;
end;

{ longest_match: the longest string like the one at StrStart, along the
  chain from CurMatch on. Its place goes to MatchStart. }
function LongestMatch(S: PDeflateState; CurMatch: Integer): Integer;
var
  ChainLength, BestLen, NiceMatch, Limit, WMask, Len: Integer;
  Window, Scan, Match: PByte;
  Prev: PWord;
  ScanStart, ScanEnd: Word;
begin
  ChainLength := S^.MaxChainLength;
  Window := S^.Window;
  Scan := Window + S^.StrStart;
  BestLen := S^.PrevLength;
  NiceMatch := S^.NiceMatch;
  Limit := S^.StrStart - (S^.WSize - MIN_LOOKAHEAD);
  if Limit < 0 then
    Limit := 0;
  Prev := S^.Prev;
  WMask := S^.WMask;
  ScanStart := unaligned(PWord(Scan)^);
  ScanEnd := unaligned(PWord(Scan + BestLen - 1)^);
  { a good match is there already }
  if S^.PrevLength >= S^.GoodMatch then
    ChainLength := ChainLength shr 2;
  if NiceMatch > S^.LookAhead then
    NiceMatch := S^.LookAhead;
  repeat
    Match := Window + CurMatch;
    { a longer match has the same bytes at the end of the best one; that is
      seen first, as most do not }
    if (unaligned(PWord(Match + BestLen - 1)^) = ScanEnd) and
      (unaligned(PWord(Match)^) = ScanStart) then
    begin
      Len := MatchSize(Scan, Match);
      if Len > BestLen then
      begin
        S^.MatchStart := CurMatch;
        BestLen := Len;
        if Len >= NiceMatch then
          Break;
        ScanEnd := unaligned(PWord(Scan + BestLen - 1)^);
      end;
    end;
    CurMatch := Prev[CurMatch and WMask];
    Dec(ChainLength);
  until (CurMatch <= Limit) or (ChainLength = 0);
  if BestLen <= S^.LookAhead then
    Result := BestLen
  else
    Result := S^.LookAhead;
end;

{ FLUSH_BLOCK_ONLY }
procedure FlushBlock(S: PDeflateState; Last: Boolean);
var
  Buf: PByte;
begin
  Buf := nil;
  if S^.BlockStart >= 0 then
    Buf := S^.Window + S^.BlockStart;
  TreesFlushBlock(S, Buf, S^.StrStart - S^.BlockStart, Last);
  S^.BlockStart := S^.StrStart;
  FlushPending(S^.Strm^);
end;

{ How deflate_fast, deflate_slow, deflate_rle and deflate_huff end: the last
  symbols are written }
function EndOfInput(S: PDeflateState; Flush, Insert: Integer): TBlockState;
begin
  S^.Insert := Insert;
  if Flush = Z_FINISH then
  begin
    FlushBlock(S, True);
    if S^.Strm^.avail_out = 0 then
      Exit(bsFinishStarted);
    Exit(bsFinishDone);
  end;
  if S^.SymNext > 0 then
  begin
    FlushBlock(S, False);
    if S^.Strm^.avail_out = 0 then
      Exit(bsNeedMore);
  end;
  Result := bsBlockDone;
end;

{ deflate_stored: level 0. Data goes from the input to the output directly
  where it can; the window gets a copy for a later level. }
function DeflateStored(S: PDeflateState; Flush: Integer): TBlockState;
var
  Strm: PZStream;
  { these may be larger than an Integer, as they come from avail_in }
  MinBlock, Len, Left, Have, Used: Int64;
  Last: Boolean;

  procedure NoteHighWater;
  begin
    if S^.HighWater < S^.StrStart then
      S^.HighWater := S^.StrStart;
  end;

  { the window moves; the hash table is left behind }
  procedure SlideWindow;
  begin
    Dec(S^.StrStart, S^.WSize);
    Move(S^.Window[S^.WSize], S^.Window^, S^.StrStart);
    if S^.Matches < 2 then
      Inc(S^.Matches);
    if S^.Insert > S^.StrStart then
      S^.Insert := S^.StrStart;
  end;

  procedure AddInsert(N: Int64);
  begin
    if N > S^.WSize - S^.Insert then
      N := S^.WSize - S^.Insert;
    Inc(S^.Insert, N);
  end;

begin
  Strm := S^.Strm;
  { smaller blocks are collected, if that can be }
  MinBlock := S^.PendingBufSize - 5;
  if MinBlock > S^.WSize then
    MinBlock := S^.WSize;
  Used := Strm^.avail_in;
  Last := False;
  { from the window and the input to the output, as long as that is possible }
  repeat
    Len := MAX_STORED;
    { the bytes of the head of a block }
    Have := (S^.BiValid + 42) shr 3;
    if Strm^.avail_out < Have then
      Break;
    Have := Strm^.avail_out - Have;
    Left := S^.StrStart - S^.BlockStart;
    if Len > Left + Strm^.avail_in then
      Len := Left + Strm^.avail_in;
    if Len > Have then
      Len := Have;
    if (Len < MinBlock) and (((Len = 0) and (Flush <> Z_FINISH)) or
      (Flush = Z_NO_FLUSH) or (Len <> Left + Strm^.avail_in)) then
      Break;
    Last := (Flush = Z_FINISH) and (Len = Left + Strm^.avail_in);
    { a head without data, whose length is put in afterwards }
    StoredBlock(S, nil, 0, Last);
    S^.PendingBuf[S^.Pending - 4] := Len and $FF;
    S^.PendingBuf[S^.Pending - 3] := Len shr 8;
    S^.PendingBuf[S^.Pending - 2] := (Len and $FF) xor $FF;
    S^.PendingBuf[S^.Pending - 1] := (Len shr 8) xor $FF;
    FlushPending(Strm^);
    if Left > 0 then
    begin
      if Left > Len then
        Left := Len;
      Move(S^.Window[S^.BlockStart], Strm^.next_out^, Left);
      Inc(Strm^.next_out, Left);
      Dec(Strm^.avail_out, Left);
      Inc(Strm^.total_out, Left);
      Inc(S^.BlockStart, Left);
      Dec(Len, Left);
    end;
    if Len > 0 then
    begin
      ReadBuf(Strm^, Strm^.next_out, Len);
      Inc(Strm^.next_out, Len);
      Dec(Strm^.avail_out, Len);
      Inc(Strm^.total_out, Len);
    end;
  until Last;
  { the window gets what went past it }
  Dec(Used, Strm^.avail_in);
  if Used > 0 then
  begin
    if Used >= S^.WSize then
    begin
      { all of it is new }
      S^.Matches := 2;
      Move((Strm^.next_in - S^.WSize)^, S^.Window^, S^.WSize);
      S^.StrStart := S^.WSize;
      S^.Insert := S^.StrStart;
    end
    else
    begin
      if S^.WindowSize - S^.StrStart <= Used then
        SlideWindow;
      Move((Strm^.next_in - Used)^, S^.Window[S^.StrStart], Used);
      Inc(S^.StrStart, Used);
      AddInsert(Used);
    end;
    S^.BlockStart := S^.StrStart;
  end;
  NoteHighWater;
  if Last then
    Exit(bsFinishDone);
  if (Flush <> Z_NO_FLUSH) and (Flush <> Z_FINISH) and
    (Strm^.avail_in = 0) and (S^.StrStart = S^.BlockStart) then
    Exit(bsBlockDone);
  { the rest of the input goes into the window }
  Have := S^.WindowSize - S^.StrStart;
  if (Strm^.avail_in > Have) and (S^.BlockStart >= S^.WSize) then
  begin
    Dec(S^.BlockStart, S^.WSize);
    SlideWindow;
    Inc(Have, S^.WSize);
  end;
  if Have > Strm^.avail_in then
    Have := Strm^.avail_in;
  if Have > 0 then
  begin
    ReadBuf(Strm^, S^.Window + S^.StrStart, Have);
    Inc(S^.StrStart, Have);
    AddInsert(Have);
  end;
  NoteHighWater;
  { a block through PendingBuf, if there is enough for one or it must be }
  Have := (S^.BiValid + 42) shr 3;
  Have := S^.PendingBufSize - Have;
  if Have > MAX_STORED then
    Have := MAX_STORED;
  MinBlock := Have;
  if MinBlock > S^.WSize then
    MinBlock := S^.WSize;
  Left := S^.StrStart - S^.BlockStart;
  if (Left >= MinBlock) or (((Left > 0) or (Flush = Z_FINISH)) and
    (Flush <> Z_NO_FLUSH) and (Strm^.avail_in = 0) and (Left <= Have)) then
  begin
    Len := Left;
    if Len > Have then
      Len := Have;
    Last := (Flush = Z_FINISH) and (Strm^.avail_in = 0) and (Len = Left);
    StoredBlock(S, S^.Window + S^.BlockStart, Len, Last);
    Inc(S^.BlockStart, Len);
    FlushPending(Strm^);
  end;
  if Last then
    Result := bsFinishStarted
  else
    Result := bsNeedMore;
end;

{ deflate_fast: takes each match at once }
function DeflateFast(S: PDeflateState; Flush: Integer): TBlockState;
var
  HashHead, MaxDist: Integer;
  Full: Boolean;
begin
  MaxDist := S^.WSize - MIN_LOOKAHEAD;
  while True do
  begin
    if S^.LookAhead < MIN_LOOKAHEAD then
    begin
      FillWindow(S);
      if (S^.LookAhead < MIN_LOOKAHEAD) and (Flush = Z_NO_FLUSH) then
        Exit(bsNeedMore);
      if S^.LookAhead = 0 then
        Break;
    end;
    HashHead := 0;
    if S^.LookAhead >= MIN_MATCH then
      HashHead := InsertString(S, S^.StrStart);
    { 0 is no place, so that a string there is never found }
    if (HashHead <> 0) and (S^.StrStart - HashHead <= MaxDist) then
      S^.MatchLength := LongestMatch(S, HashHead);
    if S^.MatchLength >= MIN_MATCH then
    begin
      Full := TallyDist(S, S^.StrStart - S^.MatchStart,
        S^.MatchLength - MIN_MATCH);
      Dec(S^.LookAhead, S^.MatchLength);
      { the strings in a short match can be found later, too }
      if (S^.MatchLength <= S^.MaxLazyMatch) and
        (S^.LookAhead >= MIN_MATCH) then
      begin
        Dec(S^.MatchLength);
        repeat
          Inc(S^.StrStart);
          InsertString(S, S^.StrStart);
          Dec(S^.MatchLength);
        until S^.MatchLength = 0;
        Inc(S^.StrStart);
      end
      else
      begin
        Inc(S^.StrStart, S^.MatchLength);
        S^.MatchLength := 0;
        S^.InsH := S^.Window[S^.StrStart];
        UpdateHash(S, S^.Window[S^.StrStart + 1]);
      end;
    end
    else
    begin
      Full := TallyLit(S, S^.Window[S^.StrStart]);
      Dec(S^.LookAhead);
      Inc(S^.StrStart);
    end;
    if Full then
    begin
      FlushBlock(S, False);
      if S^.Strm^.avail_out = 0 then
        Exit(bsNeedMore);
    end;
  end;
  if S^.StrStart < MIN_MATCH - 1 then
    Result := EndOfInput(S, Flush, S^.StrStart)
  else
    Result := EndOfInput(S, Flush, MIN_MATCH - 1);
end;

{ deflate_slow: takes a match only if there is no better one at the next
  place }
function DeflateSlow(S: PDeflateState; Flush: Integer): TBlockState;
var
  HashHead, MaxInsert, MaxDist: Integer;
  Full: Boolean;
begin
  MaxDist := S^.WSize - MIN_LOOKAHEAD;
  while True do
  begin
    if S^.LookAhead < MIN_LOOKAHEAD then
    begin
      FillWindow(S);
      if (S^.LookAhead < MIN_LOOKAHEAD) and (Flush = Z_NO_FLUSH) then
        Exit(bsNeedMore);
      if S^.LookAhead = 0 then
        Break;
    end;
    HashHead := 0;
    if S^.LookAhead >= MIN_MATCH then
      HashHead := InsertString(S, S^.StrStart);
    S^.PrevLength := S^.MatchLength;
    S^.PrevMatch := S^.MatchStart;
    S^.MatchLength := MIN_MATCH - 1;
    if (HashHead <> 0) and (S^.PrevLength < S^.MaxLazyMatch) and
      (S^.StrStart - HashHead <= MaxDist) then
    begin
      S^.MatchLength := LongestMatch(S, HashHead);
      if (S^.MatchLength <= 5) and ((S^.Strategy = Z_FILTERED) or
        ((S^.MatchLength = MIN_MATCH) and
        (S^.StrStart - S^.MatchStart > TOO_FAR))) then
        S^.MatchLength := MIN_MATCH - 1;
    end;
    { the match at the place before was better }
    if (S^.PrevLength >= MIN_MATCH) and (S^.MatchLength <= S^.PrevLength) then
    begin
      { no string from here on has three bytes }
      MaxInsert := S^.StrStart + S^.LookAhead - MIN_MATCH;
      Full := TallyDist(S, S^.StrStart - 1 - S^.PrevMatch,
        S^.PrevLength - MIN_MATCH);
      { the strings at StrStart - 1 and StrStart are in the table already }
      Dec(S^.LookAhead, S^.PrevLength - 1);
      Dec(S^.PrevLength, 2);
      repeat
        Inc(S^.StrStart);
        if S^.StrStart <= MaxInsert then
          InsertString(S, S^.StrStart);
        Dec(S^.PrevLength);
      until S^.PrevLength = 0;
      S^.MatchAvailable := False;
      S^.MatchLength := MIN_MATCH - 1;
      Inc(S^.StrStart);
      if Full then
      begin
        FlushBlock(S, False);
        if S^.Strm^.avail_out = 0 then
          Exit(bsNeedMore);
      end;
    end
    else if S^.MatchAvailable then
    begin
      { no match at the place before, or the one here is longer: the byte
        there stands alone }
      if TallyLit(S, S^.Window[S^.StrStart - 1]) then
        FlushBlock(S, False);
      Inc(S^.StrStart);
      Dec(S^.LookAhead);
      if S^.Strm^.avail_out = 0 then
        Exit(bsNeedMore);
    end
    else
    begin
      { nothing to compare with yet }
      S^.MatchAvailable := True;
      Inc(S^.StrStart);
      Dec(S^.LookAhead);
    end;
  end;
  if S^.MatchAvailable then
  begin
    TallyLit(S, S^.Window[S^.StrStart - 1]);
    S^.MatchAvailable := False;
  end;
  if S^.StrStart < MIN_MATCH - 1 then
    Result := EndOfInput(S, Flush, S^.StrStart)
  else
    Result := EndOfInput(S, Flush, MIN_MATCH - 1);
end;

{ deflate_rle: Z_RLE, only matches with the byte before }
function DeflateRle(S: PDeflateState; Flush: Integer): TBlockState;
var
  Scan: PByte;
  Full: Boolean;
begin
  while True do
  begin
    { enough for the longest run }
    if S^.LookAhead <= MAX_MATCH then
    begin
      FillWindow(S);
      if (S^.LookAhead <= MAX_MATCH) and (Flush = Z_NO_FLUSH) then
        Exit(bsNeedMore);
      if S^.LookAhead = 0 then
        Break;
    end;
    S^.MatchLength := 0;
    if (S^.LookAhead >= MIN_MATCH) and (S^.StrStart > 0) then
    begin
      Scan := S^.Window + S^.StrStart - 1;
      if (Scan[0] = Scan[1]) and (Scan[0] = Scan[2]) and
        (Scan[0] = Scan[3]) then
      begin
        { a run is a string like the one that begins a byte before }
        S^.MatchLength := MatchSize(Scan + 1, Scan);
        if S^.MatchLength > S^.LookAhead then
          S^.MatchLength := S^.LookAhead;
      end;
    end;
    if S^.MatchLength >= MIN_MATCH then
    begin
      Full := TallyDist(S, 1, S^.MatchLength - MIN_MATCH);
      Dec(S^.LookAhead, S^.MatchLength);
      Inc(S^.StrStart, S^.MatchLength);
      S^.MatchLength := 0;
    end
    else
    begin
      Full := TallyLit(S, S^.Window[S^.StrStart]);
      Dec(S^.LookAhead);
      Inc(S^.StrStart);
    end;
    if Full then
    begin
      FlushBlock(S, False);
      if S^.Strm^.avail_out = 0 then
        Exit(bsNeedMore);
    end;
  end;
  Result := EndOfInput(S, Flush, 0);
end;

{ deflate_huff: Z_HUFFMAN_ONLY, no matches }
function DeflateHuff(S: PDeflateState; Flush: Integer): TBlockState;
begin
  while True do
  begin
    if S^.LookAhead = 0 then
    begin
      FillWindow(S);
      if S^.LookAhead = 0 then
      begin
        if Flush = Z_NO_FLUSH then
          Exit(bsNeedMore);
        Break;
      end;
    end;
    S^.MatchLength := 0;
    Dec(S^.LookAhead);
    Inc(S^.StrStart);
    if TallyLit(S, S^.Window[S^.StrStart - 1]) then
    begin
      FlushBlock(S, False);
      if S^.Strm^.avail_out = 0 then
        Exit(bsNeedMore);
    end;
  end;
  Result := EndOfInput(S, Flush, 0);
end;

{ The head of the stream. False if there was no room for all of it. }
function WriteHead(var Strm: TZStream; S: PDeflateState): Boolean;

  function AllFlushed: Boolean;
  begin
    FlushPending(Strm);
    Result := S^.Pending = 0;
    { the next call may have the same Flush without an error }
    if not Result then
      S^.LastFlush := -1;
  end;

  { HCRC_UPDATE: adds the bytes from First on }
  procedure AddToCrc(First: Integer);
  begin
    if (S^.GzHead^.hcrc <> 0) and (S^.Pending > First) then
      Strm.adler := Crc32(Strm.adler, S^.PendingBuf + First,
        S^.Pending - First);
  end;

  { a name or a comment, with the zero at its end }
  function WriteText(Text: PByte): Boolean;
  var
    First: Integer;
    C: Byte;
  begin
    First := S^.Pending;
    repeat
      if S^.Pending = S^.PendingBufSize then
      begin
        AddToCrc(First);
        if not AllFlushed then
          Exit(False);
        First := 0;
      end;
      C := Text[S^.GzIndex];
      Inc(S^.GzIndex);
      PutByte(S, C);
    until C = 0;
    AddToCrc(First);
    S^.GzIndex := 0;
    Result := True;
  end;

  function WriteExtra: Boolean;
  var
    First: Integer;
    Left, Part: Cardinal;
  begin
    First := S^.Pending;
    Left := (S^.GzHead^.extra_len and $FFFF) - S^.GzIndex;
    while S^.Pending + Int64(Left) > S^.PendingBufSize do
    begin
      Part := S^.PendingBufSize - S^.Pending;
      Move(S^.GzHead^.extra[S^.GzIndex], S^.PendingBuf[S^.Pending], Part);
      S^.Pending := S^.PendingBufSize;
      AddToCrc(First);
      Inc(S^.GzIndex, Part);
      if not AllFlushed then
        Exit(False);
      First := 0;
      Dec(Left, Part);
    end;
    Move(S^.GzHead^.extra[S^.GzIndex], S^.PendingBuf[S^.Pending], Left);
    Inc(S^.Pending, Left);
    AddToCrc(First);
    S^.GzIndex := 0;
    Result := True;
  end;

  { the byte that tells about the level }
  function LevelByte: Byte;
  begin
    if S^.Level = 9 then
      Result := 2
    else if (S^.Strategy >= Z_HUFFMAN_ONLY) or (S^.Level < 2) then
      Result := 4
    else
      Result := 0;
  end;

var
  Header, LevelFlags, Flags: Integer;
begin
  Result := False;
  if S^.Status = dsInit then
  begin
    { zlib }
    if S^.Wrap = 0 then
    begin
      S^.Status := dsBusy;
      Exit(True);
    end;
    Header := (Z_DEFLATED + ((S^.WBits - 8) shl 4)) shl 8;
    if (S^.Strategy >= Z_HUFFMAN_ONLY) or (S^.Level < 2) then
      LevelFlags := 0
    else if S^.Level < 6 then
      LevelFlags := 1
    else if S^.Level = 6 then
      LevelFlags := 2
    else
      LevelFlags := 3;
    Header := Header or (LevelFlags shl 6);
    if S^.StrStart <> 0 then
      Header := Header or PRESET_DICT;
    Inc(Header, 31 - Header mod 31);
    PutShortMSB(S, Header);
    if S^.StrStart <> 0 then
    begin
      PutShortMSB(S, Strm.adler shr 16);
      PutShortMSB(S, Strm.adler and $FFFF);
    end;
    Strm.adler := 1;
    S^.Status := dsBusy;
    Exit(AllFlushed);
  end;
  if S^.Status = dsGzip then
  begin
    Strm.adler := 0;
    PutByte(S, 31);
    PutByte(S, 139);
    PutByte(S, 8);
    if S^.GzHead = nil then
    begin
      { no flags and no time }
      PutByte(S, 0);
      PutLong(S, 0);
      PutByte(S, LevelByte);
      PutByte(S, OS_CODE);
      S^.Status := dsBusy;
      Exit(AllFlushed);
    end;
    Flags := 0;
    if S^.GzHead^.text <> 0 then
      Inc(Flags, 1);
    if S^.GzHead^.hcrc <> 0 then
      Inc(Flags, 2);
    if S^.GzHead^.extra <> nil then
      Inc(Flags, 4);
    if S^.GzHead^.name <> nil then
      Inc(Flags, 8);
    if S^.GzHead^.comment <> nil then
      Inc(Flags, 16);
    PutByte(S, Flags);
    PutLong(S, S^.GzHead^.time);
    PutByte(S, LevelByte);
    PutByte(S, S^.GzHead^.os and $FF);
    if S^.GzHead^.extra <> nil then
      PutShort(S, S^.GzHead^.extra_len and $FFFF);
    AddToCrc(0);
    S^.GzIndex := 0;
    S^.Status := dsExtra;
  end;
  if S^.Status = dsExtra then
  begin
    if (S^.GzHead^.extra <> nil) and not WriteExtra then
      Exit;
    S^.Status := dsName;
  end;
  if S^.Status = dsName then
  begin
    if (S^.GzHead^.name <> nil) and not WriteText(S^.GzHead^.name) then
      Exit;
    S^.Status := dsComment;
  end;
  if S^.Status = dsComment then
  begin
    if (S^.GzHead^.comment <> nil) and
      not WriteText(S^.GzHead^.comment) then
      Exit;
    S^.Status := dsHcrc;
  end;
  if S^.Status = dsHcrc then
  begin
    if S^.GzHead^.hcrc <> 0 then
    begin
      if (S^.Pending + 2 > S^.PendingBufSize) and not AllFlushed then
        Exit;
      PutShort(S, Strm.adler and $FFFF);
      Strm.adler := 0;
    end;
    S^.Status := dsBusy;
    Exit(AllFlushed);
  end;
  Result := True;
end;

function Deflate(var Strm: TZStream; Flush: Integer): Integer;
var
  S: PDeflateState;
  OldFlush: Integer;
  State: TBlockState;
begin
  if not DeflateValid(Strm) or (Flush > Z_BLOCK) or (Flush < 0) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  if (Strm.next_out = nil) or
    ((Strm.avail_in <> 0) and (Strm.next_in = nil)) or
    ((S^.Status = dsFinish) and (Flush <> Z_FINISH)) then
    Exit(ErrReturn(Strm, Z_STREAM_ERROR));
  if Strm.avail_out = 0 then
    Exit(ErrReturn(Strm, Z_BUF_ERROR));
  OldFlush := S^.LastFlush;
  S^.LastFlush := Flush;
  if S^.Pending <> 0 then
  begin
    { what is left from the last call }
    FlushPending(Strm);
    if Strm.avail_out = 0 then
    begin
      { the same call again is no error then }
      S^.LastFlush := -1;
      Exit(Z_OK);
    end;
  end
  else if (Strm.avail_in = 0) and (FlushRank(Flush) <= FlushRank(OldFlush))
    and (Flush <> Z_FINISH) then
    { there is nothing to do }
    Exit(ErrReturn(Strm, Z_BUF_ERROR));
  { no more input after the end }
  if (S^.Status = dsFinish) and (Strm.avail_in <> 0) then
    Exit(ErrReturn(Strm, Z_BUF_ERROR));
  if (S^.Status < dsBusy) and not WriteHead(Strm, S) then
    Exit(Z_OK);
  if (Strm.avail_in <> 0) or (S^.LookAhead <> 0) or
    ((Flush <> Z_NO_FLUSH) and (S^.Status <> dsFinish)) then
  begin
    if S^.Level = 0 then
      State := DeflateStored(S, Flush)
    else if S^.Strategy = Z_HUFFMAN_ONLY then
      State := DeflateHuff(S, Flush)
    else if S^.Strategy = Z_RLE then
      State := DeflateRle(S, Flush)
    else if Configuration[S^.Level].Func = cfFast then
      State := DeflateFast(S, Flush)
    else
      State := DeflateSlow(S, Flush);
    if State in [bsFinishStarted, bsFinishDone] then
      S^.Status := dsFinish;
    if State in [bsNeedMore, bsFinishStarted] then
    begin
      if Strm.avail_out = 0 then
        S^.LastFlush := -1;
      Exit(Z_OK);
    end;
    if State = bsBlockDone then
    begin
      if Flush = Z_PARTIAL_FLUSH then
        AlignBlock(S)
      else if Flush <> Z_BLOCK then
      begin
        { Z_FULL_FLUSH or Z_SYNC_FLUSH }
        StoredBlock(S, nil, 0, False);
        if Flush = Z_FULL_FLUSH then
        begin
          { forget all that came before }
          ClearHash(S);
          if S^.LookAhead = 0 then
          begin
            S^.StrStart := 0;
            S^.BlockStart := 0;
            S^.Insert := 0;
          end;
        end;
      end;
      FlushPending(Strm);
      if Strm.avail_out = 0 then
      begin
        S^.LastFlush := -1;
        Exit(Z_OK);
      end;
    end;
  end;
  if Flush <> Z_FINISH then
    Exit(Z_OK);
  { the trailer, once }
  case S^.Wrap of
    1:
      begin
        PutShortMSB(S, Strm.adler shr 16);
        PutShortMSB(S, Strm.adler and $FFFF);
      end;
    2:
      begin
        PutLong(S, Strm.adler);
        PutLong(S, Strm.total_in and $FFFFFFFF);
      end;
  end;
  FlushPending(Strm);
  if S^.Wrap > 0 then
    S^.Wrap := -S^.Wrap;
  if S^.Pending = 0 then
    Result := Z_STREAM_END
  else
    Result := Z_OK;
end;

{ ---- the tables of inflate (inftrees.c) ---- }

const
  { the most entries that a table can have, found by a search in all cases }
  ENOUGH_LENS = 852;
  ENOUGH_DISTS = 592;
  ENOUGH = ENOUGH_LENS + ENOUGH_DISTS;

  { what the lowest byte of an entry means; 0 is a literal }
  { a length or a distance; the lower four bits are its extra bits }
  OP_BASE = 16;
  OP_END = 32;
  OP_INVALID = 64;
  { any other value: the bits of the index of a second table }

type
  { An entry: what it is in the lowest byte, then the bits of its code in one
    byte, then the value in two }
  PCode = ^TCode;
  TCode = Cardinal;

  TCodeType = (ctCodes, ctLens, ctDists);

  TInflateMode = (
    imHead, imFlags, imTime, imOs, imExLen, imExtra, imName, imComment,
    imHcrc, imDictId, imDict, imType, imTypeDo, imStored, imCopyFirst,
    imCopy, imTable, imLenLens, imCodeLens, imLenFirst, imLen, imLenExt,
    imDist, imDistExt, imMatch, imLit, imCheck, imLength, imDone, imBad,
    imSync);

  { inflate_state }
  PInflateState = ^TInflateState;
  TInflateState = record
    { the stream that this belongs to }
    Strm: PZStream;
    Mode: TInflateMode;
    { this is the last block }
    Last: Boolean;
    { bit 0 for zlib, bit 1 for gzip, bit 2 to compare the checksum }
    Wrap: Integer;
    HaveDict: Boolean;
    { of the head of gzip; 0 for zlib, -1 without a head }
    Flags: Integer;
    { copies, as the program could change those in the stream }
    Check: Cardinal;
    Total: QWord;
    GzHead: PGzHeader;

    WBits: Integer;
    { the size of the window, how much of it is filled, and the place for the
      next byte }
    WSize, WHave, WNext: Cardinal;
    Window: PByte;

    { bits of the input that are not used yet, the next one lowest }
    Hold: QWord;
    Bits: Integer;

    { a literal, or the number of bytes to copy }
    Length: Cardinal;
    Offset: Cardinal;
    Extra: Integer;

    LenCode, DistCode: PCode;
    LenBits, DistBits: Integer;
    NCode, NLen, NDist, Have: Integer;
    { the next free entry in Codes }
    Next: PCode;
    Lens: array[0..319] of Word;
    Work: array[0..287] of Word;
    Codes: array[0..ENOUGH - 1] of TCode;
    { for InflateMark }
    Back: Integer;
    Was: Cardinal;
  end;

var
  { fixedtables }
  FixedLens: array[0..511] of TCode;
  FixedDists: array[0..31] of TCode;

function MakeCode(Op, Bits, Value: Cardinal): TCode; inline;
begin
  Result := Op or (Bits shl 8) or (Value shl 16);
end;

{ inflate_table: the table that decodes Codes symbols with these lengths.
  Bits is the size of the index before, and the one that was taken after.
  Table moves behind the new entries. False if the lengths make no code. }
function InflateTable(Kind: TCodeType; Lens: PWord; Codes: Integer;
  var Table: PCode; var Bits: Integer; Work: PWord): Boolean;
const
  { length 3 to 258 for the symbols from 257 on, and what they are }
  LBase: array[0..30] of Word = (3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17,
    19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227,
    258, 0, 0);
  LExt: array[0..30] of Byte = (16, 16, 16, 16, 16, 16, 16, 16, 17, 17, 17,
    17, 18, 18, 18, 18, 19, 19, 19, 19, 20, 20, 20, 20, 21, 21, 21, 21, 16,
    64, 64);
  DBase: array[0..31] of Word = (1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49,
    65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097,
    6145, 8193, 12289, 16385, 24577, 0, 0);
  DExt: array[0..31] of Byte = (16, 16, 16, 16, 17, 17, 18, 18, 19, 19, 20,
    20, 21, 21, 22, 22, 23, 23, 24, 24, 25, 25, 26, 26, 27, 27, 28, 28, 29,
    29, 64, 64);
var
  Len, Sym, MinLen, MaxLen, Root, Curr, Drop, Left, Used: Integer;
  Huff, Incr, Fill, Size, Low, Mask, Value: Integer;
  Here: TCode;
  Next: PCode;
  Count, Offs: array[0..MAX_BITS] of Integer;
begin
  Result := False;
  { how many codes have each length }
  FillChar(Count, SizeOf(Count), 0);
  for Sym := 0 to Codes - 1 do
    Inc(Count[Lens[Sym]]);
  Root := Bits;
  MaxLen := MAX_BITS;
  while (MaxLen >= 1) and (Count[MaxLen] = 0) do
    Dec(MaxLen);
  if Root > MaxLen then
    Root := MaxLen;
  if MaxLen = 0 then
  begin
    { no symbols: a table that makes an error of any code }
    Here := MakeCode(OP_INVALID, 1, 0);
    Table[0] := Here;
    Table[1] := Here;
    Inc(Table, 2);
    Bits := 1;
    Exit(True);
  end;
  MinLen := 1;
  while (MinLen < MaxLen) and (Count[MinLen] = 0) do
    Inc(MinLen);
  if Root < MinLen then
    Root := MinLen;
  { too many codes, or too few, which is fine only for a single one }
  Left := 1;
  for Len := 1 to MAX_BITS do
  begin
    Left := Left * 2 - Count[Len];
    if Left < 0 then
      Exit;
  end;
  if (Left > 0) and ((Kind = ctCodes) or (MaxLen <> 1)) then
    Exit;
  { the symbols sorted by length, and by number within a length }
  Offs[0] := 0;
  Offs[1] := 0;
  for Len := 1 to MAX_BITS - 1 do
    Offs[Len + 1] := Offs[Len] + Count[Len];
  for Sym := 0 to Codes - 1 do
    if Lens[Sym] <> 0 then
    begin
      Work[Offs[Lens[Sym]]] := Sym;
      Inc(Offs[Lens[Sym]]);
    end;
  { Huff is the code with its bits in reverse }
  Huff := 0;
  Sym := 0;
  Len := MinLen;
  Next := Table;
  Curr := Root;
  Drop := 0;
  Low := -1;
  Used := 1 shl Root;
  Mask := Used - 1;
  while True do
  begin
    { the entry for this symbol }
    Value := Work[Sym];
    Here := 0;
    case Kind of
      ctCodes: Here := MakeCode(0, Len - Drop, Value);
      ctLens:
        if Value < 256 then
          Here := MakeCode(0, Len - Drop, Value)
        else if Value = 256 then
          Here := MakeCode(OP_END or OP_INVALID, Len - Drop, 0)
        else
          Here := MakeCode(LExt[Value - 257], Len - Drop, LBase[Value - 257]);
      ctDists: Here := MakeCode(DExt[Value], Len - Drop, DBase[Value]);
    end;
    { it goes to each index that ends with the code }
    Incr := 1 shl (Len - Drop);
    Size := 1 shl Curr;
    Fill := Size;
    repeat
      Dec(Fill, Incr);
      Next[(Huff shr Drop) + Fill] := Here;
    until Fill = 0;
    { the next code: one more, counted from the highest bit }
    Incr := 1 shl (Len - 1);
    while Huff and Incr <> 0 do
      Incr := Incr shr 1;
    if Incr <> 0 then
      Huff := (Huff and (Incr - 1)) + Incr
    else
      Huff := 0;
    Inc(Sym);
    Dec(Count[Len]);
    if Count[Len] = 0 then
    begin
      if Len = MaxLen then
        Break;
      Len := Lens[Work[Sym]];
    end;
    { a longer code with other first bits begins a second table }
    if (Len > Root) and (Huff and Mask <> Low) then
    begin
      if Drop = 0 then
        Drop := Root;
      Inc(Next, Size);
      { its size: until all codes with these first bits fit }
      Curr := Len - Drop;
      Left := 1 shl Curr;
      while Curr + Drop < MaxLen do
      begin
        Dec(Left, Count[Curr + Drop]);
        if Left <= 0 then
          Break;
        Inc(Curr);
        Left := Left shl 1;
      end;
      Inc(Used, 1 shl Curr);
      { cannot happen, but a write behind the table would be bad }
      if ((Kind = ctLens) and (Used > ENOUGH_LENS)) or
        ((Kind = ctDists) and (Used > ENOUGH_DISTS)) then
        Exit;
      { the first table points to it }
      Low := Huff and Mask;
      Table[Low] := MakeCode(Curr, Root, Next - Table);
    end;
  end;
  { a single code leaves one entry }
  if Huff <> 0 then
    Next[Huff] := MakeCode(OP_INVALID, Len - Drop, 0);
  Inc(Table, Used);
  Bits := Root;
  Result := True;
end;

procedure MakeFixedTables;
var
  Lens: array[0..287] of Word;
  Work: array[0..287] of Word;
  Sym, Bits: Integer;
  Next: PCode;
begin
  for Sym := 0 to 287 do
    case Sym of
      0..143: Lens[Sym] := 8;
      144..255: Lens[Sym] := 9;
      256..279: Lens[Sym] := 7;
    else
      Lens[Sym] := 8;
    end;
  Next := @FixedLens[0];
  Bits := 9;
  InflateTable(ctLens, @Lens[0], 288, Next, Bits, @Work[0]);
  for Sym := 0 to 31 do
    Lens[Sym] := 5;
  Next := @FixedDists[0];
  Bits := 5;
  InflateTable(ctDists, @Lens[0], 32, Next, Bits, @Work[0]);
end;

{ ---- inflate.c and inffast.c ---- }

const
  MSG_TOO_FAR = 'invalid distance too far back';
  MSG_DISTANCE = 'invalid distance code';
  MSG_LENGTH = 'invalid literal/length code';

{ inflateStateCheck, the other way round }
function InflateValid(var Strm: TZStream): Boolean;
begin
  Result := (Strm.state <> nil) and
    (PInflateState(Strm.state)^.Strm = @Strm);
end;

{ inflateResetKeep and inflateReset }
function InflateReset(var Strm: TZStream): Integer;
var
  S: PInflateState;
begin
  if not InflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  S^.WSize := 0;
  S^.WHave := 0;
  S^.WNext := 0;
  Strm.total_in := 0;
  Strm.total_out := 0;
  S^.Total := 0;
  Strm.msg := nil;
  if S^.Wrap <> 0 then
    Strm.adler := S^.Wrap and 1;
  S^.Mode := imHead;
  S^.Last := False;
  S^.HaveDict := False;
  S^.Flags := -1;
  S^.GzHead := nil;
  S^.Hold := 0;
  S^.Bits := 0;
  S^.Next := @S^.Codes[0];
  S^.LenCode := S^.Next;
  S^.DistCode := S^.Next;
  S^.Back := -1;
  Result := Z_OK;
end;

function InflateReset2(var Strm: TZStream; WindowBits: Integer): Integer;
var
  S: PInflateState;
  Wrap: Integer;
begin
  if not InflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  if WindowBits < 0 then
  begin
    if WindowBits < -15 then
      Exit(Z_STREAM_ERROR);
    Wrap := 0;
    WindowBits := -WindowBits;
  end
  else
  begin
    { 5 is zlib with its checksum, 6 gzip, 7 both }
    Wrap := (WindowBits shr 4) + 5;
    if WindowBits < 48 then
      WindowBits := WindowBits and 15;
  end;
  if (WindowBits <> 0) and ((WindowBits < 8) or (WindowBits > 15)) then
    Exit(Z_STREAM_ERROR);
  if (S^.Window <> nil) and (S^.WBits <> WindowBits) then
  begin
    FreeMem(S^.Window);
    S^.Window := nil;
  end;
  S^.Wrap := Wrap;
  S^.WBits := WindowBits;
  Result := InflateReset(Strm);
end;

function InflateInit(var Strm: TZStream): Integer;
begin
  Result := InflateInit2(Strm, MAX_WBITS);
end;

function InflateInit2(var Strm: TZStream; WindowBits: Integer): Integer;
var
  S: PInflateState;
begin
  Strm.msg := nil;
  S := AllocMem(SizeOf(TInflateState));
  Strm.state := S;
  S^.Strm := @Strm;
  Result := InflateReset2(Strm, WindowBits);
  if Result <> Z_OK then
  begin
    FreeMem(S);
    Strm.state := nil;
  end;
end;

function InflateEnd(var Strm: TZStream): Integer;
var
  S: PInflateState;
begin
  if not InflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  FreeMem(S^.Window);
  FreeMem(S);
  Strm.state := nil;
  Result := Z_OK;
end;

function InflatePrime(var Strm: TZStream; Bits, Value: Integer): Integer;
var
  S: PInflateState;
begin
  if not InflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  if Bits = 0 then
    Exit(Z_OK);
  S := Strm.state;
  if Bits < 0 then
  begin
    S^.Hold := 0;
    S^.Bits := 0;
    Exit(Z_OK);
  end;
  if (Bits > 16) or (S^.Bits + Bits > 32) then
    Exit(Z_STREAM_ERROR);
  Value := Value and ((1 shl Bits) - 1);
  S^.Hold := S^.Hold or (QWord(Value) shl S^.Bits);
  Inc(S^.Bits, Bits);
  Result := Z_OK;
end;

{ updatewindow: keeps the last Count bytes of output, which end before Stop,
  for the next call }
procedure UpdateWindow(S: PInflateState; Stop: PByte; Count: Cardinal);
var
  Part: Cardinal;
begin
  if S^.Window = nil then
    S^.Window := GetMem(1 shl S^.WBits);
  if S^.WSize = 0 then
  begin
    S^.WSize := 1 shl S^.WBits;
    S^.WNext := 0;
    S^.WHave := 0;
  end;
  if Count >= S^.WSize then
  begin
    Move((Stop - S^.WSize)^, S^.Window^, S^.WSize);
    S^.WNext := 0;
    S^.WHave := S^.WSize;
    Exit;
  end;
  { the window is a ring }
  Part := S^.WSize - S^.WNext;
  if Part > Count then
    Part := Count;
  if Part > 0 then
    Move((Stop - Count)^, S^.Window[S^.WNext], Part);
  Dec(Count, Part);
  if Count > 0 then
  begin
    Move((Stop - Count)^, S^.Window^, Count);
    S^.WNext := Count;
    S^.WHave := S^.WSize;
  end
  else
  begin
    Inc(S^.WNext, Part);
    if S^.WNext = S^.WSize then
      S^.WNext := 0;
    if S^.WHave < S^.WSize then
      Inc(S^.WHave, Part);
  end;
end;

{ Copies Len bytes from Dist bytes before Dest, first to last: with a Dist
  below Len the copy goes on with what it has just written. Nothing behind
  Dest + Len is touched. }
procedure CopyMatch(Dest: PByte; Dist, Len: Cardinal); inline;
var
  From, Stop: PByte;
begin
  From := Dest - Dist;
  if (Dist >= 8) and (Len >= 8) then
  begin
    Stop := Dest + Len - 8;
    while Dest < Stop do
    begin
      unaligned(PQWord(Dest)^) := unaligned(PQWord(From)^);
      Inc(Dest, 8);
      Inc(From, 8);
    end;
    { the last eight, of which some may be there already }
    unaligned(PQWord(Stop)^) := unaligned(PQWord(Stop - Dist)^);
  end
  else if Dist = 1 then
    FillChar(Dest^, Len, From^)
  else
  begin
    Stop := Dest + Len;
    while Dest < Stop do
    begin
      Dest^ := From^;
      Inc(Dest);
      Inc(From);
    end;
  end;
end;

{ inflate_fast: decodes as long as there are 8 bytes of input and room for
  the longest match, so that neither needs a check in between. Start is
  avail_out at the begin of the call of Inflate. }
procedure InflateFast(var Strm: TZStream; Start: Cardinal);
var
  S: PInflateState;
  InPtr, InLast, OutPtr, OutFirst, OutLast: PByte;
  LCode, DCodes: PCode;
  LMask, DMask, Here, Op, N, Len, Dist, Ready, WNext, WSize: Cardinal;
  Hold: QWord;
  Bits: Integer;
begin
  S := Strm.state;
  InPtr := Strm.next_in;
  InLast := InPtr + (Strm.avail_in - 8);
  OutPtr := Strm.next_out;
  OutFirst := OutPtr - (Start - Strm.avail_out);
  OutLast := OutPtr + (Strm.avail_out - MAX_MATCH);
  Hold := S^.Hold;
  Bits := S^.Bits;
  LCode := S^.LenCode;
  DCodes := S^.DistCode;
  LMask := (Cardinal(1) shl S^.LenBits) - 1;
  DMask := (Cardinal(1) shl S^.DistBits) - 1;
  repeat
    { A length and a distance have 48 bits at most. There are 56 to 63 after
      this; the bits above that are right already, and stay when they are
      put there again. }
    if Bits < 48 then
    begin
      Hold := Hold or (LEtoN(unaligned(PQWord(InPtr)^)) shl Bits);
      Inc(InPtr, (63 - Bits) shr 3);
      Bits := Bits or 56;
    end;
    Here := LCode[Hold and LMask];
    Op := Here and $FF;
    N := (Here shr 8) and $FF;
    Hold := Hold shr N;
    Dec(Bits, N);
    if Op = 0 then
    begin
      OutPtr^ := Byte(Here shr 16);
      Inc(OutPtr);
      Continue;
    end;
    if Op < OP_BASE then
    begin
      { a second table }
      Here := LCode[(Here shr 16) + (Hold and ((Cardinal(1) shl Op) - 1))];
      Op := Here and $FF;
      N := (Here shr 8) and $FF;
      Hold := Hold shr N;
      Dec(Bits, N);
      if Op = 0 then
      begin
        OutPtr^ := Byte(Here shr 16);
        Inc(OutPtr);
        Continue;
      end;
    end;
    if Op and OP_BASE = 0 then
    begin
      if Op and OP_END <> 0 then
        S^.Mode := imType
      else
      begin
        Strm.msg := MSG_LENGTH;
        S^.Mode := imBad;
      end;
      Break;
    end;
    { a length, and then a distance }
    Len := Here shr 16;
    Op := Op and 15;
    Inc(Len, Hold and ((Cardinal(1) shl Op) - 1));
    Hold := Hold shr Op;
    Dec(Bits, Op);
    Here := DCodes[Hold and DMask];
    Op := Here and $FF;
    N := (Here shr 8) and $FF;
    Hold := Hold shr N;
    Dec(Bits, N);
    if Op < OP_BASE then
    begin
      Here := DCodes[(Here shr 16) + (Hold and ((Cardinal(1) shl Op) - 1))];
      Op := Here and $FF;
      N := (Here shr 8) and $FF;
      Hold := Hold shr N;
      Dec(Bits, N);
    end;
    if Op and OP_BASE = 0 then
    begin
      Strm.msg := MSG_DISTANCE;
      S^.Mode := imBad;
      Break;
    end;
    Dist := Here shr 16;
    Op := Op and 15;
    Inc(Dist, Hold and ((Cardinal(1) shl Op) - 1));
    Hold := Hold shr Op;
    Dec(Bits, Op);
    { how much of the output of this call can be used }
    Ready := OutPtr - OutFirst;
    if Dist > Ready then
    begin
      { it begins N bytes before that, in the window }
      N := Dist - Ready;
      if N > S^.WHave then
      begin
        Strm.msg := MSG_TOO_FAR;
        S^.Mode := imBad;
        Break;
      end;
      WNext := S^.WNext;
      WSize := S^.WSize;
      if N > WNext then
      begin
        { from the end of the ring }
        Dec(N, WNext);
        Op := N;
        if Op > Len then
          Op := Len;
        Move(S^.Window[WSize - N], OutPtr^, Op);
        Inc(OutPtr, Op);
        Dec(Len, Op);
        N := WNext;
      end;
      if (Len > 0) and (N > 0) then
      begin
        Op := N;
        if Op > Len then
          Op := Len;
        Move(S^.Window[WNext - N], OutPtr^, Op);
        Inc(OutPtr, Op);
        Dec(Len, Op);
      end;
      if Len = 0 then
        Continue;
    end;
    CopyMatch(OutPtr, Dist, Len);
    Inc(OutPtr, Len);
  until (InPtr > InLast) or (OutPtr > OutLast);
  { whole bytes go back to the input }
  N := Bits shr 3;
  Dec(InPtr, N);
  Bits := Bits and 7;
  S^.Hold := Hold and ((QWord(1) shl Bits) - 1);
  S^.Bits := Bits;
  Dec(Strm.avail_in, InPtr - Strm.next_in);
  Strm.next_in := InPtr;
  Dec(Strm.avail_out, OutPtr - Strm.next_out);
  Strm.next_out := OutPtr;
end;

{ NEEDBITS: takes bytes until there are N bits, and none more. False without
  enough input. }
function NeedBits(var Strm: TZStream; S: PInflateState; N: Integer): Boolean;
begin
  while S^.Bits < N do
  begin
    if Strm.avail_in = 0 then
      Exit(False);
    Dec(Strm.avail_in);
    S^.Hold := S^.Hold or (QWord(Strm.next_in^) shl S^.Bits);
    Inc(Strm.next_in);
    Inc(S^.Bits, 8);
  end;
  Result := True;
end;

{ BITS }
function PeekBits(S: PInflateState; N: Integer): Cardinal; inline;
begin
  Result := S^.Hold and ((QWord(1) shl N) - 1);
end;

{ DROPBITS }
procedure DropBits(S: PInflateState; N: Integer); inline;
begin
  S^.Hold := S^.Hold shr N;
  Dec(S^.Bits, N);
end;

{ BITS and DROPBITS }
function TakeBits(S: PInflateState; N: Integer): Cardinal; inline;
begin
  Result := PeekBits(S, N);
  DropBits(S, N);
end;

procedure Bad(var Strm: TZStream; S: PInflateState; Msg: PChar);
begin
  Strm.msg := Msg;
  S^.Mode := imBad;
end;

{ The next entry of a table. Its bits are not dropped if False, for lack of
  input. }
function DecodeSymbol(var Strm: TZStream; S: PInflateState; Table: PCode;
  Index: Integer; out Here: TCode): Boolean;
var
  First: TCode;
  Used: Integer;
begin
  while True do
  begin
    Here := Table[PeekBits(S, Index)];
    if Integer((Here shr 8) and $FF) <= S^.Bits then
      Break;
    if not NeedBits(Strm, S, S^.Bits + 1) then
      Exit(False);
  end;
  if (Here and $FF <> 0) and (Here and $F0 = 0) then
  begin
    { a second table }
    First := Here;
    Used := (First shr 8) and $FF;
    while True do
    begin
      Here := Table[(First shr 16) +
        (PeekBits(S, Used + Integer(First and $FF)) shr Used)];
      if Used + Integer((Here shr 8) and $FF) <= S^.Bits then
        Break;
      if not NeedBits(Strm, S, S^.Bits + 1) then
        Exit(False);
    end;
    DropBits(S, Used);
    Inc(S^.Back, Used);
  end;
  Used := (Here shr 8) and $FF;
  DropBits(S, Used);
  Inc(S^.Back, Used);
  Result := True;
end;

{ The head of a gzip stream from the flags on. False without enough input. }
function StepGzipHead(var Strm: TZStream; S: PInflateState): Boolean;

  { CRC2 and CRC4: Count bytes of Hold, if the head has a checksum }
  procedure AddToCrc(Count: Integer);
  var
    Bytes: Cardinal;
  begin
    if (S^.Flags and $0200 = 0) or (S^.Wrap and 4 = 0) then
      Exit;
    Bytes := NtoLE(Cardinal(S^.Hold and $FFFFFFFF));
    S^.Check := Crc32(S^.Check, @Bytes, Count);
  end;

  procedure ClearBits;
  begin
    S^.Hold := 0;
    S^.Bits := 0;
  end;

  { Takes Count bytes of input that are part of the head }
  procedure Skip(Count: Cardinal);
  begin
    if (S^.Flags and $0200 <> 0) and (S^.Wrap and 4 <> 0) then
      S^.Check := Crc32(S^.Check, Strm.next_in, Count);
    Dec(Strm.avail_in, Count);
    Inc(Strm.next_in, Count);
  end;

  { a name or a comment; Dest has room for Room bytes, or is nil }
  function ReadText(Dest: PByte; Room: Cardinal): Boolean;
  var
    Count: Cardinal;
    C: Byte;
  begin
    if Strm.avail_in = 0 then
      Exit(False);
    Count := 0;
    repeat
      C := Strm.next_in[Count];
      Inc(Count);
      if (Dest <> nil) and (S^.Length < Room) then
      begin
        Dest[S^.Length] := C;
        Inc(S^.Length);
      end;
    until (C = 0) or (Count = Strm.avail_in);
    Skip(Count);
    Result := C = 0;
  end;

var
  Head: PGzHeader;
  Count, Done, Part: Cardinal;
begin
  Result := False;
  Head := S^.GzHead;
  case S^.Mode of
    imFlags:
      begin
        if not NeedBits(Strm, S, 16) then
          Exit;
        S^.Flags := S^.Hold;
        if S^.Flags and $FF <> Z_DEFLATED then
        begin
          Bad(Strm, S, 'unknown compression method');
          Exit(True);
        end;
        if S^.Flags and $E000 <> 0 then
        begin
          Bad(Strm, S, 'unknown header flags set');
          Exit(True);
        end;
        if Head <> nil then
          Head^.text := (S^.Hold shr 8) and 1;
        AddToCrc(2);
        ClearBits;
        S^.Mode := imTime;
      end;
    imTime:
      begin
        if not NeedBits(Strm, S, 32) then
          Exit;
        if Head <> nil then
          Head^.time := S^.Hold;
        AddToCrc(4);
        ClearBits;
        S^.Mode := imOs;
      end;
    imOs:
      begin
        if not NeedBits(Strm, S, 16) then
          Exit;
        if Head <> nil then
        begin
          Head^.xflags := S^.Hold and $FF;
          Head^.os := S^.Hold shr 8;
        end;
        AddToCrc(2);
        ClearBits;
        S^.Mode := imExLen;
      end;
    imExLen:
      begin
        if S^.Flags and $0400 <> 0 then
        begin
          if not NeedBits(Strm, S, 16) then
            Exit;
          S^.Length := S^.Hold;
          if Head <> nil then
            Head^.extra_len := S^.Length;
          AddToCrc(2);
          ClearBits;
        end
        else if Head <> nil then
          Head^.extra := nil;
        S^.Mode := imExtra;
      end;
    imExtra:
      begin
        if S^.Flags and $0400 <> 0 then
        begin
          Count := S^.Length;
          if Count > Strm.avail_in then
            Count := Strm.avail_in;
          if Count > 0 then
          begin
            if (Head <> nil) and (Head^.extra <> nil) then
            begin
              Done := Head^.extra_len - S^.Length;
              if Done < Head^.extra_max then
              begin
                Part := Head^.extra_max - Done;
                if Part > Count then
                  Part := Count;
                Move(Strm.next_in^, Head^.extra[Done], Part);
              end;
            end;
            Skip(Count);
            Dec(S^.Length, Count);
          end;
          if S^.Length > 0 then
            Exit;
        end;
        S^.Length := 0;
        S^.Mode := imName;
      end;
    imName:
      begin
        if S^.Flags and $0800 <> 0 then
        begin
          if Head = nil then
          begin
            if not ReadText(nil, 0) then
              Exit;
          end
          else if not ReadText(Head^.name, Head^.name_max) then
            Exit;
        end
        else if Head <> nil then
          Head^.name := nil;
        S^.Length := 0;
        S^.Mode := imComment;
      end;
    imComment:
      begin
        if S^.Flags and $1000 <> 0 then
        begin
          if Head = nil then
          begin
            if not ReadText(nil, 0) then
              Exit;
          end
          else if not ReadText(Head^.comment, Head^.comm_max) then
            Exit;
        end
        else if Head <> nil then
          Head^.comment := nil;
        S^.Mode := imHcrc;
      end;
  else
    { imHcrc }
    if S^.Flags and $0200 <> 0 then
    begin
      if not NeedBits(Strm, S, 16) then
        Exit;
      if (S^.Wrap and 4 <> 0) and (S^.Hold <> S^.Check and $FFFF) then
      begin
        Bad(Strm, S, 'header crc mismatch');
        Exit(True);
      end;
      ClearBits;
    end;
    if Head <> nil then
    begin
      Head^.hcrc := (S^.Flags shr 9) and 1;
      Head^.done := 1;
    end;
    S^.Check := 0;
    Strm.adler := 0;
    S^.Mode := imType;
  end;
  Result := True;
end;

{ The first two bytes: zlib or gzip. False without enough input. }
function StepHead(var Strm: TZStream; S: PInflateState): Boolean;
var
  Len: Integer;
  Magic: array[0..1] of Byte;
begin
  if S^.Wrap = 0 then
  begin
    S^.Mode := imTypeDo;
    Exit(True);
  end;
  if not NeedBits(Strm, S, 16) then
    Exit(False);
  Result := True;
  if (S^.Wrap and 2 <> 0) and (S^.Hold = $8B1F) then
  begin
    if S^.WBits = 0 then
      S^.WBits := 15;
    Magic[0] := $1F;
    Magic[1] := $8B;
    S^.Check := Crc32(0, @Magic[0], 2);
    S^.Hold := 0;
    S^.Bits := 0;
    S^.Mode := imFlags;
    Exit;
  end;
  if S^.GzHead <> nil then
    S^.GzHead^.done := -1;
  { both bytes, as a number with the first one higher, can be divided by 31 }
  if (S^.Wrap and 1 = 0) or
    (((S^.Hold and $FF) shl 8 + S^.Hold shr 8) mod 31 <> 0) then
  begin
    Bad(Strm, S, 'incorrect header check');
    Exit;
  end;
  if PeekBits(S, 4) <> Z_DEFLATED then
  begin
    Bad(Strm, S, 'unknown compression method');
    Exit;
  end;
  DropBits(S, 4);
  Len := PeekBits(S, 4) + 8;
  if S^.WBits = 0 then
    S^.WBits := Len;
  if (Len > 15) or (Len > S^.WBits) then
  begin
    Bad(Strm, S, 'invalid window size');
    Exit;
  end;
  { zlib }
  S^.Flags := 0;
  S^.Check := 1;
  Strm.adler := 1;
  if S^.Hold and $200 <> 0 then
    S^.Mode := imDictId
  else
    S^.Mode := imType;
  S^.Hold := 0;
  S^.Bits := 0;
end;

{ CODELENS and what follows: the lengths of the codes of a block, which are
  codes themselves, and the tables from them. False without enough input. }
function StepCodeLens(var Strm: TZStream; S: PInflateState): Boolean;
var
  Here: TCode;
  Value, Used, Extra, Times, All: Integer;
  Len: Word;
begin
  Result := False;
  All := S^.NLen + S^.NDist;
  while S^.Have < All do
  begin
    while True do
    begin
      Here := S^.LenCode[PeekBits(S, S^.LenBits)];
      Used := (Here shr 8) and $FF;
      if Used <= S^.Bits then
        Break;
      if not NeedBits(Strm, S, S^.Bits + 1) then
        Exit;
    end;
    Value := Here shr 16;
    if Value < 16 then
    begin
      DropBits(S, Used);
      S^.Lens[S^.Have] := Value;
      Inc(S^.Have);
      Continue;
    end;
    { a repetition }
    case Value of
      16: Extra := 2;
      17: Extra := 3;
    else
      Extra := 7;
    end;
    if not NeedBits(Strm, S, Used + Extra) then
      Exit;
    DropBits(S, Used);
    Len := 0;
    if Value = 16 then
    begin
      if S^.Have = 0 then
      begin
        Bad(Strm, S, 'invalid bit length repeat');
        Exit(True);
      end;
      Len := S^.Lens[S^.Have - 1];
    end;
    Times := 3 + TakeBits(S, Extra);
    if Value = 18 then
      Inc(Times, 8);
    if S^.Have + Times > All then
    begin
      Bad(Strm, S, 'invalid bit length repeat');
      Exit(True);
    end;
    while Times > 0 do
    begin
      S^.Lens[S^.Have] := Len;
      Inc(S^.Have);
      Dec(Times);
    end;
  end;
  Result := True;
  { a block without an end cannot be right }
  if S^.Lens[END_BLOCK] = 0 then
  begin
    Bad(Strm, S, 'invalid code -- missing end-of-block');
    Exit;
  end;
  S^.Next := @S^.Codes[0];
  S^.LenCode := S^.Next;
  S^.LenBits := 9;
  if not InflateTable(ctLens, @S^.Lens[0], S^.NLen, S^.Next, S^.LenBits,
    @S^.Work[0]) then
  begin
    Bad(Strm, S, 'invalid literal/lengths set');
    Exit;
  end;
  S^.DistCode := S^.Next;
  S^.DistBits := 6;
  if not InflateTable(ctDists, @S^.Lens[S^.NLen], S^.NDist, S^.Next,
    S^.DistBits, @S^.Work[0]) then
  begin
    Bad(Strm, S, 'invalid distances set');
    Exit;
  end;
  S^.Mode := imLenFirst;
end;

{ MATCH: as much of a match as there is room for. False without room. }
function StepMatch(var Strm: TZStream; S: PInflateState; Start: Cardinal):
  Boolean;
var
  Count, Ready: Cardinal;
begin
  if Strm.avail_out = 0 then
    Exit(False);
  Result := True;
  Count := S^.Length;
  { the output of this call so far }
  Ready := Start - Strm.avail_out;
  if S^.Offset > Ready then
  begin
    Ready := S^.Offset - Ready;
    if Ready > S^.WHave then
    begin
      Bad(Strm, S, MSG_TOO_FAR);
      Exit;
    end;
    { one piece of the ring, up to its end or up to WNext }
    if Ready > S^.WNext then
    begin
      Dec(Ready, S^.WNext);
      if Count > Ready then
        Count := Ready;
      if Count > Strm.avail_out then
        Count := Strm.avail_out;
      Move(S^.Window[S^.WSize - Ready], Strm.next_out^, Count);
    end
    else
    begin
      if Count > Ready then
        Count := Ready;
      if Count > Strm.avail_out then
        Count := Strm.avail_out;
      Move(S^.Window[S^.WNext - Ready], Strm.next_out^, Count);
    end;
  end
  else
  begin
    if Count > Strm.avail_out then
      Count := Strm.avail_out;
    CopyMatch(Strm.next_out, S^.Offset, Count);
  end;
  Inc(Strm.next_out, Count);
  Dec(Strm.avail_out, Count);
  Dec(S^.Length, Count);
  if S^.Length = 0 then
    S^.Mode := imLen;
end;

{ UPDATE_CHECK for the last Count bytes of output }
procedure AddOutput(var Strm: TZStream; S: PInflateState; Count: Cardinal);
begin
  Inc(Strm.total_out, Count);
  Inc(S^.Total, Count);
  if (S^.Wrap and 4 = 0) or (Count = 0) then
    Exit;
  if S^.Flags <> 0 then
    S^.Check := Crc32(S^.Check, Strm.next_out - Count, Count)
  else
    S^.Check := Adler32(S^.Check, Strm.next_out - Count, Count);
  Strm.adler := S^.Check;
end;

function Inflate(var Strm: TZStream; Flush: Integer): Integer;
var
  S: PInflateState;
  { avail_in at the begin, and avail_out at the begin or at the trailer }
  InStart, OutStart, Count: Cardinal;
  Here: TCode;
  Run: Boolean;
begin
  if not InflateValid(Strm) or (Strm.next_out = nil) or
    ((Strm.next_in = nil) and (Strm.avail_in <> 0)) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  if S^.Mode = imSync then
    Exit(Z_STREAM_ERROR);
  { the call before stopped here, and this one goes on }
  if S^.Mode = imType then
    S^.Mode := imTypeDo;
  InStart := Strm.avail_in;
  OutStart := Strm.avail_out;
  Result := Z_OK;
  { each step sets the mode for the next one, or Run to False if it lacks
    input or room }
  Run := True;
  repeat
    case S^.Mode of
      imHead:
        Run := StepHead(Strm, S);
      imFlags..imHcrc:
        Run := StepGzipHead(Strm, S);
      imDictId:
        if NeedBits(Strm, S, 32) then
        begin
          S^.Check := SwapEndian(Cardinal(S^.Hold));
          Strm.adler := S^.Check;
          S^.Hold := 0;
          S^.Bits := 0;
          S^.Mode := imDict;
        end
        else
          Run := False;
      imDict:
        begin
          { as in C, without the end of this function: nothing was counted }
          if not S^.HaveDict then
            Exit(Z_NEED_DICT);
          S^.Check := 1;
          Strm.adler := 1;
          S^.Mode := imType;
        end;
      imType, imTypeDo:
        { between two blocks }
        if (S^.Mode = imType) and
          ((Flush = Z_BLOCK) or (Flush = Z_TREES)) then
          Run := False
        else if S^.Last then
        begin
          { the trailer begins with a whole byte }
          DropBits(S, S^.Bits and 7);
          S^.Mode := imCheck;
        end
        else if NeedBits(Strm, S, 3) then
        begin
          S^.Last := TakeBits(S, 1) = 1;
          case TakeBits(S, 2) of
            0: S^.Mode := imStored;
            1:
              begin
                S^.LenCode := @FixedLens[0];
                S^.LenBits := 9;
                S^.DistCode := @FixedDists[0];
                S^.DistBits := 5;
                S^.Mode := imLenFirst;
                if Flush = Z_TREES then
                  Run := False;
              end;
            2: S^.Mode := imTable;
          else
            Bad(Strm, S, 'invalid block type');
          end;
        end
        else
          Run := False;
      imStored:
        begin
          DropBits(S, S^.Bits and 7);
          if not NeedBits(Strm, S, 32) then
            Run := False
          else if S^.Hold and $FFFF <> (S^.Hold shr 16) xor $FFFF then
            Bad(Strm, S, 'invalid stored block lengths')
          else
          begin
            S^.Length := S^.Hold and $FFFF;
            S^.Hold := 0;
            S^.Bits := 0;
            S^.Mode := imCopyFirst;
            if Flush = Z_TREES then
              Run := False;
          end;
        end;
      imCopyFirst:
        S^.Mode := imCopy;
      imCopy:
        if S^.Length = 0 then
          S^.Mode := imType
        else
        begin
          Count := S^.Length;
          if Count > Strm.avail_in then
            Count := Strm.avail_in;
          if Count > Strm.avail_out then
            Count := Strm.avail_out;
          if Count = 0 then
            Run := False
          else
          begin
            Move(Strm.next_in^, Strm.next_out^, Count);
            Dec(Strm.avail_in, Count);
            Inc(Strm.next_in, Count);
            Dec(Strm.avail_out, Count);
            Inc(Strm.next_out, Count);
            Dec(S^.Length, Count);
          end;
        end;
      imTable:
        if NeedBits(Strm, S, 14) then
        begin
          S^.NLen := TakeBits(S, 5) + 257;
          S^.NDist := TakeBits(S, 5) + 1;
          S^.NCode := TakeBits(S, 4) + 4;
          S^.Have := 0;
          S^.Mode := imLenLens;
          if (S^.NLen > L_CODES) or (S^.NDist > D_CODES) then
            Bad(Strm, S, 'too many length or distance symbols');
        end
        else
          Run := False;
      imLenLens:
        begin
          while (S^.Have < S^.NCode) and NeedBits(Strm, S, 3) do
          begin
            S^.Lens[BlOrder[S^.Have]] := TakeBits(S, 3);
            Inc(S^.Have);
          end;
          if S^.Have < S^.NCode then
            Run := False
          else
          begin
            while S^.Have < BL_CODES do
            begin
              S^.Lens[BlOrder[S^.Have]] := 0;
              Inc(S^.Have);
            end;
            S^.Next := @S^.Codes[0];
            S^.LenCode := S^.Next;
            S^.LenBits := 7;
            S^.Have := 0;
            S^.Mode := imCodeLens;
            if not InflateTable(ctCodes, @S^.Lens[0], BL_CODES, S^.Next,
              S^.LenBits, @S^.Work[0]) then
              Bad(Strm, S, 'invalid code lengths set');
          end;
        end;
      imCodeLens:
        begin
          Run := StepCodeLens(Strm, S);
          if (S^.Mode = imLenFirst) and (Flush = Z_TREES) then
            Run := False;
        end;
      imLenFirst:
        S^.Mode := imLen;
      imLen:
        if (Strm.avail_in >= 8) and (Strm.avail_out >= MAX_MATCH) then
        begin
          InflateFast(Strm, OutStart);
          if S^.Mode = imType then
            S^.Back := -1;
        end
        else
        begin
          S^.Back := 0;
          if not DecodeSymbol(Strm, S, S^.LenCode, S^.LenBits, Here) then
            Run := False
          else
          begin
            S^.Length := Here shr 16;
            S^.Extra := Here and 15;
            if Here and $FF = 0 then
              S^.Mode := imLit
            else if Here and OP_END <> 0 then
            begin
              S^.Back := -1;
              S^.Mode := imType;
            end
            else if Here and OP_INVALID <> 0 then
              Bad(Strm, S, MSG_LENGTH)
            else
              S^.Mode := imLenExt;
          end;
        end;
      imLenExt:
        if NeedBits(Strm, S, S^.Extra) then
        begin
          Inc(S^.Length, TakeBits(S, S^.Extra));
          Inc(S^.Back, S^.Extra);
          S^.Was := S^.Length;
          S^.Mode := imDist;
        end
        else
          Run := False;
      imDist:
        if DecodeSymbol(Strm, S, S^.DistCode, S^.DistBits, Here) then
        begin
          S^.Offset := Here shr 16;
          S^.Extra := Here and 15;
          S^.Mode := imDistExt;
          if Here and OP_INVALID <> 0 then
            Bad(Strm, S, MSG_DISTANCE);
        end
        else
          Run := False;
      imDistExt:
        if NeedBits(Strm, S, S^.Extra) then
        begin
          Inc(S^.Offset, TakeBits(S, S^.Extra));
          Inc(S^.Back, S^.Extra);
          S^.Mode := imMatch;
        end
        else
          Run := False;
      imMatch:
        Run := StepMatch(Strm, S, OutStart);
      imLit:
        if Strm.avail_out = 0 then
          Run := False
        else
        begin
          Strm.next_out^ := S^.Length;
          Inc(Strm.next_out);
          Dec(Strm.avail_out);
          S^.Mode := imLen;
        end;
      imCheck:
        if S^.Wrap = 0 then
          S^.Mode := imLength
        else if NeedBits(Strm, S, 32) then
        begin
          AddOutput(Strm, S, OutStart - Strm.avail_out);
          OutStart := Strm.avail_out;
          { gzip has the lowest byte first }
          Count := Cardinal(S^.Hold);
          if S^.Flags = 0 then
            Count := SwapEndian(Count);
          if (S^.Wrap and 4 <> 0) and (Count <> S^.Check) then
            Bad(Strm, S, 'incorrect data check')
          else
          begin
            S^.Hold := 0;
            S^.Bits := 0;
            S^.Mode := imLength;
          end;
        end
        else
          Run := False;
      imLength:
        if (S^.Wrap = 0) or (S^.Flags = 0) then
          S^.Mode := imDone
        else if NeedBits(Strm, S, 32) then
        begin
          if (S^.Wrap and 4 <> 0) and
            (S^.Hold <> S^.Total and $FFFFFFFF) then
            Bad(Strm, S, 'incorrect length check')
          else
          begin
            S^.Hold := 0;
            S^.Bits := 0;
            S^.Mode := imDone;
          end;
        end
        else
          Run := False;
      imDone:
        begin
          Result := Z_STREAM_END;
          Run := False;
        end;
      imBad:
        begin
          Result := Z_DATA_ERROR;
          Run := False;
        end;
      imSync:
        Exit(Z_STREAM_ERROR);
    end;
  until not Run;
  { inf_leave }
  Count := OutStart - Strm.avail_out;
  if (S^.WSize > 0) or ((Count > 0) and (S^.Mode < imBad) and
    ((S^.Mode < imCheck) or (Flush <> Z_FINISH))) then
    UpdateWindow(S, Strm.next_out, Count);
  Dec(InStart, Strm.avail_in);
  Inc(Strm.total_in, InStart);
  AddOutput(Strm, S, Count);
  Strm.data_type := S^.Bits;
  if S^.Last then
    Inc(Strm.data_type, 64);
  if S^.Mode = imType then
    Inc(Strm.data_type, 128);
  if S^.Mode in [imLenFirst, imCopyFirst] then
    Inc(Strm.data_type, 256);
  if (((InStart = 0) and (Count = 0)) or (Flush = Z_FINISH)) and
    (Result = Z_OK) then
    Result := Z_BUF_ERROR;
end;

function InflateGetDictionary(var Strm: TZStream; Dictionary: PByte;
  out DictLength: Cardinal): Integer;
var
  S: PInflateState;
begin
  DictLength := 0;
  if not InflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  if (S^.WHave > 0) and (Dictionary <> nil) then
  begin
    { the older part of the ring first }
    Move(S^.Window[S^.WNext], Dictionary^, S^.WHave - S^.WNext);
    Move(S^.Window^, Dictionary[S^.WHave - S^.WNext], S^.WNext);
  end;
  DictLength := S^.WHave;
  Result := Z_OK;
end;

function InflateSetDictionary(var Strm: TZStream; Dictionary: PByte;
  DictLength: Cardinal): Integer;
var
  S: PInflateState;
begin
  if not InflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  if (S^.Wrap <> 0) and (S^.Mode <> imDict) then
    Exit(Z_STREAM_ERROR);
  { a zlib stream tells which one it wants }
  if (S^.Mode = imDict) and
    (Adler32(1, Dictionary, DictLength) <> S^.Check) then
    Exit(Z_DATA_ERROR);
  UpdateWindow(S, Dictionary + DictLength, DictLength);
  S^.HaveDict := True;
  Result := Z_OK;
end;

function InflateGetHeader(var Strm: TZStream; Head: PGzHeader): Integer;
begin
  if not InflateValid(Strm) or
    (PInflateState(Strm.state)^.Wrap and 2 = 0) then
    Exit(Z_STREAM_ERROR);
  PInflateState(Strm.state)^.GzHead := Head;
  Head^.done := 0;
  Result := Z_OK;
end;

{ syncsearch: looks for 00 00 FF FF. Have is how much of it was found; the
  result is the number of bytes up to its end. }
function SyncSearch(var Have: Integer; Buf: PByte; Len: Cardinal): Cardinal;
var
  Wanted: Byte;
begin
  Result := 0;
  while (Result < Len) and (Have < 4) do
  begin
    Wanted := 0;
    if Have >= 2 then
      Wanted := $FF;
    if Buf[Result] = Wanted then
      Inc(Have)
    else if Buf[Result] <> 0 then
      Have := 0
    else
      Have := 4 - Have;
    Inc(Result);
  end;
end;

function InflateSync(var Strm: TZStream): Integer;
var
  S: PInflateState;
  Buf: array[0..7] of Byte;
  Len: Cardinal;
  Flags: Integer;
  TotalIn, TotalOut: QWord;
begin
  if not InflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  if (Strm.avail_in = 0) and (S^.Bits < 8) then
    Exit(Z_BUF_ERROR);
  if S^.Mode <> imSync then
  begin
    { the bytes that were taken already come first }
    S^.Mode := imSync;
    DropBits(S, S^.Bits and 7);
    Len := 0;
    while S^.Bits >= 8 do
    begin
      Buf[Len] := TakeBits(S, 8);
      Inc(Len);
    end;
    S^.Have := 0;
    SyncSearch(S^.Have, @Buf[0], Len);
  end;
  Len := SyncSearch(S^.Have, Strm.next_in, Strm.avail_in);
  Dec(Strm.avail_in, Len);
  Inc(Strm.next_in, Len);
  Inc(Strm.total_in, Len);
  if S^.Have <> 4 then
    Exit(Z_DATA_ERROR);
  { the checksum cannot be right any more; without a head it is unknown what
    the trailer would be }
  if S^.Flags = -1 then
    S^.Wrap := 0
  else
    S^.Wrap := S^.Wrap and not 4;
  Flags := S^.Flags;
  TotalIn := Strm.total_in;
  TotalOut := Strm.total_out;
  InflateReset(Strm);
  Strm.total_in := TotalIn;
  Strm.total_out := TotalOut;
  S^.Flags := Flags;
  S^.Mode := imType;
  Result := Z_OK;
end;

function InflateSyncPoint(var Strm: TZStream): Integer;
var
  S: PInflateState;
begin
  if not InflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  Result := Ord((S^.Mode = imStored) and (S^.Bits = 0));
end;

function InflateCopy(out Dest: TZStream; var Source: TZStream): Integer;
var
  D, S: PInflateState;
begin
  if not InflateValid(Source) then
  begin
    Dest := Default(TZStream);
    Exit(Z_STREAM_ERROR);
  end;
  S := Source.state;
  Dest := Source;
  D := GetMem(SizeOf(TInflateState));
  D^ := S^;
  D^.Window := nil;
  D^.Strm := @Dest;
  Dest.state := D;
  { the tables are in the record, or the fixed ones }
  if (S^.LenCode >= @S^.Codes[0]) and
    (S^.LenCode <= @S^.Codes[ENOUGH - 1]) then
  begin
    D^.LenCode := @D^.Codes[S^.LenCode - PCode(@S^.Codes[0])];
    D^.DistCode := PCode(@D^.Codes[0]) + (S^.DistCode - PCode(@S^.Codes[0]));
  end;
  D^.Next := PCode(@D^.Codes[0]) + (S^.Next - PCode(@S^.Codes[0]));
  if S^.Window <> nil then
  begin
    try
      D^.Window := GetMem(1 shl S^.WBits);
    except
      InflateEnd(Dest);
      raise;
    end;
    Move(S^.Window^, D^.Window^, 1 shl S^.WBits);
  end;
  Result := Z_OK;
end;

function InflateValidate(var Strm: TZStream; Check: Boolean): Integer;
var
  S: PInflateState;
begin
  if not InflateValid(Strm) then
    Exit(Z_STREAM_ERROR);
  S := Strm.state;
  if Check and (S^.Wrap <> 0) then
    S^.Wrap := S^.Wrap or 4
  else
    S^.Wrap := S^.Wrap and not 4;
  Result := Z_OK;
end;

function InflateMark(var Strm: TZStream): Int64;
var
  S: PInflateState;
begin
  if not InflateValid(Strm) then
    Exit(-65536);
  S := Strm.state;
  Result := Int64(S^.Back) * 65536;
  if S^.Mode = imCopy then
    Inc(Result, S^.Length)
  else if S^.Mode = imMatch then
    Inc(Result, S^.Was - S^.Length);
end;

function InflateCodesUsed(var Strm: TZStream): QWord;
var
  S: PInflateState;
begin
  if not InflateValid(Strm) then
    Exit(High(QWord));
  S := Strm.state;
  Result := S^.Next - PCode(@S^.Codes[0]);
end;

{ ---- compress.c and uncompr.c ---- }

{ avail_in and avail_out have 32 bits, so more goes in parts }
procedure Refill(var Avail: Cardinal; var Left: QWord);
begin
  if Avail > 0 then
    Exit;
  Avail := High(Cardinal);
  if Left < Avail then
    Avail := Left;
  Dec(Left, Avail);
end;

function CompressBound(SourceLen: QWord): QWord;
begin
  Result := SourceLen + (SourceLen shr 12) + (SourceLen shr 14) +
    (SourceLen shr 25) + 13;
end;

function Compress(Dest: PByte; var DestLen: QWord; Source: PByte;
  SourceLen: QWord): Integer;
begin
  Result := Compress2(Dest, DestLen, Source, SourceLen,
    Z_DEFAULT_COMPRESSION);
end;

function Compress2(Dest: PByte; var DestLen: QWord; Source: PByte;
  SourceLen: QWord; Level: Integer): Integer;
var
  Strm: TZStream;
  Left: QWord;
begin
  Left := DestLen;
  DestLen := 0;
  Strm := Default(TZStream);
  Result := DeflateInit(Strm, Level);
  if Result <> Z_OK then
    Exit;
  Strm.next_out := Dest;
  Strm.next_in := Source;
  repeat
    Refill(Strm.avail_out, Left);
    Refill(Strm.avail_in, SourceLen);
    if SourceLen > 0 then
      Result := Deflate(Strm, Z_NO_FLUSH)
    else
      Result := Deflate(Strm, Z_FINISH);
  until Result <> Z_OK;
  DestLen := Strm.total_out;
  DeflateEnd(Strm);
  if Result = Z_STREAM_END then
    Result := Z_OK;
end;

function Uncompress(Dest: PByte; var DestLen: QWord; Source: PByte;
  SourceLen: QWord): Integer;
begin
  Result := Uncompress2(Dest, DestLen, Source, SourceLen);
end;

function Uncompress2(Dest: PByte; var DestLen: QWord; Source: PByte;
  var SourceLen: QWord): Integer;
var
  Strm: TZStream;
  InLeft, OutLeft: QWord;
  Dummy: Byte;
  NoRoom: Boolean;
begin
  InLeft := SourceLen;
  { without room the data is only looked at }
  NoRoom := DestLen = 0;
  Dummy := 0;
  if NoRoom then
  begin
    OutLeft := 1;
    Dest := @Dummy;
  end
  else
  begin
    OutLeft := DestLen;
    DestLen := 0;
  end;
  Strm := Default(TZStream);
  Strm.next_in := Source;
  Result := InflateInit(Strm);
  if Result <> Z_OK then
    Exit;
  Strm.next_out := Dest;
  repeat
    Refill(Strm.avail_out, OutLeft);
    Refill(Strm.avail_in, InLeft);
    Result := Inflate(Strm, Z_NO_FLUSH);
  until Result <> Z_OK;
  Dec(SourceLen, InLeft + Strm.avail_in);
  if not NoRoom then
    DestLen := Strm.total_out
  else if (Strm.total_out > 0) and (Result = Z_BUF_ERROR) then
    { the one byte of room was used }
    OutLeft := 1;
  InflateEnd(Strm);
  if Result = Z_STREAM_END then
    Result := Z_OK
  else if Result = Z_NEED_DICT then
    Result := Z_DATA_ERROR
  else if (Result = Z_BUF_ERROR) and (OutLeft + Strm.avail_out > 0) then
    { there was room, so the input ended too early }
    Result := Z_DATA_ERROR;
end;

initialization
  MakeCrcTables;
  MakeStaticTrees;
  MakeFixedTables;
end.
