unit Brotli;

{ Brotli - Free Pascal port of the Python package brotli.

  Translated from brotli 1.2.1 (python/brotli.py and python/_brotli.c):

    compress, decompress               Compress, Decompress
    Compressor                         TBrotliCompressor
    Decompressor                       TBrotliDecompressor
    error                              EBrotliError
    MODE_GENERIC, _TEXT, _FONT         the same

    Data := Brotli.Decompress(Brotli.Compress(Data));

  Compressing calls libbrotlienc, the library that the Python package has in
  itself. It is loaded when it is first needed; EBrotliError tells that it is
  missing. On Linux and macOS it is the package libbrotli1 or brotli, on
  Windows brotlienc.dll. Decompressing needs no library: the unit
  BrotliDecoder does it.

  Adaptations:
    - Data are of the type TByteArray.
    - An object is for one thread at a time. In Python a second one gets an
      error. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, BrotliDecoder;

const
  { the version of the Python package; see also LibVersion }
  PACKAGE_VERSION = '1.2.1';

  { any data }
  MODE_GENERIC = 0;
  { text in UTF-8 }
  MODE_TEXT = 1;
  { fonts of WOFF 2.0 }
  MODE_FONT = 2;

type
  { brotli.error }
  EBrotliError = class(EPyError)
  public
    function PyName: string; override;
  end;

  { Compressor. Quality is 0 (fast) to 11 (small), LgWin the logarithm of the
    window from 10 to 24, LgBlock that of the input blocks from 16 to 24, or
    0 for one that fits the quality. }
  TBrotliCompressor = class
  private
    FEncoder: Pointer;
    FHealthy: Boolean;
    function CompressStream(Operation: Integer; const Data: TByteArray):
      TByteArray;
  public
    constructor Create(Mode: Integer = MODE_GENERIC; Quality: Integer = 11;
      LgWin: Integer = 22; LgBlock: Integer = 0);
    destructor Destroy; override;
    { Takes data and gives what is compressed so far, which can be nothing.
      All results in a row are the compressed data. }
    function Process(const Data: TByteArray): TByteArray;
    { Compresses all that was given so far. }
    function Flush: TByteArray;
    { Ends the data. After that nothing can be called any more. }
    function Finish: TByteArray;
  end;

  { Decompressor }
  TBrotliDecompressor = class
  private
    FDecoder: TBrotliDecoder;
    { input that was not used because of the limit }
    FUnconsumed: TByteArray;
    FHealthy: Boolean;
    procedure CheckHealthy;
  public
    constructor Create;
    destructor Destroy; override;
    { Gives what can be decompressed with these data. The output does not
      grow any more when it has reached OutputBufferLimit; it can be larger.
      The next calls, without data, give more, until CanAcceptMoreData is
      True. }
    function Process(const Data: TByteArray; OutputBufferLimit: SizeInt =
      High(SizeInt)): TByteArray;
    { whether the end of the data was reached and all output given }
    function IsFinished: Boolean;
    function CanAcceptMoreData: Boolean;
  end;

function Compress(const Data: TByteArray; Mode: Integer = MODE_GENERIC;
  Quality: Integer = 11; LgWin: Integer = 22; LgBlock: Integer = 0):
  TByteArray;
function Decompress(const Data: TByteArray): TByteArray;

{ Pascal additions: whether libbrotlienc can be loaded, and its version }
function LibAvailable: Boolean;
function LibVersion: string;

implementation

uses
  BrotliLib;

type
  { the output, which grows block by block }
  TOutput = record
    Data: TByteArray;
    Blocks: Integer;
    Avail: SizeUInt;
    Next: PByte;
  end;

{ Buffer_Grow }
procedure Grow(var Output: TOutput);
var
  Used, LogSize: SizeInt;
begin
  Used := Length(Output.Data);
  LogSize := Output.Blocks + 15;
  if LogSize > 24 then
    LogSize := 24;
  { 16 bytes are for something else in Python }
  Output.Avail := SizeInt(1) shl LogSize - 16;
  SetLength(Output.Data, Used + SizeInt(Output.Avail));
  Output.Next := @Output.Data[Used];
  Inc(Output.Blocks);
end;

function EBrotliError.PyName: string;
begin
  Result := 'error';
end;

function LibAvailable: Boolean;
begin
  Result := BrotliLib.Load;
end;

procedure NeedLibrary;
begin
  if not BrotliLib.Load then
    { DOWNPORT: raise -> error code }
    raise EBrotliError.Create('libbrotlienc shared library not found');
end;

function LibVersion: string;
var
  Number: LongWord;
begin
  NeedLibrary;
  Number := BrotliLib.Version();
  Result := Format('%d.%d.%d', [Number shr 24, (Number shr 12) and $FFF,
    Number and $FFF]);
end;

{ ---- Compressor ---- }

{ what Python says of a number that is no unsigned char }
procedure CheckByte(Value: Integer);
begin
  if Value < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyOverflowError.Create(
      'unsigned byte integer is less than minimum');
  if Value > 255 then
    raise EPyOverflowError.Create(
      'unsigned byte integer is greater than maximum');
end;

constructor TBrotliCompressor.Create(Mode, Quality, LgWin, LgBlock:
  Integer);
begin
  inherited Create;
  NeedLibrary;
  CheckByte(Mode);
  CheckByte(Quality);
  CheckByte(LgWin);
  CheckByte(LgBlock);
  { DOWNPORT: raise -> error code }
  if Mode > MODE_FONT then
    raise EBrotliError.Create('brotli: invalid mode');
  if Quality > 11 then
    raise EBrotliError.Create(
      'brotli: invalid quality; range is 0 to 11');
  if (LgWin < 10) or (LgWin > 24) then
    raise EBrotliError.Create('brotli: invalid lgwin; range is 10 to 24');
  if (LgBlock <> 0) and ((LgBlock < 16) or (LgBlock > 24)) then
    raise EBrotliError.Create(
      'brotli: invalid lgblock; range is 16 to 24, or 0');
  FEncoder := BrotliLib.CreateInstance(nil, nil, nil);
  if FEncoder = nil then
    raise EBrotliError.Create(
      'brotli: failed to create native encoder instance');
  BrotliLib.SetParameter(FEncoder, BROTLI_PARAM_MODE, Mode);
  BrotliLib.SetParameter(FEncoder, BROTLI_PARAM_QUALITY, Quality);
  BrotliLib.SetParameter(FEncoder, BROTLI_PARAM_LGWIN, LgWin);
  BrotliLib.SetParameter(FEncoder, BROTLI_PARAM_LGBLOCK, LgBlock);
  FHealthy := True;
end;

destructor TBrotliCompressor.Destroy;
begin
  if FEncoder <> nil then
    BrotliLib.DestroyInstance(FEncoder);
  inherited Destroy;
end;

function TBrotliCompressor.CompressStream(Operation: Integer;
  const Data: TByteArray): TByteArray;
var
  Output: TOutput;
  AvailIn: SizeUInt;
  NextIn: PByte;
begin
  if not FHealthy then
    { DOWNPORT: raise -> error code }
    raise EBrotliError.Create('brotli: encoder is unhealthy');
  Output := Default(TOutput);
  Grow(Output);
  AvailIn := Length(Data);
  NextIn := PByte(Data);
  while True do
  begin
    if BrotliLib.CompressStream(FEncoder, Operation, AvailIn, NextIn,
      Output.Avail, Output.Next, nil) = 0 then
    begin
      FHealthy := False;
      raise EBrotliError.Create('brotli: encoder failed');
    end;
    if (AvailIn = 0) and (BrotliLib.HasMoreOutput(FEncoder) = 0) then
      Break;
    if Output.Avail = 0 then
      Grow(Output);
  end;
  SetLength(Output.Data, Length(Output.Data) - SizeInt(Output.Avail));
  Result := Output.Data;
end;

function TBrotliCompressor.Process(const Data: TByteArray): TByteArray;
begin
  Result := CompressStream(BROTLI_OPERATION_PROCESS, Data);
end;

function TBrotliCompressor.Flush: TByteArray;
begin
  Result := CompressStream(BROTLI_OPERATION_FLUSH, nil);
end;

function TBrotliCompressor.Finish: TByteArray;
begin
  Result := CompressStream(BROTLI_OPERATION_FINISH, nil);
end;

{ ---- Decompressor ---- }

constructor TBrotliDecompressor.Create;
begin
  inherited Create;
  FDecoder := TBrotliDecoder.Create;
  FHealthy := True;
end;

destructor TBrotliDecompressor.Destroy;
begin
  FDecoder.Free;
  inherited Destroy;
end;

procedure TBrotliDecompressor.CheckHealthy;
begin
  if not FHealthy then
    { DOWNPORT: raise -> error code }
    raise EBrotliError.Create('brotli: decoder is unhealthy');
end;

function TBrotliDecompressor.Process(const Data: TByteArray;
  OutputBufferLimit: SizeInt): TByteArray;
var
  Output: TOutput;
  Input: TByteArray;
  AvailIn: SizeUInt;
  NextIn: PByte;
  Status: TBrotliResult;
begin
  CheckHealthy;
  { until all has gone well }
  FHealthy := False;
  Input := Data;
  if FUnconsumed <> nil then
  begin
    Input := FUnconsumed;
    FUnconsumed := nil;
    if Data <> nil then
      { DOWNPORT: raise -> error code }
      raise EBrotliError.Create('brotli: decoder process called with data ' +
        'when ''can_accept_more_data()'' is False');
  end;
  AvailIn := Length(Input);
  NextIn := PByte(Input);
  Output := Default(TOutput);
  repeat
    Grow(Output);
    Status := FDecoder.Stream(AvailIn, NextIn, Output.Avail, Output.Next);
  until (Status <> brNeedsMoreOutput) or
    (Length(Output.Data) >= OutputBufferLimit);
  if (Status = brError) or ((Status = brSuccess) and (AvailIn > 0)) then
    raise EBrotliError.Create('brotli: decoder failed');
  if AvailIn > 0 then
    FUnconsumed := System.Copy(Input, Length(Input) - SizeInt(AvailIn),
      AvailIn);
  FHealthy := True;
  SetLength(Output.Data, Length(Output.Data) - SizeInt(Output.Avail));
  Result := Output.Data;
end;

function TBrotliDecompressor.IsFinished: Boolean;
begin
  CheckHealthy;
  Result := FDecoder.IsFinished;
end;

function TBrotliDecompressor.CanAcceptMoreData: Boolean;
begin
  CheckHealthy;
  Result := FUnconsumed = nil;
end;

{ ---- functions ---- }

function Compress(const Data: TByteArray; Mode, Quality, LgWin, LgBlock:
  Integer): TByteArray;
var
  Compressor: TBrotliCompressor;
  Rest: TByteArray;
  Used: SizeInt;
begin
  Compressor := TBrotliCompressor.Create(Mode, Quality, LgWin, LgBlock);
  try
    Result := Compressor.Process(Data);
    Rest := Compressor.Finish;
  finally
    Compressor.Free;
  end;
  if Rest = nil then
    Exit;
  Used := Length(Result);
  SetLength(Result, Used + Length(Rest));
  Move(Rest[0], Result[Used], Length(Rest));
end;

function Decompress(const Data: TByteArray): TByteArray;
begin
  if not BrotliDecoder.DecompressAll(Data, Result) then
    { DOWNPORT: raise -> error code }
    raise EBrotliError.Create('brotli: decoder failed');
end;

end.
