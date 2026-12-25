unit Algorithms;

{ The classic algorithms that a beginner writes out by hand: sorting and
  searching lists, digits, divisors and primes, roots and series, tables of
  progressive rates, Roman numerals and palindromes.

  Own code, after the exercises of "Python and Algorithmic Thinking for the
  Complete Beginner" (A. S. Bouras). The unit is for reading and for
  small lists: Heap and Bisect have the tools for large ones. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors;

type
  TIntArray = array of Integer;
  TInt64Array = array of Int64;
  TNumbers = array of Double;

  TSortAlgorithm = (saBubble, saModifiedBubble, saSelection, saInsertion);

  { What a sort did }
  TSortCounts = record
    Comparisons: Int64;
    Moves: Int64;           { items swapped or shifted }
  end;

  { Sorting and searching in lists of one type:

      type TNames = specialize TLists<string>;
      Order := TNames.SortOrder(Names, @Before);
      Names := TNames.Take(Names, Order);
      Grades := TGrades.Take(Grades, Order); }
  generic TLists<T> = class
  public type
    TList = array of T;
    { Whether A comes before B }
    TBefore = function(const A, B: T): Boolean;
  public
    { All four keep equal items in their order but saSelection. }
    class procedure Sort(var List: array of T; Before: TBefore;
      Algorithm: TSortAlgorithm = saInsertion); overload; static;
    class procedure Sort(var List: array of T; Before: TBefore;
      Algorithm: TSortAlgorithm; out Counts: TSortCounts); overload; static;
    { The positions in sorted order, to sort lists that belong together }
    class function SortOrder(const List: array of T; Before: TBefore;
      Algorithm: TSortAlgorithm = saInsertion): TIntArray; static;
    class function Take(const List: array of T;
      const Positions: array of Integer): TList; static;
    { Linear search from Start on; -1 when Value is not there }
    class function Find(const List: array of T; const Value: T;
      Start: Integer = 0): Integer; static;
    class function FindAll(const List: array of T;
      const Value: T): TIntArray; static;
    class function Count(const List: array of T; const Value: T): Integer;
      static;
    { In a list sorted by Before; -1 when Value is not there }
    class function BinarySearch(const List: array of T; const Value: T;
      Before: TBefore): Integer; static;
    { The position of the first least and the first greatest item }
    class function MinPosition(const List: array of T;
      Before: TBefore): Integer; static;
    class function MaxPosition(const List: array of T;
      Before: TBefore): Integer; static;
    { Two sorted lists as one }
    class function Merge(const A, B: array of T; Before: TBefore): TList;
      static;
    class function Reversed(const List: array of T): TList; static;
  end;

  TIntegerLists = specialize TLists<Integer>;
  TNumberLists = specialize TLists<Double>;
  TTextLists = specialize TLists<string>;

function IntBefore(const A, B: Integer): Boolean;
function NumberBefore(const A, B: Double): Boolean;
{ By bytes, as Python compares str }
function TextBefore(const A, B: string): Boolean;

{ ---- Whole numbers ---- }

function SumOfDigits(N: Int64): Integer;
function CountDigits(N: Int64): Integer;
{ 375 becomes 573 }
function ReverseNumber(N: Int64): Int64;
function IsPalindromeNumber(N: Int64): Boolean;
{ Russian multiplication: halving, doubling and adding }
function RussianMultiply(A, B: Int64): Int64;
{ The divisors of N in rising order }
function Divisors(N: Int64): TInt64Array;
function CountDivisors(N: Int64): Integer;
function IsPrime(N: Int64): Boolean;
{ The sieve of Eratosthenes }
function PrimesUpTo(N: Integer): TIntArray;
{ How many of 1 + 2 + 3 + ... stay within Limit, and their sum }
procedure NumbersInSum(Limit: Int64; out Count, Sum: Int64);

{ ---- Mathematics ---- }

{ Heron's square root: better and better guesses. Steps counts them. }
function HeronSqrt(Y: Double; Accuracy: Double = 1e-13): Double; overload;
function HeronSqrt(Y, Guess, Accuracy: Double; out Steps: Integer): Double;
  overload;
{ Pi by the Madhava-Leibniz series, until a term is within Accuracy }
function LeibnizPi(Accuracy: Double = 0.00001): Double;
{ The fraction nearest to X with a denominator up to MaxDenominator }
procedure NearestFraction(X: Double; MaxDenominator: Integer;
  out Numerator, Denominator: Int64);

type
  TRootKind = (rkNone, rkOne, rkDouble, rkTwo, rkComplex, rkAny);

{ Ax + B = 0. rkNone: no x does it; rkAny: every x does. }
function SolveLinear(A, B: Double; out X: Double): TRootKind;
{ Ax2 + Bx + C = 0. For rkComplex the roots are X1 + X2 i and X1 - X2 i. }
function SolveQuadratic(A, B, C: Double; out X1, X2: Double): TRootKind;

function Distance(X1, Y1, X2, Y2: Double): Double;
{ From the three sides; EPyValueError when they make no triangle }
function TriangleArea(A, B, C: Double): Double;

{ ---- Ranges of values ---- }

{ The rate for the range that Amount lies in. Limits are the upper ends of
  the ranges but the last, so there is one rate more. }
function RateFor(Amount: Double; const Limits,
  Rates: array of Double): Double;
{ Progressive rates: each part of Amount at the rate of its own range }
function ProgressiveCharge(Amount: Double; const Limits,
  Rates: array of Double): Double;

{ ---- Square tables of numbers, given row by row ---- }

function MainDiagonalSum(const Table: array of Double;
  Size: Integer): Double;
function AntidiagonalSum(const Table: array of Double;
  Size: Integer): Double;

{ ---- Text ---- }

{ 1 to 3999; EPyValueError for others }
function IntToRoman(N: Integer): string;
{ EPyValueError when S is not a number as IntToRoman writes it }
function RomanToInt(const S: string): Integer;
{ Whether the letters and digits read the same both ways }
function IsPalindrome(const Text: string): Boolean;
{ How often each letter of Letters occurs in Text, in either case }
function CountLetters(const Text, Letters: string): TIntArray;
{ '2 days, 3 hours, 1 minute and 5 seconds' }
function ElapsedText(Seconds: Int64): string;

implementation

{ ---- TLists ---- }

class function TLists.SortOrder(const List: array of T; Before: TBefore;
  Algorithm: TSortAlgorithm): TIntArray;
var
  Counts: TSortCounts;
  I, J, Least, Item: Integer;
  Swapped: Boolean;

  procedure Swap(A, B: Integer);
  var
    Kept: Integer;
  begin
    Kept := Result[A];
    Result[A] := Result[B];
    Result[B] := Kept;
  end;

begin
  { not used here; only Sort reports what it did }
  Counts := Default(TSortCounts);
  Result := nil;
  SetLength(Result, Length(List));
  { start with the order as it is; the list itself is never moved }
  for I := 0 to High(Result) do
    Result[I] := I;
  case Algorithm of
    saBubble, saModifiedBubble:
      { pass I puts the right item into place I - 1 }
      for I := 1 to High(Result) do
      begin
        { The least of the rest rises to the front }
        Swapped := False;
        for J := High(Result) downto I do
          if Before(List[Result[J]], List[Result[J - 1]]) then
          begin
            Swap(J, J - 1);
            Swapped := True;
          end;
        { The modified sort stops when a pass finds all in order }
        if (Algorithm = saModifiedBubble) and not Swapped then
          Break;
      end;
    saSelection:
      for I := 0 to High(Result) - 1 do
      begin
        Least := I;
        for J := I + 1 to High(Result) do
          if Before(List[Result[J]], List[Result[Least]]) then
            Least := J;
        { one swap for each place, but it can carry an item past an equal one
          }
        Swap(I, Least);
      end;
    saInsertion:
      { the items before I are in order; each new one is moved forward to its
        place }
      for I := 1 to High(Result) do
      begin
        Item := Result[I];
        J := I;
        { only strictly before: equal items keep their order }
        while (J > 0) and Before(List[Item], List[Result[J - 1]]) do
        begin
          Result[J] := Result[J - 1];
          Dec(J);
        end;
        Result[J] := Item;
      end;
  end;
end;

class procedure TLists.Sort(var List: array of T; Before: TBefore;
  Algorithm: TSortAlgorithm; out Counts: TSortCounts);
var
  I, J, Least: Integer;
  Item: T;
  Swapped: Boolean;

  { every comparison goes through here, to be counted }
  function Less(const A, B: T): Boolean;
  begin
    Inc(Counts.Comparisons);
    Result := Before(A, B);
  end;

  procedure Swap(A, B: Integer);
  var
    Kept: T;
  begin
    Inc(Counts.Moves);
    Kept := List[A];
    List[A] := List[B];
    List[B] := Kept;
  end;

begin
  Counts := Default(TSortCounts);
  case Algorithm of
    saBubble, saModifiedBubble:
      { as in SortOrder, on the items themselves }
      for I := 1 to High(List) do
      begin
        Swapped := False;
        for J := High(List) downto I do
          if Less(List[J], List[J - 1]) then
          begin
            Swap(J, J - 1);
            Swapped := True;
          end;
        if (Algorithm = saModifiedBubble) and not Swapped then
          Break;
      end;
    saSelection:
      for I := 0 to High(List) - 1 do
      begin
        Least := I;
        for J := I + 1 to High(List) do
          if Less(List[J], List[Least]) then
            Least := J;
        { an item that is in place already costs no move }
        if Least <> I then
          Swap(I, Least);
      end;
    saInsertion:
      for I := 1 to High(List) do
      begin
        Item := List[I];
        J := I;
        while (J > 0) and Less(Item, List[J - 1]) do
        begin
          { make room by moving the larger ones one place back }
          List[J] := List[J - 1];
          Inc(Counts.Moves);
          Dec(J);
        end;
        List[J] := Item;
      end;
  end;
end;

class procedure TLists.Sort(var List: array of T; Before: TBefore;
  Algorithm: TSortAlgorithm);
var
  Counts: TSortCounts;
begin
  Sort(List, Before, Algorithm, Counts);
end;

class function TLists.Take(const List: array of T;
  const Positions: array of Integer): TList;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Positions));
  for I := 0 to High(Positions) do
  begin
    { a negative position does not count from the end, as it would in Python }
    if (Positions[I] < 0) or (Positions[I] > High(List)) then
      raise EPyIndexError.Create('list index out of range');
    Result[I] := List[Positions[I]];
  end;
end;

class function TLists.Find(const List: array of T; const Value: T;
  Start: Integer): Integer;
begin
  for Result := Start to High(List) do
    if List[Result] = Value then
      Exit;
  Result := -1;
end;

class function TLists.FindAll(const List: array of T;
  const Value: T): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  { each search goes on behind the last find }
  I := Find(List, Value);
  while I >= 0 do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := I;
    I := Find(List, Value, I + 1);
  end;
end;

class function TLists.Count(const List: array of T;
  const Value: T): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(List) do
    if List[I] = Value then
      Inc(Result);
end;

class function TLists.BinarySearch(const List: array of T; const Value: T;
  Before: TBefore): Integer;
var
  Left, Right: Integer;
begin
  { the item, if it is there, lies between Left and Right; the list has to be
    sorted by the same order }
  Left := 0;
  Right := High(List);
  while Left <= Right do
  begin
    { written like this the sum cannot overflow }
    Result := Left + (Right - Left) div 2;
    if Before(List[Result], Value) then
      Left := Result + 1
    else if Before(Value, List[Result]) then
      Right := Result - 1
    { neither is before the other: they are equal }
    else
      Exit;
  end;
  Result := -1;
end;

class function TLists.MinPosition(const List: array of T;
  Before: TBefore): Integer;
var
  I: Integer;
begin
  if Length(List) = 0 then
    raise EPyValueError.Create('min() iterable argument is empty');
  Result := 0;
  for I := 1 to High(List) do
    { strictly before, so the first of several equal ones wins, as in Python }
    if Before(List[I], List[Result]) then
      Result := I;
end;

class function TLists.MaxPosition(const List: array of T;
  Before: TBefore): Integer;
var
  I: Integer;
begin
  if Length(List) = 0 then
    raise EPyValueError.Create('max() iterable argument is empty');
  Result := 0;
  for I := 1 to High(List) do
    { the same here: only a larger one replaces the first }
    if Before(List[Result], List[I]) then
      Result := I;
end;

class function TLists.Merge(const A, B: array of T;
  Before: TBefore): TList;
var
  I, J, K: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A) + Length(B));
  I := 0;
  J := 0;
  for K := 0 to High(Result) do
    { on a tie the item of A goes first, so the order of equal items stays }
    if (J > High(B)) or ((I <= High(A)) and not Before(B[J], A[I])) then
    begin
      Result[K] := A[I];
      Inc(I);
    end
    else
    begin
      Result[K] := B[J];
      Inc(J);
    end;
end;

class function TLists.Reversed(const List: array of T): TList;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(List));
  for I := 0 to High(List) do
    Result[I] := List[High(List) - I];
end;

function IntBefore(const A, B: Integer): Boolean;
begin
  Result := A < B;
end;

function NumberBefore(const A, B: Double): Boolean;
begin
  Result := A < B;
end;

function TextBefore(const A, B: string): Boolean;
begin
  { by bytes, which for UTF-8 is the order of the code points, as in Python;
    capitals come before small letters }
  Result := CompareStr(A, B) < 0;
end;

{ ---- Whole numbers ---- }

function SumOfDigits(N: Int64): Integer;
begin
  Result := 0;
  while N <> 0 do
  begin
    { the remainder has the sign of N }
    Result := Result + Abs(Integer(N mod 10));
    N := N div 10;
  end;
end;

function CountDigits(N: Int64): Integer;
begin
  Result := 0;
  { repeat, because 0 has one digit too }
  repeat
    Inc(Result);
    N := N div 10;
  until N = 0;
end;

function ReverseNumber(N: Int64): Int64;
begin
  Result := 0;
  while N <> 0 do
  begin
    { checked before the multiplication; a little too strict at the very end
      of the range }
    if (Result > (High(Int64) - 9) div 10) or
      (Result < (Low(Int64) + 9) div 10) then
      raise EPyOverflowError.Create('the reversed number is too large');
    Result := Result * 10 + N mod 10;
    N := N div 10;
  end;
end;

function IsPalindromeNumber(N: Int64): Boolean;
var
  S: string;
begin
  S := IntToStr(N);
  { the minus sign has no partner at the end }
  Result := (N >= 0) and IsPalindrome(S);
end;

function RussianMultiply(A, B: Int64): Int64;
{ only the sign of A matters: B can be added as it is }
var
  Negative: Boolean;
begin
  Negative := A < 0;
  if Negative then
    A := -A;
  Result := 0;
  { A is halved and B doubled; the rows where A is odd add up to the product }
  while A > 0 do
  begin
    if Odd(A) then
      Result := Result + B;
    A := A div 2;
    { the last doubling is not needed and could overflow }
    if A > 0 then
      B := B + B;
  end;
  if Negative then
    Result := -Result;
end;

procedure CheckPositive(N: Int64);
begin
  if N < 1 then
    raise EPyValueError.Create('the number must be positive');
end;

function Divisors(N: Int64): TInt64Array;
var
  Large: TInt64Array;
  I: Int64;
  J: Integer;
begin
  CheckPositive(N);
  { Each divisor up to the square root has a partner beyond it }
  Result := nil;
  Large := nil;
  I := 1;
  { I * I <= N, without the product that could overflow }
  while I <= N div I do
  begin
    if N mod I = 0 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := I;
      { a square has its root only once }
      if I <> N div I then
      begin
        SetLength(Large, Length(Large) + 1);
        Large[High(Large)] := N div I;
      end;
    end;
    Inc(I);
  end;
  { the partners were found from the largest down, so backwards they rise }
  for J := High(Large) downto 0 do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Large[J];
  end;
end;

function CountDivisors(N: Int64): Integer;
begin
  Result := Length(Divisors(N));
end;

function IsPrime(N: Int64): Boolean;
var
  I: Int64;
begin
  { 2 and 3 are prime, and 1, 0 and negative numbers are not }
  if N < 4 then
    Exit(N > 1);
  if not Odd(N) then
    Exit(False);
  { only odd divisors remain, and none beyond the square root has to be tried
    }
  I := 3;
  while I <= N div I do
  begin
    if N mod I = 0 then
      Exit(False);
    Inc(I, 2);
  end;
  Result := True;
end;

function PrimesUpTo(N: Integer): TIntArray;
var
  Crossed: array of Boolean;
  I, Used: Integer;
  J: Int64;
begin
  Result := nil;
  if N < 2 then
    Exit;
  Crossed := nil;
  { as a sieve: a number that no smaller prime crossed out is prime }
  SetLength(Crossed, Int64(N) + 1);
  SetLength(Result, N);
  Used := 0;
  for I := 2 to N do
    if not Crossed[I] then
    begin
      Result[Used] := I;
      Inc(Used);
      { smaller multiples of I have a smaller factor and are crossed out
        already }
      J := Int64(I) * I;
      while J <= N do
      begin
        Crossed[J] := True;
        Inc(J, I);
      end;
    end;
  SetLength(Result, Used);
end;

procedure NumbersInSum(Limit: Int64; out Count, Sum: Int64);
begin
  Count := 0;
  Sum := 0;
  { the next number is Count + 1; compared like this the sum stays within
    Int64 }
  while Sum <= Limit - (Count + 1) do
  begin
    Inc(Count);
    Sum := Sum + Count;
  end;
end;

{ ---- Mathematics ---- }

function HeronSqrt(Y, Guess, Accuracy: Double; out Steps: Integer): Double;
var
  Next: Double;
begin
  if Y < 0 then
    raise EPyValueError.Create('math domain error');
  Steps := 0;
  { the root of 0 would divide by smaller and smaller guesses }
  if Y = 0 then
    Exit(0);
  if Guess <= 0 then
    raise EPyValueError.Create('the first guess must be positive');
  Result := Guess;
  while Abs(Result * Result - Y) > Accuracy do
  begin
    { the mean of the guess and Y / guess, one of which is too large and the
      other too small }
    Next := (Result + Y / Result) / 2;
    Inc(Steps);
    { After the first step the guesses only fall. When they no longer do,
      a Double can hold nothing better. }
    if (Next = Result) or ((Steps > 1) and (Next > Result)) then
      Break;
    Result := Next;
  end;
end;

function HeronSqrt(Y: Double; Accuracy: Double): Double;
var
  Steps: Integer;
begin
  Result := HeronSqrt(Y, 1, Accuracy, Steps);
end;

function LeibnizPi(Accuracy: Double): Double;
var
  Previous, Sign, Denominator: Double;
begin
  if Accuracy <= 0 then
    raise EPyValueError.Create('the accuracy must be positive');
  { 4 - 4/3 + 4/5 - 4/7 + ... }
  Result := 0;
  Sign := 1;
  Denominator := 1;
  repeat
    Previous := Result;
    Result := Result + Sign * 4 / Denominator;
    Sign := -Sign;
    Denominator := Denominator + 2;
  { the last term bounds the error; it takes about 2 / Accuracy steps }
  until Abs(Result - Previous) <= Accuracy;
end;

procedure NearestFraction(X: Double; MaxDenominator: Integer;
  out Numerator, Denominator: Int64);
var
  D: Integer;
  N: Int64;
  Error, Least: Double;
begin
  if MaxDenominator < 1 then
    raise EPyValueError.Create('max_denominator should be at least 1');
  { X as a whole number, the best fraction with the denominator 1 }
  Numerator := Round(X);
  Denominator := 1;
  Least := Abs(Numerator - X);
  for D := 2 to MaxDenominator do
  begin
    { the best numerator for this denominator }
    N := Round(X * D);
    Error := Abs(N / D - X);
    { strictly better, so the smallest denominator wins: 1/2 and not 2/4 }
    if Error < Least then
    begin
      Least := Error;
      Numerator := N;
      Denominator := D;
    end;
  end;
end;

function SolveLinear(A, B: Double; out X: Double): TRootKind;
begin
  X := 0;
  { A * X + B = 0 }
  if A <> 0 then
  begin
    X := -B / A;
    Result := rkOne;
  end
  else if B <> 0 then
    Result := rkNone
  { 0 = 0 holds for every X }
  else
    Result := rkAny;
end;

function SolveQuadratic(A, B, C: Double; out X1, X2: Double): TRootKind;
var
  D: Double;
begin
  X2 := 0;
  { without a square it is a linear equation, with one root at most }
  if A = 0 then
  begin
    Result := SolveLinear(B, C, X1);
    X2 := X1;
    Exit;
  end;
  { the discriminant decides how many real roots there are }
  D := B * B - 4 * A * C;
  if D > 0 then
  begin
    X1 := (-B + Sqrt(D)) / (2 * A);
    X2 := (-B - Sqrt(D)) / (2 * A);
    Result := rkTwo;
  end
  else if D = 0 then
  begin
    X1 := -B / (2 * A);
    X2 := X1;
    Result := rkDouble;
  end
  else
  begin
    { the roots are X1 + X2 * i and X1 - X2 * i }
    X1 := -B / (2 * A);
    X2 := Sqrt(-D) / Abs(2 * A);
    Result := rkComplex;
  end;
end;

function Distance(X1, Y1, X2, Y2: Double): Double;
begin
  Result := Sqrt(Sqr(X1 - X2) + Sqr(Y1 - Y2));
end;

function TriangleArea(A, B, C: Double): Double;
var
  S: Double;
begin
  { the longest side must be shorter than the other two together }
  if (A <= 0) or (B <= 0) or (C <= 0) or (A >= B + C) or (B >= A + C) or
    (C >= A + B) then
    raise EPyValueError.Create('the sides make no triangle');
  { Heron's formula, with half of the circumference }
  S := (A + B + C) / 2;
  Result := Sqrt(S * (S - A) * (S - B) * (S - C));
end;

{ ---- Ranges of values ---- }

procedure CheckRates(const Limits, Rates: array of Double);
var
  I: Integer;
begin
  { the last rate has no upper limit }
  if Length(Rates) <> Length(Limits) + 1 then
    raise EPyValueError.Create('there must be one rate more than limits');
  for I := 1 to High(Limits) do
    if Limits[I] <= Limits[I - 1] then
      raise EPyValueError.Create('the limits must rise');
end;

function RateFor(Amount: Double; const Limits,
  Rates: array of Double): Double;
var
  I: Integer;
begin
  CheckRates(Limits, Rates);
  I := 0;
  { an amount that is exactly the limit still has the lower rate }
  while (I < Length(Limits)) and (Amount > Limits[I]) do
    Inc(I);
  { one rate for the whole amount }
  Result := Rates[I];
end;

function ProgressiveCharge(Amount: Double; const Limits,
  Rates: array of Double): Double;
var
  I: Integer;
  Lower: Double;
begin
  CheckRates(Limits, Rates);
  Result := 0;
  Lower := 0;
  I := 0;
  while (I < Length(Limits)) and (Amount > Limits[I]) do
  begin
    { each part of the amount has the rate of its own range }
    Result := Result + (Limits[I] - Lower) * Rates[I];
    Lower := Limits[I];
    Inc(I);
  end;
  { what lies above the last limit that was passed }
  Result := Result + (Amount - Lower) * Rates[I];
end;

{ ---- Square tables ---- }

procedure CheckSquare(Count, Size: Integer);
begin
  if Count <> Size * Size then
    raise EPyValueError.Create('the table is not square');
end;

function MainDiagonalSum(const Table: array of Double;
  Size: Integer): Double;
var
  I: Integer;
begin
  CheckSquare(Length(Table), Size);
  Result := 0;
  for I := 0 to Size - 1 do
    { the table lies in one array, row after row }
    Result := Result + Table[I * Size + I];
end;

function AntidiagonalSum(const Table: array of Double;
  Size: Integer): Double;
var
  I: Integer;
begin
  CheckSquare(Length(Table), Size);
  Result := 0;
  for I := 0 to Size - 1 do
    { one row down is one column to the left }
    Result := Result + Table[I * Size + Size - 1 - I];
end;

{ ---- Text ---- }

const
  { the pairs such as 900 stand between the others, so that the largest that
    fits is always right }
  cRomanValues: array[0..12] of Integer = (1000, 900, 500, 400, 100, 90,
    50, 40, 10, 9, 5, 4, 1);
  cRomanSigns: array[0..12] of string = ('M', 'CM', 'D', 'CD', 'C', 'XC',
    'L', 'XL', 'X', 'IX', 'V', 'IV', 'I');

function IntToRoman(N: Integer): string;
var
  I: Integer;
begin
  { 4000 would need a sign with a line above }
  if (N < 1) or (N > 3999) then
    raise EPyValueError.Create('Number not recognized');
  Result := '';
  for I := 0 to High(cRomanValues) do
    while N >= cRomanValues[I] do
    begin
      Result := Result + cRomanSigns[I];
      N := N - cRomanValues[I];
    end;
end;

function RomanToInt(const S: string): Integer;
var
  I, Position: Integer;
begin
  Result := 0;
  Position := 1;
  for I := 0 to High(cRomanValues) do
    { stops a long row of M early }
    while (Result < 4000) and
      (Copy(S, Position, Length(cRomanSigns[I])) = cRomanSigns[I]) do
    begin
      Result := Result + cRomanValues[I];
      Position := Position + Length(cRomanSigns[I]);
    end;
  { Only the usual way to write a number is right: not IIII or IC }
  if (Result < 1) or (Result > 3999) or (IntToRoman(Result) <> S) then
    raise EPyValueError.Create('Roman numeral not recognized');
end;

function IsPalindrome(const Text: string): Boolean;
var
  Letters: UnicodeString;
  Clean: UnicodeString;
  C: UnicodeChar;
  I: Integer;
begin
  Letters := UnicodeLowerCase(UTF8Decode(Text));
  Clean := '';
  { only letters and digits count, not spaces and signs; everything beyond
    ASCII stays }
  for C in Letters do
    if (C >= #128) or (Char(Ord(C)) in ['a'..'z', '0'..'9']) then
      Clean := Clean + C;
  { compare from both ends towards the middle }
  for I := 1 to Length(Clean) div 2 do
    if Clean[I] <> Clean[Length(Clean) + 1 - I] then
      Exit(False);
  Result := True;
end;

function CountLetters(const Text, Letters: string): TIntArray;
var
  C: Char;
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Letters));
  { each letter is compared with all that are asked for, without regard to
    case }
  for C in Text do
    for I := 1 to Length(Letters) do
      if UpCase(C) = UpCase(Letters[I]) then
        Inc(Result[I - 1]);
end;

function ElapsedText(Seconds: Int64): string;
const
  cNames: array[0..3] of string = ('day', 'hour', 'minute', 'second');
  cSizes: array[0..3] of Integer = (86400, 3600, 60, 1);
var
  Parts: array of string;
  I: Integer;
  N: Int64;
begin
  if Seconds < 0 then
    raise EPyValueError.Create('the time must not be negative');
  Parts := nil;
  for I := 0 to 3 do
  begin
    { how often the unit fits, and what is left for the smaller ones }
    N := Seconds div cSizes[I];
    Seconds := Seconds mod cSizes[I];
    { parts of 0 are left out, but 0 seconds has to say something }
    if (N = 0) and ((I < 3) or (Parts <> nil)) then
      Continue;
    SetLength(Parts, Length(Parts) + 1);
    Parts[High(Parts)] := IntToStr(N) + ' ' + cNames[I];
    if N <> 1 then
      Parts[High(Parts)] := Parts[High(Parts)] + 's';
  end;
  Result := Parts[0];
  { a comma between the parts and the word and before the last }
  for I := 1 to High(Parts) do
    if I = High(Parts) then
      Result := Result + ' and ' + Parts[I]
    else
      Result := Result + ', ' + Parts[I];
end;

end.
