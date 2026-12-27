unit PdfBasics;

{ PdfBasics - how numbers, texts and names are written in a PDF file.

  Translated from the package reportlab 5.2.0 (BSD; see NOTICE.md and
  LICENSE-reportlab.txt): lib/rl_accel.py and pieces of pdfbase/pdfdoc.py
  and lib/utils.py. A part of PdfWriter; see PdfCanvas.pas.

  - fp_str is FpStr, escapePDF is EscapePdf, asciiBase85Encode and
    asciiBase85Decode are Ascii85Encode and Ascii85Decode.
  - Bytes are kept in strings. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors;

const
  { "not given" for a number }
  PDF_AUTO = -1.0E30;

type
  { PDFError }
  EPdfError = class(EPyError);

  TDoubles = array of Double;

{ a number with about six digits, as PDF wants it: 0.5 is .5 }
function FpStr(V: Double): string; overload;
{ several numbers with blanks between them }
function FpStr(const V: array of Double): string; overload;
{ the text between ( and ): bytes in, plain ASCII out }
function EscapePdf(const S: string): string;
{ /Name, with #xx for characters that a name may not have }
function PdfNameText(const S: string): string;
function Ascii85Encode(const S: string): string;
function Ascii85Decode(const S: string): string;
{ zlib.compress and zlib.decompress }
function Deflate(const S: string): string;
function Inflate(const S: string): string;
{ the bytes of the MD5 sum, and the same in hex digits }
function Md5Bytes(const S: string): string;
function Md5Hex(const S: string): string;
function HexOf(const S: string): string;
{ was the number given? }
function IsAuto(V: Double): Boolean;
{ an array of the numbers }
function Doubles(const V: array of Double): TDoubles;

implementation

uses
  ZStream, PyStr, FormatX, HashLib;

function IsAuto(V: Double): Boolean;
begin
  Result := V < Double(0.9) * PDF_AUTO;
end;

function Doubles(const V: array of Double): TDoubles;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V));
  for I := 0 to High(V) do
    Result[I] := V[I];
end;

function FpStr(V: Double): string;
var
  A: Double;
  Digits, J: Integer;
begin
  A := Abs(V);
  if A <= 1E-7 then
    Exit('0');
  if A <= 1 then
    Digits := 6
  else
  begin
    Digits := 6 - Trunc(Ln(A) / Ln(10.0));
    if Digits < 0 then
      Digits := 0;
    if Digits > 6 then
      Digits := 6;
  end;
  Result := FormatX.FormatFloatFixed(V, Digits, False);
  if Digits > 0 then
  begin
    J := Length(Result);
    while (J > 0) and (Result[J] = '0') do
      Dec(J);
    if (J > 0) and (Result[J] = '.') then
      Dec(J);
    SetLength(Result, J);
  end;
  if (Length(Result) > 1) and (Result[1] = '0') then
    Delete(Result, 1, 1);
end;

function FpStr(const V: array of Double): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(V) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + FpStr(V[I]);
  end;
end;

function EscapePdf(const S: string): string;
var
  I, N: Integer;
  C: Char;

  procedure Put(Ch: Char);
  begin
    Inc(N);
    Result[N] := Ch;
  end;

begin
  Result := '';
  SetLength(Result, 4 * Length(S));
  N := 0;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    case C of
      #0..#31, #127..#255:
        begin
          Put('\');
          Put(Chr(48 + Ord(C) shr 6));
          Put(Chr(48 + (Ord(C) shr 3) and 7));
          Put(Chr(48 + Ord(C) and 7));
        end;
      '\', '(', ')':
        begin
          Put('\');
          Put(C);
        end;
    else
      Put(C);
    end;
  end;
  SetLength(Result, N);
end;

function PdfNameText(const S: string): string;
var
  Cps: TIntArray;
  I, C: Integer;
  Hex: string;
begin
  Result := '/';
  Cps := PyStr.CodePoints(S);
  for I := 0 to High(Cps) do
  begin
    C := Abs(Cps[I]);
    if (C < $21) or (C > $7E) or (Pos(Chr(C), '%()<>{}[]#') > 0) then
    begin
      Hex := LowerCase(IntToHex(C, 1));
      Result := Result + '#' + Hex;
    end
    else
      Result := Result + Chr(C);
  end;
end;

function Ascii85Encode(const S: string): string;
var
  I, J, Rest, N: Integer;
  Num: LongWord;
  Word5: array[0..4] of Char;
begin
  Result := '';
  SetLength(Result, 5 * (Length(S) div 4) + 8);
  N := 0;
  for I := 0 to Length(S) div 4 - 1 do
  begin
    Num := LongWord(Ord(S[4 * I + 1])) shl 24 or
      LongWord(Ord(S[4 * I + 2])) shl 16 or
      LongWord(Ord(S[4 * I + 3])) shl 8 or LongWord(Ord(S[4 * I + 4]));
    if Num = 0 then
    begin
      Inc(N);
      Result[N] := 'z';
      Continue;
    end;
    for J := 4 downto 0 do
    begin
      Word5[J] := Chr(33 + Num mod 85);
      Num := Num div 85;
    end;
    for J := 0 to 4 do
      Result[N + 1 + J] := Word5[J];
    Inc(N, 5);
  end;
  Rest := Length(S) mod 4;
  if Rest > 0 then
  begin
    Num := 0;
    for J := 1 to 4 do
    begin
      Num := Num shl 8;
      if J <= Rest then
        Num := Num or LongWord(Ord(S[Length(S) - Rest + J]));
    end;
    for J := 4 downto 0 do
    begin
      Word5[J] := Chr(33 + Num mod 85);
      Num := Num div 85;
    end;
    for J := 0 to Rest do
    begin
      Inc(N);
      Result[N] := Word5[J];
    end;
  end;
  Result[N + 1] := '~';
  Result[N + 2] := '>';
  SetLength(Result, N + 2);
end;

function Ascii85Decode(const S: string): string;
const
  TAILS: array[2..4] of LongWord = ($FFFFFF, $FFFF, $FF);
var
  Body: string;
  I, J, Rest: Integer;
  Num: Int64;

  function Digit(Ch: Char): Int64;
  begin
    Result := Ord(Ch) - 33;
    if (Result < 0) or (Result > 84) then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('bad character in Ascii Base 85 Stream');
  end;

begin
  Body := '';
  for I := 1 to Length(S) do
    if not (S[I] in [#9..#13, ' ']) then
      if S[I] = 'z' then
        Body := Body + '!!!!!'
      else
        Body := Body + S[I];
  if System.Copy(Body, Length(Body) - 1, 2) <> '~>' then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create(
      'Invalid terminator for Ascii Base 85 Stream');
  SetLength(Body, Length(Body) - 2);
  Result := '';
  for I := 0 to Length(Body) div 5 - 1 do
  begin
    Num := 0;
    for J := 1 to 5 do
      Num := Num * 85 + Digit(Body[5 * I + J]);
    if Num > $FFFFFFFF then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('bad word in Ascii Base 85 Stream');
    Result := Result + Chr(Num shr 24) + Chr((Num shr 16) and $FF) +
      Chr((Num shr 8) and $FF) + Chr(Num and $FF);
  end;
  Rest := Length(Body) mod 5;
  if Rest > 1 then
  begin
    Num := 0;
    for J := 1 to 5 do
      if J <= Rest then
        Num := Num * 85 + Digit(Body[Length(Body) - Rest + J])
      else
        Num := Num * 85;
    Num := Num + TAILS[Rest];
    Result := Result + Chr((Num shr 24) and $FF);
    if Rest > 2 then
      Result := Result + Chr((Num shr 16) and $FF);
    if Rest > 3 then
      Result := Result + Chr((Num shr 8) and $FF);
  end;
end;

function Deflate(const S: string): string;
var
  Mem: TStringStream;
  Z: TCompressionStream;
begin
  Mem := TStringStream.Create('');
  try
    Z := TCompressionStream.Create(clDefault, Mem);
    try
      if S <> '' then
        Z.WriteBuffer(S[1], Length(S));
    finally
      Z.Free;
    end;
    Result := Mem.DataString;
  finally
    Mem.Free;
  end;
end;

function Inflate(const S: string): string;
var
  Mem: TStringStream;
  Z: TDecompressionStream;
  Buf: array[0..16383] of Char;
  N, Have: Integer;
begin
  Result := '';
  Mem := TStringStream.Create(S);
  try
    Z := TDecompressionStream.Create(Mem);
    try
      repeat
        N := Z.Read(Buf, SizeOf(Buf));
        if N > 0 then
        begin
          Have := Length(Result);
          SetLength(Result, Have + N);
          Move(Buf, Result[Have + 1], N);
        end;
      until N <= 0;
    finally
      Z.Free;
    end;
  finally
    Mem.Free;
  end;
end;

function Md5Bytes(const S: string): string;
var
  Data: TByteArray;
  State: THashState;
begin
  Data := nil;
  SetLength(Data, Length(S));
  if S <> '' then
    Move(S[1], Data[0], Length(S));
  State := HashLib.Md5(Data);
  try
    Data := State.Digest;
  finally
    State.Free;
  end;
  Result := '';
  SetLength(Result, Length(Data));
  Move(Data[0], Result[1], Length(Data));
end;

function HexOf(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    Result := Result + LowerCase(IntToHex(Ord(S[I]), 2));
end;

function Md5Hex(const S: string): string;
begin
  Result := HexOf(Md5Bytes(S));
end;

end.
