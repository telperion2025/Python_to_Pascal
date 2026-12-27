unit PyHash;

{ PyHash - the hash values of a 64-bit CPython.

  Translated from CPython 3.12.13 Python/pyhash.c (siphash13 and
  _Py_HashBytes), Python/bootstrap_hash.c (lcg_urandom),
  Objects/tupleobject.c (tuplehash) and the hash functions of int, str and
  bytes. See NOTICE.md for attribution (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  The values for bytes and str depend on a secret, which Python draws at
  random at each start unless the environment variable PYTHONHASHSEED has a
  number. Here the secret is that of PYTHONHASHSEED=0 until SetHashSeed
  gives another one, so a program has the same values in every run. Do not
  use such a table for keys that an attacker can choose.

  Every platform gets the values of a 64-bit Python. The hashes of floats
  and fractions, which need no secret, are in the unit Fractions.

  Down-port seams: 64-bit arithmetic with wrap-around, in one place. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, BigNum;

{ the secret that PYTHONHASHSEED=Seed gives }
procedure SetHashSeed(Seed: LongWord);
{ siphash13 with the two halves of a key }
function SipHash13(K0, K1: QWord; const Data: TByteArray): QWord;
{ hash() of bytes, str (UTF-8 here), int }
function HashBytes(const Data: TByteArray): Int64;
function HashStr(const S: string): Int64;
function HashInt(V: Int64): Int64;
function HashBigInt(const V: TBigNum): Int64;
{ hash() of a tuple, from the hashes of its items }
function HashTuple(const Hashes: array of Int64): Int64;

implementation

const
  { Python calculates with numbers modulo this prime }
  HashModulus = (Int64(1) shl 61) - 1;

var
  SecretK0: QWord = 0;
  SecretK1: QWord = 0;

{$PUSH}{$Q-}{$R-}
{ the sums must be able to go over their size }

procedure SetHashSeed(Seed: LongWord);
var
  X: LongWord;
  Key: array[0..1] of QWord;
  I: Integer;
begin
  Key[0] := 0;
  Key[1] := 0;
  { 0 stands for a secret of zeros }
  if Seed <> 0 then
  begin
    X := Seed;
    for I := 0 to 15 do
    begin
      X := LongWord(QWord(X) * 214013 + 2531011);
      Key[I div 8] := Key[I div 8] or
        (QWord((X shr 16) and $FF) shl (8 * (I mod 8)));
    end;
  end;
  SecretK0 := Key[0];
  SecretK1 := Key[1];
end;

function SipHash13(K0, K1: QWord; const Data: TByteArray): QWord;
var
  V0, V1, V2, V3, M: QWord;
  I, J, Blocks: Integer;

  procedure Round;
  begin
    V0 := V0 + V1;
    V2 := V2 + V3;
    V1 := RolQWord(V1, 13) xor V0;
    V3 := RolQWord(V3, 16) xor V2;
    V0 := RolQWord(V0, 32);
    V2 := V2 + V1;
    V0 := V0 + V3;
    V1 := RolQWord(V1, 17) xor V2;
    V3 := RolQWord(V3, 21) xor V0;
    V2 := RolQWord(V2, 32);
  end;

begin
  { the constants spell "somepseudorandomlygeneratedbytes" }
  V0 := K0 xor QWord($736F6D6570736575);
  V1 := K1 xor QWord($646F72616E646F6D);
  V2 := K0 xor QWord($6C7967656E657261);
  V3 := K1 xor QWord($7465646279746573);
  Blocks := Length(Data) div 8;
  { one round for each 8 bytes }
  for I := 0 to Blocks - 1 do
  begin
    M := 0;
    for J := 7 downto 0 do
      M := (M shl 8) or Data[I * 8 + J];
    V3 := V3 xor M;
    Round;
    V0 := V0 xor M;
  end;
  M := 0;
  { the rest, with the length in the highest byte }
  for J := High(Data) downto Blocks * 8 do
    M := (M shl 8) or Data[J];
  M := M or (QWord(Length(Data)) shl 56);
  V3 := V3 xor M;
  Round;
  V0 := V0 xor M;
  { marks the end, and three more rounds mix it }
  V2 := V2 xor $FF;
  Round;
  Round;
  Round;
  Result := V0 xor V1 xor V2 xor V3;
end;

function HashTuple(const Hashes: array of Int64): Int64;
const
  { from xxHash; the first two as signed numbers }
  Prime1 = Int64(-7046029288634856825);
  Prime2 = Int64(-4417276706812531889);
  Prime5 = 2870177450012600261;
var
  Acc: QWord;
  I: Integer;
begin
  Acc := Prime5;
  for I := 0 to High(Hashes) do
  begin
    Acc := Acc + QWord(Hashes[I]) * QWord(Prime2);
    Acc := RolQWord(Acc, 31);
    Acc := Acc * QWord(Prime1);
  end;
  { this number keeps hash(()) at its old value }
  Acc := Acc + (QWord(Length(Hashes)) xor (QWord(Prime5) xor 3527539));
  { -1 stands for an error in Python }
  if Acc = High(QWord) then
    Result := 1546275796
  else
    Result := Int64(Acc);
end;

function HashBytes(const Data: TByteArray): Int64;
begin
  if Length(Data) = 0 then
    Exit(0);
  Result := Int64(SipHash13(SecretK0, SecretK1, Data));
  { -1 stands for an error in Python }
  if Result = -1 then
    Result := -2;
end;
{$POP}

{ the character at P, which moves on; a byte that is not UTF-8 counts as
  one character, as surrogateescape has it }
function NextCode(const S: string; var P: Integer): LongWord;
var
  Lead: Byte;
  Extra, I: Integer;
begin
  Lead := Byte(S[P]);
  Extra := 0;
  Result := Lead;
  if (Lead >= $C2) and (Lead < $E0) then
  begin
    Extra := 1;
    Result := Lead and $1F;
  end
  else if (Lead >= $E0) and (Lead < $F0) then
  begin
    Extra := 2;
    Result := Lead and $0F;
  end
  else if (Lead >= $F0) and (Lead < $F5) then
  begin
    Extra := 3;
    Result := Lead and $07;
  end
  else if Lead >= $80 then
    Result := $DC00 + Lead;
  if P + Extra > Length(S) then
  begin
    Extra := 0;
    Result := $DC00 + Lead;
  end;
  for I := 1 to Extra do
    if (Byte(S[P + I]) and $C0) = $80 then
      Result := (Result shl 6) or (Byte(S[P + I]) and $3F)
    else
    begin
      Extra := 0;
      Result := $DC00 + Lead;
      Break;
    end;
  Inc(P, Extra + 1);
end;

function HashStr(const S: string): Int64;
var
  Codes: array of LongWord;
  Data: TByteArray;
  Count, P, Kind, I, J: Integer;
  Highest: LongWord;
begin
  { Python hashes the characters as it holds them, each in 1, 2 or 4
    bytes, as the highest one needs }
  Codes := nil;
  SetLength(Codes, Length(S));
  Count := 0;
  Highest := 0;
  P := 1;
  while P <= Length(S) do
  begin
    Codes[Count] := NextCode(S, P);
    if Codes[Count] > Highest then
      Highest := Codes[Count];
    Inc(Count);
  end;
  Kind := 1;
  if Highest > $FFFF then
    Kind := 4
  else if Highest > $FF then
    Kind := 2;
  Data := nil;
  SetLength(Data, Count * Kind);
  for I := 0 to Count - 1 do
    { the low byte first, as on all machines that matter }
    for J := 0 to Kind - 1 do
      Data[I * Kind + J] := (Codes[I] shr (8 * J)) and $FF;
  Result := HashBytes(Data);
end;

function HashInt(V: Int64): Int64;
begin
  { mod keeps the sign, as Python's hash does }
  Result := V mod HashModulus;
  if Result = -1 then
    Result := -2;
end;

function HashBigInt(const V: TBigNum): Int64;
var
  Q, R: TBigNum;
begin
  BigNum.BigFloorDivMod(BigNum.BigAbs(V),
    BigNum.BigFromInt64(HashModulus), Q, R);
  Result := BigNum.BigToInt64(R);
  if V.Negative then
    Result := -Result;
  if Result = -1 then
    Result := -2;
end;

end.
