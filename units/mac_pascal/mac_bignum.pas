unit mac_bignum;

{ mac_bignum - Macintosh Pascal dialect arbitrary-precision integer subset (M9).

  Down-port subset of units/fpc/BigNum/BigNum.pas (own infrastructure
  following Python int semantics): sign-magnitude integers with
  128 little-endian 32-bit limbs, decimal string conversion,
  add/sub/mul, comparison, and small (LongWord) multiply/divide.
  Shifts, pow, gcd and base conversion beyond decimal are
  documented gaps in this subset. Big divmod is truncating
  (remainder sign follows the dividend).

  Errors set mac_LastError:
    0 = no error
    1 = overflow past 128 limbs
    2 = invalid decimal string
    3 = division by zero (small divisor)

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

const
  mac_MaxLimbs = 128;
  mac_ErrNone = 0;
  mac_ErrOverflow = 1;
  mac_ErrParse = 2;
  mac_ErrDivZero = 3;

type
  mac_BigVal = record
    Sign: Integer;   { -1, 0, 1 }
    Len: Integer;    { limbs used; 0 iff zero }
    Limbs: array[0..mac_MaxLimbs - 1] of LongWord;
  end;

var
  mac_LastError: Integer;

procedure mac_BigInit(var A: mac_BigVal);
procedure mac_BigFromLongInt(V: LongInt; var A: mac_BigVal);
function mac_BigFromString(S: string): mac_BigVal;
function mac_BigToString(var A: mac_BigVal): string;
function mac_BigIsZero(var A: mac_BigVal): Boolean;
function mac_BigCompare(var A: mac_BigVal; var B: mac_BigVal): Integer;
procedure mac_BigNeg(var A: mac_BigVal);
procedure mac_BigAbs(var A: mac_BigVal);
procedure mac_BigAdd(var A: mac_BigVal; var B: mac_BigVal;
  var R: mac_BigVal);
procedure mac_BigSub(var A: mac_BigVal; var B: mac_BigVal;
  var R: mac_BigVal);
procedure mac_BigMul(var A: mac_BigVal; var B: mac_BigVal;
  var R: mac_BigVal);
procedure mac_BigMulSmall(var A: mac_BigVal; M: LongWord);
function mac_BigDivModSmall(var A: mac_BigVal; D: LongWord;
  var Q: mac_BigVal): LongWord;
function mac_BigDivMod(var A: mac_BigVal; var B: mac_BigVal;
  var Q: mac_BigVal; var R: mac_BigVal): Boolean;

implementation

procedure Normalize(var A: mac_BigVal);
begin
  while (A.Len > 0) and (A.Limbs[A.Len - 1] = 0) do
    A.Len := A.Len - 1;
  if A.Len = 0 then
    A.Sign := 0;
end;

procedure mac_BigInit(var A: mac_BigVal);
var
  I: Integer;
begin
  A.Sign := 0;
  A.Len := 0;
  for I := 0 to mac_MaxLimbs - 1 do
    A.Limbs[I] := 0;
  mac_LastError := mac_ErrNone;
end;

procedure mac_BigFromLongInt(V: LongInt; var A: mac_BigVal);
var
  Mag: LongWord;
begin
  mac_BigInit(A);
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

function mac_BigIsZero(var A: mac_BigVal): Boolean;
begin
  mac_BigIsZero := A.Sign = 0;
end;

procedure mac_BigNeg(var A: mac_BigVal);
begin
  A.Sign := -A.Sign;
end;

procedure mac_BigAbs(var A: mac_BigVal);
begin
  if A.Sign < 0 then
    A.Sign := 1;
end;

function CompareMag(var A: mac_BigVal; var B: mac_BigVal): Integer;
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

function mac_BigCompare(var A: mac_BigVal; var B: mac_BigVal): Integer;
var
  Mag: Integer;
begin
  if A.Sign <> B.Sign then
  begin
    if A.Sign > B.Sign then
      mac_BigCompare := 1
    else
      mac_BigCompare := -1;
  end
  else if A.Sign = 0 then
    mac_BigCompare := 0
  else
  begin
    Mag := CompareMag(A, B);
    if A.Sign > 0 then
      mac_BigCompare := Mag
    else
      mac_BigCompare := -Mag;
  end;
end;

procedure AddMag(var A: mac_BigVal; var B: mac_BigVal;
  var R: mac_BigVal);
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
  for I := 0 to mac_MaxLimbs - 1 do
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
    if R.Len >= mac_MaxLimbs then
    begin
      mac_LastError := mac_ErrOverflow;
      R.Len := mac_MaxLimbs;
    end
    else
    begin
      R.Limbs[R.Len] := Carry;
      R.Len := R.Len + 1;
    end;
  end;
  Normalize(R);
end;

procedure SubMag(var A: mac_BigVal; var B: mac_BigVal;
  var R: mac_BigVal);
{ requires |A| >= |B| }
var
  I: Integer;
  Borrow: LongWord;
  Diff: Int64;
begin
  R.Sign := 0;
  R.Len := 0;
  for I := 0 to mac_MaxLimbs - 1 do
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

procedure mac_BigAdd(var A: mac_BigVal; var B: mac_BigVal;
  var R: mac_BigVal);
var
  Cmp: Integer;
begin
  mac_LastError := mac_ErrNone;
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
      mac_BigInit(R)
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

procedure mac_BigSub(var A: mac_BigVal; var B: mac_BigVal;
  var R: mac_BigVal);
var
  NB: mac_BigVal;
begin
  NB := B;
  mac_BigNeg(NB);
  mac_BigAdd(A, NB, R);
end;

procedure mac_BigMul(var A: mac_BigVal; var B: mac_BigVal;
  var R: mac_BigVal);
var
  I, J, N: Integer;
  Carry: LongWord;
  Cur: UInt64;
begin
  mac_LastError := mac_ErrNone;
  mac_BigInit(R);
  if (A.Sign = 0) or (B.Sign = 0) then
    Exit;
  if A.Len + B.Len > mac_MaxLimbs then
  begin
    mac_LastError := mac_ErrOverflow;
    N := mac_MaxLimbs;
  end
  else
    N := A.Len + B.Len;
  for I := 0 to A.Len - 1 do
  begin
    Carry := 0;
    for J := 0 to B.Len - 1 do
    begin
      if I + J < mac_MaxLimbs then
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
      if J >= mac_MaxLimbs then
      begin
        mac_LastError := mac_ErrOverflow;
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

procedure mac_BigMulSmall(var A: mac_BigVal; M: LongWord);
var
  I: Integer;
  Carry: LongWord;
  Cur: UInt64;
begin
  mac_LastError := mac_ErrNone;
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
    if A.Len >= mac_MaxLimbs then
    begin
      mac_LastError := mac_ErrOverflow;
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

procedure AddSmall(var A: mac_BigVal; D: LongWord);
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
      if A.Len >= mac_MaxLimbs then
      begin
        mac_LastError := mac_ErrOverflow;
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

function mac_BigDivModSmall(var A: mac_BigVal; D: LongWord;
  var Q: mac_BigVal): LongWord;
var
  I: Integer;
  Rem: UInt64;
  Cur: UInt64;
begin
  mac_BigInit(Q);
  mac_LastError := mac_ErrNone;
  if D = 0 then
  begin
    mac_LastError := mac_ErrDivZero;
    mac_BigDivModSmall := 0;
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
  mac_BigDivModSmall := LongWord(Rem);
end;

function GetBit(var A: mac_BigVal; Bit: Integer): LongWord;
begin
  GetBit := (A.Limbs[Bit div 32] shr (Bit mod 32)) and 1;
end;

procedure SetBit(var A: mac_BigVal; Bit: Integer);
begin
  A.Limbs[Bit div 32] := A.Limbs[Bit div 32] or
    (LongWord(1) shl (Bit mod 32));
  if A.Len < (Bit div 32) + 1 then
    A.Len := (Bit div 32) + 1;
end;

procedure ShiftLeft1(var X: mac_BigVal);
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
    if X.Len < mac_MaxLimbs then
    begin
      X.Limbs[X.Len] := Carry;
      X.Len := X.Len + 1;
    end
    else
      mac_LastError := mac_ErrOverflow;
  end;
  if X.Len > 0 then
    X.Sign := 1;
end;

procedure DivModMag(var A: mac_BigVal; var B: mac_BigVal;
  var Q: mac_BigVal; var R: mac_BigVal);
var
  Rem, Tmp: mac_BigVal;
  Bit, TopBit, TopLimb: Integer;
begin
  mac_BigInit(Q);
  mac_BigInit(Rem);
  mac_BigInit(R);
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

function mac_BigDivMod(var A: mac_BigVal; var B: mac_BigVal;
  var Q: mac_BigVal; var R: mac_BigVal): Boolean;
var
  MA, MB: mac_BigVal;
begin
  mac_LastError := mac_ErrNone;
  if B.Sign = 0 then
  begin
    mac_LastError := mac_ErrDivZero;
    mac_BigDivMod := False;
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
  mac_BigDivMod := True;
end;

function mac_BigFromString(S: string): mac_BigVal;
var
  Acc: mac_BigVal;
  I, Len: Integer;
  Neg: Boolean;
  Digit: LongWord;
begin
  mac_BigInit(Acc);
  mac_LastError := mac_ErrNone;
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
    mac_LastError := mac_ErrParse;
    mac_BigFromString := Acc;
    Exit;
  end;
  while I <= Len do
  begin
    if (S[I] < '0') or (S[I] > '9') then
    begin
      mac_BigInit(Acc);
      mac_LastError := mac_ErrParse;
      mac_BigFromString := Acc;
      Exit;
    end;
    mac_BigMulSmall(Acc, 10);
    Digit := LongWord(Ord(S[I]) - Ord('0'));
    AddSmall(Acc, Digit);
    if mac_LastError <> mac_ErrNone then
    begin
      mac_BigFromString := Acc;
      Exit;
    end;
    Inc(I);
  end;
  if Neg and (Acc.Sign <> 0) then
    Acc.Sign := -1;
  mac_BigFromString := Acc;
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

function mac_BigToString(var A: mac_BigVal): string;
var
  Work, Q: mac_BigVal;
  Chunks: array[0..127] of LongWord;
  ChunkCount, I: Integer;
  S: string;
begin
  if A.Sign = 0 then
  begin
    mac_BigToString := '0';
    Exit;
  end;
  Work := A;
  Work.Sign := 1;
  ChunkCount := 0;
  while Work.Sign <> 0 do
  begin
    Chunks[ChunkCount] := mac_BigDivModSmall(Work, 1000000000, Q);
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
  mac_BigToString := S;
end;

end.
