unit Pickle;

{ Pickle - Pascal port of Python's pickle module (subset).

  Ported from CPython 3.12 Lib/pickle.py: the _Pickler
  dispatch (save_* methods, memoization timing, batch
  appends/setitems, _Framer framing for protocols >= 4)
  and the _Unpickler opcode dispatch transliterate the
  CPython logic for the supported value types. Dumps are
  byte-identical to CPython's for values without shared
  subobjects; loads accept everything CPython dumps for
  the supported types (protocols 0-5).

  Supported types: None, bool, int (arbitrary precision,
  via BigNum), float, str, bytes, bytearray, list, tuple,
  dict, set, frozenset, datetime (naive and tz-aware with
  fixed offsets), timedelta.

  Documented deviations:
  - Values are trees: shared subobjects dump as copies
    (memo indices may differ from CPython's identity-based
    memo when the same object appears twice; scalar values
    are memoized by value, matching CPython's interning
    for small ints/strings). Cyclic structures cannot be
    represented.
  - REDUCE reconstruction is supported only for the
    globals CPython emits for the supported types
    (_codecs.encode, builtins.bytes/bytearray/set/
    frozenset/getattr, datetime.datetime/timezone/
    timedelta). Other globals, NEWOBJ/INST/OBJ/BUILD and
    persistent IDs raise EPickleError.
  - Out-of-band buffers (protocol 5 NEXT_BUFFER) are not
    supported; READONLY_BUFFER converts bytearray to bytes.
  - STRING/BINSTRING payloads decode as strict ASCII
    (CPython's default Unpickler encoding), not bytes.
  - CPython ValueError/TypeError/EOFError conditions from
    the unpickler raise EPickleError with CPython's
    message text where probed. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, BigNum;

type
  EPickleError = class(Exception);

  TPickleKind = (pkNone, pkBool, pkInt, pkFloat, pkStr,
    pkBytes, pkByteArray, pkList, pkTuple, pkDict, pkSet,
    pkFrozenSet, pkDateTime, pkTimedelta, pkGlobal,
    pkTZOffset);

  TPickleValue = record
    Kind: TPickleKind;
    BoolValue: Boolean;
    IntValue: TBigNum;
    FloatValue: Double;
    StringValue: string;
    DataValue: TByteArray;
    Items: array of TPickleValue;
    Keys: array of TPickleValue;
    DictValues: array of TPickleValue;
    DTYear, DTMonth, DTDay, DTHour, DTMinute, DTSecond,
      DTMicro: Integer;
    DTHasTZ: Boolean;
    DTOffsetMicros: Int64;
    TDTotalMicros: Int64;
    GlobalModule: string;
    GlobalName: string;
  end;

function PickleNone: TPickleValue;
function PickleBool(V: Boolean): TPickleValue;
function PickleInt(V: Int64): TPickleValue;
function PickleBigInt(const V: TBigNum): TPickleValue;
function PickleFloat(V: Double): TPickleValue;
function PickleStr(const S: string): TPickleValue;
function PickleBytes(const Data: TByteArray): TPickleValue;
function PickleByteArray(const Data: TByteArray): TPickleValue;
function PickleList: TPickleValue;
function PickleTuple: TPickleValue;
function PickleDict: TPickleValue;
function PickleSet: TPickleValue;
function PickleFrozenSet: TPickleValue;
function PickleDateTime(Y, Mo, D, H, Mi, Se, Micro: Integer;
  HasTZ: Boolean = False;
  TZOffsetMicros: Int64 = 0): TPickleValue;
function PickleTimedelta(Days, Seconds, Micros: Int64):
  TPickleValue;
function PickleGlobal(const ModuleName, Name: string): TPickleValue;

procedure PickleListAppend(var V: TPickleValue;
  const Item: TPickleValue);
procedure PickleDictSet(var V: TPickleValue;
  const Key, Val: TPickleValue);
function PickleDictGet(const V, Key: TPickleValue;
  out Val: TPickleValue): Boolean;
function PickleEqual(const A, B: TPickleValue): Boolean;
function PickleDateTimeText(const V: TPickleValue): string;

function PickleDumps(const V: TPickleValue;
  Protocol: Integer = 4): TByteArray;
function PickleLoads(const Data: TByteArray): TPickleValue;
procedure PickleDumpToFile(const V: TPickleValue;
  const FileName: string; Protocol: Integer = 4);
function PickleLoadFromFile(const FileName: string): TPickleValue;

implementation

uses
  MathX, Json;

{ ---- small helpers ---- }

procedure AppendByte(var Arr: TByteArray; B: Byte);
begin
  SetLength(Arr, Length(Arr) + 1);
  Arr[High(Arr)] := B;
end;

procedure AppendBytesLocal(var Arr: TByteArray;
  const Data: TByteArray);
var
  I, Base: Integer;
begin
  Base := Length(Arr);
  SetLength(Arr, Base + Length(Data));
  for I := 0 to High(Data) do
    Arr[Base + I] := Data[I];
end;

procedure AppendText(var Arr: TByteArray; const S: string);
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    AppendByte(Arr, Byte(S[I]));
end;

function BytesToText(const Data: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], Result[1], Length(Data));
end;

function TextBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

procedure AppendU8(var Arr: TByteArray; V: UInt32);
begin
  AppendByte(Arr, Byte(V and $FF));
end;

procedure AppendU16LE(var Arr: TByteArray; V: UInt32);
begin
  AppendByte(Arr, Byte(V and $FF));
  AppendByte(Arr, Byte((V shr 8) and $FF));
end;

procedure AppendU32LE(var Arr: TByteArray; V: UInt32);
begin
  AppendByte(Arr, Byte(V and $FF));
  AppendByte(Arr, Byte((V shr 8) and $FF));
  AppendByte(Arr, Byte((V shr 16) and $FF));
  AppendByte(Arr, Byte((V shr 24) and $FF));
end;

procedure AppendU64LE(var Arr: TByteArray; V: UInt64);
var
  I: Integer;
begin
  for I := 0 to 7 do
    AppendByte(Arr, Byte((V shr (I * 8)) and $FF));
end;

procedure AppendI32LE(var Arr: TByteArray; V: Int32);
begin
  AppendU32LE(Arr, UInt32(V));
end;

function FloatBitsOf(V: Double): UInt64;
begin
  Move(V, Result, SizeOf(Result));
end;

function DoubleOfBits(B: UInt64): Double;
begin
  Move(B, Result, SizeOf(Result));
end;

function BlankPickle: TPickleValue;
begin
  Result.Kind := pkNone;
  Result.BoolValue := False;
  Result.IntValue := BigZero;
  Result.FloatValue := 0.0;
  Result.StringValue := '';
  Result.DataValue := nil;
  Result.Items := nil;
  Result.Keys := nil;
  Result.DictValues := nil;
  Result.DTYear := 0;
  Result.DTMonth := 0;
  Result.DTDay := 0;
  Result.DTHour := 0;
  Result.DTMinute := 0;
  Result.DTSecond := 0;
  Result.DTMicro := 0;
  Result.DTHasTZ := False;
  Result.DTOffsetMicros := 0;
  Result.TDTotalMicros := 0;
  Result.GlobalModule := '';
  Result.GlobalName := '';
end;

function PickleNone: TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkNone;
end;

function PickleBool(V: Boolean): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkBool;
  Result.BoolValue := V;
end;

function PickleInt(V: Int64): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkInt;
  Result.IntValue := BigFromInt64(V);
end;

function PickleBigInt(const V: TBigNum): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkInt;
  Result.IntValue := V;
end;

function PickleFloat(V: Double): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkFloat;
  Result.FloatValue := V;
end;

function PickleStr(const S: string): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkStr;
  Result.StringValue := S;
end;

function PickleBytes(const Data: TByteArray): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkBytes;
  Result.DataValue := Copy(Data);
end;

function PickleByteArray(const Data: TByteArray): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkByteArray;
  Result.DataValue := Copy(Data);
end;

function PickleList: TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkList;
end;

function PickleTuple: TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkTuple;
end;

function PickleDict: TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkDict;
end;

function PickleSet: TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkSet;
end;

function PickleFrozenSet: TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkFrozenSet;
end;

function PickleDateTime(Y, Mo, D, H, Mi, Se, Micro: Integer;
  HasTZ: Boolean; TZOffsetMicros: Int64): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkDateTime;
  Result.DTYear := Y;
  Result.DTMonth := Mo;
  Result.DTDay := D;
  Result.DTHour := H;
  Result.DTMinute := Mi;
  Result.DTSecond := Se;
  Result.DTMicro := Micro;
  Result.DTHasTZ := HasTZ;
  Result.DTOffsetMicros := TZOffsetMicros;
end;

function FloorDiv64(A, B: Int64): Int64;
begin
  if A >= 0 then
    Result := A div B
  else
    Result := - ((-A + B - 1) div B);
end;

function NormalizeTimedeltaMicros(TotalMicros: Int64;
  out Days, Seconds, Micros: Int64): Boolean;
var
  Rem: Int64;
begin
  Days := FloorDiv64(TotalMicros, 86400000000);
  Rem := TotalMicros - Days * 86400000000;
  Seconds := Rem div 1000000;
  Micros := Rem - Seconds * 1000000;
  Result := (Days >= -999999999) and (Days <= 999999999);
end;

function PickleTimedelta(Days, Seconds, Micros: Int64):
  TPickleValue;
var
  Total, D2, S2, U2: Int64;
begin
  Total := Days * Int64(86400000000) + Seconds * 1000000 +
    Micros;
  Result := BlankPickle;
  Result.Kind := pkTimedelta;
  Result.TDTotalMicros := Total;
  NormalizeTimedeltaMicros(Total, D2, S2, U2);
end;

function PickleGlobal(const ModuleName, Name: string): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkGlobal;
  Result.GlobalModule := ModuleName;
  Result.GlobalName := Name;
end;

procedure PickleListAppend(var V: TPickleValue;
  const Item: TPickleValue);
begin
  SetLength(V.Items, Length(V.Items) + 1);
  V.Items[High(V.Items)] := Item;
end;

procedure PickleDictSet(var V: TPickleValue;
  const Key, Val: TPickleValue);
var
  I: Integer;
begin
  for I := 0 to High(V.Keys) do
    if PickleEqual(V.Keys[I], Key) then
    begin
      V.DictValues[I] := Val;
      Exit;
    end;
  SetLength(V.Keys, Length(V.Keys) + 1);
  SetLength(V.DictValues, Length(V.DictValues) + 1);
  V.Keys[High(V.Keys)] := Key;
  V.DictValues[High(V.DictValues)] := Val;
end;

function PickleDictGet(const V, Key: TPickleValue;
  out Val: TPickleValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  Val := BlankPickle;
  for I := 0 to High(V.Keys) do
    if PickleEqual(V.Keys[I], Key) then
    begin
      Val := V.DictValues[I];
      Exit(True);
    end;
end;

function PickleDateTimeText(const V: TPickleValue): string;
var
  AbsOff, OffH, OffM, OffS, OffUs: Int64;
  SignC: Char;
begin
  Result := Format('%.4d-%.2d-%.2dT%.2d:%.2d:%.2d',
    [V.DTYear, V.DTMonth, V.DTDay, V.DTHour, V.DTMinute,
     V.DTSecond]);
  if V.DTMicro <> 0 then
    Result := Result + Format('.%.6d', [V.DTMicro]);
  if V.DTHasTZ then
  begin
    if V.DTOffsetMicros < 0 then
    begin
      SignC := '-';
      AbsOff := -V.DTOffsetMicros;
    end
    else
    begin
      SignC := '+';
      AbsOff := V.DTOffsetMicros;
    end;
    OffH := AbsOff div 3600000000;
    AbsOff := AbsOff - OffH * 3600000000;
    OffM := AbsOff div 60000000;
    AbsOff := AbsOff - OffM * 60000000;
    OffS := AbsOff div 1000000;
    OffUs := AbsOff - OffS * 1000000;
    Result := Result + SignC + Format('%.2d:%.2d',
      [OffH, OffM]);
    if (OffS <> 0) or (OffUs <> 0) then
    begin
      Result := Result + Format(':%.2d', [OffS]);
      if OffUs <> 0 then
        Result := Result + Format('.%.6d', [OffUs]);
    end;
  end;
end;

function FloatBitsEq(X, Y: Double): Boolean;
begin
  Result := FloatBitsOf(X) = FloatBitsOf(Y);
end;

function PickleEqual(const A, B: TPickleValue): Boolean;
var
  I, J: Integer;
  Found: Boolean;
begin
  if A.Kind <> B.Kind then
    Exit(False);
  Result := True;
  case A.Kind of
    pkNone: Result := True;
    pkBool: Result := A.BoolValue = B.BoolValue;
    pkInt: Result := BigEqual(A.IntValue, B.IntValue);
    pkFloat:
      if MathX.IsNaN(A.FloatValue) and
        MathX.IsNaN(B.FloatValue) then
        Result := True
      else
        Result := FloatBitsEq(A.FloatValue, B.FloatValue);
    pkStr: Result := A.StringValue = B.StringValue;
    pkBytes, pkByteArray:
    begin
      Result := Length(A.DataValue) = Length(B.DataValue);
      if Result then
        for I := 0 to High(A.DataValue) do
          if A.DataValue[I] <> B.DataValue[I] then
            Exit(False);
    end;
    pkList, pkTuple:
    begin
      if Length(A.Items) <> Length(B.Items) then
        Exit(False);
      for I := 0 to High(A.Items) do
        if not PickleEqual(A.Items[I], B.Items[I]) then
          Exit(False);
    end;
    pkSet, pkFrozenSet:
    begin
      if Length(A.Items) <> Length(B.Items) then
        Exit(False);
      for I := 0 to High(A.Items) do
      begin
        Found := False;
        for J := 0 to High(B.Items) do
          if PickleEqual(A.Items[I], B.Items[J]) then
          begin
            Found := True;
            Break;
          end;
        if not Found then
          Exit(False);
      end;
    end;
    pkDict:
    begin
      if Length(A.Keys) <> Length(B.Keys) then
        Exit(False);
      for I := 0 to High(A.Keys) do
      begin
        Found := False;
        for J := 0 to High(B.Keys) do
          if PickleEqual(A.Keys[I], B.Keys[J]) then
          begin
            Found := True;
            if not PickleEqual(A.DictValues[I],
              B.DictValues[J]) then
              Exit(False);
            Break;
          end;
        if not Found then
          Exit(False);
      end;
    end;
    pkDateTime:
      Result := (A.DTYear = B.DTYear) and
        (A.DTMonth = B.DTMonth) and (A.DTDay = B.DTDay) and
        (A.DTHour = B.DTHour) and (A.DTMinute = B.DTMinute) and
        (A.DTSecond = B.DTSecond) and
        (A.DTMicro = B.DTMicro) and
        (A.DTHasTZ = B.DTHasTZ) and
        ((not A.DTHasTZ) or
         (A.DTOffsetMicros = B.DTOffsetMicros));
    pkTimedelta:
      Result := A.TDTotalMicros = B.TDTotalMicros;
    pkGlobal:
      Result := (A.GlobalModule = B.GlobalModule) and
        (A.GlobalName = B.GlobalName);
    pkTZOffset:
      Result := A.DTOffsetMicros = B.DTOffsetMicros;
  else
    Result := False;
  end;
end;

{ ---- encode_long / decode_long (CPython pickle.py) ---- }

function EncodeLong(const V: TBigNum): TByteArray;

  function MagByte(const Mag: TBigNum; I: Integer): Byte;
  var
    LimbIdx, Shift: Integer;
  begin
    LimbIdx := I div 4;
    Shift := (I mod 4) * 8;
    if LimbIdx >= Length(Mag.Limbs) then
      Exit(0);
    Result := Byte((Mag.Limbs[LimbIdx] shr Shift) and $FF);
  end;

var
  Mag: TBigNum;
  BitLen, NBytes, I: Integer;
  Carry, SumB: UInt32;
begin
  Result := nil;
  if BigIsZero(V) then
    Exit;
  Mag := BigAbs(V);
  BitLen := BigBitLength(Mag);
  if not V.Negative then
  begin
    NBytes := (BitLen + 7) div 8;
    SetLength(Result, NBytes);
    for I := 0 to NBytes - 1 do
      Result[I] := MagByte(Mag, I);
    if (Result[NBytes - 1] and $80) <> 0 then
      AppendByte(Result, 0);
  end
  else
  begin
    NBytes := (BitLen div 8) + 1;
    SetLength(Result, NBytes);
    for I := 0 to NBytes - 1 do
      Result[I] := MagByte(Mag, I) xor $FF;
    Carry := 1;
    for I := 0 to NBytes - 1 do
    begin
      SumB := UInt32(Result[I]) + Carry;
      Result[I] := Byte(SumB and $FF);
      Carry := SumB shr 8;
      if Carry = 0 then
        Break;
    end;
    if (NBytes > 1) and (Result[NBytes - 1] = $FF) and
      ((Result[NBytes - 2] and $80) <> 0) then
      SetLength(Result, NBytes - 1);
  end;
end;

function DecodeLong(const Data: TByteArray): TBigNum;
var
  I: Integer;
  Mag: TBigNum;
  Negative: Boolean;
begin
  if Length(Data) = 0 then
    Exit(BigZero);
  Negative := (Data[High(Data)] and $80) <> 0;
  if not Negative then
  begin
    Result := BigZero;
    for I := High(Data) downto 0 do
    begin
      Result := BigShl(Result, 8);
      Result := BigAdd(Result, BigFromUInt64(Data[I]));
    end;
    Exit;
  end;
  Mag := BigZero;
  for I := High(Data) downto 0 do
  begin
    Mag := BigShl(Mag, 8);
    Mag := BigAdd(Mag,
      BigFromUInt64(UInt64(Data[I] xor $FF)));
  end;
  Mag := BigAdd(Mag, BigFromInt64(1));
  Result := Mag;
  Result.Negative := not BigIsZero(Mag);
end;

{ ---- UTF-8 helpers for proto0 strings ---- }

function DecodeUtf8Cp(const S: string; P: Integer;
  out Len: Integer): Integer;
var
  B0, B1, B2, B3: Integer;
begin
  Len := 1;
  Result := $FFFD;
  if P > Length(S) then
    Exit;
  B0 := Ord(S[P]);
  if B0 < $80 then
  begin
    Result := B0;
    Exit;
  end;
  if (B0 >= $C0) and (B0 <= $DF) and (P + 1 <= Length(S)) then
  begin
    B1 := Ord(S[P + 1]);
    if (B1 and $C0) = $80 then
    begin
      Result := ((B0 and $1F) shl 6) or (B1 and $3F);
      Len := 2;
    end;
    Exit;
  end;
  if (B0 >= $E0) and (B0 <= $EF) and (P + 2 <= Length(S)) then
  begin
    B1 := Ord(S[P + 1]);
    B2 := Ord(S[P + 2]);
    if ((B1 and $C0) = $80) and ((B2 and $C0) = $80) then
    begin
      Result := ((B0 and $0F) shl 12) or
        ((B1 and $3F) shl 6) or (B2 and $3F);
      Len := 3;
    end;
    Exit;
  end;
  if (B0 >= $F0) and (B0 <= $F7) and (P + 3 <= Length(S)) then
  begin
    B1 := Ord(S[P + 1]);
    B2 := Ord(S[P + 2]);
    B3 := Ord(S[P + 3]);
    if ((B1 and $C0) = $80) and ((B2 and $C0) = $80) and
      ((B3 and $C0) = $80) then
    begin
      Result := ((B0 and $07) shl 18) or
        ((B1 and $3F) shl 12) or ((B2 and $3F) shl 6) or
        (B3 and $3F);
      Len := 4;
    end;
  end;
end;

function EncodeCpUtf8(CP: Integer): string;
begin
  if CP < $80 then
    Result := Char(CP)
  else if CP < $800 then
    Result := Char($C0 or (CP shr 6)) + Char($80 or (CP and $3F))
  else if CP < $10000 then
    Result := Char($E0 or (CP shr 12)) +
      Char($80 or ((CP shr 6) and $3F)) +
      Char($80 or (CP and $3F))
  else
    Result := Char($F0 or (CP shr 18)) +
      Char($80 or ((CP shr 12) and $3F)) +
      Char($80 or ((CP shr 6) and $3F)) +
      Char($80 or (CP and $3F));
end;

function HexLower(V: Integer; Digits: Integer): string;
const
  HexD: array[0..15] of Char = '0123456789abcdef';
var
  I: Integer;
begin
  Result := '';
  for I := Digits - 1 downto 0 do
    Result := Result + HexD[(V shr (I * 4)) and $F];
end;

function Proto0EscapeStr(const S: string): string;
var
  I, CP, Len: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    CP := DecodeUtf8Cp(S, I, Len);
    Inc(I, Len);
    case CP of
      92: Result := Result + '\u005c';
      0: Result := Result + '\u0000';
      10: Result := Result + '\u000a';
      13: Result := Result + '\u000d';
      26: Result := Result + '\u001a';
    else
      if CP < $100 then
        Result := Result + Char(CP)
      else if CP < $10000 then
        Result := Result + '\u' + HexLower(CP, 4)
      else
        Result := Result + '\U' + HexLower(CP, 8);
    end;
  end;
end;

function RawUnicodeEscapeDecode(const Data: TByteArray): string;
var
  I, CP, Digits, K: Integer;
  C: Char;
begin
  Result := '';
  I := 0;
  while I < Length(Data) do
  begin
    if Data[I] <> Byte('\') then
    begin
      if Data[I] < $80 then
        Result := Result + Char(Data[I])
      else
        Result := Result + EncodeCpUtf8(Data[I]);
      Inc(I);
      Continue;
    end;
    Inc(I);
    if I >= Length(Data) then
    begin
      Result := Result + '\';
      Break;
    end;
    C := Char(Data[I]);
    Inc(I);
    case C of
      'n': Result := Result + #10;
      'r': Result := Result + #13;
      't': Result := Result + #9;
      'a': Result := Result + #7;
      'b': Result := Result + #8;
      'f': Result := Result + #12;
      'v': Result := Result + #11;
      '\': Result := Result + '\';
      '''': Result := Result + '''';
      '"': Result := Result + '"';
      'x', 'u', 'U':
      begin
        if C = 'x' then
          Digits := 2
        else if C = 'u' then
          Digits := 4
        else
          Digits := 8;
        CP := 0;
        for K := 0 to Digits - 1 do
        begin
          if I >= Length(Data) then
            raise EPickleError.Create(
              'truncated unicode escape in pickle');
          C := Char(Data[I]);
          Inc(I);
          if C in ['0'..'9'] then
            CP := CP * 16 + (Ord(C) - Ord('0'))
          else if C in ['a'..'f'] then
            CP := CP * 16 + (Ord(C) - Ord('a') + 10)
          else if C in ['A'..'F'] then
            CP := CP * 16 + (Ord(C) - Ord('A') + 10)
          else
            raise EPickleError.Create(
              'invalid unicode escape in pickle');
        end;
        Result := Result + EncodeCpUtf8(CP);
      end;
    else
      if (C >= '0') and (C <= '7') then
      begin
        CP := Ord(C) - Ord('0');
        K := 1;
        while (K < 3) and (I < Length(Data)) and
          (Char(Data[I]) >= '0') and (Char(Data[I]) <= '7') do
        begin
          CP := CP * 8 + (Ord(Char(Data[I])) - Ord('0'));
          Inc(I);
          Inc(K);
        end;
        Result := Result + EncodeCpUtf8(CP);
      end
      else
        Result := Result + Char(C);
    end;
  end;
end;

function EscapeDecodeBytes(const Data: TByteArray): TByteArray;
var
  I, CP, K: Integer;
  C: Char;
begin
  Result := nil;
  I := 0;
  while I < Length(Data) do
  begin
    if Data[I] <> Byte('\') then
    begin
      AppendByte(Result, Data[I]);
      Inc(I);
      Continue;
    end;
    Inc(I);
    if I >= Length(Data) then
    begin
      AppendByte(Result, Byte('\'));
      Break;
    end;
    C := Char(Data[I]);
    Inc(I);
    case C of
      'n': AppendByte(Result, 10);
      'r': AppendByte(Result, 13);
      't': AppendByte(Result, 9);
      'a': AppendByte(Result, 7);
      'b': AppendByte(Result, 8);
      'f': AppendByte(Result, 12);
      'v': AppendByte(Result, 11);
      '\': AppendByte(Result, Byte('\'));
      '''': AppendByte(Result, Byte(''''));
      '"': AppendByte(Result, Byte('"'));
      'x':
      begin
        CP := 0;
        for K := 0 to 1 do
        begin
          if I >= Length(Data) then
            raise EPickleError.Create(
              'truncated escape in pickle STRING');
          C := Char(Data[I]);
          Inc(I);
          if C in ['0'..'9'] then
            CP := CP * 16 + (Ord(C) - Ord('0'))
          else if C in ['a'..'f'] then
            CP := CP * 16 + (Ord(C) - Ord('a') + 10)
          else if C in ['A'..'F'] then
            CP := CP * 16 + (Ord(C) - Ord('A') + 10)
          else
            raise EPickleError.Create(
              'invalid escape in pickle STRING');
        end;
        AppendByte(Result, Byte(CP and $FF));
      end;
    else
      if (C >= '0') and (C <= '7') then
      begin
        CP := Ord(C) - Ord('0');
        K := 1;
        while (K < 3) and (I < Length(Data)) and
          (Char(Data[I]) >= '0') and (Char(Data[I]) <= '7') do
        begin
          CP := CP * 8 + (Ord(Char(Data[I])) - Ord('0'));
          Inc(I);
          Inc(K);
        end;
        AppendByte(Result, Byte(CP and $FF));
      end
      else
      begin
        AppendByte(Result, Byte('\'));
        AppendByte(Result, Byte(C));
      end;
    end;
  end;
end;

function Latin1StringOf(const Data: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Data) do
    Result := Result + EncodeCpUtf8(Data[I]);
end;

function Latin1BytesOf(const S: string): TByteArray;
var
  I, CP, Len: Integer;
begin
  Result := nil;
  I := 1;
  while I <= Length(S) do
  begin
    CP := DecodeUtf8Cp(S, I, Len);
    Inc(I, Len);
    if CP > 255 then
      raise EPickleError.Create(
        'latin1 codec can''t encode character');
    AppendByte(Result, Byte(CP));
  end;
end;

function FloatFromText(const Raw: string): Double;
var
  T: string;
  Neg: Boolean;
begin
  T := Raw;
  while (Length(T) > 0) and (T[1] in [' ', #9, #10, #13]) do
    Delete(T, 1, 1);
  while (Length(T) > 0) and (T[Length(T)] in [' ', #9, #10, #13]) do
    Delete(T, Length(T), 1);
  if (LowerCase(T) = 'inf') or (LowerCase(T) = 'infinity') or
    (LowerCase(T) = '+inf') or (LowerCase(T) = '+infinity') then
    Exit(MathX.Inf);
  if (LowerCase(T) = '-inf') or
    (LowerCase(T) = '-infinity') then
    Exit(-MathX.Inf);
  if (LowerCase(T) = 'nan') or (LowerCase(T) = '+nan') or
    (LowerCase(T) = '-nan') then
    Exit(MathX.NaN);
  T := StringReplace(T, '_', '', [rfReplaceAll]);
  Neg := False;
  if (Length(T) > 0) and (T[1] = '+') then
    Delete(T, 1, 1)
  else if (Length(T) > 0) and (T[1] = '-') then
  begin
    Neg := True;
    Delete(T, 1, 1);
  end;
  if (Length(T) > 1) and (T[1] = '.') then
    T := '0' + T;
  if (Length(T) > 0) and (T[Length(T)] = '.') then
    T := T + '0';
  if Neg then
    T := '-' + T;
  try
    Result := JsonParse(T).NumberValue;
  except
    on E: Exception do
      raise EPickleError.Create(Format(
        'could not convert string to float: ''%s''', [Raw]));
  end;
end;

function IntFromText(const Raw: string;
  out V: TBigNum): Boolean;
var
  T: string;
  I: Integer;
  Negative: Boolean;
  HexMode: Boolean;
begin
  Result := False;
  V := BigZero;
  T := Raw;
  while (Length(T) > 0) and (T[1] in [' ', #9, #10, #13]) do
    Delete(T, 1, 1);
  while (Length(T) > 0) and (T[Length(T)] in [' ', #9, #10, #13]) do
    Delete(T, Length(T), 1);
  Negative := False;
  if (Length(T) > 0) and (T[1] = '-') then
  begin
    Negative := True;
    Delete(T, 1, 1);
  end
  else if (Length(T) > 0) and (T[1] = '+') then
    Delete(T, 1, 1);
  HexMode := (Length(T) >= 2) and (T[1] = '0') and
    ((T[2] = 'x') or (T[2] = 'X'));
  if HexMode then
    Delete(T, 1, 2);
  T := StringReplace(T, '_', '', [rfReplaceAll]);
  if T = '' then
    Exit;
  for I := 1 to Length(T) do
  begin
    if HexMode then
    begin
      if not (T[I] in ['0'..'9', 'a'..'f', 'A'..'F']) then
        Exit;
    end
    else if not (T[I] in ['0'..'9']) then
      Exit;
  end;
  if HexMode then
    V := BigFromStringBase(T, 16)
  else
    V := BigFromStringBase(T, 10);
  if Negative then
    V.Negative := True;
  Result := True;
end;

function PickleTupleOf(const Item: TPickleValue): TPickleValue;
begin
  Result := PickleTuple;
  PickleListAppend(Result, Item);
end;

{ ---- pickler ---- }

type
  TMemoEntry = record
    Key: string;
    Idx: Integer;
  end;

  TMemoArray = array of TMemoEntry;

  TPickler = class
  private
    FOut: TMemoryStream;
    FFrame: TMemoryStream;
    FProto: Integer;
    FBin: Boolean;
    FMemo: TMemoArray;
    FMemoCount: Integer;
    procedure WriteData(const Data: TByteArray);
    procedure WriteByte(B: Byte);
    procedure WriteText(const S: string);
    procedure CommitFrame(Force: Boolean);
    procedure StartFraming;
    procedure EndFraming;
    procedure WriteLargeBytes(const Header,
      Payload: TByteArray);
    function PutOpcode(Idx: Integer): TByteArray;
    function GetOpcode(Idx: Integer): TByteArray;
    procedure MemoizeKey(const Key: string);
    function MemoLookup(const Key: string;
      out Idx: Integer): Boolean;
    function ScalarMemoKey(const V: TPickleValue;
      out Key: string): Boolean;
    procedure SaveValue(const V: TPickleValue);
    procedure SaveLong(const V: TBigNum);
    procedure SaveFloat(V: Double);
    procedure SaveStr(const V: TPickleValue);
    procedure SaveBytes(const V: TPickleValue);
    procedure SaveByteArray(const V: TPickleValue);
    procedure SaveTuple(const V: TPickleValue);
    procedure SaveList(const V: TPickleValue);
    procedure SaveDict(const V: TPickleValue);
    procedure SaveSet(const V: TPickleValue;
      Frozen: Boolean);
    procedure BatchAppends(const Items: array of TPickleValue;
      Count: Integer);
    procedure BatchSetItems(const V: TPickleValue);
    procedure SaveGlobalFunc(const ModuleName, Name: string);
    procedure SaveReduceGlobal(const ModuleName, Name: string;
      const Args: TPickleValue;
      const ResultMemoKey: string);
    procedure SaveDateTime(const V: TPickleValue);
    procedure SaveTimedelta(const V: TPickleValue);
    procedure SaveTZ(const OffsetMicros: Int64);
    function DateTimeState(const V: TPickleValue): TByteArray;
  public
    constructor Create(Protocol: Integer);
    destructor Destroy; override;
    function Dump(const V: TPickleValue): TByteArray;
  end;

constructor TPickler.Create(Protocol: Integer);
begin
  inherited Create;
  if Protocol < 0 then
    Protocol := 5;
  if Protocol > 5 then
    raise EPickleError.Create(
      'pickle protocol must be <= 5');
  FProto := Protocol;
  FBin := Protocol >= 1;
  FOut := TMemoryStream.Create;
  FFrame := nil;
  FMemo := nil;
  FMemoCount := 0;
end;

destructor TPickler.Destroy;
begin
  if FFrame <> nil then
    FFrame.Free;
  FOut.Free;
  inherited Destroy;
end;

procedure TPickler.WriteData(const Data: TByteArray);
begin
  if Length(Data) = 0 then
    Exit;
  if FFrame <> nil then
    FFrame.Write(Data[0], Length(Data))
  else
    FOut.Write(Data[0], Length(Data));
end;

procedure TPickler.WriteByte(B: Byte);
var
  Arr: TByteArray;
begin
  SetLength(Arr, 1);
  Arr[0] := B;
  WriteData(Arr);
end;

procedure TPickler.WriteText(const S: string);
begin
  WriteData(TextBytes(S));
end;

procedure TPickler.CommitFrame(Force: Boolean);
var
  Data: TByteArray;
  Header: TByteArray;
begin
  if FFrame = nil then
    Exit;
  if (FFrame.Position >= 65536) or Force then
  begin
    SetLength(Data, FFrame.Position);
    if Length(Data) > 0 then
    begin
      FFrame.Position := 0;
      FFrame.Read(Data[0], Length(Data));
    end;
    if Length(Data) >= 4 then
    begin
      Header := nil;
      AppendByte(Header, Byte($95));
      AppendU64LE(Header, UInt64(Length(Data)));
      FOut.Write(Header[0], Length(Header));
    end;
    if Length(Data) > 0 then
      FOut.Write(Data[0], Length(Data));
    FFrame.Free;
    FFrame := TMemoryStream.Create;
  end;
end;

procedure TPickler.StartFraming;
begin
  FFrame := TMemoryStream.Create;
end;

procedure TPickler.EndFraming;
begin
  if (FFrame <> nil) and (FFrame.Position > 0) then
  begin
    CommitFrame(True);
    FFrame.Free;
    FFrame := nil;
  end;
end;

procedure TPickler.WriteLargeBytes(const Header,
  Payload: TByteArray);
begin
  if FFrame <> nil then
    CommitFrame(True);
  if Length(Header) > 0 then
    FOut.Write(Header[0], Length(Header));
  if Length(Payload) > 0 then
    FOut.Write(Payload[0], Length(Payload));
end;

function TPickler.PutOpcode(Idx: Integer): TByteArray;
begin
  Result := nil;
  if FProto >= 4 then
    AppendByte(Result, Byte($94))
  else if FBin then
  begin
    if Idx < 256 then
    begin
      AppendByte(Result, Byte($71));
      AppendU8(Result, UInt32(Idx));
    end
    else
    begin
      AppendByte(Result, Byte($72));
      AppendU32LE(Result, UInt32(Idx));
    end;
  end
  else
    AppendText(Result, 'p' + IntToStr(Idx) + #10);
end;

function TPickler.GetOpcode(Idx: Integer): TByteArray;
begin
  Result := nil;
  if FBin then
  begin
    if Idx < 256 then
    begin
      AppendByte(Result, Byte($68));
      AppendU8(Result, UInt32(Idx));
    end
    else
    begin
      AppendByte(Result, Byte($6A));
      AppendU32LE(Result, UInt32(Idx));
    end;
  end
  else
    AppendText(Result, 'g' + IntToStr(Idx) + #10);
end;

procedure TPickler.MemoizeKey(const Key: string);
var
  Idx: Integer;
begin
  Idx := FMemoCount;
  Inc(FMemoCount);
  SetLength(FMemo, Length(FMemo) + 1);
  FMemo[High(FMemo)].Key := Key;
  FMemo[High(FMemo)].Idx := Idx;
  WriteData(PutOpcode(Idx));
end;

function TPickler.MemoLookup(const Key: string;
  out Idx: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  Idx := 0;
  for I := 0 to High(FMemo) do
    if FMemo[I].Key = Key then
    begin
      Idx := FMemo[I].Idx;
      Exit(True);
    end;
end;

function TPickler.ScalarMemoKey(const V: TPickleValue;
  out Key: string): Boolean;
begin
  Result := True;
  Key := '';
  case V.Kind of
    pkStr:
      Key := 'S' + IntToStr(Length(V.StringValue)) + ':' +
        V.StringValue;
    pkBytes:
      Key := 'B' + IntToStr(Length(V.DataValue)) + ':' +
        BytesToText(V.DataValue);
    pkByteArray:
      Key := 'Y' + IntToStr(Length(V.DataValue)) + ':' +
        BytesToText(V.DataValue);
    pkDateTime:
      Key := 'T' + IntToStr(V.DTYear) + ',' +
        IntToStr(V.DTMonth) + ',' + IntToStr(V.DTDay) +
        ',' + IntToStr(V.DTHour) + ',' +
        IntToStr(V.DTMinute) + ',' + IntToStr(V.DTSecond) +
        ',' + IntToStr(V.DTMicro) + ',' +
        IntToStr(Ord(V.DTHasTZ)) + ',' +
        IntToStr(V.DTOffsetMicros);
    pkTimedelta:
      Key := 'D' + IntToStr(V.TDTotalMicros);
    pkTZOffset:
      Key := 'Z' + IntToStr(V.DTOffsetMicros);
    pkGlobal:
      Key := 'G' + V.GlobalModule + '.' + V.GlobalName;
  else
    Result := False;
  end;
  if V.Kind = pkFloat then
    Result := False;
end;

procedure TPickler.SaveLong(const V: TBigNum);
var
  Enc: TByteArray;
  MagVal, Small: Int64;
  N: Integer;
begin
  MagVal := 0;
  if BigBitLength(V) <= 32 then
    MagVal := BigToInt64(BigAbs(V));
  if FBin then
  begin
    if not V.Negative then
    begin
      if (BigBitLength(V) <= 32) and (MagVal <= $FF) then
      begin
        Enc := nil;
        AppendByte(Enc, Byte($4B));
        AppendU8(Enc, UInt32(MagVal));
        WriteData(Enc);
        Exit;
      end;
      if (BigBitLength(V) <= 32) and (MagVal <= $FFFF) then
      begin
        Enc := nil;
        AppendByte(Enc, Byte($4D));
        AppendU16LE(Enc, UInt32(MagVal));
        WriteData(Enc);
        Exit;
      end;
      if (BigBitLength(V) <= 32) and
        (MagVal <= 2147483647) then
      begin
        Enc := nil;
        AppendByte(Enc, Byte($4A));
        AppendI32LE(Enc, Int32(MagVal));
        WriteData(Enc);
        Exit;
      end;
    end
    else if (BigBitLength(V) <= 32) and
      (MagVal <= 2147483648) then
    begin
      Enc := nil;
      AppendByte(Enc, Byte($4A));
      AppendI32LE(Enc, Int32(-MagVal));
      WriteData(Enc);
      Exit;
    end;
  end;
  if FProto >= 2 then
  begin
    Enc := EncodeLong(V);
    N := Length(Enc);
    if N < 256 then
    begin
      WriteByte(Byte($8A));
      WriteByte(Byte(N));
      WriteData(Enc);
    end
    else
    begin
      Enc := nil;
      AppendByte(Enc, Byte($8B));
      AppendI32LE(Enc, Int32(N));
      AppendBytesLocal(Enc, EncodeLong(V));
      WriteData(Enc);
    end;
    Exit;
  end;
  Small := 0;
  if BigBitLength(V) <= 32 then
  begin
    if V.Negative then
      Small := -MagVal
    else
      Small := MagVal;
    if (Small >= -2147483648) and (Small <= 2147483647) then
    begin
      WriteText('I' + IntToStr(Small) + #10);
      Exit;
    end;
  end;
  WriteText('L' + BigToString(V) + 'L' + #10);
end;

procedure TPickler.SaveFloat(V: Double);
var
  Bits: UInt64;
  Enc: TByteArray;
  I: Integer;
begin
  if FBin then
  begin
    Bits := FloatBitsOf(V);
    Enc := nil;
    AppendByte(Enc, Byte($47));
    for I := 7 downto 0 do
      AppendByte(Enc, Byte((Bits shr (I * 8)) and $FF));
    WriteData(Enc);
  end
  else
    WriteText('F' + Json.PythonFloatRepr(V) + #10);
end;

procedure TPickler.SaveStr(const V: TPickleValue);
var
  Encoded: TByteArray;
  Header: TByteArray;
  Key: string;
begin
  Encoded := TextBytes(V.StringValue);
  if FBin then
  begin
    if (Length(Encoded) <= $FF) and (FProto >= 4) then
    begin
      Header := nil;
      AppendByte(Header, Byte($8C));
      AppendU8(Header, UInt32(Length(Encoded)));
      WriteData(Header);
      WriteData(Encoded);
    end
    else if Length(Encoded) >= 65536 then
    begin
      Header := nil;
      AppendByte(Header, Byte($58));
      AppendU32LE(Header, UInt32(Length(Encoded)));
      WriteLargeBytes(Header, Encoded);
    end
    else
    begin
      Header := nil;
      AppendByte(Header, Byte($58));
      AppendU32LE(Header, UInt32(Length(Encoded)));
      WriteData(Header);
      WriteData(Encoded);
    end;
  end
  else
  begin
    WriteByte(Byte($56));
    WriteText(Proto0EscapeStr(V.StringValue));
    WriteByte(10);
  end;
  ScalarMemoKey(V, Key);
  MemoizeKey(Key);
end;

procedure TPickler.SaveBytes(const V: TPickleValue);
var
  Header: TByteArray;
  Key: string;
  Arg1, Arg2, Args: TPickleValue;
begin
  if FProto < 3 then
  begin
    if Length(V.DataValue) = 0 then
    begin
      Args := PickleTuple;
      SaveReduceGlobal('builtins', 'bytes', Args, '');
    end
    else
    begin
      Arg1 := PickleStr(Latin1StringOf(V.DataValue));
      Arg2 := PickleStr('latin1');
      Args := PickleTuple;
      PickleListAppend(Args, Arg1);
      PickleListAppend(Args, Arg2);
      ScalarMemoKey(V, Key);
      SaveReduceGlobal('_codecs', 'encode', Args, Key);
    end;
    Exit;
  end;
  if Length(V.DataValue) <= $FF then
  begin
    Header := nil;
    AppendByte(Header, Byte($43));
    AppendU8(Header, UInt32(Length(V.DataValue)));
    WriteData(Header);
    WriteData(V.DataValue);
  end
  else if Length(V.DataValue) >= 65536 then
  begin
    Header := nil;
    AppendByte(Header, Byte($42));
    AppendU32LE(Header, UInt32(Length(V.DataValue)));
    WriteLargeBytes(Header, V.DataValue);
  end
  else
  begin
    Header := nil;
    AppendByte(Header, Byte($42));
    AppendU32LE(Header, UInt32(Length(V.DataValue)));
    WriteData(Header);
    WriteData(V.DataValue);
  end;
  ScalarMemoKey(V, Key);
  MemoizeKey(Key);
end;

procedure TPickler.SaveByteArray(const V: TPickleValue);
var
  Header: TByteArray;
  Key: string;
  Args: TPickleValue;
begin
  if FProto < 5 then
  begin
    Args := PickleTuple;
    if Length(V.DataValue) > 0 then
      PickleListAppend(Args,
        PickleBytes(V.DataValue));
    ScalarMemoKey(V, Key);
    SaveReduceGlobal('builtins', 'bytearray', Args, Key);
    Exit;
  end;
  Header := nil;
  AppendByte(Header, Byte($96));
  AppendU64LE(Header, UInt64(Length(V.DataValue)));
  if Length(V.DataValue) >= 65536 then
    WriteLargeBytes(Header, V.DataValue)
  else
  begin
    WriteData(Header);
    WriteData(V.DataValue);
  end;
  ScalarMemoKey(V, Key);
  MemoizeKey(Key);
end;

procedure TPickler.SaveTuple(const V: TPickleValue);
var
  I: Integer;
  Key: string;
begin
  if Length(V.Items) = 0 then
  begin
    if FBin then
      WriteByte(Byte($29))
    else
    begin
      WriteByte(Byte($28));
      WriteByte(Byte($74));
    end;
    Exit;
  end;
  if (Length(V.Items) <= 3) and (FProto >= 2) then
  begin
    for I := 0 to High(V.Items) do
      SaveValue(V.Items[I]);
    WriteByte(Byte($84 + Length(V.Items)));
    Key := 'C' + IntToStr(FMemoCount);
    MemoizeKey(Key);
    Exit;
  end;
  WriteByte(Byte($28));
  for I := 0 to High(V.Items) do
    SaveValue(V.Items[I]);
  WriteByte(Byte($74));
  Key := 'C' + IntToStr(FMemoCount);
  MemoizeKey(Key);
end;

procedure TPickler.BatchAppends(
  const Items: array of TPickleValue; Count: Integer);
var
  I, J, BatchEnd, N: Integer;
begin
  if not FBin then
  begin
    for I := 0 to Count - 1 do
    begin
      SaveValue(Items[I]);
      WriteByte(Byte($61));
    end;
    Exit;
  end;
  I := 0;
  while I < Count do
  begin
    BatchEnd := I + 1000;
    if BatchEnd > Count then
      BatchEnd := Count;
    N := BatchEnd - I;
    if N > 1 then
    begin
      WriteByte(Byte($28));
      for J := I to BatchEnd - 1 do
        SaveValue(Items[J]);
      WriteByte(Byte($65));
    end
    else if N = 1 then
    begin
      SaveValue(Items[I]);
      WriteByte(Byte($61));
    end;
    I := BatchEnd;
    if N < 1000 then
      Break;
  end;
end;

procedure TPickler.SaveList(const V: TPickleValue);
var
  Key: string;
begin
  if FBin then
    WriteByte(Byte($5D))
  else
  begin
    WriteByte(Byte($28));
    WriteByte(Byte($6C));
  end;
  Key := 'C' + IntToStr(FMemoCount);
  MemoizeKey(Key);
  BatchAppends(V.Items, Length(V.Items));
end;

procedure TPickler.BatchSetItems(const V: TPickleValue);
var
  I, J, BatchEnd, N: Integer;
begin
  if not FBin then
  begin
    for I := 0 to High(V.Keys) do
    begin
      SaveValue(V.Keys[I]);
      SaveValue(V.DictValues[I]);
      WriteByte(Byte($73));
    end;
    Exit;
  end;
  I := 0;
  while I < Length(V.Keys) do
  begin
    BatchEnd := I + 1000;
    if BatchEnd > Length(V.Keys) then
      BatchEnd := Length(V.Keys);
    N := BatchEnd - I;
    if N > 1 then
    begin
      WriteByte(Byte($28));
      for J := I to BatchEnd - 1 do
      begin
        SaveValue(V.Keys[J]);
        SaveValue(V.DictValues[J]);
      end;
      WriteByte(Byte($75));
    end
    else if N = 1 then
    begin
      SaveValue(V.Keys[I]);
      SaveValue(V.DictValues[I]);
      WriteByte(Byte($73));
    end;
    I := BatchEnd;
    if N < 1000 then
      Break;
  end;
end;

procedure TPickler.SaveDict(const V: TPickleValue);
var
  Key: string;
begin
  if FBin then
    WriteByte(Byte($7D))
  else
  begin
    WriteByte(Byte($28));
    WriteByte(Byte($64));
  end;
  Key := 'C' + IntToStr(FMemoCount);
  MemoizeKey(Key);
  BatchSetItems(V);
end;

procedure TPickler.SaveSet(const V: TPickleValue;
  Frozen: Boolean);
var
  I, J, BatchEnd, N: Integer;
  Key: string;
  ListArg, Args: TPickleValue;
begin
  if FProto < 4 then
  begin
    ListArg := PickleList;
    ListArg.Items := Copy(V.Items);
    Args := PickleTupleOf(ListArg);
    Key := 'C' + IntToStr(FMemoCount);
    if Frozen then
      SaveReduceGlobal('builtins', 'frozenset', Args, Key)
    else
      SaveReduceGlobal('builtins', 'set', Args, Key);
    Exit;
  end;
  if Frozen then
  begin
    WriteByte(Byte($28));
    for I := 0 to High(V.Items) do
      SaveValue(V.Items[I]);
    WriteByte(Byte($91));
    Key := 'C' + IntToStr(FMemoCount);
    MemoizeKey(Key);
    Exit;
  end;
  WriteByte(Byte($8F));
  Key := 'C' + IntToStr(FMemoCount);
  MemoizeKey(Key);
  I := 0;
  while I < Length(V.Items) do
  begin
    BatchEnd := I + 1000;
    if BatchEnd > Length(V.Items) then
      BatchEnd := Length(V.Items);
    N := BatchEnd - I;
    if N > 0 then
    begin
      WriteByte(Byte($28));
      for J := I to BatchEnd - 1 do
        SaveValue(V.Items[J]);
      WriteByte(Byte($90));
    end;
    I := BatchEnd;
    if N < 1000 then
      Break;
  end;
end;

procedure TPickler.SaveGlobalFunc(const ModuleName,
  Name: string);
var
  Key, ModKey, NameKey: string;
  Idx: Integer;
  ModVal, NameVal: TPickleValue;
  Encoded: TByteArray;
  Header: TByteArray;
begin
  Key := 'G' + ModuleName + '.' + Name;
  if MemoLookup(Key, Idx) then
  begin
    WriteData(GetOpcode(Idx));
    Exit;
  end;
  if FProto >= 4 then
  begin
    { CPython memoizes module/name strings by identity:
      the module string (a sys.modules key) dedups across
      globals of the same module, while the name string is
      a distinct object even when equal to the module. }
    ModKey := 'M' + ModuleName;
    if MemoLookup(ModKey, Idx) then
      WriteData(GetOpcode(Idx))
    else
    begin
      ModVal := PickleStr(ModuleName);
      Encoded := TextBytes(ModVal.StringValue);
      Header := nil;
      if Length(Encoded) <= $FF then
      begin
        AppendByte(Header, Byte($8C));
        AppendU8(Header, UInt32(Length(Encoded)));
      end
      else
      begin
        AppendByte(Header, Byte($58));
        AppendU32LE(Header, UInt32(Length(Encoded)));
      end;
      WriteData(Header);
      WriteData(Encoded);
      MemoizeKey(ModKey);
    end;
    NameKey := 'N' + ModuleName + '.' + Name;
    if MemoLookup(NameKey, Idx) then
      WriteData(GetOpcode(Idx))
    else
    begin
      NameVal := PickleStr(Name);
      Encoded := TextBytes(NameVal.StringValue);
      Header := nil;
      if Length(Encoded) <= $FF then
      begin
        AppendByte(Header, Byte($8C));
        AppendU8(Header, UInt32(Length(Encoded)));
      end
      else
      begin
        AppendByte(Header, Byte($58));
        AppendU32LE(Header, UInt32(Length(Encoded)));
      end;
      WriteData(Header);
      WriteData(Encoded);
      MemoizeKey(NameKey);
    end;
    WriteByte(Byte($93));
  end
  else
  begin
    WriteByte(Byte($63));
    if (ModuleName = 'builtins') and (FProto < 3) then
      WriteText('__builtin__' + #10 + Name + #10)
    else
      WriteText(ModuleName + #10 + Name + #10);
  end;
  MemoizeKey(Key);
end;

procedure TPickler.SaveReduceGlobal(const ModuleName,
  Name: string; const Args: TPickleValue;
  const ResultMemoKey: string);
begin
  SaveGlobalFunc(ModuleName, Name);
  SaveValue(Args);
  WriteByte(Byte($52));
  if ResultMemoKey <> '' then
    MemoizeKey(ResultMemoKey)
  else
    MemoizeKey('C' + IntToStr(FMemoCount));
end;

function TPickler.DateTimeState(
  const V: TPickleValue): TByteArray;
begin
  Result := nil;
  AppendByte(Result, Byte((V.DTYear shr 8) and $FF));
  AppendByte(Result, Byte(V.DTYear and $FF));
  AppendByte(Result, Byte(V.DTMonth));
  AppendByte(Result, Byte(V.DTDay));
  AppendByte(Result, Byte(V.DTHour));
  AppendByte(Result, Byte(V.DTMinute));
  AppendByte(Result, Byte(V.DTSecond));
  AppendByte(Result, Byte((V.DTMicro shr 16) and $FF));
  AppendByte(Result, Byte((V.DTMicro shr 8) and $FF));
  AppendByte(Result, Byte(V.DTMicro and $FF));
end;

procedure TPickler.SaveTimedelta(const V: TPickleValue);
var
  Args: TPickleValue;
  D2, S2, U2: Int64;
  Key: string;
begin
  NormalizeTimedeltaMicros(V.TDTotalMicros, D2, S2, U2);
  Args := PickleTuple;
  PickleListAppend(Args, PickleInt(D2));
  PickleListAppend(Args, PickleInt(S2));
  PickleListAppend(Args, PickleInt(U2));
  ScalarMemoKey(V, Key);
  SaveReduceGlobal('datetime', 'timedelta', Args, Key);
end;

procedure TPickler.SaveTZ(const OffsetMicros: Int64);
var
  TD, Args: TPickleValue;
begin
  TD := BlankPickle;
  TD.Kind := pkTimedelta;
  TD.TDTotalMicros := OffsetMicros;
  Args := PickleTupleOf(TD);
  SaveReduceGlobal('datetime', 'timezone', Args,
    'Z' + IntToStr(OffsetMicros));
end;

procedure TPickler.SaveDateTime(const V: TPickleValue);
var
  State: TByteArray;
  StateVal, Args, ArgTZ: TPickleValue;
  Key: string;
begin
  ScalarMemoKey(V, Key);
  State := DateTimeState(V);
  StateVal := PickleBytes(State);
  Args := PickleTuple;
  PickleListAppend(Args, StateVal);
  if V.DTHasTZ then
  begin
    ArgTZ := BlankPickle;
    ArgTZ.Kind := pkTZOffset;
    ArgTZ.DTOffsetMicros := V.DTOffsetMicros;
    PickleListAppend(Args, ArgTZ);
  end;
  SaveReduceGlobal('datetime', 'datetime', Args, Key);
end;

procedure TPickler.SaveValue(const V: TPickleValue);
var
  Key: string;
  Idx: Integer;
begin
  CommitFrame(False);
  if ScalarMemoKey(V, Key) then
  begin
    if MemoLookup(Key, Idx) then
    begin
      WriteData(GetOpcode(Idx));
      Exit;
    end;
  end;
  case V.Kind of
    pkNone: WriteByte(Byte($4E));
    pkBool:
      if FProto >= 2 then
      begin
        if V.BoolValue then
          WriteByte(Byte($88))
        else
          WriteByte(Byte($89));
      end
      else if V.BoolValue then
        WriteText('I01' + #10)
      else
        WriteText('I00' + #10);
    pkInt: SaveLong(V.IntValue);
    pkFloat: SaveFloat(V.FloatValue);
    pkStr: SaveStr(V);
    pkBytes: SaveBytes(V);
    pkByteArray: SaveByteArray(V);
    pkList: SaveList(V);
    pkTuple: SaveTuple(V);
    pkDict: SaveDict(V);
    pkSet: SaveSet(V, False);
    pkFrozenSet: SaveSet(V, True);
    pkDateTime: SaveDateTime(V);
    pkTimedelta: SaveTimedelta(V);
    pkTZOffset: SaveTZ(V.DTOffsetMicros);
    pkGlobal: SaveGlobalFunc(V.GlobalModule, V.GlobalName);
  else
    raise EPickleError.Create('unsupported pickle value kind');
  end;
end;

function TPickler.Dump(const V: TPickleValue): TByteArray;
begin
  Result := nil;
  if FProto >= 2 then
  begin
    WriteByte(Byte($80));
    WriteByte(Byte(FProto));
  end;
  if FProto >= 4 then
    StartFraming;
  SaveValue(V);
  WriteByte(Byte($2E));
  if FProto >= 4 then
    EndFraming;
  FOut.Position := 0;
  SetLength(Result, FOut.Size);
  if FOut.Size > 0 then
    FOut.Read(Result[0], FOut.Size);
end;

function PickleDumps(const V: TPickleValue;
  Protocol: Integer): TByteArray;
var
  P: TPickler;
begin
  P := TPickler.Create(Protocol);
  try
    Result := P.Dump(V);
  finally
    P.Free;
  end;
end;

{ ---- unpickler ---- }

type
  EPickleStop = class(Exception)
  private
    FValue: TPickleValue;
  public
    constructor Create(const V: TPickleValue);
    property Value: TPickleValue read FValue;
  end;

constructor EPickleStop.Create(const V: TPickleValue);
begin
  inherited Create('stop');
  FValue := V;
end;

function PyReprText(const S: string): string;
begin
  Result := '''' + S + '''';
end;

type
  TStackArray = array of TPickleValue;
  TMetaArray = array of TStackArray;
  TIdArray = array of Int64;
  TMetaIdArray = array of TIdArray;

  TUnpickler = class
  private
    FData: TByteArray;
    FPos: Int64;
    FFrameEnd: Int64;
    FProto: Integer;
    FStack: TStackArray;
    FStackIds: TIdArray;
    FMeta: TMetaArray;
    FMetaIds: TMetaIdArray;
    FMemoKeys: array of Int64;
    FMemoVals: TStackArray;
    FMemoNodeIds: TIdArray;
    FNextId: Int64;
    function ReadRaw(N: Integer): TByteArray;
    function ReadBytes(N: Int64): TByteArray;
    function ReadByte: Integer;
    function ReadLineRaw: TByteArray;
    procedure Push(const V: TPickleValue;
      NodeId: Int64 = 0);
    function Pop: TPickleValue;
    function PopMark: TStackArray;
    procedure MemoPut(Idx: Int64; const V: TPickleValue;
      NodeId: Int64 = 0);
    function MemoGet(Idx: Int64): TPickleValue;
    function MemoGetWithId(Idx: Int64;
      out NodeId: Int64): TPickleValue;
    function NewNodeId: Int64;
    procedure SyncMemoForSlot(StackIndex: Integer);
    function MemoCount: Integer;
    function LoadNext: Boolean;
    procedure DoReduce;
    function DecodeDateState(const Data: TByteArray;
      out V: TPickleValue): Boolean;
  public
    constructor Create(const Data: TByteArray);
    function Load: TPickleValue;
  end;

constructor TUnpickler.Create(const Data: TByteArray);
begin
  inherited Create;
  FData := Data;
  FPos := 0;
  FFrameEnd := -1;
  FProto := 0;
  FStack := nil;
  FStackIds := nil;
  FMeta := nil;
  FMetaIds := nil;
  FMemoKeys := nil;
  FMemoVals := nil;
  FMemoNodeIds := nil;
  FNextId := 1;
end;

function TUnpickler.ReadRaw(N: Integer): TByteArray;
begin
  Result := nil;
  if (N < 0) or (FPos + N > Length(FData)) then
    raise EPickleError.Create('Ran out of input');
  SetLength(Result, N);
  if N > 0 then
    Move(FData[FPos], Result[0], N);
  FPos := FPos + N;
end;

function TUnpickler.ReadBytes(N: Int64): TByteArray;
begin
  if N < 0 then
    raise EPickleError.Create('negative count');
  if FFrameEnd >= 0 then
  begin
    if FPos >= FFrameEnd then
    begin
      FFrameEnd := -1;
      Exit(ReadRaw(Integer(N)));
    end;
    if FPos + N > FFrameEnd then
      raise EPickleError.Create(
        'pickle exhausted before end of frame');
  end;
  Exit(ReadRaw(Integer(N)));
end;

function TUnpickler.ReadByte: Integer;
var
  B: TByteArray;
begin
  B := ReadBytes(1);
  Result := B[0];
end;

function TUnpickler.ReadLineRaw: TByteArray;
var
  Start, I, Limit: Int64;
begin
  Result := nil;
  if FFrameEnd >= 0 then
  begin
    if FPos >= FFrameEnd then
    begin
      FFrameEnd := -1;
    end
    else
    begin
      Limit := FFrameEnd;
      if Limit > Length(FData) then
        Limit := Length(FData);
      Start := FPos;
      I := Start;
      while (I < Limit) and (FData[I] <> 10) do
        Inc(I);
      if I >= Limit then
      begin
        if FFrameEnd > Length(FData) then
          raise EPickleError.Create('Ran out of input');
        raise EPickleError.Create(
          'pickle exhausted before end of frame');
      end;
      SetLength(Result, Integer(I - Start + 1));
      Move(FData[Start], Result[0], Integer(I - Start + 1));
      FPos := I + 1;
      Exit;
    end;
  end;
  if FPos >= Length(FData) then
    raise EPickleError.Create('Ran out of input');
  Start := FPos;
  I := Start;
  while (I < Length(FData)) and (FData[I] <> 10) do
    Inc(I);
  if I < Length(FData) then
    Inc(I);
  SetLength(Result, Integer(I - Start));
  Move(FData[Start], Result[0], Integer(I - Start));
  FPos := I;
end;

procedure TUnpickler.Push(const V: TPickleValue;
  NodeId: Int64);
begin
  SetLength(FStack, Length(FStack) + 1);
  SetLength(FStackIds, Length(FStackIds) + 1);
  FStack[High(FStack)] := V;
  FStackIds[High(FStackIds)] := NodeId;
end;

function TUnpickler.NewNodeId: Int64;
begin
  Result := FNextId;
  Inc(FNextId);
end;

procedure TUnpickler.SyncMemoForSlot(StackIndex: Integer);
var
  NodeId: Int64;
  I: Integer;
begin
  if (StackIndex < 0) or (StackIndex > High(FStackIds)) then
    Exit;
  NodeId := FStackIds[StackIndex];
  if NodeId = 0 then
    Exit;
  for I := 0 to High(FMemoNodeIds) do
    if FMemoNodeIds[I] = NodeId then
      FMemoVals[I] := FStack[StackIndex];
end;

function TUnpickler.Pop: TPickleValue;
begin
  if Length(FStack) = 0 then
    raise EPickleError.Create('stack underflow in pickle');
  Result := FStack[High(FStack)];
  SetLength(FStack, Length(FStack) - 1);
  SetLength(FStackIds, Length(FStackIds) - 1);
end;

function TUnpickler.PopMark: TStackArray;
begin
  if Length(FMeta) = 0 then
    raise EPickleError.Create('mark not found in pickle');
  Result := FStack;
  FStack := FMeta[High(FMeta)];
  FStackIds := FMetaIds[High(FMetaIds)];
  SetLength(FMeta, Length(FMeta) - 1);
  SetLength(FMetaIds, Length(FMetaIds) - 1);
end;

procedure TUnpickler.MemoPut(Idx: Int64;
  const V: TPickleValue; NodeId: Int64);
var
  I: Integer;
begin
  for I := 0 to High(FMemoKeys) do
    if FMemoKeys[I] = Idx then
    begin
      FMemoVals[I] := V;
      FMemoNodeIds[I] := NodeId;
      Exit;
    end;
  SetLength(FMemoKeys, Length(FMemoKeys) + 1);
  SetLength(FMemoVals, Length(FMemoVals) + 1);
  SetLength(FMemoNodeIds, Length(FMemoNodeIds) + 1);
  FMemoKeys[High(FMemoKeys)] := Idx;
  FMemoVals[High(FMemoVals)] := V;
  FMemoNodeIds[High(FMemoNodeIds)] := NodeId;
end;

function TUnpickler.MemoGetWithId(Idx: Int64;
  out NodeId: Int64): TPickleValue;
var
  I: Integer;
begin
  Result := BlankPickle;
  NodeId := 0;
  for I := 0 to High(FMemoKeys) do
    if FMemoKeys[I] = Idx then
    begin
      NodeId := FMemoNodeIds[I];
      Exit(FMemoVals[I]);
    end;
  raise EPickleError.Create(Format(
    'Memo value not found at index %d', [Idx]));
end;

function TUnpickler.MemoGet(Idx: Int64): TPickleValue;
var
  I: Integer;
begin
  Result := BlankPickle;
  for I := 0 to High(FMemoKeys) do
    if FMemoKeys[I] = Idx then
      Exit(FMemoVals[I]);
  raise EPickleError.Create(Format(
    'Memo value not found at index %d', [Idx]));
end;

function TUnpickler.MemoCount: Integer;
begin
  Result := Length(FMemoKeys);
end;

function TUnpickler.DecodeDateState(const Data: TByteArray;
  out V: TPickleValue): Boolean;
begin
  Result := False;
  V := BlankPickle;
  if Length(Data) <> 10 then
    Exit;
  V.Kind := pkDateTime;
  V.DTYear := (Integer(Data[0]) shl 8) or Data[1];
  V.DTMonth := Data[2];
  V.DTDay := Data[3];
  V.DTHour := Data[4];
  V.DTMinute := Data[5];
  V.DTSecond := Data[6];
  V.DTMicro := (Integer(Data[7]) shl 16) or
    (Integer(Data[8]) shl 8) or Data[9];
  V.DTHasTZ := False;
  V.DTOffsetMicros := 0;
  Result := True;
end;

procedure TUnpickler.DoReduce;
var
  Args, Func, Arg0: TPickleValue;
  Key: string;
  Days, Secs, Micros: Int64;
  Total: Int64;
  BData: TByteArray;
  I, J2: Integer;
  Dup: Boolean;
begin
  Args := Pop;
  if Length(FStack) = 0 then
    raise EPickleError.Create('stack underflow in pickle');
  Func := FStack[High(FStack)];
  if Func.Kind <> pkGlobal then
    raise EPickleError.Create(
      'REDUCE supports only known globals in this port');
  Key := Func.GlobalModule + '.' + Func.GlobalName;
  if Key = '_codecs.encode' then
  begin
    if (Args.Kind <> pkTuple) or (Length(Args.Items) <> 2) then
      raise EPickleError.Create('invalid _codecs.encode arguments');
    if Args.Items[1].StringValue <> 'latin1' then
      raise EPickleError.Create(
        'unsupported _codecs.encode encoding');
    FStack[High(FStack)] :=
      PickleBytes(Latin1BytesOf(Args.Items[0].StringValue));
    Exit;
  end;
  if Key = 'builtins.bytes' then
  begin
    if Length(Args.Items) = 0 then
      FStack[High(FStack)] := PickleBytes(nil)
    else if Args.Items[0].Kind = pkBytes then
      FStack[High(FStack)] :=
        PickleBytes(Args.Items[0].DataValue)
    else if Args.Items[0].Kind = pkByteArray then
      FStack[High(FStack)] :=
        PickleBytes(Args.Items[0].DataValue)
    else if Args.Items[0].Kind = pkInt then
    begin
      Total := BigToInt64(Args.Items[0].IntValue);
      if Total < 0 then
        raise EPickleError.Create('negative count');
      SetLength(FStack[High(FStack)].DataValue,
        Integer(Total));
      if Total > 0 then
        FillChar(FStack[High(FStack)].DataValue[0],
          Integer(Total), 0);
      FStack[High(FStack)].Kind := pkBytes;
    end
    else
      raise EPickleError.Create(
        'unsupported bytes() argument in pickle');
    Exit;
  end;
  if Key = 'builtins.bytearray' then
  begin
    if Length(Args.Items) = 0 then
      FStack[High(FStack)] := PickleByteArray(nil)
    else if Args.Items[0].Kind = pkBytes then
      FStack[High(FStack)] :=
        PickleByteArray(Args.Items[0].DataValue)
    else if Args.Items[0].Kind = pkByteArray then
      FStack[High(FStack)] :=
        PickleByteArray(Args.Items[0].DataValue)
    else
      raise EPickleError.Create(
        'unsupported bytearray() argument in pickle');
    Exit;
  end;
  if (Key = 'builtins.set') or (Key = 'builtins.frozenset') then
  begin
    Arg0 := BlankPickle;
    Arg0.Kind := pkList;
    if Length(Args.Items) > 0 then
    begin
      if (Args.Items[0].Kind <> pkList) and
        (Args.Items[0].Kind <> pkTuple) then
        raise EPickleError.Create(
          'unsupported set() argument in pickle');
      Arg0.Items := Copy(Args.Items[0].Items);
    end;
    if Key = 'builtins.set' then
      Arg0.Kind := pkSet
    else
      Arg0.Kind := pkFrozenSet;
    for I := High(Arg0.Items) downto 1 do
    begin
      Dup := False;
      for J2 := 0 to I - 1 do
        if PickleEqual(Arg0.Items[I], Arg0.Items[J2]) then
          Dup := True;
      if Dup then
      begin
        if I < High(Arg0.Items) then
          Move(Arg0.Items[I + 1], Arg0.Items[I],
            (Length(Arg0.Items) - I - 1) *
            SizeOf(TPickleValue));
        SetLength(Arg0.Items, Length(Arg0.Items) - 1);
      end;
    end;
    FStack[High(FStack)] := Arg0;
    Exit;
  end;
  if Key = 'builtins.getattr' then
  begin
    if (Length(Args.Items) <> 2) or
      (Args.Items[0].Kind <> pkGlobal) or
      (Args.Items[1].Kind <> pkStr) then
      raise EPickleError.Create(
        'unsupported getattr() in pickle');
    FStack[High(FStack)] := PickleGlobal(
      Args.Items[0].GlobalModule,
      Args.Items[0].GlobalName + '.' +
      Args.Items[1].StringValue);
    Exit;
  end;
  if Key = 'datetime.timedelta' then
  begin
    if Length(Args.Items) <> 3 then
      raise EPickleError.Create(
        'invalid timedelta() arguments in pickle');
    Days := BigToInt64(Args.Items[0].IntValue);
    Secs := BigToInt64(Args.Items[1].IntValue);
    Micros := BigToInt64(Args.Items[2].IntValue);
    FStack[High(FStack)] :=
      PickleTimedelta(Days, Secs, Micros);
    Exit;
  end;
  if Key = 'datetime.timezone' then
  begin
    if (Length(Args.Items) < 1) or
      (Args.Items[0].Kind <> pkTimedelta) then
      raise EPickleError.Create(
        'invalid timezone() arguments in pickle');
    Total := Args.Items[0].TDTotalMicros;
    if (Total <= -86400000000) or (Total >= 86400000000) then
      raise EPickleError.Create(
        'UTC offset must be between -timedelta(hours=24) ' +
        'and timedelta(hours=24)');
    Arg0 := BlankPickle;
    Arg0.Kind := pkTZOffset;
    Arg0.DTOffsetMicros := Total;
    FStack[High(FStack)] := Arg0;
    Exit;
  end;
  if Key = 'datetime.datetime' then
  begin
    if Length(Args.Items) = 0 then
      raise EPickleError.Create(
        'invalid datetime() arguments in pickle');
    BData := Args.Items[0].DataValue;
    if not DecodeDateState(BData, Arg0) then
      raise EPickleError.Create(
        'invalid datetime state in pickle');
    if Length(Args.Items) >= 2 then
    begin
      if Args.Items[1].Kind <> pkTZOffset then
        raise EPickleError.Create(
          'unsupported tzinfo in datetime pickle');
      Arg0.DTHasTZ := True;
      Arg0.DTOffsetMicros :=
        Args.Items[1].DTOffsetMicros;
    end;
    FStack[High(FStack)] := Arg0;
    Exit;
  end;
  raise EPickleError.Create(Format(
    'unsupported REDUCE for global %s', [Key]));
end;

function TUnpickler.LoadNext: Boolean;
var
  Op, N: Integer;
  Data, Line: TByteArray;
  V, KeyVal: TPickleValue;
  Items: TStackArray;
  I, J: Int64;
  Text: string;
  BigV: TBigNum;
  Bits: UInt64;
  FrameSize: UInt64;
  Found: Boolean;
  MemoNodeTmp: Int64;
begin
  Result := True;
  Op := ReadByte;
  case Op of
    Ord('.'):
    begin
      V := Pop;
      raise EPickleStop.Create(V);
    end;
    Ord('('):
    begin
      SetLength(FMeta, Length(FMeta) + 1);
      SetLength(FMetaIds, Length(FMetaIds) + 1);
      FMeta[High(FMeta)] := FStack;
      FMetaIds[High(FMetaIds)] := FStackIds;
      FStack := nil;
      FStackIds := nil;
    end;
    Ord('0'):
    begin
      if Length(FStack) > 0 then
        Pop
      else
        PopMark;
    end;
    Ord('1'): PopMark;
    Ord('2'): Push(FStack[High(FStack)],
      FStackIds[High(FStackIds)]);
    Ord('N'): Push(PickleNone);
    Ord($88): Push(PickleBool(True));
    Ord($89): Push(PickleBool(False));
    Ord('I'):
    begin
      Line := ReadLineRaw;
      Text := BytesToText(Line);
      if Text = '01' + #10 then
        Push(PickleBool(True))
      else if Text = '00' + #10 then
        Push(PickleBool(False))
      else if IntFromText(Text, BigV) then
        Push(PickleBigInt(BigV))
      else
        raise EPickleError.Create(Format(
          'invalid literal for int() with base 10: %s',
          [PyReprText(Text)]));
    end;
    Ord('J'):
    begin
      Data := ReadBytes(4);
      Push(PickleInt(Int64(Int32(
        UInt32(Data[0]) or (UInt32(Data[1]) shl 8) or
        (UInt32(Data[2]) shl 16) or
        (UInt32(Data[3]) shl 24)))));
    end;
    Ord('K'): Push(PickleInt(ReadByte));
    Ord('M'):
    begin
      Data := ReadBytes(2);
      Push(PickleInt(Data[0] or (Data[1] shl 8)));
    end;
    Ord('L'):
    begin
      Line := ReadLineRaw;
      Text := BytesToText(Copy(Line, 0, Length(Line) - 1));
      if (Length(Text) > 0) and (Text[Length(Text)] = 'L') then
        Delete(Text, Length(Text), 1);
      if not IntFromText(Text, BigV) then
        raise EPickleError.Create(
          'invalid literal for int() with base 10');
      Push(PickleBigInt(BigV));
    end;
    Ord($8A):
    begin
      N := ReadByte;
      Push(PickleBigInt(DecodeLong(ReadBytes(N))));
    end;
    Ord($8B):
    begin
      Data := ReadBytes(4);
      N := Int32(UInt32(Data[0]) or (UInt32(Data[1]) shl 8) or
        (UInt32(Data[2]) shl 16) or
        (UInt32(Data[3]) shl 24));
      if N < 0 then
        raise EPickleError.Create(
          'LONG pickle has negative byte count');
      Push(PickleBigInt(DecodeLong(ReadBytes(N))));
    end;
    Ord('F'):
    begin
      Line := ReadLineRaw;
      Text := BytesToText(Copy(Line, 0, Length(Line) - 1));
      Push(PickleFloat(FloatFromText(Text)));
    end;
    Ord('G'):
    begin
      Data := ReadBytes(8);
      Bits := 0;
      for I := 0 to 7 do
        Bits := (Bits shl 8) or Data[I];
      Push(PickleFloat(DoubleOfBits(Bits)));
    end;
    Ord('S'):
    begin
      Line := ReadLineRaw;
      if Length(Line) < 3 then
        raise EPickleError.Create(
          'the STRING opcode argument must be quoted');
      Data := Copy(Line, 0, Length(Line) - 1);
      if (Length(Data) < 2) or (Data[0] <> Data[High(Data)]) or
        ((Data[0] <> Byte('"')) and (Data[0] <> Byte(''''))) then
        raise EPickleError.Create(
          'the STRING opcode argument must be quoted');
      Data := Copy(Data, 1, Length(Data) - 2);
      Data := EscapeDecodeBytes(Data);
      for I := 0 to High(Data) do
        if Data[I] >= $80 then
          raise EPickleError.Create(Format(
            '''ascii'' codec can''t decode byte 0x%s in ' +
            'position %d: ordinal not in range(128)',
            [HexLower(Data[I], 2), I]));
      Push(PickleStr(BytesToText(Data)));
    end;
    Ord('T'):
    begin
      Data := ReadBytes(4);
      N := Int32(UInt32(Data[0]) or (UInt32(Data[1]) shl 8) or
        (UInt32(Data[2]) shl 16) or
        (UInt32(Data[3]) shl 24));
      if N < 0 then
        raise EPickleError.Create(
          'BINSTRING pickle has negative byte count');
      Data := ReadBytes(N);
      for I := 0 to High(Data) do
        if Data[I] >= $80 then
          raise EPickleError.Create(
            'ordinal not in range(128)');
      Push(PickleStr(BytesToText(Data)));
    end;
    Ord('U'):
    begin
      N := ReadByte;
      Data := ReadBytes(N);
      for I := 0 to High(Data) do
        if Data[I] >= $80 then
          raise EPickleError.Create(
            'ordinal not in range(128)');
      Push(PickleStr(BytesToText(Data)));
    end;
    Ord('V'):
    begin
      Line := ReadLineRaw;
      Data := Copy(Line, 0, Length(Line) - 1);
      Push(PickleStr(RawUnicodeEscapeDecode(Data)));
    end;
    Ord('X'):
    begin
      Data := ReadBytes(4);
      N := UInt32(Data[0]) or (UInt32(Data[1]) shl 8) or
        (UInt32(Data[2]) shl 16) or
        (UInt32(Data[3]) shl 24);
      Push(PickleStr(BytesToText(ReadBytes(N))));
    end;
    Ord($8C):
    begin
      N := ReadByte;
      Push(PickleStr(BytesToText(ReadBytes(N))));
    end;
    Ord($8D):
    begin
      Data := ReadBytes(8);
      Bits := 0;
      for I := 0 to 7 do
        Bits := Bits or (UInt64(Data[I]) shl (I * 8));
      if Bits > UInt64(Length(FData)) then
        raise EPickleError.Create('Ran out of input');
      Push(PickleStr(BytesToText(ReadBytes(Integer(Bits)))));
    end;
    Ord('B'):
    begin
      Data := ReadBytes(4);
      N := UInt32(Data[0]) or (UInt32(Data[1]) shl 8) or
        (UInt32(Data[2]) shl 16) or
        (UInt32(Data[3]) shl 24);
      Push(PickleBytes(ReadBytes(N)));
    end;
    Ord('C'):
    begin
      N := ReadByte;
      Push(PickleBytes(ReadBytes(N)));
    end;
    Ord($8E):
    begin
      Data := ReadBytes(8);
      Bits := 0;
      for I := 0 to 7 do
        Bits := Bits or (UInt64(Data[I]) shl (I * 8));
      Push(PickleBytes(ReadBytes(Integer(Bits))));
    end;
    Ord($96):
    begin
      Data := ReadBytes(8);
      Bits := 0;
      for I := 0 to 7 do
        Bits := Bits or (UInt64(Data[I]) shl (I * 8));
      Push(PickleByteArray(ReadBytes(Integer(Bits))));
    end;
    Ord($97):
      raise EPickleError.Create(
        'pickle stream refers to out-of-band data but no ' +
        '*buffers* argument was given');
    Ord($98):
    begin
      if Length(FStack) = 0 then
        raise EPickleError.Create('stack underflow in pickle');
      if FStack[High(FStack)].Kind = pkByteArray then
        FStack[High(FStack)].Kind := pkBytes;
    end;
    Ord('t'):
    begin
      Items := PopMark;
      V := PickleTuple;
      V.Items := Items;
      Push(V, NewNodeId);
    end;
    Ord(')'):
      Push(PickleTuple, NewNodeId);
    Ord($85):
    begin
      V := PickleTuple;
      SetLength(V.Items, 1);
      V.Items[0] := FStack[High(FStack)];
      FStack[High(FStack)] := V;
      FStackIds[High(FStackIds)] := NewNodeId;
    end;
    Ord($86):
    begin
      V := PickleTuple;
      SetLength(V.Items, 2);
      V.Items[0] := FStack[High(FStack) - 1];
      V.Items[1] := FStack[High(FStack)];
      SetLength(FStack, Length(FStack) - 2);
      SetLength(FStackIds, Length(FStackIds) - 2);
      Push(V, NewNodeId);
    end;
    Ord($87):
    begin
      V := PickleTuple;
      SetLength(V.Items, 3);
      V.Items[0] := FStack[High(FStack) - 2];
      V.Items[1] := FStack[High(FStack) - 1];
      V.Items[2] := FStack[High(FStack)];
      SetLength(FStack, Length(FStack) - 3);
      SetLength(FStackIds, Length(FStackIds) - 3);
      Push(V, NewNodeId);
    end;
    Ord(']'): Push(PickleList, NewNodeId);
    Ord('}'): Push(PickleDict, NewNodeId);
    Ord($8F): Push(PickleSet, NewNodeId);
    Ord('l'):
    begin
      Items := PopMark;
      V := PickleList;
      V.Items := Items;
      Push(V, NewNodeId);
    end;
    Ord('d'):
    begin
      Items := PopMark;
      V := PickleDict;
      V := V;
      if (Length(Items) mod 2) <> 0 then
        raise EPickleError.Create(
          'DICT requires an even number of items');
      for I := 0 to (Length(Items) div 2) - 1 do
        PickleDictSet(V, Items[I * 2], Items[I * 2 + 1]);
      Push(V, NewNodeId);
    end;
    Ord($91):
    begin
      Items := PopMark;
      V := PickleFrozenSet;
      V.Items := Items;
      Push(V, NewNodeId);
    end;
    Ord('a'):
    begin
      V := Pop;
      if FStack[High(FStack)].Kind <> pkList then
        raise EPickleError.Create(
          'APPEND requires a list on the stack');
      PickleListAppend(FStack[High(FStack)], V);
      SyncMemoForSlot(High(FStack));
    end;
    Ord('e'):
    begin
      Items := PopMark;
      if FStack[High(FStack)].Kind <> pkList then
        raise EPickleError.Create(
          'APPENDS requires a list on the stack');
      for I := 0 to High(Items) do
        PickleListAppend(FStack[High(FStack)], Items[I]);
      SyncMemoForSlot(High(FStack));
    end;
    Ord('s'):
    begin
      V := Pop;
      KeyVal := Pop;
      if FStack[High(FStack)].Kind <> pkDict then
        raise EPickleError.Create(
          'SETITEM requires a dict on the stack');
      PickleDictSet(FStack[High(FStack)], KeyVal, V);
      SyncMemoForSlot(High(FStack));
    end;
    Ord('u'):
    begin
      Items := PopMark;
      if FStack[High(FStack)].Kind <> pkDict then
        raise EPickleError.Create(
          'SETITEMS requires a dict on the stack');
      if (Length(Items) mod 2) <> 0 then
        raise EPickleError.Create(
          'SETITEMS requires an even number of items');
      for I := 0 to (Length(Items) div 2) - 1 do
        PickleDictSet(FStack[High(FStack)],
          Items[I * 2], Items[I * 2 + 1]);
      SyncMemoForSlot(High(FStack));
    end;
    Ord($90):
    begin
      Items := PopMark;
      if (FStack[High(FStack)].Kind <> pkSet) and
        (FStack[High(FStack)].Kind <> pkFrozenSet) then
        raise EPickleError.Create(
          'ADDITEMS requires a set on the stack');
      for I := 0 to High(Items) do
      begin
        Found := False;
        for J := 0 to High(FStack[High(FStack)].Items) do
          if PickleEqual(Items[I],
            FStack[High(FStack)].Items[J]) then
            Found := True;
        if not Found then
          PickleListAppend(FStack[High(FStack)], Items[I]);
      end;
      SyncMemoForSlot(High(FStack));
    end;
    Ord('g'):
    begin
      Line := ReadLineRaw;
      Text := BytesToText(Copy(Line, 0, Length(Line) - 1));
      if not IntFromText(Text, BigV) then
        raise EPickleError.Create('invalid GET argument');
      Push(MemoGetWithId(BigToInt64(BigV), MemoNodeTmp),
        MemoNodeTmp);
    end;
    Ord('h'):
      Push(MemoGetWithId(ReadByte, MemoNodeTmp),
        MemoNodeTmp);
    Ord('j'):
    begin
      Data := ReadBytes(4);
      N := UInt32(Data[0]) or (UInt32(Data[1]) shl 8) or
        (UInt32(Data[2]) shl 16) or
        (UInt32(Data[3]) shl 24);
      Push(MemoGetWithId(N, MemoNodeTmp), MemoNodeTmp);
    end;
    Ord('p'):
    begin
      Line := ReadLineRaw;
      Text := BytesToText(Copy(Line, 0, Length(Line) - 1));
      if not IntFromText(Text, BigV) then
        raise EPickleError.Create('invalid PUT argument');
      if BigSign(BigV) < 0 then
        raise EPickleError.Create('negative PUT argument');
      MemoPut(BigToInt64(BigV), FStack[High(FStack)], FStackIds[High(FStackIds)]);
    end;
    Ord('q'):
      MemoPut(ReadByte, FStack[High(FStack)], FStackIds[High(FStackIds)]);
    Ord('r'):
    begin
      Data := ReadBytes(4);
      N := UInt32(Data[0]) or (UInt32(Data[1]) shl 8) or
        (UInt32(Data[2]) shl 16) or
        (UInt32(Data[3]) shl 24);
      MemoPut(N, FStack[High(FStack)], FStackIds[High(FStackIds)]);
    end;
    Ord($94):
      MemoPut(MemoCount, FStack[High(FStack)], FStackIds[High(FStackIds)]);
    Ord('R'):
      DoReduce;
    Ord('c'):
    begin
      Line := ReadLineRaw;
      Text := BytesToText(Copy(Line, 0, Length(Line) - 1));
      Line := ReadLineRaw;
      if (FProto < 3) and (Text = '__builtin__') then
        Text := 'builtins';
      V := PickleGlobal(Text,
        BytesToText(Copy(Line, 0, Length(Line) - 1)));
      Push(V);
    end;
    Ord($93):
    begin
      V := Pop;
      KeyVal := Pop;
      if (V.Kind <> pkStr) or (KeyVal.Kind <> pkStr) then
        raise EPickleError.Create('STACK_GLOBAL requires str');
      Push(PickleGlobal(KeyVal.StringValue, V.StringValue));
    end;
    Ord($82), Ord($83), Ord($84):
    begin
      if Op = $82 then
        N := ReadByte
      else if Op = $83 then
      begin
        Data := ReadBytes(2);
        N := Data[0] or (Data[1] shl 8);
      end
      else
      begin
        Data := ReadBytes(4);
        N := Int32(UInt32(Data[0]) or
          (UInt32(Data[1]) shl 8) or
          (UInt32(Data[2]) shl 16) or
          (UInt32(Data[3]) shl 24));
      end;
      if N <= 0 then
        raise EPickleError.Create('EXT specifies code <= 0');
      raise EPickleError.Create(Format(
        'unregistered extension code %d', [N]));
    end;
    Ord($80):
    begin
      N := ReadByte;
      if (N < 0) or (N > 5) then
        raise EPickleError.Create(Format(
          'unsupported pickle protocol: %d', [N]));
      FProto := N;
    end;
    Ord($95):
    begin
      Data := ReadBytes(8);
      FrameSize := UInt64(Data[0]) or
        (UInt64(Data[1]) shl 8) or
        (UInt64(Data[2]) shl 16) or
        (UInt64(Data[3]) shl 24) or
        (UInt64(Data[4]) shl 32) or
        (UInt64(Data[5]) shl 40) or
        (UInt64(Data[6]) shl 48) or
        (UInt64(Data[7]) shl 56);
      if (FFrameEnd >= 0) and (FPos < FFrameEnd) then
        raise EPickleError.Create(
          'beginning of a new frame before end of current frame');
      FFrameEnd := FPos + Int64(FrameSize);
    end;
    Ord('P'), Ord('Q'):
      raise EPickleError.Create(
        'unsupported persistent id encountered');
    Ord('b'):
      raise EPickleError.Create(
        'unsupported pickle opcode: BUILD');
    Ord('i'), Ord('o'):
      raise EPickleError.Create(Format(
        'unsupported pickle opcode: %s', [Chr(Op)]));
    Ord($81), Ord($92):
      raise EPickleError.Create(Format(
        'unsupported pickle opcode: %s',
        [Chr(Op)]));
  else
    raise EPickleError.Create(Format(
      'unsupported pickle opcode: %s', [Chr(Op)]));
  end;
end;

function TUnpickler.Load: TPickleValue;
begin
  try
    while True do
      LoadNext;
  except
    on E: EPickleStop do
    begin
      Result := E.Value;
      Exit;
    end;
  end;
  Result := BlankPickle;
end;

function PickleLoads(const Data: TByteArray): TPickleValue;
var
  U: TUnpickler;
begin
  U := TUnpickler.Create(Data);
  try
    Result := U.Load;
  finally
    U.Free;
  end;
end;

procedure PickleDumpToFile(const V: TPickleValue;
  const FileName: string; Protocol: Integer);
var
  FS: TFileStream;
  Data: TByteArray;
begin
  Data := PickleDumps(V, Protocol);
  FS := TFileStream.Create(FileName, fmCreate);
  try
    if Length(Data) > 0 then
      FS.Write(Data[0], Length(Data));
  finally
    FS.Free;
  end;
end;

function PickleLoadFromFile(const FileName: string): TPickleValue;
var
  FS: TFileStream;
  Data: TByteArray;
begin
  if not FileExists(FileName) then
    raise EPickleError.Create(Format(
      '[Errno 2] No such file or directory: ''%s''',
      [FileName]));
  FS := TFileStream.Create(FileName, fmOpenRead);
  try
    SetLength(Data, FS.Size);
    if FS.Size > 0 then
      FS.Read(Data[0], FS.Size);
  finally
    FS.Free;
  end;
  Result := PickleLoads(Data);
end;

end.
