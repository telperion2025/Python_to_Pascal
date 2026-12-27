unit PyStr;

{ PyStr - the methods of Python's str for UTF-8 strings.

  Translated from CPython 3.12.13 Objects/unicodeobject.c and
  Objects/unicodectype.c (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt). The
  tables of pystr_tables.inc are read out of CPython by
  src/pystr_tables.py; they are those of Unicode 15.0.

  A text is a string of UTF-8. Places and lengths count characters, not
  bytes, as in Python. Call the routines with the name of the unit, as in
  PyStr.Upper(S).

  Adaptations:
  - A byte that is not UTF-8 is one character that belongs to no kind and
    stays as it is. A surrogate is its three bytes.
  - The method is a function whose first parameter is the text. A range
    has Start and Stop as in Python; the default of Stop is the end.
  - strip() without an argument, or with None, is the form without Chars;
    split() without a separator is the form without Sep.
  - A tuple of prefixes or suffixes is an array of strings.
  - A table for translate() is a TStrTable of MakeTrans. A character that
    is to be deleted has '' in it.
  - Not here: format and format_map, % and isidentifier, which are in
    StringX, and encode, which is in Codecs. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors;

const
  { "up to the end" }
  STR_END = High(Integer);

type
  { the table of translate(): the characters, and a text for each }
  TStrTable = record
    Keys: TIntArray;
    Values: TStringArray;
  end;

{ ---- characters ---- }

{ the code points of a text. A byte that is not UTF-8 is its negative
  value. }
function CodePoints(const S: string): TIntArray;
function FromCodePoints(const Cps: TIntArray): string;
{ len(s) }
function Len(const S: string): Integer;
{ s[I]; a negative I counts from the end }
function CharAt(const S: string; I: Integer): string;
{ s[Start:Stop] }
function Slice(const S: string; Start: Integer;
  Stop: Integer = STR_END): string;
{ list(s) }
function Chars(const S: string): TStringArray;

{ ---- upper and lower case ---- }

function Lower(const S: string): string;
function Upper(const S: string): string;
function Title(const S: string): string;
function Capitalize(const S: string): string;
function SwapCase(const S: string): string;
function CaseFold(const S: string): string;

{ ---- kinds of characters ---- }

function IsAlpha(const S: string): Boolean;
function IsAlnum(const S: string): Boolean;
function IsAscii(const S: string): Boolean;
function IsDecimal(const S: string): Boolean;
function IsDigit(const S: string): Boolean;
function IsNumeric(const S: string): Boolean;
function IsLower(const S: string): Boolean;
function IsUpper(const S: string): Boolean;
function IsTitle(const S: string): Boolean;
function IsPrintable(const S: string): Boolean;
function IsSpace(const S: string): Boolean;

{ ---- search ---- }

function Count(const S, Sub: string; Start: Integer = 0;
  Stop: Integer = STR_END): Integer;
{ -1 if it is not there }
function Find(const S, Sub: string; Start: Integer = 0;
  Stop: Integer = STR_END): Integer;
function RFind(const S, Sub: string; Start: Integer = 0;
  Stop: Integer = STR_END): Integer;
{ ValueError if it is not there }
function Index(const S, Sub: string; Start: Integer = 0;
  Stop: Integer = STR_END): Integer;
function RIndex(const S, Sub: string; Start: Integer = 0;
  Stop: Integer = STR_END): Integer;
function StartsWith(const S, Prefix: string; Start: Integer = 0;
  Stop: Integer = STR_END): Boolean; overload;
function StartsWith(const S: string; const Prefixes: array of string;
  Start: Integer = 0; Stop: Integer = STR_END): Boolean; overload;
function EndsWith(const S, Suffix: string; Start: Integer = 0;
  Stop: Integer = STR_END): Boolean; overload;
function EndsWith(const S: string; const Suffixes: array of string;
  Start: Integer = 0; Stop: Integer = STR_END): Boolean; overload;

{ ---- other texts made of this one ---- }

function Strip(const S: string): string; overload;
function Strip(const S, CharSet: string): string; overload;
function LStrip(const S: string): string; overload;
function LStrip(const S, CharSet: string): string; overload;
function RStrip(const S: string): string; overload;
function RStrip(const S, CharSet: string): string; overload;
function RemovePrefix(const S, Prefix: string): string;
function RemoveSuffix(const S, Suffix: string): string;
{ MaxCount < 0: all of them }
function Replace(const S, OldText, NewText: string;
  MaxCount: Integer = -1): string;
function Center(const S: string; Width: Integer;
  const Fill: string = ' '): string;
function LJust(const S: string; Width: Integer;
  const Fill: string = ' '): string;
function RJust(const S: string; Width: Integer;
  const Fill: string = ' '): string;
function ZFill(const S: string; Width: Integer): string;
function ExpandTabs(const S: string; TabSize: Integer = 8): string;
function MakeTrans(const X, Y: string; const Z: string = ''): TStrTable;
function Translate(const S: string; const Table: TStrTable): string;

{ ---- pieces ---- }

{ at white space }
function Split(const S: string; MaxSplit: Integer = -1): TStringArray;
  overload;
function Split(const S, Sep: string; MaxSplit: Integer = -1): TStringArray;
  overload;
function RSplit(const S: string; MaxSplit: Integer = -1): TStringArray;
  overload;
function RSplit(const S, Sep: string; MaxSplit: Integer = -1): TStringArray;
  overload;
function SplitLines(const S: string; KeepEnds: Boolean = False):
  TStringArray;
{ Before, Middle and After: Middle is Sep, or '' if it is not there }
procedure Partition(const S, Sep: string; out Before, Middle, After: string);
procedure RPartition(const S, Sep: string;
  out Before, Middle, After: string);
{ Sep.join(Items) }
function Join(const Sep: string; const Items: array of string): string;

implementation

{$I pystr_tables.inc}

const
  { the bits of KIND_FLAGS }
  KIND_ALPHA = 1;
  KIND_DECIMAL = 2;
  KIND_DIGIT = 4;
  KIND_NUMERIC = 8;
  KIND_LOWER = 16;
  KIND_UPPER = 32;
  KIND_TITLE = 64;
  KIND_CASED = 128;
  KIND_IGNORABLE = 256;
  KIND_PRINTABLE = 512;
  KIND_SPACE = 1024;

  CAPITAL_SIGMA = $3A3;
  SMALL_SIGMA = $3C3;
  FINAL_SIGMA = $3C2;
  { numbers of a long mapping: the character and up to three others }
  LONG_ITEM = 4;
  RUN_ITEM = 4;

type
  { which side of a text to strip }
  TStripSide = (ssLeft, ssRight, ssBoth);

{ ---- characters ---- }

{ the character at byte P of S, and P behind it }
function NextCodePoint(const S: string; var P: Integer): Integer;
var
  First, Need, I, Cp: Integer;
begin
  First := Ord(S[P]);
  Inc(P);
  if First < $80 then
    Exit(First);
  { how many bytes follow }
  case First of
    $C2..$DF: Need := 1;
    $E0..$EF: Need := 2;
    $F0..$F4: Need := 3;
  else
    { no character begins like this }
    Exit(-First);
  end;
  if P + Need - 1 > Length(S) then
    Exit(-First);
  Cp := First and ($3F shr Need);
  for I := 0 to Need - 1 do
  begin
    if (Ord(S[P + I]) and $C0) <> $80 then
      Exit(-First);
    Cp := (Cp shl 6) or (Ord(S[P + I]) and $3F);
  end;
  { too long a form, or a number that is too large }
  if ((Need = 2) and (Cp < $800)) or ((Need = 3) and (Cp < $10000)) or
    (Cp > $10FFFF) then
    Exit(-First);
  P := P + Need;
  Result := Cp;
end;

function CodePoints(const S: string): TIntArray;
var
  P, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  P := 1;
  N := 0;
  while P <= Length(S) do
  begin
    Result[N] := NextCodePoint(S, P);
    Inc(N);
  end;
  SetLength(Result, N);
end;

{ the characters First to Last - 1 }
function TextOf(const Cps: TIntArray; First, Last: Integer): string;
var
  I, N, Cp: Integer;
begin
  Result := '';
  if Last <= First then
    Exit;
  { at most four bytes for each }
  SetLength(Result, (Last - First) * 4);
  N := 0;
  for I := First to Last - 1 do
  begin
    Cp := Cps[I];
    if Cp < $80 then
    begin
      { a negative number is a byte that is no character }
      Inc(N);
      Result[N] := Chr(System.Abs(Cp));
    end
    else if Cp < $800 then
    begin
      Result[N + 1] := Chr($C0 or (Cp shr 6));
      Result[N + 2] := Chr($80 or (Cp and $3F));
      N := N + 2;
    end
    else if Cp < $10000 then
    begin
      Result[N + 1] := Chr($E0 or (Cp shr 12));
      Result[N + 2] := Chr($80 or ((Cp shr 6) and $3F));
      Result[N + 3] := Chr($80 or (Cp and $3F));
      N := N + 3;
    end
    else
    begin
      Result[N + 1] := Chr($F0 or (Cp shr 18));
      Result[N + 2] := Chr($80 or ((Cp shr 12) and $3F));
      Result[N + 3] := Chr($80 or ((Cp shr 6) and $3F));
      Result[N + 4] := Chr($80 or (Cp and $3F));
      N := N + 4;
    end;
  end;
  SetLength(Result, N);
end;

function FromCodePoints(const Cps: TIntArray): string;
begin
  Result := TextOf(Cps, 0, Length(Cps));
end;

function Len(const S: string): Integer;
var
  P: Integer;
begin
  Result := 0;
  P := 1;
  while P <= Length(S) do
  begin
    NextCodePoint(S, P);
    Inc(Result);
  end;
end;

{ ADJUST_INDICES }
procedure AdjustIndices(var Start, Stop: Integer; Count: Integer);
begin
  if Stop > Count then
    Stop := Count
  else if Stop < 0 then
  begin
    Stop := Stop + Count;
    if Stop < 0 then
      Stop := 0;
  end;
  if Start < 0 then
  begin
    Start := Start + Count;
    if Start < 0 then
      Start := 0;
  end;
end;

function CharAt(const S: string; I: Integer): string;
var
  Cps: TIntArray;
begin
  Cps := CodePoints(S);
  if I < 0 then
    I := I + Length(Cps);
  if (I < 0) or (I >= Length(Cps)) then
    raise EPyIndexError.Create('string index out of range');
  Result := TextOf(Cps, I, I + 1);
end;

function Slice(const S: string; Start: Integer; Stop: Integer): string;
var
  Cps: TIntArray;
begin
  Cps := CodePoints(S);
  AdjustIndices(Start, Stop, Length(Cps));
  Result := TextOf(Cps, Start, Stop);
end;

function Chars(const S: string): TStringArray;
var
  P, First, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  P := 1;
  N := 0;
  while P <= Length(S) do
  begin
    First := P;
    NextCodePoint(S, P);
    Result[N] := Copy(S, First, P - First);
    Inc(N);
  end;
  SetLength(Result, N);
end;

{ ---- the tables ---- }

{ the flags of a character }
function KindOf(Cp: Integer): Integer;
var
  Low, High, Middle: Integer;
begin
  { a byte that is no character }
  if Cp < 0 then
    Exit(0);
  { the last run that begins at Cp or before }
  Low := 0;
  High := System.High(KIND_STARTS);
  while Low < High do
  begin
    Middle := (Low + High + 1) div 2;
    if KIND_STARTS[Middle] shr KIND_BITS <= Cp then
      Low := Middle
    else
      High := Middle - 1;
  end;
  Result := KIND_FLAGS[KIND_STARTS[Low] and ((1 shl KIND_BITS) - 1)];
end;

function IsKind(Cp, Kind: Integer): Boolean;
begin
  Result := (KindOf(Cp) and Kind) <> 0;
end;

procedure Append(var Cps: TIntArray; var N: Integer; Cp: Integer);
begin
  if N = Length(Cps) then
    SetLength(Cps, N * 2 + 16);
  Cps[N] := Cp;
  Inc(N);
end;

{ adds what a character becomes in a table of runs and long mappings }
procedure MapTo(var Cps: TIntArray; var N: Integer; Cp: Integer;
  const Runs, Long: array of LongInt);
var
  Low, High, Middle, I: Integer;
begin
  { more than one character }
  Low := 0;
  High := Length(Long) div LONG_ITEM - 1;
  while Low <= High do
  begin
    Middle := (Low + High) div 2;
    if Long[Middle * LONG_ITEM] = Cp then
    begin
      for I := 1 to LONG_ITEM - 1 do
        if Long[Middle * LONG_ITEM + I] <> 0 then
          Append(Cps, N, Long[Middle * LONG_ITEM + I]);
      Exit;
    end;
    if Long[Middle * LONG_ITEM] < Cp then
      Low := Middle + 1
    else
      High := Middle - 1;
  end;
  { the last run that begins at Cp or before }
  Low := -1;
  High := Length(Runs) div RUN_ITEM - 1;
  while Low < High do
  begin
    Middle := (Low + High + 1) div 2;
    if Runs[Middle * RUN_ITEM] <= Cp then
      Low := Middle
    else
      High := Middle - 1;
  end;
  { first, last, step, distance }
  if (Low >= 0) and (Cp <= Runs[Low * RUN_ITEM + 1]) and
    ((Cp - Runs[Low * RUN_ITEM]) mod Runs[Low * RUN_ITEM + 2] = 0) then
    Cp := Cp + Runs[Low * RUN_ITEM + 3];
  Append(Cps, N, Cp);
end;

{ ---- upper and lower case ---- }

{ handle_capital_sigma: the small sigma at the end of a word is another }
function LowerSigma(const Cps: TIntArray; I: Integer): Integer;
var
  J: Integer;
begin
  { a cased letter must be before it and none after it, but for characters
    that case-ignorable means }
  J := I - 1;
  while (J >= 0) and IsKind(Cps[J], KIND_IGNORABLE) do
    Dec(J);
  if (J < 0) or not IsKind(Cps[J], KIND_CASED) then
    Exit(SMALL_SIGMA);
  J := I + 1;
  while (J < Length(Cps)) and IsKind(Cps[J], KIND_IGNORABLE) do
    Inc(J);
  if (J < Length(Cps)) and IsKind(Cps[J], KIND_CASED) then
    Exit(SMALL_SIGMA);
  Result := FINAL_SIGMA;
end;

{ lower_ucs4 }
procedure AddLower(var Res: TIntArray; var N: Integer;
  const Cps: TIntArray; I: Integer);
begin
  if Cps[I] = CAPITAL_SIGMA then
    Append(Res, N, LowerSigma(Cps, I))
  else
    MapTo(Res, N, Cps[I], LOWER_RUNS, LOWER_LONG);
end;

function Lower(const S: string): string;
var
  Cps, Res: TIntArray;
  I, N: Integer;
begin
  if IsAscii(S) then
    Exit(SysUtils.LowerCase(S));
  Cps := CodePoints(S);
  Res := nil;
  N := 0;
  for I := 0 to High(Cps) do
    AddLower(Res, N, Cps, I);
  Result := TextOf(Res, 0, N);
end;

function Upper(const S: string): string;
var
  Cps, Res: TIntArray;
  I, N: Integer;
begin
  if IsAscii(S) then
    Exit(SysUtils.UpperCase(S));
  Cps := CodePoints(S);
  Res := nil;
  N := 0;
  for I := 0 to High(Cps) do
    MapTo(Res, N, Cps[I], UPPER_RUNS, UPPER_LONG);
  Result := TextOf(Res, 0, N);
end;

{ do_title }
function Title(const S: string): string;
var
  Cps, Res: TIntArray;
  I, N: Integer;
  PreviousIsCased: Boolean;
begin
  Cps := CodePoints(S);
  Res := nil;
  N := 0;
  PreviousIsCased := False;
  for I := 0 to High(Cps) do
  begin
    if PreviousIsCased then
      AddLower(Res, N, Cps, I)
    else
      MapTo(Res, N, Cps[I], TITLE_RUNS, TITLE_LONG);
    PreviousIsCased := IsKind(Cps[I], KIND_CASED);
  end;
  Result := TextOf(Res, 0, N);
end;

{ do_capitalize }
function Capitalize(const S: string): string;
var
  Cps, Res: TIntArray;
  I, N: Integer;
begin
  Cps := CodePoints(S);
  Res := nil;
  N := 0;
  for I := 0 to High(Cps) do
    if I = 0 then
      MapTo(Res, N, Cps[I], TITLE_RUNS, TITLE_LONG)
    else
      AddLower(Res, N, Cps, I);
  Result := TextOf(Res, 0, N);
end;

{ do_swapcase }
function SwapCase(const S: string): string;
var
  Cps, Res: TIntArray;
  I, N, Kind: Integer;
begin
  Cps := CodePoints(S);
  Res := nil;
  N := 0;
  for I := 0 to High(Cps) do
  begin
    Kind := KindOf(Cps[I]);
    if (Kind and KIND_UPPER) <> 0 then
      AddLower(Res, N, Cps, I)
    else if (Kind and KIND_LOWER) <> 0 then
      MapTo(Res, N, Cps[I], UPPER_RUNS, UPPER_LONG)
    else
      Append(Res, N, Cps[I]);
  end;
  Result := TextOf(Res, 0, N);
end;

function CaseFold(const S: string): string;
var
  Cps, Res: TIntArray;
  I, N: Integer;
begin
  Cps := CodePoints(S);
  Res := nil;
  N := 0;
  for I := 0 to High(Cps) do
    MapTo(Res, N, Cps[I], CASEFOLD_RUNS, CASEFOLD_LONG);
  Result := TextOf(Res, 0, N);
end;

{ ---- kinds of characters ---- }

{ are all characters of one of these kinds? False for an empty text }
function AllOf(const S: string; Kinds: Integer): Boolean;
var
  P: Integer;
begin
  P := 1;
  while P <= Length(S) do
    if not IsKind(NextCodePoint(S, P), Kinds) then
      Exit(False);
  Result := S <> '';
end;

function IsAlpha(const S: string): Boolean;
begin
  Result := AllOf(S, KIND_ALPHA);
end;

function IsAlnum(const S: string): Boolean;
begin
  Result := AllOf(S, KIND_ALPHA or KIND_DECIMAL or KIND_DIGIT or
    KIND_NUMERIC);
end;

function IsAscii(const S: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if Ord(S[I]) >= $80 then
      Exit(False);
  { an empty text too }
  Result := True;
end;

function IsDecimal(const S: string): Boolean;
begin
  Result := AllOf(S, KIND_DECIMAL);
end;

function IsDigit(const S: string): Boolean;
begin
  Result := AllOf(S, KIND_DIGIT);
end;

function IsNumeric(const S: string): Boolean;
begin
  Result := AllOf(S, KIND_NUMERIC);
end;

function IsLower(const S: string): Boolean;
var
  P, Kind: Integer;
begin
  Result := False;
  P := 1;
  while P <= Length(S) do
  begin
    Kind := KindOf(NextCodePoint(S, P));
    if (Kind and (KIND_UPPER or KIND_TITLE)) <> 0 then
      Exit(False);
    { one small letter is needed }
    if (Kind and KIND_LOWER) <> 0 then
      Result := True;
  end;
end;

function IsUpper(const S: string): Boolean;
var
  P, Kind: Integer;
begin
  Result := False;
  P := 1;
  while P <= Length(S) do
  begin
    Kind := KindOf(NextCodePoint(S, P));
    if (Kind and (KIND_LOWER or KIND_TITLE)) <> 0 then
      Exit(False);
    { one capital letter is needed }
    if (Kind and KIND_UPPER) <> 0 then
      Result := True;
  end;
end;

function IsTitle(const S: string): Boolean;
var
  P, Kind: Integer;
  PreviousIsCased: Boolean;
begin
  Result := False;
  PreviousIsCased := False;
  P := 1;
  while P <= Length(S) do
  begin
    Kind := KindOf(NextCodePoint(S, P));
    if (Kind and (KIND_UPPER or KIND_TITLE)) <> 0 then
    begin
      { a capital letter inside a word }
      if PreviousIsCased then
        Exit(False);
      PreviousIsCased := True;
      Result := True;
    end
    else if (Kind and KIND_LOWER) <> 0 then
    begin
      { a word that begins with a small letter }
      if not PreviousIsCased then
        Exit(False);
      Result := True;
    end
    else
      PreviousIsCased := False;
  end;
end;

function IsPrintable(const S: string): Boolean;
begin
  Result := (S = '') or AllOf(S, KIND_PRINTABLE);
end;

function IsSpace(const S: string): Boolean;
begin
  Result := AllOf(S, KIND_SPACE);
end;

{ ---- search ---- }

{ does Sub stand at I? }
function StandsAt(const Cps, Sub: TIntArray; I: Integer): Boolean;
var
  J: Integer;
begin
  for J := 0 to High(Sub) do
    if Cps[I + J] <> Sub[J] then
      Exit(False);
  Result := True;
end;

{ the first place of Sub from Start on, that ends at Stop or before }
function FindIn(const Cps, Sub: TIntArray; Start, Stop: Integer): Integer;
var
  I: Integer;
begin
  for I := Start to Stop - Length(Sub) do
    if StandsAt(Cps, Sub, I) then
      Exit(I);
  Result := -1;
end;

{ the last one }
function RFindIn(const Cps, Sub: TIntArray; Start, Stop: Integer): Integer;
var
  I: Integer;
begin
  for I := Stop - Length(Sub) downto Start do
    if StandsAt(Cps, Sub, I) then
      Exit(I);
  Result := -1;
end;

function Count(const S, Sub: string; Start: Integer; Stop: Integer): Integer;
var
  Cps, Wanted: TIntArray;
  I: Integer;
begin
  Result := 0;
  Cps := CodePoints(S);
  Wanted := CodePoints(Sub);
  AdjustIndices(Start, Stop, Length(Cps));
  if Stop - Start < Length(Wanted) then
    Exit;
  { before each character and at the end }
  if Wanted = nil then
    Exit(Stop - Start + 1);
  I := FindIn(Cps, Wanted, Start, Stop);
  while I >= 0 do
  begin
    Inc(Result);
    I := FindIn(Cps, Wanted, I + Length(Wanted), Stop);
  end;
end;

function Find(const S, Sub: string; Start: Integer; Stop: Integer): Integer;
var
  Cps: TIntArray;
begin
  Cps := CodePoints(S);
  AdjustIndices(Start, Stop, Length(Cps));
  Result := FindIn(Cps, CodePoints(Sub), Start, Stop);
end;

function RFind(const S, Sub: string; Start: Integer; Stop: Integer): Integer;
var
  Cps: TIntArray;
begin
  Cps := CodePoints(S);
  AdjustIndices(Start, Stop, Length(Cps));
  Result := RFindIn(Cps, CodePoints(Sub), Start, Stop);
end;

function Index(const S, Sub: string; Start: Integer; Stop: Integer): Integer;
begin
  Result := Find(S, Sub, Start, Stop);
  if Result < 0 then
    raise EPyValueError.Create('substring not found');
end;

function RIndex(const S, Sub: string; Start: Integer;
  Stop: Integer): Integer;
begin
  Result := RFind(S, Sub, Start, Stop);
  if Result < 0 then
    raise EPyValueError.Create('substring not found');
end;

{ tailmatch }
function TailMatch(const S, Sub: string; Start, Stop: Integer;
  AtEnd: Boolean): Boolean;
var
  Cps, Wanted: TIntArray;
begin
  Cps := CodePoints(S);
  Wanted := CodePoints(Sub);
  AdjustIndices(Start, Stop, Length(Cps));
  Stop := Stop - Length(Wanted);
  if Stop < Start then
    Exit(False);
  if AtEnd then
    Result := StandsAt(Cps, Wanted, Stop)
  else
    Result := StandsAt(Cps, Wanted, Start);
end;

function StartsWith(const S, Prefix: string; Start: Integer;
  Stop: Integer): Boolean;
begin
  Result := TailMatch(S, Prefix, Start, Stop, False);
end;

function StartsWith(const S: string; const Prefixes: array of string;
  Start: Integer; Stop: Integer): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Prefixes) do
    if TailMatch(S, Prefixes[I], Start, Stop, False) then
      Exit(True);
  Result := False;
end;

function EndsWith(const S, Suffix: string; Start: Integer;
  Stop: Integer): Boolean;
begin
  Result := TailMatch(S, Suffix, Start, Stop, True);
end;

function EndsWith(const S: string; const Suffixes: array of string;
  Start: Integer; Stop: Integer): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Suffixes) do
    if TailMatch(S, Suffixes[I], Start, Stop, True) then
      Exit(True);
  Result := False;
end;

{ ---- other texts made of this one ---- }

{ _PyUnicode_XStrip and do_strip. AtSpace: strip white space }
function DoStrip(const S, CharSet: string; AtSpace: Boolean;
  Side: TStripSide): string;
var
  Cps, Wanted: TIntArray;
  First, Last: Integer;

  function Goes(Cp: Integer): Boolean;
  var
    I: Integer;
  begin
    if AtSpace then
      Exit(IsKind(Cp, KIND_SPACE));
    for I := 0 to High(Wanted) do
      if Wanted[I] = Cp then
        Exit(True);
    Result := False;
  end;

begin
  Cps := CodePoints(S);
  Wanted := CodePoints(CharSet);
  First := 0;
  Last := Length(Cps);
  if Side <> ssRight then
    while (First < Last) and Goes(Cps[First]) do
      Inc(First);
  if Side <> ssLeft then
    while (Last > First) and Goes(Cps[Last - 1]) do
      Dec(Last);
  Result := TextOf(Cps, First, Last);
end;

function Strip(const S: string): string;
begin
  Result := DoStrip(S, '', True, ssBoth);
end;

function Strip(const S, CharSet: string): string;
begin
  Result := DoStrip(S, CharSet, False, ssBoth);
end;

function LStrip(const S: string): string;
begin
  Result := DoStrip(S, '', True, ssLeft);
end;

function LStrip(const S, CharSet: string): string;
begin
  Result := DoStrip(S, CharSet, False, ssLeft);
end;

function RStrip(const S: string): string;
begin
  Result := DoStrip(S, '', True, ssRight);
end;

function RStrip(const S, CharSet: string): string;
begin
  Result := DoStrip(S, CharSet, False, ssRight);
end;

function RemovePrefix(const S, Prefix: string): string;
begin
  if StartsWith(S, Prefix) then
    Result := Copy(S, Length(Prefix) + 1, Length(S))
  else
    Result := S;
end;

function RemoveSuffix(const S, Suffix: string): string;
begin
  if EndsWith(S, Suffix) then
    Result := Copy(S, 1, Length(S) - Length(Suffix))
  else
    Result := S;
end;

function Replace(const S, OldText, NewText: string;
  MaxCount: Integer): string;
var
  Cps, Wanted: TIntArray;
  Start, I: Integer;
begin
  if MaxCount = 0 then
    Exit(S);
  Cps := CodePoints(S);
  Wanted := CodePoints(OldText);
  Result := '';
  { an empty text stands before each character and at the end }
  if Wanted = nil then
  begin
    for I := 0 to High(Cps) do
    begin
      if MaxCount <> 0 then
      begin
        Result := Result + NewText;
        Dec(MaxCount);
      end;
      Result := Result + TextOf(Cps, I, I + 1);
    end;
    if MaxCount <> 0 then
      Result := Result + NewText;
    Exit;
  end;
  Start := 0;
  while MaxCount <> 0 do
  begin
    I := FindIn(Cps, Wanted, Start, Length(Cps));
    if I < 0 then
      Break;
    Result := Result + TextOf(Cps, Start, I) + NewText;
    Start := I + Length(Wanted);
    Dec(MaxCount);
  end;
  Result := Result + TextOf(Cps, Start, Length(Cps));
end;

{ pad: N times Fill }
function Padding(const Fill: string; N: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to N do
    Result := Result + Fill;
end;

{ how many characters are missing; 0 if there are enough }
function Missing(const S, Fill: string; Width: Integer): Integer;
begin
  if Len(Fill) <> 1 then
    raise EPyTypeError.Create(
      'The fill character must be exactly one character long');
  Result := Len(S);
  if Result >= Width then
    Result := 0
  else
    Result := Width - Result;
end;

function Center(const S: string; Width: Integer;
  const Fill: string): string;
var
  Marg, Left: Integer;
begin
  Marg := Missing(S, Fill, Width);
  if Marg = 0 then
    Exit(S);
  Left := Marg div 2 + (Marg and Width and 1);
  Result := Padding(Fill, Left) + S + Padding(Fill, Marg - Left);
end;

function LJust(const S: string; Width: Integer; const Fill: string): string;
begin
  Result := S + Padding(Fill, Missing(S, Fill, Width));
end;

function RJust(const S: string; Width: Integer; const Fill: string): string;
begin
  Result := Padding(Fill, Missing(S, Fill, Width)) + S;
end;

function ZFill(const S: string; Width: Integer): string;
var
  N: Integer;
begin
  N := Missing(S, '0', Width);
  { move sign to beginning of string }
  if (N > 0) and (S <> '') and (S[1] in ['+', '-']) then
    Result := S[1] + StringOfChar('0', N) + Copy(S, 2, Length(S))
  else
    Result := StringOfChar('0', N) + S;
end;

function ExpandTabs(const S: string; TabSize: Integer): string;
var
  P, First, Cp, Column, N: Integer;
begin
  Result := '';
  Column := 0;
  P := 1;
  while P <= Length(S) do
  begin
    First := P;
    Cp := NextCodePoint(S, P);
    if Cp = 9 then
    begin
      { 0 or less: a tab vanishes }
      if TabSize > 0 then
      begin
        N := TabSize - Column mod TabSize;
        Column := Column + N;
        Result := Result + StringOfChar(' ', N);
      end;
      Continue;
    end;
    Inc(Column);
    Result := Result + Copy(S, First, P - First);
    if (Cp = 10) or (Cp = 13) then
      Column := 0;
  end;
end;

{ a character that comes again replaces the first one, as in a dict }
procedure SetTableItem(var Table: TStrTable; Key: Integer;
  const Value: string);
var
  I: Integer;
begin
  for I := 0 to High(Table.Keys) do
    if Table.Keys[I] = Key then
    begin
      Table.Values[I] := Value;
      Exit;
    end;
  I := Length(Table.Keys);
  SetLength(Table.Keys, I + 1);
  SetLength(Table.Values, I + 1);
  Table.Keys[I] := Key;
  Table.Values[I] := Value;
end;

function MakeTrans(const X, Y: string; const Z: string): TStrTable;
var
  Keys, Values: TIntArray;
  I: Integer;
begin
  Result.Keys := nil;
  Result.Values := nil;
  Keys := CodePoints(X);
  Values := CodePoints(Y);
  if Length(Keys) <> Length(Values) then
    raise EPyValueError.Create(
      'the first two maketrans arguments must have equal length');
  for I := 0 to High(Keys) do
    SetTableItem(Result, Keys[I], TextOf(Values, I, I + 1));
  { characters that go }
  Keys := CodePoints(Z);
  for I := 0 to High(Keys) do
    SetTableItem(Result, Keys[I], '');
end;

function Translate(const S: string; const Table: TStrTable): string;
var
  P, First, Cp, I: Integer;
  Piece: string;
begin
  Result := '';
  P := 1;
  while P <= Length(S) do
  begin
    First := P;
    Cp := NextCodePoint(S, P);
    Piece := Copy(S, First, P - First);
    for I := 0 to High(Table.Keys) do
      if Table.Keys[I] = Cp then
      begin
        Piece := Table.Values[I];
        Break;
      end;
    Result := Result + Piece;
  end;
end;

{ ---- pieces ---- }

procedure AddPiece(var Pieces: TStringArray; const Cps: TIntArray;
  First, Last: Integer);
begin
  SetLength(Pieces, Length(Pieces) + 1);
  Pieces[High(Pieces)] := TextOf(Cps, First, Last);
end;

procedure Reverse(var Pieces: TStringArray);
var
  I: Integer;
  Piece: string;
begin
  for I := 0 to Length(Pieces) div 2 - 1 do
  begin
    Piece := Pieces[I];
    Pieces[I] := Pieces[High(Pieces) - I];
    Pieces[High(Pieces) - I] := Piece;
  end;
end;

{ split_whitespace }
function Split(const S: string; MaxSplit: Integer): TStringArray;
var
  Cps: TIntArray;
  I, First: Integer;
begin
  Result := nil;
  Cps := CodePoints(S);
  I := 0;
  repeat
    while (I < Length(Cps)) and IsKind(Cps[I], KIND_SPACE) do
      Inc(I);
    if I = Length(Cps) then
      Exit;
    { the limit is reached: copy to the end }
    if MaxSplit = 0 then
    begin
      AddPiece(Result, Cps, I, Length(Cps));
      Exit;
    end;
    First := I;
    while (I < Length(Cps)) and not IsKind(Cps[I], KIND_SPACE) do
      Inc(I);
    AddPiece(Result, Cps, First, I);
    Dec(MaxSplit);
  until False;
end;

function Split(const S, Sep: string; MaxSplit: Integer): TStringArray;
var
  Cps, Wanted: TIntArray;
  I, First: Integer;
begin
  Result := nil;
  if Sep = '' then
    raise EPyValueError.Create('empty separator');
  Cps := CodePoints(S);
  Wanted := CodePoints(Sep);
  First := 0;
  while MaxSplit <> 0 do
  begin
    I := FindIn(Cps, Wanted, First, Length(Cps));
    if I < 0 then
      Break;
    AddPiece(Result, Cps, First, I);
    First := I + Length(Wanted);
    Dec(MaxSplit);
  end;
  AddPiece(Result, Cps, First, Length(Cps));
end;

{ rsplit_whitespace }
function RSplit(const S: string; MaxSplit: Integer): TStringArray;
var
  Cps: TIntArray;
  I, Last: Integer;
begin
  Result := nil;
  Cps := CodePoints(S);
  I := Length(Cps);
  repeat
    while (I > 0) and IsKind(Cps[I - 1], KIND_SPACE) do
      Dec(I);
    if I = 0 then
      Break;
    { the limit is reached: copy from the beginning }
    if MaxSplit = 0 then
    begin
      AddPiece(Result, Cps, 0, I);
      Break;
    end;
    Last := I;
    while (I > 0) and not IsKind(Cps[I - 1], KIND_SPACE) do
      Dec(I);
    AddPiece(Result, Cps, I, Last);
    Dec(MaxSplit);
  until False;
  Reverse(Result);
end;

function RSplit(const S, Sep: string; MaxSplit: Integer): TStringArray;
var
  Cps, Wanted: TIntArray;
  I, Last: Integer;
begin
  Result := nil;
  if Sep = '' then
    raise EPyValueError.Create('empty separator');
  Cps := CodePoints(S);
  Wanted := CodePoints(Sep);
  Last := Length(Cps);
  while MaxSplit <> 0 do
  begin
    I := RFindIn(Cps, Wanted, 0, Last);
    if I < 0 then
      Break;
    AddPiece(Result, Cps, I + Length(Wanted), Last);
    Last := I;
    Dec(MaxSplit);
  end;
  AddPiece(Result, Cps, 0, Last);
  Reverse(Result);
end;

function SplitLines(const S: string; KeepEnds: Boolean): TStringArray;
var
  Cps: TIntArray;
  I, First, Last: Integer;
begin
  Result := nil;
  Cps := CodePoints(S);
  I := 0;
  while I < Length(Cps) do
  begin
    First := I;
    while I < Length(Cps) do
      case Cps[I] of
        { the characters that end a line }
        $0A..$0D, $1C..$1E, $85, $2028, $2029: Break;
      else
        Inc(I);
      end;
    Last := I;
    if I < Length(Cps) then
    begin
      { CR and LF are one }
      if (Cps[I] = 13) and (I + 1 < Length(Cps)) and (Cps[I + 1] = 10) then
        I := I + 2
      else
        Inc(I);
      if KeepEnds then
        Last := I;
    end;
    AddPiece(Result, Cps, First, Last);
  end;
end;

procedure Partition(const S, Sep: string; out Before, Middle, After: string);
var
  Cps, Wanted: TIntArray;
  I: Integer;
begin
  if Sep = '' then
    raise EPyValueError.Create('empty separator');
  Cps := CodePoints(S);
  Wanted := CodePoints(Sep);
  I := FindIn(Cps, Wanted, 0, Length(Cps));
  if I < 0 then
  begin
    Before := S;
    Middle := '';
    After := '';
    Exit;
  end;
  Before := TextOf(Cps, 0, I);
  Middle := Sep;
  After := TextOf(Cps, I + Length(Wanted), Length(Cps));
end;

procedure RPartition(const S, Sep: string;
  out Before, Middle, After: string);
var
  Cps, Wanted: TIntArray;
  I: Integer;
begin
  if Sep = '' then
    raise EPyValueError.Create('empty separator');
  Cps := CodePoints(S);
  Wanted := CodePoints(Sep);
  I := RFindIn(Cps, Wanted, 0, Length(Cps));
  if I < 0 then
  begin
    Before := '';
    Middle := '';
    After := S;
    Exit;
  end;
  Before := TextOf(Cps, 0, I);
  Middle := Sep;
  After := TextOf(Cps, I + Length(Wanted), Length(Cps));
end;

function Join(const Sep: string; const Items: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Items) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + Items[I];
  end;
end;

end.
