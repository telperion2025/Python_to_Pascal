program test_Warnings;

{ Console test runner for Warnings. Expected values from
  real CPython 3.12 warnings probed 2026-12-12. Exits 0 on
  success, 1 on failure. TestGoldens replays
  src/warnings_goldens.py (CPython 3.12.13). }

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


{$I warnings_goldens.inc}

function WnSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function WnCat(const Name: string): TClass;
begin
  if Name = 'UserWarning' then Result := EUserWarning
  else if Name = 'DeprecationWarning' then Result := EDeprecationWarning
  else if Name = 'RuntimeWarning' then Result := ERuntimeWarning
  else if Name = 'FutureWarning' then Result := EFutureWarning
  else if Name = 'PendingDeprecationWarning' then
    Result := EPendingDeprecationWarning
  else if Name = 'ImportWarning' then Result := EImportWarning
  else Result := EWarning;
end;

procedure TestGoldens;
var
  I, J, K, Depth, Mark: Integer;
  Ops, Op, Exp: TStringArray;
  G: TWarnRegistry;
  GOut: TStringStream;
  Got, Mods, R: string;
  Stack: array[0..7] of TCatchWarnings;
  StackStart: array[0..7] of Integer;
  StackRec: array[0..7] of Boolean;
  Consumed: array of Boolean;
  Rec: TWarningRecord;
  NoExc: TContextExcInfo;
begin
  FillChar(NoExc, SizeOf(NoExc), 0);
  for I := 0 to WnGoldenCount - 1 do
  begin
    G := TWarnRegistry.Create;
    GOut := TStringStream.Create('');
    G.OutputStream := GOut;
    Depth := 0;
    Consumed := nil;
    Got := '';
    try
      Ops := WnSplit(WnGoldenOps[I], #2);
      for J := 0 to High(Ops) do
      begin
        Op := WnSplit(Ops[J], #1);
        R := '';
        case Op[0][1] of
          'F': G.FilterWarningsStr(Op[1], WnCat(Op[3]), Op[2], Op[4],
                 StrToInt(Op[5]), Op[6] = '1');
          'S': G.FilterWarningsStr(Op[1], WnCat(Op[2]), '', '',
                 StrToInt(Op[3]), Op[4] = '1');
          'R': G.ResetFilters;
          'C':
            begin
              Stack[Depth] := TCatchWarnings.Create(G, Op[1] = '1');
              StackRec[Depth] := Op[1] = '1';
              StackStart[Depth] := G.RecordCount;
              Stack[Depth].Enter;
              Inc(Depth);
            end;
          'E':
            begin
              Dec(Depth);
              Stack[Depth].Exit(NoExc);
              Stack[Depth].Free;
              if StackRec[Depth] then
              begin
                SetLength(Consumed, G.RecordCount);
                for K := StackStart[Depth] to G.RecordCount - 1 do
                  if not Consumed[K] then
                  begin
                    Consumed[K] := True;
                    Rec := G.GetRecord(K);
                    if R <> '' then
                      R := R + '|';
                    R := R + Format('%s: %s (%s:%d)', [Rec.CategoryName,
                      Rec.Message, Rec.Filename, Rec.Lineno]);
                  end;
              end;
            end;
        else
          begin
            Mods := Op[5];
            if Mods = #0 then
              Mods := '';
            Mark := GOut.Size;
            try
              if Op[0] = 'W' then
                G.Warn(Op[1], WnCat(Op[2]), Op[3], StrToInt(Op[4]), Mods)
              else
                G.WarnExplicit(Op[1], WnCat(Op[2]), Op[3], StrToInt(Op[4]),
                  Mods);
              R := Copy(GOut.DataString, Mark + 1, MaxInt);
            except
              on E: EWarning do
                R := 'raise ' + CategoryDisplayName(E.ClassType) + ': ' +
                  E.Message;
            end;
          end;
        end;
        if J > 0 then
          Got := Got + #2;
        Got := Got + R;
      end;
    finally
      while Depth > 0 do
      begin
        Dec(Depth);
        Stack[Depth].Exit(NoExc);
        Stack[Depth].Free;
      end;
      G.OutputStream := nil;
      GOut.Free;
      G.Free;
    end;
    CheckStr(WnGoldenExpected[I], Got, Format('golden %d', [I]));
  end;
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

  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
