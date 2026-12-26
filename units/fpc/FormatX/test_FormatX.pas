program test_FormatX;

{ Console test runner for the FormatX unit.
  Golden values were generated from real CPython 3 on 2026-12-06.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MathX, FormatX;

var
  PassCount, FailCount: Integer;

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
  Check(Expected = Actual, Format('%s (expected [%s], got [%s])',
    [What, Expected, Actual]));
end;

{ values from Python 3.12 for faults that were found while commenting }
procedure TestLaterFixes;
const
  Expected: array[0..2] of string = (
    'inf|     INF|+inf|00000inf| INF',
    '-inf|    -INF|-inf|-0000inf|-INF',
    'nan|     NAN|+nan|00000nan| NAN');
var
  V: array[0..2] of Double;
  I: Integer;
begin
  V[0] := MathX.Inf;
  V[1] := -MathX.Inf;
  V[2] := MathX.NaN;
  for I := 0 to 2 do
    CheckStr(Expected[I], FormatX.FormatPercent(
      '%f|%8.2E|%+g|%08.1f|% G', [FormatX.FmtFloat(V[I]),
      FormatX.FmtFloat(V[I]), FormatX.FmtFloat(V[I]),
      FormatX.FmtFloat(V[I]), FormatX.FmtFloat(V[I])]),
      'infinity and nan ' + IntToStr(I));
end;

var
  B: TStringBuilder;
  Raised: Boolean;
  SaveDecSep, SaveThouSep: Char;
  Third: Double;

begin
  PassCount := 0;
  FailCount := 0;

  // Builder
  B := SBCreate;
  Check(SBLength(B) = 0, 'builder empty length');
  CheckStr('', SBToString(B), 'builder empty string');
  SBAppend(B, 'hello');
  SBAppendChar(B, ' ');
  SBAppend(B, 'world');
  SBAppendInt(B, 42);
  Check(SBLength(B) = 13, 'builder length tracks parts');
  CheckStr('hello world42', SBToString(B), 'builder concat');
  SBAppendLine(B, 'next');
  CheckStr('hello world42next' + #10, SBToString(B), 'builder append line');
  SBReset(B);
  CheckStr('', SBToString(B), 'builder reset');
  SBAppendFloat(B, 1.5);
  CheckStr('1.5', SBToString(B), 'builder float');

  // Pad / repeat / join goldens (CPython str semantics)
  CheckStr('  ab ', FormatPadCenter('ab', 5, ' '), 'center 5 golden');
  CheckStr('  ab  ', FormatPadCenter('ab', 6, ' '), 'center 6 golden');
  CheckStr(' a  ', FormatPadCenter('a', 4, ' '), 'center 4 golden');
  CheckStr('  abc  ', FormatPadCenter('abc', 7, ' '), 'center 7 golden');
  CheckStr('hi...', FormatPadRight('hi', 5, '.'), 'ljust golden');
  CheckStr('   hi', FormatPadLeft('hi', 5, ' '), 'rjust golden');
  CheckStr('hello', FormatPadRight('hello', 3, ' '),
    'ljust no truncation golden');
  CheckStr('ababab', FormatRepeat('ab', 3), 'repeat golden');
  CheckStr('', FormatRepeat('ab', 0), 'repeat zero golden');
  CheckStr('', FormatRepeat('ab', -2), 'repeat negative golden');
  CheckStr('a-b-c', FormatJoin(['a', 'b', 'c'], '-'), 'join golden');
  CheckStr('', FormatJoin([], '-'), 'join empty golden');
  CheckStr('x', FormatJoin(['x'], '-'), 'join single golden');

  // Percent formatting goldens (CPython)
  CheckStr('x=42', FormatPercent('%s=%d', [FmtStr('x'), FmtInt(42)]),
    'percent s/d golden');
  CheckStr('00042', FormatPercent('%05d', [FmtInt(42)]),
    'percent zero-pad golden');
  CheckStr('42   |', FormatPercent('%-5d|', [FmtInt(42)]),
    'percent left-align golden');
  CheckStr('+42', FormatPercent('%+d', [FmtInt(42)]),
    'percent plus sign golden');
  CheckStr(' 42', FormatPercent('% d', [FmtInt(42)]),
    'percent space sign golden');
  CheckStr('3.14', FormatPercent('%.2f', [FmtFloat(3.14159)]),
    'percent f precision golden');
  CheckStr('1.500000', FormatPercent('%f', [FmtFloat(1.5)]),
    'percent f default golden');
  CheckStr('1.234568e+04', FormatPercent('%e', [FmtFloat(12345.678)]),
    'percent e golden');
  CheckStr('1e+06', FormatPercent('%g', [FmtFloat(1000000.0)]),
    'percent g golden');
  CheckStr('ff', FormatPercent('%x', [FmtInt(255)]), 'percent x golden');
  CheckStr('FF', FormatPercent('%X', [FmtInt(255)]), 'percent X golden');
  CheckStr('0xff', FormatPercent('%#x', [FmtInt(255)]),
    'percent alt hex golden');
  CheckStr('A', FormatPercent('%c', [FmtChar('A')]), 'percent c golden');
  CheckStr('abc', FormatPercent('%.3s', [FmtStr('abcdef')]),
    'percent s precision golden');
  CheckStr('   ab|', FormatPercent('%5.2s|', [FmtStr('abcdef')]),
    'percent s width+precision golden');
  CheckStr('%', FormatPercent('%%', []), 'percent literal golden');
  CheckStr('00042', FormatPercent('%.5d', [FmtInt(42)]),
    'percent d precision golden');
  CheckStr('0003.142', FormatPercent('%08.3f', [FmtFloat(3.14159)]),
    'percent f zero-pad golden');
  CheckStr('3.14    |', FormatPercent('%-8.2f|', [FmtFloat(3.14159)]),
    'percent f left-align golden');
  CheckStr('-7', FormatPercent('%i', [FmtInt(-7)]), 'percent i golden');
  CheckStr('3.5', FormatPercent('%s', [FmtFloat(3.5)]),
    'percent s of float golden');
  Third := 1.0;
  Third := Third / 3.0;  { runtime division: a literal 1.0/3.0 would be
    constant-folded to Single precision by FPC }
  CheckStr('0.3333333333333333', FormatPercent('%s', [FmtFloat(Third)]),
    'percent s of float repr golden');
  CheckStr('2', FormatPercent('%.0f', [FmtFloat(2.5)]),
    'percent f half-even 2.5 golden');
  CheckStr('4', FormatPercent('%.0f', [FmtFloat(3.5)]),
    'percent f half-even 3.5 golden');
  CheckStr('0.12', FormatPercent('%.2f', [FmtFloat(0.125)]),
    'percent f half-even 0.125 golden');
  CheckStr('-0.00', FormatPercent('%.2f', [FmtFloat(-0.001)]),
    'percent f negative zero golden');
  CheckStr('0.25', FormatPercent('%.2f', [FmtFloat(0.25)]),
    'percent f exact quarter golden');
  CheckStr('value=42!', FormatPercent('value=%d!', [FmtInt(42)]),
    'percent mixed text golden');

  // Errors
  Raised := False;
  try
    FormatPercent('%d', []);
  except
    on E: EFormatError do
      Raised := True;
  end;
  Check(Raised, 'missing arg raises');
  Raised := False;
  try
    FormatPercent('%d', [FmtInt(1), FmtInt(2)]);
  except
    on E: EFormatError do
      Raised := True;
  end;
  Check(Raised, 'extra arg raises');
  Raised := False;
  try
    FormatPercent('%q', [FmtInt(1)]);
  except
    on E: EFormatError do
      Raised := True;
  end;
  Check(Raised, 'unknown conversion raises');
  Raised := False;
  try
    FormatPercent('%(name)s', [FmtStr('x')]);
  except
    on E: EFormatError do
      Raised := True;
  end;
  Check(Raised, 'mapping key raises (documented)');
  Raised := False;
  try
    FormatPercent('abc%', []);
  except
    on E: EFormatError do
      Raised := True;
  end;
  Check(Raised, 'trailing percent raises');

  { Locale-independence: comma decimal separator must not leak into
    %-formatting (CPython goldens always use '.'). }
  SaveDecSep := FormatSettings.DecimalSeparator;
  SaveThouSep := FormatSettings.ThousandSeparator;
  try
    FormatSettings.DecimalSeparator := ',';
    FormatSettings.ThousandSeparator := '.';
    CheckStr('1.5', FormatPercent('%g', [FmtFloat(1.5)]), 'locale comma %g');
    CheckStr('1.50', FormatPercent('%.2f', [FmtFloat(1.5)]), 'locale comma %.2f');
    SBReset(B);
    SBAppendFloat(B, 1.5);
    CheckStr('1.5', SBToString(B), 'locale comma builder float');
  finally
    FormatSettings.DecimalSeparator := SaveDecSep;
    FormatSettings.ThousandSeparator := SaveThouSep;
  end;

  TestLaterFixes;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
