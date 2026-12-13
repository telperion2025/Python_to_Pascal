program test_Locale;

{ Console test runner for Locale. Expected values from
  real CPython 3.12 locale probed 2026-12-13 (C/POSIX
  subset). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Locale;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  Pair: TLocalePair;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

begin
  PassCount := 0;
  FailCount := 0;

  Check(LC_ALL = 6, 'LC_ALL golden');
  Check(LC_CTYPE = 0, 'LC_CTYPE golden');

  Pair := GetLocale;
  Check(Pair.IsNone, 'initial none golden');
  CheckStr('C', SetLocale(LC_ALL, 'C'), 'setlocale C golden');
  CheckStr('C', SetLocale(LC_CTYPE, ''), 'query ctype golden');
  CheckStr('C', SetLocale(LC_ALL, ''), 'query all golden');
  Pair := GetLocale;
  Check(Pair.IsNone, 'C locale none golden');

  CheckStr('POSIX', SetLocale(LC_CTYPE, 'POSIX'), 'setlocale POSIX golden');
  Pair := GetLocale(LC_CTYPE);
  Check(not Pair.IsNone and (Pair.Language = 'POSIX'),
    'POSIX language golden');
  SetLocale(LC_CTYPE, 'C');

  Caught := False; EMsg := ''; EClass := '';
  try SetLocale(LC_ALL, 'xx_YY.UTF-8');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'bad locale raises golden');
  CheckStr('ELocaleError', EClass, 'bad locale class golden');
  CheckStr('unsupported locale setting', EMsg, 'bad locale msg golden');

  Check(GetPreferredEncoding <> '', 'preferred encoding golden');
  CheckStr('ANSI_X3.4-1968', NlLanginfo(CODESET), 'codeset C golden');
  Caught := False; EMsg := '';
  try NlLanginfo(9999);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'bad item raises golden');
  CheckStr('unsupported locale item: 9999', EMsg, 'bad item msg golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
