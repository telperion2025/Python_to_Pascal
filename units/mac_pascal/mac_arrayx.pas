unit mac_arrayx;

{ mac_arrayx - Macintosh Pascal dialect array subset (M9).

  Down-port subset of units/fpc/ArrayX/ArrayX.pas (itself a port of
  CPython Modules/arraymodule.c): a bounded 1024-byte typed buffer
  with typecodes b B h H i I l L q Q f d, little-endian native-order
  storage. Documented deviation: l/L are 4 bytes here (Turbo
  Pascal LongInt), where the FPC reference target is LP64 (8).
  Kind-checked accessors replace Python's dynamic element typing:
  Append/Get/Set/Pop in Int64, UInt64 and Double forms.

  Errors set mac_ALastError:
    1 = bad typecode, 2 = kind mismatch, 3 = value out of range,
    4 = index out of range, 5 = pop from empty, 6 = byte count
    not a multiple of the item size

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

const
  mac_MaxBytes = 1024;
  mac_AErrNone = 0;
  mac_AErrBadCode = 1;
  mac_AErrKind = 2;
  mac_AErrRange = 3;
  mac_AErrIndex = 4;
  mac_AErrEmpty = 5;
  mac_AErrMultiple = 6;

type
  mac_ArrayBuf = record
    Data: array[0..mac_MaxBytes - 1] of Byte;
    Count: Integer;      { bytes used }
    TypeCode: Char;
  end;

  mac_RawBytes = record
    Data: array[0..mac_MaxBytes - 1] of Byte;
    Count: Integer;
  end;

var
  mac_ALastError: Integer;

function mac_ArrayInit(var A: mac_ArrayBuf; Code: Char): Boolean;
function mac_ArrayItemSize(Code: Char): Integer;
function mac_ArrayLength(var A: mac_ArrayBuf): Integer;
function mac_ArrayAppendInt(var A: mac_ArrayBuf; V: Int64): Boolean;
function mac_ArrayAppendUInt(var A: mac_ArrayBuf; V: UInt64): Boolean;
function mac_ArrayAppendDouble(var A: mac_ArrayBuf; V: Double): Boolean;
function mac_ArrayGetInt(var A: mac_ArrayBuf; Index: Integer;
  var V: Int64): Boolean;
function mac_ArrayGetUInt(var A: mac_ArrayBuf; Index: Integer;
  var V: UInt64): Boolean;
function mac_ArrayGetDouble(var A: mac_ArrayBuf; Index: Integer;
  var V: Double): Boolean;
function mac_ArraySetInt(var A: mac_ArrayBuf; Index: Integer;
  V: Int64): Boolean;
function mac_ArraySetUInt(var A: mac_ArrayBuf; Index: Integer;
  V: UInt64): Boolean;
function mac_ArraySetDouble(var A: mac_ArrayBuf; Index: Integer;
  V: Double): Boolean;
function mac_ArrayPopInt(var A: mac_ArrayBuf; var V: Int64): Boolean;
function mac_ArrayPopUInt(var A: mac_ArrayBuf; var V: UInt64): Boolean;
function mac_ArrayPopDouble(var A: mac_ArrayBuf; var V: Double): Boolean;
function mac_ArrayFromBytes(var A: mac_ArrayBuf; Code: Char;
  var Raw: mac_RawBytes): Boolean;
procedure mac_ArrayToBytes(var A: mac_ArrayBuf;
  var Raw: mac_RawBytes);

implementation

function mac_ArrayItemSize(Code: Char): Integer;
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
  mac_ArrayItemSize := R;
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

function mac_ArrayInit(var A: mac_ArrayBuf; Code: Char): Boolean;
begin
  mac_ALastError := mac_AErrNone;
  A.Count := 0;
  A.TypeCode := Code;
  if mac_ArrayItemSize(Code) = 0 then
  begin
    mac_ALastError := mac_AErrBadCode;
    mac_ArrayInit := False;
  end
  else
    mac_ArrayInit := True;
end;

function mac_ArrayLength(var A: mac_ArrayBuf): Integer;
var
  Sz: Integer;
begin
  Sz := mac_ArrayItemSize(A.TypeCode);
  if Sz = 0 then
    mac_ArrayLength := 0
  else
    mac_ArrayLength := A.Count div Sz;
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

function AppendRaw(var A: mac_ArrayBuf;
  var Bytes: array of Byte; Size: Integer): Boolean;
var
  I: Integer;
begin
  mac_ALastError := mac_AErrNone;
  if A.Count + Size > mac_MaxBytes then
  begin
    mac_ALastError := mac_AErrRange;
    AppendRaw := False;
    Exit;
  end;
  for I := 0 to Size - 1 do
    A.Data[A.Count + I] := Bytes[I];
  A.Count := A.Count + Size;
  AppendRaw := True;
end;

function mac_ArrayAppendInt(var A: mac_ArrayBuf; V: Int64): Boolean;
var
  Sz: Integer;
  U: UInt64;
  Bytes: array[0..7] of Byte;
  I: Integer;
begin
  mac_ALastError := mac_AErrNone;
  if not IsSignedCode(A.TypeCode) then
  begin
    mac_ALastError := mac_AErrKind;
    mac_ArrayAppendInt := False;
    Exit;
  end;
  Sz := mac_ArrayItemSize(A.TypeCode);
  if not SignedRangeOk(V, Sz) then
  begin
    mac_ALastError := mac_AErrRange;
    mac_ArrayAppendInt := False;
    Exit;
  end;
  U := UInt64(V);
  for I := 0 to 7 do
  begin
    Bytes[I] := Byte(U and $FF);
    U := U shr 8;
  end;
  mac_ArrayAppendInt := AppendRaw(A, Bytes, Sz);
end;

function mac_ArrayAppendUInt(var A: mac_ArrayBuf; V: UInt64): Boolean;
var
  Sz: Integer;
  U: UInt64;
  Bytes: array[0..7] of Byte;
  I: Integer;
begin
  mac_ALastError := mac_AErrNone;
  if not IsUnsignedCode(A.TypeCode) then
  begin
    mac_ALastError := mac_AErrKind;
    mac_ArrayAppendUInt := False;
    Exit;
  end;
  Sz := mac_ArrayItemSize(A.TypeCode);
  if not UnsignedRangeOk(V, Sz) then
  begin
    mac_ALastError := mac_AErrRange;
    mac_ArrayAppendUInt := False;
    Exit;
  end;
  U := V;
  for I := 0 to 7 do
  begin
    Bytes[I] := Byte(U and $FF);
    U := U shr 8;
  end;
  mac_ArrayAppendUInt := AppendRaw(A, Bytes, Sz);
end;

function mac_ArrayAppendDouble(var A: mac_ArrayBuf; V: Double): Boolean;
var
  Sz: Integer;
  SV: Single;
  Bytes: array[0..7] of Byte;
  I: Integer;
begin
  mac_ALastError := mac_AErrNone;
  if not IsFloatCode(A.TypeCode) then
  begin
    mac_ALastError := mac_AErrKind;
    mac_ArrayAppendDouble := False;
    Exit;
  end;
  Sz := mac_ArrayItemSize(A.TypeCode);
  if Sz = 4 then
  begin
    SV := Single(V);
    Move(SV, Bytes, 4);
    mac_ArrayAppendDouble := AppendRaw(A, Bytes, 4);
  end
  else
  begin
    Move(V, Bytes, 8);
    mac_ArrayAppendDouble := AppendRaw(A, Bytes, 8);
  end;
end;

function ReadUIntAt(var A: mac_ArrayBuf; Offset: Integer;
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

function CheckIndex(var A: mac_ArrayBuf; Index: Integer;
  var Offset: Integer): Boolean;
var
  Sz: Integer;
begin
  mac_ALastError := mac_AErrNone;
  Sz := mac_ArrayItemSize(A.TypeCode);
  if Index < 0 then
    Inc(Index, mac_ArrayLength(A));
  if (Index < 0) or (Index * Sz + Sz > A.Count) then
  begin
    mac_ALastError := mac_AErrIndex;
    CheckIndex := False;
    Exit;
  end;
  Offset := Index * Sz;
  CheckIndex := True;
end;

function mac_ArrayGetInt(var A: mac_ArrayBuf; Index: Integer;
  var V: Int64): Boolean;
var
  Offset, Sz: Integer;
begin
  mac_ALastError := mac_AErrNone;
  V := 0;
  if not IsSignedCode(A.TypeCode) then
  begin
    mac_ALastError := mac_AErrKind;
    mac_ArrayGetInt := False;
    Exit;
  end;
  Sz := mac_ArrayItemSize(A.TypeCode);
  if not CheckIndex(A, Index, Offset) then
  begin
    mac_ArrayGetInt := False;
    Exit;
  end;
  V := SignExtend(ReadUIntAt(A, Offset, Sz), Sz);
  mac_ArrayGetInt := True;
end;

function mac_ArrayGetUInt(var A: mac_ArrayBuf; Index: Integer;
  var V: UInt64): Boolean;
var
  Offset, Sz: Integer;
begin
  mac_ALastError := mac_AErrNone;
  V := 0;
  if not IsUnsignedCode(A.TypeCode) then
  begin
    mac_ALastError := mac_AErrKind;
    mac_ArrayGetUInt := False;
    Exit;
  end;
  Sz := mac_ArrayItemSize(A.TypeCode);
  if not CheckIndex(A, Index, Offset) then
  begin
    mac_ArrayGetUInt := False;
    Exit;
  end;
  V := ReadUIntAt(A, Offset, Sz);
  mac_ArrayGetUInt := True;
end;

function mac_ArrayGetDouble(var A: mac_ArrayBuf; Index: Integer;
  var V: Double): Boolean;
var
  Offset, Sz: Integer;
  Bytes: array[0..7] of Byte;
  SV: Single;
  I: Integer;
begin
  mac_ALastError := mac_AErrNone;
  V := 0.0;
  if not IsFloatCode(A.TypeCode) then
  begin
    mac_ALastError := mac_AErrKind;
    mac_ArrayGetDouble := False;
    Exit;
  end;
  Sz := mac_ArrayItemSize(A.TypeCode);
  if not CheckIndex(A, Index, Offset) then
  begin
    mac_ArrayGetDouble := False;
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
  mac_ArrayGetDouble := True;
end;

function mac_ArraySetInt(var A: mac_ArrayBuf; Index: Integer;
  V: Int64): Boolean;
var
  Offset, Sz, I: Integer;
  U: UInt64;
begin
  mac_ALastError := mac_AErrNone;
  if not IsSignedCode(A.TypeCode) then
  begin
    mac_ALastError := mac_AErrKind;
    mac_ArraySetInt := False;
    Exit;
  end;
  Sz := mac_ArrayItemSize(A.TypeCode);
  if not SignedRangeOk(V, Sz) then
  begin
    mac_ALastError := mac_AErrRange;
    mac_ArraySetInt := False;
    Exit;
  end;
  if not CheckIndex(A, Index, Offset) then
  begin
    mac_ArraySetInt := False;
    Exit;
  end;
  U := UInt64(V);
  for I := 0 to Sz - 1 do
  begin
    A.Data[Offset + I] := Byte(U and $FF);
    U := U shr 8;
  end;
  mac_ArraySetInt := True;
end;

function mac_ArraySetUInt(var A: mac_ArrayBuf; Index: Integer;
  V: UInt64): Boolean;
var
  Offset, Sz, I: Integer;
  U: UInt64;
begin
  mac_ALastError := mac_AErrNone;
  if not IsUnsignedCode(A.TypeCode) then
  begin
    mac_ALastError := mac_AErrKind;
    mac_ArraySetUInt := False;
    Exit;
  end;
  Sz := mac_ArrayItemSize(A.TypeCode);
  if not UnsignedRangeOk(V, Sz) then
  begin
    mac_ALastError := mac_AErrRange;
    mac_ArraySetUInt := False;
    Exit;
  end;
  if not CheckIndex(A, Index, Offset) then
  begin
    mac_ArraySetUInt := False;
    Exit;
  end;
  U := V;
  for I := 0 to Sz - 1 do
  begin
    A.Data[Offset + I] := Byte(U and $FF);
    U := U shr 8;
  end;
  mac_ArraySetUInt := True;
end;

function mac_ArraySetDouble(var A: mac_ArrayBuf; Index: Integer;
  V: Double): Boolean;
var
  Offset, Sz, I: Integer;
  Bytes: array[0..7] of Byte;
  SV: Single;
begin
  mac_ALastError := mac_AErrNone;
  if not IsFloatCode(A.TypeCode) then
  begin
    mac_ALastError := mac_AErrKind;
    mac_ArraySetDouble := False;
    Exit;
  end;
  Sz := mac_ArrayItemSize(A.TypeCode);
  if not CheckIndex(A, Index, Offset) then
  begin
    mac_ArraySetDouble := False;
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
  mac_ArraySetDouble := True;
end;

function mac_ArrayPopInt(var A: mac_ArrayBuf; var V: Int64): Boolean;
var
  Ok: Boolean;
begin
  mac_ALastError := mac_AErrNone;
  V := 0;
  if A.Count = 0 then
  begin
    mac_ALastError := mac_AErrEmpty;
    mac_ArrayPopInt := False;
    Exit;
  end;
  Ok := mac_ArrayGetInt(A, mac_ArrayLength(A) - 1, V);
  if Ok then
    A.Count := A.Count - mac_ArrayItemSize(A.TypeCode);
  mac_ArrayPopInt := Ok;
end;

function mac_ArrayPopUInt(var A: mac_ArrayBuf; var V: UInt64): Boolean;
var
  Ok: Boolean;
begin
  mac_ALastError := mac_AErrNone;
  V := 0;
  if A.Count = 0 then
  begin
    mac_ALastError := mac_AErrEmpty;
    mac_ArrayPopUInt := False;
    Exit;
  end;
  Ok := mac_ArrayGetUInt(A, mac_ArrayLength(A) - 1, V);
  if Ok then
    A.Count := A.Count - mac_ArrayItemSize(A.TypeCode);
  mac_ArrayPopUInt := Ok;
end;

function mac_ArrayPopDouble(var A: mac_ArrayBuf; var V: Double): Boolean;
var
  Ok: Boolean;
begin
  mac_ALastError := mac_AErrNone;
  V := 0.0;
  if A.Count = 0 then
  begin
    mac_ALastError := mac_AErrEmpty;
    mac_ArrayPopDouble := False;
    Exit;
  end;
  Ok := mac_ArrayGetDouble(A, mac_ArrayLength(A) - 1, V);
  if Ok then
    A.Count := A.Count - mac_ArrayItemSize(A.TypeCode);
  mac_ArrayPopDouble := Ok;
end;

function mac_ArrayFromBytes(var A: mac_ArrayBuf; Code: Char;
  var Raw: mac_RawBytes): Boolean;
var
  Sz, I: Integer;
begin
  mac_ALastError := mac_AErrNone;
  if not mac_ArrayInit(A, Code) then
  begin
    mac_ArrayFromBytes := False;
    Exit;
  end;
  Sz := mac_ArrayItemSize(Code);
  if (Raw.Count mod Sz) <> 0 then
  begin
    mac_ALastError := mac_AErrMultiple;
    mac_ArrayFromBytes := False;
    Exit;
  end;
  if Raw.Count > mac_MaxBytes then
  begin
    mac_ALastError := mac_AErrRange;
    mac_ArrayFromBytes := False;
    Exit;
  end;
  for I := 0 to Raw.Count - 1 do
    A.Data[I] := Raw.Data[I];
  A.Count := Raw.Count;
  mac_ArrayFromBytes := True;
end;

procedure mac_ArrayToBytes(var A: mac_ArrayBuf;
  var Raw: mac_RawBytes);
var
  I: Integer;
begin
  Raw.Count := A.Count;
  for I := 0 to A.Count - 1 do
    Raw.Data[I] := A.Data[I];
end;

end.
