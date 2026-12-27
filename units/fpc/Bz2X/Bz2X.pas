unit Bz2X;

{ Port of the bz2 module of CPython 3.12 (Lib/bz2.py, Modules/_bz2module.c).

  Copyright (C) Nadeem Vawda and the Python Software Foundation; see
  NOTICE.md at the repository root.

  Like Python's module this one calls libbz2, which is loaded when it is
  first used; EBz2Error tells that it is missing. A file is a stream of the
  PyIO unit; what it shares with those of lzma is in CompressIO. bz2.open()
  is Bz2Open, whose result with a "t" in the mode is a TTextIOWrapper;
  Bz2OpenText is the same for texts only. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO, CompressIO;

type
  { libbz2 cannot be loaded }
  EBz2Error = class(EPyRuntimeError);

  {$PUSH}{$PACKRECORDS C}
  TBzStream = record
    NextIn: PByte;
    AvailIn: Cardinal;
    TotalInLo, TotalInHi: Cardinal;
    NextOut: PByte;
    AvailOut: Cardinal;
    TotalOutLo, TotalOutHi: Cardinal;
    State, BzAlloc, BzFree, Opaque: Pointer;
  end;
  {$POP}

  { BZ2Compressor }
  TBz2Compressor = class(TStreamCompressor)
  private
    FStream: TBzStream;
    FFlushed, FOpen: Boolean;
    function Run(const Data: TByteArray; Action: Integer): TByteArray;
  public
    constructor Create(CompressLevel: Integer = 9);
    destructor Destroy; override;
    function Compress(const Data: TByteArray): TByteArray; override;
    { Ends the stream; the compressor cannot be used any more }
    function Flush: TByteArray; override;
  end;

  { BZ2Decompressor: one stream. What follows its end is UnusedData. }
  TBz2Decompressor = class(TStreamDecompressor)
  private
    FStream: TBzStream;
    FOpen, FEof, FNeedsInput: Boolean;
    FPending, FUnused: TByteArray;
  public
    constructor Create;
    destructor Destroy; override;
    { At most MaxLength bytes, or all with -1. With NeedsInput False there
      is more to come for the data already given. }
    function Decompress(const Data: TByteArray;
      MaxLength: Int64 = -1): TByteArray; override;
    function Eof: Boolean; override;
    function NeedsInput: Boolean; override;
    function UnusedData: TByteArray; override;
  end;

  { BZ2File; modes r, w, x and a, each also with b }
  TBz2File = class(TCompressedFile)
  private
    procedure Open(const FileName, AMode: string; FileObj: TBinaryIOBase;
      AStream: TStream; CompressLevel: Integer);
  protected
    function NewDecompressor: TStreamDecompressor; override;
    function TrailingError: ExceptClass; override;
  public
    constructor Create(const FileName: string; const AMode: string = 'r';
      CompressLevel: Integer = 9);
    { FileObj is left open }
    constructor Create(FileObj: TBinaryIOBase; const AMode: string = 'r';
      CompressLevel: Integer = 9);
    { The stream is left open }
    constructor CreateFromStream(AStream: TStream;
      const AMode: string = 'r'; CompressLevel: Integer = 9);
    function PyClass: string; override;
    function ReadLines(Hint: Int64 = -1): TBytesList; override;
  end;

{ open(): a TBz2File, or for a mode with t a TTextIOWrapper. The result is
  the caller's. Encoding, Errors and Newline are for texts only. }
function Bz2Open(const FileName: string; const Mode: string = 'rb';
  CompressLevel: Integer = 9; const Encoding: string = '';
  const Errors: string = '';
  const Newline: string = NewlineNone): TIOBase;
{ The same over a file object, which is left open }
function Bz2Open(FileObj: TBinaryIOBase; const Mode: string = 'rb';
  CompressLevel: Integer = 9; const Encoding: string = '';
  const Errors: string = '';
  const Newline: string = NewlineNone): TIOBase;

{ open() in text mode (rt, wt, xt, at; the t may be left out). Encoding ''
  is that of the locale. The result is the caller's; Close or Free ends
  the compressed stream. }
function Bz2OpenText(const FileName: string; const Mode: string = 'rt';
  CompressLevel: Integer = 9; const Encoding: string = '';
  const Errors: string = '';
  const Newline: string = NewlineNone): TTextIOWrapper;
{ The same over a stream, which is left open }
function Bz2OpenTextStream(AStream: TStream; const Mode: string = 'rt';
  CompressLevel: Integer = 9; const Encoding: string = '';
  const Errors: string = '';
  const Newline: string = NewlineNone): TTextIOWrapper;

function Bz2Available: Boolean;
function Bz2Compress(const Data: TByteArray;
  CompressLevel: Integer = 9): TByteArray;
{ All the streams in Data }
function Bz2Decompress(const Data: TByteArray): TByteArray;

implementation

uses
  DynLibs, StringX;

{ numbers from bzlib.h: what to do and what happened }
const
  BZ_RUN = 0;
  BZ_FINISH = 2;
  BZ_OK = 0;
  BZ_RUN_OK = 1;
  BZ_FINISH_OK = 3;
  BZ_STREAM_END = 4;
  BZ_PARAM_ERROR = -2;
  BZ_MEM_ERROR = -3;
  BZ_DATA_ERROR = -4;
  BZ_DATA_ERROR_MAGIC = -5;
  BZ_IO_ERROR = -6;
  BZ_UNEXPECTED_EOF = -7;
  BZ_SEQUENCE_ERROR = -1;

  { the size of the pieces in which data is read and made }
  cChunk = 16384;
  { the names on Linux, macOS and Windows }
  cLibraryNames: array[0..5] of string = ('libbz2.so.1', 'libbz2.so.1.0',
    'libbz2.so', 'libbz2.1.dylib', 'libbz2.dylib', 'libbz2-1.dll');

type
  TCompressInit = function(var S: TBzStream; Level, Verbosity,
    WorkFactor: Integer): Integer; cdecl;
  TCompress = function(var S: TBzStream; Action: Integer): Integer; cdecl;
  TDecompressInit = function(var S: TBzStream; Verbosity,
    Small: Integer): Integer; cdecl;
  TEnd = function(var S: TBzStream): Integer; cdecl;

{ the functions of the library, found when they are needed first }
var
  LibLock: TRTLCriticalSection;
  LibHandle: TLibHandle = NilHandle;
  LibTried: Boolean = False;
  CompressInit: TCompressInit;
  CompressStep: TCompress;
  CompressEnd: TEnd;
  DecompressInit: TDecompressInit;
  DecompressStep: TEnd;
  DecompressEnd: TEnd;

function Bz2Available: Boolean;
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
      for Name in cLibraryNames do
        if LibHandle = NilHandle then
          LibHandle := LoadLibrary(Name);
      if LibHandle <> NilHandle then
      begin
        CompressInit := TCompressInit(GetProcAddress(LibHandle,
          'BZ2_bzCompressInit'));
        CompressStep := TCompress(GetProcAddress(LibHandle,
          'BZ2_bzCompress'));
        CompressEnd := TEnd(GetProcAddress(LibHandle, 'BZ2_bzCompressEnd'));
        DecompressInit := TDecompressInit(GetProcAddress(LibHandle,
          'BZ2_bzDecompressInit'));
        DecompressStep := TEnd(GetProcAddress(LibHandle,
          'BZ2_bzDecompress'));
        DecompressEnd := TEnd(GetProcAddress(LibHandle,
          'BZ2_bzDecompressEnd'));
      end;
    end;
    { all six are needed }
    Result := Assigned(CompressInit) and Assigned(CompressStep) and
      Assigned(CompressEnd) and Assigned(DecompressInit) and
      Assigned(DecompressStep) and Assigned(DecompressEnd);
  finally
    LeaveCriticalSection(LibLock);
  end;
end;

procedure NeedLibrary;
begin
  if not Bz2Available then
    raise EBz2Error.Create('libbz2 shared library not found');
end;

{ catch_bz2_error }
{ turn an error number of the library into the exception that Python raises }
procedure CheckCode(Code: Integer);
begin
  case Code of
    BZ_OK, BZ_RUN_OK, 2, BZ_FINISH_OK, BZ_STREAM_END: ;
    BZ_PARAM_ERROR: raise EPyValueError.Create('Internal error - invalid ' +
      'parameters passed to libbzip2');
    BZ_MEM_ERROR: raise EOutOfMemory.Create('');
    BZ_DATA_ERROR, BZ_DATA_ERROR_MAGIC:
      raise EPyOSError.Create('Invalid data stream');
    BZ_IO_ERROR: raise EPyOSError.Create('Unknown I/O error');
    BZ_UNEXPECTED_EOF: raise EPyEOFError.Create('Compressed file ended ' +
      'before the logical end-of-stream was detected');
    BZ_SEQUENCE_ERROR: raise EPyRuntimeError.Create('Internal error - ' +
      'Invalid sequence of commands sent to libbzip2');
  else
    raise EPyOSError.Create('Unrecognized error from libbzip2: ' +
      IntToStr(Code));
  end;
end;

procedure Append(var Dest: TByteArray; const Source: TByteArray);
var
  N: Integer;
begin
  if Source = nil then
    Exit;
  N := Length(Dest);
  SetLength(Dest, N + Length(Source));
  Move(Source[0], Dest[N], Length(Source));
end;

{ the level is the size of a block in steps of 100,000 bytes }
procedure CheckLevel(CompressLevel: Integer);
begin
  if (CompressLevel < 1) or (CompressLevel > 9) then
    raise EPyValueError.Create('compresslevel must be between 1 and 9');
end;

{ ---- TBz2Compressor ---- }

constructor TBz2Compressor.Create(CompressLevel: Integer);
begin
  inherited Create;
  CheckLevel(CompressLevel);
  NeedLibrary;
  FStream := Default(TBzStream);
  { a level, no messages, and the usual effort for data that repeats itself }
  CheckCode(CompressInit(FStream, CompressLevel, 0, 0));
  FOpen := True;
end;

destructor TBz2Compressor.Destroy;
begin
  if FOpen then
    { frees the memory of the library }
    CompressEnd(FStream);
  inherited Destroy;
end;

{ feed the data and collect what comes out }
function TBz2Compressor.Run(const Data: TByteArray;
  Action: Integer): TByteArray;
var
  Used, Code: Integer;
begin
  Result := nil;
  Used := 0;
  FStream.NextIn := nil;
  if Data <> nil then
    FStream.NextIn := @Data[0];
  { an empty array has no first item, so its address stays nil }
  FStream.AvailIn := Length(Data);
  repeat
    { all data was taken; what is still inside comes out later }
    if (Action = BZ_RUN) and (FStream.AvailIn = 0) then
      Break;
    { the output is full: more than double it }
    if Used = Length(Result) then
      SetLength(Result, Length(Result) * 2 + cChunk);
    FStream.NextOut := @Result[Used];
    FStream.AvailOut := Length(Result) - Used;
    Code := CompressStep(FStream, Action);
    CheckCode(Code);
    { what is not free was written }
    Used := Length(Result) - Integer(FStream.AvailOut);
  until (Action = BZ_FINISH) and (Code = BZ_STREAM_END);
  SetLength(Result, Used);
end;

function TBz2Compressor.Compress(const Data: TByteArray): TByteArray;
begin
  { after the end mark nothing can follow }
  if FFlushed then
    raise EPyValueError.Create('Compressor has been flushed');
  Result := Run(Data, BZ_RUN);
end;

function TBz2Compressor.Flush: TByteArray;
begin
  if FFlushed then
    raise EPyValueError.Create('Repeated call to flush()');
  FFlushed := True;
  Result := Run(nil, BZ_FINISH);
end;

{ ---- TBz2Decompressor ---- }

constructor TBz2Decompressor.Create;
begin
  inherited Create;
  NeedLibrary;
  FStream := Default(TBzStream);
  CheckCode(DecompressInit(FStream, 0, 0));
  FOpen := True;
  FNeedsInput := True;
end;

destructor TBz2Decompressor.Destroy;
begin
  if FOpen then
    DecompressEnd(FStream);
  inherited Destroy;
end;

{ MaxLength limits what comes out in one call; -1 means no limit }
function TBz2Decompressor.Decompress(const Data: TByteArray;
  MaxLength: Int64): TByteArray;
var
  Used, Size: Int64;
  Code: Integer;
begin
  if FEof then
    raise EPyEOFError.Create('End of stream already reached');
  Result := nil;
  { input that was not used in the last call comes first }
  Append(FPending, Data);
  Used := 0;
  FStream.NextIn := nil;
  if FPending <> nil then
    FStream.NextIn := @FPending[0];
  FStream.AvailIn := Length(FPending);
  Code := BZ_OK;
  while Code <> BZ_STREAM_END do
  begin
    if Used = Length(Result) then
    begin
      Size := Length(Result) * 2 + cChunk;
      { do not go over the limit }
      if (MaxLength >= 0) and (Size > MaxLength) then
        Size := MaxLength;
      { the limit is reached }
      if Size = Used then
        Break;
      SetLength(Result, Size);
    end;
    FStream.NextOut := @Result[Used];
    FStream.AvailOut := Length(Result) - Used;
    Code := DecompressStep(FStream);
    { The input of a failed step is not used again }
    if Code < 0 then
      FPending := nil;
    CheckCode(Code);
    Used := Length(Result) - Integer(FStream.AvailOut);
    { all input is used and there was room for more: more data is needed }
    if (FStream.AvailIn = 0) and (FStream.AvailOut > 0) then
      Break;
  end;
  SetLength(Result, Used);
  { keep what was not used }
  FPending := Copy(FPending, Length(FPending) - Integer(FStream.AvailIn),
    FStream.AvailIn);
  FEof := Code = BZ_STREAM_END;
  { data behind the end mark does not belong to this stream }
  if FEof then
  begin
    FUnused := FPending;
    FPending := nil;
  end;
  { Output still held back by libbz2 needs no further input }
  FNeedsInput := not FEof and (FStream.AvailIn = 0) and
    ((MaxLength < 0) or (Used < MaxLength));
end;

function TBz2Decompressor.Eof: Boolean;
begin
  Result := FEof;
end;

function TBz2Decompressor.NeedsInput: Boolean;
begin
  Result := FNeedsInput;
end;

function TBz2Decompressor.UnusedData: TByteArray;
begin
  Result := FUnused;
end;

{ ---- One-shot functions ---- }

function Bz2Compress(const Data: TByteArray;
  CompressLevel: Integer): TByteArray;
var
  C: TBz2Compressor;
begin
  C := TBz2Compressor.Create(CompressLevel);
  try
    Result := C.Compress(Data);
    Append(Result, C.Flush);
  finally
    C.Free;
  end;
end;

function Bz2Decompress(const Data: TByteArray): TByteArray;
var
  D: TBz2Decompressor;
  Rest, Part: TByteArray;
begin
  { a file can hold several streams, one after the other }
  Result := nil;
  Rest := Data;
  while Rest <> nil do
  begin
    D := TBz2Decompressor.Create;
    try
      try
        Part := D.Decompress(Rest);
      except
        { Leftover data that is not bzip2 is ignored after a stream }
        on EPyOSError do
        begin
          if Result <> nil then
            Break;
          raise;
        end;
      end;
      Append(Result, Part);
      { the end mark is missing }
      if not D.Eof then
        raise EPyValueError.Create('Compressed data ended before the ' +
          'end-of-stream marker was reached');
      Rest := D.UnusedData;
    finally
      D.Free;
    end;
  end;
end;

{ ---- TBz2File ---- }

{ one of FileName, FileObj and AStream is what to open }
procedure TBz2File.Open(const FileName, AMode: string;
  FileObj: TBinaryIOBase; AStream: TStream; CompressLevel: Integer);
var
  Plain: string;
  Packer: TBz2Compressor;
begin
  CheckLevel(CompressLevel);
  Plain := AMode;
  Packer := nil;
  case AMode of
    '', 'r', 'rb':
      begin
        Plain := 'rb';
        { raise the error now and not when reading }
        NeedLibrary;
      end;
    'w', 'wb', 'x', 'xb', 'a', 'ab':
      begin
        Plain := AMode[1] + 'b';
        Packer := TBz2Compressor.Create(CompressLevel);
      end;
  else
    raise EPyValueError.Create('Invalid mode: ' +
      StringX.PythonReprStr(AMode));
  end;
  if AStream <> nil then
    StartStream(AStream, Packer)
  else
    Start(FileName, Plain, FileObj, Packer);
end;

constructor TBz2File.Create(const FileName: string; const AMode: string;
  CompressLevel: Integer);
begin
  inherited Create;
  Open(FileName, AMode, nil, nil, CompressLevel);
end;

constructor TBz2File.Create(FileObj: TBinaryIOBase; const AMode: string;
  CompressLevel: Integer);
begin
  inherited Create;
  Open('', AMode, FileObj, nil, CompressLevel);
end;

constructor TBz2File.CreateFromStream(AStream: TStream;
  const AMode: string; CompressLevel: Integer);
begin
  inherited Create;
  Open('', AMode, nil, AStream, CompressLevel);
end;

function TBz2File.NewDecompressor: TStreamDecompressor;
begin
  Result := TBz2Decompressor.Create;
end;

function TBz2File.TrailingError: ExceptClass;
begin
  Result := EPyOSError;
end;

function TBz2File.PyClass: string;
begin
  Result := 'bz2.BZ2File';
end;

{ LZMAFile leaves this to IOBase, whose text for a closed file is another }
function TBz2File.ReadLines(Hint: Int64): TBytesList;
begin
  CheckCanRead;
  Result := inherited ReadLines(Hint);
end;

{ ---- open ---- }

function Bz2Open(const FileName: string; const Mode: string;
  CompressLevel: Integer; const Encoding: string; const Errors: string;
  const Newline: string): TIOBase;
begin
  CompressIO.CheckOpenArguments(Mode, Encoding, Errors, Newline);
  Result := CompressIO.WrapText(TBz2File.Create(FileName,
    CompressIO.BinaryMode(Mode), CompressLevel), Mode, Encoding, Errors,
    Newline);
end;

function Bz2Open(FileObj: TBinaryIOBase; const Mode: string;
  CompressLevel: Integer; const Encoding: string; const Errors: string;
  const Newline: string): TIOBase;
begin
  CompressIO.CheckOpenArguments(Mode, Encoding, Errors, Newline);
  Result := CompressIO.WrapText(TBz2File.Create(FileObj,
    CompressIO.BinaryMode(Mode), CompressLevel), Mode, Encoding, Errors,
    Newline);
end;

{ the mode of a text, whose t may be left out }
function TextMode(const Mode: string): string;
begin
  Result := Mode;
  if Pos('t', Mode) = 0 then
    Result := Mode + 't';
end;

function Bz2OpenText(const FileName: string; const Mode: string;
  CompressLevel: Integer; const Encoding: string; const Errors: string;
  const Newline: string): TTextIOWrapper;
begin
  Result := Bz2Open(FileName, TextMode(Mode), CompressLevel, Encoding,
    Errors, Newline) as TTextIOWrapper;
end;

function Bz2OpenTextStream(AStream: TStream; const Mode: string;
  CompressLevel: Integer; const Encoding: string; const Errors: string;
  const Newline: string): TTextIOWrapper;
begin
  CompressIO.CheckOpenArguments(TextMode(Mode), Encoding, Errors, Newline);
  Result := CompressIO.WrapText(TBz2File.CreateFromStream(AStream,
    CompressIO.BinaryMode(Mode), CompressLevel), TextMode(Mode), Encoding,
    Errors, Newline) as TTextIOWrapper;
end;

initialization
  InitCriticalSection(LibLock);

finalization
  if LibHandle <> NilHandle then
    UnloadLibrary(LibHandle);
  DoneCriticalSection(LibLock);

end.
