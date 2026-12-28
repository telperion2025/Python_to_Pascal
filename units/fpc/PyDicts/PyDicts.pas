unit PyDicts;

{ PyDicts - Free Pascal port of Python's dict and of the dictionaries and
  lists of the module collections, for keys and values of any type.

  Translated from CPython 3.12.13: Lib/collections/__init__.py (Counter,
  ChainMap, UserDict, UserList), Modules/_collectionsmodule.c
  (defaultdict), Objects/odictobject.c (OrderedDict),
  Objects/dictobject.c (dict) and the mixin methods of Mapping and
  MutableMapping in Lib/_collections_abc.py. See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt). deque, namedtuple and UserString are in the unit
  CollectionsX.

      type
        TWords = specialize TPyCounter<string, Int64>;
      var
        C: TWords;
      ...
      C := TWords.Create(['red', 'blue', 'red']);
      C['green'] := 4;
      WriteLn(C.Repr);  // green 4, red 2, blue 1 as Python prints it
      for S in C do ...

  Adaptations:
    - The collections are classes, as Python's are objects: two variables
      can hold the same one, and the last user frees it. Methods that
      return a collection return a new one, which the caller frees. Keys
      and values that are objects are not freed; FreeValues does that.
    - Operators are methods: d | e is D.BitOr(E), c += d is C.IAdd(D),
      a == b is A.Eq(B). x in d is D.Contains(X) and len(d) is D.Len.
    - The hash table is that of dictobject.c, growth included, so that
      iterators behave as in Python when the dictionary is changed while
      they run. The hashes are those of Free Pascal.
    - keys(), values() and items() are not views: Iter, IterValues and
      IterItems give iterators, Keys, Values and Pairs give arrays.
    - A missing key is the result False instead of an exception where
      the methods work together: a mapping of your own overrides Lookup
      in place of __getitem__, and Missing in place of __missing__.
      Reading Items raises EPyKeyError, as d[key] does.
    - Two Doubles are the same key if they are equal or have the same
      bits; the latter stands for Python's test that they are the same
      object, by which a NaN is found again.
    - The Funcs of a collection are the functions for ==, hash() and
      repr() of its keys and values. They need only be set for the types
      that Free Pascal cannot compare by value, such as records.
    - Counts can be of any type with +, - and the comparisons to which
      0 and 1 can be assigned; Int64 counts are not longer than 64 bits.
    - default_factory is a function or a method, and FactoryRepr the
      text for it in Repr.
    - Keyword arguments, pickling and __class_getitem__ are left out.

  Layers: uses generics (FPC only).
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Math, Generics.Defaults, PyTypes, PyErrors, IterUtils,
  CollectionsX;

const
  { None as an index of a slice }
  SliceNone = IterUtils.IterNone;

type
  { an item of a dictionary: the tuple (key, value) }
  generic TPyPair<K, V> = record
    Key: K;
    Value: V;
  end;

  { how a collection treats its keys and values; nil is the default }
  generic TPyFuncs<K, V> = record
    KeyEqual: function(const A, B: K): Boolean;
    KeyHash: function(const X: K): LongWord;
    KeyRepr: function(const X: K): string;
    ValueEqual: function(const A, B: V): Boolean;
    ValueRepr: function(const X: V): string;
  end;

  { the defaults of those functions, for one type }
  generic TPyTools<T> = class
    { A is B or A == B }
    class function Same(const A, B: T): Boolean; static;
    class function Hash(const X: T): LongWord; static;
  end;

  { the sizes of the hash table of a dictionary, from dictobject.c }
  TPyDictTable = class
  public const
    { marks in the table of indices }
    IndexEmpty = -1;
    IndexDummy = -2;
    LogMinSize = 3;
    PerturbShift = 5;
    { how many items a table of Size slots takes }
    class function UsableFraction(Size: SizeInt): SizeInt; static;
    { a table of at least MinSize slots, as a power of 2 }
    class function LogSizeFor(MinSize: SizeInt): Integer; static;
    { a table that takes N items }
    class function EstimateLogSize(N: SizeInt): Integer; static;
    { str() of a KeyError is the repr() of its text }
    class procedure RaiseKeyError(const Msg: string); static;
  end;

  { list.sort: Less(A, B) is A < B, and equal items keep their order }
  generic TPyStableSort<T> = class
  public type
    TLess = function(const A, B: T): Boolean of object;
    TItems = specialize TArray<T>;
  public
    class procedure Sort(var Items: TItems; Less: TLess;
      Reverse: Boolean); static;
  end;

  { MutableMapping of collections.abc: a descendant gives Lookup, SetItem,
    DelItem, Iter, Len and NewSame, and has all the other methods }
  generic TPyMapping<K, V> = class
  public type
    TPair = specialize TPyPair<K, V>;
    TFuncs = specialize TPyFuncs<K, V>;
    TKeys = specialize TArray<K>;
    TValues = specialize TArray<V>;
    TPairs = specialize TArray<TPair>;
    IKeys = specialize IPyIterator<K>;
    IValues = specialize IPyIterator<V>;
    IPairs = specialize IPyIterator<TPair>;
    TMapping = specialize TPyMapping<K, V>;
  private
    FFuncs: TFuncs;
    FInRepr: Boolean;
    function GetItem(const Key: K): V;
  protected
    { the class name with the module, where Python shows that }
    function TypeName: string; virtual;
    function KeyText(const Key: K): string;
    function ValueText(const Value: V): string;
    function SameValue(const A, B: V): Boolean;
    { 'k: v' of all items }
    function ItemsRepr: string;
    function ReprBody: string; virtual;
    { the text for a collection that contains itself }
    function ReprOfCycle: string; virtual;
    { __missing__: a value for a key that is not there, or False }
    function Missing(const Key: K; out Value: V): Boolean; virtual;
    { an empty collection of the same class and Funcs }
    function NewSame: TMapping; virtual; abstract;
  public
    { self[key]; False stands for KeyError }
    function Lookup(const Key: K; out Value: V): Boolean;
      virtual; abstract;
    procedure SetItem(const Key: K; const Value: V); virtual; abstract;
    { del self[key] }
    procedure DelItem(const Key: K); virtual; abstract;
    { iter(self): the keys. The collection must outlive the iterator. }
    function Iter: IKeys; virtual; abstract;
    { len(self) }
    function Len: SizeInt; virtual; abstract;

    { the class name in repr() }
    function PyName: string; virtual;
    { key in self }
    function Contains(const Key: K): Boolean; virtual;
    { bool(self) }
    function Bool: Boolean; virtual;
    function Get(const Key: K; const Default: V): V; virtual;
    { get(key), where False stands for None }
    function TryGet(const Key: K; out Value: V): Boolean; virtual;
    function Pop(const Key: K): V; virtual; overload;
    function Pop(const Key: K; const Default: V): V; virtual; overload;
    function PopItem: TPair; virtual; overload;
    function SetDefault(const Key: K; const Default: V): V; virtual;
    procedure Clear; virtual;
    procedure Update(Other: TMapping); virtual; overload;
    procedure Update(const List: array of TPair); virtual; overload;
    { self == Other }
    function Eq(Other: TMapping): Boolean; virtual;

    { for K in D do }
    function GetEnumerator: IKeys;
    { iter(self.values()) and iter(self.items()) }
    function IterValues: IValues;
    function IterItems: IPairs; virtual;
    { the same as arrays }
    function Keys: TKeys;
    function Values: TValues;
    function Pairs: TPairs;

    function Repr: string;
    { copy() for a collection of which only the base class is known }
    function CopyMapping: TMapping; virtual;
    { frees the values, which are objects, and removes all items }
    procedure FreeValues;
    { an item, for the arrays of items }
    class function Pair(const Key: K; const Value: V): TPair; static;

    function ToString: ansistring; override;
    function Equals(Obj: TObject): Boolean; override;
    { raises EPyTypeError: a dictionary cannot be a key }
    function GetHashCode: PtrInt; override;

    { self[key] }
    property Items[const Key: K]: V read GetItem write SetItem; default;
    property Funcs: TFuncs read FFuncs write FFuncs;
  end;

  { the iterators of keys and of values, over one of items }
  generic TPyPairKeys<K, V> = class(specialize TPyIterator<K>)
  public type
    IPairs = specialize IPyIterator<specialize TPyPair<K, V>>;
  private
    FItems: IPairs;
  protected
    function GetNext(out Value: K): Boolean; override;
  public
    constructor Create(const Items: IPairs);
  end;

  generic TPyPairValues<K, V> = class(specialize TPyIterator<V>)
  public type
    IPairs = specialize IPyIterator<specialize TPyPair<K, V>>;
  private
    FItems: IPairs;
  protected
    function GetNext(out Value: V): Boolean; override;
  public
    constructor Create(const Items: IPairs);
  end;

  { ItemsView.__iter__: a key, and then the value for it }
  generic TPyMappingItems<K, V> = class(
    specialize TPyIterator<specialize TPyPair<K, V>>)
  public type
    TPairT = specialize TPyPair<K, V>;
    TMapT = specialize TPyMapping<K, V>;
    IKeysT = specialize IPyIterator<K>;
  private
    FMap: TMapT;
    FKeys: IKeysT;
  protected
    function GetNext(out Value: TPairT): Boolean; override;
  public
    constructor Create(AMap: TMapT);
  end;

  { dict }
  generic TPyDict<K, V> = class(specialize TPyMapping<K, V>)
  public type
    TDictT = specialize TPyDict<K, V>;
  private type
    TEntry = record
      Item: TPair;
      Hash: LongWord;
      Used: Boolean;
      Node: Pointer;        { for TPyOrderedDict }
    end;
  private
    FIndices: array of SizeInt;
    FEntries: array of TEntry;
    FLogSize: Integer;      { 0 for a dictionary without a table }
    FUsed, FCount, FUsable: SizeInt;
    function HashOf(const Key: K): LongWord;
    function Find(const Key: K; Hash: LongWord): SizeInt;
    function FindKey(const Key: K): SizeInt;
    function FindValue(const Key: K; out Value: V): Boolean;
    function FindFreeSlot(Hash: LongWord): SizeInt;
    procedure NewTable(LogSize: Integer);
    procedure Resize(LogSize: Integer);
    function Insert(const Key: K; Hash: LongWord;
      const Value: V): SizeInt;
    procedure PutItem(const Key: K; const Value: V);
    procedure CloneFrom(Other: specialize TPyDict<K, V>);
    procedure Merge(Other: specialize TPyDict<K, V>);
    function EntryIter(Reverse: Boolean): IPairs;
    function DictEq(Other: specialize TPyDict<K, V>): Boolean;
  protected
    { a new item is at Index; one is about to be removed }
    procedure EntryAdded(Index: SizeInt); virtual;
    procedure RemoveEntry(Index: SizeInt); virtual;
    { iterates in the order of the table }
    function HasTableOrder: Boolean; virtual;
    function NewSame: TMapping; override;
    function ReprBody: string; override;
    function ReprOfCycle: string; override;
    { Left | Right, as the class of self does it }
    function UnionOf(Left, Right: specialize TPyDict<K, V>):
      specialize TPyDict<K, V>; virtual;
  public
    constructor Create; overload;
    constructor Create(Other: TMapping); overload;
    constructor Create(const List: array of TPair); overload;
    { dict(zip(KeyList, ValueList)); raises EPyValueError if one is longer }
    constructor Create(const KeyList: array of K;
      const ValueList: array of V); overload;
    { dict.fromkeys(KeyList, Value) }
    constructor CreateFromKeys(const KeyList: array of K; const Value: V);

    function PyName: string; override;
    function Lookup(const Key: K; out Value: V): Boolean; override;
    procedure SetItem(const Key: K; const Value: V); override;
    procedure DelItem(const Key: K); override;
    function Iter: IKeys; override;
    function IterItems: IPairs; override;
    function Len: SizeInt; override;
    function Contains(const Key: K): Boolean; override;
    function Get(const Key: K; const Default: V): V; override;
    function TryGet(const Key: K; out Value: V): Boolean; override;
    function Pop(const Key: K): V; override; overload;
    function Pop(const Key: K; const Default: V): V; override; overload;
    { the last item }
    function PopItem: TPair; override; overload;
    function SetDefault(const Key: K; const Default: V): V; override;
    procedure Clear; override;
    procedure Update(Other: TMapping); override; overload;
    procedure Update(const List: array of TPair); override; overload;
    function Eq(Other: TMapping): Boolean; override;
    { reversed(d) and reversed(d.items()) }
    function Reversed: IKeys;
    function ReversedItems: IPairs; virtual;
    { d.copy(), which is a plain dictionary }
    function CopyMapping: TMapping; override;
    function Copy: specialize TPyDict<K, V>;
    { d | Other: of the class of a descendant that has its own |, as
      OrderedDict and defaultdict, and otherwise a plain dictionary }
    function BitOr(Other: specialize TPyDict<K, V>):
      specialize TPyDict<K, V>;
    { d |= Other }
    procedure IOr(Other: TMapping); virtual; overload;
    procedure IOr(const List: array of TPair); overload;
  end;

  generic TPyDictItems<K, V> = class(
    specialize TPyIterator<specialize TPyPair<K, V>>)
  public type
    TPairT = specialize TPyPair<K, V>;
    TDictT = specialize TPyDict<K, V>;
  private
    FDict: TDictT;
    FUsed, FPos, FLen: SizeInt;
    FReverse: Boolean;
  protected
    function GetNext(out Value: TPairT): Boolean; override;
  public
    constructor Create(ADict: TDictT; AReverse: Boolean);
  end;

  { collections.defaultdict }
  generic TPyDefaultDict<K, V> = class(specialize TPyDict<K, V>)
  public type
    TFactory = function: V;
    TFactoryMethod = function: V of object;
  private
    FFactory: TFactory;
    FFactoryMethod: TFactoryMethod;
    FFactoryRepr: string;
    function ReprWith(const ItemsText: string): string;
  protected
    function TypeName: string; override;
    function ReprOfCycle: string; override;
    function Missing(const Key: K; out Value: V): Boolean; override;
    function NewSame: TMapping; override;
    function ReprBody: string; override;
    function UnionOf(Left, Right: specialize TPyDict<K, V>):
      specialize TPyDict<K, V>; override;
  public
    { Create of the base class is defaultdict(None) }
    constructor Create(AFactory: TFactory); overload;
    constructor Create(AFactory: TFactory; Other: TMapping); overload;
    constructor Create(AFactory: TFactoryMethod); overload;
    constructor Create(AFactory: TFactoryMethod;
      Other: TMapping); overload;
    function PyName: string; override;
    function CopyMapping: TMapping; override;
    function Copy: specialize TPyDefaultDict<K, V>; reintroduce;
    { default_factory; both nil for None }
    property Factory: TFactory read FFactory write FFactory;
    property FactoryMethod: TFactoryMethod read FFactoryMethod
      write FFactoryMethod;
    { repr(default_factory), such as "<class 'int'>" }
    property FactoryRepr: string read FFactoryRepr write FFactoryRepr;
  end;

  { collections.OrderedDict: a dictionary with a linked list of its keys }
  generic TPyOrderedDict<K, V> = class(specialize TPyDict<K, V>)
  private type
    PNode = ^TNode;
    TNode = record
      Key: K;
      Next, Prev: PNode;
    end;
  private
    FFirst, FLast: PNode;
    FState: QWord;          { changes with every change of the list }
    procedure AddHead(Node: PNode);
    procedure AddTail(Node: PNode);
    procedure RemoveNode(Node: PNode);
    procedure ClearNodes;
  protected
    function TypeName: string; override;
    procedure EntryAdded(Index: SizeInt); override;
    procedure RemoveEntry(Index: SizeInt); override;
    function HasTableOrder: Boolean; override;
    function NewSame: TMapping; override;
    function ReprBody: string; override;
    function ReprOfCycle: string; override;
    function UnionOf(Left, Right: specialize TPyDict<K, V>):
      specialize TPyDict<K, V>; override;
  public
    destructor Destroy; override;
    function PyName: string; override;
    function Iter: IKeys; override;
    function IterItems: IPairs; override;
    function ReversedItems: IPairs; override;
    { the last item, or the first }
    function PopItem: TPair; override; overload;
    function PopItem(Last: Boolean): TPair; overload;
    procedure MoveToEnd(const Key: K; Last: Boolean = True);
    procedure Clear; override;
    procedure Update(Other: TMapping); override; overload;
    procedure Update(const List: array of TPair); override; overload;
    { with the order of the items if Other is an OrderedDict too }
    function Eq(Other: TMapping): Boolean; override;
    function CopyMapping: TMapping; override;
    function Copy: specialize TPyOrderedDict<K, V>; reintroduce;
  end;

  generic TPyOrderedItems<K, V> = class(
    specialize TPyIterator<specialize TPyPair<K, V>>)
  public type
    TPairT = specialize TPyPair<K, V>;
    TDictT = specialize TPyOrderedDict<K, V>;
  private
    FDict: TDictT;
    FNode: Pointer;
    FSize: SizeInt;
    FState: QWord;
    FReverse: Boolean;
  protected
    function GetNext(out Value: TPairT): Boolean; override;
  public
    constructor Create(ADict: TDictT; AReverse: Boolean);
  end;

  { collections.Counter, with counts of type C: Int64 or Double }
  generic TPyCounter<K, C> = class(specialize TPyDict<K, C>)
  public type
    TCounterT = specialize TPyCounter<K, C>;
  private
    function LessCount(const A, B: TPair): Boolean;
    procedure KeepPositive;
    procedure Put(const Key: K; const Count: C);
    function NewCounter: TCounterT;
  protected
    { a missing key has the count 0, and is not added }
    function Missing(const Key: K; out Value: C): Boolean; override;
    function NewSame: TMapping; override;
    function ReprBody: string; override;
    { | of two counters, and otherwise that of dict }
    function UnionOf(Left, Right: specialize TPyDict<K, C>):
      specialize TPyDict<K, C>; override;
  public
    { counts the elements }
    constructor Create(const List: array of K); overload;
    constructor Create(const Source: IKeys); overload;
    { raises EPyNotImplementedError, as Counter.fromkeys does }
    constructor CreateFromKeys(const KeyList: array of K; const Value: C);
    function PyName: string; override;
    { does nothing if the key is missing }
    procedure DelItem(const Key: K); override;
    { these add to the counts }
    procedure Update(Other: TMapping); override; overload;
    procedure Update(const List: array of TPair); override; overload;
    procedure Update(const List: array of K); reintroduce; overload;
    procedure Update(const Source: IKeys); reintroduce; overload;
    procedure Subtract(Other: TMapping); overload;
    procedure Subtract(const List: array of K); overload;
    procedure Subtract(const Source: IKeys); overload;
    function Total: C;
    { all items, or N of them, from the most common to the least }
    function MostCommon: TPairs; overload;
    function MostCommon(N: Int64): TPairs; overload;
    { each key as many times as its count }
    function Elements: IKeys;
    function CopyMapping: TMapping; override;
    function Copy: TCounterT; reintroduce;
    { with another Counter, missing counts are 0 }
    function Eq(Other: TMapping): Boolean; override;
    function Le(Other: TCounterT): Boolean;
    function Lt(Other: TCounterT): Boolean;
    function Ge(Other: TCounterT): Boolean;
    function Gt(Other: TCounterT): Boolean;
    { +, -, | and & of two counters, +c and -c: only positive counts }
    function Add(Other: TCounterT): TCounterT;
    function Sub(Other: TCounterT): TCounterT;
    function BitOr(Other: TCounterT): TCounterT; reintroduce;
    function BitAnd(Other: TCounterT): TCounterT;
    function Pos: TCounterT;
    function Neg: TCounterT;
    { +=, -=, |= and &= }
    procedure IAdd(Other: TMapping);
    procedure ISub(Other: TMapping);
    procedure IOr(Other: TMapping); override; overload;
    procedure IAnd(Other: TCounterT);
  end;

  { the iterator of Elements }
  generic TPyElements<K, C> = class(specialize TPyIterator<K>)
  public type
    IPairs = specialize IPyIterator<specialize TPyPair<K, C>>;
  private
    FItems: IPairs;
    FKey: K;
    FLeft: C;
  protected
    function GetNext(out Value: K): Boolean; override;
  public
    constructor Create(const Items: IPairs);
  end;

  { collections.ChainMap. The maps belong to the caller, but for the
    dictionaries that a ChainMap made itself (Create without a map,
    NewChild without one, the first map of a Copy and the like), which it
    frees. }
  generic TPyChainMap<K, V> = class(specialize TPyMapping<K, V>)
  public type
    TChainMapT = specialize TPyChainMap<K, V>;
    TMaps = specialize TArray<TMapping>;
  private
    FOwned: TMapping;
    function OwnDict: TMapping;
  protected
    function NewSame: TMapping; override;
    function ReprBody: string; override;
    function ReprOfCycle: string; override;
  public
    { maps: the first one takes all changes }
    Maps: TMaps;
    constructor Create; overload;
    constructor Create(const AMaps: array of TMapping); overload;
    { ChainMap.fromkeys(KeyList, Value) }
    constructor CreateFromKeys(const KeyList: array of K; const Value: V);
    destructor Destroy; override;
    function PyName: string; override;
    function Lookup(const Key: K; out Value: V): Boolean; override;
    procedure SetItem(const Key: K; const Value: V); override;
    procedure DelItem(const Key: K); override;
    function Iter: IKeys; override;
    function Len: SizeInt; override;
    function Contains(const Key: K): Boolean; override;
    function Bool: Boolean; override;
    function Get(const Key: K; const Default: V): V; override;
    function TryGet(const Key: K; out Value: V): Boolean; override;
    function Pop(const Key: K): V; override; overload;
    function Pop(const Key: K; const Default: V): V; override; overload;
    function PopItem: TPair; override; overload;
    procedure Clear; override;
    function CopyMapping: TMapping; override;
    function Copy: TChainMapT;
    { a new map in front, which is an empty dictionary without M }
    function NewChild(M: TMapping = nil): TChainMapT;
    { the property parents: without the first map }
    function Parents: TChainMapT;
    { self | Other, Other | self and self |= Other }
    function BitOr(Other: TMapping): TChainMapT;
    function RBitOr(Other: TMapping): TChainMapT;
    procedure IOr(Other: TMapping);
  end;

  { collections.UserDict: all changes but those of IOr go through
    SetItem and DelItem, and all reads through Lookup, so that a
    descendant need only override these }
  generic TPyUserDict<K, V> = class(specialize TPyMapping<K, V>)
  public type
    TDictT = specialize TPyDict<K, V>;
    TUserDictT = specialize TPyUserDict<K, V>;
  private
    FData: TDictT;
    procedure NeedData;
    function PlainOr(Left, Right: TMapping): TUserDictT;
  protected
    function NewSame: TMapping; override;
    function ReprBody: string; override;
  public
    constructor Create; overload;
    constructor Create(Other: TMapping); overload;
    constructor Create(const List: array of TPair); overload;
    constructor Create(const KeyList: array of K;
      const ValueList: array of V); overload;
    constructor CreateFromKeys(const KeyList: array of K; const Value: V);
    destructor Destroy; override;
    function PyName: string; override;
    function Lookup(const Key: K; out Value: V): Boolean; override;
    procedure SetItem(const Key: K; const Value: V); override;
    procedure DelItem(const Key: K); override;
    function Iter: IKeys; override;
    function Len: SizeInt; override;
    function Contains(const Key: K): Boolean; override;
    function Get(const Key: K; const Default: V): V; override;
    function TryGet(const Key: K; out Value: V): Boolean; override;
    function CopyMapping: TMapping; override;
    function Copy: TUserDictT;
    { self | Other, Other | self and self |= Other, where Other is a
      dictionary or a UserDict }
    function BitOr(Other: TMapping): TUserDictT;
    function RBitOr(Other: TMapping): TUserDictT;
    procedure IOr(Other: TMapping);
    property Data: TDictT read FData;
  end;

  { collections.UserList }
  generic TPyUserList<T> = class
  public type
    TItems = specialize TArray<T>;
    IIter = specialize IPyIterator<T>;
    TListT = specialize TPyUserList<T>;
    TEqual = function(const A, B: T): Boolean;
    TCompare = function(const A, B: T): Integer;
    TRepr = function(const X: T): string;
  private
    FOnEqual: TEqual;
    FOnCompare: TCompare;
    FOnRepr: TRepr;
    FSortBy: TCompare;
    FInRepr: Boolean;
    function SameItem(const A, B: T): Boolean;
    function CompareItems(const A, B: T): Integer;
    function LessItem(const A, B: T): Boolean;
    function AdjustSlice(var Start, Stop, Step: Int64): SizeInt;
    procedure Replace(Start, Count: SizeInt; const Items: array of T);
    function FirstDifference(Other: TListT): SizeInt;
    { -1, 0 or 1; 2 if the items decide nothing, as with a NaN }
    function Order(Other: TListT; Swap: Boolean): Integer;
    procedure CheckIndex(var Index: Int64; const Msg: string);
  protected
    function NewSame: TListT; virtual;
    function GetItem(Index: Int64): T; virtual;
    procedure SetItem(Index: Int64; const Value: T); virtual;
  public
    { the list; it may be changed directly }
    Data: TItems;
    constructor Create; overload;
    constructor Create(const Items: array of T); overload;
    constructor Create(const Items: IIter); overload;
    constructor Create(Other: TListT); overload;

    procedure Append(const Item: T);
    procedure Extend(const Items: array of T); overload;
    procedure Extend(const Items: IIter); overload;
    procedure Extend(Other: TListT); overload;
    procedure Insert(Index: Int64; const Item: T);
    function Pop(Index: Int64 = -1): T;
    procedure Remove(const Item: T);
    procedure Clear;
    procedure Reverse;
    { sort(reverse=...), by the order of the items }
    procedure Sort(AReverse: Boolean = False); overload;
    { sort(key=functools.cmp_to_key(Compare), reverse=...) }
    procedure Sort(Compare: TCompare; AReverse: Boolean = False); overload;
    { del l[Index] }
    procedure Delete(Index: Int64);
    { l[Start:Stop:Step], its assignment and del; SliceNone for None }
    function GetSlice(Start, Stop: Int64; Step: Int64 = 1): TListT;
    procedure SetSlice(Start, Stop: Int64; const Items: array of T;
      Step: Int64 = 1);
    procedure DelSlice(Start, Stop: Int64; Step: Int64 = 1);

    function Len: SizeInt;
    function Count(const Item: T): SizeInt;
    function Index(const Item: T; Start: Int64 = 0;
      Stop: Int64 = High(Int64)): SizeInt;
    { Item in l }
    function Contains(const Item: T): Boolean;
    function Copy: TListT;
    { l + Other, Other + l, l * N, l += Other and l *= N }
    function Add(Other: TListT): TListT; overload;
    function Add(const Items: array of T): TListT; overload;
    function RAdd(const Items: array of T): TListT;
    function Mul(N: Int64): TListT;
    procedure IAdd(Other: TListT); overload;
    procedure IAdd(const Items: array of T); overload;
    procedure IMul(N: Int64);
    { ==, <, <=, > and >= }
    function Eq(Other: TListT): Boolean;
    function Lt(Other: TListT): Boolean;
    function Le(Other: TListT): Boolean;
    function Gt(Other: TListT): Boolean;
    function Ge(Other: TListT): Boolean;
    { iter(l) and reversed(l); the list must outlive them }
    function Iter: IIter;
    function Reversed: IIter;
    function GetEnumerator: IIter;
    function Repr: string;

    function ToString: ansistring; override;
    function Equals(Obj: TObject): Boolean; override;
    { raises EPyTypeError: a list cannot be a key }
    function GetHashCode: PtrInt; override;

    property Items[I: Int64]: T read GetItem write SetItem; default;
    property OnEqual: TEqual read FOnEqual write FOnEqual;
    property OnCompare: TCompare read FOnCompare write FOnCompare;
    property OnRepr: TRepr read FOnRepr write FOnRepr;
  end;

  { Sequence.__iter__ and __reversed__: by index }
  generic TPyUserListIter<T> = class(specialize TPyIterator<T>)
  public type
    TListT = specialize TPyUserList<T>;
  private
    FList: TListT;
    FIndex: Int64;
    FReverse, FStarted: Boolean;
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(AList: TListT; AReverse: Boolean);
  end;

{ list(S): the letters of a UTF-8 string, such as for Counter('hello') }
function Letters(const S: string): PyTypes.TStringArray;

implementation

uses
  StringX;

function Letters(const S: string): PyTypes.TStringArray;
var
  I, Start, N: SizeInt;
begin
  Result := nil;
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    Start := I;
    Inc(I);
    { the other bytes of a letter are 80 to BF }
    while (I <= Length(S)) and (Ord(S[I]) and $C0 = $80) do
      Inc(I);
    Result[N] := System.Copy(S, Start, I - Start);
    Inc(N);
  end;
  SetLength(Result, N);
end;

{ ---- the table of a dictionary ---- }

class function TPyDictTable.UsableFraction(Size: SizeInt): SizeInt;
begin
  Result := (Size shl 1) div 3;
end;

class function TPyDictTable.LogSizeFor(MinSize: SizeInt): Integer;
begin
  { as the C code does it, a size of 1 to 7 gives 16 slots and not 8 }
  MinSize := (MinSize or 8) - 1;
  Result := LogMinSize;
  while (MinSize shr Result) <> 0 do
    Inc(Result);
end;

class function TPyDictTable.EstimateLogSize(N: SizeInt): Integer;
begin
  Result := LogSizeFor((N * 3 + 1) div 2);
end;

class procedure TPyDictTable.RaiseKeyError(const Msg: string);
begin
  { DOWNPORT: raise -> error code }
  raise EPyKeyError.Create(StringX.PythonReprStr(Msg));
end;

{ ---- the defaults for a type ---- }

class function TPyTools.Same(const A, B: T): Boolean;
begin
  { the same bits are the same object: this finds a NaN again }
  if (GetTypeKind(T) = tkFloat) and
    CompareMem(@A, @B, SizeOf(T)) then
    Result := True
  else
    Result := specialize TIterDefault<T>.Equal(A, B);
end;

class function TPyTools.Hash(const X: T): LongWord;
var
  Bits: QWord;
begin
  if (GetTypeKind(T) = tkClass) and (PPointer(@X)^ <> nil) then
  begin
    { a collection raises EPyTypeError here }
    Bits := QWord(PtrUInt(TObject(PPointer(@X)^).GetHashCode));
    Exit(LongWord((Bits xor (Bits shr 32)) and $FFFFFFFF));
  end;
  if GetTypeKind(T) <> tkFloat then
    Exit(specialize TEqualityComparer<T>.Default.GetHashCode(X));
  { the comparer cannot take a NaN, so floats are hashed by their bits;
    0.0 and -0.0 are equal and so must have the same hash }
  if specialize TIterDefault<T>.Equal(X, Default(T)) then
    Exit(0);
  { the lowest 8 bytes hold the digits of all types but Single }
  Bits := 0;
  Move(X, Bits, Min(SizeOf(T), SizeOf(Bits)));
  Bits := Bits xor (Bits shr 29);
  Result := LongWord((Bits xor (Bits shr 32)) and $FFFFFFFF);
end;

{ ---- sorting ---- }

class procedure TPyStableSort.Sort(var Items: TItems; Less: TLess;
  Reverse: Boolean);
var
  From, Dest, Swap: TItems;
  Width, Lo, Mid, Hi, I, J, N: SizeInt;
  TakeRight: Boolean;
begin
  { runs of 1, 2, 4... items are merged. The right one goes first only if
    it is really less (or greater), which keeps equal items in order }
  From := System.Copy(Items);
  Dest := nil;
  SetLength(Dest, Length(From));
  Width := 1;
  while Width < Length(From) do
  begin
    Lo := 0;
    while Lo < Length(From) do
    begin
      Mid := Min(Lo + Width, Length(From));
      Hi := Min(Mid + Width, Length(From));
      I := Lo;
      J := Mid;
      for N := Lo to Hi - 1 do
      begin
        if I >= Mid then
          TakeRight := True
        else if J >= Hi then
          TakeRight := False
        else if Reverse then
          TakeRight := Less(From[I], From[J])
        else
          TakeRight := Less(From[J], From[I]);
        if TakeRight then
        begin
          Dest[N] := From[J];
          Inc(J);
        end
        else
        begin
          Dest[N] := From[I];
          Inc(I);
        end;
      end;
      Lo := Hi;
    end;
    Swap := From;
    From := Dest;
    Dest := Swap;
    Width := Width * 2;
  end;
  Items := From;
end;

{ ---- Mapping and MutableMapping ---- }

function TPyMapping.GetItem(const Key: K): V;
begin
  if not Lookup(Key, Result) then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create(KeyText(Key));
end;

function TPyMapping.KeyText(const Key: K): string;
begin
  if Assigned(FFuncs.KeyRepr) then
    Result := FFuncs.KeyRepr(Key)
  else
    Result := CollectionsX.ValueRepr(TypeInfo(K), @Key);
end;

function TPyMapping.ValueText(const Value: V): string;
begin
  if Assigned(FFuncs.ValueRepr) then
    Result := FFuncs.ValueRepr(Value)
  else
    Result := CollectionsX.ValueRepr(TypeInfo(V), @Value);
end;

function TPyMapping.SameValue(const A, B: V): Boolean;
begin
  if Assigned(FFuncs.ValueEqual) then
    Result := FFuncs.ValueEqual(A, B)
  else
    Result := specialize TPyTools<V>.Same(A, B);
end;

function TPyMapping.ItemsRepr: string;
var
  List: TPairs;
  I: SizeInt;
begin
  Result := '';
  List := Pairs;
  for I := 0 to High(List) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + KeyText(List[I].Key) + ': ';
    Result := Result + ValueText(List[I].Value);
  end;
end;

function TPyMapping.ReprBody: string;
begin
  { Python's MutableMapping has no __repr__ }
  Result := '<' + PyName + ' object>';
end;

function TPyMapping.ReprOfCycle: string;
begin
  Result := '...';
end;

function TPyMapping.Missing(const Key: K; out Value: V): Boolean;
begin
  Value := Default(V);
  Result := False;
end;

function TPyMapping.TypeName: string;
begin
  Result := PyName;
end;

function TPyMapping.PyName: string;
begin
  Result := ClassName;
end;

function TPyMapping.Contains(const Key: K): Boolean;
var
  Value: V;
begin
  Result := Lookup(Key, Value);
end;

function TPyMapping.Bool: Boolean;
begin
  Result := Len > 0;
end;

function TPyMapping.Get(const Key: K; const Default: V): V;
begin
  if not Lookup(Key, Result) then
    Result := Default;
end;

function TPyMapping.TryGet(const Key: K; out Value: V): Boolean;
begin
  Result := Lookup(Key, Value);
end;

function TPyMapping.Pop(const Key: K): V;
begin
  Result := GetItem(Key);
  DelItem(Key);
end;

function TPyMapping.Pop(const Key: K; const Default: V): V;
begin
  if Lookup(Key, Result) then
    DelItem(Key)
  else
    Result := Default;
end;

function TPyMapping.PopItem: TPair;
var
  It: IKeys;
begin
  It := Iter;
  if not It.MoveNext then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('');
  Result.Key := It.Current;
  Result.Value := GetItem(Result.Key);
  DelItem(Result.Key);
end;

function TPyMapping.SetDefault(const Key: K; const Default: V): V;
begin
  if not Lookup(Key, Result) then
  begin
    SetItem(Key, Default);
    Result := Default;
  end;
end;

procedure TPyMapping.Clear;
begin
  { Python repeats popitem() until it raises KeyError }
  while Iter.MoveNext do
    PopItem;
end;

procedure TPyMapping.Update(Other: TMapping);
var
  It: IKeys;
  Key: K;
begin
  It := Other.Iter;
  while It.MoveNext do
  begin
    Key := It.Current;
    SetItem(Key, Other.GetItem(Key));
  end;
end;

procedure TPyMapping.Update(const List: array of TPair);
var
  I: SizeInt;
begin
  for I := 0 to High(List) do
    SetItem(List[I].Key, List[I].Value);
end;

function TPyMapping.Eq(Other: TMapping): Boolean;
var
  A, B: specialize TPyDict<K, V>;
begin
  { dict(self.items()) == dict(other.items()) }
  B := nil;
  A := specialize TPyDict<K, V>.Create;
  try
    A.Funcs := FFuncs;
    A.Update(Self.Pairs);
    B := specialize TPyDict<K, V>.Create;
    B.Funcs := FFuncs;
    B.Update(Other.Pairs);
    Result := A.DictEq(B);
  finally
    B.Free;
    A.Free;
  end;
end;

function TPyMapping.GetEnumerator: IKeys;
begin
  Result := Iter;
end;

function TPyMapping.IterValues: IValues;
begin
  Result := specialize TPyPairValues<K, V>.Create(IterItems);
end;

function TPyMapping.IterItems: IPairs;
begin
  Result := specialize TPyMappingItems<K, V>.Create(Self);
end;

function TPyMapping.Keys: TKeys;
begin
  Result := Iter.ToArray;
end;

function TPyMapping.Values: TValues;
begin
  Result := IterValues.ToArray;
end;

function TPyMapping.Pairs: TPairs;
begin
  Result := IterItems.ToArray;
end;

function TPyMapping.Repr: string;
begin
  { a collection can be a value of itself }
  if FInRepr then
    Exit(ReprOfCycle);
  FInRepr := True;
  try
    Result := ReprBody;
  finally
    FInRepr := False;
  end;
end;

function TPyMapping.CopyMapping: TMapping;
begin
  Result := NewSame;
  Result.Update(Self);
end;

procedure TPyMapping.FreeValues;
var
  List: TValues;
  I: SizeInt;
begin
  if GetTypeKind(V) <> tkClass then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create('the values are not objects');
  List := Values;
  Clear;
  for I := 0 to High(List) do
    TObject(PPointer(@List[I])^).Free;
end;

class function TPyMapping.Pair(const Key: K; const Value: V): TPair;
begin
  Result.Key := Key;
  Result.Value := Value;
end;

function TPyMapping.ToString: ansistring;
begin
  Result := Repr;
end;

function TPyMapping.Equals(Obj: TObject): Boolean;
begin
  Result := (Obj = Self) or
    ((Obj is TMapping) and Eq(TMapping(Obj)));
end;

function TPyMapping.GetHashCode: PtrInt;
begin
  Result := 0;
  { DOWNPORT: raise -> error code }
  raise EPyTypeError.Create('unhashable type: ''' + TypeName + '''');
end;

constructor TPyPairKeys.Create(const Items: IPairs);
begin
  inherited Create;
  FItems := Items;
end;

function TPyPairKeys.GetNext(out Value: K): Boolean;
begin
  Result := FItems.MoveNext;
  if Result then
    Value := FItems.Current.Key
  else
    Value := Default(K);
end;

constructor TPyPairValues.Create(const Items: IPairs);
begin
  inherited Create;
  FItems := Items;
end;

function TPyPairValues.GetNext(out Value: V): Boolean;
begin
  Result := FItems.MoveNext;
  if Result then
    Value := FItems.Current.Value
  else
    Value := Default(V);
end;

constructor TPyMappingItems.Create(AMap: TMapT);
begin
  inherited Create;
  FMap := AMap;
end;

function TPyMappingItems.GetNext(out Value: TPairT): Boolean;
begin
  Value := Default(TPairT);
  Result := False;
  if FMap = nil then
    Exit;
  { this is a generator in Python: it starts with the first next(), and
    an exception ends it }
  try
    if FKeys = nil then
      FKeys := FMap.Iter;
    if FKeys.MoveNext then
    begin
      Value.Key := FKeys.Current;
      Value.Value := FMap.GetItem(Value.Key);
      Result := True;
    end;
  finally
    if not Result then
      FMap := nil;
  end;
end;

{ ---- dict ---- }

constructor TPyDict.Create;
begin
  inherited Create;
end;

constructor TPyDict.Create(Other: TMapping);
begin
  Create;
  FFuncs := Other.FFuncs;
  Update(Other);
end;

constructor TPyDict.Create(const List: array of TPair);
begin
  Create;
  Update(List);
end;

constructor TPyDict.Create(const KeyList: array of K;
  const ValueList: array of V);
var
  I: SizeInt;
begin
  Create;
  if Length(KeyList) <> Length(ValueList) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('there must be a value for each key');
  for I := 0 to High(KeyList) do
    SetItem(KeyList[I], ValueList[I]);
end;

constructor TPyDict.CreateFromKeys(const KeyList: array of K;
  const Value: V);
var
  I: SizeInt;
begin
  Create;
  for I := 0 to High(KeyList) do
    SetItem(KeyList[I], Value);
end;

function TPyDict.HashOf(const Key: K): LongWord;
begin
  if Assigned(FFuncs.KeyHash) then
    Result := FFuncs.KeyHash(Key)
  else
    Result := specialize TPyTools<K>.Hash(Key);
end;

function TPyDict.Find(const Key: K; Hash: LongWord): SizeInt;
var
  Mask, Perturb, I: PtrUInt;
  Found: Boolean;
begin
  if FUsed = 0 then
    Exit(TPyDictTable.IndexEmpty);
  Mask := PtrUInt(High(FIndices));
  Perturb := Hash;
  I := Perturb and Mask;
  repeat
    Result := FIndices[I];
    if Result = TPyDictTable.IndexEmpty then
      Exit;
    if (Result >= 0) and (FEntries[Result].Hash = Hash) then
    begin
      if Assigned(FFuncs.KeyEqual) then
        Found := FFuncs.KeyEqual(FEntries[Result].Item.Key, Key)
      else
        Found := specialize TPyTools<K>.Same(FEntries[Result].Item.Key, Key);
      if Found then
        Exit;
    end;
    { the next slot; in the end every slot has its turn }
    Perturb := Perturb shr TPyDictTable.PerturbShift;
    I := (I * 5 + Perturb + 1) and Mask;
  until False;
end;

function TPyDict.FindKey(const Key: K): SizeInt;
begin
  Result := Find(Key, HashOf(Key));
end;

function TPyDict.FindFreeSlot(Hash: LongWord): SizeInt;
var
  Mask, Perturb, I: PtrUInt;
begin
  Mask := PtrUInt(High(FIndices));
  Perturb := Hash;
  I := Perturb and Mask;
  { a slot of a removed item is used again }
  while FIndices[I] >= 0 do
  begin
    Perturb := Perturb shr TPyDictTable.PerturbShift;
    I := (I * 5 + Perturb + 1) and Mask;
  end;
  Result := SizeInt(I);
end;

procedure TPyDict.NewTable(LogSize: Integer);
var
  I, Size: SizeInt;
begin
  Size := SizeInt(1) shl LogSize;
  FLogSize := LogSize;
  FUsable := TPyDictTable.UsableFraction(Size);
  FCount := 0;
  FIndices := nil;
  SetLength(FIndices, Size);
  for I := 0 to High(FIndices) do
    FIndices[I] := TPyDictTable.IndexEmpty;
  { the old array may still be in use by Resize }
  FEntries := nil;
  SetLength(FEntries, FUsable);
end;

procedure TPyDict.Resize(LogSize: Integer);
var
  Old: array of TEntry;
  I: SizeInt;
begin
  Old := FEntries;
  NewTable(LogSize);
  { without the gaps of removed items }
  for I := 0 to High(Old) do
    if Old[I].Used then
    begin
      FEntries[FCount] := Old[I];
      FIndices[FindFreeSlot(Old[I].Hash)] := FCount;
      Inc(FCount);
      Dec(FUsable);
    end;
end;

function TPyDict.Insert(const Key: K; Hash: LongWord;
  const Value: V): SizeInt;
begin
  Result := Find(Key, Hash);
  if Result >= 0 then
  begin
    { the key stays the old one }
    FEntries[Result].Item.Value := Value;
    Exit;
  end;
  if FUsable <= 0 then
    if FLogSize = 0 then
      NewTable(TPyDictTable.LogMinSize)
    else
      { GROWTH_RATE: three times the number of items }
      Resize(TPyDictTable.LogSizeFor(FUsed * 3));
  Result := FCount;
  FIndices[FindFreeSlot(Hash)] := Result;
  FEntries[Result].Item.Key := Key;
  FEntries[Result].Item.Value := Value;
  FEntries[Result].Hash := Hash;
  FEntries[Result].Used := True;
  Inc(FUsed);
  Inc(FCount);
  Dec(FUsable);
  EntryAdded(Result);
end;

procedure TPyDict.PutItem(const Key: K; const Value: V);
begin
  Insert(Key, HashOf(Key), Value);
end;

procedure TPyDict.EntryAdded(Index: SizeInt);
begin
  { for descendants }
  if Index < 0 then
    Exit;
end;

procedure TPyDict.RemoveEntry(Index: SizeInt);
var
  Mask, Perturb, I: PtrUInt;
begin
  { find the slot with this index }
  Mask := PtrUInt(High(FIndices));
  Perturb := FEntries[Index].Hash;
  I := Perturb and Mask;
  while FIndices[I] <> Index do
  begin
    Perturb := Perturb shr TPyDictTable.PerturbShift;
    I := (I * 5 + Perturb + 1) and Mask;
  end;
  FIndices[I] := TPyDictTable.IndexDummy;
  FEntries[Index] := Default(TEntry);
  Dec(FUsed);
end;

function TPyDict.HasTableOrder: Boolean;
begin
  Result := True;
end;

function TPyDict.NewSame: TMapping;
begin
  Result := specialize TPyDict<K, V>.Create;
  Result.FFuncs := FFuncs;
end;

function TPyDict.PyName: string;
begin
  Result := 'dict';
end;

function TPyDict.ReprBody: string;
begin
  Result := '{' + ItemsRepr + '}';
end;

function TPyDict.ReprOfCycle: string;
begin
  Result := '{...}';
end;

function TPyDict.Lookup(const Key: K; out Value: V): Boolean;
begin
  Result := FindValue(Key, Value);
  if not Result then
    Result := Missing(Key, Value);
end;

procedure TPyDict.SetItem(const Key: K; const Value: V);
begin
  PutItem(Key, Value);
end;

procedure TPyDict.DelItem(const Key: K);
var
  Index: SizeInt;
begin
  Index := FindKey(Key);
  if Index < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create(KeyText(Key));
  RemoveEntry(Index);
end;

function TPyDict.EntryIter(Reverse: Boolean): IPairs;
begin
  Result := specialize TPyDictItems<K, V>.Create(Self, Reverse);
end;

function TPyDict.Iter: IKeys;
begin
  Result := specialize TPyPairKeys<K, V>.Create(IterItems);
end;

function TPyDict.IterItems: IPairs;
begin
  Result := EntryIter(False);
end;

function TPyDict.Reversed: IKeys;
begin
  Result := specialize TPyPairKeys<K, V>.Create(ReversedItems);
end;

function TPyDict.ReversedItems: IPairs;
begin
  Result := EntryIter(True);
end;

function TPyDict.Len: SizeInt;
begin
  Result := FUsed;
end;

function TPyDict.Contains(const Key: K): Boolean;
begin
  Result := FindKey(Key) >= 0;
end;

function TPyDict.Get(const Key: K; const Default: V): V;
begin
  if not TryGet(Key, Result) then
    Result := Default;
end;

function TPyDict.TryGet(const Key: K; out Value: V): Boolean;
begin
  Result := FindValue(Key, Value);
end;

function TPyDict.FindValue(const Key: K; out Value: V): Boolean;
var
  Index: SizeInt;
begin
  Index := FindKey(Key);
  Result := Index >= 0;
  if Result then
    Value := FEntries[Index].Item.Value
  else
    Value := Default(V);
end;

function TPyDict.Pop(const Key: K): V;
var
  Index: SizeInt;
begin
  Index := FindKey(Key);
  if Index < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create(KeyText(Key));
  Result := FEntries[Index].Item.Value;
  RemoveEntry(Index);
end;

function TPyDict.Pop(const Key: K; const Default: V): V;
var
  Index: SizeInt;
begin
  Index := FindKey(Key);
  if Index < 0 then
    Exit(Default);
  Result := FEntries[Index].Item.Value;
  RemoveEntry(Index);
end;

function TPyDict.PopItem: TPair;
var
  Index: SizeInt;
begin
  if FUsed = 0 then
    TPyDictTable.RaiseKeyError('popitem(): dictionary is empty');
  Index := FCount - 1;
  while not FEntries[Index].Used do
    Dec(Index);
  Result := FEntries[Index].Item;
  RemoveEntry(Index);
  { the place in the array is free again, but FUsable stays: the slot
    in the table still has a mark }
  FCount := Index;
end;

function TPyDict.SetDefault(const Key: K; const Default: V): V;
var
  Hash: LongWord;
  Index: SizeInt;
begin
  Hash := HashOf(Key);
  Index := Find(Key, Hash);
  if Index < 0 then
    Index := Insert(Key, Hash, Default);
  Result := FEntries[Index].Item.Value;
end;

procedure TPyDict.Clear;
begin
  FIndices := nil;
  FEntries := nil;
  FLogSize := 0;
  FUsed := 0;
  FCount := 0;
  FUsable := 0;
end;

procedure TPyDict.CloneFrom(Other: specialize TPyDict<K, V>);
begin
  { gaps included }
  FIndices := System.Copy(Other.FIndices);
  FEntries := System.Copy(Other.FEntries);
  FLogSize := Other.FLogSize;
  FUsed := Other.FUsed;
  FCount := Other.FCount;
  FUsable := Other.FUsable;
end;

procedure TPyDict.Merge(Other: specialize TPyDict<K, V>);
var
  Count, I, Size: SizeInt;
  Item: TPair;
begin
  if (Other = Self) or (Other.FUsed = 0) then
    Exit;
  Size := SizeInt(1) shl Other.FLogSize;
  { a table without gaps that is just large enough is copied as it is }
  if (FUsed = 0) and (Other.FUsed = Other.FCount) and
    ((Other.FLogSize = TPyDictTable.LogMinSize) or
    (TPyDictTable.UsableFraction(Size div 2) < Other.FUsed)) then
  begin
    CloneFrom(Other);
    Exit;
  end;
  if TPyDictTable.UsableFraction(SizeInt(1) shl FLogSize) < Other.FUsed then
    Resize(TPyDictTable.EstimateLogSize(FUsed + Other.FUsed));
  Count := Other.FCount;
  I := 0;
  while I < Other.FCount do
  begin
    if Other.FEntries[I].Used then
    begin
      Item := Other.FEntries[I].Item;
      Insert(Item.Key, Other.FEntries[I].Hash, Item.Value);
      { a function for == could do such a thing }
      if Count <> Other.FCount then
        { DOWNPORT: raise -> error code }
        raise EPyRuntimeError.Create('dict mutated during update');
    end;
    Inc(I);
  end;
end;

procedure TPyDict.Update(Other: TMapping);
var
  It: IKeys;
  Key: K;
  Value: V;
begin
  if (Other is specialize TPyDict<K, V>) and
    specialize TPyDict<K, V>(Other).HasTableOrder then
  begin
    Merge(specialize TPyDict<K, V>(Other));
    Exit;
  end;
  It := Other.Iter;
  while It.MoveNext do
  begin
    Key := It.Current;
    Value := Other.GetItem(Key);
    PutItem(Key, Value);
  end;
end;

procedure TPyDict.Update(const List: array of TPair);
var
  I: SizeInt;
begin
  for I := 0 to High(List) do
    PutItem(List[I].Key, List[I].Value);
end;

function TPyDict.DictEq(Other: specialize TPyDict<K, V>): Boolean;
var
  I, J: SizeInt;
begin
  Result := False;
  if FUsed <> Other.FUsed then
    Exit;
  I := 0;
  while I < FCount do
  begin
    if FEntries[I].Used then
    begin
      J := Other.Find(FEntries[I].Item.Key, FEntries[I].Hash);
      if J < 0 then
        Exit;
      if not SameValue(FEntries[I].Item.Value,
        Other.FEntries[J].Item.Value) then
        Exit;
    end;
    Inc(I);
  end;
  Result := True;
end;

function TPyDict.Eq(Other: TMapping): Boolean;
begin
  if Other is specialize TPyDict<K, V> then
    Result := DictEq(specialize TPyDict<K, V>(Other))
  else
    { dict does not know the other class, so that one decides }
    Result := Other.Eq(Self);
end;

function TPyDict.CopyMapping: TMapping;
begin
  Result := Copy;
end;

function TPyDict.Copy: specialize TPyDict<K, V>;
var
  Plain: specialize TPyDict<K, V>;
begin
  Plain := specialize TPyDict<K, V>.Create;
  Plain.FFuncs := FFuncs;
  if FUsed > 0 then
    { a table with few gaps is copied as it is }
    if HasTableOrder and (FUsed >= FCount * 2 div 3) then
      Plain.CloneFrom(Self)
    else
      Plain.Update(Self);
  Result := Plain;
end;

function TPyDict.UnionOf(Left, Right: specialize TPyDict<K, V>):
  specialize TPyDict<K, V>;
begin
  Result := Left.Copy;
  Result.Update(Right);
end;

function TPyDict.BitOr(Other: specialize TPyDict<K, V>):
  specialize TPyDict<K, V>;
begin
  { the class of the right side comes first if it is a descendant }
  if (Other.ClassType <> ClassType) and Other.InheritsFrom(ClassType) then
    Result := Other.UnionOf(Self, Other)
  else
    Result := UnionOf(Self, Other);
end;

procedure TPyDict.IOr(Other: TMapping);
begin
  Update(Other);
end;

procedure TPyDict.IOr(const List: array of TPair);
begin
  Update(List);
end;

constructor TPyDictItems.Create(ADict: TDictT; AReverse: Boolean);
begin
  inherited Create;
  FDict := ADict;
  FReverse := AReverse;
  FUsed := ADict.FUsed;
  FLen := ADict.FUsed;
  if AReverse then
    FPos := ADict.FCount - 1;
end;

function TPyDictItems.GetNext(out Value: TPairT): Boolean;
begin
  Value := Default(TPairT);
  Result := False;
  if FDict = nil then
    Exit;
  if FUsed <> FDict.FUsed then
  begin
    FUsed := -1;        { the error comes again at every call }
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create(
      'dictionary changed size during iteration');
  end;
  if FReverse then
  begin
    { a new table may be shorter than the old one }
    while (FPos >= 0) and ((FPos > High(FDict.FEntries)) or
      not FDict.FEntries[FPos].Used) do
      Dec(FPos);
    if FPos < 0 then
    begin
      FDict := nil;
      Exit;
    end;
  end
  else
  begin
    while (FPos < FDict.FCount) and not FDict.FEntries[FPos].Used do
      Inc(FPos);
    if FPos >= FDict.FCount then
    begin
      FDict := nil;
      Exit;
    end;
    if FLen = 0 then
    begin
      FDict := nil;
      { DOWNPORT: raise -> error code }
      raise EPyRuntimeError.Create(
        'dictionary keys changed during iteration');
    end;
  end;
  Value := FDict.FEntries[FPos].Item;
  Dec(FLen);
  if FReverse then
    Dec(FPos)
  else
    Inc(FPos);
  Result := True;
end;

{ ---- defaultdict ---- }

constructor TPyDefaultDict.Create(AFactory: TFactory);
begin
  inherited Create;
  FFactory := AFactory;
end;

constructor TPyDefaultDict.Create(AFactory: TFactory; Other: TMapping);
begin
  Create(AFactory);
  FFuncs := Other.FFuncs;
  Update(Other);
end;

constructor TPyDefaultDict.Create(AFactory: TFactoryMethod);
begin
  inherited Create;
  FFactoryMethod := AFactory;
end;

constructor TPyDefaultDict.Create(AFactory: TFactoryMethod;
  Other: TMapping);
begin
  Create(AFactory);
  FFuncs := Other.FFuncs;
  Update(Other);
end;

function TPyDefaultDict.TypeName: string;
begin
  Result := PyName;
  if Result = 'defaultdict' then
    Result := 'collections.' + Result;
end;

function TPyDefaultDict.PyName: string;
begin
  Result := 'defaultdict';
end;

function TPyDefaultDict.Missing(const Key: K; out Value: V): Boolean;
begin
  Result := True;
  if Assigned(FFactoryMethod) then
    Value := FFactoryMethod()
  else if Assigned(FFactory) then
    Value := FFactory()
  else
  begin
    Value := Default(V);
    Exit(False);
  end;
  SetItem(Key, Value);
end;

function TPyDefaultDict.NewSame: TMapping;
var
  Dict: specialize TPyDefaultDict<K, V>;
begin
  Dict := specialize TPyDefaultDict<K, V>.Create;
  Dict.FFuncs := FFuncs;
  Dict.FFactory := FFactory;
  Dict.FFactoryMethod := FFactoryMethod;
  Dict.FFactoryRepr := FFactoryRepr;
  Result := Dict;
end;

function TPyDefaultDict.ReprWith(const ItemsText: string): string;
begin
  if not (Assigned(FFactory) or Assigned(FFactoryMethod)) then
    Result := 'None'
  else if FFactoryRepr = '' then
    Result := '<function>'
  else
    Result := FFactoryRepr;
  Result := PyName + '(' + Result + ', {' + ItemsText + '})';
end;

function TPyDefaultDict.ReprBody: string;
begin
  Result := ReprWith(ItemsRepr);
end;

function TPyDefaultDict.ReprOfCycle: string;
begin
  Result := ReprWith('...');
end;

function TPyDefaultDict.CopyMapping: TMapping;
begin
  Result := Copy;
end;

function TPyDefaultDict.Copy: specialize TPyDefaultDict<K, V>;
begin
  Result := NewSame as specialize TPyDefaultDict<K, V>;
  Result.Update(Self);
end;

function TPyDefaultDict.UnionOf(Left, Right: specialize TPyDict<K, V>):
  specialize TPyDict<K, V>;
begin
  { with the factory of self, which is one of the two }
  Result := TDictT(NewSame);
  Result.Update(Left);
  Result.Update(Right);
end;

{ ---- OrderedDict ---- }

destructor TPyOrderedDict.Destroy;
begin
  ClearNodes;
  inherited Destroy;
end;

function TPyOrderedDict.TypeName: string;
begin
  Result := PyName;
  if Result = 'OrderedDict' then
    Result := 'collections.' + Result;
end;

function TPyOrderedDict.PyName: string;
begin
  Result := 'OrderedDict';
end;

procedure TPyOrderedDict.AddHead(Node: PNode);
begin
  Node^.Prev := nil;
  Node^.Next := FFirst;
  if FFirst = nil then
    FLast := Node
  else
    FFirst^.Prev := Node;
  FFirst := Node;
  Inc(FState);
end;

procedure TPyOrderedDict.AddTail(Node: PNode);
begin
  Node^.Prev := FLast;
  Node^.Next := nil;
  if FLast = nil then
    FFirst := Node
  else
    FLast^.Next := Node;
  FLast := Node;
  Inc(FState);
end;

procedure TPyOrderedDict.RemoveNode(Node: PNode);
begin
  if FFirst = Node then
    FFirst := Node^.Next
  else if Node^.Prev <> nil then
    Node^.Prev^.Next := Node^.Next;
  if FLast = Node then
    FLast := Node^.Prev
  else if Node^.Next <> nil then
    Node^.Next^.Prev := Node^.Prev;
  Node^.Prev := nil;
  Node^.Next := nil;
  Inc(FState);
end;

procedure TPyOrderedDict.ClearNodes;
var
  Node, Next: PNode;
begin
  Node := FFirst;
  FFirst := nil;
  FLast := nil;
  while Node <> nil do
  begin
    Next := Node^.Next;
    Dispose(Node);
    Node := Next;
  end;
  Inc(FState);
end;

procedure TPyOrderedDict.EntryAdded(Index: SizeInt);
var
  Node: PNode;
begin
  New(Node);
  Node^.Key := FEntries[Index].Item.Key;
  AddTail(Node);
  FEntries[Index].Node := Node;
end;

procedure TPyOrderedDict.RemoveEntry(Index: SizeInt);
var
  Node: PNode;
begin
  Node := PNode(FEntries[Index].Node);
  RemoveNode(Node);
  Dispose(Node);
  inherited RemoveEntry(Index);
end;

function TPyOrderedDict.HasTableOrder: Boolean;
begin
  Result := False;
end;

function TPyOrderedDict.NewSame: TMapping;
begin
  Result := specialize TPyOrderedDict<K, V>.Create;
  Result.FFuncs := FFuncs;
end;

function TPyOrderedDict.ReprBody: string;
begin
  if FUsed = 0 then
    Result := PyName + '()'
  else
    Result := PyName + '({' + ItemsRepr + '})';
end;

function TPyOrderedDict.ReprOfCycle: string;
begin
  Result := '...';
end;

function TPyOrderedDict.Iter: IKeys;
begin
  Result := specialize TPyPairKeys<K, V>.Create(IterItems);
end;

function TPyOrderedDict.IterItems: IPairs;
begin
  Result := specialize TPyOrderedItems<K, V>.Create(Self, False);
end;

function TPyOrderedDict.ReversedItems: IPairs;
begin
  Result := specialize TPyOrderedItems<K, V>.Create(Self, True);
end;

function TPyOrderedDict.PopItem: TPair;
begin
  Result := PopItem(True);
end;

function TPyOrderedDict.PopItem(Last: Boolean): TPair;
var
  Index: SizeInt;
begin
  if FFirst = nil then
    TPyDictTable.RaiseKeyError('dictionary is empty');
  if Last then
    Index := FindKey(FLast^.Key)
  else
    Index := FindKey(FFirst^.Key);
  Result := FEntries[Index].Item;
  RemoveEntry(Index);
end;

procedure TPyOrderedDict.MoveToEnd(const Key: K; Last: Boolean);
var
  Index: SizeInt;
  Node: PNode;
begin
  Index := FindKey(Key);
  if Index < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create(KeyText(Key));
  Node := PNode(FEntries[Index].Node);
  if Last then
  begin
    if Node <> FLast then
    begin
      RemoveNode(Node);
      AddTail(Node);
    end;
  end
  else if Node <> FFirst then
  begin
    RemoveNode(Node);
    AddHead(Node);
  end;
end;

procedure TPyOrderedDict.Clear;
begin
  inherited Clear;
  ClearNodes;
end;

procedure TPyOrderedDict.Update(Other: TMapping);
var
  It: IKeys;
  List: TPairs;
  Key: K;
  Value: V;
begin
  if Other.ClassType = TDictT then
  begin
    { a plain dictionary is read at once }
    List := Other.Pairs;
    Update(List);
    Exit;
  end;
  It := Other.Iter;
  while It.MoveNext do
  begin
    Key := It.Current;
    Value := Other.GetItem(Key);
    SetItem(Key, Value);
  end;
end;

procedure TPyOrderedDict.Update(const List: array of TPair);
var
  I: SizeInt;
begin
  for I := 0 to High(List) do
    SetItem(List[I].Key, List[I].Value);
end;

function TPyOrderedDict.Eq(Other: TMapping): Boolean;
var
  A, B: PNode;
begin
  Result := inherited Eq(Other);
  if not (Result and (Other is specialize TPyOrderedDict<K, V>)) then
    Exit;
  { the same items; now their order }
  A := FFirst;
  B := specialize TPyOrderedDict<K, V>(Other).FFirst;
  while (A <> nil) and (B <> nil) do
  begin
    if FindKey(A^.Key) <> FindKey(B^.Key) then
      Exit(False);
    A := A^.Next;
    B := B^.Next;
  end;
end;

function TPyOrderedDict.CopyMapping: TMapping;
begin
  Result := Copy;
end;

function TPyOrderedDict.Copy: specialize TPyOrderedDict<K, V>;
begin
  Result := NewSame as specialize TPyOrderedDict<K, V>;
  Result.Update(Self);
end;

function TPyOrderedDict.UnionOf(Left, Right: specialize TPyDict<K, V>):
  specialize TPyDict<K, V>;
begin
  Result := TDictT(NewSame);
  Result.Update(Left);
  Result.Update(Right);
end;

constructor TPyOrderedItems.Create(ADict: TDictT; AReverse: Boolean);
begin
  inherited Create;
  FDict := ADict;
  FReverse := AReverse;
  if AReverse then
    FNode := ADict.FLast
  else
    FNode := ADict.FFirst;
  FSize := ADict.FUsed;
  FState := ADict.FState;
end;

function TPyOrderedItems.GetNext(out Value: TPairT): Boolean;
begin
  Value := Default(TPairT);
  Result := False;
  if FDict = nil then
    Exit;
  if FNode = nil then
  begin
    FDict := nil;
    Exit;
  end;
  { as long as the state is the same, the node exists }
  if FDict.FState <> FState then
  begin
    FDict := nil;
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create('OrderedDict mutated during iteration');
  end;
  Value.Key := TDictT.PNode(FNode)^.Key;
  FDict.TryGet(Value.Key, Value.Value);
  if FReverse then
    FNode := TDictT.PNode(FNode)^.Prev
  else
    FNode := TDictT.PNode(FNode)^.Next;
  Result := True;
end;

{ ---- Counter ---- }

constructor TPyCounter.Create(const List: array of K);
begin
  inherited Create;
  Update(List);
end;

constructor TPyCounter.Create(const Source: IKeys);
begin
  inherited Create;
  Update(Source);
end;

constructor TPyCounter.CreateFromKeys(const KeyList: array of K;
  const Value: C);
begin
  inherited CreateFromKeys(KeyList, Value);
  { DOWNPORT: raise -> error code }
  raise EPyNotImplementedError.Create('Counter.fromkeys() is undefined.' +
    '  Use Counter(iterable) instead.');
end;

function TPyCounter.PyName: string;
begin
  Result := 'Counter';
end;

function TPyCounter.Missing(const Key: K; out Value: C): Boolean;
begin
  Value := 0;
  Result := True;
end;

function TPyCounter.NewSame: TMapping;
begin
  Result := NewCounter;
end;

function TPyCounter.NewCounter: TCounterT;
begin
  Result := specialize TPyCounter<K, C>.Create;
  Result.FFuncs := FFuncs;
end;

procedure TPyCounter.Put(const Key: K; const Count: C);
begin
  SetItem(Key, Count);
end;

procedure TPyCounter.DelItem(const Key: K);
begin
  if Contains(Key) then
    inherited DelItem(Key);
end;

procedure TPyCounter.Update(Other: TMapping);
var
  It: IPairs;
  Item: TPair;
  Count: C;
begin
  { an empty counter takes the items as they are }
  if FUsed = 0 then
  begin
    inherited Update(Other);
    Exit;
  end;
  It := Other.IterItems;
  while It.MoveNext do
  begin
    Item := It.Current;
    TryGet(Item.Key, Count);
    Put(Item.Key, Item.Value + Count);
  end;
end;

procedure TPyCounter.Update(const List: array of TPair);
var
  I: SizeInt;
  Count: C;
begin
  for I := 0 to High(List) do
  begin
    TryGet(List[I].Key, Count);
    Put(List[I].Key, List[I].Value + Count);
  end;
end;

procedure TPyCounter.Update(const List: array of K);
var
  I: SizeInt;
  Count, One: C;
begin
  One := 1;
  for I := 0 to High(List) do
  begin
    TryGet(List[I], Count);
    Put(List[I], Count + One);
  end;
end;

procedure TPyCounter.Update(const Source: IKeys);
var
  Key: K;
  Count, One: C;
begin
  One := 1;
  while Source.MoveNext do
  begin
    Key := Source.Current;
    TryGet(Key, Count);
    Put(Key, Count + One);
  end;
end;

procedure TPyCounter.Subtract(Other: TMapping);
var
  It: IPairs;
  Item: TPair;
  Count: C;
begin
  It := Other.IterItems;
  while It.MoveNext do
  begin
    Item := It.Current;
    TryGet(Item.Key, Count);
    Put(Item.Key, Count - Item.Value);
  end;
end;

procedure TPyCounter.Subtract(const List: array of K);
var
  I: SizeInt;
  Count, One: C;
begin
  One := 1;
  for I := 0 to High(List) do
  begin
    TryGet(List[I], Count);
    Put(List[I], Count - One);
  end;
end;

procedure TPyCounter.Subtract(const Source: IKeys);
var
  Key: K;
  Count, One: C;
begin
  One := 1;
  while Source.MoveNext do
  begin
    Key := Source.Current;
    TryGet(Key, Count);
    Put(Key, Count - One);
  end;
end;

function TPyCounter.Total: C;
var
  List: TValues;
  I: SizeInt;
begin
  Result := 0;
  List := Values;
  for I := 0 to High(List) do
    Result := Result + List[I];
end;

function TPyCounter.LessCount(const A, B: TPair): Boolean;
begin
  Result := A.Value < B.Value;
end;

function TPyCounter.MostCommon: TPairs;
var
  List: TPairs;
begin
  List := Pairs;
  { equal counts stay in the order in which the keys were added }
  specialize TPyStableSort<TPair>.Sort(List, @LessCount, True);
  Result := List;
end;

function TPyCounter.MostCommon(N: Int64): TPairs;
begin
  Result := nil;
  if N <= 0 then
    Exit;
  Result := MostCommon();
  if N < Length(Result) then
    SetLength(Result, N);
end;

function TPyCounter.Elements: IKeys;
begin
  Result := specialize TPyElements<K, C>.Create(IterItems);
end;

function TPyCounter.ReprBody: string;
var
  List: TPairs;
  I: SizeInt;
begin
  if FUsed = 0 then
    Exit(PyName + '()');
  Result := PyName + '({';
  List := MostCommon;
  for I := 0 to High(List) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + KeyText(List[I].Key) + ': ';
    Result := Result + ValueText(List[I].Value);
  end;
  Result := Result + '})';
end;

function TPyCounter.UnionOf(Left, Right: specialize TPyDict<K, C>):
  specialize TPyDict<K, C>;
begin
  if (Left is TCounterT) and (Right is TCounterT) then
    Result := TCounterT(Left).BitOr(TCounterT(Right))
  else if Left = Self then
    { Counter.__or__ gives NotImplemented, and the right side is asked }
    Result := Right.UnionOf(Left, Right)
  else
    Result := inherited UnionOf(Left, Right);
end;

function TPyCounter.CopyMapping: TMapping;
begin
  Result := Copy;
end;

function TPyCounter.Copy: TCounterT;
begin
  Result := NewSame as TCounterT;
  Result.Update(Self);
end;

function TPyCounter.Eq(Other: TMapping): Boolean;
var
  B: TCounterT;
  Key: K;
begin
  if not (Other is TCounterT) then
    Exit(inherited Eq(Other));
  B := TCounterT(Other);
  for Key in Keys do
    if not (Self[Key] = B[Key]) then
      Exit(False);
  for Key in B.Keys do
    if not (Self[Key] = B[Key]) then
      Exit(False);
  Result := True;
end;

function TPyCounter.Le(Other: TCounterT): Boolean;
var
  Key: K;
begin
  for Key in Keys do
    if not (Self[Key] <= Other[Key]) then
      Exit(False);
  for Key in Other.Keys do
    if not (Self[Key] <= Other[Key]) then
      Exit(False);
  Result := True;
end;

function TPyCounter.Lt(Other: TCounterT): Boolean;
begin
  Result := Le(Other) and not Eq(Other);
end;

function TPyCounter.Ge(Other: TCounterT): Boolean;
begin
  Result := Other.Le(Self);
end;

function TPyCounter.Gt(Other: TCounterT): Boolean;
begin
  Result := Ge(Other) and not Eq(Other);
end;

function TPyCounter.Add(Other: TCounterT): TCounterT;
var
  Item: TPair;
  Count, Zero: C;
begin
  Zero := 0;
  Result := NewCounter;
  for Item in Pairs do
  begin
    Count := Item.Value + Other[Item.Key];
    if Count > Zero then
      Result.Put(Item.Key, Count);
  end;
  for Item in Other.Pairs do
    if not Contains(Item.Key) and (Item.Value > Zero) then
      Result.Put(Item.Key, Item.Value);
end;

function TPyCounter.Sub(Other: TCounterT): TCounterT;
var
  Item: TPair;
  Count, Zero: C;
begin
  Zero := 0;
  Result := NewCounter;
  for Item in Pairs do
  begin
    Count := Item.Value - Other[Item.Key];
    if Count > Zero then
      Result.Put(Item.Key, Count);
  end;
  for Item in Other.Pairs do
    if not Contains(Item.Key) and (Item.Value < Zero) then
      Result.Put(Item.Key, Zero - Item.Value);
end;

function TPyCounter.BitOr(Other: TCounterT): TCounterT;
var
  Item: TPair;
  Count, Zero: C;
begin
  Zero := 0;
  Result := NewCounter;
  for Item in Pairs do
  begin
    { the larger count }
    Count := Other[Item.Key];
    if not (Item.Value < Count) then
      Count := Item.Value;
    if Count > Zero then
      Result.Put(Item.Key, Count);
  end;
  for Item in Other.Pairs do
    if not Contains(Item.Key) and (Item.Value > Zero) then
      Result.Put(Item.Key, Item.Value);
end;

function TPyCounter.BitAnd(Other: TCounterT): TCounterT;
var
  Item: TPair;
  Count, Zero: C;
begin
  Zero := 0;
  Result := NewCounter;
  for Item in Pairs do
  begin
    { the smaller count }
    Count := Other[Item.Key];
    if Item.Value < Count then
      Count := Item.Value;
    if Count > Zero then
      Result.Put(Item.Key, Count);
  end;
end;

function TPyCounter.Pos: TCounterT;
var
  Item: TPair;
  Zero: C;
begin
  Zero := 0;
  Result := NewCounter;
  for Item in Pairs do
    if Item.Value > Zero then
      Result.Put(Item.Key, Item.Value);
end;

function TPyCounter.Neg: TCounterT;
var
  Item: TPair;
  Zero: C;
begin
  Zero := 0;
  Result := NewCounter;
  for Item in Pairs do
    if Item.Value < Zero then
      Result.Put(Item.Key, Zero - Item.Value);
end;

procedure TPyCounter.KeepPositive;
var
  Item: TPair;
  Zero: C;
begin
  Zero := 0;
  for Item in Pairs do
    if not (Item.Value > Zero) then
      DelItem(Item.Key);
end;

procedure TPyCounter.IAdd(Other: TMapping);
var
  It: IPairs;
  Item: TPair;
begin
  It := Other.IterItems;
  while It.MoveNext do
  begin
    Item := It.Current;
    Put(Item.Key, Self[Item.Key] + Item.Value);
  end;
  KeepPositive;
end;

procedure TPyCounter.ISub(Other: TMapping);
var
  It: IPairs;
  Item: TPair;
begin
  It := Other.IterItems;
  while It.MoveNext do
  begin
    Item := It.Current;
    Put(Item.Key, Self[Item.Key] - Item.Value);
  end;
  KeepPositive;
end;

procedure TPyCounter.IOr(Other: TMapping);
var
  It: IPairs;
  Item: TPair;
begin
  It := Other.IterItems;
  while It.MoveNext do
  begin
    Item := It.Current;
    if Item.Value > Self[Item.Key] then
      Put(Item.Key, Item.Value);
  end;
  KeepPositive;
end;

procedure TPyCounter.IAnd(Other: TCounterT);
var
  Item: TPair;
  Count: C;
begin
  for Item in Pairs do
  begin
    Count := Other[Item.Key];
    if Count < Item.Value then
      Put(Item.Key, Count);
  end;
  KeepPositive;
end;

constructor TPyElements.Create(const Items: IPairs);
begin
  inherited Create;
  FItems := Items;
  FLeft := 0;
end;

function TPyElements.GetNext(out Value: K): Boolean;
var
  Zero, One: C;
begin
  Zero := 0;
  One := 1;
  while not (FLeft > Zero) do
  begin
    if not FItems.MoveNext then
    begin
      Value := Default(K);
      Exit(False);
    end;
    if GetTypeKind(C) = tkFloat then
      { DOWNPORT: raise -> error code }
      raise EPyTypeError.Create(
        '''float'' object cannot be interpreted as an integer');
    FKey := FItems.Current.Key;
    FLeft := FItems.Current.Value;
  end;
  FLeft := FLeft - One;
  Value := FKey;
  Result := True;
end;

{ ---- ChainMap ---- }

constructor TPyChainMap.Create;
begin
  inherited Create;
  SetLength(Maps, 1);
  Maps[0] := OwnDict;
end;

constructor TPyChainMap.Create(const AMaps: array of TMapping);
var
  I: SizeInt;
begin
  inherited Create;
  if Length(AMaps) = 0 then
  begin
    SetLength(Maps, 1);
    Maps[0] := OwnDict;
    Exit;
  end;
  FFuncs := AMaps[0].FFuncs;
  SetLength(Maps, Length(AMaps));
  for I := 0 to High(AMaps) do
    Maps[I] := AMaps[I];
end;

constructor TPyChainMap.CreateFromKeys(const KeyList: array of K;
  const Value: V);
var
  I: SizeInt;
begin
  Create;
  for I := 0 to High(KeyList) do
    Maps[0].SetItem(KeyList[I], Value);
end;

destructor TPyChainMap.Destroy;
begin
  FOwned.Free;
  inherited Destroy;
end;

function TPyChainMap.OwnDict: TMapping;
begin
  { there is never more than one }
  FOwned := specialize TPyDict<K, V>.Create;
  FOwned.FFuncs := FFuncs;
  Result := FOwned;
end;

function TPyChainMap.NewSame: TMapping;
begin
  Result := specialize TPyChainMap<K, V>.Create;
  Result.FFuncs := FFuncs;
  specialize TPyChainMap<K, V>(Result).FOwned.FFuncs := FFuncs;
end;

function TPyChainMap.PyName: string;
begin
  Result := 'ChainMap';
end;

function TPyChainMap.ReprBody: string;
var
  I: SizeInt;
begin
  Result := PyName + '(';
  for I := 0 to High(Maps) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Maps[I].Repr;
  end;
  Result := Result + ')';
end;

function TPyChainMap.ReprOfCycle: string;
begin
  Result := '...';
end;

function TPyChainMap.Lookup(const Key: K; out Value: V): Boolean;
var
  I: SizeInt;
begin
  { self[key] of every map, so that a defaultdict makes a value }
  for I := 0 to High(Maps) do
    if Maps[I].Lookup(Key, Value) then
      Exit(True);
  Result := Missing(Key, Value);
end;

procedure TPyChainMap.SetItem(const Key: K; const Value: V);
begin
  Maps[0].SetItem(Key, Value);
end;

procedure TPyChainMap.DelItem(const Key: K);
begin
  try
    Maps[0].DelItem(Key);
  except
    on EPyKeyError do
      TPyDictTable.RaiseKeyError('Key not found in the first mapping: ' +
        KeyText(Key));
  end;
end;

function TPyChainMap.Iter: IKeys;
var
  Union: specialize TPyDict<K, V>;
  Key: K;
  I: SizeInt;
begin
  { the keys of the last map come first }
  Union := specialize TPyDict<K, V>.Create;
  try
    Union.FFuncs := FFuncs;
    for I := High(Maps) downto 0 do
      for Key in Maps[I].Keys do
        Union.PutItem(Key, Default(V));
    Result := specialize TArrayIterator<K>.Create(Union.Keys);
  finally
    Union.Free;
  end;
end;

function TPyChainMap.Len: SizeInt;
begin
  Result := Length(Keys);
end;

function TPyChainMap.Contains(const Key: K): Boolean;
var
  I: SizeInt;
begin
  for I := 0 to High(Maps) do
    if Maps[I].Contains(Key) then
      Exit(True);
  Result := False;
end;

function TPyChainMap.Bool: Boolean;
var
  I: SizeInt;
begin
  for I := 0 to High(Maps) do
    if Maps[I].Bool then
      Exit(True);
  Result := False;
end;

function TPyChainMap.Get(const Key: K; const Default: V): V;
begin
  if Contains(Key) then
    Result := GetItem(Key)
  else
    Result := Default;
end;

function TPyChainMap.TryGet(const Key: K; out Value: V): Boolean;
begin
  Result := Contains(Key);
  if Result then
    Value := GetItem(Key)
  else
    Value := Default(V);
end;

function TPyChainMap.Pop(const Key: K): V;
begin
  Result := Default(V);
  try
    Result := Maps[0].Pop(Key);
  except
    on EPyKeyError do
      TPyDictTable.RaiseKeyError('Key not found in the first mapping: ' +
        KeyText(Key));
  end;
end;

function TPyChainMap.Pop(const Key: K; const Default: V): V;
begin
  Result := Maps[0].Pop(Key, Default);
end;

function TPyChainMap.PopItem: TPair;
begin
  Result := Default(TPair);
  try
    Result := Maps[0].PopItem;
  except
    on EPyKeyError do
      TPyDictTable.RaiseKeyError('No keys found in the first mapping.');
  end;
end;

procedure TPyChainMap.Clear;
begin
  Maps[0].Clear;
end;

function TPyChainMap.CopyMapping: TMapping;
begin
  Result := Copy;
end;

function TPyChainMap.Copy: TChainMapT;
begin
  Result := NewSame as TChainMapT;
  FreeAndNil(Result.FOwned);
  Result.Maps := System.Copy(Maps);
  { a new copy of the first map, and the others themselves }
  Result.FOwned := Maps[0].CopyMapping;
  Result.Maps[0] := Result.FOwned;
end;

function TPyChainMap.NewChild(M: TMapping): TChainMapT;
var
  I: SizeInt;
begin
  Result := NewSame as TChainMapT;
  if M <> nil then
  begin
    FreeAndNil(Result.FOwned);
    Result.Maps[0] := M;
  end;
  SetLength(Result.Maps, Length(Maps) + 1);
  for I := 0 to High(Maps) do
    Result.Maps[I + 1] := Maps[I];
end;

function TPyChainMap.Parents: TChainMapT;
begin
  Result := NewSame as TChainMapT;
  if Length(Maps) > 1 then
  begin
    FreeAndNil(Result.FOwned);
    Result.Maps := System.Copy(Maps, 1, Length(Maps) - 1);
  end;
end;

function TPyChainMap.BitOr(Other: TMapping): TChainMapT;
begin
  Result := Copy;
  Result.Maps[0].Update(Other);
end;

function TPyChainMap.RBitOr(Other: TMapping): TChainMapT;
var
  I: SizeInt;
begin
  Result := NewSame as TChainMapT;
  Result.Maps[0].Update(Other);
  for I := High(Maps) downto 0 do
    Result.Maps[0].Update(Maps[I]);
end;

procedure TPyChainMap.IOr(Other: TMapping);
begin
  Maps[0].Update(Other);
end;

{ ---- UserDict ---- }

constructor TPyUserDict.Create;
begin
  inherited Create;
  NeedData;
end;

constructor TPyUserDict.Create(Other: TMapping);
begin
  Create;
  FFuncs := Other.FFuncs;
  Update(Other);
end;

constructor TPyUserDict.Create(const List: array of TPair);
begin
  Create;
  Update(List);
end;

constructor TPyUserDict.Create(const KeyList: array of K;
  const ValueList: array of V);
var
  I: SizeInt;
begin
  Create;
  if Length(KeyList) <> Length(ValueList) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('there must be a value for each key');
  for I := 0 to High(KeyList) do
    SetItem(KeyList[I], ValueList[I]);
end;

constructor TPyUserDict.CreateFromKeys(const KeyList: array of K;
  const Value: V);
var
  I: SizeInt;
begin
  Create;
  for I := 0 to High(KeyList) do
    SetItem(KeyList[I], Value);
end;

destructor TPyUserDict.Destroy;
begin
  FData.Free;
  inherited Destroy;
end;

procedure TPyUserDict.NeedData;
begin
  FData := TDictT.Create;
end;

function TPyUserDict.NewSame: TMapping;
begin
  Result := TUserDictT.Create;
  Result.FFuncs := FFuncs;
end;

function TPyUserDict.PyName: string;
begin
  Result := 'UserDict';
end;

function TPyUserDict.ReprBody: string;
begin
  FData.FFuncs := FFuncs;
  Result := FData.Repr;
end;

function TPyUserDict.Lookup(const Key: K; out Value: V): Boolean;
begin
  FData.FFuncs := FFuncs;
  Result := FData.TryGet(Key, Value);
  if not Result then
    Result := Missing(Key, Value);
end;

procedure TPyUserDict.SetItem(const Key: K; const Value: V);
begin
  FData.FFuncs := FFuncs;
  FData.SetItem(Key, Value);
end;

procedure TPyUserDict.DelItem(const Key: K);
begin
  FData.FFuncs := FFuncs;
  FData.DelItem(Key);
end;

function TPyUserDict.Iter: IKeys;
begin
  Result := FData.Iter;
end;

function TPyUserDict.Len: SizeInt;
begin
  Result := FData.Len;
end;

function TPyUserDict.Contains(const Key: K): Boolean;
begin
  FData.FFuncs := FFuncs;
  Result := FData.Contains(Key);
end;

function TPyUserDict.Get(const Key: K; const Default: V): V;
begin
  if Contains(Key) then
    Result := GetItem(Key)
  else
    Result := Default;
end;

function TPyUserDict.TryGet(const Key: K; out Value: V): Boolean;
begin
  Result := Contains(Key);
  if Result then
    Value := GetItem(Key)
  else
    Value := Default(V);
end;

function TPyUserDict.CopyMapping: TMapping;
begin
  Result := Copy;
end;

function TPyUserDict.Copy: TUserDictT;
begin
  Result := NewSame as TUserDictT;
  Result.Update(Self);
end;

function TPyUserDict.PlainOr(Left, Right: TMapping): TUserDictT;
var
  Union: TDictT;
begin
  { the union is made of the data, and then goes through Update }
  if Left is TUserDictT then
    Left := TUserDictT(Left).FData;
  if Right is TUserDictT then
    Right := TUserDictT(Right).FData;
  Union := TDictT.Create;
  try
    Union.FFuncs := FFuncs;
    Union.Update(Left);
    Union.Update(Right);
    Result := NewSame as TUserDictT;
    Result.Update(Union);
  finally
    Union.Free;
  end;
end;

function TPyUserDict.BitOr(Other: TMapping): TUserDictT;
begin
  Result := PlainOr(Self, Other);
end;

function TPyUserDict.RBitOr(Other: TMapping): TUserDictT;
begin
  Result := PlainOr(Other, Self);
end;

procedure TPyUserDict.IOr(Other: TMapping);
begin
  FData.FFuncs := FFuncs;
  if Other is TUserDictT then
    FData.Update(TUserDictT(Other).FData)
  else
    FData.Update(Other);
end;

{ ---- UserList ---- }

constructor TPyUserList.Create;
begin
  inherited Create;
end;

constructor TPyUserList.Create(const Items: array of T);
begin
  Create;
  Extend(Items);
end;

constructor TPyUserList.Create(const Items: IIter);
begin
  Create;
  Data := Items.ToArray;
end;

constructor TPyUserList.Create(Other: TListT);
begin
  Create;
  FOnEqual := Other.FOnEqual;
  FOnCompare := Other.FOnCompare;
  FOnRepr := Other.FOnRepr;
  Data := System.Copy(Other.Data);
end;

function TPyUserList.NewSame: TListT;
begin
  Result := TListT.Create;
  Result.FOnEqual := FOnEqual;
  Result.FOnCompare := FOnCompare;
  Result.FOnRepr := FOnRepr;
end;

function TPyUserList.SameItem(const A, B: T): Boolean;
begin
  if Assigned(FOnEqual) then
    Result := FOnEqual(A, B)
  else
    Result := specialize TPyTools<T>.Same(A, B);
end;

function TPyUserList.CompareItems(const A, B: T): Integer;
begin
  if Assigned(FOnCompare) then
    Result := FOnCompare(A, B)
  else
    Result := specialize TIterDefault<T>.Compare(A, B);
end;

function TPyUserList.LessItem(const A, B: T): Boolean;
begin
  if Assigned(FSortBy) then
    Result := FSortBy(A, B) < 0
  else
    Result := CompareItems(A, B) < 0;
end;

procedure TPyUserList.CheckIndex(var Index: Int64; const Msg: string);
begin
  if Index < 0 then
    Inc(Index, Length(Data));
  if (Index < 0) or (Index >= Length(Data)) then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create(Msg);
end;

function TPyUserList.GetItem(Index: Int64): T;
begin
  CheckIndex(Index, 'list index out of range');
  Result := Data[Index];
end;

procedure TPyUserList.SetItem(Index: Int64; const Value: T);
begin
  CheckIndex(Index, 'list assignment index out of range');
  Data[Index] := Value;
end;

procedure TPyUserList.Delete(Index: Int64);
begin
  CheckIndex(Index, 'list assignment index out of range');
  Replace(Index, 1, []);
end;

procedure TPyUserList.Replace(Start, Count: SizeInt;
  const Items: array of T);
var
  Tail, Added: TItems;
  I, N: SizeInt;
begin
  { Items may be Data itself, so both are copied first }
  Added := nil;
  SetLength(Added, Length(Items));
  for I := 0 to High(Items) do
    Added[I] := Items[I];
  Tail := System.Copy(Data, Start + Count, Length(Data));
  SetLength(Data, Start + Length(Added) + Length(Tail));
  for I := 0 to High(Added) do
    Data[Start + I] := Added[I];
  N := Start + Length(Added);
  for I := 0 to High(Tail) do
    Data[N + I] := Tail[I];
end;

procedure TPyUserList.Append(const Item: T);
begin
  System.Insert(Item, Data, Length(Data));
end;

procedure TPyUserList.Extend(const Items: array of T);
var
  I, N: SizeInt;
  Added: TItems;
begin
  Added := nil;
  SetLength(Added, Length(Items));
  for I := 0 to High(Items) do
    Added[I] := Items[I];
  N := Length(Data);
  SetLength(Data, N + Length(Added));
  for I := 0 to High(Added) do
    Data[N + I] := Added[I];
end;

procedure TPyUserList.Extend(const Items: IIter);
begin
  { one at a time: the iterator may be one of this list }
  while Items.MoveNext do
    Append(Items.Current);
end;

procedure TPyUserList.Extend(Other: TListT);
begin
  Extend(Other.Data);
end;

procedure TPyUserList.Insert(Index: Int64; const Item: T);
begin
  if Index < 0 then
    Index := Max(Index + Length(Data), 0);
  System.Insert(Item, Data, Min(Index, Length(Data)));
end;

function TPyUserList.Pop(Index: Int64): T;
begin
  if Length(Data) = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('pop from empty list');
  CheckIndex(Index, 'pop index out of range');
  Result := Data[Index];
  Replace(Index, 1, []);
end;

procedure TPyUserList.Remove(const Item: T);
var
  I: SizeInt;
begin
  for I := 0 to High(Data) do
    if SameItem(Data[I], Item) then
    begin
      Replace(I, 1, []);
      Exit;
    end;
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create('list.remove(x): x not in list');
end;

procedure TPyUserList.Clear;
begin
  Data := nil;
end;

procedure TPyUserList.Reverse;
var
  I, J: SizeInt;
  Swap: T;
begin
  J := High(Data);
  for I := 0 to Length(Data) div 2 - 1 do
  begin
    Swap := Data[I];
    Data[I] := Data[J];
    Data[J] := Swap;
    Dec(J);
  end;
end;

procedure TPyUserList.Sort(AReverse: Boolean);
begin
  Sort(nil, AReverse);
end;

procedure TPyUserList.Sort(Compare: TCompare; AReverse: Boolean);
begin
  FSortBy := Compare;
  try
    specialize TPyStableSort<T>.Sort(Data, @LessItem, AReverse);
  finally
    FSortBy := nil;
  end;
end;

function TPyUserList.AdjustSlice(var Start, Stop, Step: Int64): SizeInt;
var
  Size: Int64;

  procedure Clamp(var Bound: Int64);
  begin
    if Bound < 0 then
    begin
      Inc(Bound, Size);
      if Bound < 0 then
        Bound := -Ord(Step < 0);
    end
    else if Bound >= Size then
      Bound := Size - Ord(Step < 0);
  end;

begin
  if Step = SliceNone then
    Step := 1;
  if Step = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('slice step cannot be zero');
  Size := Length(Data);
  if Start = SliceNone then
    Start := Ord(Step < 0) * (Size - 1)
  else
    Clamp(Start);
  if Stop <> SliceNone then
    Clamp(Stop)
  else if Step < 0 then
    Stop := -1
  else
    Stop := Size;
  Result := 0;
  if Step < 0 then
  begin
    if Stop < Start then
      Result := (Start - Stop - 1) div -Step + 1;
  end
  else if Start < Stop then
    Result := (Stop - Start - 1) div Step + 1;
end;

function TPyUserList.GetSlice(Start, Stop, Step: Int64): TListT;
var
  I, N: SizeInt;
begin
  N := AdjustSlice(Start, Stop, Step);
  Result := NewSame;
  SetLength(Result.Data, N);
  for I := 0 to N - 1 do
    Result.Data[I] := Data[Start + I * Step];
end;

procedure TPyUserList.SetSlice(Start, Stop: Int64;
  const Items: array of T; Step: Int64);
var
  I, N: SizeInt;
  Added: TItems;
begin
  N := AdjustSlice(Start, Stop, Step);
  if Step = 1 then
  begin
    Replace(Start, Max(Stop - Start, 0), Items);
    Exit;
  end;
  if Length(Items) <> N then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.CreateFmt('attempt to assign sequence of size %d ' +
      'to extended slice of size %d', [Int64(Length(Items)), Int64(N)]);
  Added := nil;
  SetLength(Added, N);
  for I := 0 to N - 1 do
    Added[I] := Items[I];
  for I := 0 to N - 1 do
    Data[Start + I * Step] := Added[I];
end;

procedure TPyUserList.DelSlice(Start, Stop, Step: Int64);
var
  I, N, Skip, Dest: SizeInt;
begin
  N := AdjustSlice(Start, Stop, Step);
  if N = 0 then
    Exit;
  { from the lowest index up }
  if Step < 0 then
  begin
    Start := Start + (N - 1) * Step;
    Step := -Step;
  end;
  Dest := Start;
  Skip := 0;
  for I := Start to High(Data) do
    if (Skip < N) and (I = Start + Skip * Step) then
      Inc(Skip)
    else
    begin
      Data[Dest] := Data[I];
      Inc(Dest);
    end;
  SetLength(Data, Dest);
end;

function TPyUserList.Len: SizeInt;
begin
  Result := Length(Data);
end;

function TPyUserList.Count(const Item: T): SizeInt;
var
  I: SizeInt;
begin
  Result := 0;
  for I := 0 to High(Data) do
    if SameItem(Data[I], Item) then
      Inc(Result);
end;

function TPyUserList.Index(const Item: T; Start, Stop: Int64): SizeInt;
var
  I: Int64;
  Text: string;
begin
  if Start < 0 then
    Start := Max(Start + Length(Data), 0);
  if Stop < 0 then
    Stop := Max(Stop + Length(Data), 0);
  I := Start;
  while (I < Stop) and (I < Length(Data)) do
  begin
    if SameItem(Data[I], Item) then
      Exit(I);
    Inc(I);
  end;
  if Assigned(FOnRepr) then
    Text := FOnRepr(Item)
  else
    Text := CollectionsX.ValueRepr(TypeInfo(T), @Item);
  Result := -1;
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create(Text + ' is not in list');
end;

function TPyUserList.Contains(const Item: T): Boolean;
var
  I: SizeInt;
begin
  for I := 0 to High(Data) do
    if SameItem(Data[I], Item) then
      Exit(True);
  Result := False;
end;

function TPyUserList.Copy: TListT;
begin
  Result := NewSame;
  Result.Data := System.Copy(Data);
end;

function TPyUserList.Add(Other: TListT): TListT;
begin
  Result := Copy;
  Result.Extend(Other.Data);
end;

function TPyUserList.Add(const Items: array of T): TListT;
begin
  Result := Copy;
  Result.Extend(Items);
end;

function TPyUserList.RAdd(const Items: array of T): TListT;
begin
  Result := NewSame;
  Result.Extend(Items);
  Result.Extend(Data);
end;

function TPyUserList.Mul(N: Int64): TListT;
begin
  Result := Copy;
  Result.IMul(N);
end;

procedure TPyUserList.IAdd(Other: TListT);
begin
  Extend(Other.Data);
end;

procedure TPyUserList.IAdd(const Items: array of T);
begin
  Extend(Items);
end;

procedure TPyUserList.IMul(N: Int64);
var
  I, Size: SizeInt;
begin
  Size := Length(Data);
  if N < 0 then
    N := 0;
  if (Size > 0) and (N > High(SizeInt) div Size) then
    { DOWNPORT: raise -> error code }
    raise EPyMemoryError.Create('');
  SetLength(Data, Size * N);
  for I := Size to High(Data) do
    Data[I] := Data[I - Size];
end;

function TPyUserList.FirstDifference(Other: TListT): SizeInt;
begin
  Result := 0;
  while (Result < Length(Data)) and (Result < Length(Other.Data)) and
    SameItem(Data[Result], Other.Data[Result]) do
    Inc(Result);
end;

function TPyUserList.Order(Other: TListT; Swap: Boolean): Integer;
var
  I: SizeInt;
begin
  I := FirstDifference(Other);
  if (I >= Length(Data)) or (I >= Length(Other.Data)) then
    { one is the start of the other: the shorter one is less }
    Exit(Sign(Length(Data) - Length(Other.Data)));
  { a NaN is neither less nor greater }
  if Swap then
  begin
    Result := 2;
    if CompareItems(Other.Data[I], Data[I]) < 0 then
      Result := 1;
  end
  else
  begin
    Result := 2;
    if CompareItems(Data[I], Other.Data[I]) < 0 then
      Result := -1;
  end;
end;

function TPyUserList.Eq(Other: TListT): Boolean;
begin
  Result := (Length(Data) = Length(Other.Data)) and
    (FirstDifference(Other) = Length(Data));
end;

function TPyUserList.Lt(Other: TListT): Boolean;
begin
  Result := Order(Other, False) = -1;
end;

function TPyUserList.Le(Other: TListT): Boolean;
begin
  Result := Order(Other, False) <= 0;
end;

function TPyUserList.Gt(Other: TListT): Boolean;
begin
  Result := Order(Other, True) = 1;
end;

function TPyUserList.Ge(Other: TListT): Boolean;
var
  I: Integer;
begin
  I := Order(Other, True);
  Result := (I = 0) or (I = 1);
end;

function TPyUserList.Iter: IIter;
begin
  Result := specialize TPyUserListIter<T>.Create(Self, False);
end;

function TPyUserList.Reversed: IIter;
begin
  Result := specialize TPyUserListIter<T>.Create(Self, True);
end;

function TPyUserList.GetEnumerator: IIter;
begin
  Result := Iter;
end;

function TPyUserList.Repr: string;
var
  I: SizeInt;
begin
  { a list can be an item of itself }
  if FInRepr then
    Exit('[...]');
  FInRepr := True;
  try
    Result := '[';
    for I := 0 to High(Data) do
    begin
      if I > 0 then
        Result := Result + ', ';
      if Assigned(FOnRepr) then
        Result := Result + FOnRepr(Data[I])
      else
        Result := Result +
          CollectionsX.ValueRepr(TypeInfo(T), @Data[I]);
    end;
    Result := Result + ']';
  finally
    FInRepr := False;
  end;
end;

function TPyUserList.ToString: ansistring;
begin
  Result := Repr;
end;

function TPyUserList.Equals(Obj: TObject): Boolean;
begin
  Result := (Obj = Self) or ((Obj is TListT) and Eq(TListT(Obj)));
end;

function TPyUserList.GetHashCode: PtrInt;
begin
  Result := 0;
  { DOWNPORT: raise -> error code }
  raise EPyTypeError.Create('unhashable type: ''UserList''');
end;

constructor TPyUserListIter.Create(AList: TListT; AReverse: Boolean);
begin
  inherited Create;
  FList := AList;
  FReverse := AReverse;
end;

function TPyUserListIter.GetNext(out Value: T): Boolean;
begin
  Value := Default(T);
  Result := False;
  if FList = nil then
    Exit;
  if FReverse and not FStarted then
    FIndex := FList.Len - 1;
  FStarted := True;
  { forwards the end is where the list ends now; backwards an item that
    is no longer there raises EPyIndexError }
  if (FIndex < 0) or (not FReverse and (FIndex >= FList.Len)) then
  begin
    FList := nil;
    Exit;
  end;
  try
    Value := FList.GetItem(FIndex);
  except
    { an iterator that raised is at its end }
    FList := nil;
    raise;
  end;
  if FReverse then
    Dec(FIndex)
  else
    Inc(FIndex);
  Result := True;
end;

end.
