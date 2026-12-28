unit IterUtils;

{ IterUtils - Free Pascal port of Python's itertools module.

  Translated from CPython Modules/_itertoolsmodule.c (3.12 branch,
  SHA 40533a4; the iterators from v3.12.13), per the Python_to_Pascal doctrine: translate the source
  as closely as possible; documented behaviour fills gaps. See
  NOTICE.md for attribution and the change summary (PSF-2.0; full
  license text in LICENSE-PSF.txt).

  The unit has two forms of the module.

  TIterTools<T> (2026-12-23) works on elements of any type T - strings,
  objects, records, numbers - and is lazy, as itertools is: each function
  returns an iterator that asks its input for an element only when it
  needs one, in the order CPython asks. The iterators are translated from
  their C types. Adaptations:
    - An iterator is an IPyIterator<T>, a counted interface: MoveNext is
      next(), for ... in runs over it, ToArray is list(). An iterator of
      one's own descends from TPyIterator<T> and gives GetNext. Iter()
      makes one of an array.
    - Tuples are arrays of T, so product, zip_longest and chain take
      inputs of one element type, and starmap returns T.
    - Functions are given as plain functions or as methods. accumulate
      without a function is TSumTools<T>, for types that have +.
    - None as an argument is IterNone, or an overload without the
      argument; count is CountInt (an EPyOverflowError past Int64) and
      CountFloat; groupby is in TGroupByTools<T, K>, K the type of the
      keys. A key of a record type needs a function to compare it.
    - Errors are the exceptions of PyErrors. An iterator that Python
      would give next() from inside its own next() is not guarded, but
      for tee. No pickling or copying of iterators.
    - The caller owns elements that are objects.

  The older routines, on Doubles - v0.1 scope / adaptations:
    - Eager evaluation over Double arrays replaces Python's lazy
      iterators: count/cycle/repeat take an explicit take-count N,
      chain/product/etc materialise their full output. Element order
      and values match CPython at every position.
    - zip_longest's fillvalue is a Double (0.0 in the no-fill
      overload) where Python uses None.
    - dropwhile/takewhile require a non-nil predicate function
      (filterfalse accepts nil = truthiness, as filterfalse(None)).
    - starmap applies its binary function to the first two elements
      of each item.
    - Errors map to EIterError with CPython 3.12 message strings.
    - groupby compares keys by value; CPython's identity shortcut
      (the same NaN object twice is one group) has no Double
      equivalent, so a NaN key always starts a new group.
    - BatchedStrict is batched(strict=True) from CPython 3.13, an
      addition beyond the 3.12 API.

  Layers: the routines on Doubles are portable core; the iterators use
  generics and interfaces (FPC only).
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic arrays (TDoubleArray) -> caller buffers + count
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Math, Generics.Defaults, PyTypes, PyErrors;

type
  EIterError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TDoubleArrays = array of TDoubleArray;
  TUnaryFunc = function(const X: Double): Boolean;
  TBinaryFunc = function(const A, B: Double): Double;
  TKeyFunc = function(const X: Double): Double;

  TGroup = record
    Key: Double;
    Items: TDoubleArray;
  end;
  TGroupArray = array of TGroup;

procedure CountN(Start, Step: Double; N: Integer;
  out Result: TDoubleArray);
procedure CycleN(const A: array of Double; N: Integer;
  out Result: TDoubleArray);
procedure RepeatValue(X: Double; Times: Integer;
  out Result: TDoubleArray);

procedure Accumulate(const A: array of Double;
  out Result: TDoubleArray);
procedure AccumulateInitial(const A: array of Double;
  Initial: Double; out Result: TDoubleArray);
procedure AccumulateFunc(const A: array of Double; Func: TBinaryFunc;
  out Result: TDoubleArray);
procedure AccumulateFuncInitial(const A: array of Double;
  Func: TBinaryFunc; Initial: Double; out Result: TDoubleArray);

procedure Chain2(const A, B: array of Double;
  out Result: TDoubleArray);
procedure ChainAll(const Inputs: array of TDoubleArray;
  out Result: TDoubleArray);

procedure Combinations(const A: array of Double; R: Integer;
  out Result: TDoubleArrays);
procedure CombinationsWithReplacement(const A: array of Double;
  R: Integer; out Result: TDoubleArrays);
procedure Permutations(const A: array of Double;
  out Result: TDoubleArrays);
procedure Permutations(const A: array of Double; R: Integer;
  out Result: TDoubleArrays);
procedure Product(const Inputs: array of TDoubleArray;
  out Result: TDoubleArrays);

procedure Compress(const Data, Selectors: array of Double;
  out Result: TDoubleArray);
procedure DropWhile(Pred: TUnaryFunc; const A: array of Double;
  out Result: TDoubleArray);
procedure TakeWhile(Pred: TUnaryFunc; const A: array of Double;
  out Result: TDoubleArray);
procedure FilterFalse(Pred: TUnaryFunc; const A: array of Double;
  out Result: TDoubleArray);

procedure GroupBy(const A: array of Double; KeyFunc: TKeyFunc;
  out Groups: TGroupArray);
procedure GroupBy(const A: array of Double; out Groups: TGroupArray);

procedure Islice(const A: array of Double; Stop: Integer;
  out Result: TDoubleArray);
procedure IsliceRange(const A: array of Double;
  Start, Stop, Step: Integer; out Result: TDoubleArray);

procedure Starmap(Func: TBinaryFunc;
  const Pairs: array of TDoubleArray; out Result: TDoubleArray);
procedure Tee(const A: array of Double; N: Integer;
  out Copies: TDoubleArrays);
procedure ZipLongest2(const A, B: array of Double; Fill: Double;
  out Result: TDoubleArrays);
procedure ZipLongest2(const A, B: array of Double;
  out Result: TDoubleArrays);
procedure ZipLongestAll(const Inputs: array of TDoubleArray;
  Fill: Double; out Result: TDoubleArrays);
procedure Pairwise(const A: array of Double;
  out Result: TDoubleArrays);
procedure Batched(const A: array of Double; N: Integer;
  out Result: TDoubleArrays);
procedure BatchedStrict(const A: array of Double; N: Integer;
  out Result: TDoubleArrays);

{ ---- iterators over any type (see the header) ---- }

const
  { None as an argument of Islice }
  IterNone = Low(Int64);

type
  { a Python iterator: MoveNext is next(), False for StopIteration }
  generic IPyIterator<T> = interface
    function MoveNext: Boolean;
    function GetCurrent: T;
    function GetEnumerator: specialize IPyIterator<T>;
    { list(iterator): what is left of it }
    function ToArray: specialize TArray<T>;
    property Current: T read GetCurrent;
  end;

  { the base of the iterators: a descendant gives GetNext }
  generic TPyIterator<T> = class(TInterfacedObject,
    specialize IPyIterator<T>)
  private
    FCurrent: T;
  protected
    function GetNext(out Value: T): Boolean; virtual; abstract;
  public
    function MoveNext: Boolean;
    function GetCurrent: T;
    function GetEnumerator: specialize IPyIterator<T>;
    function ToArray: specialize TArray<T>;
  end;

  { iter() of an array, of which it holds a copy }
  generic TArrayIterator<T> = class(specialize TPyIterator<T>)
  private
    FItems: specialize TArray<T>;
    FIndex: SizeInt;
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(const Items: array of T);
  end;

  { count(start, step) }
  TCountInt = class(specialize TPyIterator<Int64>)
  private
    FCount, FStep: Int64;
    FOverflow: Boolean;
  protected
    function GetNext(out Value: Int64): Boolean; override;
  public
    constructor Create(Start, Step: Int64);
  end;

  TCountFloat = class(specialize TPyIterator<Double>)
  private
    FCount, FStep: Double;
  protected
    function GetNext(out Value: Double): Boolean; override;
  public
    constructor Create(Start, Step: Double);
  end;

  generic TCycleIter<T> = class(specialize TPyIterator<T>)
  private
    FIt: specialize IPyIterator<T>;
    FSaved: specialize TArray<T>;
    FCount, FIndex: SizeInt;
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(const It: specialize IPyIterator<T>);
  end;

  generic TRepeatIter<T> = class(specialize TPyIterator<T>)
  private
    FElement: T;
    FCount: Int64;      { -1: without end }
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(const Element: T; Times: Int64);
  end;

  { a function of the caller, plain or a method }
  generic TIterBinary<T> = record
    Func: function(const A, B: T): T;
    Method: function(const A, B: T): T of object;
  end;
  generic TIterPredicate<T> = record
    Func: function(const X: T): Boolean;
    Method: function(const X: T): Boolean of object;
  end;
  generic TIterEqual<T> = function(const A, B: T): Boolean;

  { A = B and A < B for a type without functions of its own: strings and
    numbers by value, objects by their method Equals (they have no
    order). Raises EPyTypeError for a
    record, an array and other types that Free Pascal cannot compare by
    value. }
  generic TIterDefault<T> = class
    class function Equal(const A, B: T): Boolean; static;
    { below 0 for A < B, over 0 for A > B; strings by their bytes }
    class function Compare(const A, B: T): Integer; static;
    { bool(X): not 0, '', False or nil }
    class function Truth(const X: T): Boolean; static;
  end;

  generic TAccumulateIter<T> = class(specialize TPyIterator<T>)
  private
    FIt: specialize IPyIterator<T>;
    FBinOp: specialize TIterBinary<T>;
    FTotal: T;
    FHasInitial, FHasTotal: Boolean;
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(const It: specialize IPyIterator<T>;
      const BinOp: specialize TIterBinary<T>);
    constructor CreateInitial(const It: specialize IPyIterator<T>;
      const BinOp: specialize TIterBinary<T>; const Initial: T);
  end;

  generic TChainIter<T> = class(specialize TPyIterator<T>)
  private
    FSource: specialize IPyIterator<specialize IPyIterator<T>>;
    FActive: specialize IPyIterator<T>;
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(
      const Source: specialize IPyIterator<specialize IPyIterator<T>>);
  end;

  generic TCompressIter<T> = class(specialize TPyIterator<T>)
  private
    FData: specialize IPyIterator<T>;
    FSelectors: specialize IPyIterator<Boolean>;
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(const Data: specialize IPyIterator<T>;
      const Selectors: specialize IPyIterator<Boolean>);
  end;

  TIterPredKind = (ipkDropWhile, ipkTakeWhile, ipkFilterFalse);

  { dropwhile, takewhile and filterfalse }
  generic TPredicateIter<T> = class(specialize TPyIterator<T>)
  private
    FKind: TIterPredKind;
    FPred: specialize TIterPredicate<T>;
    FIt: specialize IPyIterator<T>;
    FFlag: Boolean;     { start of dropwhile, stop of takewhile }
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(Kind: TIterPredKind;
      const Pred: specialize TIterPredicate<T>;
      const It: specialize IPyIterator<T>);
  end;

  generic TIsliceIter<T> = class(specialize TPyIterator<T>)
  private
    FIt: specialize IPyIterator<T>;
    FNext, FStop, FStep, FCnt: Int64;
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(const It: specialize IPyIterator<T>;
      Start, Stop, Step: Int64);
  end;

  TIterCombKind = (ickCombinations, ickWithReplacement, ickPermutations);

  { combinations, combinations_with_replacement and permutations }
  generic TCombinatoricIter<T> = class(
    specialize TPyIterator<specialize TArray<T>>)
  private
    FKind: TIterCombKind;
    FPool: specialize TArray<T>;
    FIndices, FCycles: array of Int64;
    FR: Int64;
    FStarted, FStopped: Boolean;
    function Advance: Boolean;
  protected
    function GetNext(out Value: specialize TArray<T>): Boolean; override;
  public
    constructor Create(Kind: TIterCombKind;
      const Pool: specialize TArray<T>; R: Int64);
  end;

  generic TProductIter<T> = class(
    specialize TPyIterator<specialize TArray<T>>)
  public type
    TIter = specialize IPyIterator<T>;
  private
    FPools: array of specialize TArray<T>;
    FIndices: array of SizeInt;
    FResult: specialize TArray<T>;
    FStarted, FStopped: Boolean;
  protected
    function GetNext(out Value: specialize TArray<T>): Boolean; override;
  public
    constructor Create(
      const Iterables: array of TIter; Times: Int64);
  end;

  generic TPairwiseIter<T> = class(
    specialize TPyIterator<specialize TArray<T>>)
  private
    FIt: specialize IPyIterator<T>;
    FOld: T;
    FHasOld: Boolean;
  protected
    function GetNext(out Value: specialize TArray<T>): Boolean; override;
  public
    constructor Create(const It: specialize IPyIterator<T>);
  end;

  generic TBatchedIter<T> = class(
    specialize TPyIterator<specialize TArray<T>>)
  private
    FIt: specialize IPyIterator<T>;
    FN: Int64;
  protected
    function GetNext(out Value: specialize TArray<T>): Boolean; override;
  public
    constructor Create(const It: specialize IPyIterator<T>; N: Int64);
  end;

  generic TZipLongestIter<T> = class(
    specialize TPyIterator<specialize TArray<T>>)
  public type
    TIter = specialize IPyIterator<T>;
  private
    FIts: array of specialize IPyIterator<T>;
    FNumActive: SizeInt;
    FFill: T;
  protected
    function GetNext(out Value: specialize TArray<T>): Boolean; override;
  public
    constructor Create(const Its: array of TIter;
      const Fill: T);
  end;

  generic TStarmapIter<T> = class(specialize TPyIterator<T>)
  public type
    TStarFunc = function(const Args: array of T): T;
    TStarMethod = function(const Args: array of T): T of object;
  private
    FFunc: TStarFunc;
    FMethod: TStarMethod;
    FIt: specialize IPyIterator<specialize TArray<T>>;
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(Func: TStarFunc; Method: TStarMethod;
      const It: specialize IPyIterator<specialize TArray<T>>);
  end;

  { the shared, linked store of the iterators of one tee, counted by the
    iterators and cells that point to it }
  generic TTeeData<T> = class
  public const
    LINKCELLS = 57;
  public
    RefCount: Integer;
    It: specialize IPyIterator<T>;
    NumRead: Integer;
    Running: Boolean;
    Values: array[0..LINKCELLS - 1] of T;
    NextLink: specialize TTeeData<T>;
    constructor Create(const AIt: specialize IPyIterator<T>);
    { Self and the cells after it that nothing else points to }
    procedure Release;
    function JumpLink: specialize TTeeData<T>;
    function GetItem(I: Integer; out Value: T): Boolean;
  end;

  generic TTeeIter<T> = class(specialize TPyIterator<T>)
  public type
    TData = specialize TTeeData<T>;
  private
    FData: TData;
    FIndex: Integer;
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(AData: TData);
    destructor Destroy; override;
  end;

  { what groupby yields: the key and the iterator of its group, which is
    empty once the groupby has moved on }
  generic TIterGroup<T, K> = record
    Key: K;
    Group: specialize IPyIterator<T>;
  end;

  { what a groupby and the iterators of its groups share. It is apart from
    the groupby, whose Current holds a group, so that no two of them hold
    each other. }
  generic TGroupByState<T, K> = class(TInterfacedObject)
  public type
    TKeyFunc = function(const X: T): K;
    TKeyMethod = function(const X: T): K of object;
  private
    FIt: specialize IPyIterator<T>;
    FKeyFunc: TKeyFunc;
    FKeyMethod: TKeyMethod;
    FEqual: specialize TIterEqual<K>;
    FCurrKey, FTgtKey: K;
    FCurrValue: T;
    FHasCurrKey, FHasTgtKey, FHasCurrValue: Boolean;
    FCurrGrouper: TObject;
    function Step: Boolean;
    { groupby.__next__ up to the making of the group's iterator }
    function NextGroup: Boolean;
    { _grouper.__next__ }
    function GrouperNext(Grouper: TObject; const TgtKey: K;
      out Value: T): Boolean;
  public
    constructor Create(const It: specialize IPyIterator<T>;
      KeyFunc: TKeyFunc; KeyMethod: TKeyMethod;
      Equal: specialize TIterEqual<K>);
  end;

  generic TGrouperIter<T, K> = class(specialize TPyIterator<T>)
  public type
    TState = specialize TGroupByState<T, K>;
  private
    FState: TState;
    FStateRef: IUnknown;       { keeps FState }
    FTgtKey: K;
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(State: TState; const TgtKey: K);
  end;

  generic TGroupByIter<T, K> = class(
    specialize TPyIterator<specialize TIterGroup<T, K>>)
  public type
    TState = specialize TGroupByState<T, K>;
    TGroup = specialize TIterGroup<T, K>;
  private
    FState: TState;
    FStateRef: IUnknown;
  protected
    function GetNext(out Value: TGroup): Boolean; override;
  public
    constructor Create(State: TState);
  end;

  { itertools for elements of type T, such as

      type
        TStrTools = specialize TIterTools<string>;
      ...
      for S in TStrTools.Chain([A, B]) do }
  generic TIterTools<T> = class
  public type
    IIter = specialize IPyIterator<T>;
    TRow = specialize TArray<T>;
    IRowIter = specialize IPyIterator<TRow>;
    IIterIter = specialize IPyIterator<specialize IPyIterator<T>>;
    TIters = array of specialize IPyIterator<T>;
    TBinary = function(const A, B: T): T;
    TBinaryMethod = function(const A, B: T): T of object;
    TPredicate = function(const X: T): Boolean;
    TPredicateMethod = function(const X: T): Boolean of object;
    TStarFunc = function(const Args: array of T): T;
    TStarMethod = function(const Args: array of T): T of object;
  private
    class function Pool(const It: IIter): TRow; static;
    class function Combinatoric(Kind: TIterCombKind; const It: IIter;
      R: Int64): IRowIter; static;
    class function MakeIslice(const It: IIter; Start, Stop,
      Step: Int64): IIter; static;
  public
    { iter() of an array }
    class function Iter(const Items: array of T): IIter; static;

    class function Cycle(const It: IIter): IIter; static;
    class function RepeatValue(const Element: T): IIter; static; overload;
    class function RepeatValue(const Element: T; Times: Int64): IIter;
      static; overload;

    { accumulate with a function; TSumTools has the one without }
    class function Accumulate(const It: IIter; Func: TBinary): IIter;
      static; overload;
    class function Accumulate(const It: IIter; Func: TBinaryMethod): IIter;
      static; overload;
    class function Accumulate(const It: IIter; Func: TBinary;
      const Initial: T): IIter; static; overload;
    class function Accumulate(const It: IIter; Func: TBinaryMethod;
      const Initial: T): IIter; static; overload;

    class function Batched(const It: IIter; N: Int64): IRowIter; static;
    class function Chain(const Its: array of IIter): IIter; static;
    class function ChainFromIterable(const Its: IIterIter): IIter; static;
    class function Combinations(const It: IIter; R: Int64): IRowIter;
      static;
    class function CombinationsWithReplacement(const It: IIter;
      R: Int64): IRowIter; static;
    class function Permutations(const It: IIter; R: Int64 = IterNone):
      IRowIter; static;
    { product(*Its, repeat=Times) }
    class function Product(const Its: array of IIter; Times: Int64 = 1):
      IRowIter; static;

    class function Compress(const Data: IIter;
      const Selectors: specialize IPyIterator<Boolean>): IIter; static;
      overload;
    class function Compress(const Data: IIter;
      const Selectors: array of Boolean): IIter; static; overload;
    class function DropWhile(Pred: TPredicate; const It: IIter): IIter;
      static; overload;
    class function DropWhile(Pred: TPredicateMethod;
      const It: IIter): IIter; static; overload;
    class function TakeWhile(Pred: TPredicate; const It: IIter): IIter;
      static; overload;
    class function TakeWhile(Pred: TPredicateMethod;
      const It: IIter): IIter; static; overload;
    class function FilterFalse(Pred: TPredicate; const It: IIter): IIter;
      static; overload;
    class function FilterFalse(Pred: TPredicateMethod;
      const It: IIter): IIter; static; overload;
    { filterfalse(None, It): the elements that are false, which are 0, '',
      False and nil }
    class function FilterFalse(const It: IIter): IIter; static; overload;

    { islice(it, stop) and islice(it, start, stop[, step]), with IterNone
      for None }
    class function Islice(const It: IIter; Stop: Int64): IIter; static;
      overload;
    class function Islice(const It: IIter; Start, Stop: Int64;
      Step: Int64 = IterNone): IIter; static; overload;

    class function Pairwise(const It: IIter): IRowIter; static;
    class function Starmap(Func: TStarFunc; const It: IRowIter): IIter;
      static; overload;
    class function Starmap(Func: TStarMethod; const It: IRowIter): IIter;
      static; overload;
    class function Tee(const It: IIter; N: Integer = 2): TIters; static;
    class function ZipLongest(const Its: array of IIter;
      const FillValue: T): IRowIter; static;
  end;

  { accumulate(It) and accumulate(It, initial=...), whose function is the
    addition. T is a type with the operator +: numbers, strings, and
    records that have one of their own }
  generic TSumTools<T> = class
  private
    class function Add(const A, B: T): T; static;
  public
    class function Accumulate(const It: specialize IPyIterator<T>):
      specialize IPyIterator<T>; static; overload;
    class function Accumulate(const It: specialize IPyIterator<T>;
      const Initial: T): specialize IPyIterator<T>; static; overload;
  end;

  { groupby for elements of type T and keys of type K }
  generic TGroupByTools<T, K> = class
  public type
    TGroup = specialize TIterGroup<T, K>;
    IGroupIter = specialize IPyIterator<specialize TIterGroup<T, K>>;
    TKeyFunc = function(const X: T): K;
    TKeyMethod = function(const X: T): K of object;
    TEqual = specialize TIterEqual<K>;
  public
    { Equal compares two keys; it may be nil unless K is a record }
    class function GroupBy(const It: specialize IPyIterator<T>;
      Key: TKeyFunc; Equal: TEqual = nil): IGroupIter; static; overload;
    class function GroupBy(const It: specialize IPyIterator<T>;
      Key: TKeyMethod; Equal: TEqual = nil): IGroupIter; static; overload;
  end;

  TStrSumTools = specialize TSumTools<string>;
  TIntSumTools = specialize TSumTools<Int64>;
  TFloatSumTools = specialize TSumTools<Double>;

  TStrIterTools = specialize TIterTools<string>;
  TIntIterTools = specialize TIterTools<Int64>;
  TFloatIterTools = specialize TIterTools<Double>;
  TObjIterTools = specialize TIterTools<TObject>;

{ count(start, step) for int and for float }
function CountInt(Start: Int64 = 0; Step: Int64 = 1):
  specialize IPyIterator<Int64>;
function CountFloat(Start: Double; Step: Double = 1):
  specialize IPyIterator<Double>;

implementation

uses
  MathX;

// ---- Infinite iterators (eager, take-count) -----------------------------

procedure CountN(Start, Step: Double; N: Integer;
  out Result: TDoubleArray);
var
  I: Integer;
  Cnt: Double;
begin
  Result := nil;
  if N <= 0 then
    Exit;
  SetLength(Result, N);
  { count_next (slow mode): return cnt, then cnt = cnt + step, so
    floats accumulate by repeated addition }
  Cnt := Start;
  for I := 0 to N - 1 do
  begin
    Result[I] := Cnt;
    Cnt := Cnt + Step;
  end;
end;

procedure CycleN(const A: array of Double; N: Integer;
  out Result: TDoubleArray);
var
  I: Integer;
begin
  Result := nil;
  if (Length(A) = 0) or (N <= 0) then
    Exit;
  SetLength(Result, N);
  for I := 0 to N - 1 do
    { begin again when the end is reached }
    Result[I] := A[I mod Length(A)];
end;

procedure RepeatValue(X: Double; Times: Integer;
  out Result: TDoubleArray);
var
  I: Integer;
begin
  Result := nil;
  if Times <= 0 then
    Exit;
  SetLength(Result, Times);
  for I := 0 to Times - 1 do
    Result[I] := X;
end;

// ---- Accumulate ------------------------------------------------------------

procedure AccumulateCore(const A: array of Double; Func: TBinaryFunc;
  HasFunc: Boolean; HasInitial: Boolean; Initial: Double;
  out Result: TDoubleArray);
var
  I: Integer;
  Acc: Double;
begin
  Result := nil;
  if HasInitial then
  begin
    { the start value counts as one more result }
    SetLength(Result, Length(A) + 1);
    Result[0] := Initial;
    Acc := Initial;
    for I := 0 to High(A) do
    begin
      if HasFunc then
        Acc := Func(Acc, A[I])
      { without a function it is a running sum }
      else
        Acc := Acc + A[I];
      Result[I + 1] := Acc;
    end;
  end
  else
  begin
    if Length(A) = 0 then
      Exit;
    SetLength(Result, Length(A));
    { the first item is the first result }
    Result[0] := A[0];
    Acc := A[0];
    for I := 1 to High(A) do
    begin
      if HasFunc then
        Acc := Func(Acc, A[I])
      else
        Acc := Acc + A[I];
      Result[I] := Acc;
    end;
  end;
end;

procedure Accumulate(const A: array of Double;
  out Result: TDoubleArray);
begin
  AccumulateCore(A, nil, False, False, 0.0, Result);
end;

procedure AccumulateInitial(const A: array of Double;
  Initial: Double; out Result: TDoubleArray);
begin
  AccumulateCore(A, nil, False, True, Initial, Result);
end;

procedure AccumulateFunc(const A: array of Double; Func: TBinaryFunc;
  out Result: TDoubleArray);
begin
  if not Assigned(Func) then
    raise EIterError.Create('accumulate func must not be nil');
  AccumulateCore(A, Func, True, False, 0.0, Result);
end;

procedure AccumulateFuncInitial(const A: array of Double;
  Func: TBinaryFunc; Initial: Double; out Result: TDoubleArray);
begin
  if not Assigned(Func) then
    raise EIterError.Create('accumulate func must not be nil');
  AccumulateCore(A, Func, True, True, Initial, Result);
end;

// ---- Chain -------------------------------------------------------------------

procedure ChainAll(const Inputs: array of TDoubleArray;
  out Result: TDoubleArray);
var
  I, J, Total: Integer;
begin
  Result := nil;
  Total := 0;
  for I := 0 to High(Inputs) do
    Inc(Total, Length(Inputs[I]));
  { all space at once, then copy the parts in one go }
  SetLength(Result, Total);
  J := 0;
  for I := 0 to High(Inputs) do
  begin
    if Length(Inputs[I]) > 0 then
      Move(Inputs[I][0], Result[J], Length(Inputs[I]) * SizeOf(Double));
    Inc(J, Length(Inputs[I]));
  end;
end;

procedure Chain2(const A, B: array of Double;
  out Result: TDoubleArray);
var
  Inputs: array of TDoubleArray = nil;
begin
  SetLength(Inputs, 2);
  SetLength(Inputs[0], Length(A));
  if Length(A) > 0 then
    Move(A[0], Inputs[0][0], Length(A) * SizeOf(Double));
  SetLength(Inputs[1], Length(B));
  if Length(B) > 0 then
    Move(B[0], Inputs[1][0], Length(B) * SizeOf(Double));
  ChainAll(Inputs, Result);
end;

// ---- Combinations / permutations (index DFS, lexicographic) -----------------

procedure Combinations(const A: array of Double; R: Integer;
  out Result: TDoubleArrays);
var
  Idx: array of Integer = nil;
  I: Integer;

  procedure Emit;
  var
    K: Integer;
  begin
    SetLength(Result, Length(Result) + 1);
    SetLength(Result[High(Result)], R);
    for K := 0 to R - 1 do
      Result[High(Result)][K] := A[Idx[K]];
  end;

  procedure Gen(Start, Depth: Integer);
  var
    K: Integer;
  begin
    if Depth = R then
    begin
      Emit;
      Exit;
    end;
    { leave enough items for the places that are still to fill }
    for K := Start to Length(A) - (R - Depth) do
    begin
      Idx[Depth] := K;
      { the next item comes from further on, so the order stays }
      Gen(K + 1, Depth + 1);
    end;
  end;

begin
  Result := nil;
  if R < 0 then
    raise EIterError.Create('r must be non-negative');
  { there is one way to choose nothing }
  if R = 0 then
  begin
    SetLength(Result, 1);
    { an empty row }
    Result[0] := nil;
    Exit;
  end;
  { not enough items }
  if R > Length(A) then
    Exit;
  SetLength(Idx, R);
  for I := 0 to R - 1 do
    Idx[I] := I;
  Gen(0, 0);
end;

procedure CombinationsWithReplacement(const A: array of Double;
  R: Integer; out Result: TDoubleArrays);
var
  Idx: array of Integer = nil;

  procedure Emit;
  var
    K: Integer;
  begin
    SetLength(Result, Length(Result) + 1);
    SetLength(Result[High(Result)], R);
    for K := 0 to R - 1 do
      Result[High(Result)][K] := A[Idx[K]];
  end;

  procedure Gen(Start, Depth: Integer);
  var
    K: Integer;
  begin
    if Depth = R then
    begin
      Emit;
      Exit;
    end;
    for K := Start to Length(A) - 1 do
    begin
      Idx[Depth] := K;
      { the same item may come again }
      Gen(K, Depth + 1);
    end;
  end;

begin
  Result := nil;
  if R < 0 then
    raise EIterError.Create('r must be non-negative');
  if R = 0 then
  begin
    SetLength(Result, 1);
    Result[0] := nil;
    Exit;
  end;
  if Length(A) = 0 then
    Exit;
  SetLength(Idx, R);
  Gen(0, 0);
end;

procedure Permutations(const A: array of Double; R: Integer;
  out Result: TDoubleArrays);
var
  Idx: array of Integer = nil;
  Used: array of Boolean = nil;

  procedure Emit;
  var
    K: Integer;
  begin
    SetLength(Result, Length(Result) + 1);
    SetLength(Result[High(Result)], R);
    for K := 0 to R - 1 do
      Result[High(Result)][K] := A[Idx[K]];
  end;

  procedure Gen(Depth: Integer);
  var
    K: Integer;
  begin
    if Depth = R then
    begin
      Emit;
      Exit;
    end;
    for K := 0 to Length(A) - 1 do
      { each item only once in a row }
      if not Used[K] then
      begin
        Used[K] := True;
        Idx[Depth] := K;
        Gen(Depth + 1);
        { give it back for the other rows }
        Used[K] := False;
      end;
  end;

var
  I: Integer;
begin
  Result := nil;
  if R < 0 then
    raise EIterError.Create('r must be non-negative');
  if R = 0 then
  begin
    SetLength(Result, 1);
    Result[0] := nil;
    Exit;
  end;
  if R > Length(A) then
    Exit;
  SetLength(Idx, R);
  SetLength(Used, Length(A));
  for I := 0 to High(Used) do
    Used[I] := False;
  Gen(0);
end;

procedure Permutations(const A: array of Double;
  out Result: TDoubleArrays);
begin
  Permutations(A, Length(A), Result);
end;

// ---- Product ----------------------------------------------------------------

procedure Product(const Inputs: array of TDoubleArray;
  out Result: TDoubleArrays);
var
  Idx: array of Integer = nil;
  I, J: Integer;
  Total: Integer;
  Empty: Boolean;
begin
  Result := nil;
  if Length(Inputs) = 0 then
  begin
    SetLength(Result, 1);
    Result[0] := nil;
    Exit;
  end;
  Empty := False;
  Total := 1;
  for I := 0 to High(Inputs) do
  begin
    { one empty input makes the whole product empty }
    if Length(Inputs[I]) = 0 then
      Empty := True;
    Total := Total * Length(Inputs[I]);
  end;
  if Empty then
    Exit;
  SetLength(Idx, Length(Inputs));
  for I := 0 to High(Idx) do
    Idx[I] := 0;
  SetLength(Result, Total);
  for I := 0 to Total - 1 do
  begin
    SetLength(Result[I], Length(Inputs));
    for J := 0 to High(Inputs) do
      Result[I][J] := Inputs[J][Idx[J]];
    { increment odometer, rightmost fastest }
    for J := High(Idx) downto 0 do
    begin
      Inc(Idx[J]);
      if Idx[J] < Length(Inputs[J]) then
        { no carry, so the rest stays }
        Break;
      { back to the first item, and go on with the input to the left }
      Idx[J] := 0;
    end;
  end;
end;

// ---- Compress / predicates ---------------------------------------------------

procedure Compress(const Data, Selectors: array of Double;
  out Result: TDoubleArray);
var
  I, N: Integer;
begin
  Result := nil;
  N := Length(Data);
  { the shorter one decides }
  if Length(Selectors) < N then
    N := Length(Selectors);
  for I := 0 to N - 1 do
    { NaN counts as true in Python }
    if MathX.IsNaN(Selectors[I]) or (Selectors[I] <> 0.0) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Data[I];
    end;
end;

procedure DropWhile(Pred: TUnaryFunc; const A: array of Double;
  out Result: TDoubleArray);
var
  I: Integer;
  Dropping: Boolean;
begin
  if not Assigned(Pred) then
    raise EIterError.Create('dropwhile predicate must not be nil');
  Result := nil;
  Dropping := True;
  for I := 0 to High(A) do
  begin
    { only the first items are tested, later ones always stay }
    if Dropping and Pred(A[I]) then
      Continue;
    Dropping := False;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := A[I];
  end;
end;

procedure TakeWhile(Pred: TUnaryFunc; const A: array of Double;
  out Result: TDoubleArray);
var
  I: Integer;
begin
  if not Assigned(Pred) then
    raise EIterError.Create('takewhile predicate must not be nil');
  Result := nil;
  for I := 0 to High(A) do
  begin
    { the first miss ends it all }
    if not Pred(A[I]) then
      Exit;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := A[I];
  end;
end;

procedure FilterFalse(Pred: TUnaryFunc; const A: array of Double;
  out Result: TDoubleArray);
var
  I: Integer;
  Keep: Boolean;
begin
  Result := nil;
  for I := 0 to High(A) do
  begin
    if Assigned(Pred) then
      Keep := not Pred(A[I])
    else
      { without a function, keep what counts as false }
      Keep := (not MathX.IsNaN(A[I])) and (A[I] = 0.0);
    if Keep then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := A[I];
    end;
  end;
end;

// ---- GroupBy -------------------------------------------------------------------

procedure GroupBy(const A: array of Double; KeyFunc: TKeyFunc;
  out Groups: TGroupArray);
var
  I: Integer;
  K, PrevKey: Double;
  NewGroup: Boolean;
begin
  Groups := nil;
  PrevKey := 0.0;
  for I := 0 to High(A) do
  begin
    if Assigned(KeyFunc) then
      K := KeyFunc(A[I])
    else
      K := A[I];
    if Length(Groups) = 0 then
      NewGroup := True
    { NaN is not equal to itself, so it begins a new group each time }
    else if MathX.IsNaN(K) or MathX.IsNaN(PrevKey) then
      NewGroup := True
    else
      NewGroup := K <> PrevKey;
    { a new key, so begin a new group }
    if NewGroup then
    begin
      SetLength(Groups, Length(Groups) + 1);
      Groups[High(Groups)].Key := K;
      Groups[High(Groups)].Items := nil;
    end;
    SetLength(Groups[High(Groups)].Items,
      Length(Groups[High(Groups)].Items) + 1);
    Groups[High(Groups)].Items[High(Groups[High(Groups)].Items)] :=
      A[I];
    PrevKey := K;
  end;
end;

procedure GroupBy(const A: array of Double; out Groups: TGroupArray);
begin
  GroupBy(A, nil, Groups);
end;

// ---- Islice ----------------------------------------------------------------------

{ islice_new argument checks, in CPython's order: a stop of -1
  (PyNumber_AsSsize_t's error value) gets the "Stop argument"
  message; other negative indices get the "Indices" message }
procedure CheckIsliceIndices(Start, Stop, Step: Integer);
begin
  if Stop = -1 then
    raise EIterError.Create(
      'Stop argument for islice() must be None or an integer: 0 <= x <= sys.maxsize.');
  if (Start < 0) or (Stop < -1) then
    raise EIterError.Create(
      'Indices for islice() must be None or an integer: 0 <= x <= sys.maxsize.');
  if Step < 1 then
    raise EIterError.Create(
      'Step for islice() must be a positive integer or None.');
end;

procedure IsliceRange(const A: array of Double;
  Start, Stop, Step: Integer; out Result: TDoubleArray);
var
  I: Integer;
begin
  CheckIsliceIndices(Start, Stop, Step);
  Result := nil;
  I := Start;
  while I < Stop do
  begin
    { there may be fewer items than asked for }
    if I > High(A) then
      Exit;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := A[I];
    Inc(I, Step);
  end;
end;

procedure Islice(const A: array of Double; Stop: Integer;
  out Result: TDoubleArray);
begin
  IsliceRange(A, 0, Stop, 1, Result);
end;

// ---- Starmap / tee / zip_longest / pairwise / batched ----------------------------

procedure Starmap(Func: TBinaryFunc;
  const Pairs: array of TDoubleArray; out Result: TDoubleArray);
var
  I: Integer;
begin
  if not Assigned(Func) then
    raise EIterError.Create('starmap func must not be nil');
  Result := nil;
  SetLength(Result, Length(Pairs));
  for I := 0 to High(Pairs) do
  begin
    if Length(Pairs[I]) < 2 then
      raise EIterError.Create(
        'starmap requires at least 2 elements per item');
    Result[I] := Func(Pairs[I][0], Pairs[I][1]);
  end;
end;

procedure Tee(const A: array of Double; N: Integer;
  out Copies: TDoubleArrays);
var
  I, J: Integer;
begin
  Copies := nil;
  if N < 0 then
    raise EIterError.Create('n must be >= 0');
  { each copy has an array of its own }
  SetLength(Copies, N);
  for I := 0 to N - 1 do
  begin
    SetLength(Copies[I], Length(A));
    for J := 0 to High(A) do
      Copies[I][J] := A[J];
  end;
end;

procedure ZipLongestAll(const Inputs: array of TDoubleArray;
  Fill: Double; out Result: TDoubleArrays);
var
  I, J, MaxLen: Integer;
begin
  Result := nil;
  MaxLen := 0;
  for I := 0 to High(Inputs) do
    { the longest input tells the number of rows }
    if Length(Inputs[I]) > MaxLen then
      MaxLen := Length(Inputs[I]);
  if MaxLen = 0 then
    Exit;
  SetLength(Result, MaxLen);
  for I := 0 to MaxLen - 1 do
  begin
    SetLength(Result[I], Length(Inputs));
    for J := 0 to High(Inputs) do
      if I <= High(Inputs[J]) then
        Result[I][J] := Inputs[J][I]
      { this input is at its end already }
      else
        Result[I][J] := Fill;
  end;
end;

procedure ZipLongest2(const A, B: array of Double; Fill: Double;
  out Result: TDoubleArrays);
var
  Inputs: array of TDoubleArray = nil;
begin
  SetLength(Inputs, 2);
  SetLength(Inputs[0], Length(A));
  if Length(A) > 0 then
    Move(A[0], Inputs[0][0], Length(A) * SizeOf(Double));
  SetLength(Inputs[1], Length(B));
  if Length(B) > 0 then
    Move(B[0], Inputs[1][0], Length(B) * SizeOf(Double));
  ZipLongestAll(Inputs, Fill, Result);
end;

procedure ZipLongest2(const A, B: array of Double;
  out Result: TDoubleArrays);
begin
  ZipLongest2(A, B, 0.0, Result);
end;

procedure Pairwise(const A: array of Double;
  out Result: TDoubleArrays);
var
  I: Integer;
begin
  Result := nil;
  { one item alone makes no pair }
  if Length(A) < 2 then
    Exit;
  SetLength(Result, Length(A) - 1);
  for I := 0 to Length(A) - 2 do
  begin
    SetLength(Result[I], 2);
    Result[I][0] := A[I];
    Result[I][1] := A[I + 1];
  end;
end;

procedure BatchedCore(const A: array of Double; N: Integer;
  Strict: Boolean; out Result: TDoubleArrays);
var
  I, J, Start: Integer;
begin
  Result := nil;
  if N < 1 then
    raise EIterError.Create('n must be at least one');
  Start := 0;
  while Start < Length(A) do
  begin
    SetLength(Result, Length(Result) + 1);
    SetLength(Result[High(Result)], 0);
    for J := 0 to N - 1 do
    begin
      { the last batch may be shorter }
      if Start + J > High(A) then
      begin
        if Strict then
          raise EIterError.Create('batched(): incomplete batch');
        Break;
      end;
      SetLength(Result[High(Result)], Length(Result[High(Result)]) + 1);
      Result[High(Result)][High(Result[High(Result)])] := A[Start + J];
    end;
    Inc(Start, N);
  end;
  { strict with exact fit is fine; empty input yields no batches }
end;

procedure Batched(const A: array of Double; N: Integer;
  out Result: TDoubleArrays);
begin
  BatchedCore(A, N, False, Result);
end;

procedure BatchedStrict(const A: array of Double; N: Integer;
  out Result: TDoubleArrays);
begin
  BatchedCore(A, N, True, Result);
end;

{ ---- iterators over any type ---- }

class function TIterDefault.Equal(const A, B: T): Boolean;
begin
  { kinds that can be compared without help }
  if not (GetTypeKind(T) in [tkInteger, tkChar, tkEnumeration, tkFloat,
    tkSet, tkClass, tkWChar, tkSString, tkLString, tkAString, tkWString,
    tkUString, tkInterface, tkBool, tkInt64, tkQWord, tkPointer,
    tkClassRef, tkUChar]) then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create('this type needs a function that compares it');
  { the comparer of the library may see two NaN as equal }
  if (TypeInfo(T) = TypeInfo(Double)) and
    (IsNan(PDouble(@A)^) or IsNan(PDouble(@B)^)) then
    Result := False
  else if (GetTypeKind(T) = tkClass) and (PPointer(@A)^ <> nil) then
    { __eq__: the object itself, unless its class overrides Equals }
    Result := TObject(PPointer(@A)^).Equals(TObject(PPointer(@B)^))
  else
    Result := specialize TEqualityComparer<T>.Default.Equals(A, B);
end;

class function TIterDefault.Truth(const X: T): Boolean;
begin
  Result := not Equal(X, Default(T));
end;

class function TIterDefault.Compare(const A, B: T): Integer;
begin
  if not (GetTypeKind(T) in [tkInteger, tkChar, tkEnumeration, tkFloat,
    tkWChar, tkSString, tkLString, tkAString, tkWString, tkUString, tkBool,
    tkInt64, tkQWord, tkUChar]) then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create('this type needs a function that orders it');
  if (TypeInfo(T) = TypeInfo(Double)) and
    (IsNan(PDouble(@A)^) or IsNan(PDouble(@B)^)) then
    Result := 1     { a NaN is not less than anything, nor anything
                      less than it }
  else if GetTypeKind(T) = tkAString then
    { by bytes, which is the order of the letters in UTF-8 }
    Result := CompareStr(PAnsiString(@A)^, PAnsiString(@B)^)
  else
    Result := specialize TComparer<T>.Default.Compare(A, B);
end;

function TPyIterator.MoveNext: Boolean;
begin
  Result := GetNext(FCurrent);
end;

function TPyIterator.GetCurrent: T;
begin
  Result := FCurrent;
end;

function TPyIterator.GetEnumerator: specialize IPyIterator<T>;
begin
  Result := Self;
end;

function TPyIterator.ToArray: specialize TArray<T>;
var
  Count: SizeInt;
  Value: T;
begin
  Result := nil;
  Count := 0;
  while GetNext(Value) do
  begin
    { grow in big steps }
    if Count = Length(Result) then
      SetLength(Result, Count * 2 + 4);
    Result[Count] := Value;
    Inc(Count);
  end;
  SetLength(Result, Count);
end;

constructor TArrayIterator.Create(const Items: array of T);
var
  I: SizeInt;
begin
  inherited Create;
  { a copy, as the caller may change the array }
  SetLength(FItems, Length(Items));
  for I := 0 to High(Items) do
    FItems[I] := Items[I];
end;

function TArrayIterator.GetNext(out Value: T): Boolean;
begin
  Result := FIndex < Length(FItems);
  if Result then
  begin
    Value := FItems[FIndex];
    Inc(FIndex);
  end
  else
    Value := Default(T);
end;

constructor TCountInt.Create(Start, Step: Int64);
begin
  inherited Create;
  FCount := Start;
  FStep := Step;
end;

function TCountInt.GetNext(out Value: Int64): Boolean;
begin
  { the last number has been given already }
  if FOverflow then
    { DOWNPORT: raise -> error code }
    raise EPyOverflowError.Create('count is outside the range of Int64');
  Value := FCount;
  { the next step would leave the range }
  if ((FStep > 0) and (FCount > High(Int64) - FStep)) or
    ((FStep < 0) and (FCount < Low(Int64) - FStep)) then
    FOverflow := True
  else
    Inc(FCount, FStep);
  Result := True;
end;

constructor TCountFloat.Create(Start, Step: Double);
begin
  inherited Create;
  FCount := Start;
  FStep := Step;
end;

function TCountFloat.GetNext(out Value: Double): Boolean;
begin
  Value := FCount;
  FCount := FCount + FStep;
  Result := True;
end;

function CountInt(Start, Step: Int64): specialize IPyIterator<Int64>;
begin
  Result := TCountInt.Create(Start, Step);
end;

function CountFloat(Start, Step: Double): specialize IPyIterator<Double>;
begin
  Result := TCountFloat.Create(Start, Step);
end;

constructor TCycleIter.Create(const It: specialize IPyIterator<T>);
begin
  inherited Create;
  FIt := It;
end;

function TCycleIter.GetNext(out Value: T): Boolean;
begin
  Value := Default(T);
  if FIt <> nil then
  begin
    if FIt.MoveNext then
    begin
      Value := FIt.Current;
      { keep each item, since the source runs only once }
      if FCount = Length(FSaved) then
        SetLength(FSaved, FCount * 2 + 4);
      FSaved[FCount] := Value;
      Inc(FCount);
      Exit(True);
    end;
    { the source is used up, so let go of it }
    FIt := nil;
  end;
  { the source was empty }
  if FCount = 0 then
    Exit(False);
  Value := FSaved[FIndex];
  Inc(FIndex);
  if FIndex >= FCount then
    FIndex := 0;
  Result := True;
end;

constructor TRepeatIter.Create(const Element: T; Times: Int64);
begin
  inherited Create;
  FElement := Element;
  FCount := Times;
end;

function TRepeatIter.GetNext(out Value: T): Boolean;
begin
  Value := Default(T);
  if FCount = 0 then
    Exit(False);
  { a negative count means for ever }
  if FCount > 0 then
    Dec(FCount);
  Value := FElement;
  Result := True;
end;

constructor TAccumulateIter.Create(const It: specialize IPyIterator<T>;
  const BinOp: specialize TIterBinary<T>);
begin
  inherited Create;
  FIt := It;
  FBinOp := BinOp;
end;

constructor TAccumulateIter.CreateInitial(
  const It: specialize IPyIterator<T>;
  const BinOp: specialize TIterBinary<T>; const Initial: T);
begin
  { the start value comes out first and alone }
  Create(It, BinOp);
  FTotal := Initial;
  FHasInitial := True;
end;

function TAccumulateIter.GetNext(out Value: T): Boolean;
begin
  Value := Default(T);
  if FHasInitial then
    FHasInitial := False
  else
  begin
    if not FIt.MoveNext then
      Exit(False);
    { the first item begins the sum }
    if not FHasTotal then
      FTotal := FIt.Current
    else if Assigned(FBinOp.Method) then
      FTotal := FBinOp.Method(FTotal, FIt.Current)
    else
      FTotal := FBinOp.Func(FTotal, FIt.Current);
  end;
  FHasTotal := True;
  Value := FTotal;
  Result := True;
end;

constructor TChainIter.Create(
  const Source: specialize IPyIterator<specialize IPyIterator<T>>);
begin
  inherited Create;
  FSource := Source;
end;

function TChainIter.GetNext(out Value: T): Boolean;
begin
  Value := Default(T);
  while FSource <> nil do
  begin
    { take the next iterator from the source }
    if FActive = nil then
    begin
      if not FSource.MoveNext then
      begin
        FSource := nil;
        Exit(False);
      end;
      FActive := FSource.Current;
    end;
    if FActive.MoveNext then
    begin
      Value := FActive.Current;
      Exit(True);
    end;
    { this one is used up }
    FActive := nil;
  end;
  Result := False;
end;

constructor TCompressIter.Create(const Data: specialize IPyIterator<T>;
  const Selectors: specialize IPyIterator<Boolean>);
begin
  inherited Create;
  FData := Data;
  FSelectors := Selectors;
end;

function TCompressIter.GetNext(out Value: T): Boolean;
begin
  Value := Default(T);
  repeat
    if not FData.MoveNext then
      Exit(False);
    if not FSelectors.MoveNext then
      Exit(False);
  { both go on together until the selector is true }
  until FSelectors.Current;
  Value := FData.Current;
  Result := True;
end;

constructor TPredicateIter.Create(Kind: TIterPredKind;
  const Pred: specialize TIterPredicate<T>;
  const It: specialize IPyIterator<T>);
begin
  inherited Create;
  FKind := Kind;
  FPred := Pred;
  FIt := It;
end;

function TPredicateIter.GetNext(out Value: T): Boolean;
var
  Good: Boolean;
begin
  Value := Default(T);
  { it has met its end before }
  if (FKind = ipkTakeWhile) and FFlag then
    Exit(False);
  while FIt.MoveNext do
  begin
    Value := FIt.Current;
    { the first good item has come, so no more tests }
    if (FKind = ipkDropWhile) and FFlag then
      Exit(True);
    if Assigned(FPred.Method) then
      Good := FPred.Method(Value)
    else
      Good := FPred.Func(Value);
    case FKind of
      ipkDropWhile:
        if not Good then
        begin
          FFlag := True;
          Exit(True);
        end;
      ipkTakeWhile:
        begin
          if Good then
            Exit(True);
          FFlag := True;
          Value := Default(T);
          Exit(False);
        end;
      ipkFilterFalse:
        if not Good then
          Exit(True);
    end;
  end;
  Value := Default(T);
  Result := False;
end;

constructor TIsliceIter.Create(const It: specialize IPyIterator<T>;
  Start, Stop, Step: Int64);
begin
  inherited Create;
  FIt := It;
  FNext := Start;
  FStop := Stop;
  FStep := Step;
end;

function TIsliceIter.GetNext(out Value: T): Boolean;
begin
  Value := Default(T);
  if FIt = nil then
    Exit(False);
  { pass over the items between }
  while FCnt < FNext do
  begin
    if not FIt.MoveNext then
    begin
      FIt := nil;
      Exit(False);
    end;
    Inc(FCnt);
  end;
  { -1 means no stop }
  if ((FStop <> -1) and (FCnt >= FStop)) or not FIt.MoveNext then
  begin
    FIt := nil;
    Exit(False);
  end;
  Value := FIt.Current;
  Inc(FCnt);
  { the step would go past the stop, or past Int64 }
  if (FNext > High(Int64) - FStep) or
    ((FStop <> -1) and (FNext + FStep > FStop)) then
    FNext := FStop
  else
    Inc(FNext, FStep);
  Result := True;
end;

constructor TCombinatoricIter.Create(Kind: TIterCombKind;
  const Pool: specialize TArray<T>; R: Int64);
var
  I, N: Int64;
begin
  inherited Create;
  FKind := Kind;
  FPool := Pool;
  FR := R;
  N := Length(Pool);
  case Kind of
    ickCombinations:
      begin
        { more places than items }
        FStopped := R > N;
        if not FStopped then
        begin
          SetLength(FIndices, R);
          { the first row takes the first items }
          for I := 0 to R - 1 do
            FIndices[I] := I;
        end;
      end;
    ickWithReplacement:
      begin
        { nothing to repeat }
        FStopped := (N = 0) and (R > 0);
        if not FStopped then
          SetLength(FIndices, R);
      end;
    ickPermutations:
      begin
        FStopped := R > N;
        if not FStopped then
        begin
          SetLength(FIndices, N);
          for I := 0 to N - 1 do
            FIndices[I] := I;
          SetLength(FCycles, R);
          for I := 0 to R - 1 do
            { so many items can still stand in this place }
            FCycles[I] := N - I;
        end;
      end;
  end;
end;

function TCombinatoricIter.Advance: Boolean;
var
  I, J, N, Index: Int64;
begin
  N := Length(FPool);
  I := FR - 1;
  case FKind of
    ickCombinations:
      begin
        { from the right, find a place that can still go up }
        while (I >= 0) and (FIndices[I] = I + N - FR) do
          Dec(I);
        if I < 0 then
          Exit(False);
        Inc(FIndices[I]);
        { the places after it follow directly }
        for J := I + 1 to FR - 1 do
          FIndices[J] := FIndices[J - 1] + 1;
      end;
    ickWithReplacement:
      begin
        while (I >= 0) and (FIndices[I] = N - 1) do
          Dec(I);
        if I < 0 then
          Exit(False);
        Index := FIndices[I] + 1;
        { the places after it get the same item }
        for J := I to FR - 1 do
          FIndices[J] := Index;
      end;
    ickPermutations:
      begin
        if N = 0 then
          Exit(False);
        while I >= 0 do
        begin
          Dec(FCycles[I]);
          Index := FIndices[I];
          { all items have been here, so put them back in order }
          if FCycles[I] = 0 then
          begin
            for J := I to N - 2 do
              FIndices[J] := FIndices[J + 1];
            FIndices[N - 1] := Index;
            FCycles[I] := N - I;
          end
          else
          begin
            { swap in the next item from the rest }
            J := N - FCycles[I];
            FIndices[I] := FIndices[J];
            FIndices[J] := Index;
            Break;
          end;
          Dec(I);
        end;
        if I < 0 then
          Exit(False);
      end;
  end;
  Result := True;
end;

function TCombinatoricIter.GetNext(
  out Value: specialize TArray<T>): Boolean;
var
  I: Int64;
begin
  Value := nil;
  if FStopped then
    Exit(False);
  { the first row is ready already }
  if not FStarted then
    FStarted := True
  else if not Advance then
  begin
    FStopped := True;
    Exit(False);
  end;
  SetLength(Value, FR);
  { from numbers to items }
  for I := 0 to FR - 1 do
    Value[I] := FPool[FIndices[I]];
  Result := True;
end;

constructor TProductIter.Create(
  const Iterables: array of TIter; Times: Int64);
var
  I, N: SizeInt;
begin
  inherited Create;
  N := Length(Iterables);
  if Times = 0 then
    N := 0;
  SetLength(FPools, N * Times);
  SetLength(FIndices, N * Times);
  for I := 0 to High(FPools) do
    if I < N then
      FPools[I] := Iterables[I].ToArray
    else
      { the later rounds use the same lists }
      FPools[I] := FPools[I - N];
end;

function TProductIter.GetNext(out Value: specialize TArray<T>): Boolean;
var
  I: SizeInt;
begin
  Value := nil;
  if FStopped then
    Exit(False);
  if not FStarted then
  begin
    FStarted := True;
    SetLength(FResult, Length(FPools));
    for I := 0 to High(FPools) do
    begin
      { one empty list makes the whole product empty }
      if Length(FPools[I]) = 0 then
      begin
        FStopped := True;
        Exit(False);
      end;
      FResult[I] := FPools[I][0];
    end;
  end
  else
  begin
    I := High(FPools);
    while I >= 0 do
    begin
      { the last list moves fastest }
      Inc(FIndices[I]);
      if FIndices[I] = Length(FPools[I]) then
      begin
        FIndices[I] := 0;
        FResult[I] := FPools[I][0];
      end
      else
      begin
        FResult[I] := FPools[I][FIndices[I]];
        Break;
      end;
      Dec(I);
    end;
    { all lists are at their start again }
    if I < 0 then
    begin
      FStopped := True;
      Exit(False);
    end;
  end;
  { a copy, as FResult is changed at the next call }
  Value := Copy(FResult);
  Result := True;
end;

constructor TPairwiseIter.Create(const It: specialize IPyIterator<T>);
begin
  inherited Create;
  FIt := It;
end;

function TPairwiseIter.GetNext(out Value: specialize TArray<T>): Boolean;
var
  New: T;
begin
  Value := nil;
  if FIt = nil then
    Exit(False);
  if not FHasOld then
  { the first pair needs two items }
  begin
    if not FIt.MoveNext then
    begin
      FIt := nil;
      Exit(False);
    end;
    FOld := FIt.Current;
    FHasOld := True;
  end;
  if not FIt.MoveNext then
  begin
    FIt := nil;
    FOld := Default(T);
    Exit(False);
  end;
  New := FIt.Current;
  SetLength(Value, 2);
  Value[0] := FOld;
  Value[1] := New;
  { the second item is the first one of the next pair }
  FOld := New;
  Result := True;
end;

constructor TBatchedIter.Create(const It: specialize IPyIterator<T>;
  N: Int64);
begin
  inherited Create;
  FIt := It;
  FN := N;
end;

function TBatchedIter.GetNext(out Value: specialize TArray<T>): Boolean;
var
  I: Int64;
begin
  Value := nil;
  if FIt = nil then
    Exit(False);
  I := 0;
  while (I < FN) and FIt.MoveNext do
  begin
    { grow slowly, as N can be far bigger than the source }
    if I = Length(Value) then
      if I < FN div 2 then
        SetLength(Value, I * 2 + 1)
      else
        SetLength(Value, FN);
    Value[I] := FIt.Current;
    Inc(I);
  end;
  { the last batch can be shorter }
  SetLength(Value, I);
  if I = 0 then
    FIt := nil;
  Result := I > 0;
end;

constructor TZipLongestIter.Create(
  const Its: array of TIter; const Fill: T);
var
  I: SizeInt;
begin
  inherited Create;
  SetLength(FIts, Length(Its));
  for I := 0 to High(Its) do
    FIts[I] := Its[I];
  FNumActive := Length(Its);
  FFill := Fill;
end;

function TZipLongestIter.GetNext(
  out Value: specialize TArray<T>): Boolean;
var
  I: SizeInt;
begin
  Value := nil;
  if (Length(FIts) = 0) or (FNumActive = 0) then
    Exit(False);
  SetLength(Value, Length(FIts));
  for I := 0 to High(FIts) do
    { this one has ended before }
    if FIts[I] = nil then
      Value[I] := FFill
    else if FIts[I].MoveNext then
      Value[I] := FIts[I].Current
    else
    begin
      Dec(FNumActive);
      { the last one has ended, so the row does not count }
      if FNumActive = 0 then
      begin
        Value := nil;
        Exit(False);
      end;
      Value[I] := FFill;
      FIts[I] := nil;
    end;
  Result := True;
end;

constructor TStarmapIter.Create(Func: TStarFunc; Method: TStarMethod;
  const It: specialize IPyIterator<specialize TArray<T>>);
begin
  inherited Create;
  FFunc := Func;
  FMethod := Method;
  FIt := It;
end;

function TStarmapIter.GetNext(out Value: T): Boolean;
begin
  Value := Default(T);
  if not FIt.MoveNext then
    Exit(False);
  if Assigned(FMethod) then
    Value := FMethod(FIt.Current)
  else
    Value := FFunc(FIt.Current);
  Result := True;
end;

constructor TTeeData.Create(const AIt: specialize IPyIterator<T>);
begin
  inherited Create;
  RefCount := 1;
  It := AIt;
end;

procedure TTeeData.Release;
var
  Data, Next: specialize TTeeData<T>;
begin
  { a loop, as in teedataobject_safe_decref: a long chain must not
    recurse }
  Data := Self;
  while Data <> nil do
  begin
    Dec(Data.RefCount);
    { others still use it, and all that follows }
    if Data.RefCount > 0 then
      Exit;
    Next := Data.NextLink;
    Data.Free;
    Data := Next;
  end;
end;

function TTeeData.JumpLink: specialize TTeeData<T>;
begin
  { made by the first copy that gets here }
  if NextLink = nil then
    NextLink := specialize TTeeData<T>.Create(It);
  Inc(NextLink.RefCount);
  Result := NextLink;
end;

function TTeeData.GetItem(I: Integer; out Value: T): Boolean;
begin
  Value := Default(T);
  { nobody has read this item so far }
  if I >= NumRead then
  begin
    { the source calls this very object while it is asked }
    if Running then
      { DOWNPORT: raise -> error code }
      raise EPyRuntimeError.Create('cannot re-enter the tee iterator');
    Running := True;
    try
      Result := It.MoveNext;
    finally
      Running := False;
    end;
    if not Result then
      Exit;
    Values[I] := It.Current;
    Inc(NumRead);
  end;
  Value := Values[I];
  Result := True;
end;

constructor TTeeIter.Create(AData: TData);
begin
  inherited Create;
  Inc(AData.RefCount);
  FData := AData;
end;

destructor TTeeIter.Destroy;
begin
  if FData <> nil then
    FData.Release;
  inherited Destroy;
end;

function TTeeIter.GetNext(out Value: T): Boolean;
var
  Link: TData;
begin
  { this block is used up, go on to the next one }
  if FIndex >= FData.LINKCELLS then
  begin
    Link := FData.JumpLink;
    { the last copy to leave a block frees it }
    FData.Release;
    FData := Link;
    FIndex := 0;
  end;
  Result := FData.GetItem(FIndex, Value);
  if Result then
    Inc(FIndex);
end;

constructor TGroupByState.Create(const It: specialize IPyIterator<T>;
  KeyFunc: TKeyFunc; KeyMethod: TKeyMethod;
  Equal: specialize TIterEqual<K>);
begin
  inherited Create;
  FIt := It;
  FKeyFunc := KeyFunc;
  FKeyMethod := KeyMethod;
  FEqual := Equal;
end;

function TGroupByState.Step: Boolean;
var
  NewValue: T;
begin
  { one more item from the source, with its key }
  if not FIt.MoveNext then
    Exit(False);
  NewValue := FIt.Current;
  if Assigned(FKeyMethod) then
    FCurrKey := FKeyMethod(NewValue)
  else
    FCurrKey := FKeyFunc(NewValue);
  FCurrValue := NewValue;
  FHasCurrKey := True;
  FHasCurrValue := True;
  Result := True;
end;

function TGroupByState.NextGroup: Boolean;
begin
  { the group before is no longer valid }
  FCurrGrouper := nil;
  { skip to next iteration group }
  repeat
    if FHasCurrKey then
      { a key that differs begins a new group }
      if not FHasTgtKey or not FEqual(FTgtKey, FCurrKey) then
        Break;
    if not Step then
      Exit(False);
  until False;
  FTgtKey := FCurrKey;
  FHasTgtKey := True;
  Result := True;
end;

function TGroupByState.GrouperNext(Grouper: TObject; const TgtKey: K;
  out Value: T): Boolean;
begin
  Value := Default(T);
  { another group has begun since }
  if FCurrGrouper <> Grouper then
    Exit(False);
  { the item may have been read by NextGroup }
  if not FHasCurrValue then
    if not Step then
      Exit(False);
  if not FEqual(TgtKey, FCurrKey) then
    Exit(False);
  Value := FCurrValue;
  { taken, so the next call reads another one }
  FCurrValue := Default(T);
  FHasCurrValue := False;
  FHasCurrKey := False;
  Result := True;
end;

constructor TGrouperIter.Create(State: TState; const TgtKey: K);
begin
  inherited Create;
  FState := State;
  FStateRef := State;
  FTgtKey := TgtKey;
end;

function TGrouperIter.GetNext(out Value: T): Boolean;
begin
  Result := FState.GrouperNext(Self, FTgtKey, Value);
end;

constructor TGroupByIter.Create(State: TState);
begin
  inherited Create;
  FState := State;
  FStateRef := State;
end;

function TGroupByIter.GetNext(out Value: TGroup): Boolean;
var
  Grouper: specialize TGrouperIter<T, K>;
begin
  Value := Default(TGroup);
  Result := FState.NextGroup;
  if not Result then
    Exit;
  Grouper := specialize TGrouperIter<T, K>.Create(FState, FState.FTgtKey);
  { only this group may read from now on }
  FState.FCurrGrouper := Grouper;
  Value.Key := FState.FCurrKey;
  Value.Group := Grouper;
end;

class function TIterTools.Pool(const It: IIter): TRow;
begin
  Result := It.ToArray;
end;

class function TIterTools.Combinatoric(Kind: TIterCombKind;
  const It: IIter; R: Int64): IRowIter;
var
  Items: TRow;
begin
  Items := Pool(It);
  { without a length, all items are used }
  if (Kind = ickPermutations) and (R = IterNone) then
    R := Length(Items);
  if R < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('r must be non-negative');
  Result := specialize TCombinatoricIter<T>.Create(Kind, Items, R);
end;

class function TIterTools.Iter(const Items: array of T): IIter;
begin
  Result := specialize TArrayIterator<T>.Create(Items);
end;

class function TIterTools.Cycle(const It: IIter): IIter;
begin
  Result := specialize TCycleIter<T>.Create(It);
end;

class function TIterTools.RepeatValue(const Element: T): IIter;
begin
  { -1 stands for no end }
  Result := specialize TRepeatIter<T>.Create(Element, -1);
end;

class function TIterTools.RepeatValue(const Element: T;
  Times: Int64): IIter;
begin
  if Times < 0 then
    Times := 0;
  Result := specialize TRepeatIter<T>.Create(Element, Times);
end;

class function TIterTools.Accumulate(const It: IIter;
  Func: TBinary): IIter;
var
  F: specialize TIterBinary<T>;
begin
  F.Func := Func;
  F.Method := nil;
  Result := specialize TAccumulateIter<T>.Create(It, F);
end;

class function TIterTools.Accumulate(const It: IIter;
  Func: TBinaryMethod): IIter;
var
  F: specialize TIterBinary<T>;
begin
  F.Func := nil;
  F.Method := Func;
  Result := specialize TAccumulateIter<T>.Create(It, F);
end;

class function TIterTools.Accumulate(const It: IIter; Func: TBinary;
  const Initial: T): IIter;
var
  F: specialize TIterBinary<T>;
begin
  F.Func := Func;
  F.Method := nil;
  Result := specialize TAccumulateIter<T>.CreateInitial(It, F, Initial);
end;

class function TIterTools.Accumulate(const It: IIter;
  Func: TBinaryMethod; const Initial: T): IIter;
var
  F: specialize TIterBinary<T>;
begin
  F.Func := nil;
  F.Method := Func;
  Result := specialize TAccumulateIter<T>.CreateInitial(It, F, Initial);
end;

class function TIterTools.Batched(const It: IIter; N: Int64): IRowIter;
begin
  if N < 1 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('n must be at least one');
  Result := specialize TBatchedIter<T>.Create(It, N);
end;

class function TIterTools.Chain(const Its: array of IIter): IIter;
var
  Source: IIterIter;
begin
  Source := specialize TArrayIterator<IIter>.Create(Its);
  Result := specialize TChainIter<T>.Create(Source);
end;

class function TIterTools.ChainFromIterable(const Its: IIterIter): IIter;
begin
  Result := specialize TChainIter<T>.Create(Its);
end;

class function TIterTools.Combinations(const It: IIter;
  R: Int64): IRowIter;
begin
  Result := Combinatoric(ickCombinations, It, R);
end;

class function TIterTools.CombinationsWithReplacement(const It: IIter;
  R: Int64): IRowIter;
begin
  Result := Combinatoric(ickWithReplacement, It, R);
end;

class function TIterTools.Permutations(const It: IIter;
  R: Int64): IRowIter;
begin
  Result := Combinatoric(ickPermutations, It, R);
end;

class function TIterTools.Product(const Its: array of IIter;
  Times: Int64): IRowIter;
begin
  if Times < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('repeat argument cannot be negative');
  Result := specialize TProductIter<T>.Create(Its, Times);
end;

class function TIterTools.Compress(const Data: IIter;
  const Selectors: specialize IPyIterator<Boolean>): IIter;
begin
  Result := specialize TCompressIter<T>.Create(Data, Selectors);
end;

class function TIterTools.Compress(const Data: IIter;
  const Selectors: array of Boolean): IIter;
var
  S: specialize IPyIterator<Boolean>;
begin
  S := specialize TArrayIterator<Boolean>.Create(Selectors);
  Result := specialize TCompressIter<T>.Create(Data, S);
end;

class function TIterTools.DropWhile(Pred: TPredicate;
  const It: IIter): IIter;
var
  P: specialize TIterPredicate<T>;
begin
  P.Func := Pred;
  P.Method := nil;
  Result := specialize TPredicateIter<T>.Create(ipkDropWhile, P, It);
end;

class function TIterTools.DropWhile(Pred: TPredicateMethod;
  const It: IIter): IIter;
var
  P: specialize TIterPredicate<T>;
begin
  P.Func := nil;
  P.Method := Pred;
  Result := specialize TPredicateIter<T>.Create(ipkDropWhile, P, It);
end;

class function TIterTools.TakeWhile(Pred: TPredicate;
  const It: IIter): IIter;
var
  P: specialize TIterPredicate<T>;
begin
  P.Func := Pred;
  P.Method := nil;
  Result := specialize TPredicateIter<T>.Create(ipkTakeWhile, P, It);
end;

class function TIterTools.TakeWhile(Pred: TPredicateMethod;
  const It: IIter): IIter;
var
  P: specialize TIterPredicate<T>;
begin
  P.Func := nil;
  P.Method := Pred;
  Result := specialize TPredicateIter<T>.Create(ipkTakeWhile, P, It);
end;

class function TIterTools.FilterFalse(Pred: TPredicate;
  const It: IIter): IIter;
var
  P: specialize TIterPredicate<T>;
begin
  P.Func := Pred;
  P.Method := nil;
  Result := specialize TPredicateIter<T>.Create(ipkFilterFalse, P, It);
end;

class function TIterTools.FilterFalse(Pred: TPredicateMethod;
  const It: IIter): IIter;
var
  P: specialize TIterPredicate<T>;
begin
  P.Func := nil;
  P.Method := Pred;
  Result := specialize TPredicateIter<T>.Create(ipkFilterFalse, P, It);
end;

class function TIterTools.FilterFalse(const It: IIter): IIter;
var
  P: specialize TIterPredicate<T>;
begin
  P.Func := @specialize TIterDefault<T>.Truth;
  P.Method := nil;
  Result := specialize TPredicateIter<T>.Create(ipkFilterFalse, P, It);
end;

class function TIterTools.MakeIslice(const It: IIter; Start, Stop,
  Step: Int64): IIter;
begin
  Result := specialize TIsliceIter<T>.Create(It, Start, Stop, Step);
end;

class function TIterTools.Islice(const It: IIter; Stop: Int64): IIter;
begin
  Result := Islice(It, IterNone, Stop, IterNone);
end;

class function TIterTools.Islice(const It: IIter; Start, Stop,
  Step: Int64): IIter;
begin
  if Start = IterNone then
    Start := 0;
  if Stop = IterNone then
    Stop := -1
  else if Stop = -1 then
    { -1 is the inner mark for no end, so nobody may pass it }
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Stop argument for islice() must be None ' +
      'or an integer: 0 <= x <= sys.maxsize.');
  if (Start < 0) or (Stop < -1) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Indices for islice() must be None or ' +
      'an integer: 0 <= x <= sys.maxsize.');
  if Step = IterNone then
    Step := 1;
  if Step < 1 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Step for islice() must be a positive ' +
      'integer or None.');
  Result := MakeIslice(It, Start, Stop, Step);
end;

class function TIterTools.Pairwise(const It: IIter): IRowIter;
begin
  Result := specialize TPairwiseIter<T>.Create(It);
end;

class function TIterTools.Starmap(Func: TStarFunc;
  const It: IRowIter): IIter;
begin
  Result := specialize TStarmapIter<T>.Create(Func, nil, It);
end;

class function TIterTools.Starmap(Func: TStarMethod;
  const It: IRowIter): IIter;
begin
  Result := specialize TStarmapIter<T>.Create(nil, Func, It);
end;

class function TIterTools.Tee(const It: IIter; N: Integer): TIters;
var
  Data: specialize TTeeData<T>;
  I: Integer;
begin
  if N < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('n must be >= 0');
  Result := nil;
  SetLength(Result, N);
  Data := specialize TTeeData<T>.Create(It);
  try
    for I := 0 to N - 1 do
      Result[I] := specialize TTeeIter<T>.Create(Data);
  finally
    { each copy has its own share, so this one can go }
    Data.Release;
  end;
end;

class function TIterTools.ZipLongest(const Its: array of IIter;
  const FillValue: T): IRowIter;
begin
  Result := specialize TZipLongestIter<T>.Create(Its, FillValue);
end;

class function TSumTools.Add(const A, B: T): T;
begin
  Result := A + B;
end;

class function TSumTools.Accumulate(
  const It: specialize IPyIterator<T>): specialize IPyIterator<T>;
var
  F: specialize TIterBinary<T>;
begin
  F.Func := @Add;
  F.Method := nil;
  Result := specialize TAccumulateIter<T>.Create(It, F);
end;

class function TSumTools.Accumulate(const It: specialize IPyIterator<T>;
  const Initial: T): specialize IPyIterator<T>;
var
  F: specialize TIterBinary<T>;
begin
  F.Func := @Add;
  F.Method := nil;
  Result := specialize TAccumulateIter<T>.CreateInitial(It, F, Initial);
end;

class function TGroupByTools.GroupBy(
  const It: specialize IPyIterator<T>; Key: TKeyFunc;
  Equal: TEqual): IGroupIter;
begin
  { the default compares the keys with = }
  if Equal = nil then
    Equal := @specialize TIterDefault<K>.Equal;
  Result := specialize TGroupByIter<T, K>.Create(
    specialize TGroupByState<T, K>.Create(It, Key, nil, Equal));
end;

class function TGroupByTools.GroupBy(
  const It: specialize IPyIterator<T>; Key: TKeyMethod;
  Equal: TEqual): IGroupIter;
begin
  if Equal = nil then
    Equal := @specialize TIterDefault<K>.Equal;
  Result := specialize TGroupByIter<T, K>.Create(
    specialize TGroupByState<T, K>.Create(It, nil, Key, Equal));
end;

end.
