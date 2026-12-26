unit GzipX;

{ GzipX - Free Pascal port of Python's gzip module (subset).

  Translated from CPython Lib/gzip.py documented behaviour
  (3.12 branch, SHA 40533a4) over the FPC zlib unit's low-level
  deflate/inflate API: compress/decompress of whole byte
  strings (multi-member aware, CRC and length verification,
  CPython error messages) and a GzipFile stream class.

  As in CPython, compress(mtime=0) delegates to libz's gzip
  wrapper and is byte-identical when built against the same
  libz; other mtimes (and GzipFile) write the manual header
  (OS=255) exactly as gzip.py does. GzipFile reading loads the
  decompressed content eagerly (documented adaptation); seek
  operates on that buffer. CRC32 is implemented locally. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EGzipError = class(Exception);
  EBadGzipFile = class(EGzipError);
  { zlib.error (inflate failures), with zlib's own message text }
  EZlibError = class(EGzipError);

function GzipCompressBytes(const Data: TByteArray;
  Level: Integer = 9; Mtime: Int64 = -1): TByteArray;
function GzipDecompressBytes(const Data: TByteArray): TByteArray;
function Crc32Of(const Data: TByteArray): UInt32;

type
  TGzipFile = class
  private
    FStream: TStream;
    FOwnStream: Boolean;
    FMode: Integer; { 1 read, 2 write (CPython GzipFile.mode) }
    FLevel: Integer;
    FMtime: Int64;
    FName: string;
    FClosed: Boolean;
    { read state }
    FData: TByteArray;
    FPos: Int64;
    { write state }
    FStrm: Pointer;
    FCrc: UInt32;
    FSize: UInt64;
    procedure InitWrite;
    procedure FinishWrite;
  public
    constructor CreateFromFile(const Filename: string;
      const Mode: string; Level: Integer = 9;
      Mtime: Int64 = -1);
    constructor CreateFromStream(AStream: TStream;
      const Mode: string; Level: Integer = 9;
      Mtime: Int64 = -1);
    destructor Destroy; override;
    function ReadBytes(Count: Integer): TByteArray;
    function ReadAllBytes: TByteArray;
    function ReadText: string;
    procedure WriteBytes(const Data: TByteArray);
    procedure WriteText(const S: string);
    procedure SeekFromStart(Offset: Int64);
    function Tell: Int64;
    procedure Close;
    property Name: string read FName;
    property ModeCode: Integer read FMode;
  end;

implementation

uses
  zlib, DateUtils;

type
  PZStream = ^z_stream;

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

{ Python bytes repr: double quotes when the data holds ' but no ",
  lowercase \xNN escapes. }
function BytesRepr(const B: TByteArray): string;
var
  I, V: Integer;
  HasSq, HasDq: Boolean;
  Q: Char;
begin
  HasSq := False;
  HasDq := False;
  for I := 0 to High(B) do
  begin
    { 39 is the single quote, 34 the double one }
    if B[I] = 39 then HasSq := True;
    if B[I] = 34 then HasDq := True;
  end;
  { the double quote only if it saves a backslash }
  if HasSq and not HasDq then Q := '"' else Q := Chr(39);
  Result := 'b' + Q;
  for I := 0 to High(B) do
  begin
    V := B[I];
    { the quote itself gets a backslash, which is 92 }
    if V = Ord(Q) then
      Result := Result + Chr(92) + Q
    else
      case V of
        92: Result := Result + Chr(92) + Chr(92);
        10: Result := Result + Chr(92) + 'n';
        13: Result := Result + Chr(92) + 'r';
        9: Result := Result + Chr(92) + 't';
      else
        if (V >= 32) and (V < 127) then
          Result := Result + Chr(V)
        else
          Result := Result + LowerCase(Format('\x%.2x', [V]));
      end;
  end;
  Result := Result + Q;
end;

procedure CheckLevel(Level: Integer);
begin
  if (Level < 0) or (Level > 9) then
    raise EGzipError.Create('Bad compression level');
end;

{ ---- raw deflate/inflate helpers ---- }

function DeflateAll(const Data: TByteArray; Level: Integer;
  WindowBits: Integer): TByteArray;
var
  Strm: z_stream;
  Ret: Integer;
  OutChunk: array[0..16383] of Byte;
  Produced: Integer;
begin
  Result := nil;
  FillChar(Strm, SizeOf(Strm), 0);
  { the size of the window also tells which header is written }
  Ret := deflateInit2_(Strm, Level, Z_DEFLATED, WindowBits, 8,
    Z_DEFAULT_STRATEGY, zlibVersion, SizeOf(Strm));
  if Ret <> 0 then
    raise EGzipError.Create(Format(
      'deflateInit failed (%d)', [Ret]));
  try
    { nil would be no right address }
    if Length(Data) > 0 then
    begin
      Strm.next_in := @Data[0];
      Strm.avail_in := Length(Data);
    end;
    { the output is taken in pieces, so its size need not be known }
    repeat
      Strm.next_out := @OutChunk[0];
      Strm.avail_out := SizeOf(OutChunk);
      Ret := deflate(Strm, Z_FINISH);
      Produced := SizeOf(OutChunk) - Strm.avail_out;
      if Produced > 0 then
      begin
        SetLength(Result, Length(Result) + Produced);
        Move(OutChunk[0], Result[Length(Result) - Produced], Produced);
      end;
    { all is written }
    until Ret = Z_STREAM_END;
    if Ret <> Z_STREAM_END then
      raise EGzipError.Create(Format(
        'deflate failed (%d)', [Ret]));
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
    raise EGzipError.Create(Format(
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
      begin
        { zlib may give a reason }
        if Strm.msg <> nil then
          raise EZlibError.Create(Format(
            'Error %d while decompressing data: %s', [Ret, StrPas(PChar(Strm.msg))]))
        else
          raise EZlibError.Create(Format(
            'Error %d while decompressing data', [Ret]));
      end;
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

procedure AppendBytes(var Dest: TByteArray;
  const Src: TByteArray);
var
  I: Integer;
begin
  SetLength(Dest, Length(Dest) + Length(Src));
  for I := 0 to High(Src) do
    Dest[Length(Dest) - Length(Src) + I] := Src[I];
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

{ ---- whole-string compress/decompress ---- }

function GzipCompressBytes(const Data: TByteArray;
  Level: Integer = 9; Mtime: Int64 = -1): TByteArray;
var
  MT: UInt32;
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
  { no time given, so take the time now }
  if Mtime < 0 then
    MT := UInt32(DateTimeToUnix(Now))
  else
    MT := UInt32(Mtime);
  Result := nil;
  { the two bytes that begin each gzip file }
  AppendByte(Result, $1F);
  AppendByte(Result, $8B);
  { the method, which is always deflate }
  AppendByte(Result, 8);
  { no name and no other extra parts }
  AppendByte(Result, 0);
  AppendLe32(Result, MT);
  { a hint for the reader: best, fastest or neither }
  if Level = 9 then
    AppendByte(Result, 2)
  else if Level = 1 then
    AppendByte(Result, 4)
  else
    AppendByte(Result, 0);
  { the system is not known, as in Python }
  AppendByte(Result, $FF);
  Compressed := DeflateAll(Data, Level, -15);
  AppendBytes(Result, Compressed);
  { the check and the size follow the data }
  AppendLe32(Result, Crc32Of(Data));
  AppendLe32(Result, UInt32(Length(Data) and $FFFFFFFF));
end;

function GzipDecompressBytes(const Data: TByteArray): TByteArray;
var
  Pos, FLG, XLen, I, Consumed: Integer;
  MemberData, OutData: TByteArray;
  StoredCrc, StoredSize, ActualSize: UInt32;

  procedure NeedBytes(N: Integer);
  begin
    if Pos + N > Length(Data) then
      raise EGzipError.Create(
        'Compressed file ended before the end-of-stream marker was reached');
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
        'Not a gzipped file (%s)', [BytesRepr(
          Copy(Data, Pos, Length(Data) - Pos))]));
    if (Data[Pos] <> $1F) or (Data[Pos + 1] <> $8B) then
      raise EBadGzipFile.Create(Format(
        'Not a gzipped file (%s)', [BytesRepr(
          Copy(Data, Pos, 2))]));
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
        raise EGzipError.Create(
          'Compressed file ended before the end-of-stream marker was reached');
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
      raise EGzipError.Create(
        'Compressed file ended before the end-of-stream marker was reached');
    Pos := Pos + Consumed;
    { the check and the size }
    NeedBytes(8);
    StoredCrc := Le32At(Data, Pos);
    StoredSize := Le32At(Data, Pos + 4);
    Pos := Pos + 8;
    { the data is damaged }
    if Crc32Of(MemberData) <> StoredCrc then
      raise EBadGzipFile.Create('CRC check failed');
    ActualSize := UInt32(Length(MemberData) and $FFFFFFFF);
    if ActualSize <> StoredSize then
      raise EBadGzipFile.Create(
        'Incorrect length of data produced');
    AppendBytes(Result, MemberData);
    MemberData := nil;
    { data = do.unused_data[8:].lstrip(b"\x00") }
    while (Pos < Length(Data)) and (Data[Pos] = 0) do
      Inc(Pos);
    OutData := nil;
    Consumed := 0;
    I := 0;
  end;
end;

{ ---- GzipFile ---- }

procedure TGzipFile.InitWrite;
var
  Ret: Integer;
  MT: UInt32;
  Head: TByteArray;
begin
  { no time given, so take the time now }
  if FMtime < 0 then
    MT := UInt32(DateTimeToUnix(Now))
  else
    MT := UInt32(FMtime);
  Head := nil;
  { the same header as in GzipCompressBytes }
  AppendByte(Head, $1F);
  AppendByte(Head, $8B);
  AppendByte(Head, 8);
  AppendByte(Head, 0);
  AppendLe32(Head, MT);
  if FLevel = 9 then
    AppendByte(Head, 2)
  else if FLevel = 1 then
    AppendByte(Head, 4)
  else
    AppendByte(Head, 0);
  AppendByte(Head, $FF);
  { the header is written at once }
  FStream.WriteBuffer(Head[0], Length(Head));
  GetMem(FStrm, SizeOf(z_stream));
  FillChar(FStrm^, SizeOf(z_stream), 0);
  Ret := deflateInit2_(PZStream(FStrm)^, FLevel, Z_DEFLATED, -15, 8,
    Z_DEFAULT_STRATEGY, zlibVersion, SizeOf(z_stream));
  if Ret <> 0 then
    raise EGzipError.Create(Format(
      'deflateInit failed (%d)', [Ret]));
  { both grow with each write }
  FCrc := 0;
  FSize := 0;
end;

procedure TGzipFile.FinishWrite;
var
  OutChunk: array[0..16383] of Byte;
  Ret, Produced: Integer;
  Trailer: array[0..7] of Byte;
  CrcV, SizeV: UInt32;
begin
  { closed already, or never begun }
  if not Assigned(FStrm) then
    Exit;
  { zlib may still hold a part of the output }
  repeat
    PZStream(FStrm)^.next_out := @OutChunk[0];
    PZStream(FStrm)^.avail_out := SizeOf(OutChunk);
    Ret := deflate(PZStream(FStrm)^, Z_FINISH);
    Produced := SizeOf(OutChunk) - PZStream(FStrm)^.avail_out;
    if Produced > 0 then
      FStream.WriteBuffer(OutChunk[0], Produced);
  until Ret = Z_STREAM_END;
  deflateEnd(PZStream(FStrm)^);
  FreeMem(FStrm);
  FStrm := nil;
  CrcV := FCrc;
  { only the low 32 bits, as the format wants it }
  SizeV := UInt32(FSize and $FFFFFFFF);
  { the lowest byte comes first }
  Trailer[0] := Byte(CrcV and $FF);
  Trailer[1] := Byte((CrcV shr 8) and $FF);
  Trailer[2] := Byte((CrcV shr 16) and $FF);
  Trailer[3] := Byte((CrcV shr 24) and $FF);
  Trailer[4] := Byte(SizeV and $FF);
  Trailer[5] := Byte((SizeV shr 8) and $FF);
  Trailer[6] := Byte((SizeV shr 16) and $FF);
  Trailer[7] := Byte((SizeV shr 24) and $FF);
  FStream.WriteBuffer(Trailer[0], 8);
end;

constructor TGzipFile.CreateFromStream(AStream: TStream;
  const Mode: string; Level: Integer = 9;
  Mtime: Int64 = -1);
var
  MS: TMemoryStream;
  Compressed: TByteArray;
  P, NStart, XL: Integer;
begin
  inherited Create;
  CheckLevel(Level);
  { the stream still belongs to the caller }
  FStream := AStream;
  FOwnStream := False;
  FLevel := Level;
  FMtime := Mtime;
  { replaced below if there is a better name }
  FName := AStream.ClassName;
  FClosed := False;
  FStrm := nil;
  FData := nil;
  FPos := 0;
  { a member could be added, but this unit does not do it }
  if Pos('a', LowerCase(Mode)) > 0 then
    raise EGzipError.Create('append mode is not supported');
  { all is read and unpacked at once }
  if Pos('r', Mode) > 0 then
  begin
    FMode := 1;
    MS := TMemoryStream.Create;
    try
      { 0 means the whole stream from its begin }
      MS.CopyFrom(AStream, 0);
      SetLength(Compressed, MS.Size);
      if MS.Size > 0 then
      begin
        MS.Position := 0;
        MS.ReadBuffer(Compressed[0], MS.Size);
      end;
    finally
      MS.Free;
    end;
    FData := GzipDecompressBytes(Compressed);
    { embedded filename from first member header (best effort) }
    if (Length(Compressed) >= 10) and
      ((Compressed[3] and 8) <> 0) then
    begin
      { the name stands after the ten bytes and the extra data }
      NStart := 10;
      if (Compressed[3] and 4) <> 0 then
      begin
        XL := Integer(Compressed[10]) or
          (Integer(Compressed[11]) shl 8);
        NStart := 12 + XL;
      end;
      P := NStart;
      while (P < Length(Compressed)) and (Compressed[P] <> 0) do
        Inc(P);
      SetLength(FName, P - NStart);
      if P > NStart then
        Move(Compressed[NStart], FName[1], P - NStart);
    end
    else
      FName := '';
  end
  else
  begin
    FMode := 2;
    InitWrite;
  end;
end;

constructor TGzipFile.CreateFromFile(const Filename: string;
  const Mode: string; Level: Integer = 9;
  Mtime: Int64 = -1);
var
  FS: TFileStream;
  M: string;
begin
  M := LowerCase(Mode);
  if Pos('r', M) > 0 then
    { others may use the file at the same time }
    FS := TFileStream.Create(Filename, fmOpenRead or fmShareDenyNone)
  else
    FS := TFileStream.Create(Filename, fmCreate);
  try
    CreateFromStream(FS, Mode, Level, Mtime);
  except
    { the object is not made, so nobody else frees it }
    FS.Free;
    raise;
  end;
  { this object has opened it, so it closes it too }
  FOwnStream := True;
  FName := Filename;
  if FMode = 1 then
    FName := ExtractFileName(Filename);
end;

destructor TGzipFile.Destroy;
begin
  { a destructor does not raise }
  try
    Close;
  except
    on E: Exception do
      ;
  end;
  inherited Destroy;
end;

function TGzipFile.ReadBytes(Count: Integer): TByteArray;
var
  N: Int64;
begin
  if FMode <> 1 then
    raise EGzipError.Create('not readable');
  if FClosed then
    raise EGzipError.Create('read from closed file');
  N := Count;
  { a negative number means all that is left }
  if N < 0 then
    N := Length(FData) - FPos;
  if FPos + N > Length(FData) then
    N := Length(FData) - FPos;
  { the place may lie behind the end }
  if N < 0 then
    N := 0;
  Result := nil;
  SetLength(Result, N);
  if N > 0 then
    Move(FData[FPos], Result[0], N);
  FPos := FPos + N;
end;

function TGzipFile.ReadAllBytes: TByteArray;
begin
  Result := ReadBytes(-1);
end;

function TGzipFile.ReadText: string;
var
  B: TByteArray;
  I: Integer;
begin
  B := ReadAllBytes;
  Result := '';
  SetLength(Result, Length(B));
  { the bytes as they are }
  for I := 0 to High(B) do
    Result[I + 1] := Chr(B[I]);
end;

procedure TGzipFile.WriteBytes(const Data: TByteArray);
var
  Ret, Produced: Integer;
  OutChunk: array[0..16383] of Byte;
begin
  if FMode <> 2 then
    raise EGzipError.Create('not writable');
  if FClosed then
    raise EGzipError.Create('write to closed file');
  { nothing to do, and no address of the first byte }
  if Length(Data) = 0 then
    Exit;
  { both count the data before it is packed }
  FCrc := Crc32Update(FCrc, Data, 0, Length(Data));
  FSize := FSize + UInt64(Length(Data));
  PZStream(FStrm)^.next_in := @Data[0];
  PZStream(FStrm)^.avail_in := Length(Data);
  { until zlib has taken all of it }
  while PZStream(FStrm)^.avail_in > 0 do
  begin
    PZStream(FStrm)^.next_out := @OutChunk[0];
    PZStream(FStrm)^.avail_out := SizeOf(OutChunk);
    Ret := deflate(PZStream(FStrm)^, Z_NO_FLUSH);
    if Ret <> 0 then
      raise EGzipError.Create(Format('deflate failed (%d)', [Ret]));
    Produced := SizeOf(OutChunk) - PZStream(FStrm)^.avail_out;
    if Produced > 0 then
      FStream.WriteBuffer(OutChunk[0], Produced);
  end;
end;

procedure TGzipFile.WriteText(const S: string);
var
  B: TByteArray;
  I: Integer;
begin
  SetLength(B, Length(S));
  for I := 1 to Length(S) do
    B[I - 1] := Byte(Ord(S[I]));
  WriteBytes(B);
end;

procedure TGzipFile.SeekFromStart(Offset: Int64);
begin
  if FMode <> 1 then
    { as in Python, one could only go forward there }
    raise EGzipError.Create('cannot seek in write mode');
  if Offset < 0 then
    raise EGzipError.Create(Format(
      'Negative seek position %d', [Offset]));
  { past the end means at the end }
  FPos := Offset;
  if FPos > Length(FData) then
    FPos := Length(FData);
end;

function TGzipFile.Tell: Int64;
begin
  if FMode = 1 then
    Result := FPos
  else
    Result := Int64(FSize);
end;

procedure TGzipFile.Close;
begin
  { a second call does nothing }
  if FClosed then
    Exit;
  FClosed := True;
  { the check and the size at the end }
  if FMode = 2 then
    FinishWrite;
  if FOwnStream and Assigned(FStream) then
  begin
    FStream.Free;
    FStream := nil;
  end;
end;

end.
