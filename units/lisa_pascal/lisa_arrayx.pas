unit lisa_arrayx;

{ lisa_arrayx - Lisa Pascal (Clascal-era) dialect array subset (M9).

  Down-port subset of units/fpc/ArrayX/ArrayX.pas (itself a port of
  CPython Modules/arraymodule.c): a bounded 1024-byte typed buffer
  with typecodes b B h H i I l L q Q f d, little-endian native-order
  storage. Documented deviation: l/L are 4 bytes here (Turbo
  Pascal LongInt), where the FPC reference target is LP64 (8).
  Kind-checked accessors replace Python's dynamic element typing:
  Append/Get/Set/Pop in Int64, UInt64 and Double forms.

  Errors set lisa_ALastError:
    1 = bad typecode, 2 = kind mismatch, 3 = value out of range,
    4 = index out of range, 5 = pop from empty, 6 = byte count
    not a multiple of the item size

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_arrayx (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_MaxBytes = 1024;
  lisa_AErrNone = 0;
  lisa_AErrBadCode = 1;
  lisa_AErrKind = 2;
  lisa_AErrRange = 3;
  lisa_AErrIndex = 4;
  lisa_AErrEmpty = 5;
  lisa_AErrMultiple = 6;

type
  lisa_ArrayBuf = record
    Data: array[0..lisa_MaxBytes - 1] of Byte;
    Count: Integer;      { bytes used }
    TypeCode: Char;
  end;

  lisa_RawBytes = record
    Data: array[0..lisa_MaxBytes - 1] of Byte;
    Count: Integer;
  end;

var
  lisa_ALastError: Integer;

function lisa_ArrayInit(var A: lisa_ArrayBuf; Code: Char): Boolean;
function lisa_ArrayItemSize(Code: Char): Integer;
function lisa_ArrayLength(var A: lisa_ArrayBuf): Integer;
function lisa_ArrayAppendInt(var A: lisa_ArrayBuf; V: Int64): Boolean;
function lisa_ArrayAppendUInt(var A: lisa_ArrayBuf; V: UInt64): Boolean;
function lisa_ArrayAppendDouble(var A: lisa_ArrayBuf; V: Double): Boolean;
function lisa_ArrayGetInt(var A: lisa_ArrayBuf; Index: Integer;
  var V: Int64): Boolean;
function lisa_ArrayGetUInt(var A: lisa_ArrayBuf; Index: Integer;
  var V: UInt64): Boolean;
function lisa_ArrayGetDouble(var A: lisa_ArrayBuf; Index: Integer;
  var V: Double): Boolean;
function lisa_ArraySetInt(var A: lisa_ArrayBuf; Index: Integer;
  V: Int64): Boolean;
function lisa_ArraySetUInt(var A: lisa_ArrayBuf; Index: Integer;
  V: UInt64): Boolean;
function lisa_ArraySetDouble(var A: lisa_ArrayBuf; Index: Integer;
  V: Double): Boolean;
function lisa_ArrayPopInt(var A: lisa_ArrayBuf; var V: Int64): Boolean;
function lisa_ArrayPopUInt(var A: lisa_ArrayBuf; var V: UInt64): Boolean;
function lisa_ArrayPopDouble(var A: lisa_ArrayBuf; var V: Double): Boolean;
function lisa_ArrayFromBytes(var A: lisa_ArrayBuf; Code: Char;
  var Raw: lisa_RawBytes): Boolean;
procedure lisa_ArrayToBytes(var A: lisa_ArrayBuf;
  var Raw: lisa_RawBytes);

implementation

function lisa_ArrayItemSize(Code: Char): Integer;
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
  lisa_ArrayItemSize := R;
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

function lisa_ArrayInit(var A: lisa_ArrayBuf; Code: Char): Boolean;
begin
  lisa_ALastError := lisa_AErrNone;
  A.Count := 0;
  A.TypeCode := Code;
  if lisa_ArrayItemSize(Code) = 0 then
  begin
    lisa_ALastError := lisa_AErrBadCode;
    lisa_ArrayInit := False;
  end
  else
    lisa_ArrayInit := True;
end;

function lisa_ArrayLength(var A: lisa_ArrayBuf): Integer;
var
  Sz: Integer;
begin
  Sz := lisa_ArrayItemSize(A.TypeCode);
  if Sz = 0 then
    lisa_ArrayLength := 0
  else
    lisa_ArrayLength := A.Count div Sz;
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

function AppendRaw(var A: lisa_ArrayBuf;
  var Bytes: array of Byte; Size: Integer): Boolean;
var
  I: Integer;
begin
  lisa_ALastError := lisa_AErrNone;
  if A.Count + Size > lisa_MaxBytes then
  begin
    lisa_ALastError := lisa_AErrRange;
    AppendRaw := False;
    Exit;
  end;
  for I := 0 to Size - 1 do
    A.Data[A.Count + I] := Bytes[I];
  A.Count := A.Count + Size;
  AppendRaw := True;
end;

function lisa_ArrayAppendInt(var A: lisa_ArrayBuf; V: Int64): Boolean;
var
  Sz: Integer;
  U: UInt64;
  Bytes: array[0..7] of Byte;
  I: Integer;
begin
  lisa_ALastError := lisa_AErrNone;
  if not IsSignedCode(A.TypeCode) then
  begin
    lisa_ALastError := lisa_AErrKind;
    lisa_ArrayAppendInt := False;
    Exit;
  end;
  Sz := lisa_ArrayItemSize(A.TypeCode);
  if not SignedRangeOk(V, Sz) then
  begin
    lisa_ALastError := lisa_AErrRange;
    lisa_ArrayAppendInt := False;
    Exit;
  end;
  U := UInt64(V);
  for I := 0 to 7 do
  begin
    Bytes[I] := Byte(U and $FF);
    U := U shr 8;
  end;
  lisa_ArrayAppendInt := AppendRaw(A, Bytes, Sz);
end;

function lisa_ArrayAppendUInt(var A: lisa_ArrayBuf; V: UInt64): Boolean;
var
  Sz: Integer;
  U: UInt64;
  Bytes: array[0..7] of Byte;
  I: Integer;
begin
  lisa_ALastError := lisa_AErrNone;
  if not IsUnsignedCode(A.TypeCode) then
  begin
    lisa_ALastError := lisa_AErrKind;
    lisa_ArrayAppendUInt := False;
    Exit;
  end;
  Sz := lisa_ArrayItemSize(A.TypeCode);
  if not UnsignedRangeOk(V, Sz) then
  begin
    lisa_ALastError := lisa_AErrRange;
    lisa_ArrayAppendUInt := False;
    Exit;
  end;
  U := V;
  for I := 0 to 7 do
  begin
    Bytes[I] := Byte(U and $FF);
    U := U shr 8;
  end;
  lisa_ArrayAppendUInt := AppendRaw(A, Bytes, Sz);
end;

function lisa_ArrayAppendDouble(var A: lisa_ArrayBuf; V: Double): Boolean;
var
  Sz: Integer;
  SV: Single;
  Bytes: array[0..7] of Byte;
  I: Integer;
begin
  lisa_ALastError := lisa_AErrNone;
  if not IsFloatCode(A.TypeCode) then
  begin
    lisa_ALastError := lisa_AErrKind;
    lisa_ArrayAppendDouble := False;
    Exit;
  end;
  Sz := lisa_ArrayItemSize(A.TypeCode);
  if Sz = 4 then
  begin
    SV := Single(V);
    Move(SV, Bytes, 4);
    lisa_ArrayAppendDouble := AppendRaw(A, Bytes, 4);
  end
  else
  begin
    Move(V, Bytes, 8);
    lisa_ArrayAppendDouble := AppendRaw(A, Bytes, 8);
  end;
end;

function ReadUIntAt(var A: lisa_ArrayBuf; Offset: Integer;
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

function CheckIndex(var A: lisa_ArrayBuf; Index: Integer;
  var Offset: Integer): Boolean;
var
  Sz: Integer;
begin
  lisa_ALastError := lisa_AErrNone;
  Sz := lisa_ArrayItemSize(A.TypeCode);
  if Index < 0 then
    Inc(Index, lisa_ArrayLength(A));
  if (Index < 0) or (Index * Sz + Sz > A.Count) then
  begin
    lisa_ALastError := lisa_AErrIndex;
    CheckIndex := False;
    Exit;
  end;
  Offset := Index * Sz;
  CheckIndex := True;
end;

function lisa_ArrayGetInt(var A: lisa_ArrayBuf; Index: Integer;
  var V: Int64): Boolean;
var
  Offset, Sz: Integer;
begin
  lisa_ALastError := lisa_AErrNone;
  V := 0;
  if not IsSignedCode(A.TypeCode) then
  begin
    lisa_ALastError := lisa_AErrKind;
    lisa_ArrayGetInt := False;
    Exit;
  end;
  Sz := lisa_ArrayItemSize(A.TypeCode);
  if not CheckIndex(A, Index, Offset) then
  begin
    lisa_ArrayGetInt := False;
    Exit;
  end;
  V := SignExtend(ReadUIntAt(A, Offset, Sz), Sz);
  lisa_ArrayGetInt := True;
end;

function lisa_ArrayGetUInt(var A: lisa_ArrayBuf; Index: Integer;
  var V: UInt64): Boolean;
var
  Offset, Sz: Integer;
begin
  lisa_ALastError := lisa_AErrNone;
  V := 0;
  if not IsUnsignedCode(A.TypeCode) then
  begin
    lisa_ALastError := lisa_AErrKind;
    lisa_ArrayGetUInt := False;
    Exit;
  end;
  Sz := lisa_ArrayItemSize(A.TypeCode);
  if not CheckIndex(A, Index, Offset) then
  begin
    lisa_ArrayGetUInt := False;
    Exit;
  end;
  V := ReadUIntAt(A, Offset, Sz);
  lisa_ArrayGetUInt := True;
end;

function lisa_ArrayGetDouble(var A: lisa_ArrayBuf; Index: Integer;
  var V: Double): Boolean;
var
  Offset, Sz: Integer;
  Bytes: array[0..7] of Byte;
  SV: Single;
  I: Integer;
begin
  lisa_ALastError := lisa_AErrNone;
  V := 0.0;
  if not IsFloatCode(A.TypeCode) then
  begin
    lisa_ALastError := lisa_AErrKind;
    lisa_ArrayGetDouble := False;
    Exit;
  end;
  Sz := lisa_ArrayItemSize(A.TypeCode);
  if not CheckIndex(A, Index, Offset) then
  begin
    lisa_ArrayGetDouble := False;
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
  lisa_ArrayGetDouble := True;
end;

function lisa_ArraySetInt(var A: lisa_ArrayBuf; Index: Integer;
  V: Int64): Boolean;
var
  Offset, Sz, I: Integer;
  U: UInt64;
begin
  lisa_ALastError := lisa_AErrNone;
  if not IsSignedCode(A.TypeCode) then
  begin
    lisa_ALastError := lisa_AErrKind;
    lisa_ArraySetInt := False;
    Exit;
  end;
  Sz := lisa_ArrayItemSize(A.TypeCode);
  if not SignedRangeOk(V, Sz) then
  begin
    lisa_ALastError := lisa_AErrRange;
    lisa_ArraySetInt := False;
    Exit;
  end;
  if not CheckIndex(A, Index, Offset) then
  begin
    lisa_ArraySetInt := False;
    Exit;
  end;
  U := UInt64(V);
  for I := 0 to Sz - 1 do
  begin
    A.Data[Offset + I] := Byte(U and $FF);
    U := U shr 8;
  end;
  lisa_ArraySetInt := True;
end;

function lisa_ArraySetUInt(var A: lisa_ArrayBuf; Index: Integer;
  V: UInt64): Boolean;
var
  Offset, Sz, I: Integer;
  U: UInt64;
begin
  lisa_ALastError := lisa_AErrNone;
  if not IsUnsignedCode(A.TypeCode) then
  begin
    lisa_ALastError := lisa_AErrKind;
    lisa_ArraySetUInt := False;
    Exit;
  end;
  Sz := lisa_ArrayItemSize(A.TypeCode);
  if not UnsignedRangeOk(V, Sz) then
  begin
    lisa_ALastError := lisa_AErrRange;
    lisa_ArraySetUInt := False;
    Exit;
  end;
  if not CheckIndex(A, Index, Offset) then
  begin
    lisa_ArraySetUInt := False;
    Exit;
  end;
  U := V;
  for I := 0 to Sz - 1 do
  begin
    A.Data[Offset + I] := Byte(U and $FF);
    U := U shr 8;
  end;
  lisa_ArraySetUInt := True;
end;

function lisa_ArraySetDouble(var A: lisa_ArrayBuf; Index: Integer;
  V: Double): Boolean;
var
  Offset, Sz, I: Integer;
  Bytes: array[0..7] of Byte;
  SV: Single;
begin
  lisa_ALastError := lisa_AErrNone;
  if not IsFloatCode(A.TypeCode) then
  begin
    lisa_ALastError := lisa_AErrKind;
    lisa_ArraySetDouble := False;
    Exit;
  end;
  Sz := lisa_ArrayItemSize(A.TypeCode);
  if not CheckIndex(A, Index, Offset) then
  begin
    lisa_ArraySetDouble := False;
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
  lisa_ArraySetDouble := True;
end;

function lisa_ArrayPopInt(var A: lisa_ArrayBuf; var V: Int64): Boolean;
var
  Ok: Boolean;
begin
  lisa_ALastError := lisa_AErrNone;
  V := 0;
  if A.Count = 0 then
  begin
    lisa_ALastError := lisa_AErrEmpty;
    lisa_ArrayPopInt := False;
    Exit;
  end;
  Ok := lisa_ArrayGetInt(A, lisa_ArrayLength(A) - 1, V);
  if Ok then
    A.Count := A.Count - lisa_ArrayItemSize(A.TypeCode);
  lisa_ArrayPopInt := Ok;
end;

function lisa_ArrayPopUInt(var A: lisa_ArrayBuf; var V: UInt64): Boolean;
var
  Ok: Boolean;
begin
  lisa_ALastError := lisa_AErrNone;
  V := 0;
  if A.Count = 0 then
  begin
    lisa_ALastError := lisa_AErrEmpty;
    lisa_ArrayPopUInt := False;
    Exit;
  end;
  Ok := lisa_ArrayGetUInt(A, lisa_ArrayLength(A) - 1, V);
  if Ok then
    A.Count := A.Count - lisa_ArrayItemSize(A.TypeCode);
  lisa_ArrayPopUInt := Ok;
end;

function lisa_ArrayPopDouble(var A: lisa_ArrayBuf; var V: Double): Boolean;
var
  Ok: Boolean;
begin
  lisa_ALastError := lisa_AErrNone;
  V := 0.0;
  if A.Count = 0 then
  begin
    lisa_ALastError := lisa_AErrEmpty;
    lisa_ArrayPopDouble := False;
    Exit;
  end;
  Ok := lisa_ArrayGetDouble(A, lisa_ArrayLength(A) - 1, V);
  if Ok then
    A.Count := A.Count - lisa_ArrayItemSize(A.TypeCode);
  lisa_ArrayPopDouble := Ok;
end;

function lisa_ArrayFromBytes(var A: lisa_ArrayBuf; Code: Char;
  var Raw: lisa_RawBytes): Boolean;
var
  Sz, I: Integer;
begin
  lisa_ALastError := lisa_AErrNone;
  if not lisa_ArrayInit(A, Code) then
  begin
    lisa_ArrayFromBytes := False;
    Exit;
  end;
  Sz := lisa_ArrayItemSize(Code);
  if (Raw.Count mod Sz) <> 0 then
  begin
    lisa_ALastError := lisa_AErrMultiple;
    lisa_ArrayFromBytes := False;
    Exit;
  end;
  if Raw.Count > lisa_MaxBytes then
  begin
    lisa_ALastError := lisa_AErrRange;
    lisa_ArrayFromBytes := False;
    Exit;
  end;
  for I := 0 to Raw.Count - 1 do
    A.Data[I] := Raw.Data[I];
  A.Count := Raw.Count;
  lisa_ArrayFromBytes := True;
end;

procedure lisa_ArrayToBytes(var A: lisa_ArrayBuf;
  var Raw: lisa_RawBytes);
var
  I: Integer;
begin
  Raw.Count := A.Count;
  for I := 0 to A.Count - 1 do
    Raw.Data[I] := A.Data[I];
end;

end.
