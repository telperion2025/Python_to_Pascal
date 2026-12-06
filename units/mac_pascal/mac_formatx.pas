unit mac_formatx;

{ mac_formatx - Macintosh Pascal dialect string-building subset (M9).

  Down-port subset of units/fpc/FormatX/FormatX.pas: a bounded
  4096-character string builder and the Python padding/join/repeat
  helpers (str.ljust/rjust/center semantics, including CPython's
  centring formula). Integers are 32-bit LongInt. The printf-style
  percent formatter is NOT ported in this dialect subset
  (documented gap; it needs dynamic argument typing).

  Builder appends past capacity are dropped (Append returns False).
  ToString copies at most 255 characters (short-string limit).

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

const
  mac_MaxBuilderChars = 4096;
  mac_MaxParts = 64;

type
  mac_ShortString = string[255];

  mac_Builder = record
    Data: array[0..mac_MaxBuilderChars - 1] of Char;
    Length: Integer;
  end;

  mac_StringList = array[0..mac_MaxParts - 1] of mac_ShortString;

procedure mac_SBInit(var B: mac_Builder);
procedure mac_SBReset(var B: mac_Builder);
function mac_SBAppend(var B: mac_Builder; S: mac_ShortString): Boolean;
function mac_SBAppendChar(var B: mac_Builder; Ch: Char): Boolean;
function mac_SBAppendInt(var B: mac_Builder; V: LongInt): Boolean;
function mac_SBAppendLine(var B: mac_Builder;
  S: mac_ShortString): Boolean;
function mac_SBLength(var B: mac_Builder): Integer;
procedure mac_SBToString(var B: mac_Builder; var S: mac_ShortString);

function mac_FormatRepeat(S: mac_ShortString; Count: Integer):
  mac_ShortString;
function mac_FormatPadLeft(S: mac_ShortString; Width: Integer;
  PadChar: Char): mac_ShortString;
function mac_FormatPadRight(S: mac_ShortString; Width: Integer;
  PadChar: Char): mac_ShortString;
function mac_FormatPadCenter(S: mac_ShortString; Width: Integer;
  PadChar: Char): mac_ShortString;
function mac_FormatJoin(var Parts: mac_StringList; Count: Integer;
  Sep: mac_ShortString): mac_ShortString;

implementation

procedure mac_SBInit(var B: mac_Builder);
begin
  B.Length := 0;
end;

procedure mac_SBReset(var B: mac_Builder);
begin
  B.Length := 0;
end;

function mac_SBAppendChar(var B: mac_Builder; Ch: Char): Boolean;
begin
  if B.Length >= mac_MaxBuilderChars then
    mac_SBAppendChar := False
  else
  begin
    B.Data[B.Length] := Ch;
    B.Length := B.Length + 1;
    mac_SBAppendChar := True;
  end;
end;

function mac_SBAppend(var B: mac_Builder; S: mac_ShortString): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := True;
  for I := 1 to Length(S) do
    if not mac_SBAppendChar(B, S[I]) then
      Ok := False;
  mac_SBAppend := Ok;
end;

function LongIntToString(V: LongInt): mac_ShortString;
var
  Neg: Boolean;
  Mag, Digit: LongInt;
  Rev: mac_ShortString;
  S: mac_ShortString;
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

function mac_SBAppendInt(var B: mac_Builder; V: LongInt): Boolean;
begin
  mac_SBAppendInt := mac_SBAppend(B, LongIntToString(V));
end;

function mac_SBAppendLine(var B: mac_Builder;
  S: mac_ShortString): Boolean;
var
  Ok: Boolean;
begin
  Ok := mac_SBAppend(B, S);
  Ok := mac_SBAppendChar(B, #10) and Ok;
  mac_SBAppendLine := Ok;
end;

function mac_SBLength(var B: mac_Builder): Integer;
begin
  mac_SBLength := B.Length;
end;

procedure mac_SBToString(var B: mac_Builder; var S: mac_ShortString);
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

function mac_FormatRepeat(S: mac_ShortString; Count: Integer):
  mac_ShortString;
var
  Acc: mac_ShortString;
  I: Integer;
begin
  Acc := '';
  if Count > 0 then
    for I := 1 to Count do
      Acc := Acc + S;
  mac_FormatRepeat := Acc;
end;

function PadOf(Count: Integer; PadChar: Char): mac_ShortString;
var
  Acc: mac_ShortString;
  I: Integer;
begin
  Acc := '';
  for I := 1 to Count do
    Acc := Acc + PadChar;
  PadOf := Acc;
end;

function mac_FormatPadLeft(S: mac_ShortString; Width: Integer;
  PadChar: Char): mac_ShortString;
begin
  if Length(S) >= Width then
    mac_FormatPadLeft := S
  else
    mac_FormatPadLeft := PadOf(Width - Length(S), PadChar) + S;
end;

function mac_FormatPadRight(S: mac_ShortString; Width: Integer;
  PadChar: Char): mac_ShortString;
begin
  if Length(S) >= Width then
    mac_FormatPadRight := S
  else
    mac_FormatPadRight := S + PadOf(Width - Length(S), PadChar);
end;

function mac_FormatPadCenter(S: mac_ShortString; Width: Integer;
  PadChar: Char): mac_ShortString;
var
  Marg, LeftPad: Integer;
begin
  if Length(S) >= Width then
    mac_FormatPadCenter := S
  else
  begin
    Marg := Width - Length(S);
    LeftPad := Marg div 2 + (Marg and Width and 1);
    mac_FormatPadCenter := PadOf(LeftPad, PadChar) + S +
      PadOf(Marg - LeftPad, PadChar);
  end;
end;

function mac_FormatJoin(var Parts: mac_StringList; Count: Integer;
  Sep: mac_ShortString): mac_ShortString;
var
  Acc: mac_ShortString;
  I: Integer;
begin
  Acc := '';
  if Count > mac_MaxParts then
    Count := mac_MaxParts;
  for I := 0 to Count - 1 do
  begin
    if I > 0 then
      Acc := Acc + Sep;
    Acc := Acc + Parts[I];
  end;
  mac_FormatJoin := Acc;
end;

end.
