unit tp_formatx;

{ tp_formatx - Turbo Pascal dialect string-building subset (M9).

  Down-port subset of units/fpc/FormatX/FormatX.pas: a bounded
  4096-character string builder and the Python padding/join/repeat
  helpers (str.ljust/rjust/center semantics, including CPython's
  centring formula). Integers are 32-bit LongInt. The printf-style
  percent formatter is NOT ported in this dialect subset
  (documented gap; it needs dynamic argument typing).

  Builder appends past capacity are dropped (Append returns False).
  ToString copies at most 255 characters (short-string limit).

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

const
  tp_MaxBuilderChars = 4096;
  tp_MaxParts = 64;

type
  tp_ShortString = string[255];

  tp_Builder = record
    Data: array[0..tp_MaxBuilderChars - 1] of Char;
    Length: Integer;
  end;

  tp_StringList = array[0..tp_MaxParts - 1] of tp_ShortString;

procedure tp_SBInit(var B: tp_Builder);
procedure tp_SBReset(var B: tp_Builder);
function tp_SBAppend(var B: tp_Builder; S: tp_ShortString): Boolean;
function tp_SBAppendChar(var B: tp_Builder; Ch: Char): Boolean;
function tp_SBAppendInt(var B: tp_Builder; V: LongInt): Boolean;
function tp_SBAppendLine(var B: tp_Builder;
  S: tp_ShortString): Boolean;
function tp_SBLength(var B: tp_Builder): Integer;
procedure tp_SBToString(var B: tp_Builder; var S: tp_ShortString);

function tp_FormatRepeat(S: tp_ShortString; Count: Integer):
  tp_ShortString;
function tp_FormatPadLeft(S: tp_ShortString; Width: Integer;
  PadChar: Char): tp_ShortString;
function tp_FormatPadRight(S: tp_ShortString; Width: Integer;
  PadChar: Char): tp_ShortString;
function tp_FormatPadCenter(S: tp_ShortString; Width: Integer;
  PadChar: Char): tp_ShortString;
function tp_FormatJoin(var Parts: tp_StringList; Count: Integer;
  Sep: tp_ShortString): tp_ShortString;

implementation

procedure tp_SBInit(var B: tp_Builder);
begin
  B.Length := 0;
end;

procedure tp_SBReset(var B: tp_Builder);
begin
  B.Length := 0;
end;

function tp_SBAppendChar(var B: tp_Builder; Ch: Char): Boolean;
begin
  if B.Length >= tp_MaxBuilderChars then
    tp_SBAppendChar := False
  else
  begin
    B.Data[B.Length] := Ch;
    B.Length := B.Length + 1;
    tp_SBAppendChar := True;
  end;
end;

function tp_SBAppend(var B: tp_Builder; S: tp_ShortString): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := True;
  for I := 1 to Length(S) do
    if not tp_SBAppendChar(B, S[I]) then
      Ok := False;
  tp_SBAppend := Ok;
end;

function LongIntToString(V: LongInt): tp_ShortString;
var
  Neg: Boolean;
  Mag, Digit: LongInt;
  Rev: tp_ShortString;
  S: tp_ShortString;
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

function tp_SBAppendInt(var B: tp_Builder; V: LongInt): Boolean;
begin
  tp_SBAppendInt := tp_SBAppend(B, LongIntToString(V));
end;

function tp_SBAppendLine(var B: tp_Builder;
  S: tp_ShortString): Boolean;
var
  Ok: Boolean;
begin
  Ok := tp_SBAppend(B, S);
  Ok := tp_SBAppendChar(B, #10) and Ok;
  tp_SBAppendLine := Ok;
end;

function tp_SBLength(var B: tp_Builder): Integer;
begin
  tp_SBLength := B.Length;
end;

procedure tp_SBToString(var B: tp_Builder; var S: tp_ShortString);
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

function tp_FormatRepeat(S: tp_ShortString; Count: Integer):
  tp_ShortString;
var
  Acc: tp_ShortString;
  I: Integer;
begin
  Acc := '';
  if Count > 0 then
    for I := 1 to Count do
      Acc := Acc + S;
  tp_FormatRepeat := Acc;
end;

function PadOf(Count: Integer; PadChar: Char): tp_ShortString;
var
  Acc: tp_ShortString;
  I: Integer;
begin
  Acc := '';
  for I := 1 to Count do
    Acc := Acc + PadChar;
  PadOf := Acc;
end;

function tp_FormatPadLeft(S: tp_ShortString; Width: Integer;
  PadChar: Char): tp_ShortString;
begin
  if Length(S) >= Width then
    tp_FormatPadLeft := S
  else
    tp_FormatPadLeft := PadOf(Width - Length(S), PadChar) + S;
end;

function tp_FormatPadRight(S: tp_ShortString; Width: Integer;
  PadChar: Char): tp_ShortString;
begin
  if Length(S) >= Width then
    tp_FormatPadRight := S
  else
    tp_FormatPadRight := S + PadOf(Width - Length(S), PadChar);
end;

function tp_FormatPadCenter(S: tp_ShortString; Width: Integer;
  PadChar: Char): tp_ShortString;
var
  Marg, LeftPad: Integer;
begin
  if Length(S) >= Width then
    tp_FormatPadCenter := S
  else
  begin
    Marg := Width - Length(S);
    LeftPad := Marg div 2 + (Marg and Width and 1);
    tp_FormatPadCenter := PadOf(LeftPad, PadChar) + S +
      PadOf(Marg - LeftPad, PadChar);
  end;
end;

function tp_FormatJoin(var Parts: tp_StringList; Count: Integer;
  Sep: tp_ShortString): tp_ShortString;
var
  Acc: tp_ShortString;
  I: Integer;
begin
  Acc := '';
  if Count > tp_MaxParts then
    Count := tp_MaxParts;
  for I := 0 to Count - 1 do
  begin
    if I > 0 then
      Acc := Acc + Sep;
    Acc := Acc + Parts[I];
  end;
  tp_FormatJoin := Acc;
end;

end.
