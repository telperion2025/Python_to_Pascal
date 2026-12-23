unit Quopri;

{ Quopri - Free Pascal port of Python's quopri module.

  Translated from CPython Lib/quopri.py plus the binascii
  quoted-printable routines it delegates to (Modules/binascii.c
  b2a_qp/a2b_qp, 3.12 branch, SHA 40533a4), which are the
  implementation CPython actually runs. The encode/decode loops
  below transliterate the C loops (istext mode, as quopri always
  uses), including CRLF detection from the first newline,
  trailing-whitespace protection at line ends, soft line breaks
  at MAXLINESIZE, and the leading-dot quoting quirk. The pure
  Python fallback in quopri.py is not transliterated: it differs
  from the C routines (decode trailing-whitespace stripping,
  CRLF handling), and CPython's observable behavior is the C one.

  Documented FPC adaptations:
    - Python bytes become TByteArray (PyTypes, as in Base64X);
      string-returning helpers (QuoteByte) return ASCII strings.
    - encodestring/decodestring map to EncodeString/DecodeString;
      the stream forms encode/decode map to EncodeStream/
      DecodeStream over StreamX byte streams (read-all, transform,
      write - matching the C path's read-all behavior).
    - binascii's istext=False encode mode is not exposed (quopri
      never uses it); quote()/needsquoting() take a Byte instead
      of a one-byte bytes object. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, StreamX;

const
  MaxLineSize = 76;
  QpEscape: Byte = Ord('=');
  QpHexDigits: string = '0123456789ABCDEF';

function NeedsQuoting(B: Byte; Quotetabs, Header: Boolean): Boolean;
function QuoteByte(B: Byte): string;
function IsHexByte(B: Byte): Boolean;

function EncodeString(const Data: TByteArray;
  Quotetabs: Boolean = False; Header: Boolean = False): TByteArray;
function DecodeString(const Data: TByteArray;
  Header: Boolean = False): TByteArray;
procedure EncodeStream(var Input, Output: TByteStream;
  Quotetabs: Boolean; Header: Boolean = False);
procedure DecodeStream(var Input, Output: TByteStream;
  Header: Boolean = False);

implementation

function NeedsQuoting(B: Byte; Quotetabs, Header: Boolean): Boolean;
begin
  if (B = Ord(' ')) or (B = Ord(#9)) then
    Exit(Quotetabs);
  if B = Ord('_') then
    Exit(Header);
  Result := (B = QpEscape) or (B < Ord(' ')) or (B > Ord('~'));
end;

function QuoteByte(B: Byte): string;
begin
  Result := '=' + QpHexDigits[(B div 16) + 1] + QpHexDigits[(B mod 16) + 1];
end;

function IsHexByte(B: Byte): Boolean;
begin
  Result := ((B >= Ord('0')) and (B <= Ord('9'))) or
    ((B >= Ord('a')) and (B <= Ord('f'))) or
    ((B >= Ord('A')) and (B <= Ord('F')));
end;

function HexVal(B: Byte): Integer;
begin
  if (B >= Ord('0')) and (B <= Ord('9')) then
    Result := B - Ord('0')
  else if (B >= Ord('a')) and (B <= Ord('f')) then
    Result := B - Ord('a') + 10
  else
    Result := B - Ord('A') + 10;
end;

procedure AppendQpByte(var Buf: TByteArray; var OutLen: Integer; B: Byte);
begin
  if OutLen >= Length(Buf) then
    SetLength(Buf, (Length(Buf) * 2) + 16);
  Buf[OutLen] := B;
  Inc(OutLen);
end;

function EncodeString(const Data: TByteArray;
  Quotetabs: Boolean = False; Header: Boolean = False): TByteArray;
var
  Buf: TByteArray;
  DataLen, InPos, OutLen, LineLen, I: Integer;
  B, Ch: Byte;
  Crlf: Boolean;
  NeedQuote: Boolean;
  NextB: Byte;
begin
  DataLen := Length(Data);
  { Upper-bound presize; AppendQpByte grows if ever needed. }
  SetLength(Buf, (DataLen * 3) + (DataLen div 20) + 16);
  Crlf := False;
  for I := 0 to DataLen - 1 do
    if Data[I] = Ord(#10) then
    begin
      Crlf := (I > 0) and (Data[I - 1] = Ord(#13));
      Break;
    end;
  InPos := 0;
  OutLen := 0;
  LineLen := 0;
  while InPos < DataLen do
  begin
    B := Data[InPos];
    if InPos + 1 < DataLen then
      NextB := Data[InPos + 1]
    else
      NextB := 0;
    NeedQuote :=
      (B > 126) or
      (B = QpEscape) or
      (Header and (B = Ord('_'))) or
      ((B = Ord('.')) and (LineLen = 0) and
        ((InPos + 1 = DataLen) or (NextB = Ord(#10)) or
         (NextB = Ord(#13)) or (NextB = 0))) or
      (((B = Ord(#9)) or (B = Ord(' '))) and (InPos + 1 = DataLen)) or
      ((B < 33) and (B <> Ord(#13)) and (B <> Ord(#10)) and
        (Quotetabs or ((B <> Ord(#9)) and (B <> Ord(' ')))));
    if NeedQuote then
    begin
      if (LineLen + 3) >= MaxLineSize then
      begin
        AppendQpByte(Buf, OutLen, QpEscape);
        if Crlf then
          AppendQpByte(Buf, OutLen, Ord(#13));
        AppendQpByte(Buf, OutLen, Ord(#10));
        LineLen := 0;
      end;
      AppendQpByte(Buf, OutLen, QpEscape);
      AppendQpByte(Buf, OutLen, Byte(QpHexDigits[(B div 16) + 1]));
      AppendQpByte(Buf, OutLen, Byte(QpHexDigits[(B mod 16) + 1]));
      Inc(InPos);
      LineLen := LineLen + 3;
    end
    else if (B = Ord(#10)) or
      ((InPos + 1 < DataLen) and (B = Ord(#13)) and (NextB = Ord(#10))) then
    begin
      LineLen := 0;
      if OutLen > 0 then
      begin
        Ch := Buf[OutLen - 1];
        if (Ch = Ord(' ')) or (Ch = Ord(#9)) then
        begin
          Buf[OutLen - 1] := QpEscape;
          AppendQpByte(Buf, OutLen, Byte(QpHexDigits[(Ch div 16) + 1]));
          AppendQpByte(Buf, OutLen, Byte(QpHexDigits[(Ch mod 16) + 1]));
        end;
      end;
      if Crlf then
        AppendQpByte(Buf, OutLen, Ord(#13));
      AppendQpByte(Buf, OutLen, Ord(#10));
      if B = Ord(#13) then
        InPos := InPos + 2
      else
        Inc(InPos);
    end
    else
    begin
      if (InPos + 1 <> DataLen) and (NextB <> Ord(#10)) and
        ((LineLen + 1) >= MaxLineSize) then
      begin
        AppendQpByte(Buf, OutLen, QpEscape);
        if Crlf then
          AppendQpByte(Buf, OutLen, Ord(#13));
        AppendQpByte(Buf, OutLen, Ord(#10));
        LineLen := 0;
      end;
      Inc(LineLen);
      if Header and (B = Ord(' ')) then
      begin
        AppendQpByte(Buf, OutLen, Ord('_'));
        Inc(InPos);
      end
      else
      begin
        AppendQpByte(Buf, OutLen, B);
        Inc(InPos);
      end;
    end;
  end;
  SetLength(Buf, OutLen);
  Result := Buf;
end;

function DecodeString(const Data: TByteArray;
  Header: Boolean = False): TByteArray;
var
  Buf: TByteArray;
  DataLen, InPos, OutLen: Integer;
  B: Byte;
begin
  DataLen := Length(Data);
  SetLength(Buf, DataLen);
  InPos := 0;
  OutLen := 0;
  while InPos < DataLen do
  begin
    B := Data[InPos];
    if B = QpEscape then
    begin
      Inc(InPos);
      if InPos >= DataLen then
        Break;
      B := Data[InPos];
      if (B = Ord(#10)) or (B = Ord(#13)) then
      begin
        if B <> Ord(#10) then
          while (InPos < DataLen) and (Data[InPos] <> Ord(#10)) do
            Inc(InPos);
        if InPos < DataLen then
          Inc(InPos);
      end
      else if B = QpEscape then
      begin
        Buf[OutLen] := QpEscape;
        Inc(OutLen);
        Inc(InPos);
      end
      else if (InPos + 1 < DataLen) and IsHexByte(B) and
        IsHexByte(Data[InPos + 1]) then
      begin
        Buf[OutLen] := Byte((HexVal(B) shl 4) or HexVal(Data[InPos + 1]));
        Inc(OutLen);
        InPos := InPos + 2;
      end
      else
      begin
        Buf[OutLen] := QpEscape;
        Inc(OutLen);
      end;
    end
    else if Header and (B = Ord('_')) then
    begin
      Buf[OutLen] := Ord(' ');
      Inc(OutLen);
      Inc(InPos);
    end
    else
    begin
      Buf[OutLen] := B;
      Inc(OutLen);
      Inc(InPos);
    end;
  end;
  SetLength(Buf, OutLen);
  Result := Buf;
end;

procedure EncodeStream(var Input, Output: TByteStream;
  Quotetabs: Boolean; Header: Boolean = False);
var
  Data, Encoded: TByteArray;
begin
  StreamRead(Input, StreamAvailable(Input), Data);
  Encoded := EncodeString(Data, Quotetabs, Header);
  StreamWriteBytes(Output, Encoded);
end;

procedure DecodeStream(var Input, Output: TByteStream;
  Header: Boolean = False);
var
  Data, Decoded: TByteArray;
begin
  StreamRead(Input, StreamAvailable(Input), Data);
  Decoded := DecodeString(Data, Header);
  StreamWriteBytes(Output, Decoded);
end;

end.
