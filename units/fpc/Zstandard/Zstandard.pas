unit Zstandard;

{ Zstandard - Free Pascal port of python-zstandard, the zstandard package.

  Translated from python-zstandard 0.26.0 (zstandard/__init__.py and
  zstandard/backend_cffi.py):

    compress, decompress, open         Compress, Decompress, Open
    ZstdCompressor                     TZstdCompressor
    ZstdDecompressor                   TZstdDecompressor
    ZstdCompressionParameters          TZstdCompressionParameters
    ZstdCompressionDict                TZstdCompressionDict
    train_dictionary                   TrainDictionary
    ZstdCompressionObj, -Chunker,      TZstdCompressionObj, -Chunker,
      -Reader, -Writer                   -Reader, -Writer
    ZstdDecompressionObj, -Reader,     TZstdDecompressionObj, -Reader,
      -Writer                            -Writer
    read_to_iter                       ReadToIter, a TZstdChunks
    get_frame_parameters,              GetFrameParameters,
      frame_content_size,                FrameContentSize,
      frame_header_size                  FrameHeaderSize
    estimate_decompression_            EstimateDecompression-
      context_size                       ContextSize
    ZstdError                          EZstdError

  Compressing calls libzstd, like the Python package. The library is loaded
  when it is first needed; EZstdError tells that it is missing. On Linux and
  macOS it is the package libzstd1 or zstd, on Windows libzstd.dll of the
  zstd release. Decompressing needs no library: the unit ZstdDecoder does
  it.

  Adaptations:
    - A source or a destination is a TBinaryIOBase of the unit PyIO, and a
      source can also be a TByteArray. Such objects are not freed, only
      closed if CloseFd is True, as in Python; they must live until then.
    - Readers and writers are closed when they are freed; that takes the
      place of the with statement, but hides an error. So call Close after
      writing.
    - A dictionary, a compressor or a decompressor must live as long as the
      objects that use it.
    - What a chunker yields for one call is given as an array.
    - An argument that is None by default has the value that Python takes
      for it. For the compression parameters that is ZSTD_NOTGIVEN.
    - Tuples are out parameters.
    - DecompressContentDictChain works as in the C extension of the package.
      The cffi backend does not use the dictionaries.

  Gaps: the functions for several frames at once and the classes for them
  (multi_compress_to_buffer, multi_decompress_to_buffer, BufferSegment and
  the others), which the cffi backend does not have either; the sizes that
  MemorySize and EstimateDecompressionContextSize give for decompressing
  are those of the Pascal decoder. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, PyIO, ZstdDecoder;

type
  { ZstdError, and a library that cannot be loaded }
  EZstdError = class(EPyError)
  public
    function PyName: string; override;
  end;

const
  { the version of the Python package; see also LibVersion }
  PACKAGE_VERSION = '0.26.0';

  FLUSH_BLOCK = 0;
  FLUSH_FRAME = 1;
  COMPRESSOBJ_FLUSH_FINISH = 0;
  COMPRESSOBJ_FLUSH_BLOCK = 1;

  CONTENTSIZE_UNKNOWN = ZstdDecoder.ZSTD_CONTENTSIZE_UNKNOWN;
  CONTENTSIZE_ERROR = ZstdDecoder.ZSTD_CONTENTSIZE_ERROR;
  MAX_COMPRESSION_LEVEL = 22;
  COMPRESSION_RECOMMENDED_INPUT_SIZE = 131072;
  COMPRESSION_RECOMMENDED_OUTPUT_SIZE = 131591;
  DECOMPRESSION_RECOMMENDED_INPUT_SIZE = 131075;
  DECOMPRESSION_RECOMMENDED_OUTPUT_SIZE = 131072;

  MAGIC_NUMBER = 4247762216;
  FRAME_HEADER = #$28#$B5#$2F#$FD;
  BLOCKSIZELOG_MAX = 17;
  BLOCKSIZE_MAX = 131072;
  WINDOWLOG_MIN = 10;
  WINDOWLOG_MAX = ZstdDecoder.ZSTD_WINDOWLOG_MAX;
  CHAINLOG_MIN = 6;
  {$IFDEF CPU64}
  CHAINLOG_MAX = 30;
  {$ELSE}
  CHAINLOG_MAX = 29;
  {$ENDIF}
  HASHLOG_MIN = 6;
  HASHLOG_MAX = 30;
  MINMATCH_MIN = 3;
  MINMATCH_MAX = 7;
  SEARCHLOG_MIN = 1;
  SEARCHLOG_MAX = WINDOWLOG_MAX - 1;
  SEARCHLENGTH_MIN = MINMATCH_MIN;
  SEARCHLENGTH_MAX = MINMATCH_MAX;
  TARGETLENGTH_MIN = 0;
  TARGETLENGTH_MAX = BLOCKSIZE_MAX;
  LDM_MINMATCH_MIN = 4;
  LDM_MINMATCH_MAX = 4096;
  LDM_BUCKETSIZELOG_MAX = 8;

  STRATEGY_FAST = 1;
  STRATEGY_DFAST = 2;
  STRATEGY_GREEDY = 3;
  STRATEGY_LAZY = 4;
  STRATEGY_LAZY2 = 5;
  STRATEGY_BTLAZY2 = 6;
  STRATEGY_BTOPT = 7;
  STRATEGY_BTULTRA = 8;
  STRATEGY_BTULTRA2 = 9;

  DICT_TYPE_AUTO = 0;
  DICT_TYPE_RAWCONTENT = 1;
  DICT_TYPE_FULLDICT = 2;

  FORMAT_ZSTD1 = 0;
  FORMAT_ZSTD1_MAGICLESS = 1;

  { a parameter that is not set }
  ZSTD_NOTGIVEN = Low(LongInt);

type
  { The keyword arguments of ZstdCompressionParameters; ZstdParameters
    gives one with the defaults. }
  TZstdParameters = record
    Format, CompressionLevel: Integer;
    { ZSTD_NOTGIVEN: 0, or with a level the value for it }
    WindowLog, HashLog, ChainLog, SearchLog, MinMatch, TargetLength,
      Strategy: Integer;
    WriteContentSize, WriteChecksum, WriteDictId: Boolean;
    JobSize: Integer;
    OverlapLog: Integer; { -1 for the default }
    ForceMaxWindow, EnableLdm: Boolean;
    LdmHashLog, LdmMinMatch, LdmBucketSizeLog: Integer;
    LdmHashRateLog: Integer; { -1 for the default }
    Threads: Integer;        { negative: as many as there are CPUs }
  end;

  { ZstdCompressionParameters }
  TZstdCompressionParameters = class
  private
    FParams: Pointer;
    procedure Init(const Values: TZstdParameters);
    function GetParam(Index: Integer): Integer;
    function GetFlag(Index: Integer): Boolean;
  public
    constructor Create(const Values: TZstdParameters);
    { from_level; the size of the source or of the dictionary is 0 if it is
      not known. What Values gives replaces the values of the level. }
    constructor FromLevel(Level: Integer; SourceSize: UInt64 = 0;
      DictSize: SizeUInt = 0);
    constructor FromLevel(Level: Integer; const Values: TZstdParameters;
      SourceSize: UInt64 = 0; DictSize: SizeUInt = 0);
    destructor Destroy; override;
    function EstimatedCompressionContextSize: SizeUInt;
    property Format: Integer index 10 read GetParam;
    property CompressionLevel: Integer index 100 read GetParam;
    property WindowLog: Integer index 101 read GetParam;
    property HashLog: Integer index 102 read GetParam;
    property ChainLog: Integer index 103 read GetParam;
    property SearchLog: Integer index 104 read GetParam;
    property MinMatch: Integer index 105 read GetParam;
    property TargetLength: Integer index 106 read GetParam;
    property Strategy: Integer index 107 read GetParam;
    property WriteContentSize: Boolean index 200 read GetFlag;
    property WriteChecksum: Boolean index 201 read GetFlag;
    property WriteDictId: Boolean index 202 read GetFlag;
    property JobSize: Integer index 401 read GetParam;
    property OverlapLog: Integer index 402 read GetParam;
    property ForceMaxWindow: Boolean index 1000 read GetFlag;
    property EnableLdm: Boolean index 160 read GetFlag;
    property LdmHashLog: Integer index 161 read GetParam;
    property LdmMinMatch: Integer index 162 read GetParam;
    property LdmBucketSizeLog: Integer index 163 read GetParam;
    property LdmHashRateLog: Integer index 164 read GetParam;
    property Threads: Integer index 400 read GetParam;
  end;

  { ZstdCompressionDict, for compressing and for decompressing }
  TZstdCompressionDict = class
  private
    FData: TByteArray;
    FDictType: Integer;
    FK, FD: Integer;
    FCDict: Pointer;
    FDDict: TZstdDecoderDict;
    procedure Precompute(const Params);
    function DecoderDict: TZstdDecoderDict;
  public
    constructor Create(const Data: TByteArray;
      DictType: Integer = DICT_TYPE_AUTO; AK: Integer = 0;
      AD: Integer = 0);
    destructor Destroy; override;
    { len() }
    function Len: SizeInt;
    { 0 for a dictionary without a header }
    function DictId: LongWord;
    function AsBytes: TByteArray;
    { precompute_compress: the parameters of the compressor are not used
      with such a dictionary }
    procedure PrecomputeCompress(Level: Integer);
    procedure PrecomputeCompress(Params: TZstdCompressionParameters);
    { the parameters found by TrainDictionary }
    property K: Integer read FK;
    property D: Integer read FD;
  end;

  { FrameParameters }
  TZstdFrameParameters = record
    ContentSize, WindowSize: UInt64;
    DictId: LongWord;
    HasChecksum: Boolean;
  end;

  { What read_to_iter gives: the chunks one after the other. A for-in loop
    over it frees it at its end. }
  TZstdChunks = class
  private
    FSource: TBinaryIOBase;
    FData, FInput, FCurrent, FOut: TByteArray;
    FOffset, FReadSize: SizeInt;
    FIn: TZstdBuffer;
    FInputDone, FDone: Boolean;
    function ReadInput: Boolean;
    { one step; its output is in FOut }
    function Step(var Output: TZstdBuffer): Boolean; virtual; abstract;
  public
    function MoveNext: Boolean;
    function GetEnumerator: TZstdChunks;
    property Current: TByteArray read FCurrent;
  end;

  TZstdCompressor = class;
  TZstdDecompressor = class;

  { ZstdCompressionObj: compresses what it is given in parts }
  TZstdCompressionObj = class
  private
    FCompressor: TZstdCompressor;
    FFinished: Boolean;
  public
    constructor Create(ACompressor: TZstdCompressor);
    function Compress(const Data: TByteArray): TByteArray;
    { COMPRESSOBJ_FLUSH_FINISH ends the frame, and the object cannot be
      used any more. }
    function Flush(FlushMode: Integer = COMPRESSOBJ_FLUSH_FINISH):
      TByteArray;
  end;

  { ZstdCompressionChunker: all chunks have the same size, but the last one
    of Flush and of Finish }
  TZstdCompressionChunker = class
  private
    FCompressor: TZstdCompressor;
    FOut: TByteArray;
    FOutPos: SizeUInt;
    FFinished: Boolean;
    function Finalize(EndOp: Integer): TBytesList;
  public
    constructor Create(ACompressor: TZstdCompressor; ChunkSize: SizeInt);
    function Compress(const Data: TByteArray): TBytesList;
    function Flush: TBytesList;
    function Finish: TBytesList;
  end;

  { What the readers and writers share }
  TZstdStream = class(TBufferedIOBase)
  private
    { the source of a reader or the destination of a writer; nil if the
      source is bytes }
    FFile: TBinaryIOBase;
    FOwnsFile, FCloseFd, FIsClosed: Boolean;
    procedure CheckOpen;
    procedure CloseFile;
  protected
    function GetClosed: Boolean; override;
    function TruncateTo(HasSize: Boolean; Size: Int64): Int64; override;
  public
    destructor Destroy; override;
    function IsATTY: Boolean; override;
    function Seekable: Boolean; override;
    function ReadLine(Limit: Int64 = -1): TByteArray; override;
    function ReadLines(Hint: Int64 = -1): TBytesList; override;
    function NextLine(out Line: TByteArray): Boolean; override;
    function Seek(Offset: Int64; Whence: Integer = SEEK_SET): Int64;
      override;
  end;

  { what ZstdCompressionReader and ZstdDecompressionReader share }
  TZstdReader = class(TZstdStream)
  private
    FData: TByteArray;
    FReadSize: SizeInt;
    FIn: TZstdBuffer;
    FFinishedInput: Boolean;
    FCount: Int64;
    procedure Start(ASource: TBinaryIOBase; const AData: TByteArray;
      AReadSize: SizeInt; ACloseFd: Boolean);
    procedure LoadInput;
    procedure InputUsed;
    { fills Buf: read and readinto, or read1 and readinto1 }
    function Fill(Buf: PByte; Count: SizeInt): SizeInt; virtual; abstract;
    function Fill1(Buf: PByte; Count: SizeInt): SizeInt; virtual; abstract;
  public
    procedure Close; override;
    procedure Flush; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    { the number of bytes read }
    function Tell: Int64; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryRead1(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryReadAll(out Data: TByteArray): Boolean; override;
    function HasReadAll: Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function ReadInto1(Buf: PByte; Count: SizeInt): SizeInt; override;
  end;

  { ZstdCompressionReader: gives the compressed data of its source }
  TZstdCompressionReader = class(TZstdReader)
  private
    FCompressor: TZstdCompressor;
    FFinishedOutput: Boolean;
    function CompressInto(var Output: TZstdBuffer): Boolean;
    procedure Finish(var Output: TZstdBuffer);
    function Fill(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Fill1(Buf: PByte; Count: SizeInt): SizeInt; override;
  public
    constructor Create(ACompressor: TZstdCompressor;
      ASource: TBinaryIOBase; const AData: TByteArray; AReadSize: SizeInt;
      ACloseFd: Boolean = True);
    function PyClass: string; override;
  end;

  { ZstdDecompressionReader: gives the decompressed data of its source. It
    can seek forward. }
  TZstdDecompressionReader = class(TZstdReader)
  private
    FDecompressor: TZstdDecompressor;
    FReadAcrossFrames: Boolean;
    function DecompressInto(var Output: TZstdBuffer): Boolean;
    function Fill(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Fill1(Buf: PByte; Count: SizeInt): SizeInt; override;
  public
    constructor Create(ADecompressor: TZstdDecompressor;
      ASource: TBinaryIOBase; const AData: TByteArray; AReadSize: SizeInt;
      AReadAcrossFrames: Boolean; ACloseFd: Boolean = True);
    function PyClass: string; override;
    function Seek(Offset: Int64; Whence: Integer = SEEK_SET): Int64;
      override;
  end;

  { ZstdCompressionWriter: compresses what is written to it }
  TZstdCompressionWriter = class(TZstdStream)
  private
    FCompressor: TZstdCompressor;
    FOut: TByteArray;
    FWriteReturnRead, FClosing: Boolean;
    FCount: Int64;
    function PutOut(var Output: TZstdBuffer): SizeUInt;
  public
    constructor Create(ACompressor: TZstdCompressor; AWriter: TBinaryIOBase;
      SourceSize: UInt64; WriteSize: SizeInt; AWriteReturnRead: Boolean;
      ACloseFd: Boolean = True);
    function PyClass: string; override;
    { ends the frame }
    procedure Close; override;
    { FlushTo with FLUSH_BLOCK }
    procedure Flush; override;
    { flush(): FLUSH_FRAME ends the frame, and more data starts a new one.
      The number of bytes that were written. }
    function FlushTo(FlushMode: Integer = FLUSH_BLOCK): Int64;
    function Fileno: PtrInt; override;
    function Writable: Boolean; override;
    { the number of bytes written to the destination }
    function Tell: Int64; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    function MemorySize: SizeUInt;
  end;

  { ZstdDecompressionWriter: decompresses what is written to it }
  TZstdDecompressionWriter = class(TZstdStream)
  private
    FDecompressor: TZstdDecompressor;
    FOut: TByteArray;
    FWriteReturnRead: Boolean;
  public
    constructor Create(ADecompressor: TZstdDecompressor;
      AWriter: TBinaryIOBase; WriteSize: SizeInt; AWriteReturnRead: Boolean;
      ACloseFd: Boolean = True);
    function PyClass: string; override;
    procedure Close; override;
    procedure Flush; override;
    function Fileno: PtrInt; override;
    function Writable: Boolean; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    function MemorySize: SizeUInt;
  end;

  { ZstdCompressor. It works on one frame at a time: a call for a new one
    ends what another object made by it has begun. }
  TZstdCompressor = class
  private
    FCCtx, FParams: Pointer;
    FDict: TZstdCompressionDict;
    procedure Setup;
    procedure Start(Size: Int64);
    function Run(var Output, Input: TZstdBuffer; EndOp: Integer;
      const Prefix: string = 'zstd compress error'): SizeUInt;
  public
    { Threads: negative for as many as there are CPUs }
    constructor Create(Level: Integer = 3; DictData: TZstdCompressionDict =
      nil; WriteChecksum: Boolean = False; WriteContentSize: Boolean = True;
      WriteDictId: Boolean = True; Threads: Integer = 0);
    { The parameters are copied. }
    constructor Create(Params: TZstdCompressionParameters;
      DictData: TZstdCompressionDict = nil);
    destructor Destroy; override;
    function MemorySize: SizeUInt;
    function Compress(const Data: TByteArray): TByteArray;
    { A Size that is known is written into the frame, and a wrong one is an
      error. }
    function CompressObj(Size: Int64 = -1): TZstdCompressionObj;
    function Chunker(Size: Int64 = -1; ChunkSize: SizeInt =
      COMPRESSION_RECOMMENDED_OUTPUT_SIZE): TZstdCompressionChunker;
    procedure CopyStream(Ifh, Ofh: TBinaryIOBase; out TotalRead,
      TotalWrite: Int64; Size: Int64 = -1; ReadSize: SizeInt =
      COMPRESSION_RECOMMENDED_INPUT_SIZE; WriteSize: SizeInt =
      COMPRESSION_RECOMMENDED_OUTPUT_SIZE);
    function StreamReader(Source: TBinaryIOBase; Size: Int64 = -1;
      ReadSize: SizeInt = COMPRESSION_RECOMMENDED_INPUT_SIZE;
      CloseFd: Boolean = True): TZstdCompressionReader;
    function StreamReader(const Source: TByteArray):
      TZstdCompressionReader;
    function StreamWriter(Writer: TBinaryIOBase; Size: Int64 = -1;
      WriteSize: SizeInt = COMPRESSION_RECOMMENDED_OUTPUT_SIZE;
      WriteReturnRead: Boolean = True; CloseFd: Boolean = True):
      TZstdCompressionWriter;
    function ReadToIter(Reader: TBinaryIOBase; Size: Int64 = -1;
      ReadSize: SizeInt = COMPRESSION_RECOMMENDED_INPUT_SIZE;
      WriteSize: SizeInt = COMPRESSION_RECOMMENDED_OUTPUT_SIZE):
      TZstdChunks;
    function ReadToIter(const Data: TByteArray;
      ReadSize: SizeInt = COMPRESSION_RECOMMENDED_INPUT_SIZE;
      WriteSize: SizeInt = COMPRESSION_RECOMMENDED_OUTPUT_SIZE):
      TZstdChunks;
    { frame_progression; of interest with threads }
    procedure FrameProgression(out Ingested, Consumed, Produced: UInt64);
  end;

  { ZstdDecompressionObj }
  TZstdDecompressionObj = class
  private
    FDecompressor: TZstdDecompressor;
    FOut, FUnused: TByteArray;
    FFinished, FReadAcrossFrames: Boolean;
  public
    constructor Create(ADecompressor: TZstdDecompressor;
      WriteSize: SizeInt; AReadAcrossFrames: Boolean);
    function Decompress(const Data: TByteArray): TByteArray;
    { does nothing }
    function Flush(Length: Integer = 0): TByteArray;
    { what follows the end of the frame }
    property UnusedData: TByteArray read FUnused;
    { always empty }
    function UnconsumedTail: TByteArray;
    property Eof: Boolean read FFinished;
  end;

  { ZstdDecompressor. It works on one frame at a time. }
  TZstdDecompressor = class
  private
    FDecoder: TZstdDecoder;
    FDict: TZstdCompressionDict;
    procedure EnsureDCtx(LoadDict: Boolean = True);
    function Run(var Output, Input: TZstdBuffer;
      const Prefix: string = 'zstd decompress error'): SizeUInt;
  public
    { MaxWindowSize 0 is the usual limit of 128 MB; a frame that needs a
      larger window is an error. }
    constructor Create(DictData: TZstdCompressionDict = nil;
      MaxWindowSize: UInt64 = 0; Format: Integer = FORMAT_ZSTD1);
    destructor Destroy; override;
    function MemorySize: SizeUInt;
    { One frame. MaxOutputSize is for a frame that does not tell its size. }
    function Decompress(const Data: TByteArray; MaxOutputSize: SizeInt = 0;
      ReadAcrossFrames: Boolean = False; AllowExtraData: Boolean = True):
      TByteArray;
    function StreamReader(Source: TBinaryIOBase; ReadSize: SizeInt =
      DECOMPRESSION_RECOMMENDED_INPUT_SIZE; ReadAcrossFrames: Boolean =
      False; CloseFd: Boolean = True): TZstdDecompressionReader;
    function StreamReader(const Source: TByteArray;
      ReadAcrossFrames: Boolean = False): TZstdDecompressionReader;
    function DecompressObj(WriteSize: SizeInt =
      DECOMPRESSION_RECOMMENDED_OUTPUT_SIZE; ReadAcrossFrames: Boolean =
      False): TZstdDecompressionObj;
    { up to the end of the first frame }
    function ReadToIter(Reader: TBinaryIOBase; ReadSize: SizeInt =
      DECOMPRESSION_RECOMMENDED_INPUT_SIZE; WriteSize: SizeInt =
      DECOMPRESSION_RECOMMENDED_OUTPUT_SIZE; SkipBytes: SizeInt = 0):
      TZstdChunks;
    function ReadToIter(const Data: TByteArray; ReadSize: SizeInt =
      DECOMPRESSION_RECOMMENDED_INPUT_SIZE; WriteSize: SizeInt =
      DECOMPRESSION_RECOMMENDED_OUTPUT_SIZE; SkipBytes: SizeInt = 0):
      TZstdChunks;
    function StreamWriter(Writer: TBinaryIOBase; WriteSize: SizeInt =
      DECOMPRESSION_RECOMMENDED_OUTPUT_SIZE; WriteReturnRead: Boolean =
      True; CloseFd: Boolean = True): TZstdDecompressionWriter;
    { all frames }
    procedure CopyStream(Ifh, Ofh: TBinaryIOBase; out TotalRead,
      TotalWrite: Int64; ReadSize: SizeInt =
      DECOMPRESSION_RECOMMENDED_INPUT_SIZE; WriteSize: SizeInt =
      DECOMPRESSION_RECOMMENDED_OUTPUT_SIZE);
    { The content of the last frame, where that of each frame is the
      dictionary for the next one }
    function DecompressContentDictChain(const Frames: TBytesList):
      TByteArray;
  end;

{ ZstdCompressionParameters() without arguments }
function ZstdParameters: TZstdParameters;

function Compress(const Data: TByteArray; Level: Integer = 3): TByteArray;
function Decompress(const Data: TByteArray; MaxOutputSize: SizeInt = 0):
  TByteArray;

{ open(): for reading a TZstdDecompressionReader, for writing a
  TZstdCompressionWriter, and for a mode without b a TTextIOWrapper over
  it. The result is the caller's. CCtx or DCtx is used instead of a new
  object. }
function Open(const FileName: string; const Mode: string = 'rb';
  CCtx: TZstdCompressor = nil; DCtx: TZstdDecompressor = nil;
  const Encoding: string = ''; const Errors: string = '';
  const Newline: string = NewlineNone): TIOBase;
{ The same over a file object, which is not freed, and closed only with
  CloseFd }
function Open(FileObj: TBinaryIOBase; const Mode: string = 'rb';
  CCtx: TZstdCompressor = nil; DCtx: TZstdDecompressor = nil;
  const Encoding: string = ''; const Errors: string = '';
  const Newline: string = NewlineNone; CloseFd: Boolean = False): TIOBase;

{ -1 if the frame does not tell the size }
function FrameContentSize(const Data: TByteArray): Int64;
function FrameHeaderSize(const Data: TByteArray): Integer;
function GetFrameParameters(const Data: TByteArray;
  Format: Integer = FORMAT_ZSTD1): TZstdFrameParameters;

{ train_dictionary: a dictionary of at most DictSize bytes for data like
  the samples. For what is 0 the library takes or finds a value. }
function TrainDictionary(DictSize: SizeUInt; const Samples: TBytesList;
  K: Integer = 0; D: Integer = 0; F: Integer = 0;
  SplitPoint: Double = 0; Accel: Integer = 0; Notifications: Integer = 0;
  DictId: LongWord = 0; Level: Integer = 0; Steps: Integer = 0;
  Threads: Integer = 0): TZstdCompressionDict;

function EstimateDecompressionContextSize: SizeUInt;

{ Pascal additions: whether libzstd can be loaded, and its version }
function LibAvailable: Boolean;
function LibVersion: string;

implementation

uses
  Os, StringX, ZstdLib;

function EZstdError.PyName: string;
begin
  Result := 'ZstdError';
end;

function LibAvailable: Boolean;
begin
  Result := ZstdLib.Load;
end;

procedure NeedLibrary;
begin
  if not ZstdLib.Load then
    raise EZstdError.Create('libzstd shared library not found');
end;

function LibVersion: string;
begin
  NeedLibrary;
  Result := StrPas(ZstdLib.VersionString());
end;

{ _zstd_error, if there is one }
procedure CheckResult(Code: SizeUInt; const Prefix: string);
begin
  if ZstdLib.IsError(Code) <> 0 then
    raise EZstdError.Create(Prefix + ': ' +
      StrPas(ZstdLib.GetErrorName(Code)));
end;

function Buffer(const Data: TByteArray): TZstdBuffer;
begin
  Result.Ptr := PByte(Data);
  Result.Size := Length(Data);
  Result.Pos := 0;
end;

procedure Append(var List: TBytesList; const Data: TByteArray;
  Size: SizeInt);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := System.Copy(Data, 0, Size);
end;

{ b''.join, for output that is found step by step }
type
  TOutput = record
    Data: TByteArray;
    Used: SizeInt;
  end;

procedure AddOutput(var Output: TOutput; P: PByte; Size: SizeInt);
begin
  if Size = 0 then
    Exit;
  if Output.Used + Size > Length(Output.Data) then
    SetLength(Output.Data, 2 * Output.Used + Size);
  Move(P^, Output.Data[Output.Used], Size);
  Inc(Output.Used, Size);
end;

function CpuCount(Threads: Integer): Integer;
begin
  Result := Threads;
  if Result < 0 then
    Result := Os.OsCpuCount;
end;

{ ---- ZstdCompressionParameters ---- }

function ZstdParameters: TZstdParameters;
begin
  Result := Default(TZstdParameters);
  Result.WindowLog := ZSTD_NOTGIVEN;
  Result.HashLog := ZSTD_NOTGIVEN;
  Result.ChainLog := ZSTD_NOTGIVEN;
  Result.SearchLog := ZSTD_NOTGIVEN;
  Result.MinMatch := ZSTD_NOTGIVEN;
  Result.TargetLength := ZSTD_NOTGIVEN;
  Result.Strategy := ZSTD_NOTGIVEN;
  Result.WriteContentSize := True;
  Result.OverlapLog := -1;
  Result.LdmHashRateLog := -1;
end;

function NewCCtxParams: Pointer;
begin
  NeedLibrary;
  Result := ZstdLib.CreateCCtxParams();
  if Result = nil then
    raise EPyMemoryError.Create('');
end;

procedure SetParameter(Params: Pointer; Param, Value: Integer);
begin
  CheckResult(ZstdLib.CCtxParamsSet(Params, Param, Value),
    'unable to set compression context parameter');
end;

procedure TZstdCompressionParameters.Init(const Values: TZstdParameters);

  { a value that is not given, or -1 for some, is the default }
  procedure Put(Param, Value: Integer; NotGiven: Integer = ZSTD_NOTGIVEN);
  begin
    if (Value = NotGiven) or (Value = ZSTD_NOTGIVEN) then
      Value := 0;
    SetParameter(FParams, Param, Value);
  end;

begin
  FParams := NewCCtxParams;
  Put(ZSTD_C_NBWORKERS, CpuCount(Values.Threads));
  Put(ZSTD_C_FORMAT, Values.Format);
  Put(ZSTD_C_COMPRESSIONLEVEL, Values.CompressionLevel);
  Put(ZSTD_C_WINDOWLOG, Values.WindowLog);
  Put(ZSTD_C_HASHLOG, Values.HashLog);
  Put(ZSTD_C_CHAINLOG, Values.ChainLog);
  Put(ZSTD_C_SEARCHLOG, Values.SearchLog);
  Put(ZSTD_C_MINMATCH, Values.MinMatch);
  Put(ZSTD_C_TARGETLENGTH, Values.TargetLength);
  Put(ZSTD_C_STRATEGY, Values.Strategy, -1);
  Put(ZSTD_C_CONTENTSIZEFLAG, Ord(Values.WriteContentSize));
  Put(ZSTD_C_CHECKSUMFLAG, Ord(Values.WriteChecksum));
  Put(ZSTD_C_DICTIDFLAG, Ord(Values.WriteDictId));
  Put(ZSTD_C_JOBSIZE, Values.JobSize);
  Put(ZSTD_C_OVERLAPLOG, Values.OverlapLog, -1);
  Put(ZSTD_C_FORCEMAXWINDOW, Ord(Values.ForceMaxWindow));
  Put(ZSTD_C_ENABLELONGDISTANCEMATCHING, Ord(Values.EnableLdm));
  Put(ZSTD_C_LDMHASHLOG, Values.LdmHashLog);
  Put(ZSTD_C_LDMMINMATCH, Values.LdmMinMatch);
  Put(ZSTD_C_LDMBUCKETSIZELOG, Values.LdmBucketSizeLog);
  Put(ZSTD_C_LDMHASHRATELOG, Values.LdmHashRateLog, -1);
end;

constructor TZstdCompressionParameters.Create(const Values:
  TZstdParameters);
begin
  inherited Create;
  Init(Values);
end;

constructor TZstdCompressionParameters.FromLevel(Level: Integer;
  SourceSize: UInt64; DictSize: SizeUInt);
begin
  FromLevel(Level, ZstdParameters, SourceSize, DictSize);
end;

constructor TZstdCompressionParameters.FromLevel(Level: Integer;
  const Values: TZstdParameters; SourceSize: UInt64; DictSize: SizeUInt);
var
  All: TZstdParameters;
  Params: TCParams;

  procedure Take(var Value: Integer; OfLevel: Integer);
  begin
    if Value = ZSTD_NOTGIVEN then
      Value := OfLevel;
  end;

begin
  inherited Create;
  NeedLibrary;
  All := Values;
  Params := ZstdLib.GetCParams(Level, SourceSize, DictSize);
  Take(All.WindowLog, Params.WindowLog);
  Take(All.ChainLog, Params.ChainLog);
  Take(All.HashLog, Params.HashLog);
  Take(All.SearchLog, Params.SearchLog);
  Take(All.MinMatch, Params.MinMatch);
  Take(All.TargetLength, Params.TargetLength);
  Take(All.Strategy, Params.Strategy);
  Init(All);
end;

destructor TZstdCompressionParameters.Destroy;
begin
  if FParams <> nil then
    ZstdLib.FreeCCtxParams(FParams);
  inherited Destroy;
end;

function TZstdCompressionParameters.GetParam(Index: Integer): Integer;
var
  Value: LongInt;
begin
  CheckResult(ZstdLib.CCtxParamsGet(FParams, Index, Value),
    'unable to get compression context parameter');
  Result := Value;
end;

function TZstdCompressionParameters.GetFlag(Index: Integer): Boolean;
begin
  Result := GetParam(Index) <> 0;
end;

function TZstdCompressionParameters.EstimatedCompressionContextSize:
  SizeUInt;
begin
  Result := ZstdLib.EstimateCCtxSize(FParams);
end;

{ _make_cctx_params; two of the values are given back in another form than
  the one that can be set }
function CopyParameters(Source: TZstdCompressionParameters): Pointer;
const
  PARAMETERS: array[0..20] of Integer = (ZSTD_C_FORMAT,
    ZSTD_C_COMPRESSIONLEVEL, ZSTD_C_WINDOWLOG, ZSTD_C_HASHLOG,
    ZSTD_C_CHAINLOG, ZSTD_C_SEARCHLOG, ZSTD_C_MINMATCH,
    ZSTD_C_TARGETLENGTH, ZSTD_C_STRATEGY, ZSTD_C_CONTENTSIZEFLAG,
    ZSTD_C_CHECKSUMFLAG, ZSTD_C_DICTIDFLAG, ZSTD_C_NBWORKERS,
    ZSTD_C_JOBSIZE, ZSTD_C_OVERLAPLOG, ZSTD_C_FORCEMAXWINDOW,
    ZSTD_C_ENABLELONGDISTANCEMATCHING, ZSTD_C_LDMHASHLOG,
    ZSTD_C_LDMMINMATCH, ZSTD_C_LDMBUCKETSIZELOG, ZSTD_C_LDMHASHRATELOG);
var
  Param: Integer;
begin
  Result := NewCCtxParams;
  try
    for Param in PARAMETERS do
      SetParameter(Result, Param, Source.GetParam(Param));
  except
    ZstdLib.FreeCCtxParams(Result);
    raise;
  end;
end;

{ ---- ZstdCompressionDict ---- }

constructor TZstdCompressionDict.Create(const Data: TByteArray; DictType,
  AK, AD: Integer);
begin
  inherited Create;
  FData := System.Copy(Data);
  FK := AK;
  FD := AD;
  { the text has its %d in Python, too }
  if not (DictType in [DICT_TYPE_AUTO..DICT_TYPE_FULLDICT]) then
    raise EPyValueError.Create('invalid dictionary load mode: %d; must ' +
      'use DICT_TYPE_* constants');
  FDictType := DictType;
end;

destructor TZstdCompressionDict.Destroy;
begin
  if FCDict <> nil then
    ZstdLib.FreeCDict(FCDict);
  FDDict.Free;
  inherited Destroy;
end;

function TZstdCompressionDict.Len: SizeInt;
begin
  Result := Length(FData);
end;

function TZstdCompressionDict.DictId: LongWord;
begin
  Result := ZstdDecoder.DictId(PByte(FData), Length(FData));
end;

function TZstdCompressionDict.AsBytes: TByteArray;
begin
  Result := System.Copy(FData);
end;

procedure TZstdCompressionDict.Precompute(const Params);
var
  NewDict: Pointer;
  Mem: TCustomMem;
begin
  Mem := Default(TCustomMem);
  NewDict := ZstdLib.CreateCDictAdvanced(PByte(FData), Length(FData),
    ZSTD_DLM_BYREF, FDictType, TCParams(Params), Mem);
  if NewDict = nil then
    raise EZstdError.Create('unable to precompute dictionary');
  if FCDict <> nil then
    ZstdLib.FreeCDict(FCDict);
  FCDict := NewDict;
end;

procedure TZstdCompressionDict.PrecomputeCompress(Level: Integer);
var
  Params: TCParams;
begin
  if Level = 0 then
    raise EPyValueError.Create(
      'must specify one of level or compression_params');
  NeedLibrary;
  Params := ZstdLib.GetCParams(Level, 0, Length(FData));
  Precompute(Params);
end;

procedure TZstdCompressionDict.PrecomputeCompress(Params:
  TZstdCompressionParameters);
var
  Values: TCParams;
begin
  if Params = nil then
    raise EPyValueError.Create(
      'must specify one of level or compression_params');
  Values.ChainLog := Params.ChainLog;
  Values.HashLog := Params.HashLog;
  Values.MinMatch := Params.MinMatch;
  Values.SearchLog := Params.SearchLog;
  Values.Strategy := Params.Strategy;
  Values.TargetLength := Params.TargetLength;
  Values.WindowLog := Params.WindowLog;
  Precompute(Values);
end;

function TZstdCompressionDict.DecoderDict: TZstdDecoderDict;
begin
  if FDDict = nil then
    FDDict := TZstdDecoderDict.Create(FData, FDictType);
  if FDDict.Error <> 0 then
    raise EZstdError.Create('could not create decompression dict');
  Result := FDDict;
end;

function TrainDictionary(DictSize: SizeUInt; const Samples: TBytesList; K,
  D, F: Integer; SplitPoint: Double; Accel, Notifications: Integer;
  DictId: LongWord; Level, Steps, Threads: Integer): TZstdCompressionDict;
var
  Total, Offset: SizeUInt;
  SamplesBuffer, DictData: TByteArray;
  Sizes: array of SizeUInt;
  I: SizeInt;
  Params: TFastCoverParams;
  Code: SizeUInt;
begin
  NeedLibrary;
  Threads := CpuCount(Threads);
  if (Steps = 0) and (Threads = 0) then
  begin
    { Defaults from ZDICT_trainFromBuffer() }
    if D = 0 then
      D := 8;
    Steps := 4;
    if Level = 0 then
      Level := 3;
  end;
  Total := 0;
  for I := 0 to High(Samples) do
    Inc(Total, Length(Samples[I]));
  SamplesBuffer := nil;
  SetLength(SamplesBuffer, Total);
  Sizes := nil;
  SetLength(Sizes, Length(Samples));
  Offset := 0;
  for I := 0 to High(Samples) do
  begin
    Sizes[I] := Length(Samples[I]);
    if Sizes[I] > 0 then
      Move(Samples[I][0], SamplesBuffer[Offset], Sizes[I]);
    Inc(Offset, Sizes[I]);
  end;
  DictData := nil;
  SetLength(DictData, DictSize);
  Params := Default(TFastCoverParams);
  Params.K := K;
  Params.D := D;
  Params.F := F;
  Params.Steps := Steps;
  Params.NbThreads := Threads;
  Params.SplitPoint := SplitPoint;
  Params.Accel := Accel;
  Params.NotificationLevel := Notifications;
  Params.DictId := DictId;
  Params.CompressionLevel := Level;
  Code := ZstdLib.OptimizeTrainFastCover(PByte(DictData), DictSize,
    PByte(SamplesBuffer), PSizeUInt(Sizes), Length(Samples), Params);
  if ZstdLib.DictIsError(Code) <> 0 then
    raise EZstdError.Create('cannot train dict: ' +
      StrPas(ZstdLib.DictErrorName(Code)));
  SetLength(DictData, Code);
  Result := TZstdCompressionDict.Create(DictData, DICT_TYPE_FULLDICT,
    Params.K, Params.D);
end;

{ ---- frames ---- }

function FrameContentSize(const Data: TByteArray): Int64;
var
  Header: TZstdFrameHeader;
begin
  if ZstdDecoder.GetFrameHeader(Header, PByte(Data), Length(Data)) <> 0 then
    raise EZstdError.Create('error when determining content size');
  if Header.Skippable then
    Result := 0
  else if Header.FrameContentSize = CONTENTSIZE_UNKNOWN then
    Result := -1
  else
    Result := Int64(Header.FrameContentSize);
end;

function FrameHeaderSize(const Data: TByteArray): Integer;
var
  Code: Int64;
begin
  Code := ZstdDecoder.FrameHeaderSize(PByte(Data), Length(Data));
  if Code < 0 then
    raise EZstdError.Create('could not determine frame header size: ' +
      ZstdDecoder.ErrorName(Code));
  Result := Code;
end;

function GetFrameParameters(const Data: TByteArray; Format: Integer):
  TZstdFrameParameters;
var
  Header: TZstdFrameHeader;
  Code: Int64;
begin
  Code := ZstdDecoder.GetFrameHeader(Header, PByte(Data), Length(Data),
    Format);
  if Code < 0 then
    raise EZstdError.Create('cannot get frame parameters: ' +
      ZstdDecoder.ErrorName(Code));
  if Code > 0 then
    raise EZstdError.CreateFmt('not enough data for frame parameters; ' +
      'need %d bytes', [Code]);
  Result.ContentSize := Header.FrameContentSize;
  Result.WindowSize := Header.WindowSize;
  Result.DictId := Header.DictId;
  Result.HasChecksum := Header.ChecksumFlag;
end;

function EstimateDecompressionContextSize: SizeUInt;
var
  Decoder: TZstdDecoder;
begin
  Decoder := TZstdDecoder.Create;
  try
    Result := Decoder.MemorySize;
  finally
    Decoder.Free;
  end;
end;

{ ---- read_to_iter ---- }

function TZstdChunks.GetEnumerator: TZstdChunks;
begin
  Result := Self;
end;

{ the next part of the source }
function TZstdChunks.ReadInput: Boolean;
var
  Size: SizeInt;
begin
  if FSource <> nil then
    FInput := FSource.Read(FReadSize)
  else
  begin
    Size := Length(FData) - FOffset;
    if Size > FReadSize then
      Size := FReadSize;
    FInput := System.Copy(FData, FOffset, Size);
    Inc(FOffset, Size);
  end;
  FIn := Buffer(FInput);
  Result := FInput <> nil;
end;

function TZstdChunks.MoveNext: Boolean;
var
  Output: TZstdBuffer;
begin
  while not FDone do
  begin
    if (FIn.Pos >= FIn.Size) and not FInputDone then
    begin
      FInputDone := not ReadInput;
      Continue;
    end;
    Output := Buffer(FOut);
    FDone := not Step(Output);
    if Output.Pos > 0 then
    begin
      FCurrent := System.Copy(FOut, 0, Output.Pos);
      Exit(True);
    end;
  end;
  FCurrent := nil;
  Result := False;
end;

type
  TCompressionChunks = class(TZstdChunks)
  private
    FCompressor: TZstdCompressor;
    function Step(var Output: TZstdBuffer): Boolean; override;
  end;

  TDecompressionChunks = class(TZstdChunks)
  private
    FDecompressor: TZstdDecompressor;
    function Step(var Output: TZstdBuffer): Boolean; override;
  end;

function TCompressionChunks.Step(var Output: TZstdBuffer): Boolean;
begin
  if not FInputDone then
  begin
    FCompressor.Run(Output, FIn, ZSTD_E_CONTINUE);
    Result := True;
  end
  else
    Result := FCompressor.Run(Output, FIn, ZSTD_E_END,
      'error ending compression stream') <> 0;
end;

function TDecompressionChunks.Step(var Output: TZstdBuffer): Boolean;
begin
  { the source ended before the frame, which is no error }
  if FInputDone then
    Exit(False);
  Result := FDecompressor.Run(Output, FIn) <> 0;
end;

{ ---- ZstdCompressionObj ---- }

constructor TZstdCompressionObj.Create(ACompressor: TZstdCompressor);
begin
  inherited Create;
  FCompressor := ACompressor;
end;

function TZstdCompressionObj.Compress(const Data: TByteArray): TByteArray;
var
  Input, Output: TZstdBuffer;
  Part: TByteArray;
  Chunks: TOutput;
begin
  if FFinished then
    raise EZstdError.Create(
      'cannot call compress() after compressor finished');
  Chunks := Default(TOutput);
  Input := Buffer(Data);
  Part := nil;
  SetLength(Part, COMPRESSION_RECOMMENDED_OUTPUT_SIZE);
  while Input.Pos < Input.Size do
  begin
    Output := Buffer(Part);
    FCompressor.Run(Output, Input, ZSTD_E_CONTINUE);
    AddOutput(Chunks, Output.Ptr, Output.Pos);
  end;
  SetLength(Chunks.Data, Chunks.Used);
  Result := Chunks.Data;
end;

function TZstdCompressionObj.Flush(FlushMode: Integer): TByteArray;
var
  Input, Output: TZstdBuffer;
  Part: TByteArray;
  Chunks: TOutput;
  EndOp: Integer;
  Left: SizeUInt;
begin
  if (FlushMode <> COMPRESSOBJ_FLUSH_FINISH) and
    (FlushMode <> COMPRESSOBJ_FLUSH_BLOCK) then
    raise EPyValueError.Create('flush mode not recognized');
  if FFinished then
    raise EZstdError.Create('compressor object already finished');
  EndOp := ZSTD_E_FLUSH;
  if FlushMode = COMPRESSOBJ_FLUSH_FINISH then
  begin
    EndOp := ZSTD_E_END;
    FFinished := True;
  end;
  Chunks := Default(TOutput);
  Input := Default(TZstdBuffer);
  Part := nil;
  SetLength(Part, COMPRESSION_RECOMMENDED_OUTPUT_SIZE);
  repeat
    Output := Buffer(Part);
    Left := FCompressor.Run(Output, Input, EndOp,
      'error ending compression stream');
    AddOutput(Chunks, Output.Ptr, Output.Pos);
  until Left = 0;
  SetLength(Chunks.Data, Chunks.Used);
  Result := Chunks.Data;
end;

{ ---- ZstdCompressionChunker ---- }

constructor TZstdCompressionChunker.Create(ACompressor: TZstdCompressor;
  ChunkSize: SizeInt);
begin
  inherited Create;
  FCompressor := ACompressor;
  SetLength(FOut, ChunkSize);
end;

function TZstdCompressionChunker.Compress(const Data: TByteArray):
  TBytesList;
var
  Input, Output: TZstdBuffer;
begin
  Result := nil;
  if FFinished then
    raise EZstdError.Create(
      'cannot call compress() after compression finished');
  Input := Buffer(Data);
  while Input.Pos < Input.Size do
  begin
    Output := Buffer(FOut);
    Output.Pos := FOutPos;
    FCompressor.Run(Output, Input, ZSTD_E_CONTINUE);
    FOutPos := Output.Pos;
    if Output.Pos = Output.Size then
    begin
      Append(Result, FOut, FOutPos);
      FOutPos := 0;
    end;
  end;
end;

{ what flush and finish share }
function TZstdCompressionChunker.Finalize(EndOp: Integer): TBytesList;
var
  Input, Output: TZstdBuffer;
  Left: SizeUInt;
begin
  Result := nil;
  Input := Default(TZstdBuffer);
  repeat
    Output := Buffer(FOut);
    Output.Pos := FOutPos;
    Left := FCompressor.Run(Output, Input, EndOp);
    if Output.Pos > 0 then
      Append(Result, FOut, Output.Pos);
    FOutPos := 0;
  until Left = 0;
end;

function TZstdCompressionChunker.Flush: TBytesList;
begin
  if FFinished then
    raise EZstdError.Create(
      'cannot call flush() after compression finished');
  Result := Finalize(ZSTD_E_FLUSH);
end;

function TZstdCompressionChunker.Finish: TBytesList;
begin
  if FFinished then
    raise EZstdError.Create(
      'cannot call finish() after compression finished');
  Result := Finalize(ZSTD_E_END);
  FFinished := True;
end;

{ ---- what readers and writers share ---- }

destructor TZstdStream.Destroy;
begin
  if FOwnsFile then
    FFile.Free;
  inherited Destroy;
end;

function TZstdStream.GetClosed: Boolean;
begin
  Result := FIsClosed;
end;

procedure TZstdStream.CheckOpen;
begin
  if FIsClosed then
    raise EPyValueError.Create('stream is closed');
end;

procedure TZstdStream.CloseFile;
begin
  if FCloseFd and (FFile <> nil) then
    FFile.Close;
end;

function TZstdStream.IsATTY: Boolean;
begin
  Result := False;
end;

function TZstdStream.Seekable: Boolean;
begin
  Result := False;
end;

function TZstdStream.TruncateTo(HasSize: Boolean; Size: Int64): Int64;
begin
  Result := 0;
  Unsupported('');
end;

function TZstdStream.ReadLine(Limit: Int64): TByteArray;
begin
  Result := nil;
  Unsupported('');
end;

function TZstdStream.ReadLines(Hint: Int64): TBytesList;
begin
  Result := nil;
  Unsupported('');
end;

function TZstdStream.NextLine(out Line: TByteArray): Boolean;
begin
  Line := nil;
  Result := False;
  Unsupported('');
end;

function TZstdStream.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  Result := 0;
  Unsupported('');
end;

{ ---- readers ---- }

procedure TZstdReader.Start(ASource: TBinaryIOBase; const AData: TByteArray;
  AReadSize: SizeInt; ACloseFd: Boolean);
begin
  FFile := ASource;
  FData := AData;
  FReadSize := AReadSize;
  FCloseFd := ACloseFd;
end;

{ _read_input }
procedure TZstdReader.LoadInput;
begin
  if FFinishedInput or (FIn.Pos < FIn.Size) then
    Exit;
  if FFile <> nil then
  begin
    FData := FFile.Read(FReadSize);
    if FData = nil then
      FFinishedInput := True;
  end;
  FIn := Buffer(FData);
end;

{ after some of the input was used }
procedure TZstdReader.InputUsed;
begin
  if FIn.Pos < FIn.Size then
    Exit;
  FIn := Default(TZstdBuffer);
  if FFile = nil then
    FFinishedInput := True;
end;

procedure TZstdReader.Close;
begin
  if FIsClosed then
    Exit;
  FIsClosed := True;
  CloseFile;
end;

procedure TZstdReader.Flush;
begin
end;

function TZstdReader.Readable: Boolean;
begin
  Result := True;
end;

function TZstdReader.Writable: Boolean;
begin
  Result := False;
end;

function TZstdReader.Tell: Int64;
begin
  Result := FCount;
end;

function TZstdReader.HasReadAll: Boolean;
begin
  Result := True;
end;

function TZstdReader.TryReadAll(out Data: TByteArray): Boolean;
var
  Chunks: TOutput;
  Chunk: TByteArray;
begin
  Chunks := Default(TOutput);
  repeat
    TryRead(1048576, Chunk);
    if Chunk <> nil then
      AddOutput(Chunks, @Chunk[0], Length(Chunk));
  until Chunk = nil;
  SetLength(Chunks.Data, Chunks.Used);
  Data := Chunks.Data;
  Result := True;
end;

function TZstdReader.TryRead(Size: Int64; out Data: TByteArray): Boolean;
begin
  CheckOpen;
  if Size < -1 then
    raise EPyValueError.Create(
      'cannot read negative amounts less than -1');
  if Size = -1 then
    Exit(TryReadAll(Data));
  Result := True;
  Data := nil;
  if Size = 0 then
    Exit;
  SetLength(Data, Size);
  SetLength(Data, Fill(@Data[0], Size));
end;

function TZstdReader.TryRead1(Size: Int64; out Data: TByteArray): Boolean;
begin
  CheckOpen;
  if Size < -1 then
    raise EPyValueError.Create(
      'cannot read negative amounts less than -1');
  Result := True;
  Data := nil;
  if Size = 0 then
    Exit;
  if Size = -1 then
    if Self is TZstdCompressionReader then
      Size := COMPRESSION_RECOMMENDED_OUTPUT_SIZE
    else
      Size := DECOMPRESSION_RECOMMENDED_OUTPUT_SIZE;
  SetLength(Data, Size);
  SetLength(Data, Fill1(@Data[0], Size));
end;

function TZstdReader.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
begin
  CheckOpen;
  Result := 0;
  { Python goes on for ever with an empty buffer }
  if Count > 0 then
    Result := Fill(Buf, Count);
end;

function TZstdReader.ReadInto1(Buf: PByte; Count: SizeInt): SizeInt;
begin
  CheckOpen;
  Result := 0;
  if Count > 0 then
    Result := Fill1(Buf, Count);
end;

{ ---- ZstdCompressionReader ---- }

constructor TZstdCompressionReader.Create(ACompressor: TZstdCompressor;
  ASource: TBinaryIOBase; const AData: TByteArray; AReadSize: SizeInt;
  ACloseFd: Boolean);
begin
  inherited Create;
  FCompressor := ACompressor;
  Start(ASource, AData, AReadSize, ACloseFd);
end;

function TZstdCompressionReader.PyClass: string;
begin
  Result := 'zstandard.backend_cffi.ZstdCompressionReader';
end;

{ _compress_into_buffer: whether Output is full }
function TZstdCompressionReader.CompressInto(var Output: TZstdBuffer):
  Boolean;
var
  OldPos: SizeUInt;
begin
  if FIn.Pos >= FIn.Size then
  begin
    { a source of no bytes, on which Python does not end }
    if FFile = nil then
      FFinishedInput := True;
    Exit(False);
  end;
  OldPos := Output.Pos;
  try
    FCompressor.Run(Output, FIn, ZSTD_E_CONTINUE);
  finally
    Inc(FCount, Output.Pos - OldPos);
    InputUsed;
  end;
  Result := (Output.Pos > 0) and (Output.Pos = Output.Size);
end;

procedure TZstdCompressionReader.Finish(var Output: TZstdBuffer);
var
  OldPos: SizeUInt;
begin
  { EOF }
  OldPos := Output.Pos;
  if FCompressor.Run(Output, FIn, ZSTD_E_END,
    'error ending compression stream') = 0 then
    FFinishedOutput := True;
  Inc(FCount, Output.Pos - OldPos);
end;

function TZstdCompressionReader.Fill(Buf: PByte; Count: SizeInt): SizeInt;
var
  Output: TZstdBuffer;
begin
  if FFinishedOutput then
    Exit(0);
  Output.Ptr := Buf;
  Output.Size := Count;
  Output.Pos := 0;
  if (FIn.Pos < FIn.Size) and CompressInto(Output) then
    Exit(Output.Pos);
  while not FFinishedInput do
  begin
    LoadInput;
    if CompressInto(Output) then
      Exit(Output.Pos);
  end;
  Finish(Output);
  Result := Output.Pos;
end;

function TZstdCompressionReader.Fill1(Buf: PByte; Count: SizeInt): SizeInt;
var
  Output: TZstdBuffer;
begin
  if FFinishedOutput then
    Exit(0);
  Output.Ptr := Buf;
  Output.Size := Count;
  Output.Pos := 0;
  if FIn.Pos < FIn.Size then
  begin
    CompressInto(Output);
    if Output.Pos > 0 then
      Exit(Output.Pos);
  end;
  while not FFinishedInput do
  begin
    LoadInput;
    { If we've filled the output buffer or emitted anything, we are done,
      unless the input has ended }
    if CompressInto(Output) then
      Exit(Output.Pos);
    if (Output.Pos > 0) and not FFinishedInput then
      Exit(Output.Pos);
  end;
  Finish(Output);
  Result := Output.Pos;
end;

{ ---- ZstdDecompressionReader ---- }

constructor TZstdDecompressionReader.Create(
  ADecompressor: TZstdDecompressor; ASource: TBinaryIOBase;
  const AData: TByteArray; AReadSize: SizeInt; AReadAcrossFrames,
  ACloseFd: Boolean);
begin
  inherited Create;
  FDecompressor := ADecompressor;
  FReadAcrossFrames := AReadAcrossFrames;
  Start(ASource, AData, AReadSize, ACloseFd);
end;

function TZstdDecompressionReader.PyClass: string;
begin
  Result := 'zstandard.backend_cffi.ZstdDecompressionReader';
end;

{ _decompress_into_buffer: whether the output is to be given back }
function TZstdDecompressionReader.DecompressInto(var Output: TZstdBuffer):
  Boolean;
var
  Hint: SizeUInt;
begin
  if FIn.Pos >= FIn.Size then
  begin
    { a source of no bytes, on which Python does not end }
    if FFile = nil then
      FFinishedInput := True;
    Exit(False);
  end;
  Hint := 1;
  try
    Hint := FDecompressor.Run(Output, FIn);
  finally
    InputUsed;
  end;
  { Emit data if there is data AND either: a) output buffer is full (read
    amount is satisfied) b) we're at end of a frame and not in frame
    spanning mode }
  Result := (Output.Pos > 0) and ((Output.Pos = Output.Size) or
    ((Hint = 0) and not FReadAcrossFrames));
end;

function TZstdDecompressionReader.Fill(Buf: PByte; Count: SizeInt): SizeInt;
var
  Output: TZstdBuffer;
begin
  Output.Ptr := Buf;
  Output.Size := Count;
  Output.Pos := 0;
  LoadInput;
  if not DecompressInto(Output) then
    while not FFinishedInput do
    begin
      LoadInput;
      if DecompressInto(Output) then
        Break;
    end;
  Inc(FCount, Output.Pos);
  Result := Output.Pos;
end;

function TZstdDecompressionReader.Fill1(Buf: PByte; Count: SizeInt):
  SizeInt;
var
  Output: TZstdBuffer;
begin
  Output.Ptr := Buf;
  Output.Size := Count;
  Output.Pos := 0;
  { until some output is there }
  while (not FFinishedInput) and (Output.Pos = 0) do
  begin
    LoadInput;
    DecompressInto(Output);
  end;
  Inc(FCount, Output.Pos);
  Result := Output.Pos;
end;

function TZstdDecompressionReader.Seek(Offset: Int64; Whence: Integer):
  Int64;
var
  Amount, Size: Int64;
  Data: TByteArray;
begin
  CheckOpen;
  Amount := 0;
  case Whence of
    SEEK_SET:
      begin
        if Offset < 0 then
          raise EPyOSError.Create(
            'cannot seek to negative position with SEEK_SET');
        if Offset < FCount then
          raise EPyOSError.Create(
            'cannot seek zstd decompression stream backwards');
        Amount := Offset - FCount;
      end;
    SEEK_CUR:
      begin
        if Offset < 0 then
          raise EPyOSError.Create(
            'cannot seek zstd decompression stream backwards');
        Amount := Offset;
      end;
    SEEK_END:
      raise EPyOSError.Create(
        'zstd decompression streams cannot be seeked with SEEK_END');
  end;
  while Amount > 0 do
  begin
    Size := Amount;
    if Size > DECOMPRESSION_RECOMMENDED_OUTPUT_SIZE then
      Size := DECOMPRESSION_RECOMMENDED_OUTPUT_SIZE;
    TryRead(Size, Data);
    if Data = nil then
      Break;
    Dec(Amount, Length(Data));
  end;
  Result := FCount;
end;

{ ---- ZstdCompressionWriter ---- }

constructor TZstdCompressionWriter.Create(ACompressor: TZstdCompressor;
  AWriter: TBinaryIOBase; SourceSize: UInt64; WriteSize: SizeInt;
  AWriteReturnRead, ACloseFd: Boolean);
begin
  inherited Create;
  FCompressor := ACompressor;
  FFile := AWriter;
  SetLength(FOut, WriteSize);
  FWriteReturnRead := AWriteReturnRead;
  FCloseFd := ACloseFd;
  CheckResult(ZstdLib.SetPledgedSrcSize(ACompressor.FCCtx, SourceSize),
    'error setting source size');
end;

function TZstdCompressionWriter.PyClass: string;
begin
  Result := 'zstandard.backend_cffi.ZstdCompressionWriter';
end;

function TZstdCompressionWriter.MemorySize: SizeUInt;
begin
  Result := FCompressor.MemorySize;
end;

function TZstdCompressionWriter.Fileno: PtrInt;
begin
  Result := FFile.Fileno;
end;

function TZstdCompressionWriter.Writable: Boolean;
begin
  Result := True;
end;

function TZstdCompressionWriter.Tell: Int64;
begin
  Result := FCount;
end;

procedure TZstdCompressionWriter.Close;
begin
  if FIsClosed then
    Exit;
  try
    FClosing := True;
    FlushTo(FLUSH_FRAME);
  finally
    FClosing := False;
    FIsClosed := True;
  end;
  { Call close() on underlying stream as well. }
  CloseFile;
end;

{ writes what is in the buffer, and gives its size }
function TZstdCompressionWriter.PutOut(var Output: TZstdBuffer): SizeUInt;
begin
  Result := Output.Pos;
  if Result = 0 then
    Exit;
  FFile.Write(System.Copy(FOut, 0, Result));
  Inc(FCount, Result);
  Output.Pos := 0;
end;

function TZstdCompressionWriter.WriteBuf(Buf: PByte; Count: SizeInt):
  SizeInt;
var
  Input, Output: TZstdBuffer;
  Total: SizeUInt;
begin
  CheckOpen;
  Total := 0;
  Input.Ptr := Buf;
  Input.Size := Count;
  Input.Pos := 0;
  Output := Buffer(FOut);
  while Input.Pos < Input.Size do
  begin
    FCompressor.Run(Output, Input, ZSTD_E_CONTINUE);
    Inc(Total, PutOut(Output));
  end;
  if FWriteReturnRead then
    Result := Input.Pos
  else
    Result := Total;
end;

procedure TZstdCompressionWriter.Flush;
begin
  FlushTo(FLUSH_BLOCK);
end;

function TZstdCompressionWriter.FlushTo(FlushMode: Integer): Int64;
var
  Input, Output: TZstdBuffer;
  EndOp: Integer;
  Left: SizeUInt;
begin
  case FlushMode of
    FLUSH_BLOCK: EndOp := ZSTD_E_FLUSH;
    FLUSH_FRAME: EndOp := ZSTD_E_END;
  else
    raise EPyValueError.CreateFmt('unknown flush_mode: %d', [FlushMode]);
  end;
  CheckOpen;
  Result := 0;
  Input := Default(TZstdBuffer);
  Output := Buffer(FOut);
  repeat
    Left := FCompressor.Run(Output, Input, EndOp);
    Inc(Result, PutOut(Output));
  until Left = 0;
  if not FClosing then
    FFile.Flush;
end;

{ ---- ZstdDecompressionWriter ---- }

constructor TZstdDecompressionWriter.Create(
  ADecompressor: TZstdDecompressor; AWriter: TBinaryIOBase;
  WriteSize: SizeInt; AWriteReturnRead, ACloseFd: Boolean);
begin
  inherited Create;
  ADecompressor.EnsureDCtx;
  FDecompressor := ADecompressor;
  FFile := AWriter;
  SetLength(FOut, WriteSize);
  FWriteReturnRead := AWriteReturnRead;
  FCloseFd := ACloseFd;
end;

function TZstdDecompressionWriter.PyClass: string;
begin
  Result := 'zstandard.backend_cffi.ZstdDecompressionWriter';
end;

function TZstdDecompressionWriter.MemorySize: SizeUInt;
begin
  Result := FDecompressor.MemorySize;
end;

procedure TZstdDecompressionWriter.Close;
begin
  if FIsClosed then
    Exit;
  FIsClosed := True;
  CloseFile;
end;

procedure TZstdDecompressionWriter.Flush;
begin
  CheckOpen;
  FFile.Flush;
end;

function TZstdDecompressionWriter.Fileno: PtrInt;
begin
  Result := FFile.Fileno;
end;

function TZstdDecompressionWriter.Writable: Boolean;
begin
  Result := True;
end;

function TZstdDecompressionWriter.WriteBuf(Buf: PByte; Count: SizeInt):
  SizeInt;
var
  Input, Output: TZstdBuffer;
  Total: SizeUInt;
begin
  CheckOpen;
  Total := 0;
  Input.Ptr := Buf;
  Input.Size := Count;
  Input.Pos := 0;
  while Input.Pos < Input.Size do
  begin
    Output := Buffer(FOut);
    FDecompressor.Run(Output, Input);
    if Output.Pos > 0 then
      FFile.Write(System.Copy(FOut, 0, Output.Pos));
    Inc(Total, Output.Pos);
  end;
  if FWriteReturnRead then
    Result := Input.Pos
  else
    Result := Total;
end;

{ ---- ZstdCompressor ---- }

constructor TZstdCompressor.Create(Level: Integer;
  DictData: TZstdCompressionDict; WriteChecksum, WriteContentSize,
  WriteDictId: Boolean; Threads: Integer);
begin
  inherited Create;
  NeedLibrary;
  if Level > ZstdLib.MaxCLevel() then
    raise EPyValueError.CreateFmt('level must be less than %d',
      [ZstdLib.MaxCLevel() + 1]);
  Threads := CpuCount(Threads);
  FParams := NewCCtxParams;
  SetParameter(FParams, ZSTD_C_COMPRESSIONLEVEL, Level);
  SetParameter(FParams, ZSTD_C_CONTENTSIZEFLAG, Ord(WriteContentSize));
  SetParameter(FParams, ZSTD_C_CHECKSUMFLAG, Ord(WriteChecksum));
  SetParameter(FParams, ZSTD_C_DICTIDFLAG, Ord(WriteDictId));
  if Threads <> 0 then
    SetParameter(FParams, ZSTD_C_NBWORKERS, Threads);
  FDict := DictData;
  Setup;
end;

constructor TZstdCompressor.Create(Params: TZstdCompressionParameters;
  DictData: TZstdCompressionDict);
begin
  inherited Create;
  FParams := CopyParameters(Params);
  FDict := DictData;
  Setup;
end;

destructor TZstdCompressor.Destroy;
begin
  if FCCtx <> nil then
    ZstdLib.FreeCCtx(FCCtx);
  if FParams <> nil then
    ZstdLib.FreeCCtxParams(FParams);
  inherited Destroy;
end;

{ _setup_cctx }
procedure TZstdCompressor.Setup;
var
  Code: SizeUInt;
begin
  FCCtx := ZstdLib.CreateCCtx();
  if FCCtx = nil then
    raise EPyMemoryError.Create('');
  CheckResult(ZstdLib.SetParametersUsingCCtxParams(FCCtx, FParams),
    'could not set compression parameters');
  if (FDict = nil) or (FDict.FData = nil) then
    Exit;
  if FDict.FCDict <> nil then
    Code := ZstdLib.RefCDict(FCCtx, FDict.FCDict)
  else
    Code := ZstdLib.LoadDictionaryAdvanced(FCCtx, PByte(FDict.FData),
      Length(FDict.FData), ZSTD_DLM_BYREF, FDict.FDictType);
  CheckResult(Code, 'could not load compression dictionary');
end;

{ the beginning of every operation }
procedure TZstdCompressor.Start(Size: Int64);
var
  Pledged: UInt64;
begin
  ZstdLib.CCtxReset(FCCtx, ZSTD_RESET_SESSION_ONLY);
  Pledged := CONTENTSIZE_UNKNOWN;
  if Size >= 0 then
    Pledged := Size;
  CheckResult(ZstdLib.SetPledgedSrcSize(FCCtx, Pledged),
    'error setting source size');
end;

function TZstdCompressor.Run(var Output, Input: TZstdBuffer;
  EndOp: Integer; const Prefix: string): SizeUInt;
begin
  Result := ZstdLib.CompressStream2(FCCtx, Output, Input, EndOp);
  CheckResult(Result, Prefix);
end;

function TZstdCompressor.MemorySize: SizeUInt;
begin
  Result := ZstdLib.SizeOfCCtx(FCCtx);
end;

function TZstdCompressor.Compress(const Data: TByteArray): TByteArray;
var
  Input, Output: TZstdBuffer;
begin
  Start(Length(Data));
  Result := nil;
  SetLength(Result, ZstdLib.CompressBound(Length(Data)));
  Input := Buffer(Data);
  Output := Buffer(Result);
  if Run(Output, Input, ZSTD_E_END, 'cannot compress') <> 0 then
    raise EZstdError.Create('unexpected partial frame flush');
  SetLength(Result, Output.Pos);
end;

function TZstdCompressor.CompressObj(Size: Int64): TZstdCompressionObj;
begin
  Start(Size);
  Result := TZstdCompressionObj.Create(Self);
end;

function TZstdCompressor.Chunker(Size: Int64; ChunkSize: SizeInt):
  TZstdCompressionChunker;
begin
  Start(Size);
  Result := TZstdCompressionChunker.Create(Self, ChunkSize);
end;

procedure TZstdCompressor.CopyStream(Ifh, Ofh: TBinaryIOBase;
  out TotalRead, TotalWrite: Int64; Size: Int64; ReadSize,
  WriteSize: SizeInt);
var
  Input, Output: TZstdBuffer;
  Data, OutData: TByteArray;
  Left: SizeUInt;

  procedure PutOut;
  begin
    if Output.Pos > 0 then
      Ofh.Write(System.Copy(OutData, 0, Output.Pos));
    Inc(TotalWrite, Output.Pos);
    Output.Pos := 0;
  end;

begin
  TotalRead := 0;
  TotalWrite := 0;
  Start(Size);
  OutData := nil;
  SetLength(OutData, WriteSize);
  Output := Buffer(OutData);
  Input := Default(TZstdBuffer);
  repeat
    Data := Ifh.Read(ReadSize);
    if Data = nil then
      Break;
    Inc(TotalRead, Length(Data));
    Input := Buffer(Data);
    while Input.Pos < Input.Size do
    begin
      Run(Output, Input, ZSTD_E_CONTINUE);
      PutOut;
    end;
  until False;
  { We've finished reading. Flush the compressor. }
  Input := Default(TZstdBuffer);
  repeat
    Left := Run(Output, Input, ZSTD_E_END,
      'error ending compression stream');
    PutOut;
  until Left = 0;
end;

function TZstdCompressor.StreamReader(Source: TBinaryIOBase; Size: Int64;
  ReadSize: SizeInt; CloseFd: Boolean): TZstdCompressionReader;
begin
  Start(Size);
  Result := TZstdCompressionReader.Create(Self, Source, nil, ReadSize,
    CloseFd);
end;

function TZstdCompressor.StreamReader(const Source: TByteArray):
  TZstdCompressionReader;
begin
  Start(Length(Source));
  Result := TZstdCompressionReader.Create(Self, nil, Source, 0, False);
end;

function TZstdCompressor.StreamWriter(Writer: TBinaryIOBase; Size: Int64;
  WriteSize: SizeInt; WriteReturnRead, CloseFd: Boolean):
  TZstdCompressionWriter;
begin
  ZstdLib.CCtxReset(FCCtx, ZSTD_RESET_SESSION_ONLY);
  Result := TZstdCompressionWriter.Create(Self, Writer,
    { -1 is the value for an unknown size }
    {$PUSH}{$R-}UInt64(Size){$POP}, WriteSize, WriteReturnRead, CloseFd);
end;

function TZstdCompressor.ReadToIter(Reader: TBinaryIOBase; Size: Int64;
  ReadSize, WriteSize: SizeInt): TZstdChunks;
begin
  Start(Size);
  Result := TCompressionChunks.Create;
  TCompressionChunks(Result).FCompressor := Self;
  Result.FSource := Reader;
  Result.FReadSize := ReadSize;
  SetLength(Result.FOut, WriteSize);
end;

function TZstdCompressor.ReadToIter(const Data: TByteArray; ReadSize,
  WriteSize: SizeInt): TZstdChunks;
begin
  Result := ReadToIter(TBinaryIOBase(nil), Length(Data), ReadSize,
    WriteSize);
  Result.FData := Data;
end;

procedure TZstdCompressor.FrameProgression(out Ingested, Consumed,
  Produced: UInt64);
var
  Progression: TFrameProgression;
begin
  Progression := ZstdLib.GetFrameProgression(FCCtx);
  Ingested := Progression.Ingested;
  Consumed := Progression.Consumed;
  Produced := Progression.Produced;
end;

{ ---- ZstdDecompressionObj ---- }

constructor TZstdDecompressionObj.Create(ADecompressor: TZstdDecompressor;
  WriteSize: SizeInt; AReadAcrossFrames: Boolean);
begin
  inherited Create;
  FDecompressor := ADecompressor;
  SetLength(FOut, WriteSize);
  FReadAcrossFrames := AReadAcrossFrames;
end;

function TZstdDecompressionObj.Decompress(const Data: TByteArray):
  TByteArray;
var
  Input, Output: TZstdBuffer;
  Chunks: TOutput;
  Hint: SizeUInt;
begin
  if FFinished then
    raise EZstdError.Create('cannot use a decompressobj multiple times');
  Result := nil;
  if Data = nil then
    Exit;
  Chunks := Default(TOutput);
  Input := Buffer(Data);
  repeat
    Output := Buffer(FOut);
    Hint := FDecompressor.Run(Output, Input, 'zstd decompressor error');
    AddOutput(Chunks, Output.Ptr, Output.Pos);
    if Hint = 0 then
    begin
      if not FReadAcrossFrames then
      begin
        { It's the end of the frame }
        FFinished := True;
        FDecompressor := nil;
        FUnused := System.Copy(Data, Input.Pos, Input.Size - Input.Pos);
        Break;
      end;
      { We're at the end of a fully flushed frame and we can read more. }
      if Input.Pos = Input.Size then
        Break;
    end
    { We're not at the end of the frame *or* we're not fully flushed. The
      write buffer isn't full, so all available output was given. }
    else if (Input.Pos = Input.Size) and (Output.Pos < Output.Size) then
      Break;
  until False;
  SetLength(Chunks.Data, Chunks.Used);
  Result := Chunks.Data;
end;

function TZstdDecompressionObj.Flush(Length: Integer): TByteArray;
begin
  Result := nil;
end;

function TZstdDecompressionObj.UnconsumedTail: TByteArray;
begin
  Result := nil;
end;

{ ---- ZstdDecompressor ---- }

constructor TZstdDecompressor.Create(DictData: TZstdCompressionDict;
  MaxWindowSize: UInt64; Format: Integer);
begin
  inherited Create;
  FDict := DictData;
  FDecoder := TZstdDecoder.Create;
  if MaxWindowSize <> 0 then
  begin
    if (MaxWindowSize < 1 shl WINDOWLOG_MIN) or
      (MaxWindowSize > UInt64(1) shl WINDOWLOG_MAX) then
      raise EZstdError.Create('unable to set max window size: ' +
        ZstdDecoder.ErrorName(-ZSTD_ERROR_PARAMETER_OUTOFBOUND));
    FDecoder.MaxWindowSize := MaxWindowSize;
  end;
  if (Format <> FORMAT_ZSTD1) and (Format <> FORMAT_ZSTD1_MAGICLESS) then
    raise EZstdError.Create('unable to set decoding format: ' +
      ZstdDecoder.ErrorName(-ZSTD_ERROR_PARAMETER_OUTOFBOUND));
  FDecoder.Format := Format;
  EnsureDCtx;
end;

destructor TZstdDecompressor.Destroy;
begin
  FDecoder.Free;
  inherited Destroy;
end;

function TZstdDecompressor.MemorySize: SizeUInt;
begin
  Result := FDecoder.MemorySize;
end;

procedure TZstdDecompressor.EnsureDCtx(LoadDict: Boolean);
begin
  FDecoder.ResetSession;
  { without LoadDict the dictionary is not changed }
  if LoadDict and (FDict <> nil) and (FDict.FData <> nil) then
    FDecoder.Dictionary := FDict.DecoderDict;
end;

function TZstdDecompressor.Run(var Output, Input: TZstdBuffer;
  const Prefix: string): SizeUInt;
var
  Code: Int64;
begin
  Code := FDecoder.Stream(Output, Input);
  if Code < 0 then
    raise EZstdError.Create(Prefix + ': ' + ZstdDecoder.ErrorName(Code));
  Result := Code;
end;

{ ffi.new: a buffer for all of a frame, whose header can give any size }
function NewBuffer(Size: UInt64): TByteArray;
begin
  if Size > UInt64(High(SizeInt)) div 4 then
    raise EPyMemoryError.Create('');
  Result := nil;
  SetLength(Result, Size);
end;

function TZstdDecompressor.Decompress(const Data: TByteArray;
  MaxOutputSize: SizeInt; ReadAcrossFrames, AllowExtraData: Boolean):
  TByteArray;
var
  Header: TZstdFrameHeader;
  Input, Output: TZstdBuffer;
  OutputSize: UInt64;
begin
  if ReadAcrossFrames then
    raise EZstdError.Create('ZstdDecompressor.read_across_frames=True is ' +
      'not yet implemented');
  EnsureDCtx;
  Result := nil;
  if ZstdDecoder.GetFrameHeader(Header, PByte(Data), Length(Data),
    FDecoder.Format) <> 0 then
    raise EZstdError.Create(
      'error determining content size from frame header');
  OutputSize := Header.FrameContentSize;
  if OutputSize = 0 then
    Exit;
  if OutputSize = CONTENTSIZE_UNKNOWN then
  begin
    if MaxOutputSize = 0 then
      raise EZstdError.Create(
        'could not determine content size in frame header');
    SetLength(Result, MaxOutputSize);
    OutputSize := 0;
  end
  else
    Result := NewBuffer(OutputSize);
  Input := Buffer(Data);
  Output := Buffer(Result);
  if Run(Output, Input, 'decompression error') <> 0 then
    raise EZstdError.Create(
      'decompression error: did not decompress full frame');
  if (OutputSize <> 0) and (Output.Pos <> OutputSize) then
    { always 0 in Python, too }
    raise EZstdError.CreateFmt('decompression error: decompressed %d ' +
      'bytes; expected %d', [0, Int64(OutputSize)]);
  if (not AllowExtraData) and (Input.Pos < Input.Size) then
    raise EZstdError.CreateFmt('compressed input contains %d bytes of ' +
      'unused data, which is disallowed', [Input.Size - Input.Pos]);
  SetLength(Result, Output.Pos);
end;

function TZstdDecompressor.StreamReader(Source: TBinaryIOBase;
  ReadSize: SizeInt; ReadAcrossFrames, CloseFd: Boolean):
  TZstdDecompressionReader;
begin
  EnsureDCtx;
  Result := TZstdDecompressionReader.Create(Self, Source, nil, ReadSize,
    ReadAcrossFrames, CloseFd);
end;

function TZstdDecompressor.StreamReader(const Source: TByteArray;
  ReadAcrossFrames: Boolean): TZstdDecompressionReader;
begin
  EnsureDCtx;
  Result := TZstdDecompressionReader.Create(Self, nil, Source, 0,
    ReadAcrossFrames, False);
end;

function TZstdDecompressor.DecompressObj(WriteSize: SizeInt;
  ReadAcrossFrames: Boolean): TZstdDecompressionObj;
begin
  if WriteSize < 1 then
    raise EPyValueError.Create('write_size must be positive');
  EnsureDCtx;
  Result := TZstdDecompressionObj.Create(Self, WriteSize,
    ReadAcrossFrames);
end;

function TZstdDecompressor.ReadToIter(Reader: TBinaryIOBase; ReadSize,
  WriteSize, SkipBytes: SizeInt): TZstdChunks;
begin
  if SkipBytes >= ReadSize then
    raise EPyValueError.Create('skip_bytes must be smaller than read_size');
  if (SkipBytes > 0) and (Reader <> nil) then
    Reader.Read(SkipBytes);
  EnsureDCtx;
  Result := TDecompressionChunks.Create;
  TDecompressionChunks(Result).FDecompressor := Self;
  Result.FSource := Reader;
  Result.FReadSize := ReadSize;
  SetLength(Result.FOut, WriteSize);
end;

function TZstdDecompressor.ReadToIter(const Data: TByteArray; ReadSize,
  WriteSize, SkipBytes: SizeInt): TZstdChunks;
begin
  if (SkipBytes < ReadSize) and (SkipBytes > Length(Data)) then
    raise EPyValueError.Create(
      'skip_bytes larger than first input chunk');
  Result := ReadToIter(TBinaryIOBase(nil), ReadSize, WriteSize, SkipBytes);
  Result.FData := Data;
  Result.FOffset := SkipBytes;
end;

function TZstdDecompressor.StreamWriter(Writer: TBinaryIOBase;
  WriteSize: SizeInt; WriteReturnRead, CloseFd: Boolean):
  TZstdDecompressionWriter;
begin
  Result := TZstdDecompressionWriter.Create(Self, Writer, WriteSize,
    WriteReturnRead, CloseFd);
end;

procedure TZstdDecompressor.CopyStream(Ifh, Ofh: TBinaryIOBase;
  out TotalRead, TotalWrite: Int64; ReadSize, WriteSize: SizeInt);
var
  Input, Output: TZstdBuffer;
  Data, OutData: TByteArray;
begin
  TotalRead := 0;
  TotalWrite := 0;
  EnsureDCtx;
  OutData := nil;
  SetLength(OutData, WriteSize);
  repeat
    Data := Ifh.Read(ReadSize);
    if Data = nil then
      Break;
    Inc(TotalRead, Length(Data));
    Input := Buffer(Data);
    while Input.Pos < Input.Size do
    begin
      Output := Buffer(OutData);
      Run(Output, Input, 'zstd decompressor error');
      if Output.Pos > 0 then
        Ofh.Write(System.Copy(OutData, 0, Output.Pos));
      Inc(TotalWrite, Output.Pos);
    end;
  until False;
end;

function TZstdDecompressor.DecompressContentDictChain(
  const Frames: TBytesList): TByteArray;
var
  I: SizeInt;
  Header: TZstdFrameHeader;
  Input, Output: TZstdBuffer;
  Code: Int64;
  Prefix: TZstdDecoderDict;

  procedure Bad(const What: string);
  begin
    raise EPyValueError.CreateFmt('chunk %d %s', [I, What]);
  end;

begin
  if Frames = nil then
    raise EPyValueError.Create('empty input chain');
  Result := nil;
  Prefix := nil;
  try
    for I := 0 to High(Frames) do
    begin
      Code := ZstdDecoder.GetFrameHeader(Header, PByte(Frames[I]),
        Length(Frames[I]));
      if Code < 0 then
        Bad('is not a valid zstd frame')
      else if Code > 0 then
        Bad('is too small to contain a zstd frame');
      if Header.FrameContentSize = CONTENTSIZE_UNKNOWN then
        Bad('missing content size in frame');
      if I = 0 then
        EnsureDCtx(False)
      else
      begin
        { ZSTD_DCtx_refPrefix_advanced }
        FreeAndNil(Prefix);
        Prefix := TZstdDecoderDict.Create(Result, DICT_TYPE_RAWCONTENT);
        FDecoder.Dictionary := Prefix;
      end;
      Result := NewBuffer(Header.FrameContentSize);
      Input := Buffer(Frames[I]);
      Output := Buffer(Result);
      if Run(Output, Input, SysUtils.Format('could not decompress chunk %d',
        [I])) <> 0 then
        raise EZstdError.CreateFmt(
          'chunk %d did not decompress full frame', [I]);
    end;
  finally
    if Prefix <> nil then
      FDecoder.Dictionary := nil;
    Prefix.Free;
  end;
end;

{ ---- the functions of the module ---- }

function Compress(const Data: TByteArray; Level: Integer): TByteArray;
var
  CCtx: TZstdCompressor;
begin
  CCtx := TZstdCompressor.Create(Level);
  try
    Result := CCtx.Compress(Data);
  finally
    CCtx.Free;
  end;
end;

function Decompress(const Data: TByteArray; MaxOutputSize: SizeInt):
  TByteArray;
var
  DCtx: TZstdDecompressor;
begin
  DCtx := TZstdDecompressor.Create;
  try
    Result := DCtx.Decompress(Data, MaxOutputSize);
  finally
    DCtx.Free;
  end;
end;

type
  { with the object that open() makes }
  TOwnReader = class(TZstdDecompressionReader)
  private
    FOwnDCtx: TZstdDecompressor;
  public
    destructor Destroy; override;
  end;

  TOwnWriter = class(TZstdCompressionWriter)
  private
    FOwnCCtx: TZstdCompressor;
  public
    destructor Destroy; override;
  end;

destructor TOwnReader.Destroy;
begin
  FOwnDCtx.Free;
  inherited Destroy;
end;

destructor TOwnWriter.Destroy;
begin
  FOwnCCtx.Free;
  inherited Destroy;
end;

{ open(); without FileObj the file is opened }
function OpenAny(const FileName: string; FileObj: TBinaryIOBase;
  const Mode: string; CCtx: TZstdCompressor; DCtx: TZstdDecompressor;
  const Encoding, Errors, Newline: string; CloseFd: Boolean): TIOBase;
var
  Normalized, RawMode: string;
  Reading, Owns: Boolean;
  Reader: TOwnReader;
  Writer: TOwnWriter;
  Stream: TZstdStream;
  OwnCCtx: TZstdCompressor;
  OwnDCtx: TZstdDecompressor;
begin
  Normalized := StringReplace(Mode, 't', '', [rfReplaceAll]);
  case Normalized of
    'r', 'rb': Reading := True;
    'w', 'wb', 'a', 'ab', 'x', 'xb': Reading := False;
  else
    raise EPyValueError.Create('Invalid mode: ' +
      StringX.PythonReprStr(Mode));
  end;
  RawMode := Normalized;
  if RawMode[Length(RawMode)] <> 'b' then
    RawMode := RawMode + 'b';
  OwnCCtx := nil;
  OwnDCtx := nil;
  if Reading and (DCtx = nil) then
  begin
    OwnDCtx := TZstdDecompressor.Create;
    DCtx := OwnDCtx;
  end
  else if (not Reading) and (CCtx = nil) then
  begin
    OwnCCtx := TZstdCompressor.Create;
    CCtx := OwnCCtx;
  end;
  Owns := FileObj = nil;
  Stream := nil;
  try
    if Owns then
    begin
      FileObj := PyIO.OpenBinary(FileName, RawMode);
      CloseFd := True;
    end;
    if Reading then
    begin
      DCtx.EnsureDCtx;
      Reader := TOwnReader.Create(DCtx, FileObj, nil,
        DECOMPRESSION_RECOMMENDED_INPUT_SIZE, False, CloseFd);
      Reader.FOwnDCtx := OwnDCtx;
      Stream := Reader;
    end
    else
    begin
      CCtx.Start(-1);
      Writer := TOwnWriter.Create(CCtx, FileObj, CONTENTSIZE_UNKNOWN,
        COMPRESSION_RECOMMENDED_OUTPUT_SIZE, True, CloseFd);
      Writer.FOwnCCtx := OwnCCtx;
      Stream := Writer;
    end;
    Stream.FOwnsFile := Owns;
  except
    if Stream = nil then
    begin
      if Owns then
        FileObj.Free;
      OwnCCtx.Free;
      OwnDCtx.Free;
    end;
    raise;
  end;
  if Pos('b', Normalized) > 0 then
    Exit(Stream);
  try
    Result := TTextIOWrapper.Create(Stream, Encoding, Errors, Newline);
  except
    Stream.Free;
    raise;
  end;
end;

function Open(const FileName: string; const Mode: string;
  CCtx: TZstdCompressor; DCtx: TZstdDecompressor; const Encoding, Errors,
  Newline: string): TIOBase;
begin
  Result := OpenAny(FileName, nil, Mode, CCtx, DCtx, Encoding, Errors,
    Newline, True);
end;

function Open(FileObj: TBinaryIOBase; const Mode: string;
  CCtx: TZstdCompressor; DCtx: TZstdDecompressor; const Encoding, Errors,
  Newline: string; CloseFd: Boolean): TIOBase;
begin
  if FileObj = nil then
    raise EPyTypeError.Create(
      'filename must be a str, bytes, file or PathLike object');
  Result := OpenAny('', FileObj, Mode, CCtx, DCtx, Encoding, Errors,
    Newline, CloseFd);
end;

end.
