unit Lzma;

{ Lzma - Free Pascal port of Python's lzma module.

  Translated from CPython 3.12 Lib/lzma.py and Modules/_lzmamodule.c. Like
  Python's module this one calls liblzma, which is loaded when it is first
  used; ELzmaError tells that it is missing.

    LZMACompressor, LZMADecompressor   TLzmaCompressor, TLzmaDecompressor
    LZMAFile                           TLzmaFile, a stream of PyIO
    open, compress, decompress         LzmaOpen, LzmaCompress,
                                       LzmaDecompress
    is_check_supported                 LzmaIsCheckSupported
    LZMAError                          ELzmaError
    _encode_filter_properties,         LzmaEncodeFilterProperties,
    _decode_filter_properties          LzmaDecodeFilterProperties

  What stands for None: -1 for a preset and for a format of a file, 0 for a
  memory limit, nil for a list of filters. A filter is a record instead of
  a dictionary; LzmaFilter makes one in which no option is given. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO, CompressIO;

type
  { LZMAError, and a library that cannot be loaded }
  ELzmaError = class(EPyError)
  public
    function PyName: string; override;
  end;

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
  { the specification of a filter; see LzmaFilter }
  TLzmaFilter = record
    Id: UInt64;
    { for LZMA1 and LZMA2, -1 if not given }
    Preset: Int64;
    DictSize: UInt32; { 0 if not given }
    Lc, Lp, Pb, Mode, NiceLen, Mf: Integer;
    Depth: Integer; { 0 if not given }
    { for DELTA }
    Dist: UInt32;
    { for X86 and the others }
    StartOffset: UInt32;
  end;
  TLzmaFilterArray = array of TLzmaFilter;

  {$PUSH}{$PACKRECORDS C}
  { lzma_stream }
  TLzmaStream = record
    NextIn: PByte;
    AvailIn: SizeUInt;
    TotalIn: UInt64;
    NextOut: PByte;
    AvailOut: SizeUInt;
    TotalOut: UInt64;
    Allocator, Internal: Pointer;
    ReservedPtr: array[0..3] of Pointer;
    SeekPos, Reserved2: UInt64;
    Reserved3, Reserved4: SizeUInt;
    ReservedEnum: array[0..1] of Integer;
  end;
  {$POP}

  { LZMACompressor }
  TLzmaCompressor = class(TStreamCompressor)
  private
    FStream: TLzmaStream;
    FFlushed: Boolean;
    function Run(const Data: TByteArray; Action: Integer): TByteArray;
  public
    { Preset is 0 to 9, optionally together with PRESET_EXTREME. Check -1
      is the usual one of the format. }
    constructor Create(Format: Integer = FORMAT_XZ; Check: Integer = -1;
      Preset: Int64 = -1; Filters: TLzmaFilterArray = nil);
    destructor Destroy; override;
    function Compress(const Data: TByteArray): TByteArray; override;
    function Flush: TByteArray; override;
  end;

  { LZMADecompressor: one stream. What follows its end is UnusedData. }
  TLzmaDecompressor = class(TStreamDecompressor)
  private
    FStream: TLzmaStream;
    FEof, FNeedsInput: Boolean;
    FCheck: Integer;
    FPending, FUnused: TByteArray;
  public
    constructor Create(Format: Integer = FORMAT_AUTO; MemLimit: UInt64 = 0;
      Filters: TLzmaFilterArray = nil);
    destructor Destroy; override;
    function Decompress(const Data: TByteArray; MaxLength: Int64 = -1):
      TByteArray; override;
    function Eof: Boolean; override;
    function NeedsInput: Boolean; override;
    function UnusedData: TByteArray; override;
    { the integrity check of the stream, CHECK_UNKNOWN before its header
      was read }
    property Check: Integer read FCheck;
  end;

  { LZMAFile; modes r, w, x and a, each also with b }
  TLzmaFile = class(TCompressedFile)
  private
    FFormat: Integer;
    FMemLimit: UInt64;
    FFilters: TLzmaFilterArray;
    procedure Open(const FileName, AMode: string; FileObj: TBinaryIOBase;
      AStream: TStream; Format, Check: Integer; Preset: Int64;
      const Filters: TLzmaFilterArray);
  protected
    function NewDecompressor: TStreamDecompressor; override;
    function TrailingError: ExceptClass; override;
  public
    { Format -1 is FORMAT_AUTO for reading, else FORMAT_XZ }
    constructor Create(const FileName: string; const AMode: string = 'r';
      Format: Integer = -1; Check: Integer = -1; Preset: Int64 = -1;
      Filters: TLzmaFilterArray = nil);
    { FileObj is left open }
    constructor Create(FileObj: TBinaryIOBase; const AMode: string = 'r';
      Format: Integer = -1; Check: Integer = -1; Preset: Int64 = -1;
      Filters: TLzmaFilterArray = nil);
    { Pascal additions: over a TStream, which is left open; for reading
      with a limit of the memory }
    constructor CreateRead(Stream: TStream; Format: Integer = FORMAT_AUTO;
      MemLimit: UInt64 = 0; Filters: TLzmaFilterArray = nil);
    constructor CreateReadFromFile(const FileName: string;
      Format: Integer = FORMAT_AUTO; MemLimit: UInt64 = 0;
      Filters: TLzmaFilterArray = nil);
    constructor CreateWrite(Stream: TStream; Format: Integer = FORMAT_XZ;
      Check: Integer = -1; Preset: Int64 = -1;
      Filters: TLzmaFilterArray = nil);
    constructor CreateWriteToFile(const FileName: string;
      AppendMode: Boolean = False; Format: Integer = FORMAT_XZ;
      Check: Integer = -1; Preset: Int64 = -1;
      Filters: TLzmaFilterArray = nil);
    function PyClass: string; override;
  end;

{ open(): a TLzmaFile, or for a mode with t a TTextIOWrapper. The result is
  the caller's. Encoding, Errors and Newline are for texts only. }
function LzmaOpen(const FileName: string; const Mode: string = 'rb';
  Format: Integer = -1; Check: Integer = -1; Preset: Int64 = -1;
  Filters: TLzmaFilterArray = nil; const Encoding: string = '';
  const Errors: string = ''; const Newline: string = NewlineNone): TIOBase;
{ The same over a file object, which is left open }
function LzmaOpen(FileObj: TBinaryIOBase; const Mode: string = 'rb';
  Format: Integer = -1; Check: Integer = -1; Preset: Int64 = -1;
  Filters: TLzmaFilterArray = nil; const Encoding: string = '';
  const Errors: string = ''; const Newline: string = NewlineNone): TIOBase;

function LzmaCompress(const Data: TByteArray; Format: Integer = FORMAT_XZ;
  Check: Integer = -1; Preset: Int64 = -1;
  Filters: TLzmaFilterArray = nil): TByteArray;
{ All the streams in Data }
function LzmaDecompress(const Data: TByteArray;
  Format: Integer = FORMAT_AUTO; MemLimit: UInt64 = 0;
  Filters: TLzmaFilterArray = nil): TByteArray;
function LzmaIsCheckSupported(Check: Integer): Boolean;

{ a filter with this id, and maybe a preset; the options are those of the
  preset, and of a DELTA filter the distance 1 }
function LzmaFilter(Id: UInt64; Preset: Int64 = -1): TLzmaFilter;
{ The options of a filter as bytes, without its id }
function LzmaEncodeFilterProperties(const Filter: TLzmaFilter): TByteArray;
{ and back; only the options that the bytes can hold are set }
function LzmaDecodeFilterProperties(Id: UInt64; const Props: TByteArray):
  TLzmaFilter;

function LzmaAvailable: Boolean;
{ the version of the library }
function LzmaLibVersion: string;

implementation

uses
  DynLibs, StringX;

const
  { lzma_ret }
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

  { lzma_action }
  LZMA_RUN = 0;
  LZMA_FINISH = 3;

  { LZMA_TELL_NO_CHECK or LZMA_TELL_ANY_CHECK }
  DECODER_FLAGS = 5;
  FILTERS_MAX = 4;
  { LZMA_VLI_UNKNOWN: the id after the last filter }
  VLI_UNKNOWN = High(UInt64);

  { the names on Linux, macOS and Windows }
  LIBRARY_NAMES: array[0..4] of string = ('liblzma.so.5', 'liblzma.so',
    'liblzma.5.dylib', 'liblzma.dylib', 'liblzma-5.dll');

type
  {$PUSH}{$PACKRECORDS C}
  { lzma_options_lzma; the last part is reserved, or for newer versions }
  TOptionsLzma = record
    DictSize: UInt32;
    PresetDict: Pointer;
    PresetDictSize, Lc, Lp, Pb: UInt32;
    Mode: Integer;
    NiceLen: UInt32;
    Mf: Integer;
    Depth: UInt32;
    Reserved: array[0..23] of Pointer;
  end;
  { lzma_options_delta }
  TOptionsDelta = record
    DeltaType: Integer;
    Dist: UInt32;
    Reserved: array[0..7] of Pointer;
  end;
  { lzma_options_bcj }
  TOptionsBcj = record
    StartOffset: UInt32;
  end;
  { lzma_filter }
  TFilterEntry = record
    Id: UInt64;
    Options: Pointer;
  end;
  PFilterEntry = ^TFilterEntry;
  { lzma_allocator }
  TAllocator = record
    Alloc, Free, Opaque: Pointer;
  end;
  {$POP}
  { filters as liblzma wants them, with their options }
  TOptions = record
    case Integer of
      0: (Lzma: TOptionsLzma);
      1: (Delta: TOptionsDelta);
      2: (Bcj: TOptionsBcj);
  end;
  TFilterChain = record
    Entries: array[0..FILTERS_MAX] of TFilterEntry;
    Options: array[0..FILTERS_MAX - 1] of TOptions;
  end;

{ the functions of the library, found when they are needed first }
var
  LibLock: TRTLCriticalSection;
  LibHandle: TLibHandle = NilHandle;
  LibTried: Boolean = False;
  LibComplete: Boolean = False;
  LzmaCode: function(var S: TLzmaStream; Action: Integer): Integer; cdecl;
  LzmaEnd: procedure(var S: TLzmaStream); cdecl;
  EasyEncoder: function(var S: TLzmaStream; Preset: UInt32;
    Check: Integer): Integer; cdecl;
  StreamEncoder: function(var S: TLzmaStream; Filters: PFilterEntry;
    Check: Integer): Integer; cdecl;
  AloneEncoder: function(var S: TLzmaStream; var Options: TOptionsLzma):
    Integer; cdecl;
  RawEncoder, RawDecoder: function(var S: TLzmaStream;
    Filters: PFilterEntry): Integer; cdecl;
  StreamDecoder, AutoDecoder: function(var S: TLzmaStream;
    MemLimit: UInt64; Flags: UInt32): Integer; cdecl;
  AloneDecoder: function(var S: TLzmaStream; MemLimit: UInt64): Integer;
    cdecl;
  { gives an lzma_bool, which is one byte }
  LzmaPreset: function(var Options: TOptionsLzma; Preset: UInt32): Byte;
    cdecl;
  CheckIsSupported: function(Check: Integer): Byte; cdecl;
  GetCheck: function(var S: TLzmaStream): Integer; cdecl;
  VersionString: function: PChar; cdecl;
  PropertiesSize: function(out Size: UInt32; var Filter: TFilterEntry):
    Integer; cdecl;
  PropertiesEncode: function(var Filter: TFilterEntry; Props: PByte):
    Integer; cdecl;
  PropertiesDecode: function(var Filter: TFilterEntry;
    var Allocator: TAllocator; Props: PByte; Size: SizeUInt): Integer;
    cdecl;

function LzmaAvailable: Boolean;

  { the address of a function; without it the library is of no use }
  procedure Find(const Name: string; out Address);
  begin
    Pointer(Address) := GetProcAddress(LibHandle, Name);
    if Pointer(Address) = nil then
      LibComplete := False;
  end;

var
  Name: string;
begin
  { only one thread may load it }
  EnterCriticalSection(LibLock);
  try
    if not LibTried then
    begin
      { try only once, also when it fails }
      LibTried := True;
      for Name in LIBRARY_NAMES do
        if LibHandle = NilHandle then
          LibHandle := LoadLibrary(Name);
      if LibHandle <> NilHandle then
      begin
        LibComplete := True;
        Find('lzma_code', LzmaCode);
        Find('lzma_end', LzmaEnd);
        Find('lzma_easy_encoder', EasyEncoder);
        Find('lzma_stream_encoder', StreamEncoder);
        Find('lzma_alone_encoder', AloneEncoder);
        Find('lzma_raw_encoder', RawEncoder);
        Find('lzma_raw_decoder', RawDecoder);
        Find('lzma_stream_decoder', StreamDecoder);
        Find('lzma_auto_decoder', AutoDecoder);
        Find('lzma_alone_decoder', AloneDecoder);
        Find('lzma_lzma_preset', LzmaPreset);
        Find('lzma_check_is_supported', CheckIsSupported);
        Find('lzma_get_check', GetCheck);
        Find('lzma_version_string', VersionString);
        Find('lzma_properties_size', PropertiesSize);
        Find('lzma_properties_encode', PropertiesEncode);
        Find('lzma_properties_decode', PropertiesDecode);
      end;
    end;
    Result := LibComplete;
  finally
    LeaveCriticalSection(LibLock);
  end;
end;

procedure NeedLibrary;
begin
  if not LzmaAvailable then
    raise ELzmaError.Create('liblzma shared library not found');
end;

function ELzmaError.PyName: string;
begin
  Result := 'LZMAError';
end;

function LzmaLibVersion: string;
begin
  NeedLibrary;
  Result := StrPas(VersionString());
end;

function LzmaIsCheckSupported(Check: Integer): Boolean;
begin
  NeedLibrary;
  Result := CheckIsSupported(Check) <> 0;
end;

{ catch_lzma_error }
procedure CheckCode(Code: Integer);
var
  Text: string;
begin
  case Code of
    LZMA_OK, LZMA_GET_CHECK, LZMA_NO_CHECK, LZMA_STREAM_END: Exit;
    LZMA_UNSUPPORTED_CHECK: Text := 'Unsupported integrity check';
    LZMA_MEM_ERROR: raise EOutOfMemory.Create('');
    LZMA_MEMLIMIT_ERROR: Text := 'Memory usage limit exceeded';
    LZMA_FORMAT_ERROR: Text := 'Input format not supported by decoder';
    LZMA_OPTIONS_ERROR: Text := 'Invalid or unsupported options';
    LZMA_DATA_ERROR: Text := 'Corrupt input data';
    LZMA_BUF_ERROR: Text := 'Insufficient buffer space';
    LZMA_PROG_ERROR: Text := 'Internal error';
  else
    Text := 'Unrecognized error from liblzma: ' + IntToStr(Code);
  end;
  raise ELzmaError.Create(Text);
end;

{ ---- filters ---- }

function LzmaFilter(Id: UInt64; Preset: Int64): TLzmaFilter;
begin
  Result := Default(TLzmaFilter);
  Result.Id := Id;
  Result.Preset := Preset;
  Result.Lc := -1;
  Result.Lp := -1;
  Result.Pb := -1;
  Result.Mode := -1;
  Result.NiceLen := -1;
  Result.Mf := -1;
  Result.Dist := 1;
end;

{ -1 stands for the preset that is used without one }
procedure SetPreset(var Options: TOptionsLzma; Preset: Int64);
begin
  if Preset < 0 then
    Preset := PRESET_DEFAULT;
  if LzmaPreset(Options, UInt32(Preset and $FFFFFFFF)) <> 0 then
    raise ELzmaError.CreateFmt('Invalid compression preset: %d', [Preset]);
end;

{ parse_filter_chain_spec: the options stay in Chain, which must not move
  as long as it is used }
procedure BuildChain(const Filters: TLzmaFilterArray;
  out Chain: TFilterChain);
var
  I: Integer;

  procedure SetLzma(const F: TLzmaFilter; var O: TOptionsLzma);
  begin
    { First, fill in default values for all the options using a preset.
      Then, override the defaults with any values given by the caller. }
    SetPreset(O, F.Preset);
    if F.DictSize <> 0 then
      O.DictSize := F.DictSize;
    if F.Lc >= 0 then
      O.Lc := F.Lc;
    if F.Lp >= 0 then
      O.Lp := F.Lp;
    if F.Pb >= 0 then
      O.Pb := F.Pb;
    if F.Mode >= 0 then
      O.Mode := F.Mode;
    if F.NiceLen >= 0 then
      O.NiceLen := F.NiceLen;
    if F.Mf >= 0 then
      O.Mf := F.Mf;
    if F.Depth <> 0 then
      O.Depth := F.Depth;
  end;

begin
  Chain := Default(TFilterChain);
  if Length(Filters) > FILTERS_MAX then
    raise EPyValueError.CreateFmt('Too many filters - liblzma supports a ' +
      'maximum of %d', [FILTERS_MAX]);
  for I := 0 to High(Filters) do
  begin
    Chain.Entries[I].Id := Filters[I].Id;
    Chain.Entries[I].Options := @Chain.Options[I];
    case Filters[I].Id of
      FILTER_LZMA1, FILTER_LZMA2:
        SetLzma(Filters[I], Chain.Options[I].Lzma);
      FILTER_DELTA:
        { the type is 0, LZMA_DELTA_TYPE_BYTE }
        Chain.Options[I].Delta.Dist := Filters[I].Dist;
      FILTER_X86, FILTER_POWERPC, FILTER_IA64, FILTER_ARM,
      FILTER_ARMTHUMB, FILTER_SPARC:
        Chain.Options[I].Bcj.StartOffset := Filters[I].StartOffset;
    else
      raise EPyValueError.CreateFmt('Invalid filter ID: %u',
        [Filters[I].Id]);
    end;
  end;
  Chain.Entries[Length(Filters)].Id := VLI_UNKNOWN;
end;

function LzmaEncodeFilterProperties(const Filter: TLzmaFilter): TByteArray;
var
  Chain: TFilterChain;
  Size: UInt32;
  { with room for one more, so that there is always an address }
  Buffer: TByteArray;
begin
  NeedLibrary;
  BuildChain([Filter], Chain);
  CheckCode(PropertiesSize(Size, Chain.Entries[0]));
  Buffer := nil;
  SetLength(Buffer, Size + 1);
  CheckCode(PropertiesEncode(Chain.Entries[0], @Buffer[0]));
  Result := Copy(Buffer, 0, Size);
end;

{ the memory of lzma_properties_decode comes from here }
function AllocMemory(Opaque: Pointer; Count, Size: SizeUInt): Pointer; cdecl;
begin
  Assert(Opaque = nil);
  Result := GetMem(Count * Size);
end;

procedure FreeMemory(Opaque, P: Pointer); cdecl;
begin
  Assert(Opaque = nil);
  FreeMem(P);
end;

function LzmaDecodeFilterProperties(Id: UInt64; const Props: TByteArray):
  TLzmaFilter;
type
  POptions = ^TOptions;
var
  Entry: TFilterEntry;
  Allocator: TAllocator;
  Data: PByte;
begin
  NeedLibrary;
  Entry.Id := Id;
  Entry.Options := nil;
  Allocator.Alloc := @AllocMemory;
  Allocator.Free := @FreeMemory;
  Allocator.Opaque := nil;
  Data := nil;
  if Props <> nil then
    Data := @Props[0];
  CheckCode(PropertiesDecode(Entry, Allocator, Data, Length(Props)));
  try
    Result := LzmaFilter(Id);
    { build_filter_spec }
    case Id of
      { For LZMA1 filters, only the lc, lp, pb, and dict_size fields are
        there. For LZMA2 filters, only dict_size. }
      FILTER_LZMA1:
        with POptions(Entry.Options)^ do
        begin
          Result.Lc := Lzma.Lc;
          Result.Lp := Lzma.Lp;
          Result.Pb := Lzma.Pb;
          Result.DictSize := Lzma.DictSize;
        end;
      FILTER_LZMA2:
        Result.DictSize := POptions(Entry.Options)^.Lzma.DictSize;
      FILTER_DELTA:
        Result.Dist := POptions(Entry.Options)^.Delta.Dist;
      FILTER_X86, FILTER_POWERPC, FILTER_IA64, FILTER_ARM,
      FILTER_ARMTHUMB, FILTER_SPARC:
        { no bytes stand for the offset 0 }
        if Entry.Options <> nil then
          Result.StartOffset := POptions(Entry.Options)^.Bcj.StartOffset;
    else
      raise EPyValueError.CreateFmt('Invalid filter ID: %u', [Id]);
    end;
  finally
    FreeMem(Entry.Options);
  end;
end;

{ ---- LZMACompressor ---- }

constructor TLzmaCompressor.Create(Format, Check: Integer; Preset: Int64;
  Filters: TLzmaFilterArray);
var
  Chain: TFilterChain;
  Options: TOptionsLzma;
  Plain: UInt32;
begin
  inherited Create;
  if (Format <> FORMAT_XZ) and (Check <> -1) and (Check <> CHECK_NONE) then
    raise EPyValueError.Create(
      'Integrity checks are only supported by FORMAT_XZ');
  if (Preset >= 0) and (Filters <> nil) then
    raise EPyValueError.Create(
      'Cannot specify both preset and filter chain');
  if Preset > High(UInt32) then
    raise EPyOverflowError.Create('Value too large for uint32_t type');
  NeedLibrary;
  Plain := PRESET_DEFAULT;
  if Preset >= 0 then
    Plain := UInt32(Preset);
  case Format of
    FORMAT_XZ:
      begin
        if Check = -1 then
          Check := CHECK_CRC64;
        if Filters = nil then
          CheckCode(EasyEncoder(FStream, Plain, Check))
        else
        begin
          BuildChain(Filters, Chain);
          CheckCode(StreamEncoder(FStream, @Chain.Entries[0], Check));
        end;
      end;
    FORMAT_ALONE:
      if Filters = nil then
      begin
        Options := Default(TOptionsLzma);
        SetPreset(Options, Plain);
        CheckCode(AloneEncoder(FStream, Options));
      end
      else
      begin
        BuildChain(Filters, Chain);
        if (Length(Filters) <> 1) or (Filters[0].Id <> FILTER_LZMA1) then
          raise EPyValueError.Create('Invalid filter chain for ' +
            'FORMAT_ALONE - must be a single LZMA1 filter');
        CheckCode(AloneEncoder(FStream, Chain.Options[0].Lzma));
      end;
    FORMAT_RAW:
      begin
        if Filters = nil then
          raise EPyValueError.Create('Must specify filters for FORMAT_RAW');
        BuildChain(Filters, Chain);
        CheckCode(RawEncoder(FStream, @Chain.Entries[0]));
      end;
  else
    raise EPyValueError.CreateFmt('Invalid container format: %d', [Format]);
  end;
end;

destructor TLzmaCompressor.Destroy;
begin
  { a stream that was not begun has nothing to free }
  if FStream.Internal <> nil then
    LzmaEnd(FStream);
  inherited Destroy;
end;

{ feed the data and collect what comes out }
function TLzmaCompressor.Run(const Data: TByteArray; Action: Integer):
  TByteArray;
var
  Used: SizeInt;
  Code: Integer;
begin
  Result := nil;
  Used := 0;
  FStream.NextIn := nil;
  if Data <> nil then
    FStream.NextIn := @Data[0];
  FStream.AvailIn := Length(Data);
  repeat
    { the output is full: more than double it }
    if Used = Length(Result) then
      SetLength(Result, 2 * Length(Result) + 32768);
    FStream.NextOut := @Result[Used];
    FStream.AvailOut := Length(Result) - Used;
    Code := LzmaCode(FStream, Action);
    { That wasn't a real error }
    if (Code = LZMA_BUF_ERROR) and (Data = nil) and
      (FStream.AvailOut > 0) then
      Code := LZMA_OK;
    CheckCode(Code);
    Used := Length(Result) - SizeInt(FStream.AvailOut);
  until ((Action = LZMA_RUN) and (FStream.AvailIn = 0)) or
    ((Action = LZMA_FINISH) and (Code = LZMA_STREAM_END));
  SetLength(Result, Used);
end;

function TLzmaCompressor.Compress(const Data: TByteArray): TByteArray;
begin
  if FFlushed then
    raise EPyValueError.Create('Compressor has been flushed');
  Result := Run(Data, LZMA_RUN);
end;

function TLzmaCompressor.Flush: TByteArray;
begin
  if FFlushed then
    raise EPyValueError.Create('Repeated call to flush()');
  FFlushed := True;
  Result := Run(nil, LZMA_FINISH);
end;

{ ---- LZMADecompressor ---- }

constructor TLzmaDecompressor.Create(Format: Integer; MemLimit: UInt64;
  Filters: TLzmaFilterArray);
var
  Chain: TFilterChain;
begin
  inherited Create;
  if MemLimit = 0 then
    MemLimit := High(UInt64)
  else if Format = FORMAT_RAW then
    raise EPyValueError.Create(
      'Cannot specify memory limit with FORMAT_RAW');
  if (Format = FORMAT_RAW) and (Filters = nil) then
    raise EPyValueError.Create('Must specify filters for FORMAT_RAW');
  if (Format <> FORMAT_RAW) and (Filters <> nil) then
    raise EPyValueError.Create(
      'Cannot specify filters except with FORMAT_RAW');
  NeedLibrary;
  FCheck := CHECK_UNKNOWN;
  FNeedsInput := True;
  case Format of
    FORMAT_AUTO:
      CheckCode(AutoDecoder(FStream, MemLimit, DECODER_FLAGS));
    FORMAT_XZ:
      CheckCode(StreamDecoder(FStream, MemLimit, DECODER_FLAGS));
    FORMAT_ALONE:
      begin
        FCheck := CHECK_NONE;
        CheckCode(AloneDecoder(FStream, MemLimit));
      end;
    FORMAT_RAW:
      begin
        FCheck := CHECK_NONE;
        BuildChain(Filters, Chain);
        CheckCode(RawDecoder(FStream, @Chain.Entries[0]));
      end;
  else
    raise EPyValueError.CreateFmt('Invalid container format: %d', [Format]);
  end;
end;

destructor TLzmaDecompressor.Destroy;
begin
  if FStream.Internal <> nil then
    LzmaEnd(FStream);
  inherited Destroy;
end;

function TLzmaDecompressor.Decompress(const Data: TByteArray;
  MaxLength: Int64): TByteArray;
var
  Used, Size, Old: SizeInt;
  Code: Integer;
  { room for no output still needs an address }
  Nothing: Byte;
begin
  if FEof then
    raise EPyEOFError.Create('Already at end of stream');
  Result := nil;
  { Prepend unconsumed input if necessary }
  if Data <> nil then
  begin
    Old := Length(FPending);
    SetLength(FPending, Old + Length(Data));
    Move(Data[0], FPending[Old], Length(Data));
  end;
  FStream.NextIn := nil;
  if FPending <> nil then
    FStream.NextIn := @FPending[0];
  FStream.AvailIn := Length(FPending);
  Used := 0;
  Size := 32768;
  repeat
    if (MaxLength >= 0) and (Size > MaxLength) then
      Size := MaxLength;
    SetLength(Result, Size);
    FStream.NextOut := @Nothing;
    if Size > Used then
      FStream.NextOut := @Result[Used];
    FStream.AvailOut := Size - Used;
    Code := LzmaCode(FStream, LZMA_RUN);
    { That wasn't a real error }
    if (Code = LZMA_BUF_ERROR) and (FStream.AvailIn = 0) and
      (FStream.AvailOut > 0) then
      Code := LZMA_OK;
    try
      CheckCode(Code);
    except
      { the input of a failed step is not used again }
      FPending := nil;
      raise;
    end;
    if (Code = LZMA_GET_CHECK) or (Code = LZMA_NO_CHECK) then
      FCheck := GetCheck(FStream);
    Used := Size - SizeInt(FStream.AvailOut);
    if Code = LZMA_STREAM_END then
    begin
      FEof := True;
      Break;
    end;
    { The room is looked at before the input: the library may still have a
      few bytes that did not fit }
    if FStream.AvailOut = 0 then
    begin
      if Used = MaxLength then
        Break;
      Size := 2 * Size;
    end
    else if FStream.AvailIn = 0 then
      Break;
  until False;
  SetLength(Result, Used);
  { keep what was not used }
  FPending := Copy(FPending, Length(FPending) - SizeInt(FStream.AvailIn),
    FStream.AvailIn);
  if FEof then
  begin
    { data behind the end does not belong to this stream }
    FUnused := FPending;
    FPending := nil;
  end;
  { Without input, but with no room left, there may still be output }
  FNeedsInput := not FEof and (FStream.AvailIn = 0) and
    (FStream.AvailOut > 0);
end;

function TLzmaDecompressor.Eof: Boolean;
begin
  Result := FEof;
end;

function TLzmaDecompressor.NeedsInput: Boolean;
begin
  Result := FNeedsInput;
end;

function TLzmaDecompressor.UnusedData: TByteArray;
begin
  Result := FUnused;
end;

{ ---- LZMAFile ---- }

{ one of FileName, FileObj and AStream is what to open }
procedure TLzmaFile.Open(const FileName, AMode: string;
  FileObj: TBinaryIOBase; AStream: TStream; Format, Check: Integer;
  Preset: Int64; const Filters: TLzmaFilterArray);
var
  Packer: TLzmaCompressor;
begin
  Packer := nil;
  case AMode of
    'r', 'rb':
      begin
        if Check <> -1 then
          raise EPyValueError.Create('Cannot specify an integrity check ' +
            'when opening a file for reading');
        if Preset <> -1 then
          raise EPyValueError.Create('Cannot specify a preset compression ' +
            'level when opening a file for reading');
        if Format = -1 then
          Format := FORMAT_AUTO;
      end;
    'w', 'wb', 'a', 'ab', 'x', 'xb':
      begin
        if Format = -1 then
          Format := FORMAT_XZ;
        Packer := TLzmaCompressor.Create(Format, Check, Preset, Filters);
      end;
  else
    raise EPyValueError.Create('Invalid mode: ' +
      StringX.PythonReprStr(AMode));
  end;
  FFormat := Format;
  FFilters := Filters;
  if AStream <> nil then
    StartStream(AStream, Packer)
  else
    Start(FileName, AMode[1] + 'b', FileObj, Packer);
end;

constructor TLzmaFile.Create(const FileName: string; const AMode: string;
  Format, Check: Integer; Preset: Int64; Filters: TLzmaFilterArray);
begin
  inherited Create;
  Open(FileName, AMode, nil, nil, Format, Check, Preset, Filters);
end;

constructor TLzmaFile.Create(FileObj: TBinaryIOBase; const AMode: string;
  Format, Check: Integer; Preset: Int64; Filters: TLzmaFilterArray);
begin
  inherited Create;
  Open('', AMode, FileObj, nil, Format, Check, Preset, Filters);
end;

constructor TLzmaFile.CreateRead(Stream: TStream; Format: Integer;
  MemLimit: UInt64; Filters: TLzmaFilterArray);
begin
  inherited Create;
  FMemLimit := MemLimit;
  Open('', 'r', nil, Stream, Format, -1, -1, Filters);
end;

constructor TLzmaFile.CreateReadFromFile(const FileName: string;
  Format: Integer; MemLimit: UInt64; Filters: TLzmaFilterArray);
begin
  inherited Create;
  FMemLimit := MemLimit;
  Open(FileName, 'r', nil, nil, Format, -1, -1, Filters);
end;

constructor TLzmaFile.CreateWrite(Stream: TStream; Format, Check: Integer;
  Preset: Int64; Filters: TLzmaFilterArray);
begin
  inherited Create;
  Open('', 'w', nil, Stream, Format, Check, Preset, Filters);
end;

constructor TLzmaFile.CreateWriteToFile(const FileName: string;
  AppendMode: Boolean; Format, Check: Integer; Preset: Int64;
  Filters: TLzmaFilterArray);
const
  MODES: array[Boolean] of string = ('w', 'a');
begin
  inherited Create;
  Open(FileName, MODES[AppendMode], nil, nil, Format, Check, Preset,
    Filters);
end;

function TLzmaFile.NewDecompressor: TStreamDecompressor;
begin
  Result := TLzmaDecompressor.Create(FFormat, FMemLimit, FFilters);
end;

function TLzmaFile.TrailingError: ExceptClass;
begin
  Result := ELzmaError;
end;

function TLzmaFile.PyClass: string;
begin
  Result := 'lzma.LZMAFile';
end;

{ ---- functions ---- }

function LzmaOpen(const FileName: string; const Mode: string;
  Format, Check: Integer; Preset: Int64; Filters: TLzmaFilterArray;
  const Encoding, Errors, Newline: string): TIOBase;
begin
  CompressIO.CheckOpenArguments(Mode, Encoding, Errors, Newline);
  Result := CompressIO.WrapText(TLzmaFile.Create(FileName,
    CompressIO.BinaryMode(Mode), Format, Check, Preset, Filters), Mode,
    Encoding, Errors, Newline);
end;

function LzmaOpen(FileObj: TBinaryIOBase; const Mode: string;
  Format, Check: Integer; Preset: Int64; Filters: TLzmaFilterArray;
  const Encoding, Errors, Newline: string): TIOBase;
begin
  CompressIO.CheckOpenArguments(Mode, Encoding, Errors, Newline);
  Result := CompressIO.WrapText(TLzmaFile.Create(FileObj,
    CompressIO.BinaryMode(Mode), Format, Check, Preset, Filters), Mode,
    Encoding, Errors, Newline);
end;

function LzmaCompress(const Data: TByteArray; Format, Check: Integer;
  Preset: Int64; Filters: TLzmaFilterArray): TByteArray;
var
  C: TLzmaCompressor;
begin
  C := TLzmaCompressor.Create(Format, Check, Preset, Filters);
  try
    { one after the other, as the order of arguments is not fixed }
    Result := C.Compress(Data);
    Result := Concat(Result, C.Flush);
  finally
    C.Free;
  end;
end;

function LzmaDecompress(const Data: TByteArray; Format: Integer;
  MemLimit: UInt64; Filters: TLzmaFilterArray): TByteArray;
var
  D: TLzmaDecompressor;
  Rest, Part: TByteArray;
  First: Boolean;
begin
  Result := nil;
  Rest := Data;
  First := True;
  repeat
    D := TLzmaDecompressor.Create(Format, MemLimit, Filters);
    try
      try
        Part := D.Decompress(Rest);
      except
        on ELzmaError do
        begin
          { Error on the first iteration; bail out. }
          if First then
            raise;
          { Leftover data is not a valid LZMA/XZ stream; ignore it. }
          Break;
        end;
      end;
      First := False;
      Result := Concat(Result, Part);
      if not D.Eof then
        raise ELzmaError.Create('Compressed data ended before the ' +
          'end-of-stream marker was reached');
      Rest := D.UnusedData;
    finally
      D.Free;
    end;
  until Rest = nil;
end;

initialization
  InitCriticalSection(LibLock);

finalization
  if LibHandle <> NilHandle then
    UnloadLibrary(LibHandle);
  DoneCriticalSection(LibLock);

end.
