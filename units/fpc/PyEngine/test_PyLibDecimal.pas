program test_PyLibDecimal;

{ PyLibDecimal on MicroPython. The statements and what they print come from
  src/pylib_cases/decimal.py and were run by real Python (src/pylib_goldens.py). }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyErrors, DecimalX, PyEngine, MicroPyEngine, PyLibDecimal,
  TestKit;

{$I pylibdecimal_goldens.inc}

type
  TPrinted = class
    Text: string;
    procedure Take(const S: string);
  end;

procedure TPrinted.Take(const S: string);
begin
  Text := Text + S;
end;

procedure TestCases;
var
  Py: TMicroPyEngine;
  Printed: TPrinted;
  I: Integer;
begin
  Printed := TPrinted.Create;
  Py := TMicroPyEngine.Create;
  try
    Py.OnOutput := @Printed.Take;
    PyLibDecimal.Install(Py);
    for I := 0 to High(cCases) do
    begin
      Printed.Text := '';
      try
        Py.Exec(cCases[I].Code);
      except
        on E: Exception do
          Printed.Text := Printed.Text + E.ClassName + ': ' + E.Message;
      end;
      TestKit.CheckStr(cCases[I].Prints, Printed.Text, cCases[I].Code);
    end;
  finally
    Py.Free;
    Printed.Free;
  end;
end;

{ numbers between Pascal and Python }
procedure TestPascal;
var
  Py: TMicroPyEngine;
  D: TDecimal;
  Prec: Integer;
begin
  Py := TMicroPyEngine.Create;
  try
    try
      PyLibDecimal.PyDecimal(Py, DecimalX.Decimal(1));
      TestKit.Check(False, 'without Install');
    except
      on E: EPyRuntimeError do
        TestKit.Check(True, 'without Install');
    end;
    PyLibDecimal.Install(Py);
    Prec := DecimalX.GetContext.Prec;
    Py['price'] := PyLibDecimal.PyDecimal(Py, DecimalX.Decimal('19.90'));
    Py.Exec('import decimal'#10'decimal.getcontext().prec = 6'#10 +
      'total = price * 3 / 7'#10'flag = decimal.Inexact');
    D := PyLibDecimal.AsDecimal(Py['total']);
    TestKit.CheckStr('8.52857', D.ToString, 'result with prec 6');
    TestKit.CheckInt(Prec, DecimalX.GetContext.Prec,
      'the context of the program is left alone');
    TestKit.CheckStr('123456789012345678901234567890',
      PyLibDecimal.AsDecimal(Py.Eval('123456789012345678901234567890'))
      .ToString, 'a big int');
    try
      PyLibDecimal.AsDecimal(Py.Eval('1.5'));
      TestKit.Check(False, 'a float');
    except
      on E: EPyTypeError do
        TestKit.CheckStr('Unable to convert 1.5 to Decimal', E.Message,
          'a float');
    end;
    try
      Py.Eval('price / 0');
      TestKit.Check(False, 'division by zero');
    except
      on E: EPythonError do
        TestKit.CheckStr('DivisionByZero', E.TypeName, 'division by zero');
    end;
  finally
    Py.Free;
  end;
end;

begin
  TestCases;
  TestPascal;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
