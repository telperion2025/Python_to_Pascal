unit GzipX;

{ GzipX - Free Pascal port of Python's gzip module.

  Translated from CPython Lib/gzip.py and Lib/_compression.py (3.12
  branch, SHA 40533a4) over the low-level part of FPC's zlib unit:

    compress, decompress   GzipCompressBytes, GzipDecompressBytes
    GzipFile               TGzipFile, a stream of PyIO
    open                   GzipOpen
    BadGzipFile            EBadGzipFile
    _GzipReader            TGzipReader
    python -m gzip         GzipCommand

  As in CPython, compress(mtime=0) leaves the header to libz and is
  byte-identical when built against the same libz; other times, and
  GzipFile, write the header (OS=255) as gzip.py does. A file is read and
  written piece by piece, so it need not fit into memory.

  zlib.error is EZlibError, and a file that ends too early raises
  EPyEOFError. The repr of a GzipFile has no address, as an address says
  nothing in a test. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO;

const
  { modes of a GzipFile }
  GZ_READ = 1;
  GZ_WRITE = 2;
  { None as the name of a GzipFile: that of the file object is taken }
  GzipNoName = #0;

type
  { gzip.BadGzipFile }
  EBadGzipFile = class(EPyOSError)
  public
    function PyName: string; override;
  end;
  { zlib.error (inflate failures), with zlib's own message text }
  EZlibError = class(EPyError)
  public
    function PyName: string; override;
  end;

  TGzipReader = class;

  { GzipFile }
  TGzipFile = class(TBufferedIOBase)
  private
    { fileobj and myfileobj }
    FFileObj, FMyFileObj: TBinaryIOBase;
    FMode: Integer;
    FName: string;
    { a BufferedReader over FReader, or a BufferedWriter }
    FBuffer: TBufferedBase;
    FReader: TGzipReader;
    { the write state: a z_stream, the sums and the time for the header }
    FStrm: Pointer;
    FCrc: LongWord;
    FSize, FOffset, FMtime: Int64;
    FLevel: Integer;
    procedure Init(const AName: string; AMode: string; ALevel: Integer;
      AFileObj: TBinaryIOBase; const AMtime: Int64);
    procedure InitWrite;
    procedure WriteHeader;
    procedure WriteRaw(const Data: TByteArray);
    procedure Deflate(Buf: PByte; Count: SizeInt; ZFlush: Integer);
    procedure DropFiles;
    procedure CheckNotClosed;
    procedure NeedMode(AMode: Integer; const What: string);
    function GetMtime: Int64;
  protected
    function GetClosed: Boolean; override;
    function TryName(out AName, ARepr: string): Boolean; override;
  public
    { GzipFile(filename, mode, compresslevel, fileobj, mtime). Mode ''
      stands for None. Without FileObj the file of this name is opened;
      with it, the name only goes into the header. FileObj stays the
      caller's. Mtime -1 is the time now. }
    constructor Create(const FileName: string; const AMode: string = '';
      Level: Integer = 9; FileObj: TBinaryIOBase = nil;
      const AMtime: Int64 = -1);
    constructor CreateFromFile(const Filename: string;
      const AMode: string; Level: Integer = 9; Mtime: Int64 = -1);
    { over a TStream, which stays the caller's }
    constructor CreateFromStream(AStream: TStream; const AMode: string;
      Level: Integer = 9; Mtime: Int64 = -1);
    destructor Destroy; override;
    function PyClass: string; override;
    function Repr: string; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryRead1(Size: Int64; out Data: TByteArray): Boolean; override;
    function Peek(Size: Int64 = 0): TByteArray; override;
    function HasPeek: Boolean; override;
    function ReadLine(Limit: Int64 = -1): TByteArray; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    procedure Flush; override;
    { flush(zlib_mode) }
    procedure FlushMode(ZlibMode: Integer);
    procedure Close; override;
    function Fileno: PtrInt; override;
    procedure Rewind;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function Seekable: Boolean; override;
    function Seek(Offset: Int64; Whence: Integer = 0): Int64; override;
    function Tell: Int64; override;
    { Pascal additions: bytes and texts as they are }
    function ReadBytes(Count: Integer): TByteArray;
    function ReadAllBytes: TByteArray;
    function ReadText: string;
    procedure WriteBytes(const Data: TByteArray);
    procedure WriteText(const S: string);
    procedure SeekFromStart(Offset: Int64);
    { GZ_READ or GZ_WRITE }
    property ModeCode: Integer read FMode;
    property FileObj: TBinaryIOBase read FFileObj;
    { mtime of the header read last, -1 for None }
    property Mtime: Int64 read GetMtime;
  end;

  { _GzipReader }
  TGzipReader = class(TRawIOBase)
  private
    { _PaddedFile: bytes to read again before those of the file }
    FFile: TBinaryIOBase;
    FPad: TByteArray;
    FPadPos: Integer;
    { the decompressor: its z_stream, and what it was given too early }
    FStrm: Pointer;
    FInput, FUnused: TByteArray;
    FEof, FNeedsInput: Boolean;
    FNewMember, FClosed: Boolean;
    FCrc: LongWord;
    FStreamSize, FPos, FSize, FLastMtime: Int64;
    function PadRead(Count: Integer): TByteArray;
    procedure Prepend(const Data: TByteArray);
    function ReadExact(Count: Integer): TByteArray;
    procedure NewDecompressor;
    procedure EndDecompressor;
    function Decompress(const Data: TByteArray; MaxLength: Int64):
      TByteArray;
    procedure ReadEof;
    procedure Rewind;
  protected
    function GetClosed: Boolean; override;
  public
    constructor Create(AFile: TBinaryIOBase);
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

{ open(): a TGzipFile, or for a mode with t a TTextIOWrapper. The result is
  the caller's. Encoding, Errors and Newline are for texts only. }
function GzipOpen(const FileName: string; const Mode: string = 'rb';
  Level: Integer = 9; const Encoding: string = '';
  const Errors: string = ''; const Newline: string = NewlineNone): TIOBase;
{ the same over a file object, which stays open }
function GzipOpen(FileObj: TBinaryIOBase; const Mode: string = 'rb';
  Level: Integer = 9; const Encoding: string = '';
  const Errors: string = ''; const Newline: string = NewlineNone): TIOBase;

{ compress() and decompress() }
function GzipCompressBytes(const Data: TByteArray;
  Level: Integer = 9; Mtime: Int64 = -1): TByteArray;
function GzipDecompressBytes(const Data: TByteArray): TByteArray;
function Crc32Of(const Data: TByteArray): UInt32;

{ python -m gzip with these arguments. The data of the name - goes from
  Input to Output. Gives the exit code; Err gets what goes to stderr. }
function GzipCommand(const Args: array of string; Input, Output:
  TBinaryIOBase; out Err: string): Integer;

implementation

uses
  zlib, StringX, Warnings, ArgParse, TimeX, CompressIO;

type
  PZStream = ^z_stream;
  { reaches the name of a file object }
  TNamedFile = class(TBinaryIOBase);

{ ---- the errors ---- }

const
  { what makes the header of zlib go away }
  RAW_DEFLATE = -15;
  READ_BUFFER_SIZE = 128 * 1024;
  WRITE_BUFFER_SIZE = 4 * DEFAULT_BUFFER_SIZE;
  ENDED_EARLY =
    'Compressed file ended before the end-of-stream marker was reached';
  { the bits of the flags in a header }
  GZIP_FHCRC = 2;
  GZIP_FEXTRA = 4;
  GZIP_FNAME = 8;
  GZIP_FCOMMENT = 16;
  ERRNO_EBADF = 9;

function EBadGzipFile.PyName: string;
begin
  Result := 'BadGzipFile';
end;

function EZlibError.PyName: string;
begin
  Result := 'error';
end;

{ ---- CRC32 (IEEE, table-driven) ---- }

var
  CrcTable: array[0..255] of UInt32;
  CrcTableReady: Boolean = False;

procedure InitCrcTable;
var
  I, J: Integer;
  C: UInt32;
begin
  for I := 0 to 255 do
  begin
    { what eight steps do to each byte, so that each needs one look only }
    C := UInt32(I);
    for J := 0 to 7 do
      if (C and 1) <> 0 then
        { the number of the usual CRC, with its bits in reverse }
        C := $EDB88320 xor (C shr 1)
      else
        C := C shr 1;
    CrcTable[I] := C;
  end;
  CrcTableReady := True;
end;

function Crc32Update(Crc: UInt32; const Data: TByteArray;
  Start, Count: Integer): UInt32;
var
  I: Integer;
begin
  if not CrcTableReady then
    { the table is made at the first use }
    InitCrcTable;
  { all bits are turned at the begin and at the end }
  Result := Crc xor $FFFFFFFF;
  for I := Start to Start + Count - 1 do
    Result := CrcTable[(Result xor UInt32(Data[I])) and $FF] xor
      (Result shr 8);
  Result := Result xor $FFFFFFFF;
end;

function Crc32Of(const Data: TByteArray): UInt32;
begin
  Result := Crc32Update(0, Data, 0, Length(Data));
end;

{ the text of zlib.error for a failed inflate() }
function ZlibErrorText(const Strm: z_stream; Ret: Integer): string;
var
  Reason: string;
begin
  Reason := '';
  { zlib may give a reason itself }
  if Strm.msg <> nil then
    Reason := StrPas(PChar(Strm.msg))
  else
    case Ret of
      Z_BUF_ERROR: Reason := 'incomplete or truncated stream';
      Z_STREAM_ERROR: Reason := 'inconsistent stream state';
      Z_DATA_ERROR: Reason := 'invalid input data';
    end;
  Result := Format('Error %d while decompressing data', [Ret]);
  if Reason <> '' then
    Result := Result + ': ' + Reason;
end;

{ compress() takes the level that zlib chooses, too }
procedure CheckLevel(Level: Integer);
begin
  if (Level < -1) or (Level > 9) then
    { DOWNPORT: raise -> error code }
    raise EZlibError.Create('Bad compression level');
end;

{ the sizes of the pieces in which CPython takes output from zlib. For
  level 0 the output depends on them. }
function BlockSize(Index: Integer): Integer;
const
  KIB: array[0..9] of Integer = (32, 64, 256, 1024, 4096, 8192, 16384,
    16384, 32768, 32768);
begin
  if Index > High(KIB) then
    Index := High(KIB);
  Result := KIB[Index] * 1024;
end;

{ ---- raw deflate/inflate helpers ---- }

function DeflateAll(const Data: TByteArray; Level: Integer;
  WindowBits: Integer): TByteArray;
var
  Strm: z_stream;
  Ret, Block: Integer;
  Old: SizeInt;
begin
  Result := nil;
  FillChar(Strm, SizeOf(Strm), 0);
  { the size of the window also tells which header is written }
  Ret := deflateInit2_(Strm, Level, Z_DEFLATED, WindowBits, 8,
    Z_DEFAULT_STRATEGY, zlibVersion, SizeOf(Strm));
  if Ret <> 0 then
    raise EZlibError.Create(Format(
      'deflateInit failed (%d)', [Ret]));
  try
    { nil would be no right address }
    if Length(Data) > 0 then
    begin
      Strm.next_in := @Data[0];
      Strm.avail_in := Length(Data);
    end;
    { the output is taken in pieces, so its size need not be known }
    Block := 0;
    repeat
      Old := Length(Result);
      SetLength(Result, Old + BlockSize(Block));
      Inc(Block);
      Strm.next_out := @Result[Old];
      Strm.avail_out := Length(Result) - Old;
      Ret := deflate(Strm, Z_FINISH);
      SetLength(Result, Length(Result) - SizeInt(Strm.avail_out));
    { all is written }
    until Ret = Z_STREAM_END;
  finally
    deflateEnd(Strm);
  end;
end;

function InflateRawMember(const Data: TByteArray; Start: Integer;
  out Consumed: Integer; out OutData: TByteArray): Boolean;
{ True when the deflate stream ended; Consumed = input bytes used. }
var
  Strm: z_stream;
  Ret: Integer;
  OutChunk: array[0..16383] of Byte;
  Produced: Integer;
begin
  Result := False;
  Consumed := 0;
  OutData := nil;
  FillChar(Strm, SizeOf(Strm), 0);
  { -15 stands for data without a header }
  Ret := inflateInit2_(Strm, -15, zlibVersion, SizeOf(Strm));
  if Ret <> 0 then
    raise EZlibError.Create(Format(
      'inflateInit failed (%d)', [Ret]));
  try
    if Start < Length(Data) then
    begin
      Strm.next_in := @Data[Start];
      Strm.avail_in := Length(Data) - Start;
    end
    else
    begin
      Strm.next_in := nil;
      Strm.avail_in := 0;
    end;
    { piece by piece, up to the end of the stream }
    while True do
    begin
      Strm.next_out := @OutChunk[0];
      Strm.avail_out := SizeOf(OutChunk);
      Ret := inflate(Strm, Z_NO_FLUSH);
      Produced := SizeOf(OutChunk) - Strm.avail_out;
      if Produced > 0 then
      begin
        SetLength(OutData, Length(OutData) + Produced);
        Move(OutChunk[0], OutData[Length(OutData) - Produced],
          Produced);
      end;
      { more data may follow, so tell how much was used }
      if Ret = Z_STREAM_END then
      begin
        Consumed := Integer(Strm.total_in);
        Exit(True);
      end;
      if Ret = Z_BUF_ERROR then
      begin
        { the data ended too early }
        if Strm.avail_in = 0 then
          Exit(False);
        Continue;
      end;
      if Ret <> Z_OK then
        { DOWNPORT: raise -> error code }
        raise EZlibError.Create(ZlibErrorText(Strm, Ret));
      { nothing in and nothing out, so it will not go on }
      if (Strm.avail_in = 0) and (Produced = 0) then
        Exit(False);
    end;
  finally
    inflateEnd(Strm);
  end;
end;

function Le32At(const Data: TByteArray; Pos: Integer): UInt32;
begin
  { the lowest byte comes first }
  Result := UInt32(Data[Pos]) or
    (UInt32(Data[Pos + 1]) shl 8) or
    (UInt32(Data[Pos + 2]) shl 16) or
    (UInt32(Data[Pos + 3]) shl 24);
end;

procedure AppendBytes(var Dest: TByteArray; const Src: TByteArray);
var
  Old: SizeInt;
begin
  if Src = nil then
    Exit;
  Old := Length(Dest);
  SetLength(Dest, Old + Length(Src));
  Move(Src[0], Dest[Old], Length(Src));
end;

procedure AppendByte(var Dest: TByteArray; B: Byte);
begin
  SetLength(Dest, Length(Dest) + 1);
  Dest[High(Dest)] := B;
end;

procedure AppendLe32(var Dest: TByteArray; V: UInt32);
begin
  AppendByte(Dest, Byte(V and $FF));
  AppendByte(Dest, Byte((V shr 8) and $FF));
  AppendByte(Dest, Byte((V shr 16) and $FF));
  AppendByte(Dest, Byte((V shr 24) and $FF));
end;

{ the ten bytes of a header without a name }
function SimpleHeader(Level: Integer; Mtime: Int64): TByteArray;
begin
  { the two bytes that begin each gzip file }
  Result := [$1F, $8B, 8, 0];
  { no time given, so take the time now }
  if Mtime < 0 then
    Mtime := Trunc(TimeX.PyTime);
  AppendLe32(Result, UInt32(Mtime and $FFFFFFFF));
  { a hint for the reader: best, fastest or neither }
  if Level = 9 then
    AppendByte(Result, 2)
  else if Level = 1 then
    AppendByte(Result, 4)
  else
    AppendByte(Result, 0);
  { the system is not known }
  AppendByte(Result, $FF);
end;

{ ---- whole-string compress/decompress ---- }

function GzipCompressBytes(const Data: TByteArray;
  Level: Integer; Mtime: Int64): TByteArray;
var
  Compressed: TByteArray;
begin
  CheckLevel(Level);
  { 31 stands for data with a gzip header }
  if Mtime = 0 then
  begin
    { CPython delegates mtime=0 to libz's gzip wrapper }
    Result := DeflateAll(Data, Level, 31);
    Exit;
  end;
  Result := SimpleHeader(Level, Mtime);
  Compressed := DeflateAll(Data, Level, -15);
  AppendBytes(Result, Compressed);
  { the check and the size follow the data }
  AppendLe32(Result, Crc32Of(Data));
  AppendLe32(Result, UInt32(Length(Data) and $FFFFFFFF));
end;

function GzipDecompressBytes(const Data: TByteArray): TByteArray;
var
  Pos, FLG, XLen, Consumed: Integer;
  MemberData: TByteArray;
  StoredCrc, StoredSize: UInt32;

  procedure NeedBytes(N: Integer);
  begin
    if Pos + N > Length(Data) then
      raise EPyEOFError.Create(ENDED_EARLY);
  end;

begin
  { several members may follow each other }
  Result := nil;
  Pos := 0;
  while Pos < Length(Data) do
  begin
    { not enough even for the first two bytes }
    if Length(Data) - Pos < 2 then
      raise EBadGzipFile.Create(Format(
        'Not a gzipped file (%s)', [StringX.PythonReprBytes(PyIO.BytesToRaw(
          Copy(Data, Pos, Length(Data) - Pos)))]));
    if (Data[Pos] <> $1F) or (Data[Pos + 1] <> $8B) then
      raise EBadGzipFile.Create(Format(
        'Not a gzipped file (%s)', [StringX.PythonReprBytes(PyIO.BytesToRaw(
          Copy(Data, Pos, 2)))]));
    NeedBytes(10);
    if Data[Pos + 2] <> 8 then
      raise EBadGzipFile.Create('Unknown compression method');
    { the flags tell which parts the header has }
    FLG := Data[Pos + 3];
    Pos := Pos + 10;
    { extra data with its own length }
    if (FLG and 4) <> 0 then
    begin
      NeedBytes(2);
      XLen := Integer(Data[Pos]) or (Integer(Data[Pos + 1]) shl 8);
      Pos := Pos + 2;
      if Pos + XLen > Length(Data) then
        raise EPyEOFError.Create(ENDED_EARLY);
      Pos := Pos + XLen;
    end;
    { the name of the file, up to a zero byte }
    if (FLG and 8) <> 0 then
    begin
      while True do
      begin
        NeedBytes(1);
        if Data[Pos] = 0 then
        begin
          Inc(Pos);
          Break;
        end;
        Inc(Pos);
      end;
    end;
    { a remark, up to a zero byte }
    if (FLG and 16) <> 0 then
    begin
      while True do
      begin
        NeedBytes(1);
        if Data[Pos] = 0 then
        begin
          Inc(Pos);
          Break;
        end;
        Inc(Pos);
      end;
    end;
    { a check of the header itself }
    if (FLG and 2) <> 0 then
    begin
      NeedBytes(2);
      Pos := Pos + 2;
    end;
    { FHCRC: gzip.decompress reads and discards the 16-bit header
      CRC (_read_gzip_header), so it is not verified here either. }
    if not InflateRawMember(Data, Pos, Consumed, MemberData) then
      raise EPyEOFError.Create(ENDED_EARLY);
    Pos := Pos + Consumed;
    { the check and the size }
    NeedBytes(8);
    StoredCrc := Le32At(Data, Pos);
    StoredSize := Le32At(Data, Pos + 4);
    Pos := Pos + 8;
    { the data is damaged }
    if Crc32Of(MemberData) <> StoredCrc then
      raise EBadGzipFile.Create('CRC check failed');
    if UInt32(Length(MemberData) and $FFFFFFFF) <> StoredSize then
      raise EBadGzipFile.Create(
        'Incorrect length of data produced');
    AppendBytes(Result, MemberData);
    MemberData := nil;
    { data = do.unused_data[8:].lstrip(b"\x00") }
    while (Pos < Length(Data)) and (Data[Pos] = 0) do
      Inc(Pos);
  end;
end;

{ ---- _GzipReader ---- }

constructor TGzipReader.Create(AFile: TBinaryIOBase);
begin
  inherited Create;
  FFile := AFile;
  FPadPos := -1;
  FSize := -1;
  FLastMtime := -1;
  { Set flag indicating start of a new member }
  FNewMember := True;
  NewDecompressor;
end;

destructor TGzipReader.Destroy;
begin
  EndDecompressor;
  inherited Destroy;
end;

procedure TGzipReader.EndDecompressor;
begin
  if FStrm = nil then
    Exit;
  inflateEnd(PZStream(FStrm)^);
  FreeMem(FStrm);
  FStrm := nil;
end;

procedure TGzipReader.NewDecompressor;
var
  Ret: Integer;
begin
  EndDecompressor;
  FStrm := AllocMem(SizeOf(z_stream));
  Ret := inflateInit2_(PZStream(FStrm)^, RAW_DEFLATE, zlibVersion,
    SizeOf(z_stream));
  if Ret <> Z_OK then
  begin
    FreeMem(FStrm);
    FStrm := nil;
    { DOWNPORT: raise -> error code }
    raise EZlibError.CreateFmt(
      'Error %d while creating decompression object', [Ret]);
  end;
  FEof := False;
  FNeedsInput := True;
  FInput := nil;
  FUnused := nil;
end;

{ decompress() of zlib._ZlibDecompressor }
function TGzipReader.Decompress(const Data: TByteArray; MaxLength: Int64):
  TByteArray;
var
  Strm: PZStream;
  Ret: Integer;
  Used, Size: Int64;
begin
  Result := nil;
  Strm := PZStream(FStrm);
  { what the last call did not use comes first }
  AppendBytes(FInput, Data);
  Strm^.next_in := nil;
  if FInput <> nil then
    Strm^.next_in := @FInput[0];
  Strm^.avail_in := Length(FInput);
  Used := 0;
  Ret := Z_OK;
  repeat
    if Used = Length(Result) then
    begin
      Size := 2 * Used + 16384;
      if Size > MaxLength then
        Size := MaxLength;
      { all that was asked for is there }
      if Size = Used then
        Break;
      SetLength(Result, Size);
    end;
    Strm^.next_out := @Result[Used];
    Strm^.avail_out := Length(Result) - Used;
    Ret := inflate(Strm^, Z_SYNC_FLUSH);
    Used := Length(Result) - Int64(Strm^.avail_out);
    { a lack of input or of room is no error }
    if (Ret <> Z_OK) and (Ret <> Z_BUF_ERROR) and (Ret <> Z_STREAM_END) then
      { DOWNPORT: raise -> error code }
      raise EZlibError.Create(ZlibErrorText(Strm^, Ret));
    { with room left there is no more output for this input }
  until (Ret = Z_STREAM_END) or (Strm^.avail_out > 0);
  SetLength(Result, Used);
  FEof := Ret = Z_STREAM_END;
  FInput := Copy(FInput, Length(FInput) - Int64(Strm^.avail_in),
    Strm^.avail_in);
  if FEof then
  begin
    FUnused := FInput;
    FInput := nil;
  end;
  { the output may be full although all input is used }
  FNeedsInput := not FEof and (FInput = nil) and (Used < MaxLength);
end;

{ read() of _PaddedFile }
function TGzipReader.PadRead(Count: Integer): TByteArray;
begin
  if FPadPos < 0 then
    Exit(FFile.Read(Count));
  Result := Copy(FPad, FPadPos, Count);
  if FPadPos + Count <= Length(FPad) then
    Inc(FPadPos, Count)
  else
  begin
    FPadPos := -1;
    AppendBytes(Result, FFile.Read(Count - Length(Result)));
  end;
end;

procedure TGzipReader.Prepend(const Data: TByteArray);
begin
  { else data was read since the last call, and it is still there }
  if FPadPos >= 0 then
    Dec(FPadPos, Length(Data))
  else
  begin
    FPad := Data;
    FPadPos := 0;
  end;
end;

{ Read exactly Count bytes; the file may be unbuffered, i.e. return short
  reads }
function TGzipReader.ReadExact(Count: Integer): TByteArray;
var
  Part: TByteArray;
begin
  Result := PadRead(Count);
  while Length(Result) < Count do
  begin
    Part := PadRead(Count - Length(Result));
    if Part = nil then
      { DOWNPORT: raise -> error code }
      raise EPyEOFError.Create(ENDED_EARLY);
    AppendBytes(Result, Part);
  end;
end;

type
  { fp of _read_gzip_header }
  TReadBytes = function(Count: Integer): TByteArray of object;

{ Read a gzip header and progress to its end. False without one, at the end
  of the file. }
function ReadHeader(Read, ReadExact: TReadBytes; out Mtime: Int64): Boolean;
var
  Magic, Head: TByteArray;
  Flag: Integer;

  procedure SkipText;
  var
    C: TByteArray;
  begin
    repeat
      C := Read(1);
    until (C = nil) or (C[0] = 0);
  end;

begin
  Magic := Read(2);
  if Magic = nil then
    Exit(False);
  if (Length(Magic) < 2) or (Magic[0] <> $1F) or (Magic[1] <> $8B) then
    { DOWNPORT: raise -> error code }
    raise EBadGzipFile.Create('Not a gzipped file (' +
      StringX.PythonReprBytes(PyIO.BytesToRaw(Magic)) + ')');
  Head := ReadExact(8);
  if Head[0] <> 8 then
    { DOWNPORT: raise -> error code }
    raise EBadGzipFile.Create('Unknown compression method');
  Flag := Head[1];
  Mtime := Le32At(Head, 2);
  if Flag and GZIP_FEXTRA <> 0 then
  begin
    { Read & discard the extra field, if present }
    Head := ReadExact(2);
    ReadExact(Head[0] or (Integer(Head[1]) shl 8));
  end;
  { Read and discard a null-terminated string containing the filename }
  if Flag and GZIP_FNAME <> 0 then
    SkipText;
  { Read and discard a null-terminated string containing a comment }
  if Flag and GZIP_FCOMMENT <> 0 then
    SkipText;
  { Read & discard the 16-bit header CRC }
  if Flag and GZIP_FHCRC <> 0 then
    ReadExact(2);
  Result := True;
end;

function TGzipReader.TryRead(Size: Int64; out Data: TByteArray): Boolean;
var
  Buf: TByteArray;
begin
  if Size < 0 then
    Exit(TryReadAll(Data));
  Result := True;
  Data := nil;
  if Size = 0 then
    Exit;
  { For certain input data, a single call to Decompress may not return any
    data. In this case, retry until we get some data or reach EOF. }
  repeat
    if FEof then
    begin
      { Ending case: we've come to the end of a member in the file, so
        finish up this member, and read a new gzip header. }
      ReadEof;
      FNewMember := True;
      NewDecompressor;
    end;
    if FNewMember then
    begin
      { jump to the next member, if there is one }
      FCrc := 0;
      FStreamSize := 0;
      if not ReadHeader(@PadRead, @ReadExact, FLastMtime) then
      begin
        FSize := FPos;
        Exit;
      end;
      FNewMember := False;
    end;

    { Read a chunk of data from the file }
    Buf := nil;
    if FNeedsInput then
    begin
      Buf := PadRead(READ_BUFFER_SIZE);
      Data := Decompress(Buf, Size);
      if (Data = nil) and (Buf = nil) and not FEof then
        { DOWNPORT: raise -> error code }
        raise EPyEOFError.Create(ENDED_EARLY);
    end
    else
      Data := Decompress(nil, Size);

    { Prepend the already read bytes to the file so they can be seen by
      ReadEof and ReadHeader }
    if FUnused <> nil then
      Prepend(FUnused);
  until Data <> nil;
  FCrc := Crc32Update(FCrc, Data, 0, Length(Data));
  Inc(FStreamSize, Length(Data));
  Inc(FPos, Length(Data));
end;

function TGzipReader.TryReadAll(out Data: TByteArray): Boolean;
var
  Part: TByteArray;
begin
  Result := True;
  Data := nil;
  repeat
    TryRead(High(Int64) div 4, Part);
    AppendBytes(Data, Part);
  until Part = nil;
end;

function TGzipReader.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
var
  Data: TByteArray;
begin
  TryRead(Count, Data);
  Result := Length(Data);
  if Result > 0 then
    Move(Data[0], Buf^, Result);
end;

{ hex() }
function HexOf(V: LongWord): string;
begin
  Result := '0x' + LowerCase(Format('%x', [Int64(V)]));
end;

{ We've read to the end of the file. We check that the computed CRC and size
  of the uncompressed data matches the stored values. Note that the size
  stored is the true file size mod 2**32. }
procedure TGzipReader.ReadEof;
var
  Tail, C: TByteArray;
begin
  Tail := ReadExact(8);
  if Le32At(Tail, 0) <> FCrc then
    { DOWNPORT: raise -> error code }
    raise EBadGzipFile.CreateFmt('CRC check failed %s != %s',
      [HexOf(Le32At(Tail, 0)), HexOf(FCrc)]);
  if Le32At(Tail, 4) <> FStreamSize and $FFFFFFFF then
    { DOWNPORT: raise -> error code }
    raise EBadGzipFile.Create('Incorrect length of data produced');
  { Gzip files can be padded with zeroes and still have archives. Consume
    all zero bytes and set the file position to the first non-zero byte.
    See http://www.gzip.org/#faq8 }
  repeat
    C := PadRead(1);
  until (C = nil) or (C[0] <> 0);
  if C <> nil then
    Prepend(C);
end;

procedure TGzipReader.Rewind;
begin
  FFile.Seek(0);
  FPad := nil;
  FPadPos := -1;
  FPos := 0;
  NewDecompressor;
  FNewMember := True;
end;

function TGzipReader.Seek(Offset: Int64; Whence: Integer): Int64;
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
    { DOWNPORT: raise -> error code }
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

function TGzipReader.Tell: Int64;
begin
  Result := FPos;
end;

function TGzipReader.Readable: Boolean;
begin
  Result := True;
end;

{ Allows fast-forwarding even in unseekable streams }
function TGzipReader.Seekable: Boolean;
begin
  Result := True;
end;

function TGzipReader.GetClosed: Boolean;
begin
  Result := FClosed;
end;

procedure TGzipReader.Close;
begin
  FClosed := True;
  EndDecompressor;
end;

{ ---- GzipFile ---- }

type
  { _WriteBufferStream: passes what a BufferedWriter flushes to its
    GzipFile }
  TGzipWriter = class(TRawIOBase)
  private
    FOwner: TGzipFile;
  public
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Seekable: Boolean; override;
    function Writable: Boolean; override;
  end;

function TGzipWriter.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
begin
  { _write_raw }
  if Count > 0 then
  begin
    FOwner.Deflate(Buf, Count, Z_NO_FLUSH);
    Inc(FOwner.FSize, Count);
    FOwner.FCrc := crc32(FOwner.FCrc, Pointer(Buf), Count);
    Inc(FOwner.FOffset, Count);
  end;
  Result := Count;
end;

function TGzipWriter.Seekable: Boolean;
begin
  Result := False;
end;

function TGzipWriter.Writable: Boolean;
begin
  Result := True;
end;

{ the name of a file object, '' if it has none or a number }
function NameOfFile(F: TBinaryIOBase): string;
var
  Shown: string;
begin
  if not TNamedFile(F).TryName(Result, Shown) or (Shown = '') or
    (Shown[1] in ['0'..'9', '-']) then
    Result := '';
end;

constructor TGzipFile.Create(const FileName, AMode: string; Level: Integer;
  FileObj: TBinaryIOBase; const AMtime: Int64);
begin
  inherited Create;
  Init(FileName, AMode, Level, FileObj, AMtime);
end;

constructor TGzipFile.CreateFromFile(const Filename, AMode: string;
  Level: Integer; Mtime: Int64);
begin
  Create(Filename, AMode, Level, nil, Mtime);
end;

constructor TGzipFile.CreateFromStream(AStream: TStream;
  const AMode: string; Level: Integer; Mtime: Int64);
begin
  inherited Create;
  FMyFileObj := TStreamRawIO.Create(AStream);
  Init(GzipNoName, AMode, Level, FMyFileObj, Mtime);
end;

procedure TGzipFile.Init(const AName: string; AMode: string;
  ALevel: Integer; AFileObj: TBinaryIOBase; const AMtime: Int64);
var
  Asked: string;
  Raw: TGzipWriter;
begin
  if (Pos('t', AMode) > 0) or (Pos('U', AMode) > 0) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Invalid mode: ' +
      StringX.PythonReprStr(AMode));
  if (AMode <> '') and (Pos('b', AMode) = 0) then
    AMode := AMode + 'b';
  try
    Asked := AMode;
    if AFileObj = nil then
    begin
      if AMode = '' then
        FMyFileObj := PyIO.OpenBinary(AName, 'rb')
      else
        FMyFileObj := PyIO.OpenBinary(AName, AMode);
      AFileObj := FMyFileObj;
    end;
    if AName <> GzipNoName then
      FName := AName
    else
      FName := NameOfFile(AFileObj);
    if AMode = '' then
    begin
      AMode := 'rb';
      if AFileObj.HasMode then
        AMode := AFileObj.Mode;
    end;
    FLevel := ALevel;
    FMtime := AMtime;
    if AMode[1] = 'r' then
    begin
      FMode := GZ_READ;
      FReader := TGzipReader.Create(AFileObj);
      FBuffer := TBufferedReader.Create(FReader);
    end
    else if AMode[1] in ['w', 'a', 'x'] then
    begin
      if Asked = '' then
        Warnings.Warn('GzipFile was opened for writing, but this will ' +
          'change in future Python releases.  Specify the mode argument ' +
          'for opening it for writing.', EFutureWarning);
      FMode := GZ_WRITE;
      InitWrite;
      Raw := TGzipWriter.Create;
      Raw.FOwner := Self;
      FBuffer := TBufferedWriter.Create(Raw, WRITE_BUFFER_SIZE);
    end
    else
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('Invalid mode: ' +
        StringX.PythonReprStr(AMode));
    FFileObj := AFileObj;
    if FMode = GZ_WRITE then
      WriteHeader;
  except
    { e.g. a read-only file }
    DropFiles;
    raise;
  end;
end;

procedure TGzipFile.InitWrite;
begin
  { -1 is the level that zlib chooses }
  if (FLevel < -1) or (FLevel > 9) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Invalid initialization option');
  FStrm := AllocMem(SizeOf(z_stream));
  if deflateInit2_(PZStream(FStrm)^, FLevel, Z_DEFLATED, RAW_DEFLATE, 8,
    Z_DEFAULT_STRATEGY, zlibVersion, SizeOf(z_stream)) <> Z_OK then
  begin
    FreeMem(FStrm);
    FStrm := nil;
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Invalid initialization option');
  end;
end;

destructor TGzipFile.Destroy;
begin
  { frees the raw stream, too }
  FBuffer.Free;
  if FStrm <> nil then
  begin
    deflateEnd(PZStream(FStrm)^);
    FreeMem(FStrm);
  end;
  FMyFileObj.Free;
  inherited Destroy;
end;

{ os.path.basename(name), without .gz, in Latin-1. RFC 1952 requires the
  FNAME field to be Latin-1: '' for a name that cannot be represented that
  way. }
function HeaderName(const Name: string): RawByteString;
var
  Wide: UnicodeString;
  I: Integer;
begin
  I := Length(Name);
  while (I > 0) and not (Name[I] in
    ['/' {$IFDEF WINDOWS}, '\', ':'{$ENDIF}]) do
    Dec(I);
  Wide := UTF8Decode(Copy(Name, I + 1, MaxInt));
  { a name that is not UTF-8 }
  if UTF8Encode(Wide) <> Copy(Name, I + 1, MaxInt) then
    Exit('');
  Result := '';
  for I := 1 to Length(Wide) do
  begin
    if Ord(Wide[I]) > 255 then
      Exit('');
    Result := Result + AnsiChar(Ord(Wide[I]));
  end;
  if Copy(Result, Length(Result) - 2, 3) = '.gz' then
    SetLength(Result, Length(Result) - 3);
end;

procedure TGzipFile.WriteHeader;
var
  Head: TByteArray;
  Short: RawByteString;
begin
  Head := SimpleHeader(FLevel, FMtime);
  Short := HeaderName(FName);
  if Short <> '' then
  begin
    Head[3] := GZIP_FNAME;
    AppendBytes(Head, PyIO.BytesOf(Short + #0));
  end;
  WriteRaw(Head);
end;

procedure TGzipFile.WriteRaw(const Data: TByteArray);
begin
  FFileObj.Write(Data);
end;

procedure TGzipFile.Deflate(Buf: PByte; Count: SizeInt; ZFlush: Integer);
const
  WHAT: array[Boolean] of string = ('compressing data', 'flushing');
var
  Strm: PZStream;
  Chunk: TByteArray;
  Ret, Block: Integer;
begin
  Strm := PZStream(FStrm);
  Strm^.next_in := Pointer(Buf);
  Strm^.avail_in := Count;
  Block := 0;
  repeat
    Chunk := nil;
    SetLength(Chunk, BlockSize(Block));
    Inc(Block);
    Strm^.next_out := @Chunk[0];
    Strm^.avail_out := Length(Chunk);
    { fully named, as this method has the same name }
    Ret := zlib.deflate(Strm^, ZFlush);
    if Ret = Z_STREAM_ERROR then
      { DOWNPORT: raise -> error code }
      raise EZlibError.CreateFmt('Error %d while %s: %s', [Ret,
        WHAT[ZFlush <> Z_NO_FLUSH], 'inconsistent stream state']);
    SetLength(Chunk, Length(Chunk) - Integer(Strm^.avail_out));
    if Chunk <> nil then
      WriteRaw(Chunk);
  { a full piece of output: there may be more }
  until Strm^.avail_out > 0;
  { from here on each call is an error }
  if ZFlush = Z_FINISH then
    deflateEnd(Strm^);
end;

procedure TGzipFile.DropFiles;
begin
  FFileObj := nil;
  if FMyFileObj <> nil then
    FMyFileObj.Close;
end;

function TGzipFile.GetClosed: Boolean;
begin
  Result := FFileObj = nil;
end;

function TGzipFile.TryName(out AName, ARepr: string): Boolean;
begin
  AName := FName;
  ARepr := StringX.PythonReprStr(FName);
  Result := True;
end;

function TGzipFile.PyClass: string;
begin
  Result := 'gzip.GzipFile';
end;

{ without the addresses that Python shows }
function TGzipFile.Repr: string;
var
  S: string;
begin
  S := 'None';
  if FFileObj <> nil then
    S := FFileObj.Repr;
  Result := '<gzip ' + Copy(S, 2, Length(S) - 2) + '>';
end;

function TGzipFile.GetMtime: Int64;
begin
  if FReader = nil then
    { DOWNPORT: raise -> error code }
    raise EPyAttributeError.Create('''_WriteBufferStream'' object has ' +
      'no attribute ''_last_mtime''');
  Result := FReader.FLastMtime;
end;

procedure TGzipFile.CheckNotClosed;
begin
  if FFileObj = nil then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('I/O operation on closed file');
end;

{ for What(), which needs this mode }
procedure TGzipFile.NeedMode(AMode: Integer; const What: string);
begin
  CheckNotClosed;
  if FMode = AMode then
    Exit;
  if AMode = GZ_WRITE then
    { DOWNPORT: raise -> error code }
    raise EPyOSError.CreateErrno(ERRNO_EBADF, What +
      '() on read-only GzipFile object');
  { DOWNPORT: raise -> error code }
  raise EPyOSError.CreateErrno(ERRNO_EBADF, What +
    '() on write-only GzipFile object');
end;

function TGzipFile.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
begin
  NeedMode(GZ_WRITE, 'write');
  Result := FBuffer.WriteBuf(Buf, Count);
end;

function TGzipFile.TryRead(Size: Int64; out Data: TByteArray): Boolean;
begin
  NeedMode(GZ_READ, 'read');
  Result := FBuffer.TryRead(Size, Data);
end;

function TGzipFile.TryRead1(Size: Int64; out Data: TByteArray): Boolean;
begin
  NeedMode(GZ_READ, 'read1');
  if Size < 0 then
    Size := DEFAULT_BUFFER_SIZE;
  Result := FBuffer.TryRead1(Size, Data);
end;

function TGzipFile.Peek(Size: Int64): TByteArray;
begin
  NeedMode(GZ_READ, 'peek');
  Result := FBuffer.Peek(Size);
end;

function TGzipFile.HasPeek: Boolean;
begin
  Result := True;
end;

function TGzipFile.ReadLine(Limit: Int64): TByteArray;
begin
  CheckNotClosed;
  Result := FBuffer.ReadLine(Limit);
end;

procedure TGzipFile.Close;
var
  Tail: TByteArray;
begin
  if FFileObj = nil then
    Exit;
  try
    if FMode = GZ_WRITE then
    begin
      FBuffer.Flush;
      Deflate(nil, 0, Z_FINISH);
      Tail := nil;
      AppendLe32(Tail, FCrc);
      { the size may exceed 2 GiB, or even 4 GiB }
      AppendLe32(Tail, FSize and $FFFFFFFF);
      WriteRaw(Tail);
    end
    else
      FBuffer.Close;
  finally
    DropFiles;
  end;
end;

procedure TGzipFile.Flush;
begin
  FlushMode(Z_SYNC_FLUSH);
end;

procedure TGzipFile.FlushMode(ZlibMode: Integer);
begin
  CheckNotClosed;
  if FMode <> GZ_WRITE then
    Exit;
  FBuffer.Flush;
  { Ensure the compressor's buffer is flushed }
  if ZlibMode <> Z_NO_FLUSH then
    Deflate(nil, 0, ZlibMode);
  FFileObj.Flush;
end;

function TGzipFile.Fileno: PtrInt;
begin
  if FFileObj = nil then
    { DOWNPORT: raise -> error code }
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''fileno''');
  Result := FFileObj.Fileno;
end;

{ Return the uncompressed stream file position indicator to the beginning of
  the file }
procedure TGzipFile.Rewind;
begin
  if FMode <> GZ_READ then
    { DOWNPORT: raise -> error code }
    raise EPyOSError.Create('Can''t rewind in write mode');
  FBuffer.Seek(0);
end;

function TGzipFile.Readable: Boolean;
begin
  Result := FMode = GZ_READ;
end;

function TGzipFile.Writable: Boolean;
begin
  Result := FMode = GZ_WRITE;
end;

function TGzipFile.Seekable: Boolean;
begin
  Result := True;
end;

function TGzipFile.Seek(Offset: Int64; Whence: Integer): Int64;
var
  Zeros: TByteArray;
  Count: Int64;
begin
  CheckNotClosed;
  if FMode = GZ_READ then
    Exit(FBuffer.Seek(Offset, Whence));
  { Flush buffer to ensure validity of the offset }
  FBuffer.Flush;
  if Whence = SEEK_CUR then
    Inc(Offset, FOffset)
  else if Whence <> SEEK_SET then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Seek from end not supported');
  if Offset < FOffset then
    { DOWNPORT: raise -> error code }
    raise EPyOSError.Create('Negative seek in write mode');
  { zeros up to there }
  Count := Offset - FOffset;
  Zeros := nil;
  SetLength(Zeros, WRITE_BUFFER_SIZE);
  while Count >= WRITE_BUFFER_SIZE do
  begin
    Write(Zeros);
    Dec(Count, WRITE_BUFFER_SIZE);
  end;
  SetLength(Zeros, Count);
  Write(Zeros);
  Result := FOffset;
end;

function TGzipFile.Tell: Int64;
begin
  CheckNotClosed;
  FBuffer.Flush;
  Result := Seek(0, SEEK_CUR);
end;

function TGzipFile.ReadBytes(Count: Integer): TByteArray;
begin
  Result := Read(Count);
end;

function TGzipFile.ReadAllBytes: TByteArray;
begin
  Result := Read;
end;

function TGzipFile.ReadText: string;
begin
  Result := PyIO.BytesToRaw(Read);
end;

procedure TGzipFile.WriteBytes(const Data: TByteArray);
begin
  Write(Data);
end;

procedure TGzipFile.WriteText(const S: string);
begin
  Write(PyIO.BytesOf(S));
end;

procedure TGzipFile.SeekFromStart(Offset: Int64);
begin
  Seek(Offset);
end;

{ ---- open ---- }

function GzipOpen(const FileName, Mode: string; Level: Integer;
  const Encoding, Errors, Newline: string): TIOBase;
begin
  CompressIO.CheckOpenArguments(Mode, Encoding, Errors, Newline);
  Result := CompressIO.WrapText(TGzipFile.Create(FileName,
    CompressIO.BinaryMode(Mode), Level), Mode, Encoding, Errors, Newline);
end;

function GzipOpen(FileObj: TBinaryIOBase; const Mode: string;
  Level: Integer; const Encoding, Errors, Newline: string): TIOBase;
begin
  CompressIO.CheckOpenArguments(Mode, Encoding, Errors, Newline);
  Result := CompressIO.WrapText(TGzipFile.Create(GzipNoName,
    CompressIO.BinaryMode(Mode), Level, FileObj), Mode, Encoding, Errors,
    Newline);
end;

{ ---- the command line ---- }

function GzipCommand(const Args: array of string; Input, Output:
  TBinaryIOBase; out Err: string): Integer;
const
  LEVELS: array[1..3] of Integer = (6, 1, 9);
var
  Parser: TArgumentParser;
  Group: TMutuallyExclusiveGroup;
  Options: TParsedArguments;
  A: TArgument;
  List: TStringArray;
  Source, Target: TBinaryIOBase;
  Chunk: TByteArray;
  Item: string;
  I, Level: Integer;
  Back: Boolean;
begin
  Err := '';
  List := nil;
  SetLength(List, Length(Args));
  for I := 0 to High(Args) do
    List[I] := Args[I];
  Options := nil;
  Parser := TArgumentParser.Create('gzip.py');
  try
    Parser.Description := 'A simple command line interface for the gzip ' +
      'module: act like gzip, but do not delete the input file.';
    Group := Parser.AddMutuallyExclusiveGroup;
    A := Group.AddArgument('--fast');
    A.Action := aaStoreTrue;
    A.HelpText := 'compress faster';
    A := Group.AddArgument('--best');
    A.Action := aaStoreTrue;
    A.HelpText := 'compress better';
    A := Group.AddArgument(['-d', '--decompress']);
    A.Action := aaStoreTrue;
    A.HelpText := 'act like gunzip instead of gzip';
    A := Parser.AddArgument('args');
    A.Nargs := anZeroOrMore;
    A.Metavar := 'file';
    Options := Parser.ParseArgs(List);
    { neither option: the tradeoff between both }
    I := 1;
    if Options.GetBoolean('fast') then
      I := 2
    else if Options.GetBoolean('best') then
      I := 3;
    Level := LEVELS[I];
    Back := Options.GetBoolean('decompress');
    List := Options.GetList('args');
  finally
    Options.Free;
    Parser.Free;
  end;
  if List = nil then
    List := ['-'];

  for Item in List do
  begin
    Source := nil;
    Target := nil;
    try
      if Item = '-' then
      begin
        if Back then
          Source := TGzipFile.Create('', 'rb', 9, Input)
        else
          Target := TGzipFile.Create('', 'wb', Level, Output);
      end
      else if Back then
      begin
        if Copy(Item, Length(Item) - 2, 3) <> '.gz' then
        begin
          Err := 'filename doesn''t end in .gz: ' +
            StringX.PythonReprStr(Item) + #10;
          Exit(1);
        end;
        Source := TGzipFile.Create(Item, 'rb');
        Target := PyIO.OpenBinary(Copy(Item, 1, Length(Item) - 3), 'wb');
      end
      else
      begin
        Source := PyIO.OpenBinary(Item, 'rb');
        { the level counts for - only, as in Python }
        Target := TGzipFile.Create(Item + '.gz', 'wb');
      end;
      repeat
        if Source = nil then
          Chunk := Input.Read(READ_BUFFER_SIZE)
        else
          Chunk := Source.Read(READ_BUFFER_SIZE);
        if Chunk = nil then
          Break;
        if Target = nil then
          Output.Write(Chunk)
        else
          Target.Write(Chunk);
      until False;
      { the streams of the caller stay open }
      if Target <> nil then
        Target.Close;
      if Source <> nil then
        Source.Close;
    finally
      Target.Free;
      Source.Free;
    end;
  end;
  Result := 0;
end;

end.
