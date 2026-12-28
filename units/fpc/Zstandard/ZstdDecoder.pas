unit ZstdDecoder;

{ ZstdDecoder - the decoder of the Zstandard format in Free Pascal, without
  a library.

  Translated from the decompression part of zstd 1.6.0, as it comes with
  python-zstandard 0.26.0 (zstd/zstd.c):

    ZSTD_decompressStream              TZstdDecoder.Stream
    ZSTD_DCtx_reset, _setMaxWindowSize TZstdDecoder.ResetSession,
      and _refDDict                      MaxWindowSize, Dictionary
    ZSTD_createDDict_advanced          TZstdDecoderDict
    ZSTD_getFrameHeader_advanced       GetFrameHeader
    ZSTD_frameHeaderSize               FrameHeaderSize
    ZSTD_findFrameCompressedSize       FrameCompressedSize
    ZDICT_getDictID                    DictId
    ZSTD_getErrorName                  ErrorName
    XXH64                              TXxHash64

  A function that gives a size_t in C gives an Int64 here, and in place of
  an error code of C the negative number of the error.

  Adaptations:
    - Literals are always decoded into a buffer of their own, and one table
      decodes one symbol of a Huffman code. The variants of the C code for
      two symbols, for split literals and for prefetching give the same
      result faster.
    - The C library's decoder for two symbols accepts some corrupted
      streams of literals that end too early. Here that is always an error.
    - The frames of zstd before version 0.8 are not read, as in a library
      that was made without the support for them; python-zstandard is made
      so.

  The unit Zstandard has the interface of the Python package. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  PyTypes;

const
  ZSTD_MAGICNUMBER = $FD2FB528;
  ZSTD_MAGIC_DICTIONARY = $EC30A437;
  ZSTD_MAGIC_SKIPPABLE_START = $184D2A50;
  ZSTD_MAGIC_SKIPPABLE_MASK = $FFFFFFF0;

  ZSTD_BLOCKSIZE_MAX = 131072;
  ZSTD_BLOCKHEADERSIZE = 3;
  ZSTD_WINDOWLOG_ABSOLUTEMIN = 10;
  {$IFDEF CPU64}
  ZSTD_WINDOWLOG_MAX = 31;
  {$ELSE}
  ZSTD_WINDOWLOG_MAX = 30;
  {$ENDIF}
  { ZSTD_WINDOWLOG_LIMIT_DEFAULT: a frame with a larger window is refused
    unless MaxWindowSize is raised }
  ZSTD_MAXWINDOWSIZE_DEFAULT = Int64(1) shl 27 + 1;

  ZSTD_CONTENTSIZE_UNKNOWN = High(UInt64);
  ZSTD_CONTENTSIZE_ERROR = High(UInt64) - 1;

  { ZSTD_format_e }
  ZSTD_F_ZSTD1 = 0;
  ZSTD_F_ZSTD1_MAGICLESS = 1;

  { ZSTD_dictContentType_e }
  ZSTD_DCT_AUTO = 0;
  ZSTD_DCT_RAWCONTENT = 1;
  ZSTD_DCT_FULLDICT = 2;

  { ZSTD_ErrorCode }
  ZSTD_ERROR_GENERIC = 1;
  ZSTD_ERROR_PREFIX_UNKNOWN = 10;
  ZSTD_ERROR_FRAMEPARAMETER_UNSUPPORTED = 14;
  ZSTD_ERROR_FRAMEPARAMETER_WINDOWTOOLARGE = 16;
  ZSTD_ERROR_CORRUPTION_DETECTED = 20;
  ZSTD_ERROR_CHECKSUM_WRONG = 22;
  ZSTD_ERROR_LITERALS_HEADERWRONG = 24;
  ZSTD_ERROR_DICTIONARY_CORRUPTED = 30;
  ZSTD_ERROR_DICTIONARY_WRONG = 32;
  ZSTD_ERROR_PARAMETER_OUTOFBOUND = 42;
  ZSTD_ERROR_TABLELOG_TOOLARGE = 44;
  ZSTD_ERROR_MAXSYMBOLVALUE_TOOSMALL = 48;
  ZSTD_ERROR_STAGE_WRONG = 60;
  ZSTD_ERROR_DSTSIZE_TOOSMALL = 70;
  ZSTD_ERROR_SRCSIZE_WRONG = 72;
  ZSTD_ERROR_NOFORWARDPROGRESS_DESTFULL = 80;
  ZSTD_ERROR_NOFORWARDPROGRESS_INPUTEMPTY = 82;

type
  { XXH64 with the seed 0, which gives the checksum of a frame }
  TXxHash64 = record
    Total: UInt64;
    V: array[0..3] of UInt64;
    Mem: array[0..31] of Byte;
    MemSize: Integer;
  end;

  { ZSTD_inBuffer and ZSTD_outBuffer }
  TZstdBuffer = record
    Ptr: PByte;
    Size, Pos: SizeUInt;
  end;

  { ZSTD_FrameHeader }
  TZstdFrameHeader = record
    FrameContentSize, WindowSize: UInt64;
    BlockSizeMax: LongWord;
    Skippable: Boolean;
    HeaderSize, DictId: LongWord;
    ChecksumFlag: Boolean;
  end;

  { one state of an FSE table for the sequences: ZSTD_seqSymbol }
  TSeqSymbol = packed record
    NextState: Word;
    AddBits, NbBits: Byte;
    BaseValue: LongWord;
  end;
  PSeqSymbol = ^TSeqSymbol;
  TSeqTable = record
    TableLog: Integer;
    Symbols: array[0..511] of TSeqSymbol;
  end;
  PSeqTable = ^TSeqTable;

  { the entry for the next bits is (symbol shl 8) or (number of bits) }
  THuffmanTable = record
    TableLog: Integer;
    Entries: array[0..4095] of Word;
  end;
  PHuffmanTable = ^THuffmanTable;

  { ZSTD_entropyDTables_t }
  TEntropyTables = record
    LL, OFs, ML: TSeqTable;
    Huf: THuffmanTable;
    Rep: array[0..2] of LongWord;
  end;
  PEntropyTables = ^TEntropyTables;

  { ZSTD_DDict: a dictionary made ready for decoding }
  TZstdDecoderDict = class
  private
    FContent: TByteArray;
    FDictId: LongWord;
    FEntropy: TEntropyTables;
    FEntropyPresent: Boolean;
    FError: Integer;
  public
    { ContentType is one of ZSTD_DCT_*. For a dictionary that cannot be
      used Error is not 0. }
    constructor Create(const AContent: TByteArray;
      ContentType: Integer = ZSTD_DCT_AUTO);
    property DictId: LongWord read FDictId;
    property Error: Integer read FError;
  end;

  TDecoderStage = (dsGetFrameHeaderSize, dsDecodeBlockHeader,
    dsDecompressBlock, dsDecompressLastBlock, dsCheckChecksum, dsSkipFrame);
  TDecoderStreamStage = (ssInit, ssLoadHeader, ssRead, ssLoad, ssFlush);

  { ZSTD_DCtx }
  TZstdDecoder = class
  private
    { the tables in use: those of FEntropy, of the dictionary or the
      default ones }
    FLLPtr, FMLPtr, FOFPtr: PSeqTable;
    FHufPtr: PHuffmanTable;
    FEntropy: TEntropyTables;
    { the previous output, for matches; see ZSTD_checkContinuity }
    FPreviousDstEnd, FPrefixStart, FVirtualStart, FDictEnd: PByte;
    FExpected: SizeUInt;
    FHeader: TZstdFrameHeader;
    FDecodedSize: UInt64;
    FBlockType: Integer;
    FRleSize: LongWord;
    FStage: TDecoderStage;
    FLitEntropy, FFseEntropy, FValidateChecksum: Boolean;
    FHash: TXxHash64;
    FLitPtr: PByte;
    FLitSize: SizeUInt;
    { with room for copying 16 bytes at once }
    FLitBuffer: TByteArray;
    FDictId: LongWord;
    { streaming }
    FStreamStage: TDecoderStreamStage;
    FInBuff, FOutBuff: TByteArray;
    FInPos, FOutBuffSize, FOutStart, FOutEnd: SizeUInt;
    FHostageByte: Boolean;
    FNoForwardProgress: Integer;
    FHeaderBuffer: array[0..17] of Byte;
    FHeaderLoaded: SizeUInt;
    FMaxWindowSize: UInt64;
    FFormat: Integer;
    FDictionary: TZstdDecoderDict;
    procedure CheckContinuity(Dst: PByte; DstSize: SizeUInt);
    procedure BeginFrame;
    function DecodeFrameHeader(Src: PByte; HeaderSize: SizeUInt): Int64;
    function DecodeLiterals(Src: PByte; SrcSize, DstSize: SizeUInt): Int64;
    function DecodeSeqHeaders(Src: PByte; SrcSize: SizeUInt;
      out NbSeq: Integer): Int64;
    function DecompressSequences(Dst: PByte; DstSize: SizeUInt; Src: PByte;
      SrcSize: SizeUInt; NbSeq: Integer): Int64;
    function DecompressBlock(Dst: PByte; DstSize: SizeUInt; Src: PByte;
      SrcSize: SizeUInt): Int64;
    function DecompressOneBlock(BlockType: Integer; RleSize: LongWord;
      Dst: PByte; DstSize: SizeUInt; Src: PByte; SrcSize: SizeUInt): Int64;
    function DecompressFrame(Dst: PByte; DstSize: SizeUInt; Src: PByte;
      SrcSize: SizeUInt): Int64;
    function NextSrcSize(InputSize: SizeUInt): SizeUInt;
    function DecompressContinue(Dst: PByte; DstSize: SizeUInt; Src: PByte;
      SrcSize: SizeUInt): Int64;
    function ContinueStream(Src: PByte; SrcSize: SizeUInt): Int64;
    function StartFrame: Int64;
  public
    constructor Create;
    { A new frame can start. The buffers and the settings are kept. }
    procedure ResetSession;
    { Decompresses from Input at its Pos to Output at its Pos, and moves
      both. 0 at the end of a frame, else a hint how much input is wanted
      next, or a negative error. After an error the session is to be
      reset. }
    function Stream(var Output, Input: TZstdBuffer): Int64;
    { Memory in use }
    function MemorySize: SizeUInt;
    property MaxWindowSize: UInt64 read FMaxWindowSize write FMaxWindowSize;
    { ZSTD_F_ZSTD1, or ZSTD_F_ZSTD1_MAGICLESS for frames without the first
      four bytes }
    property Format: Integer read FFormat write FFormat;
    { nil, or a dictionary for the frames that start from now on; it stays
      the caller's }
    property Dictionary: TZstdDecoderDict read FDictionary
      write FDictionary;
  end;

{ 0, or how many bytes are needed, or a negative error }
function GetFrameHeader(out Header: TZstdFrameHeader; Src: PByte;
  SrcSize: SizeUInt; Format: Integer = ZSTD_F_ZSTD1): Int64;
function FrameHeaderSize(Src: PByte; SrcSize: SizeUInt;
  Format: Integer = ZSTD_F_ZSTD1): Int64;
{ Of the first frame in Src; it must be complete. }
function FrameCompressedSize(Src: PByte; SrcSize: SizeUInt;
  Format: Integer = ZSTD_F_ZSTD1): Int64;
{ 0 for something that is no dictionary with a header }
function DictId(Src: PByte; SrcSize: SizeUInt): LongWord;
{ The text for a negative result, as ZSTD_getErrorName gives it }
function ErrorName(Code: Int64): string;

{ Pascal addition: everything in Data, which may be several frames. ''
  in Error means success. }
function DecompressFrames(const Data: TByteArray; out Error: string;
  SizeHint: Int64 = -1): TByteArray;

procedure XxHash64Reset(out Hash: TXxHash64);
procedure XxHash64Update(var Hash: TXxHash64; P: PByte; Size: SizeUInt);
function XxHash64Digest(const Hash: TXxHash64): UInt64;

implementation

{ Sizes and offsets that a frame gives are checked by hand, and the hashes
  wrap around on purpose. }
{$PUSH}{$R-}{$Q-}

const
  MaxLL = 35;
  MaxML = 52;
  MaxOff = 31;
  MaxSeq = 52;
  LLFSELog = 9;
  MLFSELog = 9;
  OffFSELog = 8;
  HUF_TABLELOG_MAX = 12;
  WILDCOPY_OVERLENGTH = 32;
  LONGNBSEQ = $7F00;
  ZSTD_NO_FORWARD_PROGRESS_MAX = 16;
  ZSTD_SKIPPABLEHEADERSIZE = 8;

  { blockType_e }
  BT_RAW = 0;
  BT_RLE = 1;
  BT_COMPRESSED = 2;
  BT_RESERVED = 3;

  { SymbolEncodingType_e }
  SET_BASIC = 0;
  SET_RLE = 1;
  SET_COMPRESSED = 2;
  SET_REPEAT = 3;

  LL_BITS: array[0..MaxLL] of Byte = (
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 1, 1, 2, 2, 3, 3, 4, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16);
  LL_BASE: array[0..MaxLL] of LongWord = (
    0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
    16, 18, 20, 22, 24, 28, 32, 40, 48, 64, $80, $100, $200, $400, $800,
    $1000, $2000, $4000, $8000, $10000);
  LL_DEFAULTNORM: array[0..MaxLL] of SmallInt = (
    4, 3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1, 1,
    2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 2, 1, 1, 1, 1, 1, -1, -1, -1, -1);
  LL_DEFAULTNORMLOG = 6;

  ML_BITS: array[0..MaxML] of Byte = (
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 1, 1, 2, 2, 3, 3, 4, 4, 5, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16);
  ML_BASE: array[0..MaxML] of LongWord = (
    3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18,
    19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34,
    35, 37, 39, 41, 43, 47, 51, 59, 67, 83, 99, $83, $103, $203, $403,
    $803, $1003, $2003, $4003, $8003, $10003);
  ML_DEFAULTNORM: array[0..MaxML] of SmallInt = (
    1, 4, 3, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1,
    1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1, -1, -1);
  ML_DEFAULTNORMLOG = 6;

  OF_BITS: array[0..MaxOff] of Byte = (
    0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
    16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31);
  OF_BASE: array[0..MaxOff] of LongWord = (
    0, 1, 1, 5, $D, $1D, $3D, $7D, $FD, $1FD, $3FD, $7FD, $FFD, $1FFD,
    $3FFD, $7FFD, $FFFD, $1FFFD, $3FFFD, $7FFFD, $FFFFD, $1FFFFD, $3FFFFD,
    $7FFFFD, $FFFFFD, $1FFFFFD, $3FFFFFD, $7FFFFFD, $FFFFFFD, $1FFFFFFD,
    $3FFFFFFD, $7FFFFFFD);
  OF_DEFAULTNORM: array[0..28] of SmallInt = (
    1, 1, 1, 1, 1, 1, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1,
    1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1);
  OF_DEFAULTNORMLOG = 5;

var
  LLDefaultTable, MLDefaultTable, OFDefaultTable: TSeqTable;

function Min(A, B: SizeUInt): SizeUInt; inline;
begin
  if A < B then
    Result := A
  else
    Result := B;
end;

function ReadLE16(P: PByte): LongWord; inline;
begin
  Result := LEtoN(unaligned(PWord(P)^));
end;

function ReadLE24(P: PByte): LongWord; inline;
begin
  Result := ReadLE16(P) or (LongWord(P[2]) shl 16);
end;

function ReadLE32(P: PByte): LongWord; inline;
begin
  Result := LEtoN(unaligned(PLongWord(P)^));
end;

function ReadLE64(P: PByte): UInt64; inline;
begin
  Result := LEtoN(unaligned(PQWord(P)^));
end;

function ErrorName(Code: Int64): string;
begin
  case -Code of
    ZSTD_ERROR_GENERIC: Result := 'Error (generic)';
    ZSTD_ERROR_PREFIX_UNKNOWN: Result := 'Unknown frame descriptor';
    ZSTD_ERROR_FRAMEPARAMETER_UNSUPPORTED:
      Result := 'Unsupported frame parameter';
    ZSTD_ERROR_FRAMEPARAMETER_WINDOWTOOLARGE:
      Result := 'Frame requires too much memory for decoding';
    ZSTD_ERROR_CORRUPTION_DETECTED: Result := 'Data corruption detected';
    ZSTD_ERROR_CHECKSUM_WRONG:
      Result := 'Restored data doesn''t match checksum';
    ZSTD_ERROR_LITERALS_HEADERWRONG:
      Result := 'Header of Literals'' block doesn''t respect format ' +
        'specification';
    ZSTD_ERROR_DICTIONARY_CORRUPTED: Result := 'Dictionary is corrupted';
    ZSTD_ERROR_DICTIONARY_WRONG: Result := 'Dictionary mismatch';
    ZSTD_ERROR_PARAMETER_OUTOFBOUND: Result := 'Parameter is out of bound';
    ZSTD_ERROR_TABLELOG_TOOLARGE:
      Result := 'tableLog requires too much memory : unsupported';
    ZSTD_ERROR_MAXSYMBOLVALUE_TOOSMALL:
      Result := 'Specified maxSymbolValue is too small';
    ZSTD_ERROR_STAGE_WRONG:
      Result := 'Operation not authorized at current processing stage';
    ZSTD_ERROR_DSTSIZE_TOOSMALL:
      Result := 'Destination buffer is too small';
    ZSTD_ERROR_SRCSIZE_WRONG: Result := 'Src size is incorrect';
    ZSTD_ERROR_NOFORWARDPROGRESS_DESTFULL:
      Result := 'Operation made no progress over multiple calls, due to ' +
        'output buffer being full';
    ZSTD_ERROR_NOFORWARDPROGRESS_INPUTEMPTY:
      Result := 'Operation made no progress over multiple calls, due to ' +
        'input being empty';
  else
    if Code >= 0 then
      Result := 'No error detected'
    else
      Result := 'Unspecified error code';
  end;
end;

{ ---- XXH64 ---- }

const
  XXH_PRIME64_1 = UInt64($9E3779B185EBCA87);
  XXH_PRIME64_2 = UInt64($C2B2AE3D27D4EB4F);
  XXH_PRIME64_3 = UInt64($165667B19E3779F9);
  XXH_PRIME64_4 = UInt64($85EBCA77C2B2AE63);
  XXH_PRIME64_5 = UInt64($27D4EB2F165667C5);

function HashRound(Acc, Lane: UInt64): UInt64; inline;
begin
  Result := RolQWord(Acc + Lane * XXH_PRIME64_2, 31) * XXH_PRIME64_1;
end;

procedure XxHash64Reset(out Hash: TXxHash64);
begin
  Hash := Default(TXxHash64);
  { PRIME64_1 + PRIME64_2, PRIME64_2, 0 and -PRIME64_1 }
  Hash.V[0] := UInt64($60EA27EEADC0B5D6);
  Hash.V[1] := XXH_PRIME64_2;
  Hash.V[2] := 0;
  Hash.V[3] := UInt64($61C8864E7A143579);
end;

procedure XxHash64Update(var Hash: TXxHash64; P: PByte; Size: SizeUInt);
var
  V0, V1, V2, V3: UInt64;
  Fill: SizeUInt;
begin
  if Size = 0 then
    Exit;
  Inc(Hash.Total, Size);
  if Hash.MemSize + Size < 32 then
  begin
    Move(P^, Hash.Mem[Hash.MemSize], Size);
    Inc(Hash.MemSize, Size);
    Exit;
  end;
  V0 := Hash.V[0];
  V1 := Hash.V[1];
  V2 := Hash.V[2];
  V3 := Hash.V[3];
  if Hash.MemSize > 0 then
  begin
    Fill := 32 - Hash.MemSize;
    Move(P^, Hash.Mem[Hash.MemSize], Fill);
    Inc(P, Fill);
    Dec(Size, Fill);
    V0 := HashRound(V0, ReadLE64(@Hash.Mem[0]));
    V1 := HashRound(V1, ReadLE64(@Hash.Mem[8]));
    V2 := HashRound(V2, ReadLE64(@Hash.Mem[16]));
    V3 := HashRound(V3, ReadLE64(@Hash.Mem[24]));
    Hash.MemSize := 0;
  end;
  while Size >= 32 do
  begin
    V0 := HashRound(V0, ReadLE64(P));
    V1 := HashRound(V1, ReadLE64(P + 8));
    V2 := HashRound(V2, ReadLE64(P + 16));
    V3 := HashRound(V3, ReadLE64(P + 24));
    Inc(P, 32);
    Dec(Size, 32);
  end;
  Hash.V[0] := V0;
  Hash.V[1] := V1;
  Hash.V[2] := V2;
  Hash.V[3] := V3;
  if Size > 0 then
    Move(P^, Hash.Mem[0], Size);
  Hash.MemSize := Size;
end;

function XxHash64Digest(const Hash: TXxHash64): UInt64;
var
  I, N: Integer;
begin
  if Hash.Total >= 32 then
  begin
    Result := RolQWord(Hash.V[0], 1) + RolQWord(Hash.V[1], 7) +
      RolQWord(Hash.V[2], 12) + RolQWord(Hash.V[3], 18);
    for I := 0 to 3 do
      Result := (Result xor HashRound(0, Hash.V[I])) * XXH_PRIME64_1 +
        XXH_PRIME64_4;
  end
  else
    Result := XXH_PRIME64_5;
  Inc(Result, Hash.Total);
  I := 0;
  N := Hash.MemSize;
  while I + 8 <= N do
  begin
    Result := RolQWord(Result xor HashRound(0, ReadLE64(@Hash.Mem[I])), 27)
      * XXH_PRIME64_1 + XXH_PRIME64_4;
    Inc(I, 8);
  end;
  if I + 4 <= N then
  begin
    Result := RolQWord(Result xor
      (UInt64(ReadLE32(@Hash.Mem[I])) * XXH_PRIME64_1), 23) *
      XXH_PRIME64_2 + XXH_PRIME64_3;
    Inc(I, 4);
  end;
  while I < N do
  begin
    Result := RolQWord(Result xor (Hash.Mem[I] * XXH_PRIME64_5), 11) *
      XXH_PRIME64_1;
    Inc(I);
  end;
  Result := (Result xor (Result shr 33)) * XXH_PRIME64_2;
  Result := (Result xor (Result shr 29)) * XXH_PRIME64_3;
  Result := Result xor (Result shr 32);
end;

{ ---- headers ---- }

{ ZSTD_startingInputLength }
function StartingInputLength(Format: Integer): SizeUInt; inline;
begin
  if Format = ZSTD_F_ZSTD1_MAGICLESS then
    Result := 1
  else
    Result := 5;
end;

function FrameHeaderSize(Src: PByte; SrcSize: SizeUInt;
  Format: Integer): Int64;
const
  DID_FIELDSIZE: array[0..3] of Integer = (0, 1, 2, 4);
  FCS_FIELDSIZE: array[0..3] of Integer = (0, 2, 4, 8);
var
  MinSize: SizeUInt;
  Descriptor: Byte;
  FcsCode: Integer;
begin
  MinSize := StartingInputLength(Format);
  if SrcSize < MinSize then
    Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
  Descriptor := Src[MinSize - 1];
  FcsCode := Descriptor shr 6;
  { One expression for all this would be translated wrongly by FPC 3.2.2
    with -O2, which computes a common part only in one of the branches. }
  Result := Int64(MinSize) + DID_FIELDSIZE[Descriptor and 3] +
    FCS_FIELDSIZE[FcsCode];
  if (Descriptor shr 5) and 1 = 0 then
    Inc(Result)
  else if FcsCode = 0 then
    Inc(Result);
end;

function GetFrameHeader(out Header: TZstdFrameHeader; Src: PByte;
  SrcSize: SizeUInt; Format: Integer): Int64;
var
  MinSize, P: SizeUInt;
  Start: array[0..3] of Byte;
  Descriptor, WindowByte: Byte;
  WindowLog: Integer;
  SingleSegment: Boolean;
  Magic: LongWord;
begin
  Header := Default(TZstdFrameHeader);
  MinSize := StartingInputLength(Format);
  if SrcSize < MinSize then
  begin
    if (SrcSize > 0) and (Format <> ZSTD_F_ZSTD1_MAGICLESS) then
    begin
      { when receiving less than MinSize bytes, control these bytes at least
        correspond to a supported magic number in order to error out early
        if they don't }
      unaligned(PLongWord(@Start)^) := NtoLE(LongWord(ZSTD_MAGICNUMBER));
      Move(Src^, Start, Min(4, SrcSize));
      if ReadLE32(@Start) <> ZSTD_MAGICNUMBER then
      begin
        { not a zstd frame : let's check if it's a skippable frame }
        unaligned(PLongWord(@Start)^) :=
          NtoLE(LongWord(ZSTD_MAGIC_SKIPPABLE_START));
        Move(Src^, Start, Min(4, SrcSize));
        if ReadLE32(@Start) and ZSTD_MAGIC_SKIPPABLE_MASK <>
          ZSTD_MAGIC_SKIPPABLE_START then
          Exit(-ZSTD_ERROR_PREFIX_UNKNOWN);
      end;
    end;
    Exit(MinSize);
  end;
  if Format <> ZSTD_F_ZSTD1_MAGICLESS then
  begin
    Magic := ReadLE32(Src);
    if Magic <> ZSTD_MAGICNUMBER then
    begin
      if Magic and ZSTD_MAGIC_SKIPPABLE_MASK <>
        ZSTD_MAGIC_SKIPPABLE_START then
        Exit(-ZSTD_ERROR_PREFIX_UNKNOWN);
      { skippable frame }
      if SrcSize < ZSTD_SKIPPABLEHEADERSIZE then
        Exit(ZSTD_SKIPPABLEHEADERSIZE);
      Header.Skippable := True;
      Header.DictId := Magic - ZSTD_MAGIC_SKIPPABLE_START;
      Header.HeaderSize := ZSTD_SKIPPABLEHEADERSIZE;
      Header.FrameContentSize := ReadLE32(Src + 4);
      Exit(0);
    end;
  end;
  { ensure there is enough SrcSize to fully read/decode frame header }
  Result := FrameHeaderSize(Src, SrcSize, Format);
  if SrcSize < SizeUInt(Result) then
    Exit;
  Header.HeaderSize := Result;
  Descriptor := Src[MinSize - 1];
  P := MinSize;
  SingleSegment := (Descriptor shr 5) and 1 <> 0;
  if Descriptor and 8 <> 0 then
    Exit(-ZSTD_ERROR_FRAMEPARAMETER_UNSUPPORTED);
  if not SingleSegment then
  begin
    WindowByte := Src[P];
    Inc(P);
    WindowLog := (WindowByte shr 3) + ZSTD_WINDOWLOG_ABSOLUTEMIN;
    if WindowLog > ZSTD_WINDOWLOG_MAX then
      Exit(-ZSTD_ERROR_FRAMEPARAMETER_WINDOWTOOLARGE);
    Header.WindowSize := UInt64(1) shl WindowLog;
    Inc(Header.WindowSize, (Header.WindowSize shr 3) * (WindowByte and 7));
  end;
  case Descriptor and 3 of
    1:
      begin
        Header.DictId := Src[P];
        Inc(P);
      end;
    2:
      begin
        Header.DictId := ReadLE16(Src + P);
        Inc(P, 2);
      end;
    3:
      begin
        Header.DictId := ReadLE32(Src + P);
        Inc(P, 4);
      end;
  end;
  Header.FrameContentSize := ZSTD_CONTENTSIZE_UNKNOWN;
  case Descriptor shr 6 of
    0:
      if SingleSegment then
        Header.FrameContentSize := Src[P];
    1: Header.FrameContentSize := ReadLE16(Src + P) + 256;
    2: Header.FrameContentSize := ReadLE32(Src + P);
    3: Header.FrameContentSize := ReadLE64(Src + P);
  end;
  if SingleSegment then
    Header.WindowSize := Header.FrameContentSize;
  if Header.WindowSize < ZSTD_BLOCKSIZE_MAX then
    Header.BlockSizeMax := Header.WindowSize
  else
    Header.BlockSizeMax := ZSTD_BLOCKSIZE_MAX;
  Header.ChecksumFlag := (Descriptor shr 2) and 1 <> 0;
  Result := 0;
end;

{ ZSTD_getcBlockSize }
function BlockHeader(Src: PByte; SrcSize: SizeUInt; out BlockType: Integer;
  out OrigSize: LongWord; out Last: Boolean): Int64;
var
  Header: LongWord;
begin
  BlockType := BT_RESERVED;
  OrigSize := 0;
  Last := False;
  if SrcSize < ZSTD_BLOCKHEADERSIZE then
    Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
  Header := ReadLE24(Src);
  Last := Header and 1 <> 0;
  BlockType := (Header shr 1) and 3;
  OrigSize := Header shr 3;
  case BlockType of
    BT_RLE: Result := 1;
    BT_RESERVED: Result := -ZSTD_ERROR_CORRUPTION_DETECTED;
  else
    Result := OrigSize;
  end;
end;

function FrameCompressedSize(Src: PByte; SrcSize: SizeUInt;
  Format: Integer): Int64;
var
  Header: TZstdFrameHeader;
  P, Remaining: SizeUInt;
  Size: Int64;
  BlockType: Integer;
  OrigSize: LongWord;
  Last: Boolean;
begin
  if (Format = ZSTD_F_ZSTD1) and (SrcSize >= ZSTD_SKIPPABLEHEADERSIZE) and
    (ReadLE32(Src) and ZSTD_MAGIC_SKIPPABLE_MASK =
    ZSTD_MAGIC_SKIPPABLE_START) then
  begin
    Result := Int64(ReadLE32(Src + 4)) + ZSTD_SKIPPABLEHEADERSIZE;
    if Result > High(LongWord) then
      Exit(-ZSTD_ERROR_FRAMEPARAMETER_UNSUPPORTED);
    if Result > SrcSize then
      Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
    Exit;
  end;
  Result := GetFrameHeader(Header, Src, SrcSize, Format);
  if Result < 0 then
    Exit;
  if Result > 0 then
    Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
  P := Header.HeaderSize;
  Remaining := SrcSize - P;
  repeat
    Size := BlockHeader(Src + P, Remaining, BlockType, OrigSize, Last);
    if Size < 0 then
      Exit(Size);
    Inc(Size, ZSTD_BLOCKHEADERSIZE);
    if Size > Remaining then
      Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
    Inc(P, Size);
    Dec(Remaining, Size);
  until Last;
  if Header.ChecksumFlag then
  begin
    if Remaining < 4 then
      Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
    Inc(P, 4);
  end;
  Result := P;
end;

function DictId(Src: PByte; SrcSize: SizeUInt): LongWord;
begin
  if (SrcSize < 8) or (ReadLE32(Src) <> ZSTD_MAGIC_DICTIONARY) then
    Result := 0
  else
    Result := ReadLE32(Src + 4);
end;

{ ---- the bits of a stream, which is read from its end: BIT_DStream_t ---- }

type
  TBitReader = record
    Container: UInt64;
    { may become more than 64 for a corrupted stream }
    Consumed: LongWord;
    Ptr, Start: PByte;
  end;
  TBitStatus = (bsUnfinished, bsEndOfBuffer, bsCompleted, bsOverflow);

function InitBits(out Bits: TBitReader; Src: PByte; SrcSize: SizeUInt):
  Boolean;
var
  Last: Byte;
  I: SizeUInt;
begin
  Bits := Default(TBitReader);
  if SrcSize = 0 then
    Exit(False);
  Last := Src[SrcSize - 1];
  { endMark not present }
  if Last = 0 then
    Exit(False);
  Bits.Start := Src;
  if SrcSize >= 8 then
  begin
    Bits.Ptr := Src + SrcSize - 8;
    Bits.Container := ReadLE64(Bits.Ptr);
    Bits.Consumed := 8 - BsrByte(Last);
  end
  else
  begin
    Bits.Ptr := Src;
    for I := 0 to SrcSize - 1 do
      Bits.Container := Bits.Container or (UInt64(Src[I]) shl (8 * I));
    Bits.Consumed := 8 - BsrByte(Last) + (8 - SrcSize) * 8;
  end;
  Result := True;
end;

{ BIT_lookBits; Count may be 0 }
function LookBits(const Bits: TBitReader; Count: LongWord): UInt64; inline;
begin
  Result := ((Bits.Container shl (Bits.Consumed and 63)) shr 1) shr
    ((63 - Count) and 63);
end;

function ReadBits(var Bits: TBitReader; Count: LongWord): UInt64; inline;
begin
  Result := LookBits(Bits, Count);
  Inc(Bits.Consumed, Count);
end;

function ReloadBits(var Bits: TBitReader): TBitStatus;
var
  Count: SizeUInt;
begin
  if Bits.Consumed > 64 then
    Exit(bsOverflow);
  if Bits.Ptr >= Bits.Start + 8 then
  begin
    Dec(Bits.Ptr, Bits.Consumed shr 3);
    Bits.Consumed := Bits.Consumed and 7;
    Bits.Container := ReadLE64(Bits.Ptr);
    Exit(bsUnfinished);
  end;
  if Bits.Ptr = Bits.Start then
  begin
    if Bits.Consumed < 64 then
      Exit(bsEndOfBuffer);
    Exit(bsCompleted);
  end;
  Count := Bits.Consumed shr 3;
  Result := bsUnfinished;
  if Bits.Ptr - Count < Bits.Start then
  begin
    Count := Bits.Ptr - Bits.Start;
    Result := bsEndOfBuffer;
  end;
  Dec(Bits.Ptr, Count);
  Dec(Bits.Consumed, Count * 8);
  { the stream has at least 8 bytes here }
  Bits.Container := ReadLE64(Bits.Ptr);
end;

function EndOfBits(const Bits: TBitReader): Boolean; inline;
begin
  Result := (Bits.Ptr = Bits.Start) and (Bits.Consumed = 64);
end;

{ ---- FSE ---- }

type
  TNormalizedCounts = array[0..255] of SmallInt;

{ FSE_readNCount: the size of the header }
function ReadNCount(out Norm: TNormalizedCounts; var MaxSymbol: LongWord;
  out TableLog: LongWord; Src: PByte; SrcSize: SizeUInt): Int64;
var
  Small: array[0..7] of Byte;
  Ip, IEnd: PByte;
  NbBits, Remaining, Threshold, BitCount, Repeats, MaxCount: LongInt;
  Count: LongInt;
  BitStream, CharNum, MaxSV1: LongWord;
  Previous0: Boolean;

  procedure Advance;
  begin
    if (IEnd - Ip >= 7) or (Ip + (BitCount shr 3) <= IEnd - 4) then
    begin
      Inc(Ip, BitCount shr 3);
      BitCount := BitCount and 7;
    end
    else
    begin
      Dec(BitCount, 8 * (IEnd - 4 - Ip));
      BitCount := BitCount and 31;
      Ip := IEnd - 4;
    end;
    BitStream := ReadLE32(Ip) shr BitCount;
  end;

  function CountRepeats: LongInt;
  begin
    Result := BsfDWord((not BitStream) or $80000000) shr 1;
  end;

begin
  FillChar(Norm, SizeOf(Norm), 0);
  TableLog := 0;
  if SrcSize < 8 then
  begin
    { This function only works when SrcSize >= 8 }
    FillChar(Small, SizeOf(Small), 0);
    if SrcSize > 0 then
      Move(Src^, Small, SrcSize);
    Result := ReadNCount(Norm, MaxSymbol, TableLog, @Small, SizeOf(Small));
    if Result > Int64(SrcSize) then
      Result := -ZSTD_ERROR_CORRUPTION_DETECTED;
    Exit;
  end;
  Ip := Src;
  IEnd := Src + SrcSize;
  CharNum := 0;
  MaxSV1 := MaxSymbol + 1;
  Previous0 := False;
  BitStream := ReadLE32(Ip);
  NbBits := (BitStream and $F) + 5;
  if NbBits > 15 then
    Exit(-ZSTD_ERROR_TABLELOG_TOOLARGE);
  BitStream := BitStream shr 4;
  BitCount := 4;
  TableLog := NbBits;
  Remaining := (1 shl NbBits) + 1;
  Threshold := 1 shl NbBits;
  Inc(NbBits);
  repeat
    if Previous0 then
    begin
      { Count the number of repeats. Each time the 2-bit repeat code is 0b11
        there is another repeat. }
      Repeats := CountRepeats;
      while Repeats >= 12 do
      begin
        Inc(CharNum, 3 * 12);
        if IEnd - Ip >= 7 then
          Inc(Ip, 3)
        else
        begin
          Dec(BitCount, 8 * (IEnd - 7 - Ip));
          BitCount := BitCount and 31;
          Ip := IEnd - 4;
        end;
        BitStream := ReadLE32(Ip) shr BitCount;
        Repeats := CountRepeats;
      end;
      Inc(CharNum, 3 * Repeats);
      BitStream := BitStream shr (2 * Repeats);
      Inc(BitCount, 2 * Repeats);
      { Add the final repeat which isn't 0b11. }
      Inc(CharNum, BitStream and 3);
      Inc(BitCount, 2);
      { This is an error, which is found after the loop. }
      if CharNum >= MaxSV1 then
        Break;
      Advance;
    end;
    MaxCount := (2 * Threshold - 1) - Remaining;
    if LongInt(BitStream and LongWord(Threshold - 1)) < MaxCount then
    begin
      Count := BitStream and LongWord(Threshold - 1);
      Inc(BitCount, NbBits - 1);
    end
    else
    begin
      Count := BitStream and LongWord(2 * Threshold - 1);
      if Count >= Threshold then
        Dec(Count, MaxCount);
      Inc(BitCount, NbBits);
    end;
    Dec(Count); { extra accuracy }
    if Count >= 0 then
      Dec(Remaining, Count)
    else
      Inc(Remaining, Count);
    Norm[CharNum] := Count;
    Inc(CharNum);
    Previous0 := Count = 0;
    if Remaining < Threshold then
    begin
      if Remaining <= 1 then
        Break;
      NbBits := LongInt(BsrDWord(Remaining)) + 1;
      Threshold := 1 shl (NbBits - 1);
    end;
    if CharNum >= MaxSV1 then
      Break;
    Advance;
  until False;
  if Remaining <> 1 then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  { Only possible when there are too many zeros. }
  if CharNum > MaxSV1 then
    Exit(-ZSTD_ERROR_MAXSYMBOLVALUE_TOOSMALL);
  if BitCount > 32 then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  MaxSymbol := CharNum - 1;
  Inc(Ip, (BitCount + 7) shr 3);
  Result := Ip - Src;
end;

type
  { as in FSE_decode_t }
  TFseSymbol = record
    NextState: Word;
    Symbol, NbBits: Byte;
  end;
  TFseTable = array[0..511] of TFseSymbol;

{ FSE_buildDTable and the first part of ZSTD_buildFSETable. False if the
  counts do not fill the table. }
function BuildFse(out Table: TFseTable; const Norm: TNormalizedCounts;
  MaxSymbol, TableLog: LongWord): Boolean;
var
  SymbolNext: array[0..255] of Word;
  TableSize, HighThreshold, Mask, Step, Position, S, U, State: LongWord;
  I: Integer;
begin
  TableSize := LongWord(1) shl TableLog;
  HighThreshold := TableSize - 1;
  FillChar(Table, SizeOf(Table), 0);
  { Init, lay down lowprob symbols }
  for S := 0 to MaxSymbol do
    if Norm[S] = -1 then
    begin
      Table[HighThreshold].Symbol := S;
      Dec(HighThreshold);
      SymbolNext[S] := 1;
    end
    else
      SymbolNext[S] := Norm[S];
  { Spread symbols }
  Mask := TableSize - 1;
  Step := (TableSize shr 1) + (TableSize shr 3) + 3;
  Position := 0;
  for S := 0 to MaxSymbol do
    for I := 1 to Norm[S] do
    begin
      Table[Position].Symbol := S;
      repeat
        Position := (Position + Step) and Mask;
      until Position <= HighThreshold;
    end;
  { position must reach all cells once, otherwise the counts are wrong }
  if Position <> 0 then
    Exit(False);
  { Build Decoding table }
  for U := 0 to TableSize - 1 do
  begin
    S := Table[U].Symbol;
    State := SymbolNext[S];
    Inc(SymbolNext[S]);
    Table[U].NbBits := TableLog - BsrDWord(State);
    Table[U].NextState := (State shl Table[U].NbBits) - TableSize;
  end;
  Result := True;
end;

{ ZSTD_buildFSETable }
function BuildSeqTable(out Table: TSeqTable; const Norm: TNormalizedCounts;
  MaxSymbol, TableLog: LongWord; BaseValue: PLongWord; AddBits: PByte):
  Boolean;
var
  Fse: TFseTable;
  U: LongWord;
begin
  Result := BuildFse(Fse, Norm, MaxSymbol, TableLog);
  Table.TableLog := TableLog;
  for U := 0 to (LongWord(1) shl TableLog) - 1 do
  begin
    Table.Symbols[U].NextState := Fse[U].NextState;
    Table.Symbols[U].NbBits := Fse[U].NbBits;
    Table.Symbols[U].AddBits := AddBits[Fse[U].Symbol];
    Table.Symbols[U].BaseValue := BaseValue[Fse[U].Symbol];
  end;
end;

{ ---- Huffman ---- }

type
  THuffmanWeights = array[0..255] of Byte;

{ FSE_decompress_wksp: the number of weights, at most 255 }
function DecompressWeights(out Weights: THuffmanWeights; Src: PByte;
  SrcSize: SizeUInt): Int64;
var
  Norm: TNormalizedCounts;
  MaxSymbol, TableLog: LongWord;
  Table: TFseTable;
  Bits: TBitReader;
  State: array[0..1] of LongWord;
  N: Integer;
  Which: Integer;

  procedure Decode;
  begin
    Weights[N] := Table[State[Which]].Symbol;
    Inc(N);
    State[Which] := Table[State[Which]].NextState +
      ReadBits(Bits, Table[State[Which]].NbBits);
    Which := 1 - Which;
  end;

begin
  FillChar(Weights, SizeOf(Weights), 0);
  MaxSymbol := 255;
  Result := ReadNCount(Norm, MaxSymbol, TableLog, Src, SrcSize);
  if Result < 0 then
    Exit;
  if TableLog > 6 then
    Exit(-ZSTD_ERROR_TABLELOG_TOOLARGE);
  if not BuildFse(Table, Norm, MaxSymbol, TableLog) then
    Exit(-ZSTD_ERROR_GENERIC);
  if not InitBits(Bits, Src + Result, SrcSize - SizeUInt(Result)) then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  State[0] := ReadBits(Bits, TableLog);
  State[1] := ReadBits(Bits, TableLog);
  if ReloadBits(Bits) = bsOverflow then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  N := 0;
  Which := 0;
  repeat
    if N > 255 - 2 then
      Exit(-ZSTD_ERROR_DSTSIZE_TOOSMALL);
    Decode;
    if ReloadBits(Bits) = bsOverflow then
    begin
      Decode;
      Break;
    end;
  until False;
  Result := N;
end;

{ HUF_readStats and HUF_readDTableX1: the size of the description }
function ReadHuffmanTable(var Table: THuffmanTable; Src: PByte;
  SrcSize: SizeUInt): Int64;
var
  Weights: THuffmanWeights;
  RankCount: array[0..HUF_TABLELOG_MAX] of LongWord;
  RankStart: array[0..HUF_TABLELOG_MAX + 1] of LongWord;
  ISize, WeightTotal, Rest, Start, Count, I: LongWord;
  OSize: Int64;
  TableLog, N, W: Integer;
  Entry: Word;
begin
  if SrcSize = 0 then
    Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
  ISize := Src[0];
  if ISize >= 128 then
  begin
    { special header: the weights as they are }
    OSize := ISize - 127;
    ISize := (OSize + 1) div 2;
    if ISize + 1 > SrcSize then
      Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
    FillChar(Weights, SizeOf(Weights), 0);
    for N := 0 to ISize - 1 do
    begin
      Weights[2 * N] := Src[1 + N] shr 4;
      Weights[2 * N + 1] := Src[1 + N] and 15;
    end;
  end
  else
  begin
    { header compressed with FSE (normal case) }
    if ISize + 1 > SrcSize then
      Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
    OSize := DecompressWeights(Weights, Src + 1, ISize);
    if OSize < 0 then
      Exit(OSize);
  end;
  { collect weight stats }
  FillChar(RankCount, SizeOf(RankCount), 0);
  WeightTotal := 0;
  for N := 0 to OSize - 1 do
  begin
    if Weights[N] > HUF_TABLELOG_MAX then
      Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
    Inc(RankCount[Weights[N]]);
    Inc(WeightTotal, (LongWord(1) shl Weights[N]) shr 1);
  end;
  if WeightTotal = 0 then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  { get last non-null symbol weight (implied, total must be 2^n) }
  TableLog := BsrDWord(WeightTotal) + 1;
  if TableLog > HUF_TABLELOG_MAX then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  Rest := (LongWord(1) shl TableLog) - WeightTotal;
  W := BsrDWord(Rest) + 1;
  { last value must be a clean power of 2 }
  if LongWord(1) shl (W - 1) <> Rest then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  Weights[OSize] := W;
  Inc(RankCount[W]);
  { by construction : at least 2 elts of rank 1, must be even }
  if (RankCount[1] < 2) or Odd(RankCount[1]) then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  { fill the table }
  Table.TableLog := TableLog;
  Start := 0;
  RankStart[0] := 0;
  for W := 1 to TableLog do
  begin
    RankStart[W] := Start;
    Inc(Start, RankCount[W] shl (W - 1));
  end;
  for N := 0 to OSize do
  begin
    W := Weights[N];
    if W = 0 then
      Continue;
    Count := LongWord(1) shl (W - 1);
    Entry := (N shl 8) or (TableLog + 1 - W);
    Start := RankStart[W];
    for I := Start to Start + Count - 1 do
      Table.Entries[I] := Entry;
    Inc(RankStart[W], Count);
  end;
  Result := ISize + 1;
end;

{ HUF_decompress1X1_usingDTable: one stream }
function DecodeHuffman(Dst: PByte; DstSize: SizeUInt; Src: PByte;
  SrcSize: SizeUInt; const Table: THuffmanTable): Boolean;
var
  Bits: TBitReader;
  P, PEnd: PByte;
  Shift, Entry: LongWord;
  Value: UInt64;
  Used: LongWord;
  Entries: PWord;
begin
  if not InitBits(Bits, Src, SrcSize) then
    Exit(False);
  Shift := 64 - Table.TableLog;
  Entries := @Table.Entries[0];
  P := Dst;
  PEnd := Dst + DstSize;
  { four symbols have at most 48 bits, and after loading there are 57 }
  while (PEnd - P >= 4) and (ReloadBits(Bits) = bsUnfinished) do
  begin
    Used := Bits.Consumed;
    Value := Bits.Container shl Used;
    Entry := Entries[Value shr Shift];
    P[0] := Entry shr 8;
    Value := Value shl (Entry and $FF);
    Inc(Used, Entry and $FF);
    Entry := Entries[Value shr Shift];
    P[1] := Entry shr 8;
    Value := Value shl (Entry and $FF);
    Inc(Used, Entry and $FF);
    Entry := Entries[Value shr Shift];
    P[2] := Entry shr 8;
    Value := Value shl (Entry and $FF);
    Inc(Used, Entry and $FF);
    Entry := Entries[Value shr Shift];
    P[3] := Entry shr 8;
    Inc(Used, Entry and $FF);
    Bits.Consumed := Used;
    Inc(P, 4);
  end;
  while P < PEnd do
  begin
    ReloadBits(Bits);
    Entry := Entries[(Bits.Container shl (Bits.Consumed and 63)) shr Shift];
    P^ := Entry shr 8;
    Inc(Bits.Consumed, Entry and $FF);
    Inc(P);
    { data is missing: do not go on until Consumed is out of range }
    if Bits.Consumed > 64 then
      Exit(False);
  end;
  ReloadBits(Bits);
  Result := EndOfBits(Bits);
end;

{ HUF_decompress4X1_usingDTable }
function DecodeHuffman4(Dst: PByte; DstSize: SizeUInt; Src: PByte;
  SrcSize: SizeUInt; const Table: THuffmanTable): Boolean;
var
  Length1, Length2, Length3, Used, Segment: SizeUInt;
begin
  { strict minimum : jump table + 1 byte per stream }
  if (SrcSize < 10) or (DstSize < 6) then
    Exit(False);
  Length1 := ReadLE16(Src);
  Length2 := ReadLE16(Src + 2);
  Length3 := ReadLE16(Src + 4);
  Used := Length1 + Length2 + Length3 + 6;
  Segment := (DstSize + 3) div 4;
  if (Used > SrcSize) or (3 * Segment > DstSize) then
    Exit(False);
  Inc(Src, 6);
  Result :=
    DecodeHuffman(Dst, Segment, Src, Length1, Table) and
    DecodeHuffman(Dst + Segment, Segment, Src + Length1, Length2, Table) and
    DecodeHuffman(Dst + 2 * Segment, Segment, Src + Length1 + Length2,
      Length3, Table) and
    DecodeHuffman(Dst + 3 * Segment, DstSize - 3 * Segment,
      Src + Length1 + Length2 + Length3, SrcSize - Used, Table);
end;

{ ---- the dictionary ---- }

{ ZSTD_loadDEntropy: the size of the header with the tables }
function LoadEntropy(var Entropy: TEntropyTables; Dict: PByte;
  DictSize: SizeUInt): Int64;
var
  P, PEnd: PByte;

  function LoadTable(out Table: TSeqTable; MaxValue, MaxLog: LongWord;
    BaseValue: PLongWord; AddBits: PByte): Boolean;
  var
    Norm: TNormalizedCounts;
    MaxSymbol, TableLog: LongWord;
    Size: Int64;
  begin
    MaxSymbol := MaxValue;
    Size := ReadNCount(Norm, MaxSymbol, TableLog, P, PEnd - P);
    Result := (Size >= 0) and (MaxSymbol <= MaxValue) and
      (TableLog <= MaxLog) and
      BuildSeqTable(Table, Norm, MaxSymbol, TableLog, BaseValue, AddBits);
    if Result then
      Inc(P, Size);
  end;

var
  Size: Int64;
  Rep: LongWord;
  ContentSize: SizeUInt;
  I: Integer;
begin
  Result := -ZSTD_ERROR_DICTIONARY_CORRUPTED;
  if DictSize <= 8 then
    Exit;
  { skip header = magic + dictID }
  P := Dict + 8;
  PEnd := Dict + DictSize;
  Size := ReadHuffmanTable(Entropy.Huf, P, PEnd - P);
  if Size < 0 then
    Exit;
  Inc(P, Size);
  if not LoadTable(Entropy.OFs, MaxOff, OffFSELog, @OF_BASE, @OF_BITS) then
    Exit;
  if not LoadTable(Entropy.ML, MaxML, MLFSELog, @ML_BASE, @ML_BITS) then
    Exit;
  if not LoadTable(Entropy.LL, MaxLL, LLFSELog, @LL_BASE, @LL_BITS) then
    Exit;
  if PEnd - P < 12 then
    Exit;
  ContentSize := PEnd - P - 12;
  for I := 0 to 2 do
  begin
    Rep := ReadLE32(P);
    Inc(P, 4);
    if (Rep = 0) or (Rep > ContentSize) then
      Exit;
    Entropy.Rep[I] := Rep;
  end;
  Result := P - Dict;
end;

constructor TZstdDecoderDict.Create(const AContent: TByteArray;
  ContentType: Integer);
begin
  inherited Create;
  FContent := System.Copy(AContent);
  if ContentType = ZSTD_DCT_RAWCONTENT then
    Exit;
  if (Length(FContent) < 8) or
    (ReadLE32(@FContent[0]) <> ZSTD_MAGIC_DICTIONARY) then
  begin
    { only accept specified dictionaries, or pure content mode }
    if ContentType = ZSTD_DCT_FULLDICT then
      FError := ZSTD_ERROR_DICTIONARY_CORRUPTED;
    Exit;
  end;
  FDictId := ReadLE32(@FContent[4]);
  if LoadEntropy(FEntropy, @FContent[0], Length(FContent)) < 0 then
    FError := ZSTD_ERROR_DICTIONARY_CORRUPTED
  else
    FEntropyPresent := True;
end;

{ ---- the decoder ---- }

constructor TZstdDecoder.Create;
begin
  inherited Create;
  SetLength(FLitBuffer, ZSTD_BLOCKSIZE_MAX + WILDCOPY_OVERLENGTH);
  FMaxWindowSize := ZSTD_MAXWINDOWSIZE_DEFAULT;
  FFormat := ZSTD_F_ZSTD1;
end;

procedure TZstdDecoder.ResetSession;
begin
  FStreamStage := ssInit;
  FNoForwardProgress := 0;
end;

function TZstdDecoder.MemorySize: SizeUInt;
begin
  Result := SizeUInt(InstanceSize) + SizeUInt(Length(FLitBuffer)) +
    SizeUInt(Length(FInBuff)) + SizeUInt(Length(FOutBuff));
end;

procedure TZstdDecoder.CheckContinuity(Dst: PByte; DstSize: SizeUInt);
begin
  { not contiguous }
  if (Dst <> FPreviousDstEnd) and (DstSize > 0) then
  begin
    FDictEnd := FPreviousDstEnd;
    FVirtualStart := Dst - (FPreviousDstEnd - FPrefixStart);
    FPrefixStart := Dst;
    FPreviousDstEnd := Dst;
  end;
end;

{ ZSTD_decompressBegin_usingDDict }
procedure TZstdDecoder.BeginFrame;
begin
  FExpected := StartingInputLength(FFormat);
  FStage := dsGetFrameHeaderSize;
  FDecodedSize := 0;
  FPreviousDstEnd := nil;
  FPrefixStart := nil;
  FVirtualStart := nil;
  FDictEnd := nil;
  FLitEntropy := False;
  FFseEntropy := False;
  FDictId := 0;
  FEntropy.Rep[0] := 1;
  FEntropy.Rep[1] := 4;
  FEntropy.Rep[2] := 8;
  FLLPtr := @FEntropy.LL;
  FMLPtr := @FEntropy.ML;
  FOFPtr := @FEntropy.OFs;
  FHufPtr := @FEntropy.Huf;
  if FDictionary = nil then
    Exit;
  { ZSTD_copyDDictParameters }
  FDictId := FDictionary.FDictId;
  if FDictionary.FContent <> nil then
  begin
    FPrefixStart := @FDictionary.FContent[0];
    FVirtualStart := FPrefixStart;
    FDictEnd := FPrefixStart + Length(FDictionary.FContent);
    FPreviousDstEnd := FDictEnd;
  end;
  if FDictionary.FEntropyPresent then
  begin
    FLitEntropy := True;
    FFseEntropy := True;
    FLLPtr := @FDictionary.FEntropy.LL;
    FMLPtr := @FDictionary.FEntropy.ML;
    FOFPtr := @FDictionary.FEntropy.OFs;
    FHufPtr := @FDictionary.FEntropy.Huf;
    FEntropy.Rep := FDictionary.FEntropy.Rep;
  end;
end;

function TZstdDecoder.DecodeFrameHeader(Src: PByte; HeaderSize: SizeUInt):
  Int64;
begin
  Result := GetFrameHeader(FHeader, Src, HeaderSize, FFormat);
  if Result < 0 then
    Exit;
  if Result > 0 then
    Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
  if (FHeader.DictId <> 0) and (FDictId <> FHeader.DictId) then
    Exit(-ZSTD_ERROR_DICTIONARY_WRONG);
  FValidateChecksum := FHeader.ChecksumFlag;
  if FValidateChecksum then
    XxHash64Reset(FHash);
end;

{ ZSTD_decodeLiteralsBlock: the size of the literals section }
function TZstdDecoder.DecodeLiterals(Src: PByte; SrcSize,
  DstSize: SizeUInt): Int64;
var
  EncType, SizeCode: Integer;
  HeaderSize, LitSize, LitCSize: SizeUInt;
  Lhc: LongWord;
  SingleStream, Success: Boolean;
  Size: Int64;

  { the size of literals that are raw or one repeated byte }
  procedure PlainSize;
  begin
    case SizeCode of
      1:
        begin
          HeaderSize := 2;
          LitSize := ReadLE16(Src) shr 4;
        end;
      3:
        begin
          HeaderSize := 3;
          if SrcSize >= 3 then
            LitSize := ReadLE24(Src) shr 4;
        end;
    else
      HeaderSize := 1;
      LitSize := Src[0] shr 3;
    end;
  end;

  function CheckSize: Int64;
  begin
    if (LitSize > 0) and (DstSize = 0) then
      Result := -ZSTD_ERROR_DSTSIZE_TOOSMALL
    else if LitSize > FHeader.BlockSizeMax then
      Result := -ZSTD_ERROR_CORRUPTION_DETECTED
    else if DstSize < LitSize then
      Result := -ZSTD_ERROR_DSTSIZE_TOOSMALL
    else
      Result := 0;
  end;

begin
  if SrcSize < 2 then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  EncType := Src[0] and 3;
  SizeCode := (Src[0] shr 2) and 3;
  LitSize := 0;
  case EncType of
    SET_REPEAT, SET_COMPRESSED:
      begin
        if (EncType = SET_REPEAT) and not FLitEntropy then
          Exit(-ZSTD_ERROR_DICTIONARY_CORRUPTED);
        if SrcSize < 5 then
          Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
        Lhc := ReadLE32(Src);
        SingleStream := SizeCode = 0;
        case SizeCode of
          2:
            begin
              { 2 - 2 - 14 - 14 }
              HeaderSize := 4;
              LitSize := (Lhc shr 4) and $3FFF;
              LitCSize := Lhc shr 18;
            end;
          3:
            begin
              { 2 - 2 - 18 - 18 }
              HeaderSize := 5;
              LitSize := (Lhc shr 4) and $3FFFF;
              LitCSize := (Lhc shr 22) + (SizeUInt(Src[4]) shl 10);
            end;
        else
          { 2 - 2 - 10 - 10 }
          HeaderSize := 3;
          LitSize := (Lhc shr 4) and $3FF;
          LitCSize := (Lhc shr 14) and $3FF;
        end;
        if (LitSize > 0) and (DstSize = 0) then
          Exit(-ZSTD_ERROR_DSTSIZE_TOOSMALL);
        if LitSize > FHeader.BlockSizeMax then
          Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
        if not SingleStream and (LitSize < 6) then
          Exit(-ZSTD_ERROR_LITERALS_HEADERWRONG);
        if LitCSize + HeaderSize > SrcSize then
          Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
        if DstSize < LitSize then
          Exit(-ZSTD_ERROR_DSTSIZE_TOOSMALL);
        Result := LitCSize + HeaderSize;
        Inc(Src, HeaderSize);
        if EncType = SET_COMPRESSED then
        begin
          FHufPtr := @FEntropy.Huf;
          Size := ReadHuffmanTable(FEntropy.Huf, Src, LitCSize);
          if (Size < 0) or (SizeUInt(Size) >= LitCSize) then
            Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
          Inc(Src, Size);
          Dec(LitCSize, Size);
        end;
        if SingleStream then
          Success := DecodeHuffman(@FLitBuffer[0], LitSize, Src, LitCSize,
            FHufPtr^)
        else
          Success := DecodeHuffman4(@FLitBuffer[0], LitSize, Src, LitCSize,
            FHufPtr^);
        if not Success then
          Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
        FLitPtr := @FLitBuffer[0];
        FLitSize := LitSize;
        FLitEntropy := True;
      end;
    SET_BASIC:
      begin
        PlainSize;
        if SrcSize < HeaderSize then
          Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
        Result := CheckSize;
        if Result < 0 then
          Exit;
        if HeaderSize + LitSize > SrcSize then
          Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
        FLitSize := LitSize;
        if HeaderSize + LitSize + WILDCOPY_OVERLENGTH > SrcSize then
        begin
          { risk reading beyond src buffer with wildcopy }
          Move(Src[HeaderSize], FLitBuffer[0], LitSize);
          FLitPtr := @FLitBuffer[0];
        end
        else
          { direct reference into compressed stream }
          FLitPtr := Src + HeaderSize;
        Result := HeaderSize + LitSize;
      end;
  else
    PlainSize;
    if SrcSize < HeaderSize + 1 then
      Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
    Result := CheckSize;
    if Result < 0 then
      Exit;
    FillChar(FLitBuffer[0], LitSize, Src[HeaderSize]);
    FLitPtr := @FLitBuffer[0];
    FLitSize := LitSize;
    Result := HeaderSize + 1;
  end;
end;

{ ZSTD_decodeSeqHeaders: the size of the headers }
function TZstdDecoder.DecodeSeqHeaders(Src: PByte; SrcSize: SizeUInt;
  out NbSeq: Integer): Int64;
var
  P, PEnd: PByte;

  { ZSTD_buildSeqTable }
  function Build(var Table: TSeqTable; var TablePtr: PSeqTable;
    EncType: Integer; MaxValue, MaxLog: LongWord; BaseValue: PLongWord;
    AddBits: PByte; Default: PSeqTable): Boolean;
  var
    Norm: TNormalizedCounts;
    MaxSymbol, TableLog: LongWord;
    Size: Int64;
  begin
    Result := False;
    case EncType of
      SET_RLE:
        begin
          if (P >= PEnd) or (P^ > MaxValue) then
            Exit;
          Table.TableLog := 0;
          Table.Symbols[0].NextState := 0;
          Table.Symbols[0].NbBits := 0;
          Table.Symbols[0].AddBits := AddBits[P^];
          Table.Symbols[0].BaseValue := BaseValue[P^];
          TablePtr := @Table;
          Inc(P);
        end;
      SET_BASIC: TablePtr := Default;
      SET_REPEAT:
        if not FFseEntropy then
          Exit;
    else
      MaxSymbol := MaxValue;
      Size := ReadNCount(Norm, MaxSymbol, TableLog, P, PEnd - P);
      if (Size < 0) or (TableLog > MaxLog) or not BuildSeqTable(Table, Norm,
        MaxSymbol, TableLog, BaseValue, AddBits) then
        Exit;
      TablePtr := @Table;
      Inc(P, Size);
    end;
    Result := True;
  end;

var
  Types: Byte;
begin
  NbSeq := 0;
  if SrcSize < 1 then
    Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
  P := Src;
  PEnd := Src + SrcSize;
  NbSeq := P^;
  Inc(P);
  if NbSeq > $7F then
    if NbSeq = $FF then
    begin
      if PEnd - P < 2 then
        Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
      NbSeq := ReadLE16(P) + LONGNBSEQ;
      Inc(P, 2);
    end
    else
    begin
      if P >= PEnd then
        Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
      NbSeq := ((NbSeq - $80) shl 8) + P^;
      Inc(P);
    end;
  if NbSeq = 0 then
  begin
    { No sequence : section ends immediately }
    if P <> PEnd then
      Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
    Exit(P - Src);
  end;
  { FSE table descriptors }
  if P >= PEnd then
    Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
  Types := P^;
  Inc(P);
  { The last field, Reserved, must be all-zeroes. }
  if Types and 3 <> 0 then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  if not Build(FEntropy.LL, FLLPtr, Types shr 6, MaxLL, LLFSELog, @LL_BASE,
    @LL_BITS, @LLDefaultTable) then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  if not Build(FEntropy.OFs, FOFPtr, (Types shr 4) and 3, MaxOff, OffFSELog,
    @OF_BASE, @OF_BITS, @OFDefaultTable) then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  if not Build(FEntropy.ML, FMLPtr, (Types shr 2) and 3, MaxML, MLFSELog,
    @ML_BASE, @ML_BITS, @MLDefaultTable) then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  Result := P - Src;
end;

{ Copies Count bytes, 16 at once: up to 15 more are written. Src may be
  less than Dst, but then by at least 16. }
procedure WildCopy(Dst, Src: PByte; Count: SizeInt); inline;
begin
  repeat
    unaligned(PQWord(Dst)^) := unaligned(PQWord(Src)^);
    unaligned(PQWord(Dst + 8)^) := unaligned(PQWord(Src + 8)^);
    Inc(Dst, 16);
    Inc(Src, 16);
    Dec(Count, 16);
  until Count <= 0;
end;

{ ZSTD_decodeSequence, ZSTD_execSequence and what is around them: the size
  of the block }
function TZstdDecoder.DecompressSequences(Dst: PByte; DstSize: SizeUInt;
  Src: PByte; SrcSize: SizeUInt; NbSeq: Integer): Int64;
var
  Bits: TBitReader;
  Op, OEnd, LitPtr, Match: PByte;
  LitLeft, LitLength, MatchLength, Offset, Part, I: SizeUInt;
  Rep0, Rep1, Rep2, Temp: SizeUInt;
  StateLL, StateML, StateOF: SizeUInt;
  LL, ML, OFs: PSeqSymbol;
  LLSymbols, MLSymbols, OFSymbols: PSeqSymbol;
begin
  Op := Dst;
  OEnd := Dst + DstSize;
  LitPtr := FLitPtr;
  LitLeft := FLitSize;
  if NbSeq > 0 then
  begin
    FFseEntropy := True;
    Rep0 := FEntropy.Rep[0];
    Rep1 := FEntropy.Rep[1];
    Rep2 := FEntropy.Rep[2];
    if not InitBits(Bits, Src, SrcSize) then
      Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
    LLSymbols := @FLLPtr^.Symbols[0];
    MLSymbols := @FMLPtr^.Symbols[0];
    OFSymbols := @FOFPtr^.Symbols[0];
    StateLL := ReadBits(Bits, FLLPtr^.TableLog);
    ReloadBits(Bits);
    StateOF := ReadBits(Bits, FOFPtr^.TableLog);
    ReloadBits(Bits);
    StateML := ReadBits(Bits, FMLPtr^.TableLog);
    ReloadBits(Bits);
    repeat
      { decode the sequence }
      LL := LLSymbols + StateLL;
      ML := MLSymbols + StateML;
      OFs := OFSymbols + StateOF;
      if OFs^.AddBits > 1 then
      begin
        Offset := OFs^.BaseValue + ReadBits(Bits, OFs^.AddBits);
        Rep2 := Rep1;
        Rep1 := Rep0;
        Rep0 := Offset;
      end
      else if OFs^.AddBits = 0 then
      begin
        if LL^.BaseValue = 0 then
        begin
          Offset := Rep1;
          Rep1 := Rep0;
          Rep0 := Offset;
        end
        else
          Offset := Rep0;
      end
      else
      begin
        Offset := OFs^.BaseValue + SizeUInt(Ord(LL^.BaseValue = 0)) +
          ReadBits(Bits, 1);
        case Offset of
          1: Temp := Rep1;
          2: Temp := Rep2;
        else
          Temp := Rep0 - 1;
        end;
        { 0 is not valid: input corrupted => force offset to -1 =>
          corruption detected below }
        if Temp = 0 then
          Dec(Temp);
        if Offset <> 1 then
          Rep2 := Rep1;
        Rep1 := Rep0;
        Rep0 := Temp;
        Offset := Temp;
      end;
      MatchLength := ML^.BaseValue + ReadBits(Bits, ML^.AddBits);
      if LL^.AddBits + ML^.AddBits + OFs^.AddBits >= 57 - (LLFSELog +
        MLFSELog + OffFSELog) then
        ReloadBits(Bits);
      LitLength := LL^.BaseValue + ReadBits(Bits, LL^.AddBits);
      { Don't update FSE state for last sequence. }
      if NbSeq > 1 then
      begin
        StateLL := LL^.NextState + ReadBits(Bits, LL^.NbBits);
        StateML := ML^.NextState + ReadBits(Bits, ML^.NbBits);
        StateOF := OFs^.NextState + ReadBits(Bits, OFs^.NbBits);
        ReloadBits(Bits);
      end;
      { and execute it }
      if LitLength + MatchLength > SizeUInt(OEnd - Op) then
        Exit(-ZSTD_ERROR_DSTSIZE_TOOSMALL);
      if LitLength > LitLeft then
        Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
      if LitLength > 0 then
      begin
        { there is always room to read 32 bytes after the literals }
        if SizeUInt(OEnd - Op) >= LitLength + 16 then
          WildCopy(Op, LitPtr, LitLength)
        else
          Move(LitPtr^, Op^, LitLength);
        Inc(Op, LitLength);
        Inc(LitPtr, LitLength);
        Dec(LitLeft, LitLength);
      end;
      if Offset > SizeUInt(Op - FPrefixStart) then
      begin
        { offset beyond prefix -> go into extDict }
        if Offset > SizeUInt(Op - FVirtualStart) then
          Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
        { the bytes that are to be copied from the end of extDict }
        Part := Offset - SizeUInt(Op - FPrefixStart);
        Match := FDictEnd - Part;
        if MatchLength <= Part then
        begin
          Move(Match^, Op^, MatchLength);
          Inc(Op, MatchLength);
          MatchLength := 0;
        end
        else
        begin
          { span extDict & currentPrefixSegment }
          Move(Match^, Op^, Part);
          Inc(Op, Part);
          Dec(MatchLength, Part);
          Match := FPrefixStart;
          { Offset stays the distance of Op and Match }
        end;
      end
      else
        Match := Op - Offset;
      if MatchLength > 0 then
      begin
        if (Offset >= 16) and (SizeUInt(OEnd - Op) >= MatchLength + 16) then
          WildCopy(Op, Match, MatchLength)
        else if Offset = 1 then
          FillChar(Op^, MatchLength, Match^)
        else if Offset >= MatchLength then
          Move(Match^, Op^, MatchLength)
        else
          for I := 0 to MatchLength - 1 do
            Op[I] := Match[I];
        Inc(Op, MatchLength);
      end;
      Dec(NbSeq);
    until NbSeq = 0;
    { check if reached exact end }
    ReloadBits(Bits);
    if not EndOfBits(Bits) then
      Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
    { save reps for next block }
    FEntropy.Rep[0] := LongWord(Rep0);
    FEntropy.Rep[1] := LongWord(Rep1);
    FEntropy.Rep[2] := LongWord(Rep2);
  end;
  { last literal segment }
  if LitLeft > SizeUInt(OEnd - Op) then
    Exit(-ZSTD_ERROR_DSTSIZE_TOOSMALL);
  if LitLeft > 0 then
    Move(LitPtr^, Op^, LitLeft);
  Result := Int64(Op - Dst) + Int64(LitLeft);
end;

{ ZSTD_decompressBlock_internal }
function TZstdDecoder.DecompressBlock(Dst: PByte; DstSize: SizeUInt;
  Src: PByte; SrcSize: SizeUInt): Int64;
var
  NbSeq: Integer;
begin
  if SrcSize > FHeader.BlockSizeMax then
    Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
  Result := DecodeLiterals(Src, SrcSize, DstSize);
  if Result < 0 then
    Exit;
  Inc(Src, Result);
  Dec(SrcSize, Result);
  Result := DecodeSeqHeaders(Src, SrcSize, NbSeq);
  if Result < 0 then
    Exit;
  if (DstSize = 0) and (NbSeq > 0) then
    Exit(-ZSTD_ERROR_DSTSIZE_TOOSMALL);
  Result := DecompressSequences(Dst, DstSize, Src + Result,
    SrcSize - SizeUInt(Result), NbSeq);
end;

{ The part that ZSTD_decompressFrame and ZSTD_decompressContinue share }
function TZstdDecoder.DecompressOneBlock(BlockType: Integer;
  RleSize: LongWord; Dst: PByte; DstSize: SizeUInt; Src: PByte;
  SrcSize: SizeUInt): Int64;
begin
  case BlockType of
    BT_COMPRESSED: Result := DecompressBlock(Dst, DstSize, Src, SrcSize);
    BT_RAW:
      begin
        if SrcSize > DstSize then
          Exit(-ZSTD_ERROR_DSTSIZE_TOOSMALL);
        if SrcSize > 0 then
          Move(Src^, Dst^, SrcSize);
        Result := SrcSize;
      end;
    BT_RLE:
      begin
        if RleSize > DstSize then
          Exit(-ZSTD_ERROR_DSTSIZE_TOOSMALL);
        if RleSize > 0 then
          FillChar(Dst^, RleSize, Src^);
        Result := RleSize;
      end;
  else
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  end;
  if Result < 0 then
    Exit;
  if Result > FHeader.BlockSizeMax then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  if FValidateChecksum then
    XxHash64Update(FHash, Dst, Result);
end;

{ ZSTD_decompressFrame: all of a frame at once }
function TZstdDecoder.DecompressFrame(Dst: PByte; DstSize: SizeUInt;
  Src: PByte; SrcSize: SizeUInt): Int64;
var
  Op: PByte;
  Size: Int64;
  BlockType: Integer;
  OrigSize: LongWord;
  Last: Boolean;
begin
  Op := Dst;
  if SrcSize < 6 - 4 * SizeUInt(FFormat) + ZSTD_BLOCKHEADERSIZE then
    Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
  Size := FrameHeaderSize(Src, SrcSize, FFormat);
  if SrcSize < SizeUInt(Size) + ZSTD_BLOCKHEADERSIZE then
    Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
  Result := DecodeFrameHeader(Src, Size);
  if Result < 0 then
    Exit;
  Inc(Src, Size);
  Dec(SrcSize, Size);
  repeat
    Size := BlockHeader(Src, SrcSize, BlockType, OrigSize, Last);
    if Size < 0 then
      Exit(Size);
    Inc(Src, ZSTD_BLOCKHEADERSIZE);
    Dec(SrcSize, ZSTD_BLOCKHEADERSIZE);
    if Size > SrcSize then
      Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
    Result := DecompressOneBlock(BlockType, OrigSize, Op,
      DstSize - SizeUInt(Op - Dst), Src, Size);
    if Result < 0 then
      Exit;
    Inc(Op, Result);
    Inc(Src, Size);
    Dec(SrcSize, Size);
  until Last;
  Result := Op - Dst;
  if (FHeader.FrameContentSize <> ZSTD_CONTENTSIZE_UNKNOWN) and
    (UInt64(Result) <> FHeader.FrameContentSize) then
    Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
  if FHeader.ChecksumFlag then
  begin
    if SrcSize < 4 then
      Exit(-ZSTD_ERROR_CHECKSUM_WRONG);
    if ReadLE32(Src) <> LongWord(XxHash64Digest(FHash)) then
      Exit(-ZSTD_ERROR_CHECKSUM_WRONG);
  end;
end;

{ ZSTD_nextSrcSizeToDecompressWithInputSize: of a raw block any part can be
  taken }
function TZstdDecoder.NextSrcSize(InputSize: SizeUInt): SizeUInt;
begin
  Result := FExpected;
  if (FStage in [dsDecompressBlock, dsDecompressLastBlock]) and
    (FBlockType = BT_RAW) then
  begin
    if InputSize < Result then
      Result := InputSize;
    if Result < 1 then
      Result := 1;
  end;
end;

{ ZSTD_decompressContinue: the next part of a frame. The header is read by
  Stream. }
function TZstdDecoder.DecompressContinue(Dst: PByte; DstSize: SizeUInt;
  Src: PByte; SrcSize: SizeUInt): Int64;
var
  Last: Boolean;

  { the end of the last block }
  function EndOfBlocks: Int64;
  begin
    if (FHeader.FrameContentSize <> ZSTD_CONTENTSIZE_UNKNOWN) and
      (FDecodedSize <> FHeader.FrameContentSize) then
      Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
    if FHeader.ChecksumFlag then
    begin
      { another round for frame checksum }
      FExpected := 4;
      FStage := dsCheckChecksum;
    end
    else
    begin
      FExpected := 0;
      FStage := dsGetFrameHeaderSize;
    end;
    Result := 0;
  end;

begin
  CheckContinuity(Dst, DstSize);
  case FStage of
    dsDecodeBlockHeader:
      begin
        Result := BlockHeader(Src, SrcSize, FBlockType, FRleSize, Last);
        if Result < 0 then
          Exit;
        if Result > FHeader.BlockSizeMax then
          Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
        FExpected := Result;
        if Result > 0 then
        begin
          if Last then
            FStage := dsDecompressLastBlock
          else
            FStage := dsDecompressBlock;
          Exit(0);
        end;
        { Only raw blocks can have an empty payload }
        if FBlockType <> BT_RAW then
          Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
        if Last then
          Exit(EndOfBlocks);
        { jump to next header }
        FExpected := ZSTD_BLOCKHEADERSIZE;
      end;
    dsDecompressBlock, dsDecompressLastBlock:
      begin
        Result := DecompressOneBlock(FBlockType, FRleSize, Dst, DstSize,
          Src, SrcSize);
        if FBlockType = BT_RAW then
        begin
          if Result < 0 then
            Exit;
          Dec(FExpected, Result);
        end
        else
          FExpected := 0;
        if Result < 0 then
          Exit;
        Inc(FDecodedSize, Result);
        if Result > 0 then
          FPreviousDstEnd := Dst + Result;
        { Stay on the same stage until we are finished streaming the
          block. }
        if FExpected > 0 then
          Exit;
        if FStage = dsDecompressLastBlock then
        begin
          if EndOfBlocks < 0 then
            Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
        end
        else
        begin
          FStage := dsDecodeBlockHeader;
          FExpected := ZSTD_BLOCKHEADERSIZE;
        end;
      end;
    dsCheckChecksum:
      begin
        if FValidateChecksum and
          (ReadLE32(Src) <> LongWord(XxHash64Digest(FHash))) then
          Exit(-ZSTD_ERROR_CHECKSUM_WRONG);
        FExpected := 0;
        FStage := dsGetFrameHeaderSize;
        Result := 0;
      end;
    dsSkipFrame:
      begin
        FExpected := 0;
        FStage := dsGetFrameHeaderSize;
        Result := 0;
      end;
  else
    Result := -ZSTD_ERROR_STAGE_WRONG;
  end;
end;

{ ZSTD_decompressContinueStream }
function TZstdDecoder.ContinueStream(Src: PByte; SrcSize: SizeUInt): Int64;
var
  SkipFrame: Boolean;
  Dst: PByte;
  DstSize: SizeUInt;
begin
  SkipFrame := FStage = dsSkipFrame;
  Dst := nil;
  DstSize := 0;
  if (not SkipFrame) and (FOutBuffSize > 0) then
  begin
    Dst := PByte(FOutBuff) + FOutStart;
    DstSize := FOutBuffSize - FOutStart;
  end;
  Result := DecompressContinue(Dst, DstSize, Src, SrcSize);
  if Result < 0 then
    Exit;
  if (Result = 0) and not SkipFrame then
    FStreamStage := ssRead
  else
  begin
    FOutEnd := FOutStart + SizeUInt(Result);
    FStreamStage := ssFlush;
  end;
  Result := 0;
end;

{ The part of ZSTD_decompressStream after the header was read }
function TZstdDecoder.StartFrame: Int64;
var
  BlockSize, NeededIn: SizeUInt;
  NeededOut: UInt64;
begin
  BeginFrame;
  if FHeader.Skippable then
  begin
    FExpected := ReadLE32(@FHeaderBuffer[4]);
    FStage := dsSkipFrame;
  end
  else
  begin
    Result := DecodeFrameHeader(@FHeaderBuffer[0], FHeaderLoaded);
    if Result < 0 then
      Exit;
    FExpected := ZSTD_BLOCKHEADERSIZE;
    FStage := dsDecodeBlockHeader;
  end;
  { control buffer memory usage }
  if FHeader.WindowSize < 1 shl ZSTD_WINDOWLOG_ABSOLUTEMIN then
    FHeader.WindowSize := 1 shl ZSTD_WINDOWLOG_ABSOLUTEMIN;
  if FHeader.WindowSize > FMaxWindowSize then
    Exit(-ZSTD_ERROR_FRAMEPARAMETER_WINDOWTOOLARGE);
  { Adapt buffer sizes to frame header instructions }
  NeededIn := FHeader.BlockSizeMax;
  if NeededIn < 4 then
    NeededIn := 4;
  { ZSTD_decodingBufferSize_internal }
  BlockSize := FHeader.BlockSizeMax;
  NeededOut := FHeader.WindowSize + BlockSize * 2 + WILDCOPY_OVERLENGTH * 2;
  if FHeader.FrameContentSize < NeededOut then
    NeededOut := FHeader.FrameContentSize;
  if SizeUInt(Length(FInBuff)) < NeededIn then
    SetLength(FInBuff, NeededIn);
  if UInt64(Length(FOutBuff)) < NeededOut then
  begin
    { its old content is not wanted }
    FOutBuff := nil;
    SetLength(FOutBuff, NeededOut);
  end;
  FOutBuffSize := Length(FOutBuff);
  FStreamStage := ssRead;
  Result := 0;
end;

function TZstdDecoder.Stream(var Output, Input: TZstdBuffer): Int64;
var
  IStart, Ip, IEnd, OStart, Op, OEnd: PByte;
  More: Boolean;
  Needed, Load, Size: SizeUInt;
begin
  if Input.Pos > Input.Size then
    Exit(-ZSTD_ERROR_SRCSIZE_WRONG);
  if Output.Pos > Output.Size then
    Exit(-ZSTD_ERROR_DSTSIZE_TOOSMALL);
  IStart := Input.Ptr + Input.Pos;
  IEnd := Input.Ptr + Input.Size;
  Ip := IStart;
  OStart := Output.Ptr + Output.Pos;
  OEnd := Output.Ptr + Output.Size;
  Op := OStart;
  More := True;
  while More do
    case FStreamStage of
      ssInit:
        begin
          FStreamStage := ssLoadHeader;
          FHeaderLoaded := 0;
          FInPos := 0;
          FOutStart := 0;
          FOutEnd := 0;
          FHostageByte := False;
        end;
      ssLoadHeader:
        begin
          Result := GetFrameHeader(FHeader, @FHeaderBuffer[0],
            FHeaderLoaded, FFormat);
          if Result < 0 then
            Exit;
          if Result > 0 then
          begin
            { need more input }
            Load := SizeUInt(Result) - FHeaderLoaded;
            Size := IEnd - Ip;
            if Load > Size then
            begin
              { not enough input to load full header }
              if Size > 0 then
              begin
                Move(Ip^, FHeaderBuffer[FHeaderLoaded], Size);
                Inc(FHeaderLoaded, Size);
              end;
              Input.Pos := Input.Size;
              Needed := Result;
              { check first few bytes }
              Result := GetFrameHeader(FHeader, @FHeaderBuffer[0],
                FHeaderLoaded, FFormat);
              if Result < 0 then
                Exit;
              { return hint input size: remaining header bytes + next block
                header }
              if Needed < 6 - 4 * SizeUInt(FFormat) then
                Needed := 6 - 4 * SizeUInt(FFormat);
              Exit(Needed - FHeaderLoaded + ZSTD_BLOCKHEADERSIZE);
            end;
            Move(Ip^, FHeaderBuffer[FHeaderLoaded], Load);
            FHeaderLoaded := Result;
            Inc(Ip, Load);
            Continue;
          end;
          { A split header needs buffered decoding even if the rest of the
            frame is contiguous in this input. }
          if (SizeUInt(Ip - IStart) = FHeaderLoaded) and
            (FHeader.FrameContentSize <> ZSTD_CONTENTSIZE_UNKNOWN) and
            (not FHeader.Skippable) and
            (UInt64(OEnd - Op) >= FHeader.FrameContentSize) then
          begin
            Result := FrameCompressedSize(IStart, IEnd - IStart, FFormat);
            if Result >= 0 then
            begin
              { shortcut : using single-pass mode }
              Size := Result;
              BeginFrame;
              CheckContinuity(Op, OEnd - Op);
              Result := DecompressFrame(Op, OEnd - Op, IStart, Size);
              if Result < 0 then
                Exit;
              Ip := IStart + Size;
              Inc(Op, Result);
              FExpected := 0;
              FStreamStage := ssInit;
              More := False;
              Continue;
            end;
          end;
          Result := StartFrame;
          if Result < 0 then
            Exit;
        end;
      ssRead:
        begin
          Needed := NextSrcSize(IEnd - Ip);
          if Needed = 0 then
          begin
            { end of frame }
            FStreamStage := ssInit;
            More := False;
          end
          else if SizeUInt(IEnd - Ip) >= Needed then
          begin
            { decode directly from src }
            Result := ContinueStream(Ip, Needed);
            if Result < 0 then
              Exit;
            Inc(Ip, Needed);
          end
          else if Ip = IEnd then
            More := False { no more input }
          else
            FStreamStage := ssLoad;
        end;
      ssLoad:
        begin
          Needed := FExpected;
          Load := Needed - FInPos;
          Size := Min(Load, IEnd - Ip);
          if FStage <> dsSkipFrame then
          begin
            if Load > SizeUInt(Length(FInBuff)) - FInPos then
              Exit(-ZSTD_ERROR_CORRUPTION_DETECTED);
            if Size > 0 then
              Move(Ip^, FInBuff[FInPos], Size);
          end;
          Inc(Ip, Size);
          Inc(FInPos, Size);
          if Size < Load then
            More := False { not enough input, wait for more }
          else
          begin
            { decode loaded input }
            FInPos := 0;
            Result := ContinueStream(PByte(FInBuff), Needed);
            if Result < 0 then
              Exit;
          end;
        end;
      ssFlush:
        begin
          Load := FOutEnd - FOutStart;
          Size := Min(OEnd - Op, Load);
          if Size > 0 then
            Move(FOutBuff[FOutStart], Op^, Size);
          Inc(Op, Size);
          Inc(FOutStart, Size);
          if Size = Load then
          begin
            { flush completed }
            FStreamStage := ssRead;
            if (FOutBuffSize < FHeader.FrameContentSize) and
              (FOutStart + FHeader.BlockSizeMax > FOutBuffSize) then
            begin
              { restart filling FOutBuff from beginning }
              FOutStart := 0;
              FOutEnd := 0;
            end;
          end
          else
            More := False; { cannot complete flush }
        end;
    end;
  { result }
  Input.Pos := Ip - Input.Ptr;
  Output.Pos := Op - Output.Ptr;
  if (Ip = IStart) and (Op = OStart) then
  begin
    { no forward progress }
    Inc(FNoForwardProgress);
    if FNoForwardProgress >= ZSTD_NO_FORWARD_PROGRESS_MAX then
      if Op = OEnd then
        Exit(-ZSTD_ERROR_NOFORWARDPROGRESS_DESTFULL)
      else if Ip = IEnd then
        Exit(-ZSTD_ERROR_NOFORWARDPROGRESS_INPUTEMPTY);
  end
  else
    FNoForwardProgress := 0;
  if FExpected = 0 then
  begin
    { frame fully decoded }
    if FOutEnd = FOutStart then
    begin
      { output fully flushed }
      if FHostageByte then
      begin
        if Input.Pos >= Input.Size then
        begin
          { can't release hostage (not present) }
          FStreamStage := ssRead;
          Exit(1);
        end;
        Inc(Input.Pos); { release hostage }
      end;
      Exit(0);
    end;
    if not FHostageByte then
    begin
      { output not fully flushed; keep last byte as hostage; will be
        released when all output is flushed }
      Dec(Input.Pos);
      FHostageByte := True;
    end;
    Exit(1);
  end;
  Result := FExpected;
  { preload header of next block }
  if FStage = dsDecompressBlock then
    Inc(Result, ZSTD_BLOCKHEADERSIZE);
  Dec(Result, FInPos);
end;

function DecompressFrames(const Data: TByteArray; out Error: string;
  SizeHint: Int64): TByteArray;
var
  Decoder: TZstdDecoder;
  Input, Output: TZstdBuffer;
  Status, Size: Int64;
  Header: TZstdFrameHeader;
begin
  Error := '';
  Result := nil;
  if Data = nil then
    Exit;
  if SizeHint < 0 then
  begin
    SizeHint := 0;
    if (GetFrameHeader(Header, @Data[0], Length(Data)) = 0) and
      (Header.FrameContentSize <= UInt64(MaxInt)) then
      SizeHint := Header.FrameContentSize;
    { a frame can promise anything }
    Size := 1000 * Int64(Length(Data)) + 1024;
    if SizeHint > Size then
      SizeHint := Size;
  end;
  SetLength(Result, SizeHint + 1);
  Input.Ptr := @Data[0];
  Input.Size := Length(Data);
  Input.Pos := 0;
  Output.Pos := 0;
  Decoder := TZstdDecoder.Create;
  try
    repeat
      if Output.Pos = SizeUInt(Length(Result)) then
        SetLength(Result, 2 * Length(Result) + ZSTD_BLOCKSIZE_MAX);
      Output.Ptr := @Result[0];
      Output.Size := Length(Result);
      Status := Decoder.Stream(Output, Input);
      if Status < 0 then
      begin
        Error := ErrorName(Status);
        Exit(nil);
      end;
    until (Input.Pos = Input.Size) and (Output.Pos < Output.Size);
    if Status <> 0 then
    begin
      Error := ErrorName(-ZSTD_ERROR_SRCSIZE_WRONG);
      Exit(nil);
    end;
    SetLength(Result, Output.Pos);
  finally
    Decoder.Free;
  end;
end;

procedure MakeDefaultTables;

  procedure Make(out Table: TSeqTable; const Norm: array of SmallInt;
    TableLog: Integer; BaseValue: PLongWord; AddBits: PByte);
  var
    Counts: TNormalizedCounts;
    I: Integer;
  begin
    FillChar(Counts, SizeOf(Counts), 0);
    for I := 0 to High(Norm) do
      Counts[I] := Norm[I];
    BuildSeqTable(Table, Counts, High(Norm), TableLog, BaseValue, AddBits);
  end;

begin
  Make(LLDefaultTable, LL_DEFAULTNORM, LL_DEFAULTNORMLOG, @LL_BASE,
    @LL_BITS);
  Make(MLDefaultTable, ML_DEFAULTNORM, ML_DEFAULTNORMLOG, @ML_BASE,
    @ML_BITS);
  Make(OFDefaultTable, OF_DEFAULTNORM, OF_DEFAULTNORMLOG, @OF_BASE,
    @OF_BITS);
end;

{$POP}

initialization
  MakeDefaultTables;
end.
