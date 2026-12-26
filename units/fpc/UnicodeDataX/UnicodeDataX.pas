unit UnicodeDataX;

{ UnicodeDataX - Free Pascal port of Python's unicodedata module: the names,
  categories, numbers and normal forms of all characters of Unicode 15.0.

  Translated from CPython 3.12.13 Modules/unicodedata.c; the tables are
  those of unicodedata_db.h and unicodename_db.h (Unicode Character
  Database). See NOTICE.md for attribution and the change summary
  (PSF-2.0; full license text in LICENSE-PSF.txt).

  The unit is UnicodeDataX because Free Pascal has a unit unicodedata, the
  tables behind its own UnicodeString collation, with another interface.

  Every routine is there for the current database, as in the module, and as
  a method of TUcd: Ucd320 is unicodedata.ucd_3_2_0, the database of
  Unicode 3.2.0.

  A program that uses this unit has all names in the \N escapes of the
  units Codecs and Re, and the error handler "namereplace" of Codecs: the
  unit puts itself into PyTypes.CharNameHook and PyTypes.CharLookupHook.
  Without it they know a few thousand names, or none. It is not a part of
  them because its tables make a program about 900 KB larger.

  Adaptations:
    - A character is a string of UTF-8 text with one character; anything
      else is a TypeError. In a text to normalize, a byte that is not UTF-8
      is kept: it stands for a character without properties. A surrogate is
      its three bytes.
    - Decimal, Digit, Numeric and Name without a default raise ValueError,
      as in Python; with one they give the default.
    - Texts are compared and changed as arrays of code points; Python's
      shortcut for ASCII text is taken for all forms.
  Down-port seams:
    - exceptions -> error codes (raise sites are marked)
    - dynamic arrays -> caller buffers + count }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors;

const
  { unicodedata.unidata_version }
  UnidataVersion = '15.0.0';

type
  TLongWordArray = array of LongWord;

  { a database: the current one, or the one of Unicode 3.2.0 }
  TUcd = class
  private
    FOld: Boolean;
    function CodeOf(const Routine, Chr: string): LongWord;
    function OldRecordOf(Cp: LongWord): Integer;
    function IsUnassigned(Cp: LongWord): Boolean;
    function FindName(Cp: LongWord; WithSpecial: Boolean;
      out AName: string): Boolean;
    function FindCode(const AName: string; WithSequences: Boolean;
      out Cp: LongWord): Boolean;
    function Decompose(const Text: TLongWordArray; K: Boolean):
      TLongWordArray;
    function Compose(const Text: TLongWordArray; K: Boolean): TLongWordArray;
    function QuickCheck(const Text: TLongWordArray; Nfc, K,
      YesOnly: Boolean): Integer;
  public
    constructor Create(AOld: Boolean);
    { unidata_version }
    function Version: string;
    { the general category, such as Lu }
    function Category(const Chr: string): string;
    function Bidirectional(const Chr: string): string;
    { the canonical combining class }
    function Combining(const Chr: string): Integer;
    function Mirrored(const Chr: string): Integer;
    function EastAsianWidth(const Chr: string): string;
    function Decomposition(const Chr: string): string;
    function Decimal(const Chr: string): Integer; overload;
    function Decimal(const Chr: string; Default: Integer): Integer; overload;
    function Digit(const Chr: string): Integer; overload;
    function Digit(const Chr: string; Default: Integer): Integer; overload;
    function Numeric(const Chr: string): Double; overload;
    function Numeric(const Chr: string; Default: Double): Double; overload;
    function Name(const Chr: string): string; overload;
    function Name(const Chr, Default: string): string; overload;
    { the character, or the characters of a named sequence }
    function Lookup(const AName: string): string;
    { Form is NFC, NFKC, NFD or NFKD }
    function Normalize(const Form, Text: string): string;
    function IsNormalized(const Form, Text: string): Boolean;
  end;

var
  { ucd_3_2_0 }
  Ucd320: TUcd;

function Category(const Chr: string): string;
function Bidirectional(const Chr: string): string;
function Combining(const Chr: string): Integer;
function Mirrored(const Chr: string): Integer;
function EastAsianWidth(const Chr: string): string;
function Decomposition(const Chr: string): string;
function Decimal(const Chr: string): Integer; overload;
function Decimal(const Chr: string; Default: Integer): Integer; overload;
function Digit(const Chr: string): Integer; overload;
function Digit(const Chr: string; Default: Integer): Integer; overload;
function Numeric(const Chr: string): Double; overload;
function Numeric(const Chr: string; Default: Double): Double; overload;
function Name(const Chr: string): string; overload;
function Name(const Chr, Default: string): string; overload;
function Lookup(const AName: string): string;
function Normalize(const Form, Text: string): string;
function IsNormalized(const Form, Text: string): Boolean;

implementation

type
  TUcdRecord = record
    { Cat, Bidir and Width are places in the lists of names; Quick has two
      bits for each normal form }
    Cat, Comb, Bidir, Mirr, Width, Quick: Byte;
  end;
  { what was different in 3.2.0; 255 for what was not, and Cat is 0 for a
    character that did not exist }
  TUcdChange = record
    Bidir, Cat, Dec, Mirr, Width: Byte;
  end;
  { Count + 1 code points from Start on have the numbers from Index on }
  TUcdReindex = record
    Start: LongWord;
    Count, Index: SmallInt;
  end;
  TUcdPair = record
    Cp, Value: LongWord;
  end;
  TUcdNumber = record
    Cp: LongWord;
    Dec, Dig: ShortInt;
    Num: Double;
  end;
  TUcdSequence = record
    Len: Integer;
    Cps: array[0..3] of Word;
  end;

{$I ucd_tables.inc}
{$I ucd_names.inc}

const
  { QuickcheckResult }
  qcYes = 0;
  qcMaybe = 1;
  qcNo = 2;

  { Hangul syllables are computed from the numbers of their three parts }
  SBase = $AC00;
  LBase = $1100;
  VBase = $1161;
  TBase = $11A7;
  LCount = 19;
  VCount = 21;
  TCount = 28;
  NCount = VCount * TCount;
  SCount = LCount * NCount;

  HangulL: array[0..LCount - 1] of string = ('G', 'GG', 'N', 'D', 'DD', 'R',
    'M', 'B', 'BB', 'S', 'SS', '', 'J', 'JJ', 'C', 'K', 'T', 'P', 'H');
  HangulV: array[0..VCount - 1] of string = ('A', 'AE', 'YA', 'YAE', 'EO',
    'E', 'YEO', 'YE', 'O', 'WA', 'WAE', 'OE', 'YO', 'U', 'WEO', 'WE', 'WI',
    'YU', 'EU', 'YI', 'I');
  HangulT: array[0..TCount - 1] of string = ('', 'G', 'GG', 'GS', 'N', 'NJ',
    'NH', 'D', 'L', 'LG', 'LM', 'LB', 'LS', 'LT', 'LP', 'LH', 'M', 'B',
    'BS', 'S', 'SS', 'NG', 'J', 'C', 'K', 'T', 'P', 'H');

  HangulPrefix = 'HANGUL SYLLABLE ';
  CjkPrefix = 'CJK UNIFIED IDEOGRAPH-';
  NameMaxLen = 256;

var
  { the database of the module }
  Current: TUcd;

{ ---- text ---- }

{ the code point at I, which goes on to the next one. A byte that is not
  UTF-8 gives $110000 and its value, no code point, which TextOf turns
  back. }
function NextCp(const S: string; var I: Integer): LongWord;
var
  B: Byte;
  N, K: Integer;
  Low: LongWord;
begin
  B := Ord(S[I]);
  Result := B;
  Inc(I);
  if B < $80 then
    Exit;
  N := 0;
  Low := 0;
  case B of
    $C2..$DF:
      begin
        N := 1;
        Low := $80;
        Result := B and $1F;
      end;
    $E0..$EF:
      begin
        N := 2;
        Low := $800;
        Result := B and $0F;
      end;
    $F0..$F4:
      begin
        N := 3;
        Low := $10000;
        Result := B and $07;
      end;
  end;
  if (N > 0) and (I + N - 1 <= Length(S)) then
  begin
    K := 0;
    while (K < N) and (Ord(S[I + K]) and $C0 = $80) do
    begin
      Result := (Result shl 6) or LongWord(Ord(S[I + K]) and $3F);
      Inc(K);
    end;
    if (K = N) and (Result >= Low) and (Result < $110000) then
    begin
      Inc(I, N);
      Exit;
    end;
  end;
  Result := $110000 + B;
end;

function CpsOf(const S: string): TLongWordArray;
var
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  I := 1;
  N := 0;
  while I <= Length(S) do
  begin
    Result[N] := NextCp(S, I);
    Inc(N);
  end;
  SetLength(Result, N);
end;

function TextOf(const Cps: array of LongWord): string;
var
  Cp: LongWord;
  N: Integer;

  procedure Put(B: LongWord);
  begin
    Inc(N);
    Result[N] := Chr(B);
  end;

begin
  Result := '';
  SetLength(Result, 4 * Length(Cps));
  N := 0;
  for Cp in Cps do
    if Cp >= $110000 then
      Put(Cp - $110000)
    else if Cp < $80 then
      Put(Cp)
    else if Cp < $800 then
    begin
      Put($C0 or (Cp shr 6));
      Put($80 or (Cp and $3F));
    end
    else if Cp < $10000 then
    begin
      Put($E0 or (Cp shr 12));
      Put($80 or ((Cp shr 6) and $3F));
      Put($80 or (Cp and $3F));
    end
    else
    begin
      Put($F0 or (Cp shr 18));
      Put($80 or ((Cp shr 12) and $3F));
      Put($80 or ((Cp shr 6) and $3F));
      Put($80 or (Cp and $3F));
    end;
  SetLength(Result, N);
end;

{ ---- the tables ---- }

{ _getrecord_ex, as the number of the record }
function RecordOf(Cp: LongWord): Integer; inline;
begin
  if Cp >= $110000 then
    Exit(0);
  Result := Index2[(LongWord(Index1[Cp shr UCD_SHIFT]) shl UCD_SHIFT) +
    (Cp and (1 shl UCD_SHIFT - 1))];
end;

{ the place in NumberValues, or -1 }
function NumberOf(Cp: LongWord): Integer;
var
  Lo, Hi: Integer;
begin
  Lo := 0;
  Hi := High(NumberValues);
  while Lo <= Hi do
  begin
    Result := (Lo + Hi) div 2;
    if NumberValues[Result].Cp = Cp then
      Exit;
    if NumberValues[Result].Cp < Cp then
      Lo := Result + 1
    else
      Hi := Result - 1;
  end;
  Result := -1;
end;

constructor TUcd.Create(AOld: Boolean);
begin
  inherited Create;
  FOld := AOld;
end;

function TUcd.Version: string;
begin
  if FOld then
    Result := '3.2.0'
  else
    Result := UnidataVersion;
end;

{ the argument clinic's conversion of one character }
function TUcd.CodeOf(const Routine, Chr: string): LongWord;
var
  I: Integer;
begin
  I := 1;
  Result := 0;
  if Chr <> '' then
    Result := NextCp(Chr, I);
  if (Chr = '') or (I <= Length(Chr)) then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create(Routine +
      ' must be a unicode character, not str');
end;

{ get_change_3_2_0, as the number of the record }
function TUcd.OldRecordOf(Cp: LongWord): Integer;
begin
  if Cp >= $110000 then
    Exit(0);
  Result := OldData[(Integer(OldIndex[Cp shr 7]) shl 7) + Integer(Cp and 127)];
end;

{ is this the old database, and is the character not in it? }
function TUcd.IsUnassigned(Cp: LongWord): Boolean;
begin
  Result := FOld and (OldRecords[OldRecordOf(Cp)].Cat = 0);
end;

{ ---- properties ---- }

function TUcd.Category(const Chr: string): string;
var
  Cp: LongWord;
  Index: Integer;
begin
  Cp := CodeOf('category() argument', Chr);
  Index := Records[RecordOf(Cp)].Cat;
  if FOld and (OldRecords[OldRecordOf(Cp)].Cat <> $FF) then
    Index := OldRecords[OldRecordOf(Cp)].Cat;
  Result := CategoryNames[Index];
end;

function TUcd.Bidirectional(const Chr: string): string;
var
  Cp: LongWord;
  Index: Integer;
begin
  Cp := CodeOf('bidirectional() argument', Chr);
  Index := Records[RecordOf(Cp)].Bidir;
  if IsUnassigned(Cp) then
    Index := 0
  else if FOld and (OldRecords[OldRecordOf(Cp)].Bidir <> $FF) then
    Index := OldRecords[OldRecordOf(Cp)].Bidir;
  Result := BidirNames[Index];
end;

function TUcd.Combining(const Chr: string): Integer;
var
  Cp: LongWord;
begin
  Cp := CodeOf('combining() argument', Chr);
  if IsUnassigned(Cp) then
    Result := 0
  else
    Result := Records[RecordOf(Cp)].Comb;
end;

function TUcd.Mirrored(const Chr: string): Integer;
var
  Cp: LongWord;
begin
  Cp := CodeOf('mirrored() argument', Chr);
  Result := Records[RecordOf(Cp)].Mirr;
  if IsUnassigned(Cp) then
    Result := 0
  else if FOld and (OldRecords[OldRecordOf(Cp)].Mirr <> $FF) then
    Result := OldRecords[OldRecordOf(Cp)].Mirr;
end;

function TUcd.EastAsianWidth(const Chr: string): string;
var
  Cp: LongWord;
  Index: Integer;
begin
  Cp := CodeOf('east_asian_width() argument', Chr);
  Index := Records[RecordOf(Cp)].Width;
  if IsUnassigned(Cp) then
    Index := 0
  else if FOld and (OldRecords[OldRecordOf(Cp)].Width <> $FF) then
    Index := OldRecords[OldRecordOf(Cp)].Width;
  Result := WidthNames[Index];
end;

{ the place of the decomposition in DecompData: a head with its length in the
  high byte and the number of its prefix in the low one, then the characters }
function DecompOf(Cp: LongWord): Integer;
begin
  if Cp >= $110000 then
    Exit(0);
  Result := DecompIndex2[(Integer(DecompIndex1[Cp shr UCD_DECOMP_SHIFT]) shl
    UCD_DECOMP_SHIFT) + Integer(Cp and (1 shl UCD_DECOMP_SHIFT - 1))];
end;

function TUcd.Decomposition(const Chr: string): string;
var
  Cp: LongWord;
  Index, I: Integer;
begin
  Cp := CodeOf('decomposition() argument', Chr);
  if IsUnassigned(Cp) then
    Exit('');
  Index := DecompOf(Cp);
  Result := DecompPrefix[DecompData[Index] and 255];
  for I := 1 to DecompData[Index] shr 8 do
  begin
    if Result <> '' then
      Result := Result + ' ';
    Result := Result + IntToHex(Int64(DecompData[Index + I]), 4);
  end;
end;

{ ---- numbers ---- }

function TUcd.Decimal(const Chr: string; Default: Integer): Integer;
var
  Cp: LongWord;
  N: Integer;
begin
  Cp := CodeOf('decimal() argument 1', Chr);
  if IsUnassigned(Cp) then
    Exit(Default);
  if FOld and (OldRecords[OldRecordOf(Cp)].Dec <> $FF) then
    Exit(OldRecords[OldRecordOf(Cp)].Dec);
  N := NumberOf(Cp);
  if (N >= 0) and (NumberValues[N].Dec >= 0) then
    Result := NumberValues[N].Dec
  else
    Result := Default;
end;

function TUcd.Decimal(const Chr: string): Integer;
begin
  Result := Decimal(Chr, -1);
  if Result < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('not a decimal');
end;

{ this one does not look at the old database, in Python either }
function TUcd.Digit(const Chr: string; Default: Integer): Integer;
var
  N: Integer;
begin
  N := NumberOf(CodeOf('digit() argument 1', Chr));
  if (N >= 0) and (NumberValues[N].Dig >= 0) then
    Result := NumberValues[N].Dig
  else
    Result := Default;
end;

function TUcd.Digit(const Chr: string): Integer;
begin
  Result := Digit(Chr, -1);
  if Result < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('not a digit');
end;

function TUcd.Numeric(const Chr: string; Default: Double): Double;
var
  Cp: LongWord;
  N: Integer;
begin
  Cp := CodeOf('numeric() argument 1', Chr);
  if IsUnassigned(Cp) then
    Exit(Default);
  if FOld and (OldRecords[OldRecordOf(Cp)].Dec <> $FF) then
    Exit(OldRecords[OldRecordOf(Cp)].Dec);
  N := NumberOf(Cp);
  if N >= 0 then
    Result := NumberValues[N].Num
  else
    Result := Default;
end;

{ U+0F33 is minus one half; -1 is the number of no character }
function TUcd.Numeric(const Chr: string): Double;
begin
  Result := Numeric(Chr, -1);
  if Result = -1 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('not a numeric character');
end;

{ ---- names ---- }

function IsUnifiedIdeograph(Cp: LongWord): Boolean;
begin
  case Cp of
    $3400..$4DBF, $4E00..$9FFF, $20000..$2A6DF, $2A700..$2B739,
    $2B740..$2B81D, $2B820..$2CEA1, $2CEB0..$2EBE0, $30000..$3134A,
    $31350..$323AF: Result := True;
  else
    Result := False;
  end;
end;

{ aliases and named sequences have a place in the private use area, by which
  the tables of names know them }
function IsAlias(Cp: LongWord): Boolean;
begin
  Result := (Cp >= UCD_aliases_start) and (Cp < UCD_aliases_end);
end;

function IsNamedSeq(Cp: LongWord): Boolean;
begin
  Result := (Cp >= UCD_named_sequences_start) and
    (Cp < UCD_named_sequences_end);
end;

{ _getucname }
function TUcd.FindName(Cp: LongWord; WithSpecial: Boolean;
  out AName: string): Boolean;
var
  SIndex, Offset, Cell, W: Integer;
  B: Byte;
begin
  AName := '';
  Result := False;
  if Cp >= $110000 then
    Exit;
  { 3.2.0 has no aliases and no sequences }
  if (IsAlias(Cp) or IsNamedSeq(Cp)) and (FOld or not WithSpecial) then
    Exit;
  if IsUnassigned(Cp) then
    Exit;
  if (Cp >= SBase) and (Cp < SBase + SCount) then
  begin
    SIndex := Integer(Cp) - SBase;
    AName := HangulPrefix + HangulL[SIndex div NCount] +
      HangulV[(SIndex mod NCount) div TCount] + HangulT[SIndex mod TCount];
    Exit(True);
  end;
  if IsUnifiedIdeograph(Cp) then
  begin
    AName := CjkPrefix + IntToHex(Int64(Cp), 1);
    Exit(True);
  end;
  Cell := (Integer(PhraseOffset1[Cp shr UCD_phrasebook_shift]) shl
    UCD_phrasebook_shift) +
    Integer(Cp and (1 shl UCD_phrasebook_shift - 1));
  Offset := PhraseOffset2[Cell];
  if Offset = 0 then
    Exit;
  repeat
    { the number of a word has one byte or two }
    W := Phrasebook[Offset] - UCD_phrasebook_short;
    if W >= 0 then
    begin
      W := (W shl 8) + Phrasebook[Offset + 1];
      Inc(Offset, 2);
    end
    else
    begin
      W := Phrasebook[Offset];
      Inc(Offset);
    end;
    if AName <> '' then
      AName := AName + ' ';
    { the last letter of a word has bit 7; an empty one ends the name }
    W := LexiconOffset[W];
    B := Lexicon[W];
    while B < 128 do
    begin
      AName := AName + Chr(B);
      Inc(W);
      B := Lexicon[W];
    end;
    if B <> 128 then
      AName := AName + Chr(B and 127);
  until B = 128;
  Result := True;
end;

{ _gethash, of the name in upper case }
function NameHash(const AName: string): LongWord;
var
  C: Char;
  High8: LongWord;
begin
  Result := 0;
  for C in AName do
  begin
    Result := LongWord((QWord(Result) * UCD_code_magic + Ord(C)) and
      $FFFFFFFF);
    High8 := Result shr 24;
    if High8 <> 0 then
      Result := (Result xor High8) and $FFFFFF;
  end;
end;

{ find_syllable: the longest part that Rest begins with }
function FindSyllable(const Parts: array of string; var Rest: string):
  Integer;
var
  I, Len: Integer;
begin
  Result := -1;
  Len := -1;
  for I := 0 to High(Parts) do
    if (Length(Parts[I]) > Len) and
      (Copy(Rest, 1, Length(Parts[I])) = Parts[I]) then
    begin
      Len := Length(Parts[I]);
      Result := I;
    end;
  if Len > 0 then
    Delete(Rest, 1, Len);
end;

{ _getcode }
function TUcd.FindCode(const AName: string; WithSequences: Boolean;
  out Cp: LongWord): Boolean;
const
  Mask = UCD_code_size - 1;
var
  Rest, Upper, Found: string;
  L, V, T: Integer;
  H, I, Step, Value: LongWord;
  C: Char;
begin
  Cp := 0;
  Result := False;
  if Copy(AName, 1, Length(HangulPrefix)) = HangulPrefix then
  begin
    Rest := Copy(AName, Length(HangulPrefix) + 1, MaxInt);
    L := FindSyllable(HangulL, Rest);
    V := FindSyllable(HangulV, Rest);
    T := FindSyllable(HangulT, Rest);
    if (L < 0) or (V < 0) or (T < 0) or (Rest <> '') then
      Exit;
    Cp := SBase + (L * VCount + V) * TCount + T;
    Exit(True);
  end;
  if Copy(AName, 1, Length(CjkPrefix)) = CjkPrefix then
  begin
    { four or five digits, in upper case }
    Rest := Copy(AName, Length(CjkPrefix) + 1, MaxInt);
    if not (Length(Rest) in [4, 5]) then
      Exit;
    for C in Rest do
      case C of
        '0'..'9': Cp := Cp * 16 + Ord(C) - Ord('0');
        'A'..'F': Cp := Cp * 16 + Ord(C) - Ord('A') + 10;
      else
        Exit;
      end;
    Exit(IsUnifiedIdeograph(Cp));
  end;
  { a dictionary of Python }
  Upper := UpperCase(AName);
  H := NameHash(Upper);
  I := (not H) and Mask;
  Step := (H xor (H shr 3)) and Mask;
  if Step = 0 then
    Step := Mask;
  while True do
  begin
    Value := CodeHash[I];
    if Value = 0 then
      Exit;
    if FindName(Value, True, Found) and (Found = Upper) then
      Break;
    I := (I + Step) and Mask;
    Step := Step shl 1;
    if Step > Mask then
      Step := Step xor UCD_code_poly;
  end;
  if IsNamedSeq(Value) and not WithSequences then
    Exit;
  if IsAlias(Value) then
    Cp := NameAliases[Value - UCD_aliases_start]
  else
    Cp := Value;
  Result := True;
end;

function TUcd.Name(const Chr: string): string;
begin
  if not FindName(CodeOf('name() argument 1', Chr), False, Result) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('no such name');
end;

function TUcd.Name(const Chr, Default: string): string;
begin
  if not FindName(CodeOf('name() argument 1', Chr), False, Result) then
    Result := Default;
end;

function TUcd.Lookup(const AName: string): string;
var
  Cp: LongWord;
  Cps: TLongWordArray;
  I: Integer;
begin
  if Length(AName) > NameMaxLen then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('name too long');
  if not FindCode(AName, True, Cp) then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('undefined character name ''' + AName + '''');
  if not IsNamedSeq(Cp) then
    Exit(TextOf([Cp]));
  Cps := nil;
  Cp := Cp - UCD_named_sequences_start;
  SetLength(Cps, NamedSequences[Cp].Len);
  for I := 0 to High(Cps) do
    Cps[I] := NamedSequences[Cp].Cps[I];
  Result := TextOf(Cps);
end;

{ ---- normal forms ---- }

{ nfd_nfkd }
function TUcd.Decompose(const Text: TLongWordArray; K: Boolean):
  TLongWordArray;
var
  Stack: array[0..19] of LongWord;
  Depth, Count, I, J, N, Index: Integer;
  Cp, SIndex: LongWord;
  Prev, Cur: Byte;
  Changed: Boolean;

  procedure Put(Value: LongWord);
  begin
    if N = Length(Result) then
      SetLength(Result, 2 * N + 10);
    Result[N] := Value;
    Inc(N);
  end;

begin
  Result := nil;
  SetLength(Result, Length(Text) + 10);
  N := 0;
  for I := 0 to High(Text) do
  begin
    Stack[0] := Text[I];
    Depth := 1;
    while Depth > 0 do
    begin
      Dec(Depth);
      Cp := Stack[Depth];
      if (Cp >= SBase) and (Cp < SBase + SCount) then
      begin
        SIndex := Cp - SBase;
        Put(LBase + SIndex div NCount);
        Put(VBase + (SIndex mod NCount) div TCount);
        if SIndex mod TCount <> 0 then
          Put(TBase + SIndex mod TCount);
        Continue;
      end;
      { corrections since 3.2.0 }
      if FOld then
      begin
        Changed := False;
        for J := 0 to High(OldNorm) do
          if OldNorm[J].Cp = Cp then
          begin
            Stack[Depth] := OldNorm[J].Value;
            Inc(Depth);
            Changed := True;
          end;
        if Changed then
          Continue;
      end;
      Index := 0;
      if not IsUnassigned(Cp) then
        Index := DecompOf(Cp);
      Count := DecompData[Index] shr 8;
      { with a prefix it is a compatibility decomposition }
      if (Count = 0) or ((DecompData[Index] and 255 <> 0) and not K) then
      begin
        Put(Cp);
        Continue;
      end;
      for J := Count downto 1 do
      begin
        Stack[Depth] := DecompData[Index + J];
        Inc(Depth);
      end;
    end;
  end;
  SetLength(Result, N);

  { sort canonically }
  if N = 0 then
    Exit;
  Prev := Records[RecordOf(Result[0])].Comb;
  for I := 1 to N - 1 do
  begin
    Cur := Records[RecordOf(Result[I])].Comb;
    if (Prev = 0) or (Cur = 0) or (Prev <= Cur) then
    begin
      Prev := Cur;
      Continue;
    end;
    { it belongs further to the left }
    J := I - 1;
    while True do
    begin
      Cp := Result[J + 1];
      Result[J + 1] := Result[J];
      Result[J] := Cp;
      Dec(J);
      if J < 0 then
        Break;
      Prev := Records[RecordOf(Result[J])].Comb;
      if (Prev = 0) or (Prev <= Cur) then
        Break;
    end;
    Prev := Records[RecordOf(Result[I])].Comb;
  end;
end;

{ find_nfc_index }
function NfcIndex(const Table: array of TUcdReindex; Cp: LongWord): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Table) do
  begin
    if (Table[I].Start = 0) or (Cp < Table[I].Start) then
      Break;
    if Cp <= Table[I].Start + LongWord(Table[I].Count) then
      Exit(Table[I].Index + Integer(Cp - Table[I].Start));
  end;
  Result := -1;
end;

{ nfc_nfkc }
function TUcd.Compose(const Text: TLongWordArray; K: Boolean):
  TLongWordArray;
var
  Data: TLongWordArray;
  { characters that went into one before them }
  Used: array of Boolean;
  I, J, N, F, L, Index: Integer;
  Cp: LongWord;
  Comb, Comb1: Byte;
begin
  Data := Decompose(Text, K);
  Result := nil;
  SetLength(Result, Length(Data));
  Used := nil;
  SetLength(Used, Length(Data));
  N := 0;
  I := 0;
  while I < Length(Data) do
  begin
    if Used[I] then
    begin
      Inc(I);
      Continue;
    end;
    Cp := Data[I];
    { Hangul; there are no pairs of a syllable and a T, as all is
      decomposed }
    if (Cp >= LBase) and (Cp < LBase + LCount) and (I + 1 < Length(Data)) and
      (Data[I + 1] >= VBase) and (Data[I + 1] < VBase + VCount) then
    begin
      Cp := SBase + ((Cp - LBase) * VCount + (Data[I + 1] - VBase)) * TCount;
      Inc(I, 2);
      if (I < Length(Data)) and (Data[I] > TBase) and
        (Data[I] < TBase + TCount) then
      begin
        Cp := Cp + (Data[I] - TBase);
        Inc(I);
      end;
      Result[N] := Cp;
      Inc(N);
      Continue;
    end;
    Result[N] := Cp;
    F := NfcIndex(NfcFirst, Cp);
    if F >= 0 then
    begin
      { find the next character that is not blocked }
      J := I + 1;
      Comb := 0;
      while J < Length(Data) do
      begin
        Comb1 := Records[RecordOf(Data[J])].Comb;
        if Comb <> 0 then
        begin
          if Comb1 = 0 then
            Break;
          if Comb >= Comb1 then
          begin
            Inc(J);
            Continue;
          end;
        end;
        Cp := 0;
        L := NfcIndex(NfcLast, Data[J]);
        if L >= 0 then
        begin
          Index := F * UCD_TOTAL_LAST + L;
          Cp := CompData[(Integer(CompIndex[Index shr UCD_COMP_SHIFT]) shl
            UCD_COMP_SHIFT) + (Index and (1 shl UCD_COMP_SHIFT - 1))];
        end;
        if Cp = 0 then
        begin
          { they do not combine; behind a starter nothing can }
          if Comb1 = 0 then
            Break;
          Comb := Comb1;
          Inc(J);
          Continue;
        end;
        Result[N] := Cp;
        Used[J] := True;
        Inc(J);
        F := NfcIndex(NfcFirst, Cp);
        if F < 0 then
          Break;
      end;
    end;
    Inc(N);
    Inc(I);
  end;
  SetLength(Result, N);
end;

{ is_normalized_quickcheck }
function TUcd.QuickCheck(const Text: TLongWordArray; Nfc, K,
  YesOnly: Boolean): Integer;
var
  Cp: LongWord;
  R, Shift: Integer;
  Prev: Byte;
begin
  if FOld then
    Exit(qcMaybe);
  Shift := 4 * Ord(Nfc) + 2 * Ord(K);
  Result := qcYes;
  Prev := 0;
  for Cp in Text do
  begin
    R := RecordOf(Cp);
    if (Records[R].Comb <> 0) and (Prev > Records[R].Comb) then
      Exit(qcNo);
    Prev := Records[R].Comb;
    case (Records[R].Quick shr Shift) and 3 of
      qcNo:
        if YesOnly then
          Exit(qcMaybe)
        else
          Exit(qcNo);
      qcMaybe: Result := qcMaybe;
    end;
    if YesOnly and (Result = qcMaybe) then
      Exit;
  end;
end;

procedure FormOf(const Form: string; out Nfc, K: Boolean);
begin
  Nfc := (Form = 'NFC') or (Form = 'NFKC');
  K := (Form = 'NFKC') or (Form = 'NFKD');
  if not (Nfc or K or (Form = 'NFD')) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('invalid normalization form');
end;

function TUcd.Normalize(const Form, Text: string): string;
var
  Nfc, K: Boolean;
  Cps: TLongWordArray;
begin
  { Python does not look at the form then }
  if Text = '' then
    Exit('');
  FormOf(Form, Nfc, K);
  Cps := CpsOf(Text);
  if QuickCheck(Cps, Nfc, K, True) = qcYes then
    Exit(Text);
  if Nfc then
    Result := TextOf(Compose(Cps, K))
  else
    Result := TextOf(Decompose(Cps, K));
end;

function TUcd.IsNormalized(const Form, Text: string): Boolean;
var
  Nfc, K: Boolean;
  Cps: TLongWordArray;
begin
  if Text = '' then
    Exit(True);
  FormOf(Form, Nfc, K);
  Cps := CpsOf(Text);
  case QuickCheck(Cps, Nfc, K, False) of
    qcYes: Result := True;
    qcNo: Result := False;
  else
    Result := Normalize(Form, Text) = Text;
  end;
end;

{ ---- the module ---- }

function Category(const Chr: string): string;
begin
  Result := Current.Category(Chr);
end;

function Bidirectional(const Chr: string): string;
begin
  Result := Current.Bidirectional(Chr);
end;

function Combining(const Chr: string): Integer;
begin
  Result := Current.Combining(Chr);
end;

function Mirrored(const Chr: string): Integer;
begin
  Result := Current.Mirrored(Chr);
end;

function EastAsianWidth(const Chr: string): string;
begin
  Result := Current.EastAsianWidth(Chr);
end;

function Decomposition(const Chr: string): string;
begin
  Result := Current.Decomposition(Chr);
end;

function Decimal(const Chr: string): Integer;
begin
  Result := Current.Decimal(Chr);
end;

function Decimal(const Chr: string; Default: Integer): Integer;
begin
  Result := Current.Decimal(Chr, Default);
end;

function Digit(const Chr: string): Integer;
begin
  Result := Current.Digit(Chr);
end;

function Digit(const Chr: string; Default: Integer): Integer;
begin
  Result := Current.Digit(Chr, Default);
end;

function Numeric(const Chr: string): Double;
begin
  Result := Current.Numeric(Chr);
end;

function Numeric(const Chr: string; Default: Double): Double;
begin
  Result := Current.Numeric(Chr, Default);
end;

function Name(const Chr: string): string;
begin
  Result := Current.Name(Chr);
end;

function Name(const Chr, Default: string): string;
begin
  Result := Current.Name(Chr, Default);
end;

function Lookup(const AName: string): string;
begin
  Result := Current.Lookup(AName);
end;

function Normalize(const Form, Text: string): string;
begin
  Result := Current.Normalize(Form, Text);
end;

function IsNormalized(const Form, Text: string): Boolean;
begin
  Result := Current.IsNormalized(Form, Text);
end;

{ ---- the hooks: the C interface _ucnhash_CAPI ---- }

{ getname, with aliases and sequences as "namereplace" has it }
function HookName(Cp: Integer): string;
begin
  if not Current.FindName(LongWord(Cp), True, Result) then
    Result := '';
end;

{ getcode, without named sequences }
function HookLookup(const AName: string): Integer;
var
  Cp: LongWord;
begin
  if (Length(AName) <= NameMaxLen) and Current.FindCode(AName, False, Cp) then
    Result := Integer(Cp)
  else
    Result := -1;
end;

initialization
  Current := TUcd.Create(False);
  Ucd320 := TUcd.Create(True);
  PyTypes.CharNameHook := @HookName;
  PyTypes.CharLookupHook := @HookLookup;

finalization
  PyTypes.CharNameHook := nil;
  PyTypes.CharLookupHook := nil;
  Current.Free;
  Ucd320.Free;

end.
