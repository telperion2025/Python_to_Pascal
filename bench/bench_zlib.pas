program bench_zlib;
{ ZlibX benchmark: compress and decompress 10 MB of log lines at three levels,
  and the check sums of it. See bench/README.md. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, PyTypes, ZlibX;
const
  SIZE = 10000000;
  REPS = 5;
var
  Data: TByteArray;

procedure MakeData;
const
  WORDS: array[0..7] of string = ('error', 'warning', 'info', 'user', 'login',
    'timeout', 'request', 'done');
var
  State: Int64;
  Len: Integer;

  procedure Put(const S: string);
  var
    I: Integer;
  begin
    for I := 1 to Length(S) do
      if Len < SIZE then
      begin
        Data[Len] := Ord(S[I]);
        Inc(Len);
      end;
  end;

  function Rnd(N: Integer): Integer;
  begin
    State := (State * 1103515245 + 12345) and $7FFFFFFF;
    Result := (State shr 8) mod N;
  end;

begin
  SetLength(Data, SIZE);
  State := 42;
  Len := 0;
  while Len < SIZE do
  begin
    Put(WORDS[Rnd(8)]);
    if Rnd(4) = 0 then
      Put(' id=' + IntToStr(Rnd(100000)) + #10)
    else
      Put(' ');
  end;
end;

procedure Report(const Name: string; Total: QWord; Check: Cardinal);
begin
  WriteLn('zlib_fpc: ', Name, ' avg_ms=', Format('%.1f', [Total / REPS]),
    ' checksum=', Check);
end;

var
  Level, Rep: Integer;
  Packed1, Back: TByteArray;
  T0, Packing, Unpacking: QWord;
  Check: Cardinal;
begin
  MakeData;
  Level := 1;
  while Level <= 9 do
  begin
    Packing := 0;
    Unpacking := 0;
    for Rep := 1 to REPS do
    begin
      T0 := GetTickCount64;
      Packed1 := ZlibX.Compress(Data, Level);
      Inc(Packing, GetTickCount64 - T0);
      T0 := GetTickCount64;
      Back := ZlibX.Decompress(Packed1);
      Inc(Unpacking, GetTickCount64 - T0);
    end;
    Report('compress level ' + IntToStr(Level), Packing,
      ZlibX.Crc32(Packed1));
    Report('decompress level ' + IntToStr(Level), Unpacking,
      ZlibX.Crc32(Back));
    { 1, 6, 9 }
    if Level = 1 then
      Level := 6
    else
      Inc(Level, 3);
  end;
  T0 := GetTickCount64;
  for Rep := 1 to REPS do
    Check := ZlibX.Crc32(Data);
  Report('crc32', GetTickCount64 - T0, Check);
  T0 := GetTickCount64;
  for Rep := 1 to REPS do
    Check := ZlibX.Adler32(Data);
  Report('adler32', GetTickCount64 - T0, Check);
end.
