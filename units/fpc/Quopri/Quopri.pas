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
    - binascii's istext=False encode mode, which quopri never uses,
      is B2aQp of the Binascii unit.
    - The command line "python -m quopri" is QuopriMain, or
      QuopriOutput over TStream. quote()/needsquoting() take a Byte instead
      of a one-byte bytes object. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, StreamX;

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

{ main(), the command line: encodes or decodes the files of Args, or Input,
  to Output. ErrorText is what goes to standard error, and the result the
  exit status. }
function QuopriOutput(const Args: array of string; Input, Output: TStream;
  out ErrorText: string): Integer;
{ main() itself, over standard input and output; it ends the program after
  an error }
procedure QuopriMain;

implementation

uses
  GetOptX, PyErrors, PyIO;

{ needsquoting(): must this byte be written as = and two hex digits? }
function NeedsQuoting(B: Byte; Quotetabs, Header: Boolean): Boolean;
begin
  { a space or a tab only when asked for }
  if (B = Ord(' ')) or (B = Ord(#9)) then
    Exit(Quotetabs);
  { in a header an underscore stands for a space, so a real one is quoted }
  if B = Ord('_') then
    Exit(Header);
  { the equals sign itself, control characters and everything beyond ASCII }
  Result := (B = QpEscape) or (B < Ord(' ')) or (B > Ord('~'));
end;

{ the equals sign and two hex digits }
function QuoteByte(B: Byte): string;
begin
  Result := '=' + QpHexDigits[(B div 16) + 1] + QpHexDigits[(B mod 16) + 1];
end;

{ is it a hex digit, large or small? }
function IsHexByte(B: Byte): Boolean;
begin
  Result := ((B >= Ord('0')) and (B <= Ord('9'))) or
    ((B >= Ord('a')) and (B <= Ord('f'))) or
    ((B >= Ord('A')) and (B <= Ord('F')));
end;

{ the value of a hex digit }
function HexVal(B: Byte): Integer;
begin
  if (B >= Ord('0')) and (B <= Ord('9')) then
    Result := B - Ord('0')
  else if (B >= Ord('a')) and (B <= Ord('f')) then
    Result := B - Ord('a') + 10
  else
    Result := B - Ord('A') + 10;
end;

{ add one byte; OutLen counts the bytes in use, Buf may be longer }
procedure AppendQpByte(var Buf: TByteArray; var OutLen: Integer; B: Byte);
begin
  if OutLen >= Length(Buf) then
    { grow in large steps, so that this happens rarely }
    SetLength(Buf, (Length(Buf) * 2) + 16);
  Buf[OutLen] := B;
  Inc(OutLen);
end;

{ b2a_qp() of the binascii module }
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
  { the first line end decides which kind the new line ends get }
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
    { the byte at hand and the one after it }
    B := Data[InPos];
    if InPos + 1 < DataLen then
      NextB := Data[InPos + 1]
    else
      NextB := 0;
    { the reasons to quote: not ASCII, the equals sign, an underscore in a
      header, a point alone on a line, white space at the very end, a control
      character }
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
      { the line would become too long: end it softly, with = at its end }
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
      { three characters for one byte }
      LineLen := LineLen + 3;
    end
    else if (B = Ord(#10)) or
      ((InPos + 1 < DataLen) and (B = Ord(#13)) and (NextB = Ord(#10))) then
    begin
      { a real line end }
      LineLen := 0;
      if OutLen > 0 then
      begin
        { white space before a line end gets lost in mail, so it is quoted
          afterwards }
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
      { the line end had two bytes }
      if B = Ord(#13) then
        InPos := InPos + 2
      else
        Inc(InPos);
    end
    else
    begin
      { a plain byte; is the line full? }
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
        { the short way to write a space in a header }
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
  { cut off what was not used }
  SetLength(Buf, OutLen);
  Result := Buf;
end;

{ a2b_qp() of the binascii module }
function DecodeString(const Data: TByteArray;
  Header: Boolean = False): TByteArray;
var
  Buf: TByteArray;
  DataLen, InPos, OutLen: Integer;
  B: Byte;
begin
  DataLen := Length(Data);
  { the result is never longer than the text }
  SetLength(Buf, DataLen);
  InPos := 0;
  OutLen := 0;
  while InPos < DataLen do
  begin
    B := Data[InPos];
    if B = QpEscape then
    { something quoted follows }
    begin
      Inc(InPos);
      { an equals sign at the very end is dropped }
      if InPos >= DataLen then
        Break;
      B := Data[InPos];
      { a soft line end: the line goes on, nothing is written }
      if (B = Ord(#10)) or (B = Ord(#13)) then
      begin
        { after CR look for the LF }
        if B <> Ord(#10) then
          while (InPos < DataLen) and (Data[InPos] <> Ord(#10)) do
            Inc(InPos);
        if InPos < DataLen then
          Inc(InPos);
      end
      { a broken coder may write == for one equals sign }
      else if B = QpEscape then
      begin
        Buf[OutLen] := QpEscape;
        Inc(OutLen);
        Inc(InPos);
      end
      { two hex digits make one byte }
      else if (InPos + 1 < DataLen) and IsHexByte(B) and
        IsHexByte(Data[InPos + 1]) then
      begin
        Buf[OutLen] := Byte((HexVal(B) shl 4) or HexVal(Data[InPos + 1]));
        Inc(OutLen);
        InPos := InPos + 2;
      end
      else
      begin
        { not valid: the equals sign stays as it is }
        Buf[OutLen] := QpEscape;
        Inc(OutLen);
      end;
    end
    else if Header and (B = Ord('_')) then
    begin
      { an underscore in a header is a space }
      Buf[OutLen] := Ord(' ');
      Inc(OutLen);
      Inc(InPos);
    end
    else
    begin
      { all others are copied }
      Buf[OutLen] := B;
      Inc(OutLen);
      Inc(InPos);
    end;
  end;
  SetLength(Buf, OutLen);
  Result := Buf;
end;

{ encode(): everything that is left in Input }
procedure EncodeStream(var Input, Output: TByteStream;
  Quotetabs: Boolean; Header: Boolean = False);
var
  Data, Encoded: TByteArray;
begin
  StreamRead(Input, StreamAvailable(Input), Data);
  Encoded := EncodeString(Data, Quotetabs, Header);
  StreamWriteBytes(Output, Encoded);
end;

{ decode(): the other way }
procedure DecodeStream(var Input, Output: TByteStream;
  Header: Boolean = False);
var
  Data, Decoded: TByteArray;
begin
  StreamRead(Input, StreamAvailable(Input), Data);
  Decoded := DecodeString(Data, Header);
  StreamWriteBytes(Output, Decoded);
end;

{ ---- main ---- }

{ read(): all that is left }
function ReadRest(Input: TStream): TByteArray;
var
  Got, N: Integer;
begin
  Result := nil;
  N := 0;
  repeat
    { room for one more piece }
    SetLength(Result, N + 65536);
    Got := Input.Read(Result[N], 65536);
    if Got > 0 then
      Inc(N, Got);
  until Got <= 0;
  SetLength(Result, N);
end;

{ what the command line of quopri.py does, with the streams as parameters }
function QuopriOutput(const Args: array of string; Input, Output: TStream;
  out ErrorText: string): Integer;
var
  Opts: TOptPairArray;
  Opt: TOptPair;
  Files: TStringArray;
  FileName: string;
  Deco, Tabs: Boolean;
  F: TBinaryIOBase;
  Data: TByteArray;
begin
  Result := 0;
  ErrorText := '';
  try
    Opts := GetOptX.GetOpt(Args, 'td', [], Files);
  except
    on E: EGetoptError do
    begin
      { a wrong option: the message and how to use it }
      ErrorText := E.Message + #10 +
        'usage: quopri [-t | -d] [file] ...'#10 +
        '-t: quote tabs'#10 +
        '-d: decode; default encode'#10;
      Exit(2);
    end;
  end;
  Deco := False;
  Tabs := False;
  for Opt in Opts do
    if Opt.Name = '-t' then
      Tabs := True
    else if Opt.Name = '-d' then
      Deco := True;
  if Tabs and Deco then
  begin
    ErrorText := '-t and -d are mutually exclusive'#10;
    Exit(2);
  end;
  if Length(Files) = 0 then
    { without a file name read the input }
    Files := ['-'];
  for FileName in Files do
  begin
    if FileName = '-' then
      Data := ReadRest(Input)
    else
    begin
      { a file that cannot be opened is reported, and the others go on }
      try
        F := PyIO.OpenBinary(FileName, 'rb');
      except
        on E: EPyOSError do
        begin
          ErrorText := ErrorText + FileName + ': can''t open (' + E.Message +
            ')'#10;
          Result := 1;
          Continue;
        end;
      end;
      try
        Data := F.Read;
      finally
        F.Free;
      end;
    end;
    if Deco then
      Data := DecodeString(Data)
    else
      Data := EncodeString(Data, Tabs);
    if Data <> nil then
      Output.WriteBuffer(Data[0], Length(Data));
  end;
end;

{ the same with the real command line }
procedure QuopriMain;
var
  Args: TStringArray;
  Input, Output: THandleStream;
  ErrorText: string;
  I, Code: Integer;
begin
  Args := nil;
  SetLength(Args, ParamCount);
  { the parameters without the name of the program }
  for I := 1 to ParamCount do
    Args[I - 1] := ParamStr(I);
  Input := THandleStream.Create(StdInputHandle);
  Output := THandleStream.Create(StdOutputHandle);
  try
    Code := QuopriOutput(Args, Input, Output, ErrorText);
  finally
    Output.Free;
    Input.Free;
  end;
  Write(ErrOutput, ErrorText);
  { end the program with this code }
  if Code <> 0 then
    Halt(Code);
end;

end.
