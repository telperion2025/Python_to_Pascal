unit Locale;

{ Locale - Pascal port of Python's locale module
  (subset).

  Ported from CPython 3.12 Lib/locale.py documented
  behaviour for the portable core: category constants,
  setlocale() accepting only '', 'C' and 'POSIX' (the
  portable locales), getlocale() returning the parsed
  (language, encoding) pair for the C locale state,
  getpreferredencoding() derived from the environment,
  and nl_langinfo(CODESET).

  Documented gaps and adaptations:
  - Non-C locales are not installed: setlocale() with
    any other non-empty name raises ELocaleError with
    CPython's 'unsupported locale setting' message,
    even if the host OS has the locale (no libc
    setlocale integration is attempted).
  - setlocale(category, '') queries/returns the current
    composite name without changing state (CPython
    returns the environment-derived name; here the
    stored composite, initially 'C').
  - Category storage is per-category names only
    ('C' or 'POSIX'); LC_ALL sets every category.
  - getpreferredencoding() inspects LC_ALL/LC_CTYPE/
    LANG for a '.<encoding>' suffix or UTF-8 locales,
    falling back to 'UTF-8' when LANG indicates a UTF-8
    locale and 'ANSI_X3.4-1968' otherwise.
  - nl_langinfo supports only CODESET; other items
    raise ELocaleError. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils;

const
  LC_CTYPE = 0;
  LC_TIME = 1;
  LC_COLLATE = 2;
  LC_MONETARY = 3;
  LC_MESSAGES = 4;
  LC_NUMERIC = 5;
  LC_ALL = 6;

  CODESET = 0;

type
  ELocaleError = class(Exception);

  TLocalePair = record
    Language: string;
    Encoding: string;
    IsNone: Boolean;
  end;

function SetLocale(Category: Integer;
  const Loc: string = ''): string;
function GetLocale(Category: Integer = LC_CTYPE): TLocalePair;
function GetPreferredEncoding: string;
function NlLanginfo(Item: Integer): string;

implementation

var
  GCategoryNames: array[0..5] of string;

function CompositeName: string;
var
  I: Integer;
  AllSame: Boolean;
begin
  Result := GCategoryNames[0];
  AllSame := True;
  for I := 1 to 5 do
    if GCategoryNames[I] <> Result then
      AllSame := False;
  if AllSame then
    Exit;
  Result := GCategoryNames[0] + '/' + GCategoryNames[1] + '/' +
    GCategoryNames[2] + '/' + GCategoryNames[3] + '/' +
    GCategoryNames[4] + '/' + GCategoryNames[5];
end;

function SetLocale(Category: Integer;
  const Loc: string): string;
var
  I: Integer;
begin
  if Loc = '' then
  begin
    if Category = LC_ALL then
      Exit(CompositeName);
    Exit(GCategoryNames[Category]);
  end;
  if (Loc <> 'C') and (Loc <> 'POSIX') then
    raise ELocaleError.Create('unsupported locale setting');
  if Category = LC_ALL then
  begin
    for I := 0 to 5 do
      GCategoryNames[I] := Loc;
  end
  else
    GCategoryNames[Category] := Loc;
  if Category = LC_ALL then
    Exit(CompositeName);
  Result := GCategoryNames[Category];
end;

function GetLocale(Category: Integer): TLocalePair;
var
  Name: string;
begin
  if Category = LC_ALL then
    Name := GCategoryNames[LC_CTYPE]
  else
    Name := GCategoryNames[Category];
  Result.IsNone := Name = 'C';
  if Name = 'C' then
  begin
    Result.Language := '';
    Result.Encoding := '';
    Exit;
  end;
  if Name = 'POSIX' then
  begin
    Result.Language := 'POSIX';
    Result.Encoding := '';
    Exit;
  end;
  Result.Language := Name;
  Result.Encoding := '';
end;

function EnvLocaleString: string;
var
  V: string;
begin
  V := GetEnvironmentVariable('LC_ALL');
  if V <> '' then
    Exit(V);
  V := GetEnvironmentVariable('LC_CTYPE');
  if V <> '' then
    Exit(V);
  Result := GetEnvironmentVariable('LANG');
end;

function GetPreferredEncoding: string;
var
  S, U: string;
  Dot: Integer;
begin
  S := EnvLocaleString;
  if S = '' then
    Exit('UTF-8');
  Dot := Pos('.', S);
  if Dot > 0 then
  begin
    U := Copy(S, Dot + 1, Length(S) - Dot);
    if U <> '' then
      Exit(U);
  end;
  U := UpperCase(S);
  if Pos('UTF-8', U) > 0 then
    Exit('utf-8');
  if (S = 'C') or (S = 'POSIX') then
    Exit('ANSI_X3.4-1968');
  Result := 'UTF-8';
end;

function NlLanginfo(Item: Integer): string;
begin
  if Item = CODESET then
  begin
    if GCategoryNames[LC_CTYPE] = 'C' then
      Exit('ANSI_X3.4-1968');
    Exit(GetPreferredEncoding);
  end;
  raise ELocaleError.Create(Format(
    'unsupported locale item: %d', [Item]));
end;

initialization
  GCategoryNames[0] := 'C';
  GCategoryNames[1] := 'C';
  GCategoryNames[2] := 'C';
  GCategoryNames[3] := 'C';
  GCategoryNames[4] := 'C';
  GCategoryNames[5] := 'C';

end.
