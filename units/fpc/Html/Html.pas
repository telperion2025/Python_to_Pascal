unit Html;

{ Html - Free Pascal port of Python's html module.

  Translated from CPython Lib/html/__init__.py (3.12 branch,
  SHA 40533a4): escape() and unescape(), with the HTML5 named
  character reference table in HtmlTables (generated from
  CPython 3.12 html.entities.html5). The module html.entities
  itself is the unit HtmlEntities.

  The unescape scanner transliterates CPython's _charref regex
  (numeric decimal/hex references with optional semicolon;
  named candidates of 1..32 chars excluding tab/LF/FF/space/
  </&#; followed by an optional semicolon) and _replace_charref
  logic: exact html5 lookup, then longest-prefix lookup, else
  the source text is left unchanged; numeric references follow
  the HTML5 invalid-charref remapping and invalid-codepoint
  dropping rules.

  Text is UTF-8. A decimal reference of more than 4300 digits
  raises EPyValueError, as int() raises ValueError in Python. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, HtmlTables;

function HtmlEscape(const S: string; Quote: Boolean = True): string;
function HtmlUnescape(const S: string): string;

implementation

function ReplaceAll(const S, Old, New: string): string;
var
  I, N: Integer;
begin
  Result := '';
  N := Length(Old);
  I := 1;
  while I <= Length(S) do
  begin
    { skip the old text, so that the new one is not looked at again }
    if Copy(S, I, N) = Old then
    begin
      Result := Result + New;
      I := I + N;
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

function HtmlEscape(const S: string; Quote: Boolean = True): string;
begin
  Result := ReplaceAll(S, '&', '&amp;');  { Must be done first! }
  Result := ReplaceAll(Result, '<', '&lt;');
  Result := ReplaceAll(Result, '>', '&gt;');
  { the quotes matter only within the value of an attribute }
  if Quote then
  begin
    Result := ReplaceAll(Result, '"', '&quot;');
    Result := ReplaceAll(Result, '''', '&#x27;');
  end;
end;

function Utf8EncodeCPs(const CPs: array of Integer;
  StartIdx, Count: Integer): string;
var
  I, CP, NBytes, Pos: Integer;
begin
  { first count the bytes, then write them }
  NBytes := 0;
  for I := StartIdx to StartIdx + Count - 1 do
  begin
    CP := CPs[I];
    { -1 fills places that are not used }
    if CP < 0 then
      CP := 0;
    if CP < $80 then
      Inc(NBytes)
    else if CP < $800 then
      Inc(NBytes, 2)
    else if CP < $10000 then
      Inc(NBytes, 3)
    else
      Inc(NBytes, 4);
  end;
  SetLength(Result, NBytes);
  Pos := 1;
  for I := StartIdx to StartIdx + Count - 1 do
  begin
    CP := CPs[I];
    if CP < 0 then
      CP := 0;
    { one to four bytes, depending on the size }
    if CP < $80 then
    begin
      Result[Pos] := AnsiChar(CP);
      Inc(Pos);
    end
    else if CP < $800 then
    begin
      Result[Pos] := AnsiChar($C0 or (CP shr 6));
      Result[Pos + 1] := AnsiChar($80 or (CP and $3F));
      Inc(Pos, 2);
    end
    else if CP < $10000 then
    begin
      Result[Pos] := AnsiChar($E0 or (CP shr 12));
      Result[Pos + 1] := AnsiChar($80 or ((CP shr 6) and $3F));
      Result[Pos + 2] := AnsiChar($80 or (CP and $3F));
      Inc(Pos, 3);
    end
    else
    begin
      Result[Pos] := AnsiChar($F0 or (CP shr 18));
      Result[Pos + 1] := AnsiChar($80 or ((CP shr 12) and $3F));
      Result[Pos + 2] := AnsiChar($80 or ((CP shr 6) and $3F));
      Result[Pos + 3] := AnsiChar($80 or (CP and $3F));
      Inc(Pos, 4);
    end;
  end;
end;

function FindEntity(const Name: string; out Value: string): Boolean;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := HTML5_COUNT - 1;
  while Lo <= Hi do
  { the names are sorted, so take half of them each time }
  begin
    Mid := (Lo + Hi) div 2;
    if Name < HTML5_NAMES[Mid] then
      Hi := Mid - 1
    else if Name > HTML5_NAMES[Mid] then
      Lo := Mid + 1
    else
    begin
      { one name can stand for two characters }
      Value := Utf8EncodeCPs(HTML5_CPS, HTML5_STARTS[Mid],
        HTML5_STARTS[Mid + 1] - HTML5_STARTS[Mid]);
      Exit(True);
    end;
  end;
  Value := '';
  Result := False;
end;

function InvalidCharref(Num: Integer; out Value: string): Boolean;
var
  I: Integer;
begin
  { numbers that old pages use for characters of Windows }
  for I := 0 to HTML5_INVALID_COUNT - 1 do
    if HTML5_INVALID_NUMS[I] = Num then
    begin
      Value := Utf8EncodeCPs(HTML5_INVALID_CPS, I, 1);
      Exit(True);
    end;
  Value := '';
  Result := False;
end;

function IsInvalidCodepoint(Num: Integer): Boolean;
begin
  { control characters, but not tab and the ends of lines }
  if (Num >= 1) and (Num <= 8) then
    Exit(True);
  if (Num >= $E) and (Num <= $1F) then
    Exit(True);
  if (Num >= $7F) and (Num <= $9F) then
    Exit(True);
  { numbers that will never be characters }
  if (Num >= $FDD0) and (Num <= $FDEF) then
    Exit(True);
  if Num = $B then
    Exit(True);
  { the last two of each block of 65536 }
  Result := (Num and $FFFF) >= $FFFE;
end;

function IsDigitByte(B: Byte): Boolean;
begin
  Result := (B >= Ord('0')) and (B <= Ord('9'));
end;

function HexValByte(B: Byte): Integer;
begin
  { the caller passes only such digits }
  if (B >= Ord('0')) and (B <= Ord('9')) then
    Result := B - Ord('0')
  else if (B >= Ord('a')) and (B <= Ord('f')) then
    Result := B - Ord('a') + 10
  else
    Result := B - Ord('A') + 10;
end;

function IsNameCharByte(B: Byte): Boolean;
{ CPython charref class: anything except tab/LF/FF/space/</&#; }
begin
  Result := (B <> 9) and (B <> 10) and (B <> 12) and (B <> 32) and
    (B <> Ord('<')) and (B <> Ord('&')) and (B <> Ord('#')) and
    (B <> Ord(';'));
end;

function AppendCodepoint(const R: string; Num: Integer): string;
begin
  Result := R;
  if Num < $80 then
    Result := Result + Chr(Num)
  else if Num < $800 then
    Result := Result + AnsiChar($C0 or (Num shr 6)) +
      AnsiChar($80 or (Num and $3F))
  else if Num < $10000 then
    Result := Result + AnsiChar($E0 or (Num shr 12)) +
      AnsiChar($80 or ((Num shr 6) and $3F)) +
      AnsiChar($80 or (Num and $3F))
  else
    Result := Result + AnsiChar($F0 or (Num shr 18)) +
      AnsiChar($80 or ((Num shr 12) and $3F)) +
      AnsiChar($80 or ((Num shr 6) and $3F)) +
      AnsiChar($80 or (Num and $3F));
end;

function NumericReplacement(Num: Integer): string;
var
  Value: string;
begin
  { old numbers first, as some would be left out below }
  if InvalidCharref(Num, Value) then
    Exit(Value);
  { not a character at all, so the usual sign for a fault }
  if ((Num >= $D800) and (Num <= $DFFF)) or (Num > $10FFFF) then
    Exit(AppendCodepoint('', $FFFD));
  { these are left out }
  if IsInvalidCodepoint(Num) then
    Exit('');
  Result := AppendCodepoint('', Num);
end;

function HtmlUnescape(const S: string): string;
var
  I, J, Num, CandStart, CandEnd, Chars, X: Integer;
  C, Value: string;
  Found: Boolean;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    { only this sign can begin one }
    if S[I] <> '&' then
    begin
      Result := Result + S[I];
      Inc(I);
      Continue;
    end;
    { Try to match a character reference at I (the '&'). }
    { a number }
    if (I + 1 <= Length(S)) and (S[I + 1] = '#') then
    begin
      Num := 0;
      { in hexadecimal form }
      if (I + 2 <= Length(S)) and ((S[I + 2] = 'x') or (S[I + 2] = 'X')) then
      begin
        J := I + 3;
        while (J <= Length(S)) and
          (((S[J] >= '0') and (S[J] <= '9')) or
           ((S[J] >= 'a') and (S[J] <= 'f')) or
           ((S[J] >= 'A') and (S[J] <= 'F'))) do
        begin
          { stop counting when it is too large, but skip all digits }
          if Num <= $10FFFF then
            Num := Num * 16 + HexValByte(Byte(Ord(S[J])));
          Inc(J);
        end;
        { there was at least one digit }
        if J > I + 3 then
        begin
          { the semicolon may be missing }
          if (J <= Length(S)) and (S[J] = ';') then
            Inc(J);
          Result := Result + NumericReplacement(Num);
          I := J;
          Continue;
        end;
      end
      else if (I + 2 <= Length(S)) and IsDigitByte(Byte(Ord(S[I + 2]))) then
      begin
        J := I + 2;
        while (J <= Length(S)) and IsDigitByte(Byte(Ord(S[J]))) do
        begin
          if Num <= $10FFFF then
            Num := Num * 10 + (Byte(Ord(S[J])) - Ord('0'));
          Inc(J);
        end;
        if J - I - 2 > 4300 then
          { DOWNPORT: raise -> error code }
          raise EPyValueError.CreateFmt('Exceeds the limit (4300 digits) ' +
            'for integer string conversion: value has %d digits; use ' +
            'sys.set_int_max_str_digits() to increase the limit',
            [J - I - 2]);
        if (J <= Length(S)) and (S[J] = ';') then
          Inc(J);
        Result := Result + NumericReplacement(Num);
        I := J;
        Continue;
      end;
      { '#' but no valid numeric form: no match; '&' is literal }
      Result := Result + '&';
      Inc(I);
      Continue;
    end;
    { named candidate: 1..32 name chars plus optional ';' }
    CandStart := I + 1;
    CandEnd := CandStart;
    Chars := 0;
    while (CandEnd <= Length(S)) and
      IsNameCharByte(Byte(Ord(S[CandEnd]))) do
    begin
      { a character begins here, unless this is a later byte of one }
      if Byte(Ord(S[CandEnd])) and $C0 <> $80 then
      begin
        if Chars = 32 then
          Break;
        Inc(Chars);
      end;
      Inc(CandEnd);
    end;
    { nothing that could be a name }
    if CandEnd = CandStart then
    begin
      Result := Result + '&';
      Inc(I);
      Continue;
    end;
    if (CandEnd <= Length(S)) and (S[CandEnd] = ';') then
      Inc(CandEnd);
    { with the semicolon, as some names are known only with it }
    C := Copy(S, CandStart, CandEnd - CandStart);
    if FindEntity(C, Value) then
    begin
      Result := Result + Value;
    end
    else
    begin
      { some old names need no semicolon, so try shorter ones }
      Found := False;
      for X := Length(C) - 1 downto 2 do
        if FindEntity(Copy(C, 1, X), Value) then
        begin
          Result := Result + Value + Copy(C, X + 1, Length(C) - X);
          Found := True;
          Break;
        end;
      { not known, so keep the text }
      if not Found then
        Result := Result + '&' + C;
    end;
    I := CandEnd;
  end;
end;

end.
