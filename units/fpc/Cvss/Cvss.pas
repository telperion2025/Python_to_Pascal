unit Cvss;

{ Common Vulnerability Scoring System: from a vector such as
  'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H' to the scores and to the
  word for them.

  Written from the specifications of FIRST for versions 2, 3.0 and 3.1; the
  tests compare with the Python package cvss, whose source (LGPL) was not
  used.

  Not here: version 4.0, whose scores come from a table instead of from
  formulas. ParseCvss raises ECvss for its vectors. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils;

type
  ECvss = class(Exception);

  TCvss = record
    { 2, 3.0 or 3.1 }
    Version: Double;
    Vector: string;
    { of the vulnerability itself }
    Base: Double;
    { as it is now: exploits and fixes. The same as Base if nothing is said }
    Temporal: Double;
    { for one's own network. The same as Temporal if nothing is said }
    Environmental: Double;
  end;

{ raises ECvss for what is no whole vector }
function ParseCvss(const Vector: string): TCvss;
{ None, Low, Medium, High or Critical; version 2 knows the middle three }
function Severity(Score: Double; Version: Double = 3.1): string;
{ the metric in a vector, as 'N' for AV, or Default }
function Metric(const Vector, Name: string; const Default: string = ''):
  string;

implementation

type
  TMetrics = record
    Names, Values: array of string;
  end;

function Split(const Vector: string): TMetrics;
var
  Part: string;
  P, N, I: Integer;
begin
  Result.Names := nil;
  Result.Values := nil;
  for Part in Vector.Split(['/']) do
  begin
    P := Pos(':', Part);
    if P < 2 then
      raise ECvss.Create('This is no metric: ' + Part);
    N := Length(Result.Names);
    for I := 0 to N - 1 do
      if Result.Names[I] = Copy(Part, 1, P - 1) then
        raise ECvss.Create('The metric ' + Result.Names[I] +
          ' comes twice');
    SetLength(Result.Names, N + 1);
    SetLength(Result.Values, N + 1);
    Result.Names[N] := Copy(Part, 1, P - 1);
    Result.Values[N] := Copy(Part, P + 1, MaxInt);
  end;
end;

function Find(const M: TMetrics; const Name, Default: string): string;
var
  I: Integer;
begin
  Result := Default;
  for I := 0 to High(M.Names) do
    if M.Names[I] = Name then
      Result := M.Values[I];
end;

function Metric(const Vector, Name, Default: string): string;
begin
  Result := Find(Split(Vector), Name, Default);
end;

{ the weight of a metric; Table is 'N 0.85 A 0.62 ...'. A metric without a
  Default has to be there }
function Weigh(const M: TMetrics; const Name, Table, Default: string):
  Double;
var
  Value: string;
  Items: TStringArray;
  I, Code: Integer;
begin
  Value := Find(M, Name, Default);
  if Value = '' then
    raise ECvss.Create('The metric ' + Name + ' is missing');
  Items := Table.Split([' ']);
  for I := 0 to Length(Items) div 2 - 1 do
    if Items[2 * I] = Value then
    begin
      Val(Items[2 * I + 1], Result, Code);
      Exit;
    end;
  raise ECvss.Create('Unknown value ' + Value + ' of the metric ' + Name);
end;

procedure CheckNames(const M: TMetrics; const Known: string);
var
  Name: string;
begin
  for Name in M.Names do
    if Pos(' ' + Name + ' ', Known) = 0 then
      raise ECvss.Create('Unknown metric ' + Name);
end;

function Least(A, B: Double): Double;
begin
  Result := A;
  if B < A then
    Result := B;
end;

function Power(Base: Double; Exponent: Integer): Double;
begin
  Result := 1;
  for Exponent := Exponent downto 1 do
    Result := Result * Base;
end;

{ ---- Version 2 ---- }

{ to one digit, a half away from zero }
function RoundHalf(X: Double): Double;
begin
  Result := Int(X * 10 + 0.5 + 1E-9) / 10;
end;

function Score2(const Vector: string): TCvss;
const
  CIA = 'N 0 P 0.275 C 0.66';
  NEED = 'L 0.5 M 1 H 1.51 ND 1';
var
  M: TMetrics;
  C, I, A, Exploit, Adjusted, Factor: Double;

  function Base(Impact: Double): Double;
  begin
    Result := 0;
    if Impact > 0 then
      Result := RoundHalf((0.6 * Impact + 0.4 * Exploit - 1.5) * 1.176);
  end;

begin
  M := Split(Vector);
  CheckNames(M, ' AV AC Au C I A E RL RC CDP TD CR IR AR ');
  C := Weigh(M, 'C', CIA, '');
  I := Weigh(M, 'I', CIA, '');
  A := Weigh(M, 'A', CIA, '');
  Exploit := 20 * Weigh(M, 'AV', 'L 0.395 A 0.646 N 1', '') *
    Weigh(M, 'AC', 'H 0.35 M 0.61 L 0.71', '') *
    Weigh(M, 'Au', 'M 0.45 S 0.56 N 0.704', '');
  Factor := Weigh(M, 'E', 'U 0.85 POC 0.9 F 0.95 H 1 ND 1', 'ND') *
    Weigh(M, 'RL', 'OF 0.87 TF 0.9 W 0.95 U 1 ND 1', 'ND') *
    Weigh(M, 'RC', 'UC 0.9 UR 0.95 C 1 ND 1', 'ND');
  Result.Version := 2;
  Result.Vector := Vector;
  Result.Base := Base(10.41 * (1 - (1 - C) * (1 - I) * (1 - A)));
  Result.Temporal := RoundHalf(Result.Base * Factor);
  Adjusted := Least(10, 10.41 * (1 - (1 - C * Weigh(M, 'CR', NEED, 'ND')) *
    (1 - I * Weigh(M, 'IR', NEED, 'ND')) *
    (1 - A * Weigh(M, 'AR', NEED, 'ND'))));
  Adjusted := RoundHalf(Base(Adjusted) * Factor);
  Result.Environmental := RoundHalf((Adjusted + (10 - Adjusted) *
    Weigh(M, 'CDP', 'N 0 L 0.1 LM 0.3 MH 0.4 H 0.5 ND 0', 'ND')) *
    Weigh(M, 'TD', 'N 0 L 0.25 M 0.75 H 1 ND 1', 'ND'));
end;

{ ---- Version 3 ---- }

function Score3(const Vector: string; Version: Double): TCvss;
const
  CIA = 'H 0.56 L 0.22 N 0';
  NEED = 'H 1.5 M 1 L 0.5 X 1';
var
  M: TMetrics;
  Part: Double;
  Name, Prefix: string;

  { up to the next tenth }
  function RoundUp(X: Double): Double;
  var
    N: Int64;
  begin
    { 3.1 looks at five digits only, so that errors of the arithmetic do
      not count }
    N := 1000000000;
    if Version > 3.05 then
      N := 100000;
    N := Round(X * N) * (1000000000 div N);
    Result := (N div 100000000 + Ord(N mod 100000000 > 0)) / 10;
  end;

  { a metric, or the changed one in its place }
  function Weight(const Name, Table: string): Double;
  var
    Default: string;
  begin
    Default := Find(M, Name, '');
    if (Prefix = '') or (Find(M, 'M' + Name, 'X') = 'X') then
      Result := Weigh(M, Name, Table, Default)
    else
      Result := Weigh(M, 'M' + Name, Table, Default);
  end;

  function Score(const Changed: string): Double;
  var
    Scope: string;
    Impact, Lost, Exploit: Double;
  begin
    Prefix := Changed;
    Scope := Find(M, 'S', '');
    if (Prefix <> '') and (Find(M, 'MS', 'X') <> 'X') then
      Scope := Find(M, 'MS', '');
    if (Scope <> 'U') and (Scope <> 'C') then
      raise ECvss.Create('Unknown value ' + Scope + ' of the metric S');
    if Prefix = '' then
      Lost := 1 - (1 - Weight('C', CIA)) * (1 - Weight('I', CIA)) *
        (1 - Weight('A', CIA))
    else
      Lost := Least(0.915, 1 - (1 - Weight('C', CIA) * Weigh(M, 'CR', NEED,
        'X')) * (1 - Weight('I', CIA) * Weigh(M, 'IR', NEED, 'X')) *
        (1 - Weight('A', CIA) * Weigh(M, 'AR', NEED, 'X')));
    Exploit := 8.22 * Weight('AV', 'N 0.85 A 0.62 L 0.55 P 0.2') *
      Weight('AC', 'L 0.77 H 0.44') * Weight('UI', 'N 0.85 R 0.62');
    if Scope = 'U' then
    begin
      Impact := 6.42 * Lost;
      Exploit := Exploit * Weight('PR', 'N 0.85 L 0.62 H 0.27');
    end
    else
    begin
      if (Prefix <> '') and (Version > 3.05) then
        Impact := 7.52 * (Lost - 0.029) - 3.25 * Power(Lost * 0.9731 - 0.02,
          13)
      else
        Impact := 7.52 * (Lost - 0.029) - 3.25 * Power(Lost - 0.02, 15);
      Exploit := Exploit * Weight('PR', 'N 0.85 L 0.68 H 0.5');
    end;
    Result := 0;
    if Impact <= 0 then
      Exit;
    Result := Impact + Exploit;
    if Scope = 'C' then
      Result := 1.08 * Result;
    Result := RoundUp(Least(Result, 10));
  end;

begin
  M := Split(Copy(Vector, 10, MaxInt));
  CheckNames(M, ' AV AC PR UI S C I A E RL RC CR IR AR MAV MAC MPR MUI MS ' +
    'MC MI MA ');
  for Name in M.Names do
    if (Copy(Name, 1, 1) = 'M') and (Find(M, Copy(Name, 2, 2), '') = '') then
      raise ECvss.Create('The metric ' + Copy(Name, 2, 2) + ' is missing');
  Part := Weigh(M, 'E', 'X 1 H 1 F 0.97 P 0.94 U 0.91', 'X') *
    Weigh(M, 'RL', 'X 1 U 1 W 0.97 T 0.96 O 0.95', 'X') *
    Weigh(M, 'RC', 'X 1 C 1 R 0.96 U 0.92', 'X');
  Result.Version := Version;
  Result.Vector := Vector;
  Result.Base := Score('');
  Result.Temporal := RoundUp(Result.Base * Part);
  Result.Environmental := RoundUp(Score('M') * Part);
end;

function ParseCvss(const Vector: string): TCvss;
begin
  if Copy(Vector, 1, 9) = 'CVSS:3.1/' then
    Result := Score3(Vector, 3.1)
  else if Copy(Vector, 1, 9) = 'CVSS:3.0/' then
    Result := Score3(Vector, 3)
  else if Copy(Vector, 1, 5) = 'CVSS:' then
    raise ECvss.Create('This version is not known here: ' + Vector)
  else if (Copy(Vector, 1, 1) = '(') and Vector.EndsWith(')') then
    Result := Score2(Copy(Vector, 2, Length(Vector) - 2))
  else
    Result := Score2(Vector);
  Result.Vector := Vector;
end;

function Severity(Score: Double; Version: Double): string;
begin
  if Score < 4 then
    Result := 'Low'
  else if Score < 7 then
    Result := 'Medium'
  else if (Score < 9) or (Version < 3) then
    Result := 'High'
  else
    Result := 'Critical';
  if (Score < 0.05) and (Version >= 3) then
    Result := 'None';
end;

end.
