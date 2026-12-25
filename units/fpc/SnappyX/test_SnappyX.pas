program test_SnappyX;

{ Tests of the unit SnappyX with data from the C library. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, HashLib, Binascii, SnappyX, TestKit;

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
begin
  Data := Sample(Kind, Size);
  Small := Binascii.A2bHex(Hex);
  TestKit.CheckInt(Size, SnappyX.SnappyLength(Small), 'length');
  TestKit.CheckBytes(Data, SnappyX.SnappyDecompress(Small),
    Format('%s: %s %d', [Codec, Kind, Size]));
  Small := SnappyX.SnappyCompress(Data);
  TestKit.CheckBytes(Data, SnappyX.SnappyDecompress(Small),
    Format('both ways: %s %d', [Kind, Size]));
end;

procedure CheckBad(const Hex: string);
begin
  try
    SnappyX.SnappyDecompress(Binascii.A2bHex(Hex));
    TestKit.Check(False, 'no error for ' + Hex);
  except
    on E: ESnappyError do
      TestKit.CheckStr('Error while decompressing: invalid input', E.Message,
        'error for ' + Hex);
  end;
end;

procedure CheckRest;
var
  Data, Small: TByteArray;
  I, Size: Integer;
begin
  { over the end of a block; sizes of every kind of element }
  for Size in [15, 63, 64, 65, 67, 68, 69, 127, 200] do
  begin
    Data := Sample('noise', 40000);
    for I := 0 to Size do
      Data[2000 + I] := Data[I];
    for I := 0 to Size do
      Data[30000 + I] := Data[I];
    Small := SnappyX.SnappyCompress(Data);
    TestKit.CheckBytes(Data, SnappyX.SnappyDecompress(Small),
      'a run of ' + IntToStr(Size));
  end;
  Data := Sample('words', 300000);
  Small := SnappyX.SnappyCompress(Data);
  TestKit.CheckBytes(Data, SnappyX.SnappyDecompress(Small), 'blocks');
  TestKit.Check(Length(Small) < 120000, 'smaller');
  Data := Sample('noise', 300000);
  Small := SnappyX.SnappyCompress(Data);
  TestKit.CheckBytes(Data, SnappyX.SnappyDecompress(Small), 'noise');
  TestKit.Check(Length(Small) < 300200, 'hardly larger');
  CheckBad('');
  CheckBad('80');
  CheckBad('ffffffff7f');
  CheckBad('050061');
  CheckBad('01');
  CheckBad('0508');
  CheckBad('040d01');
  CheckBad('08006111');
  CheckBad('08006111ff');
  CheckBad('0200610062' + '0063');
  { cut and changed data must not read or write elsewhere }
  Small := SnappyX.SnappyCompress(Sample('words', 500));
  for I := 0 to High(Small) do
  begin
    Data := Copy(Small);
    Data[I] := Data[I] xor $55;
    try
      SnappyX.SnappyDecompress(Data);
    except
      on E: ESnappyError do ;
    end;
    try
      SnappyX.SnappyDecompress(Copy(Small, 0, I));
      TestKit.Check(False, 'cut data');
    except
      on E: ESnappyError do ;
    end;
  end;
end;

{$I snappy_goldens.inc}

begin
  AllCases;
  CheckRest;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
