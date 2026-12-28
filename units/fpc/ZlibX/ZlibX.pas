unit ZlibX;

{ ZlibX - Free Pascal port of Python's zlib module.

  Translated from CPython 3.12 Modules/zlibmodule.c, Copyright (c) Python
  Software Foundation; see NOTICE.md at the repository root.

    compress, decompress          Compress, Decompress
    compressobj, decompressobj    CompressObj, DecompressObj
    adler32, crc32                Adler32, Crc32
    Compress, Decompress          TZlibCompress, TZlibDecompress
    _ZlibDecompressor             TZlibDecompressor
    error                         EZlibError

  Unlike Python's module it needs no C library: the unit ZlibCore, a
  translation of zlib 1.3, does the work. The compressed bytes, the messages
  and the treatment of damaged data are the same.

  The unit is called ZlibX because Free Pascal has a unit ZLib.

  Deviations:
  - An empty dictionary is none (None in Python).
  - A TZlibDecompressor with a dictionary can read a stream that asks for
    it. In Python that is a SystemError, without a message of its own.
  - An object belongs to one thread at a time; there is no lock. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, CompressIO, ZlibCore;

const
  MAX_WBITS = ZlibCore.MAX_WBITS;
  DEFLATED = ZlibCore.Z_DEFLATED;
  DEF_MEM_LEVEL = ZlibCore.DEF_MEM_LEVEL;
  DEF_BUF_SIZE = 16 * 1024;

  Z_NO_COMPRESSION = ZlibCore.Z_NO_COMPRESSION;
  Z_BEST_SPEED = ZlibCore.Z_BEST_SPEED;
  Z_BEST_COMPRESSION = ZlibCore.Z_BEST_COMPRESSION;
  Z_DEFAULT_COMPRESSION = ZlibCore.Z_DEFAULT_COMPRESSION;

  Z_FILTERED = ZlibCore.Z_FILTERED;
  Z_HUFFMAN_ONLY = ZlibCore.Z_HUFFMAN_ONLY;
  Z_RLE = ZlibCore.Z_RLE;
  Z_FIXED = ZlibCore.Z_FIXED;
  Z_DEFAULT_STRATEGY = ZlibCore.Z_DEFAULT_STRATEGY;

  Z_NO_FLUSH = ZlibCore.Z_NO_FLUSH;
  Z_PARTIAL_FLUSH = ZlibCore.Z_PARTIAL_FLUSH;
  Z_SYNC_FLUSH = ZlibCore.Z_SYNC_FLUSH;
  Z_FULL_FLUSH = ZlibCore.Z_FULL_FLUSH;
  Z_FINISH = ZlibCore.Z_FINISH;
  Z_BLOCK = ZlibCore.Z_BLOCK;
  Z_TREES = ZlibCore.Z_TREES;

  ZLIB_VERSION = ZlibCore.ZLIB_VERSION;
  ZLIB_RUNTIME_VERSION = ZlibCore.ZLIB_VERSION;

type
  { zlib.error }
  EZlibError = class(EPyError)
  public
    function PyName: string; override;
  end;

  { zlib.Compress, which CompressObj makes }
  TZlibCompress = class
  private
    FStrm: TZStream;
  public
    constructor Create(Level: Integer = Z_DEFAULT_COMPRESSION;
      Method: Integer = DEFLATED; WBits: Integer = MAX_WBITS;
      MemLevel: Integer = DEF_MEM_LEVEL;
      Strategy: Integer = Z_DEFAULT_STRATEGY;
      const ZDict: TByteArray = nil);
    { the same state as Source }
    constructor CreateCopy(Source: TZlibCompress);
    destructor Destroy; override;
    { The output that is ready; the rest comes with later calls }
    function Compress(const Data: TByteArray): TByteArray;
    { With Z_FINISH the stream ends, and the object cannot be used any more }
    function Flush(Mode: Integer = Z_FINISH): TByteArray;
    { The caller frees it }
    function Copy: TZlibCompress;
  end;

  { zlib.Decompress, which DecompressObj makes }
  TZlibDecompress = class
  private
    FStrm: TZStream;
    FZDict, FUnusedData, FUnconsumedTail: TByteArray;
    FEof: Boolean;
    procedure SetDictionary;
    procedure SaveInput(const Data: TByteArray; Err: Integer);
  public
    constructor Create(WBits: Integer = MAX_WBITS;
      const ZDict: TByteArray = nil);
    { the same state as Source }
    constructor CreateCopy(Source: TZlibDecompress);
    destructor Destroy; override;
    { At most MaxLength bytes, or all with 0. Input that was not used for
      lack of room is UnconsumedTail; give it again. }
    function Decompress(const Data: TByteArray; MaxLength: Int64 = 0):
      TByteArray;
    { What is left. Length is the size of the buffer at the begin. }
    function Flush(Length: Int64 = DEF_BUF_SIZE): TByteArray;
    { The caller frees it }
    function Copy: TZlibDecompress;
    { what follows the end of the stream }
    property UnusedData: TByteArray read FUnusedData;
    property UnconsumedTail: TByteArray read FUnconsumedTail;
    property Eof: Boolean read FEof;
  end;

  { zlib._ZlibDecompressor: like those of bz2 and lzma, it keeps input that
    was not used }
  TZlibDecompressor = class(TStreamDecompressor)
  private
    FStrm: TZStream;
    FZDict, FInput, FUnused: TByteArray;
    FEof, FNeedsInput: Boolean;
    function Run(MaxLength: Int64): TByteArray;
  public
    constructor Create(WBits: Integer = MAX_WBITS;
      const ZDict: TByteArray = nil);
    destructor Destroy; override;
    function Decompress(const Data: TByteArray; MaxLength: Int64 = -1):
      TByteArray; override;
    function Eof: Boolean; override;
    function NeedsInput: Boolean; override;
    function UnusedData: TByteArray; override;
  end;

{ WBits: 9 to 15 for a zlib stream, -9 to -15 for bare data, 25 to 31 for a
  gzip stream }
function Compress(const Data: TByteArray;
  Level: Integer = Z_DEFAULT_COMPRESSION; WBits: Integer = MAX_WBITS):
  TByteArray;
{ WBits: 8 to 15, or 0 to take it from the stream; negative for bare data, 16
  more for a gzip stream, 32 more for either. BufSize is the size of the
  buffer at the begin. }
function Decompress(const Data: TByteArray; WBits: Integer = MAX_WBITS;
  BufSize: Int64 = DEF_BUF_SIZE): TByteArray;

{ The caller frees the object }
function CompressObj(Level: Integer = Z_DEFAULT_COMPRESSION;
  Method: Integer = DEFLATED; WBits: Integer = MAX_WBITS;
  MemLevel: Integer = DEF_MEM_LEVEL; Strategy: Integer = Z_DEFAULT_STRATEGY;
  const ZDict: TByteArray = nil): TZlibCompress;
function DecompressObj(WBits: Integer = MAX_WBITS;
  const ZDict: TByteArray = nil): TZlibDecompress;

{ Value is the sum of the data before }
function Adler32(const Data: TByteArray; Value: Cardinal = 1): Cardinal;
function Crc32(const Data: TByteArray; Value: Cardinal = 0): Cardinal;

implementation

const
  WHILE_COMPRESSING = 'while compressing data';
  WHILE_DECOMPRESSING = 'while decompressing data';
  INVALID_OPTION = 'Invalid initialization option';

function EZlibError.PyName: string;
begin
  Result := 'error';
end;

{ zlib_error: What tells what was done }
procedure ZlibError(const Strm: TZStream; Err: Integer; const What: string);
var
  Msg: string;
begin
  Msg := '';
  if Strm.msg <> nil then
    Msg := StrPas(Strm.msg)
  else
    case Err of
      Z_BUF_ERROR: Msg := 'incomplete or truncated stream';
      Z_STREAM_ERROR: Msg := 'inconsistent stream state';
      Z_DATA_ERROR: Msg := 'invalid input data';
    end;
  if Msg <> '' then
    Msg := ': ' + Msg;
  { DOWNPORT: raise -> error code }
  raise EZlibError.CreateFmt('Error %d %s%s', [Err, What, Msg]);
end;

{ a lack of input or of room is none }
function IsFailure(Err: Integer): Boolean;
begin
  Result := not ((Err = Z_OK) or (Err = Z_STREAM_END) or
    (Err = Z_BUF_ERROR));
end;

{ ---- buffers ---- }

type
  { _BlocksOutputBuffer and _Uint32Window: output of unknown size. Unlike in
    C it is one array that grows. }
  TOutput = record
    Data: TByteArray;
    { the end of the part that the stream has got }
    Given: SizeInt;
    Blocks: Integer;
    { the limit, or -1 }
    MaxLength: Int64;
  end;

{ hands out the next part of the array }
procedure GiveOutput(var Output: TOutput; var Strm: TZStream);
var
  Part: Int64;
begin
  Part := Length(Output.Data) - Output.Given;
  if Part > High(Cardinal) then
    Part := High(Cardinal);
  Strm.next_out := PByte(Output.Data) + Output.Given;
  Strm.avail_out := Part;
  Inc(Output.Given, Part);
end;

{ The sizes of the parts in CPython. At level 0 the compressed bytes depend
  on them. }
function BlockSize(Index: Integer): Int64;
const
  MIB: array[3..15] of Integer = (1, 4, 8, 16, 16, 32, 32, 32, 32, 64, 64,
    128, 128);
begin
  case Index of
    0: Result := 32 * 1024;
    1: Result := 64 * 1024;
    2: Result := 256 * 1024;
    3..15: Result := Int64(MIB[Index]) * 1024 * 1024;
  else
    Result := 256 * 1024 * 1024;
  end;
end;

{ makes the array longer when all of it was handed out }
procedure GrowOutput(var Output: TOutput; var Strm: TZStream);
var
  Size: Int64;
begin
  if Output.Given = Length(Output.Data) then
  begin
    Size := BlockSize(Output.Blocks);
    Inc(Output.Blocks);
    if (Output.MaxLength >= 0) and
      (Size > Output.MaxLength - Output.Given) then
      Size := Output.MaxLength - Output.Given;
    SetLength(Output.Data, Output.Given + Size);
  end;
  GiveOutput(Output, Strm);
end;

{ _BlocksOutputBuffer_InitAndGrow }
procedure StartOutput(out Output: TOutput; var Strm: TZStream;
  MaxLength: Int64);
begin
  Output := Default(TOutput);
  Output.MaxLength := MaxLength;
  GrowOutput(Output, Strm);
end;

{ _BlocksOutputBuffer_InitWithSize }
procedure StartOutputWithSize(out Output: TOutput; var Strm: TZStream;
  Size: Int64);
begin
  Output := Default(TOutput);
  Output.MaxLength := -1;
  Output.Blocks := 1;
  SetLength(Output.Data, Size);
  GiveOutput(Output, Strm);
end;

{ the output without the room that was not used }
function FinishOutput(var Output: TOutput; const Strm: TZStream): TByteArray;
begin
  SetLength(Output.Data, Output.Given - Strm.avail_out);
  Result := Output.Data;
end;

{ arrange_input_buffer: avail_in has 32 bits }
procedure ArrangeInput(var Strm: TZStream; var Remains: Int64);
begin
  if Remains > High(Cardinal) then
    Strm.avail_in := High(Cardinal)
  else
    Strm.avail_in := Remains;
  Dec(Remains, Strm.avail_in);
end;

{ ---- compress and decompress ---- }

function Compress(const Data: TByteArray; Level: Integer; WBits: Integer):
  TByteArray;
var
  Strm: TZStream;
  Output: TOutput;
  Remains: Int64;
  Err, FlushMode: Integer;
begin
  Strm := Default(TZStream);
  Err := ZlibCore.DeflateInit2(Strm, Level, DEFLATED, WBits, DEF_MEM_LEVEL,
    Z_DEFAULT_STRATEGY);
  if Err <> Z_OK then
    { the only error there is, also for a wrong WBits }
    { DOWNPORT: raise -> error code }
    raise EZlibError.Create('Bad compression level');
  try
    StartOutput(Output, Strm, -1);
    Strm.next_in := PByte(Data);
    Remains := Length(Data);
    repeat
      ArrangeInput(Strm, Remains);
      FlushMode := Z_NO_FLUSH;
      if Remains = 0 then
        FlushMode := Z_FINISH;
      repeat
        if Strm.avail_out = 0 then
          GrowOutput(Output, Strm);
        Err := ZlibCore.Deflate(Strm, FlushMode);
        if Err = Z_STREAM_ERROR then
          ZlibError(Strm, Err, WHILE_COMPRESSING);
      until Strm.avail_out > 0;
    until FlushMode = Z_FINISH;
    Result := FinishOutput(Output, Strm);
  finally
    ZlibCore.DeflateEnd(Strm);
  end;
end;

function Decompress(const Data: TByteArray; WBits: Integer; BufSize: Int64):
  TByteArray;
var
  Strm: TZStream;
  Output: TOutput;
  Remains: Int64;
  Err, FlushMode: Integer;
begin
  if BufSize < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('bufsize must be non-negative');
  if BufSize = 0 then
    BufSize := 1;
  Strm := Default(TZStream);
  Err := ZlibCore.InflateInit2(Strm, WBits);
  if Err <> Z_OK then
    ZlibError(Strm, Err, 'while preparing to decompress data');
  try
    StartOutputWithSize(Output, Strm, BufSize);
    Strm.next_in := PByte(Data);
    Remains := Length(Data);
    repeat
      ArrangeInput(Strm, Remains);
      FlushMode := Z_NO_FLUSH;
      if Remains = 0 then
        FlushMode := Z_FINISH;
      repeat
        if Strm.avail_out = 0 then
          GrowOutput(Output, Strm);
        Err := ZlibCore.Inflate(Strm, FlushMode);
        if IsFailure(Err) then
          ZlibError(Strm, Err, WHILE_DECOMPRESSING);
      until Strm.avail_out > 0;
    until (Err = Z_STREAM_END) or (Remains = 0);
    if Err <> Z_STREAM_END then
      ZlibError(Strm, Err, WHILE_DECOMPRESSING);
    Result := FinishOutput(Output, Strm);
  finally
    ZlibCore.InflateEnd(Strm);
  end;
end;

function CompressObj(Level: Integer; Method: Integer; WBits: Integer;
  MemLevel: Integer; Strategy: Integer; const ZDict: TByteArray):
  TZlibCompress;
begin
  Result := TZlibCompress.Create(Level, Method, WBits, MemLevel, Strategy,
    ZDict);
end;

function DecompressObj(WBits: Integer; const ZDict: TByteArray):
  TZlibDecompress;
begin
  Result := TZlibDecompress.Create(WBits, ZDict);
end;

function Adler32(const Data: TByteArray; Value: Cardinal): Cardinal;
var
  None: Byte;
begin
  { nil has another meaning there, and Value is brought in range }
  if Data = nil then
  begin
    None := 0;
    Exit(ZlibCore.Adler32(Value, @None, 0));
  end;
  Result := ZlibCore.Adler32(Value, PByte(Data), Length(Data));
end;

function Crc32(const Data: TByteArray; Value: Cardinal): Cardinal;
begin
  if Data = nil then
    Exit(Value);
  Result := ZlibCore.Crc32(Value, PByte(Data), Length(Data));
end;

{ ---- TZlibCompress ---- }

constructor TZlibCompress.Create(Level: Integer; Method: Integer;
  WBits: Integer; MemLevel: Integer; Strategy: Integer;
  const ZDict: TByteArray);
begin
  inherited Create;
  if ZlibCore.DeflateInit2(FStrm, Level, Method, WBits, MemLevel,
    Strategy) <> Z_OK then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(INVALID_OPTION);
  if (ZDict <> nil) and (ZlibCore.DeflateSetDictionary(FStrm, PByte(ZDict),
    Length(ZDict)) <> Z_OK) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Invalid dictionary');
end;

destructor TZlibCompress.Destroy;
begin
  ZlibCore.DeflateEnd(FStrm);
  inherited Destroy;
end;

function TZlibCompress.Compress(const Data: TByteArray): TByteArray;
var
  Output: TOutput;
  Remains: Int64;
  Err: Integer;
begin
  FStrm.next_in := PByte(Data);
  Remains := Length(Data);
  StartOutput(Output, FStrm, -1);
  repeat
    ArrangeInput(FStrm, Remains);
    repeat
      if FStrm.avail_out = 0 then
        GrowOutput(Output, FStrm);
      Err := ZlibCore.Deflate(FStrm, Z_NO_FLUSH);
      if Err = Z_STREAM_ERROR then
        ZlibError(FStrm, Err, WHILE_COMPRESSING);
    until FStrm.avail_out > 0;
  until Remains = 0;
  Result := FinishOutput(Output, FStrm);
end;

function TZlibCompress.Flush(Mode: Integer): TByteArray;
var
  Output: TOutput;
  Err: Integer;
begin
  { nothing to do }
  if Mode = Z_NO_FLUSH then
    Exit(nil);
  FStrm.avail_in := 0;
  StartOutput(Output, FStrm, -1);
  repeat
    if FStrm.avail_out = 0 then
      GrowOutput(Output, FStrm);
    Err := ZlibCore.Deflate(FStrm, Mode);
    if Err = Z_STREAM_ERROR then
      ZlibError(FStrm, Err, 'while flushing');
  until FStrm.avail_out > 0;
  if (Err = Z_STREAM_END) and (Mode = Z_FINISH) then
    ZlibCore.DeflateEnd(FStrm)
  else if (Err <> Z_OK) and (Err <> Z_BUF_ERROR) then
    ZlibError(FStrm, Err, 'while flushing');
  Result := FinishOutput(Output, FStrm);
end;

constructor TZlibCompress.CreateCopy(Source: TZlibCompress);
begin
  inherited Create;
  if ZlibCore.DeflateCopy(FStrm, Source.FStrm) <> Z_OK then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Inconsistent stream state');
end;

function TZlibCompress.Copy: TZlibCompress;
begin
  Result := TZlibCompress.CreateCopy(Self);
end;

{ ---- TZlibDecompress ---- }

constructor TZlibDecompress.Create(WBits: Integer; const ZDict: TByteArray);
begin
  inherited Create;
  FZDict := ZDict;
  if ZlibCore.InflateInit2(FStrm, WBits) <> Z_OK then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(INVALID_OPTION);
  { bare data does not ask for it }
  if (ZDict <> nil) and (WBits < 0) then
    SetDictionary;
end;

destructor TZlibDecompress.Destroy;
begin
  ZlibCore.InflateEnd(FStrm);
  inherited Destroy;
end;

{ set_inflate_zdict }
procedure TZlibDecompress.SetDictionary;
var
  Err: Integer;
begin
  Err := ZlibCore.InflateSetDictionary(FStrm, PByte(FZDict),
    Length(FZDict));
  if Err <> Z_OK then
    ZlibError(FStrm, Err, 'while setting zdict');
end;

{ save_unconsumed_input: the rest of the input, behind the end of the stream
  or for lack of room }
procedure TZlibDecompress.SaveInput(const Data: TByteArray; Err: Integer);
var
  Rest: TByteArray;
  Left, Old: SizeInt;
begin
  Rest := nil;
  Left := 0;
  if Data <> nil then
    Left := PByte(Data) + Length(Data) - FStrm.next_in;
  if Left > 0 then
    Rest := System.Copy(Data, Length(Data) - Left, Left);
  if (FStrm.avail_in > 0) and (Err = Z_STREAM_END) then
  begin
    Old := Length(FUnusedData);
    SetLength(FUnusedData, Old + Left);
    Move(Rest[0], FUnusedData[Old], Left);
    FStrm.avail_in := 0;
  end;
  if (FStrm.avail_in > 0) or (FUnconsumedTail <> nil) then
    FUnconsumedTail := Rest;
end;

function TZlibDecompress.Decompress(const Data: TByteArray;
  MaxLength: Int64): TByteArray;
var
  { Data may be UnconsumedTail, which changes here }
  Input: TByteArray;
  Output: TOutput;
  Remains: Int64;
  Err: Integer;
  Full: Boolean;
begin
  if MaxLength < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('max_length must be non-negative');
  if MaxLength = 0 then
    MaxLength := -1;
  Input := Data;
  FStrm.next_in := PByte(Input);
  Remains := Length(Input);
  StartOutput(Output, FStrm, MaxLength);
  Err := Z_OK;
  Full := False;
  repeat
    ArrangeInput(FStrm, Remains);
    repeat
      if FStrm.avail_out = 0 then
      begin
        Full := Output.Given = MaxLength;
        if Full then
          Break;
        GrowOutput(Output, FStrm);
      end;
      Err := ZlibCore.Inflate(FStrm, Z_SYNC_FLUSH);
      if (Err = Z_NEED_DICT) and (FZDict <> nil) then
        SetDictionary
      else if IsFailure(Err) then
        Full := True;
    until Full or ((FStrm.avail_out > 0) and (Err <> Z_NEED_DICT));
  until Full or (Err = Z_STREAM_END) or (Remains = 0);
  SaveInput(Input, Err);
  if Err = Z_STREAM_END then
    FEof := True
  else if (Err <> Z_OK) and (Err <> Z_BUF_ERROR) then
    ZlibError(FStrm, Err, WHILE_DECOMPRESSING);
  Result := FinishOutput(Output, FStrm);
end;

function TZlibDecompress.Flush(Length: Int64): TByteArray;
var
  Input: TByteArray;
  Output: TOutput;
  Remains: Int64;
  Err, FlushMode: Integer;
  Failed: Boolean;
begin
  if Length <= 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('length must be greater than zero');
  Input := FUnconsumedTail;
  FStrm.next_in := PByte(Input);
  Remains := System.Length(Input);
  StartOutputWithSize(Output, FStrm, Length);
  Failed := False;
  repeat
    ArrangeInput(FStrm, Remains);
    FlushMode := Z_NO_FLUSH;
    if Remains = 0 then
      FlushMode := Z_FINISH;
    repeat
      if FStrm.avail_out = 0 then
        GrowOutput(Output, FStrm);
      Err := ZlibCore.Inflate(FStrm, FlushMode);
      { an error is not reported here, as in Python }
      Failed := IsFailure(Err);
    until Failed or (FStrm.avail_out > 0);
  until Failed or (Err = Z_STREAM_END) or (Remains = 0);
  SaveInput(Input, Err);
  if Err = Z_STREAM_END then
  begin
    FEof := True;
    ZlibCore.InflateEnd(FStrm);
  end;
  Result := FinishOutput(Output, FStrm);
end;

constructor TZlibDecompress.CreateCopy(Source: TZlibDecompress);
begin
  inherited Create;
  if ZlibCore.InflateCopy(FStrm, Source.FStrm) <> Z_OK then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Inconsistent stream state');
  FZDict := Source.FZDict;
  { a copy, as SaveInput writes into the array }
  FUnusedData := System.Copy(Source.FUnusedData);
  FUnconsumedTail := Source.FUnconsumedTail;
  FEof := Source.FEof;
end;

function TZlibDecompress.Copy: TZlibDecompress;
begin
  Result := TZlibDecompress.CreateCopy(Self);
end;

{ ---- TZlibDecompressor ---- }

constructor TZlibDecompressor.Create(WBits: Integer;
  const ZDict: TByteArray);
var
  Err: Integer;
begin
  inherited Create;
  FNeedsInput := True;
  FZDict := ZDict;
  if ZlibCore.InflateInit2(FStrm, WBits) <> Z_OK then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(INVALID_OPTION);
  if (ZDict <> nil) and (WBits < 0) then
  begin
    Err := ZlibCore.InflateSetDictionary(FStrm, PByte(ZDict),
      Length(ZDict));
    if Err <> Z_OK then
      ZlibError(FStrm, Err, 'while setting zdict');
  end;
end;

destructor TZlibDecompressor.Destroy;
begin
  ZlibCore.InflateEnd(FStrm);
  inherited Destroy;
end;

{ decompress_buf: the output for FInput, of which the rest stays there }
function TZlibDecompressor.Run(MaxLength: Int64): TByteArray;
var
  Limit, Size, Used, Remains: Int64;
  Err: Integer;
  Nowhere: Byte;
begin
  Limit := MaxLength;
  Size := MaxLength;
  if MaxLength < 0 then
  begin
    Limit := High(Int64);
    Size := DEF_BUF_SIZE;
  end
  else if Size > 16 * 1024 * 1024 then
    Size := 16 * 1024 * 1024;
  Result := nil;
  SetLength(Result, Size);
  Used := 0;
  Nowhere := 0;
  FStrm.next_in := PByte(FInput);
  Remains := Length(FInput);
  repeat
    ArrangeInput(FStrm, Remains);
    repeat
      FStrm.next_out := @Nowhere;
      if Size > 0 then
        FStrm.next_out := PByte(Result) + Used;
      if Size - Used > High(Cardinal) then
        FStrm.avail_out := High(Cardinal)
      else
        FStrm.avail_out := Size - Used;
      Inc(Used, FStrm.avail_out);
      Err := ZlibCore.Inflate(FStrm, Z_SYNC_FLUSH);
      Dec(Used, FStrm.avail_out);
      if (Err = Z_NEED_DICT) and (FZDict <> nil) then
      begin
        Err := ZlibCore.InflateSetDictionary(FStrm, PByte(FZDict),
          Length(FZDict));
        if Err <> Z_OK then
          ZlibError(FStrm, Err, 'while setting zdict');
        Continue;
      end;
      if IsFailure(Err) then
        ZlibError(FStrm, Err, WHILE_DECOMPRESSING);
      if FStrm.avail_out > 0 then
        Break;
      if Used = Size then
      begin
        if Size = Limit then
          Break;
        if Size <= Limit shr 1 then
          Size := Size shl 1
        else
          Size := Limit;
        SetLength(Result, Size);
      end;
    until False;
  until (Err = Z_STREAM_END) or (Remains = 0) or (Used = Limit);
  SetLength(Result, Used);
  Inc(Remains, FStrm.avail_in);
  FInput := System.Copy(FInput, Length(FInput) - Remains, Remains);
  FEof := Err = Z_STREAM_END;
end;

function TZlibDecompressor.Decompress(const Data: TByteArray;
  MaxLength: Int64): TByteArray;
var
  Old: SizeInt;
begin
  if FEof then
    { DOWNPORT: raise -> error code }
    raise EPyEOFError.Create('End of stream already reached');
  if FInput = nil then
    FInput := Data
  else if Data <> nil then
  begin
    Old := Length(FInput);
    SetLength(FInput, Old + Length(Data));
    Move(Data[0], FInput[Old], Length(Data));
  end;
  try
    Result := Run(MaxLength);
  except
    FInput := nil;
    raise;
  end;
  if FEof then
  begin
    FNeedsInput := False;
    FUnused := FInput;
    FInput := nil;
    ZlibCore.InflateEnd(FStrm);
  end
  else
    FNeedsInput := FInput = nil;
end;

function TZlibDecompressor.Eof: Boolean;
begin
  Result := FEof;
end;

function TZlibDecompressor.NeedsInput: Boolean;
begin
  Result := FNeedsInput;
end;

function TZlibDecompressor.UnusedData: TByteArray;
begin
  Result := FUnused;
end;

end.
