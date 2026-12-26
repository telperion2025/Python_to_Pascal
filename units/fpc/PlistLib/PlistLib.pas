unit PlistLib;

{ PlistLib - Pascal port of Python's plistlib module.
  Ported from CPython 3.12 Lib/plistlib.py: _PlistParser
  (expat handler semantics), _DumbXMLWriter/_PlistWriter
  (byte-exact layout incl. the write_bytes indentation
  quirk), and _BinaryPlistParser/_BinaryPlistWriter
  (flattening with scalar deduplication, ref sizes, trailer)
  transliterate the CPython logic.

  Value model: TPlistValue tree (dict/array/string/int/
  float/bool/data/date/UID/null). Dates are carried as
  canonical ISO-8601 text ("YYYY-MM-DDTHH:MM:SS[.ffffff]Z");
  datetimes keep microsecond precision on the binary path
  and CPython's second-precision truncation on XML output.

  Documented deviations from CPython:
  - Integers are Int64 (CPython: arbitrary precision);
    out-of-range XML/binary integers raise EPlistError.
  - XML is parsed by an own event scanner, not expat:
    encodings are UTF-8 (UTF-16 BOM inputs are transcoded),
    unknown elements inside containers raise instead of
    CPython's handler-reset quirk, and invalid dates raise
    EPlistError (CPython leaks an AttributeError).
  - No shared/cyclic container identity: values are trees,
    so a binary file reusing one container object via refs
    loads as independent copies, and cyclic refs raise.
  - Lone UTF-16 surrogates in binary strings load as CESU-8
    (WTF-8) sequences rather than Python surrogate chars.
  - UID values are not writable in XML (CPython raises
    TypeError there too); keys are strings by construction,
    so skipkeys is unnecessary and unsupported.
  - InvalidFileException maps to EPlistError. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EPlistError = class(Exception);

  TPlistKind = (pkDict, pkArray, pkString, pkInt, pkFloat,
    pkBool, pkData, pkDate, pkUID, pkNull);

  TPlistValue = record
    Kind: TPlistKind;
    StringValue: string;
    IntValue: Int64;
    FloatValue: Double;
    BoolValue: Boolean;
    DataValue: TByteArray;
    DateValue: string;
    UIDValue: UInt64;
    Keys: TStringArray;
    DictValues: array of TPlistValue;
    Items: array of TPlistValue;
  end;

function PlistDict: TPlistValue;
function PlistArray: TPlistValue;
function PlistString(const S: string): TPlistValue;
function PlistInt(V: Int64): TPlistValue;
function PlistFloat(V: Double): TPlistValue;
function PlistBool(V: Boolean): TPlistValue;
function PlistData(const Data: TByteArray): TPlistValue;
function PlistDate(const IsoText: string): TPlistValue;
function PlistUID(V: UInt64): TPlistValue;
function PlistNull: TPlistValue;

procedure PlistDictSet(var V: TPlistValue;
  const Key: string; const Val: TPlistValue);
function PlistDictGet(const V: TPlistValue; const Key: string;
  out Val: TPlistValue): Boolean;
function PlistDictCount(const V: TPlistValue): Integer;
procedure PlistArrayAppend(var V: TPlistValue;
  const Val: TPlistValue);
function PlistEqual(const A, B: TPlistValue): Boolean;

function PlistLoadFromFile(const FileName: string): TPlistValue;
function PlistLoadFromBytes(const Data: TByteArray): TPlistValue;
function PlistLoadFromText(const XML: string): TPlistValue;
procedure PlistDumpToFile(const V: TPlistValue;
  const FileName: string; Binary: Boolean;
  SortKeys: Boolean = True);
function PlistDumpToBytes(const V: TPlistValue;
  Binary: Boolean; SortKeys: Boolean = True): TByteArray;
function PlistDumpToText(const V: TPlistValue;
  SortKeys: Boolean = True): string;

implementation

uses
  Math, MathX, Json;

const
  PlistHeader =
    '<?xml version="1.0" encoding="UTF-8"?>' + #10 +
    '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" ' +
    '"http://www.apple.com/DTDs/PropertyList-1.0.dtd">' + #10;

{ ---- small helpers ---- }

procedure AppendByte(var Arr: TByteArray; B: Byte);
begin
  SetLength(Arr, Length(Arr) + 1);
  Arr[High(Arr)] := B;
end;

procedure AppendBytes(var Arr: TByteArray;
  const Data: TByteArray);
var
  I, Base: Integer;
begin
  Base := Length(Arr);
  SetLength(Arr, Base + Length(Data));
  for I := 0 to High(Data) do
    Arr[Base + I] := Data[I];
end;

procedure AppendUIntBE(var Arr: TByteArray;
  V: UInt64; NBytes: Integer);
var
  I: Integer;
begin
  { the high byte comes first }
  for I := NBytes - 1 downto 0 do
    AppendByte(Arr, Byte((V shr (I * 8)) and $FF));
end;

function BytesToString(const Data: TByteArray): string;
begin
  SetLength(Result, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], Result[1], Length(Data));
end;

function StringToBytes(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if Length(S) > 0 then
    Move(S[1], Result[0], Length(S));
end;

function ReadWholeFileBytes(const FileName: string): TByteArray;
var
  FS: TFileStream;
  N: Integer;
begin
  Result := nil;
  FS := TFileStream.Create(FileName, fmOpenRead);
  try
    SetLength(Result, FS.Size);
    if FS.Size > 0 then
    begin
      N := FS.Read(Result[0], FS.Size);
      SetLength(Result, N);
    end;
  finally
    FS.Free;
  end;
end;

function PyReprStr(const S: string): string;
var
  I: Integer;
  Quote: Char;
begin
  Quote := '''';
  { as Python picks them }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Quote := '"';
  Result := Quote;
  for I := 1 to Length(S) do
  begin
    case S[I] of
      '\': Result := Result + '\\';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      #9: Result := Result + '\t';
    else
      if S[I] = Quote then
        Result := Result + '\' + Quote
      else if Ord(S[I]) < 32 then
        Result := Result + '\x' + LowerCase(IntToHex(Ord(S[I]), 2))
      else
        Result := Result + S[I];
    end;
  end;
  Result := Result + Quote;
end;

function EncodeCodepoint(CP: Integer;
  AllowSurrogate: Boolean): string;
begin
  { not a character }
  if (CP < 0) or (CP > $10FFFF) or
    ((CP >= $D800) and (CP <= $DFFF) and not AllowSurrogate) then
    CP := $FFFD;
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

{ Decode one UTF-8 codepoint at S[P]; returns codepoint and
  byte length (1 with U+FFFD on invalid input). }
function DecodeUtf8At(const S: string; P: Integer;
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
  { two bytes, without forms that are too long }
  if (B0 >= $C2) and (B0 <= $DF) and (P + 1 <= Length(S)) then
  begin
    B1 := Ord(S[P + 1]);
    if (B1 and $C0) = $80 then
    begin
      Result := ((B0 and $1F) shl 6) or (B1 and $3F);
      Len := 2;
    end;
    Exit;
  end;
  { three bytes }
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
  { four bytes }
  if (B0 >= $F0) and (B0 <= $F4) and (P + 3 <= Length(S)) then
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

function Utf16BEToUtf8(const Data: TByteArray): string;
var
  I, Unit1, Unit2, CP, Len: Integer;
begin
  Result := '';
  I := 0;
  while I + 1 < Length(Data) do
  begin
    Unit1 := (Integer(Data[I]) shl 8) or Data[I + 1];
    Inc(I, 2);
    { the first half of a pair }
    if (Unit1 >= $D800) and (Unit1 <= $DBFF) and
      (I + 1 < Length(Data)) then
    begin
      Unit2 := (Integer(Data[I]) shl 8) or Data[I + 1];
      { the second half fits, so both are one character }
      if (Unit2 >= $DC00) and (Unit2 <= $DFFF) then
      begin
        Inc(I, 2);
        CP := $10000 + ((Unit1 - $D800) shl 10) +
          (Unit2 - $DC00);
        Result := Result + EncodeCodepoint(CP, False);
        Continue;
      end;
    end;
    { a half that stands alone stays }
    Result := Result + EncodeCodepoint(Unit1, True);
    Len := 0;
  end;
  { one byte is left over }
  if I < Length(Data) then
    Result := Result + EncodeCodepoint($FFFD, False);
end;

function Utf8ToUtf16BE(const S: string;
  out IsAscii: Boolean): TByteArray;
var
  I, CP, Len: Integer;
begin
  Result := nil;
  IsAscii := True;
  I := 1;
  while I <= Length(S) do
  begin
    CP := DecodeUtf8At(S, I, Len);
    Inc(I, Len);
    if CP >= $80 then
      IsAscii := False;
  end;
  { the shorter form is enough }
  if IsAscii then
  begin
    Result := StringToBytes(S);
    Exit;
  end;
  I := 1;
  while I <= Length(S) do
  begin
    CP := DecodeUtf8At(S, I, Len);
    Inc(I, Len);
    if CP < $10000 then
    begin
      AppendByte(Result, Byte((CP shr 8) and $FF));
      AppendByte(Result, Byte(CP and $FF));
    end
    else
    begin
      { write it as a pair }
      CP := CP - $10000;
      AppendByte(Result, Byte(((CP shr 10) + $D800) shr 8));
      AppendByte(Result, Byte(((CP shr 10) + $D800) and $FF));
      AppendByte(Result, Byte(((CP and $3FF) + $DC00) shr 8));
      AppendByte(Result, Byte(((CP and $3FF) + $DC00) and $FF));
    end;
  end;
end;

{ ---- date conversion (civil calendar) ---- }

function FloorDivInt(A, B: Integer): Integer;
begin
  { div cuts towards 0, so correct it below 0 }
  if A >= 0 then
    Result := A div B
  else
    Result := - ((-A + B - 1) div B);
end;

function DaysFromCivil(Y, M, D: Integer): Integer;
var
  Era, Yoe, Doy, Doe: Integer;
begin
  { count the year from March on, so the leap day comes last }
  if M <= 2 then
    Dec(Y);
  { blocks of 400 years }
  Era := FloorDivInt(Y, 400);
  Yoe := Y - Era * 400;
  if M > 2 then
    { the months from March on have a simple rule }
    Doy := (153 * (M - 3) + 2) div 5 + D - 1
  else
    Doy := (153 * (M + 9) + 2) div 5 + D - 1;
  Doe := Yoe * 365 + Yoe div 4 - Yoe div 100 + Doy;
  { so that 1970-01-01 is day 0 }
  Result := Era * 146097 + Doe - 719468;
end;

procedure CivilFromDays(Z: Integer;
  out Y, M, D: Integer);
var
  Era, Doe, Yoe, YTmp, Doy, Mp: Integer;
begin
  Z := Z + 719468;
  { blocks of 400 years }
  Era := FloorDivInt(Z, 146097);
  Doe := Z - Era * 146097;
  { the year in the block, without the leap days }
  Yoe := (Doe - Doe div 1460 + Doe div 36524 -
    Doe div 146096) div 365;
  YTmp := Yoe + Era * 400;
  Doy := Doe - (365 * Yoe + Yoe div 4 - Yoe div 100);
  Mp := (5 * Doy + 2) div 153;
  D := Doy - (153 * Mp + 2) div 5 + 1;
  if Mp < 10 then
    M := Mp + 3
  else
    M := Mp - 9;
  Y := YTmp;
  { January and February belong to the next year }
  if M <= 2 then
    Inc(Y);
end;

function IsLeapYear(Y: Integer): Boolean;
begin
  Result := ((Y mod 4) = 0) and (((Y mod 100) <> 0) or
    ((Y mod 400) = 0));
end;

function DaysInMonth(Y, M: Integer): Integer;
const
  Dim: array[1..12] of Integer =
    (31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31);
begin
  Result := Dim[M];
  if (M = 2) and IsLeapYear(Y) then
    Inc(Result);
end;

{ Parse canonical date text (with optional fractional part)
  to unix microseconds. Returns False on malformed input. }
function DateTextToUnixMicros(const S: string;
  out Micros: Int64): Boolean;
var
  Y, Mo, D, H, Mi, Se, I, FracMicros, FracDigits: Integer;
  P: Integer;
  FracStr: string;

  function TwoDigitsAt(Pos: Integer): Integer;
  begin
    if (Pos + 1 > Length(S)) or (S[Pos] < '0') or
      (S[Pos] > '9') or (S[Pos + 1] < '0') or
      (S[Pos + 1] > '9') then
      { -1 means that there are no two digits }
      Exit(-1);
    Result := (Ord(S[Pos]) - Ord('0')) * 10 +
      (Ord(S[Pos + 1]) - Ord('0'));
  end;

begin
  Result := False;
  Micros := 0;
  { the shortest form, with only a Z behind the seconds }
  if Length(S) < 20 then
    Exit;
  Y := 0;
  for I := 1 to 4 do
  begin
    if (S[I] < '0') or (S[I] > '9') then
      Exit;
    Y := Y * 10 + (Ord(S[I]) - Ord('0'));
  end;
  if (S[5] <> '-') or (S[8] <> '-') or (S[11] <> 'T') or
    (S[14] <> ':') or (S[17] <> ':') then
    Exit;
  Mo := TwoDigitsAt(6);
  D := TwoDigitsAt(9);
  H := TwoDigitsAt(12);
  Mi := TwoDigitsAt(15);
  Se := TwoDigitsAt(18);
  if (Mo < 1) or (Mo > 12) or (D < 1) or
    (D > DaysInMonth(Y, Mo)) or (H > 23) or (Mi > 59) or
    (Se > 59) then
    Exit;
  P := 20;
  FracStr := '';
  if (P <= Length(S)) and (S[P] = '.') then
  begin
    Inc(P);
    while (P <= Length(S)) and (S[P] >= '0') and
      (S[P] <= '9') do
    begin
      FracStr := FracStr + S[P];
      Inc(P);
    end;
    if FracStr = '' then
      Exit;
  end;
  { the Z must be the last character }
  if (P > Length(S)) or (S[P] <> 'Z') or
    (P <> Length(S)) then
    Exit;
  FracMicros := 0;
  FracDigits := 0;
  for I := 1 to Length(FracStr) do
  begin
    { only six digits count }
    if FracDigits < 6 then
    begin
      FracMicros := FracMicros * 10 +
        (Ord(FracStr[I]) - Ord('0'));
      Inc(FracDigits);
    end;
  end;
  { fewer digits: fill up with zeros }
  while FracDigits < 6 do
  begin
    FracMicros := FracMicros * 10;
    Inc(FracDigits);
  end;
  Micros := (Int64(DaysFromCivil(Y, Mo, D)) * 86400 +
    Int64(H) * 3600 + Int64(Mi) * 60 + Se) * 1000000 +
    FracMicros;
  Result := True;
end;

function Pad2(N: Integer): string;
begin
  if N < 10 then
    Result := '0' + IntToStr(N)
  else
    Result := IntToStr(N);
end;

function Pad4(N: Integer): string;
begin
  Result := IntToStr(N);
  while Length(Result) < 4 do
    Result := '0' + Result;
end;

function UnixMicrosToDateText(Micros: Int64): string;
var
  Days, RemMicros, SecOfDay, Frac: Int64;
  Y, Mo, D, H, Mi, Se: Integer;
  FracStr: string;
begin
  Days := Micros div 86400000000;
  RemMicros := Micros - Days * 86400000000;
  { before 1970 the rest must still be positive }
  if RemMicros < 0 then
  begin
    Dec(Days);
    RemMicros := RemMicros + 86400000000;
  end;
  SecOfDay := RemMicros div 1000000;
  Frac := RemMicros - SecOfDay * 1000000;
  CivilFromDays(Integer(Days), Y, Mo, D);
  H := Integer(SecOfDay div 3600);
  Mi := Integer((SecOfDay div 60) mod 60);
  Se := Integer(SecOfDay mod 60);
  FracStr := '';
  { only when there is one }
  if Frac <> 0 then
  begin
    FracStr := Format('.%.6d', [Frac]);
    { no zeros at the end }
    while (Length(FracStr) > 1) and
      (FracStr[Length(FracStr)] = '0') do
      Delete(FracStr, Length(FracStr), 1);
  end;
  Result := Pad4(Y) + '-' + Pad2(Mo) + '-' + Pad2(D) + 'T' +
    Pad2(H) + ':' + Pad2(Mi) + ':' + Pad2(Se) + FracStr + 'Z';
end;

function DateTextToSecondsPart(const S: string): string;
var
  P: Integer;
begin
  P := Pos('.', S);
  { cut off the part behind the point }
  if P > 0 then
    Result := Copy(S, 1, P - 1) + 'Z'
  else
    Result := S;
end;

{ ---- value constructors / helpers ---- }

function BlankValue: TPlistValue;
{ every field gets a value, as a record is not cleared by itself }
begin
  Result.Kind := pkNull;
  Result.StringValue := '';
  Result.IntValue := 0;
  Result.FloatValue := 0.0;
  Result.BoolValue := False;
  Result.DataValue := nil;
  Result.DateValue := '';
  Result.UIDValue := 0;
  Result.Keys := nil;
  Result.DictValues := nil;
  Result.Items := nil;
end;

function PlistDict: TPlistValue;
begin
  Result := BlankValue;
  Result.Kind := pkDict;
end;

function PlistArray: TPlistValue;
begin
  Result := BlankValue;
  Result.Kind := pkArray;
end;

function PlistString(const S: string): TPlistValue;
begin
  Result := BlankValue;
  Result.Kind := pkString;
  Result.StringValue := S;
end;

function PlistInt(V: Int64): TPlistValue;
begin
  Result := BlankValue;
  Result.Kind := pkInt;
  Result.IntValue := V;
end;

function PlistFloat(V: Double): TPlistValue;
begin
  Result := BlankValue;
  Result.Kind := pkFloat;
  Result.FloatValue := V;
end;

function PlistBool(V: Boolean): TPlistValue;
begin
  Result := BlankValue;
  Result.Kind := pkBool;
  Result.BoolValue := V;
end;

function PlistData(const Data: TByteArray): TPlistValue;
begin
  Result := BlankValue;
  Result.Kind := pkData;
  { a copy, so later changes of Data do not count }
  Result.DataValue := Copy(Data);
end;

function PlistDate(const IsoText: string): TPlistValue;
begin
  Result := BlankValue;
  Result.Kind := pkDate;
  Result.DateValue := IsoText;
end;

function PlistUID(V: UInt64): TPlistValue;
begin
  Result := BlankValue;
  Result.Kind := pkUID;
  Result.UIDValue := V;
end;

function PlistNull: TPlistValue;
begin
  Result := BlankValue;
  Result.Kind := pkNull;
end;

procedure PlistDictSet(var V: TPlistValue;
  const Key: string; const Val: TPlistValue);
var
  I: Integer;
begin
  for I := 0 to High(V.Keys) do
    { a key that is there keeps its place }
    if V.Keys[I] = Key then
    begin
      V.DictValues[I] := Val;
      Exit;
    end;
  SetLength(V.Keys, Length(V.Keys) + 1);
  SetLength(V.DictValues, Length(V.DictValues) + 1);
  V.Keys[High(V.Keys)] := Key;
  V.DictValues[High(V.DictValues)] := Val;
end;

function PlistDictGet(const V: TPlistValue; const Key: string;
  out Val: TPlistValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  FillChar(Val, SizeOf(Val), 0);
  for I := 0 to High(V.Keys) do
    if V.Keys[I] = Key then
    begin
      Val := V.DictValues[I];
      Exit(True);
    end;
end;

function PlistDictCount(const V: TPlistValue): Integer;
begin
  Result := Length(V.Keys);
end;

procedure PlistArrayAppend(var V: TPlistValue;
  const Val: TPlistValue);
begin
  SetLength(V.Items, Length(V.Items) + 1);
  V.Items[High(V.Items)] := Val;
end;

function FloatBitsEqual(X, Y: Double): Boolean;
var
  BX, BY: UInt64;
begin
  Move(X, BX, SizeOf(BX));
  Move(Y, BY, SizeOf(BY));
  { by the bits, so 0.0 and -0.0 differ }
  Result := BX = BY;
end;

function PlistEqual(const A, B: TPlistValue): Boolean;
var
  I: Integer;
  BV: TPlistValue;
begin
  if A.Kind <> B.Kind then
    Exit(False);
  case A.Kind of
    pkString: Result := A.StringValue = B.StringValue;
    pkInt: Result := A.IntValue = B.IntValue;
    pkFloat:
    begin
      { here one NaN is equal to another, so a round trip can be tested }
      if MathX.IsNaN(A.FloatValue) and MathX.IsNaN(B.FloatValue) then
        Result := True
      else
        Result := FloatBitsEqual(A.FloatValue, B.FloatValue);
    end;
    pkBool: Result := A.BoolValue = B.BoolValue;
    pkData:
    begin
      Result := Length(A.DataValue) = Length(B.DataValue);
      if Result then
        for I := 0 to High(A.DataValue) do
          if A.DataValue[I] <> B.DataValue[I] then
            Exit(False);
    end;
    pkDate: Result := A.DateValue = B.DateValue;
    pkUID: Result := A.UIDValue = B.UIDValue;
    pkNull: Result := True;
    pkArray:
    begin
      Result := Length(A.Items) = Length(B.Items);
      if not Result then
        Exit;
      for I := 0 to High(A.Items) do
        if not PlistEqual(A.Items[I], B.Items[I]) then
          Exit(False);
    end;
    pkDict:
    begin
      { order-insensitive, like CPython dict equality }
      Result := Length(A.Keys) = Length(B.Keys);
      if not Result then
        Exit;
      for I := 0 to High(A.Keys) do
      begin
        if not PlistDictGet(B, A.Keys[I], BV) then
          Exit(False);
        if not PlistEqual(A.DictValues[I], BV) then
          Exit(False);
      end;
    end;
  else
    Result := False;
  end;
end;


{ ---- base64 ---- }

const
  B64Alphabet =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

function B64Value(C: Char): Integer;
begin
  { -1 when it is no such letter }
  Result := Pos(C, B64Alphabet) - 1;
end;

function DecodeBase64Loose(const S: string): TByteArray;
var
  Clean: string;
  I, Acc, AccBits, V: Integer;
begin
  Result := nil;
  Clean := '';
  for I := 1 to Length(S) do
    { blanks and all others are left out }
    if (B64Value(S[I]) >= 0) or (S[I] = '=') then
      Clean := Clean + S[I];
  Acc := 0;
  AccBits := 0;
  for I := 1 to Length(Clean) do
  begin
    if Clean[I] = '=' then
      Break;
    V := B64Value(Clean[I]);
    { each letter holds 6 bits }
    Acc := (Acc shl 6) or V;
    Inc(AccBits, 6);
    { one more byte is full }
    if AccBits >= 8 then
    begin
      Dec(AccBits, 8);
      AppendByte(Result, Byte((Acc shr AccBits) and $FF));
    end;
  end;
end;

function EncodeBase64Chunk(const Data: TByteArray;
  Start, Count: Integer): string;
var
  I, Triple, B0, B1, B2, Pad: Integer;
begin
  Result := '';
  I := Start;
  while I < Start + Count do
  begin
    { how many bytes are missing in the last group }
    Pad := 0;
    B0 := Data[I];
    if I + 1 < Start + Count then
      B1 := Data[I + 1]
    else
    begin
      B1 := 0;
      Inc(Pad);
    end;
    if I + 2 < Start + Count then
      B2 := Data[I + 2]
    else
    begin
      B2 := 0;
      Inc(Pad);
    end;
    { three bytes give four letters }
    Triple := (B0 shl 16) or (B1 shl 8) or B2;
    Result := Result + B64Alphabet[((Triple shr 18) and 63) + 1];
    Result := Result + B64Alphabet[((Triple shr 12) and 63) + 1];
    if Pad < 2 then
      Result := Result + B64Alphabet[((Triple shr 6) and 63) + 1]
    else
      Result := Result + '=';
    if Pad < 1 then
      Result := Result + B64Alphabet[(Triple and 63) + 1]
    else
      Result := Result + '=';
    Inc(I, 3);
  end;
end;

{ ---- scalar text parsers ---- }

function TrimPyWs(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := Length(S);
  while (A <= B) and (S[A] in [' ', #9, #10, #13]) do
    Inc(A);
  while (B >= A) and (S[B] in [' ', #9, #10, #13]) do
    Dec(B);
  Result := Copy(S, A, B - A + 1);
end;

function ParsePlistIntText(const Raw: string): Int64;
var
  T, Digits: string;
  Negative, HexMode: Boolean;
  I, D: Integer;
  Acc: UInt64;
  Overflow: Boolean;
begin
  { only at the very start, as in Python }
  HexMode := (Copy(Raw, 1, 2) = '0x') or (Copy(Raw, 1, 2) = '0X');
  T := TrimPyWs(Raw);
  Negative := False;
  Digits := T;
  if (Length(Digits) > 0) and ((Digits[1] = '+') or
    (Digits[1] = '-')) then
  begin
    Negative := Digits[1] = '-';
    Delete(Digits, 1, 1);
  end;
  if HexMode then
  begin
    { without the 0x }
    Digits := Copy(T, 3, Length(T) - 2);
    Negative := False;
  end;
  Acc := 0;
  Overflow := False;
  if Digits = '' then
    Overflow := True;
  for I := 1 to Length(Digits) do
  begin
    if Digits[I] = '_' then
      { as in numbers of Python }
      Continue;
    if HexMode then
    begin
      if Digits[I] in ['0'..'9'] then
        D := Ord(Digits[I]) - Ord('0')
      else if Digits[I] in ['a'..'f'] then
        D := Ord(Digits[I]) - Ord('a') + 10
      else if Digits[I] in ['A'..'F'] then
        D := Ord(Digits[I]) - Ord('A') + 10
      else
      begin
        Overflow := True;
        Break;
      end;
      { look before the next digit is added }
      if Acc > (High(UInt64) - UInt64(D)) div 16 then
        Overflow := True
      else
        Acc := Acc * 16 + UInt64(D);
    end
    else
    begin
      if not (Digits[I] in ['0'..'9']) then
      begin
        Overflow := True;
        Break;
      end;
      D := Ord(Digits[I]) - Ord('0');
      if Acc > (High(UInt64) - UInt64(D)) div 10 then
        Overflow := True
      else
        Acc := Acc * 10 + UInt64(D);
    end;
  end;
  if Overflow then
  begin
    if HexMode then
      raise EPlistError.Create(Format(
        'invalid literal for int() with base 16: %s',
        [PyReprStr(Raw)]))
    else if (Copy(Raw, 1, 2) = '0x') or (Copy(Raw, 1, 2) = '0X') then
      raise EPlistError.Create(Format(
        'invalid literal for int() with base 16: %s',
        [PyReprStr(Raw)]))
    else
    begin
      { distinguish malformed from out-of-Int64-range }
      raise EPlistError.Create(Format(
        'invalid literal for int() with base 10: %s',
        [PyReprStr(Raw)]));
    end;
  end;
  if Negative then
  begin
    if Acc > UInt64(9223372036854775808) then
      raise EPlistError.Create(
        'integer out of Int64 range (documented subset)');
    { it has no positive partner }
    if Acc = UInt64(9223372036854775808) then
      Result := Low(Int64)
    else
      Result := -Int64(Acc);
  end
  else
  begin
    if Acc > UInt64(9223372036854775807) then
      raise EPlistError.Create(
        'integer out of Int64 range (documented subset)');
    Result := Int64(Acc);
  end;
end;

function LowerAscii(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Char(Ord(Result[I]) + 32);
end;

function ParsePlistRealText(const Raw: string): Double;
var
  T, Low: string;
  I: Integer;
  Neg: Boolean;
  FS: TFormatSettings;
begin
  T := TrimPyWs(Raw);
  Low := LowerAscii(T);
  Neg := False;
  if (Low = 'inf') or (Low = 'infinity') then
    Exit(MathX.Inf);
  if (Low = '-inf') or (Low = '-infinity') then
    Exit(-MathX.Inf);
  if (Low = 'nan') or (Low = '+nan') or (Low = '-nan') then
    Exit(MathX.NaN);
  { as in numbers of Python }
  T := StringReplace(T, '_', '', [rfReplaceAll]);
  if (Length(T) > 0) and (T[1] = '+') then
    Delete(T, 1, 1);
  { Json wants a digit in front of the point }
  if (Length(T) > 1) and (T[1] = '.') and
    (T[2] >= '0') and (T[2] <= '9') then
    T := '0' + T
  else if (Length(T) > 2) and (T[1] = '-') and (T[2] = '.') then
    T := '-0' + Copy(T, 2, Length(T) - 1);
  { and one behind it }
  if (Length(T) > 0) and (T[Length(T)] = '.') then
    T := T + '0';
  { JSON-grammar fast path through the exact parser }
  try
    Result := JsonParse(T).NumberValue;
    { JsonParse may have taken the Int64 path for pure
      integers; that is exact for in-range values and the
      exact float parser handles the rest, matching
      float() bit-for-bit on both paths. }
    Exit;
  except
    on E: Exception do
    begin
      { not a form that Json knows }
      FS := DefaultFormatSettings;
      FS.DecimalSeparator := '.';
      try
        Result := StrToFloat(T, FS);
        Exit;
      except
        raise EPlistError.Create(Format(
          'could not convert string to float: %s',
          [PyReprStr(Raw)]));
      end;
    end;
  end;
end;

function ParsePlistDateText(const Raw: string): string;
var
  Y, Mo, D, H, Mi, Se, I, P: Integer;
  HasMo, HasD, HasH, HasMi, HasSe, IsZ: Boolean;

  function Take2PP: Integer;
  begin
    if (P + 1 > Length(Raw)) or (Raw[P] < '0') or
      (Raw[P] > '9') or (Raw[P + 1] < '0') or
      (Raw[P + 1] > '9') then
      { -1 means that there are no two digits }
      Exit(-1);
    Result := (Ord(Raw[P]) - Ord('0')) * 10 +
      (Ord(Raw[P + 1]) - Ord('0'));
    Inc(P, 2);
  end;

begin
  P := 1;
  Y := 0;
  for I := 1 to 4 do
  begin
    if (P > Length(Raw)) or (Raw[P] < '0') or
      (Raw[P] > '9') then
      raise EPlistError.Create('Invalid date string');
    Y := Y * 10 + (Ord(Raw[P]) - Ord('0'));
    Inc(P);
  end;
  { parts that are missing get the first value }
  Mo := 1;
  D := 1;
  H := 0;
  Mi := 0;
  Se := 0;
  HasMo := False;
  HasD := False;
  HasH := False;
  HasMi := False;
  HasSe := False;
  { each part can only stand behind the one before }
  if (P <= Length(Raw)) and (Raw[P] = '-') then
  begin
    Inc(P);
    Mo := Take2PP;
    if Mo < 0 then
      raise EPlistError.Create('Invalid date string');
    HasMo := True;
    if (P <= Length(Raw)) and (Raw[P] = '-') then
    begin
      Inc(P);
      D := Take2PP;
      if D < 0 then
        raise EPlistError.Create('Invalid date string');
      HasD := True;
      if (P <= Length(Raw)) and (Raw[P] = 'T') then
      begin
        Inc(P);
        H := Take2PP;
        if H < 0 then
          raise EPlistError.Create('Invalid date string');
        HasH := True;
        if (P <= Length(Raw)) and (Raw[P] = ':') then
        begin
          Inc(P);
          Mi := Take2PP;
          if Mi < 0 then
            raise EPlistError.Create('Invalid date string');
          HasMi := True;
          if (P <= Length(Raw)) and (Raw[P] = ':') then
          begin
            Inc(P);
            Se := Take2PP;
            if Se < 0 then
              raise EPlistError.Create('Invalid date string');
            HasSe := True;
          end;
        end;
      end;
    end;
  end;
  { the Z must be the last character }
  IsZ := (P <= Length(Raw)) and (Raw[P] = 'Z') and
    (P = Length(Raw));
  { -1 counts as too small here, as it was seen above }
  if not IsZ or (Mo < 1) or (Mo > 12) or (D < 1) or
    (D > DaysInMonth(Y, Mo)) or (H > 23) or (Mi > 59) or
    (Se > 59) or (Y < 1) then
    raise EPlistError.Create('Invalid date string');
  Result := Pad4(Y) + '-' + Pad2(Mo) + '-' + Pad2(D) + 'T' +
    Pad2(H) + ':' + Pad2(Mi) + ':' + Pad2(Se) + 'Z';
  { only so that the compiler does not warn }
  HasMo := HasMo;
  HasD := HasD;
  HasH := HasH;
  HasMi := HasMi;
  HasSe := HasSe;
end;

{ ---- XML event scanner ---- }

type
  TXmlEventKind = (xeStart, xeSelfClose, xeEnd, xeText, xeEof);

  TXmlEvent = record
    Kind: TXmlEventKind;
    Name: string;
    Text: string;
    Line: Integer;
  end;

  TPlistXmlScanner = class
  private
    FText: string;
    FPos: Integer;
    FPushback: array of TXmlEvent;
    function LineAt(Pos: Integer): Integer;
    procedure SkipTo(const Marker: string);
    function ParseName: string;
    function DecodeEntities(const Raw: string): string;
  public
    constructor Create(const Text: string);
    function NextEvent: TXmlEvent;
    procedure PushEvent(const Ev: TXmlEvent);
  end;

constructor TPlistXmlScanner.Create(const Text: string);
begin
  inherited Create;
  FText := Text;
  FPos := 1;
  FPushback := nil;
end;

function TPlistXmlScanner.LineAt(Pos: Integer): Integer;
var
  { looks through the text again each time }
  I: Integer;
begin
  Result := 1;
  for I := 1 to Pos - 1 do
    if (I <= Length(FText)) and (FText[I] = #10) then
      Inc(Result);
end;

procedure TPlistXmlScanner.PushEvent(const Ev: TXmlEvent);
begin
  SetLength(FPushback, Length(FPushback) + 1);
  { comes back first }
  FPushback[High(FPushback)] := Ev;
end;

procedure TPlistXmlScanner.SkipTo(const Marker: string);
var
  Found: Integer;
begin
  Found := Pos(Marker, Copy(FText, FPos, Length(FText)));
  if Found = 0 then
    raise EPlistError.Create('Invalid file');
  { behind the marker }
  FPos := FPos + Found - 1 + Length(Marker);
end;

function TPlistXmlScanner.ParseName: string;
var
  Start: Integer;
begin
  Start := FPos;
  { all that a name can hold }
  while (FPos <= Length(FText)) and
    ((FText[FPos] in ['A'..'Z', 'a'..'z', '0'..'9']) or
     (FText[FPos] = '-') or (FText[FPos] = '_') or
     (FText[FPos] = '.') or (FText[FPos] = ':')) do
    Inc(FPos);
  Result := Copy(FText, Start, FPos - Start);
end;

function TPlistXmlScanner.DecodeEntities(const Raw: string): string;
var
  I, CP, Len: Integer;
  Name: string;
begin
  Result := '';
  I := 1;
  while I <= Length(Raw) do
  begin
    if Raw[I] <> '&' then
    begin
      Result := Result + Raw[I];
      Inc(I);
      Continue;
    end;
    { an entity ends at the semicolon }
    Len := Pos(';', Copy(Raw, I, Length(Raw)));
    if Len = 0 then
      raise EPlistError.Create('Invalid file');
    Name := Copy(Raw, I + 1, Len - 2);
    if Name = 'amp' then
      Result := Result + '&'
    else if Name = 'lt' then
      Result := Result + '<'
    else if Name = 'gt' then
      Result := Result + '>'
    else if Name = 'quot' then
      Result := Result + '"'
    else if Name = 'apos' then
      Result := Result + ''''
    else if (Length(Name) > 1) and (Name[1] = '#') then
    begin
      CP := 0;
      { a number with base 16 }
      if (Length(Name) > 2) and ((Name[2] = 'x') or
        (Name[2] = 'X')) then
      begin
        Result := Result + EncodeCodepoint(StrToIntDef(
          '$' + Copy(Name, 3, Length(Name)), -1), False);
        CP := 0;
        CP := CP;
      end
      else
        Result := Result + EncodeCodepoint(StrToIntDef(
          Copy(Name, 2, Length(Name)), -1), False);
    end
    else
      raise EPlistError.Create(Format(
        'undefined entity: &%s;', [Name]));
    Inc(I, Len + 1);
  end;
end;

function TPlistXmlScanner.NextEvent: TXmlEvent;
var
  StartPos, ClosePos, I: Integer;
  Raw, Rest: string;
  Quote: Char;
  Depth: Integer;
begin
  Result.Kind := xeEof;
  Result.Name := '';
  Result.Text := '';
  Result.Line := 0;
  { one that was given back }
  if Length(FPushback) > 0 then
  begin
    Result := FPushback[High(FPushback)];
    SetLength(FPushback, Length(FPushback) - 1);
    Exit;
  end;
  while True do
  begin
    if FPos > Length(FText) then
    begin
      Result.Kind := xeEof;
      Result.Line := LineAt(FPos);
      Exit;
    end;
    { text, up to the next tag }
    if FText[FPos] <> '<' then
    begin
      StartPos := FPos;
      while (FPos <= Length(FText)) and (FText[FPos] <> '<') do
        Inc(FPos);
      Raw := Copy(FText, StartPos, FPos - StartPos);
      Result.Kind := xeText;
      Result.Text := DecodeEntities(Raw);
      Result.Line := LineAt(StartPos);
      Exit;
    end;
    StartPos := FPos;
    Rest := Copy(FText, FPos, Length(FText) - FPos + 1);
    { a comment }
    if Copy(Rest, 1, 4) = '<!--' then
    begin
      SkipTo('-->');
      Continue;
    end;
    { a command for a program, or the head of the file }
    if Copy(Rest, 1, 2) = '<?' then
    begin
      SkipTo('?>');
      Continue;
    end;
    { text in which nothing has a special meaning }
    if Copy(Rest, 1, 9) = '<![CDATA[' then
    begin
      FPos := FPos + 9;
      ClosePos := Pos(']]>', Copy(FText, FPos, Length(FText)));
      if ClosePos = 0 then
        raise EPlistError.Create('Invalid file');
      Result.Kind := xeText;
      Result.Text := Copy(FText, FPos, ClosePos - 1);
      Result.Line := LineAt(StartPos);
      FPos := FPos + ClosePos - 1 + 3;
      Exit;
    end;
    if Copy(Rest, 1, 2) = '<!' then
    begin
      { DOCTYPE or other declaration: reject ENTITY decls }
      Depth := 0;
      Quote := #0;
      I := FPos;
      while I <= Length(FText) do
      begin
        { inside of quotes the other characters do not count }
        if (Quote <> #0) then
        begin
          if FText[I] = Quote then
            Quote := #0;
        end
        else if (FText[I] = '"') or (FText[I] = '''') then
          Quote := FText[I]
        else if FText[I] = '[' then
          Inc(Depth)
        else if FText[I] = ']' then
          Dec(Depth)
        else if (FText[I] = '>') and (Depth <= 0) then
          Break;
        Inc(I);
      end;
      if I > Length(FText) then
        raise EPlistError.Create('Invalid file');
      if Pos('<!ENTITY', Copy(FText, StartPos, I - StartPos + 1)) > 0 then
        raise EPlistError.Create(
          'XML entity declarations are not supported in plist files');
      FPos := I + 1;
      Continue;
    end;
    { the end of an element }
    if Copy(Rest, 1, 2) = '</' then
    begin
      FPos := FPos + 2;
      Result.Name := ParseName;
      { blanks may stand behind the name }
      while (FPos <= Length(FText)) and (FText[FPos] <> '>') do
        Inc(FPos);
      if FPos > Length(FText) then
        raise EPlistError.Create('Invalid file');
      Inc(FPos);
      Result.Kind := xeEnd;
      Result.Line := LineAt(StartPos);
      Exit;
    end;
    { start or self-closing tag }
    Inc(FPos);
    Result.Name := ParseName;
    if Result.Name = '' then
      raise EPlistError.Create('Invalid file');
    Quote := #0;
    I := FPos;
    ClosePos := -1;
    { the end of the tag, but not one inside of quotes }
    while I <= Length(FText) do
    begin
      if Quote <> #0 then
      begin
        if FText[I] = Quote then
          Quote := #0;
      end
      else if (FText[I] = '"') or (FText[I] = '''') then
        Quote := FText[I]
      else if FText[I] = '>' then
      begin
        ClosePos := I;
        Break;
      end;
      Inc(I);
    end;
    if ClosePos < 0 then
      raise EPlistError.Create('Invalid file');
    Result.Kind := xeStart;
    I := ClosePos - 1;
    { go back over blanks }
    while (I > FPos) and ((FText[I] = ' ') or (FText[I] = #9) or
      (FText[I] = #10) or (FText[I] = #13)) do
      Dec(I);
    if (I >= FPos) and (FText[I] = '/') then
      Result.Kind := xeSelfClose;
    FPos := ClosePos + 1;
    Result.Line := LineAt(StartPos);
    Exit;
  end;
end;

{ ---- XML recursive parser ---- }

function NextNonText(Scan: TPlistXmlScanner): TXmlEvent;
begin
  Result := Scan.NextEvent;
  { text between the elements has no meaning }
  while Result.Kind = xeText do
    Result := Scan.NextEvent;
end;

function CollectText(Scan: TPlistXmlScanner;
  const EndName: string; EndLine: Integer): string;
var
  Ev: TXmlEvent;
begin
  Result := '';
  while True do
  begin
    Ev := Scan.NextEvent;
    case Ev.Kind of
      { can come in several parts }
      xeText: Result := Result + Ev.Text;
      xeEnd:
        if Ev.Name = EndName then
          Exit
        else
          raise EPlistError.Create(Format(
            'unexpected element at line %d', [Ev.Line]));
      xeEof:
        raise EPlistError.Create('Invalid file');
    else
      raise EPlistError.Create(Format(
        'unexpected element at line %d', [Ev.Line]));
    end;
  end;
  { only so that the compiler does not warn }
  EndLine := EndLine;
end;

function ParsePlistValueFromEvent(Scan: TPlistXmlScanner;
  First: TXmlEvent): TPlistValue; forward;

function ParsePlistValue(Scan: TPlistXmlScanner): TPlistValue;
var
  Ev: TXmlEvent;
begin
  Ev := NextNonText(Scan);
  if Ev.Kind = xeEof then
    raise EPlistError.Create('Invalid file');
  if Ev.Kind = xeEnd then
    raise EPlistError.Create(Format(
      'unexpected element at line %d', [Ev.Line]));
  Result := ParsePlistValueFromEvent(Scan, Ev);
end;

function ParsePlistValueFromEvent(Scan: TPlistXmlScanner;
  First: TXmlEvent): TPlistValue;
var
  Ev: TXmlEvent;
  KeyText, Raw: string;
  Item: TPlistValue;
  SelfClosed: Boolean;
begin
  { like <true/> }
  SelfClosed := First.Kind = xeSelfClose;
  if SelfClosed or (First.Kind = xeStart) then
  begin
    if First.Name = 'dict' then
    begin
      Result := PlistDict;
      if SelfClosed then
        Exit;
      while True do
      begin
        { first the key }
        Ev := NextNonText(Scan);
        if Ev.Kind = xeEnd then
        begin
          if Ev.Name = 'dict' then
            Exit
          else
            raise EPlistError.Create(Format(
              'unexpected element at line %d', [Ev.Line]));
        end;
        if Ev.Kind = xeEof then
          raise EPlistError.Create('Invalid file');
        if Ev.Name <> 'key' then
          raise EPlistError.Create(Format(
            'unexpected element at line %d', [Ev.Line]));
        if Ev.Kind = xeSelfClose then
          KeyText := ''
        else
          KeyText := CollectText(Scan, 'key', Ev.Line);
        { then the value }
        Ev := NextNonText(Scan);
        if (Ev.Kind = xeEnd) and (Ev.Name = 'dict') then
          raise EPlistError.Create(Format(
            'missing value for key ''%s'' at line %d',
            [KeyText, Ev.Line]));
        if Ev.Kind = xeEof then
          raise EPlistError.Create('Invalid file');
        Item := ParsePlistValueFromEvent(Scan, Ev);
        PlistDictSet(Result, KeyText, Item);
      end;
    end
    else if First.Name = 'array' then
    begin
      Result := PlistArray;
      { it has no end tag of its own }
      if SelfClosed then
        Exit;
      while True do
      begin
        Ev := NextNonText(Scan);
        if Ev.Kind = xeEnd then
        begin
          if Ev.Name = 'array' then
            Exit
          else
            raise EPlistError.Create(Format(
              'unexpected element at line %d', [Ev.Line]));
        end;
        if Ev.Kind = xeEof then
          raise EPlistError.Create('Invalid file');
        Item := ParsePlistValueFromEvent(Scan, Ev);
        PlistArrayAppend(Result, Item);
      end;
    end
    else if First.Name = 'string' then
    begin
      if SelfClosed then
        Result := PlistString('')
      else
        Result := PlistString(CollectText(Scan, 'string', First.Line));
    end
    else if First.Name = 'integer' then
    begin
      if SelfClosed then
        Raw := ''
      else
        Raw := CollectText(Scan, 'integer', First.Line);
      Result := PlistInt(ParsePlistIntText(Raw));
    end
    else if First.Name = 'real' then
    begin
      if SelfClosed then
        Raw := ''
      else
        Raw := CollectText(Scan, 'real', First.Line);
      Result := PlistFloat(ParsePlistRealText(Raw));
    end
    else if First.Name = 'data' then
    begin
      if SelfClosed then
        Raw := ''
      else
        Raw := CollectText(Scan, 'data', First.Line);
      Result := PlistData(DecodeBase64Loose(Raw));
    end
    else if First.Name = 'date' then
    begin
      if SelfClosed then
        Raw := ''
      else
        Raw := CollectText(Scan, 'date', First.Line);
      Result := PlistDate(ParsePlistDateText(Raw));
    end
    else if First.Name = 'true' then
    begin
      if not SelfClosed then
        CollectText(Scan, 'true', First.Line);
      Result := PlistBool(True);
    end
    else if First.Name = 'false' then
    begin
      if not SelfClosed then
        CollectText(Scan, 'false', First.Line);
      Result := PlistBool(False);
    end
    else
      raise EPlistError.Create(Format(
        'unexpected element at line %d', [First.Line]));
  end
  else
    raise EPlistError.Create('Invalid file');
end;

function ParsePlistXmlText(const Text: string): TPlistValue;
var
  Scan: TPlistXmlScanner;
  Ev: TXmlEvent;
begin
  Scan := TPlistXmlScanner.Create(Text);
  try
    Ev := NextNonText(Scan);
    if Ev.Kind = xeEof then
      raise EPlistError.Create('Invalid file');
    if (Ev.Kind = xeEnd) then
      raise EPlistError.Create('Invalid file');
    { usually all stands in it }
    if Ev.Name = 'plist' then
    begin
      if Ev.Kind = xeSelfClose then
      begin
        Result := PlistNull;
        Exit;
      end;
      Result := ParsePlistValue(Scan);
      { nothing may follow the value }
      Ev := NextNonText(Scan);
      if (Ev.Kind <> xeEnd) or (Ev.Name <> 'plist') then
        raise EPlistError.Create('Invalid file');
    end
    else
      { a value alone is good too }
      Result := ParsePlistValueFromEvent(Scan, Ev);
  finally
    Scan.Free;
  end;
end;

{ ---- XML writer ---- }

function PlistEscape(const S: string): string;
var
  I: Integer;
  B: Byte;
begin
  for I := 1 to Length(S) do
  begin
    B := Byte(S[I]);
    { XML cannot hold these }
    if (B < $20) and (S[I] <> #9) and (S[I] <> #10) and
      (S[I] <> #13) then
      raise EPlistError.Create(
        'strings can''t contain control characters; use bytes instead');
  end;
  { one line end for all three forms }
  Result := StringReplace(S, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
  { first the &, as the others make new ones }
  Result := StringReplace(Result, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
end;

procedure XmlLine(var OutText: string; Level: Integer;
  const Line: string);
begin
  if Line <> '' then
    OutText := OutText + StringOfChar(#9, Level) + Line;
  OutText := OutText + #10;
end;

function SortedKeyIndices(const V: TPlistValue;
  SortKeys: Boolean): TIntArray;
var
  I, J, Tmp: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Keys));
  { the order of the dictionary itself }
  for I := 0 to High(V.Keys) do
    Result[I] := I;
  { a simple sort is enough for a few keys }
  if SortKeys then
    for I := 0 to High(Result) do
      for J := I + 1 to High(Result) do
        if V.Keys[Result[J]] < V.Keys[Result[I]] then
        begin
          Tmp := Result[I];
          Result[I] := Result[J];
          Result[J] := Tmp;
        end;
end;

function PlistKindName(K: TPlistKind): string;
begin
  case K of
    pkDict: Result := 'dict';
    pkArray: Result := 'array';
    pkString: Result := 'str';
    pkInt: Result := 'int';
    pkFloat: Result := 'float';
    pkBool: Result := 'bool';
    pkData: Result := 'bytes';
    pkDate: Result := 'datetime';
    pkUID: Result := 'UID';
  else
    Result := 'NoneType';
  end;
end;

procedure WriteXmlValue(const V: TPlistValue;
  Level: Integer; SortKeys: Boolean; var OutText: string);
var
  I, Idx, MaxLen, ChunkBytes, Pos: Integer;
  Encoded: string;
  LineText: string;
  Order: array of Integer;
  Cnt: Integer;
begin
  case V.Kind of
    pkString:
      XmlLine(OutText, Level,
        '<string>' + PlistEscape(V.StringValue) + '</string>');
    pkBool:
      if V.BoolValue then
        XmlLine(OutText, Level, '<true/>')
      else
        XmlLine(OutText, Level, '<false/>');
    pkInt:
      XmlLine(OutText, Level,
        '<integer>' + IntToStr(V.IntValue) + '</integer>');
    pkFloat:
      XmlLine(OutText, Level,
        '<real>' + Json.PythonFloatRepr(V.FloatValue) + '</real>');
    pkDate:
      XmlLine(OutText, Level,
        '<date>' + DateTextToSecondsPart(V.DateValue) + '</date>');
    pkData:
    begin
      XmlLine(OutText, Level, '<data>');
      { lines get shorter the deeper they stand }
      MaxLen := 76 - 8 * Level;
      if MaxLen < 16 then
        MaxLen := 16;
      { four letters hold three bytes }
      ChunkBytes := (MaxLen div 4) * 3;
      Pos := 0;
      while Pos < Length(V.DataValue) do
      begin
        Cnt := ChunkBytes;
        if Pos + Cnt > Length(V.DataValue) then
          Cnt := Length(V.DataValue) - Pos;
        Encoded := EncodeBase64Chunk(V.DataValue, Pos, Cnt);
        LineText := Encoded;
        XmlLine(OutText, Level, LineText);
        Inc(Pos, ChunkBytes);
      end;
      XmlLine(OutText, Level, '</data>');
    end;
    pkDict:
    begin
      if Length(V.Keys) = 0 then
        XmlLine(OutText, Level, '<dict/>')
      else
      begin
        XmlLine(OutText, Level, '<dict>');
        Order := SortedKeyIndices(V, SortKeys);
        for I := 0 to High(Order) do
        begin
          Idx := Order[I];
          XmlLine(OutText, Level + 1,
            '<key>' + PlistEscape(V.Keys[Idx]) + '</key>');
          WriteXmlValue(V.DictValues[Idx], Level + 1,
            SortKeys, OutText);
        end;
        XmlLine(OutText, Level, '</dict>');
      end;
    end;
    pkArray:
    begin
      if Length(V.Items) = 0 then
        XmlLine(OutText, Level, '<array/>')
      else
      begin
        XmlLine(OutText, Level, '<array>');
        for I := 0 to High(V.Items) do
          WriteXmlValue(V.Items[I], Level + 1, SortKeys, OutText);
        XmlLine(OutText, Level, '</array>');
      end;
    end;
  { XML has nothing for null and UID }
  else
    raise EPlistError.Create(Format(
      'unsupported type: %s', [PlistKindName(V.Kind)]));
  end;
end;

function PlistDumpToText(const V: TPlistValue;
  SortKeys: Boolean): string;
begin
  Result := PlistHeader;
  XmlLine(Result, 0, '<plist version="1.0">');
  WriteXmlValue(V, 0, SortKeys, Result);
  XmlLine(Result, 0, '</plist>');
end;

{ ---- binary writer ---- }

type
  TFlatEntry = record
    Val: TPlistValue;
    ChildRefs: array of Integer;
  end;

  TFlatArray = array of TFlatEntry;

var
  FlatList: TFlatArray;
  FlatKeys: TStringArray;
  FlatRefNums: array of Integer;
  FlatSortKeys: Boolean;
  NanCounter: Integer;

function UInt64ToStr(V: UInt64): string;
var
  Digits: string;
begin
  if V = 0 then
    Exit('0');
  Digits := '';
  while V > 0 do
  begin
    Digits := Char(Ord('0') + Integer(V mod 10)) + Digits;
    V := V div 10;
  end;
  Result := Digits;
end;

function ScalarKey(const V: TPlistValue;
  out IsScalar: Boolean): string;
var
  Micros: Int64;
  Bits: UInt64;
begin
  Result := '';
  IsScalar := True;
  { a letter for the kind, so two kinds never have the same key }
  case V.Kind of
    pkString:
      Result := 'S' + IntToStr(Length(V.StringValue)) + ':' +
        V.StringValue;
    pkInt:
      Result := 'I' + IntToStr(V.IntValue);
    pkFloat:
    begin
      if MathX.IsNaN(V.FloatValue) then
      begin
        { one NaN is never equal to another }
        Inc(NanCounter);
        Result := 'Fnan#' + IntToStr(NanCounter);
      end
      { 0.0 and -0.0 count as the same }
      else if V.FloatValue = 0 then
        Result := 'F' + HexStr(UInt64(0), 16)
      else
      begin
        Move(V.FloatValue, Bits, SizeOf(Bits));
        Result := 'F' + HexStr(Bits, 16);
      end;
    end;
    pkBool:
      if V.BoolValue then
        Result := 'B1'
      else
        Result := 'B0';
    pkData:
      Result := 'D' + IntToStr(Length(V.DataValue)) + ':' +
        BytesToString(V.DataValue);
    pkDate:
    begin
      { the same moment can be written in two ways }
      if DateTextToUnixMicros(V.DateValue, Micros) then
        Result := 'T' + IntToStr(Micros)
      else
        Result := 'T' + V.DateValue;
    end;
    pkUID:
      Result := 'U' + UInt64ToStr(V.UIDValue);
    pkNull:
      Result := 'N';
  else
    IsScalar := False;
  end;
end;


function FindScalarRef(const Key: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FlatKeys) do
    if FlatKeys[I] = Key then
      Exit(I);
end;

function FlattenValue(const V: TPlistValue): Integer;
var
  Key: string;
  IsScalar: Boolean;
  Idx, I: Integer;
  Order: array of Integer;
  KeyRefs, ValRefs: array of Integer;
begin
  Key := ScalarKey(V, IsScalar);
  if IsScalar then
  begin
    { each value is written only once }
    Idx := FindScalarRef(Key);
    if Idx >= 0 then
      Exit(Idx);
  end;
  { its place comes before those of its parts }
  Result := Length(FlatList);
  SetLength(FlatList, Result + 1);
  SetLength(FlatKeys, Result + 1);
  FlatList[Result].Val := V;
  FlatList[Result].ChildRefs := nil;
  if IsScalar then
    FlatKeys[Result] := Key
  else
    FlatKeys[Result] := '';
  if V.Kind = pkDict then
  begin
    Order := SortedKeyIndices(V, FlatSortKeys);
    SetLength(KeyRefs, Length(Order));
    SetLength(ValRefs, Length(Order));
    { first all keys, then all values }
    for I := 0 to High(Order) do
      KeyRefs[I] := FlattenValue(PlistString(V.Keys[Order[I]]));
    for I := 0 to High(Order) do
      ValRefs[I] := FlattenValue(V.DictValues[Order[I]]);
    SetLength(FlatList[Result].ChildRefs,
      Length(KeyRefs) + Length(ValRefs));
    for I := 0 to High(KeyRefs) do
      FlatList[Result].ChildRefs[I] := KeyRefs[I];
    for I := 0 to High(ValRefs) do
      FlatList[Result].ChildRefs[Length(KeyRefs) + I] :=
        ValRefs[I];
  end
  else if V.Kind = pkArray then
  begin
    { the numbers of its parts }
    SetLength(FlatList[Result].ChildRefs, Length(V.Items));
    for I := 0 to High(V.Items) do
      FlatList[Result].ChildRefs[I] :=
        FlattenValue(V.Items[I]);
  end;
end;

function CountToSize(Count: UInt64): Integer;
begin
  { how many bytes a number needs }
  if Count < 256 then
    Result := 1
  else if Count < 65536 then
    Result := 2
  else if Count < 4294967296 then
    Result := 4
  else
    Result := 8;
end;

procedure BinWriteSize(var OutBytes: TByteArray;
  Token: Byte; Size: UInt64);
begin
  { a small size fits into the first byte }
  if Size < 15 then
    AppendByte(OutBytes, Token or Byte(Size))
  else if Size < 256 then
  begin
    { 15 says that a number follows }
    AppendByte(OutBytes, Token or $0F);
    AppendByte(OutBytes, $10);
    AppendByte(OutBytes, Byte(Size));
  end
  else if Size < 65536 then
  begin
    AppendByte(OutBytes, Token or $0F);
    AppendByte(OutBytes, $11);
    AppendUIntBE(OutBytes, Size, 2);
  end
  else if Size < 4294967296 then
  begin
    AppendByte(OutBytes, Token or $0F);
    AppendByte(OutBytes, $12);
    AppendUIntBE(OutBytes, Size, 4);
  end
  else
  begin
    AppendByte(OutBytes, Token or $0F);
    AppendByte(OutBytes, $13);
    AppendUIntBE(OutBytes, Size, 8);
  end;
end;

function PlistDumpToBytes(const V: TPlistValue;
  Binary: Boolean; SortKeys: Boolean): TByteArray;
var
  I, J, RefSize, OffsetSize, TopObject, OffsetTableOffset: Integer;
  Offsets: array of UInt64;
  Encoded: TByteArray;
  IsAscii: Boolean;
  Micros: Int64;
  Secs: Double;
  Bits: UInt64;
  Entry: TFlatEntry;
begin
  if not Binary then
  begin
    Result := StringToBytes(PlistDumpToText(V, SortKeys));
    Exit;
  end;
  FlatList := nil;
  FlatKeys := nil;
  FlatSortKeys := SortKeys;
  NanCounter := 0;
  { give each object a number }
  TopObject := FlattenValue(V);
  RefSize := CountToSize(UInt64(Length(FlatList)));
  SetLength(Offsets, Length(FlatList));
  Result := nil;
  AppendBytes(Result, StringToBytes('bplist00'));
  for I := 0 to High(FlatList) do
  begin
    Entry := FlatList[I];
    { where it starts }
    Offsets[I] := UInt64(Length(Result));
    case Entry.Val.Kind of
      pkNull: AppendByte(Result, $00);
      pkBool:
        if Entry.Val.BoolValue then
          AppendByte(Result, $09)
        else
          AppendByte(Result, $08);
      pkInt:
        { negative numbers always have 8 bytes }
        if Entry.Val.IntValue < 0 then
        begin
          AppendByte(Result, $13);
          AppendUIntBE(Result,
            UInt64(Entry.Val.IntValue), 8);
        end
        { else as few as possible }
        else if Entry.Val.IntValue < 256 then
        begin
          AppendByte(Result, $10);
          AppendByte(Result, Byte(Entry.Val.IntValue));
        end
        else if Entry.Val.IntValue < 65536 then
        begin
          AppendByte(Result, $11);
          AppendUIntBE(Result, UInt64(Entry.Val.IntValue), 2);
        end
        else if Entry.Val.IntValue < 4294967296 then
        begin
          AppendByte(Result, $12);
          AppendUIntBE(Result, UInt64(Entry.Val.IntValue), 4);
        end
        else
        begin
          AppendByte(Result, $13);
          AppendUIntBE(Result, UInt64(Entry.Val.IntValue), 8);
        end;
      pkFloat:
      begin
        { the number 8 as a power of 2 }
        AppendByte(Result, $23);
        Move(Entry.Val.FloatValue, Bits, SizeOf(Bits));
        AppendUIntBE(Result, Bits, 8);
      end;
      pkDate:
      begin
        if not DateTextToUnixMicros(Entry.Val.DateValue, Micros) then
          raise EPlistError.Create(Format(
            'invalid date string: %s',
            [PyReprStr(Entry.Val.DateValue)]));
        AppendByte(Result, $33);
        { the time counts from 2001 }
        Secs := Double(Micros -
          Int64(978307200) * 1000000) / 1000000.0;
        Move(Secs, Bits, SizeOf(Bits));
        AppendUIntBE(Result, Bits, 8);
      end;
      pkData:
      begin
        BinWriteSize(Result, $40,
          UInt64(Length(Entry.Val.DataValue)));
        AppendBytes(Result, Entry.Val.DataValue);
      end;
      pkString:
      begin
        Encoded := Utf8ToUtf16BE(Entry.Val.StringValue, IsAscii);
        if IsAscii then
        begin
          { one byte for each character }
          BinWriteSize(Result, $50, UInt64(Length(Encoded)));
          AppendBytes(Result, Encoded);
        end
        else
        begin
          { two bytes for each unit }
          BinWriteSize(Result, $60, UInt64(Length(Encoded) div 2));
          AppendBytes(Result, Encoded);
        end;
      end;
      pkUID:
      begin
        { the low digit is the number of bytes minus 1 }
        if Entry.Val.UIDValue < 256 then
        begin
          AppendByte(Result, $80);
          AppendByte(Result, Byte(Entry.Val.UIDValue));
        end
        else if Entry.Val.UIDValue < 65536 then
        begin
          AppendByte(Result, $81);
          AppendUIntBE(Result, Entry.Val.UIDValue, 2);
        end
        else if Entry.Val.UIDValue < 4294967296 then
        begin
          AppendByte(Result, $83);
          AppendUIntBE(Result, Entry.Val.UIDValue, 4);
        end
        else
        begin
          AppendByte(Result, $87);
          AppendUIntBE(Result, Entry.Val.UIDValue, 8);
        end;
      end;
      pkArray:
      begin
        { the size, then the numbers of its parts }
        BinWriteSize(Result, $A0,
          UInt64(Length(Entry.ChildRefs)));
        for J := 0 to High(Entry.ChildRefs) do
          AppendUIntBE(Result,
            UInt64(Entry.ChildRefs[J]), RefSize);
      end;
      pkDict:
      begin
        { the size counts pairs }
        BinWriteSize(Result, $D0,
          UInt64(Length(Entry.ChildRefs) div 2));
        for J := 0 to High(Entry.ChildRefs) do
          AppendUIntBE(Result,
            UInt64(Entry.ChildRefs[J]), RefSize);
      end;
    else
      raise EPlistError.Create(Format(
        'unsupported type: %s', [PlistKindName(Entry.Val.Kind)]));
    end;
  end;
  OffsetTableOffset := Length(Result);
  OffsetSize := CountToSize(UInt64(OffsetTableOffset));
  { the table with the places of all objects }
  for I := 0 to High(Offsets) do
    AppendUIntBE(Result, Offsets[I], OffsetSize);
  { the last 32 bytes say how to read the rest }
  for I := 1 to 5 do
    AppendByte(Result, 0);
  { the sort version, which is not used }
  AppendByte(Result, 0);
  AppendByte(Result, Byte(OffsetSize));
  AppendByte(Result, Byte(RefSize));
  AppendUIntBE(Result, UInt64(Length(FlatList)), 8);
  AppendUIntBE(Result, UInt64(TopObject), 8);
  AppendUIntBE(Result, UInt64(OffsetTableOffset), 8);
end;

{ ---- binary parser ---- }

var
  BinData: TByteArray;
  BinOffsets: array of UInt64;
  BinObjects: array of TPlistValue;
  BinState: array of Integer; { 0 unread, 1 reading, 2 done }
  BinNumObjects: UInt64;
  BinRefSize: Integer;

function BinInvalid: EPlistError;
begin
  Result := EPlistError.Create('Invalid file');
end;

function BinReadBytes(Pos: Integer; Count: Integer): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  { all bytes must be there }
  if (Pos < 0) or (Count < 0) or
    (Pos + Count > Length(BinData)) then
    raise BinInvalid;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := BinData[Pos + I];
end;

function BinReadUIntBE(Pos: Integer; Count: Integer): UInt64;
var
  I: Integer;
begin
  Result := 0;
  { more do not fit }
  if Count > 8 then
    raise BinInvalid;
  for I := 0 to Count - 1 do
  begin
    if (Pos + I < 0) or (Pos + I >= Length(BinData)) then
      raise BinInvalid;
    Result := (Result shl 8) or BinData[Pos + I];
  end;
end;

function BinGetSize(var Pos: Integer; TokenL: Integer): UInt64;
var
  M, S: Integer;
begin
  if TokenL = $0F then
  begin
    if Pos >= Length(BinData) then
      raise BinInvalid;
    { the size of the number, as a power of 2 }
    M := BinData[Pos] and $03;
    Inc(Pos);
    S := 1 shl M;
    Result := BinReadUIntBE(Pos, S);
    Inc(Pos, S);
  end
  else
    Result := UInt64(TokenL);
end;

function BinReadObject(Ref: Integer): TPlistValue; forward;

function BinReadRefs(Pos: Integer; Count: UInt64;
  out Refs: TIntArray): Integer;
var
  I: Integer;
begin
  { far too many, so the file is broken }
  if Count > 100000000 then
    raise BinInvalid;
  SetLength(Refs, Integer(Count));
  for I := 0 to Integer(Count) - 1 do
    Refs[I] := Integer(BinReadUIntBE(
      Pos + I * BinRefSize, BinRefSize));
  Result := Pos + Integer(Count) * BinRefSize;
end;

function BinReadObject(Ref: Integer): TPlistValue;
var
  Offset, Pos, Token, TokenH, TokenL, NBytes, I: Integer;
  Size, UV: UInt64;
  Raw: TByteArray;
  KeyRefs, ValRefs: array of Integer;
  KeyVal, ItemVal: TPlistValue;
  F: Double;
  FSingle: Single;
  SingleBits: UInt32;
  Bits: UInt64;
  Micros, UnixMicros: Int64;
  SignedVal: Int64;
begin
  if (Ref < 0) or (UInt64(Ref) >= BinNumObjects) then
    raise BinInvalid;
  { read before, as several places can point to it }
  if BinState[Ref] = 2 then
    Exit(BinObjects[Ref]);
  { it holds itself }
  if BinState[Ref] = 1 then
    raise EPlistError.Create(
      'cyclic object reference in binary plist (documented subset)');
  BinState[Ref] := 1;
  Offset := Integer(BinOffsets[Ref]);
  if (Offset < 0) or (Offset >= Length(BinData)) then
    raise BinInvalid;
  Pos := Offset;
  Token := BinData[Pos];
  Inc(Pos);
  { the high half is the kind, the low half the size }
  TokenH := Token and $F0;
  TokenL := Token and $0F;
  case Token of
    $00: Result := PlistNull;
    $08: Result := PlistBool(False);
    $09: Result := PlistBool(True);
    $0F: Result := PlistData(nil);
  else
    { a whole number }
    if TokenH = $10 then
    begin
      NBytes := 1 shl TokenL;
      if NBytes > 8 then
      begin
        Raw := BinReadBytes(Pos, NBytes);
        { a negative number }
        if Raw[0] and $80 <> 0 then
        begin
          if NBytes > 8 then
          begin
            { check sign-extended magnitude fits Int64 }
            I := 0;
            while (I < NBytes - 8) and (Raw[I] = $FF) do
              Inc(I);
            if I < NBytes - 8 then
              raise EPlistError.Create(
                'integer out of Int64 range (documented subset)');
          end;
          UV := BinReadUIntBE(Pos + NBytes - 8, 8);
          SignedVal := Int64(UV);
          Result := PlistInt(SignedVal);
        end
        else
        { only zeros in front, else it is too large }
        begin
          I := 0;
          while (I < NBytes - 8) and (Raw[I] = 0) do
            Inc(I);
          if I < NBytes - 8 then
            raise EPlistError.Create(
              'integer out of Int64 range (documented subset)');
          UV := BinReadUIntBE(Pos + NBytes - 8, 8);
          if UV > UInt64(9223372036854775807) then
            raise EPlistError.Create(
              'integer out of Int64 range (documented subset)');
          Result := PlistInt(Int64(UV));
        end;
      end
      { 8 bytes have a sign, shorter ones do not }
      else if TokenL >= 3 then
      begin
        UV := BinReadUIntBE(Pos, NBytes);
        Result := PlistInt(Int64(UV));
      end
      else
      begin
        UV := BinReadUIntBE(Pos, NBytes);
        if UV > UInt64(9223372036854775807) then
          raise EPlistError.Create(
            'integer out of Int64 range (documented subset)');
        Result := PlistInt(Int64(UV));
      end;
    end
    { a small floating point number }
    else if Token = $22 then
    begin
      SingleBits := UInt32(BinReadUIntBE(Pos, 4));
      Move(SingleBits, FSingle, SizeOf(FSingle));
      Result := PlistFloat(Double(FSingle));
    end
    { a usual one }
    else if Token = $23 then
    begin
      Bits := BinReadUIntBE(Pos, 8);
      Move(Bits, F, SizeOf(F));
      Result := PlistFloat(F);
    end
    { a date, in seconds from 2001 }
    else if Token = $33 then
    begin
      Bits := BinReadUIntBE(Pos, 8);
      Move(Bits, F, SizeOf(F));
      Micros := Round(F * 1000000.0);
      UnixMicros := Micros + Int64(978307200) * 1000000;
      Result := PlistDate(UnixMicrosToDateText(UnixMicros));
    end
    { bytes }
    else if TokenH = $40 then
    begin
      Size := BinGetSize(Pos, TokenL);
      if Size > UInt64(Length(BinData)) then
        raise BinInvalid;
      Raw := BinReadBytes(Pos, Integer(Size));
      Result := PlistData(Raw);
    end
    { plain ASCII }
    else if TokenH = $50 then
    begin
      Size := BinGetSize(Pos, TokenL);
      if Size > UInt64(Length(BinData)) then
        raise BinInvalid;
      Raw := BinReadBytes(Pos, Integer(Size));
      for I := 0 to High(Raw) do
        if Raw[I] >= $80 then
          raise BinInvalid;
      Result := PlistString(BytesToString(Raw));
    end
    { the size counts units of two bytes }
    else if TokenH = $60 then
    begin
      Size := BinGetSize(Pos, TokenL);
      if Size > UInt64(Length(BinData) div 2) then
        raise BinInvalid;
      Raw := BinReadBytes(Pos, Integer(Size) * 2);
      Result := PlistString(Utf16BEToUtf8(Raw));
    end
    { a UID }
    else if TokenH = $80 then
    begin
      NBytes := 1 + TokenL;
      if NBytes > 8 then
        raise BinInvalid;
      UV := BinReadUIntBE(Pos, NBytes);
      Result := PlistUID(UV);
    end
    { a list }
    else if TokenH = $A0 then
    begin
      Size := BinGetSize(Pos, TokenL);
      BinReadRefs(Pos, Size, KeyRefs);
      Result := PlistArray;
      BinObjects[Ref] := Result;
      { each part, which can be a list again }
      for I := 0 to High(KeyRefs) do
      begin
        ItemVal := BinReadObject(KeyRefs[I]);
        PlistArrayAppend(Result, ItemVal);
      end;
      { refresh stored copy after appends }
      BinObjects[Ref] := Result;
    end
    { a dictionary: first all keys, then all values }
    else if TokenH = $D0 then
    begin
      Size := BinGetSize(Pos, TokenL);
      Pos := BinReadRefs(Pos, Size, KeyRefs);
      BinReadRefs(Pos, Size, ValRefs);
      Result := PlistDict;
      BinObjects[Ref] := Result;
      for I := 0 to High(KeyRefs) do
      begin
        KeyVal := BinReadObject(KeyRefs[I]);
        if KeyVal.Kind <> pkString then
          raise BinInvalid;
        ItemVal := BinReadObject(ValRefs[I]);
        PlistDictSet(Result, KeyVal.StringValue, ItemVal);
      end;
      BinObjects[Ref] := Result;
    end
    else
      raise BinInvalid;
  end;
  BinObjects[Ref] := Result;
  BinState[Ref] := 2;
end;

function ParsePlistBinary(const Data: TByteArray): TPlistValue;
var
  TrailerPos, OffsetSize, TopObject, I: Integer;
  OffsetTableOffset, NumObjects: UInt64;
begin
  { the head, an object and the end of the file need this much }
  if Length(Data) < 40 then
    raise BinInvalid;
  if BytesToString(Copy(Data, 0, 8)) <> 'bplist00' then
    raise BinInvalid;
  BinData := Data;
  { the last 32 bytes say how to read the rest }
  TrailerPos := Length(Data) - 32;
  OffsetSize := Data[TrailerPos + 6];
  BinRefSize := Data[TrailerPos + 7];
  NumObjects := BinReadUIntBE(TrailerPos + 8, 8);
  TopObject := Integer(BinReadUIntBE(TrailerPos + 16, 8));
  OffsetTableOffset := BinReadUIntBE(TrailerPos + 24, 8);
  { each object needs at least one byte }
  if NumObjects > UInt64(Length(Data)) then
    raise BinInvalid;
  BinNumObjects := NumObjects;
  if OffsetSize = 0 then
    raise BinInvalid;
  SetLength(BinOffsets, Integer(NumObjects));
  { where each object starts }
  for I := 0 to Integer(NumObjects) - 1 do
    BinOffsets[I] := BinReadUIntBE(
      Integer(OffsetTableOffset) + I * OffsetSize, OffsetSize);
  SetLength(BinObjects, Integer(NumObjects));
  SetLength(BinState, Integer(NumObjects));
  for I := 0 to Integer(NumObjects) - 1 do
    BinState[I] := 0;
  { all others are read when they are needed }
  Result := BinReadObject(TopObject);
end;

{ ---- format detection / public load ---- }

function IsXmlPlistData(const Data: TByteArray): Boolean;
var
  S: string;
begin
  if Length(Data) >= 5 then
  begin
    S := BytesToString(Copy(Data, 0, Min(5, Length(Data))));
    if (Copy(S, 1, 5) = '<?xml') or (Copy(S, 1, 6) = '<plist') then
      Exit(True);
  end;
  if Length(Data) >= 6 then
  begin
    S := BytesToString(Copy(Data, 0, 6));
    if Copy(S, 1, 6) = '<plist' then
      Exit(True);
  end;
  { BOM-prefixed variants }
  if (Length(Data) >= 3) and (Data[0] = $EF) and
    (Data[1] = $BB) and (Data[2] = $BF) then
  begin
    if Length(Data) > 3 then
    begin
      S := BytesToString(Copy(Data, 3, Min(6, Length(Data) - 3)));
      Result := (Copy(S, 1, 5) = '<?xml') or
        (Copy(S, 1, 6) = '<plist');
      Exit;
    end;
  end;
  if Length(Data) >= 4 then
  begin
    { the marks of UTF-16 }
    if ((Data[0] = $FE) and (Data[1] = $FF)) or
      ((Data[0] = $FF) and (Data[1] = $FE)) then
      Exit(True);
  end;
  Result := False;
end;

function StripUtf8Bom(const Data: TByteArray): TByteArray;
begin
  if (Length(Data) >= 3) and (Data[0] = $EF) and
    (Data[1] = $BB) and (Data[2] = $BF) then
    Result := Copy(Data, 3, Length(Data) - 3)
  else
    Result := Data;
end;

function DecodeMaybeUtf16(const Data: TByteArray): string;
var
  Swapped: TByteArray;
  I: Integer;
begin
  { the low byte comes first, so turn each pair around }
  if (Length(Data) >= 2) and (Data[0] = $FF) and
    (Data[1] = $FE) then
  begin
    SetLength(Swapped, Length(Data) - 2);
    for I := 0 to (Length(Data) - 2) div 2 - 1 do
    begin
      Swapped[I * 2] := Data[2 + I * 2 + 1];
      Swapped[I * 2 + 1] := Data[2 + I * 2];
    end;
    Exit(Utf16BEToUtf8(Swapped));
  end;
  if (Length(Data) >= 2) and (Data[0] = $FE) and
    (Data[1] = $FF) then
    Exit(Utf16BEToUtf8(Copy(Data, 2, Length(Data) - 2)));
  Result := BytesToString(StripUtf8Bom(Data));
end;

function PlistLoadFromBytes(const Data: TByteArray): TPlistValue;
begin
  { the head tells the form }
  if (Length(Data) >= 8) and
    (BytesToString(Copy(Data, 0, 8)) = 'bplist00') then
    Exit(ParsePlistBinary(Data));
  if IsXmlPlistData(Data) then
    Exit(ParsePlistXmlText(DecodeMaybeUtf16(Data)));
  raise BinInvalid;
end;

function PlistLoadFromText(const XML: string): TPlistValue;
begin
  Result := ParsePlistXmlText(XML);
end;

function PlistLoadFromFile(const FileName: string): TPlistValue;
var
  Data: TByteArray;
begin
  if not FileExists(FileName) then
    raise EPlistError.Create(Format(
      '[Errno 2] No such file or directory: ''%s''',
      [FileName]));
  Data := ReadWholeFileBytes(FileName);
  Result := PlistLoadFromBytes(Data);
end;

procedure PlistDumpToFile(const V: TPlistValue;
  const FileName: string; Binary: Boolean;
  SortKeys: Boolean);
var
  FS: TFileStream;
  Data: TByteArray;
begin
  Data := PlistDumpToBytes(V, Binary, SortKeys);
  FS := TFileStream.Create(FileName, fmCreate);
  try
    if Length(Data) > 0 then
      FS.Write(Data[0], Length(Data));
  finally
    FS.Free;
  end;
end;

end.
