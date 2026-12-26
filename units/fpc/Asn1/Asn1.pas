unit Asn1;

{ Asn1 - the BER and DER encodings of ASN.1 (original design, from ITU-T
  X.690).

  Enough for what is built on it here: keys (Cryptography, SshKeys) and
  SNMP messages (Snmp). Encoders return the bytes of one value and are put
  together with +; a TAsn1Reader takes a value apart, item by item.

  Bytes are strings. Encoding is DER: definite lengths, shortest form.
  Reading takes BER with definite lengths; the indefinite form raises
  EAsn1Error, as do lengths past the end of the data.

  Not here: REAL, the character strings beyond their bytes, the times
  beyond their text, and a compiler for ASN.1 modules. }

{$mode objfpc}{$H+}{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

const
  ASN1_BOOLEAN = $01;
  ASN1_INTEGER = $02;
  ASN1_BIT_STRING = $03;
  ASN1_OCTET_STRING = $04;
  ASN1_NULL = $05;
  ASN1_OID = $06;
  ASN1_UTF8_STRING = $0C;
  ASN1_SEQUENCE = $30;
  ASN1_SET = $31;
  ASN1_PRINTABLE_STRING = $13;
  ASN1_IA5_STRING = $16;
  ASN1_UTC_TIME = $17;
  ASN1_GENERALIZED_TIME = $18;
  { classes and the constructed bit, to be added to a tag number below 31 }
  ASN1_CONSTRUCTED = $20;
  ASN1_APPLICATION = $40;
  ASN1_CONTEXT = $80;

type
  EAsn1Error = class(Exception);

  { Reads the items of an encoded value one after the other }
  TAsn1Reader = record
  private
    FData: string;
    FPos, FStop: SizeInt;     { next byte, and the first one after the data }
    procedure Header(out Tag: Byte; out Len: SizeInt; out Start: SizeInt);
  public
    function AtEnd: Boolean;
    { the tag of the next item, without reading it; 0 at the end }
    function PeekTag: Byte;
    { the contents of the next item, whatever it is }
    function Next(out Tag: Byte): string;
    { the next item with its tag and length }
    function NextRaw: string;
    { the contents of the next item, which must have this tag }
    function Expect(Tag: Byte): string;
    { a reader of the items inside the next one }
    function Enter(Tag: Byte = ASN1_SEQUENCE): TAsn1Reader;
    function ReadInteger: Int64;
    { an INTEGER of any size, without sign: big-endian, no leading zeros }
    function ReadUnsigned: string;
    function ReadOid: string;
    { a BIT STRING of whole bytes }
    function ReadBitString: string;
    { raises EAsn1Error if something is left }
    procedure Finish;
  end;

{ ---- Encoding ---- }

{ any value: tag, length, contents }
function EncodeTlv(Tag: Byte; const Contents: string): string;
function EncodeInteger(Value: Int64; Tag: Byte = ASN1_INTEGER): string;
{ a UInt64, as SNMP counters are }
function EncodeUInt64(Value: UInt64; Tag: Byte = ASN1_INTEGER): string;
{ an INTEGER of any size from big-endian bytes without sign }
function EncodeUnsigned(const Magnitude: string): string;
function EncodeBoolean(Value: Boolean): string;
function EncodeNull: string;
{ dotted numbers, as '1.2.840.113549.1.1.1'; a leading dot is allowed }
function EncodeOid(const Oid: string): string;
function EncodeOctets(const Data: string): string;
{ whole bytes }
function EncodeBitString(const Data: string): string;
function EncodeSequence(const Contents: string): string;
function EncodeSet(const Contents: string): string;

{ ---- Decoding ---- }

function NewReader(const Data: string): TAsn1Reader;
{ the contents of an INTEGER and of an OBJECT IDENTIFIER }
function IntegerValue(const Contents: string): Int64;
function UnsignedValue(const Contents: string): UInt64;
function OidValue(const Contents: string): string;

implementation

{ ---- Encoding ---- }

function EncodeLength(Len: SizeInt): string;
begin
  { the short form: the length itself in one byte }
  if Len < 128 then
    Exit(Chr(Len));
  Result := '';
  while Len > 0 do
  begin
    { the bytes of the length, the highest first }
    Result := Chr(Len and $FF) + Result;
    Len := Len shr 8;
  end;
  { the long form: the first bit set, and how many bytes follow }
  Result := Chr($80 or Length(Result)) + Result;
end;

function EncodeTlv(Tag: Byte; const Contents: string): string;
begin
  { tag, length, value }
  Result := Chr(Tag) + EncodeLength(Length(Contents)) + Contents;
end;

function EncodeInteger(Value: Int64; Tag: Byte): string;
var
  I, First: Integer;
  B: array[0..7] of Byte;
  S: string;
begin
  { all eight bytes in two's complement }
  for I := 7 downto 0 do
  begin
    B[I] := Value and $FF;
    { shifts the sign in from the left }
    Value := SarInt64(Value, 8);
  end;
  { leading bytes that only repeat the sign go }
  First := 0;
  { at least one byte must stay }
  while (First < 7) and (((B[First] = 0) and (B[First + 1] < $80)) or
    ((B[First] = $FF) and (B[First + 1] >= $80))) do
    Inc(First);
  S := '';
  for I := First to 7 do
    S := S + Chr(B[I]);
  Result := EncodeTlv(Tag, S);
end;

function EncodeUInt64(Value: UInt64; Tag: Byte): string;
var
  S: string;
begin
  S := '';
  { at least one byte, also for 0 }
  repeat
    S := Chr(Value and $FF) + S;
    Value := Value shr 8;
  until Value = 0;
  { a set first bit would mean a negative number }
  if Ord(S[1]) >= $80 then
    S := #0 + S;
  Result := EncodeTlv(Tag, S);
end;

function StripZeros(const S: string): string;
var
  I: SizeInt;
begin
  I := 1;
  while (I <= Length(S)) and (S[I] = #0) do
    Inc(I);
  Result := System.Copy(S, I, Length(S));
end;

function EncodeUnsigned(const Magnitude: string): string;
var
  S: string;
begin
  { DER wants the shortest form }
  S := StripZeros(Magnitude);
  { 0 needs one byte, and a set first bit a zero in front }
  if (S = '') or (Ord(S[1]) >= $80) then
    S := #0 + S;
  Result := EncodeTlv(ASN1_INTEGER, S);
end;

function EncodeBoolean(Value: Boolean): string;
begin
  if Value then
    { DER allows only this value for True }
    Result := EncodeTlv(ASN1_BOOLEAN, Chr($FF))
  else
    Result := EncodeTlv(ASN1_BOOLEAN, #0);
end;

function EncodeNull: string;
begin
  Result := EncodeTlv(ASN1_NULL, '');
end;

function Base128(Value: UInt64): string;
begin
  { seven bits in each byte, the last byte without the high bit }
  Result := Chr(Value and $7F);
  Value := Value shr 7;
  while Value > 0 do
  begin
    Result := Chr($80 or (Value and $7F)) + Result;
    Value := Value shr 7;
  end;
end;

function EncodeOid(const Oid: string): string;
var
  Text, Part, S: string;
  Parts: TStringArray;
  Numbers: array of UInt64;
  I: Integer;
  C: Char;
begin
  Text := Oid;
  { a dot in front, as Net-SNMP writes it, does no harm }
  if (Text <> '') and (Text[1] = '.') then
    System.Delete(Text, 1, 1);
  Parts := Text.Split(['.']);
  if Length(Parts) < 2 then
    raise EAsn1Error.CreateFmt('an OID has two numbers or more: ''%s''',
      [Oid]);
  Numbers := nil;
  SetLength(Numbers, Length(Parts));
  for I := 0 to High(Parts) do
  begin
    Part := Parts[I];
    if Part = '' then
      raise EAsn1Error.CreateFmt('invalid OID ''%s''', [Oid]);
    { no signs or spaces, which the conversion below would allow }
    for C in Part do
      if not (C in ['0'..'9']) then
        raise EAsn1Error.CreateFmt('invalid OID ''%s''', [Oid]);
    if not TryStrToQWord(Part, Numbers[I]) or
      (Numbers[I] > UInt64(High(Int64))) then
      raise EAsn1Error.CreateFmt('invalid OID ''%s''', [Oid]);
  end;
  { the first two numbers share one byte, so their range is limited }
  if (Numbers[0] > 2) or ((Numbers[0] < 2) and (Numbers[1] > 39)) then
    raise EAsn1Error.CreateFmt('invalid OID ''%s''', [Oid]);
  S := Base128(Numbers[0] * 40 + Numbers[1]);
  for I := 2 to High(Numbers) do
    S := S + Base128(Numbers[I]);
  Result := EncodeTlv(ASN1_OID, S);
end;

function EncodeOctets(const Data: string): string;
begin
  Result := EncodeTlv(ASN1_OCTET_STRING, Data);
end;

function EncodeBitString(const Data: string): string;
begin
  { the first byte tells how many bits at the end are not used }
  Result := EncodeTlv(ASN1_BIT_STRING, #0 + Data);
end;

function EncodeSequence(const Contents: string): string;
begin
  Result := EncodeTlv(ASN1_SEQUENCE, Contents);
end;

function EncodeSet(const Contents: string): string;
begin
  Result := EncodeTlv(ASN1_SET, Contents);
end;

{ ---- Decoding ---- }

function NewReader(const Data: string): TAsn1Reader;
begin
  Result.FData := Data;
  Result.FPos := 1;
  Result.FStop := Length(Data) + 1;
end;

function IntegerValue(const Contents: string): Int64;
var
  I: Integer;
  V: UInt64;
begin
  if (Contents = '') or (Length(Contents) > 8) then
    raise EAsn1Error.CreateFmt('INTEGER of %d bytes', [Length(Contents)]);
  V := 0;
  { begins with all bits set, so that the sign goes on to the left }
  if Ord(Contents[1]) >= $80 then
    V := High(UInt64);
  for I := 1 to Length(Contents) do
    { the highest byte is masked off first, so that the shift cannot overflow
      }
    V := ((V and UInt64($00FFFFFFFFFFFFFF)) shl 8) or Ord(Contents[I]);
  { only the meaning of the bits changes }
  {$PUSH}{$R-}{$Q-}
  Result := Int64(V);
  {$POP}
end;

function UnsignedValue(const Contents: string): UInt64;
var
  I: Integer;
  S: string;
begin
  { zeros in front do not count, so nine bytes with one zero fit }
  S := StripZeros(Contents);
  if (Contents = '') or (Length(S) > 8) then
    raise EAsn1Error.CreateFmt('INTEGER of %d bytes', [Length(Contents)]);
  Result := 0;
  for I := 1 to Length(S) do
    Result := (Result shl 8) or Ord(S[I]);
end;

function OidValue(const Contents: string): string;
var
  I: Integer;
  V: UInt64;
  First, Open: Boolean;
begin
  Result := '';
  First := True;
  { True while a number is not complete; no bytes at all are wrong, too }
  Open := True;
  V := 0;
  for I := 1 to Length(Contents) do
  begin
    { the next seven bits would not fit }
    if V > UInt64(High(Int64)) shr 7 then
      raise EAsn1Error.Create('number too large in an OID');
    V := (V shl 7) or UInt64(Ord(Contents[I]) and $7F);
    Open := Ord(Contents[I]) >= $80;
    if Open then
      Continue;
    if First then
    begin
      { the first two numbers share one: 40 times the first plus the second }
      if V < 80 then
        Result := UIntToStr(V div 40) + '.' + UIntToStr(V mod 40)
      else
        { a first number of 2 has no limit for the second one }
        Result := '2.' + UIntToStr(V - 80);
      First := False;
    end
    else
      Result := Result + '.' + UIntToStr(V);
    V := 0;
  end;
  if Open then
    raise EAsn1Error.Create('an OID ends inside a number');
end;

procedure TAsn1Reader.Header(out Tag: Byte; out Len: SizeInt;
  out Start: SizeInt);
var
  Count, I: Integer;
begin
  if FPos >= FStop then
    raise EAsn1Error.Create('the data has ended');
  { looks at the head only; the position does not move }
  Tag := Ord(FData[FPos]);
  { the number of such a tag would be in the bytes after it }
  if Tag and $1F = $1F then
    raise EAsn1Error.Create('tags above 30 are not supported');
  Start := FPos + 2;
  if Start > FStop then
    raise EAsn1Error.Create('the data ends inside a length');
  Len := Ord(FData[FPos + 1]);
  if Len = $80 then
    raise EAsn1Error.Create('indefinite lengths are not supported');
  { the long form }
  if Len > $80 then
  begin
    Count := Len and $7F;
    if Start + Count > FStop then
      raise EAsn1Error.Create('the data ends inside a length');
    Len := 0;
    for I := 0 to Count - 1 do
    begin
      { stops before the length overflows }
      if Len > MaxInt shr 8 then
        raise EAsn1Error.Create('a length runs past the end of the data');
      Len := (Len shl 8) or Ord(FData[Start + I]);
    end;
    Start := Start + Count;
  end;
  { in this order, as Start + Len could overflow }
  if Len > FStop - Start then
    raise EAsn1Error.Create('a length runs past the end of the data');
end;

function TAsn1Reader.AtEnd: Boolean;
begin
  Result := FPos >= FStop;
end;

function TAsn1Reader.PeekTag: Byte;
begin
  if AtEnd then
    Result := 0
  else
    Result := Ord(FData[FPos]);
end;

function TAsn1Reader.Next(out Tag: Byte): string;
var
  Len, Start: SizeInt;
begin
  Header(Tag, Len, Start);
  Result := System.Copy(FData, Start, Len);
  { behind the value }
  FPos := Start + Len;
end;

function TAsn1Reader.NextRaw: string;
var
  Tag: Byte;
  Len, Start: SizeInt;
begin
  Header(Tag, Len, Start);
  { with tag and length, as a signature needs it }
  Result := System.Copy(FData, FPos, Start + Len - FPos);
  FPos := Start + Len;
end;

function TAsn1Reader.Expect(Tag: Byte): string;
var
  Found: Byte;
begin
  { at the end, Next has the fitting error message }
  if (not AtEnd) and (PeekTag <> Tag) then
    raise EAsn1Error.CreateFmt('tag 0x%.2x where 0x%.2x was expected',
      [PeekTag, Tag]);
  Result := Next(Found);
end;

function TAsn1Reader.Enter(Tag: Byte): TAsn1Reader;
begin
  { the contents have a reader of their own }
  Result := NewReader(Expect(Tag));
end;

function TAsn1Reader.ReadInteger: Int64;
begin
  Result := IntegerValue(Expect(ASN1_INTEGER));
end;

function TAsn1Reader.ReadUnsigned: string;
begin
  Result := Expect(ASN1_INTEGER);
  { negative or empty }
  if (Result = '') or (Ord(Result[1]) >= $80) then
    raise EAsn1Error.Create('a positive INTEGER was expected');
  Result := StripZeros(Result);
end;

function TAsn1Reader.ReadOid: string;
begin
  Result := OidValue(Expect(ASN1_OID));
end;

function TAsn1Reader.ReadBitString: string;
begin
  Result := Expect(ASN1_BIT_STRING);
  { only whole bytes, as keys and signatures are }
  if (Result = '') or (Result[1] <> #0) then
    raise EAsn1Error.Create('a BIT STRING of whole bytes was expected');
  { the byte with the number of unused bits }
  System.Delete(Result, 1, 1);
end;

procedure TAsn1Reader.Finish;
begin
  { nothing may stand behind the last value }
  if not AtEnd then
    raise EAsn1Error.CreateFmt('%d bytes are left over', [FStop - FPos]);
end;

end.
