program test_ArrayX;

{ Console test runner for the ArrayX unit.
  Golden values were generated from real CPython 3.12 (Modules/
  arraymodule.c) on 2026-12-06, on this LP64 platform. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MathX, ArrayX;

var
  PassCount, FailCount: Integer;

var
  StepN: Integer = 0;

procedure Check(Cond: Boolean; const What: string);
begin
  Inc(StepN);
  WriteLn('STEP ', StepN, ' ', What);
  Flush(Output);
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
    Flush(Output);
  end;
end;

procedure CheckInts(const Expected: array of Int64; const A: TArrayX;
  const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := ArrayLength(A) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if ArrayGetInt64(A, I) <> Expected[I] then
        Ok := False;
  Check(Ok, What);
end;

procedure CheckDoubles(const Expected: array of Double; const A: TArrayX;
  const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := ArrayLength(A) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if ArrayGetDouble(A, I) <> Expected[I] then
        Ok := False;
  Check(Ok, What);
end;

procedure CheckBytes(const Expected: array of Byte; const A: TArrayX;
  const What: string);
var
  B: TByteArray;
  I: Integer;
  Ok: Boolean;
begin
  B := ArrayToBytes(A);
  Ok := Length(B) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if B[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What);
end;

var
  A, B: TArrayX;
  D: TDoubleArray;
  Bad: TByteArray;

begin
  PassCount := 0;
  FailCount := 0;

  // Item sizes / typecode chars (LP64 platform, as in CPython here)
  Check(ItemSizeOf(acSignedByte) = 1, 'itemsize b');
  Check(ItemSizeOf(acUnsignedByte) = 1, 'itemsize B');
  Check(ItemSizeOf(acShort) = 2, 'itemsize h');
  Check(ItemSizeOf(acInt) = 4, 'itemsize i');
  Check(ItemSizeOf(acLong) = 8, 'itemsize l LP64');
  Check(ItemSizeOf(acLongLong) = 8, 'itemsize q');
  Check(ItemSizeOf(acFloat) = 4, 'itemsize f');
  Check(ItemSizeOf(acDouble) = 8, 'itemsize d');
  Check(TypeCodeChar(acSignedByte) = 'b', 'typecode b');
  Check(TypeCodeChar(acUnsignedByte) = 'B', 'typecode B');
  Check(TypeCodeChar(acDouble) = 'd', 'typecode d');

  // Constructors, accessors, byte layout (little-endian)
  A := ArrayFromInts(acInt, [258]);
  CheckBytes([$02, $01, $00, $00], A, 'int 258 little-endian bytes golden');
  Check(ArrayGetInt64(A, 0) = 258, 'get int golden');
  A := ArrayFromDoubles(acDouble, [1.0, 2.0]);
  CheckBytes([$00, $00, $00, $00, $00, $00, $F0, $3F,
    $00, $00, $00, $00, $00, $00, $00, $40], A, 'double bytes golden');
  CheckDoubles([1.0, 2.0], A, 'get double golden');
  A := ArrayFromInts(acSignedByte, [-5, 127, -128]);
  CheckInts([-5, 127, -128], A, 'signed byte sign-extension golden');
  A := ArrayFromInts(acShort, [-2, 30000]);
  CheckInts([-2, 30000], A, 'short sign-extension golden');
  A := ArrayFromUInts(acUnsignedLongLong, [18446744073709551615]);
  Check(ArrayGetUInt64(A, 0) = 18446744073709551615, 'uint64 max golden');
  A := ArrayFromDoubles(acFloat, [1.5]);
  Check(ArrayGetDouble(A, 0) = 1.5, 'float get golden');

  // Append / extend / setters
  A := NewArray(acInt);
  ArrayAppendInt64(A, 10);
  ArrayExtendInts(A, [20, 30]);
  CheckInts([10, 20, 30], A, 'append+extend golden');
  ArraySetInt64(A, 1, 99);
  CheckInts([10, 99, 30], A, 'set golden');
  A := ArrayFromDoubles(acFloat, [0.0]);
  ArraySetDouble(A, 0, 1e300);
  Check(MathX.IsInf(ArrayGetDouble(A, 0)), 'float overflow to inf golden');

  // Insert with clamping (list.insert semantics)
  A := ArrayFromInts(acInt, [1, 2, 3]);
  ArrayInsertInt64(A, 100, 9);
  CheckInts([1, 2, 3, 9], A, 'insert clamp high golden');
  A := ArrayFromInts(acInt, [1, 2, 3]);
  ArrayInsertInt64(A, -100, 9);
  CheckInts([9, 1, 2, 3], A, 'insert clamp low golden');
  A := ArrayFromInts(acInt, [1, 2, 3]);
  ArrayInsertInt64(A, -1, 9);
  CheckInts([1, 2, 9, 3], A, 'insert -1 golden');

  // Pop / remove / reverse
  A := ArrayFromInts(acInt, [1, 2, 3]);
  Check(ArrayPopInt64(A) = 3, 'pop default last golden');
  Check(ArrayPopInt64(A, 0) = 1, 'pop first golden');
  CheckInts([2], A, 'pop remainder golden');
  A := ArrayFromInts(acInt, [1, 2, 3]);
  ArrayRemoveInt64(A, 2);
  CheckInts([1, 3], A, 'remove golden');
  ArrayReverse(A);
  CheckInts([3, 1], A, 'reverse golden');

  // Index / count
  A := ArrayFromInts(acInt, [5, 5, 5]);
  Check(ArrayIndexInt64(A, 5) = 0, 'index first golden');
  Check(ArrayIndexInt64Range(A, 5, 1, 3) = 1, 'index start golden');
  Check(ArrayCountInt64(A, 5) = 3, 'count golden');
  A := ArrayFromDoubles(acDouble, [1.5, 2.5, 1.5]);
  Check(ArrayIndexDouble(A, 2.5) = 1, 'index double golden');
  Check(ArrayCountDouble(A, 1.5) = 2, 'count double golden');

  // Bytes: frombytes appends, byteswap
  A := ArrayFromInts(acLongLong, [1]);
  B := ArrayFromInts(acLongLong, [2]);
  ArrayFromBytes(A, ArrayToBytes(B));
  CheckInts([1, 2], A, 'frombytes appends golden');
  A := ArrayFromInts(acInt, [258]);
  ArrayByteswap(A);
  CheckBytes([$00, $00, $01, $02], A, 'byteswap golden');

  // Conversions
  A := ArrayFromInts(acInt, [1, 2]);
  D := ArrayToDoubles(A);
  Check((Length(D) = 2) and (D[0] = 1.0) and (D[1] = 2.0),
    'to doubles golden');
  A := ArrayFromDoubles(acDouble, [1.0, 2.0]);
  B := ArrayFromInts(acInt, []);
  Check(ArrayLength(B) = 0, 'empty array length golden');

  // === Errors ===

  try
    ArrayFromInts(acSignedByte, [128]);
    Check(False, 'signed byte overflow raises (no exception)');
  except
    on E: EArrayError do
      Check(E.Message = 'signed char is greater than maximum',
        'signed byte overflow raises');
  end;
  try
    ArrayFromInts(acUnsignedByte, [-1]);
    Check(False, 'unsigned byte negative raises (no exception)');
  except
    on E: EArrayError do
      Check(E.Message = 'unsigned byte integer is less than minimum',
        'unsigned byte negative raises');
  end;
  try
    A := ArrayFromInts(acInt, [1]);
    ArrayAppendInt64(A, 1000);
    Check(ArrayLength(A) = 2, 'append in-range int ok');
    A := ArrayFromInts(acSignedByte, [1]);
    ArrayAppendInt64(A, 1000);
    Check(False, 'append overflow raises (no exception)');
  except
    on E: EArrayError do
      Check(E.Message = 'signed char is greater than maximum',
        'append overflow raises');
  end;
  try
    A := NewArray(acDouble);
    SetLength(Bad, 3);
    Bad[0] := 1; Bad[1] := 2; Bad[2] := 3;
    ArrayFromBytes(A, Bad);
    Check(False, 'frombytes bad length raises (no exception)');
  except
    on E: EArrayError do
      Check(E.Message = 'bytes length not a multiple of item size',
        'frombytes bad length raises');
  end;
  try
    A := ArrayFromInts(acInt, [1, 2]);
    ArrayIndexInt64(A, 5);
    Check(False, 'index missing raises (no exception)');
  except
    on E: EArrayError do
      Check(E.Message = 'array.index(x): x not in array',
        'index missing raises');
  end;
  try
    A := ArrayFromInts(acInt, [1, 2]);
    ArrayRemoveInt64(A, 5);
    Check(False, 'remove missing raises (no exception)');
  except
    on E: EArrayError do
      Check(E.Message = 'array.remove(x): x not in array',
        'remove missing raises');
  end;
  try
    A := NewArray(acInt);
    ArrayPopInt64(A);
    Check(False, 'pop empty raises (no exception)');
  except
    on E: EArrayError do
      Check(E.Message = 'pop from empty array', 'pop empty raises');
  end;
  try
    A := ArrayFromInts(acInt, [1]);
    ArrayPopInt64(A, 5);
    Check(False, 'pop oob raises (no exception)');
  except
    on E: EArrayError do
      Check(E.Message = 'pop index out of range', 'pop oob raises');
  end;
  try
    A := ArrayFromInts(acInt, [1]);
    ArrayGetInt64(A, 5);
    Check(False, 'get oob raises (no exception)');
  except
    on E: EArrayError do
      Check(E.Message = 'array index out of range', 'get oob raises');
  end;
  try
    A := ArrayFromInts(acInt, [1]);
    ArraySetDouble(A, 0, 1.5);
    Check(False, 'setdouble on int array raises (no exception)');
  except
    on E: EArrayError do
      Check(True, 'setdouble on int array raises');
  end;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
