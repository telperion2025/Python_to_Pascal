unit VmModColl;

{ VmModColl - the modules that CPython has in C: _collections, _functools,
  _operator and itertools.

  A translation of Modules/_collectionsmodule.c, Objects/odictobject.c,
  Modules/_functoolsmodule.c, Modules/_operator.c and
  Modules/itertoolsmodule.c of CPython v3.12.15, as far as a program can
  see them.

  Adaptations:
  - The freelist of deque blocks and the od_fast_nodes table of
    OrderedDict are optimizations that no program can see; the deque
    keeps no free blocks, and OrderedDict finds its nodes by walking
    the linked list, skipping the nodes whose hash does not match.
    The lookup is O(n) instead of O(1); only the order of __eq__ calls
    of adversarial keys can show the difference.
  - The links of the lru cache and the nodes of OrderedDict are not
    tracked by the collector, as in C; the cache and the OrderedDict
    visit them in their Traverse. A link of the cache is kept alive by
    the cache dict alone (in C the list holds one more reference); the
    wrapper holds a TRef to a link while it is out of the dict.
  - The argument-error messages of the methods name the method as
    CPython does, with the qualname of the type (partial.__setstate__,
    _lru_cache_wrapper.cache_info); VmCore.NativeMsgName would use the
    full type name, so the methods check their arguments themselves.
  - Py_TPFLAGS_METHOD_DESCRIPTOR of _lru_cache_wrapper is not set;
    a wrapper that is an attribute of a class binds through its __get__
    slot, as CPython does through lru_cache_descr_get.
  - __vectorcalloffset__, __weaklistoffset__ and __dictoffset__ are not
    exposed; CPython 3.12 does not show them as attributes either.
  - partial_new does not reuse the kwargs dict when its refcount is 1;
    no program can see the difference.
  - __sizeof__ of deque is 216 + 528 per block, the sizes of a 64-bit
    CPython; OrderedDict.__sizeof__ adds 64 for the extra fields, 8
    per place of the fast node table and 32 per node to the dict
    size. The size of the table is derived from the count, as
    VmSeq.DictSizeofM does for dict; after deletions CPython keeps a
    larger table (dummy entries consume it), so __sizeof__ can be
    smaller here than in CPython.
  - odict_repr copies through keys() and __getitem__, as PyDict_Copy
    does for a type that overrides tp_iter, so the repr follows the
    order of the linked list, not the insertion order of the dict.
  - The rich comparison of the odict view types accepts the odict view
    types on the other side; the version of VmSeq checks the type
    exactly and would reject them.
  - The pickle deprecation warnings of itertools go through
    VmTypes.WarnHook when it is set; without VmEval there is no warning.
  - _compare_digest does not keep the timing of the C loop; the result
    is the same.
  - itertools: __sizeof__ of product, combinations,
    combinations_with_replacement and permutations adds 8 per index to
    the size of the C struct (48, 56, 56 and 64 bytes on 64-bit
    CPython). CPython 3.12 keeps the basicsize of a subclass the same
    (managed dicts), so the formula holds for subclasses too.
  - itertools: the keyword check of islice and chain runs for every
    type, where C skips it for a subclass with its own tp_init.
  - itertools: PyNumber_Check of count is approximated by the number
    slots of the type; the framework has no complex numbers yet, so
    count(1j) cannot be accepted here.
  - itertools: the result tuple of product, combinations,
    combinations_with_replacement, permutations and zip_longest is
    reused when its refcount is 1, as in C.
  - itertools: __setstate__ of combinations,
    combinations_with_replacement and permutations reads the pool out
    of bounds in C when the pool is empty or r > n and crashes; the
    port raises ValueError('invalid arguments') instead.
  - itertools: count(2**63 - 1) is in the fast mode with cnt at
    PY_SSIZE_T_MAX, and its __reduce__ fails in C with a SystemError
    from Py_BuildValue; the port raises the same SystemError.
  - itertools: the __doc__ of the types is put into the type dict
    exactly, because VmCore.TextOfDoc adds a leading newline to every
    doc with a signature block; the __doc__ of the method
    chain.from_iterable and of the module function tee keeps that
    newline, as the native doc is computed on each access.
  - itertools: _tee has weakref support (tfWeak), as its C struct has
    a weakreflist; CPython 3.12 does not expose __weaklistoffset__ as
    an attribute, so neither does this port.
  - VmCore.NewTuple keeps the array it is given instead of copying it,
    so a local array that is passed to it is set to nil before it is
    filled again; otherwise the writes would land in the tuple. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, VmCore, VmTypes, VmSeq, VmEval;

type
  { operator.itemgetter: the item, or the tuple of the items; NItems how
    many; Index the fast index, -1 unless the item is one non-negative
    int }
  TVmItemGetter = class(TVmObj)
  public
    Item: TRef;
    NItems: Int64;
    Index: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { operator.attrgetter: Attr is always a tuple, of a str or of a tuple
    of str for a dotted name }
  TVmAttrGetter = class(TVmObj)
  public
    Attr: TRef;
    NAttrs: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { operator.methodcaller: the name, the positional arguments and the
    keyword arguments (nil without them) }
  TVmMethodCaller = class(TVmObj)
  public
    Name, Args, Kwds: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { functools.partial: the function, the positional arguments and the
    keyword arguments }
  TVmPartial = class(TVmObj)
  public
    Fn, Args, Kw: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { functools.KeyWrapper: the comparison and the wrapped object; Obj is
    nil in a fresh wrapper and after del obj }
  TVmKeyObject = class(TVmObj)
  public
    Cmp, Obj: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { functools._lru_list_elem: a link of the cache list. Prev and Next
    are borrowed, as in C; the dict of the cache keeps a link alive }
  TVmLruLink = class(TVmObj)
  public
    Hash: Int64;
    Key, Result: TRef;
    Prev, Next: TVmLruLink;
  end;

  { functools._lru_cache_wrapper: Root heads the circular list of links;
    Wrapper is 0 uncached, 1 infinite, 2 bounded }
  TVmLruCache = class(TVmObj)
  public
    Root: TVmLruLink;
    RootRef: TRef;
    Wrapper: Integer;
    Typed: Boolean;
    Cache, Func, KwdMark, CacheInfoType: TRef;
    Hits, Misses, MaxSize: Int64;
    constructor Create(AType: TVmType); override;
    destructor Destroy; override;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { collections.deque: items in a doubly linked list of blocks of 64;
    LeftIndex and RightIndex are the ends in the end blocks. The links
    of a block are borrowed, as in C }
  TDequeBlock = class
  public
    LeftLink, RightLink: TDequeBlock;
    Data: array[0..63] of TRef;
  end;

  TVmDeque = class(TVmObj)
  public
    LeftBlock, RightBlock: TDequeBlock;
    LeftIndex, RightIndex: Int64;
    State: QWord;
    MaxLen: Int64;
    Len: Int64;
    destructor Destroy; override;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { collections._deque_iterator and _deque_reverse_iterator: Block is
    borrowed and stays valid while State matches the deque; Counter is
    the number of items still to come }
  TVmDequeIter = class(TVmObj)
  public
    Block: TDequeBlock;
    Index: Int64;
    Deque: TRef;
    State: QWord;
    Counter: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { collections.defaultdict: a dict with a factory for missing keys }
  TVmDefDict = class(TVmDict)
  public
    DefaultFactory: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { collections._tuplegetter: the index and the doc of the member }
  TVmTupleGetter = class(TVmObj)
  public
    Index: Int64;
    Doc: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { collections.OrderedDict: a dict plus a doubly linked list of nodes
    in insertion order. The nodes are plain objects, owned by the list;
    the list is walked to find a node, there is no fast node table }
  TOdictNode = class
  public
    Key: TRef;
    Hash: Int64;
    Next, Prev: TOdictNode;
  end;

  TVmODict = class(TVmDict)
  public
    First, Last: TOdictNode;
    State: QWord;
    destructor Destroy; override;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { odict_iterator: Kind has the _odict_ITER_* bits; Current is the key
    of the current node, not the node itself, so that a deleted node
    cannot leave a dangling pointer }
  TVmODictIter = class(TVmObj)
  public
    Kind: Integer;
    ODict: TRef;
    Size: Int64;
    State: QWord;
    Current: TRef;
    Result: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools._grouper: the groupby object it belongs to and the target
    key of the group }
  TVmGrouper = class(TVmObj)
  public
    Parent, TgtKey: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.groupby: the iterator, the key function, the target key,
    the current key and value; CurrGrouper is the last grouper made,
    borrowed and only compared, as in C }
  TVmGroupBy = class(TVmObj)
  public
    It, KeyFunc, TgtKey, CurrKey, CurrValue: TRef;
    CurrGrouper: TVmGrouper;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.batched: the iterator and the size of a batch }
  TVmBatched = class(TVmObj)
  public
    It: TRef;
    BatchSize: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.pairwise: the iterator and the previous item }
  TVmPairwise = class(TVmObj)
  public
    It, Old: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools._tee_dataobject: the iterator, the link to the next data
    object, how many items were read, and the ring of LINKCELLS values }
  TVmTeeData = class(TVmObj)
  public
    It, NextLink: TRef;
    NumRead: Integer;
    Running: Boolean;
    Values: array[0..56] of TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools._tee: the shared data object and the index in its ring }
  TVmTee = class(TVmObj)
  public
    DataObj: TRef;
    Index: Integer;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.cycle: the iterator, the saved items, the index in them
    and whether the first pass over the iterator is still running }
  TVmCycle = class(TVmObj)
  public
    It, Saved: TRef;
    Index: Int64;
    FirstPass: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.dropwhile: the predicate, the iterator, and whether the
    first item that fails the predicate was still to come }
  TVmDropWhile = class(TVmObj)
  public
    Func, It: TRef;
    Start: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.takewhile: the predicate, the iterator, and whether the
    iterator is still to be stopped }
  TVmTakeWhile = class(TVmObj)
  public
    Func, It: TRef;
    Stop: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.islice: the iterator, the index of the next item to
    return, the stop index (-1 for none), the step and the count of
    items already taken from the iterator }
  TVmIslice = class(TVmObj)
  public
    It: TRef;
    Next, Stop, Step, Cnt: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.starmap: the function and the iterator of argument
    tuples }
  TVmStarMap = class(TVmObj)
  public
    Func, It: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.chain: the iterator over the sources and the active
    iterator }
  TVmChain = class(TVmObj)
  public
    Source, Active: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.product: the pools, the result tuple (kept when its
    refcount is 1), the indices and whether it is stopped }
  TVmProduct = class(TVmObj)
  public
    Pools, Result: TRef;
    Indices: array of Int64;
    Stopped: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.combinations and combinations_with_replacement: the
    pool, the result tuple, the indices, r and the stopped flag }
  TVmComb = class(TVmObj)
  public
    Pool, Result: TRef;
    Indices: array of Int64;
    R: Int64;
    Stopped: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.permutations: as TVmComb, plus the cycles }
  TVmPerm = class(TVmObj)
  public
    Pool, Result: TRef;
    Indices, Cycles: array of Int64;
    R: Int64;
    Stopped: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.accumulate: the running total, the iterator, the binary
    operation and the initial value (NoneO when there is none) }
  TVmAccumulate = class(TVmObj)
  public
    Total, It, BinOp, Initial: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.compress: the data and the selectors }
  TVmCompress = class(TVmObj)
  public
    Data, Selectors: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.filterfalse: the predicate and the iterator }
  TVmFilterFalse = class(TVmObj)
  public
    Func, It: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.count: Cnt counts up while it fits an Int64; then
    LongCnt and LongStep take over. LongCnt is nil in the fast mode }
  TVmCount = class(TVmObj)
  public
    Cnt: Int64;
    LongCnt, LongStep: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.repeat: the element and how many times still to come,
    -1 for ever }
  TVmRepeat = class(TVmObj)
  public
    Element: TRef;
    Cnt: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { itertools.zip_longest: the iterators as a tuple, the result tuple,
    the fill value, the size of the tuples and how many iterators are
    still active }
  TVmZipLongest = class(TVmObj)
  public
    ItTuple, Result, FillValue: TRef;
    TupleSize, NumActive: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

var
  tyItemGetter, tyAttrGetter, tyMethodCaller: TVmType;
  tyPartial, tyKeyObject, tyLruLink, tyLruCache: TVmType;
  tyDeque, tyDequeIter, tyDequeRevIter, tyDefDict, tyTupleGetter: TVmType;
  tyODict, tyODictIter, tyODictKeys, tyODictItems, tyODictValues: TVmType;
  tyAccumulate, tyBatched, tyChain, tyComb, tyCwr, tyCompress: TVmType;
  tyCount, tyCycle, tyDropWhile, tyFilterFalse, tyGroupBy, tyGrouper: TVmType;
  tyIslice, tyPairwise, tyPerm, tyProduct, tyRepeat, tyStarMap: TVmType;
  tyTakeWhile, tyTee, tyTeeData, tyZipLongest: TVmType;

function MakeOperator: TRef;
function MakeFunctools: TRef;
function MakeCollections: TRef;
function MakeItertools: TRef;
procedure Register;
procedure InitModColl;

implementation

{ ---- small helpers ---- }

{ PyNumber_AsSsize_t with OverflowError }
function ASSize(O: TVmObj): Int64;
var
  R: TRef;
begin
  R := VmCore.Index(O);
  if TVmInt(VmCore.Ob(R)).IsBig then
    raise VmCore.OverflowErr('Python int too large to convert to C ' +
      'ssize_t');
  Result := TVmInt(VmCore.Ob(R)).V;
end;

{ a module function with its doc }
procedure AddModFunc(M: TVmObj; const Name: string; Fn: TCallFn;
  Kind: TMethKind; Min, Max: Integer; const Doc: string);
var
  F: TRef;
begin
  F := VmCore.NewNative(Name, Fn, Kind, Min, Max, M,
    VmCore.Intern(VmTypes.ModuleName(M)));
  TVmNative(VmCore.Ob(F)).Doc := Doc;
  VmCore.InstDict(M).PutS(Name, VmCore.Ob(F));
end;

{ the __dict__ of an instance, made when it is needed }
function InstDictGet(S: TVmObj): TRef;
begin
  Result := VmCore.InstDict(S);
end;

procedure InstDictSet(S, V: TVmObj);
begin
  if V = nil then
  begin
    S.FDict := nil;
    Exit;
  end;
  if not VmCore.IsDict(V) then
    raise VmCore.TypeErr('__dict__ must be set to a dictionary, not a ''' +
      V.Typ.Name + '''');
  S.FDict := V;
end;

{ ==== _operator: Modules/_operator.c ==== }

function OpTruth(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(VmCore.Truth(A.Arg(0)));
end;

function OpNot(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(not VmCore.Truth(A.Arg(0)));
end;

function OpAdd(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), nbAdd);
end;

function OpSub(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), nbSub);
end;

function OpMul(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), nbMul);
end;

function OpMatMul(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), nbMatMul);
end;

function OpFloorDiv(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), nbFloorDiv);
end;

function OpTrueDiv(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), nbTrueDiv);
end;

function OpMod(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), nbMod);
end;

function OpNeg(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Unary(A.Arg(0), nbNeg);
end;

function OpPos(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Unary(A.Arg(0), nbPos);
end;

function OpAbs(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Unary(A.Arg(0), nbAbs);
end;

function OpInv(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Unary(A.Arg(0), nbInvert);
end;

function OpLShift(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), nbLsh);
end;

function OpRShift(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), nbRsh);
end;

function OpAnd(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), nbAnd);
end;

function OpXor(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), nbXor);
end;

function OpOr(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), nbOr);
end;

function OpIAdd(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.InPlace(A.Arg(0), A.Arg(1), nbAdd);
end;

function OpISub(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.InPlace(A.Arg(0), A.Arg(1), nbSub);
end;

function OpIMul(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.InPlace(A.Arg(0), A.Arg(1), nbMul);
end;

function OpIMatMul(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.InPlace(A.Arg(0), A.Arg(1), nbMatMul);
end;

function OpIFloorDiv(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.InPlace(A.Arg(0), A.Arg(1), nbFloorDiv);
end;

function OpITrueDiv(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.InPlace(A.Arg(0), A.Arg(1), nbTrueDiv);
end;

function OpIMod(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.InPlace(A.Arg(0), A.Arg(1), nbMod);
end;

function OpILShift(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.InPlace(A.Arg(0), A.Arg(1), nbLsh);
end;

function OpIRShift(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.InPlace(A.Arg(0), A.Arg(1), nbRsh);
end;

function OpIAnd(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.InPlace(A.Arg(0), A.Arg(1), nbAnd);
end;

function OpIXor(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.InPlace(A.Arg(0), A.Arg(1), nbXor);
end;

function OpIOr(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.InPlace(A.Arg(0), A.Arg(1), nbOr);
end;

{ PySequence_Concat and PySequence_InPlaceConcat }
function OpConcat(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), nbAdd);
end;

function OpIConcat(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.InPlace(A.Arg(0), A.Arg(1), nbAdd);
end;

function OpContains(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(VmCore.Contains(A.Arg(0), A.Arg(1)));
end;

{ _PySequence_IterSearch with PY_ITERSEARCH_INDEX }
function OpIndexOf(S: TVmObj; const A: TArgs): TRef;
var
  Seq, Obj: TVmObj;
  It, X: TRef;
  N: Int64;
begin
  Seq := A.Arg(0);
  Obj := A.Arg(1);
  try
    It := VmCore.Iter(Seq);
  except
    on E: EVmError do
    begin
      if not VmCore.ErrIs(E, VmCore.exTypeError) then
        raise;
      raise VmCore.TypeErr('argument of type ''' + Seq.Typ.Name +
        ''' is not iterable');
    end;
  end;
  N := 0;
  while True do
  begin
    X := VmCore.IterNext(VmCore.Ob(It));
    if X = nil then
      Break;
    if VmCore.EqBool(VmCore.Ob(X), Obj) then
      Exit(VmCore.NewInt(N));
    if N = High(Int64) then
      raise VmCore.OverflowErr('index exceeds C integer size');
    Inc(N);
  end;
  raise VmCore.ValueErr('sequence.index(x): x not in sequence');
end;

{ _PySequence_IterSearch with PY_ITERSEARCH_COUNT }
function OpCountOf(S: TVmObj; const A: TArgs): TRef;
var
  Seq, Obj: TVmObj;
  It, X: TRef;
  N: Int64;
begin
  Seq := A.Arg(0);
  Obj := A.Arg(1);
  try
    It := VmCore.Iter(Seq);
  except
    on E: EVmError do
    begin
      if not VmCore.ErrIs(E, VmCore.exTypeError) then
        raise;
      raise VmCore.TypeErr('argument of type ''' + Seq.Typ.Name +
        ''' is not iterable');
    end;
  end;
  N := 0;
  while True do
  begin
    X := VmCore.IterNext(VmCore.Ob(It));
    if X = nil then
      Break;
    if VmCore.EqBool(VmCore.Ob(X), Obj) then
    begin
      if N = High(Int64) then
        raise VmCore.OverflowErr('count exceeds C integer size');
      Inc(N);
    end;
  end;
  Result := VmCore.NewInt(N);
end;

function OpGetItem(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.GetItem(A.Arg(0), A.Arg(1));
end;

function OpSetItem(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.SetItem(A.Arg(0), A.Arg(1), A.Arg(2));
  Result := VmCore.NoneO;
end;

function OpDelItem(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.SetItem(A.Arg(0), A.Arg(1), nil);
  Result := VmCore.NoneO;
end;

function OperEq(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.RichCompare(A.Arg(0), A.Arg(1), opEq);
end;

function OperNe(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.RichCompare(A.Arg(0), A.Arg(1), opNe);
end;

function OperLt(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.RichCompare(A.Arg(0), A.Arg(1), opLt);
end;

function OperLe(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.RichCompare(A.Arg(0), A.Arg(1), opLe);
end;

function OperGt(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.RichCompare(A.Arg(0), A.Arg(1), opGt);
end;

function OperGe(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.RichCompare(A.Arg(0), A.Arg(1), opGe);
end;

function OpPow(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Power(A.Arg(0), A.Arg(1), VmCore.NoneO);
end;

{ PyNumber_InPlacePower: the in-place slot when there is one, else power }
function OpIPow(S: TVmObj; const A: TArgs): TRef;
var
  F: CodePointer;
begin
  F := A.Arg(0).Typ.S[niPow];
  if F <> nil then
  begin
    Result := TTernaryFn(F)(A.Arg(0), A.Arg(1), VmCore.NoneO);
    if VmCore.Ob(Result) <> VmCore.NotImplO then
      Exit;
  end;
  Result := VmCore.Power(A.Arg(0), A.Arg(1), VmCore.NoneO);
end;

function OpIndex(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Index(A.Arg(0));
end;

function OpIs(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(A.Arg(0) = A.Arg(1));
end;

function OpIsNot(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(A.Arg(0) <> A.Arg(1));
end;

function OpLengthHint(S: TVmObj; const A: TArgs): TRef;
var
  D: Int64;
begin
  D := 0;
  if A.N > 1 then
    D := ASSize(A.Arg(1));
  Result := VmCore.NewInt(VmCore.LenHint(A.Arg(0), D));
end;

{ _operator.call: obj(*args, **kwargs). The keywords pass through, so
  the count is checked here and not with CheckPos, which refuses them }
function OpCall(S: TVmObj; const A: TArgs): TRef;
begin
  if A.N < 1 then
    raise VmCore.TypeErr(Format('call expected at least 1 argument, got %d',
      [A.N]));
  Result := VmCore.Call(A.Arg(0), A.Skip(1));
end;

{ _tscmp: the result is 1 when the bytes are equal and of one length }
function TsCmp(P1: PByte; L1: Int64; P2: PByte; L2: Int64): Boolean;
var
  I: Int64;
begin
  if L1 <> L2 then
    Exit(False);
  for I := 0 to L1 - 1 do
    if P1[I] <> P2[I] then
      Exit(False);
  Result := True;
end;

function OpCompareDigest(S: TVmObj; const A: TArgs): TRef;
var
  OA, OB: TVmObj;
  BA, BB: TBufInfo;
  SA, SB: string;
begin
  OA := A.Arg(0);
  OB := A.Arg(1);
  if VmCore.IsStr(OA) and VmCore.IsStr(OB) then
  begin
    if not TVmStr(OA).IsAscii or not TVmStr(OB).IsAscii then
      raise VmCore.TypeErr('comparing strings with non-ASCII characters ' +
        'is not supported');
    SA := TVmStr(OA).S;
    SB := TVmStr(OB).S;
    Result := VmCore.NewBool(TsCmp(@SA[1], Length(SA), @SB[1],
      Length(SB)));
    Exit;
  end;
  if not VmCore.GetBuffer(OA, BA) and not VmCore.GetBuffer(OB, BB) then
    raise VmCore.TypeErr('unsupported operand types(s) or combination of ' +
      'types: ''' + OA.Typ.Name + ''' and ''' + OB.Typ.Name + '''');
  if not VmCore.GetBuffer(OA, BA) then
    raise VmCore.TypeErr('a bytes-like object is required, not ''' +
      OA.Typ.Name + '''');
  if not VmCore.GetBuffer(OB, BB) then
    raise VmCore.TypeErr('a bytes-like object is required, not ''' +
      OB.Typ.Name + '''');
  Result := VmCore.NewBool(TsCmp(BA.P, BA.Len, BB.P, BB.Len));
end;

{ ---- itemgetter ---- }

procedure TVmItemGetter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Item);
end;

procedure TVmItemGetter.ClearRefs;
begin
  inherited ClearRefs;
  Item := nil;
end;

function ItemGetterNew(T: TVmType; const A: TArgs): TRef;
var
  G: TVmItemGetter;
  Refs: TRefs;
  I: Integer;
  R: TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('itemgetter() takes no keyword arguments');
  if A.N = 0 then
    VmCore.CheckPos('itemgetter', A, 1, 1);
  G := TVmItemGetter.Create(T);
  if A.N = 1 then
    G.Item := A.Arg(0)
  else
  begin
    SetLength(Refs, A.N);
    for I := 0 to A.N - 1 do
      Refs[I] := A.Arg(I);
    G.Item := VmCore.NewTuple(Refs);
  end;
  G.NItems := A.N;
  G.Index := -1;
  if G.Item <> nil then
    if VmCore.Ob(G.Item).Typ = VmCore.tyInt then
    begin
      try
        R := VmCore.Index(VmCore.Ob(G.Item));
        if not TVmInt(VmCore.Ob(R)).IsBig then
          if TVmInt(VmCore.Ob(R)).V >= 0 then
            G.Index := TVmInt(VmCore.Ob(R)).V;
      except
        on E: EVmError do
          if not VmCore.ErrIs(E, VmCore.exOverflowError) then
            raise;
      end;
    end;
  Result := G;
  G.Track;
end;

function ItemGetterCallImpl(G: TVmItemGetter; Obj: TVmObj): TRef;
var
  T: TVmTuple;
  Refs: TRefs;
  I: Integer;
begin
  if G.NItems = 1 then
  begin
    if (G.Index >= 0) and (Obj.Typ = VmCore.tyTuple) and
      (G.Index < TVmTuple(Obj).Count) then
      Exit(TVmTuple(Obj).A[G.Index]);
    Exit(VmCore.GetItem(Obj, VmCore.Ob(G.Item)));
  end;
  T := VmCore.TupleOf(G.Item);
  SetLength(Refs, T.Count);
  for I := 0 to T.Count - 1 do
    Refs[I] := VmCore.GetItem(Obj, T.Item(I));
  Result := VmCore.NewTuple(Refs);
end;

function ItemGetterCall(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('itemgetter() takes no keyword arguments');
  VmCore.CheckPos('itemgetter', A, 1, 1);
  Result := ItemGetterCallImpl(TVmItemGetter(S), A.Arg(0));
end;

function ItemGetterRepr(S: TVmObj): TRef;
var
  G: TVmItemGetter;
  R: TRef;
begin
  G := TVmItemGetter(S);
  if not VmCore.ReprEnter(S) then
    Exit(VmCore.NewStr(S.Typ.Name + '(...)'));
  try
    R := VmCore.Repr(VmCore.Ob(G.Item));
    if G.NItems = 1 then
      Result := VmCore.NewStr(S.Typ.Name + '(' + VmCore.SRef(R) + ')')
    else
      Result := VmCore.NewStr(S.Typ.Name + VmCore.SRef(R));
  finally
    VmCore.ReprLeave(S);
  end;
end;

function ItemGetterReduce(S: TVmObj; const A: TArgs): TRef;
var
  G: TVmItemGetter;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('itemgetter.__reduce__() takes no keyword ' +
      'arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('itemgetter.__reduce__() takes no ' +
      'arguments (%d given)', [A.N]));
  G := TVmItemGetter(S);
  if G.NItems = 1 then
    Result := VmCore.Tuple2(S.Typ, VmCore.Ob(VmCore.Tuple1(VmCore.Ob(G.Item))))
  else
    Result := VmCore.Tuple2(S.Typ, VmCore.Ob(G.Item));
end;

{ ---- attrgetter ---- }

procedure TVmAttrGetter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Attr);
end;

procedure TVmAttrGetter.ClearRefs;
begin
  inherited ClearRefs;
  Attr := nil;
end;

{ the parts of a dotted name, each interned }
function AttrParts(const S: string): TRef;
var
  Refs: TRefs;
  N, I, J, K: Integer;
begin
  N := 0;
  for I := 1 to Length(S) do
    if S[I] = '.' then
      Inc(N);
  if N = 0 then
    Exit(VmCore.Intern(S));
  SetLength(Refs, N + 1);
  J := 1;
  K := 0;
  for I := 1 to Length(S) do
    if S[I] = '.' then
    begin
      Refs[K] := VmCore.Intern(Copy(S, J, I - J));
      Inc(K);
      J := I + 1;
    end;
  Refs[K] := VmCore.Intern(Copy(S, J, MaxInt));
  Result := VmCore.NewTuple(Refs);
end;

function AttrGetterNew(T: TVmType; const A: TArgs): TRef;
var
  G: TVmAttrGetter;
  Refs: TRefs;
  I: Integer;
  O: TVmObj;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('attrgetter() takes no keyword arguments');
  if A.N = 0 then
    VmCore.CheckPos('attrgetter', A, 1, 1);
  SetLength(Refs, A.N);
  for I := 0 to A.N - 1 do
  begin
    O := A.Arg(I);
    if not VmCore.IsStr(O) then
      raise VmCore.TypeErr('attribute name must be a string');
    Refs[I] := AttrParts(TVmStr(O).S);
  end;
  G := TVmAttrGetter.Create(T);
  G.Attr := VmCore.NewTuple(Refs);
  G.NAttrs := A.N;
  Result := G;
  G.Track;
end;

{ dotted_getattr: attr is a str or a tuple of str }
function DottedGetAttr(Obj: TVmObj; Attr: TVmObj): TRef;
var
  T: TVmTuple;
  I: Integer;
  Cur: TRef;
begin
  if Attr.Typ = VmCore.tyTuple then
  begin
    T := TVmTuple(Attr);
    Cur := Obj;
    for I := 0 to T.Count - 1 do
      Cur := VmCore.GetAttr(VmCore.Ob(Cur), T.Item(I));
    Result := Cur;
  end
  else
    Result := VmCore.GetAttr(Obj, Attr);
end;

function AttrGetterCallImpl(G: TVmAttrGetter; Obj: TVmObj): TRef;
var
  T: TVmTuple;
  Refs: TRefs;
  I: Integer;
begin
  T := VmCore.TupleOf(G.Attr);
  if G.NAttrs = 1 then
    Exit(DottedGetAttr(Obj, T.Item(0)));
  SetLength(Refs, T.Count);
  for I := 0 to T.Count - 1 do
    Refs[I] := DottedGetAttr(Obj, T.Item(I));
  Result := VmCore.NewTuple(Refs);
end;

function AttrGetterCall(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('attrgetter() takes no keyword arguments');
  VmCore.CheckPos('attrgetter', A, 1, 1);
  Result := AttrGetterCallImpl(TVmAttrGetter(S), A.Arg(0));
end;

{ dotjoinattr: a tuple of parts joined with '.', else the str itself }
function DotJoin(Attr: TVmObj): TRef;
var
  T: TVmTuple;
  S: string;
  I: Integer;
begin
  if Attr.Typ <> VmCore.tyTuple then
    Exit(Attr);
  T := TVmTuple(Attr);
  S := '';
  for I := 0 to T.Count - 1 do
  begin
    if I > 0 then
      S := S + '.';
    S := S + TVmStr(T.Item(I)).S;
  end;
  Result := VmCore.NewStr(S);
end;

{ the tuple of the dotted names as strings }
function AttrGetterArgs(G: TVmAttrGetter): TRef;
var
  T: TVmTuple;
  Refs: TRefs;
  I: Integer;
begin
  T := VmCore.TupleOf(G.Attr);
  SetLength(Refs, T.Count);
  for I := 0 to T.Count - 1 do
    Refs[I] := DotJoin(T.Item(I));
  Result := VmCore.NewTuple(Refs);
end;

function AttrGetterRepr(S: TVmObj): TRef;
var
  G: TVmAttrGetter;
  T: TVmTuple;
  R, A: TRef;
begin
  G := TVmAttrGetter(S);
  if not VmCore.ReprEnter(S) then
    Exit(VmCore.NewStr(S.Typ.Name + '(...)'));
  try
    T := VmCore.TupleOf(G.Attr);
    if G.NAttrs = 1 then
    begin
      A := DotJoin(T.Item(0));
      R := VmCore.Repr(VmCore.Ob(A));
      Result := VmCore.NewStr(S.Typ.Name + '(' + VmCore.SRef(R) + ')');
    end
    else
    begin
      A := AttrGetterArgs(G);
      R := VmCore.Repr(VmCore.Ob(A));
      Result := VmCore.NewStr(S.Typ.Name + VmCore.SRef(R));
    end;
  finally
    VmCore.ReprLeave(S);
  end;
end;

function AttrGetterReduce(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('attrgetter.__reduce__() takes no keyword ' +
      'arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('attrgetter.__reduce__() takes no ' +
      'arguments (%d given)', [A.N]));
  Result := VmCore.Tuple2(S.Typ,
    VmCore.Ob(AttrGetterArgs(TVmAttrGetter(S))));
end;

{ ---- methodcaller ---- }

procedure TVmMethodCaller.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Name);
  VmCore.PyVisit(V, Args);
  VmCore.PyVisit(V, Kwds);
end;

procedure TVmMethodCaller.ClearRefs;
begin
  inherited ClearRefs;
  Name := nil;
  Args := nil;
  Kwds := nil;
end;

function MethodCallerNew(T: TVmType; const A: TArgs): TRef;
var
  M: TVmMethodCaller;
  Refs: TRefs;
  D: TRef;
  I: Integer;
begin
  if A.N < 1 then
    raise VmCore.TypeErr('methodcaller needs at least one argument, the ' +
      'method name');
  if not VmCore.IsStr(A.Arg(0)) then
    raise VmCore.TypeErr('method name must be a string');
  M := TVmMethodCaller.Create(T);
  M.Name := VmCore.Intern(TVmStr(A.Arg(0)).S);
  SetLength(Refs, A.N - 1);
  for I := 1 to A.N - 1 do
    Refs[I - 1] := A.Arg(I);
  M.Args := VmCore.NewTuple(Refs);
  if A.NKw > 0 then
  begin
    D := VmCore.NewDict;
    for I := 0 to A.NKw - 1 do
      VmCore.DictOf(D).Put(A.Kw.Item(I), A.Arg(A.N + I));
    M.Kwds := D;
  end;
  Result := M;
  M.Track;
end;

function MethodCallerCall(S: TVmObj; const A: TArgs): TRef;
var
  M: TVmMethodCaller;
  F: TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('methodcaller() takes no keyword arguments');
  VmCore.CheckPos('methodcaller', A, 1, 1);
  M := TVmMethodCaller(S);
  F := VmCore.GetAttr(A.Arg(0), VmCore.Ob(M.Name));
  Result := VmCore.CallEx(VmCore.Ob(F), VmCore.Ob(M.Args),
    VmCore.Ob(M.Kwds));
end;

function MethodCallerRepr(S: TVmObj): TRef;
var
  M: TVmMethodCaller;
  T: TVmTuple;
  D: TVmDict;
  Pos: Integer;
  K, V: TVmObj;
  R: TRef;
  Parts: TRefs;
  NP, NK, I, N: Integer;
  Text: string;
begin
  M := TVmMethodCaller(S);
  if not VmCore.ReprEnter(S) then
    Exit(VmCore.NewStr(S.Typ.Name + '(...)'));
  try
    T := VmCore.TupleOf(M.Args);
    NP := T.Count;
    NK := 0;
    if M.Kwds <> nil then
      NK := VmCore.DictOf(M.Kwds).Count;
    N := NP + NK;
    R := VmCore.Repr(VmCore.Ob(M.Name));
    if N = 0 then
      Exit(VmCore.NewStr(S.Typ.Name + '(' + VmCore.SRef(R) + ')'));
    SetLength(Parts, N);
    for I := 0 to NP - 1 do
      Parts[I] := VmCore.Repr(T.Item(I));
    I := NP;
    if NK > 0 then
    begin
      D := VmCore.DictOf(M.Kwds);
      Pos := 0;
      while D.Next(Pos, K, V) do
      begin
        if I >= N then
          Break;
        Parts[I] := VmCore.NewStr(VmCore.SRef(VmCore.Str(K)) + '=' +
          VmCore.SRef(VmCore.Repr(V)));
        Inc(I);
      end;
      if I <> N then
        raise VmCore.RuntimeErr('keywords dict changed size during ' +
          'iteration');
    end;
    Text := '';
    for I := 0 to N - 1 do
    begin
      if I > 0 then
        Text := Text + ', ';
      Text := Text + VmCore.SRef(Parts[I]);
    end;
    Result := VmCore.NewStr(S.Typ.Name + '(' + VmCore.SRef(R) + ', ' +
      Text + ')');
  finally
    VmCore.ReprLeave(S);
  end;
end;

function MethodCallerReduce(S: TVmObj; const A: TArgs): TRef;
var
  M: TVmMethodCaller;
  T: TVmTuple;
  Refs: TRefs;
  I: Integer;
  Md, P, C: TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('methodcaller.__reduce__() takes no keyword ' +
      'arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('methodcaller.__reduce__() takes no ' +
      'arguments (%d given)', [A.N]));
  M := TVmMethodCaller(S);
  T := VmCore.TupleOf(M.Args);
  if (M.Kwds = nil) or (VmCore.DictOf(M.Kwds).Count = 0) then
  begin
    SetLength(Refs, T.Count + 1);
    Refs[0] := M.Name;
    for I := 0 to T.Count - 1 do
      Refs[I + 1] := T.A[I];
    Result := VmCore.Tuple2(S.Typ, VmCore.Ob(VmCore.NewTuple(Refs)));
    Exit;
  end;
  Md := VmCore.ImportModule('functools');
  P := VmCore.GetAttrS(VmCore.Ob(Md), 'partial');
  C := VmCore.CallEx(VmCore.Ob(P),
    VmCore.Ob(VmCore.Tuple2(S.Typ, VmCore.Ob(M.Name))),
    VmCore.Ob(M.Kwds));
  Result := VmCore.Tuple2(VmCore.Ob(C), VmCore.Ob(M.Args));
end;

{ ---- the module ---- }

function MakeOperator: TRef;
var
  M: TRef;
  MO: TVmObj;
begin
  M := VmTypes.NewModule('_operator');
  MO := VmCore.Ob(M);
  VmCore.InstDict(MO).PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    'Operator interface.'#10#10 +
    'This module exports a set of functions implemented in C corresponding'#10 +
    'to the intrinsic operators of Python.  For example, operator.add' +
    '(x, y)'#10 +
    'is equivalent to the expression x+y.  The function names are those'#10 +
    'used for special methods; variants without leading and trailing'#10 +
    '''__'' are also provided for convenience.')));
  AddModFunc(MO, 'truth', @OpTruth, mkOne, 1, 1,
    'truth($module, a, /)'#10'--'#10#10 +
    'Return True if a is true, False otherwise.');
  AddModFunc(MO, 'add', @OpAdd, mkPos, 2, 2,
    'add($module, a, b, /)'#10'--'#10#10'Same as a + b.');
  AddModFunc(MO, 'sub', @OpSub, mkPos, 2, 2,
    'sub($module, a, b, /)'#10'--'#10#10'Same as a - b.');
  AddModFunc(MO, 'mul', @OpMul, mkPos, 2, 2,
    'mul($module, a, b, /)'#10'--'#10#10'Same as a * b.');
  AddModFunc(MO, 'matmul', @OpMatMul, mkPos, 2, 2,
    'matmul($module, a, b, /)'#10'--'#10#10'Same as a @ b.');
  AddModFunc(MO, 'floordiv', @OpFloorDiv, mkPos, 2, 2,
    'floordiv($module, a, b, /)'#10'--'#10#10'Same as a // b.');
  AddModFunc(MO, 'truediv', @OpTrueDiv, mkPos, 2, 2,
    'truediv($module, a, b, /)'#10'--'#10#10'Same as a / b.');
  AddModFunc(MO, 'mod', @OpMod, mkPos, 2, 2,
    'mod($module, a, b, /)'#10'--'#10#10'Same as a % b.');
  AddModFunc(MO, 'neg', @OpNeg, mkOne, 1, 1,
    'neg($module, a, /)'#10'--'#10#10'Same as -a.');
  AddModFunc(MO, 'pos', @OpPos, mkOne, 1, 1,
    'pos($module, a, /)'#10'--'#10#10'Same as +a.');
  AddModFunc(MO, 'abs', @OpAbs, mkOne, 1, 1,
    'abs($module, a, /)'#10'--'#10#10'Same as abs(a).');
  AddModFunc(MO, 'inv', @OpInv, mkOne, 1, 1,
    'inv($module, a, /)'#10'--'#10#10'Same as ~a.');
  AddModFunc(MO, 'invert', @OpInv, mkOne, 1, 1,
    'invert($module, a, /)'#10'--'#10#10'Same as ~a.');
  AddModFunc(MO, 'lshift', @OpLShift, mkPos, 2, 2,
    'lshift($module, a, b, /)'#10'--'#10#10'Same as a << b.');
  AddModFunc(MO, 'rshift', @OpRShift, mkPos, 2, 2,
    'rshift($module, a, b, /)'#10'--'#10#10'Same as a >> b.');
  AddModFunc(MO, 'not_', @OpNot, mkOne, 1, 1,
    'not_($module, a, /)'#10'--'#10#10'Same as not a.');
  AddModFunc(MO, 'and_', @OpAnd, mkPos, 2, 2,
    'and_($module, a, b, /)'#10'--'#10#10'Same as a & b.');
  AddModFunc(MO, 'xor', @OpXor, mkPos, 2, 2,
    'xor($module, a, b, /)'#10'--'#10#10'Same as a ^ b.');
  AddModFunc(MO, 'or_', @OpOr, mkPos, 2, 2,
    'or_($module, a, b, /)'#10'--'#10#10'Same as a | b.');
  AddModFunc(MO, 'iadd', @OpIAdd, mkPos, 2, 2,
    'iadd($module, a, b, /)'#10'--'#10#10'Same as a += b.');
  AddModFunc(MO, 'isub', @OpISub, mkPos, 2, 2,
    'isub($module, a, b, /)'#10'--'#10#10'Same as a -= b.');
  AddModFunc(MO, 'imul', @OpIMul, mkPos, 2, 2,
    'imul($module, a, b, /)'#10'--'#10#10'Same as a *= b.');
  AddModFunc(MO, 'imatmul', @OpIMatMul, mkPos, 2, 2,
    'imatmul($module, a, b, /)'#10'--'#10#10'Same as a @= b.');
  AddModFunc(MO, 'ifloordiv', @OpIFloorDiv, mkPos, 2, 2,
    'ifloordiv($module, a, b, /)'#10'--'#10#10'Same as a //= b.');
  AddModFunc(MO, 'itruediv', @OpITrueDiv, mkPos, 2, 2,
    'itruediv($module, a, b, /)'#10'--'#10#10'Same as a /= b.');
  AddModFunc(MO, 'imod', @OpIMod, mkPos, 2, 2,
    'imod($module, a, b, /)'#10'--'#10#10'Same as a %= b.');
  AddModFunc(MO, 'ilshift', @OpILShift, mkPos, 2, 2,
    'ilshift($module, a, b, /)'#10'--'#10#10'Same as a <<= b.');
  AddModFunc(MO, 'irshift', @OpIRShift, mkPos, 2, 2,
    'irshift($module, a, b, /)'#10'--'#10#10'Same as a >>= b.');
  AddModFunc(MO, 'iand', @OpIAnd, mkPos, 2, 2,
    'iand($module, a, b, /)'#10'--'#10#10'Same as a &= b.');
  AddModFunc(MO, 'ixor', @OpIXor, mkPos, 2, 2,
    'ixor($module, a, b, /)'#10'--'#10#10'Same as a ^= b.');
  AddModFunc(MO, 'ior', @OpIOr, mkPos, 2, 2,
    'ior($module, a, b, /)'#10'--'#10#10'Same as a |= b.');
  AddModFunc(MO, 'concat', @OpConcat, mkPos, 2, 2,
    'concat($module, a, b, /)'#10'--'#10#10 +
    'Same as a + b, for a and b sequences.');
  AddModFunc(MO, 'iconcat', @OpIConcat, mkPos, 2, 2,
    'iconcat($module, a, b, /)'#10'--'#10#10 +
    'Same as a += b, for a and b sequences.');
  AddModFunc(MO, 'contains', @OpContains, mkPos, 2, 2,
    'contains($module, a, b, /)'#10'--'#10#10 +
    'Same as b in a (note reversed operands).');
  AddModFunc(MO, 'indexOf', @OpIndexOf, mkPos, 2, 2,
    'indexOf($module, a, b, /)'#10'--'#10#10 +
    'Return the first index of b in a.');
  AddModFunc(MO, 'countOf', @OpCountOf, mkPos, 2, 2,
    'countOf($module, a, b, /)'#10'--'#10#10 +
    'Return the number of items in a which are, or which equal, b.');
  AddModFunc(MO, 'getitem', @OpGetItem, mkPos, 2, 2,
    'getitem($module, a, b, /)'#10'--'#10#10'Same as a[b].');
  AddModFunc(MO, 'setitem', @OpSetItem, mkPos, 3, 3,
    'setitem($module, a, b, c, /)'#10'--'#10#10'Same as a[b] = c.');
  AddModFunc(MO, 'delitem', @OpDelItem, mkPos, 2, 2,
    'delitem($module, a, b, /)'#10'--'#10#10'Same as del a[b].');
  AddModFunc(MO, 'eq', @OperEq, mkPos, 2, 2,
    'eq($module, a, b, /)'#10'--'#10#10'Same as a == b.');
  AddModFunc(MO, 'ne', @OperNe, mkPos, 2, 2,
    'ne($module, a, b, /)'#10'--'#10#10'Same as a != b.');
  AddModFunc(MO, 'lt', @OperLt, mkPos, 2, 2,
    'lt($module, a, b, /)'#10'--'#10#10'Same as a < b.');
  AddModFunc(MO, 'le', @OperLe, mkPos, 2, 2,
    'le($module, a, b, /)'#10'--'#10#10'Same as a <= b.');
  AddModFunc(MO, 'gt', @OperGt, mkPos, 2, 2,
    'gt($module, a, b, /)'#10'--'#10#10'Same as a > b.');
  AddModFunc(MO, 'ge', @OperGe, mkPos, 2, 2,
    'ge($module, a, b, /)'#10'--'#10#10'Same as a >= b.');
  AddModFunc(MO, 'pow', @OpPow, mkPos, 2, 2,
    'pow($module, a, b, /)'#10'--'#10#10'Same as a ** b.');
  AddModFunc(MO, 'ipow', @OpIPow, mkPos, 2, 2,
    'ipow($module, a, b, /)'#10'--'#10#10'Same as a **= b.');
  AddModFunc(MO, 'index', @OpIndex, mkOne, 1, 1,
    'index($module, a, /)'#10'--'#10#10'Same as a.__index__()');
  AddModFunc(MO, 'is_', @OpIs, mkPos, 2, 2,
    'is_($module, a, b, /)'#10'--'#10#10'Same as a is b.');
  AddModFunc(MO, 'is_not', @OpIsNot, mkPos, 2, 2,
    'is_not($module, a, b, /)'#10'--'#10#10'Same as a is not b.');
  AddModFunc(MO, '_compare_digest', @OpCompareDigest, mkPos, 2, 2,
    '_compare_digest($module, a, b, /)'#10'--'#10#10 +
    'Return ''a == b''.'#10#10 +
    'This function uses an approach designed to prevent'#10 +
    'timing analysis, making it appropriate for cryptography.'#10#10 +
    'a and b must both be of the same type: either str (ASCII only),'#10 +
    'or any bytes-like object.'#10#10 +
    'Note: If a and b are of different lengths, or if an error occurs,'#10 +
    'a timing attack could theoretically reveal information about the'#10 +
    'types and lengths of a and b--but not their values.');
  AddModFunc(MO, 'length_hint', @OpLengthHint, mkPos, 1, 2,
    'length_hint($module, obj, default=0, /)'#10'--'#10#10 +
    'Return an estimate of the number of items in obj.'#10#10 +
    'This is useful for presizing containers when building from an ' +
    'iterable.'#10#10 +
    'If the object supports len(), the result will be exact.'#10 +
    'Otherwise, it may over- or under-estimate by an arbitrary amount.'#10 +
    'The result will be an integer >= 0.');
  AddModFunc(MO, 'call', @OpCall, mkAny, 0, -1,
    'call($module, obj, /, *args, **kwargs)'#10'--'#10#10 +
    'Same as obj(*args, **kwargs).');
  VmCore.InstDict(MO).PutS('itemgetter', tyItemGetter);
  VmCore.InstDict(MO).PutS('attrgetter', tyAttrGetter);
  VmCore.InstDict(MO).PutS('methodcaller', tyMethodCaller);
  Result := M;
end;

procedure InitOperator;
var
  T: TVmType;
  N: TVmNative;
begin
  tyItemGetter := VmCore.NewStatic('operator.itemgetter', nil,
    TVmItemGetter, []);
  tyItemGetter.BasicSize := 48;
  T := tyItemGetter;
  T.S[sNew] := @ItemGetterNew;
  T.S[sCall] := @ItemGetterCall;
  T.S[sRepr] := @ItemGetterRepr;
  N := VmCore.AddMethod(T, '__reduce__', @ItemGetterReduce, mkAny);
  N.Doc := 'Return state information for pickling';
  T.Doc := 'itemgetter(item, /, *items)'#10'--'#10#10 +
    'Return a callable object that fetches the given item(s) from its ' +
    'operand.'#10 +
    'After f = itemgetter(2), the call f(r) returns r[2].'#10 +
    'After g = itemgetter(2, 5, 3), the call g(r) returns ' +
    '(r[2], r[5], r[3])';
  VmCore.ReadyType(T);
  tyAttrGetter := VmCore.NewStatic('operator.attrgetter', nil,
    TVmAttrGetter, []);
  tyAttrGetter.BasicSize := 40;
  T := tyAttrGetter;
  T.S[sNew] := @AttrGetterNew;
  T.S[sCall] := @AttrGetterCall;
  T.S[sRepr] := @AttrGetterRepr;
  N := VmCore.AddMethod(T, '__reduce__', @AttrGetterReduce, mkAny);
  N.Doc := 'Return state information for pickling';
  T.Doc := 'attrgetter(attr, /, *attrs)'#10'--'#10#10 +
    'Return a callable object that fetches the given attribute(s) ' +
    'from its operand.'#10 +
    'After f = attrgetter(''name''), the call f(r) returns r.name.'#10 +
    'After g = attrgetter(''name'', ''date''), the call g(r) returns ' +
    '(r.name, r.date).'#10 +
    'After h = attrgetter(''name.first'', ''name.last''), the call h(r) ' +
    'returns'#10'(r.name.first, r.name.last).';
  VmCore.ReadyType(T);
  tyMethodCaller := VmCore.NewStatic('operator.methodcaller', nil,
    TVmMethodCaller, []);
  tyMethodCaller.BasicSize := 40;
  T := tyMethodCaller;
  T.S[sNew] := @MethodCallerNew;
  T.S[sCall] := @MethodCallerCall;
  T.S[sRepr] := @MethodCallerRepr;
  N := VmCore.AddMethod(T, '__reduce__', @MethodCallerReduce, mkAny);
  N.Doc := 'Return state information for pickling';
  T.Doc := 'methodcaller(name, /, *args, **kwargs)'#10'--'#10#10 +
    'Return a callable object that calls the given method on its ' +
    'operand.'#10 +
    'After f = methodcaller(''name''), the call f(r) returns r.name().'#10 +
    'After g = methodcaller(''name'', ''date'', foo=1), the call g(r) ' +
    'returns'#10'r.name(''date'', foo=1).';
  VmCore.ReadyType(T);
end;

{ ==== _functools: Modules/_functoolsmodule.c ==== }

var
  { the object that separates the args and the keywords in a cache key }
  KwdMark: TRef;

{ PyArg_ParseTupleAndKeywords with all arguments required and all of
  them keyword-able: the messages of getargs.c, not those of the clinic }
{ PyArg_ParseTupleAndKeywords with the messages of getargs.c, not those
  of the clinic; the first Min of Names are required }
function ParseOldKw(const Fn: string; const A: TArgs;
  const Names: array of string; Min: Integer): TObjs;
var
  I, J, N, Filled, Len: Integer;
  K: string;
  Found: Boolean;
begin
  Len := Length(Names);
  N := A.N + A.NKw;
  if N > Len then
  begin
    K := '';
    if A.N = 0 then
      K := 'keyword ';
    raise VmCore.TypeErr(Format('%s() takes at most %d %sargument%s ' +
      '(%d given)', [Fn, Len, K, VmCore.Plural(Len), N]));
  end;
  Result := nil;
  SetLength(Result, Len);
  Filled := 0;
  for I := 0 to Len - 1 do
  begin
    Result[I] := nil;
    if I < A.N then
      Result[I] := A.Arg(I)
    else if Filled < A.NKw then
      for J := 0 to A.NKw - 1 do
        if VmCore.SOf(A.Kw.Item(J)) = Names[I] then
        begin
          Result[I] := A.Arg(A.N + J);
          Inc(Filled);
          Break;
        end;
    if (Result[I] = nil) and (I < Min) then
      raise VmCore.TypeErr(Format('%s() missing required argument ' +
        '''%s'' (pos %d)', [Fn, Names[I], I + 1]));
  end;
  if Filled < A.NKw then
  begin
    for I := 0 to A.N - 1 do
      for J := 0 to A.NKw - 1 do
        if VmCore.SOf(A.Kw.Item(J)) = Names[I] then
          raise VmCore.TypeErr(Format('argument for %s() given by name ' +
            '(''%s'') and position (%d)', [Fn, Names[I], I + 1]));
    for J := 0 to A.NKw - 1 do
    begin
      K := VmCore.SOf(A.Kw.Item(J));
      Found := False;
      for I := 0 to Len - 1 do
        if Names[I] = K then
        begin
          Found := True;
          Break;
        end;
      if not Found then
        raise VmCore.TypeErr(Format('''%s'' is an invalid keyword ' +
          'argument for %s()', [K, Fn]));
    end;
  end;
end;

{ PyNumber_AsSsize_t with an error object: the message names the type }
function ASSizeExc(O: TVmObj): Int64;
var
  R: TRef;
begin
  R := VmCore.Index(O);
  if TVmInt(VmCore.Ob(R)).IsBig then
    raise VmCore.OverflowErr('cannot fit ''' + O.Typ.Name +
      ''' into an index-sized integer');
  Result := TVmInt(VmCore.Ob(R)).V;
end;

{ the keywords of A as a new dict }
function KwDict(const A: TArgs): TRef;
var
  D: TVmDict;
  J: Integer;
begin
  Result := VmCore.NewDict;
  D := TVmDict(VmCore.Ob(Result));
  for J := 0 to A.NKw - 1 do
    D.Put(A.Kw.Item(J), A.Arg(A.N + J));
end;

{ ---- partial ---- }

procedure TVmPartial.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Fn);
  VmCore.PyVisit(V, Args);
  VmCore.PyVisit(V, Kw);
end;

procedure TVmPartial.ClearRefs;
begin
  inherited ClearRefs;
  Fn := nil;
  Args := nil;
  Kw := nil;
end;

function PartialCall(S: TVmObj; const A: TArgs): TRef; forward;

function PartialNew(T: TVmType; const A: TArgs): TRef;
var
  P: TVmPartial;
  Func: TVmObj;
  Pargs, Pkw: TRef;
  TP: TVmTuple;
  D: TVmDict;
  Refs: TRefs;
  I, N, Pos: Integer;
  K, V: TVmObj;
begin
  if A.N < 1 then
    raise VmCore.TypeErr('type ''partial'' takes at least one argument');
  Func := A.Arg(0);
  Pargs := nil;
  Pkw := nil;
  if Func.Typ.S[sCall] = CodePointer(@PartialCall) then
    if Func.FDict = nil then
    begin
      Pargs := TVmPartial(Func).Args;
      Pkw := TVmPartial(Func).Kw;
      Func := VmCore.Ob(TVmPartial(Func).Fn);
    end;
  if not VmCore.Callable(Func) then
    raise VmCore.TypeErr('the first argument must be callable');
  P := TVmPartial.Create(T);
  Result := P;
  P.Fn := Func;
  N := A.N - 1;
  if Pargs <> nil then
    N := N + TVmTuple(VmCore.Ob(Pargs)).Count;
  SetLength(Refs, N);
  N := 0;
  if Pargs <> nil then
  begin
    TP := TVmTuple(VmCore.Ob(Pargs));
    for I := 0 to TP.Count - 1 do
    begin
      Refs[N] := TP.A[I];
      Inc(N);
    end;
  end;
  for I := 1 to A.N - 1 do
  begin
    Refs[N] := A.Arg(I);
    Inc(N);
  end;
  P.Args := VmCore.NewTuple(Refs);
  P.Kw := VmCore.NewDict;
  D := TVmDict(VmCore.Ob(P.Kw));
  if (Pkw <> nil) and (TVmDict(VmCore.Ob(Pkw)).Count > 0) then
  begin
    Pos := 0;
    while TVmDict(VmCore.Ob(Pkw)).Next(Pos, K, V) do
      D.Put(K, V);
  end;
  for I := 0 to A.NKw - 1 do
    D.Put(A.Kw.Item(I), A.Arg(A.N + I));
  P.Track;
end;

function PartialCall(S: TVmObj; const A: TArgs): TRef;
var
  P: TVmPartial;
  TP: TVmTuple;
  D, Src: TVmDict;
  Refs: TRefs;
  Args2, Kw2: TRef;
  I, Pos: Integer;
  K, V: TVmObj;
begin
  P := TVmPartial(S);
  TP := VmCore.TupleOf(P.Args);
  SetLength(Refs, TP.Count + A.N);
  for I := 0 to TP.Count - 1 do
    Refs[I] := TP.A[I];
  for I := 0 to A.N - 1 do
    Refs[TP.Count + I] := A.Arg(I);
  Args2 := VmCore.NewTuple(Refs);
  if TVmDict(VmCore.Ob(P.Kw)).Count = 0 then
  begin
    if A.NKw = 0 then
      Kw2 := nil
    else
      Kw2 := KwDict(A);
  end
  else
  begin
    Kw2 := VmCore.NewDict;
    D := TVmDict(VmCore.Ob(Kw2));
    Src := TVmDict(VmCore.Ob(P.Kw));
    Pos := 0;
    while Src.Next(Pos, K, V) do
      D.Put(K, V);
    for I := 0 to A.NKw - 1 do
      D.Put(A.Kw.Item(I), A.Arg(A.N + I));
  end;
  Result := VmCore.CallEx(VmCore.Ob(P.Fn), VmCore.Ob(Args2),
    VmCore.Ob(Kw2));
end;

function PartialRepr(S: TVmObj): TRef;
var
  P: TVmPartial;
  TP: TVmTuple;
  D: TVmDict;
  Arglist: string;
  Keep: TRef;
  I, Pos: Integer;
  K, V: TVmObj;
begin
  if not VmCore.ReprEnter(S) then
    Exit(VmCore.NewStr('...'));
  try
    P := TVmPartial(S);
    Arglist := '';
    TP := VmCore.TupleOf(P.Args);
    for I := 0 to TP.Count - 1 do
      Arglist := Arglist + ', ' + VmCore.ReprS(TP.Item(I));
    D := VmCore.DictOf(P.Kw);
    Pos := 0;
    while D.Next(Pos, K, V) do
    begin
      Keep := V;
      Arglist := Arglist + ', ' + VmCore.StrS(K) + '=' +
        VmCore.ReprS(VmCore.Ob(Keep));
      Keep := nil;
    end;
    Result := VmCore.NewStr(S.Typ.Name + '(' +
      VmCore.ReprS(VmCore.Ob(P.Fn)) + Arglist + ')');
  finally
    VmCore.ReprLeave(S);
  end;
end;

function PartialReduce(S: TVmObj; const A: TArgs): TRef;
var
  P: TVmPartial;
  State, Out: TRefs;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('partial.__reduce__() takes no keyword ' +
      'arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('partial.__reduce__() takes no ' +
      'arguments (%d given)', [A.N]));
  P := TVmPartial(S);
  SetLength(State, 4);
  State[0] := P.Fn;
  State[1] := P.Args;
  State[2] := P.Kw;
  if S.FDict = nil then
    State[3] := VmCore.None
  else
    State[3] := S.FDict;
  SetLength(Out, 3);
  Out[0] := S.Typ;
  Out[1] := VmCore.Tuple1(VmCore.Ob(P.Fn));
  Out[2] := VmCore.NewTuple(State);
  Result := VmCore.NewTuple(Out);
end;

function PartialSetState(S: TVmObj; const A: TArgs): TRef;
var
  P: TVmPartial;
  T: TVmTuple;
  D: TVmDict;
  Fn, FnArgs, Kw, Dict: TVmObj;
  NewArgs, NewKw, NewDict: TRef;
  Pos: Integer;
  K, V: TVmObj;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('partial.__setstate__() takes no keyword ' +
      'arguments');
  if A.N <> 1 then
    raise VmCore.TypeErr(Format('partial.__setstate__() takes exactly ' +
      'one argument (%d given)', [A.N]));
  P := TVmPartial(S);
  if not VmCore.IsTuple(A.Arg(0)) then
    raise VmCore.TypeErr('invalid partial state');
  T := VmCore.TupleOf(A.Arg(0));
  if T.Count <> 4 then
    raise VmCore.TypeErr('invalid partial state');
  Fn := T.Item(0);
  FnArgs := T.Item(1);
  Kw := T.Item(2);
  Dict := T.Item(3);
  if not VmCore.Callable(Fn) or not VmCore.IsTuple(FnArgs) or
    ((Kw <> VmCore.NoneO) and not VmCore.IsDict(Kw)) then
    raise VmCore.TypeErr('invalid partial state');
  if FnArgs.Typ = VmCore.tyTuple then
    NewArgs := FnArgs
  else
    NewArgs := VmCore.ToTuple(FnArgs);
  if Kw = VmCore.NoneO then
    NewKw := VmCore.NewDict
  else if Kw.Typ = VmCore.tyDict then
    NewKw := Kw
  else
  begin
    NewKw := VmCore.NewDict;
    D := TVmDict(VmCore.Ob(NewKw));
    Pos := 0;
    while TVmDict(Kw).Next(Pos, K, V) do
      D.Put(K, V);
  end;
  if Dict = VmCore.NoneO then
    NewDict := nil
  else
    NewDict := Dict;
  P.Fn := Fn;
  P.Args := NewArgs;
  P.Kw := NewKw;
  S.FDict := NewDict;
  Result := VmCore.None;
end;

function PartialGetFunc(S: TVmObj): TRef;
begin
  Result := TVmPartial(S).Fn;
end;

function PartialGetArgs(S: TVmObj): TRef;
begin
  Result := TVmPartial(S).Args;
end;

function PartialGetKw(S: TVmObj): TRef;
begin
  Result := TVmPartial(S).Kw;
end;

function PartialClassItem(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('partial.__class_getitem__() takes no keyword ' +
      'arguments');
  if A.N <> 1 then
    raise VmCore.TypeErr(Format('partial.__class_getitem__() takes ' +
      'exactly one argument (%d given)', [A.N]));
  Result := VmTypes.GetClassItem(S, A);
end;

{ ---- cmp_to_key ---- }

procedure TVmKeyObject.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Cmp);
  VmCore.PyVisit(V, Obj);
end;

procedure TVmKeyObject.ClearRefs;
begin
  inherited ClearRefs;
  Cmp := nil;
  Obj := nil;
end;

function KeyCall(S: TVmObj; const A: TArgs): TRef;
var
  K, R: TVmKeyObject;
  Objs: TObjs;
begin
  K := TVmKeyObject(S);
  Objs := ParseOldKw('K', A, ['obj'], 1);
  R := TVmKeyObject.Create(S.Typ);
  Result := R;
  R.Cmp := K.Cmp;
  R.Obj := Objs[0];
  R.Track;
end;

function KeyRich(A, B: TVmObj; Op: Integer): TRef;
var
  KA, KB: TVmKeyObject;
  Res: TRef;
begin
  if B.Typ <> A.Typ then
    raise VmCore.TypeErr('other argument must be K instance');
  KA := TVmKeyObject(A);
  KB := TVmKeyObject(B);
  if (KA.Obj = nil) or (KB.Obj = nil) then
    raise VmCore.ErrOf(VmCore.exAttributeError, 'object');
  Res := VmCore.Call2(VmCore.Ob(KA.Cmp), VmCore.Ob(KA.Obj),
    VmCore.Ob(KB.Obj));
  Result := VmCore.RichCompare(VmCore.Ob(Res),
    VmCore.Ob(VmCore.NewInt(0)), Op);
end;

function KeyGetObj(S: TVmObj): TRef;
begin
  if TVmKeyObject(S).Obj = nil then
    Result := VmCore.None
  else
    Result := TVmKeyObject(S).Obj;
end;

procedure KeySetObj(S, V: TVmObj);
begin
  TVmKeyObject(S).Obj := V;
end;

function FCmpToKey(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmKeyObject;
  M: TVmObj;
  N: Integer;
begin
  N := A.N + A.NKw;
  if N > 1 then
    if A.N = 0 then
      raise VmCore.TypeErr(Format('cmp_to_key() takes at most 1 ' +
        'keyword argument (%d given)', [N]))
    else
      raise VmCore.TypeErr(Format('cmp_to_key() takes at most 1 ' +
        'argument (%d given)', [N]));
  if A.N = 1 then
    M := A.Arg(0)
  else if (A.NKw = 1) and (VmCore.SOf(A.Kw.Item(0)) = 'mycmp') then
    M := A.Arg(A.N)
  else
    raise VmCore.TypeErr('cmp_to_key() missing required argument ' +
      '''mycmp'' (pos 1)');
  R := TVmKeyObject.Create(tyKeyObject);
  Result := R;
  R.Cmp := M;
  R.Track;
end;

{ ---- reduce ---- }

function FReduce(S: TVmObj; const A: TArgs): TRef;
var
  Func: TVmObj;
  It, Item, Res: TRef;
  HaveRes: Boolean;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('reduce() takes no keyword arguments');
  VmCore.CheckPos('reduce', A, 2, 3);
  Func := A.Arg(0);
  HaveRes := A.N = 3;
  if HaveRes then
    Res := A.Arg(2)
  else
    Res := nil;
  try
    It := VmCore.Iter(A.Arg(1));
  except
    on E: EVmError do
      if VmCore.ErrIs(E, VmCore.exTypeError) then
        raise VmCore.TypeErr('reduce() arg 2 must support iteration')
      else
        raise;
  end;
  while True do
  begin
    try
      Item := VmCore.IterNext(VmCore.Ob(It));
    except
      on E: EVmError do
        if VmCore.ErrIs(E, VmCore.exStopIteration) then
          Item := nil
        else
          raise;
    end;
    if Item = nil then
      Break;
    if not HaveRes then
    begin
      Res := Item;
      HaveRes := True;
    end
    else
      Res := VmCore.Call2(Func, VmCore.Ob(Res), VmCore.Ob(Item));
  end;
  if not HaveRes then
    raise VmCore.TypeErr('reduce() of empty iterable with no initial ' +
      'value');
  Result := Res;
end;

{ ---- the lru cache ---- }

constructor TVmLruCache.Create(AType: TVmType);
begin
  inherited Create(AType);
  Root := TVmLruLink.Create(tyLruLink);
  RootRef := Root;
  Root.Prev := Root;
  Root.Next := Root;
end;

destructor TVmLruCache.Destroy;
begin
  Root.Prev := Root;
  Root.Next := Root;
  Cache := nil;
  Func := nil;
  KwdMark := nil;
  CacheInfoType := nil;
  RootRef := nil;
  inherited Destroy;
end;

procedure TVmLruCache.Traverse(V: TVisit);
var
  Link: TVmLruLink;
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Cache);
  VmCore.PyVisit(V, Func);
  VmCore.PyVisit(V, KwdMark);
  VmCore.PyVisit(V, CacheInfoType);
  Link := Root.Next;
  while Link <> Root do
  begin
    VmCore.PyVisit(V, Link.Key);
    VmCore.PyVisit(V, Link.Result);
    Link := Link.Next;
  end;
end;

procedure TVmLruCache.ClearRefs;
begin
  Root.Prev := Root;
  Root.Next := Root;
  Cache := nil;
  Func := nil;
  KwdMark := nil;
  CacheInfoType := nil;
  inherited ClearRefs;
end;

procedure LruExtract(Link: TVmLruLink);
begin
  Link.Prev.Next := Link.Next;
  Link.Next.Prev := Link.Prev;
end;

procedure LruAppend(L: TVmLruCache; Link: TVmLruLink);
var
  Last: TVmLruLink;
begin
  Last := L.Root.Prev;
  Last.Next := Link;
  L.Root.Prev := Link;
  Link.Prev := Last;
  Link.Next := L.Root;
end;

procedure LruPrepend(L: TVmLruCache; Link: TVmLruLink);
var
  First: TVmLruLink;
begin
  First := L.Root.Next;
  First.Prev := Link;
  L.Root.Next := Link;
  Link.Prev := L.Root;
  Link.Next := First;
end;

function LruMakeKey(L: TVmLruCache; const A: TArgs): TRef;
var
  Refs: TRefs;
  Item: TVmObj;
  I, N, K: Integer;
begin
  if not L.Typed and (A.NKw = 0) then
  begin
    if A.N = 1 then
    begin
      Item := A.Arg(0);
      if (Item.Typ = VmCore.tyStr) or (Item.Typ = VmCore.tyInt) then
      begin
        Result := Item;
        Exit;
      end;
    end;
    SetLength(Refs, A.N);
    for I := 0 to A.N - 1 do
      Refs[I] := A.Arg(I);
    Result := VmCore.NewTuple(Refs);
    Exit;
  end;
  N := A.N;
  if A.NKw > 0 then
    N := N + 1 + 2 * A.NKw;
  if L.Typed then
    N := N + A.N + A.NKw;
  SetLength(Refs, N);
  K := 0;
  for I := 0 to A.N - 1 do
  begin
    Refs[K] := A.Arg(I);
    Inc(K);
  end;
  if A.NKw > 0 then
  begin
    Refs[K] := L.KwdMark;
    Inc(K);
    for I := 0 to A.NKw - 1 do
    begin
      Refs[K] := A.Kw.Item(I);
      Refs[K + 1] := A.Arg(A.N + I);
      Inc(K, 2);
    end;
  end;
  if L.Typed then
  begin
    for I := 0 to A.N - 1 do
    begin
      Refs[K] := A.Arg(I).Typ;
      Inc(K);
    end;
    for I := 0 to A.NKw - 1 do
    begin
      Refs[K] := A.Arg(A.N + I).Typ;
      Inc(K);
    end;
  end;
  Result := VmCore.NewTuple(Refs);
end;

function LruUncached(L: TVmLruCache; const A: TArgs): TRef;
begin
  Inc(L.Misses);
  Result := VmCore.Call(VmCore.Ob(L.Func), A);
end;

function LruInfinite(L: TVmLruCache; const A: TArgs): TRef;
var
  D: TVmDict;
  Key, Res: TRef;
  H: Int64;
  R: TVmObj;
begin
  D := TVmDict(VmCore.Ob(L.Cache));
  Key := LruMakeKey(L, A);
  H := VmCore.HashOf(VmCore.Ob(Key));
  R := D.GetH(VmCore.Ob(Key), H);
  if R <> nil then
  begin
    Inc(L.Hits);
    Result := R;
    Exit;
  end;
  Inc(L.Misses);
  Res := VmCore.Call(VmCore.Ob(L.Func), A);
  D.PutH(VmCore.Ob(Key), VmCore.Ob(Res), H);
  Result := Res;
end;

function LruBounded(L: TVmLruCache; const A: TArgs): TRef;
var
  D: TVmDict;
  Key, Res, Keep, OldKey, OldResult: TRef;
  H: Int64;
  Link: TVmLruLink;
begin
  D := TVmDict(VmCore.Ob(L.Cache));
  Key := LruMakeKey(L, A);
  H := VmCore.HashOf(VmCore.Ob(Key));
  Link := TVmLruLink(D.GetH(VmCore.Ob(Key), H));
  if Link <> nil then
  begin
    LruExtract(Link);
    LruAppend(L, Link);
    Inc(L.Hits);
    Result := Link.Result;
    Exit;
  end;
  Inc(L.Misses);
  Res := VmCore.Call(VmCore.Ob(L.Func), A);
  if D.GetH(VmCore.Ob(Key), H) <> nil then
  begin
    Result := Res;
    Exit;
  end;
  if (D.Count < L.MaxSize) or (L.Root.Next = L.Root) then
  begin
    { the cache is not full: put the result in a new link }
    Keep := TVmLruLink.Create(tyLruLink);
    Link := TVmLruLink(VmCore.Ob(Keep));
    Link.Hash := H;
    Link.Key := VmCore.Ob(Key);
    Link.Result := VmCore.Ob(Res);
    D.PutH(VmCore.Ob(Key), Link, H);
    LruAppend(L, Link);
    Result := Res;
    Exit;
  end;
  { the cache is full: evict the oldest link and reuse it }
  Keep := L.Root.Next;
  Link := TVmLruLink(VmCore.Ob(Keep));
  LruExtract(Link);
  OldKey := Link.Key;
  OldResult := Link.Result;
  try
    if not D.DelH(VmCore.Ob(OldKey), Link.Hash) then
    begin
      { the key is already gone: the link is an orphan }
      Result := Res;
      Exit;
    end;
  except
    LruPrepend(L, Link);
    raise;
  end;
  Link.Hash := H;
  Link.Key := VmCore.Ob(Key);
  Link.Result := VmCore.Ob(Res);
  D.PutH(VmCore.Ob(Key), Link, H);
  LruAppend(L, Link);
  { C decrefs popresult, oldkey and oldresult here }
  if VmCore.Ob(OldResult) <> nil then
    OldResult := nil;
  OldKey := nil;
  Keep := nil;
  Result := Res;
end;

function LruCacheCall(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmLruCache;
begin
  L := TVmLruCache(S);
  case L.Wrapper of
    0: Result := LruUncached(L, A);
    1: Result := LruInfinite(L, A);
    else
      Result := LruBounded(L, A);
  end;
end;

function LruCacheNew(T: TVmType; const A: TArgs): TRef;
var
  Objs: TObjs;
  Func, MaxO, CIT: TVmObj;
  Typed: Boolean;
  MaxSize: Int64;
  Wrapper: Integer;
  L: TVmLruCache;
begin
  Objs := ParseOldKw('lru_cache', A,
    ['user_function', 'maxsize', 'typed', 'cache_info_type'], 4);
  Typed := VmCore.Truth(Objs[2]);
  Func := Objs[0];
  MaxO := Objs[1];
  CIT := Objs[3];
  if not VmCore.Callable(Func) then
    raise VmCore.TypeErr('the first argument must be callable');
  if MaxO = VmCore.NoneO then
  begin
    Wrapper := 1;
    MaxSize := -1;
  end
  else if VmCore.HasIndex(MaxO) then
  begin
    MaxSize := ASSizeExc(MaxO);
    if MaxSize < 0 then
      MaxSize := 0;
    if MaxSize = 0 then
      Wrapper := 0
    else
      Wrapper := 2;
  end
  else
    raise VmCore.TypeErr('maxsize should be integer or None');
  L := TVmLruCache.Create(T);
  Result := L;
  L.Wrapper := Wrapper;
  L.Typed := Typed;
  L.Cache := VmCore.NewDict;
  L.Func := Func;
  L.Hits := 0;
  L.Misses := 0;
  L.MaxSize := MaxSize;
  L.KwdMark := KwdMark;
  L.CacheInfoType := CIT;
  L.Track;
end;

function LruCacheDescrGet(D, O, T: TVmObj): TRef;
begin
  if (O = nil) or (O = VmCore.NoneO) then
    Result := D
  else
    Result := VmTypes.NewMethod(D, O);
end;

function LruCacheInfo(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmLruCache;
  Refs: TRefs;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('_lru_cache_wrapper.cache_info() takes no ' +
      'keyword arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('_lru_cache_wrapper.cache_info() ' +
      'takes no arguments (%d given)', [A.N]));
  L := TVmLruCache(S);
  SetLength(Refs, 4);
  Refs[0] := VmCore.NewInt(L.Hits);
  Refs[1] := VmCore.NewInt(L.Misses);
  if L.MaxSize = -1 then
    Refs[2] := VmCore.None
  else
    Refs[2] := VmCore.NewInt(L.MaxSize);
  Refs[3] := VmCore.NewInt(TVmDict(VmCore.Ob(L.Cache)).Count);
  Result := VmCore.CallRefs(VmCore.Ob(L.CacheInfoType), Refs);
end;

function LruCacheClear(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmLruCache;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('_lru_cache_wrapper.cache_clear() takes no ' +
      'keyword arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('_lru_cache_wrapper.cache_clear() ' +
      'takes no arguments (%d given)', [A.N]));
  L := TVmLruCache(S);
  L.Root.Prev := L.Root;
  L.Root.Next := L.Root;
  L.Hits := 0;
  L.Misses := 0;
  TVmDict(VmCore.Ob(L.Cache)).Clear;
  Result := VmCore.None;
end;

function LruReduce(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('_lru_cache_wrapper.__reduce__() takes no ' +
      'keyword arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('_lru_cache_wrapper.__reduce__() ' +
      'takes no arguments (%d given)', [A.N]));
  Result := VmCore.GetAttrS(S, '__qualname__');
end;

function LruCopy(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('_lru_cache_wrapper.__copy__() takes no ' +
      'keyword arguments');
  Result := S;
end;

function LruDeepCopy(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('_lru_cache_wrapper.__deepcopy__() takes no ' +
      'keyword arguments');
  Result := S;
end;

{ ---- the module ---- }

function MakeFunctools: TRef;
var
  M: TRef;
  MO: TVmObj;
begin
  M := VmTypes.NewModule('_functools');
  MO := VmCore.Ob(M);
  VmCore.InstDict(MO).PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    'Tools that operate on functions.')));
  AddModFunc(MO, 'reduce', @FReduce, mkAny, 0, -1,
    'reduce(function, iterable[, initial]) -> value'#10#10 +
    'Apply a function of two arguments cumulatively to the items of ' +
    'an iterable, from left to right.'#10#10 +
    'This effectively reduces the iterable to a single value.  If ' +
    'initial is present,'#10 +
    'it is placed before the items of the iterable in the ' +
    'calculation, and serves as'#10 +
    'a default when the iterable is empty.'#10#10 +
    'For example, reduce(lambda x, y: x+y, [1, 2, 3, 4, 5])'#10 +
    'calculates ((((1 + 2) + 3) + 4) + 5).');
  AddModFunc(MO, 'cmp_to_key', @FCmpToKey, mkAny, 0, -1,
    'cmp_to_key($module, /, mycmp)'#10'--'#10#10 +
    'Convert a cmp= function into a key= function.'#10#10 +
    '  mycmp'#10 +
    '    Function that compares two objects.');
  VmCore.InstDict(MO).PutS('partial', tyPartial);
  VmCore.InstDict(MO).PutS('_lru_cache_wrapper', tyLruCache);
  Result := M;
end;

procedure InitFunctools;
var
  T: TVmType;
  N: TVmNative;
begin
  KwdMark := VmCore.Alloc(VmCore.tyObject);
  tyLruLink := VmCore.NewStatic('functools._lru_list_elem', nil,
    TVmLruLink, []);
  VmCore.ReadyType(tyLruLink);
  tyKeyObject := VmCore.NewStatic('functools.KeyWrapper', nil,
    TVmKeyObject, []);
  T := tyKeyObject;
  T.S[sCall] := @KeyCall;
  T.S[sRich] := @KeyRich;
  VmCore.AddGet(T, 'obj', @KeyGetObj, @KeySetObj, True);
  TVmGetSet(T.Dict.GetS('obj')).Doc := 'Value wrapped by a key ' +
    'function.';
  VmCore.ReadyType(T);
  tyPartial := VmCore.NewStatic('functools.partial', nil, TVmPartial,
    [tfBase, tfDict, tfWeak]);
  tyPartial.BasicSize := 64;
  T := tyPartial;
  T.S[sNew] := @PartialNew;
  T.S[sCall] := @PartialCall;
  T.S[sRepr] := @PartialRepr;
  VmCore.AddMethod(T, '__reduce__', @PartialReduce, mkAny);
  VmCore.AddMethod(T, '__setstate__', @PartialSetState, mkAny);
  VmCore.AddClassMethod(T, '__class_getitem__', @PartialClassItem,
    mkAny);
  N := TVmNative(T.Dict.GetS('__class_getitem__'));
  N.Doc := 'See PEP 585';
  VmCore.AddGet(T, 'func', @PartialGetFunc, nil, True);
  TVmGetSet(T.Dict.GetS('func')).Doc :=
    'function object to use in future partial calls';
  VmCore.AddGet(T, 'args', @PartialGetArgs, nil, True);
  TVmGetSet(T.Dict.GetS('args')).Doc :=
    'tuple of arguments to future partial calls';
  VmCore.AddGet(T, 'keywords', @PartialGetKw, nil, True);
  TVmGetSet(T.Dict.GetS('keywords')).Doc :=
    'dictionary of keyword arguments to future partial calls';
  VmCore.AddGet(T, '__dict__', @InstDictGet, @InstDictSet);
  T.Doc := 'partial(func, *args, **keywords) - new function with ' +
    'partial application'#10 +
    '    of the given arguments and keywords.'#10;
  VmCore.ReadyType(T);
  tyLruCache := VmCore.NewStatic('functools._lru_cache_wrapper', nil,
    TVmLruCache, [tfDict, tfWeak]);
  tyLruCache.BasicSize := 152;
  T := tyLruCache;
  T.S[sNew] := @LruCacheNew;
  T.S[sCall] := @LruCacheCall;
  T.S[sGet] := @LruCacheDescrGet;
  N := VmCore.AddMethod(T, 'cache_info', @LruCacheInfo, mkAny);
  N.Doc := 'cache_info($self, /)'#10'--'#10#10'Report cache statistics';
  N := VmCore.AddMethod(T, 'cache_clear', @LruCacheClear, mkAny);
  N.Doc := 'cache_clear($self, /)'#10'--'#10#10 +
    'Clear the cache and cache statistics';
  VmCore.AddMethod(T, '__reduce__', @LruReduce, mkAny);
  VmCore.AddMethod(T, '__copy__', @LruCopy, mkAny);
  VmCore.AddMethod(T, '__deepcopy__', @LruDeepCopy, mkAny);
  VmCore.AddGet(T, '__dict__', @InstDictGet, @InstDictSet);
  T.Doc := 'Create a cached callable that wraps another function.'#10#10 +
    'user_function:      the function being cached'#10#10 +
    'maxsize:  0         for no caching'#10 +
    '          None      for unlimited cache size'#10 +
    '          n         for a bounded cache'#10#10 +
    'typed:    False     cache f(3) and f(3.0) as identical calls'#10 +
    '          True      cache f(3) and f(3.0) as distinct calls'#10#10 +
    'cache_info_type:    namedtuple class with the fields:'#10 +
    '                        hits misses currsize maxsize'#10;
  VmCore.ReadyType(T);
end;

{ ==== _collections: Modules/_collectionsmodule.c ==== }

function DeqCopyOf(S: TVmObj): TRef; forward;

const
  { BLOCKLEN and CENTER of the C deque }
  BlockLen = 64;
  Center = 31;
  DeqNoArgs: TArgs = (P: nil; N: 0; Kw: nil);

function NewBlock: TDequeBlock;
begin
  Result := TDequeBlock.Create;
  Result.LeftLink := nil;
  Result.RightLink := nil;
end;

{ METH_NOARGS and METH_O with the qualname that CPython gives }
procedure CheckNoArgs(const Fn: string; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(Fn + '() takes no keyword arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('%s() takes no arguments (%d given)',
      [Fn, A.N]));
end;

procedure CheckOneArg(const Fn: string; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(Fn + '() takes no keyword arguments');
  if A.N <> 1 then
    raise VmCore.TypeErr(Format('%s() takes exactly one argument ' +
      '(%d given)', [Fn, A.N]));
end;

{ PyIter_Next: nil at the end; StopIteration is cleared, other errors
  go on }
function NextOrNil(It: TVmObj): TRef;
begin
  try
    Result := VmCore.IterNext(It);
  except
    on E: EVmError do
      if VmCore.ErrIs(E, VmCore.exStopIteration) then
        Result := nil
      else
        raise;
  end;
end;

{ _PyEval_SliceIndexNotNone: None and a non-index give a TypeError, a
  big int is clipped }
function SliceIndex(O: TVmObj): Int64;
begin
  if not VmCore.HasIndex(O) then
    raise VmCore.TypeErr('slice indices must be integers or have an ' +
      '__index__ method');
  Result := VmCore.IndexInt(O, True);
end;

{ _PyObject_GetState: __getstate__ when the type has it, else the
  __dict__ or None }
function GetObjState(O: TVmObj): TRef;
var
  R: TRef;
begin
  R := VmCore.LookupSpecial(O, '__getstate__');
  if R = nil then
  begin
    if (O.FDict <> nil) and (VmCore.DictOf(O.FDict).Count > 0) then
      Result := O.FDict
    else
      Result := VmCore.None;
    Exit;
  end;
  Result := VmCore.Call0(VmCore.Ob(R));
end;

{ ---- the blocks of a deque ---- }

{ deque_popleft: the item comes out with its reference }
function DeqPopLeft(D: TVmDeque): TRef;
var
  Prev: TDequeBlock;
begin
  if D.Len = 0 then
    raise VmCore.IndexErr('pop from an empty deque');
  Result := D.LeftBlock.Data[D.LeftIndex];
  D.LeftBlock.Data[D.LeftIndex] := nil;
  Inc(D.LeftIndex);
  Dec(D.Len);
  Inc(D.State);
  if D.LeftIndex = BlockLen then
    if D.Len > 0 then
    begin
      Prev := D.LeftBlock.RightLink;
      D.LeftBlock.Free;
      Prev.LeftLink := nil;
      D.LeftBlock := Prev;
      D.LeftIndex := 0;
    end
    else
    begin
      { re-center instead of freeing a block }
      D.LeftIndex := Center + 1;
      D.RightIndex := Center;
    end;
end;

{ deque_pop }
function DeqPop(D: TVmDeque): TRef;
var
  Prev: TDequeBlock;
begin
  if D.Len = 0 then
    raise VmCore.IndexErr('pop from an empty deque');
  Result := D.RightBlock.Data[D.RightIndex];
  D.RightBlock.Data[D.RightIndex] := nil;
  Dec(D.RightIndex);
  Dec(D.Len);
  Inc(D.State);
  if D.RightIndex < 0 then
    if D.Len > 0 then
    begin
      Prev := D.RightBlock.LeftLink;
      D.RightBlock.Free;
      Prev.RightLink := nil;
      D.RightBlock := Prev;
      D.RightIndex := BlockLen - 1;
    end
    else
    begin
      D.LeftIndex := Center + 1;
      D.RightIndex := Center;
    end;
end;

{ deque_append_internal: the item keeps the reference it is given }
procedure DeqAppendInternal(D: TVmDeque; Item: TRef; MaxLen: Int64);
var
  B: TDequeBlock;
begin
  if D.RightIndex = BlockLen - 1 then
  begin
    B := NewBlock;
    B.LeftLink := D.RightBlock;
    D.RightBlock.RightLink := B;
    D.RightBlock := B;
    D.RightIndex := -1;
  end;
  Inc(D.Len);
  Inc(D.RightIndex);
  D.RightBlock.Data[D.RightIndex] := Item;
  if (MaxLen >= 0) and (D.Len > MaxLen) then
    VmCore.Ob(DeqPopLeft(D))
  else
    Inc(D.State);
end;

{ deque_appendleft_internal }
procedure DeqAppendLeftInternal(D: TVmDeque; Item: TRef; MaxLen: Int64);
var
  B: TDequeBlock;
begin
  if D.LeftIndex = 0 then
  begin
    B := NewBlock;
    B.RightLink := D.LeftBlock;
    D.LeftBlock.LeftLink := B;
    D.LeftBlock := B;
    D.LeftIndex := BlockLen;
  end;
  Inc(D.Len);
  Dec(D.LeftIndex);
  D.LeftBlock.Data[D.LeftIndex] := Item;
  if (MaxLen >= 0) and (D.Len > MaxLen) then
    VmCore.Ob(DeqPop(D))
  else
    Inc(D.State);
end;

{ deque_clear: the deque is made empty first, so that the decrefs of
  the items cannot confuse it }
procedure DeqClear(D: TVmDeque);
var
  B, Prev, LeftBlock: TDequeBlock;
  N, M, Idx, Limit, LeftIndex: Int64;
begin
  if D.Len = 0 then
    Exit;
  B := NewBlock;
  N := D.Len;
  LeftBlock := D.LeftBlock;
  LeftIndex := D.LeftIndex;
  D.Len := 0;
  D.LeftBlock := B;
  D.RightBlock := B;
  D.LeftIndex := Center + 1;
  D.RightIndex := Center;
  Inc(D.State);
  { release the items of the old blocks, then free them }
  M := BlockLen - LeftIndex;
  if M > N then
    M := N;
  Idx := LeftIndex;
  Limit := LeftIndex + M;
  Dec(N, M);
  while True do
  begin
    if Idx = Limit then
    begin
      if N = 0 then
        Break;
      Prev := LeftBlock;
      LeftBlock := LeftBlock.RightLink;
      M := N;
      if M > BlockLen then
        M := BlockLen;
      Idx := 0;
      Limit := M;
      Dec(N, M);
      Prev.Free;
    end;
    LeftBlock.Data[Idx] := nil;
    Inc(Idx);
  end;
  LeftBlock.Free;
end;

{ _deque_rotate: moves the items between the ends; a block that loses
  all its items is kept as the spare B and freed or reused at the end }
function DeqRotate(D: TVmDeque; N: Int64): Boolean;
var
  B, LeftBlock, RightBlock: TDequeBlock;
  LeftIndex, RightIndex, Len, HalfLen, M, SrcI, DestI, J: Int64;
begin
  LeftBlock := D.LeftBlock;
  RightBlock := D.RightBlock;
  LeftIndex := D.LeftIndex;
  RightIndex := D.RightIndex;
  Len := D.Len;
  HalfLen := Len shr 1;
  B := nil;
  if Len <= 1 then
    Exit(True);
  if (N > HalfLen) or (N < -HalfLen) then
  begin
    N := N mod Len;
    if N > HalfLen then
      N := N - Len
    else if N < -HalfLen then
      N := N + Len;
  end;
  Inc(D.State);
  while N > 0 do
  begin
    if LeftIndex = 0 then
    begin
      if B = nil then
        B := NewBlock;
      B.RightLink := LeftBlock;
      LeftBlock.LeftLink := B;
      LeftBlock := B;
      B.LeftLink := nil;
      LeftIndex := BlockLen;
      B := nil;
    end;
    M := N;
    if M > RightIndex + 1 then
      M := RightIndex + 1;
    if M > LeftIndex then
      M := LeftIndex;
    Dec(RightIndex, M);
    Dec(LeftIndex, M);
    SrcI := RightIndex + 1;
    DestI := LeftIndex;
    Dec(N, M);
    J := M;
    while J > 0 do
    begin
      LeftBlock.Data[DestI] := RightBlock.Data[SrcI];
      RightBlock.Data[SrcI] := nil;
      Inc(DestI);
      Inc(SrcI);
      Dec(J);
    end;
    if RightIndex < 0 then
    begin
      B := RightBlock;
      RightBlock := RightBlock.LeftLink;
      RightBlock.RightLink := nil;
      RightIndex := BlockLen - 1;
    end;
  end;
  while N < 0 do
  begin
    if RightIndex = BlockLen - 1 then
    begin
      if B = nil then
        B := NewBlock;
      B.LeftLink := RightBlock;
      RightBlock.RightLink := B;
      RightBlock := B;
      B.RightLink := nil;
      RightIndex := -1;
      B := nil;
    end;
    M := -N;
    if M > BlockLen - LeftIndex then
      M := BlockLen - LeftIndex;
    if M > BlockLen - 1 - RightIndex then
      M := BlockLen - 1 - RightIndex;
    SrcI := LeftIndex;
    DestI := RightIndex + 1;
    Inc(LeftIndex, M);
    Inc(RightIndex, M);
    Inc(N, M);
    J := M;
    while J > 0 do
    begin
      RightBlock.Data[DestI] := LeftBlock.Data[SrcI];
      LeftBlock.Data[SrcI] := nil;
      Inc(DestI);
      Inc(SrcI);
      Dec(J);
    end;
    if LeftIndex = BlockLen then
    begin
      B := LeftBlock;
      LeftBlock := LeftBlock.RightLink;
      LeftBlock.LeftLink := nil;
      LeftIndex := 0;
    end;
  end;
  if B <> nil then
    B.Free;
  D.LeftBlock := LeftBlock;
  D.RightBlock := RightBlock;
  D.LeftIndex := LeftIndex;
  D.RightIndex := RightIndex;
  Result := True;
end;

{ deque_del_item }
function DeqDelItem(D: TVmDeque; I: Int64): Boolean;
begin
  if not DeqRotate(D, -I) then
    Exit(False);
  VmCore.Ob(DeqPopLeft(D));
  Result := DeqRotate(D, I);
end;

{ PySequence_List of a deque }
function DeqList(D: TVmDeque): TRef;
var
  L: TVmList;
  B: TDequeBlock;
  I: Int64;
begin
  Result := VmCore.NewList;
  L := VmCore.ListOfRef(Result);
  B := D.LeftBlock;
  I := D.LeftIndex;
  while B <> D.RightBlock do
  begin
    while I < BlockLen do
    begin
      L.Append(VmCore.Ob(B.Data[I]));
      Inc(I);
    end;
    I := 0;
    B := B.RightLink;
  end;
  while I <= D.RightIndex do
  begin
    L.Append(VmCore.Ob(B.Data[I]));
    Inc(I);
  end;
end;

{ deque_extend }
function DeqExtend(D: TVmDeque; Iterable: TVmObj): TRef;
var
  It, Item, S: TRef;
begin
  if Iterable = D then
  begin
    S := DeqList(D);
    Result := DeqExtend(D, VmCore.Ob(S));
    Exit;
  end;
  It := VmCore.Iter(Iterable);
  if D.MaxLen = 0 then
  begin
    { consume the iterator, discarding the items }
    while True do
    begin
      Item := NextOrNil(VmCore.Ob(It));
      if Item = nil then
        Break;
      Item := nil;
    end;
    Exit(VmCore.None);
  end;
  if D.Len = 0 then
  begin
    { space saving heuristic: start filling from the left }
    D.LeftIndex := 1;
    D.RightIndex := 0;
  end;
  while True do
  begin
    Item := NextOrNil(VmCore.Ob(It));
    if Item = nil then
      Break;
    DeqAppendInternal(D, Item, D.MaxLen);
    Item := nil;
  end;
  Result := VmCore.None;
end;

{ deque_extendleft }
function DeqExtendLeft(D: TVmDeque; Iterable: TVmObj): TRef;
var
  It, Item, S: TRef;
begin
  if Iterable = D then
  begin
    S := DeqList(D);
    Result := DeqExtendLeft(D, VmCore.Ob(S));
    Exit;
  end;
  It := VmCore.Iter(Iterable);
  if D.MaxLen = 0 then
  begin
    while True do
    begin
      Item := NextOrNil(VmCore.Ob(It));
      if Item = nil then
        Break;
      Item := nil;
    end;
    Exit(VmCore.None);
  end;
  if D.Len = 0 then
  begin
    { space saving heuristic: start filling from the right }
    D.LeftIndex := BlockLen - 1;
    D.RightIndex := BlockLen - 2;
  end;
  while True do
  begin
    Item := NextOrNil(VmCore.Ob(It));
    if Item = nil then
      Break;
    DeqAppendLeftInternal(D, Item, D.MaxLen);
    Item := nil;
  end;
  Result := VmCore.None;
end;

{ ---- the deque object ---- }

destructor TVmDeque.Destroy;
var
  B, N: TDequeBlock;
begin
  DeqClear(Self);
  B := LeftBlock;
  while B <> nil do
  begin
    N := B.RightLink;
    B.Free;
    B := N;
  end;
  LeftBlock := nil;
  RightBlock := nil;
  inherited Destroy;
end;

procedure TVmDeque.Traverse(V: TVisit);
var
  B: TDequeBlock;
  I: Int64;
begin
  inherited Traverse(V);
  B := LeftBlock;
  I := LeftIndex;
  while B <> RightBlock do
  begin
    while I < BlockLen do
    begin
      VmCore.PyVisit(V, B.Data[I]);
      Inc(I);
    end;
    I := 0;
    B := B.RightLink;
  end;
  while I <= RightIndex do
  begin
    VmCore.PyVisit(V, B.Data[I]);
    Inc(I);
  end;
end;

procedure TVmDeque.ClearRefs;
begin
  DeqClear(Self);
  inherited ClearRefs;
end;

{ deque_new: the arguments are for deque_init }
function DequeNew(T: TVmType; const A: TArgs): TRef;
var
  D: TVmDeque;
begin
  D := TVmDeque.Create(T);
  Result := D;
  D.LeftBlock := NewBlock;
  D.RightBlock := D.LeftBlock;
  D.LeftIndex := Center + 1;
  D.RightIndex := Center;
  D.Len := 0;
  D.State := 0;
  D.MaxLen := -1;
  D.Track;
end;

{ deque_init }
procedure DeqInit(S: TVmObj; const A: TArgs);
var
  D: TVmDeque;
  Iterable, MaxlenObj: TVmObj;
  Objs: TObjs;
  MaxLen: Int64;
begin
  D := TVmDeque(S);
  Iterable := nil;
  MaxlenObj := nil;
  if (A.NKw = 0) and (A.N <= 2) then
  begin
    if A.N > 0 then
      Iterable := A.Arg(0);
    if A.N > 1 then
      MaxlenObj := A.Arg(1);
  end
  else
  begin
    Objs := ParseOldKw('deque', A, ['iterable', 'maxlen'], 0);
    Iterable := Objs[0];
    MaxlenObj := Objs[1];
  end;
  MaxLen := -1;
  if (MaxlenObj <> nil) and (MaxlenObj <> VmCore.NoneO) then
  begin
    { PyLong_AsSsize_t, which does not call __index__ }
    if not (MaxlenObj is TVmInt) then
      raise VmCore.TypeErr('an integer is required');
    if TVmInt(MaxlenObj).IsBig then
      raise VmCore.OverflowErr('Python int too large to convert to C ' +
        'ssize_t');
    MaxLen := TVmInt(MaxlenObj).V;
    if MaxLen < 0 then
      raise VmCore.ValueErr('maxlen must be non-negative');
  end;
  D.MaxLen := MaxLen;
  if D.Len > 0 then
    DeqClear(D);
  if Iterable <> nil then
    VmCore.Ob(DeqExtend(D, Iterable));
end;

{ ---- the methods of a deque ---- }

function DeqRepr(S: TVmObj): TRef;
var
  D: TVmDeque;
  L: TRef;
begin
  if not VmCore.ReprEnter(S) then
    Exit(VmCore.NewStr('[...]'));
  try
    D := TVmDeque(S);
    L := DeqList(D);
    if D.MaxLen >= 0 then
      Result := VmCore.NewStr(VmCore.TypeQualName(S.Typ) + '(' +
        VmCore.ReprS(VmCore.Ob(L)) + ', maxlen=' + IntToStr(D.MaxLen) +
        ')')
    else
      Result := VmCore.NewStr(VmCore.TypeQualName(S.Typ) + '(' +
        VmCore.ReprS(VmCore.Ob(L)) + ')');
  finally
    VmCore.ReprLeave(S);
  end;
end;

{ deque_richcompare }
function DeqRich(A, B: TVmObj; Op: Integer): TRef;
var
  DA, DB: TVmDeque;
  It1, It2, X, Y: TRef;
  XNil, YNil, Cmp: Boolean;
begin
  if not (A.Typ.IsSub(tyDeque) and B.Typ.IsSub(tyDeque)) then
    Exit(VmCore.NotImpl);
  DA := TVmDeque(A);
  DB := TVmDeque(B);
  if Op = VmCore.opEq then
  begin
    if A = B then
      Exit(VmCore.TrueO);
    if DA.Len <> DB.Len then
      Exit(VmCore.FalseO);
  end;
  if Op = VmCore.opNe then
  begin
    if A = B then
      Exit(VmCore.FalseO);
    if DA.Len <> DB.Len then
      Exit(VmCore.TrueO);
  end;
  It1 := VmCore.Iter(A);
  It2 := VmCore.Iter(B);
  X := nil;
  Y := nil;
  while True do
  begin
    X := NextOrNil(VmCore.Ob(It1));
    Y := NextOrNil(VmCore.Ob(It2));
    if (X = nil) or (Y = nil) then
      Break;
    if not VmCore.CompareBool(VmCore.Ob(X), VmCore.Ob(Y), VmCore.opEq) then
    begin
      Cmp := VmCore.CompareBool(VmCore.Ob(X), VmCore.Ob(Y), Op);
      X := nil;
      Y := nil;
      Exit(VmCore.NewBool(Cmp));
    end;
    X := nil;
    Y := nil;
  end;
  XNil := X = nil;
  YNil := Y = nil;
  X := nil;
  Y := nil;
  case Op of
    VmCore.opLt:
      Cmp := not YNil;
    VmCore.opLe:
      Cmp := XNil;
    VmCore.opEq:
      Cmp := XNil = YNil;
    VmCore.opNe:
      Cmp := XNil <> YNil;
    VmCore.opGt:
      Cmp := not XNil;
    else
      Cmp := YNil;
  end;
  Result := VmCore.NewBool(Cmp);
end;

{ deque_iter and deque_reviter }
function DeqMakeIter(S: TVmObj): TRef;
var
  D: TVmDeque;
  It: TVmDequeIter;
begin
  D := TVmDeque(S);
  It := TVmDequeIter.Create(tyDequeIter);
  Result := It;
  It.Block := D.LeftBlock;
  It.Index := D.LeftIndex;
  It.Deque := D;
  It.State := D.State;
  It.Counter := D.Len;
  It.Track;
end;

function DeqMakeRevIter(S: TVmObj): TRef;
var
  D: TVmDeque;
  It: TVmDequeIter;
begin
  D := TVmDeque(S);
  It := TVmDequeIter.Create(tyDequeRevIter);
  Result := It;
  It.Block := D.RightBlock;
  It.Index := D.RightIndex;
  It.Deque := D;
  It.State := D.State;
  It.Counter := D.Len;
  It.Track;
end;

function DeqLen(S: TVmObj): Int64;
begin
  Result := TVmDeque(S).Len;
end;

{ deque_concat }
function DeqConcat(A, B: TVmObj): TRef;
var
  ND: TRef;
begin
  if not VmCore.IsInstance(B, tyDeque) then
    raise VmCore.TypeErr(Format('can only concatenate deque (not "%s") ' +
      'to deque', [B.Typ.Name]));
  ND := DeqCopyOf(A);
  VmCore.Ob(DeqExtend(TVmDeque(VmCore.Ob(ND)), B));
  Result := ND;
end;

{ deque_inplace_concat }
function DeqInplaceConcat(A, B: TVmObj): TRef;
begin
  VmCore.Ob(DeqExtend(TVmDeque(A), B));
  Result := A;
end;

{ deque_inplace_repeat }
function DeqInplaceRepeat(S: TVmObj; N: Int64): TRef;
var
  D: TVmDeque;
  Size, I, M, J: Int64;
  Item, Seq: TRef;
  B: TDequeBlock;
begin
  D := TVmDeque(S);
  Size := D.Len;
  if (Size = 0) or (N = 1) then
    Exit(S);
  if N <= 0 then
  begin
    DeqClear(D);
    Exit(S);
  end;
  if Size = 1 then
  begin
    { common case, repeating a single element }
    Item := D.LeftBlock.Data[D.LeftIndex];
    if (D.MaxLen >= 0) and (N > D.MaxLen) then
      N := D.MaxLen;
    Inc(D.State);
    I := 0;
    while I < N - 1 do
    begin
      if D.RightIndex = BlockLen - 1 then
      begin
        B := NewBlock;
        B.LeftLink := D.RightBlock;
        D.RightBlock.RightLink := B;
        D.RightBlock := B;
        D.RightIndex := -1;
      end;
      M := N - 1 - I;
      if M > BlockLen - 1 - D.RightIndex then
        M := BlockLen - 1 - D.RightIndex;
      Inc(I, M);
      J := M;
      while J > 0 do
      begin
        Inc(D.RightIndex);
        D.RightBlock.Data[D.RightIndex] := Item;
        Dec(J);
      end;
    end;
    Inc(D.Len, I);
    Exit(S);
  end;
  if Size > High(Int64) div N then
    raise VmCore.ErrOf(VmCore.exMemoryError, '');
  Seq := DeqList(D);
  { reduce the number of repetitions when maxlen would be exceeded }
  if (D.MaxLen >= 0) and (N * Size > D.MaxLen) then
    N := (D.MaxLen + Size - 1) div Size;
  I := 0;
  while I < N - 1 do
  begin
    VmCore.Ob(DeqExtend(D, VmCore.Ob(Seq)));
    Inc(I);
  end;
  Result := S;
end;

{ deque_repeat }
function DeqRepeat(S: TVmObj; I: Int64): TRef;
var
  ND: TRef;
begin
  ND := DeqCopyOf(S);
  Result := DeqInplaceRepeat(VmCore.Ob(ND), I);
end;

{ deque_item: I is already adjusted to the range }
function DeqItem(S: TVmObj; I: Int64): TRef;
var
  D: TVmDeque;
  B: TDequeBlock;
  N, Idx, Index: Int64;
begin
  D := TVmDeque(S);
  if (I < 0) or (I >= D.Len) then
    raise VmCore.IndexErr('deque index out of range');
  Index := I;
  if I = 0 then
  begin
    Idx := D.LeftIndex;
    B := D.LeftBlock;
  end
  else if I = D.Len - 1 then
  begin
    Idx := D.RightIndex;
    B := D.RightBlock;
  end
  else
  begin
    Idx := I + D.LeftIndex;
    N := Idx div BlockLen;
    Idx := Idx mod BlockLen;
    if Index < (D.Len shr 1) then
    begin
      B := D.LeftBlock;
      while N > 0 do
      begin
        B := B.RightLink;
        Dec(N);
      end;
    end
    else
    begin
      N := ((D.LeftIndex + D.Len - 1) div BlockLen) - N;
      B := D.RightBlock;
      while N > 0 do
      begin
        B := B.LeftLink;
        Dec(N);
      end;
    end;
  end;
  Result := B.Data[Idx];
end;

{ deque_ass_item: V = nil deletes }
procedure DeqAssItem(S: TVmObj; I: Int64; V: TVmObj);
var
  D: TVmDeque;
  B: TDequeBlock;
  N, Idx, Index, Len, HalfLen: Int64;
begin
  D := TVmDeque(S);
  Len := D.Len;
  HalfLen := (Len + 1) shr 1;
  Index := I;
  if (I < 0) or (I >= Len) then
    raise VmCore.IndexErr('deque index out of range');
  if V = nil then
  begin
    DeqDelItem(D, I);
    Exit;
  end;
  Idx := I + D.LeftIndex;
  N := Idx div BlockLen;
  Idx := Idx mod BlockLen;
  if Index <= HalfLen then
  begin
    B := D.LeftBlock;
    while N > 0 do
    begin
      B := B.RightLink;
      Dec(N);
    end;
  end
  else
  begin
    N := ((D.LeftIndex + Len - 1) div BlockLen) - N;
    B := D.RightBlock;
    while N > 0 do
    begin
      B := B.LeftLink;
      Dec(N);
    end;
  end;
  B.Data[Idx] := V;
end;

{ deque_contains }
function DeqContains(S, V: TVmObj): Boolean;
var
  D: TVmDeque;
  B: TDequeBlock;
  N, Index: Int64;
  StartState: QWord;
  Item: TRef;
begin
  D := TVmDeque(S);
  B := D.LeftBlock;
  Index := D.LeftIndex;
  N := D.Len;
  StartState := D.State;
  while True do
  begin
    Dec(N);
    if N < 0 then
      Break;
    Item := B.Data[Index];
    if VmCore.CompareBool(VmCore.Ob(Item), V, VmCore.opEq) then
    begin
      Item := nil;
      Exit(True);
    end;
    Item := nil;
    if StartState <> D.State then
      raise VmCore.RuntimeErr('deque mutated during iteration');
    Inc(Index);
    if Index = BlockLen then
    begin
      B := B.RightLink;
      Index := 0;
    end;
  end;
  Result := False;
end;

function DeqAppend(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDeque;
begin
  CheckOneArg('deque.append', A);
  D := TVmDeque(S);
  DeqAppendInternal(D, A.Arg(0), D.MaxLen);
  Result := VmCore.None;
end;

function DeqAppendLeft(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDeque;
begin
  CheckOneArg('deque.appendleft', A);
  D := TVmDeque(S);
  DeqAppendLeftInternal(D, A.Arg(0), D.MaxLen);
  Result := VmCore.None;
end;

function DeqExtendMethod(S: TVmObj; const A: TArgs): TRef;
begin
  CheckOneArg('deque.extend', A);
  Result := DeqExtend(TVmDeque(S), A.Arg(0));
end;

function DeqExtendLeftMethod(S: TVmObj; const A: TArgs): TRef;
begin
  CheckOneArg('deque.extendleft', A);
  Result := DeqExtendLeft(TVmDeque(S), A.Arg(0));
end;

function DeqPopMethod(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoArgs('deque.pop', A);
  Result := DeqPop(TVmDeque(S));
end;

function DeqPopLeftMethod(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoArgs('deque.popleft', A);
  Result := DeqPopLeft(TVmDeque(S));
end;

function DeqClearMethod(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoArgs('deque.clear', A);
  DeqClear(TVmDeque(S));
  Result := VmCore.None;
end;

{ deque_copy, without the argument check }
function DeqCopyOf(S: TVmObj): TRef;
var
  D, ND: TVmDeque;
  Keep: TRef;
  L: TRefs;
begin
  D := TVmDeque(S);
  if S.Typ = tyDeque then
  begin
    Keep := DequeNew(tyDeque, DeqNoArgs);
    ND := TVmDeque(VmCore.Ob(Keep));
    ND.MaxLen := D.MaxLen;
    if D.Len = 1 then
      DeqAppendInternal(ND, D.LeftBlock.Data[D.LeftIndex], ND.MaxLen)
    else
      VmCore.Ob(DeqExtend(ND, S));
    Result := Keep;
    Exit;
  end;
  if D.MaxLen < 0 then
    Result := VmCore.Call1(S.Typ, S)
  else
  begin
    L := nil;
    SetLength(L, 2);
    L[0] := S;
    L[1] := VmCore.NewInt(D.MaxLen);
    Result := VmCore.CallRefs(S.Typ, L);
  end;
  if not VmCore.Ob(Result).Typ.IsSub(tyDeque) then
    raise VmCore.TypeErr(Format('%s() must return a deque, not %s',
      [S.Typ.Name, VmCore.Ob(Result).Typ.Name]));
end;

function DeqCopyMethod(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoArgs('deque.copy', A);
  Result := DeqCopyOf(S);
end;

function DeqCopyCopyMethod(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoArgs('deque.__copy__', A);
  Result := DeqCopyOf(S);
end;

{ deque_count }
function DeqCount(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDeque;
  V: TVmObj;
  B: TDequeBlock;
  N, Index, Count: Int64;
  StartState: QWord;
  Item: TRef;
begin
  CheckOneArg('deque.count', A);
  D := TVmDeque(S);
  V := A.Arg(0);
  B := D.LeftBlock;
  Index := D.LeftIndex;
  N := D.Len;
  Count := 0;
  StartState := D.State;
  while True do
  begin
    Dec(N);
    if N < 0 then
      Break;
    Item := B.Data[Index];
    if VmCore.CompareBool(VmCore.Ob(Item), V, VmCore.opEq) then
      Inc(Count);
    Item := nil;
    if StartState <> D.State then
      raise VmCore.RuntimeErr('deque mutated during iteration');
    Inc(Index);
    if Index = BlockLen then
    begin
      B := B.RightLink;
      Index := 0;
    end;
  end;
  Result := VmCore.NewInt(Count);
end;

{ deque_index }
function DeqIndex(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDeque;
  V: TVmObj;
  B: TDequeBlock;
  Start, Stop, I, N, Index: Int64;
  StartState: QWord;
  Item: TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('deque.index() takes no keyword arguments');
  if A.N < 1 then
    raise VmCore.TypeErr(Format('index() takes at least 1 argument ' +
      '(%d given)', [A.N]));
  if A.N > 3 then
    raise VmCore.TypeErr(Format('index() takes at most 3 arguments ' +
      '(%d given)', [A.N]));
  D := TVmDeque(S);
  V := A.Arg(0);
  Start := 0;
  Stop := D.Len;
  if A.N >= 2 then
    Start := SliceIndex(A.Arg(1));
  if A.N >= 3 then
    Stop := SliceIndex(A.Arg(2));
  if Start < 0 then
  begin
    Inc(Start, D.Len);
    if Start < 0 then
      Start := 0;
  end;
  if Stop < 0 then
  begin
    Inc(Stop, D.Len);
    if Stop < 0 then
      Stop := 0;
  end;
  if Stop > D.Len then
    Stop := D.Len;
  if Start > Stop then
    Start := Stop;
  B := D.LeftBlock;
  Index := D.LeftIndex;
  StartState := D.State;
  I := 0;
  while I < Start - BlockLen do
  begin
    B := B.RightLink;
    Inc(I, BlockLen);
  end;
  while I < Start do
  begin
    Inc(Index);
    if Index = BlockLen then
    begin
      B := B.RightLink;
      Index := 0;
    end;
    Inc(I);
  end;
  N := Stop - I;
  while True do
  begin
    Dec(N);
    if N < 0 then
      Break;
    Item := B.Data[Index];
    if VmCore.CompareBool(VmCore.Ob(Item), V, VmCore.opEq) then
      Exit(VmCore.NewInt(Stop - N - 1));
    Item := nil;
    if StartState <> D.State then
      raise VmCore.RuntimeErr('deque mutated during iteration');
    Inc(Index);
    if Index = BlockLen then
    begin
      B := B.RightLink;
      Index := 0;
    end;
  end;
  raise VmCore.ValueErr(VmCore.ReprS(V) + ' is not in deque');
end;

{ deque_insert }
function DeqInsert(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDeque;
  Index, N: Int64;
  Value: TVmObj;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('deque.insert() takes no keyword arguments');
  if A.N <> 2 then
    raise VmCore.TypeErr(Format('insert() takes exactly 2 arguments ' +
      '(%d given)', [A.N]));
  D := TVmDeque(S);
  Index := ASSize(A.Arg(0));
  Value := A.Arg(1);
  N := D.Len;
  if D.MaxLen = D.Len then
    raise VmCore.IndexErr('deque already at its maximum size');
  if Index >= N then
  begin
    DeqAppendInternal(D, Value, D.MaxLen);
    Exit(VmCore.None);
  end;
  if (Index <= -N) or (Index = 0) then
  begin
    DeqAppendLeftInternal(D, Value, D.MaxLen);
    Exit(VmCore.None);
  end;
  DeqRotate(D, -Index);
  if Index < 0 then
    DeqAppendInternal(D, Value, D.MaxLen)
  else
    DeqAppendLeftInternal(D, Value, D.MaxLen);
  DeqRotate(D, Index);
  Result := VmCore.None;
end;

{ deque_remove }
function DeqRemove(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDeque;
  Value: TVmObj;
  B: TDequeBlock;
  I, N, Index: Int64;
  StartState: QWord;
  Item: TRef;
  Cmp, Found: Boolean;
begin
  CheckOneArg('deque.remove', A);
  D := TVmDeque(S);
  Value := A.Arg(0);
  B := D.LeftBlock;
  Index := D.LeftIndex;
  N := D.Len;
  StartState := D.State;
  Found := False;
  I := 0;
  while I < N do
  begin
    Item := B.Data[Index];
    Cmp := VmCore.CompareBool(VmCore.Ob(Item), Value, VmCore.opEq);
    Item := nil;
    if StartState <> D.State then
      raise VmCore.IndexErr('deque mutated during iteration');
    if Cmp then
    begin
      Found := True;
      Break;
    end;
    Inc(Index);
    if Index = BlockLen then
    begin
      B := B.RightLink;
      Index := 0;
    end;
    Inc(I);
  end;
  if not Found then
    raise VmCore.ValueErr(VmCore.ReprS(Value) + ' is not in deque');
  DeqDelItem(D, I);
  Result := VmCore.None;
end;

function DeqReversed(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoArgs('deque.__reversed__', A);
  Result := DeqMakeRevIter(S);
end;

{ deque_reverse: swaps the items, the blocks stay as they are }
function DeqReverse(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDeque;
  LeftBlock, RightBlock: TDequeBlock;
  LeftIndex, RightIndex, N: Int64;
  Tmp: TRef;
begin
  CheckNoArgs('deque.reverse', A);
  D := TVmDeque(S);
  LeftBlock := D.LeftBlock;
  RightBlock := D.RightBlock;
  LeftIndex := D.LeftIndex;
  RightIndex := D.RightIndex;
  N := D.Len shr 1;
  while True do
  begin
    Dec(N);
    if N < 0 then
      Break;
    Tmp := LeftBlock.Data[LeftIndex];
    LeftBlock.Data[LeftIndex] := RightBlock.Data[RightIndex];
    RightBlock.Data[RightIndex] := Tmp;
    Tmp := nil;
    Inc(LeftIndex);
    if LeftIndex = BlockLen then
    begin
      LeftBlock := LeftBlock.RightLink;
      LeftIndex := 0;
    end;
    Dec(RightIndex);
    if RightIndex < 0 then
    begin
      RightBlock := RightBlock.LeftLink;
      RightIndex := BlockLen - 1;
    end;
  end;
  Result := VmCore.None;
end;

{ deque_rotate }
function DeqRotateMethod(S: TVmObj; const A: TArgs): TRef;
var
  N: Int64;
begin
  VmCore.CheckPos('deque.rotate', A, 0, 1);
  N := 1;
  if A.N = 1 then
    N := ASSize(A.Arg(0));
  DeqRotate(TVmDeque(S), N);
  Result := VmCore.None;
end;

{ deque_sizeof: the sizes of a 64-bit CPython }
function DeqSizeof(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDeque;
  Blocks: Int64;
begin
  CheckNoArgs('deque.__sizeof__', A);
  D := TVmDeque(S);
  Blocks := (D.LeftIndex + D.Len + BlockLen - 1) div BlockLen;
  Result := VmCore.NewInt(216 + 528 * Blocks);
end;

{ deque_reduce }
function DeqReduce(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDeque;
  State, It: TRef;
  L, M: TRefs;
begin
  CheckNoArgs('deque.__reduce__', A);
  D := TVmDeque(S);
  State := GetObjState(S);
  It := VmCore.Iter(S);
  L := nil;
  SetLength(L, 4);
  L[0] := S.Typ;
  if D.MaxLen < 0 then
    L[1] := VmCore.NewTuple(nil)
  else
  begin
    M := nil;
    SetLength(M, 2);
    M[0] := VmCore.NewTuple(nil);
    M[1] := VmCore.NewInt(D.MaxLen);
    L[1] := VmCore.NewTuple(M);
  end;
  L[2] := State;
  L[3] := It;
  Result := VmCore.NewTuple(L);
end;

function DeqClassGetItem(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('deque.__class_getitem__() takes no keyword ' +
      'arguments');
  if A.N <> 1 then
    raise VmCore.TypeErr(Format('deque.__class_getitem__() takes ' +
      'exactly one argument (%d given)', [A.N]));
  Result := VmTypes.GetClassItem(S, A);
end;

{ the maxlen getset }
function DeqGetMaxLen(S: TVmObj): TRef;
var
  D: TVmDeque;
begin
  D := TVmDeque(S);
  if D.MaxLen < 0 then
    Result := VmCore.None
  else
    Result := VmCore.NewInt(D.MaxLen);
end;

{ ---- the iterators of a deque ---- }

procedure TVmDequeIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Deque);
end;

procedure TVmDequeIter.ClearRefs;
begin
  inherited ClearRefs;
  Deque := nil;
end;

{ dequeiter_next }
function DequeIterNext(S: TVmObj): TRef;
var
  It: TVmDequeIter;
  D: TVmDeque;
begin
  It := TVmDequeIter(S);
  D := TVmDeque(VmCore.Ob(It.Deque));
  if D.State <> It.State then
  begin
    It.Counter := 0;
    raise VmCore.RuntimeErr('deque mutated during iteration');
  end;
  if It.Counter = 0 then
    Exit(nil);
  Result := It.Block.Data[It.Index];
  Inc(It.Index);
  Dec(It.Counter);
  if (It.Index = BlockLen) and (It.Counter > 0) then
  begin
    It.Block := It.Block.RightLink;
    It.Index := 0;
  end;
end;

{ dequereviter_next: the counter is checked before the state }
function DequeRevIterNext(S: TVmObj): TRef;
var
  It: TVmDequeIter;
  D: TVmDeque;
begin
  It := TVmDequeIter(S);
  D := TVmDeque(VmCore.Ob(It.Deque));
  if It.Counter = 0 then
    Exit(nil);
  if D.State <> It.State then
  begin
    It.Counter := 0;
    raise VmCore.RuntimeErr('deque mutated during iteration');
  end;
  Result := It.Block.Data[It.Index];
  Dec(It.Index);
  Dec(It.Counter);
  if (It.Index < 0) and (It.Counter > 0) then
  begin
    It.Block := It.Block.LeftLink;
    It.Index := BlockLen - 1;
  end;
end;

{ dequeiter_new and dequereviter_new: the keywords are ignored, as in C }
function DequeIterNew(T: TVmType; const A: TArgs): TRef;
var
  D: TVmObj;
  Index, I: Int64;
  It, Item: TRef;
begin
  if A.N < 1 then
    raise VmCore.TypeErr(Format('function takes at least 1 argument ' +
      '(%d given)', [A.N]));
  if A.N > 2 then
    raise VmCore.TypeErr(Format('function takes at most 2 arguments ' +
      '(%d given)', [A.N]));
  D := A.Arg(0);
  if not D.Typ.IsSub(tyDeque) then
    raise VmCore.TypeErr(Format('argument 1 must be collections.deque, ' +
      'not %s', [D.Typ.Name]));
  Index := 0;
  if A.N > 1 then
    Index := ASSize(A.Arg(1));
  if T = tyDequeIter then
    It := DeqMakeIter(D)
  else
    It := DeqMakeRevIter(D);
  I := 0;
  while I < Index do
  begin
    if T = tyDequeIter then
      Item := DequeIterNext(VmCore.Ob(It))
    else
      Item := DequeRevIterNext(VmCore.Ob(It));
    if Item = nil then
      Break;
    Item := nil;
    Inc(I);
  end;
  Result := It;
end;

{ dequeiter_len }
function DequeIterLen(S: TVmObj; const A: TArgs): TRef;
var
  Name: string;
begin
  Name := VmCore.TypeQualName(S.Typ) + '.__length_hint__';
  CheckNoArgs(Name, A);
  Result := VmCore.NewInt(TVmDequeIter(S).Counter);
end;

{ dequeiter_reduce }
function DequeIterReduce(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmDequeIter;
  D: TVmDeque;
  Name: string;
  L, M: TRefs;
begin
  Name := VmCore.TypeQualName(S.Typ) + '.__reduce__';
  CheckNoArgs(Name, A);
  It := TVmDequeIter(S);
  D := TVmDeque(VmCore.Ob(It.Deque));
  M := nil;
  SetLength(M, 2);
  M[0] := It.Deque;
  M[1] := VmCore.NewInt(D.Len - It.Counter);
  L := nil;
  SetLength(L, 2);
  L[0] := S.Typ;
  L[1] := VmCore.NewTuple(M);
  Result := VmCore.NewTuple(L);
end;

{ ==== OrderedDict: Objects/odictobject.c ==== }

const
  { the _odict_ITER_* bits of the kind of an odict iterator }
  IterReversed = 1;
  IterKeys = 2;
  IterValues = 4;
  IterItems = IterKeys or IterValues;

function ODictIterNew(OD: TVmODict; Kind: Integer): TRef; forward;
function ODictUpdate(S: TVmObj; const A: TArgs): TRef; forward;

{ PyDict_Items: a list of (key, value) tuples }
function DictItemsList(D: TVmDict): TRef;
var
  L: TVmList;
  Pos: Integer;
  K, V: TVmObj;
begin
  Result := VmCore.NewList;
  L := VmCore.ListOfRef(Result);
  Pos := 0;
  while D.Next(Pos, K, V) do
    L.Append(VmCore.Ob(VmCore.Tuple2(K, V)));
end;

{ _odict_add_head }
procedure ODictAddHead(OD: TVmODict; Node: TOdictNode);
begin
  Node.Prev := nil;
  Node.Next := OD.First;
  if OD.First = nil then
    OD.Last := Node
  else
    OD.First.Prev := Node;
  OD.First := Node;
  Inc(OD.State);
end;

{ _odict_add_tail }
procedure ODictAddTail(OD: TVmODict; Node: TOdictNode);
begin
  Node.Prev := OD.Last;
  Node.Next := nil;
  if OD.Last = nil then
    OD.First := Node
  else
    OD.Last.Next := Node;
  OD.Last := Node;
  Inc(OD.State);
end;

{ _odict_remove_node: unlinks the node, without freeing it }
procedure ODictUnlink(OD: TVmODict; Node: TOdictNode);
begin
  if OD.First = Node then
    OD.First := Node.Next
  else if Node.Prev <> nil then
    Node.Prev.Next := Node.Next;
  if OD.Last = Node then
    OD.Last := Node.Prev
  else if Node.Next <> nil then
    Node.Next.Prev := Node.Prev;
  Node.Prev := nil;
  Node.Next := nil;
  Inc(OD.State);
end;

{ _odict_remove_node and _odictnode_DEALLOC }
procedure ODictRemoveNode(OD: TVmODict; Node: TOdictNode);
begin
  ODictUnlink(OD, Node);
  Node.Free;
end;

{ _odict_clear_nodes }
procedure ODictClearNodes(OD: TVmODict);
var
  Node, Next: TOdictNode;
begin
  Node := OD.First;
  OD.First := nil;
  OD.Last := nil;
  while Node <> nil do
  begin
    Next := Node.Next;
    Node.Free;
    Node := Next;
  end;
  Inc(OD.State);
end;

{ _odict_add_new_node, without the fast node table }
procedure ODictAddNode(OD: TVmODict; Key: TVmObj; H: Int64);
var
  Node: TOdictNode;
begin
  Node := TOdictNode.Create;
  Node.Key := Key;
  Node.Hash := H;
  ODictAddTail(OD, Node);
end;

{ _odict_find_node_hash: the list is walked; nodes with another hash
  are skipped, as the hash table of C would skip them }
function ODictFindNodeH(OD: TVmODict; Key: TVmObj; H: Int64): TOdictNode;
var
  Node: TOdictNode;
begin
  Node := OD.First;
  while Node <> nil do
  begin
    if Node.Hash = H then
      if VmCore.CompareBool(VmCore.Ob(Node.Key), Key, VmCore.opEq) then
        Exit(Node);
    Node := Node.Next;
  end;
  Result := nil;
end;

{ _odict_find_node: the empty check comes before the hash, as in C }
function ODictFindNode(OD: TVmODict; Key: TVmObj): TOdictNode;
var
  H: Int64;
begin
  if OD.First = nil then
    Exit(nil);
  H := VmCore.HashOf(Key);
  Result := ODictFindNodeH(OD, Key, H);
end;

{ _PyODict_SetItem_KnownHash }
procedure ODictSetItemH(OD: TVmODict; Key, Value: TVmObj; H: Int64);
var
  Existed: Boolean;
begin
  Existed := TVmDict(OD).GetH(Key, H) <> nil;
  TVmDict(OD).PutH(Key, Value, H);
  if not Existed then
    ODictAddNode(OD, Key, H);
end;

{ PyODict_SetItem }
procedure ODictSetItem(OD: TVmODict; Key, Value: TVmObj);
begin
  ODictSetItemH(OD, Key, Value, VmCore.HashOf(Key));
end;

{ PyODict_DelItem }
procedure ODictDelItem(OD: TVmODict; Key: TVmObj);
var
  H: Int64;
  Node: TOdictNode;
begin
  H := VmCore.HashOf(Key);
  Node := ODictFindNodeH(OD, Key, H);
  if Node <> nil then
    ODictRemoveNode(OD, Node);
  if not TVmDict(OD).DelH(Key, H) then
    raise VmCore.KeyErr(Key);
end;

{ odict_mp_ass_sub }
procedure ODictAssSub(S, K, V: TVmObj);
begin
  if V = nil then
    ODictDelItem(TVmODict(S), K)
  else
    ODictSetItem(TVmODict(S), K, V);
end;

{ _odict_keys_equal }
function ODictKeysEqual(A, B: TVmODict): Boolean;
var
  NodeA, NodeB: TOdictNode;
  StateA, StateB: QWord;
  KA, KB: TRef;
begin
  StateA := A.State;
  StateB := B.State;
  NodeA := A.First;
  NodeB := B.First;
  while True do
  begin
    if (NodeA = nil) and (NodeB = nil) then
      Exit(True);
    if (NodeA = nil) or (NodeB = nil) then
      Exit(False);
    KA := NodeA.Key;
    KB := NodeB.Key;
    if not VmCore.CompareBool(VmCore.Ob(KA), VmCore.Ob(KB),
      VmCore.opEq) then
    begin
      KA := nil;
      KB := nil;
      { the state check comes before the unequal return, as in C }
      if (A.State <> StateA) or (B.State <> StateB) then
        raise VmCore.RuntimeErr('OrderedDict mutated during iteration');
      Exit(False);
    end;
    KA := nil;
    KB := nil;
    if (A.State <> StateA) or (B.State <> StateB) then
      raise VmCore.RuntimeErr('OrderedDict mutated during iteration');
    NodeA := NodeA.Next;
    NodeB := NodeB.Next;
  end;
end;

{ odict_richcompare }
function ODictRich(A, B: TVmObj; Op: Integer): TRef;
var
  Cmp: TRef;
  Eq: Boolean;
begin
  if not (A.Typ.IsSub(tyODict) and VmCore.IsDict(B)) then
    Exit(VmCore.NotImpl);
  if (Op <> VmCore.opEq) and (Op <> VmCore.opNe) then
    Exit(VmCore.NotImpl);
  Cmp := TRichFn(VmCore.tyDict.S[sRich])(A, B, Op);
  if not B.Typ.IsSub(tyODict) then
    Exit(Cmp);
  if (Op = VmCore.opEq) and (VmCore.Ob(Cmp) = VmCore.FalseO) then
    Exit(Cmp);
  if (Op = VmCore.opNe) and (VmCore.Ob(Cmp) = VmCore.TrueO) then
    Exit(Cmp);
  Cmp := nil;
  { compare the order of the keys }
  Eq := ODictKeysEqual(TVmODict(A), TVmODict(B));
  if Eq = (Op = VmCore.opEq) then
    Result := VmCore.TrueO
  else
    Result := VmCore.FalseO;
end;

{ odict_repr }
function ODictRepr(S: TVmObj): TRef;
var
  OD: TVmODict;
  DCopy, Keys, It, Key, V: TRef;
  D: TVmDict;
begin
  OD := TVmODict(S);
  if OD.Count = 0 then
    Exit(VmCore.NewStr(VmCore.TypeQualName(S.Typ) + '()'));
  if not VmCore.ReprEnter(S) then
    Exit(VmCore.NewStr('...'));
  try
    { PyDict_Copy of an OrderedDict goes the generic way, through
      keys() and __getitem__, because the type overrides tp_iter; the
      copy is therefore in the order of the linked list }
    DCopy := VmCore.NewDict;
    D := VmCore.DictOf(DCopy);
    Keys := VmCore.CallMethod(S, 'keys', []);
    It := VmCore.Iter(VmCore.Ob(Keys));
    while True do
    begin
      Key := VmCore.IterNext(VmCore.Ob(It));
      if Key = nil then
        Break;
      V := VmCore.GetItem(S, VmCore.Ob(Key));
      D.Put(VmCore.Ob(Key), VmCore.Ob(V));
      V := nil;
      Key := nil;
    end;
    Result := VmCore.NewStr(VmCore.TypeQualName(S.Typ) + '(' +
      VmCore.ReprS(VmCore.Ob(DCopy)) + ')');
  finally
    VmCore.ReprLeave(S);
  end;
end;

{ odict_iter }
function ODictIter(S: TVmObj): TRef;
begin
  Result := ODictIterNew(TVmODict(S), IterKeys);
end;

{ odict_init }
procedure ODictInit(S: TVmObj; const A: TArgs);
begin
  if A.N > 1 then
    raise VmCore.TypeErr(Format('expected at most 1 arguments, got %d',
      [A.N]));
  { __init__() triggering update() is just the way things are }
  VmCore.Ob(ODictUpdate(S, A));
end;

{ mutablemapping_add_pairs }
procedure ODictAddPairs(Self, Pairs: TVmObj);
var
  It, Pair, PIt, Key, Value, Unexpected: TRef;
begin
  It := VmCore.Iter(Pairs);
  while True do
  begin
    Pair := NextOrNil(VmCore.Ob(It));
    if Pair = nil then
      Break;
    PIt := VmCore.Iter(VmCore.Ob(Pair));
    Key := NextOrNil(VmCore.Ob(PIt));
    if Key = nil then
      raise VmCore.ValueErr('need more than 0 values to unpack');
    Value := NextOrNil(VmCore.Ob(PIt));
    if Value = nil then
      raise VmCore.ValueErr('need more than 1 value to unpack');
    Unexpected := NextOrNil(VmCore.Ob(PIt));
    if Unexpected <> nil then
      raise VmCore.ValueErr('too many values to unpack (expected 2)');
    VmCore.SetItem(Self, VmCore.Ob(Key), VmCore.Ob(Value));
    Unexpected := nil;
    Value := nil;
    Key := nil;
    Pair := nil;
    PIt := nil;
  end;
end;

{ mutablemapping_update_arg }
procedure ODictUpdateArg(Self, Arg: TVmObj);
var
  Func, Keys, It, Key, Value, Items: TRef;
begin
  if Arg.Typ = VmCore.tyDict then
  begin
    Items := DictItemsList(TVmDict(Arg));
    ODictAddPairs(Self, VmCore.Ob(Items));
    Exit;
  end;
  Func := VmCore.TryAttrS(Arg, 'keys');
  if Func <> nil then
  begin
    Keys := VmCore.Call0(VmCore.Ob(Func));
    It := VmCore.Iter(VmCore.Ob(Keys));
    while True do
    begin
      Key := NextOrNil(VmCore.Ob(It));
      if Key = nil then
        Break;
      Value := VmCore.GetItem(Arg, VmCore.Ob(Key));
      VmCore.SetItem(Self, VmCore.Ob(Key), VmCore.Ob(Value));
      Value := nil;
      Key := nil;
    end;
    Exit;
  end;
  Func := VmCore.TryAttrS(Arg, 'items');
  if Func <> nil then
  begin
    Items := VmCore.Call0(VmCore.Ob(Func));
    ODictAddPairs(Self, VmCore.Ob(Items));
    Exit;
  end;
  ODictAddPairs(Self, Arg);
end;

{ mutablemapping_update, which is odict_update }
function ODictUpdate(S: TVmObj; const A: TArgs): TRef;
var
  Kw: TRef;
begin
  if A.N > 1 then
    raise VmCore.TypeErr(Format('update() takes at most 1 positional ' +
      'argument (%d given)', [A.N]));
  if A.N = 1 then
    ODictUpdateArg(S, A.Arg(0));
  if A.NKw > 0 then
  begin
    Kw := KwDict(A);
    ODictUpdateArg(S, VmCore.Ob(Kw));
  end;
  Result := VmCore.None;
end;

{ odict_or }
function ODictOr(A, B: TVmObj): TRef;
var
  Typ: TVmType;
  Other: TVmObj;
  New: TRef;
begin
  if A.Typ.IsSub(tyODict) then
  begin
    Typ := A.Typ;
    Other := B;
  end
  else
  begin
    Typ := B.Typ;
    Other := A;
  end;
  if not VmCore.IsDict(Other) then
    Exit(VmCore.NotImpl);
  New := VmCore.Call1(Typ, A);
  ODictUpdateArg(VmCore.Ob(New), B);
  Result := New;
end;

{ odict_inplace_or }
function ODictInplaceOr(A, B: TVmObj): TRef;
begin
  ODictUpdateArg(A, B);
  Result := A;
end;

{ OrderedDict.fromkeys, without the fast paths, which need an exact
  dict }
function ODictFromKeys(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  D, It, Key: TRef;
  Value: TVmObj;
begin
  P := VmCore.ParseKw('fromkeys', A, ['iterable', 'value'], 1);
  if P[1] = nil then
    Value := VmCore.NoneO
  else
    Value := P[1];
  D := VmCore.Call0(S);
  It := VmCore.Iter(P[0]);
  while True do
  begin
    Key := VmCore.IterNext(VmCore.Ob(It));
    if Key = nil then
      Break;
    VmCore.SetItem(VmCore.Ob(D), VmCore.Ob(Key), Value);
    Key := nil;
  end;
  Result := D;
end;

{ odict_sizeof: the dict part through the __sizeof__ of dict, plus the
  extra fields of PyODictObject, the fast nodes and the nodes }
function ODictSizeof(S: TVmObj; const A: TArgs): TRef;
var
  OD: TVmODict;
  R: TRef;
  Base, Size: Int64;
begin
  CheckNoArgs('OrderedDict.__sizeof__', A);
  OD := TVmODict(S);
  R := VmCore.CallFound(VmCore.TypeLookupS(VmCore.tyDict, '__sizeof__'),
    S, []);
  Base := VmCore.IntVal(VmCore.Ob(R));
  Size := 8;
  while (Size * 2 div 3) < OD.Count do
    Size := Size * 2;
  if OD.Count = 0 then
    Size := 0;
  Result := VmCore.NewInt(Base + 64 + 8 * Size + 32 * OD.Count);
end;

{ odict_reduce }
function ODictReduce(S: TVmObj; const A: TArgs): TRef;
var
  State, Items, It: TRef;
  L: TRefs;
begin
  CheckNoArgs('OrderedDict.__reduce__', A);
  State := GetObjState(S);
  Items := VmCore.CallMethod(S, 'items', []);
  It := VmCore.Iter(VmCore.Ob(Items));
  L := nil;
  SetLength(L, 5);
  L[0] := S.Typ;
  L[1] := VmCore.NewTuple(nil);
  L[2] := State;
  L[3] := VmCore.NoneO;
  L[4] := It;
  Result := VmCore.NewTuple(L);
end;

{ OrderedDict.setdefault }
function ODictSetDefault(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  OD: TVmODict;
  Key, Default, V: TVmObj;
begin
  P := VmCore.ParseKw('setdefault', A, ['key', 'default'], 1);
  Key := P[0];
  if P[1] = nil then
    Default := VmCore.NoneO
  else
    Default := P[1];
  OD := TVmODict(S);
  if S.Typ = tyODict then
  begin
    V := TVmDict(OD).Get(Key);
    if V = nil then
    begin
      ODictSetItem(OD, Key, Default);
      Exit(Default);
    end;
    Exit(V);
  end;
  { a subclass }
  if VmCore.Contains(S, Key) then
    Exit(VmCore.GetItem(S, Key));
  VmCore.SetItem(S, Key, Default);
  Result := Default;
end;

{ _odict_popkey_hash }
function ODictPopKeyH(S: TVmObj; Key: TVmObj; H: Int64;
  Default: TVmObj): TRef;
var
  OD: TVmODict;
  Node: TOdictNode;
  Pin: TRef;
begin
  OD := TVmODict(S);
  Node := ODictFindNodeH(OD, Key, H);
  if Node <> nil then
  begin
    { pop the node first, then delete the value from the dict }
    ODictRemoveNode(OD, Node);
    Pin := TVmDict(OD).GetH(Key, H);
    if Pin <> nil then
    begin
      TVmDict(OD).DelH(Key, H);
      Result := Pin;
      Exit;
    end;
    { the dict lookup failed: _PyDict_Pop_KnownHash applies failobj }
    if Default <> nil then
      Exit(Default);
    raise VmCore.ErrVal(VmCore.exKeyError, Key);
  end;
  if Default <> nil then
    Exit(Default);
  raise VmCore.ErrVal(VmCore.exKeyError, Key);
end;

{ OrderedDict.pop }
function ODictPop(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
begin
  P := VmCore.ParseKw('pop', A, ['key', 'default'], 1);
  Result := ODictPopKeyH(S, P[0], VmCore.HashOf(P[0]), P[1]);
end;

{ OrderedDict.popitem }
function ODictPopItem(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  OD: TVmODict;
  Last: Boolean;
  Node: TOdictNode;
  Key, Value: TRef;
begin
  P := VmCore.ParseKw('popitem', A, ['last'], 0);
  if P[0] = nil then
    Last := True
  else
    Last := VmCore.Truth(P[0]);
  OD := TVmODict(S);
  if OD.First = nil then
    raise VmCore.ErrOf(VmCore.exKeyError, 'dictionary is empty');
  if Last then
    Node := OD.Last
  else
    Node := OD.First;
  Key := Node.Key;
  Value := ODictPopKeyH(S, VmCore.Ob(Key), Node.Hash, nil);
  Result := VmCore.Tuple2(VmCore.Ob(Key), VmCore.Ob(Value));
end;

{ the keys, values and items views }
function ODictKeysM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoArgs('OrderedDict.keys', A);
  Result := VmSeq.DictView(S, tyODictKeys);
end;

function ODictValuesM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoArgs('OrderedDict.values', A);
  Result := VmSeq.DictView(S, tyODictValues);
end;

function ODictItemsM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoArgs('OrderedDict.items', A);
  Result := VmSeq.DictView(S, tyODictItems);
end;

{ odict_clear }
function ODictClear(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoArgs('OrderedDict.clear', A);
  TVmDict(S).Clear;
  ODictClearNodes(TVmODict(S));
  Result := VmCore.None;
end;

{ odict_copy }
function ODictCopy(S: TVmObj; const A: TArgs): TRef;
var
  OD: TVmODict;
  Copy: TRef;
  Node: TOdictNode;
  V: TVmObj;
  Pin: TRef;
begin
  CheckNoArgs('OrderedDict.copy', A);
  OD := TVmODict(S);
  if S.Typ = tyODict then
    { PyODict_New: the tp_new of dict, without __init__ }
    Copy := TNewFn(VmCore.tyDict.S[sNew])(tyODict, DeqNoArgs)
  else
    Copy := VmCore.Call0(S.Typ);
  Node := OD.First;
  while Node <> nil do
  begin
    if S.Typ = tyODict then
    begin
      V := TVmDict(OD).GetH(VmCore.Ob(Node.Key), Node.Hash);
      if V = nil then
        raise VmCore.ErrVal(VmCore.exKeyError, VmCore.Ob(Node.Key));
      ODictSetItemH(TVmODict(VmCore.Ob(Copy)), VmCore.Ob(Node.Key), V,
        Node.Hash);
    end
    else
    begin
      Pin := VmCore.GetItem(S, VmCore.Ob(Node.Key));
      VmCore.SetItem(VmCore.Ob(Copy), VmCore.Ob(Node.Key),
        VmCore.Ob(Pin));
      Pin := nil;
    end;
    Node := Node.Next;
  end;
  Result := Copy;
end;

{ odict_reversed }
function ODictReversedM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoArgs('OrderedDict.__reversed__', A);
  Result := ODictIterNew(TVmODict(S), IterKeys or IterReversed);
end;

{ OrderedDict.move_to_end }
function ODictMoveToEnd(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  OD: TVmODict;
  Key: TVmObj;
  Last: Boolean;
  Node: TOdictNode;
begin
  P := VmCore.ParseKw('move_to_end', A, ['key', 'last'], 1);
  Key := P[0];
  if P[1] = nil then
    Last := True
  else
    Last := VmCore.Truth(P[1]);
  OD := TVmODict(S);
  if OD.First = nil then
    raise VmCore.ErrVal(VmCore.exKeyError, Key);
  if Last then
    Node := OD.Last
  else
    Node := OD.First;
  if Key <> VmCore.Ob(Node.Key) then
  begin
    Node := ODictFindNode(OD, Key);
    if Node = nil then
      raise VmCore.ErrVal(VmCore.exKeyError, Key);
    if Last then
    begin
      { only move if not already the last one }
      if Node <> OD.Last then
      begin
        ODictUnlink(OD, Node);
        ODictAddTail(OD, Node);
      end;
    end
    else
    begin
      { only move if not already the first one }
      if Node <> OD.First then
      begin
        ODictUnlink(OD, Node);
        ODictAddHead(OD, Node);
      end;
    end;
  end;
  Result := VmCore.None;
end;

{ ---- the odict iterator ---- }

procedure TVmODictIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, ODict);
  VmCore.PyVisit(V, Current);
  VmCore.PyVisit(V, Result);
end;

procedure TVmODictIter.ClearRefs;
begin
  inherited ClearRefs;
  ODict := nil;
  Current := nil;
  Result := nil;
end;

{ odictiter_new }
function ODictIterNew(OD: TVmODict; Kind: Integer): TRef;
var
  DI: TVmODictIter;
  Node: TOdictNode;
begin
  DI := TVmODictIter.Create(tyODictIter);
  Result := DI;
  if (Kind and IterItems) = IterItems then
    DI.Result := VmCore.Tuple2(VmCore.NoneO, VmCore.NoneO)
  else
    DI.Result := nil;
  DI.Kind := Kind;
  if (Kind and IterReversed) <> 0 then
    Node := OD.Last
  else
    Node := OD.First;
  if Node <> nil then
    DI.Current := Node.Key
  else
    DI.Current := nil;
  DI.Size := OD.Count;
  DI.State := OD.State;
  DI.ODict := OD;
  DI.Track;
end;

{ odictiter_nextkey: the key of the current node, with its reference
  moved to the result }
function ODictIterNextKey(DI: TVmODictIter): TRef;
var
  OD: TVmODict;
  Node: TOdictNode;
  Key: TRef;
begin
  Result := nil;
  if DI.ODict = nil then
    Exit;
  if DI.Current = nil then
  begin
    DI.ODict := nil;
    Exit;
  end;
  OD := TVmODict(VmCore.Ob(DI.ODict));
  if OD.State <> DI.State then
  begin
    DI.ODict := nil;
    raise VmCore.RuntimeErr('OrderedDict mutated during iteration');
  end;
  if DI.Size <> OD.Count then
  begin
    DI.Size := -1; { make this state sticky }
    raise VmCore.RuntimeErr('OrderedDict changed size during iteration');
  end;
  { find the node of the current key; on an error the current key is
    cleared, as in C }
  try
    Node := ODictFindNode(OD, VmCore.Ob(DI.Current));
  except
    DI.Current := nil;
    raise;
  end;
  if Node = nil then
  begin
    { must have been deleted }
    Key := DI.Current;
    DI.Current := nil;
    raise VmCore.ErrVal(VmCore.exKeyError, VmCore.Ob(Key));
  end;
  Key := DI.Current;
  { advance to the next key }
  if (DI.Kind and IterReversed) <> 0 then
    Node := Node.Prev
  else
    Node := Node.Next;
  if Node = nil then
    DI.Current := nil
  else
    DI.Current := Node.Key;
  Result := Key;
end;

{ odictiter_iternext }
function ODictIterNext(S: TVmObj): TRef;
var
  DI: TVmODictIter;
  OD: TVmODict;
  Key, R: TRef;
  V: TVmObj;
  T: TVmTuple;
begin
  DI := TVmODictIter(S);
  Key := ODictIterNextKey(DI);
  if Key = nil then
    Exit(nil);
  if (DI.Kind and IterValues) = 0 then
    Exit(Key);
  OD := TVmODict(VmCore.Ob(DI.ODict));
  { the value of the key; on any failure both the current key and the
    odict are cleared, as the done label of C does }
  try
    V := TVmDict(OD).Get(VmCore.Ob(Key));
  except
    DI.Current := nil;
    DI.ODict := nil;
    raise;
  end;
  if V = nil then
  begin
    R := Key;
    Key := nil;
    DI.Current := nil;
    DI.ODict := nil;
    raise VmCore.ErrVal(VmCore.exKeyError, VmCore.Ob(R));
  end;
  if (DI.Kind and IterKeys) = 0 then
  begin
    { the values case }
    Key := nil;
    Result := V;
    Exit;
  end;
  { the items case: reuse the result tuple when only we hold it }
  if (DI.Result <> nil) and (VmCore.Ob(DI.Result).RefCount = 1) then
  begin
    R := DI.Result;
    T := TVmTuple(VmCore.Ob(R));
    T.A[0] := Key;
    T.A[1] := V;
    Result := R;
    Exit;
  end;
  Result := VmCore.Tuple2(VmCore.Ob(Key), V);
end;

{ odictiter_reduce }
function ODictIterReduce(S: TVmObj; const A: TArgs): TRef;
var
  DI, Tmp: TVmODictIter;
  TmpR, List, X, It: TRef;
  L, M: TRefs;
  Lst: TVmList;
begin
  CheckNoArgs('odict_iterator.__reduce__', A);
  DI := TVmODictIter(S);
  { copy the iterator state into a temporary iterator }
  TmpR := TVmODictIter.Create(tyODictIter);
  Tmp := TVmODictIter(VmCore.Ob(TmpR));
  Tmp.Kind := DI.Kind;
  Tmp.ODict := DI.ODict;
  Tmp.Size := DI.Size;
  Tmp.State := DI.State;
  Tmp.Current := DI.Current;
  { C borrows di_result; holding a real reference has the same
    effect: the shared tuple is not reused while we hold it }
  Tmp.Result := DI.Result;
  try
    { iterate the temporary into a list }
    List := VmCore.NewList;
    Lst := VmCore.ListOfRef(List);
    while True do
    begin
      X := ODictIterNext(VmCore.Ob(Tmp));
      if X = nil then
        Break;
      Lst.Append(VmCore.Ob(X));
      X := nil;
    end;
  finally
    Tmp.Result := nil;
  end;
  It := VmCore.GetAttrS(VmCore.Ob(VmCore.ImportModule('builtins')),
    'iter');
  M := nil;
  SetLength(M, 1);
  M[0] := List;
  L := nil;
  SetLength(L, 2);
  L[0] := It;
  L[1] := VmCore.NewTuple(M);
  Result := VmCore.NewTuple(L);
end;

{ all_contained_in: every item of A is in B }
function ODictAllIn(A, B: TVmObj): Boolean;
var
  It, X: TRef;
begin
  It := VmCore.Iter(A);
  while True do
  begin
    X := VmCore.IterNext(VmCore.Ob(It));
    if X = nil then
      Break;
    if not VmCore.Contains(B, VmCore.Ob(X)) then
    begin
      X := nil;
      Exit(False);
    end;
    X := nil;
  end;
  Result := True;
end;

{ dictview_richcompare. The version of VmSeq checks the type of the
  other side exactly, but C checks it with PyObject_TypeCheck, so the
  odict view types must be accepted here as well }
function ODictViewRich(A, B: TVmObj; Op: Integer): TRef;
var
  LenA, LenB: Int64;
  Ok: Boolean;
begin
  if not (B is TVmSet) and not B.Typ.IsSub(VmSeq.tyDictKeys) and
    not B.Typ.IsSub(VmSeq.tyDictItems) then
    Exit(VmCore.NotImpl);
  LenA := VmCore.LenOf(A);
  LenB := VmCore.LenOf(B);
  Ok := False;
  case Op of
    opEq:
      if LenA = LenB then
        Ok := ODictAllIn(A, B);
    opNe:
      begin
        if LenA = LenB then
          Ok := ODictAllIn(A, B);
        Ok := not Ok;
      end;
    opLt:
      if LenA < LenB then
        Ok := ODictAllIn(A, B);
    opLe:
      if LenA <= LenB then
        Ok := ODictAllIn(A, B);
    opGt:
      if LenA > LenB then
        Ok := ODictAllIn(B, A);
    opGe:
      if LenA >= LenB then
        Ok := ODictAllIn(B, A);
  end;
  if Ok then
    Result := VmCore.TrueO
  else
    Result := VmCore.FalseO;
end;

{ the iterators of the views }
function ODictKeysViewIter(S: TVmObj): TRef;
var
  DV: TVmDictView;
begin
  DV := TVmDictView(S);
  if DV.Dict = nil then
    Exit(VmCore.None);
  Result := ODictIterNew(TVmODict(VmCore.Ob(DV.Dict)), IterKeys);
end;

function ODictValuesViewIter(S: TVmObj): TRef;
var
  DV: TVmDictView;
begin
  DV := TVmDictView(S);
  if DV.Dict = nil then
    Exit(VmCore.None);
  Result := ODictIterNew(TVmODict(VmCore.Ob(DV.Dict)), IterValues);
end;

function ODictItemsViewIter(S: TVmObj): TRef;
var
  DV: TVmDictView;
begin
  DV := TVmDictView(S);
  if DV.Dict = nil then
    Exit(VmCore.None);
  Result := ODictIterNew(TVmODict(VmCore.Ob(DV.Dict)), IterItems);
end;

{ the __reversed__ of the views }
function ODictViewReversed(S: TVmObj; const A: TArgs; Kind: Integer):
  TRef;
var
  DV: TVmDictView;
begin
  CheckNoArgs(VmCore.TypeQualName(S.Typ) + '.__reversed__', A);
  DV := TVmDictView(S);
  if DV.Dict = nil then
    Exit(VmCore.None);
  Result := ODictIterNew(TVmODict(VmCore.Ob(DV.Dict)),
    Kind or IterReversed);
end;

function ODictKeysReversedM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ODictViewReversed(S, A, IterKeys);
end;

function ODictValuesReversedM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ODictViewReversed(S, A, IterValues);
end;

function ODictItemsReversedM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ODictViewReversed(S, A, IterItems);
end;

{ ---- the OrderedDict object ---- }

destructor TVmODict.Destroy;
begin
  ODictClearNodes(Self);
  inherited Destroy;
end;

procedure TVmODict.Traverse(V: TVisit);
var
  Node: TOdictNode;
begin
  inherited Traverse(V);
  Node := First;
  while Node <> nil do
  begin
    VmCore.PyVisit(V, Node.Key);
    Node := Node.Next;
  end;
end;

procedure TVmODict.ClearRefs;
begin
  inherited ClearRefs;
  ODictClearNodes(Self);
end;

{ ---- defaultdict ---- }

{ new_defdict: type(dd)(factory or None, arg) }
function NewDefDict(DD: TVmDefDict; Arg: TVmObj): TRef;
var
  L: TRefs;
begin
  L := nil;
  SetLength(L, 2);
  if DD.DefaultFactory = nil then
    L[0] := VmCore.NoneO
  else
    L[0] := DD.DefaultFactory;
  L[1] := Arg;
  Result := VmCore.CallRefs(DD.Typ, L);
end;

{ defdict_init }
procedure DefDictInit(S: TVmObj; const A: TArgs);
var
  DD: TVmDefDict;
  NewDefault: TVmObj;
  Old: TRef;
  InitArgs: TArgs;
begin
  DD := TVmDefDict(S);
  NewDefault := nil;
  if A.N > 0 then
  begin
    NewDefault := A.Arg(0);
    if not VmCore.Callable(NewDefault) and
      (NewDefault <> VmCore.NoneO) then
      raise VmCore.TypeErr('first argument must be callable or None');
    InitArgs := A.Skip(1);
  end
  else
    InitArgs := A;
  { C keeps the old factory alive until the dict init is done }
  Old := DD.DefaultFactory;
  DD.DefaultFactory := NewDefault;
  if VmCore.tyDict.S[sInit] <> nil then
    TInitFn(VmCore.tyDict.S[sInit])(S, InitArgs);
  if Old <> nil then
    Old := nil;
end;

{ defdict_missing }
function DefDictMissing(S: TVmObj; const A: TArgs): TRef;
var
  DD: TVmDefDict;
  Factory, Value: TRef;
begin
  CheckOneArg('defaultdict.__missing__', A);
  DD := TVmDefDict(S);
  Factory := DD.DefaultFactory;
  if (Factory = nil) or (VmCore.Ob(Factory) = VmCore.NoneO) then
    raise VmCore.ErrVal(VmCore.exKeyError, A.Arg(0));
  Value := VmCore.Call0(VmCore.Ob(Factory));
  VmCore.SetItem(S, A.Arg(0), VmCore.Ob(Value));
  Result := Value;
end;

{ defdict_repr }
function DefDictRepr(S: TVmObj): TRef;
var
  DD: TVmDefDict;
  Base: TRef;
  DefRepr: string;
  F: TVmObj;
begin
  DD := TVmDefDict(S);
  Base := TUnaryFn(VmCore.tyDict.S[sRepr])(S);
  if DD.DefaultFactory = nil then
    DefRepr := 'None'
  else
  begin
    F := VmCore.Ob(DD.DefaultFactory);
    if not VmCore.ReprEnter(F) then
      DefRepr := '...'
    else
    try
      DefRepr := VmCore.ReprS(F);
    finally
      VmCore.ReprLeave(F);
    end;
  end;
  Result := VmCore.NewStr(VmCore.TypeQualName(S.Typ) + '(' + DefRepr +
    ', ' + VmCore.SRef(Base) + ')');
end;

{ defdict_or: left and right are the arguments as the slot receives
  them, as binary_op1 in C calls it }
function DefDictOr(A, B: TVmObj): TRef;
var
  SelfO, Other: TVmObj;
  DD: TVmDefDict;
  New: TRef;
  D: TVmDict;
  Pos: Integer;
  K, V: TVmObj;
begin
  if A.Typ.IsSub(tyDefDict) then
  begin
    SelfO := A;
    Other := B;
  end
  else
  begin
    SelfO := B;
    Other := A;
  end;
  if not VmCore.IsDict(Other) then
    Exit(VmCore.NotImpl);
  DD := TVmDefDict(SelfO);
  { like copy(), this calls the object's class, with the left argument }
  New := NewDefDict(DD, A);
  D := TVmDict(VmCore.Ob(New));
  Pos := 0;
  while TVmDict(B).Next(Pos, K, V) do
    D.Put(K, V);
  Result := New;
end;

function DefDictCopy(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoArgs('defaultdict.copy', A);
  Result := NewDefDict(TVmDefDict(S), S);
end;

function DefDictCopyCopy(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoArgs('defaultdict.__copy__', A);
  Result := NewDefDict(TVmDefDict(S), S);
end;

{ defaultdict.__sizeof__: the size of the dict, plus the pointer to
  the default_factory }
function DefDictSizeof(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
begin
  R := VmSeq.DictSizeofM(S, A);
  Result := VmCore.NewInt(VmCore.IntVal(VmCore.Ob(R)) + 8);
end;

{ defdict_reduce }
function DefDictReduce(S: TVmObj; const A: TArgs): TRef;
var
  DD: TVmDefDict;
  Args, Items, It: TRef;
  L: TRefs;
begin
  CheckNoArgs('defaultdict.__reduce__', A);
  DD := TVmDefDict(S);
  if (DD.DefaultFactory = nil) or
    (VmCore.Ob(DD.DefaultFactory) = VmCore.NoneO) then
    Args := VmCore.NewTuple(nil)
  else
    Args := VmCore.Tuple1(VmCore.Ob(DD.DefaultFactory));
  Items := VmCore.CallMethod(S, 'items', []);
  It := VmCore.Iter(VmCore.Ob(Items));
  L := nil;
  SetLength(L, 5);
  L[0] := S.Typ;
  L[1] := Args;
  L[2] := VmCore.NoneO;
  L[3] := VmCore.NoneO;
  L[4] := It;
  Result := VmCore.NewTuple(L);
end;

function DefDictClassGetItem(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('defaultdict.__class_getitem__() takes no ' +
      'keyword arguments');
  if A.N <> 1 then
    raise VmCore.TypeErr(Format('defaultdict.__class_getitem__() ' +
      'takes exactly one argument (%d given)', [A.N]));
  Result := VmTypes.GetClassItem(S, A);
end;

{ the default_factory member, T_OBJECT in C }
function DefDictGetFactory(S: TVmObj): TRef;
var
  DD: TVmDefDict;
begin
  DD := TVmDefDict(S);
  if DD.DefaultFactory = nil then
    Result := VmCore.None
  else
    Result := DD.DefaultFactory;
end;

procedure DefDictSetFactory(S, V: TVmObj);
begin
  TVmDefDict(S).DefaultFactory := V;
end;

{ ---- _tuplegetter ---- }

{ tuplegetter_new }
function TupleGetterNew(T: TVmType; const A: TArgs): TRef;
var
  G: TVmTupleGetter;
begin
  VmCore.CheckPos('_tuplegetter', A, 2, 2);
  G := TVmTupleGetter.Create(T);
  Result := G;
  G.Index := ASSize(A.Arg(0));
  G.Doc := A.Arg(1);
  G.Track;
end;

{ tuplegetter_descr_get }
function TupleGetterGet(S, Obj, Typ: TVmObj): TRef;
var
  G: TVmTupleGetter;
  T: TVmTuple;
begin
  G := TVmTupleGetter(S);
  if Obj = nil then
    Exit(S);
  if not VmCore.IsTuple(Obj) then
  begin
    if Obj = VmCore.NoneO then
      Exit(S);
    raise VmCore.TypeErr(Format('descriptor for index ''%d'' for tuple ' +
      'subclasses doesn''t apply to ''%s'' object', [G.Index,
      Obj.Typ.Name]));
  end;
  T := VmCore.TupleOf(Obj);
  if (G.Index < 0) or (G.Index >= T.Count) then
    raise VmCore.IndexErr('tuple index out of range');
  Result := T.A[G.Index];
end;

{ tuplegetter_descr_set }
procedure TupleGetterSet(S, Obj, V: TVmObj);
begin
  if V = nil then
    raise VmCore.ErrOf(VmCore.exAttributeError, 'can''t delete attribute')
  else
    raise VmCore.ErrOf(VmCore.exAttributeError, 'can''t set attribute');
end;

{ tuplegetter_repr }
function TupleGetterRepr(S: TVmObj): TRef;
var
  G: TVmTupleGetter;
begin
  G := TVmTupleGetter(S);
  Result := VmCore.NewStr(VmCore.TypeQualName(S.Typ) + '(' +
    IntToStr(G.Index) + ', ' + VmCore.ReprS(VmCore.Ob(G.Doc)) + ')');
end;

{ tuplegetter_reduce }
function TupleGetterReduce(S: TVmObj; const A: TArgs): TRef;
var
  G: TVmTupleGetter;
  L, M: TRefs;
begin
  CheckNoArgs('_tuplegetter.__reduce__', A);
  G := TVmTupleGetter(S);
  M := nil;
  SetLength(M, 2);
  M[0] := VmCore.NewInt(G.Index);
  M[1] := G.Doc;
  L := nil;
  SetLength(L, 2);
  L[0] := S.Typ;
  L[1] := VmCore.NewTuple(M);
  Result := VmCore.NewTuple(L);
end;

{ the __doc__ member, T_OBJECT in C }
function TupleGetterGetDoc(S: TVmObj): TRef;
var
  G: TVmTupleGetter;
begin
  G := TVmTupleGetter(S);
  if G.Doc = nil then
    Result := VmCore.None
  else
    Result := G.Doc;
end;

procedure TupleGetterSetDoc(S, V: TVmObj);
begin
  TVmTupleGetter(S).Doc := V;
end;

{ ---- _count_elements ---- }

function FCountElements(S: TVmObj; const A: TArgs): TRef;
var
  Mapping, Iterable: TVmObj;
  MG, DG, MS, DS, OldObj: TVmObj;
  It, Key, OldVal, NewVal, BoundGet, Zero, One: TRef;
  D: TVmDict;
  L: TRefs;
  H: Int64;
  Fast: Boolean;
begin
  Mapping := A.Arg(0);
  Iterable := A.Arg(1);
  It := VmCore.Iter(Iterable);
  One := VmCore.NewInt(1);
  { only take the fast path when get() and __setitem__() have not been
    overridden }
  MG := VmCore.TypeLookupS(Mapping.Typ, 'get');
  DG := VmCore.TypeLookupS(VmCore.tyDict, 'get');
  MS := VmCore.TypeLookupS(Mapping.Typ, '__setitem__');
  DS := VmCore.TypeLookupS(VmCore.tyDict, '__setitem__');
  Fast := VmCore.IsDict(Mapping) and (MG <> nil) and (MG = DG) and
    (MS <> nil) and (MS = DS);
  if Fast then
  begin
    D := TVmDict(Mapping);
    while True do
    begin
      Key := NextOrNil(VmCore.Ob(It));
      if Key = nil then
        Break;
      H := VmCore.HashOf(VmCore.Ob(Key));
      OldObj := D.GetH(VmCore.Ob(Key), H);
      if OldObj = nil then
        D.PutH(VmCore.Ob(Key), VmCore.Ob(One), H)
      else
      begin
        NewVal := VmCore.Binary(OldObj, VmCore.Ob(One), nbAdd);
        D.PutH(VmCore.Ob(Key), VmCore.Ob(NewVal), H);
        NewVal := nil;
      end;
      Key := nil;
    end;
  end
  else
  begin
    BoundGet := VmCore.GetAttrS(Mapping, 'get');
    Zero := VmCore.NewInt(0);
    while True do
    begin
      Key := NextOrNil(VmCore.Ob(It));
      if Key = nil then
        Break;
      L := nil;
      SetLength(L, 2);
      L[0] := Key;
      L[1] := Zero;
      OldVal := VmCore.CallRefs(VmCore.Ob(BoundGet), L);
      NewVal := VmCore.Binary(VmCore.Ob(OldVal), VmCore.Ob(One), nbAdd);
      OldVal := nil;
      VmCore.SetItem(Mapping, VmCore.Ob(Key), VmCore.Ob(NewVal));
      NewVal := nil;
      Key := nil;
    end;
  end;
  Result := VmCore.None;
end;

{ ---- defaultdict and _tuplegetter: their objects ---- }

procedure TVmDefDict.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, DefaultFactory);
end;

procedure TVmDefDict.ClearRefs;
begin
  DefaultFactory := nil;
  inherited ClearRefs;
end;

procedure TVmTupleGetter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Doc);
end;

procedure TVmTupleGetter.ClearRefs;
begin
  inherited ClearRefs;
  Doc := nil;
end;

{ ---- the module ---- }

function MakeCollections: TRef;
var
  M: TRef;
  MO: TVmObj;
begin
  M := VmTypes.NewModule('_collections');
  MO := VmCore.Ob(M);
  VmCore.InstDict(MO).PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    'High performance data structures.'#10 +
    '- deque:        ordered collection accessible from endpoints only'#10 +
    '- defaultdict:  dict subclass with a default value factory'#10)));
  VmCore.InstDict(MO).PutS('deque', tyDeque);
  VmCore.InstDict(MO).PutS('defaultdict', tyDefDict);
  VmCore.InstDict(MO).PutS('OrderedDict', tyODict);
  VmCore.InstDict(MO).PutS('_deque_iterator', tyDequeIter);
  VmCore.InstDict(MO).PutS('_deque_reverse_iterator', tyDequeRevIter);
  VmCore.InstDict(MO).PutS('_tuplegetter', tyTupleGetter);
  AddModFunc(MO, '_count_elements', @FCountElements, mkPos, 2, 2,
    '_count_elements($module, mapping, iterable, /)'#10'--'#10#10 +
    'Count elements in the iterable, updating the mapping');
  Result := M;
end;

procedure InitCollections;
var
  T: TVmType;
  N: TVmNative;
begin
  tyDeque := VmCore.NewStatic('collections.deque', nil, TVmDeque,
    [tfBase, tfSequence, tfWeak]);
  T := tyDeque;
  T.S[sNew] := @DequeNew;
  T.S[sInit] := @DeqInit;
  T.S[sRepr] := @DeqRepr;
  T.S[sRich] := @DeqRich;
  T.S[sIter] := @DeqMakeIter;
  T.S[sqLen] := @DeqLen;
  T.S[sqConcat] := @DeqConcat;
  T.S[sqRepeat] := @DeqRepeat;
  T.S[sqItem] := @DeqItem;
  T.S[sqAss] := @DeqAssItem;
  T.S[sqContains] := @DeqContains;
  T.S[sqIConcat] := @DeqInplaceConcat;
  T.S[sqIRepeat] := @DeqInplaceRepeat;
  N := VmCore.AddMethod(T, 'append', @DeqAppend, mkAny);
  N.Doc := 'Add an element to the right side of the deque.';
  N := VmCore.AddMethod(T, 'appendleft', @DeqAppendLeft, mkAny);
  N.Doc := 'Add an element to the left side of the deque.';
  N := VmCore.AddMethod(T, 'clear', @DeqClearMethod, mkAny);
  N.Doc := 'Remove all elements from the deque.';
  N := VmCore.AddMethod(T, '__copy__', @DeqCopyCopyMethod, mkAny);
  N.Doc := 'Return a shallow copy of a deque.';
  N := VmCore.AddMethod(T, 'copy', @DeqCopyMethod, mkAny);
  N.Doc := 'Return a shallow copy of a deque.';
  N := VmCore.AddMethod(T, 'count', @DeqCount, mkAny);
  N.Doc := 'D.count(value) -- return number of occurrences of value';
  N := VmCore.AddMethod(T, 'extend', @DeqExtendMethod, mkAny);
  N.Doc := 'Extend the right side of the deque with elements from the ' +
    'iterable';
  N := VmCore.AddMethod(T, 'extendleft', @DeqExtendLeftMethod, mkAny);
  N.Doc := 'Extend the left side of the deque with elements from the ' +
    'iterable';
  N := VmCore.AddMethod(T, 'index', @DeqIndex, mkAny);
  N.Doc := 'D.index(value, [start, [stop]]) -- return first index of ' +
    'value.'#10'Raises ValueError if the value is not present.';
  N := VmCore.AddMethod(T, 'insert', @DeqInsert, mkAny);
  N.Doc := 'D.insert(index, object) -- insert object before index';
  N := VmCore.AddMethod(T, 'pop', @DeqPopMethod, mkAny);
  N.Doc := 'Remove and return the rightmost element.';
  N := VmCore.AddMethod(T, 'popleft', @DeqPopLeftMethod, mkAny);
  N.Doc := 'Remove and return the leftmost element.';
  N := VmCore.AddMethod(T, '__reduce__', @DeqReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, 'remove', @DeqRemove, mkAny);
  N.Doc := 'D.remove(value) -- remove first occurrence of value.';
  N := VmCore.AddMethod(T, '__reversed__', @DeqReversed, mkAny);
  N.Doc := 'D.__reversed__() -- return a reverse iterator over the deque';
  N := VmCore.AddMethod(T, 'reverse', @DeqReverse, mkAny);
  N.Doc := 'D.reverse() -- reverse *IN PLACE*';
  N := VmCore.AddMethod(T, 'rotate', @DeqRotateMethod, mkAny);
  N.Doc := 'Rotate the deque n steps to the right (default n=1).  If n ' +
    'is negative, rotates left.';
  N := VmCore.AddMethod(T, '__sizeof__', @DeqSizeof, mkAny);
  N.Doc := 'D.__sizeof__() -- size of D in memory, in bytes';
  VmCore.AddClassMethod(T, '__class_getitem__', @DeqClassGetItem, mkAny);
  N := TVmNative(T.Dict.GetS('__class_getitem__'));
  N.Doc := 'See PEP 585';
  VmCore.AddGet(T, 'maxlen', @DeqGetMaxLen, nil);
  TVmGetSet(T.Dict.GetS('maxlen')).Doc := 'maximum size of a deque or ' +
    'None if unbounded';
  T.Doc := 'deque([iterable[, maxlen]]) --> deque object'#10#10 +
    'A list-like sequence optimized for data accesses near its ' +
    'endpoints.';
  VmCore.ReadyType(T);
  tyDequeIter := VmCore.NewStatic('collections._deque_iterator', nil,
    TVmDequeIter, []);
  tyDequeIter.BasicSize := 56;
  T := tyDequeIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @DequeIterNext;
  T.S[sNew] := @DequeIterNew;
  N := VmCore.AddMethod(T, '__length_hint__', @DequeIterLen, mkAny);
  N.Doc := 'Private method returning an estimate of len(list(it)).';
  N := VmCore.AddMethod(T, '__reduce__', @DequeIterReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  VmCore.ReadyType(T);
  tyDequeRevIter := VmCore.NewStatic('collections._deque_reverse_iterator',
    nil, TVmDequeIter, []);
  tyDequeRevIter.BasicSize := 56;
  T := tyDequeRevIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @DequeRevIterNext;
  T.S[sNew] := @DequeIterNew;
  N := VmCore.AddMethod(T, '__length_hint__', @DequeIterLen, mkAny);
  N.Doc := 'Private method returning an estimate of len(list(it)).';
  N := VmCore.AddMethod(T, '__reduce__', @DequeIterReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  VmCore.ReadyType(T);
  tyDefDict := VmCore.NewStatic('collections.defaultdict', VmCore.tyDict,
    TVmDefDict, [tfBase]);
  tyDefDict.BasicSize := 56;
  T := tyDefDict;
  T.S[sInit] := @DefDictInit;
  T.S[sRepr] := @DefDictRepr;
  T.S[nbOr] := @DefDictOr;
  VmCore.AddMethod(T, '__sizeof__', @DefDictSizeof, mkNoArgs);
  N := VmCore.AddMethod(T, '__missing__', @DefDictMissing, mkAny);
  N.Doc := '__missing__(key) # Called by __getitem__ for missing key; ' +
    'pseudo-code:'#10'  if self.default_factory is None: raise ' +
    'KeyError((key,))'#10'  self[key] = value = ' +
    'self.default_factory()'#10'  return value'#10;
  N := VmCore.AddMethod(T, 'copy', @DefDictCopy, mkAny);
  N.Doc := 'D.copy() -> a shallow copy of D.';
  N := VmCore.AddMethod(T, '__copy__', @DefDictCopyCopy, mkAny);
  N.Doc := 'D.copy() -> a shallow copy of D.';
  N := VmCore.AddMethod(T, '__reduce__', @DefDictReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  VmCore.AddClassMethod(T, '__class_getitem__', @DefDictClassGetItem,
    mkAny);
  N := TVmNative(T.Dict.GetS('__class_getitem__'));
  N.Doc := 'See PEP 585';
  VmCore.AddGet(T, 'default_factory', @DefDictGetFactory,
    @DefDictSetFactory, True);
  TVmGetSet(T.Dict.GetS('default_factory')).Doc :=
    'Factory for default value called by __missing__().';
  T.Doc := 'defaultdict(default_factory=None, /, [...]) --> dict with ' +
    'default factory'#10#10'The default factory is called without ' +
    'arguments to produce'#10'a new value when a key is not present, ' +
    'in __getitem__ only.'#10'A defaultdict compares equal to a dict ' +
    'with the same items.'#10'All remaining arguments are treated the ' +
    'same as if they were'#10'passed to the dict constructor, ' +
    'including keyword arguments.'#10;
  VmCore.ReadyType(T);
  tyTupleGetter := VmCore.NewStatic('collections._tuplegetter', nil,
    TVmTupleGetter, []);
  T := tyTupleGetter;
  T.S[sNew] := @TupleGetterNew;
  T.S[sRepr] := @TupleGetterRepr;
  T.S[sGet] := @TupleGetterGet;
  T.S[sSet] := @TupleGetterSet;
  VmCore.AddMethod(T, '__reduce__', @TupleGetterReduce, mkAny);
  VmCore.AddGet(T, '__doc__', @TupleGetterGetDoc, @TupleGetterSetDoc,
    True);
  VmCore.ReadyType(T);
  tyODict := VmCore.NewStatic('collections.OrderedDict', VmCore.tyDict,
    TVmODict, [tfBase, tfDict, tfWeak]);
  T := tyODict;
  T.S[sInit] := @ODictInit;
  T.S[sRepr] := @ODictRepr;
  T.S[sRich] := @ODictRich;
  T.S[sIter] := @ODictIter;
  T.S[mpAss] := @ODictAssSub;
  T.S[nbOr] := @ODictOr;
  T.S[niOr] := @ODictInplaceOr;
  VmCore.AddClassMethod(T, 'fromkeys', @ODictFromKeys, mkAny);
  N := TVmNative(T.Dict.GetS('fromkeys'));
  N.Doc := 'Create a new ordered dictionary with keys from iterable ' +
    'and values set to value.';
  VmCore.AddMethod(T, '__sizeof__', @ODictSizeof, mkAny);
  N := VmCore.AddMethod(T, '__reduce__', @ODictReduce, mkAny);
  N.Doc := 'Return state information for pickling';
  N := VmCore.AddMethod(T, 'setdefault', @ODictSetDefault, mkAny);
  N.Doc := 'Insert key with a value of default if key is not in the ' +
    'dictionary.'#10#10'Return the value for key if key is in the ' +
    'dictionary, else default.';
  N := VmCore.AddMethod(T, 'pop', @ODictPop, mkAny);
  N.Doc := 'od.pop(key[,default]) -> v, remove specified key and ' +
    'return the corresponding value.'#10#10'If the key is not found, ' +
    'return the default if given; otherwise,'#10'raise a KeyError.';
  N := VmCore.AddMethod(T, 'popitem', @ODictPopItem, mkAny);
  N.Doc := 'Remove and return a (key, value) pair from the ' +
    'dictionary.'#10#10'Pairs are returned in LIFO order if last is ' +
    'true or FIFO order if false.';
  VmCore.AddMethod(T, 'keys', @ODictKeysM, mkAny);
  VmCore.AddMethod(T, 'values', @ODictValuesM, mkAny);
  VmCore.AddMethod(T, 'items', @ODictItemsM, mkAny);
  VmCore.AddMethod(T, 'update', @ODictUpdate, mkAny);
  N := VmCore.AddMethod(T, 'clear', @ODictClear, mkAny);
  N.Doc := 'od.clear() -> None.  Remove all items from od.';
  N := VmCore.AddMethod(T, 'copy', @ODictCopy, mkAny);
  N.Doc := 'od.copy() -> a shallow copy of od';
  N := VmCore.AddMethod(T, '__reversed__', @ODictReversedM, mkAny);
  N.Doc := 'od.__reversed__() <==> reversed(od)';
  N := VmCore.AddMethod(T, 'move_to_end', @ODictMoveToEnd, mkAny);
  N.Doc := 'Move an existing element to the end (or beginning if ' +
    'last is false).'#10#10'Raise KeyError if the element does not ' +
    'exist.';
  VmCore.AddGet(T, '__dict__', @InstDictGet, @InstDictSet);
  T.Doc := 'Dictionary that remembers insertion order';
  VmCore.ReadyType(T);
  tyODictIter := VmCore.NewStatic('odict_iterator', nil, TVmODictIter,
    []);
  tyODictIter.BasicSize := 64;
  T := tyODictIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @ODictIterNext;
  N := VmCore.AddMethod(T, '__reduce__', @ODictIterReduce, mkAny);
  N.Doc := 'Return state information for pickling';
  VmCore.ReadyType(T);
  tyODictKeys := VmCore.NewStatic('odict_keys', VmSeq.tyDictKeys,
    TVmDictView, []);
  tyODictKeys.BasicSize := 24;
  T := tyODictKeys;
  T.S[sIter] := @ODictKeysViewIter;
  T.S[sRich] := @ODictViewRich;
  VmCore.AddMethod(T, '__reversed__', @ODictKeysReversedM, mkAny);
  VmCore.ReadyType(T);
  tyODictValues := VmCore.NewStatic('odict_values', VmSeq.tyDictValues,
    TVmDictView, []);
  tyODictValues.BasicSize := 24;
  T := tyODictValues;
  T.S[sIter] := @ODictValuesViewIter;
  VmCore.AddMethod(T, '__reversed__', @ODictValuesReversedM, mkAny);
  VmCore.ReadyType(T);
  tyODictItems := VmCore.NewStatic('odict_items', VmSeq.tyDictItems,
    TVmDictView, []);
  tyODictItems.BasicSize := 24;
  T := tyODictItems;
  T.S[sIter] := @ODictItemsViewIter;
  T.S[sRich] := @ODictViewRich;
  VmCore.AddMethod(T, '__reversed__', @ODictItemsReversedM, mkAny);
  VmCore.ReadyType(T);
end;

{ ==== itertools: Modules/itertoolsmodule.c ==== }

{ the deprecation warning of the pickle methods, through the hook when
  it is set; without VmEval there is no warning }
procedure PickleWarn;
begin
  if Assigned(VmTypes.WarnHook) then
    VmTypes.WarnHook(VmCore.exDeprecationWarning,
      'Pickle, copy, and deepcopy support will be removed from ' +
      'itertools in Python 3.14.');
end;

{ PyNumber_Check: a type with a number slot. The framework has no
  complex numbers yet, so that term of the C check is missing }
function ItIsNumber(O: TVmObj): Boolean;
begin
  Result := (O.Typ.S[nbIndex] <> nil) or (O.Typ.S[nbInt] <> nil) or
    (O.Typ.S[nbFloat] <> nil);
end;

{ the name of a type without its module, as _PyType_Name returns it
  for the heap types that PyType_FromSpec makes }
function ItShortName(T: TVmType): string;
begin
  Result := Copy(T.Name, LastDelimiter('.', T.Name) + 1, MaxInt);
end;

{ the total check of the clinic parser, which always says 'at most';
  VmCore.ParseKw says 'exactly' when all arguments are required }
procedure ItAtMost(const Fn: string; const A: TArgs; Max: Integer);
var
  K: string;
begin
  if A.Total <= Max then
    Exit;
  K := 'keyword ';
  if A.N > 0 then
    K := '';
  raise VmCore.TypeErr(Format('%s() takes at most %d %sargument%s ' +
    '(%d given)', [Fn, Max, K, VmCore.Plural(Max), A.Total]));
end;

{ the argument checks of a METH_NOARGS method, with its qualname;
  VmCore.NativeMsgName would use the full type name }
procedure ItNoArgs(const Qual: string; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(Qual + '() takes no keyword arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('%s() takes no arguments (%d given)',
      [Qual, A.N]));
end;

{ the argument checks of a METH_O method, with its qualname }
procedure ItOneArg(const Qual: string; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(Qual + '() takes no keyword arguments');
  if A.N <> 1 then
    raise VmCore.TypeErr(Format('%s() takes exactly one argument ' +
      '(%d given)', [Qual, A.N]));
end;

{ the count check of PyArg_ParseTuple, whose fname is NULL }
procedure ItParseCount(Min, Max, N: Integer);
var
  Word: string;
  Num: Integer;
begin
  if (N >= Min) and (N <= Max) then
    Exit;
  if Min = Max then
    Word := 'exactly'
  else if N < Min then
    Word := 'at least'
  else
    Word := 'at most';
  if N < Min then
    Num := Min
  else
    Num := Max;
  raise VmCore.TypeErr(Format('function takes %s %d argument%s ' +
    '(%d given)', [Word, Num, VmCore.Plural(Num), N]));
end;

{ the O! converter error of PyArg_ParseTuple, whose fname is NULL }
procedure ItConvErr(I: Integer; const Expected: string; O: TVmObj);
begin
  if O = VmCore.NoneO then
    raise VmCore.TypeErr(Format('argument %d must be %s, not None',
      [I, Expected]));
  raise VmCore.TypeErr(Format('argument %d must be %s, not %s',
    [I, Expected, O.Typ.Name]));
end;

{ the i converter of PyArg_ParseTuple: a C long, then the int range }
function ItAsInt(O: TVmObj): Integer;
var
  V: Int64;
begin
  V := VmCore.IntVal(O);
  if V > 2147483647 then
    raise VmCore.OverflowErr('signed integer is greater than maximum');
  if V < -2147483648 then
    raise VmCore.OverflowErr('signed integer is less than minimum');
  Result := V;
end;

{ PyLong_AsSsize_t: an int or a subclass, without __index__ }
function ItLongAsSsize(O: TVmObj): Int64;
begin
  if not VmCore.IsInt(O) then
    raise VmCore.TypeErr('an integer is required');
  Result := ASSize(O);
end;

{ PyNumber_AsSsize_t whose error the caller clears: any failure
  gives -1, like the C code that clears the error afterwards }
function ItSizeOrMinus1(O: TVmObj): Int64;
begin
  try
    Result := ASSize(O);
  except
    Result := -1;
  end;
end;

{ (Typ, Args) as a new tuple }
function ItReduce2(Typ: TVmType; Args: TRef): TRef;
begin
  Result := VmCore.Tuple2(Typ, VmCore.Ob(Args));
end;

{ (Typ, Args, State) as a new tuple }
function ItReduce3(Typ: TVmType; Args, State: TRef): TRef;
var
  Refs: TRefs;
begin
  SetLength(Refs, 3);
  Refs[0] := Typ;
  Refs[1] := Args;
  Refs[2] := State;
  Result := VmCore.NewTuple(Refs);
end;

{ ---- batched ---- }

procedure TVmBatched.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, It);
end;

procedure TVmBatched.ClearRefs;
begin
  inherited ClearRefs;
  It := nil;
end;

function BatchedNew(T: TVmType; const A: TArgs): TRef;
var
  BO: TVmBatched;
  P: TObjs;
  N: Int64;
begin
  ItAtMost('batched', A, 2);
  P := VmCore.ParseKw('batched', A, ['iterable', 'n'], 2);
  N := ASSize(P[1]);
  if N < 1 then
    raise VmCore.ValueErr('n must be at least one');
  BO := TVmBatched.Create(T);
  BO.BatchSize := N;
  BO.It := VmCore.Iter(P[0]);
  Result := BO;
  BO.Track;
end;

function BatchedNext(S: TVmObj): TRef;
var
  BO: TVmBatched;
  Refs: TRefs;
  Item: TRef;
  I, N: Integer;
  Stop: Boolean;
begin
  BO := TVmBatched(S);
  if BO.It = nil then
    Exit(nil);
  N := BO.BatchSize;
  SetLength(Refs, N);
  I := 0;
  Stop := False;
  while I < N do
  begin
    Item := nil;
    try
      Item := VmCore.IterNext(VmCore.Ob(BO.It));
    except
      on E: EVmError do
        if VmCore.ErrIs(E, VmCore.exStopIteration) then
          Stop := True
        else
        begin
          BO.It := nil;
          raise;
        end;
    end;
    if Stop or (Item = nil) then
      Break;
    Refs[I] := Item;
    Inc(I);
  end;
  if I = N then
    Exit(VmCore.NewTuple(Refs));
  if I = 0 then
  begin
    BO.It := nil;
    Exit(nil);
  end;
  SetLength(Refs, I);
  Result := VmCore.NewTuple(Refs);
end;

{ ---- pairwise ---- }

procedure TVmPairwise.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, It);
  VmCore.PyVisit(V, Old);
end;

procedure TVmPairwise.ClearRefs;
begin
  inherited ClearRefs;
  It := nil;
  Old := nil;
end;

function PairwiseNew(T: TVmType; const A: TArgs): TRef;
var
  PO: TVmPairwise;
begin
  VmCore.CheckPos('pairwise', A, 1, 1);
  PO := TVmPairwise.Create(T);
  PO.It := VmCore.Iter(A.Arg(0));
  PO.Old := nil;
  Result := PO;
  PO.Track;
end;

function PairwiseNext(S: TVmObj): TRef;
var
  PO: TVmPairwise;
  Old, NewR: TRef;
begin
  PO := TVmPairwise(S);
  if PO.It = nil then
    Exit(nil);
  if PO.Old = nil then
  begin
    Old := nil;
    try
      Old := VmCore.IterNext(VmCore.Ob(PO.It));
    except
      PO.Old := nil;
      PO.It := nil;
      raise;
    end;
    PO.Old := Old;
    if Old = nil then
    begin
      PO.It := nil;
      Exit(nil);
    end;
    { the C re-reads po->it here, but nothing can have cleared it }
  end
  else
    Old := PO.Old;
  NewR := nil;
  try
    NewR := VmCore.IterNext(VmCore.Ob(PO.It));
  except
    PO.It := nil;
    PO.Old := nil;
    raise;
  end;
  if NewR = nil then
  begin
    PO.It := nil;
    PO.Old := nil;
    Exit(nil);
  end;
  Result := VmCore.Tuple2(VmCore.Ob(Old), VmCore.Ob(NewR));
  PO.Old := NewR;
end;

{ ---- cycle ---- }

procedure TVmCycle.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, It);
  VmCore.PyVisit(V, Saved);
end;

procedure TVmCycle.ClearRefs;
begin
  inherited ClearRefs;
  It := nil;
  Saved := nil;
end;

function CycleNew(T: TVmType; const A: TArgs): TRef;
var
  LZ: TVmCycle;
begin
  VmCore.CheckPos('cycle', A, 1, 1);
  LZ := TVmCycle.Create(T);
  LZ.It := VmCore.Iter(A.Arg(0));
  LZ.Saved := VmCore.NewList;
  LZ.Index := 0;
  LZ.FirstPass := False;
  Result := LZ;
  LZ.Track;
end;

function CycleNext(S: TVmObj): TRef;
var
  LZ: TVmCycle;
  Item: TRef;
  L: TVmList;
begin
  LZ := TVmCycle(S);
  if LZ.It <> nil then
  begin
    Item := NextOrNil(VmCore.Ob(LZ.It));
    if Item <> nil then
    begin
      if LZ.FirstPass then
        Exit(Item);
      VmCore.ListOfRef(LZ.Saved).Append(VmCore.Ob(Item));
      Exit(Item);
    end;
    LZ.It := nil;
  end;
  L := VmCore.ListOfRef(LZ.Saved);
  if L.Count = 0 then
    Exit(nil);
  Result := L.A[LZ.Index];
  Inc(LZ.Index);
  if LZ.Index >= L.Count then
    LZ.Index := 0;
end;

function CycleReduce(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmCycle;
  It2, Res, Args: TRef;
  Refs: TRefs;
begin
  ItNoArgs('cycle.__reduce__', A);
  PickleWarn;
  LZ := TVmCycle(S);
  if LZ.It = nil then
  begin
    It2 := VmCore.Iter(VmCore.Ob(LZ.Saved));
    if LZ.Index <> 0 then
    begin
      Res := VmCore.CallMethod(VmCore.Ob(It2), '__setstate__',
        [VmCore.Ob(VmCore.NewInt(LZ.Index))]);
      if Res = nil then
        raise VmCore.SystemErr('__setstate__ returned NULL');
      Res := nil;
    end;
    SetLength(Refs, 1);
    Refs[0] := It2;
    Args := VmCore.NewTuple(Refs);
    Refs := nil;
    SetLength(Refs, 2);
    Refs[0] := LZ.Saved;
    Refs[1] := VmCore.NewBool(True);
    Result := ItReduce3(LZ.Typ, Args, VmCore.NewTuple(Refs));
    Exit;
  end;
  SetLength(Refs, 1);
  Refs[0] := LZ.It;
  Args := VmCore.NewTuple(Refs);
  Refs := nil;
  SetLength(Refs, 2);
  Refs[0] := LZ.Saved;
  Refs[1] := VmCore.NewBool(LZ.FirstPass);
  Result := ItReduce3(LZ.Typ, Args, VmCore.NewTuple(Refs));
end;

function CycleSetState(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmCycle;
  T: TVmTuple;
  Saved: TVmObj;
  FP: Integer;
begin
  ItOneArg('cycle.__setstate__', A);
  PickleWarn;
  LZ := TVmCycle(S);
  if not VmCore.IsTuple(A.Arg(0)) then
    raise VmCore.TypeErr('state is not a tuple');
  T := VmCore.TupleOf(A.Arg(0));
  ItParseCount(2, 2, T.Count);
  Saved := T.Item(0);
  if not VmCore.IsList(Saved) then
    ItConvErr(1, 'list', Saved);
  FP := ItAsInt(T.Item(1));
  LZ.Saved := Saved;
  LZ.FirstPass := FP <> 0;
  LZ.Index := 0;
  Result := VmCore.None;
end;

{ ---- dropwhile ---- }

procedure TVmDropWhile.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, It);
  VmCore.PyVisit(V, Func);
end;

procedure TVmDropWhile.ClearRefs;
begin
  inherited ClearRefs;
  It := nil;
  Func := nil;
end;

function DropWhileNew(T: TVmType; const A: TArgs): TRef;
var
  LZ: TVmDropWhile;
begin
  VmCore.CheckPos('dropwhile', A, 2, 2);
  LZ := TVmDropWhile.Create(T);
  LZ.Func := A.Arg(0);
  LZ.It := VmCore.Iter(A.Arg(1));
  LZ.Start := False;
  Result := LZ;
  LZ.Track;
end;

function DropWhileNext(S: TVmObj): TRef;
var
  LZ: TVmDropWhile;
  Item, Good: TRef;
begin
  LZ := TVmDropWhile(S);
  while True do
  begin
    Item := VmCore.IterNext(VmCore.Ob(LZ.It));
    if Item = nil then
      Exit(nil);
    if LZ.Start then
      Exit(Item);
    Good := VmCore.Call1(VmCore.Ob(LZ.Func), VmCore.Ob(Item));
    if not VmCore.Truth(VmCore.Ob(Good)) then
    begin
      LZ.Start := True;
      Exit(Item);
    end;
    Good := nil;
    Item := nil;
  end;
end;

function DropWhileReduce(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmDropWhile;
  Args: TRef;
  Refs: TRefs;
begin
  ItNoArgs('dropwhile.__reduce__', A);
  PickleWarn;
  LZ := TVmDropWhile(S);
  SetLength(Refs, 2);
  Refs[0] := LZ.Func;
  Refs[1] := LZ.It;
  Args := VmCore.NewTuple(Refs);
  Result := ItReduce3(LZ.Typ, Args, VmCore.NewInt(Ord(LZ.Start)));
end;

function DropWhileSetState(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmDropWhile;
begin
  ItOneArg('dropwhile.__setstate__', A);
  PickleWarn;
  LZ := TVmDropWhile(S);
  LZ.Start := VmCore.Truth(A.Arg(0));
  Result := VmCore.None;
end;

{ ---- takewhile ---- }

procedure TVmTakeWhile.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, It);
  VmCore.PyVisit(V, Func);
end;

procedure TVmTakeWhile.ClearRefs;
begin
  inherited ClearRefs;
  It := nil;
  Func := nil;
end;

function TakeWhileNew(T: TVmType; const A: TArgs): TRef;
var
  LZ: TVmTakeWhile;
begin
  VmCore.CheckPos('takewhile', A, 2, 2);
  LZ := TVmTakeWhile.Create(T);
  LZ.Func := A.Arg(0);
  LZ.It := VmCore.Iter(A.Arg(1));
  LZ.Stop := False;
  Result := LZ;
  LZ.Track;
end;

function TakeWhileNext(S: TVmObj): TRef;
var
  LZ: TVmTakeWhile;
  Item, Good: TRef;
begin
  LZ := TVmTakeWhile(S);
  if LZ.Stop then
    Exit(nil);
  Item := VmCore.IterNext(VmCore.Ob(LZ.It));
  if Item = nil then
    Exit(nil);
  Good := VmCore.Call1(VmCore.Ob(LZ.Func), VmCore.Ob(Item));
  if VmCore.Truth(VmCore.Ob(Good)) then
    Exit(Item);
  Good := nil;
  Item := nil;
  LZ.Stop := True;
  Result := nil;
end;

function TakeWhileReduce(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmTakeWhile;
  Refs: TRefs;
begin
  ItNoArgs('takewhile.__reduce__', A);
  PickleWarn;
  LZ := TVmTakeWhile(S);
  SetLength(Refs, 2);
  Refs[0] := LZ.Func;
  Refs[1] := LZ.It;
  Result := ItReduce3(LZ.Typ, VmCore.NewTuple(Refs),
    VmCore.NewInt(Ord(LZ.Stop)));
end;

function TakeWhileSetState(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmTakeWhile;
begin
  ItOneArg('takewhile.__setstate__', A);
  PickleWarn;
  LZ := TVmTakeWhile(S);
  LZ.Stop := VmCore.Truth(A.Arg(0));
  Result := VmCore.None;
end;

{ ---- islice ---- }

procedure TVmIslice.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, It);
end;

procedure TVmIslice.ClearRefs;
begin
  inherited ClearRefs;
  It := nil;
end;

function IsliceNew(T: TVmType; const A: TArgs): TRef;
var
  LZ: TVmIslice;
  Start, Stop, Step: Int64;
  A1, A2, A3: TVmObj;
begin
  { the C checks the keywords only for the type itself or a type with
    its tp_init; this checks them always }
  VmCore.CheckPos('islice', A, 2, 4);
  Start := 0;
  Stop := -1;
  Step := 1;
  A1 := nil;
  A2 := nil;
  A3 := nil;
  if A.N >= 2 then
    A1 := A.Arg(1);
  if A.N >= 3 then
    A2 := A.Arg(2);
  if A.N >= 4 then
    A3 := A.Arg(3);
  if A.N = 2 then
  begin
    if A1 <> VmCore.NoneO then
    begin
      Stop := ItSizeOrMinus1(A1);
      if Stop = -1 then
        raise VmCore.ValueErr('Stop argument for islice() must be None ' +
          'or an integer: 0 <= x <= sys.maxsize.');
    end;
  end
  else
  begin
    if A1 <> VmCore.NoneO then
      Start := ItSizeOrMinus1(A1);
    if A2 <> VmCore.NoneO then
    begin
      Stop := ItSizeOrMinus1(A2);
      if Stop = -1 then
        raise VmCore.ValueErr('Stop argument for islice() must be None ' +
          'or an integer: 0 <= x <= sys.maxsize.');
    end;
  end;
  if (Start < 0) or (Stop < -1) then
    raise VmCore.ValueErr('Indices for islice() must be None or an ' +
      'integer: 0 <= x <= sys.maxsize.');
  if A3 <> nil then
    if A3 <> VmCore.NoneO then
      Step := ItSizeOrMinus1(A3);
  if Step < 1 then
    raise VmCore.ValueErr('Step for islice() must be a positive ' +
      'integer or None.');
  LZ := TVmIslice.Create(T);
  LZ.It := VmCore.Iter(A.Arg(0));
  LZ.Next := Start;
  LZ.Stop := Stop;
  LZ.Step := Step;
  LZ.Cnt := 0;
  Result := LZ;
  LZ.Track;
end;

function IsliceNext(S: TVmObj): TRef;
var
  LZ: TVmIslice;
  Item: TRef;
  OldNext: Int64;
begin
  LZ := TVmIslice(S);
  if LZ.It = nil then
    Exit(nil);
  while LZ.Cnt < LZ.Next do
  begin
    Item := nil;
    try
      Item := VmCore.IterNext(VmCore.Ob(LZ.It));
    except
      LZ.It := nil;
      raise;
    end;
    if Item = nil then
    begin
      LZ.It := nil;
      Exit(nil);
    end;
    Item := nil;
    Inc(LZ.Cnt);
  end;
  if (LZ.Stop <> -1) and (LZ.Cnt >= LZ.Stop) then
  begin
    LZ.It := nil;
    Exit(nil);
  end;
  Item := nil;
  try
    Item := VmCore.IterNext(VmCore.Ob(LZ.It));
  except
    LZ.It := nil;
    raise;
  end;
  if Item = nil then
  begin
    LZ.It := nil;
    Exit(nil);
  end;
  Inc(LZ.Cnt);
  OldNext := LZ.Next;
  { the C adds the step as size_t, so an overflow wraps below OldNext }
  if LZ.Next > High(Int64) - LZ.Step then
    LZ.Next := LZ.Stop
  else
  begin
    LZ.Next := LZ.Next + LZ.Step;
    if (LZ.Next < OldNext) or ((LZ.Stop <> -1) and (LZ.Next > LZ.Stop)) then
      LZ.Next := LZ.Stop;
  end;
  Result := Item;
end;

function IsliceReduce(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmIslice;
  Stop, It2, Empty: TRef;
  Refs: TRefs;
begin
  ItNoArgs('islice.__reduce__', A);
  PickleWarn;
  LZ := TVmIslice(S);
  if LZ.It = nil then
  begin
    Empty := VmCore.NewList;
    It2 := VmCore.Iter(VmCore.Ob(Empty));
    SetLength(Refs, 2);
    Refs[0] := It2;
    Refs[1] := VmCore.NewInt(0);
    Result := ItReduce3(LZ.Typ, VmCore.NewTuple(Refs), VmCore.NewInt(0));
    Exit;
  end;
  if LZ.Stop = -1 then
    Stop := VmCore.None
  else
    Stop := VmCore.NewInt(LZ.Stop);
  SetLength(Refs, 4);
  Refs[0] := LZ.It;
  Refs[1] := VmCore.NewInt(LZ.Next);
  Refs[2] := Stop;
  Refs[3] := VmCore.NewInt(LZ.Step);
  Result := ItReduce3(LZ.Typ, VmCore.NewTuple(Refs),
    VmCore.NewInt(LZ.Cnt));
end;

function IsliceSetState(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmIslice;
begin
  ItOneArg('islice.__setstate__', A);
  PickleWarn;
  LZ := TVmIslice(S);
  LZ.Cnt := ItLongAsSsize(A.Arg(0));
  Result := VmCore.None;
end;

{ ---- starmap ---- }

procedure TVmStarMap.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, It);
  VmCore.PyVisit(V, Func);
end;

procedure TVmStarMap.ClearRefs;
begin
  inherited ClearRefs;
  It := nil;
  Func := nil;
end;

function StarMapNew(T: TVmType; const A: TArgs): TRef;
var
  LZ: TVmStarMap;
begin
  VmCore.CheckPos('starmap', A, 2, 2);
  LZ := TVmStarMap.Create(T);
  LZ.Func := A.Arg(0);
  LZ.It := VmCore.Iter(A.Arg(1));
  Result := LZ;
  LZ.Track;
end;

function StarMapNext(S: TVmObj): TRef;
var
  LZ: TVmStarMap;
  Args, NewArgs: TRef;
begin
  LZ := TVmStarMap(S);
  Args := VmCore.IterNext(VmCore.Ob(LZ.It));
  if Args = nil then
    Exit(nil);
  if VmCore.Ob(Args).Typ <> VmCore.tyTuple then
  begin
    NewArgs := VmCore.NewTuple(VmCore.ToRefs(VmCore.Ob(Args)));
    Args := NewArgs;
  end;
  Result := VmCore.CallEx(VmCore.Ob(LZ.Func), VmCore.Ob(Args), nil);
end;

function StarMapReduce(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmStarMap;
  Refs: TRefs;
begin
  ItNoArgs('starmap.__reduce__', A);
  PickleWarn;
  LZ := TVmStarMap(S);
  SetLength(Refs, 2);
  Refs[0] := LZ.Func;
  Refs[1] := LZ.It;
  Result := ItReduce2(LZ.Typ, VmCore.NewTuple(Refs));
end;

{ ---- chain ---- }

procedure TVmChain.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Source);
  VmCore.PyVisit(V, Active);
end;

procedure TVmChain.ClearRefs;
begin
  inherited ClearRefs;
  Source := nil;
  Active := nil;
end;

function ChainNewWith(T: TVmType; Src: TRef): TRef;
var
  LZ: TVmChain;
begin
  LZ := TVmChain.Create(T);
  LZ.Source := Src;
  LZ.Active := nil;
  Result := LZ;
  LZ.Track;
end;

function ChainNew(T: TVmType; const A: TArgs): TRef;
var
  Refs: TRefs;
  I: Integer;
begin
  { the C checks the keywords only for the type itself or a type with
    its tp_init; this checks them always }
  VmCore.CheckNoKw('chain', A);
  SetLength(Refs, A.N);
  for I := 0 to A.N - 1 do
    Refs[I] := A.Arg(I);
  Result := ChainNewWith(T, VmCore.Iter(VmCore.Ob(VmCore.NewTuple(Refs))));
end;

function ChainFromIterable(S: TVmObj; const A: TArgs): TRef;
begin
  ItOneArg('chain.from_iterable', A);
  Result := ChainNewWith(TVmType(S), VmCore.Iter(A.Arg(0)));
end;

function ChainNext(S: TVmObj): TRef;
var
  LZ: TVmChain;
  Iterable, Item: TRef;
begin
  LZ := TVmChain(S);
  while LZ.Source <> nil do
  begin
    if LZ.Active = nil then
    begin
      Iterable := NextOrNil(VmCore.Ob(LZ.Source));
      if Iterable = nil then
      begin
        LZ.Source := nil;
        Exit(nil);
      end;
      try
        LZ.Active := VmCore.Iter(VmCore.Ob(Iterable));
      except
        LZ.Source := nil;
        raise;
      end;
      Iterable := nil;
    end;
    Item := nil;
    try
      Item := VmCore.IterNext(VmCore.Ob(LZ.Active));
    except
      on E: EVmError do
        if not VmCore.ErrIs(E, VmCore.exStopIteration) then
          raise;
    end;
    if Item <> nil then
      Exit(Item);
    LZ.Active := nil;
  end;
  Result := nil;
end;

function ChainReduce(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmChain;
  Refs: TRefs;
begin
  ItNoArgs('chain.__reduce__', A);
  PickleWarn;
  LZ := TVmChain(S);
  if LZ.Source = nil then
  begin
    SetLength(Refs, 2);
    Refs[0] := LZ.Typ;
    Refs[1] := VmCore.NewTuple(nil);
    Result := VmCore.NewTuple(Refs);
    Exit;
  end;
  if LZ.Active <> nil then
  begin
    SetLength(Refs, 2);
    Refs[0] := LZ.Source;
    Refs[1] := LZ.Active;
    Result := ItReduce3(LZ.Typ, VmCore.NewTuple(nil),
      VmCore.NewTuple(Refs));
    Exit;
  end;
  SetLength(Refs, 1);
  Refs[0] := LZ.Source;
  Result := ItReduce3(LZ.Typ, VmCore.NewTuple(nil),
    VmCore.NewTuple(Refs));
end;

function ChainSetState(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmChain;
  T: TVmTuple;
  Src, Act: TVmObj;
begin
  ItOneArg('chain.__setstate__', A);
  PickleWarn;
  LZ := TVmChain(S);
  if not VmCore.IsTuple(A.Arg(0)) then
    raise VmCore.TypeErr('state is not a tuple');
  T := VmCore.TupleOf(A.Arg(0));
  ItParseCount(1, 2, T.Count);
  Src := T.Item(0);
  Act := nil;
  if T.Count = 2 then
    Act := T.Item(1);
  if not VmCore.IsIterator(Src) or
    ((Act <> nil) and not VmCore.IsIterator(Act)) then
    raise VmCore.TypeErr('Arguments must be iterators.');
  LZ.Source := Src;
  LZ.Active := Act;
  Result := VmCore.None;
end;

function ChainClassGetItem(S: TVmObj; const A: TArgs): TRef;
begin
  ItOneArg('chain.__class_getitem__', A);
  Result := VmTypes.GetClassItem(S, A);
end;

{ ---- accumulate ---- }

procedure TVmAccumulate.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Total);
  VmCore.PyVisit(V, It);
  VmCore.PyVisit(V, BinOp);
  VmCore.PyVisit(V, Initial);
end;

procedure TVmAccumulate.ClearRefs;
begin
  inherited ClearRefs;
  Total := nil;
  It := nil;
  BinOp := nil;
  Initial := nil;
end;

function AccumulateNew(T: TVmType; const A: TArgs): TRef;
var
  LZ: TVmAccumulate;
  P: TObjs;
begin
  P := VmCore.ParseKw('accumulate', A, ['iterable', 'func', 'initial'],
    1, 0, 2);
  LZ := TVmAccumulate.Create(T);
  LZ.It := VmCore.Iter(P[0]);
  if (P[1] <> nil) and (P[1] <> VmCore.NoneO) then
    LZ.BinOp := P[1]
  else
    LZ.BinOp := nil;
  LZ.Total := nil;
  if P[2] = nil then
    LZ.Initial := VmCore.None
  else
    LZ.Initial := P[2];
  Result := LZ;
  LZ.Track;
end;

function AccumulateNext(S: TVmObj): TRef;
var
  LZ: TVmAccumulate;
  Val, NewTotal: TRef;
begin
  LZ := TVmAccumulate(S);
  if VmCore.Ob(LZ.Initial) <> VmCore.NoneO then
  begin
    LZ.Total := LZ.Initial;
    LZ.Initial := VmCore.None;
    Result := LZ.Total;
    Exit;
  end;
  Val := VmCore.IterNext(VmCore.Ob(LZ.It));
  if Val = nil then
    Exit(nil);
  if LZ.Total = nil then
  begin
    LZ.Total := Val;
    Result := LZ.Total;
    Exit;
  end;
  if LZ.BinOp = nil then
    NewTotal := VmCore.Binary(VmCore.Ob(LZ.Total), VmCore.Ob(Val), nbAdd)
  else
    NewTotal := VmCore.Call2(VmCore.Ob(LZ.BinOp), VmCore.Ob(LZ.Total),
      VmCore.Ob(Val));
  Val := nil;
  LZ.Total := NewTotal;
  Result := NewTotal;
end;

function AccumulateReduce(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmAccumulate;
  It2, It3, BinOp: TRef;
  Refs: TRefs;
begin
  ItNoArgs('accumulate.__reduce__', A);
  PickleWarn;
  LZ := TVmAccumulate(S);
  if LZ.BinOp = nil then
    BinOp := VmCore.None
  else
    BinOp := LZ.BinOp;
  if VmCore.Ob(LZ.Initial) <> VmCore.NoneO then
  begin
    SetLength(Refs, 2);
    Refs[0] := LZ.Initial;
    Refs[1] := LZ.It;
    It2 := VmCore.CallEx(tyChain, VmCore.Ob(VmCore.NewTuple(Refs)), nil);
    Refs := nil;
    SetLength(Refs, 2);
    Refs[0] := It2;
    Refs[1] := BinOp;
    Result := ItReduce3(LZ.Typ, VmCore.NewTuple(Refs), VmCore.None);
    Exit;
  end;
  if (LZ.Total <> nil) and (VmCore.Ob(LZ.Total) = VmCore.NoneO) then
  begin
    SetLength(Refs, 2);
    Refs[0] := LZ.Total;
    Refs[1] := LZ.It;
    It2 := VmCore.CallEx(tyChain, VmCore.Ob(VmCore.NewTuple(Refs)), nil);
    Refs := nil;
    It3 := VmCore.CallEx(LZ.Typ, VmCore.Ob(VmCore.Tuple2(VmCore.Ob(It2),
      VmCore.Ob(BinOp))), nil);
    SetLength(Refs, 3);
    Refs[0] := It3;
    Refs[1] := VmCore.NewInt(1);
    Refs[2] := VmCore.None;
    Result := ItReduce2(tyIslice, VmCore.NewTuple(Refs));
    Exit;
  end;
  SetLength(Refs, 2);
  Refs[0] := LZ.It;
  Refs[1] := BinOp;
  if LZ.Total = nil then
    Result := ItReduce3(LZ.Typ, VmCore.NewTuple(Refs), VmCore.None)
  else
    Result := ItReduce3(LZ.Typ, VmCore.NewTuple(Refs), LZ.Total);
end;

function AccumulateSetState(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmAccumulate;
begin
  ItOneArg('accumulate.__setstate__', A);
  PickleWarn;
  LZ := TVmAccumulate(S);
  LZ.Total := A.Arg(0);
  Result := VmCore.None;
end;

{ ---- compress ---- }

procedure TVmCompress.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Data);
  VmCore.PyVisit(V, Selectors);
end;

procedure TVmCompress.ClearRefs;
begin
  inherited ClearRefs;
  Data := nil;
  Selectors := nil;
end;

function CompressNew(T: TVmType; const A: TArgs): TRef;
var
  LZ: TVmCompress;
  P: TObjs;
begin
  ItAtMost('compress', A, 2);
  P := VmCore.ParseKw('compress', A, ['data', 'selectors'], 2);
  LZ := TVmCompress.Create(T);
  LZ.Data := VmCore.Iter(P[0]);
  LZ.Selectors := VmCore.Iter(P[1]);
  Result := LZ;
  LZ.Track;
end;

function CompressNext(S: TVmObj): TRef;
var
  LZ: TVmCompress;
  Datum, Selector: TRef;
begin
  LZ := TVmCompress(S);
  while True do
  begin
    Datum := VmCore.IterNext(VmCore.Ob(LZ.Data));
    if Datum = nil then
      Exit(nil);
    Selector := VmCore.IterNext(VmCore.Ob(LZ.Selectors));
    if Selector = nil then
      Exit(nil);
    if VmCore.Truth(VmCore.Ob(Selector)) then
      Exit(Datum);
    Selector := nil;
    Datum := nil;
  end;
end;

function CompressReduce(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmCompress;
  Refs: TRefs;
begin
  ItNoArgs('compress.__reduce__', A);
  PickleWarn;
  LZ := TVmCompress(S);
  SetLength(Refs, 2);
  Refs[0] := LZ.Data;
  Refs[1] := LZ.Selectors;
  Result := ItReduce2(LZ.Typ, VmCore.NewTuple(Refs));
end;

{ ---- filterfalse ---- }

procedure TVmFilterFalse.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, It);
  VmCore.PyVisit(V, Func);
end;

procedure TVmFilterFalse.ClearRefs;
begin
  inherited ClearRefs;
  It := nil;
  Func := nil;
end;

function FilterFalseNew(T: TVmType; const A: TArgs): TRef;
var
  LZ: TVmFilterFalse;
begin
  VmCore.CheckPos('filterfalse', A, 2, 2);
  LZ := TVmFilterFalse.Create(T);
  LZ.Func := A.Arg(0);
  LZ.It := VmCore.Iter(A.Arg(1));
  Result := LZ;
  LZ.Track;
end;

function FilterFalseNext(S: TVmObj): TRef;
var
  LZ: TVmFilterFalse;
  Item, Good: TRef;
  Ok: Boolean;
begin
  LZ := TVmFilterFalse(S);
  while True do
  begin
    Item := VmCore.IterNext(VmCore.Ob(LZ.It));
    if Item = nil then
      Exit(nil);
    if (VmCore.Ob(LZ.Func) = VmCore.NoneO) or
      (VmCore.Ob(LZ.Func) = VmCore.tyBool) then
      Ok := VmCore.Truth(VmCore.Ob(Item))
    else
    begin
      Good := VmCore.Call1(VmCore.Ob(LZ.Func), VmCore.Ob(Item));
      Ok := VmCore.Truth(VmCore.Ob(Good));
      Good := nil;
    end;
    if not Ok then
      Exit(Item);
    Item := nil;
  end;
end;

function FilterFalseReduce(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmFilterFalse;
  Refs: TRefs;
begin
  ItNoArgs('filterfalse.__reduce__', A);
  PickleWarn;
  LZ := TVmFilterFalse(S);
  SetLength(Refs, 2);
  Refs[0] := LZ.Func;
  Refs[1] := LZ.It;
  Result := ItReduce2(LZ.Typ, VmCore.NewTuple(Refs));
end;

{ ---- count ---- }

procedure TVmCount.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, LongCnt);
  VmCore.PyVisit(V, LongStep);
end;

procedure TVmCount.ClearRefs;
begin
  inherited ClearRefs;
  LongCnt := nil;
  LongStep := nil;
end;

function CountNew(T: TVmType; const A: TArgs): TRef;
var
  LZ: TVmCount;
  P: TObjs;
  LC, LS, Zero, One: TRef;
  Cnt, Step: Int64;
  Fast: Boolean;
begin
  P := VmCore.ParseKw('count', A, ['start', 'step'], 0);
  if (P[0] <> nil) and not ItIsNumber(P[0]) then
    raise VmCore.TypeErr('a number is required');
  if (P[1] <> nil) and not ItIsNumber(P[1]) then
    raise VmCore.TypeErr('a number is required');
  Fast := ((P[0] = nil) or VmCore.IsInt(P[0])) and
    ((P[1] = nil) or VmCore.IsInt(P[1]));
  Cnt := 0;
  Zero := nil;
  One := nil;
  if P[0] <> nil then
  begin
    if Fast then
      try
        Cnt := ASSize(P[0]);
      except
        Fast := False;
      end;
    LC := P[0];
  end
  else
  begin
    Zero := VmCore.NewInt(0);
    LC := Zero;
  end;
  if P[1] = nil then
  begin
    One := VmCore.NewInt(1);
    LS := One;
  end
  else
    LS := P[1];
  if Fast then
  begin
    try
      Step := VmCore.IntVal(VmCore.Ob(LS));
    except
      Step := -1;
    end;
    if Step <> 1 then
      Fast := False;
  end;
  if Fast then
    LC := nil
  else
    Cnt := High(Int64);
  LZ := TVmCount.Create(T);
  LZ.Cnt := Cnt;
  LZ.LongCnt := LC;
  LZ.LongStep := LS;
  Result := LZ;
  LZ.Track;
end;

function CountNext(S: TVmObj): TRef;
var
  LZ: TVmCount;
  Old, Stepped: TRef;
begin
  LZ := TVmCount(S);
  if LZ.Cnt = High(Int64) then
  begin
    Old := LZ.LongCnt;
    if Old = nil then
      Old := VmCore.NewInt(High(Int64));
    Stepped := VmCore.Binary(VmCore.Ob(Old), VmCore.Ob(LZ.LongStep), nbAdd);
    LZ.LongCnt := Stepped;
    Result := Old;
    Exit;
  end;
  Result := VmCore.NewInt(LZ.Cnt);
  Inc(LZ.Cnt);
end;

function CountRepr(S: TVmObj): TRef;
var
  LZ: TVmCount;
  Step: Int64;
  Name: string;
begin
  LZ := TVmCount(S);
  Name := ItShortName(LZ.Typ);
  if LZ.LongCnt = nil then
    Exit(VmCore.NewStr(Format('%s(%d)', [Name, LZ.Cnt])));
  if VmCore.IsInt(VmCore.Ob(LZ.LongStep)) then
  begin
    try
      Step := VmCore.IntVal(VmCore.Ob(LZ.LongStep));
    except
      Step := -1;
    end;
    if Step = 1 then
      Exit(VmCore.NewStr(Name + '(' +
        VmCore.ReprS(VmCore.Ob(LZ.LongCnt)) + ')'));
  end;
  Result := VmCore.NewStr(Name + '(' +
    VmCore.ReprS(VmCore.Ob(LZ.LongCnt)) + ', ' +
    VmCore.ReprS(VmCore.Ob(LZ.LongStep)) + ')');
end;

function CountReduce(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmCount;
begin
  ItNoArgs('count.__reduce__', A);
  PickleWarn;
  LZ := TVmCount(S);
  if LZ.Cnt = High(Int64) then
  begin
    { the C passes long_cnt to Py_BuildValue, which is NULL in the fast
      mode that starts at PY_SSIZE_T_MAX; that fails with a SystemError }
    if LZ.LongCnt = nil then
      raise VmCore.SystemErr('NULL object passed to Py_BuildValue');
    Result := ItReduce2(LZ.Typ, VmCore.Tuple2(VmCore.Ob(LZ.LongCnt),
      VmCore.Ob(LZ.LongStep)));
    Exit;
  end;
  Result := ItReduce2(LZ.Typ, VmCore.Tuple1(VmCore.Ob(VmCore.NewInt(LZ.Cnt))));
end;

{ ---- repeat ---- }

procedure TVmRepeat.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Element);
end;

procedure TVmRepeat.ClearRefs;
begin
  inherited ClearRefs;
  Element := nil;
end;

function RepeatNew(T: TVmType; const A: TArgs): TRef;
var
  RO: TVmRepeat;
  P: TObjs;
  Cnt: Int64;
  NArgs: Integer;
begin
  NArgs := A.N + A.NKw;
  P := ParseOldKw('repeat', A, ['object', 'times'], 1);
  Cnt := -1;
  if P[1] <> nil then
    Cnt := ASSize(P[1]);
  if (NArgs = 2) and (Cnt < 0) then
    Cnt := 0;
  RO := TVmRepeat.Create(T);
  RO.Element := P[0];
  RO.Cnt := Cnt;
  Result := RO;
  RO.Track;
end;

function RepeatNext(S: TVmObj): TRef;
var
  RO: TVmRepeat;
begin
  RO := TVmRepeat(S);
  if RO.Cnt = 0 then
    Exit(nil);
  if RO.Cnt > 0 then
    Dec(RO.Cnt);
  Result := RO.Element;
end;

function RepeatRepr(S: TVmObj): TRef;
var
  RO: TVmRepeat;
  Name: string;
begin
  RO := TVmRepeat(S);
  Name := ItShortName(RO.Typ);
  if RO.Cnt = -1 then
    Exit(VmCore.NewStr(Name + '(' +
      VmCore.ReprS(VmCore.Ob(RO.Element)) + ')'));
  Result := VmCore.NewStr(Format('%s(%s, %d)', [Name,
    VmCore.ReprS(VmCore.Ob(RO.Element)), RO.Cnt]));
end;

function RepeatLengthHint(S: TVmObj; const A: TArgs): TRef;
var
  RO: TVmRepeat;
begin
  ItNoArgs('repeat.__length_hint__', A);
  RO := TVmRepeat(S);
  if RO.Cnt = -1 then
    raise VmCore.TypeErr('len() of unsized object');
  Result := VmCore.NewInt(RO.Cnt);
end;

function RepeatReduce(S: TVmObj; const A: TArgs): TRef;
var
  RO: TVmRepeat;
  Refs: TRefs;
begin
  ItNoArgs('repeat.__reduce__', A);
  PickleWarn;
  RO := TVmRepeat(S);
  if RO.Cnt >= 0 then
  begin
    SetLength(Refs, 2);
    Refs[0] := RO.Element;
    Refs[1] := VmCore.NewInt(RO.Cnt);
    Result := ItReduce2(RO.Typ, VmCore.NewTuple(Refs));
    Exit;
  end;
  Result := ItReduce2(RO.Typ, VmCore.Tuple1(VmCore.Ob(RO.Element)));
end;

{ ---- zip_longest ---- }

procedure TVmZipLongest.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, ItTuple);
  VmCore.PyVisit(V, Result);
  VmCore.PyVisit(V, FillValue);
end;

procedure TVmZipLongest.ClearRefs;
begin
  inherited ClearRefs;
  ItTuple := nil;
  Result := nil;
  FillValue := nil;
end;

function ZipLongestNew(T: TVmType; const A: TArgs): TRef;
var
  LZ: TVmZipLongest;
  Refs: TRefs;
  Fill: TVmObj;
  ItT, ResT: TRef;
  I: Integer;
begin
  Fill := VmCore.NoneO;
  if A.NKw > 0 then
  begin
    if (A.NKw = 1) and (VmCore.SOf(A.Kw.Item(0)) = 'fillvalue') then
      Fill := A.Arg(A.N)
    else
      raise VmCore.TypeErr('zip_longest() got an unexpected keyword ' +
        'argument');
  end;
  SetLength(Refs, A.N);
  for I := 0 to A.N - 1 do
    Refs[I] := VmCore.Iter(A.Arg(I));
  ItT := VmCore.NewTuple(Refs);
  { NewTuple keeps the array, so a fresh one is needed for the result }
  Refs := nil;
  SetLength(Refs, A.N);
  for I := 0 to A.N - 1 do
    Refs[I] := VmCore.None;
  ResT := VmCore.NewTuple(Refs);
  LZ := TVmZipLongest.Create(T);
  LZ.ItTuple := ItT;
  LZ.TupleSize := A.N;
  LZ.NumActive := A.N;
  LZ.Result := ResT;
  LZ.FillValue := Fill;
  Result := LZ;
  LZ.Track;
end;

function ZipLongestNext(S: TVmObj): TRef;
var
  LZ: TVmZipLongest;
  Res: TVmTuple;
  Its: TVmTuple;
  Item: TRef;
  Refs: TRefs;
  I: Integer;
  Reuse: Boolean;
begin
  LZ := TVmZipLongest(S);
  if LZ.TupleSize = 0 then
    Exit(nil);
  if LZ.NumActive = 0 then
    Exit(nil);
  Res := TVmTuple(VmCore.Ob(LZ.Result));
  Reuse := Res.RefCount = 1;
  Its := TVmTuple(VmCore.Ob(LZ.ItTuple));
  if not Reuse then
    SetLength(Refs, LZ.TupleSize);
  for I := 0 to LZ.TupleSize - 1 do
  begin
    if Its.A[I] = nil then
      Item := LZ.FillValue
    else
    begin
      Item := nil;
      try
        Item := NextOrNil(VmCore.Ob(Its.A[I]));
      except
        LZ.NumActive := 0;
        raise;
      end;
      if Item = nil then
      begin
        Dec(LZ.NumActive);
        if LZ.NumActive = 0 then
          Exit(nil);
        Item := LZ.FillValue;
        Its.A[I] := nil;
      end;
    end;
    if Reuse then
      Res.A[I] := Item
    else
      Refs[I] := Item;
  end;
  if Reuse then
    Result := LZ.Result
  else
    Result := VmCore.NewTuple(Refs);
end;

function ZipLongestReduce(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmZipLongest;
  Its: TVmTuple;
  Refs: TRefs;
  I: Integer;
begin
  ItNoArgs('zip_longest.__reduce__', A);
  PickleWarn;
  LZ := TVmZipLongest(S);
  Its := TVmTuple(VmCore.Ob(LZ.ItTuple));
  SetLength(Refs, Its.Count);
  for I := 0 to Its.Count - 1 do
    if Its.A[I] = nil then
      Refs[I] := VmCore.NewTuple(nil)
    else
      Refs[I] := Its.A[I];
  Result := ItReduce3(LZ.Typ, VmCore.NewTuple(Refs), LZ.FillValue);
end;

function ZipLongestSetState(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmZipLongest;
begin
  ItOneArg('zip_longest.__setstate__', A);
  PickleWarn;
  LZ := TVmZipLongest(S);
  LZ.FillValue := A.Arg(0);
  Result := VmCore.None;
end;

{ ---- groupby ---- }

procedure TVmGrouper.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Parent);
  VmCore.PyVisit(V, TgtKey);
end;

procedure TVmGrouper.ClearRefs;
begin
  inherited ClearRefs;
  Parent := nil;
  TgtKey := nil;
end;

procedure TVmGroupBy.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, It);
  VmCore.PyVisit(V, KeyFunc);
  VmCore.PyVisit(V, TgtKey);
  VmCore.PyVisit(V, CurrKey);
  VmCore.PyVisit(V, CurrValue);
  { CurrGrouper is borrowed and is not visited, as in C }
end;

procedure TVmGroupBy.ClearRefs;
begin
  inherited ClearRefs;
  It := nil;
  KeyFunc := nil;
  TgtKey := nil;
  CurrKey := nil;
  CurrValue := nil;
  CurrGrouper := nil;
end;

{ groupby_step: read the next value and its key; False at the end }
function GroupByStep(GB: TVmGroupBy): Boolean;
var
  NewValue, NewKey: TRef;
begin
  NewValue := NextOrNil(VmCore.Ob(GB.It));
  if NewValue = nil then
    Exit(False);
  if VmCore.Ob(GB.KeyFunc) = VmCore.NoneO then
    NewKey := NewValue
  else
    NewKey := VmCore.Call1(VmCore.Ob(GB.KeyFunc), VmCore.Ob(NewValue));
  GB.CurrValue := NewValue;
  GB.CurrKey := NewKey;
  Result := True;
end;

{ _grouper_create: a grouper of the module type over a groupby }
function GrouperCreate(GB: TVmGroupBy; TgtKey: TVmObj): TRef;
var
  GR: TVmGrouper;
begin
  GR := TVmGrouper.Create(tyGrouper);
  GR.Parent := GB;
  GR.TgtKey := TgtKey;
  GB.CurrGrouper := GR;
  Result := GR;
  GR.Track;
end;

function GroupByNew(T: TVmType; const A: TArgs): TRef;
var
  GB: TVmGroupBy;
  P: TObjs;
  It: TRef;
begin
  P := VmCore.ParseKw('groupby', A, ['iterable', 'key'], 1);
  It := VmCore.Iter(P[0]);
  GB := TVmGroupBy.Create(T);
  GB.It := It;
  if P[1] = nil then
    GB.KeyFunc := VmCore.None
  else
    GB.KeyFunc := P[1];
  Result := GB;
  GB.Track;
end;

function GroupByNext(S: TVmObj): TRef;
var
  GB: TVmGroupBy;
  Grouper: TRef;
begin
  GB := TVmGroupBy(S);
  GB.CurrGrouper := nil;
  while True do
  begin
    if GB.CurrKey = nil then
      { pass }
    else if GB.TgtKey = nil then
      Break
    else if not VmCore.CompareBool(VmCore.Ob(GB.TgtKey),
      VmCore.Ob(GB.CurrKey), opEq) then
      Break;
    if not GroupByStep(GB) then
      Exit(nil);
  end;
  GB.TgtKey := GB.CurrKey;
  Grouper := GrouperCreate(GB, VmCore.Ob(GB.TgtKey));
  Result := VmCore.Tuple2(VmCore.Ob(GB.CurrKey), VmCore.Ob(Grouper));
end;

function GroupByReduce(S: TVmObj; const A: TArgs): TRef;
var
  GB: TVmGroupBy;
  Args: TRef;
  Refs: TRefs;
begin
  ItNoArgs('groupby.__reduce__', A);
  PickleWarn;
  GB := TVmGroupBy(S);
  SetLength(Refs, 2);
  Refs[0] := GB.It;
  Refs[1] := GB.KeyFunc;
  Args := VmCore.NewTuple(Refs);
  Refs := nil;
  if (GB.TgtKey <> nil) and (GB.CurrKey <> nil) and
    (GB.CurrValue <> nil) then
  begin
    SetLength(Refs, 3);
    Refs[0] := GB.CurrKey;
    Refs[1] := GB.CurrValue;
    Refs[2] := GB.TgtKey;
    Result := ItReduce3(GB.Typ, Args, VmCore.NewTuple(Refs));
    Exit;
  end;
  Result := ItReduce2(GB.Typ, Args);
end;

function GroupBySetState(S: TVmObj; const A: TArgs): TRef;
var
  GB: TVmGroupBy;
  T: TVmTuple;
begin
  ItOneArg('groupby.__setstate__', A);
  PickleWarn;
  GB := TVmGroupBy(S);
  if not VmCore.IsTuple(A.Arg(0)) then
    raise VmCore.TypeErr('state is not a tuple');
  T := VmCore.TupleOf(A.Arg(0));
  ItParseCount(3, 3, T.Count);
  GB.CurrKey := T.Item(0);
  GB.CurrValue := T.Item(1);
  GB.TgtKey := T.Item(2);
  Result := VmCore.None;
end;

{ ---- _grouper ---- }

function GrouperNew(T: TVmType; const A: TArgs): TRef;
begin
  VmCore.CheckPos('_grouper', A, 2, 2);
  if not (A.Arg(0) is TVmGroupBy) then
    raise VmCore.TypeErr('_grouper() argument 1 must be ' +
      tyGroupBy.Name + ', not ' + A.Arg(0).Typ.Name);
  Result := GrouperCreate(TVmGroupBy(A.Arg(0)), A.Arg(1));
end;

function GrouperNext(S: TVmObj): TRef;
var
  GR: TVmGrouper;
  GB: TVmGroupBy;
begin
  GR := TVmGrouper(S);
  GB := TVmGroupBy(VmCore.Ob(GR.Parent));
  if GB.CurrGrouper <> GR then
    Exit(nil);
  if GB.CurrValue = nil then
    if not GroupByStep(GB) then
      Exit(nil);
  if not VmCore.CompareBool(VmCore.Ob(GR.TgtKey),
    VmCore.Ob(GB.CurrKey), opEq) then
    Exit(nil);
  Result := GB.CurrValue;
  GB.CurrValue := nil;
  GB.CurrKey := nil;
end;

function GrouperReduce(S: TVmObj; const A: TArgs): TRef;
var
  GR: TVmGrouper;
  GB: TVmGroupBy;
  M, F: TRef;
  Refs: TRefs;
begin
  ItNoArgs('_grouper.__reduce__', A);
  PickleWarn;
  GR := TVmGrouper(S);
  GB := TVmGroupBy(VmCore.Ob(GR.Parent));
  if GB.CurrGrouper <> GR then
  begin
    { Py_BuildValue("N(())", iter): (iter, ((),)) }
    M := VmCore.ImportModule('builtins');
    F := VmCore.GetAttrS(VmCore.Ob(M), 'iter');
    Result := VmCore.Tuple2(VmCore.Ob(F),
      VmCore.Ob(VmCore.Tuple1(VmCore.Ob(VmCore.EmptyTuple))));
    Exit;
  end;
  SetLength(Refs, 2);
  Refs[0] := GR.Parent;
  Refs[1] := GR.TgtKey;
  Result := ItReduce2(GR.Typ, VmCore.NewTuple(Refs));
end;

{ ---- _tee_dataobject ---- }

procedure TVmTeeData.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, It);
  for I := 0 to NumRead - 1 do
    VmCore.PyVisit(V, Values[I]);
  VmCore.PyVisit(V, NextLink);
end;

procedure TVmTeeData.ClearRefs;
var
  I: Integer;
begin
  inherited ClearRefs;
  It := nil;
  for I := 0 to 56 do
    Values[I] := nil;
  NextLink := nil;
  NumRead := 0;
end;

{ teedataobject_newinternal: a data object over an iterator }
function TeeDataNewInternal(It: TRef): TRef;
var
  TD: TVmTeeData;
begin
  TD := TVmTeeData.Create(tyTeeData);
  TD.It := It;
  TD.NumRead := 0;
  TD.Running := False;
  TD.NextLink := nil;
  Result := TD;
  TD.Track;
end;

{ teedataobject_jumplink: the next link, made when there is none }
function TeeDataJumpLink(TD: TVmTeeData): TRef;
begin
  if TD.NextLink = nil then
    TD.NextLink := TeeDataNewInternal(TD.It);
  Result := TD.NextLink;
end;

{ teedataobject_getitem: the value at I, read from the iterator when I
  is the lead }
function TeeDataGetItem(TD: TVmTeeData; I: Integer): TRef;
var
  Value: TRef;
begin
  if I < TD.NumRead then
    Exit(TD.Values[I]);
  if TD.Running then
    raise VmCore.RuntimeErr('cannot re-enter the tee iterator');
  TD.Running := True;
  try
    Value := NextOrNil(VmCore.Ob(TD.It));
  finally
    TD.Running := False;
  end;
  if Value = nil then
    Exit(nil);
  Inc(TD.NumRead);
  TD.Values[I] := Value;
  Result := Value;
end;

function TeeDataNew(T: TVmType; const A: TArgs): TRef;
var
  TD: TVmTeeData;
  L: TVmList;
  R: TRef;
  Len, I: Integer;
  Next: TVmObj;
begin
  VmCore.CheckPos('teedataobject', A, 3, 3);
  if not VmCore.IsList(A.Arg(1)) then
    raise VmCore.TypeErr('teedataobject() argument 2 must be list, not ' +
      A.Arg(1).Typ.Name);
  L := TVmList(A.Arg(1));
  Len := L.Count;
  Next := A.Arg(2);
  if Len > 57 then
    raise VmCore.ValueErr('Invalid arguments');
  if Len = 57 then
  begin
    if (Next <> VmCore.NoneO) and (Next.Typ <> tyTeeData) then
      raise VmCore.ValueErr('Invalid arguments');
  end
  else if Next <> VmCore.NoneO then
    raise VmCore.ValueErr('Invalid arguments');
  R := TeeDataNewInternal(A.Arg(0));
  TD := TVmTeeData(VmCore.Ob(R));
  for I := 0 to Len - 1 do
    TD.Values[I] := L.A[I];
  TD.NumRead := Len;
  if (Len = 57) and (Next <> VmCore.NoneO) then
    TD.NextLink := Next;
  Result := R;
end;

function TeeDataReduce(S: TVmObj; const A: TArgs): TRef;
var
  TD: TVmTeeData;
  Values: TRef;
  Refs: TRefs;
  I: Integer;
begin
  ItNoArgs('_tee_dataobject.__reduce__', A);
  PickleWarn;
  TD := TVmTeeData(S);
  SetLength(Refs, TD.NumRead);
  for I := 0 to TD.NumRead - 1 do
    Refs[I] := TD.Values[I];
  Values := VmCore.ListOf(Refs);
  SetLength(Refs, 3);
  Refs[0] := TD.It;
  Refs[1] := Values;
  if TD.NextLink = nil then
    Refs[2] := VmCore.None
  else
    Refs[2] := TD.NextLink;
  Result := ItReduce2(TD.Typ, VmCore.NewTuple(Refs));
end;

{ ---- _tee ---- }

procedure TVmTee.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, DataObj);
end;

procedure TVmTee.ClearRefs;
begin
  inherited ClearRefs;
  DataObj := nil;
end;

{ a tee of the type over a data object }
function TeeNewWith(T: TVmType; DataObj: TRef): TRef;
var
  TE: TVmTee;
begin
  TE := TVmTee.Create(T);
  TE.DataObj := DataObj;
  TE.Index := 0;
  Result := TE;
  TE.Track;
end;

{ tee_copy: a new tee of the same type, sharing the data object }
function TeeCopy(TE: TVmTee): TRef;
var
  NT: TVmTee;
begin
  NT := TVmTee.Create(TE.Typ);
  NT.DataObj := TE.DataObj;
  NT.Index := TE.Index;
  Result := NT;
  NT.Track;
end;

{ tee_fromiterable: a tee over the iterator of an iterable; a tee
  itself is copied }
function TeeFromIterable(X: TVmObj): TRef;
var
  It: TRef;
begin
  It := VmCore.Iter(X);
  if VmCore.Ob(It) is TVmTee then
    Exit(TeeCopy(TVmTee(VmCore.Ob(It))));
  Result := TeeNewWith(tyTee, TeeDataNewInternal(It));
end;

function TeeNew(T: TVmType; const A: TArgs): TRef;
begin
  VmCore.CheckPos('_tee', A, 1, 1);
  Result := TeeFromIterable(A.Arg(0));
end;

function TeeNext(S: TVmObj): TRef;
var
  TE: TVmTee;
  Link, Value: TRef;
begin
  TE := TVmTee(S);
  if TE.Index >= 57 then
  begin
    Link := TeeDataJumpLink(TVmTeeData(VmCore.Ob(TE.DataObj)));
    TE.DataObj := Link;
    TE.Index := 0;
  end;
  Value := TeeDataGetItem(TVmTeeData(VmCore.Ob(TE.DataObj)), TE.Index);
  if Value = nil then
    Exit(nil);
  Inc(TE.Index);
  Result := Value;
end;

function TeeCopyM(S: TVmObj; const A: TArgs): TRef;
begin
  ItNoArgs('_tee.__copy__', A);
  Result := TeeCopy(TVmTee(S));
end;

function TeeReduce(S: TVmObj; const A: TArgs): TRef;
var
  TE: TVmTee;
  Refs: TRefs;
begin
  ItNoArgs('_tee.__reduce__', A);
  PickleWarn;
  TE := TVmTee(S);
  SetLength(Refs, 1);
  Refs[0] := VmCore.NewTuple(nil);
  Result := ItReduce3(TE.Typ, VmCore.NewTuple(Refs),
    VmCore.Tuple2(VmCore.Ob(TE.DataObj),
      VmCore.Ob(VmCore.NewInt(TE.Index))));
end;

function TeeSetState(S: TVmObj; const A: TArgs): TRef;
var
  TE: TVmTee;
  T: TVmTuple;
  TD: TVmObj;
  Index: Integer;
begin
  ItOneArg('_tee.__setstate__', A);
  PickleWarn;
  TE := TVmTee(S);
  if not VmCore.IsTuple(A.Arg(0)) then
    raise VmCore.TypeErr('state is not a tuple');
  T := VmCore.TupleOf(A.Arg(0));
  ItParseCount(2, 2, T.Count);
  TD := T.Item(0);
  if not (TD is TVmTeeData) then
    ItConvErr(1, tyTeeData.Name, TD);
  Index := ItAsInt(T.Item(1));
  if (Index < 0) or (Index > 57) then
    raise VmCore.ValueErr('Index out of range');
  TE.DataObj := TD;
  TE.Index := Index;
  Result := VmCore.None;
end;

{ the module function tee }
function ItertoolsTee(S: TVmObj; const A: TArgs): TRef;
var
  N, I: Int64;
  T1: TRef;
  Refs: TRefs;
begin
  VmCore.CheckNoKw('itertools.tee', A);
  VmCore.CheckPos('tee', A, 1, 2);
  N := 2;
  if A.N = 2 then
    N := ASSize(A.Arg(1));
  if N < 0 then
    raise VmCore.ValueErr('n must be >= 0');
  SetLength(Refs, N);
  if N = 0 then
    Exit(VmCore.NewTuple(Refs));
  T1 := TeeFromIterable(A.Arg(0));
  Refs[0] := T1;
  for I := 1 to N - 1 do
  begin
    T1 := TeeCopy(TVmTee(VmCore.Ob(T1)));
    Refs[I] := T1;
  end;
  Result := VmCore.NewTuple(Refs);
end;

{ ---- product ---- }

procedure TVmProduct.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Pools);
  VmCore.PyVisit(V, Result);
end;

procedure TVmProduct.ClearRefs;
begin
  inherited ClearRefs;
  Pools := nil;
  Result := nil;
  Indices := nil;
end;

{ A with only its keyword arguments, as product parses them }
function OnlyKw(const A: TArgs): TArgs;
begin
  Result.P := @A.P[A.N];
  Result.N := 0;
  Result.Kw := A.Kw;
end;

function ProductNew(T: TVmType; const A: TArgs): TRef;
var
  LZ: TVmProduct;
  P: TObjs;
  Refs: TRefs;
  Pools: TRef;
  Rep, NArgs, NPools, I: Int64;
begin
  Rep := 1;
  if A.NKw > 0 then
  begin
    P := ParseOldKw('product', OnlyKw(A), ['repeat'], 0);
    if P[0] <> nil then
      Rep := ASSize(P[0]);
    if Rep < 0 then
      raise VmCore.ValueErr('repeat argument cannot be negative');
  end;
  if Rep = 0 then
    NArgs := 0
  else
  begin
    NArgs := A.N;
    if NArgs > (High(Int64) div 8) div Rep then
      raise VmCore.OverflowErr('repeat argument too large');
  end;
  NPools := NArgs * Rep;
  SetLength(Refs, NPools);
  I := 0;
  while I < NArgs do
  begin
    Refs[I] := VmCore.NewTuple(VmCore.ToRefs(A.Arg(I)));
    Inc(I);
  end;
  while I < NPools do
  begin
    Refs[I] := Refs[I - NArgs];
    Inc(I);
  end;
  Pools := VmCore.NewTuple(Refs);
  LZ := TVmProduct.Create(T);
  LZ.Pools := Pools;
  SetLength(LZ.Indices, NPools);
  for I := 0 to NPools - 1 do
    LZ.Indices[I] := 0;
  LZ.Result := nil;
  LZ.Stopped := False;
  Result := LZ;
  LZ.Track;
end;

function ProductNext(S: TVmObj): TRef;
var
  LZ: TVmProduct;
  Pools, Res, Pool: TVmTuple;
  Refs: TRefs;
  R: TRef;
  NPools, I: Int64;
begin
  LZ := TVmProduct(S);
  if LZ.Stopped then
    Exit(nil);
  Pools := TVmTuple(VmCore.Ob(LZ.Pools));
  NPools := Pools.Count;
  if LZ.Result = nil then
  begin
    { the first pass returns the first element of each pool }
    SetLength(Refs, NPools);
    R := VmCore.NewTuple(Refs);
    LZ.Result := R;
    Res := TVmTuple(VmCore.Ob(R));
    for I := 0 to NPools - 1 do
    begin
      Pool := TVmTuple(VmCore.Ob(Pools.A[I]));
      if Pool.Count = 0 then
      begin
        LZ.Stopped := True;
        Exit(nil);
      end;
      Res.A[I] := Pool.A[0];
    end;
    Exit(R);
  end;
  Res := TVmTuple(VmCore.Ob(LZ.Result));
  if Res.RefCount > 1 then
  begin
    { copy the previous result tuple when the caller still holds it }
    SetLength(Refs, NPools);
    for I := 0 to NPools - 1 do
      Refs[I] := Res.A[I];
    R := VmCore.NewTuple(Refs);
    LZ.Result := R;
    Res := TVmTuple(VmCore.Ob(R));
  end;
  I := NPools - 1;
  while I >= 0 do
  begin
    Pool := TVmTuple(VmCore.Ob(Pools.A[I]));
    Inc(LZ.Indices[I]);
    if LZ.Indices[I] = Pool.Count then
    begin
      LZ.Indices[I] := 0;
      Res.A[I] := Pool.A[0];
      Dec(I);
    end
    else
    begin
      Res.A[I] := Pool.A[LZ.Indices[I]];
      Break;
    end;
  end;
  if I < 0 then
  begin
    LZ.Stopped := True;
    Exit(nil);
  end;
  Result := LZ.Result;
end;

function ProductReduce(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmProduct;
  Pools: TVmTuple;
  Refs: TRefs;
  I: Int64;
begin
  ItNoArgs('product.__reduce__', A);
  PickleWarn;
  LZ := TVmProduct(S);
  if LZ.Stopped then
    Exit(ItReduce2(LZ.Typ,
      VmCore.Tuple1(VmCore.Ob(VmCore.EmptyTuple))));
  Pools := TVmTuple(VmCore.Ob(LZ.Pools));
  if LZ.Result = nil then
    Exit(VmCore.Tuple2(LZ.Typ, VmCore.Ob(LZ.Pools)));
  SetLength(Refs, Pools.Count);
  for I := 0 to Pools.Count - 1 do
    Refs[I] := VmCore.NewInt(LZ.Indices[I]);
  Result := ItReduce3(LZ.Typ, LZ.Pools, VmCore.NewTuple(Refs));
end;

function ProductSetState(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmProduct;
  Pools, Pool, State: TVmTuple;
  Refs: TRefs;
  R: TRef;
  N, I, Index, PoolSize: Int64;
begin
  ItOneArg('product.__setstate__', A);
  PickleWarn;
  LZ := TVmProduct(S);
  Pools := TVmTuple(VmCore.Ob(LZ.Pools));
  N := Pools.Count;
  if not VmCore.IsTuple(A.Arg(0)) then
    raise VmCore.ValueErr('invalid arguments');
  State := VmCore.TupleOf(A.Arg(0));
  if State.Count <> N then
    raise VmCore.ValueErr('invalid arguments');
  for I := 0 to N - 1 do
  begin
    Index := ItLongAsSsize(State.Item(I));
    Pool := TVmTuple(VmCore.Ob(Pools.A[I]));
    PoolSize := Pool.Count;
    if PoolSize = 0 then
    begin
      LZ.Stopped := True;
      Exit(VmCore.None);
    end;
    if Index < 0 then
      Index := 0
    else if Index > PoolSize - 1 then
      Index := PoolSize - 1;
    LZ.Indices[I] := Index;
  end;
  SetLength(Refs, N);
  for I := 0 to N - 1 do
  begin
    Pool := TVmTuple(VmCore.Ob(Pools.A[I]));
    Refs[I] := Pool.A[LZ.Indices[I]];
  end;
  R := VmCore.NewTuple(Refs);
  LZ.Result := R;
  Result := VmCore.None;
end;

function ProductSizeof(S: TVmObj; const A: TArgs): TRef;
var
  LZ: TVmProduct;
begin
  ItNoArgs('product.__sizeof__', A);
  LZ := TVmProduct(S);
  Result := VmCore.NewInt(48 + 8 * Int64(
    TVmTuple(VmCore.Ob(LZ.Pools)).Count));
end;

{ ---- combinations and combinations_with_replacement ---- }

procedure TVmComb.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Pool);
  VmCore.PyVisit(V, Result);
end;

procedure TVmComb.ClearRefs;
begin
  inherited ClearRefs;
  Pool := nil;
  Result := nil;
  Indices := nil;
end;

function CombinationsNew(T: TVmType; const A: TArgs): TRef;
var
  CO: TVmComb;
  P: TObjs;
  Pool: TRef;
  N, R, I: Int64;
begin
  ItAtMost('combinations', A, 2);
  P := VmCore.ParseKw('combinations', A, ['iterable', 'r'], 2);
  R := ASSize(P[1]);
  Pool := VmCore.NewTuple(VmCore.ToRefs(P[0]));
  N := TVmTuple(VmCore.Ob(Pool)).Count;
  if R < 0 then
    raise VmCore.ValueErr('r must be non-negative');
  CO := TVmComb.Create(T);
  CO.Pool := Pool;
  SetLength(CO.Indices, R);
  for I := 0 to R - 1 do
    CO.Indices[I] := I;
  CO.Result := nil;
  CO.R := R;
  CO.Stopped := R > N;
  Result := CO;
  CO.Track;
end;

function CwrNew(T: TVmType; const A: TArgs): TRef;
var
  CO: TVmComb;
  P: TObjs;
  Pool: TRef;
  N, R, I: Int64;
begin
  ItAtMost('combinations_with_replacement', A, 2);
  P := VmCore.ParseKw('combinations_with_replacement', A,
    ['iterable', 'r'], 2);
  R := ASSize(P[1]);
  Pool := VmCore.NewTuple(VmCore.ToRefs(P[0]));
  N := TVmTuple(VmCore.Ob(Pool)).Count;
  if R < 0 then
    raise VmCore.ValueErr('r must be non-negative');
  CO := TVmComb.Create(T);
  CO.Pool := Pool;
  SetLength(CO.Indices, R);
  for I := 0 to R - 1 do
    CO.Indices[I] := 0;
  CO.Result := nil;
  CO.R := R;
  CO.Stopped := (N = 0) and (R <> 0);
  Result := CO;
  CO.Track;
end;

{ the result tuple of a combinations object, copied when the caller
  still holds the previous one }
function CombResult(CO: TVmComb; R2: Int64): TVmTuple;
var
  Refs: TRefs;
  R: TRef;
  Res: TVmTuple;
  I: Int64;
begin
  Res := TVmTuple(VmCore.Ob(CO.Result));
  if Res.RefCount > 1 then
  begin
    SetLength(Refs, R2);
    for I := 0 to R2 - 1 do
      Refs[I] := Res.A[I];
    R := VmCore.NewTuple(Refs);
    CO.Result := R;
    Res := TVmTuple(VmCore.Ob(R));
  end;
  Result := Res;
end;

function CombinationsNext(S: TVmObj): TRef;
var
  CO: TVmComb;
  Pool, Res: TVmTuple;
  Refs: TRefs;
  R: TRef;
  N, R2, I, J: Int64;
begin
  CO := TVmComb(S);
  if CO.Stopped then
    Exit(nil);
  Pool := TVmTuple(VmCore.Ob(CO.Pool));
  N := Pool.Count;
  R2 := CO.R;
  if CO.Result = nil then
  begin
    SetLength(Refs, R2);
    R := VmCore.NewTuple(Refs);
    CO.Result := R;
    Res := TVmTuple(VmCore.Ob(R));
    for I := 0 to R2 - 1 do
      Res.A[I] := Pool.A[CO.Indices[I]];
    Exit(R);
  end;
  Res := CombResult(CO, R2);
  I := R2 - 1;
  while (I >= 0) and (CO.Indices[I] = I + N - R2) do
    Dec(I);
  if I < 0 then
  begin
    CO.Stopped := True;
    Exit(nil);
  end;
  Inc(CO.Indices[I]);
  for J := I + 1 to R2 - 1 do
    CO.Indices[J] := CO.Indices[J - 1] + 1;
  for J := I to R2 - 1 do
    Res.A[J] := Pool.A[CO.Indices[J]];
  Result := CO.Result;
end;

function CwrNext(S: TVmObj): TRef;
var
  CO: TVmComb;
  Pool, Res: TVmTuple;
  Refs: TRefs;
  R, Elem: TRef;
  N, R2, I, Index: Int64;
begin
  CO := TVmComb(S);
  if CO.Stopped then
    Exit(nil);
  Pool := TVmTuple(VmCore.Ob(CO.Pool));
  N := Pool.Count;
  R2 := CO.R;
  if CO.Result = nil then
  begin
    SetLength(Refs, R2);
    R := VmCore.NewTuple(Refs);
    CO.Result := R;
    Res := TVmTuple(VmCore.Ob(R));
    if N > 0 then
    begin
      Elem := Pool.A[0];
      for I := 0 to R2 - 1 do
        Res.A[I] := Elem;
    end;
    Exit(R);
  end;
  Res := CombResult(CO, R2);
  I := R2 - 1;
  while (I >= 0) and (CO.Indices[I] = N - 1) do
    Dec(I);
  if I < 0 then
  begin
    CO.Stopped := True;
    Exit(nil);
  end;
  Index := CO.Indices[I] + 1;
  Elem := Pool.A[Index];
  while I < R2 do
  begin
    CO.Indices[I] := Index;
    Res.A[I] := Elem;
    Inc(I);
  end;
  Result := CO.Result;
end;

function CombReduce(S: TVmObj; const A: TArgs; const Qual: string): TRef;
var
  CO: TVmComb;
  Refs: TRefs;
  Args: TRef;
  I: Int64;
begin
  ItNoArgs(Qual + '.__reduce__', A);
  PickleWarn;
  CO := TVmComb(S);
  if CO.Result = nil then
  begin
    SetLength(Refs, 2);
    Refs[0] := CO.Pool;
    Refs[1] := VmCore.NewInt(CO.R);
    Exit(ItReduce2(CO.Typ, VmCore.NewTuple(Refs)));
  end;
  if CO.Stopped then
  begin
    SetLength(Refs, 2);
    Refs[0] := VmCore.EmptyTuple;
    Refs[1] := VmCore.NewInt(CO.R);
    Exit(ItReduce2(CO.Typ, VmCore.NewTuple(Refs)));
  end;
  SetLength(Refs, 2);
  Refs[0] := CO.Pool;
  Refs[1] := VmCore.NewInt(CO.R);
  Args := VmCore.NewTuple(Refs);
  Refs := nil;
  SetLength(Refs, CO.R);
  for I := 0 to CO.R - 1 do
    Refs[I] := VmCore.NewInt(CO.Indices[I]);
  Result := ItReduce3(CO.Typ, Args, VmCore.NewTuple(Refs));
end;

function CombinationsReduce(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CombReduce(S, A, 'combinations');
end;

function CwrReduce(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CombReduce(S, A, 'combinations_with_replacement');
end;

function CombSetState(S: TVmObj; const A: TArgs; const Qual: string;
  Cwr: Boolean): TRef;
var
  CO: TVmComb;
  Pool, State: TVmTuple;
  Refs: TRefs;
  R: TRef;
  N, I, Index, Max: Int64;
begin
  ItOneArg(Qual + '.__setstate__', A);
  PickleWarn;
  CO := TVmComb(S);
  Pool := TVmTuple(VmCore.Ob(CO.Pool));
  N := Pool.Count;
  if not VmCore.IsTuple(A.Arg(0)) then
    raise VmCore.ValueErr('invalid arguments');
  State := VmCore.TupleOf(A.Arg(0));
  if State.Count <> CO.R then
    raise VmCore.ValueErr('invalid arguments');
  for I := 0 to CO.R - 1 do
  begin
    Index := ItLongAsSsize(State.Item(I));
    if Cwr then
    begin
      if Index < 0 then
        Index := 0
      else if Index > N - 1 then
        Index := N - 1;
    end
    else
    begin
      Max := I + N - CO.R;
      if Index > Max then
        Index := Max;
      if Index < 0 then
        Index := 0;
    end;
    CO.Indices[I] := Index;
  end;
  SetLength(Refs, CO.R);
  for I := 0 to CO.R - 1 do
  begin
    { the C reads the pool out of bounds here when it is empty and
      crashes; the port raises instead }
    if (CO.Indices[I] < 0) or (CO.Indices[I] >= N) then
      raise VmCore.ValueErr('invalid arguments');
    Refs[I] := Pool.A[CO.Indices[I]];
  end;
  R := VmCore.NewTuple(Refs);
  CO.Result := R;
  Result := VmCore.None;
end;

function CombinationsSetState(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CombSetState(S, A, 'combinations', False);
end;

function CwrSetState(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CombSetState(S, A, 'combinations_with_replacement', True);
end;

function CombSizeof(S: TVmObj; const A: TArgs; const Qual: string): TRef;
var
  CO: TVmComb;
begin
  ItNoArgs(Qual + '.__sizeof__', A);
  CO := TVmComb(S);
  Result := VmCore.NewInt(56 + 8 * CO.R);
end;

function CombinationsSizeof(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CombSizeof(S, A, 'combinations');
end;

function CwrSizeof(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CombSizeof(S, A, 'combinations_with_replacement');
end;

{ ---- permutations ---- }

procedure TVmPerm.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Pool);
  VmCore.PyVisit(V, Result);
end;

procedure TVmPerm.ClearRefs;
begin
  inherited ClearRefs;
  Pool := nil;
  Result := nil;
  Indices := nil;
  Cycles := nil;
end;

function PermNew(T: TVmType; const A: TArgs): TRef;
var
  PO: TVmPerm;
  P: TObjs;
  Pool: TRef;
  RObj: TVmObj;
  N, R, I: Int64;
begin
  P := VmCore.ParseKw('permutations', A, ['iterable', 'r'], 1);
  Pool := VmCore.NewTuple(VmCore.ToRefs(P[0]));
  N := TVmTuple(VmCore.Ob(Pool)).Count;
  R := N;
  RObj := P[1];
  if (RObj <> nil) and (RObj <> VmCore.NoneO) then
  begin
    if not VmCore.IsInt(RObj) then
      raise VmCore.TypeErr('Expected int as r');
    R := ItLongAsSsize(RObj);
  end;
  if R < 0 then
    raise VmCore.ValueErr('r must be non-negative');
  PO := TVmPerm.Create(T);
  PO.Pool := Pool;
  SetLength(PO.Indices, N);
  for I := 0 to N - 1 do
    PO.Indices[I] := I;
  SetLength(PO.Cycles, R);
  for I := 0 to R - 1 do
    PO.Cycles[I] := N - I;
  PO.Result := nil;
  PO.R := R;
  PO.Stopped := R > N;
  Result := PO;
  PO.Track;
end;

function PermNext(S: TVmObj): TRef;
var
  PO: TVmPerm;
  Pool, Res: TVmTuple;
  Refs: TRefs;
  R: TRef;
  N, R2, I, J, K, Index: Int64;
begin
  PO := TVmPerm(S);
  if PO.Stopped then
    Exit(nil);
  Pool := TVmTuple(VmCore.Ob(PO.Pool));
  N := Pool.Count;
  R2 := PO.R;
  if PO.Result = nil then
  begin
    SetLength(Refs, R2);
    R := VmCore.NewTuple(Refs);
    PO.Result := R;
    Res := TVmTuple(VmCore.Ob(R));
    for I := 0 to R2 - 1 do
      Res.A[I] := Pool.A[PO.Indices[I]];
    Exit(R);
  end;
  if N = 0 then
  begin
    PO.Stopped := True;
    Exit(nil);
  end;
  Res := TVmTuple(VmCore.Ob(PO.Result));
  if Res.RefCount > 1 then
  begin
    SetLength(Refs, R2);
    for I := 0 to R2 - 1 do
      Refs[I] := Res.A[I];
    R := VmCore.NewTuple(Refs);
    PO.Result := R;
    Res := TVmTuple(VmCore.Ob(R));
  end;
  I := R2 - 1;
  while I >= 0 do
  begin
    Dec(PO.Cycles[I]);
    if PO.Cycles[I] = 0 then
    begin
      { rotate indices[i:] one place to the left }
      Index := PO.Indices[I];
      for J := I to N - 2 do
        PO.Indices[J] := PO.Indices[J + 1];
      PO.Indices[N - 1] := Index;
      PO.Cycles[I] := N - I;
      Dec(I);
    end
    else
    begin
      J := PO.Cycles[I];
      Index := PO.Indices[I];
      PO.Indices[I] := PO.Indices[N - J];
      PO.Indices[N - J] := Index;
      for K := I to R2 - 1 do
        Res.A[K] := Pool.A[PO.Indices[K]];
      Break;
    end;
  end;
  if I < 0 then
  begin
    PO.Stopped := True;
    Exit(nil);
  end;
  Result := PO.Result;
end;

function PermReduce(S: TVmObj; const A: TArgs): TRef;
var
  PO: TVmPerm;
  Pool: TVmTuple;
  Refs: TRefs;
  Args, State: TRef;
  I: Int64;
begin
  ItNoArgs('permutations.__reduce__', A);
  PickleWarn;
  PO := TVmPerm(S);
  Pool := TVmTuple(VmCore.Ob(PO.Pool));
  if PO.Result = nil then
  begin
    SetLength(Refs, 2);
    Refs[0] := PO.Pool;
    Refs[1] := VmCore.NewInt(PO.R);
    Exit(ItReduce2(PO.Typ, VmCore.NewTuple(Refs)));
  end;
  if PO.Stopped then
  begin
    SetLength(Refs, 2);
    Refs[0] := VmCore.EmptyTuple;
    Refs[1] := VmCore.NewInt(PO.R);
    Exit(ItReduce2(PO.Typ, VmCore.NewTuple(Refs)));
  end;
  SetLength(Refs, 2);
  Refs[0] := PO.Pool;
  Refs[1] := VmCore.NewInt(PO.R);
  Args := VmCore.NewTuple(Refs);
  Refs := nil;
  SetLength(Refs, Pool.Count);
  for I := 0 to Pool.Count - 1 do
    Refs[I] := VmCore.NewInt(PO.Indices[I]);
  State := VmCore.NewTuple(Refs);
  Refs := nil;
  SetLength(Refs, PO.R);
  for I := 0 to PO.R - 1 do
    Refs[I] := VmCore.NewInt(PO.Cycles[I]);
  Result := ItReduce3(PO.Typ, Args,
    VmCore.Tuple2(VmCore.Ob(State), VmCore.Ob(VmCore.NewTuple(Refs))));
end;

function PermSetState(S: TVmObj; const A: TArgs): TRef;
var
  PO: TVmPerm;
  Pool, State, Indices, Cycles: TVmTuple;
  Refs: TRefs;
  R: TRef;
  N, I, Index: Int64;
begin
  ItOneArg('permutations.__setstate__', A);
  PickleWarn;
  PO := TVmPerm(S);
  Pool := TVmTuple(VmCore.Ob(PO.Pool));
  N := Pool.Count;
  if not VmCore.IsTuple(A.Arg(0)) then
    raise VmCore.TypeErr('state is not a tuple');
  State := VmCore.TupleOf(A.Arg(0));
  ItParseCount(2, 2, State.Count);
  if not VmCore.IsTuple(State.Item(0)) then
    ItConvErr(1, 'tuple', State.Item(0));
  if not VmCore.IsTuple(State.Item(1)) then
    ItConvErr(2, 'tuple', State.Item(1));
  Indices := VmCore.TupleOf(State.Item(0));
  Cycles := VmCore.TupleOf(State.Item(1));
  if (Indices.Count <> N) or (Cycles.Count <> PO.R) then
    raise VmCore.ValueErr('invalid arguments');
  for I := 0 to N - 1 do
  begin
    Index := ItLongAsSsize(Indices.Item(I));
    if Index < 0 then
      Index := 0
    else if Index > N - 1 then
      Index := N - 1;
    PO.Indices[I] := Index;
  end;
  for I := 0 to PO.R - 1 do
  begin
    Index := ItLongAsSsize(Cycles.Item(I));
    if Index < 1 then
      Index := 1
    else if Index > N - I then
      Index := N - I;
    PO.Cycles[I] := Index;
  end;
  SetLength(Refs, PO.R);
  for I := 0 to PO.R - 1 do
  begin
    { the C reads the indices and the pool out of bounds here when
      r > n or the pool is empty and crashes; the port raises instead }
    if (I >= N) or (PO.Indices[I] < 0) or (PO.Indices[I] >= N) then
      raise VmCore.ValueErr('invalid arguments');
    Refs[I] := Pool.A[PO.Indices[I]];
  end;
  R := VmCore.NewTuple(Refs);
  PO.Result := R;
  Result := VmCore.None;
end;

function PermSizeof(S: TVmObj; const A: TArgs): TRef;
var
  PO: TVmPerm;
begin
  ItNoArgs('permutations.__sizeof__', A);
  PO := TVmPerm(S);
  Result := VmCore.NewInt(64 + 8 * Int64(
    TVmTuple(VmCore.Ob(PO.Pool)).Count) + 8 * PO.R);
end;

{ the doc of a type with a clinic signature: T.Doc keeps the signature
  for __text_signature__, and __doc__ is put into the dict exactly,
  without the leading newline that VmCore.TextOfDoc would add }
procedure ItTypeDoc(T: TVmType; const Sig, Doc: string);
begin
  T.Doc := Sig + #10'--'#10#10 + Doc;
  T.Dict.PutS('__doc__', VmCore.Ob(VmCore.NewStr(Doc)));
end;

{ the doc of a method with a clinic signature }
procedure ItMethDoc(N: TVmNative; const Sig, Doc: string);
begin
  N.Doc := Sig + #10'--'#10#10 + Doc;
end;

procedure InitItertools;
var
  T: TVmType;
  N: TVmNative;
begin
  tyAccumulate := VmCore.NewStatic('itertools.accumulate', nil,
    TVmAccumulate, [tfBase]);
  tyAccumulate.BasicSize := 56;
  T := tyAccumulate;
  T.S[sNew] := @AccumulateNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @AccumulateNext;
  N := VmCore.AddMethod(T, '__reduce__', @AccumulateReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, '__setstate__', @AccumulateSetState, mkAny);
  N.Doc := 'Set state information for unpickling.';
  ItTypeDoc(T, 'accumulate(iterable, func=None, *, initial=None)',
    'Return series of accumulated sums (or other binary function ' +
    'results).');
  VmCore.ReadyType(T);

  tyBatched := VmCore.NewStatic('itertools.batched', nil, TVmBatched,
    [tfBase]);
  tyBatched.BasicSize := 32;
  T := tyBatched;
  T.S[sNew] := @BatchedNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @BatchedNext;
  ItTypeDoc(T, 'batched(iterable, n)',
    'Batch data into tuples of length n. The last batch may be ' +
    'shorter than n.'#10#10 +
    'Loops over the input iterable and accumulates data into tuples'#10 +
    'up to size n.  The input is consumed lazily, just enough to'#10 +
    'fill a batch.  The result is yielded as soon as a batch is full'#10 +
    'or when the input iterable is exhausted.'#10#10 +
    '    >>> for batch in batched(''ABCDEFG'', 3):'#10 +
    '    ...     print(batch)'#10 +
    '    ...'#10 +
    '    (''A'', ''B'', ''C'')'#10 +
    '    (''D'', ''E'', ''F'')'#10 +
    '    (''G'',)');
  VmCore.ReadyType(T);

  tyChain := VmCore.NewStatic('itertools.chain', nil, TVmChain, [tfBase]);
  tyChain.BasicSize := 32;
  T := tyChain;
  T.S[sNew] := @ChainNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @ChainNext;
  VmCore.AddClassMethod(T, 'from_iterable', @ChainFromIterable, mkAny);
  N := TVmNative(T.Dict.GetS('from_iterable'));
  ItMethDoc(N, 'from_iterable($type, iterable, /)',
    'Alternative chain() constructor taking a single iterable ' +
    'argument that evaluates lazily.');
  N := VmCore.AddMethod(T, '__reduce__', @ChainReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, '__setstate__', @ChainSetState, mkAny);
  N.Doc := 'Set state information for unpickling.';
  VmCore.AddClassMethod(T, '__class_getitem__', @ChainClassGetItem,
    mkAny);
  N := TVmNative(T.Dict.GetS('__class_getitem__'));
  N.Doc := 'See PEP 585';
  T.Doc := 'chain(*iterables) --> chain object'#10#10 +
    'Return a chain object whose .__next__() method returns elements ' +
    'from the'#10 +
    'first iterable until it is exhausted, then elements from the next'#10 +
    'iterable, until all of the iterables are exhausted.';
  VmCore.ReadyType(T);

  tyComb := VmCore.NewStatic('itertools.combinations', nil, TVmComb,
    [tfBase]);
  tyComb.BasicSize := 64;
  T := tyComb;
  T.S[sNew] := @CombinationsNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @CombinationsNext;
  N := VmCore.AddMethod(T, '__reduce__', @CombinationsReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, '__setstate__', @CombinationsSetState, mkAny);
  N.Doc := 'Set state information for unpickling.';
  N := VmCore.AddMethod(T, '__sizeof__', @CombinationsSizeof, mkAny);
  N.Doc := 'Returns size in memory, in bytes.';
  ItTypeDoc(T, 'combinations(iterable, r)',
    'Return successive r-length combinations of elements in the ' +
    'iterable.'#10#10 +
    'combinations(range(4), 3) --> (0,1,2), (0,1,3), (0,2,3), (1,2,3)');
  VmCore.ReadyType(T);

  tyCompress := VmCore.NewStatic('itertools.compress', nil, TVmCompress,
    [tfBase]);
  tyCompress.BasicSize := 32;
  T := tyCompress;
  T.S[sNew] := @CompressNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @CompressNext;
  N := VmCore.AddMethod(T, '__reduce__', @CompressReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  ItTypeDoc(T, 'compress(data, selectors)',
    'Return data elements corresponding to true selector elements.'#10#10 +
    'Forms a shorter iterator from selected data elements using the ' +
    'selectors to'#10 +
    'choose the data elements.');
  VmCore.ReadyType(T);

  tyCount := VmCore.NewStatic('itertools.count', nil, TVmCount, [tfBase]);
  tyCount.BasicSize := 40;
  T := tyCount;
  T.S[sNew] := @CountNew;
  T.S[sRepr] := @CountRepr;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @CountNext;
  N := VmCore.AddMethod(T, '__reduce__', @CountReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  ItTypeDoc(T, 'count(start=0, step=1)',
    'Return a count object whose .__next__() method returns ' +
    'consecutive values.'#10#10 +
    'Equivalent to:'#10 +
    '    def count(firstval=0, step=1):'#10 +
    '        x = firstval'#10 +
    '        while 1:'#10 +
    '            yield x'#10 +
    '            x += step');
  VmCore.ReadyType(T);

  tyCwr := VmCore.NewStatic('itertools.combinations_with_replacement',
    nil, TVmComb, [tfBase]);
  tyCwr.BasicSize := 64;
  T := tyCwr;
  T.S[sNew] := @CwrNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @CwrNext;
  N := VmCore.AddMethod(T, '__reduce__', @CwrReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, '__setstate__', @CwrSetState, mkAny);
  N.Doc := 'Set state information for unpickling.';
  N := VmCore.AddMethod(T, '__sizeof__', @CwrSizeof, mkAny);
  N.Doc := 'Returns size in memory, in bytes.';
  ItTypeDoc(T, 'combinations_with_replacement(iterable, r)',
    'Return successive r-length combinations of elements in the ' +
    'iterable allowing individual elements to have successive ' +
    'repeats.'#10#10 +
    'combinations_with_replacement(''ABC'', 2) --> (''A'',''A''), ' +
    '(''A'',''B''), (''A'',''C''), (''B'',''B''), (''B'',''C''), ' +
    '(''C'',''C'')');
  VmCore.ReadyType(T);

  tyCycle := VmCore.NewStatic('itertools.cycle', nil, TVmCycle, [tfBase]);
  tyCycle.BasicSize := 48;
  T := tyCycle;
  T.S[sNew] := @CycleNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @CycleNext;
  N := VmCore.AddMethod(T, '__reduce__', @CycleReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, '__setstate__', @CycleSetState, mkAny);
  N.Doc := 'Set state information for unpickling.';
  ItTypeDoc(T, 'cycle(iterable, /)',
    'Return elements from the iterable until it is exhausted. Then ' +
    'repeat the sequence indefinitely.');
  VmCore.ReadyType(T);

  tyDropWhile := VmCore.NewStatic('itertools.dropwhile', nil,
    TVmDropWhile, [tfBase]);
  tyDropWhile.BasicSize := 40;
  T := tyDropWhile;
  T.S[sNew] := @DropWhileNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @DropWhileNext;
  N := VmCore.AddMethod(T, '__reduce__', @DropWhileReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, '__setstate__', @DropWhileSetState, mkAny);
  N.Doc := 'Set state information for unpickling.';
  ItTypeDoc(T, 'dropwhile(predicate, iterable, /)',
    'Drop items from the iterable while predicate(item) is true.'#10#10 +
    'Afterwards, return every element until the iterable is exhausted.');
  VmCore.ReadyType(T);

  tyFilterFalse := VmCore.NewStatic('itertools.filterfalse', nil,
    TVmFilterFalse, [tfBase]);
  tyFilterFalse.BasicSize := 32;
  T := tyFilterFalse;
  T.S[sNew] := @FilterFalseNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @FilterFalseNext;
  N := VmCore.AddMethod(T, '__reduce__', @FilterFalseReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  ItTypeDoc(T, 'filterfalse(function, iterable, /)',
    'Return those items of iterable for which function(item) is ' +
    'false.'#10#10 +
    'If function is None, return the items that are false.');
  VmCore.ReadyType(T);

  tyGroupBy := VmCore.NewStatic('itertools.groupby', nil, TVmGroupBy,
    [tfBase]);
  tyGroupBy.BasicSize := 72;
  T := tyGroupBy;
  T.S[sNew] := @GroupByNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @GroupByNext;
  N := VmCore.AddMethod(T, '__reduce__', @GroupByReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, '__setstate__', @GroupBySetState, mkAny);
  N.Doc := 'Set state information for unpickling.';
  ItTypeDoc(T, 'groupby(iterable, key=None)',
    'make an iterator that returns consecutive keys and groups from ' +
    'the iterable'#10#10 +
    '  iterable'#10 +
    '    Elements to divide into groups according to the key function.'#10 +
    '  key'#10 +
    '    A function for computing the group category for each element.'#10 +
    '    If the key function is not specified or is None, the element ' +
    'itself'#10 +
    '    is used for grouping.');
  VmCore.ReadyType(T);

  tyGrouper := VmCore.NewStatic('itertools._grouper', nil, TVmGrouper,
    []);
  T := tyGrouper;
  T.S[sNew] := @GrouperNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @GrouperNext;
  N := VmCore.AddMethod(T, '__reduce__', @GrouperReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  VmCore.ReadyType(T);

  tyIslice := VmCore.NewStatic('itertools.islice', nil, TVmIslice,
    [tfBase]);
  tyIslice.BasicSize := 56;
  T := tyIslice;
  T.S[sNew] := @IsliceNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @IsliceNext;
  N := VmCore.AddMethod(T, '__reduce__', @IsliceReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, '__setstate__', @IsliceSetState, mkAny);
  N.Doc := 'Set state information for unpickling.';
  T.Doc := 'islice(iterable, stop) --> islice object'#10 +
    'islice(iterable, start, stop[, step]) --> islice object'#10#10 +
    'Return an iterator whose next() method returns selected values ' +
    'from an'#10 +
    'iterable.  If start is specified, will skip all preceding ' +
    'elements;'#10 +
    'otherwise, start defaults to zero.  Step defaults to one.  If'#10 +
    'specified as another value, step determines how many values are'#10 +
    'skipped between successive calls.  Works like a slice() on a list'#10 +
    'but returns an iterator.';
  VmCore.ReadyType(T);

  tyPairwise := VmCore.NewStatic('itertools.pairwise', nil, TVmPairwise,
    [tfBase]);
  tyPairwise.BasicSize := 32;
  T := tyPairwise;
  T.S[sNew] := @PairwiseNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @PairwiseNext;
  ItTypeDoc(T, 'pairwise(iterable, /)',
    'Return an iterator of overlapping pairs taken from the input ' +
    'iterator.'#10#10 +
    '    s -> (s0,s1), (s1,s2), (s2, s3), ...');
  VmCore.ReadyType(T);

  tyPerm := VmCore.NewStatic('itertools.permutations', nil, TVmPerm,
    [tfBase]);
  tyPerm.BasicSize := 64;
  T := tyPerm;
  T.S[sNew] := @PermNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @PermNext;
  N := VmCore.AddMethod(T, '__reduce__', @PermReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, '__setstate__', @PermSetState, mkAny);
  N.Doc := 'Set state information for unpickling.';
  N := VmCore.AddMethod(T, '__sizeof__', @PermSizeof, mkAny);
  N.Doc := 'Returns size in memory, in bytes.';
  ItTypeDoc(T, 'permutations(iterable, r=None)',
    'Return successive r-length permutations of elements in the ' +
    'iterable.'#10#10 +
    'permutations(range(3), 2) --> (0,1), (0,2), (1,0), (1,2), ' +
    '(2,0), (2,1)');
  VmCore.ReadyType(T);

  tyProduct := VmCore.NewStatic('itertools.product', nil, TVmProduct,
    [tfBase]);
  tyProduct.BasicSize := 48;
  T := tyProduct;
  T.S[sNew] := @ProductNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @ProductNext;
  N := VmCore.AddMethod(T, '__reduce__', @ProductReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, '__setstate__', @ProductSetState, mkAny);
  N.Doc := 'Set state information for unpickling.';
  N := VmCore.AddMethod(T, '__sizeof__', @ProductSizeof, mkAny);
  N.Doc := 'Returns size in memory, in bytes.';
  T.Doc := 'product(*iterables, repeat=1) --> product object'#10#10 +
    'Cartesian product of input iterables.  Equivalent to nested ' +
    'for-loops.'#10#10 +
    'For example, product(A, B) returns the same as:  ((x,y) for x in ' +
    'A for y in B).'#10 +
    'The leftmost iterators are in the outermost for-loop, so the ' +
    'output tuples'#10 +
    'cycle in a manner similar to an odometer (with the rightmost ' +
    'element changing'#10 +
    'on every iteration).'#10#10 +
    'To compute the product of an iterable with itself, specify the ' +
    'number'#10 +
    'of repetitions with the optional repeat keyword argument. For ' +
    'example,'#10 +
    'product(A, repeat=4) means the same as product(A, A, A, A).'#10#10 +
    'product(''ab'', range(3)) --> (''a'',0) (''a'',1) (''a'',2) ' +
    '(''b'',0) (''b'',1) (''b'',2)'#10 +
    'product((0,1), (0,1), (0,1)) --> (0,0,0) (0,0,1) (0,1,0) ' +
    '(0,1,1) (1,0,0) ...';
  VmCore.ReadyType(T);

  tyRepeat := VmCore.NewStatic('itertools.repeat', nil, TVmRepeat,
    [tfBase]);
  tyRepeat.BasicSize := 32;
  T := tyRepeat;
  T.S[sNew] := @RepeatNew;
  T.S[sRepr] := @RepeatRepr;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @RepeatNext;
  N := VmCore.AddMethod(T, '__length_hint__', @RepeatLengthHint, mkAny);
  N.Doc := 'Private method returning an estimate of len(list(it)).';
  N := VmCore.AddMethod(T, '__reduce__', @RepeatReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  T.Doc := 'repeat(object [,times]) -> create an iterator which ' +
    'returns the object'#10 +
    'for the specified number of times.  If not specified, returns the ' +
    'object'#10 +
    'endlessly.';
  VmCore.ReadyType(T);

  tyStarMap := VmCore.NewStatic('itertools.starmap', nil, TVmStarMap,
    [tfBase]);
  tyStarMap.BasicSize := 32;
  T := tyStarMap;
  T.S[sNew] := @StarMapNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @StarMapNext;
  N := VmCore.AddMethod(T, '__reduce__', @StarMapReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  ItTypeDoc(T, 'starmap(function, iterable, /)',
    'Return an iterator whose values are returned from the function ' +
    'evaluated with an argument tuple taken from the given sequence.');
  VmCore.ReadyType(T);

  tyTakeWhile := VmCore.NewStatic('itertools.takewhile', nil,
    TVmTakeWhile, [tfBase]);
  tyTakeWhile.BasicSize := 40;
  T := tyTakeWhile;
  T.S[sNew] := @TakeWhileNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @TakeWhileNext;
  N := VmCore.AddMethod(T, '__reduce__', @TakeWhileReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, '__setstate__', @TakeWhileSetState, mkAny);
  N.Doc := 'Set state information for unpickling.';
  ItTypeDoc(T, 'takewhile(predicate, iterable, /)',
    'Return successive entries from an iterable as long as the ' +
    'predicate evaluates to true for each entry.');
  VmCore.ReadyType(T);

  tyTee := VmCore.NewStatic('itertools._tee', nil, TVmTee, [tfWeak]);
  tyTee.BasicSize := 48;
  T := tyTee;
  T.S[sNew] := @TeeNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @TeeNext;
  N := VmCore.AddMethod(T, '__copy__', @TeeCopyM, mkAny);
  N.Doc := 'Returns an independent iterator.';
  N := VmCore.AddMethod(T, '__reduce__', @TeeReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, '__setstate__', @TeeSetState, mkAny);
  N.Doc := 'Set state information for unpickling.';
  ItTypeDoc(T, '_tee(iterable, /)',
    'Iterator wrapped to make it copyable.');
  VmCore.ReadyType(T);

  tyTeeData := VmCore.NewStatic('itertools._tee_dataobject', nil,
    TVmTeeData, []);
  T := tyTeeData;
  T.S[sNew] := @TeeDataNew;
  N := VmCore.AddMethod(T, '__reduce__', @TeeDataReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  { the signature line stays in __doc__: its name does not match the
    type name, so the clinic would not strip it either }
  T.Doc := 'teedataobject(iterable, values, next, /)'#10'--'#10#10 +
    'Data container common to multiple tee objects.';
  VmCore.ReadyType(T);

  tyZipLongest := VmCore.NewStatic('itertools.zip_longest', nil,
    TVmZipLongest, [tfBase]);
  tyZipLongest.BasicSize := 56;
  T := tyZipLongest;
  T.S[sNew] := @ZipLongestNew;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @ZipLongestNext;
  N := VmCore.AddMethod(T, '__reduce__', @ZipLongestReduce, mkAny);
  N.Doc := 'Return state information for pickling.';
  N := VmCore.AddMethod(T, '__setstate__', @ZipLongestSetState, mkAny);
  N.Doc := 'Set state information for unpickling.';
  T.Doc := 'zip_longest(iter1 [,iter2 [...]], [fillvalue=None]) --> ' +
    'zip_longest object'#10#10 +
    'Return a zip_longest object whose .__next__() method returns a ' +
    'tuple where'#10 +
    'the i-th element comes from the i-th iterable argument.  The ' +
    '.__next__()'#10 +
    'method continues until the longest iterable in the argument ' +
    'sequence'#10 +
    'is exhausted and then it raises StopIteration.  When the shorter ' +
    'iterables'#10 +
    'are exhausted, the fillvalue is substituted in their place.  The ' +
    'fillvalue'#10 +
    'defaults to None or can be specified by a keyword argument.'#10;
  VmCore.ReadyType(T);
end;

function MakeItertools: TRef;
var
  M: TRef;
  MO: TVmObj;
begin
  M := VmTypes.NewModule('itertools');
  MO := VmCore.Ob(M);
  VmCore.InstDict(MO).PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    'Functional tools for creating and using iterators.'#10#10 +
    'Infinite iterators:'#10 +
    'count(start=0, step=1) --> start, start+step, start+2*step, ...'#10 +
    'cycle(p) --> p0, p1, ... plast, p0, p1, ...'#10 +
    'repeat(elem [,n]) --> elem, elem, elem, ... endlessly or up to n ' +
    'times'#10#10 +
    'Iterators terminating on the shortest input sequence:'#10 +
    'accumulate(p[, func]) --> p0, p0+p1, p0+p1+p2'#10 +
    'batched(p, n) --> [p0, p1, ..., p_n-1], [p_n, p_n+1, ..., ' +
    'p_2n-1], ...'#10 +
    'chain(p, q, ...) --> p0, p1, ... plast, q0, q1, ...'#10 +
    'chain.from_iterable([p, q, ...]) --> p0, p1, ... plast, q0, ' +
    'q1, ...'#10 +
    'compress(data, selectors) --> (d[0] if s[0]), (d[1] if s[1]), ' +
    '...'#10 +
    'dropwhile(predicate, seq) --> seq[n], seq[n+1], starting when ' +
    'predicate fails'#10 +
    'groupby(iterable[, keyfunc]) --> sub-iterators grouped by value ' +
    'of keyfunc(v)'#10 +
    'filterfalse(predicate, seq) --> elements of seq where ' +
    'predicate(elem) is False'#10 +
    'islice(seq, [start,] stop [, step]) --> elements from'#10 +
    '       seq[start:stop:step]'#10 +
    'pairwise(s) --> (s[0],s[1]), (s[1],s[2]), (s[2], s[3]), ...'#10 +
    'starmap(fun, seq) --> fun(*seq[0]), fun(*seq[1]), ...'#10 +
    'tee(it, n=2) --> (it1, it2 , ... itn) splits one iterator into n'#10 +
    'takewhile(predicate, seq) --> seq[0], seq[1], until predicate ' +
    'fails'#10 +
    'zip_longest(p, q, ...) --> (p[0], q[0]), (p[1], q[1]), ...'#10#10 +
    'Combinatoric generators:'#10 +
    'product(p, q, ... [repeat=1]) --> cartesian product'#10 +
    'permutations(p[, r])'#10 +
    'combinations(p, r)'#10 +
    'combinations_with_replacement(p, r)'#10)));
  VmCore.InstDict(MO).PutS('accumulate', tyAccumulate);
  VmCore.InstDict(MO).PutS('batched', tyBatched);
  VmCore.InstDict(MO).PutS('chain', tyChain);
  VmCore.InstDict(MO).PutS('combinations', tyComb);
  VmCore.InstDict(MO).PutS('compress', tyCompress);
  VmCore.InstDict(MO).PutS('count', tyCount);
  VmCore.InstDict(MO).PutS('combinations_with_replacement', tyCwr);
  VmCore.InstDict(MO).PutS('cycle', tyCycle);
  VmCore.InstDict(MO).PutS('dropwhile', tyDropWhile);
  VmCore.InstDict(MO).PutS('filterfalse', tyFilterFalse);
  VmCore.InstDict(MO).PutS('groupby', tyGroupBy);
  VmCore.InstDict(MO).PutS('_grouper', tyGrouper);
  VmCore.InstDict(MO).PutS('islice', tyIslice);
  VmCore.InstDict(MO).PutS('pairwise', tyPairwise);
  VmCore.InstDict(MO).PutS('permutations', tyPerm);
  VmCore.InstDict(MO).PutS('product', tyProduct);
  VmCore.InstDict(MO).PutS('repeat', tyRepeat);
  VmCore.InstDict(MO).PutS('starmap', tyStarMap);
  VmCore.InstDict(MO).PutS('takewhile', tyTakeWhile);
  VmCore.InstDict(MO).PutS('_tee', tyTee);
  VmCore.InstDict(MO).PutS('_tee_dataobject', tyTeeData);
  VmCore.InstDict(MO).PutS('zip_longest', tyZipLongest);
  AddModFunc(MO, 'tee', @ItertoolsTee, mkAny, 0, 0,
    'tee($module, iterable, n=2, /)'#10'--'#10#10 +
    'Returns a tuple of n independent iterators.');
  Result := M;
end;

{ register the four modules with the interpreter }
procedure Register;
begin
  VmEval.RegisterModule('_operator', @MakeOperator);
  VmEval.RegisterModule('_functools', @MakeFunctools);
  VmEval.RegisterModule('_collections', @MakeCollections);
  VmEval.RegisterModule('itertools', @MakeItertools);
end;

procedure InitModColl;
begin
  InitOperator;
  InitFunctools;
  InitCollections;
  InitItertools;
end;

end.
