unit VmModSys;

{ VmModSys - the modules that CPython has in C: sys, _abc, _weakref, atexit,
  gc, errno, _thread, _typing, _signal and time, and the struct sequence
  helper that their named tuples are made with.

  A translation of Python/sysmodule.c, Modules/_abc.c, Modules/_weakref.c,
  Modules/atexitmodule.c, Modules/gcmodule.c, Modules/errnomodule.c,
  Modules/_threadmodule.c, Modules/_typingmodule.c, Modules/signalmodule.c,
  Modules/timemodule.c, Objects/structseq.c and the struct sequence
  descriptions in Objects/floatobject.c, Objects/longobject.c and
  Python/thread.c of CPython v3.12.13, as far as a program can see them.

  Adaptations:
  - The struct sequence types are static types of the machine. CPython makes
    time.struct_time, _thread._ExceptHookArgs and signal.struct_siginfo heap
    types; here __flags__ lacks the HEAPTYPE bit and __module__ is derived
    from the dotted name instead of standing in the dict of the type.
  - Sizes (__sizeof__, sys.getsizeof) follow the CPython layout as far
    as a program can see it: __sizeof__ is tp_basicsize plus ob_size
    times tp_itemsize (ObjectSizeof of VmTypes) or the own method of
    the container types, and sys.getsizeof adds the preheader of
    _PyType_PreHeaderSize, 16 bytes for the GC header of a type with
    Py_TPFLAGS_HAVE_GC and 16 more for the managed dict or weakref of
    Py_TPFLAGS_PREHEADER. The size of a heap type object itself, with
    its cached keys, is not the CPython layout and keeps the
    convention of the machine.
  - sys.version, sys._git, sys.executable, sys.prefix, sys.path, sys.argv
    and the other path attributes are fixed values of this implementation.
  - There is one thread. _thread.start_new_thread raises RuntimeError
    "can't start new thread" after its checks and its audit event, a
    blocking acquire of a held lock raises RuntimeError "blocking acquire
    of a held lock would wait forever" instead of waiting forever, and
    get_native_id is get_ident. _thread._local keeps one dict per object,
    in FDict, instead of the localdummy machinery, which only serves
    several threads; the arguments of the construction are kept, as
    local_new keeps them, but never used again. _thread._set_sentinel
    returns a lock, but nothing releases it, since no thread state is
    deleted. _thread._excepthook prints the exception with
    VmExc.ExceptionText, as sys.excepthook does.
  - The eval loop calls the trace and profile functions as legacy_tracing.c
    does: call, line, return, exception, opcode, c_call and c_return events,
    with frame.f_trace, f_trace_lines, f_trace_opcodes and f_lineno. The
    current frame is not traced after settrace; opcode events need a frame
    with f_trace_opcodes set before settrace is called.
  - Signals are not delivered by the operating system. _signal keeps the
    table of handlers; raise_signal, interrupt_main and pthread_kill call a
    Python handler synchronously, and the default action of a signal is not
    performed. alarm, pause, setitimer, getitimer, siginterrupt, sigwait,
    sigwaitinfo, sigtimedwait, set_wakeup_fd, pidfd_send_signal and
    struct_siginfo are not provided: most of them exist on darwin, but
    they would deliver or wait for signals that this machine does not
    deliver.
  - time is built over TimeX. get_clock_info takes the implementation
    names and the resolutions from TimeX, which on darwin calls the
    monotonic and the perf_counter clock 'mach_absolute_time()', as
    CPython does.
    strptime is TimeX.StrPTime, the port of Lib/_strptime.py, instead of
    an import of the Python module _strptime; the argument checks of
    _strptime_time are made in the wrapper. sleep waits through
    TimeX.PySleep. clock_settime and clock_settime_ns call the operating
    system and fail as it does, for example with PermissionError.
  - gc.get_objects ignores a generation argument, because the collector of
    VmCore does not expose its generation lists. gc.freeze and gc.unfreeze
    do nothing and gc.get_freeze_count returns 0 (there is no permanent
    generation). gc.get_stats counts only the collections that run through
    gc.collect, and the list gc.callbacks is never called.
  - sys.getallocatedblocks returns 0 and sys.getunicodeinternedsize
    returns 0: there is no pymalloc and VmCore does not count its interned
    strings. sys._clear_type_cache does nothing: the lookup cache of
    VmCore is guarded by the versions of the types.
  - sys.monitoring is not provided (monitoring.c is not translated).
  - _typing exports the types that the unit translating typevarobject.c
    puts into tyTypeVar and the other variables of this unit; they are nil
    until then, and the attributes are then missing from the module.
  - The destroy callbacks of the _abc registries and caches hold their
    set directly instead of through a weakref to it, because the sets of
    this machine cannot be weak referenced; the cycle that this makes is
    collected with the ABC that owns the set.
  - sys.stdin, sys.stdout and sys.stderr come through the hook
    StdStreamHook until _io exists; without it they are None.
  - sys.activate_stack_trampoline always raises ValueError 'perf trampoline
    not available', as CPython does on a platform without the perf
    trampoline; deactivate_stack_trampoline does nothing and
    is_stack_trampoline_active returns False.
  - sys.excepthook prints the exception with the traceback that the
    exception itself carries; the traceback argument is accepted and not
    used. sys.unraisablehook prints an exception value with
    VmExc.ExceptionText, which contains the traceback that the exception
    carries, instead of the exc_traceback field. An error that nothing
    catches goes through the hook of VmEval, not through
    sys.unraisablehook. sys.displayhook has no fallback for a repr that
    the stream cannot encode, and sys._debugmallocstats does nothing.
  - The docstrings of the module functions are not set, as in the modules
    of VmEval; the docstrings of the types and of the modules are.
  - errno has one table per system (Windows, Linux, Darwin), with the
    names and values that errnomodule.c gives there. On Windows the
    socket names carry their WSA codes, as the #undefs of the C file
    make them, and the WSA names of winsock2.h are there too. The
    truncated WSA names of the 16-bit SDK (WSASY, WSATR, WSAHOS, WSAN,
    WSADESCRIPTIO, WSAGETSELECTERRO, WSAGETSELECTEVEN, WSAGETASYNCERRO,
    WSAMAKESELECTREPL, WSAGETASYNCBUFLE, WSAMAKEASYNCREPL) are not
    defined by current winsock2.h and are left out.
  - _signal keeps one table of the constants of signal_add_constants
    per system, with the numbers of that system (NSIG is 32 on darwin,
    65 on Linux and 64 on Windows). The texts of strsignal are those
    of darwin on every system. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, VmCore;

type
  { a field of a struct sequence: the name and the doc; Name is '' for an
    unnamed field (PyStructSequence_UnnamedField) }
  TSeqField = record
    Name, Doc: string;
  end;
  TSeqFields = array of TSeqField;

  { a struct sequence: a tuple whose fields have names. The first NSeq
    fields of the type are the tuple items, the rest are hidden and are
    reachable by name only }
  TVmStructSeq = class(TVmTuple)
  public
    { the fields beyond the visible ones }
    Hidden: TRefs;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

var
  { the member descriptor of a struct sequence field }
  tySeqField: TVmType;
  { the struct sequence types, made once by InitModSys }
  tyVersionInfo, tyFlags, tyHashInfo, tyFloatInfo, tyIntInfo, tyThreadInfo,
    tyAsyncGenHooks, tyStructTime, tyExceptHookArgs, tyUnraisableArgs: TVmType;
  { the types of _abc and _thread }
  tyAbcData, tyLock, tyRLock, tyLocal: TVmType;
  { the types of _typing; the unit that translates typevarobject.c fills
    them, nil until then }
  tyTypeVar, tyTypeVarTuple, tyParamSpec, tyParamSpecArgs, tyParamSpecKwargs,
    tyGeneric, tyTypeAliasType: TVmType;
  { gives sys.stdin (0), sys.stdout (1) and sys.stderr (2) until _io
    exists; nil: the attributes are None }
  StdStreamHook: function(N: Integer): TRef = nil;

{ a struct sequence type. Name is dotted ('sys.version_info'), NSeq fields
  are visible tuple items and the rest are hidden; DisallowNew: the type
  cannot be called (Py_TPFLAGS_DISALLOW_INSTANTIATION) }
function MakeSeqType(const Name, Doc: string; const Fields: TSeqFields;
  NSeq: Integer; DisallowNew: Boolean): TVmType;
{ a struct sequence of T. Values has one entry per field, or only the
  visible ones, which leaves the hidden fields None }
function NewSeq(T: TVmType; const Values: array of TRef): TRef;

function MakeSys: TRef;
function MakeAbc: TRef;
function MakeWeakref: TRef;
function MakeAtexit: TRef;
function MakeGc: TRef;
function MakeErrno: TRef;
function MakeThread: TRef;
function MakeTyping: TRef;
function MakeSignal: TRef;
function MakeTime: TRef;
{ atexit._run_exitfuncs, which Py_FinalizeEx calls through
  _PyAtExit_Call: run the registered exit functions and clear them }
procedure RunExitFuncs;
{ registers all the modules with VmEval.RegisterModule }
procedure Register;
{ makes the types of the modules, once }
procedure InitModSys;

implementation

uses
  Math, BigNum, VmTypes, VmSeq, VmExc, VmFunc, VmEval, VmNum, TimeX,
  PyErrors;

{ ---- small helpers ---- }

{ no arguments, for the calls that need a TArgs }
const
  NoArgs: TArgs = (P: nil; N: 0; Kw: nil);

{ the count messages of PyArg_ParseTuple and of the clinic parser:
  'Fn() takes at least/at most/exactly N argument(s) (M given)' }
procedure ArgCount(const Fn: string; N, Min, Max: Integer);
var
  W: string;
begin
  if N < Min then
  begin
    if Min = Max then
      W := 'exactly'
    else
      W := 'at least';
    raise VmCore.TypeErr(Format('%s() takes %s %d argument%s (%d given)',
      [Fn, W, Min, VmCore.Plural(Min), N]));
  end;
  if (Max >= 0) and (N > Max) then
  begin
    if Min = Max then
      W := 'exactly'
    else
      W := 'at most';
    raise VmCore.TypeErr(Format('%s() takes %s %d argument%s (%d given)',
      [Fn, W, Max, VmCore.Plural(Max), N]));
  end;
end;

{ an int argument, as the clinic converter and PyArg_ParseTuple give it }
function ArgInt(O: TVmObj): Int64;
begin
  Result := VmCore.IndexInt(O);
end;

{ a double argument, as the clinic converter gives it }
function ArgDouble(O: TVmObj): Double;
begin
  Result := VmCore.FloatVal(O);
end;

{ ---- struct sequences ---- }

type
  { the description of a struct sequence type, as PyStructSequence_Desc }
  PSeqInfo = ^TSeqInfo;
  TSeqInfo = record
    Typ: TVmType;
    Fields: TSeqFields;
    { the named fields only, as tp_members }
    Members: TSeqFields;
    NSeq, NFields, NUnnamed: Integer;
  end;

const
  MaxSeqInfos = 64;

var
  SeqInfos: array[0..MaxSeqInfos - 1] of TSeqInfo;
  SeqInfoCount: Integer = 0;

function SeqInfoOf(T: TVmType): PSeqInfo;
var
  I: Integer;
begin
  while T <> nil do
  begin
    for I := 0 to SeqInfoCount - 1 do
      if SeqInfos[I].Typ = T then
        Exit(@SeqInfos[I]);
    T := T.Base;
  end;
  Result := nil;
end;

{ the name that tp_members[i - n_unnamed] has for the field i }
function MemberName(Info: PSeqInfo; I: Integer): string;
var
  K: Integer;
begin
  K := I - Info^.NUnnamed;
  if (K >= 0) and (K < Length(Info^.Members)) then
    Result := Info^.Members[K].Name
  else
    Result := '';
end;

procedure TVmStructSeq.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  for I := 0 to High(Hidden) do
    VmCore.PyVisit(V, Hidden[I]);
end;

procedure TVmStructSeq.ClearRefs;
var
  I: Integer;
begin
  inherited ClearRefs;
  for I := 0 to High(Hidden) do
    Hidden[I] := nil;
end;

{ the __get__ of a field: the item of the tuple or of Hidden }
function SeqFieldGet(D, O, T: TVmObj): TRef;
var
  G: TVmGetSet;
  Info: PSeqInfo;
begin
  if O = nil then
    Exit(D);
  G := TVmGetSet(D);
  if not O.Typ.IsSub(G.Owner) then
    raise VmCore.TypeErr('descriptor ''' + G.Name + ''' for ''' +
      G.Owner.Name + ''' objects doesn''t apply to a ''' + O.Typ.Name +
      ''' object');
  Info := SeqInfoOf(G.Owner);
  if G.Index < Info^.NSeq then
    Result := TVmTuple(O).A[G.Index]
  else
    Result := TVmStructSeq(O).Hidden[G.Index - Info^.NSeq];
  if Result = nil then
    raise VmCore.NoAttr(O, VmCore.Intern(G.Name));
end;

{ the fields are read only, as the READONLY members of structseq.c }
procedure SeqFieldSet(D, O, V: TVmObj);
var
  G: TVmGetSet;
begin
  G := TVmGetSet(D);
  if not O.Typ.IsSub(G.Owner) then
    raise VmCore.TypeErr('descriptor ''' + G.Name + ''' for ''' +
      G.Owner.Name + ''' objects doesn''t apply to a ''' + O.Typ.Name +
      ''' object');
  raise VmCore.ErrOf(VmCore.exAttributeError, 'readonly attribute');
end;

{ the __doc__ of a field descriptor: the doc of the field }
function SeqFieldDocGet(S: TVmObj): TRef;
begin
  if TVmGetSet(S).Doc = '' then
    Result := VmCore.NoneO
  else
    Result := VmCore.NewStr(TVmGetSet(S).Doc);
end;

{ structseq_new }
function SeqNew(T: TVmType; const A: TArgs): TRef;
var
  P: TObjs;
  Info: PSeqInfo;
  Values: TRefs;
  Dict, V: TVmObj;
  O: TVmStructSeq;
  I, Len: Integer;
  Nm: string;
begin
  Info := SeqInfoOf(T);
  if Info = nil then
    raise VmCore.SystemErr('not a struct sequence type');
  P := VmCore.ParseKw('structseq', A, ['sequence', 'dict'], 1);
  { PySequence_Fast(arg, "constructor requires a sequence") }
  Values := VmCore.ToRefsMsg(P[0], 'constructor requires a sequence');
  Dict := P[1];
  if (Dict <> nil) and not VmCore.IsDict(Dict) then
    raise VmCore.TypeErr(T.Name + '() takes a dict as second arg, if any');
  Len := Length(Values);
  if Info^.NSeq <> Info^.NFields then
  begin
    if Len < Info^.NSeq then
      raise VmCore.TypeErr(Format('%s() takes an at least %d-sequence ' +
        '(%d-sequence given)', [T.Name, Info^.NSeq, Len]));
    if Len > Info^.NFields then
      raise VmCore.TypeErr(Format('%s() takes an at most %d-sequence ' +
        '(%d-sequence given)', [T.Name, Info^.NFields, Len]));
  end
  else if Len <> Info^.NSeq then
    raise VmCore.TypeErr(Format('%s() takes a %d-sequence (%d-sequence ' +
      'given)', [T.Name, Info^.NSeq, Len]));
  O := TVmStructSeq.Create(T);
  Result := O;
  SetLength(O.A, Info^.NSeq);
  SetLength(O.Hidden, Info^.NFields - Info^.NSeq);
  for I := 0 to Len - 1 do
    if I < Info^.NSeq then
      O.A[I] := Values[I]
    else
      O.Hidden[I - Info^.NSeq] := Values[I];
  for I := Len to Info^.NFields - 1 do
  begin
    V := VmCore.NoneO;
    if Dict <> nil then
    begin
      Nm := MemberName(Info, I);
      if Nm <> '' then
      begin
        V := TVmDict(Dict).GetS(Nm);
        if V = nil then
          V := VmCore.NoneO;
      end;
    end;
    O.Hidden[I - Info^.NSeq] := V;
  end;
  O.Track;
end;

{ structseq_repr }
function SeqRepr(S: TVmObj): TRef;
var
  Info: PSeqInfo;
  R: TRef;
  Text: string;
  I: Integer;
begin
  Info := SeqInfoOf(S.Typ);
  Text := S.Typ.Name + '(';
  for I := 0 to Info^.NSeq - 1 do
  begin
    if I > 0 then
      Text := Text + ', ';
    if I >= Length(Info^.Members) then
      raise VmCore.SystemErr(Format('In structseq_repr(), member %d name ' +
        'is NULL for type %s', [I, S.Typ.Name]));
    Text := Text + Info^.Members[I].Name + '=';
    R := VmCore.Repr(VmCore.Ob(TVmTuple(S).A[I]));
    Text := Text + VmCore.SRef(R);
  end;
  Result := VmCore.NewStr(Text + ')');
end;

{ structseq_reduce: (type, (visible items, dict of the hidden fields)) }
function SeqReduce(S: TVmObj; const A: TArgs): TRef;
var
  Info: PSeqInfo;
  Values: TRefs;
  Tup, Dict, Inner: TRef;
  I: Integer;
begin
  Info := SeqInfoOf(S.Typ);
  SetLength(Values, Info^.NSeq);
  for I := 0 to Info^.NSeq - 1 do
    Values[I] := TVmTuple(S).A[I];
  Tup := VmCore.NewTuple(Values);
  Dict := VmCore.NewDict;
  for I := Info^.NSeq to Info^.NFields - 1 do
    VmCore.DictOf(Dict).PutS(MemberName(Info, I),
      VmCore.Ob(TVmStructSeq(S).Hidden[I - Info^.NSeq]));
  Inner := VmCore.Tuple2(VmCore.Ob(Tup), VmCore.Ob(Dict));
  Result := VmCore.Tuple2(S.Typ, VmCore.Ob(Inner));
end;

function MakeSeqType(const Name, Doc: string; const Fields: TSeqFields;
  NSeq: Integer; DisallowNew: Boolean): TVmType;
var
  T: TVmType;
  D: TVmGetSet;
  Match: TRefs;
  I, U: Integer;
begin
  T := VmCore.NewStatic(Name, VmCore.tyTuple, TVmStructSeq,
    [tfItems, tfSequence]);
  { tp_basicsize and tp_itemsize of structseq.c: sizeof
    (PyStructSequence) plus the fields that are not in the sequence,
    and a pointer per sequence item }
  T.BasicSize := 32 + 8 * (Length(Fields) - NSeq - 1);
  T.ItemSize := 8;
  T.Doc := Doc;
  T.S[sNew] := @SeqNew;
  T.S[sRepr] := @SeqRepr;
  VmCore.AddMethod(T, '__reduce__', @SeqReduce, mkNoArgs);
  U := 0;
  SetLength(Match, 0);
  for I := 0 to High(Fields) do
    if Fields[I].Name = '' then
      Inc(U)
    else if I < NSeq then
    begin
      SetLength(Match, Length(Match) + 1);
      Match[High(Match)] := VmCore.NewStr(Fields[I].Name);
    end;
  for I := 0 to High(Fields) do
    if Fields[I].Name <> '' then
    begin
      D := TVmGetSet.Create(tySeqField);
      D.Name := Fields[I].Name;
      D.Owner := T;
      D.Index := I;
      D.Doc := Fields[I].Doc;
      T.Dict.PutS(Fields[I].Name, D);
    end;
  VmCore.ReadyType(T);
  if DisallowNew then
  begin
    T.S[sNew] := nil;
    { drop the __new__ that ReadyType put into the dict: the one of the
      base stays visible, and its slot wrapper gives the 'not safe'
      error, as in CPython }
    T.Dict.DelS('__new__');
  end;
  { the keys that structseq.c puts into the dict of the type }
  T.Dict.PutS('n_sequence_fields', VmCore.Ob(VmCore.NewInt(NSeq)));
  T.Dict.PutS('n_fields', VmCore.Ob(VmCore.NewInt(Length(Fields))));
  T.Dict.PutS('n_unnamed_fields', VmCore.Ob(VmCore.NewInt(U)));
  T.Dict.PutS('__match_args__', VmCore.Ob(VmCore.NewTuple(Match)));
  { the description for the constructor, the repr and the reduce }
  if SeqInfoCount >= MaxSeqInfos then
    raise VmCore.SystemErr('too many struct sequence types');
  SeqInfos[SeqInfoCount].Typ := T;
  SeqInfos[SeqInfoCount].Fields := Fields;
  SetLength(SeqInfos[SeqInfoCount].Members, 0);
  for I := 0 to High(Fields) do
    if Fields[I].Name <> '' then
    begin
      SetLength(SeqInfos[SeqInfoCount].Members,
        Length(SeqInfos[SeqInfoCount].Members) + 1);
      SeqInfos[SeqInfoCount].Members[High(SeqInfos[SeqInfoCount].Members)] :=
        Fields[I];
    end;
  SeqInfos[SeqInfoCount].NSeq := NSeq;
  SeqInfos[SeqInfoCount].NFields := Length(Fields);
  SeqInfos[SeqInfoCount].NUnnamed := U;
  Inc(SeqInfoCount);
  Result := T;
end;

function NewSeq(T: TVmType; const Values: array of TRef): TRef;
var
  Info: PSeqInfo;
  O: TVmStructSeq;
  I: Integer;
begin
  Info := SeqInfoOf(T);
  if Info = nil then
    raise VmCore.SystemErr('not a struct sequence type');
  O := TVmStructSeq.Create(T);
  Result := O;
  SetLength(O.A, Info^.NSeq);
  SetLength(O.Hidden, Info^.NFields - Info^.NSeq);
  for I := 0 to Info^.NSeq - 1 do
    if I < Length(Values) then
      O.A[I] := Values[I]
    else
      O.A[I] := VmCore.NoneO;
  for I := Info^.NSeq to Info^.NFields - 1 do
    if I < Length(Values) then
      O.Hidden[I - Info^.NSeq] := Values[I]
    else
      O.Hidden[I - Info^.NSeq] := VmCore.NoneO;
  O.Track;
end;

{ the __new__ of _abc._abc_data, made below with the module }
function AbcDataNew(T: TVmType; const A: TArgs): TRef; forward;

type
  { _abc_data of _abc.c: the internal state that an ABC keeps in its
    _abc_impl attribute }
  TVmAbcData = class(TVmObj)
  public
    { the registry and the two caches, sets of weak references, or nil }
    Registry, Cache, NegCache: TRef;
    { the invalidation counter at which the negative cache was cleared }
    NegVersion: QWord;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

{ the types of _thread, made in InitModSys; their routines are below,
  with the module }
function LockRepr(S: TVmObj): TRef; forward;
function RLockRepr(S: TVmObj): TRef; forward;
function RLockNew(T: TVmType; const A: TArgs): TRef; forward;
function LocalNew(T: TVmType; const A: TArgs): TRef; forward;
function LocalGetAttr(O, Name: TVmObj): TRef; forward;
procedure LocalSetAttr(O, Name, V: TVmObj); forward;
function LockAcquire(S: TVmObj; const A: TArgs): TRef; forward;
function LockRelease(S: TVmObj; const A: TArgs): TRef; forward;
function LockReleaseLock(S: TVmObj; const A: TArgs): TRef; forward;
function LockLocked(S: TVmObj; const A: TArgs): TRef; forward;
function LockLockedLock(S: TVmObj; const A: TArgs): TRef; forward;
function LockExit(S: TVmObj; const A: TArgs): TRef; forward;
function LockAtFork(S: TVmObj; const A: TArgs): TRef; forward;
function RLockAcquire(S: TVmObj; const A: TArgs): TRef; forward;
function RLockRelease(S: TVmObj; const A: TArgs): TRef; forward;
function RLockExit(S: TVmObj; const A: TArgs): TRef; forward;
function RLockIsOwned(S: TVmObj; const A: TArgs): TRef; forward;
function RLockAcquireRestore(S: TVmObj; const A: TArgs): TRef; forward;
function RLockReleaseSave(S: TVmObj; const A: TArgs): TRef; forward;
function RLockRecursionCount(S: TVmObj; const A: TArgs): TRef; forward;
function RLockAtFork(S: TVmObj; const A: TArgs): TRef; forward;
function DefaultIntHandlerFn(S: TVmObj; const A: TArgs): TRef; forward;

{ the routines of _signal, made below with the module }
function SignalSignal(S: TVmObj; const A: TArgs): TRef; forward;
function SignalGetsignal(S: TVmObj; const A: TArgs): TRef; forward;
function SignalStrsignal(S: TVmObj; const A: TArgs): TRef; forward;
function SignalRaiseSignal(S: TVmObj; const A: TArgs): TRef; forward;
function SignalPthreadKill(S: TVmObj; const A: TArgs): TRef; forward;
function SignalPthreadSigmask(S: TVmObj; const A: TArgs): TRef; forward;
function SignalSigpending(S: TVmObj; const A: TArgs): TRef; forward;
function SignalValidSignals(S: TVmObj; const A: TArgs): TRef; forward;

type
  { _thread.lock }
  TVmLock = class(TVmObj)
  public
    Locked: Boolean;
  end;
  { _thread.RLock; Held is the underlying lock, which _acquire_restore
    can hold even when Count is 0 }
  TVmRLock = class(TVmObj)
  public
    Owner, Count: QWord;
    Held: Boolean;
  end;
  { _thread._local: one dict per object, which serves the only thread;
    FDict is that dict }
  TVmLocal = class(TVmObj)
  public
    { the arguments of the construction, which local_new keeps }
    Args, Kw: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

const
  { NSIG of the system: 32 on darwin, 65 on Linux, and the reasonable
    default of 64 that pycore_signal.h gives on Windows }
{$IFDEF WINDOWS}
  NSIG = 64;
{$ELSE}
{$IFDEF LINUX}
  NSIG = 65;
{$ELSE}
  NSIG = 32;
{$ENDIF}
{$ENDIF}
  { the numbers of the signals that InitModSys installs a handler for;
    0 is a signal that the system does not have. SIGINT, SIGPIPE and
    SIGXFSZ are 2, 13 and 25 on darwin and on Linux alike }
{$IFDEF WINDOWS}
  SigIntNo = 2;
  SigPipeNo = 0;
  SigXfszNo = 0;
{$ELSE}
  SigIntNo = 2;
  SigPipeNo = 13;
  SigXfszNo = 25;
{$ENDIF}
  { the docstring of _thread.lock, from _threadmodule.c }
  LockDoc = 'A lock object is a synchronization primitive.  To create a ' +
    'lock,'#10 +
    'call threading.Lock().  Methods are:'#10#10 +
    'acquire() -- lock the lock, possibly blocking until it can be ' +
    'obtained'#10 +
    'release() -- unlock of the lock'#10 +
    'locked() -- test whether the lock is currently locked'#10#10 +
    'A lock is not owned by the thread that locked it; another thread ' +
    'may'#10 +
    'unlock it.  A thread attempting to lock a lock that it has already ' +
    'locked'#10 +
    'will block until another thread unlocks it.  Deadlocks may ensue.';
  { the docstring of the _thread module }
  ThreadDoc = 'This module provides primitive operations to write ' +
    'multi-threaded programs.'#10 +
    'The ''threading'' module provides a more convenient interface.';

var
  { the handlers of the signals, shared with _signal; nil is SIG_DFL and
    the integer 1 is SIG_IGN }
  SignalHandlers: array[1..NSIG - 1] of TRef;
  { signal.default_int_handler, the handler of SIGINT at startup }
  DefaultIntHandler: TRef;
  { SIG_DFL and SIG_IGN as objects, and signal.itimer_error }
  SigDfl, SigIgn: TRef;
  tyItimerError: TVmType;
  { the blocked and the pending signals of the one thread }
  SigBlocked, SigPending: array[1..NSIG - 1] of Boolean;

{ ---- the types of the modules ---- }

{ the hooks of the sys module, defined below with the module }
function SysAttrOf(const Name: string): TRef; forward;
function GetAsyncFinal: TRef; forward;
function GetAsyncFirst: TRef; forward;

var
  Initialized: Boolean = False;

procedure InitModSys;
var
  F: TSeqFields;
begin
  if Initialized then
    Exit;
  Initialized := True;
  { the member descriptor of the fields of a struct sequence }
  tySeqField := VmCore.NewStatic('member_descriptor', VmCore.tyMember,
    TVmGetSet, []);
  tySeqField.BasicSize := 48;
  tySeqField.S[sGet] := @SeqFieldGet;
  tySeqField.S[sSet] := @SeqFieldSet;
  { ReadyType would put None into __doc__; the getset gives the doc of the
    field, as the getset of member_descriptor does in CPython }
  VmCore.AddGet(tySeqField, '__doc__', @SeqFieldDocGet);
  VmCore.ReadyType(tySeqField);
  { sys.version_info }
  SetLength(F, 5);
  F[0].Name := 'major'; F[0].Doc := 'Major release number';
  F[1].Name := 'minor'; F[1].Doc := 'Minor release number';
  F[2].Name := 'micro'; F[2].Doc := 'Patch release number';
  F[3].Name := 'releaselevel';
  F[3].Doc := '''alpha'', ''beta'', ''candidate'', or ''final''';
  F[4].Name := 'serial'; F[4].Doc := 'Serial release number';
  tyVersionInfo := MakeSeqType('sys.version_info',
    'sys.version_info'#10#10'Version information as a named tuple.',
    F, 5, True);
  { sys.flags }
  SetLength(F, 18);
  F[0].Name := 'debug'; F[0].Doc := '-d';
  F[1].Name := 'inspect'; F[1].Doc := '-i';
  F[2].Name := 'interactive'; F[2].Doc := '-i';
  F[3].Name := 'optimize'; F[3].Doc := '-O or -OO';
  F[4].Name := 'dont_write_bytecode'; F[4].Doc := '-B';
  F[5].Name := 'no_user_site'; F[5].Doc := '-s';
  F[6].Name := 'no_site'; F[6].Doc := '-S';
  F[7].Name := 'ignore_environment'; F[7].Doc := '-E';
  F[8].Name := 'verbose'; F[8].Doc := '-v';
  F[9].Name := 'bytes_warning'; F[9].Doc := '-b';
  F[10].Name := 'quiet'; F[10].Doc := '-q';
  F[11].Name := 'hash_randomization'; F[11].Doc := '-R';
  F[12].Name := 'isolated'; F[12].Doc := '-I';
  F[13].Name := 'dev_mode'; F[13].Doc := '-X dev';
  F[14].Name := 'utf8_mode'; F[14].Doc := '-X utf8';
  F[15].Name := 'warn_default_encoding';
  F[15].Doc := '-X warn_default_encoding';
  F[16].Name := 'safe_path'; F[16].Doc := '-P';
  F[17].Name := 'int_max_str_digits'; F[17].Doc := '-X int_max_str_digits';
  tyFlags := MakeSeqType('sys.flags',
    'sys.flags'#10#10'Flags provided through command line arguments or ' +
    'environment vars.', F, 18, True);
  { sys.hash_info }
  SetLength(F, 9);
  F[0].Name := 'width';
  F[0].Doc := 'width of the type used for hashing, in bits';
  F[1].Name := 'modulus';
  F[1].Doc := 'prime number giving the modulus on which the hash ' +
    'function is based';
  F[2].Name := 'inf'; F[2].Doc := 'value to be used for hash of a positive ' +
    'infinity';
  F[3].Name := 'nan'; F[3].Doc := 'value to be used for hash of a nan';
  F[4].Name := 'imag';
  F[4].Doc := 'multiplier used for the imaginary part of a complex number';
  F[5].Name := 'algorithm';
  F[5].Doc := 'name of the algorithm for hashing of str, bytes and ' +
    'memoryviews';
  F[6].Name := 'hash_bits'; F[6].Doc := 'internal output size of hash ' +
    'algorithm';
  F[7].Name := 'seed_bits'; F[7].Doc := 'seed size of hash algorithm';
  F[8].Name := 'cutoff'; F[8].Doc := 'small string optimization cutoff';
  tyHashInfo := MakeSeqType('sys.hash_info',
    'hash_info'#10#10'A named tuple providing parameters used for ' +
    'computing'#10'hashes. The attributes are read only.', F, 9, False);
  { sys.float_info }
  SetLength(F, 11);
  F[0].Name := 'max'; F[0].Doc := 'DBL_MAX -- maximum representable finite ' +
    'float';
  F[1].Name := 'max_exp';
  F[1].Doc := 'DBL_MAX_EXP -- maximum int e such that radix**(e-1) is ' +
    'representable';
  F[2].Name := 'max_10_exp';
  F[2].Doc := 'DBL_MAX_10_EXP -- maximum int e such that 10**e is ' +
    'representable';
  F[3].Name := 'min'; F[3].Doc := 'DBL_MIN -- Minimum positive normalized ' +
    'float';
  F[4].Name := 'min_exp';
  F[4].Doc := 'DBL_MIN_EXP -- minimum int e such that radix**(e-1) is a ' +
    'normalized float';
  F[5].Name := 'min_10_exp';
  F[5].Doc := 'DBL_MIN_10_EXP -- minimum int e such that 10**e is a ' +
    'normalized float';
  F[6].Name := 'dig';
  F[6].Doc := 'DBL_DIG -- maximum number of decimal digits that can be ' +
    'faithfully represented in a float';
  F[7].Name := 'mant_dig'; F[7].Doc := 'DBL_MANT_DIG -- mantissa digits';
  F[8].Name := 'epsilon';
  F[8].Doc := 'DBL_EPSILON -- Difference between 1 and the next ' +
    'representable float';
  F[9].Name := 'radix'; F[9].Doc := 'FLT_RADIX -- radix of exponent';
  F[10].Name := 'rounds';
  F[10].Doc := 'FLT_ROUNDS -- rounding mode used for arithmetic operations';
  tyFloatInfo := MakeSeqType('sys.float_info',
    'sys.float_info'#10#10'A named tuple holding information about the ' +
    'float type. It contains low level'#10'information about the precision ' +
    'and internal representation. Please study'#10'your system''s ' +
    ':file:`float.h` for more information.', F, 11, False);
  { sys.int_info }
  SetLength(F, 4);
  F[0].Name := 'bits_per_digit'; F[0].Doc := 'size of a digit in bits';
  F[1].Name := 'sizeof_digit';
  F[1].Doc := 'size in bytes of the C type used to represent a digit';
  F[2].Name := 'default_max_str_digits';
  F[2].Doc := 'maximum string conversion digits limitation';
  F[3].Name := 'str_digits_check_threshold';
  F[3].Doc := 'minimum positive value for int_max_str_digits';
  tyIntInfo := MakeSeqType('sys.int_info',
    'sys.int_info'#10#10'A named tuple that holds information about ' +
    'Python''s'#10'internal representation of integers.  The attributes ' +
    'are read only.', F, 4, False);
  { sys.thread_info }
  SetLength(F, 3);
  F[0].Name := 'name'; F[0].Doc := 'name of the thread implementation';
  F[1].Name := 'lock'; F[1].Doc := 'name of the lock implementation';
  F[2].Name := 'version'; F[2].Doc := 'name and version of the thread ' +
    'library';
  tyThreadInfo := MakeSeqType('sys.thread_info',
    'sys.thread_info'#10#10'A named tuple holding information about the ' +
    'thread implementation.', F, 3, False);
  { sys.asyncgen_hooks }
  SetLength(F, 2);
  F[0].Name := 'firstiter'; F[0].Doc := 'Hook to intercept first iteration';
  F[1].Name := 'finalizer'; F[1].Doc := 'Hook to intercept finalization';
  tyAsyncGenHooks := MakeSeqType('asyncgen_hooks',
    'asyncgen_hooks'#10#10'A named tuple providing information about ' +
    'asynchronous'#10'generators hooks.  The attributes are read only.',
    F, 2, False);
  { time.struct_time }
  SetLength(F, 11);
  F[0].Name := 'tm_year'; F[0].Doc := 'year, for example, 1993';
  F[1].Name := 'tm_mon'; F[1].Doc := 'month of year, range [1, 12]';
  F[2].Name := 'tm_mday'; F[2].Doc := 'day of month, range [1, 31]';
  F[3].Name := 'tm_hour'; F[3].Doc := 'hours, range [0, 23]';
  F[4].Name := 'tm_min'; F[4].Doc := 'minutes, range [0, 59]';
  F[5].Name := 'tm_sec'; F[5].Doc := 'seconds, range [0, 61])';
  F[6].Name := 'tm_wday';
  F[6].Doc := 'day of week, range [0, 6], Monday is 0';
  F[7].Name := 'tm_yday'; F[7].Doc := 'day of year, range [1, 366]';
  F[8].Name := 'tm_isdst';
  F[8].Doc := '1 if summer time is in effect, 0 if not, and -1 if unknown';
  F[9].Name := 'tm_zone'; F[9].Doc := 'abbreviation of timezone name';
  F[10].Name := 'tm_gmtoff'; F[10].Doc := 'offset from UTC in seconds';
  tyStructTime := MakeSeqType('time.struct_time',
    'The time value as returned by gmtime(), localtime(), and strptime(), ' +
    'and'#10' accepted by asctime(), mktime() and strftime().  May be ' +
    'considered as a'#10' sequence of 9 integers.'#10#10' Note that ' +
    'several fields'' values are not the same as those defined by'#10' the ' +
    'C language standard for struct tm.  For example, the value of the'#10' ' +
    'field tm_year is the actual year, not year - 1900.  See individual'#10' ' +
    'fields'' descriptions for details.', F, 9, False);
  { _thread._ExceptHookArgs }
  SetLength(F, 4);
  F[0].Name := 'exc_type'; F[0].Doc := 'Exception type';
  F[1].Name := 'exc_value'; F[1].Doc := 'Exception value';
  F[2].Name := 'exc_traceback'; F[2].Doc := 'Exception traceback';
  F[3].Name := 'thread'; F[3].Doc := 'Thread';
  tyExceptHookArgs := MakeSeqType('_thread._ExceptHookArgs',
    'ExceptHookArgs'#10#10'Type used to pass arguments to ' +
    'threading.excepthook.', F, 4, False);
  { UnraisableHookArgs, the argument of sys.unraisablehook; it is not an
    attribute of the sys module, as in CPython }
  SetLength(F, 5);
  F[0].Name := 'exc_type'; F[0].Doc := 'Exception type';
  F[1].Name := 'exc_value'; F[1].Doc := 'Exception value';
  F[2].Name := 'exc_traceback'; F[2].Doc := 'Exception traceback';
  F[3].Name := 'err_msg'; F[3].Doc := 'Error message';
  F[4].Name := 'object'; F[4].Doc := 'Object causing the exception';
  tyUnraisableArgs := MakeSeqType('UnraisableHookArgs',
    'UnraisableHookArgs'#10#10'Type used to pass arguments to ' +
    'sys.unraisablehook.', F, 5, False);
  { the hooks that the other units call }
  VmExc.SysAttr := @SysAttrOf;
  VmFunc.AsyncGenFinalizer := @GetAsyncFinal;
  VmFunc.AsyncGenFirstIter := @GetAsyncFirst;
  { _abc._abc_data, the internal state of an ABC; the module does not
    export it, as in CPython }
  tyAbcData := VmCore.NewStatic('_abc._abc_data', VmCore.tyObject,
    TVmAbcData, []);
  tyAbcData.Flags := tyAbcData.Flags - [tfGC];
  tyAbcData.Doc := 'Internal state held by ABC machinery.';
  tyAbcData.S[sNew] := @AbcDataNew;
  VmCore.ReadyType(tyAbcData);
  { _thread.lock: Py_TPFLAGS_DISALLOW_INSTANTIATION, so sNew stays nil
    and the __new__ of object stays visible, as in CPython }
  tyLock := VmCore.NewStatic('_thread.lock', VmCore.tyObject, TVmLock,
    [tfWeak]);
  tyLock.BasicSize := 40;
  tyLock.Doc := LockDoc;
  tyLock.S[sRepr] := @LockRepr;
  VmCore.AddMethod(tyLock, 'acquire', @LockAcquire, mkAny);
  VmCore.AddMethod(tyLock, 'acquire_lock', @LockAcquire, mkAny);
  VmCore.AddMethod(tyLock, 'release', @LockRelease, mkAny);
  VmCore.AddMethod(tyLock, 'release_lock', @LockReleaseLock, mkAny);
  VmCore.AddMethod(tyLock, 'locked', @LockLocked, mkAny);
  VmCore.AddMethod(tyLock, 'locked_lock', @LockLockedLock, mkAny);
  VmCore.AddMethod(tyLock, '__enter__', @LockAcquire, mkAny);
  VmCore.AddMethod(tyLock, '__exit__', @LockExit, mkAny);
  VmCore.AddMethod(tyLock, '_at_fork_reinit', @LockAtFork, mkAny);
  VmCore.ReadyType(tyLock);
  { _thread.RLock }
  tyRLock := VmCore.NewStatic('_thread.RLock', VmCore.tyObject, TVmRLock,
    [tfBase, tfWeak]);
  tyRLock.BasicSize := 48;
  tyRLock.S[sNew] := @RLockNew;
  tyRLock.S[sRepr] := @RLockRepr;
  VmCore.AddMethod(tyRLock, 'acquire', @RLockAcquire, mkAny);
  VmCore.AddMethod(tyRLock, 'release', @RLockRelease, mkAny);
  VmCore.AddMethod(tyRLock, '_is_owned', @RLockIsOwned, mkAny);
  VmCore.AddMethod(tyRLock, '_acquire_restore', @RLockAcquireRestore,
    mkAny);
  VmCore.AddMethod(tyRLock, '_release_save', @RLockReleaseSave, mkAny);
  VmCore.AddMethod(tyRLock, '_recursion_count', @RLockRecursionCount,
    mkAny);
  VmCore.AddMethod(tyRLock, '__enter__', @RLockAcquire, mkAny);
  VmCore.AddMethod(tyRLock, '__exit__', @RLockExit, mkAny);
  VmCore.AddMethod(tyRLock, '_at_fork_reinit', @RLockAtFork, mkAny);
  VmCore.ReadyType(tyRLock);
  { _thread._local }
  tyLocal := VmCore.NewStatic('_thread._local', VmCore.tyObject, TVmLocal,
    [tfBase, tfWeak, tfDict]);
  tyLocal.BasicSize := 64;
  tyLocal.Doc := 'Thread-local data';
  tyLocal.S[sNew] := @LocalNew;
  tyLocal.S[sGetAttr] := @LocalGetAttr;
  tyLocal.S[sSetAttr] := @LocalSetAttr;
  VmCore.ReadyType(tyLocal);
  { the handler of SIGINT at startup, which raises KeyboardInterrupt }
  DefaultIntHandler := VmCore.NewNative('default_int_handler',
    @DefaultIntHandlerFn, mkAny, 0, -1, nil, VmCore.Intern('signal'));
  TVmNative(VmCore.Ob(DefaultIntHandler)).Doc :=
    'The default handler for SIGINT installed by Python.'#10#10 +
    'It raises KeyboardInterrupt.';
  SignalHandlers[SigIntNo] := DefaultIntHandler;
  { what CPython installs at startup: SIGPIPE and SIGXFSZ are ignored,
    where the system has them }
  SigDfl := VmCore.NewInt(0);
  SigIgn := VmCore.NewInt(1);
  if SigPipeNo > 0 then
    SignalHandlers[SigPipeNo] := SigIgn;
  if SigXfszNo > 0 then
    SignalHandlers[SigXfszNo] := SigIgn;
  { signal.itimer_error, the class of the itimer functions }
  tyItimerError := VmCore.NewStatic('signal.itimer_error',
    VmCore.exOSError, TVmExc, [tfBase, tfDict]);
  VmCore.ReadyType(tyItimerError);
end;

{ ---- sys ---- }

const
  { sys.version and sys.hexversion of this machine: it runs the bytecode
    of CPython 3.12.13, whose version stands in VmCore }
  SysVersion = VmCore.PyVersion + ' (PyVm) [FPC 3.2.2]';
  SysHexVersion = VmCore.PyHexVersion;
{$IFDEF WINDOWS}
  SysPlatform = 'win32';
{$ELSE}
  {$IFDEF DARWIN}
  SysPlatform = 'darwin';
  SysMultiarch = 'darwin';
  {$ELSE}
  SysPlatform = 'linux';
  {$IFDEF CPUAARCH64}
  SysMultiarch = 'aarch64-linux-gnu';
  {$ELSE}
  SysMultiarch = 'x86_64-linux-gnu';
  {$ENDIF}
  {$ENDIF}
{$ENDIF}
{$IFDEF ENDIAN_BIG}
  SysByteOrder = 'big';
{$ELSE}
  SysByteOrder = 'little';
{$ENDIF}
  { sys.builtin_module_names, sorted, as _PyImport_GetBuiltinModuleNames
    gives them on this platform; on Windows the os module is nt and
    there is no pwd }
{$IFDEF WINDOWS}
  BuiltinNames: array[0..29] of string = (
    '_abc', '_ast', '_codecs', '_collections', '_functools', '_imp',
    '_io', '_locale', '_operator', '_signal', '_sre', '_stat', '_string',
    '_symtable', '_thread', '_tokenize', '_tracemalloc', '_typing',
    '_warnings', '_weakref', 'atexit', 'builtins', 'errno', 'faulthandler',
    'gc', 'itertools', 'marshal', 'nt', 'sys', 'time');
{$ELSE}
  BuiltinNames: array[0..30] of string = (
    '_abc', '_ast', '_codecs', '_collections', '_functools', '_imp',
    '_io', '_locale', '_operator', '_signal', '_sre', '_stat', '_string',
    '_symtable', '_thread', '_tokenize', '_tracemalloc', '_typing',
    '_warnings', '_weakref', 'atexit', 'builtins', 'errno', 'faulthandler',
    'gc', 'itertools', 'marshal', 'posix', 'pwd', 'sys', 'time');
{$ENDIF}

  SysDoc =
    'This module provides access to some objects used or maintained by ' +
      'the' + #10 +
    'interpreter and to functions that interact strongly with the ' +
      'interpreter.' + #10 +
    '' + #10 +
    'Dynamic objects:' + #10 +
    '' + #10 +
    'argv -- command line arguments; argv[0] is the script pathname if ' +
      'known' + #10 +
    'path -- module search path; path[0] is the script directory, else ' +
      '''''' + #10 +
    'modules -- dictionary of loaded modules' + #10 +
    '' + #10 +
    'displayhook -- called to show results in an interactive session' + #10 +
    'excepthook -- called to handle any uncaught exception other than ' +
      'SystemExit' + #10 +
    '  To customize printing in an interactive session or to install a ' +
      'custom' + #10 +
    '  top-level exception handler, assign other functions to replace ' +
      'these.' + #10 +
    '' + #10 +
    'stdin -- standard input file object; used by input()' + #10 +
    'stdout -- standard output file object; used by print()' + #10 +
    'stderr -- standard error object; used for error messages' + #10 +
    '  By assigning other file objects (or objects that behave like ' +
      'files)' + #10 +
    '  to these, it is possible to redirect all of the interpreter''s ' +
      'I/O.' + #10 +
    '' + #10 +
    'last_exc - the last uncaught exception' + #10 +
    '  Only available in an interactive session after a' + #10 +
    '  traceback has been printed.' + #10 +
    'last_type -- type of last uncaught exception' + #10 +
    'last_value -- value of last uncaught exception' + #10 +
    'last_traceback -- traceback of last uncaught exception' + #10 +
    '  These three are the (deprecated) legacy representation of ' +
      'last_exc.' + #10 +
    '' + #10 +
    'Static objects:' + #10 +
    '' + #10 +
    'builtin_module_names -- tuple of module names built into this ' +
      'interpreter' + #10 +
    'copyright -- copyright notice pertaining to this interpreter' + #10 +
    'exec_prefix -- prefix used to find the machine-specific Python ' +
      'library' + #10 +
    'executable -- absolute path of the executable binary of the Python ' +
      'interpreter' + #10 +
    'float_info -- a named tuple with information about the float ' +
      'implementation.' + #10 +
    'float_repr_style -- string indicating the style of repr() output for ' +
      'floats' + #10 +
    'hash_info -- a named tuple with information about the hash ' +
      'algorithm.' + #10 +
    'hexversion -- version information encoded as a single integer' + #10 +
    'implementation -- Python implementation information.' + #10 +
    'int_info -- a named tuple with information about the int ' +
      'implementation.' + #10 +
    'maxsize -- the largest supported length of containers.' + #10 +
    'maxunicode -- the value of the largest Unicode code point' + #10 +
    'platform -- platform identifier' + #10 +
    'prefix -- prefix used to find the Python library' + #10 +
    'thread_info -- a named tuple with information about the thread ' +
      'implementation.' + #10 +
    'version -- the version of this interpreter as a string' + #10 +
    'version_info -- version information as a named tuple' + #10 +
    '__stdin__ -- the original stdin; don''t touch!' + #10 +
    '__stdout__ -- the original stdout; don''t touch!' + #10 +
    '__stderr__ -- the original stderr; don''t touch!' + #10 +
    '__displayhook__ -- the original displayhook; don''t touch!' + #10 +
    '__excepthook__ -- the original excepthook; don''t touch!' + #10 +
    '' + #10 +
    'Functions:' + #10 +
    '' + #10 +
    'displayhook() -- print an object to the screen, and save it in ' +
      'builtins._' + #10 +
    'excepthook() -- print an exception and its traceback to ' +
      'sys.stderr' + #10 +
    'exception() -- return the current thread''s active exception' + #10 +
    'exc_info() -- return information about the current thread''s active ' +
      'exception' + #10 +
    'exit() -- exit the interpreter by raising SystemExit' + #10 +
    'getdlopenflags() -- returns flags to be used for dlopen() calls' + #10 +
    'getprofile() -- get the global profiling function' + #10 +
    'getrefcount() -- return the reference count for an object (plus one ' +
      ':-)' + #10 +
    'getrecursionlimit() -- return the max recursion depth for the ' +
      'interpreter' + #10 +
    'getsizeof() -- return the size of an object in bytes' + #10 +
    'gettrace() -- get the global debug tracing function' + #10 +
    'setdlopenflags() -- set the flags to be used for dlopen() calls' + #10 +
    'setprofile() -- set the global profiling function' + #10 +
    'setrecursionlimit() -- set the max recursion depth for the ' +
      'interpreter' + #10 +
    'settrace() -- set the global debug tracing function' + #10 +
    '';

  SysCopyright =
    'Copyright (c) 2001-2023 Python Software Foundation.' + #10 +
    'All Rights Reserved.' + #10 +
    '' + #10 +
    'Copyright (c) 2000 BeOpen.com.' + #10 +
    'All Rights Reserved.' + #10 +
    '' + #10 +
    'Copyright (c) 1995-2001 Corporation for National Research ' +
      'Initiatives.' + #10 +
    'All Rights Reserved.' + #10 +
    '' + #10 +
    'Copyright (c) 1991-1995 Stichting Mathematisch Centrum, ' +
      'Amsterdam.' + #10 +
    'All Rights Reserved.';

  { sys.stdlib_module_names, from Python/stdlib_module_names.h }
  StdlibNames: array[0..300] of string = (
    '__future__', '_abc', '_aix_support', '_ast', '_asyncio', '_bisect',
    '_blake2', '_bz2', '_codecs', '_codecs_cn', '_codecs_hk',
    '_codecs_iso2022', '_codecs_jp', '_codecs_kr', '_codecs_tw',
    '_collections', '_collections_abc', '_compat_pickle', '_compression',
    '_contextvars', '_crypt', '_csv', '_ctypes', '_curses',
    '_curses_panel', '_datetime', '_dbm', '_decimal', '_elementtree',
    '_frozen_importlib', '_frozen_importlib_external', '_functools',
    '_gdbm', '_hashlib', '_heapq', '_imp', '_io', '_json', '_locale',
    '_lsprof', '_lzma', '_markupbase', '_md5', '_msi', '_multibytecodec',
    '_multiprocessing', '_opcode', '_operator', '_osx_support',
    '_overlapped', '_pickle', '_posixshmem', '_posixsubprocess', '_py_abc',
    '_pydatetime', '_pydecimal', '_pyio', '_pylong', '_queue', '_random',
    '_scproxy', '_sha1', '_sha2', '_sha3', '_signal', '_sitebuiltins',
    '_socket', '_sqlite3', '_sre', '_ssl', '_stat', '_statistics',
    '_string', '_strptime', '_struct', '_symtable', '_thread',
    '_threading_local', '_tkinter', '_tokenize', '_tracemalloc', '_typing',
    '_uuid', '_warnings', '_weakref', '_weakrefset', '_winapi', '_wmi',
    '_zoneinfo', 'abc', 'aifc', 'antigravity', 'argparse', 'array', 'ast',
    'asyncio', 'atexit', 'audioop', 'base64', 'bdb', 'binascii', 'bisect',
    'builtins', 'bz2', 'cProfile', 'calendar', 'cgi', 'cgitb', 'chunk',
    'cmath', 'cmd', 'code', 'codecs', 'codeop', 'collections', 'colorsys',
    'compileall', 'concurrent', 'configparser', 'contextlib',
    'contextvars', 'copy', 'copyreg', 'crypt', 'csv', 'ctypes', 'curses',
    'dataclasses', 'datetime', 'dbm', 'decimal', 'difflib', 'dis',
    'doctest', 'email', 'encodings', 'ensurepip', 'enum', 'errno',
    'faulthandler', 'fcntl', 'filecmp', 'fileinput', 'fnmatch',
    'fractions', 'ftplib', 'functools', 'gc', 'genericpath', 'getopt',
    'getpass', 'gettext', 'glob', 'graphlib', 'grp', 'gzip', 'hashlib',
    'heapq', 'hmac', 'html', 'http', 'idlelib', 'imaplib', 'imghdr',
    'importlib', 'inspect', 'io', 'ipaddress', 'itertools', 'json',
    'keyword', 'lib2to3', 'linecache', 'locale', 'logging', 'lzma',
    'mailbox', 'mailcap', 'marshal', 'math', 'mimetypes', 'mmap',
    'modulefinder', 'msilib', 'msvcrt', 'multiprocessing', 'netrc', 'nis',
    'nntplib', 'nt', 'ntpath', 'nturl2path', 'numbers', 'opcode',
    'operator', 'optparse', 'os', 'ossaudiodev', 'pathlib', 'pdb',
    'pickle', 'pickletools', 'pipes', 'pkgutil', 'platform', 'plistlib',
    'poplib', 'posix', 'posixpath', 'pprint', 'profile', 'pstats', 'pty',
    'pwd', 'py_compile', 'pyclbr', 'pydoc', 'pydoc_data', 'pyexpat',
    'queue', 'quopri', 'random', 're', 'readline', 'reprlib', 'resource',
    'rlcompleter', 'runpy', 'sched', 'secrets', 'select', 'selectors',
    'shelve', 'shlex', 'shutil', 'signal', 'site', 'smtplib', 'sndhdr',
    'socket', 'socketserver', 'spwd', 'sqlite3', 'sre_compile',
    'sre_constants', 'sre_parse', 'ssl', 'stat', 'statistics', 'string',
    'stringprep', 'struct', 'subprocess', 'sunau', 'symtable', 'sys',
    'sysconfig', 'syslog', 'tabnanny', 'tarfile', 'telnetlib', 'tempfile',
    'termios', 'textwrap', 'this', 'threading', 'time', 'timeit',
    'tkinter', 'token', 'tokenize', 'tomllib', 'trace', 'traceback',
    'tracemalloc', 'tty', 'turtle', 'turtledemo', 'types', 'typing',
    'unicodedata', 'unittest', 'urllib', 'uu', 'uuid', 'venv', 'warnings',
    'wave', 'weakref', 'webbrowser', 'winreg', 'winsound', 'wsgiref',
    'xdrlib', 'xml', 'xmlrpc', 'zipapp', 'zipfile', 'zipimport', 'zlib',
    'zoneinfo');

var
  { the state that CPython keeps in the thread and the interpreter state:
    the async generator hooks, the audit hooks, the dlopen flags and the
    switch interval; the trace and profile functions live in VmFunc }
  SysAsyncFirst, SysAsyncFinal: TRef;
  SysAuditHooks: TRefs;
  SysDlopenFlags: Integer = 2;
  SysSwitchInterval: Double = 0.005;

{ an argument of the clinic converter int: a C int of 32 bits }
function ArgCInt(O: TVmObj): Integer;
var
  R: TRef;
  V: TVmInt;
begin
  R := VmCore.Index(O);
  V := TVmInt(VmCore.Ob(R));
  if V.IsBig or (V.V > MaxInt) or (V.V < -MaxInt - 1) then
    raise VmCore.OverflowErr('Python int too large to convert to C int');
  Result := Integer(V.V);
end;

{ an argument of the clinic converter Py_ssize_t }
function ArgSSize(O: TVmObj): Int64;
var
  R: TRef;
  V: TVmInt;
begin
  R := VmCore.Index(O);
  V := TVmInt(VmCore.Ob(R));
  if V.IsBig then
    raise VmCore.OverflowErr('Python int too large to convert to C ' +
      'ssize_t');
  Result := V.V;
end;

{ the count message of the keyword parser when all the arguments are
  required: CPython says 'takes at most' there too, where VmCore.ParseKw
  says 'takes exactly' (reported as a fault of VmCore) }
procedure CheckKwCount(const Fn: string; const A: TArgs; N: Integer);
var
  K: string;
begin
  if A.Total <= N then
    Exit;
  K := 'keyword ';
  if A.N > 0 then
    K := '';
  raise VmCore.TypeErr(Format('%s() takes at most %d %sargument%s ' +
    '(%d given)', [Fn, N, K, VmCore.Plural(N), A.Total]));
end;

{ _PySys_Audit: the hooks are called with the event and a tuple of the
  arguments; the error of a hook propagates }
procedure AuditEvent(const Event: string; const Args: array of TRef);
var
  R, Names: TRefs;
  Ev, Tup, H: TRef;
  I: Integer;
begin
  if Length(SysAuditHooks) = 0 then
    Exit;
  SetLength(R, Length(Args));
  for I := 0 to High(Args) do
    R[I] := Args[I];
  Ev := VmCore.NewStr(Event);
  Tup := VmCore.NewTuple(R);
  SetLength(Names, 2);
  Names[0] := Ev;
  Names[1] := Tup;
  I := 0;
  while I < Length(SysAuditHooks) do
  begin
    H := SysAuditHooks[I];
    Inc(I);
    VmCore.CallRefs(VmCore.Ob(H), Names);
  end;
end;

{ the async generator hooks, for VmFunc }
function GetAsyncFinal: TRef;
begin
  Result := SysAsyncFinal;
end;

function GetAsyncFirst: TRef;
begin
  Result := SysAsyncFirst;
end;

{ an attribute of the sys module, for VmExc (sys.tracebacklimit) }
function SysAttrOf(const Name: string): TRef;
var
  M: TRef;
  V: TVmObj;
begin
  M := VmCore.DictOf(VmEval.Modules).GetS('sys');
  if M = nil then
    Exit(nil);
  V := VmCore.DictOf(M).GetS(Name);
  if V = nil then
    Exit(nil);
  Result := V;
end;

function SysAddaudithook(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Names: TRefs;
  Ev, Tup: TRef;
  I: Integer;
begin
  CheckKwCount('addaudithook', A, 1);
  P := VmCore.ParseKw('addaudithook', A, ['hook'], 1);
  { invoke the existing hooks; an error derived from Exception is
    cleared and the hook is not added }
  if Length(SysAuditHooks) > 0 then
  begin
    Ev := VmCore.NewStr('sys.addaudithook');
    Tup := VmCore.NewTuple([]);
    SetLength(Names, 2);
    Names[0] := Ev;
    Names[1] := Tup;
    I := 0;
    while I < Length(SysAuditHooks) do
    begin
      try
        VmCore.CallRefs(VmCore.Ob(SysAuditHooks[I]), Names);
      except
        on E: EVmError do
          if VmCore.IsInst(VmCore.Ob(E.Val), VmCore.exException) then
            Exit(VmCore.NoneO)
          else
            raise;
      end;
      Inc(I);
    end;
  end;
  SetLength(SysAuditHooks, Length(SysAuditHooks) + 1);
  SysAuditHooks[High(SysAuditHooks)] := P[0];
  Result := VmCore.NoneO;
end;

{ sys.audit: METH_FASTCALL without keywords }
function SysAudit(S: TVmObj; const A: TArgs): TRef;
var
  Rest: TRefs;
  I: Integer;
begin
  VmCore.CheckNoKw('sys.audit', A);
  if A.N = 0 then
    raise VmCore.TypeErr('audit() missing 1 required positional ' +
      'argument: ''event''');
  if Length(SysAuditHooks) = 0 then
    Exit(VmCore.NoneO);
  if not VmCore.IsStr(A.Arg(0)) then
    raise VmCore.TypeErr('expected str for argument ''event'', not ' +
      A.Arg(0).Typ.Name);
  SetLength(Rest, A.N - 1);
  for I := 1 to A.N - 1 do
    Rest[I - 1] := A.Arg(I);
  AuditEvent(VmCore.SOf(A.Arg(0)), Rest);
  Result := VmCore.NoneO;
end;

{ sys.breakpointhook }
function SysBreakpointhook(S: TVmObj; const A: TArgs): TRef;
var
  Env, ModName, Attr: string;
  P, I: Integer;
  M, H, Kw: TRef;
  Refs: TRefs;
  Warn: Boolean;
begin
  Env := GetEnvironmentVariable('PYTHONBREAKPOINT');
  if Env = '' then
    Env := 'pdb.set_trace'
  else if Env = '0' then
    Exit(VmCore.NoneO);
  P := LastDelimiter('.', Env);
  Warn := False;
  if P = 0 then
  begin
    ModName := 'builtins';
    Attr := Env;
  end
  else if P > 1 then
  begin
    ModName := Copy(Env, 1, P - 1);
    Attr := Copy(Env, P + 1, Length(Env));
  end
  else
    Warn := True;
  H := nil;
  if not Warn then
  begin
    try
      if not Assigned(VmCore.ImportModule) then
        Warn := True
      else
      begin
        M := VmCore.ImportModule(ModName);
        H := VmCore.GetAttr(VmCore.Ob(M), VmCore.Intern(Attr));
      end;
    except
      on E: EVmError do
        if VmCore.IsInst(VmCore.Ob(E.Val), VmCore.exImportError) or
          VmCore.IsInst(VmCore.Ob(E.Val), VmCore.exAttributeError) then
          Warn := True
        else
          raise;
    end;
  end;
  if Warn then
  begin
    VmEval.Warn(VmCore.exRuntimeWarning, 'Ignoring unimportable ' +
      '$PYTHONBREAKPOINT: "' + Env + '"', 1);
    Exit(VmCore.NoneO);
  end;
  { call the hook with the arguments and the keywords given }
  SetLength(Refs, A.N);
  for I := 0 to A.N - 1 do
    Refs[I] := A.Arg(I);
  Kw := VmCore.NewDict;
  for I := 0 to A.NKw - 1 do
    VmCore.DictOf(Kw).PutS(VmCore.SOf(A.Kw.Item(I)), A.Arg(A.N + I));
  Result := VmCore.CallEx(VmCore.Ob(H), VmCore.Ob(VmCore.NewTuple(Refs)),
    VmCore.Ob(Kw));
end;

{ sys._clear_type_cache: the lookup cache of VmCore is guarded by the
  versions of the types }
function SysClearTypeCache(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NoneO;
end;

{ sys._current_frames: one thread }
function SysCurrentFrames(S: TVmObj; const A: TArgs): TRef;
var
  D: TRef;
  F: TVmFrame;
begin
  D := VmCore.NewDict;
  F := VmEval.CurFrame;
  if F <> nil then
    VmCore.DictOf(D).Put(VmCore.Ob(VmCore.NewInt(Int64(System.ThreadID))),
      VmCore.Ob(F));
  Result := D;
end;

{ sys._current_exceptions: one thread }
function SysCurrentExceptions(S: TVmObj; const A: TArgs): TRef;
var
  D: TRef;
  E: TVmObj;
begin
  D := VmCore.NewDict;
  E := VmEval.HandledException;
  if E = nil then
    E := VmCore.NoneO;
  VmCore.DictOf(D).Put(VmCore.Ob(VmCore.NewInt(Int64(System.ThreadID))), E);
  Result := D;
end;

{ sys.displayhook }
function SysDisplayhook(S: TVmObj; const A: TArgs): TRef;
var
  O, B, OutF: TVmObj;
  R: TRef;
begin
  B := VmCore.DictOf(VmEval.Modules).GetS('builtins');
  if B = nil then
    raise VmCore.ErrOf(VmCore.exRuntimeError, 'lost builtins module');
  O := A.Arg(0);
  if O = VmCore.NoneO then
    Exit(VmCore.NoneO);
  { set '_' to None first, to avoid a recursion }
  VmCore.SetAttrS(B, '_', VmCore.NoneO);
  OutF := VmCore.DictOf(S).GetS('stdout');
  if (OutF = nil) or (OutF = VmCore.NoneO) then
    raise VmCore.ErrOf(VmCore.exRuntimeError, 'lost sys.stdout');
  R := VmCore.Repr(O);
  VmCore.CallMethod(OutF, 'write', [VmCore.Ob(R)]);
  VmCore.CallMethod(OutF, 'write', [VmCore.Ob(VmCore.NewStr(#10))]);
  VmCore.SetAttrS(B, '_', O);
  Result := VmCore.NoneO;
end;

{ sys.exception }
function SysException(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmObj;
begin
  E := VmEval.HandledException;
  if E = nil then
    Result := VmCore.NoneO
  else
    Result := E;
end;

{ sys.exc_info }
function SysExcInfo(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmObj;
  Tb: TRef;
begin
  E := VmEval.HandledException;
  if E = nil then
    Exit(VmCore.Tuple3(VmCore.NoneO, VmCore.NoneO, VmCore.NoneO));
  Tb := TVmExc(E).Trace;
  if Tb = nil then
    Tb := VmCore.NoneO;
  Result := VmCore.Tuple3(E.Typ, E, VmCore.Ob(Tb));
end;

{ sys.excepthook: PyErr_Display(NULL, value, traceback); the type
  argument is not used, and the exception carries its traceback here }
function SysExcepthook(S: TVmObj; const A: TArgs): TRef;
var
  V, Err: TVmObj;
  Text: string;
begin
  V := A.Arg(1);
  if V is TVmExc then
    Text := VmExc.ExceptionText(V)
  else
    Text := V.Typ.Name + ': ' + VmCore.StrS(V);
  Err := VmCore.DictOf(S).GetS('stderr');
  if (Err = nil) or (Err = VmCore.NoneO) then
    Write(StdErr, Text, LineEnding)
  else
  begin
    VmCore.CallMethod(Err, 'write', [VmCore.Ob(VmCore.NewStr(Text))]);
    if (Text = '') or (Text[Length(Text)] <> #10) then
      VmCore.CallMethod(Err, 'write', [VmCore.Ob(VmCore.NewStr(#10))]);
  end;
  Result := VmCore.NoneO;
end;

{ sys.exit: PyErr_SetObject(PyExc_SystemExit, status); None and a
  missing status give an instance without arguments }
function SysExit(S: TVmObj; const A: TArgs): TRef;
var
  E: TRef;
  None: TRefs;
begin
  Result := nil;
  None := nil;
  if (A.N = 0) or (A.Arg(0) = VmCore.NoneO) then
  begin
    E := VmCore.CallRefs(VmCore.exSystemExit, None);
    raise VmCore.ErrExc(VmCore.Ob(E));
  end;
  raise VmCore.ErrVal(VmCore.exSystemExit, A.Arg(0));
end;

function SysGetdefaultencoding(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewStr('utf-8');
end;

function SysGetdlopenflags(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(SysDlopenFlags);
end;

function SysSetdlopenflags(S: TVmObj; const A: TArgs): TRef;
begin
  SysDlopenFlags := ArgCInt(A.Arg(0));
  Result := VmCore.NoneO;
end;

{ sys.getallocatedblocks: there is no pymalloc }
function SysGetallocatedblocks(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(0);
end;

{ sys.getunicodeinternedsize: VmCore does not count its interned
  strings }
function SysGetunicodeinternedsize(S: TVmObj; const A: TArgs): TRef;
begin
  { the parse gives the count and the keyword messages; the value of
    _only_immortal is not used }
  VmCore.ParseKw('getunicodeinternedsize', A, ['_only_immortal'], 0, 0, 0);
  Result := VmCore.NewInt(0);
end;

function SysGetfilesystemencoding(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewStr('utf-8');
end;

function SysGetfilesystemencodeerrors(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewStr('surrogateescape');
end;

{ sys.getrefcount: Py_REFCNT of the object. The arguments are raw
  pointers into the stack of the frame, which holds its reference, as
  the vectorcall array of CPython does, so nothing is added }
function SysGetrefcount(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(A.Arg(0).RefCount);
end;

function SysGetrecursionlimit(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(VmCore.RecursionLimit);
end;

function SysSetrecursionlimit(S: TVmObj; const A: TArgs): TRef;
var
  N: Integer;
begin
  N := ArgCInt(A.Arg(0));
  if N < 1 then
    raise VmCore.ValueErr('recursion limit must be greater or equal ' +
      'than 1');
  if VmCore.Depth >= N then
    raise VmCore.ErrOf(VmCore.exRecursionError, Format('cannot set the ' +
      'recursion limit to %d at the recursion depth %d: the limit is ' +
      'too low', [N, VmCore.Depth]));
  VmCore.RecursionLimit := N;
  Result := VmCore.NoneO;
end;

{ _PySys_GetSizeOf: the result of __sizeof__, plus the preheader that
  _PyType_PreHeaderSize adds for the type: 16 bytes of GC header when
  the type has Py_TPFLAGS_HAVE_GC, and 16 more for the managed dict
  or managed weakref of Py_TPFLAGS_PREHEADER }
function SysSizeOf(O: TVmObj): Int64;
var
  M, R: TRef;
  V: TVmInt;
  None: TRefs;
begin
  None := nil;
  M := VmCore.LookupSpecial(O, '__sizeof__');
  if M = nil then
    raise VmCore.TypeErr('Type ' + O.Typ.Name +
      ' doesn''t define __sizeof__');
  R := VmCore.CallRefs(VmCore.Ob(M), None);
  V := TVmInt(VmCore.Ob(VmCore.Index(VmCore.Ob(R))));
  if V.IsBig then
    raise VmCore.OverflowErr('Python int too large to convert to C ' +
      'ssize_t');
  if V.V < 0 then
    raise VmCore.ValueErr('__sizeof__() should return >= 0');
  Result := V.V;
  if tfGC in O.Typ.Flags then
    Inc(Result, 16);
  if tfPreheader in O.Typ.Flags then
    Inc(Result, 16);
end;

{ sys.getsizeof }
function SysGetsizeof(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Size: Int64;
begin
  P := VmCore.ParseKw('getsizeof', A, ['object', 'default'], 1);
  try
    Size := SysSizeOf(P[0]);
  except
    on E: EVmError do
    begin
      { a default is returned only for a TypeError }
      if (P[1] <> nil) and
        VmCore.IsInst(VmCore.Ob(E.Val), VmCore.exTypeError) then
        Exit(P[1]);
      raise;
    end;
  end;
  Result := VmCore.NewInt(Size);
end;

{ the frame Depth frames back, or nil }
function FrameBack(Depth: Integer): TVmFrame;
var
  F: TVmFrame;
  I: Integer;
begin
  F := VmEval.CurFrame;
  I := Depth;
  while (I > 0) and (F <> nil) do
  begin
    if F.Back = nil then
      F := nil
    else
      F := TVmFrame(VmCore.Ob(F.Back));
    Dec(I);
  end;
  Result := F;
end;

{ sys._getframe }
function SysGetframe(S: TVmObj; const A: TArgs): TRef;
var
  Depth: Integer;
  F: TVmFrame;
  Fr: TRef;
begin
  Depth := 0;
  if A.N = 1 then
    Depth := ArgCInt(A.Arg(0));
  F := FrameBack(Depth);
  if F = nil then
    raise VmCore.ValueErr('call stack is not deep enough');
  Fr := F;
  AuditEvent('sys._getframe', [Fr]);
  Result := Fr;
end;

{ sys._getframemodulename: None when the stack is not deep enough }
function SysGetframemodulename(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Depth: Integer;
  F: TVmFrame;
  G: TVmObj;
begin
  P := VmCore.ParseKw('_getframemodulename', A, ['depth'], 0);
  Depth := 0;
  if P[0] <> nil then
    Depth := ArgCInt(P[0]);
  AuditEvent('sys._getframemodulename', [VmCore.NewInt(Depth)]);
  F := FrameBack(Depth);
  if F = nil then
    Exit(VmCore.NoneO);
  G := VmCore.Ob(F.Globals);
  if (G = nil) or not VmCore.IsDict(G) then
    Exit(VmCore.NoneO);
  Result := VmCore.DictOf(F.Globals).GetS('__name__');
  if Result = nil then
    Result := VmCore.NoneO;
end;

{ sys.intern }
function SysIntern(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
begin
  O := A.Arg(0);
  if not VmCore.IsStr(O) then
    raise VmCore.TypeErr('intern() argument must be str, not ' +
      O.Typ.Name);
  if O.Typ <> VmCore.tyStr then
    raise VmCore.TypeErr('can''t intern ' + O.Typ.Name);
  Result := VmCore.Intern(VmCore.SOf(O));
end;

function SysIsFinalizing(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(False);
end;

function SysGetswitchinterval(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(SysSwitchInterval);
end;

function SysSetswitchinterval(S: TVmObj; const A: TArgs): TRef;
var
  V: Double;
begin
  V := VmCore.FloatVal(A.Arg(0));
  if V <= 0 then
    raise VmCore.ValueErr('switch interval must be strictly positive');
  SysSwitchInterval := V;
  Result := VmCore.NoneO;
end;

{ sys.setprofile and sys.settrace: the eval loop does not call the
  functions yet; they are stored and returned }
function SysSetprofile(S: TVmObj; const A: TArgs): TRef;
begin
  AuditEvent('sys.setprofile', []);
  if Ob(A.Arg(0)) = VmCore.NoneO then
    VmFunc.ProfileObj := nil
  else
    VmFunc.ProfileObj := A.Arg(0);
  VmFunc.TraceActive := (VmFunc.TraceObj <> nil) or
    (VmFunc.ProfileObj <> nil);
  Result := VmCore.NoneO;
end;

function SysGetprofile(S: TVmObj; const A: TArgs): TRef;
begin
  if VmFunc.ProfileObj = nil then
    Result := VmCore.NoneO
  else
    Result := VmFunc.ProfileObj;
end;

function SysSettrace(S: TVmObj; const A: TArgs): TRef;
begin
  AuditEvent('sys.settrace', []);
  if Ob(A.Arg(0)) = VmCore.NoneO then
    VmFunc.TraceObj := nil
  else
    VmFunc.TraceObj := A.Arg(0);
  { the instruction events are enabled only when some frame had
    f_trace_opcodes set before this call }
  VmFunc.OpcodeEvents := VmFunc.OpcodeTraceSet;
  VmFunc.TraceActive := (VmFunc.TraceObj <> nil) or
    (VmFunc.ProfileObj <> nil);
  Result := VmCore.NoneO;
end;

function SysGettrace(S: TVmObj; const A: TArgs): TRef;
begin
  if VmFunc.TraceObj = nil then
    Result := VmCore.NoneO
  else
    Result := VmFunc.TraceObj;
end;

{ sys.call_tracing: _PyEval_CallTracing saves the recursion guard,
  clears it so that events are reported during the call, and restores
  it afterwards }
function SysCallTracing(S: TVmObj; const A: TArgs): TRef;
var
  Fn, Args: TVmObj;
  Save: Integer;
begin
  Fn := A.Arg(0);
  Args := A.Arg(1);
  if not VmCore.IsTuple(Args) then
    raise VmCore.TypeErr('call_tracing() argument 2 must be tuple, not ' +
      Args.Typ.Name);
  Save := VmFunc.Tracing;
  VmFunc.Tracing := 0;
  try
    Result := VmCore.CallRefs(Fn, VmCore.ToRefs(Args));
  finally
    VmFunc.Tracing := Save;
  end;
end;

{ sys._debugmallocstats: there is no pymalloc }
function SysDebugmallocstats(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NoneO;
end;

function SysSetCoroutineOriginTrackingDepth(S: TVmObj;
  const A: TArgs): TRef;
var
  P: TObjs;
  D: Integer;
begin
  CheckKwCount('set_coroutine_origin_tracking_depth', A, 1);
  P := VmCore.ParseKw('set_coroutine_origin_tracking_depth', A,
    ['depth'], 1);
  D := ArgCInt(P[0]);
  if D < 0 then
    raise VmCore.ValueErr('depth must be >= 0');
  VmFunc.OriginDepth := D;
  Result := VmCore.NoneO;
end;

function SysGetCoroutineOriginTrackingDepth(S: TVmObj;
  const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(VmFunc.OriginDepth);
end;

{ sys.set_asyncgen_hooks: PyArg_ParseTupleAndKeywords with "|OO" and no
  function name, so the messages say 'function' }
function SysSetAsyncgenHooks(S: TVmObj; const A: TArgs): TRef;
var
  First, Final: TVmObj;
  J: Integer;
  K: string;
  Found: Boolean;
begin
  if A.Total > 2 then
    raise VmCore.TypeErr(Format('function takes at most 2 arguments ' +
      '(%d given)', [A.Total]));
  First := nil;
  Final := nil;
  if A.N > 0 then
    First := A.Arg(0);
  if A.N > 1 then
    Final := A.Arg(1);
  for J := 0 to A.NKw - 1 do
  begin
    K := VmCore.SOf(A.Kw.Item(J));
    Found := True;
    if K = 'firstiter' then
    begin
      if A.N > 0 then
        raise VmCore.TypeErr('argument for function given by name ' +
          '(''firstiter'') and position (1)');
      First := A.Arg(A.N + J);
    end
    else if K = 'finalizer' then
    begin
      if A.N > 1 then
        raise VmCore.TypeErr('argument for function given by name ' +
          '(''finalizer'') and position (2)');
      Final := A.Arg(A.N + J);
    end
    else
      Found := False;
    if not Found then
      raise VmCore.TypeErr('''' + K + ''' is an invalid keyword ' +
        'argument for this function');
  end;
  { the C checks and sets the finalizer first }
  if (Final <> nil) and (Final <> VmCore.NoneO) then
  begin
    if not VmCore.Callable(Final) then
      raise VmCore.TypeErr('callable finalizer expected, got ' +
        Final.Typ.Name);
    AuditEvent('sys.set_asyncgen_hook_finalizer', []);
    SysAsyncFinal := Final;
  end
  else if Final = VmCore.NoneO then
  begin
    AuditEvent('sys.set_asyncgen_hook_finalizer', []);
    SysAsyncFinal := nil;
  end;
  if (First <> nil) and (First <> VmCore.NoneO) then
  begin
    if not VmCore.Callable(First) then
      raise VmCore.TypeErr('callable firstiter expected, got ' +
        First.Typ.Name);
    AuditEvent('sys.set_asyncgen_hook_firstiter', []);
    SysAsyncFirst := First;
  end
  else if First = VmCore.NoneO then
  begin
    AuditEvent('sys.set_asyncgen_hook_firstiter', []);
    SysAsyncFirst := nil;
  end;
  Result := VmCore.NoneO;
end;

{ sys.get_asyncgen_hooks }
function SysGetAsyncgenHooks(S: TVmObj; const A: TArgs): TRef;
var
  F, L: TRef;
begin
  if SysAsyncFirst = nil then
    F := VmCore.NoneO
  else
    F := SysAsyncFirst;
  if SysAsyncFinal = nil then
    L := VmCore.NoneO
  else
    L := SysAsyncFinal;
  Result := NewSeq(tyAsyncGenHooks, [F, L]);
end;

{ sys.activate_stack_trampoline: this platform has no perf trampoline }
function SysActivateStackTrampoline(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
begin
  Result := nil;
  O := A.Arg(0);
  if not VmCore.IsStr(O) then
    raise VmCore.TypeErr('activate_stack_trampoline() argument must be ' +
      'str, not ' + O.Typ.Name);
  raise VmCore.ValueErr('perf trampoline not available');
end;

function SysDeactivateStackTrampoline(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NoneO;
end;

function SysIsStackTrampolineActive(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(False);
end;

{ _PyErr_WriteUnraisableDefaultHook }
function SysUnraisablehook(S: TVmObj; const A: TArgs): TRef;
var
  U, Err, Et, Ev, Em, Obj: TVmObj;
  SS: TVmStructSeq;
  Text, ModName, QualName: string;
  M: TRef;
begin
  U := A.Arg(0);
  if not U.Typ.IsSub(tyUnraisableArgs) then
    raise VmCore.TypeErr('sys.unraisablehook argument type must be ' +
      'UnraisableHookArgs');
  Err := VmCore.DictOf(S).GetS('stderr');
  if (Err = nil) or (Err = VmCore.NoneO) then
    Exit(VmCore.NoneO);
  SS := TVmStructSeq(U);
  Et := VmCore.Ob(SS.A[0]);
  Ev := VmCore.Ob(SS.A[1]);
  Em := VmCore.Ob(SS.A[3]);
  Obj := VmCore.Ob(SS.A[4]);
  Text := '';
  if (Obj <> nil) and (Obj <> VmCore.NoneO) then
  begin
    if (Em <> nil) and (Em <> VmCore.NoneO) then
      Text := VmCore.StrS(Em) + ': '
    else
      Text := 'Exception ignored in: ';
    Text := Text + VmCore.ReprS(Obj) + #10;
  end
  else if (Em <> nil) and (Em <> VmCore.NoneO) then
    Text := VmCore.StrS(Em) + ':' + #10;
  if (Et <> nil) and (Et <> VmCore.NoneO) then
  begin
    if Ev is TVmExc then
      { the exception with the traceback that it carries, as
        VmExc.ExceptionText prints it }
      Text := Text + VmExc.ExceptionText(Ev)
    else
    begin
      { the module of the exception type, unless it is builtins or
        __main__ }
      M := VmCore.TryAttrS(Et, '__module__');
      if (M = nil) or not VmCore.IsStr(VmCore.Ob(M)) then
        ModName := '<unknown>'
      else
      begin
        ModName := VmCore.SRef(M);
        if (ModName = 'builtins') or (ModName = '__main__') then
          ModName := ''
        else
          ModName := ModName + '.';
      end;
      if Et is TVmType then
        QualName := VmCore.TypeQualName(TVmType(Et))
      else
        QualName := '<unknown>';
      Text := Text + ModName + QualName;
      if (Ev <> nil) and (Ev <> VmCore.NoneO) then
        Text := Text + ': ' + VmCore.StrS(Ev);
      Text := Text + #10;
    end;
  end;
  VmCore.CallMethod(Err, 'write', [VmCore.Ob(VmCore.NewStr(Text))]);
  VmCore.CallMethod(Err, 'flush', []);
  Result := VmCore.NoneO;
end;

function SysGetIntMaxStrDigits(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(VmNum.IntMaxStrDigits);
end;

function SysSetIntMaxStrDigits(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  N: Integer;
begin
  CheckKwCount('set_int_max_str_digits', A, 1);
  P := VmCore.ParseKw('set_int_max_str_digits', A, ['maxdigits'], 1);
  N := ArgCInt(P[0]);
  if (N <> 0) and (N < VmNum.MaxStrDigitsThreshold) then
    raise VmCore.ValueErr(Format('maxdigits must be 0 or larger than %d',
      [VmNum.MaxStrDigitsThreshold]));
  VmNum.IntMaxStrDigits := N;
  Result := VmCore.NoneO;
end;

function MakeSys: TRef;
var
  M, VI, NS, Stream: TRef;
  Mo, F: TVmObj;
  D: TVmDict;
  Names: TRefs;
  I: Integer;
begin
  M := VmTypes.NewModule('sys');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  { the functions, in the order of sys_methods }
  VmTypes.AddFunc(Mo, 'addaudithook', @SysAddaudithook, mkAny);
  VmTypes.AddFunc(Mo, 'audit', @SysAudit, mkAny);
  VmTypes.AddFunc(Mo, 'breakpointhook', @SysBreakpointhook, mkAny);
  VmTypes.AddFunc(Mo, '_clear_type_cache', @SysClearTypeCache, mkNoArgs);
  VmTypes.AddFunc(Mo, '_current_frames', @SysCurrentFrames, mkNoArgs);
  VmTypes.AddFunc(Mo, '_current_exceptions', @SysCurrentExceptions,
    mkNoArgs);
  VmTypes.AddFunc(Mo, 'displayhook', @SysDisplayhook, mkOne);
  VmTypes.AddFunc(Mo, 'exception', @SysException, mkNoArgs);
  VmTypes.AddFunc(Mo, 'exc_info', @SysExcInfo, mkNoArgs);
  VmTypes.AddFunc(Mo, 'excepthook', @SysExcepthook, mkPos, 3, 3);
  VmTypes.AddFunc(Mo, 'exit', @SysExit, mkPos, 0, 1);
  VmTypes.AddFunc(Mo, 'getdefaultencoding', @SysGetdefaultencoding,
    mkNoArgs);
  VmTypes.AddFunc(Mo, 'getdlopenflags', @SysGetdlopenflags, mkNoArgs);
  VmTypes.AddFunc(Mo, 'setdlopenflags', @SysSetdlopenflags, mkOne);
  VmTypes.AddFunc(Mo, 'getallocatedblocks', @SysGetallocatedblocks,
    mkNoArgs);
  VmTypes.AddFunc(Mo, 'getunicodeinternedsize',
    @SysGetunicodeinternedsize, mkAny);
  VmTypes.AddFunc(Mo, 'getfilesystemencoding', @SysGetfilesystemencoding,
    mkNoArgs);
  VmTypes.AddFunc(Mo, 'getfilesystemencodeerrors',
    @SysGetfilesystemencodeerrors, mkNoArgs);
  VmTypes.AddFunc(Mo, 'getrefcount', @SysGetrefcount, mkOne);
  VmTypes.AddFunc(Mo, 'getrecursionlimit', @SysGetrecursionlimit,
    mkNoArgs);
  VmTypes.AddFunc(Mo, 'setrecursionlimit', @SysSetrecursionlimit, mkOne);
  VmTypes.AddFunc(Mo, 'getsizeof', @SysGetsizeof, mkAny);
  VmTypes.AddFunc(Mo, '_getframe', @SysGetframe, mkPos, 0, 1);
  VmTypes.AddFunc(Mo, '_getframemodulename', @SysGetframemodulename,
    mkAny);
  VmTypes.AddFunc(Mo, 'intern', @SysIntern, mkOne);
  VmTypes.AddFunc(Mo, 'is_finalizing', @SysIsFinalizing, mkNoArgs);
  VmTypes.AddFunc(Mo, 'getswitchinterval', @SysGetswitchinterval,
    mkNoArgs);
  VmTypes.AddFunc(Mo, 'setswitchinterval', @SysSetswitchinterval, mkOne);
  VmTypes.AddFunc(Mo, 'setprofile', @SysSetprofile, mkOne);
  VmTypes.AddFunc(Mo, '_setprofileallthreads', @SysSetprofile, mkOne);
  VmTypes.AddFunc(Mo, 'getprofile', @SysGetprofile, mkNoArgs);
  VmTypes.AddFunc(Mo, 'settrace', @SysSettrace, mkOne);
  VmTypes.AddFunc(Mo, '_settraceallthreads', @SysSettrace, mkOne);
  VmTypes.AddFunc(Mo, 'gettrace', @SysGettrace, mkNoArgs);
  VmTypes.AddFunc(Mo, 'call_tracing', @SysCallTracing, mkPos, 2, 2);
  VmTypes.AddFunc(Mo, '_debugmallocstats', @SysDebugmallocstats, mkNoArgs);
  VmTypes.AddFunc(Mo, 'set_coroutine_origin_tracking_depth',
    @SysSetCoroutineOriginTrackingDepth, mkAny);
  VmTypes.AddFunc(Mo, 'get_coroutine_origin_tracking_depth',
    @SysGetCoroutineOriginTrackingDepth, mkNoArgs);
  VmTypes.AddFunc(Mo, 'set_asyncgen_hooks', @SysSetAsyncgenHooks, mkAny);
  VmTypes.AddFunc(Mo, 'get_asyncgen_hooks', @SysGetAsyncgenHooks, mkNoArgs);
  VmTypes.AddFunc(Mo, 'activate_stack_trampoline',
    @SysActivateStackTrampoline, mkOne);
  VmTypes.AddFunc(Mo, 'deactivate_stack_trampoline',
    @SysDeactivateStackTrampoline, mkNoArgs);
  VmTypes.AddFunc(Mo, 'is_stack_trampoline_active',
    @SysIsStackTrampolineActive, mkNoArgs);
  VmTypes.AddFunc(Mo, 'unraisablehook', @SysUnraisablehook, mkOne);
  VmTypes.AddFunc(Mo, 'get_int_max_str_digits', @SysGetIntMaxStrDigits,
    mkNoArgs);
  VmTypes.AddFunc(Mo, 'set_int_max_str_digits', @SysSetIntMaxStrDigits,
    mkAny);
  { the hooks under their original names }
  F := D.GetS('displayhook');
  D.PutS('__displayhook__', F);
  F := D.GetS('excepthook');
  D.PutS('__excepthook__', F);
  F := D.GetS('breakpointhook');
  D.PutS('__breakpointhook__', F);
  F := D.GetS('unraisablehook');
  D.PutS('__unraisablehook__', F);
  { the attributes }
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(SysDoc)));
  D.PutS('__package__', VmCore.Ob(VmCore.NewStr('')));
  D.PutS('version', VmCore.Ob(VmCore.NewStr(SysVersion)));
  VI := NewSeq(tyVersionInfo, [VmCore.NewInt(VmCore.PyVersionMajor),
    VmCore.NewInt(VmCore.PyVersionMinor),
    VmCore.NewInt(VmCore.PyVersionMicro), VmCore.NewStr('final'),
    VmCore.NewInt(0)]);
  D.PutS('version_info', VmCore.Ob(VI));
  D.PutS('hexversion', VmCore.Ob(VmCore.NewInt(SysHexVersion)));
  D.PutS('_git', VmCore.Ob(VmCore.Tuple3(VmCore.Ob(VmCore.NewStr('CPython')),
    VmCore.Ob(VmCore.NewStr('')), VmCore.Ob(VmCore.NewStr('')))));
  D.PutS('copyright', VmCore.Ob(VmCore.NewStr(SysCopyright)));
  D.PutS('platform', VmCore.Ob(VmCore.NewStr(SysPlatform)));
  D.PutS('api_version', VmCore.Ob(VmCore.NewInt(1013)));
  D.PutS('maxsize', VmCore.Ob(VmCore.NewInt(High(Int64))));
  D.PutS('maxunicode', VmCore.Ob(VmCore.NewInt(1114111)));
  D.PutS('byteorder', VmCore.Ob(VmCore.NewStr(SysByteOrder)));
  D.PutS('abiflags', VmCore.Ob(VmCore.NewStr('')));
  D.PutS('_framework', VmCore.Ob(VmCore.NewStr('')));
  D.PutS('float_repr_style', VmCore.Ob(VmCore.NewStr('short')));
  D.PutS('executable', VmCore.Ob(VmCore.NewStr(ParamStr(0))));
  D.PutS('_base_executable', VmCore.Ob(VmCore.NewStr(ParamStr(0))));
  D.PutS('prefix', VmCore.Ob(VmCore.NewStr('')));
  D.PutS('base_prefix', VmCore.Ob(VmCore.NewStr('')));
  D.PutS('exec_prefix', VmCore.Ob(VmCore.NewStr('')));
  D.PutS('base_exec_prefix', VmCore.Ob(VmCore.NewStr('')));
  D.PutS('platlibdir', VmCore.Ob(VmCore.NewStr('lib')));
  D.PutS('pycache_prefix', VmCore.NoneO);
  D.PutS('_stdlib_dir', VmCore.NoneO);
  D.PutS('dont_write_bytecode', VmCore.Ob(VmCore.NewBool(False)));
  SetLength(Names, 1);
  Names[0] := VmCore.NewStr('');
  D.PutS('path', VmCore.Ob(VmCore.ListOf(Names)));
  D.PutS('argv', VmCore.Ob(VmCore.ListOf(Names)));
  D.PutS('orig_argv', VmCore.Ob(VmCore.ListOf(Names)));
  D.PutS('warnoptions', VmCore.Ob(VmCore.NewList));
  D.PutS('_xoptions', VmCore.Ob(VmCore.NewDict));
  D.PutS('meta_path', VmCore.Ob(VmCore.NewList));
  D.PutS('path_hooks', VmCore.Ob(VmCore.NewList));
  D.PutS('path_importer_cache', VmCore.Ob(VmCore.NewDict));
  D.PutS('modules', VmCore.Ob(VmEval.Modules));
  SetLength(Names, Length(BuiltinNames));
  for I := 0 to High(BuiltinNames) do
    Names[I] := VmCore.NewStr(BuiltinNames[I]);
  D.PutS('builtin_module_names', VmCore.Ob(VmCore.NewTuple(Names)));
  SetLength(Names, 301);
  for I := 0 to 300 do
    Names[I] := VmCore.NewStr(StdlibNames[I]);
  D.PutS('stdlib_module_names', VmCore.Ob(VmSeq.SetOf(
    VmCore.Ob(VmCore.NewTuple(Names)), True)));
  { the struct sequences }
  D.PutS('flags', VmCore.Ob(NewSeq(tyFlags, [
    VmCore.NewInt(0), VmCore.NewInt(0), VmCore.NewInt(0), VmCore.NewInt(0),
    VmCore.NewInt(0), VmCore.NewInt(0), VmCore.NewInt(0), VmCore.NewInt(0),
    VmCore.NewInt(0), VmCore.NewInt(0), VmCore.NewInt(0), VmCore.NewInt(0),
    VmCore.NewInt(0), VmCore.NewBool(False), VmCore.NewInt(0),
    VmCore.NewInt(0), VmCore.NewBool(False),
    VmCore.NewInt(VmNum.IntMaxStrDigits)])));
  D.PutS('float_info', VmCore.Ob(NewSeq(tyFloatInfo, [
    VmCore.NewFloat(1.7976931348623157e308), VmCore.NewInt(1024),
    VmCore.NewInt(308), VmCore.NewFloat(2.2250738585072014e-308),
    VmCore.NewInt(-1021), VmCore.NewInt(-307), VmCore.NewInt(15),
    VmCore.NewInt(53), VmCore.NewFloat(2.220446049250313e-16),
    VmCore.NewInt(2), VmCore.NewInt(1)])));
  D.PutS('int_info', VmCore.Ob(NewSeq(tyIntInfo, [
    VmCore.NewInt(30), VmCore.NewInt(4),
    VmCore.NewInt(VmNum.IntMaxStrDigits),
    VmCore.NewInt(VmNum.MaxStrDigitsThreshold)])));
  D.PutS('hash_info', VmCore.Ob(NewSeq(tyHashInfo, [
    VmCore.NewInt(64), VmCore.NewInt(2305843009213693951),
    VmCore.NewInt(314159), VmCore.NewInt(0), VmCore.NewInt(1000003),
    VmCore.NewStr('siphash13'), VmCore.NewInt(64), VmCore.NewInt(128),
    VmCore.NewInt(0)])));
  D.PutS('thread_info', VmCore.Ob(NewSeq(tyThreadInfo, [
    VmCore.NewStr('pthread'), VmCore.NewStr('mutex+cond'), VmCore.NoneO])));
  { sys.implementation, a types.SimpleNamespace }
  NS := VmTypes.NewNamespace;
  VmCore.SetAttrS(VmCore.Ob(NS), 'name',
    VmCore.Ob(VmCore.NewStr('cpython')));
  VmCore.SetAttrS(VmCore.Ob(NS), 'cache_tag',
    VmCore.Ob(VmCore.NewStr('cpython-312')));
  VmCore.SetAttrS(VmCore.Ob(NS), 'version', VmCore.Ob(VI));
  VmCore.SetAttrS(VmCore.Ob(NS), 'hexversion',
    VmCore.Ob(VmCore.NewInt(SysHexVersion)));
  {$IFNDEF WINDOWS}
  VmCore.SetAttrS(VmCore.Ob(NS), '_multiarch',
    VmCore.Ob(VmCore.NewStr(SysMultiarch)));
  {$ENDIF}
  D.PutS('implementation', VmCore.Ob(NS));
  { the standard streams, through the hook until _io exists }
  for I := 0 to 2 do
  begin
    Stream := nil;
    if Assigned(StdStreamHook) then
      Stream := StdStreamHook(I);
    if Stream = nil then
      Stream := VmCore.NoneO;
    case I of
      0:
        begin
          D.PutS('stdin', VmCore.Ob(Stream));
          D.PutS('__stdin__', VmCore.Ob(Stream));
        end;
      1:
        begin
          D.PutS('stdout', VmCore.Ob(Stream));
          D.PutS('__stdout__', VmCore.Ob(Stream));
        end;
      2:
        begin
          D.PutS('stderr', VmCore.Ob(Stream));
          D.PutS('__stderr__', VmCore.Ob(Stream));
        end;
    end;
  end;
  { the module is in sys.modules, as in CPython }
  VmCore.DictOf(VmEval.Modules).PutS('sys', Mo);
  Result := M;
end;

{ ---- _abc ---- }

var
  { abc_invalidation_counter of the module state }
  AbcCounter: QWord = 0;

procedure TVmAbcData.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Registry);
  VmCore.PyVisit(V, Cache);
  VmCore.PyVisit(V, NegCache);
end;

procedure TVmAbcData.ClearRefs;
begin
  inherited ClearRefs;
  Registry := nil;
  Cache := nil;
  NegCache := nil;
end;

{ abc_data_new: the arguments are ignored, as in C }
function AbcDataNew(T: TVmType; const A: TArgs): TRef;
var
  O: TVmAbcData;
begin
  O := TVmAbcData.Create(T);
  Result := O;
  O.NegVersion := AbcCounter;
  O.Track;
end;

{ _get_impl: the _abc_impl attribute of Self, which must be a _abc_data }
function AbcImpl(Self: TVmObj): TVmAbcData;
var
  V: TRef;
begin
  V := VmCore.GetAttrS(Self, '_abc_impl');
  if VmCore.Ob(V).Typ <> tyAbcData then
    raise VmCore.TypeErr('_abc_impl is set to a wrong type');
  Result := TVmAbcData(VmCore.Ob(V));
end;

{ _in_weak_set: 1 when there is a weakref to O in the set, 0 when not;
  an object that cannot be weak referenced is not in the set }
function InWeakSet(SetR: TRef; O: TVmObj): Integer;
var
  Ref: TRef;
begin
  if (SetR = nil) or (TVmSet(VmCore.Ob(SetR)).Used = 0) then
    Exit(0);
  try
    Ref := VmTypes.NewWeakRef(VmCore.tyWeakRef, O, nil);
  except
    on E: EVmError do
      if VmCore.IsInst(VmCore.Ob(E.Val), VmCore.exTypeError) then
        Exit(0)
      else
        raise;
  end;
  if TVmSet(VmCore.Ob(SetR)).Has(VmCore.Ob(Ref)) then
    Result := 1
  else
    Result := 0;
end;

{ _destroy: the callback of the weakrefs in the registry and the caches.
  S is the set that the callback holds, A.Arg(0) the weakref whose
  object dies. C holds a weakref to the set instead, but the sets of
  this machine cannot be weak referenced (reported as a fault of
  VmSeq), so the callback holds the set itself; the set, the weakrefs
  and the callbacks form a cycle that the collector collects when the
  ABC that owns the set dies }
function AbcDestroy(S: TVmObj; const A: TArgs): TRef;
begin
  TVmSet(S).Discard(A.Arg(0));
  Result := VmCore.NoneO;
end;

{ _add_to_weak_set: add a weakref to O, with the destroy callback, to
  the set; the set is created when it is nil }
procedure AddToWeakSet(var SetR: TRef; O: TVmObj);
var
  Cb, Ref: TRef;
begin
  if SetR = nil then
    SetR := VmSeq.NewSet(False);
  Cb := VmCore.NewNative('_destroy', @AbcDestroy, mkOne, 1, 1,
    VmCore.Ob(SetR));
  Ref := VmTypes.NewWeakRef(VmCore.tyWeakRef, O, VmCore.Ob(Cb));
  TVmSet(VmCore.Ob(SetR)).Add(VmCore.Ob(Ref));
end;

{ compute_abstract_methods: set __abstractmethods__ of Self to the
  frozenset of its abstract method names }
procedure ComputeAbstractMethods(Self: TVmObj);
var
  Abstracts, Ns, Items, Bases, BaseAbs, Iter, Key, Value: TRef;
  ItemRefs, Pair: TRefs;
  I: Integer;
begin
  Abstracts := VmSeq.NewSet(True);
  { stage 1: the direct abstract methods. PyMapping_Items calls items()
    and makes a list of what it returns }
  Ns := VmCore.GetAttrS(Self, '__dict__');
  Items := VmCore.CallMethod(VmCore.Ob(Ns), 'items', []);
  ItemRefs := VmCore.ToRefs(VmCore.Ob(Items));
  for I := 0 to High(ItemRefs) do
  begin
    Pair := VmCore.ToRefsMsg(VmCore.Ob(ItemRefs[I]),
      'items() returned non-iterable');
    if Length(Pair) <> 2 then
      raise VmCore.TypeErr('items() returned item which size is not 2');
    Key := Pair[0];
    Value := Pair[1];
    if VmTypes.IsAbstract(VmCore.Ob(Value)) then
      TVmSet(VmCore.Ob(Abstracts)).Add(VmCore.Ob(Key));
  end;
  { stage 2: the inherited abstract methods }
  Bases := VmCore.GetAttrS(Self, '__bases__');
  if not VmCore.IsTuple(VmCore.Ob(Bases)) then
    raise VmCore.TypeErr('__bases__ is not tuple');
  for I := 0 to TVmTuple(VmCore.Ob(Bases)).Count - 1 do
  begin
    BaseAbs := VmCore.TryAttrS(VmCore.Ob(TVmTuple(VmCore.Ob(Bases)).A[I]),
      '__abstractmethods__');
    if BaseAbs = nil then
      Continue;
    Iter := VmCore.Iter(VmCore.Ob(BaseAbs));
    while True do
    begin
      Key := VmCore.IterNext(VmCore.Ob(Iter));
      if Key = nil then
        Break;
      Value := VmCore.TryAttrS(Self, VmCore.SRef(Key));
      if Value = nil then
        Continue;
      if VmTypes.IsAbstract(VmCore.Ob(Value)) then
        TVmSet(VmCore.Ob(Abstracts)).Add(VmCore.Ob(Key));
    end;
  end;
  VmCore.SetAttrS(Self, '__abstractmethods__', VmCore.Ob(Abstracts));
end;

{ the collection flags of _abc.c: Py_TPFLAGS_SEQUENCE is 32 and
  Py_TPFLAGS_MAPPING is 64 }
const
  AbcSeqFlag = 32;
  AbcMapFlag = 64;

{ set_collection_flag_recursive }
procedure SetCollectionFlagRec(Child: TVmType; Flag: TTypeFlag);
var
  I: Integer;
begin
  if (tfImmutable in Child.Flags) or
    (Child.Flags * [tfSequence, tfMapping] = [Flag]) then
    Exit;
  Child.Flags := Child.Flags - [tfSequence, tfMapping] + [Flag];
  for I := 0 to High(Child.Subs) do
    SetCollectionFlagRec(Child.Subs[I], Flag);
end;

{ _abc._abc_init }
function AbcInit(S: TVmObj; const A: TArgs): TRef;
var
  Self, Data: TVmObj;
  Flags: TVmObj;
  Val: Int64;
begin
  Self := A.Arg(0);
  ComputeAbstractMethods(Self);
  Data := VmCore.Ob(AbcDataNew(tyAbcData, NoArgs));
  VmCore.SetAttrS(Self, '_abc_impl', Data);
  { the collection flags that __abc_tpflags__ asks for }
  if Self is TVmType then
  begin
    Flags := TVmType(Self).Dict.GetS('__abc_tpflags__');
    if Flags <> nil then
    begin
      if Flags.Typ = VmCore.tyInt then
      begin
        Val := VmCore.IntVal(Flags);
        if (Val and (AbcSeqFlag or AbcMapFlag)) =
          (AbcSeqFlag or AbcMapFlag) then
          raise VmCore.TypeErr('__abc_tpflags__ cannot be both ' +
            'Py_TPFLAGS_SEQUENCE and Py_TPFLAGS_MAPPING');
        if (Val and AbcSeqFlag) <> 0 then
          TVmType(Self).Flags := TVmType(Self).Flags + [tfSequence];
        if (Val and AbcMapFlag) <> 0 then
          TVmType(Self).Flags := TVmType(Self).Flags + [tfMapping];
      end;
      TVmType(Self).Dict.DelS('__abc_tpflags__');
    end;
  end;
  Result := VmCore.NoneO;
end;

{ _abc._abc_register }
function AbcRegister(S: TVmObj; const A: TArgs): TRef;
var
  Self, Sub: TVmObj;
  Impl: TVmAbcData;
begin
  Self := A.Arg(0);
  Sub := A.Arg(1);
  if not (Sub is TVmType) then
    raise VmCore.TypeErr('Can only register classes');
  if VmCore.IsSubclass(Sub, Self) then
    Exit(Sub);
  { the cycle test comes after the subclass test, as in C }
  if VmCore.IsSubclass(Self, Sub) then
    raise VmCore.ErrOf(VmCore.exRuntimeError,
      'Refusing to create an inheritance cycle');
  Impl := AbcImpl(Self);
  AddToWeakSet(Impl.Registry, Sub);
  { invalidate the negative caches }
  Inc(AbcCounter);
  if Self is TVmType then
  begin
    if tfSequence in TVmType(Self).Flags then
      SetCollectionFlagRec(TVmType(Sub), tfSequence)
    else if tfMapping in TVmType(Self).Flags then
      SetCollectionFlagRec(TVmType(Sub), tfMapping);
  end;
  Result := Sub;
end;

{ _abc._abc_instancecheck }
function AbcInstancecheck(S: TVmObj; const A: TArgs): TRef;
var
  Self, Inst, Subclass, Subtype: TVmObj;
  Impl: TVmAbcData;
  Res: TRef;
begin
  Self := A.Arg(0);
  Inst := A.Arg(1);
  Impl := AbcImpl(Self);
  Subclass := VmCore.Ob(VmCore.GetAttrS(Inst, '__class__'));
  if InWeakSet(Impl.Cache, Subclass) > 0 then
    Exit(VmCore.NewBool(True));
  Subtype := Inst.Typ;
  if Subtype = Subclass then
  begin
    if Impl.NegVersion = AbcCounter then
      if InWeakSet(Impl.NegCache, Subclass) > 0 then
        Exit(VmCore.NewBool(False));
    Exit(VmCore.CallMethod(Self, '__subclasscheck__', [Subclass]));
  end;
  Res := VmCore.CallMethod(Self, '__subclasscheck__', [Subclass]);
  if not VmCore.Truth(VmCore.Ob(Res)) then
    Res := VmCore.CallMethod(Self, '__subclasscheck__', [Subtype]);
  Result := Res;
end;

{ subclasscheck_check_registry: 1 when the result is set, 0 when not }
function AbcCheckRegistry(Impl: TVmAbcData; Sub: TVmObj;
  out Res: TRef): Integer;
var
  Keys: TRefs;
  Pos: Int64;
  K, RKey: TVmObj;
  N, I: Integer;
begin
  Result := 0;
  Res := nil;
  { the fast path: Sub is directly in the registry }
  if InWeakSet(Impl.Registry, Sub) > 0 then
  begin
    Res := VmCore.NewBool(True);
    Exit(1);
  end;
  if (Impl.Registry = nil) or
    (TVmSet(VmCore.Ob(Impl.Registry)).Used = 0) then
    Exit;
  { a snapshot, because a weakref callback may change the set }
  Keys := nil;
  N := 0;
  Pos := 0;
  K := nil;
  while TVmSet(VmCore.Ob(Impl.Registry)).Next(Pos, K) do
  begin
    SetLength(Keys, N + 1);
    Keys[N] := K;
    Inc(N);
  end;
  for I := 0 to N - 1 do
  begin
    K := VmCore.Ob(Keys[I]);
    if not (K is TVmWeak) then
      raise VmCore.SystemErr('bad argument to internal function');
    RKey := TVmWeak(K).Target;
    if RKey = nil then
      Continue;
    if VmCore.IsSubclass(Sub, RKey) then
    begin
      AddToWeakSet(Impl.Cache, Sub);
      Res := VmCore.NewBool(True);
      Exit(1);
    end;
  end;
end;

{ _abc._abc_subclasscheck }
function AbcSubclasscheck(S: TVmObj; const A: TArgs): TRef;
var
  Self, Sub: TVmObj;
  Impl: TVmAbcData;
  Ok, Res, Subclasses, Mro: TRef;
  L: TVmList;
  I: Integer;
begin
  Self := A.Arg(0);
  Sub := A.Arg(1);
  if not (Sub is TVmType) then
    raise VmCore.TypeErr('issubclass() arg 1 must be a class');
  Impl := AbcImpl(Self);
  { 1. the cache }
  if InWeakSet(Impl.Cache, Sub) > 0 then
    Exit(VmCore.NewBool(True));
  { 2. the negative cache, which may have to be invalidated }
  if Impl.NegVersion < AbcCounter then
  begin
    if Impl.NegCache <> nil then
      TVmSet(VmCore.Ob(Impl.NegCache)).Clear;
    Impl.NegVersion := AbcCounter;
  end
  else if InWeakSet(Impl.NegCache, Sub) > 0 then
    Exit(VmCore.NewBool(False));
  { 3. the subclass hook }
  Ok := VmCore.CallMethod(Self, '__subclasshook__', [Sub]);
  if VmCore.Ob(Ok) = VmCore.TrueO then
  begin
    AddToWeakSet(Impl.Cache, Sub);
    Exit(VmCore.NewBool(True));
  end;
  if VmCore.Ob(Ok) = VmCore.FalseO then
  begin
    AddToWeakSet(Impl.NegCache, Sub);
    Exit(VmCore.NewBool(False));
  end;
  if VmCore.Ob(Ok) <> VmCore.NotImplO then
    raise VmCore.ErrOf(VmCore.exAssertionError, '__subclasshook__ must ' +
      'return either False, True, or NotImplemented');
  { 4. a direct subclass }
  Mro := TVmType(Sub).MroRef;
  for I := 0 to TVmTuple(VmCore.Ob(Mro)).Count - 1 do
    if VmCore.Ob(TVmTuple(VmCore.Ob(Mro)).A[I]) = Self then
    begin
      AddToWeakSet(Impl.Cache, Sub);
      Exit(VmCore.NewBool(True));
    end;
  { 5. a subclass of a registered class }
  if AbcCheckRegistry(Impl, Sub, Res) <> 0 then
    Exit(Res);
  { 6. a subclass of a subclass }
  Subclasses := VmCore.CallMethod(Self, '__subclasses__', []);
  if not VmCore.IsList(VmCore.Ob(Subclasses)) then
    raise VmCore.TypeErr('__subclasses__() must return a list');
  L := VmCore.ListOfRef(VmCore.Ob(Subclasses));
  for I := 0 to L.Count - 1 do
    if VmCore.IsSubclass(Sub, VmCore.Ob(L.A[I])) then
    begin
      AddToWeakSet(Impl.Cache, Sub);
      Exit(VmCore.NewBool(True));
    end;
  { no dice; update the negative cache }
  AddToWeakSet(Impl.NegCache, Sub);
  Result := VmCore.NewBool(False);
end;

{ _abc._reset_registry }
function AbcResetRegistry(S: TVmObj; const A: TArgs): TRef;
var
  Impl: TVmAbcData;
begin
  Impl := AbcImpl(A.Arg(0));
  if Impl.Registry <> nil then
    TVmSet(VmCore.Ob(Impl.Registry)).Clear;
  Result := VmCore.NoneO;
end;

{ _abc._reset_caches }
function AbcResetCaches(S: TVmObj; const A: TArgs): TRef;
var
  Impl: TVmAbcData;
begin
  Impl := AbcImpl(A.Arg(0));
  if Impl.Cache <> nil then
    TVmSet(VmCore.Ob(Impl.Cache)).Clear;
  if Impl.NegCache <> nil then
    TVmSet(VmCore.Ob(Impl.NegCache)).Clear;
  Result := VmCore.NoneO;
end;

{ a shallow copy of a set, or an empty set when it is nil }
function CopySet(SetR: TRef): TRef;
begin
  if SetR = nil then
    Result := VmSeq.NewSet(False)
  else
    Result := VmSeq.SetOf(VmCore.Ob(SetR), False);
end;

{ _abc._get_dump }
function AbcGetDump(S: TVmObj; const A: TArgs): TRef;
var
  Impl: TVmAbcData;
  R: TRefs;
begin
  Impl := AbcImpl(A.Arg(0));
  SetLength(R, 4);
  R[0] := CopySet(Impl.Registry);
  R[1] := CopySet(Impl.Cache);
  R[2] := CopySet(Impl.NegCache);
  R[3] := VmCore.NewInt(Int64(Impl.NegVersion));
  Result := VmCore.NewTuple(R);
end;

{ _abc.get_cache_token }
function AbcGetCacheToken(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(Int64(AbcCounter));
end;

function MakeAbc: TRef;
var
  M: TRef;
  Mo: TVmObj;
begin
  M := VmTypes.NewModule('_abc');
  Mo := VmCore.Ob(M);
  VmCore.InstDict(Mo).PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    'Module contains faster C implementation of abc.ABCMeta')));
  VmTypes.AddFunc(Mo, 'get_cache_token', @AbcGetCacheToken, mkNoArgs);
  VmTypes.AddFunc(Mo, '_abc_init', @AbcInit, mkOne);
  VmTypes.AddFunc(Mo, '_reset_registry', @AbcResetRegistry, mkOne);
  VmTypes.AddFunc(Mo, '_reset_caches', @AbcResetCaches, mkOne);
  VmTypes.AddFunc(Mo, '_get_dump', @AbcGetDump, mkOne);
  VmTypes.AddFunc(Mo, '_abc_register', @AbcRegister, mkPos, 2, 2);
  VmTypes.AddFunc(Mo, '_abc_instancecheck', @AbcInstancecheck, mkPos, 2, 2);
  VmTypes.AddFunc(Mo, '_abc_subclasscheck', @AbcSubclasscheck, mkPos, 2, 2);
  Result := M;
end;

{ ---- _weakref ---- }

{ _weakref.getweakrefcount }
function WeakGetCount(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
  W: TVmWeak;
  N: Integer;
begin
  O := A.Arg(0);
  N := 0;
  if tfWeak in O.Typ.Flags then
  begin
    W := O.FWeak;
    while W <> nil do
    begin
      Inc(N);
      W := W.NextW;
    end;
  end;
  Result := VmCore.NewInt(N);
end;

{ _weakref._remove_dead_weakref }
function WeakRemoveDead(S: TVmObj; const A: TArgs): TRef;
var
  Dct, Key, V: TVmObj;
begin
  Dct := A.Arg(0);
  Key := A.Arg(1);
  if not VmCore.IsDict(Dct) then
    raise VmCore.TypeErr('_remove_dead_weakref() argument 1 must be ' +
      'dict, not ' + Dct.Typ.Name);
  V := TVmDict(Dct).Get(Key);
  if V = nil then
    { the KeyError is cleared, as in C }
    Exit(VmCore.NoneO);
  if not (V is TVmWeak) then
    raise VmCore.TypeErr('not a weakref');
  if TVmWeak(V).Target = nil then
    TVmDict(Dct).Del(Key);
  Result := VmCore.NoneO;
end;

{ _weakref.getweakrefs }
function WeakGetRefs(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
  W: TVmWeak;
  R: TRef;
  L: TVmList;
begin
  O := A.Arg(0);
  R := VmCore.NewList;
  L := VmCore.ListOfRef(VmCore.Ob(R));
  if tfWeak in O.Typ.Flags then
  begin
    W := O.FWeak;
    while W <> nil do
    begin
      L.Append(W);
      W := W.NextW;
    end;
  end;
  Result := R;
end;

{ _weakref.proxy: PyWeakref_NewProxy }
function WeakProxy(S: TVmObj; const A: TArgs): TRef;
var
  O, Cb: TVmObj;
  T: TVmType;
begin
  O := A.Arg(0);
  Cb := nil;
  if A.N > 1 then
    Cb := A.Arg(1);
  if VmCore.Callable(O) then
    T := VmTypes.tyWeakCallableProxy
  else
    T := VmTypes.tyWeakProxy;
  Result := VmTypes.NewWeakRef(T, O, Cb);
end;

function MakeWeakref: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
begin
  M := VmTypes.NewModule('_weakref');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    'Weak-reference support module.')));
  VmTypes.AddFunc(Mo, 'getweakrefcount', @WeakGetCount, mkOne);
  VmTypes.AddFunc(Mo, '_remove_dead_weakref', @WeakRemoveDead, mkPos, 2, 2);
  VmTypes.AddFunc(Mo, 'getweakrefs', @WeakGetRefs, mkOne);
  VmTypes.AddFunc(Mo, 'proxy', @WeakProxy, mkPos, 1, 2);
  D.PutS('ref', VmCore.tyWeakRef);
  D.PutS('ReferenceType', VmCore.tyWeakRef);
  D.PutS('ProxyType', VmTypes.tyWeakProxy);
  D.PutS('CallableProxyType', VmTypes.tyWeakCallableProxy);
  Result := M;
end;

{ ---- atexit ---- }

type
  { one registered exit function; Func is nil when unregister has
    removed it, and the slot stays, as the NULL entries of C }
  TAtexitCb = record
    Func, Args, Kw: TRef;
  end;

var
  { the callbacks of the interpreter state }
  AtexitCbs: array of TAtexitCb;

{ atexit.register }
function AtRegister(S: TVmObj; const A: TArgs): TRef;
var
  Func: TVmObj;
  R: TRefs;
  Kw: TRef;
  I, N: Integer;
begin
  if A.N = 0 then
    raise VmCore.TypeErr('register() takes at least 1 argument (0 given)');
  Func := A.Arg(0);
  if not VmCore.Callable(Func) then
    raise VmCore.TypeErr('the first argument must be callable');
  SetLength(R, A.N - 1);
  for I := 1 to A.N - 1 do
    R[I - 1] := A.Arg(I);
  Kw := nil;
  if A.NKw > 0 then
  begin
    Kw := VmCore.NewDict;
    for I := 0 to A.NKw - 1 do
      VmCore.DictOf(Kw).PutS(VmCore.SOf(A.Kw.Item(I)), A.Arg(A.N + I));
  end;
  N := Length(AtexitCbs);
  SetLength(AtexitCbs, N + 1);
  AtexitCbs[N].Func := Func;
  AtexitCbs[N].Args := VmCore.NewTuple(R);
  AtexitCbs[N].Kw := Kw;
  Result := Func;
end;

{ atexit.unregister }
function AtUnregister(S: TVmObj; const A: TArgs): TRef;
var
  Func: TVmObj;
  R: TRef;
  I: Integer;
begin
  Func := A.Arg(0);
  for I := 0 to High(AtexitCbs) do
    if AtexitCbs[I].Func <> nil then
    begin
      R := VmCore.RichCompare(VmCore.Ob(AtexitCbs[I].Func), Func, opEq);
      if VmCore.Truth(VmCore.Ob(R)) then
      begin
        AtexitCbs[I].Func := nil;
        AtexitCbs[I].Args := nil;
        AtexitCbs[I].Kw := nil;
      end;
    end;
  Result := VmCore.NoneO;
end;

{ atexit_callfuncs: call the functions in reverse order, and clear }
procedure AtCallFuncs;
var
  I: Integer;
  F: TRef;
begin
  for I := High(AtexitCbs) downto 0 do
    if AtexitCbs[I].Func <> nil then
    begin
      { the call itself may unregister the function, so keep a
        reference to it }
      F := AtexitCbs[I].Func;
      try
        VmCore.CallEx(VmCore.Ob(F), VmCore.Ob(AtexitCbs[I].Args),
          VmCore.Ob(AtexitCbs[I].Kw));
      except
        on E: EVmError do
          if Assigned(VmCore.Unraisable) then
            VmCore.Unraisable(VmCore.Ob(E.Val), 'in atexit callback',
              VmCore.Ob(F))
          else
            Write(StdErr, 'Exception ignored in atexit callback: ',
              VmExc.ExceptionText(VmCore.Ob(E.Val)), LineEnding);
      end;
    end;
  SetLength(AtexitCbs, 0);
end;

{ atexit._run_exitfuncs }
function AtRunExitFuncs(S: TVmObj; const A: TArgs): TRef;
begin
  AtCallFuncs;
  Result := VmCore.NoneO;
end;

procedure RunExitFuncs;
begin
  AtCallFuncs;
end;

{ atexit._clear }
function AtClear(S: TVmObj; const A: TArgs): TRef;
begin
  SetLength(AtexitCbs, 0);
  Result := VmCore.NoneO;
end;

{ atexit._ncallbacks: the high-water mark, holes included, as in C }
function AtNCallbacks(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(Length(AtexitCbs));
end;

function MakeAtexit: TRef;
var
  M: TRef;
  Mo: TVmObj;
begin
  M := VmTypes.NewModule('atexit');
  Mo := VmCore.Ob(M);
  VmCore.InstDict(Mo).PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    'allow programmer to define multiple exit functions to be executed' +
    #10 + 'upon normal program termination.' + #10 + #10 +
    'Two public functions, register and unregister, are defined.' + #10)));
  VmTypes.AddFunc(Mo, 'register', @AtRegister, mkAny);
  VmTypes.AddFunc(Mo, '_clear', @AtClear, mkNoArgs);
  VmTypes.AddFunc(Mo, 'unregister', @AtUnregister, mkOne);
  VmTypes.AddFunc(Mo, '_run_exitfuncs', @AtRunExitFuncs, mkNoArgs);
  VmTypes.AddFunc(Mo, '_ncallbacks', @AtNCallbacks, mkNoArgs);
  Result := M;
end;

{ ---- gc ---- }

type
  { the per-generation statistics of gc.get_stats; VmCore does not keep
    them, so only the collections that run through gc.collect are
    counted }
  TGcStat = record
    Collections, Collected, Uncollectable: Int64;
  end;

  { the visitor that looks for the targets among the traversed
    references }
  TRefSearch = class
    Targets: TRefs;
    Found: Boolean;
    procedure Visit(O: TVmObj);
  end;

  { the visitor that appends everything traversed to a list }
  TReferentCollect = class
    Result: TVmList;
    procedure Visit(O: TVmObj);
  end;

  { the data of the GcEach callback of get_referrers }
  TReferrersData = record
    Search: TRefSearch;
    Args, Result: TVmObj;
  end;
  PReferrersData = ^TReferrersData;

var
  GcStats: array[0..2] of TGcStat;
  GcDebug: Integer = 0;
  { the list gc.callbacks; the collector of VmCore never calls it }
  GcCallbacks: TRef;

procedure TRefSearch.Visit(O: TVmObj);
var
  I: Integer;
begin
  { Py_VISIT never passes NULL, so nil is skipped }
  if O = nil then
    Exit;
  for I := 0 to High(Targets) do
    if O = VmCore.Ob(Targets[I]) then
    begin
      Found := True;
      Exit;
    end;
end;

procedure TReferentCollect.Visit(O: TVmObj);
begin
  { Py_VISIT never passes NULL, so nil is skipped }
  if O <> nil then
    Result.Append(O);
end;

function GcEnable(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.GcEnabled := True;
  Result := VmCore.NoneO;
end;

function GcDisable(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.GcEnabled := False;
  Result := VmCore.NoneO;
end;

function GcIsEnabled(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(VmCore.GcEnabled);
end;

{ gc.collect }
function GcCollectFn(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Gen, N: Integer;
begin
  P := VmCore.ParseKw('collect', A, ['generation'], 0);
  Gen := 2;
  if P[0] <> nil then
    Gen := ArgCInt(P[0]);
  if (Gen < 0) or (Gen > 2) then
    raise VmCore.ValueErr('invalid generation');
  N := VmCore.GcCollect(Gen);
  Inc(GcStats[Gen].Collections);
  Inc(GcStats[Gen].Collected, N);
  Result := VmCore.NewInt(N);
end;

{ gc.set_debug }
function GcSetDebug(S: TVmObj; const A: TArgs): TRef;
begin
  GcDebug := ArgCInt(A.Arg(0));
  Result := VmCore.NoneO;
end;

function GcGetDebug(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(GcDebug);
end;

{ an argument of the PyArg_ParseTuple converter i, with its overflow
  messages }
function ArgParseInt(O: TVmObj): Integer;
var
  R: TRef;
  V: TVmInt;
begin
  R := VmCore.Index(O);
  V := TVmInt(VmCore.Ob(R));
  if V.IsBig then
  begin
    if V.Big.Negative then
      raise VmCore.OverflowErr('signed integer is less than minimum')
    else
      raise VmCore.OverflowErr('signed integer is greater than maximum');
  end;
  if V.V > MaxInt then
    raise VmCore.OverflowErr('signed integer is greater than maximum');
  if V.V < -MaxInt - 1 then
    raise VmCore.OverflowErr('signed integer is less than minimum');
  Result := Integer(V.V);
end;

{ gc.set_threshold: PyArg_ParseTuple with "i|ii:set_threshold" }
function GcSetThreshold(S: TVmObj; const A: TArgs): TRef;
var
  I: Integer;
begin
  VmCore.CheckNoKw('set_threshold', A);
  ArgCount('set_threshold', A.N, 1, 3);
  for I := 0 to A.N - 1 do
    VmCore.GcThreshold[I] := ArgParseInt(A.Arg(I));
  Result := VmCore.NoneO;
end;

function GcGetThreshold(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Tuple3(
    VmCore.Ob(VmCore.NewInt(VmCore.GcThreshold[0])),
    VmCore.Ob(VmCore.NewInt(VmCore.GcThreshold[1])),
    VmCore.Ob(VmCore.NewInt(VmCore.GcThreshold[2])));
end;

function GcGetCount(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Tuple3(
    VmCore.Ob(VmCore.NewInt(VmCore.GcCounts[0])),
    VmCore.Ob(VmCore.NewInt(VmCore.GcCounts[1])),
    VmCore.Ob(VmCore.NewInt(VmCore.GcCounts[2])));
end;

{ append every tracked object to the list that Data points to, but not
  the list itself }
procedure GcCollectObj(O: TVmObj; Data: Pointer);
var
  L: TVmList;
begin
  L := TVmList(Data);
  if O <> L then
    L.Append(O);
end;

{ gc.get_objects: the generation is validated, but the collector of
  VmCore does not expose its generations, so all tracked objects are
  returned whatever it is }
function GcGetObjects(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Gen: Int64;
  R: TRef;
begin
  P := VmCore.ParseKw('get_objects', A, ['generation'], 0);
  Gen := -1;
  if P[0] <> nil then
    if P[0] = VmCore.NoneO then
      Gen := -1
    else if P[0] is TVmInt then
      Gen := ArgSSize(P[0])
    else
      raise VmCore.TypeErr(Format('argument should be integer or None, ' +
        'not ''%s''', [P[0].Typ.Name]));
  AuditEvent('gc.get_objects', [VmCore.NewInt(Gen)]);
  if Gen <> -1 then
  begin
    if Gen >= 3 then
      raise VmCore.ValueErr(Format('generation parameter must be less ' +
        'than the number of available generations (%d)', [3]));
    if Gen < 0 then
      raise VmCore.ValueErr('generation parameter cannot be negative');
  end;
  R := VmCore.NewList;
  VmCore.GcEach(@GcCollectObj, Pointer(VmCore.ListOfRef(VmCore.Ob(R))));
  Result := R;
end;

{ gc.get_stats }
function GcGetStats(S: TVmObj; const A: TArgs): TRef;
var
  R, D: TRef;
  L: TVmList;
  I: Integer;
begin
  R := VmCore.NewList;
  L := VmCore.ListOfRef(VmCore.Ob(R));
  for I := 0 to 2 do
  begin
    D := VmCore.NewDict;
    VmCore.DictOf(D).PutS('collections',
      VmCore.Ob(VmCore.NewInt(GcStats[I].Collections)));
    VmCore.DictOf(D).PutS('collected',
      VmCore.Ob(VmCore.NewInt(GcStats[I].Collected)));
    VmCore.DictOf(D).PutS('uncollectable',
      VmCore.Ob(VmCore.NewInt(GcStats[I].Uncollectable)));
    L.Append(VmCore.Ob(D));
  end;
  Result := R;
end;

function GcIsTracked(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(A.Arg(0).Tracked);
end;

function GcIsFinalized(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(A.Arg(0).FFinalized);
end;

{ the GcEach callback of get_referrers }
procedure GcReferrerObj(O: TVmObj; Data: Pointer);
var
  D: PReferrersData;
  Sch: TRefSearch;
  V: TVisit;
begin
  D := PReferrersData(Data);
  if (O = D^.Args) or (O = D^.Result) then
    Exit;
  Sch := D^.Search;
  Sch.Found := False;
  V := @Sch.Visit;
  O.Traverse(V);
  if Sch.Found then
    TVmList(D^.Result).Append(O);
end;

{ gc.get_referrers }
function GcGetReferrers(S: TVmObj; const A: TArgs): TRef;
var
  ArgsT, R: TRef;
  Refs: TRefs;
  I: Integer;
  Search: TRefSearch;
  D: TReferrersData;
begin
  if A.NKw > 0 then
    VmCore.CheckNoKw('get_referrers', A);
  SetLength(Refs, A.N);
  for I := 0 to A.N - 1 do
    Refs[I] := A.Arg(I);
  ArgsT := VmCore.NewTuple(Refs);
  AuditEvent('gc.get_referrers', [ArgsT]);
  R := VmCore.NewList;
  Search := TRefSearch.Create;
  try
    Search.Targets := Refs;
    D.Search := Search;
    D.Args := VmCore.Ob(ArgsT);
    D.Result := VmCore.Ob(R);
    VmCore.GcEach(@GcReferrerObj, @D);
  finally
    Search.Free;
  end;
  Result := R;
end;

{ gc.get_referents }
function GcGetReferents(S: TVmObj; const A: TArgs): TRef;
var
  ArgsT, R: TRef;
  Refs: TRefs;
  I: Integer;
  Coll: TReferentCollect;
  V: TVisit;
begin
  if A.NKw > 0 then
    VmCore.CheckNoKw('get_referents', A);
  SetLength(Refs, A.N);
  for I := 0 to A.N - 1 do
    Refs[I] := A.Arg(I);
  ArgsT := VmCore.NewTuple(Refs);
  AuditEvent('gc.get_referents', [ArgsT]);
  R := VmCore.NewList;
  Coll := TReferentCollect.Create;
  try
    Coll.Result := VmCore.ListOfRef(VmCore.Ob(R));
    V := @Coll.Visit;
    for I := 0 to A.N - 1 do
      A.Arg(I).Traverse(V);
  finally
    Coll.Free;
  end;
  Result := R;
end;

{ gc.freeze and gc.unfreeze: there is no permanent generation }
function GcFreeze(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NoneO;
end;

function GcUnfreeze(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NoneO;
end;

function GcGetFreezeCount(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(0);
end;

const
  GcDoc = 'This module provides access to the garbage collector for ' +
    'reference cycles.' + #10 + #10 +
    'enable() -- Enable automatic garbage collection.' + #10 +
    'disable() -- Disable automatic garbage collection.' + #10 +
    'isenabled() -- Returns true if automatic collection is enabled.' +
    #10 +
    'collect() -- Do a full collection right now.' + #10 +
    'get_count() -- Return the current collection counts.' + #10 +
    'get_stats() -- Return list of dictionaries containing per-generation ' +
    'stats.' + #10 +
    'set_debug() -- Set debugging flags.' + #10 +
    'get_debug() -- Get debugging flags.' + #10 +
    'set_threshold() -- Set the collection thresholds.' + #10 +
    'get_threshold() -- Return the current the collection thresholds.' +
    #10 +
    'get_objects() -- Return a list of all objects tracked by the ' +
    'collector.' + #10 +
    'is_tracked() -- Returns true if a given object is tracked.' + #10 +
    'is_finalized() -- Returns true if a given object has been already ' +
    'finalized.' + #10 +
    'get_referrers() -- Return the list of objects that refer to an ' +
    'object.' + #10 +
    'get_referents() -- Return the list of objects that an object ' +
    'refers to.' + #10 +
    'freeze() -- Freeze all tracked objects and ignore them for future ' +
    'collections.' + #10 +
    'unfreeze() -- Unfreeze all objects in the permanent generation.' +
    #10 +
    'get_freeze_count() -- Return the number of objects in the ' +
    'permanent generation.' + #10;

function MakeGc: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
begin
  M := VmTypes.NewModule('gc');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(GcDoc)));
  VmTypes.AddFunc(Mo, 'enable', @GcEnable, mkNoArgs);
  VmTypes.AddFunc(Mo, 'disable', @GcDisable, mkNoArgs);
  VmTypes.AddFunc(Mo, 'isenabled', @GcIsEnabled, mkNoArgs);
  VmTypes.AddFunc(Mo, 'set_debug', @GcSetDebug, mkOne);
  VmTypes.AddFunc(Mo, 'get_debug', @GcGetDebug, mkNoArgs);
  VmTypes.AddFunc(Mo, 'get_count', @GcGetCount, mkNoArgs);
  VmTypes.AddFunc(Mo, 'set_threshold', @GcSetThreshold, mkAny);
  VmTypes.AddFunc(Mo, 'get_threshold', @GcGetThreshold, mkNoArgs);
  VmTypes.AddFunc(Mo, 'collect', @GcCollectFn, mkAny);
  VmTypes.AddFunc(Mo, 'get_objects', @GcGetObjects, mkAny);
  VmTypes.AddFunc(Mo, 'get_stats', @GcGetStats, mkNoArgs);
  VmTypes.AddFunc(Mo, 'is_tracked', @GcIsTracked, mkOne);
  VmTypes.AddFunc(Mo, 'is_finalized', @GcIsFinalized, mkOne);
  VmTypes.AddFunc(Mo, 'get_referrers', @GcGetReferrers, mkAny);
  VmTypes.AddFunc(Mo, 'get_referents', @GcGetReferents, mkAny);
  VmTypes.AddFunc(Mo, 'freeze', @GcFreeze, mkNoArgs);
  VmTypes.AddFunc(Mo, 'unfreeze', @GcUnfreeze, mkNoArgs);
  VmTypes.AddFunc(Mo, 'get_freeze_count', @GcGetFreezeCount, mkNoArgs);
  if VmCore.GcGarbage = nil then
    VmCore.GcGarbage := VmCore.NewList;
  D.PutS('garbage', VmCore.Ob(VmCore.GcGarbage));
  GcCallbacks := VmCore.NewList;
  D.PutS('callbacks', VmCore.Ob(GcCallbacks));
  D.PutS('DEBUG_STATS', VmCore.Ob(VmCore.NewInt(1)));
  D.PutS('DEBUG_COLLECTABLE', VmCore.Ob(VmCore.NewInt(2)));
  D.PutS('DEBUG_UNCOLLECTABLE', VmCore.Ob(VmCore.NewInt(4)));
  D.PutS('DEBUG_SAVEALL', VmCore.Ob(VmCore.NewInt(32)));
  D.PutS('DEBUG_LEAK', VmCore.Ob(VmCore.NewInt(38)));
  Result := M;
end;

{ ---- errno ---- }

type
  TErrnoEntry = record
    Name: string;
    Code: Integer;
  end;

const
  { the error codes of errnomodule.c in the order of the C file, one
    table per system, with the values of that system; the names that
    the system does not have are left out, as the #ifdefs of the C
    file leave them out }
{$IFDEF WINDOWS}
  { the error codes of errnomodule.c in the order of the C file, with
    the values of Windows: the names of the C runtime, the socket
    names with their WSA codes, as the #undefs of the C file give
    them, and the WSA names that winsock2.h defines }
  ErrnoTable: array[0..121] of TErrnoEntry = (
    (Name: 'ENODEV'; Code: 19),
    (Name: 'EHOSTUNREACH'; Code: 10065),
    (Name: 'ENOTBLK'; Code: 15),
    (Name: 'ENOSYS'; Code: 40),
    (Name: 'EPIPE'; Code: 32),
    (Name: 'EINVAL'; Code: 22),
    (Name: 'EOVERFLOW'; Code: 132),
    (Name: 'EINTR'; Code: 4),
    (Name: 'EUSERS'; Code: 10068),
    (Name: 'ENOTEMPTY'; Code: 41),
    (Name: 'ENOBUFS'; Code: 10055),
    (Name: 'EREMOTE'; Code: 10071),
    (Name: 'ECHILD'; Code: 10),
    (Name: 'ELOOP'; Code: 10062),
    (Name: 'EXDEV'; Code: 18),
    (Name: 'E2BIG'; Code: 7),
    (Name: 'ESRCH'; Code: 3),
    (Name: 'EMSGSIZE'; Code: 10040),
    (Name: 'EAFNOSUPPORT'; Code: 10047),
    (Name: 'EHOSTDOWN'; Code: 10064),
    (Name: 'EPFNOSUPPORT'; Code: 10046),
    (Name: 'ENOPROTOOPT'; Code: 10042),
    (Name: 'EBUSY'; Code: 16),
    (Name: 'EWOULDBLOCK'; Code: 10035),
    (Name: 'EISCONN'; Code: 10056),
    (Name: 'ESHUTDOWN'; Code: 10058),
    (Name: 'EBADF'; Code: 9),
    (Name: 'EIO'; Code: 5),
    (Name: 'EPROTOTYPE'; Code: 10041),
    (Name: 'ENOSPC'; Code: 28),
    (Name: 'ENOEXEC'; Code: 8),
    (Name: 'EALREADY'; Code: 10037),
    (Name: 'ENETDOWN'; Code: 10050),
    (Name: 'EACCES'; Code: 13),
    (Name: 'EILSEQ'; Code: 42),
    (Name: 'ENOTDIR'; Code: 20),
    (Name: 'EPERM'; Code: 1),
    (Name: 'EDOM'; Code: 33),
    (Name: 'ECONNREFUSED'; Code: 10061),
    (Name: 'EISDIR'; Code: 21),
    (Name: 'EPROTONOSUPPORT'; Code: 10043),
    (Name: 'EROFS'; Code: 30),
    (Name: 'EADDRNOTAVAIL'; Code: 10049),
    (Name: 'ENFILE'; Code: 23),
    (Name: 'ESPIPE'; Code: 29),
    (Name: 'ENETRESET'; Code: 10052),
    (Name: 'ETIMEDOUT'; Code: 10060),
    (Name: 'ENOENT'; Code: 2),
    (Name: 'EEXIST'; Code: 17),
    (Name: 'EDQUOT'; Code: 10069),
    (Name: 'EFAULT'; Code: 14),
    (Name: 'EFBIG'; Code: 27),
    (Name: 'EDEADLK'; Code: 36),
    (Name: 'ENOTCONN'; Code: 10057),
    (Name: 'EDESTADDRREQ'; Code: 10039),
    (Name: 'ENOLCK'; Code: 39),
    (Name: 'ECONNABORTED'; Code: 10053),
    (Name: 'ENETUNREACH'; Code: 10051),
    (Name: 'ESTALE'; Code: 10070),
    (Name: 'ENOMEM'; Code: 12),
    (Name: 'ENOTSOCK'; Code: 10038),
    (Name: 'EMLINK'; Code: 31),
    (Name: 'ERANGE'; Code: 34),
    (Name: 'ECONNRESET'; Code: 10054),
    (Name: 'EADDRINUSE'; Code: 10048),
    (Name: 'EOPNOTSUPP'; Code: 10045),
    (Name: 'EAGAIN'; Code: 11),
    (Name: 'ENAMETOOLONG'; Code: 38),
    (Name: 'ENOTTY'; Code: 25),
    (Name: 'ESOCKTNOSUPPORT'; Code: 10044),
    (Name: 'ETOOMANYREFS'; Code: 10059),
    (Name: 'EMFILE'; Code: 24),
    (Name: 'EINPROGRESS'; Code: 10036),
    (Name: 'ENXIO'; Code: 6),
    (Name: 'WSAEHOSTDOWN'; Code: 10064),
    (Name: 'WSAENETDOWN'; Code: 10050),
    (Name: 'WSAENOTSOCK'; Code: 10038),
    (Name: 'WSAEHOSTUNREACH'; Code: 10065),
    (Name: 'WSAELOOP'; Code: 10062),
    (Name: 'WSAEMFILE'; Code: 10024),
    (Name: 'WSAESTALE'; Code: 10070),
    (Name: 'WSAVERNOTSUPPORTED'; Code: 10092),
    (Name: 'WSAENETUNREACH'; Code: 10051),
    (Name: 'WSAEPROCLIM'; Code: 10067),
    (Name: 'WSAEFAULT'; Code: 10014),
    (Name: 'WSANOTINITIALISED'; Code: 10093),
    (Name: 'WSAEUSERS'; Code: 10068),
    (Name: 'WSAENOPROTOOPT'; Code: 10042),
    (Name: 'WSAECONNABORTED'; Code: 10053),
    (Name: 'WSAENAMETOOLONG'; Code: 10063),
    (Name: 'WSAENOTEMPTY'; Code: 10066),
    (Name: 'WSAESHUTDOWN'; Code: 10058),
    (Name: 'WSAEAFNOSUPPORT'; Code: 10047),
    (Name: 'WSAETOOMANYREFS'; Code: 10059),
    (Name: 'WSAEACCES'; Code: 10013),
    (Name: 'WSABASEERR'; Code: 10000),
    (Name: 'WSAEMSGSIZE'; Code: 10040),
    (Name: 'WSAEBADF'; Code: 10009),
    (Name: 'WSAECONNRESET'; Code: 10054),
    (Name: 'WSAETIMEDOUT'; Code: 10060),
    (Name: 'WSAENOBUFS'; Code: 10055),
    (Name: 'WSAEDISCON'; Code: 10101),
    (Name: 'WSAEINTR'; Code: 10004),
    (Name: 'WSAEPROTOTYPE'; Code: 10041),
    (Name: 'WSAEADDRINUSE'; Code: 10048),
    (Name: 'WSAEADDRNOTAVAIL'; Code: 10049),
    (Name: 'WSAEALREADY'; Code: 10037),
    (Name: 'WSAEPROTONOSUPPORT'; Code: 10043),
    (Name: 'WSASYSNOTREADY'; Code: 10091),
    (Name: 'WSAEWOULDBLOCK'; Code: 10035),
    (Name: 'WSAEPFNOSUPPORT'; Code: 10046),
    (Name: 'WSAEOPNOTSUPP'; Code: 10045),
    (Name: 'WSAEISCONN'; Code: 10056),
    (Name: 'WSAEDQUOT'; Code: 10069),
    (Name: 'WSAENOTCONN'; Code: 10057),
    (Name: 'WSAEREMOTE'; Code: 10071),
    (Name: 'WSAEINVAL'; Code: 10022),
    (Name: 'WSAEINPROGRESS'; Code: 10036),
    (Name: 'WSAESOCKTNOSUPPORT'; Code: 10044),
    (Name: 'WSAEDESTADDRREQ'; Code: 10039),
    (Name: 'WSAECONNREFUSED'; Code: 10061),
    (Name: 'WSAENETRESET'; Code: 10052)
  );
{$ELSE}
{$IFDEF LINUX}
  { the error codes of errnomodule.c in the order of the C file, with
    the values of Linux (asm-generic) }
  ErrnoTable: array[0..132] of TErrnoEntry = (
    (Name: 'ENODEV'; Code: 19),
    (Name: 'ENOCSI'; Code: 50),
    (Name: 'EHOSTUNREACH'; Code: 113),
    (Name: 'ENOMSG'; Code: 42),
    (Name: 'EUCLEAN'; Code: 117),
    (Name: 'EL2NSYNC'; Code: 45),
    (Name: 'EL2HLT'; Code: 51),
    (Name: 'ENODATA'; Code: 61),
    (Name: 'ENOTBLK'; Code: 15),
    (Name: 'ENOSYS'; Code: 38),
    (Name: 'EPIPE'; Code: 32),
    (Name: 'EINVAL'; Code: 22),
    (Name: 'EOVERFLOW'; Code: 75),
    (Name: 'EADV'; Code: 68),
    (Name: 'EINTR'; Code: 4),
    (Name: 'EUSERS'; Code: 87),
    (Name: 'ENOTEMPTY'; Code: 39),
    (Name: 'ENOBUFS'; Code: 105),
    (Name: 'EPROTO'; Code: 71),
    (Name: 'EREMOTE'; Code: 66),
    (Name: 'ENAVAIL'; Code: 119),
    (Name: 'ECHILD'; Code: 10),
    (Name: 'ELOOP'; Code: 40),
    (Name: 'EXDEV'; Code: 18),
    (Name: 'E2BIG'; Code: 7),
    (Name: 'ESRCH'; Code: 3),
    (Name: 'EMSGSIZE'; Code: 90),
    (Name: 'EAFNOSUPPORT'; Code: 97),
    (Name: 'EBADR'; Code: 53),
    (Name: 'EHOSTDOWN'; Code: 112),
    (Name: 'EPFNOSUPPORT'; Code: 96),
    (Name: 'ENOPROTOOPT'; Code: 92),
    (Name: 'EBUSY'; Code: 16),
    (Name: 'EWOULDBLOCK'; Code: 11),
    (Name: 'EBADFD'; Code: 77),
    (Name: 'EDOTDOT'; Code: 73),
    (Name: 'EISCONN'; Code: 106),
    (Name: 'ENOANO'; Code: 55),
    (Name: 'ESHUTDOWN'; Code: 108),
    (Name: 'ECHRNG'; Code: 44),
    (Name: 'ELIBBAD'; Code: 80),
    (Name: 'ENONET'; Code: 64),
    (Name: 'EBADE'; Code: 52),
    (Name: 'EBADF'; Code: 9),
    (Name: 'EMULTIHOP'; Code: 72),
    (Name: 'EIO'; Code: 5),
    (Name: 'EUNATCH'; Code: 49),
    (Name: 'EPROTOTYPE'; Code: 91),
    (Name: 'ENOSPC'; Code: 28),
    (Name: 'ENOEXEC'; Code: 8),
    (Name: 'EALREADY'; Code: 114),
    (Name: 'ENETDOWN'; Code: 100),
    (Name: 'ENOTNAM'; Code: 118),
    (Name: 'EACCES'; Code: 13),
    (Name: 'ELNRNG'; Code: 48),
    (Name: 'EILSEQ'; Code: 84),
    (Name: 'ENOTDIR'; Code: 20),
    (Name: 'ENOTUNIQ'; Code: 76),
    (Name: 'EPERM'; Code: 1),
    (Name: 'EDOM'; Code: 33),
    (Name: 'EXFULL'; Code: 54),
    (Name: 'ECONNREFUSED'; Code: 111),
    (Name: 'EISDIR'; Code: 21),
    (Name: 'EPROTONOSUPPORT'; Code: 93),
    (Name: 'EROFS'; Code: 30),
    (Name: 'EADDRNOTAVAIL'; Code: 99),
    (Name: 'EIDRM'; Code: 43),
    (Name: 'ECOMM'; Code: 70),
    (Name: 'ESRMNT'; Code: 69),
    (Name: 'EREMOTEIO'; Code: 121),
    (Name: 'EL3RST'; Code: 47),
    (Name: 'EBADMSG'; Code: 74),
    (Name: 'ENFILE'; Code: 23),
    (Name: 'ELIBMAX'; Code: 82),
    (Name: 'ESPIPE'; Code: 29),
    (Name: 'ENOLINK'; Code: 67),
    (Name: 'ENETRESET'; Code: 102),
    (Name: 'ETIMEDOUT'; Code: 110),
    (Name: 'ENOENT'; Code: 2),
    (Name: 'EEXIST'; Code: 17),
    (Name: 'EDQUOT'; Code: 122),
    (Name: 'ENOSTR'; Code: 60),
    (Name: 'EBADSLT'; Code: 57),
    (Name: 'EBADRQC'; Code: 56),
    (Name: 'ELIBACC'; Code: 79),
    (Name: 'EFAULT'; Code: 14),
    (Name: 'EFBIG'; Code: 27),
    (Name: 'EDEADLK'; Code: 35),
    (Name: 'ENOTCONN'; Code: 107),
    (Name: 'EDESTADDRREQ'; Code: 89),
    (Name: 'ELIBSCN'; Code: 81),
    (Name: 'ENOLCK'; Code: 37),
    (Name: 'EISNAM'; Code: 120),
    (Name: 'ECONNABORTED'; Code: 103),
    (Name: 'ENETUNREACH'; Code: 101),
    (Name: 'ESTALE'; Code: 116),
    (Name: 'ENOSR'; Code: 63),
    (Name: 'ENOMEM'; Code: 12),
    (Name: 'ENOTSOCK'; Code: 88),
    (Name: 'ESTRPIPE'; Code: 86),
    (Name: 'EMLINK'; Code: 31),
    (Name: 'ERANGE'; Code: 34),
    (Name: 'ELIBEXEC'; Code: 83),
    (Name: 'EL3HLT'; Code: 46),
    (Name: 'ECONNRESET'; Code: 104),
    (Name: 'EADDRINUSE'; Code: 98),
    (Name: 'EOPNOTSUPP'; Code: 95),
    (Name: 'EREMCHG'; Code: 78),
    (Name: 'EAGAIN'; Code: 11),
    (Name: 'ENAMETOOLONG'; Code: 36),
    (Name: 'ENOTTY'; Code: 25),
    (Name: 'ERESTART'; Code: 85),
    (Name: 'ESOCKTNOSUPPORT'; Code: 94),
    (Name: 'ETIME'; Code: 62),
    (Name: 'EBFONT'; Code: 59),
    (Name: 'EDEADLOCK'; Code: 35),
    (Name: 'ETOOMANYREFS'; Code: 109),
    (Name: 'EMFILE'; Code: 24),
    (Name: 'ETXTBSY'; Code: 26),
    (Name: 'EINPROGRESS'; Code: 115),
    (Name: 'ENXIO'; Code: 6),
    (Name: 'ENOPKG'; Code: 65),
    (Name: 'ENOMEDIUM'; Code: 123),
    (Name: 'EMEDIUMTYPE'; Code: 124),
    (Name: 'ECANCELED'; Code: 125),
    (Name: 'ENOKEY'; Code: 126),
    (Name: 'EKEYEXPIRED'; Code: 127),
    (Name: 'EKEYREVOKED'; Code: 128),
    (Name: 'EKEYREJECTED'; Code: 129),
    (Name: 'EOWNERDEAD'; Code: 130),
    (Name: 'ENOTRECOVERABLE'; Code: 131),
    (Name: 'ERFKILL'; Code: 132),
    (Name: 'ENOTSUP'; Code: 95)
  );
{$ELSE}
  { the error codes of errnomodule.c in the order of the C file, with
    the values of Darwin; the names that the platform does not have
    are left out, as the #ifdefs of the C file leave them out }
  ErrnoTable: array[0..106] of TErrnoEntry = (
    (Name: 'ENODEV'; Code: 19),
    (Name: 'EHOSTUNREACH'; Code: 65),
    (Name: 'ENOMSG'; Code: 91),
    (Name: 'ENODATA'; Code: 96),
    (Name: 'ENOTBLK'; Code: 15),
    (Name: 'ENOSYS'; Code: 78),
    (Name: 'EPIPE'; Code: 32),
    (Name: 'EINVAL'; Code: 22),
    (Name: 'EOVERFLOW'; Code: 84),
    (Name: 'EINTR'; Code: 4),
    (Name: 'EUSERS'; Code: 68),
    (Name: 'ENOTEMPTY'; Code: 66),
    (Name: 'ENOBUFS'; Code: 55),
    (Name: 'EPROTO'; Code: 100),
    (Name: 'EREMOTE'; Code: 71),
    (Name: 'ECHILD'; Code: 10),
    (Name: 'ELOOP'; Code: 62),
    (Name: 'EXDEV'; Code: 18),
    (Name: 'E2BIG'; Code: 7),
    (Name: 'ESRCH'; Code: 3),
    (Name: 'EMSGSIZE'; Code: 40),
    (Name: 'EAFNOSUPPORT'; Code: 47),
    (Name: 'EHOSTDOWN'; Code: 64),
    (Name: 'EPFNOSUPPORT'; Code: 46),
    (Name: 'ENOPROTOOPT'; Code: 42),
    (Name: 'EBUSY'; Code: 16),
    (Name: 'EWOULDBLOCK'; Code: 35),
    (Name: 'EISCONN'; Code: 56),
    (Name: 'ESHUTDOWN'; Code: 58),
    (Name: 'EBADF'; Code: 9),
    (Name: 'EMULTIHOP'; Code: 95),
    (Name: 'EIO'; Code: 5),
    (Name: 'EPROTOTYPE'; Code: 41),
    (Name: 'ENOSPC'; Code: 28),
    (Name: 'ENOEXEC'; Code: 8),
    (Name: 'EALREADY'; Code: 37),
    (Name: 'ENETDOWN'; Code: 50),
    (Name: 'EACCES'; Code: 13),
    (Name: 'EILSEQ'; Code: 92),
    (Name: 'ENOTDIR'; Code: 20),
    (Name: 'EPERM'; Code: 1),
    (Name: 'EDOM'; Code: 33),
    (Name: 'ECONNREFUSED'; Code: 61),
    (Name: 'EISDIR'; Code: 21),
    (Name: 'EPROTONOSUPPORT'; Code: 43),
    (Name: 'EROFS'; Code: 30),
    (Name: 'EADDRNOTAVAIL'; Code: 49),
    (Name: 'EIDRM'; Code: 90),
    (Name: 'EBADMSG'; Code: 94),
    (Name: 'ENFILE'; Code: 23),
    (Name: 'ESPIPE'; Code: 29),
    (Name: 'ENOLINK'; Code: 97),
    (Name: 'ENETRESET'; Code: 52),
    (Name: 'ETIMEDOUT'; Code: 60),
    (Name: 'ENOENT'; Code: 2),
    (Name: 'EEXIST'; Code: 17),
    (Name: 'EDQUOT'; Code: 69),
    (Name: 'ENOSTR'; Code: 99),
    (Name: 'EFAULT'; Code: 14),
    (Name: 'EFBIG'; Code: 27),
    (Name: 'EDEADLK'; Code: 11),
    (Name: 'ENOTCONN'; Code: 57),
    (Name: 'EDESTADDRREQ'; Code: 39),
    (Name: 'ENOLCK'; Code: 77),
    (Name: 'ECONNABORTED'; Code: 53),
    (Name: 'ENETUNREACH'; Code: 51),
    (Name: 'ESTALE'; Code: 70),
    (Name: 'ENOSR'; Code: 98),
    (Name: 'ENOMEM'; Code: 12),
    (Name: 'ENOTSOCK'; Code: 38),
    (Name: 'EMLINK'; Code: 31),
    (Name: 'ERANGE'; Code: 34),
    (Name: 'ECONNRESET'; Code: 54),
    (Name: 'EADDRINUSE'; Code: 48),
    (Name: 'EOPNOTSUPP'; Code: 102),
    (Name: 'EAGAIN'; Code: 35),
    (Name: 'ENAMETOOLONG'; Code: 63),
    (Name: 'ENOTTY'; Code: 25),
    (Name: 'ESOCKTNOSUPPORT'; Code: 44),
    (Name: 'ETIME'; Code: 101),
    (Name: 'ETOOMANYREFS'; Code: 59),
    (Name: 'EMFILE'; Code: 24),
    (Name: 'ETXTBSY'; Code: 26),
    (Name: 'EINPROGRESS'; Code: 36),
    (Name: 'ENXIO'; Code: 6),
    (Name: 'ECANCELED'; Code: 89),
    (Name: 'EOWNERDEAD'; Code: 105),
    (Name: 'ENOTRECOVERABLE'; Code: 104),
    (Name: 'ENOTSUP'; Code: 45),
    (Name: 'EAUTH'; Code: 80),
    (Name: 'EBADARCH'; Code: 86),
    (Name: 'EBADEXEC'; Code: 85),
    (Name: 'EBADMACHO'; Code: 88),
    (Name: 'EBADRPC'; Code: 72),
    (Name: 'EDEVERR'; Code: 83),
    (Name: 'EFTYPE'; Code: 79),
    (Name: 'ENEEDAUTH'; Code: 81),
    (Name: 'ENOATTR'; Code: 93),
    (Name: 'ENOPOLICY'; Code: 103),
    (Name: 'EPROCLIM'; Code: 67),
    (Name: 'EPROCUNAVAIL'; Code: 76),
    (Name: 'EPROGMISMATCH'; Code: 75),
    (Name: 'EPROGUNAVAIL'; Code: 74),
    (Name: 'EPWROFF'; Code: 82),
    (Name: 'ERPCMISMATCH'; Code: 73),
    (Name: 'ESHLIBVERS'; Code: 87),
    (Name: 'EQFULL'; Code: 106)
  );
{$ENDIF}
{$ENDIF}

  ErrnoDoc = 'This module makes available standard errno system ' +
    'symbols.' + #10 + #10 +
    'The value of each symbol is the corresponding integer value,' + #10 +
    'e.g., on most systems, errno.ENOENT equals the integer 2.' + #10 +
    #10 +
    'The dictionary errno.errorcode maps numeric codes to symbol names,' +
    #10 + 'e.g., errno.errorcode[2] could be the string ''ENOENT''.' +
    #10 + #10 +
    'Symbols that are not relevant to the underlying system are not ' +
    'defined.' + #10 + #10 +
    'To map error codes to error messages, use the function ' +
    'os.strerror(),' + #10 +
    'e.g. os.strerror(2) could return ''No such file or directory''.';

function MakeErrno: TRef;
var
  M, ED: TRef;
  Mo: TVmObj;
  D, E: TVmDict;
  I: Integer;
begin
  M := VmTypes.NewModule('errno');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(ErrnoDoc)));
  ED := VmCore.NewDict;
  E := VmCore.DictOf(ED);
  D.PutS('errorcode', VmCore.Ob(ED));
  for I := 0 to High(ErrnoTable) do
  begin
    D.PutS(ErrnoTable[I].Name,
      VmCore.Ob(VmCore.NewInt(ErrnoTable[I].Code)));
    E.Put(VmCore.Ob(VmCore.NewInt(ErrnoTable[I].Code)),
      VmCore.Ob(VmCore.NewStr(ErrnoTable[I].Name)));
  end;
  Result := M;
end;

{ ---- _thread ---- }

const
  { _PyTime_FromSeconds(-1): the timeout that means "not given" }
  TimeoutUnset = -1000000000;
  { PY_TIMEOUT_MAX of pythread.h on POSIX: LLONG_MAX div 1000 }
  PyTimeoutMax = 9223372036854775;
  { the least stack size that darwin accepts, see thread_pthread.h }
  ThreadStackMin = 32768;

var
  { the stack size that stack_size sets; there are no new threads, but
    the value is kept }
  ThreadStackSize: Int64 = 0;
  { the marker whose address identifies the one thread, as pthread_self
    does in CPython; System.ThreadID is 1 here, which would collide with
    the small thread ids that pthread_kill is tested with }
  ThreadMarker: Integer;

{ PyThread_get_thread_ident }
function ThreadIdent: QWord;
begin
  Result := QWord(PtrUInt(@ThreadMarker));
end;

{ the name of a method of T in the error messages of CPython: the
  qualname of the type, without the module }
function MethName(T: TVmType; const Name: string): string;
begin
  Result := VmCore.TypeQualName(T) + '.' + Name;
end;

{ the checks of a METH_NOARGS method: method_check_args rejects the
  keywords first, then the vectorcall checks the count }
procedure MethNoArgs(T: TVmType; const Name: string; const A: TArgs);
var
  N: string;
begin
  N := MethName(T, Name);
  if A.NKw > 0 then
    raise VmCore.TypeErr(N + '() takes no keyword arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('%s() takes no arguments (%d given)',
      [N, A.N]));
end;

{ the name of a type in a getargs.c message: None is special }
function ArgTypeName(O: TVmObj): string;
begin
  if O = VmCore.NoneO then
    Result := 'None'
  else
    Result := O.Typ.Name;
end;

{ an int of an unsigned 64 bit value, as PyLong_FromUnsignedLongLong
  makes it }
function NewUInt(Q: QWord): TRef;
begin
  if Q <= QWord(High(Int64)) then
    Result := VmCore.NewInt(Int64(Q))
  else
    Result := VmCore.NewBig(BigFromUInt64(Q));
end;

{ the decimal text of an unsigned 64 bit value, as %lu prints it }
function QWordStr(Q: QWord): string;
begin
  if Q <= QWord(High(Int64)) then
    Result := IntToStr(Int64(Q))
  else
    Result := BigToString(BigFromUInt64(Q));
end;

{ _PyTime_FromSecondsObject; Timeout is _PyTime_ROUND_TIMEOUT, which
  rounds away from zero, otherwise _PyTime_ROUND_FLOOR, which rounds
  down; Ns is the result in nanoseconds }
procedure TimeFromSecondsR(Obj: TVmObj; Timeout: Boolean; out Ns: Int64);
var
  D: Double;
  R: TRef;
  V: TVmInt;
begin
  if Obj is TVmFloat then
  begin
    D := TVmFloat(Obj).V;
    if IsNan(D) then
      raise VmCore.ValueErr('Invalid value NaN (not a number)');
    D := D * 1e9;
    { the range check before the rounding: Ceil and Floor overflow for
      large values, and Trunc needs |D| < 2^63 }
    if (D >= 9223372036854775808.0) or (D < -9223372036854775808.0) then
      raise VmCore.OverflowErr('timestamp out of range for platform ' +
        'time_t');
    if Timeout then
    begin
      { _PyTime_ROUND_TIMEOUT rounds away from zero }
      if D >= 0 then
      begin
        if D > Trunc(D) then
          D := Trunc(D) + 1;
      end
      else if D < Trunc(D) then
        D := Trunc(D) - 1;
      if D >= 9223372036854775808.0 then
        raise VmCore.OverflowErr('timestamp out of range for platform ' +
          'time_t');
    end
    else if D < Trunc(D) then
      { _PyTime_ROUND_FLOOR rounds down }
      D := Trunc(D) - 1;
    Ns := Trunc(D);
  end
  else
  begin
    R := VmCore.Index(Obj);
    V := TVmInt(VmCore.Ob(R));
    if V.IsBig then
      raise VmCore.OverflowErr('timestamp too large to convert to C ' +
        '_PyTime_t');
    if (V.V > High(Int64) div 1000000000) or
      (V.V < -(High(Int64) div 1000000000)) then
      raise VmCore.OverflowErr('timestamp too large to convert to C ' +
        '_PyTime_t');
    Ns := V.V * 1000000000;
  end;
end;

{ _PyTime_FromSecondsObject with _PyTime_ROUND_TIMEOUT, which rounds
  away from zero; Ns is the result in nanoseconds }
procedure TimeFromSeconds(Obj: TVmObj; out Ns: Int64);
begin
  TimeFromSecondsR(Obj, True, Ns);
end;

{ _PyTime_FromSecondsObject with _PyTime_ROUND_FLOOR, as clock_settime
  uses it }
procedure TimeFromSecondsFloor(Obj: TVmObj; out Ns: Int64);
begin
  TimeFromSecondsR(Obj, False, Ns);
end;

{ lock_acquire_parse_args: "|pO:acquire" with the keywords blocking and
  timeout; Ns is the timeout in nanoseconds, TimeoutUnset when it was
  not given }
procedure LockAcquireArgs(const A: TArgs; out Ns: Int64);
var
  P: TObjs;
  Blocking: Boolean;
begin
  P := VmCore.ParseKw('acquire', A, ['blocking', 'timeout'], 0);
  Blocking := True;
  if P[0] <> nil then
    Blocking := VmCore.Truth(VmCore.Ob(P[0]));
  Ns := TimeoutUnset;
  if P[1] <> nil then
    TimeFromSeconds(VmCore.Ob(P[1]), Ns);
  if not Blocking and (Ns <> TimeoutUnset) then
    raise VmCore.ValueErr('can''t specify a timeout for a non-blocking ' +
      'call');
  if (Ns < 0) and (Ns <> TimeoutUnset) then
    raise VmCore.ValueErr('timeout value must be positive');
  if not Blocking then
    Ns := 0
  else if Ns <> TimeoutUnset then
    if Ns div 1000 + Ord(Ns mod 1000 <> 0) > PyTimeoutMax then
      raise VmCore.OverflowErr('timeout value is too large');
end;

{ the error of a blocking acquire of a held lock, instead of waiting
  forever, which cannot end with one thread }
procedure RaiseDeadlock;
begin
  raise VmCore.RuntimeErr('blocking acquire of a held lock would wait ' +
    'forever');
end;

{ lock_repr }
function LockRepr(S: TVmObj): TRef;
begin
  Result := VmCore.NewStr('<' +
    BoolToStr(TVmLock(S).Locked, 'locked', 'unlocked') + ' ' +
    S.Typ.Name + ' object at ' + VmTypes.Hex(Pointer(S)) + '>');
end;

{ a new unlocked lock; allocate_lock and _set_sentinel make one }
function NewLock: TRef;
var
  O: TVmLock;
begin
  O := TVmLock(VmCore.Ob(VmCore.Alloc(tyLock)));
  Result := O;
  O.Locked := False;
  O.Track;
end;

{ lock_PyThread_acquire_lock, also acquire_lock and __enter__; the
  parse messages say "acquire", as the C format string does }
function LockAcquire(S: TVmObj; const A: TArgs): TRef;
var
  Ns: Int64;
  L: TVmLock;
begin
  LockAcquireArgs(A, Ns);
  L := TVmLock(S);
  if not L.Locked then
  begin
    L.Locked := True;
    Exit(VmCore.NewBool(True));
  end;
  if Ns >= 0 then
    Exit(VmCore.NewBool(False));
  Result := nil;
  RaiseDeadlock;
end;

{ lock_PyThread_release_lock, also release_lock }
function LockReleaseBody(L: TVmLock): TRef;
begin
  if not L.Locked then
    raise VmCore.RuntimeErr('release unlocked lock');
  L.Locked := False;
  Result := VmCore.NoneO;
end;

function LockRelease(S: TVmObj; const A: TArgs): TRef;
begin
  MethNoArgs(tyLock, 'release', A);
  Result := LockReleaseBody(TVmLock(S));
end;

function LockReleaseLock(S: TVmObj; const A: TArgs): TRef;
begin
  MethNoArgs(tyLock, 'release_lock', A);
  Result := LockReleaseBody(TVmLock(S));
end;

{ lock_locked_lock, also locked }
function LockLocked(S: TVmObj; const A: TArgs): TRef;
begin
  MethNoArgs(tyLock, 'locked', A);
  Result := VmCore.NewBool(TVmLock(S).Locked);
end;

function LockLockedLock(S: TVmObj; const A: TArgs): TRef;
begin
  MethNoArgs(tyLock, 'locked_lock', A);
  Result := VmCore.NewBool(TVmLock(S).Locked);
end;

{ __exit__: METH_VARARGS, it ignores the arguments and releases }
function LockExit(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('__exit__() takes no keyword arguments');
  Result := LockReleaseBody(TVmLock(S));
end;

{ lock__at_fork_reinit }
function LockAtFork(S: TVmObj; const A: TArgs): TRef;
begin
  MethNoArgs(tyLock, '_at_fork_reinit', A);
  TVmLock(S).Locked := False;
  Result := VmCore.NoneO;
end;

{ rlock_repr }
function RLockRepr(S: TVmObj): TRef;
var
  R: TVmRLock;
begin
  R := TVmRLock(S);
  Result := VmCore.NewStr('<' +
    BoolToStr(R.Count > 0, 'locked', 'unlocked') + ' ' + S.Typ.Name +
    ' object owner=' + QWordStr(R.Owner) + ' count=' +
    QWordStr(R.Count) + ' at ' + VmTypes.Hex(Pointer(S)) + '>');
end;

{ rlock_new: it ignores the arguments }
function RLockNew(T: TVmType; const A: TArgs): TRef;
var
  O: TVmRLock;
begin
  O := TVmRLock(VmCore.Ob(VmCore.Alloc(T)));
  Result := O;
  O.Owner := 0;
  O.Count := 0;
  O.Held := False;
  O.Track;
end;

{ rlock_acquire, also __enter__ }
function RLockAcquire(S: TVmObj; const A: TArgs): TRef;
var
  Ns: Int64;
  R: TVmRLock;
  Tid: QWord;
begin
  LockAcquireArgs(A, Ns);
  R := TVmRLock(S);
  Tid := ThreadIdent;
  if (R.Count > 0) and (R.Owner = Tid) then
  begin
    if R.Count = High(QWord) then
      raise VmCore.OverflowErr('Internal lock count overflowed');
    Inc(R.Count);
    Exit(VmCore.NewBool(True));
  end;
  if not R.Held then
  begin
    R.Held := True;
    R.Owner := Tid;
    R.Count := 1;
    Exit(VmCore.NewBool(True));
  end;
  if Ns >= 0 then
    Exit(VmCore.NewBool(False));
  Result := nil;
  RaiseDeadlock;
end;

{ rlock_release, also the body of __exit__ }
function RLockReleaseBody(R: TVmRLock): TRef;
begin
  if (R.Count = 0) or (R.Owner <> ThreadIdent) then
    raise VmCore.RuntimeErr('cannot release un-acquired lock');
  Dec(R.Count);
  if R.Count = 0 then
  begin
    R.Owner := 0;
    R.Held := False;
  end;
  Result := VmCore.NoneO;
end;

function RLockRelease(S: TVmObj; const A: TArgs): TRef;
begin
  MethNoArgs(tyRLock, 'release', A);
  Result := RLockReleaseBody(TVmRLock(S));
end;

function RLockExit(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('__exit__() takes no keyword arguments');
  Result := RLockReleaseBody(TVmRLock(S));
end;

{ rlock_is_owned }
function RLockIsOwned(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmRLock;
begin
  MethNoArgs(tyRLock, '_is_owned', A);
  R := TVmRLock(S);
  Result := VmCore.NewBool((R.Count > 0) and (R.Owner = ThreadIdent));
end;

{ rlock_recursion_count }
function RLockRecursionCount(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmRLock;
begin
  MethNoArgs(tyRLock, '_recursion_count', A);
  R := TVmRLock(S);
  if R.Owner = ThreadIdent then
    Result := NewUInt(R.Count)
  else
    Result := VmCore.NewInt(0);
end;

{ rlock_release_save }
function RLockReleaseSave(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmRLock;
  Count, Owner: QWord;
begin
  MethNoArgs(tyRLock, '_release_save', A);
  R := TVmRLock(S);
  if R.Count = 0 then
    raise VmCore.RuntimeErr('cannot release un-acquired lock');
  Count := R.Count;
  Owner := R.Owner;
  R.Count := 0;
  R.Owner := 0;
  R.Held := False;
  Result := VmCore.Tuple2(VmCore.Ob(NewUInt(Count)),
    VmCore.Ob(NewUInt(Owner)));
end;

{ PyLong_AsUnsignedLongMask: the value modulo 2^64 }
function Mask64(V: TVmInt): QWord;
var
  Two64, Q, R: TBigNum;
  W: Int64;
begin
  if not V.IsBig then
    Exit(QWord(V.V));
  Two64 := BigShl(BigFromInt64(1), 64);
  BigFloorDivMod(V.Big, Two64, Q, R);
  if BigTryToInt64(R, W) then
    Result := QWord(W)
  else
  begin
    W := BigToInt64(BigSub(R, Two64));
    Result := QWord(W);
  end;
end;

{ PySequence_Check of getargs.c for the nested tuple parse: bytes are
  excluded, strings are sequences }
function IsSeqArg(O: TVmObj): Boolean;
begin
  if VmCore.IsBytes(O) then
    Exit(False);
  Result := (O is TVmTuple) or (O is TVmList) or (O is TVmStr) or
    (tfSequence in O.Typ.Flags);
end;

{ rlock_acquire_restore: METH_VARARGS with "(kk):_acquire_restore" }
function RLockAcquireRestore(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmRLock;
  O, Item: TVmObj;
  It: TRef;
  I: Integer;
  Count, Owner: QWord;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('_acquire_restore() takes no keyword arguments');
  if A.N <> 1 then
    raise VmCore.TypeErr('_acquire_restore() takes exactly 1 argument (' +
      IntToStr(A.N) + ' given)');
  O := A.Arg(0);
  if not IsSeqArg(O) then
    raise VmCore.TypeErr('_acquire_restore() argument 1 must be 2-item ' +
      'sequence, not ' + ArgTypeName(O));
  if VmCore.LenOf(O) <> 2 then
    raise VmCore.TypeErr('_acquire_restore() argument 1 must be ' +
      'sequence of length 2, not ' + IntToStr(VmCore.LenOf(O)));
  Count := 0;
  Owner := 0;
  It := VmCore.Iter(O);
  for I := 0 to 1 do
  begin
    Item := VmCore.Ob(VmCore.IterNext(VmCore.Ob(It)));
    if Item = nil then
      raise VmCore.TypeErr('_acquire_restore() argument 1, item ' +
        IntToStr(I) + ' is not retrievable');
    if not VmCore.IsInt(Item) then
      raise VmCore.TypeErr('_acquire_restore() argument 1, item ' +
        IntToStr(I) + ' must be int, not ' + ArgTypeName(Item));
    if I = 0 then
      Count := Mask64(TVmInt(Item))
    else
      Owner := Mask64(TVmInt(Item));
  end;
  R := TVmRLock(S);
  if R.Held then
  begin
    Result := nil;
    RaiseDeadlock;
  end;
  R.Held := True;
  R.Owner := Owner;
  R.Count := Count;
  Result := VmCore.NoneO;
end;

{ rlock__at_fork_reinit }
function RLockAtFork(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmRLock;
begin
  MethNoArgs(tyRLock, '_at_fork_reinit', A);
  R := TVmRLock(S);
  R.Owner := 0;
  R.Count := 0;
  R.Held := False;
  Result := VmCore.NoneO;
end;

{ local_traverse and local_clear: the arguments }
procedure TVmLocal.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  if Args <> nil then
    VmCore.PyVisit(V, Args);
  if Kw <> nil then
    VmCore.PyVisit(V, Kw);
end;

procedure TVmLocal.ClearRefs;
begin
  inherited ClearRefs;
  Args := nil;
  Kw := nil;
end;

{ local_new }
function LocalNew(T: TVmType; const A: TArgs): TRef;
var
  O: TVmLocal;
  M: TVmTuple;
  U: TVmType;
  Refs: TRefs;
  D: TRef;
  I, J: Integer;
  HasInit: Boolean;
begin
  { arguments are allowed only when the type has its own __init__ }
  HasInit := False;
  M := T.Mro;
  for I := 0 to M.Count - 1 do
  begin
    U := TVmType(VmCore.Ob(M.A[I]));
    if U.Dict.GetS('__init__') <> nil then
    begin
      HasInit := U <> VmCore.tyObject;
      Break;
    end;
  end;
  if not HasInit and ((A.N > 0) or (A.NKw > 0)) then
    raise VmCore.TypeErr('Initialization arguments are not supported');
  O := TVmLocal(VmCore.Ob(VmCore.Alloc(T)));
  Result := O;
  { keep the arguments, as local_new does; with one thread they are
    not used again }
  SetLength(Refs, A.N);
  for I := 0 to A.N - 1 do
    Refs[I] := A.Arg(I);
  O.Args := VmCore.NewTuple(Refs);
  if A.NKw > 0 then
  begin
    D := VmCore.NewDict;
    for J := 0 to A.NKw - 1 do
      VmCore.DictOf(D).Put(A.Kw.Item(J), A.Arg(A.N + J));
    O.Kw := D;
  end;
  { the dict of the first thread is made at construction, as
    _local_create_dummy does }
  O.FDict := VmCore.DictOf(VmCore.NewDict);
  O.Track;
end;

{ local_getattro }
function LocalGetAttr(O, Name: TVmObj): TRef;
var
  V: TVmObj;
begin
  Name := VmCore.AttrName(Name);
  if VmCore.SOf(Name) = '__dict__' then
    Exit(VmCore.InstDict(O));
  if O.Typ = tyLocal then
  begin
    { the exact type looks into the dict first }
    if O.FDict <> nil then
    begin
      V := VmCore.DictOf(O.FDict).Get(Name);
      if V <> nil then
        Exit(V);
    end;
  end;
  Result := VmCore.GenericGetAttr(O, Name);
end;

{ local_setattro }
procedure LocalSetAttr(O, Name, V: TVmObj);
begin
  Name := VmCore.AttrName(Name);
  if VmCore.SOf(Name) = '__dict__' then
    raise VmCore.ErrOf(VmCore.exAttributeError,
      '''' + O.Typ.Name + ''' object attribute ''' +
      VmCore.SOf(Name) + ''' is read-only');
  VmCore.GenericSetAttr(O, Name, V);
end;

{ the clinic "int" converter: a C int, with the clinic messages; the
  argument keeps the error of __index__ itself }
function ArgClinicInt(O: TVmObj): Integer;
var
  R: TRef;
  V: TVmInt;
begin
  R := VmCore.Index(O);
  V := TVmInt(VmCore.Ob(R));
  if V.IsBig then
    raise VmCore.OverflowErr('Python int too large to convert to C int');
  if (V.V > MaxInt) or (V.V < -MaxInt - 1) then
    raise VmCore.OverflowErr('Python int too large to convert to C int');
  Result := Integer(V.V);
end;

{ signal.default_int_handler: (signalnum: int, frame: object, /); it
  raises KeyboardInterrupt }
function DefaultIntHandlerFn(S: TVmObj; const A: TArgs): TRef;
var
  E: TRef;
  None: TRefs;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('_signal.default_int_handler() takes no ' +
      'keyword arguments');
  if A.N <> 2 then
    raise VmCore.TypeErr('default_int_handler expected 2 arguments, got ' +
      IntToStr(A.N));
  ArgClinicInt(A.Arg(0));
  Result := nil;
  None := nil;
  E := VmCore.CallRefs(VmCore.exKeyboardInterrupt, None);
  raise VmCore.ErrExc(VmCore.Ob(E));
end;

{ call the Python handler of a signal, as the eval loop does when the
  signal trips; SIG_DFL and SIG_IGN do nothing, and the default action
  of a signal is not performed }
procedure DeliverSignal(Signum: Integer);
var
  H: TRef;
  Args: TRefs;
  F: TVmFrame;
begin
  H := SignalHandlers[Signum];
  if H = nil then
    Exit;
  if VmCore.IsInt(VmCore.Ob(H)) then
    Exit;
  SetLength(Args, 2);
  Args[0] := VmCore.NewInt(Signum);
  Args[1] := VmCore.NoneO;
  if Assigned(VmFunc.RunningFrame) then
  begin
    F := VmFunc.RunningFrame();
    if F <> nil then
      Args[1] := F;
  end;
  VmCore.CallRefs(VmCore.Ob(H), Args);
end;

{ trip a signal: deliver it now, or keep it pending while it is
  blocked, as the eval loop does }
procedure TripSignal(Signum: Integer);
begin
  if SigBlocked[Signum] then
  begin
    SigPending[Signum] := True;
    Exit;
  end;
  DeliverSignal(Signum);
end;

{ deliver the pending signals that are not blocked any more, in the
  order of their numbers, as _PyErr_CheckSignalsTstate does }
procedure DeliverPending;
var
  I: Integer;
begin
  for I := 1 to NSIG - 1 do
    if SigPending[I] and not SigBlocked[I] then
    begin
      SigPending[I] := False;
      DeliverSignal(I);
    end;
end;

{ thread_PyThread_start_new_thread, also start_new; the count messages
  say "start_new_thread", as the C code hardcodes, but the keyword
  message says the name of the function that was called }
function ThreadStartNewBody(S: TVmObj; const A: TArgs;
  const KwName: string): TRef;
var
  Func, Args, Kw: TVmObj;
  Aud: TRefs;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(KwName + '() takes no keyword arguments');
  VmCore.CheckPos('start_new_thread', A, 2, 3);
  Func := A.Arg(0);
  if not VmCore.Callable(Func) then
    raise VmCore.TypeErr('first arg must be callable');
  Args := A.Arg(1);
  if not VmCore.IsTuple(Args) then
    raise VmCore.TypeErr('2nd arg must be a tuple');
  Kw := VmCore.NoneO;
  if A.N = 3 then
  begin
    Kw := A.Arg(2);
    if not VmCore.IsDict(Kw) then
      raise VmCore.TypeErr('optional 3rd arg must be a dictionary');
  end;
  SetLength(Aud, 3);
  Aud[0] := Func;
  Aud[1] := Args;
  Aud[2] := Kw;
  AuditEvent('_thread.start_new_thread', Aud);
  { there is one thread: the new one cannot run }
  Result := nil;
  raise VmCore.RuntimeErr('can''t start new thread');
end;

function ThreadStartNewThread(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ThreadStartNewBody(S, A, 'start_new_thread');
end;

function ThreadStartNew(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ThreadStartNewBody(S, A, 'start_new');
end;

{ thread_PyThread_exit_thread, also exit: PyErr_SetNone(SystemExit) }
function ThreadExit(S: TVmObj; const A: TArgs): TRef;
var
  E: TRef;
  None: TRefs;
begin
  Result := nil;
  None := nil;
  E := VmCore.CallRefs(VmCore.exSystemExit, None);
  raise VmCore.ErrExc(VmCore.Ob(E));
end;

{ thread_PyThread_interrupt_main: "|i:signum", and the count messages
  say "signum", as the C format string does }
function ThreadInterruptMain(S: TVmObj; const A: TArgs): TRef;
var
  Signum: Integer;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('interrupt_main() takes no keyword arguments');
  if A.N > 1 then
    raise VmCore.TypeErr('signum() takes at most 1 argument (' +
      IntToStr(A.N) + ' given)');
  Signum := 2;
  if A.N = 1 then
    Signum := ArgParseInt(A.Arg(0));
  if (Signum < 1) or (Signum >= NSIG) then
    raise VmCore.ValueErr('signal number out of range');
  TripSignal(Signum);
  Result := VmCore.NoneO;
end;

{ thread_PyThread_allocate_lock, also allocate }
function ThreadAllocateLock(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewLock;
end;

{ thread_get_ident, and get_native_id, which is the same here }
function ThreadGetIdent(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(Int64(ThreadIdent));
end;

{ thread__count: the main thread is not counted }
function ThreadCount(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(0);
end;

{ the "n" converter of getargs.c: a Py_ssize_t }
function ArgParseSSize(O: TVmObj): Int64;
var
  R: TRef;
  V: TVmInt;
begin
  R := VmCore.Index(O);
  V := TVmInt(VmCore.Ob(R));
  if V.IsBig then
    raise VmCore.OverflowErr('Python int too large to convert to C ' +
      'ssize_t');
  Result := V.V;
end;

{ thread_stack_size: "|n:stack_size" }
function ThreadStackSizeFn(S: TVmObj; const A: TArgs): TRef;
var
  NewSize, Old: Int64;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('stack_size() takes no keyword arguments');
  if A.N > 1 then
    raise VmCore.TypeErr('stack_size() takes at most 1 argument (' +
      IntToStr(A.N) + ' given)');
  NewSize := 0;
  if A.N = 1 then
    NewSize := ArgParseSSize(A.Arg(0));
  if NewSize < 0 then
    raise VmCore.ValueErr('size must be 0 or a positive value');
  Old := ThreadStackSize;
  if (NewSize <> 0) and (NewSize < ThreadStackMin) then
    raise VmCore.ValueErr('size not valid: ' + IntToStr(NewSize) +
      ' bytes');
  ThreadStackSize := NewSize;
  Result := VmCore.NewInt(Old);
end;

{ thread__set_sentinel: the lock that the thread state would release
  when it is deleted; there is no thread exit here }
function ThreadSetSentinel(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewLock;
end;

{ thread_excepthook }
function ThreadExcepthook(S: TVmObj; const A: TArgs): TRef;
var
  Seq: TVmStructSeq;
  ExcType, ExcVal, Thread, F, Nm, SM: TVmObj;
  Text: string;
begin
  if A.Arg(0).Typ <> tyExceptHookArgs then
    raise VmCore.TypeErr('_thread.excepthook argument type must be ' +
      'ExceptHookArgs');
  Seq := TVmStructSeq(A.Arg(0));
  ExcType := VmCore.Ob(Seq.A[0]);
  if ExcType = VmCore.exSystemExit then
    Exit(VmCore.NoneO);
  ExcVal := VmCore.Ob(Seq.A[1]);
  Thread := VmCore.Ob(Seq.A[3]);
  { _PySys_GetOptionalAttr(stderr): no error when it is missing }
  F := nil;
  SM := VmCore.DictOf(VmEval.Modules).GetS('sys');
  if SM <> nil then
    F := VmCore.InstDict(SM).GetS('stderr');
  if (F = nil) or (F = VmCore.NoneO) then
  begin
    if Thread = VmCore.NoneO then
      Exit(VmCore.NoneO);
    F := VmCore.Ob(VmCore.GetAttrS(Thread, '_stderr'));
    if F = VmCore.NoneO then
      Exit(VmCore.NoneO);
  end;
  VmCore.CallMethod(F, 'write',
    [VmCore.Ob(VmCore.NewStr('Exception in thread '))]);
  Nm := nil;
  if Thread <> VmCore.NoneO then
    Nm := VmCore.Ob(VmCore.TryAttrS(Thread, 'name'));
  if Nm <> nil then
    VmCore.CallMethod(F, 'write', [VmCore.Ob(VmCore.Str(Nm))])
  else
    VmCore.CallMethod(F, 'write',
      [VmCore.Ob(VmCore.NewStr(IntToStr(Int64(ThreadIdent))))]);
  VmCore.CallMethod(F, 'write', [VmCore.Ob(VmCore.NewStr(':' + #10))]);
  { _PyErr_Display(file, exc_type, exc_value, exc_traceback): the
    exception carries its traceback here }
  if ExcVal is TVmExc then
    Text := VmExc.ExceptionText(ExcVal)
  else if ExcType is TVmType then
    Text := TVmType(ExcType).Name + ': ' + VmCore.StrS(ExcVal)
  else
    Text := ExcType.Typ.Name + ': ' + VmCore.StrS(ExcVal);
  VmCore.CallMethod(F, 'write', [VmCore.Ob(VmCore.NewStr(Text))]);
  if (Text = '') or (Text[Length(Text)] <> #10) then
    VmCore.CallMethod(F, 'write', [VmCore.Ob(VmCore.NewStr(#10))]);
  VmCore.CallMethod(F, 'flush', []);
  Result := VmCore.NoneO;
end;

{ thread__is_main_interpreter }
function ThreadIsMain(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(True);
end;

{ thread_daemon_threads_allowed }
function ThreadDaemonAllowed(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(True);
end;

function MakeThread: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
begin
  M := VmTypes.NewModule('_thread');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  VmTypes.AddFunc(Mo, 'start_new_thread', @ThreadStartNewThread, mkAny);
  VmTypes.AddFunc(Mo, 'start_new', @ThreadStartNew, mkAny);
  VmTypes.AddFunc(Mo, 'daemon_threads_allowed', @ThreadDaemonAllowed,
    mkNoArgs);
  VmTypes.AddFunc(Mo, 'allocate_lock', @ThreadAllocateLock, mkNoArgs);
  VmTypes.AddFunc(Mo, 'allocate', @ThreadAllocateLock, mkNoArgs);
  VmTypes.AddFunc(Mo, 'exit_thread', @ThreadExit, mkNoArgs);
  VmTypes.AddFunc(Mo, 'exit', @ThreadExit, mkNoArgs);
  VmTypes.AddFunc(Mo, 'interrupt_main', @ThreadInterruptMain, mkAny);
  VmTypes.AddFunc(Mo, 'get_ident', @ThreadGetIdent, mkNoArgs);
  VmTypes.AddFunc(Mo, 'get_native_id', @ThreadGetIdent, mkNoArgs);
  VmTypes.AddFunc(Mo, '_count', @ThreadCount, mkNoArgs);
  VmTypes.AddFunc(Mo, 'stack_size', @ThreadStackSizeFn, mkAny);
  VmTypes.AddFunc(Mo, '_set_sentinel', @ThreadSetSentinel, mkNoArgs);
  VmTypes.AddFunc(Mo, '_excepthook', @ThreadExcepthook, mkOne);
  VmTypes.AddFunc(Mo, '_is_main_interpreter', @ThreadIsMain, mkNoArgs);
  D.PutS('LockType', tyLock);
  D.PutS('RLock', tyRLock);
  D.PutS('_local', tyLocal);
  D.PutS('error', VmCore.exRuntimeError);
  D.PutS('_ExceptHookArgs', tyExceptHookArgs);
  D.PutS('TIMEOUT_MAX', VmCore.Ob(VmCore.NewFloat(9223372036.0)));
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(ThreadDoc)));
  Result := M;
end;

{ ---- _typing ---- }

{ _typing._idfunc: it returns its argument }
function TypingIdFunc(S: TVmObj; const A: TArgs): TRef;
begin
  Result := A.Arg(0);
end;

function MakeTyping: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
begin
  M := VmTypes.NewModule('_typing');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  VmTypes.AddFunc(Mo, '_idfunc', @TypingIdFunc, mkOne);
  { the types that the unit of typevarobject.c makes; they are nil until
    it exists, and the attributes are then missing from the module, as
    the header of this unit says }
  if tyTypeVar <> nil then
    D.PutS('TypeVar', tyTypeVar);
  if tyTypeVarTuple <> nil then
    D.PutS('TypeVarTuple', tyTypeVarTuple);
  if tyParamSpec <> nil then
    D.PutS('ParamSpec', tyParamSpec);
  if tyParamSpecArgs <> nil then
    D.PutS('ParamSpecArgs', tyParamSpecArgs);
  if tyParamSpecKwargs <> nil then
    D.PutS('ParamSpecKwargs', tyParamSpecKwargs);
  if tyGeneric <> nil then
    D.PutS('Generic', tyGeneric);
  if tyTypeAliasType <> nil then
    D.PutS('TypeAliasType', tyTypeAliasType);
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr('Accelerators for the typing ' +
    'module.'#10)));
  Result := M;
end;

{ ---- _signal ---- }

type
  { a set of signal numbers, as sigset_t }
  TSigMask = array[1..NSIG - 1] of Boolean;

const
  SigStrTable: array[1..31] of string = (
    'Hangup: 1',
    'Interrupt: 2',
    'Quit: 3',
    'Illegal instruction: 4',
    'Trace/BPT trap: 5',
    'Abort trap: 6',
    'EMT trap: 7',
    'Floating point exception: 8',
    'Killed: 9',
    'Bus error: 10',
    'Segmentation fault: 11',
    'Bad system call: 12',
    'Broken pipe: 13',
    'Alarm clock: 14',
    'Terminated: 15',
    'Urgent I/O condition: 16',
    'Suspended (signal): 17',
    'Suspended: 18',
    'Continued: 19',
    'Child exited: 20',
    'Stopped (tty input): 21',
    'Stopped (tty output): 22',
    'I/O possible: 23',
    'Cputime limit exceeded: 24',
    'Filesize limit exceeded: 25',
    'Virtual timer expired: 26',
    'Profiling timer expired: 27',
    'Window size changes: 28',
    'Information request: 29',
    'User defined signal 1: 30',
    'User defined signal 2: 31'
  );

const
  { the docstring of the _signal module, from signalmodule.c }
  SignalDoc =
    'This module provides mechanisms to use signal handlers in Python.'#10 +
    ''#10 +
    'Functions:'#10 +
    ''#10 +
    'alarm() -- cause SIGALRM after a specified time [Unix only]'#10 +
    'setitimer() -- cause a signal (described below) after a specified'#10 +
    '               float time and the timer may restart then [Unix onl' +
    'y]'#10 +
    'getitimer() -- get current value of timer [Unix only]'#10 +
    'signal() -- set the action for a given signal'#10 +
    'getsignal() -- get the signal action for a given signal'#10 +
    'pause() -- wait until a signal arrives [Unix only]'#10 +
    'default_int_handler() -- default SIGINT handler'#10 +
    ''#10 +
    'signal constants:'#10 +
    'SIG_DFL -- used to refer to the system default handler'#10 +
    'SIG_IGN -- used to ignore the signal'#10 +
    'NSIG -- number of defined signals'#10 +
    'SIGINT, SIGTERM, etc. -- signal numbers'#10 +
    ''#10 +
    'itimer constants:'#10 +
    'ITIMER_REAL -- decrements in real time, and delivers SIGALRM upon'#10 +
    '               expiration'#10 +
    'ITIMER_VIRTUAL -- decrements only when the process is executing,'#10 +
    '               and delivers SIGVTALRM upon expiration'#10 +
    'ITIMER_PROF -- decrements both when the process is executing and'#10 +
    '               when the system is executing on behalf of the proce' +
    'ss.'#10 +
    '               Coupled with ITIMER_VIRTUAL, this timer is usually'#10 +
    '               used to profile the time spent by the application'#10 +
    '               in user and kernel space. SIGPROF is delivered upon' +
    ''#10 +
    '               expiration.'#10 +
    ''#10 +
    ''#10 +
    '*** IMPORTANT NOTICE ***'#10 +
    'A signal handler function is called with two arguments:'#10 +
    'the first is the signal number, the second is the interrupted stac' +
    'k frame.';

{ the clinic "unsigned long" converter of pthread_kill: PyLong_Check and
  then the value modulo 2^64, with the _PyArg_BadArgument message }
function ArgClinicULong(O: TVmObj; const Fn: string;
  const ArgName: string): QWord;
var
  V: TVmInt;
begin
  if not VmCore.IsInt(O) then
    raise VmCore.TypeErr(Fn + '() ' + ArgName + ' must be int, not ' +
      ArgTypeName(O));
  V := TVmInt(O);
  Result := Mask64(V);
end;

{ _Py_Sigset_Converter: an iterable of signal numbers }
procedure SigsetOf(O: TVmObj; out Mask: TSigMask);
var
  It, Item, R: TRef;
  V: TVmInt;
  N: Int64;
  I: Integer;
begin
  for I := 1 to NSIG - 1 do
    Mask[I] := False;
  It := VmCore.Iter(O);
  while True do
  begin
    Item := VmCore.IterNext(VmCore.Ob(It));
    if Item = nil then
      Break;
    { PyLong_AsLongAndOverflow: __index__, and -1 with overflow; the
      error of __index__ itself propagates }
    R := VmCore.Index(VmCore.Ob(Item));
    V := TVmInt(VmCore.Ob(R));
    if V.IsBig then
      N := -1
    else
      N := V.V;
    if (N <= 0) or (N >= NSIG) then
      raise VmCore.ValueErr('signal number ' + IntToStr(N) +
        ' out of range [1; ' + IntToStr(NSIG - 1) + ']');
    Mask[N] := True;
  end;
end;

{ sigset_to_set: a set of the signal numbers of the mask }
function MaskSet(const Mask: TSigMask): TRef;
var
  R: TRef;
  I: Integer;
begin
  R := VmSeq.NewSet(False);
  for I := 1 to NSIG - 1 do
    if Mask[I] then
      TVmSet(VmCore.Ob(R)).Add(VmCore.Ob(VmCore.NewInt(I)));
  Result := R;
end;

{ signal_signal: (signalnum: int, handler: object, /) }
function SignalSignal(S: TVmObj; const A: TArgs): TRef;
var
  Signum: Integer;
  H, Old: TVmObj;
  V: TVmInt;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('_signal.signal() takes no keyword arguments');
  VmCore.CheckPos('signal', A, 2, 2);
  Signum := ArgClinicInt(A.Arg(0));
  H := A.Arg(1);
  if (Signum < 1) or (Signum >= NSIG) then
    raise VmCore.ValueErr('signal number out of range');
  if not VmCore.Callable(H) then
  begin
    { compare_handler: an exact int, equal to SIG_DFL or SIG_IGN }
    if not (H is TVmInt) or (H.Typ <> VmCore.tyInt) then
      raise VmCore.TypeErr('signal handler must be signal.SIG_IGN, ' +
        'signal.SIG_DFL, or a callable object');
    V := TVmInt(H);
    if V.IsBig or ((V.V <> 0) and (V.V <> 1)) then
      raise VmCore.TypeErr('signal handler must be signal.SIG_IGN, ' +
        'signal.SIG_DFL, or a callable object');
  end;
  { PyOS_setsig: SIGKILL and SIGSTOP cannot be caught or ignored }
  if (Signum = 9) or (Signum = 17) then
    raise VmExc.OSErr(PyErrors.PY_EINVAL, nil);
  Old := VmCore.Ob(SignalHandlers[Signum]);
  SignalHandlers[Signum] := H;
  if Old = nil then
    Result := SigDfl
  else
    Result := Old;
end;

{ signal_getsignal: (signalnum: int, /) }
function SignalGetsignal(S: TVmObj; const A: TArgs): TRef;
var
  Signum: Integer;
  H: TRef;
begin
  Signum := ArgClinicInt(A.Arg(0));
  if (Signum < 1) or (Signum >= NSIG) then
    raise VmCore.ValueErr('signal number out of range');
  H := SignalHandlers[Signum];
  if H = nil then
    Result := SigDfl
  else
    Result := H;
end;

{ signal_strsignal: (signalnum: int, /); darwin adds ": N" to the text }
function SignalStrsignal(S: TVmObj; const A: TArgs): TRef;
var
  Signum: Integer;
begin
  Signum := ArgClinicInt(A.Arg(0));
  if (Signum < 1) or (Signum >= NSIG) then
    raise VmCore.ValueErr('signal number out of range');
  Result := VmCore.NewStr(SigStrTable[Signum]);
end;

{ signal_raise_signal: (signalnum: int, /); raise() gives EINVAL for a
  number outside [0; NSIG), and 0 is not a signal }
function SignalRaiseSignal(S: TVmObj; const A: TArgs): TRef;
var
  Signum: Integer;
begin
  Signum := ArgClinicInt(A.Arg(0));
  if (Signum < 0) or (Signum >= NSIG) then
    raise VmExc.OSErr(PyErrors.PY_EINVAL, nil);
  if Signum <> 0 then
    TripSignal(Signum);
  Result := VmCore.NoneO;
end;

{ signal_pthread_kill: (thread_id: unsigned long, signalnum: int, /) }
function SignalPthreadKill(S: TVmObj; const A: TArgs): TRef;
var
  Tid: QWord;
  Signum: Integer;
  Aud: TRefs;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('_signal.pthread_kill() takes no keyword ' +
      'arguments');
  VmCore.CheckPos('pthread_kill', A, 2, 2);
  Tid := ArgClinicULong(A.Arg(0), 'pthread_kill', 'argument 1');
  Signum := ArgClinicInt(A.Arg(1));
  SetLength(Aud, 2);
  Aud[0] := A.Arg(0);
  Aud[1] := A.Arg(1);
  AuditEvent('signal.pthread_kill', Aud);
  { pthread_kill: ESRCH for another thread, EINVAL for a bad number }
  if Tid <> ThreadIdent then
    raise VmExc.OSErr(PyErrors.PY_ESRCH, nil);
  if (Signum < 0) or (Signum >= NSIG) then
    raise VmExc.OSErr(PyErrors.PY_EINVAL, nil);
  if Signum <> 0 then
    TripSignal(Signum);
  Result := VmCore.NoneO;
end;

{ signal_pthread_sigmask: (how: int, mask: sigset_t, /) }
function SignalPthreadSigmask(S: TVmObj; const A: TArgs): TRef;
var
  How: Integer;
  Mask, Prev: TSigMask;
  I: Integer;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('_signal.pthread_sigmask() takes no keyword ' +
      'arguments');
  VmCore.CheckPos('pthread_sigmask', A, 2, 2);
  How := ArgClinicInt(A.Arg(0));
  SigsetOf(A.Arg(1), Mask);
  { pthread_sigmask gives EINVAL for a bad how }
  if (How < 1) or (How > 3) then
    raise VmExc.OSErr(PyErrors.PY_EINVAL, nil);
  for I := 1 to NSIG - 1 do
    Prev[I] := SigBlocked[I];
  case How of
    1: { SIG_BLOCK }
      for I := 1 to NSIG - 1 do
        if Mask[I] then
          SigBlocked[I] := True;
    2: { SIG_UNBLOCK }
      for I := 1 to NSIG - 1 do
        if Mask[I] then
          SigBlocked[I] := False;
    3: { SIG_SETMASK }
      SigBlocked := Mask;
  end;
  { unblocking delivers the pending signals }
  DeliverPending;
  Result := MaskSet(Prev);
end;

{ signal_sigpending: the pending signals as a set }
function SignalSigpending(S: TVmObj; const A: TArgs): TRef;
var
  Mask: TSigMask;
  I: Integer;
begin
  for I := 1 to NSIG - 1 do
    Mask[I] := SigPending[I];
  Result := MaskSet(Mask);
end;

{ signal_valid_signals: all the signal numbers as a set }
function SignalValidSignals(S: TVmObj; const A: TArgs): TRef;
var
  Mask: TSigMask;
  I: Integer;
begin
  for I := 1 to NSIG - 1 do
    Mask[I] := True;
  Result := MaskSet(Mask);
end;

type
  { one constant of signal_add_constants }
  TSignalEntry = record
    Name: string;
    Code: Integer;
  end;

const
{$IFDEF WINDOWS}
  { the constants of signal_add_constants on Windows: the signals
    of the C runtime and the CTRL events }
  SignalTable: array[0..8] of TSignalEntry = (
    (Name: 'SIGINT'; Code: 2),
    (Name: 'SIGBREAK'; Code: 21),
    (Name: 'SIGILL'; Code: 4),
    (Name: 'SIGABRT'; Code: 22),
    (Name: 'SIGFPE'; Code: 8),
    (Name: 'SIGSEGV'; Code: 11),
    (Name: 'SIGTERM'; Code: 15),
    (Name: 'CTRL_C_EVENT'; Code: 0),
    (Name: 'CTRL_BREAK_EVENT'; Code: 1)
  );
{$ELSE}
{$IFDEF LINUX}
  { the constants of signal_add_constants on Linux }
  SignalTable: array[0..41] of TSignalEntry = (
    (Name: 'SIG_BLOCK'; Code: 0),
    (Name: 'SIG_UNBLOCK'; Code: 1),
    (Name: 'SIG_SETMASK'; Code: 2),
    (Name: 'SIGHUP'; Code: 1),
    (Name: 'SIGINT'; Code: 2),
    (Name: 'SIGQUIT'; Code: 3),
    (Name: 'SIGILL'; Code: 4),
    (Name: 'SIGTRAP'; Code: 5),
    (Name: 'SIGIOT'; Code: 6),
    (Name: 'SIGABRT'; Code: 6),
    (Name: 'SIGFPE'; Code: 8),
    (Name: 'SIGKILL'; Code: 9),
    (Name: 'SIGBUS'; Code: 7),
    (Name: 'SIGSEGV'; Code: 11),
    (Name: 'SIGSYS'; Code: 31),
    (Name: 'SIGPIPE'; Code: 13),
    (Name: 'SIGALRM'; Code: 14),
    (Name: 'SIGTERM'; Code: 15),
    (Name: 'SIGUSR1'; Code: 10),
    (Name: 'SIGUSR2'; Code: 12),
    (Name: 'SIGCLD'; Code: 17),
    (Name: 'SIGCHLD'; Code: 17),
    (Name: 'SIGPWR'; Code: 30),
    (Name: 'SIGIO'; Code: 29),
    (Name: 'SIGURG'; Code: 23),
    (Name: 'SIGWINCH'; Code: 28),
    (Name: 'SIGPOLL'; Code: 29),
    (Name: 'SIGSTOP'; Code: 19),
    (Name: 'SIGTSTP'; Code: 20),
    (Name: 'SIGCONT'; Code: 18),
    (Name: 'SIGTTIN'; Code: 21),
    (Name: 'SIGTTOU'; Code: 22),
    (Name: 'SIGVTALRM'; Code: 26),
    (Name: 'SIGPROF'; Code: 27),
    (Name: 'SIGXCPU'; Code: 24),
    (Name: 'SIGXFSZ'; Code: 25),
    (Name: 'SIGRTMIN'; Code: 32),
    (Name: 'SIGRTMAX'; Code: 64),
    (Name: 'SIGSTKFLT'; Code: 16),
    (Name: 'ITIMER_REAL'; Code: 0),
    (Name: 'ITIMER_VIRTUAL'; Code: 1),
    (Name: 'ITIMER_PROF'; Code: 2)
  );
{$ELSE}
  { the constants of signal_add_constants on darwin }
  SignalTable: array[0..37] of TSignalEntry = (
    (Name: 'SIG_BLOCK'; Code: 1),
    (Name: 'SIG_UNBLOCK'; Code: 2),
    (Name: 'SIG_SETMASK'; Code: 3),
    (Name: 'SIGHUP'; Code: 1),
    (Name: 'SIGINT'; Code: 2),
    (Name: 'SIGQUIT'; Code: 3),
    (Name: 'SIGILL'; Code: 4),
    (Name: 'SIGTRAP'; Code: 5),
    (Name: 'SIGIOT'; Code: 6),
    (Name: 'SIGABRT'; Code: 6),
    (Name: 'SIGEMT'; Code: 7),
    (Name: 'SIGFPE'; Code: 8),
    (Name: 'SIGKILL'; Code: 9),
    (Name: 'SIGBUS'; Code: 10),
    (Name: 'SIGSEGV'; Code: 11),
    (Name: 'SIGSYS'; Code: 12),
    (Name: 'SIGPIPE'; Code: 13),
    (Name: 'SIGALRM'; Code: 14),
    (Name: 'SIGTERM'; Code: 15),
    (Name: 'SIGUSR1'; Code: 30),
    (Name: 'SIGUSR2'; Code: 31),
    (Name: 'SIGCHLD'; Code: 20),
    (Name: 'SIGIO'; Code: 23),
    (Name: 'SIGURG'; Code: 16),
    (Name: 'SIGWINCH'; Code: 28),
    (Name: 'SIGSTOP'; Code: 17),
    (Name: 'SIGTSTP'; Code: 18),
    (Name: 'SIGCONT'; Code: 19),
    (Name: 'SIGTTIN'; Code: 21),
    (Name: 'SIGTTOU'; Code: 22),
    (Name: 'SIGVTALRM'; Code: 26),
    (Name: 'SIGPROF'; Code: 27),
    (Name: 'SIGXCPU'; Code: 24),
    (Name: 'SIGXFSZ'; Code: 25),
    (Name: 'SIGINFO'; Code: 29),
    (Name: 'ITIMER_REAL'; Code: 0),
    (Name: 'ITIMER_VIRTUAL'; Code: 1),
    (Name: 'ITIMER_PROF'; Code: 2)
  );
{$ENDIF}
{$ENDIF}

function MakeSignal: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
  I: Integer;
begin
  M := VmTypes.NewModule('_signal');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  { the handler of SIGINT is one object, made in InitModSys, so that
    interrupt_main and getsignal see the same one }
  D.PutS('default_int_handler', VmCore.Ob(DefaultIntHandler));
  VmTypes.AddFunc(Mo, 'signal', @SignalSignal, mkAny);
  VmTypes.AddFunc(Mo, 'raise_signal', @SignalRaiseSignal, mkOne);
  VmTypes.AddFunc(Mo, 'strsignal', @SignalStrsignal, mkOne);
  VmTypes.AddFunc(Mo, 'getsignal', @SignalGetsignal, mkOne);
  VmTypes.AddFunc(Mo, 'pthread_kill', @SignalPthreadKill, mkAny);
  VmTypes.AddFunc(Mo, 'pthread_sigmask', @SignalPthreadSigmask, mkAny);
  VmTypes.AddFunc(Mo, 'sigpending', @SignalSigpending, mkNoArgs);
  VmTypes.AddFunc(Mo, 'valid_signals', @SignalValidSignals, mkNoArgs);
  D.PutS('SIG_DFL', VmCore.Ob(SigDfl));
  D.PutS('SIG_IGN', VmCore.Ob(SigIgn));
{$IFNDEF WINDOWS}
  D.PutS('ItimerError', tyItimerError);
{$ENDIF}
  D.PutS('NSIG', VmCore.Ob(VmCore.NewInt(NSIG)));
  { the constants of the system, in the order of signal_add_constants }
  for I := 0 to High(SignalTable) do
    D.PutS(SignalTable[I].Name,
      VmCore.Ob(VmCore.NewInt(SignalTable[I].Code)));
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(SignalDoc)));
  Result := M;
end;

{ ---- time ---- }

{ the docstring of the module, from timemodule.c }
const
  TimeDoc =
    'This module provides various functions to manipulate time ' +
    'values.'#10 + ''#10 +
    'There are two standard representations of time.  One is th' +
    'e number'#10 +
    'of seconds since the Epoch, in UTC (a.k.a. GMT).  It may b' +
    'e an integer'#10 +
    'or a floating-point number (to represent fractions of seco' +
    'nds).'#10 +
    'The epoch is the point where the time starts, the return v' +
    'alue of time.gmtime(0).'#10 +
    'It is January 1, 1970, 00:00:00 (UTC) on all platforms.'#10 + ''#10 +
    'The other representation is a tuple of 9 integers giving l' +
    'ocal time.'#10 + 'The tuple items are:'#10 +
    '  year (including century, e.g. 1998)'#10 + '  month (1-12)'#10 +
    '  day (1-31)'#10 + '  hours (0-23)'#10 + '  minutes (0-59)'#10 +
    '  seconds (0-59)'#10 + '  weekday (0-6, Monday is 0)'#10 +
    '  Julian day (day in the year, 1-366)'#10 +
    '  DST (Daylight Savings Time) flag (-1, 0 or 1)'#10 +
    'If the DST flag is 0, the time is given in the regular tim' +
    'e zone;'#10 + 'if it is 1, the time is given in the DST time zone;'#10 +
    'if it is -1, mktime() should guess based on the date and t' + 'ime.'#10;

{ _PyTime_ObjectToTime_t with _PyTime_ROUND_FLOOR, which gmtime,
  localtime and ctime use through parse_time_t_args; Secs is whole
  seconds }
procedure TimeTFromObject(Obj: TVmObj; out Secs: Int64);
var
  D: Double;
  R: TRef;
  V: TVmInt;
begin
  if Obj is TVmFloat then
  begin
    D := TVmFloat(Obj).V;
    if IsNan(D) then
      raise VmCore.ValueErr('Invalid value NaN (not a number)');
    { the range check goes before the rounding, as in pytime.c }
    if (D >= 9223372036854775808.0) or (D < -9223372036854775808.0) then
      raise VmCore.OverflowErr('timestamp out of range for platform ' +
        'time_t');
    Secs := Trunc(D);
    if Secs > D then
      Dec(Secs);
  end
  else
  begin
    { _PyLong_AsTime_t replaces the overflow of PyLong_AsLong with its
      own message }
    R := VmCore.Index(Obj);
    V := TVmInt(VmCore.Ob(R));
    if V.IsBig then
      raise VmCore.OverflowErr('timestamp out of range for platform ' +
        'time_t');
    Secs := V.V;
  end;
end;

{ tmtotuple: the struct_time object of the fields that TimeX gives }
function StructTimeRef(const T: TimeX.TStructTime): TRef;
var
  Values: TRefs;
begin
  SetLength(Values, 11);
  Values[0] := VmCore.NewInt(T.TmYear);
  Values[1] := VmCore.NewInt(T.TmMon);
  Values[2] := VmCore.NewInt(T.TmMday);
  Values[3] := VmCore.NewInt(T.TmHour);
  Values[4] := VmCore.NewInt(T.TmMin);
  Values[5] := VmCore.NewInt(T.TmSec);
  Values[6] := VmCore.NewInt(T.TmWday);
  Values[7] := VmCore.NewInt(T.TmYday);
  Values[8] := VmCore.NewInt(T.TmIsdst);
  if T.HasZone then
    Values[9] := VmCore.NewStr(T.TmZone)
  else
    Values[9] := VmCore.NoneO;
  if T.HasGmtoff then
    Values[10] := VmCore.NewInt(T.TmGmtoff)
  else
    Values[10] := VmCore.NoneO;
  Result := NewSeq(tyStructTime, Values);
end;

{ gettmarg: the tuple argument of mktime, asctime and strftime.
  Fn is the name in the message of the count error }
function GetTmArgOf(Arg: TVmObj; const Fn: string): TimeX.TStructTime;
var
  T: TVmTuple;
  F: array[0..8] of Integer;
  V: TVmObj;
  R: TRef;
  W: TVmInt;
  I: Integer;
begin
  if not VmCore.IsTuple(Arg) then
    raise VmCore.TypeErr('Tuple or struct_time argument required');
  T := TVmTuple(Arg);
  if T.Count <> 9 then
    raise VmCore.TypeErr(Fn + '(): illegal time tuple argument');
  { PyArg_ParseTuple with "iiiiiiiii" converts from left to right }
  for I := 0 to 8 do
    F[I] := ArgParseInt(VmCore.Ob(T.A[I]));
  if F[0] < Low(Integer) + 1900 then
    raise VmCore.OverflowErr('year out of range');
  Result := Default(TimeX.TStructTime);
  Result.TmYear := F[0];
  Result.TmMon := F[1];
  Result.TmMday := F[2];
  Result.TmHour := F[3];
  Result.TmMin := F[4];
  Result.TmSec := F[5];
  Result.TmWday := F[6];
  Result.TmYday := F[7];
  Result.TmIsdst := F[8];
  { only an exact struct_time gives tm_zone and tm_gmtoff, as the
    Py_IS_TYPE check of gettmarg does }
  if Arg.Typ = tyStructTime then
  begin
    V := VmCore.Ob(TVmStructSeq(Arg).Hidden[0]);
    if V <> VmCore.NoneO then
    begin
      { PyUnicode_AsUTF8 }
      if not VmCore.IsStr(V) then
        raise VmCore.TypeErr('bad argument type for built-in operation');
      Result.HasZone := True;
      Result.TmZone := VmCore.SOf(V);
    end;
    V := VmCore.Ob(TVmStructSeq(Arg).Hidden[1]);
    if V <> VmCore.NoneO then
    begin
      { PyLong_AsLong }
      R := VmCore.Index(V);
      W := TVmInt(VmCore.Ob(R));
      if W.IsBig then
        raise VmCore.OverflowErr('Python int too large to convert to ' +
          'C long');
      Result.HasGmtoff := True;
      Result.TmGmtoff := W.V;
    end;
  end;
end;

{ repr(type(O)): <class 'name'>, with the module unless it is
  builtins; this is the message of the isinstance check of
  _strptime.py }
function ClassRefOf(O: TVmObj): string;
var
  T: TVmType;
  M: string;
begin
  if VmCore.IsType(O) then
    T := VmCore.tyType
  else
    T := O.Typ;
  try
    M := VmCore.SRef(VmCore.TypeModule(T));
  except
    on E: VmCore.EVmError do
      M := 'builtins';
  end;
  if M = 'builtins' then
    Result := '<class ''' + VmCore.TypeQualName(T) + '''>'
  else
    Result := '<class ''' + M + '.' + VmCore.TypeQualName(T) + '''>';
end;

{ the message of the converters of PyArg_ParseTuple for an argument
  that must be a string: seterror with the converterr text }
procedure ArgMustBeStr(const Fn: string; I: Integer; O: TVmObj);
begin
  raise VmCore.TypeErr(Fn + '() argument ' + IntToStr(I + 1) +
    ' must be str, not ' + ArgTypeName(O));
end;

{ time.time }
function TimeTime(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewFloat(TimeX.PyTime);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;

function TimeTimeNs(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewInt(TimeX.PyTimeNs);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;

function TimeMonotonic(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewFloat(TimeX.Monotonic);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;

function TimeMonotonicNs(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewInt(TimeX.MonotonicNs);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;

function TimePerfCounter(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewFloat(TimeX.PerfCounter);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;

function TimePerfCounterNs(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewInt(TimeX.PerfCounterNs);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;

function TimeProcessTime(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewFloat(TimeX.ProcessTime);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;

function TimeProcessTimeNs(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewInt(TimeX.ProcessTimeNs);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;

function TimeThreadTime(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewFloat(TimeX.ThreadTime);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;

function TimeThreadTimeNs(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewInt(TimeX.ThreadTimeNs);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;

{$IFDEF UNIX}
{ time.clock_gettime: PyArg_ParseTuple with "i:clock_gettime" }
function TimeClockGetTime(S: TVmObj; const A: TArgs): TRef;
var
  Id: Integer;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('clock_gettime() takes no keyword arguments');
  ArgCount('clock_gettime', A.N, 1, 1);
  Id := ArgParseInt(A.Arg(0));
  try
    Result := VmCore.NewFloat(TimeX.ClockGetTime(Id));
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;

function TimeClockGetTimeNs(S: TVmObj; const A: TArgs): TRef;
var
  Id: Integer;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('clock_gettime_ns() takes no keyword arguments');
  ArgCount('clock_gettime', A.N, 1, 1);
  Id := ArgParseInt(A.Arg(0));
  try
    Result := VmCore.NewInt(TimeX.ClockGetTimeNs(Id));
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;

{ time.clock_settime: "iO:clock_settime" and _PyTime_FromSecondsObject
  with _PyTime_ROUND_FLOOR }
function TimeClockSetTime(S: TVmObj; const A: TArgs): TRef;
var
  Id: Integer;
  Ns: Int64;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('clock_settime() takes no keyword arguments');
  ArgCount('clock_settime', A.N, 2, 2);
  Id := ArgParseInt(A.Arg(0));
  TimeFromSecondsFloor(A.Arg(1), Ns);
  try
    TimeX.ClockSetTimeNs(Id, Ns);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
  Result := VmCore.NoneO;
end;

{ time.clock_settime_ns: the C source parses it with "iO:clock_settime"
  too, and _PyTime_FromNanosecondsObject wants a PyLong, not an index }
function TimeClockSetTimeNs(S: TVmObj; const A: TArgs): TRef;
var
  Id: Integer;
  V: TVmInt;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('clock_settime_ns() takes no keyword arguments');
  ArgCount('clock_settime', A.N, 2, 2);
  Id := ArgParseInt(A.Arg(0));
  if not VmCore.IsInt(A.Arg(1)) then
    raise VmCore.TypeErr('expect int, got ' + A.Arg(1).Typ.Name);
  V := TVmInt(A.Arg(1));
  if V.IsBig then
    raise VmCore.OverflowErr('timestamp too large to convert to C ' +
      '_PyTime_t');
  try
    TimeX.ClockSetTimeNs(Id, V.V);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
  Result := VmCore.NoneO;
end;

function TimeClockGetRes(S: TVmObj; const A: TArgs): TRef;
var
  Id: Integer;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('clock_getres() takes no keyword arguments');
  ArgCount('clock_getres', A.N, 1, 1);
  Id := ArgParseInt(A.Arg(0));
  try
    Result := VmCore.NewFloat(TimeX.ClockGetRes(Id));
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;
{$ENDIF}

{ time.sleep: METH_O, _PyTime_FromSecondsObject with _PyTime_ROUND_TIMEOUT }
function TimeSleep(S: TVmObj; const A: TArgs): TRef;
var
  Ns: Int64;
begin
  TimeFromSeconds(A.Arg(0), Ns);
  if Ns < 0 then
    raise VmCore.ValueErr('sleep length must be non-negative');
  try
    { PySleep takes seconds; a wait is not exact to a nanosecond }
    TimeX.PySleep(Ns / 1e9);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
  Result := VmCore.NoneO;
end;

{ parse_time_t_args with "|O:gmtime" }
function TimeGmtime(S: TVmObj; const A: TArgs): TRef;
var
  Secs: Int64;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('gmtime() takes no keyword arguments');
  ArgCount('gmtime', A.N, 0, 1);
  if (A.N = 0) or (A.Arg(0) = VmCore.NoneO) then
  begin
    try
      Result := StructTimeRef(TimeX.GmTime);
    except
      on E: EPyError do
        raise VmExc.FromPascal(E);
    end;
  end
  else
  begin
    TimeTFromObject(A.Arg(0), Secs);
    try
      Result := StructTimeRef(TimeX.GmTime(Secs));
    except
      on E: EPyError do
        raise VmExc.FromPascal(E);
    end;
  end;
end;

{ parse_time_t_args with "|O:localtime" }
function TimeLocaltime(S: TVmObj; const A: TArgs): TRef;
var
  Secs: Int64;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('localtime() takes no keyword arguments');
  ArgCount('localtime', A.N, 0, 1);
  if (A.N = 0) or (A.Arg(0) = VmCore.NoneO) then
  begin
    try
      Result := StructTimeRef(TimeX.LocalTime);
    except
      on E: EPyError do
        raise VmExc.FromPascal(E);
    end;
  end
  else
  begin
    TimeTFromObject(A.Arg(0), Secs);
    try
      Result := StructTimeRef(TimeX.LocalTime(Secs));
    except
      on E: EPyError do
        raise VmExc.FromPascal(E);
    end;
  end;
end;

{ time.asctime: PyArg_UnpackTuple(args, "asctime", 0, 1, &tup), then
  gettmarg and checktm, which TimeX.AscTime does }
function TimeAsctime(S: TVmObj; const A: TArgs): TRef;
var
  T: TimeX.TStructTime;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('asctime() takes no keyword arguments');
  if A.N > 1 then
    raise VmCore.TypeErr('asctime expected at most 1 argument, got ' +
      IntToStr(A.N));
  if A.N = 0 then
  begin
    try
      Result := VmCore.NewStr(TimeX.AscTime);
    except
      on E: EPyError do
        raise VmExc.FromPascal(E);
    end;
  end
  else
  begin
    T := GetTmArgOf(A.Arg(0), 'asctime');
    try
      Result := VmCore.NewStr(TimeX.AscTime(T));
    except
      on E: EPyError do
        raise VmExc.FromPascal(E);
    end;
  end;
end;

{ parse_time_t_args with "|O:ctime" }
function TimeCtime(S: TVmObj; const A: TArgs): TRef;
var
  Secs: Int64;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('ctime() takes no keyword arguments');
  ArgCount('ctime', A.N, 0, 1);
  if (A.N = 0) or (A.Arg(0) = VmCore.NoneO) then
  begin
    try
      Result := VmCore.NewStr(TimeX.CTime);
    except
      on E: EPyError do
        raise VmExc.FromPascal(E);
    end;
  end
  else
  begin
    TimeTFromObject(A.Arg(0), Secs);
    try
      Result := VmCore.NewStr(TimeX.CTime(Secs));
    except
      on E: EPyError do
        raise VmExc.FromPascal(E);
    end;
  end;
end;

{ time.mktime: METH_O, gettmarg without checktm }
function TimeMktime(S: TVmObj; const A: TArgs): TRef;
var
  T: TimeX.TStructTime;
begin
  T := GetTmArgOf(A.Arg(0), 'mktime');
  try
    Result := VmCore.NewFloat(TimeX.MkTime(T));
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
end;

{ time.strftime: PyArg_ParseTuple with "U|O:strftime" }
function TimeStrftime(S: TVmObj; const A: TArgs): TRef;
var
  T: TimeX.TStructTime;
  Fmt: string;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('strftime() takes no keyword arguments');
  ArgCount('strftime', A.N, 1, 2);
  if not VmCore.IsStr(A.Arg(0)) then
    ArgMustBeStr('strftime', 0, A.Arg(0));
  Fmt := VmCore.SOf(A.Arg(0));
  if A.N = 1 then
  begin
    try
      Result := VmCore.NewStr(TimeX.StrFTime(Fmt));
    except
      on E: EPyError do
        raise VmExc.FromPascal(E);
    end;
  end
  else
  begin
    T := GetTmArgOf(A.Arg(1), 'strftime');
    try
      Result := VmCore.NewStr(TimeX.StrFTime(Fmt, T));
    except
      on E: EPyError do
        raise VmExc.FromPascal(E);
    end;
  end;
end;

{ time.strptime: the C wrapper calls _strptime._strptime_time, which is
  Lib/_strptime.py; TimeX.StrPTime is the port of it, with the argument
  checks of _strptime_time here }
function TimeStrptime(S: TVmObj; const A: TArgs): TRef;
var
  Data, Fmt: string;
  T: TimeX.TStructTime;
  I: Integer;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('strptime() takes no keyword arguments');
  if A.N = 0 then
    raise VmCore.TypeErr('_strptime_time() missing 1 required ' +
      'positional argument: ''data_string''');
  if A.N > 2 then
    raise VmCore.TypeErr('_strptime_time() takes from 1 to 2 ' +
      'positional arguments but ' + IntToStr(A.N) + ' were given');
  { the isinstance check of _strptime, over the arguments that were
    given; the default format is a string }
  for I := 0 to A.N - 1 do
    if not VmCore.IsStr(A.Arg(I)) then
      raise VmCore.TypeErr('strptime() argument ' + IntToStr(I) +
        ' must be str, not ' + ClassRefOf(A.Arg(I)));
  Data := VmCore.SOf(A.Arg(0));
  if A.N = 2 then
    Fmt := VmCore.SOf(A.Arg(1))
  else
    Fmt := '%a %b %d %H:%M:%S %Y';
  try
    T := TimeX.StrPTime(Data, Fmt);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
  Result := StructTimeRef(T);
end;

{$IFDEF UNIX}
{ time.tzset: tzset() and init_timezone again, which resets the
  attributes of the module }
function TimeTzset(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDict;
  Names: TStringArray;
begin
  try
    TimeX.TzSet;
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
  D := VmCore.InstDict(S);
  D.PutS('timezone', VmCore.Ob(VmCore.NewInt(TimeX.TimeZone)));
  D.PutS('altzone', VmCore.Ob(VmCore.NewInt(TimeX.AltZone)));
  D.PutS('daylight', VmCore.Ob(VmCore.NewInt(TimeX.Daylight)));
  Names := TimeX.TzName;
  D.PutS('tzname', VmCore.Ob(VmCore.Tuple2(
    VmCore.Ob(VmCore.NewStr(Names[0])),
    VmCore.Ob(VmCore.NewStr(Names[1])))));
  Result := VmCore.NoneO;
end;
{$ENDIF}

{ time.get_clock_info: "s:get_clock_info", then a namespace of the
  four values, in the order of the C source }
function TimeGetClockInfo(S: TVmObj; const A: TArgs): TRef;
var
  Name: string;
  C: TimeX.TClockInfo;
  Ns: TRef;
  D: TVmDict;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('get_clock_info() takes no keyword arguments');
  ArgCount('get_clock_info', A.N, 1, 1);
  if not VmCore.IsStr(A.Arg(0)) then
    ArgMustBeStr('get_clock_info', 0, A.Arg(0));
  Name := VmCore.SOf(A.Arg(0));
  if Pos(#0, Name) > 0 then
    raise VmCore.ValueErr('embedded null character');
  try
    C := TimeX.GetClockInfo(Name);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
  Ns := VmTypes.NewNamespace;
  D := VmCore.InstDict(VmCore.Ob(Ns));
  D.PutS('implementation',
    VmCore.Ob(VmCore.NewStr(C.ImplementationName)));
  D.PutS('monotonic', VmCore.Ob(VmCore.NewBool(C.Monotonic)));
  D.PutS('adjustable', VmCore.Ob(VmCore.NewBool(C.Adjustable)));
  D.PutS('resolution', VmCore.Ob(VmCore.NewFloat(C.Resolution)));
  Result := Ns;
end;

function MakeTime: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
  Names: TStringArray;
begin
  M := VmTypes.NewModule('time');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  VmTypes.AddFunc(Mo, 'time', @TimeTime, mkNoArgs);
  VmTypes.AddFunc(Mo, 'time_ns', @TimeTimeNs, mkNoArgs);
{$IFDEF UNIX}
  VmTypes.AddFunc(Mo, 'clock_gettime', @TimeClockGetTime, mkAny);
  VmTypes.AddFunc(Mo, 'clock_gettime_ns', @TimeClockGetTimeNs, mkAny);
  VmTypes.AddFunc(Mo, 'clock_settime', @TimeClockSetTime, mkAny);
  VmTypes.AddFunc(Mo, 'clock_settime_ns', @TimeClockSetTimeNs, mkAny);
  VmTypes.AddFunc(Mo, 'clock_getres', @TimeClockGetRes, mkAny);
{$ENDIF}
  VmTypes.AddFunc(Mo, 'sleep', @TimeSleep, mkOne);
  VmTypes.AddFunc(Mo, 'gmtime', @TimeGmtime, mkAny);
  VmTypes.AddFunc(Mo, 'localtime', @TimeLocaltime, mkAny);
  VmTypes.AddFunc(Mo, 'asctime', @TimeAsctime, mkAny);
  VmTypes.AddFunc(Mo, 'ctime', @TimeCtime, mkAny);
  VmTypes.AddFunc(Mo, 'mktime', @TimeMktime, mkOne);
  VmTypes.AddFunc(Mo, 'strftime', @TimeStrftime, mkAny);
  VmTypes.AddFunc(Mo, 'strptime', @TimeStrptime, mkAny);
{$IFDEF UNIX}
  VmTypes.AddFunc(Mo, 'tzset', @TimeTzset, mkNoArgs);
{$ENDIF}
  VmTypes.AddFunc(Mo, 'monotonic', @TimeMonotonic, mkNoArgs);
  VmTypes.AddFunc(Mo, 'monotonic_ns', @TimeMonotonicNs, mkNoArgs);
  VmTypes.AddFunc(Mo, 'process_time', @TimeProcessTime, mkNoArgs);
  VmTypes.AddFunc(Mo, 'process_time_ns', @TimeProcessTimeNs, mkNoArgs);
  VmTypes.AddFunc(Mo, 'thread_time', @TimeThreadTime, mkNoArgs);
  VmTypes.AddFunc(Mo, 'thread_time_ns', @TimeThreadTimeNs, mkNoArgs);
  VmTypes.AddFunc(Mo, 'perf_counter', @TimePerfCounter, mkNoArgs);
  VmTypes.AddFunc(Mo, 'perf_counter_ns', @TimePerfCounterNs, mkNoArgs);
  VmTypes.AddFunc(Mo, 'get_clock_info', @TimeGetClockInfo, mkAny);
  { init_timezone }
  D.PutS('timezone', VmCore.Ob(VmCore.NewInt(TimeX.TimeZone)));
  D.PutS('altzone', VmCore.Ob(VmCore.NewInt(TimeX.AltZone)));
  D.PutS('daylight', VmCore.Ob(VmCore.NewInt(TimeX.Daylight)));
  Names := TimeX.TzName;
  D.PutS('tzname', VmCore.Ob(VmCore.Tuple2(
    VmCore.Ob(VmCore.NewStr(Names[0])),
    VmCore.Ob(VmCore.NewStr(Names[1])))));
{$IFDEF UNIX}
  D.PutS('CLOCK_REALTIME', VmCore.Ob(VmCore.NewInt(TimeX.CLOCK_REALTIME)));
  D.PutS('CLOCK_MONOTONIC',
    VmCore.Ob(VmCore.NewInt(TimeX.CLOCK_MONOTONIC)));
  D.PutS('CLOCK_MONOTONIC_RAW',
    VmCore.Ob(VmCore.NewInt(TimeX.CLOCK_MONOTONIC_RAW)));
{$IFDEF DARWIN}
  D.PutS('CLOCK_UPTIME_RAW',
    VmCore.Ob(VmCore.NewInt(TimeX.CLOCK_UPTIME_RAW)));
{$ENDIF}
  D.PutS('CLOCK_PROCESS_CPUTIME_ID',
    VmCore.Ob(VmCore.NewInt(TimeX.CLOCK_PROCESS_CPUTIME_ID)));
  D.PutS('CLOCK_THREAD_CPUTIME_ID',
    VmCore.Ob(VmCore.NewInt(TimeX.CLOCK_THREAD_CPUTIME_ID)));
{$ENDIF}
  D.PutS('_STRUCT_TM_ITEMS', VmCore.Ob(VmCore.NewInt(11)));
  D.PutS('struct_time', tyStructTime);
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(TimeDoc)));
  Result := M;
end;

procedure Register;
begin
  VmEval.RegisterModule('sys', @MakeSys);
  VmEval.RegisterModule('_abc', @MakeAbc);
  VmEval.RegisterModule('_weakref', @MakeWeakref);
  VmEval.RegisterModule('atexit', @MakeAtexit);
  VmEval.RegisterModule('gc', @MakeGc);
  VmEval.RegisterModule('errno', @MakeErrno);
  VmEval.RegisterModule('_thread', @MakeThread);
  VmEval.RegisterModule('_typing', @MakeTyping);
  VmEval.RegisterModule('_signal', @MakeSignal);
  VmEval.RegisterModule('time', @MakeTime);
end;

end.
