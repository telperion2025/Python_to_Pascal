unit lisa_randomx;

{ lisa_randomx - Lisa Pascal (Clascal-era) dialect random subset (M9).

  Down-port subset of units/fpc/RandomX/RandomX.pas (itself a port
  of CPython Lib/random.py): MT19937 with CPython's integer seeding
  (init_by_array over little-endian 32-bit chunks of |seed|), giving
  bit-identical streams for the same seed. Implemented here:
  random(), getrandbits (<= 64 bits), randint/randrange bounds,
  uniform, choice, shuffle, sample (CPython pool/selected-set
  selection), and gauss (with the cached spare value).

  Documented subset deviations: seeds are Int64 (Python accepts
  arbitrary-size ints); getrandbits is capped at 64 bits;
  betavariate/gammavariate/expovariate/normalvariate (polar
  method)/vonmisesvariate/weibullvariate/lognormvariate/paretovariate
  and triangular are not ported.

  Note: lisa_RandomDouble forces Double intermediates — in tp mode
  LongWord*Real arithmetic would truncate to 48-bit TP Real.

  Errors set lisa_LastError: 1 = empty range, 2 = empty choice,
  3 = sample larger than population, 4 = getrandbits out of range.

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_randomx (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_RErrNone = 0;
  lisa_RErrEmptyRange = 1;
  lisa_RErrEmptyChoice = 2;
  lisa_RErrSampleLarger = 3;
  lisa_RErrBitsRange = 4;

type
  lisa_RState = record
    Mt: array[0..623] of LongWord;
    Index: Integer;
    GaussNext: Double;
    HasGauss: Boolean;
  end;

  lisa_RBuffer = record
    Data: array[0..255] of Double;
    Count: Integer;
  end;

  lisa_KeyArray = array[0..3] of LongWord;

var
  lisa_LastError: Integer;

procedure lisa_RandomSeed(var S: lisa_RState; Seed: Int64);
procedure lisa_RandomSeedUInt32(var S: lisa_RState; Seed: LongWord);
function lisa_RandomUInt32(var S: lisa_RState): LongWord;
function lisa_RandomDouble(var S: lisa_RState): Double;
function lisa_Getrandbits(var S: lisa_RState; K: LongInt;
  var OutBits: UInt64): Boolean;
function lisa_Randbelow(var S: lisa_RState; N: LongInt;
  var OutVal: LongInt): Boolean;
function lisa_Randint(var S: lisa_RState; Lo: LongInt;
  Hi: LongInt): LongInt;
function lisa_Uniform(var S: lisa_RState; A: Double;
  B: Double): Double;
function lisa_Choice(var S: lisa_RState; var Buf: lisa_RBuffer;
  var OutVal: Double): Boolean;
procedure lisa_Shuffle(var S: lisa_RState; var Buf: lisa_RBuffer);
function lisa_Sample(var S: lisa_RState; var Buf: lisa_RBuffer;
  K: LongInt; var OutBuf: lisa_RBuffer): Boolean;
function lisa_Gauss(var S: lisa_RState; Mu: Double;
  Sigma: Double): Double;

implementation

procedure InitGenrand(var S: lisa_RState; Seed: LongWord);
var
  I: Integer;
begin
  S.Mt[0] := Seed;
  for I := 1 to 623 do
    S.Mt[I] := LongWord(1812433253 *
      (S.Mt[I - 1] xor (S.Mt[I - 1] shr 30)) + LongWord(I));
  S.Index := 624;
  S.HasGauss := False;
  S.GaussNext := 0.0;
end;

procedure InitByArray(var S: lisa_RState; var Key: lisa_KeyArray;
  KeyLen: Integer);
var
  I, J, K: Integer;
begin
  InitGenrand(S, 19650218);
  I := 1;
  J := 0;
  K := 624;
  if KeyLen > K then
    K := KeyLen;
  while K > 0 do
  begin
    S.Mt[I] := LongWord((S.Mt[I] xor
      ((S.Mt[I - 1] xor (S.Mt[I - 1] shr 30)) *
      LongWord(1664525))) + Key[J] + LongWord(J));
    Inc(I);
    Inc(J);
    if I >= 624 then
    begin
      S.Mt[0] := S.Mt[623];
      I := 1;
    end;
    if J >= KeyLen then
      J := 0;
    Dec(K);
  end;
  K := 623;
  while K > 0 do
  begin
    S.Mt[I] := LongWord((S.Mt[I] xor
      ((S.Mt[I - 1] xor (S.Mt[I - 1] shr 30)) *
      LongWord(1566083941))) - LongWord(I));
    Inc(I);
    if I >= 624 then
    begin
      S.Mt[0] := S.Mt[623];
      I := 1;
    end;
    Dec(K);
  end;
  S.Mt[0] := $80000000;
end;

procedure lisa_RandomSeed(var S: lisa_RState; Seed: Int64);
var
  Key: lisa_KeyArray;
  KeyLen: Integer;
  Mag: UInt64;
begin
  lisa_LastError := lisa_RErrNone;
  Key[0] := 0;
  Key[1] := 0;
  Key[2] := 0;
  Key[3] := 0;
  if Seed < 0 then
    Mag := UInt64(-(Seed + 1)) + 1
  else
    Mag := UInt64(Seed);
  KeyLen := 0;
  if Mag = 0 then
  begin
    Key[0] := 0;
    KeyLen := 1;
  end
  else
  begin
    while Mag > 0 do
    begin
      Key[KeyLen] := LongWord(Mag and $FFFFFFFF);
      Mag := Mag shr 32;
      Inc(KeyLen);
    end;
  end;
  InitByArray(S, Key, KeyLen);
  S.Index := 624;
  S.HasGauss := False;
end;

procedure lisa_RandomSeedUInt32(var S: lisa_RState; Seed: LongWord);
var
  Key: lisa_KeyArray;
begin
  Key[0] := Seed;
  Key[1] := 0;
  Key[2] := 0;
  Key[3] := 0;
  InitByArray(S, Key, 1);
  S.Index := 624;
  S.HasGauss := False;
end;

procedure Twist(var S: lisa_RState);
var
  I: Integer;
  X, XA: LongWord;
begin
  for I := 0 to 623 do
  begin
    X := (S.Mt[I] and $80000000) or
      (S.Mt[(I + 1) mod 624] and $7FFFFFFF);
    XA := X shr 1;
    if (X and 1) <> 0 then
      XA := XA xor $9908B0DF;
    S.Mt[I] := S.Mt[(I + 397) mod 624] xor XA;
  end;
  S.Index := 0;
end;

function lisa_RandomUInt32(var S: lisa_RState): LongWord;
var
  Y: LongWord;
begin
  lisa_LastError := lisa_RErrNone;
  if S.Index >= 624 then
    Twist(S);
  Y := S.Mt[S.Index];
  Inc(S.Index);
  Y := Y xor (Y shr 11);
  Y := Y xor ((Y shl 7) and $9D2C5680);
  Y := Y xor ((Y shl 15) and $EFC60000);
  Y := Y xor (Y shr 18);
  lisa_RandomUInt32 := Y;
end;

function lisa_RandomDouble(var S: lisa_RState): Double;
var
  A, B: LongWord;
  HiPart, LoPart, Res, Scale: Double;
begin
  A := lisa_RandomUInt32(S);
  B := lisa_RandomUInt32(S);
  HiPart := A shr 5;
  LoPart := B shr 6;
  Scale := 1.0 / 9007199254740992.0;
  Res := HiPart * 67108864.0 + LoPart;
  lisa_RandomDouble := Res * Scale;
end;

function lisa_Getrandbits(var S: lisa_RState; K: LongInt;
  var OutBits: UInt64): Boolean;
var
  Words, Remaining, I: LongInt;
  W: LongWord;
begin
  lisa_LastError := lisa_RErrNone;
  OutBits := 0;
  if (K < 0) or (K > 64) then
  begin
    lisa_LastError := lisa_RErrBitsRange;
    lisa_Getrandbits := False;
    Exit;
  end;
  if K = 0 then
  begin
    lisa_Getrandbits := True;
    Exit;
  end;
  Words := (K + 31) div 32;
  for I := 0 to Words - 1 do
  begin
    W := lisa_RandomUInt32(S);
    Remaining := K - I * 32;
    if Remaining < 32 then
      W := W shr (32 - Remaining);
    OutBits := OutBits or (UInt64(W) shl (I * 32));
  end;
  lisa_Getrandbits := True;
end;

function BitLength64(V: UInt64): LongInt;
var
  Res: LongInt;
begin
  Res := 0;
  while V > 0 do
  begin
    Inc(Res);
    V := V shr 1;
  end;
  BitLength64 := Res;
end;

function lisa_Randbelow(var S: lisa_RState; N: LongInt;
  var OutVal: LongInt): Boolean;
var
  Bits: UInt64;
  K: LongInt;
  Ok: Boolean;
begin
  lisa_LastError := lisa_RErrNone;
  OutVal := 0;
  if N <= 0 then
  begin
    lisa_LastError := lisa_RErrEmptyRange;
    lisa_Randbelow := False;
    Exit;
  end;
  K := BitLength64(UInt64(N));
  repeat
    Ok := lisa_Getrandbits(S, K, Bits);
  until not Ok or (Bits < UInt64(N));
  if not Ok then
  begin
    lisa_Randbelow := False;
    Exit;
  end;
  OutVal := LongInt(Bits);
  lisa_Randbelow := True;
end;

function lisa_Randint(var S: lisa_RState; Lo: LongInt;
  Hi: LongInt): LongInt;
var
  Width, Draw: LongInt;
  Ok: Boolean;
begin
  lisa_LastError := lisa_RErrNone;
  if Lo > Hi then
  begin
    lisa_LastError := lisa_RErrEmptyRange;
    lisa_Randint := Lo;
    Exit;
  end;
  Width := Hi - Lo + 1;
  Ok := lisa_Randbelow(S, Width, Draw);
  if not Ok then
    lisa_Randint := Lo
  else
    lisa_Randint := Lo + Draw;
end;

function lisa_Uniform(var S: lisa_RState; A: Double;
  B: Double): Double;
begin
  lisa_Uniform := A + (B - A) * lisa_RandomDouble(S);
end;

function lisa_Choice(var S: lisa_RState; var Buf: lisa_RBuffer;
  var OutVal: Double): Boolean;
var
  Idx: LongInt;
  Ok: Boolean;
begin
  lisa_LastError := lisa_RErrNone;
  OutVal := 0.0;
  if Buf.Count = 0 then
  begin
    lisa_LastError := lisa_RErrEmptyChoice;
    lisa_Choice := False;
    Exit;
  end;
  Ok := lisa_Randbelow(S, Buf.Count, Idx);
  if not Ok then
  begin
    lisa_Choice := False;
    Exit;
  end;
  OutVal := Buf.Data[Idx];
  lisa_Choice := True;
end;

procedure lisa_Shuffle(var S: lisa_RState; var Buf: lisa_RBuffer);
var
  I, J: LongInt;
  Tmp: Double;
  Ok: Boolean;
begin
  lisa_LastError := lisa_RErrNone;
  for I := Buf.Count - 1 downto 1 do
  begin
    Ok := lisa_Randbelow(S, I + 1, J);
    if not Ok then
      Exit;
    Tmp := Buf.Data[I];
    Buf.Data[I] := Buf.Data[J];
    Buf.Data[J] := Tmp;
  end;
end;

function lisa_Sample(var S: lisa_RState; var Buf: lisa_RBuffer;
  K: LongInt; var OutBuf: lisa_RBuffer): Boolean;
var
  Pool: lisa_RBuffer;
  Selected: array[0..255] of LongInt;
  N, I, J, SetSize, Pow4, TmpIdx: LongInt;
  Ok: Boolean;
  Found: Boolean;
  Tmp: Double;
begin
  lisa_LastError := lisa_RErrNone;
  OutBuf.Count := 0;
  lisa_Sample := False;
  if K < 0 then
  begin
    lisa_LastError := lisa_RErrEmptyRange;
    Exit;
  end;
  N := Buf.Count;
  if K > N then
  begin
    lisa_LastError := lisa_RErrSampleLarger;
    Exit;
  end;
  { CPython setsize: 21 + 4**ceil(log(K*3, 4)) for K > 5, else 21 }
  SetSize := 21;
  if K > 5 then
  begin
    Pow4 := 1;
    TmpIdx := K * 3;
    while Pow4 < TmpIdx do
      Pow4 := Pow4 * 4;
    { Pow4 is 4**ceil(log4(K*3)) or the first power >= K*3 }
    SetSize := 21 + Pow4;
  end;
  if N <= SetSize then
  begin
    Pool := Buf;
    for I := 0 to K - 1 do
    begin
      Ok := lisa_Randbelow(S, N - I, J);
      if not Ok then
        Exit;
      OutBuf.Data[OutBuf.Count] := Pool.Data[J];
      Inc(OutBuf.Count);
      Tmp := Pool.Data[J];
      Pool.Data[J] := Pool.Data[N - I - 1];
      Pool.Data[N - I - 1] := Tmp;
    end;
  end
  else
  begin
    for I := 0 to 255 do
      Selected[I] := -1;
    for I := 0 to K - 1 do
    begin
      repeat
        Ok := lisa_Randbelow(S, N, J);
        if not Ok then
          Exit;
        Found := False;
        TmpIdx := 0;
        while TmpIdx < I do
        begin
          if Selected[TmpIdx] = J then
            Found := True;
          Inc(TmpIdx);
        end;
      until not Found;
      Selected[I] := J;
      OutBuf.Data[OutBuf.Count] := Buf.Data[J];
      Inc(OutBuf.Count);
    end;
  end;
  lisa_Sample := True;
end;

function lisa_Gauss(var S: lisa_RState; Mu: Double;
  Sigma: Double): Double;
var
  X2Pi, G2Rad, Z: Double;
begin
  lisa_LastError := lisa_RErrNone;
  if S.HasGauss then
  begin
    Z := S.GaussNext;
    S.HasGauss := False;
  end
  else
  begin
    X2Pi := lisa_RandomDouble(S) * 6.283185307179586;
    G2Rad := Sqrt(-2.0 * Ln(1.0 - lisa_RandomDouble(S)));
    Z := Cos(X2Pi) * G2Rad;
    S.GaussNext := Sin(X2Pi) * G2Rad;
    S.HasGauss := True;
  end;
  lisa_Gauss := Mu + Z * Sigma;
end;

end.
