unit BrotliDecoder;

{ BrotliDecoder - the decoder of the Brotli format (RFC 7932) in Free Pascal,
  without a library.

  Translated from the decoder of brotli 1.2.1 (c/dec and c/common):

    BrotliDecoderDecompressStream      TBrotliDecoder.Stream
    BrotliDecoderIsFinished            TBrotliDecoder.IsFinished
    BrotliDecoderHasMoreOutput         TBrotliDecoder.HasMoreOutput
    BrotliDecoderGetErrorCode          TBrotliDecoder.ErrorCode
    BrotliDecoderDecompress            DecompressAll
    BrotliGetDictionary                DictionaryWords

  Adaptations:
    - The reader of bits has 64 bits on all machines.
    - What C reads fast where there is enough input, and slowly else, is
      always read the second way for the headers of the meta-blocks. Only
      the commands are read in both ways.
    - The dictionary is in the program compressed, and is unpacked when it
      is first needed.

  Gaps: the functions that the Python package does not call, among them
  large windows, shared dictionaries and the calls for metadata.

  The unit Brotli has the interface of the Python package. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

const
  { BrotliDecoderErrorCode }
  BROTLI_NEEDS_MORE_INPUT = 2;
  BROTLI_NEEDS_MORE_OUTPUT = 3;
  BROTLI_ERROR_EXUBERANT_NIBBLE = -1;
  BROTLI_ERROR_RESERVED = -2;
  BROTLI_ERROR_EXUBERANT_META_NIBBLE = -3;
  BROTLI_ERROR_SIMPLE_HUFFMAN_ALPHABET = -4;
  BROTLI_ERROR_SIMPLE_HUFFMAN_SAME = -5;
  BROTLI_ERROR_CL_SPACE = -6;
  BROTLI_ERROR_HUFFMAN_SPACE = -7;
  BROTLI_ERROR_CONTEXT_MAP_REPEAT = -8;
  BROTLI_ERROR_BLOCK_LENGTH_1 = -9;
  BROTLI_ERROR_BLOCK_LENGTH_2 = -10;
  BROTLI_ERROR_TRANSFORM = -11;
  BROTLI_ERROR_DICTIONARY = -12;
  BROTLI_ERROR_WINDOW_BITS = -13;
  BROTLI_ERROR_PADDING_1 = -14;
  BROTLI_ERROR_PADDING_2 = -15;
  BROTLI_ERROR_DISTANCE = -16;
  BROTLI_ERROR_BLOCK_SWITCH = -17;

  { sizes for the tables of a code, for the lengths of blocks, their types
    and the maps of contexts }
  HUFFMAN_MAX_SIZE_26 = 396;
  HUFFMAN_MAX_SIZE_258 = 632;
  HUFFMAN_MAX_SIZE_272 = 646;

  { of the dictionary }
  DICTIONARY_SIZE = 122784;

type
  TBrotliResult = (brError, brSuccess, brNeedsMoreInput, brNeedsMoreOutput);

  { an entry of a table: the bits of the code, and the symbol or where the
    table of the second level is }
  THuffmanCode = record
    Value: Word;
    Bits: Byte;
  end;
  PHuffmanCode = ^THuffmanCode;

  { BrotliBitReader }
  TBrotliBitReader = record
    { bits that were read ahead, and their number }
    Val: UInt64;
    BitPos: LongInt;
    Next, Last: PByte;
    { from here on there may be too few bytes to read fast }
    Guard: PByte;
  end;

  { HuffmanTreeGroup }
  THuffmanTreeGroup = record
    AlphabetSize, Count: LongInt;
    Codes: array of THuffmanCode;
    Trees: array of PHuffmanCode;
  end;

  TBrotliState = (bsUninited, bsInitialize, bsMetablockBegin,
    bsMetablockHeader, bsMetablockHeader2, bsContextModes, bsCommandBegin,
    bsCommandInner, bsCommandPostDecodeLiterals, bsCommandPostWrapCopy,
    bsUncompressed, bsMetadata, bsCommandInnerWrite, bsMetablockDone,
    bsCommandPostWrite1, bsCommandPostWrite2,
    bsBeforeCompressedMetablockHeader, bsHuffmanCode0, bsHuffmanCode1,
    bsHuffmanCode2, bsHuffmanCode3, bsContextMap1, bsContextMap2,
    bsTreeGroup, bsBeforeCompressedMetablockBody, bsDone);
  TBrotliHeaderState = (hsNone, hsEmpty, hsNibbles, hsSize, hsUncompressed,
    hsReserved, hsBytes, hsMetadata);
  TBrotliMapState = (msNone, msReadPrefix, msHuffman, msDecode, msTransform);
  TBrotliHuffmanState = (fsNone, fsSimpleSize, fsSimpleRead, fsSimpleBuild,
    fsComplex, fsLengthSymbols);
  TBrotliUint8State = (usNone, usShort, usLong);

  { BrotliDecoderState }
  TBrotliDecoder = class
  private
    FState: TBrotliState;
    FLoopCounter: LongInt;
    FBr: TBrotliBitReader;
    { rest of the input that was too short to go on }
    FBuffer: array[0..7] of Byte;
    FBufferLength: Integer;
    FPos, FMaxBackwardDistance, FMaxDistance: LongInt;
    FRingBuffer: PByte;
    FRingBufferSize, FNewRingBufferSize: LongInt;
    FDistRbIdx: LongInt;
    FDistRb: array[0..3] of LongInt;
    FErrorCode: Integer;
    FRemainingLen: LongInt;
    FCommandTree, FLiteralTree: PHuffmanCode;
    FContextLookup: PByte;
    FContextMapSlice, FDistContextMapSlice: PByte;
    FLiteralGroup, FInsertCopyGroup, FDistanceGroup: THuffmanTreeGroup;
    FBlockTypeTrees: array[0..3 * HUFFMAN_MAX_SIZE_258 - 1] of THuffmanCode;
    FBlockLenTrees: array[0..3 * HUFFMAN_MAX_SIZE_26 - 1] of THuffmanCode;
    { the context does not matter for the literals of the block type }
    FTrivialLiteralContext: Boolean;
    FDistanceContext: LongInt;
    FBlockLength, FNumBlockTypes: array[0..2] of LongInt;
    FBlockLengthIndex: LongInt;
    FBlockLengthSuffix: Boolean;
    FBlockTypeRb: array[0..5] of LongInt;
    FDistancePostfixBits, FNumDirectDistanceCodes: LongInt;
    FNumLiteralTrees, FNumDistTrees: LongInt;
    FRoundtrips, FPartialPosOut: UInt64;
    FCopyLength, FDistanceCode: LongInt;
    FDistTreeIndex: Integer;
    FHeaderState: TBrotliHeaderState;
    FUncompressedWrite: Boolean;
    FUint8State: TBrotliUint8State;
    FIsLastMetablock, FIsUncompressed, FIsMetadata, FShouldWrap: Boolean;
    FWindowBits, FSizeNibbles: Integer;
    FContextMap: array[0..256 * 64 - 1] of Byte;
    FDistContextMap: array[0..256 * 4 - 1] of Byte;
    FContextModes: array[0..255] of Byte;
    FTrivialContexts: array[0..255] of Boolean;
    { for the header of a compressed meta-block }
    FInTreeGroup: Boolean;
    FMapState: TBrotliMapState;
    FHuffmanState: TBrotliHuffmanState;
    FSubLoopCounter, FRepeatCodeLen, FPrevCodeLen, FSymbol, FRepeat, FSpace:
      LongInt;
    FLengthTable: array[0..31] of THuffmanCode;
    { chains of the symbols with the same length; from 16 on the next symbol
      of every symbol, before that the first ones }
    FSymbolLists: array[0..16 + 703] of Word;
    FNextSymbol: array[0..15] of LongInt;
    FCodeLengths: array[0..17] of Byte;
    FHistogram: array[0..15] of LongInt;
    FTreeIndex: LongInt;
    FNextCode: PHuffmanCode;
    FContextIndex, FMaxRunLengthPrefix, FCode: LongInt;
    FContextMapTable: array[0..HUFFMAN_MAX_SIZE_272 - 1] of THuffmanCode;
    { for its body }
    FDistExtraBits: array[0..543] of Byte;
    FDistOffset: array[0..543] of LongInt;
    procedure Restore(const Memento: TBrotliBitReader);
    function DecodeWindowBits: Integer;
    function DecodeVarLenUint8(var Value: LongInt): Integer;
    function DecodeMetaBlockLength: Integer;
    function ReadSimpleHuffmanSymbols(AlphabetSize: LongInt): Integer;
    procedure SingleCodeLength(CodeLen: LongInt);
    procedure RepeatedCodeLength(CodeLen, RepeatDelta, AlphabetSize:
      LongInt);
    function ReadSymbolCodeLengths(AlphabetSize: LongInt): Integer;
    function ReadCodeLengthCodeLengths: Integer;
    function ReadHuffmanCode(AlphabetSize: LongInt; Table: PHuffmanCode;
      out TableSize: LongInt): Integer;
    function ReadBlockLength(out Value: LongInt; Table: PHuffmanCode):
      Boolean;
    procedure InverseMoveToFront(Map: PByte; Size: LongInt);
    function DecodeTreeGroup(var Group: THuffmanTreeGroup): Integer;
    function DecodeContextMap(Size: LongInt; var NumTrees: LongInt;
      Map: PByte): Integer;
    function DecodeBlockTypeAndLength(TreeType: Integer): Integer;
    procedure DetectTrivialContexts;
    procedure PrepareLiteralDecoding;
    function DecodeBlockSwitch(TreeType: Integer): Integer;
    function UnwrittenBytes(Wrap: Boolean): UInt64;
    function WriteRingBuffer(var AvailOut: SizeUInt; var NextOut: PByte;
      Force: Boolean): Integer;
    procedure WrapRingBuffer;
    procedure EnsureRingBuffer;
    function SkipMetadataBlock: Integer;
    function CopyUncompressedBlock(var AvailOut: SizeUInt;
      var NextOut: PByte): Integer;
    procedure CalculateRingBufferSize;
    function ReadContextModes: Integer;
    procedure TakeDistanceFromRingBuffer;
    procedure CalculateDistanceLut;
    function ReadDistance(Safe: Boolean): Boolean;
    function ReadCommand(Safe: Boolean; out InsertLength: LongInt): Boolean;
    function ReadLiterals(Pos, Count: LongInt): LongInt;
    function ReadLiteralsSafe(Pos, Count: LongInt): LongInt;
    function CopyDictionaryWord(Pos: LongInt; out Written: LongInt):
      Integer;
    procedure CopyBack(Pos, Count: LongInt);
    function ProcessCommands(Safe: Boolean): Integer;
    procedure BeginMetablock;
    function NextStep(var AvailOut: SizeUInt; var NextOut: PByte): Integer;
    function SaveErrorCode(Code: Integer): TBrotliResult;
  public
    constructor Create;
    destructor Destroy; override;
    { Decodes from NextIn to NextOut and moves both on. With
      brNeedsMoreInput all input was used; with brSuccess the stream is at
      its end, and AvailIn is what is left of the input. }
    function Stream(var AvailIn: SizeUInt; var NextIn: PByte;
      var AvailOut: SizeUInt; var NextOut: PByte): TBrotliResult;
    function HasMoreOutput: Boolean;
    function IsFinished: Boolean;
    { of the last call of Stream; negative after an error }
    property ErrorCode: Integer read FErrorCode;
  end;

{ The content of a whole stream; False if it is not one. SizeHint is the size
  that is expected. }
function DecompressAll(const Data: TByteArray; out Content: TByteArray;
  SizeHint: SizeInt = 0): Boolean;

{ The dictionary of the format, words of 4 to 24 bytes without anything
  between them. It must not be changed. }
function DictionaryWords: PByte;

implementation

uses
  Classes, ZStream, Base64X;

{$I brotli_tables.inc}

const
  { a hard error of the decoder; never happens }
  BROTLI_ERROR_UNREACHABLE = -31;
  BROTLI_OK = 1;

  { the size of a table of the first level }
  TABLE_BITS = 8;
  TABLE_MASK = $FF;
  MAX_CODE_LENGTH = 15;
  { of the code for the lengths of codes }
  MAX_LENGTH_CODE_LENGTH = 5;
  LENGTH_CODES = 18;
  REPEAT_PREVIOUS = 16;
  INITIAL_REPEATED = 8;

  NUM_LITERAL_SYMBOLS = 256;
  NUM_COMMAND_SYMBOLS = 704;
  NUM_BLOCK_LEN_SYMBOLS = 26;
  NUM_DISTANCE_SHORT_CODES = 16;
  MAX_DISTANCE_BITS = 24;
  MAX_ALLOWED_DISTANCE = $7FFFFFFC;
  BLOCK_SIZE_CAP = 1 shl 24;
  LITERAL_CONTEXT_BITS = 6;
  DISTANCE_CONTEXT_BITS = 2;
  { as many bytes are needed to read a command fast }
  FAST_INPUT_SLACK = 28;
  { room after the ring buffer, for two copies of 16 bytes and for a word of
    the dictionary with its prefix and suffix }
  WRITE_AHEAD_SLACK = 542;

  CODE_LENGTH_ORDER: array[0..LENGTH_CODES - 1] of Byte = (1, 2, 3, 4, 0, 5,
    17, 6, 16, 7, 8, 9, 10, 11, 12, 13, 14, 15);
  { the fixed code for the lengths of the code lengths }
  CODE_LENGTH_PREFIX_LENGTH: array[0..15] of Byte = (2, 2, 2, 3, 2, 2, 2, 4,
    2, 2, 2, 3, 2, 2, 2, 4);
  CODE_LENGTH_PREFIX_VALUE: array[0..15] of Byte = (0, 4, 3, 2, 0, 4, 3, 1,
    0, 4, 3, 2, 0, 4, 3, 5);

  BLOCK_LENGTH_OFFSET: array[0..NUM_BLOCK_LEN_SYMBOLS - 1] of LongInt = (1,
    5, 9, 13, 17, 25, 33, 41, 49, 65, 81, 97, 113, 145, 177, 209, 241, 305,
    369, 497, 753, 1265, 2289, 4337, 8433, 16625);
  BLOCK_LENGTH_BITS: array[0..NUM_BLOCK_LEN_SYMBOLS - 1] of Byte = (2, 2, 2,
    2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 6, 6, 7, 8, 9, 10, 11, 12, 13,
    24);

  INSERT_LENGTH_BITS: array[0..23] of Byte = (0, 0, 0, 0, 0, 0, 1, 1, 2, 2,
    3, 3, 4, 4, 5, 5, 6, 7, 8, 9, 10, 12, 14, 24);
  COPY_LENGTH_BITS: array[0..23] of Byte = (0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 2,
    2, 3, 3, 4, 4, 5, 5, 6, 7, 8, 9, 10, 24);

  MIN_WORD_LENGTH = 4;
  MAX_WORD_LENGTH = 24;
  { for every length of a word: the bits of its number, and where the words
    begin }
  WORD_SIZE_BITS: array[MIN_WORD_LENGTH..MAX_WORD_LENGTH] of Byte = (10, 10,
    11, 11, 10, 10, 10, 10, 10, 9, 9, 8, 7, 7, 8, 7, 7, 6, 6, 5, 5);
  WORD_OFFSETS: array[MIN_WORD_LENGTH..MAX_WORD_LENGTH] of LongInt = (0,
    4096, 9216, 21504, 35840, 44032, 53248, 63488, 74752, 87040, 93696,
    100864, 104704, 106752, 108928, 113536, 115968, 118528, 119872, 121280,
    122016);

  NUM_TRANSFORMS = 121;
  TRANSFORM_OMIT_LAST_9 = 9;
  TRANSFORM_UPPERCASE_FIRST = 10;
  TRANSFORM_UPPERCASE_ALL = 11;
  TRANSFORM_OMIT_FIRST_1 = 12;
  TRANSFORM_OMIT_FIRST_9 = 20;

  { for the contexts of CONTEXT_UTF8: the last byte, ASCII }
  UTF8_LAST: array[0..127] of Byte = (
    0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 4, 0, 0, 4, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    8, 12, 16, 12, 12, 20, 12, 16, 24, 28, 12, 12, 32, 12, 36, 12,
    44, 44, 44, 44, 44, 44, 44, 44, 44, 44, 32, 32, 24, 40, 28, 12,
    12, 48, 52, 52, 52, 48, 52, 52, 52, 48, 52, 52, 52, 52, 52, 48,
    52, 52, 52, 52, 52, 48, 52, 52, 52, 52, 52, 24, 12, 28, 12, 12,
    12, 56, 60, 60, 60, 56, 60, 60, 60, 56, 60, 60, 60, 60, 60, 56,
    60, 60, 60, 60, 60, 56, 60, 60, 60, 60, 60, 24, 12, 28, 12, 0);

type
  { CmdLutElement }
  TCommand = record
    InsertLenExtraBits, CopyLenExtraBits: Byte;
    DistanceCode: ShortInt;
    Context: Byte;
    InsertLenOffset, CopyLenOffset: Word;
  end;

  TUint64Pair = array[0..1] of UInt64;
  PUint64Pair = ^TUint64Pair;

var
  Commands: array[0..NUM_COMMAND_SYMBOLS - 1] of TCommand;
  { for each mode what the last byte gives, and then what the second last
    one gives }
  ContextTable: array[0..3, 0..511] of Byte;
  ReverseBits: array[0..255] of Byte;
  Words: TByteArray;
  WordsLock: TRTLCriticalSection;

{ ---- tables ---- }

{ BrotliDecoderInitCmdLut }
procedure InitCommands;
const
  CELL_POS: array[0..10] of Byte = (0, 1, 0, 1, 8, 9, 2, 16, 10, 17, 18);
var
  InsertOffsets, CopyOffsets: array[0..23] of Word;
  I, Cell, CopyCode, InsertCode: Integer;
begin
  InsertOffsets[0] := 0;
  CopyOffsets[0] := 2;
  for I := 0 to 22 do
  begin
    InsertOffsets[I + 1] := InsertOffsets[I] + 1 shl INSERT_LENGTH_BITS[I];
    CopyOffsets[I + 1] := CopyOffsets[I] + 1 shl COPY_LENGTH_BITS[I];
  end;
  for I := 0 to NUM_COMMAND_SYMBOLS - 1 do
  begin
    Cell := CELL_POS[I shr 6];
    CopyCode := (Cell shl 3) and $18 + I and 7;
    InsertCode := Cell and $18 + (I shr 3) and 7;
    Commands[I].CopyLenExtraBits := COPY_LENGTH_BITS[CopyCode];
    Commands[I].CopyLenOffset := CopyOffsets[CopyCode];
    if CopyOffsets[CopyCode] > 4 then
      Commands[I].Context := 3
    else
      Commands[I].Context := CopyOffsets[CopyCode] - 2;
    if I >= 128 then
      Commands[I].DistanceCode := -1
    else
      Commands[I].DistanceCode := 0;
    Commands[I].InsertLenExtraBits := INSERT_LENGTH_BITS[InsertCode];
    Commands[I].InsertLenOffset := InsertOffsets[InsertCode];
  end;
end;

{ for CONTEXT_SIGNED }
function SignedContext(Value: Integer): Integer;
begin
  case Value of
    0: Result := 0;
    1..15: Result := 1;
    16..63: Result := 2;
    64..127: Result := 3;
    128..191: Result := 4;
    192..239: Result := 5;
    240..254: Result := 6;
  else
    Result := 7;
  end;
end;

{ _kBrotliContextLookupTable, by the rules of the RFC }
procedure InitContexts;
var
  I: Integer;
begin
  FillChar(ContextTable, SizeOf(ContextTable), 0);
  for I := 0 to 255 do
  begin
    { CONTEXT_LSB6, CONTEXT_MSB6, CONTEXT_UTF8, CONTEXT_SIGNED }
    ContextTable[0, I] := I and 63;
    ContextTable[1, I] := I shr 2;
    case I of
      0..127: ContextTable[2, I] := UTF8_LAST[I];
      128..191: ContextTable[2, I] := I and 1;
    else
      ContextTable[2, I] := 2 + I and 1;
    end;
    case Chr(I) of
      'a'..'z': ContextTable[2, 256 + I] := 3;
      '0'..'9', 'A'..'Z', #224..#255: ContextTable[2, 256 + I] := 2;
      '!'..'/', ':'..'@', '['..'`', '{'..'~':
        ContextTable[2, 256 + I] := 1;
    end;
    ContextTable[3, I] := SignedContext(I) shl 3;
    ContextTable[3, 256 + I] := SignedContext(I);
  end;
end;

procedure InitReverseBits;
var
  I, Bit: Integer;
begin
  for I := 0 to 255 do
  begin
    ReverseBits[I] := 0;
    for Bit := 0 to 7 do
      if I and (1 shl Bit) <> 0 then
        ReverseBits[I] := ReverseBits[I] or ($80 shr Bit);
  end;
end;

{ BrotliGetDictionary }
function DictionaryWords: PByte;
var
  Text: string;
  Part: string[72];
  Source: TBytesStream;
  Inflater: TDecompressionStream;
  Data: TByteArray;
begin
  EnterCriticalSection(WordsLock);
  try
    if Words = nil then
    begin
      Text := '';
      for Part in DICTIONARY_DATA do
        Text := Text + Part;
      Source := TBytesStream.Create;
      Inflater := nil;
      try
        Data := Base64X.B64Decode(Text);
        Source.WriteBuffer(Data[0], Length(Data));
        Source.Position := 0;
        Inflater := TDecompressionStream.Create(Source);
        SetLength(Data, DICTIONARY_SIZE);
        Inflater.ReadBuffer(Data[0], DICTIONARY_SIZE);
      finally
        Inflater.Free;
        Source.Free;
      end;
      Words := Data;
    end;
    Result := @Words[0];
  finally
    LeaveCriticalSection(WordsLock);
  end;
end;

{ ---- the reader of bits ---- }

procedure SetInput(var Br: TBrotliBitReader; Next: PByte; Avail: SizeUInt);
  inline;
begin
  Br.Next := Next;
  Br.Last := Next + Avail;
  if Avail + 1 > FAST_INPUT_SLACK then
    Br.Guard := Next + (Avail + 1 - FAST_INPUT_SLACK)
  else
    Br.Guard := Next;
end;

{ at least one bit }
function WarmUp(var Br: TBrotliBitReader): Boolean;
begin
  if Br.BitPos = 0 then
  begin
    if Br.Next = Br.Last then
      Exit(False);
    Br.Val := Br.Next^;
    Br.BitPos := 8;
    Inc(Br.Next);
  end;
  Result := True;
end;

{ BrotliFillBitWindow: more than 32 bits }
procedure Fill(var Br: TBrotliBitReader); inline;
begin
  if Br.BitPos <= 32 then
  begin
    Br.Val := Br.Val or
      (UInt64(LEtoN(unaligned(PLongWord(Br.Next)^))) shl Br.BitPos);
    Inc(Br.BitPos, 32);
    Inc(Br.Next, 4);
  end;
end;

procedure DropBits(var Br: TBrotliBitReader; Count: LongInt); inline;
begin
  Br.Val := Br.Val shr Count;
  Dec(Br.BitPos, Count);
end;

function Bits(const Br: TBrotliBitReader; Count: LongInt): LongInt; inline;
begin
  Result := LongInt(Br.Val and ((UInt64(1) shl Count) - 1));
end;

{ Whether there are as many bits, at most 24. It reads byte by byte. }
function Need(var Br: TBrotliBitReader; Count: LongInt): Boolean;
begin
  while Br.BitPos < Count do
  begin
    if Br.Next = Br.Last then
      Exit(False);
    Br.Val := Br.Val or (UInt64(Br.Next^) shl Br.BitPos);
    Inc(Br.BitPos, 8);
    Inc(Br.Next);
  end;
  Result := True;
end;

{ BrotliSafeReadBits }
function ReadBits(var Br: TBrotliBitReader; Count: LongInt;
  out Value: LongInt): Boolean;
begin
  Result := Need(Br, Count);
  Value := 0;
  if Result then
  begin
    Value := Bits(Br, Count);
    DropBits(Br, Count);
  end;
end;

{ BrotliReadBits24, where there is enough input }
function ReadBitsFast(var Br: TBrotliBitReader; Count: LongInt): LongInt;
  inline;
begin
  Fill(Br);
  Result := Bits(Br, Count);
  DropBits(Br, Count);
end;

procedure Normalize(var Br: TBrotliBitReader); inline;
begin
  if Br.BitPos < 64 then
    Br.Val := Br.Val and ((UInt64(1) shl Br.BitPos) - 1);
end;

{ gives the whole bytes back }
procedure Unload(var Br: TBrotliBitReader);
var
  Count: LongInt;
begin
  Count := Br.BitPos shr 3;
  Dec(Br.Next, Count);
  Dec(Br.BitPos, Count * 8);
  Normalize(Br);
end;

{ whether the rest of the byte is 0 }
function JumpToByteBoundary(var Br: TBrotliBitReader): Boolean;
var
  Count: LongInt;
begin
  Count := Br.BitPos and 7;
  Result := Bits(Br, Count) = 0;
  DropBits(Br, Count);
  Normalize(Br);
end;

function RemainingBytes(const Br: TBrotliBitReader): SizeInt;
begin
  Result := (Br.Last - Br.Next) + Br.BitPos shr 3;
end;

procedure CopyBytes(Dest: PByte; var Br: TBrotliBitReader; Count: LongInt);
begin
  while (Br.BitPos >= 8) and (Count > 0) do
  begin
    Dest^ := Br.Val and $FF;
    DropBits(Br, 8);
    Inc(Dest);
    Dec(Count);
  end;
  Normalize(Br);
  if Count > 0 then
  begin
    Move(Br.Next^, Dest^, Count);
    Inc(Br.Next, Count);
  end;
end;

{ ReadSymbol, where there is enough input }
function ReadSymbolFast(Table: PHuffmanCode; var Br: TBrotliBitReader):
  LongInt; inline;
begin
  Fill(Br);
  Inc(Table, Br.Val and TABLE_MASK);
  if Table^.Bits > TABLE_BITS then
  begin
    DropBits(Br, TABLE_BITS);
    Inc(Table, Table^.Value + Bits(Br, Table^.Bits - TABLE_BITS));
  end;
  DropBits(Br, Table^.Bits);
  Result := Table^.Value;
end;

{ SafeReadSymbol }
function ReadSymbol(Table: PHuffmanCode; var Br: TBrotliBitReader;
  out Value: LongInt): Boolean;
var
  Extra: LongInt;
begin
  Value := 0;
  { with fewer bits it is still tried }
  Need(Br, MAX_CODE_LENGTH);
  Inc(Table, Br.Val and TABLE_MASK);
  if Table^.Bits > TABLE_BITS then
  begin
    if Br.BitPos <= TABLE_BITS then
      Exit(False);
    Extra := (Br.Val shr TABLE_BITS) and
      ((1 shl (Table^.Bits - TABLE_BITS)) - 1);
    Inc(Table, Table^.Value + Extra);
    if Br.BitPos - TABLE_BITS < Table^.Bits then
      Exit(False);
    DropBits(Br, TABLE_BITS);
  end
  else if Table^.Bits > Br.BitPos then
    Exit(False);
  DropBits(Br, Table^.Bits);
  Value := Table^.Value;
  Result := True;
end;

{ ---- the tables of the codes ---- }

{ in Table[0], Table[Step] and so on before Finish }
procedure ReplicateValue(Table: PHuffmanCode; Step, Finish: LongInt;
  const Code: THuffmanCode); inline;
begin
  repeat
    Dec(Finish, Step);
    Table[Finish] := Code;
  until Finish <= 0;
end;

function NewCode(CodeBits, Value: LongInt): THuffmanCode; inline;
begin
  Result.Bits := CodeBits;
  Result.Value := Value;
end;

{ fills Table[Size..Goal - 1] with what is before }
procedure RepeatTable(Table: PHuffmanCode; Size, Goal: LongInt);
begin
  while Size <> Goal do
  begin
    Move(Table^, Table[Size], Size * SizeOf(THuffmanCode));
    Size := Size * 2;
  end;
end;

{ BrotliBuildSimpleHuffmanTable }
procedure BuildSimpleTable(Table: PHuffmanCode; Val: PWord;
  NumSymbols: LongInt);

  procedure Sort(First: Integer);
  var
    I, K: Integer;
    T: Word;
  begin
    for I := First to 2 do
      for K := I + 1 to 3 do
        if Val[K] < Val[I] then
        begin
          T := Val[K];
          Val[K] := Val[I];
          Val[I] := T;
        end;
  end;

var
  Low, High: Integer;
begin
  case NumSymbols of
    0:
      begin
        Table[0] := NewCode(0, Val[0]);
        RepeatTable(Table, 1, 1 shl TABLE_BITS);
      end;
    1:
      begin
        Low := Ord(Val[0] > Val[1]);
        Table[0] := NewCode(1, Val[Low]);
        Table[1] := NewCode(1, Val[1 - Low]);
        RepeatTable(Table, 2, 1 shl TABLE_BITS);
      end;
    2:
      begin
        Low := 1 + Ord(Val[1] > Val[2]);
        High := 3 - Low;
        Table[0] := NewCode(1, Val[0]);
        Table[1] := NewCode(2, Val[Low]);
        Table[2] := NewCode(1, Val[0]);
        Table[3] := NewCode(2, Val[High]);
        RepeatTable(Table, 4, 1 shl TABLE_BITS);
      end;
    3:
      begin
        Sort(0);
        Table[0] := NewCode(2, Val[0]);
        Table[1] := NewCode(2, Val[2]);
        Table[2] := NewCode(2, Val[1]);
        Table[3] := NewCode(2, Val[3]);
        RepeatTable(Table, 4, 1 shl TABLE_BITS);
      end;
  else
    Sort(2);
    Table[0] := NewCode(1, Val[0]);
    Table[1] := NewCode(2, Val[1]);
    Table[2] := NewCode(1, Val[0]);
    Table[3] := NewCode(3, Val[2]);
    Table[4] := NewCode(1, Val[0]);
    Table[5] := NewCode(2, Val[1]);
    Table[6] := NewCode(1, Val[0]);
    Table[7] := NewCode(3, Val[3]);
    RepeatTable(Table, 8, 1 shl TABLE_BITS);
  end;
end;

{ BrotliBuildCodeLengthsHuffmanTable }
procedure BuildLengthsTable(Table: PHuffmanCode; Lengths: PByte;
  Count: PLongInt);
const
  TABLE_SIZE = 1 shl MAX_LENGTH_CODE_LENGTH;
var
  Sorted: array[0..LENGTH_CODES - 1] of LongInt;
  Offset: array[0..MAX_LENGTH_CODE_LENGTH] of LongInt;
  Symbol, CodeBits, Step, Key, KeyStep, I: LongInt;
begin
  { where the symbols of each length end when they are sorted }
  Symbol := -1;
  for CodeBits := 1 to MAX_LENGTH_CODE_LENGTH do
  begin
    Inc(Symbol, Count[CodeBits]);
    Offset[CodeBits] := Symbol;
  end;
  { those with length 0 come after all others }
  Offset[0] := LENGTH_CODES - 1;
  for Symbol := LENGTH_CODES - 1 downto 0 do
  begin
    Sorted[Offset[Lengths[Symbol]]] := Symbol;
    Dec(Offset[Lengths[Symbol]]);
  end;
  { all symbols but one have length 0 }
  if Offset[0] = 0 then
  begin
    for Key := 0 to TABLE_SIZE - 1 do
      Table[Key] := NewCode(0, Sorted[0]);
    Exit;
  end;
  Key := 0;
  KeyStep := $80;
  Symbol := 0;
  Step := 2;
  for CodeBits := 1 to MAX_LENGTH_CODE_LENGTH do
  begin
    for I := 1 to Count[CodeBits] do
    begin
      ReplicateValue(@Table[ReverseBits[Key]], Step, TABLE_SIZE,
        NewCode(CodeBits, Sorted[Symbol]));
      Inc(Symbol);
      Inc(Key, KeyStep);
    end;
    Step := Step * 2;
    KeyStep := KeyStep shr 1;
  end;
end;

{ BrotliBuildHuffmanTable: gives the size of all tables. Lists points to the
  symbol 0, before which are the first symbols of each length. }
function BuildTable(RootTable: PHuffmanCode; Lists: PWord;
  Count: PLongInt): LongInt;
var
  Table: PHuffmanCode;
  Len, Symbol, Key, KeyStep, SubKey, SubKeyStep, Step, TableBits,
    TableSize, MaxLength, CodeBits, I, Left: LongInt;
begin
  MaxLength := -1;
  while Lists[MaxLength] = $FFFF do
    Dec(MaxLength);
  Inc(MaxLength, MAX_CODE_LENGTH + 1);
  Table := RootTable;
  TableBits := TABLE_BITS;
  if TableBits > MaxLength then
    TableBits := MaxLength;
  TableSize := 1 shl TableBits;
  Result := 1 shl TABLE_BITS;
  { fill in the root table }
  Key := 0;
  KeyStep := $80;
  Step := 2;
  for CodeBits := 1 to TableBits do
  begin
    Symbol := CodeBits - (MAX_CODE_LENGTH + 1);
    for I := 1 to Count[CodeBits] do
    begin
      Symbol := Lists[Symbol];
      ReplicateValue(@Table[ReverseBits[Key]], Step, TableSize,
        NewCode(CodeBits, Symbol));
      Inc(Key, KeyStep);
    end;
    Step := Step * 2;
    KeyStep := KeyStep shr 1;
  end;
  RepeatTable(Table, TableSize, Result);
  TableSize := Result;
  { fill in the tables of the second level and the places of them }
  KeyStep := $80 shr (TABLE_BITS - 1);
  SubKey := $100;
  SubKeyStep := $80;
  Step := 2;
  for Len := TABLE_BITS + 1 to MaxLength do
  begin
    Symbol := Len - (MAX_CODE_LENGTH + 1);
    while Count[Len] <> 0 do
    begin
      if SubKey = $100 then
      begin
        Inc(Table, TableSize);
        { NextTableBitSize }
        TableBits := Len;
        Left := 1 shl (Len - TABLE_BITS);
        while TableBits < MAX_CODE_LENGTH do
        begin
          Dec(Left, Count[TableBits]);
          if Left <= 0 then
            Break;
          Inc(TableBits);
          Left := Left * 2;
        end;
        Dec(TableBits, TABLE_BITS);
        TableSize := 1 shl TableBits;
        Inc(Result, TableSize);
        SubKey := ReverseBits[Key];
        Inc(Key, KeyStep);
        RootTable[SubKey] := NewCode(TableBits + TABLE_BITS,
          (Table - RootTable) - SubKey);
        SubKey := 0;
      end;
      Symbol := Lists[Symbol];
      ReplicateValue(@Table[ReverseBits[SubKey]], Step, TableSize,
        NewCode(Len - TABLE_BITS, Symbol));
      Inc(SubKey, SubKeyStep);
      Dec(Count[Len]);
    end;
    Step := Step * 2;
    SubKeyStep := SubKeyStep shr 1;
  end;
end;

{ BrotliDecoderHuffmanTreeGroupInit }
procedure InitTreeGroup(var Group: THuffmanTreeGroup; AlphabetSize, Count:
  LongInt);
begin
  Group.AlphabetSize := AlphabetSize;
  Group.Count := Count;
  { 376 = 256 (1-st level table) + 4 + 7 + 15 + 31 + 63 (2-nd level
    mix-tables) }
  if Length(Group.Codes) < Count * (AlphabetSize + 376) then
    SetLength(Group.Codes, Count * (AlphabetSize + 376));
  if Length(Group.Trees) < Count then
    SetLength(Group.Trees, Count);
end;

{ ---- the words of the dictionary ---- }

{ gives the bytes of the letter }
function ToUpperCase(P: PByte): LongInt;
begin
  if P[0] < $C0 then
  begin
    if (P[0] >= Ord('a')) and (P[0] <= Ord('z')) then
      P[0] := P[0] xor 32;
    Exit(1);
  end;
  { an overly simplified uppercasing model for UTF-8 }
  if P[0] < $E0 then
  begin
    P[1] := P[1] xor 32;
    Exit(2);
  end;
  { an arbitrary transform for three byte characters }
  P[2] := P[2] xor 5;
  Result := 3;
end;

{ BrotliTransformDictionaryWord: gives the length }
function TransformWord(Dest, Source: PByte; Len, Index: LongInt): LongInt;
var
  Start: PByte;

  { a prefix or a suffix }
  procedure Append(Part: Integer);
  var
    At: Integer;
  begin
    At := PREFIX_SUFFIX_MAP[Part];
    if PREFIX_SUFFIX[At] = 0 then
      Exit;
    Move(PREFIX_SUFFIX[At + 1], Dest^, PREFIX_SUFFIX[At]);
    Inc(Dest, PREFIX_SUFFIX[At]);
  end;

var
  Kind: Integer;
  Letter: PByte;
begin
  Start := Dest;
  Append(TRANSFORMS[Index * 3]);
  Kind := TRANSFORMS[Index * 3 + 1];
  if Kind <= TRANSFORM_OMIT_LAST_9 then
    Dec(Len, Kind)
  else if (Kind >= TRANSFORM_OMIT_FIRST_1) and
    (Kind <= TRANSFORM_OMIT_FIRST_9) then
  begin
    Inc(Source, Kind - (TRANSFORM_OMIT_FIRST_1 - 1));
    Dec(Len, Kind - (TRANSFORM_OMIT_FIRST_1 - 1));
  end;
  if Len > 0 then
  begin
    Move(Source^, Dest^, Len);
    Letter := Dest;
    Inc(Dest, Len);
    if Kind = TRANSFORM_UPPERCASE_FIRST then
      ToUpperCase(Letter)
    else if Kind = TRANSFORM_UPPERCASE_ALL then
      while Letter < Dest do
        Inc(Letter, ToUpperCase(Letter));
  end;
  Append(TRANSFORMS[Index * 3 + 2]);
  Result := Dest - Start;
end;

{ ---- TBrotliDecoder ---- }

constructor TBrotliDecoder.Create;
begin
  inherited Create;
  FDistRb[0] := 16;
  FDistRb[1] := 15;
  FDistRb[2] := 11;
  FDistRb[3] := 4;
end;

destructor TBrotliDecoder.Destroy;
begin
  if FRingBuffer <> nil then
    FreeMem(FRingBuffer);
  inherited Destroy;
end;

{ BrotliBitReaderRestoreState }
procedure TBrotliDecoder.Restore(const Memento: TBrotliBitReader);
begin
  FBr := Memento;
end;

function TBrotliDecoder.DecodeWindowBits: Integer;
var
  N: LongInt;
begin
  { there are 8 bits }
  Result := BROTLI_OK;
  FWindowBits := 16;
  ReadBits(FBr, 1, N);
  if N = 0 then
    Exit;
  ReadBits(FBr, 3, N);
  if N <> 0 then
    FWindowBits := 17 + N
  else
  begin
    ReadBits(FBr, 3, N);
    case N of
      0: FWindowBits := 17;
      1: Result := BROTLI_ERROR_WINDOW_BITS;
    else
      FWindowBits := 8 + N;
    end;
  end;
end;

{ a number of 0 to 255; Value must be kept if there is too little input }
function TBrotliDecoder.DecodeVarLenUint8(var Value: LongInt): Integer;
var
  N: LongInt;
begin
  if FUint8State = usNone then
  begin
    if not ReadBits(FBr, 1, N) then
      Exit(BROTLI_NEEDS_MORE_INPUT);
    if N = 0 then
    begin
      Value := 0;
      Exit(BROTLI_OK);
    end;
    FUint8State := usShort;
  end;
  if FUint8State = usShort then
  begin
    if not ReadBits(FBr, 3, N) then
      Exit(BROTLI_NEEDS_MORE_INPUT);
    if N = 0 then
    begin
      Value := 1;
      FUint8State := usNone;
      Exit(BROTLI_OK);
    end;
    Value := N;
    FUint8State := usLong;
  end;
  if not ReadBits(FBr, Value, N) then
    Exit(BROTLI_NEEDS_MORE_INPUT);
  Value := 1 shl Value + N;
  FUint8State := usNone;
  Result := BROTLI_OK;
end;

{ the length and the flags of a meta-block }
function TBrotliDecoder.DecodeMetaBlockLength: Integer;
var
  N: LongInt;
begin
  while True do
    case FHeaderState of
      hsNone:
        begin
          if not ReadBits(FBr, 1, N) then
            Exit(BROTLI_NEEDS_MORE_INPUT);
          FIsLastMetablock := N <> 0;
          FRemainingLen := 0;
          FIsUncompressed := False;
          FIsMetadata := False;
          if FIsLastMetablock then
            FHeaderState := hsEmpty
          else
            FHeaderState := hsNibbles;
        end;
      hsEmpty:
        begin
          if not ReadBits(FBr, 1, N) then
            Exit(BROTLI_NEEDS_MORE_INPUT);
          if N <> 0 then
          begin
            FHeaderState := hsNone;
            Exit(BROTLI_OK);
          end;
          FHeaderState := hsNibbles;
        end;
      hsNibbles:
        begin
          if not ReadBits(FBr, 2, N) then
            Exit(BROTLI_NEEDS_MORE_INPUT);
          FSizeNibbles := N + 4;
          FLoopCounter := 0;
          if N = 3 then
          begin
            FIsMetadata := True;
            FHeaderState := hsReserved;
          end
          else
            FHeaderState := hsSize;
        end;
      hsSize:
        begin
          while FLoopCounter < FSizeNibbles do
          begin
            if not ReadBits(FBr, 4, N) then
              Exit(BROTLI_NEEDS_MORE_INPUT);
            if (FLoopCounter + 1 = FSizeNibbles) and (FSizeNibbles > 4) and
              (N = 0) then
              Exit(BROTLI_ERROR_EXUBERANT_NIBBLE);
            FRemainingLen := FRemainingLen or N shl (FLoopCounter * 4);
            Inc(FLoopCounter);
          end;
          FHeaderState := hsUncompressed;
        end;
      hsUncompressed:
        begin
          if not FIsLastMetablock then
          begin
            if not ReadBits(FBr, 1, N) then
              Exit(BROTLI_NEEDS_MORE_INPUT);
            FIsUncompressed := N <> 0;
          end;
          Inc(FRemainingLen);
          FHeaderState := hsNone;
          Exit(BROTLI_OK);
        end;
      hsReserved:
        begin
          if not ReadBits(FBr, 1, N) then
            Exit(BROTLI_NEEDS_MORE_INPUT);
          if N <> 0 then
            Exit(BROTLI_ERROR_RESERVED);
          FHeaderState := hsBytes;
        end;
      hsBytes:
        begin
          if not ReadBits(FBr, 2, N) then
            Exit(BROTLI_NEEDS_MORE_INPUT);
          if N = 0 then
          begin
            FHeaderState := hsNone;
            Exit(BROTLI_OK);
          end;
          FSizeNibbles := N;
          FHeaderState := hsMetadata;
        end;
      hsMetadata:
        begin
          while FLoopCounter < FSizeNibbles do
          begin
            if not ReadBits(FBr, 8, N) then
              Exit(BROTLI_NEEDS_MORE_INPUT);
            if (FLoopCounter + 1 = FSizeNibbles) and (FSizeNibbles > 1) and
              (N = 0) then
              Exit(BROTLI_ERROR_EXUBERANT_META_NIBBLE);
            FRemainingLen := FRemainingLen or N shl (FLoopCounter * 8);
            Inc(FLoopCounter);
          end;
          Inc(FRemainingLen);
          FHeaderState := hsNone;
          Exit(BROTLI_OK);
        end;
    end;
end;

{ ---- reading codes ---- }

{ FSymbol + 1 different symbols }
function TBrotliDecoder.ReadSimpleHuffmanSymbols(AlphabetSize: LongInt):
  Integer;
var
  MaxBits, I, K, V: LongInt;
begin
  MaxBits := 0;
  while (AlphabetSize - 1) shr MaxBits <> 0 do
    Inc(MaxBits);
  while FSubLoopCounter <= FSymbol do
  begin
    if not ReadBits(FBr, MaxBits, V) then
    begin
      FHuffmanState := fsSimpleRead;
      Exit(BROTLI_NEEDS_MORE_INPUT);
    end;
    if V >= AlphabetSize then
      Exit(BROTLI_ERROR_SIMPLE_HUFFMAN_ALPHABET);
    FSymbolLists[FSubLoopCounter] := V;
    Inc(FSubLoopCounter);
  end;
  for I := 0 to FSymbol - 1 do
    for K := I + 1 to FSymbol do
      if FSymbolLists[I] = FSymbolLists[K] then
        Exit(BROTLI_ERROR_SIMPLE_HUFFMAN_SAME);
  Result := BROTLI_OK;
end;

procedure TBrotliDecoder.SingleCodeLength(CodeLen: LongInt);
begin
  FRepeat := 0;
  if CodeLen <> 0 then
  begin
    FSymbolLists[16 + FNextSymbol[CodeLen]] := FSymbol;
    FNextSymbol[CodeLen] := FSymbol;
    FPrevCodeLen := CodeLen;
    Dec(FSpace, 32768 shr CodeLen);
    Inc(FHistogram[CodeLen]);
  end;
  Inc(FSymbol);
end;

procedure TBrotliDecoder.RepeatedCodeLength(CodeLen, RepeatDelta,
  AlphabetSize: LongInt);
var
  OldRepeat, ExtraBits, NewLen, Finish, Next: LongInt;
begin
  { of 17, that repeats 0 }
  ExtraBits := 3;
  NewLen := 0;
  if CodeLen = REPEAT_PREVIOUS then
  begin
    NewLen := FPrevCodeLen;
    ExtraBits := 2;
  end;
  if FRepeatCodeLen <> NewLen then
  begin
    FRepeat := 0;
    FRepeatCodeLen := NewLen;
  end;
  OldRepeat := FRepeat;
  if FRepeat > 0 then
    FRepeat := (FRepeat - 2) shl ExtraBits;
  Inc(FRepeat, RepeatDelta + 3);
  RepeatDelta := FRepeat - OldRepeat;
  if FSymbol + RepeatDelta > AlphabetSize then
  begin
    FSymbol := AlphabetSize;
    FSpace := $FFFFF;
    Exit;
  end;
  if FRepeatCodeLen = 0 then
  begin
    Inc(FSymbol, RepeatDelta);
    Exit;
  end;
  Finish := FSymbol + RepeatDelta;
  Next := FNextSymbol[FRepeatCodeLen];
  while FSymbol < Finish do
  begin
    FSymbolLists[16 + Next] := FSymbol;
    Next := FSymbol;
    Inc(FSymbol);
  end;
  FNextSymbol[FRepeatCodeLen] := Next;
  Dec(FSpace, RepeatDelta shl (15 - FRepeatCodeLen));
  Inc(FHistogram[FRepeatCodeLen], RepeatDelta);
end;

{ SafeReadSymbolCodeLengths. FSpace is less than 0 where it wraps in C. }
function TBrotliDecoder.ReadSymbolCodeLengths(AlphabetSize: LongInt):
  Integer;
var
  Code: THuffmanCode;
  ExtraBits, RepeatDelta: LongInt;
begin
  while (FSymbol < AlphabetSize) and (FSpace <> 0) do
  begin
    { at most 5 bits of code and 3 more; with fewer it is still tried }
    Need(FBr, 8);
    Code := FLengthTable[Bits(FBr, MAX_LENGTH_CODE_LENGTH)];
    if Code.Bits > FBr.BitPos then
      Exit(BROTLI_NEEDS_MORE_INPUT);
    if Code.Value < REPEAT_PREVIOUS then
    begin
      DropBits(FBr, Code.Bits);
      SingleCodeLength(Code.Value);
    end
    else
    begin
      ExtraBits := Code.Value - 14;
      if Code.Bits + ExtraBits > FBr.BitPos then
        Exit(BROTLI_NEEDS_MORE_INPUT);
      DropBits(FBr, Code.Bits);
      RepeatDelta := Bits(FBr, ExtraBits);
      DropBits(FBr, ExtraBits);
      RepeatedCodeLength(Code.Value, RepeatDelta, AlphabetSize);
    end;
  end;
  Result := BROTLI_OK;
end;

{ 15 to 18 lengths with the fixed code; FRepeat counts the codes }
function TBrotliDecoder.ReadCodeLengthCodeLengths: Integer;
var
  Index, V: LongInt;
begin
  while FSubLoopCounter < LENGTH_CODES do
  begin
    Need(FBr, 4);
    Index := Bits(FBr, 4);
    if CODE_LENGTH_PREFIX_LENGTH[Index] > FBr.BitPos then
    begin
      FHuffmanState := fsComplex;
      Exit(BROTLI_NEEDS_MORE_INPUT);
    end;
    V := CODE_LENGTH_PREFIX_VALUE[Index];
    DropBits(FBr, CODE_LENGTH_PREFIX_LENGTH[Index]);
    FCodeLengths[CODE_LENGTH_ORDER[FSubLoopCounter]] := V;
    Inc(FSubLoopCounter);
    if V <> 0 then
    begin
      Dec(FSpace, 32 shr V);
      Inc(FRepeat);
      Inc(FHistogram[V]);
      if FSpace <= 0 then
        Break;
    end;
  end;
  if (FRepeat <> 1) and (FSpace <> 0) then
    Exit(BROTLI_ERROR_CL_SPACE);
  Result := BROTLI_OK;
end;

{ Reads a code and makes its table. There are 2 kinds: codes with 1 to 4
  symbols, that are given directly; and codes whose lengths are coded with
  another code. }
function TBrotliDecoder.ReadHuffmanCode(AlphabetSize: LongInt;
  Table: PHuffmanCode; out TableSize: LongInt): Integer;
var
  I, N: LongInt;
begin
  TableSize := 1 shl TABLE_BITS;
  while True do
    case FHuffmanState of
      fsNone:
        begin
          if not ReadBits(FBr, 2, FSubLoopCounter) then
            Exit(BROTLI_NEEDS_MORE_INPUT);
          { 1 for a simple code; else as many lengths are left out }
          if FSubLoopCounter = 1 then
            FHuffmanState := fsSimpleSize
          else
          begin
            FSpace := 32;
            FRepeat := 0;
            FillChar(FHistogram, SizeOf(FHistogram), 0);
            FillChar(FCodeLengths, SizeOf(FCodeLengths), 0);
            FHuffmanState := fsComplex;
          end;
        end;
      fsSimpleSize:
        begin
          if not ReadBits(FBr, 2, FSymbol) then
            Exit(BROTLI_NEEDS_MORE_INPUT);
          FSubLoopCounter := 0;
          FHuffmanState := fsSimpleRead;
        end;
      fsSimpleRead:
        begin
          Result := ReadSimpleHuffmanSymbols(AlphabetSize);
          if Result <> BROTLI_OK then
            Exit;
          FHuffmanState := fsSimpleBuild;
        end;
      fsSimpleBuild:
        begin
          if FSymbol = 3 then
          begin
            if not ReadBits(FBr, 1, N) then
              Exit(BROTLI_NEEDS_MORE_INPUT);
            Inc(FSymbol, N);
          end;
          BuildSimpleTable(Table, @FSymbolLists[0], FSymbol);
          FHuffmanState := fsNone;
          Exit(BROTLI_OK);
        end;
      fsComplex:
        begin
          Result := ReadCodeLengthCodeLengths;
          if Result <> BROTLI_OK then
            Exit;
          BuildLengthsTable(@FLengthTable[0], @FCodeLengths[0],
            @FHistogram[0]);
          FillChar(FHistogram, SizeOf(FHistogram), 0);
          for I := 0 to MAX_CODE_LENGTH do
          begin
            FNextSymbol[I] := I - (MAX_CODE_LENGTH + 1);
            FSymbolLists[I] := $FFFF;
          end;
          FSymbol := 0;
          FPrevCodeLen := INITIAL_REPEATED;
          FRepeat := 0;
          FRepeatCodeLen := 0;
          FSpace := 32768;
          FHuffmanState := fsLengthSymbols;
        end;
      fsLengthSymbols:
        begin
          Result := ReadSymbolCodeLengths(AlphabetSize);
          if Result <> BROTLI_OK then
            Exit;
          if FSpace <> 0 then
            Exit(BROTLI_ERROR_HUFFMAN_SPACE);
          TableSize := BuildTable(Table, @FSymbolLists[16], @FHistogram[0]);
          FHuffmanState := fsNone;
          Exit(BROTLI_OK);
        end;
    end;
end;

function TBrotliDecoder.ReadBlockLength(out Value: LongInt;
  Table: PHuffmanCode): Boolean;
var
  Extra: LongInt;
begin
  Value := 0;
  if not FBlockLengthSuffix then
    if not ReadSymbol(Table, FBr, FBlockLengthIndex) then
      Exit(False);
  FBlockLengthSuffix := not ReadBits(FBr,
    BLOCK_LENGTH_BITS[FBlockLengthIndex], Extra);
  if FBlockLengthSuffix then
    Exit(False);
  Value := BLOCK_LENGTH_OFFSET[FBlockLengthIndex] + Extra;
  Result := True;
end;

{ InverseMoveToFrontTransform: every number of the map is the place in a
  list, in which what was used last is moved to the front }
procedure TBrotliDecoder.InverseMoveToFront(Map: PByte; Size: LongInt);
var
  List: array[0..255] of Byte;
  I: LongInt;
  Place, Value: Byte;
begin
  for I := 0 to 255 do
    List[I] := I;
  for I := 0 to Size - 1 do
  begin
    Place := Map[I];
    Value := List[Place];
    Map[I] := Value;
    if Place > 0 then
    begin
      Move(List[0], List[1], Place);
      List[0] := Value;
    end;
  end;
end;

{ HuffmanTreeGroupDecode }
function TBrotliDecoder.DecodeTreeGroup(var Group: THuffmanTreeGroup):
  Integer;
var
  TableSize: LongInt;
begin
  if not FInTreeGroup then
  begin
    FNextCode := @Group.Codes[0];
    FTreeIndex := 0;
    FInTreeGroup := True;
  end;
  while FTreeIndex < Group.Count do
  begin
    Result := ReadHuffmanCode(Group.AlphabetSize, FNextCode, TableSize);
    if Result <> BROTLI_OK then
      Exit;
    Group.Trees[FTreeIndex] := FNextCode;
    Inc(FNextCode, TableSize);
    Inc(FTreeIndex);
  end;
  FInTreeGroup := False;
  Result := BROTLI_OK;
end;

{ The map says which code there is for a context. "0" values can be run-length
  coded, and the whole can be transformed by InverseMoveToFront. }
function TBrotliDecoder.DecodeContextMap(Size: LongInt;
  var NumTrees: LongInt; Map: PByte): Integer;
var
  N, TableSize: LongInt;
begin
  while True do
    case FMapState of
      msNone:
        begin
          Result := DecodeVarLenUint8(NumTrees);
          if Result <> BROTLI_OK then
            Exit;
          Inc(NumTrees);
          FContextIndex := 0;
          if NumTrees <= 1 then
          begin
            FillChar(Map^, Size, 0);
            Exit(BROTLI_OK);
          end;
          FMapState := msReadPrefix;
        end;
      msReadPrefix:
        begin
          { the code that follows has at least 4 bits }
          if not Need(FBr, 5) then
            Exit(BROTLI_NEEDS_MORE_INPUT);
          N := Bits(FBr, 5);
          if N and 1 <> 0 then
          begin
            FMaxRunLengthPrefix := N shr 1 + 1;
            DropBits(FBr, 5);
          end
          else
          begin
            FMaxRunLengthPrefix := 0;
            DropBits(FBr, 1);
          end;
          FMapState := msHuffman;
        end;
      msHuffman:
        begin
          Result := ReadHuffmanCode(NumTrees + FMaxRunLengthPrefix,
            @FContextMapTable[0], TableSize);
          if Result <> BROTLI_OK then
            Exit;
          FCode := -1;
          FMapState := msDecode;
        end;
      msDecode:
        begin
          while (FContextIndex < Size) or (FCode >= 0) do
          begin
            if FCode < 0 then
              if not ReadSymbol(@FContextMapTable[0], FBr, FCode) then
              begin
                FCode := -1;
                Exit(BROTLI_NEEDS_MORE_INPUT);
              end;
            if (FCode = 0) or (FCode > FMaxRunLengthPrefix) then
            begin
              if FCode > 0 then
                Dec(FCode, FMaxRunLengthPrefix);
              Map[FContextIndex] := FCode;
              Inc(FContextIndex);
            end
            else
            begin
              if not ReadBits(FBr, FCode, N) then
                Exit(BROTLI_NEEDS_MORE_INPUT);
              Inc(N, 1 shl FCode);
              if FContextIndex + N > Size then
                Exit(BROTLI_ERROR_CONTEXT_MAP_REPEAT);
              FillChar(Map[FContextIndex], N, 0);
              Inc(FContextIndex, N);
            end;
            FCode := -1;
          end;
          FMapState := msTransform;
        end;
      msTransform:
        begin
          if not ReadBits(FBr, 1, N) then
            Exit(BROTLI_NEEDS_MORE_INPUT);
          if N <> 0 then
            InverseMoveToFront(Map, Size);
          FMapState := msNone;
          Exit(BROTLI_OK);
        end;
    end;
end;

{ ---- types of blocks ---- }

function TBrotliDecoder.DecodeBlockTypeAndLength(TreeType: Integer):
  Integer;
var
  Memento: TBrotliBitReader;
  MaxBlockType, BlockType, Len: LongInt;
begin
  MaxBlockType := FNumBlockTypes[TreeType];
  if MaxBlockType <= 1 then
    Exit(BROTLI_ERROR_BLOCK_SWITCH);
  Memento := FBr;
  if not ReadSymbol(@FBlockTypeTrees[TreeType * HUFFMAN_MAX_SIZE_258], FBr,
    BlockType) then
    Exit(BROTLI_NEEDS_MORE_INPUT);
  if not ReadBlockLength(Len,
    @FBlockLenTrees[TreeType * HUFFMAN_MAX_SIZE_26]) then
  begin
    FBlockLengthSuffix := False;
    Restore(Memento);
    Exit(BROTLI_NEEDS_MORE_INPUT);
  end;
  FBlockLength[TreeType] := Len;
  case BlockType of
    0: BlockType := FBlockTypeRb[TreeType * 2];
    1: BlockType := FBlockTypeRb[TreeType * 2 + 1] + 1;
  else
    Dec(BlockType, 2);
  end;
  if BlockType >= MaxBlockType then
    Dec(BlockType, MaxBlockType);
  FBlockTypeRb[TreeType * 2] := FBlockTypeRb[TreeType * 2 + 1];
  FBlockTypeRb[TreeType * 2 + 1] := BlockType;
  Result := BROTLI_OK;
end;

procedure TBrotliDecoder.DetectTrivialContexts;
var
  I, J: LongInt;
  Map: PByte;
begin
  for I := 0 to FNumBlockTypes[0] - 1 do
  begin
    Map := @FContextMap[I shl LITERAL_CONTEXT_BITS];
    J := 1;
    while (J < 1 shl LITERAL_CONTEXT_BITS) and (Map[J] = Map[0]) do
      Inc(J);
    FTrivialContexts[I] := J = 1 shl LITERAL_CONTEXT_BITS;
  end;
end;

procedure TBrotliDecoder.PrepareLiteralDecoding;
var
  BlockType: LongInt;
begin
  BlockType := FBlockTypeRb[1];
  FContextMapSlice := @FContextMap[BlockType shl LITERAL_CONTEXT_BITS];
  FTrivialLiteralContext := FTrivialContexts[BlockType];
  FLiteralTree := FLiteralGroup.Trees[FContextMapSlice[0]];
  FContextLookup := @ContextTable[FContextModes[BlockType] and 3, 0];
end;

{ DecodeLiteralBlockSwitch and the others }
function TBrotliDecoder.DecodeBlockSwitch(TreeType: Integer): Integer;
begin
  Result := DecodeBlockTypeAndLength(TreeType);
  if Result <> BROTLI_OK then
    Exit;
  case TreeType of
    0: PrepareLiteralDecoding;
    1: FCommandTree := FInsertCopyGroup.Trees[FBlockTypeRb[3]];
  else
    FDistContextMapSlice :=
      @FDistContextMap[FBlockTypeRb[5] shl DISTANCE_CONTEXT_BITS];
    FDistTreeIndex := FDistContextMapSlice[FDistanceContext];
  end;
end;

{ ---- the ring buffer ---- }

function TBrotliDecoder.UnwrittenBytes(Wrap: Boolean): UInt64;
var
  Pos: LongInt;
begin
  Pos := FPos;
  if Wrap and (Pos > FRingBufferSize) then
    Pos := FRingBufferSize;
  Result := FRoundtrips * UInt64(FRingBufferSize) + UInt64(Pos) -
    FPartialPosOut;
end;

{ Gives BROTLI_NEEDS_MORE_OUTPUT only if there is more to write, and either
  the ring buffer is as large as the window or Force is True. }
function TBrotliDecoder.WriteRingBuffer(var AvailOut: SizeUInt;
  var NextOut: PByte; Force: Boolean): Integer;
var
  ToWrite, Written: UInt64;
begin
  ToWrite := UnwrittenBytes(True);
  Written := AvailOut;
  if Written > ToWrite then
    Written := ToWrite;
  if FRemainingLen < 0 then
    Exit(BROTLI_ERROR_BLOCK_LENGTH_1);
  if Written > 0 then
  begin
    Move(FRingBuffer[SizeInt(FPartialPosOut and
      UInt64(FRingBufferSize - 1))], NextOut^, Written);
    Inc(NextOut, Written);
    Dec(AvailOut, Written);
    Inc(FPartialPosOut, Written);
  end;
  Result := BROTLI_OK;
  if Written < ToWrite then
  begin
    if (FRingBufferSize = 1 shl FWindowBits) or Force then
      Result := BROTLI_NEEDS_MORE_OUTPUT;
    Exit;
  end;
  { wrap the ring buffer only if it has its full size }
  if (FRingBufferSize = 1 shl FWindowBits) and (FPos >= FRingBufferSize)
    then
  begin
    Dec(FPos, FRingBufferSize);
    Inc(FRoundtrips);
    FShouldWrap := FPos <> 0;
  end;
end;

{ what was written after the end goes to the start }
procedure TBrotliDecoder.WrapRingBuffer;
begin
  if FShouldWrap then
  begin
    Move(FRingBuffer[FRingBufferSize], FRingBuffer^, FPos);
    FShouldWrap := False;
  end;
end;

{ The last two bytes are 0, so that the contexts of the first bytes are
  found as all others. }
procedure TBrotliDecoder.EnsureRingBuffer;
begin
  if FRingBufferSize = FNewRingBufferSize then
    Exit;
  ReAllocMem(FRingBuffer, FNewRingBufferSize + WRITE_AHEAD_SLACK);
  FRingBuffer[FNewRingBufferSize - 2] := 0;
  FRingBuffer[FNewRingBufferSize - 1] := 0;
  FRingBufferSize := FNewRingBufferSize;
end;

{ the smallest one that is enough }
procedure TBrotliDecoder.CalculateRingBufferSize;
var
  MinSize, OutputSize: LongInt;
begin
  if (FRingBufferSize = 1 shl FWindowBits) or FIsMetadata then
    Exit;
  { at least 2 bytes are needed for the contexts }
  MinSize := FRingBufferSize;
  if MinSize = 0 then
    MinSize := 1024;
  OutputSize := FRemainingLen;
  if FRingBuffer <> nil then
    Inc(OutputSize, FPos);
  if MinSize < OutputSize then
    MinSize := OutputSize;
  FNewRingBufferSize := 1 shl FWindowBits;
  while FNewRingBufferSize shr 1 >= MinSize do
    FNewRingBufferSize := FNewRingBufferSize shr 1;
end;

function TBrotliDecoder.SkipMetadataBlock: Integer;
var
  Count: SizeInt;
begin
  while FRemainingLen > 0 do
  begin
    if FBr.BitPos >= 8 then
    begin
      DropBits(FBr, 8);
      Dec(FRemainingLen);
      Continue;
    end;
    Count := FBr.Last - FBr.Next;
    if Count = 0 then
      Exit(BROTLI_NEEDS_MORE_INPUT);
    if Count > FRemainingLen then
      Count := FRemainingLen;
    Inc(FBr.Next, Count);
    Dec(FRemainingLen, Count);
  end;
  Result := BROTLI_OK;
end;

function TBrotliDecoder.CopyUncompressedBlock(var AvailOut: SizeUInt;
  var NextOut: PByte): Integer;
var
  Count: SizeInt;
begin
  EnsureRingBuffer;
  while True do
  begin
    if not FUncompressedWrite then
    begin
      Count := RemainingBytes(FBr);
      if Count > FRemainingLen then
        Count := FRemainingLen;
      if FPos + Count > FRingBufferSize then
        Count := FRingBufferSize - FPos;
      CopyBytes(@FRingBuffer[FPos], FBr, Count);
      Inc(FPos, Count);
      Dec(FRemainingLen, Count);
      if FPos < 1 shl FWindowBits then
      begin
        if FRemainingLen = 0 then
          Exit(BROTLI_OK);
        Exit(BROTLI_NEEDS_MORE_INPUT);
      end;
      FUncompressedWrite := True;
    end;
    Result := WriteRingBuffer(AvailOut, NextOut, False);
    if Result <> BROTLI_OK then
      Exit;
    if FRingBufferSize = 1 shl FWindowBits then
      FMaxDistance := FMaxBackwardDistance;
    FUncompressedWrite := False;
  end;
end;

function TBrotliDecoder.ReadContextModes: Integer;
var
  N: LongInt;
begin
  while FLoopCounter < FNumBlockTypes[0] do
  begin
    if not ReadBits(FBr, 2, N) then
      Exit(BROTLI_NEEDS_MORE_INPUT);
    FContextModes[FLoopCounter] := N;
    Inc(FLoopCounter);
  end;
  Result := BROTLI_OK;
end;

{ ---- distances ---- }

{ one of the 16 codes that stand for a distance that was used before }
procedure TBrotliDecoder.TakeDistanceFromRingBuffer;
var
  Base, IndexDelta: LongInt;
begin
  if FDistanceCode <= 3 then
  begin
    { so that a word of the dictionary does not move the ring twice }
    FDistanceContext := 1 shr FDistanceCode;
    FDistanceCode := FDistRb[(FDistRbIdx - (FDistanceCode - 3)) and 3];
    Dec(FDistRbIdx, FDistanceContext);
    Exit;
  end;
  if FDistanceCode < 10 then
  begin
    IndexDelta := 3;
    Base := FDistanceCode - 4;
  end
  else
  begin
    IndexDelta := 2;
    Base := FDistanceCode - 10;
  end;
  { one of six values of 4 bits }
  FDistanceCode := FDistRb[(FDistRbIdx + IndexDelta) and 3] +
    ($605142 shr (4 * Base)) and $F - 3;
  if FDistanceCode <= 0 then
    { that will soon be an error }
    FDistanceCode := $7FFFFFFF;
end;

{ for every code of a distance the extra bits and the smallest distance }
procedure TBrotliDecoder.CalculateDistanceLut;
var
  Postfix, I, J, ExtraBits, Half, Base: LongInt;
begin
  Postfix := 1 shl FDistancePostfixBits;
  I := NUM_DISTANCE_SHORT_CODES;
  { direct codes }
  for J := 1 to FNumDirectDistanceCodes do
  begin
    FDistExtraBits[I] := 0;
    FDistOffset[I] := J;
    Inc(I);
  end;
  { regular codes }
  ExtraBits := 1;
  Half := 0;
  while I < FDistanceGroup.AlphabetSize do
  begin
    Base := FNumDirectDistanceCodes +
      (((2 + Half) shl ExtraBits - 4) shl FDistancePostfixBits) + 1;
    for J := 0 to Postfix - 1 do
    begin
      FDistExtraBits[I] := ExtraBits;
      FDistOffset[I] := Base + J;
      Inc(I);
    end;
    Inc(ExtraBits, Half);
    Half := Half xor 1;
  end;
end;

{ ReadDistance and SafeReadDistance; only the latter can give False }
function TBrotliDecoder.ReadDistance(Safe: Boolean): Boolean;
var
  Memento: TBrotliBitReader;
  Tree: PHuffmanCode;
  Code, Extra: LongInt;
begin
  Tree := FDistanceGroup.Trees[FDistTreeIndex];
  Memento := FBr;
  if not Safe then
    Code := ReadSymbolFast(Tree, FBr)
  else if not ReadSymbol(Tree, FBr, Code) then
    Exit(False);
  FDistanceContext := 0;
  Result := True;
  if Code < NUM_DISTANCE_SHORT_CODES then
  begin
    FDistanceCode := Code;
    TakeDistanceFromRingBuffer;
  end
  else
  begin
    if not Safe then
      Extra := ReadBitsFast(FBr, FDistExtraBits[Code])
    else if not ReadBits(FBr, FDistExtraBits[Code], Extra) then
    begin
      Restore(Memento);
      Exit(False);
    end;
    FDistanceCode := FDistOffset[Code] + Extra shl FDistancePostfixBits;
  end;
  Dec(FBlockLength[2]);
end;

{ ---- commands ---- }

{ ReadCommand and SafeReadCommand; only the latter can give False }
function TBrotliDecoder.ReadCommand(Safe: Boolean;
  out InsertLength: LongInt): Boolean;
var
  Memento: TBrotliBitReader;
  Code, InsertExtra, CopyExtra: LongInt;
  Command: ^TCommand;
begin
  InsertLength := 0;
  Memento := FBr;
  if not Safe then
    Code := ReadSymbolFast(FCommandTree, FBr)
  else if not ReadSymbol(FCommandTree, FBr, Code) then
    Exit(False);
  Command := @Commands[Code];
  FDistanceCode := Command^.DistanceCode;
  FDistanceContext := Command^.Context;
  FDistTreeIndex := FDistContextMapSlice[FDistanceContext];
  if not Safe then
  begin
    InsertExtra := 0;
    if Command^.InsertLenExtraBits <> 0 then
      InsertExtra := ReadBitsFast(FBr, Command^.InsertLenExtraBits);
    CopyExtra := ReadBitsFast(FBr, Command^.CopyLenExtraBits);
  end
  else if not (ReadBits(FBr, Command^.InsertLenExtraBits, InsertExtra) and
    ReadBits(FBr, Command^.CopyLenExtraBits, CopyExtra)) then
  begin
    Restore(Memento);
    Exit(False);
  end;
  FCopyLength := Command^.CopyLenOffset + CopyExtra;
  Dec(FBlockLength[1]);
  InsertLength := Command^.InsertLenOffset + InsertExtra;
  Result := True;
end;

{ Up to Count literals of one block to Pos, as long as there is enough input
  to read fast. Gives their number. }
function TBrotliDecoder.ReadLiterals(Pos, Count: LongInt): LongInt;
var
  { the reader of bits, for the processor }
  Val: UInt64;
  BitPos: LongInt;
  Next, Guard: PByte;
  Dest, Finish: PByte;
  Table, Code: PHuffmanCode;
  Slice, Lookup: PByte;
  Trees: ^PHuffmanCode;
  P1, P2: Byte;
begin
  Val := FBr.Val;
  BitPos := FBr.BitPos;
  Next := FBr.Next;
  Guard := FBr.Guard;
  Dest := FRingBuffer + Pos;
  Finish := Dest + Count;
  if FTrivialLiteralContext then
  begin
    Table := FLiteralTree;
    while (Dest < Finish) and (Next < Guard) do
    begin
      if BitPos <= 32 then
      begin
        Val := Val or
          (UInt64(LEtoN(unaligned(PLongWord(Next)^))) shl BitPos);
        Inc(BitPos, 32);
        Inc(Next, 4);
      end;
      Code := Table + (Val and TABLE_MASK);
      if Code^.Bits > TABLE_BITS then
      begin
        Val := Val shr TABLE_BITS;
        Dec(BitPos, TABLE_BITS);
        Inc(Code, Code^.Value +
          Val and ((UInt64(1) shl (Code^.Bits - TABLE_BITS)) - 1));
      end;
      Val := Val shr Code^.Bits;
      Dec(BitPos, Code^.Bits);
      Dest^ := Byte(Code^.Value);
      Inc(Dest);
      { there are 17 more bits }
      if Dest = Finish then
        Break;
      Code := Table + (Val and TABLE_MASK);
      if Code^.Bits > TABLE_BITS then
      begin
        Val := Val shr TABLE_BITS;
        Dec(BitPos, TABLE_BITS);
        Inc(Code, Code^.Value +
          Val and ((UInt64(1) shl (Code^.Bits - TABLE_BITS)) - 1));
      end;
      Val := Val shr Code^.Bits;
      Dec(BitPos, Code^.Bits);
      Dest^ := Byte(Code^.Value);
      Inc(Dest);
    end;
  end
  else
  begin
    Slice := FContextMapSlice;
    Lookup := FContextLookup;
    Trees := @FLiteralGroup.Trees[0];
    P1 := FRingBuffer[(Pos - 1) and (FRingBufferSize - 1)];
    P2 := FRingBuffer[(Pos - 2) and (FRingBufferSize - 1)];
    while (Dest < Finish) and (Next < Guard) do
    begin
      if BitPos <= 32 then
      begin
        Val := Val or
          (UInt64(LEtoN(unaligned(PLongWord(Next)^))) shl BitPos);
        Inc(BitPos, 32);
        Inc(Next, 4);
      end;
      Code := Trees[Slice[Lookup[P1] or Lookup[256 + P2]]] +
        (Val and TABLE_MASK);
      if Code^.Bits > TABLE_BITS then
      begin
        Val := Val shr TABLE_BITS;
        Dec(BitPos, TABLE_BITS);
        Inc(Code, Code^.Value +
          Val and ((UInt64(1) shl (Code^.Bits - TABLE_BITS)) - 1));
      end;
      Val := Val shr Code^.Bits;
      Dec(BitPos, Code^.Bits);
      P2 := P1;
      P1 := Byte(Code^.Value);
      Dest^ := P1;
      Inc(Dest);
    end;
  end;
  FBr.Val := Val;
  FBr.BitPos := BitPos;
  FBr.Next := Next;
  Result := Dest - (FRingBuffer + Pos);
end;

{ the same as long as there is enough input at all }
function TBrotliDecoder.ReadLiteralsSafe(Pos, Count: LongInt): LongInt;
var
  Tree: PHuffmanCode;
  Value: LongInt;
  P1, P2: Byte;
begin
  Result := 0;
  P1 := FRingBuffer[(Pos - 1) and (FRingBufferSize - 1)];
  P2 := FRingBuffer[(Pos - 2) and (FRingBufferSize - 1)];
  while Result < Count do
  begin
    Tree := FLiteralTree;
    if not FTrivialLiteralContext then
      Tree := FLiteralGroup.Trees[FContextMapSlice[FContextLookup[P1] or
        FContextLookup[256 + P2]]];
    if not ReadSymbol(Tree, FBr, Value) then
      Exit;
    P2 := P1;
    P1 := Byte(Value);
    FRingBuffer[Pos + Result] := P1;
    Inc(Result);
  end;
end;

{ The word that a distance beyond the window stands for, changed by a
  transform }
function TBrotliDecoder.CopyDictionaryWord(Pos: LongInt;
  out Written: LongInt): Integer;
var
  Address, Shift, Index: LongInt;
  Source: PByte;
begin
  Written := 0;
  if (FCopyLength < MIN_WORD_LENGTH) or (FCopyLength > MAX_WORD_LENGTH) then
    Exit(BROTLI_ERROR_DICTIONARY);
  Address := FDistanceCode - FMaxDistance - 1;
  Shift := WORD_SIZE_BITS[FCopyLength];
  Index := Address shr Shift;
  { the ring of the distances was not to be moved }
  Inc(FDistRbIdx, FDistanceContext);
  if Index >= NUM_TRANSFORMS then
    Exit(BROTLI_ERROR_TRANSFORM);
  Source := DictionaryWords + WORD_OFFSETS[FCopyLength] +
    (Address and (1 shl Shift - 1)) * FCopyLength;
  Written := TransformWord(FRingBuffer + Pos, Source, FCopyLength, Index);
  if (Written = 0) and (FDistanceCode <= 120) then
    Exit(BROTLI_ERROR_TRANSFORM);
  Result := BROTLI_OK;
end;

{ Copies from FDistanceCode bytes before, in the ring; to the end of the ring
  at most }
procedure TBrotliDecoder.CopyBack(Pos, Count: LongInt);
var
  Source, Step: LongInt;
begin
  Source := (Pos - FDistanceCode) and (FRingBufferSize - 1);
  while Count > 0 do
  begin
    Step := Count;
    if Source >= Pos then
    begin
      { up to the end of the ring, and then from its start on }
      if Step > FRingBufferSize - Source then
        Step := FRingBufferSize - Source;
      Move(FRingBuffer[Source], FRingBuffer[Pos], Step);
      Source := (Source + Step) and (FRingBufferSize - 1);
    end
    else
    begin
      { what is between is repeated, so that twice as much can be copied the
        next time }
      if Step > Pos - Source then
        Step := Pos - Source;
      Move(FRingBuffer[Source], FRingBuffer[Pos], Step);
    end;
    Inc(Pos, Step);
    Dec(Count, Step);
  end;
end;

{ Safe is for the last bytes of the input. Else the result is
  BROTLI_NEEDS_MORE_INPUT when they are reached. }
function TBrotliDecoder.ProcessCommands(Safe: Boolean): Integer;
var
  Pos, Count, Steps, Got, Source: LongInt;
  Dest: PByte;
begin
  if not Safe then
  begin
    if FBr.Next >= FBr.Guard then
      Exit(BROTLI_NEEDS_MORE_INPUT);
    WarmUp(FBr);
  end;
  Result := BROTLI_OK;
  Pos := FPos;
  { literals or bytes that are still to copy }
  Count := FLoopCounter;
  while True do
    case FState of
      bsCommandBegin:
        begin
          if (not Safe) and (FBr.Next >= FBr.Guard) then
          begin
            Result := BROTLI_NEEDS_MORE_INPUT;
            Break;
          end;
          if FBlockLength[1] = 0 then
          begin
            Result := DecodeBlockSwitch(1);
            if Result <> BROTLI_OK then
              Break;
            Continue;
          end;
          { read the insert/copy length in the command }
          if not ReadCommand(Safe, Count) then
          begin
            Result := BROTLI_NEEDS_MORE_INPUT;
            Break;
          end;
          if Count = 0 then
            FState := bsCommandPostDecodeLiterals
          else
          begin
            Dec(FRemainingLen, Count);
            FState := bsCommandInner;
          end;
        end;
      bsCommandInner:
        begin
          { read the literals in the command }
          if (not Safe) and (FBr.Next >= FBr.Guard) then
          begin
            Result := BROTLI_NEEDS_MORE_INPUT;
            Break;
          end;
          if FBlockLength[0] = 0 then
          begin
            Result := DecodeBlockSwitch(0);
            if Result <> BROTLI_OK then
              Break;
            Continue;
          end;
          Steps := Count;
          if Steps > FBlockLength[0] then
            Steps := FBlockLength[0];
          if Steps > FRingBufferSize - Pos then
            Steps := FRingBufferSize - Pos;
          if Safe then
            Got := ReadLiteralsSafe(Pos, Steps)
          else
            Got := ReadLiterals(Pos, Steps);
          Inc(Pos, Got);
          Dec(Count, Got);
          Dec(FBlockLength[0], Got);
          if Pos = FRingBufferSize then
          begin
            FState := bsCommandInnerWrite;
            Break;
          end;
          if Safe and (Got < Steps) then
          begin
            Result := BROTLI_NEEDS_MORE_INPUT;
            Break;
          end;
          if Count > 0 then
            Continue;
          if FRemainingLen <= 0 then
          begin
            FState := bsMetablockDone;
            Break;
          end;
          FState := bsCommandPostDecodeLiterals;
        end;
      bsCommandPostDecodeLiterals:
        begin
          if (not Safe) and (FBr.Next >= FBr.Guard) then
          begin
            Result := BROTLI_NEEDS_MORE_INPUT;
            Break;
          end;
          if FDistanceCode >= 0 then
          begin
            { implicit distance case }
            FDistanceContext := Ord(FDistanceCode = 0);
            Dec(FDistRbIdx);
            FDistanceCode := FDistRb[FDistRbIdx and 3];
          end
          else
          begin
            { read the distance code, unless it was implicitly zero }
            if FBlockLength[2] = 0 then
            begin
              Result := DecodeBlockSwitch(2);
              if Result <> BROTLI_OK then
                Break;
            end;
            if not ReadDistance(Safe) then
            begin
              Result := BROTLI_NEEDS_MORE_INPUT;
              Break;
            end;
          end;
          if FMaxDistance <> FMaxBackwardDistance then
          begin
            FMaxDistance := FMaxBackwardDistance;
            if Pos < FMaxDistance then
              FMaxDistance := Pos;
          end;
          Count := FCopyLength;
          if FDistanceCode > FMaxDistance then
          begin
            { a word of the dictionary }
            if FDistanceCode > MAX_ALLOWED_DISTANCE then
              Exit(BROTLI_ERROR_DISTANCE);
            Result := CopyDictionaryWord(Pos, Got);
            if Result <> BROTLI_OK then
              Exit;
            Inc(Pos, Got);
            Dec(FRemainingLen, Got);
            if Pos >= FRingBufferSize then
            begin
              FState := bsCommandPostWrite1;
              Break;
            end;
          end
          else
          begin
            Source := (Pos - FDistanceCode) and (FRingBufferSize - 1);
            { update the recent distances cache }
            FDistRb[FDistRbIdx and 3] := FDistanceCode;
            FDistRbIdx := (FDistRbIdx + 1) and 3;
            Dec(FRemainingLen, Count);
            if ((Source + Count > Pos) and (Pos + Count > Source)) or
              (Pos + Count >= FRingBufferSize) or
              (Source + Count >= FRingBufferSize) then
            begin
              { the regions intersect, or one wraps }
              FState := bsCommandPostWrapCopy;
              Continue;
            end;
            Dest := FRingBuffer + Pos;
            { there is room for 16 bytes more }
            unaligned(PUint64Pair(Dest)^) :=
              unaligned(PUint64Pair(FRingBuffer + Source)^);
            if Count > 16 then
              Move(FRingBuffer[Source + 16], Dest[16], Count - 16);
            Inc(Pos, Count);
          end;
          if FRemainingLen <= 0 then
          begin
            { next metablock, if any }
            FState := bsMetablockDone;
            Break;
          end;
          FState := bsCommandBegin;
        end;
      bsCommandPostWrapCopy:
        begin
          Steps := Count;
          if Steps > FRingBufferSize - Pos then
            Steps := FRingBufferSize - Pos;
          CopyBack(Pos, Steps);
          Inc(Pos, Steps);
          Dec(Count, Steps);
          if (Steps > 0) and (Pos = FRingBufferSize) then
          begin
            FState := bsCommandPostWrite2;
            Break;
          end;
          if FRemainingLen <= 0 then
          begin
            FState := bsMetablockDone;
            Break;
          end;
          FState := bsCommandBegin;
        end;
    else
      Exit(BROTLI_ERROR_UNREACHABLE);
    end;
  FPos := Pos;
  FLoopCounter := Count;
end;

{ BrotliDecoderStateMetablockBegin }
procedure TBrotliDecoder.BeginMetablock;
var
  I: Integer;
begin
  FRemainingLen := 0;
  for I := 0 to 2 do
  begin
    FBlockLength[I] := BLOCK_SIZE_CAP;
    FNumBlockTypes[I] := 1;
    FBlockTypeRb[I * 2] := 1;
    FBlockTypeRb[I * 2 + 1] := 0;
  end;
  FDistTreeIndex := 0;
end;

{ One state of BrotliDecoderDecompressStream, but not bsDone }
function TBrotliDecoder.NextStep(var AvailOut: SizeUInt;
  var NextOut: PByte): Integer;
var
  N: LongInt;
begin
  Result := BROTLI_OK;
  case FState of
    bsUninited:
      begin
        if not WarmUp(FBr) then
          Exit(BROTLI_NEEDS_MORE_INPUT);
        Result := DecodeWindowBits;
        if Result = BROTLI_OK then
          FState := bsInitialize;
      end;
    bsInitialize:
      begin
        FMaxBackwardDistance := 1 shl FWindowBits - 16;
        FState := bsMetablockBegin;
      end;
    bsMetablockBegin:
      begin
        BeginMetablock;
        FState := bsMetablockHeader;
      end;
    bsMetablockHeader:
      begin
        Result := DecodeMetaBlockLength;
        if Result <> BROTLI_OK then
          Exit;
        if FIsMetadata or FIsUncompressed then
          if not JumpToByteBoundary(FBr) then
            Exit(BROTLI_ERROR_PADDING_1);
        if FIsMetadata then
          FState := bsMetadata
        else if FRemainingLen = 0 then
          FState := bsMetablockDone
        else
        begin
          CalculateRingBufferSize;
          if FIsUncompressed then
            FState := bsUncompressed
          else
            FState := bsBeforeCompressedMetablockHeader;
        end;
      end;
    bsBeforeCompressedMetablockHeader:
      begin
        FLoopCounter := 0;
        FSubLoopCounter := 0;
        FHuffmanState := fsNone;
        FInTreeGroup := False;
        FMapState := msNone;
        FState := bsHuffmanCode0;
      end;
    bsHuffmanCode0:
      begin
        if FLoopCounter >= 3 then
        begin
          FState := bsMetablockHeader2;
          Exit;
        end;
        Result := DecodeVarLenUint8(FNumBlockTypes[FLoopCounter]);
        if Result <> BROTLI_OK then
          Exit;
        Inc(FNumBlockTypes[FLoopCounter]);
        if FNumBlockTypes[FLoopCounter] < 2 then
          Inc(FLoopCounter)
        else
          FState := bsHuffmanCode1;
      end;
    bsHuffmanCode1:
      begin
        Result := ReadHuffmanCode(FNumBlockTypes[FLoopCounter] + 2,
          @FBlockTypeTrees[FLoopCounter * HUFFMAN_MAX_SIZE_258], N);
        if Result = BROTLI_OK then
          FState := bsHuffmanCode2;
      end;
    bsHuffmanCode2:
      begin
        Result := ReadHuffmanCode(NUM_BLOCK_LEN_SYMBOLS,
          @FBlockLenTrees[FLoopCounter * HUFFMAN_MAX_SIZE_26], N);
        if Result = BROTLI_OK then
          FState := bsHuffmanCode3;
      end;
    bsHuffmanCode3:
      begin
        if not ReadBlockLength(N,
          @FBlockLenTrees[FLoopCounter * HUFFMAN_MAX_SIZE_26]) then
          Exit(BROTLI_NEEDS_MORE_INPUT);
        FBlockLength[FLoopCounter] := N;
        Inc(FLoopCounter);
        FState := bsHuffmanCode0;
      end;
    bsUncompressed:
      begin
        Result := CopyUncompressedBlock(AvailOut, NextOut);
        if Result = BROTLI_OK then
          FState := bsMetablockDone;
      end;
    bsMetadata:
      begin
        Result := SkipMetadataBlock;
        if Result = BROTLI_OK then
          FState := bsMetablockDone;
      end;
    bsMetablockHeader2:
      begin
        if not ReadBits(FBr, 6, N) then
          Exit(BROTLI_NEEDS_MORE_INPUT);
        FDistancePostfixBits := N and 3;
        FNumDirectDistanceCodes := (N shr 2) shl FDistancePostfixBits;
        FLoopCounter := 0;
        FState := bsContextModes;
      end;
    bsContextModes:
      begin
        Result := ReadContextModes;
        if Result = BROTLI_OK then
          FState := bsContextMap1;
      end;
    bsContextMap1:
      begin
        Result := DecodeContextMap(
          FNumBlockTypes[0] shl LITERAL_CONTEXT_BITS, FNumLiteralTrees,
          @FContextMap[0]);
        if Result <> BROTLI_OK then
          Exit;
        DetectTrivialContexts;
        FState := bsContextMap2;
      end;
    bsContextMap2:
      begin
        Result := DecodeContextMap(
          FNumBlockTypes[2] shl DISTANCE_CONTEXT_BITS, FNumDistTrees,
          @FDistContextMap[0]);
        if Result <> BROTLI_OK then
          Exit;
        InitTreeGroup(FLiteralGroup, NUM_LITERAL_SYMBOLS, FNumLiteralTrees);
        InitTreeGroup(FInsertCopyGroup, NUM_COMMAND_SYMBOLS,
          FNumBlockTypes[1]);
        InitTreeGroup(FDistanceGroup, NUM_DISTANCE_SHORT_CODES +
          FNumDirectDistanceCodes + MAX_DISTANCE_BITS shl
          (FDistancePostfixBits + 1), FNumDistTrees);
        FLoopCounter := 0;
        FState := bsTreeGroup;
      end;
    bsTreeGroup:
      begin
        case FLoopCounter of
          0: Result := DecodeTreeGroup(FLiteralGroup);
          1: Result := DecodeTreeGroup(FInsertCopyGroup);
        else
          Result := DecodeTreeGroup(FDistanceGroup);
        end;
        if Result <> BROTLI_OK then
          Exit;
        Inc(FLoopCounter);
        if FLoopCounter = 3 then
          FState := bsBeforeCompressedMetablockBody;
      end;
    bsBeforeCompressedMetablockBody:
      begin
        PrepareLiteralDecoding;
        FDistContextMapSlice := @FDistContextMap[0];
        FCommandTree := FInsertCopyGroup.Trees[0];
        EnsureRingBuffer;
        CalculateDistanceLut;
        FState := bsCommandBegin;
      end;
    bsCommandBegin, bsCommandInner, bsCommandPostDecodeLiterals,
      bsCommandPostWrapCopy:
      begin
        Result := ProcessCommands(False);
        if Result = BROTLI_NEEDS_MORE_INPUT then
          Result := ProcessCommands(True);
      end;
    bsCommandInnerWrite, bsCommandPostWrite1, bsCommandPostWrite2:
      begin
        Result := WriteRingBuffer(AvailOut, NextOut, False);
        if Result <> BROTLI_OK then
          Exit;
        WrapRingBuffer;
        if FRingBufferSize = 1 shl FWindowBits then
          FMaxDistance := FMaxBackwardDistance;
        if FState = bsCommandPostWrite2 then
          FState := bsCommandPostWrapCopy
        else if (FState = bsCommandInnerWrite) and (FLoopCounter <> 0) then
          FState := bsCommandInner
        else if FRemainingLen = 0 then
          { next metablock, if any }
          FState := bsMetablockDone
        else if FState = bsCommandPostWrite1 then
          FState := bsCommandBegin
        else
          FState := bsCommandPostDecodeLiterals;
      end;
    bsMetablockDone:
      begin
        if FRemainingLen < 0 then
          Exit(BROTLI_ERROR_BLOCK_LENGTH_2);
        if not FIsLastMetablock then
          FState := bsMetablockBegin
        else if JumpToByteBoundary(FBr) then
          FState := bsDone
        else
          Result := BROTLI_ERROR_PADDING_2;
      end;
  end;
end;

function TBrotliDecoder.SaveErrorCode(Code: Integer): TBrotliResult;
begin
  FErrorCode := Code;
  if (FBufferLength <> 0) and (FBr.Next = FBr.Last) then
    { the buffer is used up }
    FBufferLength := 0;
  case Code of
    BROTLI_OK: Result := brSuccess;
    BROTLI_NEEDS_MORE_INPUT: Result := brNeedsMoreInput;
    BROTLI_NEEDS_MORE_OUTPUT: Result := brNeedsMoreOutput;
  else
    Result := brError;
  end;
end;

{ The input is never used beyond the end of the stream:
    - after an error it does not matter;
    - with "needs more input" at least one more byte is needed, and all was
      taken;
    - with "needs more output" at most 7 bits are kept;
    - with "success" all that was not needed is given back. }
function TBrotliDecoder.Stream(var AvailIn: SizeUInt; var NextIn: PByte;
  var AvailOut: SizeUInt; var NextOut: PByte): TBrotliResult;
var
  Code, Written: Integer;
begin
  { do not try to go on after an error }
  if FErrorCode < 0 then
    Exit(brError);
  Code := BROTLI_OK;
  if FBufferLength = 0 then
    SetInput(FBr, NextIn, AvailIn)
  else
  begin
    { At least one byte more is needed. More than one may be, so that is done
      in the loop. }
    Code := BROTLI_NEEDS_MORE_INPUT;
    SetInput(FBr, @FBuffer[0], FBufferLength);
  end;
  while True do
  begin
    if Code = BROTLI_NEEDS_MORE_INPUT then
    begin
      if FRingBuffer <> nil then
      begin
        { give what there is }
        Written := WriteRingBuffer(AvailOut, NextOut, True);
        if Written < 0 then
        begin
          Code := Written;
          Break;
        end;
      end;
      if FBufferLength = 0 then
      begin
        { keep the rest of the input }
        FBufferLength := FBr.Last - FBr.Next;
        if FBufferLength > 0 then
          Move(FBr.Next^, FBuffer[0], FBufferLength);
        Inc(NextIn, AvailIn);
        AvailIn := 0;
        Break;
      end;
      if FBr.Next = FBr.Last then
      begin
        { the buffer is used up, and there are less than 8 bits; go on with
          the input }
        FBufferLength := 0;
        SetInput(FBr, NextIn, AvailIn);
      end
      else if AvailIn <> 0 then
      begin
        { try again with one byte more in the buffer }
        FBuffer[FBufferLength] := NextIn^;
        Inc(FBufferLength);
        SetInput(FBr, @FBuffer[0], FBufferLength);
        Inc(NextIn);
        Dec(AvailIn);
      end
      else
        Break;
      Code := BROTLI_OK;
    end;
    if Code <> BROTLI_OK then
    begin
      { failed or needs more output }
      if FBufferLength <> 0 then
        { the input in the buffer was just enough }
        FBufferLength := 0
      else
      begin
        Unload(FBr);
        AvailIn := FBr.Last - FBr.Next;
        NextIn := FBr.Next;
      end;
      Break;
    end;
    if FState = bsMetablockDone then
    begin
      Code := NextStep(AvailOut, NextOut);
      if (FState = bsDone) and (FBufferLength = 0) then
      begin
        Unload(FBr);
        AvailIn := FBr.Last - FBr.Next;
        NextIn := FBr.Next;
      end;
    end
    else if FState = bsDone then
    begin
      if FRingBuffer <> nil then
        Code := WriteRingBuffer(AvailOut, NextOut, True);
      if Code = BROTLI_OK then
        Break;
    end
    else
      Code := NextStep(AvailOut, NextOut);
  end;
  Result := SaveErrorCode(Code);
end;

function TBrotliDecoder.HasMoreOutput: Boolean;
begin
  Result := (FErrorCode >= 0) and (FRingBuffer <> nil) and
    (UnwrittenBytes(False) <> 0);
end;

function TBrotliDecoder.IsFinished: Boolean;
begin
  Result := (FState = bsDone) and not HasMoreOutput;
end;

{ ---- a whole stream ---- }

function DecompressAll(const Data: TByteArray; out Content: TByteArray;
  SizeHint: SizeInt): Boolean;
var
  Decoder: TBrotliDecoder;
  AvailIn, AvailOut, Used: SizeUInt;
  NextIn, NextOut: PByte;
  Status: TBrotliResult;
begin
  Content := nil;
  if SizeHint < 32768 then
    SizeHint := 32768;
  NextIn := PByte(Data);
  AvailIn := Length(Data);
  Used := 0;
  Decoder := TBrotliDecoder.Create;
  try
    repeat
      SetLength(Content, Used + SizeUInt(SizeHint));
      NextOut := @Content[Used];
      AvailOut := SizeHint;
      Status := Decoder.Stream(AvailIn, NextIn, AvailOut, NextOut);
      Used := SizeUInt(Length(Content)) - AvailOut;
      SizeHint := Length(Content);
    until Status <> brNeedsMoreOutput;
  finally
    Decoder.Free;
  end;
  Result := (Status = brSuccess) and (AvailIn = 0);
  if Result then
    SetLength(Content, Used)
  else
    Content := nil;
end;

initialization
  InitCriticalSection(WordsLock);
  InitCommands;
  InitContexts;
  InitReverseBits;

finalization
  DoneCriticalSection(WordsLock);

end.
