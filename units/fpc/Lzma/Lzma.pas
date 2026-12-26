unit Lzma;

{ Lzma - Pascal port of Python's lzma module (subset).

  Interface and behaviour follow CPython 3.12 lzma.py +
  the _lzma C module (probed 2026-12-11), backed by a
  dynamic binding to the system liblzma loaded at runtime
  via DynLibs (no link-time dependency), like Sqlite3.

  Scope: FORMAT_XZ / FORMAT_ALONE / FORMAT_RAW / FORMAT_AUTO
  (decoder), integrity checks NONE/CRC32/CRC64/SHA256,
  presets 0-9 + PRESET_EXTREME, filter chains (DELTA, BCJ
  x86/powerpc/ia64/arm/armthumb/sparc, LZMA1, LZMA2) for
  FORMAT_RAW, LZMACompressor/LZMADecompressor streaming
  classes, one-shot compress/decompress (incl. concatenated
  streams), is_check_supported, and TLzmaFile sequential
  read/write with emulated seek on read.

  Documented adaptations:
  - Preset -1 (the Pascal default-argument sentinel) means
    "not specified" (CPython default preset), where CPython
    would raise OverflowError for an explicit preset=-1.
  - CPython ValueError/TypeError conditions (invalid format,
    filter validation, closed-file and mode errors) raise
    ELzmaError with the CPython message text; EOFError from
    LZMADecompressor after end-of-stream likewise maps to
    ELzmaError('Already at end of stream').
  - MemLimit 0 means unlimited (CPython None).
  - TLzmaFile seek on reading is emulated by restarting
    decompression and skipping; negative targets clamp to
    0 (matching probed CPython behaviour via BufferedReader).
  - lzma_stream is handled as an opaque zeroed buffer with
    the public next_in/avail_in/total_in/next_out/
    avail_out/total_out field offsets (LP64 layout). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ELzmaError = class(Exception);

const
  FORMAT_AUTO = 0;
  FORMAT_XZ = 1;
  FORMAT_ALONE = 2;
  FORMAT_RAW = 3;

  CHECK_NONE = 0;
  CHECK_CRC32 = 1;
  CHECK_CRC64 = 4;
  CHECK_SHA256 = 10;
  CHECK_ID_MAX = 15;
  CHECK_UNKNOWN = 16;

  PRESET_DEFAULT = 6;
  PRESET_EXTREME = 2147483648;

  FILTER_DELTA = 3;
  FILTER_X86 = 4;
  FILTER_POWERPC = 5;
  FILTER_IA64 = 6;
  FILTER_ARM = 7;
  FILTER_ARMTHUMB = 8;
  FILTER_SPARC = 9;
  FILTER_LZMA1 = 4611686018427387905;
  FILTER_LZMA2 = 33;

  MF_HC3 = 3;
  MF_HC4 = 4;
  MF_BT2 = 18;
  MF_BT3 = 20;
  MF_BT4 = 22;
  MODE_FAST = 1;
  MODE_NORMAL = 2;

type
  TLzmaFilter = record
    Id: UInt64;
    Preset: Integer; { -1 = unset (LZMA1/LZMA2) }
    DictSize: UInt32; { 0 = preset default }
    Lc: Integer; { -1 = unset }
    Lp: Integer;
    Pb: Integer;
    Mode: Integer;
    NiceLen: Integer;
    Mf: Integer;
    Depth: Integer; { 0 = unset }
    Dist: UInt32; { DELTA }
    StartOffset: UInt32; { BCJ filters }
  end;

  TLzmaFilterArray = array of TLzmaFilter;

  TLzmaCompressor = class
  private
    FStreamBuf: array[0..255] of Byte;
    FInitialized: Boolean;
    FFlushed: Boolean;
    FFilterBufs: array of TByteArray;
    function Feed(const Data: TByteArray;
      Action: Integer): TByteArray;
  public
    constructor Create(Format: Integer = FORMAT_XZ;
      Check: Integer = -1; Preset: Integer = -1;
      Filters: TLzmaFilterArray = nil);
    destructor Destroy; override;
    function Compress(const Data: TByteArray): TByteArray;
    function Flush: TByteArray;
  end;

  TLzmaDecompressor = class
  private
    FStreamBuf: array[0..255] of Byte;
    FInitialized: Boolean;
    FEof: Boolean;
    FPending: TByteArray;
    FUnusedData: TByteArray;
    FFilterBufs: array of TByteArray;
  public
    constructor Create(Format: Integer = FORMAT_AUTO;
      MemLimit: UInt64 = 0;
      Filters: TLzmaFilterArray = nil);
    destructor Destroy; override;
    function Decompress(const Data: TByteArray;
      MaxLength: Int64 = -1): TByteArray;
    function Eof: Boolean;
    function UnusedData: TByteArray;
    function NeedsInput: Boolean;
  end;

  TLzmaFile = class
  private
    FStream: TStream;
    FOwnedStream: TStream;
    FClosed: Boolean;
    FReading: Boolean;
    FCompressor: TLzmaCompressor;
    FDecompressor: TLzmaDecompressor;
    FFormat: Integer;
    FMemLimit: UInt64;
    FFilters: TLzmaFilterArray;
    FPos: Int64;
    FBuffered: TByteArray;
    FBufferedPos: Integer;
    FSourceEof: Boolean;
    FPending: TByteArray;
    procedure InitRead;
    procedure RestartRead;
    function ReadRawOutput(Want: Integer): TByteArray;
    procedure CheckOpen;
  public
    constructor CreateRead(Stream: TStream;
      Format: Integer = FORMAT_AUTO; MemLimit: UInt64 = 0;
      Filters: TLzmaFilterArray = nil);
    constructor CreateReadFromFile(const FileName: string;
      Format: Integer = FORMAT_AUTO; MemLimit: UInt64 = 0;
      Filters: TLzmaFilterArray = nil);
    constructor CreateWrite(Stream: TStream;
      Format: Integer = FORMAT_XZ; Check: Integer = -1;
      Preset: Integer = -1;
      Filters: TLzmaFilterArray = nil);
    constructor CreateWriteToFile(const FileName: string;
      AppendMode: Boolean = False;
      Format: Integer = FORMAT_XZ; Check: Integer = -1;
      Preset: Integer = -1;
      Filters: TLzmaFilterArray = nil);
    destructor Destroy; override;
    procedure Close;
    function Closed: Boolean;
    function Readable: Boolean;
    function Writable: Boolean;
    function Read(Size: Int64 = -1): TByteArray;
    function ReadLine(Size: Int64 = -1): TByteArray;
    function Write(const Data: TByteArray): Int64;
    function Seek(Offset: Int64; Whence: Integer = 0): Int64;
    function Tell: Int64;
  end;

function LzmaCompress(const Data: TByteArray;
  Format: Integer = FORMAT_XZ; Check: Integer = -1;
  Preset: Integer = -1;
  Filters: TLzmaFilterArray = nil): TByteArray;
function LzmaDecompress(const Data: TByteArray;
  Format: Integer = FORMAT_AUTO; MemLimit: UInt64 = 0;
  Filters: TLzmaFilterArray = nil): TByteArray;
function LzmaIsCheckSupported(Check: Integer): Boolean;
function LzmaLibVersion: string;

implementation

uses
  DynLibs;

const
  LZMA_OK = 0;
  LZMA_STREAM_END = 1;
  LZMA_NO_CHECK = 2;
  LZMA_UNSUPPORTED_CHECK = 3;
  LZMA_GET_CHECK = 4;
  LZMA_MEM_ERROR = 5;
  LZMA_MEMLIMIT_ERROR = 6;
  LZMA_FORMAT_ERROR = 7;
  LZMA_OPTIONS_ERROR = 8;
  LZMA_DATA_ERROR = 9;
  LZMA_BUF_ERROR = 10;
  LZMA_PROG_ERROR = 11;

  LZMA_RUN = 0;
  LZMA_FINISH = 3;

  StreamBufSize = 256;

type
  TLzmaCodeFunc = function(Strm: Pointer;
    Action: Integer): Integer; cdecl;
  TLzmaEndFunc = procedure(Strm: Pointer); cdecl;
  TLzmaEasyEncoderFunc = function(Strm: Pointer;
    Preset: UInt32; Check: Integer): Integer; cdecl;
  TLzmaStreamEncoderFunc = function(Strm: Pointer;
    Filters: Pointer; Check: Integer): Integer; cdecl;
  TLzmaOptionsEncoderFunc = function(Strm: Pointer;
    Options: Pointer): Integer; cdecl;
  TLzmaFiltersEncoderFunc = function(Strm: Pointer;
    Filters: Pointer): Integer; cdecl;
  TLzmaStreamDecoderFunc = function(Strm: Pointer;
    MemLimit: UInt64; Flags: UInt32): Integer; cdecl;
  TLzmaMemDecoderFunc = function(Strm: Pointer;
    MemLimit: UInt64): Integer; cdecl;
  TLzmaPresetFunc = function(Options: Pointer;
    Preset: UInt32): LongBool; cdecl;
  TLzmaCheckSupportedFunc = function(Check: Integer): LongBool; cdecl;
  TLzmaVersionFunc = function: PChar; cdecl;

  TLzmaFilterEntry = record
    Id: UInt64;
    Options: Pointer;
  end;

var
  LibHandle: TLibHandle = 0;
  LibTried: Boolean = False;
  fnCode: TLzmaCodeFunc;
  fnEnd: TLzmaEndFunc;
  fnEasyEncoder: TLzmaEasyEncoderFunc;
  fnStreamEncoder: TLzmaStreamEncoderFunc;
  fnAloneEncoder: TLzmaOptionsEncoderFunc;
  fnRawEncoder: TLzmaFiltersEncoderFunc;
  fnStreamDecoder: TLzmaStreamDecoderFunc;
  fnAloneDecoder: TLzmaMemDecoderFunc;
  fnRawDecoder: TLzmaFiltersEncoderFunc;
  fnAutoDecoder: TLzmaStreamDecoderFunc;
  fnLzmaPreset: TLzmaPresetFunc;
  fnCheckSupported: TLzmaCheckSupportedFunc;
  fnVersionString: TLzmaVersionFunc;

procedure LoadLib;
var
  Names: array[0..4] of string;
  I: Integer;
  Found: Boolean;
begin
  { one try is enough }
  if LibTried then
    Exit;
  LibTried := True;
  { the names on Linux, macOS and Windows }
  Names[0] := 'liblzma.so.5';
  Names[1] := 'liblzma.so';
  Names[2] := 'liblzma.5.dylib';
  Names[3] := 'liblzma.dylib';
  Names[4] := 'liblzma-5.dll';
  Found := False;
  for I := 0 to 4 do
  begin
    LibHandle := LoadLibrary(PChar(Names[I]));
    if LibHandle <> 0 then
    begin
      Found := True;
      Break;
    end;
  end;
  if not Found then
    raise ELzmaError.Create(
      'liblzma shared library not found');
  { look up each routine by its name }
  fnCode := TLzmaCodeFunc(GetProcAddress(LibHandle, 'lzma_code'));
  fnEnd := TLzmaEndFunc(GetProcAddress(LibHandle, 'lzma_end'));
  fnEasyEncoder := TLzmaEasyEncoderFunc(
    GetProcAddress(LibHandle, 'lzma_easy_encoder'));
  fnStreamEncoder := TLzmaStreamEncoderFunc(
    GetProcAddress(LibHandle, 'lzma_stream_encoder'));
  fnAloneEncoder := TLzmaOptionsEncoderFunc(
    GetProcAddress(LibHandle, 'lzma_alone_encoder'));
  fnRawEncoder := TLzmaFiltersEncoderFunc(
    GetProcAddress(LibHandle, 'lzma_raw_encoder'));
  fnStreamDecoder := TLzmaStreamDecoderFunc(
    GetProcAddress(LibHandle, 'lzma_stream_decoder'));
  fnAloneDecoder := TLzmaMemDecoderFunc(
    GetProcAddress(LibHandle, 'lzma_alone_decoder'));
  fnRawDecoder := TLzmaFiltersEncoderFunc(
    GetProcAddress(LibHandle, 'lzma_raw_decoder'));
  fnAutoDecoder := TLzmaStreamDecoderFunc(
    GetProcAddress(LibHandle, 'lzma_auto_decoder'));
  fnLzmaPreset := TLzmaPresetFunc(
    GetProcAddress(LibHandle, 'lzma_lzma_preset'));
  fnCheckSupported := TLzmaCheckSupportedFunc(
    GetProcAddress(LibHandle, 'lzma_check_is_supported'));
  fnVersionString := TLzmaVersionFunc(
    GetProcAddress(LibHandle, 'lzma_version_string'));
  { without these three nothing works }
  if (@fnCode = nil) or (@fnEnd = nil) or
    (@fnEasyEncoder = nil) then
    raise ELzmaError.Create(
      'liblzma shared library is missing required symbols');
end;

function LzmaLibVersion: string;
begin
  LoadLib;
  if @fnVersionString <> nil then
    Result := StrPas(fnVersionString())
  else
    Result := '';
end;

function LzmaIsCheckSupported(Check: Integer): Boolean;
begin
  LoadLib;
  { an old library may not have it }
  if @fnCheckSupported = nil then
    Exit(False);
  Result := fnCheckSupported(Check);
end;

function RetErrorMessage(Ret: Integer): string;
begin
  case Ret of
    LZMA_MEM_ERROR: Result := 'Memory allocation failed';
    LZMA_MEMLIMIT_ERROR: Result := 'Memory usage limit exceeded';
    LZMA_FORMAT_ERROR:
      Result := 'Input format not supported by decoder';
    LZMA_OPTIONS_ERROR:
      Result := 'Invalid or unsupported options';
    LZMA_DATA_ERROR: Result := 'Corrupt input data';
    LZMA_BUF_ERROR: Result := 'Buffer error';
    LZMA_UNSUPPORTED_CHECK:
      Result := 'Unsupported integrity check';
    LZMA_PROG_ERROR: Result := 'Internal error';
  else
    Result := 'Internal error';
  end;
end;

procedure CheckRet(Ret: Integer);
begin
  if (Ret <> LZMA_OK) and (Ret <> LZMA_STREAM_END) then
    raise ELzmaError.Create(RetErrorMessage(Ret));
end;

{ stream field access at LP64 offsets }
type
  TStreamBuf = array[0..255] of Byte;

procedure StreamSetPtr(var Buf: TStreamBuf;
  Off: Integer; P: Pointer);
{ the record of the library is only a block of bytes here }
begin
  Move(P, Buf[Off], SizeOf(Pointer));
end;

procedure StreamSetU64(var Buf: TStreamBuf;
  Off: Integer; V: UInt64);
begin
  Move(V, Buf[Off], SizeOf(UInt64));
end;

function StreamGetU64(const Buf: TStreamBuf;
  Off: Integer): UInt64;
begin
  Move(Buf[Off], Result, SizeOf(UInt64));
end;

procedure StreamInit(var Buf: TStreamBuf);
begin
  { the library wants all fields to be 0 at the start }
  FillChar(Buf, SizeOf(Buf), 0);
end;

procedure AppendBytes(var Arr: TByteArray;
  const Data: TByteArray);
var
  I, Base: Integer;
begin
  Base := Length(Arr);
  SetLength(Arr, Base + Length(Data));
  for I := 0 to High(Data) do
    Arr[Base + I] := Data[I];
end;

function DefaultFilter: TLzmaFilter;
begin
  FillChar(Result, SizeOf(Result), 0);
  { -1 means not given }
  Result.Preset := -1;
  Result.Lc := -1;
  Result.Lp := -1;
  Result.Pb := -1;
  Result.Mode := -1;
  Result.NiceLen := -1;
  Result.Mf := -1;
end;

procedure ApplyLzmaOptions(const F: TLzmaFilter;
  Buf: TByteArray);
var
  Preset: UInt32;
begin
  if F.Preset >= 0 then
  begin
    Preset := UInt32(F.Preset);
    { lzma_lzma_preset returns true on unsupported preset }
    if fnLzmaPreset(@Buf[0], Preset) then
      raise ELzmaError.Create(
        'Invalid or unsupported options');
  end;
  { lzma_options_lzma layout (LP64): dict_size@0,
    preset_dict@8, preset_dict_size@16, lc@20, lp@24,
    pb@28, mode@32, nice_len@36, mf@40, depth@44 }
  if F.DictSize <> 0 then
    Move(F.DictSize, Buf[0], 4);
  if F.Lc >= 0 then
    Move(F.Lc, Buf[20], 4);
  if F.Lp >= 0 then
    Move(F.Lp, Buf[24], 4);
  if F.Pb >= 0 then
    Move(F.Pb, Buf[28], 4);
  if F.Mode >= 0 then
    Move(F.Mode, Buf[32], 4);
  if F.NiceLen >= 0 then
    Move(F.NiceLen, Buf[36], 4);
  if F.Mf >= 0 then
    Move(F.Mf, Buf[40], 4);
  if F.Depth <> 0 then
    Move(F.Depth, Buf[44], 4);
end;

type
  TByteArrayArray = array of TByteArray;

function BuildFilterChain(const Filters: TLzmaFilterArray;
  var KeepBufs: TByteArrayArray): TByteArray;
var
  I, EntrySize, Total: Integer;
  Entries: array of TLzmaFilterEntry;
  OptBuf: TByteArray;
  Raw: TByteArray;
begin
  Result := nil;
  KeepBufs := nil;
  SetLength(Entries, Length(Filters) + 1);
  for I := 0 to High(Filters) do
  begin
    { one block with the settings of this filter }
    SetLength(OptBuf, StreamBufSize);
    FillChar(OptBuf[0], Length(OptBuf), 0);
    case Filters[I].Id of
      FILTER_LZMA1, FILTER_LZMA2:
        ApplyLzmaOptions(Filters[I], OptBuf);
      FILTER_DELTA:
        { lzma_options_delta: type enum@0 (0=byte), dist@4 }
        Move(Filters[I].Dist, OptBuf[4], 4);
      FILTER_X86, FILTER_POWERPC, FILTER_IA64, FILTER_ARM,
      FILTER_ARMTHUMB, FILTER_SPARC:
        Move(Filters[I].StartOffset, OptBuf[0], 4);
    else
      raise ELzmaError.Create(Format(
        'Invalid filter ID: %d', [Filters[I].Id]));
    end;
    { the library only gets a pointer, so keep the block alive }
    SetLength(KeepBufs, Length(KeepBufs) + 1);
    KeepBufs[High(KeepBufs)] := OptBuf;
    Entries[I].Id := Filters[I].Id;
    Entries[I].Options := @KeepBufs[High(KeepBufs)][0];
  end;
  { this number marks the end of the list }
  Entries[High(Entries)].Id := UInt64($FFFFFFFFFFFFFFFF);
  Entries[High(Entries)].Options := nil;
  EntrySize := SizeOf(TLzmaFilterEntry);
  Total := Length(Entries) * EntrySize;
  SetLength(Raw, Total);
  Move(Entries[0], Raw[0], Total);
  Result := Raw;
end;

procedure ValidateFormat(Fmt: Integer);
begin
  if (Fmt <> FORMAT_XZ) and (Fmt <> FORMAT_ALONE) and
    (Fmt <> FORMAT_RAW) and (Fmt <> FORMAT_AUTO) then
    raise ELzmaError.Create(Format(
      'Invalid container format: %d', [Fmt]));
end;

function ResolveCheck(Format, Check: Integer): Integer;
begin
  { -1 means the usual check of the format }
  if Check = -1 then
  begin
    if Format = FORMAT_XZ then
      Result := CHECK_CRC64
    else
      Result := CHECK_NONE;
    Exit;
  end;
  if (Format <> FORMAT_XZ) and (Check <> CHECK_NONE) then
    raise ELzmaError.Create(
      'Integrity checks are only supported by FORMAT_XZ');
  Result := Check;
end;

{ ---- compressor ---- }

constructor TLzmaCompressor.Create(Format: Integer;
  Check: Integer; Preset: Integer;
  Filters: TLzmaFilterArray);
var
  Ret: Integer;
  Chain: TByteArray;
  OptBuf: TByteArray;
  UsePreset: UInt32;
begin
  inherited Create;
  LoadLib;
  ValidateFormat(Format);
  { this one is only for reading }
  if Format = FORMAT_AUTO then
    raise ELzmaError.Create(
      'Invalid container format: 0');
  { filters are only allowed for some formats }
  if Length(Filters) > 0 then
  begin
    if Format = FORMAT_ALONE then
    begin
      { the old format has room for one filter only }
      if (Length(Filters) <> 1) or
        (Filters[0].Id <> FILTER_LZMA1) then
        raise ELzmaError.Create(
          'Invalid filter chain for FORMAT_ALONE - ' +
          'must be a single LZMA1 filter');
    end
    else if Format <> FORMAT_RAW then
      raise ELzmaError.Create(
        'Cannot specify filters except with FORMAT_RAW');
    if Preset >= 0 then
      raise ELzmaError.Create(
        'Cannot specify both preset and filter chain');
  end;
  if (Format = FORMAT_RAW) and (Filters = nil) then
    raise ELzmaError.Create(
      'Must specify filters for FORMAT_RAW');
  { also refuses a check that the format cannot hold }
  Check := ResolveCheck(Format, Check);
  StreamInit(FStreamBuf);
  FInitialized := False;
  FFlushed := False;
  { a filter chain and no preset, or neither of them }
  if Preset < 0 then
    UsePreset := PRESET_DEFAULT
  else
    UsePreset := UInt32(Preset);
  case Format of
    FORMAT_XZ:
    begin
      Ret := fnEasyEncoder(@FStreamBuf[0], UsePreset, Check);
      CheckRet(Ret);
    end;
    FORMAT_ALONE:
    begin
      { the old format wants its settings in a block of their own }
      if Length(Filters) > 0 then
      begin
        if (Length(Filters) <> 1) or
          (Filters[0].Id <> FILTER_LZMA1) then
          raise ELzmaError.Create(
            'Invalid filter chain for FORMAT_ALONE - ' +
            'must be a single LZMA1 filter');
        SetLength(OptBuf, StreamBufSize);
        FillChar(OptBuf[0], Length(OptBuf), 0);
        ApplyLzmaOptions(Filters[0], OptBuf);
      end
      else
      begin
        SetLength(OptBuf, StreamBufSize);
        FillChar(OptBuf[0], Length(OptBuf), 0);
        if fnLzmaPreset(@OptBuf[0], UsePreset) then
          raise ELzmaError.Create(
            'Invalid or unsupported options');
      end;
      { keep it, as the library holds a pointer to it }
      SetLength(FFilterBufs, 1);
      FFilterBufs[0] := OptBuf;
      Ret := fnAloneEncoder(@FStreamBuf[0],
        @FFilterBufs[0][0]);
      CheckRet(Ret);
    end;
    FORMAT_RAW:
    begin
      Chain := BuildFilterChain(Filters, FFilterBufs);
      Ret := fnRawEncoder(@FStreamBuf[0], @Chain[0]);
      CheckRet(Ret);
    end;
  end;
  { only now there is something to free in the library }
  FInitialized := True;
end;

destructor TLzmaCompressor.Destroy;
begin
  if FInitialized then
    fnEnd(@FStreamBuf[0]);
  FInitialized := False;
  inherited Destroy;
end;

function TLzmaCompressor.Feed(const Data: TByteArray;
  Action: Integer): TByteArray;
var
  Chunk: TByteArray;
  Produced: Integer;
  Ret: Integer;
begin
  Result := nil;
  { the input: a pointer and its length }
  StreamSetPtr(FStreamBuf, 0,
    nil);
  if Length(Data) > 0 then
    StreamSetPtr(FStreamBuf, 0, @Data[0]);
  StreamSetU64(FStreamBuf, 8, UInt64(Length(Data)));
  SetLength(Chunk, 65536);
  while True do
  begin
    { the output: a new block each round }
    StreamSetPtr(FStreamBuf, 24, @Chunk[0]);
    StreamSetU64(FStreamBuf, 32, UInt64(Length(Chunk)));
    Ret := fnCode(@FStreamBuf[0], Action);
    { no data twice in a row is not an error }
    if (Ret = LZMA_BUF_ERROR) and (Data = nil) and
      (StreamGetU64(FStreamBuf, 32) > 0) then
      Ret := LZMA_OK;
    CheckRet(Ret);
    { the library counts down the free space }
    Produced := Length(Chunk) -
      Integer(StreamGetU64(FStreamBuf, 32));
    if Produced > 0 then
    begin
      SetLength(Result, Length(Result) + Produced);
      Move(Chunk[0], Result[Length(Result) - Produced],
        Produced);
    end;
    { all has been written }
    if Ret = LZMA_STREAM_END then
      Break;
    { all input is taken; the rest comes with later calls }
    if (StreamGetU64(FStreamBuf, 8) = 0) and
      (Action = LZMA_RUN) then
      Break;
    { nothing more comes }
    if (Produced = 0) and (Action = LZMA_FINISH) and
      (StreamGetU64(FStreamBuf, 8) = 0) then
      Break;
  end;
end;

function TLzmaCompressor.Compress(
  const Data: TByteArray): TByteArray;
begin
  if FFlushed then
    raise ELzmaError.Create('Compressor has been flushed');
  Result := Feed(Data, LZMA_RUN);
end;

function TLzmaCompressor.Flush: TByteArray;
begin
  if FFlushed then
    raise ELzmaError.Create('Repeated call to flush()');
  { no data after this }
  FFlushed := True;
  Result := Feed(nil, LZMA_FINISH);
end;

{ ---- decompressor ---- }

constructor TLzmaDecompressor.Create(Format: Integer;
  MemLimit: UInt64; Filters: TLzmaFilterArray);
var
  Ret: Integer;
  Chain: TByteArray;
  UseMemLimit: UInt64;
begin
  inherited Create;
  LoadLib;
  ValidateFormat(Format);
  if Length(Filters) > 0 then
  begin
    if Format <> FORMAT_RAW then
      raise ELzmaError.Create(
        'Cannot specify filters except with FORMAT_RAW');
  end;
  if (Format = FORMAT_RAW) and (Filters = nil) then
    raise ELzmaError.Create(
      'Must specify filters for FORMAT_RAW');
  StreamInit(FStreamBuf);
  FInitialized := False;
  FEof := False;
  FPending := nil;
  FUnusedData := nil;
  { 0 means no limit }
  if MemLimit = 0 then
    UseMemLimit := UInt64($FFFFFFFFFFFFFFFF)
  else
    UseMemLimit := MemLimit;
  case Format of
    FORMAT_XZ:
    begin
      Ret := fnStreamDecoder(@FStreamBuf[0], UseMemLimit, 0);
      CheckRet(Ret);
    end;
    FORMAT_ALONE:
    begin
      Ret := fnAloneDecoder(@FStreamBuf[0], UseMemLimit);
      CheckRet(Ret);
    end;
    FORMAT_AUTO:
    begin
      Ret := fnAutoDecoder(@FStreamBuf[0], UseMemLimit, 0);
      CheckRet(Ret);
    end;
    FORMAT_RAW:
    begin
      Chain := BuildFilterChain(Filters, FFilterBufs);
      Ret := fnRawDecoder(@FStreamBuf[0], @Chain[0]);
      CheckRet(Ret);
    end;
  end;
  FInitialized := True;
end;

destructor TLzmaDecompressor.Destroy;
begin
  if FInitialized then
    fnEnd(@FStreamBuf[0]);
  FInitialized := False;
  inherited Destroy;
end;

function TLzmaDecompressor.Eof: Boolean;
begin
  Result := FEof;
end;

function TLzmaDecompressor.UnusedData: TByteArray;
begin
  { a copy, so that the caller cannot change it }
  Result := Copy(FUnusedData);
end;

function TLzmaDecompressor.NeedsInput: Boolean;
begin
  { it could still give more without new data }
  Result := (not FEof) and (Length(FPending) = 0);
end;

function TLzmaDecompressor.Decompress(const Data: TByteArray;
  MaxLength: Int64): TByteArray;
var
  Chunk: TByteArray;
  Quota, Produced, Ret: Integer;
  ConsumedTotal, PendingLen: Integer;
begin
  Result := nil;
  if FEof then
    raise ELzmaError.Create('Already at end of stream');
  { what was left over goes first }
  if Length(Data) > 0 then
    AppendBytes(FPending, Data);
  if MaxLength = 0 then
    Exit;
  while True do
  begin
    PendingLen := Length(FPending);
    { nothing to work on }
    if PendingLen = 0 then
      Break;
    if MaxLength >= 0 then
    begin
      { no more than the caller wants }
      Quota := Integer(MaxLength - Length(Result));
      if Quota <= 0 then
        Break;
      if Quota > 65536 then
        Quota := 65536;
    end
    else
      Quota := 65536;
    SetLength(Chunk, Quota);
    StreamSetPtr(FStreamBuf, 0, @FPending[0]);
    StreamSetU64(FStreamBuf, 8, UInt64(PendingLen));
    StreamSetPtr(FStreamBuf, 24, @Chunk[0]);
    StreamSetU64(FStreamBuf, 32, UInt64(Quota));
    Ret := fnCode(@FStreamBuf[0], LZMA_RUN);
    CheckRet(Ret);
    { the library counts down the free space }
    Produced := Quota - Integer(StreamGetU64(FStreamBuf, 32));
    if Produced > 0 then
    begin
      SetLength(Result, Length(Result) + Produced);
      Move(Chunk[0], Result[Length(Result) - Produced],
        Produced);
    end;
    { how much of the input was used }
    ConsumedTotal := PendingLen -
      Integer(StreamGetU64(FStreamBuf, 8));
    if ConsumedTotal > 0 then
    begin
      { move the rest to the front }
      if ConsumedTotal < PendingLen then
        Move(FPending[ConsumedTotal], FPending[0],
          PendingLen - ConsumedTotal);
      SetLength(FPending, PendingLen - ConsumedTotal);
    end;
    { what follows does not belong to this stream }
    if Ret = LZMA_STREAM_END then
    begin
      FEof := True;
      FUnusedData := Copy(FPending);
      FPending := nil;
      Break;
    end;
    if (Length(FPending) = 0) and (Produced = 0) then
      Break;
    if (MaxLength >= 0) and
      (Length(Result) >= MaxLength) then
      Break;
    { no step forward, so it waits for more data }
    if (ConsumedTotal = 0) and (Produced = 0) then
      Break;
  end;
end;

function LzmaCompress(const Data: TByteArray;
  Format: Integer; Check: Integer; Preset: Integer;
  Filters: TLzmaFilterArray): TByteArray;
var
  Comp: TLzmaCompressor;
begin
  Comp := TLzmaCompressor.Create(Format, Check, Preset,
    Filters);
  try
    Result := Comp.Compress(Data);
    AppendBytes(Result, Comp.Flush);
  finally
    Comp.Free;
  end;
end;

function LzmaDecompress(const Data: TByteArray;
  Format: Integer; MemLimit: UInt64;
  Filters: TLzmaFilterArray): TByteArray;
var
  Current: TByteArray;
  Decomp: TLzmaDecompressor;
  Res: TByteArray;
  HadResults: Boolean;
begin
  Result := nil;
  Current := Copy(Data);
  HadResults := False;
  { several streams can stand one after the other }
  while True do
  begin
    Decomp := TLzmaDecompressor.Create(Format, MemLimit,
      Filters);
    try
      try
        Res := Decomp.Decompress(Current, -1);
      except
        on E: ELzmaError do
        begin
          { anything after a good stream that is no stream is ignored }
          if HadResults then
            Break
          else
            raise;
        end;
      end;
      AppendBytes(Result, Res);
      HadResults := True;
      { the data was cut off }
      if not Decomp.Eof then
        raise ELzmaError.Create(
          'Compressed data ended before the ' +
          'end-of-stream marker was reached');
      { go on with what follows }
      Current := Decomp.UnusedData;
      if Length(Current) = 0 then
        Break;
    finally
      Decomp.Free;
    end;
  end;
end;

{ ---- TLzmaFile ---- }

constructor TLzmaFile.CreateRead(Stream: TStream;
  Format: Integer; MemLimit: UInt64;
  Filters: TLzmaFilterArray);
begin
  inherited Create;
  FStream := Stream;
  FOwnedStream := nil;
  FClosed := False;
  FReading := True;
  FFormat := Format;
  FMemLimit := MemLimit;
  FFilters := Filters;
  { this object only reads }
  FCompressor := nil;
  InitRead;
end;

constructor TLzmaFile.CreateReadFromFile(
  const FileName: string; Format: Integer;
  MemLimit: UInt64; Filters: TLzmaFilterArray);
begin
  inherited Create;
  FOwnedStream := TFileStream.Create(FileName, fmOpenRead);
  FStream := FOwnedStream;
  FClosed := False;
  FReading := True;
  FFormat := Format;
  FMemLimit := MemLimit;
  FFilters := Filters;
  FCompressor := nil;
  { close the file again when the start fails }
  try
    InitRead;
  except
    FOwnedStream.Free;
    FOwnedStream := nil;
    raise;
  end;
end;

constructor TLzmaFile.CreateWrite(Stream: TStream;
  Format: Integer; Check: Integer; Preset: Integer;
  Filters: TLzmaFilterArray);
begin
  inherited Create;
  FStream := Stream;
  FOwnedStream := nil;
  FClosed := False;
  FReading := False;
  FFormat := Format;
  FMemLimit := 0;
  FFilters := Filters;
  FDecompressor := nil;
  FCompressor := TLzmaCompressor.Create(Format, Check,
    Preset, Filters);
  { the place counts the bytes before they are packed }
  FPos := 0;
end;

constructor TLzmaFile.CreateWriteToFile(
  const FileName: string; AppendMode: Boolean;
  Format: Integer; Check: Integer; Preset: Integer;
  Filters: TLzmaFilterArray);
var
  Mode: Word;
begin
  inherited Create;
  { a new stream goes behind the old ones }
  if AppendMode then
    Mode := fmOpenReadWrite
  else
    Mode := fmCreate;
  FOwnedStream := TFileStream.Create(FileName, Mode);
  if AppendMode then
    FOwnedStream.Seek(0, soEnd);
  FStream := FOwnedStream;
  FClosed := False;
  FReading := False;
  FFormat := Format;
  FMemLimit := 0;
  FFilters := Filters;
  FDecompressor := nil;
  try
    FCompressor := TLzmaCompressor.Create(Format, Check,
      Preset, Filters);
  except
    FOwnedStream.Free;
    FOwnedStream := nil;
    raise;
  end;
  FPos := 0;
end;

destructor TLzmaFile.Destroy;
begin
  { an error here could not be told to anyone }
  try
    Close;
  except
  end;
  inherited Destroy;
end;

procedure TLzmaFile.InitRead;
begin
  FDecompressor := TLzmaDecompressor.Create(FFormat,
    FMemLimit, FFilters);
  FPos := 0;
  FBuffered := nil;
  FBufferedPos := 0;
  FSourceEof := False;
  FPending := nil;
end;

procedure TLzmaFile.RestartRead;
begin
  FDecompressor.Free;
  { restart underlying stream when seekable }
  FStream.Seek(0, soBeginning);
  InitRead;
end;

procedure TLzmaFile.CheckOpen;
begin
  if FClosed then
    raise ELzmaError.Create('I/O operation on closed file');
end;

procedure TLzmaFile.Close;
var
  Tail: TByteArray;
begin
  { a second call does nothing }
  if FClosed then
    Exit;
  { first, so that an error below does not bring us here again }
  FClosed := True;
  try
    if not FReading then
    begin
      if FCompressor <> nil then
      begin
        { the end of the stream is still inside of the packer }
        Tail := FCompressor.Flush;
        if Length(Tail) > 0 then
          FStream.Write(Tail[0], Length(Tail));
      end;
    end;
  { let go of all, also after an error }
  finally
    if FCompressor <> nil then
    begin
      FCompressor.Free;
      FCompressor := nil;
    end;
    if FDecompressor <> nil then
    begin
      FDecompressor.Free;
      FDecompressor := nil;
    end;
    { only a file that was opened here }
    if FOwnedStream <> nil then
    begin
      FOwnedStream.Free;
      FOwnedStream := nil;
    end;
    FStream := nil;
  end;
end;

function TLzmaFile.Closed: Boolean;
begin
  Result := FClosed;
end;

function TLzmaFile.Readable: Boolean;
begin
  CheckOpen;
  Result := FReading;
end;

function TLzmaFile.Writable: Boolean;
begin
  CheckOpen;
  Result := not FReading;
end;

function TLzmaFile.ReadRawOutput(Want: Integer): TByteArray;
var
  ChunkIn: array[0..8191] of Byte;
  Got: Integer;
  OutData: TByteArray;
begin
  Result := nil;
  while Length(Result) < Want do
  begin
    if FDecompressor.Eof then
      Break;
    { it has more without new input }
    if not FDecompressor.NeedsInput then
    begin
      OutData := FDecompressor.Decompress(nil,
        Want - Length(Result));
      AppendBytes(Result, OutData);
      Continue;
    end;
    { the file is at its end }
    if FSourceEof then
      Break;
    Got := FStream.Read(ChunkIn, SizeOf(ChunkIn));
    if Got = 0 then
    { 0 bytes means the end }
    begin
      FSourceEof := True;
      Break;
    end;
    SetLength(FPending, Got);
    Move(ChunkIn[0], FPending[0], Got);
    { only as much as is wanted, the rest stays inside }
    OutData := FDecompressor.Decompress(FPending,
      Want - Length(Result));
    FPending := nil;
    AppendBytes(Result, OutData);
  end;
end;

function TLzmaFile.Read(Size: Int64): TByteArray;
var
  Have, Take, WantChunk: Integer;
  Chunk: TByteArray;
begin
  CheckOpen;
  if not FReading then
    raise ELzmaError.Create('File not open for reading');
  Result := nil;
  if Size = 0 then
    Exit;
  { drain buffered leftovers first }
  Have := Length(FBuffered) - FBufferedPos;
  if Have > 0 then
  begin
    { all, or no more than asked for }
    if Size < 0 then
      Take := Have
    else if Have <= Size then
      Take := Have
    else
      Take := Integer(Size);
    SetLength(Result, Take);
    Move(FBuffered[FBufferedPos], Result[0], Take);
    FBufferedPos := FBufferedPos + Take;
    FPos := FPos + Take;
    if (Size >= 0) and (Length(Result) = Size) then
      Exit;
  end;
  while (Size < 0) or (Length(Result) < Size) do
  begin
    { read all: one big block after the other }
    if Size < 0 then
      WantChunk := 65536
    else
      WantChunk := Integer(Size) - Length(Result);
    Chunk := ReadRawOutput(WantChunk);
    if Length(Chunk) = 0 then
    begin
      { the file ends in the middle of the stream }
      if (not FDecompressor.Eof) and FSourceEof then
        raise ELzmaError.Create(
          'Compressed file ended before the ' +
          'end-of-stream marker was reached');
      Break;
    end;
    FPos := FPos + Length(Chunk);
    AppendBytes(Result, Chunk);
    FBuffered := nil;
    FBufferedPos := 0;
  end;
end;

function TLzmaFile.ReadLine(Size: Int64): TByteArray;
var
  One: TByteArray;
begin
  Result := nil;
  CheckOpen;
  if not FReading then
    raise ELzmaError.Create('File not open for reading');
  while (Size < 0) or (Int64(Length(Result)) < Size) do
  begin
    One := Read(1);
    { the end of the file }
    if Length(One) = 0 then
      Break;
    AppendBytes(Result, One);
    { the line end belongs to the line }
    if One[0] = 10 then
      Break;
  end;
end;

function TLzmaFile.Write(const Data: TByteArray): Int64;
var
  OutData: TByteArray;
begin
  CheckOpen;
  if FReading then
    raise ELzmaError.Create('File not open for writing');
  OutData := FCompressor.Compress(Data);
  if Length(OutData) > 0 then
    FStream.Write(OutData[0], Length(OutData));
  { the place counts the bytes as they were given }
  FPos := FPos + Length(Data);
  Result := Length(Data);
end;

function TLzmaFile.Seek(Offset: Int64;
  Whence: Integer): Int64;
var
  Target, ToSkip, Skipped, EndPos: Int64;
  Chunk: TByteArray;
begin
  CheckOpen;
  if not FReading then
    raise ELzmaError.Create(
      'Seeking is only supported on files open for reading');
  if Whence = 2 then
  begin
    { read to end counting position, then restart/skip }
    while True do
    begin
      Chunk := Read(65536);
      if Length(Chunk) = 0 then
        Break;
    end;
    EndPos := FPos;
    Target := EndPos + Offset;
    if Target < 0 then
      Target := 0;
    { packed data cannot go back, so begin again }
    if Target < FPos then
      RestartRead;
    ToSkip := Target - FPos;
  end
  else if Whence = 0 then
  begin
    Target := Offset;
    if Target < 0 then
      Target := 0;
    { packed data cannot go back, so begin again }
    if Target < FPos then
      RestartRead;
    ToSkip := Target - FPos;
  end
  else if Whence = 1 then
  begin
    Target := FPos + Offset;
    if Target < 0 then
      Target := 0;
    { packed data cannot go back, so begin again }
    if Target < FPos then
      RestartRead;
    ToSkip := Target - FPos;
  end
  else
    raise ELzmaError.Create('Invalid whence value');
  { read and throw away until the place is reached }
  while ToSkip > 0 do
  begin
    if ToSkip > 65536 then
      Skipped := 65536
    else
      Skipped := ToSkip;
    Chunk := Read(Skipped);
    if Length(Chunk) = 0 then
      Break;
    ToSkip := ToSkip - Length(Chunk);
  end;
  Result := FPos;
end;

function TLzmaFile.Tell: Int64;
begin
  CheckOpen;
  Result := FPos;
end;

end.
