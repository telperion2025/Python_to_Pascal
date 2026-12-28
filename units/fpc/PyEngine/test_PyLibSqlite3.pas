program test_PyLibSqlite3;

{ PyLibSqlite3 on MicroPython. The statements and what they print come from
  src/pylib_cases/sqlite3.py and were run by real Python (src/pylib_goldens.py). }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyEngine, MicroPyEngine, PyLibSqlite3, TestKit;

{$I pylibsqlite3_goldens.inc}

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
    PyLibSqlite3.Install(Py);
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

begin
  TestCases;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
