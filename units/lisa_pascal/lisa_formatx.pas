unit lisa_formatx;

{ lisa_formatx - Lisa Pascal (Clascal-era) dialect string-building subset (M9).

  Down-port subset of units/fpc/FormatX/FormatX.pas: a bounded
  4096-character string builder and the Python padding/join/repeat
  helpers (str.ljust/rjust/center semantics, including CPython's
  centring formula). Integers are 32-bit LongInt. The printf-style
  percent formatter is NOT ported in this dialect subset
  (documented gap; it needs dynamic argument typing).

  Builder appends past capacity are dropped (Append returns False).
  ToString copies at most 255 characters (short-string limit).

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_formatx (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_MaxBuilderChars = 4096;
  lisa_MaxParts = 64;

type
  lisa_ShortString = string[255];

  lisa_Builder = record
    Data: array[0..lisa_MaxBuilderChars - 1] of Char;
    Length: Integer;
  end;

  lisa_StringList = array[0..lisa_MaxParts - 1] of lisa_ShortString;

procedure lisa_SBInit(var B: lisa_Builder);
procedure lisa_SBReset(var B: lisa_Builder);
function lisa_SBAppend(var B: lisa_Builder; S: lisa_ShortString): Boolean;
function lisa_SBAppendChar(var B: lisa_Builder; Ch: Char): Boolean;
function lisa_SBAppendInt(var B: lisa_Builder; V: LongInt): Boolean;
function lisa_SBAppendLine(var B: lisa_Builder;
  S: lisa_ShortString): Boolean;
function lisa_SBLength(var B: lisa_Builder): Integer;
procedure lisa_SBToString(var B: lisa_Builder; var S: lisa_ShortString);

function lisa_FormatRepeat(S: lisa_ShortString; Count: Integer):
  lisa_ShortString;
function lisa_FormatPadLeft(S: lisa_ShortString; Width: Integer;
  PadChar: Char): lisa_ShortString;
function lisa_FormatPadRight(S: lisa_ShortString; Width: Integer;
  PadChar: Char): lisa_ShortString;
function lisa_FormatPadCenter(S: lisa_ShortString; Width: Integer;
  PadChar: Char): lisa_ShortString;
function lisa_FormatJoin(var Parts: lisa_StringList; Count: Integer;
  Sep: lisa_ShortString): lisa_ShortString;

implementation

procedure lisa_SBInit(var B: lisa_Builder);
begin
  B.Length := 0;
end;

procedure lisa_SBReset(var B: lisa_Builder);
begin
  B.Length := 0;
end;

function lisa_SBAppendChar(var B: lisa_Builder; Ch: Char): Boolean;
begin
  if B.Length >= lisa_MaxBuilderChars then
    lisa_SBAppendChar := False
  else
  begin
    B.Data[B.Length] := Ch;
    B.Length := B.Length + 1;
    lisa_SBAppendChar := True;
  end;
end;

function lisa_SBAppend(var B: lisa_Builder; S: lisa_ShortString): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := True;
  for I := 1 to Length(S) do
    if not lisa_SBAppendChar(B, S[I]) then
      Ok := False;
  lisa_SBAppend := Ok;
end;

function LongIntToString(V: LongInt): lisa_ShortString;
var
  Neg: Boolean;
  Mag, Digit: LongInt;
  Rev: lisa_ShortString;
  S: lisa_ShortString;
begin
  Neg := V < 0;
  if Neg then
    Mag := -V
  else
    Mag := V;
  Rev := '';
  if Mag = 0 then
    Rev := '0';
  while Mag > 0 do
  begin
    Digit := Mag mod 10;
    Rev := Rev + Chr(Ord('0') + Digit);
    Mag := Mag div 10;
  end;
  S := '';
  while Length(Rev) > 0 do
  begin
    S := S + Rev[Length(Rev)];
    Delete(Rev, Length(Rev), 1);
  end;
  if Neg then
    S := '-' + S;
  LongIntToString := S;
end;

function lisa_SBAppendInt(var B: lisa_Builder; V: LongInt): Boolean;
begin
  lisa_SBAppendInt := lisa_SBAppend(B, LongIntToString(V));
end;

function lisa_SBAppendLine(var B: lisa_Builder;
  S: lisa_ShortString): Boolean;
var
  Ok: Boolean;
begin
  Ok := lisa_SBAppend(B, S);
  Ok := lisa_SBAppendChar(B, #10) and Ok;
  lisa_SBAppendLine := Ok;
end;

function lisa_SBLength(var B: lisa_Builder): Integer;
begin
  lisa_SBLength := B.Length;
end;

procedure lisa_SBToString(var B: lisa_Builder; var S: lisa_ShortString);
var
  I, N: Integer;
begin
  N := B.Length;
  if N > 255 then
    N := 255;
  S := '';
  for I := 0 to N - 1 do
    S := S + B.Data[I];
end;

function lisa_FormatRepeat(S: lisa_ShortString; Count: Integer):
  lisa_ShortString;
var
  Acc: lisa_ShortString;
  I: Integer;
begin
  Acc := '';
  if Count > 0 then
    for I := 1 to Count do
      Acc := Acc + S;
  lisa_FormatRepeat := Acc;
end;

function PadOf(Count: Integer; PadChar: Char): lisa_ShortString;
var
  Acc: lisa_ShortString;
  I: Integer;
begin
  Acc := '';
  for I := 1 to Count do
    Acc := Acc + PadChar;
  PadOf := Acc;
end;

function lisa_FormatPadLeft(S: lisa_ShortString; Width: Integer;
  PadChar: Char): lisa_ShortString;
begin
  if Length(S) >= Width then
    lisa_FormatPadLeft := S
  else
    lisa_FormatPadLeft := PadOf(Width - Length(S), PadChar) + S;
end;

function lisa_FormatPadRight(S: lisa_ShortString; Width: Integer;
  PadChar: Char): lisa_ShortString;
begin
  if Length(S) >= Width then
    lisa_FormatPadRight := S
  else
    lisa_FormatPadRight := S + PadOf(Width - Length(S), PadChar);
end;

function lisa_FormatPadCenter(S: lisa_ShortString; Width: Integer;
  PadChar: Char): lisa_ShortString;
var
  Marg, LeftPad: Integer;
begin
  if Length(S) >= Width then
    lisa_FormatPadCenter := S
  else
  begin
    Marg := Width - Length(S);
    LeftPad := Marg div 2 + (Marg and Width and 1);
    lisa_FormatPadCenter := PadOf(LeftPad, PadChar) + S +
      PadOf(Marg - LeftPad, PadChar);
  end;
end;

function lisa_FormatJoin(var Parts: lisa_StringList; Count: Integer;
  Sep: lisa_ShortString): lisa_ShortString;
var
  Acc: lisa_ShortString;
  I: Integer;
begin
  Acc := '';
  if Count > lisa_MaxParts then
    Count := lisa_MaxParts;
  for I := 0 to Count - 1 do
  begin
    if I > 0 then
      Acc := Acc + Sep;
    Acc := Acc + Parts[I];
  end;
  lisa_FormatJoin := Acc;
end;

end.
