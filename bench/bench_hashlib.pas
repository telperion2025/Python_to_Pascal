program bench_hashlib;
{ hashlib benchmark: MD5/SHA-256/SHA-512 over 10 MB of deterministic
  data. Python counterpart: bench_hashlib.py (OpenSSL-backed).
  See bench/README.md. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses
  SysUtils, PyTypes, HashLib;

const
  N = 10000000;

var
  Data: TByteArray;
  I: Integer;
  T0: QWord;
  Ms: Int64;

function HexOf(H: THashState): string;
begin
  Result := H.HexDigest;
  H.Free;
end;

begin
  SetLength(Data, N);
  for I := 0 to N - 1 do
    Data[I] := Byte((I * 31 + 7) and $FF);

  T0 := GetTickCount64;
  WriteLn('md5 hex=', HexOf(Md5(Data)));
  Ms := GetTickCount64 - T0;
  WriteLn('md5_ms=', Ms);

  T0 := GetTickCount64;
  WriteLn('sha256 hex=', HexOf(Sha256(Data)));
  Ms := GetTickCount64 - T0;
  WriteLn('sha256_ms=', Ms);

  T0 := GetTickCount64;
  WriteLn('sha512 hex=', HexOf(Sha512(Data)));
  Ms := GetTickCount64 - T0;
  WriteLn('sha512_ms=', Ms);
end.
