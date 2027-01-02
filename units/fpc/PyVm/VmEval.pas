unit VmEval;

{ VmEval - the interpreter loop, the builtins and import.

  A translation of Python/ceval.c, bytecodes.c (without the specialized
  instructions), intrinsics.c, bltinmodule.c and import.c of CPython
  v3.12.15, and of the import machinery of Lib/importlib/_bootstrap.py
  and _bootstrap_external.py.

  Adaptations:
  - There is no specializing interpreter: of each family of bytecodes.c
    only the unspecialized instruction runs, and the cache units behind an
    instruction are skipped by the decoder of VmFunc. The INSTRUMENTED_*
    instructions and the pseudo instructions of the compiler raise
    SystemError, as no monitoring tool exists that could put them into a
    code object.
  - The recursion check of _PyEval_EvalFrameDefault is VmCore.EnterCall
    at the entry of EvalFrame.
  - The handled exception of the thread (tstate->exc_info->exc_value) is
    the variable CurExc of this unit. PUSH_EXC_INFO and POP_EXCEPT change
    it, and the compiler keeps them balanced, as in CPython. The hooks
    HandledException and ExcInfoGet walk down to the handled exception of
    an outer frame when CurExc is None, as _PyErr_GetTopmostException
    walks down the chain of exc_info items; the chain is the chain of
    running frames, each with its ExcStack.
  - print writes to the Pascal standard output while there is no sys
    module with a stdout; with a file argument it calls its write method,
    as PyFile_WriteObject does.
  - The intrinsics that make a TypeVar, ParamSpec, TypeVarTuple or
    TypeAliasType call the hook TypeParamIntrinsic, which the unit that
    ports Objects/typevarobject.c sets; without it they raise
    NotImplementedError. INTRINSIC_SET_FUNCTION_TYPE_PARAMS sets the
    type parameters of a function, as _Py_set_function_type_params
    does.
  - The import machinery of import.c, _bootstrap.py and
    _bootstrap_external.py is here: __import__, IMPORT_NAME, IMPORT_FROM
    and import *, RegisterModule, and the finding of .py files along
    sys.path, with __spec__, __file__, __path__, __cached__, __loader__
    and __package__. Only source files are found: there are no extension
    modules and no .pyc files (marshal is not ported), though __cached__
    is set; a namespace package gets a NamespaceLoader whose _path is
    the list of the portions, and __file__ None, as the backward
    compatibility hack of _init_module_attrs does;
    the FileFinder checks the filesystem directly and keeps no directory
    cache.
  - Until VmMods writes the sys module, InitEval makes a minimal one:
    modules, path, argv, platform, version, version_info (a plain
    tuple), maxsize, byteorder, executable (the Pascal program path),
    builtin_module_names and dont_write_bytecode. It has no stdin,
    stdout or stderr, so input raises RuntimeError("lost sys.stdin"),
    as CPython does without sys.stdin, and print writes to the Pascal
    standard output.
  - open calls the hook OpenHook; without it, until _io exists, it
    raises SystemError("open() needs the io module, which is not
    available").
  - eval and exec insert __builtins__ from the calling frame, as
    PyEval_GetBuiltins does; exec with a string source and a closure
    raises the TypeError directly, where the C sets the error and goes
    on (the observable behavior is the same).
  - sorted copies the items of its iterable: ToRefs gives the own array
    of a tuple, and the sort must not change the iterable.
  - STORE_NAME stores through VmCore.SetItem, as PyObject_SetItem does,
    so that the __setitem__ of a dict subclass namespace runs.
  - __debug__ is True; the Optimize argument of CompileSource does not
    change it.
  - WARN writes through warnings.warn when the warnings module is
    loaded, and to the Pascal standard error otherwise.
  - LOAD_SUPER_ATTR with the method flag pushes NULL and the attribute,
    because the C body never sets res2; the following CALL then calls the
    bound attribute. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, VmCore, VmFunc;

type
  { makes a module written in Pascal }
  TModuleMaker = function: TRef;

var
  { the dicts of the module builtins and of sys.modules }
  Builtins, Modules: TRef;
  { the running frame, or nil }
  CurFrame: TVmFrame = nil;
  { open(), until _io exists: the unit that writes the files sets this
    hook; without it open raises a SystemError that says so }
  OpenHook: function(S: TVmObj; const A: TArgs): TRef = nil;
  { the maker of the type-parameter intrinsics, set by the unit that
    ports Objects/typevarobject.c; nil: NotImplementedError. Op is the
    intrinsic number of pycore_intrinsics.h, A the lower and B the upper
    stack value (B = nil for CALL_INTRINSIC_1) }
  TypeParamIntrinsic: function(Op: Integer; A, B: TVmObj): TRef = nil;

{ PyEval_EvalCode: Locals may be nil; Closure is a tuple or nil }
function EvalCode(Code, Globals, Locals, Closure: TVmObj): TRef;
{ compile(Source, FileName, Mode) as an object }
function CompileSource(const Source, FileName, Mode: string;
  Flags: Integer = 0; Optimize: Integer = -1): TRef;
{ a module of Pascal that "import" finds under this name }
procedure RegisterModule(const Name: string; Maker: TModuleMaker);
{ import Name: the module itself, also for a dotted name }
function ImportName(const Name: string): TRef;
{ sys.exc_info()[1], or nil }
function HandledException: TVmObj;
{ PyErr_WarnEx, through warnings.warn of Python when it is loaded }
procedure Warn(Category: TVmType; const Msg: string; Level: Integer = 1);
procedure InitEval;

implementation

uses
  Classes, Math, PyStr, Ast, VmTypes, VmNum, VmText, VmSeq, VmExc, Opcode,
  PyCodes, PyCompiler, BigNum;

const
  { the arguments of BINARY_OP, Include/opcode.h }
  NB_ADD = 0;
  NB_AND = 1;
  NB_FLOOR_DIVIDE = 2;
  NB_LSHIFT = 3;
  NB_MATRIX_MULTIPLY = 4;
  NB_MULTIPLY = 5;
  NB_REMAINDER = 6;
  NB_OR = 7;
  NB_POWER = 8;
  NB_RSHIFT = 9;
  NB_SUBTRACT = 10;
  NB_TRUE_DIVIDE = 11;
  NB_XOR = 12;
  NB_INPLACE_ADD = 13;
  NB_INPLACE_POWER = 21;

  { the intrinsics, pycore_intrinsics.h }
  INTRINSIC_PRINT = 1;
  INTRINSIC_IMPORT_STAR = 2;
  INTRINSIC_STOPITERATION_ERROR = 3;
  INTRINSIC_ASYNC_GEN_WRAP = 4;
  INTRINSIC_UNARY_POSITIVE = 5;
  INTRINSIC_LIST_TO_TUPLE = 6;
  INTRINSIC_TYPEVAR = 7;
  INTRINSIC_PARAMSPEC = 8;
  INTRINSIC_TYPEVARTUPLE = 9;
  INTRINSIC_SUBSCRIPT_GENERIC = 10;
  INTRINSIC_TYPEALIAS = 11;
  INTRINSIC_PREP_RERAISE_STAR = 1;
  INTRINSIC_TYPEVAR_WITH_BOUND = 2;
  INTRINSIC_TYPEVAR_WITH_CONSTRAINTS = 3;
  INTRINSIC_SET_FUNCTION_TYPE_PARAMS = 4;

  { the flags of FORMAT_VALUE, pycore_opcode.h }
  FVC_MASK = $03;
  FVS_MASK = $04;
  FVS_HAVE_SPEC = $04;
  FVC_NONE = 0;
  FVC_STR = 1;
  FVC_REPR = 2;
  FVC_ASCII = 3;

  { the messages of ceval.c }
  NAME_ERROR_MSG = 'name ''%s'' is not defined';
  UNBOUNDLOCAL_ERROR_MSG = 'cannot access local variable ''%s'' where ' +
    'it is not associated with a value';
  UNBOUNDFREE_ERROR_MSG = 'cannot access free variable ''%s'' where it ' +
    'is not associated with a value in enclosing scope';
  CANNOT_CATCH_MSG = 'catching classes that do not inherit from ' +
    'BaseException is not allowed';
  CANNOT_EXCEPT_STAR_EG = 'catching ExceptionGroup with except* is not ' +
    'allowed. Use except instead.';

var
  { the handled exception of the thread, tstate->exc_info->exc_value;
    nil when there is none }
  CurExc: TRef;
  { the monitoring event being reported, tstate->what_event; -1 when
    no trace or profile function is running }
  CurrentEvent: Integer = -1;
  { the type of the awaitable that anext makes with a default }
  tyANextAwait: TVmType;
  { the modules of Pascal that RegisterModule has registered }
  Registered: array of record
    Name: string;
    Maker: TModuleMaker;
  end;

{ ---- the value stack of a frame ---- }

{ the N-th value from the top, 1-based; borrowed, it stays on the stack }
function Peek(F: TVmFrame; NP, N: Integer): TVmObj; inline;
begin
  Result := Ob(F.Fast[NP + F.SP - N]);
end;

{ pop the top value and keep it alive in the result }
function PopRef(F: TVmFrame; NP: Integer): TRef; inline;
begin
  Dec(F.SP);
  Result := F.Fast[NP + F.SP];
  F.Fast[NP + F.SP] := nil;
end;

procedure PushRef(F: TVmFrame; NP: Integer; const R: TRef); inline;
begin
  F.Fast[NP + F.SP] := R;
  Inc(F.SP);
end;

procedure PushObj(F: TVmFrame; NP: Integer; O: TVmObj); inline;
begin
  F.Fast[NP + F.SP] := O;
  Inc(F.SP);
end;

{ drop the N top values }
procedure Drop(F: TVmFrame; NP, N: Integer); inline;
var
  I: Integer;
begin
  for I := 1 to N do
  begin
    Dec(F.SP);
    F.Fast[NP + F.SP] := nil;
  end;
end;

{ the instruction at the code unit U, or the first one behind it }
function FindInstr(C: TVmCode; U: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := High(C.Instrs);
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if C.Instrs[Mid].Own < U then
      Lo := Mid + 1
    else
      Hi := Mid;
  end;
  Result := Lo;
end;

{ get_exception_handler of ceval.c }
function FindExcHandler(C: TVmCode; Instr: Integer; out Target, Level: Integer;
  out LastI: Boolean): Boolean;
var
  Data: RawByteString;
  StartP, EndP, Scan, Mid, Offset, Size, Hand, Depth: Integer;
begin
  Result := False;
  Target := 0;
  Level := 0;
  LastI := False;
  Data := C.Code.ExceptionTable;
  if Length(Data) = 0 then
    Exit;
  StartP := 1;
  EndP := Length(Data) + 1;
  if EndP - StartP > 40 then
  begin
    Scan := StartP;
    Offset := VmFunc.ExcVarint(Data, Scan);
    if Offset > Instr then
      Exit;
    repeat
      Mid := StartP + ((EndP - StartP) shr 1);
      { scan back to the start of the entry }
      while (Ord(Data[Mid]) and 128) = 0 do
        Dec(Mid);
      Scan := Mid;
      Offset := VmFunc.ExcVarint(Data, Scan);
      if Offset > Instr then
        EndP := Mid
      else
        StartP := Mid;
    until EndP - StartP <= 40;
  end;
  Scan := StartP;
  while Scan < EndP do
  begin
    Offset := VmFunc.ExcVarint(Data, Scan);
    if Offset > Instr then
      Break;
    Size := VmFunc.ExcVarint(Data, Scan);
    if Offset + Size > Instr then
    begin
      Hand := VmFunc.ExcVarint(Data, Scan);
      Depth := VmFunc.ExcVarint(Data, Scan);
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

{ ---- the messages of ceval.c ---- }

{ format_exc_check_arg: the message with the name, and the name attribute
  of a NameError itself, as the C sets it only for NameError }
function CheckArgErr(T: TVmType; const Msg: string; Name: TVmObj): EVmError;
var
  E: EVmError;
begin
  E := VmCore.ErrOf(T, Msg);
  if T = VmCore.exNameError then
    with E.Exc do
      if Length(Extra) >= 1 then
        Extra[0] := Name;
  Result := E;
end;

{ the NameError of format_exc_check_arg with NAME_ERROR_MSG }
function NameErr(Name: TVmObj): EVmError;
begin
  Result := CheckArgErr(VmCore.exNameError,
    'name ''' + Copy(VmCore.SOf(Name), 1, 200) + ''' is not defined',
    Name);
end;

{ the unbound_local_error label of the eval loop }
function UnboundLocalErr(C: TVmCode; Oparg: Integer): EVmError;
begin
  Result := VmCore.ErrOf(VmCore.exUnboundLocalError,
    'cannot access local variable ''' + VmCore.SOf(C.LocalNames[Oparg]) +
    ''' where it is not associated with a value');
end;

{ format_exc_unbound: a local variable or a free variable }
function UnboundErr(C: TVmCode; Oparg: Integer): EVmError;
var
  Name: TVmObj;
begin
  Name := C.LocalNames[Oparg];
  if Oparg < C.NLocalsPlus - C.NFree then
    Result := VmCore.ErrOf(VmCore.exUnboundLocalError,
      'cannot access local variable ''' + VmCore.SOf(Name) +
      ''' where it is not associated with a value')
  else
    Result := CheckArgErr(VmCore.exNameError,
      'cannot access free variable ''' + VmCore.SOf(Name) +
      ''' where it is not associated with a value in enclosing scope',
      Name);
end;

{ ---- the handled exception of the thread ---- }

{ _PyErr_GetTopmostException: CurExc, or down the chain of frames when it
  is None, as the C walks down the exc_info items }
function HandledException: TVmObj;
var
  F: TVmFrame;
  V: TVmObj;
  I: Integer;
begin
  V := Ob(CurExc);
  if (V <> nil) and (V <> VmCore.NoneO) then
    Exit(V);
  F := CurFrame;
  while F <> nil do
  begin
    for I := High(F.ExcStack) downto 0 do
    begin
      V := Ob(F.ExcStack[I]);
      if (V <> nil) and (V <> VmCore.NoneO) then
        Exit(V);
    end;
    if F.Back = nil then
      F := nil
    else
      F := TVmFrame(Ob(F.Back));
  end;
  Result := nil;
end;

{ sys.exc_info() of the thread, for VmFunc around a generator }
function ExcInfoGetImpl: TRef;
begin
  Result := CurExc;
end;

procedure ExcInfoSetImpl(E: TRef);
begin
  CurExc := E;
end;

{ the running frame, for VmFunc }
function RunningFrameImpl: TVmFrame;
begin
  Result := CurFrame;
end;

{ the monitoring event being reported, for the f_lineno setter }
function TraceEventImpl: Integer;
begin
  Result := CurrentEvent;
end;

{ ---- tracing and profiling, legacy_tracing.c and sysmodule.c ---- }

{ the names of the events, whatstrings of sysmodule.c }
function TraceName(Event: Integer): string;
begin
  case Event of
    evPyStart, evPyResume, evPyThrow:
      Result := 'call';
    evLine, evJump:
      Result := 'line';
    evPyReturn, evPyYield, evPyUnwind:
      Result := 'return';
    evRaise:
      Result := 'exception';
    evInstruction:
      Result := 'opcode';
    evCall:
      Result := 'c_call';
    evCReturn:
      Result := 'c_return';
  else
    Result := 'c_exception';
  end;
end;

{ call_trampoline of sysmodule.c: call the Python-level function with
  the frame, the event name and the argument, syncing the fast locals
  around the call }
function CallTrampoline(Callback: TRef; F: TVmFrame; Event: Integer;
  Arg: TRef): TRef;
var
  Args: TRefs;
  OldEvent: Integer;
begin
  if F.FastAsLocals then
    F.GetLocals;
  SetLength(Args, 3);
  Args[0] := F;
  Args[1] := VmCore.NewStr(TraceName(Event));
  if Arg = nil then
    Args[2] := VmCore.NoneO
  else
    Args[2] := Arg;
  OldEvent := CurrentEvent;
  CurrentEvent := Event;
  try
    try
      Result := VmCore.CallRefs(VmCore.Ob(Callback), Args);
    finally
      { PyFrame_LocalsToFast(frame, 1) }
      if F.FastAsLocals and (F.State <> VmFunc.fsDone) then
      begin
        VmFunc.FrameLocalsToFast(F, True);
        F.FastAsLocals := False;
      end;
    end;
  finally
    CurrentEvent := OldEvent;
  end;
end;

{ trace_trampoline of sysmodule.c: the call events use the global
  function, the others the f_trace of the frame; the result becomes
  the new f_trace when it is not None, and an error in the function
  disables tracing }
procedure FireTrace(F: TVmFrame; Event: Integer; Arg: TRef);
var
  Callback, R: TRef;
begin
  if (VmFunc.Tracing <> 0) or (VmFunc.TraceObj = nil) then
    Exit;
  if (Event = evPyStart) or (Event = evPyResume) or
    (Event = evPyThrow) then
    Callback := VmFunc.TraceObj
  else
    Callback := F.TraceFn;
  if Callback = nil then
    Exit;
  Inc(VmFunc.Tracing);
  try
    R := CallTrampoline(Callback, F, Event, Arg);
  except
    on E: Exception do
    begin
      Dec(VmFunc.Tracing);
      VmFunc.TraceObj := nil;
      VmFunc.TraceActive := VmFunc.ProfileObj <> nil;
      F.TraceFn := nil;
      raise;
    end;
  end;
  Dec(VmFunc.Tracing);
  if Ob(R) <> VmCore.NoneO then
    F.TraceFn := R;
end;

{ profile_trampoline of sysmodule.c: the global function is always
  called, its result is ignored, and an error disables profiling }
procedure FireProfile(F: TVmFrame; Event: Integer; Arg: TRef);
var
  R: TRef;
begin
  if (VmFunc.Tracing <> 0) or (VmFunc.ProfileObj = nil) then
    Exit;
  Inc(VmFunc.Tracing);
  try
    R := CallTrampoline(VmFunc.ProfileObj, F, Event, Arg);
  except
    on E: Exception do
    begin
      Dec(VmFunc.Tracing);
      VmFunc.ProfileObj := nil;
      VmFunc.TraceActive := VmFunc.TraceObj <> nil;
      raise;
    end;
  end;
  Dec(VmFunc.Tracing);
  R := nil;
end;

{ sys_trace_exception_func: the argument is (type, value, traceback) }
procedure FireException(F: TVmFrame; E: EVmError);
var
  V: TVmObj;
  Tb, T: TRef;
begin
  if E.Val = nil then
    Exit;
  V := Ob(E.Val);
  Tb := nil;
  if V is TVmExc then
    Tb := TVmExc(V).Trace;
  if Tb = nil then
    T := VmCore.NoneO
  else
    T := Tb;
  FireTrace(F, evRaise, VmCore.Tuple3(V.Typ, V, Ob(T)));
end;

{ the return event with no argument when a frame unwinds with an
  error, sys_trace_func3 and sys_profile_unwind }
procedure FireUnwind(F: TVmFrame);
begin
  FireProfile(F, evPyUnwind, nil);
  FireTrace(F, evPyUnwind, nil);
end;

{ the module in sys.modules, for VmExc and ImportName }
function ModuleLoadedImpl(const Name: string): TRef;
begin
  Result := VmCore.DictOf(Modules).GetS(Name);
end;

{ ---- zero-argument super ---- }

{ super_init_without_args of typeobject.c, from the running frame }
procedure SuperArgsImpl(out T, O: TRef);
var
  F: TVmFrame;
  C: TVmCode;
  First: TVmObj;
  I, FirstFree: Integer;
  Cell: TVmCell;
  Typ: TVmObj;
begin
  T := nil;
  O := nil;
  F := CurFrame;
  if F = nil then
    raise VmCore.RuntimeErr('super(): no current frame');
  C := TVmCode(Ob(F.Code));
  if C.Code.ArgCount = 0 then
    raise VmCore.RuntimeErr('super(): no arguments');
  First := Ob(F.Fast[0]);
  { the first argument may be a cell }
  if (First <> nil) and (First is TVmCell) and
    ((C.Code.LocalsPlusKinds[0] and PyCodes.CO_FAST_CELL) <> 0) then
    First := Ob(TVmCell(First).V);
  if First = nil then
    raise VmCore.RuntimeErr('super(): arg[0] deleted');
  { look for __class__ in the free variables }
  Typ := nil;
  FirstFree := C.NLocalsPlus - C.NFree;
  for I := FirstFree to C.NLocalsPlus - 1 do
    if VmCore.SOf(C.LocalNames[I]) = '__class__' then
    begin
      if not (Ob(F.Fast[I]) is TVmCell) then
        raise VmCore.RuntimeErr('super(): bad __class__ cell');
      Cell := TVmCell(Ob(F.Fast[I]));
      Typ := Ob(Cell.V);
      if Typ = nil then
        raise VmCore.RuntimeErr('super(): empty __class__ cell');
      if not VmCore.IsType(Typ) then
        raise VmCore.RuntimeErr('super(): __class__ is not a type (' +
          Typ.Typ.Name + ')');
      Break;
    end;
  if Typ = nil then
    raise VmCore.RuntimeErr('super(): __class__ cell not found');
  T := Typ;
  O := First;
end;

{ ---- warnings and unraisable errors ---- }

{ PyErr_WarnEx: through warnings.warn when the module is loaded }
procedure Warn(Category: TVmType; const Msg: string; Level: Integer);
var
  W, F, M, C: TRef;
begin
  W := VmCore.DictOf(Modules).GetS('warnings');
  if W <> nil then
  begin
    F := VmCore.TryAttrS(Ob(W), 'warn');
    if F <> nil then
    begin
      M := VmCore.NewStr(Msg);
      C := Category;
      VmCore.CallRefs(Ob(F), [Ob(M), Ob(C), Ob(VmCore.NewInt(Level))]);
      Exit;
    end;
  end;
  { no warnings module: the default warning goes to stderr }
  Write(StdErr, Category.Name, ': ', Msg, LineEnding);
end;

{ the hook of VmTypes, without the stack level }
procedure WarnHookImpl(Category: TVmType; const Msg: string);
begin
  Warn(Category, Msg, 1);
end;

{ _PyErr_WriteUnraisableMsg: print the error, it cannot be raised }
procedure UnraisableImpl(E: TVmObj; const Msg: string; Where: TVmObj);
var
  S: string;
begin
  S := '';
  if Msg <> '' then
    S := Msg + ': ';
  if Where <> nil then
    S := S + VmCore.ReprS(Where) + ': ';
  Write(StdErr, S, VmExc.ExceptionText(E), LineEnding);
end;

{ the __name__ of the module that runs, for VmCore }
function CurrentModuleImpl: TRef;
var
  F: TVmFrame;
begin
  F := CurFrame;
  if F = nil then
    Exit(VmCore.NoneO);
  Result := VmCore.DictOf(F.Globals).GetS('__name__');
  if Result = nil then
    Result := VmCore.NoneO;
end;

{ ---- the exception table ---- }

{ the error label and exception_unwind of the eval loop. CurK is the
  instruction that raised. True: a handler was found and NewK is it;
  False: the exception leaves the frame. }
function HandleError(F: TVmFrame; C: TVmCode; NP, CurK: Integer;
  E: EVmError; out NewK: Integer): Boolean;
var
  Target, Level: Integer;
  HasLastI, WasReraise: Boolean;
  L: TRef;
begin
  WasReraise := E.Reraise;
  E.Reraise := False;
  if not WasReraise then
    { PyTraceBack_Here, with the byte offset of tb_lasti }
    VmExc.AddTrace(E.Exc, F, F.LastI * 2, C.LineAt(F.LastI));
  NewK := -1;
  if not FindExcHandler(C, C.Instrs[CurK].Own, Target, Level, HasLastI) then
  begin
    { no handler: the whole value stack is dropped, as exception_unwind
      does, and the error goes on to the caller }
    while F.SP > 0 do
    begin
      Dec(F.SP);
      F.Fast[NP + F.SP] := nil;
    end;
    Exit(False);
  end;
  { pop the stack down to the level of the handler }
  while F.SP > Level do
  begin
    Dec(F.SP);
    F.Fast[NP + F.SP] := nil;
  end;
  if HasLastI then
  begin
    L := VmCore.NewInt(F.LastI);
    PushObj(F, NP, Ob(L));
  end;
  PushObj(F, NP, Ob(E.Val));
  NewK := FindInstr(C, Target);
  F.IP := Target;
  Result := True;
end;

{ ---- raise ---- }

{ an exception that is raised again: no chaining and no new traceback
  entry, as _PyErr_SetRaisedException does }
function ReraiseErr(E: TVmObj): EVmError;
var
  R: EVmError;
begin
  R := EVmError.CreateOf(E);
  R.Reraise := True;
  Result := R;
end;

{ do_raise with an exception and a cause }
procedure RaiseOne(Exc, CauseObj: TVmObj);
var
  V, FC: TRef;
begin
  if VmCore.IsExcType(Exc) then
  begin
    V := VmCore.Call0(Exc);
    if not (Ob(V) is TVmExc) then
      raise VmCore.TypeErr('calling ' + VmCore.ReprS(Exc) +
        ' should have returned an instance of BaseException, not ' +
        VmCore.ReprS(Ob(V).Typ));
  end
  else if Exc is TVmExc then
    V := Exc
  else
    raise VmCore.TypeErr('exceptions must derive from BaseException');
  if CauseObj <> nil then
  begin
    if VmCore.IsExcType(CauseObj) then
      FC := VmCore.Call0(CauseObj)
    else if CauseObj is TVmExc then
      FC := CauseObj
    else if CauseObj = VmCore.NoneO then
      FC := nil
    else
      raise VmCore.TypeErr('exception causes must derive from ' +
        'BaseException');
    with TVmExc(Ob(V)) do
    begin
      Cause := Ob(FC);
      SuppressContext := True;
    end;
  end;
  raise VmCore.ErrExc(Ob(V));
end;

{ RAISE_VARARGS }
procedure DoRaise(F: TVmFrame; NP, Oparg: Integer);
var
  Exc, Cause: TRef;
  E: TVmObj;
begin
  case Oparg of
    0:
      begin
        { reraise: the handled exception, without chaining }
        E := HandledException;
        if (E = nil) or (E = VmCore.NoneO) then
          raise VmCore.RuntimeErr('No active exception to reraise');
        raise ReraiseErr(E);
      end;
    1:
      begin
        Exc := PopRef(F, NP);
        RaiseOne(Ob(Exc), nil);
      end;
    2:
      begin
        Cause := PopRef(F, NP);
        Exc := PopRef(F, NP);
        RaiseOne(Ob(Exc), Ob(Cause));
      end;
  else
    raise VmCore.SystemErr('bad RAISE_VARARGS oparg');
  end;
end;

{ RERAISE: the exception on top, and the lasti below it when Oparg > 0 }
procedure DoReraise(F: TVmFrame; C: TVmCode; NP, Oparg: Integer);
var
  Exc: TRef;
  LastI: TVmObj;
begin
  if Oparg > 0 then
  begin
    LastI := Peek(F, NP, Oparg + 1);
    if not VmCore.IsInt(LastI) then
      raise VmCore.SystemErr('lasti is not an int');
    F.LastI := VmCore.IntVal(LastI);
  end;
  Exc := PopRef(F, NP);
  raise ReraiseErr(Ob(Exc));
end;

{ ---- exception matching ---- }

{ PyErr_GivenExceptionMatches: the instance Given against a class or a
  tuple of classes }
function GivenMatches(Given, Match: TVmObj): Boolean;
var
  T: TVmTuple;
  I: Integer;
begin
  if VmCore.IsTuple(Match) then
  begin
    T := VmCore.TupleOf(Match);
    for I := 0 to T.Count - 1 do
      if GivenMatches(Given, T.Item(I)) then
        Exit(True);
    Result := False;
  end
  else
    Result := VmCore.IsSubclass(Given.Typ, Match);
end;

{ check_except_type_valid }
procedure CheckExceptTypeValid(Right: TVmObj);
var
  T: TVmTuple;
  I: Integer;
begin
  if VmCore.IsTuple(Right) then
  begin
    T := VmCore.TupleOf(Right);
    for I := 0 to T.Count - 1 do
      if not VmCore.IsExcType(T.Item(I)) then
        raise VmCore.TypeErr(CANNOT_CATCH_MSG);
  end
  else if not VmCore.IsExcType(Right) then
    raise VmCore.TypeErr(CANNOT_CATCH_MSG);
end;

{ check_except_star_type_valid }
procedure CheckExceptStarTypeValid(Right: TVmObj);
var
  T: TVmTuple;
  I: Integer;
  IsSub: Boolean;
begin
  CheckExceptTypeValid(Right);
  IsSub := False;
  if VmCore.IsTuple(Right) then
  begin
    T := VmCore.TupleOf(Right);
    for I := 0 to T.Count - 1 do
    begin
      IsSub := VmCore.IsSubclass(T.Item(I), VmCore.exBaseExceptionGroup);
      if IsSub then
        Break;
    end;
  end
  else
    IsSub := VmCore.IsSubclass(Right, VmCore.exBaseExceptionGroup);
  if IsSub then
    raise VmCore.TypeErr(CANNOT_EXCEPT_STAR_EG);
end;

{ exception_group_match of ceval.c. False: no match and no error; the
  outputs are None and the exception. True: Match and Rest are set. }
function ExceptionGroupMatch(F: TVmFrame; C: TVmCode; NP: Integer;
  ExcValue, MatchType: TVmObj; out Match, Rest: TRef): Boolean;
var
  Excs, Wrapped, Pair, Msg: TRef;
  T: TVmTuple;
begin
  Match := nil;
  Rest := nil;
  if ExcValue = VmCore.NoneO then
  begin
    Match := VmCore.NoneO;
    Rest := VmCore.NoneO;
    Exit(True);
  end;
  if GivenMatches(ExcValue, MatchType) then
  begin
    if VmCore.IsInst(ExcValue, VmCore.exBaseExceptionGroup) then
      Match := ExcValue
    else
    begin
      { a naked exception is wrapped in a group }
      Excs := VmCore.Tuple1(ExcValue);
      Msg := VmCore.NewStr('');
      Wrapped := VmCore.Call2(VmCore.exBaseExceptionGroup, Ob(Msg),
        Ob(Excs));
      { the traceback of the group is that of the frame }
      VmExc.AddTrace(TVmExc(Ob(Wrapped)), F, F.LastI * 2,
        C.LineAt(F.LastI));
      Match := Wrapped;
    end;
    Rest := VmCore.NoneO;
    Exit(True);
  end;
  if VmCore.IsInst(ExcValue, VmCore.exBaseExceptionGroup) then
  begin
    Pair := VmCore.CallMethod(ExcValue, 'split', [MatchType]);
    if not VmCore.IsTuple(Ob(Pair)) then
      raise VmCore.TypeErr(ExcValue.Typ.Name + '.split must return a ' +
        'tuple, not ' + Ob(Pair).Typ.Name);
    T := VmCore.TupleOf(Pair);
    if T.Count < 2 then
      raise VmCore.TypeErr(ExcValue.Typ.Name + '.split must return a ' +
        '2-tuple, got tuple of size ' + IntToStr(T.Count));
    Match := T.Item(0);
    Rest := T.Item(1);
    Exit(True);
  end;
  { no match }
  Match := VmCore.NoneO;
  Rest := ExcValue;
  Result := True;
end;

{ ---- unpacking ---- }

{ unpack_iterable of ceval.c: Arg values, and After more behind a
  starred value when After >= 0. The values are pushed so that the
  first of them is on top, as the C leaves them. }
procedure DoUnpack(F: TVmFrame; NP, Arg, After: Integer);
var
  Seq: TRef;
  It, W, L: TRef;
  Items: TRefs;
  I, N, LL: Integer;
  V: TVmObj;
begin
  Seq := PopRef(F, NP);
  V := Ob(Seq);
  try
    It := VmCore.Iter(V);
  except
    on E: EVmError do
    begin
      if VmCore.ErrIs(E, VmCore.exTypeError) and
        (V.Typ.S[VmCore.sIter] = nil) and
        (V.Typ.S[VmCore.sqItem] = nil) then
        raise VmCore.TypeErr('cannot unpack non-iterable ' +
          Copy(V.Typ.Name, 1, 200) + ' object');
      raise;
    end;
  end;
  SetLength(Items, Arg + 1);
  N := 0;
  for I := 1 to Arg do
  begin
    W := VmCore.IterNext(Ob(It));
    if W = nil then
    begin
      if After < 0 then
        raise VmCore.ValueErr('not enough values to unpack (expected ' +
          IntToStr(Arg) + ', got ' + IntToStr(I - 1) + ')')
      else
        raise VmCore.ValueErr('not enough values to unpack (expected ' +
          'at least ' + IntToStr(Arg + After) + ', got ' +
          IntToStr(I - 1) + ')');
    end;
    Items[N] := W;
    Inc(N);
  end;
  if After < 0 then
  begin
    { the iterator must be exhausted }
    W := VmCore.IterNext(Ob(It));
    if W <> nil then
      raise VmCore.ValueErr('too many values to unpack (expected ' +
        IntToStr(Arg) + ')');
    for I := N - 1 downto 0 do
      PushRef(F, NP, Items[I]);
    Exit;
  end;
  { the rest into the list of the starred value }
  L := VmCore.NewList;
  while True do
  begin
    W := VmCore.IterNext(Ob(It));
    if W = nil then
      Break;
    VmCore.ListOfRef(L).Append(Ob(W));
  end;
  LL := VmCore.ListOfRef(L).Count;
  if LL < After then
    raise VmCore.ValueErr('not enough values to unpack (expected at ' +
      'least ' + IntToStr(Arg + After) + ', got ' +
      IntToStr(Arg + LL) + ')');
  { the last After items go to their own targets, and the list keeps
    the middle }
  SetLength(Items, N + After);
  for I := 1 to After do
  begin
    Items[N + I - 1] := VmCore.ListOfRef(L).Item(LL - After + I - 1);
  end;
  VmCore.ListOfRef(L).Delete(LL - After, After);
  { push: the after values reversed, then the list, then the first
    values reversed, so that the first value is on top }
  for I := N + After - 1 downto N do
    PushRef(F, NP, Items[I]);
  PushRef(F, NP, L);
  for I := N - 1 downto 0 do
    PushRef(F, NP, Items[I]);
end;

{ ---- pattern matching ---- }

{ match_keys of ceval.c: the values of the keys, or None }
function MatchKeys(Subject, Keys: TVmObj): TRef;
var
  T: TVmTuple;
  N, I: Integer;
  Get, Seen, Dummy, V: TRef;
  Meth: Boolean;
  Key: TVmObj;
  Values: TRefs;
begin
  T := VmCore.TupleOf(Keys);
  N := T.Count;
  if N = 0 then
    Exit(VmCore.EmptyTuple);
  Meth := VmCore.GetMethod(Subject, VmCore.Intern('get'), Get);
  Seen := VmSeq.NewSet(False);
  Dummy := VmCore.Call0(VmCore.tyObject);
  SetLength(Values, N);
  for I := 0 to N - 1 do
  begin
    Key := T.Item(I);
    if VmSeq.TVmSet(Ob(Seen)).Has(Key) then
      raise VmCore.ValueErr('mapping pattern checks duplicate key (' +
        VmCore.ReprS(Key) + ')');
    VmSeq.TVmSet(Ob(Seen)).Add(Key);
    if Meth then
      V := VmCore.CallRefs(Ob(Get), [Subject, Key, Ob(Dummy)])
    else
      V := VmCore.CallRefs(Ob(Get), [Key, Ob(Dummy)]);
    if Ob(V) = Ob(Dummy) then
      Exit(VmCore.NoneO);
    Values[I] := V;
  end;
  Result := VmCore.NewTuple(Values);
end;

{ match_class_attr: the attribute, or nil when it is not there }
function MatchClassAttr(Subject, Typ, Name: TVmObj; Seen: TVmObj): TRef;
begin
  if VmSeq.TVmSet(Seen).Has(Name) then
    raise VmCore.TypeErr(TVmType(Typ).Name + '() got multiple ' +
      'sub-patterns for attribute ' + VmCore.ReprS(Name));
  VmSeq.TVmSet(Seen).Add(Name);
  Result := VmCore.TryAttr(Subject, VmCore.InternObj(
    VmCore.TVmStr(Name)));
end;

{ match_class of ceval.c: the tuple of the attributes, or nil when the
  pattern does not match; errors raise }
function MatchClass(Subject, Typ: TVmObj; NArgs: Integer;
  Kwargs: TVmObj): TRef;
var
  Seen, Attrs, MatchArgs, A: TRef;
  T, K: TVmTuple;
  I, Allowed: Integer;
  Name: TVmObj;
  MatchSelf: Boolean;
begin
  if not VmCore.IsType(Typ) then
    raise VmCore.TypeErr('called match pattern must be a class');
  if not VmCore.IsInstance(Subject, Typ) then
    Exit(nil);
  Seen := VmSeq.NewSet(False);
  Attrs := VmCore.NewList;
  MatchArgs := nil;
  MatchSelf := False;
  if NArgs > 0 then
  begin
    MatchArgs := VmCore.TryAttrS(Typ, '__match_args__');
    if MatchArgs = nil then
    begin
      MatchArgs := VmCore.EmptyTuple;
      { _Py_TPFLAGS_MATCH_SELF does not exist in this machine }
      MatchSelf := False;
    end
    else if not VmCore.IsTuple(Ob(MatchArgs)) then
      raise VmCore.TypeErr(TVmType(Typ).Name + '.__match_args__ must ' +
        'be a tuple (got ' + Ob(MatchArgs).Typ.Name + ')');
    if MatchSelf then
      Allowed := 1
    else
      Allowed := VmCore.TupleOf(MatchArgs).Count;
    if Allowed < NArgs then
      raise VmCore.TypeErr(TVmType(Typ).Name + '() accepts ' +
        IntToStr(Allowed) + ' positional sub-pattern' +
        VmCore.Plural(Allowed) + ' (' + IntToStr(NArgs) + ' given)');
    if MatchSelf then
      VmCore.ListOfRef(Attrs).Append(Subject)
    else
    begin
      T := VmCore.TupleOf(MatchArgs);
      for I := 0 to NArgs - 1 do
      begin
        Name := T.Item(I);
        if not VmCore.IsStr(Name) then
          raise VmCore.TypeErr('__match_args__ elements must be ' +
            'strings (got ' + Name.Typ.Name + ')');
        A := MatchClassAttr(Subject, Typ, Name, Ob(Seen));
        if A = nil then
          Exit(nil);
        VmCore.ListOfRef(Attrs).Append(Ob(A));
      end;
    end;
  end;
  K := VmCore.TupleOf(Kwargs);
  for I := 0 to K.Count - 1 do
  begin
    Name := K.Item(I);
    A := MatchClassAttr(Subject, Typ, Name, Ob(Seen));
    if A = nil then
      Exit(nil);
    VmCore.ListOfRef(Attrs).Append(Ob(A));
  end;
  Result := VmCore.ListOfRef(Attrs).ToTuple;
end;

{ ---- names ---- }

{ the value of a name in a mapping, or nil; a KeyError is cleared, as
  the C does with PyObject_GetItem }
function MapGet(M: TVmObj; Name: TVmObj): TRef;
begin
  if VmCore.IsDict(M) then
    Result := VmCore.DictOf(M).Get(Name)
  else
  begin
    try
      Result := VmCore.GetItem(M, Name);
    except
      on E: EVmError do
        if VmCore.ErrIs(E, VmCore.exKeyError) then
          Result := nil
        else
          raise;
    end;
  end;
end;

{ _PyDict_LoadGlobal: globals, then builtins; nil when it is nowhere }
function GlobalValue(F: TVmFrame; Name: TVmObj): TRef;
var
  G, B: TVmObj;
begin
  G := Ob(F.Globals);
  B := Ob(F.Builtins);
  if VmCore.IsDict(G) then
    Result := VmCore.DictOf(G).Get(Name)
  else
    Result := MapGet(G, Name);
  if Result <> nil then
    Exit;
  if VmCore.IsDict(B) then
    Result := VmCore.DictOf(B).Get(Name)
  else
    Result := MapGet(B, Name);
end;

{ LOAD_NAME }
procedure DoLoadName(F: TVmFrame; C: TVmCode; NP, Oparg: Integer);
var
  Name: TVmObj;
  R: TRef;
begin
  if F.Locals = nil then
    raise VmCore.SystemErr('no locals found');
  Name := C.Names[Oparg];
  R := MapGet(Ob(F.Locals), Name);
  if R = nil then
    R := GlobalValue(F, Name);
  if R = nil then
    raise NameErr(Name);
  PushRef(F, NP, R);
end;

{ LOAD_GLOBAL: the value, and NULL before it when Oparg is odd }
procedure DoLoadGlobal(F: TVmFrame; C: TVmCode; NP, Oparg: Integer);
var
  Name: TVmObj;
  R: TRef;
begin
  Name := C.Names[Oparg shr 1];
  R := GlobalValue(F, Name);
  if R = nil then
    raise NameErr(Name);
  if (Oparg and 1) <> 0 then
    PushObj(F, NP, nil);
  PushRef(F, NP, R);
end;

{ LOAD_FROM_DICT_OR_GLOBALS }
procedure DoLoadFromDictOrGlobals(F: TVmFrame; C: TVmCode; NP,
  Oparg: Integer);
var
  Name: TVmObj;
  D: TRef;
  R: TRef;
begin
  Name := C.Names[Oparg];
  D := PopRef(F, NP);
  R := MapGet(Ob(D), Name);
  if R = nil then
    R := GlobalValue(F, Name);
  if R = nil then
    raise NameErr(Name);
  PushRef(F, NP, R);
end;

{ the cell of a local, with a SystemError when it is none }
function CellAt(F: TVmFrame; I: Integer): TVmCell;
var
  O: TVmObj;
begin
  O := Ob(F.Fast[I]);
  if not (O is TVmCell) then
    raise VmCore.SystemErr('a local variable is not a cell');
  Result := TVmCell(O);
end;

{ LOAD_FROM_DICT_OR_DEREF }
procedure DoLoadFromDictOrDeref(F: TVmFrame; C: TVmCode; NP,
  Oparg: Integer);
var
  Name: TVmObj;
  D: TRef;
  R: TRef;
  Cell: TVmCell;
begin
  Name := C.LocalNames[Oparg];
  D := PopRef(F, NP);
  R := MapGet(Ob(D), Name);
  if R = nil then
  begin
    Cell := CellAt(F, Oparg);
    if Cell.V = nil then
      raise UnboundErr(C, Oparg);
    R := Cell.V;
  end;
  PushRef(F, NP, R);
end;

{ LOAD_DEREF }
procedure DoLoadDeref(F: TVmFrame; C: TVmCode; NP, Oparg: Integer);
var
  Cell: TVmCell;
begin
  Cell := CellAt(F, Oparg);
  if Cell.V = nil then
    raise UnboundErr(C, Oparg);
  PushRef(F, NP, Cell.V);
end;

{ STORE_DEREF }
procedure DoStoreDeref(F: TVmFrame; NP, Oparg: Integer);
var
  Cell: TVmCell;
  V: TRef;
begin
  Cell := CellAt(F, Oparg);
  V := PopRef(F, NP);
  Cell.V := V;
end;

{ DELETE_DEREF }
procedure DoDeleteDeref(F: TVmFrame; C: TVmCode; NP, Oparg: Integer);
var
  Cell: TVmCell;
begin
  Cell := CellAt(F, Oparg);
  if Cell.V = nil then
    raise UnboundErr(C, Oparg);
  Cell.V := nil;
end;

{ MAKE_CELL }
procedure DoMakeCell(F: TVmFrame; NP, Oparg: Integer);
var
  Cell: TVmCell;
  R: TRef;
begin
  Cell := TVmCell.Create(VmCore.tyCell);
  R := Cell;
  Cell.V := F.Fast[Oparg];
  Cell.Track;
  F.Fast[Oparg] := R;
end;

{ COPY_FREE_VARS }
procedure DoCopyFreeVars(F: TVmFrame; C: TVmCode; Oparg: Integer);
var
  Fn: TVmFunction;
  Cl: TRef;
  I, Offset: Integer;
begin
  if not (Ob(F.Func) is TVmFunction) then
    raise VmCore.SystemErr('COPY_FREE_VARS without a function');
  Fn := TVmFunction(Ob(F.Func));
  Cl := Fn.Closure;
  if Cl = nil then
    raise VmCore.SystemErr('COPY_FREE_VARS without a closure');
  Offset := C.NLocalsPlus - Oparg;
  for I := 0 to Oparg - 1 do
    F.Fast[Offset + I] := VmCore.TupleOf(Cl).Item(I);
end;

{ STORE_NAME }
procedure DoStoreName(F: TVmFrame; C: TVmCode; NP, Oparg: Integer);
var
  Name: TVmObj;
  V: TRef;
  Ns: TVmObj;
begin
  Name := C.Names[Oparg];
  Ns := Ob(F.Locals);
  if Ns = nil then
    raise VmCore.SystemErr('no locals found when storing ' +
      VmCore.ReprS(Name));
  V := PopRef(F, NP);
  { PyObject_SetItem: also the __setitem__ of a dict subclass }
  VmCore.SetItem(Ns, Name, Ob(V));
end;

{ DELETE_NAME: every error becomes the NameError, as the C does }
procedure DoDeleteName(F: TVmFrame; C: TVmCode; NP, Oparg: Integer);
var
  Name: TVmObj;
  Ns: TVmObj;
begin
  Name := C.Names[Oparg];
  Ns := Ob(F.Locals);
  if Ns = nil then
    raise VmCore.SystemErr('no locals when deleting ' +
      VmCore.ReprS(Name));
  try
    VmCore.SetItem(Ns, Name, nil);
  except
    on E: EVmError do
      raise NameErr(Name);
  end;
end;

{ STORE_GLOBAL }
procedure DoStoreGlobal(F: TVmFrame; C: TVmCode; NP, Oparg: Integer);
var
  V: TRef;
begin
  V := PopRef(F, NP);
  VmCore.DictOf(F.Globals).Put(C.Names[Oparg], Ob(V));
end;

{ DELETE_GLOBAL: a KeyError becomes the NameError }
procedure DoDeleteGlobal(F: TVmFrame; C: TVmCode; NP, Oparg: Integer);
var
  Name: TVmObj;
begin
  Name := C.Names[Oparg];
  if not VmCore.DictOf(F.Globals).Del(Name) then
    raise NameErr(Name);
end;

{ LOAD_LOCALS }
procedure DoLoadLocals(F: TVmFrame; NP: Integer);
begin
  if F.Locals = nil then
    raise VmCore.SystemErr('no locals found');
  PushRef(F, NP, F.Locals);
end;

{ LOAD_BUILD_CLASS }
procedure DoLoadBuildClass(F: TVmFrame; NP: Integer);
var
  B: TVmObj;
  R: TRef;
begin
  B := Ob(F.Builtins);
  if VmCore.IsDict(B) then
    R := VmCore.DictOf(B).GetS('__build_class__')
  else
  begin
    try
      R := VmCore.GetItem(B, VmCore.Intern('__build_class__'));
    except
      on E: EVmError do
        if VmCore.ErrIs(E, VmCore.exKeyError) then
          R := nil
        else
          raise;
    end;
  end;
  if R = nil then
    raise VmCore.ErrOf(VmCore.exNameError, '__build_class__ not found');
  PushRef(F, NP, R);
end;

{ SETUP_ANNOTATIONS }
procedure DoSetupAnnotations(F: TVmFrame; NP: Integer);
var
  Ns: TVmObj;
  Ann: TRef;
  Name: TVmObj;
begin
  Ns := Ob(F.Locals);
  if Ns = nil then
    raise VmCore.SystemErr('no locals found when setting up annotations');
  Name := VmCore.Intern('__annotations__');
  if VmCore.IsDict(Ns) then
  begin
    Ann := VmCore.DictOf(Ns).Get(Name);
    if Ann = nil then
    begin
      Ann := VmCore.NewDict;
      VmCore.DictOf(Ns).Put(Name, Ob(Ann));
    end;
  end
  else
  begin
    try
      Ann := VmCore.GetItem(Ns, Name);
    except
      on E: EVmError do
        if VmCore.ErrIs(E, VmCore.exKeyError) then
        begin
          Ann := VmCore.NewDict;
          VmCore.SetItem(Ns, Name, Ob(Ann));
        end
        else
          raise;
    end;
  end;
end;

{ ---- building objects ---- }

{ BUILD_TUPLE, BUILD_LIST, BUILD_SET, BUILD_MAP, BUILD_STRING }
procedure DoBuild(F: TVmFrame; NP, Oparg, Kind: Integer);
var
  Items: TRefs;
  I: Integer;
  R: TRef;
  S: TVmSet;
  D: TVmDict;
  Text: string;
  Piece: TVmObj;
begin
  SetLength(Items, Oparg);
  for I := Oparg - 1 downto 0 do
    Items[I] := PopRef(F, NP);
  case Kind of
    0: R := VmCore.NewTuple(Items);
    1: R := VmCore.ListOf(Items);
    2:
      begin
        R := VmSeq.NewSet(False);
        S := VmSeq.TVmSet(Ob(R));
        for I := 0 to Oparg - 1 do
          S.Add(Ob(Items[I]));
      end;
    3:
      begin
        R := VmCore.NewDict;
        D := VmCore.DictOf(R);
        I := 0;
        while I + 1 < Oparg do
        begin
          D.Put(Ob(Items[I]), Ob(Items[I + 1]));
          Inc(I, 2);
        end;
      end;
  else
    { BUILD_STRING }
    Text := '';
    for I := 0 to Oparg - 1 do
    begin
      Piece := Ob(Items[I]);
      if not VmCore.IsStr(Piece) then
        raise VmCore.TypeErr('sequence item ' + IntToStr(I) +
          ': expected str instance, ' +
          Copy(Piece.Typ.Name, 1, 80) + ' found');
      Text := Text + VmCore.SOf(Piece);
    end;
    R := VmCore.NewStr(Text);
  end;
  PushRef(F, NP, R);
end;

{ BUILD_CONST_KEY_MAP }
procedure DoBuildConstKeyMap(F: TVmFrame; NP, Oparg: Integer);
var
  Keys: TRef;
  T: TVmTuple;
  Items: TRefs;
  I: Integer;
  R: TRef;
  D: TVmDict;
begin
  Keys := PopRef(F, NP);
  if not VmCore.IsTuple(Ob(Keys)) then
    raise VmCore.SystemErr('bad BUILD_CONST_KEY_MAP keys argument');
  T := VmCore.TupleOf(Keys);
  if T.Count <> Oparg then
    raise VmCore.SystemErr('bad BUILD_CONST_KEY_MAP keys argument');
  SetLength(Items, Oparg);
  for I := Oparg - 1 downto 0 do
    Items[I] := PopRef(F, NP);
  R := VmCore.NewDict;
  D := VmCore.DictOf(R);
  for I := 0 to Oparg - 1 do
    D.Put(T.Item(I), Ob(Items[I]));
  PushRef(F, NP, R);
end;

{ BUILD_SLICE }
procedure DoBuildSlice(F: TVmFrame; NP, Oparg: Integer);
var
  Step, Stop, Start: TRef;
  R: TRef;
begin
  if Oparg = 3 then
    Step := PopRef(F, NP)
  else
    Step := nil;
  Stop := PopRef(F, NP);
  Start := PopRef(F, NP);
  R := VmSeq.NewSlice(Ob(Start), Ob(Stop), Ob(Step));
  PushRef(F, NP, R);
end;

{ LIST_APPEND, SET_ADD, MAP_ADD }
procedure DoAppend(F: TVmFrame; NP, Oparg, Kind: Integer);
var
  V: TRef;
  Container, Key: TVmObj;
begin
  case Kind of
    0, 1:
      { LIST_APPEND and SET_ADD: the container is Oparg+1 below the
        value, which is on top }
      begin
        Container := Peek(F, NP, Oparg + 1);
        V := PopRef(F, NP);
        if Kind = 0 then
        begin
          if not (Container is TVmList) then
            raise VmCore.SystemErr('LIST_APPEND on a non-list');
          TVmList(Container).Append(Ob(V));
        end
        else
        begin
          if not (Container is TVmSet) then
            raise VmCore.SystemErr('SET_ADD on a non-set');
          VmSeq.TVmSet(Container).Add(Ob(V));
        end;
      end;
  else
    { MAP_ADD: the dict is Oparg+2 below the value, the key below it }
    begin
      Container := Peek(F, NP, Oparg + 2);
      Key := Peek(F, NP, 2);
      V := PopRef(F, NP);
      if not VmCore.IsDict(Container) then
        raise VmCore.SystemErr('MAP_ADD on a non-dict');
      VmCore.DictOf(Container).Put(Key, Ob(V));
      Drop(F, NP, 1);
    end;
  end;
end;

{ LIST_EXTEND }
procedure DoListExtend(F: TVmFrame; NP, Oparg: Integer);
var
  It: TRef;
  L: TVmObj;
begin
  L := Peek(F, NP, Oparg + 1);
  It := PopRef(F, NP);
  if not (L is TVmList) then
    raise VmCore.SystemErr('LIST_EXTEND on a non-list');
  try
    VmSeq.ListExtend(TVmList(L), Ob(It));
  except
    on E: EVmError do
    begin
      if VmCore.ErrIs(E, VmCore.exTypeError) and
        (Ob(It).Typ.S[VmCore.sIter] = nil) and
        (Ob(It).Typ.S[VmCore.sqItem] = nil) then
        raise VmCore.TypeErr('Value after * must be an iterable, not ' +
          Copy(Ob(It).Typ.Name, 1, 200));
      raise;
    end;
  end;
end;

{ SET_UPDATE }
procedure DoSetUpdate(F: TVmFrame; NP, Oparg: Integer);
var
  It, W, Itble: TRef;
  S: TVmObj;
begin
  S := Peek(F, NP, Oparg + 1);
  Itble := PopRef(F, NP);
  if not (S is TVmSet) then
    raise VmCore.SystemErr('SET_UPDATE on a non-set');
  It := VmCore.Iter(Ob(Itble));
  while True do
  begin
    W := VmCore.IterNext(Ob(It));
    if W = nil then
      Break;
    VmSeq.TVmSet(S).Add(Ob(W));
  end;
end;

{ DICT_UPDATE }
procedure DoDictUpdate(F: TVmFrame; NP, Oparg: Integer);
var
  U: TRef;
  D: TVmObj;
begin
  D := Peek(F, NP, Oparg + 1);
  U := PopRef(F, NP);
  if not VmCore.IsDict(D) then
    raise VmCore.SystemErr('DICT_UPDATE on a non-dict');
  try
    VmSeq.DictUpdate(VmCore.DictOf(D), Ob(U));
  except
    on E: EVmError do
      if VmCore.ErrIs(E, VmCore.exAttributeError) then
        raise VmCore.TypeErr('''' + Copy(Ob(U).Typ.Name, 1, 200) +
          ''' object is not a mapping')
      else
        raise;
  end;
end;

{ DICT_MERGE }
procedure DoDictMerge(F: TVmFrame; NP, Oparg: Integer);
var
  U: TRef;
  D, Fn: TVmObj;
begin
  D := Peek(F, NP, Oparg + 1);
  Fn := Peek(F, NP, Oparg + 3);
  U := PopRef(F, NP);
  if not VmCore.IsDict(D) then
    raise VmCore.SystemErr('DICT_MERGE on a non-dict');
  try
    VmSeq.DictMergeCall(VmCore.DictOf(D), Ob(U), Fn);
  except
    on E: EVmError do
      if VmCore.ErrIs(E, VmCore.exAttributeError) then
        raise VmCore.TypeErr(VmCore.FuncStr(Fn) +
          ' argument after ** must be a mapping, not ' +
          Copy(Ob(U).Typ.Name, 1, 200))
      else
        raise;
  end;
end;

{ ---- calls ---- }

{ CALL: the callable and the arguments are on the stack; Kwnames holds
  the keyword names of KW_NAMES, and is cleared }
procedure DoCall(F: TVmFrame; C: TVmCode; NP, CurK: Integer;
  var Kwnames: TRef);
var
  Oparg, Base, N: Integer;
  Func: TVmObj;
  CallRef, R: TRef;
  A: TArgs;
  Method, Profiled: Boolean;
begin
  Oparg := C.Instrs[CurK].Arg;
  Base := NP + F.SP - (Oparg + 2);
  Method := F.Fast[Base] <> nil;
  if Method then
  begin
    { a method call: the unbound function and self are below the args }
    Func := Ob(F.Fast[Base]);
    CallRef := F.Fast[Base];
    N := Oparg + 1;
  end
  else
  begin
    Func := Ob(F.Fast[Base + 1]);
    CallRef := F.Fast[Base + 1];
    N := Oparg;
  end;
  if Kwnames <> nil then
  begin
    A.Kw := VmCore.TupleOf(Kwnames);
    Dec(N, A.Kw.Count);
    Kwnames := nil;
  end
  else
    A.Kw := nil;
  A.N := N;
  if N + A.NKw = 0 then
    { no argument is read through P; Base + 2 would be one past the top
      of the stack, out of the array when the stack is full, and even
      the address of it is range checked }
    A.P := nil
  else if Method then
    A.P := @F.Fast[Base + 1]
  else
    A.P := @F.Fast[Base + 2];
  { sys_profile_call_or_return: c_call, c_return and c_exception around
    a call to a C function, in the frame of the caller }
  Profiled := VmFunc.TraceActive and (VmFunc.ProfileObj <> nil) and
    (Func <> nil) and ((Func.Typ = VmCore.tyNative) or
    (Func.Typ = VmCore.tyMethodDescr));
  if Profiled then
    FireProfile(F, evCall, CallRef);
  try
    R := VmCore.Call(Func, A);
  except
    on E: EVmError do
    begin
      if Profiled then
        FireProfile(F, evCRaise, CallRef);
      raise;
    end;
  end;
  if Profiled then
    FireProfile(F, evCReturn, CallRef);
  { pop the callable and the arguments, and push the result }
  while F.SP > Base - NP do
  begin
    Dec(F.SP);
    F.Fast[NP + F.SP] := nil;
  end;
  F.Fast[NP + F.SP] := R;
  Inc(F.SP);
end;

{ CALL_FUNCTION_EX }
procedure DoCallFunctionEx(F: TVmFrame; C: TVmCode; NP, CurK: Integer);
var
  Oparg, Base, N: Integer;
  Func, CallArgs, Kw: TVmObj;
  T, R, CallRef: TRef;
  Profiled: Boolean;
begin
  Oparg := C.Instrs[CurK].Arg;
  N := 3 + (Oparg and 1);
  Base := NP + F.SP - N;
  Func := Ob(F.Fast[Base + 1]);
  CallRef := F.Fast[Base + 1];
  CallArgs := Ob(F.Fast[Base + 2]);
  Kw := nil;
  if (Oparg and 1) <> 0 then
    Kw := Ob(F.Fast[Base + 3]);
  if not VmCore.IsTuple(CallArgs) then
  begin
    { check_args_iterable }
    if (CallArgs.Typ.S[VmCore.sIter] = nil) and
      (CallArgs.Typ.S[VmCore.sqItem] = nil) then
      raise VmCore.TypeErr(VmCore.FuncStr(Func) +
        ' argument after * must be an iterable, not ' +
        Copy(CallArgs.Typ.Name, 1, 200));
    T := VmCore.ToTuple(CallArgs);
    CallArgs := Ob(T);
  end;
  Profiled := VmFunc.TraceActive and (VmFunc.ProfileObj <> nil) and
    (Func <> nil) and ((Func.Typ = VmCore.tyNative) or
    (Func.Typ = VmCore.tyMethodDescr));
  if Profiled then
    FireProfile(F, evCall, CallRef);
  try
    R := VmCore.CallEx(Func, CallArgs, Kw);
  except
    on E: EVmError do
    begin
      if Profiled then
        FireProfile(F, evCRaise, CallRef);
      raise;
    end;
  end;
  if Profiled then
    FireProfile(F, evCReturn, CallRef);
  while F.SP > Base - NP do
  begin
    Dec(F.SP);
    F.Fast[NP + F.SP] := nil;
  end;
  F.Fast[NP + F.SP] := R;
  Inc(F.SP);
end;

{ MAKE_FUNCTION }
procedure DoMakeFunction(F: TVmFrame; C: TVmCode; NP, CurK: Integer);
var
  Oparg: Integer;
  Code, Def, KwDef, Ann, Clo: TRef;
  Fn: TRef;
  Fun: TVmFunction;
begin
  Oparg := C.Instrs[CurK].Arg;
  Code := PopRef(F, NP);
  Clo := nil;
  Ann := nil;
  KwDef := nil;
  Def := nil;
  if (Oparg and $08) <> 0 then
    Clo := PopRef(F, NP);
  if (Oparg and $04) <> 0 then
    Ann := PopRef(F, NP);
  if (Oparg and $02) <> 0 then
    KwDef := PopRef(F, NP);
  if (Oparg and $01) <> 0 then
    Def := PopRef(F, NP);
  Fn := VmFunc.NewFunction(Ob(Code), VmCore.DictOf(F.Globals), nil);
  Fun := TVmFunction(Ob(Fn));
  if Clo <> nil then
    Fun.Closure := Clo;
  if Ann <> nil then
    Fun.Annotations := Ann;
  if KwDef <> nil then
    Fun.KwDefaults := KwDef;
  if Def <> nil then
    Fun.Defaults := Def;
  PushRef(F, NP, Fn);
end;

{ FORMAT_VALUE }
procedure DoFormatValue(F: TVmFrame; NP, Oparg: Integer);
var
  Value, Spec: TRef;
  R: TRef;
  Which: Integer;
begin
  Spec := nil;
  if (Oparg and FVS_MASK) = FVS_HAVE_SPEC then
    Spec := PopRef(F, NP);
  Value := PopRef(F, NP);
  Which := Oparg and FVC_MASK;
  case Which of
    FVC_NONE: ;
    FVC_STR:
      begin
        R := VmCore.Str(Ob(Value));
        Value := R;
      end;
    FVC_REPR:
      begin
        R := VmCore.Repr(Ob(Value));
        Value := R;
      end;
    FVC_ASCII:
      begin
        R := VmText.AsciiOf(Ob(Value));
        Value := R;
      end;
  else
    raise VmCore.SystemErr('unexpected conversion flag ' +
      IntToStr(Which));
  end;
  if Spec = nil then
    R := VmText.FormatValue(Ob(Value), '')
  else
  begin
    if not VmCore.IsStr(Ob(Spec)) then
      raise VmCore.SystemErr('Format specifier must be a string, not ' +
        Ob(Spec).Typ.Name);
    R := VmText.FormatValue(Ob(Value), VmCore.SOf(Ob(Spec)));
  end;
  PushRef(F, NP, R);
end;

{ ---- attributes ---- }

{ LOAD_ATTR: with an odd Oparg the method form pushes the unbound
  function (or NULL) and the object }
procedure DoLoadAttr(F: TVmFrame; C: TVmCode; NP, Oparg: Integer);
var
  Name: TVmObj;
  Owner: TRef;
  M: TRef;
begin
  Name := C.Names[Oparg shr 1];
  Owner := F.Fast[NP + F.SP - 1];
  if (Oparg and 1) <> 0 then
  begin
    if VmCore.GetMethod(Ob(Owner),
      VmCore.InternObj(VmCore.TVmStr(Name)), M) then
    begin
      { the unbound function, and the object as its first argument }
      Drop(F, NP, 1);
      PushRef(F, NP, M);
      PushRef(F, NP, Owner);
    end
    else
    begin
      Drop(F, NP, 1);
      PushObj(F, NP, nil);
      PushRef(F, NP, M);
    end;
  end
  else
  begin
    M := VmCore.GetAttr(Ob(Owner), Name);
    Drop(F, NP, 1);
    PushRef(F, NP, M);
  end;
end;

{ STORE_ATTR }
procedure DoStoreAttr(F: TVmFrame; C: TVmCode; NP, Oparg: Integer);
var
  V, Owner: TVmObj;
begin
  { the owner is on top, the value below it }
  Owner := Peek(F, NP, 1);
  V := Peek(F, NP, 2);
  VmCore.SetAttr(Owner, C.Names[Oparg], V);
  Drop(F, NP, 2);
end;

{ DELETE_ATTR }
procedure DoDeleteAttr(F: TVmFrame; C: TVmCode; NP, Oparg: Integer);
var
  Owner: TVmObj;
begin
  Owner := Peek(F, NP, 1);
  VmCore.SetAttr(Owner, C.Names[Oparg], nil);
  Drop(F, NP, 1);
end;

{ LOAD_SUPER_ATTR: global_super, class and self are on the stack }
procedure DoLoadSuperAttr(F: TVmFrame; C: TVmCode; NP, CurK: Integer);
var
  Oparg: Integer;
  Name: TVmObj;
  GSuper, Cls, SelfO: TVmObj;
  S, R: TRef;
  Args: TRefs;
begin
  Oparg := C.Instrs[CurK].Arg;
  Name := C.Names[Oparg shr 2];
  SelfO := Peek(F, NP, 1);
  Cls := Peek(F, NP, 2);
  GSuper := Peek(F, NP, 3);
  if (Oparg and 2) <> 0 then
  begin
    SetLength(Args, 2);
    Args[0] := Cls;
    Args[1] := SelfO;
    S := VmCore.CallRefs(GSuper, Args);
  end
  else
    S := VmCore.Call0(GSuper);
  Drop(F, NP, 3);
  R := VmCore.GetAttr(Ob(S), Name);
  if (Oparg and 1) <> 0 then
    PushObj(F, NP, nil);
  PushRef(F, NP, R);
end;

{ ---- import ---- }

{ import_name of ceval.c: __import__ from the builtins }
procedure DoImportName(F: TVmFrame; C: TVmCode; NP, CurK: Integer);
var
  Oparg: Integer;
  Name: TVmObj;
  Level, FromList: TRef;
  Imp: TRef;
  B: TVmObj;
  Loc: TVmObj;
  R: TRef;
begin
  Oparg := C.Instrs[CurK].Arg;
  Name := C.Names[Oparg];
  FromList := PopRef(F, NP);
  Level := PopRef(F, NP);
  B := Ob(F.Builtins);
  try
    Imp := VmCore.GetItem(B, VmCore.Intern('__import__'));
  except
    on E: EVmError do
      if VmCore.ErrIs(E, VmCore.exKeyError) then
        raise VmCore.ErrOf(VmCore.exImportError, '__import__ not found')
      else
        raise;
  end;
  if F.Locals <> nil then
    Loc := Ob(F.Locals)
  else
    Loc := VmCore.NoneO;
  R := VmCore.CallRefs(Ob(Imp), [Name, Ob(F.Globals), Loc,
    Ob(FromList), Ob(Level)]);
  PushRef(F, NP, R);
end;

{ import_from of ceval.c }
procedure DoImportFrom(F: TVmFrame; C: TVmCode; NP, CurK: Integer);
var
  Oparg: Integer;
  Name, V: TVmObj;
  X, PkgName, FullName, PkgPath, Spec: TRef;
  Msg: string;
  E: EVmError;
begin
  Oparg := C.Instrs[CurK].Arg;
  Name := C.Names[Oparg];
  V := Peek(F, NP, 1);
  X := VmCore.TryAttr(V, VmCore.InternObj(VmCore.TVmStr(Name)));
  if X <> nil then
  begin
    PushRef(F, NP, X);
    Exit;
  end;
  { fall back on sys.modules, for a circular import }
  PkgName := nil;
  try
    PkgName := VmCore.GetAttr(V, VmCore.Intern('__name__'));
  except
    on E2: EVmError do
      PkgName := nil;
  end;
  if (PkgName <> nil) and not VmCore.IsStr(Ob(PkgName)) then
    PkgName := nil;
  if PkgName <> nil then
  begin
    FullName := VmCore.NewStr(VmCore.SOf(Ob(PkgName)) + '.' +
      VmCore.SOf(Name));
    X := ModuleLoadedImpl(VmCore.SOf(Ob(FullName)));
    if X <> nil then
    begin
      PushRef(F, NP, X);
      Exit;
    end;
  end;
  { the error message }
  PkgPath := VmCore.TryAttrS(V, '__file__');
  if (PkgPath <> nil) and not VmCore.IsStr(Ob(PkgPath)) then
    PkgPath := nil;
  if PkgName = nil then
    Msg := 'cannot import name ' + VmCore.ReprS(Name) +
      ' from ''<unknown module name>'' (unknown location)'
  else if PkgPath = nil then
    Msg := 'cannot import name ' + VmCore.ReprS(Name) + ' from ' +
      VmCore.ReprS(Ob(PkgName)) + ' (unknown location)'
  else
  begin
    Spec := VmCore.TryAttrS(V, '__spec__');
    if (Spec <> nil) and (Ob(Spec) <> VmCore.NoneO) then
      X := VmCore.TryAttrS(Ob(Spec), '_initializing')
    else
      X := nil;
    if (X <> nil) and VmCore.Truth(Ob(X)) then
      Msg := 'cannot import name ' + VmCore.ReprS(Name) +
        ' from partially initialized module ' +
        VmCore.ReprS(Ob(PkgName)) +
        ' (most likely due to a circular import) (' +
        VmCore.SOf(Ob(PkgPath)) + ')'
    else
      Msg := 'cannot import name ' + VmCore.ReprS(Name) + ' from ' +
        VmCore.ReprS(Ob(PkgName)) + ' (' + VmCore.SOf(Ob(PkgPath)) +
        ')';
  end;
  E := VmCore.ErrOf(VmCore.exImportError, Msg);
  with E.Exc do
  begin
    if Length(Extra) >= 4 then
    begin
      Extra[1] := PkgName;
      Extra[2] := PkgPath;
      Extra[3] := Name;
    end;
  end;
  raise E;
end;

{ ---- intrinsics ---- }

{ an attribute of the sys module, as _PySys_GetRequiredAttr }
function SysAttr(const Name: string): TRef;
var
  M: TRef;
begin
  M := VmCore.DictOf(Modules).GetS('sys');
  if M = nil then
    raise VmCore.RuntimeErr('no sys module');
  Result := VmCore.InstDict(Ob(M)).GetS(Name);
  if Result = nil then
    raise VmCore.RuntimeErr('lost sys.' + Name);
end;

{ import_all_from of intrinsics.c }
procedure ImportAllFrom(Locals, V: TVmObj);
var
  All, Dict, Name, Value, ModName: TRef;
  Refs: TRefs;
  I, Pos: Integer;
  Skip: Boolean;
  S: string;
  D2: TVmDict;
  K, Val2: TVmObj;
begin
  All := VmCore.TryAttrS(V, '__all__');
  Skip := False;
  if All = nil then
  begin
    Dict := VmCore.TryAttrS(V, '__dict__');
    if Dict = nil then
      raise VmCore.ErrOf(VmCore.exImportError,
        'from-import-* object has no __dict__ and no __all__');
    All := VmCore.NewList;
    if VmCore.IsDict(Ob(Dict)) then
    begin
      D2 := VmCore.DictOf(Dict);
      Pos := 0;
      while D2.Next(Pos, K, Val2) do
        VmCore.ListOfRef(All).Append(K);
    end;
    Skip := True;
  end;
  Refs := VmCore.ToRefs(Ob(All));
  for I := 0 to High(Refs) do
  begin
    Name := Refs[I];
    if not VmCore.IsStr(Ob(Name)) then
    begin
      ModName := VmCore.GetAttr(V, VmCore.Intern('__name__'));
      if not VmCore.IsStr(Ob(ModName)) then
        raise VmCore.TypeErr('module __name__ must be a string, not ' +
          Copy(Ob(ModName).Typ.Name, 1, 100));
      if Skip then
        S := 'Key'
      else
        S := 'Item';
      raise VmCore.TypeErr(S + ' in ' + VmCore.SOf(Ob(ModName)) + '.' +
        BoolToStr(Skip, '__dict__', '__all__') + ' must be str, not ' +
        Copy(Ob(Name).Typ.Name, 1, 100));
    end;
    if Skip and (VmCore.SOf(Ob(Name)) <> '') and
      (VmCore.SOf(Ob(Name))[1] = '_') then
      Continue;
    Value := VmCore.GetAttr(V, Ob(Name));
    if VmCore.IsDict(Locals) then
      VmCore.DictOf(Locals).Put(Ob(Name), Ob(Value))
    else
      VmCore.SetItem(Locals, Ob(Name), Ob(Value));
  end;
end;

{ INTRINSIC_IMPORT_STAR }
procedure DoImportStar(F: TVmFrame; NP: Integer);
var
  From: TRef;
  Locals: TRef;
begin
  From := PopRef(F, NP);
  Locals := F.GetLocals;
  if Locals = nil then
    raise VmCore.SystemErr('no locals found during ''import *''');
  try
    ImportAllFrom(Ob(Locals), Ob(From));
  finally
    VmFunc.FrameLocalsToFast(F, False);
  end;
  PushObj(F, NP, VmCore.NoneO);
end;

{ INTRINSIC_STOPITERATION_ERROR: the error that a generator raises when
  it lets a StopIteration through }
function StopIterationError(F: TVmFrame; Exc: TVmObj): TRef;
var
  C: TVmCode;
  Flags: Integer;
  Msg: string;
  M, E: TRef;
begin
  C := TVmCode(Ob(F.Code));
  Flags := C.Code.Flags;
  Msg := '';
  if GivenMatches(Exc, VmCore.exStopIteration) then
  begin
    Msg := 'generator raised StopIteration';
    if (Flags and PyCodes.CO_ASYNC_GENERATOR) <> 0 then
      Msg := 'async generator raised StopIteration'
    else if (Flags and PyCodes.CO_COROUTINE) <> 0 then
      Msg := 'coroutine raised StopIteration';
  end
  else if ((Flags and PyCodes.CO_ASYNC_GENERATOR) <> 0) and
    GivenMatches(Exc, VmCore.exStopAsyncIteration) then
    Msg := 'async generator raised StopAsyncIteration';
  if Msg = '' then
    Exit(Exc);
  M := VmCore.NewStr(Msg);
  E := VmCore.Call1(VmCore.exRuntimeError, Ob(M));
  with TVmExc(Ob(E)) do
  begin
    Cause := Exc;
    SuppressContext := True;
    Context := Exc;
  end;
  Result := E;
end;

{ INTRINSIC_PRINT: sys.displayhook of the value }
function PrintExpr(Value: TVmObj): TRef;
var
  Hook: TRef;
begin
  Hook := SysAttr('displayhook');
  Result := VmCore.Call1(Ob(Hook), Value);
end;

{ the intrinsics that need the TypeVar type of Objects/typevarobject.c;
  they call the hook TypeParamIntrinsic when it is set }
function TypeParamErr: EVmError;
begin
  Result := VmCore.ErrOf(VmCore.exNotImplementedError,
    'type parameters are not supported');
end;

{ CALL_INTRINSIC_1 }
procedure DoIntrinsic1(F: TVmFrame; NP, Oparg: Integer);
var
  V: TRef;
  R: TRef;
begin
  V := PopRef(F, NP);
  case Oparg of
    INTRINSIC_PRINT:
      R := PrintExpr(Ob(V));
    INTRINSIC_IMPORT_STAR:
      begin
        PushRef(F, NP, V);
        DoImportStar(F, NP);
        Exit;
      end;
    INTRINSIC_STOPITERATION_ERROR:
      R := StopIterationError(F, Ob(V));
    INTRINSIC_ASYNC_GEN_WRAP:
      R := VmFunc.NewWrapped(Ob(V));
    INTRINSIC_UNARY_POSITIVE:
      R := VmCore.Unary(Ob(V), VmCore.nbPos);
    INTRINSIC_LIST_TO_TUPLE:
      R := VmCore.ToTuple(Ob(V));
    INTRINSIC_TYPEVAR, INTRINSIC_PARAMSPEC, INTRINSIC_TYPEVARTUPLE,
    INTRINSIC_SUBSCRIPT_GENERIC, INTRINSIC_TYPEALIAS:
      if Assigned(TypeParamIntrinsic) then
        R := TypeParamIntrinsic(Oparg, Ob(V), nil)
      else
        raise TypeParamErr;
  else
    raise VmCore.SystemErr('invalid intrinsic function');
  end;
  PushRef(F, NP, R);
end;

{ CALL_INTRINSIC_2: value2 is below value1 }
procedure DoIntrinsic2(F: TVmFrame; NP, Oparg: Integer);
var
  V1, V2: TRef;
  R: TRef;
  Fun: TVmFunction;
begin
  V1 := PopRef(F, NP);
  V2 := PopRef(F, NP);
  case Oparg of
    INTRINSIC_PREP_RERAISE_STAR:
      R := VmExc.PrepReraiseStar(Ob(V2), Ob(V1));
    INTRINSIC_SET_FUNCTION_TYPE_PARAMS:
      begin
        if not (Ob(V2) is TVmFunction) then
          raise VmCore.SystemErr('SET_FUNCTION_TYPE_PARAMS on a ' +
            'non-function');
        Fun := TVmFunction(Ob(V2));
        Fun.TypeParams := V1;
        R := V2;
      end;
    INTRINSIC_TYPEVAR_WITH_BOUND, INTRINSIC_TYPEVAR_WITH_CONSTRAINTS:
      if Assigned(TypeParamIntrinsic) then
        R := TypeParamIntrinsic(Oparg, Ob(V2), Ob(V1))
      else
        raise TypeParamErr;
  else
    raise VmCore.SystemErr('invalid intrinsic function');
  end;
  PushRef(F, NP, R);
end;

{ ---- async ---- }

{ GET_AITER }
procedure DoGetAIter(F: TVmFrame; NP: Integer);
var
  Obj: TRef;
  Getter: CodePointer;
  It: TRef;
begin
  Obj := PopRef(F, NP);
  Getter := Ob(Obj).Typ.S[VmCore.sAIter];
  if Getter = nil then
    raise VmCore.TypeErr('''async for'' requires an object with ' +
      '__aiter__ method, got ' + Copy(Ob(Obj).Typ.Name, 1, 100));
  It := TUnaryFn(Getter)(Ob(Obj));
  if Ob(It).Typ.S[VmCore.sANext] = nil then
    raise VmCore.TypeErr('''async for'' received an object from ' +
      '__aiter__ that does not implement __anext__: ' +
      Copy(Ob(It).Typ.Name, 1, 100));
  PushRef(F, NP, It);
end;

{ GET_ANEXT: the iterator stays, the awaitable is pushed }
procedure DoGetANext(F: TVmFrame; NP: Integer);
var
  AIter: TVmObj;
  Getter: CodePointer;
  Next, Aw: TRef;
  E2: EVmError;
begin
  AIter := Peek(F, NP, 1);
  if AIter.Typ = VmFunc.tyAsyncGen then
  begin
    Aw := TUnaryFn(AIter.Typ.S[VmCore.sANext])(AIter);
  end
  else
  begin
    Getter := AIter.Typ.S[VmCore.sANext];
    if Getter = nil then
      raise VmCore.TypeErr('''async for'' requires an iterator with ' +
        '__anext__ method, got ' + Copy(AIter.Typ.Name, 1, 100));
    Next := TUnaryFn(Getter)(AIter);
    try
      Aw := VmFunc.AwaitIter(Ob(Next));
    except
      on E: EVmError do
      begin
        { _PyErr_FormatFromCause }
        E2 := VmCore.ErrOf(VmCore.exTypeError,
          '''async for'' received an invalid object from __anext__: ' +
          Copy(Ob(Next).Typ.Name, 1, 100));
        E2.Exc.Cause := Ob(E.Val);
        E2.Exc.SuppressContext := True;
        raise E2;
      end;
    end;
  end;
  PushRef(F, NP, Aw);
end;

{ GET_AWAITABLE }
procedure DoGetAwaitable(F: TVmFrame; NP, Oparg: Integer);
var
  It: TRef;
  O: TVmObj;
  Yf: TRef;
begin
  O := Peek(F, NP, 1);
  try
    It := VmFunc.AwaitIter(O);
  except
    on E2: EVmError do
    begin
      { format_awaitable_error replaces the error only when the type
        has no __await__ }
      if VmCore.ErrIs(E2, VmCore.exTypeError) and
        (O.Typ.S[VmCore.sAwait] = nil) then
      begin
        if Oparg = 1 then
          raise VmCore.TypeErr('''async with'' received an object from ' +
            '__aenter__ that does not implement __await__: ' +
            Copy(O.Typ.Name, 1, 100))
        else if Oparg = 2 then
          raise VmCore.TypeErr('''async with'' received an object from ' +
            '__aexit__ that does not implement __await__: ' +
            Copy(O.Typ.Name, 1, 100));
      end;
      raise;
    end;
  end;
  if (Ob(It) is TVmGen) and (TVmGen(Ob(It)).Kind = VmFunc.gkCoroutine)
    then
  begin
    Yf := VmFunc.GenYieldFrom(TVmGen(Ob(It)));
    if Yf <> nil then
      raise VmCore.RuntimeErr('coroutine is being awaited already');
  end;
  Drop(F, NP, 1);
  PushRef(F, NP, It);
end;

{ SEND: True when the iterator ended and the loop jumps to NewK }
function DoSend(F: TVmFrame; C: TVmCode; NP, CurK: Integer;
  out NewK: Integer): Boolean;
var
  Oparg: Integer;
  Receiver, V: TVmObj;
  R: TRef;
  Ended: Boolean;
  Val: TVmObj;
  E: EVmError;
begin
  Oparg := C.Instrs[CurK].Arg;
  Receiver := Peek(F, NP, 2);
  V := Peek(F, NP, 1);
  Ended := False;
  Val := VmCore.NoneO;
  R := nil;
  if (V = VmCore.NoneO) and VmCore.IsIterator(Receiver) then
  begin
    try
      R := VmCore.IterNext(Receiver);
      Ended := R = nil;
      if Ended then
        Val := Ob(VmCore.StopValue);
    except
      on E2: EVmError do
        if VmCore.ErrIs(E2, VmCore.exStopIteration) then
        begin
          Ended := True;
          E := E2;
          if Length(E.Exc.Extra) >= 1 then
            Val := Ob(E.Exc.Extra[0])
          else
            Val := VmCore.NoneO;
        end
        else
          raise;
    end;
  end
  else
  begin
    try
      R := VmCore.CallMethod(Receiver, 'send', [V]);
    except
      on E2: EVmError do
        if VmCore.ErrIs(E2, VmCore.exStopIteration) then
        begin
          Ended := True;
          E := E2;
          if Length(E.Exc.Extra) >= 1 then
            Val := Ob(E.Exc.Extra[0])
          else
            Val := VmCore.NoneO;
        end
        else
          raise;
    end;
  end;
  Drop(F, NP, 1);
  if Ended then
  begin
    if Val = nil then
      Val := VmCore.NoneO;
    PushObj(F, NP, Val);
    NewK := FindInstr(C, C.Instrs[CurK].Next + Oparg);
    Result := True;
  end
  else
  begin
    PushRef(F, NP, R);
    Result := False;
  end;
end;

{ END_ASYNC_FOR }
procedure DoEndAsyncFor(F: TVmFrame; NP: Integer);
var
  Exc: TRef;
begin
  Exc := PopRef(F, NP);
  Drop(F, NP, 1);
  if not GivenMatches(Ob(Exc), VmCore.exStopAsyncIteration) then
    raise ReraiseErr(Ob(Exc));
end;

{ CLEANUP_THROW }
procedure DoCleanupThrow(F: TVmFrame; NP: Integer);
var
  Exc: TRef;
  Val: TVmObj;
begin
  Exc := PopRef(F, NP);
  Drop(F, NP, 2);
  if GivenMatches(Ob(Exc), VmCore.exStopIteration) then
  begin
    if Length(TVmExc(Ob(Exc)).Extra) >= 1 then
      Val := Ob(TVmExc(Ob(Exc)).Extra[0])
    else
      Val := nil;
    if Val = nil then
      Val := VmCore.NoneO;
    PushObj(F, NP, VmCore.NoneO);
    PushObj(F, NP, Val);
  end
  else
    raise ReraiseErr(Ob(Exc));
end;

{ ---- with ---- }

{ BEFORE_WITH and BEFORE_ASYNC_WITH }
procedure DoBeforeWith(F: TVmFrame; NP: Integer; Async: Boolean);
var
  Mgr: TRef;
  Enter, Exit, Res: TRef;
  N1, N2: string;
  Kind: string;
begin
  if Async then
  begin
    N1 := '__aenter__';
    N2 := '__aexit__';
    Kind := 'asynchronous context manager';
  end
  else
  begin
    N1 := '__enter__';
    N2 := '__exit__';
    Kind := 'context manager';
  end;
  Mgr := PopRef(F, NP);
  Enter := VmCore.LookupSpecial(Ob(Mgr), N1);
  if Enter = nil then
    raise VmCore.TypeErr('''' + Copy(Ob(Mgr).Typ.Name, 1, 200) +
      ''' object does not support the ' + Kind + ' protocol');
  Exit := VmCore.LookupSpecial(Ob(Mgr), N2);
  if Exit = nil then
    raise VmCore.TypeErr('''' + Copy(Ob(Mgr).Typ.Name, 1, 200) +
      ''' object does not support the ' + Kind + ' protocol ' +
      '(missed ' + N2 + ' method)');
  Res := VmCore.Call0(Ob(Enter));
  PushRef(F, NP, Exit);
  PushRef(F, NP, Res);
end;

{ WITH_EXCEPT_START: exit, lasti, prev and the exception are on the
  stack; the result of exit is pushed }
procedure DoWithExceptStart(F: TVmFrame; NP: Integer);
var
  ExitFunc, Val: TVmObj;
  Tb: TRef;
  R: TRef;
  Args: TRefs;
begin
  Val := Peek(F, NP, 1);
  ExitFunc := Peek(F, NP, 4);
  if (Val = nil) or not (Val is TVmExc) then
    raise VmCore.SystemErr('WITH_EXCEPT_START without an exception');
  if TVmExc(Val).Trace <> nil then
    Tb := TVmExc(Val).Trace
  else
    Tb := VmCore.NoneO;
  SetLength(Args, 3);
  Args[0] := Val.Typ;
  Args[1] := Val;
  Args[2] := Ob(Tb);
  R := VmCore.CallRefs(ExitFunc, Args);
  PushRef(F, NP, R);
end;

{ ---- the exception state of the frame ---- }

{ PUSH_EXC_INFO }
procedure DoPushExcInfo(F: TVmFrame; NP: Integer);
var
  NewExc: TRef;
  Prev: TVmObj;
begin
  NewExc := PopRef(F, NP);
  Prev := Ob(CurExc);
  if Prev = nil then
    Prev := VmCore.NoneO;
  PushObj(F, NP, Prev);
  PushRef(F, NP, NewExc);
  CurExc := NewExc;
  SetLength(F.ExcStack, Length(F.ExcStack) + 1);
  F.ExcStack[High(F.ExcStack)] := NewExc;
end;

{ POP_EXCEPT }
procedure DoPopExcept(F: TVmFrame; NP: Integer);
var
  Prev: TRef;
begin
  Prev := PopRef(F, NP);
  CurExc := Prev;
  if Length(F.ExcStack) > 0 then
    SetLength(F.ExcStack, Length(F.ExcStack) - 1);
end;

{ CHECK_EXC_MATCH: the exception stays, the bool is pushed }
procedure DoCheckExcMatch(F: TVmFrame; NP: Integer);
var
  Right, R: TRef;
  Left: TVmObj;
  B: Boolean;
begin
  Right := PopRef(F, NP);
  Left := Peek(F, NP, 1);
  CheckExceptTypeValid(Ob(Right));
  B := GivenMatches(Left, Ob(Right));
  R := VmCore.NewBool(B);
  PushRef(F, NP, R);
end;

{ CHECK_EG_MATCH: rest and match are pushed }
procedure DoCheckEgMatch(F: TVmFrame; C: TVmCode; NP, CurK: Integer);
var
  ExcRef, MatchType: TRef;
  Match, Rest: TRef;
begin
  { both inputs are popped into references, so that they stay alive
    while the match runs, as the C holds them until DECREF_INPUTS }
  MatchType := PopRef(F, NP);
  ExcRef := PopRef(F, NP);
  CheckExceptStarTypeValid(Ob(MatchType));
  ExceptionGroupMatch(F, C, NP, Ob(ExcRef), Ob(MatchType), Match, Rest);
  PushRef(F, NP, Rest);
  PushRef(F, NP, Match);
  if Ob(Match) <> VmCore.NoneO then
    CurExc := Match;
end;

{ ---- the operations of BINARY_OP ---- }

{ the slot of a BINARY_OP argument below the inplace ones }
function BinarySlot(Arg: Integer): VmCore.TSlot;
begin
  case Arg of
    NB_ADD: Result := VmCore.nbAdd;
    NB_AND: Result := VmCore.nbAnd;
    NB_FLOOR_DIVIDE: Result := VmCore.nbFloorDiv;
    NB_LSHIFT: Result := VmCore.nbLsh;
    NB_MATRIX_MULTIPLY: Result := VmCore.nbMatMul;
    NB_MULTIPLY: Result := VmCore.nbMul;
    NB_REMAINDER: Result := VmCore.nbMod;
    NB_OR: Result := VmCore.nbOr;
    NB_RSHIFT: Result := VmCore.nbRsh;
    NB_SUBTRACT: Result := VmCore.nbSub;
    NB_TRUE_DIVIDE: Result := VmCore.nbTrueDiv;
    NB_XOR: Result := VmCore.nbXor;
  else
    raise VmCore.SystemErr('bad BINARY_OP argument ' + IntToStr(Arg));
  end;
end;

{ _PyNumber_InPlacePowerNoMod: the __ipow__ of A as a ternary slot, and
  then the power dance, as ternary_iop falls back to ternary_op }
function InplacePower(A, B: TVmObj): TRef;
var
  F: CodePointer;
begin
  F := A.Typ.S[VmCore.niPow];
  if F <> nil then
  begin
    Result := VmCore.TTernaryFn(F)(A, B, VmCore.NoneO);
    if Ob(Result) <> VmCore.NotImplO then
      Exit;
  end;
  Result := VmCore.Power(A, B, nil);
end;

{ binary_ops of ceval.c }
function BinaryOpOf(L, Rg: TVmObj; Arg: Integer): TRef;
begin
  if Arg = NB_POWER then
    Exit(VmCore.Power(L, Rg, nil));
  if Arg = NB_INPLACE_POWER then
    Exit(InplacePower(L, Rg));
  if Arg >= NB_INPLACE_ADD then
    Exit(VmCore.InPlace(L, Rg, BinarySlot(Arg - NB_INPLACE_ADD)));
  Result := VmCore.Binary(L, Rg, BinarySlot(Arg));
end;

{ the small-int fast path of BINARY_OP: True when R holds the result }
function FastBinaryOp(L, Rg: TVmObj; Arg: Integer; out R: TRef): Boolean;
var
  X, Y: Int64;
begin
  Result := False;
  if (L.Typ <> VmCore.tyInt) or (Rg.Typ <> VmCore.tyInt) then
    Exit;
  if TVmInt(L).IsBig or TVmInt(Rg).IsBig then
    Exit;
  X := TVmInt(L).V;
  Y := TVmInt(Rg).V;
  case Arg of
    NB_ADD:
      if ((Y > 0) and (X <= High(Int64) - Y)) or
        ((Y < 0) and (X >= Low(Int64) - Y)) or (Y = 0) then
      begin
        R := VmCore.NewInt(X + Y);
        Result := True;
      end;
    NB_SUBTRACT:
      if ((Y < 0) and (X <= High(Int64) + Y)) or
        ((Y > 0) and (X >= Y - High(Int64) - 1)) or (Y = 0) then
      begin
        R := VmCore.NewInt(X - Y);
        Result := True;
      end;
  end;
end;

{ the small-int fast path of COMPARE_OP: True when R holds the result }
function FastCompare(L, Rg: TVmObj; O: Integer; out R: TRef): Boolean;
var
  X, Y: Int64;
  B: Boolean;
begin
  Result := False;
  if (L.Typ <> VmCore.tyInt) or (Rg.Typ <> VmCore.tyInt) then
    Exit;
  if TVmInt(L).IsBig or TVmInt(Rg).IsBig then
    Exit;
  X := TVmInt(L).V;
  Y := TVmInt(Rg).V;
  case O of
    VmCore.opLt: B := X < Y;
    VmCore.opLe: B := X <= Y;
    VmCore.opEq: B := X = Y;
    VmCore.opNe: B := X <> Y;
    VmCore.opGt: B := X > Y;
    VmCore.opGe: B := X >= Y;
  else
    Exit;
  end;
  R := VmCore.NewBool(B);
  Result := True;
end;

{ ---- the interpreter loop ---- }

{ _PyEval_EvalFrameDefault without the specialized instructions: runs the
  frame from IP. Throw is the exception that a throw into a generator
  raises at the suspended instruction. The result is the return value, or
  the yielded value when the frame suspends itself. }
function EvalFrameImpl(F: TVmFrame; Throw: EVmError): TRef;
var
  C: TVmCode;
  NP, K, CurK, Op, Arg, NewK: Integer;
  CurLine, PrevLine, PrevOp, LastOp, LastLine: Integer;
  Prev: TVmFrame;
  Kwnames, R, T1: TRef;
  L, Rg: TVmObj;
  Fin, B: Boolean;
  E4: EVmError;
begin
  VmCore.EnterPyCall;
  Prev := CurFrame;
  F.Back := Prev;
  CurFrame := F;
  try
    C := TVmCode(Ob(F.Code));
    NP := C.NLocalsPlus;
    Kwnames := nil;
    K := FindInstr(C, F.IP);
    if Throw <> nil then
    begin
      { a throw into a generator: the error label at the instruction
        where the frame was suspended }
      CurK := FindInstr(C, F.LastI);
      if VmFunc.TraceActive then
      begin
        FireProfile(F, evPyThrow, nil);
        FireTrace(F, evPyThrow, nil);
        FireException(F, Throw);
      end;
      if not HandleError(F, C, NP, CurK, Throw, NewK) then
      begin
        if VmFunc.TraceActive then
          FireUnwind(F);
        raise Throw;
      end;
      K := NewK;
    end;
    LastOp := -1;
    LastLine := -1;
    while True do
    begin
      CurK := K;
      F.LastI := C.Instrs[CurK].Own;
      Op := C.Instrs[CurK].Op;
      Arg := C.Instrs[CurK].Arg;
      K := CurK + 1;
      Fin := False;
      try
        if VmFunc.TraceActive then
        begin
          { the line and the opcode of the instruction before this one,
            kept in locals, so that the untraced loop pays only this
            one check }
          PrevLine := LastLine;
          PrevOp := LastOp;
          LastOp := Op;
          CurLine := C.LineAt(F.LastI);
          LastLine := CurLine;
          { the line event of _Py_call_instrumentation_line: only the
            first instruction of a line run is instrumented; the event
            fires when the line changes, and after a resume even when
            the line stays the same }
          if F.TraceLines and C.LineStart[CurK] and
            ((CurLine <> PrevLine) or (PrevOp = opRESUME)) then
            FireTrace(F, evLine, nil);
          { a trace function may have jumped with f_lineno; the jump
            target is its own predecessor, as frame->prev_instr is in
            ceval.c, and the opcode event of this slot does not fire }
          if F.LastI <> C.Instrs[CurK].Own then
          begin
            K := FindInstr(C, F.IP);
            LastLine := C.LineAt(F.LastI);
            LastOp := C.Instrs[K].Op;
            Continue;
          end;
          { the opcode event; the slots before the first resume and
            the resume and end_for slots are never instrumented }
          if VmFunc.OpcodeEvents and F.TraceOpcodes and
            (CurK >= C.FirstTraceable) and (Op <> opRESUME) and
            (Op <> opEND_FOR) then
            FireTrace(F, evInstruction, nil);
        end;
        case Op of
          opNOP:
            { nothing };
          opRESUME:
            if VmFunc.TraceActive then
            begin
              { the profile tool has the lower id, so it fires first }
              if Arg = 0 then
              begin
                FireProfile(F, evPyStart, nil);
                FireTrace(F, evPyStart, nil);
              end
              else
              begin
                FireProfile(F, evPyResume, nil);
                FireTrace(F, evPyResume, nil);
              end;
              { a trace function may have jumped with f_lineno; the
                target is its own predecessor }
              if F.LastI <> C.Instrs[CurK].Own then
              begin
                K := FindInstr(C, F.IP);
                LastLine := C.LineAt(F.LastI);
                LastOp := C.Instrs[K].Op;
              end;
            end;
          opCACHE, opEXTENDED_ARG, opRESERVED, opINTERPRETER_EXIT:
            raise VmCore.SystemErr('a pseudo instruction in the code');
          opPOP_TOP:
            Drop(F, NP, 1);
          opPUSH_NULL:
            PushObj(F, NP, nil);
          opEND_FOR:
            Drop(F, NP, 2);
          opEND_SEND:
            begin
              { (receiver, value -- value) }
              F.Fast[NP + F.SP - 2] := F.Fast[NP + F.SP - 1];
              F.Fast[NP + F.SP - 1] := nil;
              Dec(F.SP);
            end;
          opUNARY_NEGATIVE:
            begin
              L := Peek(F, NP, 1);
              R := VmCore.Unary(L, VmCore.nbNeg);
              Drop(F, NP, 1);
              PushRef(F, NP, R);
            end;
          opUNARY_NOT:
            begin
              L := Peek(F, NP, 1);
              R := VmCore.NewBool(not VmCore.Truth(L));
              Drop(F, NP, 1);
              PushRef(F, NP, R);
            end;
          opUNARY_INVERT:
            begin
              L := Peek(F, NP, 1);
              R := VmCore.Unary(L, VmCore.nbInvert);
              Drop(F, NP, 1);
              PushRef(F, NP, R);
            end;
          opBINARY_OP:
            begin
              L := Peek(F, NP, 2);
              Rg := Peek(F, NP, 1);
              if not FastBinaryOp(L, Rg, Arg, R) then
                R := BinaryOpOf(L, Rg, Arg);
              Drop(F, NP, 2);
              PushRef(F, NP, R);
            end;
          opBINARY_SUBSCR:
            begin
              L := Peek(F, NP, 2);
              Rg := Peek(F, NP, 1);
              R := VmCore.GetItem(L, Rg);
              Drop(F, NP, 2);
              PushRef(F, NP, R);
            end;
          opBINARY_SLICE:
            begin
              L := Peek(F, NP, 3);
              T1 := VmSeq.NewSlice(Peek(F, NP, 2), Peek(F, NP, 1), nil);
              R := VmCore.GetItem(L, Ob(T1));
              Drop(F, NP, 3);
              PushRef(F, NP, R);
            end;
          opSTORE_SLICE:
            begin
              T1 := VmSeq.NewSlice(Peek(F, NP, 2), Peek(F, NP, 1), nil);
              VmCore.SetItem(Peek(F, NP, 3), Ob(T1), Peek(F, NP, 4));
              Drop(F, NP, 4);
            end;
          opSTORE_SUBSCR:
            begin
              VmCore.SetItem(Peek(F, NP, 2), Peek(F, NP, 1),
                Peek(F, NP, 3));
              Drop(F, NP, 3);
            end;
          opDELETE_SUBSCR:
            begin
              VmCore.SetItem(Peek(F, NP, 2), Peek(F, NP, 1), nil);
              Drop(F, NP, 2);
            end;
          opGET_LEN:
            begin
              R := VmCore.NewInt(VmCore.LenOf(Peek(F, NP, 1)));
              PushRef(F, NP, R);
            end;
          opMATCH_MAPPING:
            begin
              L := Peek(F, NP, 1);
              R := VmCore.NewBool(VmCore.tfMapping in L.Typ.Flags);
              PushRef(F, NP, R);
            end;
          opMATCH_SEQUENCE:
            begin
              L := Peek(F, NP, 1);
              R := VmCore.NewBool(VmCore.tfSequence in L.Typ.Flags);
              PushRef(F, NP, R);
            end;
          opMATCH_KEYS:
            begin
              R := MatchKeys(Peek(F, NP, 2), Peek(F, NP, 1));
              PushRef(F, NP, R);
            end;
          opMATCH_CLASS:
            begin
              R := MatchClass(Peek(F, NP, 3), Peek(F, NP, 2), Arg,
                Peek(F, NP, 1));
              Drop(F, NP, 3);
              if R = nil then
                PushObj(F, NP, VmCore.NoneO)
              else
                PushRef(F, NP, R);
            end;
          opPUSH_EXC_INFO:
            DoPushExcInfo(F, NP);
          opPOP_EXCEPT:
            DoPopExcept(F, NP);
          opCHECK_EXC_MATCH:
            DoCheckExcMatch(F, NP);
          opCHECK_EG_MATCH:
            DoCheckEgMatch(F, C, NP, CurK);
          opWITH_EXCEPT_START:
            DoWithExceptStart(F, NP);
          opRERAISE:
            DoReraise(F, C, NP, Arg);
          opRAISE_VARARGS:
            DoRaise(F, NP, Arg);
          opGET_AITER:
            DoGetAIter(F, NP);
          opGET_ANEXT:
            DoGetANext(F, NP);
          opGET_AWAITABLE:
            DoGetAwaitable(F, NP, Arg);
          opBEFORE_ASYNC_WITH:
            DoBeforeWith(F, NP, True);
          opBEFORE_WITH:
            DoBeforeWith(F, NP, False);
          opEND_ASYNC_FOR:
            DoEndAsyncFor(F, NP);
          opCLEANUP_THROW:
            DoCleanupThrow(F, NP);
          opSEND:
            if DoSend(F, C, NP, CurK, NewK) then
              K := NewK;
          opYIELD_VALUE:
            begin
              R := F.Fast[NP + F.SP - 1];
              F.Fast[NP + F.SP - 1] := nil;
              Dec(F.SP);
              if VmFunc.TraceActive then
              begin
                FireProfile(F, evPyYield, R);
                FireTrace(F, evPyYield, R);
              end;
              F.IP := C.Instrs[CurK].Next;
              F.State := VmFunc.fsSuspended;
              Result := R;
              Fin := True;
            end;
          opRETURN_VALUE:
            begin
              R := F.Fast[NP + F.SP - 1];
              F.Fast[NP + F.SP - 1] := nil;
              Dec(F.SP);
              if VmFunc.TraceActive then
              begin
                FireProfile(F, evPyReturn, R);
                FireTrace(F, evPyReturn, R);
              end;
              F.IP := C.Instrs[CurK].Next;
              Result := R;
              Fin := True;
            end;
          opRETURN_CONST:
            begin
              R := C.Consts[Arg];
              if VmFunc.TraceActive then
              begin
                FireProfile(F, evPyReturn, R);
                FireTrace(F, evPyReturn, R);
              end;
              F.IP := C.Instrs[CurK].Next;
              Result := R;
              Fin := True;
            end;
          opRETURN_GENERATOR:
            begin
              Result := VmFunc.NewGen(F);
              { NewGen assumes the RETURN_GENERATOR at unit 0; the
                resume point is behind this instruction, which
                COPY_FREE_VARS and MAKE_CELL can precede }
              F.LastI := C.Instrs[CurK].Own;
              F.IP := C.Instrs[CurK].Next;
              Fin := True;
            end;
          opLOAD_ASSERTION_ERROR:
            PushObj(F, NP, VmCore.exAssertionError);
          opLOAD_BUILD_CLASS:
            DoLoadBuildClass(F, NP);
          opLOAD_LOCALS:
            DoLoadLocals(F, NP);
          opSETUP_ANNOTATIONS:
            DoSetupAnnotations(F, NP);
          opLOAD_NAME:
            DoLoadName(F, C, NP, Arg);
          opSTORE_NAME:
            DoStoreName(F, C, NP, Arg);
          opDELETE_NAME:
            DoDeleteName(F, C, NP, Arg);
          opLOAD_GLOBAL:
            DoLoadGlobal(F, C, NP, Arg);
          opSTORE_GLOBAL:
            DoStoreGlobal(F, C, NP, Arg);
          opDELETE_GLOBAL:
            DoDeleteGlobal(F, C, NP, Arg);
          opLOAD_FAST, opLOAD_FAST_CHECK, opLOAD_CLOSURE:
            begin
              R := F.Fast[Arg];
              if R = nil then
                raise UnboundLocalErr(C, Arg);
              PushRef(F, NP, R);
            end;
          opLOAD_FAST_AND_CLEAR:
            begin
              R := F.Fast[Arg];
              F.Fast[Arg] := nil;
              PushRef(F, NP, R);
            end;
          opSTORE_FAST:
            F.Fast[Arg] := PopRef(F, NP);
          opDELETE_FAST:
            begin
              if F.Fast[Arg] = nil then
                raise UnboundLocalErr(C, Arg);
              F.Fast[Arg] := nil;
            end;
          opLOAD_DEREF:
            DoLoadDeref(F, C, NP, Arg);
          opSTORE_DEREF:
            DoStoreDeref(F, NP, Arg);
          opDELETE_DEREF:
            DoDeleteDeref(F, C, NP, Arg);
          opLOAD_FROM_DICT_OR_DEREF:
            DoLoadFromDictOrDeref(F, C, NP, Arg);
          opLOAD_FROM_DICT_OR_GLOBALS:
            DoLoadFromDictOrGlobals(F, C, NP, Arg);
          opMAKE_CELL:
            DoMakeCell(F, NP, Arg);
          opCOPY_FREE_VARS:
            DoCopyFreeVars(F, C, Arg);
          opLOAD_CONST:
            PushRef(F, NP, C.Consts[Arg]);
          opLOAD_ATTR:
            DoLoadAttr(F, C, NP, Arg);
          opSTORE_ATTR:
            DoStoreAttr(F, C, NP, Arg);
          opDELETE_ATTR:
            DoDeleteAttr(F, C, NP, Arg);
          opLOAD_SUPER_ATTR:
            DoLoadSuperAttr(F, C, NP, CurK);
          opIMPORT_NAME:
            DoImportName(F, C, NP, CurK);
          opIMPORT_FROM:
            DoImportFrom(F, C, NP, CurK);
          opUNPACK_SEQUENCE:
            DoUnpack(F, NP, Arg, -1);
          opUNPACK_EX:
            DoUnpack(F, NP, Arg and $FF, Arg shr 8);
          opBUILD_TUPLE:
            DoBuild(F, NP, Arg, 0);
          opBUILD_LIST:
            DoBuild(F, NP, Arg, 1);
          opBUILD_SET:
            DoBuild(F, NP, Arg, 2);
          opBUILD_MAP:
            DoBuild(F, NP, Arg * 2, 3);
          opBUILD_STRING:
            DoBuild(F, NP, Arg, 4);
          opBUILD_CONST_KEY_MAP:
            DoBuildConstKeyMap(F, NP, Arg);
          opBUILD_SLICE:
            DoBuildSlice(F, NP, Arg);
          opLIST_APPEND:
            DoAppend(F, NP, Arg, 0);
          opSET_ADD:
            DoAppend(F, NP, Arg, 1);
          opMAP_ADD:
            DoAppend(F, NP, Arg, 2);
          opLIST_EXTEND:
            DoListExtend(F, NP, Arg);
          opSET_UPDATE:
            DoSetUpdate(F, NP, Arg);
          opDICT_UPDATE:
            DoDictUpdate(F, NP, Arg);
          opDICT_MERGE:
            DoDictMerge(F, NP, Arg);
          opCALL:
            DoCall(F, C, NP, CurK, Kwnames);
          opCALL_FUNCTION_EX:
            DoCallFunctionEx(F, C, NP, CurK);
          opKW_NAMES:
            Kwnames := C.Consts[Arg];
          opCALL_INTRINSIC_1:
            DoIntrinsic1(F, NP, Arg);
          opCALL_INTRINSIC_2:
            DoIntrinsic2(F, NP, Arg);
          opMAKE_FUNCTION:
            DoMakeFunction(F, C, NP, CurK);
          opFORMAT_VALUE:
            DoFormatValue(F, NP, Arg);
          opCOMPARE_OP:
            begin
              L := Peek(F, NP, 2);
              Rg := Peek(F, NP, 1);
              if not FastCompare(L, Rg, Arg shr 4, R) then
                R := VmCore.RichCompare(L, Rg, Arg shr 4);
              Drop(F, NP, 2);
              PushRef(F, NP, R);
            end;
          opIS_OP:
            begin
              L := Peek(F, NP, 2);
              Rg := Peek(F, NP, 1);
              R := VmCore.NewBool((L = Rg) xor (Arg <> 0));
              Drop(F, NP, 2);
              PushRef(F, NP, R);
            end;
          opCONTAINS_OP:
            begin
              L := Peek(F, NP, 2);
              Rg := Peek(F, NP, 1);
              R := VmCore.NewBool(VmCore.Contains(Rg, L) xor (Arg <> 0));
              Drop(F, NP, 2);
              PushRef(F, NP, R);
            end;
          opJUMP_FORWARD:
            K := FindInstr(C, C.Instrs[CurK].Next + Arg);
          opJUMP_BACKWARD, opJUMP_BACKWARD_NO_INTERRUPT:
            begin
              K := FindInstr(C, C.Instrs[CurK].Next - Arg);
              { sys_trace_jump_func: a backward edge to the same line
                reports a line event, which the target instruction
                would not report itself }
              if VmFunc.TraceActive and F.TraceLines then
              begin
                CurLine := C.LineAt(C.Instrs[CurK].Own);
                if (CurLine >= 0) and
                  (CurLine = C.LineAt(C.Instrs[K].Own)) then
                  FireTrace(F, evJump, nil);
              end;
            end;
          opPOP_JUMP_IF_FALSE:
            begin
              L := Peek(F, NP, 1);
              { the truth is taken before the drop, which can free L }
              B := (L = VmCore.FalseO) or ((L <> VmCore.TrueO) and
                not VmCore.Truth(L));
              Drop(F, NP, 1);
              if B then
                K := FindInstr(C, C.Instrs[CurK].Next + Arg);
            end;
          opPOP_JUMP_IF_TRUE:
            begin
              L := Peek(F, NP, 1);
              B := (L = VmCore.TrueO) or ((L <> VmCore.FalseO) and
                VmCore.Truth(L));
              Drop(F, NP, 1);
              if B then
                K := FindInstr(C, C.Instrs[CurK].Next + Arg);
            end;
          opPOP_JUMP_IF_NONE:
            begin
              L := Peek(F, NP, 1);
              B := L = VmCore.NoneO;
              Drop(F, NP, 1);
              if B then
                K := FindInstr(C, C.Instrs[CurK].Next + Arg);
            end;
          opPOP_JUMP_IF_NOT_NONE:
            begin
              L := Peek(F, NP, 1);
              B := L <> VmCore.NoneO;
              Drop(F, NP, 1);
              if B then
                K := FindInstr(C, C.Instrs[CurK].Next + Arg);
            end;
          opFOR_ITER:
            begin
              L := Peek(F, NP, 1);
              try
                R := VmCore.IterNext(L);
              except
                on E1: EVmError do
                  if VmCore.ErrIs(E1, VmCore.exStopIteration) then
                    R := nil
                  else
                    raise;
              end;
              if R = nil then
              begin
                { the iterator ended: drop it and jump over END_FOR }
                Drop(F, NP, 1);
                K := FindInstr(C, C.Instrs[CurK].Next + Arg + 1);
              end
              else
                PushRef(F, NP, R);
            end;
          opGET_ITER:
            begin
              L := Peek(F, NP, 1);
              R := VmCore.Iter(L);
              F.Fast[NP + F.SP - 1] := R;
            end;
          opGET_YIELD_FROM_ITER:
            begin
              L := Peek(F, NP, 1);
              if L.Typ = VmFunc.tyCoroutine then
              begin
                if (C.Code.Flags and (PyCodes.CO_COROUTINE or
                  PyCodes.CO_ITERABLE_COROUTINE)) = 0 then
                  raise VmCore.TypeErr('cannot ''yield from'' a coroutine ' +
                    'object in a non-coroutine generator');
                { the coroutine itself stays }
              end
              else
              begin
                R := VmCore.Iter(L);
                F.Fast[NP + F.SP - 1] := R;
              end;
            end;
          opCOPY:
            PushRef(F, NP, F.Fast[NP + F.SP - Arg]);
          opSWAP:
            begin
              T1 := F.Fast[NP + F.SP - 1];
              F.Fast[NP + F.SP - 1] := F.Fast[NP + F.SP - Arg];
              F.Fast[NP + F.SP - Arg] := T1;
            end;
        else
          { the instrumented and pseudo instructions }
          raise VmCore.SystemErr('unknown opcode ' + IntToStr(Op));
        end;
      except
        on E2: EVmError do
        begin
          Kwnames := nil;
          if VmFunc.TraceActive then
            FireException(F, E2);
          if not HandleError(F, C, NP, CurK, E2, NewK) then
          begin
            if VmFunc.TraceActive then
              FireUnwind(F);
            raise;
          end;
          K := NewK;
        end;
        on E3: EAccessViolation do
          raise;
        on E3: Exception do
        begin
          Kwnames := nil;
          E4 := VmExc.FromPascal(E3);
          if VmFunc.TraceActive then
            FireException(F, E4);
          if not HandleError(F, C, NP, CurK, E4, NewK) then
          begin
            if VmFunc.TraceActive then
              FireUnwind(F);
            raise E4;
          end;
          K := NewK;
        end;
      end;
      if Fin then
        Break;
    end;
  finally
    CurFrame := Prev;
    F.Back := nil;
    VmCore.LeavePyCall;
  end;
end;

{ ---- the builtins ---- }

{ update_bases of bltinmodule.c: the bases with __mro_entries__ applied.
  Orig is the tuple of all the bases; the result is Orig itself when
  nothing changed. }
function UpdateBases(Orig: TVmTuple; const A: TArgs; First: Integer): TRef;
var
  I, J, N: Integer;
  Base: TVmObj;
  Meth, NewBase, Lst: TRef;
  List: TVmList;
begin
  N := A.N - First;
  Result := Orig;
  Lst := nil;
  List := nil;
  for I := 0 to N - 1 do
  begin
    Base := A.Arg(First + I);
    if VmCore.IsType(Base) then
    begin
      if List <> nil then
        List.Append(Base);
      Continue;
    end;
    Meth := VmCore.TryAttrS(Base, '__mro_entries__');
    if Meth = nil then
    begin
      if List <> nil then
        List.Append(Base);
      Continue;
    end;
    NewBase := VmCore.Call1(Ob(Meth), Ob(Orig));
    if not VmCore.IsTuple(Ob(NewBase)) then
      raise VmCore.TypeErr('__mro_entries__ must return a tuple');
    if List = nil then
    begin
      { the first replacement: copy the bases before it }
      Lst := VmCore.NewList;
      List := VmCore.ListOfRef(Lst);
      for J := 0 to I - 1 do
        List.Append(A.Arg(First + J));
    end;
    with VmCore.TupleOf(Ob(NewBase)) do
      for J := 0 to Count - 1 do
        List.Append(Item(J));
  end;
  if List <> nil then
    Result := List.ToTuple;
end;

{ __build_class__ of bltinmodule.c }
function BuildClassImpl(S: TVmObj; const A: TArgs): TRef;
var
  Func, Name, Orig, Bases, Meta, Mkw, Ns, Prep, Cell, Cls: TRef;
  T1: TRef;
  Fun: TVmFunction;
  Fr: TVmFrame;
  Frame: TRef;
  B, KwT: TVmTuple;
  I, N: Integer;
  IsClass: Boolean;
  Winner: TVmType;
  Args: TRefs;
  Empty: TArgs;
  CellCls: TVmObj;
  S1: string;
begin
  if A.N < 2 then
    raise VmCore.TypeErr('__build_class__: not enough arguments');
  Func := A.Arg(0);
  if not (Ob(Func) is TVmFunction) then
    raise VmCore.TypeErr('__build_class__: func must be a function');
  Name := A.Arg(1);
  if not VmCore.IsStr(Ob(Name)) then
    raise VmCore.TypeErr('__build_class__: name is not a string');
  N := A.N - 2;
  SetLength(Args, N);
  for I := 0 to N - 1 do
    Args[I] := A.Arg(I + 2);
  Orig := VmCore.NewTuple(Args);
  Bases := UpdateBases(VmCore.TupleOf(Ob(Orig)), A, 2);
  B := VmCore.TupleOf(Ob(Bases));
  { the keyword arguments, and the metaclass among them }
  Mkw := nil;
  Meta := nil;
  IsClass := False;
  if A.Kw <> nil then
  begin
    Mkw := VmCore.NewDict;
    KwT := A.Kw;
    for I := 0 to KwT.Count - 1 do
      VmCore.DictOf(Mkw).Put(KwT.Item(I), A.Arg(A.N + I));
    Meta := VmCore.DictOf(Mkw).GetS('metaclass');
    if Meta <> nil then
    begin
      VmCore.DictOf(Mkw).DelS('metaclass');
      IsClass := VmCore.IsType(Ob(Meta));
    end;
  end;
  if Meta = nil then
  begin
    if B.Count = 0 then
      Meta := VmCore.tyType
    else
      Meta := B.Item(0).Typ;
    IsClass := True;
  end;
  if IsClass then
  begin
    { a more derived metaclass, or a conflict }
    Winner := VmCore.CalcMeta(TVmType(Ob(Meta)), B);
    if Winner <> TVmType(Ob(Meta)) then
      Meta := Winner;
  end;
  { __prepare__ makes the namespace }
  Prep := VmCore.TryAttrS(Ob(Meta), '__prepare__');
  if Prep = nil then
    Ns := VmCore.NewDict
  else
  begin
    SetLength(Args, 2);
    Args[0] := Name;
    Args[1] := Bases;
    T1 := VmCore.NewTuple(Args);
    Ns := VmCore.CallEx(Ob(Prep), Ob(T1), Ob(Mkw));
  end;
  if not VmCore.IsDict(Ob(Ns)) and
    (Ob(Ns).Typ.S[VmCore.mpSub] = nil) then
  begin
    if IsClass then
      S1 := Copy(TVmType(Ob(Meta)).Name, 1, 200)
    else
      S1 := '<metaclass>';
    raise VmCore.TypeErr(S1 + '.__prepare__() must return a mapping, ' +
      'not ' + Copy(Ob(Ns).Typ.Name, 1, 200));
  end;
  { run the body with the namespace as its locals }
  Fun := TVmFunction(Ob(Func));
  Empty.P := nil;
  Empty.N := 0;
  Empty.Kw := nil;
  Frame := VmFunc.MakeFrame(Fun, Empty);
  Fr := TVmFrame(Ob(Frame));
  Fr.Locals := Ns;
  Fr.State := VmFunc.fsRunning;
  try
    Cell := EvalFrameImpl(Fr, nil);
  finally
    if Fr.State = VmFunc.fsRunning then
      Fr.State := VmFunc.fsDone;
  end;
  if Ob(Bases) <> Ob(Orig) then
    VmCore.SetItem(Ob(Ns), VmCore.Intern('__orig_bases__'), Ob(Orig));
  { the metaclass makes the class }
  SetLength(Args, 3);
  Args[0] := Name;
  Args[1] := Bases;
  Args[2] := Ns;
  T1 := VmCore.NewTuple(Args);
  Cls := VmCore.CallEx(Ob(Meta), Ob(T1), Ob(Mkw));
  { the __classcell__ check }
  if VmCore.IsType(Ob(Cls)) and (Ob(Cell) is TVmCell) then
  begin
    CellCls := Ob(TVmCell(Ob(Cell)).V);
    if CellCls <> Ob(Cls) then
    begin
      if CellCls = nil then
        raise VmCore.RuntimeErr('__class__ not set defining ' +
          Copy(VmCore.ReprS(Ob(Name)), 1, 200) + ' as ' +
          Copy(VmCore.ReprS(Ob(Cls)), 1, 200) +
          '. Was __classcell__ propagated to type.__new__?')
      else
        raise VmCore.TypeErr('__class__ set to ' +
          Copy(VmCore.ReprS(CellCls), 1, 200) + ' defining ' +
          Copy(VmCore.ReprS(Ob(Name)), 1, 200) + ' as ' +
          Copy(VmCore.ReprS(Ob(Cls)), 1, 200));
    end;
  end;
  Result := Cls;
end;

{ one write of print: to the write method of the file, or to the Pascal
  standard output when there is no sys module with a stdout }
procedure PrintWrite(FileO: TVmObj; Std: Boolean; const S: string);
var
  T, W: TRef;
begin
  if Std then
    System.Write(StdOut, S)
  else
  begin
    T := VmCore.NewStr(S);
    W := VmCore.CallMethod(FileO, 'write', [Ob(T)]);
    if W <> nil then
      W := nil;
  end;
end;

{ print of bltinmodule.c }
function PrintImpl(S: TVmObj; const A: TArgs): TRef;
var
  I, J: Integer;
  Sep, EndO, FileO, FlushO: TVmObj;
  SepS, EndS, K: string;
  W: TRef;
  Std: Boolean;
begin
  Sep := nil;
  EndO := nil;
  FileO := nil;
  FlushO := nil;
  for J := 0 to A.NKw - 1 do
  begin
    K := VmCore.SOf(A.Kw.Item(J));
    if K = 'sep' then
      Sep := A.Arg(A.N + J)
    else if K = 'end' then
      EndO := A.Arg(A.N + J)
    else if K = 'file' then
      FileO := A.Arg(A.N + J)
    else if K = 'flush' then
      FlushO := A.Arg(A.N + J)
    else
      raise VmCore.TypeErr('''' + Copy(K, 1, 200) +
        ''' is an invalid keyword argument for print()');
  end;
  if (Sep <> nil) and (Sep <> VmCore.NoneO) and not VmCore.IsStr(Sep) then
    raise VmCore.TypeErr('sep must be None or a string, not ' +
      Copy(Sep.Typ.Name, 1, 200));
  if (EndO <> nil) and (EndO <> VmCore.NoneO) and
    not VmCore.IsStr(EndO) then
    raise VmCore.TypeErr('end must be None or a string, not ' +
      Copy(EndO.Typ.Name, 1, 200));
  if (Sep = nil) or (Sep = VmCore.NoneO) then
    SepS := ' '
  else
    SepS := VmCore.SOf(Sep);
  if (EndO = nil) or (EndO = VmCore.NoneO) then
    EndS := #10
  else
    EndS := VmCore.SOf(EndO);
  { the file: sys.stdout, or the Pascal standard output }
  Std := False;
  if (FileO = nil) or (FileO = VmCore.NoneO) then
  begin
    W := VmCore.DictOf(Modules).GetS('sys');
    if W <> nil then
      FileO := VmCore.InstDict(Ob(W)).GetS('stdout');
    if (FileO = nil) or (FileO = VmCore.NoneO) then
      Std := True;
  end;
  for I := 0 to A.N - 1 do
  begin
    if I > 0 then
      PrintWrite(FileO, Std, SepS);
    PrintWrite(FileO, Std, VmCore.StrS(A.Arg(I)));
  end;
  PrintWrite(FileO, Std, EndS);
  if (FlushO <> nil) and VmCore.Truth(FlushO) and not Std then
  begin
    W := VmCore.CallMethod(FileO, 'flush', []);
    if W <> nil then
      W := nil;
  end;
  Result := VmCore.None;
end;

{ len of bltinmodule.c; the argument checks are those of mkOne }
function LenImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(VmCore.LenOf(A.Arg(0)));
end;

{ the builtins of the interpreter, for VmFunc.InterpBuiltins }
function BuiltinsImpl: TRef;
begin
  Result := Builtins;
end;

{ ---- the arguments of the builtins ---- }

{ _PyArg_CheckPositional of getargs.c: the count by position only, without
  the keyword check that VmCore.CheckPos does }
procedure CheckPosOnly(const Fn: string; const A: TArgs; Min, Max: Integer);
begin
  if A.N < Min then
  begin
    if Min = Max then
      raise VmCore.TypeErr(Format('%s expected %d argument%s, got %d',
        [Fn, Min, VmCore.Plural(Min), A.N]));
    raise VmCore.TypeErr(Format('%s expected at least %d argument%s, got %d',
      [Fn, Min, VmCore.Plural(Min), A.N]));
  end;
  if A.N > Max then
  begin
    if Min = Max then
      raise VmCore.TypeErr(Format('%s expected %d argument%s, got %d',
        [Fn, Max, VmCore.Plural(Max), A.N]));
    raise VmCore.TypeErr(Format('%s expected at most %d argument%s, got %d',
      [Fn, Max, VmCore.Plural(Max), A.N]));
  end;
end;

{ _PyArg_UnpackKeywords of getargs.c. Names are the parameters, the first
  PosOnly of them positional-only; MinPos to MaxPos may come by position;
  of the parameters from MaxPos on, MinKw are required by name. The result
  has one element per name, nil for one that was not given. }
function UnpackKw(const Fn: string; const A: TArgs;
  const Names: array of string; PosOnly, MinPos, MaxPos, MinKw: Integer):
  TObjs;
var
  I, J, MaxArgs, ReqLimit, MinPosOnly, Left: Integer;
  K: string;
  Found: Boolean;
begin
  MaxArgs := Length(Names);
  if MinKw > 0 then
    ReqLimit := MaxPos + MinKw
  else
    ReqLimit := MinPos;
  MinPosOnly := PosOnly;
  if MinPos < MinPosOnly then
    MinPosOnly := MinPos;
  Result := nil;
  SetLength(Result, MaxArgs);
  for I := 0 to MaxArgs - 1 do
    Result[I] := nil;
  Left := A.NKw;
  { the fast path of the C }
  if (Left = 0) and (MinKw = 0) and (A.N >= MinPos) and (A.N <= MaxPos) then
  begin
    for I := 0 to A.N - 1 do
      Result[I] := A.Arg(I);
    Exit;
  end;
  if A.N + Left > MaxArgs then
    raise VmCore.TypeErr(Format('%s() takes at most %d %sargument%s ' +
      '(%d given)', [Fn, MaxArgs, BoolToStr(A.N = 0, 'keyword ', ''),
      VmCore.Plural(MaxArgs), A.N + Left]));
  if A.N > MaxPos then
  begin
    if MaxPos = 0 then
      raise VmCore.TypeErr(Fn + '() takes no positional arguments');
    raise VmCore.TypeErr(Format('%s() takes %s %d positional argument%s ' +
      '(%d given)', [Fn, BoolToStr(MinPos < MaxPos, 'at most', 'exactly'),
      MaxPos, VmCore.Plural(MaxPos), A.N]));
  end;
  if A.N < MinPosOnly then
    raise VmCore.TypeErr(Format('%s() takes %s %d positional argument%s ' +
      '(%d given)', [Fn, BoolToStr(MinPosOnly < MaxPos, 'at least',
      'exactly'), MinPosOnly, VmCore.Plural(MinPosOnly), A.N]));
  for I := 0 to A.N - 1 do
    Result[I] := A.Arg(I);
  for I := Max(A.N, PosOnly) to MaxArgs - 1 do
  begin
    Found := False;
    if Left > 0 then
      for J := 0 to A.NKw - 1 do
        if VmCore.SOf(A.Kw.Item(J)) = Names[I] then
        begin
          Result[I] := A.Arg(A.N + J);
          Found := True;
          Dec(Left);
          Break;
        end;
    if not Found and ((I < MinPos) or ((MaxPos <= I) and (I < ReqLimit))) then
      raise VmCore.TypeErr(Format('%s() missing required argument ''%s'' ' +
        '(pos %d)', [Fn, Names[I], I + 1]));
    if (Left = 0) and (I >= ReqLimit) then
      Break;
  end;
  if Left > 0 then
  begin
    { no argument given by name and by position }
    for I := PosOnly to A.N - 1 do
      for J := 0 to A.NKw - 1 do
        if VmCore.SOf(A.Kw.Item(J)) = Names[I] then
          raise VmCore.TypeErr(Format('argument for %s() given by name ' +
            '(''%s'') and position (%d)', [Fn, Names[I], I + 1]));
    { an unexpected keyword }
    for J := 0 to A.NKw - 1 do
    begin
      K := VmCore.SOf(A.Kw.Item(J));
      Found := False;
      for I := 0 to MaxArgs - 1 do
        if Names[I] = K then
        begin
          Found := True;
          Break;
        end;
      if not Found then
        raise VmCore.TypeErr('''' + K + ''' is an invalid keyword argument ' +
          'for ' + Fn + '()');
    end;
    raise VmCore.TypeErr('invalid keyword argument for ' + Fn + '()');
  end;
end;

{ _PyLong_AsInt of longobject.c: an int that fits in a C int }
function AsCInt(O: TVmObj): Integer;
var
  R: TRef;
  IntO: TVmInt;
  Val: Int64;
begin
  R := VmCore.Index(O);
  IntO := TVmInt(Ob(R));
  if IntO.IsBig then
    raise VmCore.OverflowErr('Python int too large to convert to C int');
  Val := IntO.V;
  if (Val < Low(Integer)) or (Val > High(Integer)) then
    raise VmCore.OverflowErr('Python int too large to convert to C int');
  Result := Val;
end;

{ _Py_SourceAsString of pythonrun.c: the source text of a str, bytes,
  bytearray or buffer object; Fn and What make the error message. }
function SourceText(Source: TVmObj; const Fn, What: string): string;
var
  B: TBufInfo;
begin
  if VmCore.IsStr(Source) then
    Result := VmCore.SOf(Source)
  else if Source is TVmBytes then
    Result := string(TVmBytes(Source).S)
  else if VmCore.GetBuffer(Source, B) then
  begin
    SetLength(Result, B.Len);
    if B.Len > 0 then
      Move(B.P^, Result[1], B.Len);
  end
  else
    raise VmCore.TypeErr(Fn + '() arg 1 must be a ' + What + ' object');
  if Pos(#0, Result) > 0 then
    raise VmCore.ErrOf(VmCore.exSyntaxError,
      'source code string cannot contain null bytes');
end;

{ PyEval_GetGlobals: the globals of the running frame, or nil }
function FrameGlobals: TRef;
begin
  if CurFrame = nil then
    Result := nil
  else
    Result := CurFrame.Globals;
end;

{ _PyEval_GetFrameLocals: the locals of the running frame, or nil }
function FrameLocals: TRef;
begin
  if CurFrame = nil then
    Result := nil
  else
    Result := CurFrame.GetLocals;
end;

{ Py_IS_FINITE }
function IsFinite(X: Double): Boolean;
begin
  Result := not (IsNan(X) or IsInfinite(X));
end;

{ ---- the builtins of bltinmodule.c ---- }

{ abs }
function AbsImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Unary(A.Arg(0), VmCore.nbAbs);
end;

{ all }
function AllImpl(S: TVmObj; const A: TArgs): TRef;
var
  It, Item: TRef;
begin
  It := VmCore.Iter(A.Arg(0));
  while True do
  begin
    Item := VmCore.IterNext(Ob(It));
    if Item = nil then
      Break;
    if not VmCore.Truth(Ob(Item)) then
      Exit(VmCore.NewBool(False));
  end;
  Result := VmCore.NewBool(True);
end;

{ any }
function AnyImpl(S: TVmObj; const A: TArgs): TRef;
var
  It, Item: TRef;
begin
  It := VmCore.Iter(A.Arg(0));
  while True do
  begin
    Item := VmCore.IterNext(Ob(It));
    if Item = nil then
      Break;
    if VmCore.Truth(Ob(Item)) then
      Exit(VmCore.NewBool(True));
  end;
  Result := VmCore.NewBool(False);
end;

{ ascii }
function AsciiImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmText.AsciiOf(A.Arg(0));
end;

{ PyNumber_ToBase of abstract.c: bin, hex and oct. The digits are those
  of _PyLong_Format, which the format part of VmText writes with the
  alternate form. }
function ToBaseImpl(O: TVmObj; const Spec: string): TRef;
var
  Idx: TRef;
begin
  Idx := VmCore.Index(O);
  Result := VmCore.NewStr(VmText.FormatIntSpec(Ob(Idx), Spec));
end;

{ bin }
function BinImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ToBaseImpl(A.Arg(0), '#b');
end;

{ callable }
function CallableImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(VmCore.Callable(A.Arg(0)));
end;

{ PyUnicode_FromOrdinal }
function OrdinalStr(I: Integer): TRef;
var
  Cps: TIntArray;
begin
  if (I < 0) or (I > $10FFFF) then
    raise VmCore.ValueErr('chr() arg not in range(0x110000)');
  SetLength(Cps, 1);
  Cps[0] := I;
  Result := VmCore.NewStr(PyStr.FromCodePoints(Cps));
end;

{ chr }
function ChrImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := OrdinalStr(AsCInt(A.Arg(0)));
end;

{ delattr }
function DelAttrImpl(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.SetAttr(A.Arg(0), A.Arg(1), nil);
  Result := VmCore.None;
end;

{ PyMapping_Keys of abstract.c: the keys of a mapping as a list }
function MappingKeys(O: TVmObj): TRef;
var
  D: TVmDict;
  L: TVmList;
  Pos: Integer;
  K, V: TVmObj;
  R, It, N: TRef;
begin
  if O.Typ = VmCore.tyDict then
  begin
    { PyDict_Keys }
    D := VmCore.DictOf(O);
    Result := VmCore.NewList;
    L := VmCore.ListOfRef(Result);
    Pos := 0;
    while D.Next(Pos, K, V) do
      L.Append(K);
    Exit;
  end;
  { method_output_as_list: the result of keys(), as a list }
  R := VmCore.CallMethod(O, 'keys', []);
  if Ob(R).Typ = VmCore.tyList then
    Exit(R);
  try
    It := VmCore.Iter(Ob(R));
  except
    on E: EVmError do
    begin
      if not VmCore.ErrIs(E, VmCore.exTypeError) then
        raise;
      raise VmCore.TypeErr(Copy(O.Typ.Name, 1, 200) +
        '.keys() returned a non-iterable (type ' +
        Copy(Ob(R).Typ.Name, 1, 200) + ')');
    end;
  end;
  { PySequence_List }
  Result := VmCore.NewList;
  L := VmCore.ListOfRef(Result);
  VmCore.StopValue := nil;
  while True do
  begin
    N := VmCore.IterNext(Ob(It));
    if N = nil then
      Break;
    L.Append(Ob(N));
  end;
end;

{ dir }
function DirImpl(S: TVmObj; const A: TArgs): TRef;
var
  L, K: TRef;
begin
  if A.N = 1 then
    Exit(VmTypes.Dir(A.Arg(0)));
  { _dir_locals of object.c: the keys of the locals, sorted }
  L := FrameLocals;
  if L = nil then
    Exit(nil);
  K := MappingKeys(Ob(L));
  if not VmCore.IsList(Ob(K)) then
    raise VmCore.TypeErr('dir(): expected keys() of locals to be a list, ' +
      'not ''' + Copy(Ob(K).Typ.Name, 1, 200) + '''');
  VmTypes.SortList(VmCore.ListOfRef(K));
  Result := K;
end;

{ divmod }
function DivmodImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Binary(A.Arg(0), A.Arg(1), VmCore.nbDivmod);
end;

{ _PyArg_BadArgument of getargs.c }
procedure BadArg(const Fn, Display, Expected: string; O: TVmObj);
var
  T: string;
begin
  if O = VmCore.NoneO then
    T := 'None'
  else
    T := O.Typ.Name;
  raise VmCore.TypeErr(Format('%s() %s must be %s, not %s',
    [Fn, Display, Expected, T]));
end;

{ format }
function FormatImpl(S: TVmObj; const A: TArgs): TRef;
var
  Spec: string;
begin
  Spec := '';
  if A.N > 1 then
  begin
    if not VmCore.IsStr(A.Arg(1)) then
      BadArg('format', 'argument 2', 'str', A.Arg(1));
    Spec := VmCore.SOf(A.Arg(1));
  end;
  Result := VmText.FormatValue(A.Arg(0), Spec);
end;

{ getattr }
function GetAttrImpl(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
begin
  if A.N > 2 then
  begin
    R := VmCore.TryAttr(A.Arg(0), VmCore.AttrName(A.Arg(1)));
    if R = nil then
      Exit(A.Arg(2));
    Exit(R);
  end;
  Result := VmCore.GetAttr(A.Arg(0), A.Arg(1));
end;

{ globals }
function GlobalsImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := FrameGlobals;
end;

{ hasattr }
function HasAttrImpl(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
begin
  R := VmCore.TryAttr(A.Arg(0), VmCore.AttrName(A.Arg(1)));
  Result := VmCore.NewBool(R <> nil);
end;

{ hash }
function HashImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(VmCore.HashOf(A.Arg(0)));
end;

{ hex }
function HexImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ToBaseImpl(A.Arg(0), '#x');
end;

{ id: PyLong_FromVoidPtr of the object }
function IdImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(Int64(PtrUInt(A.Arg(0))));
end;

{ isinstance }
function IsInstanceImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(VmCore.IsInstance(A.Arg(0), A.Arg(1)));
end;

{ issubclass }
function IsSubclassImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(VmCore.IsSubclass(A.Arg(0), A.Arg(1)));
end;

{ iter }
function IterImpl(S: TVmObj; const A: TArgs): TRef;
begin
  if A.N = 1 then
    Exit(VmCore.Iter(A.Arg(0)));
  if not VmCore.Callable(A.Arg(0)) then
    raise VmCore.TypeErr('iter(v, w): v must be callable');
  Result := VmSeq.NewCallIter(A.Arg(0), A.Arg(1));
end;

{ PyObject_GetAIter of abstract.c }
function GetAIter(O: TVmObj): TRef;
var
  Getter: CodePointer;
  It: TRef;
begin
  Getter := O.Typ.S[VmCore.sAIter];
  if Getter = nil then
    raise VmCore.TypeErr('''' + Copy(O.Typ.Name, 1, 200) +
      ''' object is not an async iterable');
  It := TUnaryFn(Getter)(O);
  if Ob(It).Typ.S[VmCore.sANext] = nil then
    raise VmCore.TypeErr('aiter() returned not an async iterator of type ''' +
      Copy(Ob(It).Typ.Name, 1, 100) + '''');
  Result := It;
end;

{ aiter }
function AIterImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := GetAIter(A.Arg(0));
end;

{ locals }
function LocalsImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := FrameLocals;
end;

{ oct }
function OctImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ToBaseImpl(A.Arg(0), '#o');
end;

{ ord }
function OrdImpl(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
  N: Int64;
begin
  O := A.Arg(0);
  if O is TVmBytes then
  begin
    N := Length(TVmBytes(O).S);
    if N = 1 then
      Exit(VmCore.NewInt(Ord(TVmBytes(O).S[1])));
  end
  else if VmCore.IsStr(O) then
  begin
    N := TVmStr(O).Len;
    if N = 1 then
      Exit(VmCore.NewInt(TVmStr(O).Cps[0]));
  end
  else
    raise VmCore.TypeErr('ord() expected string of length 1, but ' +
      Copy(O.Typ.Name, 1, 200) + ' found');
  raise VmCore.TypeErr('ord() expected a character, but string of length ' +
    IntToStr(N) + ' found');
end;

{ pow }
function PowImpl(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  ModO: TVmObj;
begin
  P := UnpackKw('pow', A, ['base', 'exp', 'mod'], 0, 2, 3, 0);
  ModO := VmCore.NoneO;
  if P[2] <> nil then
    ModO := P[2];
  Result := VmCore.Power(P[0], P[1], ModO);
end;

{ repr }
function ReprImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.Repr(A.Arg(0));
end;

{ round }
function RoundImpl(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  R: TRef;
  Nd: TVmObj;
begin
  P := UnpackKw('round', A, ['number', 'ndigits'], 0, 1, 2, 0);
  R := VmCore.LookupSpecial(P[0], '__round__');
  if R = nil then
    raise VmCore.TypeErr('type ' + Copy(P[0].Typ.Name, 1, 100) +
      ' doesn''t define __round__ method');
  Nd := VmCore.NoneO;
  if P[1] <> nil then
    Nd := P[1];
  if Nd = VmCore.NoneO then
    Result := VmCore.Call0(Ob(R))
  else
    Result := VmCore.Call1(Ob(R), Nd);
end;

{ setattr }
function SetAttrImpl(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.SetAttr(A.Arg(0), A.Arg(1), A.Arg(2));
  Result := VmCore.None;
end;

{ vars }
function VarsImpl(S: TVmObj; const A: TArgs): TRef;
var
  D: TRef;
begin
  if A.N = 0 then
  begin
    Result := FrameLocals;
    Exit;
  end;
  D := VmCore.TryAttrS(A.Arg(0), '__dict__');
  if D = nil then
    raise VmCore.TypeErr('vars() argument must have __dict__ attribute');
  Result := D;
end;

{ min_max of bltinmodule.c: Op is VmCore.opLt for min, VmCore.opGt for max }
function MinMax(S: TVmObj; const A: TArgs; Op: Integer): TRef;
var
  Name: string;
  Positional: Boolean;
  V, KeyFunc, DefaultVal, It, Item, Val, MaxItem, MaxVal: TRef;
  Refs: TRefs;
  I, J: Integer;
  K: string;
begin
  Name := 'min';
  if Op = VmCore.opGt then
    Name := 'max';
  Positional := A.N > 1;
  if Positional then
  begin
    SetLength(Refs, A.N);
    for I := 0 to A.N - 1 do
      Refs[I] := A.Arg(I);
    V := VmCore.NewTuple(Refs);
  end
  else
  begin
    { PyArg_UnpackTuple(args, name, 1, 1, &v), with the error that the C
      puts in its place }
    if A.N < 1 then
      raise VmCore.TypeErr(Name + ' expected at least 1 argument, got 0');
    V := A.Arg(0);
  end;
  { the keywords: only key and default, both only by name }
  KeyFunc := nil;
  DefaultVal := nil;
  for J := 0 to A.NKw - 1 do
  begin
    K := VmCore.SOf(A.Kw.Item(J));
    if K = 'key' then
      KeyFunc := A.Arg(A.N + J)
    else if K = 'default' then
      DefaultVal := A.Arg(A.N + J)
    else
      raise VmCore.TypeErr('''' + K + ''' is an invalid keyword argument ' +
        'for ' + Name + '()');
  end;
  if Positional and (DefaultVal <> nil) then
    raise VmCore.TypeErr('Cannot specify a default for ' + Name + '() ' +
      'with multiple positional arguments');
  It := VmCore.Iter(Ob(V));
  if (KeyFunc <> nil) and (Ob(KeyFunc) = VmCore.NoneO) then
    KeyFunc := nil;
  MaxItem := nil;
  MaxVal := nil;
  while True do
  begin
    Item := VmCore.IterNext(Ob(It));
    if Item = nil then
      Break;
    if KeyFunc <> nil then
      Val := VmCore.Call1(Ob(KeyFunc), Ob(Item))
    else
      Val := Item;
    if MaxVal = nil then
    begin
      MaxItem := Item;
      MaxVal := Val;
    end
    else if VmCore.CompareBool(Ob(Val), Ob(MaxVal), Op) then
    begin
      MaxVal := Val;
      MaxItem := Item;
    end;
  end;
  if MaxVal = nil then
  begin
    if DefaultVal <> nil then
      Exit(DefaultVal);
    raise VmCore.ValueErr(Name + '() iterable argument is empty');
  end;
  Result := MaxItem;
end;

{ min }
function MinImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := MinMax(S, A, VmCore.opLt);
end;

{ max }
function MaxImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := MinMax(S, A, VmCore.opGt);
end;

{ sum of bltinmodule.c, with the fast paths of the C: the ints are added
  in an Int64, and the floats with the Neumaier compensation }
function SumImpl(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Iter, Res, Item, Temp: TRef;
  IResult, B: Int64;
  FResult, C, X, T: Double;
  Overflow: Boolean;
begin
  P := UnpackKw('sum', A, ['iterable', 'start'], 1, 1, 2, 0);
  Iter := VmCore.Iter(P[0]);
  if P[1] = nil then
    Res := VmCore.NewInt(0)
  else
  begin
    if VmCore.IsStr(P[1]) then
      raise VmCore.TypeErr('sum() can''t sum strings [use ''''.join(seq) ' +
        'instead]');
    if VmCore.IsBytes(P[1]) then
      raise VmCore.TypeErr('sum() can''t sum bytes [use b''''.join(seq) ' +
        'instead]');
    if P[1] is TVmBytes then
      raise VmCore.TypeErr('sum() can''t sum bytearray [use b''''.join(seq) ' +
        'instead]');
    Res := P[1];
  end;
  { the fast path of exact ints }
  if Ob(Res).Typ = VmCore.tyInt then
  begin
    with TVmInt(Ob(Res)) do
    begin
      Overflow := IsBig;
      IResult := V;
    end;
    if not Overflow then
    begin
      Res := nil;
      while Res = nil do
      begin
        Item := VmCore.IterNext(Ob(Iter));
        if Item = nil then
          Exit(VmCore.NewInt(IResult));
        if (Ob(Item).Typ = VmCore.tyInt) or
          (Ob(Item).Typ = VmCore.tyBool) then
          with TVmInt(Ob(Item)) do
            if not IsBig then
            begin
              B := V;
              if ((IResult >= 0) and (B <= High(Int64) - IResult)) or
                ((IResult < 0) and (B >= Low(Int64) - IResult)) then
              begin
                IResult := IResult + B;
                Continue;
              end;
            end;
        { overflowed or not an int: back to real objects }
        Res := VmCore.NewInt(IResult);
        Res := VmCore.Binary(Ob(Res), Ob(Item), VmCore.nbAdd);
      end;
    end;
  end;
  { the fast path of exact floats }
  if Ob(Res).Typ = VmCore.tyFloat then
  begin
    FResult := TVmFloat(Ob(Res)).V;
    C := 0.0;
    Res := nil;
    while Res = nil do
    begin
      Item := VmCore.IterNext(Ob(Iter));
      if Item = nil then
      begin
        { keep the sign of a negative result, and do not let the
          compensation turn an infinite sum into a NaN }
        if (C <> 0.0) and IsFinite(C) then
          FResult := FResult + C;
        Exit(VmCore.NewFloat(FResult));
      end;
      if Ob(Item).Typ = VmCore.tyFloat then
      begin
        { the Neumaier improvement of the Kahan-Babuska algorithm }
        X := TVmFloat(Ob(Item)).V;
        T := FResult + X;
        if Abs(FResult) >= Abs(X) then
          C := C + ((FResult - T) + X)
        else
          C := C + ((X - T) + FResult);
        FResult := T;
        Continue;
      end;
      if Ob(Item) is TVmInt then
        with TVmInt(Ob(Item)) do
          if not IsBig then
          begin
            FResult := FResult + V;
            Continue;
          end;
      if (C <> 0.0) and IsFinite(C) then
        FResult := FResult + C;
      Res := VmCore.NewFloat(FResult);
      Res := VmCore.Binary(Ob(Res), Ob(Item), VmCore.nbAdd);
    end;
  end;
  { the general path }
  while True do
  begin
    Item := VmCore.IterNext(Ob(Iter));
    if Item = nil then
      Break;
    Temp := VmCore.Binary(Ob(Res), Ob(Item), VmCore.nbAdd);
    Res := Temp;
  end;
  Result := Res;
end;

{ sorted of bltinmodule.c: PySequence_List makes a new list and
  extends it with the first argument, and the rest, with its names,
  goes to the sort method of the new list }
function SortedImpl(S: TVmObj; const A: TArgs): TRef;
var
  Refs: TRefs;
  Args2: TArgs;
  L, M, R: TRef;
  I: Integer;
begin
  CheckPosOnly('sorted', A, 1, 1);
  L := VmCore.NewList;
  VmSeq.ListExtend(VmCore.ListOfRef(L), A.Arg(0));
  M := VmCore.GetAttrS(Ob(L), 'sort');
  SetLength(Refs, A.Total - 1);
  for I := 1 to A.Total - 1 do
    Refs[I - 1] := A.Arg(I);
  Args2 := VmCore.MakeArgs(Refs, A.N - 1, A.Kw);
  R := VmCore.Call(Ob(M), Args2);
  Result := L;
end;

{ next of bltinmodule.c }
function NextImpl(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmObj;
  R: TRef;
begin
  It := A.Arg(0);
  if not VmCore.IsIterator(It) then
    raise VmCore.TypeErr('''' + Copy(It.Typ.Name, 1, 200) +
      ''' object is not an iterator');
  VmCore.StopValue := nil;
  try
    R := VmCore.IterNext(It);
  except
    on E: EVmError do
      if VmCore.ErrIs(E, VmCore.exStopIteration) then
      begin
        with E.Exc do
          if Length(Extra) >= 1 then
            VmCore.StopValue := Extra[0];
        R := nil;
      end
      else
        raise;
  end;
  if R <> nil then
    Exit(R);
  if A.N > 1 then
    Exit(A.Arg(1));
  raise VmCore.StopErr(Ob(VmCore.StopValue));
end;

{ ---- anext and its awaitable, iterobject.c ---- }

type
  { anextawaitableobject: the wrapped awaitable and the default value }
  TVmANextAwait = class(TVmObj)
  public
    Wrapped, Default: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

procedure TVmANextAwait.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Wrapped);
  VmCore.PyVisit(V, Default);
end;

procedure TVmANextAwait.ClearRefs;
begin
  inherited ClearRefs;
  Wrapped := nil;
  Default := nil;
end;

{ anextawaitable_getiter of iterobject.c: the iterator of the wrapped
  awaitable; a coroutine goes through its __await__ }
function ANextAwaitIter(O: TVmANextAwait): TRef;
var
  Aw, It: TRef;
begin
  Aw := VmFunc.AwaitIter(Ob(O.Wrapped));
  if Ob(Aw).Typ.S[VmCore.sNext] = nil then
  begin
    It := VmCore.Unary(Ob(Aw), VmCore.sAwait);
    if not VmCore.IsIterator(Ob(It)) then
      raise VmCore.TypeErr('__await__ returned a non-iterable');
    Aw := It;
  end;
  Result := Aw;
end;

{ anextawaitable_iternext of iterobject.c }
function ANextAwaitNext(S: TVmObj): TRef;
var
  O: TVmANextAwait;
  Aw: TRef;
begin
  O := TVmANextAwait(S);
  Aw := ANextAwaitIter(O);
  VmCore.StopValue := nil;
  try
    Result := VmCore.IterNext(Ob(Aw));
  except
    on E: EVmError do
      if VmCore.ErrIs(E, VmCore.exStopAsyncIteration) then
      begin
        { the async iterator is exhausted: the default becomes the value
          that the StopIteration carries }
        VmCore.StopValue := O.Default;
        Result := nil;
      end
      else
        raise;
  end;
end;

{ anextawaitable_proxy of iterobject.c: send, throw and close go to the
  iterator of the wrapped awaitable }
function ANextAwaitProxy(O: TVmANextAwait; const Meth: string;
  const A: TArgs): TRef;
var
  Aw: TRef;
  Args: TObjs;
  I: Integer;
begin
  Aw := ANextAwaitIter(O);
  SetLength(Args, A.N);
  for I := 0 to A.N - 1 do
    Args[I] := A.Arg(I);
  try
    Result := VmCore.CallMethod(Ob(Aw), Meth, Args);
  except
    on E: EVmError do
      if VmCore.ErrIs(E, VmCore.exStopAsyncIteration) then
        raise VmCore.StopErr(Ob(O.Default))
      else
        raise;
  end;
end;

{ anext }
function ANextImpl(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmObj;
  Getter: CodePointer;
  Aw, W: TRef;
  O: TVmANextAwait;
begin
  It := A.Arg(0);
  Getter := It.Typ.S[VmCore.sANext];
  if Getter = nil then
    raise VmCore.TypeErr('''' + Copy(It.Typ.Name, 1, 200) +
      ''' object is not an async iterator');
  Aw := TUnaryFn(Getter)(It);
  if A.N < 2 then
    Exit(Aw);
  { PyAnextAwaitable_New }
  O := TVmANextAwait.Create(tyANextAwait);
  W := O;
  O.Wrapped := Aw;
  O.Default := A.Arg(1);
  Ob(W).Track;
  Result := W;
end;

{ input of bltinmodule.c. There is no readline and no fileno here, so the
  fallback path of the C runs: the prompt goes to stdout, and the line is
  read with the readline method of stdin. }
function InputImpl(S: TVmObj; const A: TArgs): TRef;
var
  Fin, Fout, Ferr, T, R: TRef;
  Text: string;
  B: RawByteString;
begin
  Fin := SysAttr('stdin');
  if Ob(Fin) = VmCore.NoneO then
    raise VmCore.RuntimeErr('lost sys.stdin');
  Fout := SysAttr('stdout');
  if Ob(Fout) = VmCore.NoneO then
    raise VmCore.RuntimeErr('lost sys.stdout');
  Ferr := SysAttr('stderr');
  if Ob(Ferr) = VmCore.NoneO then
    raise VmCore.RuntimeErr('lost sys.stderr');
  { flush stderr; an error is cleared, as the C does }
  try
    T := VmCore.CallMethod(Ob(Ferr), 'flush', []);
  except
    on EVmError do
      T := nil;
  end;
  if A.N > 0 then
  begin
    { PyFile_WriteObject(prompt, fout, Py_PRINT_RAW) }
    T := VmCore.Str(A.Arg(0));
    T := VmCore.CallMethod(Ob(Fout), 'write', [Ob(T)]);
  end;
  try
    T := VmCore.CallMethod(Ob(Fout), 'flush', []);
  except
    on EVmError do
      T := nil;
  end;
  { PyFile_GetLine(fin, -1) }
  R := VmCore.CallMethod(Ob(Fin), 'readline', []);
  if VmCore.IsStr(Ob(R)) then
  begin
    Text := VmCore.SOf(Ob(R));
    if Text = '' then
      raise VmCore.ErrOf(VmCore.exEOFError, 'EOF when reading a line');
    if Text[Length(Text)] = #10 then
      SetLength(Text, Length(Text) - 1);
    Result := VmCore.NewStr(Text);
  end
  else if Ob(R) is TVmBytes then
  begin
    B := TVmBytes(Ob(R)).S;
    if B = '' then
      raise VmCore.ErrOf(VmCore.exEOFError, 'EOF when reading a line');
    if B[Length(B)] = #10 then
      SetLength(B, Length(B) - 1);
    Result := VmCore.NewBytes(B);
  end
  else
    raise VmCore.TypeErr('object.readline() returned non-string');
end;

{ breakpoint of bltinmodule.c: sys.breakpointhook with all the arguments }
function BreakpointImpl(S: TVmObj; const A: TArgs): TRef;
var
  Hook: TRef;
begin
  Hook := SysAttr('breakpointhook');
  Result := VmCore.Call(Ob(Hook), A);
end;

{ open, through the hook, until _io exists }
function OpenImpl(S: TVmObj; const A: TArgs): TRef;
begin
  if OpenHook = nil then
    raise VmCore.SystemErr('open() needs the io module, which is not ' +
      'available');
  Result := OpenHook(S, A);
end;

{ ---- compile, eval and exec ---- }

const
  { the compiler flags of Include/cpython/compile.h }
  PyCF_MASK = $1FC0000;
  PyCF_MASK_OBSOLETE = $0010;    { CO_NESTED }
  PyCF_SOURCE_IS_UTF8 = $0100;
  PyCF_ONLY_AST = $0400;
  PyCF_COMPILE_MASK = $7600;

{ an ESyntaxError of the compiler as a Python SyntaxError }
function SynErr(E: Ast.ESyntaxError): EVmError;
var
  T: TVmType;
  Refs: TRefs;
  Details: TRef;
begin
  if E is Ast.EIndentationError then
    T := VmCore.exIndentationError
  else if E is Ast.ETabError then
    T := VmCore.exTabError
  else
    T := VmCore.exSyntaxError;
  SetLength(Refs, 6);
  Refs[0] := VmCore.NewStr(E.Filename);
  Refs[1] := VmCore.NewInt(E.Lineno);
  Refs[2] := VmCore.NewInt(E.Offset);
  if E.SourceText = '' then
    Refs[3] := VmCore.None
  else
    Refs[3] := VmCore.NewStr(E.SourceText);
  Refs[4] := VmCore.NewInt(E.EndLineno);
  Refs[5] := VmCore.NewInt(E.EndOffset);
  Details := VmCore.NewTuple(Refs);
  SetLength(Refs, 2);
  Refs[0] := VmCore.NewStr(E.Msg);
  Refs[1] := Details;
  Result := VmCore.ErrExc(Ob(VmCore.CallRefs(T, Refs)));
end;

{ PyCompiler.CompileCode as an object, with the SyntaxError of the
  compiler as a Python exception }
function CompileChecked(const Source, FileName, Mode: string;
  Flags, Optimize: Integer): TRef;
begin
  try
    Result := VmFunc.NewCode(PyCompiler.CompileCode(Source, FileName, Mode,
      Flags, Optimize), True);
  except
    on E: Ast.ESyntaxError do
      raise SynErr(E);
  end;
end;

{ PyEval_MergeCompilerFlags: the future flags of the calling frame }
function InheritedFlags: Integer;
begin
  Result := 0;
  if CurFrame <> nil then
    Result := TVmCode(Ob(CurFrame.Code)).Code.Flags and PyCF_MASK;
end;

{ the builtins that a new globals dict gets: those of the calling frame,
  or the builtins of the interpreter }
function FrameBuiltins: TRef;
begin
  if CurFrame <> nil then
    Result := CurFrame.Builtins
  else
    Result := Builtins;
end;

{ PyUnicode_FSDecoder of unicodeobject.c: a str, bytes or a path object }
function FsDecode(O: TVmObj): string;
var
  M, R: TRef;
begin
  if VmCore.IsStr(O) then
    Exit(VmCore.SOf(O));
  if O is TVmBytes then
    Exit(string(TVmBytes(O).S));
  M := VmCore.LookupSpecial(O, '__fspath__');
  if M = nil then
    raise VmCore.TypeErr('expected str, bytes or os.PathLike object, not ' +
      Copy(O.Typ.Name, 1, 50));
  R := VmCore.Call0(Ob(M));
  if VmCore.IsStr(Ob(R)) then
    Exit(VmCore.SOf(Ob(R)));
  if Ob(R) is TVmBytes then
    Exit(string(TVmBytes(Ob(R)).S));
  raise VmCore.TypeErr('expected ' + Copy(O.Typ.Name, 1, 50) +
    '.__fspath__() to return str or bytes, not ' +
    Copy(Ob(R).Typ.Name, 1, 50));
end;

{ compile of bltinmodule.c }
function CompileImpl(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  FileName, Mode, Src: string;
  Flags, Optimize, Feature, F: Integer;
  DontInherit: Boolean;
begin
  P := UnpackKw('compile', A, ['source', 'filename', 'mode', 'flags',
    'dont_inherit', 'optimize', '_feature_version'], 0, 3, 6, 0);
  { the converters of the clinic parser }
  FileName := FsDecode(P[1]);
  if not VmCore.IsStr(P[2]) then
    BadArg('compile', 'argument ''mode''', 'str', P[2]);
  Mode := VmCore.SOf(P[2]);
  if Pos(#0, Mode) > 0 then
    raise VmCore.ValueErr('embedded null character');
  Flags := 0;
  if P[3] <> nil then
    Flags := AsCInt(P[3]);
  DontInherit := False;
  if P[4] <> nil then
    DontInherit := VmCore.Truth(P[4]);
  Optimize := -1;
  if P[5] <> nil then
    Optimize := AsCInt(P[5]);
  Feature := -1;
  { the converter of _feature_version runs, though the value is only used
    with PyCF_ONLY_AST, which is not supported here }
  if P[6] <> nil then
    Feature := AsCInt(P[6]);
  { builtin_compile_impl }
  if (Flags and not (PyCF_MASK or PyCF_MASK_OBSOLETE or
    PyCF_COMPILE_MASK)) <> 0 then
    raise VmCore.ValueErr('compile(): unrecognised flags');
  if (Optimize < -1) or (Optimize > 2) then
    raise VmCore.ValueErr('compile(): invalid optimize value');
  F := Flags;
  if not DontInherit then
    F := F or InheritedFlags;
  if (Mode <> 'exec') and (Mode <> 'eval') and (Mode <> 'single') then
  begin
    if Mode = 'func_type' then
    begin
      if (Flags and PyCF_ONLY_AST) = 0 then
        raise VmCore.ValueErr('compile() mode ''func_type'' requires flag ' +
          'PyCF_ONLY_AST');
    end
    else if (Flags and PyCF_ONLY_AST) <> 0 then
      raise VmCore.ValueErr('compile() mode must be ''exec'', ''eval'', ' +
        '''single'' or ''func_type''')
    else
      raise VmCore.ValueErr('compile() mode must be ''exec'', ''eval'' or ' +
        '''single''');
  end;
  if (Flags and PyCF_ONLY_AST) <> 0 then
    { there is no ast module yet that could hold the tree }
    raise VmCore.ErrOf(VmCore.exNotImplementedError, 'compile() with ' +
      'PyCF_ONLY_AST is not supported');
  Src := SourceText(P[0], 'compile', 'string, bytes or AST');
  Result := CompileChecked(Src, FileName, Mode, F, Optimize);
end;

{ eval of bltinmodule.c }
function EvalImpl(S: TVmObj; const A: TArgs): TRef;
var
  Source, Glo, Loc: TVmObj;
  G, L, Code: TRef;
  D: TVmDict;
  Src: string;
  I: Integer;
begin
  CheckPosOnly('eval', A, 1, 3);
  Source := A.Arg(0);
  Glo := VmCore.NoneO;
  Loc := VmCore.NoneO;
  if A.N > 1 then
    Glo := A.Arg(1);
  if A.N > 2 then
    Loc := A.Arg(2);
  if (Loc <> VmCore.NoneO) and not VmCore.IsDict(Loc) and
    (Loc.Typ.S[VmCore.mpSub] = nil) then
    raise VmCore.TypeErr('locals must be a mapping');
  if (Glo <> VmCore.NoneO) and not VmCore.IsDict(Glo) then
  begin
    if Glo.Typ.S[VmCore.mpSub] <> nil then
      raise VmCore.TypeErr('globals must be a real dict; try eval(expr, ' +
        '{}, mapping)')
    else
      raise VmCore.TypeErr('globals must be a dict');
  end;
  if Glo = VmCore.NoneO then
  begin
    G := FrameGlobals;
    if Loc = VmCore.NoneO then
      L := FrameLocals
    else
      L := Loc;
  end
  else if Loc = VmCore.NoneO then
  begin
    G := Glo;
    L := Glo;
  end
  else
  begin
    G := Glo;
    L := Loc;
  end;
  if (G = nil) or (L = nil) then
    raise VmCore.TypeErr('eval must be given globals and locals when ' +
      'called without a frame');
  D := VmCore.DictOf(G);
  if D.GetS('__builtins__') = nil then
    D.PutS('__builtins__', Ob(FrameBuiltins));
  if Source is TVmCode then
  begin
    if TVmCode(Source).NFree > 0 then
      raise VmCore.TypeErr('code object passed to eval() may not contain ' +
        'free variables');
    Result := EvalCode(Source, Ob(G), Ob(L), nil);
  end
  else
  begin
    Src := SourceText(Source, 'eval', 'string, bytes or code');
    { the C skips leading spaces and tabs }
    I := 1;
    while (I <= Length(Src)) and (Src[I] in [' ', #9]) do
      Inc(I);
    if I > 1 then
      Src := Copy(Src, I, MaxInt);
    Code := CompileChecked(Src, '<string>', 'eval', InheritedFlags, -1);
    Result := EvalCode(Ob(Code), Ob(G), Ob(L), nil);
  end;
end;

{ exec of bltinmodule.c }
function ExecImpl(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Source, Glo, Loc, Closure: TVmObj;
  G, L, Code, V: TRef;
  D: TVmDict;
  Src: string;
  NumFree, I: Integer;
  Ok: Boolean;
  T: TVmTuple;
begin
  P := UnpackKw('exec', A, ['source', 'globals', 'locals', 'closure'],
    3, 1, 3, 0);
  Source := P[0];
  Glo := VmCore.NoneO;
  if P[1] <> nil then
    Glo := P[1];
  Loc := VmCore.NoneO;
  if P[2] <> nil then
    Loc := P[2];
  Closure := nil;
  if P[3] <> nil then
    Closure := P[3];
  if Glo = VmCore.NoneO then
  begin
    G := FrameGlobals;
    if Loc = VmCore.NoneO then
    begin
      L := FrameLocals;
      if L = nil then
      begin
        Result := nil;
        Exit;
      end;
    end
    else
      L := Loc;
    if (G = nil) or (L = nil) then
      raise VmCore.SystemErr('globals and locals cannot be NULL');
  end
  else if Loc = VmCore.NoneO then
  begin
    G := Glo;
    L := Glo;
  end
  else
  begin
    G := Glo;
    L := Loc;
  end;
  if not VmCore.IsDict(Ob(G)) then
    raise VmCore.TypeErr('exec() globals must be a dict, not ' +
      Copy(Ob(G).Typ.Name, 1, 100));
  if not VmCore.IsDict(Ob(L)) and (Ob(L).Typ.S[VmCore.mpSub] = nil) then
    raise VmCore.TypeErr('locals must be a mapping or None, not ' +
      Copy(Ob(L).Typ.Name, 1, 100));
  D := VmCore.DictOf(G);
  if D.GetS('__builtins__') = nil then
    D.PutS('__builtins__', Ob(FrameBuiltins));
  if Closure = VmCore.NoneO then
    Closure := nil;
  if Source is TVmCode then
  begin
    NumFree := TVmCode(Source).NFree;
    if NumFree = 0 then
    begin
      if Closure <> nil then
        raise VmCore.TypeErr('cannot use a closure with this code object');
    end
    else
    begin
      Ok := (Closure <> nil) and VmCore.IsTuple(Closure) and
        (VmCore.TupleOf(Closure).Count = NumFree);
      if Ok then
      begin
        T := VmCore.TupleOf(Closure);
        for I := 0 to NumFree - 1 do
          if not (T.Item(I) is TVmCell) then
          begin
            Ok := False;
            Break;
          end;
      end;
      if not Ok then
        raise VmCore.TypeErr('code object requires a closure of exactly ' +
          'length ' + IntToStr(NumFree));
    end;
    V := EvalCode(Source, Ob(G), Ob(L), Closure);
  end
  else
  begin
    if Closure <> nil then
      raise VmCore.TypeErr('closure can only be used when source is a ' +
        'code object');
    Src := SourceText(Source, 'exec', 'string, bytes or code');
    Code := CompileChecked(Src, '<string>', 'exec', InheritedFlags, -1);
    V := EvalCode(Ob(Code), Ob(G), Ob(L), nil);
  end;
  Result := VmCore.None;
end;

{ ---- import, after Python/import.c and Lib/importlib/_bootstrap.py ---- }

type
  { ModuleSpec of importlib._bootstrap, as far as the import machinery and
    a program see it. Search is submodule_search_locations, nil for a
    module that is not a package }
  TVmSpec = class(TVmObj)
  public
    Name, Loader, Origin, Cached, Search: TRef;
    HasLocation, Initializing: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { SourceFileLoader of importlib._bootstrap_external }
  TVmLoader = class(TVmObj)
  public
    Name, Path: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { BuiltinImporter of importlib._bootstrap: the loader of the modules
    that RegisterModule registered. There is one instance, kept in
    BuiltinImporterObj. }
  TVmBuiltinImporter = class(TVmObj)
  end;

var
  tySpec, tyLoader, tyBuiltinImporter, tyNamespaceLoader: TVmType;
  { the one BuiltinImporter, made in InitEval }
  BuiltinImporterObj: TRef;

procedure TVmSpec.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Name);
  VmCore.PyVisit(V, Loader);
  VmCore.PyVisit(V, Origin);
  VmCore.PyVisit(V, Cached);
  VmCore.PyVisit(V, Search);
end;

procedure TVmSpec.ClearRefs;
begin
  inherited ClearRefs;
  Name := nil;
  Loader := nil;
  Origin := nil;
  Cached := nil;
  Search := nil;
end;

procedure TVmLoader.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Name);
  VmCore.PyVisit(V, Path);
end;

procedure TVmLoader.ClearRefs;
begin
  inherited ClearRefs;
  Name := nil;
  Path := nil;
end;

{ ---- the attributes of the spec and the loader ---- }

function SpecGetName(S: TVmObj): TRef;
begin
  Result := TVmSpec(S).Name;
end;

procedure SpecSetName(S, V: TVmObj);
begin
  TVmSpec(S).Name := V;
end;

function SpecGetLoader(S: TVmObj): TRef;
begin
  if TVmSpec(S).Loader = nil then
    Result := VmCore.None
  else
    Result := TVmSpec(S).Loader;
end;

procedure SpecSetLoader(S, V: TVmObj);
begin
  if V = VmCore.NoneO then
    TVmSpec(S).Loader := nil
  else
    TVmSpec(S).Loader := V;
end;

function SpecGetOrigin(S: TVmObj): TRef;
begin
  if TVmSpec(S).Origin = nil then
    Result := VmCore.None
  else
    Result := TVmSpec(S).Origin;
end;

function SpecGetCached(S: TVmObj): TRef;
begin
  if TVmSpec(S).Cached = nil then
    Result := VmCore.None
  else
    Result := TVmSpec(S).Cached;
end;

procedure SpecSetCached(S, V: TVmObj);
begin
  if V = VmCore.NoneO then
    TVmSpec(S).Cached := nil
  else
    TVmSpec(S).Cached := V;
end;

function SpecGetSearch(S: TVmObj): TRef;
begin
  if TVmSpec(S).Search = nil then
    Result := VmCore.None
  else
    Result := TVmSpec(S).Search;
end;

procedure SpecSetSearch(S, V: TVmObj);
begin
  if V = VmCore.NoneO then
    TVmSpec(S).Search := nil
  else
    TVmSpec(S).Search := V;
end;

function SpecGetHasLocation(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmSpec(S).HasLocation);
end;

procedure SpecSetHasLocation(S, V: TVmObj);
begin
  TVmSpec(S).HasLocation := VmCore.Truth(V);
end;

{ the parent property of ModuleSpec }
function SpecGetParent(S: TVmObj): TRef;
var
  N: string;
  I: Integer;
begin
  if TVmSpec(S).Search <> nil then
    Exit(TVmSpec(S).Name);
  N := VmCore.SOf(Ob(TVmSpec(S).Name));
  I := LastDelimiter('.', N);
  if I = 0 then
    Result := VmCore.NewStr('')
  else
    Result := VmCore.NewStr(Copy(N, 1, I - 1));
end;

function SpecGetInitializing(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmSpec(S).Initializing);
end;

procedure SpecSetInitializing(S, V: TVmObj);
begin
  TVmSpec(S).Initializing := VmCore.Truth(V);
end;

function LoaderGetName(S: TVmObj): TRef;
begin
  Result := TVmLoader(S).Name;
end;

function LoaderGetPath(S: TVmObj): TRef;
begin
  Result := TVmLoader(S).Path;
end;

{ _path of a NamespaceLoader: the list of the portions }
function NamespaceLoaderGetPath(S: TVmObj): TRef;
begin
  if TVmLoader(S).Path = nil then
    Result := VmCore.NoneO
  else
    Result := TVmLoader(S).Path;
end;

procedure NamespaceLoaderSetPath(S, V: TVmObj);
begin
  if V = VmCore.NoneO then
    TVmLoader(S).Path := nil
  else
    TVmLoader(S).Path := V;
end;

{ the NamespaceLoader of a namespace package, as the backward
  compatibility hack of _init_module_attrs makes it: _path is the list
  of the portions }
function MakeNamespaceLoader(const Portions: TRef): TRef;
var
  Lo: TVmLoader;
begin
  Lo := TVmLoader.Create(tyNamespaceLoader);
  Result := Lo;
  Lo.Name := nil;
  Lo.Path := Portions;
  Ob(Result).Track;
end;

{ the repr of the BuiltinImporter, as <class '...BuiltinImporter'> }
function BuiltinImporterRepr(S: TVmObj): TRef;
begin
  Result := VmCore.NewStr('<class ''_frozen_importlib.BuiltinImporter''>');
end;

{ the spec of a built-in module: ModuleSpec(name, BuiltinImporter,
  origin='built-in'), as BuiltinImporter.find_spec makes it }
function MakeBuiltinSpec(const Name: string): TRef;
var
  Sp: TVmSpec;
  R: TRef;
begin
  Sp := TVmSpec.Create(tySpec);
  R := Sp;
  Sp.Name := VmCore.NewStr(Name);
  Sp.Loader := BuiltinImporterObj;
  Sp.Origin := VmCore.NewStr('built-in');
  Sp.HasLocation := False;
  Ob(R).Track;
  Result := R;
end;

{ ---- the errors of the import ---- }

{ an ImportError with the name attribute }
function ImportErr(const Msg, Name: string): EVmError;
var
  Args, Kw: TRef;
  Refs: TRefs;
begin
  SetLength(Refs, 1);
  Refs[0] := VmCore.NewStr(Msg);
  Args := VmCore.NewTuple(Refs);
  Kw := VmCore.NewDict;
  VmCore.DictOf(Kw).PutS('name', Ob(VmCore.NewStr(Name)));
  Result := VmCore.ErrExc(Ob(VmCore.CallEx(VmCore.exImportError,
    Ob(Args), Ob(Kw))));
end;

{ a ModuleNotFoundError with the name attribute, as _bootstrap raises it }
function ModuleNotFoundErr(const Msg, Name: string): EVmError;
var
  Args, Kw: TRef;
  Refs: TRefs;
begin
  SetLength(Refs, 1);
  Refs[0] := VmCore.NewStr(Msg);
  Args := VmCore.NewTuple(Refs);
  Kw := VmCore.NewDict;
  VmCore.DictOf(Kw).PutS('name', Ob(VmCore.NewStr(Name)));
  Result := VmCore.ErrExc(Ob(VmCore.CallEx(VmCore.exModuleNotFoundError,
    Ob(Args), Ob(Kw))));
end;

{ the repr of a string, for the messages that the C formats with %R }
function ReprOfStr(const S: string): string;
begin
  Result := VmText.StrRepr(S);
end;

{ ---- the search along sys.path ---- }

{ sys.path, as _PySys_GetRequiredAttr gives it }
function SysPath: TRef;
var
  M: TRef;
begin
  M := VmCore.DictOf(Modules).GetS('sys');
  if M = nil then
    raise VmCore.RuntimeErr('no sys module');
  Result := VmCore.InstDict(Ob(M)).GetS('path');
  if Result = nil then
    raise VmCore.RuntimeErr('lost sys.path');
end;

{ _path_join of _bootstrap_external, for the POSIX path of this machine }
function JoinPath(const A, B: string): string;
begin
  if (A = '') or (A[Length(A)] = '/') then
    Result := A + B
  else
    Result := A + '/' + B;
end;

{ cache_from_source of _bootstrap_external, with the cache tag
  'cpython-312' and no optimization }
function CacheFromSource(const Path: string): string;
var
  I: Integer;
  Head, Tail, Base: string;
begin
  I := LastDelimiter('/', Path);
  if I = 0 then
  begin
    Head := '';
    Tail := Path;
  end
  else
  begin
    Head := Copy(Path, 1, I - 1);
    Tail := Copy(Path, I + 1, MaxInt);
  end;
  I := LastDelimiter('.', Tail);
  if I = 0 then
    Base := Tail
  else
    Base := Copy(Tail, 1, I - 1);
  Result := JoinPath(Head, '__pycache__') + '/' + Base +
    '.cpython-312.pyc';
end;

{ spec_from_file_location with a SourceFileLoader }
function MakeSpec(const Name, Location: string; const SearchDir: string;
  IsPackage: Boolean): TRef;
var
  Sp: TVmSpec;
  Lo: TVmLoader;
  R, L: TRef;
  Refs: TRefs;
begin
  Lo := TVmLoader.Create(tyLoader);
  L := Lo;
  Lo.Name := VmCore.NewStr(Name);
  Lo.Path := VmCore.NewStr(Location);
  Sp := TVmSpec.Create(tySpec);
  R := Sp;
  Sp.Name := VmCore.NewStr(Name);
  Sp.Loader := L;
  Sp.Origin := VmCore.NewStr(Location);
  Sp.HasLocation := True;
  Sp.Cached := VmCore.NewStr(CacheFromSource(Location));
  if IsPackage then
  begin
    SetLength(Refs, 1);
    Refs[0] := VmCore.NewStr(SearchDir);
    Sp.Search := VmCore.ListOf(Refs);
  end;
  Ob(R).Track;
  Result := R;
end;

{ a namespace package: ModuleSpec(fullname, None) with the portions }
function MakeNamespaceSpec(const Name: string;
  const Portions: TRefs): TRef;
var
  Sp: TVmSpec;
  R: TRef;
begin
  Sp := TVmSpec.Create(tySpec);
  R := Sp;
  Sp.Name := VmCore.NewStr(Name);
  Sp.Search := VmCore.ListOf(Portions);
  Ob(R).Track;
  Result := R;
end;

{ FileFinder.find_spec and PathFinder._get_spec of
  _bootstrap_external, for source files: the spec of Name along Path (or
  sys.path when Path is nil), or nil }
function FindSpec(const Name: string; Path: TRef): TRef;
var
  Entries, Portions: TRefs;
  I: Integer;
  Entry, Tail, BasePath, FullPath: string;
begin
  if Path <> nil then
    Entries := VmCore.ToRefs(Ob(Path))
  else
    Entries := VmCore.ToRefs(Ob(SysPath));
  I := LastDelimiter('.', Name);
  if I = 0 then
    Tail := Name
  else
    Tail := Copy(Name, I + 1, MaxInt);
  SetLength(Portions, 0);
  for I := 0 to High(Entries) do
  begin
    if not VmCore.IsStr(Ob(Entries[I])) then
      Continue;
    Entry := VmCore.SOf(Ob(Entries[I]));
    if Entry = '' then
      Entry := GetCurrentDir;
    BasePath := JoinPath(Entry, Tail);
    { a package: a directory with __init__.py }
    FullPath := JoinPath(BasePath, '__init__.py');
    if FileExists(FullPath) then
      Exit(MakeSpec(Name, ExpandFileName(FullPath),
        ExpandFileName(BasePath), True));
    { a module: a file with the source suffix }
    FullPath := JoinPath(Entry, Tail + '.py');
    if FileExists(FullPath) then
      Exit(MakeSpec(Name, ExpandFileName(FullPath), '', False));
    { a namespace portion }
    if DirectoryExists(BasePath) then
    begin
      SetLength(Portions, Length(Portions) + 1);
      Portions[High(Portions)] :=
        VmCore.NewStr(ExpandFileName(BasePath));
    end;
  end;
  if Length(Portions) > 0 then
    Exit(MakeNamespaceSpec(Name, Portions));
  Result := nil;
end;

{ ---- the load of a module ---- }

{ _init_module_attrs of _bootstrap.py }
procedure InitModuleAttrs(Sp: TVmSpec; Module_: TRef);
var
  D: TVmDict;
  Parent: string;
  I: Integer;
begin
  D := VmCore.InstDict(Ob(Module_));
  if D.GetS('__name__') = nil then
    D.PutS('__name__', Ob(Sp.Name));
  if (D.GetS('__loader__') = nil) or
    (D.GetS('__loader__') = VmCore.NoneO) then
  begin
    if Sp.Loader <> nil then
      D.PutS('__loader__', Ob(Sp.Loader))
    else if Sp.Search <> nil then
    begin
      { the backward compatibility hack of _init_module_attrs: a
        namespace package gets a NamespaceLoader whose _path is the
        list of the portions, and __file__ None }
      Sp.Loader := MakeNamespaceLoader(Sp.Search);
      D.PutS('__loader__', Ob(Sp.Loader));
      D.PutS('__file__', VmCore.NoneO);
    end
    else
      D.PutS('__loader__', VmCore.NoneO);
  end;
  if (D.GetS('__package__') = nil) or
    (D.GetS('__package__') = VmCore.NoneO) then
  begin
    if Sp.Search <> nil then
      Parent := VmCore.SOf(Ob(Sp.Name))
    else
    begin
      Parent := VmCore.SOf(Ob(Sp.Name));
      I := LastDelimiter('.', Parent);
      if I = 0 then
        Parent := ''
      else
        Parent := Copy(Parent, 1, I - 1);
    end;
    D.PutS('__package__', Ob(VmCore.NewStr(Parent)));
  end;
  D.PutS('__spec__', Ob(Sp));
  if (Sp.Search <> nil) and (D.GetS('__path__') = nil) then
    D.PutS('__path__', Ob(Sp.Search));
  if Sp.HasLocation then
  begin
    if (D.GetS('__file__') = nil) or
      (D.GetS('__file__') = VmCore.NoneO) then
      if Sp.Origin <> nil then
        D.PutS('__file__', Ob(Sp.Origin));
    if (D.GetS('__cached__') = nil) and (Sp.Cached <> nil) then
      D.PutS('__cached__', Ob(Sp.Cached));
  end;
end;

{ the bytes of a file }
function ReadFileBytes(const Path: string): RawByteString;
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, FS.Size);
    if FS.Size > 0 then
      FS.ReadBuffer(Result[1], FS.Size);
  finally
    FS.Free;
  end;
end;

{ PyCompiler.CompileBytes, with the SyntaxError as a Python exception }
function CompileCheckedBytes(const Source: RawByteString;
  const FileName: string; Flags, Optimize: Integer): TRef;
begin
  try
    Result := VmFunc.NewCode(PyCompiler.CompileBytes(Source, FileName,
      'exec', Flags, Optimize), True);
  except
    on E: Ast.ESyntaxError do
      raise SynErr(E);
  end;
end;

{ _load_unlocked of _bootstrap.py: the module of the spec, compiled and
  run; SourceFileLoader.exec_module compiles the source with
  dont_inherit=True and runs it in the dict of the module }
function LoadUnlocked(Spec: TRef): TRef;
var
  Sp: TVmSpec;
  Module_, Code, V: TRef;
  D: TVmDict;
  Name: string;
begin
  Sp := TVmSpec(Ob(Spec));
  Name := VmCore.SOf(Ob(Sp.Name));
  { module_from_spec }
  Module_ := VmTypes.NewModule(Name);
  InitModuleAttrs(Sp, Module_);
  Sp.Initializing := True;
  try
    VmCore.DictOf(Modules).PutS(Name, Ob(Module_));
    try
      if Sp.Loader = nil then
      begin
        if Sp.Search = nil then
          raise ImportErr('missing loader', Name);
        { a namespace package: nothing to run }
      end
      else if Ob(Sp.Loader).Typ = tyNamespaceLoader then
        { NamespaceLoader.exec_module does nothing }
      else
      begin
        D := VmCore.InstDict(Ob(Module_));
        Code := CompileCheckedBytes(
          ReadFileBytes(VmCore.SOf(Ob(Sp.Origin))),
          VmCore.SOf(Ob(Sp.Origin)), 0, -1);
        V := EvalCode(Ob(Code), D, D, nil);
      end;
    except
      on E: EVmError do
      begin
        VmCore.DictOf(Modules).DelS(Name);
        raise;
      end;
    end;
    { move the module to the end of sys.modules }
    VmCore.DictOf(Modules).DelS(Name);
    VmCore.DictOf(Modules).PutS(Name, Ob(Module_));
  finally
    Sp.Initializing := False;
  end;
  Result := Module_;
end;

{ ---- the find and load of _bootstrap.py ---- }

function FindAndLoad(const Name: string): TRef; forward;

{ _find_and_load_unlocked of _bootstrap.py }
function FindAndLoadUnlocked(const Name: string): TRef;
var
  Parent, Child: string;
  Dot, I: Integer;
  Path, ParentMod, Spec, Module_: TRef;
  D: TVmDict;
begin
  Dot := LastDelimiter('.', Name);
  Parent := '';
  Child := Name;
  if Dot > 0 then
  begin
    Parent := Copy(Name, 1, Dot - 1);
    Child := Copy(Name, Dot + 1, MaxInt);
  end;
  Path := nil;
  ParentMod := nil;
  if Parent <> '' then
  begin
    if VmCore.DictOf(Modules).GetS(Parent) = nil then
      FindAndLoad(Parent);
    { crazy side-effects }
    if VmCore.DictOf(Modules).GetS(Name) <> nil then
      Exit(VmCore.DictOf(Modules).GetS(Name));
    ParentMod := VmCore.DictOf(Modules).GetS(Parent);
    Path := VmCore.TryAttrS(Ob(ParentMod), '__path__');
    if Path = nil then
      raise ModuleNotFoundErr('No module named ' + ReprOfStr(Name) + '; ' +
        ReprOfStr(Parent) + ' is not a package', Name);
  end;
  { the built-in modules of Pascal, as BuiltinImporter.find_spec finds
    them: before the path, for a top-level name only, as a built-in
    module is never a package }
  if Parent = '' then
    for I := 0 to High(Registered) do
      if Registered[I].Name = Name then
      begin
        Module_ := Registered[I].Maker();
        D := VmCore.InstDict(Ob(Module_));
        { module_from_spec sets these from the spec; NewModule puts
          None in them, which counts as not set }
        if (D.GetS('__spec__') = nil) or
          (D.GetS('__spec__') = VmCore.NoneO) then
          D.PutS('__spec__', Ob(MakeBuiltinSpec(Name)));
        if (D.GetS('__loader__') = nil) or
          (D.GetS('__loader__') = VmCore.NoneO) then
          D.PutS('__loader__', Ob(BuiltinImporterObj));
        if (D.GetS('__package__') = nil) or
          (D.GetS('__package__') = VmCore.NoneO) then
          D.PutS('__package__', Ob(VmCore.NewStr('')));
        VmCore.DictOf(Modules).PutS(Name, Ob(Module_));
        Exit(Module_);
      end;
  Spec := FindSpec(Name, Path);
  if Spec = nil then
    raise ModuleNotFoundErr('No module named ' + ReprOfStr(Name), Name);
  Module_ := LoadUnlocked(Spec);
  if Parent <> '' then
  begin
    { set the module as an attribute on its parent }
    try
      VmCore.SetAttrS(Ob(ParentMod), Child, Ob(Module_));
    except
      on E: EVmError do
        if VmCore.ErrIs(E, VmCore.exAttributeError) then
          Warn(VmCore.exImportWarning, 'Cannot set an attribute on ' +
            ReprOfStr(Parent) + ' for child module ' + ReprOfStr(Child), 1)
        else
          raise;
    end;
  end;
  Result := Module_;
end;

{ _find_and_load of _bootstrap.py }
function FindAndLoad(const Name: string): TRef;
var
  Md: TRef;
begin
  Md := VmCore.DictOf(Modules).GetS(Name);
  if Md <> nil then
  begin
    if Ob(Md) = VmCore.NoneO then
      raise ModuleNotFoundErr('import of ' + Name +
        ' halted; None in sys.modules', Name);
    { a module that is being initialized is returned as it is, as
      _find_and_load returns it after the lock; there is one thread }
    Exit(Md);
  end;
  Result := FindAndLoadUnlocked(Name);
end;

{ _handle_fromlist of _bootstrap.py }
function HandleFromList(Module_: TRef; FromList: TVmObj;
  Recursive: Boolean): TRef;
var
  Refs: TRefs;
  I: Integer;
  X, Where, FromName, ModName: string;
  All, Nm: TRef;
  Skip: Boolean;
begin
  Nm := VmCore.GetAttr(Ob(Module_), VmCore.Intern('__name__'));
  ModName := VmCore.SOf(Ob(Nm));
  Refs := VmCore.ToRefs(FromList);
  for I := 0 to High(Refs) do
  begin
    if not VmCore.IsStr(Ob(Refs[I])) then
    begin
      if Recursive then
        Where := ModName + '.__all__'
      else
        Where := '``from list''';
      raise VmCore.TypeErr('Item in ' + Where + ' must be str, not ' +
        Ob(Refs[I]).Typ.Name);
    end;
    X := VmCore.SOf(Ob(Refs[I]));
    if X = '*' then
    begin
      if not Recursive then
      begin
        All := VmCore.TryAttrS(Ob(Module_), '__all__');
        if All <> nil then
          HandleFromList(Module_, Ob(All), True);
      end;
    end
    else if VmCore.TryAttrS(Ob(Module_), X) = nil then
    begin
      FromName := ModName + '.' + X;
      try
        FindAndLoad(FromName);
      except
        on E: EVmError do
          if VmCore.ErrIs(E, VmCore.exModuleNotFoundError) then
          begin
            { the failed imports that fromlist triggers for modules that
              do not exist are ignored }
            Skip := False;
            with E.Exc do
              if (Length(Extra) >= 2) and (Extra[1] <> nil) and
                VmCore.IsStr(Ob(Extra[1])) and
                (VmCore.SOf(Ob(Extra[1])) = FromName) and
                (VmCore.DictOf(Modules).GetS(FromName) <> nil) then
                Skip := True;
            if not Skip then
              raise;
          end
          else
            raise;
      end;
    end;
  end;
  Result := Module_;
end;

{ ---- the entry points of the import ---- }

{ resolve_name of import.c: the absolute name of a relative import }
function ResolveName(const Name: string; Globals: TVmObj;
  Level: Integer): string;
var
  D: TVmDict;
  Package, Spec, Parent, K: TRef;
  P: string;
  LastDot, I, Dot: Integer;
  HasPath: Boolean;
begin
  if Globals = nil then
  begin
    K := VmCore.NewStr('''__name__'' not in globals');
    raise VmCore.KeyErr(Ob(K));
  end;
  if not VmCore.IsDict(Globals) then
    raise VmCore.TypeErr('globals must be a dict');
  D := VmCore.DictOf(Globals);
  Package := D.GetS('__package__');
  if (Package <> nil) and (Ob(Package) = VmCore.NoneO) then
    Package := nil;
  Spec := D.GetS('__spec__');
  if Package <> nil then
  begin
    if not VmCore.IsStr(Ob(Package)) then
      raise VmCore.TypeErr('package must be a string');
    if (Spec <> nil) and (Ob(Spec) <> VmCore.NoneO) then
    begin
      Parent := VmCore.GetAttr(Ob(Spec), VmCore.Intern('parent'));
      if not VmCore.EqBool(Ob(Package), Ob(Parent)) then
        Warn(VmCore.exDeprecationWarning, '__package__ != ' +
          '__spec__.parent', 1);
    end;
  end
  else if (Spec <> nil) and (Ob(Spec) <> VmCore.NoneO) then
  begin
    Package := VmCore.GetAttr(Ob(Spec), VmCore.Intern('parent'));
    if not VmCore.IsStr(Ob(Package)) then
      raise VmCore.TypeErr('__spec__.parent must be a string');
  end
  else
  begin
    Warn(VmCore.exImportWarning, 'can''t resolve package from __spec__ ' +
      'or __package__, falling back on __name__ and __path__', 1);
    Package := D.GetS('__name__');
    if Package = nil then
    begin
      K := VmCore.NewStr('''__name__'' not in globals');
      raise VmCore.KeyErr(Ob(K));
    end;
    if not VmCore.IsStr(Ob(Package)) then
      raise VmCore.TypeErr('__name__ must be a string');
    HasPath := D.GetS('__path__') <> nil;
    if not HasPath then
    begin
      P := VmCore.SOf(Ob(Package));
      Dot := LastDelimiter('.', P);
      if Dot = 0 then
        raise VmCore.ErrOf(VmCore.exImportError, 'attempted relative ' +
          'import with no known parent package');
      Package := VmCore.NewStr(Copy(P, 1, Dot - 1));
    end;
  end;
  P := VmCore.SOf(Ob(Package));
  LastDot := Length(P);
  if LastDot = 0 then
    raise VmCore.ErrOf(VmCore.exImportError, 'attempted relative import ' +
      'with no known parent package');
  { LastDot is a Python-style index: base is P[1..LastDot] }
  for I := 1 to Level - 1 do
  begin
    Dot := LastDelimiter('.', Copy(P, 1, LastDot));
    if Dot = 0 then
      raise VmCore.ErrOf(VmCore.exImportError, 'attempted relative ' +
        'import beyond top-level package');
    LastDot := Dot - 1;
  end;
  Result := Copy(P, 1, LastDot);
  if Name <> '' then
    Result := Result + '.' + Name;
end;

{ PyImport_ImportModuleLevelObject of import.c }
function ImportLevel(Name, Globals, FromList: TVmObj;
  Level: Integer): TRef;
var
  N, AbsName, Front, ToReturn: string;
  Md, FinalMod: TRef;
  HasFrom: Boolean;
  Dot, Len, CutOff: Integer;
begin
  if not VmCore.IsStr(Name) then
    raise VmCore.TypeErr('module name must be a string');
  N := VmCore.SOf(Name);
  if Level < 0 then
    raise VmCore.ValueErr('level must be >= 0');
  if Level > 0 then
    AbsName := ResolveName(N, Globals, Level)
  else
  begin
    if N = '' then
      raise VmCore.ValueErr('Empty module name');
    AbsName := N;
  end;
  Md := VmCore.DictOf(Modules).GetS(AbsName);
  if (Md = nil) or (Ob(Md) = VmCore.NoneO) then
    Md := FindAndLoad(AbsName);
  { import_ensure_initialized: a module that is being initialized is
    returned as it is; there is no lock to wait on here }
  HasFrom := False;
  if (FromList <> nil) and (FromList <> VmCore.NoneO) then
    HasFrom := VmCore.Truth(FromList);
  if not HasFrom then
  begin
    Len := Length(N);
    if (Level = 0) or (Len > 0) then
    begin
      Dot := Pos('.', N);
      if Dot = 0 then
        Exit(Md);
      if Level = 0 then
      begin
        Front := Copy(N, 1, Dot - 1);
        FinalMod := VmCore.NewStr(Front);
        Exit(ImportLevel(Ob(FinalMod), nil, nil, 0));
      end;
      CutOff := Len - Dot + 1;
      ToReturn := Copy(AbsName, 1, Length(AbsName) - CutOff);
      FinalMod := VmCore.DictOf(Modules).GetS(ToReturn);
      if FinalMod = nil then
      begin
        Front := ReprOfStr(ToReturn) + ' not in sys.modules as expected';
        FinalMod := VmCore.NewStr(Front);
        raise VmCore.KeyErr(Ob(FinalMod));
      end;
      Exit(FinalMod);
    end;
    Exit(Md);
  end;
  if VmCore.TryAttrS(Ob(Md), '__path__') <> nil then
    Exit(HandleFromList(Md, FromList, False));
  Result := Md;
end;

{ __import__ of bltinmodule.c }
function ImportImpl(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Glo, FromList: TVmObj;
  Level: Integer;
begin
  P := UnpackKw('__import__', A, ['name', 'globals', 'locals', 'fromlist',
    'level'], 0, 1, 5, 0);
  Glo := nil;
  if P[1] <> nil then
    Glo := P[1];
  FromList := nil;
  if P[3] <> nil then
    FromList := P[3];
  Level := 0;
  if P[4] <> nil then
    Level := AsCInt(P[4]);
  Result := ImportLevel(P[0], Glo, FromList, Level);
end;

{ ---- the public routines ---- }

{ PyEval_EvalCode }
function EvalCode(Code, Globals, Locals, Closure: TVmObj): TRef;
var
  Fn, Frame: TRef;
  Fun: TVmFunction;
  Fr: TVmFrame;
  Empty: TArgs;
  G: TVmDict;
begin
  G := VmCore.DictOf(Globals);
  if G.GetS('__builtins__') = nil then
    G.PutS('__builtins__', Ob(Builtins));
  Fn := VmFunc.NewFunction(Code, G, nil);
  Fun := TVmFunction(Ob(Fn));
  if Closure <> nil then
    Fun.Closure := Closure;
  Empty.P := nil;
  Empty.N := 0;
  Empty.Kw := nil;
  Frame := VmFunc.MakeFrame(Fun, Empty);
  Fr := TVmFrame(Ob(Frame));
  if Locals <> nil then
    Fr.Locals := Locals;
  Fr.State := VmFunc.fsRunning;
  try
    Result := EvalFrameImpl(Fr, nil);
  finally
    { a generator code object made a generator of the frame }
    if Fr.State = VmFunc.fsRunning then
      Fr.State := VmFunc.fsDone;
  end;
end;

{ compile(Source, FileName, Mode) as a code object }
function CompileSource(const Source, FileName, Mode: string;
  Flags: Integer; Optimize: Integer): TRef;
begin
  Result := CompileChecked(Source, FileName, Mode, Flags, Optimize);
end;

{ a module of Pascal that the import finds under this name. A module of
  the same name that sys.modules holds is removed, so that the next
  import makes the registered one; this replaces the minimal sys that
  InitEval made with the full one of VmModSys. }
procedure RegisterModule(const Name: string; Maker: TModuleMaker);
var
  N: Integer;
begin
  N := Length(Registered);
  SetLength(Registered, N + 1);
  Registered[N].Name := Name;
  Registered[N].Maker := Maker;
  VmCore.DictOf(Modules).DelS(Name);
end;

{ import Name: sys.modules, then the modules of Pascal, then the import
  machinery along sys.path; the same way that the import statement goes }
function ImportName(const Name: string): TRef;
var
  M: TRef;
begin
  M := VmCore.NewStr(Name);
  Result := ImportLevel(Ob(M), nil, nil, 0);
end;

{ a builtin function of the module, with its docstring in the format
  'name(signature)'#10'--'#10#10'text' that SigOfDoc and TextOfDoc read }
procedure AddBuiltin(M: TVmObj; const Name: string; Fn: TCallFn;
  Kind: TMethKind; Min, Max: Integer; const Doc: string);
var
  F: TRef;
begin
  F := VmCore.NewNative(Name, Fn, Kind, Min, Max, M,
    VmCore.Intern(VmTypes.ModuleName(M)));
  TVmNative(Ob(F)).Doc := Doc;
  VmCore.InstDict(M).PutS(Name, Ob(F));
end;

{ the methods of the awaitable that anext makes }
function ANextAwaitSendM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ANextAwaitProxy(TVmANextAwait(S), 'send', A);
end;

function ANextAwaitThrowM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ANextAwaitProxy(TVmANextAwait(S), 'throw', A);
end;

function ANextAwaitCloseM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ANextAwaitProxy(TVmANextAwait(S), 'close', A);
end;

{ the docstrings of the builtins, the text after the signature }
const
  DocImport = 'Import a module.'#10#10 +
    'Because this function is meant for use by the Python'#10 +
    'interpreter and not for general use, it is better to use'#10 +
    'importlib.import_module() to programmatically import a module.'#10#10 +
    'The globals argument is only used to determine the context;'#10 +
    'they are not modified.  The locals argument is unused.  The fromlist'#10 +
    'should be a list of names to emulate ``from name import ...``, or an'#10 +
    'empty list to emulate ``import name``.'#10 +
    'When importing a module from a package, note that __import__(''A.B'', ' +
    '...)'#10 +
    'returns package A when fromlist is empty, but its submodule B when'#10 +
    'fromlist is not empty.  The level argument is used to determine whether ' +
    'to'#10 +
    'perform absolute or relative imports: 0 is absolute, while a positive ' +
    'number'#10 +
    'is the number of parent directories to search relative to the current ' +
    'module.';
  DocCompile = 'Compile source into a code object that can be executed by ' +
  'exec() or eval().'#10#10 +
    'The source code may represent a Python module, statement or ' +
    'expression.'#10 +
    'The filename will be used for run-time error messages.'#10 +
    'The mode must be ''exec'' to compile a module, ''single'' to compile ' +
    'a'#10 +
    'single (interactive) statement, or ''eval'' to compile an expression.'#10 +
    'The flags argument, if present, controls which future statements ' +
    'influence'#10 +
    'the compilation of the code.'#10 +
    'The dont_inherit argument, if true, stops the compilation inheriting'#10 +
    'the effects of any future statements in effect in the code calling'#10 +
    'compile; if absent or false these statements do influence the ' +
    'compilation,'#10 +
    'in addition to any features explicitly specified.';
  DocDir = 'dir([object]) -> list of strings'#10#10 +
    'If called without an argument, return the names in the current scope.'#10 +
    'Else, return an alphabetized list of names comprising (some of) the ' +
    'attributes'#10 +
    'of the given object, and of attributes reachable from it.'#10 +
    'If the object supplies a method named __dir__, it will be used; ' +
    'otherwise'#10 +
    'the default dir() logic is used and returns:'#10 +
    '  for a module object: the module''s attributes.'#10 +
    '  for a class object:  its attributes, and recursively the attributes'#10 +
    '    of its bases.'#10 +
    '  for any other object: its attributes, its class''s attributes, and'#10 +
    '    recursively the attributes of its class''s base classes.';
  DocEval = 'Evaluate the given source in the context of globals and ' +
  'locals.'#10#10 +
    'The source may be a string representing a Python expression'#10 +
    'or a code object as returned by compile().'#10 +
    'The globals must be a dictionary and locals can be any mapping,'#10 +
    'defaulting to the current globals and locals.'#10 +
    'If only globals is given, locals defaults to it.';
  DocExec = 'Execute the given source in the context of globals and ' +
  'locals.'#10#10 +
    'The source may be a string representing one or more Python statements'#10 +
    'or a code object as returned by compile().'#10 +
    'The globals must be a dictionary and locals can be any mapping,'#10 +
    'defaulting to the current globals and locals.'#10 +
    'If only globals is given, locals defaults to it.'#10 +
    'The closure must be a tuple of cellvars, and can only be used'#10 +
    'when source is a code object requiring exactly that many cellvars.';
  DocFormat = 'Return type(value).__format__(value, format_spec)'#10#10 +
    'Many built-in types implement format_spec according to the'#10 +
    'Format Specification Mini-language. See help(''FORMATTING'').'#10#10 +
    'If type(value) does not supply a method named __format__'#10 +
    'and format_spec is empty, then str(value) is returned.'#10 +
    'See also help(''SPECIALMETHODS'').';
  DocGetAttr = 'getattr(object, name[, default]) -> value'#10#10 +
    'Get a named attribute from an object; getattr(x, ''y'') is equivalent ' +
    'to x.y.'#10 +
    'When a default argument is given, it is returned when the attribute ' +
    'doesn''t'#10 +
    'exist; without it, an exception is raised in that case.';
  DocIter = 'iter(iterable) -> iterator'#10 +
    'iter(callable, sentinel) -> iterator'#10#10 +
    'Get an iterator from an object.  In the first form, the argument must'#10 +
    'supply its own iterator, or be a sequence.'#10 +
    'In the second form, the callable is called until it returns the sentinel.';
  DocMin = 'min(iterable, *[, default=obj, key=func]) -> value'#10 +
    'min(arg1, arg2, *args, *[, key=func]) -> value'#10#10 +
    'With a single iterable argument, return its smallest item. The'#10 +
    'default keyword-only argument specifies an object to return if'#10 +
    'the provided iterable is empty.'#10 +
    'With two or more arguments, return the smallest argument.';
  DocMax = 'max(iterable, *[, default=obj, key=func]) -> value'#10 +
    'max(arg1, arg2, *args, *[, key=func]) -> value'#10#10 +
    'With a single iterable argument, return its biggest item. The'#10 +
    'default keyword-only argument specifies an object to return if'#10 +
    'the provided iterable is empty.'#10 +
    'With two or more arguments, return the largest argument.';
  DocNext = 'next(iterator[, default])'#10#10 +
    'Return the next item from the iterator. If default is given and the ' +
    'iterator'#10 +
    'is exhausted, it is returned instead of raising StopIteration.';
  DocPrint = 'Prints the values to a stream, or to sys.stdout by ' +
  'default.'#10#10 +
    '  sep'#10 +
    '    string inserted between values, default a space.'#10 +
    '  end'#10 +
    '    string appended after the last value, default a newline.'#10 +
    '  file'#10 +
    '    a file-like object (stream); defaults to the current sys.stdout.'#10 +
    '  flush'#10 +
    '    whether to forcibly flush the stream.';
  DocSorted = 'Return a new list containing all items from the iterable in ' +
  'ascending order.'#10#10 +
    'A custom key function can be supplied to customize the sort order, and ' +
    'the'#10 +
    'reverse flag can be set to request the result in descending order.';
  DocVars = 'vars([object]) -> dictionary'#10#10 +
    'Without arguments, equivalent to locals().'#10 +
    'With an argument, equivalent to object.__dict__.';
  DocBreakpoint = 'breakpoint(*args, **kws)'#10#10 +
    'Call sys.breakpointhook(*args, **kws).  sys.breakpointhook() must ' +
    'accept'#10 +
    'whatever arguments are passed.'#10#10 +
    'By default, this drops you into the pdb debugger.';
  DocBuildClass = '__build_class__(func, name, /, *bases, [metaclass], ' +
  '**kwds) -> class'#10#10 +
    'Internal helper function used by the class statement.';

{ the hooks of the other units, the modules and the builtins }
procedure InitEval;
var
  Md, Sys, L: TRef;
  D, SD: TVmDict;
  I: Integer;
  R: TRef;
  Et: TRefs;
  Al: VmExc.TExcAliases;
  T: TVmType;
  Refs: TRefs;
begin
  VmFunc.EvalFrame := @EvalFrameImpl;
  VmFunc.InterpBuiltins := @BuiltinsImpl;
  VmFunc.ExcInfoGet := @ExcInfoGetImpl;
  VmFunc.ExcInfoSet := @ExcInfoSetImpl;
  VmFunc.RunningFrame := @RunningFrameImpl;
  VmFunc.TraceEvent := @TraceEventImpl;
  VmCore.HandledExc := @HandledException;
  VmCore.Unraisable := @UnraisableImpl;
  VmCore.ImportModule := @ImportName;
  VmCore.FindModule := @ModuleLoadedImpl;
  VmCore.CurrentModule := @CurrentModuleImpl;
  VmTypes.SuperArgs := @SuperArgsImpl;
  VmTypes.WarnHook := @WarnHookImpl;
  VmExc.ModuleLoaded := @ModuleLoadedImpl;
  { sys.modules and the module builtins }
  Modules := VmCore.NewDict;
  Md := VmTypes.NewModule('builtins');
  Builtins := VmCore.InstDict(Ob(Md));
  VmCore.DictOf(Modules).PutS('builtins', Ob(Md));
  D := VmCore.DictOf(Builtins);
  { the types }
  D.PutS('type', VmCore.tyType);
  D.PutS('object', VmCore.tyObject);
  D.PutS('bool', VmCore.tyBool);
  D.PutS('int', VmCore.tyInt);
  D.PutS('float', VmCore.tyFloat);
  D.PutS('complex', VmNum.tyComplex);
  D.PutS('str', VmCore.tyStr);
  D.PutS('bytes', VmCore.tyBytes);
  D.PutS('bytearray', VmText.tyByteArray);
  D.PutS('memoryview', VmText.tyMemoryView);
  D.PutS('tuple', VmCore.tyTuple);
  D.PutS('list', VmCore.tyList);
  D.PutS('dict', VmCore.tyDict);
  D.PutS('set', VmSeq.tySet);
  D.PutS('frozenset', VmSeq.tyFrozenSet);
  D.PutS('slice', VmSeq.tySlice);
  D.PutS('range', VmSeq.tyRange);
  D.PutS('property', VmTypes.tyProperty);
  D.PutS('super', VmTypes.tySuper);
  D.PutS('staticmethod', VmTypes.tyStaticMethod);
  D.PutS('classmethod', VmTypes.tyClassMethod);
  D.PutS('map', VmSeq.tyMap);
  D.PutS('filter', VmSeq.tyFilter);
  D.PutS('zip', VmSeq.tyZip);
  D.PutS('enumerate', VmSeq.tyEnumerate);
  D.PutS('reversed', VmSeq.tyReversed);
  { the constants }
  D.PutS('None', VmCore.NoneO);
  D.PutS('True', VmCore.TrueO);
  D.PutS('False', VmCore.FalseO);
  D.PutS('NotImplemented', VmCore.NotImplO);
  D.PutS('Ellipsis', VmCore.EllipsisO);
  D.PutS('__debug__', VmCore.TrueO);
  { the exceptions, in the order of CPython }
  Et := VmExc.ExcTypes;
  for I := 0 to High(Et) do
  begin
    R := Et[I];
    D.PutS(TVmType(Ob(R)).Name, Ob(R));
  end;
  Al := VmExc.ExcAliases;
  for I := 0 to High(Al) do
    D.PutS(Al[I].Name, Al[I].Typ);
  { the functions of bltinmodule.c }
  AddBuiltin(Ob(Md), '__build_class__', @BuildClassImpl, VmCore.mkAny,
    0, -1, DocBuildClass);
  AddBuiltin(Ob(Md), '__import__', @ImportImpl, VmCore.mkAny, 0, -1,
    '__import__($module, /, name, globals=None, locals=None, fromlist=(),'#10 +
    '           level=0)'#10'--'#10#10 + DocImport);
  AddBuiltin(Ob(Md), 'abs', @AbsImpl, VmCore.mkOne, 1, 1,
    'abs($module, x, /)'#10'--'#10#10'Return the absolute value of the ' +
    'argument.');
  AddBuiltin(Ob(Md), 'all', @AllImpl, VmCore.mkOne, 1, 1,
    'all($module, iterable, /)'#10'--'#10#10 +
    'Return True if bool(x) is True for all values x in the iterable.'#10#10 +
    'If the iterable is empty, return True.');
  AddBuiltin(Ob(Md), 'any', @AnyImpl, VmCore.mkOne, 1, 1,
    'any($module, iterable, /)'#10'--'#10#10 +
    'Return True if bool(x) is True for any x in the iterable.'#10#10 +
    'If the iterable is empty, return False.');
  AddBuiltin(Ob(Md), 'ascii', @AsciiImpl, VmCore.mkOne, 1, 1,
    'ascii($module, obj, /)'#10'--'#10#10 +
    'Return an ASCII-only representation of an object.'#10#10 +
    'As repr(), return a string containing a printable representation of ' +
    'an'#10 +
    'object, but escape the non-ASCII characters in the string returned by'#10 +
    'repr() using \\x, \\u or \\U escapes. This generates a string similar'#10 +
    'to that returned by repr() in Python 2.');
  AddBuiltin(Ob(Md), 'bin', @BinImpl, VmCore.mkOne, 1, 1,
    'bin($module, number, /)'#10'--'#10#10 +
    'Return the binary representation of an integer.'#10#10 +
    '   >>> bin(2796202)'#10'   ''0b1010101010101010101010''');
  AddBuiltin(Ob(Md), 'breakpoint', @BreakpointImpl, VmCore.mkAny, 0, -1,
    DocBreakpoint);
  AddBuiltin(Ob(Md), 'callable', @CallableImpl, VmCore.mkOne, 1, 1,
    'callable($module, obj, /)'#10'--'#10#10 +
    'Return whether the object is callable (i.e., some kind of ' +
    'function).'#10#10 +
    'Note that classes are callable, as are instances of classes with a'#10 +
    '__call__() method.');
  AddBuiltin(Ob(Md), 'chr', @ChrImpl, VmCore.mkOne, 1, 1,
    'chr($module, i, /)'#10'--'#10#10 +
    'Return a Unicode string of one character with ordinal i; 0 <= i <= ' +
    '0x10ffff.');
  AddBuiltin(Ob(Md), 'compile', @CompileImpl, VmCore.mkAny, 0, -1,
    'compile($module, /, source, filename, mode, flags=0,'#10 +
    '        dont_inherit=False, optimize=-1, *, _feature_version=-1)'#10 +
    '--'#10#10 + DocCompile);
  AddBuiltin(Ob(Md), 'delattr', @DelAttrImpl, VmCore.mkPos, 2, 2,
    'delattr($module, obj, name, /)'#10'--'#10#10 +
    'Deletes the named attribute from the given object.'#10#10 +
    'delattr(x, ''y'') is equivalent to ``del x.y``');
  AddBuiltin(Ob(Md), 'dir', @DirImpl, VmCore.mkPos, 0, 1, DocDir);
  AddBuiltin(Ob(Md), 'divmod', @DivmodImpl, VmCore.mkPos, 2, 2,
    'divmod($module, x, y, /)'#10'--'#10#10 +
    'Return the tuple (x//y, x%y).  Invariant: div*y + mod == x.');
  AddBuiltin(Ob(Md), 'eval', @EvalImpl, VmCore.mkPos, 1, 3,
    'eval($module, source, globals=None, locals=None, /)'#10'--'#10#10 +
    DocEval);
  AddBuiltin(Ob(Md), 'exec', @ExecImpl, VmCore.mkAny, 0, -1,
    'exec($module, source, globals=None, locals=None, /, *, closure=None)'#10 +
    '--'#10#10 + DocExec);
  AddBuiltin(Ob(Md), 'format', @FormatImpl, VmCore.mkPos, 1, 2,
    'format($module, value, format_spec='''', /)'#10'--'#10#10 +
    DocFormat);
  AddBuiltin(Ob(Md), 'getattr', @GetAttrImpl, VmCore.mkPos, 2, 3,
    DocGetAttr);
  AddBuiltin(Ob(Md), 'globals', @GlobalsImpl, VmCore.mkNoArgs, 0, 0,
    'globals($module, /)'#10'--'#10#10 +
    'Return the dictionary containing the current scope''s global ' +
    'variables.'#10#10 +
    'NOTE: Updates to this dictionary *will* affect name lookups in the ' +
    'current'#10 +
    'global scope and vice-versa.');
  AddBuiltin(Ob(Md), 'hasattr', @HasAttrImpl, VmCore.mkPos, 2, 2,
    'hasattr($module, obj, name, /)'#10'--'#10#10 +
    'Return whether the object has an attribute with the given name.'#10#10 +
    'This is done by calling getattr(obj, name) and catching AttributeError.');
  AddBuiltin(Ob(Md), 'hash', @HashImpl, VmCore.mkOne, 1, 1,
    'hash($module, obj, /)'#10'--'#10#10 +
    'Return the hash value for the given object.'#10#10 +
    'Two objects that compare equal must also have the same hash value, but ' +
    'the'#10 +
    'reverse is not necessarily true.');
  AddBuiltin(Ob(Md), 'hex', @HexImpl, VmCore.mkOne, 1, 1,
    'hex($module, number, /)'#10'--'#10#10 +
    'Return the hexadecimal representation of an integer.'#10#10 +
    '   >>> hex(12648430)'#10'   ''0xc0ffee''');
  AddBuiltin(Ob(Md), 'id', @IdImpl, VmCore.mkOne, 1, 1,
    'id($module, obj, /)'#10'--'#10#10 +
    'Return the identity of an object.'#10#10 +
    'This is guaranteed to be unique among simultaneously existing ' +
    'objects.'#10 +
    '(CPython uses the object''s memory address.)');
  AddBuiltin(Ob(Md), 'input', @InputImpl, VmCore.mkPos, 0, 1,
    'input($module, prompt='''', /)'#10'--'#10#10 +
    'Read a string from standard input.  The trailing newline is ' +
    'stripped.'#10#10 +
    'The prompt string, if given, is printed to standard output without a'#10 +
    'trailing newline before reading input.'#10#10 +
    'If the user hits EOF (*nix: Ctrl-D, Windows: Ctrl-Z+Return), raise ' +
    'EOFError.'#10 +
    'On *nix systems, readline is used if available.');
  AddBuiltin(Ob(Md), 'isinstance', @IsInstanceImpl, VmCore.mkPos, 2, 2,
    'isinstance($module, obj, class_or_tuple, /)'#10'--'#10#10 +
    'Return whether an object is an instance of a class or of a subclass ' +
    'thereof.'#10#10 +
    'A tuple, as in ``isinstance(x, (A, B, ...))``, may be given as the ' +
    'target to'#10 +
    'check against. This is equivalent to ``isinstance(x, A) or ' +
    'isinstance(x, B)'#10 +
    'or ...`` etc.');
  AddBuiltin(Ob(Md), 'issubclass', @IsSubclassImpl, VmCore.mkPos, 2, 2,
    'issubclass($module, cls, class_or_tuple, /)'#10'--'#10#10 +
    'Return whether ''cls'' is derived from another class or is the same ' +
    'class.'#10#10 +
    'A tuple, as in ``issubclass(x, (A, B, ...))``, may be given as the ' +
    'target to'#10 +
    'check against. This is equivalent to ``issubclass(x, A) or ' +
    'issubclass(x, B)'#10 +
    'or ...``.');
  AddBuiltin(Ob(Md), 'iter', @IterImpl, VmCore.mkPos, 1, 2, DocIter);
  AddBuiltin(Ob(Md), 'aiter', @AIterImpl, VmCore.mkOne, 1, 1,
    'aiter($module, async_iterable, /)'#10'--'#10#10 +
    'Return an AsyncIterator for an AsyncIterable object.');
  AddBuiltin(Ob(Md), 'len', @LenImpl, VmCore.mkOne, 1, 1,
    'len($module, obj, /)'#10'--'#10#10'Return the number of items in a ' +
    'container.');
  AddBuiltin(Ob(Md), 'locals', @LocalsImpl, VmCore.mkNoArgs, 0, 0,
    'locals($module, /)'#10'--'#10#10 +
    'Return a dictionary containing the current scope''s local ' +
    'variables.'#10#10 +
    'NOTE: Whether or not updates to this dictionary will affect name ' +
    'lookups in'#10 +
    'the local scope and vice-versa is *implementation dependent* and not'#10 +
    'covered by any backwards compatibility guarantees.');
  AddBuiltin(Ob(Md), 'max', @MaxImpl, VmCore.mkAny, 0, -1, DocMax);
  AddBuiltin(Ob(Md), 'min', @MinImpl, VmCore.mkAny, 0, -1, DocMin);
  AddBuiltin(Ob(Md), 'next', @NextImpl, VmCore.mkPos, 1, 2, DocNext);
  AddBuiltin(Ob(Md), 'anext', @ANextImpl, VmCore.mkPos, 1, 2,
    'anext($module, aiterator, default=<unrepresentable>, /)'#10'--'#10#10 +
    'async anext(aiterator[, default])'#10#10 +
    'Return the next item from the async iterator.  If default is given and ' +
    'the async'#10 +
    'iterator is exhausted, it is returned instead of raising ' +
    'StopAsyncIteration.');
  AddBuiltin(Ob(Md), 'oct', @OctImpl, VmCore.mkOne, 1, 1,
    'oct($module, number, /)'#10'--'#10#10 +
    'Return the octal representation of an integer.'#10#10 +
    '   >>> oct(342391)'#10'   ''0o1234567''');
  AddBuiltin(Ob(Md), 'open', @OpenImpl, VmCore.mkAny, 0, -1, '');
  AddBuiltin(Ob(Md), 'ord', @OrdImpl, VmCore.mkOne, 1, 1,
    'ord($module, c, /)'#10'--'#10#10 +
    'Return the Unicode code point for a one-character string.');
  AddBuiltin(Ob(Md), 'pow', @PowImpl, VmCore.mkAny, 0, -1,
    'pow($module, /, base, exp, mod=None)'#10'--'#10#10 +
    'Equivalent to base**exp with 2 arguments or base**exp % mod with 3 ' +
    'arguments'#10#10 +
    'Some types, such as ints, are able to use a more efficient algorithm ' +
    'when'#10 +
    'invoked using the three argument form.');
  AddBuiltin(Ob(Md), 'print', @PrintImpl, VmCore.mkAny, 0, -1,
    'print($module, /, *args, sep='' '', end=''\n'', file=None, ' +
    'flush=False)'#10 +
    '--'#10#10 + DocPrint);
  AddBuiltin(Ob(Md), 'repr', @ReprImpl, VmCore.mkOne, 1, 1,
    'repr($module, obj, /)'#10'--'#10#10 +
    'Return the canonical string representation of the object.'#10#10 +
    'For many object types, including most builtins, eval(repr(obj)) == obj.');
  AddBuiltin(Ob(Md), 'round', @RoundImpl, VmCore.mkAny, 0, -1,
    'round($module, /, number, ndigits=None)'#10'--'#10#10 +
    'Round a number to a given precision in decimal digits.'#10#10 +
    'The return value is an integer if ndigits is omitted or None.  ' +
    'Otherwise'#10 +
    'the return value has the same type as the number.  ndigits may be ' +
    'negative.');
  AddBuiltin(Ob(Md), 'setattr', @SetAttrImpl, VmCore.mkPos, 3, 3,
    'setattr($module, obj, name, value, /)'#10'--'#10#10 +
    'Sets the named attribute on the given object to the specified ' +
    'value.'#10#10 +
    'setattr(x, ''y'', v) is equivalent to ``x.y = v``');
  AddBuiltin(Ob(Md), 'sorted', @SortedImpl, VmCore.mkAny, 0, -1,
    'sorted($module, iterable, /, *, key=None, reverse=False)'#10'--'#10#10 +
    DocSorted);
  AddBuiltin(Ob(Md), 'sum', @SumImpl, VmCore.mkAny, 0, -1,
    'sum($module, iterable, /, start=0)'#10'--'#10#10 +
    'Return the sum of a ''start'' value (default: 0) plus an iterable of ' +
    'numbers'#10#10 +
    'When the iterable is empty, return the start value.'#10 +
    'This function is intended specifically for use with numeric values and ' +
    'may'#10 +
    'reject non-numeric types.');
  AddBuiltin(Ob(Md), 'vars', @VarsImpl, VmCore.mkPos, 0, 1, DocVars);
  { the awaitable that anext makes with a default }
  tyANextAwait := VmCore.NewStatic('anext_awaitable', nil, TVmANextAwait, []);
  T := tyANextAwait;
  T.S[VmCore.sAwait] := @VmTypes.MakeSelfIter;
  T.S[VmCore.sIter] := @VmTypes.MakeSelfIter;
  T.S[VmCore.sNext] := @ANextAwaitNext;
  VmCore.AddMethod(T, 'send', @ANextAwaitSendM, VmCore.mkOne, 1, 1);
  VmCore.AddMethod(T, 'throw', @ANextAwaitThrowM, VmCore.mkAny, 0, -1);
  VmCore.AddMethod(T, 'close', @ANextAwaitCloseM, VmCore.mkAny, 0, -1);
  VmCore.ReadyType(T);
  { ModuleSpec and SourceFileLoader, as far as a program sees them }
  tySpec := VmCore.NewStatic('ModuleSpec', nil, TVmSpec,
    [tfBase, tfDict]);
  T := tySpec;
  VmCore.AddGet(T, 'name', @SpecGetName, @SpecSetName);
  VmCore.AddGet(T, 'loader', @SpecGetLoader, @SpecSetLoader);
  VmCore.AddGet(T, 'origin', @SpecGetOrigin, nil);
  VmCore.AddGet(T, 'cached', @SpecGetCached, @SpecSetCached);
  VmCore.AddGet(T, 'submodule_search_locations', @SpecGetSearch,
    @SpecSetSearch);
  VmCore.AddGet(T, 'has_location', @SpecGetHasLocation, @SpecSetHasLocation);
  VmCore.AddGet(T, 'parent', @SpecGetParent, nil);
  VmCore.AddGet(T, '_initializing', @SpecGetInitializing,
    @SpecSetInitializing);
  VmCore.ReadyType(T);
  tyLoader := VmCore.NewStatic('SourceFileLoader', nil, TVmLoader,
    [tfBase, tfDict]);
  T := tyLoader;
  VmCore.AddGet(T, 'name', @LoaderGetName, nil);
  VmCore.AddGet(T, 'path', @LoaderGetPath, nil);
  VmCore.ReadyType(T);
  { NamespaceLoader of _bootstrap_external, the loader of a namespace
    package }
  tyNamespaceLoader := VmCore.NewStatic('NamespaceLoader', nil, TVmLoader,
    [tfBase, tfDict]);
  T := tyNamespaceLoader;
  VmCore.AddGet(T, '_path', @NamespaceLoaderGetPath,
    @NamespaceLoaderSetPath);
  VmCore.ReadyType(T);
  { BuiltinImporter, the loader of the modules of Pascal }
  tyBuiltinImporter := VmCore.NewStatic('BuiltinImporter', nil,
    TVmBuiltinImporter, [tfBase, tfDict, tfNoNew]);
  T := tyBuiltinImporter;
  T.S[VmCore.sRepr] := @BuiltinImporterRepr;
  VmCore.ReadyType(T);
  BuiltinImporterObj := TVmBuiltinImporter.Create(tyBuiltinImporter);
  Ob(BuiltinImporterObj).Track;
  { builtins is in sys.modules from the start, as _PyImport_FixupBuiltin
    leaves it: with the spec of a built-in module, which the import
    path would otherwise only set on a first import }
  D := VmCore.InstDict(Ob(Md));
  D.PutS('__spec__', Ob(MakeBuiltinSpec('builtins')));
  D.PutS('__loader__', Ob(BuiltinImporterObj));
  D.PutS('__package__', Ob(VmCore.NewStr('')));
  { a minimal sys module, until VmMods writes it: what the import
    machinery and the builtins need.  The runner fills path and argv. }
  Sys := VmTypes.NewModule('sys');
  VmCore.DictOf(Modules).PutS('sys', Ob(Sys));
  SD := VmCore.InstDict(Ob(Sys));
  SD.PutS('modules', Ob(Modules));
  L := VmCore.NewList;
  SD.PutS('path', Ob(L));
  L := VmCore.NewList;
  SD.PutS('argv', Ob(L));
  SD.PutS('platform', Ob(VmCore.NewStr({$IFDEF WINDOWS} 'win32'
    {$ELSE} {$IFDEF DARWIN} 'darwin' {$ELSE} 'linux' {$ENDIF} {$ENDIF})));
  SD.PutS('version', Ob(VmCore.NewStr(VmCore.PyVersion + ' (PyVm)')));
  SetLength(Refs, 5);
  Refs[0] := VmCore.NewInt(VmCore.PyVersionMajor);
  Refs[1] := VmCore.NewInt(VmCore.PyVersionMinor);
  Refs[2] := VmCore.NewInt(VmCore.PyVersionMicro);
  Refs[3] := VmCore.NewStr('final');
  Refs[4] := VmCore.NewInt(0);
  SD.PutS('version_info', Ob(VmCore.NewTuple(Refs)));
  SD.PutS('maxsize', Ob(VmCore.NewInt(High(Int64))));
  SD.PutS('byteorder', Ob(VmCore.NewStr('little')));
  SD.PutS('executable', Ob(VmCore.NewStr(ParamStr(0))));
  SetLength(Refs, 2);
  Refs[0] := VmCore.NewStr('sys');
  Refs[1] := VmCore.NewStr('builtins');
  SD.PutS('builtin_module_names', Ob(VmCore.NewTuple(Refs)));
  SD.PutS('dont_write_bytecode', VmCore.TrueO);
end;

end.
