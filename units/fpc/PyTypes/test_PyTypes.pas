program test_PyTypes;

{ Console test runner for PyTypes: canonical array types are identical
  across units (compile-time `var`-parameter identity) and interoperate
  with SysUtils helpers. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, Statistics, MathX, Bisect, ArgParse;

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

{ If the array types were merely look-alike declarations, passing a
  PyTypes.TDoubleArray variable to a `var` parameter typed
  Statistics.TDoubleArray would not compile. }
procedure BumpStats(var A: Statistics.TDoubleArray);
begin
  if Length(A) > 0 then
    A[0] := A[0] + 1.0;
end;

procedure BumpMath(var A: MathX.TDoubleArray);
begin
  if Length(A) > 0 then
    A[0] := A[0] + 1.0;
end;

procedure BumpBisect(var A: Bisect.TDoubleArray);
begin
  if Length(A) > 0 then
    A[0] := A[0] + 1.0;
end;

var
  D: PyTypes.TDoubleArray;
  S: PyTypes.TStringArray;
  B: PyTypes.TByteArray;
  R: TParsedArguments;
  P: TArgumentParser;

begin
  SetLength(D, 2);
  D[0] := 1.5; D[1] := 2.5;
  BumpStats(D);
  Check(D[0] = 2.5, 'PyTypes.TDoubleArray is Statistics.TDoubleArray (var)');
  BumpMath(D);
  Check(D[0] = 3.5, 'PyTypes.TDoubleArray is MathX.TDoubleArray (var)');
  BumpBisect(D);
  Check(D[0] = 4.5, 'PyTypes.TDoubleArray is Bisect.TDoubleArray (var)');

  { SysUtils.Split result flows into ArgParse.ParseArgs. }
  P := TArgumentParser.Create('p');
  P.AddArgument('first');
  P.AddArgument('second');
  R := P.ParseArgs('a b'.Split(' '));
  Check(R.GetString('first') = 'a', 'Split result into ParseArgs (first)');
  Check(R.GetString('second') = 'b', 'Split result into ParseArgs (second)');
  R.Free;
  P.Free;

  S := 'x y z'.Split(' ');
  Check(Length(S) = 3, 'PyTypes.TStringArray length');
  Check(S[2] = 'z', 'PyTypes.TStringArray element');

  SetLength(B, 3);
  B[0] := 65; B[1] := 66; B[2] := 67;
  Check(Chr(B[0]) + Chr(B[1]) + Chr(B[2]) = 'ABC', 'PyTypes.TByteArray');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1)
  else
    Halt(0);
end.
