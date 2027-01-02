unit VmFunc;

{ VmFunc - code objects, functions, frames and generators of the virtual
  machine.

  A translation of Objects/codeobject.c, funcobject.c, frameobject.c and
  genobject.c (generator, coroutine, async generator) of CPython v3.12.15,
  and of initialize_locals of Python/ceval.c.

  Adaptations:
  - A code object (TVmCode) wraps the TPyCode of the compiler and keeps the
    constants as objects (Consts), the decoded instructions (Instrs) and the
    interned names. Instrs holds one entry per instruction, not per code
    unit: EXTENDED_ARG is folded into Arg, Own is the code unit of the
    instruction and Next the code unit behind it and its caches.
  - The wrapper of a code constant owns a private copy (Clone) of its
    TPyCode, as ObjToConst clones in the other direction: a function keeps
    its code valid after the wrapper of the enclosing code is freed.
  - CallFunction runs the frame of a generator function from its first
    instruction, as _PyEval_Vector does: COPY_FREE_VARS and MAKE_CELL can
    stand before the RETURN_GENERATOR, which makes the generator and
    returns it. NewGen still assumes the RETURN_GENERATOR at unit 0; the
    eval loop corrects the resume point to behind the instruction that
    ran.
  - The cached attribute objects of a code object (co_consts, co_names,
    co_varnames, co_code and the others) live in Cache, as _co_cached does
    in CPython, so that repeated attribute reads give the same object.
  - A co_consts item that is not a constant of the compiler (only possible
    through code.replace or the code constructor) is kept as the object
    itself in Consts; the TPyCode of PyCodes cannot hold it and keeps None
    in its place. Comparison and hash use the objects, as CPython does with
    _PyCode_ConstantKey.
  - CPython 3.12 has no suggestion for an unexpected keyword argument (that
    came in 3.13); MakeFrame gives the exact 3.12 messages. The suggestions
    for a NameError need the data of the innermost frame, which this unit
    gives through VmExc.FrameSugData.
  - The special methods of the C types that CPython wires through
    PyAsyncMethods (am_await, am_aiter, am_anext) are the slots sAwait,
    sAIter and sANext; am_send has no slot, VmEval calls GenSend directly.
  - The recursion check of _PyEval_EvalFrame (_Py_EnterRecursivePy) is done
    by the owner of EvalFrame (VmEval), not here.
  - The exception that a generator handles while it runs (gi_exc_state) is
    saved in ExcInfo and swapped through ExcInfoGet/ExcInfoSet, which VmEval
    sets; the chaining of a thrown exception (__context__) is done by the
    eval loop that raises it.
  - f_lineno can only be set in a trace function; the event that is being
    reported comes through TraceEvent (VmEval). Without it the setter gives
    "f_lineno can only be set in a trace function", as CPython does outside
    a trace function.
  - Sizes (__sizeof__) are those of a 64-bit CPython: code 192 + 2 per code
    unit, rounded up to 8; frame 120 + 8 per localsplus and stack slot;
    generator, coroutine and async generator 144 + 8 per slot. The size of
    a function is that of object.__sizeof__, as in CPython.
  - co_lnotab and the deprecated signatures of throw() and athrow() warn
    through VmTypes.WarnHook when it is set; without VmEval there is no
    warning. The _warn_unawaited_coroutine hook of the warnings module is
    not called; the RuntimeWarning goes through WarnHook too.
  - The watchers of codeobject.c and funcobject.c (PyCode_AddWatcher,
    PyFunction_AddWatcher) and the co_extra data have no Python-visible
    effect and are not ported.
  - The contract of EvalFrame: the caller (CallFunction, GenSendEx2) sets
    fsRunning and swaps the exception state; EvalFrame runs the instructions
    from IP on, sets LastI to each instruction it begins, sets fsSuspended
    and returns the yielded value at a yield, and returns the result at a
    return; the caller then sets fsDone. EvalFrame must not touch
    ExcInfoGet/ExcInfoSet. IP is the code unit to go on with, LastI the one
    last begun; NewGen starts at IP 1 with LastI 0, because the
    RETURN_GENERATOR of unit 0 has already run at the creation of the
    generator.
  - A finished frame keeps its last locals, stack and line: CPython copies
    them into the frame object (take_ownership) when the generator releases
    its frame. Here the generator drops the ownership (Gen := nil) but keeps
    pointing at the frame, so gi_frame gives None, __sizeof__ still works
    and a held frame object reads as in CPython; only an explicit clear
    empties it. FrameGetVar therefore does not hide the locals of a done
    frame.
  - The f_lineno setter sets LastI to the found instruction and IP to it
    (running frame) or to the next unit (suspended frame), mirroring
    prev_instr and the resume at prev_instr + 1.
  - gen_close reads the exception handler depth from the opcode byte of the
    yield instruction, as the C does; that byte is never 1, so the branch is
    dead, as it is there.
  - mark_stacks raises SystemError where the C asserts (opCACHE,
    opRESERVED, INVALID_STACK_EFFECT).
  - The iterator protocol of the generators ends with nil, and the value of
    the StopIteration stands in VmCore.StopValue and in TVmExc.Extra[0].
  - The f_trace_opcodes setter does not set the interpreter-wide
    f_opcode_trace_set flag; VmEval reads the field of the frame. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyCodes, VmCore;

type
  { an instruction, decoded: EXTENDED_ARG is already in Arg, and Next is the
    place behind it and its caches. All places count code units. }
  TVmInstr = record
    Op, Arg, Next, Own: Integer;
  end;

  TVmCode = class(TVmObj)
  public
    Code: TPyCode;
    { Code belongs to this object }
    Owns: Boolean;
    Instrs: array of TVmInstr;
    { the index of the first instruction that tracing can instrument,
      and for each instruction whether it starts a line run:
      initialize_lines of instrumentation.c instruments only those
      slots with INSTRUMENTED_LINE }
    FirstTraceable: Integer;
    LineStart: array of Boolean;
    Consts: TRefs;
    { interned }
    Names, LocalNames: array of TVmStr;
    Name, QualName, FileName: TRef;
    NLocals, NCells, NFree, NLocalsPlus: Integer;
    { the cached attribute objects, by the ccXxx constants below }
    Cache: TRefs;
    destructor Destroy; override;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
    { the line of a code unit, or -1 }
    function LineAt(Instr: Integer): Integer;
    { the entry of the exception table for a code unit }
    function FindHandler(Instr: Integer; out Target, Level: Integer;
      out LastI: Boolean): Boolean;
  end;

  { the places in Cache of a code object }
  TCodeCache = (ccConsts, ccNames, ccLocalsPlus, ccLineTable, ccExcTable,
    ccVarnames, ccCellvars, ccFreevars, ccCode, ccLnotab);

  TVmFunction = class(TVmObj)
  public
    Code, Globals, Builtins, Name, QualName, Module, Doc, Defaults,
      KwDefaults, Closure, Annotations, TypeParams: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  TFrameState = (fsCreated, fsRunning, fsSuspended, fsDone);

  TVmFrame = class(TVmObj)
  public
    Func, Code, Globals, Builtins: TRef;
    { a mapping, or nil in a function }
    Locals: TRef;
    { the local variables, the cells, the free variables and then the
      stack }
    Fast: TRefs;
    { how many of the stack are in use }
    SP: Integer;
    { the code unit to go on with, and the last one that was begun }
    IP, LastI: Integer;
    { the frame that called this one }
    Back: TRef;
    State: TFrameState;
    { the generator that it belongs to, not counted }
    Gen: TVmObj;
    { the exceptions being handled in it, the innermost last }
    ExcStack: TRefs;
    TraceFn: TRef;
    TraceLines, TraceOpcodes: Boolean;
    { f_locals has been read and not written back }
    FastAsLocals: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
    { PyFrame_FastToLocals: locals() }
    function GetLocals: TRef;
    { PyFrame_LocalsToFast }
    procedure LocalsToFast;
  end;

  TGenKind = (gkGenerator, gkCoroutine, gkAsyncGen);

  TVmGen = class(TVmObj)
  public
    Kind: TGenKind;
    Frame, Name, QualName, Origin: TRef;
    { sys.exc_info() while it is suspended }
    ExcInfo: TRefs;
    Finalizer: TRef;
    HooksInited, Closed, RunningAsync: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { the iterator of co_lines(): the code and the precomputed lines }
  TVmLineIter = class(TVmObj)
  public
    Code: TRef;
    Lines: TCodeLines;
    Pos: Integer;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { the iterator of co_positions() }
  TVmPosIter = class(TVmObj)
  public
    Code: TRef;
    Positions: TCodePositions;
    Pos: Integer;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { the state of an asend or athrow awaitable }
  TAwaitState = (awsInit, awsIter, awsClosed);

  { async_generator_asend: the generator, the value to send (nil in the
    __anext__ mode) and the state }
  TVmAsend = class(TVmObj)
  public
    Gen, SendVal: TRef;
    State: TAwaitState;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { async_generator_athrow: the generator, the arguments as a tuple (nil in
    the aclose mode) and the state }
  TVmAthrow = class(TVmObj)
  public
    Gen, Args: TRef;
    State: TAwaitState;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { async_generator_wrapped_value: the value of an async yield }
  TVmWrapped = class(TVmObj)
  public
    Val: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { coroutine_wrapper: the __await__ of a coroutine }
  TVmCoroWrapper = class(TVmObj)
  public
    Coro: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

var
  tyCode, tyFunction, tyFrame, tyGenerator, tyCoroutine, tyAsyncGen,
    tyCoroWrapper: TVmType;
  tyLineIter, tyPosIter, tyAsend, tyAthrow, tyWrapped: TVmType;
  { _PyEval_EvalFrame, set by VmEval: runs the frame until it returns or
    yields; the state of the frame says which. With Throw the exception is
    raised at the place where the frame is suspended. }
  EvalFrame: function(F: TVmFrame; Throw: EVmError): TRef = nil;
  { the builtins of the interpreter, for globals without __builtins__; set
    by VmEval }
  InterpBuiltins: function: TRef = nil;
  { sys.exc_info() of the thread, to save and restore it around a generator;
    set by VmEval }
  ExcInfoGet: function: TRef = nil;
  ExcInfoSet: procedure(E: TRef) = nil;
  { the running frame, for the cr_origin of a coroutine; set by VmEval }
  RunningFrame: function: TVmFrame = nil;
  { sys.get_coroutine_origin_tracking_depth; set by VmMods }
  OriginDepth: Integer = 0;
  { the monitoring event being reported (what_event), or -1 outside one;
    set by VmEval. f_lineno can only be set inside a trace function. }
  TraceEvent: function: Integer = nil;
  { the global trace and profile functions of sys.settrace and
    sys.setprofile, or nil; set by VmModSys. Tracing counts the calls
    of such a function that are running, and no event is reported
    while it is not zero. TraceActive says whether either function is
    set, and is what the eval loop tests. OpcodeTraceSet is the sticky
    f_opcode_trace_set of the interpreter, and OpcodeEvents says
    whether the last settrace enabled the instruction events. }
  TraceObj, ProfileObj: TRef;
  Tracing: Integer;
  TraceActive, OpcodeTraceSet, OpcodeEvents: Boolean;
  { sys.get_asyncgen_hooks: the finalizer and the firstiter hook, or nil;
    set by VmMods }
  AsyncGenFinalizer: function: TRef = nil;
  AsyncGenFirstIter: function: TRef = nil;

const
  { the monitoring events, pycore_instruments.h }
  evPyStart = 0;
  evPyResume = 1;
  evPyReturn = 2;
  evPyYield = 3;
  evCall = 4;
  evLine = 5;
  evInstruction = 6;
  evJump = 7;
  evBranch = 8;
  evRaise = 10;
  evExcHandled = 11;
  evPyUnwind = 12;
  evPyThrow = 13;
  evCReturn = 15;
  evCRaise = 16;

{ the object of a code object of the compiler; those among its constants
  come with it }
function NewCode(C: TPyCode; Owns: Boolean): TRef;
function NewFunction(Code: TVmObj; Globals: TVmDict; QualName: TVmObj): TRef;
{ _PyEval_Vector without running: a frame of F with the arguments in place,
  with CPython's errors for the wrong ones }
function MakeFrame(F: TVmFunction; const A: TArgs): TRef;
{ calls F: runs the frame, or makes the generator }
function CallFunction(F: TVmObj; const A: TArgs): TRef;
function NewGen(Frame: TVmFrame): TRef;
{ gen_send_ex: True: it has yielded R; False: it has returned R }
function GenSend(G: TVmGen; V: TVmObj; out R: TRef): Boolean;
function GenThrow(G: TVmGen; E: TVmObj; out R: TRef): Boolean;
procedure GenClose(G: TVmGen);
{ _PyCoro_GetAwaitableIter }
function AwaitIter(O: TVmObj): TRef;
{ _PyAsyncGenValueWrapperNew: the wrapper of an async yield, which VmEval
  makes where an async generator yields }
function NewWrapped(V: TVmObj): TRef;
{ _PyGen_yf: the iterator of a yield from, or nil }
function GenYieldFrom(G: TVmGen): TRef;
{ _PyFrame_LocalsToFast with the clear flag, for VmEval }
procedure FrameLocalsToFast(F: TVmFrame; Clear: Boolean);
{ a varint of the exception table at P (1-based), and P behind it;
  parse_varint of pycore_code.h }
function ExcVarint(const Data: RawByteString; var P: Integer): Integer;
procedure InitFunc;

implementation

uses
  VmTypes, VmNum, VmSeq, VmExc, Opcode, BigNum;

{ ---- small helpers ---- }

function CodeOf(O: TVmObj): TVmCode; inline;
begin
  Result := TVmCode(O);
end;

function FrameOf(const R: TRef): TVmFrame; inline;
begin
  Result := TVmFrame(Ob(R));
end;

function GenOf(O: TVmObj): TVmGen; inline;
begin
  Result := TVmGen(O);
end;

type
  { dynamic arrays for the stack model, PyTypes has generic records }
  TIntDynArray = array of Integer;
  TInt64DynArray = array of Int64;

procedure GenFinalize(G: TVmGen); forward;

{ the message of _PyArg_BadArgument }
function BadArg(const Fn, Display, Expected: string; O: TVmObj): EVmError;
var
  T: string;
begin
  if O = NoneO then
    T := 'None'
  else
    T := O.Typ.Name;
  Result := TypeErr(Format('%.200s() %.200s must be %.50s, not %.50s',
    [Fn, Display, Expected, T]));
end;

{ _PyLong_AsInt: an int that fits in a C int }
function AsCInt(O: TVmObj): Integer;
var
  R: TRef;
  It: TVmInt;
  V: Int64;
begin
  R := VmCore.Index(O);
  It := TVmInt(Ob(R));
  if It.IsBig then
    raise OverflowErr('Python int too large to convert to C int');
  V := It.V;
  if (V > 2147483647) or (V < -2147483648) then
    raise OverflowErr('Python int too large to convert to C int');
  Result := Integer(V);
end;

{ all_name_chars(s): true iff s matches [a-zA-Z0-9_]* }
function AllNameChars(const S: string): Boolean;
var
  I: Integer;
  C: Char;
begin
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if not (C in ['a'..'z', 'A'..'Z', '0'..'9', '_']) then
      Exit(False);
  end;
  Result := True;
end;

{ ---- the constants of a code object ---- }

{ a compiler constant as an object; code constants come with it }
function ConstObj(const C: TPyConst): TRef; forward;

function ConstsObj(const Items: TPyConstArray): TRefs;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Items));
  for I := 0 to High(Items) do
    Result[I] := ConstObj(Items[I]);
end;

function ConstObj(const C: TPyConst): TRef;
var
  Items: TRefs;
  I: Integer;
  S: TVmSet;
begin
  Result := nil;
  case C.Kind of
    pcNone:
      Result := NoneO;
    pcEllipsis:
      Result := EllipsisO;
    pcBool:
      Result := NewBool(C.Bool);
    pcInt:
      Result := VmNum.IntFromText(C.Text, 10);
    pcFloat:
      Result := NewFloat(C.Num);
    pcComplex:
      Result := VmNum.NewComplex(C.Num, C.Imag);
    pcStr:
      if AllNameChars(C.Text) then
        Result := Intern(C.Text)
      else
        Result := NewStr(C.Text);
    pcBytes:
      Result := NewBytes(C.Text);
    pcTuple:
      Result := NewTuple(ConstsObj(C.Items));
    pcList:
      Result := ListOf(ConstsObj(C.Items));
    pcSet, pcFrozenSet:
      begin
        Result := VmSeq.NewSet(C.Kind = pcFrozenSet);
        S := TVmSet(Ob(Result));
        Items := ConstsObj(C.Items);
        for I := 0 to High(Items) do
          S.Add(Ob(Items[I]));
      end;
    pcDict:
      begin
        Result := NewDict;
        Items := ConstsObj(C.Items);
        I := 0;
        while I + 1 < Length(Items) do
        begin
          DictOf(Result).Put(Ob(Items[I]), Ob(Items[I + 1]));
          Inc(I, 2);
        end;
      end;
    pcCode:
      { a private copy, so that the wrapper lives independently of the
        wrapper of the code that holds the constant, as ObjToConst does
        in the other direction }
      Result := NewCode(C.Code.Clone, True);
    pcStopIteration:
      Result := exStopIteration;
  end;
end;

{ an object as a compiler constant, for code.replace and the constructor;
  what is not a constant becomes None in the TPyCode (see the header) }
function ObjToConst(O: TVmObj): TPyConst;
var
  I, N: Integer;
  Items: TPyConstArray;
  T: TVmTuple;
  Pos: Int64;
  K: TVmObj;
  Int: TVmInt;
begin
  Result := ConstNone;
  if O = NoneO then
    Exit;
  if O = EllipsisO then
  begin
    Result := ConstEllipsis;
    Exit;
  end;
  if O.Typ = tyBool then
  begin
    Result := ConstBool(O = TrueO);
    Exit;
  end;
  if O.Typ = tyInt then
  begin
    Int := TVmInt(O);
    if Int.IsBig then
    begin
      Result.Kind := pcInt;
      Result.Text := BigNum.BigToString(Int.Big);
    end
    else
      Result := ConstInt(Int.V);
    Exit;
  end;
  if O.Typ = tyFloat then
  begin
    Result := ConstFloat(TVmFloat(O).V);
    Exit;
  end;
  if O is TVmComplex then
  begin
    Result := ConstComplex(TVmComplex(O).Re, TVmComplex(O).Im);
    Exit;
  end;
  if O.Typ = tyStr then
  begin
    Result := ConstStr(TVmStr(O).S);
    Exit;
  end;
  if O.Typ = tyBytes then
  begin
    Result := ConstBytes(TVmBytes(O).S);
    Exit;
  end;
  if O.Typ = tyTuple then
  begin
    T := TVmTuple(O);
    SetLength(Items, T.Count);
    for I := 0 to T.Count - 1 do
      Items[I] := ObjToConst(T.Item(I));
    Result := ConstTuple(Items);
    Exit;
  end;
  if O is TVmSet then
  begin
    N := 0;
    Pos := 0;
    SetLength(Items, TVmSet(O).Used);
    while TVmSet(O).Next(Pos, K) do
    begin
      Items[N] := ObjToConst(K);
      Inc(N);
    end;
    SetLength(Items, N);
    if O.Typ = tyFrozenSet then
      Result := ConstFrozenSet(Items)
    else
      Result := ConstItems(pcSet, Items);
    Exit;
  end;
  if O is TVmCode then
  begin
    Result := ConstCode(CodeOf(O).Code.Clone);
    Exit;
  end;
  { not a constant of the compiler: None keeps the place }
  Result := ConstNone;
end;

{ ---- TVmCode ---- }

destructor TVmCode.Destroy;
begin
  Consts := nil;
  Names := nil;
  LocalNames := nil;
  Cache := nil;
  Name := nil;
  QualName := nil;
  FileName := nil;
  Instrs := nil;
  if Owns then
    Code.Free;
  Code := nil;
  inherited Destroy;
end;

procedure TVmCode.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  for I := 0 to High(Consts) do
    VmCore.PyVisit(V, Consts[I]);
  for I := 0 to High(Cache) do
    VmCore.PyVisit(V, Cache[I]);
  VmCore.PyVisit(V, Name);
  VmCore.PyVisit(V, QualName);
  VmCore.PyVisit(V, FileName);
end;

procedure TVmCode.ClearRefs;
var
  I: Integer;
begin
  inherited ClearRefs;
  for I := 0 to High(Consts) do
    Consts[I] := nil;
  for I := 0 to High(Cache) do
    Cache[I] := nil;
  Name := nil;
  QualName := nil;
  FileName := nil;
end;

function TVmCode.LineAt(Instr: Integer): Integer;
begin
  Result := Code.LineOf(Instr * 2);
end;

{ read a varint of the exception table at P (1-based), and advance P.
  Big-endian, as parse_varint of pycore_code.h: the first byte holds the
  high bits, each continuation byte adds 6 lower bits }
function ExcVarint(const Data: RawByteString; var P: Integer): Integer;
var
  B: Integer;
begin
  B := Ord(Data[P]);
  Inc(P);
  Result := B and 63;
  while (B and 64) <> 0 do
  begin
    B := Ord(Data[P]);
    Inc(P);
    Result := (Result shl 6) or (B and 63);
  end;
end;

{ get_exception_handler of ceval.c }
function TVmCode.FindHandler(Instr: Integer; out Target, Level: Integer;
  out LastI: Boolean): Boolean;
var
  Data: RawByteString;
  StartP, EndP, Scan, Mid, Offset, Size, Hand, Depth: Integer;
begin
  Result := False;
  Target := 0;
  Level := 0;
  LastI := False;
  Data := Code.ExceptionTable;
  if Length(Data) = 0 then
    Exit;
  StartP := 1;
  EndP := Length(Data) + 1;
  if EndP - StartP > 40 then
  begin
    Scan := StartP;
    Offset := ExcVarint(Data, Scan);
    if Offset > Instr then
      Exit;
    repeat
      Mid := StartP + ((EndP - StartP) shr 1);
      { scan back to the start of the entry }
      while (Ord(Data[Mid]) and 128) = 0 do
        Dec(Mid);
      Scan := Mid;
      Offset := ExcVarint(Data, Scan);
      if Offset > Instr then
        EndP := Mid
      else
        StartP := Mid;
    until EndP - StartP <= 40;
  end;
  Scan := StartP;
  while Scan < EndP do
  begin
    Offset := ExcVarint(Data, Scan);
    if Offset > Instr then
      Break;
    Size := ExcVarint(Data, Scan);
    if Offset + Size > Instr then
    begin
      Hand := ExcVarint(Data, Scan);
      Depth := ExcVarint(Data, Scan);
      Target := Hand;
      Level := Depth shr 1;
      LastI := (Depth and 1) <> 0;
      Exit(True);
    end;
    { skip to the next entry }
    while (Scan < EndP) and ((Ord(Data[Scan]) and 128) = 0) do
      Inc(Scan);
  end;
end;

{ _PyCode_New: the object of a compiler code object }
function NewCode(C: TPyCode; Owns: Boolean): TRef;
var
  V: TVmCode;
  B: RawByteString;
  I, K, N, U, Op, Arg, Ext, CurrentLine, Line: Integer;
  Target, Lo, Hi, Mid: Integer;
begin
  V := TVmCode.Create(tyCode);
  Result := V;
  V.Code := C;
  V.Owns := Owns;
  V.Name := NewStr(C.Name);
  V.QualName := NewStr(C.QualName);
  V.FileName := NewStr(C.Filename);
  V.NLocals := C.NLocals;
  V.NCells := Length(C.CellVars);
  V.NFree := Length(C.FreeVars);
  V.NLocalsPlus := Length(C.LocalsPlusNames);
  SetLength(V.Names, Length(C.Names));
  for I := 0 to High(C.Names) do
    V.Names[I] := Intern(C.Names[I]);
  SetLength(V.LocalNames, Length(C.LocalsPlusNames));
  for I := 0 to High(C.LocalsPlusNames) do
    V.LocalNames[I] := Intern(C.LocalsPlusNames[I]);
  SetLength(V.Consts, Length(C.Consts));
  for I := 0 to High(C.Consts) do
    V.Consts[I] := ConstObj(C.Consts[I]);
  SetLength(V.Cache, Ord(High(TCodeCache)) + 1);
  { the instructions, decoded }
  B := C.Code;
  N := Length(B) div 2;
  SetLength(V.Instrs, N + 1);
  K := 0;
  U := 0;
  while U < N do
  begin
    Op := Ord(B[U * 2 + 1]);
    Arg := Ord(B[U * 2 + 2]);
    Ext := 0;
    while (Op = opEXTENDED_ARG) and (U + 1 < N) do
    begin
      Ext := (Ext shl 8) or Arg;
      Inc(U);
      Op := Ord(B[U * 2 + 1]);
      Arg := Ord(B[U * 2 + 2]);
    end;
    Arg := (Ext shl 8) or Arg;
    V.Instrs[K].Op := Op;
    V.Instrs[K].Arg := Arg;
    V.Instrs[K].Own := U;
    Inc(U);
    Inc(U, OpCaches[Op]);
    V.Instrs[K].Next := U;
    Inc(K);
  end;
  SetLength(V.Instrs, K);
  { initialize_lines of instrumentation.c: the slots before the first
    resume are never instrumented, and of the rest only the first
    instruction of a line run; resume, end_for, end_send and
    end_async_for are never instrumented and do not start a run, and
    a slot without a line ends the run }
  I := 0;
  while (I < K) and (V.Instrs[I].Op <> opRESUME) do
    Inc(I);
  V.FirstTraceable := I;
  SetLength(V.LineStart, K);
  CurrentLine := -1;
  for I := V.FirstTraceable to K - 1 do
  begin
    Op := V.Instrs[I].Op;
    if (Op <> opRESUME) and (Op <> opEND_FOR) and (Op <> opEND_SEND)
      and (Op <> opEND_ASYNC_FOR) then
    begin
      Line := V.LineAt(V.Instrs[I].Own);
      V.LineStart[I] := (Line <> CurrentLine) and (Line >= 0);
      CurrentLine := Line;
    end;
  end;
  { the second pass of initialize_lines: the target of a jump is
    instrumented too, so that a jump to another line reports the line
    event at the target }
  for I := V.FirstTraceable to K - 1 do
  begin
    Op := V.Instrs[I].Op;
    Arg := V.Instrs[I].Arg;
    case Op of
      opPOP_JUMP_IF_FALSE, opPOP_JUMP_IF_TRUE, opPOP_JUMP_IF_NONE,
        opPOP_JUMP_IF_NOT_NONE, opJUMP_FORWARD:
        Target := V.Instrs[I].Next + Arg;
      opFOR_ITER, opSEND:
        Target := V.Instrs[I].Next + Arg + 1;
      opJUMP_BACKWARD, opJUMP_BACKWARD_NO_INTERRUPT:
        Target := V.Instrs[I].Next - Arg;
    else
      Continue;
    end;
    if V.LineAt(Target) < 0 then
      Continue;
    Lo := 0;
    Hi := K - 1;
    while Lo < Hi do
    begin
      Mid := (Lo + Hi) div 2;
      if V.Instrs[Mid].Own < Target then
        Lo := Mid + 1
      else
        Hi := Mid;
    end;
    if V.Instrs[Lo].Own = Target then
      V.LineStart[Lo] := True;
  end;
  Ob(Result).Track;
end;

{ ---- the cached attributes of a code object ---- }

function CodeCached(C: TVmCode; K: TCodeCache): TRef;
begin
  Result := C.Cache[Ord(K)];
end;

procedure CodeCachePut(C: TVmCode; K: TCodeCache; const R: TRef);
begin
  C.Cache[Ord(K)] := R;
end;

{ co_consts }
function CodeConstsTuple(C: TVmCode): TRef;
begin
  Result := CodeCached(C, ccConsts);
  if Result = nil then
  begin
    Result := NewTuple(C.Consts);
    CodeCachePut(C, ccConsts, Result);
  end;
end;

{ a tuple of the interned names of an array }
function NamesTuple(const A: array of TVmStr): TRef;
var
  Items: TRefs;
  I: Integer;
begin
  SetLength(Items, Length(A));
  for I := 0 to High(A) do
    Items[I] := A[I];
  Result := NewTuple(Items);
end;

{ co_names }
function CodeNamesTuple(C: TVmCode): TRef;
begin
  Result := CodeCached(C, ccNames);
  if Result = nil then
  begin
    Result := NamesTuple(C.Names);
    CodeCachePut(C, ccNames, Result);
  end;
end;

{ co_localsplusnames, which comparison and hash need }
function CodeLocalsPlusTuple(C: TVmCode): TRef;
begin
  Result := CodeCached(C, ccLocalsPlus);
  if Result = nil then
  begin
    Result := NamesTuple(C.LocalNames);
    CodeCachePut(C, ccLocalsPlus, Result);
  end;
end;

{ co_linetable }
function CodeLineTable(C: TVmCode): TRef;
begin
  Result := CodeCached(C, ccLineTable);
  if Result = nil then
  begin
    Result := NewBytes(C.Code.LineTable);
    CodeCachePut(C, ccLineTable, Result);
  end;
end;

{ co_exceptiontable }
function CodeExcTable(C: TVmCode): TRef;
begin
  Result := CodeCached(C, ccExcTable);
  if Result = nil then
  begin
    Result := NewBytes(C.Code.ExceptionTable);
    CodeCachePut(C, ccExcTable, Result);
  end;
end;

{ the names of one kind of localsplus, as a tuple }
function LocalsTuple(C: TVmCode; Kind: Byte; CacheKind: TCodeCache): TRef;
var
  Items: TRefs;
  I, N: Integer;
begin
  Result := CodeCached(C, CacheKind);
  if Result <> nil then
    Exit;
  SetLength(Items, C.NLocalsPlus);
  N := 0;
  for I := 0 to C.NLocalsPlus - 1 do
    if (C.Code.LocalsPlusKinds[I] and Kind) <> 0 then
    begin
      Items[N] := C.LocalNames[I];
      Inc(N);
    end;
  SetLength(Items, N);
  Result := NewTuple(Items);
  CodeCachePut(C, CacheKind, Result);
end;

{ co_code: the code as bytes; there is no specializing interpreter here }
function CodeCodeBytes(C: TVmCode): TRef;
begin
  Result := CodeCached(C, ccCode);
  if Result = nil then
  begin
    Result := NewBytes(C.Code.Code);
    CodeCachePut(C, ccCode, Result);
  end;
end;

{ ---- the getters of the code type ---- }

function CodeGetArgCount(S: TVmObj): TRef;
begin
  Result := NewInt(CodeOf(S).Code.ArgCount);
end;

function CodeGetPosOnly(S: TVmObj): TRef;
begin
  Result := NewInt(CodeOf(S).Code.PosOnlyArgCount);
end;

function CodeGetKwOnly(S: TVmObj): TRef;
begin
  Result := NewInt(CodeOf(S).Code.KwOnlyArgCount);
end;

function CodeGetStackSize(S: TVmObj): TRef;
begin
  Result := NewInt(CodeOf(S).Code.StackSize);
end;

function CodeGetFlags(S: TVmObj): TRef;
begin
  Result := NewInt(CodeOf(S).Code.Flags);
end;

function CodeGetNLocals(S: TVmObj): TRef;
begin
  Result := NewInt(CodeOf(S).NLocals);
end;

function CodeGetFirstLine(S: TVmObj): TRef;
begin
  Result := NewInt(CodeOf(S).Code.FirstLineNo);
end;

function CodeGetConsts(S: TVmObj): TRef;
begin
  Result := CodeConstsTuple(CodeOf(S));
end;

function CodeGetNames(S: TVmObj): TRef;
begin
  Result := CodeNamesTuple(CodeOf(S));
end;

function CodeGetFileName(S: TVmObj): TRef;
begin
  Result := CodeOf(S).FileName;
end;

function CodeGetName(S: TVmObj): TRef;
begin
  Result := CodeOf(S).Name;
end;

function CodeGetQualName(S: TVmObj): TRef;
begin
  Result := CodeOf(S).QualName;
end;

function CodeGetLineTable(S: TVmObj): TRef;
begin
  Result := CodeLineTable(CodeOf(S));
end;

function CodeGetExcTable(S: TVmObj): TRef;
begin
  Result := CodeExcTable(CodeOf(S));
end;

function CodeGetVarnames(S: TVmObj): TRef;
begin
  Result := LocalsTuple(CodeOf(S), CO_FAST_LOCAL, ccVarnames);
end;

function CodeGetCellvars(S: TVmObj): TRef;
begin
  Result := LocalsTuple(CodeOf(S), CO_FAST_CELL, ccCellvars);
end;

function CodeGetFreevars(S: TVmObj): TRef;
begin
  Result := LocalsTuple(CodeOf(S), CO_FAST_FREE, ccFreevars);
end;

function CodeGetCode(S: TVmObj): TRef;
begin
  Result := CodeCodeBytes(CodeOf(S));
end;

function CodeGetAdaptive(S: TVmObj): TRef;
begin
  { there is no specializing interpreter: the adaptive code is co_code }
  Result := CodeCodeBytes(CodeOf(S));
end;

{ ---- co_lnotab: decode_linetable of codeobject.c ---- }

procedure EmitDelta(var Out: RawByteString; BDelta, LDelta: Integer);
begin
  while BDelta > 255 do
  begin
    Out := Out + Chr(255) + Chr(0);
    Dec(BDelta, 255);
  end;
  while LDelta > 127 do
  begin
    Out := Out + Chr(BDelta) + Chr(127);
    BDelta := 0;
    Dec(LDelta, 127);
  end;
  while LDelta < -128 do
  begin
    Out := Out + Chr(BDelta) + Chr(128);
    BDelta := 0;
    Inc(LDelta, 128);
  end;
  Out := Out + Chr(BDelta) + Chr(LDelta and $FF);
end;

function CodeGetLnotab(S: TVmObj): TRef;
var
  C: TVmCode;
  P: TCodePositions;
  I, N, Line, CodeOffset, Cur: Integer;
  Out: RawByteString;
begin
  C := CodeOf(S);
  Result := CodeCached(C, ccLnotab);
  if Result <> nil then
    Exit;
  if Assigned(VmTypes.WarnHook) then
    VmTypes.WarnHook(exDeprecationWarning,
      'co_lnotab is deprecated, use co_lines instead.');
  Out := '';
  Line := C.Code.FirstLineNo;
  CodeOffset := 0;
  P := C.Code.Positions;
  N := Length(P);
  I := 0;
  while I < N do
  begin
    Cur := P[I].Line;
    if (Cur <> -1) and (Cur <> Line) then
    begin
      EmitDelta(Out, I * 2 - CodeOffset, Cur - Line);
      CodeOffset := I * 2;
      Line := Cur;
    end;
    Inc(I);
  end;
  Result := NewBytes(Out);
  CodeCachePut(C, ccLnotab, Result);
end;

{ ---- the iterators of co_lines and co_positions ---- }

procedure TVmLineIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Code);
end;

procedure TVmLineIter.ClearRefs;
begin
  inherited ClearRefs;
  Code := nil;
  Lines := nil;
end;

procedure TVmPosIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Code);
end;

procedure TVmPosIter.ClearRefs;
begin
  inherited ClearRefs;
  Code := nil;
  Positions := nil;
end;

{ lineiter_next }
function LineIterNext(S: TVmObj): TRef;
var
  It: TVmLineIter;
  Items: TRefs;
  L: TCodeLine;
begin
  It := TVmLineIter(S);
  if It.Pos >= Length(It.Lines) then
    Exit(nil);
  L := It.Lines[It.Pos];
  Inc(It.Pos);
  SetLength(Items, 3);
  Items[0] := NewInt(L.StartOffset);
  Items[1] := NewInt(L.EndOffset);
  if L.Line = -1 then
    Items[2] := NoneO
  else
    Items[2] := NewInt(L.Line);
  Result := NewTuple(Items);
end;

{ positionsiter_next }
function PosIterNext(S: TVmObj): TRef;
var
  It: TVmPosIter;
  Items: TRefs;
  P: TCodePosition;

  function OrNone(V: Integer): TRef;
  begin
    if V = -1 then
      Result := NoneO
    else
      Result := NewInt(V);
  end;

begin
  It := TVmPosIter(S);
  if It.Pos >= Length(It.Positions) then
    Exit(nil);
  P := It.Positions[It.Pos];
  Inc(It.Pos);
  SetLength(Items, 4);
  Items[0] := OrNone(P.Line);
  Items[1] := OrNone(P.EndLine);
  Items[2] := OrNone(P.Col);
  Items[3] := OrNone(P.EndCol);
  Result := NewTuple(Items);
end;

function CodeLines(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmLineIter;
begin
  It := TVmLineIter.Create(tyLineIter);
  Result := It;
  It.Code := S;
  It.Lines := CodeOf(S).Code.Lines;
  It.Pos := 0;
  Ob(Result).Track;
end;

function CodePositions(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmPosIter;
begin
  It := TVmPosIter.Create(tyPosIter);
  Result := It;
  It.Code := S;
  It.Positions := CodeOf(S).Code.Positions;
  It.Pos := 0;
  Ob(Result).Track;
end;

{ ---- comparison and hash of a code object ---- }

{ the sign bit of a double }
function NegZero(V: Double): Boolean;
var
  Q: QWord;
begin
  Q := 0;
  Move(V, Q, SizeOf(V));
  Result := (V = 0.0) and ((Q shr 63) <> 0);
end;

{ _PyCode_ConstantKey of one object }
function ConstKeyOf(O: TVmObj): TRef;
var
  Items: TRefs;
  I, N: Integer;
  T: TVmTuple;
  Pos: Int64;
  K: TVmObj;
  SetObj: TRef;
  S: TVmSet;
  Re, Im: Double;
begin
  if (O = NoneO) or (O = EllipsisO) or (O.Typ = tyInt) or
    (O.Typ = tyStr) or (O.Typ = tyCode) then
    Exit(O);
  if (O.Typ = tyBool) or (O.Typ = tyBytes) then
    Exit(Tuple2(O.Typ, O));
  if O.Typ = tyFloat then
  begin
    if NegZero(TVmFloat(O).V) then
      Exit(Tuple3(O.Typ, O, NoneO));
    Exit(Tuple2(O.Typ, O));
  end;
  if O is TVmComplex then
  begin
    Re := TVmComplex(O).Re;
    Im := TVmComplex(O).Im;
    if NegZero(Re) and NegZero(Im) then
      Exit(Tuple3(O.Typ, O, TrueO))
    else if NegZero(Im) then
      Exit(Tuple3(O.Typ, O, FalseO))
    else if NegZero(Re) then
      Exit(Tuple3(O.Typ, O, NoneO));
    Exit(Tuple2(O.Typ, O));
  end;
  if O.Typ = tyTuple then
  begin
    T := TVmTuple(O);
    SetLength(Items, T.Count);
    for I := 0 to T.Count - 1 do
      Items[I] := ConstKeyOf(T.Item(I));
    Exit(Tuple2(Ob(NewTuple(Items)), O));
  end;
  if O.Typ = tyFrozenSet then
  begin
    SetObj := VmSeq.NewSet(True);
    S := TVmSet(Ob(SetObj));
    Pos := 0;
    N := 0;
    while TVmSet(O).Next(Pos, K) do
    begin
      S.Add(Ob(ConstKeyOf(K)));
      Inc(N);
    end;
    Exit(Tuple2(Ob(SetObj), O));
  end;
  { any other object: its identity makes it unequal to everything else }
  Exit(Tuple2(Ob(NewInt(Int64(PtrUInt(O)))), O));
end;

{ code_richcompare }
function CodeRich(A, B: TVmObj; Op: Integer): TRef;
var
  C1, C2: TVmCode;
  Eq: Boolean;
  K1, K2: TRef;
begin
  Result := NotImplO;
  if (Op <> opEq) and (Op <> opNe) then
    Exit;
  if not (A is TVmCode) or not (B is TVmCode) then
    Exit;
  C1 := TVmCode(A);
  C2 := TVmCode(B);
  Eq := False;
  if not EqBool(Ob(C1.Name), Ob(C2.Name)) then
    Exit;
  if C1.Code.ArgCount <> C2.Code.ArgCount then
    Exit;
  if C1.Code.PosOnlyArgCount <> C2.Code.PosOnlyArgCount then
    Exit;
  if C1.Code.KwOnlyArgCount <> C2.Code.KwOnlyArgCount then
    Exit;
  if C1.Code.Flags <> C2.Code.Flags then
    Exit;
  if C1.Code.FirstLineNo <> C2.Code.FirstLineNo then
    Exit;
  if C1.Code.Code <> C2.Code.Code then
    Exit;
  K1 := ConstKeyOf(Ob(CodeConstsTuple(C1)));
  K2 := ConstKeyOf(Ob(CodeConstsTuple(C2)));
  if not EqBool(Ob(K1), Ob(K2)) then
    Exit;
  if not EqBool(Ob(CodeNamesTuple(C1)), Ob(CodeNamesTuple(C2))) then
    Exit;
  if not EqBool(Ob(CodeLocalsPlusTuple(C1)), Ob(CodeLocalsPlusTuple(C2)))
    then
    Exit;
  if not EqBool(Ob(CodeLineTable(C1)), Ob(CodeLineTable(C2))) then
    Exit;
  if not EqBool(Ob(CodeExcTable(C1)), Ob(CodeExcTable(C2))) then
    Exit;
  Eq := True;
  if Op = opEq then
    Result := NewBool(Eq)
  else
    Result := NewBool(not Eq);
end;

{ code_hash }
{$PUSH}{$Q-}{$R-}
function CodeHash(S: TVmObj): Int64;
const
  Multiplier = 1000003;
var
  C: TVmCode;
  U: QWord;
  B: RawByteString;
  I, N, Op: Integer;

  procedure Scramble(V: Int64);
  begin
    U := (U xor QWord(V)) * Multiplier;
  end;

  procedure ScrambleHash(O: TVmObj);
  var
    H: Int64;
  begin
    H := HashOf(O);
    if H = -1 then
      raise RuntimeErr('error return from hash without an exception set');
    Scramble(H);
  end;

begin
  C := CodeOf(S);
  U := 20221211;
  ScrambleHash(Ob(C.Name));
  ScrambleHash(Ob(CodeConstsTuple(C)));
  ScrambleHash(Ob(CodeNamesTuple(C)));
  ScrambleHash(Ob(CodeLocalsPlusTuple(C)));
  ScrambleHash(Ob(CodeLineTable(C)));
  ScrambleHash(Ob(CodeExcTable(C)));
  Scramble(C.Code.ArgCount);
  Scramble(C.Code.PosOnlyArgCount);
  Scramble(C.Code.KwOnlyArgCount);
  Scramble(C.Code.Flags);
  Scramble(C.Code.FirstLineNo);
  B := C.Code.Code;
  N := Length(B) div 2;
  Scramble(N);
  I := 0;
  while I < N do
  begin
    Op := Ord(B[I * 2 + 1]);
    Scramble(Op);
    Scramble(Ord(B[I * 2 + 2]));
    Inc(I);
    Inc(I, OpCaches[Op]);
  end;
  Result := Int64(U);
  if Result = -1 then
    Result := -2;
end;
{$POP}

{ code_repr }
function CodeRepr(S: TVmObj): TRef;
var
  C: TVmCode;
  L: Integer;
begin
  C := CodeOf(S);
  L := C.Code.FirstLineNo;
  if L = 0 then
    L := -1;
  if IsStr(Ob(C.FileName)) then
    Result := NewStr('<code object ' + SOf(Ob(C.Name)) + ' at ' +
      VmTypes.Hex(S) + ', file "' + SOf(Ob(C.FileName)) + '", line ' +
      IntToStr(L) + '>')
  else
    Result := NewStr('<code object ' + SOf(Ob(C.Name)) + ' at ' +
      VmTypes.Hex(S) + ', file ???, line ' + IntToStr(L) + '>');
end;

{ code_sizeof: _PyObject_VAR_SIZE rounded up to a pointer }
function CodeSizeof(S: TVmObj; const A: TArgs): TRef;
var
  N: Integer;
begin
  N := Length(CodeOf(S).Code.Code) div 2;
  Result := NewInt(((192 + 2 * N + 7) div 8) * 8);
end;

{ code__varname_from_oparg }
function CodeVarnameFromOparg(S: TVmObj; const A: TArgs): TRef;
var
  C: TVmCode;
  OpArg: Integer;
begin
  C := CodeOf(S);
  OpArg := AsCInt(A.Arg(0));
  if (OpArg < 0) or (OpArg >= C.NLocalsPlus) then
    raise IndexErr('tuple index out of range');
  Result := C.LocalNames[OpArg];
end;

{ ---- code.replace ---- }

const
  ReplaceNames: array[0..17] of string = ('co_argcount',
    'co_posonlyargcount', 'co_kwonlyargcount', 'co_nlocals', 'co_stacksize',
    'co_flags', 'co_firstlineno', 'co_code', 'co_consts', 'co_names',
    'co_varnames', 'co_freevars', 'co_cellvars', 'co_filename', 'co_name',
    'co_qualname', 'co_linetable', 'co_exceptiontable');

{ the expected type of a replace argument: 0 int, 1 bytes, 2 tuple, 3 str }
function ReplaceKind(I: Integer): Integer;
begin
  if I <= 6 then
    Result := 0
  else if I = 7 then
    Result := 1
  else if (I >= 8) and (I <= 12) then
    Result := 2
  else if (I >= 13) and (I <= 15) then
    Result := 3
  else
    Result := 1;
end;

function ReplaceTypeName(I: Integer): string;
begin
  case ReplaceKind(I) of
    0: Result := 'int';
    1: Result := 'bytes';
    2: Result := 'tuple';
  else
    Result := 'str';
  end;
end;

{ build the localsplus names and kinds from varnames, cellvars and
  freevars, as PyCode_NewWithPosOnlyArgs does; merges a cellvar that is
  also a varname into the local }
procedure BuildLocalsPlus(P: TPyCode; const Varnames, Cellvars,
  Freevars: TRefs);
var
  I, J, N, Offset: Integer;
  Found: Boolean;
begin
  N := Length(Varnames) + Length(Cellvars) + Length(Freevars);
  SetLength(P.LocalsPlusNames, N);
  SetLength(P.LocalsPlusKinds, N);
  Offset := 0;
  for I := 0 to High(Varnames) do
  begin
    P.LocalsPlusNames[Offset] := SOf(Ob(Varnames[I]));
    P.LocalsPlusKinds[Offset] := CO_FAST_LOCAL;
    Inc(Offset);
  end;
  for I := 0 to High(Cellvars) do
  begin
    { a cellvar that is an argument merges into the local }
    Found := False;
    for J := 0 to High(Varnames) do
      if SOf(Ob(Varnames[J])) = SOf(Ob(Cellvars[I])) then
      begin
        P.LocalsPlusKinds[J] := P.LocalsPlusKinds[J] or CO_FAST_CELL;
        Found := True;
        Break;
      end;
    if Found then
      Continue;
    P.LocalsPlusNames[Offset] := SOf(Ob(Cellvars[I]));
    P.LocalsPlusKinds[Offset] := CO_FAST_CELL;
    Inc(Offset);
  end;
  for I := 0 to High(Freevars) do
  begin
    P.LocalsPlusNames[Offset] := SOf(Ob(Freevars[I]));
    P.LocalsPlusKinds[Offset] := CO_FAST_FREE;
    Inc(Offset);
  end;
  SetLength(P.LocalsPlusNames, Offset);
  SetLength(P.LocalsPlusKinds, Offset);
end;

{ validate_and_copy_tuple: the items must be strings }
procedure CheckNameTuple(T: TVmTuple);
var
  I: Integer;
begin
  for I := 0 to T.Count - 1 do
    if not IsStr(T.Item(I)) then
      raise TypeErr(Format('name tuples must contain only strings, not ' +
        '''%.500s''', [T.Item(I).Typ.Name]));
end;

{ intern_strings: the items must be exact strings }
procedure CheckInterned(T: TVmTuple);
var
  I: Integer;
begin
  for I := 0 to T.Count - 1 do
    if T.Item(I).Typ <> tyStr then
      raise SystemErr('non-string found in code slot');
end;

{ the LOAD_FAST_AND_CLEAR scan of PyCode_NewWithPosOnlyArgs, which also
  marks the hidden locals; only for code that is not CO_OPTIMIZED }
procedure ScanHidden(var P: TPyCode);
var
  B: RawByteString;
  I, N, Op, Arg, Ext, OpArg: Integer;
begin
  if (P.Flags and CO_OPTIMIZED) <> 0 then
    Exit;
  B := P.Code;
  N := Length(B) div 2;
  I := 0;
  Ext := 0;
  while I < N do
  begin
    Op := Ord(B[I * 2 + 1]);
    Arg := Ord(B[I * 2 + 2]);
    if Op = opEXTENDED_ARG then
    begin
      Ext := (Ext shl 8) or Arg;
      Inc(I);
      Continue;
    end;
    if Op = opLOAD_FAST_AND_CLEAR then
    begin
      OpArg := (Ext shl 8) or Arg;
      if OpArg >= Length(P.LocalsPlusNames) then
        raise ValueErr(Format('code: LOAD_FAST_AND_CLEAR oparg %d out of ' +
          'range', [OpArg]));
      P.LocalsPlusKinds[OpArg] := P.LocalsPlusKinds[OpArg] or CO_FAST_HIDDEN;
    end;
    Ext := 0;
    Inc(I);
    Inc(I, OpCaches[Op]);
  end;
end;

{ _PyCode_Validate and the nlocals check of PyCode_NewWithPosOnlyArgs }
procedure ValidateCode(var P: TPyCode; NLocalsArg, VarNamesCount: Integer);
var
  I, NLocals, NPlain: Integer;
begin
  ScanHidden(P);
  if (P.ArgCount < P.PosOnlyArgCount) or (P.PosOnlyArgCount < 0) or
    (P.KwOnlyArgCount < 0) or (P.StackSize < 0) or (P.Flags < 0) then
    raise SystemErr('Objects/codeobject.c:356: bad argument to internal ' +
      'function');
  if Length(P.Code) > 2147483647 then
    raise OverflowErr('code: co_code larger than INT_MAX');
  if Length(P.Code) mod 2 <> 0 then
    raise ValueErr('code: co_code is malformed');
  NLocals := 0;
  for I := 0 to High(P.LocalsPlusKinds) do
    if (P.LocalsPlusKinds[I] and CO_FAST_LOCAL) <> 0 then
      Inc(NLocals);
  NPlain := NLocals - P.ArgCount - P.KwOnlyArgCount;
  if (P.Flags and CO_VARARGS) <> 0 then
    Dec(NPlain);
  if (P.Flags and CO_VARKEYWORDS) <> 0 then
    Dec(NPlain);
  if NPlain < 0 then
    raise ValueErr('code: co_varnames is too small');
  if NLocalsArg <> VarNamesCount then
    raise ValueErr('code: co_nlocals != len(co_varnames)');
end;

{ the new code object of code.replace }
function CodeReplace(S: TVmObj; const A: TArgs): TRef;
var
  C, NC: TVmCode;
  P: TPyCode;
  V: array[0..17] of TVmObj;
  Given: array[0..17] of Boolean;
  I, J, K: Integer;
  Name: string;
  T: TVmTuple;
  IntArgs: array[0..6] of Integer;
  Varnames, Cellvars, Freevars: TRefs;
  NewConsts: Boolean;
begin
  C := CodeOf(S);
  for I := 0 to 17 do
  begin
    V[I] := nil;
    Given[I] := False;
  end;
  if A.N > 0 then
    raise TypeErr('replace() takes no positional arguments');
  for J := 0 to A.NKw - 1 do
  begin
    Name := SOf(A.Kw.Item(J));
    K := -1;
    for I := 0 to 17 do
      if ReplaceNames[I] = Name then
      begin
        K := I;
        Break;
      end;
    if K < 0 then
      raise TypeErr('''' + Name +
        ''' is an invalid keyword argument for replace()');
    V[K] := A.Arg(A.N + J);
    Given[K] := True;
    { the clinic converters }
    case ReplaceKind(K) of
      0:
        IntArgs[K] := AsCInt(V[K]);
      1:
        if not IsBytes(V[K]) then
          raise BadArg('replace', 'argument ''' + Name + '''', 'bytes', V[K]);
      2:
        if V[K].Typ <> tyTuple then
          raise BadArg('replace', 'argument ''' + Name + '''', 'tuple', V[K]);
      3:
        if not IsStr(V[K]) then
          raise BadArg('replace', 'argument ''' + Name + '''', 'str', V[K]);
    end;
  end;
  { CHECK_INT_ARG: the int arguments must not be negative }
  for I := 0 to 6 do
  begin
    if not Given[I] then
      case I of
        0: IntArgs[I] := C.Code.ArgCount;
        1: IntArgs[I] := C.Code.PosOnlyArgCount;
        2: IntArgs[I] := C.Code.KwOnlyArgCount;
        3: IntArgs[I] := C.NLocals;
        4: IntArgs[I] := C.Code.StackSize;
        5: IntArgs[I] := C.Code.Flags;
        6: IntArgs[I] := C.Code.FirstLineNo;
      end;
    if IntArgs[I] < 0 then
      raise ValueErr(ReplaceNames[I] + ' must be a positive integer');
  end;
  { the new compiler code }
  P := C.Code.Clone;
  P.ArgCount := IntArgs[0];
  P.PosOnlyArgCount := IntArgs[1];
  P.KwOnlyArgCount := IntArgs[2];
  P.StackSize := IntArgs[4];
  P.Flags := IntArgs[5];
  P.FirstLineNo := IntArgs[6];
  if Given[7] then
    P.Code := TVmBytes(V[7]).S;
  if Given[16] then
    P.LineTable := TVmBytes(V[16]).S;
  if Given[17] then
    P.ExceptionTable := TVmBytes(V[17]).S;
  { the names }
  if Given[9] then
  begin
    T := TVmTuple(V[9]);
    CheckInterned(T);
    SetLength(P.Names, T.Count);
    for I := 0 to T.Count - 1 do
      P.Names[I] := SOf(T.Item(I));
  end;
  { the localsplus names: varnames are needed for the nlocals check in
    any case }
  if Given[10] then
  begin
    T := TVmTuple(V[10]);
    CheckInterned(T);
    SetLength(Varnames, T.Count);
    for I := 0 to T.Count - 1 do
      Varnames[I] := T.Item(I);
  end
  else
    Varnames := ToRefs(Ob(CodeGetVarnames(S)));
  if Given[10] or Given[11] or Given[12] then
  begin
    if Given[12] then
    begin
      T := TVmTuple(V[12]);
      CheckInterned(T);
      SetLength(Cellvars, T.Count);
      for I := 0 to T.Count - 1 do
        Cellvars[I] := T.Item(I);
    end
    else
      Cellvars := ToRefs(Ob(CodeGetCellvars(S)));
    if Given[11] then
    begin
      T := TVmTuple(V[11]);
      CheckInterned(T);
      SetLength(Freevars, T.Count);
      for I := 0 to T.Count - 1 do
        Freevars[I] := T.Item(I);
    end
    else
      Freevars := ToRefs(Ob(CodeGetFreevars(S)));
    BuildLocalsPlus(P, Varnames, Cellvars, Freevars);
  end;
  { the constants }
  NewConsts := Given[8];
  if NewConsts then
  begin
    T := TVmTuple(V[8]);
    SetLength(P.Consts, T.Count);
    for I := 0 to T.Count - 1 do
      P.Consts[I] := ObjToConst(T.Item(I));
  end;
  ValidateCode(P, IntArgs[3], Length(Varnames));
  { the new object }
  Result := NewCode(P, True);
  NC := CodeOf(Ob(Result));
  if Given[13] then
    NC.FileName := V[13];
  if Given[14] then
    NC.Name := V[14];
  if Given[15] then
    NC.QualName := V[15];
  if NewConsts then
  begin
    T := TVmTuple(V[8]);
    SetLength(NC.Consts, T.Count);
    for I := 0 to T.Count - 1 do
      NC.Consts[I] := T.Item(I);
  end;
  NC.NLocals := IntArgs[3];
end;

{ ---- code.__new__: the constructor ---- }

function CodeNew(T: TVmType; const A: TArgs): TRef;
var
  P: TPyCode;
  NC: TVmCode;
  IntArgs: array[0..6] of Integer;
  Code, Consts, Names, Varnames, FileName, Name, QualName: TVmObj;
  LineTable, ExcTable, Freevars, Cellvars: TVmObj;
  V, C2, F2: TRefs;
  T2: TVmTuple;
  I: Integer;
begin
  CheckNoKw('code', A);
  CheckPos('code', A, 16, 18);
  IntArgs[0] := AsCInt(A.Arg(0));
  IntArgs[1] := AsCInt(A.Arg(1));
  IntArgs[2] := AsCInt(A.Arg(2));
  IntArgs[3] := AsCInt(A.Arg(3));
  IntArgs[4] := AsCInt(A.Arg(4));
  IntArgs[5] := AsCInt(A.Arg(5));
  Code := A.Arg(6);
  if not IsBytes(Code) then
    raise BadArg('code', 'argument 7', 'bytes', Code);
  Consts := A.Arg(7);
  if Consts.Typ <> tyTuple then
    raise BadArg('code', 'argument 8', 'tuple', Consts);
  Names := A.Arg(8);
  if Names.Typ <> tyTuple then
    raise BadArg('code', 'argument 9', 'tuple', Names);
  Varnames := A.Arg(9);
  if Varnames.Typ <> tyTuple then
    raise BadArg('code', 'argument 10', 'tuple', Varnames);
  FileName := A.Arg(10);
  if not IsStr(FileName) then
    raise BadArg('code', 'argument 11', 'str', FileName);
  Name := A.Arg(11);
  if not IsStr(Name) then
    raise BadArg('code', 'argument 12', 'str', Name);
  QualName := A.Arg(12);
  if not IsStr(QualName) then
    raise BadArg('code', 'argument 13', 'str', QualName);
  IntArgs[6] := AsCInt(A.Arg(13));
  LineTable := A.Arg(14);
  if not IsBytes(LineTable) then
    raise BadArg('code', 'argument 15', 'bytes', LineTable);
  ExcTable := A.Arg(15);
  if not IsBytes(ExcTable) then
    raise BadArg('code', 'argument 16', 'bytes', ExcTable);
  Freevars := nil;
  Cellvars := nil;
  if A.N >= 17 then
  begin
    Freevars := A.Arg(16);
    if Freevars.Typ <> tyTuple then
      raise BadArg('code', 'argument 17', 'tuple', Freevars);
  end;
  if A.N >= 18 then
  begin
    Cellvars := A.Arg(17);
    if Cellvars.Typ <> tyTuple then
      raise BadArg('code', 'argument 18', 'tuple', Cellvars);
  end;
  { code_new_impl }
  if IntArgs[0] < 0 then
    raise ValueErr('code: argcount must not be negative');
  if IntArgs[1] < 0 then
    raise ValueErr('code: posonlyargcount must not be negative');
  if IntArgs[2] < 0 then
    raise ValueErr('code: kwonlyargcount must not be negative');
  if IntArgs[3] < 0 then
    raise ValueErr('code: nlocals must not be negative');
  T2 := TVmTuple(Names);
  CheckNameTuple(T2);
  T2 := TVmTuple(Varnames);
  CheckNameTuple(T2);
  if Freevars <> nil then
    CheckNameTuple(TVmTuple(Freevars));
  if Cellvars <> nil then
    CheckNameTuple(TVmTuple(Cellvars));
  { the compiler code }
  P := TPyCode.Create;
  P.ArgCount := IntArgs[0];
  P.PosOnlyArgCount := IntArgs[1];
  P.KwOnlyArgCount := IntArgs[2];
  P.StackSize := IntArgs[4];
  P.Flags := IntArgs[5];
  P.FirstLineNo := IntArgs[6];
  P.Code := TVmBytes(Code).S;
  P.Name := SOf(Name);
  P.QualName := SOf(QualName);
  P.Filename := SOf(FileName);
  P.LineTable := TVmBytes(LineTable).S;
  P.ExceptionTable := TVmBytes(ExcTable).S;
  T2 := TVmTuple(Consts);
  SetLength(P.Consts, T2.Count);
  for I := 0 to T2.Count - 1 do
    P.Consts[I] := ObjToConst(T2.Item(I));
  T2 := TVmTuple(Names);
  SetLength(P.Names, T2.Count);
  for I := 0 to T2.Count - 1 do
    P.Names[I] := SOf(T2.Item(I));
  T2 := TVmTuple(Varnames);
  SetLength(V, T2.Count);
  for I := 0 to T2.Count - 1 do
    V[I] := T2.Item(I);
  if Freevars <> nil then
  begin
    T2 := TVmTuple(Freevars);
    SetLength(F2, T2.Count);
    for I := 0 to T2.Count - 1 do
      F2[I] := T2.Item(I);
  end
  else
    F2 := nil;
  if Cellvars <> nil then
  begin
    T2 := TVmTuple(Cellvars);
    SetLength(C2, T2.Count);
    for I := 0 to T2.Count - 1 do
      C2[I] := T2.Item(I);
  end
  else
    C2 := nil;
  BuildLocalsPlus(P, V, C2, F2);
  ValidateCode(P, IntArgs[3], Length(V));
  Result := NewCode(P, True);
  NC := CodeOf(Ob(Result));
  { the given objects stay the attributes }
  NC.Name := Name;
  NC.QualName := QualName;
  NC.FileName := FileName;
  T2 := TVmTuple(Consts);
  SetLength(NC.Consts, T2.Count);
  for I := 0 to T2.Count - 1 do
    NC.Consts[I] := T2.Item(I);
  NC.NLocals := IntArgs[3];
end;

{ ---- TVmFunction ---- }

procedure TVmFunction.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Code);
  VmCore.PyVisit(V, Globals);
  VmCore.PyVisit(V, Builtins);
  VmCore.PyVisit(V, Name);
  VmCore.PyVisit(V, QualName);
  VmCore.PyVisit(V, Module);
  VmCore.PyVisit(V, Doc);
  VmCore.PyVisit(V, Defaults);
  VmCore.PyVisit(V, KwDefaults);
  VmCore.PyVisit(V, Closure);
  VmCore.PyVisit(V, Annotations);
  VmCore.PyVisit(V, TypeParams);
end;

procedure TVmFunction.ClearRefs;
begin
  inherited ClearRefs;
  { func_clear: code stays, name and qualname become empty strings }
  Globals := nil;
  Builtins := nil;
  Module := nil;
  Defaults := nil;
  KwDefaults := nil;
  Doc := nil;
  Closure := nil;
  Annotations := nil;
  TypeParams := nil;
  Name := EmptyStr;
  QualName := EmptyStr;
end;

{ _PyEval_BuiltinsFromGlobals }
function BuiltinsOf(G: TVmDict): TRef;
var
  B: TVmObj;
begin
  B := G.GetS('__builtins__');
  if B <> nil then
  begin
    if B.Typ = VmTypes.tyModule then
      Exit(InstDict(B));
    Exit(B);
  end;
  if Assigned(InterpBuiltins) then
    Exit(InterpBuiltins());
  Result := nil;
end;

{ PyFunction_NewWithQualName }
function NewFunction(Code: TVmObj; Globals: TVmDict; QualName: TVmObj): TRef;
var
  F: TVmFunction;
  C: TVmCode;
  Doc: TRef;
begin
  C := CodeOf(Code);
  F := TVmFunction.Create(tyFunction);
  Result := F;
  F.Code := Code;
  F.Globals := Globals;
  F.Name := C.Name;
  if QualName = nil then
    F.QualName := C.QualName
  else
    F.QualName := QualName;
  if Length(C.Consts) > 0 then
  begin
    Doc := C.Consts[0];
    if not IsStr(Ob(Doc)) then
      Doc := NoneO;
  end
  else
    Doc := NoneO;
  F.Doc := Doc;
  F.Module := Globals.GetS('__name__');
  F.Builtins := BuiltinsOf(Globals);
  Ob(Result).Track;
end;

{ ---- the attributes of a function ---- }

function FuncGetCode(S: TVmObj): TRef;
begin
  Result := TVmFunction(S).Code;
end;

procedure FuncSetCode(S, V: TVmObj);
var
  F: TVmFunction;
  NFree, NClosure: Integer;
begin
  F := TVmFunction(S);
  if (V = nil) or not (V is TVmCode) then
    raise TypeErr('__code__ must be set to a code object');
  NFree := CodeOf(V).NFree;
  if F.Closure = nil then
    NClosure := 0
  else
    NClosure := TupleOf(F.Closure).Count;
  if NClosure <> NFree then
    raise ValueErr(SOf(Ob(F.Name)) + '() requires a code object with ' +
      IntToStr(NClosure) + ' free vars, not ' + IntToStr(NFree));
  F.Code := V;
end;

function FuncGetName(S: TVmObj): TRef;
begin
  Result := TVmFunction(S).Name;
end;

procedure FuncSetName(S, V: TVmObj);
begin
  if (V = nil) or not IsStr(V) then
    raise TypeErr('__name__ must be set to a string object');
  TVmFunction(S).Name := V;
end;

function FuncGetQualName(S: TVmObj): TRef;
begin
  Result := TVmFunction(S).QualName;
end;

procedure FuncSetQualName(S, V: TVmObj);
begin
  if (V = nil) or not IsStr(V) then
    raise TypeErr('__qualname__ must be set to a string object');
  TVmFunction(S).QualName := V;
end;

function FuncGetDefaults(S: TVmObj): TRef;
begin
  Result := TVmFunction(S).Defaults;
  if Result = nil then
    Result := NoneO;
end;

procedure FuncSetDefaults(S, V: TVmObj);
begin
  if V = NoneO then
    V := nil;
  if (V <> nil) and not IsTuple(V) then
    raise TypeErr('__defaults__ must be set to a tuple object');
  TVmFunction(S).Defaults := V;
end;

function FuncGetKwDefaults(S: TVmObj): TRef;
begin
  Result := TVmFunction(S).KwDefaults;
  if Result = nil then
    Result := NoneO;
end;

procedure FuncSetKwDefaults(S, V: TVmObj);
begin
  if V = NoneO then
    V := nil;
  if (V <> nil) and not IsDict(V) then
    raise TypeErr('__kwdefaults__ must be set to a dict object');
  TVmFunction(S).KwDefaults := V;
end;

{ func_get_annotation_dict: a tuple of pairs becomes a dict }
function FuncGetAnnotations(S: TVmObj): TRef;
var
  F: TVmFunction;
  D: TRef;
  T: TVmTuple;
  I: Integer;
begin
  F := TVmFunction(S);
  if F.Annotations = nil then
    F.Annotations := NewDict;
  if IsTuple(Ob(F.Annotations)) then
  begin
    T := TupleOf(F.Annotations);
    D := NewDict;
    I := 0;
    while I + 1 < T.Count do
    begin
      DictOf(D).Put(T.Item(I), T.Item(I + 1));
      Inc(I, 2);
    end;
    F.Annotations := D;
  end;
  Result := F.Annotations;
end;

procedure FuncSetAnnotations(S, V: TVmObj);
begin
  if V = NoneO then
    V := nil;
  if (V <> nil) and not IsDict(V) then
    raise TypeErr('__annotations__ must be set to a dict object');
  TVmFunction(S).Annotations := V;
end;

function FuncGetTypeParams(S: TVmObj): TRef;
begin
  Result := TVmFunction(S).TypeParams;
  if Result = nil then
    Result := EmptyTuple;
end;

procedure FuncSetTypeParams(S, V: TVmObj);
begin
  if (V = nil) or not IsTuple(V) then
    raise TypeErr('__type_params__ must be set to a tuple');
  TVmFunction(S).TypeParams := V;
end;

{ the read-only members, which give None for an unset field }
function FuncGetClosure(S: TVmObj): TRef;
begin
  Result := TVmFunction(S).Closure;
  if Result = nil then
    Result := NoneO;
end;

function FuncGetDoc(S: TVmObj): TRef;
begin
  Result := TVmFunction(S).Doc;
  if Result = nil then
    Result := NoneO;
end;

procedure FuncSetDoc(S, V: TVmObj);
begin
  TVmFunction(S).Doc := V;
end;

function FuncGetGlobals(S: TVmObj): TRef;
begin
  Result := TVmFunction(S).Globals;
end;

function FuncGetModule(S: TVmObj): TRef;
begin
  Result := TVmFunction(S).Module;
  if Result = nil then
    Result := NoneO;
end;

procedure FuncSetModule(S, V: TVmObj);
begin
  TVmFunction(S).Module := V;
end;

function FuncGetBuiltins(S: TVmObj): TRef;
begin
  Result := TVmFunction(S).Builtins;
  if Result = nil then
    Result := NoneO;
end;

{ func_repr }
function FuncRepr(S: TVmObj): TRef;
begin
  Result := NewStr('<function ' + SOf(Ob(TVmFunction(S).QualName)) +
    ' at ' + VmTypes.Hex(S) + '>');
end;

{ func_descr_get: bind a function to an object }
function FuncDescrGet(F, Obj, Typ: TVmObj): TRef;
begin
  if (Obj = nil) or (Obj = NoneO) then
    Exit(F);
  Result := VmTypes.NewMethod(F, Obj);
end;

{ the call of a function: _PyFunction_Vectorcall }
function FuncCall(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CallFunction(S, A);
end;

{ function.__new__ }
function FuncNew(T: TVmType; const A: TArgs): TRef;
var
  P: TObjs;
  Code, Globals, Name, Defaults, Closure, CEff: TVmObj;
  F: TVmFunction;
  NClosure, I: Integer;
  T2: TVmTuple;
begin
  P := ParseKw('function', A, ['code', 'globals', 'name', 'defaults',
    'closure'], 2);
  Code := P[0];
  Globals := P[1];
  Name := P[2];
  Defaults := P[3];
  Closure := P[4];
  if not (Code is TVmCode) then
    raise BadArg('function', 'argument ''code''', 'code', Code);
  if not IsDict(Globals) then
    raise BadArg('function', 'argument ''globals''', 'dict', Globals);
  if (Name <> nil) and (Name <> NoneO) and not IsStr(Name) then
    raise TypeErr('arg 3 (name) must be None or string');
  if (Defaults <> nil) and (Defaults <> NoneO) and not IsTuple(Defaults) then
    raise TypeErr('arg 4 (defaults) must be None or tuple');
  { func_new_impl: an omitted closure is None }
  CEff := Closure;
  if CEff = nil then
    CEff := NoneO;
  if not IsTuple(CEff) then
  begin
    if (CodeOf(Code).NFree > 0) and (CEff = NoneO) then
      raise TypeErr('arg 5 (closure) must be tuple');
    if CEff <> NoneO then
      raise TypeErr('arg 5 (closure) must be None or tuple');
  end;
  if CEff = NoneO then
    NClosure := 0
  else
    NClosure := TupleOf(CEff).Count;
  if CodeOf(Code).NFree <> NClosure then
    raise ValueErr(SOf(Ob(CodeOf(Code).Name)) + ' requires closure of ' +
      'length ' + IntToStr(CodeOf(Code).NFree) + ', not ' +
      IntToStr(NClosure));
  if NClosure > 0 then
  begin
    T2 := TupleOf(CEff);
    for I := 0 to NClosure - 1 do
      if not IsInst(T2.Item(I), tyCell) then
        raise TypeErr(Format('arg 5 (closure) expected cell, found %s',
          [T2.Item(I).Typ.Name]));
  end;
  Result := NewFunction(Code, TVmDict(Globals), nil);
  F := TVmFunction(Ob(Result));
  if (Name <> nil) and (Name <> NoneO) then
    F.Name := Name;
  if (Defaults <> nil) and (Defaults <> NoneO) then
    F.Defaults := Defaults;
  if (Closure <> nil) and (Closure <> NoneO) then
    F.Closure := Closure;
end;

{ ---- TVmFrame ---- }

procedure TVmFrame.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Func);
  VmCore.PyVisit(V, Code);
  VmCore.PyVisit(V, Globals);
  VmCore.PyVisit(V, Builtins);
  VmCore.PyVisit(V, Locals);
  for I := 0 to High(Fast) do
    VmCore.PyVisit(V, Fast[I]);
  VmCore.PyVisit(V, Back);
  for I := 0 to High(ExcStack) do
    VmCore.PyVisit(V, ExcStack[I]);
  VmCore.PyVisit(V, TraceFn);
end;

procedure TVmFrame.ClearRefs;
var
  I: Integer;
begin
  inherited ClearRefs;
  Func := nil;
  Code := nil;
  Globals := nil;
  Builtins := nil;
  Locals := nil;
  for I := 0 to High(Fast) do
    Fast[I] := nil;
  Back := nil;
  ExcStack := nil;
  TraceFn := nil;
end;

{ ---- the value stack of a frame ---- }

procedure PushFrame(F: TVmFrame; X: TVmObj);
var
  C: TVmCode;
begin
  C := CodeOf(Ob(F.Code));
  F.Fast[C.NLocalsPlus + F.SP] := X;
  Inc(F.SP);
end;

function PopFrame(F: TVmFrame): TVmObj;
var
  C: TVmCode;
begin
  C := CodeOf(Ob(F.Code));
  Dec(F.SP);
  Result := Ob(F.Fast[C.NLocalsPlus + F.SP]);
  F.Fast[C.NLocalsPlus + F.SP] := nil;
end;

{ _PyFrame_ClearExceptCode: the locals and the stack go, the code stays }
procedure ClearFrame(F: TVmFrame);
var
  I, N: Integer;
begin
  N := Length(F.Fast);
  for I := 0 to N - 1 do
    F.Fast[I] := nil;
  F.SP := 0;
  F.ExcStack := nil;
  F.Locals := nil;
  F.Func := nil;
end;

{ _PyFrame_OpAlreadyRan: has the instruction Op with OpArg run before
  LastI? }
function OpAlreadyRan(F: TVmFrame; Opcode, Oparg: Integer): Boolean;
var
  C: TVmCode;
  B: RawByteString;
  I, Op, Arg, CheckArg: Integer;
begin
  C := CodeOf(Ob(F.Code));
  B := C.Code.Code;
  CheckArg := 0;
  I := 0;
  while I < F.LastI do
  begin
    Op := Ord(B[I * 2 + 1]);
    Arg := Ord(B[I * 2 + 2]);
    CheckArg := CheckArg or Arg;
    if Op = Opcode then
      if CheckArg = Oparg then
        Exit(True);
    if Op = opEXTENDED_ARG then
      CheckArg := CheckArg shl 8
    else
      CheckArg := 0;
    Inc(I);
    Inc(I, OpCaches[Op]);
  end;
  Result := False;
end;

{ frame_init_get_vars: copy the free variables if COPY_FREE_VARS has not
  run yet }
procedure FrameInitGetVars(F: TVmFrame);
var
  C: TVmCode;
  B: RawByteString;
  Cl: TRef;
  I, Offset: Integer;
begin
  C := CodeOf(Ob(F.Code));
  B := C.Code.Code;
  if not ((F.LastI < 0) and (Length(B) >= 2) and
    (Ord(B[1]) = opCOPY_FREE_VARS) and (Ob(F.Func) is TVmFunction)) then
    Exit;
  Cl := TVmFunction(Ob(F.Func)).Closure;
  if Cl = nil then
    Exit;
  Offset := C.NLocalsPlus - C.NFree;
  for I := 0 to C.NFree - 1 do
    F.Fast[Offset + I] := TupleOf(Cl).Item(I);
  F.LastI := 0;
end;

{ frame_get_var: the value of a local, or False to skip it }
function FrameGetVar(F: TVmFrame; C: TVmCode; I: Integer;
  out Value: TVmObj): Boolean;
var
  Kind: Byte;
  Active: Boolean;
begin
  Kind := C.Code.LocalsPlusKinds[I];
  { in an unoptimized namespace free variables are not copied into the
    locals dict of a class }
  if ((Kind and CO_FAST_FREE) <> 0) and
    ((C.Code.Flags and CO_OPTIMIZED) = 0) then
    Exit(False);
  Value := Ob(F.Fast[I]);
  { a finished frame keeps its locals: take_ownership has copied them
    into the frame object, and only an explicit clear empties them }
  Active := True;
  if Active then
  begin
    if (Kind and CO_FAST_FREE) <> 0 then
    begin
      { the cell was set by COPY_FREE_VARS }
      if Value is TVmCell then
        Value := Ob(TVmCell(Value).V);
    end
    else if (Kind and CO_FAST_CELL) <> 0 then
    begin
      if (Value <> nil) and (Value is TVmCell) and
        OpAlreadyRan(F, opMAKE_CELL, I) then
        Value := Ob(TVmCell(Value).V);
    end;
  end
  else
    Value := nil;
  Result := True;
end;

{ _PyFrame_GetLocals: merge the fast locals into the locals dict }
function FrameGetLocals(F: TVmFrame; IncludeHidden: Boolean): TRef;
var
  C: TVmCode;
  Locals, Hidden, Inner: TRef;
  I: Integer;
  Kind: Byte;
  Value: TVmObj;
  Name: TVmObj;
begin
  C := CodeOf(Ob(F.Code));
  Locals := F.Locals;
  if Locals = nil then
  begin
    Locals := NewDict;
    F.Locals := Locals;
  end;
  Hidden := nil;
  if IncludeHidden then
    Hidden := NewDict;
  FrameInitGetVars(F);
  for I := 0 to C.NLocalsPlus - 1 do
  begin
    if not FrameGetVar(F, C, I, Value) then
      Continue;
    Name := C.LocalNames[I];
    Kind := C.Code.LocalsPlusKinds[I];
    if (Kind and CO_FAST_HIDDEN) <> 0 then
    begin
      if IncludeHidden and (Value <> nil) then
        DictOf(Hidden).Put(Name, Value);
      Continue;
    end;
    if Value = nil then
    begin
      { delete the name, a KeyError is ignored }
      try
        DictOf(Locals).Del(Name);
      except
        on E: EVmError do
          if not ErrIs(E, exKeyError) then
            raise;
      end;
    end
    else
      DictOf(Locals).Put(Name, Value);
  end;
  if IncludeHidden and (DictOf(Hidden).Count > 0) then
  begin
    Inner := NewDict;
    DictOf(Inner).Assign(DictOf(Locals));
    DictOf(Inner).Assign(DictOf(Hidden));
    Result := Inner;
  end
  else
    Result := Locals;
end;

{ PyFrame_FastToLocals }
function TVmFrame.GetLocals: TRef;
begin
  Result := FrameGetLocals(Self, True);
  FastAsLocals := True;
end;

{ _PyFrame_LocalsToFast: merge the locals dict into the fast locals }
procedure FrameLocalsToFast(F: TVmFrame; Clear: Boolean);
var
  C: TVmCode;
  Locals: TVmDict;
  I: Integer;
  Kind: Byte;
  Name, Value, OldValue: TVmObj;
  Cell: TVmCell;
begin
  if F.Locals = nil then
    Exit;
  Locals := DictOf(F.Locals);
  C := CodeOf(Ob(F.Code));
  FrameInitGetVars(F);
  for I := 0 to C.NLocalsPlus - 1 do
  begin
    Kind := C.Code.LocalsPlusKinds[I];
    if ((Kind and CO_FAST_FREE) <> 0) and
      ((C.Code.Flags and CO_OPTIMIZED) = 0) then
      Continue;
    if (Kind and CO_FAST_HIDDEN) <> 0 then
      Continue;
    Name := C.LocalNames[I];
    Value := Locals.Get(Name);
    if Value = nil then
    begin
      if not Clear then
        Continue;
    end;
    OldValue := Ob(F.Fast[I]);
    Cell := nil;
    if Kind = CO_FAST_FREE then
    begin
      { the cell was set when the frame was created }
      if OldValue is TVmCell then
        Cell := TVmCell(OldValue);
    end
    else if ((Kind and CO_FAST_CELL) <> 0) and (OldValue <> nil) then
    begin
      if (OldValue is TVmCell) and OpAlreadyRan(F, opMAKE_CELL, I) then
        Cell := TVmCell(OldValue);
    end;
    if Cell <> nil then
    begin
      if Value <> Ob(Cell.V) then
        Cell.V := Value;
    end
    else if Value <> OldValue then
    begin
      if Value = nil then
      begin
        { the compiler may have proven that the local exists here }
        if Assigned(VmTypes.WarnHook) then
          VmTypes.WarnHook(exRuntimeWarning,
            'assigning None to unbound local ' + ReprS(Name));
        Value := NoneO;
      end;
      F.Fast[I] := Value;
    end;
  end;
end;

{ PyFrame_LocalsToFast }
procedure TVmFrame.LocalsToFast;
begin
  if FastAsLocals and (State <> fsDone) then
  begin
    FrameLocalsToFast(Self, False);
    FastAsLocals := False;
  end;
end;

{ ---- initialize_locals of ceval.c ---- }

{ format_missing }
procedure FormatMissing(const Kind: string; const NameReprs: TStringArray;
  const QualName: string);
var
  N, I: Integer;
  NameStr, Tail, Joined: string;
begin
  N := Length(NameReprs);
  if N = 1 then
    NameStr := NameReprs[0]
  else if N = 2 then
    NameStr := NameReprs[0] + ' and ' + NameReprs[1]
  else
  begin
    Tail := ', ' + NameReprs[N - 2] + ', and ' + NameReprs[N - 1];
    Joined := '';
    for I := 0 to N - 3 do
    begin
      if I > 0 then
        Joined := Joined + ', ';
      Joined := Joined + NameReprs[I];
    end;
    NameStr := Joined + Tail;
  end;
  raise TypeErr(QualName + '() missing ' + IntToStr(N) + ' required ' +
    Kind + ' argument' + BoolToStr(N = 1, '', 's') + ': ' + NameStr);
end;

{ missing_arguments }
procedure MissingArguments(C: TVmCode; F: TVmFrame; Missing,
  DefCount: Integer; const QualName: string);
var
  Positional: Boolean;
  Kind: string;
  Start, End_, I, N: Integer;
  NameReprs: TStringArray;
begin
  Positional := DefCount <> -1;
  if Positional then
    Kind := 'positional'
  else
    Kind := 'keyword-only';
  if Positional then
  begin
    Start := 0;
    End_ := C.Code.ArgCount - DefCount;
  end
  else
  begin
    Start := C.Code.ArgCount;
    End_ := Start + C.Code.KwOnlyArgCount;
  end;
  SetLength(NameReprs, Missing);
  N := 0;
  for I := Start to End_ - 1 do
    if F.Fast[I] = nil then
    begin
      NameReprs[N] := ReprS(Ob(C.LocalNames[I]));
      Inc(N);
    end;
  SetLength(NameReprs, N);
  FormatMissing(Kind, NameReprs, QualName);
end;

{ too_many_positional }
procedure TooManyPositional(C: TVmCode; F: TVmFrame; Given: Integer;
  Defaults: TRef; const QualName: string);
var
  KwOnlyGiven, I, DefCount, Plural: Integer;
  Sig, KwOnlySig, WasWere: string;
begin
  KwOnlyGiven := 0;
  for I := C.Code.ArgCount to C.Code.ArgCount + C.Code.KwOnlyArgCount - 1 do
    if F.Fast[I] <> nil then
      Inc(KwOnlyGiven);
  if Defaults = nil then
    DefCount := 0
  else
    DefCount := TupleOf(Defaults).Count;
  if DefCount > 0 then
  begin
    Plural := 1;
    Sig := Format('from %d to %d',
      [C.Code.ArgCount - DefCount, C.Code.ArgCount]);
  end
  else
  begin
    Plural := Ord(C.Code.ArgCount <> 1);
    Sig := IntToStr(C.Code.ArgCount);
  end;
  if KwOnlyGiven > 0 then
    KwOnlySig := Format(' positional argument%s (and %d keyword-only ' +
      'argument%s)', [BoolToStr(Given <> 1, 's', ''), KwOnlyGiven,
      BoolToStr(KwOnlyGiven <> 1, 's', '')])
  else
    KwOnlySig := '';
  if (Given = 1) and (KwOnlyGiven = 0) then
    WasWere := 'was'
  else
    WasWere := 'were';
  raise TypeErr(QualName + '() takes ' + Sig + ' positional argument' +
    BoolToStr(Plural = 1, 's', '') + ' but ' + IntToStr(Given) + KwOnlySig +
    ' ' + WasWere + ' given');
end;

{ positional_only_passed_as_keyword: raises on a conflict }
procedure PosOnlyAsKeyword(C: TVmCode; KW: TVmTuple; const QualName: string);
var
  K, K2, N: Integer;
  Names: TStringArray;
begin
  N := 0;
  SetLength(Names, C.Code.PosOnlyArgCount * KW.Count + 1);
  for K := 0 to C.Code.PosOnlyArgCount - 1 do
    for K2 := 0 to KW.Count - 1 do
      if SOf(Ob(C.LocalNames[K])) = SOf(KW.Item(K2)) then
      begin
        Names[N] := SOf(KW.Item(K2));
        Inc(N);
      end;
  if N > 0 then
  begin
    SetLength(Names, N);
    raise TypeErr(QualName + '() got some positional-only arguments ' +
      'passed as keyword arguments: ''' + string.Join(', ', Names) + '''');
  end;
end;

{ initialize_locals }
procedure InitializeLocals(F: TVmFunction; Fr: TVmFrame; const A: TArgs);
var
  C: TVmCode;
  TotalArgs, I, J, N, KwCount, DefCount, M, Missing: Integer;
  KwDict: TVmDict;
  Keyword, Value: TVmObj;
  Found: Boolean;
  QualName: string;
  Items: TRefs;
begin
  C := CodeOf(Ob(F.Code));
  QualName := SOf(Ob(F.QualName));
  TotalArgs := C.Code.ArgCount + C.Code.KwOnlyArgCount;
  { a dictionary for the **kwargs parameter }
  KwDict := nil;
  if (C.Code.Flags and CO_VARKEYWORDS) <> 0 then
  begin
    KwDict := DictOf(NewDict);
    I := TotalArgs;
    if (C.Code.Flags and CO_VARARGS) <> 0 then
      Inc(I);
    Fr.Fast[I] := KwDict;
  end;
  { copy the positional arguments into the local variables }
  if A.N > C.Code.ArgCount then
    N := C.Code.ArgCount
  else
    N := A.N;
  for J := 0 to N - 1 do
    Fr.Fast[J] := A.Arg(J);
  { pack the other positional arguments into *args }
  if (C.Code.Flags and CO_VARARGS) <> 0 then
  begin
    if A.N = N then
      Fr.Fast[TotalArgs] := EmptyTuple
    else
    begin
      SetLength(Items, A.N - N);
      for J := N to A.N - 1 do
        Items[J - N] := A.Arg(J);
      Fr.Fast[TotalArgs] := NewTuple(Items);
    end;
  end;
  { the keyword arguments }
  if A.Kw <> nil then
  begin
    KwCount := A.NKw;
    for I := 0 to KwCount - 1 do
    begin
      Keyword := A.Kw.Item(I);
      Value := A.Arg(A.N + I);
      if not IsStr(Keyword) then
        raise TypeErr(QualName + '() keywords must be strings');
      { find the parameter, behind the positional-only ones }
      Found := False;
      J := C.Code.PosOnlyArgCount;
      while J < TotalArgs do
      begin
        if SOf(Ob(C.LocalNames[J])) = SOf(Keyword) then
        begin
          Found := True;
          Break;
        end;
        Inc(J);
      end;
      if not Found then
      begin
        if KwDict = nil then
        begin
          if C.Code.PosOnlyArgCount > 0 then
            PosOnlyAsKeyword(C, A.Kw, QualName);
          raise TypeErr(QualName +
            '() got an unexpected keyword argument ''' + SOf(Keyword) +
            '''');
        end;
        KwDict.Put(Keyword, Value);
        Continue;
      end;
      if Fr.Fast[J] <> nil then
        raise TypeErr(QualName + '() got multiple values for argument ''' +
          SOf(Keyword) + '''');
      Fr.Fast[J] := Value;
    end;
  end;
  { check the number of positional arguments }
  if (A.N > C.Code.ArgCount) and ((C.Code.Flags and CO_VARARGS) = 0) then
    TooManyPositional(C, Fr, A.N, F.Defaults, QualName);
  { add the missing positional arguments from the defaults }
  if A.N < C.Code.ArgCount then
  begin
    if F.Defaults = nil then
      DefCount := 0
    else
      DefCount := TupleOf(F.Defaults).Count;
    M := C.Code.ArgCount - DefCount;
    Missing := 0;
    for I := A.N to M - 1 do
      if Fr.Fast[I] = nil then
        Inc(Missing);
    if Missing > 0 then
      MissingArguments(C, Fr, Missing, DefCount, QualName);
    if N > M then
      I := N - M
    else
      I := 0;
    while I < DefCount do
    begin
      if Fr.Fast[M + I] = nil then
        Fr.Fast[M + I] := TupleOf(F.Defaults).Item(I);
      Inc(I);
    end;
  end;
  { add the missing keyword-only arguments from the kwdefaults }
  if C.Code.KwOnlyArgCount > 0 then
  begin
    Missing := 0;
    for I := C.Code.ArgCount to TotalArgs - 1 do
    begin
      if Fr.Fast[I] <> nil then
        Continue;
      if F.KwDefaults <> nil then
      begin
        Value := DictOf(F.KwDefaults).Get(Ob(C.LocalNames[I]));
        if Value <> nil then
        begin
          Fr.Fast[I] := Value;
          Continue;
        end;
      end;
      Inc(Missing);
    end;
    if Missing > 0 then
      MissingArguments(C, Fr, Missing, -1, QualName);
  end;
end;

{ _PyEval_Vector without running: a frame with the arguments in place }
function MakeFrame(F: TVmFunction; const A: TArgs): TRef;
var
  Fr: TVmFrame;
  C: TVmCode;
begin
  C := CodeOf(Ob(F.Code));
  Fr := TVmFrame.Create(tyFrame);
  Result := Fr;
  Fr.Func := F;
  Fr.Code := F.Code;
  Fr.Globals := F.Globals;
  Fr.Builtins := F.Builtins;
  if (C.Code.Flags and CO_OPTIMIZED) = 0 then
    Fr.Locals := F.Globals
  else
    Fr.Locals := nil;
  SetLength(Fr.Fast, C.NLocalsPlus + C.Code.StackSize);
  Fr.SP := 0;
  Fr.IP := 0;
  Fr.LastI := -1;
  Fr.Back := nil;
  Fr.State := fsCreated;
  Fr.Gen := nil;
  Fr.ExcStack := nil;
  Fr.TraceFn := nil;
  Fr.TraceLines := True;
  Fr.TraceOpcodes := False;
  Fr.FastAsLocals := False;
  Ob(Result).Track;
  InitializeLocals(F, Fr, A);
end;

{ __dict__ of a function, PyObject_GenericGetDict and GenericSetDict }
function FuncGetDict(S: TVmObj): TRef;
begin
  Result := VmCore.InstDict(S);
end;

procedure FuncSetDict(S, V: TVmObj);
begin
  if V = nil then
  begin
    S.FDict := nil;
    Exit;
  end;
  if not IsDict(V) then
    raise TypeErr('__dict__ must be set to a dictionary, not a ''' +
      V.Typ.Name + '''');
  S.FDict := V;
end;

{ _PyFunction_Vectorcall }
function CallFunction(F: TVmObj; const A: TArgs): TRef;
var
  Fn: TVmFunction;
  Fr: TVmFrame;
  Frame: TRef;
begin
  Fn := TVmFunction(F);
  Frame := MakeFrame(Fn, A);
  Fr := FrameOf(Frame);
  { a generator function runs its frame from the first instruction:
    COPY_FREE_VARS and MAKE_CELL can stand before the RETURN_GENERATOR,
    which makes the generator and returns it }
  Fr.State := fsRunning;
  try
    if not Assigned(EvalFrame) then
      raise SystemErr('EvalFrame is not written');
    Result := EvalFrame(Fr, nil);
  finally
    { a held frame object keeps its last state, as take_ownership does;
      a generator frame keeps the state that NewGen gave it }
    if Fr.State = fsRunning then
      Fr.State := fsDone;
  end;
end;

{ ---- the attributes of a frame ---- }

function FrameRepr(S: TVmObj): TRef;
var
  F: TVmFrame;
  C: TVmCode;
  Line: Integer;
begin
  F := TVmFrame(S);
  C := CodeOf(Ob(F.Code));
  Line := C.LineAt(F.LastI);
  Result := NewStr('<frame at ' + VmTypes.Hex(Pointer(S)) + ', file ' +
    ReprS(Ob(C.FileName)) + ', line ' + IntToStr(Line) + ', code ' +
    SOf(Ob(C.Name)) + '>');
end;

function FrameGetBack(S: TVmObj): TRef;
begin
  if TVmFrame(S).Back = nil then
    Result := NoneO
  else
    Result := TVmFrame(S).Back;
end;

function FrameGetLocalsAttr(S: TVmObj): TRef;
begin
  Result := TVmFrame(S).GetLocals;
end;

function FrameGetLineno(S: TVmObj): TRef;
var
  Line: Integer;
begin
  Line := CodeOf(Ob(TVmFrame(S).Code)).LineAt(TVmFrame(S).LastI);
  if Line < 0 then
    Result := NoneO
  else
    Result := NewInt(Line);
end;

function FrameGetLastI(S: TVmObj): TRef;
var
  LastI: Integer;
begin
  LastI := TVmFrame(S).LastI;
  if LastI < 0 then
    Result := NewInt(-1)
  else
    Result := NewInt(LastI * 2);
end;

function FrameGetGlobals(S: TVmObj): TRef;
begin
  if TVmFrame(S).Globals = nil then
    Result := NoneO
  else
    Result := TVmFrame(S).Globals;
end;

function FrameGetBuiltins(S: TVmObj): TRef;
begin
  if TVmFrame(S).Builtins = nil then
    Result := NoneO
  else
    Result := TVmFrame(S).Builtins;
end;

function FrameGetCodeAttr(S: TVmObj): TRef;
begin
  Result := TVmFrame(S).Code;
end;

function FrameGetTrace(S: TVmObj): TRef;
begin
  if TVmFrame(S).TraceFn = nil then
    Result := NoneO
  else
    Result := TVmFrame(S).TraceFn;
end;

procedure FrameSetTrace(S, V: TVmObj);
begin
  if V = NoneO then
    TVmFrame(S).TraceFn := nil
  else
    TVmFrame(S).TraceFn := V;
end;

function FrameGetTraceOpcodes(S: TVmObj): TRef;
begin
  Result := NewBool(TVmFrame(S).TraceOpcodes);
end;

procedure FrameSetTraceOpcodes(S, V: TVmObj);
begin
  if V.Typ <> tyBool then
    raise TypeErr('attribute value type must be bool');
  TVmFrame(S).TraceOpcodes := V = TrueO;
  if V = TrueO then
    { frame_settrace_opcodes sets the sticky flag of the interpreter }
    OpcodeTraceSet := True;
end;

function FrameGetTraceLines(S: TVmObj): TRef;
begin
  Result := NewBool(TVmFrame(S).TraceLines);
end;

procedure FrameSetTraceLines(S, V: TVmObj);
begin
  if V.Typ <> tyBool then
    raise TypeErr('attribute value type must be bool');
  TVmFrame(S).TraceLines := V = TrueO;
end;

{ frame_clear }
function FrameClearM(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFrame;
begin
  F := TVmFrame(S);
  if F.Gen <> nil then
  begin
    if FrameOf(TVmGen(F.Gen).Frame).State = fsRunning then
      raise RuntimeErr('cannot clear an executing frame');
    GenFinalize(TVmGen(F.Gen));
    Exit(NoneO);
  end;
  if F.State = fsRunning then
    raise RuntimeErr('cannot clear an executing frame');
  ClearFrame(F);
  Result := NoneO;
end;

{ frame_sizeof }
function FrameSizeof(S: TVmObj; const A: TArgs): TRef;
var
  C: TVmCode;
begin
  C := CodeOf(Ob(TVmFrame(S).Code));
  Result := NewInt(120 + 8 * (C.NLocalsPlus + C.Code.StackSize));
end;

{ ---- the stack model of mark_stacks ---- }

const
  { the kinds of a stack entry }
  kIterator = 1;
  kExcept = 2;
  kObject = 3;
  kNull = 4;
  kLasti = 5;
  BitsPerBlock = 3;
  Uninitialized = -2;
  Overflowed = -1;
  WillOverflow = Int64(1) shl 60;

{ an arithmetic shift right, also for negative values }
function AShr(V: Int64; N: Integer): Int64;
begin
  if V >= 0 then
    Result := V shr N
  else
    Result := -1 - ((-1 - V) shr N);
end;

function PushValue(Stack: Int64; Kind: Integer): Int64;
begin
  if QWord(Stack) >= QWord(WillOverflow) then
    Result := Overflowed
  else
    Result := (Stack shl BitsPerBlock) or Kind;
end;

function PopValue(Stack: Int64): Int64;
begin
  Result := AShr(Stack, BitsPerBlock);
end;

function TopOfStack(Stack: Int64): Integer;
begin
  Result := Stack and 7;
end;

function Peek(Stack: Int64; N: Integer): Integer;
begin
  Result := AShr(Stack, BitsPerBlock * (N - 1)) and 7;
end;

function StackSwap(Stack: Int64; N: Integer): Int64;
var
  ToSwap, Top, Shift: Integer;
  ReplacedLow: Int64;
begin
  ToSwap := Peek(Stack, N);
  Top := TopOfStack(Stack);
  Shift := BitsPerBlock * (N - 1);
  ReplacedLow := (Stack and not (Int64(7) shl Shift)) or
    (Int64(Top) shl Shift);
  Result := (ReplacedLow and not 7) or ToSwap;
end;

function PopToLevel(Stack: Int64; Level: Integer): Int64;
var
  LevelMaxStack: Int64;
begin
  if Level = 0 then
    Exit(0);
  LevelMaxStack := Int64(7) shl ((Level - 1) * BitsPerBlock);
  while Stack > LevelMaxStack do
    Stack := PopValue(Stack);
  Result := Stack;
end;

function CompatibleKind(FromKind, ToKind: Integer): Boolean;
begin
  if ToKind = 0 then
    Exit(False);
  if ToKind = kObject then
    Exit(FromKind <> kNull);
  if ToKind = kNull then
    Exit(True);
  Result := FromKind = ToKind;
end;

function CompatibleStack(FromStack, ToStack: Int64): Boolean;
var
  FromTop, ToTop: Integer;
begin
  if (FromStack < 0) or (ToStack < 0) then
    Exit(False);
  while FromStack > ToStack do
    FromStack := PopValue(FromStack);
  while FromStack <> 0 do
  begin
    FromTop := TopOfStack(FromStack);
    ToTop := TopOfStack(ToStack);
    if not CompatibleKind(FromTop, ToTop) then
      Exit(False);
    FromStack := PopValue(FromStack);
    ToStack := PopValue(ToStack);
  end;
  Result := ToStack = 0;
end;

function ExplainIncompatible(ToStack: Int64): string;
begin
  if ToStack = Overflowed then
    Exit('stack is too deep to analyze');
  if ToStack = Uninitialized then
    Exit('can''t jump into an exception handler, or code may be ' +
      'unreachable');
  case TopOfStack(ToStack) of
    kExcept:
      Result := 'can''t jump into an ''except'' block as there''s no ' +
        'exception';
    kLasti:
      Result := 'can''t jump into a re-raising block as there''s no ' +
        'location';
    kIterator:
      Result := 'can''t jump into the body of a for loop';
  else
    Result := 'incompatible stacks';
  end;
end;

{ marklines: the line that starts at each code unit, or -1 }
function MarkLines(C: TVmCode; Len: Integer): TIntDynArray;
var
  L: TCodeLines;
  I, LastLine: Integer;
begin
  Result := nil;
  SetLength(Result, Len);
  for I := 0 to Len - 1 do
    Result[I] := -1;
  L := C.Code.Lines;
  LastLine := -1;
  for I := 0 to High(L) do
    if (L[I].Line <> LastLine) and (L[I].Line <> -1) then
    begin
      Result[L[I].StartOffset div 2] := L[I].Line;
      LastLine := L[I].Line;
    end;
end;

{ the smallest marked line not before Line, or -1 }
function FirstLineNotBefore(const Lines: TIntDynArray;
  Line: Integer): Integer;
var
  I: Integer;
begin
  Result := MaxInt;
  for I := 0 to High(Lines) do
    if (Lines[I] < Result) and (Lines[I] >= Line) then
      Result := Lines[I];
  if Result = MaxInt then
    Result := -1;
end;

{ mark_stacks: the modelled stack at each code unit }
function MarkStacks(C: TVmCode; Len: Integer): TInt64DynArray;
var
  B, ET: RawByteString;
  Stacks: TInt64DynArray;
  I, J, Op, OpArg, NextI, Todo, Ext, Delta: Integer;
  NextStack, TargetStack: Int64;
  P, EEnd, StartOffset, Size, Handler, DepthAndLasti, Level: Integer;
  HasLastI: Boolean;
begin
  B := C.Code.Code;
  SetLength(Stacks, Len + 1);
  for I := 1 to Len do
    Stacks[I] := Uninitialized;
  Stacks[0] := 0;
  if (C.Code.Flags and (CO_GENERATOR or CO_COROUTINE or
    CO_ASYNC_GENERATOR)) <> 0 then
    { a generator is sent None while starting }
    Stacks[0] := PushValue(Stacks[0], kObject);
  Todo := 1;
  while Todo <> 0 do
  begin
    Todo := 0;
    I := 0;
    while I < Len do
    begin
      NextStack := Stacks[I];
      Op := Ord(B[I * 2 + 1]);
      Ext := 0;
      while Op = opEXTENDED_ARG do
      begin
        Ext := (Ext shl 8) or Ord(B[I * 2 + 2]);
        Inc(I);
        Op := Ord(B[I * 2 + 1]);
        Stacks[I] := NextStack;
      end;
      NextI := I + OpCaches[Op] + 1;
      if NextStack = Uninitialized then
      begin
        I := NextI;
        Continue;
      end;
      OpArg := (Ext shl 8) or Ord(B[I * 2 + 2]);
      case Op of
        opPOP_JUMP_IF_FALSE, opPOP_JUMP_IF_TRUE, opPOP_JUMP_IF_NONE,
        opPOP_JUMP_IF_NOT_NONE:
          begin
            J := NextI + OpArg;
            NextStack := PopValue(NextStack);
            Stacks[J] := NextStack;
            Stacks[NextI] := NextStack;
          end;
        opSEND:
          begin
            J := OpArg + NextI;
            Stacks[J] := NextStack;
            Stacks[NextI] := NextStack;
          end;
        opJUMP_FORWARD:
          begin
            J := OpArg + I + 1;
            Stacks[J] := NextStack;
          end;
        opJUMP_BACKWARD, opJUMP_BACKWARD_NO_INTERRUPT:
          begin
            J := I + 1 - OpArg;
            if (Stacks[J] = Uninitialized) and (J < I) then
              Todo := 1;
            Stacks[J] := NextStack;
          end;
        opGET_ITER, opGET_AITER:
          begin
            NextStack := PushValue(PopValue(NextStack), kIterator);
            Stacks[NextI] := NextStack;
          end;
        opFOR_ITER:
          begin
            TargetStack := PushValue(NextStack, kObject);
            Stacks[NextI] := TargetStack;
            J := OpArg + NextI;
            Stacks[J] := TargetStack;
          end;
        opEND_ASYNC_FOR:
          begin
            NextStack := PopValue(PopValue(NextStack));
            Stacks[NextI] := NextStack;
          end;
        opPUSH_EXC_INFO:
          begin
            NextStack := PushValue(NextStack, kExcept);
            Stacks[NextI] := NextStack;
          end;
        opPOP_EXCEPT:
          begin
            NextStack := PopValue(NextStack);
            Stacks[NextI] := NextStack;
          end;
        opRETURN_VALUE, opRETURN_CONST, opRAISE_VARARGS, opRERAISE:
          { the end of a block };
        opPUSH_NULL:
          begin
            NextStack := PushValue(NextStack, kNull);
            Stacks[NextI] := NextStack;
          end;
        opLOAD_GLOBAL:
          begin
            if (OpArg and 1) <> 0 then
              NextStack := PushValue(NextStack, kNull);
            NextStack := PushValue(NextStack, kObject);
            Stacks[NextI] := NextStack;
          end;
        opLOAD_ATTR:
          begin
            if (OpArg and 1) <> 0 then
            begin
              NextStack := PopValue(NextStack);
              NextStack := PushValue(NextStack, kNull);
              NextStack := PushValue(NextStack, kObject);
            end;
            Stacks[NextI] := NextStack;
          end;
        opCALL:
          begin
            for J := 0 to OpArg + 1 do
              NextStack := PopValue(NextStack);
            NextStack := PushValue(NextStack, kObject);
            Stacks[NextI] := NextStack;
          end;
        opSWAP:
          begin
            NextStack := StackSwap(NextStack, OpArg);
            Stacks[NextI] := NextStack;
          end;
        opCOPY:
          begin
            NextStack := PushValue(NextStack, Peek(NextStack, OpArg));
            Stacks[NextI] := NextStack;
          end;
        opCACHE, opRESERVED:
          raise SystemErr('unexpected instruction in mark_stacks');
      else
        Delta := OpStackEffect(Op, OpArg, -1);
        if Delta = INVALID_STACK_EFFECT then
          raise SystemErr('no stack effect for an instruction');
        while Delta < 0 do
        begin
          NextStack := PopValue(NextStack);
          Inc(Delta);
        end;
        while Delta > 0 do
        begin
          NextStack := PushValue(NextStack, kObject);
          Dec(Delta);
        end;
        Stacks[NextI] := NextStack;
      end;
      I := NextI;
    end;
    { the exception table }
    ET := C.Code.ExceptionTable;
    P := 1;
    EEnd := Length(ET) + 1;
    while P < EEnd do
    begin
      StartOffset := ExcVarint(ET, P);
      Size := ExcVarint(ET, P);
      Handler := ExcVarint(ET, P);
      DepthAndLasti := ExcVarint(ET, P);
      Level := DepthAndLasti shr 1;
      HasLastI := (DepthAndLasti and 1) <> 0;
      if Stacks[StartOffset] <> Uninitialized then
        if Stacks[Handler] = Uninitialized then
        begin
          Todo := 1;
          TargetStack := PopToLevel(Stacks[StartOffset], Level);
          if HasLastI then
            TargetStack := PushValue(TargetStack, kLasti);
          TargetStack := PushValue(TargetStack, kExcept);
          Stacks[Handler] := TargetStack;
        end;
    end;
  end;
  Result := Stacks;
end;

{ frame_setlineno }
procedure FrameSetLineno(S, V: TVmObj);
var
  F: TVmFrame;
  C: TVmCode;
  State: TFrameState;
  Event, NewLine, Len, I, Best, Err, Unbound, J: Integer;
  Lines: TIntDynArray;
  Stacks: TInt64DynArray;
  StartStack, BestStack, TargetStack: Int64;
  Msg: string;
begin
  F := TVmFrame(S);
  if V = nil then
    raise ErrOf(exAttributeError, 'cannot delete attribute');
  if V.Typ <> tyInt then
    raise ValueErr('lineno must be an integer');
  State := F.State;
  Event := -1;
  if Assigned(TraceEvent) then
    Event := TraceEvent();
  if Event < 0 then
    raise ValueErr('f_lineno can only be set in a trace function');
  case Event of
    evPyResume, evJump, evBranch, evLine, evPyYield:
      { setting f_lineno is allowed for these events };
    evPyStart:
      raise ValueErr('can''t jump from the ''call'' trace event of a ' +
        'new frame');
    evCall, evCReturn:
      raise ValueErr('can''t jump during a call');
    evPyReturn, evPyUnwind, evPyThrow, evRaise, evCRaise, evInstruction,
    evExcHandled:
      raise ValueErr('can only jump from a ''line'' trace event');
  else
    raise SystemErr('unexpected event type');
  end;
  if TVmInt(V).IsBig then
    raise ValueErr('lineno out of range');
  if (TVmInt(V).V > 2147483647) or (TVmInt(V).V < -2147483648) then
    raise ValueErr('lineno out of range');
  NewLine := TVmInt(V).V;
  C := CodeOf(Ob(F.Code));
  if NewLine < C.Code.FirstLineNo then
    raise ValueErr(Format('line %d comes before the current code block',
      [NewLine]));
  Len := Length(C.Code.Code) div 2;
  Lines := MarkLines(C, Len);
  J := NewLine;
  NewLine := FirstLineNotBefore(Lines, NewLine);
  if NewLine < 0 then
    raise ValueErr(Format('line %d comes after the current code block',
      [J]));
  Stacks := MarkStacks(C, Len);
  BestStack := Overflowed;
  Best := -1;
  if F.LastI < 0 then
    StartStack := Stacks[0]
  else
    StartStack := Stacks[F.LastI];
  Err := -1;
  Msg := 'cannot find bytecode for specified line';
  for I := 0 to Len - 1 do
    if Lines[I] = NewLine then
    begin
      TargetStack := Stacks[I];
      if CompatibleStack(StartStack, TargetStack) then
      begin
        Err := 0;
        if TargetStack > BestStack then
        begin
          BestStack := TargetStack;
          Best := I;
        end;
      end
      else if Err < 0 then
      begin
        if StartStack = Overflowed then
          Msg := 'stack to deep to analyze'
        else if StartStack = Uninitialized then
          Msg := 'can''t jump from unreachable code'
        else
        begin
          Msg := ExplainIncompatible(TargetStack);
          Err := 1;
        end;
      end;
    end;
  if Err <> 0 then
    raise ValueErr(Msg);
  { bind None to the locals that are still empty }
  Unbound := 0;
  for J := 0 to C.NLocalsPlus - 1 do
    if F.Fast[J] = nil then
      Inc(Unbound);
  if Unbound > 0 then
  begin
    if Assigned(VmTypes.WarnHook) then
      VmTypes.WarnHook(exRuntimeWarning,
        Format('assigning None to %d unbound local%s',
        [Unbound, BoolToStr(Unbound = 1, '', 's')]));
    for J := 0 to C.NLocalsPlus - 1 do
      if F.Fast[J] = nil then
        F.Fast[J] := NoneO;
  end;
  if State = fsSuspended then
    { account for the value popped by the yield }
    StartStack := PopValue(StartStack);
  while StartStack > BestStack do
  begin
    if TopOfStack(StartStack) = kExcept then
    begin
      { pop the exception stack as well as the value stack }
      if Length(F.ExcStack) > 0 then
        SetLength(F.ExcStack, Length(F.ExcStack) - 1);
    end;
    PopFrame(F);
    StartStack := PopValue(StartStack);
  end;
  F.LastI := Best;
  if State = fsSuspended then
    F.IP := Best + 1
  else
    F.IP := Best;
end;

{ ---- the hooks of VmExc ---- }

{ what print_exception needs of a frame }
procedure FramePlaceImpl(Frame: TVmObj; LastI: Integer; out FileName,
  Name: string; out Line, EndLine, Col, EndCol: Integer);
var
  F: TVmFrame;
  C: TVmCode;
  Pos: TCodePositions;
  U: Integer;
begin
  F := TVmFrame(Frame);
  C := CodeOf(Ob(F.Code));
  FileName := SOf(Ob(C.FileName));
  Name := SOf(Ob(C.Name));
  { LastI is a byte offset, as tb_lasti is in CPython }
  U := LastI div 2;
  if (LastI < 0) or (U >= Length(C.Code.Code) div 2) then
  begin
    Line := C.Code.FirstLineNo;
    EndLine := Line;
    Col := 0;
    EndCol := 0;
    Exit;
  end;
  Pos := C.Code.Positions;
  if U > High(Pos) then
  begin
    Line := -1;
    EndLine := -1;
    Col := -1;
    EndCol := -1;
    Exit;
  end;
  Line := Pos[U].Line;
  EndLine := Pos[U].EndLine;
  Col := Pos[U].Col;
  EndCol := Pos[U].EndCol;
end;

{ PyFrame_Check }
function FrameCheckImpl(O: TVmObj): Boolean;
begin
  Result := O is TVmFrame;
end;

{ the names of the innermost frame, for a NameError suggestion }
function FrameSugDataImpl(Frame: TVmObj; out D: VmExc.TNameSugData): Boolean;
var
  F: TVmFrame;
  C: TVmCode;
  I, N: Integer;
  Locals: TRef;
begin
  Result := Frame is TVmFrame;
  if not Result then
    Exit;
  F := TVmFrame(Frame);
  C := CodeOf(Ob(F.Code));
  N := 0;
  for I := 0 to C.NLocalsPlus - 1 do
    if (C.Code.LocalsPlusKinds[I] and CO_FAST_LOCAL) <> 0 then
      Inc(N);
  SetLength(D.Varnames, N);
  N := 0;
  for I := 0 to C.NLocalsPlus - 1 do
    if (C.Code.LocalsPlusKinds[I] and CO_FAST_LOCAL) <> 0 then
    begin
      D.Varnames[N] := C.LocalNames[I];
      Inc(N);
    end;
  Locals := nil;
  try
    Locals := F.GetLocals;
  except
    on E: EVmError do
      Locals := nil;
  end;
  D.Locals := Ob(Locals);
  D.Globals := Ob(F.Globals);
  D.Builtins := Ob(F.Builtins);
end;

procedure TVmGen.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Frame);
  VmCore.PyVisit(V, Name);
  VmCore.PyVisit(V, QualName);
  VmCore.PyVisit(V, Origin);
  for I := 0 to High(ExcInfo) do
    VmCore.PyVisit(V, ExcInfo[I]);
  VmCore.PyVisit(V, Finalizer);
end;

procedure TVmGen.ClearRefs;
var
  I: Integer;
begin
  inherited ClearRefs;
  Frame := nil;
  Name := nil;
  QualName := nil;
  Origin := nil;
  for I := 0 to High(ExcInfo) do
    ExcInfo[I] := nil;
  Finalizer := nil;
end;

{ ---- the attributes of a generator, a coroutine, an async generator ---- }

function GenRepr(S: TVmObj): TRef;
begin
  Result := NewStr('<generator object ' + SOf(Ob(TVmGen(S).QualName)) +
    ' at ' + VmTypes.Hex(Pointer(S)) + '>');
end;

function CoroRepr(S: TVmObj): TRef;
begin
  Result := NewStr('<coroutine object ' + SOf(Ob(TVmGen(S).QualName)) +
    ' at ' + VmTypes.Hex(Pointer(S)) + '>');
end;

function AsyncGenRepr(S: TVmObj): TRef;
begin
  Result := NewStr('<async_generator object ' +
    SOf(Ob(TVmGen(S).QualName)) + ' at ' + VmTypes.Hex(Pointer(S)) + '>');
end;

function GenGetName(S: TVmObj): TRef;
begin
  Result := TVmGen(S).Name;
end;

procedure GenSetName(S, V: TVmObj);
begin
  if (V = nil) or not IsStr(V) then
    raise TypeErr('__name__ must be set to a string object');
  TVmGen(S).Name := V;
end;

function GenGetQualName(S: TVmObj): TRef;
begin
  Result := TVmGen(S).QualName;
end;

procedure GenSetQualName(S, V: TVmObj);
begin
  if (V = nil) or not IsStr(V) then
    raise TypeErr('__qualname__ must be set to a string object');
  TVmGen(S).QualName := V;
end;

{ gi_yieldfrom, cr_await and ag_await }
function GenGetYieldFrom(S: TVmObj): TRef;
var
  Yf: TRef;
begin
  Yf := GenYieldFrom(TVmGen(S));
  if Yf = nil then
    Result := NoneO
  else
    Result := Yf;
end;

{ gi_running and cr_running }
function GenGetRunning(S: TVmObj): TRef;
begin
  Result := NewBool(FrameOf(TVmGen(S).Frame).State = fsRunning);
end;

{ gi_suspended, cr_suspended and ag_suspended }
function GenGetSuspended(S: TVmObj): TRef;
begin
  Result := NewBool(FrameOf(TVmGen(S).Frame).State = fsSuspended);
end;

{ gi_frame, cr_frame and ag_frame }
function GenGetFrame(S: TVmObj): TRef;
var
  F: TVmFrame;
begin
  F := FrameOf(TVmGen(S).Frame);
  if F.State = fsDone then
    Result := NoneO
  else
    Result := TVmGen(S).Frame;
end;

{ gi_code, cr_code and ag_code }
function GenGetCode(S: TVmObj): TRef;
begin
  Result := FrameOf(TVmGen(S).Frame).Code;
end;

{ cr_origin, a readonly member }
function GenGetOrigin(S: TVmObj): TRef;
begin
  if TVmGen(S).Origin = nil then
    Result := NoneO
  else
    Result := TVmGen(S).Origin;
end;

{ ag_running, a readonly member }
function GenGetRunningAsync(S: TVmObj): TRef;
begin
  Result := NewBool(TVmGen(S).RunningAsync);
end;

{ gen_sizeof }
function GenSizeof(S: TVmObj; const A: TArgs): TRef;
var
  C: TVmCode;
begin
  C := CodeOf(Ob(FrameOf(TVmGen(S).Frame).Code));
  Result := NewInt(144 + 8 * (C.NLocalsPlus + C.Code.StackSize));
end;

procedure TVmAsend.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Gen);
  VmCore.PyVisit(V, SendVal);
end;

procedure TVmAsend.ClearRefs;
begin
  inherited ClearRefs;
  Gen := nil;
  SendVal := nil;
end;

procedure TVmAthrow.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Gen);
  VmCore.PyVisit(V, Args);
end;

procedure TVmAthrow.ClearRefs;
begin
  inherited ClearRefs;
  Gen := nil;
  Args := nil;
end;

procedure TVmWrapped.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Val);
end;

procedure TVmWrapped.ClearRefs;
begin
  inherited ClearRefs;
  Val := nil;
end;

procedure TVmCoroWrapper.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Coro);
end;

procedure TVmCoroWrapper.ClearRefs;
begin
  inherited ClearRefs;
  Coro := nil;
end;

{ ---- generators, coroutines and async generators ---- }

type
  { the outcome of gen_send_ex2 }
  TGenRes = (grYield, grReturn, grExhausted);

{ an exception of the type T, without arguments }
function ExcNone(T: TVmType): EVmError;
begin
  Result := ErrExc(Ob(Call0(T)));
end;

{ PyGen_CheckExact or PyCoro_CheckExact }
function IsGenOrCoro(O: TVmObj): Boolean;
begin
  Result := (O is TVmGen) and
    (TVmGen(O).Kind in [gkGenerator, gkCoroutine]);
end;

{ gen_is_coroutine: a generator with CO_ITERABLE_COROUTINE }
function IsIterableCoroutine(O: TVmObj): Boolean;
begin
  Result := (O is TVmGen) and (TVmGen(O).Kind = gkGenerator) and
    ((CodeOf(Ob(FrameOf(TVmGen(O).Frame).Code)).Code.Flags and
    CO_ITERABLE_COROUTINE) <> 0);
end;

{ compute_cr_origin: the frames behind the running one, as tuples of
  (file, line, name) }
function ComputeCrOrigin: TRef;
var
  F: TVmFrame;
  C: TVmCode;
  N, I, Line: Integer;
  Items: TRefs;
  Triple: TRefs;
begin
  Result := nil;
  if (OriginDepth = 0) or not Assigned(RunningFrame) then
    Exit;
  F := RunningFrame();
  N := 0;
  while (F <> nil) and (N < OriginDepth) do
  begin
    Inc(N);
    if F.Back = nil then
      F := nil
    else
      F := FrameOf(F.Back);
  end;
  SetLength(Items, N);
  F := RunningFrame();
  for I := 0 to N - 1 do
  begin
    C := CodeOf(Ob(F.Code));
    Line := C.LineAt(F.LastI);
    SetLength(Triple, 3);
    Triple[0] := C.FileName;
    Triple[1] := NewInt(Line);
    Triple[2] := C.Name;
    Items[I] := NewTuple(Triple);
    if F.Back = nil then
      F := nil
    else
      F := FrameOf(F.Back);
  end;
  Result := NewTuple(Items);
end;

{ PyGen_NewWithQualName, PyCoro_New and PyAsyncGen_New: the generator
  that owns the frame, by the flags of its code }
function NewGen(Frame: TVmFrame): TRef;
var
  G: TVmGen;
  C: TVmCode;
  Fn: TVmFunction;
begin
  C := CodeOf(Ob(Frame.Code));
  if (C.Code.Flags and CO_ASYNC_GENERATOR) <> 0 then
  begin
    G := TVmGen.Create(tyAsyncGen);
    G.Kind := gkAsyncGen;
  end
  else if (C.Code.Flags and CO_COROUTINE) <> 0 then
  begin
    G := TVmGen.Create(tyCoroutine);
    G.Kind := gkCoroutine;
  end
  else
  begin
    G := TVmGen.Create(tyGenerator);
    G.Kind := gkGenerator;
  end;
  Result := G;
  G.Frame := Frame;
  Frame.Gen := G;
  Frame.State := fsCreated;
  { the frame was copied at the RETURN_GENERATOR, the first instruction:
    that one has run, the next is behind it }
  Frame.LastI := 0;
  Frame.IP := 1;
  if Frame.Func <> nil then
  begin
    Fn := TVmFunction(Ob(Frame.Func));
    G.Name := Fn.Name;
    G.QualName := Fn.QualName;
  end
  else
  begin
    G.Name := C.Name;
    G.QualName := C.QualName;
  end;
  G.ExcInfo := nil;
  G.Finalizer := nil;
  G.HooksInited := False;
  G.Closed := False;
  G.RunningAsync := False;
  if G.Kind = gkCoroutine then
    G.Origin := ComputeCrOrigin
  else
    G.Origin := nil;
  Ob(Result).Track;
end;

{ _PyGen_yf: the iterator of a yield from, or nil }
function GenYieldFrom(G: TVmGen): TRef;
var
  F: TVmFrame;
  C: TVmCode;
  B: RawByteString;
  Op, Arg: Integer;
begin
  Result := nil;
  F := FrameOf(G.Frame);
  if F.State in [fsCreated, fsDone] then
    Exit;
  C := CodeOf(Ob(F.Code));
  B := C.Code.Code;
  if (F.LastI < 0) or (F.LastI + 1 >= Length(B) div 2) then
    Exit;
  Op := Ord(B[(F.LastI + 1) * 2 + 1]);
  Arg := Ord(B[(F.LastI + 1) * 2 + 2]);
  if (Op <> opRESUME) and (Op <> opINSTRUMENTED_RESUME) then
    Exit;
  if Arg < 2 then
    Exit;
  if F.SP > 0 then
    Result := F.Fast[C.NLocalsPlus + F.SP - 1];
end;

{ gen_send_ex2: drives the generator. Arg is sent in (nil: None), Exc is
  raised where the frame is suspended (nil: none). grYield with R the
  yielded value, grReturn with R the return value, grExhausted when it
  was already done and there is nothing to raise. Errors raise. The
  exception state of the thread is swapped for the one of the generator
  around the call; EvalFrame does not touch it. }
function GenSendEx2(G: TVmGen; Arg: TVmObj; Exc: EVmError;
  Closing: Boolean; out R: TRef): TGenRes;
var
  F: TVmFrame;
  Saved: TRef;
  Msg: string;
begin
  F := FrameOf(G.Frame);
  R := nil;
  if (F.State = fsCreated) and (Arg <> nil) and (Arg <> NoneO) then
  begin
    Msg := 'can''t send non-None value to a just-started generator';
    if G.Kind = gkCoroutine then
      Msg := 'can''t send non-None value to a just-started coroutine'
    else if G.Kind = gkAsyncGen then
      Msg := 'can''t send non-None value to a just-started async ' +
        'generator';
    raise TypeErr(Msg);
  end;
  if F.State = fsRunning then
  begin
    Msg := 'generator already executing';
    if G.Kind = gkCoroutine then
      Msg := 'coroutine already executing'
    else if G.Kind = gkAsyncGen then
      Msg := 'async generator already executing';
    raise ValueErr(Msg);
  end;
  if F.State = fsDone then
  begin
    if (G.Kind = gkCoroutine) and not Closing then
      raise RuntimeErr('cannot reuse already awaited coroutine');
    if (Arg <> nil) and (Exc = nil) then
    begin
      { an exhausted generator: only send() gets a value back }
      R := NoneO;
      Exit(grReturn);
    end;
    if Exc <> nil then
      raise Exc;
    Exit(grExhausted);
  end;
  { push the argument onto the value stack }
  if Arg = nil then
    PushFrame(F, NoneO)
  else
    PushFrame(F, Arg);
  { the exception state of the thread becomes the one of the generator }
  Saved := nil;
  if Assigned(ExcInfoGet) then
    Saved := ExcInfoGet();
  if Assigned(ExcInfoSet) then
    if Length(G.ExcInfo) > 0 then
      ExcInfoSet(G.ExcInfo[0])
    else
      ExcInfoSet(nil);
  try
    F.State := fsRunning;
    if not Assigned(EvalFrame) then
      raise SystemErr('EvalFrame is not written');
    R := EvalFrame(F, Exc);
  except
    on E: EVmError do
    begin
      F.State := fsDone;
      { take_ownership: a held frame object keeps its last state }
      F.Gen := nil;
      G.ExcInfo := nil;
      if Assigned(ExcInfoSet) then
        ExcInfoSet(Saved);
      raise;
    end;
  end;
  if F.State = fsSuspended then
  begin
    { keep the exception state of the generator, restore the caller's }
    if Assigned(ExcInfoGet) and Assigned(ExcInfoSet) then
    begin
      SetLength(G.ExcInfo, 1);
      G.ExcInfo[0] := ExcInfoGet();
      ExcInfoSet(Saved);
    end;
    Exit(grYield);
  end;
  { the generator returned: it cannot be run again }
  F.State := fsDone;
  { take_ownership: a held frame object keeps its last state }
  F.Gen := nil;
  G.ExcInfo := nil;
  if Assigned(ExcInfoSet) then
    ExcInfoSet(Saved);
  if (Ob(R) = NoneO) and (G.Kind <> gkAsyncGen) and (Arg = nil) then
  begin
    { gen_iternext() gets no value }
    R := nil;
    Exit(grExhausted);
  end;
  Result := grReturn;
end;

{ gen_send_ex: like GenSendEx2, but a return raises StopIteration with
  the value, or StopAsyncIteration, and the result is the yielded value }
function GenSendEx(G: TVmGen; Arg: TVmObj; Exc: EVmError;
  Closing: Boolean): TRef;
var
  R: TRef;
  Res: TGenRes;
begin
  Res := GenSendEx2(G, Arg, Exc, Closing, R);
  case Res of
    grYield:
      Result := R;
    grReturn:
      if G.Kind = gkAsyncGen then
        raise ExcNone(exStopAsyncIteration)
      else
        raise StopErr(Ob(R));
  else
    raise StopErr(nil);
  end;
end;

{ gen_send_ex as the am_send protocol: True: it yielded R; False: it
  returned R }
function GenSend(G: TVmGen; V: TVmObj; out R: TRef): Boolean;
var
  Res: TGenRes;
begin
  Res := GenSendEx2(G, V, nil, False, R);
  Result := Res = grYield;
  if Res = grExhausted then
    R := nil;
end;

{ gen_send, the method }
function GenSendM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := GenSendEx(TVmGen(S), A.Arg(0), nil, False);
end;

{ gen_iternext, the tp_iternext slot }
function GenNext(S: TVmObj): TRef;
var
  R: TRef;
  Res: TGenRes;
begin
  Res := GenSendEx2(TVmGen(S), nil, nil, False, R);
  case Res of
    grYield:
      Result := R;
    grReturn:
      begin
        if Ob(R) <> NoneO then
          VmCore.StopValue := R
        else
          VmCore.StopValue := nil;
        Result := nil;
      end;
  else
    VmCore.StopValue := nil;
    Result := nil;
  end;
end;

{ gen_close_iter: closes the subiterator of a yield from }
procedure GenCloseIter(Yf: TVmObj);
var
  Meth: TRef;
begin
  if IsGenOrCoro(Yf) then
  begin
    GenClose(TVmGen(Yf));
    Exit;
  end;
  Meth := nil;
  try
    Meth := VmCore.TryAttrS(Yf, 'close');
  except
    on E: EVmError do
      if Assigned(VmCore.Unraisable) then
        VmCore.Unraisable(Ob(E.Val), '', Yf);
  end;
  if Meth <> nil then
    VmCore.Call0(Ob(Meth));
end;

{ _gen_throw: throws Typ (with Val and Tb) into the generator. The
  result is the yielded value; a return of the generator raises
  StopIteration with its value, and errors raise. }
function GenThrowFull(G: TVmGen; CloseOnGenExit: Boolean; Typ, Val,
  Tb: TVmObj): TRef;
var
  Yf: TRef;
  F: TVmFrame;
  State: TFrameState;
  E: EVmError;
  Meth: TRef;
  ExcObj, TbOut: TVmObj;
  Args: TRefs;
begin
  Yf := GenYieldFrom(G);
  if Yf <> nil then
  begin
    F := FrameOf(G.Frame);
    if IsInst(Typ, exGeneratorExit) and CloseOnGenExit then
    begin
      { close the subiterator, then throw here }
      State := F.State;
      F.State := fsRunning;
      try
        GenCloseIter(Ob(Yf));
      except
        on E: EVmError do
        begin
          F.State := State;
          Exit(GenSendEx(G, NoneO, E, False));
        end;
      end;
      F.State := State;
    end
    else if IsGenOrCoro(Ob(Yf)) then
    begin
      { yf is a generator or a coroutine: throw into it directly }
      State := F.State;
      F.State := fsRunning;
      try
        Result := GenThrowFull(TVmGen(Ob(Yf)), CloseOnGenExit, Typ, Val,
          Tb);
        F.State := State;
        Exit;
      except
        on E: EVmError do
        begin
          F.State := State;
          Exit(GenSendEx(G, NoneO, E, False));
        end;
      end;
    end
    else
    begin
      { yf is an iterator: call its throw method, if it has one }
      Meth := VmCore.TryAttrS(Ob(Yf), 'throw');
      if Meth <> nil then
      begin
        State := F.State;
        F.State := fsRunning;
        SetLength(Args, 1);
        Args[0] := Typ;
        if Val <> nil then
        begin
          SetLength(Args, 2);
          Args[1] := Val;
          if Tb <> nil then
          begin
            SetLength(Args, 3);
            Args[2] := Tb;
          end;
        end;
        try
          Result := VmCore.CallRefs(Ob(Meth), Args);
          F.State := State;
          Exit;
        except
          on E: EVmError do
          begin
            F.State := State;
            Exit(GenSendEx(G, NoneO, E, False));
          end;
        end;
      end;
    end;
  end;
  { throw_here: check the traceback, normalize, throw into the generator }
  if Tb = NoneO then
    Tb := nil
  else if (Tb <> nil) and not IsInst(Tb, VmExc.tyTraceback) then
    raise TypeErr('throw() third argument must be a traceback object');
  if IsExcType(Typ) then
  begin
    { a class: instantiate it }
    if Val = nil then
      ExcObj := Ob(Call0(Typ))
    else if IsTuple(Val) then
      ExcObj := Ob(CallEx(Typ, Val, nil))
    else if not IsInstance(Val, Typ) then
      ExcObj := Ob(Call1(Typ, Val))
    else
      ExcObj := Val;
    TbOut := Tb;
  end
  else if IsInst(Typ, exBaseException) then
  begin
    { an instance: the value must be a dummy }
    if (Val <> nil) and (Val <> NoneO) then
      raise TypeErr('instance exception may not have a separate value');
    ExcObj := Typ;
    TbOut := Tb;
    if TbOut = nil then
      TbOut := Ob(TVmExc(Typ).Trace);
  end
  else
    raise TypeErr('exceptions must be classes or instances deriving ' +
      'from BaseException, not ' + Typ.Typ.Name);
  if TbOut <> nil then
    TVmExc(ExcObj).Trace := TbOut;
  E := EVmError.CreateOf(ExcObj);
  Result := GenSendEx(G, NoneO, E, False);
end;

{ gen_throw, the method }
function GenThrowM(S: TVmObj; const A: TArgs): TRef;
var
  Typ, Val, Tb: TVmObj;
begin
  VmCore.CheckPos('throw', A, 1, 3);
  if (A.N > 1) and Assigned(VmTypes.WarnHook) then
    VmTypes.WarnHook(exDeprecationWarning,
      'the (type, exc, tb) signature of throw() is deprecated, use the ' +
      'single-arg signature instead.');
  Typ := A.Arg(0);
  Val := nil;
  Tb := nil;
  if A.N > 1 then
    Val := A.Arg(1);
  if A.N > 2 then
    Tb := A.Arg(2);
  Result := GenThrowFull(TVmGen(S), True, Typ, Val, Tb);
end;

{ throw at the protocol level: True: it yielded R; False: it returned R }
function GenThrow(G: TVmGen; E: TVmObj; out R: TRef): Boolean;
begin
  try
    R := GenThrowFull(G, True, E, nil, nil);
    Result := True;
  except
    on X: EVmError do
      if ErrIs(X, exStopIteration) then
      begin
        if Length(X.Exc.Extra) > 0 then
          R := X.Exc.Extra[0]
        else
          R := NoneO;
        Result := False;
      end
      else
        raise;
  end;
end;

{ gen_close }
procedure GenClose(G: TVmGen);
var
  F: TVmFrame;
  Yf: TRef;
  State: TFrameState;
  Err, E: EVmError;
  B: RawByteString;
  Res: TGenRes;
  R: TRef;
  Msg: string;
begin
  F := FrameOf(G.Frame);
  if F.State = fsCreated then
  begin
    F.State := fsDone;
    Exit;
  end;
  if F.State = fsDone then
    Exit;
  Err := nil;
  Yf := GenYieldFrom(G);
  if Yf <> nil then
  begin
    State := F.State;
    F.State := fsRunning;
    try
      GenCloseIter(Ob(Yf));
    except
      on E: EVmError do
        Err := E;
    end;
    F.State := State;
  end;
  { the opcode byte of the last instruction is the handler depth; the
    outermost try block may be ignored. This reads the opcode, as the C
    does, so it never is 1. }
  if Err = nil then
  begin
    B := CodeOf(Ob(F.Code)).Code.Code;
    if (F.LastI >= 0) and (F.LastI < Length(B) div 2) and
      ((Ord(B[F.LastI * 2 + 1]) = opYIELD_VALUE) or
      (Ord(B[F.LastI * 2 + 1]) = opINSTRUMENTED_YIELD_VALUE)) then
      if Ord(B[F.LastI * 2 + 1]) = 1 then
        Exit;
  end;
  if Err = nil then
    E := EVmError.CreateOf(Ob(Call0(exGeneratorExit)))
  else
    E := Err;
  try
    Res := GenSendEx2(G, NoneO, E, True, R);
  except
    on X: EVmError do
    begin
      { these errors are ignored }
      if ErrIs(X, exStopIteration) or ErrIs(X, exGeneratorExit) then
        Exit;
      raise;
    end;
  end;
  if Res = grYield then
  begin
    Msg := 'generator ignored GeneratorExit';
    if G.Kind = gkCoroutine then
      Msg := 'coroutine ignored GeneratorExit'
    else if G.Kind = gkAsyncGen then
      Msg := 'async generator ignored GeneratorExit';
    raise RuntimeErr(Msg);
  end;
end;

{ gen_close, the method }
function GenCloseM(S: TVmObj; const A: TArgs): TRef;
begin
  GenClose(TVmGen(S));
  Result := NoneO;
end;

{ _PyGen_Finalize }
procedure GenFinalize(G: TVmGen);
var
  F: TVmFrame;
  E: EVmError;
begin
  if G.Frame = nil then
    Exit;
  F := FrameOf(G.Frame);
  if F.State = fsDone then
    Exit;
  if (G.Kind = gkAsyncGen) and (G.Finalizer <> nil) and not G.Closed then
  begin
    try
      Call1(Ob(G.Finalizer), G);
    except
      on E: EVmError do
        if Assigned(VmCore.Unraisable) then
          VmCore.Unraisable(Ob(E.Val), '', G);
    end;
    Exit;
  end;
  if ((CodeOf(Ob(F.Code)).Code.Flags and CO_COROUTINE) <> 0) and
    (F.State = fsCreated) then
  begin
    { the coroutine was never awaited }
    if Assigned(VmTypes.WarnHook) then
      VmTypes.WarnHook(exRuntimeWarning, 'coroutine ''' +
        SOf(Ob(G.QualName)) + ''' was never awaited');
    Exit;
  end;
  try
    GenClose(G);
  except
    on E: EVmError do
      if Assigned(VmCore.Unraisable) then
        VmCore.Unraisable(Ob(E.Val), '', G);
  end;
end;

{ the tp_finalize slot }
procedure GenFinalizeSlot(S: TVmObj);
begin
  GenFinalize(TVmGen(S));
end;

{ _PyCoro_GetAwaitableIter }
function AwaitIter(O: TVmObj): TRef;
var
  R: TRef;
begin
  if ((O is TVmGen) and (TVmGen(O).Kind = gkCoroutine)) or
    IsIterableCoroutine(O) then
    Exit(O);
  if O.Typ.S[sAwait] <> nil then
  begin
    R := TUnaryFn(O.Typ.S[sAwait])(O);
    if R = nil then
      raise SystemErr('__await__ returned nil without an exception');
    if ((Ob(R) is TVmGen) and (TVmGen(Ob(R)).Kind = gkCoroutine)) or
      IsIterableCoroutine(Ob(R)) then
      raise TypeErr('__await__() returned a coroutine');
    if not IsIterator(Ob(R)) then
      raise TypeErr('__await__() returned non-iterator of type ''' +
        Ob(R).Typ.Name + '''');
    Exit(R);
  end;
  raise TypeErr('object ' + O.Typ.Name +
    ' can''t be used in ''await'' expression');
end;

{ coro_await: the __await__ of a coroutine }
function CoroAwait(S: TVmObj): TRef;
var
  W: TVmCoroWrapper;
begin
  W := TVmCoroWrapper.Create(tyCoroWrapper);
  Result := W;
  W.Coro := S;
  Ob(Result).Track;
end;

{ coro_wrapper_iternext }
function CoroWrapperNext(S: TVmObj): TRef;
begin
  Result := GenNext(Ob(TVmCoroWrapper(S).Coro));
end;

function CoroWrapperSendM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := GenSendM(Ob(TVmCoroWrapper(S).Coro), A);
end;

function CoroWrapperThrowM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := GenThrowM(Ob(TVmCoroWrapper(S).Coro), A);
end;

function CoroWrapperCloseM(S: TVmObj; const A: TArgs): TRef;
begin
  GenClose(TVmGen(Ob(TVmCoroWrapper(S).Coro)));
  Result := NoneO;
end;

{ ---- async generators ---- }

{ async_gen_init_hooks }
procedure AsyncGenInitHooks(G: TVmGen);
var
  F: TRef;
begin
  if G.HooksInited then
    Exit;
  G.HooksInited := True;
  if Assigned(AsyncGenFinalizer) then
  begin
    F := AsyncGenFinalizer();
    if F <> nil then
      G.Finalizer := F;
  end;
  if Assigned(AsyncGenFirstIter) then
  begin
    F := AsyncGenFirstIter();
    if F <> nil then
      Call1(Ob(F), G);
  end;
end;

{ _PyAsyncGenValueWrapperNew }
function NewWrapped(V: TVmObj): TRef;
var
  W: TVmWrapped;
begin
  W := TVmWrapped.Create(tyWrapped);
  Result := W;
  W.Val := V;
  Ob(Result).Track;
end;

{ async_gen_unwrap_value on a yielded value: an async yield raises
  StopIteration with the value, so that the await completes with it }
function AsyncUnwrapValue(G: TVmGen; R: TRef): TRef;
begin
  if Ob(R).Typ = tyWrapped then
  begin
    G.RunningAsync := False;
    raise StopErr(Ob(TVmWrapped(Ob(R)).Val));
  end;
  Result := R;
end;

{ the error path of async_gen_unwrap_value }
procedure AsyncUnwrapError(G: TVmGen; E: EVmError);
begin
  if ErrIs(E, exStopAsyncIteration) or ErrIs(E, exGeneratorExit) then
    G.Closed := True;
  G.RunningAsync := False;
end;

function NewAsend(G: TVmGen; SendVal: TVmObj): TRef;
var
  O: TVmAsend;
begin
  O := TVmAsend.Create(tyAsend);
  Result := O;
  O.Gen := G;
  O.SendVal := SendVal;
  O.State := awsInit;
  Ob(Result).Track;
end;

function NewAthrow(G: TVmGen; Args: TRef): TRef;
var
  O: TVmAthrow;
begin
  O := TVmAthrow.Create(tyAthrow);
  Result := O;
  O.Gen := G;
  O.Args := Args;
  O.State := awsInit;
  Ob(Result).Track;
end;

{ async_gen_asend_send }
function AsendSend(O: TVmAsend; Arg: TVmObj): TRef;
var
  G: TVmGen;
  A: TVmObj;
  Res: TGenRes;
  R: TRef;
begin
  G := GenOf(Ob(O.Gen));
  if O.State = awsClosed then
    raise RuntimeErr('cannot reuse already awaited __anext__()/asend()');
  if O.State = awsInit then
  begin
    if G.RunningAsync then
    begin
      O.State := awsClosed;
      raise RuntimeErr('anext(): asynchronous generator is already ' +
        'running');
    end;
    A := Arg;
    if (A = nil) or (A = NoneO) then
      A := Ob(O.SendVal);
    O.State := awsIter;
  end
  else
    A := Arg;
  G.RunningAsync := True;
  try
    Res := GenSendEx2(G, A, nil, False, R);
    case Res of
      grYield:
        Result := AsyncUnwrapValue(G, R);
      grReturn, grExhausted:
        raise ExcNone(exStopAsyncIteration);
    end;
  except
    on E: EVmError do
    begin
      AsyncUnwrapError(G, E);
      O.State := awsClosed;
      raise;
    end;
  end;
end;

{ async_gen_asend_iternext }
function AsendNext(S: TVmObj): TRef;
begin
  Result := AsendSend(TVmAsend(S), nil);
end;

{ async_gen_asend_throw }
function AsendThrowM(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmAsend;
  G: TVmGen;
  R: TRef;
begin
  O := TVmAsend(S);
  G := GenOf(Ob(O.Gen));
  if O.State = awsClosed then
    raise RuntimeErr('cannot reuse already awaited __anext__()/asend()');
  if O.State = awsInit then
  begin
    if G.RunningAsync then
    begin
      O.State := awsClosed;
      raise RuntimeErr('anext(): asynchronous generator is already ' +
        'running');
    end;
    O.State := awsIter;
    G.RunningAsync := True;
  end;
  try
    R := GenThrowM(G, A);
    Result := AsyncUnwrapValue(G, R);
  except
    on E: EVmError do
    begin
      AsyncUnwrapError(G, E);
      O.State := awsClosed;
      raise;
    end;
  end;
end;

{ async_gen_asend_close }
function AsendCloseM(S: TVmObj; const A: TArgs): TRef;
begin
  TVmAsend(S).State := awsClosed;
  Result := NoneO;
end;

{ async_gen_asend_send, the method }
function AsendSendM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := AsendSend(TVmAsend(S), A.Arg(0));
end;

{ check_error of async_gen_athrow_send: unwinds the drive state; in the
  aclose mode a StopAsyncIteration or GeneratorExit becomes a
  StopIteration }
procedure AthrowCheckError(O: TVmAthrow; G: TVmGen; E: EVmError);
begin
  G.RunningAsync := False;
  O.State := awsClosed;
  if (O.Args = nil) and (ErrIs(E, exStopAsyncIteration) or
    ErrIs(E, exGeneratorExit)) then
    raise StopErr(nil);
end;

{ async_gen_athrow_send }
function AthrowSend(O: TVmAthrow; Arg: TVmObj): TRef;
var
  G: TVmGen;
  F: TVmFrame;
  Res: TGenRes;
  R: TRef;
  Typ, Val, Tb: TVmObj;
  N: Integer;
begin
  G := GenOf(Ob(O.Gen));
  F := FrameOf(G.Frame);
  if O.State = awsClosed then
    raise RuntimeErr('cannot reuse already awaited aclose()/athrow()');
  if F.State = fsDone then
  begin
    O.State := awsClosed;
    raise StopErr(nil);
  end;
  if O.State = awsInit then
  begin
    if G.RunningAsync then
    begin
      O.State := awsClosed;
      if O.Args = nil then
        raise RuntimeErr('aclose(): asynchronous generator is already ' +
          'running')
      else
        raise RuntimeErr('athrow(): asynchronous generator is already ' +
          'running');
    end;
    if G.Closed then
    begin
      O.State := awsClosed;
      raise ExcNone(exStopAsyncIteration);
    end;
    if (Arg <> nil) and (Arg <> NoneO) then
      raise RuntimeErr('can''t send non-None value to a just-started ' +
        'coroutine');
    O.State := awsIter;
    G.RunningAsync := True;
    if O.Args = nil then
    begin
      { aclose() mode }
      G.Closed := True;
      try
        R := GenThrowFull(G, False, Ob(exGeneratorExit), nil, nil);
      except
        on E: EVmError do
        begin
          AthrowCheckError(O, G, E);
          raise;
        end;
      end;
      if Ob(R).Typ = tyWrapped then
      begin
        G.RunningAsync := False;
        O.State := awsClosed;
        raise RuntimeErr('async generator ignored GeneratorExit');
      end;
      Exit(R);
    end;
    { athrow() mode: unpack the arguments; a failure here leaves the
      drive state as it is, as the C does }
    N := TupleOf(O.Args).Count;
    VmCore.CheckPos('athrow', MakeArgs(TupleOf(O.Args).A, N, nil), 1, 3);
    Typ := TupleOf(O.Args).Item(0);
    Val := nil;
    Tb := nil;
    if N > 1 then
      Val := TupleOf(O.Args).Item(1);
    if N > 2 then
      Tb := TupleOf(O.Args).Item(2);
    try
      R := GenThrowFull(G, False, Typ, Val, Tb);
      Result := AsyncUnwrapValue(G, R);
      Exit;
    except
      on E: EVmError do
      begin
        AsyncUnwrapError(G, E);
        AthrowCheckError(O, G, E);
        raise;
      end;
    end;
  end;
  { the ITER state }
  if O.Args <> nil then
  begin
    { athrow() mode }
    try
      Res := GenSendEx2(G, Arg, nil, False, R);
      case Res of
        grYield:
          Result := AsyncUnwrapValue(G, R);
        grReturn, grExhausted:
          raise ExcNone(exStopAsyncIteration);
      end;
    except
      on E: EVmError do
      begin
        AsyncUnwrapError(G, E);
        raise;
      end;
    end;
    Exit;
  end;
  { aclose() mode }
  try
    Res := GenSendEx2(G, Arg, nil, False, R);
  except
    on E: EVmError do
    begin
      AthrowCheckError(O, G, E);
      raise;
    end;
  end;
  case Res of
    grYield:
      if Ob(R).Typ = tyWrapped then
      begin
        G.RunningAsync := False;
        O.State := awsClosed;
        raise RuntimeErr('async generator ignored GeneratorExit');
      end
      else
        Exit(R);
    grReturn, grExhausted:
      begin
        G.RunningAsync := False;
        O.State := awsClosed;
        raise StopErr(nil);
      end;
  end;
end;

{ async_gen_athrow_iternext }
function AthrowNext(S: TVmObj): TRef;
begin
  Result := AthrowSend(TVmAthrow(S), NoneO);
end;

{ async_gen_athrow_throw }
function AthrowThrowM(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmAthrow;
  G: TVmGen;
  R: TRef;
begin
  O := TVmAthrow(S);
  G := GenOf(Ob(O.Gen));
  if O.State = awsClosed then
    raise RuntimeErr('cannot reuse already awaited aclose()/athrow()');
  if O.State = awsInit then
  begin
    if G.RunningAsync then
    begin
      O.State := awsClosed;
      if O.Args = nil then
        raise RuntimeErr('aclose(): asynchronous generator is already ' +
          'running')
      else
        raise RuntimeErr('athrow(): asynchronous generator is already ' +
          'running');
    end;
    O.State := awsIter;
    G.RunningAsync := True;
  end;
  if O.Args <> nil then
  begin
    try
      R := GenThrowM(G, A);
      Result := AsyncUnwrapValue(G, R);
    except
      on E: EVmError do
      begin
        AsyncUnwrapError(G, E);
        G.RunningAsync := False;
        O.State := awsClosed;
        raise;
      end;
    end;
    Exit;
  end;
  { aclose() mode }
  try
    R := GenThrowM(G, A);
  except
    on E: EVmError do
    begin
      G.RunningAsync := False;
      O.State := awsClosed;
      if ErrIs(E, exStopAsyncIteration) or ErrIs(E, exGeneratorExit) then
        raise StopErr(nil);
      raise;
    end;
  end;
  if Ob(R).Typ = tyWrapped then
  begin
    G.RunningAsync := False;
    O.State := awsClosed;
    raise RuntimeErr('async generator ignored GeneratorExit');
  end;
  Result := R;
end;

{ async_gen_athrow_close }
function AthrowCloseM(S: TVmObj; const A: TArgs): TRef;
begin
  TVmAthrow(S).State := awsClosed;
  Result := NoneO;
end;

{ async_gen_athrow_send, the method }
function AthrowSendM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := AthrowSend(TVmAthrow(S), A.Arg(0));
end;

{ async_gen_anext, the __anext__ slot }
function AsyncGenANext(S: TVmObj): TRef;
var
  G: TVmGen;
begin
  G := TVmGen(S);
  AsyncGenInitHooks(G);
  Result := NewAsend(G, nil);
end;

{ asend(value) }
function AsyncGenAsendM(S: TVmObj; const A: TArgs): TRef;
var
  G: TVmGen;
begin
  G := TVmGen(S);
  AsyncGenInitHooks(G);
  Result := NewAsend(G, A.Arg(0));
end;

{ athrow(...) }
function AsyncGenAthrowM(S: TVmObj; const A: TArgs): TRef;
var
  G: TVmGen;
  Items: TRefs;
  I: Integer;
begin
  G := TVmGen(S);
  if (A.N > 1) and Assigned(VmTypes.WarnHook) then
    VmTypes.WarnHook(exDeprecationWarning,
      'the (type, exc, tb) signature of athrow() is deprecated, use the ' +
      'single-arg signature instead.');
  AsyncGenInitHooks(G);
  SetLength(Items, A.N);
  for I := 0 to A.N - 1 do
    Items[I] := A.Arg(I);
  Result := NewAthrow(G, NewTuple(Items));
end;

{ aclose() }
function AsyncGenAcloseM(S: TVmObj; const A: TArgs): TRef;
var
  G: TVmGen;
begin
  G := TVmGen(S);
  AsyncGenInitHooks(G);
  Result := NewAthrow(G, nil);
end;

procedure InitFunc;
var
  T: TVmType;
begin
  { ---- code objects ---- }
  tyCode := NewStatic('code', nil, TVmCode, [tfWeak]);
  tyCode.Flags := tyCode.Flags - [tfGC];
  T := tyCode;
  T.S[sNew] := @CodeNew;
  T.S[sRepr] := @CodeRepr;
  T.S[sHash] := @CodeHash;
  T.S[sRich] := @CodeRich;
  T.Doc := 'Create a code object.  Not for the faint of heart.';
  { the readonly members }
  VmCore.AddGet(T, 'co_argcount', @CodeGetArgCount, nil, True);
  VmCore.AddGet(T, 'co_posonlyargcount', @CodeGetPosOnly, nil, True);
  VmCore.AddGet(T, 'co_kwonlyargcount', @CodeGetKwOnly, nil, True);
  VmCore.AddGet(T, 'co_stacksize', @CodeGetStackSize, nil, True);
  VmCore.AddGet(T, 'co_flags', @CodeGetFlags, nil, True);
  VmCore.AddGet(T, 'co_nlocals', @CodeGetNLocals, nil, True);
  VmCore.AddGet(T, 'co_consts', @CodeGetConsts, nil, True);
  VmCore.AddGet(T, 'co_names', @CodeGetNames, nil, True);
  VmCore.AddGet(T, 'co_filename', @CodeGetFileName, nil, True);
  VmCore.AddGet(T, 'co_name', @CodeGetName, nil, True);
  VmCore.AddGet(T, 'co_qualname', @CodeGetQualName, nil, True);
  VmCore.AddGet(T, 'co_firstlineno', @CodeGetFirstLine, nil, True);
  VmCore.AddGet(T, 'co_linetable', @CodeGetLineTable, nil, True);
  VmCore.AddGet(T, 'co_exceptiontable', @CodeGetExcTable, nil, True);
  { the getsets without a setter }
  VmCore.AddGet(T, 'co_lnotab', @CodeGetLnotab);
  VmCore.AddGet(T, '_co_code_adaptive', @CodeGetAdaptive);
  VmCore.AddGet(T, 'co_varnames', @CodeGetVarnames);
  VmCore.AddGet(T, 'co_cellvars', @CodeGetCellvars);
  VmCore.AddGet(T, 'co_freevars', @CodeGetFreevars);
  VmCore.AddGet(T, 'co_code', @CodeGetCode);
  { the methods }
  VmCore.AddMethod(T, '__sizeof__', @CodeSizeof, mkNoArgs);
  VmCore.AddMethod(T, 'co_lines', @CodeLines, mkNoArgs);
  VmCore.AddMethod(T, 'co_positions', @CodePositions, mkNoArgs);
  VmCore.AddMethod(T, 'replace', @CodeReplace, mkAny);
  VmCore.AddMethod(T, '_varname_from_oparg', @CodeVarnameFromOparg, mkOne);
  VmCore.ReadyType(T);

  { the iterators of co_lines and co_positions }
  tyLineIter := NewStatic('line_iterator', nil, TVmLineIter, [tfBase]);
  tyLineIter.BasicSize := 64;
  tyLineIter.Flags := tyLineIter.Flags - [tfGC];
  T := tyLineIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @LineIterNext;
  VmCore.ReadyType(T);
  tyPosIter := NewStatic('positions_iterator', nil, TVmPosIter, [tfBase]);
  tyPosIter.BasicSize := 80;
  tyPosIter.Flags := tyPosIter.Flags - [tfGC];
  T := tyPosIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @PosIterNext;
  VmCore.ReadyType(T);

  { ---- functions ---- }
  tyFunction := NewStatic('function', nil, TVmFunction,
    [tfDict, tfWeak, tfMethodDescr]);
  tyFunction.BasicSize := 144;
  T := tyFunction;
  T.S[sNew] := @FuncNew;
  T.S[sCall] := @FuncCall;
  T.S[sRepr] := @FuncRepr;
  T.S[sGet] := @FuncDescrGet;
  { the members, __doc__ and __module__ are writable }
  VmCore.AddGet(T, '__closure__', @FuncGetClosure, nil, True);
  VmCore.AddGet(T, '__doc__', @FuncGetDoc, @FuncSetDoc, True);
  VmCore.AddGet(T, '__globals__', @FuncGetGlobals, nil, True);
  VmCore.AddGet(T, '__module__', @FuncGetModule, @FuncSetModule, True);
  VmCore.AddGet(T, '__builtins__', @FuncGetBuiltins, nil, True);
  { the getsets }
  VmCore.AddGet(T, '__code__', @FuncGetCode, @FuncSetCode);
  VmCore.AddGet(T, '__defaults__', @FuncGetDefaults, @FuncSetDefaults);
  VmCore.AddGet(T, '__kwdefaults__', @FuncGetKwDefaults, @FuncSetKwDefaults);
  VmCore.AddGet(T, '__annotations__', @FuncGetAnnotations,
    @FuncSetAnnotations);
  VmCore.AddGet(T, '__dict__', @FuncGetDict, @FuncSetDict);
  VmCore.AddGet(T, '__name__', @FuncGetName, @FuncSetName);
  VmCore.AddGet(T, '__qualname__', @FuncGetQualName, @FuncSetQualName);
  VmCore.AddGet(T, '__type_params__', @FuncGetTypeParams,
    @FuncSetTypeParams);
  VmCore.ReadyType(T);
  VmCore.FunctionType := tyFunction;

  { ---- frames ---- }
  tyFrame := NewStatic('frame', nil, TVmFrame, []);
  T := tyFrame;
  T.S[sRepr] := @FrameRepr;
  VmCore.AddGet(T, 'f_back', @FrameGetBack);
  VmCore.AddGet(T, 'f_locals', @FrameGetLocalsAttr);
  VmCore.AddGet(T, 'f_lineno', @FrameGetLineno, @FrameSetLineno);
  VmCore.AddGet(T, 'f_trace', @FrameGetTrace, @FrameSetTrace);
  VmCore.AddGet(T, 'f_lasti', @FrameGetLastI);
  VmCore.AddGet(T, 'f_globals', @FrameGetGlobals);
  VmCore.AddGet(T, 'f_builtins', @FrameGetBuiltins);
  VmCore.AddGet(T, 'f_code', @FrameGetCodeAttr);
  VmCore.AddGet(T, 'f_trace_opcodes', @FrameGetTraceOpcodes,
    @FrameSetTraceOpcodes);
  { f_trace_lines is a writable bool member }
  VmCore.AddGet(T, 'f_trace_lines', @FrameGetTraceLines,
    @FrameSetTraceLines, True);
  VmCore.AddMethod(T, 'clear', @FrameClearM, mkNoArgs);
  VmCore.AddMethod(T, '__sizeof__', @FrameSizeof, mkNoArgs);
  VmCore.ReadyType(T);

  { ---- generators ---- }
  tyGenerator := NewStatic('generator', nil, TVmGen, [tfWeak]);
  tyGenerator.BasicSize := 144;
  T := tyGenerator;
  T.S[sRepr] := @GenRepr;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @GenNext;
  T.S[sDel] := @GenFinalizeSlot;
  VmCore.AddMethod(T, 'send', @GenSendM, mkOne);
  VmCore.AddMethod(T, 'throw', @GenThrowM, mkPos, 1, 3);
  VmCore.AddMethod(T, 'close', @GenCloseM, mkNoArgs);
  VmCore.AddMethod(T, '__sizeof__', @GenSizeof, mkNoArgs);
  VmCore.AddGet(T, '__name__', @GenGetName, @GenSetName);
  VmCore.AddGet(T, '__qualname__', @GenGetQualName, @GenSetQualName);
  VmCore.AddGet(T, 'gi_yieldfrom', @GenGetYieldFrom);
  VmCore.AddGet(T, 'gi_running', @GenGetRunning);
  VmCore.AddGet(T, 'gi_frame', @GenGetFrame);
  VmCore.AddGet(T, 'gi_suspended', @GenGetSuspended);
  VmCore.AddGet(T, 'gi_code', @GenGetCode);
  VmCore.ReadyType(T);

  { ---- coroutines ---- }
  tyCoroutine := NewStatic('coroutine', nil, TVmGen, [tfWeak]);
  tyCoroutine.BasicSize := 144;
  T := tyCoroutine;
  T.S[sRepr] := @CoroRepr;
  T.S[sAwait] := @CoroAwait;
  T.S[sDel] := @GenFinalizeSlot;
  VmCore.AddMethod(T, 'send', @GenSendM, mkOne);
  VmCore.AddMethod(T, 'throw', @GenThrowM, mkPos, 1, 3);
  VmCore.AddMethod(T, 'close', @GenCloseM, mkNoArgs);
  VmCore.AddMethod(T, '__sizeof__', @GenSizeof, mkNoArgs);
  VmCore.AddGet(T, '__name__', @GenGetName, @GenSetName);
  VmCore.AddGet(T, '__qualname__', @GenGetQualName, @GenSetQualName);
  VmCore.AddGet(T, 'cr_await', @GenGetYieldFrom);
  VmCore.AddGet(T, 'cr_running', @GenGetRunning);
  VmCore.AddGet(T, 'cr_frame', @GenGetFrame);
  VmCore.AddGet(T, 'cr_code', @GenGetCode);
  VmCore.AddGet(T, 'cr_suspended', @GenGetSuspended);
  { cr_origin is a readonly member }
  VmCore.AddGet(T, 'cr_origin', @GenGetOrigin, nil, True);
  VmCore.ReadyType(T);

  { the wrapper of __await__ of a coroutine }
  tyCoroWrapper := NewStatic('coroutine_wrapper', nil, TVmCoroWrapper, []);
  T := tyCoroWrapper;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @CoroWrapperNext;
  T.Doc := 'A wrapper object implementing __await__ for coroutines.';
  VmCore.AddMethod(T, 'send', @CoroWrapperSendM, mkOne);
  VmCore.AddMethod(T, 'throw', @CoroWrapperThrowM, mkPos, 1, 3);
  VmCore.AddMethod(T, 'close', @CoroWrapperCloseM, mkNoArgs);
  VmCore.ReadyType(T);

  { ---- async generators ---- }
  tyAsyncGen := NewStatic('async_generator', nil, TVmGen, [tfWeak]);
  tyAsyncGen.BasicSize := 144;
  T := tyAsyncGen;
  T.S[sRepr] := @AsyncGenRepr;
  T.S[sAIter] := @VmTypes.MakeSelfIter;
  T.S[sANext] := @AsyncGenANext;
  T.S[sDel] := @GenFinalizeSlot;
  VmCore.AddMethod(T, 'asend', @AsyncGenAsendM, mkOne);
  VmCore.AddMethod(T, 'athrow', @AsyncGenAthrowM, mkAny);
  VmCore.AddMethod(T, 'aclose', @AsyncGenAcloseM, mkNoArgs);
  VmCore.AddMethod(T, '__sizeof__', @GenSizeof, mkNoArgs);
  VmCore.AddClassMethod(T, '__class_getitem__', @VmTypes.GetClassItem, mkOne);
  VmCore.AddGet(T, '__name__', @GenGetName, @GenSetName);
  VmCore.AddGet(T, '__qualname__', @GenGetQualName, @GenSetQualName);
  VmCore.AddGet(T, 'ag_await', @GenGetYieldFrom);
  VmCore.AddGet(T, 'ag_frame', @GenGetFrame);
  VmCore.AddGet(T, 'ag_code', @GenGetCode);
  VmCore.AddGet(T, 'ag_suspended', @GenGetSuspended);
  { ag_running is a readonly bool member }
  VmCore.AddGet(T, 'ag_running', @GenGetRunningAsync, nil, True);
  VmCore.ReadyType(T);

  { the awaitables of an async generator }
  tyAsend := NewStatic('async_generator_asend', nil, TVmAsend, []);
  tyAsend.BasicSize := 40;
  T := tyAsend;
  T.S[sAwait] := @VmTypes.MakeSelfIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @AsendNext;
  VmCore.AddMethod(T, 'send', @AsendSendM, mkOne);
  VmCore.AddMethod(T, 'throw', @AsendThrowM, mkPos, 1, 3);
  VmCore.AddMethod(T, 'close', @AsendCloseM, mkNoArgs);
  VmCore.ReadyType(T);

  tyAthrow := NewStatic('async_generator_athrow', nil, TVmAthrow, []);
  tyAthrow.BasicSize := 40;
  T := tyAthrow;
  T.S[sAwait] := @VmTypes.MakeSelfIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @AthrowNext;
  VmCore.AddMethod(T, 'send', @AthrowSendM, mkOne);
  VmCore.AddMethod(T, 'throw', @AthrowThrowM, mkPos, 1, 3);
  VmCore.AddMethod(T, 'close', @AthrowCloseM, mkNoArgs);
  VmCore.ReadyType(T);

  tyWrapped := NewStatic('async_generator_wrapped_value', nil, TVmWrapped,
    []);
  VmCore.ReadyType(tyWrapped);

  { ---- the hooks of the other units ---- }
  VmExc.FramePlace := @FramePlaceImpl;
  VmExc.FrameCheck := @FrameCheckImpl;
  VmExc.FrameSugData := @FrameSugDataImpl;
end;

end.
