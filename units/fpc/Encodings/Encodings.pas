unit Encodings;

{ Encodings - Pascal port of Python's encodings package
  (mbcs and oem, which are for Windows, are in CodePages).

  Ported from CPython 3.12 Lib/encodings/: all 68
  single-byte charmap codecs of the standard library
  (cp437, cp850-866 family, koi8-r/u/t, iso8859-2..16,
  cp1250-1258, mac-* family, EBCDIC, tis-620, ptcp154,
  kz1048, palmos, hp-roman8, ...) with decode tables
  generated from CPython 3.12 codec behaviour
  (encodings_tables.inc, charmap_register.inc and
  aliases.inc from src/encodings_tables.py; aliases.inc
  holds every encodings/aliases.py entry for the
  registered codecs), the punycode codec (RFC 3492),
  and the idna codec (RFC 3490/3491 transliteration of
  encodings/idna.py over the Stringprep unit).

  Registration happens at unit initialization: using
  Encodings adds these codecs to the Codecs registry,
  mirroring CPython's encodings.search_function.

  The 24 codecs for Chinese, Japanese and Korean are in
  the unit CjkCodecs, and this unit registers them.

  Notes:
  - Verified against CPython 3.12.13 goldens
    (src/encodings_goldens.py): name lookup over every
    alias, one-shot and chunked incremental encode and
    decode with every standard error handler.
  - nameprep normalization is full NFKC over Unicode
    3.2.0 data (generated tables in nfkc_tables.inc:
    decomposition, combining classes, compositions,
    algorithmic Hangul), matching CPython's
    unicodedata.ucd_3_2_0.normalize('NFKC', ...).
  - Text is byte strings (UTF-8 assumed for str). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Codecs;

procedure RegisterEncodings;

implementation

uses
  Stringprep, StringX, CjkCodecs, CodePages;

{ ---- small UTF-8 helpers (text is UTF-8 byte strings) ---- }

function Utf8OfCp2(Cp: Integer): string;
begin
  { one byte for ASCII, up to four for the highest code points }
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) +
      Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) +
      Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) +
      Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F));
end;

function CodepointsOf2(const S: string): TIntArray;
var
  I, Cp, Extra: Integer;
begin
  Result := nil;
  I := 1;
  while I <= Length(S) do
  begin
    { the first byte tells how many bytes follow }
    Cp := Byte(S[I]);
    if Cp >= $F0 then
      Extra := 3
    else if Cp >= $E0 then
      Extra := 2
    else if Cp >= $C0 then
      Extra := 1
    else
      Extra := 0;
    { six more bits come from each byte that follows }
    if Extra = 3 then
      Cp := ((Cp and $07) shl 18) or
        ((Integer(Byte(S[I + 1])) and $3F) shl 12) or
        ((Integer(Byte(S[I + 2])) and $3F) shl 6) or
        (Integer(Byte(S[I + 3])) and $3F)
    else if Extra = 2 then
      Cp := ((Cp and $0F) shl 12) or
        ((Integer(Byte(S[I + 1])) and $3F) shl 6) or
        (Integer(Byte(S[I + 2])) and $3F)
    else if Extra = 1 then
      Cp := ((Cp and $1F) shl 6) or
        (Integer(Byte(S[I + 1])) and $3F);
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Cp;
    Inc(I, Extra + 1);
  end;
end;

function IsAllAscii2(const S: string): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := 1 to Length(S) do
    { one byte above 127 is enough }
    if Byte(S[I]) >= 128 then
    begin
      Result := False;
      Exit;
    end;
end;

function LowerAscii2(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    { only the 26 letters, whatever the locale says }
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function Hex2Lower(V: Integer): string;
const
  H: string = '0123456789abcdef';
begin
  { two digits, the higher half of the byte first }
  Result := H[((V shr 4) and 15) + 1] + H[(V and 15) + 1];
end;

function BytesRepr2(const B: TByteArray): string;
var
  I, V: Integer;
begin
  { the form that Python prints for bytes, with single quotes }
  Result := 'b' + Chr(39);
  for I := 0 to High(B) do
  begin
    V := B[I];
    { a quote and a backslash need a backslash in front }
    if V = 39 then
      Result := Result + Chr(92) + Chr(39)
    else if V = 92 then
      Result := Result + Chr(92) + Chr(92)
    { what can be printed stands for itself }
    else if (V >= 32) and (V < 127) then
      Result := Result + Chr(V)
    else
      Result := Result + Chr(92) + 'x' + Hex2Lower(V);
  end;
  Result := Result + Chr(39);
end;

function StrBytes2(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

{ ---- generated tables and aliases ---- }

{$I encodings_tables.inc}
{$I aliases.inc}
{$I nfkc_tables.inc}

{ ---- punycode (RFC 3492) ---- }

{ the constants from the RFC }
const
  PBASE = 36;
  PTMIN = 1;
  PTMAX = 26;
  PSKEW = 38;
  PDAMP = 700;
  PINITIALBIAS = 72;
  PINITIALN = 128;

function PunyDigit2(D: Integer): Char;
begin
  { 26 letters stand for 0 to 25, ten digits for the rest }
  if D < 26 then
    Result := Chr(Ord('a') + D)
  else
    Result := Chr(Ord('0') + D - 26);
end;

function PunyT(J, Bias: Integer): Integer;
var
  Res: Integer;
begin
  { the threshold for this digit, kept between 1 and 26 }
  Res := 36 * (J + 1) - Bias;
  if Res < 1 then
    Result := 1
  else if Res > 26 then
    Result := 26
  else
    Result := Res;
end;

function PunyAdapt(Delta: Int64; FirstTime: Boolean;
  NumChars: Integer): Integer;
var
  Divisions: Integer;
begin
  { the first step is damped much more than the others }
  if FirstTime then
    Delta := Delta div 700
  else
    Delta := Delta div 2;
  { the text is longer now, so each step weighs less }
  Delta := Delta + Delta div NumChars;
  Divisions := 0;
  { one more digit for each round }
  while Delta > 455 do
  begin
    Delta := Delta div 35;
    Inc(Divisions, 36);
  end;
  Result := Divisions +
    Integer((36 * Delta) div (Delta + 38));
end;

procedure PunyRaise;
begin
  raise ECodecsUnicodeError.Create(
    'Invalid input for Punycode conversion');
end;

type
  TInt64Array = array of Int64;

function SelectiveLen(const Cps: TIntArray;
  MaxCp: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(Cps) do
    { how many characters lie below this code point }
    if Cps[I] < MaxCp then
      Inc(Result);
end;

procedure SelectiveFind(const Cps: TIntArray;
  Ch: Integer; var Index, PosI: Integer);
begin
  { go to the next place where this code point belongs }
  while True do
  begin
    Inc(PosI);
    { no more of them in the text }
    if PosI > High(Cps) then
    begin
      Index := -1;
      PosI := -1;
      Exit;
    end;
    if Cps[PosI] = Ch then
    begin
      { Index counts only the characters up to Ch }
      Inc(Index);
      Exit;
    end
    else if Cps[PosI] < Ch then
      Inc(Index);
  end;
end;

function InsertionUnsort(const Cps: TIntArray;
  const Extended: TIntArray): TInt64Array;
var
  I, Index, PosI, Ch, OldChar, OldIndex: Integer;
  Delta: Int64;
begin
  Result := nil;
  { the first code point above ASCII }
  OldChar := $80;
  OldIndex := -1;
  { the characters above ASCII, from the lowest up }
  for I := 0 to High(Extended) do
  begin
    Ch := Extended[I];
    { the steps to go from the last code point to this one }
    Delta := Int64(SelectiveLen(Cps, Ch) + 1) *
      (Ch - OldChar);
    Index := -1;
    PosI := -1;
    while True do
    begin
      { each place in the text where it occurs }
      SelectiveFind(Cps, Ch, Index, PosI);
      if Index = -1 then
        Break;
      { the distance from the place before }
      Delta := Delta + (Index - OldIndex);
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Delta - 1;
      OldIndex := Index;
      { the same code point again, so only the place counts }
      Delta := 0;
    end;
    OldChar := Ch;
  end;
end;

function GenGeneralizedInteger(N: Int64;
  Bias: Integer): string;
const
  Digits: string = 'abcdefghijklmnopqrstuvwxyz0123456789';
var
  J, T: Integer;
begin
  Result := '';
  J := 0;
  while True do
  begin
    { a digit below the threshold is the last one }
    T := PunyT(J, Bias);
    if N < T then
    begin
      Result := Result + Digits[Integer(N) + 1];
      Exit;
    end;
    { the digit carries the rest above the threshold }
    Result := Result + Digits[T +
      Integer((N - T) mod (36 - T)) + 1];
    N := (N - T) div (36 - T);
    Inc(J);
  end;
end;

function PunycodeEncodeText(const S: string): string;
var
  Cps, Extended: TIntArray;
  Deltas: TInt64Array;
  Base: string;
  I, Bias, Points, J, Ins: Integer;
  ExtBytes: string;
begin
  Cps := CodepointsOf2(S);
  Base := '';
  Extended := nil;
  for I := 0 to High(Cps) do
    { ASCII characters are copied to the front }
    if Cps[I] < 128 then
      Base := Base + Chr(Cps[I])
    else
    begin
      { insertion into sorted-unique set }
      if Length(Extended) = 0 then
      begin
        SetLength(Extended, 1);
        Extended[0] := Cps[I];
      end
      else
      begin
        { linear search / insertion keep sorted unique }
        Ins := -1;
        { is it known already? }
        for J := 0 to High(Extended) do
          if Extended[J] = Cps[I] then
            Ins := J;
        if Ins = -1 then
        begin
          SetLength(Extended, Length(Extended) + 1);
          Extended[High(Extended)] := Cps[I];
          { bubble sort this element into place }
          J := High(Extended);
          while (J > 0) and
            (Extended[J - 1] > Extended[J]) do
          begin
            Ins := Extended[J];
            Extended[J] := Extended[J - 1];
            Extended[J - 1] := Ins;
            Dec(J);
          end;
        end;
      end;
    end;
  { the places of the others, as distances }
  Deltas := InsertionUnsort(Cps, Extended);
  ExtBytes := '';
  Bias := 72;
  { each distance is written as a number of variable length }
  for Points := 0 to High(Deltas) do
  begin
    ExtBytes := ExtBytes +
      GenGeneralizedInteger(Deltas[Points], Bias);
    Bias := PunyAdapt(Deltas[Points], Points = 0,
      Length(Base) + Points + 1);
  end;
  { a hyphen parts the two halves }
  if Base <> '' then
    Result := Base + '-' + ExtBytes
  else
    Result := ExtBytes;
end;

function DecodeGenNumber(const Ext: TByteArray;
  StartPos: Integer; Bias: Integer;
  const Errors: string;
  out NewPos: Integer;
  out Value: Int64): Boolean;
var
  W: Int64;
  J, T, Digit, CharCode: Integer;
  ResultAcc: Int64;
begin
  Result := True;
  Value := 0;
  { what the next digit is worth }
  W := 1;
  J := 0;
  ResultAcc := 0;
  NewPos := StartPos;
  while True do
  begin
    { the text ends in the middle of a number }
    if NewPos > High(Ext) then
    begin
      if Errors = 'strict' then
        raise ECodecsUnicodeError.Create(
          'incomplete punicode string');
      Result := False;
      Exit;
    end;
    CharCode := Ext[NewPos];
    Inc(NewPos);
    { the caller has made all letters upper case }
    if (CharCode >= Ord('A')) and (CharCode <= Ord('Z')) then
      Digit := CharCode - Ord('A')
    else if (CharCode >= Ord('0')) and (CharCode <= Ord('9')) then
      Digit := CharCode - Ord('0') + 26
    else if Errors = 'strict' then
      raise ECodecsUnicodeError.Create(Format(
        'Invalid extended code point ''%s''',
        [Chr(CharCode)]))
    else
    begin
      Result := False;
      Exit;
    end;
    { this digit is the last if it lies below the threshold }
    T := PunyT(J, Bias);
    { stop before the sum runs over; it is far too large by then }
    if (W <= Int64(4000000000)) then
      ResultAcc := ResultAcc + Int64(Digit) * W
    else
      ResultAcc := ResultAcc + Int64(4000000000);
    if Digit < T then
    begin
      Value := ResultAcc;
      Exit;
    end;
    { no overflow here either }
    if W > (Int64(1) shl 60) div 36 then
      W := Int64(1) shl 60
    else
      W := W * (36 - T);
    Inc(J);
  end;
end;

function AsciiDecodePart(const B: TByteArray;
  StartPos, Count: Integer;
  const Errors: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := StartPos to StartPos + Count - 1 do
  begin
    if B[I] < 128 then
      { an ASCII byte is the same in UTF-8 }
      Result := Result + Chr(B[I])
    else if Errors = 'strict' then
      raise ECodecsUnicodeDecodeError.CreateAt(Format(
        '''ascii'' codec can''t decode byte 0x%s in position %d: ordinal not in range(128)',
        [Hex2Lower(B[I]), I - StartPos]),
          I - StartPos, I - StartPos + 1)
    else if Errors = 'replace' then
      Result := Result + Utf8OfCp2($FFFD);
    { ignore: drop byte }
  end;
end;

function PunycodeDecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  Base: string;
  PosI, CharCp: Int64;
  ExtPos, LastDelim, I, Bias: Integer;
  Output: TIntArray;
  Ext: TByteArray;
  NewPos: Integer;
  Delta: Int64;
  Ok: Boolean;
begin
  LastDelim := -1;
  { the last hyphen parts the two halves }
  for I := 0 to High(B) do
    if B[I] = Ord('-') then
      LastDelim := I;
  { no hyphen, so there are no plain characters }
  if LastDelim < 0 then
  begin
    Base := '';
    SetLength(Ext, Length(B));
    for I := 0 to High(B) do
      Ext[I] := B[I];
    { extended part is decoded as strict ASCII then uppered }
    for I := 0 to High(Ext) do
      if Ext[I] >= 128 then
        raise ECodecsUnicodeDecodeError.CreateAt(Format(
          '''ascii'' codec can''t decode byte 0x%s in position %d: ordinal not in range(128)',
          [Hex2Lower(Ext[I]), I]),
          I, I + 1);
  end
  else
  begin
    Base := AsciiDecodePart(B, 0, LastDelim, Errors);
    SetLength(Ext, Length(B) - LastDelim - 1);
    for I := LastDelim + 1 to High(B) do
      Ext[I - LastDelim - 1] := B[I];
    for I := 0 to High(Ext) do
      if Ext[I] >= 128 then
        raise ECodecsUnicodeDecodeError.CreateAt(Format(
          '''ascii'' codec can''t decode byte 0x%s in position %d: ordinal not in range(128)',
          [Hex2Lower(Ext[I]), I]),
          I, I + 1);
  end;
  { uppercase extended (CPython .upper() on the ASCII string) }
  for I := 0 to High(Ext) do
    if (Ext[I] >= Ord('a')) and (Ext[I] <= Ord('z')) then
      Ext[I] := Byte(Ext[I] - 32);

  { begin with the plain characters }
  Output := CodepointsOf2(Base);
  CharCp := $80;
  PosI := -1;
  Bias := 72;
  ExtPos := 0;
  { each number adds one character }
  while ExtPos <= High(Ext) do
  begin
    Ok := DecodeGenNumber(Ext, ExtPos, Bias, Errors,
      NewPos, Delta);
    if not Ok then
      Break;
    { the number holds both the place and the code point }
    PosI := PosI + Delta + 1;
    { each full round through the text raises the code point by one }
    CharCp := CharCp + PosI div (Length(Output) + 1);
    if CharCp > $10FFFF then
    begin
      if Errors = 'strict' then
        raise ECodecsUnicodeError.Create(Format(
          'Invalid character U+%x', [CharCp]))
      { too large, so a question mark takes its place }
      else
        CharCp := Ord('?');
    end;
    { what is left is the place }
    PosI := PosI mod (Length(Output) + 1);
    SetLength(Output, Length(Output) + 1);
    { make room at the place }
    if Length(Output) - 1 > Integer(PosI) then
      Move(Output[Integer(PosI)], Output[Integer(PosI) + 1],
        (Length(Output) - 1 - Integer(PosI)) *
        SizeOf(Integer));
    Output[Integer(PosI)] := Integer(CharCp);
    Bias := PunyAdapt(Delta, ExtPos = 0, Length(Output));
    ExtPos := NewPos;
  end;
  Result := '';
  for I := 0 to High(Output) do
    Result := Result + Utf8OfCp2(Output[I]);
end;

type
  TPunycodeCodec = class(TTextCodec)
  public
    function Name: string; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;

function TPunycodeCodec.Name: string;
begin
  Result := 'punycode';
end;

function TPunycodeCodec.EncodeText(const S: string;
  const Errors: string): TByteArray;
begin
  { CPython punycode is a C codec: every codepoint
    encodes (surrogates included); Errors is unused. }
  Result := StrBytes2(PunycodeEncodeText(S));
end;

function TPunycodeCodec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
begin
  { the codec knows these three ways only }
  if (Errors <> 'strict') and (Errors <> 'replace') and
    (Errors <> 'ignore') then
    raise ECodecsUnicodeError.Create(
      'Unsupported error handling ' + Errors);
  Result := PunycodeDecodeBytes(B, Errors);
end;

{ ---- NFKC normalization (Unicode 3.2.0, for nameprep) ---- }

function DecompLookup(Cp: Integer;
  out Val: string): Boolean;
var
  Lo, Hi, Mid: Integer;
begin
  Result := False;
  Val := '';
  { a binary search in the sorted table }
  Lo := 0;
  Hi := High(NFKC_DECOMP);
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if Cp < NFKC_DECOMP[Mid].Cp then
      Hi := Mid - 1
    else if Cp > NFKC_DECOMP[Mid].Cp then
      Lo := Mid + 1
    else
    begin
      Val := NFKC_DECOMP[Mid].Val;
      Exit(True);
    end;
  end;
end;

function CccOf(Cp: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  { the class 0 is the usual one, for what is not in the table }
  Result := 0;
  Lo := 0;
  Hi := High(NFKC_CCC);
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if Cp < NFKC_CCC[Mid].Cp then
      Hi := Mid - 1
    else if Cp > NFKC_CCC[Mid].Cp then
      Lo := Mid + 1
    else
      Exit(NFKC_CCC[Mid].Ccc);
  end;
end;

function ComposeLookup(A, B: Integer): Integer;
var
  Lo, Hi, Mid, Key, MidKey: Int64;
begin
  Result := -1;
  { both code points in one number, so that one comparison will do }
  Key := Int64(A) * $110000 + B;
  Lo := 0;
  Hi := High(NFKC_COMPOSE);
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    MidKey := Int64(NFKC_COMPOSE[Mid].A) * $110000 +
      NFKC_COMPOSE[Mid].B;
    if Key < MidKey then
      Hi := Mid - 1
    else if Key > MidKey then
      Lo := Mid + 1
    else
      Exit(NFKC_COMPOSE[Mid].R);
  end;
end;

const
  HANGUL_SBASE = $AC00;
  HANGUL_LBASE = $1100;
  HANGUL_VBASE = $1161;
  HANGUL_TBASE = $11A7;
  HANGUL_LCOUNT = 19;
  HANGUL_VCOUNT = 21;
  HANGUL_TCOUNT = 28;
  HANGUL_NCOUNT = 588;

function TryComposeCp(A, B: Integer): Integer;
begin
  { the table has no Hangul, which is computed below }
  Result := ComposeLookup(A, B);
  if Result >= 0 then
    Exit;
  { Hangul: L + V }
  if (A >= HANGUL_LBASE) and
    (A < HANGUL_LBASE + HANGUL_LCOUNT) and
    (B >= HANGUL_VBASE) and
    (B < HANGUL_VBASE + HANGUL_VCOUNT) then
    Exit(HANGUL_SBASE +
      ((A - HANGUL_LBASE) * HANGUL_VCOUNT +
      (B - HANGUL_VBASE)) * HANGUL_TCOUNT);
  { Hangul: LV + T }
  if (A >= HANGUL_SBASE) and (A < HANGUL_SBASE + 11172) and
    ((A - HANGUL_SBASE) mod HANGUL_TCOUNT = 0) and
    (B > HANGUL_TBASE) and
    (B < HANGUL_TBASE + HANGUL_TCOUNT) then
    Exit(A + (B - HANGUL_TBASE));
end;

procedure AppendCp(var Arr: TIntArray; Cp: Integer);
begin
  SetLength(Arr, Length(Arr) + 1);
  Arr[High(Arr)] := Cp;
end;

procedure DecomposeCp(Cp: Integer; var OutArr: TIntArray);
var
  Val: string;
  Subs: TIntArray;
  I, SIndex, L, V, T: Integer;
begin
  { a part may fall into parts again }
  if DecompLookup(Cp, Val) then
  begin
    Subs := CodepointsOf2(Val);
    for I := 0 to High(Subs) do
      DecomposeCp(Subs[I], OutArr);
    Exit;
  end;
  if (Cp >= HANGUL_SBASE) and (Cp < HANGUL_SBASE + 11172) then
  begin
    { the three letters follow from the number of the syllable }
    SIndex := Cp - HANGUL_SBASE;
    L := HANGUL_LBASE + SIndex div HANGUL_NCOUNT;
    V := HANGUL_VBASE +
      (SIndex mod HANGUL_NCOUNT) div HANGUL_TCOUNT;
    T := HANGUL_TBASE + (SIndex mod HANGUL_TCOUNT);
    AppendCp(OutArr, L);
    AppendCp(OutArr, V);
    { not every syllable has a third letter }
    if T <> HANGUL_TBASE then
      AppendCp(OutArr, T);
    Exit;
  end;
  AppendCp(OutArr, Cp);
end;

function NfkcNormalize(const S: string): string;
var
  Cps, Decomposed, Output: TIntArray;
  I, J, Cp, CccVal, StarterIdx, LastCcc, Composite, Tmp: Integer;
begin
  Cps := CodepointsOf2(S);
  Decomposed := nil;
  for I := 0 to High(Cps) do
    { first take everything apart }
    DecomposeCp(Cps[I], Decomposed);
  { canonical reordering: bubble each character left while
    the preceding combining class is strictly greater }
  for I := 1 to High(Decomposed) do
  begin
    CccVal := CccOf(Decomposed[I]);
    { a character of class 0 stays where it is }
    if CccVal = 0 then
      Continue;
    J := I;
    { marks of the same class keep their order }
    while (J > 0) and (CccOf(Decomposed[J - 1]) > CccVal) do
    begin
      Tmp := Decomposed[J - 1];
      Decomposed[J - 1] := Decomposed[J];
      Decomposed[J] := Tmp;
      Dec(J);
    end;
  end;
  { canonical composition }
  Output := nil;
  StarterIdx := -1;
  LastCcc := 0;
  for I := 0 to High(Decomposed) do
  begin
    Cp := Decomposed[I];
    CccVal := CccOf(Cp);
    Composite := -1;
    { a mark may join the base unless one of its class stands between }
    if (StarterIdx >= 0) and
      ((LastCcc = 0) or (LastCcc < CccVal)) then
      Composite := TryComposeCp(Output[StarterIdx], Cp);
    if Composite >= 0 then
    begin
      { the joined character takes the place of the base }
      Output[StarterIdx] := Composite;
      Continue;
    end;
    AppendCp(Output, Cp);
    { a new base for what follows }
    if CccVal = 0 then
    begin
      StarterIdx := High(Output);
      LastCcc := 0;
    end
    else
      LastCcc := CccVal;
  end;
  Result := '';
  for I := 0 to High(Output) do
    Result := Result + Utf8OfCp2(Output[I]);
end;

{ ---- idna (transliteration of encodings/idna.py) ---- }

procedure IdnaRaise(const Msg: string);
begin
  raise ECodecsUnicodeError.Create(Msg);
end;

function IsIdnaDot(Cp: Integer): Boolean;
begin
  { the four dots that IDNA allows between labels }
  Result := (Cp = $002E) or (Cp = $3002) or
    (Cp = $FF0E) or (Cp = $FF61);
end;

function SplitLabels(const S: string;
  DotChars: Boolean): TStringArray;
var
  Cps: TIntArray;
  I, Cp: Integer;
  Cur: string;
begin
  Result := nil;
  Cps := CodepointsOf2(S);
  Cur := '';
  for I := 0 to High(Cps) do
  begin
    Cp := Cps[I];
    { for plain ASCII only the usual dot counts }
    if (DotChars and IsIdnaDot(Cp)) or
      ((not DotChars) and (Cp = $002E)) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Cur;
      Cur := '';
    end
    else
      Cur := Cur + Utf8OfCp2(Cp);
  end;
  { the last label has no dot behind it }
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := Cur;
end;

function SplitLabelsBytes(const B: TByteArray): TStringArray;
var
  I: Integer;
  Cur: string;
begin
  Result := nil;
  Cur := '';
  { the same for bytes }
  for I := 0 to High(B) do
  begin
    if B[I] = Ord('.') then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Cur;
      Cur := '';
    end
    else
      Cur := Cur + Chr(B[I]);
  end;
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := Cur;
end;

function Nameprep(const LabelText: string): string;
var
  Cps: TIntArray;
  I, J: Integer;
  Mapped: string;
  RandAL: array of Boolean;
  HasRandAL: Boolean;
begin
  { Map: B.1 deletes, B.2 case-folds }
  Mapped := '';
  Cps := CodepointsOf2(LabelText);
  for I := 0 to High(Cps) do
  begin
    { invisible characters are left out }
    if Stringprep.InTableB1(Cps[I]) then
      Continue;
    Mapped := Mapped + Stringprep.MapTableB2(Cps[I]);
  end;
  { Normalize: NFKC (Unicode 3.2.0) }
  Mapped := NfkcNormalize(Mapped);
  { Prohibit }
  Cps := CodepointsOf2(Mapped);
  for I := 0 to High(Cps) do
    { blanks, control characters and the like are not allowed }
    if Stringprep.InTableC12(Cps[I]) or
      Stringprep.InTableC22(Cps[I]) or
      Stringprep.InTableC3(Cps[I]) or
      Stringprep.InTableC4(Cps[I]) or
      Stringprep.InTableC5(Cps[I]) or
      Stringprep.InTableC6(Cps[I]) or
      Stringprep.InTableC7(Cps[I]) or
      Stringprep.InTableC8(Cps[I]) or
      Stringprep.InTableC9(Cps[I]) then
      IdnaRaise('Invalid character ' +
        PythonReprStr(Utf8OfCp2(Cps[I])));

  { Bidi checks }
  SetLength(RandAL, Length(Cps));
  HasRandAL := False;
  for I := 0 to High(Cps) do
  begin
    RandAL[I] := Stringprep.InTableD1(Cps[I]);
    if RandAL[I] then
      HasRandAL := True;
  end;
  { a label from right to left must hold no letters of the other kind }
  if HasRandAL then
  begin
    for J := 0 to High(Cps) do
      if Stringprep.InTableD2(Cps[J]) then
        IdnaRaise('Violation of BIDI requirement 2');
    { it has to begin and to end with such a letter }
    if (not RandAL[0]) or (not RandAL[High(Cps)]) then
      IdnaRaise('Violation of BIDI requirement 3');
  end;
  Result := Mapped;
end;

function IdnaToAscii(const LabelText: string): string;
var
  Prep, Encoded: string;
begin
  { step 1: plain ASCII needs no change, only a check of the length }
  if IsAllAscii2(LabelText) then
  begin
    if (Length(LabelText) > 0) and
      (Length(LabelText) < 64) then
      Exit(LabelText);
    IdnaRaise('label empty or too long');
  end;
  { step 2: map, normalize and check }
  Prep := Nameprep(LabelText);
  { step 3: now it may be ASCII only }
  if IsAllAscii2(Prep) then
  begin
    if (Length(Prep) > 0) and (Length(Prep) < 64) then
      Exit(Prep);
    IdnaRaise('label empty or too long');
  end;
  { steps 4 and 5: the prefix must not be there yet }
  if (Length(Prep) >= 4) and
    (LowerAscii2(Copy(Prep, 1, 4)) = 'xn--') then
    IdnaRaise('Label starts with ACE prefix');
  { step 6 and 7: write it in Punycode with the prefix }
  Encoded := 'xn--' + PunycodeEncodeText(Prep);
  { step 8: a label has 63 characters at most }
  if (Length(Encoded) > 0) and (Length(Encoded) < 64) then
    Exit(Encoded);
  IdnaRaise('label empty or too long');
end;

function IdnaToUnicode(const LabelText: string): string;
var
  Decoded, Label2: string;
  I: Integer;
begin
  { far too long, so do not even try }
  if Length(LabelText) > 1024 then
    IdnaRaise('label way too long');
  { the prefix tells that the label was encoded }
  if (Length(LabelText) >= 4) and
    (Copy(LabelText, 1, 4) = 'xn--') then
  begin
    Decoded := PunycodeDecodeBytes(StrBytes2(
      Copy(LabelText, 5, Length(LabelText) - 4)), 'strict');
    { encode it again: the result has to be the same }
    Label2 := IdnaToAscii(Decoded);
    if LowerAscii2(LabelText) <> Label2 then
      raise ECodecsUnicodeError.Create(Format(
        '(%s, %s, %s)',
        [PythonReprStr('IDNA does not round-trip'),
        BytesRepr2(StrBytes2(LabelText)),
        BytesRepr2(StrBytes2(Label2))]));
    Result := Decoded;
    Exit;
  end;
  if not IsAllAscii2(LabelText) then
  begin
    { CPython: str(label, 'ascii') raises UnicodeDecodeError }
    for I := 1 to Length(LabelText) do
      if Byte(LabelText[I]) >= 128 then
        raise ECodecsUnicodeDecodeError.CreateAt(Format(
          '''ascii'' codec can''t decode byte 0x%s in position %d: ordinal not in range(128)',
          [Hex2Lower(Byte(LabelText[I])), I - 1]),
          I - 1, I - 1 + 1);
  end;
  Result := LabelText;
end;

type
  TIdnaCodec = class(TTextCodec)
  public
    function Name: string; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
    function MakeIncrementalDecoder(
      const Errors: string): TObject; override;
    function MakeIncrementalEncoder(
      const Errors: string): TObject; override;
  end;

  { both keep a label until its end is known }
  TIdnaIncEncoder = class(TIncrementalEncoder)
  private
    FErrors: string;
    FBuffer: string;
    { _buffer_encode; Size is the number of characters used }
    function BufferEncode(const S: string; Final: Boolean;
      out Size: Integer): TByteArray;
  public
    constructor Create(const AErrors: string);
    function Encode(const S: string;
      Final: Boolean = False): TByteArray; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
  end;

  TIdnaIncDecoder = class(TIncrementalDecoder)
  private
    FErrors: string;
    FBuffer: TByteArray;
    { _buffer_decode; Size is the number of bytes used }
    function BufferDecode(const B: TByteArray; Final: Boolean;
      out Size: Integer): string;
  public
    constructor Create(const AErrors: string);
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
  end;

function TIdnaCodec.Name: string;
begin
  Result := 'idna';
end;

function TIdnaCodec.EncodeText(const S: string;
  const Errors: string): TByteArray;
var
  Labels: TStringArray;
  I: Integer;
  TrailingDot: Boolean;
  OutText: string;
begin
  { no other way to handle errors than to raise one }
  if Errors <> 'strict' then
    IdnaRaise('unsupported error handling ' + Errors);
  Result := nil;
  if S = '' then
    Exit;
  { a plain name only needs a check }
  if IsAllAscii2(S) then
  begin
    Labels := SplitLabels(S, False);
    { only the last label may be empty, after a dot at the end }
    for I := 0 to High(Labels) - 1 do
      if (Length(Labels[I]) = 0) or
        (Length(Labels[I]) >= 64) then
        IdnaRaise('label empty or too long');
    if Length(Labels[High(Labels)]) >= 64 then
      IdnaRaise('label too long');
    Result := StrBytes2(S);
    Exit;
  end;
  { now all four kinds of dots count }
  Labels := SplitLabels(S, True);
  TrailingDot := False;
  { a dot at the end leaves an empty label, which is put back later }
  if (Length(Labels) > 0) and
    (Labels[High(Labels)] = '') then
  begin
    TrailingDot := True;
    SetLength(Labels, Length(Labels) - 1);
  end;
  OutText := '';
  for I := 0 to High(Labels) do
  begin
    { always an ordinary dot, whatever the text had }
    if I > 0 then
      OutText := OutText + '.';
    OutText := OutText + IdnaToAscii(Labels[I]);
  end;
  if TrailingDot then
    OutText := OutText + '.';
  Result := StrBytes2(OutText);
end;

function TIdnaCodec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  S: string;
  Labels: TStringArray;
  I: Integer;
  TrailingDot, HasAce: Boolean;
  OutText: string;
begin
  { as in Python, only strict is allowed }
  if Errors <> 'strict' then
    IdnaRaise('Unsupported error handling ' + Errors);
  Result := '';
  if Length(B) = 0 then
    Exit;
  S := '';
  for I := 0 to High(B) do
    S := S + Chr(B[I]);
  { nothing to do without an encoded label }
  HasAce := Pos('xn--', S) > 0;
  if (not HasAce) and IsAllAscii2(S) then
  begin
    Result := S;
    Exit;
  end;
  Labels := SplitLabelsBytes(B);
  TrailingDot := False;
  { a dot at the end, as above }
  if (Length(Labels) > 0) and
    (Labels[High(Labels)] = '') then
  begin
    TrailingDot := True;
    SetLength(Labels, Length(Labels) - 1);
  end;
  OutText := '';
  for I := 0 to High(Labels) do
  begin
    { put the dots back }
    if I > 0 then
      OutText := OutText + '.';
    OutText := OutText + IdnaToUnicode(Labels[I]);
  end;
  if TrailingDot then
    OutText := OutText + '.';
  Result := OutText;
end;

function TIdnaCodec.MakeIncrementalDecoder(
  const Errors: string): TObject;
begin
  Result := TIdnaIncDecoder.Create(Errors);
end;

function TIdnaCodec.MakeIncrementalEncoder(
  const Errors: string): TObject;
begin
  Result := TIdnaIncEncoder.Create(Errors);
end;

{ take off the last label when it is empty or may still
  grow; the result tells whether a dot follows the rest }
function CutLastLabel(var Labels: TStringArray;
  Final: Boolean): Boolean;
begin
  Result := False;
  if Labels[High(Labels)] = '' then
  begin
    Result := True;
    SetLength(Labels, Length(Labels) - 1);
  end
  else if not Final then
  begin
    SetLength(Labels, Length(Labels) - 1);
    Result := Length(Labels) > 0;
  end;
end;

constructor TIdnaIncEncoder.Create(const AErrors: string);
begin
  inherited Create;
  FErrors := AErrors;
  FBuffer := '';
end;

function TIdnaIncEncoder.BufferEncode(const S: string;
  Final: Boolean; out Size: Integer): TByteArray;
var
  Labels: TStringArray;
  I: Integer;
  TrailingDot: Boolean;
  OutText: string;
begin
  Size := 0;
  if FErrors <> 'strict' then
    IdnaRaise('unsupported error handling ' + FErrors);
  if S = '' then
    Exit(nil);
  Labels := SplitLabels(S, True);
  TrailingDot := CutLastLabel(Labels, Final);
  OutText := '';
  for I := 0 to High(Labels) do
  begin
    { always an ordinary dot, whatever the text had }
    if Size > 0 then
    begin
      OutText := OutText + '.';
      Inc(Size);
    end;
    OutText := OutText + IdnaToAscii(Labels[I]);
    Inc(Size, Length(CodepointsOf2(Labels[I])));
  end;
  if TrailingDot then
  begin
    OutText := OutText + '.';
    Inc(Size);
  end;
  Result := StrBytes2(OutText);
end;

function TIdnaIncEncoder.Encode(const S: string;
  Final: Boolean): TByteArray;
var
  Data: string;
  Cps: TIntArray;
  I, Size: Integer;
begin
  Data := FBuffer + S;
  { after an error the old buffer is still there }
  Result := BufferEncode(Data, Final, Size);
  Cps := CodepointsOf2(Data);
  FBuffer := '';
  for I := Size to High(Cps) do
    FBuffer := FBuffer + Utf8OfCp2(Cps[I]);
end;

procedure TIdnaIncEncoder.Reset;
begin
  FBuffer := '';
end;

function TIdnaIncEncoder.GetState: TByteArray;
begin
  Result := StrBytes2(FBuffer);
end;

procedure TIdnaIncEncoder.SetState(const State: TByteArray);
begin
  SetLength(FBuffer, Length(State));
  if Length(State) > 0 then
    Move(State[0], FBuffer[1], Length(State));
end;

constructor TIdnaIncDecoder.Create(const AErrors: string);
begin
  inherited Create;
  FErrors := AErrors;
  FBuffer := nil;
end;

function TIdnaIncDecoder.BufferDecode(const B: TByteArray;
  Final: Boolean; out Size: Integer): string;
var
  Labels: TStringArray;
  I: Integer;
  TrailingDot: Boolean;
begin
  Size := 0;
  Result := '';
  if FErrors <> 'strict' then
    IdnaRaise('Unsupported error handling ' + FErrors);
  if Length(B) = 0 then
    Exit;
  { it must be ASCII; this raises otherwise }
  Labels := SplitLabels(Codecs.CodecDecodeBytes(B, 'ascii'),
    False);
  TrailingDot := CutLastLabel(Labels, Final);
  for I := 0 to High(Labels) do
  begin
    if I > 0 then
      Result := Result + '.';
    Result := Result + IdnaToUnicode(Labels[I]);
    { an empty label at the front counts no dot, as in Python }
    if Size > 0 then
      Inc(Size);
    Inc(Size, Length(Labels[I]));
  end;
  if TrailingDot then
  begin
    Result := Result + '.';
    Inc(Size);
  end;
end;

function TIdnaIncDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
var
  Data: TByteArray;
  Size: Integer;
begin
  Data := System.Copy(FBuffer);
  SetLength(Data, Length(FBuffer) + Length(B));
  if Length(B) > 0 then
    Move(B[0], Data[Length(FBuffer)], Length(B));
  { after an error the old buffer is still there }
  Result := BufferDecode(Data, Final, Size);
  FBuffer := System.Copy(Data, Size, Length(Data));
end;

procedure TIdnaIncDecoder.Reset;
begin
  FBuffer := nil;
end;

function TIdnaIncDecoder.GetState: TByteArray;
begin
  Result := System.Copy(FBuffer);
end;

procedure TIdnaIncDecoder.SetState(const State: TByteArray);
begin
  FBuffer := System.Copy(State);
end;

{ ---- registration ---- }

function AliasesFor(const Canonical: string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  { all other names that lead to this codec }
  for I := 0 to High(ENCODING_ALIASES) do
    if ENCODING_ALIASES[I].Canonical = Canonical then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := ENCODING_ALIASES[I].Alias;
    end;
end;

procedure RegisterCharmap(const Canon: string;
  const Table: TDecodeTable);
begin
  RegisterCodec(TCharmapCodec.Create(Canon, Table,
    AliasesFor(Canon)));
end;


procedure RegisterCjkCodecs;
var
  Names: TStringArray;
  I: Integer;
begin
  Names := CjkCodecs.CjkCodecNames;
  for I := 0 to High(Names) do
    RegisterCodec(CjkCodecs.GetCodec(Names[I], AliasesFor(Names[I])));
end;

procedure RegisterEncodings;
begin
{ a call of RegisterCharmap for each table with one byte }
{$I charmap_register.inc}
  RegisterCodec(TPunycodeCodec.Create);
  RegisterCodec(TIdnaCodec.Create);
  RegisterCjkCodecs;
end;

initialization
  { done when the program starts, so the names are always known }
  RegisterEncodings;
  CodePages.RegisterCodePages;

end.
