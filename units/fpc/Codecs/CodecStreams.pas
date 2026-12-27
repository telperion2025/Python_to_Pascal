unit CodecStreams;

{ CodecStreams - the streams of Python's codecs module.

  Translated from CPython 3.12.13 Lib/codecs.py (StreamWriter, StreamReader,
  StreamReaderWriter, StreamRecoder, open, EncodedFile, getreader, getwriter,
  iterencode, iterdecode), the classes StreamReader and StreamWriter of the
  modules in Lib/encodings, and MultibyteStreamReader and
  MultibyteStreamWriter of Modules/cjkcodecs/multibytecodec.c. See NOTICE.md
  for attribution (PSF-2.0; full license text in LICENSE-PSF.txt).

  It is a unit of its own, so that Codecs does not need PyIO.

      F := CodecStreams.OpenFile('names.txt', 'w', 'utf-16');
      F.Write('Zo'#$C3#$AB);
      F.Free;

  Adaptations:
    - The stream below is a TBinaryIOBase of the unit PyIO, such as the result
      of PyIO.OpenBinary, or a TBytesIO. Other methods of the stream, which
      Python finds through the wrapper, are reached by the property Stream.
    - A string carries text in UTF-8, with sizes in characters, or the bytes
      of a codec from bytes to bytes such as hex; IsText tells which.
    - getreader() and getwriter() give a class in Python. Here NewReader and
      NewWriter make the object at once.
    - A wrapper does not free the stream unless OwnsStream is set, as
      OpenFile does. Close closes the stream, like leaving a "with" block.
    - open() without an encoding is PyIO.IoOpen.
    - iterencode() and iterdecode() take and give arrays; an empty result of
      a step is left out, as in Python. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Codecs, CjkCodecs, PyIO;

const
  { None for the size of a line }
  cNoSize = Low(Integer);

type
  TStreamReader = class;

  TStreamLineEnumerator = class
  private
    FReadLine: function: string of object;
    FLine: string;
  public
    function MoveNext: Boolean;
    property Current: string read FLine;
  end;

  { StreamWriter }
  TStreamWriter = class
  private
    FStream: TBinaryIOBase;
    FCodec: TCodec;
    FErrors: string;
    { the codec that goes on after a mark at the begin }
    FNext: TCodec;
  protected
    { encode(input, errors), with the states of utf-16, utf-32 and
      utf-8-sig }
    function Encode(const Obj: string): TByteArray; virtual;
  public
    constructor Create(AStream: TBinaryIOBase; ACodec: TCodec;
      const AErrors: string = 'strict'); virtual;
    procedure Write(const Obj: string); virtual;
    procedure WriteLines(const Lines: array of string); virtual;
    procedure Reset; virtual;
    procedure Seek(Offset: Int64; Whence: Integer = PyIO.SEEK_SET);
    procedure Close;
    property Stream: TBinaryIOBase read FStream;
    property Errors: string read FErrors;
  end;

  { MultibyteStreamWriter }
  TMultibyteStreamWriter = class(TStreamWriter)
  private
    FEncoder: TIncrementalEncoder;
  protected
    function Encode(const Obj: string): TByteArray; override;
  public
    constructor Create(AStream: TBinaryIOBase; ACodec: TCodec;
      const AErrors: string = 'strict'); override;
    destructor Destroy; override;
    procedure WriteLines(const Lines: array of string); override;
    { writes what waits for the next character }
    procedure Reset; override;
  end;

  { StreamReader }
  TStreamReader = class
  private
    FStream: TBinaryIOBase;
    FCodec: TCodec;
    FErrors: string;
    FNext: TCodec;
    FByteBuffer: TByteArray;
    FCharBuffer: string;
    FLineBuffer: TStringArray;
    function GetIsText: Boolean;
    function SplitLines(const S: string; KeepEnds: Boolean): TStringArray;
    function CountOf(const S: string): Integer;
    procedure CutFirst(Count: Integer; out First: string);
    function NextLine: string;
  protected
    { decode(input, errors): what is not used up waits for more }
    function Decode(const Data: TByteArray; out Consumed: Integer): string;
      virtual;
  public
    constructor Create(AStream: TBinaryIOBase; ACodec: TCodec;
      const AErrors: string = 'strict'); virtual;
    { Size is the number of bytes to read at a time, Chars that of the
      characters to return at most }
    function Read(Size: Integer = -1; Chars: Integer = -1;
      FirstLine: Boolean = False): string; virtual;
    function ReadLine(Size: Integer = cNoSize;
      KeepEnds: Boolean = True): string; virtual;
    function ReadLines(SizeHint: Integer = cNoSize;
      KeepEnds: Boolean = True): TStringArray; virtual;
    procedure Reset; virtual;
    procedure Seek(Offset: Int64; Whence: Integer = PyIO.SEEK_SET);
    procedure Close;
    function GetEnumerator: TStreamLineEnumerator;
    property Stream: TBinaryIOBase read FStream;
    property Errors: string read FErrors;
    property IsText: Boolean read GetIsText;
  end;

  { MultibyteStreamReader. Chars, FirstLine and KeepEnds do not exist
    there and have no effect }
  TMultibyteStreamReader = class(TStreamReader)
  private
    FDecoder: TIncrementalDecoder;
    procedure DropPending;
    function IRead(ByLine: Boolean; SizeHint: Integer): string;
  public
    constructor Create(AStream: TBinaryIOBase; ACodec: TCodec;
      const AErrors: string = 'strict'); override;
    destructor Destroy; override;
    function Read(Size: Integer = -1; Chars: Integer = -1;
      FirstLine: Boolean = False): string; override;
    function ReadLine(Size: Integer = cNoSize;
      KeepEnds: Boolean = True): string; override;
    function ReadLines(SizeHint: Integer = cNoSize;
      KeepEnds: Boolean = True): TStringArray; override;
    procedure Reset; override;
  end;

  { StreamReaderWriter }
  TStreamReaderWriter = class
  private
    FStream: TBinaryIOBase;
    FReader: TStreamReader;
    FWriter: TStreamWriter;
    FEncoding, FErrors: string;
    FOwnsStream: Boolean;
  public
    { ACodec stands for both classes of a CodecInfo }
    constructor Create(AStream: TBinaryIOBase; ACodec: TCodec;
      const AErrors: string = 'strict');
    destructor Destroy; override;
    function Read(Size: Integer = -1): string;
    function ReadLine(Size: Integer = cNoSize): string;
    function ReadLines(SizeHint: Integer = cNoSize): TStringArray;
    procedure Write(const Data: string);
    procedure WriteLines(const Lines: array of string);
    procedure Reset;
    procedure Seek(Offset: Int64; Whence: Integer = PyIO.SEEK_SET);
    procedure Close;
    function GetEnumerator: TStreamLineEnumerator;
    property Stream: TBinaryIOBase read FStream;
    property Reader: TStreamReader read FReader;
    property Writer: TStreamWriter read FWriter;
    { 'unknown', unless OpenFile has made the object }
    property Encoding: string read FEncoding write FEncoding;
    property Errors: string read FErrors;
    property OwnsStream: Boolean read FOwnsStream write FOwnsStream;
  end;

  { StreamRecoder: the data are in one encoding, the stream in another }
  TStreamRecoder = class
  private
    FStream: TBinaryIOBase;
    FData: TCodec;
    FReader: TStreamReader;
    FWriter: TStreamWriter;
    FErrors, FDataEncoding, FFileEncoding: string;
    FOwnsStream: Boolean;
    function EncodeData(const S: string): string;
    function DecodeData(const S: string): string;
    function NextLine: string;
  public
    constructor Create(AStream: TBinaryIOBase; AData, AFile: TCodec;
      const AErrors: string = 'strict');
    destructor Destroy; override;
    function Read(Size: Integer = -1): string;
    function ReadLine(Size: Integer = cNoSize): string;
    function ReadLines(SizeHint: Integer = cNoSize): TStringArray;
    procedure Write(const Data: string);
    procedure WriteLines(const Lines: array of string);
    procedure Reset;
    procedure Seek(Offset: Int64; Whence: Integer = PyIO.SEEK_SET);
    procedure Close;
    function GetEnumerator: TStreamLineEnumerator;
    property Stream: TBinaryIOBase read FStream;
    property Reader: TStreamReader read FReader;
    property Writer: TStreamWriter read FWriter;
    property DataEncoding: string read FDataEncoding write FDataEncoding;
    property FileEncoding: string read FFileEncoding write FFileEncoding;
    property Errors: string read FErrors;
    property OwnsStream: Boolean read FOwnsStream write FOwnsStream;
  end;

{ getreader(encoding)(stream, errors) }
function NewReader(const Encoding: string; Stream: TBinaryIOBase;
  const Errors: string = 'strict'): TStreamReader;
{ getwriter(encoding)(stream, errors) }
function NewWriter(const Encoding: string; Stream: TBinaryIOBase;
  const Errors: string = 'strict'): TStreamWriter;
{ codecs.open(); the file is opened in a binary mode }
function OpenFile(const FileName, Mode, Encoding: string;
  const Errors: string = 'strict';
  Buffering: Integer = -1): TStreamReaderWriter;
{ codecs.EncodedFile(); FileEncoding '' is DataEncoding }
function EncodedFile(Stream: TBinaryIOBase; const DataEncoding: string;
  const FileEncoding: string = '';
  const Errors: string = 'strict'): TStreamRecoder;
function IterEncode(const Items: array of string; const Encoding: string;
  const Errors: string = 'strict'): TBytesList;
function IterDecode(const Items: array of TByteArray;
  const Encoding: string; const Errors: string = 'strict'): TStringArray;

implementation

uses
  PyStr;

function StrOf(const B: TByteArray): string;
begin
  Result := '';
  if Length(B) > 0 then
    SetString(Result, PAnsiChar(@B[0]), Length(B));
end;

function BytesOf(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

{ rot_13 goes from text to text }
function IsRot13(C: TCodec): Boolean;
begin
  Result := (C is TTextCodec) and (C.Name = 'rot-13');
end;

procedure NotBytes;
begin
  { DOWNPORT: raise -> error code }
  raise EPyTypeError.Create('a bytes-like object is required, not ''str''');
end;

procedure CheckStrict(const Errors: string);
begin
  if Errors <> 'strict' then
    { an assert in Python }
    { DOWNPORT: raise -> error code }
    raise ECodecsAssertionError.Create('');
end;

function EncodeWith(C: TCodec; const S, Errors: string): TByteArray;
begin
  if C is TBytesCodec then
  begin
    CheckStrict(Errors);
    Exit(TBytesCodec(C).EncodeBytes(BytesOf(S)));
  end;
  Result := TTextCodec(C).EncodeText(S, Errors);
end;

{ bytes.splitlines() }
function SplitByteLines(const S: string; KeepEnds: Boolean): TStringArray;
var
  Start, P, Stop: Integer;
begin
  Result := nil;
  Start := 1;
  while Start <= Length(S) do
  begin
    P := Start;
    while (P <= Length(S)) and not (S[P] in [#10, #13]) do
      Inc(P);
    Stop := P;
    if P <= Length(S) then
    begin
      if (S[P] = #13) and (P < Length(S)) and (S[P + 1] = #10) then
        Inc(P);
      Inc(P);
    end;
    if KeepEnds then
      Stop := P;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(S, Start, Stop - Start);
    Start := P;
  end;
end;

{ ---- TStreamLineEnumerator ---- }

function TStreamLineEnumerator.MoveNext: Boolean;
begin
  FLine := FReadLine();
  Result := FLine <> '';
end;

{ ---- TStreamWriter ---- }

constructor TStreamWriter.Create(AStream: TBinaryIOBase; ACodec: TCodec;
  const AErrors: string);
begin
  inherited Create;
  FStream := AStream;
  FCodec := ACodec;
  FErrors := AErrors;
end;

function TStreamWriter.Encode(const Obj: string): TByteArray;
begin
  if FNext <> nil then
    Exit(EncodeWith(FNext, Obj, FErrors));
  if FCodec.Name = 'utf-8-sig' then
    { this one goes on before it has encoded, so after an error there is no
      mark }
    FNext := Codecs.LookupCodec('utf-8');
  Result := EncodeWith(FCodec, Obj, FErrors);
  { with the byte order of a PC }
  if FCodec.Name = 'utf-16' then
    FNext := Codecs.LookupCodec('utf-16-le')
  else if FCodec.Name = 'utf-32' then
    FNext := Codecs.LookupCodec('utf-32-le');
end;

procedure TStreamWriter.Write(const Obj: string);
var
  Data: TByteArray;
begin
  Data := Encode(Obj);
  if IsRot13(FCodec) then
    NotBytes;
  FStream.Write(Data);
end;

procedure TStreamWriter.WriteLines(const Lines: array of string);
begin
  if FCodec is TBytesCodec then
  begin
    { Python joins the lines with a str }
    if Length(Lines) = 0 then
      NotBytes;
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create(
      'sequence item 0: expected str instance, bytes found');
  end;
  Write(PyStr.Join('', Lines));
end;

procedure TStreamWriter.Reset;
begin
  FNext := nil;
end;

procedure TStreamWriter.Seek(Offset: Int64; Whence: Integer);
begin
  FStream.Seek(Offset, Whence);
  if (Whence = 0) and (Offset = 0) then
    Reset;
end;

procedure TStreamWriter.Close;
begin
  FStream.Close;
end;

{ ---- TMultibyteStreamWriter ---- }

constructor TMultibyteStreamWriter.Create(AStream: TBinaryIOBase;
  ACodec: TCodec; const AErrors: string);
begin
  inherited Create(AStream, ACodec, AErrors);
  FEncoder := TIncrementalEncoder(
    TTextCodec(ACodec).MakeIncrementalEncoder(AErrors));
end;

destructor TMultibyteStreamWriter.Destroy;
begin
  FEncoder.Free;
  inherited Destroy;
end;

function TMultibyteStreamWriter.Encode(const Obj: string): TByteArray;
begin
  Result := FEncoder.Encode(Obj, False);
end;

procedure TMultibyteStreamWriter.WriteLines(const Lines: array of string);
var
  I: Integer;
begin
  for I := 0 to High(Lines) do
    Write(Lines[I]);
end;

procedure TMultibyteStreamWriter.Reset;
var
  Data: TByteArray;
  Flags: Int64;
begin
  { without such a character the state stays as it is }
  if Length(FEncoder.GetState) = 0 then
    Exit;
  try
    Data := FEncoder.Encode('', True);
  except
    { the character is lost }
    Flags := FEncoder.GetStateFlags;
    FEncoder.SetState(nil);
    FEncoder.SetStateFlags(Flags);
    raise;
  end;
  if Length(Data) > 0 then
    FStream.Write(Data);
end;

{ ---- TStreamReader ---- }

constructor TStreamReader.Create(AStream: TBinaryIOBase; ACodec: TCodec;
  const AErrors: string);
begin
  inherited Create;
  FStream := AStream;
  FCodec := ACodec;
  FErrors := AErrors;
end;

function TStreamReader.GetIsText: Boolean;
begin
  Result := FCodec is TTextCodec;
end;

function TStreamReader.SplitLines(const S: string;
  KeepEnds: Boolean): TStringArray;
begin
  if IsText then
    Result := PyStr.SplitLines(S, KeepEnds)
  else
    Result := SplitByteLines(S, KeepEnds);
end;

function TStreamReader.CountOf(const S: string): Integer;
var
  I: Integer;
begin
  if not IsText then
    Exit(Length(S));
  Result := 0;
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

{ result = charbuffer[:Count]; charbuffer = charbuffer[Count:] }
procedure TStreamReader.CutFirst(Count: Integer; out First: string);
var
  P: Integer;
begin
  P := 1;
  if not IsText then
    P := Count + 1
  else
    while P <= Length(FCharBuffer) do
    begin
      if (Ord(FCharBuffer[P]) and $C0) <> $80 then
      begin
        if Count = 0 then
          Break;
        Dec(Count);
      end;
      Inc(P);
    end;
  First := Copy(FCharBuffer, 1, P - 1);
  Delete(FCharBuffer, 1, P - 1);
end;

{ the codecs whose decoder can stop in the middle of a character }
function DecodesInParts(C: TCodec): Boolean;
const
  Names: array[0..8] of string = ('utf-8', 'utf-16-le', 'utf-16-be',
    'utf-32-le', 'utf-32-be', 'utf-7', 'unicode-escape',
    'raw-unicode-escape', 'mbcs');
var
  I: Integer;
  Name: string;
begin
  Name := StringReplace(C.Name, '_', '-', [rfReplaceAll]);
  for I := 0 to High(Names) do
    if Name = Names[I] then
      Exit(True);
  Result := Name = 'oem';
end;

{ codecs.xxx_decode(input, errors, final=False) }
function DecodePart(const Encoding: string; const Data: TByteArray;
  const Errors: string; out Consumed: Integer; out Flags: Int64): string;
var
  D: TIncrementalDecoder;
begin
  D := Codecs.GetIncrementalDecoder(Encoding, Errors);
  try
    Result := D.Decode(Data, False);
    Consumed := Length(Data) - Length(D.GetState);
    Flags := D.GetStateFlags;
  finally
    D.Free;
  end;
end;

function TStreamReader.Decode(const Data: TByteArray;
  out Consumed: Integer): string;
var
  C: TCodec;
  Flags: Int64;
  Name: string;
begin
  C := FCodec;
  if FNext <> nil then
    C := FNext;
  Name := C.Name;
  if (Name = 'utf-16') or (Name = 'utf-32') then
  begin
    { raises an error itself if the stream does not start with a mark }
    Result := DecodePart(Name, Data, FErrors, Consumed, Flags);
    if Flags = 0 then
      FNext := Codecs.LookupCodec(Name + '-le')
    else if Flags = 1 then
      FNext := Codecs.LookupCodec(Name + '-be');
    Exit;
  end;
  if Name = 'utf-8-sig' then
  begin
    if (Length(Data) < 3) and
      (StrOf(Data) = Copy(#$EF#$BB#$BF, 1, Length(Data))) then
    begin
      { not enough to decide }
      Consumed := 0;
      Exit('');
    end;
    FNext := Codecs.LookupCodec('utf-8');
    if (Length(Data) >= 3) and (Data[0] = $EF) and (Data[1] = $BB) and
      (Data[2] = $BF) then
    begin
      Result := DecodePart('utf-8', System.Copy(Data, 3, Length(Data) - 3),
        FErrors, Consumed, Flags);
      Consumed := Consumed + 3;
      Exit;
    end;
    Exit(DecodePart('utf-8', Data, FErrors, Consumed, Flags));
  end;
  if (C is TTextCodec) and DecodesInParts(C) then
    Exit(DecodePart(Name, Data, FErrors, Consumed, Flags));
  Consumed := Length(Data);
  if C is TBytesCodec then
  begin
    CheckStrict(FErrors);
    Exit(StrOf(TBytesCodec(C).DecodeBytes(Data)));
  end;
  Result := TTextCodec(C).DecodeBytes(Data, FErrors);
end;

function TStreamReader.Read(Size, Chars: Integer;
  FirstLine: Boolean): string;
var
  Fresh, Data: TByteArray;
  NewChars: string;
  Used: Integer;
begin
  { lines that were kept become characters again }
  if Length(FLineBuffer) > 0 then
  begin
    FCharBuffer := PyStr.Join('', FLineBuffer);
    FLineBuffer := nil;
  end;
  if Chars < 0 then
    Chars := Size;
  while True do
  begin
    if (Chars >= 0) and (CountOf(FCharBuffer) >= Chars) then
      Break;
    if Size < 0 then
      Fresh := FStream.Read
    else
      Fresh := FStream.Read(Size);
    { with the bytes that the last call has left }
    Data := System.Copy(FByteBuffer);
    SetLength(Data, Length(FByteBuffer) + Length(Fresh));
    if Length(Fresh) > 0 then
      Move(Fresh[0], Data[Length(FByteBuffer)], Length(Fresh));
    if Length(Data) = 0 then
      Break;
    try
      NewChars := Decode(Data, Used);
    except
      on E: ECodecsUnicodeDecodeError do
      begin
        if not FirstLine then
          raise;
        { the first line may be there before the error }
        NewChars := Decode(System.Copy(Data, 0, E.StartPos), Used);
        if Length(SplitLines(NewChars, True)) <= 1 then
          raise;
      end;
    end;
    FByteBuffer := System.Copy(Data, Used, Length(Data) - Used);
    FCharBuffer := FCharBuffer + NewChars;
    if Length(Fresh) = 0 then
      Break;
  end;
  if Chars < 0 then
  begin
    Result := FCharBuffer;
    FCharBuffer := '';
  end
  else
    CutFirst(Chars, Result);
end;

function TStreamReader.ReadLine(Size: Integer; KeepEnds: Boolean): string;
var
  Lines: TStringArray;
  Data, Bare: string;
  ReadSize: Integer;

  procedure DropEnd;
  begin
    if not KeepEnds then
      Result := SplitLines(Result, False)[0];
  end;

begin
  { a line from an earlier read }
  if Length(FLineBuffer) > 0 then
  begin
    Result := FLineBuffer[0];
    Delete(FLineBuffer, 0, 1);
    if Length(FLineBuffer) = 1 then
    begin
      { the last one may not be complete }
      FCharBuffer := FLineBuffer[0];
      FLineBuffer := nil;
    end;
    DropEnd;
    Exit;
  end;
  ReadSize := Size;
  if (Size = cNoSize) or (Size = 0) then
    ReadSize := 72;
  Result := '';
  while True do
  begin
    Data := Read(ReadSize, -1, True);
    { after a #13 a #10 may follow }
    if (Data <> '') and (Data[Length(Data)] = #13) then
      Data := Data + Read(1, 1);
    Result := Result + Data;
    Lines := SplitLines(Result, True);
    if Length(Lines) > 1 then
    begin
      Result := Lines[0];
      Delete(Lines, 0, 1);
      if Length(Lines) > 1 then
      begin
        Lines[High(Lines)] := Lines[High(Lines)] + FCharBuffer;
        FLineBuffer := Lines;
        FCharBuffer := '';
      end
      else
        FCharBuffer := Lines[0] + FCharBuffer;
      DropEnd;
      Exit;
    end;
    if Length(Lines) = 1 then
    begin
      Bare := SplitLines(Lines[0], False)[0];
      if Bare <> Lines[0] then
      begin
        { really the end of a line }
        if not KeepEnds then
          Result := Bare;
        Exit;
      end;
    end;
    { nothing came, or this was the only try }
    if (Data = '') or (Size <> cNoSize) then
    begin
      if Result <> '' then
        DropEnd;
      Exit;
    end;
    if ReadSize < 8000 then
      ReadSize := ReadSize * 2;
  end;
end;

function TStreamReader.ReadLines(SizeHint: Integer;
  KeepEnds: Boolean): TStringArray;
begin
  { the hint is ignored, as in Python }
  if SizeHint = 0 then
    SizeHint := cNoSize;
  Result := SplitLines(Read, KeepEnds);
end;

procedure TStreamReader.Reset;
begin
  FByteBuffer := nil;
  FCharBuffer := '';
  FLineBuffer := nil;
  FNext := nil;
end;

procedure TStreamReader.Seek(Offset: Int64; Whence: Integer);
begin
  FStream.Seek(Offset, Whence);
  Reset;
end;

procedure TStreamReader.Close;
begin
  FStream.Close;
end;

function TStreamReader.NextLine: string;
begin
  Result := ReadLine;
end;

function TStreamReader.GetEnumerator: TStreamLineEnumerator;
begin
  Result := TStreamLineEnumerator.Create;
  Result.FReadLine := @NextLine;
end;

{ ---- TMultibyteStreamReader ---- }

constructor TMultibyteStreamReader.Create(AStream: TBinaryIOBase;
  ACodec: TCodec; const AErrors: string);
begin
  inherited Create(AStream, ACodec, AErrors);
  FDecoder := TIncrementalDecoder(
    TTextCodec(ACodec).MakeIncrementalDecoder(AErrors));
end;

destructor TMultibyteStreamReader.Destroy;
begin
  FDecoder.Free;
  inherited Destroy;
end;

{ pendingsize = 0 }
procedure TMultibyteStreamReader.DropPending;
var
  Flags: Int64;
begin
  Flags := FDecoder.GetStateFlags;
  FDecoder.SetState(nil);
  FDecoder.SetStateFlags(Flags);
end;

{ mbstreamreader_iread }
function TMultibyteStreamReader.IRead(ByLine: Boolean;
  SizeHint: Integer): string;
var
  Data: TByteArray;
  Waiting: Integer;
begin
  Result := '';
  if SizeHint = 0 then
    Exit;
  while True do
  begin
    if ByLine and (SizeHint < 0) then
      Data := FStream.ReadLine
    else if ByLine then
      Data := FStream.ReadLine(SizeHint)
    else if SizeHint < 0 then
      Data := FStream.Read
    else
      Data := FStream.Read(SizeHint);
    Waiting := Length(FDecoder.GetState);
    try
      Result := FDecoder.Decode(Data, (Length(Data) = 0) or (SizeHint < 0));
    except
      DropPending;
      raise;
    end;
    if (SizeHint < 0) or (Result <> '') or
      (Length(Data) + Waiting = 0) then
      Exit;
    { one byte more, and again }
    SizeHint := 1;
  end;
end;

function TMultibyteStreamReader.Read(Size, Chars: Integer;
  FirstLine: Boolean): string;
begin
  if FirstLine and (Chars = 0) then
    Exit('');
  Result := IRead(False, Size);
end;

function TMultibyteStreamReader.ReadLine(Size: Integer;
  KeepEnds: Boolean): string;
begin
  Result := IRead(True, Size);
  if not KeepEnds and (Result <> '') then
    Result := SplitLines(Result, False)[0];
end;

function TMultibyteStreamReader.ReadLines(SizeHint: Integer;
  KeepEnds: Boolean): TStringArray;
begin
  Result := SplitLines(IRead(False, SizeHint), KeepEnds);
end;

procedure TMultibyteStreamReader.Reset;
begin
  FDecoder.Reset;
end;

{ ---- TStreamReaderWriter ---- }

function ReaderFor(C: TCodec; Stream: TBinaryIOBase;
  const Errors: string): TStreamReader;
begin
  if C is TMultibyteCodec then
    Result := TMultibyteStreamReader.Create(Stream, C, Errors)
  else
    Result := TStreamReader.Create(Stream, C, Errors);
end;

function WriterFor(C: TCodec; Stream: TBinaryIOBase;
  const Errors: string): TStreamWriter;
begin
  if C is TMultibyteCodec then
    Result := TMultibyteStreamWriter.Create(Stream, C, Errors)
  else
    Result := TStreamWriter.Create(Stream, C, Errors);
end;

constructor TStreamReaderWriter.Create(AStream: TBinaryIOBase;
  ACodec: TCodec; const AErrors: string);
begin
  inherited Create;
  FStream := AStream;
  FReader := ReaderFor(ACodec, AStream, AErrors);
  FWriter := WriterFor(ACodec, AStream, AErrors);
  FEncoding := 'unknown';
  FErrors := AErrors;
end;

destructor TStreamReaderWriter.Destroy;
begin
  FReader.Free;
  FWriter.Free;
  if FOwnsStream then
    FStream.Free;
  inherited Destroy;
end;

function TStreamReaderWriter.Read(Size: Integer): string;
begin
  Result := FReader.Read(Size);
end;

function TStreamReaderWriter.ReadLine(Size: Integer): string;
begin
  Result := FReader.ReadLine(Size);
end;

function TStreamReaderWriter.ReadLines(SizeHint: Integer): TStringArray;
begin
  Result := FReader.ReadLines(SizeHint);
end;

procedure TStreamReaderWriter.Write(const Data: string);
begin
  FWriter.Write(Data);
end;

procedure TStreamReaderWriter.WriteLines(const Lines: array of string);
begin
  FWriter.WriteLines(Lines);
end;

procedure TStreamReaderWriter.Reset;
begin
  FReader.Reset;
  FWriter.Reset;
end;

procedure TStreamReaderWriter.Seek(Offset: Int64; Whence: Integer);
begin
  FStream.Seek(Offset, Whence);
  FReader.Reset;
  if (Whence = 0) and (Offset = 0) then
    FWriter.Reset;
end;

procedure TStreamReaderWriter.Close;
begin
  FStream.Close;
end;

function TStreamReaderWriter.GetEnumerator: TStreamLineEnumerator;
begin
  Result := FReader.GetEnumerator;
end;

{ ---- TStreamRecoder ---- }

constructor TStreamRecoder.Create(AStream: TBinaryIOBase;
  AData, AFile: TCodec; const AErrors: string);
begin
  inherited Create;
  FStream := AStream;
  FData := AData;
  FReader := ReaderFor(AFile, AStream, AErrors);
  FWriter := WriterFor(AFile, AStream, AErrors);
  FErrors := AErrors;
  FDataEncoding := 'unknown';
  FFileEncoding := 'unknown';
end;

destructor TStreamRecoder.Destroy;
begin
  FReader.Free;
  FWriter.Free;
  if FOwnsStream then
    FStream.Free;
  inherited Destroy;
end;

{ one side has text and the other bytes only }
procedure CheckKinds(A: TCodec; IsText: Boolean);
begin
  if (A is TTextCodec) = IsText then
    Exit;
  if IsText then
    NotBytes;
  { DOWNPORT: raise -> error code }
  raise EPyTypeError.Create(StringReplace(A.Name, '-', '_',
    [rfReplaceAll]) + '_encode() argument 1 must be str, not bytes');
end;

function TStreamRecoder.EncodeData(const S: string): string;
begin
  CheckKinds(FData, FReader.IsText);
  Result := StrOf(EncodeWith(FData, S, FErrors));
end;

function TStreamRecoder.DecodeData(const S: string): string;
begin
  if IsRot13(FData) then
    { it is its own inverse }
    Exit(EncodeData(S));
  if FData is TBytesCodec then
  begin
    CheckStrict(FErrors);
    Result := StrOf(TBytesCodec(FData).DecodeBytes(BytesOf(S)));
  end
  else
    Result := TTextCodec(FData).DecodeBytes(BytesOf(S), FErrors);
  if (FData is TTextCodec) <> FReader.IsText then
    CheckKinds(FWriter.FCodec, FData is TTextCodec);
end;

function TStreamRecoder.Read(Size: Integer): string;
begin
  Result := EncodeData(FReader.Read(Size));
end;

function TStreamRecoder.ReadLine(Size: Integer): string;
begin
  Result := EncodeData(FReader.ReadLine(Size));
end;

function TStreamRecoder.ReadLines(SizeHint: Integer): TStringArray;
var
  Data: string;
begin
  if SizeHint = 0 then
    SizeHint := cNoSize;
  Data := EncodeData(FReader.Read);
  if IsRot13(FData) then
    Result := PyStr.SplitLines(Data, True)
  else
    Result := SplitByteLines(Data, True);
end;

procedure TStreamRecoder.Write(const Data: string);
begin
  FWriter.Write(DecodeData(Data));
end;

procedure TStreamRecoder.WriteLines(const Lines: array of string);
begin
  FWriter.Write(DecodeData(PyStr.Join('', Lines)));
end;

procedure TStreamRecoder.Reset;
begin
  FReader.Reset;
  FWriter.Reset;
end;

procedure TStreamRecoder.Seek(Offset: Int64; Whence: Integer);
begin
  { both may have to forget something }
  FReader.Seek(Offset, Whence);
  FWriter.Seek(Offset, Whence);
end;

procedure TStreamRecoder.Close;
begin
  FStream.Close;
end;

function TStreamRecoder.NextLine: string;
begin
  Result := FReader.ReadLine;
  { the iteration ends with the lines of the reader }
  if Result <> '' then
    Result := EncodeData(Result);
end;

function TStreamRecoder.GetEnumerator: TStreamLineEnumerator;
begin
  Result := TStreamLineEnumerator.Create;
  Result.FReadLine := @NextLine;
end;

{ ---- functions ---- }

function NewReader(const Encoding: string; Stream: TBinaryIOBase;
  const Errors: string): TStreamReader;
begin
  Result := ReaderFor(Codecs.LookupCodec(Encoding), Stream, Errors);
end;

function NewWriter(const Encoding: string; Stream: TBinaryIOBase;
  const Errors: string): TStreamWriter;
begin
  Result := WriterFor(Codecs.LookupCodec(Encoding), Stream, Errors);
end;

function OpenFile(const FileName, Mode, Encoding, Errors: string;
  Buffering: Integer): TStreamReaderWriter;
var
  BinMode: string;
  F: TIOBase;
begin
  BinMode := Mode;
  if Pos('b', BinMode) = 0 then
    BinMode := BinMode + 'b';
  F := PyIO.IoOpen(FileName, BinMode, Buffering);
  try
    Result := TStreamReaderWriter.Create(TBinaryIOBase(F),
      Codecs.LookupCodec(Encoding), Errors);
  except
    F.Free;
    raise;
  end;
  Result.Encoding := Encoding;
  Result.OwnsStream := True;
end;

function EncodedFile(Stream: TBinaryIOBase; const DataEncoding: string;
  const FileEncoding: string; const Errors: string): TStreamRecoder;
var
  FileName: string;
  D: TCodec;
begin
  FileName := FileEncoding;
  if FileName = '' then
    FileName := DataEncoding;
  D := Codecs.LookupCodec(DataEncoding);
  Result := TStreamRecoder.Create(Stream, D, Codecs.LookupCodec(FileName),
    Errors);
  Result.DataEncoding := DataEncoding;
  Result.FileEncoding := FileName;
end;

function IterEncode(const Items: array of string; const Encoding: string;
  const Errors: string): TBytesList;
var
  E: TIncrementalEncoder;
  I: Integer;
  Data: TByteArray;
begin
  Result := nil;
  E := Codecs.GetIncrementalEncoder(Encoding, Errors);
  try
    for I := 0 to Length(Items) do
    begin
      if I < Length(Items) then
        Data := E.Encode(Items[I])
      else
        Data := E.Encode('', True);
      if Length(Data) = 0 then
        Continue;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Data;
    end;
  finally
    E.Free;
  end;
end;

function IterDecode(const Items: array of TByteArray;
  const Encoding: string; const Errors: string): TStringArray;
var
  D: TIncrementalDecoder;
  I: Integer;
  S: string;
begin
  Result := nil;
  D := Codecs.GetIncrementalDecoder(Encoding, Errors);
  try
    for I := 0 to Length(Items) do
    begin
      if I < Length(Items) then
        S := D.Decode(Items[I])
      else
        S := D.Decode(nil, True);
      if S = '' then
        Continue;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := S;
    end;
  finally
    D.Free;
  end;
end;

end.
