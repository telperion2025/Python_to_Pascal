unit tp_bignum;

{ tp_bignum - Turbo Pascal dialect arbitrary-precision integer subset (M9).

  Down-port subset of units/fpc/BigNum/BigNum.pas (own infrastructure
  following Python int semantics): sign-magnitude integers with
  128 little-endian 32-bit limbs, decimal string conversion,
  add/sub/mul, comparison, and small (LongWord) multiply/divide.
  Shifts, pow, gcd and base conversion beyond decimal are
  documented gaps in this subset. Big divmod is truncating
  (remainder sign follows the dividend).

  Errors set tp_LastError:
    0 = no error
    1 = overflow past 128 limbs
    2 = invalid decimal string
    3 = division by zero (small divisor)

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

const
  tp_MaxLimbs = 128;
  tp_ErrNone = 0;
  tp_ErrOverflow = 1;
  tp_ErrParse = 2;
  tp_ErrDivZero = 3;

type
  tp_BigVal = record
    Sign: Integer;   { -1, 0, 1 }
    Len: Integer;    { limbs used; 0 iff zero }
    Limbs: array[0..tp_MaxLimbs - 1] of LongWord;
  end;

var
  tp_LastError: Integer;

procedure tp_BigInit(var A: tp_BigVal);
procedure tp_BigFromLongInt(V: LongInt; var A: tp_BigVal);
function tp_BigFromString(S: string): tp_BigVal;
function tp_BigToString(var A: tp_BigVal): string;
function tp_BigIsZero(var A: tp_BigVal): Boolean;
function tp_BigCompare(var A: tp_BigVal; var B: tp_BigVal): Integer;
procedure tp_BigNeg(var A: tp_BigVal);
procedure tp_BigAbs(var A: tp_BigVal);
procedure tp_BigAdd(var A: tp_BigVal; var B: tp_BigVal;
  var R: tp_BigVal);
procedure tp_BigSub(var A: tp_BigVal; var B: tp_BigVal;
  var R: tp_BigVal);
procedure tp_BigMul(var A: tp_BigVal; var B: tp_BigVal;
  var R: tp_BigVal);
procedure tp_BigMulSmall(var A: tp_BigVal; M: LongWord);
function tp_BigDivModSmall(var A: tp_BigVal; D: LongWord;
  var Q: tp_BigVal): LongWord;
function tp_BigDivMod(var A: tp_BigVal; var B: tp_BigVal;
  var Q: tp_BigVal; var R: tp_BigVal): Boolean;

implementation

procedure Normalize(var A: tp_BigVal);
begin
  while (A.Len > 0) and (A.Limbs[A.Len - 1] = 0) do
    A.Len := A.Len - 1;
  if A.Len = 0 then
    A.Sign := 0;
end;

procedure tp_BigInit(var A: tp_BigVal);
var
  I: Integer;
begin
  A.Sign := 0;
  A.Len := 0;
  for I := 0 to tp_MaxLimbs - 1 do
    A.Limbs[I] := 0;
  tp_LastError := tp_ErrNone;
end;

procedure tp_BigFromLongInt(V: LongInt; var A: tp_BigVal);
var
  Mag: LongWord;
begin
  tp_BigInit(A);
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

function tp_BigIsZero(var A: tp_BigVal): Boolean;
begin
  tp_BigIsZero := A.Sign = 0;
end;

procedure tp_BigNeg(var A: tp_BigVal);
begin
  A.Sign := -A.Sign;
end;

procedure tp_BigAbs(var A: tp_BigVal);
begin
  if A.Sign < 0 then
    A.Sign := 1;
end;

function CompareMag(var A: tp_BigVal; var B: tp_BigVal): Integer;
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

function tp_BigCompare(var A: tp_BigVal; var B: tp_BigVal): Integer;
var
  Mag: Integer;
begin
  if A.Sign <> B.Sign then
  begin
    if A.Sign > B.Sign then
      tp_BigCompare := 1
    else
      tp_BigCompare := -1;
  end
  else if A.Sign = 0 then
    tp_BigCompare := 0
  else
  begin
    Mag := CompareMag(A, B);
    if A.Sign > 0 then
      tp_BigCompare := Mag
    else
      tp_BigCompare := -Mag;
  end;
end;

procedure AddMag(var A: tp_BigVal; var B: tp_BigVal;
  var R: tp_BigVal);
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
  for I := 0 to tp_MaxLimbs - 1 do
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
    if R.Len >= tp_MaxLimbs then
    begin
      tp_LastError := tp_ErrOverflow;
      R.Len := tp_MaxLimbs;
    end
    else
    begin
      R.Limbs[R.Len] := Carry;
      R.Len := R.Len + 1;
    end;
  end;
  Normalize(R);
end;

procedure SubMag(var A: tp_BigVal; var B: tp_BigVal;
  var R: tp_BigVal);
{ requires |A| >= |B| }
var
  I: Integer;
  Borrow: LongWord;
  Diff: Int64;
begin
  R.Sign := 0;
  R.Len := 0;
  for I := 0 to tp_MaxLimbs - 1 do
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

procedure tp_BigAdd(var A: tp_BigVal; var B: tp_BigVal;
  var R: tp_BigVal);
var
  Cmp: Integer;
begin
  tp_LastError := tp_ErrNone;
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
      tp_BigInit(R)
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

procedure tp_BigSub(var A: tp_BigVal; var B: tp_BigVal;
  var R: tp_BigVal);
var
  NB: tp_BigVal;
begin
  NB := B;
  tp_BigNeg(NB);
  tp_BigAdd(A, NB, R);
end;

procedure tp_BigMul(var A: tp_BigVal; var B: tp_BigVal;
  var R: tp_BigVal);
var
  I, J, N: Integer;
  Carry: LongWord;
  Cur: UInt64;
begin
  tp_LastError := tp_ErrNone;
  tp_BigInit(R);
  if (A.Sign = 0) or (B.Sign = 0) then
    Exit;
  if A.Len + B.Len > tp_MaxLimbs then
  begin
    tp_LastError := tp_ErrOverflow;
    N := tp_MaxLimbs;
  end
  else
    N := A.Len + B.Len;
  for I := 0 to A.Len - 1 do
  begin
    Carry := 0;
    for J := 0 to B.Len - 1 do
    begin
      if I + J < tp_MaxLimbs then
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
      if J >= tp_MaxLimbs then
      begin
        tp_LastError := tp_ErrOverflow;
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

procedure tp_BigMulSmall(var A: tp_BigVal; M: LongWord);
var
  I: Integer;
  Carry: LongWord;
  Cur: UInt64;
begin
  tp_LastError := tp_ErrNone;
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
    if A.Len >= tp_MaxLimbs then
    begin
      tp_LastError := tp_ErrOverflow;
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

procedure AddSmall(var A: tp_BigVal; D: LongWord);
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
      if A.Len >= tp_MaxLimbs then
      begin
        tp_LastError := tp_ErrOverflow;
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

function tp_BigDivModSmall(var A: tp_BigVal; D: LongWord;
  var Q: tp_BigVal): LongWord;
var
  I: Integer;
  Rem: UInt64;
  Cur: UInt64;
begin
  tp_BigInit(Q);
  tp_LastError := tp_ErrNone;
  if D = 0 then
  begin
    tp_LastError := tp_ErrDivZero;
    tp_BigDivModSmall := 0;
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
  tp_BigDivModSmall := LongWord(Rem);
end;

function GetBit(var A: tp_BigVal; Bit: Integer): LongWord;
begin
  GetBit := (A.Limbs[Bit div 32] shr (Bit mod 32)) and 1;
end;

procedure SetBit(var A: tp_BigVal; Bit: Integer);
begin
  A.Limbs[Bit div 32] := A.Limbs[Bit div 32] or
    (LongWord(1) shl (Bit mod 32));
  if A.Len < (Bit div 32) + 1 then
    A.Len := (Bit div 32) + 1;
end;

procedure ShiftLeft1(var X: tp_BigVal);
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
    if X.Len < tp_MaxLimbs then
    begin
      X.Limbs[X.Len] := Carry;
      X.Len := X.Len + 1;
    end
    else
      tp_LastError := tp_ErrOverflow;
  end;
  if X.Len > 0 then
    X.Sign := 1;
end;

procedure DivModMag(var A: tp_BigVal; var B: tp_BigVal;
  var Q: tp_BigVal; var R: tp_BigVal);
var
  Rem, Tmp: tp_BigVal;
  Bit, TopBit, TopLimb: Integer;
begin
  tp_BigInit(Q);
  tp_BigInit(Rem);
  tp_BigInit(R);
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

function tp_BigDivMod(var A: tp_BigVal; var B: tp_BigVal;
  var Q: tp_BigVal; var R: tp_BigVal): Boolean;
var
  MA, MB: tp_BigVal;
begin
  tp_LastError := tp_ErrNone;
  if B.Sign = 0 then
  begin
    tp_LastError := tp_ErrDivZero;
    tp_BigDivMod := False;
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
  tp_BigDivMod := True;
end;

function tp_BigFromString(S: string): tp_BigVal;
var
  Acc: tp_BigVal;
  I, Len: Integer;
  Neg: Boolean;
  Digit: LongWord;
begin
  tp_BigInit(Acc);
  tp_LastError := tp_ErrNone;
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
    tp_LastError := tp_ErrParse;
    tp_BigFromString := Acc;
    Exit;
  end;
  while I <= Len do
  begin
    if (S[I] < '0') or (S[I] > '9') then
    begin
      tp_BigInit(Acc);
      tp_LastError := tp_ErrParse;
      tp_BigFromString := Acc;
      Exit;
    end;
    tp_BigMulSmall(Acc, 10);
    Digit := LongWord(Ord(S[I]) - Ord('0'));
    AddSmall(Acc, Digit);
    if tp_LastError <> tp_ErrNone then
    begin
      tp_BigFromString := Acc;
      Exit;
    end;
    Inc(I);
  end;
  if Neg and (Acc.Sign <> 0) then
    Acc.Sign := -1;
  tp_BigFromString := Acc;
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

function tp_BigToString(var A: tp_BigVal): string;
var
  Work, Q: tp_BigVal;
  Chunks: array[0..127] of LongWord;
  ChunkCount, I: Integer;
  S: string;
begin
  if A.Sign = 0 then
  begin
    tp_BigToString := '0';
    Exit;
  end;
  Work := A;
  Work.Sign := 1;
  ChunkCount := 0;
  while Work.Sign <> 0 do
  begin
    Chunks[ChunkCount] := tp_BigDivModSmall(Work, 1000000000, Q);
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
  tp_BigToString := S;
end;

end.
