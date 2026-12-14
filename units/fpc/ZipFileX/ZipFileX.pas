unit ZipFileX;

{ ZipFileX - Free Pascal port of Python's zipfile module
  (subset).

  Translated from CPython Lib/zipfile.py documented behaviour
  (3.12 branch, SHA 40533a4), probed against real CPython 3.12
  zipfile on 2026-12-11: archive reading (central directory,
  zip64 EOCD/extra-field reading, CRC verification, CPython
  error messages), writing (stored/deflated entries, local +
  central headers, DOS timestamps, archive comment), and the
  append mode. Deflate uses the FPC zlib unit; CRC32 comes
  from GzipX.

  Adaptations: archives are handled over a seekable TStream
  (CreateFromFile / CreateFromStream); there is no streaming
  read/write API, no encryption, and no bzip2/lzma methods
  (reading them raises the CPython 'That compression method
  is not supported' message). Writing never emits zip64
  records (entries are capped below 4 GiB / 65535 files);
  reading supports zip64 EOCD and extra fields. Dates for
  WriteFile come from the file mtime converted as UTC. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EZipError = class(Exception);
  EBadZipFile = class(EZipError);
  ELargeZipFile = class(EZipError);

const
  ZIP_STORED = 0;
  ZIP_DEFLATED = 8;

type
  TZipInfo = class
  public
    Filename: string;
    FileSize: Int64;
    CompressSize: Int64;
    CRC: UInt32;
    Year, Month, Day, Hour, Minute, Second: Integer;
    CompressType: Integer;
    ExternalAttr: UInt32;
    InternalAttr: Integer;
    CreateSystem: Integer;
    FlagBits: Integer;
    HeaderOffset: Int64;
    Comment: string;
    constructor Create(const Name: string);
    function DateTimeArray: TIntArray;
  end;

  TZipInfoArray = array of TZipInfo;

  TZipFile = class
  private
    FStream: TStream;
    FOwnStream: Boolean;
    FMode: Char;
    FCompression: Integer;
    FLevel: Integer;
    FEntries: TZipInfoArray;
    FComment: string;
    FClosed: Boolean;
    FAppendCentralOffset: Int64;
    FOpenedOk: Boolean;
    function FindInfo(const Name: string): TZipInfo;
    procedure ReadCentral;
    procedure WriteCentral;
    procedure WriteEntryData(const Info: TZipInfo;
      const Data: TByteArray);
  public
    constructor CreateFromFile(const Filename: string;
      Mode: Char = 'r'; Compression: Integer = ZIP_DEFLATED);
    constructor CreateFromStream(AStream: TStream;
      Mode: Char = 'r'; Compression: Integer = ZIP_DEFLATED);
    constructor CreateFromBytes(const Data: TByteArray);
    destructor Destroy; override;
    procedure NameList(out Names: TStringArray);
    procedure InfoList(out Infos: TZipInfoArray);
    function GetInfo(const Name: string): TZipInfo;
    function ReadBytes(const Name: string): TByteArray;
    function ReadBytesInfo(const Info: TZipInfo): TByteArray;
    function TestZip: string;
    procedure WriteStr(const ArcName: string;
      const Data: TByteArray;
      CompressType: Integer = -1);
    procedure WriteStrInfo(const Info: TZipInfo;
      const Data: TByteArray);
    procedure WriteFile(const RealPath: string;
      const ArcName: string = '');
    procedure Close;
    function GetClosed: Boolean;
    function GetComment: string;
    procedure SetComment(const S: string);
    property Closed: Boolean read GetClosed;
    property ArchiveComment: string read GetComment
      write SetComment;
    property Compression: Integer read FCompression
      write FCompression;
    property Level: Integer read FLevel write FLevel;
  end;

implementation

uses
  zlib, GzipX, DateUtils
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

{ ---- little-endian helpers over byte arrays ---- }

function Le16(const B: TByteArray; P: Integer): Integer;
begin
  Result := Integer(B[P]) or (Integer(B[P + 1]) shl 8);
end;

function Le32(const B: TByteArray; P: Integer): UInt32;
begin
  Result := UInt32(B[P]) or (UInt32(B[P + 1]) shl 8) or
    (UInt32(B[P + 2]) shl 16) or (UInt32(B[P + 3]) shl 24);
end;

function Le64(const B: TByteArray; P: Integer): UInt64;
begin
  Result := UInt64(Le32(B, P)) or (UInt64(Le32(B, P + 4)) shl 32);
end;

procedure Put16(var B: TByteArray; P: Integer; V: Integer);
begin
  B[P] := Byte(V and $FF);
  B[P + 1] := Byte((V shr 8) and $FF);
end;

procedure Put32(var B: TByteArray; P: Integer; V: UInt32);
begin
  B[P] := Byte(V and $FF);
  B[P + 1] := Byte((V shr 8) and $FF);
  B[P + 2] := Byte((V shr 16) and $FF);
  B[P + 3] := Byte((V shr 24) and $FF);
end;

procedure Put64(var B: TByteArray; P: Integer; V: UInt64);
begin
  Put32(B, P, UInt32(V and $FFFFFFFF));
  Put32(B, P + 4, UInt32(V shr 32));
end;

procedure AppendLe16(var B: TByteArray; V: Integer);
begin
  SetLength(B, Length(B) + 2);
  Put16(B, Length(B) - 2, V);
end;

procedure AppendLe32(var B: TByteArray; V: UInt32);
begin
  SetLength(B, Length(B) + 4);
  Put32(B, Length(B) - 4, V);
end;

procedure AppendBytes(var B: TByteArray; const Src: TByteArray);
var
  I: Integer;
begin
  SetLength(B, Length(B) + Length(Src));
  for I := 0 to High(Src) do
    B[Length(B) - Length(Src) + I] := Src[I];
end;

procedure AppendStrBytes(var B: TByteArray; const S: string);
var
  I: Integer;
begin
  SetLength(B, Length(B) + Length(S));
  for I := 1 to Length(S) do
    B[Length(B) - Length(S) + I - 1] := Byte(Ord(S[I]));
end;

function StrFromBytes(const B: TByteArray; Start,
  Count: Integer): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I + 1] := Chr(B[Start + I]);
end;

function BytesRepr(const B: TByteArray): string;
var
  I, V: Integer;
begin
  Result := 'b' + Chr(39);
  for I := 0 to High(B) do
  begin
    V := B[I];
    case V of
      39: Result := Result + Chr(92) + Chr(39);
      92: Result := Result + Chr(92) + Chr(92);
      10: Result := Result + Chr(92) + 'n';
      13: Result := Result + Chr(92) + 'r';
      9: Result := Result + Chr(92) + 't';
    else
      if (V >= 32) and (V < 127) then
        Result := Result + Chr(V)
      else
        Result := Result + Format('\x%.2x', [V]);
    end;
  end;
  Result := Result + Chr(39);
end;

function QuoteRepr(const S: string): string;
begin
  Result := Chr(39) + S + Chr(39);
end;

{ ---- DOS date/time conversion ---- }

procedure DosSplit(DateWord, TimeWord: Integer;
  Info: TZipInfo);
begin
  Info.Year := ((DateWord shr 9) and $7F) + 1980;
  Info.Month := (DateWord shr 5) and $F;
  Info.Day := DateWord and $1F;
  Info.Hour := (TimeWord shr 11) and $1F;
  Info.Minute := (TimeWord shr 5) and $3F;
  Info.Second := (TimeWord and $1F) * 2;
end;

procedure DosJoin(const Info: TZipInfo;
  out DateWord, TimeWord: Integer);
var
  Y, Mo, D, H, Mi, S: Integer;
begin
  Y := Info.Year;
  Mo := Info.Month;
  D := Info.Day;
  H := Info.Hour;
  Mi := Info.Minute;
  S := Info.Second;
  if (Y < 1980) or (Y > 2107) or (Mo < 1) or (Mo > 12) or
    (D < 1) or (D > 31) or (H < 0) or (H > 23) or
    (Mi < 0) or (Mi > 59) or (S < 0) or (S > 59) then
    raise EZipError.Create(Format(
      'Invalid date_time tuple: (%d, %d, %d, %d, %d, %d)',
      [Y, Mo, D, H, Mi, S]));
  DateWord := ((Y - 1980) shl 9) or (Mo shl 5) or D;
  TimeWord := (H shl 11) or (Mi shl 5) or (S div 2);
end;

{ ---- deflate helpers ---- }

function DeflateRaw(const Data: TByteArray; Level: Integer): TByteArray;
var
  Strm: z_stream;
  Ret, Produced: Integer;
  Chunk: array[0..16383] of Byte;
begin
  Result := nil;
  FillChar(Strm, SizeOf(Strm), 0);
  Ret := deflateInit2_(Strm, Level, Z_DEFLATED, -15, 8,
    Z_DEFAULT_STRATEGY, zlibVersion, SizeOf(Strm));
  if Ret <> 0 then
    raise EZipError.Create(Format('deflateInit failed (%d)', [Ret]));
  try
    if Length(Data) > 0 then
    begin
      Strm.next_in := @Data[0];
      Strm.avail_in := Length(Data);
    end;
    repeat
      Strm.next_out := @Chunk[0];
      Strm.avail_out := SizeOf(Chunk);
      Ret := deflate(Strm, Z_FINISH);
      Produced := SizeOf(Chunk) - Strm.avail_out;
      if Produced > 0 then
      begin
        SetLength(Result, Length(Result) + Produced);
        Move(Chunk[0], Result[Length(Result) - Produced], Produced);
      end;
    until Ret = Z_STREAM_END;
  finally
    deflateEnd(Strm);
  end;
end;

function InflateRaw(const Data: TByteArray): TByteArray;
var
  Strm: z_stream;
  Ret, Produced: Integer;
  Chunk: array[0..16383] of Byte;
begin
  Result := nil;
  FillChar(Strm, SizeOf(Strm), 0);
  Ret := inflateInit2_(Strm, -15, zlibVersion, SizeOf(Strm));
  if Ret <> 0 then
    raise EZipError.Create(Format('inflateInit failed (%d)', [Ret]));
  try
    if Length(Data) > 0 then
    begin
      Strm.next_in := @Data[0];
      Strm.avail_in := Length(Data);
    end;
    while True do
    begin
      Strm.next_out := @Chunk[0];
      Strm.avail_out := SizeOf(Chunk);
      Ret := inflate(Strm, Z_NO_FLUSH);
      Produced := SizeOf(Chunk) - Strm.avail_out;
      if Produced > 0 then
      begin
        SetLength(Result, Length(Result) + Produced);
        Move(Chunk[0], Result[Length(Result) - Produced], Produced);
      end;
      if Ret = Z_STREAM_END then
        Break;
      if Ret = Z_BUF_ERROR then
      begin
        if Strm.avail_in = 0 then
          raise EZipError.Create('Truncated file header');
        Continue;
      end;
      if Ret <> Z_OK then
        raise EZipError.Create(Format(
          'Error %d while decompressing data', [Ret]));
      if (Strm.avail_in = 0) and (Produced = 0) then
        raise EZipError.Create('Truncated file header');
    end;
  finally
    inflateEnd(Strm);
  end;
end;

{ ---- ZipInfo ---- }

constructor TZipInfo.Create(const Name: string);
begin
  inherited Create;
  Filename := Name;
  FileSize := 0;
  CompressSize := 0;
  CRC := 0;
  Year := 1980;
  Month := 1;
  Day := 1;
  Hour := 0;
  Minute := 0;
  Second := 0;
  CompressType := ZIP_STORED;
  ExternalAttr := UInt32($180) shl 16; { 0o600 << 16 }
  InternalAttr := 0;
  CreateSystem := 3;
  FlagBits := 0;
  HeaderOffset := 0;
  Comment := '';
end;

function TZipInfo.DateTimeArray: TIntArray;
begin
  Result := nil;
  SetLength(Result, 6);
  Result[0] := Year;
  Result[1] := Month;
  Result[2] := Day;
  Result[3] := Hour;
  Result[4] := Minute;
  Result[5] := Second;
end;

{ ---- stream helpers ---- }

procedure StreamSeekTo(S: TStream; Pos: Int64);
begin
  S.Seek(Pos, soFromBeginning);
end;

function StreamReadBytes(S: TStream; Count: Integer): TByteArray;
var
  Got: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  if Count > 0 then
  begin
    Got := S.Read(Result[0], Count);
    SetLength(Result, Got);
  end;
end;

function StreamReadAllBytes(S: TStream): TByteArray;
var
  StartPos: Int64;
begin
  StartPos := S.Position;
  Result := nil;
  SetLength(Result, S.Size - StartPos);
  if Length(Result) > 0 then
    S.ReadBuffer(Result[0], Length(Result));
end;

{ ---- ZipFile ---- }

constructor TZipFile.CreateFromStream(AStream: TStream;
  Mode: Char = 'r'; Compression: Integer = ZIP_DEFLATED);
begin
  inherited Create;
  FStream := AStream;
  FOwnStream := False;
  FMode := Mode;
  FCompression := Compression;
  FLevel := -1;
  FEntries := nil;
  FComment := '';
  FClosed := False;
  FAppendCentralOffset := -1;
  if not (Mode in ['r', 'w', 'x', 'a']) then
    raise EZipError.Create(
      'Mode should be ''r'', ''w'', ''x'', or ''a''');
  case Mode of
    'r':
      ReadCentral;
    'w':
      begin
        StreamSeekTo(FStream, 0);
        FStream.Size := 0;
      end;
    'x':
      begin
        StreamSeekTo(FStream, 0);
        if FStream.Size > 0 then
          raise EZipError.Create(
            'File exists (x mode on non-empty stream)');
        FStream.Size := 0;
      end;
    'a':
      begin
        if FStream.Size = 0 then
        begin
          { treat as write }
        end
        else
        begin
          ReadCentral;
          if FAppendCentralOffset >= 0 then
          begin
            StreamSeekTo(FStream, FAppendCentralOffset);
            FStream.Size := FAppendCentralOffset;
          end;
        end;
      end;
  end;
  FOpenedOk := True;
end;

constructor TZipFile.CreateFromFile(const Filename: string;
  Mode: Char = 'r'; Compression: Integer = ZIP_DEFLATED);
var
  FS: TFileStream;
begin
  inherited Create;
  FStream := nil;
  FOwnStream := True;
  FMode := Mode;
  FCompression := Compression;
  FLevel := -1;
  FEntries := nil;
  FComment := '';
  FClosed := False;
  FAppendCentralOffset := -1;
  FOpenedOk := False;
  if not (Mode in ['r', 'w', 'x', 'a']) then
    raise EZipError.Create(
      'Mode should be ''r'', ''w'', ''x'', or ''a''');
  if Mode = 'x' then
  begin
    if FileExists(Filename) then
      raise EZipError.Create(Format(
        '[Errno 17] File exists: %s', [QuoteRepr(Filename)]));
    FS := TFileStream.Create(Filename, fmCreate);
  end
  else if Mode = 'r' then
  begin
    if not FileExists(Filename) then
      raise EZipError.Create(Format(
        '[Errno 2] No such file or directory: %s',
        [QuoteRepr(Filename)]));
    FS := TFileStream.Create(Filename,
      fmOpenRead or fmShareDenyNone);
  end
  else if Mode = 'a' then
  begin
    if FileExists(Filename) then
      FS := TFileStream.Create(Filename, fmOpenReadWrite)
    else
      FS := TFileStream.Create(Filename, fmCreate);
  end
  else
    FS := TFileStream.Create(Filename, fmCreate);
  FStream := FS;
  try
    case Mode of
      'r': ReadCentral;
      'a':
        if FS.Size > 0 then
        begin
          ReadCentral;
          if FAppendCentralOffset >= 0 then
          begin
            StreamSeekTo(FStream, FAppendCentralOffset);
            FStream.Size := FAppendCentralOffset;
          end;
        end;
    end;
  except
    FS.Free;
    FStream := nil;
    raise;
  end;
  FOpenedOk := True;
end;

constructor TZipFile.CreateFromBytes(const Data: TByteArray);
var
  MS: TMemoryStream;
begin
  MS := TMemoryStream.Create;
  if Length(Data) > 0 then
    MS.WriteBuffer(Data[0], Length(Data));
  MS.Position := 0;
  try
    CreateFromStream(MS, 'r');
  except
    MS.Free;
    raise;
  end;
  FOwnStream := True;
end;

destructor TZipFile.Destroy;
begin
  try
    Close;
  except
    on E: Exception do
      ;
  end;
  inherited Destroy;
end;

function TZipFile.GetClosed: Boolean;
begin
  Result := FClosed;
end;

function TZipFile.GetComment: string;
begin
  Result := FComment;
end;

procedure TZipFile.SetComment(const S: string);
begin
  FComment := S;
end;

procedure TZipFile.ReadCentral;
var
  AllData: TByteArray;
  Size, EocdPos, I: Integer;
  TotalEntries, CdSize, CdOffset: Int64;
  CommentLen: Integer;
  DiskNo, CdDisk, EntriesDisk: Integer;
  P: Integer;
  Sig: UInt32;
  Info: TZipInfo;
  NameLen, ExtraLen, CommentLen2, Method, Flags: Integer;
  CrcV, CompSize, FileSize: UInt32;
  DateW, TimeW: Integer;
  ExtAttr, IntAttr: UInt32;
  LocalOffset: Int64;
  MadeBy: Integer;
  Zip64Extra: TByteArray;
  ExtraPos, ExtraId, ExtraSize: Integer;
  LFileSize, LCompSize, LLocalOffset: Int64;
  ZP: Integer;
begin
  FStream.Position := 0;
  AllData := StreamReadAllBytes(FStream);
  Size := Length(AllData);
  EocdPos := -1;
  { scan backwards for EOCD signature }
  I := Size - 22;
  while I >= 0 do
  begin
    if (AllData[I] = $50) and (AllData[I + 1] = $4B) and
      (AllData[I + 2] = $05) and (AllData[I + 3] = $06) then
    begin
      CommentLen := Le16(AllData, I + 20);
      if I + 22 + CommentLen = Size then
      begin
        EocdPos := I;
        Break;
      end;
    end;
    Dec(I);
  end;
  if EocdPos < 0 then
    raise EBadZipFile.Create('File is not a zip file');
  DiskNo := Le16(AllData, EocdPos + 4);
  CdDisk := Le16(AllData, EocdPos + 6);
  EntriesDisk := Le16(AllData, EocdPos + 8);
  TotalEntries := Le16(AllData, EocdPos + 10);
  CdSize := Le32(AllData, EocdPos + 12);
  CdOffset := Le32(AllData, EocdPos + 16);
  CommentLen := Le16(AllData, EocdPos + 20);
  FComment := StrFromBytes(AllData, EocdPos + 22, CommentLen);
  if (TotalEntries = $FFFF) or (CdSize = $FFFFFFFF) or
    (CdOffset = $FFFFFFFF) then
  begin
    { zip64: locator is the 20 bytes before EOCD }
    if EocdPos < 20 then
      raise EBadZipFile.Create('File is not a zip file');
    P := EocdPos - 20;
    if (AllData[P] <> $50) or (AllData[P + 1] <> $4B) or
      (AllData[P + 2] <> $06) or (AllData[P + 3] <> $07) then
      raise EBadZipFile.Create('File is not a zip file');
    CdOffset := Int64(Le64(AllData, P + 8));
    P := Integer(CdOffset);
    if (P + 56 > Size) or (AllData[P] <> $50) or
      (AllData[P + 1] <> $4B) or (AllData[P + 2] <> $06) or
      (AllData[P + 3] <> $06) then
      raise EBadZipFile.Create('File is not a zip file');
    TotalEntries := Int64(Le64(AllData, P + 32));
    CdSize := Int64(Le64(AllData, P + 40));
    CdOffset := Int64(Le64(AllData, P + 48));
  end;
  FAppendCentralOffset := CdOffset;
  FEntries := nil;
  P := Integer(CdOffset);
  for I := 0 to TotalEntries - 1 do
  begin
    if P + 46 > Size then
      raise EBadZipFile.Create('Bad magic number for file header');
    Sig := Le32(AllData, P);
    if Sig <> $02014B50 then
      raise EBadZipFile.Create('Bad magic number for file header');
    MadeBy := Le16(AllData, P + 4);
    Flags := Le16(AllData, P + 8);
    Method := Le16(AllData, P + 10);
    TimeW := Le16(AllData, P + 12);
    DateW := Le16(AllData, P + 14);
    CrcV := Le32(AllData, P + 16);
    CompSize := Le32(AllData, P + 20);
    FileSize := Le32(AllData, P + 24);
    NameLen := Le16(AllData, P + 28);
    ExtraLen := Le16(AllData, P + 30);
    CommentLen2 := Le16(AllData, P + 32);
    IntAttr := Le16(AllData, P + 36);
    ExtAttr := Le32(AllData, P + 38);
    LocalOffset := Le32(AllData, P + 42);
    if P + 46 + NameLen + ExtraLen + CommentLen2 > Size then
      raise EBadZipFile.Create('Bad magic number for file header');
    Info := TZipInfo.Create(
      StrFromBytes(AllData, P + 46, NameLen));
    Info.FlagBits := Flags;
    Info.CompressType := Method;
    Info.CRC := CrcV;
    Info.CompressSize := CompSize;
    Info.FileSize := FileSize;
    DosSplit(DateW, TimeW, Info);
    Info.InternalAttr := IntAttr;
    Info.ExternalAttr := ExtAttr;
    Info.CreateSystem := (MadeBy shr 8) and $FF;
    Info.HeaderOffset := LocalOffset;
    if CommentLen2 > 0 then
      Info.Comment := StrFromBytes(AllData,
        P + 46 + NameLen + ExtraLen, CommentLen2);
    { zip64 extra field overrides sentinel values in order:
      uncompressed, compressed, offset, disk }
    LFileSize := FileSize;
    LCompSize := CompSize;
    LLocalOffset := LocalOffset;
    Zip64Extra := nil;
    ExtraPos := P + 46 + NameLen;
    while ExtraPos + 4 <= P + 46 + NameLen + ExtraLen do
    begin
      ExtraId := Le16(AllData, ExtraPos);
      ExtraSize := Le16(AllData, ExtraPos + 2);
      if ExtraId = $0001 then
      begin
        Zip64Extra := Copy(AllData, ExtraPos + 4, ExtraSize);
        Break;
      end;
      ExtraPos := ExtraPos + 4 + ExtraSize;
    end;
    if Length(Zip64Extra) > 0 then
    begin
      ZP := 0;
      if FileSize = $FFFFFFFF then
      begin
        LFileSize := Int64(Le64(Zip64Extra, ZP));
        ZP := ZP + 8;
      end;
      if CompSize = $FFFFFFFF then
      begin
        LCompSize := Int64(Le64(Zip64Extra, ZP));
        ZP := ZP + 8;
      end;
      if LocalOffset = $FFFFFFFF then
      begin
        LLocalOffset := Int64(Le64(Zip64Extra, ZP));
        ZP := ZP + 8;
      end;
    end;
    Info.FileSize := LFileSize;
    Info.CompressSize := LCompSize;
    Info.HeaderOffset := LLocalOffset;
    SetLength(FEntries, Length(FEntries) + 1);
    FEntries[High(FEntries)] := Info;
    P := P + 46 + NameLen + ExtraLen + CommentLen2;
  end;
end;

function TZipFile.FindInfo(const Name: string): TZipInfo;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FEntries) do
    if FEntries[I].Filename = Name then
      Exit(FEntries[I]);
end;

procedure TZipFile.NameList(out Names: TStringArray);
var
  I: Integer;
begin
  Names := nil;
  SetLength(Names, Length(FEntries));
  for I := 0 to High(FEntries) do
    Names[I] := FEntries[I].Filename;
end;

procedure TZipFile.InfoList(out Infos: TZipInfoArray);
var
  I: Integer;
begin
  Infos := nil;
  SetLength(Infos, Length(FEntries));
  for I := 0 to High(FEntries) do
    Infos[I] := FEntries[I];
end;

function TZipFile.GetInfo(const Name: string): TZipInfo;
begin
  Result := FindInfo(Name);
  if Result = nil then
    raise EZipError.Create(Format(
      'There is no item named %s in the archive',
      [QuoteRepr(Name)]));
end;

function TZipFile.ReadBytesInfo(const Info: TZipInfo): TByteArray;
var
  AllData: TByteArray;
  P, NameLen, ExtraLen, Flags, Method: Integer;
  LocalName: string;
  CompData: TByteArray;
begin
  if FClosed then
    raise EZipError.Create(
      'Attempt to use ZIP archive that was already closed');
  FStream.Position := 0;
  AllData := StreamReadAllBytes(FStream);
  P := Integer(Info.HeaderOffset);
  if (P + 30 > Length(AllData)) or
    (Le32(AllData, P) <> $04034B50) then
    raise EBadZipFile.Create('Bad magic number for file header');
  Flags := Le16(AllData, P + 6);
  Method := Le16(AllData, P + 8);
  NameLen := Le16(AllData, P + 26);
  ExtraLen := Le16(AllData, P + 28);
  LocalName := StrFromBytes(AllData, P + 30, NameLen);
  if LocalName <> Info.Filename then
    raise EBadZipFile.Create(Format(
      'File name in directory %s and header %s differ.',
      [QuoteRepr(Info.Filename),
       BytesRepr(Copy(AllData, P + 30, NameLen))]));
  if (Flags and 1) <> 0 then
    raise EZipError.Create(Format(
      'File %s is encrypted, password required for extraction',
      [QuoteRepr(Info.Filename)]));
  if (Method <> ZIP_STORED) and (Method <> ZIP_DEFLATED) then
    raise EZipError.Create(
      'That compression method is not supported');
  P := P + 30 + NameLen + ExtraLen;
  if P + Info.CompressSize > Length(AllData) then
    raise EBadZipFile.Create('Truncated file header');
  CompData := Copy(AllData, P, Integer(Info.CompressSize));
  if Method = ZIP_STORED then
    Result := CompData
  else
    Result := InflateRaw(CompData);
  if Crc32Of(Result) <> Info.CRC then
    raise EBadZipFile.Create(Format(
      'Bad CRC-32 for file %s', [QuoteRepr(Info.Filename)]));
end;

function TZipFile.ReadBytes(const Name: string): TByteArray;
begin
  Result := ReadBytesInfo(GetInfo(Name));
end;

function TZipFile.TestZip: string;
var
  I: Integer;
  Tmp: TByteArray;
begin
  Result := '';
  for I := 0 to High(FEntries) do
  begin
    try
      Tmp := ReadBytesInfo(FEntries[I]);
      Tmp := nil;
    except
      on E: Exception do
        Exit(FEntries[I].Filename);
    end;
  end;
end;

function HasNonAscii(const S: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to Length(S) do
    if Ord(S[I]) > 127 then
      Exit(True);
end;

procedure TZipFile.WriteEntryData(const Info: TZipInfo;
  const Data: TByteArray);
var
  CompData: TByteArray;
  Local: TByteArray;
  DateW, TimeW: Integer;
  NameBytes: TByteArray;
  Lvl: Integer;
begin
  if (Info.CompressType <> ZIP_STORED) and
    (Info.CompressType <> ZIP_DEFLATED) then
    raise EZipError.Create(
      'That compression method is not supported');
  if Length(Data) >= $FFFFFFFF then
    raise ELargeZipFile.Create(
      'zip64 support is not available on write');
  if Info.CompressType = ZIP_DEFLATED then
  begin
    if FLevel < 0 then
      Lvl := 6
    else
      Lvl := FLevel;
    CompData := DeflateRaw(Data, Lvl);
  end
  else
    CompData := Data;
  DosJoin(Info, DateW, TimeW);
  Info.CRC := Crc32Of(Data);
  Info.FileSize := Length(Data);
  Info.CompressSize := Length(CompData);
  Info.HeaderOffset := FStream.Position;
  NameBytes := nil;
  AppendStrBytes(NameBytes, Info.Filename);
  { local header }
  Local := nil;
  AppendLe32(Local, $04034B50);
  AppendLe16(Local, 20);
  AppendLe16(Local, Info.FlagBits);
  AppendLe16(Local, Info.CompressType);
  AppendLe16(Local, TimeW);
  AppendLe16(Local, DateW);
  AppendLe32(Local, Info.CRC);
  AppendLe32(Local, UInt32(Length(CompData)));
  AppendLe32(Local, UInt32(Length(Data)));
  AppendLe16(Local, Length(Info.Filename));
  AppendLe16(Local, 0);
  AppendBytes(Local, NameBytes);
  FStream.WriteBuffer(Local[0], Length(Local));
  if Length(CompData) > 0 then
    FStream.WriteBuffer(CompData[0], Length(CompData));
end;

procedure TZipFile.WriteStr(const ArcName: string;
  const Data: TByteArray; CompressType: Integer = -1);
var
  Info: TZipInfo;
  DT: TDateTime;
  MSecTmp, YW, MoW, DW, HW, MiW, SW: Word;
begin
  if FClosed then
    raise EZipError.Create(
      'Attempt to write to ZIP archive that was already closed');
  if FMode = 'r' then
    raise EZipError.Create(
      'Attempt to write to a read-only ZIP archive');
  Info := TZipInfo.Create(ArcName);
  DT := Now;
  DecodeDateTime(DT, YW, MoW, DW, HW, MiW, SW, MSecTmp);
  Info.Year := YW;
  Info.Month := MoW;
  Info.Day := DW;
  Info.Hour := HW;
  Info.Minute := MiW;
  Info.Second := SW;
  if CompressType >= 0 then
    Info.CompressType := CompressType
  else
    Info.CompressType := FCompression;
  { CPython ZipInfo default uses the 1980 epoch for writestr
    with a bare name? No: writestr stamps current time. }
  if HasNonAscii(ArcName) then
    Info.FlagBits := Info.FlagBits or $800;
  WriteEntryData(Info, Data);
  SetLength(FEntries, Length(FEntries) + 1);
  FEntries[High(FEntries)] := Info;
end;

procedure TZipFile.WriteStrInfo(const Info: TZipInfo;
  const Data: TByteArray);
begin
  if FClosed then
    raise EZipError.Create(
      'Attempt to write to ZIP archive that was already closed');
  if FMode = 'r' then
    raise EZipError.Create(
      'Attempt to write to a read-only ZIP archive');
  if HasNonAscii(Info.Filename) then
    Info.FlagBits := Info.FlagBits or $800;
  WriteEntryData(Info, Data);
  SetLength(FEntries, Length(FEntries) + 1);
  FEntries[High(FEntries)] := Info;
end;

procedure TZipFile.WriteFile(const RealPath: string;
  const ArcName: string = '');
var
  Arc: string;
  Info: TZipInfo;
  Data: TByteArray;
  FS: TFileStream;
  {$IFDEF UNIX}
  St: BaseUnix.Stat;
  {$ENDIF}
  DT: TDateTime;
  MSecTmp, YW, MoW, DW, HW, MiW, SW: Word;
begin
  if FClosed then
    raise EZipError.Create(
      'Attempt to write to ZIP archive that was already closed');
  if FMode = 'r' then
    raise EZipError.Create(
      'Attempt to write to a read-only ZIP archive');
  Arc := ArcName;
  if Arc = '' then
    Arc := ExtractFileName(RealPath);
  Info := TZipInfo.Create(Arc);
  {$IFDEF UNIX}
  if BaseUnix.FpStat(RealPath, St) = 0 then
  begin
    Info.ExternalAttr := UInt32(St.st_mode) shl 16;
    DT := UnixToDateTime(St.st_mtime);
    DecodeDateTime(DT, YW, MoW, DW, HW, MiW, SW, MSecTmp);
    Info.Year := YW;
    Info.Month := MoW;
    Info.Day := DW;
    Info.Hour := HW;
    Info.Minute := MiW;
    Info.Second := SW;
    if (St.st_mode and $F000) = $4000 then
    begin
      if (Length(Arc) = 0) or (Arc[Length(Arc)] <> '/') then
        Info.Filename := Arc + '/';
      Info.ExternalAttr := Info.ExternalAttr or $10;
      Info.CompressType := ZIP_STORED;
      WriteEntryData(Info, nil);
      SetLength(FEntries, Length(FEntries) + 1);
      FEntries[High(FEntries)] := Info;
      Exit;
    end;
  end;
  {$ELSE}
  if FileAge(RealPath, DT) then
  begin
    DecodeDateTime(DT, YW, MoW, DW, HW, MiW, SW, MSecTmp);
    Info.Year := YW;
    Info.Month := MoW;
    Info.Day := DW;
    Info.Hour := HW;
    Info.Minute := MiW;
    Info.Second := SW;
  end;
  if DirectoryExists(RealPath) then
  begin
    { S_IFDIR|0o777 in the high word plus the MS-DOS directory bit. }
    Info.ExternalAttr := (UInt32($41FF) shl 16) or $10;
    if (Length(Arc) = 0) or (Arc[Length(Arc)] <> '/') then
      Info.Filename := Arc + '/';
    Info.CompressType := ZIP_STORED;
    WriteEntryData(Info, nil);
    SetLength(FEntries, Length(FEntries) + 1);
    FEntries[High(FEntries)] := Info;
    Exit;
  end;
  Info.ExternalAttr := UInt32($81B6) shl 16;
  {$ENDIF}
  Info.CompressType := FCompression;
  FS := TFileStream.Create(RealPath, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Data, FS.Size);
    if FS.Size > 0 then
      FS.ReadBuffer(Data[0], FS.Size);
  finally
    FS.Free;
  end;
  if HasNonAscii(Info.Filename) then
    Info.FlagBits := Info.FlagBits or $800;
  WriteEntryData(Info, Data);
  SetLength(FEntries, Length(FEntries) + 1);
  FEntries[High(FEntries)] := Info;
end;

procedure TZipFile.WriteCentral;
var
  Central, EOCD: TByteArray;
  I, DateW, TimeW: Integer;
  CdStart: Int64;
  MadeBy: Integer;
begin
  CdStart := FStream.Position;
  Central := nil;
  for I := 0 to High(FEntries) do
  begin
    DosJoin(FEntries[I], DateW, TimeW);
    MadeBy := (FEntries[I].CreateSystem shl 8) or 20;
    AppendLe32(Central, $02014B50);
    AppendLe16(Central, MadeBy);
    AppendLe16(Central, 20);
    AppendLe16(Central, FEntries[I].FlagBits);
    AppendLe16(Central, FEntries[I].CompressType);
    AppendLe16(Central, TimeW);
    AppendLe16(Central, DateW);
    AppendLe32(Central, FEntries[I].CRC);
    AppendLe32(Central, UInt32(FEntries[I].CompressSize));
    AppendLe32(Central, UInt32(FEntries[I].FileSize));
    AppendLe16(Central, Length(FEntries[I].Filename));
    AppendLe16(Central, 0);
    AppendLe16(Central, Length(FEntries[I].Comment));
    AppendLe16(Central, 0);
    AppendLe16(Central, FEntries[I].InternalAttr);
    AppendLe32(Central, FEntries[I].ExternalAttr);
    AppendLe32(Central, UInt32(FEntries[I].HeaderOffset));
    AppendStrBytes(Central, FEntries[I].Filename);
    AppendStrBytes(Central, FEntries[I].Comment);
  end;
  if Length(Central) > 0 then
    FStream.WriteBuffer(Central[0], Length(Central));
  { EOCD }
  EOCD := nil;
  AppendLe32(EOCD, $06054B50);
  AppendLe16(EOCD, 0);
  AppendLe16(EOCD, 0);
  AppendLe16(EOCD, Length(FEntries));
  AppendLe16(EOCD, Length(FEntries));
  AppendLe32(EOCD, UInt32(Length(Central)));
  AppendLe32(EOCD, UInt32(CdStart));
  AppendLe16(EOCD, Length(FComment));
  AppendStrBytes(EOCD, FComment);
  FStream.WriteBuffer(EOCD[0], Length(EOCD));
end;

procedure TZipFile.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  if (FMode in ['w', 'x', 'a']) and FOpenedOk then
    WriteCentral;
  if FOwnStream and Assigned(FStream) then
  begin
    FStream.Free;
    FStream := nil;
  end;
end;

end.
