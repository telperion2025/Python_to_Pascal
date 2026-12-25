program algorithms_demo;

{ The algorithms that a first book on programming teaches: digits, primes,
  square roots, sorting, searching and charges by range. }

{$mode objfpc}{$H+}

uses
  SysUtils, Algorithms;

const
  NAMES: array[0..5] of string = ('Mary', 'John', 'Anna', 'Peter', 'Ben',
    'Zoe');
  GRADES: array[0..5] of Double = (87, 95.5, 72, 95.5, 60, 88);
  { euro per cubic metre of water, by how much was used }
  LIMITS: array[0..2] of Double = (9, 29, 100);
  RATES: array[0..3] of Double = (0.6, 0.8, 1.2, 1.4);

function Higher(const A, B: Double): Boolean;
begin
  Result := A > B;
end;

procedure Numbers;
var
  P: Integer;
  D: Int64;
  Num, Den: Int64;
  Steps: Integer;
begin
  WriteLn('digits of 90125: ', Algorithms.CountDigits(90125), ', sum ',
    Algorithms.SumOfDigits(90125), ', reversed ',
    Algorithms.ReverseNumber(90125));
  Write('primes up to 50:');
  for P in Algorithms.PrimesUpTo(50) do
    Write(' ', P);
  WriteLn;
  Write('divisors of 84:');
  for D in Algorithms.Divisors(84) do
    Write(' ', D);
  WriteLn;
  Write('square root of 2 by Heron: ',
    Algorithms.HeronSqrt(2, 1, 1e-10, Steps):0:9);
  WriteLn(' after ', Steps, ' steps');
  Algorithms.NearestFraction(Pi, 200, Num, Den);
  WriteLn('pi is nearly ', Num, '/', Den);
  WriteLn('1994 in Roman numerals: ', Algorithms.IntToRoman(1994));
  WriteLn(Algorithms.ElapsedText(200000));
end;

procedure Lists;
var
  Order: TIntArray;
  SortedNames: TTextLists.TList;
  SortedGrades: TNumberLists.TList;
  I: Integer;
  A: TSortAlgorithm;
  Copy_: array of Double;
  Counts: TSortCounts;
begin
  WriteLn;
  WriteLn('students by grade:');
  Order := TNumberLists.SortOrder(GRADES, @Higher);
  SortedNames := TTextLists.Take(NAMES, Order);
  SortedGrades := TNumberLists.Take(GRADES, Order);
  for I := 0 to High(Order) do
    WriteLn('  ', SortedNames[I], ' ', SortedGrades[I]:0:1);
  SortedNames := TTextLists.Take(NAMES, TTextLists.SortOrder(NAMES,
    @Algorithms.TextBefore));
  WriteLn('Mary is number ', TTextLists.BinarySearch(SortedNames, 'Mary',
    @Algorithms.TextBefore) + 1, ' of the alphabet');
  WriteLn('comparisons to sort the grades:');
  for A in TSortAlgorithm do
  begin
    Copy_ := nil;
    SetLength(Copy_, Length(GRADES));
    for I := 0 to High(GRADES) do
      Copy_[I] := GRADES[I];
    TNumberLists.Sort(Copy_, @Higher, A, Counts);
    WriteLn('  ', A, ' ', Counts.Comparisons);
  end;
end;

procedure Charges;
var
  Used: Integer;
begin
  WriteLn;
  for Used in [9, 30, 120] do
    WriteLn('water, ', Used, ' cubic metres: ',
      Algorithms.ProgressiveCharge(Used, LIMITS, RATES):0:2, ' euro');
end;

begin
  Numbers;
  Lists;
  Charges;
end.
