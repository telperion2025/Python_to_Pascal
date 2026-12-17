program test_Heap;

{ Console test runner for the Heap unit.
  Known-answer golden values were generated from real CPython 3.12
  (Lib/heapq.py / Modules/_heapqmodule.c) on 2026-12-06. Since
  2026-12-17 heapq_goldens.inc (src/heapq_goldens.py, recorded from
  CPython 3.12.13) also drives heap scripts, nsmallest/nlargest and
  merge over floats (core API) and str (generic veneer), including the
  IndexError paths; TestGoldens checks them all. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, Heap, Json;

{$I heapq_goldens.inc}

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
  H: specialize THeapArray<string>;
  R: specialize THeapArray<TRec>;
  D: PyTypes.TDoubleArray;
  Rec: TRec;
begin
  H := nil;
  specialize HeappushG<string>(H, 'pear', @CmpStr);
  specialize HeappushG<string>(H, 'apple', @CmpStr);
  specialize HeappushG<string>(H, 'kiwi', @CmpStr);
  Check(specialize HeappopG<string>(H, @CmpStr) = 'apple', 'generic heappop strings 1');
  Check(specialize HeappopG<string>(H, @CmpStr) = 'kiwi', 'generic heappop strings 2');
  Check(specialize HeappopG<string>(H, @CmpStr) = 'pear', 'generic heappop strings 3');

  H := nil;
  specialize HeappushG<string>(H, 'b', @CmpStr);
  specialize HeappushG<string>(H, 'a', @CmpStr);
  Check(specialize HeapreplaceG<string>(H, 'c', @CmpStr) = 'a', 'generic heapreplace strings');
  Check(specialize HeappopG<string>(H, @CmpStr) = 'b', 'generic heapreplace then pop');
  Check(specialize HeappushpopG<string>(H, 'z', @CmpStr) = 'c', 'generic heappushpop strings');

  R := nil;
  Rec.Name := 'b'; Rec.Score := 20;
  specialize HeappushG<TRec>(R, Rec, @CmpRec);
  Rec.Name := 'a'; Rec.Score := 10;
  specialize HeappushG<TRec>(R, Rec, @CmpRec);
  Rec.Name := 'c'; Rec.Score := 30;
  specialize HeappushG<TRec>(R, Rec, @CmpRec);
  Check(specialize HeappopG<TRec>(R, @CmpRec).Name = 'a', 'generic heappop records 1');
  Check(specialize HeappopG<TRec>(R, @CmpRec).Name = 'b', 'generic heappop records 2');
  Check(specialize HeappopG<TRec>(R, @CmpRec).Name = 'c', 'generic heappop records 3');

  SetLength(R, 3);
  R[0].Name := 'x'; R[0].Score := 30;
  R[1].Name := 'y'; R[1].Score := 10;
  R[2].Name := 'z'; R[2].Score := 20;
  specialize HeapifyG<TRec>(R, @CmpRec);
  Check(specialize HeappopG<TRec>(R, @CmpRec).Score = 10, 'generic heapify records');

  { Interop: canonical PyTypes.TDoubleArray through the generic veneer }
  D := nil;
  specialize HeappushG<Double>(D, 3.0, @CmpDouble);
  specialize HeappushG<Double>(D, 1.0, @CmpDouble);
  specialize HeappushG<Double>(D, 2.0, @CmpDouble);
  Check(specialize HeappopG<Double>(D, @CmpDouble) = 1.0,
    'generic heap on TDoubleArray 1');
  Check(specialize HeappopG<Double>(D, @CmpDouble) = 2.0,
    'generic heap on TDoubleArray 2');
  Check(specialize HeappopG<Double>(D, @CmpDouble) = 3.0,
    'generic heap on TDoubleArray 3');
end;

function MakeArray(const Values: array of Double): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I];
end;

var
  A: TDoubleArray;
  R, Merged: TDoubleArray;
  Inputs: array of TDoubleArray;
  I: Integer;
  ExpectedPops: array[0..7] of Double = (1, 1, 2, 3, 4, 5, 6, 9);

{ --- CPython-recorded goldens (heapq_goldens.inc) --- }

type
  TStrHeap = specialize THeapArray<string>;
  TStrHeaps = specialize THeapArrays<string>;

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

function GStrs(const F: string): TStrHeap;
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

function OutFloats(const A: TDoubleArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + PythonFloatRepr(A[I]);
  end;
end;

function OutStrs(const A: TStrHeap; const Sep: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + GJStr(A[I]);
  end;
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

{ Python str comparison: UTF-8 byte order is code point order. }
function GCmpStr(constref A, B: string): Integer;
begin
  Result := CompareStr(A, B);
  if Result < 0 then
    Result := -1
  else if Result > 0 then
    Result := 1;
end;

function CodePoints(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

{ key=len: compare len(A) with len(B). }
function GCmpLen(constref A, B: string): Integer;
begin
  Result := CodePoints(A) - CodePoints(B);
end;

function StrCmp(const K: string): specialize THeapCompare<string>;
begin
  if K = 'len' then
    Result := @GCmpLen
  else
    Result := @GCmpStr;
end;

function RunFloatScript(const Init, Script: string): string;
var
  H: TDoubleArray;
  Ops: TStringArray;
  I: Integer;
  Op: Char;
  Tok: string;
begin
  H := GFloats(Init);
  Result := '';
  if Script <> '' then
    Ops := Script.Split([','])
  else
    Ops := nil;
  for I := 0 to High(Ops) do
  begin
    Op := Ops[I][1];
    try
      Tok := '_';
      case Op of
        'h': Heapify(H);
        'u': Heappush(H, GFloat(Copy(Ops[I], 2, MaxInt)));
        'o': Tok := PythonFloatRepr(Heappop(H));
        'p': Tok := PythonFloatRepr(Heappushpop(H, GFloat(Copy(Ops[I], 2, MaxInt))));
        'r': Tok := PythonFloatRepr(Heapreplace(H, GFloat(Copy(Ops[I], 2, MaxInt))));
        'H': HeapifyMax(H);
        'O': Tok := PythonFloatRepr(HeappopMax(H));
        'R': Tok := PythonFloatRepr(HeapreplaceMax(H, GFloat(Copy(Ops[I], 2, MaxInt))));
      else
        raise Exception.Create('unknown op ' + Op);
      end;
    except
      on E: EHeapError do
        Tok := 'E:IndexError:' + E.Message;
    end;
    Result := Result + Tok + ' ';
  end;
  Result := Result + 'heap=' + StringReplace(OutFloats(H), ' ', ',',
    [rfReplaceAll]);
end;

function RunStrScript(const Init, Script: string): string;
var
  H: TStrHeap;
  Ops: TStringArray;
  I: Integer;
  Op: Char;
  Tok: string;
begin
  H := GStrs(Init);
  Result := '';
  if Script <> '' then
    Ops := Script.Split([','])
  else
    Ops := nil;
  for I := 0 to High(Ops) do
  begin
    Op := Ops[I][1];
    try
      Tok := '_';
      case Op of
        'h': specialize HeapifyG<string>(H, @GCmpStr);
        'u': specialize HeappushG<string>(H, GStr(Copy(Ops[I], 2, MaxInt)), @GCmpStr);
        'o': Tok := GJStr(specialize HeappopG<string>(H, @GCmpStr));
        'p': Tok := GJStr(specialize HeappushpopG<string>(H,
               GStr(Copy(Ops[I], 2, MaxInt)), @GCmpStr));
        'r': Tok := GJStr(specialize HeapreplaceG<string>(H,
               GStr(Copy(Ops[I], 2, MaxInt)), @GCmpStr));
        'H': specialize HeapifyMaxG<string>(H, @GCmpStr);
        'O': Tok := GJStr(specialize HeappopMaxG<string>(H, @GCmpStr));
        'R': Tok := GJStr(specialize HeapreplaceMaxG<string>(H,
               GStr(Copy(Ops[I], 2, MaxInt)), @GCmpStr));
      else
        raise Exception.Create('unknown op ' + Op);
      end;
    except
      on E: EHeapError do
        Tok := 'E:IndexError:' + E.Message;
    end;
    Result := Result + Tok + ' ';
  end;
  Result := Result + 'heap=' + OutStrs(H, ',');
end;

function RunHeapqCase(const C: string): string;
var
  F, Parts: TStringArray;
  D, R: TDoubleArray;
  Ins: array of TDoubleArray = nil;
  SD, SR: TStrHeap;
  SIns: TStrHeaps = nil;
  I: Integer;
begin
  F := C.Split(['|']);
  Result := '';
  case F[0] of
    'H': Result := RunFloatScript(F[1], F[2]);
    'h': Result := RunStrScript(F[1], F[2]);
    'S', 'L':
      begin
        D := GFloats(F[3]);
        if F[0] = 'S' then
          NSmallest(StrToInt(F[1]), D, R, FloatKey(F[2]))
        else
          NLargest(StrToInt(F[1]), D, R, FloatKey(F[2]));
        Result := OutFloats(R);
      end;
    's', 'l':
      begin
        SD := GStrs(F[3]);
        if F[0] = 's' then
          specialize NSmallestG<string>(StrToInt(F[1]), SD, SR, StrCmp(F[2]))
        else
          specialize NLargestG<string>(StrToInt(F[1]), SD, SR, StrCmp(F[2]));
        Result := OutStrs(SR, ' ');
      end;
    'M':
      begin
        if F[3] <> '' then
        begin
          Parts := F[3].Split(['/']);
          SetLength(Ins, Length(Parts));
          for I := 0 to High(Parts) do
            Ins[I] := GFloats(Parts[I]);
        end;
        Merge(Ins, R, F[1] = '1', FloatKey(F[2]));
        Result := OutFloats(R);
      end;
    'm':
      begin
        if F[3] <> '' then
        begin
          Parts := F[3].Split(['/']);
          SetLength(SIns, Length(Parts));
          for I := 0 to High(Parts) do
            SIns[I] := GStrs(Parts[I]);
        end;
        specialize MergeG<string>(SIns, SR, F[1] = '1', StrCmp(F[2]));
        Result := OutStrs(SR, ' ');
      end;
  else
    raise Exception.Create('unknown case ' + F[0]);
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to HeapqCaseCount - 1 do
  begin
    Got := RunHeapqCase(HeapqCases[I]);
    if Got <> HeapqExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 10 then
        WriteLn('golden ', I, ': ', Copy(HeapqCases[I], 1, 120), LineEnding,
          '  got      ', Copy(Got, 1, 300), LineEnding,
          '  expected ', Copy(HeapqExpected[I], 1, 300));
    end;
    Check(Got = HeapqExpected[I], 'heapq golden ' + IntToStr(I));
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  // === heapify internal arrangement goldens ===

  A := MakeArray([3, 1, 4, 1, 5, 9, 2, 6]);
  Heapify(A);
  CheckArray([1, 1, 2, 3, 5, 9, 4, 6], A, 'heapify internal golden');
  for I := 0 to 7 do
    Check(Heappop(A) = ExpectedPops[I], 'heappop sequence golden');
  Check(Length(A) = 0, 'heappop drains heap');

  A := MakeArray([5, 4, 3, 2, 1]);
  Heapify(A);
  CheckArray([1, 2, 3, 5, 4], A, 'heapify reversed golden');

  A := nil;
  Heapify(A);
  Check(Length(A) = 0, 'heapify empty');
  A := MakeArray([42]);
  Heapify(A);
  CheckArray([42], A, 'heapify single element');

  // heappush-built heap has the same internal arrangement here
  A := nil;
  Heappush(A, 3); Heappush(A, 1); Heappush(A, 4); Heappush(A, 1);
  Heappush(A, 5); Heappush(A, 9); Heappush(A, 2); Heappush(A, 6);
  CheckArray([1, 1, 2, 3, 5, 9, 4, 6], A, 'heappush internal golden');

  // === heappushpop / heapreplace goldens ===

  A := MakeArray([5]);
  Check(Heappushpop(A, 3) = 3, 'heappushpop smaller returns item');
  CheckArray([5], A, 'heappushpop smaller heap unchanged');
  Check(Heappushpop(A, 7) = 5, 'heappushpop larger returns heap min');
  CheckArray([7], A, 'heappushpop larger heap golden');

  A := MakeArray([1, 3, 5]);
  Check(Heappushpop(A, 4) = 1, 'heappushpop mid returns min');
  CheckArray([3, 4, 5], A, 'heappushpop mid heap golden');

  A := nil;
  Check(Heappushpop(A, 9) = 9, 'heappushpop empty returns item');
  Check(Length(A) = 0, 'heappushpop empty heap stays empty');

  A := MakeArray([1, 3, 5]);
  Check(Heapreplace(A, 4) = 1, 'heapreplace returns min');
  CheckArray([3, 4, 5], A, 'heapreplace heap golden');

  A := MakeArray([1, 3, 5]);
  Check(Heapreplace(A, 9) = 1, 'heapreplace large returns min');
  CheckArray([3, 9, 5], A, 'heapreplace large heap golden');

  // === max-heap variants ===

  A := MakeArray([3, 1, 4, 1, 5, 9, 2, 6]);
  HeapifyMax(A);
  CheckArray([9, 6, 4, 1, 5, 3, 2, 1], A, 'heapify_max internal golden');
  Check(HeappopMax(A) = 9, 'heappop_max first golden');
  Check(HeappopMax(A) = 6, 'heappop_max second golden');

  A := MakeArray([3, 1, 4, 1, 5, 9, 2, 6]);
  HeapifyMax(A);
  Check(HeapreplaceMax(A, 5) = 9, 'heapreplace_max returns max');
  CheckArray([6, 5, 4, 1, 5, 3, 2, 1], A, 'heapreplace_max heap golden');

  // === nlargest / nsmallest goldens ===

  NSmallest(2, [5, 1, 9, 3, 7], R);
  CheckArray([1, 3], R, 'nsmallest golden');
  NLargest(2, [5, 1, 9, 3, 7], R);
  CheckArray([9, 7], R, 'nlargest golden');
  NSmallest(0, [1, 2], R);
  Check(Length(R) = 0, 'nsmallest n=0 empty');
  NSmallest(10, [3, 1, 2], R);
  CheckArray([1, 2, 3], R, 'nsmallest n>len golden');
  NLargest(10, [3, 1, 2], R);
  CheckArray([3, 2, 1], R, 'nlargest n>len golden');
  NSmallest(1, [5, 1, 9], R);
  CheckArray([1], R, 'nsmallest n=1 golden');
  NLargest(1, [5, 1, 9], R);
  CheckArray([9], R, 'nlargest n=1 golden');
  NSmallest(3, [], R);
  Check(Length(R) = 0, 'nsmallest empty input');
  NLargest(3, [], R);
  Check(Length(R) = 0, 'nlargest empty input');

  NSmallest(2, [-5, 1, -3, 2, 4], R, @AbsKey);
  CheckArray([1, 2], R, 'nsmallest key=abs golden');
  NLargest(2, [-5, 1, -3, 2, 4], R, @AbsKey);
  CheckArray([-5, 4], R, 'nlargest key=abs golden');
  NSmallest(2, [2, -2, 1], R, @AbsKey);
  CheckArray([1, 2], R, 'nsmallest key tie golden');
  NLargest(2, [2, -2, 1], R, @AbsKey);
  CheckArray([2, -2], R, 'nlargest key tie golden');

  // === merge goldens ===

  SetLength(Inputs, 5);
  Inputs[0] := MakeArray([1, 3, 5, 7]);
  Inputs[1] := MakeArray([0, 2, 4, 8]);
  Inputs[2] := MakeArray([5, 10, 15, 20]);
  Inputs[3] := nil;
  Inputs[4] := MakeArray([25]);
  Merge(Inputs, Merged);
  CheckArray([0, 1, 2, 3, 4, 5, 5, 7, 8, 10, 15, 20, 25], Merged,
    'merge docstring golden');

  SetLength(Inputs, 2);
  Inputs[0] := MakeArray([7, 5, 3, 1]);
  Inputs[1] := MakeArray([8, 4, 2, 0]);
  Merge(Inputs, Merged, True);
  CheckArray([8, 7, 5, 4, 3, 2, 1, 0], Merged, 'merge reverse golden');

  Inputs[0] := MakeArray([1, -2, 3]);
  Inputs[1] := MakeArray([-1, 2]);
  Merge(Inputs, Merged, False, @AbsKey);
  CheckArray([1, -1, -2, 2, 3], Merged, 'merge key=abs golden');

  Inputs[0] := MakeArray([3, -2, 1]);
  Inputs[1] := MakeArray([-3, 2, -1]);
  Merge(Inputs, Merged, True, @AbsKey);
  CheckArray([3, -3, -2, 2, 1, -1], Merged, 'merge key+reverse golden');

  SetLength(Inputs, 0);
  Merge(Inputs, Merged);
  Check(Length(Merged) = 0, 'merge no inputs empty');

  SetLength(Inputs, 2);
  Inputs[0] := nil;
  Inputs[1] := MakeArray([1]);
  Merge(Inputs, Merged);
  CheckArray([1], Merged, 'merge with empty input golden');

  SetLength(Inputs, 1);
  Inputs[0] := MakeArray([1, 2, 3]);
  Merge(Inputs, Merged);
  CheckArray([1, 2, 3], Merged, 'merge single input golden');

  // === Exceptions ===

  A := nil;
  try
    Heappop(A);
    Check(False, 'heappop empty raises (no exception)');
  except
    on E: EHeapError do
      Check(E.Message = 'index out of range', 'heappop empty raises');
  end;

  A := nil;
  try
    Heapreplace(A, 1);
    Check(False, 'heapreplace empty raises (no exception)');
  except
    on E: EHeapError do
      Check(E.Message = 'index out of range', 'heapreplace empty raises');
  end;

  A := nil;
  try
    HeappopMax(A);
    Check(False, 'heappop_max empty raises (no exception)');
  except
    on E: EHeapError do
      Check(E.Message = 'index out of range', 'heappop_max empty raises');
  end;

  TestGenerics;
  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
