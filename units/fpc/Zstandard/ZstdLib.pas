unit ZstdLib;

{ ZstdLib - the functions of libzstd that the unit Zstandard needs for
  compressing. The library is loaded when it is first used.

  Part of the port of python-zstandard. The names are those of zstd.h and
  zdict.h without the prefix ZSTD_ or ZDICT_. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  ZstdDecoder;

const
  { ZSTD_cParameter }
  ZSTD_C_FORMAT = 10;
  ZSTD_C_COMPRESSIONLEVEL = 100;
  ZSTD_C_WINDOWLOG = 101;
  ZSTD_C_HASHLOG = 102;
  ZSTD_C_CHAINLOG = 103;
  ZSTD_C_SEARCHLOG = 104;
  ZSTD_C_MINMATCH = 105;
  ZSTD_C_TARGETLENGTH = 106;
  ZSTD_C_STRATEGY = 107;
  ZSTD_C_ENABLELONGDISTANCEMATCHING = 160;
  ZSTD_C_LDMHASHLOG = 161;
  ZSTD_C_LDMMINMATCH = 162;
  ZSTD_C_LDMBUCKETSIZELOG = 163;
  ZSTD_C_LDMHASHRATELOG = 164;
  ZSTD_C_CONTENTSIZEFLAG = 200;
  ZSTD_C_CHECKSUMFLAG = 201;
  ZSTD_C_DICTIDFLAG = 202;
  ZSTD_C_NBWORKERS = 400;
  ZSTD_C_JOBSIZE = 401;
  ZSTD_C_OVERLAPLOG = 402;
  ZSTD_C_FORCEMAXWINDOW = 1000;

  { ZSTD_EndDirective }
  ZSTD_E_CONTINUE = 0;
  ZSTD_E_FLUSH = 1;
  ZSTD_E_END = 2;

  ZSTD_RESET_SESSION_ONLY = 1;
  ZSTD_DLM_BYREF = 1;

type
  {$PUSH}{$PACKRECORDS C}
  { ZSTD_compressionParameters }
  TCParams = record
    WindowLog, ChainLog, HashLog, SearchLog, MinMatch, TargetLength:
      LongWord;
    Strategy: LongInt;
  end;
  { ZSTD_customMem }
  TCustomMem = record
    CustomAlloc, CustomFree, Opaque: Pointer;
  end;
  { ZSTD_frameProgression }
  TFrameProgression = record
    Ingested, Consumed, Produced, Flushed: UInt64;
    CurrentJobId, NbActiveWorkers: LongWord;
  end;
  { ZDICT_fastCover_params_t }
  TFastCoverParams = record
    K, D, F, Steps, NbThreads: LongWord;
    SplitPoint: Double;
    Accel, ShrinkDict, ShrinkDictMaxRegression: LongWord;
    CompressionLevel: LongInt;
    NotificationLevel, DictId: LongWord;
  end;
  {$POP}

var
  VersionString: function: PChar; cdecl;
  IsError: function(Code: SizeUInt): LongWord; cdecl;
  GetErrorName: function(Code: SizeUInt): PChar; cdecl;
  MaxCLevel: function: LongInt; cdecl;
  CompressBound: function(Size: SizeUInt): SizeUInt; cdecl;

  CreateCCtx: function: Pointer; cdecl;
  FreeCCtx: function(CCtx: Pointer): SizeUInt; cdecl;
  SizeOfCCtx: function(CCtx: Pointer): SizeUInt; cdecl;
  CCtxReset: function(CCtx: Pointer; Reset: LongInt): SizeUInt; cdecl;
  SetPledgedSrcSize: function(CCtx: Pointer; Size: UInt64): SizeUInt; cdecl;
  SetParametersUsingCCtxParams: function(CCtx, Params: Pointer): SizeUInt;
    cdecl;
  RefCDict: function(CCtx, CDict: Pointer): SizeUInt; cdecl;
  LoadDictionaryAdvanced: function(CCtx, Dict: Pointer; Size: SizeUInt;
    LoadMethod, ContentType: LongInt): SizeUInt; cdecl;
  CompressStream2: function(CCtx: Pointer; var Output, Input: TZstdBuffer;
    EndOp: LongInt): SizeUInt; cdecl;
  GetFrameProgression: function(CCtx: Pointer): TFrameProgression; cdecl;

  CreateCCtxParams: function: Pointer; cdecl;
  FreeCCtxParams: function(Params: Pointer): SizeUInt; cdecl;
  CCtxParamsSet: function(Params: Pointer; Param, Value: LongInt): SizeUInt;
    cdecl;
  CCtxParamsGet: function(Params: Pointer; Param: LongInt;
    out Value: LongInt): SizeUInt; cdecl;
  EstimateCCtxSize: function(Params: Pointer): SizeUInt; cdecl;
  GetCParams: function(Level: LongInt; SrcSize: UInt64; DictSize: SizeUInt):
    TCParams; cdecl;

  CreateCDictAdvanced: function(Dict: Pointer; Size: SizeUInt; LoadMethod,
    ContentType: LongInt; Params: TCParams; Mem: TCustomMem): Pointer;
    cdecl;
  FreeCDict: function(CDict: Pointer): SizeUInt; cdecl;

  OptimizeTrainFastCover: function(Dict: Pointer; Capacity: SizeUInt;
    Samples: Pointer; SampleSizes: PSizeUInt; NbSamples: LongWord;
    var Params: TFastCoverParams): SizeUInt; cdecl;
  DictIsError: function(Code: SizeUInt): LongWord; cdecl;
  DictErrorName: function(Code: SizeUInt): PChar; cdecl;

{ Loads the library if that was not done. False if there is none, or not
  one with all these functions. }
function Load: Boolean;

implementation

uses
  DynLibs;

const
  { the names on Linux, macOS and Windows }
  LIBRARY_NAMES: array[0..5] of string = ('libzstd.so.1', 'libzstd.so',
    'libzstd.1.dylib', 'libzstd.dylib', 'libzstd.dll', 'zstd.dll');

var
  LibLock: TRTLCriticalSection;
  LibHandle: TLibHandle = NilHandle;
  LibTried: Boolean = False;
  LibComplete: Boolean = False;

function Load: Boolean;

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
        Find('ZSTD_versionString', VersionString);
        Find('ZSTD_isError', IsError);
        Find('ZSTD_getErrorName', GetErrorName);
        Find('ZSTD_maxCLevel', MaxCLevel);
        Find('ZSTD_compressBound', CompressBound);
        Find('ZSTD_createCCtx', CreateCCtx);
        Find('ZSTD_freeCCtx', FreeCCtx);
        Find('ZSTD_sizeof_CCtx', SizeOfCCtx);
        Find('ZSTD_CCtx_reset', CCtxReset);
        Find('ZSTD_CCtx_setPledgedSrcSize', SetPledgedSrcSize);
        Find('ZSTD_CCtx_setParametersUsingCCtxParams',
          SetParametersUsingCCtxParams);
        Find('ZSTD_CCtx_refCDict', RefCDict);
        Find('ZSTD_CCtx_loadDictionary_advanced', LoadDictionaryAdvanced);
        Find('ZSTD_compressStream2', CompressStream2);
        Find('ZSTD_getFrameProgression', GetFrameProgression);
        Find('ZSTD_createCCtxParams', CreateCCtxParams);
        Find('ZSTD_freeCCtxParams', FreeCCtxParams);
        Find('ZSTD_CCtxParams_setParameter', CCtxParamsSet);
        Find('ZSTD_CCtxParams_getParameter', CCtxParamsGet);
        Find('ZSTD_estimateCCtxSize_usingCCtxParams', EstimateCCtxSize);
        Find('ZSTD_getCParams', GetCParams);
        Find('ZSTD_createCDict_advanced', CreateCDictAdvanced);
        Find('ZSTD_freeCDict', FreeCDict);
        Find('ZDICT_optimizeTrainFromBuffer_fastCover',
          OptimizeTrainFastCover);
        Find('ZDICT_isError', DictIsError);
        Find('ZDICT_getErrorName', DictErrorName);
      end;
    end;
    Result := LibComplete;
  finally
    LeaveCriticalSection(LibLock);
  end;
end;

initialization
  InitCriticalSection(LibLock);

finalization
  if LibHandle <> NilHandle then
    UnloadLibrary(LibHandle);
  DoneCriticalSection(LibLock);
end.
