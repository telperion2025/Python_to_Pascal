program test_CalendarLocale;

{ Console test runner for CalendarLocale. The answers of
  calendarlocale_goldens.inc come from CPython 3.12.13
  (src/calendarlocale_goldens.py). Those in other locales need localedef,
  which makes them in a new directory; without it they are left out. Exits
  0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, StringX, TestKit, Calendar, ContextLib, Locale, ArgParse,
  CalendarLocale;

{$I calendarlocale_goldens.inc}

var
  { the locales of the cases are there }
  Compiled: Boolean = False;

{$IFDEF UNIX}
const
  LOCALEDEF = '/usr/bin/localedef';
  NAMES: array[0..3] of string = ('fr_FR', 'de_DE', 'ru_RU', 'ja_JP');

function c_setenv(Name, Value: PChar; Overwrite: LongInt): LongInt; cdecl;
  external 'c' name 'setenv';

var
  Directory: string = '';

procedure MakeLocales;
var
  Name: string;
begin
  if not FileExists(LOCALEDEF) then
    Exit;
  Directory := GetTempFileName('', 'locale');
  CreateDir(Directory);
  Compiled := True;
  for Name in NAMES do
    if (ExecuteProcess(LOCALEDEF, ['-i', Name, '-f', 'UTF-8',
      Directory + '/' + Name + '.utf8']) > 1) or
      not DirectoryExists(Directory + '/' + Name + '.utf8') then
      Compiled := False;
  c_setenv('LOCPATH', PChar(Directory), 1);
  c_setenv('LC_ALL', 'fr_FR.UTF-8', 1);
end;

procedure RemoveTree(const Dir: string);
var
  R: TSearchRec;
begin
  if FindFirst(Dir + '/*', faAnyFile, R) = 0 then
  begin
    repeat
      if (R.Name = '.') or (R.Name = '..') then
        Continue;
      if R.Attr and faDirectory <> 0 then
        RemoveTree(Dir + '/' + R.Name)
      else
        DeleteFile(Dir + '/' + R.Name);
    until FindNext(R) <> 0;
    FindClose(R);
  end;
  RemoveDir(Dir);
end;
{$ENDIF}

{ the arguments of a case as numbers }
function Numbers(const Fields: TStringArray): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, 7);
  for I := 2 to High(Fields) do
    Result[I - 2] := StrToInt(Fields[I]);
end;

function RunText(const Loc, Call: string; const N: TIntArray): string;
var
  Cal: TLocaleTextCalendar;
begin
  if Loc = '-' then
    Cal := TLocaleTextCalendar.Create(N[0])
  else
    Cal := TLocaleTextCalendar.Create(N[0], Loc);
  try
    case Call of
      'weekday': Result := Cal.FormatWeekday(N[1], N[2]);
      'monthname': Result := Cal.FormatMonthName(N[1], N[2], N[3], N[4] <> 0);
      'month': Result := Cal.FormatMonth(N[1], N[2], N[3], N[4]);
    else
      Result := Cal.FormatYear(N[1], N[2], N[3], N[4], N[5]);
    end;
  finally
    Cal.Free;
  end;
end;

function RunHtml(const Loc, Call: string; const N: TIntArray): string;
var
  Cal: TLocaleHTMLCalendar;
begin
  if Loc = '-' then
    Cal := TLocaleHTMLCalendar.Create(N[0])
  else
    Cal := TLocaleHTMLCalendar.Create(N[0], Loc);
  try
    case Call of
      'hweekday': Result := Cal.FormatWeekday(N[1]);
      'hmonthname': Result := Cal.FormatMonthName(N[1], N[2], N[3] <> 0);
      'hmonth': Result := Cal.FormatMonth(N[1], N[2]);
    else
      Result := Cal.FormatYear(N[1], N[2]);
    end;
  finally
    Cal.Free;
  end;
end;

function RunCase(const Fields: TStringArray): string;
begin
  try
    if Fields[1] = 'main' then
      Result := CalendarLocale.CalendarOutput(Copy(Fields, 2, MaxInt))
    else if Fields[1][1] = 'h' then
      Result := RunHtml(Fields[0], Fields[1], Numbers(Fields))
    else
      Result := RunText(Fields[0], Fields[1], Numbers(Fields));
  except
    on E: EArgumentError do
      Result := 'exit: ' + E.StderrText;
    on E: ECalendarIllegalMonthError do
      Result := 'IllegalMonthError: ' + E.Message;
    on E: ELocaleError do
      Result := 'Error: ' + E.Message;
    on E: Exception do
      Result := 'LookupError: ' + E.Message;
  end;
end;

procedure TestGoldens;
var
  I: Integer;
  Case_, Expected: string;
  Fields: TStringArray;
  Skip: Boolean;
begin
  for I := 0 to High(CALENDAR_GOLDENS) do
  begin
    Case_ := CALENDAR_GOLDENS[I, 0];
    Expected := CALENDAR_GOLDENS[I, 1];
    Fields := Case_.Split(['|']);
    Skip := (Fields[0] <> 'C') and (Fields[0] <> 'xx_YY.nope') or
      (Pos('|-L|', Case_) > 0) and (Pos('Error: ', Expected) <> 1) and
      (Pos('exit: ', Expected) <> 1);
    {$IFDEF WINDOWS}
    { Windows takes any short name for a language }
    if Pos('|-L|xx|', Case_) > 0 then
      Continue;
    {$ENDIF}
    if Compiled or not Skip then
      CheckStr(Expected, RunCase(Fields), Case_);
  end;
end;

procedure TestDifferentLocale;
var
  Other: TDifferentLocale;
  Old: string;
begin
  Old := Locale.SetLocale(LC_TIME);
  Other := TDifferentLocale.Create('xx_YY.nope');
  try
    try
      Other.Enter;
      Check(False, 'a locale that is not there');
    except
      on ELocaleError do
        CheckStr(Old, Locale.SetLocale(LC_TIME), 'LC_TIME stays');
    end;
  finally
    Other.Free;
  end;
  CheckStr('Monday', CalendarLocale.LocaleDayName(0), 'a name in C');
  CheckStr('Sun', CalendarLocale.LocaleDayAbbr(-1), 'the last day');
  CheckStr('December', CalendarLocale.LocaleMonthName(12), 'a month in C');
end;

{$IFDEF WINDOWS}
{ Windows has all its locales }
procedure TestWindows;
var
  Cal: TLocaleTextCalendar;
begin
  Cal := TLocaleTextCalendar.Create(0, 'de-DE');
  try
    CheckStr('  Montag  ', Cal.FormatWeekday(0, 10), 'a German weekday');
    CheckStr('     M'#195#164'rz 2024      ',
      Cal.FormatMonthName(2024, 3, 20), 'a German month');
  finally
    Cal.Free;
  end;
end;
{$ENDIF}

begin
  {$IFDEF UNIX}
  MakeLocales;
  {$ENDIF}
  TestDifferentLocale;
  TestGoldens;
  {$IFDEF WINDOWS}
  TestWindows;
  {$ENDIF}
  {$IFDEF UNIX}
  if Directory <> '' then
    RemoveTree(Directory);
  if not Compiled then
    WriteLn('no localedef: the cases in other locales are left out');
  {$ENDIF}
  if TestFinish <> 0 then
    Halt(1);
end.
