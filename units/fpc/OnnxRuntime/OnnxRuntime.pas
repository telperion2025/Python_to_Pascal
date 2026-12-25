unit OnnxRuntime;

{ OnnxRuntime - Pascal binding for the ONNX Runtime C API
  (native library version 1.20.0, loaded dynamically).

  The native library is NOT vendored in git: download the
  pinned official 1.20.0 release tarball for your platform
  (onnxruntime-linux-x64 / onnxruntime-linux-aarch64 / onnxruntime-osx-x86_64 /
  onnxruntime-osx-arm64), verify its SHA-256 (see
  NOTICE.md), and place libonnxruntime.so.1.20.0 /
  libonnxruntime.1.20.0.dylib / onnxruntime.dll under lib/<platform>/ (or
  point ORT_LIB_PATH at it). CI does exactly this.
  MIT-licensed (see LICENSE.txt). Loaded dynamically
  through the OrtGetApiBase entry point (ORT_API_VERSION
  20). ortapi.inc holds the OrtApi function-pointer table
  layout for 1.20.0 generated from onnxruntime_c_api.h.

  API subset: environment/session-options/session
  lifecycle (from file or memory), CPU tensor creation
  (float/double/int64 and raw bytes), session run,
  tensor type/shape introspection, input/output name
  enumeration, and typed data extraction. Errors raise
  EOnnxError carrying the OrtStatus message text.

  Documented adaptations:
  - Library lookup order in LoadOnnxRuntime: explicit
    path, ORT_LIB_PATH env var (file or directory),
    <exe-dir>/lib/<platform>/, ./lib/<platform>/, then the
    system loader search. Without a downloaded library
    the binding raises EOnnxError at load time.
  - The OrtEnv is a process singleton with wrapper-side
    refcounting (CreateEnv returns the same instance).
  - Input tensors own a copy of their backing bytes for
    their whole lifetime (CreateTensorWithDataAsOrtValue
    does not copy). Outputs are copied out on extraction.
  - Only CPU execution is exposed. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EOnnxError = class(Exception);

  TOnnxFloatArray = array of Single;
  TOnnxInt64Array = array of Int64;
  TOnnxInt32Array = array of Integer;
  TOnnxDoubleArray = array of Double;

  TOnnxTensorInfo = record
    ElementType: Integer;
    Shape: TInt64Array;
  end;

  TOnnxValue = class
  private
    FVal: Pointer;
    FBacking: TByteArray;
  public
    constructor CreateOwned(AVal: Pointer);
    destructor Destroy; override;
    function RawValue: Pointer;
    function IsTensor: Boolean;
    function Info: TOnnxTensorInfo;
    function RawData: TByteArray;
    function FloatData: TOnnxFloatArray;
    function DoubleData: TOnnxDoubleArray;
    function Int64Data: TOnnxInt64Array;
    function Int32Data: TOnnxInt32Array;
  end;

  TOnnxValueArray = array of TOnnxValue;

  TOnnxEnv = class
  public
    constructor Create;
    destructor Destroy; override;
    function RawEnv: Pointer;
  end;

  TOnnxSessionOptions = class
  private
    FHandle: Pointer;
  public
    constructor Create;
    destructor Destroy; override;
    function Raw: Pointer;
  end;

  TOnnxSession = class
  private
    FHandle: Pointer;
  public
    constructor CreateOwned(AHandle: Pointer);
    class function CreateFromFile(Env: TOnnxEnv;
      const Path: string;
      Opts: TOnnxSessionOptions = nil): TOnnxSession;
    class function CreateFromBytes(Env: TOnnxEnv;
      const Data: TByteArray;
      Opts: TOnnxSessionOptions = nil): TOnnxSession;
    destructor Destroy; override;
    function Raw: Pointer;
    function InputCount: Integer;
    function OutputCount: Integer;
    function InputName(Index: Integer): string;
    function OutputName(Index: Integer): string;
    function Run(const InputNames: array of string;
      const Inputs: array of TOnnxValue;
      const OutputNames: array of string): TOnnxValueArray;
  end;

const
  OrtFloat = 1;
  OrtInt32 = 6;
  OrtInt64 = 7;
  OrtDouble = 11;
  OrtBool = 9;

function LoadOnnxRuntime(const LibPath: string = ''): Boolean;
function OnnxRuntimeLoaded: Boolean;
function OnnxRuntimeVersion: string;
function CreateFloatTensor(const Data: array of Single;
  const Shape: array of Int64): TOnnxValue;
function CreateDoubleTensor(const Data: array of Double;
  const Shape: array of Int64): TOnnxValue;
function CreateInt64Tensor(const Data: array of Int64;
  const Shape: array of Int64): TOnnxValue;
function CreateInt32Tensor(const Data: array of Integer;
  const Shape: array of Int64): TOnnxValue;
function CreateTensorFromBytes(ElementType: Integer;
  const Data: TByteArray;
  const Shape: array of Int64): TOnnxValue;

implementation

uses
  DynLibs;

{$I ortapi.inc}

type
  PPointer = ^Pointer;
  PPChar = ^PChar;
  PInt64 = ^Int64;
  PInteger = ^Integer;
  PNativeUInt = ^NativeUInt;
  { nil means success, anything else is an error object that has to be
    released }
  TOrtStatus = Pointer;
  TFnStatusVoid = function(P: Pointer): TOrtStatus; cdecl;
  TFnCreateEnv = function(Severity: Integer;
    LogId: PChar; OutPtr: PPointer): TOrtStatus; cdecl;
  TFnCreateSessionOptions = function(
    OutOpts: PPointer): TOrtStatus; cdecl;
  { model_path is ORTCHAR_T*: wchar_t (UTF-16) on Windows, char elsewhere }
  TFnCreateSession = function(Env: Pointer;
    ModelPath: {$IFDEF WINDOWS}PWideChar{$ELSE}PChar{$ENDIF}; Opts: Pointer;
    OutSession: PPointer): TOrtStatus; cdecl;
  TFnCreateSessionFromArray = function(Env: Pointer;
    Data: Pointer; Len: NativeUInt; Opts: Pointer;
    OutSession: PPointer): TOrtStatus; cdecl;
  TFnRun = function(Session: Pointer; RunOpts: Pointer;
    InputNames: PPChar; Inputs: PPointer;
    InputCount: NativeUInt;
    OutputNames: PPChar; OutputCount: NativeUInt;
    Outputs: PPointer): TOrtStatus; cdecl;
  TFnCreateCpuMemoryInfo = function(AllocType: Integer;
    MemType: Integer; OutInfo: PPointer): TOrtStatus; cdecl;
  TFnCreateTensor = function(Info: Pointer; Data: Pointer;
    DataLen: NativeUInt; Shape: PInt64;
    ShapeLen: NativeUInt; ElemType: Integer;
    OutVal: PPointer): TOrtStatus; cdecl;
  TFnGetTensorData = function(Val: Pointer;
    OutData: PPointer): TOrtStatus; cdecl;
  TFnGetErrorMessage = function(
    Status: TOrtStatus): PChar; cdecl;
  TFnSessionCount = function(Session: Pointer;
    OutCount: PNativeUInt): TOrtStatus; cdecl;
  TFnSessionGetName = function(Session: Pointer;
    Index: NativeUInt; Allocator: Pointer;
    OutName: PPChar): TOrtStatus; cdecl;
  TFnGetAllocator = function(
    OutAlloc: PPointer): TOrtStatus; cdecl;
  TFnGetTypeInfo = function(Val: Pointer;
    OutInfo: PPointer): TOrtStatus; cdecl;
  TFnCastTypeInfo = function(TypeInfo: Pointer;
    OutInfo: PPointer): TOrtStatus; cdecl;
  TFnGetElemType = function(Info: Pointer;
    OutType: PInteger): TOrtStatus; cdecl;
  TFnGetDimCount = function(Info: Pointer;
    OutCount: PNativeUInt): TOrtStatus; cdecl;
  TFnGetDims = function(Info: Pointer; Dims: PInt64;
    Count: NativeUInt): TOrtStatus; cdecl;
  TFnIsTensor = function(Val: Pointer;
    OutIs: PInteger): TOrtStatus; cdecl;
  { all release functions have this form }
  TFnRelease = procedure(P: Pointer); cdecl;
  { the only function that the library exports by name; the rest hangs on the
    table it returns }
  TFnGetApiBase = function: Pointer; cdecl;
  TFnGetApi = function(Version: UInt32): Pointer; cdecl;
  TFnGetVersionString = function: PChar; cdecl;
  TAllocatorFree = procedure(Alloc: Pointer;
    P: Pointer); cdecl;

  { the beginning of OrtAllocator in the C header; only FreeFn is used }
  TOrtAllocatorRec = record
    Version: UInt32;
    Alloc: Pointer;
    FreeFn: Pointer;
    Info: Pointer;
    Reserve: Pointer;
  end;

var
  { one library, one environment and one memory description for the whole
    program }
  GLib: TLibHandle = 0;
  GApi: ^TOrtApi = nil;
  GBase: ^TOrtApiBase = nil;
  GEnvHandle: Pointer = nil;
  { how many TOnnxEnv objects use the environment }
  GEnvRefs: Integer = 0;
  GMemInfo: Pointer = nil;

{ the name of the directory below lib, such as linux-x86_64 }
function PlatformSubdir: string;
begin
  Result := '';
{$ifdef darwin}
  Result := 'darwin';
{$endif}
{$ifdef linux}
  Result := 'linux';
{$endif}
{$ifdef windows}
  Result := 'windows';
{$endif}
{$ifdef cpux86_64}
  Result := Result + '-x86_64';
{$endif}
{$ifdef cpuaarch64}
  Result := Result + '-aarch64';
{$endif}
end;

function LibFileName: string;
begin
{$if defined(darwin)}
  Result := 'libonnxruntime.dylib';
{$elseif defined(windows)}
  Result := 'onnxruntime.dll';
{$else}
  Result := 'libonnxruntime.so';
{$endif}
end;

function FileExistsOf(const P: string): Boolean;
begin
  Result := FileExists(P);
end;

{ where to look: the path given, ORT_LIB_PATH, beside the program, below the
  current directory, and at last wherever the system looks }
function FindLibrary(const ExplicitPath: string): string;
var
  EnvPath, ExeDir: string;

  { D may name the library itself or its directory }
  function TryDir(const D: string): string;
  begin
    Result := '';
    if D = '' then
      Exit;
    if FileExistsOf(D) then
      Exit(D);
    if FileExistsOf(D + '/' + LibFileName) then
      Exit(D + '/' + LibFileName);
  end;

begin
  Result := '';
  { a path given by the caller is taken as it is }
  if ExplicitPath <> '' then
    Exit(ExplicitPath);
  EnvPath := GetEnvironmentVariable('ORT_LIB_PATH');
  if EnvPath <> '' then
  begin
    Result := TryDir(EnvPath);
    if Result <> '' then
      Exit;
    { not found there: loading it fails, which is better than silently taking
      another library }
    Exit(EnvPath);
  end;
  ExeDir := ExtractFilePath(ParamStr(0));
  Result := TryDir(ExeDir + 'lib/' + PlatformSubdir);
  if Result <> '' then
    Exit;
  Result := TryDir(ExeDir);
  if Result <> '' then
    Exit;
  Result := TryDir('./lib/' + PlatformSubdir);
  if Result <> '' then
    Exit;
  { the bare name leaves the search to the loader of the system }
  Result := LibFileName;
end;

function LoadOnnxRuntime(const LibPath: string): Boolean;
var
  Path: string;
  GetApiBase: Pointer;
  Base: ^TOrtApiBase;
  ApiPtr: Pointer;
begin
  { loaded already; a second path is ignored }
  Result := GApi <> nil;
  if Result then
    Exit;
  Path := FindLibrary(LibPath);
  GLib := LoadLibrary(PChar(Path));
  if GLib = 0 then
    Exit(False);
  GetApiBase := GetProcAddress(GLib, PChar('OrtGetApiBase'));
  { a library with that name, but not ONNX Runtime }
  if GetApiBase = nil then
    Exit(False);
  Base := TFnGetApiBase(GetApiBase)();
  GBase := Base;
  if Base = nil then
    Exit(False);
  { the table for version 20 of the API. A newer library gives it too, an
    older one returns nil }
  ApiPtr := TFnGetApi(Base^.GetApi)(20);
  if ApiPtr = nil then
    Exit(False);
  GApi := ApiPtr;
  Result := True;
end;

function OnnxRuntimeLoaded: Boolean;
begin
  Result := GApi <> nil;
end;

function OnnxRuntimeVersion: string;
var
  FP: Pointer;
begin
  Result := '';
  { also loads the library }
  if not LoadOnnxRuntime then
    Exit;
  FP := GBase^.GetVersionString;
  if FP <> nil then
    Result := StrPas(TFnGetVersionString(FP)());
end;

{ raises with the message of the library when St is an error }
procedure CheckStatus(St: TOrtStatus);
var
  Msg: string;
begin
  if St = nil then
    Exit;
  { copied before the release, which frees the text }
  Msg := StrPas(TFnGetErrorMessage(GApi^.GetErrorMessage)(St));
  TFnRelease(GApi^.ReleaseStatus)(St);
  raise EOnnxError.Create(Msg);
end;

procedure EnsureLoaded;
begin
  if not OnnxRuntimeLoaded then
    if not LoadOnnxRuntime then
      raise EOnnxError.Create(
        'ONNX Runtime library not found (set ORT_LIB_PATH ' +
        'or place libonnxruntime next to the executable)');
end;

{ describes ordinary memory of the process; made once and kept }
function MemInfo: Pointer;
begin
  EnsureLoaded;
  if GMemInfo = nil then
  begin
    CheckStatus(TFnCreateCpuMemoryInfo(
      { 0 and 0: the device allocator and the default kind of memory }
      GApi^.CreateCpuMemoryInfo)(0, 0, @GMemInfo));
  end;
  Result := GMemInfo;
end;

{ ---- env ---- }

constructor TOnnxEnv.Create;
var
  H: Pointer;
begin
  inherited Create;
  EnsureLoaded;
  if GEnvHandle = nil then
  begin
    H := nil;
    CheckStatus(TFnCreateEnv(GApi^.CreateEnv)(
      { 2 is the level warning; only messages from there on are logged }
      2, PChar('pascal-onnx'), @H));
    GEnvHandle := H;
  end;
  Inc(GEnvRefs);
{ all TOnnxEnv objects share one environment, as the library recommends }
end;

destructor TOnnxEnv.Destroy;
begin
  Dec(GEnvRefs);
  { the last one releases it }
  if GEnvRefs <= 0 then
  begin
    if GEnvHandle <> nil then
      TFnRelease(GApi^.ReleaseEnv)(GEnvHandle);
    GEnvHandle := nil;
    GEnvRefs := 0;
  end;
  inherited Destroy;
end;

function TOnnxEnv.RawEnv: Pointer;
begin
  Result := GEnvHandle;
end;

{ ---- session options ---- }

constructor TOnnxSessionOptions.Create;
begin
  inherited Create;
  EnsureLoaded;
  FHandle := nil;
  CheckStatus(TFnCreateSessionOptions(
    GApi^.CreateSessionOptions)(@FHandle));
end;

destructor TOnnxSessionOptions.Destroy;
begin
  if FHandle <> nil then
    TFnRelease(GApi^.ReleaseSessionOptions)(FHandle);
  inherited Destroy;
end;

function TOnnxSessionOptions.Raw: Pointer;
begin
  Result := FHandle;
end;

{ ---- values ---- }

{ takes over AVal, which is released with the object }
constructor TOnnxValue.CreateOwned(AVal: Pointer);
begin
  inherited Create;
  FVal := AVal;
  FBacking := nil;
end;

destructor TOnnxValue.Destroy;
begin
  { FBacking, which the tensor may point into, is freed after this }
  if FVal <> nil then
    TFnRelease(GApi^.ReleaseValue)(FVal);
  inherited Destroy;
end;

function TOnnxValue.RawValue: Pointer;
begin
  Result := FVal;
end;

function TOnnxValue.IsTensor: Boolean;
var
  IsT: Integer;
begin
  EnsureLoaded;
  IsT := 0;
  CheckStatus(TFnIsTensor(GApi^.IsTensor)(FVal, @IsT));
  Result := IsT <> 0;
end;

function TOnnxValue.Info: TOnnxTensorInfo;
var
  TypeInfo, TensorInfo: Pointer;
  ElemType: Integer;
  DimCount: NativeUInt;
  I: Integer;
begin
  EnsureLoaded;
  { the type information is a copy that has to be released, while the tensor
    information points into it and must not be }
  TypeInfo := nil;
  CheckStatus(TFnGetTypeInfo(GApi^.GetTypeInfo)(
    FVal, @TypeInfo));
  try
    TensorInfo := nil;
    CheckStatus(TFnCastTypeInfo(
      GApi^.CastTypeInfoToTensorInfo)(TypeInfo, @TensorInfo));
    { a sequence or a map }
    if TensorInfo = nil then
      raise EOnnxError.Create('value is not a tensor');
    ElemType := 0;
    CheckStatus(TFnGetElemType(GApi^.GetTensorElementType)(
      TensorInfo, @ElemType));
    DimCount := 0;
    CheckStatus(TFnGetDimCount(GApi^.GetDimensionsCount)(
      TensorInfo, @DimCount));
    Result.ElementType := ElemType;
    { a tensor without dimensions is a scalar }
    Result.Shape := nil;
    SetLength(Result.Shape, DimCount);
    if DimCount > 0 then
    begin
      CheckStatus(TFnGetDims(GApi^.GetDimensions)(
        TensorInfo, @Result.Shape[0], DimCount));
    end;
  finally
    TFnRelease(GApi^.ReleaseTypeInfo)(TypeInfo);
  end;
end;

{ bytes for one element; 0 for the types that this unit does not read }
function ElemSizeOf(ElementType: Integer): Integer;
begin
  case ElementType of
    OrtFloat: Result := 4;
    OrtInt32: Result := 4;
    OrtInt64: Result := 8;
    OrtDouble: Result := 8;
    OrtBool: Result := 1;
  else
    Result := 0;
  end;
end;

function TOnnxValue.RawData: TByteArray;
var
  Inf: TOnnxTensorInfo;
  P: Pointer;
  Total: Int64;
  I: Integer;
begin
  Inf := Info;
  P := nil;
  { a pointer into the tensor; it stays valid as long as the tensor does }
  CheckStatus(TFnGetTensorData(GApi^.GetTensorMutableData)(
    FVal, @P));
  Total := 1;
  for I := 0 to High(Inf.Shape) do
    Total := Total * Inf.Shape[I];
  { a scalar has one element }
  if Length(Inf.Shape) = 0 then
    Total := 1;
  Total := Total * ElemSizeOf(Inf.ElementType);
  Result := nil;
  SetLength(Result, Integer(Total));
  if Total > 0 then
    { copied, so the bytes outlive the tensor }
    Move(P^, Result[0], Integer(Total));
end;

function TOnnxValue.FloatData: TOnnxFloatArray;
var
  Raw: TByteArray;
  Inf: TOnnxTensorInfo;
  I, Count: Integer;
begin
  Inf := Info;
  { no conversion: the caller has to ask for the type that is there }
  if Inf.ElementType <> OrtFloat then
    raise EOnnxError.Create(
      'tensor element type is not FLOAT');
  Raw := RawData;
  Count := Length(Raw) div 4;
  Result := nil;
  SetLength(Result, Count);
  { through Move, since the bytes need not lie on a boundary for the type }
  for I := 0 to Count - 1 do
    Move(Raw[I * 4], Result[I], 4);
end;

function TOnnxValue.DoubleData: TOnnxDoubleArray;
var
  Raw: TByteArray;
  Inf: TOnnxTensorInfo;
  I, Count: Integer;
begin
  Inf := Info;
  if Inf.ElementType <> OrtDouble then
    raise EOnnxError.Create(
      'tensor element type is not DOUBLE');
  Raw := RawData;
  Count := Length(Raw) div 8;
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Move(Raw[I * 8], Result[I], 8);
end;

function TOnnxValue.Int64Data: TOnnxInt64Array;
var
  Raw: TByteArray;
  Inf: TOnnxTensorInfo;
  I, Count: Integer;
begin
  Inf := Info;
  if Inf.ElementType <> OrtInt64 then
    raise EOnnxError.Create(
      'tensor element type is not INT64');
  Raw := RawData;
  Count := Length(Raw) div 8;
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Move(Raw[I * 8], Result[I], 8);
end;

function TOnnxValue.Int32Data: TOnnxInt32Array;
var
  Raw: TByteArray;
  Inf: TOnnxTensorInfo;
  I, Count: Integer;
begin
  Inf := Info;
  if Inf.ElementType <> OrtInt32 then
    raise EOnnxError.Create(
      'tensor element type is not INT32');
  Raw := RawData;
  Count := Length(Raw) div 4;
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Move(Raw[I * 4], Result[I], 4);
end;

{ the library does not copy the data but points into them, so the object keeps
  a copy of its own }
function CreateTensorFromBytes(ElementType: Integer;
  const Data: TByteArray;
  const Shape: array of Int64): TOnnxValue;
var
  Val: Pointer;
  ShapeCopy: array of Int64;
  ShapePtr: PInt64;
  I: Integer;
begin
  EnsureLoaded;
  Val := nil;
  SetLength(ShapeCopy, Length(Shape));
  for I := 0 to High(Shape) do
    ShapeCopy[I] := Shape[I];
  Result := TOnnxValue.CreateOwned(nil);
  Result.FBacking := System.Copy(Data);
  { an empty array has no first element to point to }
  if Length(ShapeCopy) > 0 then
    ShapePtr := @ShapeCopy[0]
  else
    ShapePtr := nil;
  CheckStatus(TFnCreateTensor(
    GApi^.CreateTensorWithDataAsOrtValue)(
    MemInfo,
    Pointer(Result.FBacking),
    { the library checks that the number of bytes fits the shape }
    NativeUInt(Length(Result.FBacking)),
    ShapePtr,
    NativeUInt(Length(ShapeCopy)),
    ElementType, @Val));
  Result.FVal := Val;
end;

function CreateFloatTensor(const Data: array of Single;
  const Shape: array of Int64): TOnnxValue;
var
  Bytes: TByteArray;
  I: Integer;
begin
  SetLength(Bytes, Length(Data) * 4);
  for I := 0 to High(Data) do
    Move(Data[I], Bytes[I * 4], 4);
  Result := CreateTensorFromBytes(OrtFloat, Bytes, Shape);
end;

function CreateDoubleTensor(const Data: array of Double;
  const Shape: array of Int64): TOnnxValue;
var
  Bytes: TByteArray;
  I: Integer;
begin
  SetLength(Bytes, Length(Data) * 8);
  for I := 0 to High(Data) do
    Move(Data[I], Bytes[I * 8], 8);
  Result := CreateTensorFromBytes(OrtDouble, Bytes, Shape);
end;

function CreateInt64Tensor(const Data: array of Int64;
  const Shape: array of Int64): TOnnxValue;
var
  Bytes: TByteArray;
  I: Integer;
begin
  SetLength(Bytes, Length(Data) * 8);
  for I := 0 to High(Data) do
    Move(Data[I], Bytes[I * 8], 8);
  Result := CreateTensorFromBytes(OrtInt64, Bytes, Shape);
end;

function CreateInt32Tensor(const Data: array of Integer;
  const Shape: array of Int64): TOnnxValue;
var
  Bytes: TByteArray;
  I: Integer;
begin
  SetLength(Bytes, Length(Data) * 4);
  for I := 0 to High(Data) do
    Move(Data[I], Bytes[I * 4], 4);
  Result := CreateTensorFromBytes(OrtInt32, Bytes, Shape);
end;

{ ---- session ---- }

{ use CreateFromFile or CreateFromBytes }
constructor TOnnxSession.CreateOwned(AHandle: Pointer);
begin
  inherited Create;
  FHandle := AHandle;
end;

class function TOnnxSession.CreateFromFile(
  Env: TOnnxEnv; const Path: string;
  Opts: TOnnxSessionOptions): TOnnxSession;
var
  H: Pointer;
  OptsRaw: Pointer;
  {$IFDEF WINDOWS}
  WPath: UnicodeString;
  {$ENDIF}
begin
  EnsureLoaded;
  { nil stands for the default options }
  if Opts <> nil then
    OptsRaw := Opts.Raw
  else
    OptsRaw := nil;
  H := nil;
  {$IFDEF WINDOWS}
  WPath := UTF8Decode(Path);
  { WPath has to live until the call is over }
  CheckStatus(TFnCreateSession(GApi^.CreateSession)(
    Env.RawEnv, PWideChar(WPath), OptsRaw, @H));
  {$ELSE}
  CheckStatus(TFnCreateSession(GApi^.CreateSession)(
    Env.RawEnv, PChar(Path), OptsRaw, @H));
  {$ENDIF}
  Result := TOnnxSession.CreateOwned(H);
end;

class function TOnnxSession.CreateFromBytes(
  Env: TOnnxEnv; const Data: TByteArray;
  Opts: TOnnxSessionOptions): TOnnxSession;
var
  H: Pointer;
  OptsRaw: Pointer;
begin
  EnsureLoaded;
  if Opts <> nil then
    OptsRaw := Opts.Raw
  else
    OptsRaw := nil;
  H := nil;
  CheckStatus(TFnCreateSessionFromArray(
    GApi^.CreateSessionFromArray)(
    { the model is read during the call; Data may be freed afterwards }
    Env.RawEnv, Pointer(Data), NativeUInt(Length(Data)),
    OptsRaw, @H));
  Result := TOnnxSession.CreateOwned(H);
end;

destructor TOnnxSession.Destroy;
begin
  if FHandle <> nil then
    TFnRelease(GApi^.ReleaseSession)(FHandle);
  inherited Destroy;
end;

function TOnnxSession.Raw: Pointer;
begin
  Result := FHandle;
end;

function TOnnxSession.InputCount: Integer;
var
  C: NativeUInt;
begin
  C := 0;
  CheckStatus(TFnSessionCount(GApi^.SessionGetInputCount)(
    FHandle, @C));
  Result := Integer(C);
end;

function TOnnxSession.OutputCount: Integer;
var
  C: NativeUInt;
begin
  C := 0;
  CheckStatus(TFnSessionCount(GApi^.SessionGetOutputCount)(
    FHandle, @C));
  Result := Integer(C);
end;

{ the library allocates the name, so it is copied and given back to the same
  allocator }
function SessionNameOf(Sess: Pointer; Index: Integer;
  IsInput: Boolean): string;
var
  Alloc: Pointer;
  NamePtr: PChar;
  AllocRec: ^TOrtAllocatorRec;
  St: TOrtStatus;
begin
  Alloc := nil;
  CheckStatus(TFnGetAllocator(
    GApi^.GetAllocatorWithDefaultOptions)(@Alloc));
  try
    NamePtr := nil;
    if IsInput then
      St := TFnSessionGetName(GApi^.SessionGetInputName)(
        Sess, NativeUInt(Index), Alloc, @NamePtr)
    else
      St := TFnSessionGetName(GApi^.SessionGetOutputName)(
        Sess, NativeUInt(Index), Alloc, @NamePtr);
    CheckStatus(St);
    Result := StrPas(NamePtr);
    AllocRec := Alloc;
    TAllocatorFree(AllocRec^.FreeFn)(Alloc, NamePtr);
  finally
    { default allocator must NOT be released (header docs) }
  end;
end;

function TOnnxSession.InputName(Index: Integer): string;
begin
  Result := SessionNameOf(FHandle, Index, True);
end;

function TOnnxSession.OutputName(Index: Integer): string;
begin
  Result := SessionNameOf(FHandle, Index, False);
end;

function TOnnxSession.Run(const InputNames: array of string;
  const Inputs: array of TOnnxValue;
  const OutputNames: array of string): TOnnxValueArray;
var
  InNamePtrs: array of PChar;
  OutNamePtrs: array of PChar;
  InVals: array of Pointer;
  OutVals: array of Pointer;
  NameCopies: TStringArray;
  I: Integer;
begin
  EnsureLoaded;
  SetLength(InNamePtrs, Length(InputNames));
  { the C strings point into NameCopies, which lives until the end of the
    routine }
  SetLength(NameCopies, Length(InputNames) + Length(OutputNames));
  for I := 0 to High(InputNames) do
  begin
    NameCopies[I] := InputNames[I];
    InNamePtrs[I] := PChar(NameCopies[I]);
  end;
  SetLength(OutNamePtrs, Length(OutputNames));
  for I := 0 to High(OutputNames) do
  begin
    NameCopies[Length(InputNames) + I] := OutputNames[I];
    OutNamePtrs[I] := PChar(NameCopies[Length(InputNames) + I]);
  end;
  SetLength(InVals, Length(Inputs));
  for I := 0 to High(Inputs) do
    InVals[I] := Inputs[I].RawValue;
  SetLength(OutVals, Length(OutputNames));
  { nil asks the library to allocate the outputs }
  for I := 0 to High(OutVals) do
    OutVals[I] := nil;
  CheckStatus(TFnRun(GApi^.Run)(
    { nil: the default options for a run }
    FHandle, nil,
    Pointer(InNamePtrs), Pointer(InVals),
    NativeUInt(Length(InVals)),
    Pointer(OutNamePtrs), NativeUInt(Length(OutNamePtrs)),
    Pointer(OutVals)));
  Result := nil;
  SetLength(Result, Length(OutVals));
  { each result belongs to the caller now, who has to free it }
  for I := 0 to High(OutVals) do
    Result[I] := TOnnxValue.CreateOwned(OutVals[I]);
end;

initialization

finalization
  { other objects should be freed by now, since nothing of the library can be
    called once it is unloaded }
  if GMemInfo <> nil then
    TFnRelease(GApi^.ReleaseMemoryInfo)(GMemInfo);
  if GLib <> 0 then
    FreeLibrary(GLib);

end.
