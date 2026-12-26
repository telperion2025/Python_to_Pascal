unit WaveX;

{ WaveX - Pascal port of Python's wave module.
  Ported from CPython 3.12 Lib/wave.py: _Chunk (RIFF chunk
  reader with alignment), Wave_read (fmt/data chunk state
  machine incl. WAVE_FORMAT_EXTENSIBLE PCM validation),
  and Wave_write (header emission, writeframesraw/
  writeframes, header patching on close) transliterate the
  CPython logic and error messages. Subchunks are read through
  the RIFF chunk, as in CPython, so the RIFF size bounds them and
  seeks past it raise RuntimeError. Checked against 2200 goldens
  recorded from CPython 3.12.13 (src/wave_goldens.py): reader logs
  over random chunk layouts and writer logs over scripted calls.

  Deviations and Pascal adaptations (documented):
  - Classes operate on a TStream (not owned) or a filename
    (owned; the stream is freed on Close), instead of
    CPython's file-or-path duality.
  - CPython's exceptions map to EWaveError (wave.Error) and its
    subclasses EWaveEOFError (EOFError), EWaveRuntimeError
    (RuntimeError from _Chunk.seek), EWaveValueError (ValueError,
    closed chunk), EWaveOSError (OSError, unseekable chunk) and
    EWaveAttributeError (AttributeError: Wave_write's comptype and
    compname are unset until setcomptype()/setparams()).
  - Little-endian hosts are assumed (no big-endian sample
    byteswapping on read/write, which only matters on
    big-endian machines; _convert is always None in 3.12).
  - Header patching requires a seekable stream; CPython
    would fail later on a non-seekable file, we raise
    EWaveError('file is not seekable') at patch time.
  - RIFF sizes are 32-bit (struct '<L' semantics): outputs
    over 4 GiB wrap, as in CPython.
  - wave.open() mode dispatch becomes OpenWavReadFile /
    OpenWavWriteFile filename constructors' companions. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EWaveError = class(Exception);
  EWaveEOFError = class(EWaveError);
  EWaveRuntimeError = class(EWaveError);
  EWaveValueError = class(EWaveError);
  EWaveOSError = class(EWaveError);
  EWaveAttributeError = class(EWaveError);

  TWavParams = record
    NChannels: Integer;
    SampWidth: Integer;
    FrameRate: Integer;
    NFrames: Int64;
    CompType: string;
    CompName: string;
  end;

  TWavRead = class
  private
    FStream: TStream;
    FOwnedStream: TStream;
    FClosed: Boolean;
    FNChannels: Integer;
    FSampWidth: Integer;
    FFrameRate: Integer;
    FNFrames: Int64;
    FCompType: string;
    FCompName: string;
    FFrameSize: Integer;
    FSoundPos: Int64;
    FDataSeekNeeded: Boolean;
    FDataChunk: TObject;
    FRiffChunk: TObject;
    FfmtRead: Boolean;
    procedure InitFromStream;
    procedure ReadFmtChunk(Chunk: TObject);
  public
    constructor Create(Stream: TStream);
    constructor CreateFromFile(const FileName: string);
    destructor Destroy; override;
    procedure Close;
    function GetNChannels: Integer;
    function GetSampWidth: Integer;
    function GetFrameRate: Integer;
    function GetNFrames: Int64;
    function GetCompType: string;
    function GetCompName: string;
    function GetParams: TWavParams;
    function GetMarkers: Boolean;
    function GetMark(Id: Integer): Integer;
    function ReadFrames(NFrames: Int64): TByteArray;
    procedure Rewind;
    procedure SetPos(Pos: Int64);
    function Tell: Int64;
  end;

  TWavWrite = class
  private
    FStream: TStream;
    FOwnedStream: TStream;
    FClosed: Boolean;
    FNChannels: Integer;
    FSampWidth: Integer;
    FFrameRate: Integer;
    FNFrames: Int64;
    FNFramesWritten: Int64;
    FDataWritten: Int64;
    FDataLength: Int64;
    FHeaderWritten: Boolean;
    FCompType: string;
    FCompName: string;
    FCompSet: Boolean;  { CPython sets _comptype/_compname only in setcomptype }
    FFormLengthPos: Int64;
    FDataLengthPos: Int64;
    FSeekable: Boolean;
    procedure EnsureHeaderWritten(InitLength: Int64);
    procedure WriteHeader(InitLength: Int64);
    procedure PatchHeader;
    procedure CheckCanSet;
  public
    constructor Create(Stream: TStream);
    constructor CreateFromFile(const FileName: string);
    destructor Destroy; override;
    procedure Close;
    procedure SetNChannels(N: Integer);
    function GetNChannels: Integer;
    procedure SetSampWidth(N: Integer);
    function GetSampWidth: Integer;
    procedure SetFrameRate(Rate: Double);
    function GetFrameRate: Integer;
    procedure SetNFrames(N: Int64);
    function GetNFrames: Int64;
    procedure SetCompType(const CompType, CompName: string);
    function GetCompType: string;
    function GetCompName: string;
    procedure SetParams(const Params: TWavParams);
    function GetParams: TWavParams;
    procedure SetMark(Id, Pos: Integer; const Name: string);
    function GetMark(Id: Integer): Integer;
    function GetMarkers: Boolean;
    function Tell: Int64;
    procedure WriteFramesRaw(const Data: TByteArray);
    procedure WriteFrames(const Data: TByteArray);
  end;

function OpenWavReadFile(const FileName: string): TWavRead;
function OpenWavWriteFile(const FileName: string): TWavWrite;

implementation

const
  WAVE_FORMAT_PCM = $0001;
  WAVE_FORMAT_EXTENSIBLE = $FFFE;

{ the 16 bytes of the GUID that marks plain PCM in the extensible format }
var
  KsDataFormatSubTypePcm: array[0..15] of Byte =
    ($01, $00, $00, $00, $00, $00, $10, $00,
     $80, $00, $00, $AA, $00, $38, $9B, $71);

{ ---- byte helpers ---- }

{ numbers in a wave file have the low byte first }
procedure WriteUInt16LE(Stream: TStream; V: UInt32);
var
  B: array[0..1] of Byte;
begin
  B[0] := Byte(V and $FF);
  B[1] := Byte((V shr 8) and $FF);
  Stream.Write(B, 2);
end;

procedure WriteUInt32LE(Stream: TStream; V: UInt32);
var
  B: array[0..3] of Byte;
begin
  B[0] := Byte(V and $FF);
  B[1] := Byte((V shr 8) and $FF);
  B[2] := Byte((V shr 16) and $FF);
  B[3] := Byte((V shr 24) and $FF);
  Stream.Write(B, 4);
end;

procedure WriteAscii(Stream: TStream; const S: string);
begin
  if Length(S) > 0 then
    Stream.Write(S[1], Length(S));
end;

{ numbers are put together byte by byte, for any alignment and byte order }
function ReadUInt16LEAt(const Data: TByteArray; Pos: Integer): UInt32;
begin
  Result := UInt32(Data[Pos]) or (UInt32(Data[Pos + 1]) shl 8);
end;

function ReadUInt32LEAt(const Data: TByteArray; Pos: Integer): UInt32;
begin
  Result := UInt32(Data[Pos]) or (UInt32(Data[Pos + 1]) shl 8) or
    (UInt32(Data[Pos + 2]) shl 16) or
    (UInt32(Data[Pos + 3]) shl 24);
end;

{ the bytes as text, for the names of chunks }
function BytesToStr(const Data: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], Result[1], Length(Data));
end;

{ one byte as two hex digits }
function HexByte(B: Byte): string;
const
  HexD: array[0..15] of Char = '0123456789abcdef';
begin
  Result := HexD[B shr 4] + HexD[B and 15];
end;

{ the lowest Digits hex digits of a number }
function HexU32(V: UInt32; Digits: Integer): string;
const
  HexD: array[0..15] of Char = '0123456789abcdef';
var
  I: Integer;
begin
  Result := '';
  for I := Digits - 1 downto 0 do
    Result := Result + HexD[(V shr (I * 4)) and $F];
end;

{ a GUID in its usual text form: the first three groups are numbers with }
function GuidString(const Bytes: TByteArray): string;
{ the low byte first, the last two are plain bytes }
var
  I: Integer;
  Field: UInt32;
begin
  Field := UInt32(Bytes[0]) or (UInt32(Bytes[1]) shl 8) or
    (UInt32(Bytes[2]) shl 16) or (UInt32(Bytes[3]) shl 24);
  Result := HexU32(Field, 8);
  Field := UInt32(Bytes[4]) or (UInt32(Bytes[5]) shl 8);
  Result := Result + '-' + HexU32(Field, 4);
  Field := UInt32(Bytes[6]) or (UInt32(Bytes[7]) shl 8);
  Result := Result + '-' + HexU32(Field, 4);
  Result := Result + '-';
  for I := 8 to 9 do
    Result := Result + HexByte(Bytes[I]);
  Result := Result + '-';
  for I := 10 to 15 do
    Result := Result + HexByte(Bytes[I]);
end;

{ ---- _Chunk ---- }

type
  TChunk = class
  private
    { the file a _Chunk reads from: a stream, or the enclosing chunk
      (Wave_read reads its subchunks through the RIFF chunk, so they
      are bounded by its size and its seek checks) }
    FStream: TStream;
    FParent: TChunk;
    FClosed: Boolean;
    FChunkName: string;
    FChunkSize: Int64;
    FSizeRead: Int64;
    FOffset: Int64;
    FSeekable: Boolean;
    function SrcRead(Size: Int64): TByteArray;
    function SrcTell: Int64;
    procedure SrcSeek(Pos: Int64; Whence: Integer);
  public
    constructor Create(Stream: TStream);
    constructor CreateIn(Parent: TChunk);
    function GetName: string;
    function ChunkSize: Int64;
    procedure Close;
    procedure Seek(Pos: Int64; Whence: Integer);
    function Tell: Int64;
    function Read(Size: Int64): TByteArray;
    procedure Skip;
  end;

{ reads from the parent chunk or from the stream; may return less }
function TChunk.SrcRead(Size: Int64): TByteArray;
var
  N: Integer;
begin
  if FParent <> nil then
    Exit(FParent.Read(Size));
  Result := nil;
  if Size <= 0 then
    Exit;
  SetLength(Result, Size);
  N := FStream.Read(Result[0], Size);
  SetLength(Result, N);
end;

{ the position in the parent chunk or in the stream }
function TChunk.SrcTell: Int64;
begin
  if FParent <> nil then
    Result := FParent.Tell
  else
    Result := FStream.Position;
end;

{ whence 1 is from the current position, any other from the start }
procedure TChunk.SrcSeek(Pos: Int64; Whence: Integer);
begin
  if FParent <> nil then
    FParent.Seek(Pos, Whence)
  else if Whence = 1 then
    FStream.Seek(Pos, soCurrent)
  else
    FStream.Seek(Pos, soBeginning);
end;

{ reads the header: four letters of name and four bytes of size }
procedure InitChunk(C: TChunk);
var
  B: TByteArray;
begin
  C.FClosed := False;
  B := C.SrcRead(4);
  if Length(B) < 4 then
    raise EWaveEOFError.Create('');
  C.FChunkName := BytesToStr(B);
  B := C.SrcRead(4);
  if Length(B) < 4 then
    raise EWaveEOFError.Create('');
  C.FChunkSize := Int64(ReadUInt32LEAt(B, 0));
  { the body starts here; positions in the chunk count from this place }
  C.FSizeRead := 0;
  try
    C.FOffset := C.SrcTell;
    C.FSeekable := True;
  except
    C.FSeekable := False;
    C.FOffset := 0;
  end;
end;

{ a chunk that lies in the stream itself }
constructor TChunk.Create(Stream: TStream);
begin
  inherited Create;
  FStream := Stream;
  FParent := nil;
  InitChunk(Self);
end;

{ a chunk inside another one }
constructor TChunk.CreateIn(Parent: TChunk);
begin
  inherited Create;
  FStream := nil;
  FParent := Parent;
  InitChunk(Self);
end;

function TChunk.GetName: string;
begin
  Result := FChunkName;
end;

function TChunk.ChunkSize: Int64;
begin
  Result := FChunkSize;
end;

{ skips the rest, so that the file stands at the next chunk }
procedure TChunk.Close;
begin
  if not FClosed then
  begin
    try
      Skip;
    finally
      FClosed := True;
    end;
  end;
end;

{ moves inside the chunk; a place outside its size is an error }
procedure TChunk.Seek(Pos: Int64; Whence: Integer);
begin
  if FClosed then
    raise EWaveValueError.Create('I/O operation on closed file');
  if not FSeekable then
    raise EWaveOSError.Create('cannot seek');
  { make the position count from the start of the chunk }
  if Whence = 1 then
    Pos := Pos + FSizeRead
  else if Whence = 2 then
    Pos := Pos + FChunkSize;
  if (Pos < 0) or (Pos > FChunkSize) then
    raise EWaveRuntimeError.Create('');
  { the parent counts from the start of its own body }
  SrcSeek(FOffset + Pos, 0);
  FSizeRead := Pos;
end;

function TChunk.Tell: Int64;
begin
  if FClosed then
    raise EWaveValueError.Create('I/O operation on closed file');
  Result := FSizeRead;
end;

{ reads at most Size bytes and never past the end; -1 reads the rest }
function TChunk.Read(Size: Int64): TByteArray;
var
  Dummy: TByteArray;
begin
  Result := nil;
  if FClosed then
    raise EWaveValueError.Create('I/O operation on closed file');
  if FSizeRead >= FChunkSize then
    Exit;
  if Size < 0 then
    Size := FChunkSize - FSizeRead;
  if Size > FChunkSize - FSizeRead then
    Size := FChunkSize - FSizeRead;
  Result := SrcRead(Size);
  FSizeRead := FSizeRead + Length(Result);
  { a chunk of odd size is followed by one byte that does not count }
  if (FSizeRead = FChunkSize) and ((FChunkSize and 1) <> 0) then
  begin
    { alignment pad byte }
    Dummy := SrcRead(1);
    FSizeRead := FSizeRead + Length(Dummy);
  end;
end;

{ moves to the end of the chunk, with the pad byte }
procedure TChunk.Skip;
var
  N: Int64;
  Dummy: TByteArray;
begin
  if FClosed then
    raise EWaveValueError.Create('I/O operation on closed file');
  { a jump is fast; without seeking the bytes are read and dropped }
  if FSeekable then
  begin
    try
      N := FChunkSize - FSizeRead;
      if (FChunkSize and 1) <> 0 then
        Inc(N);
      SrcSeek(N, 1);
      FSizeRead := FSizeRead + N;
      Exit;
    except
      { CPython falls back only on OSError; RuntimeError from an
        enclosing chunk's seek propagates }
      on EWaveOSError do
        ;
    end;
  end;
  { read in pieces of 8 KB; no more bytes means that the file is cut off }
  while FSizeRead < FChunkSize do
  begin
    N := FChunkSize - FSizeRead;
    if N > 8192 then
      N := 8192;
    Dummy := Read(N);
    if Length(Dummy) = 0 then
      raise EWaveEOFError.Create('');
  end;
end;

{ ---- Wave_read ---- }

{ the stream stays with the caller }
constructor TWavRead.Create(Stream: TStream);
begin
  inherited Create;
  FOwnedStream := nil;
  FStream := Stream;
  FClosed := False;
  InitFromStream;
end;

{ opens the file, and closes it when Close is called }
constructor TWavRead.CreateFromFile(const FileName: string);
begin
  inherited Create;
  FOwnedStream := TFileStream.Create(FileName, fmOpenRead);
  FStream := FOwnedStream;
  FClosed := False;
  { a file that is no wave file must not stay open }
  try
    InitFromStream;
  except
    FOwnedStream.Free;
    FOwnedStream := nil;
    raise;
  end;
end;

destructor TWavRead.Destroy;
begin
  Close;
  inherited Destroy;
end;

{ frees the chunks and closes a file that was opened here }
procedure TWavRead.Close;
begin
  FClosed := True;
  if FDataChunk <> nil then
  begin
    TObject(FDataChunk).Free;
    FDataChunk := nil;
  end;
  if FRiffChunk <> nil then
  begin
    FRiffChunk.Free;
    FRiffChunk := nil;
  end;
  if FOwnedStream <> nil then
  begin
    FOwnedStream.Free;
    FOwnedStream := nil;
  end;
end;

{ initfp: checks the header and walks over the chunks up to the data }
procedure TWavRead.InitFromStream;
var
  Riff: TChunk;
  Chunk: TChunk;
  ChunkName: string;
  WaveId: TByteArray;
begin
  FSoundPos := 0;
  FRiffChunk := nil;
  Riff := TChunk.Create(FStream);
  try
    { the outer chunk: RIFF, then WAVE, then the inner chunks }
    if Riff.GetName <> 'RIFF' then
      raise EWaveError.Create('file does not start with RIFF id');
    WaveId := Riff.Read(4);
    if (Length(WaveId) <> 4) or
      (BytesToStr(WaveId) <> 'WAVE') then
      raise EWaveError.Create('not a WAVE file');
    FfmtRead := False;
    FDataChunk := nil;
    { one inner chunk each time round }
    while True do
    begin
      FDataSeekNeeded := True;
      try
        { the end of the file ends the walk }
        Chunk := TChunk.CreateIn(Riff);
      except
        on EWaveEOFError do
          Break;
      end;
      try
        ChunkName := Chunk.GetName;
        { the format must come before the data, which needs the frame size }
        if ChunkName = 'fmt ' then
        begin
          ReadFmtChunk(Chunk);
          FfmtRead := True;
        end
        else if ChunkName = 'data' then
        begin
          if not FfmtRead then
            raise EWaveError.Create('data chunk before fmt chunk');
          { found: the stream now stands at the first frame }
          FDataChunk := Chunk;
          FNFrames := Chunk.ChunkSize div FFrameSize;
          FDataSeekNeeded := False;
          Break;
        end;
        { a chunk of another kind is passed over }
        Chunk.Skip;
      finally
        { the data chunk is kept, all others end here }
        if FDataChunk <> Chunk then
          Chunk.Free;
      end;
    end;
    if (not FfmtRead) or (FDataChunk = nil) then
      raise EWaveError.Create(
        'fmt chunk and/or data chunk missing');
    { the data chunk reads through the RIFF chunk, so keep that too }
    FRiffChunk := Riff;
  except
    FDataChunk.Free;
    FDataChunk := nil;
    Riff.Free;
    raise;
  end;
end;

{ _read_fmt_chunk: the format of the samples }
procedure TWavRead.ReadFmtChunk(Chunk: TObject);
var
  Ch: TChunk;
  Data: TByteArray;
  FormatTag, SampBits: UInt32;
  SubFormat: TByteArray;
  Message: string;
  I: Integer;
begin
  Ch := TChunk(Chunk);
  { format tag, channels, frame rate, bytes per second, block size }
  Data := Ch.Read(14);
  if Length(Data) < 14 then
    raise EWaveEOFError.Create('');
  FormatTag := ReadUInt16LEAt(Data, 0);
  FNChannels := Integer(ReadUInt16LEAt(Data, 2));
  FFrameRate := Integer(ReadUInt32LEAt(Data, 4));
  { avg bytes/sec (8) and block align (12) unused }
  { only uncompressed samples can be read }
  if (FormatTag <> WAVE_FORMAT_PCM) and
    (FormatTag <> WAVE_FORMAT_EXTENSIBLE) then
    raise EWaveError.Create(Format('unknown format: %d',
      [FormatTag]));
  { PCM has the number of bits next }
  Data := Ch.Read(2);
  if Length(Data) < 2 then
    raise EWaveEOFError.Create('');
  SampBits := ReadUInt16LEAt(Data, 0);
  { the extensible form adds valid bits, a channel mask and a GUID }
  if FormatTag = WAVE_FORMAT_EXTENSIBLE then
  begin
    { the first 8 bytes are read and not used }
    Data := Ch.Read(8);
    if Length(Data) < 8 then
      raise EWaveEOFError.Create('');
    SubFormat := Ch.Read(16);
    if Length(SubFormat) < 16 then
      raise EWaveEOFError.Create('');
    { the GUID must be the one of PCM }
    Message := '';
    for I := 0 to 15 do
      if SubFormat[I] <> KsDataFormatSubTypePcm[I] then
        Message := 'x';
    if Message <> '' then
      raise EWaveError.Create(Format(
        'unknown extended format: %s',
        [GuidString(SubFormat)]));
  end;
  { bits rounded up to whole bytes }
  FSampWidth := Integer((SampBits + 7) div 8);
  if FSampWidth = 0 then
    raise EWaveError.Create('bad sample width');
  if FNChannels = 0 then
    raise EWaveError.Create('bad # of channels');
  FFrameSize := FNChannels * FSampWidth;
  FCompType := 'NONE';
  FCompName := 'not compressed';
end;

function TWavRead.GetNChannels: Integer;
begin
  Result := FNChannels;
end;

function TWavRead.GetSampWidth: Integer;
begin
  Result := FSampWidth;
end;

function TWavRead.GetFrameRate: Integer;
begin
  Result := FFrameRate;
end;

function TWavRead.GetNFrames: Int64;
begin
  Result := FNFrames;
end;

function TWavRead.GetCompType: string;
begin
  Result := FCompType;
end;

function TWavRead.GetCompName: string;
begin
  Result := FCompName;
end;

{ all the values at once, as getparams }
function TWavRead.GetParams: TWavParams;
begin
  Result.NChannels := FNChannels;
  Result.SampWidth := FSampWidth;
  Result.FrameRate := FFrameRate;
  Result.NFrames := FNFrames;
  Result.CompType := FCompType;
  Result.CompName := FCompName;
end;

{ marks exist only to agree with the old aifc module }
function TWavRead.GetMarkers: Boolean;
begin
  Result := False;
end;

function TWavRead.GetMark(Id: Integer): Integer;
begin
  Result := 0;
  raise EWaveError.Create('no marks');
end;

{ back to the first frame; the move happens at the next read }
procedure TWavRead.Rewind;
begin
  FDataSeekNeeded := True;
  FSoundPos := 0;
end;

{ setpos: also only noted here, in frames }
procedure TWavRead.SetPos(Pos: Int64);
begin
  if (Pos < 0) or (Pos > FNFrames) then
    raise EWaveError.Create('position not in range');
  FSoundPos := Pos;
  FDataSeekNeeded := True;
end;

function TWavRead.Tell: Int64;
begin
  Result := FSoundPos;
end;

{ reads at most NFrames frames, as raw bytes }
function TWavRead.ReadFrames(NFrames: Int64): TByteArray;
var
  Chunk: TChunk;
  Pos: Int64;
begin
  Result := nil;
  Chunk := TChunk(FDataChunk);
  { do the move that Rewind or SetPos asked for }
  if FDataSeekNeeded then
  begin
    Chunk.Seek(0, 0);
    Pos := FSoundPos * FFrameSize;
    if Pos <> 0 then
      Chunk.Seek(Pos, 0);
    FDataSeekNeeded := False;
  end;
  if NFrames = 0 then
    Exit;
  { the chunk itself stops at its end }
  Result := Chunk.Read(NFrames * FFrameSize);
  { count the frames that were really there }
  FSoundPos := FSoundPos +
    Length(Result) div (FNChannels * FSampWidth);
end;

{ ---- Wave_write ---- }

{ nothing is written until the first frames or Close }
constructor TWavWrite.Create(Stream: TStream);
begin
  inherited Create;
  FOwnedStream := nil;
  FStream := Stream;
  FClosed := False;
  FNChannels := 0;
  FSampWidth := 0;
  FFrameRate := 0;
  FNFrames := 0;
  FNFramesWritten := 0;
  FDataWritten := 0;
  FDataLength := 0;
  FHeaderWritten := False;
  FCompType := '';
  FCompName := '';
  FCompSet := False;
  FSeekable := True;
end;

constructor TWavWrite.CreateFromFile(const FileName: string);
begin
  Create(nil);
  FOwnedStream := TFileStream.Create(FileName, fmCreate);
  FStream := FOwnedStream;
end;

{ Close may still write the header, which can fail }
destructor TWavWrite.Destroy;
begin
  try
    Close;
  except
    { destructor must not raise }
  end;
  inherited Destroy;
end;

{ the header is out once data has been written, so it can't change }
procedure TWavWrite.CheckCanSet;
begin
  if FDataWritten <> 0 then
    raise EWaveError.Create(
      'cannot change parameters after starting to write');
end;

procedure TWavWrite.SetNChannels(N: Integer);
begin
  CheckCanSet;
  if N < 1 then
    raise EWaveError.Create('bad # of channels');
  FNChannels := N;
end;

function TWavWrite.GetNChannels: Integer;
begin
  if FNChannels = 0 then
    raise EWaveError.Create('number of channels not set');
  Result := FNChannels;
end;

{ samples of 1 to 4 bytes }
procedure TWavWrite.SetSampWidth(N: Integer);
begin
  CheckCanSet;
  if (N < 1) or (N > 4) then
    raise EWaveError.Create('bad sample width');
  FSampWidth := N;
end;

function TWavWrite.GetSampWidth: Integer;
begin
  if FSampWidth = 0 then
    raise EWaveError.Create('sample width not set');
  Result := FSampWidth;
end;

{ a rate may have a fraction; it is rounded }
procedure TWavWrite.SetFrameRate(Rate: Double);
begin
  CheckCanSet;
  if Rate <= 0 then
    raise EWaveError.Create('bad frame rate');
  FFrameRate := Round(Rate);
end;

function TWavWrite.GetFrameRate: Integer;
begin
  if FFrameRate = 0 then
    raise EWaveError.Create('frame rate not set');
  Result := FFrameRate;
end;

{ the number of frames expected, for the header; it is patched when wrong }
procedure TWavWrite.SetNFrames(N: Int64);
begin
  CheckCanSet;
  FNFrames := N;
end;

function TWavWrite.GetNFrames: Int64;
begin
  Result := FNFramesWritten;
end;

{ only 'NONE', which is no compression, is known }
procedure TWavWrite.SetCompType(const CompType, CompName: string);
begin
  CheckCanSet;
  if CompType <> 'NONE' then
    raise EWaveError.Create('unsupported compression type');
  FCompType := CompType;
  FCompName := CompName;
  FCompSet := True;
end;

{ Python reads an attribute that was never set, and this is its error }
procedure RaiseUnset(const Attr: string);
begin
  raise EWaveAttributeError.Create(
    '''Wave_write'' object has no attribute ''' + Attr + '''');
end;

function TWavWrite.GetCompType: string;
begin
  if not FCompSet then
    RaiseUnset('_comptype');
  Result := FCompType;
end;

function TWavWrite.GetCompName: string;
begin
  if not FCompSet then
    RaiseUnset('_compname');
  Result := FCompName;
end;

{ all the values at once; each setter checks its own }
procedure TWavWrite.SetParams(const Params: TWavParams);
begin
  CheckCanSet;
  SetNChannels(Params.NChannels);
  SetSampWidth(Params.SampWidth);
  SetFrameRate(Params.FrameRate);
  SetNFrames(Params.NFrames);
  SetCompType(Params.CompType, Params.CompName);
end;

{ getparams: an error until everything has been set }
function TWavWrite.GetParams: TWavParams;
begin
  if (FNChannels = 0) or (FSampWidth = 0) or
    (FFrameRate = 0) then
    raise EWaveError.Create('not all parameters set');
  if not FCompSet then
    RaiseUnset('_comptype');
  Result.NChannels := FNChannels;
  Result.SampWidth := FSampWidth;
  Result.FrameRate := FFrameRate;
  Result.NFrames := FNFrames;
  Result.CompType := FCompType;
  Result.CompName := FCompName;
end;

procedure TWavWrite.SetMark(Id, Pos: Integer;
  const Name: string);
begin
  raise EWaveError.Create('setmark() not supported');
end;

function TWavWrite.GetMark(Id: Integer): Integer;
begin
  Result := 0;
  raise EWaveError.Create('no marks');
end;

function TWavWrite.GetMarkers: Boolean;
begin
  Result := False;
end;

function TWavWrite.Tell: Int64;
begin
  Result := FNFramesWritten;
end;

{ writes the header before the first data, once the format is known }
procedure TWavWrite.EnsureHeaderWritten(InitLength: Int64);
begin
  if not FHeaderWritten then
  begin
    if FNChannels = 0 then
      raise EWaveError.Create('# channels not specified');
    if FSampWidth = 0 then
      raise EWaveError.Create('sample width not specified');
    if FFrameRate = 0 then
      raise EWaveError.Create('sampling rate not specified');
    WriteHeader(InitLength);
  end;
end;

{ _write_header; InitLength is the size of the first data in bytes }
procedure TWavWrite.WriteHeader(InitLength: Int64);
begin
  WriteAscii(FStream, 'RIFF');
  { without SetNFrames the first data are taken as all there is }
  if FNFrames = 0 then
    FNFrames := InitLength div (FNChannels * FSampWidth);
  FDataLength := FNFrames * FNChannels * FSampWidth;
  { the places of the two sizes are kept so that they can be patched }
  try
    FFormLengthPos := FStream.Position;
    FSeekable := True;
  except
    FFormLengthPos := 0;
    FSeekable := False;
  end;
  { 36 is the size of all that lies between this field and the data }
  WriteUInt32LE(FStream, UInt32(36 + FDataLength));
  WriteAscii(FStream, 'WAVE');
  WriteAscii(FStream, 'fmt ');
  { the fmt chunk has 16 bytes for plain PCM }
  WriteUInt32LE(FStream, 16);
  WriteUInt16LE(FStream, WAVE_FORMAT_PCM);
  WriteUInt16LE(FStream, UInt32(FNChannels));
  WriteUInt32LE(FStream, UInt32(FFrameRate));
  { bytes per second, then bytes per frame, then bits per sample }
  WriteUInt32LE(FStream,
    UInt32(FNChannels * FFrameRate * FSampWidth));
  WriteUInt16LE(FStream, UInt32(FNChannels * FSampWidth));
  WriteUInt16LE(FStream, UInt32(FSampWidth * 8));
  WriteAscii(FStream, 'data');
  FDataLengthPos := FStream.Position;
  WriteUInt32LE(FStream, UInt32(FDataLength));
  FHeaderWritten := True;
end;

{ _patchheader: writes the real sizes into the header }
procedure TWavWrite.PatchHeader;
var
  CurPos: Int64;
begin
  { the header is right already }
  if FDataWritten = FDataLength then
    Exit;
  { a pipe can't go back }
  if not FSeekable then
    raise EWaveError.Create('file is not seekable');
  { go back to both sizes, then on where the writing was }
  CurPos := FStream.Position;
  FStream.Position := FFormLengthPos;
  WriteUInt32LE(FStream, UInt32(36 + FDataWritten));
  FStream.Position := FDataLengthPos;
  WriteUInt32LE(FStream, UInt32(FDataWritten));
  FStream.Position := CurPos;
  FDataLength := FDataWritten;
end;

{ writeframesraw: the sizes in the header are left for later }
procedure TWavWrite.WriteFramesRaw(const Data: TByteArray);
var
  NFrames: Int64;
begin
  EnsureHeaderWritten(Length(Data));
  NFrames := Length(Data) div (FSampWidth * FNChannels);
  if Length(Data) > 0 then
    FStream.Write(Data[0], Length(Data));
  FDataWritten := FDataWritten + Length(Data);
  FNFramesWritten := FNFramesWritten + NFrames;
end;

{ writeframes: the header is right after each call }
procedure TWavWrite.WriteFrames(const Data: TByteArray);
begin
  WriteFramesRaw(Data);
  if FDataLength <> FDataWritten then
    PatchHeader;
end;

{ writes the header if no frames came, and the final sizes }
procedure TWavWrite.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  try
    if FStream <> nil then
    begin
      EnsureHeaderWritten(0);
      if FDataLength <> FDataWritten then
        PatchHeader;
      { FPC file streams are unbuffered; CPython flush() }
    end;
  { closed also when patching fails }
  finally
    if FOwnedStream <> nil then
    begin
      FOwnedStream.Free;
      FOwnedStream := nil;
    end;
    FStream := nil;
  end;
end;

function OpenWavReadFile(const FileName: string): TWavRead;
begin
  Result := TWavRead.CreateFromFile(FileName);
end;

function OpenWavWriteFile(const FileName: string): TWavWrite;
begin
  Result := TWavWrite.CreateFromFile(FileName);
end;

end.
