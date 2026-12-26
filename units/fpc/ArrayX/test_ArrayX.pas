program test_ArrayX;

{ Console test runner for the ArrayX unit.
  Golden values were generated from real CPython 3.12 (Modules/
  arraymodule.c) on 2026-12-06, on this LP64 platform, plus 2000
  recorded cases in array_goldens.inc (src/array_goldens.py). Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, MathX, Json, PyTypes, ArrayX;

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

{$I array_goldens.inc}

function ArSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function ArHex(const H: string): Double;
var
  Bits: QWord;
begin
  Bits := QWord(StrToInt64('$' + H));
  Move(Bits, Result, SizeOf(Double));
end;

function ArCode(C: Char): TArrayTypeCode;
var
  TC: TArrayTypeCode;
begin
  Result := acDouble;
  for TC := Low(TArrayTypeCode) to High(TArrayTypeCode) do
    if TypeCodeChar(TC) = C then
      Result := TC;
end;

function ArIsUnsigned(TC: TArrayTypeCode): Boolean;
begin
  Result := TC in [acUnsignedByte, acUnsignedShort, acUnsignedInt,
    acUnsignedLong, acUnsignedLongLong];
end;

{ a decimal value beyond Int64 goes through the UInt64 API }
function ArBig(const S: string): Boolean;
begin
  Result := (Length(S) >= 19) and (S[1] <> '-') and
    (StrToQWord(S) > QWord(High(Int64)));
end;

procedure ArAppend(var A: TArrayX; const S: string);
begin
  if IsFloatTypeCode(A.TypeCode) then
    ArrayAppendDouble(A, ArHex(S))
  else if ArBig(S) then
    ArrayAppendUInt64(A, StrToQWord(S))
  else
    ArrayAppendInt64(A, StrToInt64(S));
end;

function ArItem(const A: TArrayX; I: Integer): string;
begin
  if IsFloatTypeCode(A.TypeCode) then
    Result := PythonFloatRepr(ArrayGetDouble(A, I))
  else if ArIsUnsigned(A.TypeCode) then
    Result := IntToStr(ArrayGetUInt64(A, I))
  else
    Result := IntToStr(ArrayGetInt64(A, I));
end;

function ArState(const A: TArrayX): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to ArrayLength(A) - 1 do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + ArItem(A, I);
  end;
end;

function ArBytesHex(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + LowerCase(IntToHex(B[I], 2));
end;

function ArHexBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(S, 2 * I + 1, 2));
end;

function ArRun(var A: TArrayX; const Op: string): string;
var
  F: TStringArray;
  I: Integer;
  IsF, IsU: Boolean;
begin
  F := ArSplit(Op + #1, #1);
  IsF := IsFloatTypeCode(A.TypeCode);
  IsU := ArIsUnsigned(A.TypeCode);
  Result := 'None';
  if F[0] = 'a' then
    ArAppend(A, F[1])
  else if F[0] = 'i' then
  begin
    I := StrToInt(F[1]);
    if IsF then
      ArrayInsertDouble(A, I, ArHex(F[2]))
    else if ArBig(F[2]) then
      ArrayInsertUInt64(A, I, StrToQWord(F[2]))
    else
      ArrayInsertInt64(A, I, StrToInt64(F[2]));
  end
  else if F[0] = 's' then
  begin
    I := StrToInt(F[1]);
    if IsF then
      ArraySetDouble(A, I, ArHex(F[2]))
    else if ArBig(F[2]) then
      ArraySetUInt64(A, I, StrToQWord(F[2]))
    else
      ArraySetInt64(A, I, StrToInt64(F[2]));
  end
  else if F[0] = 'p' then
  begin
    if F[1] = '' then
      I := -1
    else
      I := StrToInt(F[1]);
    if IsF then
      Result := PythonFloatRepr(ArrayPopDouble(A, I))
    else if IsU then
      Result := IntToStr(ArrayPopUInt64(A, I))
    else
      Result := IntToStr(ArrayPopInt64(A, I));
  end
  else if F[0] = 'r' then
  begin
    if IsF then
      ArrayRemoveDouble(A, ArHex(F[1]))
    else if ArBig(F[1]) then
      ArrayRemoveUInt64(A, StrToQWord(F[1]))
    else
      ArrayRemoveInt64(A, StrToInt64(F[1]));
  end
  else if F[0] = 'x' then
  begin
    if F[2] = '' then
    begin
      if IsF then
        Result := IntToStr(ArrayIndexDouble(A, ArHex(F[1])))
      else if ArBig(F[1]) then
        Result := IntToStr(ArrayIndexUInt64(A, StrToQWord(F[1])))
      else
        Result := IntToStr(ArrayIndexInt64(A, StrToInt64(F[1])));
    end
    else if IsF then
      Result := IntToStr(ArrayIndexDoubleRange(A, ArHex(F[1]),
        StrToInt(F[2]), StrToInt(F[3])))
    else if ArBig(F[1]) then
      Result := IntToStr(ArrayIndexUInt64Range(A, StrToQWord(F[1]),
        StrToInt(F[2]), StrToInt(F[3])))
    else
      Result := IntToStr(ArrayIndexInt64Range(A, StrToInt64(F[1]),
        StrToInt(F[2]), StrToInt(F[3])));
  end
  else if F[0] = 'c' then
  begin
    if IsF then
      Result := IntToStr(ArrayCountDouble(A, ArHex(F[1])))
    else if ArBig(F[1]) then
      Result := IntToStr(ArrayCountUInt64(A, StrToQWord(F[1])))
    else
      Result := IntToStr(ArrayCountInt64(A, StrToInt64(F[1])));
  end
  else if F[0] = 'g' then
    Result := ArItem(A, StrToInt(F[1]))
  else if F[0] = 'rev' then
    ArrayReverse(A)
  else if F[0] = 'bs' then
    ArrayByteswap(A)
  else if F[0] = 'tb' then
    Result := ArBytesHex(ArrayToBytes(A))
  else if F[0] = 'fb' then
    ArrayFromBytes(A, ArHexBytes(F[1]))
  else
    Result := 'BAD OP ' + F[0];
end;

procedure TestGoldens;
var
  N, J: Integer;
  A: TArrayX;
  Init, Ops, Expected: TStringArray;
  Got: string;
begin
  for N := 0 to ArGoldenCount - 1 do
  begin
    A := NewArray(ArCode(ArGoldenCodes[N][1]));
    Init := ArSplit(ArGoldenInit[N], ',');
    for J := 0 to High(Init) do
      ArAppend(A, Init[J]);
    Ops := ArSplit(ArGoldenOps[N], #2);
    Expected := ArSplit(ArGoldenExpected[N], #2);
    for J := 0 to High(Ops) do
    begin
      try
        Got := ArRun(A, Ops[J]);
      except
        on E: EArrayError do
          Got := 'ERR ' + E.Message;
      end;
      Got := Got + ';' + ArState(A);
      if Got <> Expected[J] then
        Check(False, Format('golden %d op %d %s %s (expected [%s], got [%s])',
          [N, J, ArGoldenCodes[N],
           StringReplace(Ops[J], #1, ' ', [rfReplaceAll]),
           Expected[J], Got]))
      else
        Check(True, '');
    end;
  end;
end;

{ an array from its text in the table }
function WholeArray(const S: string): TArrayX;
begin
  if S[1] = 'u' then
    Exit(ArrayFromText(Copy(S, 2, MaxInt)));
  if S[1] = 'w' then
    Result := NewArray(acUnicode)
  else
    Result := NewArray(TypeCodeOf(S[1]));
  ArrayFromBytes(Result, ArHexBytes(Copy(S, 2, MaxInt)));
end;

function RunWhole(const F: TStringArray; var A: TArrayX): string;
var
  Start, Stop, Step: Int64;
  Values: TInt64Array;
  Big: TUInt64Array;
  Reals: TDoubleArray;
  Parts: TStringArray;
  Stream: TMemoryStream;
  B: TArrayX;
  Data: TByteArray;
  Address: Pointer;
  AnyBig: Boolean;
  I: Integer;

  procedure TakeSlice;

    function One(const S: string; None: Int64): Int64;
    begin
      Result := None;
      if S <> '' then
        Result := StrToInt64(S);
    end;

  begin
    Start := One(F[2], ARRAY_NONE);
    Stop := One(F[3], ARRAY_NONE);
    Step := One(F[4], 1);
  end;

  function Compared(Number: Integer): string;
  var
    R: Boolean;
  begin
    try
      case Number of
        0: R := ArrayEqual(A, B);
        1: R := ArrayLess(A, B);
        2: R := ArrayLessEqual(A, B);
        3: R := ArrayGreater(A, B);
      else
        R := ArrayGreaterEqual(A, B);
      end;
      Result := IntToStr(Ord(R));
    except
      on E: EArrayError do
        Result := '(' + E.Message + ')';
    end;
  end;

begin
  Result := 'None';
  case F[0] of
    'slice':
      begin
        TakeSlice;
        Result := ArrayRepr(ArraySlice(A, Start, Stop, Step));
      end;
    'set':
      begin
        TakeSlice;
        ArraySetSlice(A, Start, Stop, Step, WholeArray(F[5]));
      end;
    'delslice':
      begin
        TakeSlice;
        ArrayDeleteSlice(A, Start, Stop, Step);
      end;
    'del': ArrayDelete(A, StrToInt(F[2]));
    'add': Result := ArrayRepr(ArrayConcat(A, WholeArray(F[2])));
    'extend': ArrayExtend(A, WholeArray(F[2]));
    'mul': Result := ArrayRepr(ArrayRepeat(A, StrToInt(F[2])));
    'cmp':
      begin
        B := WholeArray(F[2]);
        Result := '';
        for I := 0 to 4 do
          Result := Result + Compared(I);
      end;
    'repr': Result := ArrayRepr(A);
    'in':
      if A.TypeCode = acUnicode then
        Result := BoolToStr(ArrayContainsChar(A, F[2]), 'True', 'False')
      else if F[2][1] = 'f' then
        Result := BoolToStr(ArrayContainsDouble(A,
          ArHex(Copy(F[2], 2, MaxInt))), 'True', 'False')
      else if ArBig(F[2]) then
        Result := BoolToStr(ArrayContainsUInt64(A, StrToQWord(F[2])), 'True',
          'False')
      else
        Result := BoolToStr(ArrayContainsInt64(A, StrToInt64(F[2])), 'True',
          'False');
    'fromlist':
      begin
        Parts := ArSplit(F[2], ',');
        if F[2] = '' then
          Parts := nil;
        Values := nil;
        Big := nil;
        Reals := nil;
        AnyBig := False;
        SetLength(Reals, Length(Parts));
        SetLength(Values, Length(Parts));
        SetLength(Big, Length(Parts));
        for I := 0 to High(Parts) do
          if IsFloatTypeCode(A.TypeCode) then
            Reals[I] := ArHex(Parts[I])
          else if ArBig(Parts[I]) then
          begin
            Big[I] := StrToQWord(Parts[I]);
            AnyBig := True;
          end
          else
          begin
            Values[I] := StrToInt64(Parts[I]);
            Big[I] := UInt64(Values[I]);
          end;
        if IsFloatTypeCode(A.TypeCode) then
          ArrayFromListDoubles(A, Reals)
        else if AnyBig then
          ArrayFromListUInts(A, Big)
        else
          ArrayFromListInts(A, Values);
      end;
    'fromfile':
      begin
        Data := ArHexBytes(F[2]);
        Stream := TMemoryStream.Create;
        try
          if Length(Data) > 0 then
            Stream.WriteBuffer(Data[0], Length(Data));
          Stream.Position := 0;
          ArrayFromFile(A, Stream, StrToInt(F[3]));
        finally
          Stream.Free;
        end;
      end;
    'tofile':
      begin
        Stream := TMemoryStream.Create;
        try
          ArrayToFile(A, Stream);
          Data := nil;
          SetLength(Data, Stream.Size);
          if Length(Data) > 0 then
            Move(Stream.Memory^, Data[0], Length(Data));
          Result := ArBytesHex(Data);
        finally
          Stream.Free;
        end;
        ArrayBufferInfo(A, Address, I);
        Check((I = ArrayLength(A)) and ((I = 0) or (Address = @A.Data[0])),
          'buffer_info');
      end;
    'char':
      case F[2] of
        'append': ArrayAppendChar(A, F[3]);
        'insert': ArrayInsertChar(A, StrToInt(F[4]), F[3]);
        'setitem': ArraySetChar(A, StrToInt(F[4]), F[3]);
        'pop': Result := ArrayPopChar(A, StrToInt(F[4]));
        'remove': ArrayRemoveChar(A, F[3]);
        'index': Result := IntToStr(ArrayIndexChar(A, F[3], StrToInt(F[4])));
        'count': Result := IntToStr(ArrayCountChar(A, F[3]));
      else
        Result := ArrayGetChar(A, StrToInt(F[4]));
      end;
  else
    ArrayFromUnicode(A, F[2]);
    Result := ArrayToUnicode(A);
  end;
end;

procedure TestWhole;
var
  N: Integer;
  F: TStringArray;
  A: TArrayX;
  Got, Shown: string;
begin
  for N := 0 to High(ArWholeCases) do
  begin
    F := ArSplit(ArWholeCases[N, 0], #1);
    { these hold a wchar_t of four bytes }
    if (F[1][1] = 'w') and (ItemSizeOf(acUnicode) <> 4) then
      Continue;
    A := WholeArray(F[1]);
    try
      Got := RunWhole(F, A);
    except
      on E: EArrayError do
        Got := 'ERR ' + E.Message;
    end;
    try
      Shown := ArrayRepr(A);
    except
      on E: EArrayError do
        Shown := '?';
    end;
    Got := Got + ';' + Shown;
    Check(Got = ArWholeCases[N, 1], 'whole ' + IntToStr(N) + ' ' +
      StringReplace(ArWholeCases[N, 0], #1, ' | ', [rfReplaceAll]) +
      LineEnding + '  expected ' + ArWholeCases[N, 1] + LineEnding +
      '  got      ' + Got);
  end;
end;

{ what the table cannot show on every computer }
procedure TestWideCharacters;
var
  A: TArrayX;
begin
  A := ArrayFromText('x'#$F0#$9F#$98#$80);
  if ItemSizeOf(acUnicode) = 4 then
    Check(ArrayLength(A) = 2, 'one item outside the BMP')
  else
    Check(ArrayLength(A) = 3, 'a surrogate pair');
  Check(ArrayToUnicode(A) = 'x'#$F0#$9F#$98#$80, 'and back');
  A := ArrayFromInts(acInt, [1, 2, 3]);
  ArraySetSlice(A, 1, 1, 1, A);
  CheckInts([1, 1, 2, 3, 2, 3], A, 'a[1:1] = a');
  ArrayExtend(A, A);
  Check(ArrayLength(A) = 12, 'a.extend(a)');
end;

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

  TestGoldens;
  TestWhole;
  TestWideCharacters;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
