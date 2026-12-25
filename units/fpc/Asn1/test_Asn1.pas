program test_Asn1;

{ Console test runner for Asn1. Values against pyasn1 are in the test of
  Cryptography; these are the examples of X.690, the limits and the errors.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, TestKit, Asn1;

function Hex(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    Result := Result + LowerCase(IntToHex(Ord(C), 2));
end;

procedure Fails(const Data, Message, What: string);
var
  R: TAsn1Reader;
  Tag: Byte;
  Got: string;
begin
  Got := 'no error';
  R := Asn1.NewReader(Data);
  try
    R.Next(Tag);
  except
    on E: EAsn1Error do
      Got := E.Message;
  end;
  TestKit.CheckStr(Message, Got, What);
end;

procedure TestEncoding;
begin
  { X.690, 8.19.5 and 8.2 }
  TestKit.CheckStr('0603813403', Hex(Asn1.EncodeOid('2.100.3')), 'X.690 oid');
  TestKit.CheckStr('0101ff', Hex(Asn1.EncodeBoolean(True)), 'true');
  TestKit.CheckStr('010100', Hex(Asn1.EncodeBoolean(False)), 'false');
  TestKit.CheckStr('0500', Hex(Asn1.EncodeNull), 'null');
  TestKit.CheckStr('030300a1b2', Hex(Asn1.EncodeBitString(#$A1#$B2)), 'bits');
  TestKit.CheckStr('3005020103310' + '0', Hex(Asn1.EncodeSequence(
    Asn1.EncodeInteger(3) + Asn1.EncodeSet(''))), 'sequence');
  TestKit.CheckStr('41020080', Hex(Asn1.EncodeInteger(128,
    ASN1_APPLICATION or 1)), 'another tag');
  TestKit.CheckStr('020100', Hex(Asn1.EncodeUnsigned('')), 'unsigned zero');
  TestKit.CheckStr('02020080', Hex(Asn1.EncodeUnsigned(#0#0#$80)),
    'unsigned with a high bit');
  TestKit.CheckStr(Hex(Asn1.EncodeOid('1.3.6')), Hex(Asn1.EncodeOid('.1.3.6')),
    'leading dot');
end;

procedure TestReader;
var
  R, Inner: TAsn1Reader;
  Tag: Byte;
  Whole: string;
begin
  Whole := Asn1.EncodeSequence(Asn1.EncodeInteger(-5) +
    Asn1.EncodeOid('1.3.6.1') + Asn1.EncodeOctets('abc') +
    Asn1.EncodeBitString('xy') + Asn1.EncodeUnsigned(#$FF#1) +
    Asn1.EncodeNull) + Asn1.EncodeBoolean(True);
  R := Asn1.NewReader(Whole);
  TestKit.CheckInt(ASN1_SEQUENCE, R.PeekTag, 'peek');
  Inner := R.Enter;
  TestKit.CheckInt64(-5, Inner.ReadInteger, 'integer');
  TestKit.CheckStr('1.3.6.1', Inner.ReadOid, 'oid');
  TestKit.CheckStr('abc', Inner.Expect(ASN1_OCTET_STRING), 'octets');
  TestKit.CheckStr('xy', Inner.ReadBitString, 'bit string');
  TestKit.CheckStr('ff01', Hex(Inner.ReadUnsigned), 'unsigned');
  TestKit.CheckStr('0500', Hex(Inner.NextRaw), 'raw item');
  TestKit.Check(Inner.AtEnd, 'end of the sequence');
  TestKit.CheckInt(0, Inner.PeekTag, 'peek at the end');
  Inner.Finish;
  TestKit.CheckStr('ff', Hex(R.Next(Tag)), 'after the sequence');
  TestKit.CheckInt(ASN1_BOOLEAN, Tag, 'its tag');
  R := Asn1.NewReader(#4#$81#1'a');
  TestKit.CheckStr('a', R.Expect(ASN1_OCTET_STRING), 'long form of BER');
end;

procedure TestErrors;
var
  R: TAsn1Reader;
  Got, Bad: string;
begin
  Fails('', 'the data has ended', 'empty');
  Fails(#4, 'the data ends inside a length', 'no length');
  Fails(#4#5'ab', 'a length runs past the end of the data', 'short');
  Fails(#4#$82#1, 'the data ends inside a length', 'short length');
  Fails(#4#$84#$7F#$FF#$FF#$FF'a', 'a length runs past the end of the data',
    'huge');
  Fails(#4#$88#$FF#$FF#$FF#$FF#$FF#$FF#$FF#$FF'a',
    'a length runs past the end of the data', 'length beyond 64 bits');
  Fails(#$30#$80#0#0, 'indefinite lengths are not supported', 'indefinite');
  Fails(#$1F#1#0, 'tags above 30 are not supported', 'high tag');
  Got := '';
  R := Asn1.NewReader(#4#0);
  try
    R.ReadInteger;
  except
    on E: EAsn1Error do
      Got := E.Message;
  end;
  TestKit.CheckStr('tag 0x04 where 0x02 was expected', Got, 'wrong tag');
  Got := '';
  try
    R.Finish;
  except
    on E: EAsn1Error do
      Got := E.Message;
  end;
  TestKit.CheckStr('2 bytes are left over', Got, 'left over');
  { not a list in the for itself: FPC cuts its strings to one length }
  for Bad in TStringArray.Create('', '1', '1.', '1.2.x', '3.1', '1.40',
    '1..2', '1.-2', '1.2.99999999999999999999') do
  begin
    Got := 'accepted';
    try
      Asn1.EncodeOid(Bad);
    except
      on E: EAsn1Error do
        Got := 'refused';
    end;
    TestKit.CheckStr('refused', Got, 'oid ' + Bad);
  end;
  for Bad in TStringArray.Create('', #$86,
    #$81#$81#$81#$81#$81#$81#$81#$81#$81#$81#1) do
  begin
    Got := 'accepted';
    try
      Asn1.OidValue(Bad);
    except
      on E: EAsn1Error do
        Got := 'refused';
    end;
    TestKit.CheckStr('refused', Got, 'oid contents ' + Hex(Bad));
  end;
  Got := '';
  try
    Asn1.IntegerValue('123456789');
  except
    on E: EAsn1Error do
      Got := E.Message;
  end;
  TestKit.CheckStr('INTEGER of 9 bytes', Got, 'integer too large');
end;

begin
  TestEncoding;
  TestReader;
  TestErrors;
  Halt(TestKit.TestFinish);
end.
