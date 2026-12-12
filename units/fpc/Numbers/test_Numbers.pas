program test_Numbers;

{ Console test runner for Numbers. Expected values from
  real CPython 3.12 numbers probed 2026-12-12. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Json, Numbers;

type
  TMyIntegral = class(TIntegral)
  end;
  TMyReal = class(TReal)
  end;
  TUnrelated = class
  end;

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

begin
  PassCount := 0;
  FailCount := 0;

  { class hierarchy }
  Check(IsComplexClass(TIntegral), 'integral is complex golden');
  Check(IsRealClass(TRational), 'rational is real golden');
  Check(IsNumberClass(TComplex), 'complex is number golden');
  Check(IsIntegralClass(TIntegral), 'integral self golden');
  Check(not IsIntegralClass(TReal), 'real not integral golden');
  Check(not IsNumberClass(TUnrelated), 'unrelated golden');
  Check(not IsNumberClass(nil), 'nil class golden');

  { virtual registration }
  RegisterNumberVirtual(TReal, TMyReal);
  Check(IsRealClass(TMyReal), 'registered real golden');
  Check(IsNumberClass(TMyReal), 'registered real is number golden');
  Check(not IsIntegralClass(TMyReal), 'registered real not integral golden');
  RegisterNumberVirtual(TIntegral, TMyIntegral);
  Check(IsIntegralClass(TMyIntegral), 'registered integral golden');
  Check(IsRationalClass(TMyIntegral), 'registered integral rational golden');

  { value checks }
  Check(IsIntegralValue(JsonInt(5)), 'int integral golden');
  Check(IsIntegralValue(JsonBool(True)), 'bool integral golden');
  Check(not IsIntegralValue(JsonNumber(2.5)), 'float not integral golden');
  Check(IsRealValue(JsonNumber(2.5)), 'float real golden');
  Check(not IsRationalValue(JsonNumber(2.5)), 'float not rational golden');
  Check(IsRationalValue(JsonInt(3)), 'int rational golden');
  Check(IsComplexValue(JsonNumber(2.5)), 'float complex golden');
  Check(IsNumberValue(JsonBool(False)), 'bool number golden');
  Check(not IsNumberValue(JsonString('x')), 'str not number golden');
  Check(not IsNumberValue(JsonNull), 'none not number golden');
  Check(not IsRealValue(JsonArray([])), 'list not real golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
