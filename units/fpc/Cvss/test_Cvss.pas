program test_Cvss;

{ Console test runner for Cvss. The scores of 400 random vectors come from
  the package cvss (src/cvss_goldens.py).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, TestKit, Cvss;

{$I cvss_goldens.inc}

function Show(X: Double): string;
begin
  Str(X:0:1, Result);
end;

procedure Refused(const Vector, What: string);
var
  Got: string;
begin
  Got := 'taken';
  try
    Cvss.ParseCvss(Vector);
  except
    on ECvss do
      Got := 'refused';
  end;
  TestKit.CheckStr('refused', Got, What);
end;

var
  I: Integer;
  C: TCvss;
begin
  for I := 0 to High(SCORES) do
  begin
    C := Cvss.ParseCvss(SCORES[I, 0]);
    TestKit.CheckStr(SCORES[I, 1], Show(C.Base) + ' ' + Show(C.Temporal) +
      ' ' + Show(C.Environmental), SCORES[I, 0]);
  end;
  { Log4Shell, Heartbleed }
  C := Cvss.ParseCvss('CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:C/C:H/I:H/A:H');
  TestKit.CheckStr('10.0 Critical', Show(C.Base) + ' ' +
    Cvss.Severity(C.Base), 'CVE-2021-44228');
  C := Cvss.ParseCvss('(AV:N/AC:L/Au:N/C:P/I:N/A:N)');
  TestKit.CheckStr('5.0 Medium', Show(C.Base) + ' ' +
    Cvss.Severity(C.Base, C.Version), 'CVE-2014-0160');
  TestKit.CheckStr('None Low Low Medium High High Critical',
    Cvss.Severity(0) + ' ' + Cvss.Severity(0.1) + ' ' + Cvss.Severity(3.9) +
    ' ' + Cvss.Severity(4) + ' ' + Cvss.Severity(7) + ' ' +
    Cvss.Severity(8.9) + ' ' + Cvss.Severity(9), 'version 3');
  TestKit.CheckStr('Low High', Cvss.Severity(0, 2) + ' ' +
    Cvss.Severity(10, 2), 'version 2');
  TestKit.CheckStr('L -', Cvss.Metric('AV:N/AC:L', 'AC') + ' ' +
    Cvss.Metric('AV:N/AC:L', 'C', '-'), 'Metric');
  Refused('', 'nothing');
  Refused('AV:N/AC:L/Au:N/C:P/I:N', 'A is missing');
  Refused('AV:N/AC:L/Au:N/C:P/I:N/A:X', 'unknown value');
  Refused('AV:N/AC:L/Au:N/C:P/I:N/A:N/ZZ:N', 'unknown metric');
  Refused('AV:N/AV:N/AC:L/Au:N/C:P/I:N/A:N', 'twice');
  Refused('CVSS:3.1/AV:N/AC:L/PR:N/UI:N/C:H/I:H/A:H', 'S is missing');
  Refused('CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H', 'A is missing in 3');
  Refused('CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:H/VI:H/VA:H/SC:N/SI:N/SA:N',
    'version 4');
  Halt(TestKit.TestFinish);
end.
