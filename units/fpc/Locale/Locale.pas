unit Locale;

{ Locale - Free Pascal port of Python's locale module.

  Translated from CPython 3.12 Lib/locale.py and Modules/_localemodule.c:
  the settings of the C library, numbers and currency by their rules, and
  the engine that finds the full name of a locale.

  Adaptations:
  - Strings are UTF-8. A byte of the C library that does not decode in the
    locale stays as it is, where Python has a surrogate for it.
  - None is '' in a TLocaleName. SetLocale without a locale only asks.
  - LocaleConv gives a record. LocaleConvHook can change it, which
    _override_localeconv does in Python.
  - CHAR_MAX is 127 on ARM as well, where char has no sign: what is not
    given is 127 there too, and Currency finds it.
  - FormatString takes the values as TJsonValue, like StringX.PercentFormat:
    PyTuple of StringX makes a tuple, an object is a mapping. Integers have
    64 bits. Currency takes a Double.
  - str() is LocaleStr, atof() and atoi() are LocaleAtoF and LocaleAtoI;
    use Delocalize for another type than Double. gettext() and the others
    are LibcGettext, LibcTextDomain ...
  - There is no UTF-8 mode; GetPreferredEncoding always asks the C library.
    Python sets LC_CTYPE when it starts. A program here does it itself,
    with SetLocale(LC_CTYPE, '').
  - On Windows the C library is the Universal CRT, as in Python. It has no
    langinfo, no LC_MESSAGES and no catalogs. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, Json;

const
  {$IFDEF WINDOWS}
  LC_ALL = 0;
  LC_COLLATE = 1;
  LC_CTYPE = 2;
  LC_MONETARY = 3;
  LC_NUMERIC = 4;
  LC_TIME = 5;
  {$ELSE}
  LC_CTYPE = 0;
  LC_NUMERIC = 1;
  LC_TIME = 2;
  LC_COLLATE = 3;
  LC_MONETARY = 4;
  LC_MESSAGES = 5;
  LC_ALL = 6;

  { for NlLangInfo }
  CODESET = 14;
  RADIXCHAR = $10000;
  THOUSEP = $10001;
  ABDAY_1 = $20000;             { Sunday; the others follow }
  ABDAY_2 = $20001;
  ABDAY_3 = $20002;
  ABDAY_4 = $20003;
  ABDAY_5 = $20004;
  ABDAY_6 = $20005;
  ABDAY_7 = $20006;
  DAY_1 = $20007;
  DAY_2 = $20008;
  DAY_3 = $20009;
  DAY_4 = $2000A;
  DAY_5 = $2000B;
  DAY_6 = $2000C;
  DAY_7 = $2000D;
  ABMON_1 = $2000E;
  ABMON_2 = $2000F;
  ABMON_3 = $20010;
  ABMON_4 = $20011;
  ABMON_5 = $20012;
  ABMON_6 = $20013;
  ABMON_7 = $20014;
  ABMON_8 = $20015;
  ABMON_9 = $20016;
  ABMON_10 = $20017;
  ABMON_11 = $20018;
  ABMON_12 = $20019;
  MON_1 = $2001A;
  MON_2 = $2001B;
  MON_3 = $2001C;
  MON_4 = $2001D;
  MON_5 = $2001E;
  MON_6 = $2001F;
  MON_7 = $20020;
  MON_8 = $20021;
  MON_9 = $20022;
  MON_10 = $20023;
  MON_11 = $20024;
  MON_12 = $20025;
  AM_STR = $20026;
  PM_STR = $20027;
  D_T_FMT = $20028;
  D_FMT = $20029;
  T_FMT = $2002A;
  T_FMT_AMPM = $2002B;
  ERA = $2002C;
  ERA_D_FMT = $2002E;
  ALT_DIGITS = $2002F;
  ERA_D_T_FMT = $20030;
  ERA_T_FMT = $20031;
  CRNCYSTR = $4000F;
  YESEXPR = $50000;
  NOEXPR = $50001;
  {$ENDIF}
  { a number of LocaleConv that the locale does not give }
  CHAR_MAX = 127;

type
  { locale.Error }
  ELocaleError = class(EPyError)
    function PyName: string; override;
  end;

  { (language code, encoding); '' is None }
  TLocaleName = record
    Language, Encoding: string;
  end;

  { localeconv() }
  TLocaleConv = record
    DecimalPoint, ThousandsSep: string;
    Grouping: TIntArray;
    IntCurrSymbol, CurrencySymbol: string;
    MonDecimalPoint, MonThousandsSep: string;
    MonGrouping: TIntArray;
    PositiveSign, NegativeSign: string;
    IntFracDigits, FracDigits: Integer;
    PCsPrecedes, PSepBySpace: Integer;
    NCsPrecedes, NSepBySpace: Integer;
    PSignPosn, NSignPosn: Integer;
  end;
  TLocaleConvHook = procedure(var Conv: TLocaleConv);

var
  { can override some items of the result of LocaleConv; useful for
    testing purposes }
  LocaleConvHook: TLocaleConvHook = nil;

{ ---- the settings of the C library ---- }

{ the current locale of the category }
function SetLocale(Category: Integer): string;
{ sets it; Loc goes to the C library as it is, and '' is the default that
  the user has set in the environment }
function SetLocale(Category: Integer; const Loc: string): string;
{ sets it to a name that goes through the aliasing engine }
function SetLocale(Category: Integer; const Loc: TLocaleName): string;
function GetLocale(Category: Integer = LC_CTYPE): TLocaleName;
{ the default settings, from the environment }
function GetDefaultLocale: TLocaleName;
function GetDefaultLocale(const EnvVars: array of string): TLocaleName;
procedure ResetLocale(Category: Integer = LC_ALL);
function LocaleConv: TLocaleConv;
{ the encoding of the current locale }
function GetEncoding: string;
{ the encoding that the user is likely using }
function GetPreferredEncoding(DoSetLocale: Boolean = True): string;

{ less than 0, 0 or more, by the rules of LC_COLLATE }
function StrColl(const A, B: string): Integer;
{ a key for comparisons that go by these rules }
function StrXfrm(const S: string): string;

{$IFDEF UNIX}
function NlLangInfo(Item: Integer): string;

{ message catalogs of the C library. The domain '' is None. }
function LibcGettext(const Msg: string): string;
function LibcDGettext(const Domain, Msg: string): string;
function LibcDCGettext(const Domain, Msg: string; Category: Integer):
  string;
{ sets the domain, or only asks for it }
function LibcTextDomain(const Domain: string = ''): string;
function LibcBindTextDomain(const Domain: string; const Dir: string = ''):
  string;
{ '' if the domain has none }
function LibcBindTextDomainCodeset(const Domain: string;
  const Codeset: string = ''): string;
{$ENDIF}

{ ---- numbers ---- }

{ F with the values in place, like F % Val, by the current locale. Grouping
  sets the thousands separator, Monetary takes the rules for money. }
function FormatString(const F: string; const Val: TJsonValue;
  Grouping: Boolean = False; Monetary: Boolean = False): string;
function FormatString(const F: string; const Val: array of const;
  Grouping: Boolean = False; Monetary: Boolean = False): string;
{ a sum of money }
function Currency(const Val: Double; Symbol: Boolean = True;
  Grouping: Boolean = False; International: Boolean = False): string;
{ a float as '%.12g' has it }
function LocaleStr(const Val: Double): string;
{ a number of the locale to the one that Python writes, and back }
function Delocalize(const S: string): string;
function Localize(const S: string; Grouping: Boolean = False;
  Monetary: Boolean = False): string;
function LocaleAtoF(const S: string): Double;
function LocaleAtoI(const S: string): Int64;

{ ---- names ---- }

function LocaleName(const Language, Encoding: string): TLocaleName;
{ the full name for SetLocale, or the same name if it is not known }
function Normalize(const Name: string): string;
{ _parse_localename and _build_localename }
function ParseLocaleName(const Name: string): TLocaleName;
function BuildLocaleName(const Name: TLocaleName): string;
{ the locale with a Windows language identifier, windows_locale; '' if it
  is not known }
function WindowsLocale(Id: Integer): string;

implementation

uses
  {$IFDEF WINDOWS} Windows, {$ENDIF} StringX, Csv, Re, ReVM, Logging,
  HtmlParser, Warnings;

type
  TLocaleAlias = record
    Key, Value: string;
  end;

{$I locale_tables.inc}

function ELocaleError.PyName: string;
begin
  Result := 'Error';
end;

{ ---- the C library ---- }

type
  { the record that the C library gives, field by field }
  TLConv = record
    decimal_point, thousands_sep, grouping: PChar;
    int_curr_symbol, currency_symbol: PChar;
    mon_decimal_point, mon_thousands_sep, mon_grouping: PChar;
    positive_sign, negative_sign: PChar;
    int_frac_digits, frac_digits: Byte;
    p_cs_precedes, p_sep_by_space: Byte;
    n_cs_precedes, n_sep_by_space: Byte;
    p_sign_posn, n_sign_posn: Byte;
    { the library of Windows adds the same texts as wide ones }
    {$IFDEF WINDOWS}
    w_decimal_point, w_thousands_sep: PWideChar;
    w_int_curr_symbol, w_currency_symbol: PWideChar;
    w_mon_decimal_point, w_mon_thousands_sep: PWideChar;
    w_positive_sign, w_negative_sign: PWideChar;
    {$ENDIF}
  end;
  PLConv = ^TLConv;

{$IFDEF WINDOWS}
type
  TWChar = WideChar;

const
  LIBC = 'ucrtbase.dll';

function c_wsetlocale(Category: LongInt; Loc: PWideChar): PWideChar; cdecl;
  external LIBC name '_wsetlocale';
{$ELSE}
type
  TWChar = LongWord;
  { more than any mbstate_t }
  TMbState = array[0..15] of Int64;

const
  LIBC = 'c';

function c_mbrtowc(out Wc: TWChar; S: PChar; N: SizeUInt;
  var State: TMbState): SizeInt; cdecl; external LIBC name 'mbrtowc';
function c_nl_langinfo(Item: LongInt): PChar; cdecl;
  external LIBC name 'nl_langinfo';
function c_gettext(Msg: PChar): PChar; cdecl; external LIBC name 'gettext';
function c_dgettext(Domain, Msg: PChar): PChar; cdecl;
  external LIBC name 'dgettext';
function c_dcgettext(Domain, Msg: PChar; Category: LongInt): PChar; cdecl;
  external LIBC name 'dcgettext';
function c_textdomain(Domain: PChar): PChar; cdecl;
  external LIBC name 'textdomain';
function c_bindtextdomain(Domain, Dir: PChar): PChar; cdecl;
  external LIBC name 'bindtextdomain';
function c_bind_textdomain_codeset(Domain, Codeset: PChar): PChar; cdecl;
  external LIBC name 'bind_textdomain_codeset';
{$ENDIF}

type
  TWCharArray = array of TWChar;
  PWChar_ = ^TWChar;

function c_setlocale(Category: LongInt; Loc: PChar): PChar; cdecl;
  external LIBC name 'setlocale';
function c_isalnum(Ch: LongInt): LongInt; cdecl; external LIBC name 'isalnum';
function c_tolower(Ch: LongInt): LongInt; cdecl; external LIBC name 'tolower';
function c_toupper(Ch: LongInt): LongInt; cdecl; external LIBC name 'toupper';
function c_localeconv: PLConv; cdecl; external LIBC name 'localeconv';
function c_wcscoll(A, B: PWChar_): LongInt; cdecl;
  external LIBC name 'wcscoll';
function c_wcsxfrm(Dest, Src: PWChar_; N: SizeUInt): SizeUInt; cdecl;
  external LIBC name 'wcsxfrm';

procedure NoNull(const S: string);
begin
  { C texts end at the first zero, so the rest would be lost }
  if Pos(#0, S) > 0 then
    raise EPyValueError.Create('embedded null character');
end;

function CodePointToUtf8(Cp: LongInt): string;
begin
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) + Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) + Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
end;

{ PyUnicode_AsWideCharString: ends with a zero. A byte that is no UTF-8
  becomes the surrogate that Python has for it. }
function ToWide(const S: string): TWCharArray;
var
  I, J, N, More: Integer;
  Cp, Least: LongWord;
begin
  NoNull(S);
  Result := nil;
  { one place for each byte is always enough }
  SetLength(Result, Length(S) + 1);
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    Cp := Ord(S[I]);
    More := 0;
    Least := 0;
    case Cp of
      { how many bytes follow, and the smallest number for this length }
      $C2..$DF: begin More := 1; Least := $80; Cp := Cp and $1F; end;
      $E0..$EF: begin More := 2; Least := $800; Cp := Cp and $0F; end;
      $F0..$F4: begin More := 3; Least := $10000; Cp := Cp and $07; end;
      { these cannot begin a letter }
      $80..$C1, $F5..$FF: Cp := $DC00 or Cp;
    end;
    for J := I + 1 to I + More do
      if (J <= Length(S)) and ((Ord(S[J]) and $C0) = $80) then
        Cp := (Cp shl 6) or LongWord(Ord(S[J]) and $3F)
      else
        { a byte is missing, so make the test below fail }
        Least := High(LongWord);
    { too long a form, or outside of Unicode }
    if (Cp < Least) or (Cp > $10FFFF) then
    begin
      Cp := $DC00 or Ord(S[I]);
      More := 0;
    end;
    {$IFDEF WINDOWS}
    { Windows needs two halves for such a letter }
    if Cp >= $10000 then
    begin
      Result[N] := TWChar($D7C0 + (Cp shr 10));
      Inc(N);
      Cp := $DC00 or (Cp and $3FF);
    end;
    {$ENDIF}
    Result[N] := TWChar(Cp);
    Inc(N);
    Inc(I, 1 + More);
  end;
  SetLength(Result, N + 1);
  { C wants a zero at the end }
  Result[N] := TWChar(0);
end;

{ PyUnicode_FromWideChar }
function FromWide(const W: TWCharArray; Count: SizeInt): string;
var
  I: SizeInt;
begin
  Result := '';
  for I := 0 to Count - 1 do
    Result := Result + CodePointToUtf8(LongInt(Ord(W[I])));
end;

{$IFDEF WINDOWS}
function FromWideZ(P: PWideChar): string;
begin
  Result := UTF8Encode(UnicodeString(P));
end;
{$ELSE}
{ PyUnicode_DecodeLocale with surrogateescape, by LC_CTYPE }
function DecodeLocale(P: PChar): string;
var
  State: TMbState;
  Left: SizeUInt;
  Used: SizeInt;
  Wc: TWChar;
begin
  Result := '';
  if P = nil then
    Exit;
  FillChar(State, SizeOf(State), 0);
  Left := StrLen(P);
  while Left > 0 do
  begin
    Used := c_mbrtowc(Wc, P, Left, State);
    { not valid in this encoding: keep the byte }
    if (Used <= 0) or (Wc > $10FFFF) or ((Wc >= $D800) and (Wc <= $DFFF))
    then
    begin
      Result := Result + P^;
      Used := 1;
      { begin again with the next byte }
      FillChar(State, SizeOf(State), 0);
    end
    else
      Result := Result + CodePointToUtf8(LongInt(Wc));
    Inc(P, Used);
    Dec(Left, Used);
  end;
end;
{$ENDIF}

function SetLocale(Category: Integer): string;
var
  P: {$IFDEF WINDOWS} PWideChar {$ELSE} PChar {$ENDIF};
begin
  {$IFDEF WINDOWS}
  if (Category < LC_ALL) or (Category > LC_TIME) then
    raise ELocaleError.Create('invalid locale category');
  { nil only asks and changes nothing }
  P := c_wsetlocale(Category, nil);
  {$ELSE}
  P := c_setlocale(Category, nil);
  {$ENDIF}
  if P = nil then
    raise ELocaleError.Create('locale query failed');
  Result := {$IFDEF WINDOWS} FromWideZ {$ELSE} DecodeLocale {$ENDIF} (P);
end;

{ the letters of the new locale for patterns with the flag LOCALE }
procedure TellRe;
var
  I: Integer;
begin
  ReVM.ReLocaleAlnum := [];
  for I := 0 to 255 do
  begin
    if c_isalnum(I) <> 0 then
      Include(ReVM.ReLocaleAlnum, Byte(I));
    ReVM.ReLocaleLower[I] := Byte(c_tolower(I));
    ReVM.ReLocaleUpper[I] := Byte(c_toupper(I));
  end;
end;

function SetLocale(Category: Integer; const Loc: string): string;
begin
  {$IFDEF WINDOWS}
  if (Category < LC_ALL) or (Category > LC_TIME) then
    raise ELocaleError.Create('invalid locale category');
  {$ENDIF}
  NoNull(Loc);
  { an empty name means the settings of the user }
  if c_setlocale(Category, PChar(Loc)) = nil then
    { operation failed, no setting was changed }
    raise ELocaleError.Create('unsupported locale setting');
  if (Category = LC_ALL) or (Category = LC_CTYPE) then
    TellRe;
  Result := SetLocale(Category);
end;

function SetLocale(Category: Integer; const Loc: TLocaleName): string;
begin
  Result := SetLocale(Category, Normalize(BuildLocaleName(Loc)));
end;

{ the grouping is terminated by either 0 or CHAR_MAX }
function CopyGrouping(P: PChar): TIntArray;
var
  V: Integer;
begin
  Result := nil;
  { empty string: no grouping at all }
  if (P = nil) or (P^ = #0) then
    Exit;
  repeat
    V := Ord(P^);
    { CHAR_MAX is 255 where Char has no sign }
    if V = 255 then
      V := CHAR_MAX;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := V;
    Inc(P);
  until (V = 0) or (V = CHAR_MAX);
end;

{$IFNDEF WINDOWS}
{ decodes texts of Category, whose encoding may not be that of LC_CTYPE.
  The C library can use the texts again when the locale changes, so they
  are copied first. }
procedure DecodeIn(Category: Integer; const Source: array of PChar;
  const Dest: array of PString);
var
  I: Integer;
  OldLoc, Loc: string;
  Texts: array of string;
  Change: Boolean;
begin
  Texts := nil;
  SetLength(Texts, Length(Source));
  Change := False;
  for I := 0 to High(Source) do
  begin
    Texts[I] := Source[I];
    { a plain ASCII letter is the same in every encoding }
    if (Length(Texts[I]) <> 1) or (Texts[I][1] > #127) then
      Change := True;
  end;
  { a copy, as the next call may use the same memory }
  OldLoc := c_setlocale(LC_CTYPE, nil);
  Loc := c_setlocale(Category, nil);
  Change := Change and (Loc <> OldLoc);
  { switch over for a short time }
  if Change then
    c_setlocale(LC_CTYPE, PChar(Loc));
  for I := 0 to High(Source) do
    Dest[I]^ := DecodeLocale(PChar(Texts[I]));
  { and back again }
  if Change then
    c_setlocale(LC_CTYPE, PChar(OldLoc));
end;
{$ENDIF}

function LocaleConv: TLocaleConv;
var
  P: PLConv;

  function Number(B: Byte): Integer;
  begin
    { 255 means that the locale has no value }
    if B = 255 then
      Result := CHAR_MAX
    else
      Result := B;
  end;

begin
  { all fields empty }
  Result := Default(TLocaleConv);
  P := c_localeconv();
  Result.MonGrouping := CopyGrouping(P^.mon_grouping);
  Result.Grouping := CopyGrouping(P^.grouping);
  Result.IntFracDigits := Number(P^.int_frac_digits);
  Result.FracDigits := Number(P^.frac_digits);
  Result.PCsPrecedes := Number(P^.p_cs_precedes);
  Result.PSepBySpace := Number(P^.p_sep_by_space);
  Result.NCsPrecedes := Number(P^.n_cs_precedes);
  Result.NSepBySpace := Number(P^.n_sep_by_space);
  Result.PSignPosn := Number(P^.p_sign_posn);
  Result.NSignPosn := Number(P^.n_sign_posn);
  {$IFDEF WINDOWS}
  Result.IntCurrSymbol := FromWideZ(P^.w_int_curr_symbol);
  Result.CurrencySymbol := FromWideZ(P^.w_currency_symbol);
  Result.MonDecimalPoint := FromWideZ(P^.w_mon_decimal_point);
  Result.MonThousandsSep := FromWideZ(P^.w_mon_thousands_sep);
  Result.PositiveSign := FromWideZ(P^.w_positive_sign);
  Result.NegativeSign := FromWideZ(P^.w_negative_sign);
  Result.DecimalPoint := FromWideZ(P^.w_decimal_point);
  Result.ThousandsSep := FromWideZ(P^.w_thousands_sep);
  {$ELSE}
  Result.PositiveSign := DecodeLocale(P^.positive_sign);
  Result.NegativeSign := DecodeLocale(P^.negative_sign);
  DecodeIn(LC_MONETARY, [P^.int_curr_symbol, P^.currency_symbol,
    P^.mon_decimal_point, P^.mon_thousands_sep], [@Result.IntCurrSymbol,
    @Result.CurrencySymbol, @Result.MonDecimalPoint,
    @Result.MonThousandsSep]);
  { ask again, as the call above may have changed it }
  P := c_localeconv();
  DecodeIn(LC_NUMERIC, [P^.decimal_point, P^.thousands_sep],
    [@Result.DecimalPoint, @Result.ThousandsSep]);
  {$ENDIF}
  { the tests can put in a locale of their own }
  if LocaleConvHook <> nil then
    LocaleConvHook(Result);
end;

function StrColl(const A, B: string): Integer;
var
  Wa, Wb: TWCharArray;
begin
  Wa := ToWide(A);
  Wb := ToWide(B);
  Result := c_wcscoll(@Wa[0], @Wb[0]);
end;

function StrXfrm(const S: string): string;
var
  W, Buf: TWCharArray;
  N: SizeUInt;
begin
  W := ToWide(S);
  Buf := nil;
  { assume no change in size, first }
  SetLength(Buf, Length(W));
  N := c_wcsxfrm(@Buf[0], @W[0], Length(Buf));
  { the error value is the highest number }
  if N > SizeUInt(MaxInt) then
    raise EPyOSError.Create('wcsxfrm failed');
  if N >= SizeUInt(Length(Buf)) then
  begin
    { more space needed }
    SetLength(Buf, N + 1);
    N := c_wcsxfrm(@Buf[0], @W[0], Length(Buf));
  end;
  Result := FromWide(Buf, N);
end;

{$IFDEF UNIX}
function NlLangInfo(Item: Integer): string;
var
  P: PChar;
  S: string;
  Count: Integer;
begin
  { Check whether this is a supported constant. GNU libc sometimes returns
    numeric values in the char* return value. }
  if not (((Item >= ABDAY_1) and (Item <= ERA)) or
    ((Item >= ERA_D_FMT) and (Item <= ERA_T_FMT))) then
    case Item of
      CODESET, RADIXCHAR, THOUSEP, CRNCYSTR, YESEXPR, NOEXPR: ;
    else
      raise EPyValueError.Create('unsupported langinfo constant');
    end;
  P := c_nl_langinfo(Item);
  if (P = nil) or (P^ = #0) then
    Exit('');
  { only these two have more than one part }
  if (Item <> ERA) and (Item <> ALT_DIGITS) then
    Exit(DecodeLocale(P));
  { According to the POSIX specification the result must be a sequence of
    semicolon-separated strings. But in Glibc they are NUL-separated. }
  S := '';
  Count := 0;
  while (P^ <> #0) and ((Item = ERA) or (Count < 100)) do
  begin
    if Count > 0 then
      S := S + ';';
    S := S + P;
    { go on after the zero }
    Inc(P, StrLen(P) + 1);
    Inc(Count);
  end;
  Result := DecodeLocale(PChar(S));
end;

{ nil for None }
function OrNil(const S: string): PChar;
begin
  NoNull(S);
  { the C library wants nil, not an empty text }
  if S = '' then
    Result := nil
  else
    Result := PChar(S);
end;

procedure RaiseErrno;
var
  Code: Integer;
begin
  Code := GetLastOSError;
  raise PyOSErrorClass(Code).CreateErrno(Code, SysErrorMessage(Code));
end;

function LibcGettext(const Msg: string): string;
begin
  NoNull(Msg);
  Result := DecodeLocale(c_gettext(PChar(Msg)));
end;

function LibcDGettext(const Domain, Msg: string): string;
begin
  NoNull(Msg);
  Result := DecodeLocale(c_dgettext(OrNil(Domain), PChar(Msg)));
end;

function LibcDCGettext(const Domain, Msg: string; Category: Integer):
  string;
begin
  NoNull(Msg);
  Result := DecodeLocale(c_dcgettext(OrNil(Domain), PChar(Msg), Category));
end;

function LibcTextDomain(const Domain: string): string;
var
  P: PChar;
begin
  P := c_textdomain(OrNil(Domain));
  if P = nil then
    RaiseErrno;
  Result := DecodeLocale(P);
end;

function LibcBindTextDomain(const Domain, Dir: string): string;
var
  P: PChar;
begin
  { the C library would return nil without a reason }
  if Domain = '' then
    raise ELocaleError.Create('domain must be a non-empty string');
  NoNull(Domain);
  P := c_bindtextdomain(PChar(Domain), OrNil(Dir));
  if P = nil then
    RaiseErrno;
  Result := DecodeLocale(P);
end;

function LibcBindTextDomainCodeset(const Domain, Codeset: string): string;
begin
  NoNull(Domain);
  Result := DecodeLocale(c_bind_textdomain_codeset(PChar(Domain),
    OrNil(Codeset)));
end;
{$ENDIF}

{ ---- number formatting ---- }

{ the thousands separators of S, from right to left. Seps is the number of
  characters that they add. }
function Group(S: string; Monetary: Boolean; out Seps: Integer): string;
var
  Conv: TLocaleConv;
  Sep, LeftSpaces, RightSpaces: string;
  Intervals: TIntArray;
  I, Last, Take, From, Count: Integer;

  { characters, not bytes }
  function CharCount(const T: string): Integer;
  var
    K: Integer;
  begin
    Result := 0;
    for K := 1 to Length(T) do
      { the first byte of each character }
      if (Ord(T[K]) and $C0) <> $80 then
        Inc(Result);
  end;

begin
  Conv := LocaleConv;
  Seps := 0;
  if Monetary then
  begin
    Sep := Conv.MonThousandsSep;
    Intervals := Conv.MonGrouping;
  end
  else
  begin
    Sep := Conv.ThousandsSep;
    Intervals := Conv.Grouping;
  end;
  { this locale has no separators }
  if Intervals = nil then
    Exit(S);
  if S = '' then
    raise EPyIndexError.Create('string index out of range');
  RightSpaces := '';
  { the text may have been filled up on the right side }
  if S[Length(S)] = ' ' then
  begin
    From := Length(S);
    while (From > 0) and (S[From] in [#9..#13, #28..#32]) do
      Dec(From);
    RightSpaces := Copy(S, From + 1, MaxInt);
    S := Copy(S, 1, From);
  end;
  LeftSpaces := '';
  Result := '';
  Count := 0;
  Last := 0;
  I := 0;
  while I <= High(Intervals) do
  begin
    { if grouping is -1, we are done }
    if Intervals[I] = CHAR_MAX then
      Break;
    { 0: re-use last group ad infinitum }
    if Intervals[I] <> 0 then
    { the next group has its own length }
    begin
      Last := Intervals[I];
      Inc(I);
    end
    else if Last = 0 then
      raise EPyValueError.Create('invalid grouping');
    if (S = '') or not (S[Length(S)] in ['0'..'9']) then
    begin
      { only non-digit characters remain (sign, spaces) }
      LeftSpaces := S;
      S := '';
      Break;
    end;
    { go back by as many characters as the group has }
    From := Length(S) + 1;
    Take := Last;
    while (Take > 0) and (From > 1) do
    begin
      Dec(From);
      if (Ord(S[From]) and $C0) <> $80 then
        Dec(Take);
    end;
    { no separator after the last group }
    if Count > 0 then
      Result := Sep + Result;
    Result := Copy(S, From, MaxInt) + Result;
    S := Copy(S, 1, From - 1);
    Inc(Count);
  end;
  { what is left when no more groups are made }
  if S <> '' then
  begin
    if Count > 0 then
      Result := Sep + Result;
    Result := S + Result;
    Inc(Count);
  end;
  Result := LeftSpaces + Result + RightSpaces;
  { one separator less than there are groups }
  Seps := CharCount(Sep) * (Count - 1);
end;

{ strips a given amount of excess padding from the given string }
function StripPadding(const S: string; Amount: Integer): string;
var
  L, R: Integer;
begin
  L := 1;
  while (Amount > 0) and (L <= Length(S)) and (S[L] = ' ') do
  { first from the left side, then from the right }
  begin
    Inc(L);
    Dec(Amount);
  end;
  R := Length(S);
  while (Amount > 0) and (R > 0) and (S[R] = ' ') do
  begin
    Dec(R);
    Dec(Amount);
  end;
  Result := Copy(S, L, R - L + 1);
end;

{ transforms S to a number of the locale }
function Localize(const S: string; Grouping, Monetary: Boolean): string;
var
  P, Seps: Integer;
  Conv: TLocaleConv;
  Point: string;
begin
  { floats and decimal ints need special action! }
  Seps := 0;
  { without a point it is a whole number }
  P := Pos('.', S);
  if P > 0 then
  begin
    Result := Copy(S, 1, P - 1);
    if Grouping then
      Result := Group(Result, Monetary, Seps);
    Conv := LocaleConv;
    if Monetary then
      Point := Conv.MonDecimalPoint
    else
      Point := Conv.DecimalPoint;
    { the point, and all that follows it }
    Result := Result + StringReplace(Copy(S, P, MaxInt), '.', Point,
      [rfReplaceAll]);
  end
  else
  begin
    Result := S;
    if Grouping then
      Result := Group(Result, Monetary, Seps);
  end;
  { the separators have made the text longer than wanted }
  if Seps <> 0 then
    Result := StripPadding(Result, Seps);
end;

{ F % Args, with the exceptions of PyErrors }
function Percent(const F: string; const Args: TJsonValue): string;
begin
  Result := '';
  try
    Result := StringX.PercentFormat(F, Args);
  except
    { the unit StringX has errors of its own }
    on E: EFormatterTypeError do
      raise EPyTypeError.Create(E.Message);
    on E: EFormatterValueError do
      raise EPyValueError.Create(E.Message);
    on E: EFormatterOverflowError do
      raise EPyOverflowError.Create(E.Message);
    on E: EFormatterKeyError do
      raise EPyKeyError.Create(E.Message);
  end;
end;

function FormatOne(const Spec: string; const Args: TJsonValue;
  Grouping, Monetary: Boolean): string;
begin
  Result := Percent(Spec, Args);
  { only numbers, not texts and not hex numbers }
  if Spec[Length(Spec)] in ['e', 'E', 'f', 'F', 'g', 'G', 'd', 'i', 'u'] then
    Result := Localize(Result, Grouping, Monetary);
end;

const
  PERCENT_RE = '%(?:\((?P<key>.*?)\))?' +
    '(?P<modifiers>[-#0-9 +*.hlL]*?)[eEfFgGdiouxXcrs%]';

function FormatString(const F: string; const Val: TJsonValue;
  Grouping, Monetary: Boolean): string;
var
  Percents: TReMatchList;
  Values, NewVal: array of TJsonValue;
  Spec, Modifiers, NewF: string;
  I, J, K, Stars: Integer;
  Args: array of TJsonValue;
  One: TJsonValue;
begin
  NewVal := nil;
  { all places where a value goes in }
  Percents := ReFindIter(PERCENT_RE, F);
  try
    { later the finished texts go into the same places }
    NewF := ReSub(PERCENT_RE, '%s', F);
    SetLength(NewVal, Length(Percents));
    Values := nil;
    { a single value counts as a list with one item }
    if IsPyTuple(Val) then
    begin
      SetLength(Values, Length(Val.Items));
      for I := 0 to High(Values) do
        Values[I] := Val.Items[I];
    end
    else
    begin
      SetLength(Values, 1);
      Values[0] := Val;
    end;
    I := 0;
    for J := 0 to High(Percents) do
    begin
      Spec := Percents[J].Group;
      { a percent sign takes no value }
      if Spec[Length(Spec)] = '%' then
      begin
        NewVal[J] := JsonString('%');
        Continue;
      end;
      { a name in the format, so all values are given each time }
      if Val.Kind = jkObject then
      begin
        NewVal[J] := JsonString(FormatOne(Spec, Val, Grouping, Monetary));
        Continue;
      end;
      Modifiers := Percents[J].Group('modifiers');
      { each star takes one more value }
      Stars := 0;
      for K := 1 to Length(Modifiers) do
        if Modifiers[K] = '*' then
          Inc(Stars);
      if I > High(Values) then
        raise EPyIndexError.Create('tuple index out of range');
      Args := nil;
      for K := I to I + Stars do
        if K <= High(Values) then
        begin
          SetLength(Args, Length(Args) + 1);
          Args[High(Args)] := Values[K];
        end;
      { Spec % value, or Spec % ((value,) + additional) }
      One := Args[0];
      if (Length(Args) > 1) or not (IsPyTuple(One) or
        (One.Kind = jkObject)) then
        One := PyTuple(Args);
      NewVal[J] := JsonString(FormatOne(Spec, One, Grouping, Monetary));
      Inc(I, 1 + Stars);
    end;
  finally
    { the matches belong to this routine }
    for I := 0 to High(Percents) do
      Percents[I].Free;
  end;
  Result := Percent(NewF, PyTuple(NewVal));
end;

function FormatString(const F: string; const Val: array of const;
  Grouping, Monetary: Boolean): string;
begin
  Result := FormatString(F, Logging.LogArgs(Val), Grouping, Monetary);
end;

function Currency(const Val: Double; Symbol, Grouping,
  International: Boolean): string;
var
  Conv: TLocaleConv;
  Digits, Precedes, Separated, SignPos: Integer;
  Smb, Sign, Space: string;
begin
  Conv := LocaleConv;
  { check for illegal values }
  Digits := Conv.FracDigits;
  Smb := Conv.CurrencySymbol;
  if International then
  begin
    Digits := Conv.IntFracDigits;
    Smb := Conv.IntCurrSymbol;
  end;
  { the locale C knows nothing of money }
  if Digits = CHAR_MAX then
    raise EPyValueError.Create('Currency formatting is not possible using ' +
      'the ''C'' locale.');
  { a locale has different rules for losses }
  if Val < 0 then
  begin
    Precedes := Conv.NCsPrecedes;
    Separated := Conv.NSepBySpace;
    SignPos := Conv.NSignPosn;
    Sign := Conv.NegativeSign;
  end
  else
  begin
    Precedes := Conv.PCsPrecedes;
    Separated := Conv.PSepBySpace;
    SignPos := Conv.PSignPosn;
    Sign := Conv.PositiveSign;
  end;
  { the sign comes later, so format without it }
  Result := Localize(Percent('%.' + IntToStr(Digits) + 'f',
    PyTuple([JsonNumber(Abs(Val))])), Grouping, True);
  { '<' and '>' are markers if the sign must be inserted between symbol and
    value }
  Result := '<' + Result + '>';
  if Symbol then
  begin
    Space := '';
    { all other values also mean a space }
    if Separated <> 0 then
      Space := ' ';
    if Precedes <> 0 then
      Result := Smb + Space + Result
    else
    begin
      { the short name ends with a space, which must not be last }
      if International then
      begin
        if Smb = '' then
          raise EPyIndexError.Create('string index out of range');
        if Smb[Length(Smb)] = ' ' then
          SetLength(Smb, Length(Smb) - 1);
      end;
      Result := Result + Space + Smb;
    end;
  end;
  { where the sign goes, by the numbers of the C library }
  case SignPos of
    0: Result := '(' + Result + ')';
    1: Result := Sign + Result;
    2: Result := Result + Sign;
    { right before the value }
    3: Result := StringReplace(Result, '<', Sign, [rfReplaceAll]);
    { right after the value }
    4: Result := StringReplace(Result, '>', Sign, [rfReplaceAll]);
  else
    { the default if nothing specified; this should be the most fitting sign
      position }
    Result := Sign + Result;
  end;
  { take out the marks that are left }
  Result := StringReplace(Result, '<', '', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '', [rfReplaceAll]);
end;

function LocaleStr(const Val: Double): string;
begin
  { 12 digits, as str() of old Python versions had }
  Result := FormatOne('%.12g', PyTuple([JsonNumber(Val)]), False, False);
end;

function Delocalize(const S: string): string;
var
  Conv: TLocaleConv;
begin
  Conv := LocaleConv;
  Result := S;
  { First, get rid of the grouping }
  if Conv.ThousandsSep <> '' then
    Result := StringReplace(Result, Conv.ThousandsSep, '', [rfReplaceAll]);
  { next, replace the decimal point with a dot }
  if Conv.DecimalPoint <> '' then
    Result := StringReplace(Result, Conv.DecimalPoint, '.', [rfReplaceAll]);
end;

function LocaleAtoF(const S: string): Double;
begin
  Result := 0;
  try
    Result := PyFloatFromStr(Delocalize(S));
  except
    on E: ECsvValueError do
      raise EPyValueError.Create(E.Message);
  end;
end;

function LocaleAtoI(const S: string): Int64;
var
  T: string;
begin
  T := Delocalize(S);
  if not StringX.PythonIntOfStr(T, Result) then
    raise EPyValueError.Create('invalid literal for int() with base 10: ' +
      PythonReprStr(T));
end;

{ ---- the aliasing engine ---- }

function LocaleName(const Language, Encoding: string): TLocaleName;
begin
  Result.Language := Language;
  Result.Encoding := Encoding;
end;

function Lookup(const Table: array of TLocaleAlias; const Key: string;
  out Value: string): Boolean;
var
  L, H, M, C: Integer;
begin
  Value := '';
  L := 0;
  H := High(Table);
  { the tables are sorted, so look by halves }
  while L <= H do
  begin
    M := (L + H) div 2;
    C := CompareStr(Table[M].Key, Key);
    if C = 0 then
    begin
      Value := Table[M].Value;
      Exit(True);
    end;
    if C < 0 then
      L := M + 1
    else
      H := M - 1;
  end;
  Result := False;
end;

{ S up to Sep, and what follows it; False without Sep. S is no const, for
  Head can be the same variable. }
function SplitAt(S: string; Sep: Char; var Head, Tail: string): Boolean;
var
  P: Integer;
begin
  P := Pos(Sep, S);
  Result := P > 0;
  if Result then
  begin
    Head := Copy(S, 1, P - 1);
    Tail := Copy(S, P + 1, MaxInt);
  end
  else
  begin
    Head := S;
    Tail := '';
  end;
end;

{ code.split('.')[:2] }
function SplitCode(const Code: string; var Lang, Encoding: string): Boolean;
var
  Rest: string;
begin
  { a second point and all after it are dropped }
  Result := SplitAt(Code, '.', Lang, Encoding);
  if Result then
    SplitAt(Encoding, '.', Encoding, Rest);
end;

function Without(const S: string; const Chars: TSysCharSet): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if not (S[I] in Chars) then
      Result := Result + S[I];
end;

{ encodings.normalize_encoding }
function NormalizeEncoding(const Encoding: string): string;
var
  I: Integer;
  Punct: Boolean;
begin
  Result := '';
  Punct := False;
  for I := 1 to Length(Encoding) do
    if Encoding[I] in ['0'..'9', 'A'..'Z', 'a'..'z', '.'] then
    begin
      { signs in a row become one underscore }
      if Punct and (Result <> '') then
        Result := Result + '_';
      Result := Result + Encoding[I];
      Punct := False;
    end
    else if Encoding[I] < #128 then
      { a sign counts only when a letter follows it }
      Punct := True
    else if Punct and (Result <> '') then
    begin
      { a letter of another script is left out, but is no punctuation }
      Result := Result + '_';
      Punct := False;
    end;
end;

function ReplaceEncoding(const Code, Encoding: string): string;
var
  Lang, Rest, Norm, Found: string;
begin
  SplitAt(Code, '.', Lang, Rest);
  { Convert the encoding to a C lib compatible encoding string }
  Norm := NormalizeEncoding(Encoding);
  if Lookup(CODEC_ALIASES, LowerCase(Norm), Found) then
    Norm := Found;
  Result := Norm;
  Norm := LowerCase(Norm);
  { with and without the signs }
  if Lookup(ENCODING_ALIASES, Norm, Found) or
    Lookup(ENCODING_ALIASES, Without(Norm, ['_', '-']), Found) then
    Result := Found;
  Result := Lang + '.' + Result;
end;

function AppendModifier(const Code, Modifier: string): string;
var
  Lang, Encoding: string;
begin
  if Modifier = 'euro' then
  begin
    { no encoding yet, so take the one that has the euro sign }
    if not SplitAt(Code, '.', Lang, Encoding) then
      Exit(Code + '.ISO8859-15');
    { these two have it already }
    if (Encoding = 'ISO8859-15') or (Encoding = 'UTF-8') then
      Exit(Code);
    if Encoding = 'ISO8859-1' then
      Exit(ReplaceEncoding(Code, 'ISO8859-15'));
  end;
  Result := Code + '@' + Modifier;
end;

function Normalize(const Name: string): string;
var
  Code, Modifier, Lang, Encoding, LangEnc, Suffix, Head, DefMod: string;
begin
  { Normalize the locale name and extract the encoding and modifier.
    ':' is sometimes used as encoding delimiter. }
  Code := StringReplace(PyStrLower(Name), ':', '.', [rfReplaceAll]);
  { the part after @ }
  SplitAt(Code, '@', Code, Modifier);
  SplitCode(Code, Lang, Encoding);
  Suffix := '';
  if Modifier <> '' then
    Suffix := '@' + Modifier;

  { First lookup: fullname (possibly with encoding and modifier) }
  LangEnc := Lang;
  if Encoding <> '' then
    { the table has the encodings without signs }
    LangEnc := LangEnc + '.' + Without(Encoding, ['-', '_']);
  if Lookup(LOCALE_ALIASES, LangEnc + Suffix, Code) then
    Exit(Code);

  if Modifier <> '' then
    { Second try: fullname without modifier (possibly with encoding) }
    if Lookup(LOCALE_ALIASES, LangEnc, Code) then
    begin
      if not SplitAt(Code, '@', Head, DefMod) then
        Exit(AppendModifier(Code, Modifier));
      { the modifier is what this locale has anyway }
      if LowerCase(DefMod) = Modifier then
        Exit(Code);
    end;

  if Encoding <> '' then
  begin
    { Third try: langname (without encoding, possibly with modifier) }
    if Lookup(LOCALE_ALIASES, Lang + Suffix, Code) then
    begin
      if not SplitAt(Code, '@', Head, DefMod) then
        Exit(ReplaceEncoding(Code, Encoding));
      { the modifier of the table stays }
      Exit(ReplaceEncoding(Head, Encoding) + '@' + DefMod);
    end;
    if Modifier <> '' then
      { Fourth try: langname (without encoding and modifier) }
      if Lookup(LOCALE_ALIASES, Lang, Code) then
      begin
        if not SplitAt(Code, '@', Head, DefMod) then
          Exit(AppendModifier(ReplaceEncoding(Code, Encoding), Modifier));
        if LowerCase(DefMod) = Modifier then
          Exit(ReplaceEncoding(Head, Encoding) + '@' + DefMod);
      end;
  end;
  { nothing found, so give it back as it is }
  Result := Name;
end;

function ParseLocaleName(const Name: string): TLocaleName;
var
  Code, Modifier: string;
begin
  Code := Normalize(Name);
  { the modifier itself is not needed further }
  if SplitAt(Code, '@', Code, Modifier) then
    { Deal with locale modifiers }
    if (Modifier = 'euro') and (Pos('.', Code) = 0) then
      { Assume Latin-9 for @euro locales. This is bogus, since some systems
        may use other encodings for these locales. Also, we ignore other
        modifiers. }
      Exit(LocaleName(Code, 'iso-8859-15'));
  if SplitCode(Code, Result.Language, Result.Encoding) then
    Exit;
  if Code = 'C' then
    Exit(LocaleName('', ''));
  if Code = 'UTF-8' then
    { On macOS "LC_CTYPE=UTF-8" is a valid locale setting for getting UTF-8
      handling for text. }
    Exit(LocaleName('', 'UTF-8'));
  raise EPyValueError.Create('unknown locale: ' + Name);
end;

function BuildLocaleName(const Name: TLocaleName): string;
begin
  Result := Name.Language;
  { without a language it is the locale C }
  if Result = '' then
    Result := 'C';
  if Name.Encoding <> '' then
    Result := Result + '.' + Name.Encoding;
end;

function WindowsLocale(Id: Integer): string;
begin
  { an unknown number leaves the text empty }
  Lookup(WINDOWS_LOCALES, LowerCase(IntToHex(Id, 4)), Result);
end;

{ ---- the settings ---- }

{$IFDEF WINDOWS}
function GetInfo(Kind: LCTYPE): string;
var
  Buf: array[0..99] of WideChar;
begin
  Result := '';
  if GetLocaleInfoW(LOCALE_USER_DEFAULT, Kind, @Buf[0], Length(Buf)) > 0 then
    Result := FromWideZ(@Buf[0]);
end;

{ _getdefaultlocale }
function FindDefaultLocale(const EnvVars: array of string): TLocaleName;
var
  Lang, Country: string;
begin
  { the system knows it, whatever the variables say }
  Assert(Length(EnvVars) >= 0);
  Lang := GetInfo(LOCALE_SISO639LANGNAME);
  Country := GetInfo(LOCALE_SISO3166CTRYNAME);
  if (Lang <> '') and (Country <> '') then
    Lang := Lang + '_' + Country
  else
    { map windows language identifier to language name }
    Lang := WindowsLocale(StrToIntDef('$' + GetInfo(LOCALE_IDEFAULTLANGUAGE),
      0));
  Result := LocaleName(Lang, 'cp' + IntToStr(GetACP));
end;
{$ELSE}
{ _getdefaultlocale }
function FindDefaultLocale(const EnvVars: array of string): TLocaleName;
var
  Variable, Loc, Rest: string;
begin
  Loc := '';
  for Variable in EnvVars do
  begin
    Loc := GetEnvironmentVariable(Variable);
    { an empty variable counts as missing }
    if Loc = '' then
      Continue;
    { this one can have a list, and the first counts }
    if Variable = 'LANGUAGE' then
      SplitAt(Loc, ':', Loc, Rest);
    { the first variable with a value wins }
    Exit(ParseLocaleName(Loc));
  end;
  Result := ParseLocaleName('C');
end;
{$ENDIF}

function GetDefaultLocale(const EnvVars: array of string): TLocaleName;
begin
  Warnings.Warn('''locale.getdefaultlocale'' is deprecated and slated for ' +
    'removal in Python 3.15. Use setlocale(), getencoding() and ' +
    'getlocale() instead.', EDeprecationWarning);
  Result := FindDefaultLocale(EnvVars);
end;

function GetDefaultLocale: TLocaleName;
begin
  Result := GetDefaultLocale(['LC_ALL', 'LC_CTYPE', 'LANG', 'LANGUAGE']);
end;

function GetLocale(Category: Integer): TLocaleName;
var
  Loc: string;
begin
  Loc := SetLocale(Category);
  { the categories differ, so there is no single name }
  if (Category = LC_ALL) and (Pos(';', Loc) > 0) then
    raise EPyTypeError.Create('category LC_ALL is not supported');
  Result := ParseLocaleName(Loc);
end;

procedure ResetLocale(Category: Integer);
begin
  Warnings.Warn('Use locale.setlocale(locale.LC_ALL, "") instead',
    EDeprecationWarning);
  { without the other warning }
  SetLocale(Category, BuildLocaleName(FindDefaultLocale(
    ['LC_ALL', 'LC_CTYPE', 'LANG', 'LANGUAGE'])));
end;

function GetEncoding: string;
begin
  {$IFDEF WINDOWS}
  Result := 'cp' + IntToStr(GetACP);
  {$ELSE}
  Result := NlLangInfo(CODESET);
  { macOS may give an empty text }
  if Result = '' then
    Result := 'UTF-8';
  {$ENDIF}
end;

function GetPreferredEncoding(DoSetLocale: Boolean): string;
{$IFDEF UNIX}
var
  OldLoc: string;
{$ENDIF}
begin
  {$IFDEF UNIX}
  if DoSetLocale then
  begin
    OldLoc := SetLocale(LC_CTYPE);
    try
      try
        { the settings of the user, only for this question }
        SetLocale(LC_CTYPE, '');
      except
        on E: ELocaleError do
          { the environment names one that is not there };
      end;
      Exit(GetEncoding);
    finally
      SetLocale(LC_CTYPE, OldLoc);
    end;
  end;
  {$ELSE}
  { the code page does not depend on the locale }
  Assert(DoSetLocale or not DoSetLocale);
  {$ENDIF}
  Result := GetEncoding;
end;

end.
