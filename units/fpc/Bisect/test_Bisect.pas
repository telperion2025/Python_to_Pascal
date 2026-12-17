program test_Bisect;

{ Console test runner for the Bisect unit.
  Known-answer golden values were generated from real CPython 3.12
  (Modules/_bisectmodule.c semantics) on 2026-12-06. Since 2026-12-17
  bisect_goldens.inc (src/bisect_goldens.py, recorded from CPython
  3.12.13) also drives bisect_left/right and insort_left/right with
  lo/hi (incl. ValueError/IndexError paths) and keys, on floats (core
  API, incl. NaN/inf/-0.0) and str (generic veneer incl. *KeyG);
  TestGoldens checks them all. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, Bisect, Json;

{$I bisect_goldens.inc}

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckInt(Expected, Actual: Integer; const What: string);
begin
  Check(Expected = Actual, What +
    Format(' (expected %d, got %d)', [Expected, Actual]));
end;

procedure CheckArray(const Expected: array of Double;
  const Actual: TDoubleArray; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Actual) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if Actual[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What + Format(' (length %d, expected %d)',
    [Length(Actual), Length(Expected)]));
end;

function AbsKey(const Value: Double): Double;
begin
  Result := Abs(Value);
end;

{ --- Generic veneer tests (FPC addition; CPython semantics on strings/records) --- }

type
  TRec = record
    Name: string;
    Score: Integer;
  end;

function CmpStr(constref A, B: string): Integer;
begin
  if A < B then
    Result := -1
  else if A > B then
    Result := 1
  else
    Result := 0;
end;

function CmpRec(constref A, B: TRec): Integer;
begin
  if A.Score < B.Score then
    Result := -1
  else if A.Score > B.Score then
    Result := 1
  else
    Result := 0;
end;

function CmpDouble(constref A, B: Double): Integer;
begin
  if A < B then
    Result := -1
  else if A > B then
    Result := 1
  else
    Result := 0;
end;

procedure TestGenerics;
var
  Words: specialize TGenArray<string>;
  Recs: specialize TGenArray<TRec>;
  D: PyTypes.TDoubleArray;
  R: TRec;
begin
  Words := nil;
  specialize InsortRightG<string>(Words, 'cherry', @CmpStr);
  specialize InsortRightG<string>(Words, 'apple', @CmpStr);
  specialize InsortRightG<string>(Words, 'date', @CmpStr);
  Check(Length(Words) = 3, 'generic insort_right length');
  Check(Words[0] = 'apple', 'generic insort_right [0]');
  Check(Words[1] = 'cherry', 'generic insort_right [1]');
  Check(Words[2] = 'date', 'generic insort_right [2]');
  Check(specialize BisectLeftG<string>(Words, 'cherry', @CmpStr) = 1,
    'generic bisect_left strings');
  Check(specialize BisectRightG<string>(Words, 'cherry', @CmpStr) = 2,
    'generic bisect_right strings');

  SetLength(Recs, 3);
  Recs[0].Name := 'a'; Recs[0].Score := 10;
  Recs[1].Name := 'b'; Recs[1].Score := 20;
  Recs[2].Name := 'c'; Recs[2].Score := 30;
  R.Name := 'x'; R.Score := 20;
  Check(specialize BisectLeftG<TRec>(Recs, R, @CmpRec) = 1,
    'generic bisect_left records');
  Check(specialize BisectRightG<TRec>(Recs, R, @CmpRec) = 2,
    'generic bisect_right records');
  specialize InsortLeftG<TRec>(Recs, R, @CmpRec);
  Check(Length(Recs) = 4, 'generic insort_left records length');
  Check(Recs[1].Name = 'x', 'generic insort_left records position');

  { Interop: canonical PyTypes.TDoubleArray through the generic veneer }
  D := nil;
  specialize InsortRightG<Double>(D, 3.0, @CmpDouble);
  specialize InsortRightG<Double>(D, 1.0, @CmpDouble);
  specialize InsortRightG<Double>(D, 2.0, @CmpDouble);
  Check((Length(D) = 3) and (D[0] = 1.0) and (D[1] = 2.0) and (D[2] = 3.0),
    'generic insort on TDoubleArray');
  Check(specialize BisectLeftG<Double>(D, 2.0, @CmpDouble) = 1,
    'generic bisect on TDoubleArray');
end;


{ --- CPython-recorded goldens (bisect_goldens.inc) --- }

type
  TStrArr = specialize TGenArray<string>;

function GJStr(const S: string): string;
var
  I, N, K: Integer;
  CP: LongWord;
  B: Byte;
begin
  Result := '"';
  I := 1;
  while I <= Length(S) do
  begin
    B := Ord(S[I]);
    if B < $80 then
    begin
      case Chr(B) of
        '"': Result := Result + '\"';
        '\': Result := Result + '\\';
        #10: Result := Result + '\n';
        #13: Result := Result + '\r';
        #9: Result := Result + '\t';
        #8: Result := Result + '\b';
        #12: Result := Result + '\f';
      else
        if B < 32 then
          Result := Result + '\u' + LowerCase(IntToHex(B, 4))
        else
          Result := Result + Chr(B);
      end;
      Inc(I);
      Continue;
    end;
    if (B and $E0) = $C0 then begin N := 2; CP := B and $1F; end
    else if (B and $F0) = $E0 then begin N := 3; CP := B and $0F; end
    else begin N := 4; CP := B and $07; end;
    for K := I + 1 to I + N - 1 do
      CP := (CP shl 6) or (Ord(S[K]) and $3F);
    Inc(I, N);
    if CP >= $10000 then
    begin
      Dec(CP, $10000);
      Result := Result + '\u' + LowerCase(IntToHex($D800 + (CP shr 10), 4)) +
        '\u' + LowerCase(IntToHex($DC00 + (CP and $3FF), 4));
    end
    else
      Result := Result + '\u' + LowerCase(IntToHex(CP, 4));
  end;
  Result := Result + '"';
end;

function GFloat(const F: string): Double;
var
  Bits: QWord;
begin
  Bits := StrToQWord('$' + F);
  Move(Bits, Result, SizeOf(Result));
end;

function GStr(const F: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to (Length(F) - 1) div 2 do
    Result := Result + Chr(StrToInt('$' + Copy(F, 2 * I, 2)));
end;

function GFloats(const F: string): TDoubleArray;
var
  P: TStringArray;
  I: Integer;
begin
  Result := nil;
  if F = '-' then
    Exit;
  P := F.Split([',']);
  SetLength(Result, Length(P));
  for I := 0 to High(P) do
    Result[I] := GFloat(P[I]);
end;

function GStrs(const F: string): TStrArr;
var
  P: TStringArray;
  I: Integer;
begin
  Result := nil;
  if F = '-' then
    Exit;
  P := F.Split([',']);
  SetLength(Result, Length(P));
  for I := 0 to High(P) do
    Result[I] := GStr(P[I]);
end;

function KeyNeg(const Value: Double): Double;
begin
  Result := -Value;
end;

{ lambda x: x * x - Python float overflow gives inf, no error. }
function KeySq(const Value: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  SetExceptionMask(OldMask + [exOverflow, exUnderflow, exPrecision]);
  Result := Value * Value;
  SetExceptionMask(OldMask);
end;

function KeyZero(const Value: Double): Double;
begin
  Result := 0.0;
end;

function FloatKey(const K: string): TKeyFunction;
begin
  if K = 'N' then
    Result := nil
  else if K = 'abs' then
    Result := @AbsKey
  else if K = 'neg' then
    Result := @KeyNeg
  else if K = 'sq' then
    Result := @KeySq
  else if K = 'zero' then
    Result := @KeyZero
  else
    raise Exception.Create('unknown key ' + K);
end;

{ Python str order: UTF-8 byte order is code point order. }
function GCmpStr(constref A, B: string): Integer;
begin
  Result := CompareStr(A, B);
end;

function LenKey(constref S: string): Int64;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

function CmpI64(constref A, B: Int64): Integer;
begin
  if A < B then
    Result := -1
  else if A > B then
    Result := 1
  else
    Result := 0;
end;

function RunBisectCase(const C: string): string;
var
  F: TStringArray;
  Op, KeyName: string;
  Lo, Hi, I: Integer;
  D: TDoubleArray;
  SA: TStrArr;
  X: Double;
  SX: string;
begin
  F := C.Split(['|']);
  Op := F[1];
  Lo := StrToInt(F[2]);
  if F[3] = 'N' then
    Hi := -1
  else
    Hi := StrToInt(F[3]);
  KeyName := F[4];
  Result := '';
  try
    if F[0] = 'F' then
    begin
      D := GFloats(F[5]);
      X := GFloat(F[6]);
      if Op = 'bl' then
        Result := IntToStr(BisectLeft(D, X, Lo, Hi, FloatKey(KeyName)))
      else if Op = 'br' then
        Result := IntToStr(BisectRight(D, X, Lo, Hi, FloatKey(KeyName)))
      else
      begin
        if Op = 'il' then
          InsortLeft(D, X, Lo, Hi, FloatKey(KeyName))
        else
          InsortRight(D, X, Lo, Hi, FloatKey(KeyName));
        for I := 0 to High(D) do
        begin
          if I > 0 then
            Result := Result + ' ';
          Result := Result + PythonFloatRepr(D[I]);
        end;
      end;
    end
    else
    begin
      SA := GStrs(F[5]);
      if Op[1] = 'b' then
      begin
        if KeyName = 'len' then
        begin
          if Op = 'bl' then
            Result := IntToStr(specialize BisectLeftKeyG<string, Int64>(SA,
              StrToInt64(F[6]), @LenKey, @CmpI64, Lo, Hi))
          else
            Result := IntToStr(specialize BisectRightKeyG<string, Int64>(SA,
              StrToInt64(F[6]), @LenKey, @CmpI64, Lo, Hi));
        end
        else if Op = 'bl' then
          Result := IntToStr(specialize BisectLeftG<string>(SA, GStr(F[6]),
            @GCmpStr, Lo, Hi))
        else
          Result := IntToStr(specialize BisectRightG<string>(SA, GStr(F[6]),
            @GCmpStr, Lo, Hi));
      end
      else
      begin
        SX := GStr(F[6]);
        if KeyName = 'len' then
        begin
          if Op = 'il' then
            specialize InsortLeftKeyG<string, Int64>(SA, SX, @LenKey,
              @CmpI64, Lo, Hi)
          else
            specialize InsortRightKeyG<string, Int64>(SA, SX, @LenKey,
              @CmpI64, Lo, Hi);
        end
        else if Op = 'il' then
          specialize InsortLeftG<string>(SA, SX, @GCmpStr, Lo, Hi)
        else
          specialize InsortRightG<string>(SA, SX, @GCmpStr, Lo, Hi);
        for I := 0 to High(SA) do
        begin
          if I > 0 then
            Result := Result + ' ';
          Result := Result + GJStr(SA[I]);
        end;
      end;
    end;
  except
    on E: EBisectError do
      if E.Message = 'lo must be non-negative' then
        Result := 'E:ValueError:' + E.Message
      else
        Result := 'E:IndexError:' + E.Message;
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to BisectCaseCount - 1 do
  begin
    Got := RunBisectCase(BisectCases[I]);
    if Got <> BisectExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 10 then
        WriteLn('golden ', I, ': ', Copy(BisectCases[I], 1, 160), LineEnding,
          '  got      ', Copy(Got, 1, 300), LineEnding,
          '  expected ', Copy(BisectExpected[I], 1, 300));
    end;
    Check(Got = BisectExpected[I], 'bisect golden ' + IntToStr(I));
  end;
end;

var
  A: TDoubleArray;

begin
  PassCount := 0;
  FailCount := 0;

  // === bisect_left / bisect_right goldens ===

  CheckInt(0, BisectLeft([1, 2, 2, 3], 0.0), 'bisect_left below all');
  CheckInt(0, BisectRight([1, 2, 2, 3], 0.0), 'bisect_right below all');
  CheckInt(1, BisectLeft([1, 2, 2, 3], 2.0), 'bisect_left dup golden');
  CheckInt(3, BisectRight([1, 2, 2, 3], 2.0), 'bisect_right dup golden');
  CheckInt(3, BisectLeft([1, 2, 2, 3], 2.5), 'bisect_left between golden');
  CheckInt(3, BisectRight([1, 2, 2, 3], 2.5), 'bisect_right between golden');
  CheckInt(4, BisectLeft([1, 2, 2, 3], 4.0), 'bisect_left above all');
  CheckInt(4, BisectRight([1, 2, 2, 3], 4.0), 'bisect_right above all');
  CheckInt(3, Bisect.Bisect([1, 2, 2, 3], 2.0), 'bisect alias = bisect_right golden');

  // empty and one-element boundaries
  CheckInt(0, BisectLeft([], 1.0), 'bisect_left empty');
  CheckInt(0, BisectLeft([5], 5.0), 'bisect_left single equal');
  CheckInt(1, BisectRight([5], 5.0), 'bisect_right single equal');
  CheckInt(0, BisectLeft([5], 4.0), 'bisect_left single below');
  CheckInt(1, BisectLeft([5], 6.0), 'bisect_left single above');

  // lo/hi slicing
  CheckInt(2, BisectLeft([1, 2, 2, 3], 2.0, 2), 'bisect_left lo=2 golden');
  CheckInt(2, BisectRight([1, 2, 2, 3], 3.0, 0, 2), 'bisect_right hi=2 golden');
  CheckInt(3, BisectLeft([1, 2, 2, 3], 2.0, 3, 1), 'bisect_left lo>hi golden');
  CheckInt(5, BisectLeft([1, 2, 2, 3], 2.0, 5), 'bisect_left lo>len golden');
  CheckInt(1, BisectLeft([1, 2, 2, 3], 2.0, 0, -1), 'bisect_left explicit hi=-1');

  // hi past the end: CPython only raises if a probe actually lands
  // out of range; searching below all values probes in-range mids only.
  CheckInt(0, BisectLeft([1, 2, 3], 0.0, 0, 4), 'bisect_left hi>len no-probe golden');

  // === key= goldens (key applies to elements, not to x, in bisect_*) ===

  CheckInt(2, BisectLeft([1, -1, 2, -2, 3], 2.0, 0, -1, @AbsKey),
    'bisect_left key=abs golden');
  CheckInt(4, BisectRight([1, -1, 2, -2, 3], 2.0, 0, -1, @AbsKey),
    'bisect_right key=abs golden');
  CheckInt(2, BisectLeft([1, -1, 2, -2, 3], 1.5, 0, -1, @AbsKey),
    'bisect_left key=abs 1.5 golden');

  // === insort goldens ===

  SetLength(A, 0);
  Insort(A, 3.0);
  Insort(A, 1.0);
  Insort(A, 2.0);
  CheckArray([1, 2, 3], A, 'insort sequence into empty');

  A := nil;
  InsortRight(A, 2.0);
  InsortRight(A, 1.0);
  InsortLeft(A, 2.0);
  CheckArray([1, 2, 2], A, 'insort left/right mix');

  SetLength(A, 4);
  A[0] := 1; A[1] := 2; A[2] := 2; A[3] := 3;
  InsortRight(A, 2.0);
  CheckArray([1, 2, 2, 2, 3], A, 'insort_right duplicate golden');

  SetLength(A, 3);
  A[0] := 1; A[1] := -2; A[2] := 3;
  InsortLeft(A, 2.0, 0, -1, @AbsKey);
  CheckArray([1, 2, -2, 3], A, 'insort_left key=abs golden');

  SetLength(A, 3);
  A[0] := 1; A[1] := -2; A[2] := 3;
  InsortRight(A, 2.0, 0, -1, @AbsKey);
  CheckArray([1, -2, 2, 3], A, 'insort_right key=abs golden');

  SetLength(A, 3);
  A[0] := 1; A[1] := 2; A[2] := 3;
  Insort(A, 2.5, 0, 2);
  CheckArray([1, 2, 2.5, 3], A, 'insort lo/hi golden');

  SetLength(A, 2);
  A[0] := 1; A[1] := 2;
  Insort(A, 9.0, 5);
  CheckArray([1, 2, 9], A, 'insort lo>len clamps to append golden');

  // === Exceptions ===

  try
    BisectLeft([1, 2, 3], 2.0, -1);
    Check(False, 'bisect_left lo<0 raises (no exception)');
  except
    on E: EBisectError do
      Check(E.Message = 'lo must be non-negative', 'bisect_left lo<0 raises');
  end;

  try
    BisectRight([1, 2, 3], 99.0, 0, 4);
    Check(False, 'bisect_right hi probe out of range raises (no exception)');
  except
    on E: EBisectError do
      Check(E.Message = 'list index out of range',
        'bisect_right hi probe out of range raises');
  end;

  TestGenerics;
  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
