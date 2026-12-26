program test_Struct;

{ Console test runner for the Struct unit.
  Golden values were generated from real CPython 3.12 (Modules/
  _struct.c) on 2026-12-06. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MathX, Struct;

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

procedure CheckBytes(const Expected: array of Byte;
  const Actual: TByteArray; const What: string);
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

{ values from Python 3.12 for faults that were found while commenting }
procedure TestLaterFixes;
var
  Raw: TByteArray;
  Long: TByteArray = nil;
  EMsg: string;
begin
  EMsg := '';
  try
    Struct.PackDoubles('<f', [1e300], [], Raw);
  except
    on E: EStructError do
      EMsg := E.Message;
  end;
  Check(EMsg = 'float too large to pack with f format', 'f too large');
  Struct.PackDoubles('<f', [-1.0 / MathX.Inf - MathX.Inf], [], Raw);
  CheckBytes([0, 0, $80, $FF], Raw, 'f infinity');
  { more than one byte can count }
  SetLength(Long, 300);
  Long[299] := 7;
  Struct.PackInts('301p', [], [Long], Raw);
  Check((Length(Raw) = 301) and (Raw[0] = 255) and (Raw[300] = 7),
    'long pascal string');
end;

var
  Data, Pkd: TByteArray;
  Ints: TInt64Array;
  UInts: TUInt64Array;
  Doubles: TDoubleArray;
  ByteFields: TBytesArray;
  OneField: TBytesArray;
  NoFields: TBytesArray;

begin
  PassCount := 0;
  FailCount := 0;
  Pkd := nil;
  NoFields := nil;

  // === CalcSize goldens ===

  Check(CalcSize('<i') = 4, 'calcsize std i');
  Check(CalcSize('@l') = 8, 'calcsize native l LP64');
  Check(CalcSize('<l') = 4, 'calcsize std l');
  Check(CalcSize('@bi') = 8, 'calcsize @bi alignment golden');
  Check(CalcSize('@ib') = 5, 'calcsize @ib golden');
  Check(CalcSize('=bi') = 5, 'calcsize =bi golden');
  Check(CalcSize('@n') = 8, 'calcsize native n');
  Check(CalcSize('@P') = 8, 'calcsize native P');
  Check(CalcSize('<e') = 2, 'calcsize e');
  Check(CalcSize('3x') = 3, 'calcsize 3x');
  Check(CalcSize('@3si') = 8, 'calcsize @3si golden');
  Check(CalcSize('@b3s') = 4, 'calcsize @b3s golden');
  Check(CalcSize('<0i') = 0, 'calcsize repeat 0');
  Check(CalcSize('<') = 0, 'calcsize prefix only');
  Check(CalcSize(' ') = 0, 'calcsize whitespace only');
  Check(CalcSize('<i i') = 8, 'calcsize whitespace between items');
  Check(CalcSize('<999999999i') = 3999999996, 'calcsize huge repeat golden');
  Check(CalcSize('0p') = 0, 'calcsize 0p golden');

  // === Pack goldens ===

  PackInts('<3i', [1, 2, 3], NoFields, Pkd);
  CheckBytes([$01, $00, $00, $00, $02, $00, $00, $00, $03, $00, $00, $00],
    Pkd, 'pack <3i golden');
  PackInts('>i', [258], NoFields, Pkd);
  CheckBytes([$00, $00, $01, $02], Pkd, 'pack >i big-endian golden');
  PackInts('@bi', [1, 2], NoFields, Pkd);
  CheckBytes([$01, $00, $00, $00, $02, $00, $00, $00], Pkd,
    'pack @bi padding golden');
  PackInts('<2xi', [7], NoFields, Pkd);
  CheckBytes([$00, $00, $07, $00, $00, $00], Pkd, 'pack pad bytes golden');
  PackInts('<q', [-2], NoFields, Pkd);
  CheckBytes([$FE, $FF, $FF, $FF, $FF, $FF, $FF, $FF], Pkd,
    'pack <q negative golden');

  PackUInts('<Q', [18446744073709551615], NoFields, Pkd);
  CheckBytes([$FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF], Pkd,
    'pack <Q max golden');
  PackUInts('@P', [12345], NoFields, Pkd);
  CheckBytes([$39, $30, $00, $00, $00, $00, $00, $00], Pkd,
    'pack @P golden');

  PackDoubles('<d', [1.5], NoFields, Pkd);
  CheckBytes([$00, $00, $00, $00, $00, $00, $F8, $3F], Pkd,
    'pack <d golden');
  PackDoubles('<f', [1.5], NoFields, Pkd);
  CheckBytes([$00, $00, $C0, $3F], Pkd, 'pack <f golden');
  PackDoubles('<e', [1.5], NoFields, Pkd);
  CheckBytes([$00, $3E], Pkd, 'pack <e half golden');
  PackDoubles('<e', [65504.0], NoFields, Pkd);
  CheckBytes([$FF, $7B], Pkd, 'pack <e max finite golden');

  SetLength(OneField, 1);
  OneField[0] := nil;
  SetLength(OneField[0], 2);
  OneField[0][0] := 97;
  OneField[0][1] := 98;
  PackInts('<5s', [], OneField, Pkd);
  CheckBytes([$61, $62, $00, $00, $00], Pkd, 'pack 5s zero-pad golden');
  SetLength(OneField[0], 4);
  OneField[0][2] := 99;
  OneField[0][3] := 100;
  PackInts('<2s', [], OneField, Pkd);
  CheckBytes([$61, $62], Pkd, 'pack 2s truncate golden');
  SetLength(OneField[0], 2);
  PackInts('<5p', [], OneField, Pkd);
  CheckBytes([$02, $61, $62, $00, $00], Pkd, 'pack 5p golden');
  SetLength(OneField[0], 6);
  OneField[0][0] := 97; OneField[0][1] := 98; OneField[0][2] := 99;
  OneField[0][3] := 100; OneField[0][4] := 101; OneField[0][5] := 102;
  PackInts('<4p', [], OneField, Pkd);
  CheckBytes([$03, $61, $62, $63], Pkd, 'pack 4p truncate golden');

  SetLength(OneField[0], 2);
  PackInts('@b3si', [1, 7], OneField, Pkd);
  CheckBytes([$01, $61, $62, $00, $07, $00, $00, $00], Pkd,
    'pack @b3si alignment golden');

  // === Unpack goldens ===

  Data := nil;
  SetLength(Data, 12);
  PackInts('<3i', [1, 2, 3], NoFields, Data);
  UnpackInts('<3i', Data, Ints, ByteFields);
  Check((Length(Ints) = 3) and (Ints[0] = 1) and (Ints[1] = 2) and
    (Ints[2] = 3), 'unpack <3i golden');
  PackInts('@bi', [1, 2], NoFields, Data);
  UnpackInts('@bi', Data, Ints, ByteFields);
  Check((Length(Ints) = 2) and (Ints[0] = 1) and (Ints[1] = 2),
    'unpack @bi golden');
  PackInts('<2xi', [7], NoFields, Data);
  UnpackInts('<2xi', Data, Ints, ByteFields);
  Check((Length(Ints) = 1) and (Ints[0] = 7), 'unpack skips pad golden');

  PackDoubles('<e', [1.5], NoFields, Data);
  UnpackDoubles('<e', Data, Doubles, ByteFields);
  Check((Length(Doubles) = 1) and (Doubles[0] = 1.5), 'unpack <e golden');

  PackInts('<5p', [], OneField, Data);
  SetLength(OneField[0], 2);
  PackInts('<5p', [], OneField, Data);
  UnpackInts('<5p', Data, Ints, ByteFields);
  Check((Length(ByteFields) = 1) and (Length(ByteFields[0]) = 2) and
    (ByteFields[0][0] = 97) and (ByteFields[0][1] = 98),
    'unpack 5p content golden');

  SetLength(Data, 5);
  Data[0] := $00; Data[1] := $01; Data[2] := $00; Data[3] := $00;
  Data[4] := $00;
  UnpackFromInts('<i', Data, 1, Ints, ByteFields);
  Check((Length(Ints) = 1) and (Ints[0] = 1), 'unpack_from offset golden');

  PackUInts('<Q', [18446744073709551615], NoFields, Data);
  UnpackUInts('<Q', Data, UInts, ByteFields);
  Check((Length(UInts) = 1) and
    (UInts[0] = 18446744073709551615), 'unpack <Q max golden');

  // === Errors ===

  try
    CalcSize('<z');
    Check(False, 'bad char raises (no exception)');
  except
    on E: EStructError do
      Check(E.Message = 'bad char in struct format', 'bad char raises');
  end;
  try
    CalcSize('<n');
    Check(False, 'n in std mode raises (no exception)');
  except
    on E: EStructError do
      Check(E.Message = 'bad char in struct format', 'n in std mode raises');
  end;
  try
    CalcSize('<3');
    Check(False, 'repeat without code raises (no exception)');
  except
    on E: EStructError do
      Check(E.Message = 'repeat count given without format specifier',
        'repeat without code raises');
  end;
  try
    CalcSize('<999999999999999999999i');
    Check(False, 'huge repeat raises (no exception)');
  except
    on E: EStructError do
      Check(E.Message = 'total struct size too long',
        'huge repeat raises');
  end;
  try
    CalcSize(' <i');
    Check(False, 'leading space raises (no exception)');
  except
    on E: EStructError do
      Check(E.Message = 'bad char in struct format',
        'leading space raises');
  end;
  try
    PackInts('<2i', [1], NoFields, Pkd);
    Check(False, 'pack count mismatch raises (no exception)');
  except
    on E: EStructError do
      Check(E.Message = 'pack expected 2 items for packing (got 1)',
        'pack count mismatch raises');
  end;
  try
    PackInts('b', [128], NoFields, Pkd);
    Check(False, 'pack b overflow raises (no exception)');
  except
    on E: EStructError do
      Check(E.Message = '''b'' format requires -128 <= number <= 127',
        'pack b overflow raises');
  end;
  try
    PackInts('B', [-1], NoFields, Pkd);
    Check(False, 'pack B negative raises (no exception)');
  except
    on E: EStructError do
      Check(E.Message = '''B'' format requires 0 <= number <= 255',
        'pack B negative raises');
  end;
  try
    PackUInts('<q', [9223372036854775808], NoFields, Pkd);
    Check(False, 'pack q overflow raises (no exception)');
  except
    on E: EStructError do
      Check(E.Message =
        '''q'' format requires -9223372036854775808 <= number <= 9223372036854775807',
        'pack q overflow raises');
  end;
  try
    PackDoubles('<e', [1e300], NoFields, Pkd);
    Check(False, 'pack e overflow raises (no exception)');
  except
    on E: EStructError do
      Check(E.Message = 'float too large to pack with e format',
        'pack e overflow raises');
  end;
  try
    SetLength(Data, 2);
    UnpackInts('<i', Data, Ints, ByteFields);
    Check(False, 'unpack short raises (no exception)');
  except
    on E: EStructError do
      Check(E.Message = 'unpack requires a buffer of 4 bytes',
        'unpack short raises');
  end;
  try
    SetLength(Data, 8);
    UnpackInts('<i', Data, Ints, ByteFields);
    Check(False, 'unpack long raises (no exception)');
  except
    on E: EStructError do
      Check(E.Message = 'unpack requires a buffer of 4 bytes',
        'unpack long raises');
  end;
  try
    SetLength(Data, 1);
    UnpackFromInts('<i', Data, 0, Ints, ByteFields);
    Check(False, 'unpack_from short raises (no exception)');
  except
    on E: EStructError do
      Check(E.Message =
        'unpack_from requires a buffer of at least 4 bytes for unpacking 4 bytes at offset 0 (actual buffer size is 1)',
        'unpack_from short raises');
  end;
  try
    PackDoubles('<i', [1.0], NoFields, Pkd);
    Check(False, 'int field in PackDoubles raises (no exception)');
  except
    on E: EStructError do
      Check(True, 'int field in PackDoubles raises');
  end;
  try
    PackInts('<d', [1], NoFields, Pkd);
    Check(False, 'float field in PackInts raises (no exception)');
  except
    on E: EStructError do
      Check(True, 'float field in PackInts raises');
  end;

  TestLaterFixes;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
