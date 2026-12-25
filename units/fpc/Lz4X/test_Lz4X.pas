program test_Lz4X;

{ Tests of the unit Lz4X with data from the C library. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, HashLib, Binascii, Lz4X, TestKit;

{ the same data as sample in src/snappy_goldens.py }
function Sample(const Kind: string; Size: Integer): TByteArray;
const
  cWords: array[0..2] of string = ('alpha ', 'beta ', 'gamma ');
var
  State: Int64;
  I, K, Used: Integer;
  Word_: string;
begin
  Result := nil;
  SetLength(Result, Size + 8);
  State := 1;
  Used := 0;
  for I := 0 to Size - 1 do
  begin
    State := (State * 1103515245 + 12345) mod 2147483648;
    if Kind = 'noise' then
      Result[I] := (State shr 16) and 255
    else if Kind = 'steps' then
      Result[I] := (I div 7) mod 256
    else if Kind = 'same' then
      Result[I] := 120
    else if Used < Size then
    begin
      Word_ := cWords[(State shr 16) mod 3];
      for K := 1 to Length(Word_) do
      begin
        Result[Used] := Ord(Word_[K]);
        Inc(Used);
      end;
    end;
  end;
  SetLength(Result, Size);
end;

procedure CheckCase(const Codec, Kind: string; Size: Integer;
  const Hex: string);
var
  Data, Small: TByteArray;
  What: string;
begin
  Data := Sample(Kind, Size);
  Small := Binascii.A2bHex(Hex);
  What := Format('%s: %s %d', [Codec, Kind, Size]);
  if Codec = 'lz4' then
  begin
    TestKit.CheckBytes(Data, Lz4X.Lz4Decompress(Small), What);
    Small := Lz4X.Lz4Compress(Data, Odd(Size));
    TestKit.CheckBytes(Data, Lz4X.Lz4Decompress(Small), 'again ' + What);
  end
  else
  begin
    TestKit.CheckBytes(Data, Lz4X.Lz4DecompressBlock(Small), What);
    Small := Lz4X.Lz4CompressBlock(Data);
    TestKit.CheckBytes(Data, Lz4X.Lz4DecompressBlock(Small, Size),
      'again ' + What);
  end;
end;

procedure CheckBad(const Data: TByteArray; const Expected: string);
begin
  try
    Lz4X.Lz4Decompress(Data);
    TestKit.Check(False, 'no error: ' + Expected);
  except
    on E: ELz4Error do
      TestKit.CheckStr('Decompression failed: ' + Expected, E.Message,
        'error');
  end;
end;

procedure CheckHash(const Text: string; Seed, Expected: LongWord);
var
  Data: TByteArray;
begin
  Data := nil;
  SetLength(Data, Length(Text));
  if Text <> '' then
    Move(Text[1], Data[0], Length(Text));
  TestKit.CheckStr(IntToHex(Expected, 8),
    IntToHex(Lz4X.XxHash32(Data, Seed), 8), 'hash of ' + Text);
end;

procedure CheckRest;
var
  Data, Small: TByteArray;
  I: Integer;
begin
  CheckHash('', 0, $02CC5D05);
  CheckHash('a', 0, $550D7456);
  CheckHash('abc', 0, $32D153FF);
  CheckHash('Nobody inspects the spammish repetition', 0, $E2293B2F);

  Data := Sample('words', 5000000);
  Small := Lz4X.Lz4Compress(Data, True);
  TestKit.Check(Data[4999999] = Lz4X.Lz4Decompress(Small)[4999999],
    'two blocks');
  TestKit.Check(Length(Small) < 2500000, 'smaller');
  Data := Sample('noise', 300000);
  Small := Lz4X.Lz4Compress(Data);
  TestKit.CheckInt(300000 + 23, Length(Small), 'as it is');
  TestKit.CheckBytes(Data, Lz4X.Lz4Decompress(Small), 'noise');

  Data := Sample('words', 500);
  Small := Lz4X.Lz4Compress(Data, True);
  TestKit.CheckInt(1000, Length(Lz4X.Lz4Decompress(Binascii.A2bHex(
    HashLib.BytesToHex(Small) + '502a4d180200000001ff' +
    HashLib.BytesToHex(Small)))), 'two frames');
  CheckBad(nil, 'the data ends too early');
  CheckBad(Copy(Small, 0, 60), 'the data ends too early');
  CheckBad(Copy(Small, 1, 60), 'no LZ4 frame');
  Small[6] := Small[6] xor 1;
  CheckBad(Small, 'wrong checksum of the header');
  Small[6] := Small[6] xor 1;
  Small[High(Small)] := Small[High(Small)] xor 1;
  CheckBad(Small, 'wrong checksum of the content');
  try
    Lz4X.Lz4DecompressBlock(Lz4X.Lz4CompressBlock(Data), 499);
    TestKit.Check(False, 'too large');
  except
    on E: ELz4Error do
      TestKit.CheckStr('Decompression failed: invalid input', E.Message,
        'too large');
  end;

  Small := Lz4X.Lz4CompressBlock(Data);
  for I := 0 to High(Small) do
  begin
    Data := Copy(Small);
    Data[I] := Data[I] xor $55;
    try
      Lz4X.Lz4DecompressBlock(Data);
    except
      on E: ELz4Error do ;
    end;
    try
      Lz4X.Lz4DecompressBlock(Copy(Small, 0, I), 500);
    except
      on E: ELz4Error do ;
    end;
  end;
end;

{$I lz4_goldens.inc}

begin
  AllCases;
  CheckRest;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
