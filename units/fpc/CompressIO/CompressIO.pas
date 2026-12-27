unit CompressIO;

{ CompressIO - Free Pascal port of Python's _compression module: what the
  files of the gzip, bz2 and lzma modules share.

  Translated from CPython 3.12 Lib/_compression.py and the parts of
  Lib/bz2.py and Lib/lzma.py that are the same in both:

    BaseStream, BZ2File and LZMAFile   TCompressedFile
    DecompressReader                   TDecompressReader
    open() of the three modules        CheckOpenArguments, WrapText

  A unit for a format gives a TStreamDecompressor and a TStreamCompressor,
  and a class of TCompressedFile that makes them. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO;

type
  { BZ2Decompressor, LZMADecompressor: one stream of compressed data }
  TStreamDecompressor = class
  public
    { At most MaxLength bytes, or all with -1. With NeedsInput False there
      is more to come for the data already given. }
    function Decompress(const Data: TByteArray; MaxLength: Int64 = -1):
      TByteArray; virtual; abstract;
    { the end of the stream was reached }
    function Eof: Boolean; virtual; abstract;
    function NeedsInput: Boolean; virtual; abstract;
    { what follows the end of the stream }
    function UnusedData: TByteArray; virtual; abstract;
  end;

  { BZ2Compressor, LZMACompressor }
  TStreamCompressor = class
  public
    function Compress(const Data: TByteArray): TByteArray; virtual; abstract;
    { Ends the stream; the compressor cannot be used any more }
    function Flush: TByteArray; virtual; abstract;
  end;

  TDecompressorFactory = function: TStreamDecompressor of object;

  { DecompressReader: adapts a decompressor to a raw stream. AFile stays
    the caller's. }
  TDecompressReader = class(TRawIOBase)
  private
    FFile: TBinaryIOBase;
    FFactory: TDecompressorFactory;
    FTrailing: ExceptClass;
    FDecompressor: TStreamDecompressor;
    FEof: Boolean;
    FPos, FSize: Int64;
    procedure Restart;
    procedure Rewind;
  public
    { TrailingError: raised by the decompressor for data after the first
      stream that is none itself. Such data is ignored. }
    constructor Create(AFile: TBinaryIOBase; Factory: TDecompressorFactory;
      TrailingError: ExceptClass);
    destructor Destroy; override;
    procedure Close; override;
    function Readable: Boolean; override;
    function Seekable: Boolean; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryReadAll(out Data: TByteArray): Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Seek(Offset: Int64; Whence: Integer = 0): Int64; override;
    function Tell: Int64; override;
  end;

  TCompressedMode = (cmClosed, cmRead, cmWrite);

  { BZ2File and LZMAFile }
  TCompressedFile = class(TBufferedIOBase)
  private
    FFile, FOwnFile: TBinaryIOBase;
    FFileMode: TCompressedMode;
    FBuffer: TBufferedReader;
    FCompressor: TStreamCompressor;
    FPos: Int64;
    procedure CheckNotClosed;
    procedure CheckCanWrite;
    procedure CheckCanSeek;
  protected
    procedure CheckCanRead;
    function GetClosed: Boolean; override;
    { For the constructor: opens FileName if FileObj is nil, or takes
      FileObj, which stays the caller's. Mode is one that open() knows.
      With Packer the file is written; it belongs to this object then. }
    procedure Start(const FileName, AMode: string; FileObj: TBinaryIOBase;
      Packer: TStreamCompressor);
    { the same over a TStream, which stays the caller's }
    procedure StartStream(AStream: TStream; Packer: TStreamCompressor);
    function NewDecompressor: TStreamDecompressor; virtual; abstract;
    { the exception for trailing data that is not compressed }
    function TrailingError: ExceptClass; virtual; abstract;
  public
    destructor Destroy; override;
    procedure Close; override;
    function Fileno: PtrInt; override;
    function Seekable: Boolean; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function Peek(Size: Int64 = 0): TByteArray; override;
    function HasPeek: Boolean; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryRead1(Size: Int64; out Data: TByteArray): Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function ReadLine(Limit: Int64 = -1): TByteArray; override;
    function ReadLines(Hint: Int64 = -1): TBytesList; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Seek(Offset: Int64; Whence: Integer = 0): Int64; override;
    function Tell: Int64; override;
    { Pascal additions: texts, whose bytes are taken as they are }
    function ReadText: string;
    procedure WriteText(const S: string);
  end;

{ The checks of open(): a mode with t is for texts, and the last three
  arguments are for texts only }
procedure CheckOpenArguments(const Mode, Encoding, Errors, Newline: string);
{ The mode without the t }
function BinaryMode(const Mode: string): string;
{ The result of open(): F itself, or a TTextIOWrapper over it for a mode
  with t. F is freed if that cannot be made. }
function WrapText(F: TBufferedIOBase; const Mode, Encoding, Errors,
  Newline: string): TIOBase;

implementation

uses
  StringX;

{ ---- DecompressReader ---- }

constructor TDecompressReader.Create(AFile: TBinaryIOBase;
  Factory: TDecompressorFactory; TrailingError: ExceptClass);
begin
  inherited Create;
  FFile := AFile;
  FFactory := Factory;
  FTrailing := TrailingError;
  { set to the size of the decompressed stream once it is known }
  FSize := -1;
  FDecompressor := FFactory();
end;

destructor TDecompressReader.Destroy;
begin
  FDecompressor.Free;
  inherited Destroy;
end;

procedure TDecompressReader.Close;
begin
  FreeAndNil(FDecompressor);
  inherited Close;
end;

function TDecompressReader.Readable: Boolean;
begin
  Result := True;
end;

function TDecompressReader.Seekable: Boolean;
begin
  Result := FFile.Seekable;
end;

function TDecompressReader.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
var
  Data: TByteArray;
begin
  TryRead(Count, Data);
  Result := Length(Data);
  if Result > 0 then
    Move(Data[0], Buf^, Result);
end;

procedure TDecompressReader.Restart;
begin
  FreeAndNil(FDecompressor);
  FDecompressor := FFactory();
end;

function TDecompressReader.TryRead(Size: Int64; out Data: TByteArray):
  Boolean;
var
  Block: TByteArray;
begin
  if Size < 0 then
    Exit(TryReadAll(Data));
  Result := True;
  Data := nil;
  if (Size = 0) or FEof then
    Exit;
  { Depending on the input data, our call to the decompressor may not return
    any data. In this case, try again after reading another block. }
  repeat
    if FDecompressor.Eof then
    begin
      Block := FDecompressor.UnusedData;
      if Block = nil then
        Block := FFile.Read(DEFAULT_BUFFER_SIZE);
      if Block = nil then
        Break;
      { Continue to next stream. }
      Restart;
      try
        Data := FDecompressor.Decompress(Block, Size);
      except
        on E: Exception do
        begin
          { Trailing data isn't a valid compressed stream; ignore it. }
          if E.InheritsFrom(FTrailing) then
            Break;
          raise;
        end;
      end;
    end
    else
    begin
      Block := nil;
      if FDecompressor.NeedsInput then
      begin
        Block := FFile.Read(DEFAULT_BUFFER_SIZE);
        if Block = nil then
          raise EPyEOFError.Create('Compressed file ended before the ' +
            'end-of-stream marker was reached');
      end;
      Data := FDecompressor.Decompress(Block, Size);
    end;
  until Data <> nil;
  if Data = nil then
  begin
    FEof := True;
    FSize := FPos;
  end
  else
    Inc(FPos, Length(Data));
end;

function TDecompressReader.TryReadAll(out Data: TByteArray): Boolean;
var
  Part: TByteArray;
  Used: SizeInt;
begin
  Result := True;
  Data := nil;
  Used := 0;
  repeat
    { no limit, so that a whole block is decompressed in one call }
    TryRead(High(Int64), Part);
    if Part = nil then
      Break;
    if Used + Length(Part) > Length(Data) then
      SetLength(Data, 2 * Length(Data) + Length(Part));
    Move(Part[0], Data[Used], Length(Part));
    Inc(Used, Length(Part));
  until False;
  SetLength(Data, Used);
end;

{ Rewind the file to the beginning of the data stream. }
procedure TDecompressReader.Rewind;
begin
  FFile.Seek(0);
  FEof := False;
  FPos := 0;
  Restart;
end;

function TDecompressReader.Seek(Offset: Int64; Whence: Integer): Int64;
var
  Data: TByteArray;
begin
  { Recalculate offset as an absolute file position. }
  case Whence of
    SEEK_SET: ;
    SEEK_CUR: Inc(Offset, FPos);
    SEEK_END:
      begin
        { Seeking relative to EOF - we need to know the file's size. }
        if FSize < 0 then
          repeat
            TryRead(DEFAULT_BUFFER_SIZE, Data);
          until Data = nil;
        Inc(Offset, FSize);
      end;
  else
    raise EPyValueError.CreateFmt('Invalid value for whence: %d', [Whence]);
  end;
  { Make it so that offset is the number of bytes to skip forward. }
  if Offset < FPos then
    Rewind
  else
    Dec(Offset, FPos);
  { Read and discard data until we reach the desired position. }
  while Offset > 0 do
  begin
    if Offset < DEFAULT_BUFFER_SIZE then
      TryRead(Offset, Data)
    else
      TryRead(DEFAULT_BUFFER_SIZE, Data);
    if Data = nil then
      Break;
    Dec(Offset, Length(Data));
  end;
  Result := FPos;
end;

function TDecompressReader.Tell: Int64;
begin
  Result := FPos;
end;

{ ---- BZ2File and LZMAFile ---- }

procedure TCompressedFile.Start(const FileName, AMode: string;
  FileObj: TBinaryIOBase; Packer: TStreamCompressor);
begin
  FCompressor := Packer;
  if FileObj = nil then
  begin
    FOwnFile := PyIO.OpenBinary(FileName, AMode);
    FileObj := FOwnFile;
  end;
  FFile := FileObj;
  if Packer <> nil then
    FFileMode := cmWrite
  else
  begin
    FBuffer := TBufferedReader.Create(TDecompressReader.Create(FFile,
      @NewDecompressor, TrailingError));
    FFileMode := cmRead;
  end;
end;

procedure TCompressedFile.StartStream(AStream: TStream;
  Packer: TStreamCompressor);
begin
  FOwnFile := TStreamRawIO.Create(AStream);
  Start('', '', FOwnFile, Packer);
end;

destructor TCompressedFile.Destroy;
begin
  { frees the raw stream, too }
  FBuffer.Free;
  FCompressor.Free;
  FOwnFile.Free;
  inherited Destroy;
end;

procedure TCompressedFile.Close;
begin
  if FFileMode = cmClosed then
    Exit;
  try
    if FFileMode = cmRead then
      FBuffer.Close
    else
      FFile.Write(FCompressor.Flush);
  finally
    FFileMode := cmClosed;
    FFile := nil;
    if FOwnFile <> nil then
      FOwnFile.Close;
  end;
end;

function TCompressedFile.GetClosed: Boolean;
begin
  Result := FFileMode = cmClosed;
end;

procedure TCompressedFile.CheckNotClosed;
begin
  if FFileMode = cmClosed then
    raise EPyValueError.Create('I/O operation on closed file');
end;

procedure TCompressedFile.CheckCanRead;
begin
  if not Readable then
    raise EPyUnsupportedOperation.Create('File not open for reading');
end;

procedure TCompressedFile.CheckCanWrite;
begin
  if not Writable then
    raise EPyUnsupportedOperation.Create('File not open for writing');
end;

procedure TCompressedFile.CheckCanSeek;
begin
  if not Readable then
    raise EPyUnsupportedOperation.Create(
      'Seeking is only supported on files open for reading');
  if not Seekable then
    raise EPyUnsupportedOperation.Create(
      'The underlying file object does not support seeking');
end;

function TCompressedFile.Fileno: PtrInt;
begin
  CheckNotClosed;
  Result := FFile.Fileno;
end;

function TCompressedFile.Seekable: Boolean;
begin
  Result := Readable and FBuffer.Seekable;
end;

function TCompressedFile.Readable: Boolean;
begin
  CheckNotClosed;
  Result := FFileMode = cmRead;
end;

function TCompressedFile.Writable: Boolean;
begin
  CheckNotClosed;
  Result := FFileMode = cmWrite;
end;

function TCompressedFile.Peek(Size: Int64): TByteArray;
begin
  CheckCanRead;
  Result := FBuffer.Peek(Size);
end;

function TCompressedFile.HasPeek: Boolean;
begin
  Result := True;
end;

function TCompressedFile.TryRead(Size: Int64; out Data: TByteArray): Boolean;
begin
  CheckCanRead;
  Result := FBuffer.TryRead(Size, Data);
end;

function TCompressedFile.TryRead1(Size: Int64; out Data: TByteArray):
  Boolean;
begin
  CheckCanRead;
  if Size < 0 then
    Size := DEFAULT_BUFFER_SIZE;
  Result := FBuffer.TryRead1(Size, Data);
end;

function TCompressedFile.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
begin
  CheckCanRead;
  Result := FBuffer.ReadInto(Buf, Count);
end;

function TCompressedFile.ReadLine(Limit: Int64): TByteArray;
begin
  CheckCanRead;
  Result := FBuffer.ReadLine(Limit);
end;

function TCompressedFile.ReadLines(Hint: Int64): TBytesList;
begin
  CheckClosed;
  CheckCanRead;
  Result := FBuffer.ReadLines(Hint);
end;

function TCompressedFile.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
var
  Data: TByteArray;
begin
  CheckCanWrite;
  Data := nil;
  SetLength(Data, Count);
  if Count > 0 then
    Move(Buf^, Data[0], Count);
  Data := FCompressor.Compress(Data);
  { mostly there is none, as the compressor keeps what it can }
  if Data <> nil then
    FFile.Write(Data);
  Inc(FPos, Count);
  Result := Count;
end;

function TCompressedFile.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  CheckCanSeek;
  Result := FBuffer.Seek(Offset, Whence);
end;

function TCompressedFile.Tell: Int64;
begin
  CheckNotClosed;
  if FFileMode = cmRead then
    Result := FBuffer.Tell
  else
    Result := FPos;
end;

function TCompressedFile.ReadText: string;
begin
  Result := PyIO.BytesToRaw(Read);
end;

procedure TCompressedFile.WriteText(const S: string);
begin
  Write(PyIO.BytesOf(S));
end;

{ ---- open() ---- }

procedure CheckOpenArguments(const Mode, Encoding, Errors, Newline: string);

  procedure NotBinary(const What: string);
  begin
    raise EPyValueError.Create('Argument ''' + What +
      ''' not supported in binary mode');
  end;

begin
  if Pos('t', Mode) > 0 then
  begin
    if Pos('b', Mode) > 0 then
      raise EPyValueError.Create('Invalid mode: ' +
        StringX.PythonReprStr(Mode));
    Exit;
  end;
  if Encoding <> '' then
    NotBinary('encoding');
  if Errors <> '' then
    NotBinary('errors');
  if Newline <> NewlineNone then
    NotBinary('newline');
end;

function BinaryMode(const Mode: string): string;
begin
  Result := StringReplace(Mode, 't', '', [rfReplaceAll]);
end;

function WrapText(F: TBufferedIOBase; const Mode, Encoding, Errors,
  Newline: string): TIOBase;
begin
  if Pos('t', Mode) = 0 then
    Exit(F);
  try
    Result := TTextIOWrapper.Create(F, Encoding, Errors, Newline);
  except
    F.Free;
    raise;
  end;
end;

end.
