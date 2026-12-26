unit Bz2X;

{ Port of the bz2 module of CPython 3.12 (Lib/bz2.py, Modules/_bz2module.c).

  Copyright (C) Nadeem Vawda and the Python Software Foundation; see
  NOTICE.md at the repository root.

  Like Python's module this one calls libbz2, which is loaded when it is
  first used; EBz2Error tells that it is missing. Data are bytes; a file
  has ReadText and WriteText for UTF-8 text. bz2.open() with a "t" in the
  mode is Bz2OpenText: a TTextIOWrapper of the PyIO unit, with its
  encodings, error handlers and newline translation. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO;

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
  TBz2Compressor = class
  private
    FStream: TBzStream;
    FFlushed, FOpen: Boolean;
    function Run(const Data: TByteArray; Action: Integer): TByteArray;
  public
    constructor Create(CompressLevel: Integer = 9);
    destructor Destroy; override;
    function Compress(const Data: TByteArray): TByteArray;
    { Ends the stream; the compressor cannot be used any more }
    function Flush: TByteArray;
  end;

  { BZ2Decompressor: one stream. What follows its end is UnusedData. }
  TBz2Decompressor = class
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
      MaxLength: Integer = -1): TByteArray;
    property Eof: Boolean read FEof;
    property NeedsInput: Boolean read FNeedsInput;
    property UnusedData: TByteArray read FUnused;
  end;

  { BZ2File; modes r, w, x and a, each also with b }
  TBz2File = class
  private
    FFile: TStream;
    FOwnsFile, FClosed, FReading, FAtEnd: Boolean;
    FCompressor: TBz2Compressor;
    FDecompressor: TBz2Decompressor;
    FBuffer: TByteArray;    { decompressed, from FBufferPos on unread }
    FBufferPos: Integer;
    FPosition: Int64;
    procedure Start(const Mode: string; CompressLevel: Integer);
    procedure CheckOpen;
    procedure CheckReading;
    procedure CheckWriting;
    function Fill: Boolean;
    procedure WriteRaw(const Data: TByteArray);
  public
    constructor Create(const FileName: string; const Mode: string = 'r';
      CompressLevel: Integer = 9);
    { The stream is left open }
    constructor CreateFromStream(AStream: TStream; const Mode: string = 'r';
      CompressLevel: Integer = 9);
    destructor Destroy; override;
    procedure Close;
    { At most Size bytes, or the rest with -1 }
    function Read(Size: Int64 = -1): TByteArray;
    { A line with its line end; '' at the end }
    function ReadLine: string;
    { readlines(): no more lines once they have more than Hint bytes, if
      that is above 0 }
    function ReadLines(Hint: Int64 = -1): TStringArray;
    function ReadText: string;
    { readinto(): the number of bytes read, 0 at the end }
    function ReadInto(var Buffer; Count: Int64): Int64;
    function Peek: TByteArray;
    function Write(const Data: TByteArray): Int64;
    procedure WriteText(const S: string);
    procedure WriteLines(const Lines: array of string);
    function Seekable: Boolean;
    function Readable: Boolean;
    function Writable: Boolean;
    function Seek(Offset: Int64; Whence: Integer = 0): Int64;
    function Tell: Int64;
    property Closed: Boolean read FClosed;
  end;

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
  DynLibs;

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
  MaxLength: Integer): TByteArray;
var
  Used, Size, Code: Integer;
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

{ opens the file itself; Mode is that of Python, with or without the b }
constructor TBz2File.Create(const FileName, Mode: string;
  CompressLevel: Integer);
var
  Plain: string;
  Flags: Word;
begin
  inherited Create;
  CheckLevel(CompressLevel);
  { the b has no effect }
  Plain := StringReplace(Mode, 'b', '', []);
  case Plain of
    '', 'r': Flags := fmOpenRead or fmShareDenyNone;
    'w', 'x': Flags := fmCreate;
    'a':
      { append to a file, or make a new one }
      if FileExists(FileName) then
        Flags := fmOpenReadWrite
      else
        Flags := fmCreate;
  else
    raise EPyValueError.Create('Invalid mode: ''' + Mode + '''');
  end;
  { x never overwrites }
  if (Plain = 'x') and FileExists(FileName) then
    raise EPyFileExistsError.Create('[Errno 17] File exists: ''' +
      FileName + '''');
  if (Flags and fmCreate <> fmCreate) and not FileExists(FileName) then
    raise EPyFileNotFoundError.Create('[Errno 2] No such file or ' +
      'directory: ''' + FileName + '''');
  FFile := TFileStream.Create(FileName, Flags);
  FOwnsFile := True;
  if Plain = 'a' then
    FFile.Seek(0, soEnd);
  Start(Plain, CompressLevel);
end;

{ the stream belongs to the caller and is not freed }
constructor TBz2File.CreateFromStream(AStream: TStream; const Mode: string;
  CompressLevel: Integer);
begin
  inherited Create;
  CheckLevel(CompressLevel);
  FFile := AStream;
  Start(StringReplace(Mode, 'b', '', []), CompressLevel);
end;

procedure TBz2File.Start(const Mode: string; CompressLevel: Integer);
begin
  case Mode of
    '', 'r': FReading := True;
    'w', 'x', 'a': FCompressor := TBz2Compressor.Create(CompressLevel);
  else
    raise EPyValueError.Create('Invalid mode: ''' + Mode + '''');
  end;
  { raise the error now and not when reading }
  if FReading then
    NeedLibrary;
end;

destructor TBz2File.Destroy;
begin
  if FFile <> nil then
    Close;
  FCompressor.Free;
  FDecompressor.Free;
  inherited Destroy;
end;

procedure TBz2File.WriteRaw(const Data: TByteArray);
begin
  if Data <> nil then
    FFile.WriteBuffer(Data[0], Length(Data));
end;

procedure TBz2File.Close;
begin
  { closing twice does nothing }
  if FClosed then
    Exit;
  FClosed := True;
  try
    { the last block and the end mark }
    if FCompressor <> nil then
      WriteRaw(FCompressor.Flush);
  finally
    if FOwnsFile then
      FFile.Free;
    FFile := nil;
  end;
end;

procedure TBz2File.CheckOpen;
begin
  if FClosed then
    raise EPyValueError.Create('I/O operation on closed file');
end;

procedure TBz2File.CheckReading;
begin
  CheckOpen;
  if not FReading then
    raise EPyUnsupportedOperation.Create('File not open for reading');
end;

procedure TBz2File.CheckWriting;
begin
  CheckOpen;
  if FReading then
    raise EPyUnsupportedOperation.Create('File not open for writing');
end;

{ The next decompressed bytes into the empty buffer; False at the end }
function TBz2File.Fill: Boolean;
var
  Raw: TByteArray;
  N: Integer;
begin
  FBuffer := nil;
  FBufferPos := 0;
  while (FBuffer = nil) and not FAtEnd do
  begin
    Raw := nil;
    { a stream has ended: another one may follow }
    if (FDecompressor <> nil) and FDecompressor.Eof then
    begin
      Raw := FDecompressor.UnusedData;
      { nothing was left in memory, so read on in the file }
      if Raw = nil then
      begin
        SetLength(Raw, cChunk);
        SetLength(Raw, FFile.Read(Raw[0], cChunk));
        if Raw = nil then
        begin
          FAtEnd := True;
          Break;
        end;
      end;
      FreeAndNil(FDecompressor);
      FDecompressor := TBz2Decompressor.Create;
      try
        FBuffer := FDecompressor.Decompress(Raw, cChunk);
      except
        { Trailing data that is not bzip2 }
        on EPyOSError do
          FAtEnd := True;
      end;
      Continue;
    end;
    if FDecompressor = nil then
      FDecompressor := TBz2Decompressor.Create;
    { only when no output is held back }
    if FDecompressor.NeedsInput then
    begin
      SetLength(Raw, cChunk);
      N := FFile.Read(Raw[0], cChunk);
      SetLength(Raw, N);
      if N = 0 then
        raise EPyEOFError.Create('Compressed file ended before the ' +
          'end-of-stream marker was reached');
    end;
    FBuffer := FDecompressor.Decompress(Raw, cChunk);
  end;
  Result := FBuffer <> nil;
end;

function TBz2File.Read(Size: Int64): TByteArray;
var
  N, Used: Int64;
begin
  CheckReading;
  Result := nil;
  Used := 0;
  while (Size < 0) or (Used < Size) do
  begin
    { the buffer is empty: take the next piece, or stop at the end }
    if (FBufferPos >= Length(FBuffer)) and not Fill then
      Break;
    { as much as there is and as is still wanted }
    N := Length(FBuffer) - FBufferPos;
    if (Size >= 0) and (N > Size - Used) then
      N := Size - Used;
    if Used + N > Length(Result) then
      SetLength(Result, 2 * Length(Result) + N);
    Move(FBuffer[FBufferPos], Result[Used], N);
    Inc(FBufferPos, N);
    Inc(Used, N);
  end;
  SetLength(Result, Used);
  Inc(FPosition, Used);
end;

{ one line with its line end; an empty string at the end of the file }
function TBz2File.ReadLine: string;
var
  I: Integer;
  Part: string;
begin
  CheckReading;
  Result := '';
  while (FBufferPos < Length(FBuffer)) or Fill do
  begin
    I := FBufferPos;
    { look for the line feed }
    while (I < Length(FBuffer)) and (FBuffer[I] <> 10) do
      Inc(I);
    { it belongs to the line }
    if I < Length(FBuffer) then
      Inc(I);
    SetString(Part, PChar(@FBuffer[FBufferPos]), I - FBufferPos);
    Result := Result + Part;
    Inc(FPosition, Length(Part));
    FBufferPos := I;
    if Result[Length(Result)] = #10 then
      Break;
  end;
end;

function TBz2File.ReadText: string;
var
  Data: TByteArray;
begin
  Data := Read;
  Result := '';
  if Data <> nil then
    SetString(Result, PChar(@Data[0]), Length(Data));
end;

function TBz2File.ReadLines(Hint: Int64): TStringArray;
var
  Line: string;
  Total: Int64;
begin
  Result := nil;
  Total := 0;
  repeat
    Line := ReadLine;
    if Line = '' then
      Break;
    Insert(Line, Result, Length(Result));
    Inc(Total, Length(Line));
  { Hint is a size after which no new line is started }
  until (Hint > 0) and (Total > Hint);
end;

function TBz2File.ReadInto(var Buffer; Count: Int64): Int64;
var
  Data: TByteArray;
begin
  if Count < 0 then
    Count := 0;
  Data := Read(Count);
  Result := Length(Data);
  if Data <> nil then
    Move(Data[0], Buffer, Result);
end;

function TBz2File.Seekable: Boolean;
begin
  CheckOpen;
  Result := FReading;
end;

function TBz2File.Readable: Boolean;
begin
  CheckOpen;
  Result := FReading;
end;

function TBz2File.Writable: Boolean;
begin
  CheckOpen;
  Result := not FReading;
end;

procedure TBz2File.WriteLines(const Lines: array of string);
var
  Line: string;
begin
  CheckWriting;
  for Line in Lines do
    WriteText(Line);
end;

{ what is in the buffer, without moving on }
function TBz2File.Peek: TByteArray;
begin
  CheckReading;
  if FBufferPos >= Length(FBuffer) then
    Fill;
  Result := Copy(FBuffer, FBufferPos, Length(FBuffer) - FBufferPos);
end;

function TBz2File.Write(const Data: TByteArray): Int64;
begin
  CheckWriting;
  { the compressor keeps data until a block is full }
  WriteRaw(FCompressor.Compress(Data));
  Result := Length(Data);
  Inc(FPosition, Result);
end;

procedure TBz2File.WriteText(const S: string);
var
  Data: TByteArray;
begin
  Data := nil;
  SetLength(Data, Length(S));
  if S <> '' then
    Move(S[1], Data[0], Length(S));
  Write(Data);
end;

{ only reading can move; there is no way to jump, so the data in between is
  read }
function TBz2File.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  CheckReading;
  case Whence of
    0: ;
    { from here }
    1: Inc(Offset, FPosition);
    2:
      begin
        { the length is only known after reading everything }
        Read;
        Inc(Offset, FPosition);
      end;
  else
    raise EPyValueError.Create('Invalid value for whence: ' +
      IntToStr(Whence));
  end;
  { Backwards means from the start again }
  if Offset < FPosition then
  begin
    FFile.Seek(0, soBeginning);
    FreeAndNil(FDecompressor);
    FBuffer := nil;
    FBufferPos := 0;
    FAtEnd := False;
    FPosition := 0;
  end;
  { read over what is between; at the end of the file it stops there }
  if Offset > FPosition then
    Read(Offset - FPosition);
  Result := FPosition;
end;

function TBz2File.Tell: Int64;
begin
  CheckOpen;
  Result := FPosition;
end;

{ ---- Text mode ---- }

type
  { A TBz2File as the buffer of a TTextIOWrapper }
  TBz2Buffer = class(TBufferedIOBase)
  private
    FFile: TBz2File;
  public
    constructor Create(AFile: TBz2File);
    destructor Destroy; override;
    procedure Close; override;
    function Seekable: Boolean; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryRead1(Size: Int64; out Data: TByteArray): Boolean; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Seek(Offset: Int64; Whence: Integer = SEEK_SET): Int64;
      override;
    function Tell: Int64; override;
  end;

constructor TBz2Buffer.Create(AFile: TBz2File);
begin
  inherited Create;
  FFile := AFile;
end;

destructor TBz2Buffer.Destroy;
begin
  FFile.Free;
  inherited Destroy;
end;

{ the text layer writes what it still holds before the file is closed }
procedure TBz2Buffer.Close;
begin
  try
    inherited Close;
  finally
    FFile.Close;
  end;
end;

function TBz2Buffer.Seekable: Boolean;
begin
  Result := FFile.Seekable;
end;

function TBz2Buffer.Readable: Boolean;
begin
  Result := FFile.Readable;
end;

function TBz2Buffer.Writable: Boolean;
begin
  Result := FFile.Writable;
end;

function TBz2Buffer.TryRead(Size: Int64; out Data: TByteArray): Boolean;
begin
  Data := FFile.Read(Size);
  Result := True;
end;

{ read1(): what one step of decompression gives }
function TBz2Buffer.TryRead1(Size: Int64; out Data: TByteArray): Boolean;
begin
  Data := FFile.Peek;
  if (Size < 0) or (Size > Length(Data)) then
    Size := Length(Data);
  Data := FFile.Read(Size);
  Result := True;
end;

function TBz2Buffer.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
var
  Data: TByteArray;
begin
  Data := nil;
  SetLength(Data, Count);
  if Count > 0 then
    Move(Buf^, Data[0], Count);
  Result := FFile.Write(Data);
end;

function TBz2Buffer.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  Result := FFile.Seek(Offset, Whence);
end;

function TBz2Buffer.Tell: Int64;
begin
  Result := FFile.Tell;
end;

{ a wrapper for text over a buffer over the compressed file; each one frees
  the one below }
function OpenText(const FileName: string; AStream: TStream;
  const Mode: string; CompressLevel: Integer; const Encoding, Errors,
  Newline: string): TTextIOWrapper;
var
  Plain: string;
  Raw: TBz2File;
  Buffer: TBz2Buffer;
begin
  if Pos('b', Mode) > 0 then
    raise EPyValueError.Create('Invalid mode: ''' + Mode + '''');
  Plain := StringReplace(Mode, 't', '', [rfReplaceAll]);
  if AStream <> nil then
    Raw := TBz2File.CreateFromStream(AStream, Plain, CompressLevel)
  else
    Raw := TBz2File.Create(FileName, Plain, CompressLevel);
  Buffer := TBz2Buffer.Create(Raw);
  try
    Result := TTextIOWrapper.Create(Buffer, Encoding, Errors, Newline);
  { when the wrapper cannot be made, nobody else would free the buffer }
  except
    Buffer.Free;
    raise;
  end;
end;

function Bz2OpenText(const FileName: string; const Mode: string;
  CompressLevel: Integer; const Encoding: string; const Errors: string;
  const Newline: string): TTextIOWrapper;
begin
  Result := OpenText(FileName, nil, Mode, CompressLevel, Encoding, Errors,
    Newline);
end;

function Bz2OpenTextStream(AStream: TStream; const Mode: string;
  CompressLevel: Integer; const Encoding: string; const Errors: string;
  const Newline: string): TTextIOWrapper;
begin
  Result := OpenText('', AStream, Mode, CompressLevel, Encoding, Errors,
    Newline);
end;

initialization
  InitCriticalSection(LibLock);

finalization
  if LibHandle <> NilHandle then
    UnloadLibrary(LibHandle);
  DoneCriticalSection(LibLock);

end.
