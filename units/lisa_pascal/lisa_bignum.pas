unit lisa_bignum;

{ lisa_bignum - Lisa Pascal (Clascal-era) dialect arbitrary-precision integer subset (M9).

  Down-port subset of units/fpc/BigNum/BigNum.pas (own infrastructure
  following Python int semantics): sign-magnitude integers with
  128 little-endian 32-bit limbs, decimal string conversion,
  add/sub/mul, comparison, and small (LongWord) multiply/divide.
  Shifts, pow, gcd and base conversion beyond decimal are
  documented gaps in this subset. Big divmod is truncating
  (remainder sign follows the dividend).

  Errors set lisa_LastError:
    0 = no error
    1 = overflow past 128 limbs
    2 = invalid decimal string
    3 = division by zero (small divisor)

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_bignum (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_MaxLimbs = 128;
  lisa_ErrNone = 0;
  lisa_ErrOverflow = 1;
  lisa_ErrParse = 2;
  lisa_ErrDivZero = 3;

type
  lisa_BigVal = record
    Sign: Integer;   { -1, 0, 1 }
    Len: Integer;    { limbs used; 0 iff zero }
    Limbs: array[0..lisa_MaxLimbs - 1] of LongWord;
  end;

var
  lisa_LastError: Integer;

procedure lisa_BigInit(var A: lisa_BigVal);
procedure lisa_BigFromLongInt(V: LongInt; var A: lisa_BigVal);
function lisa_BigFromString(S: string): lisa_BigVal;
function lisa_BigToString(var A: lisa_BigVal): string;
function lisa_BigIsZero(var A: lisa_BigVal): Boolean;
function lisa_BigCompare(var A: lisa_BigVal; var B: lisa_BigVal): Integer;
procedure lisa_BigNeg(var A: lisa_BigVal);
procedure lisa_BigAbs(var A: lisa_BigVal);
procedure lisa_BigAdd(var A: lisa_BigVal; var B: lisa_BigVal;
  var R: lisa_BigVal);
procedure lisa_BigSub(var A: lisa_BigVal; var B: lisa_BigVal;
  var R: lisa_BigVal);
procedure lisa_BigMul(var A: lisa_BigVal; var B: lisa_BigVal;
  var R: lisa_BigVal);
procedure lisa_BigMulSmall(var A: lisa_BigVal; M: LongWord);
function lisa_BigDivModSmall(var A: lisa_BigVal; D: LongWord;
  var Q: lisa_BigVal): LongWord;
function lisa_BigDivMod(var A: lisa_BigVal; var B: lisa_BigVal;
  var Q: lisa_BigVal; var R: lisa_BigVal): Boolean;

implementation

procedure Normalize(var A: lisa_BigVal);
begin
  while (A.Len > 0) and (A.Limbs[A.Len - 1] = 0) do
    A.Len := A.Len - 1;
  if A.Len = 0 then
    A.Sign := 0;
end;

procedure lisa_BigInit(var A: lisa_BigVal);
var
  I: Integer;
begin
  A.Sign := 0;
  A.Len := 0;
  for I := 0 to lisa_MaxLimbs - 1 do
    A.Limbs[I] := 0;
  lisa_LastError := lisa_ErrNone;
end;

procedure lisa_BigFromLongInt(V: LongInt; var A: lisa_BigVal);
var
  Mag: LongWord;
begin
  lisa_BigInit(A);
  if V = 0 then
    Exit;
  if V < 0 then
  begin
    A.Sign := -1;
    Mag := LongWord(-(V + 1)) + 1;
  end
  else
  begin
    A.Sign := 1;
    Mag := LongWord(V);
  end;
  A.Limbs[0] := Mag;
  A.Len := 1;
end;

function lisa_BigIsZero(var A: lisa_BigVal): Boolean;
begin
  lisa_BigIsZero := A.Sign = 0;
end;

procedure lisa_BigNeg(var A: lisa_BigVal);
begin
  A.Sign := -A.Sign;
end;

procedure lisa_BigAbs(var A: lisa_BigVal);
begin
  if A.Sign < 0 then
    A.Sign := 1;
end;

function CompareMag(var A: lisa_BigVal; var B: lisa_BigVal): Integer;
var
  I, Res: Integer;
begin
  if A.Len <> B.Len then
  begin
    if A.Len > B.Len then
      Res := 1
    else
      Res := -1;
  end
  else
  begin
    Res := 0;
    I := A.Len - 1;
    while I >= 0 do
    begin
      if Res = 0 then
      begin
        if A.Limbs[I] > B.Limbs[I] then
          Res := 1
        else if A.Limbs[I] < B.Limbs[I] then
          Res := -1;
      end;
      Dec(I);
    end;
  end;
  CompareMag := Res;
end;

function lisa_BigCompare(var A: lisa_BigVal; var B: lisa_BigVal): Integer;
var
  Mag: Integer;
begin
  if A.Sign <> B.Sign then
  begin
    if A.Sign > B.Sign then
      lisa_BigCompare := 1
    else
      lisa_BigCompare := -1;
  end
  else if A.Sign = 0 then
    lisa_BigCompare := 0
  else
  begin
    Mag := CompareMag(A, B);
    if A.Sign > 0 then
      lisa_BigCompare := Mag
    else
      lisa_BigCompare := -Mag;
  end;
end;

procedure AddMag(var A: lisa_BigVal; var B: lisa_BigVal;
  var R: lisa_BigVal);
var
  I, N: Integer;
  Carry: LongWord;
  Sum: UInt64;
begin
  R.Sign := 0;
  R.Len := 0;
  if A.Len >= B.Len then
    N := A.Len
  else
    N := B.Len;
  for I := 0 to lisa_MaxLimbs - 1 do
    R.Limbs[I] := 0;
  Carry := 0;
  for I := 0 to N - 1 do
  begin
    Sum := UInt64(A.Limbs[I]) + UInt64(B.Limbs[I]) + Carry;
    R.Limbs[I] := LongWord(Sum and $FFFFFFFF);
    Carry := LongWord(Sum shr 32);
  end;
  R.Len := N;
  if Carry <> 0 then
  begin
    if R.Len >= lisa_MaxLimbs then
    begin
      lisa_LastError := lisa_ErrOverflow;
      R.Len := lisa_MaxLimbs;
    end
    else
    begin
      R.Limbs[R.Len] := Carry;
      R.Len := R.Len + 1;
    end;
  end;
  Normalize(R);
end;

procedure SubMag(var A: lisa_BigVal; var B: lisa_BigVal;
  var R: lisa_BigVal);
{ requires |A| >= |B| }
var
  I: Integer;
  Borrow: LongWord;
  Diff: Int64;
begin
  R.Sign := 0;
  R.Len := 0;
  for I := 0 to lisa_MaxLimbs - 1 do
    R.Limbs[I] := 0;
  Borrow := 0;
  for I := 0 to A.Len - 1 do
  begin
    Diff := Int64(A.Limbs[I]) - Int64(B.Limbs[I]) - Int64(Borrow);
    if Diff < 0 then
    begin
      Diff := Diff + Int64(4294967296);
      Borrow := 1;
    end
    else
      Borrow := 0;
    R.Limbs[I] := LongWord(Diff);
  end;
  R.Len := A.Len;
  Normalize(R);
end;

procedure lisa_BigAdd(var A: lisa_BigVal; var B: lisa_BigVal;
  var R: lisa_BigVal);
var
  Cmp: Integer;
begin
  lisa_LastError := lisa_ErrNone;
  if A.Sign = 0 then
    R := B
  else if B.Sign = 0 then
    R := A
  else if A.Sign = B.Sign then
  begin
    AddMag(A, B, R);
    if R.Len > 0 then
      R.Sign := A.Sign;
  end
  else
  begin
    Cmp := CompareMag(A, B);
    if Cmp = 0 then
      lisa_BigInit(R)
    else if Cmp > 0 then
    begin
      SubMag(A, B, R);
      if R.Len > 0 then
        R.Sign := A.Sign;
    end
    else
    begin
      SubMag(B, A, R);
      if R.Len > 0 then
        R.Sign := B.Sign;
    end;
  end;
end;

procedure lisa_BigSub(var A: lisa_BigVal; var B: lisa_BigVal;
  var R: lisa_BigVal);
var
  NB: lisa_BigVal;
begin
  NB := B;
  lisa_BigNeg(NB);
  lisa_BigAdd(A, NB, R);
end;

procedure lisa_BigMul(var A: lisa_BigVal; var B: lisa_BigVal;
  var R: lisa_BigVal);
var
  I, J, N: Integer;
  Carry: LongWord;
  Cur: UInt64;
begin
  lisa_LastError := lisa_ErrNone;
  lisa_BigInit(R);
  if (A.Sign = 0) or (B.Sign = 0) then
    Exit;
  if A.Len + B.Len > lisa_MaxLimbs then
  begin
    lisa_LastError := lisa_ErrOverflow;
    N := lisa_MaxLimbs;
  end
  else
    N := A.Len + B.Len;
  for I := 0 to A.Len - 1 do
  begin
    Carry := 0;
    for J := 0 to B.Len - 1 do
    begin
      if I + J < lisa_MaxLimbs then
      begin
        Cur := UInt64(R.Limbs[I + J]) +
          UInt64(A.Limbs[I]) * UInt64(B.Limbs[J]) + Carry;
        R.Limbs[I + J] := LongWord(Cur and $FFFFFFFF);
        Carry := LongWord(Cur shr 32);
      end;
    end;
    J := I + B.Len;
    while Carry <> 0 do
    begin
      if J >= lisa_MaxLimbs then
      begin
        lisa_LastError := lisa_ErrOverflow;
        Carry := 0;
      end
      else
      begin
        Cur := UInt64(R.Limbs[J]) + Carry;
        R.Limbs[J] := LongWord(Cur and $FFFFFFFF);
        Carry := LongWord(Cur shr 32);
        Inc(J);
      end;
    end;
  end;
  R.Len := N;
  Normalize(R);
  if (A.Sign < 0) xor (B.Sign < 0) then
    R.Sign := -1
  else if R.Len > 0 then
    R.Sign := 1;
  Normalize(R);
end;

procedure lisa_BigMulSmall(var A: lisa_BigVal; M: LongWord);
var
  I: Integer;
  Carry: LongWord;
  Cur: UInt64;
begin
  lisa_LastError := lisa_ErrNone;
  if A.Sign = 0 then
    Exit;
  Carry := 0;
  for I := 0 to A.Len - 1 do
  begin
    Cur := UInt64(A.Limbs[I]) * UInt64(M) + Carry;
    A.Limbs[I] := LongWord(Cur and $FFFFFFFF);
    Carry := LongWord(Cur shr 32);
  end;
  while Carry <> 0 do
  begin
    if A.Len >= lisa_MaxLimbs then
    begin
      lisa_LastError := lisa_ErrOverflow;
      Carry := 0;
    end
    else
    begin
      A.Limbs[A.Len] := LongWord(Carry);
      A.Len := A.Len + 1;
      Carry := 0;
    end;
  end;
  Normalize(A);
end;

procedure AddSmall(var A: lisa_BigVal; D: LongWord);
var
  I: Integer;
  Carry: UInt64;
begin
  if D = 0 then
    Exit;
  if A.Sign = 0 then
  begin
    A.Sign := 1;
    A.Limbs[0] := D;
    A.Len := 1;
    Exit;
  end;
  Carry := D;
  I := 0;
  while Carry <> 0 do
  begin
    if I >= A.Len then
    begin
      if A.Len >= lisa_MaxLimbs then
      begin
        lisa_LastError := lisa_ErrOverflow;
        Carry := 0;
      end
      else
      begin
        A.Limbs[A.Len] := LongWord(Carry);
        A.Len := A.Len + 1;
        Carry := 0;
      end;
    end
    else
    begin
      Carry := Carry + UInt64(A.Limbs[I]);
      A.Limbs[I] := LongWord(Carry and $FFFFFFFF);
      Carry := Carry shr 32;
      Inc(I);
    end;
  end;
end;

function lisa_BigDivModSmall(var A: lisa_BigVal; D: LongWord;
  var Q: lisa_BigVal): LongWord;
var
  I: Integer;
  Rem: UInt64;
  Cur: UInt64;
begin
  lisa_BigInit(Q);
  lisa_LastError := lisa_ErrNone;
  if D = 0 then
  begin
    lisa_LastError := lisa_ErrDivZero;
    lisa_BigDivModSmall := 0;
    Exit;
  end;
  Q.Sign := A.Sign;
  Q.Len := A.Len;
  Rem := 0;
  for I := A.Len - 1 downto 0 do
  begin
    Cur := (Rem shl 32) or UInt64(A.Limbs[I]);
    Q.Limbs[I] := LongWord(Cur div D);
    Rem := Cur mod D;
  end;
  Normalize(Q);
  lisa_BigDivModSmall := LongWord(Rem);
end;

function GetBit(var A: lisa_BigVal; Bit: Integer): LongWord;
begin
  GetBit := (A.Limbs[Bit div 32] shr (Bit mod 32)) and 1;
end;

procedure SetBit(var A: lisa_BigVal; Bit: Integer);
begin
  A.Limbs[Bit div 32] := A.Limbs[Bit div 32] or
    (LongWord(1) shl (Bit mod 32));
  if A.Len < (Bit div 32) + 1 then
    A.Len := (Bit div 32) + 1;
end;

procedure ShiftLeft1(var X: lisa_BigVal);
var
  I: Integer;
  Carry, NewCarry: LongWord;
begin
  Carry := 0;
  for I := 0 to X.Len - 1 do
  begin
    NewCarry := X.Limbs[I] shr 31;
    X.Limbs[I] := (X.Limbs[I] shl 1) or Carry;
    Carry := NewCarry;
  end;
  if Carry <> 0 then
  begin
    if X.Len < lisa_MaxLimbs then
    begin
      X.Limbs[X.Len] := Carry;
      X.Len := X.Len + 1;
    end
    else
      lisa_LastError := lisa_ErrOverflow;
  end;
  if X.Len > 0 then
    X.Sign := 1;
end;

procedure DivModMag(var A: lisa_BigVal; var B: lisa_BigVal;
  var Q: lisa_BigVal; var R: lisa_BigVal);
var
  Rem, Tmp: lisa_BigVal;
  Bit, TopBit, TopLimb: Integer;
begin
  lisa_BigInit(Q);
  lisa_BigInit(Rem);
  lisa_BigInit(R);
  if CompareMag(A, B) < 0 then
  begin
    R := A;
    Exit;
  end;
  TopLimb := A.Len - 1;
  TopBit := 31;
  while (TopBit > 0) and (GetBit(A, TopLimb * 32 + TopBit) = 0) do
    Dec(TopBit);
  for Bit := TopLimb * 32 + TopBit downto 0 do
  begin
    ShiftLeft1(Rem);
    if GetBit(A, Bit) = 1 then
      AddSmall(Rem, 1);
    if CompareMag(Rem, B) >= 0 then
    begin
      SubMag(Rem, B, Tmp);
      Rem := Tmp;
      if Rem.Len > 0 then
        Rem.Sign := 1;
      SetBit(Q, Bit);
    end;
  end;
  R := Rem;
  if Q.Len > 0 then
    Normalize(Q);
end;

function lisa_BigDivMod(var A: lisa_BigVal; var B: lisa_BigVal;
  var Q: lisa_BigVal; var R: lisa_BigVal): Boolean;
var
  MA, MB: lisa_BigVal;
begin
  lisa_LastError := lisa_ErrNone;
  if B.Sign = 0 then
  begin
    lisa_LastError := lisa_ErrDivZero;
    lisa_BigDivMod := False;
    Exit;
  end;
  MA := A;
  if MA.Sign < 0 then
    MA.Sign := 1;
  MB := B;
  if MB.Sign < 0 then
    MB.Sign := 1;
  DivModMag(MA, MB, Q, R);
  if Q.Len > 0 then
  begin
    if (A.Sign < 0) xor (B.Sign < 0) then
      Q.Sign := -1
    else
      Q.Sign := 1;
  end;
  if R.Len > 0 then
    R.Sign := A.Sign;
  lisa_BigDivMod := True;
end;

function lisa_BigFromString(S: string): lisa_BigVal;
var
  Acc: lisa_BigVal;
  I, Len: Integer;
  Neg: Boolean;
  Digit: LongWord;
begin
  lisa_BigInit(Acc);
  lisa_LastError := lisa_ErrNone;
  Len := Length(S);
  I := 1;
  Neg := False;
  if (I <= Len) and (S[I] = '-') then
  begin
    Neg := True;
    Inc(I);
  end
  else if (I <= Len) and (S[I] = '+') then
    Inc(I);
  if I > Len then
  begin
    lisa_LastError := lisa_ErrParse;
    lisa_BigFromString := Acc;
    Exit;
  end;
  while I <= Len do
  begin
    if (S[I] < '0') or (S[I] > '9') then
    begin
      lisa_BigInit(Acc);
      lisa_LastError := lisa_ErrParse;
      lisa_BigFromString := Acc;
      Exit;
    end;
    lisa_BigMulSmall(Acc, 10);
    Digit := LongWord(Ord(S[I]) - Ord('0'));
    AddSmall(Acc, Digit);
    if lisa_LastError <> lisa_ErrNone then
    begin
      lisa_BigFromString := Acc;
      Exit;
    end;
    Inc(I);
  end;
  if Neg and (Acc.Sign <> 0) then
    Acc.Sign := -1;
  lisa_BigFromString := Acc;
end;

function Pad9(V: LongWord): string;
var
  S: string;
  D: LongWord;
begin
  S := '';
  D := V;
  if D = 0 then
    S := '0';
  while D > 0 do
  begin
    S := Chr(Ord('0') + Integer(D mod 10)) + S;
    D := D div 10;
  end;
  while Length(S) < 9 do
    S := '0' + S;
  Pad9 := S;
end;

function ChunkToText(V: LongWord): string;
var
  Rev, S: string;
begin
  Rev := '';
  if V = 0 then
    Rev := '0';
  while V > 0 do
  begin
    Rev := Rev + Chr(Ord('0') + Integer(V mod 10));
    V := V div 10;
  end;
  S := '';
  while Length(Rev) > 0 do
  begin
    S := S + Rev[Length(Rev)];
    Delete(Rev, Length(Rev), 1);
  end;
  ChunkToText := S;
end;

function lisa_BigToString(var A: lisa_BigVal): string;
var
  Work, Q: lisa_BigVal;
  Chunks: array[0..127] of LongWord;
  ChunkCount, I: Integer;
  S: string;
begin
  if A.Sign = 0 then
  begin
    lisa_BigToString := '0';
    Exit;
  end;
  Work := A;
  Work.Sign := 1;
  ChunkCount := 0;
  while Work.Sign <> 0 do
  begin
    Chunks[ChunkCount] := lisa_BigDivModSmall(Work, 1000000000, Q);
    Inc(ChunkCount);
    Work := Q;
    if ChunkCount >= 128 then
      Work.Sign := 0;
  end;
  S := '';
  if A.Sign < 0 then
    S := '-';
  S := S + ChunkToText(Chunks[ChunkCount - 1]);
  for I := ChunkCount - 2 downto 0 do
    S := S + Pad9(Chunks[I]);
  lisa_BigToString := S;
end;

end.
