program test_Algorithms;

{ Known results: those the book gives, and values worked out with Python
  3.12 where a comment says so. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cwstring,{$ENDIF}
  SysUtils, PyErrors, TestKit, Algorithms;

function Joined(const List: array of Integer): string;
var
  V: Integer;
begin
  Result := '';
  for V in List do
    Result := Trim(Result + ' ' + IntToStr(V));
end;

function Joined64(const List: array of Int64): string;
var
  V: Int64;
begin
  Result := '';
  for V in List do
    Result := Trim(Result + ' ' + IntToStr(V));
end;

function ShorterText(const A, B: string): Boolean;
begin
  Result := Length(A) < Length(B);
end;

procedure TestSorting;
const
  cNames: array[TSortAlgorithm] of string = ('bubble', 'modified bubble',
    'selection', 'insertion');
  { python3.12: sorted by hand, five numbers of the bubble sort exercise }
  cFive: array[0..4] of Integer = (19, 5, 39, 9, 12);
var
  Algorithm: TSortAlgorithm;
  List, Random, Sorted: array of Integer;
  Words: TTextLists.TList;
  Order: TIntArray;
  Counts: TSortCounts;
  I, Round: Integer;
  X: UInt32;
  Ok: Boolean;
begin
  X := 1;
  for Algorithm in TSortAlgorithm do
  begin
    List := TIntegerLists.Take(cFive, [0, 1, 2, 3, 4]);
    TIntegerLists.Sort(List, @Algorithms.IntBefore, Algorithm, Counts);
    CheckStr('5 9 12 19 39', Joined(List), cNames[Algorithm]);
    case Algorithm of
      saBubble, saSelection:
        CheckInt(10, Counts.Comparisons, cNames[Algorithm] +
          ' compares every pair');
    end;
    TIntegerLists.Sort(List, @Algorithms.IntBefore, Algorithm, Counts);
    CheckInt(0, Counts.Moves, cNames[Algorithm] + ' of a sorted list');
    if Algorithm in [saModifiedBubble, saInsertion] then
      CheckInt(4, Counts.Comparisons, cNames[Algorithm] +
        ' sees that the list is sorted');
    for Round := 0 to 40 do
    begin
      Random := nil;
      SetLength(Random, Round);
      for I := 0 to High(Random) do
      begin
        X := UInt32((UInt64(X) * 1103515245 + 12345) and $7FFFFFFF);
        Random[I] := (X shr 8) mod 50;
      end;
      Order := TIntegerLists.SortOrder(Random, @Algorithms.IntBefore,
        Algorithm);
      Sorted := TIntegerLists.Take(Random, Order);
      TIntegerLists.Sort(Random, @Algorithms.IntBefore, Algorithm);
      Ok := Joined(Random) = Joined(Sorted);
      for I := 1 to High(Random) do
        Ok := Ok and (Random[I - 1] <= Random[I]);
      Check(Ok, cNames[Algorithm] + ' of ' + IntToStr(Round));
    end;
  end;
  { Words of one length stay in their order }
  for Algorithm in [saBubble, saModifiedBubble, saInsertion] do
  begin
    Words := TTextLists.Take(['pear', 'fig', 'plum', 'kiwi', 'nut'],
      [0, 1, 2, 3, 4]);
    TTextLists.Sort(Words, @ShorterText, Algorithm);
    CheckStr('fig nut pear plum kiwi', string.Join(' ', Words),
      cNames[Algorithm] + ' keeps equal items in order');
  end;
  { Two lists that belong together }
  Order := TTextLists.SortOrder(['Smith', 'Adams', 'Jones'],
    @Algorithms.TextBefore);
  CheckStr('1 2 0', Joined(Order), 'sort order');
  CheckStr('85 90 70', Joined(TIntegerLists.Take([70, 85, 90], Order)),
    'the second list follows');
end;

procedure TestSearching;
var
  Raised: string;
begin
  CheckInt(1, TTextLists.Find(['a', 'b', 'c', 'b'], 'b'), 'find');
  CheckInt(3, TTextLists.Find(['a', 'b', 'c', 'b'], 'b', 2), 'find on');
  CheckInt(-1, TTextLists.Find(['a', 'b'], 'x'), 'find nothing');
  CheckStr('1 3', Joined(TTextLists.FindAll(['a', 'b', 'c', 'b'], 'b')),
    'find all');
  CheckInt(2, TIntegerLists.Count([5, 1, 5], 5), 'count');
  CheckInt(3, TIntegerLists.BinarySearch([1, 3, 5, 7, 9, 11], 7,
    @Algorithms.IntBefore), 'binary search');
  CheckInt(0, TIntegerLists.BinarySearch([1, 3, 5, 7, 9, 11], 1,
    @Algorithms.IntBefore), 'binary search, first');
  CheckInt(5, TIntegerLists.BinarySearch([1, 3, 5, 7, 9, 11], 11,
    @Algorithms.IntBefore), 'binary search, last');
  CheckInt(-1, TIntegerLists.BinarySearch([1, 3, 5, 7, 9, 11], 6,
    @Algorithms.IntBefore), 'binary search, missing');
  CheckInt(-1, TIntegerLists.BinarySearch([], 6, @Algorithms.IntBefore),
    'binary search, empty');
  CheckInt(1, TNumberLists.MinPosition([2.5, -1, 7, -1, 7],
    @Algorithms.NumberBefore), 'min');
  CheckInt(2, TNumberLists.MaxPosition([2.5, -1, 7, -1, 7],
    @Algorithms.NumberBefore), 'max');
  Raised := '';
  try
    TNumberLists.MaxPosition([], @Algorithms.NumberBefore);
  except
    on E: EPyValueError do
      Raised := E.Message;
  end;
  CheckStr('max() iterable argument is empty', Raised, 'max of nothing');
  CheckStr('1 2 3 4 5 6 7', Joined(TIntegerLists.Merge([1, 4, 6, 7],
    [2, 3, 5], @Algorithms.IntBefore)), 'merge');
  CheckStr('3 2 1', Joined(TIntegerLists.Reversed([1, 2, 3])), 'reversed');
end;

procedure TestWholeNumbers;
var
  Count, Sum: Int64;
begin
  CheckInt(15, Algorithms.SumOfDigits(753), 'sum of digits');
  CheckInt(88, Algorithms.SumOfDigits(High(Int64)), 'sum, largest');
  CheckInt(1, Algorithms.CountDigits(0), 'digits of 0');
  CheckInt(19, Algorithms.CountDigits(Low(Int64)), 'digits, least');
  CheckInt(573, Algorithms.ReverseNumber(375), 'reverse');
  CheckInt(-21, Algorithms.ReverseNumber(-120), 'reverse negative');
  Check(Algorithms.IsPalindromeNumber(13931), 'palindrome');
  Check(not Algorithms.IsPalindromeNumber(13932), 'no palindrome');
  CheckInt(357, Algorithms.RussianMultiply(17, 21), 'Russian');
  CheckInt(-357, Algorithms.RussianMultiply(-17, 21), 'Russian, negative');
  CheckStr('1 2 3 4 6 9 12 18 36', Joined64(Algorithms.Divisors(36)),
    'divisors');
  CheckInt(2, Algorithms.CountDivisors(2147483647), 'of a prime');
  CheckStr('2 3 5 7 11 13 17 19 23 29', Joined(Algorithms.PrimesUpTo(30)),
    'primes');
  { python3.12: 9592 primes below 100000 }
  CheckInt(9592, Length(Algorithms.PrimesUpTo(100000)), 'many primes');
  Check(Algorithms.IsPrime(2) and Algorithms.IsPrime(3) and
    not Algorithms.IsPrime(1) and not Algorithms.IsPrime(9) and
    Algorithms.IsPrime(2147483647) and
    not Algorithms.IsPrime(Int64(65537) * 65537), 'is prime');
  Algorithms.NumbersInSum(1000, Count, Sum);
  CheckInt(44, Count, 'numbers in a sum of 1000');
  CheckInt(990, Sum, 'their sum');
end;

procedure TestMathematics;
var
  Steps: Integer;
  N, D: Int64;
  X1, X2: Double;
begin
  CheckNear(5, Algorithms.HeronSqrt(25, 8, 0.3, Steps), 'Heron, rough',
    0.03);
  CheckInt(2, Steps, 'as in the text');
  CheckNear(Sqrt(2), Algorithms.HeronSqrt(2), 'Heron 2');
  CheckNear(1e10, Algorithms.HeronSqrt(1e20), 'Heron 1e20', 1e-5);
  CheckNear(1e-4, Algorithms.HeronSqrt(1e-8), 'Heron small', 1e-9);
  CheckNear(0, Algorithms.HeronSqrt(0), 'Heron 0');
  { python3.12, the program of exercise 29.5-8: 3.1415976535647618 }
  CheckNear(3.1415976535647618, Algorithms.LeibnizPi, 'pi', 1e-14);
  Algorithms.NearestFraction(0.333, 100, N, D);
  CheckStr('1/3', IntToStr(N) + '/' + IntToStr(D), 'fraction');
  Algorithms.NearestFraction(3.14159265358979, 1000, N, D);
  CheckStr('355/113', IntToStr(N) + '/' + IntToStr(D), 'pi as a fraction');
  Check(Algorithms.SolveQuadratic(1, -3, 2, X1, X2) = rkTwo, 'two roots');
  CheckNear(2, X1, 'root 1');
  CheckNear(1, X2, 'root 2');
  Check(Algorithms.SolveQuadratic(1, -2, 1, X1, X2) = rkDouble, 'double');
  CheckNear(1, X1, 'double root');
  Check(Algorithms.SolveQuadratic(1, 2, 5, X1, X2) = rkComplex, 'complex');
  CheckNear(-1, X1, 'real part');
  CheckNear(2, X2, 'imaginary part');
  Check(Algorithms.SolveQuadratic(0, 2, -5, X1, X2) = rkOne, 'linear');
  CheckNear(2.5, X1, 'linear root');
  Check(Algorithms.SolveLinear(0, 1, X1) = rkNone, 'undefined');
  Check(Algorithms.SolveLinear(0, 0, X1) = rkAny, 'indeterminate');
  CheckNear(5, Algorithms.Distance(1, 1, 4, 5), 'distance');
  CheckNear(6, Algorithms.TriangleArea(3, 4, 5), 'triangle');
  CheckNear(15, Algorithms.MainDiagonalSum([1, 2, 3, 4, 5, 6, 7, 8, 9], 3),
    'diagonal');
  CheckNear(15, Algorithms.AntidiagonalSum([1, 2, 3, 4, 5, 6, 7, 8, 9], 3),
    'antidiagonal');
end;

procedure TestRates;
const
  cLimits: array[0..2] of Double = (500, 2000, 4500);
  cRates: array[0..3] of Double = (0.10, 0.25, 0.40, 0.60);
begin
  CheckNear(505, Algorithms.ProgressiveCharge(2200, cLimits, cRates),
    '2200 kWh', 1e-9);
  CheckNear(1605, Algorithms.ProgressiveCharge(4800, cLimits, cRates),
    '4800 kWh', 1e-9);
  CheckNear(50, Algorithms.ProgressiveCharge(500, cLimits, cRates),
    '500 kWh', 1e-9);
  CheckNear(0.10, Algorithms.RateFor(500, cLimits, cRates), 'rate 500');
  CheckNear(0.25, Algorithms.RateFor(501, cLimits, cRates), 'rate 501');
  CheckNear(0.60, Algorithms.RateFor(9999, cLimits, cRates), 'last rate');
end;

procedure TestText;
const
  cPalindromes: array[0..5] of string = ('Anna', 'A nut for a jar of tuna.',
    'Dennis and Edna sinned.', 'Borrow or rob?',
    'Are we not drawn onward, we few, drawn onward to new era?', '');
  cWrong: array[0..6] of string = ('IIII', 'IC', 'VV', 'iv', '', 'IXI',
    'MMMM');
var
  I: Integer;
  S: string;
  Ok: Boolean;
begin
  CheckStr('III', Algorithms.IntToRoman(3), 'roman 3');
  CheckStr('MCMXCIV', Algorithms.IntToRoman(1994), 'roman 1994');
  Ok := True;
  for I := 1 to 3999 do
    Ok := Ok and (Algorithms.RomanToInt(Algorithms.IntToRoman(I)) = I);
  Check(Ok, 'roman numbers there and back');
  for S in cWrong do
  begin
    Ok := False;
    try
      Algorithms.RomanToInt(S);
    except
      on E: EPyValueError do
        Ok := E.Message = 'Roman numeral not recognized';
    end;
    Check(Ok, 'not roman: ' + S);
  end;
  for S in cPalindromes do
    Check(Algorithms.IsPalindrome(S), S);
  Check(Algorithms.IsPalindrome('été'), 'accents');
  Check(not Algorithms.IsPalindrome('Anne'), 'Anne');
  CheckStr('2 2 0 1 0', Joined(Algorithms.CountLetters('An Eagle, oh',
    'AEIOU')), 'vowels');
  CheckStr('2 days, 3 hours, 1 minute and 5 seconds',
    Algorithms.ElapsedText(2 * 86400 + 3 * 3600 + 65), 'elapsed');
  CheckStr('0 seconds', Algorithms.ElapsedText(0), 'no time');
  CheckStr('1 hour', Algorithms.ElapsedText(3600), 'one hour');
end;

begin
  TestSorting;
  TestSearching;
  TestWholeNumbers;
  TestMathematics;
  TestRates;
  TestText;
  if TestFinish <> 0 then
    Halt(1);
end.
