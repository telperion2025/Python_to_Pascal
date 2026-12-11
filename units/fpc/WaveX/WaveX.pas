unit WaveX;

{ WaveX - Pascal port of Python's wave module.
  Ported from CPython 3.12 Lib/wave.py: _Chunk (RIFF chunk
  reader with alignment), Wave_read (fmt/data chunk state
  machine incl. WAVE_FORMAT_EXTENSIBLE PCM validation),
  and Wave_write (header emission, writeframesraw/
  writeframes, header patching on close) transliterate the
  CPython logic and error messages.

  Deviations and Pascal adaptations (documented):
  - Classes operate on a TStream (not owned) or a filename
    (owned; the stream is freed on Close), instead of
    CPython's file-or-path duality.
  - CPython's EOFError conditions raise EWaveError.
  - Little-endian hosts are assumed (no big-endian sample
    byteswapping on read/write, which only matters on
    big-endian machines; _convert is always None in 3.12).
  - Header patching requires a seekable stream; CPython
    would fail later on a non-seekable file, we raise
    EWaveError('file is not seekable') at patch time.
  - RIFF sizes are 32-bit (struct '<L' semantics): outputs
    over 4 GiB wrap, as in CPython.
  - Wave_write comptype/compname default to '' (CPython
    leaves the attributes unset, raising AttributeError
    from getparams() until setcomptype() is called).
  - wave.open() mode dispatch becomes OpenWavReadFile /
    OpenWavWriteFile filename constructors' companions. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EWaveError = class(Exception);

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

var
  KsDataFormatSubTypePcm: array[0..15] of Byte =
    ($01, $00, $00, $00, $00, $00, $10, $00,
     $80, $00, $00, $AA, $00, $38, $9B, $71);

{ ---- byte helpers ---- }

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

function BytesToStr(const Data: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], Result[1], Length(Data));
end;

function HexByte(B: Byte): string;
const
  HexD: array[0..15] of Char = '0123456789abcdef';
begin
  Result := HexD[B shr 4] + HexD[B and 15];
end;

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

function GuidString(const Bytes: TByteArray): string;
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
    FStream: TStream;
    FClosed: Boolean;
    FChunkName: string;
    FChunkSize: Int64;
    FSizeRead: Int64;
    FOffset: Int64;
    FSeekable: Boolean;
  public
    constructor Create(Stream: TStream);
    function GetName: string;
    function ChunkSize: Int64;
    procedure Close;
    procedure Seek(Pos: Int64; Whence: Integer);
    function Tell: Int64;
    function Read(Size: Int64): TByteArray;
    procedure Skip;
  end;

constructor TChunk.Create(Stream: TStream);
var
  Buf: array[0..7] of Byte;
  N: Integer;
begin
  inherited Create;
  FStream := Stream;
  FClosed := False;
  N := Stream.Read(Buf, 4);
  if N < 4 then
    raise EWaveError.Create('EOF');
  FChunkName := '';
  SetLength(FChunkName, 4);
  Move(Buf[0], FChunkName[1], 4);
  N := Stream.Read(Buf, 4);
  if N < 4 then
    raise EWaveError.Create('EOF');
  FChunkSize := Int64(ReadUInt32LEAt(Buf, 0));
  FSizeRead := 0;
  try
    FOffset := Stream.Position;
    FSeekable := True;
  except
    FSeekable := False;
    FOffset := 0;
  end;
end;

function TChunk.GetName: string;
begin
  Result := FChunkName;
end;

function TChunk.ChunkSize: Int64;
begin
  Result := FChunkSize;
end;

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

procedure TChunk.Seek(Pos: Int64; Whence: Integer);
begin
  if FClosed then
    raise EWaveError.Create('I/O operation on closed file');
  if not FSeekable then
    raise EWaveError.Create('cannot seek');
  if Whence = 1 then
    Pos := Pos + FSizeRead
  else if Whence = 2 then
    Pos := Pos + FChunkSize;
  if (Pos < 0) or (Pos > FChunkSize) then
    raise EWaveError.Create('RuntimeError');
  FStream.Position := FOffset + Pos;
  FSizeRead := Pos;
end;

function TChunk.Tell: Int64;
begin
  if FClosed then
    raise EWaveError.Create('I/O operation on closed file');
  Result := FSizeRead;
end;

function TChunk.Read(Size: Int64): TByteArray;
var
  N, Want: Integer;
  DummyByte: Byte;
begin
  Result := nil;
  if FClosed then
    raise EWaveError.Create('I/O operation on closed file');
  if FSizeRead >= FChunkSize then
    Exit;
  if Size < 0 then
    Size := FChunkSize - FSizeRead;
  if Size > FChunkSize - FSizeRead then
    Size := FChunkSize - FSizeRead;
  Want := Integer(Size);
  SetLength(Result, Want);
  N := FStream.Read(Result[0], Want);
  SetLength(Result, N);
  FSizeRead := FSizeRead + N;
  if (FSizeRead = FChunkSize) and ((FChunkSize and 1) <> 0) then
  begin
    { alignment pad byte }
    DummyByte := 0;
    N := FStream.Read(DummyByte, 1);
    FSizeRead := FSizeRead + N;
  end;
end;

procedure TChunk.Skip;
var
  N: Int64;
  Dummy: TByteArray;
begin
  if FClosed then
    raise EWaveError.Create('I/O operation on closed file');
  if FSeekable then
  begin
    try
      N := FChunkSize - FSizeRead;
      if (FChunkSize and 1) <> 0 then
        Inc(N);
      FStream.Seek(N, soCurrent);
      FSizeRead := FSizeRead + N;
      Exit;
    except
      { fall through to read-based skip }
    end;
  end;
  while FSizeRead < FChunkSize do
  begin
    N := FChunkSize - FSizeRead;
    if N > 8192 then
      N := 8192;
    Dummy := Read(N);
    if Length(Dummy) = 0 then
      raise EWaveError.Create('EOF');
  end;
end;

{ ---- Wave_read ---- }

constructor TWavRead.Create(Stream: TStream);
begin
  inherited Create;
  FOwnedStream := nil;
  FStream := Stream;
  FClosed := False;
  InitFromStream;
end;

constructor TWavRead.CreateFromFile(const FileName: string);
begin
  inherited Create;
  FOwnedStream := TFileStream.Create(FileName, fmOpenRead);
  FStream := FOwnedStream;
  FClosed := False;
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

procedure TWavRead.Close;
begin
  FClosed := True;
  if FDataChunk <> nil then
  begin
    TObject(FDataChunk).Free;
    FDataChunk := nil;
  end;
  if FOwnedStream <> nil then
  begin
    FOwnedStream.Free;
    FOwnedStream := nil;
  end;
end;

procedure TWavRead.InitFromStream;
var
  Riff: TChunk;
  Chunk: TChunk;
  ChunkName: string;
  WaveId: TByteArray;
begin
  FSoundPos := 0;
  Riff := TChunk.Create(FStream);
  try
    if Riff.GetName <> 'RIFF' then
      raise EWaveError.Create('file does not start with RIFF id');
    WaveId := Riff.Read(4);
    if (Length(WaveId) <> 4) or
      (BytesToStr(WaveId) <> 'WAVE') then
      raise EWaveError.Create('not a WAVE file');
    FfmtRead := False;
    FDataChunk := nil;
    while True do
    begin
      FDataSeekNeeded := True;
      try
        Chunk := TChunk.Create(FStream);
      except
        Break;
      end;
      ChunkName := Chunk.GetName;
      if ChunkName = 'fmt ' then
      begin
        ReadFmtChunk(Chunk);
        FfmtRead := True;
      end
      else if ChunkName = 'data' then
      begin
        if not FfmtRead then
        begin
          Chunk.Free;
          raise EWaveError.Create('data chunk before fmt chunk');
        end;
        FDataChunk := Chunk;
        FNFrames := Chunk.ChunkSize div FFrameSize;
        FDataSeekNeeded := False;
        Break;
      end;
      Chunk.Skip;
      Chunk.Free;
    end;
    if (not FfmtRead) or (FDataChunk = nil) then
      raise EWaveError.Create(
        'fmt chunk and/or data chunk missing');
  finally
    Riff.Free;
  end;
end;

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
  Data := Ch.Read(14);
  if Length(Data) < 14 then
    raise EWaveError.Create('EOF');
  FormatTag := ReadUInt16LEAt(Data, 0);
  FNChannels := Integer(ReadUInt16LEAt(Data, 2));
  FFrameRate := Integer(ReadUInt32LEAt(Data, 4));
  { avg bytes/sec (8) and block align (12) unused }
  if (FormatTag <> WAVE_FORMAT_PCM) and
    (FormatTag <> WAVE_FORMAT_EXTENSIBLE) then
    raise EWaveError.Create(Format('unknown format: %d',
      [FormatTag]));
  Data := Ch.Read(2);
  if Length(Data) < 2 then
    raise EWaveError.Create('EOF');
  SampBits := ReadUInt16LEAt(Data, 0);
  if FormatTag = WAVE_FORMAT_EXTENSIBLE then
  begin
    Data := Ch.Read(8);
    if Length(Data) < 8 then
      raise EWaveError.Create('EOF');
    SubFormat := Ch.Read(16);
    if Length(SubFormat) < 16 then
      raise EWaveError.Create('EOF');
    Message := '';
    for I := 0 to 15 do
      if SubFormat[I] <> KsDataFormatSubTypePcm[I] then
        Message := 'x';
    if Message <> '' then
      raise EWaveError.Create(Format(
        'unknown extended format: %s',
        [GuidString(SubFormat)]));
  end;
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

function TWavRead.GetParams: TWavParams;
begin
  Result.NChannels := FNChannels;
  Result.SampWidth := FSampWidth;
  Result.FrameRate := FFrameRate;
  Result.NFrames := FNFrames;
  Result.CompType := FCompType;
  Result.CompName := FCompName;
end;

function TWavRead.GetMarkers: Boolean;
begin
  Result := False;
end;

function TWavRead.GetMark(Id: Integer): Integer;
begin
  Result := 0;
  raise EWaveError.Create('no marks');
end;

procedure TWavRead.Rewind;
begin
  FDataSeekNeeded := True;
  FSoundPos := 0;
end;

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

function TWavRead.ReadFrames(NFrames: Int64): TByteArray;
var
  Chunk: TChunk;
  Pos: Int64;
begin
  Result := nil;
  Chunk := TChunk(FDataChunk);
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
  Result := Chunk.Read(NFrames * FFrameSize);
  FSoundPos := FSoundPos +
    Length(Result) div (FNChannels * FSampWidth);
end;

{ ---- Wave_write ---- }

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
  FSeekable := True;
end;

constructor TWavWrite.CreateFromFile(const FileName: string);
begin
  Create(nil);
  FOwnedStream := TFileStream.Create(FileName, fmCreate);
  FStream := FOwnedStream;
end;

destructor TWavWrite.Destroy;
begin
  try
    Close;
  except
    { destructor must not raise }
  end;
  inherited Destroy;
end;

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

procedure TWavWrite.SetNFrames(N: Int64);
begin
  CheckCanSet;
  FNFrames := N;
end;

function TWavWrite.GetNFrames: Int64;
begin
  Result := FNFramesWritten;
end;

procedure TWavWrite.SetCompType(const CompType, CompName: string);
begin
  CheckCanSet;
  if CompType <> 'NONE' then
    raise EWaveError.Create('unsupported compression type');
  FCompType := CompType;
  FCompName := CompName;
end;

function TWavWrite.GetCompType: string;
begin
  Result := FCompType;
end;

function TWavWrite.GetCompName: string;
begin
  Result := FCompName;
end;

procedure TWavWrite.SetParams(const Params: TWavParams);
begin
  CheckCanSet;
  SetNChannels(Params.NChannels);
  SetSampWidth(Params.SampWidth);
  SetFrameRate(Params.FrameRate);
  SetNFrames(Params.NFrames);
  SetCompType(Params.CompType, Params.CompName);
end;

function TWavWrite.GetParams: TWavParams;
begin
  if (FNChannels = 0) or (FSampWidth = 0) or
    (FFrameRate = 0) then
    raise EWaveError.Create('not all parameters set');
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

procedure TWavWrite.WriteHeader(InitLength: Int64);
begin
  WriteAscii(FStream, 'RIFF');
  if FNFrames = 0 then
    FNFrames := InitLength div (FNChannels * FSampWidth);
  FDataLength := FNFrames * FNChannels * FSampWidth;
  try
    FFormLengthPos := FStream.Position;
    FSeekable := True;
  except
    FFormLengthPos := 0;
    FSeekable := False;
  end;
  WriteUInt32LE(FStream, UInt32(36 + FDataLength));
  WriteAscii(FStream, 'WAVE');
  WriteAscii(FStream, 'fmt ');
  WriteUInt32LE(FStream, 16);
  WriteUInt16LE(FStream, WAVE_FORMAT_PCM);
  WriteUInt16LE(FStream, UInt32(FNChannels));
  WriteUInt32LE(FStream, UInt32(FFrameRate));
  WriteUInt32LE(FStream,
    UInt32(FNChannels * FFrameRate * FSampWidth));
  WriteUInt16LE(FStream, UInt32(FNChannels * FSampWidth));
  WriteUInt16LE(FStream, UInt32(FSampWidth * 8));
  WriteAscii(FStream, 'data');
  FDataLengthPos := FStream.Position;
  WriteUInt32LE(FStream, UInt32(FDataLength));
  FHeaderWritten := True;
end;

procedure TWavWrite.PatchHeader;
var
  CurPos: Int64;
begin
  if FDataWritten = FDataLength then
    Exit;
  if not FSeekable then
    raise EWaveError.Create('file is not seekable');
  CurPos := FStream.Position;
  FStream.Position := FFormLengthPos;
  WriteUInt32LE(FStream, UInt32(36 + FDataWritten));
  FStream.Position := FDataLengthPos;
  WriteUInt32LE(FStream, UInt32(FDataWritten));
  FStream.Position := CurPos;
  FDataLength := FDataWritten;
end;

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

procedure TWavWrite.WriteFrames(const Data: TByteArray);
begin
  WriteFramesRaw(Data);
  if FDataLength <> FDataWritten then
    PatchHeader;
end;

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
