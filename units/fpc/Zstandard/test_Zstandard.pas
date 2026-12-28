program test_Zstandard;

{ Does what src/zstandard_goldens.py does with python-zstandard 0.26.0 and
  compares the results. Compressing is tested only where libzstd is found.
  Its output is that of the Python package only for the same version, so with
  another one the test looks whether the source comes back. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, PyIO, Base64X, GzipX, Os, Tempfile, TestKit,
  ZstdDecoder, Zstandard;

{$I zstandard_goldens.inc}

const
  { of the zstd in the Python package }
  GOLDEN_VERSION = '1.6.0';

var
  { of the row }
  F: TStringArray;
  { all that a compressor gave for the row }
  Packed_: TByteArray;
  { raw content, and one with tables }
  DictData: array[1..2] of TByteArray;
  SameVersion: Boolean;

{ ---- helpers ---- }

{ make_data of the generator }
function MakeData(const Spec: string): TByteArray;
const
  WORDS: array[0..15] of string = ('alpha', 'beta', 'gamma', 'delta', 'one',
    'two', 'three', '{"key":', '}', #13#10, 'Lorem', 'ipsum', 'dolor', '0',
    '12345', #$C3#$A9't'#$C3#$A9);
var
  Parts: TStringArray;
  State: LongWord;
  Size, Used, N, At, I: SizeInt;
  Pick: Integer;
  Text: string;
  Value: Byte;

  function Step: LongWord;
  begin
    State := LongWord((UInt64(State) * 1103515245 + 12345) and $7FFFFFFF);
    Result := State shr 8;
  end;

begin
  Result := nil;
  if Spec = '' then
    Exit;
  Parts := Spec.Split([':']);
  State := StrToInt(Parts[0]);
  Size := StrToInt(Parts[2]);
  SetLength(Result, Size + 400);
  Used := 0;
  while Used < Size do
  begin
    case Parts[1] of
      'r': Pick := 0;
      'o': Pick := 1;
      'w': Pick := 2;
    else
      Pick := Step mod 4;
    end;
    case Pick of
      0:
        for I := 1 to 20 do
        begin
          Result[Used] := Step and 255;
          Inc(Used);
        end;
      1:
        begin
          N := Step mod 300 + 1;
          Value := Step and 255;
          FillChar(Result[Used], N, Value);
          Inc(Used, N);
        end;
      2:
        begin
          Text := WORDS[Step mod 16] + ' ';
          Move(Text[1], Result[Used], Length(Text));
          Inc(Used, Length(Text));
        end;
    else
      if Used > 0 then
      begin
        At := Step mod LongWord(Used);
        N := Step mod 200;
        if At + N > Used then
          N := Used - At;
        Move(Result[At], Result[Used], N);
        Inc(Used, N);
      end;
    end;
  end;
  SetLength(Result, Size);
end;

function Brief(const Data: TByteArray): string;
begin
  Result := Format('%d:%s', [Length(Data),
    LowerCase(IntToHex(GzipX.Crc32Of(Data), 8))]);
end;

{ Brief of the output of a compressor, which is kept, too }
function Keep(const Data: TByteArray): string;
var
  Old: SizeInt;
begin
  Old := Length(Packed_);
  SetLength(Packed_, Old + Length(Data));
  if Data <> nil then
    Move(Data[0], Packed_[Old], Length(Data));
  Result := Brief(Data);
end;

procedure Add(var S: string; const Part: string);
begin
  if S <> '' then
    S := S + ' ';
  S := S + Part;
end;

function Short(const Text: string): string;
begin
  if Length(Text) <= 200 then
    Result := Text
  else
    Result := '#' + Brief(PyIO.BytesOf(Text));
end;

function ErrorText(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName + ': ' + E.Message
  else
    Result := E.ClassName + ': ' + E.Message;
end;

function FromB64(const S: string): TByteArray;
begin
  Result := Base64X.B64Decode(S);
end;

{ a field of the row }
function Int(Index: Integer): Int64;
begin
  Result := StrToInt64(F[Index]);
end;

function Flag(Index: Integer): Boolean;
begin
  Result := F[Index] = '1';
end;

function YesNo(Value: Boolean): string;
begin
  if Value then
    Result := '1'
  else
    Result := '0';
end;

type
  { a destination that tells how it was called }
  TSink = class(TBufferedIOBase)
  private
    FCalls: string;
    FPacks: Boolean;
  public
    procedure Flush; override;
    procedure Close; override;
    function Writable: Boolean; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
  end;

procedure TSink.Flush;
begin
  Add(FCalls, 'flush');
end;

procedure TSink.Close;
begin
  if not Closed then
    Add(FCalls, 'close');
  FBaseClosed := True;
end;

function TSink.Writable: Boolean;
begin
  Result := True;
end;

function TSink.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
var
  Data: TByteArray;
begin
  Data := nil;
  SetLength(Data, Count);
  if Count > 0 then
    Move(Buf^, Data[0], Count);
  if FPacks then
    Add(FCalls, Keep(Data))
  else
    Add(FCalls, Brief(Data));
  Result := Count;
end;

function Part(const Data: TByteArray; Start, Size: Int64): TByteArray;
begin
  Result := System.Copy(Data, Start, Size);
end;

function NewDict(Index: Integer): TZstdCompressionDict;
begin
  if Index = 0 then
    Result := nil
  else
    Result := TZstdCompressionDict.Create(DictData[Index]);
end;

{ run_ops: calls of a reader }
function RunOps(Reader: TZstdStream; const Ops: string; Packs: Boolean):
  string;
var
  Op, Text: string;
  Arg: Int64;
  Data: TByteArray;
begin
  Result := '';
  for Op in Ops.Split([',']) do
  begin
    Arg := StrToInt64Def(System.Copy(Op, 2, 20), 0);
    try
      Data := nil;
      case Op[1] of
        'r': Data := Reader.Read(Arg);
        'o': Data := Reader.Read1(Arg);
        'i':
          begin
            SetLength(Data, Arg);
            SetLength(Data, Reader.ReadInto(@Data[0], Arg));
          end;
        'j':
          begin
            SetLength(Data, Arg);
            SetLength(Data, Reader.ReadInto1(@Data[0], Arg));
          end;
      end;
      case Op[1] of
        's': Text := IntToStr(Reader.Seek(Arg));
        'c': Text := IntToStr(Reader.Seek(Arg, SEEK_CUR));
        'e': Text := IntToStr(Reader.Seek(Arg, SEEK_END));
        'x':
          begin
            Reader.Close;
            Text := YesNo(Reader.Closed);
          end;
        't': Text := IntToStr(Reader.Tell);
      else
        if Packs then
          Text := Keep(Data)
        else
          Text := Brief(Data);
      end;
    except
      on E: Exception do
        Text := ErrorText(E);
    end;
    Add(Result, Text);
  end;
end;

{ ---- decompressing ---- }

function RunObj(D: TZstdDecompressor; const Frame: TByteArray): string;
var
  O: TZstdDecompressionObj;
  I: Int64;
begin
  Result := '';
  O := D.DecompressObj(Int(5), Flag(6));
  try
    I := 0;
    while I < Length(Frame) do
    begin
      try
        Add(Result, Brief(O.Decompress(Part(Frame, I, Int(7)))));
      except
        on E: EZstdError do
        begin
          Add(Result, E.Message);
          Break;
        end;
      end;
      Inc(I, Int(7));
    end;
    Add(Result, YesNo(O.Eof));
    Add(Result, Brief(O.UnusedData));
  finally
    O.Free;
  end;
end;

function RunReader(D: TZstdDecompressor; const Frame: TByteArray): string;
var
  Source: TBytesIO;
  R: TZstdDecompressionReader;
begin
  Source := nil;
  R := nil;
  try
    if Flag(5) then
    begin
      Source := TBytesIO.Create(Frame);
      R := D.StreamReader(Source, Int(6), Flag(7));
    end
    else
      R := D.StreamReader(Frame, Flag(7));
    Result := RunOps(R, F[8], False);
  finally
    R.Free;
    Source.Free;
  end;
end;

function RunWriter(D: TZstdDecompressor; const Frame: TByteArray): string;
var
  Sink: TSink;
  W: TZstdDecompressionWriter;
  I: Int64;
begin
  Result := '';
  W := nil;
  Sink := TSink.Create;
  try
    W := D.StreamWriter(Sink, Int(5), Flag(6));
    I := 0;
    while I < Length(Frame) do
    begin
      Add(Result, IntToStr(W.Write(Part(Frame, I, Int(7)))));
      Inc(I, Int(7));
    end;
    W.Flush;
    W.Close;
    Add(Result, Sink.FCalls);
  finally
    W.Free;
    Sink.Free;
  end;
end;

function RunIter(D: TZstdDecompressor; const Frame: TByteArray; AsFile:
  Boolean; ReadSize, WriteSize, Skip: Int64): string;
var
  Source: TBytesIO;
  Chunks: TZstdChunks;
  Chunk: TByteArray;
begin
  Result := '';
  Source := nil;
  try
    if AsFile then
    begin
      Source := TBytesIO.Create(Frame);
      Chunks := D.ReadToIter(Source, ReadSize, WriteSize, Skip);
    end
    else
      Chunks := D.ReadToIter(Frame, ReadSize, WriteSize, Skip);
    for Chunk in Chunks do
      Add(Result, Brief(Chunk));
  finally
    Source.Free;
  end;
end;

function RunCopy(D: TZstdDecompressor; const Frame: TByteArray): string;
var
  Source: TBytesIO;
  Sink: TSink;
  N, M: Int64;
begin
  Source := TBytesIO.Create(Frame);
  Sink := TSink.Create;
  try
    D.CopyStream(Source, Sink, N, M, Int(5), Int(6));
    Result := Format('%d %d', [N, M]);
    if Sink.FCalls <> '' then
      Add(Result, Sink.FCalls);
  finally
    Sink.Free;
    Source.Free;
  end;
end;

function DoDecompress: string;
var
  D: TZstdDecompressor;
  Dict: TZstdCompressionDict;
  Frame: TByteArray;
begin
  D := nil;
  Dict := NewDict(Int(2));
  try
    D := TZstdDecompressor.Create(Dict, Int(3), Int(1));
    Frame := FromB64(F[4]);
    case F[0] of
      'ddec': Result := Brief(D.Decompress(Frame, Int(5), False, Flag(6)));
      'dobj': Result := RunObj(D, Frame);
      'dread': Result := RunReader(D, Frame);
      'dwrite': Result := RunWriter(D, Frame);
      'diter': Result := RunIter(D, Frame, Flag(5), Int(6), Int(7),
        Int(8));
    else
      Result := RunCopy(D, Frame);
    end;
  finally
    D.Free;
    Dict.Free;
  end;
end;

function DoWindow: string;
var
  D: TZstdDecompressor;
begin
  D := TZstdDecompressor.Create(nil, Int(1));
  try
    Result := RunIter(D, FromB64(F[2]), False, 4000, 131072, 0);
  finally
    D.Free;
  end;
end;

function DoFrameParameters: string;
var
  P: TZstdFrameParameters;
begin
  P := Zstandard.GetFrameParameters(FromB64(F[2]), Int(1));
  Result := Format('%u %u %u %s', [P.ContentSize, P.WindowSize, P.DictId,
    YesNo(P.HasChecksum)]);
end;

function DoChain: string;
var
  D: TZstdDecompressor;
  Frames: TBytesList;
  Parts: TStringArray;
  I: Integer;
begin
  Frames := nil;
  if F[1] <> '' then
  begin
    { an empty last part counts }
    Parts := F[1].Split([',']);
    if F[1][Length(F[1])] = ',' then
    begin
      SetLength(Parts, F[1].CountChar(',') + 1);
      Parts[High(Parts)] := '';
    end;
    SetLength(Frames, Length(Parts));
    for I := 0 to High(Parts) do
      Frames[I] := FromB64(Parts[I]);
  end;
  D := TZstdDecompressor.Create;
  try
    Result := Brief(D.DecompressContentDictChain(Frames));
  finally
    D.Free;
  end;
end;

{ ---- compressing ---- }

function RunCObj(C: TZstdCompressor; const Data: TByteArray): string;
var
  O: TZstdCompressionObj;
  I: Int64;
  N: Integer;
begin
  Result := '';
  O := C.CompressObj(Int(5));
  try
    I := 0;
    N := 0;
    while I < Length(Data) do
    begin
      Add(Result, Keep(O.Compress(Part(Data, I, Int(6)))));
      if (Int(7) > 0) and (N mod Int(7) = 0) then
        Add(Result, Keep(O.Flush(COMPRESSOBJ_FLUSH_BLOCK)));
      Inc(I, Int(6));
      Inc(N);
    end;
    Add(Result, Keep(O.Flush));
  finally
    O.Free;
  end;
end;

function RunChunker(C: TZstdCompressor; const Data: TByteArray): string;
var
  K: TZstdCompressionChunker;
  I: Int64;
  N: Integer;

  procedure AddAll(const Chunks: TBytesList);
  var
    Chunk: TByteArray;
  begin
    for Chunk in Chunks do
      Add(Result, Keep(Chunk));
  end;

begin
  Result := '';
  K := C.Chunker(-1, Int(5));
  try
    I := 0;
    N := 0;
    while I < Length(Data) do
    begin
      AddAll(K.Compress(Part(Data, I, Int(6))));
      if (Int(7) > 0) and (N mod Int(7) = 0) then
        AddAll(K.Flush);
      Inc(I, Int(6));
      Inc(N);
    end;
    AddAll(K.Finish);
  finally
    K.Free;
  end;
end;

function RunCReader(C: TZstdCompressor; const Data: TByteArray): string;
var
  Source: TBytesIO;
  R: TZstdCompressionReader;
begin
  Source := nil;
  R := nil;
  try
    if Flag(5) then
    begin
      Source := TBytesIO.Create(Data);
      R := C.StreamReader(Source, -1, Int(6));
    end
    else
      R := C.StreamReader(Data);
    Result := RunOps(R, F[7] + ',r-1', True);
  finally
    R.Free;
    Source.Free;
  end;
end;

function RunCWriter(C: TZstdCompressor; const Data: TByteArray): string;
var
  Sink: TSink;
  W: TZstdCompressionWriter;
  I: Int64;
  N: Integer;
begin
  Result := '';
  W := nil;
  Sink := TSink.Create;
  Sink.FPacks := True;
  try
    W := C.StreamWriter(Sink, -1, Int(5), Flag(6));
    I := 0;
    N := 0;
    while I < Length(Data) do
    begin
      Add(Result, IntToStr(W.Write(Part(Data, I, Int(7)))));
      if (Int(8) > 0) and (N mod Int(8) = 0) then
        Add(Result, IntToStr(W.FlushTo(N mod 2)));
      Add(Result, IntToStr(W.Tell));
      Inc(I, Int(7));
      Inc(N);
    end;
    W.Close;
    Add(Result, Sink.FCalls);
  finally
    W.Free;
    Sink.Free;
  end;
end;

function RunCIter(C: TZstdCompressor; const Data: TByteArray): string;
var
  Source: TBytesIO;
  Chunks: TZstdChunks;
  Chunk: TByteArray;
begin
  Result := '';
  Source := nil;
  try
    if Flag(5) then
    begin
      Source := TBytesIO.Create(Data);
      Chunks := C.ReadToIter(Source, -1, Int(6), Int(7));
    end
    else
      Chunks := C.ReadToIter(Data, Int(6), Int(7));
    for Chunk in Chunks do
      Add(Result, Keep(Chunk));
  finally
    Source.Free;
  end;
end;

function RunCCopy(C: TZstdCompressor; const Data: TByteArray): string;
var
  Source: TBytesIO;
  Sink: TSink;
  N, M: Int64;
begin
  Source := TBytesIO.Create(Data);
  Sink := TSink.Create;
  Sink.FPacks := True;
  try
    C.CopyStream(Source, Sink, N, M, -1, Int(5), Int(6));
    Result := Format('%d %d', [N, M]);
    Add(Result, Sink.FCalls);
  finally
    Sink.Free;
    Source.Free;
  end;
end;

{ everything in Packed_ }
function Unpacked(Dict: TZstdCompressionDict): TByteArray;
var
  D: TZstdDecompressor;
  O: TZstdDecompressionObj;
begin
  O := nil;
  D := TZstdDecompressor.Create(Dict);
  try
    O := D.DecompressObj(131072, True);
    Result := O.Decompress(Packed_);
  finally
    O.Free;
    D.Free;
  end;
end;

procedure TestCompress(const What: string);
var
  C: TZstdCompressor;
  Dict: TZstdCompressionDict;
  Data: TByteArray;
  Got: string;
  Flags: Integer;
begin
  C := nil;
  Packed_ := nil;
  Flags := Int(3);
  Dict := NewDict(Int(2));
  try
    C := TZstdCompressor.Create(Int(1), Dict, Flags and 1 <> 0,
      Flags and 2 <> 0, Flags and 4 <> 0);
    Data := MakeData(F[4]);
    case F[0] of
      'call': Got := Keep(C.Compress(Data));
      'cobj': Got := RunCObj(C, Data);
      'cchunk': Got := RunChunker(C, Data);
      'cread': Got := RunCReader(C, Data);
      'cwrite': Got := RunCWriter(C, Data);
      'citer': Got := RunCIter(C, Data);
    else
      Got := RunCCopy(C, Data);
    end;
    if SameVersion then
      CheckStr(F[High(F)], Short(Got), What);
    CheckStr(Brief(Data), Brief(Unpacked(Dict)), What + ' and back');
  finally
    C.Free;
    Dict.Free;
  end;
end;

function ParamsText(P: TZstdCompressionParameters): string;
begin
  Result := Format('%d %d %d %d %d %d %d %d %d %d %d %d', [P.Format,
    P.CompressionLevel, P.WindowLog, P.HashLog, P.ChainLog, P.SearchLog,
    P.MinMatch, P.TargetLength, P.Strategy, Ord(P.WriteContentSize),
    Ord(P.WriteChecksum), Ord(P.WriteDictId)]) +
    Format(' %d %d %d %d %d %d %d %d', [P.JobSize, P.OverlapLog,
    Ord(P.ForceMaxWindow), Ord(P.EnableLdm), P.LdmHashLog, P.LdmMinMatch,
    P.LdmBucketSizeLog, P.LdmHashRateLog]);
end;

function Values(const Text: string): TZstdParameters;
var
  Value, At: Integer;
begin
  Result := Zstandard.ZstdParameters;
  if Text = '' then
    Exit;
  At := Pos('=', Text);
  Value := StrToInt(System.Copy(Text, At + 1, 20));
  case System.Copy(Text, 1, At - 1) of
    'format': Result.Format := Value;
    'compression_level': Result.CompressionLevel := Value;
    'window_log': Result.WindowLog := Value;
    'hash_log': Result.HashLog := Value;
    'chain_log': Result.ChainLog := Value;
    'search_log': Result.SearchLog := Value;
    'min_match': Result.MinMatch := Value;
    'target_length': Result.TargetLength := Value;
    'strategy': Result.Strategy := Value;
    'write_content_size': Result.WriteContentSize := Value <> 0;
    'write_checksum': Result.WriteChecksum := Value <> 0;
    'write_dict_id': Result.WriteDictId := Value <> 0;
    'job_size': Result.JobSize := Value;
    'overlap_log': Result.OverlapLog := Value;
    'force_max_window': Result.ForceMaxWindow := Value <> 0;
    'enable_ldm': Result.EnableLdm := Value <> 0;
    'ldm_hash_log': Result.LdmHashLog := Value;
    'ldm_min_match': Result.LdmMinMatch := Value;
    'ldm_bucket_size_log': Result.LdmBucketSizeLog := Value;
    'ldm_hash_rate_log': Result.LdmHashRateLog := Value;
  else
    raise Exception.Create(Text);
  end;
end;

function DoParams: string;
var
  P: TZstdCompressionParameters;
begin
  if F[0] = 'params' then
    P := TZstdCompressionParameters.Create(Values(F[1]))
  else
    P := TZstdCompressionParameters.FromLevel(Int(1), Values(F[4]), Int(2),
      Int(3));
  try
    Result := ParamsText(P);
  finally
    P.Free;
  end;
end;

function Samples: TBytesList;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, 500);
  for I := 0 to 499 do
    Result[I] := MakeData(Format('%d:w:%d', [I, 100 + I mod 50]));
end;

function DoTrain: string;
var
  D: TZstdCompressionDict;
begin
  D := Zstandard.TrainDictionary(Int(1), Samples, 0, 0, 0, 0, 0, 0, Int(3),
    Int(2), Int(4));
  try
    Result := Format('%d %d %d %s', [D.DictId, D.K, D.D,
      Brief(D.AsBytes)]);
    { there are always such tables }
    Check(D.Len <= Int(1), 'the size of a dictionary');
    CheckInt64(Int(3), D.DictId, 'the id of a dictionary');
  finally
    D.Free;
  end;
end;

function DoPrecompute: string;
var
  D: TZstdCompressionDict;
  C: TZstdCompressor;
begin
  Packed_ := nil;
  C := nil;
  D := NewDict(Int(2));
  try
    D.PrecomputeCompress(Integer(Int(1)));
    C := TZstdCompressor.Create(5, D);
    Result := Keep(C.Compress(MakeData(F[3])));
    CheckStr(Brief(MakeData(F[3])), Brief(Unpacked(D)),
      'precomputed and back');
  finally
    C.Free;
    D.Free;
  end;
end;

type
  TMisuse = class
  private
    FIn, FOut: TBytesIO;
    FCompressor: TZstdCompressor;
    FDict: TZstdCompressionDict;
    FObj: TObject;
    function Obj: TZstdCompressionObj;
    function Chunker: TZstdCompressionChunker;
    function Writer: TZstdCompressionWriter;
    procedure Run(const Name: string);
  public
    constructor Create;
    destructor Destroy; override;
  end;

constructor TMisuse.Create;
begin
  FIn := TBytesIO.Create(PyIO.BytesOf('abc'));
  FOut := TBytesIO.Create;
  if Zstandard.LibAvailable then
    FCompressor := TZstdCompressor.Create;
end;

destructor TMisuse.Destroy;
begin
  FObj.Free;
  FCompressor.Free;
  FDict.Free;
  FOut.Free;
  FIn.Free;
  inherited Destroy;
end;

function TMisuse.Obj: TZstdCompressionObj;
begin
  Result := FObj as TZstdCompressionObj;
end;

function TMisuse.Chunker: TZstdCompressionChunker;
begin
  if FObj = nil then
    FObj := FCompressor.Chunker;
  Result := FObj as TZstdCompressionChunker;
end;

function TMisuse.Writer: TZstdCompressionWriter;
begin
  if FObj = nil then
    FObj := FCompressor.StreamWriter(FOut);
  Result := FObj as TZstdCompressionWriter;
end;

procedure TMisuse.Run(const Name: string);
var
  X, Data: TByteArray;
  N, M: Int64;
begin
  X := PyIO.BytesOf('x');
  case Name of
    'level': TZstdCompressor.Create(23).Free;
    'short':
      begin
        FObj := FCompressor.CompressObj(10);
        Obj.Flush;
      end;
    'long':
      begin
        FObj := FCompressor.CompressObj(3);
        Obj.Compress(PyIO.BytesOf('abcdefg'));
        Obj.Flush;
      end;
    'objtwice', 'objafter', 'objmode':
      begin
        FObj := FCompressor.CompressObj;
        if Name = 'objmode' then
          Obj.Flush(7);
        Obj.Flush;
        if Name = 'objtwice' then
          Obj.Flush
        else
          Obj.Compress(X);
      end;
    'chunkafter', 'chunkflush', 'chunktwice':
      begin
        Chunker.Finish;
        case Name of
          'chunkafter': Chunker.Compress(X);
          'chunkflush': Chunker.Flush;
        else
          Chunker.Finish;
        end;
      end;
    'writeclosed':
      begin
        Writer.Close;
        Writer.Write(X);
      end;
    'flushclosed':
      begin
        Writer.Close;
        Writer.Flush;
      end;
    'flushmode': Writer.FlushTo(5);
    'writershort':
      begin
        FObj := FCompressor.StreamWriter(FOut, 100);
        Writer.Close;
      end;
    'readclosed', 'readnegative', 'read1negative':
      begin
        FObj := FCompressor.StreamReader(PyIO.BytesOf('abc'));
        case Name of
          'readclosed':
            begin
              TZstdCompressionReader(FObj).Close;
              TZstdCompressionReader(FObj).Read(1);
            end;
          'readnegative':
            TZstdCompressionReader(FObj).TryRead(-5, Data);
        else
          TZstdCompressionReader(FObj).TryRead1(-5, Data);
        end;
      end;
    'copyshort': FCompressor.CopyStream(FIn, FOut, N, M, 100);
    'itershort':
      begin
        FObj := FCompressor.ReadToIter(FIn, 100);
        while TZstdChunks(FObj).MoveNext do
          ;
      end;
    'dictfull':
      begin
        FDict := TZstdCompressionDict.Create(PyIO.BytesOf('foo'),
          DICT_TYPE_FULLDICT);
        FObj := TZstdCompressor.Create(3, FDict);
        TZstdCompressor(FObj).Compress(PyIO.BytesOf('abc'));
      end;
    'dictprecompute':
      begin
        FDict := TZstdCompressionDict.Create(PyIO.BytesOf('foo'));
        FDict.PrecomputeCompress(0);
      end;
    'train': FDict := Zstandard.TrainDictionary(8192, nil);
    'trainsmall': FDict := Zstandard.TrainDictionary(10, Samples);
    'dictwrong':
      begin
        FDict := TZstdCompressionDict.Create(
          PyIO.BytesOf('foofoofoofoofoofoofoofoofoo'), DICT_TYPE_FULLDICT);
        TZstdDecompressor.Create(FDict).Free;
      end;
    'dformat': TZstdDecompressor.Create(nil, 0, 5).Free;
    'openmode': Zstandard.Open(FOut, 'rx').Free;
  else
    raise Exception.Create(Name);
  end;
end;

{ '-' for what needs the library, if there is none }
function DoMisuse: string;
var
  M: TMisuse;
begin
  case F[1] of
    'dictwrong', 'dformat', 'openmode', 'dictprecompute': ;
  else
    if not Zstandard.LibAvailable then
      Exit('-');
  end;
  M := TMisuse.Create;
  try
    M.Run(F[1]);
    Result := 'ok';
  finally
    M.Free;
  end;
end;

{ ---- the rows ---- }

function RunRow: string;
begin
  case F[0] of
    'ddec', 'dobj', 'dread', 'dwrite', 'diter', 'dcopy':
      Result := DoDecompress;
    'window': Result := DoWindow;
    'fparams': Result := DoFrameParameters;
    'fsize':
      Result := IntToStr(Zstandard.FrameContentSize(FromB64(F[1])));
    'fhead':
      Result := IntToStr(Zstandard.FrameHeaderSize(FromB64(F[1])));
    'chain': Result := DoChain;
    'misuse': Result := DoMisuse;
    'params', 'level': Result := DoParams;
    'train': Result := DoTrain;
    'precompute': Result := DoPrecompute;
  else
    raise Exception.Create('no such row: ' + F[0]);
  end;
end;

procedure TestRow(Index: Integer);
var
  Got, What: string;
  Dict: TZstdCompressionDict;
  I: Integer;
begin
  F := ROWS[Index].Split([#9]);
  { Split leaves out an empty last field }
  I := Length(F);
  SetLength(F, ROWS[Index].CountChar(#9) + 1);
  for I := I to High(F) do
    F[I] := '';
  What := Format('row %d', [Index]);
  for I := 0 to High(F) - 1 do
    What := What + ' ' + System.Copy(F[I], 1, 60);
  case F[0] of
    'dict':
      begin
        DictData[1] := MakeData('77:w:600');
        DictData[2] := FromB64(F[1]);
        Exit;
      end;
    'dictid':
      begin
        Dict := NewDict(Int(1));
        CheckInt64(Int(2), Dict.DictId, What);
        Dict.Free;
        Exit;
      end;
    'call', 'cobj', 'cchunk', 'cread', 'cwrite', 'citer', 'ccopy':
      begin
        if Zstandard.LibAvailable then
          TestCompress(What);
        Exit;
      end;
    'params', 'level', 'train', 'precompute':
      if not Zstandard.LibAvailable then
        Exit;
  end;
  try
    Got := Short(RunRow);
  except
    on E: Exception do
      Got := ErrorText(E);
  end;
  if Got = '-' then
    Exit;
  { what may be another choice of another version }
  case F[0] of
    'level', 'train', 'precompute':
      if not SameVersion then
        Exit;
    'misuse':
      { the reason differs }
      if (F[1] = 'dictfull') and not SameVersion then
      begin
        Check(Got.StartsWith('ZstdError: cannot compress: '), What);
        Exit;
      end;
  end;
  CheckStr(F[High(F)], Got, What);
end;

{ ---- what the rows do not have ---- }

{ a frame that Python made }
function GoodFrame(out Text: TByteArray): TByteArray;
begin
  Text := MakeData('9:w:900');
  Result := FromB64(GOOD_FRAME);
end;

procedure TestOpen;
var
  Folder, Name: string;
  R, W: TIOBase;
  Raw: TFileIO;
  Memory: TBytesIO;
  Frame, Text: TByteArray;
  Line: string;
begin
  Frame := GoodFrame(Text);
  Folder := Tempfile.MkDTemp;
  Name := Folder + PathDelim + 'a.zst';
  Raw := TFileIO.Create(Name, 'w');
  Raw.Write(Frame);
  Raw.Free;
  R := Zstandard.Open(Name);
  Check(R is TZstdDecompressionReader, 'open for bytes');
  CheckBytes(Text, TZstdDecompressionReader(R).Read, 'open and read');
  R.Free;
  R := Zstandard.Open(Name, 'rt');
  Check(R is TTextIOWrapper, 'open for text');
  Line := TTextIOWrapper(R).ReadLine;
  CheckStr(PyIO.BytesToRaw(Part(Text, 0, 12)), System.Copy(Line, 1, 12),
    'open and read a line');
  R.Free;
  Memory := TBytesIO.Create(Frame);
  R := Zstandard.Open(Memory);
  R.Close;
  Check(not Memory.Closed, 'closefd is not set');
  R.Free;
  R := Zstandard.Open(Memory, 'rb', nil, nil, '', '', NewlineNone, True);
  R.Close;
  Check(Memory.Closed, 'closefd is set');
  R.Free;
  Memory.Free;
  if Zstandard.LibAvailable then
  begin
    W := Zstandard.Open(Name, 'wt');
    TTextIOWrapper(W).Write('one'#10'two'#10);
    W.Close;
    W.Free;
    W := Zstandard.Open(Name, 'ab');
    TZstdCompressionWriter(W).Write(PyIO.BytesOf('three'));
    { freeing closes }
    W.Free;
    Raw := TFileIO.Create(Name);
    Packed_ := Raw.ReadAll;
    Raw.Free;
    { as in Python, a text file has the line ends of the system }
    CheckStr('one' + LineEnding + 'two' + LineEnding + 'three',
      PyIO.BytesToRaw(Unpacked(nil)), 'open and write');
    R := Zstandard.Open(Name, 'r');
    CheckStr('one'#10'two'#10'three', TTextIOWrapper(R).Read,
      'Read goes over all frames');
    R.Free;
    R := Zstandard.Open(Name);
    CheckStr('one' + LineEnding + 'two' + LineEnding,
      PyIO.BytesToRaw(TZstdDecompressionReader(R).Read(100)),
      'Read with a size stops after a frame');
    R.Free;
  end;
  DeleteFile(Name);
  RemoveDir(Folder);
end;

procedure TestSimple;
var
  Frame, Text, Back: TByteArray;
  Error: string;
  D: TZstdDecompressor;
  R: TZstdDecompressionReader;
  Failed: Boolean;
  Line: TByteArray;
begin
  Frame := GoodFrame(Text);
  CheckBytes(Text, Zstandard.Decompress(Frame), 'Decompress');
  CheckBytes(Text, ZstdDecoder.DecompressFrames(Frame, Error),
    'DecompressFrames');
  CheckStr('', Error, 'no error');
  SetLength(Frame, Length(Frame) - 1);
  Back := ZstdDecoder.DecompressFrames(Frame, Error);
  CheckStr('Src size is incorrect', Error, 'a frame that ends too early');
  CheckInt(0, Length(Back), 'nothing for it');
  Check(Zstandard.EstimateDecompressionContextSize > 100000, 'an estimate');
  D := TZstdDecompressor.Create;
  Check(D.MemorySize >= Zstandard.EstimateDecompressionContextSize,
    'memory size');
  R := D.StreamReader(Frame);
  Check(R.Readable and not R.Writable and not R.Seekable and not R.IsATTY,
    'what a reader can do');
  Failed := False;
  try
    R.NextLine(Line);
  except
    on E: EPyUnsupportedOperation do
      Failed := True;
  end;
  Check(Failed, 'no lines');
  R.Free;
  D.Free;
  if not Zstandard.LibAvailable then
  begin
    Error := '';
    try
      Zstandard.Compress(Text);
    except
      on E: EZstdError do
        Error := E.Message;
    end;
    CheckStr('libzstd shared library not found', Error, 'no library');
    Exit;
  end;
  CheckBytes(Text, Zstandard.Decompress(Zstandard.Compress(Text)),
    'Compress');
end;

{ with several threads of the library, if it has them }
procedure TestThreads;
var
  C: TZstdCompressor;
  Data: TByteArray;
  A, B, P: UInt64;
begin
  Data := MakeData('4:m:3000000');
  try
    C := TZstdCompressor.Create(3, nil, True, True, True, 2);
  except
    on E: EZstdError do
      Exit;
  end;
  Packed_ := C.Compress(Data);
  CheckStr(Brief(Data), Brief(Unpacked(nil)), 'threads');
  C.FrameProgression(A, B, P);
  CheckInt64(Length(Data), B, 'consumed');
  Check(C.MemorySize > 100000, 'memory of a compressor');
  C.Free;
end;

var
  I: Integer;

begin
  if Zstandard.LibAvailable then
    SameVersion := Zstandard.LibVersion = GOLDEN_VERSION;
  for I := 0 to High(ROWS) do
    TestRow(I);
  TestSimple;
  TestOpen;
  if Zstandard.LibAvailable then
    TestThreads;
  Halt(TestFinish);
end.
