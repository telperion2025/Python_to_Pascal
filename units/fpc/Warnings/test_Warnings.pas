program test_Warnings;

{ Console test runner for Warnings. Expected values from
  real CPython 3.12 warnings probed 2026-12-12. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, Warnings, ContextLib;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  Reg: TWarnRegistry;
  OutStream: TStringStream;
  CW: TCatchWarnings;
  F: TWarnFilter;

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

procedure ClearOut;
begin
  OutStream.Seek(0, soFromBeginning);
  OutStream.Size := 0;
end;

function OutText: string;
begin
  Result := OutStream.DataString;
end;

procedure ResetCatch;
begin
  Caught := False; EMsg := ''; EClass := '';
end;

begin
  PassCount := 0;
  FailCount := 0;
  Reg := TWarnRegistry.Create;
  OutStream := TStringStream.Create('');
  Reg.OutputStream := OutStream;

  { default filters (probed) }
  Check(Reg.FilterCount = 5, 'default filters count golden');
  F := Reg.GetFilter(0);
  Check(F.Category = EDeprecationWarning, 'default filter0 category golden');
  Check(F.HasModule and (F.ModulePattern = '__main__'),
    'default filter0 module golden');
  Check(F.Lineno = 0, 'default filter0 lineno golden');
  Check(Reg.GetFilter(4).Category = EResourceWarning,
    'default filter4 category golden');

  { default action: once per location }
  Reg.ResetFilters;
  ClearOut;
  Check(Reg.Warn('hello warn', EUserWarning, 'test.py', 30, '__main__'),
    'default warn1 shown golden');
  Check(not Reg.Warn('hello warn', EUserWarning, 'test.py', 30, '__main__'),
    'default warn2 dedup golden');
  Check(Reg.Warn('hello warn', EUserWarning, 'test.py', 31, '__main__'),
    'default other line shown golden');
  CheckStr('test.py:30: UserWarning: hello warn' + #10 +
    'test.py:31: UserWarning: hello warn' + #10,
    OutText, 'default output golden');

  { always }
  Reg.ResetFilters;
  Reg.SimpleFilter(waAlways);
  ClearOut;
  Reg.Warn('again', EUserWarning, 't.py', 1, 'm');
  Reg.Warn('again', EUserWarning, 't.py', 1, 'm');
  CheckStr('t.py:1: UserWarning: again' + #10 +
    't.py:1: UserWarning: again' + #10,
    OutText, 'always output golden');

  { error action raises category }
  Reg.ResetFilters;
  Reg.SimpleFilter(waError);
  ResetCatch;
  try Reg.Warn('boom', EUserWarning, 't.py', 1, 'm');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'error action raises golden');
  CheckStr('EUserWarning', EClass, 'error action class golden');
  CheckStr('boom', EMsg, 'error action msg golden');

  { category-specific error filter prepended last wins first match }
  Reg.ResetFilters;
  Reg.FilterWarnings(waError, EDeprecationWarning);
  Reg.FilterWarnings(waDefault, EWarning);
  ClearOut;
  ResetCatch;
  try
    Reg.Warn('dep msg', EDeprecationWarning, 't.py', 5, 'm');
    Check(True, 'category filter default-first golden');
  except
    on E: Exception do Check(False, 'category filter default-first golden');
  end;
  Reg.ResetFilters;
  Reg.FilterWarnings(waDefault, EWarning);
  Reg.FilterWarnings(waError, EDeprecationWarning);
  ResetCatch;
  try Reg.Warn('dep msg', EDeprecationWarning, 't.py', 5, 'm');
  except on E: Exception do begin Caught := True; EClass := E.ClassName; end; end;
  Check(Caught and (EClass = 'EDeprecationWarning'),
    'category error prepended golden');

  { message regex anchored + ignorecase }
  Reg.ResetFilters;
  Reg.FilterWarnings(waIgnore, EWarning, 'HELLO');
  ClearOut;
  Reg.Warn('hello world', EUserWarning, 't.py', 1, 'm');
  CheckStr('', OutText, 'regex ignorecase golden');
  Reg.ResetFilters;
  Reg.FilterWarnings(waIgnore, EWarning, 'ell');
  ClearOut;
  Reg.Warn('hello', EUserWarning, 't.py', 1, 'm');
  CheckStr('t.py:1: UserWarning: hello' + #10, OutText,
    'regex anchored golden');

  { module regex }
  Reg.ResetFilters;
  Reg.FilterWarnings(waAlways, EWarning, '', '__main__');
  ClearOut;
  Reg.Warn('modtest', EUserWarning, 't.py', 1, '__main__');
  CheckStr('t.py:1: UserWarning: modtest' + #10, OutText,
    'module regex golden');
  Reg.ResetFilters;
  Reg.FilterWarnings(waIgnore, EWarning, '', '__main__');
  ClearOut;
  Reg.Warn('modtest', EUserWarning, 't.py', 1, 'other');
  CheckStr('t.py:1: UserWarning: modtest' + #10, OutText,
    'module regex nomatch golden');

  { once action }
  Reg.ResetFilters;
  Reg.SimpleFilter(waOnce);
  ClearOut;
  Reg.Warn('same text', EUserWarning, 't.py', 1, 'm');
  Reg.Warn('same text', EUserWarning, 't.py', 2, 'm');
  Reg.Warn('diff text', EUserWarning, 't.py', 1, 'm');
  CheckStr('t.py:1: UserWarning: same text' + #10 +
    't.py:1: UserWarning: diff text' + #10,
    OutText, 'once output golden');

  { module action }
  Reg.ResetFilters;
  Reg.SimpleFilter(waModule);
  ClearOut;
  Reg.Warn('mod warn', EUserWarning, 't.py', 1, 'm');
  Reg.Warn('mod warn', EUserWarning, 't.py', 2, 'm');
  CheckStr('t.py:1: UserWarning: mod warn' + #10,
    OutText, 'module action golden');

  { lineno filter }
  Reg.ResetFilters;
  Reg.FilterWarnings(waIgnore, EWarning, '', '', 10);
  ClearOut;
  Reg.Warn('at ten', EUserWarning, 't.py', 10, 'm');
  Reg.Warn('at eleven', EUserWarning, 't.py', 11, 'm');
  CheckStr('t.py:11: UserWarning: at eleven' + #10,
    OutText, 'lineno filter golden');

  { invalid action }
  ResetCatch;
  try Reg.FilterWarningsStr('bogus');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'bad action raises golden');
  CheckStr('EWarningsError', EClass, 'bad action class golden');
  CheckStr('invalid action: ''bogus''', EMsg, 'bad action msg golden');
  ResetCatch;
  try Reg.SimpleFilterStr('debug');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('invalid action: ''debug''', EMsg, 'debug action msg golden');

  { warn_explicit bypasses registry }
  Reg.ResetFilters;
  ClearOut;
  Reg.WarnExplicit('exp msg', EUserWarning, 'f.py', 3, 'm');
  Reg.WarnExplicit('exp msg', EUserWarning, 'f.py', 3, 'm');
  CheckStr('f.py:3: UserWarning: exp msg' + #10 +
    'f.py:3: UserWarning: exp msg' + #10,
    OutText, 'explicit twice golden');

  { FormatWarning }
  CheckStr('f.py:7: UserWarning: msg text' + #10,
    FormatWarning('msg text', EUserWarning, 'f.py', 7),
    'formatwarning golden');

  { catch_warnings recording }
  CW := TCatchWarnings.Create(Reg, True);
  CW.Enter;
  Reg.Warn('recorded one', EUserWarning, 't.py', 112, '__main__');
  Reg.Warn('recorded two', EDeprecationWarning, 't.py', 113, '__main__');
  CW.Exit(EmptyExcInfo);
  CW.Free;
  Check(Reg.RecordCount = 2, 'catch count golden');
  CheckStr('recorded one', Reg.GetRecord(0).Message, 'catch msg1 golden');
  CheckStr('UserWarning', Reg.GetRecord(0).CategoryName, 'catch cat1 golden');
  CheckStr('recorded two', Reg.GetRecord(1).Message, 'catch msg2 golden');
  Check(Reg.GetRecord(1).Lineno = 113, 'catch lineno golden');

  { error action inside catch_warnings raises instead of recording }
  Reg.ResetFilters;
  CW := TCatchWarnings.Create(Reg, True);
  CW.Enter;
  Reg.SimpleFilter(waError);
  ResetCatch;
  try Reg.Warn('should raise', EUserWarning, 't.py', 1, 'm');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Caught, 'error in catch raises golden');
  CheckStr('should raise', EMsg, 'error in catch msg golden');
  CW.Exit(EmptyExcInfo);
  CW.Free;

  { default registry module functions smoke }
  ResetWarnings;
  Check(DefaultWarnings.FilterCount = 0, 'module reset golden');
  SimpleFilter(waAlways);
  Check(DefaultWarnings.FilterCount = 1, 'module simplefilter golden');

  Reg.Free;
  OutStream.Free;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
