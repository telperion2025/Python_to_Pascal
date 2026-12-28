program test_ZlibX;

{ Console test runner for ZlibX and ZlibCore. Expected values are recorded
  from real CPython 3.12 with zlib 1.3 by src/zlib_goldens.py, which tells
  what the words of a case mean. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, PyStr, Binascii, TestKit, ZlibCore, ZlibX;

type
  TGoldenCase = record
    Line, Result: string;
  end;

{$I zlib_goldens.inc}

{ ---- the data and the forms of the generator ---- }

function FromHex(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(S, 2 * I + 1, 2));
end;

function Bytes(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function Text(const B: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(B));
  if B <> nil then
    Move(B[0], Result[1], Length(B));
end;

function Join(const A, B: TByteArray): TByteArray;
begin
  Result := Bytes(Text(A) + Text(B));
end;

function Slice(const B: TByteArray; Start, Count: Integer): TByteArray;
begin
  Result := Copy(B, Start, Count);
end;

function Make(const Spec: string): TByteArray;
const
  WORDS: array[0..7] of string = ('the ', 'cat ', 'sat ', 'on ', 'a mat',
    '.'#10, 'and then ', '0123');
var
  Parts: TStringArray;
  State: Int64;
  Kind, Size, Len, Dist, Count, I: Integer;
  B: Byte;
  W: string;

  function Rnd(N: Integer): Integer;
  begin
    State := (State * 1103515245 + 12345) and $7FFFFFFF;
    Result := (State shr 8) mod N;
  end;

  procedure Put(Value: Byte);
  begin
    if Len < Size then
      Result[Len] := Value;
    Inc(Len);
  end;

begin
  if Copy(Spec, 1, 1) = '=' then
    Exit(FromHex(Copy(Spec, 2, Length(Spec))));
  Parts := PyStr.Split(Spec, ':');
  Kind := StrToInt(Parts[0]);
  State := StrToInt(Parts[1]);
  Size := StrToInt(Parts[2]);
  Result := nil;
  SetLength(Result, Size);
  Len := 0;
  while Len < Size do
    case Kind of
      0: Put(Rnd(256));
      1: Put(97 + Rnd(4));
      2:
        begin
          B := Rnd(256);
          for I := 0 to Rnd(700) do
            Put(B);
        end;
      3:
        if (Len < 4) or (Rnd(3) = 0) then
          Put(Rnd(200))
        else
        begin
          if Rnd(2) = 1 then
            Dist := 40
          else
            Dist := 40000;
          if Dist > Len then
            Dist := Len;
          Dist := 1 + Rnd(Dist);
          Count := Rnd(9);
          Count := 3 + Rnd(1 shl Count);
          for I := 1 to Count do
            if Len < Size then
              Put(Result[Len - Dist]);
        end;
    else
      W := WORDS[Rnd(8)];
      for I := 1 to Length(W) do
        Put(Ord(W[I]));
    end;
end;

{ The head of a gzip stream names the system; the goldens are from Linux }
function AsOnLinux(const Data: TByteArray; const WBits: string): TByteArray;
const
  SYSTEM_AT = 9;
  LINUX_SYSTEM = 3;
begin
  Result := Data;
  if (StrToInt(WBits) > MAX_WBITS) and (Length(Data) > SYSTEM_AT) then
  begin
    Result := Copy(Data, 0, Length(Data));
    Result[SYSTEM_AT] := LINUX_SYSTEM;
  end;
end;

{ The CRC is that of another unit }
function Show(const Data: TByteArray): string;
begin
  if Length(Data) > 24 then
    Result := Format('%d:%s', [Length(Data),
      LowerCase(IntToHex(Binascii.Crc32(Data), 8))])
  else if Data = nil then
    Result := '-'
  else
    Result := Text(Binascii.Hexlify(Data));
end;

function Damage(const Data: TByteArray; const Spec: string): TByteArray;
var
  Part: string;
  Place: TStringArray;
  More: TByteArray;
  I: Integer;
begin
  Result := Copy(Data, 0, Length(Data));
  if Spec <> '-' then
    for Part in PyStr.Split(Spec, ',') do
      case Part[1] of
        'x':
          begin
            Place := PyStr.Split(Copy(Part, 2, Length(Part)), '.');
            I := StrToInt(Place[0]);
            Result[I] := Result[I] xor StrToInt(Place[1]);
          end;
        't': SetLength(Result, StrToInt(Copy(Part, 2, Length(Part))));
      else
        More := FromHex(Copy(Part, 2, Length(Part)));
        I := Length(Result);
        SetLength(Result, I + Length(More));
        Move(More[0], Result[I], Length(More));
      end;
end;

function Bit(Value: Boolean): string;
begin
  Result := IntToStr(Ord(Value));
end;

function Dictionary(const Spec: string): TByteArray;
begin
  if Spec = '-' then
    Result := nil
  else
    Result := Make(Spec);
end;

function ErrorText(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName + ': ' + E.Message
  else
    Result := E.ClassName + ': ' + E.Message;
end;

{ '12.7' as 12 and 7; Limit is Missing without one }
procedure StepNumbers(const Step: string; Missing: Integer;
  out Count, Limit: Integer);
var
  P: Integer;
  S: string;
begin
  S := Copy(Step, 2, Length(Step));
  Limit := Missing;
  P := Pos('.', S);
  if P > 0 then
  begin
    Limit := StrToInt(Copy(S, P + 1, Length(S)));
    SetLength(S, P - 1);
  end;
  Count := StrToIntDef(S, 0);
end;

procedure AddStep(var Steps: string; const Step: string);
begin
  if Steps <> '' then
    Steps := Steps + ' | ';
  Steps := Steps + Step;
end;

{ ---- the objects ---- }

function CompressorSteps(const A: TStringArray): string;
var
  C, C2: TZlibCompress;
  Data, Part: TByteArray;
  Step, R: string;
  Place, Count, Limit: Integer;
  Begun: Boolean;

  function ShowPart: string;
  begin
    { the head is in the first bytes that come }
    if not Begun then
      Part := AsOnLinux(Part, A[4]);
    Begun := Begun or (Part <> nil);
    Result := Show(Part);
  end;

begin
  Result := '';
  Data := Make(A[1]);
  Place := 0;
  Begun := False;
  C := ZlibX.CompressObj(StrToInt(A[2]), StrToInt(A[3]), StrToInt(A[4]),
    StrToInt(A[5]), StrToInt(A[6]), Dictionary(A[7]));
  try
    for Step in PyStr.Split(A[8], ',') do
    begin
      StepNumbers(Step, 0, Count, Limit);
      try
        case Step[1] of
          'c':
            begin
              Inc(Place, Count);
              Part := C.Compress(Slice(Data, Place - Count, Count));
              R := ShowPart;
            end;
          'f':
            begin
              Part := C.Flush(Count);
              R := ShowPart;
            end;
        else
          C2 := C.Copy;
          C.Free;
          C := C2;
          R := 'copy';
        end;
      except
        on E: Exception do
          R := ErrorText(E);
      end;
      AddStep(Result, R);
    end;
  finally
    C.Free;
  end;
end;

function Damaged(const A: TStringArray): TByteArray;
var
  C: TZlibCompress;
  Data, Tail: TByteArray;
begin
  C := ZlibX.CompressObj(StrToInt(A[2]), DEFLATED, StrToInt(A[3]),
    DEF_MEM_LEVEL, Z_DEFAULT_STRATEGY, Dictionary(A[4]));
  try
    Data := C.Compress(Make(A[1]));
    Tail := C.Flush;
  finally
    C.Free;
  end;
  Data := Join(Data, Tail);
  Result := Damage(AsOnLinux(Data, A[3]), A[5]);
end;

function DecompressorSteps(const A: TStringArray): string;
var
  D, D2: TZlibDecompress;
  Data: TByteArray;
  Step, R: string;
  Place, Count, Limit: Integer;
begin
  Result := '';
  Data := Damaged(A);
  Place := 0;
  D := ZlibX.DecompressObj(StrToInt(A[6]), Dictionary(A[7]));
  try
    for Step in PyStr.Split(A[8], ',') do
    begin
      StepNumbers(Step, 0, Count, Limit);
      try
        case Step[1] of
          'd':
            begin
              Inc(Place, Count);
              R := Show(D.Decompress(Slice(Data, Place - Count, Count),
                Limit));
            end;
          't': R := Show(D.Decompress(D.UnconsumedTail, Limit));
          'f': R := Show(D.Flush(Count));
        else
          D2 := D.Copy;
          D.Free;
          D := D2;
          R := 'copy';
        end;
      except
        on E: Exception do
          R := ErrorText(E);
      end;
      R := R + ' ' + Bit(D.Eof) + ' ' + Show(D.UnusedData);
      R := R + ' ' + Show(D.UnconsumedTail);
      AddStep(Result, R);
    end;
  finally
    D.Free;
  end;
end;

function KeepingSteps(const A: TStringArray): string;
var
  D: TZlibDecompressor;
  Data: TByteArray;
  Step, R: string;
  Place, Count, Limit: Integer;
begin
  Result := '';
  Data := Damaged(A);
  Place := 0;
  D := TZlibDecompressor.Create(StrToInt(A[6]), Dictionary(A[7]));
  try
    for Step in PyStr.Split(A[8], ',') do
    begin
      StepNumbers(Step, -1, Count, Limit);
      try
        R := Show(D.Decompress(Slice(Data, Place, Count), Limit));
      except
        on E: Exception do
          R := ErrorText(E);
      end;
      Inc(Place, Count);
      R := R + ' ' + Bit(D.Eof) + ' ' + Bit(D.NeedsInput);
      R := R + ' ' + Show(D.UnusedData);
      AddStep(Result, R);
    end;
  finally
    D.Free;
  end;
end;

function Run(const Line: string): string;
var
  A: TStringArray;
  Data: TByteArray;
  Start: Cardinal;
begin
  A := PyStr.Split(Line, ' ');
  try
    case A[0] of
      'sum':
        begin
          Data := Make(A[1]);
          Start := StrToInt64(A[2]);
          Result := LowerCase(IntToHex(ZlibX.Adler32(Data, Start), 8) + ' ' +
            IntToHex(ZlibX.Crc32(Data, Start), 8));
        end;
      'pack': Result := Show(AsOnLinux(ZlibX.Compress(Make(A[1]),
        StrToInt(A[2]), StrToInt(A[3])), A[3]));
      'unpack':
        begin
          Data := ZlibX.Compress(Make(A[1]), StrToInt(A[2]),
            StrToInt(A[3]));
          Data := Damage(AsOnLinux(Data, A[3]), A[4]);
          Result := Show(ZlibX.Decompress(Data, StrToInt(A[5]),
            StrToInt(A[6])));
        end;
      'raw': Result := Show(ZlibX.Decompress(FromHex(A[1]),
        StrToInt(A[2])));
      'cobj': Result := CompressorSteps(A);
      'dobj': Result := DecompressorSteps(A);
      'keep': Result := KeepingSteps(A);
    else
      Result := '?';
    end;
  except
    on E: Exception do
      Result := ErrorText(E);
  end;
end;

procedure TestGoldens;
var
  I: Integer;
begin
  for I := Low(ZLIB_CASES) to High(ZLIB_CASES) do
    CheckStr(ZLIB_CASES[I].Result, Run(ZLIB_CASES[I].Line),
      ZLIB_CASES[I].Line);
end;

{ ---- what Python's module does not have ---- }

procedure TestDictionaryOfKeeping;
var
  C: TZlibCompress;
  D: TZlibDecompressor;
  Data, Tail: TByteArray;
begin
  { CPython 3.12 stops with a SystemError here }
  C := ZlibX.CompressObj(6, DEFLATED, 15, 8, 0, Bytes('abcdefgh'));
  try
    Data := C.Compress(Bytes('defgh abcdefgh'));
    Tail := C.Flush;
  finally
    C.Free;
  end;
  Data := Join(Data, Tail);
  D := TZlibDecompressor.Create(15, Bytes('abcdefgh'));
  try
    CheckStr('defgh abcdefgh', Text(D.Decompress(Data)),
      'decompressor with a dictionary');
    CheckBool(True, D.Eof, 'decompressor with a dictionary: eof');
  finally
    D.Free;
  end;
end;

{ the byte that AsOnLinux hides }
procedure TestSystem;
const
  {$IFDEF WINDOWS}
  EXPECTED = 10;
  {$ELSE}
  EXPECTED = {$IFDEF DARWIN}19{$ELSE}3{$ENDIF};
  {$ENDIF}
var
  Data: TByteArray;
begin
  Data := ZlibX.Compress(Bytes('a'), 6, 31);
  CheckInt(EXPECTED, Data[9], 'the system in a gzip head');
end;

procedure TestCombine;
var
  A, B, AB: TByteArray;
begin
  A := Make('0:11:5000');
  B := Make('4:12:70001');
  AB := Join(A, B);
  CheckInt64(ZlibX.Adler32(AB), ZlibCore.Adler32Combine(ZlibX.Adler32(A),
    ZlibX.Adler32(B), Length(B)), 'Adler32Combine');
  CheckInt64(ZlibX.Crc32(AB), ZlibCore.Crc32Combine(ZlibX.Crc32(A),
    ZlibX.Crc32(B), Length(B)), 'Crc32Combine');
  CheckInt64(ZlibX.Crc32(A), ZlibCore.Crc32Combine(ZlibX.Crc32(A), 0, 0),
    'Crc32Combine with nothing');
end;

procedure TestUncompress;
var
  Data, Packed1, Back: TByteArray;
  Size, Used: QWord;
begin
  Data := Make('4:3:5000');
  Packed1 := ZlibX.Compress(Data);
  Back := nil;
  SetLength(Back, 5000);

  Size := Length(Back);
  CheckInt(Z_OK, ZlibCore.Uncompress(@Back[0], Size, @Packed1[0],
    Length(Packed1)), 'Uncompress');
  CheckInt64(5000, Size, 'Uncompress: size');
  CheckBytes(Data, Back, 'Uncompress: data');

  { room for less }
  Size := 4999;
  CheckInt(Z_BUF_ERROR, ZlibCore.Uncompress(@Back[0], Size, @Packed1[0],
    Length(Packed1)), 'Uncompress without room');
  { a part of the stream, with room to spare }
  SetLength(Back, 5001);
  Size := Length(Back);
  CheckInt(Z_DATA_ERROR, ZlibCore.Uncompress(@Back[0], Size, @Packed1[0],
    Length(Packed1) - 1), 'Uncompress of a part');

  { and more than the stream }
  SetLength(Packed1, Length(Packed1) + 3);
  Size := Length(Back);
  Used := Length(Packed1);
  CheckInt(Z_OK, ZlibCore.Uncompress2(@Back[0], Size, @Packed1[0], Used),
    'Uncompress2');
  CheckInt64(Length(Packed1) - 3, Used, 'Uncompress2: used');

  Size := ZlibCore.CompressBound(5000);
  SetLength(Packed1, Size);
  CheckInt(Z_OK, ZlibCore.Compress2(@Packed1[0], Size, @Data[0], 5000, 9),
    'Compress2');
  SetLength(Packed1, Size);
  CheckStr(Show(ZlibX.Compress(Data, 9)), Show(Packed1), 'Compress2: data');
end;

{ The head of a gzip stream, written and read }
procedure TestGzipHeader;
var
  Strm: TZStream;
  Head, Seen: TGzHeader;
  Name, Comment, Extra: AnsiString;
  Packed1, Back: array[0..299] of Byte;
  NameRoom, CommentRoom, ExtraRoom: array[0..19] of AnsiChar;
  Count: Integer;
  Data: AnsiString;
begin
  Name := 'cat.txt';
  Comment := 'on the mat';
  Extra := 'xyz12';
  Data := 'the cat sat on the mat';
  FillChar(Strm, SizeOf(Strm), 0);
  FillChar(Packed1, SizeOf(Packed1), 0);
  FillChar(Back, SizeOf(Back), 0);
  FillChar(Head, SizeOf(Head), 0);
  FillChar(NameRoom, SizeOf(NameRoom), 0);
  FillChar(CommentRoom, SizeOf(CommentRoom), 0);
  FillChar(ExtraRoom, SizeOf(ExtraRoom), 0);
  Head.Name := PByte(PAnsiChar(Name));
  Head.Comment := PByte(PAnsiChar(Comment));
  Head.Extra := PByte(PAnsiChar(Extra));
  Head.extra_len := Length(Extra);
  Head.time := 123456789;
  Head.hcrc := 1;
  Head.os := 7;
  CheckInt(Z_OK, ZlibCore.DeflateInit2(Strm, 9, Z_DEFLATED, 31, 8, 0),
    'gzip head: init');
  CheckInt(Z_OK, ZlibCore.DeflateSetHeader(Strm, @Head), 'gzip head: set');
  Strm.next_in := PByte(PAnsiChar(Data));
  Strm.avail_in := Length(Data);
  Strm.next_out := @Packed1[0];
  Strm.avail_out := SizeOf(Packed1);
  CheckInt(Z_STREAM_END, ZlibCore.Deflate(Strm, Z_FINISH),
    'gzip head: deflate');
  Count := Strm.total_out;
  CheckInt(Z_OK, ZlibCore.DeflateEnd(Strm), 'gzip head: deflate end');

  FillChar(Strm, SizeOf(Strm), 0);
  FillChar(Seen, SizeOf(Seen), 0);
  Seen.Name := @NameRoom[0];
  Seen.name_max := SizeOf(NameRoom);
  Seen.Comment := @CommentRoom[0];
  Seen.comm_max := SizeOf(CommentRoom);
  Seen.Extra := @ExtraRoom[0];
  Seen.extra_max := SizeOf(ExtraRoom);
  CheckInt(Z_OK, ZlibCore.InflateInit2(Strm, 31), 'gzip head: init back');
  CheckInt(Z_OK, ZlibCore.InflateGetHeader(Strm, @Seen), 'gzip head: get');
  Strm.next_in := @Packed1[0];
  Strm.avail_in := Count;
  Strm.next_out := @Back[0];
  Strm.avail_out := SizeOf(Back);
  CheckInt(Z_STREAM_END, ZlibCore.Inflate(Strm, Z_FINISH),
    'gzip head: inflate');
  CheckInt(Z_OK, ZlibCore.InflateEnd(Strm), 'gzip head: inflate end');
  CheckStr(Data, PAnsiChar(@Back[0]), 'gzip head: data');
  CheckStr(Name, PAnsiChar(@NameRoom[0]), 'gzip head: name');
  CheckStr(Comment, PAnsiChar(@CommentRoom[0]), 'gzip head: comment');
  CheckStr(Extra, PAnsiChar(@ExtraRoom[0]), 'gzip head: extra');
  CheckInt64(123456789, Seen.time, 'gzip head: time');
  CheckInt(7, Seen.os, 'gzip head: os');
  CheckInt(1, Seen.done, 'gzip head: done');
end;

{ After damage, on from the next full flush }
procedure TestSync;
var
  C: TZlibCompress;
  Data, Part: TByteArray;
  Back: array[0..99] of Byte;
  Strm: TZStream;
begin
  C := ZlibX.CompressObj;
  try
    Data := C.Compress(Bytes('lost words'));
    Part := C.Flush(Z_FULL_FLUSH);
    Data := Join(Data, Part);
    Part := C.Compress(Bytes('kept words'));
    Data := Join(Data, Part);
    Part := C.Flush;
    Data := Join(Data, Part);
  finally
    C.Free;
  end;
  Data[2] := $FF;
  FillChar(Back, SizeOf(Back), 0);
  FillChar(Strm, SizeOf(Strm), 0);
  CheckInt(Z_OK, ZlibCore.InflateInit(Strm), 'sync: init');
  Strm.next_in := @Data[0];
  Strm.avail_in := Length(Data);
  Strm.next_out := @Back[0];
  Strm.avail_out := SizeOf(Back);
  CheckInt(Z_DATA_ERROR, ZlibCore.Inflate(Strm, Z_NO_FLUSH), 'sync: damage');
  Strm.next_out := @Back[0];
  Strm.avail_out := SizeOf(Back);
  CheckInt(Z_OK, ZlibCore.InflateSync(Strm), 'sync');
  { the sum at the end, that of all data, is not looked at any more }
  CheckInt(Z_STREAM_END, ZlibCore.Inflate(Strm, Z_NO_FLUSH), 'sync: on');
  CheckStr('kept words', PAnsiChar(@Back[0]), 'sync: data');
  CheckInt(Z_OK, ZlibCore.InflateEnd(Strm), 'sync: end');
end;

begin
  TestGoldens;
  TestDictionaryOfKeeping;
  TestCombine;
  TestUncompress;
  TestGzipHeader;
  TestSync;
  TestSystem;
  CheckStr('1.3', ZlibCore.ZlibVersion, 'version');
  CheckStr('data error', ZlibCore.ZError(Z_DATA_ERROR), 'ZError');
  Halt(TestFinish);
end.
