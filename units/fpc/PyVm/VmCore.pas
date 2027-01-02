unit VmCore;

{ VmCore - the objects of the virtual machine: object, type, and what every
  other type is made of.

  A translation of Objects/object.c, typeobject.c, descrobject.c,
  abstract.c, call.c, methodobject.c, dictobject.c and Modules/gcmodule.c of
  CPython v3.12.13, as far as a program can see them.

  TVmObj is a Python object. References that count are of the type TRef, an
  interface: an object dies when its last reference goes, as in CPython, and
  the collector finds the cycles. A TVmObj is a borrowed reference: it is
  good as long as somebody else holds the object. Ob() is the object of a
  TRef, and an object can be assigned to a TRef.

  Adaptations:
  - The slots of a type are an array of pointers to functions; the table
    SlotDefs joins them to the special methods, as slotdefs does there.
  - Exceptions travel as EVmError, a Pascal exception with the Python
    exception in Val.
  - tp_iternext returns nil at the end, and what StopIteration would carry
    is in StopValue.
  - There is one thread. References are counted without locks.
  - EnterCall guards the native stack with StackLimit, the lowest
    address a call may reach, which InitCore computes. On Darwin the
    RTL reports StackLength = 256KB and a StackBottom that is not
    the bottom of the 8MB main-thread stack, so StackLimit is the
    address of a local of InitCore minus 7MB; elsewhere it is
    StackBottom + 400000, or StackBottom + StackLength div 4 when
    StackLength is smaller than 1.6MB.
  - HasIndex returns True for a TVmInt directly, as Index already
    did, so RepeatSeq and GetItem accept plain ints without an
    nbIndex slot. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}
{$goto on}

interface

uses
  SysUtils, PyTypes, BigNum;

const
  { the version of CPython whose bytecode this machine runs. Every text
    and number that names the version comes from here: sys.version,
    sys.version_info, sys.hexversion and implementation.hexversion }
  PyVersion = '3.12.13';
  PyVersionMajor = 3;
  PyVersionMinor = 12;
  PyVersionMicro = 13;
  { $030C0DF0: major, minor, micro, final ( $F ), serial 0 }
  PyHexVersion = 51121648;

type
  TVmObj = class;
  TVmType = class;
  TVmStr = class;
  TVmTuple = class;
  TVmDict = class;
  TVmWeak = class;

  TRef = interface
    ['{5B0C7B0E-52D0-4C0B-8B0E-7F5E0C7B1A01}']
  end;
  TRefs = array of TRef;
  { the interface pointers of the arguments, which the caller holds }
  PArg = ^Pointer;

  { the arguments of a call: N by position, and then one for each name of
    Kw, which is nil without keywords }
  TArgs = record
    P: PArg;
    N: Integer;
    Kw: TVmTuple;
    function Arg(I: Integer): TVmObj; inline;
    function NKw: Integer;
    { all of them, with the keywords }
    function Total: Integer;
    { the same arguments without the first K }
    function Skip(K: Integer): TArgs;
    { the value of a keyword, or nil }
    function KwArg(const Name: string): TVmObj;
  end;

  TVisit = procedure(O: TVmObj) of object;

  { PyObject }
  TVmObj = class(TObject, TRef)
  private
    FRefs: LongInt;
    FGcRefs: LongInt;
    FGcPrev, FGcNext: TVmObj;
    FTyp: TVmType;
    procedure Dealloc;
  protected
    function QueryInterface({$IFDEF FPC_HAS_CONSTREF} constref {$ELSE} const
      {$ENDIF} IId: TGuid; out Obj): LongInt;
      {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
    function _AddRef: LongInt;
      {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
    function _Release: LongInt;
      {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
  public
    { __dict__ of an instance, made when it is needed }
    FDict: TRef;
    { the values of __slots__ }
    FSlots: TRefs;
    FWeak: TVmWeak;
    { the finalizer has run }
    FFinalized: Boolean;
    FGcReach, FGcTrash: Boolean;
    constructor Create(AType: TVmType); virtual;
    destructor Destroy; override;
    procedure SetType(AType: TVmType);
    { tp_traverse and tp_clear }
    procedure Traverse(V: TVisit); virtual;
    procedure ClearRefs; virtual;
    procedure Track;
    procedure Untrack;
    function Tracked: Boolean;
    property Typ: TVmType read FTyp;
    property RefCount: LongInt read FRefs;
  end;
  TVmClass = class of TVmObj;

  TSlot = (sNone, sRepr, sStr, sHash, sCall, sGetAttr, sSetAttr, sRich, sIter,
    sNext, sGet, sSet, sInit, sNew, sDel, sBuffer, sAwait, sAIter, sANext,
    nbAdd, nbSub, nbMul, nbMod, nbDivmod, nbPow, nbLsh, nbRsh, nbAnd, nbXor,
    nbOr, nbFloorDiv, nbTrueDiv, nbMatMul,
    niAdd, niSub, niMul, niMod, niDivmod, niPow, niLsh, niRsh, niAnd, niXor,
    niOr, niFloorDiv, niTrueDiv, niMatMul,
    nbNeg, nbPos, nbAbs, nbBool, nbInvert, nbInt, nbFloat, nbIndex,
    mpLen, mpSub, mpAss, sqLen, sqConcat, sqRepeat, sqItem, sqAss,
    sqContains, sqIConcat, sqIRepeat);

  TUnaryFn = function(S: TVmObj): TRef;
  TBinaryFn = function(A, B: TVmObj): TRef;
  TTernaryFn = function(A, B, C: TVmObj): TRef;
  TIntFn = function(S: TVmObj): Int64;
  TBoolFn = function(S: TVmObj): Boolean;
  { V = nil: delete }
  TSetFn = procedure(S, K, V: TVmObj);
  TItemFn = function(S: TVmObj; I: Int64): TRef;
  TAssItemFn = procedure(S: TVmObj; I: Int64; V: TVmObj);
  TContainsFn = function(S, V: TVmObj): Boolean;
  TRichFn = function(A, B: TVmObj; Op: Integer): TRef;
  TCallFn = function(S: TVmObj; const A: TArgs): TRef;
  TInitFn = procedure(S: TVmObj; const A: TArgs);
  TNewFn = function(T: TVmType; const A: TArgs): TRef;
  TDelFn = procedure(S: TVmObj);
  { bf_getbuffer: the bytes of the object, which stay there as long as
    nothing changes its size }
  TBufInfo = record
    P: PByte;
    Len: Int64;
    ReadOnly: Boolean;
  end;
  TBufferFn = function(S: TVmObj; out B: TBufInfo): Boolean;
  TGetterFn = function(S: TVmObj): TRef;
  TSetterFn = procedure(S, V: TVmObj);

  { tfGC: Py_TPFLAGS_HAVE_GC, the type has a 16 byte GC header that
  sys.getsizeof adds; tfPreheader: Py_TPFLAGS_PREHEADER, 16 more bytes
  for a managed dict or a managed weakref; tfNoGC marks a static type
  without tfGC, which NewStatic and RawType would otherwise add }
  TTypeFlag = (tfHeap, tfBase, tfAbstract, tfDict, tfWeak, tfImmutable,
    tfNoNew, tfSequence, tfMapping, tfMethodDescr, tfItems, tfManagedDict,
    tfGC, tfPreheader, tfNoGC);
  TTypeFlags = set of TTypeFlag;

  { PyTypeObject }
  TVmType = class(TVmObj)
  public
    { tp_name }
    Name: string;
    { of a heap type }
    QualName: TRef;
    Base: TVmType;
    Bases: TRef;
    { a tuple }
    MroRef: TRef;
    Flags: TTypeFlags;
    { the class of Pascal that its instances are of }
    ObjClass: TVmClass;
    S: array[TSlot] of CodePointer;
    { how many values FSlots of an instance has }
    SlotCount: Integer;
    { __slots__, as a tuple, or nil }
    SlotNames: TRef;
    { the direct subclasses, which do not count }
    Subs: array of TVmType;
    { tp_doc of a static type }
    Doc: string;
    { changes when the type does }
    Version: LongWord;
    Ready: Boolean;
    { tp_basicsize and tp_itemsize of CPython, for __sizeof__ }
    BasicSize, ItemSize: Int64;
    destructor Destroy; override;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
    function Dict: TVmDict;
    function Mro: TVmTuple;
    function IsSub(T: TVmType): Boolean;
  end;

  { PyUnicodeObject: UTF-8, with a surrogate as the three bytes that
    "surrogatepass" gives }
  TVmStr = class(TVmObj)
  private
    FLen: Int64;
    FHash: Int64;
    FHashed, FAscii: Boolean;
    FInterned: Boolean;
    FCps: TIntArray;
  public
    S: string;
    { the number of code points }
    function Len: Int64;
    function IsAscii: Boolean;
    function Hash: Int64;
    { the code points; kept once they have been asked for }
    function Cps: TIntArray;
    property Interned: Boolean read FInterned;
  end;

  { PyBytesObject; PyByteArrayObject too, which has Views }
  TVmBytes = class(TVmObj)
  public
    S: RawByteString;
    FHash: Int64;
    FHashed: Boolean;
    Views: Integer;
  end;

  { PyLongObject: in V if it fits, else in Big }
  TVmInt = class(TVmObj)
  public
    V: Int64;
    IsBig: Boolean;
    Big: TBigNum;
  end;

  TVmFloat = class(TVmObj)
  public
    V: Double;
  end;

  TVmTuple = class(TVmObj)
  public
    A: TRefs;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
    function Count: Integer; inline;
    function Item(I: Integer): TVmObj; inline;
  end;

  TVmList = class(TVmObj)
  public
    { the items, and how many of the capacity are used; the capacity
      is the allocated of CPython and follows the growth pattern of
      list_resize, so __sizeof__ can be 40 + 8 * capacity }
    A: TRefs;
    Count: Integer;
    { the list is being sorted }
    Sorting: Boolean;
    Changed: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
    function Item(I: Integer): TVmObj; inline;
    procedure Append(X: TVmObj);
    procedure Insert(I: Integer; X: TVmObj);
    { takes N items out, and lets them go afterwards }
    procedure Delete(I, N: Integer);
    procedure Clear;
    function ToTuple: TRef;
  end;

  TDictEntry = record
    Hash: Int64;
    Key, Value: TRef;
  end;

  { PyDictObject: the entries in the order of insertion, and a table with
    their places }
  TVmDict = class(TVmObj)
  private
    FIndex: array of LongInt;
    FMask: LongWord;
    FFill: Integer;
    procedure Resize(Log2Size: Integer);
    function FindSlot(K: TVmObj; H: Int64; out Slot: LongWord): LongInt;
  public
    Entries: array of TDictEntry;
    { how many of Entries were ever used, and how many are }
    EntryCount, Count: Integer;
    { dk_usable: new keys left before a resize; a deletion does not
      give one back }
    Usable: Integer;
    { dk_kind is DICT_KEYS_GENERAL: a key was not exactly str }
    General: Boolean;
    { changes with every change of the dict }
    Version: QWord;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
    { the borrowed value, or nil }
    function Get(K: TVmObj): TVmObj;
    function GetH(K: TVmObj; H: Int64): TVmObj;
    function GetS(const K: string): TVmObj;
    procedure Put(K, V: TVmObj);
    procedure PutH(K, V: TVmObj; H: Int64);
    procedure PutS(const K: string; V: TVmObj);
    { False: it is not there }
    function Del(K: TVmObj): Boolean;
    function DelH(K: TVmObj; H: Int64): Boolean;
    function DelS(const K: string): Boolean;
    procedure Clear;
    { the next entry from Pos on }
    function Next(var Pos: Integer; out K, V: TVmObj): Boolean;
    procedure DeleteAt(I: Integer);
    { the place of the key in Entries, or -1 }
    function Find(K: TVmObj; H: Int64): Integer;
    function CopyDict: TRef;
    procedure Assign(D: TVmDict);
    { dict_merge for a concrete dict source }
    procedure MergeDict(Other: TVmDict; Override: Integer);
    { the size of the index table; after deletions it stays larger
      than the count needs, as CPython keeps the dummy entries }
    function TableSize: LongWord;
  end;

  { PyWeakReference, in the list of its object }
  TVmWeak = class(TVmObj)
  public
    Target: TVmObj;
    PrevW, NextW: TVmWeak;
    Callback: TRef;
    HashV: Int64;
    HashDone: Boolean;
    destructor Destroy; override;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
    procedure Attach(O: TVmObj);
    procedure Detach;
  end;

  { PyCellObject }
  TVmCell = class(TVmObj)
  public
    V: TRef;
    procedure Traverse(Vi: TVisit); override;
    procedure ClearRefs; override;
  end;

  TMethKind = (mkNoArgs, mkOne, mkPos, mkAny);

  { builtin_function_or_method, and with Owner set the method_descriptor,
    classmethod_descriptor and wrapper_descriptor of a static type }
  TVmNative = class(TVmObj)
  public
    Name: string;
    Fn: TCallFn;
    Kind: TMethKind;
    MinArgs, MaxArgs: Integer;
    Doc: string;
    SelfRef, ModRef: TRef;
    Owner: TVmType;
    { PyWrapperDescrObject: the slot function, and what calls it }
    Wrapped: CodePointer;
    SlotIndex: Integer;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { getset_descriptor and member_descriptor }
  TVmGetSet = class(TVmObj)
  public
    Name: string;
    Getter: TGetterFn;
    Setter: TSetterFn;
    Doc: string;
    Owner: TVmType;
    { >= 0: the value FSlots[Index] of the instance }
    Index: Integer;
  end;

  { the exceptions: Extra are the fields that only some have }
  TVmExc = class(TVmObj)
  public
    Args, Trace, Context, Cause, Notes: TRef;
    SuppressContext: Boolean;
    Extra: TRefs;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { an exception of Python on its way }
  EVmError = class(Exception)
  public
    Val: TRef;
    { no frame is to be added for the instruction that raises it again }
    Reraise: Boolean;
    constructor CreateOf(const V: TRef);
    function Exc: TVmExc;
  end;

type
  TSpecial = (pInit, pNew, pRepr, pStr, pHash, pCall, pGetAttribute, pGetAttr,
    pSetAttr, pDelAttr, pIter, pNext, pGet, pSet, pDelete, pDel, pAwait,
    pAIter, pANext, pBool, pLen, pGetItem, pSetItem, pDelItem, pContains,
    pDict, pClass, pModule, pQualName, pName, pDoc, pSlots, pWeakref,
    pClassCell, pSetName, pInitSubclass, pInstanceCheck, pSubclassCheck,
    pAbstract, pBases, pMro, pMissing, pLengthHint, pEq, pClassDictCell,
    pPow, pRPow, pIPow, pIndex, pInt, pFloat, pClassGetItem, pDir,
    pTypeParams, pMroCall, pMroEntries, pTrunc);

const
  opLt = 0;
  opLe = 1;
  opEq = 2;
  opNe = 3;
  opGt = 4;
  opGe = 5;

var
  tyObject, tyType, tyStr, tyBytes, tyInt, tyBool, tyFloat, tyTuple, tyList,
    tyDict, tyNone, tyNotImpl, tyEllipsis, tyNative, tyMethodDescr,
    tyClassMethodDescr, tyWrapperDescr, tyMethodWrapper, tyGetSet, tyMember,
    tyWeakRef, tyCell: TVmType;
  NoneO, TrueO, FalseO, NotImplO, EllipsisO: TVmObj;
  EmptyTuple, EmptyStr, EmptyBytes: TRef;
  { what the end of an iterator gave: nil for None }
  StopValue: TRef;
  { the names of the special methods }
  Sp: array[TSpecial] of TVmStr;
  { the exceptions, by their names, filled by VmExc }
  exBaseException, exException, exTypeError, exValueError,
    exAttributeError, exKeyError, exIndexError, exLookupError, exNameError,
    exUnboundLocalError, exRuntimeError, exRecursionError,
    exNotImplementedError, exStopIteration, exStopAsyncIteration,
    exGeneratorExit, exOverflowError, exZeroDivisionError,
    exArithmeticError, exImportError, exModuleNotFoundError, exSystemError,
    exSystemExit, exKeyboardInterrupt, exOSError, exSyntaxError,
    exIndentationError, exTabError, exUnicodeError, exUnicodeDecodeError,
    exUnicodeEncodeError, exUnicodeTranslateError, exAssertionError,
    exMemoryError, exBufferError, exReferenceError, exEOFError,
    exBaseExceptionGroup, exExceptionGroup, exWarning,
    exDeprecationWarning, exRuntimeWarning, exSyntaxWarning,
    exPendingDeprecationWarning, exUserWarning, exResourceWarning,
    exFutureWarning, exImportWarning, exUnicodeWarning, exBytesWarning,
    exEncodingWarning: TVmType;
  { the exception that is being handled, for __context__; set by VmEval }
  HandledExc: function: TVmObj = nil;
  { what shows an exception that cannot be raised }
  Unraisable: procedure(E: TVmObj; const Msg: string; Where: TVmObj) = nil;
  { what the other units of the machine give to this one: PySeqIter_New,
    staticmethod(f), classmethod(f), types.GenericAlias, the class of the
    functions written in Python, the __name__ of the module that runs, and
    BaseException.add_note }
  SeqIterNew: TUnaryFn = nil;
  MakeStaticMethod: TUnaryFn = nil;
  MakeClassMethod: TUnaryFn = nil;
  GenericAliasNew: TBinaryFn = nil;
  FunctionType: TVmType = nil;
  CurrentModule: function: TRef = nil;
  AddNote: procedure(E: TVmObj; const S: string) = nil;
  ImportModule: function(const Name: string): TRef = nil;
  { the module in sys.modules, without importing it; set by VmEval }
  FindModule: function(const Name: string): TRef = nil;
  { the call depth }
  Depth: Integer = 0;
  RecursionLimit: Integer = 1000;
  { the Python-level call depth (_Py_EnterRecursivePy); CPython 3.12
    keeps it apart from the C-level depth and checks it with the lower
    limit and without a "where" suffix }
  PyDepth: Integer = 0;
  { the C-level limit (C_RECURSION_LIMIT); far above RecursionLimit }
  CRecursionLimit: Integer = 10000;
  { an offset between an object and its interface }
  RefOffset: PtrUInt;

{ the object of a reference, and the other way; nil stays nil }
function Ob(const R: TRef): TVmObj; inline;
function IPtr(O: TVmObj): Pointer; inline;

{ Py_VISIT of gcmodule.h: the visitor is called only when the reference
  is not nil; Traverse must never pass nil to a visitor }
procedure PyVisit(V: TVisit; const R: TRef); inline; overload;
procedure PyVisit(V: TVisit; O: TVmObj); inline; overload;

{ making objects }
function NewStr(const S: string): TRef;
{ a str that lives for ever, one for each text }
function Intern(const S: string): TVmStr;
function InternObj(S: TVmStr): TVmStr;
function NewBytes(const S: RawByteString): TRef;
function NewInt(V: Int64): TRef;
function NewBig(const B: TBigNum): TRef;
function NewFloat(V: Double): TRef;
function NewBool(B: Boolean): TRef; inline;
function NewTuple(const A: TRefs): TRef;
function Tuple1(A: TVmObj): TRef;
function Tuple2(A, B: TVmObj): TRef;
function Tuple3(A, B, C: TVmObj): TRef;
function StrTuple(const A: array of string): TRef;
function NewList: TRef;
function ListOf(const A: TRefs): TRef;
{ list_resize of listobject.c: grow or shrink the capacity of L to
  hold NewSize items, with the overallocating growth pattern }
procedure ListResize(L: TVmList; NewSize: Int64);
function NewDict: TRef;
function None: TRef; inline;
function NotImpl: TRef; inline;

{ kinds }
function IsStr(O: TVmObj): Boolean; inline;
function IsInt(O: TVmObj): Boolean; inline;
function IsTuple(O: TVmObj): Boolean; inline;
function IsList(O: TVmObj): Boolean; inline;
function IsDict(O: TVmObj): Boolean; inline;
function IsType(O: TVmObj): Boolean; inline;
function IsFloat(O: TVmObj): Boolean; inline;
function IsBytes(O: TVmObj): Boolean; inline;
function IsExcType(O: TVmObj): Boolean;
function IsInst(O: TVmObj; T: TVmType): Boolean; inline;
{ the text of a str object }
function SOf(O: TVmObj): string; inline;
function SRef(const R: TRef): string;
function DictOf(const R: TRef): TVmDict; inline;
function TupleOf(const R: TRef): TVmTuple; inline;
function ListOfRef(const R: TRef): TVmList; inline;

{ errors, for "raise" }
function ErrOf(T: TVmType; const Msg: string): EVmError;
function ErrVal(T: TVmType; V: TVmObj): EVmError;
function ErrExc(E: TVmObj): EVmError;
function TypeErr(const Msg: string): EVmError;
function ValueErr(const Msg: string): EVmError;
function IndexErr(const Msg: string): EVmError;
function RuntimeErr(const Msg: string): EVmError;
function OverflowErr(const Msg: string): EVmError;
function SystemErr(const Msg: string): EVmError;
function KeyErr(Key: TVmObj): EVmError;
function AttrErr(O: TVmObj; Name: TVmObj; const Msg: string): EVmError;
{ "'x' object has no attribute 'y'" }
function NoAttr(O: TVmObj; Name: TVmObj): EVmError;
function StopErr(V: TVmObj): EVmError;
function ErrIs(E: Exception; T: TVmType): Boolean;

{ calls }
function MakeArgs(const A: TRefs; N: Integer; Kw: TVmTuple): TArgs;
function Call(F: TVmObj; const A: TArgs): TRef;
function Call0(F: TVmObj): TRef;
function Call1(F, A: TVmObj): TRef;
function Call2(F, A, B: TVmObj): TRef;
function Call3(F, A, B, C: TVmObj): TRef;
function CallRefs(F: TVmObj; const A: TRefs): TRef;
{ with a tuple and a dict, which may be nil }
function CallEx(F, Args, Kwargs: TVmObj): TRef;
function CallMethod(O: TVmObj; const Name: string;
  const A: array of TVmObj): TRef;
{ calls it with First before the other arguments }
function CallWithSelf(F, First: TVmObj; const A: TArgs): TRef;
{ the special method of the type of O, bound: nil if there is none }
function LookupSpecial(O: TVmObj; const Name: string): TRef;
{ AttributeError if there is none; CallMaybe: nil }
function CallSpec(O: TVmObj; const Name: string; const A: array of TVmObj):
  TRef;
function CallMaybe(O: TVmObj; const Name: string; const A: array of TVmObj):
  TRef;
procedure EnterCall(const Where: string);
procedure LeaveCall; inline;
{ the Python-level recursion check of _PyEval_EvalFrameDefault
  (_Py_EnterRecursivePy): the lower limit, no "where" suffix }
procedure EnterPyCall;
procedure LeavePyCall; inline;

{ arguments }
procedure CheckNoKw(const Fn: string; const A: TArgs);
procedure CheckPos(const Fn: string; const A: TArgs; Min, Max: Integer);
{ the arguments by position and by name: nil for one that is not given.
  Min are required; the first PosOnly of Names cannot be given by name; those
  from MaxPos on only by name }
type
  TObjs = array of TVmObj;
function ParseKw(const Fn: string; const A: TArgs;
  const Names: array of string; Min: Integer; PosOnly: Integer = 0;
  MaxPos: Integer = -1): TObjs;

{ attributes }
function TypeLookup(T: TVmType; Name: TVmStr): TVmObj;
function TypeLookupS(T: TVmType; const Name: string): TVmObj;
function GetAttr(O: TVmObj; Name: TVmObj): TRef;
function GetAttrS(O: TVmObj; const Name: string): TRef;
{ nil instead of an AttributeError }
function TryAttr(O: TVmObj; Name: TVmStr): TRef;
function TryAttrS(O: TVmObj; const Name: string): TRef;
procedure SetAttr(O, Name, V: TVmObj);
procedure SetAttrS(O: TVmObj; const Name: string; V: TVmObj);
function GenericGetAttr(O, Name: TVmObj): TRef;
function GenericLookup(O: TVmObj; Name: TVmStr): TRef;
procedure GenericSetAttr(O, Name, V: TVmObj);
function TypeGetAttr(O, Name: TVmObj): TRef;
function TypeAttr(T: TVmType; Name: TVmStr): TRef;
{ for LOAD_ATTR with a method call: the function without binding it, and
  True, if it takes the object as its first argument }
function GetMethod(O: TVmObj; Name: TVmStr; out M: TRef): Boolean;
function InstDict(O: TVmObj): TVmDict;

{ types }
function NewStatic(const Name: string; Base: TVmType; Cls: TVmClass;
  Flags: TTypeFlags = [tfBase]): TVmType;
{ PyType_Ready: after the slots and the methods are in place }
procedure ReadyType(T: TVmType);
function AddMethod(T: TVmType; const Name: string; Fn: TCallFn;
  Kind: TMethKind; Min: Integer = 0; Max: Integer = -1): TVmNative;
procedure AddStatic(T: TVmType; const Name: string; Fn: TCallFn;
  Kind: TMethKind; Min: Integer = 0; Max: Integer = -1);
procedure AddClassMethod(T: TVmType; const Name: string; Fn: TCallFn;
  Kind: TMethKind; Min: Integer = 0; Max: Integer = -1);
procedure AddGet(T: TVmType; const Name: string; G: TGetterFn;
  St: TSetterFn = nil; IsMember: Boolean = False);
function NewNative(const Name: string; Fn: TCallFn; Kind: TMethKind;
  Min: Integer = 0; Max: Integer = -1; SelfO: TVmObj = nil;
  ModO: TVmObj = nil): TRef;
procedure TypeModified(T: TVmType);
procedure UpdateSlotsOf(T: TVmType; Name: TVmStr);
function C3Mro(T: TVmType): TRef;
function ComputeMro(T: TVmType): TRef;
function SolidBase(T: TVmType): TVmType;
function BestBase(Bases: TVmTuple): TVmType;
procedure FixupSlots(T: TVmType);
function HashNotImpl(S: TVmObj): Int64;
function NextNotImpl(S: TVmObj): TRef;
function CallFound(D, O: TVmObj; const A: array of TVmObj): TRef;
function FuncStr(F: TVmObj): string;
function Plural(N: Integer): string;
function SeqIndex(K: TVmObj): Int64;
function AttrName(Name: TVmObj): TVmStr;
function NewWrapper(S: TVmObj; const A: TArgs): TRef;
function IterContains(S, V: TVmObj): Boolean;
{ an instance of T, of the right class and with room for its slots }
function Alloc(T: TVmType): TRef;
{ type(Name, Bases, Dict) of a class that is made here }
function MakeClass(const Name: string; const Bases: array of TVmType;
  Dict: TVmDict): TRef;
function TypeNew(Meta: TVmType; const A: TArgs): TRef;
function CalcMeta(Meta: TVmType; Bases: TVmTuple): TVmType;
function TypeDot(T: TVmType): string;
{ __module__ of a type, as an object }
function TypeModule(T: TVmType): TRef;
function TypeQualName(T: TVmType): string;
{ the part of a doc before "--" and the rest }
function SigOfDoc(const Name, Doc: string): TRef;
function TextOfDoc(const Name, Doc: string): TRef;

{ protocols }
function Repr(O: TVmObj): TRef;
function ReprS(O: TVmObj): string;
function Str(O: TVmObj): TRef;
function StrS(O: TVmObj): string;
function HashOf(O: TVmObj): Int64;
function Truth(O: TVmObj): Boolean;
function RichCompare(A, B: TVmObj; Op: Integer): TRef;
function CompareBool(A, B: TVmObj; Op: Integer): Boolean;
function EqBool(A, B: TVmObj): Boolean; inline;
function LenOf(O: TVmObj): Int64;
{ PyObject_LengthHint }
function LenHint(O: TVmObj; Default: Int64): Int64;
function GetItem(O, K: TVmObj): TRef;
procedure SetItem(O, K, V: TVmObj);
function Contains(O, V: TVmObj): Boolean;
function Iter(O: TVmObj): TRef;
{ nil at the end }
function IterNext(It: TVmObj): TRef;
function IsIterator(O: TVmObj): Boolean;
function IsIterable(O: TVmObj): Boolean;
function ToRefs(O: TVmObj): TRefs;
{ with its own message when O is not iterable }
function ToRefsMsg(O: TVmObj; const Msg: string): TRefs;
function ToTuple(O: TVmObj): TRef;
function Callable(O: TVmObj): Boolean; inline;
function IsInstance(O, Cls: TVmObj): Boolean;
function IsSubclass(C, Cls: TVmObj): Boolean;
{ without __instancecheck__ }
function RecIsInstance(O, Cls: TVmObj): Boolean;
function RecIsSubclass(C, Cls: TVmObj): Boolean;
function Binary(A, B: TVmObj; Sl: TSlot): TRef;
function InPlace(A, B: TVmObj; Sl: TSlot): TRef;
function Power(A, B, M: TVmObj): TRef;
function Unary(A: TVmObj; Sl: TSlot): TRef;
{ operator.index }
function Index(O: TVmObj): TRef;
{ as an Int64, clipped to its range if Clip; else OverflowError }
function IndexInt(O: TVmObj; Clip: Boolean = False): Int64;
function HasIndex(O: TVmObj): Boolean; inline;
function IntVal(O: TVmObj): Int64;
function BigOf(O: TVmObj): TBigNum;
{ PyFloat_AsDouble }
function FloatVal(O: TVmObj): Double;
function GetBuffer(O: TVmObj; out B: TBufInfo): Boolean;
function ReprEnter(O: TVmObj): Boolean;
procedure ReprLeave(O: TVmObj);
{ seq[i] of a type with sq_item }
function SeqItem(O: TVmObj; I: Int64): TRef;
function Mangle(const Cls, Name: string): string;
{ an index of a sequence: a negative one counts from the end }
function FixIndex(I, N: Int64): Int64; inline;

{ the collector }
function GcCollect(Gen: Integer = 2): Integer;
var
  GcEnabled: Boolean = True;
  GcThreshold: array[0..2] of Integer = (700, 10, 10);
  GcCounts: array[0..2] of Integer = (0, 0, 0);
  GcGarbage: TRef;
type
  TObjProc = procedure(O: TVmObj; Data: Pointer);
{ calls P for every object that the collector knows }
procedure GcEach(P: TObjProc; Data: Pointer);

{ makes object, type and the others of this unit, without their methods;
  done once }
procedure InitCore;

const
  OpNames: array[0..5] of string = ('<', '<=', '==', '!=', '>', '>=');

implementation

uses
  PyHash, StringX, PyStr;

const
  SpecialNames: array[TSpecial] of string = ('__init__', '__new__',
    '__repr__', '__str__', '__hash__', '__call__', '__getattribute__',
    '__getattr__', '__setattr__', '__delattr__', '__iter__', '__next__',
    '__get__', '__set__', '__delete__', '__del__', '__await__', '__aiter__',
    '__anext__', '__bool__', '__len__', '__getitem__', '__setitem__',
    '__delitem__', '__contains__', '__dict__', '__class__', '__module__',
    '__qualname__', '__name__', '__doc__', '__slots__', '__weakref__',
    '__classcell__', '__set_name__', '__init_subclass__',
    '__instancecheck__', '__subclasscheck__', '__abstractmethods__',
    '__bases__', '__mro__', '__missing__', '__length_hint__', '__eq__',
    '__classdictcell__', '__pow__', '__rpow__', '__ipow__', '__index__',
    '__int__', '__float__', '__class_getitem__', '__dir__',
    '__type_params__', 'mro', '__mro_entries__', '__trunc__');

{ ---- references ---- }

function Ob(const R: TRef): TVmObj;
begin
  if Pointer(R) = nil then
    Result := nil
  else
    Result := TVmObj(PtrUInt(Pointer(R)) - RefOffset);
end;

procedure PyVisit(V: TVisit; const R: TRef);
begin
  if R <> nil then
    V(Ob(R));
end;

procedure PyVisit(V: TVisit; O: TVmObj);
begin
  if O <> nil then
    V(O);
end;

function IPtr(O: TVmObj): Pointer;
begin
  if O = nil then
    Result := nil
  else
    Result := Pointer(PtrUInt(O) + RefOffset);
end;

{ ---- TArgs ---- }

function TArgs.Arg(I: Integer): TVmObj;
begin
  Result := TVmObj(PtrUInt(P[I]) - RefOffset);
end;

function TArgs.NKw: Integer;
begin
  if Kw = nil then
    Result := 0
  else
    Result := System.Length(Kw.A);
end;

function TArgs.Total: Integer;
begin
  Result := N + NKw;
end;

function TArgs.Skip(K: Integer): TArgs;
begin
  Result.P := P + K;
  Result.N := N - K;
  Result.Kw := Kw;
end;

function TArgs.KwArg(const Name: string): TVmObj;
var
  I: Integer;
begin
  for I := 0 to NKw - 1 do
    if TVmStr(Kw.Item(I)).S = Name then
      Exit(Arg(N + I));
  Result := nil;
end;

{ ---- the collector ---- }

type
  TGcSweep = class
    procedure Subtract(O: TVmObj);
    procedure Reach(O: TVmObj);
  end;

var
  { the three generations: rings through an object that is no object }
  GcHeads: array[0..2] of TVmObj;
  GcRunning: Boolean = False;
  GcStack: array of TVmObj;
  GcStackLen: Integer;
  GcSweep: TGcSweep;
  Nesting: Integer = 0;
  Waiting: array of TVmObj;

procedure TVmObj.Track;
var
  H: TVmObj;
begin
  if FGcNext <> nil then
    Exit;
  H := GcHeads[0];
  FGcPrev := H.FGcPrev;
  FGcNext := H;
  H.FGcPrev.FGcNext := Self;
  H.FGcPrev := Self;
  Inc(GcCounts[0]);
  if (GcCounts[0] > GcThreshold[0]) and GcEnabled and not GcRunning and
    (GcThreshold[0] <> 0) then
  begin
    if (GcCounts[2] > GcThreshold[2]) then
      GcCollect(2)
    else if GcCounts[1] > GcThreshold[1] then
      GcCollect(1)
    else
      GcCollect(0);
  end;
end;

procedure TVmObj.Untrack;
begin
  if FGcNext = nil then
    Exit;
  FGcPrev.FGcNext := FGcNext;
  FGcNext.FGcPrev := FGcPrev;
  FGcNext := nil;
  FGcPrev := nil;
  if GcCounts[0] > 0 then
    Dec(GcCounts[0]);
end;

function TVmObj.Tracked: Boolean;
begin
  Result := FGcNext <> nil;
end;

procedure GcMerge(FromList, ToList: TVmObj);
begin
  if FromList.FGcNext = FromList then
    Exit;
  ToList.FGcPrev.FGcNext := FromList.FGcNext;
  FromList.FGcNext.FGcPrev := ToList.FGcPrev;
  FromList.FGcPrev.FGcNext := ToList;
  ToList.FGcPrev := FromList.FGcPrev;
  FromList.FGcNext := FromList;
  FromList.FGcPrev := FromList;
end;

procedure TGcSweep.Subtract(O: TVmObj);
begin
  if (O <> nil) and (O.FGcRefs > 0) then
    Dec(O.FGcRefs);
end;

procedure TGcSweep.Reach(O: TVmObj);
begin
  if (O <> nil) and (O.FGcNext <> nil) and (O.FGcRefs > 0) and
    not O.FGcReach then
  begin
    O.FGcReach := True;
    if GcStackLen = Length(GcStack) then
      SetLength(GcStack, GcStackLen * 2 + 256);
    GcStack[GcStackLen] := O;
    Inc(GcStackLen);
  end;
end;

procedure GcHandleWeak(O: TVmObj; const Trash: TRefs); forward;

function GcCollect(Gen: Integer): Integer;
var
  I: Integer;
  Head, O, Young: TVmObj;
  Trash: TRefs;
  N: Integer;
  Alive: Boolean;
begin
  Result := 0;
  if GcRunning then
    Exit;
  GcRunning := True;
  try
    for I := 0 to Gen do
      GcCounts[I] := 0;
    if Gen < 2 then
      Inc(GcCounts[Gen + 1]);
    for I := 0 to Gen - 1 do
      GcMerge(GcHeads[I], GcHeads[Gen]);
    Head := GcHeads[Gen];
    { the references from outside: what is left after those from inside }
    O := Head.FGcNext;
    while O <> Head do
    begin
      O.FGcRefs := O.FRefs + 1;
      O.FGcReach := False;
      O := O.FGcNext;
    end;
    O := Head.FGcNext;
    while O <> Head do
    begin
      O.Traverse(@GcSweep.Subtract);
      O := O.FGcNext;
    end;
    GcStackLen := 0;
    O := Head.FGcNext;
    while O <> Head do
    begin
      if O.FGcRefs > 1 then
        GcSweep.Reach(O);
      O := O.FGcNext;
    end;
    while GcStackLen > 0 do
    begin
      Dec(GcStackLen);
      GcStack[GcStackLen].Traverse(@GcSweep.Reach);
    end;
    N := 0;
    Trash := nil;
    O := Head.FGcNext;
    while O <> Head do
    begin
      if not O.FGcReach then
      begin
        if N = Length(Trash) then
          SetLength(Trash, N * 2 + 64);
        O.FGcTrash := True;
        Trash[N] := O;
        Inc(N);
      end;
      O.FGcRefs := 0;
      O := O.FGcNext;
    end;
    SetLength(Trash, N);
    { the rest is older now }
    Young := Head;
    if Gen < 2 then
      GcMerge(Young, GcHeads[Gen + 1]);
    if N > 0 then
    begin
      for I := 0 to N - 1 do
        if Ob(Trash[I]).FWeak <> nil then
          GcHandleWeak(Ob(Trash[I]), Trash);
      Alive := False;
      for I := 0 to N - 1 do
      begin
        O := Ob(Trash[I]);
        if (O.Typ.S[sDel] <> nil) and not O.FFinalized then
        begin
          O.FFinalized := True;
          TDelFn(O.Typ.S[sDel])(O);
          Alive := True;
        end;
      end;
      if Alive then
      begin
        { a finalizer may have brought some back: count once more }
        for I := 0 to N - 1 do
        begin
          O := Ob(Trash[I]);
          O.FGcRefs := O.FRefs;
          O.FGcReach := False;
        end;
        for I := 0 to N - 1 do
          Ob(Trash[I]).Traverse(@GcSweep.Subtract);
        GcStackLen := 0;
        for I := 0 to N - 1 do
          if Ob(Trash[I]).FGcRefs > 1 then
            GcSweep.Reach(Ob(Trash[I]));
        while GcStackLen > 0 do
        begin
          Dec(GcStackLen);
          GcStack[GcStackLen].Traverse(@GcSweep.Reach);
        end;
        for I := 0 to N - 1 do
        begin
          O := Ob(Trash[I]);
          O.FGcRefs := 0;
          if O.FGcReach then
          begin
            O.FGcTrash := False;
            Trash[I] := nil;
          end;
        end;
      end;
      for I := 0 to High(Trash) do
        if Trash[I] <> nil then
        begin
          Inc(Result);
          Ob(Trash[I]).ClearRefs;
          Trash[I] := nil;
        end;
    end;
  finally
    GcRunning := False;
  end;
end;

procedure GcEach(P: TObjProc; Data: Pointer);
var
  I: Integer;
  O: TVmObj;
begin
  for I := 0 to 2 do
  begin
    O := GcHeads[I].FGcNext;
    while O <> GcHeads[I] do
    begin
      P(O, Data);
      O := O.FGcNext;
    end;
  end;
end;

{ ---- TVmObj ---- }

function TVmObj.QueryInterface({$IFDEF FPC_HAS_CONSTREF} constref {$ELSE}
  const {$ENDIF} IId: TGuid; out Obj): LongInt;
  {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
begin
  if GetInterface(IId, Obj) then
    Result := S_OK
  else
    Result := LongInt(E_NOINTERFACE);
end;

function TVmObj._AddRef: LongInt;
  {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
begin
  Inc(FRefs);
  Result := FRefs;
end;

function TVmObj._Release: LongInt;
  {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
begin
  Dec(FRefs);
  Result := FRefs;
  if Result = 0 then
    Dealloc;
end;

constructor TVmObj.Create(AType: TVmType);
begin
  inherited Create;
  FTyp := AType;
  if AType <> nil then
    Inc(AType.FRefs);
end;

destructor TVmObj.Destroy;
begin
  Untrack;
  inherited Destroy;
end;

procedure TVmObj.SetType(AType: TVmType);
var
  Old: TVmType;
begin
  Old := FTyp;
  Inc(AType.FRefs);
  FTyp := AType;
  if Old <> nil then
    Old._Release;
end;

procedure TVmObj.Traverse(V: TVisit);
var
  I: Integer;
begin
  PyVisit(V, FDict);
  for I := 0 to High(FSlots) do
    PyVisit(V, FSlots[I]);
  if (FTyp <> nil) and (tfHeap in FTyp.Flags) then
    V(FTyp);
end;

procedure TVmObj.ClearRefs;
var
  I: Integer;
begin
  if Ob(FDict) is TVmDict then
    DictOf(FDict).Clear;
  for I := 0 to High(FSlots) do
    FSlots[I] := nil;
end;

{ PyObject_ClearWeakRefs: the callbacks run while Keep holds the
  references }
procedure ClearWeak(O: TVmObj; InTrash: Boolean);
var
  W: TVmWeak;
  Calls: TRefs;
  N, I: Integer;
  Cb: TRef;
begin
  Calls := nil;
  N := 0;
  while O.FWeak <> nil do
  begin
    W := O.FWeak;
    if (W.Callback <> nil) and (W.FRefs > 0) and
      not (InTrash and W.FGcTrash) then
    begin
      SetLength(Calls, N + 1);
      Calls[N] := W;
      Inc(N);
    end;
    W.Detach;
  end;
  for I := 0 to N - 1 do
  begin
    W := TVmWeak(Ob(Calls[I]));
    Cb := W.Callback;
    W.Callback := nil;
    try
      Call1(Ob(Cb), W);
    except
      on E: EVmError do
        if Assigned(Unraisable) then
          Unraisable(Ob(E.Val), '', Ob(Cb));
    end;
  end;
end;

procedure GcHandleWeak(O: TVmObj; const Trash: TRefs);
begin
  if Length(Trash) > 0 then
    ClearWeak(O, True);
end;

procedure TVmObj.Dealloc;
var
  T: TVmType;
  O: TVmObj;
  N: Integer;
begin
  T := FTyp;
  if (T.S[sDel] <> nil) and not FFinalized then
  begin
    FFinalized := True;
    FRefs := 1;
    TDelFn(T.S[sDel])(Self);
    Dec(FRefs);
    if FRefs > 0 then
      Exit;
  end;
  if FWeak <> nil then
  begin
    FRefs := 1;
    ClearWeak(Self, False);
    FRefs := 0;
  end;
  Untrack;
  { nobody can get it any more }
  FRefs := 1 shl 30;
  if Nesting > 100 then
  begin
    SetLength(Waiting, Length(Waiting) + 1);
    Waiting[High(Waiting)] := Self;
    Exit;
  end;
  Inc(Nesting);
  Destroy;
  T._Release;
  Dec(Nesting);
  while (Nesting = 0) and (Length(Waiting) > 0) do
  begin
    N := High(Waiting);
    O := Waiting[N];
    SetLength(Waiting, N);
    T := O.FTyp;
    Inc(Nesting);
    O.Destroy;
    T._Release;
    Dec(Nesting);
  end;
end;

{ ---- TVmType ---- }

destructor TVmType.Destroy;
var
  I, J: Integer;
  B: TVmType;
  T: TVmTuple;
begin
  T := TVmTuple(Ob(Bases));
  if T <> nil then
    for I := 0 to T.Count - 1 do
    begin
      B := TVmType(T.Item(I));
      for J := 0 to High(B.Subs) do
        if B.Subs[J] = Self then
        begin
          Delete(B.Subs, J, 1);
          Break;
        end;
    end;
  inherited Destroy;
end;

procedure TVmType.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  PyVisit(V, Bases);
  PyVisit(V, MroRef);
  PyVisit(V, QualName);
  PyVisit(V, SlotNames);
end;

procedure TVmType.ClearRefs;
begin
  TypeModified(Self);
  if FDict <> nil then
    DictOf(FDict).Clear;
  { the mro holds the type itself }
  MroRef := nil;
end;

function TVmType.Dict: TVmDict;
begin
  Result := TVmDict(Ob(FDict));
end;

function TVmType.Mro: TVmTuple;
begin
  Result := TVmTuple(Ob(MroRef));
end;

function TVmType.IsSub(T: TVmType): Boolean;
var
  M: TVmTuple;
  I: Integer;
  B: TVmType;
begin
  if Self = T then
    Exit(True);
  M := TVmTuple(Ob(MroRef));
  if M <> nil then
  begin
    for I := 0 to High(M.A) do
      if Ob(M.A[I]) = T then
        Exit(True);
    Exit(False);
  end;
  B := Self;
  while B <> nil do
  begin
    if B = T then
      Exit(True);
    B := B.Base;
  end;
  Result := T = tyObject;
end;

{ ---- str ---- }

function TVmStr.Len: Int64;
var
  I: Integer;
begin
  if FLen = 0 then
  begin
    { one more than the length, so that 0 is "not known" }
    FLen := 1;
    for I := 1 to System.Length(S) do
      if Ord(S[I]) and $C0 <> $80 then
        Inc(FLen);
    FAscii := FLen - 1 = System.Length(S);
  end;
  Result := FLen - 1;
end;

function TVmStr.IsAscii: Boolean;
begin
  Len;
  Result := FAscii;
end;

function TVmStr.Hash: Int64;
begin
  if not FHashed then
  begin
    FHash := PyHash.HashStr(S);
    FHashed := True;
  end;
  Result := FHash;
end;

function TVmStr.Cps: TIntArray;
begin
  if FCps = nil then
    FCps := PyStr.CodePoints(S);
  Result := FCps;
end;

{ ---- tuple and list ---- }

procedure TVmTuple.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  for I := 0 to High(A) do
    PyVisit(V, A[I]);
end;

procedure TVmTuple.ClearRefs;
begin
  inherited ClearRefs;
end;

function TVmTuple.Count: Integer;
begin
  Result := System.Length(A);
end;

function TVmTuple.Item(I: Integer): TVmObj;
begin
  Result := Ob(A[I]);
end;

procedure TVmList.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  for I := 0 to Count - 1 do
    PyVisit(V, A[I]);
end;

procedure TVmList.ClearRefs;
begin
  inherited ClearRefs;
  Clear;
end;

function TVmList.Item(I: Integer): TVmObj;
begin
  Result := Ob(A[I]);
end;

{ list_resize: the capacity of A is the allocated of CPython and
  follows its growth pattern; the size itself is set by the caller }
procedure ListResize(L: TVmList; NewSize: Int64);
var
  Alloc, NewAlloc: Int64;
begin
  Alloc := System.Length(L.A);
  if (Alloc >= NewSize) and (NewSize >= Alloc div 2) then
    Exit; { bypass: a previous overallocation is large enough }
  NewAlloc := (NewSize + (NewSize div 8) + 6) and not 3;
  { do not overallocate if the new size is closer to the overallocated
    size than to the old size }
  if NewSize - L.Count > NewAlloc - NewSize then
    NewAlloc := (NewSize + 3) and not 3;
  if NewSize = 0 then
    NewAlloc := 0;
  SetLength(L.A, NewAlloc);
end;

procedure TVmList.Append(X: TVmObj);
begin
  ListResize(Self, Count + 1);
  A[Count] := X;
  Inc(Count);
  Changed := True;
end;

procedure TVmList.Insert(I: Integer; X: TVmObj);
var
  P: Pointer;
begin
  ListResize(Self, Count + 1);
  { the clamping of ins1 of listobject.c }
  if I < 0 then
  begin
    Inc(I, Count);
    if I < 0 then
      I := 0;
  end;
  if I > Count then
    I := Count;
  P := Pointer(A[Count]);
  if I < Count then
  begin
    Move(A[I], A[I + 1], (Count - I) * SizeOf(Pointer));
    Pointer(A[I]) := P;
  end;
  A[I] := X;
  Inc(Count);
  Changed := True;
end;

procedure TVmList.Delete(I, N: Integer);
var
  Old: TRefs;
  J: Integer;
begin
  if N <= 0 then
    Exit;
  Old := nil;
  SetLength(Old, N);
  Move(A[I], Old[0], N * SizeOf(Pointer));
  { not when nothing moves: A[I + N] can be behind the array }
  if Count - I - N > 0 then
    Move(A[I + N], A[I], (Count - I - N) * SizeOf(Pointer));
  for J := Count - N to Count - 1 do
    Pointer(A[J]) := nil;
  Dec(Count, N);
  Changed := True;
  ListResize(Self, Count);
  Old := nil;
end;

procedure TVmList.Clear;
var
  Old: TRefs;
begin
  Old := A;
  A := nil;
  Count := 0;
  Changed := True;
  Old := nil;
end;

function TVmList.ToTuple: TRef;
begin
  Result := NewTuple(Copy(A, 0, Count));
end;

{ ---- dict ---- }

const
  ixEmpty = -1;
  ixDummy = -2;

procedure TVmDict.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  { dict_traverse of dictobject.c: the keys of a unicode table are
    strings, which the garbage collector does not track, so only the
    values are visited; a general table visits the value and then the
    key of each live entry, and Py_VISIT leaves out the nil of a dummy
    entry }
  if General then
  begin
    for I := 0 to EntryCount - 1 do
      if Entries[I].Key <> nil then
      begin
        PyVisit(V, Entries[I].Value);
        PyVisit(V, Entries[I].Key);
      end;
  end
  else
  begin
    for I := 0 to EntryCount - 1 do
      if Entries[I].Key <> nil then
        PyVisit(V, Entries[I].Value);
  end;
end;

procedure TVmDict.ClearRefs;
begin
  inherited ClearRefs;
  Clear;
end;

{ calculate_log2_keysize of dictobject.c: the log2 of the smallest
  table of at least 8 slots that minsize fits into }
function CalcLog2KeySize(MinSize: Int64): Integer;
var
  M: Int64;
begin
  M := (MinSize or 8) - 1;
  M := M or 7;
  Result := 0;
  while M <> 0 do
  begin
    M := M shr 1;
    Inc(Result);
  end;
end;

{ dictresize: a new table of 1 shl Log2Size, the dummy entries
  compacted away; dk_usable is what USABLE_FRACTION leaves after the
  entries that are there }
procedure TVmDict.Resize(Log2Size: Integer);
var
  Size: LongWord;
  I, J: Integer;
  P: QWord;
  Ix: LongWord;
begin
  Size := LongWord(1) shl Log2Size;
  { no gaps }
  if Count < EntryCount then
  begin
    J := 0;
    for I := 0 to EntryCount - 1 do
      if Entries[I].Key <> nil then
      begin
        if I <> J then
        begin
          Entries[J].Hash := Entries[I].Hash;
          Pointer(Entries[J].Key) := Pointer(Entries[I].Key);
          Pointer(Entries[J].Value) := Pointer(Entries[I].Value);
          Pointer(Entries[I].Key) := nil;
          Pointer(Entries[I].Value) := nil;
        end;
        Inc(J);
      end;
    EntryCount := J;
  end;
  SetLength(Entries, Size * 2 div 3 + 1);
  if LongWord(System.Length(FIndex)) <> Size then
  begin
    FIndex := nil;
    SetLength(FIndex, Size);
  end;
  for I := 0 to Integer(Size) - 1 do
    FIndex[I] := ixEmpty;
  FMask := Size - 1;
  for I := 0 to EntryCount - 1 do
  begin
    P := QWord(Entries[I].Hash);
    Ix := LongWord(P) and FMask;
    while FIndex[Ix] <> ixEmpty do
    begin
      P := P shr 5;
      {$PUSH}{$Q-}{$R-}
      Ix := LongWord((QWord(Ix) * 5 + P + 1) and FMask);
      {$POP}
    end;
    FIndex[Ix] := I;
  end;
  FFill := EntryCount;
  Usable := Integer(Size * 2 div 3) - EntryCount;
end;

{ the place in Entries, or -1; Slot is the one in the table }
function TVmDict.FindSlot(K: TVmObj; H: Int64; out Slot: LongWord): LongInt;
var
  P, Ver: QWord;
  Ix: LongWord;
  I: LongInt;
  O: TVmObj;
  Keep: TRef;
  Same: Boolean;
  KStr: Boolean;
label
  Again;
begin
  Slot := 0;
  if Count = 0 then
    Exit(-1);
  KStr := K.FTyp = tyStr;
Again:
  P := QWord(H);
  Ix := LongWord(P) and FMask;
  while True do
  begin
    I := FIndex[Ix];
    if I = ixEmpty then
      Exit(-1);
    if (I >= 0) and (Entries[I].Hash = H) then
    begin
      O := Ob(Entries[I].Key);
      if O = K then
      begin
        Slot := Ix;
        Exit(I);
      end;
      if KStr and (O.FTyp = tyStr) then
      begin
        if TVmStr(O).S = TVmStr(K).S then
        begin
          Slot := Ix;
          Exit(I);
        end;
      end
      else
      begin
        Ver := Version;
        Keep := O;
        Same := CompareBool(O, K, opEq);
        { the comparison has changed the dict }
        if Ver <> Version then
        begin
          if Count = 0 then
            Exit(-1);
          goto Again;
        end;
        if Same then
        begin
          Slot := Ix;
          Exit(I);
        end;
      end;
    end;
    P := P shr 5;
    {$PUSH}{$Q-}{$R-}
    Ix := LongWord((QWord(Ix) * 5 + P + 1) and FMask);
    {$POP}
  end;
end;

function TVmDict.Find(K: TVmObj; H: Int64): Integer;
var
  Slot: LongWord;
begin
  Result := FindSlot(K, H, Slot);
end;

function TVmDict.GetH(K: TVmObj; H: Int64): TVmObj;
var
  I: Integer;
  Slot: LongWord;
begin
  I := FindSlot(K, H, Slot);
  if I < 0 then
    Result := nil
  else
    Result := Ob(Entries[I].Value);
end;

function TVmDict.Get(K: TVmObj): TVmObj;
begin
  if K.FTyp = tyStr then
    Result := GetH(K, TVmStr(K).Hash)
  else
    Result := GetH(K, HashOf(K));
end;

function TVmDict.GetS(const K: string): TVmObj;
begin
  Result := Get(Intern(K));
end;

procedure TVmDict.PutH(K, V: TVmObj; H: Int64);
var
  I: Integer;
  Slot, Ix: LongWord;
  P: QWord;
  Old: TRef;
begin
  { insertdict: a key that is not exactly str turns a unicode table
    general, and resizes it to the growth rate first }
  if not General and (K.FTyp <> tyStr) then
  begin
    Resize(CalcLog2KeySize(Count * 3));
    General := True;
  end;
  I := FindSlot(K, H, Slot);
  Inc(Version);
  if I >= 0 then
  begin
    Old := Entries[I].Value;
    Entries[I].Value := V;
    Old := nil;
    Exit;
  end;
  if FIndex = nil then
  begin
    { insert_to_emptydict: a fresh table of the minimum size, unicode
      when the first key is exactly str }
    Resize(3);
    General := K.FTyp <> tyStr;
  end
  else if Usable <= 0 then
    { insertion_resize: GROWTH_RATE is used * 3 }
    Resize(CalcLog2KeySize(Count * 3));
  P := QWord(H);
  Ix := LongWord(P) and FMask;
  while FIndex[Ix] >= 0 do
  begin
    P := P shr 5;
    {$PUSH}{$Q-}{$R-}
    Ix := LongWord((QWord(Ix) * 5 + P + 1) and FMask);
    {$POP}
  end;
  if FIndex[Ix] = ixEmpty then
    Inc(FFill);
  FIndex[Ix] := EntryCount;
  with Entries[EntryCount] do
  begin
    Hash := H;
    Key := K;
    Value := V;
  end;
  Inc(EntryCount);
  Inc(Count);
  Dec(Usable);
end;

procedure TVmDict.Put(K, V: TVmObj);
begin
  if K.FTyp = tyStr then
    PutH(K, V, TVmStr(K).Hash)
  else
    PutH(K, V, HashOf(K));
end;

procedure TVmDict.PutS(const K: string; V: TVmObj);
begin
  Put(Intern(K), V);
end;

function TVmDict.DelH(K: TVmObj; H: Int64): Boolean;
var
  I: Integer;
  Slot: LongWord;
  OldK, OldV: TRef;
begin
  I := FindSlot(K, H, Slot);
  Result := I >= 0;
  if not Result then
    Exit;
  Inc(Version);
  FIndex[Slot] := ixDummy;
  Dec(Count);
  OldK := Entries[I].Key;
  OldV := Entries[I].Value;
  Entries[I].Key := nil;
  Entries[I].Value := nil;
  if I = EntryCount - 1 then
    Dec(EntryCount);
end;

function TVmDict.Del(K: TVmObj): Boolean;
begin
  Result := DelH(K, HashOf(K));
end;

function TVmDict.DelS(const K: string): Boolean;
begin
  Result := Del(Intern(K));
end;

procedure TVmDict.DeleteAt(I: Integer);
var
  K: TRef;
begin
  K := Entries[I].Key;
  DelH(Ob(K), Entries[I].Hash);
end;

procedure TVmDict.Clear;
var
  Old: array of TDictEntry;
begin
  Inc(Version);
  Old := Entries;
  Entries := nil;
  FIndex := nil;
  FMask := 0;
  FFill := 0;
  EntryCount := 0;
  Count := 0;
  Usable := 0;
  General := False;
  Old := nil;
end;

function TVmDict.Next(var Pos: Integer; out K, V: TVmObj): Boolean;
begin
  while Pos < EntryCount do
  begin
    if Entries[Pos].Key <> nil then
    begin
      K := Ob(Entries[Pos].Key);
      V := Ob(Entries[Pos].Value);
      Inc(Pos);
      Exit(True);
    end;
    Inc(Pos);
  end;
  K := nil;
  V := nil;
  Result := False;
end;

procedure TVmDict.Assign(D: TVmDict);
begin
  Clear;
  Entries := Copy(D.Entries);
  FIndex := Copy(D.FIndex);
  FMask := D.FMask;
  FFill := D.FFill;
  EntryCount := D.EntryCount;
  Count := D.Count;
  Usable := D.Usable;
  General := D.General;
end;

{ a clone of the table, dummies included; the dict_copy of CPython
  with its compaction for many dummies is VmSeq.DictCopyPort }
function TVmDict.CopyDict: TRef;
begin
  Result := NewDict;
  DictOf(Result).Assign(Self);
end;

{ estimate_log2_keysize of dictobject.c: the log2 of a table that
  holds N entries without resizing }
function EstimateLog2KeySize(N: Int64): Integer;
begin
  Result := CalcLog2KeySize((N * 3 + 1) div 2);
end;

{ dict_merge of dictobject.c for a concrete dict as the source:
  a clean source merges into an empty target by cloning its table,
  and otherwise the target is resized once for the expected size
  before the keys are inserted one by one. Override is 1 to replace,
  0 to keep what is there, and 2 to raise KeyError for a key that is
  there already }
procedure TVmDict.MergeDict(Other: TVmDict; Override: Integer);
var
  Pos, OrigCount: Integer;
  K, V: TVmObj;
begin
  if (Other = Self) or (Other.Count = 0) then
    Exit;
  if Count = 0 then
  begin
    { the target is empty: a clean source is cloned outright }
    if (Other.Count = Other.EntryCount) and
      ((Other.TableSize = 8) or
      ((Other.TableSize div 2) * 2 div 3 < Other.Count)) then
    begin
      Assign(Other);
      Exit;
    end;
  end;
  { one big resize at the start, rather than incrementally resizing
    as new items are inserted; the kind of the keys is the kind of
    the source, unless the target was general already }
  if (TableSize * 2 div 3) < Other.Count then
  begin
    Resize(EstimateLog2KeySize(Count + Other.Count));
    General := General or Other.General;
  end;
  OrigCount := Other.EntryCount;
  Pos := 0;
  while Other.Next(Pos, K, V) do
  begin
    if Override = 1 then
      Put(K, V)
    else if Get(K) = nil then
      Put(K, V)
    else if Override <> 0 then
      raise KeyErr(K);
    if OrigCount <> Other.EntryCount then
      raise RuntimeErr('dict mutated during update');
  end;
end;

function TVmDict.TableSize: LongWord;
begin
  Result := FMask + 1;
end;

{ ---- weak references ---- }

destructor TVmWeak.Destroy;
begin
  Detach;
  inherited Destroy;
end;

procedure TVmWeak.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  PyVisit(V, Callback);
end;

procedure TVmWeak.ClearRefs;
begin
  inherited ClearRefs;
  Callback := nil;
end;

procedure TVmWeak.Attach(O: TVmObj);
begin
  Target := O;
  NextW := O.FWeak;
  PrevW := nil;
  if NextW <> nil then
    NextW.PrevW := Self;
  O.FWeak := Self;
end;

procedure TVmWeak.Detach;
begin
  if Target = nil then
    Exit;
  if PrevW <> nil then
    PrevW.NextW := NextW
  else
    Target.FWeak := NextW;
  if NextW <> nil then
    NextW.PrevW := PrevW;
  PrevW := nil;
  NextW := nil;
  Target := nil;
end;

procedure TVmCell.Traverse(Vi: TVisit);
begin
  inherited Traverse(Vi);
  PyVisit(Vi, V);
end;

procedure TVmCell.ClearRefs;
begin
  inherited ClearRefs;
  V := nil;
end;

procedure TVmNative.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  PyVisit(V, SelfRef);
  PyVisit(V, ModRef);
end;

procedure TVmNative.ClearRefs;
begin
  inherited ClearRefs;
  SelfRef := nil;
  ModRef := nil;
end;

procedure TVmExc.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  PyVisit(V, Args);
  PyVisit(V, Trace);
  PyVisit(V, Context);
  PyVisit(V, Cause);
  PyVisit(V, Notes);
  for I := 0 to High(Extra) do
    PyVisit(V, Extra[I]);
end;

procedure TVmExc.ClearRefs;
var
  I: Integer;
begin
  inherited ClearRefs;
  Args := nil;
  Trace := nil;
  Context := nil;
  Cause := nil;
  for I := 0 to High(Extra) do
    Extra[I] := nil;
end;

constructor EVmError.CreateOf(const V: TRef);
begin
  inherited Create('');
  Val := V;
  Message := Ob(V).Typ.Name;
end;

function EVmError.Exc: TVmExc;
begin
  Result := TVmExc(Ob(Val));
end;

{ ---- making objects ---- }

var
  Interned: TVmDict;
  SmallInts: array[-5..256] of TRef;
  Latin: array[0..127] of TRef;

function None: TRef;
begin
  Result := NoneO;
end;

function NotImpl: TRef;
begin
  Result := NotImplO;
end;

function NewStr(const S: string): TRef;
var
  O: TVmStr;
begin
  if S = '' then
    Exit(EmptyStr);
  if (Length(S) = 1) and (Ord(S[1]) < 128) then
    Exit(Latin[Ord(S[1])]);
  O := TVmStr.Create(tyStr);
  O.S := S;
  Result := O;
end;

function InternObj(S: TVmStr): TVmStr;
var
  O: TVmObj;
begin
  if S.FInterned then
    Exit(S);
  O := Interned.GetH(S, S.Hash);
  if O <> nil then
    Exit(TVmStr(O));
  if S.FTyp <> tyStr then
    Exit(Intern(S.S));
  S.FInterned := True;
  Interned.PutH(S, S, S.Hash);
  Result := S;
end;

var
  { the constants of this program come with the same address each time }
  InternCache: array[0..1023] of record
    P: Pointer;
    O: TVmStr;
  end;

function Intern(const S: string): TVmStr;
var
  O: TVmStr;
  R: TRef;
  H: PtrUInt;
begin
  if (Length(S) = 1) and (Ord(S[1]) < 128) then
    Exit(TVmStr(Ob(Latin[Ord(S[1])])));
  H := (PtrUInt(Pointer(S)) shr 3) and 1023;
  if (InternCache[H].P = Pointer(S)) and (InternCache[H].O <> nil) and
    (InternCache[H].O.S = S) then
    Exit(InternCache[H].O);
  O := TVmStr.Create(tyStr);
  O.S := S;
  R := O;
  Result := InternObj(O);
  InternCache[H].P := Pointer(S);
  InternCache[H].O := Result;
end;

function NewBytes(const S: RawByteString): TRef;
var
  O: TVmBytes;
begin
  if (S = '') and (EmptyBytes <> nil) then
    Exit(EmptyBytes);
  O := TVmBytes.Create(tyBytes);
  O.S := S;
  Result := O;
end;

function NewInt(V: Int64): TRef;
var
  O: TVmInt;
begin
  if (V >= -5) and (V <= 256) then
    Exit(SmallInts[V]);
  O := TVmInt.Create(tyInt);
  O.V := V;
  Result := O;
end;

function NewBig(const B: TBigNum): TRef;
var
  O: TVmInt;
  V: Int64;
begin
  if BigTryToInt64(B, V) then
    Exit(NewInt(V));
  O := TVmInt.Create(tyInt);
  O.IsBig := True;
  O.Big := B;
  Result := O;
end;

function NewFloat(V: Double): TRef;
var
  O: TVmFloat;
begin
  O := TVmFloat.Create(tyFloat);
  O.V := V;
  Result := O;
end;

function NewBool(B: Boolean): TRef;
begin
  if B then
    Result := TrueO
  else
    Result := FalseO;
end;

function NewTuple(const A: TRefs): TRef;
var
  O: TVmTuple;
begin
  if (A = nil) and (EmptyTuple <> nil) then
    Exit(EmptyTuple);
  O := TVmTuple.Create(tyTuple);
  { copy the array, so that a caller that goes on changing its array
    does not change the tuple }
  O.A := Copy(A);
  Result := O;
  O.Track;
end;

function Tuple1(A: TVmObj): TRef;
var
  R: TRefs;
begin
  R := nil;
  SetLength(R, 1);
  R[0] := A;
  Result := NewTuple(R);
end;

function Tuple2(A, B: TVmObj): TRef;
var
  R: TRefs;
begin
  R := nil;
  SetLength(R, 2);
  R[0] := A;
  R[1] := B;
  Result := NewTuple(R);
end;

function Tuple3(A, B, C: TVmObj): TRef;
var
  R: TRefs;
begin
  R := nil;
  SetLength(R, 3);
  R[0] := A;
  R[1] := B;
  R[2] := C;
  Result := NewTuple(R);
end;

function StrTuple(const A: array of string): TRef;
var
  R: TRefs;
  I: Integer;
begin
  R := nil;
  SetLength(R, Length(A));
  for I := 0 to High(A) do
    R[I] := Intern(A[I]);
  Result := NewTuple(R);
end;

function NewList: TRef;
var
  O: TVmList;
begin
  O := TVmList.Create(tyList);
  Result := O;
  O.Track;
end;

function ListOf(const A: TRefs): TRef;
begin
  Result := NewList;
  TVmList(Ob(Result)).A := A;
  TVmList(Ob(Result)).Count := Length(A);
end;

function NewDict: TRef;
var
  O: TVmDict;
begin
  O := TVmDict.Create(tyDict);
  Result := O;
  O.Track;
end;

function IsStr(O: TVmObj): Boolean;
begin
  Result := O is TVmStr;
end;

function IsInt(O: TVmObj): Boolean;
begin
  Result := O is TVmInt;
end;

function IsTuple(O: TVmObj): Boolean;
begin
  Result := O is TVmTuple;
end;

function IsList(O: TVmObj): Boolean;
begin
  Result := O is TVmList;
end;

function IsDict(O: TVmObj): Boolean;
begin
  Result := O is TVmDict;
end;

function IsType(O: TVmObj): Boolean;
begin
  Result := O is TVmType;
end;

function IsFloat(O: TVmObj): Boolean;
begin
  Result := O is TVmFloat;
end;

function IsBytes(O: TVmObj): Boolean;
begin
  Result := (O is TVmBytes) and O.Typ.IsSub(tyBytes);
end;

function IsExcType(O: TVmObj): Boolean;
begin
  Result := (O is TVmType) and TVmType(O).IsSub(exBaseException);
end;

function IsInst(O: TVmObj; T: TVmType): Boolean;
begin
  Result := (O.FTyp = T) or O.FTyp.IsSub(T);
end;

function SOf(O: TVmObj): string;
begin
  Result := TVmStr(O).S;
end;

function SRef(const R: TRef): string;
begin
  Result := TVmStr(Ob(R)).S;
end;

function DictOf(const R: TRef): TVmDict;
begin
  Result := TVmDict(Ob(R));
end;

function TupleOf(const R: TRef): TVmTuple;
begin
  Result := TVmTuple(Ob(R));
end;

function ListOfRef(const R: TRef): TVmList;
begin
  Result := TVmList(Ob(R));
end;

{ ---- errors ---- }

{ _PyErr_SetObject: the exception that is being handled is the context }
function ErrExc(E: TVmObj): EVmError;
var
  H, O, Cx: TVmObj;
  R: TRef;
begin
  R := E;
  if Assigned(HandledExc) then
  begin
    H := HandledExc();
    if (H <> nil) and (H <> NoneO) and (H <> E) then
    begin
      { no cycle }
      O := H;
      while (O <> nil) do
      begin
        Cx := Ob(TVmExc(O).Context);
        if Cx = E then
        begin
          TVmExc(O).Context := nil;
          Break;
        end;
        O := Cx;
      end;
      TVmExc(E).Context := H;
    end;
  end;
  Result := EVmError.CreateOf(R);
end;

function ErrVal(T: TVmType; V: TVmObj): EVmError;
var
  E: TRef;
begin
  E := Call1(T, V);
  Result := ErrExc(Ob(E));
end;

function ErrOf(T: TVmType; const Msg: string): EVmError;
var
  S: TRef;
begin
  S := NewStr(Msg);
  Result := ErrVal(T, Ob(S));
end;

function TypeErr(const Msg: string): EVmError;
begin
  Result := ErrOf(exTypeError, Msg);
end;

function ValueErr(const Msg: string): EVmError;
begin
  Result := ErrOf(exValueError, Msg);
end;

function IndexErr(const Msg: string): EVmError;
begin
  Result := ErrOf(exIndexError, Msg);
end;

function RuntimeErr(const Msg: string): EVmError;
begin
  Result := ErrOf(exRuntimeError, Msg);
end;

function OverflowErr(const Msg: string): EVmError;
begin
  Result := ErrOf(exOverflowError, Msg);
end;

function SystemErr(const Msg: string): EVmError;
begin
  Result := ErrOf(exSystemError, Msg);
end;

{ _PyErr_SetKeyError }
function KeyErr(Key: TVmObj): EVmError;
begin
  Result := ErrVal(exKeyError, Key);
end;

function AttrErr(O: TVmObj; Name: TVmObj; const Msg: string): EVmError;
begin
  Result := ErrOf(exAttributeError, Msg);
  with Result.Exc do
    if Length(Extra) >= 2 then
    begin
      Extra[0] := Name;
      Extra[1] := O;
    end;
end;

function NoAttr(O: TVmObj; Name: TVmObj): EVmError;
begin
  if O is TVmType then
    Result := AttrErr(O, Name, 'type object ''' + TVmType(O).Name +
      ''' has no attribute ''' + SOf(Name) + '''')
  else
    Result := AttrErr(O, Name, '''' + O.Typ.Name +
      ''' object has no attribute ''' + SOf(Name) + '''');
end;

function StopErr(V: TVmObj): EVmError;
var
  E: TRef;
begin
  if (V = nil) or (V = NoneO) then
    E := Call0(exStopIteration)
  else
    E := Call1(exStopIteration, V);
  Result := ErrExc(Ob(E));
end;

function ErrIs(E: Exception; T: TVmType): Boolean;
begin
  Result := (E is EVmError) and IsInst(Ob(EVmError(E).Val), T);
end;

{ ---- calls ---- }

function MakeArgs(const A: TRefs; N: Integer; Kw: TVmTuple): TArgs;
begin
  Result.P := Pointer(A);
  Result.N := N;
  Result.Kw := Kw;
end;

{ the lowest stack address a call may reach, computed by InitCore;
  EnterCall compares the stack pointer only with it }
var
  StackLimit: PtrUInt = 0;

procedure EnterCall(const Where: string);
var
  Here: PtrUInt;
begin
  Inc(Depth);
  Here := PtrUInt(@Here);
  if (Depth > CRecursionLimit) or (Here < StackLimit) then
  begin
    Dec(Depth);
    { the exception itself needs some room }
    Inc(CRecursionLimit, 50);
    try
      raise ErrOf(exRecursionError, 'maximum recursion depth exceeded' +
        Where);
    finally
      Dec(CRecursionLimit, 50);
    end;
  end;
end;

procedure LeaveCall;
begin
  Dec(Depth);
end;

{ _Py_EnterRecursivePy: the Python-level check of the eval frame, with
  the lower limit and without a "where" suffix }
procedure EnterPyCall;
var
  Here: PtrUInt;
begin
  Inc(PyDepth);
  Here := PtrUInt(@Here);
  if (PyDepth > RecursionLimit) or (Here < StackLimit) then
  begin
    Dec(PyDepth);
    { the exception itself needs some room }
    Inc(RecursionLimit, 50);
    try
      raise ErrOf(exRecursionError, 'maximum recursion depth exceeded');
    finally
      Dec(RecursionLimit, 50);
    end;
  end;
end;

procedure LeavePyCall;
begin
  Dec(PyDepth);
end;

function Call(F: TVmObj; const A: TArgs): TRef;
var
  Fn: CodePointer;
begin
  Fn := F.FTyp.S[sCall];
  if Fn = nil then
    raise TypeErr('''' + F.FTyp.Name + ''' object is not callable');
  Result := TCallFn(Fn)(F, A);
end;

const
  NoArgs: TArgs = (P: nil; N: 0; Kw: nil);

function Call0(F: TVmObj): TRef;
begin
  Result := Call(F, NoArgs);
end;

function Call1(F, A: TVmObj): TRef;
var
  X: array[0..0] of Pointer;
  Ar: TArgs;
begin
  X[0] := IPtr(A);
  Ar.P := @X[0];
  Ar.N := 1;
  Ar.Kw := nil;
  Result := Call(F, Ar);
end;

function Call2(F, A, B: TVmObj): TRef;
var
  X: array[0..1] of Pointer;
  Ar: TArgs;
begin
  X[0] := IPtr(A);
  X[1] := IPtr(B);
  Ar.P := @X[0];
  Ar.N := 2;
  Ar.Kw := nil;
  Result := Call(F, Ar);
end;

function Call3(F, A, B, C: TVmObj): TRef;
var
  X: array[0..2] of Pointer;
  Ar: TArgs;
begin
  X[0] := IPtr(A);
  X[1] := IPtr(B);
  X[2] := IPtr(C);
  Ar.P := @X[0];
  Ar.N := 3;
  Ar.Kw := nil;
  Result := Call(F, Ar);
end;

function CallRefs(F: TVmObj; const A: TRefs): TRef;
begin
  Result := Call(F, MakeArgs(A, Length(A), nil));
end;

{ the name that messages have for a function: _PyObject_FunctionStr }
function FuncStr(F: TVmObj): string;
var
  Q, M: TRef;
begin
  Q := TryAttr(F, Sp[pQualName]);
  if (Q = nil) or not IsStr(Ob(Q)) then
    Exit(StrS(F));
  Result := SRef(Q) + '()';
  M := TryAttr(F, Sp[pModule]);
  if (M <> nil) and IsStr(Ob(M)) and (SRef(M) <> 'builtins') then
    Result := SRef(M) + '.' + Result;
end;

function CallEx(F, Args, Kwargs: TVmObj): TRef;
var
  All: TRefs;
  Names: TRefs;
  NRef: TRef;
  T: TVmTuple;
  D: TVmDict;
  K, V: TVmObj;
  I, N, P: Integer;
begin
  T := TVmTuple(Args);
  if (Kwargs = nil) or (TVmDict(Kwargs).Count = 0) then
  begin
    if T = nil then
      Exit(Call0(F));
    Exit(Call(F, MakeArgs(T.A, Length(T.A), nil)));
  end;
  D := TVmDict(Kwargs);
  N := 0;
  if T <> nil then
    N := T.Count;
  All := nil;
  Names := nil;
  SetLength(All, N + D.Count);
  SetLength(Names, D.Count);
  for I := 0 to N - 1 do
    All[I] := T.A[I];
  P := 0;
  I := 0;
  while D.Next(P, K, V) do
  begin
    if not IsStr(K) then
      raise TypeErr('keywords must be strings');
    Names[I] := K;
    All[N + I] := V;
    Inc(I);
  end;
  NRef := NewTuple(Names);
  Result := Call(F, MakeArgs(All, N, TupleOf(NRef)));
end;

function CallWithSelf(F, First: TVmObj; const A: TArgs): TRef;
var
  Few: array[0..7] of Pointer;
  Many: array of Pointer;
  B: TArgs;
  I, T: Integer;
begin
  T := A.Total;
  B.N := A.N + 1;
  B.Kw := A.Kw;
  if T < 8 then
  begin
    Few[0] := IPtr(First);
    for I := 0 to T - 1 do
      Few[I + 1] := A.P[I];
    B.P := @Few[0];
    Result := Call(F, B);
  end
  else
  begin
    Many := nil;
    SetLength(Many, T + 1);
    Many[0] := IPtr(First);
    Move(A.P^, Many[1], T * SizeOf(Pointer));
    B.P := @Many[0];
    Result := Call(F, B);
  end;
end;

{ calls the function that a lookup in the type has found, for O }
function CallFound(D, O: TVmObj; const A: array of TVmObj): TRef;
var
  X: array[0..6] of Pointer;
  Ar: TArgs;
  I: Integer;
  F, Keep: TRef;
begin
  Keep := D;
  X[0] := IPtr(O);
  for I := 0 to High(A) do
    X[I + 1] := IPtr(A[I]);
  Ar.Kw := nil;
  if tfMethodDescr in D.FTyp.Flags then
  begin
    Ar.P := @X[0];
    Ar.N := Length(A) + 1;
    Exit(Call(D, Ar));
  end;
  F := Keep;
  if D.FTyp.S[sGet] <> nil then
    F := TTernaryFn(D.FTyp.S[sGet])(D, O, O.FTyp);
  Ar.P := @X[1];
  Ar.N := Length(A);
  Result := Call(Ob(F), Ar);
end;

function CallMaybe(O: TVmObj; const Name: string; const A: array of TVmObj):
  TRef;
var
  D: TVmObj;
begin
  D := TypeLookup(O.FTyp, Intern(Name));
  if D = nil then
    Exit(nil);
  Result := CallFound(D, O, A);
end;

function CallSpec(O: TVmObj; const Name: string; const A: array of TVmObj):
  TRef;
var
  D: TVmObj;
begin
  D := TypeLookup(O.FTyp, Intern(Name));
  if D = nil then
    raise ErrVal(exAttributeError, Intern(Name));
  Result := CallFound(D, O, A);
end;

function LookupSpecial(O: TVmObj; const Name: string): TRef;
var
  D: TVmObj;
begin
  D := TypeLookup(O.FTyp, Intern(Name));
  Result := D;
  if (D <> nil) and (D.FTyp.S[sGet] <> nil) then
    Result := TTernaryFn(D.FTyp.S[sGet])(D, O, O.FTyp);
end;

function CallMethod(O: TVmObj; const Name: string;
  const A: array of TVmObj): TRef;
var
  X: array[0..7] of Pointer;
  Ar: TArgs;
  I: Integer;
  M: TRef;
begin
  for I := 0 to High(A) do
    X[I + 1] := IPtr(A[I]);
  Ar.Kw := nil;
  if GetMethod(O, Intern(Name), M) then
  begin
    X[0] := IPtr(O);
    Ar.P := @X[0];
    Ar.N := Length(A) + 1;
  end
  else
  begin
    Ar.P := @X[1];
    Ar.N := Length(A);
  end;
  Result := Call(Ob(M), Ar);
end;

{ ---- arguments ---- }

function Plural(N: Integer): string;
begin
  if N = 1 then
    Result := ''
  else
    Result := 's';
end;

procedure CheckNoKw(const Fn: string; const A: TArgs);
begin
  if A.NKw > 0 then
    raise TypeErr(Fn + '() takes no keyword arguments');
end;

{ _PyArg_CheckPositional }
procedure CheckPos(const Fn: string; const A: TArgs; Min, Max: Integer);
begin
  CheckNoKw(Fn, A);
  if A.N < Min then
  begin
    if Min = Max then
      raise TypeErr(Format('%s expected %d argument%s, got %d',
        [Fn, Min, Plural(Min), A.N]));
    raise TypeErr(Format('%s expected at least %d argument%s, got %d',
      [Fn, Min, Plural(Min), A.N]));
  end;
  if (Max >= 0) and (A.N > Max) then
  begin
    if Min = Max then
      raise TypeErr(Format('%s expected %d argument%s, got %d',
        [Fn, Max, Plural(Max), A.N]));
    raise TypeErr(Format('%s expected at most %d argument%s, got %d',
      [Fn, Max, Plural(Max), A.N]));
  end;
end;

{ _PyArg_UnpackKeywords }
function ParseKw(const Fn: string; const A: TArgs;
  const Names: array of string; Min: Integer; PosOnly: Integer;
  MaxPos: Integer): TObjs;
var
  I, J, MinPos: Integer;
  K: string;
  Found: Boolean;
  More: string;
begin
  Result := nil;
  SetLength(Result, Length(Names));
  if MaxPos < 0 then
    MaxPos := Length(Names);
  MinPos := Min;
  if MinPos > MaxPos then
    MinPos := MaxPos;
  if A.Total > Length(Names) then
  begin
    K := 'keyword ';
    if A.N > 0 then
      K := '';
    { _PyArg_UnpackKeywords always says "at most" here }
    raise TypeErr(Format('%s() takes at most %d %sargument%s (%d given)',
      [Fn, Length(Names), K, Plural(Length(Names)), A.Total]));
  end;
  if A.N > MaxPos then
  begin
    if MaxPos = 0 then
      raise TypeErr(Fn + '() takes no positional arguments');
    { _PyArg_UnpackKeywords says "at most" when the format has '|',
      that is when not all the arguments are required, and "exactly"
      when it has none; Min < Length(Names) is the same condition }
    raise TypeErr(Format('%s() takes %s %d positional argument%s (%d given)',
      [Fn, BoolToStr(Min < Length(Names), 'at most', 'exactly'), MaxPos,
      Plural(MaxPos), A.N]));
  end;
  if A.N < PosOnly then
    if (A.N < MinPos) and (MinPos <= PosOnly) then
    begin
      More := 'at least';
      if PosOnly = MinPos then
        More := 'exactly';
      raise TypeErr(Format('%s() takes %s %d positional argument%s ' +
        '(%d given)', [Fn, More, MinPos, Plural(MinPos), A.N]));
    end;
  for I := 0 to A.N - 1 do
    Result[I] := A.Arg(I);
  for J := 0 to A.NKw - 1 do
  begin
    K := SOf(A.Kw.Item(J));
    Found := False;
    for I := PosOnly to High(Names) do
      if Names[I] = K then
      begin
        Found := True;
        if I < A.N then
          raise TypeErr(Format('argument for %s() given by name (''%s'') ' +
            'and position (%d)', [Fn, K, I + 1]));
        Result[I] := A.Arg(A.N + J);
        Break;
      end;
    if not Found then
    begin
      for I := 0 to Min - 1 do
        if Result[I] = nil then
        begin
          Found := False;
          More := Names[I];
          for MinPos := 0 to A.NKw - 1 do
            if SOf(A.Kw.Item(MinPos)) = More then
              Found := True;
          if not Found then
            raise TypeErr(Format('%s() missing required argument ''%s'' ' +
              '(pos %d)', [Fn, Names[I], I + 1]));
        end;
      raise TypeErr(Format('''%s'' is an invalid keyword argument for %s()',
        [K, Fn]));
    end;
  end;
  for I := 0 to Min - 1 do
    if Result[I] = nil then
      raise TypeErr(Format('%s() missing required argument ''%s'' (pos %d)',
        [Fn, Names[I], I + 1]));
end;

{ ---- looking up attributes ---- }

type
  TCacheEntry = record
    Ver: LongWord;
    Name: TVmStr;
    V: TVmObj;
  end;

var
  Cache: array[0..4095] of TCacheEntry;
  LastVersion: LongWord = 0;

procedure TypeModified(T: TVmType);
var
  I: Integer;
begin
  Inc(LastVersion);
  T.Version := LastVersion;
  for I := 0 to High(T.Subs) do
    TypeModified(T.Subs[I]);
end;

function TypeLookup(T: TVmType; Name: TVmStr): TVmObj;
var
  H: LongWord;
  M: TVmTuple;
  I: Integer;
  HV: Int64;
begin
  if not Name.FInterned then
    Name := InternObj(Name);
  H := (T.Version xor LongWord(PtrUInt(Name) shr 4)) and 4095;
  if (Cache[H].Ver = T.Version) and (Cache[H].Name = Name) then
    Exit(Cache[H].V);
  M := TVmTuple(Ob(T.MroRef));
  Result := nil;
  if M = nil then
    Exit;
  HV := Name.Hash;
  for I := 0 to High(M.A) do
  begin
    Result := TVmDict(Ob(TVmType(Ob(M.A[I])).FDict)).GetH(Name, HV);
    if Result <> nil then
      Break;
  end;
  Cache[H].Ver := T.Version;
  Cache[H].Name := Name;
  Cache[H].V := Result;
end;

function TypeLookupS(T: TVmType; const Name: string): TVmObj;
begin
  Result := TypeLookup(T, Intern(Name));
end;

function InstDict(O: TVmObj): TVmDict;
begin
  if (O.FDict = nil) and (tfDict in O.FTyp.Flags) then
    O.FDict := NewDict;
  Result := TVmDict(Ob(O.FDict));
end;

function GenericLookup(O: TVmObj; Name: TVmStr): TRef;
var
  D, V: TVmObj;
  Get: CodePointer;
  Keep: TRef;
begin
  D := TypeLookup(O.FTyp, Name);
  Get := nil;
  if D <> nil then
  begin
    Get := D.FTyp.S[sGet];
    if (Get <> nil) and (D.FTyp.S[sSet] <> nil) then
    begin
      Keep := D;
      Exit(TTernaryFn(Get)(D, O, O.FTyp));
    end;
  end;
  if O.FDict <> nil then
  begin
    V := TVmDict(Ob(O.FDict)).GetH(Name, Name.Hash);
    if V <> nil then
      Exit(V);
  end;
  if D = nil then
    Exit(nil);
  Keep := D;
  if Get <> nil then
    Result := TTernaryFn(Get)(D, O, O.FTyp)
  else
    Result := Keep;
end;

function AttrName(Name: TVmObj): TVmStr;
begin
  if not IsStr(Name) then
    raise TypeErr('attribute name must be string, not ''' +
      Name.Typ.Name + '''');
  Result := InternObj(TVmStr(Name));
end;

function GenericGetAttr(O, Name: TVmObj): TRef;
begin
  Result := GenericLookup(O, AttrName(Name));
  if Result = nil then
    raise NoAttr(O, Name);
end;

{ type_getattro, with nil for a missing one }
function TypeAttr(T: TVmType; Name: TVmStr): TRef;
var
  MD, D: TVmObj;
  MGet, Get: CodePointer;
  Keep, KeepM: TRef;
begin
  MD := TypeLookup(T.FTyp, Name);
  MGet := nil;
  if MD <> nil then
  begin
    KeepM := MD;
    MGet := MD.FTyp.S[sGet];
    if (MGet <> nil) and (MD.FTyp.S[sSet] <> nil) then
      Exit(TTernaryFn(MGet)(MD, T, T.FTyp));
  end;
  D := TypeLookup(T, Name);
  if D <> nil then
  begin
    Keep := D;
    Get := D.FTyp.S[sGet];
    if Get <> nil then
      Exit(TTernaryFn(Get)(D, nil, T));
    Exit(Keep);
  end;
  if MGet <> nil then
    Exit(TTernaryFn(MGet)(MD, T, T.FTyp));
  Result := KeepM;
end;

function TypeGetAttr(O, Name: TVmObj): TRef;
begin
  Result := TypeAttr(TVmType(O), AttrName(Name));
  if Result = nil then
    raise NoAttr(O, Name);
end;

function GetAttr(O: TVmObj; Name: TVmObj): TRef;
begin
  if not IsStr(Name) then
    AttrName(Name);
  Result := TBinaryFn(O.FTyp.S[sGetAttr])(O, Name);
end;

function GetAttrS(O: TVmObj; const Name: string): TRef;
begin
  Result := GetAttr(O, Intern(Name));
end;

function TryAttr(O: TVmObj; Name: TVmStr): TRef;
var
  Fn: CodePointer;
begin
  Fn := O.FTyp.S[sGetAttr];
  Name := AttrName(Name);
  Result := nil;
  try
    if Fn = CodePointer(@GenericGetAttr) then
      Result := GenericLookup(O, Name)
    else if Fn = CodePointer(@TypeGetAttr) then
      Result := TypeAttr(TVmType(O), Name)
    else
      Result := TBinaryFn(Fn)(O, Name);
  except
    on E: EVmError do
      if not ErrIs(E, exAttributeError) then
        raise
      else
        Result := nil;
  end;
end;

function TryAttrS(O: TVmObj; const Name: string): TRef;
begin
  Result := TryAttr(O, Intern(Name));
end;

procedure SetAttr(O, Name, V: TVmObj);
begin
  Name := AttrName(Name);
  TSetFn(O.FTyp.S[sSetAttr])(O, Name, V);
end;

procedure SetAttrS(O: TVmObj; const Name: string; V: TVmObj);
begin
  SetAttr(O, Intern(Name), V);
end;

procedure GenericSetAttr(O, Name, V: TVmObj);
var
  D: TVmObj;
  Keep: TRef;
  Dic: TVmDict;
begin
  Name := AttrName(Name);
  D := TypeLookup(O.FTyp, TVmStr(Name));
  if (D <> nil) and (D.FTyp.S[sSet] <> nil) then
  begin
    Keep := D;
    TSetFn(D.FTyp.S[sSet])(D, O, V);
    Exit;
  end;
  if not (tfDict in O.FTyp.Flags) then
  begin
    if D = nil then
      raise NoAttr(O, Name);
    raise AttrErr(O, Name, '''' + O.FTyp.Name + ''' object attribute ''' +
      SOf(Name) + ''' is read-only');
  end;
  Dic := InstDict(O);
  if V = nil then
  begin
    if not Dic.Del(Name) then
      raise NoAttr(O, Name);
  end
  else
    Dic.Put(Name, V);
end;

function GetMethod(O: TVmObj; Name: TVmStr; out M: TRef): Boolean;
var
  D, V: TVmObj;
begin
  Result := False;
  if O.FTyp.S[sGetAttr] = CodePointer(@GenericGetAttr) then
  begin
    D := TypeLookup(O.FTyp, Name);
    if (D <> nil) and (tfMethodDescr in D.FTyp.Flags) then
    begin
      if O.FDict <> nil then
      begin
        V := TVmDict(Ob(O.FDict)).GetH(Name, Name.Hash);
        if V <> nil then
        begin
          M := V;
          Exit;
        end;
      end;
      M := D;
      Exit(True);
    end;
  end;
  M := GetAttr(O, Name);
end;

{ ---- the slots of classes that are written in Python ---- }

function SlotBin(A, B: TVmObj; Sl: TSlot; Me: CodePointer;
  const Op, ROp: string): TRef;
var
  Other, Ok: Boolean;
  F, G: TVmObj;
begin
  Other := (A.FTyp <> B.FTyp) and (B.FTyp.S[Sl] = Me);
  if A.FTyp.S[Sl] = Me then
  begin
    if Other and B.FTyp.IsSub(A.FTyp) then
    begin
      { method_is_overloaded }
      F := TypeLookup(B.FTyp, Intern(ROp));
      Ok := F <> nil;
      if Ok then
      begin
        G := TypeLookup(A.FTyp, Intern(ROp));
        Ok := (G = nil) or (F <> G);
      end;
      if Ok then
      begin
        Result := CallMaybe(B, ROp, [A]);
        if (Result <> nil) and (Ob(Result) <> NotImplO) then
          Exit;
        Other := False;
      end;
    end;
    Result := CallMaybe(A, Op, [B]);
    if Result = nil then
      Result := NotImplO;
    if (Ob(Result) <> NotImplO) or (B.FTyp = A.FTyp) then
      Exit;
  end;
  if Other then
  begin
    Result := CallMaybe(B, ROp, [A]);
    if Result <> nil then
      Exit;
  end;
  Result := NotImplO;
end;

function SlotNbAdd(A, B: TVmObj): TRef;
begin
  Result := SlotBin(A, B, nbAdd, @VmCore.SlotNbAdd, '__add__', '__radd__');
end;

function SlotNbSub(A, B: TVmObj): TRef;
begin
  Result := SlotBin(A, B, nbSub, @VmCore.SlotNbSub, '__sub__', '__rsub__');
end;

function SlotNbMul(A, B: TVmObj): TRef;
begin
  Result := SlotBin(A, B, nbMul, @VmCore.SlotNbMul, '__mul__', '__rmul__');
end;

function SlotNbMod(A, B: TVmObj): TRef;
begin
  Result := SlotBin(A, B, nbMod, @VmCore.SlotNbMod, '__mod__', '__rmod__');
end;

function SlotNbDivmod(A, B: TVmObj): TRef;
begin
  Result := SlotBin(A, B, nbDivmod, @VmCore.SlotNbDivmod, '__divmod__',
    '__rdivmod__');
end;

function SlotNbLsh(A, B: TVmObj): TRef;
begin
  Result := SlotBin(A, B, nbLsh, @VmCore.SlotNbLsh, '__lshift__',
    '__rlshift__');
end;

function SlotNbRsh(A, B: TVmObj): TRef;
begin
  Result := SlotBin(A, B, nbRsh, @VmCore.SlotNbRsh, '__rshift__',
    '__rrshift__');
end;

function SlotNbAnd(A, B: TVmObj): TRef;
begin
  Result := SlotBin(A, B, nbAnd, @VmCore.SlotNbAnd, '__and__', '__rand__');
end;

function SlotNbXor(A, B: TVmObj): TRef;
begin
  Result := SlotBin(A, B, nbXor, @VmCore.SlotNbXor, '__xor__', '__rxor__');
end;

function SlotNbOr(A, B: TVmObj): TRef;
begin
  Result := SlotBin(A, B, nbOr, @VmCore.SlotNbOr, '__or__', '__ror__');
end;

function SlotNbFloorDiv(A, B: TVmObj): TRef;
begin
  Result := SlotBin(A, B, nbFloorDiv, @VmCore.SlotNbFloorDiv,
    '__floordiv__', '__rfloordiv__');
end;

function SlotNbTrueDiv(A, B: TVmObj): TRef;
begin
  Result := SlotBin(A, B, nbTrueDiv, @VmCore.SlotNbTrueDiv,
    '__truediv__', '__rtruediv__');
end;

function SlotNbMatMul(A, B: TVmObj): TRef;
begin
  Result := SlotBin(A, B, nbMatMul, @VmCore.SlotNbMatMul, '__matmul__',
    '__rmatmul__');
end;

function SlotNiAdd(A, B: TVmObj): TRef;
begin
  Result := CallSpec(A, '__iadd__', [B]);
end;

function SlotNiSub(A, B: TVmObj): TRef;
begin
  Result := CallSpec(A, '__isub__', [B]);
end;

function SlotNiMul(A, B: TVmObj): TRef;
begin
  Result := CallSpec(A, '__imul__', [B]);
end;

function SlotNiMod(A, B: TVmObj): TRef;
begin
  Result := CallSpec(A, '__imod__', [B]);
end;

function SlotNiLsh(A, B: TVmObj): TRef;
begin
  Result := CallSpec(A, '__ilshift__', [B]);
end;

function SlotNiRsh(A, B: TVmObj): TRef;
begin
  Result := CallSpec(A, '__irshift__', [B]);
end;

function SlotNiAnd(A, B: TVmObj): TRef;
begin
  Result := CallSpec(A, '__iand__', [B]);
end;

function SlotNiXor(A, B: TVmObj): TRef;
begin
  Result := CallSpec(A, '__ixor__', [B]);
end;

function SlotNiOr(A, B: TVmObj): TRef;
begin
  Result := CallSpec(A, '__ior__', [B]);
end;

function SlotNiFloorDiv(A, B: TVmObj): TRef;
begin
  Result := CallSpec(A, '__ifloordiv__', [B]);
end;

function SlotNiTrueDiv(A, B: TVmObj): TRef;
begin
  Result := CallSpec(A, '__itruediv__', [B]);
end;

function SlotNiMatMul(A, B: TVmObj): TRef;
begin
  Result := CallSpec(A, '__imatmul__', [B]);
end;

function SlotNbNeg(S: TVmObj): TRef;
begin
  Result := CallSpec(S, '__neg__', []);
end;

function SlotNbPos(S: TVmObj): TRef;
begin
  Result := CallSpec(S, '__pos__', []);
end;

function SlotNbAbs(S: TVmObj): TRef;
begin
  Result := CallSpec(S, '__abs__', []);
end;

function SlotNbInvert(S: TVmObj): TRef;
begin
  Result := CallSpec(S, '__invert__', []);
end;

function SlotNbInt(S: TVmObj): TRef;
begin
  Result := CallSpec(S, '__int__', []);
end;

function SlotNbFloat(S: TVmObj): TRef;
begin
  Result := CallSpec(S, '__float__', []);
end;

function SlotNbIndex(S: TVmObj): TRef;
begin
  Result := CallSpec(S, '__index__', []);
end;

function SlotNbPow(A, B, M: TVmObj): TRef;
var
  Me: CodePointer;
begin
  Me := CodePointer(@VmCore.SlotNbPow);
  if (M = nil) or (M = NoneO) then
    Exit(SlotBin(A, B, nbPow, Me, '__pow__', '__rpow__'));
  { three-argument pow() calls only the method of the first }
  if A.FTyp.S[nbPow] = Me then
    Exit(CallSpec(A, '__pow__', [B, M]));
  Result := NotImplO;
end;

function SlotNiPow(A, B, M: TVmObj): TRef;
begin
  Result := CallSpec(A, '__ipow__', [B]);
  if M = nil then ;
end;

function SlotNbBool(S: TVmObj): Boolean;
var
  D: TVmObj;
  R: TRef;
begin
  D := TypeLookup(S.FTyp, Sp[pBool]);
  if D <> nil then
  begin
    R := CallFound(D, S, []);
    if not (Ob(R).FTyp = tyBool) then
      raise TypeErr('__bool__ should return bool, returned ' +
        Ob(R).FTyp.Name);
    Exit(Ob(R) = TrueO);
  end;
  D := TypeLookup(S.FTyp, Sp[pLen]);
  if D = nil then
    Exit(True);
  Result := TIntFn(S.FTyp.S[mpLen])(S) <> 0;
end;

function SlotLen(S: TVmObj): Int64;
var
  R: TRef;
begin
  R := CallSpec(S, '__len__', []);
  R := Index(Ob(R));
  if (TVmInt(Ob(R)).IsBig and TVmInt(Ob(R)).Big.Negative) or
    (TVmInt(Ob(R)).V < 0) then
    raise ValueErr('__len__() should return >= 0');
  Result := IndexInt(Ob(R));
end;

function SlotMpSub(S, K: TVmObj): TRef;
begin
  Result := CallSpec(S, '__getitem__', [K]);
end;

procedure SlotMpAss(S, K, V: TVmObj);
begin
  if V = nil then
    CallSpec(S, '__delitem__', [K])
  else
    CallSpec(S, '__setitem__', [K, V]);
end;

function SlotSqItem(S: TVmObj; I: Int64): TRef;
var
  R: TRef;
begin
  R := NewInt(I);
  Result := CallSpec(S, '__getitem__', [Ob(R)]);
end;

procedure SlotSqAss(S: TVmObj; I: Int64; V: TVmObj);
var
  R: TRef;
begin
  R := NewInt(I);
  SlotMpAss(S, Ob(R), V);
end;

{ _PySequence_IterSearch for "in" }
function IterContains(S, V: TVmObj): Boolean;
var
  It, X: TRef;
begin
  if S.FTyp.S[sIter] = nil then
    if (S.FTyp.S[sqItem] = nil) then
      raise TypeErr('argument of type ''' + S.FTyp.Name +
        ''' is not iterable');
  It := Iter(S);
  while True do
  begin
    X := IterNext(Ob(It));
    if X = nil then
      Exit(False);
    if EqBool(Ob(X), V) then
      Exit(True);
  end;
end;

function SlotSqContains(S, V: TVmObj): Boolean;
var
  D: TVmObj;
  R: TRef;
begin
  D := TypeLookup(S.FTyp, Sp[pContains]);
  if D = NoneO then
    raise TypeErr('''' + S.FTyp.Name + ''' object is not a container');
  if D <> nil then
  begin
    R := CallFound(D, S, [V]);
    Exit(Truth(Ob(R)));
  end;
  Result := IterContains(S, V);
end;

function SlotRepr(S: TVmObj): TRef;
begin
  Result := CallSpec(S, '__repr__', []);
end;

function SlotStr(S: TVmObj): TRef;
begin
  Result := CallSpec(S, '__str__', []);
end;

{ PyObject_HashNotImplemented }
function HashNotImpl(S: TVmObj): Int64;
begin
  raise TypeErr('unhashable type: ''' + S.FTyp.Name + '''');
  Result := 0;
end;

function SlotHash(S: TVmObj): Int64;
var
  D: TVmObj;
  R: TRef;
begin
  D := TypeLookup(S.FTyp, Sp[pHash]);
  if (D = NoneO) or (D = nil) then
    HashNotImpl(S);
  R := CallFound(D, S, []);
  if not IsInt(Ob(R)) then
    raise TypeErr('__hash__ method should return an integer');
  if TVmInt(Ob(R)).IsBig then
    Result := PyHash.HashBigInt(TVmInt(Ob(R)).Big)
  else
    Result := TVmInt(Ob(R)).V;
  if Result = -1 then
    Result := -2;
end;

function SlotCall(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmObj;
  F: TRef;
begin
  D := TypeLookup(S.FTyp, Sp[pCall]);
  if D = nil then
    raise TypeErr('''' + S.FTyp.Name + ''' object is not callable');
  EnterCall(' while calling a Python object');
  try
    F := D;
    if tfMethodDescr in D.FTyp.Flags then
      Result := CallWithSelf(D, S, A)
    else
    begin
      if D.FTyp.S[sGet] <> nil then
        F := TTernaryFn(D.FTyp.S[sGet])(D, S, S.FTyp);
      Result := Call(Ob(F), A);
    end;
  finally
    LeaveCall;
  end;
end;

{ _Py_slot_tp_getattr_hook }
function SlotGetAttr(O, Name: TVmObj): TRef;
var
  GA, GG: TVmObj;
  KA, KG: TRef;
begin
  GA := TypeLookup(O.FTyp, Sp[pGetAttr]);
  KA := GA;
  GG := TypeLookup(O.FTyp, Sp[pGetAttribute]);
  KG := GG;
  if GA = nil then
    Exit(CallFound(GG, O, [Name]));
  Result := nil;
  if (GG = nil) or ((GG.FTyp = tyWrapperDescr) and
    (TVmNative(GG).Wrapped = CodePointer(@GenericGetAttr))) then
  begin
    { no exception is made when there is none to show }
    try
      Result := GenericLookup(O, TVmStr(Name));
    except
      on E: EVmError do
        if not ErrIs(E, exAttributeError) then
          raise;
    end;
  end
  else
    try
      Result := CallFound(GG, O, [Name]);
    except
      on E: EVmError do
        if not ErrIs(E, exAttributeError) then
          raise
        else
          Result := nil;
    end;
  if Result = nil then
    Result := CallFound(GA, O, [Name]);
end;

procedure SlotSetAttr(O, Name, V: TVmObj);
begin
  if V = nil then
    CallSpec(O, '__delattr__', [Name])
  else
    CallSpec(O, '__setattr__', [Name, V]);
end;

function SlotRich(A, B: TVmObj; Op: Integer): TRef;
const
  N: array[0..5] of string = ('__lt__', '__le__', '__eq__', '__ne__',
    '__gt__', '__ge__');
begin
  EnterCall('');
  try
    Result := CallMaybe(A, N[Op], [B]);
  finally
    LeaveCall;
  end;
  if Result = nil then
    Result := NotImplO;
end;

function SlotIter(S: TVmObj): TRef;
var
  D: TVmObj;
begin
  D := TypeLookup(S.FTyp, Sp[pIter]);
  if D = NoneO then
    raise TypeErr('''' + S.FTyp.Name + ''' object is not iterable');
  if D <> nil then
    Exit(CallFound(D, S, []));
  if TypeLookup(S.FTyp, Sp[pGetItem]) = nil then
    raise TypeErr('''' + S.FTyp.Name + ''' object is not iterable');
  Result := SeqIterNew(S);
end;

function SlotNext(S: TVmObj): TRef;
begin
  Result := nil;
  try
    Result := CallSpec(S, '__next__', []);
  except
    on E: EVmError do
      if ErrIs(E, exStopIteration) then
      begin
        StopValue := E.Exc.Extra[0];
        Result := nil;
      end
      else
        raise;
  end;
end;

{ _PyObject_NextNotImplemented }
function NextNotImpl(S: TVmObj): TRef;
begin
  raise TypeErr('''' + S.FTyp.Name + ''' object is not iterable');
  Result := nil;
end;

function SlotGet(D, O, T: TVmObj): TRef;
var
  F: TVmObj;
begin
  F := TypeLookup(D.FTyp, Sp[pGet]);
  if F = nil then
    Exit(D);
  if O = nil then
    O := NoneO;
  if T = nil then
    T := NoneO;
  Result := Call3(F, D, O, T);
end;

procedure SlotSet(D, O, V: TVmObj);
begin
  if V = nil then
    CallSpec(D, '__delete__', [O])
  else
    CallSpec(D, '__set__', [O, V]);
end;

procedure SlotInit(S: TVmObj; const A: TArgs);
var
  D: TVmObj;
  F, R: TRef;
begin
  D := TypeLookup(S.FTyp, Sp[pInit]);
  if D = nil then
    raise ErrVal(exAttributeError, Sp[pInit]);
  F := D;
  if tfMethodDescr in D.FTyp.Flags then
    R := CallWithSelf(D, S, A)
  else
  begin
    if D.FTyp.S[sGet] <> nil then
      F := TTernaryFn(D.FTyp.S[sGet])(D, S, S.FTyp);
    R := Call(Ob(F), A);
  end;
  if Ob(R) <> NoneO then
    raise TypeErr('__init__() should return None, not ''' +
      Ob(R).FTyp.Name + '''');
end;

function SlotNew(T: TVmType; const A: TArgs): TRef;
var
  F: TRef;
begin
  F := GetAttr(T, Sp[pNew]);
  Result := CallWithSelf(Ob(F), T, A);
end;

procedure SlotDel(S: TVmObj);
var
  D: TVmObj;
  Saved: TRef;
begin
  D := TypeLookup(S.FTyp, Sp[pDel]);
  if D = nil then
    Exit;
  Saved := StopValue;
  try
    CallFound(D, S, []);
  except
    on E: EVmError do
      if Assigned(Unraisable) then
        Unraisable(Ob(E.Val), '', D);
  end;
  StopValue := Saved;
end;

function SlotAwait(S: TVmObj): TRef;
begin
  Result := CallMaybe(S, '__await__', []);
  if Result = nil then
    raise ErrOf(exAttributeError, 'object ' + S.FTyp.Name +
      ' does not have __await__ method');
end;

function SlotAIter(S: TVmObj): TRef;
begin
  Result := CallMaybe(S, '__aiter__', []);
  if Result = nil then
    raise ErrOf(exAttributeError, 'object ' + S.FTyp.Name +
      ' does not have __aiter__ method');
end;

function SlotANext(S: TVmObj): TRef;
begin
  Result := CallMaybe(S, '__anext__', []);
  if Result = nil then
    raise ErrOf(exAttributeError, 'object ' + S.FTyp.Name +
      ' does not have __anext__ method');
end;

{ ---- slotdefs: the special methods and their slots ---- }

type
  TWrap = (wNone, wUnary, wHash, wCall, wBinary, wBinaryR, wSetAttr,
    wDelAttr, wLt, wLe, wEq, wNe, wGt, wGe, wNext, wGet, wSet, wDelete,
    wInit, wDel, wTernary, wTernaryR, wBool, wLen, wObjObjArg, wDelItem,
    wIndexArg, wSqItem, wSqSetItem, wSqDelItem, wContains, wBinaryL);
  TSlotDef = record
    Name: string;
    Sl: TSlot;
    Fn: CodePointer;
    W: TWrap;
    { an operator, or the text of the doc after the signature }
    Doc: string;
  end;

const
  SlotDefs: array[0..87] of TSlotDef = (
    (Name: '__repr__'; Sl: sRepr;
    Fn: @SlotRepr; W: wUnary;
    Doc: '($self, /)' +
    #10'--'#10#10'Return repr(self).'),
    (Name: '__hash__'; Sl: sHash;
    Fn: @SlotHash; W: wHash;
    Doc: '($self, /)' +
    #10'--'#10#10'Return hash(self).'),
    (Name: '__call__'; Sl: sCall;
    Fn: @SlotCall; W: wCall;
    Doc: '($self, /, *args, **kwargs)' +
    #10'--'#10#10'Call self as a function.'),
    (Name: '__str__'; Sl: sStr;
    Fn: @SlotStr; W: wUnary;
    Doc: '($self, /)' +
    #10'--'#10#10'Return str(self).'),
    (Name: '__getattribute__'; Sl: sGetAttr;
    Fn: @SlotGetAttr; W: wBinary;
    Doc: '($self, name, /)' +
    #10'--'#10#10'Return getattr(self, name).'),
    (Name: '__getattr__'; Sl: sGetAttr;
    Fn: @SlotGetAttr; W: wNone;
    Doc: ''),
    (Name: '__setattr__'; Sl: sSetAttr;
    Fn: @SlotSetAttr; W: wSetAttr;
    Doc: '($self, name, value, /)' +
    #10'--'#10#10'Implement setattr(self, name, value).'),
    (Name: '__delattr__'; Sl: sSetAttr;
    Fn: @SlotSetAttr; W: wDelAttr;
    Doc: '($self, name, /)' +
    #10'--'#10#10'Implement delattr(self, name).'),
    (Name: '__lt__'; Sl: sRich;
    Fn: @SlotRich; W: wLt;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self<value.'),
    (Name: '__le__'; Sl: sRich;
    Fn: @SlotRich; W: wLe;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self<=value.'),
    (Name: '__eq__'; Sl: sRich;
    Fn: @SlotRich; W: wEq;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self==value.'),
    (Name: '__ne__'; Sl: sRich;
    Fn: @SlotRich; W: wNe;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self!=value.'),
    (Name: '__gt__'; Sl: sRich;
    Fn: @SlotRich; W: wGt;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self>value.'),
    (Name: '__ge__'; Sl: sRich;
    Fn: @SlotRich; W: wGe;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self>=value.'),
    (Name: '__iter__'; Sl: sIter;
    Fn: @SlotIter; W: wUnary;
    Doc: '($self, /)' +
    #10'--'#10#10'Implement iter(self).'),
    (Name: '__next__'; Sl: sNext;
    Fn: @SlotNext; W: wNext;
    Doc: '($self, /)' +
    #10'--'#10#10'Implement next(self).'),
    (Name: '__get__'; Sl: sGet;
    Fn: @SlotGet; W: wGet;
    Doc: '($self, instance, owner=None, /)' +
    #10'--'#10#10'Return an attribute of instance, which is of type owner.'),
    (Name: '__set__'; Sl: sSet;
    Fn: @SlotSet; W: wSet;
    Doc: '($self, instance, value, /)' +
    #10'--'#10#10'Set an attribute of instance to value.'),
    (Name: '__delete__'; Sl: sSet;
    Fn: @SlotSet; W: wDelete;
    Doc: '($self, instance, /)' +
    #10'--'#10#10'Delete an attribute of instance.'),
    (Name: '__init__'; Sl: sInit;
    Fn: @SlotInit; W: wInit;
    Doc: '($self, /, *args, **kwargs)' +
    #10'--'#10#10'Initialize self.  See help(type(self)) for accurate ' +
    'signature.'),
    (Name: '__new__'; Sl: sNew;
    Fn: @SlotNew; W: wNone;
    Doc: ''),
    (Name: '__del__'; Sl: sDel;
    Fn: @SlotDel; W: wDel;
    Doc: ''),
    (Name: '__await__'; Sl: sAwait;
    Fn: @SlotAwait; W: wUnary;
    Doc: '($self, /)' +
    #10'--'#10#10'Return an iterator to be used in await expression.'),
    (Name: '__aiter__'; Sl: sAIter;
    Fn: @SlotAIter; W: wUnary;
    Doc: '($self, /)' +
    #10'--'#10#10'Return an awaitable, that resolves in asynchronous ' +
    'iterator.'),
    (Name: '__anext__'; Sl: sANext;
    Fn: @SlotANext; W: wUnary;
    Doc: '($self, /)' +
    #10'--'#10#10'Return a value or raise StopAsyncIteration.'),
    (Name: '__add__'; Sl: nbAdd;
    Fn: @SlotNbAdd; W: wBinaryL;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self+value.'),
    (Name: '__radd__'; Sl: nbAdd;
    Fn: @SlotNbAdd; W: wBinaryR;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return value+self.'),
    (Name: '__sub__'; Sl: nbSub;
    Fn: @SlotNbSub; W: wBinaryL;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self-value.'),
    (Name: '__rsub__'; Sl: nbSub;
    Fn: @SlotNbSub; W: wBinaryR;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return value-self.'),
    (Name: '__mul__'; Sl: nbMul;
    Fn: @SlotNbMul; W: wBinaryL;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self*value.'),
    (Name: '__rmul__'; Sl: nbMul;
    Fn: @SlotNbMul; W: wBinaryR;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return value*self.'),
    (Name: '__mod__'; Sl: nbMod;
    Fn: @SlotNbMod; W: wBinaryL;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self%value.'),
    (Name: '__rmod__'; Sl: nbMod;
    Fn: @SlotNbMod; W: wBinaryR;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return value%self.'),
    (Name: '__divmod__'; Sl: nbDivmod;
    Fn: @SlotNbDivmod; W: wBinaryL;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return divmod(self, value).'),
    (Name: '__rdivmod__'; Sl: nbDivmod;
    Fn: @SlotNbDivmod; W: wBinaryR;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return divmod(value, self).'),
    (Name: '__pow__'; Sl: nbPow;
    Fn: @SlotNbPow; W: wTernary;
    Doc: '($self, value, mod=None, /)' +
    #10'--'#10#10'Return pow(self, value, mod).'),
    (Name: '__rpow__'; Sl: nbPow;
    Fn: @SlotNbPow; W: wTernaryR;
    Doc: '($self, value, mod=None, /)' +
    #10'--'#10#10'Return pow(value, self, mod).'),
    (Name: '__neg__'; Sl: nbNeg;
    Fn: @SlotNbNeg; W: wUnary;
    Doc: '($self, /)' +
    #10'--'#10#10'-self'),
    (Name: '__pos__'; Sl: nbPos;
    Fn: @SlotNbPos; W: wUnary;
    Doc: '($self, /)' +
    #10'--'#10#10'+self'),
    (Name: '__abs__'; Sl: nbAbs;
    Fn: @SlotNbAbs; W: wUnary;
    Doc: '($self, /)' +
    #10'--'#10#10'abs(self)'),
    (Name: '__bool__'; Sl: nbBool;
    Fn: @SlotNbBool; W: wBool;
    Doc: '($self, /)' +
    #10'--'#10#10'True if self else False'),
    (Name: '__invert__'; Sl: nbInvert;
    Fn: @SlotNbInvert; W: wUnary;
    Doc: '($self, /)' +
    #10'--'#10#10'~self'),
    (Name: '__lshift__'; Sl: nbLsh;
    Fn: @SlotNbLsh; W: wBinaryL;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self<<value.'),
    (Name: '__rlshift__'; Sl: nbLsh;
    Fn: @SlotNbLsh; W: wBinaryR;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return value<<self.'),
    (Name: '__rshift__'; Sl: nbRsh;
    Fn: @SlotNbRsh; W: wBinaryL;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self>>value.'),
    (Name: '__rrshift__'; Sl: nbRsh;
    Fn: @SlotNbRsh; W: wBinaryR;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return value>>self.'),
    (Name: '__and__'; Sl: nbAnd;
    Fn: @SlotNbAnd; W: wBinaryL;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self&value.'),
    (Name: '__rand__'; Sl: nbAnd;
    Fn: @SlotNbAnd; W: wBinaryR;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return value&self.'),
    (Name: '__xor__'; Sl: nbXor;
    Fn: @SlotNbXor; W: wBinaryL;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self^value.'),
    (Name: '__rxor__'; Sl: nbXor;
    Fn: @SlotNbXor; W: wBinaryR;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return value^self.'),
    (Name: '__or__'; Sl: nbOr;
    Fn: @SlotNbOr; W: wBinaryL;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self|value.'),
    (Name: '__ror__'; Sl: nbOr;
    Fn: @SlotNbOr; W: wBinaryR;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return value|self.'),
    (Name: '__int__'; Sl: nbInt;
    Fn: @SlotNbInt; W: wUnary;
    Doc: '($self, /)' +
    #10'--'#10#10'int(self)'),
    (Name: '__float__'; Sl: nbFloat;
    Fn: @SlotNbFloat; W: wUnary;
    Doc: '($self, /)' +
    #10'--'#10#10'float(self)'),
    (Name: '__iadd__'; Sl: niAdd;
    Fn: @SlotNiAdd; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self+=value.'),
    (Name: '__isub__'; Sl: niSub;
    Fn: @SlotNiSub; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self-=value.'),
    (Name: '__imul__'; Sl: niMul;
    Fn: @SlotNiMul; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self*=value.'),
    (Name: '__imod__'; Sl: niMod;
    Fn: @SlotNiMod; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self%=value.'),
    (Name: '__ipow__'; Sl: niPow;
    Fn: @SlotNiPow; W: wTernary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self**=value.'),
    (Name: '__ilshift__'; Sl: niLsh;
    Fn: @SlotNiLsh; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self<<=value.'),
    (Name: '__irshift__'; Sl: niRsh;
    Fn: @SlotNiRsh; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self>>=value.'),
    (Name: '__iand__'; Sl: niAnd;
    Fn: @SlotNiAnd; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self&=value.'),
    (Name: '__ixor__'; Sl: niXor;
    Fn: @SlotNiXor; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self^=value.'),
    (Name: '__ior__'; Sl: niOr;
    Fn: @SlotNiOr; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self|=value.'),
    (Name: '__floordiv__'; Sl: nbFloorDiv;
    Fn: @SlotNbFloorDiv; W: wBinaryL;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self//value.'),
    (Name: '__rfloordiv__'; Sl: nbFloorDiv;
    Fn: @SlotNbFloorDiv; W: wBinaryR;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return value//self.'),
    (Name: '__truediv__'; Sl: nbTrueDiv;
    Fn: @SlotNbTrueDiv; W: wBinaryL;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self/value.'),
    (Name: '__rtruediv__'; Sl: nbTrueDiv;
    Fn: @SlotNbTrueDiv; W: wBinaryR;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return value/self.'),
    (Name: '__ifloordiv__'; Sl: niFloorDiv;
    Fn: @SlotNiFloorDiv; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self//=value.'),
    (Name: '__itruediv__'; Sl: niTrueDiv;
    Fn: @SlotNiTrueDiv; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self/=value.'),
    (Name: '__index__'; Sl: nbIndex;
    Fn: @SlotNbIndex; W: wUnary;
    Doc: '($self, /)' +
    #10'--'#10#10'Return self converted to an integer, if self is ' +
    'suitable for use as an index into a list.'),
    (Name: '__matmul__'; Sl: nbMatMul;
    Fn: @SlotNbMatMul; W: wBinaryL;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self@value.'),
    (Name: '__rmatmul__'; Sl: nbMatMul;
    Fn: @SlotNbMatMul; W: wBinaryR;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return value@self.'),
    (Name: '__imatmul__'; Sl: niMatMul;
    Fn: @SlotNiMatMul; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self@=value.'),
    (Name: '__len__'; Sl: mpLen;
    Fn: @SlotLen; W: wLen;
    Doc: '($self, /)' +
    #10'--'#10#10'Return len(self).'),
    (Name: '__getitem__'; Sl: mpSub;
    Fn: @SlotMpSub; W: wBinary;
    Doc: '($self, key, /)' +
    #10'--'#10#10'Return self[key].'),
    (Name: '__setitem__'; Sl: mpAss;
    Fn: @SlotMpAss; W: wObjObjArg;
    Doc: '($self, key, value, /)' +
    #10'--'#10#10'Set self[key] to value.'),
    (Name: '__delitem__'; Sl: mpAss;
    Fn: @SlotMpAss; W: wDelItem;
    Doc: '($self, key, /)' +
    #10'--'#10#10'Delete self[key].'),
    (Name: '__len__'; Sl: sqLen;
    Fn: @SlotLen; W: wLen;
    Doc: '($self, /)' +
    #10'--'#10#10'Return len(self).'),
    (Name: '__add__'; Sl: sqConcat;
    Fn: nil; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self+value.'),
    (Name: '__mul__'; Sl: sqRepeat;
    Fn: nil; W: wIndexArg;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return self*value.'),
    (Name: '__rmul__'; Sl: sqRepeat;
    Fn: nil; W: wIndexArg;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Return value*self.'),
    (Name: '__getitem__'; Sl: sqItem;
    Fn: @SlotSqItem; W: wSqItem;
    Doc: '($self, key, /)' +
    #10'--'#10#10'Return self[key].'),
    (Name: '__setitem__'; Sl: sqAss;
    Fn: @SlotSqAss; W: wSqSetItem;
    Doc: '($self, key, value, /)' +
    #10'--'#10#10'Set self[key] to value.'),
    (Name: '__delitem__'; Sl: sqAss;
    Fn: @SlotSqAss; W: wSqDelItem;
    Doc: '($self, key, /)' +
    #10'--'#10#10'Delete self[key].'),
    (Name: '__contains__'; Sl: sqContains;
    Fn: @SlotSqContains; W: wContains;
    Doc: '($self, key, /)' +
    #10'--'#10#10'Return bool(key in self).'),
    (Name: '__iadd__'; Sl: sqIConcat;
    Fn: nil; W: wBinary;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Implement self+=value.'),
    (Name: '__imul__'; Sl: sqIRepeat;
    Fn: nil; W: wIndexArg;
    Doc: '($self, value, /)' +
    #10'--'#10#10'Implement self*=value.'));

procedure CheckNum(const A: TArgs; N: Integer);
begin
  if A.N <> N then
    raise TypeErr(Format('expected %d argument%s, got %d',
      [N, Plural(N), A.N]));
end;

{ wrapper_call: the slot function of a static type, called by the name of
  the special method }
function RunWrap(D: TVmNative; S: TVmObj; const A: TArgs): TRef;
var
  F: CodePointer;
  X, Y: TVmObj;
  I: Int64;
  T: TVmType;
begin
  F := D.Wrapped;
  Result := NoneO;
  if (A.NKw > 0) and not (SlotDefs[D.SlotIndex].W in [wCall, wInit]) then
    raise TypeErr('wrapper ' + D.Name + '() takes no keyword arguments');
  case SlotDefs[D.SlotIndex].W of
    wUnary:
      begin
        CheckNum(A, 0);
        Result := TUnaryFn(F)(S);
      end;
    wHash:
      begin
        CheckNum(A, 0);
        Result := NewInt(TIntFn(F)(S));
      end;
    wLen:
      begin
        CheckNum(A, 0);
        Result := NewInt(TIntFn(F)(S));
      end;
    wBool:
      begin
        CheckNum(A, 0);
        Result := NewBool(TBoolFn(F)(S));
      end;
    wCall:
      Result := TCallFn(F)(S, A);
    wInit:
      TInitFn(F)(S, A);
    wBinary, wBinaryL:
      begin
        CheckNum(A, 1);
        Result := TBinaryFn(F)(S, A.Arg(0));
      end;
    wBinaryR:
      begin
        CheckNum(A, 1);
        Result := TBinaryFn(F)(A.Arg(0), S);
      end;
    wTernary, wTernaryR:
      begin
        CheckPos('', A, 1, 2);
        X := NoneO;
        if A.N > 1 then
          X := A.Arg(1);
        if SlotDefs[D.SlotIndex].W = wTernary then
          Result := TTernaryFn(F)(S, A.Arg(0), X)
        else
          Result := TTernaryFn(F)(A.Arg(0), S, X);
      end;
    wSetAttr, wDelAttr:
      begin
        if SlotDefs[D.SlotIndex].W = wSetAttr then
        begin
          CheckNum(A, 2);
          Y := A.Arg(1);
        end
        else
        begin
          CheckNum(A, 1);
          Y := nil;
        end;
        { hackcheck: object.__setattr__ of a static type is not to be
          circumvented }
        T := S.FTyp;
        while (T <> nil) and (T.S[sSetAttr] = CodePointer(@SlotSetAttr)) do
          T := T.Base;
        if (T <> nil) and (T.S[sSetAttr] <> F) then
          raise TypeErr('can''t apply this ' + D.Name + ' to ' +
            S.FTyp.Name + ' object');
        TSetFn(F)(S, AttrName(A.Arg(0)), Y);
      end;
    wLt..wGe:
      begin
        CheckNum(A, 1);
        Result := TRichFn(F)(S, A.Arg(0), Ord(SlotDefs[D.SlotIndex].W) -
          Ord(wLt));
      end;
    wNext:
      begin
        CheckNum(A, 0);
        StopValue := nil;
        Result := TUnaryFn(F)(S);
        if Result = nil then
          raise StopErr(Ob(StopValue));
      end;
    wGet:
      begin
        CheckPos('', A, 1, 2);
        X := A.Arg(0);
        if X = NoneO then
          X := nil;
        Y := nil;
        if (A.N > 1) and (A.Arg(1) <> NoneO) then
          Y := A.Arg(1);
        if (X = nil) and (Y = nil) then
          raise TypeErr('__get__(None, None) is invalid');
        Result := TTernaryFn(F)(S, X, Y);
      end;
    wSet:
      begin
        CheckNum(A, 2);
        TSetFn(F)(S, A.Arg(0), A.Arg(1));
      end;
    wDelete:
      begin
        CheckNum(A, 1);
        TSetFn(F)(S, A.Arg(0), nil);
      end;
    wDel:
      begin
        CheckNum(A, 0);
        TDelFn(F)(S);
      end;
    wObjObjArg:
      begin
        CheckNum(A, 2);
        TSetFn(F)(S, A.Arg(0), A.Arg(1));
      end;
    wDelItem:
      begin
        CheckNum(A, 1);
        TSetFn(F)(S, A.Arg(0), nil);
      end;
    wIndexArg:
      begin
        CheckNum(A, 1);
        Result := TItemFn(F)(S, IndexInt(A.Arg(0)));
      end;
    wSqItem:
      begin
        CheckNum(A, 1);
        I := IndexInt(A.Arg(0));
        if (I < 0) and (S.FTyp.S[sqLen] <> nil) then
          Inc(I, TIntFn(S.FTyp.S[sqLen])(S));
        Result := TItemFn(F)(S, I);
      end;
    wSqSetItem, wSqDelItem:
      begin
        Y := nil;
        if SlotDefs[D.SlotIndex].W = wSqSetItem then
        begin
          CheckNum(A, 2);
          Y := A.Arg(1);
        end
        else
          CheckNum(A, 1);
        I := IndexInt(A.Arg(0));
        if (I < 0) and (S.FTyp.S[sqLen] <> nil) then
          Inc(I, TIntFn(S.FTyp.S[sqLen])(S));
        TAssItemFn(F)(S, I, Y);
      end;
    wContains:
      begin
        CheckNum(A, 1);
        Result := NewBool(TContainsFn(F)(S, A.Arg(0)));
      end;
  end;
end;

{ ---- builtin functions and descriptors ---- }

function NativeMsgName(F: TVmNative): string;
var
  S: TVmObj;
begin
  S := Ob(F.SelfRef);
  if (S <> nil) and (F.ModRef = nil) then
  begin
    if not (S is TVmType) then
      S := S.FTyp;
    Result := TVmType(S).Name + '.' + F.Name;
  end
  else if F.Owner <> nil then
    Result := F.Owner.Name + '.' + F.Name
  else
  begin
    Result := F.Name;
    if (F.ModRef <> nil) and IsStr(Ob(F.ModRef)) and
      (SRef(F.ModRef) <> 'builtins') then
      Result := SRef(F.ModRef) + '.' + Result;
  end;
end;

function RunNative(F: TVmNative; S: TVmObj; const A: TArgs): TRef;
begin
  case F.Kind of
    mkNoArgs:
      begin
        if A.NKw > 0 then
          CheckNoKw(NativeMsgName(F), A);
        if A.N <> 0 then
          raise TypeErr(Format('%s() takes no arguments (%d given)',
            [NativeMsgName(F), A.N]));
      end;
    mkOne:
      begin
        if A.NKw > 0 then
          CheckNoKw(NativeMsgName(F), A);
        if A.N <> 1 then
          raise TypeErr(Format('%s() takes exactly one argument (%d given)',
            [NativeMsgName(F), A.N]));
      end;
    mkPos:
      begin
        if A.NKw > 0 then
          CheckNoKw(NativeMsgName(F), A);
        if (A.N < F.MinArgs) or ((F.MaxArgs >= 0) and (A.N > F.MaxArgs)) then
          CheckPos(F.Name, A, F.MinArgs, F.MaxArgs);
      end;
  end;
  Result := F.Fn(S, A);
  if Result = nil then
    raise SystemErr(NativeMsgName(F) + ' returned NULL without setting ' +
      'an exception');
end;

{ cfunction_call }
function NativeCall(S: TVmObj; const A: TArgs): TRef;
begin
  Result := RunNative(TVmNative(S), Ob(TVmNative(S).SelfRef), A);
end;

procedure CheckOwner(D: TVmNative; O: TVmObj);
begin
  if not O.FTyp.IsSub(D.Owner) then
    raise TypeErr('descriptor ''' + D.Name + ''' for ''' + D.Owner.Name +
      ''' objects doesn''t apply to a ''' + O.FTyp.Name + ''' object');
end;

function MethodDescrCall(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmNative;
begin
  D := TVmNative(S);
  if A.N < 1 then
    raise TypeErr('unbound method ' + D.Owner.Name + '.' + D.Name +
      '() needs an argument');
  CheckOwner(D, A.Arg(0));
  Result := RunNative(D, A.Arg(0), A.Skip(1));
end;

function ClassMethodDescrGet(D, O, T: TVmObj): TRef; forward;

function ClassMethodDescrCall(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmNative;
  B: TRef;
begin
  D := TVmNative(S);
  if A.N < 1 then
    raise TypeErr('descriptor ''' + D.Name + ''' of ''' + D.Owner.Name +
      ''' object needs an argument');
  B := ClassMethodDescrGet(S, nil, A.Arg(0));
  Result := Call(Ob(B), A.Skip(1));
end;

function WrapperDescrCall(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmNative;
begin
  D := TVmNative(S);
  if A.N < 1 then
    raise TypeErr('descriptor ''' + D.Name + ''' of ''' + D.Owner.Name +
      ''' object needs an argument');
  if not A.Arg(0).FTyp.IsSub(D.Owner) then
    raise TypeErr('descriptor ''' + D.Name + ''' requires a ''' +
      D.Owner.Name + ''' object but received a ''' + A.Arg(0).FTyp.Name +
      '''');
  Result := RunWrap(D, A.Arg(0), A.Skip(1));
end;

function MethodWrapperCall(S: TVmObj; const A: TArgs): TRef;
begin
  Result := RunWrap(TVmNative(S), Ob(TVmNative(S).SelfRef), A);
end;

function BindNative(D: TVmNative; O: TVmObj; T: TVmType): TRef;
var
  N: TVmNative;
begin
  N := TVmNative.Create(T);
  Result := N;
  N.Name := D.Name;
  N.Fn := D.Fn;
  N.Kind := D.Kind;
  N.MinArgs := D.MinArgs;
  N.MaxArgs := D.MaxArgs;
  N.Doc := D.Doc;
  N.SelfRef := O;
  N.Owner := D.Owner;
  N.Wrapped := D.Wrapped;
  N.SlotIndex := D.SlotIndex;
  N.Track;
end;

function MethodDescrGet(D, O, T: TVmObj): TRef;
begin
  if O = nil then
    Exit(D);
  CheckOwner(TVmNative(D), O);
  Result := BindNative(TVmNative(D), O, tyNative);
end;

function WrapperDescrGet(D, O, T: TVmObj): TRef;
begin
  if O = nil then
    Exit(D);
  CheckOwner(TVmNative(D), O);
  Result := BindNative(TVmNative(D), O, tyMethodWrapper);
end;

function ClassMethodDescrGet(D, O, T: TVmObj): TRef;
var
  N: TVmNative;
begin
  N := TVmNative(D);
  if T = nil then
  begin
    if O = nil then
      raise TypeErr('descriptor ''' + N.Name + ''' for type ''' +
        N.Owner.Name + ''' needs either an object or a type');
    T := O.FTyp;
  end;
  if not (T is TVmType) then
    raise TypeErr('descriptor ''' + N.Name + ''' for type ''' +
      N.Owner.Name + ''' needs a type, not a ''' + T.FTyp.Name +
      ''' as arg 2');
  if not TVmType(T).IsSub(N.Owner) then
    raise TypeErr('descriptor ''' + N.Name + ''' requires a subtype of ''' +
      N.Owner.Name + ''' but received ''' + TVmType(T).Name + '''');
  Result := BindNative(N, T, tyNative);
end;

function GetSetGet(D, O, T: TVmObj): TRef;
var
  G: TVmGetSet;
begin
  if O = nil then
    Exit(D);
  G := TVmGetSet(D);
  if not O.FTyp.IsSub(G.Owner) then
    raise TypeErr('descriptor ''' + G.Name + ''' for ''' + G.Owner.Name +
      ''' objects doesn''t apply to a ''' + O.FTyp.Name + ''' object');
  if G.Index >= 0 then
  begin
    Result := O.FSlots[G.Index];
    if Result = nil then
      raise NoAttr(O, Intern(G.Name));
  end
  else if Assigned(G.Getter) then
  begin
    Result := G.Getter(O);
    if Result = nil then
      raise NoAttr(O, Intern(G.Name));
  end
  else
    raise AttrErr(O, Intern(G.Name), 'attribute ''' + G.Name + ''' of ''' +
      G.Owner.Name + ''' objects is not readable');
  if T = nil then ;
end;

procedure GetSetSet(D, O, V: TVmObj);
var
  G: TVmGetSet;
begin
  G := TVmGetSet(D);
  if not O.FTyp.IsSub(G.Owner) then
    raise TypeErr('descriptor ''' + G.Name + ''' for ''' + G.Owner.Name +
      ''' objects doesn''t apply to a ''' + O.FTyp.Name + ''' object');
  if G.Index >= 0 then
  begin
    if (V = nil) and (O.FSlots[G.Index] = nil) then
      raise NoAttr(O, Intern(G.Name));
    O.FSlots[G.Index] := V;
  end
  else if Assigned(G.Setter) then
    G.Setter(O, V)
  else if D.FTyp = tyMember then
    raise ErrOf(exAttributeError, 'readonly attribute')
  else
    raise AttrErr(O, Intern(G.Name), 'attribute ''' + G.Name + ''' of ''' +
      G.Owner.Name + ''' objects is not writable');
end;

{ ---- making types ---- }

function NewStatic(const Name: string; Base: TVmType; Cls: TVmClass;
  Flags: TTypeFlags): TVmType;
begin
  Result := TVmType.Create(tyType);
  Inc(Result.FRefs);
  Result.Name := Name;
  if (Base = nil) and (tyObject <> nil) then
    Base := tyObject;
  Result.Base := Base;
  { a static type has the GC header unless it says tfNoGC }
  if not (tfNoGC in Flags) then
    Flags := Flags + [tfGC];
  Result.Flags := Flags;
  Result.BasicSize := 16;
  if (Cls = nil) and (Base <> nil) then
    Cls := Base.ObjClass;
  Result.ObjClass := Cls;
  Result.FDict := NewDict;
  Inc(LastVersion);
  Result.Version := LastVersion;
end;

function NewNative(const Name: string; Fn: TCallFn; Kind: TMethKind;
  Min: Integer; Max: Integer; SelfO: TVmObj; ModO: TVmObj): TRef;
var
  N: TVmNative;
begin
  N := TVmNative.Create(tyNative);
  N.Name := Name;
  N.Fn := Fn;
  N.Kind := Kind;
  N.MinArgs := Min;
  N.MaxArgs := Max;
  N.SelfRef := SelfO;
  N.ModRef := ModO;
  Result := N;
end;

function AddMethod(T: TVmType; const Name: string; Fn: TCallFn;
  Kind: TMethKind; Min: Integer; Max: Integer): TVmNative;
begin
  Result := TVmNative.Create(tyMethodDescr);
  Result.Name := Name;
  Result.Fn := Fn;
  Result.Kind := Kind;
  Result.MinArgs := Min;
  Result.MaxArgs := Max;
  Result.Owner := T;
  T.Dict.PutS(Name, Result);
end;

procedure AddClassMethod(T: TVmType; const Name: string; Fn: TCallFn;
  Kind: TMethKind; Min: Integer; Max: Integer);
var
  N: TVmNative;
begin
  N := AddMethod(T, Name, Fn, Kind, Min, Max);
  N.SetType(tyClassMethodDescr);
end;

procedure AddStatic(T: TVmType; const Name: string; Fn: TCallFn;
  Kind: TMethKind; Min: Integer; Max: Integer);
var
  F, S: TRef;
begin
  F := NewNative(Name, Fn, Kind, Min, Max, T);
  S := MakeStaticMethod(Ob(F));
  T.Dict.PutS(Name, Ob(S));
end;

procedure AddGet(T: TVmType; const Name: string; G: TGetterFn;
  St: TSetterFn; IsMember: Boolean);
var
  D: TVmGetSet;
begin
  if IsMember then
    D := TVmGetSet.Create(tyMember)
  else
    D := TVmGetSet.Create(tyGetSet);
  D.Name := Name;
  D.Getter := G;
  D.Setter := St;
  D.Owner := T;
  D.Index := -1;
  T.Dict.PutS(Name, D);
end;

function Alloc(T: TVmType): TRef;
var
  O: TVmObj;
begin
  O := T.ObjClass.Create(T);
  Result := O;
  if T.SlotCount > 0 then
    SetLength(O.FSlots, T.SlotCount);
  if (T.Flags * [tfHeap, tfDict] <> []) or (T.SlotCount > 0) then
    O.Track;
end;

{ tp_new_wrapper }
function NewWrapper(S: TVmObj; const A: TArgs): TRef;
var
  T, Sub, St: TVmType;
begin
  T := TVmType(S);
  if A.N < 1 then
    raise TypeErr(T.Name + '.__new__(): not enough arguments');
  if not (A.Arg(0) is TVmType) then
    raise TypeErr(T.Name + '.__new__(X): X is not a type object (' +
      A.Arg(0).FTyp.Name + ')');
  Sub := TVmType(A.Arg(0));
  if not Sub.IsSub(T) then
    raise TypeErr(Format('%s.__new__(%s): %s is not a subtype of %s',
      [T.Name, Sub.Name, Sub.Name, T.Name]));
  St := Sub;
  while (St <> nil) and (St.S[sNew] = CodePointer(@SlotNew)) do
    St := St.Base;
  if (St <> nil) and (St.S[sNew] <> T.S[sNew]) then
    raise TypeErr(Format('%s.__new__(%s) is not safe, use %s.__new__()',
      [T.Name, Sub.Name, St.Name]));
  Result := TNewFn(T.S[sNew])(Sub, A.Skip(1));
end;

{ inherit_slots }
procedure InheritSlots(T, B: TVmType);
var
  I: TSlot;
begin
  if B = T then
    Exit;
  if (T.S[sRich] = nil) and (T.S[sHash] = nil) and
    (T.Dict.Get(Sp[pHash]) = nil) and (T.Dict.Get(Sp[pEq]) = nil) then
  begin
    T.S[sRich] := B.S[sRich];
    T.S[sHash] := B.S[sHash];
  end;
  for I := Succ(sNone) to High(TSlot) do
    if (T.S[I] = nil) and not (I in [sRich, sHash, sNew]) then
      T.S[I] := B.S[I];
  T.Flags := T.Flags + B.Flags * [tfSequence, tfMapping];
end;

procedure AddSubclass(B, T: TVmType);
begin
  SetLength(B.Subs, Length(B.Subs) + 1);
  B.Subs[High(B.Subs)] := T;
end;

{ add_operators }
procedure AddOperators(T: TVmType);
var
  I: Integer;
  N: TVmStr;
  D: TVmNative;
begin
  for I := 0 to High(SlotDefs) do
    with SlotDefs[I] do
    begin
      if (W = wNone) or (T.S[Sl] = nil) then
        Continue;
      N := Intern(Name);
      if T.Dict.Get(N) <> nil then
        Continue;
      if T.S[Sl] = CodePointer(@HashNotImpl) then
        T.Dict.Put(N, NoneO)
      else
      begin
        D := TVmNative.Create(tyWrapperDescr);
        D.Name := Name;
        D.Owner := T;
        D.Wrapped := T.S[Sl];
        D.SlotIndex := I;
        D.Doc := Name + Doc;
        T.Dict.Put(N, D);
      end;
    end;
end;

procedure ReadyType(T: TVmType);
var
  M: TRefs;
  I: Integer;
  F: TRef;
  BM: TVmTuple;
begin
  if T.Base <> nil then
    T.Bases := Tuple1(T.Base)
  else
    T.Bases := EmptyTuple;
  AddOperators(T);
  M := nil;
  if T.Base <> nil then
  begin
    BM := T.Base.Mro;
    SetLength(M, BM.Count + 1);
    for I := 0 to BM.Count - 1 do
      M[I + 1] := BM.A[I];
  end
  else
    SetLength(M, 1);
  M[0] := T;
  T.MroRef := NewTuple(M);
  { type_ready_set_new }
  if T.S[sNew] <> nil then
  begin
    if T.Dict.Get(Sp[pNew]) = nil then
    begin
      F := NewNative('__new__', @NewWrapper, mkAny, 0, -1, T);
      TVmNative(Ob(F)).Doc := '__new__($type, *args, **kwargs)'#10'--'#10#10 +
        'Create and return a new object.  See help(type) for accurate ' +
        'signature.';
      T.Dict.Put(Sp[pNew], Ob(F));
    end;
  end
  else if (T.Base <> tyObject) and (T.Base <> nil) then
    T.S[sNew] := T.Base.S[sNew];
  for I := 1 to High(M) do
    InheritSlots(T, TVmType(Ob(M[I])));
  if T.Base <> nil then
  begin
    T.Flags := T.Flags + T.Base.Flags * [tfDict, tfWeak];
    T.SlotCount := T.Base.SlotCount;
  end;
  if (T.Dict.Get(Sp[pHash]) = nil) and
    ((T.S[sHash] = nil) or (T.S[sHash] = CodePointer(@HashNotImpl))) then
  begin
    T.Dict.Put(Sp[pHash], NoneO);
    T.S[sHash] := @HashNotImpl;
  end;
  if T.S[sHash] = nil then
    T.S[sHash] := @HashNotImpl;
  if T.Dict.Get(Sp[pDoc]) = nil then
    if T.Doc <> '' then
    begin
      F := TextOfDoc(T.Name, T.Doc);
      T.Dict.Put(Sp[pDoc], Ob(F));
    end
    else
      T.Dict.Put(Sp[pDoc], NoneO);
  if T.Base <> nil then
    AddSubclass(T.Base, T);
  T.Ready := True;
  TypeModified(T);
end;

{ resolve_slotdups: False if the type has more than one slot of the name }
function OneSlot(T: TVmType; const Name: string; Sl: TSlot): Boolean;
var
  I: Integer;
  Found: TSlot;
begin
  Found := sNone;
  for I := 0 to High(SlotDefs) do
    if (SlotDefs[I].Name = Name) and (T.S[SlotDefs[I].Sl] <> nil) then
    begin
      if (Found <> sNone) and (Found <> SlotDefs[I].Sl) then
        Exit(True);
      Found := SlotDefs[I].Sl;
    end;
  Result := (Found = sNone) or (Found = Sl);
end;

{ update_one_slot }
procedure UpdateSlot(T: TVmType; Sl: TSlot);
var
  I: Integer;
  D: TVmObj;
  N: TVmNative;
  Specific, Generic_: CodePointer;
  UseGeneric: Boolean;
begin
  Specific := nil;
  Generic_ := nil;
  UseGeneric := False;
  for I := 0 to High(SlotDefs) do
  begin
    if SlotDefs[I].Sl <> Sl then
      Continue;
    D := TypeLookup(T, Intern(SlotDefs[I].Name));
    if D = nil then
    begin
      if Sl = sNext then
        Specific := @NextNotImpl;
      Continue;
    end;
    if (D.FTyp = tyWrapperDescr) and
      (TVmNative(D).Name = SlotDefs[I].Name) then
    begin
      N := TVmNative(D);
      if OneSlot(T, SlotDefs[I].Name, Sl) then
        Generic_ := SlotDefs[I].Fn;
      if ((Specific = nil) or (Specific = N.Wrapped)) and
        (SlotDefs[N.SlotIndex].W = SlotDefs[I].W) and T.IsSub(N.Owner) then
        Specific := N.Wrapped
      else
        UseGeneric := True;
    end
    else if (D.FTyp = tyNative) and (Sl = sNew) and
      (CodePointer(TVmNative(D).Fn) = CodePointer(@NewWrapper)) then
      Specific := TVmType(Ob(TVmNative(D).SelfRef)).S[sNew]
    else if (D = NoneO) and (Sl = sHash) then
      Specific := @HashNotImpl
    else
    begin
      UseGeneric := True;
      Generic_ := SlotDefs[I].Fn;
    end;
  end;
  if (Specific <> nil) and not UseGeneric then
    T.S[Sl] := Specific
  else
    T.S[Sl] := Generic_;
end;

{ fixup_slot_dispatchers }
procedure FixupSlots(T: TVmType);
var
  I: Integer;
  Done: set of TSlot;
begin
  Done := [];
  for I := 0 to High(SlotDefs) do
    if not (SlotDefs[I].Sl in Done) then
    begin
      Include(Done, SlotDefs[I].Sl);
      UpdateSlot(T, SlotDefs[I].Sl);
    end;
end;

{ update_slot, after T.Name has changed, for T and its subclasses }
procedure UpdateSlotsOf(T: TVmType; Name: TVmStr);
var
  I: Integer;
  Any: Boolean;

  procedure Sub(C: TVmType);
  var
    J: Integer;
  begin
    for J := 0 to High(SlotDefs) do
      if SlotDefs[J].Name = Name.S then
        UpdateSlot(C, SlotDefs[J].Sl);
    for J := 0 to High(C.Subs) do
      if C.Subs[J].Dict.Get(Name) = nil then
        Sub(C.Subs[J]);
  end;

begin
  Any := False;
  for I := 0 to High(SlotDefs) do
    Any := Any or (SlotDefs[I].Name = Name.S);
  if Any then
    Sub(T);
end;

function IsDunder(const S: string): Boolean;
begin
  Result := (Length(S) > 4) and (S[1] = '_') and (S[2] = '_') and
    (S[Length(S)] = '_') and (S[Length(S) - 1] = '_');
end;

{ type_setattro }
procedure TypeSetAttr(O, Name, V: TVmObj);
var
  T: TVmType;
  D: TVmObj;
  Keep: TRef;
begin
  T := TVmType(O);
  Name := AttrName(Name);
  if tfImmutable in T.Flags then
    raise TypeErr('cannot set ''' + SOf(Name) + ''' attribute of immutable ' +
      'type ''' + T.Name + '''');
  D := TypeLookup(T.FTyp, TVmStr(Name));
  if (D <> nil) and (D.FTyp.S[sSet] <> nil) then
  begin
    Keep := D;
    TSetFn(D.FTyp.S[sSet])(D, O, V);
    Exit;
  end;
  if V = nil then
  begin
    Keep := T.Dict.Get(Name);
    if not T.Dict.Del(Name) then
    begin
      raise NoAttr(O, Name);
    end;
  end
  else
    T.Dict.Put(Name, V);
  TypeModified(T);
  if IsDunder(SOf(Name)) then
    UpdateSlotsOf(T, TVmStr(Name));
end;

{ solid_base }
function SolidBase(T: TVmType): TVmType;
var
  B: TVmType;
begin
  if T.Base <> nil then
    B := SolidBase(T.Base)
  else
    B := tyObject;
  if (T.ObjClass <> B.ObjClass) or (T.SlotCount <> B.SlotCount) then
    Result := T
  else
    Result := B;
end;

function BestBase(Bases: TVmTuple): TVmType;
var
  I: Integer;
  W, C, B: TVmType;
begin
  Result := nil;
  W := nil;
  for I := 0 to Bases.Count - 1 do
  begin
    if not (Bases.Item(I) is TVmType) then
      raise TypeErr('bases must be types');
    B := TVmType(Bases.Item(I));
    if not (tfBase in B.Flags) then
      raise TypeErr('type ''' + B.Name + ''' is not an acceptable base type');
    C := SolidBase(B);
    if W = nil then
    begin
      W := C;
      Result := B;
    end
    else if W.IsSub(C) then
      Continue
    else if C.IsSub(W) then
    begin
      W := C;
      Result := B;
    end
    else
      raise TypeErr('multiple bases have instance lay-out conflict');
  end;
end;

function CalcMeta(Meta: TVmType; Bases: TVmTuple): TVmType;
var
  I: Integer;
  T: TVmType;
begin
  Result := Meta;
  for I := 0 to Bases.Count - 1 do
  begin
    T := Bases.Item(I).FTyp;
    if Result.IsSub(T) then
      Continue;
    if T.IsSub(Result) then
    begin
      Result := T;
      Continue;
    end;
    raise TypeErr('metaclass conflict: the metaclass of a derived class ' +
      'must be a (non-strict) subclass of the metaclasses of all its bases');
  end;
end;

{ mro_implementation }
function C3Mro(T: TVmType): TRef;
var
  Lists: array of TVmTuple;
  Pos: array of Integer;
  Res: TRefs;
  B: TVmTuple;
  I, J, K, N, Empty: Integer;
  C: TVmObj;
  Ok: Boolean;
  S: string;
begin
  B := TupleOf(T.Bases);
  for I := 0 to B.Count - 1 do
    for J := I + 1 to B.Count - 1 do
      if B.Item(I) = B.Item(J) then
      begin
        if B.Item(I) is TVmType then
          raise TypeErr('duplicate base class ' + TVmType(B.Item(I)).Name);
        raise TypeErr('duplicate base class');
      end;
  Lists := nil;
  Pos := nil;
  SetLength(Lists, B.Count + 1);
  SetLength(Pos, B.Count + 1);
  for I := 0 to B.Count - 1 do
    Lists[I] := TVmType(B.Item(I)).Mro;
  Lists[B.Count] := B;
  Res := nil;
  SetLength(Res, 1);
  Res[0] := T;
  N := 1;
  while True do
  begin
    Empty := 0;
    Ok := False;
    for I := 0 to High(Lists) do
    begin
      if Pos[I] >= Lists[I].Count then
      begin
        Inc(Empty);
        Continue;
      end;
      C := Lists[I].Item(Pos[I]);
      Ok := True;
      for J := 0 to High(Lists) do
        for K := Pos[J] + 1 to Lists[J].Count - 1 do
          if Lists[J].Item(K) = C then
            Ok := False;
      if not Ok then
        Continue;
      SetLength(Res, N + 1);
      Res[N] := C;
      Inc(N);
      for J := 0 to High(Lists) do
        if (Pos[J] < Lists[J].Count) and (Lists[J].Item(Pos[J]) = C) then
          Inc(Pos[J]);
      Break;
    end;
    if Empty = Length(Lists) then
      Break;
    if not Ok then
    begin
      S := '';
      Res := nil;
      for I := 0 to High(Lists) do
        if Pos[I] < Lists[I].Count then
        begin
          C := Lists[I].Item(Pos[I]);
          Ok := True;
          for J := 0 to High(Res) do
            if Ob(Res[J]) = C then
              Ok := False;
          if Ok then
          begin
            SetLength(Res, Length(Res) + 1);
            Res[High(Res)] := C;
            if S <> '' then
              S := S + ', ';
            S := S + TVmType(C).Name;
          end;
        end;
      raise TypeErr('Cannot create a consistent method resolution'#10 +
        'order (MRO) for bases ' + S);
    end;
  end;
  Result := NewTuple(Res);
end;

{ mro_invoke and mro_check }
function ComputeMro(T: TVmType): TRef;
var
  D: TVmObj;
  R: TRef;
  I: Integer;
  Solid: TVmType;
  M: TVmTuple;
begin
  if T.FTyp = tyType then
    Exit(C3Mro(T));
  D := TypeLookup(T.FTyp, Sp[pMroCall]);
  if (D = nil) or ((D is TVmNative) and (TVmNative(D).Owner = tyType)) then
    Exit(C3Mro(T));
  R := CallFound(D, T, []);
  Result := ToTuple(Ob(R));
  M := TupleOf(Result);
  Solid := SolidBase(T);
  for I := 0 to M.Count - 1 do
  begin
    if not (M.Item(I) is TVmType) then
      raise TypeErr('mro() returned a non-class (''' +
        M.Item(I).FTyp.Name + ''')');
    if not Solid.IsSub(SolidBase(TVmType(M.Item(I)))) then
      raise TypeErr('mro() returned base with unsuitable layout (''' +
        TVmType(M.Item(I)).Name + ''')');
  end;
end;

function Mangle(const Cls, Name: string): string;
var
  I, N: Integer;
begin
  N := Length(Name);
  if (Cls = '') or (N < 2) or (Name[1] <> '_') or (Name[2] <> '_') or
    ((Name[N] = '_') and (Name[N - 1] = '_')) or (Pos('.', Name) > 0) then
    Exit(Name);
  I := 1;
  while (I <= Length(Cls)) and (Cls[I] = '_') do
    Inc(I);
  if I > Length(Cls) then
    Exit(Name);
  Result := '_' + Copy(Cls, I, MaxInt) + Name;
end;

{ __dict__ and __weakref__ of a class }
function DescrDict(S: TVmObj): TRef;
begin
  Result := InstDict(S);
end;

procedure SetDescrDict(S, V: TVmObj);
begin
  if V = nil then
  begin
    S.FDict := nil;
    Exit;
  end;
  if not IsDict(V) then
    raise TypeErr('__dict__ must be set to a dictionary, not a ''' +
      V.FTyp.Name + '''');
  S.FDict := V;
end;

function DescrWeak(S: TVmObj): TRef;
begin
  Result := S.FWeak;
  if Result = nil then
    Result := NoneO;
end;

{ the slots, the dict and the weak references of a class of Python }
procedure NewSlots(T: TVmType; const Name: string; Bases: TVmTuple);
var
  SlO: TVmObj;
  L, NewL: TRefs;
  Keep: TRef;
  MayDict, MayWeak, AddDict, AddWeak: Boolean;
  I, J, N: Integer;
  S: string;
  D: TVmGetSet;
  B: TVmType;
begin
  T.SlotCount := T.Base.SlotCount;
  MayDict := not (tfDict in T.Base.Flags);
  MayWeak := not (tfWeak in T.Base.Flags) and not (tfItems in T.Base.Flags);
  AddDict := False;
  AddWeak := False;
  SlO := T.Dict.Get(Sp[pSlots]);
  Keep := SlO;
  if SlO = nil then
  begin
    AddDict := MayDict;
    AddWeak := MayWeak;
  end
  else
  begin
    if IsStr(SlO) then
    begin
      SetLength(L, 1);
      L[0] := SlO;
    end
    else
      L := ToRefs(SlO);
    if (L <> nil) and (tfItems in T.Base.Flags) then
      raise TypeErr('nonempty __slots__ not supported for subtype of ''' +
        T.Base.Name + '''');
    for I := 0 to High(L) do
    begin
      if not IsStr(Ob(L[I])) then
        raise TypeErr('__slots__ items must be strings, not ''' +
          Ob(L[I]).FTyp.Name + '''');
      S := SRef(L[I]);
      if not PythonIsIdentifier(S) then
        raise TypeErr('__slots__ must be identifiers');
      if S = '__dict__' then
      begin
        if not MayDict or AddDict then
          raise TypeErr('__dict__ slot disallowed: we already got one');
        AddDict := True;
      end;
      if S = '__weakref__' then
      begin
        if not MayWeak or AddWeak then
          raise TypeErr('__weakref__ slot disallowed: we already got one');
        AddWeak := True;
      end;
    end;
    NewL := nil;
    N := 0;
    for I := 0 to High(L) do
    begin
      S := SRef(L[I]);
      if (S = '__dict__') or (S = '__weakref__') then
        Continue;
      S := Mangle(Name, S);
      if (T.Dict.GetS(S) <> nil) and (S <> '__qualname__') and
        (S <> '__classcell__') and (S <> '__classdictcell__') then
        raise ValueErr(PythonReprStr(S) +
          ' in __slots__ conflicts with class variable');
      SetLength(NewL, N + 1);
      J := N;
      while (J > 0) and (SRef(NewL[J - 1]) > S) do
      begin
        NewL[J] := NewL[J - 1];
        Dec(J);
      end;
      NewL[J] := Intern(S);
      Inc(N);
    end;
    { secondary bases may provide them }
    for I := 0 to Bases.Count - 1 do
    begin
      B := TVmType(Bases.Item(I));
      if B = T.Base then
        Continue;
      if MayDict and (tfDict in B.Flags) then
        AddDict := True;
      if MayWeak and (tfWeak in B.Flags) then
        AddWeak := True;
    end;
    T.SlotNames := NewTuple(NewL);
    for I := 0 to N - 1 do
    begin
      D := TVmGetSet.Create(tyMember);
      D.Name := SRef(NewL[I]);
      D.Owner := T;
      D.Index := T.SlotCount;
      Inc(T.SlotCount);
      T.Dict.Put(Ob(NewL[I]), D);
    end;
  end;
  T.Flags := T.Flags + T.Base.Flags * [tfDict, tfWeak];
  if AddDict then
    Include(T.Flags, tfDict);
  if AddWeak then
    Include(T.Flags, tfWeak);
  if AddDict and (T.Dict.Get(Sp[pDict]) = nil) then
  begin
    AddGet(T, '__dict__', @DescrDict, @SetDescrDict);
    TVmGetSet(T.Dict.Get(Sp[pDict])).Doc :=
      'dictionary for instance variables';
  end;
  if AddWeak and (T.Dict.Get(Sp[pWeakref]) = nil) then
  begin
    AddGet(T, '__weakref__', @DescrWeak);
    TVmGetSet(T.Dict.Get(Sp[pWeakref])).Doc :=
      'list of weak references to the object';
  end;
  { a heap type always has the GC header, and the preheader of a
    managed dict or a managed weakref when its instances have one }
  Include(T.Flags, tfGC);
  if (tfDict in T.Flags) or (tfWeak in T.Flags) then
    Include(T.Flags, tfPreheader);
  { tp_basicsize is the one of the base plus the slots that this
    class adds; tp_itemsize is inherited }
  T.BasicSize := T.Base.BasicSize + 8 * (T.SlotCount - T.Base.SlotCount);
  T.ItemSize := T.Base.ItemSize;
end;

{ type_new }
function TypeNew(Meta: TVmType; const A: TArgs): TRef;
var
  Bases, NS, M, F, Keep, Names: TRef;
  BT: TVmTuple;
  Win, T: TVmType;
  D, K, V: TVmObj;
  I, P: Integer;
  Name: string;
  X: TArgs;
begin
  if (A.N <> 3) or not IsStr(A.Arg(0)) or not IsTuple(A.Arg(1)) or
    not IsDict(A.Arg(2)) then
  begin
    if A.N <> 3 then
      raise TypeErr(Format('type.__new__() takes exactly 3 arguments ' +
        '(%d given)', [A.N]));
    if not IsStr(A.Arg(0)) then
      raise TypeErr('type.__new__() argument 1 must be str, not ' +
        A.Arg(0).FTyp.Name);
    if not IsTuple(A.Arg(1)) then
      raise TypeErr('type.__new__() argument 2 must be tuple, not ' +
        A.Arg(1).FTyp.Name);
    raise TypeErr('type.__new__() argument 3 must be dict, not ' +
      A.Arg(2).FTyp.Name);
  end;
  Name := SOf(A.Arg(0));
  Bases := A.Arg(1);
  BT := TupleOf(Bases);
  if BT.Count = 0 then
  begin
    Bases := Tuple1(tyObject);
    BT := TupleOf(Bases);
  end
  else
  begin
    for I := 0 to BT.Count - 1 do
      if not (BT.Item(I) is TVmType) then
      begin
        M := TryAttr(BT.Item(I), Sp[pMroEntries]);
        if M <> nil then
          raise TypeErr('type() doesn''t support MRO entry resolution; ' +
            'use types.new_class()');
      end;
    Win := CalcMeta(Meta, BT);
    if Win <> Meta then
    begin
      if Win.S[sNew] <> CodePointer(@VmCore.TypeNew) then
        Exit(TNewFn(Win.S[sNew])(Win, A));
      Meta := Win;
    end;
  end;
  NS := NewDict;
  T := TVmType(Meta.ObjClass.Create(Meta));
  Result := T;
  if Meta.SlotCount > 0 then
    SetLength(T.FSlots, Meta.SlotCount);
  T.Base := BestBase(BT);
  T.Name := Name;
  T.Bases := Bases;
  T.Flags := [tfHeap, tfBase] + T.Base.Flags * [tfItems];
  T.ObjClass := T.Base.ObjClass;
  T.FDict := NS;
  P := 0;
  while TVmDict(A.Arg(2)).Next(P, K, V) do
    DictOf(NS).Put(K, V);
  TypeModified(T);
  T.Track;
  if Pos(#0, Name) > 0 then
    raise ValueErr('type name must not contain null characters');
  NewSlots(T, Name, BT);
  { type_new_set_module, _ht_name, _doc }
  if T.Dict.Get(Sp[pModule]) = nil then
    if Assigned(CurrentModule) then
    begin
      M := CurrentModule();
      if M <> nil then
        T.Dict.Put(Sp[pModule], Ob(M));
    end;
  D := T.Dict.Get(Sp[pQualName]);
  if D <> nil then
  begin
    if not IsStr(D) then
      raise TypeErr('type __qualname__ must be a str, not ' + D.FTyp.Name);
    T.QualName := D;
    T.Dict.Del(Sp[pQualName]);
  end
  else
    T.QualName := A.Arg(0);
  D := T.Dict.Get(Sp[pNew]);
  if (D <> nil) and (D.FTyp = FunctionType) then
  begin
    F := MakeStaticMethod(D);
    T.Dict.Put(Sp[pNew], Ob(F));
  end;
  D := T.Dict.Get(Sp[pInitSubclass]);
  if (D <> nil) and (D.FTyp = FunctionType) then
  begin
    F := MakeClassMethod(D);
    T.Dict.Put(Sp[pInitSubclass], Ob(F));
  end;
  D := T.Dict.Get(Sp[pClassGetItem]);
  if (D <> nil) and (D.FTyp = FunctionType) then
  begin
    F := MakeClassMethod(D);
    T.Dict.Put(Sp[pClassGetItem], Ob(F));
  end;
  D := T.Dict.Get(Sp[pClassCell]);
  if D <> nil then
  begin
    if not (D is TVmCell) then
      raise TypeErr('__classcell__ must be a nonlocal cell, not ' +
        ReprS(D.FTyp));
    TVmCell(D).V := T;
    T.Dict.Del(Sp[pClassCell]);
  end;
  D := T.Dict.Get(Sp[pClassDictCell]);
  if D <> nil then
  begin
    TVmCell(D).V := T.FDict;
    T.Dict.Del(Sp[pClassDictCell]);
  end;
  { PyType_Ready }
  T.MroRef := ComputeMro(T);
  for I := 1 to T.Mro.Count - 1 do
  begin
    Win := TVmType(T.Mro.Item(I));
    InheritSlots(T, Win);
  end;
  T.S[sNew] := T.Base.S[sNew];
  if T.Dict.Get(Sp[pDoc]) = nil then
    T.Dict.Put(Sp[pDoc], NoneO);
  if (T.Dict.Get(Sp[pHash]) = nil) and (T.Dict.Get(Sp[pEq]) <> nil) then
    T.Dict.Put(Sp[pHash], NoneO);
  for I := 0 to BT.Count - 1 do
    AddSubclass(TVmType(BT.Item(I)), T);
  T.Ready := True;
  TypeModified(T);
  FixupSlots(T);
  { type_new_set_names }
  Names := T.Dict.CopyDict;
  P := 0;
  while DictOf(Names).Next(P, K, V) do
  begin
    D := TypeLookup(V.FTyp, Sp[pSetName]);
    if D <> nil then
      try
        Keep := V;
        CallFound(D, V, [T, K]);
      except
        on E: EVmError do
        begin
          if Assigned(AddNote) then
            AddNote(Ob(E.Val), 'Error calling __set_name__ on ''' +
              V.FTyp.Name + ''' instance ' + ReprS(K) + ' in ''' +
              T.Name + '''');
          raise;
        end;
      end;
  end;
  { type_new_init_subclass }
  D := nil;
  for I := 1 to T.Mro.Count - 1 do
  begin
    D := TVmType(T.Mro.Item(I)).Dict.Get(Sp[pInitSubclass]);
    if D <> nil then
      Break;
  end;
  if D <> nil then
  begin
    F := D;
    if D.FTyp.S[sGet] <> nil then
      F := TTernaryFn(D.FTyp.S[sGet])(D, nil, T);
    X.P := A.P + A.N;
    X.N := 0;
    X.Kw := A.Kw;
    Call(Ob(F), X);
  end;
end;

function MakeClass(const Name: string; const Bases: array of TVmType;
  Dict: TVmDict): TRef;
var
  R, B: TRefs;
  T: TRef;
  I: Integer;
begin
  B := nil;
  SetLength(B, Length(Bases));
  for I := 0 to High(Bases) do
    B[I] := Bases[I];
  T := NewTuple(B);
  R := nil;
  SetLength(R, 3);
  R[0] := NewStr(Name);
  R[1] := T;
  if Dict = nil then
    R[2] := NewDict
  else
    R[2] := Dict;
  Result := CallRefs(tyType, R);
end;

function TypeDot(T: TVmType): string;
var
  M: TRef;
begin
  if not (tfHeap in T.Flags) then
    Exit(T.Name);
  M := TypeModule(T);
  Result := TypeQualName(T);
  if (M <> nil) and IsStr(Ob(M)) and (SRef(M) <> 'builtins') then
    Result := SRef(M) + '.' + Result;
end;

function TypeModule(T: TVmType): TRef;
var
  P: Integer;
  D: TVmObj;
begin
  if tfHeap in T.Flags then
  begin
    D := T.Dict.Get(Sp[pModule]);
    if D = nil then
      raise ErrVal(exAttributeError, Sp[pModule]);
    Exit(D);
  end;
  P := LastDelimiter('.', T.Name);
  if P > 0 then
    Result := Intern(Copy(T.Name, 1, P - 1))
  else
    Result := Intern('builtins');
end;

function TypeQualName(T: TVmType): string;
begin
  if T.QualName <> nil then
    Result := SRef(T.QualName)
  else
    Result := Copy(T.Name, LastDelimiter('.', T.Name) + 1, MaxInt);
end;

{ find_signature }
function SigEnd(const Name, Doc: string): Integer;
var
  N: string;
begin
  N := Copy(Name, LastDelimiter('.', Name) + 1, MaxInt);
  Result := 0;
  if (Copy(Doc, 1, Length(N)) = N) and (Copy(Doc, Length(N) + 1, 1) = '(')
    then
    Result := Pos(')'#10'--'#10#10, Doc);
end;

function SigOfDoc(const Name, Doc: string): TRef;
var
  E, N: Integer;
begin
  E := SigEnd(Name, Doc);
  if E = 0 then
    Exit(NoneO);
  N := Pos('(', Doc);
  Result := NewStr(Copy(Doc, N, E - N + 1));
end;

function TextOfDoc(const Name, Doc: string): TRef;
var
  E: Integer;
begin
  if Doc = '' then
    Exit(NoneO);
  E := SigEnd(Name, Doc);
  if E = 0 then
    Result := NewStr(Doc)
  else
    { E is the ')' before #10'--'#10#10: the text begins behind them }
    Result := NewStr(Copy(Doc, E + 6, MaxInt));
end;

{ ---- protocols ---- }

function Repr(O: TVmObj): TRef;
var
  F: CodePointer;
begin
  if O = nil then
    Exit(NewStr('<NULL>'));
  F := O.FTyp.S[sRepr];
  if F = nil then
    Exit(NewStr('<' + O.FTyp.Name + ' object at 0x' +
      LowerCase(HexStr(Pointer(O))) + '>'));
  EnterCall(' while getting the repr of an object');
  try
    Result := TUnaryFn(F)(O);
  finally
    LeaveCall;
  end;
  if not IsStr(Ob(Result)) then
    raise TypeErr('__repr__ returned non-string (type ' +
      Ob(Result).FTyp.Name + ')');
end;

function ReprS(O: TVmObj): string;
begin
  Result := SRef(Repr(O));
end;

function Str(O: TVmObj): TRef;
var
  F: CodePointer;
begin
  if O = nil then
    Exit(NewStr('<NULL>'));
  if O.FTyp = tyStr then
    Exit(O);
  F := O.FTyp.S[sStr];
  if F = nil then
    Exit(Repr(O));
  EnterCall(' while getting the str of an object');
  try
    Result := TUnaryFn(F)(O);
  finally
    LeaveCall;
  end;
  if not IsStr(Ob(Result)) then
    raise TypeErr('__str__ returned non-string (type ' +
      Ob(Result).FTyp.Name + ')');
end;

function StrS(O: TVmObj): string;
begin
  Result := SRef(Str(O));
end;

function HashOf(O: TVmObj): Int64;
begin
  if O.FTyp = tyStr then
    Result := TVmStr(O).Hash
  else
    Result := TIntFn(O.FTyp.S[sHash])(O);
end;

function Truth(O: TVmObj): Boolean;
var
  T: TVmType;
begin
  if O = TrueO then
    Exit(True);
  if (O = FalseO) or (O = NoneO) then
    Exit(False);
  T := O.FTyp;
  if T.S[nbBool] <> nil then
    Result := TBoolFn(T.S[nbBool])(O)
  else if T.S[mpLen] <> nil then
    Result := TIntFn(T.S[mpLen])(O) <> 0
  else if T.S[sqLen] <> nil then
    Result := TIntFn(T.S[sqLen])(O) <> 0
  else
    Result := True;
end;

const
  Swapped: array[0..5] of Integer = (opGt, opGe, opEq, opNe, opLt, opLe);

{ do_richcompare }
function RichCompare(A, B: TVmObj; Op: Integer): TRef;
var
  Done: Boolean;
  FA, FB: CodePointer;
begin
  EnterCall(' in comparison');
  try
    FA := A.FTyp.S[sRich];
    FB := B.FTyp.S[sRich];
    Done := False;
    if (A.FTyp <> B.FTyp) and (FB <> nil) and B.FTyp.IsSub(A.FTyp) then
    begin
      Done := True;
      Result := TRichFn(FB)(B, A, Swapped[Op]);
      if Ob(Result) <> NotImplO then
        Exit;
    end;
    if FA <> nil then
    begin
      Result := TRichFn(FA)(A, B, Op);
      if Ob(Result) <> NotImplO then
        Exit;
    end;
    if not Done and (FB <> nil) then
    begin
      Result := TRichFn(FB)(B, A, Swapped[Op]);
      if Ob(Result) <> NotImplO then
        Exit;
    end;
    case Op of
      opEq:
        Result := NewBool(A = B);
      opNe:
        Result := NewBool(A <> B);
      else
        raise TypeErr('''' + OpNames[Op] + ''' not supported between ' +
          'instances of ''' + A.FTyp.Name + ''' and ''' + B.FTyp.Name +
          '''');
    end;
  finally
    LeaveCall;
  end;
end;

{ PyObject_RichCompareBool }
function CompareBool(A, B: TVmObj; Op: Integer): Boolean;
var
  R: TRef;
begin
  if A = B then
  begin
    if Op = opEq then
      Exit(True);
    if Op = opNe then
      Exit(False);
  end;
  R := RichCompare(A, B, Op);
  Result := Truth(Ob(R));
end;

function EqBool(A, B: TVmObj): Boolean;
begin
  Result := CompareBool(A, B, opEq);
end;

function LenOf(O: TVmObj): Int64;
begin
  if O.FTyp.S[sqLen] <> nil then
    Result := TIntFn(O.FTyp.S[sqLen])(O)
  else if O.FTyp.S[mpLen] <> nil then
    Result := TIntFn(O.FTyp.S[mpLen])(O)
  else
    raise TypeErr('object of type ''' + O.FTyp.Name + ''' has no len()');
end;

function LenHint(O: TVmObj; Default: Int64): Int64;
var
  R: TRef;
begin
  if (O.FTyp.S[sqLen] <> nil) or (O.FTyp.S[mpLen] <> nil) then
    try
      Exit(LenOf(O));
    except
      on E: EVmError do
        if not ErrIs(E, exTypeError) then
          raise;
    end;
  if TypeLookup(O.FTyp, Sp[pLengthHint]) = nil then
    Exit(Default);
  try
    R := CallSpec(O, '__length_hint__', []);
  except
    on E: EVmError do
      if ErrIs(E, exTypeError) then
        R := NotImplO
      else
        raise;
  end;
  if Ob(R) = NotImplO then
    Exit(Default);
  if not IsInt(Ob(R)) then
    raise TypeErr('__length_hint__ must be an integer, not ' +
      Ob(R).FTyp.Name);
  Result := IndexInt(Ob(R));
  if Result < 0 then
    raise ValueErr('__length_hint__() should return >= 0');
end;

function SeqIndex(K: TVmObj): Int64;
var
  R: TRef;
begin
  R := Index(K);
  if TVmInt(Ob(R)).IsBig then
    raise IndexErr('cannot fit ''' + K.FTyp.Name +
      ''' into an index-sized integer');
  Result := TVmInt(Ob(R)).V;
end;

function GetItem(O, K: TVmObj): TRef;
var
  I: Int64;
  M: TRef;
begin
  if O.FTyp.S[mpSub] <> nil then
    Exit(TBinaryFn(O.FTyp.S[mpSub])(O, K));
  if O.FTyp.S[sqItem] <> nil then
  begin
    if not HasIndex(K) then
      raise TypeErr('sequence index must be integer, not ''' +
        K.FTyp.Name + '''');
    I := SeqIndex(K);
    Exit(SeqItem(O, I));
  end;
  if O is TVmType then
  begin
    if (O = tyType) and Assigned(GenericAliasNew) then
      Exit(GenericAliasNew(O, K));
    M := TypeAttr(TVmType(O), Sp[pClassGetItem]);
    if (M <> nil) and (Ob(M) <> NoneO) then
      Exit(Call1(Ob(M), K));
    raise TypeErr('type ''' + TVmType(O).Name + ''' is not subscriptable');
  end;
  raise TypeErr('''' + O.FTyp.Name + ''' object is not subscriptable');
end;

function SeqItem(O: TVmObj; I: Int64): TRef;
begin
  if O.FTyp.S[sqItem] = nil then
  begin
    if O.FTyp.S[mpSub] <> nil then
      raise TypeErr(O.FTyp.Name + ' is not a sequence');
    raise TypeErr('''' + O.FTyp.Name + ''' object does not support ' +
      'indexing');
  end;
  if (I < 0) and (O.FTyp.S[sqLen] <> nil) then
    Inc(I, TIntFn(O.FTyp.S[sqLen])(O));
  Result := TItemFn(O.FTyp.S[sqItem])(O, I);
end;

procedure SetItem(O, K, V: TVmObj);
var
  I: Int64;
begin
  if O.FTyp.S[mpAss] <> nil then
  begin
    TSetFn(O.FTyp.S[mpAss])(O, K, V);
    Exit;
  end;
  if O.FTyp.S[sqAss] <> nil then
  begin
    if not HasIndex(K) then
      raise TypeErr('sequence index must be integer, not ''' +
        K.FTyp.Name + '''');
    I := SeqIndex(K);
    if (I < 0) and (O.FTyp.S[sqLen] <> nil) then
      Inc(I, TIntFn(O.FTyp.S[sqLen])(O));
    TAssItemFn(O.FTyp.S[sqAss])(O, I, V);
    Exit;
  end;
  if V = nil then
    raise TypeErr('''' + O.FTyp.Name + ''' object doesn''t support item ' +
      'deletion');
  raise TypeErr('''' + O.FTyp.Name + ''' object does not support item ' +
    'assignment');
end;

function Contains(O, V: TVmObj): Boolean;
begin
  if O.FTyp.S[sqContains] <> nil then
    Result := TContainsFn(O.FTyp.S[sqContains])(O, V)
  else
    Result := IterContains(O, V);
end;

function IsIterator(O: TVmObj): Boolean;
begin
  Result := (O.FTyp.S[sNext] <> nil) and
    (O.FTyp.S[sNext] <> CodePointer(@NextNotImpl));
end;

function IsIterable(O: TVmObj): Boolean;
begin
  Result := (O.FTyp.S[sIter] <> nil) or ((O.FTyp.S[sqItem] <> nil) and
    not (O is TVmDict));
end;

function Iter(O: TVmObj): TRef;
begin
  if O.FTyp.S[sIter] = nil then
  begin
    if not IsIterable(O) then
      raise TypeErr('''' + O.FTyp.Name + ''' object is not iterable');
    Exit(SeqIterNew(O));
  end;
  Result := TUnaryFn(O.FTyp.S[sIter])(O);
  if not IsIterator(Ob(Result)) then
    raise TypeErr('iter() returned non-iterator of type ''' +
      Ob(Result).FTyp.Name + '''');
end;

function IterNext(It: TVmObj): TRef;
begin
  Result := TUnaryFn(It.FTyp.S[sNext])(It);
end;

function ToRefs(O: TVmObj): TRefs;
var
  It, X: TRef;
  N: Integer;
begin
  if O.FTyp = tyTuple then
    Exit(TVmTuple(O).A);
  if O.FTyp = tyList then
    Exit(Copy(TVmList(O).A, 0, TVmList(O).Count));
  It := Iter(O);
  N := 0;
  Result := nil;
  while True do
  begin
    X := IterNext(Ob(It));
    if X = nil then
      Break;
    if N = Length(Result) then
      SetLength(Result, N + N div 2 + 8);
    Result[N] := X;
    Inc(N);
  end;
  SetLength(Result, N);
end;

function ToRefsMsg(O: TVmObj; const Msg: string): TRefs;
begin
  if not IsIterable(O) then
    raise TypeErr(Msg);
  Result := ToRefs(O);
end;

function ToTuple(O: TVmObj): TRef;
begin
  if O.FTyp = tyTuple then
    Result := O
  else
    Result := NewTuple(ToRefs(O));
end;

function Callable(O: TVmObj): Boolean;
begin
  Result := O.FTyp.S[sCall] <> nil;
end;

{ abstract_get_bases }
function AbstractBases(C: TVmObj): TRef;
begin
  Result := TryAttr(C, Sp[pBases]);
  if (Result <> nil) and not IsTuple(Ob(Result)) then
    Result := nil;
end;

function AbstractIsSub(D, C: TVmObj): Boolean;
var
  B: TRef;
  I: Integer;
begin
  if D = C then
    Exit(True);
  B := AbstractBases(D);
  Result := False;
  if B = nil then
    Exit;
  EnterCall(' in __issubclass__');
  try
    for I := 0 to TupleOf(B).Count - 1 do
      if AbstractIsSub(TupleOf(B).Item(I), C) then
        Exit(True);
  finally
    LeaveCall;
  end;
end;

function RecIsInstance(O, Cls: TVmObj): Boolean;
var
  C: TRef;
begin
  if Cls is TVmType then
  begin
    Result := O.FTyp.IsSub(TVmType(Cls));
    if not Result then
    begin
      C := TryAttr(O, Sp[pClass]);
      if (C <> nil) and (Ob(C) <> O.FTyp) and (Ob(C) is TVmType) then
        Result := TVmType(Ob(C)).IsSub(TVmType(Cls));
    end;
    Exit;
  end;
  if AbstractBases(Cls) = nil then
    raise TypeErr('isinstance() arg 2 must be a type, a tuple of types, ' +
      'or a union');
  C := TryAttr(O, Sp[pClass]);
  Result := (C <> nil) and AbstractIsSub(Ob(C), Cls);
end;

function RecIsSubclass(C, Cls: TVmObj): Boolean;
begin
  if (C is TVmType) and (Cls is TVmType) then
    Exit(TVmType(C).IsSub(TVmType(Cls)));
  if AbstractBases(C) = nil then
    raise TypeErr('issubclass() arg 1 must be a class');
  if (AbstractBases(Cls) = nil) then
    raise TypeErr('issubclass() arg 2 must be a class, a tuple of classes, ' +
      'or a union');
  Result := AbstractIsSub(C, Cls);
end;

function IsInstance(O, Cls: TVmObj): Boolean;
var
  I: Integer;
  D: TVmObj;
  R: TRef;
begin
  if O.FTyp = Cls then
    Exit(True);
  if Cls.FTyp = tyType then
    Exit(RecIsInstance(O, Cls));
  if IsTuple(Cls) then
  begin
    Result := False;
    EnterCall(' in __instancecheck__');
    try
      for I := 0 to TVmTuple(Cls).Count - 1 do
        if IsInstance(O, TVmTuple(Cls).Item(I)) then
          Exit(True);
    finally
      LeaveCall;
    end;
    Exit;
  end;
  D := TypeLookup(Cls.FTyp, Sp[pInstanceCheck]);
  if D <> nil then
  begin
    EnterCall(' in __instancecheck__');
    try
      R := CallFound(D, Cls, [O]);
    finally
      LeaveCall;
    end;
    Exit(Truth(Ob(R)));
  end;
  Result := RecIsInstance(O, Cls);
end;

function IsSubclass(C, Cls: TVmObj): Boolean;
var
  I: Integer;
  D: TVmObj;
  R: TRef;
begin
  if Cls.FTyp = tyType then
  begin
    if C = Cls then
      Exit(True);
    Exit(RecIsSubclass(C, Cls));
  end;
  if IsTuple(Cls) then
  begin
    Result := False;
    EnterCall(' in __subclasscheck__');
    try
      for I := 0 to TVmTuple(Cls).Count - 1 do
        if IsSubclass(C, TVmTuple(Cls).Item(I)) then
          Exit(True);
    finally
      LeaveCall;
    end;
    Exit;
  end;
  D := TypeLookup(Cls.FTyp, Sp[pSubclassCheck]);
  if D <> nil then
  begin
    EnterCall(' in __subclasscheck__');
    try
      R := CallFound(D, Cls, [C]);
    finally
      LeaveCall;
    end;
    Exit(Truth(Ob(R)));
  end;
  Result := RecIsSubclass(C, Cls);
end;

const
  OpText: array[nbAdd..nbIndex] of string = ('+', '-', '*', '%', 'divmod()',
    '** or pow()', '<<', '>>', '&', '^', '|', '//', '/', '@',
    '+=', '-=', '*=', '%=', '', '**=', '<<=', '>>=', '&=', '^=', '|=',
    '//=', '/=', '@=', '-', '+', 'abs()', '', '~', '', '', '');

function BinErr(A, B: TVmObj; const Op: string): EVmError;
begin
  if (Op = '>>') and (A is TVmNative) and (TVmNative(A).Name = 'print') then
    Exit(TypeErr('unsupported operand type(s) for ' + Op + ': ''' +
      A.FTyp.Name + ''' and ''' + B.FTyp.Name + '''. Did you mean ' +
      '"print(<message>, file=<output_stream>)"?'));
  Result := TypeErr('unsupported operand type(s) for ' + Op + ': ''' +
    A.FTyp.Name + ''' and ''' + B.FTyp.Name + '''');
end;

{ binary_op1: NotImplemented if neither side knows the operation.
  nbPow holds a ternaryfunc of three arguments, not a binaryfunc; it is
  called with None as the modulus, as _PyNumber_PowerNoMod does. }
function Binary1(A, B: TVmObj; Sl: TSlot): TRef;
var
  FA, FB: CodePointer;
  Ternary: Boolean;
begin
  Ternary := Sl = nbPow;
  FA := A.FTyp.S[Sl];
  FB := nil;
  if A.FTyp <> B.FTyp then
  begin
    FB := B.FTyp.S[Sl];
    if FB = FA then
      FB := nil;
  end;
  if FA <> nil then
  begin
    if (FB <> nil) and B.FTyp.IsSub(A.FTyp) then
    begin
      if Ternary then
        Result := TTernaryFn(FB)(A, B, NoneO)
      else
        Result := TBinaryFn(FB)(A, B);
      if Ob(Result) <> NotImplO then
        Exit;
      FB := nil;
    end;
    if Ternary then
      Result := TTernaryFn(FA)(A, B, NoneO)
    else
      Result := TBinaryFn(FA)(A, B);
    if Ob(Result) <> NotImplO then
      Exit;
  end;
  if FB <> nil then
  begin
    if Ternary then
      Result := TTernaryFn(FB)(A, B, NoneO)
    else
      Result := TBinaryFn(FB)(A, B);
    Exit;
  end;
  Result := NotImplO;
end;

{ sequence_repeat }
function RepeatSeq(F: CodePointer; S, N: TVmObj): TRef;
var
  R: TRef;
begin
  if not HasIndex(N) then
    raise TypeErr('can''t multiply sequence by non-int of type ''' +
      N.FTyp.Name + '''');
  R := Index(N);
  if TVmInt(Ob(R)).IsBig then
    raise OverflowErr('cannot fit ''' + N.FTyp.Name +
      ''' into an index-sized integer');
  Result := TItemFn(F)(S, TVmInt(Ob(R)).V);
end;

function Binary(A, B: TVmObj; Sl: TSlot): TRef;
begin
  Result := Binary1(A, B, Sl);
  if Ob(Result) <> NotImplO then
    Exit;
  if Sl = nbAdd then
  begin
    if A.FTyp.S[sqConcat] <> nil then
      Exit(TBinaryFn(A.FTyp.S[sqConcat])(A, B));
  end
  else if Sl = nbMul then
  begin
    if A.FTyp.S[sqRepeat] <> nil then
      Exit(RepeatSeq(A.FTyp.S[sqRepeat], A, B));
    if B.FTyp.S[sqRepeat] <> nil then
      Exit(RepeatSeq(B.FTyp.S[sqRepeat], B, A));
  end;
  raise BinErr(A, B, OpText[Sl]);
end;

{ Sl is the slot of the operation without "=". nbPow and niPow hold a
  ternaryfunc of three arguments; it is called with None as the modulus. }
function InPlace(A, B: TVmObj; Sl: TSlot): TRef;
var
  ISl: TSlot;
  F: CodePointer;
  Ternary: Boolean;
begin
  Ternary := Sl = nbPow;
  ISl := TSlot(Ord(Sl) - Ord(nbAdd) + Ord(niAdd));
  F := A.FTyp.S[ISl];
  if F <> nil then
  begin
    if Ternary then
      Result := TTernaryFn(F)(A, B, NoneO)
    else
      Result := TBinaryFn(F)(A, B);
    if Ob(Result) <> NotImplO then
      Exit;
  end;
  Result := Binary1(A, B, Sl);
  if Ob(Result) <> NotImplO then
    Exit;
  if Sl = nbAdd then
  begin
    F := A.FTyp.S[sqIConcat];
    if F = nil then
      F := A.FTyp.S[sqConcat];
    if F <> nil then
      Exit(TBinaryFn(F)(A, B));
  end
  else if Sl = nbMul then
  begin
    F := A.FTyp.S[sqIRepeat];
    if F = nil then
      F := A.FTyp.S[sqRepeat];
    if F <> nil then
      Exit(RepeatSeq(F, A, B));
    if B.FTyp.S[sqRepeat] <> nil then
      Exit(RepeatSeq(B.FTyp.S[sqRepeat], B, A));
  end;
  raise BinErr(A, B, OpText[ISl]);
end;

{ ternary_op }
function Power(A, B, M: TVmObj): TRef;
var
  FA, FB, FM: CodePointer;
begin
  FA := A.FTyp.S[nbPow];
  FB := nil;
  if A.FTyp <> B.FTyp then
  begin
    FB := B.FTyp.S[nbPow];
    if FB = FA then
      FB := nil;
  end;
  if M = nil then
    M := NoneO;
  Result := NotImplO;
  if FA <> nil then
  begin
    if (FB <> nil) and B.FTyp.IsSub(A.FTyp) then
    begin
      Result := TTernaryFn(FB)(A, B, M);
      if Ob(Result) <> NotImplO then
        Exit;
      FB := nil;
    end;
    Result := TTernaryFn(FA)(A, B, M);
    if Ob(Result) <> NotImplO then
      Exit;
  end;
  if FB <> nil then
  begin
    Result := TTernaryFn(FB)(A, B, M);
    if Ob(Result) <> NotImplO then
      Exit;
  end;
  FM := M.FTyp.S[nbPow];
  if (FM <> nil) and (FM <> FA) and (FM <> FB) and (M <> NoneO) then
  begin
    Result := TTernaryFn(FM)(A, B, M);
    if Ob(Result) <> NotImplO then
      Exit;
  end;
  if M = NoneO then
    raise BinErr(A, B, '** or pow()');
  raise TypeErr('unsupported operand type(s) for ** or pow(): ''' +
    A.FTyp.Name + ''', ''' + B.FTyp.Name + ''', ''' + M.FTyp.Name + '''');
end;

function Unary(A: TVmObj; Sl: TSlot): TRef;
begin
  if A.FTyp.S[Sl] = nil then
    if Sl = nbAbs then
      raise TypeErr('bad operand type for abs(): ''' + A.FTyp.Name + '''')
    else
      raise TypeErr('bad operand type for unary ' + OpText[Sl] + ': ''' +
        A.FTyp.Name + '''');
  Result := TUnaryFn(A.FTyp.S[Sl])(A);
end;

function HasIndex(O: TVmObj): Boolean;
begin
  if O is TVmInt then
    Exit(True);
  Result := O.FTyp.S[nbIndex] <> nil;
end;

function Index(O: TVmObj): TRef;
begin
  if O is TVmInt then
    Exit(O);
  if not HasIndex(O) then
    raise TypeErr('''' + O.FTyp.Name + ''' object cannot be interpreted as ' +
      'an integer');
  Result := TUnaryFn(O.FTyp.S[nbIndex])(O);
  if not (Ob(Result) is TVmInt) then
    raise TypeErr('__index__ returned non-int (type ' +
      Ob(Result).FTyp.Name + ')');
end;

function IndexInt(O: TVmObj; Clip: Boolean): Int64;
var
  R: TRef;
begin
  R := Index(O);
  with TVmInt(Ob(R)) do
  begin
    if not IsBig then
      Exit(V);
    if Clip then
      if Big.Negative then
        Exit(Low(Int64))
      else
        Exit(High(Int64));
  end;
  raise OverflowErr('cannot fit ''' + O.FTyp.Name +
    ''' into an index-sized integer');
end;

function IntVal(O: TVmObj): Int64;
var
  R: TRef;
begin
  R := Index(O);
  if TVmInt(Ob(R)).IsBig then
    raise OverflowErr('Python int too large to convert to C long');
  Result := TVmInt(Ob(R)).V;
end;

function BigOf(O: TVmObj): TBigNum;
begin
  if TVmInt(O).IsBig then
    Result := TVmInt(O).Big
  else
    Result := BigFromInt64(TVmInt(O).V);
end;

function FloatVal(O: TVmObj): Double;
var
  R: TRef;
begin
  if O is TVmFloat then
    Exit(TVmFloat(O).V);
  if (O.FTyp.S[nbFloat] <> nil) then
  begin
    R := TUnaryFn(O.FTyp.S[nbFloat])(O);
    if not (Ob(R) is TVmFloat) then
      raise TypeErr(O.FTyp.Name + '.__float__ returned non-float (type ' +
        Ob(R).FTyp.Name + ')');
    Exit(TVmFloat(Ob(R)).V);
  end;
  if HasIndex(O) then
  begin
    R := Index(O);
    Exit(FloatVal(Ob(R)));
  end;
  raise TypeErr('must be real number, not ' + O.FTyp.Name);
end;

function GetBuffer(O: TVmObj; out B: TBufInfo): Boolean;
begin
  B.P := nil;
  B.Len := 0;
  B.ReadOnly := True;
  if O.FTyp.S[sBuffer] = nil then
    Exit(False);
  Result := TBufferFn(O.FTyp.S[sBuffer])(O, B);
end;

function FixIndex(I, N: Int64): Int64;
begin
  if I < 0 then
    Inc(I, N);
  Result := I;
end;

var
  { Py_ReprEnter: the objects whose repr is being made }
  InRepr: array of TVmObj;

function ReprEnter(O: TVmObj): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(InRepr) do
    if InRepr[I] = O then
      Exit(False);
  SetLength(InRepr, Length(InRepr) + 1);
  InRepr[High(InRepr)] := O;
  Result := True;
end;

procedure ReprLeave(O: TVmObj);
var
  I: Integer;
begin
  for I := High(InRepr) downto 0 do
    if InRepr[I] = O then
    begin
      Delete(InRepr, I, 1);
      Exit;
    end;
end;

{ ---- the beginning ---- }

{ a type without its dict, as there is no type dict yet }
function RawType(const Name: string; Cls: TVmClass; Flags: TTypeFlags):
  TVmType;
begin
  Result := TVmType.Create(tyType);
  Inc(Result.FRefs);
  Result.Name := Name;
  Result.ObjClass := Cls;
  if not (tfNoGC in Flags) then
    Flags := Flags + [tfGC];
  Result.Flags := Flags + [tfImmutable];
  Result.BasicSize := 16;
  Inc(LastVersion);
  Result.Version := LastVersion;
end;

{ a type of this unit: its base and its dict }
procedure Finish(T: TVmType);
begin
  T.FDict := NewDict;
  if T <> tyObject then
    T.Base := tyObject;
end;

procedure InitCore;
var
  I: Integer;
  T: TVmObj;
  R: TRef;
  P: TSpecial;
  O: TVmStr;
  N: TVmInt;
begin
  { the lowest stack address a call may reach. On Darwin the RTL
    says StackLength = 256KB while the main thread has 8MB and
    StackBottom is not the bottom of it, so take the address of a
    local here minus 7MB. Elsewhere StackBottom is the bottom: keep
    400000 bytes above it, or a quarter of StackLength when the RTL
    reports less than 1.6MB }
  {$IFDEF DARWIN}
  StackLimit := PtrUInt(@I) - 7 * 1024 * 1024;
  {$ELSE}
  if StackLength < 1600000 then
    StackLimit := PtrUInt(StackBottom) + StackLength div 4
  else
    StackLimit := PtrUInt(StackBottom) + 400000;
  {$ENDIF}
  T := TVmObj.Create(nil);
  R := T;
  RefOffset := PtrUInt(Pointer(R)) - PtrUInt(T);
  T.FRefs := 1 shl 30;
  for I := 0 to 2 do
  begin
    GcHeads[I] := TVmObj.Create(nil);
    GcHeads[I].FRefs := 1 shl 30;
    GcHeads[I].FGcNext := GcHeads[I];
    GcHeads[I].FGcPrev := GcHeads[I];
  end;
  GcSweep := TGcSweep.Create;
  tyType := RawType('type', TVmType, [tfBase, tfDict, tfWeak]);
  tyType.BasicSize := 920;
  tyType.ItemSize := 40;
  tyType.FTyp := tyType;
  Inc(tyType.FRefs);
  tyObject := RawType('object', TVmObj, [tfBase]);
  { object objects have no GC header }
  tyObject.Flags := tyObject.Flags - [tfGC];
  tyDict := RawType('dict', TVmDict, [tfBase, tfMapping]);
  tyDict.BasicSize := 48;
  tyStr := RawType('str', TVmStr, [tfBase, tfItems]);
  tyStr.BasicSize := 64;
  tyStr.Flags := tyStr.Flags - [tfGC];
  tyBytes := RawType('bytes', TVmBytes, [tfBase, tfItems]);
  tyBytes.BasicSize := 33;
  tyBytes.ItemSize := 1;
  tyBytes.Flags := tyBytes.Flags - [tfGC];
  tyInt := RawType('int', TVmInt, [tfBase, tfItems]);
  tyInt.BasicSize := 24;
  tyInt.ItemSize := 4;
  tyInt.Flags := tyInt.Flags - [tfGC];
  tyBool := RawType('bool', TVmInt, []);
  tyBool.BasicSize := 24;
  tyBool.ItemSize := 4;
  tyBool.Flags := tyBool.Flags - [tfGC];
  tyFloat := RawType('float', TVmFloat, [tfBase]);
  tyFloat.BasicSize := 24;
  tyFloat.Flags := tyFloat.Flags - [tfGC];
  tyTuple := RawType('tuple', TVmTuple, [tfBase, tfItems, tfSequence]);
  tyTuple.BasicSize := 24;
  tyTuple.ItemSize := 8;
  tyList := RawType('list', TVmList, [tfBase, tfSequence]);
  tyList.BasicSize := 40;
  tyNone := RawType('NoneType', TVmObj, []);
  tyNone.Flags := tyNone.Flags - [tfGC];
  tyNotImpl := RawType('NotImplementedType', TVmObj, []);
  tyNotImpl.Flags := tyNotImpl.Flags - [tfGC];
  tyEllipsis := RawType('ellipsis', TVmObj, []);
  tyEllipsis.Flags := tyEllipsis.Flags - [tfGC];
  tyNative := RawType('builtin_function_or_method', TVmNative, [tfWeak]);
  tyNative.BasicSize := 56;
  tyMethodDescr := RawType('method_descriptor', TVmNative, [tfMethodDescr]);
  tyMethodDescr.BasicSize := 56;
  tyClassMethodDescr := RawType('classmethod_descriptor', TVmNative, []);
  tyClassMethodDescr.BasicSize := 56;
  tyWrapperDescr := RawType('wrapper_descriptor', TVmNative,
    [tfMethodDescr]);
  tyWrapperDescr.BasicSize := 56;
  tyMethodWrapper := RawType('method-wrapper', TVmNative, []);
  tyMethodWrapper.BasicSize := 32;
  tyGetSet := RawType('getset_descriptor', TVmGetSet, []);
  tyGetSet.BasicSize := 48;
  tyMember := RawType('member_descriptor', TVmGetSet, []);
  tyMember.BasicSize := 48;
  tyWeakRef := RawType('weakref.ReferenceType', TVmWeak, [tfBase]);
  tyWeakRef.BasicSize := 64;
  tyCell := RawType('cell', TVmCell, []);
  tyCell.BasicSize := 24;
  Interned := TVmDict.Create(tyDict);
  Interned.FRefs := 1 shl 30;
  for I := 0 to 127 do
  begin
    O := TVmStr.Create(tyStr);
    O.S := Chr(I);
    O.FInterned := True;
    Latin[I] := O;
  end;
  O := TVmStr.Create(tyStr);
  EmptyStr := O;
  O.FInterned := True;
  Interned.Put(O, O);
  for P := Low(TSpecial) to High(TSpecial) do
    Sp[P] := Intern(SpecialNames[P]);
  for I := -5 to 256 do
  begin
    N := TVmInt.Create(tyInt);
    N.V := I;
    SmallInts[I] := N;
  end;
  N := TVmInt.Create(tyBool);
  N.FRefs := 1 shl 30;
  FalseO := N;
  N := TVmInt.Create(tyBool);
  N.V := 1;
  N.FRefs := 1 shl 30;
  TrueO := N;
  NoneO := TVmObj.Create(tyNone);
  NoneO.FRefs := 1 shl 30;
  NotImplO := TVmObj.Create(tyNotImpl);
  NotImplO.FRefs := 1 shl 30;
  EllipsisO := TVmObj.Create(tyEllipsis);
  EllipsisO.FRefs := 1 shl 30;
  EmptyTuple := TVmTuple.Create(tyTuple);
  EmptyBytes := NewBytes('');
  Finish(tyObject);
  Finish(tyType);
  Finish(tyDict);
  Finish(tyStr);
  Finish(tyBytes);
  Finish(tyInt);
  Finish(tyBool);
  tyBool.Base := tyInt;
  Finish(tyFloat);
  Finish(tyTuple);
  Finish(tyList);
  Finish(tyNone);
  Finish(tyNotImpl);
  Finish(tyEllipsis);
  Finish(tyNative);
  Finish(tyMethodDescr);
  Finish(tyClassMethodDescr);
  Finish(tyWrapperDescr);
  Finish(tyMethodWrapper);
  Finish(tyGetSet);
  Finish(tyMember);
  Finish(tyWeakRef);
  Finish(tyCell);
  { the slots that the machinery of this unit gives }
  tyObject.S[sGetAttr] := @GenericGetAttr;
  tyObject.S[sSetAttr] := @GenericSetAttr;
  tyType.S[sGetAttr] := @TypeGetAttr;
  tyType.S[sSetAttr] := @TypeSetAttr;
  tyType.S[sNew] := @TypeNew;
  tyNative.S[sCall] := @NativeCall;
  tyMethodDescr.S[sCall] := @MethodDescrCall;
  tyMethodDescr.S[sGet] := @MethodDescrGet;
  tyClassMethodDescr.S[sCall] := @ClassMethodDescrCall;
  tyClassMethodDescr.S[sGet] := @ClassMethodDescrGet;
  tyWrapperDescr.S[sCall] := @WrapperDescrCall;
  tyWrapperDescr.S[sGet] := @WrapperDescrGet;
  tyMethodWrapper.S[sCall] := @MethodWrapperCall;
  tyGetSet.S[sGet] := @GetSetGet;
  tyGetSet.S[sSet] := @GetSetSet;
  tyMember.S[sGet] := @GetSetGet;
  tyMember.S[sSet] := @GetSetSet;
end;

end.
