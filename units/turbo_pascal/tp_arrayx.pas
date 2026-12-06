unit tp_arrayx;

{ tp_arrayx - Turbo Pascal dialect array subset (M9).

  Down-port subset of units/fpc/ArrayX/ArrayX.pas (itself a port of
  CPython Modules/arraymodule.c): a bounded 1024-byte typed buffer
  with typecodes b B h H i I l L q Q f d, little-endian native-order
  storage. Documented deviation: l/L are 4 bytes here (Turbo
  Pascal LongInt), where the FPC reference target is LP64 (8).
  Kind-checked accessors replace Python's dynamic element typing:
  Append/Get/Set/Pop in Int64, UInt64 and Double forms.

  Errors set tp_ALastError:
    1 = bad typecode, 2 = kind mismatch, 3 = value out of range,
    4 = index out of range, 5 = pop from empty, 6 = byte count
    not a multiple of the item size

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

const
  tp_MaxBytes = 1024;
  tp_AErrNone = 0;
  tp_AErrBadCode = 1;
  tp_AErrKind = 2;
  tp_AErrRange = 3;
  tp_AErrIndex = 4;
  tp_AErrEmpty = 5;
  tp_AErrMultiple = 6;

type
  tp_ArrayBuf = record
    Data: array[0..tp_MaxBytes - 1] of Byte;
    Count: Integer;      { bytes used }
    TypeCode: Char;
  end;

  tp_RawBytes = record
    Data: array[0..tp_MaxBytes - 1] of Byte;
    Count: Integer;
  end;

var
  tp_ALastError: Integer;

function tp_ArrayInit(var A: tp_ArrayBuf; Code: Char): Boolean;
function tp_ArrayItemSize(Code: Char): Integer;
function tp_ArrayLength(var A: tp_ArrayBuf): Integer;
function tp_ArrayAppendInt(var A: tp_ArrayBuf; V: Int64): Boolean;
function tp_ArrayAppendUInt(var A: tp_ArrayBuf; V: UInt64): Boolean;
function tp_ArrayAppendDouble(var A: tp_ArrayBuf; V: Double): Boolean;
function tp_ArrayGetInt(var A: tp_ArrayBuf; Index: Integer;
  var V: Int64): Boolean;
function tp_ArrayGetUInt(var A: tp_ArrayBuf; Index: Integer;
  var V: UInt64): Boolean;
function tp_ArrayGetDouble(var A: tp_ArrayBuf; Index: Integer;
  var V: Double): Boolean;
function tp_ArraySetInt(var A: tp_ArrayBuf; Index: Integer;
  V: Int64): Boolean;
function tp_ArraySetUInt(var A: tp_ArrayBuf; Index: Integer;
  V: UInt64): Boolean;
function tp_ArraySetDouble(var A: tp_ArrayBuf; Index: Integer;
  V: Double): Boolean;
function tp_ArrayPopInt(var A: tp_ArrayBuf; var V: Int64): Boolean;
function tp_ArrayPopUInt(var A: tp_ArrayBuf; var V: UInt64): Boolean;
function tp_ArrayPopDouble(var A: tp_ArrayBuf; var V: Double): Boolean;
function tp_ArrayFromBytes(var A: tp_ArrayBuf; Code: Char;
  var Raw: tp_RawBytes): Boolean;
procedure tp_ArrayToBytes(var A: tp_ArrayBuf;
  var Raw: tp_RawBytes);

implementation

function tp_ArrayItemSize(Code: Char): Integer;
var
  R: Integer;
begin
  case Code of
    'b', 'B': R := 1;
    'h', 'H': R := 2;
    'i', 'I', 'l', 'L', 'f': R := 4;
    'q', 'Q', 'd': R := 8;
    else R := 0;
  end;
  tp_ArrayItemSize := R;
end;

function IsSignedCode(Code: Char): Boolean;
begin
  IsSignedCode := Code in ['b', 'h', 'i', 'l', 'q'];
end;

function IsUnsignedCode(Code: Char): Boolean;
begin
  IsUnsignedCode := Code in ['B', 'H', 'I', 'L', 'Q'];
end;

function IsFloatCode(Code: Char): Boolean;
begin
  IsFloatCode := (Code = 'f') or (Code = 'd');
end;

function tp_ArrayInit(var A: tp_ArrayBuf; Code: Char): Boolean;
begin
  tp_ALastError := tp_AErrNone;
  A.Count := 0;
  A.TypeCode := Code;
  if tp_ArrayItemSize(Code) = 0 then
  begin
    tp_ALastError := tp_AErrBadCode;
    tp_ArrayInit := False;
  end
  else
    tp_ArrayInit := True;
end;

function tp_ArrayLength(var A: tp_ArrayBuf): Integer;
var
  Sz: Integer;
begin
  Sz := tp_ArrayItemSize(A.TypeCode);
  if Sz = 0 then
    tp_ArrayLength := 0
  else
    tp_ArrayLength := A.Count div Sz;
end;

function SignedRangeOk(V: Int64; Size: Integer): Boolean;
var
  Bits: Integer;
  MaxV: Int64;
begin
  Bits := Size * 8;
  if Bits >= 64 then
    SignedRangeOk := True
  else
  begin
    MaxV := Int64(UInt64(1) shl (Bits - 1)) - 1;
    SignedRangeOk := (V >= -MaxV - 1) and (V <= MaxV);
  end;
end;

function UnsignedRangeOk(V: UInt64; Size: Integer): Boolean;
begin
  if Size >= 8 then
    UnsignedRangeOk := True
  else
    UnsignedRangeOk := V < (UInt64(1) shl (Size * 8));
end;

function AppendRaw(var A: tp_ArrayBuf;
  var Bytes: array of Byte; Size: Integer): Boolean;
var
  I: Integer;
begin
  tp_ALastError := tp_AErrNone;
  if A.Count + Size > tp_MaxBytes then
  begin
    tp_ALastError := tp_AErrRange;
    AppendRaw := False;
    Exit;
  end;
  for I := 0 to Size - 1 do
    A.Data[A.Count + I] := Bytes[I];
  A.Count := A.Count + Size;
  AppendRaw := True;
end;

function tp_ArrayAppendInt(var A: tp_ArrayBuf; V: Int64): Boolean;
var
  Sz: Integer;
  U: UInt64;
  Bytes: array[0..7] of Byte;
  I: Integer;
begin
  tp_ALastError := tp_AErrNone;
  if not IsSignedCode(A.TypeCode) then
  begin
    tp_ALastError := tp_AErrKind;
    tp_ArrayAppendInt := False;
    Exit;
  end;
  Sz := tp_ArrayItemSize(A.TypeCode);
  if not SignedRangeOk(V, Sz) then
  begin
    tp_ALastError := tp_AErrRange;
    tp_ArrayAppendInt := False;
    Exit;
  end;
  U := UInt64(V);
  for I := 0 to 7 do
  begin
    Bytes[I] := Byte(U and $FF);
    U := U shr 8;
  end;
  tp_ArrayAppendInt := AppendRaw(A, Bytes, Sz);
end;

function tp_ArrayAppendUInt(var A: tp_ArrayBuf; V: UInt64): Boolean;
var
  Sz: Integer;
  U: UInt64;
  Bytes: array[0..7] of Byte;
  I: Integer;
begin
  tp_ALastError := tp_AErrNone;
  if not IsUnsignedCode(A.TypeCode) then
  begin
    tp_ALastError := tp_AErrKind;
    tp_ArrayAppendUInt := False;
    Exit;
  end;
  Sz := tp_ArrayItemSize(A.TypeCode);
  if not UnsignedRangeOk(V, Sz) then
  begin
    tp_ALastError := tp_AErrRange;
    tp_ArrayAppendUInt := False;
    Exit;
  end;
  U := V;
  for I := 0 to 7 do
  begin
    Bytes[I] := Byte(U and $FF);
    U := U shr 8;
  end;
  tp_ArrayAppendUInt := AppendRaw(A, Bytes, Sz);
end;

function tp_ArrayAppendDouble(var A: tp_ArrayBuf; V: Double): Boolean;
var
  Sz: Integer;
  SV: Single;
  Bytes: array[0..7] of Byte;
  I: Integer;
begin
  tp_ALastError := tp_AErrNone;
  if not IsFloatCode(A.TypeCode) then
  begin
    tp_ALastError := tp_AErrKind;
    tp_ArrayAppendDouble := False;
    Exit;
  end;
  Sz := tp_ArrayItemSize(A.TypeCode);
  if Sz = 4 then
  begin
    SV := Single(V);
    Move(SV, Bytes, 4);
    tp_ArrayAppendDouble := AppendRaw(A, Bytes, 4);
  end
  else
  begin
    Move(V, Bytes, 8);
    tp_ArrayAppendDouble := AppendRaw(A, Bytes, 8);
  end;
end;

function ReadUIntAt(var A: tp_ArrayBuf; Offset: Integer;
  Size: Integer): UInt64;
var
  R: UInt64;
  I: Integer;
begin
  R := 0;
  for I := Size - 1 downto 0 do
    R := (R shl 8) or UInt64(A.Data[Offset + I]);
  ReadUIntAt := R;
end;

function SignExtend(V: UInt64; Size: Integer): Int64;
var
  Bits: Integer;
begin
  Bits := Size * 8;
  if Bits >= 64 then
    SignExtend := Int64(V)
  else if (V and (UInt64(1) shl (Bits - 1))) <> 0 then
    SignExtend := Int64(V) - Int64(UInt64(1) shl Bits)
  else
    SignExtend := Int64(V);
end;

function CheckIndex(var A: tp_ArrayBuf; Index: Integer;
  var Offset: Integer): Boolean;
var
  Sz: Integer;
begin
  tp_ALastError := tp_AErrNone;
  Sz := tp_ArrayItemSize(A.TypeCode);
  if Index < 0 then
    Inc(Index, tp_ArrayLength(A));
  if (Index < 0) or (Index * Sz + Sz > A.Count) then
  begin
    tp_ALastError := tp_AErrIndex;
    CheckIndex := False;
    Exit;
  end;
  Offset := Index * Sz;
  CheckIndex := True;
end;

function tp_ArrayGetInt(var A: tp_ArrayBuf; Index: Integer;
  var V: Int64): Boolean;
var
  Offset, Sz: Integer;
begin
  tp_ALastError := tp_AErrNone;
  V := 0;
  if not IsSignedCode(A.TypeCode) then
  begin
    tp_ALastError := tp_AErrKind;
    tp_ArrayGetInt := False;
    Exit;
  end;
  Sz := tp_ArrayItemSize(A.TypeCode);
  if not CheckIndex(A, Index, Offset) then
  begin
    tp_ArrayGetInt := False;
    Exit;
  end;
  V := SignExtend(ReadUIntAt(A, Offset, Sz), Sz);
  tp_ArrayGetInt := True;
end;

function tp_ArrayGetUInt(var A: tp_ArrayBuf; Index: Integer;
  var V: UInt64): Boolean;
var
  Offset, Sz: Integer;
begin
  tp_ALastError := tp_AErrNone;
  V := 0;
  if not IsUnsignedCode(A.TypeCode) then
  begin
    tp_ALastError := tp_AErrKind;
    tp_ArrayGetUInt := False;
    Exit;
  end;
  Sz := tp_ArrayItemSize(A.TypeCode);
  if not CheckIndex(A, Index, Offset) then
  begin
    tp_ArrayGetUInt := False;
    Exit;
  end;
  V := ReadUIntAt(A, Offset, Sz);
  tp_ArrayGetUInt := True;
end;

function tp_ArrayGetDouble(var A: tp_ArrayBuf; Index: Integer;
  var V: Double): Boolean;
var
  Offset, Sz: Integer;
  Bytes: array[0..7] of Byte;
  SV: Single;
  I: Integer;
begin
  tp_ALastError := tp_AErrNone;
  V := 0.0;
  if not IsFloatCode(A.TypeCode) then
  begin
    tp_ALastError := tp_AErrKind;
    tp_ArrayGetDouble := False;
    Exit;
  end;
  Sz := tp_ArrayItemSize(A.TypeCode);
  if not CheckIndex(A, Index, Offset) then
  begin
    tp_ArrayGetDouble := False;
    Exit;
  end;
  for I := 0 to Sz - 1 do
    Bytes[I] := A.Data[Offset + I];
  if Sz = 4 then
  begin
    Move(Bytes, SV, 4);
    V := Double(SV);
  end
  else
    Move(Bytes, V, 8);
  tp_ArrayGetDouble := True;
end;

function tp_ArraySetInt(var A: tp_ArrayBuf; Index: Integer;
  V: Int64): Boolean;
var
  Offset, Sz, I: Integer;
  U: UInt64;
begin
  tp_ALastError := tp_AErrNone;
  if not IsSignedCode(A.TypeCode) then
  begin
    tp_ALastError := tp_AErrKind;
    tp_ArraySetInt := False;
    Exit;
  end;
  Sz := tp_ArrayItemSize(A.TypeCode);
  if not SignedRangeOk(V, Sz) then
  begin
    tp_ALastError := tp_AErrRange;
    tp_ArraySetInt := False;
    Exit;
  end;
  if not CheckIndex(A, Index, Offset) then
  begin
    tp_ArraySetInt := False;
    Exit;
  end;
  U := UInt64(V);
  for I := 0 to Sz - 1 do
  begin
    A.Data[Offset + I] := Byte(U and $FF);
    U := U shr 8;
  end;
  tp_ArraySetInt := True;
end;

function tp_ArraySetUInt(var A: tp_ArrayBuf; Index: Integer;
  V: UInt64): Boolean;
var
  Offset, Sz, I: Integer;
  U: UInt64;
begin
  tp_ALastError := tp_AErrNone;
  if not IsUnsignedCode(A.TypeCode) then
  begin
    tp_ALastError := tp_AErrKind;
    tp_ArraySetUInt := False;
    Exit;
  end;
  Sz := tp_ArrayItemSize(A.TypeCode);
  if not UnsignedRangeOk(V, Sz) then
  begin
    tp_ALastError := tp_AErrRange;
    tp_ArraySetUInt := False;
    Exit;
  end;
  if not CheckIndex(A, Index, Offset) then
  begin
    tp_ArraySetUInt := False;
    Exit;
  end;
  U := V;
  for I := 0 to Sz - 1 do
  begin
    A.Data[Offset + I] := Byte(U and $FF);
    U := U shr 8;
  end;
  tp_ArraySetUInt := True;
end;

function tp_ArraySetDouble(var A: tp_ArrayBuf; Index: Integer;
  V: Double): Boolean;
var
  Offset, Sz, I: Integer;
  Bytes: array[0..7] of Byte;
  SV: Single;
begin
  tp_ALastError := tp_AErrNone;
  if not IsFloatCode(A.TypeCode) then
  begin
    tp_ALastError := tp_AErrKind;
    tp_ArraySetDouble := False;
    Exit;
  end;
  Sz := tp_ArrayItemSize(A.TypeCode);
  if not CheckIndex(A, Index, Offset) then
  begin
    tp_ArraySetDouble := False;
    Exit;
  end;
  if Sz = 4 then
  begin
    SV := Single(V);
    Move(SV, Bytes, 4);
  end
  else
    Move(V, Bytes, 8);
  for I := 0 to Sz - 1 do
    A.Data[Offset + I] := Bytes[I];
  tp_ArraySetDouble := True;
end;

function tp_ArrayPopInt(var A: tp_ArrayBuf; var V: Int64): Boolean;
var
  Ok: Boolean;
begin
  tp_ALastError := tp_AErrNone;
  V := 0;
  if A.Count = 0 then
  begin
    tp_ALastError := tp_AErrEmpty;
    tp_ArrayPopInt := False;
    Exit;
  end;
  Ok := tp_ArrayGetInt(A, tp_ArrayLength(A) - 1, V);
  if Ok then
    A.Count := A.Count - tp_ArrayItemSize(A.TypeCode);
  tp_ArrayPopInt := Ok;
end;

function tp_ArrayPopUInt(var A: tp_ArrayBuf; var V: UInt64): Boolean;
var
  Ok: Boolean;
begin
  tp_ALastError := tp_AErrNone;
  V := 0;
  if A.Count = 0 then
  begin
    tp_ALastError := tp_AErrEmpty;
    tp_ArrayPopUInt := False;
    Exit;
  end;
  Ok := tp_ArrayGetUInt(A, tp_ArrayLength(A) - 1, V);
  if Ok then
    A.Count := A.Count - tp_ArrayItemSize(A.TypeCode);
  tp_ArrayPopUInt := Ok;
end;

function tp_ArrayPopDouble(var A: tp_ArrayBuf; var V: Double): Boolean;
var
  Ok: Boolean;
begin
  tp_ALastError := tp_AErrNone;
  V := 0.0;
  if A.Count = 0 then
  begin
    tp_ALastError := tp_AErrEmpty;
    tp_ArrayPopDouble := False;
    Exit;
  end;
  Ok := tp_ArrayGetDouble(A, tp_ArrayLength(A) - 1, V);
  if Ok then
    A.Count := A.Count - tp_ArrayItemSize(A.TypeCode);
  tp_ArrayPopDouble := Ok;
end;

function tp_ArrayFromBytes(var A: tp_ArrayBuf; Code: Char;
  var Raw: tp_RawBytes): Boolean;
var
  Sz, I: Integer;
begin
  tp_ALastError := tp_AErrNone;
  if not tp_ArrayInit(A, Code) then
  begin
    tp_ArrayFromBytes := False;
    Exit;
  end;
  Sz := tp_ArrayItemSize(Code);
  if (Raw.Count mod Sz) <> 0 then
  begin
    tp_ALastError := tp_AErrMultiple;
    tp_ArrayFromBytes := False;
    Exit;
  end;
  if Raw.Count > tp_MaxBytes then
  begin
    tp_ALastError := tp_AErrRange;
    tp_ArrayFromBytes := False;
    Exit;
  end;
  for I := 0 to Raw.Count - 1 do
    A.Data[I] := Raw.Data[I];
  A.Count := Raw.Count;
  tp_ArrayFromBytes := True;
end;

procedure tp_ArrayToBytes(var A: tp_ArrayBuf;
  var Raw: tp_RawBytes);
var
  I: Integer;
begin
  Raw.Count := A.Count;
  for I := 0 to A.Count - 1 do
    Raw.Data[I] := A.Data[I];
end;

end.
