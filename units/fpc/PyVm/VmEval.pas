unit VmEval;

{ VmEval - the interpreter loop, the builtins and import.

  A translation of Python/ceval.c, bytecodes.c (without the specialized
  instructions), intrinsics.c, bltinmodule.c and import.c of CPython
  v3.12.13.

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
    TypeAliasType raise NotImplementedError until the types of _typing
    exist; INTRINSIC_SET_FUNCTION_TYPE_PARAMS sets the type parameters of
    a function, as _Py_set_function_type_params does.
  - ImportName finds the modules in sys.modules and the modules
    registered with RegisterModule; the import machinery of import.c and
    the __import__ builtin come with the next run, so an import statement
    raises ImportError("__import__ not found") until then, as CPython
    does when __import__ is missing from builtins.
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
  VmTypes, VmNum, VmText, VmSeq, VmExc, Opcode, PyCodes, PyCompiler, BigNum;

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

{ Read a varint of the exception table at P (1-based) and advance P.
  Big-endian, as parse_varint of pycore_code.h: the first byte holds the
  high bits, each continuation byte adds 6 lower bits. VmFunc's ExcVarint
  reads these varints little-endian, which gives wrong values from 64 up;
  that fault is reported at the end of the run, this is the correct
  reading, and FindExcHandler below uses it instead of TVmCode.FindHandler. }
function ReadExcVarint(const Data: RawByteString; var P: Integer): Integer;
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

{ get_exception_handler of ceval.c, with the correct varint }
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
    Offset := ReadExcVarint(Data, Scan);
    if Offset > Instr then
      Exit;
    repeat
      Mid := StartP + ((EndP - StartP) shr 1);
      { scan back to the start of the entry }
      while (Ord(Data[Mid]) and 128) = 0 do
        Dec(Mid);
      Scan := Mid;
      Offset := ReadExcVarint(Data, Scan);
      if Offset > Instr then
        EndP := Mid
      else
        StartP := Mid;
    until EndP - StartP <= 40;
  end;
  Scan := StartP;
  while Scan < EndP do
  begin
    Offset := ReadExcVarint(Data, Scan);
    if Offset > Instr then
      Break;
    Size := ReadExcVarint(Data, Scan);
    if Offset + Size > Instr then
    begin
      Hand := ReadExcVarint(Data, Scan);
      Depth := ReadExcVarint(Data, Scan);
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

{ no monitoring event is reported yet }
function TraceEventImpl: Integer;
begin
  Result := -1;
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
  if VmCore.IsDict(Ns) then
    VmCore.DictOf(Ns).Put(Name, Ob(V))
  else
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
  A: TArgs;
  R: TRef;
  Method: Boolean;
begin
  Oparg := C.Instrs[CurK].Arg;
  Base := NP + F.SP - (Oparg + 2);
  Method := F.Fast[Base] <> nil;
  if Method then
  begin
    { a method call: the unbound function and self are below the args }
    Func := Ob(F.Fast[Base]);
    N := Oparg + 1;
  end
  else
  begin
    Func := Ob(F.Fast[Base + 1]);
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
  R := VmCore.Call(Func, A);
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
  T, R: TRef;
begin
  Oparg := C.Instrs[CurK].Arg;
  N := 3 + (Oparg and 1);
  Base := NP + F.SP - N;
  Func := Ob(F.Fast[Base + 1]);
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
  R := VmCore.CallEx(Func, CallArgs, Kw);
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

{ the intrinsics that need the types of _typing }
function TypeParamErr: EVmError;
begin
  Result := VmCore.ErrOf(VmCore.exNotImplementedError,
    'the type parameters of _typing are not written yet');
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
        ((Y > 0) and (X >= Low(Int64) + Y)) or (Y = 0) then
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
  Prev: TVmFrame;
  Kwnames, R, T1: TRef;
  L, Rg: TVmObj;
  Fin, B: Boolean;
  E4: EVmError;
begin
  VmCore.EnterCall('');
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
      if not HandleError(F, C, NP, CurK, Throw, NewK) then
        raise Throw;
      K := NewK;
    end;
    while True do
    begin
      CurK := K;
      F.LastI := C.Instrs[CurK].Own;
      Op := C.Instrs[CurK].Op;
      Arg := C.Instrs[CurK].Arg;
      K := CurK + 1;
      Fin := False;
      try
        case Op of
          opNOP, opRESUME:
            { nothing: there is no instrumentation in this machine };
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
              F.IP := C.Instrs[CurK].Next;
              Result := R;
              Fin := True;
            end;
          opRETURN_CONST:
            begin
              F.IP := C.Instrs[CurK].Next;
              Result := C.Consts[Arg];
              Fin := True;
            end;
          opRETURN_GENERATOR:
            begin
              Result := VmFunc.NewGen(F);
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
            K := FindInstr(C, C.Instrs[CurK].Next - Arg);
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
          if not HandleError(F, C, NP, CurK, E2, NewK) then
            raise;
          K := NewK;
        end;
        on E3: EAccessViolation do
          raise;
        on E3: Exception do
        begin
          Kwnames := nil;
          E4 := VmExc.FromPascal(E3);
          if not HandleError(F, C, NP, CurK, E4, NewK) then
            raise E4;
          K := NewK;
        end;
      end;
      if Fin then
        Break;
    end;
  finally
    CurFrame := Prev;
    F.Back := nil;
    VmCore.LeaveCall;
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
  Result := VmFunc.NewCode(PyCompiler.CompileCode(Source, FileName, Mode,
    Flags, Optimize), True);
end;

{ a module of Pascal that ImportName finds under this name }
procedure RegisterModule(const Name: string; Maker: TModuleMaker);
var
  N: Integer;
begin
  N := Length(Registered);
  SetLength(Registered, N + 1);
  Registered[N].Name := Name;
  Registered[N].Maker := Maker;
end;

{ import Name: sys.modules, then the modules of Pascal }
function ImportName(const Name: string): TRef;
var
  M: TRef;
  I: Integer;
begin
  M := VmCore.DictOf(Modules).GetS(Name);
  if M <> nil then
    Exit(M);
  for I := 0 to High(Registered) do
    if Registered[I].Name = Name then
    begin
      M := Registered[I].Maker();
      VmCore.DictOf(Modules).PutS(Name, Ob(M));
      Exit(M);
    end;
  raise VmCore.ErrOf(VmCore.exModuleNotFoundError,
    'No module named ''' + Name + '''');
end;

{ the hooks of the other units, the modules and the builtins }
procedure InitEval;
var
  Md: TRef;
  D: TVmDict;
  I: Integer;
  R: TRef;
  Et: TRefs;
  Al: VmExc.TExcAliases;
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
  { the functions }
  VmTypes.AddFunc(Ob(Md), '__build_class__', @BuildClassImpl,
    VmCore.mkAny);
  VmTypes.AddFunc(Ob(Md), 'print', @PrintImpl, VmCore.mkAny);
  VmTypes.AddFunc(Ob(Md), 'len', @LenImpl, VmCore.mkOne);
end;

end.
